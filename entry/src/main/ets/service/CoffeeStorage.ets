import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { BrewRecord, Recipe, RuleConfig, validateRecipe, foamVolume } from '../model/CoffeeMachine';

/** Values that remain meaningful after the simulated machine is restarted. */
export class StoredCoffeeData {
  schemaVersion: number = 2;
  recipes: Recipe[] = [];
  history: BrewRecord[] = [];
  rules: RuleConfig = new RuleConfig();
  water: number = 850;
  beans: number = 150;
  milk: number = 500;
  temperature: number = 92;
  strength: number = 3;
  milkAmount: number = 140;
  waterAmount: number = 120;
  recipeName: string = '晨光拿铁';
  cupSize: number = 350;
  foam: number = 0;
  defaultRecipeId: string = '';
}

/**
 * Preferences stores one versioned snapshot. A write is acknowledged only after
 * flush finishes. The queue preserves the order of rapid slider/button changes.
 * In-flight brewing is deliberately not restored: restart always begins safely.
 */
export class CoffeeStorage {
  available: boolean = false;
  loadWarning: string = '';
  private store?: preferences.Preferences;
  private context?: common.Context;
  private writes: Promise<void> = Promise.resolve();

  async load(context: common.Context): Promise<StoredCoffeeData> {
    this.context = context;
    this.loadWarning = '';
    try {
      this.store = await preferences.getPreferences(context, { name: 'just_right_coffee' });
      this.available = true;
      const raw = await this.store.get('snapshot_v1', '');
      if (typeof raw !== 'string' || raw.length === 0) {
        return new StoredCoffeeData();
      }
      try {
        const parsed = JSON.parse(raw) as StoredCoffeeData;
        return this.restore(parsed);
      } catch (error) {
        this.loadWarning = '本地记录格式异常，已安全恢复默认配方。';
        return new StoredCoffeeData();
      }
    } catch (error) {
      this.available = false;
      this.loadWarning = '暂时无法读取本地存储，本次仍可制作咖啡。';
      return new StoredCoffeeData();
    }
  }

  async save(data: StoredCoffeeData): Promise<void> {
    this.validateSavedRecipes(data.recipes);
    // Serialize before queuing so a later UI mutation cannot change this save.
    const value = JSON.stringify(this.restore(data));
    this.writes = this.writes.catch(() => {}).then(async () => {
      try {
        // A transient first-load failure can recover through the UI retry action.
        if (this.store === undefined && this.context !== undefined) {
          this.store = await preferences.getPreferences(this.context, { name: 'just_right_coffee' });
        }
        const store = this.store;
        if (store === undefined) {
          throw new Error('本地存储尚未就绪');
        }
        await store.put('snapshot_v1', value);
        await store.flush();
        this.available = true;
      } catch (error) {
        this.available = false;
        throw new Error('本地保存失败，请稍后重试');
      }
    });
    await this.writes;
  }

  private bounded(value: number, min: number, max: number, fallback: number): number {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
      return fallback;
    }
    return Math.max(min, Math.min(max, value));
  }

  private text(value: string, fallback: string, maxLength: number = 32): string {
    if (typeof value !== 'string' || value.trim().length === 0) {
      return fallback;
    }
    return value.trim().substring(0, maxLength);
  }

  private restore(source: StoredCoffeeData): StoredCoffeeData {
    if (source === null || typeof source !== 'object' ||
      (source.schemaVersion !== 1 && source.schemaVersion !== 2)) {
      throw new Error('不兼容的本地记录');
    }
    const result = new StoredCoffeeData();
    result.water = this.bounded(source.water, 0, 1200, 850);
    result.beans = this.bounded(source.beans, 0, 250, 150);
    result.milk = this.bounded(source.milk, 0, 800, 500);
    result.temperature = Math.round(this.bounded(source.temperature, 80, 98, 92));
    result.strength = Math.round(this.bounded(source.strength, 1, 5, 3));
    result.milkAmount = Math.round(this.bounded(source.milkAmount, 0, 250, 140));
    result.waterAmount = Math.round(this.bounded(source.waterAmount, 30, 300, 120));
    result.milkAmount = Math.min(result.milkAmount, 500 - result.waterAmount);
    result.recipeName = this.text(source.recipeName, '晨光拿铁', 20);
    result.foam = source.schemaVersion === 1 ? 0 : this.foamChoice(source.foam);
    const currentVolume = result.waterAmount + result.milkAmount + foamVolume(result.foam);
    result.cupSize = this.cupChoice(source.schemaVersion === 1 ? 0 : source.cupSize, currentVolume);
    if (source.rules !== null && typeof source.rules === 'object') {
      // Temperature and water interlocks are mandatory safety invariants.
      result.rules.temperatureGate = true;
      result.rules.waterGuard = true;
      result.rules.autoResume = source.rules.autoResume !== false;
      result.rules.keepWarm = source.rules.keepWarm === true;
      result.rules.lowWaterReminder = source.rules.lowWaterReminder !== false;
      result.rules.lowWaterThreshold = Math.round(this.bounded(source.rules.lowWaterThreshold, 0, 500, 200));
      result.rules.keepWarmMinutes = Math.round(this.bounded(source.rules.keepWarmMinutes, 1, 30, 10));
    }
    if (Array.isArray(source.recipes)) {
      source.recipes.slice(0, 12).forEach((item: Recipe) => {
        if (item !== null && typeof item === 'object') {
          const recipe = new Recipe(
            this.text(item.id, 'custom-' + result.recipes.length),
            item.name,
            this.text(item.subtitle, '为自己调制的专属风味', 40),
            item.temperature, item.strength, item.milk, item.water
          );
          recipe.foam = source.schemaVersion === 1 ? 0 : item.foam;
          recipe.cupSize = source.schemaVersion === 1 ? this.cupChoice(0, recipe.water + recipe.milk) : item.cupSize;
          recipe.favorite = item.favorite === true;
          if (this.validName(recipe.name) && validateRecipe(recipe) === '' &&
            !result.recipes.some((saved: Recipe) => saved.id === recipe.id || saved.name === recipe.name.trim())) {
            recipe.name = recipe.name.trim();
            result.recipes.push(recipe);
          } else {
            this.loadWarning = '已跳过无效或重复的配方，其余本地记录已恢复。';
          }
        }
      });
    }
    if (Array.isArray(source.history)) {
      source.history.slice(0, 30).forEach((item: BrewRecord) => {
        if (item !== null && typeof item === 'object') {
          const record = new BrewRecord();
          record.id = this.text(item.id, 'record-' + result.history.length);
          record.name = this.text(item.name, '我的咖啡', 20);
          record.time = this.text(item.time, '时间未记录', 40);
          record.temperature = Math.round(this.bounded(item.temperature, 80, 98, 92));
          record.strength = Math.round(this.bounded(item.strength, 1, 5, 2));
          record.milk = Math.round(this.bounded(item.milk, 0, 250, 0));
          record.water = Math.round(this.bounded(item.water, 30, 300, 120));
          record.milk = Math.min(record.milk, 500 - record.water);
          record.seconds = this.bounded(item.seconds, 0, 36000, 0);
          record.foam = source.schemaVersion === 1 ? 0 : this.foamChoice(item.foam);
          if (record.milk < 30 || record.water + record.milk + foamVolume(record.foam) > 500) {
            record.foam = 0;
          }
          const volume = record.water + record.milk + foamVolume(record.foam);
          record.cupSize = this.cupChoice(item.cupSize, volume);
          if (record.cupSize < volume) {
            record.cupSize = volume > 350 ? 500 : 350;
          }
          record.rating = Math.round(this.bounded(item.rating, 0, 5, 0));
          record.taste = this.optionalText(item.taste, 20);
          record.note = this.optionalText(item.note, 120);
          result.history.push(record);
        }
      });
    }
    if (typeof source.defaultRecipeId === 'string' &&
      result.recipes.some((recipe: Recipe) => recipe.id === source.defaultRecipeId)) {
      result.defaultRecipeId = source.defaultRecipeId;
    }
    return result;
  }

  private cupChoice(value: number, volume: number): number {
    return value === 200 || value === 350 || value === 500 ? value : (volume > 350 ? 500 : 350);
  }

  private foamChoice(value: number): number {
    return value === 1 || value === 2 ? value : 0;
  }

  private optionalText(value: string, limit: number): string {
    return typeof value === 'string' ? value.trim().substring(0, limit) : '';
  }

  private validName(name: string): boolean {
    return typeof name === 'string' && name.trim().length > 0 && name.trim().length <= 20 &&
      !/[\u0000-\u001f\u007f]/.test(name);
  }

  private validateSavedRecipes(recipes: Recipe[]): void {
    if (!Array.isArray(recipes) || recipes.length > 12) {
      throw new Error('配方本最多保存12个配方');
    }
    const ids: string[] = [];
    const names: string[] = [];
    recipes.forEach((recipe: Recipe) => {
      if (recipe === null || typeof recipe !== 'object' || !this.validName(recipe.name)) {
        throw new Error('配方名称应为1至20个字，且不能包含换行');
      }
      const error = validateRecipe(recipe);
      if (error.length > 0) {
        throw new Error('无法保存配方“' + recipe.name + '”：' + error);
      }
      if (typeof recipe.id !== 'string' || recipe.id.length === 0 ||
        ids.indexOf(recipe.id) >= 0 || names.indexOf(recipe.name.trim()) >= 0) {
        throw new Error('配方编号或名称重复，请重新整理配方本');
      }
      ids.push(recipe.id);
      names.push(recipe.name.trim());
    });
  }
}


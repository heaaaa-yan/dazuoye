/** One Cup · domain model. No UI or platform dependencies; tick is a 0.5s mock sensor sample. */
export class Recipe {
  id: string;
  name: string;
  subtitle: string;
  temperature: number;
  strength: number;
  milk: number;
  water: number;
  cupSize: number = 350;
  foam: number = 0;
  favorite: boolean = false;

  constructor(id: string, name: string, subtitle: string, temperature: number,
    strength: number, milk: number, water: number) {
    this.id = id;
    this.name = name;
    this.subtitle = subtitle;
    this.temperature = temperature;
    this.strength = strength;
    this.milk = milk;
    this.water = water;
  }
}

export function defaultRecipes(): Recipe[] {
  const latte = new Recipe('latte', '晨光拿铁', '轻柔奶香，唤醒好心情', 92, 3, 140, 120);
  const americano = new Recipe('americano', '经典美式', '纯粹醇香，自在清醒', 94, 4, 0, 220);
  const cappuccino = new Recipe('cappuccino', '云朵卡布', '绵密奶沫，像云一样轻', 90, 3, 100, 100);
  cappuccino.foam = 2;
  const espresso = new Recipe('espresso', '意式浓缩', '一口浓郁，刚刚好', 93, 5, 0, 60);
  espresso.cupSize = 200;
  return [latte, americano, cappuccino, espresso];
}

/** Foam expands already measured milk, so this volume never consumes extra milk. */
export function foamVolume(foam: number): number {
  return foam === 1 ? 15 : foam === 2 ? 30 : 0;
}

export function recipeVolume(recipe: Recipe): number {
  return recipe.water + recipe.milk + foamVolume(recipe.foam);
}

export function validateRecipe(recipe: Recipe): string {
  if (!Number.isFinite(recipe.temperature) || recipe.temperature < 80 || recipe.temperature > 98) {
    return '萃取水温需在80–98℃之间';
  }
  if (!Number.isInteger(recipe.strength) || recipe.strength < 1 || recipe.strength > 5) {
    return '咖啡浓度需为1–5之间的整数';
  }
  if (!Number.isFinite(recipe.water) || recipe.water < 30 || recipe.water > 300) {
    return '萃取水量需在30–300ml之间';
  }
  if (!Number.isFinite(recipe.milk) || recipe.milk < 0 || recipe.milk > 250) {
    return '奶量需在0–250ml之间';
  }
  if (recipe.cupSize !== 200 && recipe.cupSize !== 350 && recipe.cupSize !== 500) {
    return '请选择200ml、350ml或500ml杯型';
  }
  if (recipe.foam !== 0 && recipe.foam !== 1 && recipe.foam !== 2) {
    return '奶沫等级只能为无奶沫、薄奶沫或厚奶沫';
  }
  if (recipe.foam > 0 && recipe.milk < 30) {
    return '制作奶沫至少需要30ml牛奶';
  }
  if (recipeVolume(recipe) > recipe.cupSize || recipeVolume(recipe) > 500) {
    return `当前配方含奶沫约${recipeVolume(recipe)}ml，超出${recipe.cupSize}ml杯型容量`;
  }
  return '';
}

/** Produce a new editable recipe. A tasting review never rewrites its historical order. */
export function tunedRecipe(record: BrewRecord): Recipe {
  const adjustment = record.taste === '偏苦' ? -1 : record.taste === '偏淡' ? 1 : 0;
  const recipe = new Recipe(`tuned-${record.id}`, record.name.slice(0, 17) + '·微调', '根据上一杯口感微调',
    bound(record.temperature + adjustment, 80, 98),
    Math.round(bound(record.strength + adjustment, 1, 5)), record.milk, record.water);
  recipe.cupSize = record.cupSize;
  recipe.foam = record.foam;
  return recipe;
}

export class MachineSnapshot {
  phase: string = 'idle';
  resumePhase: string = '';
  temperature: number = 25;
  water: number = 760;
  beans: number = 180;
  milkStock: number = 600;
  progress: number = 0;
  extracted: number = 0;
  milkAdded: number = 0;
  elapsed: number = 0;
  message: string = '咖啡机已就绪，调一杯属于你的咖啡';
  recipeName: string = '晨光拿铁';
  targetTemperature: number = 92;
  targetWater: number = 120;
  targetMilk: number = 140;
  strength: number = 3;
  totalCups: number = 0;
  pauseReason: string = '';
  cupSize: number = 350;
  foamLevel: number = 0;
  foamProgress: number = 0;
  keepWarmRemaining: number = 0;
  lowWater: boolean = false;
}

export class BrewRecord {
  id: string = '';
  name: string = '';
  time: string = '';
  temperature: number = 0;
  strength: number = 0;
  milk: number = 0;
  water: number = 0;
  seconds: number = 0;
  cupSize: number = 350;
  foam: number = 0;
  rating: number = 0;
  taste: string = '';
  note: string = '';
}

export class MachineEvent {
  id: number = 0;
  time: string = '';
  title: string = '';
  detail: string = '';
  kind: string = 'info';
}

export class RuleConfig {
  temperatureGate: boolean = true;
  waterGuard: boolean = true;
  autoResume: boolean = true;
  keepWarm: boolean = false;
  lowWaterReminder: boolean = true;
  lowWaterThreshold: number = 200;
  keepWarmMinutes: number = 10;
}

function bound(value: number, min: number, max: number): number {
  if (!Number.isFinite(value)) {
    return min;
  }
  return Math.max(min, Math.min(max, value));
}

function clockText(): string {
  const now = new Date();
  return `${now.getHours().toString().padStart(2, '0')}:${now.getMinutes().toString().padStart(2, '0')}:${now.getSeconds().toString().padStart(2, '0')}`;
}

export enum SupplyKind { Water, Beans, Milk }

export function supplyCapacity(kind: SupplyKind): number {
  return kind === SupplyKind.Water ? 1200 : kind === SupplyKind.Beans ? 250 : 800;
}

export class CoffeeMachine {
  events: MachineEvent[] = [];
  history: BrewRecord[] = [];
  rules: RuleConfig = new RuleConfig();
  private state: MachineSnapshot = new MachineSnapshot();
  private eventSequence: number = 0;
  private brewSequence: number = 0;
  private initialTemperature: number = 25;
  private frothElapsed: number = 0;
  private lowWaterAlerted: boolean = false;

  constructor() {
    this.log('设备已连接', '模拟传感器在线 · 温度、水位与制作进度实时联动', 'success');
  }

  /** Defensive copy: ArkUI observes each newly assigned snapshot without mutating engine state. */
  snapshot(): MachineSnapshot {
    const copy = new MachineSnapshot();
    copy.phase = this.state.phase;
    copy.resumePhase = this.state.resumePhase;
    copy.temperature = Math.round(this.state.temperature * 10) / 10;
    copy.water = Math.round(this.state.water * 10) / 10;
    copy.beans = Math.round(this.state.beans * 10) / 10;
    copy.milkStock = Math.round(this.state.milkStock * 10) / 10;
    copy.progress = Math.round(this.state.progress);
    copy.extracted = Math.round(this.state.extracted * 10) / 10;
    copy.milkAdded = Math.round(this.state.milkAdded * 10) / 10;
    copy.elapsed = this.state.elapsed;
    copy.message = this.state.message;
    copy.recipeName = this.state.recipeName;
    copy.targetTemperature = this.state.targetTemperature;
    copy.targetWater = this.state.targetWater;
    copy.targetMilk = this.state.targetMilk;
    copy.strength = this.state.strength;
    copy.totalCups = this.state.totalCups;
    copy.pauseReason = this.state.pauseReason;
    copy.cupSize = this.state.cupSize;
    copy.foamLevel = this.state.foamLevel;
    copy.foamProgress = this.state.foamProgress;
    copy.keepWarmRemaining = this.state.keepWarmRemaining;
    copy.lowWater = this.state.lowWater;
    return copy;
  }

  start(recipe: Recipe): boolean {
    if (this.isActive() || this.state.phase === 'paused') {
      this.log('正在制作中', '请先完成或取消当前咖啡', 'warning');
      return false;
    }
    const validation = validateRecipe(recipe);
    if (validation.length > 0) {
      this.state.message = validation;
      this.log('配方校验未通过', this.state.message, 'warning');
      return false;
    }
    if (this.state.beans < this.beanRequirement(recipe.strength)) {
      this.state.message = `咖啡豆不足，需要 ${this.beanRequirement(recipe.strength)}g，请先补充`;
      this.log('咖啡豆不足', this.state.message, 'warning');
      return false;
    }
    if (this.state.milkStock < recipe.milk) {
      this.state.message = `牛奶不足，需要 ${recipe.milk}ml，请先补充`;
      this.log('牛奶不足', this.state.message, 'warning');
      return false;
    }
    // Copy all values: editing a UI recipe never changes the running order.
    this.state.recipeName = recipe.name;
    this.state.targetTemperature = recipe.temperature;
    this.state.targetWater = recipe.water;
    this.state.targetMilk = recipe.milk;
    this.state.strength = recipe.strength;
    this.state.cupSize = recipe.cupSize;
    this.state.foamLevel = recipe.foam;
    this.state.foamProgress = 0;
    this.state.keepWarmRemaining = 0;
    this.frothElapsed = 0;
    this.state.extracted = 0;
    this.state.milkAdded = 0;
    this.state.elapsed = 0;
    this.state.progress = 0;
    this.state.pauseReason = '';
    this.state.resumePhase = '';
    this.initialTemperature = this.state.temperature;
    this.state.phase = 'heating';
    this.state.message = `正在加热，目标 ${recipe.temperature}℃`;
    this.log('开始制作 · ' + recipe.name,
      `${recipe.temperature}℃ / 浓度${recipe.strength} / 水${recipe.water}ml / 奶${recipe.milk}ml / 杯型${recipe.cupSize}ml / 奶沫${recipe.foam}`, 'info');
    if (this.state.water <= 0) {
      this.suspend('water', '水箱缺水，已暂停加热；补水后继续');
    }
    return true;
  }

  tick(): void {
    if (!this.isActive()) {
      if (this.state.phase !== 'paused') {
        if (this.state.phase === 'done' && this.state.keepWarmRemaining > 0) {
          this.state.keepWarmRemaining = Math.max(0, this.state.keepWarmRemaining - 0.5);
          if (this.state.keepWarmRemaining === 0) {
            this.log('保温时间已到', '已停止60℃保温，咖啡机进入自然降温', 'info');
          }
        }
        const floor = this.rules.keepWarm && this.state.keepWarmRemaining > 0 && this.state.phase === 'done' ? 60 : 25;
        this.state.temperature = Math.max(floor, this.state.temperature - 0.25);
      }
      return;
    }
    if ((this.state.phase === 'heating' || this.state.phase === 'extracting') && this.state.water <= 0) {
      this.suspend('water', '检测到缺水，已安全暂停；补水后从当前进度继续');
      return;
    }
    this.state.elapsed += 0.5;
    if (this.state.phase === 'heating') {
      this.state.temperature = Math.min(this.state.targetTemperature, this.state.temperature + 1.4);
      this.updateProgress();
      if (this.state.temperature >= this.state.targetTemperature) {
        this.state.phase = 'extracting';
        this.state.message = '水温已达标，正在萃取咖啡';
        this.log('温度联锁通过', `当前${this.state.targetTemperature}℃ ≥ 目标${this.state.targetTemperature}℃，自动开始萃取`, 'success');
      }
      return;
    }
    if (this.state.phase === 'extracting') {
      // Mandatory safety interlock, independent of optional automation preferences.
      if (this.state.temperature < this.state.targetTemperature) {
        this.state.phase = 'heating';
        this.state.message = '水温低于目标，正在重新加热';
        this.log('温度保护', this.state.message, 'warning');
        return;
      }
      const dose = Math.min(4, this.state.targetWater - this.state.extracted, this.state.water);
      const beanDose = this.beanRequirement(this.state.strength) * dose / this.state.targetWater;
      if (this.state.beans + 0.000001 < beanDose) {
        this.suspend('beans', '咖啡豆不足，已暂停；补充后继续');
        this.state.elapsed -= 0.5;
        return;
      }
      this.state.water = Math.max(0, this.state.water - dose);
      this.checkLowWater();
      this.state.extracted += dose;
      this.state.beans = Math.max(0, this.state.beans - beanDose);
      this.updateProgress();
      if (this.state.extracted >= this.state.targetWater) {
        if (this.state.targetMilk > 0) {
          this.state.phase = 'milk';
          this.state.message = '萃取完成，正在注入绵密牛奶';
          this.log('萃取完成', `已萃取${this.state.targetWater}ml，开始注奶`, 'success');
        } else {
          this.finish();
        }
      } else if (this.state.water <= 0) {
        this.suspend('water', '水箱已空，萃取暂停；补水后继续，不会重复萃取');
      }
      return;
    }
    if (this.state.phase === 'milk') {
      const dose = Math.min(8, this.state.targetMilk - this.state.milkAdded);
      if (this.state.milkStock + 0.000001 < dose) {
        this.suspend('milk', '牛奶不足，注奶已暂停；补充后继续');
        this.state.elapsed -= 0.5;
        return;
      }
      this.state.milkAdded += dose;
      this.state.milkStock = Math.max(0, this.state.milkStock - dose);
      this.updateProgress();
      if (this.state.milkAdded >= this.state.targetMilk) {
        if (this.state.foamLevel > 0) {
          this.state.phase = 'frothing';
          this.state.message = this.state.foamLevel === 1 ? '正在打发轻薄奶沫' : '正在打发绵密厚奶沫';
          this.log('开始打奶沫', `${this.state.foamLevel === 1 ? '薄' : '厚'}奶沫 · 预计${this.frothSeconds()}s，不重复消耗牛奶`, 'info');
        } else {
          this.finish();
        }
      }
      return;
    }
    if (this.state.phase === 'frothing') {
      this.frothElapsed = Math.min(this.frothSeconds(), this.frothElapsed + 0.5);
      this.state.foamProgress = this.frothElapsed / this.frothSeconds() * 100;
      this.updateProgress();
      if (this.frothElapsed >= this.frothSeconds()) {
        this.finish();
      }
    }
  }

  pause(): void {
    if (this.isActive() || (this.state.phase === 'done' && this.state.keepWarmRemaining > 0)) {
      this.suspend('manual', '已手动暂停，点击继续即可恢复');
    }
  }

  resume(): void {
    if (this.state.phase !== 'paused') {
      return;
    }
    if ((this.state.resumePhase === 'heating' || this.state.resumePhase === 'extracting' ||
      this.state.pauseReason === 'water') && this.state.water <= 0) {
      this.state.message = '水箱仍然缺水，请先补水';
      return;
    }
    const nextDose = Math.min(4, this.state.targetWater - this.state.extracted, this.state.water);
    if (this.state.resumePhase === 'extracting' &&
      this.state.beans + 0.000001 < this.beanRequirement(this.state.strength) * nextDose / this.state.targetWater) {
      if (this.state.pauseReason !== 'manual') this.state.pauseReason = 'beans';
      this.state.message = '请先补充咖啡豆';
      return;
    }
    if (this.state.resumePhase === 'milk' && this.state.milkStock < Math.min(8, this.state.targetMilk - this.state.milkAdded)) {
      if (this.state.pauseReason !== 'manual') this.state.pauseReason = 'milk';
      this.state.message = '请先补充牛奶';
      return;
    }
    this.state.phase = this.state.resumePhase;
    this.state.resumePhase = '';
    this.state.pauseReason = '';
    this.state.message = '制作已继续，保留之前的进度';
    this.log('恢复制作', '从暂停前的阶段和进度继续', 'success');
  }

  cancel(): void {
    if (!this.isActive() && this.state.phase !== 'paused') {
      return;
    }
    this.state.phase = 'idle';
    this.state.resumePhase = '';
    this.state.pauseReason = '';
    this.state.progress = 0;
    this.state.extracted = 0;
    this.state.milkAdded = 0;
    this.state.foamProgress = 0;
    this.frothElapsed = 0;
    this.state.keepWarmRemaining = 0;
    this.state.elapsed = 0;
    this.state.message = '本次制作已取消，可以重新选择配方';
    this.log('已取消本次制作', '已消耗的原料不返还，不计入完成记录', 'warning');
  }

  private stock(kind: SupplyKind): number {
    return kind === SupplyKind.Water ? this.state.water :
      kind === SupplyKind.Beans ? this.state.beans : this.state.milkStock;
  }

  adjustmentLimit(kind: SupplyKind, adding: boolean): number {
    return Math.floor((adding ? supplyCapacity(kind) - this.stock(kind) : this.stock(kind)) + 0.000001);
  }

  // Apply the delta to the live stock at confirmation time, including consumption since opening the editor.
  adjustSupply(kind: SupplyKind, delta: number): boolean {
    if (!Number.isFinite(delta) || delta === 0) return false;
    const next = this.stock(kind) + delta;
    if (next < -0.000001 || next > supplyCapacity(kind) + 0.000001) return false;
    const amount = bound(next, 0, supplyCapacity(kind));
    const reason = kind === SupplyKind.Water ? 'water' : kind === SupplyKind.Beans ? 'beans' : 'milk';
    const name = kind === SupplyKind.Water ? '清水' : kind === SupplyKind.Beans ? '咖啡豆' : '鲜奶';
    const unit = kind === SupplyKind.Beans ? 'g' : 'ml';
    if (kind === SupplyKind.Water) {
      this.state.water = amount;
      this.checkLowWater();
    } else if (kind === SupplyKind.Beans) this.state.beans = amount;
    else this.state.milkStock = amount;
    this.log(name + (delta > 0 ? '已补充' : '已取出'),
      `${delta > 0 ? '+' : ''}${delta}${unit} · 剩余 ${Math.round(amount * 10) / 10}${unit}`, 'info');
    if (kind === SupplyKind.Water && amount === 0) this.onWaterEmpty();
    else if (delta > 0 && this.state.phase === 'paused' && this.state.pauseReason === reason) {
      if (this.rules.autoResume) this.resume();
      else this.state.message = '已补充' + name + '，点击继续制作';
    }
    return true;
  }

  addWater(amount: number): void {
    if (Number.isFinite(amount) && amount > 0) {
      this.adjustSupply(SupplyKind.Water, Math.min(amount, 1200 - this.state.water));
    }
  }

  addBeans(): void { this.adjustSupply(SupplyKind.Beans, 250 - this.state.beans); }
  addMilk(): void { this.adjustSupply(SupplyKind.Milk, 800 - this.state.milkStock); }

  simulateWaterShortage(): void {
    this.state.water = 0;
    this.checkLowWater();
    this.log('模拟水位传感器', '水位输入为0ml，触发缺水场景', 'warning');
    this.onWaterEmpty();
  }

  private onWaterEmpty(): void {
    if (this.isActive()) {
      this.suspend('water', '检测到缺水，制作已暂停；补水后继续');
    } else if (this.state.phase === 'paused' && this.state.pauseReason !== 'manual') {
      this.state.pauseReason = 'water';
      this.state.message = '水箱缺水，请补水后继续';
    } else if (this.state.phase !== 'paused') {
      this.state.message = '水箱已空，请补充清水';
    }
  }

  setRules(rules: RuleConfig): void {
    const next = new RuleConfig();
    next.autoResume = rules.autoResume;
    next.keepWarm = rules.keepWarm;
    next.lowWaterReminder = rules.lowWaterReminder;
    next.lowWaterThreshold = bound(rules.lowWaterThreshold, 0, 500);
    next.keepWarmMinutes = Math.round(bound(rules.keepWarmMinutes, 1, 30));
    // Duration edits configure the next cup. An active timer must not jump
    // while a slider is being edited; toggling warmth back on starts a new timer.
    const restartWarm = next.keepWarm && !this.rules.keepWarm;
    if (next.lowWaterReminder !== this.rules.lowWaterReminder || next.lowWaterThreshold !== this.rules.lowWaterThreshold) {
      this.lowWaterAlerted = false;
    }
    if (!next.keepWarm && this.state.keepWarmRemaining > 0) {
      this.state.keepWarmRemaining = 0;
      this.log('保温已关闭', '已停止60℃保温，咖啡机进入自然降温', 'info');
    }
    this.rules = next;
    if (restartWarm && (this.state.phase === 'done' || this.state.resumePhase === 'done')) {
      this.startKeepWarm();
    }
    this.checkLowWater();
    this.log('自动规则已更新', `补水自动续做${next.autoResume ? '开启' : '关闭'} · 完成后保温${next.keepWarm ? '开启' : '关闭'}`, 'info');
    // Editing an enabled rule is also an input event. Re-evaluate an already
    // replenished resource pause, while a deliberate manual pause stays paused.
    if (next.autoResume && this.state.phase === 'paused' && this.state.pauseReason !== 'manual') {
      this.resume();
    }
  }

  restoreHistory(records: BrewRecord[]): void {
    this.history = records.filter((record: BrewRecord) => record.id.length > 0 && record.name.length > 0 &&
      Number.isFinite(record.temperature) && record.temperature >= 80 && record.temperature <= 98 &&
      Number.isFinite(record.seconds) && record.seconds > 0).slice(0, 30);
    this.state.totalCups = this.history.length;
  }

  restoreSupplies(water: number, beans: number, milk: number): void {
    if (this.isActive() || this.state.phase === 'paused') {
      return;
    }
    this.state.water = bound(water, 0, 1200);
    this.state.beans = bound(beans, 0, 250);
    this.state.milkStock = bound(milk, 0, 800);
    this.checkLowWater();
  }

  reviewRecord(id: string, rating: number, taste: string, note: string): boolean {
    const trimmedNote = note.trim();
    if (!Number.isInteger(rating) || rating < 1 || rating > 5 ||
      (taste !== '偏苦' && taste !== '刚好' && taste !== '偏淡') || trimmedNote.length > 80) {
      return false;
    }
    const record = this.history.find((item: BrewRecord) => item.id === id);
    if (record === undefined) {
      return false;
    }
    record.rating = rating;
    record.taste = taste;
    record.note = trimmedNote;
    this.log('咖啡口感已记录', `${record.name} · ${rating}星 · ${taste}`, 'success');
    return true;
  }

  private isActive(): boolean {
    return this.state.phase === 'heating' || this.state.phase === 'extracting' ||
      this.state.phase === 'milk' || this.state.phase === 'frothing';
  }

  private frothSeconds(): number {
    return this.state.foamLevel === 1 ? 4 : 8;
  }

  private checkLowWater(): void {
    this.state.lowWater = this.rules.lowWaterReminder && this.state.water <= this.rules.lowWaterThreshold;
    if (!this.state.lowWater) {
      this.lowWaterAlerted = false;
      return;
    }
    if (!this.lowWaterAlerted) {
      this.lowWaterAlerted = true;
      this.log('低水位提醒', `当前${Math.round(this.state.water)}ml ≤ 阈值${this.rules.lowWaterThreshold}ml，请及时补水；制作可继续`, 'warning');
    }
  }

  private startKeepWarm(): void {
    this.state.keepWarmRemaining = this.rules.keepWarmMinutes * 60;
    this.log('保温已启动', `60℃保温${this.rules.keepWarmMinutes}分钟，到时自动停止`, 'info');
  }

  private beanRequirement(strength: number): number {
    return 5 + strength * 4;
  }

  private suspend(reason: string, message: string): void {
    this.state.resumePhase = this.state.phase;
    this.state.phase = 'paused';
    this.state.pauseReason = reason;
    this.state.message = message;
    this.log(reason === 'manual' ? '手动暂停' : '安全联锁 · 已暂停', message, 'warning');
  }

  private updateProgress(): void {
    const heatRange = Math.max(1, this.state.targetTemperature - this.initialTemperature);
    const heat = this.state.temperature >= this.state.targetTemperature ? 30 :
      bound((this.state.temperature - this.initialTemperature) / heatRange, 0, 1) * 30;
    const extractWeight = this.state.targetMilk > 0 ? 45 : 70;
    const coffee = this.state.extracted / this.state.targetWater * extractWeight;
    const milkWeight = this.state.foamLevel > 0 ? 15 : 25;
    const milk = this.state.targetMilk > 0 ? this.state.milkAdded / this.state.targetMilk * milkWeight : 0;
    const foam = this.state.foamLevel > 0 ? this.state.foamProgress / 100 * 10 : 0;
    this.state.progress = Math.min(99, Math.max(this.state.progress, heat + coffee + milk + foam));
  }

  private finish(): void {
    if (this.state.phase === 'done') {
      return;
    }
    this.state.phase = 'done';
    this.state.progress = 100;
    this.state.totalCups += 1;
    this.state.message = '一杯刚好，享受你的咖啡时光';
    if (this.rules.keepWarm) {
      this.startKeepWarm();
    }
    const record = new BrewRecord();
    this.brewSequence += 1;
    record.id = `${Date.now()}-${this.brewSequence}`;
    record.name = this.state.recipeName;
    record.time = new Date().toLocaleString();
    record.temperature = this.state.targetTemperature;
    record.strength = this.state.strength;
    record.milk = this.state.targetMilk;
    record.water = this.state.targetWater;
    record.seconds = this.state.elapsed;
    record.cupSize = this.state.cupSize;
    record.foam = this.state.foamLevel;
    this.history.unshift(record);
    this.history = this.history.slice(0, 30);
    this.log('制作完成 · ' + this.state.recipeName,
      `含奶沫约${record.water + record.milk + foamVolume(record.foam)}ml，用时${record.seconds}s，已保存至咖啡记录`, 'success');
  }

  private log(title: string, detail: string, kind: string): void {
    const event = new MachineEvent();
    this.eventSequence += 1;
    event.id = this.eventSequence;
    event.time = clockText();
    event.title = title;
    event.detail = detail;
    event.kind = kind;
    this.events.unshift(event);
    this.events = this.events.slice(0, 40);
  }
}

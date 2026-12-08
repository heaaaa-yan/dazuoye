import { common } from '@kit.AbilityKit';
import { CoffeeMachine, MachineSnapshot, Recipe, defaultRecipes, BrewRecord, MachineEvent, RuleConfig,
  foamVolume, recipeVolume, validateRecipe, tunedRecipe, SupplyKind, supplyCapacity } from '../model/CoffeeMachine';
import { RecipeBook } from '../model/RecipeBook';
import { CoffeeStorage, StoredCoffeeData } from '../service/CoffeeStorage';
import { CoffeeMachineView } from '../components/CoffeeMachineView';
import { RecipeCup } from '../components/RecipeCup';
import { BlendPreview } from '../components/BlendPreview';

@Entry
@Component
struct Index {
  @State page: number = 0;
  @State machineState: MachineSnapshot = new MachineSnapshot();
  @State temperature: number = 92;
  @State strength: number = 3;
  @State milkAmount: number = 140;
  @State waterAmount: number = 120;
  @State numberEditorOpen: boolean = false;
  @State numberDraft: string = '';
  @State showNumberPad: boolean = false;
  @State inputLabel: string = '';
  @State inputUnit: string = '';
  @State inputError: string = '';
  @State editingStock: boolean = false;
  @State addingStock: boolean = true;
  @State stockKind: SupplyKind = SupplyKind.Water;
  private parameterKind: number = 0;
  @State recipeName: string = '晨光拿铁';
  @State selectedId: string = 'latte';
  @State cupSize: number = 350;
  @State foam: number = 0;
  @State defaultRecipeId: string = '';
  @State editingId: string = '';
  @State editorOpen: boolean = false;
  @State reviewId: string = '';
  @State reviewName: string = '';
  @State reviewRating: number = 5;
  @State reviewTaste: string = '刚好';
  @State reviewNote: string = '';
  @State savedRecipes: Recipe[] = [];
  @State history: BrewRecord[] = [];
  @State events: MachineEvent[] = [];
  @State autoResume: boolean = true;
  @State keepWarm: boolean = false;
  @State lowWaterReminder: boolean = true;
  @State lowWaterThreshold: number = 200;
  @State keepWarmMinutes: number = 10;
  @State pulse: boolean = false;
  @State ready: boolean = false;
  @State notice: string = '';
  @State storageLabel: string = '正在读取本地记录';
  @StorageLink('appForeground') @Watch('onForegroundChanged') appForeground: boolean = true;
  private machine: CoffeeMachine = new CoffeeMachine();
  private storage: CoffeeStorage = new CoffeeStorage();
  private recipeBook: RecipeBook = new RecipeBook();
  private presets: Recipe[] = defaultRecipes();
  private timerId: number = -1;
  private saveTimer: number = -1;
  private toastTimer: number = -1;
  private tickCount: number = 0;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.restore();
    this.timerId = setInterval(() => {
      const previous = this.machineState.phase;
      this.machine.tick();
      this.pulse = !this.pulse;
      this.refresh();
      this.tickCount++;
      if (previous !== this.machineState.phase || (this.isBusy() && this.tickCount % 10 === 0)) this.persist();
      if (previous !== 'done' && this.machineState.phase === 'done') this.tell('这一杯刚好，享受你的咖啡时光。');
    }, 500);
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) clearInterval(this.timerId);
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer);
    if (this.toastTimer >= 0) clearTimeout(this.toastTimer);
    this.machine.pause();
    this.refresh();
    this.persist();
  }

  private onForegroundChanged(): void {
    if (!this.appForeground && this.ready) {
      if (this.isBusy()) {
        this.machine.pause(); this.refresh();
        this.tell('应用进入后台，已安全暂停；回来后可继续。');
      }
      this.persist();
    }
  }

  private async restore(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const data = await this.storage.load(context);
    this.recipeBook = new RecipeBook(data.recipes, data.defaultRecipeId);
    this.syncBook();
    this.temperature = data.temperature; this.strength = data.strength;
    this.milkAmount = data.milkAmount; this.waterAmount = data.waterAmount;
    this.recipeName = data.recipeName; this.selectedId = '';
    this.cupSize = data.cupSize; this.foam = data.foam;
    this.autoResume = data.rules.autoResume; this.keepWarm = data.rules.keepWarm;
    this.lowWaterReminder = data.rules.lowWaterReminder;
    this.lowWaterThreshold = data.rules.lowWaterThreshold;
    this.keepWarmMinutes = data.rules.keepWarmMinutes;
    this.machine.setRules(data.rules); this.machine.restoreHistory(data.history);
    this.machine.restoreSupplies(data.water, data.beans, data.milk); this.refresh();
    this.storageLabel = this.storage.available ? '配方与日记 · 自动保存在本机' : '本次体验可用 · 本地存储暂不可用';
    this.ready = true;
    const favoriteStart = this.recipeBook.find(this.defaultRecipeId);
    if (favoriteStart !== undefined) this.choose(favoriteStart);
    if (this.storage.loadWarning.length > 0) this.tell(this.storage.loadWarning);
  }

  private refresh(): void {
    this.machineState = this.machine.snapshot();
    this.history = this.machine.history.slice(); this.events = this.machine.events.slice();
  }

  private async persist(): Promise<void> {
    if (!this.ready) return;
    const data = new StoredCoffeeData();
    data.recipes = this.recipeBook.recipes; data.history = this.machine.history.slice(); data.rules = this.machine.rules;
    data.water = this.machineState.water; data.beans = this.machineState.beans; data.milk = this.machineState.milkStock;
    data.temperature = this.temperature; data.strength = this.strength;
    data.milkAmount = this.milkAmount; data.waterAmount = this.waterAmount; data.recipeName = this.recipeName;
    data.cupSize = this.cupSize; data.foam = this.foam; data.defaultRecipeId = this.defaultRecipeId;
    try {
      await this.storage.save(data); this.storageLabel = '配方与日记 · 自动保存在本机';
    } catch (error) {
      this.storageLabel = '保存未完成 · 点击这里重试'; this.tell('本地保存失败，可点击底部保存状态重试。');
    }
  }

  private saveSoon(): void {
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer);
    this.saveTimer = setTimeout(() => { this.persist(); }, 350);
  }

  private tell(message: string): void {
    this.notice = message;
    if (this.toastTimer >= 0) clearTimeout(this.toastTimer);
    this.toastTimer = setTimeout(() => { this.notice = ''; }, 4200);
  }

  private isBusy(): boolean {
    return this.machineState.phase === 'heating' || this.machineState.phase === 'extracting' ||
      this.machineState.phase === 'milk' || this.machineState.phase === 'frothing' || this.machineState.phase === 'paused';
  }

  private choose(recipe: Recipe): void {
    if (!this.ready) return;
    if (this.isBusy()) { this.tell('当前这杯正在制作，完成后再调配方。'); return; }
    this.editingId = ''; this.editorOpen = false;
    this.temperature = recipe.temperature; this.strength = recipe.strength;
    this.milkAmount = recipe.milk; this.waterAmount = recipe.water;
    this.cupSize = recipe.cupSize; this.foam = recipe.foam;
    this.recipeName = recipe.name; this.selectedId = recipe.id; this.saveSoon();
  }

  private brew(): void {
    if (this.machineState.phase === 'paused') this.machine.resume();
    else if (this.isBusy()) this.machine.pause();
    else {
      const name = this.recipeName.trim().length > 0 ? this.recipeName.trim() : '我的特调';
      const recipe = this.currentRecipe(); recipe.name = name;
      const started = this.machine.start(recipe);
      if (!started) this.tell(this.machine.snapshot().message);
    }
    this.refresh(); this.persist();
    if (this.machineState.phase === 'idle' || this.machineState.phase === 'paused') this.tell(this.machineState.message);
  }

  private saveRecipe(): void {
    if (!this.ready || this.isBusy()) return;
    const recipe = this.currentRecipe();
    const error = this.editingId.length > 0 ? this.recipeBook.update(this.editingId, recipe) : this.recipeBook.create(recipe);
    if (error.length > 0) { this.tell(error); return; }
    this.syncBook(); this.editorOpen = false;
    this.selectedId = this.editingId.length > 0 ? this.editingId : this.recipeBook.recipes[this.recipeBook.recipes.length - 1].id;
    this.editingId = ''; this.persist();
    this.tell('配方已保存，收藏、默认设置和比例都会留在本机。');
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  private currentRecipe(): Recipe {
    const recipe = new Recipe(this.selectedId, this.recipeName.trim(), '我的专属 · 刚好合口味',
      this.temperature, this.strength, this.milkAmount, this.waterAmount);
    recipe.cupSize = this.cupSize; recipe.foam = this.foam;
    return recipe;
  }

  private syncBook(): void {
    this.savedRecipes = this.recipeBook.sorted(); this.defaultRecipeId = this.recipeBook.defaultId;
  }

  private openEditor(recipe?: Recipe): void {
    if (!this.ready || this.isBusy()) { this.tell('请先完成当前这杯，再编辑配方。'); return; }
    if (recipe !== undefined) this.choose(recipe);
    else { this.recipeName = ''; this.selectedId = ''; this.temperature = 88; this.strength = 2;
      this.waterAmount = 120; this.milkAmount = 160; this.cupSize = 350; this.foam = 0; }
    this.editingId = recipe === undefined ? '' : recipe.id;
    this.editorOpen = true; this.navigate(1);
  }

  private copyRecipe(recipe: Recipe): void {
    if (!this.ready) return;
    const error = this.recipeBook.duplicate(recipe);
    if (error.length > 0) { this.tell(error); return; }
    this.syncBook(); this.persist(); this.tell('副本已加入我的配方，可以再编辑成你的口味。');
  }

  private deleteRecipe(recipe: Recipe): void {
    this.getUIContext().showAlertDialog({ title: '删除「' + recipe.name + '」？',
      message: '只移除这个自定义配方，已经完成的咖啡日记仍然保留。',
      primaryButton: { value: '保留', action: () => {} },
      secondaryButton: { value: '删除配方', action: () => {
        this.recipeBook.remove(recipe.id); this.syncBook(); this.persist(); this.tell('配方已删除。');
      } } });
  }

  private openReview(record: BrewRecord): void {
    this.reviewId = record.id; this.reviewName = record.name;
    this.reviewRating = record.rating > 0 ? record.rating : 5;
    this.reviewTaste = record.taste.length > 0 ? record.taste : '刚好'; this.reviewNote = record.note;
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 250 } });
  }

  private saveReview(): void {
    if (this.machine.reviewRecord(this.reviewId, this.reviewRating, this.reviewTaste, this.reviewNote)) {
      this.reviewId = ''; this.refresh(); this.persist(); this.tell('这一杯的评分和口味感受已记下。');
    } else this.tell('评价未保存，请检查评分或重新选择记录。');
  }

  private recordRecipe(record: BrewRecord): Recipe {
    const recipe = new Recipe('history', record.name, '来自咖啡日记', record.temperature, record.strength, record.milk, record.water);
    recipe.cupSize = record.cupSize; recipe.foam = record.foam;
    return recipe;
  }

  private openSupply(kind: SupplyKind): void {
    if (!this.ready) return;
    this.editingStock = true;
    this.stockKind = kind;
    this.addingStock = this.machine.adjustmentLimit(kind, true) > 0;
    this.inputLabel = kind === SupplyKind.Water ? '清水' : kind === SupplyKind.Beans ? '咖啡豆' : '鲜奶';
    this.inputUnit = kind === SupplyKind.Beans ? 'g' : 'ml';
    this.showNumberPad = false; this.numberDraft = ''; this.inputError = ''; this.numberEditorOpen = true;
  }

  private openParameter(kind: number, label: string): void {
    if (!this.ready || this.isBusy()) return;
    this.editingStock = false; this.parameterKind = kind;
    this.inputLabel = label;
    this.inputUnit = kind === 0 ? '°C' : kind === 1 ? '档' : 'ml';
    this.showNumberPad = false; this.numberDraft = ''; this.inputError = ''; this.numberEditorOpen = true;
  }

  private inputMin(): number {
    if (this.editingStock) return 1;
    return [80, 1, 0, 30][this.parameterKind];
  }

  private inputMax(): number {
    if (this.editingStock) return this.machine.adjustmentLimit(this.stockKind, this.addingStock);
    return [98, 5, 250, 300][this.parameterKind];
  }

  private currentInputValue(): number {
    if (this.editingStock) return this.supplyValue(this.stockKind);
    return [this.temperature, this.strength, this.milkAmount, this.waterAmount][this.parameterKind];
  }

  private confirmNumber(): void {
    if (!this.numberEditorOpen) return;
    const raw = this.numberDraft.trim();
    const value = Number(raw);
    const min = this.inputMin();
    const max = this.inputMax();
    if (max < min) {
      this.inputError = this.addingStock ? '当前已无可补充的整单位空间。' : '当前没有可取出的整单位原料。';
      return;
    }
    if (!/^\d+$/.test(raw) || !Number.isInteger(value) || value < min || value > max) {
      this.inputError = `请输入 ${min}–${max} ${this.inputUnit} 的整数。`;
      return;
    }
    if (this.editingStock) {
      if (!this.machine.adjustSupply(this.stockKind, this.addingStock ? value : -value)) {
        this.inputError = '库存已变化，请按当前可用数量修改。'; return;
      }
      this.refresh(); this.persist();
      this.tell(`已${this.addingStock ? '补充' : '取出'}${this.inputLabel} ${value}${this.inputUnit}。`);
    } else {
      if (!this.ready || this.isBusy()) { this.inputError = '制作中，请完成后再修改参数。'; return; }
      if (this.parameterKind === 0) this.temperature = value;
      else if (this.parameterKind === 1) this.strength = value;
      else if (this.parameterKind === 2) this.milkAmount = value;
      else this.waterAmount = value;
      this.selectedId = ''; this.saveSoon();
    }
    this.numberEditorOpen = false;
  }

  private updateRules(): void {
    const rules = new RuleConfig(); rules.autoResume = this.autoResume; rules.keepWarm = this.keepWarm;
    rules.lowWaterReminder = this.lowWaterReminder; rules.lowWaterThreshold = this.lowWaterThreshold;
    rules.keepWarmMinutes = this.keepWarmMinutes;
    this.machine.setRules(rules); this.refresh(); this.persist();
  }

  private phaseLabel(): string {
    if (this.machineState.phase === 'heating') return '升温中';
    if (this.machineState.phase === 'extracting') return '萃取中';
    if (this.machineState.phase === 'milk') return '注奶中';
    if (this.machineState.phase === 'frothing') return '打奶沫';
    if (this.machineState.phase === 'paused') return '已暂停';
    if (this.machineState.phase === 'done') return '制作完成';
    return '准备就绪';
  }

  private buttonLabel(): string {
    if (!this.ready) return '正在准备咖啡机…';
    if (this.machineState.phase === 'paused') return '▶  继续制作';
    if (this.isBusy()) return 'Ⅱ  暂停制作';
    return this.machineState.phase === 'done' ? '再来一杯  →' : '开始制作  →';
  }

  private navigate(index: number): void {
    if (index !== 1) { this.editorOpen = false; this.editingId = ''; }
    this.page = index; this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  @Builder
  sectionTitle(title: string, caption: string) {
    Row() {
      Text(title).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#302A25')
      Blank()
      Text(caption === 'SAVED_COUNT' ? `${this.savedRecipes.length} / 12` : caption)
        .fontSize(10).fontColor('#A28D77').letterSpacing(1)
    }.width('100%').margin({ top: 24, bottom: 14 })
  }

  @Builder
  header() {
    Row({ space: 10 }) {
      Stack() {
        Rect().width(34).height(34).fill('#70513A').radius(12)
        Ellipse().width(12).height(21).fill('#F1DEC3').rotate({ angle: 35 })
        Rect().width(1.5).height(19).fill('#70513A').rotate({ angle: 35 })
      }.width(34).height(34)
      Column({ space: 2 }) {
        Text('一杯刚好').fontSize(21).fontWeight(FontWeight.Bold).fontColor('#302A25').letterSpacing(2)
        Text('JUST RIGHT COFFEE').fontSize(8).fontColor('#A38A71').letterSpacing(1.6)
      }.alignItems(HorizontalAlign.Start)
      Blank()
      Row({ space: 5 }) {
        Circle().width(5).height(5).fill('#819A75')
        Text('模拟设备在线').fontSize(10).fontColor('#738366')
      }.padding({ left: 9, right: 9, top: 7, bottom: 7 }).backgroundColor('#E9EDE1').borderRadius(20)
    }.width('100%').padding({ left: 22, right: 22, top: 15, bottom: 14 })
  }

  @Builder
  heroMetric(label: string, kind: number) {
    Column({ space: 5 }) {
      Text(kind === 0 ? `${Math.round(this.machineState.temperature)}°C` : kind === 1 ?
        `${this.isBusy() ? this.machineState.targetTemperature : this.temperature}°C` : `${this.machineState.progress}%`)
        .fontSize(20).fontWeight(FontWeight.Medium).fontColor('#EBD9BD')
      Text(label).fontSize(10).fontColor('#AE9A82')
    }.layoutWeight(1)
  }

  @Builder
  hero() {
    Column({ space: 0 }) {
      Row() {
        Column({ space: 5 }) {
          Text('SLOW DOWN. SIP HAPPY.').fontSize(9).letterSpacing(1.7).fontColor('#AB9274')
          Text('把今天，调成刚好。').fontSize(25).fontWeight(FontWeight.Bold).fontColor('#352B23')
        }.alignItems(HorizontalAlign.Start)
        Blank()
        Column({ space: 1 }) {
          Text('☀').fontSize(28).fontColor('#BC9463')
          Text('调配 ↓').fontSize(9).fontColor('#A28661')
        }.onClick(() => { this.scroller.scrollTo({ xOffset: 0, yOffset: 520, animation: { duration: 350 } }); })
      }.width('100%').margin({ top: 8, bottom: 18 })
      Column({ space: 0 }) {
        Row() {
          Column({ space: 5 }) {
            Text('你的私人咖啡角').fontSize(11).fontColor('#BFA88B')
            Text(this.isBusy() || this.machineState.phase === 'done' ? this.machineState.recipeName : this.recipeName)
              .fontSize(23).fontWeight(FontWeight.Bold).fontColor('#F6EDDF').maxLines(1)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Text('●  ' + this.phaseLabel()).fontSize(10)
            .fontColor(this.machineState.phase === 'paused' ? '#F2BA8E' : '#C0D1AF')
            .padding({ left: 10, right: 10, top: 7, bottom: 7 }).backgroundColor('#0DFFFFFF').borderRadius(20)
        }.width('100%').padding({ left: 22, right: 20, top: 20 })
        CoffeeMachineView({ phase: this.machineState.phase, temperature: this.machineState.temperature,
          target: this.isBusy() ? this.machineState.targetTemperature : this.temperature,
          water: this.machineState.water, extracted: this.machineState.extracted,
          targetWater: this.machineState.targetWater, milkAdded: this.machineState.milkAdded, pulse: this.pulse,
          cupSize: this.isBusy() || this.machineState.phase === 'done' ? this.machineState.cupSize : this.cupSize,
          foamLevel: this.machineState.foamLevel, foamProgress: this.machineState.foamProgress })
          .margin({ top: 1, bottom: -3 })
        Row() {
          this.heroMetric('实时水温', 0)
          Rect().width(1).height(27).fill('#17FFFFFF')
          this.heroMetric('目标温度', 1)
          Rect().width(1).height(27).fill('#17FFFFFF')
          this.heroMetric('制作进度', 2)
        }.width('100%').padding({ bottom: 18, top: 8 })
        if (this.isBusy() || this.machineState.phase === 'done') {
          Progress({ value: this.machineState.progress, total: 100, type: ProgressType.Linear })
            .color('#C89E6C').backgroundColor('#15FFFFFF').width('100%').height(3)
        }
      }.width('100%').backgroundColor('#302923').borderRadius(24).clip(true)
      Row({ space: 7 }) {
        Text(this.machineState.phase === 'paused' ? '!' : '↳').fontSize(16).fontColor('#AE8151').fontWeight(FontWeight.Bold)
        Text(this.machineState.message).fontSize(11).lineHeight(17).fontColor('#8D7964').layoutWeight(1)
      }.width('100%').padding({ left: 5, top: 11, right: 5 })
      if (this.machineState.lowWater) {
        Text(`水量低于 ${this.lowWaterThreshold}ml，点清水卡片即可补充。`).fontSize(11).fontColor('#B07845')
          .width('100%').padding({ top: 7 })
      }
      if (this.machineState.keepWarmRemaining > 0) {
        Text(`机内保温 60°C · 剩余 ${Math.ceil(this.machineState.keepWarmRemaining / 60)} 分钟`)
          .fontSize(11).fontColor('#84906D').width('100%').padding({ top: 7 })
      }
      if (this.machineState.phase === 'done') {
        Text('这一杯口味如何？去评分与记录 →').fontSize(12).fontColor('#8D6943').width('100%')
          .padding({ top: 9 }).onClick(() => {
            this.navigate(3); if (this.history.length > 0) this.openReview(this.history[0]);
          })
      }
      if (this.isBusy()) {
        Row({ space: 10 }) {
          Button('模拟缺水', { type: ButtonType.Normal }).fontSize(11).height(32).layoutWeight(1)
            .fontColor('#A27A50').backgroundColor('#EDE1CF').borderRadius(10)
            .onClick(() => { this.machine.simulateWaterShortage(); this.refresh(); this.persist(); this.tell(this.machineState.message); })
          Button('手动补水', { type: ButtonType.Normal }).fontSize(11).height(32).layoutWeight(1)
            .fontColor('#667A62').backgroundColor('#E5E9DD').borderRadius(10).onClick(() => { this.openSupply(SupplyKind.Water); })
        }.width('100%').margin({ top: 11 })
      }
    }
  }

  private supplyValue(kind: number): number {
    return kind === 0 ? this.machineState.water : kind === 1 ? this.machineState.beans : this.machineState.milkStock;
  }

  @Builder
  supply(name: string, capacity: number, unit: string, color: string, kind: SupplyKind) {
    Column({ space: 9 }) {
      Row() {
        Text(name).fontSize(11).fontColor('#8A7968')
        Blank()
        Text('调量').fontSize(11).fontColor('#806548')
      }.width('100%')
      Row({ space: 2 }) {
        Text(`${Math.round(this.supplyValue(kind))}`).fontSize(19).fontWeight(FontWeight.Bold).fontColor('#46372B')
        Text(unit).fontSize(9).fontColor('#9B8C7A').margin({ top: 6 })
      }.width('100%')
      Progress({ value: this.supplyValue(kind), total: capacity, type: ProgressType.Linear })
        .color(this.supplyValue(kind) < capacity * 0.1 ? '#C27C54' : color).backgroundColor('#EEE6D9').height(3).width('100%')
    }.layoutWeight(1).padding(13).backgroundColor('#FFFDF8').borderRadius(16)
      .onClick(() => { this.openSupply(kind); }).accessibilityText(`${name}，手动补充或取出`)
  }

  @Builder
  supplies() {
    Row({ space: 10 }) {
      this.supply('清水', supplyCapacity(SupplyKind.Water), 'ml', '#8AA79D', SupplyKind.Water)
      this.supply('咖啡豆', supplyCapacity(SupplyKind.Beans), 'g', '#B1936D', SupplyKind.Beans)
      this.supply('鲜奶', supplyCapacity(SupplyKind.Milk), 'ml', '#C3B28B', SupplyKind.Milk)
    }.width('100%').margin({ top: 16 })
  }

  @Builder
  parameter(label: string, kind: number) {
    Column({ space: 6 }) {
      Row() {
        Text(label).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#514233')
        Blank()
        Text('手输').fontSize(12).fontColor('#795636').padding(8)
        Text(kind === 0 ? `${this.temperature}°C` : kind === 1 ? `${this.strength} / 5` :
          kind === 2 ? `${this.milkAmount} ml` : `${this.waterAmount} ml`)
          .fontSize(19).fontWeight(FontWeight.Bold).fontColor('#795636')
      }.width('100%').enabled(this.ready && !this.isBusy()).onClick(() => { this.openParameter(kind, label); })
      if (kind === 0) {
        Slider({ value: this.temperature, min: 80, max: 98, step: 1 }).selectedColor('#99734C')
          .trackColor('#EBE2D5').blockColor('#FFFFFF').showTips(true).width('100%').enabled(this.ready && !this.isBusy())
          .onChange((v: number) => { this.temperature = Math.round(v); this.selectedId = ''; this.saveSoon(); })
      } else if (kind === 1) {
        Slider({ value: this.strength, min: 1, max: 5, step: 1 }).selectedColor('#99734C')
          .trackColor('#EBE2D5').blockColor('#FFFFFF').showSteps(true).width('100%').enabled(this.ready && !this.isBusy())
          .onChange((v: number) => { this.strength = Math.round(v); this.selectedId = ''; this.saveSoon(); })
      } else if (kind === 2) {
        Slider({ value: this.milkAmount, min: 0, max: 250, step: 10 }).selectedColor('#99734C')
          .trackColor('#EBE2D5').blockColor('#FFFFFF').showTips(true).width('100%').enabled(this.ready && !this.isBusy())
          .onChange((v: number) => { this.milkAmount = Math.round(v); this.selectedId = ''; this.saveSoon(); })
      } else {
        Slider({ value: this.waterAmount, min: 30, max: 300, step: 10 }).selectedColor('#99734C')
          .trackColor('#EBE2D5').blockColor('#FFFFFF').showTips(true).width('100%').enabled(this.ready && !this.isBusy())
          .onChange((v: number) => { this.waterAmount = Math.round(v); this.selectedId = ''; this.saveSoon(); })
      }
      Text(kind === 0 ? '80°C 温和柔润                         98°C 饱满醇厚' :
        kind === 1 ? '轻盈 1                                      5 浓郁' :
        kind === 2 ? (this.milkAmount === 0 ? '不加奶，感受咖啡本味' : '每一口，都多一点绵密') :
        `含奶沫约 ${recipeVolume(this.currentRecipe())}ml / ${this.cupSize}ml 杯`)
        .fontSize(10).fontColor('#A3917C').width('100%')
    }.width('100%').padding({ left: 16, right: 16, top: 14, bottom: 13 }).backgroundColor('#FFFDF8').borderRadius(17)
  }

  @Builder
  dashboard() {
    this.hero()
    this.supplies()
    this.sectionTitle('这一杯，你说了算', 'MAKE IT YOURS')
    BlendPreview({ water: this.waterAmount, milk: this.milkAmount, strength: this.strength,
      cupSize: this.cupSize, foam: this.foam, temperature: this.temperature })
    this.cupAndFoam()
    Scroll() {
      Row({ space: 8 }) {
        ForEach(this.presets, (recipe: Recipe) => {
          Text(recipe.name).fontSize(12).fontColor(this.selectedId === recipe.id ? '#FFF8EB' : '#88725C')
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .backgroundColor(this.selectedId === recipe.id ? '#806041' : '#EBE4D7').borderRadius(20)
            .onClick(() => { this.choose(recipe); })
        }, (recipe: Recipe) => recipe.id)
      }
    }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).margin({ top: 12, bottom: 12 })
    Column({ space: 10 }) {
      this.parameter('萃取水温', 0)
      this.parameter('咖啡浓度', 1)
      this.parameter('奶量', 2)
      this.parameter('萃取水量', 3)
    }.width('100%')
    Row({ space: 10 }) {
      Text('♡').fontSize(20).fontColor('#A78560')
      Text('喜欢这个比例？存进你的配方集').fontSize(12).fontColor('#907A61').layoutWeight(1)
      Text('去保存 →').fontSize(12).fontColor('#7E5D3B')
    }.padding({ top: 18, bottom: 10 }).width('100%').onClick(() => {
      this.editingId = ''; this.editorOpen = true; this.navigate(1);
    })
    if (this.isBusy()) {
      this.sectionTitle('制作现场', 'LIVE BREW')
      this.processSteps()
      Button('结束本次制作', { type: ButtonType.Normal }).width('100%').height(40).backgroundColor('#EDE3D5')
        .fontColor('#97795A').borderRadius(12).margin({ top: 12 }).onClick(() => {
          this.getUIContext().showAlertDialog({ title: '结束这一杯？', message: '已消耗的原料不会返还，当前制作进度将清零。',
            autoCancel: true, primaryButton: { value: '继续制作', action: () => {} },
            secondaryButton: { value: '结束制作', action: () => { this.machine.cancel(); this.refresh(); this.persist(); } } });
        })
    }
  }

  private stepActive(index: number): boolean {
    const phase = this.machineState.phase === 'paused' ? this.machineState.resumePhase : this.machineState.phase;
    if (index === 0) return phase !== 'idle';
    if (index === 1) return phase === 'extracting' || phase === 'milk' || phase === 'frothing' || phase === 'done';
    if (index === 2) return phase === 'milk' || phase === 'frothing' || phase === 'done';
    if (index === 3 && this.machineState.foamLevel > 0) return phase === 'frothing' || phase === 'done';
    return phase === 'done';
  }

  @Builder
  processSteps() {
    Row({ space: 5 }) {
      ForEach(this.machineState.foamLevel > 0 ? ['加热', '萃取', '注奶', '打奶沫', '完成'] : ['加热', '萃取', '注奶', '完成'], (label: string, index: number) => {
        Column({ space: 6 }) {
          Text(`${index + 1}`).fontSize(12).fontColor('#FFF8EC').width(26).height(26).textAlign(TextAlign.Center)
            .backgroundColor(this.stepActive(index) ? '#8F744E' : '#D6CCBB').borderRadius(13)
          Text(label).fontSize(10).fontColor(this.stepActive(index) ? '#775D3E' : '#B3A48F')
        }.layoutWeight(1)
      })
    }.padding(17).backgroundColor('#FFFDF8').borderRadius(16).width('100%')
    Text(`已用时 ${this.machineState.elapsed.toFixed(1)}s · 咖啡 ${Math.round(this.machineState.extracted)}ml · 奶 ${Math.round(this.machineState.milkAdded)}ml`)
      .fontSize(11).fontColor('#988168').margin({ top: 10 })
  }

  @Builder
  cupAndFoam() {
    Column({ space: 12 }) {
      Row() {
        Text('选一只杯子').fontSize(13).fontWeight(FontWeight.Medium).fontColor('#7E6244')
        Blank()
        Text('容量包含奶沫空间').fontSize(10).fontColor('#B39C7F')
      }.width('100%')
      Row({ space: 8 }) {
        ForEach([200, 350, 500], (capacity: number) => {
          Text(`${capacity === 200 ? '小杯' : capacity === 350 ? '中杯' : '大杯'} ${capacity}ml`)
            .fontSize(11).fontColor(this.cupSize === capacity ? '#FFF7E8' : '#977A59').layoutWeight(1)
            .textAlign(TextAlign.Center).padding({ top: 10, bottom: 10 })
            .backgroundColor(this.cupSize === capacity ? '#96714B' : '#F0E6D7').borderRadius(11)
            .enabled(this.ready && !this.isBusy()).onClick(() => { this.cupSize = capacity; this.selectedId = ''; this.saveSoon(); })
        })
      }.width('100%')
      Row({ space: 8 }) {
        ForEach([0, 1, 2], (level: number) => {
          Text(level === 0 ? '无奶沫' : level === 1 ? '薄奶沫 +4s' : '厚奶沫 +8s').fontSize(11)
            .fontColor(this.foam === level ? '#FFF7E8' : '#977A59').layoutWeight(1).textAlign(TextAlign.Center)
            .padding({ top: 10, bottom: 10 }).backgroundColor(this.foam === level ? '#A68D64' : '#F0E6D7').borderRadius(11)
            .enabled(this.ready && !this.isBusy()).onClick(() => { this.foam = level; this.selectedId = ''; this.saveSoon(); })
        })
      }.width('100%')
      if (validateRecipe(this.currentRecipe()).length > 0) {
        Text(validateRecipe(this.currentRecipe())).fontSize(11).lineHeight(17).fontColor('#B66E43').width('100%')
      }
    }.width('100%').padding(15).backgroundColor('#FFFDF8').borderRadius(17).margin({ top: 11, bottom: 12 })
  }

  @Builder
  pageHeading(eyebrow: string, title: string, description: string) {
    Column({ space: 9 }) {
      Text(eyebrow).fontSize(10).letterSpacing(2).fontColor('#B09473')
      Text(title).fontSize(28).fontWeight(FontWeight.Bold).fontColor('#392D24')
      Text(description).fontSize(12).lineHeight(20).fontColor('#98816A')
      Text(this.page === 1 ? '查看我的收藏 ↓' : this.page === 2 ? '测试规则联动 ↓' : '查看制作记录 ↓')
        .fontSize(11).fontColor('#8D6A43').onClick(() => {
          this.scroller.scrollTo({ xOffset: 0, yOffset: this.page === 1 ? 200 : this.page === 2 ? 550 : 160,
            animation: { duration: 350 } });
        })
    }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 9, bottom: 22 })
  }

  @Builder
  recipeCard(recipe: Recipe, custom: boolean) {
    Column({ space: 0 }) {
      Row({ space: 9 }) {
        RecipeCup({ milk: recipe.milk, water: recipe.water, strength: recipe.strength, foam: recipe.foam,
          cupSize: recipe.cupSize, selected: this.selectedId === recipe.id })
        Column({ space: 6 }) {
          Row() {
            Text(recipe.name).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#55412E').maxLines(1).layoutWeight(1)
            if (recipe.favorite) Text('♥').fontSize(14).fontColor('#B68458')
          }.width('100%')
          Text(recipe.subtitle).fontSize(10).fontColor('#A28A71').maxLines(1)
          Text(`${recipe.temperature}°C · 浓度${recipe.strength} · ${recipeVolume(recipe)}/${recipe.cupSize}ml`)
            .fontSize(10).fontColor('#977B5C')
          Text(recipe.foam === 0 ? '无奶沫' : recipe.foam === 1 ? '薄奶沫 · 细腻轻盈' : '厚奶沫 · 绵密云朵')
            .fontSize(10).fontColor('#AA9274')
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text('↗').fontSize(21).fontColor('#AA8C69')
      }.width('100%').padding({ left: 8, right: 15, top: 8, bottom: 8 })
        .onClick(() => {
          this.choose(recipe); if (this.ready && !this.isBusy()) { this.navigate(0); this.tell('已选用「' + recipe.name + '」。'); }
        })
      if (custom) {
        Row({ space: 5 }) {
          this.recipeAction(recipe, 0)
          this.recipeAction(recipe, 1)
          this.recipeAction(recipe, 2)
          this.recipeAction(recipe, 3)
          this.recipeAction(recipe, 4)
        }.padding({ left: 12, right: 12, bottom: 12 }).width('100%')
      } else {
        Text('＋ 复制成我的配方').fontSize(11).fontColor('#9B7C54').width('100%').textAlign(TextAlign.End)
          .padding({ left: 14, right: 17, bottom: 13 }).onClick(() => { this.copyRecipe(recipe); })
      }
    }.width('100%').backgroundColor(this.selectedId === recipe.id ? '#EFE3CF' : '#FFFDF8').borderRadius(20)
  }

  @Builder
  recipeAction(recipe: Recipe, kind: number) {
    Text(kind === 0 ? '编辑' : kind === 1 ? '复制' : kind === 2 ? (recipe.favorite ? '已收藏' : '收藏') :
      kind === 3 ? (this.defaultRecipeId === recipe.id ? '默认 ✓' : '设默认') : '删除')
      .fontSize(10).fontColor(kind === 4 ? '#B47B5D' : '#8A6A45').layoutWeight(1).textAlign(TextAlign.Center)
      .padding({ top: 9, bottom: 9 }).backgroundColor('#F2EADB').borderRadius(9)
      .enabled(this.ready && (kind !== 0 || !this.isBusy())).onClick(() => {
        if (kind === 0) this.openEditor(recipe);
        else if (kind === 1) this.copyRecipe(recipe);
        else if (kind === 2) { this.recipeBook.toggleFavorite(recipe.id); this.syncBook(); this.persist(); }
        else if (kind === 3) {
          this.recipeBook.setDefault(this.defaultRecipeId === recipe.id ? '' : recipe.id);
          this.syncBook(); this.persist(); this.tell(this.defaultRecipeId.length > 0 ? '下次打开，会为你选好这一杯。' : '已取消默认配方。');
        } else this.deleteRecipe(recipe);
      })
  }

  @Builder
  recipesPage() {
    if (this.editorOpen) {
      this.recipeEditor()
    } else {
      this.pageHeading('THE RECIPE COLLECTION', '收藏你的刚刚好', '从经典开始，或把独一份的口味留给自己。')
      Button('＋ 新建我的配方', { type: ButtonType.Normal }).width('100%').height(49).fontSize(15)
        .fontColor('#FFF5E5').backgroundColor('#88623D').borderRadius(16).enabled(this.ready && !this.isBusy())
        .onClick(() => { this.openEditor(); })
      this.sectionTitle('我的配方', 'SAVED_COUNT')
      if (this.savedRecipes.length === 0) {
        this.emptyState('♡', '你的口味，值得被记住', '点上方新建配方；也可以复制一款经典，再调整成自己的口味。')
      } else {
        Column({ space: 12 }) {
          ForEach(this.savedRecipes, (recipe: Recipe) => { this.recipeCard(recipe, true) },
            (recipe: Recipe) => `${recipe.id}-${recipe.name}-${recipe.favorite}-${recipe.temperature}-${recipe.strength}-${recipe.water}-${recipe.milk}-${recipe.cupSize}-${recipe.foam}`)
        }.width('100%')
      }
      this.sectionTitle('咖啡馆经典', 'HOUSE FAVORITES')
      Column({ space: 11 }) {
        ForEach(this.presets, (recipe: Recipe) => { this.recipeCard(recipe, false) }, (recipe: Recipe) => recipe.id)
      }.width('100%')
    }
  }

  @Builder
  recipeEditor() {
    Row() {
      Text('‹ 返回配方集').fontSize(12).fontColor('#94734E').onClick(() => {
        this.editorOpen = false; this.editingId = ''; this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
      })
      Blank()
      Text(this.editingId.length > 0 ? '编辑配方' : '新建配方').fontSize(12).fontColor('#B09A7D')
    }.width('100%').padding({ top: 10, bottom: 16 })
    Text('调出独一份的你').fontSize(27).fontWeight(FontWeight.Bold).fontColor('#493524').width('100%').margin({ bottom: 13 })
    TextInput({ text: this.recipeName, placeholder: '例如：午后轻拿铁' }).height(48).fontSize(15).maxLength(20)
      .backgroundColor('#EEE2D0').fontColor('#6F5033').borderRadius(13).enabled(!this.isBusy())
      .onChange((value: string) => { this.recipeName = value; this.saveSoon(); }).margin({ bottom: 14 })
    BlendPreview({ water: this.waterAmount, milk: this.milkAmount, strength: this.strength,
      cupSize: this.cupSize, foam: this.foam, temperature: this.temperature })
    Text('调节杯型与比例 ↓').fontSize(12).fontColor('#987348').width('100%').padding({ top: 13, bottom: 2 })
      .onClick(() => { this.scroller.scrollTo({ xOffset: 0, yOffset: 370, animation: { duration: 300 } }); })
    this.cupAndFoam()
    Column({ space: 10 }) {
      this.parameter('萃取水温', 0)
      this.parameter('咖啡浓度', 1)
      this.parameter('奶量', 2)
      this.parameter('萃取水量', 3)
    }.width('100%')
    Text('配方仅在点击底部保存后加入配方集；最多保存 12 款。').fontSize(11).fontColor('#AA9274')
      .lineHeight(19).width('100%').padding({ top: 16 })
  }

  @Builder
  ruleCard(number: string, title: string, condition: string, action: string, kind: number) {
    Column({ space: 13 }) {
      Row({ space: 9 }) {
        Text(number).fontSize(12).fontWeight(FontWeight.Bold).fontColor('#A48B65')
        Text(title).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#59442E').layoutWeight(1)
        if (kind < 2) {
          Text('安全联锁 · 常开').fontSize(9).fontColor('#81916F').backgroundColor('#EEF0E4')
            .padding({ left: 8, right: 8, top: 5, bottom: 5 }).borderRadius(12)
        } else if (kind === 2) {
          Toggle({ type: ToggleType.Switch, isOn: this.autoResume }).selectedColor('#9A865F')
            .enabled(this.ready).onChange((on: boolean) => { this.autoResume = on; this.updateRules(); })
        } else {
          Toggle({ type: ToggleType.Switch, isOn: this.keepWarm }).selectedColor('#9A865F')
            .enabled(this.ready).onChange((on: boolean) => { this.keepWarm = on; this.updateRules(); })
        }
      }.width('100%')
      Row({ space: 10 }) {
        Text('当').fontSize(10).fontColor('#A18B70').width(21)
        Text(condition).fontSize(12).fontColor('#876C4E').layoutWeight(1)
      }.width('100%')
      Row({ space: 10 }) {
        Text('则').fontSize(10).fontColor('#A18B70').width(21)
        Text(kind === 3 ? `保持机内 60°C，${this.keepWarmMinutes} 分钟后停止保温` : action)
          .fontSize(12).fontColor('#876C4E').layoutWeight(1)
      }.width('100%')
    }.padding(17).width('100%').backgroundColor('#FFFDF8').borderRadius(19)
  }

  @Builder
  rulesPage() {
    this.pageHeading('A LITTLE SMARTER', '让好咖啡，自己发生', '条件被满足的那一刻，下一步就会自动开始。')
    Column({ space: 12 }) {
      this.ruleCard('01', '温度到了，再萃取', '实时水温 ≥ 当前配方目标温度', '自动进入萃取阶段，释放咖啡香气', 0)
      this.ruleCard('02', '缺水了，先等一等', '加热 / 萃取时水箱为空', '立即暂停，冻结进度与原料消耗', 1)
      this.ruleCard('03', '补好水，接着做', '因缺水暂停，补水后原料足够', '从中断的步骤自动继续', 2)
      this.ruleCard('04', '留住温暖', '咖啡制作完成，水温逐渐下降', '将机内水温保持在 60°C', 3)
    }.width('100%')
    this.sectionTitle('按你的习惯设规则', 'YOUR ROUTINE')
    Column({ space: 15 }) {
      Row() {
        Text('低水位提前提醒').fontSize(15).fontWeight(FontWeight.Medium).fontColor('#735537').layoutWeight(1)
        Toggle({ type: ToggleType.Switch, isOn: this.lowWaterReminder }).selectedColor('#9A865F')
          .enabled(this.ready).onChange((on: boolean) => { this.lowWaterReminder = on; this.updateRules(); })
      }.width('100%')
      Row() {
        Text('当水量不高于').fontSize(12).fontColor('#9B8060')
        Blank()
        Text(`${this.lowWaterThreshold} ml`).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#967046')
      }.width('100%')
      Slider({ value: this.lowWaterThreshold, min: 0, max: 500, step: 50 })
        .selectedColor('#A38A60').trackColor('#EBE2D5').blockColor('#FFFFFF')
        .enabled(this.ready && this.lowWaterReminder).width('100%')
        .onChange((value: number, mode: SliderChangeMode) => {
          this.lowWaterThreshold = Math.round(value);
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.updateRules();
        })
      Text('提醒会记录在事件里；缺水保护始终生效。补回阈值以上后，可再次触发提醒。')
        .fontSize(11).lineHeight(18).fontColor('#AA9274').width('100%')
      Row() {
        Text('完成后的保温时长').fontSize(12).fontColor('#9B8060')
        Blank()
        Text(`${this.keepWarmMinutes} 分钟`).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#967046')
      }.width('100%')
      Slider({ value: this.keepWarmMinutes, min: 1, max: 30, step: 1 })
        .selectedColor('#A38A60').trackColor('#EBE2D5').blockColor('#FFFFFF').width('100%').enabled(this.ready)
        .onChange((value: number, mode: SliderChangeMode) => {
          this.keepWarmMinutes = Math.round(value);
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.updateRules();
        })
      Text(this.machineState.keepWarmRemaining > 0 ?
        `本次剩余 ${Math.ceil(this.machineState.keepWarmRemaining)} 秒；新时长从下一杯完成后生效。` :
        '上方开启“留住温暖”后，下一杯制作完成会自动开始倒计时。')
        .fontSize(11).lineHeight(18).fontColor('#AA9274').width('100%')
    }.width('100%').padding(18).backgroundColor('#FFFDF8').borderRadius(19)
    this.sectionTitle('试一试规则', 'SCENARIO LAB')
    Column({ space: 12 }) {
      Text('给制作过程一点小意外').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#715638').width('100%')
      Text('先在调制台开始制作，再模拟缺水。观察进度停止，点击补水后继续。')
        .fontSize(12).fontColor('#A08768').lineHeight(20).width('100%')
      Row({ space: 10 }) {
        Button('模拟水箱缺水', { type: ButtonType.Normal }).fontSize(12).height(42).layoutWeight(1)
          .backgroundColor('#D9C1A1').fontColor('#68472C').borderRadius(12).enabled(this.ready && this.isBusy())
          .onClick(() => { this.machine.simulateWaterShortage(); this.refresh(); this.persist(); this.tell(this.machineState.message); })
        Button('手动补水', { type: ButtonType.Normal }).fontSize(12).height(42).layoutWeight(1)
          .backgroundColor('#8E9C83').fontColor('#FFFDF4').borderRadius(12).enabled(this.ready).onClick(() => { this.openSupply(SupplyKind.Water); })
      }.width('100%')
      Row() {
        Text('当前状态  ' + this.phaseLabel()).fontSize(11).fontColor('#9D8060')
        Blank()
        Text(`${this.machineState.progress}% · ${Math.round(this.machineState.water)}ml`).fontSize(11).fontColor('#9D8060')
      }.width('100%')
      Text(this.machineState.message).fontSize(11).lineHeight(17).fontColor('#967B5B').width('100%')
    }.padding(19).backgroundColor('#EBE0CD').borderRadius(21).width('100%')
    this.sectionTitle('规则正在发生', 'LIVE EVENTS')
    Column({ space: 0 }) {
      ForEach(this.events.slice(0, 12), (event: MachineEvent) => { this.eventRow(event) }, (event: MachineEvent) => `${event.id}`)
    }.padding({ left: 16, right: 16 }).width('100%').backgroundColor('#FFFDF8').borderRadius(18)
  }

  @Builder
  eventRow(event: MachineEvent) {
    Row({ space: 10 }) {
      Circle().width(6).height(6).fill(event.kind === 'warning' ? '#C4875E' : '#9AA384').margin({ top: 5 })
      Column({ space: 5 }) {
        Row() {
          Text(event.title).fontSize(12).fontWeight(FontWeight.Medium).fontColor('#6D553D').layoutWeight(1)
          Text(event.time).fontSize(9).fontColor('#B4A087')
        }.width('100%')
        Text(event.detail).fontSize(10).lineHeight(16).fontColor('#A18B72').width('100%')
      }.layoutWeight(1)
    }.alignItems(VerticalAlign.Top).padding({ top: 15, bottom: 15 }).width('100%').border({ width: { bottom: 0.5 }, color: '#F0E9DF' })
  }

  @Builder
  emptyState(symbol: string, title: string, description: string) {
    Column({ space: 12 }) {
      Text(symbol).fontSize(36).fontColor('#C5AE8D')
      Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#8F7658')
      Text(description).fontSize(12).lineHeight(20).fontColor('#B19B80').textAlign(TextAlign.Center)
    }.padding({ top: 35, bottom: 35, left: 22, right: 22 }).width('100%').backgroundColor('#EFE8DB').borderRadius(20)
  }

  @Builder
  diaryPage() {
    this.pageHeading('SIPS & STORIES', '每一杯，都有迹可循', '记住今天的风味，也记住为自己慢下来的片刻。')
    if (this.reviewId.length > 0) {
      this.reviewEditor()
    }
    Row() {
      Column({ space: 6 }) {
        Text(`${this.history.length}`).fontSize(41).fontWeight(FontWeight.Bold).fontColor('#F4E4C7')
        Text('已记录的咖啡时光').fontSize(12).fontColor('#BDA788')
      }.alignItems(HorizontalAlign.Start)
      Blank()
      RecipeCup({ milk: 140, selected: true, cupScale: 1.15 })
    }.width('100%').padding(24).backgroundColor('#46362A').borderRadius(23)
    this.sectionTitle('我的咖啡日记', 'RECENT 30 CUPS')
    if (this.history.length === 0) {
      this.emptyState('☕', '第一杯故事，等你开始', '完成一次制作，温度、比例和用时就会自动记录在这里。')
      Button('去调制第一杯 →', { type: ButtonType.Normal }).width('100%').height(46).backgroundColor('#8B6843')
        .fontColor('#FFF5E4').fontSize(13).borderRadius(14).margin({ top: 15 }).onClick(() => { this.navigate(0); })
    } else {
      Column({ space: 12 }) {
        ForEach(this.history, (record: BrewRecord) => {
          Column({ space: 12 }) {
            Row() {
              Text(record.name).fontSize(17).fontWeight(FontWeight.Bold).fontColor('#60462E').layoutWeight(1)
              Text('已完成 ✓').fontSize(10).fontColor('#8E9C7B')
            }.width('100%')
            Text(record.time).fontSize(10).fontColor('#B09A7E').width('100%')
            Text(`${record.temperature}°C · 浓度 ${record.strength} · ${record.water + record.milk + foamVolume(record.foam)}ml · ${record.seconds}s`)
              .fontSize(11).fontColor('#9A7B58').width('100%')
            Text(`${record.cupSize}ml杯 · ${record.foam === 0 ? '无奶沫' : record.foam === 1 ? '薄奶沫' : '厚奶沫'}`)
              .fontSize(10).fontColor('#AA9478').width('100%')
            if (record.rating > 0) {
              Text(`${'★'.repeat(record.rating)}  ${record.taste}`).fontSize(13).fontColor('#B58B55').width('100%')
              if (record.note.length > 0) Text(record.note).fontSize(12).lineHeight(19).fontColor('#9B8063').width('100%')
            }
            Row({ space: 8 }) {
              Button('再做一杯 ↗', { type: ButtonType.Normal }).height(36).layoutWeight(1).fontSize(11)
                .backgroundColor('#EFE5D5').fontColor('#8A6945').borderRadius(10).enabled(!this.isBusy())
                .onClick(() => { this.choose(this.recordRecipe(record)); this.navigate(0); })
              Button(record.rating > 0 ? '编辑评价' : '评一评 ★', { type: ButtonType.Normal }).height(36).layoutWeight(1).fontSize(11)
                .backgroundColor('#E9DDC7').fontColor('#8A6945').borderRadius(10).onClick(() => { this.openReview(record); })
            }.width('100%')
            if (record.taste === '偏苦' || record.taste === '偏淡') {
              Text(record.taste === '偏苦' ? '下次轻一点：浓度 -1，温度 -1°C →' : '下次浓一点：浓度 +1，温度 +1°C →')
                .fontSize(11).fontColor('#8E9A76').width('100%').padding({ top: 4, bottom: 3 })
                .enabled(!this.isBusy()).onClick(() => {
                  this.openEditor(tunedRecipe(record)); this.editingId = ''; this.selectedId = '';
                  this.tell('已生成微调草稿，原配方与原记录保留。');
                })
            }
          }.padding(18).width('100%').backgroundColor('#FFFDF8').borderRadius(20)
        }, (record: BrewRecord) => `${record.id}-${record.rating}-${record.taste}-${record.note}`)
      }.width('100%')
    }
    this.sectionTitle('关于一杯刚好', 'MADE WITH CARE')
    Text('智能咖啡机交互模拟 · HarmonyOS\n用温度感知、资源联锁与自动规则，把一杯咖啡调成你的样子。')
      .fontSize(12).lineHeight(21).fontColor('#A0886B').width('100%')
  }

  @Builder
  reviewEditor() {
    Column({ space: 14 }) {
      Row() {
        Text('记下这一杯的感受').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#6F4E30').layoutWeight(1)
        Text('收起 ×').fontSize(11).fontColor('#A78C6A').onClick(() => { this.reviewId = ''; })
      }.width('100%')
      Text(this.reviewName).fontSize(12).fontColor('#A58B67').width('100%')
      Row({ space: 12 }) {
        ForEach([1, 2, 3, 4, 5], (rating: number) => {
          Text(this.reviewRating >= rating ? '★' : '☆').fontSize(32).fontColor('#BC945A')
            .onClick(() => { this.reviewRating = rating; })
        })
      }.width('100%').justifyContent(FlexAlign.Center)
      Row({ space: 8 }) {
        ForEach(['偏苦', '刚好', '偏淡'], (taste: string) => {
          Text(taste).fontSize(12).fontColor(this.reviewTaste === taste ? '#FFF7E8' : '#987850')
            .padding({ top: 11, bottom: 11 }).layoutWeight(1).textAlign(TextAlign.Center)
            .backgroundColor(this.reviewTaste === taste ? '#9B7A4E' : '#F0E5D3').borderRadius(12)
            .onClick(() => { this.reviewTaste = taste; })
        })
      }.width('100%')
      TextArea({ text: this.reviewNote, placeholder: '例如：奶香很柔和，明天想试试更浓一点。' })
        .maxLength(80).height(85).fontSize(13).fontColor('#77583B').backgroundColor('#F7EFDF').borderRadius(12)
        .onChange((value: string) => { this.reviewNote = value; })
      Button('保存这份咖啡心情', { type: ButtonType.Normal }).height(44).width('100%').fontSize(13)
        .backgroundColor('#90693F').fontColor('#FFF5E3').borderRadius(12).onClick(() => { this.saveReview(); })
    }.width('100%').padding(18).backgroundColor('#EADCC3').borderRadius(21).margin({ bottom: 20 })
  }

  @Builder
  navItem(index: number, symbol: string, label: string) {
    Column({ space: 4 }) {
      Text(symbol).fontSize(22).fontWeight(FontWeight.Medium).fontColor(this.page === index ? '#7F5C38' : '#BDAE98')
      Text(label).fontSize(10).fontWeight(this.page === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.page === index ? '#7F5C38' : '#B7A78E')
    }.layoutWeight(1).onClick(() => { this.navigate(index); }).accessibilityText(label)
  }

  @Builder
  bottomBar() {
    Column({ space: 0 }) {
      if (this.page === 1 && this.editorOpen) {
        Row({ space: 12 }) {
          Text(`${recipeVolume(this.currentRecipe())}/${this.cupSize}ml\n${this.editingId.length > 0 ? '更新当前配方' : '创建专属配方'}`)
            .fontSize(11).lineHeight(19).fontColor('#9B7F5C').layoutWeight(1)
          Button(this.editingId.length > 0 ? '保存修改 ✓' : '保存配方 ＋', { type: ButtonType.Normal })
            .width(158).height(46).fontSize(14).backgroundColor('#87613B').fontColor('#FFF7E7').borderRadius(14)
            .enabled(this.ready && !this.isBusy()).onClick(() => { this.saveRecipe(); })
        }.padding({ left: 22, right: 22, top: 10, bottom: 10 }).width('100%')
      }
      if (this.page === 0) {
        Row({ space: 15 }) {
          Column({ space: 4 }) {
            Text(this.isBusy() ? `${this.machineState.progress}% · ${this.phaseLabel()}` : `${recipeVolume(this.currentRecipe())} ml / ${this.cupSize}ml杯`)
              .fontSize(12).fontWeight(FontWeight.Medium).fontColor('#755536')
            Text(this.isBusy() ? '参数已锁定，安心等候' : '慢一点，好喝的值得等待').fontSize(10).fontColor('#B29A7B')
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          Button(this.buttonLabel(), { type: ButtonType.Normal }).height(47).width(158).fontSize(14)
            .fontWeight(FontWeight.Medium).backgroundColor(this.machineState.phase === 'paused' ? '#B18553' : '#7A5737')
            .fontColor('#FFF8EB').borderRadius(16).enabled(this.ready).onClick(() => { this.brew(); })
        }.padding({ left: 22, right: 22, top: 11, bottom: 11 }).width('100%')
      }
      Row() {
        this.navItem(0, '▱', '调制台')
        this.navItem(1, '♡', '配方集')
        this.navItem(2, '⌘', '自动规则')
        this.navItem(3, '▤', '咖啡日记')
      }.width('100%').padding({ top: 10, bottom: 12 }).border({ width: { top: 0.5 }, color: '#EDE5D7' })
    }.width('100%').backgroundColor('#FFFDF7')
  }

  @Builder
  digitRow(keys: string[]) {
    Row({ space: 4 }) {
      ForEach(keys, (key: string) => {
        Button(key, { type: ButtonType.Normal }).fontSize(14).height(36).layoutWeight(1)
          .borderRadius(8).fontColor('#61482F').backgroundColor('#F3EBDC')
          .onClick(() => {
            if (key === '退格') this.numberDraft = this.numberDraft.slice(0, -1);
            else if (key === '清空') this.numberDraft = '';
            else this.numberDraft += key;
            this.inputError = '';
          })
      }, (key: string) => key)
    }.width('100%')
  }

  @Builder
  numberEditor() {
    Column({ space: 12 }) {
      Text(this.editingStock ? '调整' + this.inputLabel + '库存' : '设置' + this.inputLabel)
        .fontSize(20).fontWeight(FontWeight.Bold).fontColor('#514233').width('100%')
      Text(`当前 ${this.currentInputValue()}${this.inputUnit}` +
        (this.editingStock ? ` / 容量 ${supplyCapacity(this.stockKind)}${this.inputUnit}` : ''))
        .fontSize(13).fontColor('#816B55').width('100%')
      if (this.editingStock) {
        Row({ space: 10 }) {
          ForEach([true, false], (adding: boolean) => {
            Button(adding ? '＋ 补充' : '－ 取出').layoutWeight(1).height(38).fontSize(14)
              .backgroundColor(this.addingStock === adding ? '#82603E' : '#F0E7D9')
              .fontColor(this.addingStock === adding ? '#FFFFFF' : '#795636')
              .onClick(() => { this.addingStock = adding; this.inputError = ''; })
          }, (adding: boolean) => String(adding))
        }.width('100%')
      }
      Row({ space: 10 }) {
        if (this.showNumberPad) {
          Text(this.numberDraft || '点下方数字').fontSize(17).fontColor('#61482F')
            .height(44).layoutWeight(1).backgroundColor('#F1E9DB').borderRadius(12).padding({ left: 14 })
        } else {
          TextInput({ text: this.numberDraft, placeholder: this.editingStock ?
          (this.addingStock ? '输入本次补充量' : '输入本次取出量') : '输入新的数值' })
          .type(InputType.Number).enterKeyType(EnterKeyType.Done).layoutWeight(1).height(44)
          .backgroundColor('#F1E9DB').fontColor('#514233').onChange((value: string) => {
            this.numberDraft = value; this.inputError = '';
          }).onSubmit(() => { this.confirmNumber(); })
        }
        Text(this.inputUnit).fontSize(14).fontColor('#795636')
        Button(this.showNumberPad ? '键盘输入' : '点按数字').height(36).fontSize(12)
          .fontColor('#795636').backgroundColor('#F0E7D9').onClick(() => { this.showNumberPad = !this.showNumberPad; })
      }.width('100%')
      if (this.showNumberPad) {
        this.digitRow(['1', '2', '3', '4', '5', '退格'])
        this.digitRow(['6', '7', '8', '9', '0', '清空'])
      }
      Text(this.inputError || (this.editingStock ?
        `本次最多可${this.addingStock ? '补充' : '取出'} ${this.inputMax()}${this.inputUnit}` :
        `可输入 ${this.inputMin()}–${this.inputMax()} ${this.inputUnit}`))
        .fontSize(12).fontColor(this.inputError ? '#A34D34' : '#816B55').width('100%')
      Row({ space: 10 }) {
        Button('取消').layoutWeight(1).backgroundColor('#EFE6D7').fontColor('#795636')
          .onClick(() => { this.numberEditorOpen = false; })
        Button(this.editingStock ? (this.addingStock ? '确认补充' : '确认取出') : '应用数值')
          .layoutWeight(1).backgroundColor('#82603E').fontColor('#FFFFFF').onClick(() => { this.confirmNumber(); })
      }.width('100%')
    }.padding({ left: 24, right: 24, top: 8, bottom: 20 }).width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column({ space: 0 }) {
        this.header()
        Scroll(this.scroller) {
          Column({ space: 0 }) {
            if (this.page === 0) { this.dashboard() }
            else if (this.page === 1) { this.recipesPage() }
            else if (this.page === 2) { this.rulesPage() }
            else { this.diaryPage() }
            Text(this.storageLabel).fontSize(10).fontColor('#B19A7E').margin({ top: 28, bottom: 22 })
              .onClick(() => { this.persist(); this.tell('正在重新保存本地记录。'); })
          }.width('100%').padding({ left: 22, right: 22 }).constraintSize({ maxWidth: 680 })
        }.layoutWeight(1).width('100%').scrollable(ScrollDirection.Vertical).scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)
        this.bottomBar()
      }.width('100%').height('100%').backgroundColor('#F7F2E8')
      if (this.notice.length > 0) {
        Text(this.notice).fontSize(12).fontColor('#FFF5DF').lineHeight(19)
          .padding({ left: 18, right: 18, top: 12, bottom: 12 }).backgroundColor('#EB65503E').borderRadius(16)
          .margin({ top: 77, left: 24, right: 24 }).constraintSize({ maxWidth: 520 }).onClick(() => { this.notice = ''; })
      }
    }.width('100%').height('100%')
      .bindSheet($$this.numberEditorOpen, this.numberEditor(), { height: SheetSize.FIT_CONTENT, backgroundColor: '#FFFDF8' })
  }
}


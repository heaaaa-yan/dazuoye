/* Deterministic domain tests. No device, network, or UI is involved. */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const assert = require('node:assert/strict');
const tsPath = process.env.COFFEE_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor-ohos-plugin/node_modules/typescript/lib/typescript.js';
const ts = require(tsPath);
const root = path.resolve(__dirname, '..');
const sourcePath = path.join(root, 'entry/src/main/ets/model/CoffeeMachine.ets');
const source = fs.readFileSync(sourcePath, 'utf8');
const compiled = ts.transpileModule(source, {
  compilerOptions: { target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS, strict: true },
  fileName: 'CoffeeMachine.ts', reportDiagnostics: true
});
const compileErrors = (compiled.diagnostics || []).filter(d => d.category === ts.DiagnosticCategory.Error);
assert.equal(compileErrors.length, 0, compileErrors.map(d => ts.flattenDiagnosticMessageText(d.messageText, '\n')).join('\n'));
const domainModule = new Module(sourcePath, module);
domainModule.filename = sourcePath;
domainModule.paths = module.paths;
domainModule._compile(compiled.outputText, sourcePath);
const { CoffeeMachine, Recipe, RuleConfig, BrewRecord, defaultRecipes, foamVolume, recipeVolume, validateRecipe, tunedRecipe } = domainModule.exports;
const { SupplyKind } = domainModule.exports;
const results = [];

function test(name, input, expected, run) {
  try {
    const actual = run();
    results.push({ name, input, expected, actual, passed: true });
    process.stdout.write(`PASS ${name}\n`);
  } catch (error) {
    results.push({ name, input, expected, actual: error.message, passed: false });
    process.stdout.write(`FAIL ${name}: ${error.message}\n`);
  }
}
function close(actual, expected) { assert.ok(Math.abs(actual - expected) < 0.11, `${actual} ~= ${expected}`); }
function runUntil(machine, phase, max = 300) {
  for (let tick = 0; tick < max && machine.snapshot().phase !== phase; tick++) machine.tick();
  assert.equal(machine.snapshot().phase, phase);
  return machine.snapshot();
}
function tinyRecipe(milk = 0) { return new Recipe('test', '测试咖啡', '边界测试', 80, 1, milk, 30); }

test('库存按输入的增减量变动', '清水、豆、奶库存各100，分别补充25、取出9', '每项先到125再到116，其他原料不变', () => {
  const machine = new CoffeeMachine(); machine.restoreSupplies(100, 100, 100);
  for (const [kind, field] of [[SupplyKind.Water, 'water'], [SupplyKind.Beans, 'beans'], [SupplyKind.Milk, 'milkStock']]) {
    assert.equal(machine.adjustSupply(kind, 25), true); assert.equal(machine.snapshot()[field], 125);
    assert.equal(machine.adjustSupply(kind, -9), true); assert.equal(machine.snapshot()[field], 116);
  }
  return { water: 116, beans: 116, milk: 116 };
});

test('库存调整拒绝越界且可撤回整笔数量', '奶箱790/800，输入+11、-791、0与非有限数，再+10、-800', '无效输入不改库存，合法操作可恰好加满或取空', () => {
  const machine = new CoffeeMachine(); machine.restoreSupplies(100, 100, 790);
  for (const delta of [11, -791, 0, NaN, Infinity]) assert.equal(machine.adjustSupply(SupplyKind.Milk, delta), false);
  assert.equal(machine.snapshot().milkStock, 790); assert.equal(machine.adjustmentLimit(SupplyKind.Milk, true), 10);
  assert.ok(machine.adjustSupply(SupplyKind.Milk, 10)); assert.ok(machine.adjustSupply(SupplyKind.Milk, -800));
  return { finalMilk: machine.snapshot().milkStock };
});

test('制作中按实时库存调整', '萃取耗水4ml后按原库存数量取出，再按现量取空，手动补7ml', '拒绝过期数量，缺水立即暂停，补水只增加7ml并恢复', () => {
  const machine = new CoffeeMachine(); machine.restoreSupplies(50, 100, 100);
  machine.start(tinyRecipe()); runUntil(machine, 'extracting'); machine.tick();
  assert.equal(machine.adjustSupply(SupplyKind.Water, -50), false);
  assert.ok(machine.adjustSupply(SupplyKind.Water, -46)); assert.equal(machine.snapshot().pauseReason, 'water');
  assert.ok(machine.adjustSupply(SupplyKind.Water, 7)); assert.equal(machine.snapshot().water, 7);
  assert.equal(machine.snapshot().phase, 'extracting'); assert.equal(machine.snapshot().extracted, 4);
  return { water: 7, extracted: 4, resumed: true };
});

test('部分补豆按下一步实际需要恢复', '意式测试配方每步需要1.2g，取空豆仓再分两次各补1g', '1g仍暂停，2g可继续', () => {
  const machine = new CoffeeMachine(); machine.restoreSupplies(50, 100, 100);
  machine.start(tinyRecipe()); runUntil(machine, 'extracting');
  machine.adjustSupply(SupplyKind.Beans, -100); machine.tick(); assert.equal(machine.snapshot().pauseReason, 'beans');
  machine.adjustSupply(SupplyKind.Beans, 1); assert.equal(machine.snapshot().phase, 'paused');
  machine.adjustSupply(SupplyKind.Beans, 1); assert.equal(machine.snapshot().phase, 'extracting');
  return { resumedWithGrams: machine.snapshot().beans };
});

test('正常拿铁完整制作', '92℃ / 浓度3 / 水120ml / 奶140ml', '依次加热、萃取、注奶、完成，默认用时48秒；原料扣减准确；只保存一次', () => {
  const m = new CoffeeMachine(), before = m.snapshot();
  assert.equal(m.start(defaultRecipes()[0]), true);
  const phases = new Set();
  for (let i = 0; i < 200 && m.snapshot().phase !== 'done'; i++) { phases.add(m.snapshot().phase); m.tick(); }
  const s = m.snapshot();
  assert.equal(s.phase, 'done'); assert.equal(s.progress, 100); assert.equal(s.elapsed, 48);
  assert.ok(phases.has('heating') && phases.has('extracting') && phases.has('milk'));
  close(before.water - s.water, 120); close(before.milkStock - s.milkStock, 140); close(before.beans - s.beans, 17);
  assert.equal(m.history.length, 1); assert.equal(s.totalCups, 1);
  for (let i = 0; i < 20; i++) m.tick();
  assert.equal(m.history.length, 1); assert.equal(m.snapshot().totalCups, 1);
  return { phase: s.phase, progress: s.progress, seconds: s.elapsed, history: m.history.length, waterUsed: 120, milkUsed: 140, beansUsed: 17 };
});
test('温度未达标禁止萃取', '初始25℃，目标98℃', '达标之前萃取量始终0，达标后下一拍开始出液', () => {
  const m = new CoffeeMachine(); m.start(new Recipe('hot', '高温测试', '', 98, 2, 0, 80));
  let heatingTicks = 0;
  while (m.snapshot().phase === 'heating') {
    assert.equal(m.snapshot().extracted, 0); m.tick(); heatingTicks++;
    assert.equal(m.snapshot().extracted, 0); assert.ok(heatingTicks < 100);
  }
  assert.equal(m.snapshot().temperature, 98); assert.equal(m.snapshot().phase, 'extracting');
  m.tick(); assert.equal(m.snapshot().extracted, 4);
  return { heatingTicks, temperature: m.snapshot().temperature, firstExtraction: 4 };
});
test('缺水立即暂停且不推进', '萃取中模拟水位0ml，连续tick20次', '暂停原因water；进度、用时、已出液和原料全部不变', () => {
  const m = new CoffeeMachine(); m.start(defaultRecipes()[0]); runUntil(m, 'extracting'); m.tick();
  m.simulateWaterShortage(); const before = m.snapshot();
  assert.equal(before.phase, 'paused'); assert.equal(before.pauseReason, 'water');
  for (let i = 0; i < 20; i++) m.tick();
  const after = m.snapshot();
  assert.deepEqual(after, before);
  return { phase: after.phase, extracted: after.extracted, progress: after.progress, unchanged: true };
});
test('补水自动续做保留进度', '萃取4ml后缺水，补水500ml', '恢复extracting，从4ml继续到120ml，完成记录1条', () => {
  const m = new CoffeeMachine(); m.start(defaultRecipes()[0]); runUntil(m, 'extracting'); m.tick();
  const extracted = m.snapshot().extracted;
  m.simulateWaterShortage(); m.addWater(500);
  assert.equal(m.snapshot().phase, 'extracting'); assert.equal(m.snapshot().extracted, extracted);
  runUntil(m, 'done'); assert.equal(m.snapshot().extracted, 120); assert.equal(m.history.length, 1);
  return { resumedFrom: extracted, finalExtraction: 120, history: 1 };
});
test('关闭自动续做', 'autoResume=false，缺水后补水500ml', '补水后仍暂停，手动继续成功', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.autoResume = false; m.setRules(r);
  m.start(tinyRecipe()); m.simulateWaterShortage(); m.addWater(500);
  assert.equal(m.snapshot().phase, 'paused'); m.resume(); assert.equal(m.snapshot().phase, 'heating');
  return { pausedAfterRefill: true, resumedManually: true };
});
test('手动暂停不会被补水恢复', '制作中手动暂停，再补水500ml', '仍paused/manual，只有点击继续才恢复', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); m.pause(); m.addWater(500);
  assert.equal(m.snapshot().phase, 'paused'); assert.equal(m.snapshot().pauseReason, 'manual');
  m.resume(); assert.equal(m.snapshot().phase, 'heating');
  return { preservedManualPause: true };
});
test('零水启动保护', '启动前water=0', '接受订单但暂停于heating，温度不升高，原料不消耗', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(0, 100, 200); assert.equal(m.start(tinyRecipe()), true);
  const s = m.snapshot(); assert.equal(s.phase, 'paused'); assert.equal(s.resumePhase, 'heating');
  m.tick(); assert.deepEqual(m.snapshot(), s); m.resume(); assert.equal(m.snapshot().phase, 'paused');
  m.addWater(30); runUntil(m, 'done'); return { initialPause: true, finishedAfterRefill: true };
});
test('缺豆阻止启动', '咖啡豆0g', 'start=false，仍idle，水奶不消耗', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(500, 0, 500); assert.equal(m.start(tinyRecipe()), false);
  assert.equal(m.snapshot().phase, 'idle'); assert.equal(m.snapshot().water, 500); assert.equal(m.snapshot().milkStock, 500);
  return { accepted: false, phase: m.snapshot().phase };
});
test('缺奶阻止启动及补奶恢复', '牛奶9ml，配方需10ml；再补奶', '首次拒绝，补奶后可完整制作', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(500, 100, 9); assert.equal(m.start(tinyRecipe(10)), false);
  m.addMilk(); assert.equal(m.start(tinyRecipe(10)), true); runUntil(m, 'done');
  return { rejectedBeforeRefill: true, completedAfterRefill: true };
});
test('水量恰好与非整步萃取边界', '水箱30ml，配方30ml，单拍4ml', '末拍仅消耗2ml，水箱0，成功完成', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(30, 100, 100); m.start(tinyRecipe()); runUntil(m, 'done');
  assert.equal(m.snapshot().water, 0); assert.equal(m.snapshot().extracted, 30);
  return { phase: 'done', water: 0, extracted: 30 };
});
test('水量部分不足与补水续做', '水箱10ml，配方30ml', '萃取10ml自动暂停；补20ml后完成且总萃取30ml', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(10, 100, 100); m.start(tinyRecipe()); runUntil(m, 'paused');
  assert.equal(m.snapshot().extracted, 10); assert.equal(m.snapshot().water, 0);
  m.addWater(20); runUntil(m, 'done'); assert.equal(m.snapshot().extracted, 30); assert.equal(m.snapshot().water, 0);
  return { pausedAt: 10, completedAt: 30, water: 0 };
});
test('配方快照隔离', '启动后将原Recipe的温度/水/奶/名称改动', '当前订单仍按原80℃、水30ml、奶10ml制作', () => {
  const m = new CoffeeMachine(), r = tinyRecipe(10); m.start(r);
  r.temperature = 98; r.water = 300; r.milk = 200; r.name = '修改后';
  runUntil(m, 'done'); const s = m.snapshot();
  assert.equal(s.targetTemperature, 80); assert.equal(s.extracted, 30); assert.equal(s.milkAdded, 10); assert.equal(s.recipeName, '测试咖啡');
  return { temperature: 80, water: 30, milk: 10, name: s.recipeName };
});
test('重复启动不能覆盖订单', '制作中再次start另一配方', '第二次false，正在制作的目标不变', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); assert.equal(m.start(defaultRecipes()[0]), false);
  assert.equal(m.snapshot().recipeName, '测试咖啡'); m.pause(); assert.equal(m.start(defaultRecipes()[0]), false);
  return { runningOrderPreserved: true, pausedOrderPreserved: true };
});
test('取消制作不生成完成记录', '萃取4ml后取消', '回到idle，已耗原料不返还，完成次数0', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); runUntil(m, 'extracting'); m.tick(); const water = m.snapshot().water;
  m.cancel(); assert.equal(m.snapshot().phase, 'idle'); assert.equal(m.snapshot().water, water);
  assert.equal(m.history.length, 0); assert.equal(m.snapshot().totalCups, 0);
  return { phase: 'idle', history: 0, waterPreserved: water };
});
test('非法配方参数拒绝', '低温79、高温99、浓度0/6、水29/301、奶-1/251、总量>500、NaN', '所有非法参数均拒绝且无耗料', () => {
  const cases = [
    [79, 1, 0, 30], [99, 1, 0, 30], [80, 0, 0, 30], [80, 6, 0, 30],
    [80, 1, 0, 29], [80, 1, 0, 301], [80, 1, -1, 30], [80, 1, 251, 30],
    [80, 1, 250, 300], [NaN, 1, 0, 30], [80, NaN, 0, 30], [80, 1, NaN, 30], [80, 1, 0, NaN]
  ];
  for (const c of cases) {
    const m = new CoffeeMachine(); assert.equal(m.start(new Recipe('invalid', '无效', '', ...c)), false);
    assert.equal(m.snapshot().water, 760); assert.equal(m.snapshot().phase, 'idle');
  }
  return { rejectedCases: cases.length };
});
test('资源容量与非数值边界', 'restoreSupplies(9999,-2,Infinity)，补水0/-1/NaN/Infinity/9999', '资源范围受限，非法补水无效，水箱不超过1200ml', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(9999, -2, Infinity);
  assert.equal(m.snapshot().water, 1200); assert.equal(m.snapshot().beans, 0); assert.equal(m.snapshot().milkStock, 0);
  m.restoreSupplies(100, 100, 100); for (const n of [0, -1, NaN, Infinity]) m.addWater(n);
  assert.equal(m.snapshot().water, 100); m.addWater(9999); assert.equal(m.snapshot().water, 1200);
  m.addBeans(); m.addMilk(); assert.equal(m.snapshot().beans, 250); assert.equal(m.snapshot().milkStock, 800);
  return { water: 1200, beans: 250, milk: 800 };
});
test('快照防御性复制', '外部将snapshot.water改0及phase改done', '内部仍idle及760ml', () => {
  const m = new CoffeeMachine(), s = m.snapshot(); s.water = 0; s.phase = 'done';
  assert.equal(m.snapshot().water, 760); assert.equal(m.snapshot().phase, 'idle');
  return { isolated: true };
});
test('不可关闭强制安全规则', '传入temperatureGate=false / waterGuard=false', '内部两项仍为true，autoResume与keepWarm可配置', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.temperatureGate = false; r.waterGuard = false;
  r.autoResume = false; r.keepWarm = true; m.setRules(r);
  assert.equal(m.rules.temperatureGate, true); assert.equal(m.rules.waterGuard, true);
  assert.equal(m.rules.autoResume, false); assert.equal(m.rules.keepWarm, true);
  r.autoResume = true; assert.equal(m.rules.autoResume, false);
  return { temperatureGate: true, waterGuard: true, autoResume: false, keepWarm: true };
});
test('传感器低温异常重新加热', '已进入extracting，Mock温度突降至70℃', '下一拍回到heating，萃取量仍0', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); runUntil(m, 'extracting');
  m.state.temperature = 70; m.tick(); assert.equal(m.snapshot().phase, 'heating'); assert.equal(m.snapshot().extracted, 0);
  runUntil(m, 'done'); return { protected: true, recovered: true };
});
test('精确豆量边界', '配方浓度5需25g，豆仓恰好25g', '成功完成，豆仓不出现负值', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(30, 25, 0);
  const r = tinyRecipe(); r.strength = 5; assert.equal(m.start(r), true); runUntil(m, 'done');
  close(m.snapshot().beans, 0); return { phase: 'done', beans: m.snapshot().beans };
});
test('保温规则下限', '完成后keepWarm=true，空闲tick500次', '温度降至60℃并维持，完成记录不重复', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.keepWarm = true; m.setRules(r);
  m.start(tinyRecipe()); runUntil(m, 'done'); for (let i = 0; i < 500; i++) m.tick();
  assert.equal(m.snapshot().temperature, 60); assert.equal(m.history.length, 1);
  return { temperature: 60, history: 1 };
});
test('历史恢复过滤与容量', '恢复35条有效记录及1条空记录', '保留前30条有效记录，累计杯数恢复30', () => {
  const m = new CoffeeMachine(), records = [];
  for (let i = 0; i < 35; i++) { const r = new BrewRecord(); r.id = String(i); r.name = '咖啡'; r.temperature = 90; r.seconds = 20; records.push(r); }
  records.unshift(new BrewRecord()); m.restoreHistory(records);
  assert.equal(m.history.length, 30); assert.equal(m.snapshot().totalCups, 30); assert.equal(m.history[0].id, '0');
  return { history: 30, totalCups: 30, invalidFiltered: true };
});
test('制作中资源恢复不能覆盖实时库存', '制作时调用restoreSupplies(0,0,0)', '水箱及豆奶库存保持制作前实时值', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); const before = m.snapshot(); m.restoreSupplies(0, 0, 0);
  assert.equal(m.snapshot().water, before.water); assert.equal(m.snapshot().beans, before.beans);
  return { activeResourcesPreserved: true };
});
test('注奶阶段缺水演示与原步骤恢复', '注奶8ml后模拟缺水，暂停20拍，再补水400ml', '立即暂停并完全冻结，补水后继续注奶，不重复萃取', () => {
  const m = new CoffeeMachine(); m.start(defaultRecipes()[0]); runUntil(m, 'milk'); m.tick();
  assert.equal(m.snapshot().milkAdded, 8); m.simulateWaterShortage();
  const before = m.snapshot(); assert.equal(before.phase, 'paused'); assert.equal(before.resumePhase, 'milk');
  for (let i = 0; i < 20; i++) m.tick(); assert.deepEqual(m.snapshot(), before);
  m.addWater(400); assert.equal(m.snapshot().phase, 'milk'); assert.equal(m.snapshot().milkAdded, 8);
  m.tick(); assert.equal(m.snapshot().milkAdded, 16); assert.equal(m.snapshot().extracted, 120);
  runUntil(m, 'done'); assert.equal(m.snapshot().water, 400); assert.equal(m.history.length, 1);
  return { pausedMilk: 8, resumedMilk: 16, extracted: 120, waterAfterResume: 400, history: 1 };
});
test('注奶手动暂停叠加缺水不自动恢复', '注奶阶段手动暂停，再模拟缺水并补水400ml', '保留manual暂停原因，补水不继续；手动继续后回注奶', () => {
  const m = new CoffeeMachine(); m.start(defaultRecipes()[0]); runUntil(m, 'milk'); m.pause();
  m.simulateWaterShortage(); m.addWater(400); assert.equal(m.snapshot().phase, 'paused');
  assert.equal(m.snapshot().pauseReason, 'manual'); assert.equal(m.snapshot().resumePhase, 'milk');
  m.resume(); assert.equal(m.snapshot().phase, 'milk'); runUntil(m, 'done');
  return { manualPausePreserved: true, resumedPhase: 'milk', finished: true };
});
test('水恰好用尽仍可完成注奶', '水箱30ml，配方水30ml、奶10ml', '萃取完成后继续注奶，不因已完成的用水步骤发生死锁', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(30, 100, 10); m.start(tinyRecipe(10));
  runUntil(m, 'done'); assert.equal(m.snapshot().water, 0); assert.equal(m.snapshot().milkAdded, 10);
  return { phase: 'done', water: 0, milkAdded: 10 };
});
test('开启规则立即重新判断资源条件', '关闭自动续做，缺水暂停并已补水，再打开自动续做', '修改规则即恢复原加热步骤；未产生额外进度或耗料', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.autoResume = false; m.setRules(r);
  m.start(tinyRecipe()); m.tick(); m.simulateWaterShortage(); m.addWater(400); const before = m.snapshot();
  assert.equal(before.phase, 'paused'); r.autoResume = true; m.setRules(r); const after = m.snapshot();
  assert.equal(after.phase, 'heating'); assert.equal(after.progress, before.progress); assert.equal(after.elapsed, before.elapsed);
  assert.equal(after.water, before.water); assert.equal(after.beans, before.beans);
  return { phaseAfterRuleEdit: 'heating', progressPreserved: true, resourcesPreserved: true };
});
test('编辑规则不能突破手动暂停', '手动暂停后反复开关autoResume与keepWarm', '状态、进度、温度与库存保持原值', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); m.tick(); m.pause(); const before = m.snapshot();
  const r = new RuleConfig(); r.autoResume = false; r.keepWarm = true; m.setRules(r);
  r.autoResume = true; m.setRules(r); const after = m.snapshot();
  assert.equal(after.phase, 'paused'); assert.equal(after.pauseReason, 'manual'); assert.equal(after.progress, before.progress);
  assert.equal(after.temperature, before.temperature); assert.equal(after.water, before.water);
  return { phase: 'paused', progressPreserved: true, resourcesPreserved: true };
});
test('连续制作低温配方热段正确完成', '完成98℃咖啡后立即开始80℃配方', '温度联锁通过时热段进度30%，后续进度单调增长', () => {
  const m = new CoffeeMachine(); const hot = tinyRecipe(); hot.temperature = 98; m.start(hot); runUntil(m, 'done');
  m.start(tinyRecipe()); m.tick(); assert.equal(m.snapshot().phase, 'extracting'); assert.equal(m.snapshot().progress, 30);
  let previous = 30;
  while (m.snapshot().phase !== 'done') { m.tick(); assert.ok(m.snapshot().progress >= previous); previous = m.snapshot().progress; }
  return { heatProgress: 30, monotonic: true, finalProgress: 100 };
});
test('最大参数组合在150秒内完成', '98℃ / 浓度5 / 水300ml / 奶200ml，总杯量500ml', '300个tick内完成，按新速率用时76.5秒，所有资源扣减准确', () => {
  const m = new CoffeeMachine(); const before = m.snapshot();
  const maximum = new Recipe('maximum', '最大杯测试', '', 98, 5, 200, 300); maximum.cupSize = 500;
  assert.equal(m.start(maximum), true);
  const s = runUntil(m, 'done', 300); assert.equal(s.elapsed, 76.5); assert.equal(s.progress, 100);
  assert.equal(s.extracted, 300); assert.equal(s.milkAdded, 200);
  close(before.water - s.water, 300); close(before.milkStock - s.milkStock, 200); close(before.beans - s.beans, 25);
  return { phase: 'done', seconds: s.elapsed, ticks: s.elapsed / 0.5, limitTicks: 300, waterUsed: 300, milkUsed: 200, beansUsed: 25 };
});

test('杯型与奶沫体积边界', '杯型200/350/500，奶沫无/薄/厚，水奶+奶沫容量边界', '奶沫膨胀0/15/30ml，精确容量有效，超1ml拒绝', () => {
  assert.equal(foamVolume(0), 0); assert.equal(foamVolume(1), 15); assert.equal(foamVolume(2), 30);
  const r = new Recipe('cup', '杯型测试', '', 90, 3, 70, 100); r.cupSize = 200; r.foam = 2;
  assert.equal(recipeVolume(r), 200); assert.equal(validateRecipe(r), '');
  r.milk = 71; assert.ok(validateRecipe(r).length > 0);
  r.cupSize = 350; assert.equal(validateRecipe(r), '');
  r.cupSize = 500; r.milk = 170; r.water = 300; assert.equal(recipeVolume(r), 500); assert.equal(validateRecipe(r), '');
  r.milk = 171; assert.ok(validateRecipe(r).length > 0);
  return { foamVolumes: [0, 15, 30], exact200: true, exact500: true, overflowRejected: true };
});
test('杯型奶沫与整数浓度异常校验', '杯型0/250/NaN、奶沫-1/3/0.5/NaN、浓度2.5、奶沫牛奶29ml', '所有异常拒绝，奶30ml可打奶沫', () => {
  let rejected = 0;
  for (const n of [0, 250, NaN]) { const r = tinyRecipe(); r.cupSize = n; assert.ok(validateRecipe(r)); rejected++; }
  for (const n of [-1, 3, 0.5, NaN]) { const r = tinyRecipe(30); r.foam = n; assert.ok(validateRecipe(r)); rejected++; }
  const fractional = tinyRecipe(); fractional.strength = 2.5; assert.ok(validateRecipe(fractional)); rejected++;
  const r = tinyRecipe(29); r.foam = 1; assert.ok(validateRecipe(r)); rejected++;
  r.milk = 30; assert.equal(validateRecipe(r), '');
  return { rejected, minimumMilkAccepted: 30 };
});
test('预设杯型与旧构造兼容', '原7参数Recipe构造及4种预设', '默认350ml无奶沫非收藏，卡布厚奶沫，意式200ml，所有预设有效', () => {
  const old = tinyRecipe(); assert.equal(old.cupSize, 350); assert.equal(old.foam, 0); assert.equal(old.favorite, false);
  const recipes = defaultRecipes(); assert.equal(recipes[2].foam, 2); assert.equal(recipes[3].cupSize, 200);
  for (const r of recipes) assert.equal(validateRecipe(r), '');
  return { legacyDefaults: true, cappuccinoFoam: 2, espressoCup: 200, validPresets: 4 };
});
test('薄奶沫真实阶段与单次耗奶', '默认拿铁改薄奶沫', 'milk之后frothing恰好4秒，原奶耗量140ml，合计52秒，仅一条完成记录', () => {
  const m = new CoffeeMachine(), r = defaultRecipes()[0]; r.foam = 1;
  const before = m.snapshot(); assert.equal(m.start(r), true); runUntil(m, 'frothing');
  assert.equal(m.snapshot().elapsed, 48); assert.equal(m.snapshot().foamProgress, 0);
  let progress = m.snapshot().progress;
  for (let i = 0; i < 7; i++) { m.tick(); assert.equal(m.snapshot().phase, 'frothing'); assert.ok(m.snapshot().progress >= progress); progress = m.snapshot().progress; }
  m.tick(); const s = m.snapshot(); assert.equal(s.phase, 'done'); assert.equal(s.elapsed, 52);
  assert.equal(s.foamProgress, 100); assert.equal(s.progress, 100); close(before.milkStock - s.milkStock, 140);
  assert.equal(m.history.length, 1); assert.equal(m.history[0].foam, 1); assert.equal(m.history[0].cupSize, 350);
  return { phase: 'done', totalSeconds: 52, frothingSeconds: 4, milkUsed: 140, history: 1 };
});
test('厚奶沫阶段缺水冻结与原进度恢复', '厚奶沫拿铁发泡2秒后缺水，暂停20拍，补400ml', '泡沫进度25%完全冻结，补水从25%继续，合计56秒且不额外耗奶', () => {
  const m = new CoffeeMachine(), r = defaultRecipes()[0]; r.foam = 2; m.start(r); runUntil(m, 'frothing');
  for (let i = 0; i < 4; i++) m.tick(); assert.equal(m.snapshot().foamProgress, 25);
  m.simulateWaterShortage(); const before = m.snapshot(); assert.equal(before.resumePhase, 'frothing');
  for (let i = 0; i < 20; i++) m.tick(); assert.deepEqual(m.snapshot(), before);
  m.addWater(400); assert.equal(m.snapshot().phase, 'frothing'); assert.equal(m.snapshot().foamProgress, 25);
  runUntil(m, 'done'); assert.equal(m.snapshot().elapsed, 56); assert.equal(m.snapshot().milkStock, 460);
  assert.equal(m.snapshot().water, 400); assert.equal(m.snapshot().extracted, 120);
  return { pausedFoam: 25, frothingSeconds: 8, totalSeconds: 56, milkUsed: 140, waterAfterRefill: 400 };
});
test('奶沫手动暂停与取消清理', '厚奶沫阶段手动暂停，补水，恢复后取消', '补水不突破manual暂停，取消清空泡沫/计时/进度，不保存完成记录', () => {
  const m = new CoffeeMachine(), r = defaultRecipes()[0]; r.foam = 2; m.start(r); runUntil(m, 'frothing'); m.tick();
  m.pause(); const before = m.snapshot(); m.addWater(100); for (let i = 0; i < 10; i++) m.tick();
  assert.equal(m.snapshot().phase, 'paused'); assert.equal(m.snapshot().foamProgress, before.foamProgress);
  assert.equal(m.snapshot().elapsed, before.elapsed); m.resume(); assert.equal(m.snapshot().phase, 'frothing');
  m.cancel(); const s = m.snapshot(); assert.equal(s.phase, 'idle'); assert.equal(s.foamProgress, 0);
  assert.equal(s.keepWarmRemaining, 0); assert.equal(s.progress, 0); assert.equal(m.history.length, 0);
  return { pausedSafely: true, cancelled: true, history: 0 };
});
test('新增配方参数快照隔离', '启动厚奶沫350ml配方后修改外部foam/cupSize', '当前订单及历史仍为foam2/350ml', () => {
  const m = new CoffeeMachine(), r = defaultRecipes()[0]; r.foam = 2; m.start(r); r.foam = 0; r.cupSize = 500;
  runUntil(m, 'done'); assert.equal(m.snapshot().foamLevel, 2); assert.equal(m.snapshot().cupSize, 350);
  assert.equal(m.history[0].foam, 2); assert.equal(m.history[0].cupSize, 350);
  return { foam: 2, cupSize: 350, seconds: m.snapshot().elapsed };
});
test('最大含奶沫杯量在原测试时限内完成', '98℃/浓度5/水300ml/奶170ml/厚沫30ml，杯型500ml', '总体积500ml，300tick内完成，用时83秒，发泡不额外扣奶', () => {
  const m = new CoffeeMachine(), r = new Recipe('foam-max', '满杯厚奶沫', '', 98, 5, 170, 300);
  r.cupSize = 500; r.foam = 2; const before = m.snapshot();
  assert.equal(recipeVolume(r), 500); assert.equal(m.start(r), true); const s = runUntil(m, 'done', 300);
  assert.equal(s.elapsed, 83); assert.equal(s.foamProgress, 100); close(before.milkStock - s.milkStock, 170);
  assert.equal(m.history[0].cupSize, 500); assert.equal(m.history[0].foam, 2);
  return { totalVolume: 500, seconds: 83, ticks: 166, milkUsed: 170, foamExpanded: 30 };
});
test('低水位跨阈值只提醒一次且不暂停', '水箱204ml，阈值200ml，萃取后跨到200ml', '触发一次低水事件，持续低水不重复，继续萃取', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(204, 100, 100); m.start(tinyRecipe()); runUntil(m, 'extracting');
  assert.equal(m.snapshot().lowWater, false); m.tick(); assert.equal(m.snapshot().water, 200);
  assert.equal(m.snapshot().lowWater, true); assert.equal(m.snapshot().phase, 'extracting');
  for (let i = 0; i < 3; i++) m.tick(); assert.equal(m.events.filter(e => e.title === '低水位提醒').length, 1);
  return { threshold: 200, warningCount: 1, phase: m.snapshot().phase, extractionContinued: m.snapshot().extracted };
});
test('低水位回升后重新跨阈值可提醒', '低水提醒后补至阈值之上，再模拟缺水', '状态复位，第二次低水事件正常发出', () => {
  const m = new CoffeeMachine(); m.restoreSupplies(100, 100, 100); assert.equal(m.snapshot().lowWater, true);
  m.addWater(200); assert.equal(m.snapshot().lowWater, false); m.simulateWaterShortage();
  assert.equal(m.events.filter(e => e.title === '低水位提醒').length, 2);
  return { warningCount: 2, rearmedAboveThreshold: true };
});
test('低水提醒开关与阈值变化', '低水时关闭规则再启用；重复相同配置；阈值降到0', '启用即时一次提醒，相同配置不重复，阈值0仅空箱提醒', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.lowWaterReminder = false; m.setRules(r); m.restoreSupplies(100, 100, 100);
  assert.equal(m.snapshot().lowWater, false); assert.equal(m.events.filter(e => e.title === '低水位提醒').length, 0);
  r.lowWaterReminder = true; m.setRules(r); assert.equal(m.snapshot().lowWater, true);
  assert.equal(m.events.filter(e => e.title === '低水位提醒').length, 1); m.setRules(r);
  assert.equal(m.events.filter(e => e.title === '低水位提醒').length, 1);
  r.lowWaterThreshold = 0; m.setRules(r); assert.equal(m.snapshot().lowWater, false); m.simulateWaterShortage();
  assert.equal(m.snapshot().lowWater, true); assert.equal(m.events.filter(e => e.title === '低水位提醒').length, 2);
  return { enabledImmediate: true, repeatedConfigDeduplicated: true, zeroThresholdWorks: true };
});
test('保温倒计时到期关闭且仅记录一次', '保温1分钟，制作完成后tick120次', '倒计时60到0，到期后水温可低于60℃，不重复结束事件', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.keepWarm = true; r.keepWarmMinutes = 1; m.setRules(r);
  m.start(tinyRecipe()); runUntil(m, 'done'); assert.equal(m.snapshot().keepWarmRemaining, 60);
  for (let i = 0; i < 119; i++) m.tick(); assert.equal(m.snapshot().keepWarmRemaining, 0.5); assert.ok(m.snapshot().temperature >= 60);
  m.tick(); assert.equal(m.snapshot().keepWarmRemaining, 0); for (let i = 0; i < 10; i++) m.tick();
  assert.ok(m.snapshot().temperature < 60); assert.equal(m.events.filter(e => e.title === '保温时间已到').length, 1);
  return { initialSeconds: 60, finalSeconds: 0, temperature: m.snapshot().temperature, expiryEvents: 1 };
});
test('保温手动暂停不消耗计时', '保温1分钟，已倒数10秒后手动暂停20拍', '剩余50秒与温度冻结，继续后正常倒数', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.keepWarm = true; r.keepWarmMinutes = 1; m.setRules(r);
  m.start(tinyRecipe()); runUntil(m, 'done'); for (let i = 0; i < 20; i++) m.tick(); m.pause(); const before = m.snapshot();
  assert.equal(before.keepWarmRemaining, 50); assert.equal(before.resumePhase, 'done');
  for (let i = 0; i < 20; i++) m.tick(); assert.deepEqual(m.snapshot(), before);
  m.resume(); assert.equal(m.snapshot().phase, 'done'); m.tick(); assert.equal(m.snapshot().keepWarmRemaining, 49.5);
  assert.equal(m.history.length, 1); return { pausedSeconds: 50, resumedSeconds: 49.5, history: 1 };
});
test('保温规则关闭与编辑互不误重置', '完成后启动1分钟保温，修改autoResume，再关保温，再开2分钟', '无关编辑保持剩余，关闭清零，重新开启按新时长120秒', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.keepWarm = true; r.keepWarmMinutes = 1; m.setRules(r);
  m.start(tinyRecipe()); runUntil(m, 'done'); m.tick(); r.autoResume = false; m.setRules(r);
  assert.equal(m.snapshot().keepWarmRemaining, 59.5); r.keepWarm = false; m.setRules(r); assert.equal(m.snapshot().keepWarmRemaining, 0);
  r.keepWarm = true; r.keepWarmMinutes = 2; m.setRules(r); assert.equal(m.snapshot().keepWarmRemaining, 120);
  return { unrelatedEditPreserved: 59.5, disabled: 0, reenabled: 120 };
});
test('保温时长编辑从下一杯生效', '本次1分钟保温已剩59.5秒，将配置改为2分钟', '当前倒计时保持59.5秒，再做一杯完成后才使用120秒', () => {
  const m = new CoffeeMachine(), r = new RuleConfig(); r.keepWarm = true; r.keepWarmMinutes = 1; m.setRules(r);
  m.start(tinyRecipe()); runUntil(m, 'done'); m.tick(); assert.equal(m.snapshot().keepWarmRemaining, 59.5);
  r.keepWarmMinutes = 2; m.setRules(r); assert.equal(m.snapshot().keepWarmRemaining, 59.5);
  m.tick(); assert.equal(m.snapshot().keepWarmRemaining, 59); assert.equal(m.rules.keepWarmMinutes, 2);
  assert.equal(m.start(tinyRecipe()), true); assert.equal(m.snapshot().keepWarmRemaining, 0); runUntil(m, 'done');
  assert.equal(m.snapshot().keepWarmRemaining, 120); assert.equal(m.history.length, 2);
  return { editedConfigurationMinutes: 2, currentTimerPreserved: 59.5, nextCupTimerSeconds: 120, history: 2 };
});
test('新增规则数值范围防御', '阈值-1/900/NaN，保温分钟0/99/2.6/NaN', '阈值限制0..500，分钟限制1..30整数，安全联锁仍不可关闭', () => {
  const m = new CoffeeMachine(), r = new RuleConfig();
  r.lowWaterThreshold = -1; r.keepWarmMinutes = 0; m.setRules(r); assert.equal(m.rules.lowWaterThreshold, 0); assert.equal(m.rules.keepWarmMinutes, 1);
  r.lowWaterThreshold = 900; r.keepWarmMinutes = 99; m.setRules(r); assert.equal(m.rules.lowWaterThreshold, 500); assert.equal(m.rules.keepWarmMinutes, 30);
  r.keepWarmMinutes = 2.6; m.setRules(r); assert.equal(m.rules.keepWarmMinutes, 3);
  r.lowWaterThreshold = NaN; r.keepWarmMinutes = NaN; r.waterGuard = false; r.temperatureGate = false; m.setRules(r);
  assert.equal(m.rules.lowWaterThreshold, 0); assert.equal(m.rules.keepWarmMinutes, 1);
  assert.equal(m.rules.waterGuard, true); assert.equal(m.rules.temperatureGate, true);
  return { thresholds: [0, 500, 0], minutes: [1, 30, 3, 1], mandatoryInterlocks: true };
});
test('记录评价保存与订单参数不可变', '完成咖啡后评分5/刚好/含两端空格短评', '评分口感短评被保存且trim，制作参数不变化，可重复更新评价', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); runUntil(m, 'done'); const record = m.history[0];
  const original = [record.name, record.temperature, record.strength, record.water, record.milk, record.foam, record.cupSize, record.seconds];
  assert.equal(m.reviewRecord(record.id, 5, '刚好', '  香气刚好  '), true);
  assert.equal(record.rating, 5); assert.equal(record.taste, '刚好'); assert.equal(record.note, '香气刚好');
  assert.equal(m.reviewRecord(record.id, 3, '偏苦', ''), true); assert.equal(record.note, '');
  assert.deepEqual([record.name, record.temperature, record.strength, record.water, record.milk, record.foam, record.cupSize, record.seconds], original);
  return { updatedRating: 3, updatedTaste: '偏苦', trimmed: true, orderUnchanged: true };
});
test('评价异常原子拒绝', '不存在id、评分0/6/1.5/NaN、无效口感、81字短评', '返回false，已有评价及订单不改变；80字允许', () => {
  const m = new CoffeeMachine(); m.start(tinyRecipe()); runUntil(m, 'done'); const id = m.history[0].id;
  m.reviewRecord(id, 4, '刚好', '保留'); const before = JSON.stringify(m.history[0]);
  for (const rating of [0, 6, 1.5, NaN]) assert.equal(m.reviewRecord(id, rating, '刚好', ''), false);
  assert.equal(m.reviewRecord('missing', 5, '刚好', ''), false);
  assert.equal(m.reviewRecord(id, 5, '非常好', ''), false); assert.equal(m.reviewRecord(id, 5, '刚好', '字'.repeat(81)), false);
  assert.equal(JSON.stringify(m.history[0]), before); assert.equal(m.reviewRecord(id, 5, '刚好', '字'.repeat(80)), true);
  return { invalidRejected: 7, previousReviewPreserved: true, maxNoteLength: 80 };
});
test('口感微调推荐方向与历史隔离', '偏苦/偏淡/刚好记录，温度92浓度3水120奶140厚沫杯350', '偏苦91℃/2，偏淡93℃/4，刚好不变；保留比例与杯型奶沫；原记录不变', () => {
  const record = new BrewRecord(); record.id = 'taste'; record.name = '我的拿铁'; record.temperature = 92; record.strength = 3;
  record.water = 120; record.milk = 140; record.foam = 2; record.cupSize = 350;
  for (const [taste, temperature, strength] of [['偏苦', 91, 2], ['偏淡', 93, 4], ['刚好', 92, 3]]) {
    record.taste = taste; const before = JSON.stringify(record); const recipe = tunedRecipe(record);
    assert.equal(recipe.temperature, temperature); assert.equal(recipe.strength, strength); assert.equal(recipe.name, '我的拿铁·微调');
    assert.equal(recipe.water, 120); assert.equal(recipe.milk, 140); assert.equal(recipe.foam, 2); assert.equal(recipe.cupSize, 350);
    assert.equal(validateRecipe(recipe), ''); assert.equal(JSON.stringify(record), before);
  }
  return { bitter: [91, 2], weak: [93, 4], justRight: [92, 3], historicalOrderUnchanged: true };
});
test('口感微调上下限', '80℃浓度1偏苦，以及98℃浓度5偏淡', '推荐不突破80..98℃及浓度1..5，仍有效', () => {
  const record = new BrewRecord(); record.id = 'edge'; record.name = '边界'; record.water = 60; record.cupSize = 200;
  record.temperature = 80; record.strength = 1; record.taste = '偏苦'; const low = tunedRecipe(record);
  assert.equal(low.temperature, 80); assert.equal(low.strength, 1); assert.equal(validateRecipe(low), '');
  record.temperature = 98; record.strength = 5; record.taste = '偏淡'; const high = tunedRecipe(record);
  assert.equal(high.temperature, 98); assert.equal(high.strength, 5); assert.equal(validateRecipe(high), '');
  record.name = '晨'.repeat(20);
  assert.equal(tunedRecipe(record).name, '晨'.repeat(17) + '·微调');
  return { lower: [80, 1], upper: [98, 5], maxDraftNameLength: 20 };
});

const summary = { generatedAt: new Date().toISOString(), runtime: process.version, source: 'entry/src/main/ets/model/CoffeeMachine.ets', simulatedTickSeconds: 0.5, total: results.length, passed: results.filter(r => r.passed).length, failed: results.filter(r => !r.passed).length, results };
const resultDir = path.join(__dirname, 'results'); fs.mkdirSync(resultDir, { recursive: true });
fs.writeFileSync(path.join(resultDir, 'engine-results.json'), JSON.stringify(summary, null, 2), 'utf8');
fs.writeFileSync(path.join(resultDir, 'engine-results.md'), '# 咖啡机业务逻辑测试结果\n\n' +
  `执行时间：${summary.generatedAt}\n\n运行环境：Node ${summary.runtime}，使用 DevEco Studio 随附 TypeScript 对真实 CoffeeMachine.ets 转译后运行。每个 tick 模拟 0.5 秒。\n\n` +
  `结果：${summary.passed}/${summary.total} 通过，${summary.failed} 失败。\n\n` +
  '| 测试场景 | 输入 | 预期 | 实际结果 |\n| --- | --- | --- | --- |\n' + results.map(r => `| ${r.name} | ${r.input} | ${r.expected} | ${r.passed ? '通过' : '失败'} · ${JSON.stringify(r.actual)} |`).join('\n') + '\n', 'utf8');
process.stdout.write(`\n${summary.passed}/${summary.total} passed; ${summary.failed} failed. Evidence: tests/results/engine-results.json\n`);
if (summary.failed) process.exitCode = 1;

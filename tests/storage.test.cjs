/* Preferences is stubbed; exercises the actual service source without device storage. */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const assert = require('node:assert/strict');
const ts = require(process.env.COFFEE_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor-ohos-plugin/node_modules/typescript/lib/typescript.js');
const root = path.resolve(__dirname, '..');
const results = [];
let value = '', failOpen = false, failWrite = false, trace = [];
const backend = {
  async get(key, fallback) { return value || fallback; },
  async put(key, next) {
    trace.push('put:' + JSON.parse(next).recipeName);
    if (failWrite) throw new Error('stub disk full');
    value = next;
  },
  async flush() { trace.push('flush'); }
};
function loadSource(relative, mockedRequire) {
  const filename = path.join(root, relative);
  const compiled = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS, strict: true },
    fileName: filename.replace(/\.ets$/, '.ts'), reportDiagnostics: true
  });
  const errors = (compiled.diagnostics || []).filter(d => d.category === ts.DiagnosticCategory.Error);
  assert.equal(errors.length, 0, errors.map(d => ts.flattenDiagnosticMessageText(d.messageText, '\n')).join('\n'));
  const loaded = new Module(filename, module);
  loaded.filename = filename;
  loaded.paths = module.paths;
  if (mockedRequire) loaded.require = mockedRequire;
  loaded._compile(compiled.outputText, filename);
  return loaded.exports;
}
const model = loadSource('entry/src/main/ets/model/CoffeeMachine.ets');
const service = loadSource('entry/src/main/ets/service/CoffeeStorage.ets', name => {
  if (name === '@kit.ArkData') return { preferences: { async getPreferences() {
    if (failOpen) throw new Error('stub unavailable');
    return backend;
  } } };
  if (name === '../model/CoffeeMachine') return model;
  throw new Error('Unexpected dependency: ' + name);
});
async function test(name, input, expected, run) {
  value = ''; failOpen = false; failWrite = false; trace = [];
  try {
    const actual = await run();
    results.push({ name, input, expected, actual, passed: true });
    process.stdout.write('PASS ' + name + '\n');
  } catch (error) {
    results.push({ name, input, expected, actual: error.message, passed: false });
    process.stdout.write('FAIL ' + name + ': ' + error.message + '\n');
  }
}
(async () => {
  await test('首次启动使用默认值', 'Preferences无snapshot_v1', '返回默认值，服务可用，无错误提示', async () => {
    const storage = new service.CoffeeStorage();
    const data = await storage.load({});
    assert.equal(data.water, 850); assert.equal(data.recipes.length, 0);
    assert.equal(data.recipeName, '晨光拿铁'); assert.equal(data.strength, 3); assert.equal(data.milkAmount, 140);
    assert.equal(storage.available, true); assert.equal(storage.loadWarning, '');
    return { water: data.water, recipes: data.recipes.length, recipeName: data.recipeName, strength: data.strength, milk: data.milkAmount, available: storage.available };
  });
  await test('保存并跨实例恢复', '98℃/浓度5/水300ml/奶200ml，历史记录1条', '合法值不被截断，模型恢复为Recipe/BrewRecord/RuleConfig实例', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({});
    const data = new service.StoredCoffeeData();
    data.recipeName = '上限特调'; data.temperature = 98; data.strength = 5; data.waterAmount = 300; data.milkAmount = 200; data.cupSize = 500;
    data.recipes = [new model.Recipe('r1', '上限特调', '测试', 98, 5, 200, 300)];
    data.recipes[0].cupSize = 500;
    const record = new model.BrewRecord();
    Object.assign(record, { id: 'h1', name: '上限特调', time: '2026-11-27 12:00', temperature: 98, strength: 5, water: 300, milk: 200, seconds: 30, cupSize: 500 });
    data.history = [record]; data.rules.autoResume = false; data.rules.keepWarm = true;
    await storage.save(data);
    const reopened = new service.CoffeeStorage(); const restored = await reopened.load({});
    assert.equal(restored.strength, 5); assert.equal(restored.temperature, 98); assert.equal(restored.waterAmount, 300);
    assert.ok(restored.recipes[0] instanceof model.Recipe); assert.ok(restored.history[0] instanceof model.BrewRecord);
    assert.ok(restored.rules instanceof model.RuleConfig); assert.equal(restored.history[0].strength, 5);
    assert.equal(restored.rules.autoResume, false); assert.equal(restored.rules.keepWarm, true);
    assert.deepEqual(trace, ['put:上限特调', 'flush']);
    return { temperature: restored.temperature, strength: restored.strength, water: restored.waterAmount, history: restored.history.length, rebuiltClasses: true };
  });
  await test('损坏JSON回退默认值', 'snapshot_v1={broken json', '不崩溃，默认配方，并提供损坏提示', async () => {
    value = '{broken json'; const storage = new service.CoffeeStorage(); const data = await storage.load({});
    assert.equal(data.water, 850); assert.match(storage.loadWarning, /格式异常/); assert.equal(storage.available, true);
    return { water: data.water, warning: storage.loadWarning };
  });
  await test('无效数值与集合边界', '库存-99/9999、温度字符串、16配方、35历史', '库存裁剪到0/250/800，温度默认92；最多12配方/30历史；安全联锁保持开启', async () => {
    const data = new service.StoredCoffeeData();
    data.water = -99; data.beans = 9999; data.milk = 9999; data.temperature = 'invalid';
    data.rules.temperatureGate = false; data.rules.waterGuard = false;
    data.recipes = Array.from({ length: 16 }, (_, i) => new model.Recipe('r' + i, '配方' + i, '测试', 92, 3, 100, 100));
    data.history = Array.from({ length: 35 }, (_, i) => Object.assign(new model.BrewRecord(), { id: 'h' + i, name: '咖啡', time: '12:00', temperature: 92, strength: 3, water: 100, milk: 100, seconds: 25 }));
    value = JSON.stringify(data); const storage = new service.CoffeeStorage(); const restored = await storage.load({});
    assert.equal(restored.water, 0); assert.equal(restored.beans, 250); assert.equal(restored.milk, 800); assert.equal(restored.temperature, 92);
    assert.equal(restored.recipes.length, 12); assert.equal(restored.history.length, 30);
    assert.equal(restored.rules.temperatureGate, true); assert.equal(restored.rules.waterGuard, true);
    return { water: restored.water, beans: restored.beans, milk: restored.milk, recipes: restored.recipes.length, history: restored.history.length };
  });
  await test('存储不可用仍可返回默认配置', 'getPreferences抛异常', 'available=false，默认值可用且给出提示', async () => {
    failOpen = true; const storage = new service.CoffeeStorage(); const data = await storage.load({});
    assert.equal(storage.available, false); assert.equal(data.temperature, 92); assert.match(storage.loadWarning, /无法读取/);
    return { available: storage.available, warning: storage.loadWarning };
  });
  await test('连续保存顺序与对象快照', '同一对象依次改名为第一杯/第二杯后立即并发save', 'put/flush逐次执行，最终第二杯；入队时的第一杯不受后续修改影响', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({}); const data = new service.StoredCoffeeData();
    data.recipeName = '第一杯'; const first = storage.save(data); data.recipeName = '第二杯'; const second = storage.save(data);
    await Promise.all([first, second]);
    assert.deepEqual(trace, ['put:第一杯', 'flush', 'put:第二杯', 'flush']); assert.equal(JSON.parse(value).recipeName, '第二杯');
    return { trace, final: JSON.parse(value).recipeName };
  });
  await test('写入失败后可再次保存', '第一次put失败，第二次恢复', '第一次显式拒绝且available=false；第二次正常flush并恢复available=true', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({}); const data = new service.StoredCoffeeData();
    failWrite = true; await assert.rejects(storage.save(data), /保存失败/); assert.equal(storage.available, false);
    failWrite = false; data.recipeName = '重新保存'; await storage.save(data); assert.equal(storage.available, true);
    assert.equal(JSON.parse(value).recipeName, '重新保存');
    return { recovered: true, available: storage.available };
  });
  await test('首次打开失败后重试可恢复', '首次getPreferences失败，存储恢复后点击保存重试', '重新获取Preferences后成功put和flush，无需重启应用', async () => {
    failOpen = true; const storage = new service.CoffeeStorage(); await storage.load({});
    assert.equal(storage.available, false); failOpen = false;
    const data = new service.StoredCoffeeData(); data.recipeName = '恢复后的配方';
    await storage.save(data); assert.equal(storage.available, true);
    assert.equal(JSON.parse(value).recipeName, '恢复后的配方');
    return { recovered: true, available: storage.available, name: JSON.parse(value).recipeName };
  });
  await test('schema1旧配方与大杯历史迁移', '旧snapshot_v1中500ml配方/历史，缺失cup/foam/评价/新规则', 'schema升级2，大杯为500不截断；新增字段默认完整，原key保持', async () => {
    value = JSON.stringify({ schemaVersion: 1, water: 900, beans: 170, milk: 600, temperature: 94, strength: 4,
      milkAmount: 200, waterAmount: 300, recipeName: '旧版大拿铁',
      recipes: [{ id: 'legacy', name: '旧版大拿铁', subtitle: '旧数据', temperature: 94, strength: 4, milk: 200, water: 300 }],
      history: [{ id: 'old-history', name: '旧版大拿铁', time: '2026-11-27 12:00', temperature: 94, strength: 4, milk: 200, water: 300, seconds: 40 }],
      rules: { temperatureGate: true, waterGuard: true, autoResume: false, keepWarm: false } });
    const storage = new service.CoffeeStorage(); const data = await storage.load({});
    assert.equal(data.schemaVersion, 2); assert.equal(data.cupSize, 500); assert.equal(data.milkAmount, 200);
    assert.equal(data.recipes[0].cupSize, 500); assert.equal(data.recipes[0].milk, 200); assert.equal(data.recipes[0].foam, 0);
    assert.equal(data.history[0].cupSize, 500); assert.equal(data.history[0].milk, 200); assert.equal(data.history[0].rating, 0);
    assert.equal(data.history[0].taste, ''); assert.equal(data.history[0].note, ''); assert.equal(data.rules.lowWaterReminder, true);
    assert.equal(data.rules.lowWaterThreshold, 200); assert.equal(data.rules.keepWarmMinutes, 10); assert.equal(data.rules.autoResume, false);
    await storage.save(data); assert.equal(JSON.parse(value).schemaVersion, 2);
    return { schema: data.schemaVersion, currentCup: data.cupSize, savedCup: data.recipes[0].cupSize, historyCup: data.history[0].cupSize, oldMilkPreserved: data.history[0].milk, newRules: data.rules };
  });
  await test('新字段与评价跨实例完整恢复', '收藏默认配方，500ml杯厚奶沫，4星偏苦笔记，水位阈值320/保温25分', 'cup/foam/favorite/default/review/rules值跨实例不丢失', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({}); const data = new service.StoredCoffeeData();
    const recipe = new model.Recipe('saved-foam', '云顶大拿铁', '我的专属配方', 92, 4, 150, 160);
    recipe.cupSize = 500; recipe.foam = 2; recipe.favorite = true;
    data.recipes = [recipe]; data.defaultRecipeId = recipe.id; data.cupSize = 500; data.foam = 2;
    const record = new model.BrewRecord(); Object.assign(record, { id: 'rated', name: recipe.name, time: '2026-11-28 12:00', temperature: 92,
      strength: 4, milk: 150, water: 160, seconds: 32, cupSize: 500, foam: 2, rating: 4, taste: '偏苦', note: '下一杯降低浓度，奶沫很细腻' });
    data.history = [record]; data.rules.lowWaterReminder = false; data.rules.lowWaterThreshold = 320; data.rules.keepWarmMinutes = 25;
    await storage.save(data); const reopened = new service.CoffeeStorage(); const restored = await reopened.load({});
    assert.equal(restored.recipes[0].favorite, true); assert.equal(restored.recipes[0].foam, 2); assert.equal(restored.recipes[0].cupSize, 500);
    assert.equal(restored.defaultRecipeId, 'saved-foam'); assert.equal(restored.cupSize, 500); assert.equal(restored.foam, 2);
    assert.equal(restored.history[0].rating, 4); assert.equal(restored.history[0].taste, '偏苦'); assert.equal(restored.history[0].note, record.note);
    assert.equal(restored.rules.lowWaterReminder, false); assert.equal(restored.rules.lowWaterThreshold, 320); assert.equal(restored.rules.keepWarmMinutes, 25);
    return { favorite: restored.recipes[0].favorite, default: restored.defaultRecipeId, review: restored.history[0], rules: restored.rules };
  });
  await test('删除配方清除悬空默认引用', 'defaultRecipeId指向已删除配方', '再次保存和打开时defaultRecipeId为空', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({}); const data = new service.StoredCoffeeData(); data.defaultRecipeId = 'removed';
    await storage.save(data); const restored = await new service.CoffeeStorage().load({});
    assert.equal(restored.defaultRecipeId, ''); return { default: restored.defaultRecipeId };
  });
  await test('拒绝保存超杯容量和无效配方名', '350ml杯盛500ml，或名字含换行', 'save显式拒绝并保留已落盘内容', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({}); const data = new service.StoredCoffeeData();
    await storage.save(data); const before = value;
    data.recipes = [new model.Recipe('oversize', '过量拿铁', '', 92, 3, 200, 300)];
    await assert.rejects(storage.save(data), /超出/); assert.equal(value, before);
    data.recipes[0].cupSize = 500; data.recipes[0].name = '换行\n配方';
    await assert.rejects(storage.save(data), /名称/); assert.equal(value, before);
    return { invalidVolumeRejected: true, invalidNameRejected: true, previousSnapshotPreserved: true };
  });
  await test('损坏新字段使用边界默认值', 'threshold999/minutes0/rating9、超长note、缺失default', '阈值500/保温1/评分5/笔记120字；非法配方跳过', async () => {
    const data = new service.StoredCoffeeData(); data.rules.lowWaterThreshold = 999; data.rules.keepWarmMinutes = 0;
    const record = new model.BrewRecord(); Object.assign(record, { id: 'bad-review', name: '咖啡', time: '12:00', temperature: 92, strength: 3,
      milk: 100, water: 100, seconds: 20, rating: 9, note: '字'.repeat(200) }); data.history = [record];
    data.recipes = [new model.Recipe('bad', '超量配方', '', 92, 3, 200, 300)]; data.defaultRecipeId = 'bad';
    value = JSON.stringify(data); const storage = new service.CoffeeStorage(); const restored = await storage.load({});
    assert.equal(restored.rules.lowWaterThreshold, 500); assert.equal(restored.rules.keepWarmMinutes, 1);
    assert.equal(restored.history[0].rating, 5); assert.equal(restored.history[0].note.length, 120);
    assert.equal(restored.recipes.length, 0); assert.equal(restored.defaultRecipeId, ''); assert.match(storage.loadWarning, /跳过/);
    return { threshold: restored.rules.lowWaterThreshold, minutes: restored.rules.keepWarmMinutes, rating: restored.history[0].rating,
      noteLength: restored.history[0].note.length, recipes: restored.recipes.length, warning: storage.loadWarning };
  });
  await test('入队保存隔离嵌套对象后续变动', '调用save后立即改配方、评价、规则和默认引用', '首次保存保留调用瞬间的深层内容，不被旧实例或引用污染', async () => {
    const storage = new service.CoffeeStorage(); await storage.load({}); const data = new service.StoredCoffeeData();
    const recipe = new model.Recipe('isolated', '保存时的名字', '', 92, 3, 100, 100); recipe.favorite = true;
    data.recipes = [recipe]; data.defaultRecipeId = recipe.id; data.rules.lowWaterThreshold = 275;
    const record = new model.BrewRecord(); Object.assign(record, { id: 'review-isolated', name: '咖啡', time: '12:00', temperature: 92,
      strength: 3, water: 100, milk: 100, seconds: 25, rating: 4, taste: '刚好', note: '保存时的笔记' }); data.history = [record];
    const saving = storage.save(data);
    recipe.name = '保存后的修改'; recipe.favorite = false; record.note = '后续修改'; record.rating = 1;
    data.rules.lowWaterThreshold = 100; data.defaultRecipeId = ''; data.recipes.pop();
    await saving; const restored = await new service.CoffeeStorage().load({});
    assert.equal(restored.recipes[0].name, '保存时的名字'); assert.equal(restored.recipes[0].favorite, true);
    assert.equal(restored.history[0].rating, 4); assert.equal(restored.history[0].note, '保存时的笔记');
    assert.equal(restored.rules.lowWaterThreshold, 275); assert.equal(restored.defaultRecipeId, 'isolated');
    return { name: restored.recipes[0].name, favorite: restored.recipes[0].favorite, note: restored.history[0].note,
      rating: restored.history[0].rating, threshold: restored.rules.lowWaterThreshold, default: restored.defaultRecipeId };
  });
  const output = path.join(__dirname, 'results'); fs.mkdirSync(output, { recursive: true });
  fs.writeFileSync(path.join(output, 'storage-results.json'), JSON.stringify({ generatedAt: new Date().toISOString(), method: 'actual CoffeeStorage.ets + in-memory Preferences stub', results }, null, 2));
  fs.writeFileSync(path.join(output, 'storage-results.md'), '# 本地持久化模块测试记录\n\n测试方法：真实 CoffeeStorage.ets 业务代码，Preferences 使用内存 Mock；未替代真机持久化验证。\n\n' + results.map(r => `## ${r.passed ? 'PASS' : 'FAIL'} ${r.name}\n\n- 输入：${r.input}\n- 预期：${r.expected}\n- 实际：\`${JSON.stringify(r.actual)}\`\n`).join('\n'));
  process.stdout.write(`\n${results.filter(r => r.passed).length}/${results.length} passed\n`);
  process.exitCode = results.some(r => !r.passed) ? 1 : 0;
})().catch(error => { process.stderr.write(error.stack + '\n'); process.exitCode = 1; });

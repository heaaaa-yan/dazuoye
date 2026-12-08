/* Tests the actual RecipeBook.ets domain module, without ArkUI or device APIs. */
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const Module = require('node:module');
const assert = require('node:assert/strict');
const ts = require(process.env.COFFEE_TYPESCRIPT || 'C:/Program Files/Huawei/DevEco Studio/tools/hvigor/hvigor-ohos-plugin/node_modules/typescript/lib/typescript.js');
const root = path.resolve(__dirname, '..');
function load(relative, mockedRequire) {
  const filename = path.join(root, relative);
  const compiled = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { target: ts.ScriptTarget.ES2020, module: ts.ModuleKind.CommonJS, strict: true },
    fileName: filename.replace(/\.ets$/, '.ts'), reportDiagnostics: true
  });
  const errors = (compiled.diagnostics || []).filter(d => d.category === ts.DiagnosticCategory.Error);
  assert.equal(errors.length, 0, errors.map(d => ts.flattenDiagnosticMessageText(d.messageText, '\n')).join('\n'));
  const loaded = new Module(filename, module); loaded.filename = filename; loaded.paths = module.paths;
  if (mockedRequire) loaded.require = mockedRequire;
  loaded._compile(compiled.outputText, filename); return loaded.exports;
}
const model = load('entry/src/main/ets/model/CoffeeMachine.ets');
const { RecipeBook } = load('entry/src/main/ets/model/RecipeBook.ets', name => {
  if (name === './CoffeeMachine') return model;
  throw new Error('Unexpected dependency: ' + name);
});
const results = [];
function test(name, input, expected, run) {
  try {
    const actual = run(); results.push({ name, input, expected, actual, passed: true });
    process.stdout.write('PASS ' + name + '\n');
  } catch (error) {
    results.push({ name, input, expected, actual: error.message, passed: false });
    process.stdout.write('FAIL ' + name + ': ' + error.message + '\n');
  }
}
function recipe(name = '我的特调') { return new model.Recipe('editor', name, '测试配方', 92, 3, 120, 120); }

test('创建配方生成独立稳定编号', '连续创建两杯，编辑器使用相同id', '编号唯一且不使用编辑器id，输入对象不被修改，替换recipes数组', () => {
  const book = new RecipeBook(); const firstArray = book.recipes; const source = recipe('  早安特调  ');
  assert.equal(book.create(source), ''); const id = book.recipes[0].id;
  assert.ok(id.startsWith('custom-')); assert.notEqual(id, source.id); assert.equal(source.name, '  早安特调  ');
  assert.equal(book.recipes[0].name, '早安特调'); assert.notEqual(book.recipes, firstArray);
  assert.equal(book.create(recipe('午后特调')), ''); assert.notEqual(book.recipes[1].id, id);
  assert.equal(book.recipes[0].id, id);
  return { ids: book.recipes.map(item => item.id), name: book.recipes[0].name, newArray: true };
});
test('配方编辑保留编号收藏与默认', '收藏并设默认后修改名称/杯型/奶沫，输入另一个id和favorite=false', '内容更新而id/favorite/default不变，数组替换', () => {
  const book = new RecipeBook(); book.create(recipe()); const id = book.recipes[0].id;
  book.toggleFavorite(id); book.setDefault(id); const oldArray = book.recipes;
  const edited = recipe('云顶特调'); edited.cupSize = 500; edited.foam = 2;
  assert.equal(book.update(id, edited), '');
  assert.equal(book.recipes[0].id, id); assert.equal(book.recipes[0].favorite, true); assert.equal(book.defaultId, id);
  assert.equal(book.recipes[0].cupSize, 500); assert.equal(book.recipes[0].foam, 2); assert.notEqual(book.recipes, oldArray);
  return { idRetained: true, favorite: true, defaultRetained: true, cup: 500, foam: 2 };
});
test('删除默认配方清除引用', '删除默认项，再重复删除', '第一次true且default清空；第二次false', () => {
  const book = new RecipeBook(); book.create(recipe()); const id = book.recipes[0].id; book.setDefault(id);
  assert.equal(book.remove(id), true); assert.equal(book.defaultId, ''); assert.equal(book.recipes.length, 0); assert.equal(book.remove(id), false);
  return { count: book.recipes.length, default: book.defaultId, repeatedDelete: false };
});
test('复制预设与已保存配方自动命名', '连续复制同一20字配方，再复制已保存项', '名称≤20且唯一，使用新id，复制项不继承收藏或默认', () => {
  const book = new RecipeBook(); const source = recipe('一二三四五六七八九十一二三四五六七八九十'); source.favorite = true;
  assert.equal(book.duplicate(source), ''); assert.equal(book.duplicate(source), '');
  const first = book.recipes[0]; book.setDefault(first.id); assert.equal(book.duplicate(first), '');
  assert.equal(book.recipes.length, 3); assert.equal(new Set(book.recipes.map(item => item.name)).size, 3);
  assert.equal(new Set(book.recipes.map(item => item.id)).size, 3);
  assert.ok(book.recipes.every(item => item.name.length <= 20 && item.favorite === false)); assert.equal(book.defaultId, first.id);
  return { names: book.recipes.map(item => item.name), allUnfavorited: true, defaultUnchanged: true };
});
test('收藏排序稳定且可切换', '三项原顺序A/B/C，收藏C再B，取消C收藏', '收藏优先但保留原相对顺序，取消恢复其余项位置', () => {
  const book = new RecipeBook(); ['A', 'B', 'C'].forEach(name => book.create(recipe(name)));
  book.toggleFavorite(book.recipes[2].id); book.toggleFavorite(book.recipes[1].id);
  assert.deepEqual(book.sorted().map(item => item.name), ['B', 'C', 'A']);
  book.toggleFavorite(book.recipes[2].id); assert.deepEqual(book.sorted().map(item => item.name), ['B', 'A', 'C']);
  assert.equal(book.toggleFavorite('missing'), false); return { order: book.sorted().map(item => item.name) };
});
test('find与sorted返回防御复制', '修改find与sorted结果的名字、水量、收藏，清空sorted返回数组', '配方本内部数据与条数不变', () => {
  const book = new RecipeBook(); const input = recipe(); book.create(input); input.water = 300;
  const found = book.find(book.recipes[0].id); found.name = '外部篡改'; found.water = 300;
  const sorted = book.sorted(); sorted[0].favorite = true; sorted.pop();
  assert.equal(book.recipes[0].name, '我的特调'); assert.equal(book.recipes[0].water, 120); assert.equal(book.recipes[0].favorite, false);
  assert.equal(book.recipes.length, 1); assert.equal(book.find('missing'), undefined);
  return { internalName: book.recipes[0].name, internalWater: book.recipes[0].water, favorite: false, count: 1 };
});
test('拒绝空白过长和控制字符名称', '空白/21字/换行/Tab名称，以及重复trim后名称', 'create或update返回具体错误且配方本不变', () => {
  const book = new RecipeBook();
  for (const name of ['   ', '字'.repeat(21), '换行\n配方', '制表\t配方']) assert.notEqual(book.create(recipe(name)), '');
  assert.equal(book.create(recipe('同名')), ''); assert.match(book.create(recipe(' 同名 ')), /同名/);
  assert.equal(book.create(recipe('第二杯')), ''); assert.match(book.update(book.recipes[1].id, recipe('同名')), /同名/);
  assert.equal(book.recipes.length, 2); return { invalidNamesRejected: 5, duplicateUpdateRejected: true, count: 2 };
});
test('非法配方不能创建或覆盖', '200ml杯装240ml、非法杯型、零奶打沫', '验证失败并保留原配方', () => {
  const book = new RecipeBook(); book.create(recipe()); const id = book.recipes[0].id;
  const small = recipe('小杯'); small.cupSize = 200; assert.match(book.create(small), /超出/);
  const invalidCup = recipe('未知杯型'); invalidCup.cupSize = 250; assert.match(book.update(id, invalidCup), /杯型/);
  const foam = recipe('无奶奶沫'); foam.milk = 0; foam.foam = 1; assert.match(book.create(foam), /牛奶/);
  assert.equal(book.recipes.length, 1); assert.equal(book.recipes[0].name, '我的特调');
  return { rejectedSmallCup: true, rejectedInvalidCup: true, rejectedFoam: true, originalPreserved: true };
});
test('12项容量边界可编辑不能新增', '填满12项后新增/复制，编辑其中一项，再删一项新增', '第13项拒绝；满容量仍可编辑；删除后可补入', () => {
  const book = new RecipeBook(); for (let i = 0; i < 12; i++) assert.equal(book.create(recipe('配方' + i)), '');
  assert.match(book.create(recipe('第十三杯')), /12/); assert.match(book.duplicate(model.defaultRecipes()[0]), /12/);
  assert.equal(book.update(book.recipes[0].id, recipe('编辑成功')), ''); book.remove(book.recipes[1].id);
  assert.equal(book.create(recipe('补入一杯')), ''); assert.equal(book.recipes.length, 12);
  return { finalCount: book.recipes.length, updateAtCapacity: true, overflowRejected: true };
});
test('设置默认只接受存在项', '设置不存在id，设置已有项，传空串清除', '失效项false不改变default，已有项true，空串清除', () => {
  const book = new RecipeBook(); book.create(recipe()); const id = book.recipes[0].id;
  assert.equal(book.setDefault('missing'), false); assert.equal(book.setDefault(id), true); assert.equal(book.defaultId, id);
  assert.equal(book.setDefault('still-missing'), false); assert.equal(book.defaultId, id);
  assert.equal(book.setDefault(''), true); assert.equal(book.defaultId, '');
  return { missingRejected: true, validAccepted: true, clearAccepted: true };
});
test('构造恢复防御复制并清除悬空默认', '有效项、重复id、重复name、非法容量混合输入', '只保留有效唯一项，恢复默认必须存在，不修改输入', () => {
  const first = recipe('有效配方'); first.id = 'valid'; first.favorite = true;
  const duplicateId = recipe('同编号'); duplicateId.id = 'valid';
  const duplicateName = recipe('有效配方'); duplicateName.id = 'another';
  const invalid = recipe('超量'); invalid.id = 'bad'; invalid.cupSize = 200;
  const book = new RecipeBook([first, duplicateId, duplicateName, invalid], 'missing');
  assert.equal(book.recipes.length, 1); assert.equal(book.defaultId, ''); first.name = '外部修改'; assert.equal(book.recipes[0].name, '有效配方');
  const restored = new RecipeBook(book.recipes, 'valid'); assert.equal(restored.defaultId, 'valid');
  return { validCount: 1, danglingDefault: book.defaultId, restoredDefault: restored.defaultId, copied: true };
});
test('复制不能洗白非法原配方', '空名字/超容量原配方调用duplicate', '返回错误，不因追加副本名称而通过', () => {
  const book = new RecipeBook(); assert.notEqual(book.duplicate(recipe(' ')), '');
  const oversize = recipe('超容量'); oversize.cupSize = 200; assert.match(book.duplicate(oversize), /超出/);
  assert.equal(book.recipes.length, 0); return { rejected: 2, count: 0 };
});
test('所有写操作隔离旧数组中的对象', '保留旧recipes引用后依次create/update/favorite/remove，再修改旧对象', '新数组及未修改项也使用新实例，不受旧数组污染', () => {
  const book = new RecipeBook(); book.create(recipe('A')); book.create(recipe('B')); book.create(recipe('C'));
  let old = book.recipes; book.create(recipe('D')); old[0].name = '污染A'; assert.equal(book.recipes[0].name, 'A');
  old = book.recipes; book.update(book.recipes[1].id, recipe('新B')); old[0].water = 999; assert.equal(book.recipes[0].water, 120);
  old = book.recipes; book.toggleFavorite(book.recipes[2].id); old[0].favorite = true; assert.equal(book.recipes[0].favorite, false);
  old = book.recipes; book.remove(book.recipes[3].id); old[0].name = '再次污染'; assert.equal(book.recipes[0].name, 'A');
  return { writeOperationsIsolated: 4, unchangedRecipeStill: book.recipes[0].name, count: book.recipes.length };
});

const output = path.join(__dirname, 'results'); fs.mkdirSync(output, { recursive: true });
fs.writeFileSync(path.join(output, 'recipe-book-results.json'), JSON.stringify({ generatedAt: new Date().toISOString(), method: 'actual RecipeBook.ets + CoffeeMachine.ets source', results }, null, 2));
fs.writeFileSync(path.join(output, 'recipe-book-results.md'), '# 配方本模块测试记录\n\n真实 RecipeBook.ets 与 CoffeeMachine.ets 模块，无设备或界面替身。\n\n' + results.map(r => `## ${r.passed ? 'PASS' : 'FAIL'} ${r.name}\n\n- 输入：${r.input}\n- 预期：${r.expected}\n- 实际：\`${JSON.stringify(r.actual)}\`\n`).join('\n'));
process.stdout.write(`\n${results.filter(item => item.passed).length}/${results.length} passed\n`);
process.exitCode = results.some(item => !item.passed) ? 1 : 0;

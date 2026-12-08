# 配方本模块测试记录

真实 RecipeBook.ets 与 CoffeeMachine.ets 模块，无设备或界面替身。

## PASS 创建配方生成独立稳定编号

- 输入：连续创建两杯，编辑器使用相同id
- 预期：编号唯一且不使用编辑器id，输入对象不被修改，替换recipes数组
- 实际：`{"ids":["custom-1795842323033-1","custom-1795842323033-2"],"name":"早安特调","newArray":true}`

## PASS 配方编辑保留编号收藏与默认

- 输入：收藏并设默认后修改名称/杯型/奶沫，输入另一个id和favorite=false
- 预期：内容更新而id/favorite/default不变，数组替换
- 实际：`{"idRetained":true,"favorite":true,"defaultRetained":true,"cup":500,"foam":2}`

## PASS 删除默认配方清除引用

- 输入：删除默认项，再重复删除
- 预期：第一次true且default清空；第二次false
- 实际：`{"count":0,"default":"","repeatedDelete":false}`

## PASS 复制预设与已保存配方自动命名

- 输入：连续复制同一20字配方，再复制已保存项
- 预期：名称≤20且唯一，使用新id，复制项不继承收藏或默认
- 实际：`{"names":["一二三四五六七八九十一二三四五六七 副本","一二三四五六七八九十一二三四五六 副本2","一二三四五六七八九十一二三四五六 副本3"],"allUnfavorited":true,"defaultUnchanged":true}`

## PASS 收藏排序稳定且可切换

- 输入：三项原顺序A/B/C，收藏C再B，取消C收藏
- 预期：收藏优先但保留原相对顺序，取消恢复其余项位置
- 实际：`{"order":["B","A","C"]}`

## PASS find与sorted返回防御复制

- 输入：修改find与sorted结果的名字、水量、收藏，清空sorted返回数组
- 预期：配方本内部数据与条数不变
- 实际：`{"internalName":"我的特调","internalWater":120,"favorite":false,"count":1}`

## PASS 拒绝空白过长和控制字符名称

- 输入：空白/21字/换行/Tab名称，以及重复trim后名称
- 预期：create或update返回具体错误且配方本不变
- 实际：`{"invalidNamesRejected":5,"duplicateUpdateRejected":true,"count":2}`

## PASS 非法配方不能创建或覆盖

- 输入：200ml杯装240ml、非法杯型、零奶打沫
- 预期：验证失败并保留原配方
- 实际：`{"rejectedSmallCup":true,"rejectedInvalidCup":true,"rejectedFoam":true,"originalPreserved":true}`

## PASS 12项容量边界可编辑不能新增

- 输入：填满12项后新增/复制，编辑其中一项，再删一项新增
- 预期：第13项拒绝；满容量仍可编辑；删除后可补入
- 实际：`{"finalCount":12,"updateAtCapacity":true,"overflowRejected":true}`

## PASS 设置默认只接受存在项

- 输入：设置不存在id，设置已有项，传空串清除
- 预期：失效项false不改变default，已有项true，空串清除
- 实际：`{"missingRejected":true,"validAccepted":true,"clearAccepted":true}`

## PASS 构造恢复防御复制并清除悬空默认

- 输入：有效项、重复id、重复name、非法容量混合输入
- 预期：只保留有效唯一项，恢复默认必须存在，不修改输入
- 实际：`{"validCount":1,"danglingDefault":"","restoredDefault":"valid","copied":true}`

## PASS 复制不能洗白非法原配方

- 输入：空名字/超容量原配方调用duplicate
- 预期：返回错误，不因追加副本名称而通过
- 实际：`{"rejected":2,"count":0}`

## PASS 所有写操作隔离旧数组中的对象

- 输入：保留旧recipes引用后依次create/update/favorite/remove，再修改旧对象
- 预期：新数组及未修改项也使用新实例，不受旧数组污染
- 实际：`{"writeOperationsIsolated":4,"unchangedRecipeStill":"A","count":3}`

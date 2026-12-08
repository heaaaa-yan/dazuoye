# 本地持久化模块测试记录

测试方法：真实 CoffeeStorage.ets 业务代码，Preferences 使用内存 Mock；未替代真机持久化验证。

## PASS 首次启动使用默认值

- 输入：Preferences无snapshot_v1
- 预期：返回默认值，服务可用，无错误提示
- 实际：`{"water":850,"recipes":0,"recipeName":"晨光拿铁","strength":3,"milk":140,"available":true}`

## PASS 保存并跨实例恢复

- 输入：98℃/浓度5/水300ml/奶200ml，历史记录1条
- 预期：合法值不被截断，模型恢复为Recipe/BrewRecord/RuleConfig实例
- 实际：`{"temperature":98,"strength":5,"water":300,"history":1,"rebuiltClasses":true}`

## PASS 损坏JSON回退默认值

- 输入：snapshot_v1={broken json
- 预期：不崩溃，默认配方，并提供损坏提示
- 实际：`{"water":850,"warning":"本地记录格式异常，已安全恢复默认配方。"}`

## PASS 无效数值与集合边界

- 输入：库存-99/9999、温度字符串、16配方、35历史
- 预期：库存裁剪到0/250/800，温度默认92；最多12配方/30历史；安全联锁保持开启
- 实际：`{"water":0,"beans":250,"milk":800,"recipes":12,"history":30}`

## PASS 存储不可用仍可返回默认配置

- 输入：getPreferences抛异常
- 预期：available=false，默认值可用且给出提示
- 实际：`{"available":false,"warning":"暂时无法读取本地存储，本次仍可制作咖啡。"}`

## PASS 连续保存顺序与对象快照

- 输入：同一对象依次改名为第一杯/第二杯后立即并发save
- 预期：put/flush逐次执行，最终第二杯；入队时的第一杯不受后续修改影响
- 实际：`{"trace":["put:第一杯","flush","put:第二杯","flush"],"final":"第二杯"}`

## PASS 写入失败后可再次保存

- 输入：第一次put失败，第二次恢复
- 预期：第一次显式拒绝且available=false；第二次正常flush并恢复available=true
- 实际：`{"recovered":true,"available":true}`

## PASS 首次打开失败后重试可恢复

- 输入：首次getPreferences失败，存储恢复后点击保存重试
- 预期：重新获取Preferences后成功put和flush，无需重启应用
- 实际：`{"recovered":true,"available":true,"name":"恢复后的配方"}`

## PASS schema1旧配方与大杯历史迁移

- 输入：旧snapshot_v1中500ml配方/历史，缺失cup/foam/评价/新规则
- 预期：schema升级2，大杯为500不截断；新增字段默认完整，原key保持
- 实际：`{"schema":2,"currentCup":500,"savedCup":500,"historyCup":500,"oldMilkPreserved":200,"newRules":{"temperatureGate":true,"waterGuard":true,"autoResume":false,"keepWarm":false,"lowWaterReminder":true,"lowWaterThreshold":200,"keepWarmMinutes":10}}`

## PASS 新字段与评价跨实例完整恢复

- 输入：收藏默认配方，500ml杯厚奶沫，4星偏苦笔记，水位阈值320/保温25分
- 预期：cup/foam/favorite/default/review/rules值跨实例不丢失
- 实际：`{"favorite":true,"default":"saved-foam","review":{"id":"rated","name":"云顶大拿铁","time":"2026-11-28 12:00","temperature":92,"strength":4,"milk":150,"water":160,"seconds":32,"cupSize":500,"foam":2,"rating":4,"taste":"偏苦","note":"下一杯降低浓度，奶沫很细腻"},"rules":{"temperatureGate":true,"waterGuard":true,"autoResume":true,"keepWarm":false,"lowWaterReminder":false,"lowWaterThreshold":320,"keepWarmMinutes":25}}`

## PASS 删除配方清除悬空默认引用

- 输入：defaultRecipeId指向已删除配方
- 预期：再次保存和打开时defaultRecipeId为空
- 实际：`{"default":""}`

## PASS 拒绝保存超杯容量和无效配方名

- 输入：350ml杯盛500ml，或名字含换行
- 预期：save显式拒绝并保留已落盘内容
- 实际：`{"invalidVolumeRejected":true,"invalidNameRejected":true,"previousSnapshotPreserved":true}`

## PASS 损坏新字段使用边界默认值

- 输入：threshold999/minutes0/rating9、超长note、缺失default
- 预期：阈值500/保温1/评分5/笔记120字；非法配方跳过
- 实际：`{"threshold":500,"minutes":1,"rating":5,"noteLength":120,"recipes":0,"warning":"已跳过无效或重复的配方，其余本地记录已恢复。"}`

## PASS 入队保存隔离嵌套对象后续变动

- 输入：调用save后立即改配方、评价、规则和默认引用
- 预期：首次保存保留调用瞬间的深层内容，不被旧实例或引用污染
- 实际：`{"name":"保存时的名字","favorite":true,"note":"保存时的笔记","rating":4,"threshold":275,"default":"isolated"}`

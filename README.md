# 一杯刚好 · Just Right Coffee

**一台可以把咖啡做到一半、停下来补水，再接着做完的 HarmonyOS 模拟咖啡机。**

今天的出品是晨光拿铁。120 mL 咖啡，140 mL 牛奶，杯顶再留 30 mL 给厚奶沫。萃取到 **39%** 时，我把模拟水箱清空了。杯底已经有了一小层咖啡，接下来的 96 mL 该怎么补上？

[![一杯刚好作品预览，展示杯型校验、达温萃取、模拟缺水、手动补水与评价微调](docs/coffee-bar/espresso.webp)](https://github.com/heaaaa-yan/dazuoye/raw/refs/heads/main/docs/coffee-bar/just-right-coffee.mp4)

**[▶ 打开完整演示 · 1 分 08 秒](https://github.com/heaaaa-yan/dazuoye/raw/refs/heads/main/docs/coffee-bar/just-right-coffee.mp4)**　·　[仓库内的 MP4 文件](docs/coffee-bar/just-right-coffee.mp4)　·　[冲煮规则与操作说明](docs/设计与演示.md)

上方是约 18 秒的静音循环预览。完整版取自 DevEco Studio 的 Huawei_Phone 模拟器，配有中文说明、操作细节放大和音乐。视频按操作节奏剪辑，缩短了加热和暂停等待时间。

## 今日菜单

在「配方集」挑一杯作为起点。喜欢第一口更浓些，可以直接输入浓度。想多留一点奶香，可以先换大杯，再加奶。杯子里深浅两层和剩余空间会跟着变。

| 配方 | 水温 | 浓度 | 萃取用水 | 鲜奶 | 奶沫 | 预计占杯量 |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| 晨光拿铁 | 92 ℃ | 3 档 | 120 mL | 140 mL | 无 | 260 / 350 mL |
| 经典美式 | 94 ℃ | 4 档 | 220 mL | 0 mL | 无 | 220 / 350 mL |
| 云朵卡布 | 90 ℃ | 3 档 | 100 mL | 100 mL | 厚沫 | 230 / 350 mL |
| 意式浓缩 | 93 ℃ | 5 档 | 60 mL | 0 mL | 无 | 60 / 200 mL |

视频里先把 260 mL 的晨光拿铁装进 200 mL 小杯。预览立即标出超出 60 mL。换回 350 mL 中杯再选厚沫，成品预计占 **290 mL**，杯口恰好还能留出 60 mL。

<details>
<summary><b>自己配一杯</b>　查看杯型、奶沫和库存的可调范围</summary>

- **水温与浓度**　水温可设为 80–98 ℃，浓度分 1–5 档。每升一档，整杯用豆量增加 4 g，从 9 g 到 25 g。
- **液体与杯型**　萃取用水 30–300 mL，鲜奶 0–250 mL。小杯、中杯和大杯分别装 200、350、500 mL。选好比例后，可以在调制台直接输入数值。
- **奶沫**　至少需要 30 mL 鲜奶。薄沫打发 4 秒，预留 15 mL。厚沫打发 8 秒，预留 30 mL。两种都用杯里已经注入的牛奶。
- **库存**　点原料卡片上的「调量」，选「补充」或「取出」，再输入数量。清水、咖啡豆、鲜奶的容量分别是 1,200 mL、250 g、800 mL。确认时按实时库存计算可操作的上限。
- **保存**　在「配方集」新建配方，或把经典配方复制为自己的版本。最多保存 12 份自定义配方，可以编辑、收藏、设为默认或删除。

</details>

## 冲煮记录 · 水箱空了，杯里的咖啡还在

| ① 缺水暂停 | ② 补水后继续 | ③ 厚奶沫出杯 |
| :---: | :---: | :---: |
| ![模拟水箱清空，水温92℃，进度停在39%](docs/coffee-bar/halt.jpg) | ![补水后恢复萃取，杯底的咖啡继续增加](docs/coffee-bar/pour.jpg) | ![厚奶沫拿铁制作完成，进度100%](docs/coffee-bar/cup.jpg) |

**00:15　等到 92 ℃。** 刚开始只见温度上升。达到目标后，出液口才出现咖啡流。萃取过程中如果温度又降到目标以下，机器会先回到加热阶段。

**00:24　停在 39%。** 点「模拟缺水」，出液停了，计时和原料消耗同步暂停。此时杯里已经有 24 mL 咖啡。进度包括升温、萃取、注奶和打沫，所以 39% 表示整杯制作进度。

**00:29　手动补入 400 mL。** 打开「手动补水」，按下 `4`、`0`、`0` 并确认。开启「补好水，接着做」后，机器只需继续萃取 96 mL。关掉这项规则，就由使用者点「继续制作」。主动点暂停时也要手动继续。

**00:48　核对出杯后的库存。** 水箱还剩 **304 mL**，正好是 400 − 96。咖啡豆从 150 g 降到 133 g，鲜奶从 500 mL 降到 360 mL。日记记录了 **56 秒**有效制作时间，暂停等待单独扣除。

> 低水位提醒和缺水暂停可以分别体验。把提醒阈值设为 200 mL，水箱还剩 180 mL 时会提示补水，萃取仍可继续。若此时手动清空水箱，就会触发暂停。

## 品尝笔记 · 四颗星，下一杯轻一点

<p align="center">
  <img src="docs/coffee-bar/note.jpg" width="43%" alt="晨光拿铁日记，四星、偏苦，下次轻一点">
  <img src="docs/coffee-bar/draft.jpg" width="43%" alt="晨光拿铁微调草稿，91℃，中杯厚奶沫，预计290毫升">
</p>

视频最后，我给这杯拿铁打了四星，口感选「偏苦」。点击「下次轻一点」，新草稿把 **92 ℃ 调为 91 ℃，浓度从 3 档降为 2 档**。牛奶还是 140 mL，中杯和厚奶沫也保留下来。这样下次品尝时，能更容易对比水温与浓度带来的变化。

选择「偏淡」时，水温和浓度各提高一档，达到上限后停止上调。选择「刚好」可以照着原配方再做一杯。最近 30 条日记会保存在本机，编辑草稿不会改写当时的制作记录。

## 咖啡机怎样决定下一步

制作模型每 0.5 秒推进一次。启动时复制本杯参数，运行中由 `MachineSnapshot` 把温度、库存、出液量和暂停原因一起交给 ArkUI。页面因此能同时更新杯子、仪表和按钮。

```mermaid
flowchart LR
  A[配方与杯量校验] --> B[加热]
  B -->|达到目标温度| C[萃取]
  C -->|温度下降| B
  C -->|需要牛奶| D[注奶]
  D -->|选择奶沫| E[打沫]
  C -->|黑咖啡| F[完成并写入日记]
  D -->|无奶沫| F
  E --> F
  B -->|缺水| G[暂停并保存阶段]
  C -->|缺水| G
  G -->|补水后恢复加热| B
  G -->|补水后恢复萃取| C
```

每次萃取取 `min(4 mL, 目标剩余量, 水箱余量)`。例如目标和水箱都只有 30 mL，前七次共取 28 mL，最后一次只取 2 mL。程序先确认目标是否完成，再判断水箱是否为空，这杯咖啡就能正常出杯。

| 想了解的细节 | 源码入口 |
| --- | --- |
| 页面切换、数字输入、前后台暂停与状态刷新 | [Index.ets](entry/src/main/ets/pages/Index.ets) · [EntryAbility.ets](entry/src/main/ets/entryability/EntryAbility.ets) |
| 机器动画、水箱和杯中分层 | [CoffeeMachineView.ets](entry/src/main/ets/components/CoffeeMachineView.ets) · [BlendPreview.ets](entry/src/main/ets/components/BlendPreview.ets) |
| 达温判断、缺水续做、按比例扣豆和保温倒计时 | [CoffeeMachine.ets](entry/src/main/ets/model/CoffeeMachine.ets) |
| 复制配方、收藏排序、默认项管理 | [RecipeBook.ets](entry/src/main/ets/model/RecipeBook.ets) |
| 本机保存、旧版数据迁移和失败重试 | [CoffeeStorage.ets](entry/src/main/ets/service/CoffeeStorage.ets) |

## 在本机冲第一杯

1. 用 DevEco Studio 5.1 打开仓库根目录，准备 HarmonyOS SDK API 18，等待依赖同步。工程最低兼容 API 17。
2. 选择 `entry` 模块、`default` 产品。打开 `entry/src/main/ets/pages/Index.ets` 启动 Previewer，或在兼容的 HarmonyOS 模拟器上运行应用。真机运行时按设备要求配置调试签名。
3. 在调制台点右上角「调配」，选中杯和厚奶沫。回到调制台点「开始制作」。看到萃取液后点「模拟缺水」，再用「手动补水」输入 400 mL，即可复现视频的关键交互。触发时机不同，暂停百分比和剩余水量也会随之变化。

<details>
<summary><b>构建与测试</b>　制作模型 54 项、配方集 13 项、存储 14 项</summary>

项目已有 API 18 HAP 构建记录，81 项离线测试全部通过。制作模型覆盖低温回退、缺料暂停、奶沫耗时和评价微调。配方集检查容量和默认引用。存储测试使用内存 Preferences Mock，覆盖跨实例读取、连续写入、异常数据和失败重试。

在 Windows PowerShell 中从仓库根目录运行以下命令。

```powershell
& ./scripts/build-local.ps1
$devEcoNode = 'C:/Program Files/Huawei/DevEco Studio/tools/node/node.exe'
& $devEcoNode tests/engine.test.cjs
& $devEcoNode tests/recipe-book.test.cjs
& $devEcoNode tests/storage.test.cjs
```

DevEco Studio 安装在其他位置时，可向构建脚本传入 `-DevEcoRoot`，并按实际安装路径调整 `$devEcoNode` 和 `COFFEE_TYPESCRIPT`。

[制作模型测试](tests/results/engine-results.md) · [配方集测试](tests/results/recipe-book-results.md) · [存储测试](tests/results/storage-results.md) · [早期 Previewer 验证记录](docs/ui-verification.md)

</details>

---

「一杯刚好」是《移动应用开发基础》主题三「智能场景规则编排与交互仿真系统」的课程作品。使用 ArkTS、ArkUI 和 HarmonyOS Preferences 实现，传感器与原料消耗由本地模型模拟。开发过程使用了 AI 辅助。项目按 [MIT 许可证](LICENSE) 开源。

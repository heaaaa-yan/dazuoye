# 一杯刚好 ☕

**HarmonyOS 智能咖啡机模拟器**

在「一杯刚好」，你可以从晨光拿铁、经典美式等配方出发，调出自己的水温、浓度和奶量。杯子会实时显示咖啡、牛奶和奶沫的分层与容量。启动制作后，可以观察水温达标才开始萃取，也可以模拟缺水，试试看补水后怎样继续这一杯。

## 产品截图

截图来自应用在 DevEco Studio Previewer 中的实际运行画面。

| 调制台 | 自定义配方与分层预览 | 咖啡日记与口感反馈 |
| :---: | :---: | :---: |
| ![调制台显示咖啡制作完成、当前温度和进度](docs/screenshots/v2/finished.png) | ![自定义配方显示杯型、奶沫、分层和预计容量](docs/screenshots/v2/tuned-recipe.png) | ![咖啡日记显示四星、偏苦和下次轻一点入口](docs/screenshots/v2/diary-review.png) |

| 配方集 | 小杯容量提醒 | 自动规则设置 |
| :---: | :---: | :---: |
| ![配方集显示收藏置顶、复制和默认配方](docs/screenshots/v2/recipe-book.png) | ![260 毫升配方切到 200 毫升小杯时提示超量](docs/screenshots/v2/cup-overflow.png) | ![规则页显示低水位阈值和保温时长](docs/screenshots/v2/rule-settings.png) |

## 可以做什么

- **调配与保存。** 选择 200、350 或 500 ml 杯型，调整水温、浓度、萃取水量、奶量和奶沫。滑块和手动输入都可用。自定义配方支持编辑、复制、删除、收藏和设为默认。
- **观察整杯制作。** 加热达标后开始萃取，再按配方注奶和打沫。薄沫用时 4 秒，厚沫用时 8 秒，奶沫体积计入杯量。
- **试用自动规则。** 低水位会提醒，缺水会暂停。可切换补水后自动续做，也可以设定 60°C 保温的持续时间。
- **按量增减库存。** 点击清水、咖啡豆或鲜奶的「调量」，选择补充或取出，然后输入毫升数或克数。面板会显示当前可操作的数量。
- **把口感留给下一杯。** 完成后可评星并记录口感和短评。选择「偏苦」或「偏淡」后，可从日记生成一份可编辑的微调配方。

## 跑起来试一杯

1. 使用 DevEco Studio 5.1 和 HarmonyOS SDK API 18 打开仓库根目录，等待工程同步。工程兼容 API 17。
2. 选择 `entry` 模块和 `default` 产品。打开 `entry/src/main/ets/pages/Index.ets`，启动 Previewer。也可在完成签名配置后，运行到兼容设备或模拟器。
3. 在「配方集」复制一款经典拿铁，编辑杯型和奶沫，保存后点击配方卡开始制作。
4. 升温期间点击「模拟缺水」，观察温度和进度暂停。点「手动补水」，输入 400 ml 并确认。桌面预览可使用「点按数字」输入。
5. 完成后去「咖啡日记」评星并选择「偏苦」，点击「下次轻一点」查看微调配方。

[缺水暂停、补水和续做的实际截图序列](docs/screenshots/preview-rule-sequence.gif) · [完整演示步骤](docs/设计与演示.md)

## 实现与验证

界面由 ArkTS 和 ArkUI 实现。制作模型每 0.5 秒读取一次模拟设备状态，计算升温、出液、库存扣减和规则触发。Preferences 保存配方、库存、规则和制作日记。

| 模块 | 职责 |
| --- | --- |
| `pages/Index.ets` | 四个操作页面、配方输入和设备控制 |
| `components/` | 咖啡机动画、杯子和分层预览 |
| `model/CoffeeMachine.ets` | 制作状态机、温度与缺水联锁、保温和口感微调 |
| `model/RecipeBook.ets` | 配方管理、收藏和默认配方 |
| `service/CoffeeStorage.ets` | 本地保存、数据校验和旧版本迁移 |

制作模型、配方集和 Preferences Mock 共 **81 项自动化测试通过**。HAP 已完成本地构建，真机安装及重启恢复待设备验证。

```powershell
& ./scripts/build-local.ps1
$devEcoNode = 'C:/Program Files/Huawei/DevEco Studio/tools/node/node.exe'
& $devEcoNode tests/engine.test.cjs
& $devEcoNode tests/recipe-book.test.cjs
& $devEcoNode tests/storage.test.cjs
```

DevEco 安装在其他位置时，可为构建脚本传入 `-DevEcoRoot`，并调整测试命令的 Node 路径和 `COFFEE_TYPESCRIPT` 环境变量。

[制作模型测试](tests/results/engine-results.md) · [配方集测试](tests/results/recipe-book-results.md) · [存储测试](tests/results/storage-results.md) · [预览实测记录](docs/ui-verification.md)

本项目是「移动应用开发基础」课程主题三的作业，使用模拟设备数据验证智能场景规则，开发过程使用了 AI 辅助。

## 开源许可

项目采用 MIT 许可证，允许在保留版权与许可声明的前提下使用、修改和分发。[查看许可证](LICENSE)

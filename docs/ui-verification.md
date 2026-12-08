# 一杯刚好运行验证记录

本记录区分真实 DevEco Previewer 操作、离线 Mock 测试和仍需设备验证的项目。截图来自实际预览画面，未使用网页仿制界面或生成图替代运行结果。

## 新版配方与评价实测

在 DevEco Previewer 的 Phone (medium) 上，用同一款拿铁从保存配方操作到制作完成，再将评价保存成下一杯的配方。以下图片裁自本次运行。

| 操作 | 实际结果 | 预览截图 |
| --- | --- | --- |
| 复制经典晨光拿铁，收藏副本并设默认 | 副本置顶，卡片出现红心和默认标记。编辑为大杯厚沫后，原拿铁仍显示 260/350ml | [配方集](screenshots/v2/recipe-book.png) |
| 将 260ml 配方切为 200ml 小杯 | 杯子缩小，读数为 260/200ml，提示超出 60ml | [小杯容量提示](screenshots/v2/cup-overflow.png) |
| 换 500ml 大杯，选厚奶沫并保存，点击副本开始制作 | 目标 92℃，加热过程中观察到 87℃、28%。完成时显示 100%，同时出现低水位提醒 | [制作完成](screenshots/v2/finished.png) |
| 为本杯选择四星与「偏苦」，保存 | 最近记录显示四颗星、偏苦和「下次轻一点」入口 | [评价结果](screenshots/v2/diary-review.png) |
| 从这条评价生成配方并保存 | 草稿显示 91℃，保留厚奶沫及 290/500ml；独立保存后配方数由 2 增至 3 | [微调配方与杯中分层](screenshots/v2/tuned-recipe.png) |
| 点击规则页的低水位和保温滑块 | 显示值分别由 200ml、10 分钟变为 250ml、6 分钟，规则说明同步更新 | [规则设置](screenshots/v2/rule-settings.png) |

## 上一版基础制作流程实测

| 操作 | 实际结果 | 证据 |
| --- | --- | --- |
| 打开 Index 预览 | 四个导航内容可显示，咖啡机水箱、显示屏和杯子正常渲染 | screenshots/app-overview.png |
| 点击调配入口并调整水温 | 滑块数值从 92°C 更新到 84°C，目标温度同步变化 | screenshots/parameters.png |
| 点击鲜奶库存 | 库存从 0ml 补充到 800ml | 预览中实际观察，未单独保存补充后的截图 |
| 启动制作 | 温度连续上升，杯中液体与进度随阶段变化 | screenshots/resumed.png |
| 在加热中点击模拟缺水 | 水箱归零，暂停在 74°C / 25%，按钮变为继续制作 | screenshots/shortage.png |
| 暂停后再次观察 | 温度和进度仍为 74°C / 25% | screenshots/shortage-frozen.png |
| 点击补水 400ml | 自动续做，达到 84°C 后萃取并注奶，观察到 95% | screenshots/resumed.png |
| 制作完成 | 进度达到 100%，生成一条制作记录 | screenshots/complete.png、screenshots/diary.png |
| 手动暂停 | 观察到进度 89% 时变为已暂停，按钮变为继续制作 | 在预览中实际操作，未单独保存该暂停帧 |

缺水到完成的 [GIF 截图序列](screenshots/preview-rule-sequence.gif) 由同一次实际操作的四张截图合成，停留时长经过调整，属于截图序列，不是连续录屏。PNG 截图保留实际应用画面。

当前 Previewer 中鼠标滚轮和拖动未稳定触发纵向滚动。已通过调配、查看收藏、测试规则等跳转入口访问下方内容，证明内容能够程序滚动；同时显式启用了纵向滚动及自动滚动条。实际设备上的手势仍需验证。预览中的中文输入与粘贴未获得可靠结果，配方命名需要在设备上复核。

## 自动化与构建

- 制作模型 54/54 通过，覆盖加热联锁、暂停恢复、奶沫、保温到期和评价微调。[结果明细](../tests/results/engine-results.md)
- 配方集 13/13 通过，覆盖名称、容量限制、复制、编辑、删除、收藏和默认引用。[结果明细](../tests/results/recipe-book-results.md)
- 存储服务 14/14 通过，使用 Preferences Mock 检查版本迁移、跨实例恢复、损坏数据、连续写入与失败重试。[结果明细](../tests/results/storage-results.md)
- API 18 完整 ArkTS 编译及 HAP 打包成功；产物为 `entry/build/default/outputs/default/entry-default-unsigned.hap`。
- 原工程未配置签名，构建工具明确跳过签名。没有连接设备或安装 HAP。
- 受限执行环境会阻止 SDK 图像库依赖加载；在沙箱外运行相同本机构建命令成功，没有修改系统设置或 SDK。

## 仍需在最终提交前完成

使用兼容设备或模拟器配置签名并安装，验证触屏滚动、中文配方名称输入、应用切后台暂停、关闭重启后的 Preferences 恢复，并录制正常制作和缺水补水的连续操作视频。当前测试及 Previewer 截图不能替代这些设备证据。

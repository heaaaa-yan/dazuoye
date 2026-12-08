# 咖啡机业务逻辑测试结果

执行时间：2026-11-28T05:05:24.601Z

运行环境：Node v18.20.1，使用 DevEco Studio 随附 TypeScript 对真实 CoffeeMachine.ets 转译后运行。每个 tick 模拟 0.5 秒。

结果：54/54 通过，0 失败。

| 测试场景 | 输入 | 预期 | 实际结果 |
| --- | --- | --- | --- |
| 库存按输入的增减量变动 | 清水、豆、奶库存各100，分别补充25、取出9 | 每项先到125再到116，其他原料不变 | 通过 · {"water":116,"beans":116,"milk":116} |
| 库存调整拒绝越界且可撤回整笔数量 | 奶箱790/800，输入+11、-791、0与非有限数，再+10、-800 | 无效输入不改库存，合法操作可恰好加满或取空 | 通过 · {"finalMilk":0} |
| 制作中按实时库存调整 | 萃取耗水4ml后按原库存数量取出，再按现量取空，手动补7ml | 拒绝过期数量，缺水立即暂停，补水只增加7ml并恢复 | 通过 · {"water":7,"extracted":4,"resumed":true} |
| 部分补豆按下一步实际需要恢复 | 意式测试配方每步需要1.2g，取空豆仓再分两次各补1g | 1g仍暂停，2g可继续 | 通过 · {"resumedWithGrams":2} |
| 正常拿铁完整制作 | 92℃ / 浓度3 / 水120ml / 奶140ml | 依次加热、萃取、注奶、完成，默认用时48秒；原料扣减准确；只保存一次 | 通过 · {"phase":"done","progress":100,"seconds":48,"history":1,"waterUsed":120,"milkUsed":140,"beansUsed":17} |
| 温度未达标禁止萃取 | 初始25℃，目标98℃ | 达标之前萃取量始终0，达标后下一拍开始出液 | 通过 · {"heatingTicks":53,"temperature":98,"firstExtraction":4} |
| 缺水立即暂停且不推进 | 萃取中模拟水位0ml，连续tick20次 | 暂停原因water；进度、用时、已出液和原料全部不变 | 通过 · {"phase":"paused","extracted":4,"progress":32,"unchanged":true} |
| 补水自动续做保留进度 | 萃取4ml后缺水，补水500ml | 恢复extracting，从4ml继续到120ml，完成记录1条 | 通过 · {"resumedFrom":4,"finalExtraction":120,"history":1} |
| 关闭自动续做 | autoResume=false，缺水后补水500ml | 补水后仍暂停，手动继续成功 | 通过 · {"pausedAfterRefill":true,"resumedManually":true} |
| 手动暂停不会被补水恢复 | 制作中手动暂停，再补水500ml | 仍paused/manual，只有点击继续才恢复 | 通过 · {"preservedManualPause":true} |
| 零水启动保护 | 启动前water=0 | 接受订单但暂停于heating，温度不升高，原料不消耗 | 通过 · {"initialPause":true,"finishedAfterRefill":true} |
| 缺豆阻止启动 | 咖啡豆0g | start=false，仍idle，水奶不消耗 | 通过 · {"accepted":false,"phase":"idle"} |
| 缺奶阻止启动及补奶恢复 | 牛奶9ml，配方需10ml；再补奶 | 首次拒绝，补奶后可完整制作 | 通过 · {"rejectedBeforeRefill":true,"completedAfterRefill":true} |
| 水量恰好与非整步萃取边界 | 水箱30ml，配方30ml，单拍4ml | 末拍仅消耗2ml，水箱0，成功完成 | 通过 · {"phase":"done","water":0,"extracted":30} |
| 水量部分不足与补水续做 | 水箱10ml，配方30ml | 萃取10ml自动暂停；补20ml后完成且总萃取30ml | 通过 · {"pausedAt":10,"completedAt":30,"water":0} |
| 配方快照隔离 | 启动后将原Recipe的温度/水/奶/名称改动 | 当前订单仍按原80℃、水30ml、奶10ml制作 | 通过 · {"temperature":80,"water":30,"milk":10,"name":"测试咖啡"} |
| 重复启动不能覆盖订单 | 制作中再次start另一配方 | 第二次false，正在制作的目标不变 | 通过 · {"runningOrderPreserved":true,"pausedOrderPreserved":true} |
| 取消制作不生成完成记录 | 萃取4ml后取消 | 回到idle，已耗原料不返还，完成次数0 | 通过 · {"phase":"idle","history":0,"waterPreserved":756} |
| 非法配方参数拒绝 | 低温79、高温99、浓度0/6、水29/301、奶-1/251、总量>500、NaN | 所有非法参数均拒绝且无耗料 | 通过 · {"rejectedCases":13} |
| 资源容量与非数值边界 | restoreSupplies(9999,-2,Infinity)，补水0/-1/NaN/Infinity/9999 | 资源范围受限，非法补水无效，水箱不超过1200ml | 通过 · {"water":1200,"beans":250,"milk":800} |
| 快照防御性复制 | 外部将snapshot.water改0及phase改done | 内部仍idle及760ml | 通过 · {"isolated":true} |
| 不可关闭强制安全规则 | 传入temperatureGate=false / waterGuard=false | 内部两项仍为true，autoResume与keepWarm可配置 | 通过 · {"temperatureGate":true,"waterGuard":true,"autoResume":false,"keepWarm":true} |
| 传感器低温异常重新加热 | 已进入extracting，Mock温度突降至70℃ | 下一拍回到heating，萃取量仍0 | 通过 · {"protected":true,"recovered":true} |
| 精确豆量边界 | 配方浓度5需25g，豆仓恰好25g | 成功完成，豆仓不出现负值 | 通过 · {"phase":"done","beans":0} |
| 保温规则下限 | 完成后keepWarm=true，空闲tick500次 | 温度降至60℃并维持，完成记录不重复 | 通过 · {"temperature":60,"history":1} |
| 历史恢复过滤与容量 | 恢复35条有效记录及1条空记录 | 保留前30条有效记录，累计杯数恢复30 | 通过 · {"history":30,"totalCups":30,"invalidFiltered":true} |
| 制作中资源恢复不能覆盖实时库存 | 制作时调用restoreSupplies(0,0,0) | 水箱及豆奶库存保持制作前实时值 | 通过 · {"activeResourcesPreserved":true} |
| 注奶阶段缺水演示与原步骤恢复 | 注奶8ml后模拟缺水，暂停20拍，再补水400ml | 立即暂停并完全冻结，补水后继续注奶，不重复萃取 | 通过 · {"pausedMilk":8,"resumedMilk":16,"extracted":120,"waterAfterResume":400,"history":1} |
| 注奶手动暂停叠加缺水不自动恢复 | 注奶阶段手动暂停，再模拟缺水并补水400ml | 保留manual暂停原因，补水不继续；手动继续后回注奶 | 通过 · {"manualPausePreserved":true,"resumedPhase":"milk","finished":true} |
| 水恰好用尽仍可完成注奶 | 水箱30ml，配方水30ml、奶10ml | 萃取完成后继续注奶，不因已完成的用水步骤发生死锁 | 通过 · {"phase":"done","water":0,"milkAdded":10} |
| 开启规则立即重新判断资源条件 | 关闭自动续做，缺水暂停并已补水，再打开自动续做 | 修改规则即恢复原加热步骤；未产生额外进度或耗料 | 通过 · {"phaseAfterRuleEdit":"heating","progressPreserved":true,"resourcesPreserved":true} |
| 编辑规则不能突破手动暂停 | 手动暂停后反复开关autoResume与keepWarm | 状态、进度、温度与库存保持原值 | 通过 · {"phase":"paused","progressPreserved":true,"resourcesPreserved":true} |
| 连续制作低温配方热段正确完成 | 完成98℃咖啡后立即开始80℃配方 | 温度联锁通过时热段进度30%，后续进度单调增长 | 通过 · {"heatProgress":30,"monotonic":true,"finalProgress":100} |
| 最大参数组合在150秒内完成 | 98℃ / 浓度5 / 水300ml / 奶200ml，总杯量500ml | 300个tick内完成，按新速率用时76.5秒，所有资源扣减准确 | 通过 · {"phase":"done","seconds":76.5,"ticks":153,"limitTicks":300,"waterUsed":300,"milkUsed":200,"beansUsed":25} |
| 杯型与奶沫体积边界 | 杯型200/350/500，奶沫无/薄/厚，水奶+奶沫容量边界 | 奶沫膨胀0/15/30ml，精确容量有效，超1ml拒绝 | 通过 · {"foamVolumes":[0,15,30],"exact200":true,"exact500":true,"overflowRejected":true} |
| 杯型奶沫与整数浓度异常校验 | 杯型0/250/NaN、奶沫-1/3/0.5/NaN、浓度2.5、奶沫牛奶29ml | 所有异常拒绝，奶30ml可打奶沫 | 通过 · {"rejected":9,"minimumMilkAccepted":30} |
| 预设杯型与旧构造兼容 | 原7参数Recipe构造及4种预设 | 默认350ml无奶沫非收藏，卡布厚奶沫，意式200ml，所有预设有效 | 通过 · {"legacyDefaults":true,"cappuccinoFoam":2,"espressoCup":200,"validPresets":4} |
| 薄奶沫真实阶段与单次耗奶 | 默认拿铁改薄奶沫 | milk之后frothing恰好4秒，原奶耗量140ml，合计52秒，仅一条完成记录 | 通过 · {"phase":"done","totalSeconds":52,"frothingSeconds":4,"milkUsed":140,"history":1} |
| 厚奶沫阶段缺水冻结与原进度恢复 | 厚奶沫拿铁发泡2秒后缺水，暂停20拍，补400ml | 泡沫进度25%完全冻结，补水从25%继续，合计56秒且不额外耗奶 | 通过 · {"pausedFoam":25,"frothingSeconds":8,"totalSeconds":56,"milkUsed":140,"waterAfterRefill":400} |
| 奶沫手动暂停与取消清理 | 厚奶沫阶段手动暂停，补水，恢复后取消 | 补水不突破manual暂停，取消清空泡沫/计时/进度，不保存完成记录 | 通过 · {"pausedSafely":true,"cancelled":true,"history":0} |
| 新增配方参数快照隔离 | 启动厚奶沫350ml配方后修改外部foam/cupSize | 当前订单及历史仍为foam2/350ml | 通过 · {"foam":2,"cupSize":350,"seconds":56} |
| 最大含奶沫杯量在原测试时限内完成 | 98℃/浓度5/水300ml/奶170ml/厚沫30ml，杯型500ml | 总体积500ml，300tick内完成，用时83秒，发泡不额外扣奶 | 通过 · {"totalVolume":500,"seconds":83,"ticks":166,"milkUsed":170,"foamExpanded":30} |
| 低水位跨阈值只提醒一次且不暂停 | 水箱204ml，阈值200ml，萃取后跨到200ml | 触发一次低水事件，持续低水不重复，继续萃取 | 通过 · {"threshold":200,"warningCount":1,"phase":"extracting","extractionContinued":16} |
| 低水位回升后重新跨阈值可提醒 | 低水提醒后补至阈值之上，再模拟缺水 | 状态复位，第二次低水事件正常发出 | 通过 · {"warningCount":2,"rearmedAboveThreshold":true} |
| 低水提醒开关与阈值变化 | 低水时关闭规则再启用；重复相同配置；阈值降到0 | 启用即时一次提醒，相同配置不重复，阈值0仅空箱提醒 | 通过 · {"enabledImmediate":true,"repeatedConfigDeduplicated":true,"zeroThresholdWorks":true} |
| 保温倒计时到期关闭且仅记录一次 | 保温1分钟，制作完成后tick120次 | 倒计时60到0，到期后水温可低于60℃，不重复结束事件 | 通过 · {"initialSeconds":60,"finalSeconds":0,"temperature":57.3,"expiryEvents":1} |
| 保温手动暂停不消耗计时 | 保温1分钟，已倒数10秒后手动暂停20拍 | 剩余50秒与温度冻结，继续后正常倒数 | 通过 · {"pausedSeconds":50,"resumedSeconds":49.5,"history":1} |
| 保温规则关闭与编辑互不误重置 | 完成后启动1分钟保温，修改autoResume，再关保温，再开2分钟 | 无关编辑保持剩余，关闭清零，重新开启按新时长120秒 | 通过 · {"unrelatedEditPreserved":59.5,"disabled":0,"reenabled":120} |
| 保温时长编辑从下一杯生效 | 本次1分钟保温已剩59.5秒，将配置改为2分钟 | 当前倒计时保持59.5秒，再做一杯完成后才使用120秒 | 通过 · {"editedConfigurationMinutes":2,"currentTimerPreserved":59.5,"nextCupTimerSeconds":120,"history":2} |
| 新增规则数值范围防御 | 阈值-1/900/NaN，保温分钟0/99/2.6/NaN | 阈值限制0..500，分钟限制1..30整数，安全联锁仍不可关闭 | 通过 · {"thresholds":[0,500,0],"minutes":[1,30,3,1],"mandatoryInterlocks":true} |
| 记录评价保存与订单参数不可变 | 完成咖啡后评分5/刚好/含两端空格短评 | 评分口感短评被保存且trim，制作参数不变化，可重复更新评价 | 通过 · {"updatedRating":3,"updatedTaste":"偏苦","trimmed":true,"orderUnchanged":true} |
| 评价异常原子拒绝 | 不存在id、评分0/6/1.5/NaN、无效口感、81字短评 | 返回false，已有评价及订单不改变；80字允许 | 通过 · {"invalidRejected":7,"previousReviewPreserved":true,"maxNoteLength":80} |
| 口感微调推荐方向与历史隔离 | 偏苦/偏淡/刚好记录，温度92浓度3水120奶140厚沫杯350 | 偏苦91℃/2，偏淡93℃/4，刚好不变；保留比例与杯型奶沫；原记录不变 | 通过 · {"bitter":[91,2],"weak":[93,4],"justRight":[92,3],"historicalOrderUnchanged":true} |
| 口感微调上下限 | 80℃浓度1偏苦，以及98℃浓度5偏淡 | 推荐不突破80..98℃及浓度1..5，仍有效 | 通过 · {"lower":[80,1],"upper":[98,5],"maxDraftNameLength":20} |

# balance reg-integ-sm-7 1210_1406

args: `--preset starts --bot expert --seeds 4 --seed0 29 --jobs 4 --nocache --tag reg-integ-sm-7 --out build/cloud/cca/reg-integ-sm-7 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 17 | 17 | 16 | 146s / 111s / 345s / 55–386s | 111s / 345s | 2.8 / 3.0 | 0% |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | vine | 14 | 9 | 68s | 0.40 | 4 | - | - |
| expert | blade | 10 | 10 | 107s | 0.23 | 10 | - | - |
| expert | shaman2 | 9 | 8 | 61s | 0.19 | 10 | - | - |
| expert | wanderer | 7 | 5 | 48s | 0.20 | 7 | - | - |
| expert | vine2 | 6 | 5 | 69s | 0.16 | 14 | - | - |
| expert | shaman | 4 | 4 | 52s | 0.49 | 6 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 7 | 0.0 / 0.0 / 0.0 / 0 | 7 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 57% | 39% | 3% (1) | 0% |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 78 / 64 | 100% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_rockback | 第 0 轮 · 预告 | 否 | 否 | 3 | 6:12 |
| expert | 0 | contact_breaker | 第 0 轮 · 稳定 | 否 | 是 | 2 | 5:19 |
| expert | 0 | boss_vine2 | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:04 |
| expert | 0 | contact_uterer | 第 0 轮 · 稳定 | 否 | 是 | 1 | 3:49 |
| expert | 0 | boss_wanderer | 第 0 轮 · 收缩 | 否 | 是 | 1 | 7:40 |
| expert | 0 | cold | 第 0 轮 · 稳定 | 是 | 是 | 1 | 7:21 |
| expert | 0 | contact_rockback | 第 0 轮 · 收缩 | 否 | 是 | 1 | 7:04 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 否 | 1 | 7:56 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 79 / 111 | 126 / 320 | 3 / 10 | 350 / 461 | 38 / 48 |
| expert | 0 | 17 | 8:00–10:00 | 75 / 103 | 24 / 108 | 2 / 5 | 377 / 438 | 32 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 12 | 27 | 0.0 | 1.5 / 2.8% | 1.2 / 2.0% | 1.6 / 3.3% | 0.1 |
| expert | 0 | 胜 | 16 | 32 | 0.0 | 0.4 / 0.3% | 1.3 / 2.5% | 1.9 / 4.2% | 0.0 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 13 / 61 | 0 | husk/uterer/uterer2 ×20；drone/husk/mhshep ×8 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 4 / 31 | 0 | drone/husk/mhshep ×20；husk/uterer/uterer2 ×8 |
| expert | 3 | 23 | 5:03 | 24 | 9s / 9s（23/23） | 9 / 58 | 0 | breaker/caster/drone/husk/icebug ×6；drone/husk/rockback/snmage/uterer ×6；drone/husk/uterer/uterer2 ×5 |
| expert | 4 | 21 | 5:55 | 38 | 16s / 14s（20/21） | 5 / 43 | 1 | drone/husk/rockback/snmage/uterer ×7；breaker/drone/husk/icebug/snsbr ×7；breaker/caster/drone/husk/icebug ×4 |
| expert | 5 | 20 | 7:05 | 39 | 14s / 13s（19/20） | 38 / 185 | 2 | breaker/drone/husk/icebug/snsbr ×7；breaker/drone/husk/icebug/rockback/snmage/uterer ×4；caster/drone/hound/husk/icebug/uterer ×4 |
| expert | 6 | 16 | 8:23 | 25 | 11s / 9s（15/16） | 16 / 57 | 1 | caster/drone/hound/husk/icebug/uterer ×5；breaker/drone/husk/icebug/rockback/snmage/uterer ×5；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×4 |
| expert | 7 | 9 | 9:07 | 22 | 10s / 9s（9/9） | 33 / 107 | 0 | breaker/caster/drone/hound/husk/icebug/rockback/uterer ×5；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×4 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 0% | 6:30 / 5:26 | 0.0 / - | 8 / 15 / 0 / 18 | 65% | 66% | 50 | 1014 | 余震 27% 饱和复仇 10% 散射 7% 终结技·wisadel·炮击 6% | 自身回复 25% 流明 21% 凯尔希 16% (233 / 0.0) | contact_rockback |
| [expert] eyjafjalla | 4 | 0% | 5:27 / 3:49 | 0.0 / - | 8 / 16 / 0 / 16 | 51% | 41% | 50 | 832 | 熔岩弹 20% Mon3tr 12% 散射 7% 火星 5% | 自身回复 35% 补给 18% 塞雷娅 12% (259 / 0.0) | contact_breaker |
| [expert] skadi | 4 | 75% | 11:57 / 7:21 | 0.0 / - | 8 / 16 / 22 / 24 | 35% | 91% | 50 | 1804 | 大剑 30% Mon3tr 9% 剑气 5% 余震 4% | 自身回复 37% 补给 22% 凯尔希 14% (569 / 0.0) | contact_hound |
| [expert] mizuki | 4 | 100% | 12:00 / 11:26 | 0.0 / - | 8 / 15 / 22 / 27 | 0% | 100% | 50 | 1994 | 真实 11% 触手 11% 伞击 10% 余震 9% | 水月 52% 自身回复 21% 补给 7% (927 / 0.0) | contact_hound |
| [expert] saria | 4 | 75% | 14:33 / 11:48 | 0.0 / - | 8 / 14 / 20 / 25 | 0% | 100% | 50 | 1868 | 拳击 10% 熔岩弹 10% 剑气 7% 终结技·saria·拳风 6% | 塞雷娅 44% 自身回复 19% 针剂回流 10% (773 / 0.0) | contact_hound |
| [expert] kaltsit | 4 | 50% | 9:54 / 7:04 | 0.0 / - | 8 / 16 / 23 / 24 | 98% | 91% | 50 | 1714 | Mon3tr 33% 余震 10% Mon3tr · 真伤 8% 终结技·kaltsit·熔毁 4% | 凯尔希 30% 自身回复 24% 补给 18% (463 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 100% | 11:08 / 10:55 | 0.0 / - | 8 / 16 / 22 / 27 | 0% | 100% | 50 | 2052 | 锚击 12% 撼地 10% 大剑 9% 狐火 8% | 补给 29% 自身回复 25% 拾取 12% (447 / 0.0) | shock_breaker |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 0% | 6:30 / 5:26 | 100% | 100% | 0:58 | 0:51 / 3:20 | 0.8 / 87s | 2.1 | 54 | 6 | 0 | 4 | 53% / 18860 | contact_rockback |
| [expert] eyjafjalla | 4 | 0% | 5:27 / 3:49 | 100% | 50% | 0:58 | 0:53 / 2:59 | 0.5 / 101s | 2.7 | 68 | 5 | 0 | 6 | 35% / 10073 | contact_breaker |
| [expert] skadi | 4 | 75% | 11:57 / 7:21 | 100% | 100% | 0:57 | 0:50 / 2:49 | 1.5 / 66s | 3.5 | 53 | 6 | 0 | 6 | 46% / 31926 | cold |
| [expert] mizuki | 4 | 100% | 12:00 / 11:26 | 100% | 100% | 1:01 | 0:48 / 3:22 | 2.0 / 80s | 3.4 | 72 | 0 | 0 | 6 | 24% / 21347 | - |
| [expert] saria | 4 | 75% | 14:33 / 11:48 | 100% | 100% | 1:04 | 0:48 / 3:38 | 1.8 / 103s | 3.6 | 50 | 1 | 0 | 10 | 12% / 7754 | bullet |
| [expert] kaltsit | 4 | 50% | 9:54 / 7:04 | 100% | 100% | 1:03 | 0:49 / 3:45 | 1.8 / 51s | 2.7 | 57 | 0 | 0 | 6 | 45% / 31354 | contact_rockback |
| [expert] suzuran | 4 | 100% | 11:08 / 10:55 | 100% | 100% | 0:56 | 0:55 / 3:22 | 2.0 / 51s | 1.4 | 36 | 2 | 0 | 5 | 11% / 10810 | - |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 4.0 | 3.6% | class 3/2 economy 6/4 general 11/3 heal 2/1 melee 3/1 multi 10/3 shield 1/1 survival 2/1 | 0 |
| expert | kaltsit | 4 | 7.2 | 5.5% | class 14/9 control 2/1 economy 10/3 general 22/8 heal 15/3 melee 5/1 multi 4/0 shield 2/1 summon 3/2 survival 5/1 weak 3/0 | 0 |
| expert | mizuki | 4 | 9.8 | 12.3% | class 10/3 control 1/1 economy 7/4 general 27/10 heal 4/1 melee 8/4 multi 7/3 shield 4/2 summon 19/8 survival 8/2 weak 1/1 | 0 |
| expert | saria | 4 | 6.0 | 7.5% | class 3/1 economy 7/1 general 17/9 heal 17/5 melee 6/0 multi 4/2 shield 2/0 summon 4/2 survival 9/4 | 0 |
| expert | skadi | 4 | 9.5 | 2.0% | class 13/5 control 1/0 economy 6/3 general 22/8 heal 2/1 melee 27/11 multi 2/1 shield 6/1 summon 5/4 survival 9/1 weak 6/3 | 0 |
| expert | suzuran | 4 | 9.2 | 5.1% | class 18/6 control 17/7 economy 14/1 general 30/10 heal 2/0 melee 5/1 multi 7/3 shield 3/3 summon 5/3 survival 2/1 weak 4/2 | 0 |
| expert | wisadel | 4 | 4.8 | 7.1% | class 5/3 control 3/1 economy 4/2 general 6/1 heal 5/1 melee 4/1 multi 14/6 shield 2/2 survival 4/1 weak 2/1 | 0 |
| 合计 | | | | | class 66/29 control 24/10 economy 54/18 general 135/49 heal 47/12 melee 58/19 multi 48/18 shield 20/10 summon 36/19 survival 39/11 weak 16/7 | |

拿取最多（出现 / 拿取）：苍白花冠 16/7，扣挠之手 10/7，损坏的左轮弹巢 8/6，锈蚀刀片 16/6，《旧高卢地名源流考》 13/6，洁白的舞鞋 16/5，地形图 9/5，高闪相机 4/5，古怪的长笛 8/4，食腐者手杖 16/4，突击协议-利刃 4/4，残破合影 9/4

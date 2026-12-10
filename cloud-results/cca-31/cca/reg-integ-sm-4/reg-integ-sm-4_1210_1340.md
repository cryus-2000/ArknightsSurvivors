# balance reg-integ-sm-4 1210_1340

args: `--preset starts --bot expert --seeds 4 --seed0 17 --jobs 4 --nocache --tag reg-integ-sm-4 --out build/cloud/cca/reg-integ-sm-4 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 22 | 22 | 22 | 129s / 93s / 250s / 53–363s | 94s / 250s | 2.6 / 3.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | blade | 14 | 14 | 78s | 0.31 | 8 | - | - |
| expert | vine2 | 11 | 11 | 64s | 0.18 | 8 | - | - |
| expert | shaman | 8 | 8 | 67s | 0.41 | 8 | - | - |
| expert | wanderer | 8 | 8 | 52s | 0.15 | 8 | - | - |
| expert | shaman2 | 6 | 6 | 60s | 0.21 | 9 | - | - |
| expert | vine | 6 | 4 | 136s | 0.21 | 4 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 7 | 0.0 / 0.0 / 0.0 / 0 | 7 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 78% | 21% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 83 / 80 | 96% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | relic | 第 0 轮 · 预告 | 否 | 否 | 1 | 7:36 |
| expert | 0 | atk_icebug | 第 0 轮 · 稳定 | 否 | 是 | 1 | 5:04 |
| expert | 0 | contact_rockback | 第 0 轮 · 稳定 | 否 | 否 | 1 | 5:54 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 否 | 1 | 8:13 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 否 | 1 | 7:59 |
| expert | 0 | contact_breaker | 第 0 轮 · 稳定 | 否 | 是 | 1 | 3:41 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 82 / 110 | 134 / 176 | 3 / 10 | 376 / 449 | 40 / 48 |
| expert | 0 | 23 | 8:00–10:00 | 77 / 96 | 28 / 68 | 2 / 8 | 365 / 433 | 35 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 6 | 24 | 0.0 | 1.7 / 3.3% | 0.8 / 1.5% | 1.0 / 2.7% | 0.2 |
| expert | 0 | 胜 | 22 | 26 | 0.0 | 0.5 / 0.6% | 1.0 / 3.2% | 1.1 / 1.7% | 0.1 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 21 / 91 | 0 | drone/husk/mhshep ×15；husk/uterer/uterer2 ×13 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 8s（28/28） | 13 / 108 | 0 | husk/uterer/uterer2 ×15；drone/husk/mhshep ×13 |
| expert | 3 | 26 | 5:16 | 24 | 10s / 10s（26/26） | 5 / 39 | 0 | breaker/caster/drone/husk/icebug ×11；breaker/drone/husk/icebug/snsbr ×5；drone/husk/rockback/snmage/uterer ×4 |
| expert | 4 | 25 | 6:01 | 38 | 13s / 13s（25/25） | 10 / 72 | 1 | breaker/drone/husk/icebug/snsbr ×8；breaker/caster/drone/husk/icebug ×7；drone/husk/rockback/snmage/uterer ×5 |
| expert | 5 | 24 | 7:04 | 39 | 16s / 14s（24/24） | 12 / 134 | 0 | drone/husk/rockback/snmage/uterer ×7；breaker/drone/husk/icebug/rockback/snmage/uterer ×6；caster/drone/hound/husk/icebug/uterer ×6 |
| expert | 6 | 22 | 8:23 | 26 | 10s / 9s（21/22） | 30 / 211 | 2 | breaker/drone/husk/icebug/rockback/snmage/uterer ×11；caster/drone/hound/husk/icebug/uterer ×5；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×4 |
| expert | 7 | 13 | 9:15 | 22 | 10s / 10s（12/13） | 27 / 102 | 0 | breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×8；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×5 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 12:23 / 7:36 | 0.0 / - | 8 / 15 / 21 / 25 | 0% | 100% | 50 | 1824 | 余震 25% 饱和复仇 7% 散射 6% 殉爆 5% | 补给 26% 拾取 26% 自身回复 20% (360 / 0.0) | contact_hound |
| [expert] eyjafjalla | 4 | 50% | 9:18 / 5:04 | 0.0 / - | 8 / 16 / 21 / 22 | 65% | 58% | 50 | 1378 | 熔岩弹 16% 真实 8% 散射 8% 火山 4% | 自身回复 52% 补给 18% 拾取 9% (412 / 0.0) | contact_husk |
| [expert] skadi | 4 | 100% | 12:48 / 10:55 | 0.0 / - | 8 / 15 / 21 / 26 | 0% | 100% | 50 | 1919 | 大剑 36% Mon3tr 5% 迅捷打击·γ型 5% 剑气 4% | 自身回复 25% 补给 22% 塞雷娅 10% (861 / 0.0) | contact_hound |
| [expert] mizuki | 4 | 100% | 11:09 / 11:01 | 0.0 / - | 8 / 15 / 21 / 26 | 0% | 100% | 50 | 1976 | 伞击 17% 触手 17% Mon3tr 6% 余震 5% | 水月 47% 自身回复 29% 补给 7% (405 / 0.0) | boss_blade |
| [expert] saria | 4 | 100% | 11:28 / 10:53 | 0.0 / - | 8 / 16 / 22 / 27 | 0% | 100% | 50 | 1982 | 真实 10% 剑气 8% Mon3tr 8% 拳击 7% | 塞雷娅 32% 自身回复 32% 补给 7% (920 / 0.0) | contact_hound |
| [expert] kaltsit | 4 | 75% | 10:33 / 8:13 | 0.0 / - | 8 / 16 / 22 / 26 | 0% | 100% | 50 | 1857 | Mon3tr 19% Mon3tr · 真伤 14% 锯刃 7% 食腐 5% | 凯尔希 30% 自身回复 21% 结构加固 18% (868 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 50% | 8:45 / 3:41 | 0.0 / - | 8 / 16 / 21 / 22 | 35% | 75% | 50 | 1516 | 藏品 15% 狐火 13% 余震 9% 锚击 9% | 补给 21% 自身回复 21% 拾取 16% (453 / 0.0) | contact_hound |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 12:23 / 7:36 | 100% | 100% | 0:58 | 0:49 / 3:27 | 2.0 / 72s | 1.7 | 38 | 7 | 0 | 7 | 48% / 33826 | relic |
| [expert] eyjafjalla | 4 | 50% | 9:18 / 5:04 | 100% | 100% | 1:02 | 0:49 / 2:55 | 1.2 / 86s | 3.9 | 57 | 12 | 0 | 6 | 31% / 16297 | contact_rockback |
| [expert] skadi | 4 | 100% | 12:48 / 10:55 | 100% | 100% | 0:56 | 0:50 / 3:31 | 2.0 / 102s | 2.5 | 64 | 2 | 0 | 4 | 54% / 44324 | - |
| [expert] mizuki | 4 | 100% | 11:09 / 11:01 | 100% | 100% | 1:02 | 0:47 / 4:36 | 2.0 / 77s | 1.2 | 25 | 0 | 0 | 5 | 38% / 35142 | - |
| [expert] saria | 4 | 100% | 11:28 / 10:53 | 100% | 100% | 1:00 | 0:48 / 3:29 | 2.0 / 79s | 1.9 | 58 | 1 | 0 | 7 | 9% / 8483 | - |
| [expert] kaltsit | 4 | 75% | 10:33 / 8:13 | 100% | 100% | 1:02 | 0:51 / 2:50 | 2.0 / 64s | 3.4 | 86 | 6 | 0 | 5 | 37% / 31964 | contact_hound |
| [expert] suzuran | 4 | 50% | 8:45 / 3:41 | 100% | 75% | 1:03 | 0:48 / 3:01 | 1.5 / 54s | 2.1 | 61 | 2 | 0 | 4 | 17% / 8109 | contact_breaker |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 7.5 | 9.3% | class 17/6 control 3/2 economy 3/0 general 19/6 heal 3/0 melee 5/2 multi 18/9 shield 3/2 summon 1/1 survival 8/1 weak 1/1 | 0 |
| expert | kaltsit | 4 | 11.5 | 8.6% | class 15/6 control 4/4 economy 14/5 general 40/13 heal 24/8 melee 5/4 multi 4/3 shield 2/2 summon 2/0 survival 7/0 weak 5/1 | 0 |
| expert | mizuki | 4 | 11.5 | 6.3% | class 17/4 control 2/1 economy 8/3 general 34/16 heal 2/0 melee 11/3 multi 7/2 shield 3/1 summon 26/13 survival 8/2 weak 4/1 | 0 |
| expert | saria | 4 | 10.2 | 12.0% | class 12/5 control 1/1 economy 8/2 general 20/10 heal 21/9 melee 16/5 multi 5/3 shield 7/1 summon 2/0 survival 10/5 weak 3/0 | 0 |
| expert | skadi | 4 | 7.5 | 2.1% | class 11/1 control 4/0 economy 5/0 general 20/6 melee 29/10 multi 5/1 shield 5/3 summon 2/2 survival 13/7 weak 3/0 | 0 |
| expert | suzuran | 4 | 7.2 | 15.4% | class 11/5 control 10/7 economy 7/2 general 26/6 heal 1/0 melee 5/1 multi 2/1 shield 3/2 summon 1/0 survival 9/3 weak 4/2 | 0 |
| expert | wisadel | 4 | 7.8 | 5.5% | class 15/3 control 1/0 economy 7/4 general 22/7 heal 2/0 melee 8/4 multi 17/6 shield 2/2 summon 2/0 survival 12/2 weak 8/3 | 0 |
| 合计 | | | | | class 98/30 control 25/15 economy 52/16 general 181/64 heal 53/17 melee 79/29 multi 58/25 shield 25/13 summon 36/16 survival 67/20 weak 28/8 | |

拿取最多（出现 / 拿取）：银餐叉 21/11，赶车夫的长鞭 17/10，演出用香水 17/9，漆黑的舞鞋 16/8，《旧高卢地名源流考》 12/7，显圣吊坠 24/6，御2 13/6，悬丝傀儡 6/6，堡垒协议-方阵 10/6，洁白的舞鞋 9/5，散轶诗简 21/5，“绽放” 9/5

# balance reg-integ-sm-2 1210_1324

args: `--preset starts --bot expert --seeds 4 --seed0 9 --jobs 4 --nocache --tag reg-integ-sm-2 --out build/cloud/cca/reg-integ-sm-2 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 20 | 20 | 17 | 111s / 85s / 251s / 60–338s | 85s / 251s | 2.5 / 2.7 | 66% |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | shaman2 | 14 | 12 | 56s | 0.21 | 10 | - | - |
| expert | blade | 11 | 11 | 76s | 0.31 | 9 | - | - |
| expert | wanderer | 10 | 8 | 70s | 0.12 | 8 | - | - |
| expert | vine | 9 | 8 | 65s | 0.47 | 4 | - | - |
| expert | shaman | 8 | 8 | 88s | 0.32 | 10 | - | - |
| expert | vine2 | 4 | 2 | 54s | 0.19 | 14 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 7 | 0.0 / 0.0 / 0.0 / 0 | 7 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 60% | 35% | 3% (1) | 3% |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 64 / 52 | 98% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 是 | 2 | 10:03 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 否 | 1 | 8:53 |
| expert | 0 | contact_hound | 第 0 轮 · 预告 | 否 | 否 | 1 | 9:06 |
| expert | 0 | contact_rockback | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:52 |
| expert | 0 | boss_wanderer | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:22 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 否 | 1 | 7:56 |
| expert | 0 | shock_breaker | 第 0 轮 · 收缩 | 否 | 是 | 1 | 7:04 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 是 | 1 | 7:12 |
| expert | 0 | contact_hound | 第 0 轮 · 预告 | 否 | 是 | 1 | 7:08 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 85 / 112 | 132 / 271 | 2 / 9 | 366 / 456 | 38 / 48 |
| expert | 0 | 22 | 8:00–10:00 | 72 / 94 | 30 / 84 | 1 / 9 | 359 / 456 | 31 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 11 | 35 | 0.0 | 1.2 / 1.3% | 1.2 / 2.2% | 1.5 / 1.9% | 0.0 |
| expert | 0 | 胜 | 17 | 24 | 0.0 | 0.1 / 0.2% | 1.1 / 2.6% | 0.6 / 1.6% | 0.0 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 9 / 51 | 0 | husk/uterer/uterer2 ×16；drone/husk/mhshep ×12 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 5 / 56 | 0 | drone/husk/mhshep ×16；husk/uterer/uterer2 ×12 |
| expert | 3 | 26 | 5:26 | 24 | 10s / 10s（26/26） | 14 / 66 | 0 | breaker/drone/husk/icebug/snsbr ×9；caster/husk/snsbr ×4；breaker/caster/drone/husk/icebug ×4 |
| expert | 4 | 25 | 6:07 | 37 | 16s / 15s（24/25） | 14 / 169 | 1 | breaker/caster/drone/husk/icebug ×9；drone/husk/rockback/snmage/uterer ×9；breaker/drone/husk/icebug/snsbr ×3 |
| expert | 5 | 22 | 6:51 | 39 | 13s / 13s（21/22） | 34 / 163 | 1 | drone/husk/rockback/snmage/uterer ×7；breaker/drone/husk/icebug/rockback/snmage/uterer ×5；caster/drone/hound/husk/icebug/uterer ×5 |
| expert | 6 | 19 | 8:16 | 26 | 9s / 8s（17/19） | 30 / 137 | 2 | breaker/drone/husk/icebug/rockback/snmage/uterer ×10；caster/drone/hound/husk/icebug/uterer ×5；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×4 |
| expert | 7 | 11 | 9:09 | 22 | 9s / 8s（11/11） | 28 / 66 | 0 | breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×7；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×4 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 10:42 / 10:00 | 0.0 / - | 8 / 16 / 22 / 27 | 64% | 100% | 50 | 2043 | 余震 26% 真实 9% 饱和复仇 8% 散射 6% | 自身回复 37% 补给 23% 浊心斯卡蒂 10% (744 / 0.0) | contact_hound |
| [expert] eyjafjalla | 4 | 25% | 9:17 / 7:52 | 0.0 / - | 8 / 16 / 21 / 24 | 14% | 100% | 50 | 1681 | 余震 13% 熔岩弹 10% Mon3tr 7% 真实 7% | 自身回复 29% 凯尔希 16% 塞雷娅 14% (756 / 0.0) | contact_hound |
| [expert] skadi | 4 | 75% | 12:13 / 7:22 | 0.0 / - | 8 / 15 / 21 / 24 | 11% | 91% | 50 | 1732 | 大剑 31% 余震 8% Mon3tr 5% 剑气 5% | 补给 34% 自身回复 33% 塞雷娅 9% (411 / 0.0) | shock_breaker |
| [expert] mizuki | 4 | 50% | 11:51 / 7:56 | 0.0 / - | 8 / 15 / 20 / 24 | 1% | 100% | 50 | 1726 | 伞击 16% 触手 14% 余震 10% 终结技·mizuki·横扫 7% | 水月 53% 自身回复 16% 补给 9% (526 / 0.0) | contact_hound |
| [expert] saria | 4 | 100% | 11:05 / 11:00 | 0.0 / - | 8 / 16 / 22 / 26 | 0% | 100% | 50 | 1939 | 食腐 12% 锚击 8% 大剑 7% 剑气 6% | 塞雷娅 39% 自身回复 27% 拾取 10% (659 / 0.0) | shock_breaker |
| [expert] kaltsit | 4 | 100% | 11:47 / 11:23 | 0.0 / - | 8 / 16 / 22 / 27 | 0% | 92% | 50 | 2053 | Mon3tr 25% 食腐 10% Mon3tr · 真伤 9% 锚击 4% | 凯尔希 29% 自身回复 21% 结构加固 14% (459 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 25% | 8:17 / 7:04 | 0.0 / - | 8 / 15 / 20 / 21 | 65% | 83% | 50 | 1321 | 狐火 8% Mon3tr 6% 余震 6% 藏品 5% | 自身回复 21% 补给 18% 铃兰 17% (429 / 0.0) | contact_husk |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 10:42 / 10:00 | 100% | 100% | 0:58 | 0:52 / 3:25 | 2.0 / 50s | 2.0 | 74 | 10 | 0 | 4 | 50% / 50077 | contact_hound |
| [expert] eyjafjalla | 4 | 25% | 9:17 / 7:52 | 100% | 100% | 1:05 | 0:49 / 3:48 | 1.8 / 77s | 4.4 | 96 | 16 | 0 | 6 | 23% / 17506 | contact_hound |
| [expert] skadi | 4 | 75% | 12:13 / 7:22 | 100% | 100% | 1:03 | 0:46 / 3:52 | 1.5 / 99s | 2.4 | 40 | 0 | 0 | 4 | 47% / 33433 | boss_wanderer |
| [expert] mizuki | 4 | 50% | 11:51 / 7:56 | 100% | 100% | 1:06 | 0:46 / 3:25 | 1.8 / 119s | 2.9 | 50 | 0 | 0 | 6 | 34% / 21321 | bullet |
| [expert] saria | 4 | 100% | 11:05 / 11:00 | 100% | 100% | 1:03 | 0:48 / 3:23 | 2.0 / 84s | 1.9 | 48 | 1 | 0 | 7 | 5% / 5592 | - |
| [expert] kaltsit | 4 | 100% | 11:47 / 11:23 | 100% | 100% | 1:06 | 0:49 / 2:22 | 2.0 / 51s | 2.4 | 38 | 0 | 0 | 6 | 38% / 34687 | - |
| [expert] suzuran | 4 | 25% | 8:17 / 7:04 | 100% | 100% | 1:02 | 0:48 / 2:03 | 1.2 / 141s | 2.5 | 68 | 8 | 0 | 6 | 12% / 6242 | contact_hound |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 7.5 | 7.7% | class 6/6 control 2/1 economy 5/0 general 23/6 heal 6/0 melee 4/3 multi 24/8 shield 3/2 summon 2/1 survival 7/3 weak 1/0 | 0 |
| expert | kaltsit | 4 | 10.0 | 12.7% | class 19/8 control 4/1 economy 7/1 general 31/12 heal 19/10 melee 10/1 multi 7/3 shield 2/1 survival 5/2 weak 1/1 | 0 |
| expert | mizuki | 4 | 5.5 | 4.0% | class 10/1 control 2/1 economy 9/1 general 21/6 heal 2/0 melee 4/2 multi 2/1 shield 2/1 summon 9/6 survival 7/2 weak 2/1 | 0 |
| expert | saria | 4 | 8.2 | 14.8% | class 8/2 control 2/2 economy 10/4 general 26/10 heal 24/10 melee 8/0 multi 2/0 shield 3/0 summon 5/4 survival 1/0 weak 1/1 | 0 |
| expert | skadi | 4 | 6.5 | 2.2% | class 9/5 control 2/1 economy 8/4 general 19/7 heal 2/0 melee 23/5 multi 3/1 shield 6/1 summon 1/1 survival 7/1 weak 3/0 | 0 |
| expert | suzuran | 4 | 5.2 | 7.5% | class 13/4 control 11/3 economy 8/2 general 12/3 heal 3/1 melee 5/2 multi 1/0 shield 6/2 summon 2/1 survival 3/1 weak 5/2 | 0 |
| expert | wisadel | 4 | 10.8 | 9.9% | class 11/4 control 3/1 economy 9/1 general 26/8 heal 1/1 melee 9/3 multi 27/16 shield 2/1 summon 8/3 survival 9/4 weak 1/1 | 0 |
| 合计 | | | | | class 76/30 control 26/10 economy 56/13 general 158/52 heal 57/22 melee 63/16 multi 66/29 shield 24/8 summon 27/16 survival 39/13 weak 14/6 | |

拿取最多（出现 / 拿取）：食腐者手杖 21/10，损坏的左轮弹巢 12/10，银餐叉 16/8，《旧高卢地名源流考》 15/7，演出用香水 17/7，显圣吊坠 22/6，“小格兰法洛” 9/6，洁白的舞鞋 16/5，散轶诗简 14/5，苍白花冠 19/5，漆黑的舞鞋 12/5，微缩舞台模型 5/4

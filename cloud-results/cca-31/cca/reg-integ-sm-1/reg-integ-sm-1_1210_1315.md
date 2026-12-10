# balance reg-integ-sm-1 1210_1315

args: `--preset starts --bot expert --seeds 4 --seed0 5 --jobs 4 --nocache --tag reg-integ-sm-1 --out build/cloud/cca/reg-integ-sm-1 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 18 | 18 | 18 | 123s / 110s / 238s / 43–331s | 110s / 238s | 2.0 / 2.8 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | shaman | 12 | 12 | 58s | 0.45 | 8 | - | - |
| expert | wanderer | 12 | 10 | 54s | 0.18 | 10 | - | - |
| expert | vine | 9 | 5 | 92s | 0.24 | 4 | - | - |
| expert | blade | 7 | 6 | 64s | 0.37 | 9 | - | - |
| expert | vine2 | 7 | 6 | 64s | 0.18 | 9 | - | - |
| expert | shaman2 | 5 | 4 | 64s | 0.21 | 11 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 7 | 0.0 / 0.0 / 0.0 / 0 | 7 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 64% | 35% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 64 / 44 | 99% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | shock_breaker | 第 0 轮 · 稳定 | 否 | 是 | 2 | 5:45 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 是 | 2 | 7:36 |
| expert | 0 | boss_vine2 | 第 0 轮 · 收缩 | 否 | 是 | 1 | 8:00 |
| expert | 0 | shock_rockback | 第 0 轮 · 稳定 | 否 | 是 | 1 | 5:14 |
| expert | 0 | boss_blade | 第 0 轮 · 稳定 | 否 | 是 | 1 | 5:21 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 否 | 1 | 8:59 |
| expert | 0 | contact_drone | 第 0 轮 · 稳定 | 否 | 否 | 1 | 9:22 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 是 | 1 | 6:38 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 81 / 111 | 138 / 320 | 4 / 10 | 369 / 461 | 40 / 48 |
| expert | 0 | 20 | 8:00–10:00 | 80 / 101 | 33 / 103 | 2 / 9 | 375 / 457 | 36 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 10 | 31 | 0.0 | 1.2 / 0.8% | 1.8 / 3.5% | 0.4 / 0.8% | 0.0 |
| expert | 0 | 胜 | 18 | 32 | 0.0 | 1.1 / 1.1% | 1.3 / 2.8% | 1.3 / 3.0% | 0.1 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 9s（28/28） | 20 / 74 | 0 | husk/uterer/uterer2 ×22；drone/husk/mhshep ×6 |
| expert | 2 | 28 | 2:45 | 20 | 10s / 10s（28/28） | 3 / 27 | 0 | drone/husk/mhshep ×22；husk/uterer/uterer2 ×6 |
| expert | 3 | 23 | 4:50 | 25 | 11s / 10s（23/23） | 16 / 98 | 0 | caster/husk/snsbr ×8；drone/husk/rockback/snmage/uterer ×4；breaker/husk/snmage/snsbr ×3 |
| expert | 4 | 23 | 5:42 | 37 | 13s / 11s（23/23） | 28 / 160 | 0 | breaker/drone/husk/icebug/snsbr ×9；drone/husk/rockback/snmage/uterer ×7；breaker/caster/drone/husk/icebug ×5 |
| expert | 5 | 23 | 6:44 | 39 | 17s / 13s（22/23） | 19 / 110 | 1 | breaker/caster/drone/husk/icebug ×8；breaker/drone/husk/icebug/rockback/snmage/uterer ×5；breaker/drone/husk/icebug/snsbr ×5 |
| expert | 6 | 19 | 8:18 | 26 | 11s / 9s（19/19） | 18 / 110 | 0 | caster/drone/hound/husk/icebug/uterer ×8；breaker/drone/husk/icebug/rockback/snmage/uterer ×7；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×2 |
| expert | 7 | 13 | 9:14 | 22 | 13s / 11s（13/13） | 29 / 142 | 0 | breaker/caster/drone/hound/husk/icebug/rockback/uterer ×9；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×4 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 8:43 / 3:38 | 0.0 / - | 8 / 16 / 22 / 22 | 34% | 83% | 50 | 1475 | 余震 22% 真实 12% 饱和复仇 8% 散射 6% | 补给 34% 自身回复 34% 藏品 9% (309 / 0.0) | contact_hound |
| [expert] eyjafjalla | 4 | 25% | 7:57 / 5:14 | 0.0 / - | 8 / 16 / 21 / 19 | 18% | 50% | 50 | 1213 | 熔岩弹 17% 散射 9% 刺剑 5% 大剑 4% | 自身回复 39% 补给 19% 塞雷娅 13% (510 / 0.0) | contact_husk |
| [expert] skadi | 4 | 75% | 10:45 / 7:52 | 0.0 / - | 8 / 16 / 22 / 25 | 4% | 91% | 50 | 1794 | 大剑 29% Mon3tr 7% 真实 6% 剑气 6% | 自身回复 34% 补给 18% 水月 15% (386 / 0.0) | contact_hound |
| [expert] mizuki | 4 | 75% | 11:27 / 8:59 | 0.0 / - | 8 / 16 / 22 / 26 | 0% | 100% | 50 | 1929 | 伞击 14% 触手 13% 终结技·mizuki·横扫 7% 延异视阈 5% | 水月 65% 自身回复 15% 补给 13% (954 / 0.0) | contact_hound |
| [expert] saria | 4 | 75% | 11:58 / 9:22 | 0.0 / - | 8 / 15 / 21 / 26 | - | 100% | 50 | 1896 | 余震 12% Mon3tr 10% 真实 7% 拳击 6% | 塞雷娅 39% 自身回复 26% 补给 10% (753 / 0.0) | contact_hound |
| [expert] kaltsit | 4 | 75% | 10:17 / 6:38 | 0.0 / - | 8 / 16 / 22 / 24 | 0% | 84% | 50 | 1778 | Mon3tr 31% 终结技·kaltsit·熔毁 8% Mon3tr · 真伤 7% 锯刃 4% | 凯尔希 30% 自身回复 28% 结构加固 13% (562 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 75% | 10:41 / 7:33 | 0.0 / - | 8 / 16 / 21 / 25 | 20% | 100% | 50 | 1868 | 狐火 10% 钩索 7% 藏品 7% Mon3tr 5% | 自身回复 30% 铃兰 15% 补给 14% (668 / 0.0) | contact_hound |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 8:43 / 3:38 | 100% | 75% | 1:04 | 0:45 / 3:23 | 1.2 / 68s | 1.6 | 40 | 6 | 0 | 3 | 46% / 26178 | boss_vine2 |
| [expert] eyjafjalla | 4 | 25% | 7:57 / 5:14 | 100% | 100% | 1:05 | 0:46 / 3:09 | 0.8 / 56s | 4.4 | 74 | 12 | 0 | 4 | 32% / 13280 | boss_blade |
| [expert] skadi | 4 | 75% | 10:45 / 7:52 | 100% | 100% | 1:02 | 0:44 / 2:13 | 1.5 / 61s | 2.1 | 39 | 1 | 0 | 4 | 44% / 32218 | shock_breaker |
| [expert] mizuki | 4 | 75% | 11:27 / 8:59 | 100% | 100% | 1:04 | 0:48 / 3:35 | 2.0 / 73s | 3.9 | 87 | 4 | 0 | 6 | 31% / 25830 | contact_hound |
| [expert] saria | 4 | 75% | 11:58 / 9:22 | 100% | 100% | 1:06 | 0:46 / 3:29 | 2.0 / 84s | 3.8 | 68 | 4 | 0 | 9 | 8% / 6281 | contact_drone |
| [expert] kaltsit | 4 | 75% | 10:17 / 6:38 | 100% | 100% | 1:04 | 0:52 / 2:42 | 1.5 / 48s | 4.1 | 66 | 4 | 0 | 6 | 42% / 32314 | contact_hound |
| [expert] suzuran | 4 | 75% | 10:41 / 7:33 | 100% | 100% | 1:00 | 0:50 / 3:51 | 1.8 / 56s | 2.2 | 66 | 8 | 0 | 8 | 15% / 11205 | contact_hound |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 4.2 | 0.2% | class 9/4 control 2/1 economy 5/1 general 10/3 heal 1/0 melee 4/0 multi 11/4 shield 3/1 survival 4/2 weak 1/1 | 0 |
| expert | kaltsit | 4 | 9.0 | 5.4% | class 13/3 control 2/0 economy 7/2 general 20/11 heal 23/7 melee 9/3 multi 6/2 shield 6/3 summon 3/1 survival 7/2 weak 5/2 | 0 |
| expert | mizuki | 4 | 8.2 | 2.2% | class 12/3 control 2/1 economy 13/6 general 18/6 heal 2/0 melee 7/1 multi 7/2 shield 5/3 summon 19/8 survival 9/1 weak 3/2 | 0 |
| expert | saria | 4 | 8.5 | 7.1% | class 12/2 control 4/2 economy 8/3 general 21/7 heal 25/5 melee 5/2 multi 5/3 shield 3/1 summon 4/3 survival 7/3 weak 5/3 | 0 |
| expert | skadi | 4 | 7.5 | 6.2% | class 15/3 control 2/1 economy 4/0 general 29/11 heal 2/1 melee 22/7 multi 3/1 shield 3/1 summon 2/0 survival 9/4 weak 3/1 | 0 |
| expert | suzuran | 4 | 7.5 | 9.5% | class 9/2 control 15/8 economy 12/2 general 28/7 heal 1/0 melee 13/4 multi 4/1 shield 5/4 survival 3/1 weak 2/1 | 0 |
| expert | wisadel | 4 | 5.5 | 12.3% | class 6/3 economy 6/1 general 16/4 heal 1/0 melee 3/0 multi 25/12 shield 4/1 summon 1/0 survival 6/1 weak 1/0 | 0 |
| 合计 | | | | | class 76/20 control 27/13 economy 55/15 general 142/49 heal 55/13 melee 63/17 multi 61/25 shield 29/14 summon 29/12 survival 45/14 weak 20/10 | |

拿取最多（出现 / 拿取）：银餐叉 19/10，《旧高卢地名源流考》 15/8，林间夜话 11/7，苍白花冠 25/7，御2 14/6，洁白的舞鞋 10/6，凯旋号角 15/5，演出用香水 14/5，损坏的左轮弹巢 5/5，显圣吊坠 27/4，皇帝的恩宠 12/4，残破合影 10/4

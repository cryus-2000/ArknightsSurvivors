# balance reg-integ-sm-0 1210_1306

args: `--preset starts --bot expert --seeds 4 --seed0 1 --jobs 4 --nocache --tag reg-integ-sm-0 --out build/cloud/cca/reg-integ-sm-0 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 18 | 18 | 18 | 131s / 106s / 327s / 54–337s | 106s / 327s | 2.5 / 3.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | blade | 12 | 10 | 82s | 0.29 | 8 | - | - |
| expert | shaman2 | 9 | 9 | 67s | 0.20 | 16 | - | - |
| expert | vine | 9 | 5 | 109s | 0.28 | 6 | - | - |
| expert | shaman | 7 | 7 | 57s | 0.39 | 7 | - | - |
| expert | vine2 | 6 | 5 | 47s | 0.20 | 6 | - | - |
| expert | wanderer | 6 | 6 | 61s | 0.13 | 8 | - | - |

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
| expert | 0 | 28 | 0% | 56 / 50 | 100% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_breaker | 第 0 轮 · 稳定 | 否 | 是 | 2 | 4:07 |
| expert | 0 | bullet | 第 0 轮 · 稳定 | 否 | 是 | 1 | 4:46 |
| expert | 0 | contact_husk | 第 0 轮 · 稳定 | 否 | 是 | 1 | 5:10 |
| expert | 0 | contact_hound | 第 0 轮 · 预告 | 否 | 是 | 1 | 7:22 |
| expert | 0 | contact_hound | 第 0 轮 · 预告 | 否 | 否 | 1 | 9:41 |
| expert | 0 | atk_icebug | 第 0 轮 · 稳定 | 否 | 否 | 1 | 6:07 |
| expert | 0 | contact_breaker | 第 0 轮 · 收缩 | 否 | 否 | 1 | 8:25 |
| expert | 0 | contact_rockback | 第 0 轮 · 收缩 | 否 | 否 | 1 | 5:55 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 是 | 1 | 6:55 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 84 / 129 | 119 / 172 | 3 / 10 | 366 / 468 | 38 / 48 |
| expert | 0 | 20 | 8:00–10:00 | 78 / 111 | 40 / 111 | 2 / 10 | 367 / 435 | 30 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 10 | 22 | 0.0 | 0.7 / 1.4% | 1.7 / 6.6% | 0.7 / 0.9% | 0.0 |
| expert | 0 | 胜 | 18 | 31 | 0.0 | 0.3 / 0.3% | 0.8 / 2.2% | 0.7 / 0.7% | 0.0 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 13s / 10s（28/28） | 9 / 28 | 0 | husk/uterer/uterer2 ×17；drone/husk/mhshep ×11 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 0 / 12 | 0 | drone/husk/mhshep ×17；husk/uterer/uterer2 ×11 |
| expert | 3 | 22 | 5:05 | 24 | 10s / 9s（21/22） | 16 / 72 | 1 | breaker/drone/husk/icebug/snsbr ×8；drone/husk/rockback/snmage/uterer ×4；breaker/caster/drone/husk/icebug ×4 |
| expert | 4 | 21 | 5:53 | 37 | 20s / 13s（20/21） | 12 / 141 | 1 | breaker/drone/husk/icebug/snsbr ×7；breaker/caster/drone/husk/icebug ×6；drone/husk/rockback/snmage/uterer ×6 |
| expert | 5 | 20 | 7:01 | 39 | 21s / 14s（20/20） | 13 / 109 | 1 | caster/drone/hound/husk/icebug/uterer ×7；breaker/caster/drone/husk/icebug ×5；breaker/drone/husk/icebug/rockback/snmage/uterer ×4 |
| expert | 6 | 19 | 8:28 | 25 | 9s / 8s（18/19） | 25 / 123 | 1 | caster/drone/hound/husk/icebug/uterer ×7；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×6；breaker/drone/husk/icebug/rockback/snmage/uterer ×5 |
| expert | 7 | 7 | 9:11 | 22 | 9s / 9s（7/7） | 6 / 42 | 0 | breaker/caster/drone/hound/husk/icebug/rockback/uterer ×5；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×2 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 25% | 7:14 / 4:46 | 0.0 / - | 8 / 15 / 21 / 19 | 18% | 50% | 50 | 1157 | 余震 25% 饱和复仇 9% 炮击 6% 散射 6% | 自身回复 46% 补给 32% 拾取 8% (307 / 0.0) | boss_blade |
| [expert] eyjafjalla | 4 | 50% | 9:59 / 6:07 | 0.0 / - | 8 / 16 / 22 / 24 | - | 83% | 50 | 1707 | Mon3tr 22% 熔岩弹 15% 散射 7% 终结技·eyjafjalla·熔岩 5% | 凯尔希 28% 自身回复 23% 结构加固 12% (512 / 0.0) | contact_hound |
| [expert] skadi | 4 | 75% | 9:33 / 4:17 | 0.0 / - | 8 / 16 / 22 / 24 | 17% | 83% | 50 | 1628 | 大剑 28% 真实 8% Mon3tr 7% 藏品 5% | 自身回复 50% 补给 19% 流明 12% (262 / 0.0) | contact_hound |
| [expert] mizuki | 4 | 100% | 12:53 / 11:05 | 0.0 / - | 8 / 16 / 21 / 26 | 0% | 100% | 50 | 1924 | 触手 13% 伞击 13% 真实 10% 终结技·mizuki·横扫 7% | 水月 44% 自身回复 30% 补给 9% (678 / 0.0) | contact_hound |
| [expert] saria | 4 | 100% | 13:07 / 11:07 | 0.0 / - | 8 / 15 / 22 / 26 | 0% | 100% | 50 | 1928 | Mon3tr 13% 食腐 9% 剑气 7% 拳击 6% | 塞雷娅 46% 自身回复 27% 针剂回流 9% (286 / 0.0) | boss_blade |
| [expert] kaltsit | 4 | 50% | 8:49 / 3:58 | 0.0 / - | 8 / 15 / 22 / 23 | 2% | 83% | 50 | 1528 | Mon3tr 26% Mon3tr · 真伤 7% 终结技·kaltsit·熔毁 6% 大剑 5% | 自身回复 32% 凯尔希 28% 结构加固 15% (861 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 50% | 8:52 / 5:55 | 0.0 / - | 8 / 15 / 21 / 22 | 12% | 75% | 50 | 1422 | 狐火 17% 散射 8% 狐火点点 8% 终结技·suzuran·斩痕 8% | 自身回复 25% 流明 20% 拾取 16% (633 / 0.0) | contact_hound |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 25% | 7:14 / 4:46 | 100% | 75% | 1:03 | 0:46 / 4:16 | 0.8 / 86s | 2.0 | 44 | 6 | 0 | 2 | 50% / 21395 | bullet |
| [expert] eyjafjalla | 4 | 50% | 9:59 / 6:07 | 100% | 100% | 0:48 | 1:04 / 3:14 | 1.8 / 66s | 3.4 | 63 | 8 | 0 | 7 | 31% / 22352 | contact_hound |
| [expert] skadi | 4 | 75% | 9:33 / 4:17 | 100% | 75% | 0:58 | 0:52 / 2:50 | 1.5 / 70s | 1.1 | 30 | 9 | 0 | 2 | 45% / 30644 | contact_breaker |
| [expert] mizuki | 4 | 100% | 12:53 / 11:05 | 100% | 100% | 0:59 | 0:56 / 3:11 | 1.8 / 76s | 3.9 | 52 | 1 | 0 | 6 | 30% / 22302 | - |
| [expert] saria | 4 | 100% | 13:07 / 11:07 | 100% | 100% | 1:03 | 0:48 / 3:19 | 2.0 / 87s | 1.8 | 21 | 1 | 0 | 8 | 7% / 5510 | - |
| [expert] kaltsit | 4 | 50% | 8:49 / 3:58 | 100% | 75% | 1:06 | 0:51 / 4:19 | 1.5 / 67s | 3.5 | 79 | 3 | 0 | 4 | 37% / 25900 | contact_breaker |
| [expert] suzuran | 4 | 50% | 8:52 / 5:55 | 100% | 100% | 0:58 | 0:51 / 3:41 | 1.2 / 74s | 3.4 | 77 | 4 | 0 | 7 | 25% / 11812 | contact_hound |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 10.2 | 6.3% | class 15/6 control 5/4 economy 13/8 general 17/5 heal 5/0 melee 12/1 multi 31/11 shield 4/1 summon 3/0 survival 9/4 weak 3/1 | 0 |
| expert | kaltsit | 4 | 5.8 | 4.7% | class 6/4 control 1/0 economy 5/0 general 18/7 heal 16/5 melee 3/2 multi 4/1 shield 5/0 summon 4/2 survival 4/2 weak 3/0 | 0 |
| expert | mizuki | 4 | 8.0 | 10.6% | class 8/2 control 4/2 economy 11/3 general 22/8 heal 6/1 melee 6/3 multi 1/1 shield 4/3 summon 19/7 survival 4/2 weak 5/0 | 0 |
| expert | saria | 4 | 8.0 | 13.4% | class 16/4 control 3/2 economy 8/3 general 24/6 heal 21/9 melee 8/4 multi 5/1 shield 2/1 summon 1/0 survival 9/0 weak 3/2 | 0 |
| expert | skadi | 4 | 7.0 | 14.7% | class 7/4 control 4/2 economy 12/1 general 17/6 heal 1/1 melee 22/6 multi 5/3 shield 6/2 summon 2/1 survival 9/1 weak 4/1 | 0 |
| expert | suzuran | 4 | 6.2 | 7.9% | class 11/3 control 7/5 economy 7/1 general 19/5 melee 7/3 multi 8/2 shield 3/3 summon 1/1 survival 2/2 weak 1/0 | 0 |
| expert | wisadel | 4 | 6.5 | 5.3% | class 12/2 economy 11/2 general 21/9 melee 5/0 multi 25/5 shield 2/2 summon 2/2 survival 2/1 weak 4/3 | 0 |
| 合计 | | | | | class 75/25 control 24/15 economy 67/18 general 138/46 heal 49/16 melee 63/19 multi 79/24 shield 26/12 summon 32/13 survival 39/12 weak 23/7 | |

拿取最多（出现 / 拿取）：《旧高卢地名源流考》 21/11，银餐叉 23/10，苍白花冠 15/7，显圣吊坠 36/6，散轶诗简 19/6，悬丝傀儡 5/5，赶车夫的长鞭 11/5，贵族刺剑 14/5，演出用香水 16/5，损坏的左轮弹巢 7/5，教堂救济餐券 8/5，玻璃小鸟 10/4

# balance reg-integ-ds-7 1210_1410

args: `--preset starts --bot expert --seeds 4 --seed0 29 --jobs 4 --nocache --tag reg-integ-ds-7 --out build/cloud/cca/reg-integ-ds-7 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 19 | 19 | 16 | 89s / 69s / 146s / 45–147s | 70s / 146s | 7.9 / 2.9 | 32% |
| expert | 最后的骑士 | knight 2 | 2 | 2 | 56s / 56s / 61s / 51–61s | 56s / 61s | 5.0 / 2.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 塑路者 | 17 | 15 | 61s | 0.57 | 8 | - | - |
| expert | 接潮主教 | 16 | 14 | 48s | 0.19 | 6 | 1.0 | 10% |
| expert | 圣徒卡门 | 16 | 14 | 56s | 0.53 | 6 | - | - |
| expert | 接潮蔑死体 | 12 | 10 | 54s | 0.24 | 5 | - | - |
| expert | 接潮斥亡体 | 4 | 4 | 38s | 0.22 | 5 | - | - |
| expert | 圣徒伊比利亚 | 4 | 3 | 38s | 0.33 | 6 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 2 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 9 | 0.0 / 0.0 / 0.0 / 0 | 11 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 64% | 35% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 130 / 110 | 98% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | wound | 第 3 轮 · 收缩 | 否 | 是 | 1 | 8:00 |
| expert | 0 | corrode | 第 5 轮 · 稳定 | 否 | 是 | 1 | 10:27 |
| expert | 0 | corrode | 第 1 轮 · 稳定 | 否 | 是 | 1 | 3:47 |
| expert | 0 | contact_path | 第 1 轮 · 稳定 | 否 | 是 | 1 | 3:59 |
| expert | 0 | shock_paranoia | 第 5 轮 · 稳定 | 否 | 是 | 1 | 10:47 |
| expert | 0 | wound | 第 1 轮 · 稳定 | 否 | 是 | 1 | 7:16 |
| expert | 0 | wound | 第 2 轮 · 稳定 | 否 | 是 | 1 | 7:03 |
| expert | 0 | contact_founder | 第 2 轮 · 稳定 | 否 | 否 | 1 | 6:20 |
| expert | 0 | corrode | 第 4 轮 · 稳定 | 否 | 是 | 1 | 10:31 |
| expert | 0 | wound | 第 3 轮 · 稳定 | 否 | 是 | 1 | 7:14 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 83 / 105 | 184 / 320 | 2 / 9 | 381 / 447 | 38 / 48 |
| expert | 0 | 21 | 8:00–10:00 | 70 / 91 | 29 / 64 | 1 / 7 | 383 / 447 | 34 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 10 | 654 | 0.0 | 5.8 / 0.9% | 0.5 / 0.7% | 0.0 / 0.0% | 0.0 |
| expert | 0 | 胜 | 18 | 1131 | 0.0 | 5.2 / 0.4% | 1.2 / 2.4% | 0.0 / 0.0% | 0.3 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 11s / 10s（28/28） | 12 / 54 | 0 | bone/slider/stone ×14；bone/slider ×14 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 18 / 83 | 0 | bone/slider ×14；bone/slider/stone ×14 |
| expert | 3 | 25 | 4:50 | 25 | 12s / 11s（25/25） | 31 / 124 | 0 | bone/offspring/slider/stone ×8；bone/reaper/runner/slider/tracer ×5；bone/floater/runner/slider ×4 |
| expert | 4 | 25 | 5:42 | 37 | 16s / 14s（25/25） | 25 / 109 | 0 | bone/reaper/runner/slider/tracer ×9；bone/floater/reaper/runner/slider/tracer ×7；bone/offspring/reaper/runner/slider/spitter/tracer ×7 |
| expert | 5 | 24 | 6:44 | 39 | 15s / 13s（23/24） | 25 / 156 | 1 | bone/offspring/reaper/runner/slider/spitter/tracer ×6；bone/floater/reaper/runner/slider/tracer ×6；bone/founder/nest/runner/slider/spitter/stone/tracer ×4 |
| expert | 6 | 20 | 8:11 | 26 | 9s / 8s（20/20） | 21 / 89 | 0 | bone/founder/nest/offspring/runner/slider/stone/tracer ×9；bone/founder/nest/runner/slider/spitter/stone/tracer ×5；bone/floater/founder/nest/runner/slider/stone/tracer ×3 |
| expert | 7 | 13 | 9:03 | 22 | 7s / 7s（13/13） | 15 / 74 | 0 | bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×5；bone/floater/offspring/reaper/runner/slider/spitter/stone ×5；bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×3 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 10:34 / 8:00 | 0.0 / - | 8 / 16 / 22 / 27 | 8% | 100% | 62 | 1722 | 余震 24% 真实 9% 饱和复仇 7% 散射 6% | 自身回复 35% 拾取 23% 补给 16% (789 / 0.0) | contact_tracer |
| [expert] eyjafjalla | 4 | 25% | 7:20 / 3:47 | 0.0 / - | 8 / 16 / 24 / 21 | 38% | 66% | 69 | 1234 | 熔岩弹 17% 散射 13% 真实 7% 火山 5% | 自身回复 45% 拾取 29% 补给 19% (757 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 75% | 11:04 / 10:47 | 0.0 / - | 8 / 16 / 24 / 29 | 4% | 100% | 82 | 1947 | 大剑 26% Mon3tr 6% 真实 5% 迅捷打击·γ型 4% | 自身回复 34% 补给 22% 凯尔希 14% (796 / 0.0) | bullet |
| [expert] mizuki | 4 | 100% | 11:38 / 10:45 | 0.0 / - | 8 / 15 / 22 / 28 | 0% | 100% | 98 | 1868 | 触手 15% Mon3tr 13% 伞击 13% 真实 6% | 水月 51% 自身回复 19% 凯尔希 8% (652 / 0.0) | bullet |
| [expert] saria | 4 | 75% | 10:43 / 7:16 | 0.0 / - | 8 / 14 / 21 / 25 | 92% | 91% | 36 | 1522 | Mon3tr 10% 剑气 8% 终结技·saria·拳风 7% 锯刃 6% | 塞雷娅 53% 自身回复 14% 针剂回流 9% (2048 / 0.0) | bullet |
| [expert] kaltsit | 4 | 75% | 10:08 / 7:03 | 0.0 / - | 8 / 15 / 23 / 26 | 25% | 91% | 70 | 1679 | Mon3tr 23% Mon3tr · 真伤 13% 锯刃 11% 终结技·kaltsit·熔毁 5% | 凯尔希 38% 结构加固 23% 自身回复 19% (1073 / 0.0) | contact_tracer |
| [expert] suzuran | 4 | 25% | 8:46 / 6:20 | 0.0 / - | 8 / 16 / 23 / 24 | 39% | 91% | 41 | 1515 | 狐火 14% Mon3tr 8% 余震 5% 终结技·suzuran·斩痕 5% | 自身回复 34% 铃兰 18% 补给 15% (738 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 10:34 / 8:00 | 100% | 100% | 0:53 | 0:53 / 3:39 | 2.5 / 66s | 59.4 | 86 | 8 | 0 | 4 | 44% / 45520 | wound |
| [expert] eyjafjalla | 4 | 25% | 7:20 / 3:47 | 100% | 50% | 1:08 | 0:46 / 2:23 | 1.2 / 37s | 61.4 | 112 | 18 | 0 | 2 | 34% / 17111 | corrode |
| [expert] skadi | 4 | 75% | 11:04 / 10:47 | 100% | 100% | 1:03 | 0:53 / 3:08 | 2.8 / 46s | 58.8 | 71 | 1 | 0 | 3 | 40% / 43758 | shock_paranoia |
| [expert] mizuki | 4 | 100% | 11:38 / 10:45 | 100% | 100% | 1:02 | 0:53 / 4:04 | 2.5 / 63s | 47.8 | 55 | 0 | 0 | 3 | 31% / 32331 | - |
| [expert] saria | 4 | 75% | 10:43 / 7:16 | 100% | 100% | 1:05 | 0:52 / 3:54 | 1.8 / 90s | 126.2 | 181 | 11 | 51 | 4 | 8% / 6118 | wound |
| [expert] kaltsit | 4 | 75% | 10:08 / 7:03 | 100% | 100% | 1:06 | 0:52 / 4:36 | 2.5 / 63s | 80.5 | 118 | 7 | 3 | 3 | 39% / 35817 | wound |
| [expert] suzuran | 4 | 25% | 8:46 / 6:20 | 100% | 100% | 1:00 | 0:43 / 2:40 | 1.8 / 48s | 58.1 | 94 | 6 | 0 | 3 | 18% / 12855 | contact_founder |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 11.5 | 7.5% | class 12/4 control 4/1 economy 14/5 general 36/15 heal 2/1 melee 2/2 multi 22/10 shield 6/2 summon 2/0 survival 13/4 weak 5/2 | 0 |
| expert | kaltsit | 4 | 11.5 | 4.7% | class 10/2 control 4/2 economy 16/4 general 29/13 heal 16/4 melee 9/3 multi 5/2 shield 10/2 summon 2/0 survival 18/12 weak 5/2 | 0 |
| expert | mizuki | 4 | 16.0 | 7.2% | class 17/9 control 5/2 economy 20/6 general 50/22 heal 4/1 melee 9/5 multi 6/0 shield 4/3 summon 21/9 survival 15/7 weak 4/0 | 0 |
| expert | saria | 4 | 10.8 | 3.5% | class 4/1 control 4/0 economy 10/6 general 27/17 heal 18/6 melee 3/1 multi 7/2 shield 10/2 summon 4/1 survival 20/6 weak 1/1 | 0 |
| expert | skadi | 4 | 16.8 | 5.8% | class 20/6 control 2/0 economy 14/4 general 49/27 heal 2/0 melee 34/12 multi 9/2 shield 8/4 summon 5/2 survival 27/7 weak 7/3 | 0 |
| expert | suzuran | 4 | 10.8 | 3.6% | class 11/4 control 13/9 economy 11/2 general 31/15 heal 5/1 melee 4/0 multi 5/1 shield 1/1 summon 3/0 survival 20/8 weak 5/2 | 0 |
| expert | wisadel | 4 | 14.2 | 10.2% | class 10/2 control 5/1 economy 18/5 general 34/17 heal 7/2 melee 7/2 multi 23/11 shield 8/5 summon 7/2 survival 18/9 weak 2/1 | 0 |
| 合计 | | | | | class 84/28 control 37/15 economy 103/32 general 256/126 heal 54/15 melee 68/25 multi 77/28 shield 47/19 summon 44/14 survival 131/53 weak 29/11 | |

拿取最多（出现 / 拿取）：损坏的左轮弹巢 10/9，《旧高卢地名源流考》 14/7，地底的灼痕 7/7，显圣吊坠 21/6，药枚 13/6，血魔的银杯 15/6，贵族刺剑 10/6，“多功能”发夹 17/5，摩根队长佳酿 9/5，锈刃-可视静谧 9/5，“绽放” 11/5，漆黑的舞鞋 11/5

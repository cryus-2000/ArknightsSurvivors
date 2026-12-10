# balance reg-integ-ds-5 1210_1353

args: `--preset starts --bot expert --seeds 4 --seed0 21 --jobs 4 --nocache --tag reg-integ-ds-5 --out build/cloud/cca/reg-integ-ds-5 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 20 | 20 | 20 | 108s / 98s / 195s / 63–213s | 98s / 195s | 5.3 / 3.0 | - |
| expert | 最后的骑士 | knight 3 | 3 | 3 | 65s / 63s / 89s / 45–89s | 63s / 89s | 2.0 / 1.3 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 圣徒卡门 | 19 | 18 | 52s | 0.46 | 5 | - | - |
| expert | 塑路者 | 18 | 16 | 54s | 0.52 | 6 | - | - |
| expert | 接潮主教 | 13 | 11 | 65s | 0.18 | 9 | 1.2 | 23% |
| expert | 接潮蔑死体 | 7 | 7 | 66s | 0.20 | 8 | - | - |
| expert | 接潮斥亡体 | 6 | 5 | 58s | 0.18 | 9 | - | - |
| expert | 圣徒伊比利亚 | 2 | 2 | 52s | 0.36 | 6 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 3 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 11 | 0.0 / 0.0 / 0.0 / 0 | 14 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 82% | 17% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 106 / 90 | 97% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_path | 第 1 轮 · 稳定 | 否 | 是 | 2 | 4:00 |
| expert | 0 | corrode | 第 3 轮 · 收缩 | 否 | 否 | 1 | 6:49 |
| expert | 0 | mire | 第 4 轮 · 稳定 | 否 | 否 | 1 | 9:26 |
| expert | 0 | atk_tracer | 第 1 轮 · 稳定 | 否 | 是 | 1 | 4:37 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 80 / 114 | 192 / 320 | 3 / 10 | 379 / 447 | 40 / 48 |
| expert | 0 | 24 | 8:00–10:00 | 74 / 101 | 35 / 108 | 1 / 10 | 386 / 443 | 36 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 5 | 262 | 0.0 | 0.0 / 0.0% | 0.2 / 0.1% | 0.0 / 0.0% | 0.0 |
| expert | 0 | 胜 | 23 | 1037 | 0.2 | 0.9 / 0.1% | 1.0 / 1.8% | 0.0 / 0.0% | 0.4 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 11s / 11s（28/28） | 11 / 38 | 0 | bone/slider/stone ×17；bone/slider ×11 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 8s（28/28） | 12 / 42 | 0 | bone/slider ×17；bone/slider/stone ×11 |
| expert | 3 | 24 | 4:51 | 24 | 10s / 10s（24/24） | 17 / 67 | 0 | bone/offspring/reaper/runner/slider/spitter/tracer ×6；bone/floater/runner/slider ×5；bone/reaper/runner/slider/tracer ×4 |
| expert | 4 | 24 | 5:45 | 37 | 12s / 12s（24/24） | 15 / 70 | 0 | bone/floater/reaper/runner/slider/tracer ×8；bone/offspring/reaper/runner/slider/spitter/tracer ×8；bone/reaper/runner/slider/tracer ×6 |
| expert | 5 | 24 | 6:48 | 38 | 20s / 14s（24/24） | 10 / 63 | 0 | bone/offspring/reaper/runner/slider/spitter/tracer ×6；bone/founder/nest/offspring/runner/slider/stone/tracer ×4；bone/founder/nest/runner/slider/spitter/stone/tracer ×4 |
| expert | 6 | 21 | 8:13 | 26 | 10s / 10s（21/21） | 11 / 68 | 0 | bone/founder/nest/offspring/runner/slider/stone/tracer ×7；bone/founder/nest/runner/slider/spitter/stone/tracer ×7；bone/floater/founder/nest/runner/slider/stone/tracer ×4 |
| expert | 7 | 15 | 9:11 | 22 | 10s / 10s（15/15） | 16 / 68 | 1 | bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×6；bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×5；bone/floater/offspring/reaper/runner/slider/spitter/stone ×4 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 100% | 11:21 / 11:03 | 0.0 / - | 8 / 15 / 22 / 28 | 0% | 100% | 68 | 1842 | 余震 28% 真实 12% 饱和复仇 10% 散射 7% | 自身回复 34% 浊心斯卡蒂 27% 补给 18% (844 / 0.0) | bullet |
| [expert] eyjafjalla | 4 | 25% | 6:39 / 3:49 | 0.0 / - | 8 / 16 / 22 / 19 | 56% | 50% | 55 | 980 | 熔岩弹 17% 散射 7% Mon3tr 5% 火山 5% | 自身回复 35% 塞雷娅 17% 拾取 11% (567 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 100% | 11:24 / 11:03 | 0.0 / - | 8 / 16 / 23 / 28 | 0% | 100% | 89 | 1917 | 大剑 36% 迅捷打击·γ型 7% 触手 6% 伞击 5% | 自身回复 30% 水月 22% 凯尔希 10% (570 / 0.0) | bullet |
| [expert] mizuki | 4 | 100% | 12:12 / 10:45 | 0.0 / - | 8 / 15 / 23 / 28 | 0% | 100% | 98 | 1816 | 触手 17% 伞击 14% 真实 10% 散射 7% | 水月 42% 自身回复 20% 塞雷娅 15% (1064 / 0.0) | bullet |
| [expert] saria | 4 | 100% | 12:28 / 11:36 | 0.0 / - | 8 / 14 / 21 / 26 | 0% | 100% | 74 | 1618 | Mon3tr 14% 拳击 8% 剑气 8% 终结技·saria·拳风 7% | 塞雷娅 39% 自身回复 18% 水月 8% (1620 / 0.0) | boss_carmen |
| [expert] kaltsit | 4 | 100% | 11:22 / 11:03 | 0.0 / - | 8 / 16 / 23 / 29 | 0% | 100% | 78 | 1976 | Mon3tr 25% Mon3tr · 真伤 9% 藏品 6% 终结技·kaltsit·熔毁 5% | 凯尔希 33% 自身回复 22% 结构加固 15% (1067 / 0.0) | bullet |
| [expert] suzuran | 4 | 50% | 9:07 / 4:37 | 0.0 / - | 8 / 16 / 23 / 24 | 10% | 83% | 71 | 1532 | 狐火 17% 藏品 8% 大剑 7% 剑气 5% | 自身回复 34% 塞雷娅 24% 铃兰 14% (597 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 100% | 11:21 / 11:03 | 100% | 100% | 1:05 | 0:47 / 4:54 | 2.8 / 72s | 49.2 | 76 | 4 | 0 | 4 | 51% / 56145 | - |
| [expert] eyjafjalla | 4 | 25% | 6:39 / 3:49 | 100% | 50% | 1:02 | 0:52 / 3:30 | 1.0 / 70s | 55.1 | 93 | 9 | 0 | 3 | 37% / 16815 | contact_path |
| [expert] skadi | 4 | 100% | 11:24 / 11:03 | 100% | 100% | 1:00 | 0:50 / 2:30 | 2.5 / 56s | 37.8 | 49 | 0 | 0 | 3 | 56% / 62876 | - |
| [expert] mizuki | 4 | 100% | 12:12 / 10:45 | 100% | 100% | 1:01 | 0:54 / 4:19 | 2.0 / 67s | 71.0 | 77 | 2 | 25 | 4 | 35% / 33691 | - |
| [expert] saria | 4 | 100% | 12:28 / 11:36 | 100% | 100% | 1:03 | 0:51 / 3:16 | 2.2 / 110s | 98.1 | 124 | 0 | 16 | 4 | 10% / 9421 | - |
| [expert] kaltsit | 4 | 100% | 11:22 / 11:03 | 100% | 100% | 1:04 | 0:49 / 3:10 | 2.0 / 41s | 64.3 | 94 | 0 | 0 | 4 | 36% / 39827 | - |
| [expert] suzuran | 4 | 50% | 9:07 / 4:37 | 100% | 75% | 1:05 | 0:45 / 3:56 | 2.2 / 53s | 48.0 | 72 | 8 | 0 | 4 | 22% / 12218 | mire |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 7.0 | 0.0% | class 10/4 control 3/1 economy 14/3 general 18/13 heal 2/1 melee 2/0 multi 15/2 shield 1/0 summon 7/1 survival 4/2 weak 2/1 | 0 |
| expert | kaltsit | 4 | 19.0 | 12.5% | class 33/9 control 7/6 economy 18/8 general 49/20 heal 29/14 melee 9/2 multi 9/1 shield 9/5 summon 8/2 survival 22/8 weak 4/1 | 0 |
| expert | mizuki | 4 | 12.5 | 12.5% | class 16/3 control 2/2 economy 14/3 general 42/18 heal 3/0 melee 8/3 multi 7/2 shield 3/2 summon 19/11 survival 14/6 weak 3/0 | 0 |
| expert | saria | 4 | 12.5 | 7.5% | class 11/3 control 3/2 economy 11/2 general 41/17 heal 21/8 melee 6/1 multi 7/3 shield 7/4 summon 10/4 survival 20/5 weak 6/1 | 0 |
| expert | skadi | 4 | 16.5 | 0.8% | class 22/10 control 3/0 economy 16/4 general 62/24 heal 4/2 melee 27/7 multi 6/4 shield 8/2 summon 5/2 survival 24/8 weak 6/3 | 0 |
| expert | suzuran | 4 | 12.2 | 11.3% | class 9/1 control 18/8 economy 23/10 general 49/19 heal 6/2 melee 8/1 multi 6/1 shield 2/2 summon 3/0 survival 13/4 weak 2/1 | 0 |
| expert | wisadel | 4 | 17.0 | 13.8% | class 18/4 control 6/3 economy 20/8 general 53/27 heal 2/1 melee 9/4 multi 23/8 shield 9/4 summon 7/4 survival 21/4 weak 5/1 | 0 |
| 合计 | | | | | class 119/34 control 42/22 economy 116/38 general 314/138 heal 67/28 melee 69/18 multi 73/21 shield 39/19 summon 59/24 survival 118/37 weak 28/8 | |

拿取最多（出现 / 拿取）：“多功能”发夹 18/8，悬丝傀儡 10/7，疗养特供卡 7/7，《旧高卢地名源流考》 13/7，穿甲弹 14/6，食腐者手杖 15/6，支援防暴桩 11/6，“岁怒” 6/6，显圣吊坠 23/5，地底的灼痕 10/5，神音海螺 12/5，涌动之餐 6/5

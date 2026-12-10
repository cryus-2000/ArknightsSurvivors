# balance reg-integ-ds-1 1210_1324

args: `--preset starts --bot expert --seeds 4 --seed0 5 --jobs 4 --nocache --tag reg-integ-ds-1 --out build/cloud/cca/reg-integ-ds-1 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 17 | 17 | 17 | 99s / 78s / 193s / 48–208s | 78s / 193s | 7.4 / 3.0 | - |
| expert | 最后的骑士 | knight 1 | 1 | 1 | 133s / 133s / 133s / 133–133s | 133s / 133s | 2.8 / 2.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 圣徒卡门 | 19 | 16 | 48s | 0.56 | 6 | - | - |
| expert | 接潮主教 | 16 | 14 | 68s | 0.15 | 7 | 1.2 | 11% |
| expert | 接潮蔑死体 | 13 | 11 | 61s | 0.20 | 7 | - | - |
| expert | 塑路者 | 13 | 11 | 59s | 0.56 | 6 | - | - |
| expert | 接潮斥亡体 | 3 | 3 | 80s | 0.20 | 7 | - | - |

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
| expert | 0 | 28 | 0% | 103 / 85 | 97% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_tracer | 第 1 轮 · 稳定 | 否 | 是 | 2 | 3:52 |
| expert | 0 | atk_tracer | 第 2 轮 · 稳定 | 否 | 否 | 1 | 6:26 |
| expert | 0 | wound | 第 2 轮 · 稳定 | 否 | 是 | 1 | 7:10 |
| expert | 0 | contact_reaper | 第 2 轮 · 预告 | 否 | 否 | 1 | 4:48 |
| expert | 0 | contact_reaper | 第 1 轮 · 稳定 | 否 | 否 | 1 | 4:30 |
| expert | 0 | boss_carmen | 第 1 轮 · 稳定 | 否 | 是 | 1 | 5:50 |
| expert | 0 | atk_tracer | 第 1 轮 · 稳定 | 否 | 是 | 1 | 3:46 |
| expert | 0 | corrode | 第 2 轮 · 稳定 | 否 | 是 | 1 | 9:41 |
| expert | 0 | contact_reaper | 第 2 轮 · 稳定 | 否 | 否 | 1 | 6:14 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 79 / 105 | 184 / 327 | 3 / 10 | 357 / 448 | 38 / 48 |
| expert | 0 | 19 | 8:00–10:00 | 68 / 94 | 42 / 106 | 1 / 6 | 384 / 421 | 33 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 10 | 339 | 0.0 | 1.0 / 0.8% | 0.3 / 0.1% | 0.0 / 0.0% | 0.0 |
| expert | 0 | 胜 | 18 | 942 | 0.2 | 1.8 / 0.0% | 1.5 / 2.1% | 0.0 / 0.0% | 0.4 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 12s / 11s（28/28） | 11 / 56 | 0 | bone/slider/stone ×19；bone/slider ×9 |
| expert | 2 | 28 | 2:45 | 20 | 8s / 9s（28/28） | 11 / 63 | 0 | bone/slider ×19；bone/slider/stone ×9 |
| expert | 3 | 24 | 4:41 | 25 | 12s / 11s（23/24） | 18 / 97 | 2 | bone/slider/stone ×7；bone/offspring/slider/stone ×6；bone/floater/runner/slider ×4 |
| expert | 4 | 22 | 5:33 | 36 | 14s / 12s（22/22） | 14 / 89 | 0 | bone/offspring/reaper/runner/slider/spitter/tracer ×8；bone/reaper/runner/slider/tracer ×8；bone/floater/reaper/runner/slider/tracer ×5 |
| expert | 5 | 19 | 6:30 | 39 | 15s / 11s（17/19） | 27 / 165 | 2 | bone/floater/reaper/runner/slider/tracer ×8；bone/offspring/reaper/runner/slider/spitter/tracer ×5；bone/reaper/runner/slider/tracer ×3 |
| expert | 6 | 14 | 8:10 | 26 | 8s / 9s（14/14） | 15 / 64 | 0 | bone/floater/founder/nest/runner/slider/stone/tracer ×7；bone/founder/nest/offspring/runner/slider/stone/tracer ×3；bone/founder/nest/runner/slider/spitter/stone/tracer ×2 |
| expert | 7 | 10 | 9:04 | 21 | 9s / 8s（10/10） | 14 / 71 | 0 | bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×6；bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×2；bone/floater/offspring/reaper/runner/slider/spitter/stone ×2 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 10:08 / 6:26 | 0.0 / - | 8 / 15 / 23 / 26 | 0% | 91% | 57 | 1674 | 余震 26% 饱和复仇 9% 真实 7% 爆裂黎明 7% | 自身回复 28% 补给 18% 塞雷娅 15% (706 / 0.0) | bullet |
| [expert] eyjafjalla | 4 | 0% | 5:06 / 3:56 | 0.0 / - | 8 / 14 / 0 / 16 | 91% | 41% | 49 | 688 | 熔岩弹 20% 散射 9% 锯刃 6% 大剑 5% | 自身回复 47% 补给 27% 拾取 18% (351 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 50% | 8:04 / 3:46 | 0.0 / - | 8 / 15 / 24 / 21 | 26% | 66% | 67 | 1267 | 大剑 28% 熔岩弹 5% 迅捷打击·γ型 5% 真实 5% | 自身回复 35% 流明 20% 补给 19% (722 / 0.0) | boss_carmen |
| [expert] mizuki | 4 | 75% | 10:59 / 9:41 | 0.0 / - | 8 / 15 / 22 / 27 | 3% | 100% | 73 | 1725 | 触手 14% 伞击 11% 大剑 7% 真实 5% | 水月 56% 自身回复 23% 补给 10% (760 / 0.0) | boss_archon |
| [expert] saria | 4 | 100% | 12:18 / 11:15 | 0.0 / - | 8 / 15 / 22 / 27 | 0% | 100% | 67 | 1676 | Mon3tr 16% Mon3tr · 真伤 7% 剑气 6% 锯刃 6% | 塞雷娅 41% 自身回复 17% 凯尔希 12% (1302 / 0.0) | bullet |
| [expert] kaltsit | 4 | 75% | 10:41 / 6:14 | 0.0 / - | 8 / 16 / 23 / 26 | 0% | 91% | 78 | 1641 | Mon3tr 29% Mon3tr · 真伤 11% 终结技·kaltsit·熔毁 6% 食腐 5% | 凯尔希 32% 自身回复 19% 结构加固 18% (1068 / 0.0) | bullet |
| [expert] suzuran | 4 | 75% | 9:20 / 3:49 | 0.0 / - | 7 / 16 / 23 / 24 | 17% | 75% | 73 | 1564 | 狐火 16% 藏品 12% Mon3tr 9% 大剑 5% | 自身回复 24% 塞雷娅 20% 凯尔希 16% (680 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 10:08 / 6:26 | 100% | 100% | 1:00 | 0:53 / 2:44 | 2.5 / 60s | 38.0 | 69 | 2 | 0 | 3 | 51% / 48012 | atk_tracer |
| [expert] eyjafjalla | 4 | 0% | 5:06 / 3:56 | 100% | 25% | 1:06 | 0:47 / 4:09 | 0.8 / 61s | 26.6 | 95 | 4 | 0 | 2 | 39% / 9435 | contact_reaper |
| [expert] skadi | 4 | 50% | 8:04 / 3:46 | 100% | 75% | 1:07 | 0:49 / 1:41 | 1.2 / 39s | 25.7 | 98 | 10 | 0 | 3 | 46% / 27276 | boss_carmen |
| [expert] mizuki | 4 | 75% | 10:59 / 9:41 | 100% | 100% | 1:05 | 0:50 / 3:14 | 2.5 / 88s | 82.4 | 71 | 3 | 6 | 4 | 28% / 28897 | corrode |
| [expert] saria | 4 | 100% | 12:18 / 11:15 | 100% | 100% | 1:05 | 0:51 / 2:42 | 2.5 / 84s | 98.8 | 96 | 0 | 29 | 5 | 8% / 6668 | - |
| [expert] kaltsit | 4 | 75% | 10:41 / 6:14 | 100% | 100% | 1:04 | 0:48 / 2:23 | 2.2 / 68s | 62.7 | 106 | 2 | 0 | 3 | 44% / 36045 | contact_reaper |
| [expert] suzuran | 4 | 75% | 9:20 / 3:49 | 100% | 75% | 1:04 | 0:52 / 1:43 | 2.0 / 52s | 43.9 | 75 | 3 | 0 | 3 | 21% / 10320 | contact_tracer |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 3.8 | 0.0% | class 6/4 control 1/1 economy 8/1 general 8/3 heal 2/2 melee 4/0 multi 10/1 shield 2/2 summon 1/0 survival 6/1 weak 2/0 | 0 |
| expert | kaltsit | 4 | 14.5 | 5.7% | class 16/4 control 5/4 economy 17/8 general 40/18 heal 23/9 melee 5/2 multi 8/3 shield 6/1 summon 6/0 survival 21/8 weak 4/1 | 0 |
| expert | mizuki | 4 | 14.0 | 7.5% | class 13/6 control 6/4 economy 13/5 general 46/17 heal 7/3 melee 1/0 multi 8/2 shield 6/3 summon 25/9 survival 19/5 weak 9/2 | 0 |
| expert | saria | 4 | 13.0 | 10.0% | class 9/2 control 4/0 economy 17/5 general 37/19 heal 20/5 melee 8/2 multi 2/0 shield 7/3 summon 2/2 survival 24/8 weak 8/6 | 0 |
| expert | skadi | 4 | 9.8 | 6.0% | class 11/2 control 2/1 economy 6/4 general 29/16 heal 6/1 melee 14/6 multi 6/2 shield 7/3 summon 6/1 survival 8/3 weak 2/0 | 0 |
| expert | suzuran | 4 | 15.8 | 16.7% | class 13/5 control 26/13 economy 18/4 general 43/17 heal 3/1 melee 9/3 multi 6/3 shield 9/5 summon 6/3 survival 24/5 weak 6/4 | 0 |
| expert | wisadel | 4 | 13.2 | 7.6% | class 14/6 control 1/1 economy 16/4 general 44/17 heal 6/1 melee 6/5 multi 21/7 shield 3/1 summon 8/0 survival 17/8 weak 5/3 | 0 |
| 合计 | | | | | class 82/29 control 45/24 economy 95/31 general 247/107 heal 67/22 melee 47/18 multi 61/18 shield 40/18 summon 54/15 survival 119/38 weak 36/16 | |

拿取最多（出现 / 拿取）：《旧高卢地名源流考》 19/8，食腐者手杖 14/6，“荣耀套餐” 6/6，锈蚀刀片 13/6，显圣吊坠 19/5，支援地雷组 9/5，“多功能”发夹 12/5，血魔的银杯 14/5，古旧乐谱残章 9/5，凯旋号角 15/5，损坏的左轮弹巢 7/5，安洁莉娜的创想 9/5

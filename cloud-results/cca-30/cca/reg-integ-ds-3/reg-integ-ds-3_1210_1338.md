# balance reg-integ-ds-3 1210_1338

args: `--preset starts --bot expert --seeds 4 --seed0 13 --jobs 4 --nocache --tag reg-integ-ds-3 --out build/cloud/cca/reg-integ-ds-3 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 13 | 13 | 11 | 97s / 88s / 153s / 55–162s | 88s / 153s | 5.8 / 2.8 | 55% |
| expert | 伊祖米克 | resolve 2 | 2 | 1 | 141s / 141s / 141s / 141–141s | 121s / 121s | 0.0 / 2.0 | 23% |
| expert | 最后的骑士 | knight 1 | 1 | 1 | 74s / 74s / 74s / 74–74s | 74s / 74s | 3.0 / 2.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 圣徒卡门 | 15 | 13 | 51s | 0.53 | 4 | - | - |
| expert | 接潮主教 | 13 | 10 | 72s | 0.17 | 6 | 1.4 | 15% |
| expert | 塑路者 | 12 | 12 | 52s | 0.58 | 8 | - | - |
| expert | 接潮斥亡体 | 10 | 8 | 84s | 0.19 | 6 | - | - |
| expert | 圣徒伊比利亚 | 4 | 4 | 83s | 0.29 | 6 | - | - |
| expert | 接潮蔑死体 | 3 | 2 | 44s | 0.24 | 5 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 2 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 8 | 0.0 / 0.0 / 0.0 / 0 | 11 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 46% | 53% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 10% | 100 / 92 | 98% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | corrode | 第 3 轮 · 收缩 | 否 | 否 | 2 | 6:48 |
| expert | 0 | wound | 第 4 轮 · 稳定 | 否 | 是 | 1 | 11:04 |
| expert | 0 | corrode | 第 3 轮 · 收缩 | 否 | 是 | 1 | 8:00 |
| expert | 0 | atk_tracer | 未缩圈 | 否 | 否 | 1 | 1:16 |
| expert | 0 | contact_nest | 第 4 轮 · 稳定 | 否 | 是 | 1 | 10:18 |
| expert | 0 | contact_reaper | 第 1 轮 · 稳定 | 否 | 否 | 1 | 4:59 |
| expert | 0 | boss_carmen | 第 1 轮 · 稳定 | 否 | 是 | 1 | 4:18 |
| expert | 0 | corrode | 未缩圈 | 否 | 否 | 1 | 1:40 |
| expert | 0 | corrode | 第 3 轮 · 稳定 | 否 | 是 | 1 | 7:52 |
| expert | 0 | corrode | 第 1 轮 · 稳定 | 否 | 是 | 1 | 4:18 |
| expert | 0 | bullet | 第 3 轮 · 稳定 | 否 | 是 | 1 | 11:26 |
| expert | 0 | contact_tracer | 未缩圈 | 否 | 否 | 1 | 1:16 |
| expert | 0 | corrode | 第 1 轮 · 稳定 | 否 | 否 | 1 | 5:11 |
| expert | 0 | wound | 第 4 轮 · 稳定 | 否 | 否 | 1 | 9:56 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 80 / 123 | 149 / 320 | 2 / 10 | 349 / 479 | 37 / 48 |
| expert | 0 | 18 | 8:00–10:00 | 68 / 105 | 36 / 69 | 1 / 10 | 365 / 427 | 30 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 15 | 549 | 0.0 | 1.2 / 0.1% | 0.6 / 1.0% | 0.0 / 0.0% | 0.0 |
| expert | 0 | 胜 | 13 | 789 | 0.4 | 0.3 / 0.2% | 1.9 / 3.3% | 0.0 / 0.0% | 0.5 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 11s / 11s（26/28） | 15 / 65 | 3 | bone/slider/stone ×19；bone/slider ×9 |
| expert | 2 | 25 | 2:45 | 20 | 9s / 8s（25/25） | 12 / 91 | 0 | bone/slider ×16；bone/slider/stone ×9 |
| expert | 3 | 22 | 4:44 | 25 | 10s / 9s（21/22） | 17 / 78 | 1 | bone/offspring/slider/stone ×7；bone/slider/stone ×4；bone/reaper/runner/slider/tracer ×4 |
| expert | 4 | 21 | 5:33 | 36 | 17s / 11s（21/21） | 20 / 77 | 0 | bone/reaper/runner/slider/tracer ×13；bone/offspring/reaper/runner/slider/spitter/tracer ×4；bone/floater/reaper/runner/slider/tracer ×3 |
| expert | 5 | 21 | 6:49 | 38 | 18s / 12s（20/21） | 21 / 119 | 1 | bone/offspring/reaper/runner/slider/spitter/tracer ×7；bone/floater/reaper/runner/slider/tracer ×7；bone/floater/founder/offspring/reaper/runner/slider/spitter/stone ×2 |
| expert | 6 | 13 | 8:21 | 26 | 11s / 8s（13/13） | 21 / 110 | 0 | bone/founder/nest/runner/slider/spitter/stone/tracer ×4；bone/founder/nest/offspring/runner/slider/stone/tracer ×3；bone/floater/founder/nest/runner/slider/stone/tracer ×2 |
| expert | 7 | 8 | 9:11 | 22 | 9s / 7s（7/8） | 16 / 78 | 0 | bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×3；bone/floater/offspring/reaper/runner/slider/spitter/stone ×3；bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×2 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 10:28 / 8:00 | 0.0 / - | 8 / 16 / 23 / 27 | 12% | 100% | 70 | 1788 | 余震 22% 真实 10% 饱和复仇 7% 散射 5% | 自身回复 36% 补给 21% 塞雷娅 12% (620 / 0.0) | bullet |
| [expert] eyjafjalla | 4 | 0% | 5:12 / 1:16 | 0.0 / - | 8 / 17 / 23 / 15 | 56% | 45% | 72 | 749 | 熔岩弹 25% 散射 8% 余震 6% 炮击 6% | 自身回复 49% 拾取 20% 补给 14% (389 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 50% | 8:05 / 1:40 | 0.0 / - | 8 / 17 / 24 / 22 | 24% | 75% | 83 | 1341 | 大剑 36% 拳击 9% 迅捷打击·γ型 6% 跃浪击 4% | 自身回复 37% 补给 18% 拾取 15% (794 / 0.0) | bullet |
| [expert] mizuki | 4 | 75% | 9:27 / 4:18 | 0.0 / - | 8 / 15 / 23 / 24 | 17% | 83% | 75 | 1536 | 触手 16% 伞击 12% 余震 12% 终结技·mizuki·横扫 7% | 水月 59% 自身回复 22% 补给 9% (516 / 0.0) | boss_carmen |
| [expert] saria | 4 | 75% | 11:48 / 11:04 | 0.0 / - | 8 / 14 / 22 / 27 | 22% | 100% | 74 | 1672 | 余震 12% 拳击 7% 剑气 7% 终结技·saria·拳风 6% | 塞雷娅 47% 自身回复 24% 针剂回流 11% (938 / 0.0) | bullet |
| [expert] kaltsit | 4 | 50% | 8:18 / 1:16 | 0.0 / - | 8 / 15 / 22 / 19 | - | 80% | 47 | 1112 | Mon3tr 47% Mon3tr · 真伤 7% 终结技·kaltsit·熔毁 5% Mon3tr · 清创 4% | 凯尔希 44% 自身回复 27% 结构加固 18% (1021 / 0.0) | bullet |
| [expert] suzuran | 4 | 25% | 8:17 / 5:11 | 0.0 / - | 8 / 15 / 22 / 22 | 0% | 83% | 56 | 1364 | 狐火 19% 余震 9% 拳击 8% 狐火点点 8% | 自身回复 33% 塞雷娅 23% 铃兰 11% (952 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 10:28 / 8:00 | 100% | 100% | 0:59 | 0:52 / 3:46 | 2.2 / 53s | 54.8 | 62 | 0 | 0 | 3 | 42% / 41022 | wound |
| [expert] eyjafjalla | 4 | 0% | 5:12 / 1:16 | 75% | 25% | 1:07 | 0:49 / 3:27 | 1.0 / 87s | 32.5 | 100 | 6 | 0 | 2 | 46% / 10813 | contact_reaper |
| [expert] skadi | 4 | 50% | 8:05 / 1:40 | 75% | 75% | 1:01 | 0:55 / 2:41 | 1.5 / 43s | 71.0 | 118 | 8 | 0 | 2 | 53% / 39481 | corrode |
| [expert] mizuki | 4 | 75% | 9:27 / 4:18 | 100% | 75% | 1:02 | 0:55 / 2:07 | 2.0 / 66s | 35.0 | 66 | 2 | 2 | 2 | 32% / 25288 | corrode |
| [expert] saria | 4 | 75% | 11:48 / 11:04 | 100% | 100% | 1:07 | 0:58 / 2:19 | 2.5 / 106s | 72.3 | 81 | 1 | 2 | 4 | 9% / 8503 | bullet |
| [expert] kaltsit | 4 | 50% | 8:18 / 1:16 | 75% | 75% | 1:05 | 0:53 / 2:39 | 1.2 / 78s | 71.4 | 125 | 2 | 0 | 4 | 61% / 27446 | contact_tracer |
| [expert] suzuran | 4 | 25% | 8:17 / 5:11 | 100% | 100% | 0:58 | 0:54 / 4:18 | 1.8 / 54s | 72.7 | 123 | 13 | 8 | 4 | 28% / 15133 | corrode |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 5.0 | 3.8% | class 9/3 control 2/0 economy 2/1 general 15/9 heal 3/0 melee 3/0 multi 10/3 shield 7/2 summon 1/0 survival 7/2 | 0 |
| expert | kaltsit | 4 | 7.0 | 3.2% | class 6/4 control 3/1 economy 5/4 general 17/6 heal 18/7 melee 2/2 multi 1/0 shield 8/1 summon 1/0 survival 7/3 weak 2/0 | 0 |
| expert | mizuki | 4 | 13.5 | 5.5% | class 18/4 control 1/0 economy 22/8 general 50/21 heal 2/0 melee 6/2 multi 2/1 shield 4/2 summon 24/11 survival 12/4 weak 7/1 | 0 |
| expert | saria | 4 | 16.0 | 5.9% | class 12/7 control 4/2 economy 22/5 general 47/22 heal 23/10 melee 4/3 multi 5/1 shield 10/6 summon 5/2 survival 19/6 weak 5/0 | 0 |
| expert | skadi | 4 | 11.5 | 1.9% | class 7/3 control 4/2 economy 13/5 general 39/15 heal 4/0 melee 15/5 multi 3/1 shield 4/2 summon 7/3 survival 17/7 weak 7/3 | 0 |
| expert | suzuran | 4 | 10.2 | 0.0% | class 12/5 control 10/5 economy 15/9 general 15/5 heal 2/1 melee 9/4 multi 3/0 shield 4/1 summon 7/4 survival 9/6 weak 3/1 | 0 |
| expert | wisadel | 4 | 17.0 | 10.2% | class 17/6 control 3/1 economy 23/6 general 53/24 heal 10/3 melee 4/1 multi 25/12 shield 2/1 summon 7/3 survival 21/9 weak 6/2 | 0 |
| 合计 | | | | | class 81/32 control 27/11 economy 102/38 general 236/102 heal 62/21 melee 43/17 multi 49/18 shield 39/15 summon 52/23 survival 92/37 weak 30/7 | |

拿取最多（出现 / 拿取）：赶车夫的长鞭 11/8，“多功能”发夹 13/6，洁白的舞鞋 7/6，皇帝的恩宠 9/5，火油与药膏 5/5，“审判庭之火” 6/4，食腐者手杖 15/4，《旧高卢地名源流考》 10/4，遥乡之引 7/4，苍白花冠 10/4，支援急救包 9/4，被撬开的道具箱 6/4

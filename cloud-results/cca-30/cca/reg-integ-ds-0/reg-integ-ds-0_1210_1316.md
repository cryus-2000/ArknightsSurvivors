# balance reg-integ-ds-0 1210_1316

args: `--preset starts --bot expert --seeds 4 --seed0 1 --jobs 4 --nocache --tag reg-integ-ds-0 --out build/cloud/cca/reg-integ-ds-0 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 15 | 15 | 12 | 102s / 100s / 147s / 42–159s | 100s / 147s | 5.5 / 3.0 | 30% |
| expert | 最后的骑士 | knight 3 | 3 | 3 | 76s / 72s / 94s / 63–94s | 72s / 94s | 3.1 / 2.0 | - |
| expert | 伊祖米克 | resolve 2 | 2 | 1 | 285s / 285s / 285s / 285–285s | 265s / 265s | 0.0 / 1.0 | 88% |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 圣徒卡门 | 24 | 19 | 54s | 0.51 | 6 | - | - |
| expert | 接潮主教 | 13 | 11 | 69s | 0.17 | 6 | 1.3 | 11% |
| expert | 塑路者 | 11 | 11 | 52s | 0.63 | 7 | - | - |
| expert | 接潮斥亡体 | 7 | 5 | 69s | 0.20 | 6 | - | - |
| expert | 接潮蔑死体 | 6 | 6 | 71s | 0.24 | 6 | - | - |
| expert | 圣徒伊比利亚 | 1 | 1 | 74s | 0.31 | 7 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 3 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 11 | 0.0 / 0.0 / 0.0 / 0 | 14 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 57% | 42% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 124 / 97 | 97% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | boss_carmen | 第 1 轮 · 稳定 | 否 | 是 | 4 | 4:35 |
| expert | 0 | shock_paranoia | 第 4 轮 · 稳定 | 否 | 是 | 2 | 10:40 |
| expert | 0 | corrode | 第 3 轮 · 稳定 | 否 | 是 | 1 | 7:18 |
| expert | 0 | wound | 第 3 轮 · 收缩 | 否 | 否 | 1 | 6:53 |
| expert | 0 | atk_reaper | 第 1 轮 · 稳定 | 否 | 否 | 1 | 4:45 |
| expert | 0 | contact_tracer | 第 1 轮 · 稳定 | 否 | 是 | 1 | 3:51 |
| expert | 0 | shock_paranoia | 第 5 轮 · 稳定 | 否 | 是 | 1 | 10:37 |
| expert | 0 | wound | 第 4 轮 · 稳定 | 否 | 是 | 1 | 10:35 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 80 / 120 | 168 / 281 | 3 / 12 | 366 / 478 | 38 / 48 |
| expert | 0 | 20 | 8:00–10:00 | 74 / 120 | 36 / 118 | 1 / 7 | 394 / 478 | 33 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 12 | 438 | 0.0 | 3.7 / 0.9% | 0.8 / 1.2% | 0.0 / 0.0% | 0.1 |
| expert | 0 | 胜 | 16 | 1283 | 0.5 | 1.6 / 0.3% | 2.2 / 2.4% | 0.0 / 0.0% | 0.6 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 13 / 37 | 0 | bone/slider ×23；bone/slider/stone ×5 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 13 / 86 | 0 | bone/slider/stone ×23；bone/slider ×5 |
| expert | 3 | 23 | 4:43 | 24 | 11s / 11s（23/23） | 23 / 92 | 1 | bone/floater/runner/slider ×9；bone/slider/stone ×4；bone/offspring/reaper/runner/slider/spitter/tracer ×3 |
| expert | 4 | 22 | 5:34 | 37 | 16s / 13s（22/22） | 18 / 63 | 0 | bone/offspring/reaper/runner/slider/spitter/tracer ×8；bone/reaper/runner/slider/tracer ×8；bone/floater/reaper/runner/slider/tracer ×6 |
| expert | 5 | 22 | 6:40 | 39 | 15s / 14s（22/22） | 28 / 101 | 0 | bone/floater/reaper/runner/slider/tracer ×8；bone/reaper/runner/slider/tracer ×5；bone/offspring/reaper/runner/slider/spitter/tracer ×3 |
| expert | 6 | 18 | 8:22 | 26 | 13s / 8s（18/18） | 17 / 63 | 0 | bone/founder/nest/runner/slider/spitter/stone/tracer ×5；bone/floater/founder/nest/runner/slider/stone/tracer ×4；bone/founder/nest/offspring/runner/slider/stone/tracer ×4 |
| expert | 7 | 10 | 9:08 | 22 | 12s / 10s（10/10） | 10 / 33 | 0 | bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×4；bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×3；bone/floater/offspring/reaper/runner/slider/spitter/stone ×3 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 10:32 / 7:18 | 0.0 / - | 8 / 16 / 24 / 27 | 33% | 100% | 62 | 1730 | 余震 29% 饱和复仇 10% 散射 7% 爆裂黎明 7% | 自身回复 32% 补给 26% 塞雷娅 10% (595 / 0.0) | bullet |
| [expert] eyjafjalla | 4 | 0% | 6:33 / 3:51 | 0.0 / - | 8 / 16 / 23 / 19 | 40% | 58% | 58 | 1038 | 熔岩弹 18% 散射 9% 火山 8% 真实 6% | 自身回复 41% 拾取 24% 补给 20% (671 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 50% | 9:25 / 4:11 | 0.0 / - | 8 / 15 / 22 / 24 | 25% | 83% | 85 | 1518 | 大剑 29% 迅捷打击·γ型 6% 剑气 6% 跃浪 4% | 自身回复 37% 补给 15% 流明 12% (887 / 0.0) | bullet |
| [expert] mizuki | 4 | 75% | 10:14 / 5:32 | 0.0 / - | 8 / 15 / 22 / 25 | 20% | 75% | 70 | 1595 | 触手 18% 伞击 18% 真实 6% 终结技·mizuki·横扫 6% | 水月 44% 自身回复 16% 塞雷娅 7% (1010 / 0.0) | contact_tracer |
| [expert] saria | 4 | 75% | 10:41 / 5:00 | 0.0 / - | 8 / 14 / 22 / 24 | 3% | 83% | 52 | 1523 | 剑气 11% 拳击 9% 刺剑 8% 锚击 8% | 塞雷娅 59% 自身回复 22% 针剂回流 7% (1518 / 0.0) | bullet |
| [expert] kaltsit | 4 | 100% | 11:11 / 11:03 | 0.0 / - | 8 / 15 / 22 / 28 | 0% | 100% | 79 | 1905 | Mon3tr 25% Mon3tr · 真伤 11% 余震 6% 锯刃 5% | 凯尔希 34% 自身回复 20% 结构加固 19% (1207 / 0.0) | contact_tracer |
| [expert] suzuran | 4 | 50% | 9:34 / 3:40 | 0.0 / - | 8 / 15 / 21 / 22 | 58% | 75% | 79 | 1365 | 狐火 18% 锚击 10% 撼地 9% 剑气 6% | 自身回复 25% 塞雷娅 23% 补给 10% (997 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 10:32 / 7:18 | 100% | 100% | 0:53 | 0:55 / 2:00 | 2.2 / 55s | 33.8 | 59 | 1 | 0 | 3 | 55% / 55995 | shock_paranoia |
| [expert] eyjafjalla | 4 | 0% | 6:33 / 3:51 | 100% | 50% | 1:03 | 0:46 / 2:54 | 1.2 / 49s | 48.4 | 120 | 15 | 0 | 3 | 42% / 15523 | wound |
| [expert] skadi | 4 | 50% | 9:25 / 4:11 | 100% | 75% | 0:59 | 0:50 / 3:40 | 2.0 / 62s | 59.5 | 100 | 5 | 0 | 3 | 49% / 36829 | boss_carmen |
| [expert] mizuki | 4 | 75% | 10:14 / 5:32 | 100% | 100% | 1:03 | 0:49 / 2:28 | 1.5 / 58s | 70.8 | 113 | 4 | 5 | 3 | 41% / 34699 | boss_carmen |
| [expert] saria | 4 | 75% | 10:41 / 5:00 | 100% | 100% | 1:06 | 0:51 / 2:53 | 2.0 / 90s | 120.8 | 135 | 2 | 7 | 4 | 12% / 6800 | boss_carmen |
| [expert] kaltsit | 4 | 100% | 11:11 / 11:03 | 100% | 100% | 1:04 | 0:50 / 3:31 | 2.8 / 57s | 79.1 | 108 | 5 | 0 | 4 | 39% / 45138 | - |
| [expert] suzuran | 4 | 50% | 9:34 / 3:40 | 100% | 75% | 0:55 | 0:47 / 2:10 | 1.5 / 104s | 78.2 | 104 | 4 | 0 | 4 | 25% / 12625 | wound |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 7.5 | 6.6% | class 11/2 economy 11/4 general 24/9 heal 1/1 melee 4/1 multi 18/6 shield 6/2 summon 3/1 survival 9/4 weak 2/0 | 0 |
| expert | kaltsit | 4 | 15.2 | 3.1% | class 19/5 control 2/2 economy 17/7 general 48/21 heal 23/3 melee 8/3 multi 5/1 shield 8/3 summon 6/4 survival 23/11 weak 2/1 | 0 |
| expert | mizuki | 4 | 11.8 | 6.8% | class 17/5 control 2/1 economy 14/4 general 32/14 heal 6/2 melee 7/2 multi 3/1 shield 6/3 summon 27/11 survival 15/4 weak 1/0 | 0 |
| expert | saria | 4 | 11.2 | 3.4% | class 8/5 control 6/4 economy 14/5 general 28/12 heal 20/6 melee 10/1 multi 6/3 shield 1/1 summon 2/1 survival 16/6 weak 4/1 | 0 |
| expert | skadi | 4 | 13.0 | 3.0% | class 13/3 control 1/0 economy 13/5 general 42/19 heal 6/3 melee 21/2 multi 3/3 shield 6/2 summon 7/4 survival 15/6 weak 9/5 | 0 |
| expert | suzuran | 4 | 11.0 | 0.2% | class 10/2 control 13/6 economy 9/6 general 33/14 heal 8/0 melee 11/2 multi 1/1 shield 8/4 summon 6/3 survival 14/4 weak 3/2 | 0 |
| expert | wisadel | 4 | 14.8 | 6.7% | class 10/5 control 3/0 economy 16/7 general 58/24 heal 3/2 melee 8/3 multi 29/11 shield 4/2 summon 7/3 survival 18/1 weak 2/1 | 0 |
| 合计 | | | | | class 88/27 control 27/13 economy 94/38 general 265/113 heal 67/17 melee 69/14 multi 65/26 shield 39/17 summon 58/27 survival 110/36 weak 23/10 | |

拿取最多（出现 / 拿取）：《旧高卢地名源流考》 16/9，洁白的舞鞋 14/8，热水壶 8/7，银餐叉 16/7，摩根队长佳酿 14/7，散轶诗简 10/6，万能钥匙 9/5，衍生者终端-超级改 18/5，锈蚀刀片 14/5，胎生百合 6/5，苍白花冠 12/5，显圣吊坠 17/4

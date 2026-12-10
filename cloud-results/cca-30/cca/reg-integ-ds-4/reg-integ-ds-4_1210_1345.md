# balance reg-integ-ds-4 1210_1345

args: `--preset starts --bot expert --seeds 4 --seed0 17 --jobs 4 --nocache --tag reg-integ-ds-4 --out build/cloud/cca/reg-integ-ds-4 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 20 | 20 | 17 | 97s / 93s / 129s / 43–233s | 93s / 129s | 6.0 / 3.0 | 25% |
| expert | 最后的骑士 | knight 2 | 2 | 2 | 75s / 75s / 92s / 58–92s | 75s / 92s | 4.5 / 2.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 塑路者 | 22 | 22 | 54s | 0.53 | 6 | - | - |
| expert | 圣徒卡门 | 14 | 12 | 54s | 0.47 | 6 | - | - |
| expert | 接潮主教 | 10 | 8 | 62s | 0.18 | 8 | 1.3 | 14% |
| expert | 圣徒伊比利亚 | 6 | 6 | 48s | 0.39 | 6 | - | - |
| expert | 接潮斥亡体 | 6 | 5 | 61s | 0.18 | 7 | - | - |
| expert | 接潮蔑死体 | 4 | 3 | 62s | 0.17 | 8 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 1 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 8 | 0.0 / 0.0 / 0.0 / 0 | 10 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 67% | 32% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 103 / 89 | 99% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | corrode | 第 2 轮 · 稳定 | 否 | 是 | 2 | 9:56 |
| expert | 0 | corrode | 第 3 轮 · 收缩 | 否 | 是 | 1 | 8:20 |
| expert | 0 | shock_paranoia | 第 4 轮 · 稳定 | 否 | 是 | 1 | 10:45 |
| expert | 0 | contact_tracer | 第 2 轮 · 预告 | 否 | 否 | 1 | 5:42 |
| expert | 0 | nest | 第 1 轮 · 稳定 | 否 | 是 | 1 | 5:02 |
| expert | 0 | corrode | 第 5 轮 · 稳定 | 否 | 是 | 1 | 10:41 |
| expert | 0 | boss_carmen | 第 1 轮 · 稳定 | 否 | 是 | 1 | 5:05 |
| expert | 0 | dark | 第 2 轮 · 预告 | 否 | 否 | 1 | 5:20 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 85 / 116 | 194 / 320 | 3 / 12 | 395 / 468 | 40 / 48 |
| expert | 0 | 23 | 8:00–10:00 | 69 / 102 | 29 / 71 | 2 / 10 | 382 / 431 | 35 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 9 | 1091 | 0.3 | 4.7 / 0.4% | 1.2 / 2.4% | 0.0 / 0.0% | 0.4 |
| expert | 0 | 胜 | 19 | 804 | 0.5 | 1.3 / 0.1% | 2.1 / 3.0% | 0.0 / 0.0% | 0.4 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 11s / 11s（28/28） | 13 / 38 | 0 | bone/slider/stone ×16；bone/slider ×12 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 18 / 98 | 0 | bone/slider ×16；bone/slider/stone ×12 |
| expert | 3 | 26 | 4:46 | 24 | 11s / 10s（26/26） | 21 / 117 | 1 | bone/offspring/reaper/runner/slider/spitter/tracer ×5；bone/offspring/slider/stone ×5；bone/slider/stone ×5 |
| expert | 4 | 24 | 5:35 | 37 | 16s / 13s（24/24） | 22 / 126 | 0 | bone/reaper/runner/slider/tracer ×9；bone/floater/reaper/runner/slider/tracer ×9；bone/offspring/reaper/runner/slider/spitter/tracer ×5 |
| expert | 5 | 23 | 6:33 | 38 | 15s / 12s（23/23） | 23 / 106 | 1 | bone/offspring/reaper/runner/slider/spitter/tracer ×6；bone/floater/reaper/runner/slider/tracer ×5；bone/founder/nest/offspring/runner/slider/stone/tracer ×4 |
| expert | 6 | 20 | 7:58 | 27 | 9s / 9s（20/20） | 25 / 124 | 0 | bone/floater/founder/nest/runner/slider/stone/tracer ×9；bone/founder/nest/runner/slider/spitter/stone/tracer ×6；bone/founder/nest/offspring/runner/slider/stone/tracer ×5 |
| expert | 7 | 19 | 9:06 | 22 | 10s / 9s（19/19） | 26 / 104 | 0 | bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×11；bone/floater/offspring/reaper/runner/slider/spitter/stone ×4；bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×4 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 10:37 / 8:20 | 0.0 / - | 8 / 15 / 22 / 27 | 27% | 100% | 64 | 1765 | 余震 29% 饱和复仇 10% 散射 7% 爆裂黎明 6% | 自身回复 24% 补给 18% 凯尔希 16% (981 / 0.0) | bullet |
| [expert] eyjafjalla | 4 | 50% | 9:55 / 5:42 | 0.0 / - | 8 / 15 / 23 / 25 | 12% | 83% | 56 | 1662 | 熔岩弹 11% 余震 11% 散射 8% 真实 7% | 自身回复 28% 塞雷娅 16% 拾取 12% (1061 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 25% | 8:40 / 5:02 | 0.0 / - | 8 / 14 / 23 / 23 | 29% | 75% | 84 | 1414 | 大剑 22% 散射 7% 真实 6% 余震 5% | 自身回复 38% 流明 22% 拾取 13% (654 / 0.0) | bullet |
| [expert] mizuki | 4 | 75% | 9:26 / 5:05 | 0.0 / - | 8 / 15 / 23 / 25 | 7% | 83% | 74 | 1588 | 触手 20% 伞击 17% 熔岩弹 8% 真实 7% | 水月 54% 自身回复 20% 补给 8% (516 / 0.0) | contact_tracer |
| [expert] saria | 4 | 75% | 12:03 / 11:39 | 0.0 / - | 8 / 14 / 22 / 27 | 6% | 100% | 59 | 1718 | Mon3tr 21% Mon3tr · 真伤 9% 终结技·saria·拳风 7% 拳击 7% | 塞雷娅 43% 自身回复 16% 凯尔希 11% (1677 / 0.0) | bullet |
| [expert] kaltsit | 4 | 100% | 12:05 / 10:47 | 0.0 / - | 8 / 16 / 23 / 28 | 0% | 100% | 96 | 1926 | Mon3tr 21% Mon3tr · 真伤 11% 终结技·kaltsit·熔毁 5% 余震 4% | 凯尔希 28% 自身回复 21% 结构加固 14% (733 / 0.0) | contact_tracer |
| [expert] suzuran | 4 | 75% | 9:54 / 5:20 | 0.0 / - | 8 / 16 / 23 / 25 | 0% | 83% | 75 | 1656 | 藏品 13% 狐火 12% 大剑 7% 锯刃 5% | 塞雷娅 26% 自身回复 24% 补给 14% (830 / 0.0) | bullet |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 75% | 10:37 / 8:20 | 100% | 100% | 0:59 | 0:49 / 3:10 | 2.0 / 65s | 47.7 | 96 | 2 | 0 | 3 | 53% / 57377 | corrode |
| [expert] eyjafjalla | 4 | 50% | 9:55 / 5:42 | 100% | 100% | 1:05 | 0:49 / 3:18 | 1.8 / 47s | 70.5 | 116 | 16 | 0 | 4 | 27% / 23456 | shock_paranoia |
| [expert] skadi | 4 | 25% | 8:40 / 5:02 | 100% | 100% | 1:01 | 0:54 / 4:31 | 1.5 / 54s | 40.8 | 90 | 8 | 0 | 2 | 40% / 27011 | corrode |
| [expert] mizuki | 4 | 75% | 9:26 / 5:05 | 100% | 100% | 1:02 | 0:50 / 2:48 | 2.0 / 52s | 40.1 | 66 | 2 | 0 | 3 | 41% / 34900 | boss_carmen |
| [expert] saria | 4 | 75% | 12:03 / 11:39 | 100% | 100% | 1:07 | 0:54 / 2:14 | 2.8 / 99s | 144.2 | 130 | 6 | 41 | 5 | 9% / 8289 | corrode |
| [expert] kaltsit | 4 | 100% | 12:05 / 10:47 | 100% | 100% | 1:04 | 0:52 / 3:13 | 2.2 / 54s | 42.7 | 59 | 0 | 0 | 4 | 35% / 35012 | - |
| [expert] suzuran | 4 | 75% | 9:54 / 5:20 | 100% | 100% | 0:55 | 0:49 / 2:26 | 1.8 / 44s | 62.0 | 98 | 5 | 2 | 4 | 16% / 11552 | dark |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 10.2 | 10.0% | class 17/4 control 4/2 economy 15/3 general 25/8 heal 3/1 melee 4/1 multi 21/10 shield 6/6 summon 3/3 survival 15/3 weak 2/0 | 0 |
| expert | kaltsit | 4 | 17.5 | 5.4% | class 22/3 control 7/4 economy 22/11 general 68/27 heal 21/9 melee 15/2 multi 3/1 shield 8/5 summon 6/1 survival 25/6 weak 3/1 | 0 |
| expert | mizuki | 4 | 14.0 | 8.7% | class 11/3 control 3/1 economy 16/6 general 44/18 heal 3/1 melee 7/1 multi 12/5 shield 3/2 summon 25/11 survival 19/6 weak 3/2 | 0 |
| expert | saria | 4 | 15.2 | 7.7% | class 17/5 control 4/2 economy 11/6 general 40/17 heal 22/8 melee 9/3 multi 10/5 shield 11/4 summon 2/1 survival 23/9 weak 1/1 | 0 |
| expert | skadi | 4 | 11.0 | 7.0% | class 19/6 control 1/0 economy 13/6 general 36/12 heal 4/0 melee 19/9 multi 5/2 shield 4/2 summon 5/3 survival 15/4 weak 2/0 | 0 |
| expert | suzuran | 4 | 13.5 | 16.3% | class 17/2 control 21/12 economy 15/3 general 46/25 heal 5/2 melee 6/2 multi 1/0 shield 9/3 summon 7/4 survival 10/1 weak 1/0 | 0 |
| expert | wisadel | 4 | 12.8 | 4.1% | class 12/9 control 5/4 economy 6/2 general 41/17 heal 9/2 melee 4/3 multi 13/2 shield 8/6 summon 7/3 survival 6/2 weak 2/1 | 0 |
| 合计 | | | | | class 115/32 control 45/25 economy 98/37 general 300/124 heal 67/23 melee 64/21 multi 65/25 shield 49/28 summon 55/26 survival 113/31 weak 14/5 | |

拿取最多（出现 / 拿取）：“多功能”发夹 14/12，《旧高卢地名源流考》 19/9，银餐叉 15/7，贵族刺剑 11/7，安洁莉娜的创想 12/7，显圣吊坠 22/6，衍生者终端-超级改 16/6，教堂救济餐券 11/6，悬丝傀儡 8/6，遥乡之引 7/5，损坏的左轮弹巢 6/5，食腐者手杖 12/5

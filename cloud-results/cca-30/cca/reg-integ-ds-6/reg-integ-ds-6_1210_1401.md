# balance reg-integ-ds-6 1210_1401

args: `--preset starts --bot expert --seeds 4 --seed0 25 --jobs 4 --nocache --tag reg-integ-ds-6 --out build/cloud/cca/reg-integ-ds-6 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 15 | 15 | 14 | 114s / 89s / 148s / 66–389s | 89s / 148s | 6.1 / 3.0 | 40% |
| expert | 最后的骑士 | knight 5 | 5 | 3 | 59s / 60s / 62s / 55–62s | 60s / 62s | 2.7 / 1.6 | 34% |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 塑路者 | 20 | 20 | 56s | 0.61 | 7 | - | - |
| expert | 圣徒卡门 | 14 | 12 | 53s | 0.48 | 6 | - | - |
| expert | 接潮主教 | 9 | 7 | 72s | 0.20 | 6 | 1.0 | 11% |
| expert | 圣徒伊比利亚 | 8 | 8 | 54s | 0.38 | 7 | - | - |
| expert | 接潮蔑死体 | 5 | 3 | 98s | 0.23 | 8 | - | - |
| expert | 接潮斥亡体 | 4 | 4 | 64s | 0.20 | 6 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.1 / 0.0 / 0.0 / 4 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 11 | 0.0 / 0.0 / 0.0 / 0 | 14 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 60% | 39% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 105 / 88 | 98% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | boss_carmen | 第 1 轮 · 稳定 | 否 | 是 | 1 | 4:01 |
| expert | 0 | corrode | 第 4 轮 · 稳定 | 否 | 是 | 1 | 10:44 |
| expert | 0 | bullet | 第 3 轮 · 收缩 | 否 | 是 | 1 | 7:19 |
| expert | 0 | corrode | 第 3 轮 · 预告 | 否 | 否 | 1 | 6:37 |
| expert | 0 | bullet | 第 4 轮 · 稳定 | 否 | 是 | 1 | 10:13 |
| expert | 0 | contact_reaper | 第 2 轮 · 稳定 | 否 | 否 | 1 | 6:07 |
| expert | 0 | boss_knight_boss | 第 5 轮 · 稳定 | 否 | 是 | 1 | 11:11 |
| expert | 0 | contact_founder | 第 2 轮 · 稳定 | 否 | 否 | 1 | 6:20 |
| expert | 0 | wound | 第 2 轮 · 稳定 | 否 | 否 | 1 | 9:51 |
| expert | 0 | shock_founder | 第 3 轮 · 稳定 | 否 | 否 | 1 | 8:57 |
| expert | 0 | corrode | 第 1 轮 · 稳定 | 否 | 是 | 1 | 5:04 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 88 / 120 | 165 / 320 | 2 / 8 | 384 / 488 | 39 / 48 |
| expert | 0 | 22 | 8:00–10:00 | 69 / 94 | 38 / 120 | 1 / 8 | 385 / 444 | 31 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 11 | 587 | 0.0 | 0.8 / 1.0% | 0.4 / 0.5% | 0.0 / 0.0% | 0.1 |
| expert | 0 | 胜 | 17 | 1007 | 0.4 | 5.1 / 0.4% | 2.2 / 2.8% | 0.0 / 0.0% | 0.5 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 12s / 12s（28/28） | 9 / 39 | 0 | bone/slider/stone ×15；bone/slider ×13 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 8s（28/28） | 13 / 44 | 0 | bone/slider ×15；bone/slider/stone ×13 |
| expert | 3 | 26 | 4:45 | 24 | 11s / 10s（26/26） | 18 / 73 | 0 | bone/slider/stone ×6；bone/floater/runner/slider ×6；bone/reaper/runner/slider/tracer ×4 |
| expert | 4 | 26 | 5:35 | 37 | 15s / 12s（25/26） | 18 / 73 | 0 | bone/reaper/runner/slider/tracer ×12；bone/floater/reaper/runner/slider/tracer ×7；bone/offspring/reaper/runner/slider/spitter/tracer ×6 |
| expert | 5 | 23 | 6:40 | 39 | 15s / 13s（22/23） | 33 / 146 | 2 | bone/offspring/reaper/runner/slider/spitter/tracer ×7；bone/floater/reaper/runner/slider/tracer ×5；bone/reaper/runner/slider/tracer ×5 |
| expert | 6 | 19 | 8:12 | 26 | 10s / 9s（19/19） | 21 / 75 | 0 | bone/founder/nest/offspring/runner/slider/stone/tracer ×6；bone/founder/nest/runner/slider/spitter/stone/tracer ×5；bone/floater/founder/nest/runner/slider/stone/tracer ×4 |
| expert | 7 | 13 | 9:06 | 22 | 9s / 9s（13/13） | 37 / 139 | 0 | bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×6；bone/floater/offspring/reaper/runner/slider/spitter/stone ×5；bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×2 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 9:20 / 4:01 | 0.0 / - | 8 / 16 / 23 / 24 | 24% | 75% | 66 | 1544 | 余震 20% 真实 14% 饱和复仇 9% Mon3tr 5% | 补给 30% 自身回复 28% 凯尔希 15% (761 / 0.0) | contact_tracer |
| [expert] eyjafjalla | 4 | 0% | 7:34 / 6:07 | 0.0 / - | 8 / 16 / 23 / 22 | 58% | 83% | 56 | 1287 | 熔岩弹 11% 散射 10% 余震 9% Mon3tr 7% | 自身回复 38% 拾取 20% 补给 19% (663 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 75% | 11:27 / 11:11 | 0.0 / - | 8 / 15 / 23 / 28 | 0% | 100% | 87 | 1897 | 大剑 28% 剑气 7% 真实 7% 迅捷打击·γ型 6% | 自身回复 33% 拾取 16% 塞雷娅 12% (998 / 0.0) | bullet |
| [expert] mizuki | 4 | 75% | 10:28 / 6:20 | 0.0 / - | 8 / 15 / 22 / 25 | 0% | 91% | 75 | 1602 | 触手 16% 伞击 15% 狐火 6% 余震 5% | 水月 50% 自身回复 20% 塞雷娅 8% (923 / 0.0) | contact_tracer |
| [expert] saria | 4 | 75% | 12:25 / 9:51 | 0.0 / - | 8 / 14 / 22 / 26 | 0% | 100% | 46 | 1612 | 拳击 10% 剑气 9% 钩索 8% 终结技·saria·拳风 7% | 塞雷娅 36% 自身回复 22% 针剂回流 8% (1604 / 0.0) | bullet |
| [expert] kaltsit | 4 | 75% | 10:41 / 8:57 | 0.0 / - | 8 / 16 / 23 / 27 | 0% | 100% | 71 | 1867 | Mon3tr 21% 余震 12% Mon3tr · 真伤 8% 提喻 4% | 凯尔希 34% 自身回复 19% 结构加固 18% (921 / 0.0) | contact_tracer |
| [expert] suzuran | 4 | 75% | 9:33 / 5:04 | 0.0 / - | 8 / 16 / 22 / 24 | 4% | 75% | 74 | 1588 | 狐火 17% 藏品 11% 刺剑 6% 剑气 6% | 自身回复 27% 补给 16% 拾取 12% (928 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 9:20 / 4:01 | 100% | 75% | 1:05 | 0:48 / 4:25 | 1.8 / 63s | 42.6 | 87 | 5 | 0 | 3 | 40% / 29625 | corrode |
| [expert] eyjafjalla | 4 | 0% | 7:34 / 6:07 | 100% | 100% | 1:05 | 0:49 / 3:44 | 1.2 / 52s | 37.0 | 102 | 6 | 0 | 4 | 24% / 14949 | bullet |
| [expert] skadi | 4 | 75% | 11:27 / 11:11 | 100% | 100% | 1:04 | 0:48 / 3:27 | 2.2 / 58s | 58.7 | 88 | 4 | 0 | 4 | 47% / 47938 | boss_knight_boss |
| [expert] mizuki | 4 | 75% | 10:28 / 6:20 | 100% | 100% | 1:05 | 0:52 / 3:25 | 2.0 / 80s | 66.7 | 88 | 2 | 0 | 4 | 35% / 26932 | contact_founder |
| [expert] saria | 4 | 75% | 12:25 / 9:51 | 100% | 100% | 1:11 | 0:58 / 2:44 | 1.8 / 92s | 113.2 | 124 | 2 | 8 | 5 | 12% / 9408 | wound |
| [expert] kaltsit | 4 | 75% | 10:41 / 8:57 | 100% | 100% | 1:06 | 0:54 / 3:06 | 2.8 / 50s | 77.9 | 91 | 3 | 0 | 3 | 32% / 34073 | shock_founder |
| [expert] suzuran | 4 | 75% | 9:33 / 5:04 | 100% | 100% | 1:05 | 0:48 / 4:10 | 1.8 / 58s | 63.5 | 106 | 3 | 6 | 3 | 23% / 12535 | corrode |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 9.0 | 4.3% | class 9/6 control 3/1 economy 17/3 general 20/10 heal 3/1 melee 8/4 multi 15/3 shield 2/2 summon 4/1 survival 11/4 weak 1/1 | 0 |
| expert | kaltsit | 4 | 15.2 | 3.0% | class 14/3 control 8/3 economy 19/8 general 58/19 heal 23/6 melee 8/1 multi 8/1 shield 4/2 summon 5/3 survival 26/14 weak 7/1 | 0 |
| expert | mizuki | 4 | 12.5 | 7.3% | class 16/6 control 3/1 economy 14/6 general 43/15 heal 6/2 melee 5/2 multi 4/2 shield 5/4 summon 24/8 survival 13/3 weak 4/1 | 0 |
| expert | saria | 4 | 11.0 | 0.7% | class 15/4 control 2/1 economy 14/5 general 27/9 heal 24/10 melee 5/1 multi 3/1 shield 3/3 summon 6/4 survival 13/4 weak 3/2 | 0 |
| expert | skadi | 4 | 15.5 | 7.5% | class 15/2 control 7/1 economy 18/6 general 46/23 heal 2/2 melee 35/11 multi 9/4 shield 6/2 summon 4/2 survival 23/5 weak 10/4 | 0 |
| expert | suzuran | 4 | 15.8 | 12.3% | class 24/5 control 21/13 economy 20/7 general 44/17 heal 3/2 melee 11/2 multi 7/2 shield 11/5 summon 7/3 survival 28/7 weak 4/0 | 0 |
| expert | wisadel | 4 | 16.0 | 15.6% | class 20/5 control 2/1 economy 17/4 general 42/19 heal 3/1 melee 10/4 multi 26/10 shield 7/6 summon 7/5 survival 17/7 weak 2/2 | 0 |
| 合计 | | | | | class 113/31 control 46/21 economy 119/39 general 280/112 heal 64/24 melee 82/25 multi 72/23 shield 38/24 summon 57/26 survival 131/44 weak 31/11 | |

拿取最多（出现 / 拿取）：“多功能”发夹 17/9，血魔的银杯 15/8，显圣吊坠 24/7，药枚 10/7，锈蚀刀片 21/6，漆黑的舞鞋 16/6，凯旋号角 15/5，“苦痛的快乐” 5/5，衍生者终端-超级改 15/5，皇帝的恩宠 24/5，遥乡之引 6/5，洁白的舞鞋 18/5

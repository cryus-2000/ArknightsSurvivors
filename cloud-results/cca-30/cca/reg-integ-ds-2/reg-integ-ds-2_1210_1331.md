# balance reg-integ-ds-2 1210_1331

args: `--preset starts --bot expert --seeds 4 --seed0 9 --jobs 4 --nocache --tag reg-integ-ds-2 --out build/cloud/cca/reg-integ-ds-2 --extra=--maxt=1000 --theme=deep_sea --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | 偏执泡影 | standard 14 | 14 | 13 | 81s / 82s / 103s / 54–116s | 82s / 103s | 8.7 / 3.0 | 41% |
| expert | 最后的骑士 | knight 2 | 2 | 2 | 70s / 70s / 73s / 67–73s | 70s / 73s | 4.3 / 2.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | 塑路者 | 17 | 16 | 61s | 0.58 | 7 | - | - |
| expert | 圣徒卡门 | 16 | 13 | 61s | 0.47 | 6 | - | - |
| expert | 接潮主教 | 14 | 10 | 76s | 0.17 | 8 | 1.4 | 15% |
| expert | 接潮蔑死体 | 8 | 6 | 48s | 0.20 | 6 | - | - |
| expert | 接潮斥亡体 | 6 | 4 | 84s | 0.18 | 9 | - | - |
| expert | 圣徒伊比利亚 | 3 | 2 | 64s | 0.28 | 8 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 1 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 8 | 0.0 / 0.0 / 0.0 / 0 | 9 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 53% | 46% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 120 / 118 | 97% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | corrode | 第 3 轮 · 预告 | 否 | 是 | 2 | 8:31 |
| expert | 0 | boss_carmen | 第 1 轮 · 稳定 | 否 | 是 | 1 | 4:19 |
| expert | 0 | wound | 第 3 轮 · 预告 | 否 | 是 | 1 | 7:15 |
| expert | 0 | contact_tracer | 第 1 轮 · 稳定 | 否 | 否 | 1 | 3:16 |
| expert | 0 | contact_tracer | 第 1 轮 · 稳定 | 否 | 是 | 1 | 3:56 |
| expert | 0 | corrode | 第 1 轮 · 稳定 | 否 | 是 | 1 | 3:42 |
| expert | 0 | wound | 第 3 轮 · 收缩 | 否 | 是 | 1 | 9:00 |
| expert | 0 | wound | 第 1 轮 · 稳定 | 否 | 是 | 1 | 9:10 |
| expert | 0 | wound | 第 4 轮 · 稳定 | 否 | 否 | 1 | 9:04 |
| expert | 0 | boss_iberia | 第 3 轮 · 稳定 | 否 | 是 | 1 | 7:09 |
| expert | 0 | corrode | 第 5 轮 · 稳定 | 否 | 是 | 1 | 10:41 |
| expert | 0 | contact_tracer | 第 2 轮 · 预告 | 否 | 否 | 1 | 5:12 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 81 / 120 | 145 / 332 | 2 / 8 | 374 / 463 | 38 / 48 |
| expert | 0 | 20 | 8:00–10:00 | 69 / 108 | 39 / 92 | 1 / 8 | 381 / 460 | 31 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 13 | 663 | 0.0 | 3.0 / 0.6% | 0.5 / 0.7% | 0.0 / 0.0% | 0.0 |
| expert | 0 | 胜 | 15 | 963 | 0.4 | 3.2 / 0.3% | 1.8 / 2.7% | 0.0 / 0.0% | 0.5 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 11 / 76 | 0 | bone/slider/stone ×17；bone/slider ×11 |
| expert | 2 | 28 | 2:45 | 20 | 10s / 10s（28/28） | 15 / 71 | 0 | bone/slider ×17；bone/slider/stone ×11 |
| expert | 3 | 23 | 4:45 | 24 | 12s / 11s（23/23） | 13 / 63 | 1 | bone/floater/reaper/runner/slider/tracer ×7；bone/slider/stone ×6；bone/offspring/slider/stone ×4 |
| expert | 4 | 22 | 5:35 | 37 | 14s / 13s（22/22） | 19 / 138 | 0 | bone/offspring/reaper/runner/slider/spitter/tracer ×10；bone/reaper/runner/slider/tracer ×7；bone/floater/reaper/runner/slider/tracer ×5 |
| expert | 5 | 22 | 6:37 | 39 | 20s / 13s（22/22） | 25 / 110 | 2 | bone/floater/reaper/runner/slider/tracer ×7；bone/offspring/reaper/runner/slider/spitter/tracer ×6；bone/floater/founder/nest/runner/slider/stone/tracer ×4 |
| expert | 6 | 16 | 8:13 | 26 | 10s / 9s（16/16） | 26 / 69 | 0 | bone/founder/nest/offspring/runner/slider/stone/tracer ×5；bone/founder/nest/runner/slider/spitter/stone/tracer ×5；bone/floater/founder/nest/runner/slider/stone/tracer ×4 |
| expert | 7 | 10 | 9:01 | 22 | 10s / 8s（9/10） | 38 / 134 | 1 | bone/floater/offspring/reaper/runner/slider/spitter/stone ×4；bone/floater/founder/nest/reaper/runner/slider/spitter/stone ×3；bone/floater/founder/nest/reaper/runner/slider/stone/tracer ×3 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 25% | 8:17 / 4:19 | 0.0 / - | 8 / 15 / 22 / 22 | 36% | 75% | 47 | 1280 | 余震 25% 饱和复仇 9% 散射 6% 锯刃 5% | 自身回复 40% 补给 29% 拾取 12% (533 / 0.0) | contact_tracer |
| [expert] eyjafjalla | 4 | 25% | 6:27 / 3:16 | 0.0 / - | 8 / 14 / 22 / 18 | 52% | 58% | 49 | 952 | 熔岩弹 19% 锚击 9% 散射 8% 撼地 4% | 自身回复 35% 补给 17% 拾取 15% (905 / 0.0) | contact_tracer |
| [expert] skadi | 4 | 100% | 11:12 / 11:06 | 0.0 / - | 8 / 16 / 23 / 28 | 0% | 100% | 76 | 1923 | 大剑 25% 真实 10% 迅捷打击·γ型 6% 剑气 5% | 自身回复 34% 补给 22% 拾取 15% (1043 / 0.0) | bullet |
| [expert] mizuki | 4 | 75% | 9:27 / 3:42 | 0.0 / - | 8 / 16 / 23 / 24 | 21% | 75% | 94 | 1511 | 触手 21% 伞击 13% 余震 7% 终结技·mizuki·横扫 6% | 水月 54% 自身回复 20% 补给 7% (552 / 0.0) | contact_tracer |
| [expert] saria | 4 | 50% | 10:05 / 9:00 | 0.0 / - | 8 / 15 / 21 / 25 | 17% | 100% | 48 | 1523 | 终结技·saria·拳风 9% 剑气 6% 拳击 6% 余震 6% | 塞雷娅 47% 自身回复 17% 针剂回流 11% (1130 / 0.0) | boss_carmen |
| [expert] kaltsit | 4 | 75% | 10:42 / 9:04 | 0.0 / - | 8 / 15 / 24 / 28 | 3% | 100% | 66 | 1862 | Mon3tr 30% 散射 10% Mon3tr · 真伤 9% 余震 6% | 凯尔希 33% 自身回复 17% 结构加固 15% (770 / 0.0) | contact_tracer |
| [expert] suzuran | 4 | 25% | 8:44 / 5:12 | 0.0 / - | 8 / 16 / 22 / 22 | 44% | 91% | 60 | 1439 | 狐火 16% 大剑 6% 锚击 6% 狐火点点 5% | 自身回复 28% 补给 14% 铃兰 13% (900 / 0.0) | contact_tracer |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 25% | 8:17 / 4:19 | 100% | 75% | 1:02 | 0:44 / 2:51 | 1.2 / 76s | 31.2 | 71 | 4 | 0 | 3 | 49% / 31462 | boss_carmen |
| [expert] eyjafjalla | 4 | 25% | 6:27 / 3:16 | 75% | 50% | 1:05 | 0:47 / 4:25 | 1.0 / 91s | 76.1 | 132 | 10 | 0 | 3 | 36% / 16499 | contact_tracer |
| [expert] skadi | 4 | 100% | 11:12 / 11:06 | 100% | 100% | 1:02 | 0:54 / 3:45 | 2.8 / 55s | 42.2 | 94 | 4 | 0 | 3 | 42% / 47812 | - |
| [expert] mizuki | 4 | 75% | 9:27 / 3:42 | 100% | 75% | 1:01 | 0:53 / 3:15 | 1.8 / 74s | 61.6 | 66 | 2 | 4 | 3 | 37% / 32736 | corrode |
| [expert] saria | 4 | 50% | 10:05 / 9:00 | 100% | 100% | 1:05 | 0:49 / 4:36 | 1.8 / 102s | 122.2 | 109 | 9 | 38 | 4 | 9% / 7261 | wound |
| [expert] kaltsit | 4 | 75% | 10:42 / 9:04 | 100% | 100% | 1:05 | 0:50 / 4:02 | 2.8 / 45s | 58.4 | 74 | 0 | 0 | 3 | 42% / 47790 | wound |
| [expert] suzuran | 4 | 25% | 8:44 / 5:12 | 100% | 100% | 0:59 | 0:42 / 2:31 | 1.5 / 50s | 61.1 | 110 | 6 | 0 | 5 | 21% / 12447 | corrode |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 7.8 | 0.1% | class 11/4 economy 7/4 general 20/11 heal 2/2 melee 2/1 multi 16/5 shield 3/2 summon 3/1 survival 7/1 weak 2/0 | 0 |
| expert | kaltsit | 4 | 14.2 | 5.8% | class 15/2 control 4/0 economy 9/4 general 57/24 heal 23/9 melee 5/1 multi 7/3 shield 8/4 summon 8/3 survival 16/5 weak 2/2 | 0 |
| expert | mizuki | 4 | 13.5 | 5.9% | class 18/7 control 4/2 economy 10/5 general 33/17 heal 3/0 melee 4/1 multi 4/1 shield 6/2 summon 17/12 survival 19/7 weak 3/0 | 0 |
| expert | saria | 4 | 11.0 | 6.1% | class 23/7 control 5/2 economy 12/4 general 28/12 heal 19/4 melee 6/2 multi 5/1 shield 8/4 summon 5/4 survival 9/4 weak 3/0 | 0 |
| expert | skadi | 4 | 18.0 | 11.0% | class 16/4 control 4/3 economy 24/7 general 57/25 heal 5/1 melee 19/10 multi 5/2 shield 9/4 summon 9/3 survival 35/8 weak 10/5 | 0 |
| expert | suzuran | 4 | 11.8 | 0.0% | class 14/3 control 16/8 economy 15/5 general 43/18 heal 8/2 melee 3/0 multi 4/2 shield 5/2 summon 3/0 survival 11/4 weak 6/3 | 0 |
| expert | wisadel | 4 | 10.0 | 0.8% | class 9/3 control 3/2 economy 12/8 general 23/9 heal 4/1 melee 4/1 multi 18/4 shield 4/3 summon 1/1 survival 13/7 weak 3/1 | 0 |
| 合计 | | | | | class 106/30 control 36/17 economy 89/37 general 261/116 heal 64/19 melee 43/16 multi 59/18 shield 43/21 summon 46/24 survival 110/36 weak 29/11 | |

拿取最多（出现 / 拿取）：《旧高卢地名源流考》 19/8，银餐叉 15/6，“多功能”发夹 13/6，王庭盟约 4/6，海程 9/6，安洁莉娜的创想 10/6，穿甲弹 8/5，衍生者终端-超级改 14/5，夜阳草 10/5，三钥协定 7/5，遥乡之引 5/5，食腐者手杖 13/5

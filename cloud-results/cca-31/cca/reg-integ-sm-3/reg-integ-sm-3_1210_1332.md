# balance reg-integ-sm-3 1210_1332

args: `--preset starts --bot expert --seeds 4 --seed0 13 --jobs 4 --nocache --tag reg-integ-sm-3 --out build/cloud/cca/reg-integ-sm-3 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 17 | 17 | 17 | 114s / 85s / 238s / 45–265s | 85s / 238s | 2.6 / 3.0 | - |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | shaman | 10 | 10 | 68s | 0.37 | 9 | - | - |
| expert | wanderer | 10 | 8 | 58s | 0.15 | 10 | - | - |
| expert | shaman2 | 10 | 10 | 48s | 0.24 | 9 | - | - |
| expert | vine | 10 | 8 | 63s | 0.47 | 6 | - | - |
| expert | blade | 8 | 8 | 67s | 0.34 | 9 | - | - |
| expert | vine2 | 5 | 3 | 59s | 0.16 | 10 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 8 | 0.0 / 0.0 / 0.0 / 0 | 8 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 60% | 39% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 58 / 37 | 100% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 是 | 2 | 7:39 |
| expert | 0 | contact_breaker | 第 0 轮 · 收缩 | 否 | 否 | 1 | 9:28 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 否 | 1 | 9:12 |
| expert | 0 | bullet | 第 0 轮 · 稳定 | 否 | 是 | 1 | 4:48 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:38 |
| expert | 0 | contact_rockback | 第 0 轮 · 预告 | 否 | 否 | 1 | 6:55 |
| expert | 0 | shock_breaker | 第 0 轮 · 预告 | 否 | 否 | 1 | 8:33 |
| expert | 0 | contact_hound | 第 0 轮 · 预告 | 否 | 否 | 1 | 9:21 |
| expert | 0 | contact_husk | 第 0 轮 · 收缩 | 否 | 是 | 1 | 7:08 |
| expert | 0 | shock_breaker | 第 0 轮 · 稳定 | 否 | 是 | 1 | 3:53 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 85 / 139 | 120 / 221 | 3 / 10 | 372 / 527 | 41 / 48 |
| expert | 0 | 22 | 8:00–10:00 | 75 / 139 | 24 / 89 | 1 / 7 | 372 / 522 | 33 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 11 | 27 | 0.0 | 3.7 / 3.3% | 0.5 / 1.1% | 2.6 / 5.5% | 0.3 |
| expert | 0 | 胜 | 17 | 29 | 0.0 | 0.3 / 0.4% | 1.6 / 3.0% | 1.3 / 4.2% | 0.1 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 8 / 34 | 0 | husk/uterer/uterer2 ×20；drone/husk/mhshep ×8 |
| expert | 2 | 28 | 2:45 | 20 | 8s / 9s（28/28） | 2 / 23 | 0 | drone/husk/mhshep ×20；husk/uterer/uterer2 ×8 |
| expert | 3 | 26 | 4:56 | 24 | 11s / 9s（26/26） | 14 / 103 | 0 | breaker/caster/drone/husk/icebug ×6；caster/husk/snsbr ×5；breaker/drone/husk/icebug/snsbr ×5 |
| expert | 4 | 25 | 5:46 | 37 | 14s / 12s（25/25） | 4 / 38 | 0 | breaker/caster/drone/husk/icebug ×10；drone/husk/rockback/snmage/uterer ×6；breaker/drone/husk/icebug/snsbr ×6 |
| expert | 5 | 25 | 6:47 | 39 | 15s / 13s（25/25） | 13 / 47 | 0 | breaker/drone/husk/icebug/snsbr ×6；breaker/caster/drone/husk/icebug ×6；caster/drone/hound/husk/icebug/uterer ×5 |
| expert | 6 | 20 | 8:14 | 26 | 10s / 9s（20/20） | 21 / 126 | 0 | breaker/drone/husk/icebug/rockback/snmage/uterer ×8；caster/drone/hound/husk/icebug/uterer ×8；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×3 |
| expert | 7 | 14 | 9:12 | 22 | 16s / 10s（11/14） | 30 / 163 | 3 | breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×9；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×5 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 9:40 / 7:04 | 0.0 / - | 8 / 17 / 23 / 25 | 32% | 91% | 50 | 1820 | 余震 23% 真实 11% 散射 7% 饱和复仇 6% | 自身回复 42% 补给 24% 拾取 15% (551 / 0.0) | contact_hound |
| [expert] eyjafjalla | 4 | 50% | 9:29 / 4:48 | 0.0 / - | 8 / 16 / 22 / 23 | 15% | 75% | 50 | 1652 | 熔岩弹 13% 真实 10% 狐火 9% 拳击 5% | 自身回复 33% 塞雷娅 16% 拾取 15% (603 / 0.0) | contact_hound |
| [expert] skadi | 4 | 50% | 10:20 / 6:55 | 0.0 / - | 8 / 16 / 22 / 24 | 19% | 91% | 50 | 1647 | 大剑 29% 真实 9% Mon3tr 5% 剑气 5% | 自身回复 38% 补给 31% 拾取 10% (250 / 0.0) | shock_breaker |
| [expert] mizuki | 4 | 75% | 11:41 / 8:15 | 0.0 / - | 8 / 15 / 20 / 25 | 32% | 100% | 50 | 1781 | 伞击 20% 触手 18% Mon3tr 12% 钩索 5% | 水月 49% 自身回复 14% 藏品 8% (796 / 0.0) | contact_hound |
| [expert] saria | 4 | 100% | 11:05 / 10:45 | 0.0 / - | 8 / 15 / 21 / 26 | 0% | 100% | 50 | 1952 | 拳击 8% 食腐 7% 剑气 7% 熔岩弹 6% | 塞雷娅 48% 自身回复 19% 补给 15% (557 / 0.0) | contact_hound |
| [expert] kaltsit | 4 | 50% | 10:28 / 8:33 | 0.0 / - | 8 / 16 / 22 / 26 | - | 100% | 50 | 1917 | Mon3tr 23% 锚击 9% Mon3tr · 真伤 8% 撼地 7% | 凯尔希 24% 自身回复 19% 藏品 14% (1172 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 50% | 8:27 / 3:53 | 0.0 / - | 8 / 16 / 22 / 21 | 34% | 66% | 50 | 1448 | 狐火 16% 藏品 9% 狐火点点 6% 锯刃 5% | 自身回复 29% 补给 18% 塞雷娅 15% (233 / 0.0) | contact_hound |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 9:40 / 7:04 | 100% | 100% | 1:01 | 0:46 / 2:41 | 1.8 / 50s | 2.0 | 56 | 18 | 0 | 3 | 43% / 34821 | contact_breaker |
| [expert] eyjafjalla | 4 | 50% | 9:29 / 4:48 | 100% | 75% | 0:59 | 0:53 / 3:00 | 1.5 / 50s | 3.1 | 70 | 6 | 0 | 7 | 27% / 18235 | bullet |
| [expert] skadi | 4 | 50% | 10:20 / 6:55 | 100% | 100% | 1:01 | 0:45 / 2:50 | 1.5 / 74s | 1.6 | 33 | 3 | 0 | 4 | 45% / 28898 | contact_rockback |
| [expert] mizuki | 4 | 75% | 11:41 / 8:15 | 100% | 100% | 1:05 | 0:48 / 4:03 | 1.8 / 103s | 4.0 | 74 | 2 | 0 | 5 | 43% / 30035 | contact_hound |
| [expert] saria | 4 | 100% | 11:05 / 10:45 | 100% | 100% | 1:02 | 0:48 / 3:11 | 2.0 / 83s | 1.8 | 48 | 1 | 0 | 8 | 10% / 9324 | - |
| [expert] kaltsit | 4 | 50% | 10:28 / 8:33 | 100% | 100% | 1:03 | 0:49 / 3:20 | 2.0 / 48s | 5.0 | 123 | 4 | 0 | 4 | 35% / 30780 | shock_breaker |
| [expert] suzuran | 4 | 50% | 8:27 / 3:53 | 100% | 75% | 1:03 | 0:49 / 4:06 | 1.2 / 53s | 1.3 | 37 | 2 | 0 | 6 | 23% / 9874 | contact_husk |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 9.8 | 10.6% | class 8/2 control 4/2 economy 10/3 general 27/9 melee 9/2 multi 17/13 shield 3/3 summon 1/0 survival 7/2 weak 4/3 | 0 |
| expert | kaltsit | 4 | 10.2 | 4.9% | class 20/7 control 6/3 economy 9/2 general 22/14 heal 21/6 melee 7/0 multi 2/0 shield 3/2 summon 1/1 survival 6/5 weak 1/1 | 0 |
| expert | mizuki | 4 | 6.8 | 3.1% | class 6/1 control 5/1 economy 5/2 general 17/6 heal 1/0 melee 7/1 multi 2/0 shield 4/2 summon 16/9 survival 7/4 weak 4/1 | 0 |
| expert | saria | 4 | 11.0 | 7.6% | class 14/5 control 1/1 economy 10/2 general 25/15 heal 20/7 melee 6/4 multi 5/0 shield 5/2 summon 3/1 survival 10/5 weak 10/2 | 0 |
| expert | skadi | 4 | 7.5 | 10.3% | class 9/2 control 3/3 economy 2/0 general 27/10 heal 2/1 melee 32/7 multi 3/1 shield 4/2 survival 9/4 weak 3/0 | 0 |
| expert | suzuran | 4 | 6.0 | 9.2% | class 11/0 control 13/10 economy 7/1 general 16/6 melee 3/0 multi 2/1 shield 4/3 summon 1/0 survival 4/2 weak 3/1 | 0 |
| expert | wisadel | 4 | 10.0 | 11.8% | class 13/4 control 2/1 economy 11/7 general 21/7 heal 2/1 melee 10/3 multi 23/10 shield 5/4 summon 3/2 survival 4/1 weak 4/0 | 0 |
| 合计 | | | | | class 81/21 control 34/21 economy 54/17 general 155/67 heal 46/15 melee 74/17 multi 54/25 shield 28/18 summon 25/13 survival 47/23 weak 29/8 | |

拿取最多（出现 / 拿取）：御2 14/10，银餐叉 20/9，损坏的左轮弹巢 8/8，《旧高卢地名源流考》 14/8，凯旋号角 15/7，“小格兰法洛” 7/6，食腐者手杖 15/6，显圣吊坠 16/5，赤金的远征 10/5，红色蝴蝶结 11/5，神音海螺 10/5，生命之水 7/5

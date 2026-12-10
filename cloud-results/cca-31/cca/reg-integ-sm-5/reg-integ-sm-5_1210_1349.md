# balance reg-integ-sm-5 1210_1349

args: `--preset starts --bot expert --seeds 4 --seed0 21 --jobs 4 --nocache --tag reg-integ-sm-5 --out build/cloud/cca/reg-integ-sm-5 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 15 | 15 | 14 | 103s / 81s / 140s / 57–247s | 81s / 140s | 2.5 / 2.7 | 99% |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | wanderer | 12 | 7 | 71s | 0.12 | 13 | - | - |
| expert | shaman | 12 | 12 | 84s | 0.35 | 11 | - | - |
| expert | vine | 10 | 8 | 73s | 0.35 | 5 | - | - |
| expert | vine2 | 7 | 6 | 60s | 0.17 | 11 | - | - |
| expert | shaman2 | 6 | 6 | 60s | 0.19 | 15 | - | - |
| expert | blade | 6 | 6 | 84s | 0.32 | 11 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 5 | 0.0 / 0.0 / 0.0 / 0 | 5 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 50% | 50% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 60 / 52 | 100% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 否 | 4 | 8:37 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 是 | 3 | 8:03 |
| expert | 0 | contact_drone | 第 0 轮 · 稳定 | 否 | 是 | 1 | 4:40 |
| expert | 0 | bullet | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:41 |
| expert | 0 | boss_wanderer | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:35 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 否 | 1 | 9:03 |
| expert | 0 | contact_breaker | 第 0 轮 · 预告 | 否 | 是 | 1 | 7:03 |
| expert | 0 | contact_rockback | 第 0 轮 · 预告 | 否 | 否 | 1 | 5:22 |
| expert | 0 | contact_husk | 第 0 轮 · 预告 | 否 | 否 | 1 | 8:30 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 88 / 122 | 114 / 218 | 3 / 10 | 366 / 483 | 39 / 48 |
| expert | 0 | 20 | 8:00–10:00 | 80 / 109 | 43 / 105 | 1 / 5 | 382 / 483 | 35 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 14 | 30 | 0.0 | 2.4 / 3.3% | 0.9 / 1.1% | 1.6 / 4.0% | 0.3 |
| expert | 0 | 胜 | 14 | 25 | 0.1 | 0.4 / 0.4% | 1.1 / 4.0% | 1.0 / 2.1% | 0.1 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 5 / 31 | 0 | husk/uterer/uterer2 ×16；drone/husk/mhshep ×12 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 7 / 73 | 0 | drone/husk/mhshep ×16；husk/uterer/uterer2 ×12 |
| expert | 3 | 25 | 5:05 | 24 | 11s / 10s（25/25） | 22 / 150 | 2 | drone/husk/rockback/snmage/uterer ×6；breaker/drone/husk/icebug/snsbr ×6；caster/husk/snsbr ×4 |
| expert | 4 | 23 | 5:54 | 38 | 17s / 13s（23/23） | 15 / 93 | 0 | breaker/caster/drone/husk/icebug ×10；breaker/drone/husk/icebug/snsbr ×6；drone/husk/rockback/snmage/uterer ×5 |
| expert | 5 | 22 | 7:06 | 39 | 21s / 15s（21/22） | 25 / 160 | 1 | breaker/drone/husk/icebug/rockback/snmage/uterer ×6；drone/husk/rockback/snmage/uterer ×5；caster/drone/hound/husk/icebug/uterer ×4 |
| expert | 6 | 16 | 8:20 | 26 | 11s / 9s（16/16） | 6 / 51 | 1 | caster/drone/hound/husk/icebug/uterer ×9；breaker/drone/husk/icebug/rockback/snmage/uterer ×3；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×2 |
| expert | 7 | 7 | 9:10 | 22 | 9s / 8s（7/7） | 37 / 151 | 1 | breaker/caster/drone/hound/husk/icebug/rockback/uterer ×4；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×3 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 9:43 / 7:04 | 0.0 / - | 8 / 16 / 22 / 24 | 48% | 91% | 50 | 1766 | 余震 24% 真实 12% 饱和复仇 7% 散射 7% | 自身回复 31% 补给 17% 塞雷娅 15% (556 / 0.0) | contact_hound |
| [expert] eyjafjalla | 4 | 50% | 8:50 / 4:40 | 0.0 / - | 8 / 15 / 22 / 22 | 11% | 75% | 50 | 1473 | 熔岩弹 16% 狐火 9% 大剑 7% 火山 5% | 自身回复 32% 塞雷娅 19% 藏品 12% (597 / 0.0) | shock_breaker |
| [expert] skadi | 4 | 50% | 9:30 / 6:52 | 0.0 / - | 8 / 15 / 22 / 24 | 18% | 91% | 50 | 1615 | 大剑 24% 真实 11% Mon3tr 5% 剑气 5% | 自身回复 25% 补给 21% 藏品 20% (533 / 0.0) | contact_hound |
| [expert] mizuki | 4 | 50% | 9:48 / 7:01 | 0.0 / - | 8 / 15 / 21 / 24 | 50% | 91% | 50 | 1663 | 伞击 16% 触手 15% Mon3tr 12% 大剑 7% | 水月 52% 自身回复 19% 塞雷娅 6% (565 / 0.0) | contact_hound |
| [expert] saria | 4 | 100% | 11:25 / 11:03 | 0.0 / - | 8 / 14 / 20 / 25 | 0% | 100% | 50 | 1757 | 终结技·saria·拳风 9% 拳击 7% 剑气 7% 食腐 7% | 塞雷娅 42% 自身回复 31% 针剂回流 10% (389 / 0.0) | contact_hound |
| [expert] kaltsit | 4 | 50% | 10:35 / 7:03 | 0.0 / - | 8 / 16 / 22 / 24 | 96% | 91% | 50 | 1743 | Mon3tr 31% Mon3tr · 真伤 10% 终结技·kaltsit·熔毁 6% 食腐 4% | 自身回复 30% 凯尔希 23% 补给 14% (714 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 0% | 8:18 / 5:22 | 0.0 / - | 8 / 15 / 21 / 22 | 99% | 83% | 50 | 1502 | 狐火 14% 藏品 10% 狐火点点 7% 终结技·suzuran·斩痕 6% | 流明 28% 自身回复 23% 补给 14% (538 / 0.0) | contact_hound |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 50% | 9:43 / 7:04 | 100% | 100% | 1:02 | 0:45 / 3:10 | 1.5 / 43s | 2.5 | 65 | 8 | 0 | 6 | 44% / 34282 | contact_hound |
| [expert] eyjafjalla | 4 | 50% | 8:50 / 4:40 | 100% | 75% | 1:00 | 0:51 / 3:28 | 1.2 / 81s | 3.0 | 63 | 8 | 0 | 7 | 35% / 20686 | bullet |
| [expert] skadi | 4 | 50% | 9:30 / 6:52 | 100% | 100% | 1:03 | 0:46 / 4:41 | 1.5 / 83s | 2.4 | 64 | 10 | 0 | 4 | 37% / 25283 | boss_wanderer |
| [expert] mizuki | 4 | 50% | 9:48 / 7:01 | 100% | 100% | 1:03 | 0:49 / 3:50 | 1.8 / 92s | 3.5 | 73 | 0 | 0 | 6 | 34% / 24920 | contact_hound |
| [expert] saria | 4 | 100% | 11:25 / 11:03 | 100% | 100% | 1:02 | 0:47 / 3:25 | 1.8 / 126s | 1.5 | 34 | 0 | 0 | 10 | 9% / 6567 | - |
| [expert] kaltsit | 4 | 50% | 10:35 / 7:03 | 100% | 100% | 1:04 | 0:50 / 3:36 | 1.8 / 67s | 4.7 | 81 | 2 | 0 | 5 | 46% / 31669 | contact_breaker |
| [expert] suzuran | 4 | 0% | 8:18 / 5:22 | 100% | 100% | 0:59 | 0:51 / 3:06 | 1.8 / 64s | 2.7 | 78 | 5 | 0 | 6 | 22% / 10525 | contact_hound |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 7.0 | 5.2% | class 18/4 control 4/2 economy 4/1 general 11/5 heal 2/1 melee 7/1 multi 23/8 shield 3/0 summon 2/1 survival 8/5 weak 2/0 | 0 |
| expert | kaltsit | 4 | 10.5 | 8.0% | class 23/12 control 3/2 economy 5/3 general 18/5 heal 23/11 melee 11/2 multi 5/2 shield 5/1 summon 4/2 survival 9/1 weak 1/1 | 0 |
| expert | mizuki | 4 | 8.8 | 2.8% | class 11/3 economy 13/1 general 26/13 melee 12/3 multi 2/1 shield 4/0 summon 18/11 survival 5/2 weak 5/1 | 0 |
| expert | saria | 4 | 7.5 | 7.6% | class 8/1 control 2/1 economy 4/0 general 22/9 heal 25/11 melee 6/2 multi 2/1 shield 5/1 summon 3/2 survival 7/2 weak 1/0 | 0 |
| expert | skadi | 4 | 6.5 | 11.6% | class 8/4 economy 10/0 general 27/7 melee 25/9 multi 4/2 shield 2/1 summon 3/1 survival 6/2 weak 3/0 | 0 |
| expert | suzuran | 4 | 5.8 | 11.1% | class 9/5 control 10/5 economy 7/0 general 14/6 heal 2/1 melee 5/3 multi 3/0 shield 1/1 summon 2/1 survival 4/1 weak 5/0 | 0 |
| expert | wisadel | 4 | 8.5 | 12.4% | class 10/2 control 2/1 economy 8/3 general 21/7 heal 2/1 melee 7/4 multi 25/10 shield 4/2 summon 3/3 survival 2/0 weak 4/1 | 0 |
| 合计 | | | | | class 87/31 control 21/11 economy 51/8 general 139/52 heal 54/25 melee 73/24 multi 64/24 shield 24/6 summon 35/21 survival 41/13 weak 21/3 | |

拿取最多（出现 / 拿取）：演出用香水 18/10，银餐叉 19/8，苍白花冠 15/8，食腐者手杖 21/7，洁白的舞鞋 16/7，炸裂之手 8/7，锈蚀刀片 17/6，散轶诗简 17/6，贵族刺剑 14/5，“国王的水晶” 8/5，悬丝傀儡 7/5，漆黑的舞鞋 12/5

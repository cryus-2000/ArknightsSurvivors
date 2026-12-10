# balance reg-integ-sm-6 1210_1358

args: `--preset starts --bot expert --seeds 4 --seed0 25 --jobs 4 --nocache --tag reg-integ-sm-6 --out build/cloud/cca/reg-integ-sm-6 --extra=--maxt=1000 --theme=sami --meta=0`

### 最终 Boss（按类型；上面的「终局」列是四种混算）

| 机器人 | 最终 Boss | 结局 | 出场 | 击杀 | 用时 均 / 中 / P90 / 最短–最长（出现起算） | 中 / P90（可受伤起算） | 阶段护盾秒 / 过卡点数 均 | 未击杀时剩余血量 |
|---|---|---|---|---|---|---|---|---|
| expert | will | standard 15 | 15 | 14 | 129s / 106s / 223s / 54–388s | 106s / 223s | 2.6 / 2.8 | 100% |

### 中期 Boss（按类型）

| 机器人 | 中期 Boss | 出场 | 击杀 | 用时中位 | on_boss 中位 | 周围敌人 均 | 慌乱次数 均 | 慌乱期间掉血 均 |
|---|---|---|---|---|---|---|---|---|
| expert | vine | 12 | 9 | 89s | 0.32 | 4 | - | - |
| expert | shaman | 10 | 10 | 57s | 0.42 | 9 | - | - |
| expert | wanderer | 10 | 5 | 72s | 0.15 | 10 | - | - |
| expert | shaman2 | 8 | 8 | 58s | 0.22 | 10 | - | - |
| expert | vine2 | 7 | 5 | 44s | 0.23 | 6 | - | - |
| expert | blade | 6 | 6 | 86s | 0.30 | 10 | - | - |

### 控制（按来源，每局平均）

| 机器人 | 难度 | 局数 | 奠基者 冻结次 / 秒 / 挣脱 / 减速秒 | 漂移体 冻结次 / 秒 / 挣脱 / 减速秒 | Boss 冻结次 / 秒 / 挣脱 / 减速秒 | 其他 冻结次 / 秒 / 挣脱 / 减速秒 | 任何减速秒 |
|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 0 | 0.0 / 0.0 / 0.0 / 7 | 0.0 / 0.0 / 0.0 / 0 | 7 |

### 胜负构成（超时 = 满血 Boss 未打完，照算失败，死因统计不含）

| 机器人 | 难度 | 局数 | 胜 | 死亡 | 超时（满血 Boss 未打完） | 超时时 Boss 剩余血 均 |
|---|---|---|---|---|---|---|
| expert | 0 | 28 | 50% | 50% | 0% (0) | - |

### 难度 / 缩圈 / 同屏峰值

#### 前 3 分钟

| 机器人 | 难度 | 局数 | 3:00 前死亡 | 前 3 分钟承伤 均 / 中 | 3:00 时生命 |
|---|---|---|---|---|---|
| expert | 0 | 28 | 0% | 43 / 32 | 100% |

#### 死因 × 缩圈阶段 × Boss 在场（失败的局）

| 机器人 | 难度 | 死因 | 缩圈（第几轮 · 阶段） | 圈外 | Boss 在场 | 局数 | 平均死亡时间 |
|---|---|---|---|---|---|---|---|
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 是 | 4 | 7:45 |
| expert | 0 | contact_hound | 第 0 轮 · 稳定 | 否 | 否 | 3 | 8:20 |
| expert | 0 | contact_hound | 第 0 轮 · 收缩 | 否 | 是 | 2 | 7:25 |
| expert | 0 | contact_drone | 第 0 轮 · 收缩 | 否 | 是 | 1 | 7:09 |
| expert | 0 | contact_hound | 第 0 轮 · 预告 | 否 | 否 | 1 | 9:01 |
| expert | 0 | contact_rockback | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:13 |
| expert | 0 | boss_wanderer | 第 0 轮 · 稳定 | 否 | 是 | 1 | 7:15 |
| expert | 0 | contact_husk | 第 0 轮 · 收缩 | 否 | 否 | 1 | 6:59 |

#### 同屏数量峰值（每局峰值的 平均 / 最大）

| 机器人 | 难度 | 局数 | 范围 | 敌人 | 敌方弹幕（含抛射） | 我方子弹 | 特效 | 飘字 |
|---|---|---|---|---|---|---|---|---|
| expert | 0 | 28 | 全程 | 82 / 100 | 111 / 172 | 2 / 8 | 369 / 461 | 38 / 48 |
| expert | 0 | 18 | 8:00–10:00 | 72 / 91 | 36 / 106 | 1 / 5 | 352 / 436 | 33 / 48 |

### 2 秒上限 / Boss 保护 / 单次上限触发（--telemetry=full）

| 机器人 | 难度 | 结果 | 局数 | 受击笔数 均 | 全免(截到0)笔数 均 | 任意2秒上限 触发笔数 / 截掉量占比 | Boss保护 触发笔数 / 占比 | 单次上限 触发笔数 / 占比 | 截掉一半以上笔数 均 |
|---|---|---|---|---|---|---|---|---|---|
| expert | 0 | 失败 | 14 | 23 | 0.0 | 1.6 / 1.9% | 1.0 / 2.7% | 1.1 / 2.4% | 0.1 |
| expert | 0 | 胜 | 14 | 32 | 0.0 | 0.1 / 0.1% | 1.4 / 3.1% | 0.8 / 1.5% | 0.0 |

### 大群（按第几次）

| 机器人 | 第几次 | 出现 | 时间 | 数量 | 清 80% 用时 均 / 中（清完/出现） | 20 秒内掉血 均 / 最大 | 30 秒内死亡 | 编成 |
|---|---|---|---|---|---|---|---|---|
| expert | 1 | 28 | 1:15 | 15 | 10s / 10s（28/28） | 2 / 34 | 0 | husk/uterer/uterer2 ×19；drone/husk/mhshep ×9 |
| expert | 2 | 28 | 2:45 | 20 | 9s / 9s（28/28） | 4 / 39 | 0 | drone/husk/mhshep ×19；husk/uterer/uterer2 ×9 |
| expert | 3 | 25 | 4:58 | 24 | 11s / 10s（25/25） | 13 / 130 | 0 | breaker/drone/husk/icebug/snsbr ×7；drone/husk/rockback/snmage/uterer ×5；caster/husk/snsbr ×5 |
| expert | 4 | 25 | 5:48 | 37 | 13s / 12s（25/25） | 18 / 79 | 0 | drone/husk/rockback/snmage/uterer ×11；breaker/drone/husk/icebug/snsbr ×7；breaker/caster/drone/husk/icebug ×5 |
| expert | 5 | 22 | 6:49 | 39 | 14s / 13s（21/22） | 32 / 174 | 1 | caster/drone/hound/husk/icebug/uterer ×7；breaker/caster/drone/husk/icebug ×4；drone/husk/rockback/snmage/uterer ×4 |
| expert | 6 | 16 | 8:22 | 25 | 11s / 10s（16/16） | 13 / 66 | 0 | caster/drone/hound/husk/icebug/uterer ×6；breaker/drone/husk/icebug/rockback/snmage/uterer ×5；breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×3 |
| expert | 7 | 9 | 9:09 | 22 | 12s / 12s（8/9） | 42 / 135 | 1 | breaker/drone/hound/husk/icebug/rockback/snmage/uterer ×7；breaker/caster/drone/hound/husk/icebug/rockback/uterer ×2 |

| 编队 | n | 胜率 | 存活(均/最短) | 托底(次/首次) | Lv 2:00/5:00/8:00/末 | 终Boss剩余 | 精二占比 | 灯火 | 击杀 | 主要伤害来源 | 治疗来源(总量/无人机Lv) | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 0% | 7:32 / 6:49 | 0.0 / - | 8 / 15 / 21 / 20 | 90% | 66% | 50 | 1302 | 余震 29% 饱和复仇 9% 散射 9% 炮击 5% | 自身回复 28% 藏品 18% 补给 16% (453 / 0.0) | contact_hound |
| [expert] eyjafjalla | 4 | 75% | 11:37 / 7:42 | 0.0 / - | 8 / 16 / 22 / 26 | 36% | 100% | 50 | 1885 | 余震 15% Mon3tr 10% 真实 10% 熔岩弹 8% | 自身回复 32% 补给 18% 凯尔希 14% (715 / 0.0) | contact_hound |
| [expert] skadi | 4 | 75% | 12:09 / 10:03 | 0.0 / - | 8 / 16 / 22 / 26 | 33% | 100% | 50 | 1978 | 大剑 28% 真实 8% 散射 6% 剑气 4% | 补给 39% 自身回复 22% 拾取 12% (731 / 0.0) | contact_hound |
| [expert] mizuki | 4 | 50% | 9:45 / 6:44 | 0.0 / - | 8 / 15 / 21 / 24 | 33% | 83% | 50 | 1636 | 伞击 17% 触手 15% 终结技·mizuki·横扫 8% 散射 6% | 水月 62% 自身回复 17% 补给 7% (683 / 0.0) | contact_hound |
| [expert] saria | 4 | 75% | 10:32 / 7:13 | 0.0 / - | 8 / 14 / 21 / 24 | 22% | 100% | 50 | 1639 | 熔岩弹 7% 锚击 6% 剑气 6% 拳击 6% | 塞雷娅 44% 自身回复 26% 针剂回流 11% (296 / 0.0) | contact_rockback |
| [expert] kaltsit | 4 | 50% | 9:29 / 7:07 | 0.0 / - | 8 / 15 / 22 / 24 | 79% | 91% | 50 | 1637 | Mon3tr 32% Mon3tr · 真伤 10% 终结技·kaltsit·熔毁 6% 伞击 5% | 凯尔希 23% 水月 22% 自身回复 19% (612 / 0.0) | contact_hound |
| [expert] suzuran | 4 | 25% | 8:35 / 6:59 | 0.0 / - | 8 / 16 / 22 / 22 | 35% | 100% | 50 | 1605 | 狐火 9% 藏品 7% 散射 5% 刺剑 5% | 补给 34% 自身回复 26% 铃兰 20% (457 / 0.0) | shock_breaker |

### 机器人指标（docs/29）

| 机器人 · 开局 | n | 胜率 | 存活 均/最短 | 3:30 存活 | 5:00 存活 | 首次招募 | 首次精一 / 精二 | 中期 Boss 击杀数 / 平均用时 | 受击/分 | 承伤/分 | 低血(<35%)秒 | 熄灯秒 | 静止% | 开局干员 伤害占比 / 每分钟 | 主要死因 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [expert] wisadel | 4 | 0% | 7:32 / 6:49 | 100% | 100% | 1:03 | 0:46 / 4:16 | 1.0 / 63s | 2.6 | 67 | 8 | 0 | 5 | 55% / 27192 | contact_hound |
| [expert] eyjafjalla | 4 | 75% | 11:37 / 7:42 | 100% | 100% | 1:07 | 0:49 / 4:09 | 1.8 / 68s | 3.0 | 58 | 3 | 0 | 6 | 19% / 14271 | contact_hound |
| [expert] skadi | 4 | 75% | 12:09 / 10:03 | 100% | 100% | 1:02 | 0:46 / 2:52 | 2.0 / 73s | 2.3 | 61 | 6 | 0 | 4 | 44% / 37887 | contact_hound |
| [expert] mizuki | 4 | 50% | 9:45 / 6:44 | 100% | 100% | 1:02 | 0:49 / 3:36 | 1.5 / 80s | 4.2 | 85 | 2 | 0 | 6 | 37% / 26224 | contact_hound |
| [expert] saria | 4 | 75% | 10:32 / 7:13 | 100% | 100% | 1:08 | 0:48 / 4:05 | 1.5 / 101s | 1.5 | 32 | 0 | 0 | 8 | 7% / 5350 | contact_rockback |
| [expert] kaltsit | 4 | 50% | 9:29 / 7:07 | 100% | 100% | 1:04 | 0:47 / 3:46 | 1.5 / 71s | 3.7 | 72 | 2 | 0 | 5 | 46% / 35073 | contact_hound |
| [expert] suzuran | 4 | 25% | 8:35 / 6:59 | 100% | 100% | 1:05 | 0:45 / 2:41 | 1.5 / 43s | 1.8 | 63 | 7 | 0 | 5 | 12% / 8100 | boss_wanderer |

### 藏品（docs/35）

| 机器人 | 开局 | 局数 | 平均藏品数 | 藏品直接伤害 | 各流派 出现 / 拿取 | 无效拿取 |
|---|---|---|---|---|---|---|
| expert | eyjafjalla | 4 | 8.5 | 10.6% | class 5/1 economy 6/1 general 31/12 heal 4/0 melee 11/4 multi 27/10 shield 1/0 summon 1/0 survival 12/4 weak 5/2 | 0 |
| expert | kaltsit | 4 | 6.5 | 4.3% | class 10/3 control 2/1 economy 7/2 general 18/9 heal 22/7 melee 4/1 multi 3/1 shield 2/1 summon 1/0 survival 6/1 weak 3/0 | 0 |
| expert | mizuki | 4 | 6.2 | 4.1% | class 10/1 control 1/0 economy 4/1 general 23/6 heal 3/2 melee 6/2 multi 2/0 summon 22/10 survival 7/1 weak 4/2 | 0 |
| expert | saria | 4 | 6.5 | 11.4% | class 13/5 control 1/1 economy 3/0 general 17/7 heal 18/7 melee 6/1 multi 7/1 shield 4/2 summon 1/1 survival 6/0 weak 1/1 | 0 |
| expert | skadi | 4 | 10.0 | 8.6% | class 11/4 control 2/0 economy 7/2 general 37/15 heal 4/1 melee 34/14 multi 6/0 shield 2/1 summon 3/2 survival 9/1 weak 1/0 | 0 |
| expert | suzuran | 4 | 6.5 | 8.3% | class 5/3 control 9/2 economy 7/3 general 23/9 heal 4/2 melee 8/1 multi 3/2 shield 1/0 summon 2/1 survival 5/2 weak 2/1 | 0 |
| expert | wisadel | 4 | 7.0 | 5.1% | class 9/2 control 2/2 economy 4/3 general 14/6 heal 2/0 melee 6/2 multi 20/8 shield 4/3 summon 1/0 survival 6/2 weak 3/0 | 0 |
| 合计 | | | | | class 63/19 control 17/6 economy 38/12 general 163/64 heal 57/19 melee 75/25 multi 68/22 shield 14/7 summon 31/14 survival 51/11 weak 19/6 | |

拿取最多（出现 / 拿取）：银餐叉 21/10，演出用香水 22/9，教堂救济餐券 12/7，苍白花冠 17/7，洁白的舞鞋 17/6，皇帝的恩宠 14/5，老近卫军之锋 9/5，恐鱼干 12/5，锈蚀刀片 21/5，扣挠之手 8/5，阿卡胡拉饭碗 8/5，Miss.Christine摸摸券 10/4

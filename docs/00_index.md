# 00 · 文档索引

> **11-30 全领域规范整理**（用户：「把项目所有规范整理一遍，不要的全部删掉」）：**[规范总目录 spec/README](spec/README.md)**——15 张规格卡、每张一句话、删除汇总、待定结果；删除细目见 [spec/deleted_log](spec/deleted_log.md)。
> **动手前先读 [spec/](spec/) 里对应的规格卡**：一页一张、只写现行口径、每条带来源；与来源文档冲突时以规格卡为准。
> 11-26 重建本索引时删了 220 篇过期文档；11-30 又删 17、420 并删了 22 / 23 / 27 / 29 / 41 / 98 的过期小节（清单见 spec/README §2）。

## 规矩

- **规格卡优先**：现行口径只写在 `docs/spec/`；用户定了新口径，定的会话改对应规格卡那一行（写日期和出处），不在别的文档另写一份。规格卡之间不重复，要引用就链过去。
- **已删的文档**：一次性报告 / 审片 / 实测、被取代的、Codex 单、10–11 月未采纳的方案已 `git rm`（11-18 删过一批，11-26 又删 220 篇）。代码注释里按号引用的旧篇（如 `docs/101`、`docs/319`）**按号用 `git log --all -- 'docs/<号>*'` 找**，再 `git show <提交>^:docs/<文件>` 看原文。不建 `docs/archive/`。
- **新增文档**：只在需要设计稿 / 交付记录时开新号（取各在途分支最大号 + 1）；做完就把现行口径并进规格卡，记录类文档合入后可删。在下面对应分组加一行。
- **撞号**：同号多篇引用时写全文件名，新文档别再撞。

## 新会话先读

| 谁 | 先读 |
|---|---|
| 全部会话 | 本索引 → [spec/README](spec/README.md) → [spec/process](spec/process.md) → [spec/test](spec/test.md) → 06 → 41 §1–§3 → 36 §1–§3 → 39 → [spec/text](spec/text.md)（76） |
| 干员 | [spec/operator](spec/operator.md) → [spec/art](spec/art.md) → [spec/fx](spec/fx.md) → 61 → 26 → 23 → 91 → 108；改数值加 [spec/balance](spec/balance.md)、79；加新干员用技能 `new-operator` |
| Boss与怪物 | [spec/boss](spec/boss.md) → [spec/bullets](spec/bullets.md) → [spec/theme](spec/theme.md) → [spec/review](spec/review.md) → 359 → 95 → 142b → 165 → 49c；萨米看 393（分支）；加新怪用技能 `new-enemy` |
| 数值 / 藏品 | [spec/balance](spec/balance.md) → [spec/contract](spec/contract.md) → 80 → 27 → 83 → 35 |
| 界面与美术 | [spec/ui](spec/ui.md) → [spec/art](spec/art.md) → [spec/theme](spec/theme.md) → 37 → 98 → 87 → 104 → 62 |
| 特效 | [spec/fx](spec/fx.md) → [spec/review](spec/review.md) → 368 → 270 → 280 §6 → 199 → 技能 `pixfx` / `vreview` |
| 性能 / 部署 | [spec/perf](spec/perf.md) → 33 → 22 → 89 / 99 → 285 → 50 |
| 音频 | 21 → 53 → 28 |
| 文案 / 本地化 | [spec/text](spec/text.md) → 76 → 49 / 49a → 276 |
| 主题 | [spec/theme](spec/theme.md) → 357 → 359 → 364 → 369 → 395；傀影 358 → 361 → 362 → 363 |

## 规格卡（docs/spec/，一句话说明见 [README](spec/README.md)）

| 领域 | 卡 |
|---|---|
| 战斗内容 | [bullets](spec/bullets.md) 弹体、预警与密度 · [boss](spec/boss.md) Boss 与敌人 · [contract](spec/contract.md) 危机合约 |
| 角色与画面 | [operator](spec/operator.md) 干员 · [fx](spec/fx.md) 特效 · [art](spec/art.md) 美术 · [theme](spec/theme.md) 主题 |
| 界面与文字 | [ui](spec/ui.md) 界面 · [text](spec/text.md) 文案 |
| 数值与技术 | [balance](spec/balance.md) 数值与难度 · [perf](spec/perf.md) 性能与包体 · [code](spec/code.md) 代码结构（12-29 新加） |
| 流程 | [test](spec/test.md) 测试与验收 · [review](spec/review.md) 审片 · [process](spec/process.md) 协作与发版 |

## 其他目录

| 目录 | 内容 |
|---|---|
| [reference/](reference/README.md) | 用户提供的参考资料：262 件藏品原作表、全局设计框架 v1.0、藏品图标参考 |
| [plans/](plans/) | 10-20 Spine 跑步试做等计划 |
| img/398/ | 398 的截图 |

## 文档一览（现行细则 / 在用设计稿 / 参考，共 116 篇）


### 协作与流程

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [06_git_collaboration](06_git_collaboration.md) | 本地 Git 协作：Codex 美术 / Claude 开发 | 现行规格 | 入口文件引用，原地留 |
| [39_code_architecture](39_code_architecture.md) | 代码结构与界面分层 | 现行规格 | 12-29 重写：目录、每个模块从哪儿找、每帧次序、主题包、模块写法、界面层、干员接口、敌人字段、画法缓存、加一样东西从哪儿下手 |
| [41_agent_team](41_agent_team.md) | 多会话协作：协调人 + 工作会话 | 现行规格 | 入口文件引用；§4.6 历史队列可删 |
| [106_codebase_overview_for_codex](106_codebase_overview_for_codex.md) | 106 代码架构总览（给 Codex 改代码用，2026-10-17） | 现行规格 | 入口文件引用（Codex 改代码）；12-29 改正目录、数据位置、敌弹池 |
| [465_code_structure_review](465_code_structure_review.md) | 代码结构审查：哪里乱、为什么、按什么顺序整理（12-29） | 第一步已做，其余等用户定 | 第一步 12-29 做完（结构检查 `tools/arch_lint.py`、查漏 `tools/leak_check.py`、发版前后自动试玩、docs/39 重写、规格卡 code、旧脚本归档），没碰游戏代码；依赖、大文件、旧版代码、字典字段、加内容要改几处的实测数，六步整理顺序和不建议动的清单；12-29 晚第二遍改过，推翻了什么在 §0.1 |
| [447_handoff_1221](447_handoff_1221.md) | 447 交接页（2026-12-21，迁移新电脑用） | 现行规格 | 当前交接页（取代 409） |
| [409_handoff_1125](409_handoff_1125.md) | 409 交接页（2026-11-25） | 历史 | 已被 447 取代 |
| [421_branch_triage_1126](421_branch_triage_1126.md) | 分支清理与磁盘清单（11-26） | 记录 | 未进 main 分支四分类、萨米合入顺序与冲突点、工作树与磁盘可清项 |
| [432_enemy_bullet_unified_color_1203](432_enemy_bullet_unified_color_1203.md) | 敌弹统一色候选（12-03） | 待审 | 毒绿 / 电紫 / 冷洋红三案，同屏我方偏红特效对照；推荐毒绿 100° |

### 发布与平台

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [22_mobile_web](22_mobile_web.md) | 移动端适配（网页版） | 现行规格 | 触屏、缩放、超宽、iOS；部署与加载器两节已作废，见 33 |
| [33_release_build](33_release_build.md) | 打包发布版本 | 现行规格 | 入口文件引用；发布细则 |
| [89_toy_cloud_save](89_toy_cloud_save.md) | 89 B站 Toy 云存档 | 现行规格 | 同步、合并、版本兼容 |
| [311_feedback_entry_1107](311_feedback_entry_1107.md) | 311 玩家反馈入口（11-07） | 现行规格 | 结算底栏 + 标题页底部一行「意见反馈」；itch / 桌面问卷、Toy toy.navigate 去视频评论区；balance feedback 留空不显示； |
| [313_toy_support_reward](313_toy_support_reward.md) | 313 B站 Toy「支持作者」奖励（11-07） | 现行规格 | 只在 Toy 版：关注送 5 张寻访凭证、三连（toy/support_bvid，留空不显示）送 5 张 + 专属分享卡边框；标题页底部「支持作者」浮层、寻访页 |
| [encrypted_release_20260928](encrypted_release_20260928.md) | Windows encrypted release (2026-09-28) | 现行规格 | 换机重建唯一出处 |
| [live_test_launcher](live_test_launcher.md) | 免打包测试版入口 | 现行规格 | 启动测试版.cmd 的用法；末段 Boss 描述已过时 |

### 测试

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [29_bot_testing](29_bot_testing.md) | 分档机器人测试（AFK / 手残 / 普通 / 高手） | 现行规格 | 机器人档位与指标；§3 难度目标已作废（见 38 §8.12），第五档 master 见 36 |
| [36_testing](36_testing.md) | 测试规范 | 现行规格 | 入口文件引用；细则留原文 |
| [204_test_system_plan](204_test_system_plan.md) | 测试体系方案（模块化快检 + 对账 + 图校验） | 现行规格 | 10-30：快检分组、文本数字对账（text_reconcile）、节点 / 引用图校验（graph_lint）；§10 实装记录 |
| [256_gcp_render](256_gcp_render.md) | 256 GCP 出图流程：本机只写代码，截图与录像放 GCP（11-05） | 现行规格 | tools/gcp_render.py 一条命令：VM checkout → xvfb + Mesa opengl3 + 中文字体 + index.json → |
| [308_bot_human_1107](308_bot_human_1107.md) | 机器人 human 档：按用户真人操作习惯校准（11-07） | 现行规格 | 机器人新档 `--bot=human` 按用户真人操作习惯校准（分心直走、预警反应慢、冲刺当走路、终结技晚放、少指点），用户常用开局 × 难度 0：human  |

### 性能

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [50_performance](50_performance.md) | 性能测量（测试与验收，2026-09-30） | 现行规格 | 283 KB 测量记录，可后续拆 |

### 玩法与数值

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [27_balance_framework](27_balance_framework.md) | 数值平衡框架（P5） | 现行规格 | §2 分层、§3 档位与预算、§9 新干员流程在用；§1 目标看 38 §8.12，§6 口径看 80，§4 以 balance.json 为准 |
| [35_relic_lanes](35_relic_lanes.md) | 藏品流派重做方案 | 现行规格 | 流派划分、职业门槛、流派加权；部分数值已被 65 §6 改（以 relic_effects.json 为准） |
| [425_contingency_contract](425_contingency_contract.md) | 危机合约：自选条目难度 + Toy 排行榜（设计稿，2026-11-27） | 设计稿 | 规则表 v3 在 §12（12-02：合约局不带局外成长、分数按平滑曲线）；界面原型 §10；代码未实装 |
| [439_contract_audit_code](439_contract_audit_code.md) | 危机合约代码审查（12-10，integ-contract-1210） | 审查结论 | 确认 bug 2（已修：通关用时含胜利演出、Toy isSupport 当布尔）；萨米惰性 Ⅱ 零效果、开榜后主页显示示例榜待定；可疑 5、与文档不符 3 |
| [442_contract_perf](442_contract_perf.md) | 危机合约网页帧率与内存实测（12-11，integ-contract-1210 2d8a46621） | 实测结论 | 后期帧时最多 +15%（进阶杂兵 Ⅱ 最贵），满选不抬内存峰值；不需降压即可合入；降压备选在 §5 |
| [443_web_late_perf](443_web_late_perf.md) | 网页后期大群段降压（12-15，基线 cf55f030d） | 实测结论 | 合计 P50 −5%、P95 −4%～−9%（同局轮换）；敌人逻辑只占 3%，大头是斯卡蒂地面层与合约裂纹；远处敌人隔帧无收益缺省关；同屏上限未改缺省（击杀 −12%～−39%）；GCP 软件渲染不适合量 |
| [444_web_late_perf2](444_web_late_perf2.md) | 网页后期降压第二轮（12-16，基线 2f141b37b） | 实测结论 | 保留巢穴光环一批提交、溟痕合并提交（各 P50 约 −1%～−3.5%，画面逐像素相同）；就地提交 / 展开进批三项无收益已撤；网页瓶颈是 GDScript 调用数，不是绘制调用 |
| [449_review_opus56_1222](449_review_opus56_1222.md) | 全项目重新审视：画面提速、漏画的特效、小修（12-22） | 实测结论 | 逐格特效 / 风雪边界 / 终结技提速（逐像素比对工具 px_ab），浊心、逻各斯、歌蕾蒂娅、铃兰单独再省 4–11%（§11、§12）；十处画不出来的特效补回；一格宽的线不断线；合约第一局不降回复等小修；三条新快检、一条扩大范围；等用户定的事项在 §9 |
| [40_run_telemetry](40_run_telemetry.md) | 局内数据记录 | 现行规格 | runs.jsonl 格式，按包类型决定写不写 |
| [79_op_dummy_table](79_op_dummy_table.md) | 干员木桩表（理论预算） | 现行规格 | 理论预算口径与工具 |
| [80_ab_method](80_ab_method.md) | 80 平衡对照口径：置信区间 + 同种子配对（2026-10-12） | 现行规格 | 口径已进卡；原文留作工具说明 |
| [109_meta_progression](109_meta_progression.md) | 局外成长：调研与方案（设计，v3 2026-10-22） | 设计稿 | v3（10-22 用户拍板）：潮位系数封顶 ×1.5、评分 ÷ 8；认知塑造 560（删钥匙、攻击改对精英 / Boss、生命去末档）；满点溢出核查（入队回复  |
| [114_command_mode](114_command_mode.md) | 114 指挥模式（第 1 步原型） | 设计稿 | 10-21：一个键循环 随行 / 突击 / 归队（F / LB / 触屏「指挥」键），归队到位后集合站定，突击耐力（25 秒耗尽自动归队、50 秒回满），屏外队 |
| [154_node_cards](154_node_cards.md) | 翻节点卡：多结局选路正式方案（10-25 定稿，待开工） | 设计稿 | 10-25：取代 148 与海嗣祭坛；首通结局一后，3:30 / 7:00 中 Boss 后翻 3 张节点卡；结局只看信物、不绑灯火，结局入口每局必出、达成过的 |
| [184_event_redesign](184_event_redesign.md) | 事件改版：有代价的取舍 + 按构筑出对口交易（10-27 设计稿；10-28 用户「都按推荐做」，P1 已实装，见 §9） | 设计稿 | 事件现行设计 |
| [339_expansion_plan_1112](339_expansion_plan_1112.md) | 339 未来扩展内容：轮回模式 + 藏品去上限 + 模组分支（方案存档，11-12） | 设计稿 | 未来扩展方案存档 |
| [340_module_branch_1105](340_module_branch_1105.md) | 340 模组分支：精二二选一原作模组（方案，11-05） | 设计稿 | 未来扩展方案存档 |

### 干员

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [23_squad_design](23_squad_design.md) | 23 编队制设计（草案 v0.6，2026-09-25） | 现行规格 | 队长 / 博士 / 编队模型、作用域、属性公式；§4.2、§6、§7、§8、§9.4、§11.2 已作废 |
| [26_operator_skills](26_operator_skills.md) | 干员三技能表（契约 v2.5，2026-09-30；v2.1 起 2026-09-25） | 现行规格 | 只看文首契约（普攻 + 3 技能 + 天赋、手动技能 / 普攻）；技能表已过时，以 JSON + 61 为准 |
| [28_operator_sfx](28_operator_sfx.md) | 28 干员专属音效 | 现行规格 | 13 人 op_* 音色与 OP_SFX 约定；「加新干员」一节作废（新干员走 OP_ALT，见 61） |
| [60_skill_tag_catalog](60_skill_tag_catalog.md) | 原作技能 / 天赋 / 特性词汇表 → 本作干员积木（2026-10-11） | 现行规格 | 积木命名口径（与 61 不一致时以 60 为准），新干员的菜单 |
| [61_operator_blocks](61_operator_blocks.md) | 干员积木规格（数据驱动干员 第一步，2026-10-11） | 现行规格 | 数据驱动干员的唯一规格，18 人已数据化 |
| [83_squad_sustain_and_dash](83_squad_sustain_and_dash.md) | 83 入队回复台阶、升级卡改版与冲刺卡（2026-10-13） | 现行规格 | 入队回复、生存 / 机动 / 协同卡、硬化方案 B、中途换人 |
| [91_elite_forms](91_elite_forms.md) | 精英化攻击形态（18 名干员，已审定 2026-10-13） | 现行规格 | §0.5 规则 + 18 人精一 / 精二形态（已全部实现） |
| [108_operator_runtime_arch](108_operator_runtime_arch.md) | 108 干员动画运行时架构（现行，2026-10-20；同日标准化收口见 §12） | 现行规格 | 10-20 架构审读 Codex 10-17 起代码：分层、每帧次序、状态机、字段表、画布口径、冲突 / 废弃清单、剩余 9 人接入方案、校验检查表、审查发现 |
| [122_op_lappland](122_op_lappland.md) | 拉普兰德 `lappland` 设计稿与数值（近卫 · 领主） | 设计稿 | 干员设计稿 |
| [123_op_gladiia](123_op_gladiia.md) | 歌蕾蒂娅 `gladiia` 设计稿与数值（特种 · 钩索师 · 深海猎人） | 设计稿 | 干员设计稿 |
| [160_op_synergy_design](160_op_synergy_design.md) | 160 干员连携技（设计稿，10-26，只出方案、未改代码） | 设计稿 | 连携关系对（O10） |
| [199_ult_proto](199_ult_proto.md) | 199 终结技 · 连携技 · 连携终结技 原型（第一步） | 设计稿 | 终结技接法（O9） |
| [202_growth_mechanics](202_growth_mechanics.md) | 成长节点去数值化（设计稿，20 人，待审） | 设计稿 | 成长节点（O8） |
| [209_squad_command_v2](209_squad_command_v2.md) | 209 小队指挥 v2：战术姿态 · 连携重设计 · 终结技慢动作瞄准 | 设计稿 | 连携（O10） |
| [367_op_ling](367_op_ling.md) | 令 `ling` 设计稿与数值（辅助 · 召唤师） | 设计稿 | 新干员 |
| [368_op_phantom_1118](368_op_phantom_1118.md) | 傀影 `phantom` 设计稿与数值（特种 · 处决者） | 设计稿 | 新干员 |
| [369_op_surtr_1118](369_op_surtr_1118.md) | 史尔特尔 `surtr` 设计稿与数值（近卫 · 术战者） | 设计稿 | 新干员 |
| [380_op_dusk](380_op_dusk.md) | 夕 `dusk` 设计稿与数值（术师 · 阵法术师） | 设计稿 | 新干员 |
| [381_op_shu](381_op_shu.md) | 黍 `shu` 设计稿与数值（重装 · 守护者） | 设计稿 | 新干员 |
| [382_op_fiammetta](382_op_fiammetta.md) | 菲亚梅塔 `fiammetta` 设计稿与数值（狙击 · 炮手） | 设计稿 | 新干员 |
| [402_op_typhon](402_op_typhon.md) | 提丰 `typhon` 设计稿与数值（狙击 · 攻城手，萨米主题新干员） | 设计稿 | 11-21 定稿 h 版；积木 blocks/seg_typhon.gd、终结技 run/ult_op/typhon.gd；未进池（recruitable false + operator_defs.HIDDEN，12-21 合入） |
| [403_sbell2_design](403_sbell2_design.md) | 圣聆初雪 `sbell2` 设计稿与数值（术师 · 阵法术师，萨米主题新干员） | 设计稿 | 11-21 用户拍板；积木 blocks/seg_sbell2.gd、终结技 run/ult_op/sbell2.gd；11-24 特效被否待重做；未进池（同上） |
| [404_typhon_fx](404_typhon_fx.md) | 提丰特效（转平面 + Noita 质感，11-22） | 设计稿 | render/fx_pxplane_ty.gd；11-23 用户选 A |
| [406_toy_inherit_follow](406_toy_inherit_follow.md) | 主题 Toy 通用继承码 + 萨米关注 / 三连解锁提丰 / 圣聆初雪（方案，11-22） | 待审 | 一种码通用所有主题 Toy；码 = 干员位图 + 已玩主题位图；局外成长不继承；§9 待拍板 8 条 |
| [408_perm_skill_anim_backfill](408_perm_skill_anim_backfill.md) | 永续技能换动作补齐清单（F17，11-23） | 设计稿 | 等协调人 |

### Boss 与敌人

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [18_ending2_knight](18_ending2_knight.md) | 结局二「最后的骑士」：骑士如何成为同伴，又如何成为最终 Boss（设计稿） | 设计稿 | §1 骑士同伴 → 9:00 入潮 → 10:00 中心重生；§2 / §3 数值以 knight.gd、95 §4 为准 |
| [38_boss_redesign](38_boss_redesign.md) | Boss 重做方案（v3，2026-09-26，用户已确认 §7；代码结构商定中） | 现行规格 | 203 KB，§1 硬规则进卡，其余多已过时 |
| [95_boss_moves](95_boss_moves.md) | Boss 招式与特效改版设计稿（每 Boss 4 招，2026-10-14） | 现行规格 | 每 Boss 4 招；第 1、2 批已合入（§15、§16），第 3 批（接潮组）与 Boss @2x 补单待做；最终四 Boss 以 165 为准，其余招式以 |
| [142b_boss_axis](142b_boss_axis.md) | Boss 改版方案 B：每只一个主轴 + 合并 A 的新弹幕（10-25，待用户审；已按自动攻击核过） | 现行规格 | §1 通用规则、§8.4 专属色进卡 |
| [165_final_boss_complete_1027](165_final_boss_complete_1027.md) | 最终 Boss 完整改造与联动修正（2026-10-27） | 设计稿 | 最终四 Boss 的现行口径；附录 A 原 168（材质 / 泡影追踪返修） |
| [169_knight_combos_1027](169_knight_combos_1027.md) | 骑士攻击连段 | 设计稿 | 放射双冰阵、冰波与三刺、二阶段新招；用户提供 Pimen / CreativeKind 素材，统一冷灰蓝及碰撞柱，实机 v4；场地裁剪、闭合夹击、四 Boss  |
| [170_paranoia_combos_1027](170_paranoia_combos_1027.md) | 偏执泡影连携攻势与弹幕图案（2026-10-27） | 设计稿 | 每幕两组有限连段轮换、收招破绽、打断规则；新增 7 种弹幕（身边睁眼轮射、正反旋、自机狙、错位缺口、缝隙墙、停滞再瞄准、幻影空心弹），主动攻击 7→14；开关  |
| [171_saints_1027](171_saints_1027.md) | 171 圣徒伊比利亚 / 圣徒卡门：出招组、连携与分级弹幕（10-27） | 设计稿 | 每幕 2 组连携、打空弹药装填 = 破绽；伊比利亚重炮 → 碎弹（炮线残弹、弹坑、重炮弹），卡门直线弹列 / 交叉弹列 + 封锁线；大弹发光核心；不照搬符卡制度 |
| [173_ishar_combos_1027](173_ishar_combos_1027.md) | 伊莎玛拉二阶段连段与图案弹幕（2026-10-27） | 设计稿 | 附录 A 原 173b（三幕一页方案） |
| [174_izumik_combos_1027](174_izumik_combos_1027.md) | 伊祖米克：分幕连携、专属弹幕与拦截通道（2026-10-27） | 设计稿 | 每幕两组连携（≤4 段 + 收招破绽），5 种新弹幕（潮汐相位流、子代共鸣、螺旋弹臂、习得弹、回流弹）与拦截主轴挂钩；迁徙潮预警改波峰勾边；boss/izumi |
| [175_path_tide_1027](175_path_tide_1027.md) | 170 塑路者 / 接潮组：弹幕图案、连段与粒子预警（10-27） | 设计稿 | 每幕两套图案逐拍交替、分级弹体与显形、颗粒点预警；塑路者分形 / 树枝 / 回流 / 冲撞留弹，接潮组两体镜像弹幕与配合连段；光束蓄力 / 消散、图案弹伤害 × |
| [177_boss_bench](177_boss_bench.md) | 170 Boss 单场测试台（2026-10-27） | 现行规格 | 10-27：成长事件日志 + rng 状态重放；3 开局 × 2 档；破绽输出占比 |
| [183_knight_stage_plan](183_knight_stage_plan.md) | 171 最后的骑士 · 分阶段方案 v2（10-28） | 设计稿 | 10-28：每幕招式组、三幕寒潮、二幕冰棱带、重生冲锋形态（原 171，撞号改 183） |
| [306_boss_danmaku_touhou_1107](306_boss_danmaku_touhou_1107.md) | 306 Boss 弹幕东方化：样板、对比与进游戏（11-07；§8 已做进游戏，render/danmaku_v2 缺省开） | 现行规格 | Boss 弹体东方化（圆弹三档 + 米弹 + 针弹、每 Boss 专属色），中期 Boss 为重点，GCP 同帧实机对比 + 运行时生成、包体 0。 |
| [418_deepsea_harder_1126](418_deepsea_harder_1126.md) | 418 水月加强（11-26）：Boss 威慑下限补齐 + 弹幕加密 | 设计稿 | 在途分支 deepsea-hard-1126 |

### 主题

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [357_theme_modularity_1117](357_theme_modularity_1117.md) | 357 第二个肉鸽主题能否模块化：代码调研（11-17） | 设计稿 | 部分能、要先重构：地图 / 敌人 / 波次 / 事件 / 藏品已数据驱动但全局单份；灯火 411 / 溟痕 318 / 灯标 229 / 缩圈 214 处散在核 |
| [358_is1_phantom_theme_research_1117](358_is1_phantom_theme_research_1117.md) | 358 第二主题「傀影与猩红孤钻」调研：结局、Boss 与移植草案（11-17） | 设计稿 | 傀影（第三主题） |
| [359_theme_content_spec_1117](359_theme_content_spec_1117.md) | 359 主题内容标准（以「水月与深蓝之树」为样本实测，11-17） | 现行规格 | 主题内容标准；§2.6 在萨米分支 |
| [361_phantom_events_inventory_1117](361_phantom_events_inventory_1117.md) | 361 傀影原作事件全量清单与对位口径（11-17） | 设计稿 | 傀影 |
| [362_phantom_full_content_1117](362_phantom_full_content_1117.md) | 362 傀影全量内容方案：事件（余下类别）、藏品、敌人、Boss、主题机制（11-17） | 设计稿 | 傀影 |
| [363_phantom_full_tasks_1117](363_phantom_full_tasks_1117.md) | 363 傀影全量任务单与排期（11-17） | 设计稿 | 傀影 |
| [364_theme_mechanics_1117](364_theme_mechanics_1117.md) | 364 主题包重构 · 第二步：主题机制接口 ThemeMechanic（11-17） | 现行规格 | ThemeMechanic 接口 |
| [369_new_theme_checklist_1118](369_new_theme_checklist_1118.md) | 369 新主题接入清单（11-18） | 现行规格 | 新主题包要提供的文件、theme.json 段、数据字段、机制 / 模块 / Boss 接口、测试；还挡着第二主题的核心项；傀影样例填表 |
| [395_theme_switch_1119](395_theme_switch_1119.md) | 主题开关与无灯火主题的空引用（T-R1，11-19） | 现行规格 | ThemePack.id() 读 --theme / build.json theme；export_web --theme（Toy 一包一主题）；无灯火主题  |

### 界面与美术

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [05_art_handoff](05_art_handoff.md) | 美术交接说明（给美术制作方） | 现行规格 | 入口文件引用；摘要进 spec/art |
| [11_relic_icon_spec](11_relic_icon_spec.md) | 藏品图标设计规范与接入约定 | 现行规格 | 32×32 藏品图标画法、稀有度、命名；§1 HUD 尺寸以代码为准 |
| [37_ui_style](37_ui_style.md) | 界面风格：方案 A「潮汐航线」 | 现行规格 | 颜色、组件、各画面规则，§8 T5s；术语以 76 为准 |
| [62_ui_motion](62_ui_motion.md) | 界面动效系统（全界面推广，每个界面一种招牌动效） | 现行规格 | §2 共用规则现行；部分界面的招牌动效未做；§3.1 / §3.3 被 T5s 取代 |
| [77_run_stats](77_run_stats.md) | 作战记录（局终统计界面） | 现行规格 | 局终统计界面与计数口径 |
| [87_art_spec](87_art_spec.md) | 人物帧条统一规格（干员 / 博士 / 敌人，唯一权威版） | 现行规格 | 入口文件引用 |
| [98_sprite_standard](98_sprite_standard.md) | 角色与怪物立绘统一标准（v2，2026-10-14） | 现行规格 | 入口文件引用；§3 干员行 / §6 已过时 |
| [103_body_templates](103_body_templates.md) | 像素人物体型模板（界面与美术，2026-10-15） | 现行规格 | §3「64」作废 |
| [104_pixel_pipeline](104_pixel_pipeline.md) | 104 干员像素素材流程规范（Codex 制作 + 本项目验收） | 现行规格 | 10-16 定：Codex 静态 f0 / 动画（分层合成）两条线、三层验收、f0 并行 + 人内串行；口径只在 103 改 |
| [124_headhunt_design](124_headhunt_design.md) | 干员寻访（局外解锁）：界面、动效与美术（设计稿） | 设计稿 | 10-22：结算后寻访揭示（主动作「信号解码」：扫描线自上而下把剪影解码成彩色，4–5 秒可跳过）、招募券选职业 / 人事调度函指定、意向保底、选人 / 图鉴  |
| [189_asset_layout_spec](189_asset_layout_spec.md) | 素材目录与命名规范（10-28 定稿） | 现行规格 | 10-28：收货 art/incoming/<批次> → 在用 game/art/<类别> → 归档 art/archive；前缀 / id / 后缀规则；按索 |
| [219_onboarding](219_onboarding.md) | 219 新手引导：演示局 + 当下提示卡 + 实时小演示（11-01） | 现行规格 | 11-01：首局问「玩过《吸血鬼幸存者》这类游戏吗」；没玩过 = 1–2 分钟演示局（移动 → 升级 → 招募 → 终结技，结束重开进正式局）；灯火 / 商人  |
| [222_hud_redesign_1102](222_hud_redesign_1102.md) | 222 局内 HUD 重新设计：方向稿（11-02） | 现行规格 | §17–§18 指挥台现行 |
| [350_keybinds_1116](350_keybinds_1116.md) | 350 自由更改键位（11-16） | 现行规格 | 设置 → 操作 → 键位设置：键鼠 / 手柄两页、每动作主键 + 备用、冲突交换、恢复默认；Esc / START 固定暂停；网页保留键不许绑；存档 + 云存档 |
| [365_new_op_spine_px_ling_1118](365_new_op_spine_px_ling_1118.md) | 365 新干员 B 方案像素帧条：令试点与照做手册（2026-11-18） | 现行规格 | B 方案照做手册 |

### 特效

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [53_hit_feel](53_hit_feel.md) | 打击感与音效：一轮审计与收口（2026-10-10） | 现行规格 | fx 打击感旋钮说明的唯一出处；§6 遗留项未结 |
| [136_pixel_particle_template](136_pixel_particle_template.md) | 136 像素粒子模板（特效粒子化规范，样板：刀光第四版） | 现行规格 | 10-24：CPU 颗粒 + 一次批绘、2 px 世界格、只用 vrng、高 900 / 中 450、低画质回退；火 / 水 / 电 / 体液模板做法 |
| [270_fx_light_particle_standard](270_fx_light_particle_standard.md) | 270 特效光感 + 粒子感统一标准（px_plane 体检，11-05） | 现行规格 | GCP 同局三跑（正常 / 关照地光 / 关 emit）差分量照地光与核心辉光，探针记颗粒数 / 寿命 / 边长 / 灯；技能灯取技能后 1 秒最亮一盏；四类招 |
| [280_ult_art_gap_1105](280_ult_art_gap_1105.md) | 280 终结技 × 新美术差异盘点（20 人，11-05） | 现行规格 | 只 §6 现行 |
| [368_fx_budget_1118](368_fx_budget_1118.md) | 368 每名干员特效预算：上限与范围（11-18） | 现行规格 | 速查表进卡 |
| [398_fx_readability_1119](398_fx_readability_1119.md) | 398 后期满队画面可读性（画面减负）：诊断、方案与实现（11-19） | 现行规格 | 用户定 A + B + 设置「特效显示」三档（缺省精简）+ 浊心大环收淡；B站玩家「看花眼」；三阵容 × 后期 / 最终 Boss 分层量测，前五：队友特效（浊 |
| [429_look_unify_1202](429_look_unify_1202.md) | 429 统一画面观感（12-02）：影子 / 主题调色表 / 明暗层次 / 像素格 / 元素 ≤3 / 动作手感 六项审查与方案 | 设计稿（待批） | 分支 claude/look-unify；第 1、2 项有可开关原型；图在 img/429/ |
| [429a_pixel_grid_audit](429a_pixel_grid_audit.md) | 429a 特效像素格不合规清单（12-02） | 记录 | 只读审计：旋转 / 细线 / 半透明盘按归属分组，系统修法 |
| [429b_fx_elements_audit](429b_fx_elements_audit.md) | 429b 同招元素种类盘点（12-02） | 记录 | 萨米 70 / 水月 60 / 干员 100 招超 3 种；公共层与逐招删减建议 |
| [429c_hit_feel_audit](429c_hit_feel_audit.md) | 429c 动作手感覆盖盘点（12-02） | 记录 | 蓄力停顿 / 命中顿帧闪白 / 重击轻震缺口；shake_screen 是空函数 |
| [451_art_review_1222](451_art_review_1222.md) | 451 美术通盘体检：特效统一 / 影子 / 战斗界面 / 场上的字 / 海床 / 步子 / 萨米杂兵（12-23） | 现行规格 | 两主题八队四个时段加全部界面看完后的清单：19 项建议、看过不动的、出图单子；样张 1–6 于 12-23 点头打开，第 7 项萨米杂兵待批（前六项各一个开关、缺省关，第七项是换图、单独一个提交），代价同局实测 |
| [430_friend_foe_1203](430_friend_foe_1203.md) | 430 敌我区分（12-03） | 方案 + 实施 | 敌方攻击深色外描边 + 白芯（render/enemy_mark）、后期队友第二档（late_fx_t2）、和敌方同色系干员清单（只作记录）；维什戴尔改橙金那一项 12-22 已撤回，按原作黑红 |
| [450_look_samples_1222](450_look_samples_1222.md) | 画面升级样张：雪地过曝 / 圆环太多 / 车轮焦痕 / 登场黑边 / 浊心简化（12-22） | 现行规格 | 第 2、3、4、6 项于 12-23 点头打开，第 1 项（萨米雪地）待批；每项的原因、做法、旋钮和打开方式。维什戴尔颜色已定，原样退回黑红 |

### 音频

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [21_music_design](21_music_design.md) | 配乐与音效设计（配乐 v3 2026-09-26；音效与混音 2026-09-30） | 现行规格 | 曲目、强度、音效约定与混音；混音优先级以 sfx.gd / 53 §5 为准 |
| [455_sfx_upgrade](455_sfx_upgrade.md) | 合成音效升级：候选、试听与装入（12-25） | 待定 | 萨米 Boss 五种材料音已装（哪招是什么材料、开关）；12 个通用音用户说先别换；第二批升级这一类 7 个音等用户挑；原作素材来源、AI 与录音包授权核对 |

### 文案与本地化

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [76_language_style](76_language_style.md) | 76 游戏内语言风格规范（约束，必须遵守） | 现行规格 | 入口文件引用；全文仍是约束 |
| [100_store_copy](100_store_copy.md) | 商店页文案与改名候选（2026-10-14，文案；§2 itch 三语 11-15 重写，同日加韩语成四语） | 设计稿 | rename_game.py 按路径读 |
| [276_english_localization](276_english_localization.md) | 276 英文版本地化方案（第一步：摸底 + 方案 + 术语表，待用户定） | 设计稿 | 方案已暂定、第一批初稿完成（§8）；英文版摸底（约 5 000 条 / 10 万字）、TranslationServer + CSV 模块键、语言切换、插值、防 |
| [277_english_preview](277_english_preview.md) | 277 英文版对照样张（干员 + 怪物，20 条） | 工具输出 | tools/l10n/preview.py 按路径写 |
| [278_english_overflow](278_english_overflow.md) | 278 英文超框预检：前 30 条（干员 + 怪物） | 工具输出 | overflow_check.py 按路径写 |

### 参考

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [49_原作参考](49_原作参考.md) | 原作参考（明日方舟本体 + 集成战略） | 参考 | 入口文件引用 |
| [49a_集成战略](49a_集成战略.md) | 原作集成战略参考（文案 / 设计用） | 参考 | 入口文件引用 |
| [49b_战斗机制](49b_战斗机制.md) | 原作战斗机制参考：职业分支、异常状态、元素损伤、敌人机制 | 参考 | 入口文件引用 |
| [49c_Boss原作](49c_Boss原作.md) | Boss 原作对照（水月与深蓝之树） | 参考 | 入口文件引用 |
| [49d_类幸存者Boss](49d_类幸存者Boss.md) | 类幸存者游戏的 Boss 设计参考 | 参考 | Boss 设计参考 |
| [99_bilibili_toy_faq](99_bilibili_toy_faq.md) | B 站 Toy 开发者 FAQ（官方答疑帖存档，更新至 2026-10-09） | 参考 | 官方答疑帖存档（外部参考）+ 本作对照；§0 的数字已过时 |
| [279_audio_source_inventory](279_audio_source_inventory.md) | 279 音频来源清单（11-05，备查） | 参考 | game/audio 620 个：原作客户端 336（音效 99 + 语音 237）、授权录音 83、程序合成 178、Suno 配乐 22、待查 1（musi |
| [285_web_shrink_1106](285_web_shrink_1106.md) | 网页包体：拆账与压缩（11-06 方案为正文；10-28 再压缩评估、11-07 Toy 包白占盘点见附录） | 参考 | 包体预算拆账（部署先读） |
| [327_pv_style_guide_1108](327_pv_style_guide_1108.md) | 鹰角 PV 风格规范（给本作宣传 PV 用） | 参考 | PV 用 |
| [438_ref_video_bv1qtk8zme9k](438_ref_video_bv1qtk8zme9k.md) | 参考视频拆解：BV1qTk8zME9k 数值讲解片（2026-12-08） | 参考 | 讲解视频手法（VS 分屏等，与 PV 规矩冲突处已标）+ 数值方法对照；对合约 PV / 带人声宣传视频的借鉴 |


### 萨米与新主题（12-01 整合分支并入）

| 文档 | 标题 | 类别 | 说明 |
|---|---|---|---|
| [390_sami_theme_research_1119](390_sami_theme_research_1119.md) | 第二主题「探索者的银凇止境」（萨米）调研与样例方案（11-19） | 设计稿 | 萨米整合 12-01 并入 |
| [391_sami_sample_tasks_1119](391_sami_sample_tasks_1119.md) | 萨米样例任务单（按 docs/359 标准拆，11-19） | 设计稿 | 萨米整合 12-01 并入 |
| [392_sami_enemies_numbers_1119](392_sami_enemies_numbers_1119.md) | 萨米样例怪物设计稿与数值表（11-19） | 设计稿 | 萨米整合 12-01 并入 |
| [393_sami_bosses_1120](393_sami_bosses_1120.md) | 萨米主题全部 Boss 设计稿与数值（11-20）；现行口径见 §20，含用户 12-22 拍板 11 条 | 设计稿 | 萨米整合 12-01 并入 |
| [448_sami_boss_gap_1222](448_sami_boss_gap_1222.md) | 萨米其余 Boss 对照意志 v12 的差距表（12-22）；双王的骑兵、每招动作和定稿清单在 §9–§10，“萨米的意志”照原作改（12-23 定稿）在 §11；克雷松照原作改、逐段加难（12-24 定稿）在 §12；木裂照原作改（12-24 样片做完，等定稿）和 11 只 Boss 本体美术对照在 §13；两只藤蔓、两只雪祀照原作改（12-24 样片做完，等用户看）在 §14、§15；利刃两只在 §16、最后的骑士在 §17、伊莎玛拉在 §18、偏执泡影在 §19、伊祖米克在 §20、圣徒两位在 §21、弹体收小和骑士冰柱在 §22、塑路者在 §23、接潮三只在 §24（12-25 做完，等验收）；含用户 12-22 拍板 11 条的实装（§6.6）和补弹方案（§8），现行口径见 393 §20 | 审计 | 补完、口径定下后并进 393 / 规格卡 |
| [452_boss_audit](452_boss_audit.md) | 除双王外 19 只 Boss 的核对总表（12-23）：每招的原作依据、画面、身体动作、弹体大小，每只先改什么、先后顺序、要先问用户的；逐招明细 [452a](452a_boss_audit_sami_final.md) / [452b](452b_boss_audit_sami_mid.md) / [452c](452c_boss_audit_mizuki_final.md) / [452d](452d_boss_audit_mizuki_mid.md)；§3 是出招动作跟着预警走的规则（`render/boss_pose_sync`） | 清单 | 改 Boss 招式、画面前先看这一只；定稿一只更新一只 |
| [453_boss_fx_texture](453_boss_fx_texture.md) | 全部 Boss 命中质感与弹幕的统一标准（12-24）：照地、爆亮、碎块、溅痕的共用模块 `canon_hit.gd` 和数值，弹的五条标准，弹幕逐只核对结果，每招验收清单；§8 雪地上的光、小怪死亡碎块、萨米去掉荧光点、五种杂兵细图 | 已铺开，12-25 点头 | 做任何 Boss 的画面、弹体前先看；每接一只更新 §3.1 / §5 |
| [456_night_acceptance_1225](456_night_acceptance_1225.md) | 12-25 夜里做完的 Boss 的验收清单：看哪几段片子、要用户定的、影响手感的改动、没做的 | 等验收 | 验收完并进 448 |
| [457_operator_fx_review](457_operator_fx_review.md) | 干员特效和新 Boss 放在一起协不协调（12-25）：大部分不用改；推进之王、歌蕾蒂娅、乌尔比安、浊心各一处的对比图；干员用「清透」画法，不照搬 453 的厚实标准；四人队细圈太多；12-25 乌尔比安飞浪、12-26 其余四处都已改进游戏 | 五处都已定稿（12-26） | 定稿后改动并进各干员记录 |
| [458_map_upgrade](458_map_upgrade.md) | 两张地图稍微升级（12-25）：水月、萨米地面的短板，原作场景依据，改了五条（整片海床 / 越走越深 / 照原作重画的溟痕 / 雪地和冻土 / 大片冻湖，`render/ds_seabed`、`ds_depth`、`mire_calm`、`sami_snow`、`sami_lake`，12-26 起缺省开）、12-28 按像素团块重画地面和水月山石（§3.1）、代价、没做的 | 已定稿（12-28 用户点头），未合 main，合入说明见 §7 | 萨米部分在 docs/396 §16 有指引 |
| [394_sami_mechanics_numbers_1120](394_sami_mechanics_numbers_1120.md) | 萨米机制数值：坍缩值、坍缩范式、国度、密文板、圈外寒冷（11-20） | 设计稿 | 萨米整合 12-01 并入 |
| [396_sami_map_art_1120](396_sami_map_art_1120.md) | 萨米主题地图美术：调研、方案与方向候选（11-20） | 设计稿 | 萨米整合 12-01 并入 |
| [397_sami_ui_1120](397_sami_ui_1120.md) | 萨米主题界面重设计 · 第一阶段：分类清单 + 局内卡片外观方向（11-20） | 设计稿 | 萨米整合 12-01 并入 |
| [399_sami_enemy_ref_1119](399_sami_enemy_ref_1119.md) | 萨米主题敌人 / Boss 原作素材清单与像素帧条（11-19 / 11-20） | 设计稿 | 萨米整合 12-01 并入 |
| [401_sami_enemy_fx_1121](401_sami_enemy_fx_1121.md) | 萨米怪物攻击特效：方案与试点（2026-11-21） | 设计稿 | 萨米整合 12-01 并入 |
| [410_sami_endings](410_sami_endings.md) | 萨米结局二 / 三 / 四的进入条件（11-25 方案，12-28 实装） | 等验收 | 实装记录在 §8 |
| [411_sami_totem_scope](411_sami_totem_scope.md) | 萨米密文板：本次实现范围（11-25，待审） | 设计稿 | 萨米整合 12-01 并入 |
| [459_sami_totem_and_two_ops_1226](459_sami_totem_and_two_ops_1226.md) | 萨米密文板逐对检查与修正、宣告面板升级（原作板面、前路图）；提丰 / 圣聆初雪软特效预烘（12-26） | 等验收 | 规则现状看 §1，界面看 §2，特效看 §3 |
| [460_title_look_1228](460_title_look_1228.md) | 主页面背景（12-28 用户选定）：水月蓝眼泪、萨米冰原断环；另有菜单排版两案 `ui/title_look`，没点名 | 背景已换 | 未合并 |
| [462_player_review_1229](462_player_review_1229.md) | 玩家视角审视（12-29）：两局整局录像 + 新存档走一遍，14 处看着别扭的地方和改法 | 已实装 | 未合并 |
| [463_quality_pass_1229](463_quality_pass_1229.md) | 整体质量巡检（12-29 夜）：闪退与内存、看不清的界面、输入缓冲、原作文字；正式模式整局巡检 `tools/autoplay_sweep.py`、正式包走查 `tools/package_walk.py` | 已实装 | 未合并；等用户定的原作名称见 §4 |
| [464_two_runtime_perf](464_two_runtime_perf.md) | 分开做性能：Windows 版、B 站电脑版、B 站手机版（12-29）：B 站版只能用一个核心的核对、Windows 版分核心算形状的规矩和底层 `core/jobs.gd`、各自的预算和测法 | 进行中 | 未合并 |
| [412_sami_term_audit](412_sami_term_audit.md) | 萨米主题玩家可见文本里的水月专属名词：审计（11-25） | 设计稿 | 萨米整合 12-01 并入 |
| [413_sami_term_clean_1125](413_sami_term_clean_1125.md) | 萨米清水月内容：第一批实装 + 借用数据表清单（11-25） | 设计稿 | 萨米整合 12-01 并入 |
| [414_sami_own_tables](414_sami_own_tables.md) | 萨米自己的事件 / 藏品 / 档案（11-25；清单协调人已审，已实装，见 §5） | 设计稿 | 萨米整合 12-01 并入 |
| [416_theme_toggle_plan_1125](416_theme_toggle_plan_1125.md) | itch / Windows 包内切换主题（方案，11-25） | 设计稿 | 萨米整合 12-01 并入 |

## 已删文档

11-26 删 220 篇（清单在提交 fdf954091 的 docs/420）、11-30 删 17 / 420（见 [spec/README](spec/README.md) §2）；更早 11-18 删的见 git 历史。查原文：`git log --all --oneline -- 'docs/<号>*'`。

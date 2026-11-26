# 420 · docs 盘点与归档方案（11-26，整理会话）

> 起因：用户 11-26「规格太多，是文档本身就太多了；过期的不需要了，该整合的整合」；例：萨米子弹没按 306 做。
> 做法：现行口径按领域收成 `docs/spec/` 下 9 张规格卡（一页一张，注明来源篇号，互不重复）；一次性报告 / 审片 / 实测、被取代的、Codex 单 `git mv` 到 `docs/archive/`（保留历史，不删）；入口文件（AGENTS.md / CLAUDE.md）引用的篇目原地不动。
> 状态：**方案待协调人确认**，确认前不执行 git mv。

## 0. 总数

- 共 331 篇（不含 00_index）：保留 111（其中 30 篇的现行口径已摘进规格卡，原文留作细则）、归档 220（含 407：拆进规格卡后归档）。
- 类别：一次性报告·审片·实测 126、设计稿 70、现行规格 63、已被取代 33、Codex 单 26、参考 11、工具输出 2。
- 子目录：`assets/`（118 MB，245–252 审阅图）、`img/`、`201_data/`、`212_data/` 随所属文档进 `archive/`；`reference/`、`plans/` 不动。
- 归档后 `docs/` 根剩约 111 篇 + `spec/` 9 张。

## 1. 规格卡（docs/spec/）

| 卡 | 收了什么（来源） |
|---|---|
| [spec/bullets.md](spec/bullets.md) 弹体与预警 | 306 §2、142b §1.2 / §8.4、359 §2.3 / §2.6（萨米分支）、98 §5、warn_v2、418 口径 |
| [spec/boss.md](spec/boss.md) Boss 设计 | 407 §3、142b §1、359 §2.4–§2.5、38 §1、95 §0.2、165 §1、用户 11-23 / 11-25 决定 |
| [spec/fx.md](spec/fx.md) 特效 | 407 §2、368 速查表、270、398、136、280 §6 |
| [spec/art.md](spec/art.md) 美术与精灵尺度 | 98、87 §4.3、103、104、108 §5、189、365_new_op、407 O12–O14 / B8–B9 |
| [spec/ui.md](spec/ui.md) 界面 | 407 §4、37、62 §2、222 §17–§20 |
| [spec/text.md](spec/text.md) 文案 | 407 §5、76 摘要、276 §4–§5 |
| [spec/balance.md](spec/balance.md) 数值口径 | 80 全文、27 §2–§3、79、359 §9、难度口径（11-26 暂定） |
| [spec/process.md](spec/process.md) 测试与合入流程 | 41 §1–§3、06、36 §1–§2、合入走云端 CI、分支 / 工作树 / 磁盘规矩 |
| [spec/operator.md](spec/operator.md) 干员设计 | 407 §1、61 §0、91 §0、202 §0、209 §2.2 |

## 2. 执行时要一起改的引用

1. `.claude/skills/new-operator/SKILL.md`（6 处）、`new-enemy/SKILL.md`（2 处）引 `docs/407 §x` → 改成 `docs/spec/<卡>.md`。
2. 代码注释按号引用（`docs/101`、`docs/319` 等，归档篇共约 2 千处）**不改**：00_index 写明「按号找不到到 `docs/archive/` 找」，文件名不变。
3. `tools/*` 里 6 个脚本缺省输出到 `docs/assets/<名>`（elite_moment_shots / late_game_diag* / late_read*）：assets 移走后再跑会重建 `docs/assets/`，交代码会话把缺省改成 `docs/archive/assets/`（不在本次范围）。
4. `tools/new_op_check.py` 读根目录 `61 / 91 / 76`（都保留），新干员设计稿留根目录即可。
5. **AGENTS.md 第 5 行**写「There is no archive directory: obsolete documents are deleted … legacy documents … stay in docs/」，与本方案（恢复 `docs/archive/`）冲突 → **要用户直接确认**后改（本会话不改）。`00_index` 规矩段同步改。
6. AGENTS.md / CLAUDE.md 引用的 05、06、33、36、39、41、49、49a–c、76、87、98、106、00 全部保留在原位，无断链。

## 3. 逐篇表

| 号 | 文件 | 标题 | 最后修改 | 类别 | 处理 | 备注 |
|---|---|---|---|---|---|---|
| 01 | [01_brainstorm.md](01_brainstorm.md) | 头脑风暴 | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 02 | [02_roadmap.md](02_roadmap.md) | 开发路线 | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 05 | [05_art_handoff.md](05_art_handoff.md) | 美术交接说明（给美术制作方） | 2026-11-18 | 现行规格 | 保留 | 入口文件引用；摘要进 spec/art |
| 06 | [06_git_collaboration.md](06_git_collaboration.md) | 本地 Git 协作：Codex 美术 / Claude 开发 | 2026-10-28 | 现行规格 | 保留（并入 spec/process） | 入口文件引用，原地留 |
| 08 | [08_relic_adaptation.md](08_relic_adaptation.md) | 水月藏品改编总表（262 件） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 09 | [09_p0_architecture.md](09_p0_architecture.md) | P0 底层架构方案（Event / Modifier / Stat / Tag / Build Profile） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 10 | [10_art_v6_spec.md](10_art_v6_spec.md) | 美术 V6 接入约定（援护移动、投射物、爆炸、激光） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 11 | [11_relic_icon_spec.md](11_relic_icon_spec.md) | 藏品图标设计规范与接入约定 | 2026-10-15 | 现行规格 | 保留 |  |
| 13 | [13_art_v7_spec.md](13_art_v7_spec.md) | 美术 V7 接入约定：战斗表现层（伞击、触手、进化、敌人攻击、预警、受击、溟痕） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 17 | [17_combat_contract.md](17_combat_contract.md) | 战斗契约：伤害描述符、三技能制、能力标签（v1.8；§2 已被 docs/23 §4.2 v2.1 / docs/26 取代：三技能按精英化 | 2026-10-15 | 现行规格 | 保留 | 伤害描述符 / 能力标签 |
| 18 | [18_ending2_knight.md](18_ending2_knight.md) | 结局二「最后的骑士」：骑士如何成为同伴，又如何成为最终 Boss（设计稿） | 2026-11-18 | 设计稿 | 保留 |  |
| 20 | [20_hires_spec.md](20_hires_spec.md) | 高清贴图（@2x）接入约定 —— 第一批：水月 | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 21 | [21_music_design.md](21_music_design.md) | 配乐与音效设计（配乐 v3 2026-09-26；音效与混音 2026-09-30） | 2026-10-28 | 现行规格 | 保留 |  |
| 22 | [22_mobile_web.md](22_mobile_web.md) | 移动端适配（网页版） | 2026-11-17 | 现行规格 | 保留 |  |
| 23 | [23_squad_design.md](23_squad_design.md) | 23 编队制设计（草案 v0.6，2026-09-25） | 2026-11-18 | 现行规格 | 保留（并入 spec/operator） |  |
| 24 | [24_squad_art_brief.md](24_squad_art_brief.md) | 编队制美术指令（给 Codex） | 2026-11-18 | Codex 单 | 归档 |  |
| 25 | [25_operator_fx.md](25_operator_fx.md) | 编队干员特效设计（Claude，2026-09-25） | 2026-10-19 | 已被取代 | 归档 | 被 spec/fx（原 407 §2、246、368）取代 |
| 26 | [26_operator_skills.md](26_operator_skills.md) | 干员三技能表（契约 v2.5，2026-09-30；v2.1 起 2026-09-25） | 2026-10-31 | 现行规格 | 保留（并入 spec/operator） |  |
| 27 | [27_balance_framework.md](27_balance_framework.md) | 数值平衡框架（P5） | 2026-10-15 | 现行规格 | 保留（并入 spec/balance） |  |
| 28 | [28_operator_sfx.md](28_operator_sfx.md) | 28 干员专属音效 | 2026-10-15 | 现行规格 | 保留 |  |
| 29 | [29_bot_testing.md](29_bot_testing.md) | 分档机器人测试（AFK / 手残 / 普通 / 高手） | 2026-11-07 | 现行规格 | 保留 |  |
| 30 | [30_codex_fx_requests.md](30_codex_fx_requests.md) | 给 Codex 的特效美术需求（第二批干员武器特效） | 2026-11-18 | Codex 单 | 归档 |  |
| 31 | [31_arknights_reference.md](31_arknights_reference.md) | 原作技能与表现对照（13 名干员） | 2026-09-26 | 参考 | 归档 | 09-26 旧对照，49 系列已取代 |
| 32 | [32_art_review_0926_acceptance.md](32_art_review_0926_acceptance.md) | 美术验收：Codex 返修稿 a9471c7（2026-09-26） | 2026-11-18 | Codex 单 | 归档 |  |
| 32 | [32_squad_art_review.md](32_squad_art_review.md) | 编队人物美术审查（三批干员，2026-09-26） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 33 | [33_release_build.md](33_release_build.md) | 打包发布版本 | 2026-11-19 | 现行规格 | 保留 | 入口文件引用；发布细则 |
| 35 | [35_relic_lanes.md](35_relic_lanes.md) | 藏品流派重做方案 | 2026-11-18 | 现行规格 | 保留 |  |
| 36 | [36_testing.md](36_testing.md) | 测试规范 | 2026-11-18 | 现行规格 | 保留（并入 spec/process） | 入口文件引用；细则留原文 |
| 37 | [37_ui_style.md](37_ui_style.md) | 界面风格：方案 A「潮汐航线」 | 2026-11-11 | 现行规格 | 保留（并入 spec/ui） |  |
| 38 | [38_boss_p1_art_acceptance.md](38_boss_p1_art_acceptance.md) | Boss P1 美术验收（2026-09-26，测试与验收） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 38 | [38_boss_p1_art_handoff.md](38_boss_p1_art_handoff.md) | Boss 重做 P1：最后的骑士 / 伊莎玛拉动画美术交接 | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 38 | [38_boss_redesign.md](38_boss_redesign.md) | Boss 重做方案（v3，2026-09-26，用户已确认 §7；代码结构商定中） | 2026-11-18 | 现行规格 | 保留（并入 spec/boss） | 203 KB，§1 硬规则进卡，其余多已过时 |
| 39 | [39_code_architecture.md](39_code_architecture.md) | 代码结构与界面分层 | 2026-10-22 | 现行规格 | 保留 |  |
| 40 | [40_run_telemetry.md](40_run_telemetry.md) | 局内数据记录 | 2026-10-10 | 现行规格 | 保留 |  |
| 41 | [41_agent_team.md](41_agent_team.md) | 多会话协作：协调人 + 工作会话 | 2026-11-18 | 现行规格 | 保留（并入 spec/process） | 入口文件引用；§4.6 历史队列可删 |
| 42 | [42_relic_enemy_curve.md](42_relic_enemy_curve.md) | 藏品曲线 × 怪物曲线：对不对得上（实测） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 43 | [43_telemetry_upload.md](43_telemetry_upload.md) | 局内数据上报接口（草案） | 2026-10-15 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 44 | [44_test_optimization.md](44_test_optimization.md) | 测试优化方案（2026-09-26，测试与验收） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 45 | [45_gallery_demo_audit.md](45_gallery_demo_audit.md) | 图鉴技能演示检查清单（2026-09-26，测试与验收） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 46 | [46_ea11_numbers_plan.md](46_ea11_numbers_plan.md) | EA 1.1 数值优化计划（数值会话） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 48 | [48_monster_vfx_audit.md](48_monster_vfx_audit.md) | 怪物特效审查（2026-09-27，测试与验收，只读） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 49 | [49_原作参考.md](49_原作参考.md) | 原作参考（明日方舟本体 + 集成战略） | ? | 参考 | 保留 | 入口文件引用 |
| 49a | [49a_集成战略.md](49a_集成战略.md) | 原作集成战略参考（文案 / 设计用） | ? | 参考 | 保留 | 入口文件引用 |
| 49b | [49b_战斗机制.md](49b_战斗机制.md) | 原作战斗机制参考：职业分支、异常状态、元素损伤、敌人机制 | ? | 参考 | 保留 | 入口文件引用 |
| 49c | [49c_Boss原作.md](49c_Boss原作.md) | Boss 原作对照（水月与深蓝之树） | ? | 参考 | 保留 | 入口文件引用 |
| 49d | [49d_类幸存者Boss.md](49d_类幸存者Boss.md) | 类幸存者游戏的 Boss 设计参考 | ? | 参考 | 保留 | Boss 设计参考 |
| 49e | [49e_奶位分类.md](49e_奶位分类.md) | 奶位分类方案（已定：用户 9/30 定 C + 塞雷娅净化 + 招募加权关） | ? | 已被取代 | 归档 | 9/30 已定 |
| 49f | [49f_灯标点燃调整方案.md](49f_灯标点燃调整方案.md) | 引航灯标「点燃难」三种设计调整比较（玩法系统，2026-09-30，方案稿，未改代码） | ? | 已被取代 | 归档 |  |
| 49g | [49g_灯标圈内安全方案.md](49g_灯标圈内安全方案.md) | 引航灯标「圈内安全」方案（Boss与怪物 代 玩法系统，2026-10-01，方案稿，未改代码） | ? | 已被取代 | 归档 |  |
| 50 | [50_performance.md](50_performance.md) | 性能测量（测试与验收，2026-09-30） | 2026-11-17 | 现行规格 | 保留 | 283 KB 测量记录，可后续拆 |
| 53 | [53_hit_feel.md](53_hit_feel.md) | 打击感与音效：一轮审计与收口（2026-10-10） | 2026-10-11 | 现行规格 | 保留 |  |
| 54 | [54_vfx_pass.md](54_vfx_pass.md) | 画面特效二轮：环境与事件特效（2026-10-10） | 2026-10-11 | 一次性报告·审片·实测 | 归档 |  |
| 55 | [55_code_audit.md](55_code_audit.md) | 架构与代码冗余审计（2026-10-10） | 2026-11-18 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 56 | [56_beacon_approach.md](56_beacon_approach.md) | 引航灯标「去不去」机制级方案（玩法系统，2026-10-11，方案稿；§5 原型已实装，缺省关；§6 28 局筛：D 过线进 112 局；§ | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 57 | [57_relics_impl.md](57_relics_impl.md) | 剩余 129 件藏品实装方案（2026-10-11） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 58 | [58_operator_ui_concept.md](58_operator_ui_concept.md) | 干员选择 / 干员图鉴 概念图（参考《明日方舟》干员界面） | 2026-10-11 | 一次性报告·审片·实测 | 归档 |  |
| 59 | [59_batch3_operators.md](59_batch3_operators.md) | 第三批干员技能设计（浊心斯卡蒂 / 德克萨斯 / 星熊 / 能天使 / 安洁莉娜） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 60 | [60_skill_tag_catalog.md](60_skill_tag_catalog.md) | 原作技能 / 天赋 / 特性词汇表 → 本作干员积木（2026-10-11） | 2026-10-11 | 现行规格 | 保留 |  |
| 61 | [61_operator_blocks.md](61_operator_blocks.md) | 干员积木规格（数据驱动干员 第一步，2026-10-11） | 2026-11-18 | 现行规格 | 保留（并入 spec/operator） |  |
| 62 | [62_ui_motion.md](62_ui_motion.md) | 界面动效系统（全界面推广，每个界面一种招牌动效） | 2026-10-28 | 现行规格 | 保留（并入 spec/ui） |  |
| 63 | [63_batch3_art_brief.md](63_batch3_art_brief.md) | 第三批干员美术指令（给 Codex） | 2026-11-18 | Codex 单 | 归档 |  |
| 64 | [64_batch5_art_acceptance.md](64_batch5_art_acceptance.md) | 美术验收：第三批干员帧条 squad_batch5（2026-10-11） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 65 | [65_relic_audit.md](65_relic_audit.md) | 藏品描述与数值审计（2026-10-11） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 66 | [66_codex_fx_brief_skalter.md](66_codex_fx_brief_skalter.md) | Codex 特效单：浊心斯卡蒂 S3 地面大漩涡（2026-10-11） | 2026-11-18 | Codex 单 | 归档 |  |
| 67 | [67_title_redesign_concept.md](67_title_redesign_concept.md) | 标题页 / 局外菜单 C4' 改版概念 | 2026-10-28 | 一次性报告·审片·实测 | 归档 |  |
| 68 | [68_contracts.md](68_contracts.md) | 潮汐合约：危机合约式自选难度（设计 + 概念，2026-10-12） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 69 | [69_codex_rework_1012.md](69_codex_rework_1012.md) | Codex 返修总单（2026-10-12） | 2026-11-18 | Codex 单 | 归档 |  |
| 70 | [70_codex_fx_texas_rain.md](70_codex_fx_texas_rain.md) | Codex 特效单：德克萨斯「剑雨」（2026-10-12） | 2026-11-18 | Codex 单 | 归档 |  |
| 71 | [71_is3_levels.md](71_is3_levels.md) | 潮位阶梯：水月肉鸽式逐级难度（设计 + 概念，2026-10-12） | 2026-10-22 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 72 | [72_operator_stat_audit.md](72_operator_stat_audit.md) | 72 干员初始数值审计（10-12） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| 73 | [73_codex_idle_rework_1012.md](73_codex_idle_rework_1012.md) | Codex 返修单：第三批五人待机动画（2026-10-12） | 2026-11-18 | Codex 单 | 归档 |  |
| 74 | [74_relic_late_value_and_lifesteal.md](74_relic_late_value_and_lifesteal.md) | 藏品后期价值审计 + 吸血藏品设计（2026-10-12） | 2026-10-23 | 一次性报告·审片·实测 | 归档 |  |
| 76 | [76_language_style.md](76_language_style.md) | 76 游戏内语言风格规范（约束，必须遵守） | 2026-11-18 | 现行规格 | 保留（并入 spec/text） | 入口文件引用；全文仍是约束 |
| 77 | [77_run_stats.md](77_run_stats.md) | 作战记录（局终统计界面） | 2026-11-01 | 现行规格 | 保留 |  |
| 79 | [79_op_dummy_table.md](79_op_dummy_table.md) | 干员木桩表（理论预算） | 2026-10-14 | 现行规格 | 保留（并入 spec/balance） |  |
| 80 | [80_ab_method.md](80_ab_method.md) | 80 平衡对照口径：置信区间 + 同种子配对（2026-10-12） | 2026-10-12 | 现行规格 | 保留（并入 spec/balance） | 口径已进卡；原文留作工具说明 |
| 82 | [82_sustain_gap.md](82_sustain_gap.md) | 82 无医疗编队 6–9 分钟暴毙：诊断与修复（2026-10-13） | 2026-10-15 | 一次性报告·审片·实测 | 归档 |  |
| 83 | [83_squad_sustain_and_dash.md](83_squad_sustain_and_dash.md) | 83 入队回复台阶、升级卡改版与冲刺卡（2026-10-13） | 2026-10-13 | 现行规格 | 保留 |  |
| 84 | [84_codex_ulpianus_facing.md](84_codex_ulpianus_facing.md) | Codex 返修单：乌尔比安 + 推进之王待机条朝向（2026-10-13） | 2026-11-18 | Codex 单 | 归档 |  |
| 87 | [87_art_spec.md](87_art_spec.md) | 人物帧条统一规格（干员 / 博士 / 敌人，唯一权威版） | 2026-11-18 | 现行规格 | 保留（并入 spec/art） | 入口文件引用 |
| 88 | [88_medic_gap.md](88_medic_gap.md) | 88 有医疗 / 无医疗编队的差距：诊断与方案（2026-10-13） | 2026-10-15 | 一次性报告·审片·实测 | 归档 |  |
| 89 | [89_toy_cloud_save.md](89_toy_cloud_save.md) | 89 B站 Toy 云存档 | 2026-11-16 | 现行规格 | 保留 |  |
| 90 | [90_codex_toy_cover.md](90_codex_toy_cover.md) | Codex 美术单：B站 Toy 封面与图标（2026-10-13） | 2026-11-08 | Codex 单 | 归档 |  |
| 91 | [91_elite_forms.md](91_elite_forms.md) | 精英化攻击形态（18 名干员，已审定 2026-10-13） | 2026-11-23 | 现行规格 | 保留（并入 spec/operator） |  |
| 92 | [92_codex_angelina_float.md](92_codex_angelina_float.md) | Codex 美术单：安洁莉娜「反重力」浮空帧条（2026-10-13） | 2026-11-18 | Codex 单 | 归档 |  |
| 93 | [93_codex_elite_forms_art.md](93_codex_elite_forms_art.md) | Codex 美术单：精英化攻击形态（精一 / 精二）全套素材（2026-10-13，按 10-13 审定更新） | 2026-11-18 | Codex 单 | 归档 |  |
| 94 | [94_codex_enemy_redraw.md](94_codex_enemy_redraw.md) | Codex 美术单：普通怪物与精英怪物重画（2026-10-14） | 2026-10-28 | Codex 单 | 归档 |  |
| 95 | [95_boss_moves.md](95_boss_moves.md) | Boss 招式与特效改版设计稿（每 Boss 4 招，2026-10-14） | 2026-11-18 | 现行规格 | 保留（并入 spec/boss） |  |
| 96 | [96_codex_enemy_attack_fx.md](96_codex_enemy_attack_fx.md) | Codex 美术单：普通怪 / 精英怪攻击特效（2026-10-14） | 2026-10-28 | Codex 单 | 归档 |  |
| 97 | [97_codex_operator_fixes.md](97_codex_operator_fixes.md) | Codex 美术单：干员存量修整（2026-10-14） | 2026-10-16 | Codex 单 | 归档 |  |
| 98 | [98_sprite_standard.md](98_sprite_standard.md) | 角色与怪物立绘统一标准（v2，2026-10-14） | 2026-11-18 | 现行规格 | 保留（并入 spec/art） | 入口文件引用；§3 干员行 / §6 已过时 |
| 99 | [99_bilibili_toy_faq.md](99_bilibili_toy_faq.md) | B 站 Toy 开发者 FAQ（官方答疑帖存档，更新至 2026-10-09） | 2026-10-15 | 参考 | 保留 |  |
| 100 | [100_store_copy.md](100_store_copy.md) | 商店页文案与改名候选（2026-10-14，文案；§2 itch 三语 11-15 重写，同日加韩语成四语） | 2026-11-15 | 设计稿 | 保留 | rename_game.py 按路径读 |
| 101 | [101_arch_audit_1015.md](101_arch_audit_1015.md) | 代码框架审计与 C++ 预留方案（架构，2026-10-15） | 2026-10-17 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 101a | [101a_op_enemy_access.md](101a_op_enemy_access.md) | docs/101 附表 A：干员侧对敌人数据的直接访问（逐处清单） | 2026-10-15 | 参考 | 归档 | 101 附表 |
| 102 | [102_rename_plan.md](102_rename_plan.md) | 改名预案：界面影响清单与 tools/rename_game.py（界面与美术，2026-10-15，协调人派） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 103 | [103_body_templates.md](103_body_templates.md) | 像素人物体型模板（界面与美术，2026-10-15） | 2026-10-15 | 现行规格 | 保留（并入 spec/art） | §3「64」作废 |
| 104 | [104_pixel_pipeline.md](104_pixel_pipeline.md) | 104 干员像素素材流程规范（Codex 制作 + 本项目验收） | 2026-10-28 | 现行规格 | 保留（并入 spec/art） |  |
| 105 | [105_op_anim_arch_for_codex.md](105_op_anim_arch_for_codex.md) | 105 干员动画接口：现状架构与交给 Codex 的改造说明（2026-10-17） | 2026-10-20 | Codex 单 | 归档 |  |
| 106 | [106_codebase_overview_for_codex.md](106_codebase_overview_for_codex.md) | 106 代码架构总览（给 Codex 改代码用，2026-10-17） | 2026-10-20 | 现行规格 | 保留 | 入口文件引用（Codex 改代码） |
| 107 | [107_summon_visual_alignment.md](107_summon_visual_alignment.md) | 107 召唤物原生美术与运行时对齐（2026-10-20） | 2026-10-21 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 108 | [108_operator_runtime_arch.md](108_operator_runtime_arch.md) | 108 干员动画运行时架构（现行，2026-10-20；同日标准化收口见 §12） | 2026-10-24 | 现行规格 | 保留 |  |
| 109 | [109_meta_progression.md](109_meta_progression.md) | 局外成长：调研与方案（设计，v3 2026-10-22） | 2026-10-28 | 设计稿 | 保留 |  |
| 111 | [111_balance_1021.md](111_balance_1021.md) | 111 新美术接入后的干员 / 怪物数值复核（2026-10-21） | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 112 | [112_camera_zoom_brightness.md](112_camera_zoom_brightness.md) | 112 战斗镜头拉远 + 全局亮度候选（10-21） | 2026-10-21 | 一次性报告·审片·实测 | 归档 |  |
| 113 | [113_sfx_audit.md](113_sfx_audit.md) | 113 干员音效盘点与调整（10-21） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 114 | [114_command_mode.md](114_command_mode.md) | 114 指挥模式（第 1 步原型） | 2026-11-16 | 设计稿 | 保留 |  |
| 115 | [115_boss_portrait_candidates.md](115_boss_portrait_candidates.md) | Boss 登场名片头像 — 现状、候选与候选 A 实现（2026-10-21） | 2026-10-22 | 一次性报告·审片·实测 | 归档 |  |
| 116 | [116_curve_audit.md](116_curve_audit.md) | 116 玩家 / 怪物成长曲线审计（2026-10-21，只出方案不改数） | 2026-10-22 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 117 | [117_boss_pacing_audit.md](117_boss_pacing_audit.md) | 后期 Boss 垃圾时间审计（2026-10-21，只出方案不改数） | 2026-10-21 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 118 | [118_op_response_actions.md](118_op_response_actions.md) | 118 干员响应动作（设计稿） | 2026-10-29 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 119 | [119_build_progression_plan.md](119_build_progression_plan.md) | 升级、招募与藏品构筑改进方案（Claude 实施交接） | 2026-10-21 | 一次性报告·审片·实测 | 归档 |  |
| 120 | [120_build_branch_p1.md](120_build_branch_p1.md) | 分支培养实施记录（docs/119 §4.1 / §4.2；P1 试点 4 人 + P2 其余 14 人） | 2026-10-21 | 一次性报告·审片·实测 | 归档 |  |
| 121 | [121_audio_shrink.md](121_audio_shrink.md) | 121 网页包压音频（10-21） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 122 | [122_op_lappland.md](122_op_lappland.md) | 拉普兰德 `lappland` 设计稿与数值（近卫 · 领主） | 2026-10-25 | 设计稿 | 保留 | 干员设计稿 |
| 123 | [123_op_gladiia.md](123_op_gladiia.md) | 歌蕾蒂娅 `gladiia` 设计稿与数值（特种 · 钩索师 · 深海猎人） | 2026-10-21 | 设计稿 | 保留 | 干员设计稿 |
| 124 | [124_headhunt_design.md](124_headhunt_design.md) | 干员寻访（局外解锁）：界面、动效与美术（设计稿） | 2026-10-28 | 设计稿 | 保留 |  |
| 125 | [125_ak_ui_study.md](125_ak_ui_study.md) | 明日方舟界面设计调研与结算 / 寻访两屏重做（设计稿） | 2026-10-24 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 126 | [126_arch_review_1022.md](126_arch_review_1022.md) | 架构复审：模块化扩展与耦合（架构，2026-10-22） | 2026-10-22 | 一次性报告·审片·实测 | 归档 |  |
| 127 | [127_art_ta_review_1023.md](127_art_ta_review_1023.md) | 美术 TA 审阅（10-23，main 0ab900ea） | 2026-10-23 | 一次性报告·审片·实测 | 归档 |  |
| 128 | [128_op_1x_redraw_move_attack.md](128_op_1x_redraw_move_attack.md) | 128 干员 1 倍头像素（Codex 单）+ 1 倍帧条 / 移动攻击现状 | 2026-10-29 | Codex 单 | 归档 |  |
| 129 | [129_op_texas_rework.md](129_op_texas_rework.md) | 德克萨斯普攻重设计（10-23 用户「自动冲刺太晕」；10-24 拍板方案 A「阻挡」） | 2026-10-25 | 一次性报告·审片·实测 | 归档 |  |
| 129 | [129_ulpianus_s3_charge.md](129_ulpianus_s3_charge.md) | 乌尔比安 S3「必须开辟的通路」冲锋 + 歌蕾蒂娅钩索拉人修复（10-24） | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 130 | [130_fx_audit.md](130_fx_audit.md) | 光学观感开启时的老特效盘点（10-24，架构） | 2026-10-24 | 一次性报告·审片·实测 | 归档 |  |
| 131 | [131_cleanup_inventory.md](131_cleanup_inventory.md) | 交接前清理盘点（10-24，架构） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 132 | [132_handoff_1024.md](132_handoff_1024.md) | 132 交接手册（2026-10-26 晚版，协调人写；换账号 / 换模型接手先读这一页） | 2026-11-25 | 已被取代 | 归档 | → 409 |
| 133 | [133_supply_crates.md](133_supply_crates.md) | 133 补给箱回血（claude/supply-crates，10-24） | 2026-10-24 | 一次性报告·审片·实测 | 归档 |  |
| 136 | [136_pixel_particle_template.md](136_pixel_particle_template.md) | 136 像素粒子模板（特效粒子化规范，样板：刀光第四版） | 2026-10-27 | 现行规格 | 保留（并入 spec/fx） |  |
| 137 | [137_boss_flash.md](137_boss_flash.md) | 137 最终 Boss 战频闪：测量与修复（10-24） | 2026-10-24 | 一次性报告·审片·实测 | 归档 |  |
| 138 | [138_material_grains_review.md](138_material_grains_review.md) | 138 材质颗粒验收（Codex codex/particle-materials @ 7289a73dc，10-24） | 2026-10-25 | Codex 单 | 归档 |  |
| 139 | [139_look_nausea.md](139_look_nausea.md) | 139 画面「恶心 / 粘腻」排查（10-24） | 2026-11-03 | 一次性报告·审片·实测 | 归档 |  |
| 140 | [140_op_anim_audit.md](140_op_anim_audit.md) | 140 干员动作审计：出手对时、攻速、跑动步频、星熊格挡、塞雷娅 S3（2026-10-24） | 2026-10-30 | 一次性报告·审片·实测 | 归档 |  |
| 142b | [142b_boss_axis.md](142b_boss_axis.md) | Boss 改版方案 B：每只一个主轴 + 合并 A 的新弹幕（10-25，待用户审；已按自动攻击核过） | 2026-11-18 | 现行规格 | 保留（并入 spec/boss / bullets） | §1 通用规则、§8.4 专属色进卡 |
| 143 | [143_ulpianus_charge_fx.md](143_ulpianus_charge_fx.md) | 乌尔比安 S3 冲锋特效（像素颗粒，10-24） | 2026-10-25 | 一次性报告·审片·实测 | 归档 |  |
| 144 | [144_endfield_wheel_style.md](144_endfield_wheel_style.md) | 指挥圆盘：终末地风格 | 2026-10-24 | 已被取代 | 归档 | 用户 11-23 定作废 |
| 145 | [145_enemy_canon_and_reach.md](145_enemy_canon_and_reach.md) | 145 小怪原作核对 + 攻击范围加强方案 | 2026-11-18 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 146 | [146_difficulty_curve_1025.md](146_difficulty_curve_1025.md) | 146 难度曲线复查（10-25，只量不改数） | 2026-10-25 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 147 | [147_lamp_mire.md](147_lamp_mire.md) | 147 灯火与溟痕（方案 B） | 2026-10-25 | 一次性报告·审片·实测 | 归档 |  |
| 150 | [150_hunt_into_hordes.md](150_hunt_into_hordes.md) | 150 围猎并入大群 + 难度曲线 A / B（10-25） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 151 | [151_skill_need_enemy.md](151_skill_need_enemy.md) | 自动技能「范围内没有敌人不放」全员统一（10-25） | 2026-10-25 | 一次性报告·审片·实测 | 归档 |  |
| 153 | [153_attack_scale.md](153_attack_scale.md) | 攻速整条缩放：去掉动作窗口 / 出手间隔的下限（10-25） | 2026-10-25 | 一次性报告·审片·实测 | 归档 |  |
| 154 | [154_node_cards.md](154_node_cards.md) | 翻节点卡：多结局选路正式方案（10-25 定稿，待开工） | 2026-11-18 | 设计稿 | 保留 |  |
| 155 | [155_mire_trail_fix.md](155_mire_trail_fix.md) | 155 溟痕「一下子一长串，然后就不动了」修复 | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 156 | [156_event_cg.md](156_event_cg.md) | 事件插图：原作 CG 像素重构调研（10-26） | 2026-10-29 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 157 | [157_spotlight_tour.md](157_spotlight_tour.md) | 157 首局聚光框引导 + 到点小提示 | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 158 | [158_horde_stuck_fix.md](158_horde_stuck_fix.md) | 158 「怪物身上冒着红光卡在原地」修复 | 2026-10-27 | 一次性报告·审片·实测 | 归档 |  |
| 159 | [159_assault_dash.md](159_assault_dash.md) | 突击模式队友低频自冲刺（10-26） | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 160 | [160_op_synergy_design.md](160_op_synergy_design.md) | 160 干员连携技（设计稿，10-26，只出方案、未改代码） | 2026-10-26 | 设计稿 | 保留 | 连携关系对（O10） |
| 160 | [160_run_trail_colors.md](160_run_trail_colors.md) | 跑动拖尾的干员代表色（10-26） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 161 | [161_elite_squad.md](161_elite_squad.md) | 161 紧急作战改「精英小队」 | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 162 | [162_swap_frequency.md](162_swap_frequency.md) | 后期换人频率（10-26） | 2026-10-26 | 一次性报告·审片·实测 | 归档 |  |
| 163 | [163_visible_build_growth.md](163_visible_build_growth.md) | 可见成长藏品（设计稿）：投射物 +1 / 近战范围与剑气 / 召唤物 +1 | 2026-10-27 | 一次性报告·审片·实测 | 归档 |  |
| 163b | [163b_build_rework_plan_codex.md](163b_build_rework_plan_codex.md) | 163B · 七条流派完整改造方案 v2（审阅稿） | 2026-11-06 | Codex 单 | 归档 |  |
| 163c | [163c_relic_inventory_codex.json](163c_relic_inventory_codex.json) | 163c_relic_inventory_codex.json | 2026-10-27 | Codex 单 | 归档 |  |
| 163c | [163c_relic_inventory_codex.md](163c_relic_inventory_codex.md) | 163A · 全量藏品分类与改造审阅底表 | 2026-11-18 | Codex 单 | 归档 |  |
| 163d | [163d_build_fusion.md](163d_build_fusion.md) | 163D · 构筑改造融合稿：Codex 163B 七条流派 × Claude 可见成长 7 件 | 2026-11-18 | Codex 单 | 归档 |  |
| 164 | [164_suno_layers.md](164_suno_layers.md) | Suno 整首分层配乐（10-27） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 165 | [165_final_boss_complete_1027.md](165_final_boss_complete_1027.md) | 最终 Boss 完整改造与联动修正（2026-10-27） | 2026-11-18 | 设计稿 | 保留 |  |
| 169 | [169_knight_combos_1027.md](169_knight_combos_1027.md) | 骑士攻击连段 | 2026-10-28 | 设计稿 | 保留 |  |
| 170 | [170_paranoia_combos_1027.md](170_paranoia_combos_1027.md) | 偏执泡影连携攻势与弹幕图案（2026-10-27） | 2026-10-29 | 设计稿 | 保留 |  |
| 171 | [171_saints_1027.md](171_saints_1027.md) | 171 圣徒伊比利亚 / 圣徒卡门：出招组、连携与分级弹幕（10-27） | 2026-10-28 | 设计稿 | 保留 |  |
| 172 | [172_elite_catchup.md](172_elite_catchup.md) | 173 精英化落后补偿（10-27） | 2026-10-28 | 一次性报告·审片·实测 | 归档 |  |
| 173 | [173_ishar_combos_1027.md](173_ishar_combos_1027.md) | 伊莎玛拉二阶段连段与图案弹幕（2026-10-27） | 2026-11-18 | 设计稿 | 保留 |  |
| 174 | [174_izumik_combos_1027.md](174_izumik_combos_1027.md) | 伊祖米克：分幕连携、专属弹幕与拦截通道（2026-10-27） | 2026-11-02 | 设计稿 | 保留 |  |
| 175 | [175_path_tide_1027.md](175_path_tide_1027.md) | 170 塑路者 / 接潮组：弹幕图案、连段与粒子预警（10-27） | 2026-10-28 | 设计稿 | 保留 |  |
| 177 | [177_boss_bench.md](177_boss_bench.md) | 170 Boss 单场测试台（2026-10-27） | 2026-10-30 | 现行规格 | 保留 |  |
| 178 | [178_danger_pass.md](178_danger_pass.md) | 178 难度危险感回调（claude/danger-pass，10-28） | 2026-10-28 | 一次性报告·审片·实测 | 归档 |  |
| 179 | [179_meta_first18.md](179_meta_first18.md) | 179 前 18 个细胞改成「看得见」的数值（方案，未改代码） | 2026-10-28 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 181 | [181_operator_lanes.md](181_operator_lanes.md) | 179 干员流派标签重做（设计稿，待审） | 2026-10-28 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 182 | [182_enemy_windup.md](182_enemy_windup.md) | 179 普通怪蓄力加速（claude/enemy-windup，10-28） | 2026-10-28 | 一次性报告·审片·实测 | 归档 |  |
| 183 | [183_knight_stage_plan.md](183_knight_stage_plan.md) | 171 最后的骑士 · 分阶段方案 v2（10-28） | 2026-11-01 | 设计稿 | 保留 |  |
| 184 | [184_event_redesign.md](184_event_redesign.md) | 事件改版：有代价的取舍 + 按构筑出对口交易（10-27 设计稿；10-28 用户「都按推荐做」，P1 已实装，见 §9） | 2026-11-18 | 设计稿 | 保留 | 事件现行设计 |
| 189 | [189_asset_layout_spec.md](189_asset_layout_spec.md) | 素材目录与命名规范（10-28 定稿） | 2026-11-18 | 现行规格 | 保留（并入 spec/art） |  |
| 190 | [190_op_voice_more.md](190_op_voice_more.md) | 190 干员语音扩充（10-29） | 2026-10-29 | 一次性报告·审片·实测 | 归档 |  |
| 191 | [191_relic_pacing.md](191_relic_pacing.md) | 191 藏品节奏：来源拆分与降频 | 2026-10-29 | 一次性报告·审片·实测 | 归档 |  |
| 192 | [192_logos_s3_fx_order.md](192_logos_s3_fx_order.md) | Codex 特效单：逻各斯 S3「延异视阈」扇形咒域（2026-10-28） | 2026-11-18 | Codex 单 | 归档 |  |
| 193 | [193_integ_1029.md](193_integ_1029.md) | 193 integ-1029 整合记录 | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 194 | [194_dmg_curve.md](194_dmg_curve.md) | 194 普通怪伤害曲线平滑化（claude/dmg-curve，10-29） | 2026-10-29 | 一次性报告·审片·实测 | 归档 |  |
| 196 | [196_command_target.md](196_command_target.md) | 196 指挥模式「指点」：指定地点 / 目标进攻（方案，10-29） | 2026-10-30 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 197 | [197_relic_taxonomy.md](197_relic_taxonomy.md) | 197 藏品分类统一成一套（映射表，待审） | 2026-10-29 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 199 | [199_bal_audit.md](199_bal_audit.md) | docs/199 balance 旋钮对账（10-29，claude/bal-audit） | 2026-10-29 | 一次性报告·审片·实测 | 归档 |  |
| 199 | [199_ult_proto.md](199_ult_proto.md) | 199 终结技 · 连携技 · 连携终结技 原型（第一步） | 2026-11-06 | 设计稿 | 保留 | 终结技接法（O9） |
| 200 | [200_telemetry_plan.md](200_telemetry_plan.md) | 数据埋点：死因分析与补洞提案 | 2026-10-29 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 201 | [201_difficulty_calibration.md](201_difficulty_calibration.md) | 201 难度校准（终结技 + 连携版，10-30） | 2026-11-03 | 一次性报告·审片·实测 | 归档 |  |
| 201 | [201_final_boss_weak_diag.md](201_final_boss_weak_diag.md) | 201 最终 Boss「太弱」诊断与加伤（10-29） | 2026-10-31 | 一次性报告·审片·实测 | 归档 |  |
| 202 | [202_growth_mechanics.md](202_growth_mechanics.md) | 成长节点去数值化（设计稿，20 人，待审） | 2026-10-29 | 设计稿 | 保留 | 成长节点（O8） |
| 203 | [203_relic_trim.md](203_relic_trim.md) | 203 藏品精简方案（定稿，实装中） | 2026-10-30 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 204 | [204_test_system_plan.md](204_test_system_plan.md) | 测试体系方案（模块化快检 + 对账 + 图校验） | 2026-10-30 | 现行规格 | 保留 |  |
| 205 | [205_ult_audio.md](205_ult_audio.md) | 205 终结技语音挑选与专属音效 | 2026-11-02 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 206 | [206_boss_fx_particles.md](206_boss_fx_particles.md) | 206 Boss 弹与招式粒子化（特效单） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 209 | [209_squad_command_v2.md](209_squad_command_v2.md) | 209 小队指挥 v2：战术姿态 · 连携重设计 · 终结技慢动作瞄准 | 2026-11-01 | 设计稿 | 保留 | 连携（O10） |
| 211 | [211_ui_audit_1101.md](211_ui_audit_1101.md) | 211 界面与交互巡检（11-01） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 212 | [212_boss_checkup_1101.md](212_boss_checkup_1101.md) | 212 Boss 体检（11-01）：击杀用时、按招式承伤、骑士弧斩命中率 | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 213 | [213_ui_audit2_1101.md](213_ui_audit2_1101.md) | 213 界面巡检第二轮（11-01） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 214 | [214_art_audit_1101.md](214_art_audit_1101.md) | 214 美术巡检（11-01） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 215 | [215_combat_visual_audit_1101.md](215_combat_visual_audit_1101.md) | 215 局内战斗画面巡检（11-01） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 216 | [216_ult_review_1101.md](216_ult_review_1101.md) | 216 终结技审查（11-01） | 2026-11-03 | 一次性报告·审片·实测 | 归档 |  |
| 217 | [217_bond_link.md](217_bond_link.md) | 217 羁绊连携（连携 v2 第二期，docs/209 §2.3） | 2026-11-02 | 一次性报告·审片·实测 | 归档 |  |
| 218 | [218_relic_ingot_1101.md](218_relic_ingot_1101.md) | 218 源石锭藏品：商店按售价保底（11-01） | 2026-11-01 | 一次性报告·审片·实测 | 归档 |  |
| 219 | [219_onboarding.md](219_onboarding.md) | 219 新手引导：演示局 + 当下提示卡 + 实时小演示（11-01） | 2026-11-08 | 现行规格 | 保留 |  |
| 220 | [220_wisadel_fx_calm.md](220_wisadel_fx_calm.md) | 220 维什戴尔收特效（11-01） | 2026-11-02 | 一次性报告·审片·实测 | 归档 |  |
| 221 | [221_late_game_readability_1102.md](221_late_game_readability_1102.md) | 221 后期实战画面巡检（11-02） | 2026-11-02 | 一次性报告·审片·实测 | 归档 |  |
| 222 | [222_hud_redesign_1102.md](222_hud_redesign_1102.md) | 222 局内 HUD 重新设计：方向稿（11-02） | 2026-11-05 | 现行规格 | 保留（并入 spec/ui） | §17–§18 指挥台现行 |
| 222 | [222_lamp_tiers_1102.md](222_lamp_tiers_1102.md) | 222 灯火三档（11-02） | 2026-11-03 | 一次性报告·审片·实测 | 归档 |  |
| 224 | [224_fly_up_audit_1102.md](224_fly_up_audit_1102.md) | 224 「突然向上飞走」排查（11-02） | 2026-11-02 | 一次性报告·审片·实测 | 归档 |  |
| 226 | [226_late_render_layers.md](226_late_render_layers.md) | 226 后期渲染层三件（11-02） | 2026-11-03 | 一次性报告·审片·实测 | 归档 |  |
| 240 | [240_lamp_relics_1103.md](240_lamp_relics_1103.md) | 灯火藏品改成持续效果（11-03） | 2026-11-03 | 一次性报告·审片·实测 | 归档 |  |
| 243 | [243_late_game_diag_1105.md](243_late_game_diag_1105.md) | 243 后期攻击不显眼 / 依赖终结技清屏 诊断（11-05） | 2026-11-04 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 244 | [244_elite_mark_v2.md](244_elite_mark_v2.md) | 精英标识去红描边（审阅开关） | 2026-11-04 | Codex 单 | 归档 |  |
| 245 | [245_fx_recipe_pilot_1105.md](245_fx_recipe_pilot_1105.md) | 245 运行时攻击特效配方 · 逻各斯 / 推进之王试点（11-05） | 2026-11-06 | 已被取代 | 归档 |  |
| 246 | [246_placeables_redraw_1105.md](246_placeables_redraw_1105.md) | 支援放置物重画：地雷 / 轰隆隆 / 防暴桩（11-05） | ? | 一次性报告·审片·实测 | 归档 |  |
| 246 | [246_pxplane_skadi_1105.md](246_pxplane_skadi_1105.md) | 246 pixelfx「转平面」试验 · 斯卡蒂（11-05） | 2026-11-05 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 247 | [247_late_read_b1.md](247_late_read_b1.md) | 247 后期可读性第一批（11-05） | 2026-11-04 | 一次性报告·审片·实测 | 归档 |  |
| 248 | [248_late_power_ab.md](248_late_power_ab.md) | 248 后期打得动：形状随成长 + 形状卡 数值原型与云端 A/B（11-05） | 2026-11-04 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 249 | [249_elite_moment.md](249_elite_moment.md) | 249 成长看得见：精英化时刻 + 看得见的节点（11-05） | 2026-11-04 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 250 | [250_ult_rebalance_ab.md](250_ult_rebalance_ab.md) | 250 终结技重新定位 A/B（11-05） | 2026-11-06 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 251 | [251_late_read_b2_1105.md](251_late_read_b2_1105.md) | 251 后期可读性第二批：V4 照地光分账 / V9 地面光环只画边 / V10 拥挤压暗环境（11-05） | 2026-11-04 | 一次性报告·审片·实测 | 归档 |  |
| 252 | [252_solo_carry_1105.md](252_solo_carry_1105.md) | 单 C：自动招募可婉拒 + 单人局胜率小样（11-05） | 2026-11-04 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 254 | [254_pxplane_hoshiguma_1105.md](254_pxplane_hoshiguma_1105.md) | 254 pixelfx「转平面」· 星熊（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 255 | [255_pxplane_lumen_1105.md](255_pxplane_lumen_1105.md) | 255 pixelfx「转平面」· 流明（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 256 | [256_gcp_render.md](256_gcp_render.md) | 256 GCP 出图流程：本机只写代码，截图与录像放 GCP（11-05） | 2026-11-05 | 现行规格 | 保留 |  |
| 257 | [257_pxplane_texas_1105.md](257_pxplane_texas_1105.md) | 257 pixelfx「转平面」· 德克萨斯（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 258 | [258_pxplane_logos_1105.md](258_pxplane_logos_1105.md) | 258 pixelfx「转平面」· 逻各斯（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 259 | [259_pxplane_eyjafjalla_1105.md](259_pxplane_eyjafjalla_1105.md) | 259 pixelfx「转平面」· 艾雅法拉（11-05） | 2026-11-05 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 260 | [260_pxplane_skalter_1105.md](260_pxplane_skalter_1105.md) | 260 pixelfx「转平面」· 浊心斯卡蒂（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 261 | [261_pxplane_mizuki_1105.md](261_pxplane_mizuki_1105.md) | 261 pixelfx「转平面」· 水月（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 262 | [262_pxplane_exusiai_1105.md](262_pxplane_exusiai_1105.md) | 262 pixelfx「转平面」· 能天使（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 263 | [263_pxplane_gladiia_1105.md](263_pxplane_gladiia_1105.md) | 263 pixelfx「转平面」· 歌蕾蒂娅（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 264 | [264_pxplane_siege_1105.md](264_pxplane_siege_1105.md) | 264 pixelfx「转平面」· 推进之王（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 265 | [265_pxplane_kaltsit_1105.md](265_pxplane_kaltsit_1105.md) | 265 pixelfx「转平面」· 凯尔希 + Mon3tr（11-05，第四批） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 266 | [266_pxplane_ulpianus_1105.md](266_pxplane_ulpianus_1105.md) | 266 pixelfx「转平面」· 乌尔比安（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 267 | [267_pxplane_angelina_1105.md](267_pxplane_angelina_1105.md) | 267 pixelfx「转平面」· 安洁莉娜（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 268 | [268_pxplane_specter_1105.md](268_pxplane_specter_1105.md) | 268 pixelfx「转平面」· 归溟幽灵鲨（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 269 | [269_pxplane_saria_1105.md](269_pxplane_saria_1105.md) | 269 pixelfx「转平面」· 塞雷娅（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 270 | [270_fx_light_particle_standard.md](270_fx_light_particle_standard.md) | 270 特效光感 + 粒子感统一标准（px_plane 体检，11-05） | 2026-11-05 | 现行规格 | 保留（并入 spec/fx） |  |
| 271 | [271_pxplane_suzuran_1105.md](271_pxplane_suzuran_1105.md) | 271 pixelfx「转平面」· 铃兰（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 272 | [272_pxplane_irene_1105.md](272_pxplane_irene_1105.md) | 272 pixelfx「转平面」· 艾丽妮（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 273 | [273_pxplane_lappland_1105.md](273_pxplane_lappland_1105.md) | 273 pixelfx「转平面」· 拉普兰德（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 274 | [274_pxplane_wisadel_1105.md](274_pxplane_wisadel_1105.md) | 274 pixelfx「转平面」· 维什戴尔（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 275 | [275_ult_px_irene_1105.md](275_ult_px_irene_1105.md) | 275 终结技画面转平面试点 · 艾丽妮「宣判」（11-05） | 2026-11-06 | 一次性报告·审片·实测 | 归档 | pixelfx 11-05 整批被否 |
| 276 | [276_english_localization.md](276_english_localization.md) | 276 英文版本地化方案（第一步：摸底 + 方案 + 术语表，待用户定） | 2026-11-15 | 设计稿 | 保留 |  |
| 277 | [277_english_preview.md](277_english_preview.md) | 277 英文版对照样张（干员 + 怪物，20 条） | 2026-11-05 | 工具输出 | 保留 | tools/l10n/preview.py 按路径写 |
| 278 | [278_english_overflow.md](278_english_overflow.md) | 278 英文超框预检：前 30 条（干员 + 怪物） | 2026-11-05 | 工具输出 | 保留 | overflow_check.py 按路径写 |
| 279 | [279_audio_source_inventory.md](279_audio_source_inventory.md) | 279 音频来源清单（11-05，备查） | 2026-11-16 | 参考 | 保留 |  |
| 280 | [280_ult_art_gap_1105.md](280_ult_art_gap_1105.md) | 280 终结技 × 新美术差异盘点（20 人，11-05） | 2026-11-06 | 现行规格 | 保留（并入 spec/fx） | 只 §6 现行 |
| 282 | [282_bond_non_numeric.md](282_bond_non_numeric.md) | 羁绊不只是数值：盘点与玩法差异方案（设计稿，11-06） | 2026-11-06 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 283 | [283_mid_boss_visibility.md](283_mid_boss_visibility.md) | 中期 Boss 不够显眼：诊断与改法（设计稿，11-06） | 2026-11-06 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 284 | [284_magnet_visibility_and_guide_copy.md](284_magnet_visibility_and_guide_copy.md) | 磁铁在地图上要看得见 + 开局指南补文案（设计稿，11-06） | 2026-11-06 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 285 | [285_web_shrink_1106.md](285_web_shrink_1106.md) | 网页包体：拆账与压缩（11-06 方案为正文；10-28 再压缩评估、11-07 Toy 包白占盘点见附录） | 2026-11-18 | 参考 | 保留 | 包体预算拆账（部署先读） |
| 286 | [286_code_cleanup_1106.md](286_code_cleanup_1106.md) | 代码整理盘点与去冗余（11-06 夜） | 2026-11-12 | 一次性报告·审片·实测 | 归档 |  |
| 287 | [287_perf_mem_1106.md](287_perf_mem_1106.md) | 内存峰值与帧率：基线和前 10 个热点（11-06 夜，帧率会话，分支 claude/perf-mem-fc309b） | 2026-11-06 | 一次性报告·审片·实测 | 归档 |  |
| 288 | [288_standard_up_1106.md](288_standard_up_1106.md) | 普通难度略微调高（11-06） | 2026-11-06 | 一次性报告·审片·实测 | 归档 |  |
| 290 | [290_hud_skill_cd_1106.md](290_hud_skill_cd_1106.md) | 290 指挥台技能冷却（11-06 用户定稿） | 2026-11-06 | 一次性报告·审片·实测 | 归档 |  |
| 291 | [291_hit_feel_evo.md](291_hit_feel_evo.md) | 打击感进化：像素近战文章对照与试点（11-07） | 2026-11-07 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 292 | [292_font_weights_1106.md](292_font_weights_1106.md) | 292 界面字重对照：现在 vs 原作式（11-06） | 2026-11-06 | 一次性报告·审片·实测 | 归档 |  |
| 293 | [293_late_fx_ctrl.md](293_late_fx_ctrl.md) | 293 后期特效控制（后期画面减负）方案（11-06） | 2026-11-06 | 已被取代 | 归档 | → 398 |
| 297 | [297_lappland_pose_audit_1107.md](297_lappland_pose_audit_1107.md) | 拉普兰德「双手平举前推」帧核对（11-07） | 2026-11-06 | 一次性报告·审片·实测 | 归档 |  |
| 298 | [298_exu_prefer_visible.md](298_exu_prefer_visible.md) | 298 能天使成长节点 01「对空优先」看得见（11-06） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 298 | [298_m3_revive_badge_1106.md](298_m3_revive_badge_1106.md) | 指挥台 Mon3tr 小牌（11-06） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 299 | [299_web_fullscreen_esc_1106.md](299_web_fullscreen_esc_1106.md) | 网页版全屏与 Esc（11-06） | 2026-11-06 | 一次性报告·审片·实测 | 归档 |  |
| 301 | [301_onboard_card_v3_1107.md](301_onboard_card_v3_1107.md) | 开局指南卡按属性面板画（11-07） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 302 | [302_branch_card_desc_1107.md](302_branch_card_desc_1107.md) | 分支成长节点卡面写两条路线（11-07） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 304 | [304_doctor_sprite_audit_1107.md](304_doctor_sprite_audit_1107.md) | 304 博士帧条核查与补画派单（2026-11-07） | 2026-11-07 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 305 | [305_perf_night_1107.md](305_perf_night_1107.md) | 性能与帧率夜检（11-07 夜，帧率会话，分支 claude/perf-night-1107） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 306 | [306_boss_danmaku_touhou_1107.md](306_boss_danmaku_touhou_1107.md) | 306 Boss 弹幕东方化：样板、对比与进游戏（11-07；§8 已做进游戏，render/danmaku_v2 缺省开） | 2026-11-07 | 现行规格 | 保留（并入 spec/bullets） |  |
| 307 | [307_tracer_armor_regen_1107.md](307_tracer_armor_regen_1107.md) | 引痕者削弱 + 重装护甲（11-07） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 308 | [308_bot_human_1107.md](308_bot_human_1107.md) | 机器人 human 档：按用户真人操作习惯校准（11-07） | 2026-11-07 | 现行规格 | 保留 |  |
| 309 | [309_font_fd_toy_size_1107.md](309_font_fd_toy_size_1107.md) | 字体「fd is null」报错 + Toy 包余量（11-07，帧率会话，分支 claude/smallfix-1107） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 310 | [310_growth_node_visibility_audit.md](310_growth_node_visibility_audit.md) | 310 成长节点可视化普查（20 名干员，11-07） | 2026-11-08 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 311 | [311_feedback_entry_1107.md](311_feedback_entry_1107.md) | 311 玩家反馈入口（11-07） | 2026-11-07 | 现行规格 | 保留 |  |
| 312 | [312_low_tier_grains_1107.md](312_low_tier_grains_1107.md) | 低档加一点点粒子（11-07，帧率会话，分支 claude/lowfx-grains-1107） | 2026-11-07 | 一次性报告·审片·实测 | 归档 |  |
| 313 | [313_toy_support_reward.md](313_toy_support_reward.md) | 313 B站 Toy「支持作者」奖励（11-07） | 2026-11-16 | 现行规格 | 保留 |  |
| 315 | [315_touch_command_confirm.md](315_touch_command_confirm.md) | 312 触屏指挥：点选 → 预选 → 再点确认（11-07） | ? | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 317 | [317_toy_prelaunch_fixes.md](317_toy_prelaunch_fixes.md) | 317 Toy 首发前两项修复（11-07） | 2026-11-08 | 一次性报告·审片·实测 | 归档 |  |
| 318 | [318_toy_loader_safe_area_1108.md](318_toy_loader_safe_area_1108.md) | 318 Toy 加载页 iPhone 横屏适配（11-08） | 2026-11-08 | 一次性报告·审片·实测 | 归档 |  |
| 319 | [319_ios_mem_1108.md](319_ios_mem_1108.md) | iPhone 真机开局内存 600 MB：拆账与修法（11-08，帧率会话，分支 claude/ios-mem-1108） | 2026-11-12 | 一次性报告·审片·实测 | 归档 |  |
| 324 | [324_shop_econ_relics_1108.md](324_shop_econ_relics_1108.md) | 324 经济藏品去同质 + 货架去重（11-08） | 2026-11-08 | 一次性报告·审片·实测 | 归档 |  |
| 326 | [326_ticket_rule_1108.md](326_ticket_rule_1108.md) | 326 寻访凭证新规则与解锁节奏（11-08） | 2026-11-08 | 一次性报告·审片·实测 | 归档 |  |
| 327 | [327_pv_style_guide_1108.md](327_pv_style_guide_1108.md) | 鹰角 PV 风格规范（给本作宣传 PV 用） | 2026-11-08 | 参考 | 保留 | PV 用 |
| 327 | [327_skill_run_slide_1108.md](327_skill_run_slide_1108.md) | 技能期间滑步（11-08） | 2026-11-08 | 一次性报告·审片·实测 | 归档 |  |
| 328 | [328_medal_redesign_1108.md](328_medal_redesign_1108.md) | 蚀刻章改版（11-08） | 2026-11-08 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 331 | [331_balance_audit_1110.md](331_balance_audit_1110.md) | 331 全局数值体检（11-10 诊断；11-11 第一轮改数见 §8） | 2026-11-11 | 一次性报告·审片·实测 | 归档 |  |
| 332 | [332_mobile_late_fps_music_1111.md](332_mobile_late_fps_music_1111.md) | 手机网页重编队终局闪退 + 后半局帧率 + 终局配乐驻留（11-11） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 333 | [333_god_suite_four_bosses_1111.md](333_god_suite_four_bosses_1111.md) | 无敌包四个最终 Boss 连测（11-11） | 2026-11-12 | 一次性报告·审片·实测 | 归档 |  |
| 335 | [335_attack_anim_sync_1112.md](335_attack_anim_sync_1112.md) | 动作与攻速对齐检查（11-12） | 2026-11-12 | 一次性报告·审片·实测 | 归档 |  |
| 335 | [335_balance_check_1112.md](335_balance_check_1112.md) | 335 全局数值检查：合理范围 + 计算正确性（11-12） | 2026-11-12 | 已被取代 | 归档 | 部分 → spec/balance |
| 335 | [335_full_flow_debug_1112.md](335_full_flow_debug_1112.md) | 全流程 debug 与内存释放测试（11-12） | 2026-11-12 | 一次性报告·审片·实测 | 归档 |  |
| 337 | [337_desk_cam_fixlist_1112.md](337_desk_cam_fixlist_1112.md) | 桌面战斗镜头评估 + 全局待修清单（11-12 夜） | 2026-11-18 | 设计稿 | 归档 | 10–11 月方案，未采纳或已落地，以代码为准 |
| 339 | [339_expansion_plan_1112.md](339_expansion_plan_1112.md) | 339 未来扩展内容：轮回模式 + 藏品去上限 + 模组分支（方案存档，11-12） | 2026-11-18 | 设计稿 | 保留 | 未来扩展方案存档 |
| 340 | [340_module_branch_1105.md](340_module_branch_1105.md) | 340 模组分支：精二二选一原作模组（方案，11-05） | 2026-11-12 | 设计稿 | 保留 | 未来扩展方案存档 |
| 349 | [349_android_bili_touch_crash_1116.md](349_android_bili_touch_crash_1116.md) | 安卓 B站 App「拖不动 / 首局十几秒退出」（11-16，分支 claude/mystifying-ptolemy-eae9e1，基于  | 2026-11-16 | 一次性报告·审片·实测 | 归档 |  |
| 350 | [350_keybinds_1116.md](350_keybinds_1116.md) | 350 自由更改键位（11-16） | 2026-11-16 | 现行规格 | 保留 |  |
| 353 | [353_wisadel_ult_flashy_1117.md](353_wisadel_ult_flashy_1117.md) | 维什戴尔终结技「更华丽」原型（11-17） | 2026-11-17 | 一次性报告·审片·实测 | 归档 |  |
| 355 | [355_desk_web_perf_1117.md](355_desk_web_perf_1117.md) | B站 Toy 网页版电脑端内存与帧率（11-17 夜，分支 claude/awesome-swanson-8672bf，基于 main 6a | 2026-11-17 | 一次性报告·审片·实测 | 归档 |  |
| 356 | [356_full_qa_1117.md](356_full_qa_1117.md) | 356 全面体检 11-17（V2.2 → main 1f8772b20） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| 357 | [357_theme_modularity_1117.md](357_theme_modularity_1117.md) | 357 第二个肉鸽主题能否模块化：代码调研（11-17） | 2026-11-17 | 设计稿 | 保留 |  |
| 358 | [358_is1_phantom_theme_research_1117.md](358_is1_phantom_theme_research_1117.md) | 358 第二主题「傀影与猩红孤钻」调研：结局、Boss 与移植草案（11-17） | 2026-11-17 | 设计稿 | 保留 | 傀影（第三主题） |
| 359 | [359_theme_content_spec_1117.md](359_theme_content_spec_1117.md) | 359 主题内容标准（以「水月与深蓝之树」为样本实测，11-17） | 2026-11-17 | 现行规格 | 保留（并入 spec/boss / bullets） | 主题内容标准；§2.6 在萨米分支 |
| 359 | [359_theme_pack_stage0_1117.md](359_theme_pack_stage0_1117.md) | 359 主题包重构 · 阶段 0 前半：同种子基准 + 数据路径清单（11-17） | 2026-11-17 | 一次性报告·审片·实测 | 归档 | 主题重构实施记录（已完成） |
| 360 | [360_phantom_sample_tasks_1117.md](360_phantom_sample_tasks_1117.md) | 360 傀影样例任务单（按 docs/359 标准拆，11-17） | 2026-11-17 | 已被取代 | 归档 | → 363 |
| 361 | [361_phantom_events_inventory_1117.md](361_phantom_events_inventory_1117.md) | 361 傀影原作事件全量清单与对位口径（11-17） | 2026-11-17 | 设计稿 | 保留 | 傀影 |
| 362 | [362_phantom_full_content_1117.md](362_phantom_full_content_1117.md) | 362 傀影全量内容方案：事件（余下类别）、藏品、敌人、Boss、主题机制（11-17） | 2026-11-17 | 设计稿 | 保留 | 傀影 |
| 363 | [363_phantom_full_tasks_1117.md](363_phantom_full_tasks_1117.md) | 363 傀影全量任务单与排期（11-17） | 2026-11-17 | 设计稿 | 保留 | 傀影 |
| 364 | [364_theme_mechanics_1117.md](364_theme_mechanics_1117.md) | 364 主题包重构 · 第二步：主题机制接口 ThemeMechanic（11-17） | 2026-11-18 | 现行规格 | 保留 | ThemeMechanic 接口 |
| 365 | [365_docs_cleanup_1118.md](365_docs_cleanup_1118.md) | docs/ 整理报告（11-18） | 2026-11-18 | 已被取代 | 归档 | → 420 |
| 365 | [365_new_op_spine_px_ling_1118.md](365_new_op_spine_px_ling_1118.md) | 365 新干员 B 方案像素帧条：令试点与照做手册（2026-11-18） | 2026-11-18 | 现行规格 | 保留（并入 spec/art） | B 方案照做手册 |
| 366 | [366_theme_save_split_1118.md](366_theme_save_split_1118.md) | 366 主题包重构 · 第三步：存档按主题分开（11-18） | 2026-11-18 | 一次性报告·审片·实测 | 归档 | 主题重构实施记录（已完成） |
| 367 | [367_op_ling.md](367_op_ling.md) | 令 `ling` 设计稿与数值（辅助 · 召唤师） | 2026-11-19 | 设计稿 | 保留 | 新干员 |
| 367 | [367_theme_step4_1118.md](367_theme_step4_1118.md) | 367 主题包重构 · 第四步：主题数据搬家、敌种 id 写死点、存档收尾（11-18） | 2026-11-18 | 一次性报告·审片·实测 | 归档 | 主题重构实施记录（已完成） |
| 368 | [368_fx_budget_1118.md](368_fx_budget_1118.md) | 368 每名干员特效预算：上限与范围（11-18） | 2026-11-18 | 现行规格 | 保留（并入 spec/fx） | 速查表进卡 |
| 368 | [368_op_phantom_1118.md](368_op_phantom_1118.md) | 傀影 `phantom` 设计稿与数值（特种 · 处决者） | 2026-11-18 | 设计稿 | 保留 | 新干员 |
| 368 | [368_theme_step5_1118.md](368_theme_step5_1118.md) | 368 主题包重构 · 第五步：渲染 / 图鉴 / HUD 写死点、Boss 钩子、主题模块、混合文件拆分（11-18） | 2026-11-18 | 一次性报告·审片·实测 | 归档 | 主题重构实施记录（已完成） |
| 369 | [369_new_theme_checklist_1118.md](369_new_theme_checklist_1118.md) | 369 新主题接入清单（11-18） | 2026-11-19 | 现行规格 | 保留 |  |
| 369 | [369_op_surtr_1118.md](369_op_surtr_1118.md) | 史尔特尔 `surtr` 设计稿与数值（近卫 · 术战者） | 2026-11-18 | 设计稿 | 保留 | 新干员 |
| 375 | [375_player_feedback_1119.md](375_player_feedback_1119.md) | 375 B站玩家反馈三条（11-19，玩家「朝暮潮兮稀夕」） | 2026-11-20 | 一次性报告·审片·实测 | 归档 |  |
| 380 | [380_op_dusk.md](380_op_dusk.md) | 夕 `dusk` 设计稿与数值（术师 · 阵法术师） | 2026-11-18 | 设计稿 | 保留 | 新干员 |
| 381 | [381_op_shu.md](381_op_shu.md) | 黍 `shu` 设计稿与数值（重装 · 守护者） | 2026-11-18 | 设计稿 | 保留 | 新干员 |
| 382 | [382_op_fiammetta.md](382_op_fiammetta.md) | 菲亚梅塔 `fiammetta` 设计稿与数值（狙击 · 炮手） | 2026-11-18 | 设计稿 | 保留 | 新干员 |
| 395 | [395_theme_switch_1119.md](395_theme_switch_1119.md) | 主题开关与无灯火主题的空引用（T-R1，11-19） | 2026-11-19 | 现行规格 | 保留 |  |
| 398 | [398_fx_readability_1119.md](398_fx_readability_1119.md) | 398 后期满队画面可读性（画面减负）：诊断、方案与实现（11-19） | 2026-11-19 | 现行规格 | 保留（并入 spec/fx） |  |
| 405 | [405_handoff_1122.md](405_handoff_1122.md) | 405 交接页（2026-11-22，协调人写） | 2026-11-25 | 已被取代 | 归档 | → 409 |
| 407 | [407_design_rules.md](407_design_rules.md) | 设计规范总表（动手前逐条对照，11-23） | 2026-11-23 | 已被取代 | 并入 spec/* → 归档 | 按领域拆进 operator / fx / boss / ui / text 五张卡；skills / 代码注释改引 spec |
| 408 | [408_perm_skill_anim_backfill.md](408_perm_skill_anim_backfill.md) | 永续技能换动作补齐清单（F17，11-23） | 2026-11-23 | 设计稿 | 保留 | 等协调人 |
| 409 | [409_handoff_1125.md](409_handoff_1125.md) | 409 交接页（2026-11-25，协调人写） | 2026-11-25 | 现行规格 | 保留 | 当前交接页 |
| 418 | [418_deepsea_harder_1126.md](418_deepsea_harder_1126.md) | 418 水月加强（11-26）：Boss 威慑下限补齐 + 弹幕加密 | 2026-11-26 | 设计稿 | 保留 | 在途分支 deepsea-hard-1126 |
| - | [ea_ishar_20260927.md](ea_ishar_20260927.md) | 伊莎玛拉人形治疗与敌对转化（2026-09-27） | 2026-11-18 | 已被取代 | 归档 | 旧稿；代码按号引用的到 archive/ 找 |
| - | [encrypted_release_20260928.md](encrypted_release_20260928.md) | Windows encrypted release (2026-09-28) | 2026-09-28 | 现行规格 | 保留 | 换机重建唯一出处 |
| - | [gem_v2_1105.md](gem_v2_1105.md) | 经验结晶分档候选（任务单 11-05） | 2026-11-04 | Codex 单 | 归档 |  |
| - | [live_test_launcher.md](live_test_launcher.md) | 免打包测试版入口 | 2026-09-28 | 现行规格 | 保留 |  |
| - | [mobile_performance_1106.md](mobile_performance_1106.md) | 手机性能与生命周期修复（2026-11-06） | 2026-11-18 | 一次性报告·审片·实测 | 归档 |  |
| - | [warn_v2_1105.md](warn_v2_1105.md) | 普通怪预警：固定红边与内部计时扫线（11-05 修订 5） | 2026-11-04 | Codex 单 | 归档 | 口径进 spec/bullets |

# 439 · 危机合约代码审查（2026-12-10）

- **范围**：`integ-contract-1210` @ 7fd5fce98（main + claude/contract-ui-bf08ec + claude/contract-v06）。
- **问题**：合约本体代码有没有 bug，实现是否和设计（docs/425 最新口径：§14 十分钟连续版、§14.5–§14.16 分数表、§12 未被取代部分、§10.3 入口）一致。
- **方法**：逐条读条目表 → `Contract.apply` → 各消费端（键名、缺省值、乘法基准）；读结算 / 纪录 / 排行榜提交 / 存档 / 入口 / 局外成长隔离；跑 `contract` 场景回归。数值高低和难度曲线不在本文范围（另一会话实测）。
- **分支**：`claude/cc-audit-code-e524f6`。修了 2 个确认 bug，每个单独提交、带回归检查。

## 0. 结论

| 类 | 数量 | 条目 |
|---|---|---|
| 确认 bug | **2**（已修） | B1 通关用时含胜利演出、可按键缩短；B2 Toy `isSupport` 当同步布尔用 |
| 确认问题（只记录，属设计 / 未完成功能） | 2 | P1 萨米下「惰性」Ⅱ 零效果、Ⅰ 只剩一半；P2 开榜后主页排行把示例数据当真数据显示 |
| 可疑 | 5 | S1 萨米「进阶杂兵」只有 2 种进阶型，仍按水月 3 / 7 计分；S2 合约通关照发寻访凭证；S3 局内重开后退出，结算显示上一局；S4 合约纪录不进云存档；S5 排行提交无重试 / 退避 |
| 与文档不符 | 3 | D1 §10.6 选人页合约条、「开始合约」、HUD 合约印章、属性面板合约片都没做；D2 §12.1「结算和存档标 meta = 0」没写；D3 §5.3 / §11.6「带调试参数的局不记不交」只靠发行包 dev_args 为空 |
| 没问题 | 其余 | 见 §3 |

## 1. 确认 bug（已修）

### B1 通关总用时把胜利演出算进去，按任意键跳过演出就能缩短（`core/contract.gd:111` 原行，`run/victory_flow.gd:26–64`）

- **现象**：`Contract.finish` 用局终时刻 `g.t` 当通关总用时。局终在胜利演出结束之后（`victory_flow.finish` → `S.WIN` → `run_end.settle`）。演出期间 `victory_flow.step` 照样 `g.t += dt`：慢动作 3.4 秒（约 1.07 秒局内时间）+ 收尾 1.6 秒，合计约 **2.7 秒局内时间**；关掉终局演出时是 `DURATION` 1.7 秒。演出期间任意键 / 点击 / 触屏 `victory.skip()` 直接结算，这段时间就接近 0。
- **影响**：§14.2 定义「通关总用时 = 10:00 + 最终 Boss 击杀用时」。排行分 = 等级 × 10000 + (9999 − ⌈秒⌉)，同级时看完演出的玩家比跳过的少 2–3 分；结算页 / 主页显示的用时、新纪录判定也一样受影响。
- **复现**：任一合约局打过最终 Boss，一次看完演出、一次立刻按键，比较 `[progress] contract` 里的 `top_t` / 结算页用时（差约 2.7 秒）。
- **修法**（提交见 §5）：`victory_flow.begin` 在击破那一帧记 `g.set_meta("clear_t", g.t)`；`Contract.finish` 胜局取 `clear_t`（没有时退回 `g.t`），败局仍取 `g.t`。
- **测试**：`contract_test._finish` 加一条：`clear_t` 640、局终 642.7 → 待结算与 `top_t` 都是 640。

### B2 Toy 交分前的 `isSupport` 判断形同虚设（`core/contract.gd:304` 原行）

- **现象**：SDK 的 `toy.isSupport(ability)` 返回 `Promise<boolean>`（`.claude/skills/bilibili-toy-sdk/SKILL.md` §isSupport）。原写法 `toy.isSupport('submitScore') && toy.submitScore(...)` 把 Promise 当真值，恒为真；docs/425 §5.3 / §11.7 写的「`isSupport('submitScore')` 为假时不提交」并没有生效。
- **影响**：现在开榜开关 `contract/board_open` 缺省 0，线上不会走到；开榜后在不支持的环境会直接调 `submitScore`（同步抛错被 try 吞、异步拒绝被 `.catch` 吞，不崩，但不是设计的门控）。
- **修法**：抽出 `Contract._submit_js(score)`，改成 `Promise.resolve(toy.isSupport('submitScore')).then(ok => ok && submitScore(...)).catch(()=>{})`。`window.toy` 不存在时什么都不做。
- **验证**：node 里模拟三种情况（不支持 / 支持且提交被拒 / 没有 toy）：只在支持时调一次 `submitScore`，拒绝被吞，没有未处理异常。`contract_test` 查生成的 JS 串。

## 2. 确认问题（只记录，不改：属设计层或未完成功能）

### P1 萨米下「源石环境：惰性」Ⅱ 零效果，Ⅰ 只剩一半（`contract_data.gd:96–98`，`combat.gd:120–126 / 695 / 716`）

- 惰性 Ⅰ 写的是「带词条的敌人与寒霜、束缚、创口都提前到 5:00」，Ⅱ 加「队长受到的控制时间 +50%」（`enemy/ctrl_dur_mult`）。
- 萨米敌人表里没有一种带 `cold_hit` / `root_hit` / `wound_hit`（水月有 14 种），`ctrl_start` 在萨米下不起作用——这在 `themes/sami/data/strings.json` 的 `dmod.ctrl_start` 注释里已经写明（萨米难度页因此把这一行置空）。`ctrl_dur_mult` 只乘 `add_cold`（水月寒霜层）和 `add_root`（束缚 / 冻结 / 神经眩晕）；萨米的寒冷值走 `mech_cold`，不经过这两处。
- 结果：萨米下 Ⅱ 比 Ⅰ 多 1 级但没有任何效果；Ⅰ 只剩词条提前（420 → 300 秒、上限 0.35 → 0.45）。条目卡文字仍写寒霜 / 束缚 / 创口。
- 满选 98 按水月分数算，萨米这条白拿 1 级（Ⅱ），Ⅰ 的 3 级可能也偏高。
- **待定**：萨米下惰性只留 Ⅰ（文字改成只说词条），或给萨米另配控制类效果；需要协调人 / 用户定，改了满选会变。
- **12-11 已处理**：用户批「萨米下惰性只留 Ⅰ」，按 docs/425 §14.17 v1.3 改成只有 Ⅰ 档（只剩词条提前），1 级。

### P2 开榜后主页排行把示例数据当真数据显示（`contract_screen.gd:580–600`）

- `_hub_board` 只有一份 `HUB_DEMO_BOARD`。开榜前（`board_open` = 0）压暗并标「示例」；`board_open` = 1 时同一份示例名单照常画，只是去掉压暗和「示例」标。代码里没有 `getRankList` / `getMyRank` 调用。
- 现在开关缺省关，线上看不到；但开榜那一刻会把假名次当真榜显示。开榜前要先接真数据（§5.1 `getRankList`、§10.8 排行页）。

## 3. 逐项核对

### 3.1 在板条目：效果与文档（第 1 项）

条目来源 `CD.entries(theme) = ENTRIES + THEME_ENTRIES[theme]`；开局 `Contract.apply`：`dm` 乘在常规修正表上，`ds` 直接写修正表，`bm` 按 `Bal.base_v`（不含覆盖层的原值）乘，`bs` 直接写。每个键都查了消费端是否真的读、缺省值和乘法基准。

| 条目 | Ⅰ / Ⅱ（/ Ⅲ）实际写入 | 消费端 | 与 §14 最新口径 |
|---|---|---|---|
| 情报受限 1 / 3 | `levelup/pick_minus` 1；Ⅱ 另 `relic/pick_minus` 1 | `progression.gd:95 / 226` | 一致 |
| 结晶散逸 6 / 17 | `pickup/no_magnet`、`recall_lost`；Ⅱ 另 `pickup/range_mult` ×0.5 | `pickups.gd:39 / 153 / 210`（缺省 1） | 一致（§14.11.2） |
| 专精限制 2 / 4 | 禁机动 / 协同卡；Ⅱ 另 `levelup/e2_delay_lv` 6 | `progression.gd:142–145`、`character.gd:862 / 879 / 1060` | 一致（§14.12）。推迟从「走到精二节点」起算，与文档相同 |
| 侵蚀 2 / 5 | `max_hp` ×0.9 / ×0.8 | `run_setup.gd:46` | 一致 |
| 失去掩护 1 / 2 | `protect/any_2s_cap` 0.85；Ⅱ 0 + `hit_invuln` 0.35 | `combat.gd:363`（≤ 0 = 关，不是「上限 0」）/ `496` | 一致 |
| 负重行军 2 / 4 | `dash/cd` ×5（1.2 → 6 秒）；Ⅰ 另 `dash/charge_add` 1 | `game.gd:2563 / 2573` | 一致（Ⅰ 2 格、Ⅱ 1 格） |
| 医疗短缺 1 | 四个回复乘数 ×0.4 | `squad.gd:315 / 379`、`combat.gd:1384 / 1399 / 1266`、`endings.gd:468 / 487` | 一致 |
| 物资匮乏 2 | `relic/elite_drop_chance` 0 | `combat.gd:1438` | 一致 |
| 编制禁令 2 / 3 | 禁辅助 + `medic_max` 1；Ⅱ 另四个回复乘数 ×0.7 | `progression.gd:55–70`，招募 / 更换 / 事件招募 / 邀请都经 `banned_cls`（`progression.gd:42 / 84 / 549`、`endings.gd:1246`） | 一致；`medic_max` 计数含队长 |
| 阻抑 2 / 4 | `ult/max_casts` 2 / 1；`ult/combo_cd_mult` ×2 / ×4（原值 0.75） | `ult.gd:171–177 / 454 / 490 / 863`；HUD `hud_ult_v.gd:566` | 次数一致，在 `_begin` 计（连携终结技也算）。**连携冷却那一半没有效果**（12-30 更正）：`ult/combo_cd_mult` 只有按 E 接的旧连携读，那套 11-01 就停用了，合约上线时已经没人读它；条目文字还写着「连携冷却 ×1.5 / ×2.5」。要不要修等用户定，见 docs/465 §6 第 6 条 |
| 活性 3 / 6 | `enemy_hp` ×1.2 / ×1.45 | 修正表 | 一致 |
| 刺激 3 / 5 | `enemy_dmg` ×1.15 / ×1.3 | 修正表 | 一致 |
| 反机动 1 | `enemy/spd_gain` 1.35（原 1.05） | `spawner.gd:1047` | 一致（§12.2 的 1.35） |
| 猎杀小队 5 / 13 | Ⅰ 40 秒 4 人 2 路 生命 ×2.5 伤害 ×1.5 扑击间隔 1.4；Ⅱ 30 秒 5 人 3 路 ×2 / ×2 / 1.3 | `run/contract_foes.gd` | Ⅱ 与 §14.16 B 组一致；Ⅰ 数值在 §14.15 只写「数值不变」，以代码 / 测试为准 |
| 狙击压制 2 / 3 | 15 秒 0.4 锁 0.15；10 秒 0.54 锁 0.08（× `bullet_dmg_mult` 0.75 ≈ 30% / 40%） | `contract_foes.gd:321–343` | 一致（§14.13） |
| 进阶杂兵 3 / 7 | `enemy/adv_frac` 1/3 / 1 | `spawner.gd:1350`，独立随机流 | 一致（萨米见 S1） |
| 惰性 3 / 4 | `affix_start` / `ctrl_start` 300、`affix_max` 0.45；Ⅱ 另 `enemy/ctrl_dur_mult` 1.5 | `combat.gd:669 / 681 / 695 / 716`、`spawner.gd:222` | 水月一致；萨米见 P1 |
| 源石残留 5 / 8 | Ⅰ 伤害区 2 秒、伤害 ×0.5；Ⅱ 精英爆裂 + 伤害区 3 秒（balance 原值）、×0.85 | `enemies.gd:725–780` | 一致（§14.6）；精英两档都不留伤害区 |
| Boss 强化 2 / 4 / 6 | `boss_hp` ×1.15 / ×1.35；Ⅲ 另 `final_boss_hp` ×1.3；Ⅲ 上锁 | `spawner.gd:1130 / 1138` | 一致 |
| 残烛 3 / 6（水月） | `lamp_hit` ×1.3 / ×1.6、`oil_drop` ×0.7 / ×0.4 | 修正表 | 一致 |
| 深渊之息 1 / 2（水月） | `mire_dmg`、`nerve_rate` ×1.3 / ×1.6；Ⅱ 另 `beacon_every` ×1.3 | 修正表 | 一致 |
| 漫灌 3（水月） | `horde` ×1.6、`horde_in_boss` 1、`enemy/horde_barren` 1 | `spawner.gd:700–707`：多出的 1 − 1/1.6 = 37.5% 按序号打贫瘠，Boss 在场的整波贫瘠 | 一致（§12.6）；常规底板 `horde` = 1，比例正确 |

- 主题限定：残烛 / 深渊之息 / 漫灌只在 `THEME_ENTRIES.deep_sea`；`THEME_ENTRIES.sami` 为空。条目数 水月 22 / 萨米 19，与 §14.14 一致。
- 猎手种类按主题：水月 `reaper`、萨米 `hound`（两份敌人表各只有其一，不会串主题）。

### 3.2 下板条目（第 2 项）

- `CD.SHELVED`（物价上涨、战地救援、Boss 迅击、精英护卫、限时击破）不在 `CD.entries()` 里：`clean` 丢掉、`total` 不计、`apply` 不写、条目板不显示。命令行 `--contract=limit:1` 也会被 `clean` 丢掉。
- 消费端缺省都是关：`contract/final_limit` 0、`enemy/elite_guard` 0、`shop/price_mult` 1、`command/revive_secs` 原值、`boss_warn` / `boss_dmg` 1。
- 旧存档 `tier` / `last` 里残留下板 id 不影响任何计算（`last` 读出时经 `clean`）。

### 3.3 等级、满选、互斥（第 3 项）

- 手算：通用 19 条最高级合计 98；水月加 6 + 2 + 3 = **109**；萨米 **98**。与 `CD.max_total` 和 §14.16 一致，测试有断言。
- `CD.EXCLUSIVE` 为空（§14.14 去掉最后一处互斥），`max_total` 的扣减和条目板降级逻辑保留，空表时不起作用。
- 同条目只能亮一级（条目板 `_toggle`），越界级被 `clean` 丢掉。

### 3.4 叠加与状态泄漏（第 4 项）

- **重复乘**：两条写同一个键的只有「医疗短缺」与「编制禁令 Ⅱ」（四个回复乘数），按原值连乘：0.4 × 0.7 = 0.28。文档没写叠加方式，按乘法属合理；`bs` 没有两条写同一键的。
- **局内重开再套一次**：`bm` 用 `base_v`（覆盖层之前的原值）乘，不会叠乘（测试有断言）。
- **回常规局**：`Bal.run_over` 每局开局（`run_setup` → `Contract.apply`，非合约局传空表）和回标题（`title._ready`）各还原一次；`g.dmod` 每局重建；`contract_foes` 每局新建；合约局 `contract_lv ≥ 0` 时不记常规成绩、不推进难度解锁、不发生机细胞（`victory_flow.gd:107–109`、`run_end.gd:17–19`）、`Meta.apply_run` 跳过。
- **已出发状态**：`armed` 存档；选人页返回 `disarm`；回标题 `take_result` 同时收起；中途退出到标题也会收起。批跑（`--balance`）不读存档里的 `armed`。

### 3.5 结算、纪录、排行榜（第 5 项）

- `run_end.settle` 有 `run_settled` 防重入，`Contract.finish` 每局只走一次；只有 `PLAY`、非演示、非演练才写。
- 只记胜局；新纪录 = 等级更高或同级更快（`Contract.better`），结算页红戳用同一判定。0 级通关不记纪录、不交分（与 §11.7「0 级不提交」一致）。
- 排行分编码与 §14.2 一致（测试有断言）；109 级时最大 1 099 999，远低于 2^24。
- 提交只在 `board_open` 且 `OS.has_feature("web")` 时；桌面 / itch 直接返回；`window.toy` 不存在时 JS 什么都不做；异常全吞，不崩（B2 修后门控也对了）。
- `toyOpenId`：全仓库没有读取；合约代码只往 JS 传整数分。

### 3.6 边界（第 6 项）

- **0 条目**：可以出发（合约底板 = 常规、无局外成长），胜负照常结算，不记纪录不交分。
- **满选**：只是一组 `bs` / `dm`，没有发现键冲突；满选 109 / 98 正确。
- **局中暂停 / 退出**：暂停时 `g.t` 不走、终结技冻住。暂停菜单「放弃」（两下确认）= `S.DEAD`，照失败结算（`game.gd:2171`）；「回到标题」不结算，`take_result` 只收起合约，不弹结算（S3 例外）。「重开」按同一份合约再开（`armed` 还在）。
- **队长死亡**：`S.DEAD` → `settle` → `finish(won = false)`，结算显示「行动失败」，不刷新纪录。
- **10 分钟后**：限时击破已下板，最终 Boss 战不限时；狙击压制在 Boss 战期间照常，猎杀小队 9:30 后 / 最终 Boss 登场后停（与 §14.10 一致）。用时上限按 9999 秒截断。

## 4. 可疑 / 与文档不符（只记录）

- **S1 萨米「进阶杂兵」**：萨米只有 2 种进阶型（`snsbr_adv`、`mhshep_adv`），水月 8 种；Ⅱ 卡面写「普通敌人全部换成进阶型」，萨米下大部分普通敌人不变，但仍按水月实测的 3 / 7 计分。萨米没单独定级。
- **S2 合约通关照发寻访凭证**：`run_end.settle` 只跳过 `Meta.on_run_end`，`Roster.on_run_end` 照发 `CLEAR_TICKETS`；名册满后凭证会折成生机细胞（`roster.gd:326`）。§6 / §11.6「只给荣誉、不给细胞」没提凭证，需要定口径。
- **S3 局内重开后退出，结算显示上一局**：局 1 结束写了待结算 → 局内「重开」→ 局 2 中途退出到标题 → `take_result` 弹出的是局 1 的结算。纪录与交分不受影响，只是显示。若局 2 打完，局 1 的结算被覆盖、不再显示。
- **S4 合约纪录不进云存档**：`[progress] contract` 不在 `cloud_pack` 的字段里（§12.12「未做」已记）。换设备 / 清缓存后本主题最高与 Ⅲ 级解锁会丢；排行榜在平台侧不受影响。
- **S5 排行提交无重试 / 退避**：§5.1 写「限频共享、指数退避」；现在一次失败就丢，不重试。开榜前补。
- **D1 §10.6 局内与选人页的合约标识没做**：选人页顶栏合约条 + 「开始合约」按钮字、HUD 楼层条右端合约印章、属性面板合约片，代码里都没有（`contract_lv` 只在 meta / run_end / victory_flow 里读）。§12.12「未做」清单也没列。
- **D2 §12.1「结算和存档标 meta = 0」**：待结算与纪录里没有 meta 标记。合约局本来就跳过 `Meta.apply_run`，效果上没有混榜风险，只是没按文字做。
- **D3 「带调试参数的局不记不交」**：`finish` 的判定是 `PLAY` + 非演示 + 非演练，不看调试参数；发行包 `Cfg.dev_args()` 为空，所以线上无影响，只在 debug 构建手动开 `--contract=` 时会写本机纪录。

## 5. 测试与提交

- 快检都是先 import numpy 再 runpy 跑，输出进文件看退出码；本机 2 个 Godot 并行、静音。
  - `check.py --only contract --nocache`：通过（`CONTRACT failures=0`，含 B1 / B2 新加的两条），rc = 0。
  - `check.py --auto`：相对 main 命中全局公共文件，升级为分支全量精简（整条合约整合分支 48 个文件）：**206 项通过、失败 0**，rc = 0，耗时 4291 秒。
- 提交（分支 `claude/cc-audit-code-e524f6`，基于 7fd5fce98）：
  - `c212d5159` 修 B1（`victory_flow.gd`、`contract.gd`、`contract_test.gd`）。
  - `00106cfe8` 修 B2（`contract.gd`、`contract_test.gd`）。
  - 本文与 `docs/00_index.md` 一行另一个提交。
- 快检顺带报的：`tools/check_map.json` 缺 `run/spawner.gd`、`run/victory_flow.gd`、`run/autotest.gd`、`run/build_guide.gd` 等 6 个路径的映射（按 unknown 处理），不是本次引入，未改。

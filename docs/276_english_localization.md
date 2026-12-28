# 276 英文版本地化方案（第一步：摸底 + 方案 + 术语表，待用户定）

2026-11-05 用户：「英语的版本也得准备了」。本文是第一步交付：文本摸底、框架选型、术语表、英文口吻、工作量与拆分。**未改任何代码**。第二步（搭框架、抽取）和第三步（翻译、界面适配、逐屏截图验收）等用户点头后再做。

原作数据只作参照：本次对照用的 ArknightsGameData（zh_CN / en_US 两份 excel 表）下载在 `build/l10n_ref/`（不进 git、不进包），术语表里的「来源」写的是表名与路径，可以直接复查。

---

## 1. 摸底：玩家可见文本有多少、在哪里

统计口径：含中文字符的字符串字面量。`.gd` 去掉注释和 print / push_warning / push_error（报错不翻）；`.json` 去掉 `_` 开头的字段、`_doc`、`src`、`relics.json` 的 `original`（原作原文），以及 boot_order / fx_pxplane / fx_recipes / pxp_* / build / ult_audio 这些只给工具或日志用的文件。数字是**估算上限**：脚本里仍有少量调试字符串、对内包专用文字。

### 1.1 总量

| 来源 | 字符串（出现次数） | 去重后 | 中文字数 |
|---|---|---|---|
| `game/scripts/**/*.gd` | 5 075 | 约 2 930 | 约 2.5 万 |
| `game/data/**/*.json` | 3 981 | 约 2 490 | 约 7.9 万（含标点） |
| **合计** | 约 9 000 | **约 5 000 条** | **约 10 万字** |

扣掉 `screens/ak_mock.gd`（审稿样张，449 条，不翻）和 `core/perf_report.gd`（对内帧率报告，54 条），脚本侧实际要翻约 2 400 条。中文 10 万字折成英文约 6–7 万词。

另有 763 条脚本字符串带 `%` 或 `{}` 格式化，是插值改写的重点（§3.4）。

### 1.2 脚本侧（按目录）

| 目录 | 字符串 | 文件数 | 主要文件（条数） |
|---|---|---|---|
| screens/ | 1 769 | 53 | stats_panel 148、choice_panel 88、run_stats_screen 82、title_op_pick 76、headhunt 74、hud_bars 52、settlement_screen 46、meta_tree_ui 44、shop_screen 43、initial_stats 43、command_wheel 35、hud_banners 34、difficulty_screen 32、hud 32 |
| 顶层 | 867 | 16 | gallery 242（图鉴机制行）、endings 143、data 109（难度、职业等常量）、relic_fx 80、title 73、settings_panel 72、game 57、ui 36 |
| run/ | 768 | 34 | run_stats 135、progression 65、skill_link 79、affects 52、combat 51、build_affinity 32、ult 30 |
| characters/ | 750 | 37 | ob_summon 86、ob_check 69、ob_vortex 54、ob_hw 51、character 47、doctor 40、seg_* 各 20–40（多是伤害来源名，作战记录里会显示） |
| enemies/ | 651 | 18 | izumik 95、knight_boss 95、paranoia_combos 89、ishar_combos 76、saint 66、bishop 40、path 37、final_attacks 41（招式名 / 横幅） |
| core/ | 162 | 7 | stat_defs 65（属性面板名）、perf_report 54（不翻） |
| render/ | 99 | 9 | vfx 39（飘字） |

### 1.3 数据侧（按文件）

| 文件 | 字符串 | 去重 | 内容 |
|---|---|---|---|
| characters/*.json（20 人） | 1 369 | 793 | 名字、职业、普攻 / 技能 / 天赋 / 成长节点 / 精英化 desc、图鉴 tags / desc / **intro（招募卡简介，用户亲写）**、banner、hint |
| relic_effects.json | 669 | 288 | 藏品效果 desc、稀有度、职业要求 |
| relics.json | 769 | 513 | 藏品名、adapt（改编效果）、稀有度、流派名 |
| lore.json | 137 | 88 | 干员 / 敌人档案 |
| ult_text.json | 167 | 130 | 终结技 / 连携名与说明 |
| waves.json + events_v2.json | 317 | 293 | 事件正文、选项、横幅 |
| guide.json + onboard.json | 102 | 101 | 指南、新手引导（含触屏版） |
| enemies.json | 126 | 106 | 敌人名、招式名、图鉴行 |
| meta_tree.json + meta_roots.json | 137 | 94 | 认知塑造节点 |
| credits.json | 23 | 23 | 制作名单 |
| cards.json / medals.json / synergy.json / practice_squads.json / balance.json 的 txt | 162 | 122 | 升级卡、勋章、连携、练习编队、少量提示 |

### 1.4 现有的有利条件

- **英文名已经有一半**：20 人的 `en`（大写英文名）、全部原作技能的 `en`（大写原作英文名，10-14 已按 en_US 填）、`data.gd` 的 `CLASS_EN`、选人 / 图鉴的英文装饰字，都已存在。
- **插值已经统一**：干员 / 藏品说明用 `{$键}` 占位（docs/61 §1.4、relic_db.fill_desc），翻译时占位原样保留，数字照常由代码填。
- **排版助手集中在 ui.gd**：`UI.text / ctext / fit / fit_line / text_fit / wrap_lines` 几乎是全部文字的出口，已有「先缩字号、再截断加…」的逻辑，英文变长时可以复用。
- 难翻的不是量，而是三处：脚本里拼句子的地方（`"对 " + name + " 造成"` 这类）、中文按字折行的假设（`UI.soft()` 插零宽空格）、字体子集。

---

## 2. 方案选型

### 2.1 推荐：Godot TranslationServer + CSV（单表，按模块分键）

| 选项 | 结论 |
|---|---|
| **CSV（推荐）** | Godot 4.4 原生导入 `.csv` → `.translation`。一行一键，列 `keys,zh_CN,en`，表格软件能直接开，适合逐条审稿、给用户标注。按模块拆成多份 CSV（`l10n/ui.csv`、`l10n/ops.csv`、`l10n/relics.csv` …），减少多会话合并冲突 |
| PO / gettext | 支持复数和上下文，但工具链更重；本作英文复数只在少数计数句（「1 kill / 3 kills」）里出现，用两条键解决即可。不选 |
| 自写 JSON 字典 | 不用引擎的 tr()，也拿不到 Label/Button 自动翻译。不选 |

**中文作为键还是用模块键？** 用**模块键**（`ui.settings.volume`、`op.mizuki.s2.desc`、`relic.1.name`）。中文原文一改，中文键就断；模块键稳定，中文列仍保留原文给审稿看。

### 2.2 键名规则

```
<模块>.<对象>.<字段>
ui.<屏>.<元素>            ui.settings.lang、ui.hud.lamp.dim、ui.settle.btn_retry
op.<id>.name / .s1.name / .s1.desc / .talent.name / .growth.<节点id>.desc / .intro / .gallery.desc
relic.<编号>.name / .desc / .adapt
enemy.<id>.name / .move.<招式> / .lore
boss.<id>.banner.<n>
event.<id>.text / .opt<n>.label / .opt<n>.desc
meta.<节点id>.name / .desc
guide.<页>.<n>、onboard.<步>、credits.<段>、card.<id>、medal.<id>
term.<词>                 共用术语（灯火、技力、队长……），用于拼接和自查
```

数据文件里的字段**不改结构**：抽取脚本按「文件 + 路径」生成键，运行时 `Data` 读 JSON 时按同一规则查表替换（`L.data("op.mizuki.s2.desc", 原文)`，查不到退回中文）。这样 json 继续是中文的单一事实来源，设计会话照常改中文。

### 2.3 抽取怎么做（第二步）

1. `tools/l10n_extract.py`：
   - json：按 §2.2 规则遍历玩家可见字段（白名单字段：name / desc / adapt / lore / text / label / hint / banner / intro / tags / brief / line / lines / more / sections / txt / trigger / kind / range …），写进对应模块 CSV；已有的英文列不覆盖，中文变了把该行标「待更新」。
   - gd：扫描含中文的字面量，生成「待改清单」（文件:行号 + 建议键）。脚本**手改**成 `tr("ui.xxx")`，不做全自动替换（拼接句、条件分支要人判断）。
2. 新增 `tools/l10n_check.py` 进快检：①CSV 键在代码 / 数据里都有引用；②英文列缺项数；③占位符一致（`{$键}`、`%d`、`{name}` 中英两列一一对应）；④脚本里新出现的未包 tr 的中文字面量（白名单：注释、报错、对内工具）。
3. 之后新写中文文字的流程：写代码时直接用键 + 中文缺省，英文列留空，`l10n_check` 报缺，由本地化会话补。

### 2.4 运行时切换语言

- 新增 autoload `L`（`scripts/core/l10n.gd`）：`L.t(key, fallback_zh)`、`L.data(...)`、`L.lang`、信号 `lang_changed`。内部就是 `TranslationServer.set_locale()` + `tr()`。
- **缺省按系统语言**：首次启动读 `OS.get_locale_language()`（网页版就是浏览器 `navigator.language`）：`zh` → 中文，其余 → 英文。B站 Toy 版固定缺省中文。
- **设置里加「语言 / Language」一行**（settings_panel.gd，放「显示」组第一行）：中文 / English。选项名永远用本语言写，不翻。存进现有 ConfigFile。
- 切换后：清 `UI._wrap_cache`、各屏 `queue_redraw()`；局内切换允许，但已生成的横幅 / 飘字不回改。文字是即时绘制（87 处 draw_string、141 处 get_string_size），下一帧就是新语言，不用重建节点。
- 语音照旧用原有中文语音，不做英文配音。

### 2.5 数字与变量插值

| 场景 | 写法 |
|---|---|
| 干员 / 藏品说明 | 保留现有 `{$键}` 占位，英文句子里照样写：`"Deals {$s1_mult}× damage for {$s2_dur}s"`。先翻译、后填数（fill_desc 不变） |
| 脚本里的简单数值 | 用 Godot 的 `tr("ui.settle.kills") % [n]`，CSV 里写 `%d kills` |
| 多个变量 | 用具名占位 `tr("ui.x").format({"name": n, "t": s})`，CSV 写 `{name} joined the squad`。英文语序和中文不同，**禁止**用 `a + "的" + b` 拼句子，一律改成整句模板 |
| 单复数 | 两条键：`.one` / `.other`，`L.plural(key, n)` 选 |
| 时间、百分比、乘号 | 两种语言同一套：`10:00`、`+25%`、`×1.5`、`3s` / `3 秒`（单位进模板，不进代码） |
| 中文全角标点 | 英文列一律半角；模板里的「」改成英文引号 `'…'`（原作 en_US 用单引号，如 `'Paranoia Illusion'`） |

### 2.6 英文变长后的防溢出

英文通常比中文宽 1.5–2.5 倍（同一说明，中文 20 字 ≈ 英文 40–55 个字母）。按优先级处理：

1. **换行规则分语言**：`UI.soft()` 的零宽空格只对中文做；英文走 TextParagraph 的单词断行（`BRK` 加 `BREAK_WORD_BOUND`），防孤字逻辑改成按「末行 ≤ 1 个词」判断。
2. **所有可能变长的文字都过 `fit / fit_line / text_fit`**：现在已经有「先缩字号再截断」，英文下把最小字号放宽 1 档（13 → 12）；截断时另给悬停 / 长按看全文。
3. **固定宽度的小标签**（按钮、chip、tab、HUD 状态）：英文写短名，CSV 单独一列 `en_short`（≤ 中文宽度的 1.6 倍），例如「技力回复」→ `SP Regen`。
4. **版式按语言微调**：少数版式（招募卡、结算标题、图鉴机制行）英文下让文本区多 1 行高度；用 `L.is_en()` 分支，只在截图验收发现问题的屏上做，不预先改。
5. **装饰英文**（选人 / 图鉴的 ghost_name、strip 的英文小字）：英文版下与正文重复，改为只显示一次（例：strip「VANGUARD 先锋」→ 英文版只写 `VANGUARD`）。
6. 验收：第三步每屏桌面 1280×720 + 手机 740×360 两种比例各截一张，加一个「最长文本」压力测试（把所有键临时填成英文最长版本 × 1.2）。

### 2.7 字体

现状：本作界面**不是像素字体**——正文 `ui.ttf` = Noto Sans CJK SC Bold 子集（4 096 字形），手机 `ui_phone.ttf` = Noto Sans SC Medium + Montserrat SemiBold，英文小标签和大数字用 Montserrat Bold / SemiBold（只含 ASCII 子集），叙事用 Noto Serif SC。全部 SIL OFL 1.1。

| 方案 | 字体 | 授权（可查证） | 结论 |
|---|---|---|---|
| **A（推荐）沿用现有字体族** | 英文正文用 **Noto Sans**（拉丁全集，与 ui.ttf 同族同字重，Google Fonts / github.com/notofonts/latin-greek-cyrillic），标题与短标签继续 Montserrat（github.com/JulietaUla/Montserrat） | 均 SIL OFL 1.1，可商用、可嵌入、可子集 | 画面风格不变，中英混排同一套度量。工作量只是重做子集：英文包把 Latin-1 + 常用标点（’ “ ” – — … é 等）补进子集，体积约 +60–120 KiB |
| B 换像素字体 | Fusion Pixel / Ark Pixel（github.com/TakWolf，OFL 1.1，含中英） 或 Silkscreen（Google Fonts，OFL 1.1，仅拉丁、只适合短标签） | OFL 1.1 | 会改动全游戏观感（docs/37 已定的水月风格界面用的是无衬线），需要用户另定；不建议为英文版单独换 |

英文 Noto Sans 比 CJK 字体的拉丁部分略窄，同字号英文能多放约 5% 字。字体子集脚本在第二步按「CSV 英文列实际用到的字符」生成，避免漏字（`ArknightsGameData` 里的 `Æ`（Ægir）、`š`（Wiš'adel）、`γ` 这几个要单独确认进子集）。

---

## 3. 术语表

规则：**原作有官方英文的，一律用国际服 en_US 原文**；来源列写 ArknightsGameData_YoStar（`en_US/gamedata/excel/`）的表名和键，`build/l10n_ref/` 有本地副本，`tools/l10n_glossary.py`（第二步加）会把全表重新对一遍。本作自创的词给 2–3 个候选，**加粗的是我的推荐**，需要用户定。

### 3.1 干员名（20 人，全部官方）

来源：`character_table.<id>.name`。

| 中文 | 英文 | id |
|---|---|---|
| 安洁莉娜 | Angelina | char_291_aglina |
| 能天使 | Exusiai | char_103_angel |
| 艾雅法拉 | Eyjafjalla | char_180_amgoat |
| 歌蕾蒂娅 | Gladiia | char_474_glady |
| 星熊 | Hoshiguma | char_136_hsguma |
| 艾丽妮 | Irene | char_4009_irene |
| 凯尔希 | Kal'tsit | char_003_kalts |
| 拉普兰德 | Lappland | char_140_whitew |
| 逻各斯 | Logos | char_4133_logos |
| 流明 | Lumen | char_4042_lumen |
| 水月 | Mizuki | char_437_mizuki |
| 塞雷娅 | Saria | char_202_demkni |
| 推进之王 | Siege | char_112_siege |
| 斯卡蒂 | Skadi | char_263_skadi |
| 浊心斯卡蒂 | Skadi the Corrupting Heart | char_1012_skadi2 |
| 归溟幽灵鲨 | Specter the Unchained | char_1023_ghost2 |
| 铃兰 | Suzuran | char_358_lisa |
| 德克萨斯 | Texas | char_102_texas |
| 乌尔比安 | Ulpianus | char_4145_ulpia |
| 维什戴尔 | Wiš'adel | char_1035_wisdel |

职业：先锋 Vanguard、近卫 Guard、重装 Defender、狙击 Sniper、术师 Caster、医疗 Medic、辅助 Supporter、特种 Specialist（`data.gd CLASS_EN` 已有，与官方一致）。

### 3.2 技能与天赋名

来源：技能 `skill_table.<skillId>.levels[0].name`，天赋 `character_table.<id>.talents[i].candidates[-1].name`。正文写首字母大写（官方原样），装饰大写字维持现有 `en`。

| 干员 | 技能 1 / 2 / 3（官方） | 天赋（官方） |
|---|---|---|
| 安洁莉娜 | Arcane Staff - Quick Charge Mode / Arcane Staff - Particle Mode / Arcane Staff - Anti-Gravity Mode | Accelerator Field |
| 能天使 | Charging Mode / Shooting Mode / Overloading Mode | Fast Cartridge |
| 艾雅法拉 | Duetto / Ignition / Volcano | Pyrobreath |
| 歌蕾蒂娅 | Waterless Parting of the Great Ocean / Waterless Grasp of the Raging Seas / Waterless Dance of the Shattered Maelstrom | Waves of Ægir |
| 星熊 | Warpath / Thorns / Saw of Strength | Tactical Armor |
| 艾丽妮 | Gust / Shattertide / Judgment | Flames of Castigation |
| 凯尔希 | Command: Structural Fortification / Command: Tactical Coordination / Command: Meltdown | 本作「指挥」非原作名 → 见 §3.6 |
| 拉普兰德 | Sundial / Wolf Spirit / 「噤声」 | Spiritual Destruction |
| 逻各斯 | Synecdoche / Perish / Extended Acuity | Lexical Evolution |
| 流明 | In Drizzle, Privation / In Downpour, Grace / This Lantern Undying | An Everyman's Wish |
| 水月 | Awaken / Prisoner's Dilemma / Moon in the Water | Countertransference |
| 塞雷娅 | First Aid / Medicine Dispensing / Calcification | 本作「坚守」 → §3.6 |
| 推进之王 | Charge γ / Aerial Hammer / Skull Breaker | 本作「鼓舞」 → §3.6；成长节点「万兽之王」= King of Beasts（原作天赋） |
| 斯卡蒂 | Swift Strike γ / **Wave Strike** / Tidal Elegy | Abyssal Predator |
| 浊心斯卡蒂 | Chant of Returning by Varied Paths / Wish of Burial Beyond the Light / The Tide Surges, The Tide Recedes | Predatory Habits |
| 归溟幽灵鲨 | The Skill to Survive / The Thirst to Survive / The Pressure to Survive | Embraced Self |
| 铃兰 | I'll Do My Best / Childhood Frolic / Foxfire Haze | 本作「祈愿」 → §3.6；成长节点「画地为牢」= Binding Circle（原作天赋） |
| 德克萨斯 | Sword Rain / Charge γ / Torrential Sword Rain（`skchr_texas2_3`，缄默德克萨斯的三技能） | Tactical Delivery |
| 乌尔比安 | Contact Must Be Made / Boundaries Must Be Kept / Paths Must Be Opened | Nourish the Blood |
| 维什戴尔 | Localized Liquidation / Saturated Vengeance / Explosive Dawn | Souvenir |

**和现有 `en` 字段对不上、要改的 3 处**（第二步顺手改）：
1. 斯卡蒂二技能「跃浪击」：现写 `WAVEBREAKER`，官方是 **Wave Strike**（`skchr_skadi_2`）。
2. 德克萨斯二技能：现写 `CHARGE ORDER γ`，官方是 **Charge γ**（`skcom_charge_cost[3]`，与推进之王同一条通用技能）。
3. 拉普兰德三技能「噤声」：拉普兰德原作只有两个技能，「噤声」不是她的技能名；en_US 里同名的只有集成战略 #1 藏品 `rogue_1_relic_n15`「“噤声”」= **'Silence'**。现有 `SILENCE` 英文可以保留，但要在 docs/91 附录 B 记一笔「本作自拟、与原作藏品同名」，**请用户确认**。

普攻名、成长节点名、精英化形态名是本作自拟（docs/76 §5），英文意译，第三步随文本一起翻，不进本表（例外：上面两条原作天赋名）。

### 3.3 敌人与 Boss（官方）

来源：`enemy_handbook_table.enemyData.<id>.name`。

| 中文 | 英文 | 中文 | 英文 |
|---|---|---|---|
| 骨海漂流体 | Bone Sea Drifter | 底海滑动者 | Deep Sea Slider |
| 固海凿石者 | Ocean Stonecutter | 伊祖米克的子代 | Izumik's Offspring |
| 注亡拟嗣 | Baleful Broodling | 脊海喷吐者 | Ridge Sea Spitter |
| 壳海狂奔者 | Shell Sea Runner | 浮海飘航者 | Floating Sea Drifter |
| 钵海收割者 | Basin Sea Reaper | 深溟奠基者 | Nethersea Founder |
| 深溟引痕者 | Nethersea Brandguider | 深溟巢涌者 | Nethersea Swarmcaller |
| 塑路者分形 | Pathshaper Fractal | 伊莎玛拉之泪 | Ishar'mla's Tears |
| 囊海爬行者 | Pocket Sea Crawler | 掠海漂移体 | Skimming Sea Drifter |
| 投嗣育母 | Retching Broodmother | 箱形恐鱼 | Chest Seaborn |
| 塑路者 | Pathshaper | 伊祖米克，生态泉源 | Izumik, Source of Ecology |
| 圣徒伊比利亚 | Saint Iberia | 圣徒卡门 | Saint Carmen |
| 接潮主教 | Tidelinked Bishop | 接潮蔑死体 | Tidelinked Archon |
| 接潮斥亡体 | Tidelinked Immortal | “偏执泡影” | 'Paranoia Illusion'（`enemy_2037_sygirl`；集成战略结局档案里另写过 'Ghastly Paranoia'，以图鉴名为准） |
| 伊莎玛拉，腐化之心 | Ishar'mla, Heart of Corruption | 最后的骑士 | The Last Knight |
| 鸭爵 | Duck Lord | | |

统称：海嗣 = Seaborn，恐鱼 = Sea Terror（美服 `enemy_handbook_table` 的简介、`roguelike_topic_table` 都这么写）。名字里带 Seaborn 的恐鱼只有箱形恐鱼一种。

敌人招式名（骨刺扫击、酸蚀脉冲、交错潮环……共 32 个）是本作自拟，第三步意译。

### 3.4 藏品（集成战略 #2 原作名）

来源：`roguelike_topic_table.details.rogue_2.items.<id>.name`。265 件里 **262 件自动对上官方英文**（全部是 `rogue_2_*`，例：精选兽肉罐头 Featured Canned Meat、凉拌海草 Seaweed Salad、源石鸢尾花 Originium Iris）。对不上的 3 件是本作自加：**263 血魔的银杯、264 猎人的口粮、265 穿甲弹**，候选：

| 中文 | 候选 |
|---|---|
| 血魔的银杯 | **Vampire's Silver Chalice** / Vampire's Silver Cup（「血魔」官方英文是 Vampire：rogue_1_relic_r04「血魔的寝床」= Vampire's Bed；Sanguinarch 只指「血魔大君」） |
| 猎人的口粮 | **Hunter's Rations** / Hunter's Provisions |
| 穿甲弹 | **Armor-Piercing Rounds** / AP Rounds |

藏品的效果说明（adapt / desc）是本作改编，不能直接用原作 usage，第三步翻译。

### 3.5 机制词、地名、系统词（官方）

| 中文 | 英文 | 来源 |
|---|---|---|
| 水月与深蓝之树（集成战略 #2） | Mizuki & Caerula Arbor | roguelike_topic_table.topics.rogue_2.name |
| 深蓝之树 | Caerula Arbor | rogue_2_relic_curse_10 |
| 藏品 | Collectible | rogue_2 choices（「获得收藏品」Obtain Collectible） |
| 遭诅古物 | Cursed Curio | rogue_2 choice_ro2_11_1 |
| 源石锭 | Originium Ingot(s) | rogue_2_gold |
| 希望 | Hope | rogue_2_population |
| 灯火 | Light | rogue_2_san |
| 生命上限 | Max Life Points（属性面板 Max HP） | rogue_2_hpmax |
| 可携带干员数 / 编队上限 | Squad Size Limit | rogue_2_squad_capacity |
| 护盾 | Shield | gamedata_const ba.shield |
| 不期而遇 | Encounter | rogue_2 nodeTypeData.INCIDENT |
| 紧急作战 | Emergency Ops | BATTLE_ELITE |
| 险路恶敌 | Dreadful Foe | BATTLE_BOSS |
| 安全的角落 | Safe House | REST |
| 诡意行商 | Rogue Trader | BATTLE_SHOP |
| 得偿所愿 | Wish Fulfilled | WISH |
| 地区委托 / 郁金香的委托 | Regional Commissions / Tulip's Commission | MISSION、scene_ro2_task_enter |
| 认知塑造 | Cognitive Shaping | rogue_2 band unlockCondDesc |
| 认知塑造 11 节点 | Aggression / Survival Instincts / Appreciation of Life / Self-Preservation / Leadership Drive / Curiosity / Multi-Pass Information Processing / Hoarder / Negotiation / Danger Awareness / Precautionary Measures | customizeData.rogue_2.developments（官方带 I/II/III 后缀，本作按需要保留或去掉） |
| 招募券（按职业） | Recruitment Voucher（官方缩写 Vanguard Rec. Voucher 等） | rogue_1_recruit_ticket_* |
| 人事调度函 | HR Dispatch Letter | rogue_1_recruit_ticket_5star |
| 寻访 | Headhunting | character_table itemObtainApproach |
| 抗干扰指数 | Anti-Interference Index | rogue_3_vision（若用到） |
| 溟痕 | Nethersea Brand | character_table trap_061_creep |
| 罗德岛 | Rhodes Island | — |
| 伊比利亚 / 阿戈尔 | Iberia / Ægir | 多处（Saint Iberia、Waves of Ægir） |
| 审判庭 | Inquisition | char_4009_irene itemUsage |
| 深海猎人 | Abyssal Hunter | gamedata_const cc.g.abyssal |
| 海嗣 | Seaborn | token_10017_skadi2_dedant 等 |
| 博士 | Doctor | — |
| 精英化 / 精英一 / 精英二 | Promotion / Elite 1 / Elite 2（徽标 E1 / E2） | 官方通用写法 |
| 天赋 / 技能 / 技力 / 技力回复 | Talent / Skill / SP / SP Recovery | character_table 天赋 / 技能 / 「初始技力」= starting SP |
| 攻击力 / 防御力 / 法术抗性 / 攻击速度 / 生命 | ATK / DEF / RES / ASPD / HP | character_table potentialRanks、talents |
| 物理 / 法术 / 真实伤害 | Physical / Arts / True damage | enemy_handbook abilityList |
| 部署 / 再部署 / 阻挡 | Deploy / Redeployment / Block | skill_table、character_table |
| 眩晕 / 束缚 / 冻结 / 寒冷 / 沉睡 / 减速 / 脆弱 | Stun / Bind / Freeze / Cold / Sleep / Slow / Fragile | gamedata_const termDescriptionDict |
| 神经损伤 / 侵蚀损伤 / 元素损伤 / 凋亡损伤 / 灼燃损伤 | Nervous Impairment / Corrosion Damage / Elemental Injury / Necrosis Damage / Burn Damage | 同上 |
| 鼓舞 / 浮空 / 迷彩 / 隐匿 / 屏障 | Inspiration / Levitate / Camouflage / Invisible / Barrier | 同上 |

放技能、放终结技写 cast（自译）：自动释放 auto-cast，松手释放 release to cast。release 在操作说明里是「松手」，不用来写放技能。日、韩文见 §13、§14。

### 3.6 本作自创词（需用户定）

| 中文 | 说明 | 候选（加粗为推荐） |
|---|---|---|
| 队长 | 玩家操控的干员（docs/76 §5） | **Leader** / Captain / Squad Lead（官方集成战略有「Leader Squad」，Leader 最贴） |
| 灯油 | 掉落物，补灯火 | **Lamp Oil** / Oil |
| 通明 / 摇曳 / 暗淡 / 寂灭 | 灯火四档（只出现在整句里；当死因、当状态单独显示时写整词 Light Out / 灯火寂滅 / 등불 꺼짐，§16.8） | **Bright / Flickering / Dim / Out** · Radiant / Wavering / Faint / Extinguished |
| 照亮范围 | 灯火照到的半径 | **Light Radius** / Illumination |
| 照亮（状态） | 流明光弹 | **Illuminated** / Lit |
| 引航灯标（灯标） | 地图上的点灯目标 | **Guiding Beacon (Beacon)** / Pilot Lamp / Waymark |
| 光圈 | 灯标前的圈 | **Beacon Ring** / Light Circle |
| 光域 | 铃兰减速场 | **Foxfire Field** / Light Domain |
| 灯塔光圈 | 流明三技能区域 | **Lighthouse Zone** / Lantern Circle |
| 灯柱 | 伊祖米克战 | **Lamp Pillar** / Light Pillar |
| 黑潮 / 安全区 | 圈外 / 圈内 | **Black Tide / Safe Zone** · Dark Tide / Haven |
| 海嗣祭坛 / 抉择 | 祭坛事件 | **Seaborn Altar / Decision** · Seaborn Shrine / Choice |
| 终结技 | 队长 Q | **Ultimate** / Finisher / Final Order |
| 连携 | 自动连携 | **Link** / Combo / Chain |
| 随行 / 突击 / 部署 / 集火 | 指挥 v2 四指令 | **Follow / Assault / Deploy / Focus Fire** · Escort / Charge / Deploy / Focus |
| 生机细胞 | 局外成长货币 | **Vital Cells** / Life Cells / Bio Cells |
| 作战记录 | 局终统计（原作「作战记录」是经验道具 Battle Record，避开） | **Mission Report** / Combat Log / Op Record |
| 寻访凭证 | 本作抽卡券（原作寻访凭证无 en 对照项） | **Headhunting Permit**（国际服通用写法）/ Headhunting Ticket |
| 潮位 X · 昏灯 等难度 | 难度档 | 「潮位」**Tide Level** / Tide；「昏灯」**Dim Lamp**（现有 en 已是 DIM LAMP） |
| 藏品稀有度 基础 / 核心 / 稀有 / 升华 / 结局 | 本作分档 | **Basic / Core / Rare / Ascended / Ending** · Common / Core / Rare / Sublime |
| 7 个流派（近战扩域 / 多弹火力 / 召唤驻场 / 控场引爆 / 弱点收割 / 护盾反击 / 治疗转伤） | relics.json lane_names | **Melee Reach / Barrage / Summons / Control & Detonate / Weakpoint Harvest / Shield Counter / Heal to Harm** · 各给一个更短的 chip 版第三步定 |
| 升级卡三类 生存 / 机动 / 协同 | cards.json | **Survival / Mobility / Synergy** · Endure / Move / Teamwork |
| 凯尔希 / 塞雷娅 / 推进之王 / 铃兰的天赋（指挥 / 坚守 / 鼓舞 / 祈愿） | 本作天赋名，原作无同名天赋 | **Command / Steadfast / Rally / Prayer**（「鼓舞」不用官方状态词 Inspiration，免得和状态混） |
| 勋章名（深蓝之下、泡影散尽等 19 个） | 本作自拟 | 第三步逐条给候选 |

---

## 4. 英文口吻（docs/76 的英文版，第二步并入 docs/76 §9）

目标：读起来像国际服的终端与档案——**短、冷静、信息密**，和中文版同一套约束，只是换成英文的写法。

| 类别 | 英文写法 | 例 |
|---|---|---|
| 界面、横幅、提示 | 终端口吻，祈使句或短陈述，不用感叹号。横幅「事件 —— 指示」保留为 `Event — Instruction` | `Seaborn Altar 'Decision I' has appeared — approach it to decide` |
| 技能 / 天赋 / 藏品效果 | 官方技能描述的句法：主语可省，现在时，数值在前，条件在后，例外用 `(Bosses excepted)` 或 `(not on Bosses)` 二选一，全篇统一 | `When the Leader takes more than 10% Max HP in one hit, nearby enemies are Stunned for 3s (not on Bosses)` |
| 状态词 | 官方关键词首字母大写：Stun、Bind、Freeze、Fragile、Nervous Impairment、Corrosion Damage | — |
| 档案（lore） | 人事档案腔，第三人称、过去时；**引言用 en_US `character_table.itemUsage`**（招聘合同，即 docs/76 §4.1 用的那句的官方英文），一字不改；正文只转述官方英文档案（`handbook_info_table` en_US）里有的事 | Irene：`Inquisition Messenger Irene, fighting to protect Iberia's coastline.` |
| 敌人档案 | 现场观察记录，短句，停在一个画面上；敌人名与官方图鉴一致 | — |
| 结局、事件 | 行动记录，一两句；集成战略原作事件 / 结局有官方英文的，标题与选项用官方（`choiceScenes` / `endbook`） | `Tulip's Commission` |
| 商人台词 | 口语、简短，可以有角色味 | — |
| 第二人称 | `you` 指博士 / 玩家；不用 `Your Excellency`、`Commander` | — |

英文禁用写法（对应 docs/76 §3）：
- 宣传腔：`epic`、`ultimate power`、`unleash`、`embark on a journey`、`adventure`（一局 = `run`；正文叫 `operation` 或 `run` 二选一，**推荐 run**，界面短标签可用 `this run`）。
- 空洞程度词：`massive`、`powerful`、`a bit`、`greatly` → 写数字。
- 段尾感悟、口号、排比、反问铺垫（`It's not X, it's Y`）。
- 叙事里堆破折号（em dash 只用于横幅格式）。
- 性别中立：泛指干员用 `the Operator` / `they`；具体某人用官方代词。
- 美式拼写（Armor、Color、Defense），与国际服一致；数字用阿拉伯数字，时间 `10s`、`10:00`，乘号 `×`。

---

## 5. 招募卡简介（用户亲写，20 条）

`characters/*.json` 的 `gallery.intro`，含梗，按记忆「不按 docs/76 改」。翻译时保留原意和梗，**每条给直译 + 意译两版，难翻的标出来让用户定**，不自己替换笑点。第三步单独出一张对照表（docs/276 附录），不和其他文字混在一起审。

---

## 6. 工作量与拆分

按「第二步 / 第三步」排，单位是一个会话的工作日（含自查，不含等用户审）。

| 包 | 内容 | 估时 | 依赖 | 可并行 |
|---|---|---|---|---|
| F 框架 | autoload `L`、TranslationServer 接入、设置语言行、系统语言缺省、UI 折行分语言、fit 系列英文参数、字体子集脚本、`l10n_check` 进快检 | 1–1.5 天 | — | 先做，其余都依赖它的键规则 |
| X1 数据抽取 | `l10n_extract.py` 处理全部 json → CSV；Data 读取接 `L.data` | 0.5–1 天 | F 的键规则 | 与 X2 并行 |
| X2 脚本改写 | 2 400 条 gd 字面量改 tr()，拼句改模板；按目录分 3 份：screens / 顶层+core+render / run+characters+enemies | 2–3 天（3 个会话并行约 1 天） | F | 三份互不碰文件，可并行；**但会和正在改这些文件的特效 / Boss / HUD 会话冲突**，建议每份小步合入 |
| G 术语定稿 | 用户定 §3.6；`l10n_glossary.py` 全表比对生成 `l10n/terms.csv` | 0.5 天 | 用户定 | 与 F 并行 |
| T 翻译 | 约 5 000 条 / 6–7 万词。分包：①界面 + HUD + 设置 + 引导 ②干员 20 人 ③藏品 265 件 ④事件 + 结局 + 档案 ⑤敌人 / Boss / 招式 / 勋章 / 制作名单 | 每包 0.5–1 天，共 3–4 天 | G、X1/X2 生成 CSV | 5 包可并行（各自一份 CSV） |
| U 界面适配 | 英文下逐屏截图（GCP，本机最多 1 个 Godot），修溢出、短名、版式分支 | 1.5–2 天 | T 至少完成①② | 截图批跑走 GCP，修版式串行（同改 ui.gd） |
| V 验收 | 全屏双比例截图表、最长文本压力测试、占位符 / 缺键检查、网页包体复核（字体子集） | 0.5 天 | U | — |

合计约 8–11 个会话日；并行后墙钟约 4–5 天。

**风险**
1. 脚本改写和其他会话并行改同一批文件（screens/*、bosses/*），冲突概率高 → X2 按目录小步合入；新代码从第二步起直接写键。
2. 中文文案还在频繁改（数值调整会改 desc）→ CSV 带中文原文列 + `l10n_check` 报「中文已变、英文待更新」，不要求冻结中文。
3. 字体子集漏字 → 子集由 CSV 实际字符生成，快检里比对。
4. 网页包体：英文 CSV 约 0.5 MiB（.translation 二进制更小），字体 +0.1 MiB，在预算内（docs 记忆：现 43.96 MiB）。

---

## 7. 待用户定

> 11-05 晚用户：「本地化翻译我觉得可以先做起来，把怪物相关的和干员介绍相关的先做了。或许可以调用gcp的api来做？」协调人按本文建议**暂定**：方案、缺省语言、字体照本文；队长 = Leader、终结技 = Ultimate、连携 = Link、一局 = run；拉普兰德「噤声」= **Hush**（不用原作藏品的 Silence）。§3.6 其余推荐词也先按加粗项用，CSV 里来源记「暂定」，用户以后可改。进度见 §8。

1. 方案：TranslationServer + CSV + 模块键（§2.1–2.2）。
2. 缺省语言按系统语言，B站 Toy 固定中文（§2.4）。
3. 字体：沿用 Noto Sans + Montserrat（方案 A），不换像素字体（§2.7）。
4. §3.6 自创词候选（尤其：队长 = Leader、终结技 = Ultimate、连携 = Link、一局 = run、灯火四档名）。
5. §3.2 拉普兰德「噤声」与原作藏品同名，是否保留 `Silence`。
6. 拆分与并行（§6）：第二步开 1 个框架会话，框架合入后再开 3 个脚本改写 + 5 个翻译会话。

---

## 8. 进度：第一批英文初稿（11-05，干员 + 怪物）

用户 11-05 晚定先做怪物和干员两块、用 GCP 出初稿；框架未搭，**游戏代码未改**。

**产物**
- `game/l10n/ops.csv`（1 937 条）、`game/l10n/enemies.csv`（457 条），列 `key,zh,en,source,note`；`source` = 官方 / 暂定 / 模型 / 人改。目录里放了 `.gdignore`，框架接入前 Godot 不导入这两份表。
- 对照样张：docs/277_english_preview.md（20 条代表 + 6 条难翻简介）。
- 脚本：`tools/l10n/extract.py`（抽取 + 官方术语表）、`tools/l10n/translate_vertex.py`（Vertex 批量翻 + 合成 CSV + 自动检查）、`tools/l10n/preview.py`（样张）；人工改稿在 `tools/l10n/review/<模块>.json`（键 = 中文原文）。原作参照与模型缓存在 `build/l10n_ref/`、`build/l10n_work/`，不进 git。

**范围**
- 干员：20 人 json 的玩家可见字段（名字、职业、普攻 / 技能 / 天赋 / 成长 / 精英化 / 指挥响应的名字与说明、图鉴标签与定位、招募卡简介、技能状态名、伤害来源名）、`ult_text.json`（终结技 / 连携）、`lore.json` 干员与职业条目（档案正文与栏位）。
- 怪物：`enemies.json`、`lore.json` 敌人条目、`gallery.gd` 的 ENEMY_DESC、`scripts/enemies/**.gd` 里的招式名 / 横幅 / 飘字（278 条，键按文件 + 序号，框架阶段再挂 tr）。

**做法**
1. 整串能在 en_US 原表查到的名字（干员、技能、天赋、敌人、藏品、职业、分支、状态词、集成战略 #2 结局名、猎潮的骑士、大群 = We Many）不送模型，直接写官方英文，备注写表名和键：共 273 条。暂定词（§7）54 条。
2. 干员档案首句（招聘合同）一律替换成官方 `itemUsage` 英文（20 条）；招募卡简介里引用了官方原句的，用官方英文（能天使整句、铃兰 / 水月 / 星熊 / 乌尔比安的半句）。
3. 其余去重后 1 217 条送 Vertex `gemini-3.1-pro-preview`，每批 ≤ 30 条或 ≤ 1 800 字，提示词带本文 §3 术语、§4 口吻、本批出现的官方名、已译短名；429 / 5xx / 401 退避重试，缓存续跑。
4. 合成 CSV 时自动检查：占位符（`{$…}`、`%d`）中英一致；「」引用的名字与本表译名一致；官方名是否用上；定宽小格子（标签、档案栏位）英文宽度超过中文 1.8 倍记「可能偏长」；一批成规律的写法统一改（FIXES：Ishar'mla 拼写、We Many 不带 the、恐鱼 = Sea Terror（12-25 前写的是 Seaborn，见 §16）、禁用词 unleash / powerful 等）。

**复核结果**：占位符不一致 0；引用名对不上 0；空缺 0。人改 152 条，主要是：标签撞名（护卫 / Guard、格挡 / Block）、连携触发条件统一句式、几个成长节点 / 终结技名意译不顺、招募卡简介 20 条逐条重写并给候选。「可能偏长」31 条留到界面适配时按截图定。模型稿未逐句精修的部分（约 1 900 条说明文字）只过了自动检查和抽读，第三步截图验收时再改。

**招募卡简介**：20 条都在 CSV 备注里附了候选 2；6 条难翻的，11-05 协调人查证后定了 3 条：推进之王按 en_US 悖论模拟「头阵冲锋」关卡简介的官方措辞改写（en_US 原表没有 wiki.gg 引的 Bring the hammer out… 两句）；逻各斯 = 'Lady' + stool racing competition（档案资料三官方原文；'Lady' 12-23 作废，改用国际服档案的 'Hostess'，见 §16）；铃兰前句官方、后句直译。仍待用户定 3 条（凯尔希「划掉」、斯卡蒂「电工」、维什戴尔「我的天哪」），列在 docs/277 末尾。

**费用**（Vertex 返回的 usageMetadata 按 Gemini 3 Pro 预览档 输入 $2 / 输出含思考 $12 每百万 token 估，以 Vertex 账单为准）：试跑 10 条 $0.06（外推干员块 $4.9）；实际干员块 $2.82（33 次调用）、怪物块 $0.68（12 次；另有一版被废弃的初稿 $0.61），加试跑合计约 **$4.2**。大头是模型思考 token（约占 60%）。照这个比例，全游戏约 10 万字全翻一遍约 $12–15。

**下一步（等用户定）**：§7 暂定词与 6 条简介；然后搭框架（§2.4），把这两份 CSV 接进 TranslationServer，再翻其余模块。

---

## 9. 英文超框预检与处理办法（11-05）

（12-25 起外文一律先译再量，做法和函数见 §16.7；本节是 11 月的估算和当时定的次序。）

用户 11-05：「英文版本的会不会字太多导致放不下」。框架还没接，先离线量一轮：`tools/l10n/overflow_check.py`，结果全表 `build/l10n_work/overflow.csv`，前 30 条见 docs/278。

**量法**：用游戏的字体量像素宽度（中文 `ui.ttf`；英文 Noto Sans Bold，按 §2.7 方案 A），尺寸按桌面 1280×720 设计像素。占位符 `{$…}` 按「12.5」量。折行中文按字、英文按词，算行数。框宽和字号取自界面代码：

| 界面 | 框 | 字号（fit 表） | 出处 |
|---|---|---|---|
| 升级卡一句话 / 招募卡简介 | 232 × 116 | 14 → 13 | choice_panel.gd CARD_W − 40、DESC_H_DESK_C；卡面只写说明第一句（`brief()`），招募卡写整段简介 |
| 图鉴技能行 | 宽 288，高按中文行数分 | 12 → 10 | gallery.gd `_panel_x` 932–1244、`_row_heights` |
| 图鉴说明栏 / 档案 | 宽 312 | 13 → 10 | gallery.gd `_draw_data` |
| Boss 出场台词 / 副标题 | 921 单行 | 14 → 11 | boss_intro.gd `vs.x × 0.72` |
| 横幅 | ≤ 1152 单行 | 21 | hud_banners.gd |
| 名字（技能 / 节点 / 招式） | 约 200 单行 | 13 | gallery.gd 技能行 / 成长树、choice_panel 卡名 |
| 标签、档案栏位、HUD 状态名、连携触发条件 | 取不准 | 11–12 | 按「英文 ÷ 中文」：格子宽取中文 × 1.6（至少 56 px） |

允许高度取「框高」和「中文实际占用」中较大的一个：中文本来就超框的段落已经有详情键、悬停全文、可点开的行，这里只算英文比中文多出来的部分。误差约 ±5%（PIL 与 Godot TextParagraph 的断行、字距不完全一样），最终以第三步截图为准。

**结果**：量了 2 176 条，超框 289 条（13%）。

| 界面 | 量 | 放得下 | 缩字号可解 | 改短或多折一行 | 必须改短 / 短版 |
|---|---|---|---|---|---|
| 图鉴技能行说明 | 199 | 19 | 0 | 133 | 47 |
| 标签 / 档案栏位 / 状态名 | 503 | 457 | 23 | 0 | 23 |
| 连携触发条件 | 37 | 9 | 19 | 0 | 9 |
| 名字 | 999 | 976 | 14 | 0 | 9 |
| 图鉴说明栏 | 62 | 56 | 0 | 0 | 6 |
| 升级卡一句话 / 招募卡简介 | 261 | 255 | 6 | 0 | 0 |
| 横幅、档案、Boss 出场台词 / 副标题 | 115 | 115 | 0 | 0 | 0 |

招募卡简介 20 条全部放得下（最多缩到 13 号）。主要问题是**图鉴技能行**：英文行数一般是中文的 1.6–2 倍，超出部分有 90 条在半行以内、74 条约 1 行、16 条 2 行以上。

**处理办法（按优先级，协调人 11-05 定）**

1. **英文改短**：适用于技能行、图鉴说明栏的 47 + 6 条严重项。删冗余，**术语和数值不动**。常见可删的写法：`Activates after 1 charge and remains active permanently` → `Permanent after 1 charge`；`deals damage equal to … times ATK` → `deals …× ATK damage`；`within a radius of X` → `within X`；`the Leader's` 在不会误读的地方省掉；括号里的例外统一成 `(Bosses excepted)`、`(halved on Elites)` 这类短写法。由本地化会话逐条改，结果记「人改」。
2. **多折一行，界面撑开**：技能行的 133 条。`gallery._row_heights` 本来就按各行实际行数分高度，点开的一行（`row_sel`）能拿满；英文下把整页的放不下兜底从「只留标题 + 一行」改成「标题 + 两行」，另外再允许图鉴右栏向下滚动。框架阶段改 gallery.gd。
3. **`ui.gd` 的 fit 系列自动缩字号，下限为原字号的 85%**：连携触发条件、名字、卡面的 39 条。英文下 fit 表补一档：例如卡面 `[14, 13]` 加到 `[14, 13, 12]`，名字 13 → 11。不低于 docs/37 的手机正文下限。
4. **短版译文 `<key>_short`**：放不进定宽格子的 HUD 状态名、标签、阵营名、按钮，共 23 条加触发条件 9 条。CSV 加行 `<key>_short`，代码里定宽位置读短版、悬停 / 图鉴读全名。例：`碎漩狂舞` 状态名 `Dance of the Shattered Maelstrom` → 短版 `Maelstrom`；`龙门近卫局` → `L.G.D.`（国际服常用缩写）；`神经损伤` 格子里写 `Nerve`、悬停写全称；`精英开始读招` → `Elite wind-up`。

框架接入后，`overflow_check.py` 改成读游戏实际的框（截图前跑一遍），第三步再逐屏截图验收（GCP，本机最多 1 个 Godot）。

---

## 10. 框架（11-06，分支 claude/english-framework，基于 claude/integ-1105）

用户「开工」。按 §2 与 §9 搭好框架，接通干员、怪物两块；其余模块切到英文时仍显示中文，不崩、不出空 key。

**文件**
- `game/scripts/core/loc.gd`：本地化模块（静态函数，不是 autoload）。
- `game/l10n/<模块>.csv` + `.csv.import`：Godot CSV 翻译表，列 `keys,en,_zh,_source,_note`（`_` 开头的列导入时跳过，只给人看）；`compress=0`，好让 loc.gd 列出全部键做模板。导入生成的 `*.en.translation` 不提交（`game/l10n/.gitignore`）。CSV 由 `tools/l10n/translate_vertex.py csv <模块>` 生成，**不要手改**；人工改稿写 `tools/l10n/review/<模块>.json`（键 = 中文原文），短版写 `tools/l10n/review/short.json`。
- 设置「画面」页第一行「语言 / Language」：两格 中文 / English，存档 `game/lang`（`auto` / `zh` / `en`）。B站 Toy 版不列出、固定中文。调试命令行 `--lang=en` / `--lang=zh` 强制本次语言。

**三种查法**
1. **路径键**（`op.mizuki.skills.1.desc`）：`operator_defs.load_def` 在填数**之前**用 `Loc.tree()` 把说明类长文本（desc / brief / branch_desc / intro / trigger / hint / banner / line / text / lore）换成英文模板，`{$键}` 仍由 `fill_line` 填。
2. **原文键**（键 = 中文原文）：`ui.gd` 的绘制 / 量宽助手（text / ctext / cwidth / fit / fit_line / text_fit / wrap_lines / text_at / button / heading / strip / deploy_button / stat_big）入口先过 `Loc.s()`，名字、标签、Boss 招式名、横幅、档案、敌人机制行都走这里。**名字和伤害来源名不在读 JSON 时换**：代码拿它们当 ID 比（`fx_pxplane` 按技能名分派、`melee_impact.HEAVY`、`run_stats` 伤害来源），换了逻辑会断。
3. **模板**：已经填过数的句子（终结技说明、「二重咏唱 ×3」「-12 震撼」这类状态 / 飘字）按原文里的 `{$…}` / `%d` / `%s` 生成正则，匹配后把数字填进英文模板；`%s` 捕到的中文再查一次。模板按第一个中文二字组分桶，查过的串进缓存（4096 条）。

定宽胶囊（tab / chip / chip_row / pill / btab / ctag）用 `Loc.short()`：先查 `short:<原文>`，没有就同 `s()`。

**缺省语言**：「跟随系统」由 `Loc.resolve()` 解析。`Loc.AUTO_EN_READY = false` 时一律解析成中文：英文未覆盖全部模块之前，系统语言是英文的玩家先看到完整中文，不会看到中英夹杂；在设置里手动选 English 不受影响。**全部模块翻完、第三步验收后改成 true**（协调人定的「缺省跟系统」在那时生效）。

**英文排版（§9 接入）**
- 折行：`UI.BRK` 已含 `BREAK_WORD_BOUND`；`soft()` 只给汉字插零宽空格，英文按词断行。
- `UI.fit`：英文下字号表补一档（`sizes[-1] − 1`，不低于首档 85%）；`_fit_line`：英文下最小字号放宽到原字号 85%。
- `UI.strip`：英文小标与译名相同（`VANGUARD` / `Vanguard`）时只写一次。
- 图鉴技能行（`gallery._row_heights`）：英文下每行保底高度多一行（36 / 58 px）。点开的一行（`row_sel`）照旧拿满。**右栏整体滚动这一版没做**：截图看保底加一行 + 点开展开后是否还不够，再定。
- 升级卡：`choice_panel.brief()` 英文按「; 」「. 」截第一句（`_brief_en`）；精英化卡的一句话改整句模板 `Unlocks Skill N · <技能名>`。

**快检**：`check.py --only l10n`（查表 / 模板 / 短版 / 回退 / 20 人说明无残留占位 / 切回中文一字不差），`--only ui_smoke_en`（界面冒烟英文版）。本机 11-06 跑过：l10n、ui_smoke、ui_smoke_en、card_desc、card_desc_fit、touch_layout 全部通过；干员长文本 482 条英文模式下 0 条残留中文。

**截图**：`tools/l10n/l10n_shots.py`（GCP，`docs/256` custom 任务）中英各截：标题、选人、图鉴（水月 / 斯卡蒂 / 凯尔希 的档案·技能·成长，骨海漂流体 / 钵海收割者 / 箱形恐鱼 / 伊祖米克 / 接潮主教）、设置、HUD、招募卡、升级卡 ×3、属性面板。

**已知限制**
- 直接调 `draw_string` / `font.get_string_size` 的地方（全项目约 140 处）不经过 UI 助手：这些字不翻，量宽也还是按中文。由脚本改写会话逐屏改成 UI 助手或 `Loc.s()`。
- 同一句中文在不同位置译法不同时，原文键只能取一个（按 官方 > 暂定 > 人改 > 模型）。
- 新测试脚本的 `.gd.uid` 没生成（本机当时已有别的 Godot 在跑，没再开导入）；合入时整合会话导入后补。

## 11. 后续拆分（框架合入后由协调人开）

脚本改写 3 个（都基于框架合入后的整合分支；各自只碰自己目录，小步合入；不碰 fx_pxplane.gd 与终结技代码 ult*.gd）：

| 会话 | 范围 | 做什么 |
|---|---|---|
| l10n-script-screens | `game/scripts/screens/*.gd`（约 1 770 条字面量） | 界面字面量改 `tr` 键或原文键入表；拼句改整句模板；直接 `draw_string` 的改走 UI 助手；按 `check.py --only l10n ui_smoke_en` 验 |
| l10n-script-core | 顶层 `gallery.gd / title.gd / settings_panel.gd / endings.gd / data.gd / relic_fx.gd`、`core/`、`render/`（约 1 130 条，perf_report 不翻） | 同上；图鉴右栏滚动（§10 已知限制）在这里做 |
| l10n-script-run | `run/`、`characters/`（除 ult*.gd）、`enemies/`（招式名已入表，只改拼句与飘字格式） | 同上；伤害来源名（作战记录）走原文键，不改 ID |

翻译 5 个（`tools/l10n` 流水线：extract → translate_vertex run → 复核 → csv；各写自己的 CSV 模块，互不冲突；可与脚本改写并行）：

| 会话 | 模块 CSV | 内容 |
|---|---|---|
| l10n-tr-ui | `ui.csv` | 界面、HUD、设置、指南 guide.json、新手引导 onboard.json、制作名单 credits.json |
| l10n-tr-relics | `relics.csv` | 藏品 265 件（名字 262 件官方）、relic_effects、流派名、稀有度 |
| l10n-tr-events | `events.csv` | waves.json / events_v2.json 事件与选项、结局 endings.gd、档案剩余条目 |
| l10n-tr-meta | `meta.csv` | 认知塑造 meta_tree / meta_roots（11 节点官方）、升级卡 cards.json、勋章 medals.json、练习编队、连携 synergy.json |
| l10n-tr-review | 不新建模块 | 精修 ops / enemies 两块模型稿（约 1 900 条说明只过了自动检查），按 overflow_check 结果改短 53 条严重项 |

翻译会话的 extract 白名单要按自己的文件扩（`tools/l10n/extract.py`），新模块名加到 `Loc.MODULES` 并带 `.csv.import`（compress=0）。全部翻完后：`Loc.AUTO_EN_READY = true`，第三步逐屏截图验收（GCP）。

---

## 12. 全模块接入（11-11，分支 claude/english-1111，基于 main 175e43971）

用户：「英语可以继续做下去了」；「英文翻译我这里不想过目，迭代得差不多了就可以合，记得标注是 AI 翻译的」；「多语言只上 itch，B 站 Toy 版不上英文」（均经协调人转达）。

**做法改动**：§11 原计划的 3 个脚本改写 + 5 个翻译会话没有拆，改由本会话一次做完。其余模块不改成 tr 键，而是沿用 §10 的「原文键」：抽出全部中文字面量和 JSON 文本，翻好写进模块 CSV；`ui.gd` 绘制助手、直接 `draw_string` 的地方（约 70 处机械包上 `Loc.s()`）、逐字绘制的函数（开头整串查表）在显示时按原文查。拼句的地方（图鉴敌人机制行、终结技 / 连携行、升级卡一句话）已在 §10 改整句模板，其余拼句截图里发现再改。

| 模块 CSV | 来源 | 条目 | 官方 | 模型 | 校对改 |
|---|---|---|---|---|---|
| ops | 干员 json、ult_text、lore 干员 | 约 1 940 | 238 + 暂定 54 | 1 429 | 73 |
| enemies | enemies.json、lore 敌人、ENEMY_DESC、enemies/**.gd | 457 | 35 | 396 | 21 |
| ui | 顶层 / screens / core / render / world 脚本，guide / onboard / credits / balance.txt / 启动页分类 / doctor | 约 2 550 | 106 + 暂定 86 | 2 025 | 335 |
| relics | relics.json（名字 262 件官方；原作说明 254 件对上官方 usage）、relic_effects | 1 714 | 644 | 1 017 | 53 |
| events | waves / events_v2（集成战略 #2 事件、选项标题对上官方） | 317 | 130 | 163 | 24 |
| meta | 认知塑造、升级卡、蚀刻章、连携、练习编队 | 279 | 3 | 269 | 7 |
| run | run / characters / allies 脚本（伤害来源名、横幅、飘字；终结技代码只抽字符串不改） | 1 262 | 70 + 暂定 29 | 1 043 | 120 |

- **第二遍校对**：`translate_vertex.py proof <模块>`，Vertex Gemini 逐批对照中英，只回需要改的条目（误译、残留中文、术语不统一、占位符、禁用词、短标签变长句），结果 `build/l10n_work/proof_<模块>.json`，合成 CSV 时来源记「校对」。
- **重名原文**：同一句中文在多个模块里时，以已复核的 ops / enemies 为准，其余模块不再写这条原文键。
- **花费**：本轮翻译 + 校对约 $15.7（Vertex，按 3.1 Pro 预览档估；含 ops 旧用量）。
- **工作树被清后恢复**：`tools/l10n/seed_cache.py` 从已提交的 CSV 反推翻译缓存；参照表重下到 `build/l10n_ref/`。
- **CSV 固定 LF**（`.gitattributes`）：多行原文键在 CRLF 检出时会混进回车符，查表对不上。

**AI 翻译标注**：设置「语言 / Language」行在英文下写 `AI-translated`；标题页桌面版页脚声明上方一行 `English text is AI-translated from the Chinese original.`

**B站 Toy 版不带英文**：`export_web.py --toy` 往包里的 build.json 写 `lang_lock: "zh"`，并把 `game/l10n` 整个排除（打印少带的大小，约 1.7 MiB 未压缩）；导出后扫 `index.pck`，出现任何 `l10n/<模块>.en.translation` / `.csv` 就中止。运行时 `Cfg.lang_locked()`（build.json 锁或在 Toy 容器里）→ `Loc.resolve` 一律中文、设置不列语言行、不读翻译表。没有另加英文字体或英文专用贴图。快检 `l10n` 覆盖锁定判定。

**截图与预审**：`tools/l10n/l10n_shots.py` 在 GCP 上中英 × 桌面 1280×720 / 手机 1560×720（--touch）各跑一遍 `tests/l10n_shots`（标题、难度、认知塑造、蚀刻章、操作说明、致谢、寻访、选人、图鉴干员 / 敌人 / Boss / 道具 / 藏品 / 结局 / 事件、设置、HUD、招募 / 升级 / 藏品卡、属性、暂停、结算胜 / 败、作战记录）；`tools/l10n/l10n_vreview.py` 用 Vertex Gemini（flash）逐张查残留中文、溢出、重叠、截断、裸 key。

**迭代记录（预审高严重度条数）**：A 轮 39 → B 轮 23（补 screens/settle、native 抽取）→ C 轮 16（其中图鉴手机右栏「截断」6 条、结算数字「重叠」2 条中文版同样如此：右栏按设计出屏、数字是滚动动画，判为误报）。C 轮后的改动：

- **extra 模块**：`Loc.record_missing` 记下英文模式下仍是中文的原文，截图测试写 `missing_<tag>.txt`；`tools/l10n/collect_missing.py` 收成 `build/l10n_work/extra.items.json`（去掉旧拆法产生的半截片段），照常 `translate_vertex.py csv → proof → csv extra`；人工补条 `review/extra.json`。
- **跨模块统一**：`tools/l10n/review/canon.json`（同一原文在各模块译法不一 40 处 → 剩 5 处单字，单字不在显示时单独查）。只覆盖已有条目，不新增。`平凡即是喜乐` 统一 Precious Days（校对给的「官方英文名」查无实据，不采用）。
- **拼接串规则**（`Loc._split_fallback`）：卡名「协同 · 专」换回表里的「协同·专」再查；`S1「秘杖·速充模式」` 括号里单独查、换英文引号；末尾计数 / 括号 / 时间（`12:22`）先剥；分隔符加全角空格（手机档案）与「，」。
- **界面**：入队加成整句在 `squad.join_bonus_text` 直接拼英文；属性页 / HUD 计数标签用短版 `Ingots`；手机设置语言行补选项、英文下不画名称旁的装饰小英文；画质选项短版 `Auto / Med`；藏品 / 升级卡英文下不再并排重复的类别词（压到「详情」）、名字先翻再量宽、无图标首字取英文首字母；结算「Run Complete」缩字号放进色块。

**D → F 轮**（11-12）：D 轮 11 → E 轮 7 → F 轮 2。F 轮剩的 2 条都是手机图鉴右栏「截断」，中文版截图一样（右栏按设计出屏），判为误报；另有 1 条「中文残留」落在属性页淡入帧上，实际是英文，也是误判。快检 l10n / ui_smoke / ui_smoke_en / card_desc / card_desc_fit / touch_layout 全过。D 轮后的改动：

- **拼接串**：「触发：<整句线索>」冒号两边都整串查得到时先按冒号拆（不然括号 / 逗号规则会把线索拆碎）；折行折在名字中间时（`S1「指令\n结构加固」`）先去换行、补冒号或中点整串查；不含汉字的串，全角标点换成英文标点（致谢页 `PRTS Wiki；…（Kengxxiao）。`）。
- **界面**：蚀刻章套组名按左栏宽缩字号；章名与获得状态走翻译；结算 / 作战记录图标的占位字用译名首字母；作战记录与结算小字写 `Squad DMG · DPS` / `DPS`；手机选人职业筛选用短版（VAN / GRD / DEF …）、标题用 `Pick Operator`；手机图鉴页签缩字号，标题只留 `Archive`；卡名按画名字的粗体量宽（原来用正文字体量，量出来偏窄，长名被裁）；致谢页英文标题按左栏宽缩字号。
- **`Loc.AUTO_EN_READY = true`**：系统语言不是中文时，「跟随系统」选英文；Toy 版仍锁中文。
- **花费**：预审每轮 Vertex flash 约 1.3–2.0 美元（76 张）；extra 补翻 + 校对每轮 0.1 美元左右。

**已知剩余（中低，不挡合入）**：手机藏品卡说明较长时出省略号（点「详情」看全文）；手机图鉴右栏、选人技能行在 740 宽视口里出屏（中文同样）；个别模板译法 Team / Squad 不统一（如「全队攻速」模板）。

---

## 13. 日文版（11-15，分支 claude/distracted-elbakyan-fbb4e3，基于 main 90ee887c7）

用户 11-15（经协调人）：「加日语版，工作量你做，相信没问题」；itch 简介同时改三语（docs/100 §2）。和英文一样标 AI 翻译、只上 itch，B 站 Toy 版仍锁中文。

**框架改动（loc.gd）**
- `Loc.LANGS = ["zh", "en", "ja"]`；`Loc.on()` = 显示译文（非中文），`Loc.en()` 只留给英文专用排版（按词断行、缩字号下限、去重复英文小字），`Loc.ja()` 给少数整句分支。
- 回退顺序 ja → en → zh：切日文时先读英文表（TranslationServer 的 fallback 是 en），日文缺条退英文，再缺是中文原文。模板按语言分开存，日文模板插在桶前、英文模板打底。
- 「跟随系统」：系统语言 ja 选日文（`AUTO_JA_READY`），其余非中文选英文。Toy 锁中文不变（`resolve(…, toy=true)`）。
- 拆段规则日文版：冒号用「：」、名字括号保留「」、分隔符「·」→「・」、「，」→「、」，括号尾巴保留全角。
- 语言选项名永远用本语言写（`Loc.NATIVE`：中文 / English / 日本語，不再被翻成 Chinese）。

**CSV**：列改为 `keys,en,ja,_zh,_source,_note,_ja_note`。ja 列由 `tools/l10n/translate_ja.py` 写（`glossary` → `run` → `qa` → `csv`），以已提交的 CSV 为准、按原文去重翻译，缓存 `build/l10n_work/cache_ja.json`（不进 git）。`_ja_note` 记来源：`官方：<ja_JP 表路径>` / `暂定` / `自译`（模型意译，查不到日服官方名的都算）/ `人改`（`tools/l10n/review/ja.json`）。`translate_vertex.py csv` 重写 CSV 时按键保留 ja 两列。
- 官方日文来自 ArknightsGameData_YoStar ja_JP（character / skill / enemy_handbook / roguelike_topic / gamedata_const / uniequip，下载在 `build/l10n_ref/ja_*.json`，不进 git、不进包）：干员、技能、天赋、敌人、rogue_2 藏品名与说明、事件标题、术语（スタン、足止め…）、结局名、招聘合同。
- 自创词定稿（`PROVISIONAL_JA`）：队长 リーダー、终结技 必殺技、连携 連携、灯火四档 明明 / 揺曳 / 幽幽 / 寂滅（官方）、引航灯标 導きの灯標、精英一 / 二 昇進1 / 2、藏品 秘宝、源石锭 源石錐、认知塑造 認知形成（后三条官方）。
- 放技能、放终结技写 発動（官方「スキル発動」）：自动释放 自動発動，松手释放 離して発動。解放 只写「解锁」。放出冲击波、脉冲、弹幕写 放つ。
- 招募卡简介（用户亲写）：送模型时标 `intro`，要求保留原意和梗，引用原作的句子给官方日文招聘合同作参照；模型的梗说明写在 `_ja_note`。

**字体**：界面字体（Noto Sans CJK SC 子集）没有假名。`game/l10n/ui_ja.otf` = Noto Sans JP Bold（OFL，同族同字重）子集，只取「日文文本用到、发行包 ui.ttf 子集与 ui_fallback 都没有」的字（`tools/l10n/make_ja_font.py`）；切到日文时才 load，挂在 ui.ttf / serif.ttf / ui_fallback 的 fallbacks 末尾。共享汉字仍用 SC 字形（任务口径允许），假名、日文新字体走 JP 字形。放在 `l10n/` 下，Toy 包随整个目录排除（`export_web --toy` 另查 pck 里不得有 `.ja.translation` / `ui_ja.otf`）。`release_slim` 快检加「日文缺字」一项。手机上这支字体调细 0.35，和 Medium 的界面字体一样粗（§16.9）。

**折行**：`UI.soft()` 把假名也当 CJK 逐字给断行机会；禁则：「ー」、小写假名、々ゝゞヽヾ、「・」不放行首（原有「。、」」等照旧）。`UI.fit` / `_fit_line` 的「补一档字号 / 下限 85%」对日文同样打开；升级卡说明超过两行切紧凑布局、卡名缩字下限同英文；一句话（`choice_panel._brief_ja`）取第一句去括号。

**整句分支**：入队加成（squad.gd）、精英化卡一句话、图鉴技能行 / 天赋行、标题「集结出发」→「作戦 / 開始」（日服出撃按钮）。

**AI 翻译标注**：设置语言行写「AI翻訳」；标题页桌面版页脚「日本語テキストは中国語原文からのAI翻訳です。」

**快检**：`l10n`（加日文：官方名、路径键、模板、Toy 锁、干员长文本含假名覆盖率、无残留占位）、新增 `ui_smoke_ja`；截图 `tests/l10n_shots` 加商人、事件、分享卡、新手引导四屏，`--lang=ja`。

**结果（11-15）**：ja 列 14 478 行全部有值（去重原文 5 659 条）：官方 2 072、暂定 215、人改 37（`review/ja.json`）、自译 12 154。Vertex 翻译 135 次调用约 $11。`ui_ja.otf` 780 字 302 KiB（只进 itch 包）。逐屏截图 `tests/l10n_shots --lang=ja` 桌面 54 张 + 手机 59 张无报错；截图里仍是中文的只剩 3 条拼接串（冲刺储存次数的成长卡对比行、深海猎人羁绊条件的截断版），不影响理解，后续按 `missing_*.txt` 补。快检本机通过：l10n、ui_smoke / _en / _ja、card_desc、card_desc_fit、touch_layout、toy_support、slim。

**顺带修的（中英同样受益）**：事件选项标签、Boss 血条名、认知塑造节点名、分享卡队长名后的「队长 Lv」、作战记录「用时」都改成按译文量宽（原来按中文量，译文长了就互相压住）；事件正文 / 节点卡正文先译再插零宽断行（原来插完再查表，查不到）；升级卡 / 商人货品的一句话先整段译再截（原来先按中文截半句，半句查不到）；指南续页标题「（续）」单独查表；手机 HUD「属性」牌用短版并按译文居中。语言选项名不再被翻（英文版原来显示 Chinese）。新版设置页语言行补上 AI 翻译标注（英文版原来只在旧版设置页有）。

---

## 14. 韩文版（11-15，基于 main aac9bf2db）

用户 11-15（经协调人）：再做韩语版，不过目、迭代好就合，标 AI 翻译；只上 itch，B 站 Toy 版仍锁中文。做法照抄 §13 日文版。

**框架改动（loc.gd）**
- `Loc.LANGS = ["zh", "en", "ja", "ko"]`，`Loc.ko()`；「跟随系统」遇韩文系统选韩文（`AUTO_KO_READY`）。回退 ko → en → zh（同日文：先读英文表与英文模板打底，韩文模板插在桶前）。
- 拆段规则韩文同英文（半角「: 」「, 」「 · 」，「」换引号），没有汉字的串也把全角标点换半角。
- 日韩字体合成一个 `_l10n_font(lang)`：切到该语言才 load `res://l10n/ui_<lang>.otf` 挂到 ui / serif / ui_heavy / ui_fallback / 名字粗体的 fallbacks 末尾。
- 语言选项名「한국어」、标注「AI 번역」、标题页脚「한국어 텍스트는 중국어 원문을 AI로 번역한 것입니다.」进 `Loc.NATIVE` 不翻。

**断行（按词，어절）**：Godot 文本服务（ICU）缺省允许在两个韩文音节之间断行，实测「공격력이 증가하|고」会拆词。`UI.soft()` 在韩文音节与紧挨着的非空白字符之间插词连接符 U+2060（零宽、不显示，`_wrap_para` 输出时去掉），整词放不下一行时 `BREAK_ADAPTIVE` 仍按字断；开机提示等直接 `draw_multiline_string` 的地方用 `Loc.words()` + `Loc.brk()`（韩文时去掉 BREAK_GRAPHEME_BOUND）；Boss 演练说明 Label 同样 `Loc.words`。`UI.fit` / `_fit_line` 的补字号 / 85% 下限走 `Loc.on()`，韩文自动生效。快检 l10n 里加「窄宽度折行后原文的词一个都不被拆开」。

**CSV**：列改为 `keys,en,ja,ko,_zh,_source,_note,_ja_note,_ko_note`。ko 列由 `tools/l10n/translate_ko.py` 写（`glossary` → `run` → `qa` → `csv`），缓存 `build/l10n_work/cache_ko.json`（不进 git）。`translate_vertex.py csv` / `translate_ja.py csv` 重写 CSV 时按键保留 ko 两列。`_ko_note` 记 `官方：<ko_KR 表路径>` / `暂定` / `自译` / `人改`（`tools/l10n/review/ko.json`）。
- 官方韩文来自 ArknightsGameData_YoStar ko_KR（character / skill / enemy_handbook / roguelike_topic / gamedata_const / uniequip，下载在 `build/l10n_ref/ko_*.json`，不进 git、不进包）。
- 自创词定稿（`PROVISIONAL_KO`）：队长 리더、终结技 필살기、连携 연계、引航灯标 길잡이 등표、精英一 / 二 정예화 1 / 2、中期 / 最终 Boss 중간 / 최종 보스；韩服官方：灯火 등불、灯火四档 밝음 / 흔들림 / 희미함 / 꺼짐、溟痕 명흔、藏品 소장품、源石锭 오리지늄각뿔、认知塑造 인지 형성、生机细胞 생체 세포、恐鱼 시테러、大群 위매니、审判庭 재판소。
- 放技能、放终结技：前面有主语或宾语写 사용（官方「스킬을 사용할 때마다」），单独成词写 발동（官方「스킬 발동」，自动释放 자동 발동，松手释放 떼서 발동）。방출 只写放出冲击波、脉冲、弹幕。「解锁」是 잠금 해제。
- 招募卡简介（用户亲写）：送模型时标 `intro`，要求保留原意和梗，给韩服招聘合同作参照；梗说明写在 `_ko_note`。

**整句分支**：入队加成（squad.gd）、精英化卡一句话「스킬 N 해제 · 名」、升级卡一句话（韩文取第一句同英文 `_brief_en`）、图鉴技能 / 天赋行、敌人附加攻击 / 攻击模式、指南行整句查表（同日文）、标题「集结出发」→「작전 / 개시」（韩服作战开始按钮）。

**AI 翻译标注**：设置语言行（新旧两版）写「AI 번역」；标题页桌面版页脚一行韩文说明。

**快检**：`l10n`（加韩文：官方名、路径键、模板、Toy 锁、干员长文本含韩文覆盖率、无残留占位、按词断行）、新增 `ui_smoke_ko`（check_map 顺带补上漏掉的 `ui_smoke_ja`）；`release_slim` 加「韩文缺字」；`export_web --toy` 另查 pck 里不得有 `.ko.translation` / `ui_ko.otf`。

**字体**：`game/l10n/ui_ko.otf` = Noto Sans KR Bold（OFL，与 ui.ttf 同族同字重）子集，只取「韩文文本用到、发行包 ui.ttf 子集与 ui_fallback 都没有」的字（`tools/l10n/make_ko_font.py`，源字体放 `build/fonts_src/NotoSansKR-Bold.otf`，不进 git）。919 字 126 KiB，只进 itch 包（Toy 包随 `l10n/` 整个排除）。手机上同样调细（§16.9）。

**结果（11-15）**：ko 列 14 478 行全部有值（去重原文 5 660 条）：官方 2 066、暂定 244、人改 38（`review/ko.json`）、自译 12 130。Vertex（gemini-3.1-pro-preview）翻译 137 次调用约 $11.35。逐屏截图 `tests/l10n_shots --lang=ko` 桌面 52 张 + 手机 57 张无报错，按词断行、无缺字（`make_ko_font.py --check` 0）；视频 `build/ko_screens_1115.mp4`（不进 git）。快检本机通过：check_map、slim、l10n、ui_smoke / _en / _ja / _ko、card_desc、card_desc_fit、touch_layout、toy_support、shop_touch_layout、economy、merchant_build_offer、bond_link、link_text、public_gallery。

**顺带修的（英 / 日同样受益）**：商人抬头「每购一件余货 +N%，藏品再 +M%」两段分别查表（原来后半段丢逗号查不到）；货架「源石锭 +N（按售价保底）」先译说明再替换；名字后带半角括号中文后缀（「名  (可升级)」）整段查表；图鉴羁绊条件名单先逐个译名再代入模板（原来「与%s同队」先匹配，「中至少 N 人」留中文）。

**已知剩余（中低）**：藏品说明里 `{9*$pm:1}` 这类表达式占位（「每分钟 +…（10:00 约 …）」）填数后查不到整句，英 / 日 / 韩都会按拆段回退、可能留个别中文短语；「遭」单字片段（截断显示）。手机 740 宽视口下设置页右列、图鉴右栏出屏与中文相同。

---

## 15. 危机合约三语（12-22，分支 claude/contract-l10n，基于 main 17f87e89a）

11 月三语做完以后才加的危机合约（docs/425）一直只有中文，外文玩家从入口到结算看到的全是中文。这次补齐英 / 日 / 韩，只影响 itch 版；B 站 Toy 版锁中文、不打包 `l10n/`。中文文字没改；中文画面只动了结算页一组选 5 条以上的情况（见「排版」），其余逐像素比过没变（见「结果」）。

**范围**：`contract_data.gd`（条目名 / 短名 / 效果 / 分组 / 主题 / 行动名，含下板条目）、`contract_screen.gd`（主页、条目板、结算、手机详情层）、标题页「危机合约」行与未开放提示、局内「限时击破」倒计时与结算击倒者（条目已下板，代码还在）、`enemies.json` 8 只进阶杂兵的名字 / 说明 / 图鉴，两只最终 Boss 的称号（血条上单独画，原来没有译文）。不翻：`@按钮` 和「警示菱 / 六角盾 / 刻印三角」（内部名）、`BOARD_SEED` 昵称（只在 Toy 版排行榜出现）、萨米主题的敌人（没上线）。

**框架改动**
- 新模块 `contract`（`game/l10n/contract.csv`，`Loc.MODULES` 加一项）。150 条不同原文 + 13 个路径键。
- `contract_ui.gd`：`CU.txt / txt_w` 收中文原文、画时查表；`CU.line / line_w` 画已经是译文的字（折好的行、拼好的句子、路径键查到的短名），不再查第二次。`max_w` 只在外文下生效：先缩字号，再截断加「…」。
- 带数字的句子都按整句模板查（「敌人生命 +%d%%」「另 %d 条（见左侧条目）」…），不拆段。只有「我的最高 · 总用时 10:48」「此前最高 31 · 11:40」这类由代码拼的行逐段译，分隔点日文用「・」。
- 同一个中文在别处另有意思的，用路径键：`contract.close`（译表里「关闭」是开关的 Off）、`contract.permanent`（「常驻」在别处是效果一直在）、`contract.menu`（标题菜单放不下 Contingency Contract，英文短写 Contingency，下面小字 CONTRACT）、`contract.boss`（组名「Boss」没有汉字，`Loc.s` 不会查）、`contract.count`（通用的「%d 条」日文是「個」，合约统一用「件」）、`contract.<条目>.short`（条目板的短名）。

**译名来源**

| 中文 | 英 | 日 | 韩 | 来源 |
|---|---|---|---|---|
| 危机合约 / 危机等级（合约等级） | Contingency Contract / Contingency Level | 危機契約 / 危機等級 | 위기 협약 / 위기 레벨 | 各服 `main_text`、`item_table` |
| 最高合约等级 / 已选合约 / 已处理合约 | Highest Contingency Level / Selected Contracts / Contracts Processed | 最大危機等級 / 選択中契約 / 選択した契約（**自译**） | 최고 위기 레벨 / 선택한 협약 / 처리 완료 협약 | 同上；日服「已处理合约」是「達成した契約」，行动失败的结算页也显示这句，会和「作戦失敗」打架，改成中性说法 |
| 开始行动 / 新纪录 / 清空 / 关闭 / 排行 / 已提交 | Start / New Record / Clear / Close / Leaderboard / Submitted | 行動開始 / 新記録 / クリア / 閉じる / ランキング / 提出済 | 작전개시 / 신기록 / 비우기 / 닫기 / 랭킹 / 제출 완료 | 同上 |
| 源石环境：活性 / 刺激 / 侵蚀 | Originium Zone: Activation / Stimulus / Erosion | 増幅：体力 / 増幅：火力 / 制限：体力減衰 | 오리지늄 환경: 활성 / 자극 / 침식 | 原作合约条目名，按效果对上（见下） |
| 源石环境：阻抑 / 惰性 | Originium Zone: Hindrance / Inertia | 環境：阻害 / 環境：倦怠感持続 | 오리지늄 환경: 억제 / 관성 | 同上 |
| 反机动 | Anti-Mobility | 増幅：機動力 | 증폭: 기동 | 同上 |
| 富营养的滑动者 / 喷吐者 / 狂奔者 / 飘航者 / 收割者 | Nourished Slider / Spitter / Runner / Drifter / Reaper | 富栄養化したスライダー / スピッター / ランナー / ドリフター / リーパー | 부영양의 활주자 / 분사자 / 폭주자 / 항해자 / 수확자 | 各服 `enemy_handbook_table` |
| 退行的奠基者 / 引痕者 / 巢涌者 | Regressed Founder / Brandguider / Swarmcaller | 退行したファウンダー / スプレッダー / ミキサー | 퇴행의 정초자 / 인도자 / 소용자 | 同上 |
| 生态泉源 / 腐化之心（Boss 称号） | Source of Ecology / Heart of Corruption | 生態の源 / 腐蝕された心 | 생태의 원천 / 부식의 마음 | 同上，取全名的后半 |

- 合约条目名不在客户端数据表里，来自 wiki 与攻略站：英 [arknights.wiki.gg Module:Contract/data](https://arknights.wiki.gg/wiki/Module:Contract/data)、日 [gamewith](https://gamewith.jp/arknights/article/show/228041) / [gameline](https://gameline.jp/arknights/crisiscontract12/) / [wikiru](https://arknights.wikiru.jp/)、韩 [나무위키 위기 협약](https://namu.wiki/w/%EC%9C%84%EA%B8%B0%20%ED%98%91%EC%95%BD/%EC%9E%91%EC%A0%84%20%EC%A7%80%EC%A0%90) 与攻略视频。wiki.gg 不让程序直接打开，看的是搜索结果里带出的页面内容，不是整页。
- 12-23 复核：韩文 6 个条目名在镜像 [namu.moe](https://namu.moe/w/%EC%9C%84%EA%B8%B0%20%ED%98%91%EC%95%BD/%EC%9E%91%EC%A0%84%20%EC%A7%80%EC%A0%90) 的页面原文里逐个对上，反机动是「증폭: 기동 Ⅰ｜1등급｜적 이동속도 +50%」（原来自译的「반기동」整页没有）；日文「環境：阻害」另见 [wiki3.jp 危機契約シーズン1](https://wiki3.jp/arknightsjp/page/499)（技能消耗 SP +25% / +50%），「環境：倦怠感持続」另见 [arknights-kouryaku 危機契約#2 黄鉄の峡谷](https://arknights-kouryaku.com/2021/02/08/%E3%82%A2%E3%83%BC%E3%82%AF%E3%83%8A%E3%82%A4%E3%83%84-%E5%8D%B1%E6%A9%9F%E5%A5%91%E7%B4%842-%E9%BB%84%E9%89%84%E3%81%AE%E5%B3%A1%E8%B0%B7-2021-02-08%E7%89%88/)，写法和原来那处一致。日韩的叫法和中文不全是直译（「活性」= 増幅：体力，「反机动」= 증폭: 기동），按效果对上。
- 其余条目名、全部效果句和界面句子都是自译，`_note / _ja_note / _ko_note` 标「自译」（英文的「原文键」副本行按全表老格式只写「人改」；没有抽取行的 5 条补条写「人改；自译」）。行动名按官方格式自拟：「潮汐」行动 = Operation Tidewater / 作戦コード「潮汐」 / 타이드워터 작전（英文跟徽记图上的字标 TIDEWATER 走）。

**工具**
- `extract.py` 加模块 `contract`，Boss 名「名字，称号」的后半单独收成 `enemy.<id>.title`；`translate_vertex.py csv --keys <正则>`、`translate_ja.py / translate_ko.py csv --only <模块> --fill` 只补新行，旧行一个不动（enemies.csv 只加 50 行、0 删）。
- `csv --keys` 怎么认「表里还没有」：脚本里的句子（键带 `.gd.`）键是出现序号，改一句或中间插一条就错位，所以按中文原文比，新句子往后取空号；数据文件的条目按键比。没有译文的不写进表，数据文件里原文改了、译文没跟上的旧行也不动，两种都在跑完后列出来，照提示补。什么都没改时文件逐字节不变。
- 审校表（`tools/l10n/review/*.json`）的值可以是 `{"ja": …, "note": …}`，写明出处；带路径键的条目优先于「不含汉字就照抄英文」的规则。
- `make_ja_font.py` 的取字规则改了：不再把 `ui_fallback.otf` 已有的字从 `ui_ja.otf` 里省掉。假名后来进了 `ui_fallback`，按旧规则重建会丢假名，而 `serif.ttf` 的日文回退只挂了 `ui_ja`（选主题页会缺字）。`ui_ja.otf` 809 字 310 KiB，`ui_ko.otf` 936 字 129 KiB。

**排版（除结算页一组选 5 条以上的收紧外，只在外文下生效）**
- 条目板：短名 13 号放不下改两行 12 号；「危机等级」排两行；说明框的状态字（等级暂定 / 待数据）挪到框底，说明从 14 号缩到最小 11 号；已选栏先缩字号再写「另 N 条」，分数牌不再粘在一起。
- 主页：队长 / 通关日期 / 总用时改成单列，长名（Skadi the Corrupting Heart）排两行。徽记 280 档贴图里画着中文「潮汐」行动，外文跳过那一块，只画图形、#1 和拉丁字标，不另出图。
- 结算：一组选 5 条以上时（只有敌人组会，满 8 条）电脑版行距 24 → 17、字号 14 → 外文 12 / 中文 13，分组块跟着加高，不压排行；手机详情层两排按条数分高度，行距小了字号跟着缩。中文版原来也压字，12-23 一起改；每组不超过 4 条时中文和原来一样。
- 结算手机雷达放不下「组名 数值」一行时，数值放到组名下面。
- 结算手机排行：列头用短标（Kills / 撃破 / 처치）；名字长又带两枚称号、右侧两列剩不到 140 宽时（16:9 手机、平板），占比条从 180 让到最短 120。
- 标题行：未开放条件放到第二行；手机上名字给等级数字让位。
- Boss 血条：名字宽按译文量，日文名不再压住称号。

**快检与截图**
- `l10n` 加合约段：三种外文下每个条目的名字 / 短名 / 各级效果、分组、主题、行动名、界面句子、8 只进阶杂兵的名字和图鉴、两只最终 Boss 的称号都查得到，数字一个不丢，没有残留占位符；条目名在 82 宽的格子里一行或两行放得下，说明在 176 × 258 的框里放得下。以后加条目忘了补译文，这一项会红。
- 界面句子从 `contract_screen.gd` 里现取（带汉字的字面量，占位填成 Q / 37），敌人从 `D.ENEMIES` 取，按游戏里的查法（中文原文）查；只有写在别的脚本里的 7 句和 5 个路径键列在测试里。日 / 韩文漏译会退成英文，所以还要查译文里有没有本语言的字（日：假名或汉字；韩：谚文）；日服本来就写拉丁字母的「博 → Dr.」单独放行。另外直接看 `contract.csv` 有没有空格子：某门语言整列为空时，Godot 导入会跳过它、把旧的 `.translation` 留在原处，只查译表会照样通过。
- `tests/l10n_shots` 加两段：`--part=contract`（标题行未开放 / 开放，主页未开放 / 空 / 有纪录，条目板空 / 满，22 张说明卡，结算四种，手机详情层，图鉴进阶杂兵）、`--part=ccrun`（局内限时倒计时，超时 / 进阶杂兵击倒的倒下原因）；只看结算用 `--part=ccres`（6–8 张，几秒跑完），里面有名字最长的队长带两枚称号、每组最多 4 条两种情况。

**结果（12-22）**
- 每种语言补 188 条（合约 163 + 敌人 25）。官方名：英 37、日 37、韩 38；自译：英 151、日 151、韩 150。Vertex（gemini-3.1-pro-preview）16 次调用约 $1，初稿由 Claude 逐条复核改定（`review/contract.json`、`ja.json`、`ko.json`），没有母语者看过。
- 截图逐屏看过：三种外文各桌面 36 张、手机 37 张、局内 4 张，没有中文残留，没有超框或互相压字。
- 中文画面：云端把改过的 5 个脚本换回 main 版（`17f87e89a`）截一遍，改动后的截两遍，桌面 36 张 + 手机 37 张全部逐像素相同。以后照做要先空跑一遍再比：机器冷启动的第一轮，标题页和图鉴页会偶发整张白帧，和改动无关。
- 快检：`l10n` 213 项、`contract`、`ui_smoke_en / ja / ko` 各 100 项、`release_slim` 全过。云端全量快检（最后一个代码提交 `9e7c6feca`）232 项 0 失败；「积木等价」在分支上本来会报「金样过期」，用 `ARK_EQ_FORCE=1` 强制和旧金样比，14 组全相同，玩法没变。合进 main 后照例重录金样。

**复审后补改（12-23）**
- 改了四块，分开提交：译文 3 处（反机动的韩文、已处理合约的日文、两个日文条目名的第二处来源）、补译工具 `csv --keys`、`l10n` 的漏洞、结算排版（外文手机排行让宽、中文一组 5 条以上收紧）。
- 故意弄坏译表再跑 `l10n`（云端，每份都重新导入）：清空日文列、清空韩文列（旧的 `.translation` 留着和先删掉各试一次），删「危机等级」，删 `contract.count`，清 `contract.active.short` 的韩文，删「富营养的滑动者」的原文行，删称号「生态泉源」，9 份全红；没动的那份 186 项 0 失败。
- 中文画面和 main 逐像素比（新版截两遍）：电脑 38 张里 35 张、宽屏手机 40 张里 39 张、16:9 手机结算 8 张里 7 张完全相同；不同的 5 张都是敌人组选满 8 条的结算页或详情层。手机结算的设计高度固定 560，和屏幕比例无关，每组 0–4 条的全部组合用新旧算式各算一遍，行距、字号、两排起点都相等。
- 快检：本机 `l10n` 186 项（句子改成成批查，项数比 12-22 少）、`contract`、`ui_smoke_en / ja / ko`、`slim` 全过；云端全量（提交 `7af090d4c`，之后只改文档）232 项 0 失败，`ARK_EQ_FORCE=1` 强制和旧金样比，14 组全相同，玩法没变。
- B 站 Toy 版用的是同一份结算代码，中文一组 5 条以上的收紧也会带过去。

**已知剩余**
- 以后加合约条目：`contract_data.gd` 写中文后，按本节「工具」补三语（`_note` 写来源），条目板放不下的加 `contract.<条目>.short`，再跑 `check.py --only l10n`。
- 中文手机详情层在宽高比不到 1.96 的屏幕上（16:9 手机、平板，都按 1100 宽排），「Boss 强化」的「化」和右边的 III 叠一点；main 上就这样，每组不超过 4 条时要求和 main 一致，没改。

---

## 16. 旧译表修错补漏（12-23，分支 claude/l10n-old-fixes，基于 claude/contract-l10n bd6ffc84f）

做合约三语时顺手核出来的旧表问题：查实的错译、一个没跟上的数字，和 11 月以后加的、外文下直接显示中文的句子。只动译文表、审校表和 5 处关闭按钮的取词；中文文字一个字没改，只影响 itch 版。旧行改 140（路径键 77），新增 394（路径键 27）；第一次独立复核后又改旧行 143（路径键 54）、新增 4 行，第二次再改旧行 66（路径键 32），见 §16.5。三次合起来对 `bd6ffc84f`：改旧行 287（路径键 145），新增 398（路径键 27）。12-25 又把剩下的译名和露中文的几处改完，见 §16.6；外文界面里压字、出框、截断的地方也修了一遍，见 §16.7。

### 16.1 改错

| 组 | 原来 | 现在 | 键 |
|---|---|---|---|
| 1 落地 | 日「配置」、韩「배치」（部署） | 着地 / 着弾、착지 / 착탄：人落地用前者，弹落地用后者 | 日 19 个：`enemy.floater.desc`、`op.angelina.skills.2.desc` / `.progression.4.routes.pull.desc`、`op.eyjafjalla.progression.5.desc` / `.5.attack.desc`、`op.gladiia.attack.desc`、`op.kaltsit.progression.2.desc` / `.2.attack.desc` / `.5.attack.desc` / `.response.desc`、`op.phantom.skills.2.desc` / `.progression.0.desc` / `.3.branch.twin.desc` / `.4.desc`、`op.siege.progression.4.routes.leap.desc`、`ult.ops.ulpianus.ult.desc`、`run.gd.run.skill_link.002`、`run.gd.run.ult_moves_c.014`、`ui.gd.sfx.000`。韩 17 个：`enemy.floater.desc`、`enemy.brood.gallery`、`enemy.spitter.gallery`、`ui.gd.gallery.013` / `.015`、凯尔希 4 个和傀影后 3 个同日文、`op.siege.progression.0.desc` / `.4.routes.leap.desc`、`ult.ops.ulpianus.ult.desc`、`ult_moves_c.014`、`ui.gd.sfx.000` |
| 2 关闭按钮 | Off / オフ / 끄기 | Close / 閉じる / 닫기（官方界面用词） | `feedback_view.gd` 两处、`onboard.gd`、`settlement_screen.gd`、`support_view.gd` 改取 `contract.close`；拼好的两句 `ui.gd.screens.settlement_screen.023`、`onboard.006`。原文键「关闭」留给设置里的开关 |
| 3 伊莎玛拉（韩） | 이샤마라 | 이샤믈라（韩服 `enemy_handbook_table`） | `op.skalter.gallery.intro`、`lore.tear.lore`、`enemy.tear.gallery`、`ui.gd.gallery.016`、`enemy.gd.ishar.007`、`ui.gd.core.god_suite.001`、`events.waves.endings.deep.omen` / `.deep.gallery.lore` |
| 4 羁绊 | Trust / 信頼度 / 신뢰도（那是「信赖」），另有几处 Bond | Bond / きずな / 유대（自译） | `ui.onboard.cards.link.title` / `.text`、`ui.gd.gallery.192` / `.193`、`stats_panel.031`、`title_op_pick.058`、`choice_panel.014`、`hud_squad.001`、`run.gd.run.link_bond.009` / `.012` / `.013`、`run_stats.042` |
| 5 收割者 | 鎌撃士 / 리퍼 | リーパー / 수확자（各服 `enemy_handbook_table`） | `enemy.reaper.desc` |
| 6 Boss 血条状态 | 英 351 宽、日文手机 335，被 300 截断 | 英 Learning · Invincible · Kill its offspring，日 学習フェーズ・無敵（仔を倒して成長阻止），最宽 280 | `ui.gd.screens.hud_bars.015`、`hud_bossbar.006` |
| 7 旧数字 | +10% | +7% | `meta.cards.passives.speed.desc` |
| 8 说明里点名的名字 | 藏品、事件、结局在说明里另译了一个名字，如英文 'Childish Doll'、'Fanatic's Delusion' | 用它自己的官方译名：'Children's Puppet'、'Delusions of Lunacy' | `relics.relic_effects.relics.95.desc`（三语）、`.190.desc` / `.198.desc`（英、日）、`events.waves.events.2.options.0.desc`（日、韩）、`events.waves.endings.deep.gallery.hint` / `.knight.gallery.hint`（英）、`meta.medals.medals.2.desc`（英） |

- 第 1 组另有 3 条日文，原文不写「落地」，错法一样：`ult.ops.kaltsit.link_v2.desc`（落到队长前方 → 着地）、`ult.ops.siege.link.desc`（落点 → 着地点）、`run.gd.run.run_stats.019`（站在溟痕里，原写「溟痕上に配置」→ 溟痕の上）。
- 第 1 组有三条不改：`run.gd.run.motion_shot.011` 本来就是部署，`op.dusk.progression.5.desc` 与 `.5.attack.desc` 日文的「配置されている」指在场。
- 「きずな」写假名：`ui_ja.otf` 里没有「絆」，这个字也不在常用汉字表里。以后重建字体时想换成汉字，改 `review/ja.json` 即可。
- 第 8 组不在原来的清单里：把引号里的名字和它自己的官方译名逐条比，全表只有这 7 个键对不上。
- 改的时候顺手修了同一行里的毛病：羁绊合击说明的英文语序（`link_bond.012` / `.013`）和英 / 日文叠在一起的两个句号（`skill_link.002` / `.005` / `.008` / `.012`）；Boss 弱点「双弱」原来译成 Double Weak（见「排版」）；日文「编队无…」三条（`affects.014` / `.018` / `.021`）词序反了，「編成なし○○」改成「編成に○○なし」；其中「编队无%s干员」是卡片左下的标签，只有 128 宽，不写オペレーター，写了会把末尾的「なし」截掉（悬停框里的整句照写）。

### 16.2 补漏

- 手机操作：摇杆方式问题框 6 句（`ui.onboard.ask_stick.title` / `.q` / `.opts.0.0` / `.opts.0.1` / `.opts.1.0` / `.opts.1.1`）、引导 3 句（`onboard.007`–`.009`）加固定摇杆的整句、开场提示（`hud_banners.034`）、演练（`tour.024`）、设置（`settings_panel.079` / `.080`）、触屏布局（`touch_editor.012`）。
- 局内：沉潮闪现（`enemy.gd.izumik.044`）、令的两句飘字（`seg_ling.001` / `.004`）、联动与连携 / 连携：/ 与%s连携（`choice_panel.091` / `.102` / `.103`）。
- 其他：熔铸 · 全队伤害（`run_stats_screen.063`）、正在获取头像……（`settlement_screen.049`）、Esc 取消（`keybind_view.012`）、名册已全开（`roster.000`、`settle_base.024`）、无可用凭证（`roster.002`）。
- 局内卡片：藏品全名「【流派】名字」按 11 个流派各一行（手机「详情」和电脑悬停框的标题、事件里换藏品，265 件都露中文）；左上角标签「保留编队」「接受入队 · %s」「火力」；手机卡片只写第一行的 3 句（换人、返回、不替换）；换人卡完整说明等 8 行照 `claude/opus56-review` 逐字放。
- 完整说明后面的「影响：…」行（标签放不下、收成「+N」时才有）：补了 3 条带换行的模板，前面的说明整句译出来；不补的话日文商店里这些藏品的说明整段是中文（扫到 27 件）。英 / 韩文原来把「影响：编队无召唤驻场干员」译成 No Persistent Summon in squad Operator，是「%s干员」这条太宽的模板先接住了，另补一条单行的。
- 作战统计的羁绊名用「、」连起来，连好的整串才查表：3–4 人编队逐个入队能连出的 15 种各写一行（从 `skill_link.gd` 的 `BONDS` 算出来的），同名的写成「×N」。电脑版这一格约 150 宽，字超了会压到右边的数字，所以「企鹅物流、深海猎人」这一对把后者写成 Abyssal / アビサル / 어비설，别处仍用全名。局内换过人、连出别的组合时仍是中文。
- 设置里「特效显示」一组 5 句（`settings_panel.074`–`.078`）早有译文，但只有路径键行，画面按中文原文查，一直显示中文；补上原文键行。
- 代码拼出来或切开的句子 333 条，见下。

### 16.3 拼出来的句子要按整句补

11 月抽取脚本是按代码里的字面量收句子的。「换下 」「 入队」「全队效果：」这种半句收了 226 行，可 `Loc.s` 收到的是拼好的整句，这些行从来用不上，画面上就是中文，或者中外文混着。这次查了三遍：7 275 条字面量、1 799 句拼好的样句，再把标题页的每一屏（图鉴全部条目、认知塑造每个节点、21 名干员的选人页、设置、寻访）在三种外文、电脑和手机两种窗口下各走一遍，记下每次取词。凡是会显示出来的都补了整句或模板：招募与成长、横幅、商店、事件选项的条件、指令选点、反馈码、羁绊与全队效果、收益标签、图鉴怪物演示、作战统计、认知塑造的节点卡和本线合计、选人页的属性行、结局页、手机上的干员档案。

- 以后写拼接的句子：把整句写进复核表，值用 `%s` / `%d` 占位，再加原文键行。只给半句加译文没有用。
- 名字里自己带「·」的（「大群之声·双束」、技能名加「·永久」、32 个成长节点标题）不能靠拆段：拆段先按「·」切，名字就碎了，要整句一行。
- 模板按原文里第一个汉字双字分桶，从左往右试。同一桶里英文是先读到的行赢，日 / 韩文是后读到的行赢。要压过更宽的模板，就用不带占位的整句，或让自己的双字出现得更早。
- 格式串自己不带中文、只把中文名字装进去的（「%s Lv.%d/%d」「%s（%s）」「结局%s」「%s   [%d]」），按中文字面量搜不到，模板也接不住：模板按第一个中文双字分桶，一个中文都没有就不进表。这种要按名字一条条写。代码里带 %s 又没有中文的格式串有 338 个，逐个用真名字拼出 2 428 句查过，露中文的五种都补了：74 件能升级的藏品的「名字 Lv.%d/%d」（藏品栏和属性页悬停框的标题）、「技能名（干员）」26 名（作战统计的最高一击）、电脑版婉拒按钮带键位的两句、结局二 / 三 / 四、真伤。
- 「名字（……）」这种末尾带括号的，拆段规则要名字翻译后变了才接着查括号。日文和中文同字的名字（裂潮、狼魂、余震）不变，括号里就一直是中文。这种后缀也要整句模板：`%s（所需技力 %d · %d%%）`、`%s（已永久生效）`、「%s（干员名）」。
- 有的地方是反过来，先把整句切开再查：认知塑造的节点卡把「名称 +数值。整句」切成标题和正文（`meta_tree_ui.gd` 的 `_card_body`），两半各要一行；手机卡片只写说明的第一行（`choice_panel.gd` 的 `brief`），这一行要单独一条；卡片标签「中文  ENGLISH」拆开后只查中文那半。
- 两行的说明要按两行写一条。日文取词会先把两行粘成一行试查，翻了一半也收下（英 / 韩文要整段没有汉字才收），结果第二行留着中文、换行也没了。升级卡（说明 + 「现值 → 选中后」）7 种、藏品卡（说明 + 和已有藏品的关系）6 件、图鉴成长页「选了「…」后」、「另一条分支」、「精英一 / 精英二」三种都中；补了带换行的整条，整段命中就走不到那一步。「精英一 / 精英二」在这条里用官方的 昇進 / 정예화。
- 只带一两个汉字、其余全是占位的短模板最容易抢：「%s干员」会接住任何以「干员」结尾的整句，中文词序照搬到英文里就乱了。单独显示、又以「干员」「攻击」这类常用词结尾的句子，要给它自己的整条。
- 过宽的模板「与%s%s」（`build_affinity.016`）在日 / 韩文里会先接住「与能天使连携」，连携两个字译不出来。换成「与%s取高」（`.016`）和「与%s叠加」（`.018`），写法和 `claude/opus56-review` 逐字相同，两条分支合到一起不冲突。

### 16.4 排版、工具和检查

**排版（只动译文）**

- Boss 弱点字的格子只有 40 宽（`world.gd`），「Weak: Arts」要 53。英文只写 Both / Arts / Phys，日 両方弱点 / 術弱点 / 物理弱点，韩 모두 약점 / 마법 약점 / 물리 약점。
- 图鉴怪物演示底下一行，左边是「名字 · 攻击演示」（`ui.gd.gallery.161`），右边是说明，外文带上名字会整段压在一起。正下方就是大字名字，外文两边都不再写名字。电脑版 550 种组合里英文 9 种还超（最多 37），日 / 韩文 0。
- 指令选点的提示一行 400 宽（手机 336），整句重写成短的（英文 506 → 353）。
- 设置行的说明画在一行里，超宽直接切掉：电脑 538 宽，触屏 298，暂停里的触屏 275。「特效显示」（`settings_panel.078`，三语）和「固定摇杆」（`.080`，英 / 日）写短。
- 反馈页的说明在手机局内只放得下两行，带本局摘要的那句三语都写短。
- 属性页底下的口径说明，选人页不限宽、会伸出面板（270 宽），英 / 日文写短；图鉴浊心斯卡蒂的「每秒伤害 · 单体 · 含领唱」一栏 120 宽，前面已印着 DPS，英 / 日文只写后两段。
- 选成长路线那一屏的副标题一行 1000 宽，英文写短，最长的干员名（Skadi the Corrupting Heart）也放得下（1171 → 880）。
- 属性面板「羁绊」一行 310 宽（10 号字）。英文写短：不写 Combo，深海猎人在这里写 Abyssal；套模板仍超宽的两条（潮下授课、灯下审决）另写整句。
- 认知塑造手机版的标题一行 474 宽、本线合计按节点数 201–246 宽，超了会先截中文再查，截过的查不到。缩短 `meta_tree.nodes.disp4`（三语）、`.disp2` / `.reg1`（英文），「本线合计」写成 Total / 合計 / 합계。

**工具**

- `csv --keys` 只看抽取到的条目，复核表里没有抽取来源的整句它不写（全量 `csv` 才写）。补这种整句：复核表 `review/<模块>.json` 写英文、`ja.json` / `ko.json` 写日韩文，在 CSV 末尾加一行 `整句,英文,,,,原文键,人改,,`，再跑 `translate_ja.py`、`translate_ko.py csv --only <模块> --fill`。
- 译表工具一次只跑一个：每个工具都要读其他模块的 CSV，同时跑会读到写了一半的文件。
- `Loc.missing` 只记原样退回的句子，日文译了一半的不会记。日文和中文共用汉字，漏译要用两种办法找：译文里 Shift-JIS 编不出的字；从原文原样带过来、日文列里又从没出现过的汉字串（「精英二」全是日文也有的字，第一种办法看不出来）。
- `tests/l10n_shots` 看图鉴怪物页要加 `--unlockall`，不加都是「???」。
- 找漏译最有效的是把面板真的开出来：用游戏自己的函数把每种选择面板都开一遍（全部成长卡、招募卡、265 件藏品、27 名干员每个节点和两条路线、换人、邀请、事件里再选一次），每张卡都悬停或点开「详情」，再读 `Loc._cache` 里的原文和译文。自己照着代码拼样句会漏标题和标签。商店（265 件藏品各出现一次）、作战统计、结算、对局记录也用真函数喂数据走了一遍。悬停框也能在无窗口下测：`push_input` 不改鼠标位置，要用 `Input.parse_input_event`，坐标先乘 `get_window().get_final_transform()`，下一帧生效。
- 改完译表要重新导入。`--import` 有一次没报错也没导，查到的还是旧译文；测之前比一下 `.godot/imported/<表>.csv-*.md5` 里的 `source_md5` 和表本身的 md5。
- 找放不下的句子：临时在 `ui.gd` 的 `text` / `fit` / `_fit_line` / `text_at` 里打印被截或伸出屏幕的字，跑一遍各页再还原。截图一张张看会漏。

**快检与截图**

- 快检：`slim`、`l10n`、`ui_smoke_en / ja / ko` 全过；日 / 韩文缺字 0。
- 字面量 7 275 条和改之前逐条比：变了的都是这次改的或补的，没有哪句从有译文退回中文。样句 1 799 句里还剩中文的都是游戏里不出现的：旧的按住拖选点（`touch_confirm` 0）、商店限购（`relic_buy_limit` 缺省不限）、设了上限的藏品数、只有测试调用的入队时间。
- 标题页逐屏扫 30 轮（三种语言 × 两种窗口 × 五组页面），脚本错误 0，剩 3 处：寻访页打字效果先截中文再查，头几帧闪「推进」「推进之」「人事调」（`hh_style.gd` 的 `dec`）。
- 真面板走查（三语 × 电脑 / 手机，脚本错误 0）：502 个选择面板；商店 132 轮（265 件藏品）、作战统计 20 局、结算、对局记录 78 条；属性面板、成长表、藏品栏。本分支单独跑剩下的中文都在「已知剩余」里（另有两个登记了、局内从不出现的伤害来源名）。
- 截图：`tests/l10n_shots`（加 `--unlockall`）和临时截图场景，三语看过关闭按钮、图鉴怪物页、学习期的 Boss 血条、选人页、手机操作、局内卡片、商店悬停框、作战统计；图看完即删。
- 和 `claude/opus56-review`、`claude/sami-bosses-009279`、`claude/art-review-11caae`、`claude/twin-cavalry`、`claude/bullet-true-size`、`claude/contract-l10n` 当时的最新提交、main 各试合一次，没有冲突，译表没有新的重复键。补改以后和 opus56 在 `run.csv` 里有冲突，见「独立复核后补改」。

**已知剩余**（12-23 记的。`claude/opus56-review` 已经合进 main，其余各条 12-25 改好，见 §16.6）

- `claude/opus56-review` 合进来之前，这几处外文下还是中文，那条分支在代码里已经改了：有两名以上连携对象的招募卡，「入队即生效：…」（日文悬停框里同时有「联动」「连携」两行时也是），卡片详情里的「影响：A、B」，节点卡说明后面接的成长句和路线卡的「选定后…」，换人卡详情（新增 / 失去受益、联动，名字里带「·」的技能），「编队无X → 成长三选一」，「全队↓」「X↓」。把两条分支合到一起试过：三种外文、电脑和手机，502 个选择面板都没有中文（补改后又试了一次，另开了合约「专精限制」Ⅱ，并带着藏品「海程」看招募悬停）。
- 电脑版作战统计总览，「最高单次伤害」下面的「技能（干员）」先按中文宽度截、再查表，截过的查不到，外文下是「余震（维什…」；三条以上的羁绊名也一样。`run_stats_screen.gd:1074` 改成先 `UI.Loc.s` 再量宽就好，译文都有。
- 「性能报告」页（`perf_view.gd`）和上次异常退出的提示条（`crash_note.gd`）把拼好的句子直接放进 Label，没过 `Loc.s`，外文下是中文；要改代码。
- 精英化阶段还有 11 个键译成精英怪：日文「エリート」应为 昇進，韩文「엘리트」应为 정예화（`ui.gd.endings.065` / `.068`、`gallery.174`、`stats_panel.059`、`run.gd.run.progression.011` / `.040` / `.041` / `.048`、`build_affinity.008`、`elite_moment.000`、`character.019`，后两个韩文没错）。
- 日文「沉默」有 5 条写成「押し黙る」（`op.ulpianus.skills.0.desc` / `.response.desc`、`ult.ops.lappland.ult.desc` / `.link_v2.desc`、`run.gd.run.skill_link.005`）。
- 英文「恐鱼」有 14 条写成 Sea Seaborn，官方是 Sea Terror（`lore.*.lore` 7 条，`events` 7 条）。
- 第二次复核时看到、不在清单里、没有改的小处：能天使的天赋英文官方是复数 Angel's Blessings，`ui.balance.vis_nodes.team.exusiai.txt` 写成单数；韩文「残影标记」别处是 표식，`op.wisadel.progression.2.attack.desc` 写 마크；日文升级卡「连锁」上一行写 跳ね返り、下一行写 跳躍回数；英文「净化」单独出现时是 Purify，带名字的飘字「净化 · …」和选人页、招募卡的「净化：…」是 Cleanse。
- 用「、」连起来的名字在外文下是中文（`squad.gd` 归队提示、`elite_show.gd` 的横幅；`run_stats.gd` 的羁绊名只补了不换人时的 15 种组合），`claude/opus56-review` 的 `Loc.list` 合进来后可以直接用。

### 16.5 两次独立复核后补改（12-23）

**第一次**

另一个会话独立审了 `f5408ffcb`，列出 36 处：英 9、日 8、韩 16、查表规则 3。逐条对过代码和上下文，36 处都成立，都改了，路径键行和原文键行一起改；没有哪句是旧表译对、这次译坏的。

| 组 | 原来 | 现在 | 键 |
|---|---|---|---|
| 影响：后面列的是干员 | Effect / 影響 / 영향 | Affects / 対象 / 대상 | `choice_panel.067` / `.087`，带换行的 3 条模板，「影响：编队无%s干员」 |
| 预警中：蓄力、马上出招 | Alerting / 警戒中 / 경계 중（戒备） | Windup / 攻撃予兆中 / 공격 예고 중 | `run.gd.run.enemy_demo.002`、图鉴演示的整句 |
| 技能强度 | 上下两行两个词：Intensity · 強度 · 강도 和 power · 威力 · 위력 | Skill power / スキル威力 / 스킬 위력 | `doctor.035`、`character.014`、`stat_defs.042`、成长卡的整句 |
| 体型 | Weight / 重量 / 무게 | Size / サイズ / 크기 | `ui.gd.gallery.051`、`relics.relic_effects.relics.129.desc` / `.129.desc_squad.ops.wisadel` / `.130.desc` |
| 流派名（英） | Multi-Projectile、Melee Extended Range、Stationary Summon、Summon Presence、Crowd-Control Detonation、Weakness Harvesting | 照 `review/canon.json`：Multi-Shot Firepower、Melee Range Expansion、Persistent Summon、Control Detonation、Weakness Harvest | `meta.cards.passives.chain` / `.splash` / `.lane_multi` / `.lane_melee` / `.lane_summon` / `.lane_weak` 的 desc、`events_v2.events.4.options.0.desc` / `.6.options.1.desc`、藏品 84 / 129 / 130 |
| 联动和连携（日、韩） | 两个词都写 連携 / 연계 | 联动 = 連動 / 시너지，连携 = 連携 / 연계 | `choice_panel.013` / `.088` / `.090` / `.102`、`build_affinity.004` / `.005` / `.014` / `.015` |
| 成长路线的「分支」（日） | 職分（日服对职业分支的叫法） | ルート / ルート分岐 / 別ルート | `ui.gd.gallery.204`、`progression.024`、`run_stats.003`。「先锋分支」这类职业分支仍写 職分 |
| 合击 | 日 合撃、合体攻撃，韩 합격기 | 日 合体技，韩 합동 공격 | `link_bond.008` 和 6 条整句、`ui.onboard.cards.link.text` |
| 赠送的推进 | 逐字照搬：Gifted progression / 贈与された推進 / 증정된 진행도 | Free advance / 無料の成長 / 무료 성장 | `progression.028`、选路线那一屏的副标题 |
| 路口 | paths、node / 分岐、ノード / 갈림길 | intersection / 交差点 / 교차로（面板标题的词） | `ui.gd.endings.038`、`events_v2.events.7.options.1.desc` |
| 结局线、回光（英） | ending lines、Terminal Lucidity（医学词「回光返照」） | Ending route（指南的词）、Returning Light | `events.waves.endings.standard.gallery.hint`、`op.lumen.progression.4.routes.watch.name` |
| 触碰净化泪滴 | 读成「碰那颗净化的泪滴」；韩 터치（点屏幕） | Touch to Purify / 涙滴に触れて浄化 / 눈물방울에 닿아 정화 | `ui.gd.render.world.014`、`enemy_demo.008`（韩） |
| 般若砸地 | 日文名词后面直接接动词；韩文把手里的盾写成 실드（护盾） | 日文改通顺，韩 방패 | `ult.ops.hoshiguma.ult.desc` |
| 韩文用词 | 瓦伊凡 와이반；精英干员 엘리트（本作里是精英怪）；真伤 데미지；多谢款待 잘 먹겠습니다（开吃前说的）；落刃 낙인（烙印）；三度 3도（角度）；尸骸 시해 | 와이번；정예；대미지；잘 먹었습니다；떨어지는 칼날；세 번째；사체 | `lore.saria.profile.种族`、`lore.logos.*` / `lore.hoshiguma.lore`、`op.kaltsit.blocks.summons.mon3tr.patch.0.src`、`ult.ops.mizuki.link*.name`、`op.hoshiguma.progression.3` / `.4`、`op.irene.progression.4.routes.tide.name`、`events.waves.endings.deep.gallery.lore` |
| 令的三条龙（韩） | 原文键行 청평 / 소요 / 현경 | 칭핑 / 샤오야오 / 시엔징，和路径键行一致（`character_table.token_10020_ling_soul1`–`3`） | `ops.csv` 的 10 条原文键行 |

- 清单只点了一种语言、另外两种错法一样的，一起改了：「影响」的日 / 韩文，「体型」「触碰净化泪滴」「路口」的另外两种，「赠送的推进」的英文短句，流派名里的 `lane_weak` 和 `events.6`。
- 和清单写法不同的两处，都是因为放不下：
  - 「预警中」英文清单写 Winding Up，改用 Windup。手机图鉴里 Boss 二阶段那一行，Winding Up 比格子宽约 20，会压到左边的 Attack Preview。
  - 藏品 84 的英文不只换流派名，整句写短：An enemy defeated by … explodes: enemies within a 90 radius take damage equal to 30% of its Max HP。只换流派名的话，手机卡片从 7 行变 8 行，最后一行被截。伤害按被击败的那个敌人的最大生命算（`relic_fx.gd` 的 `summon_burst`），原来的 their 会读成周围敌人自己的；日、韩文的同一个歧义在第二次复核后改了。
- 新增 4 条整句行：`本线合计  开局源石锭 +%d`（被「%s源石锭 +%d」先接住，译成 Total  StartOriginium Ingot）、`条件：%s（已满足）` 和 `需博士 Lv.%d`（合约「专精限制」Ⅱ）、`海程（召唤驻场）`（日文同字，括号里不查）。
- 键以换行开头的行（「⏎条件：…」），整段拆成一行一行以后就查不到了，要另给一条不带换行的。
- 日文精二卡的条件行、日文「入队即生效：海程（…）」要等 `claude/opus56-review` 合进来才走得到新加的行；英 / 韩文和属性页的「下一步」现在就生效。合到一起在真实游戏里看过（精二推迟 4 级，20 名干员 × 3 语）：条件行、下一步、招募悬停都没有中文。
- 查表比对：代码和数据里的中文串、译表全部原文键、照代码拼的句子共 9 151 条，新旧译表各查一遍，变了 304 句，都是这次改的；没有哪句从有译文退回中文。
- 截断扫描：标题页 30 轮，加 502 个选择面板、商店、结算、作战统计，三种外文 × 电脑和手机。被截的记录里含这次译文的有 223 条（同一句在不同窗口、字号下各算一条），换回旧译文按同样的字号和宽度再量，只有藏品 84 那句是新冒出来的，已写短；其余是本来就放不下的长说明。
- 快检：`slim`、`l10n`、`ui_smoke_en / ja / ko` 全过；日 / 韩文缺字 0。
- 合并：`claude/opus56-review` 和含着它的分支改了 `run.csv` 里紧挨着的行（`build_affinity.016` 等），和这次的 `.004` / `.005` / `.014` / `.015` 及其原文键行相邻，git 报三处冲突。对方没有改这几行的内容，三处都取本分支的：先合 opus56 再合本分支时用 `git merge -X theirs claude/l10n-old-fixes`（反过来用 `-X ours`）。这样合出来的 9 张表逐行核过，两边的改动都在，没有重复键。

**第二次**

三种语言各由一个会话审了 `e13feaa32` 动过的 144 行，再由另外的会话逐条试着推翻，留下 14 处：英 8、日 2、韩 4。逐条对过代码、国际服档案和同一屏上的别的字，14 处都成立，全部照清单的写法改，路径键行、原文键行和整句行一起改。

| 组 | 原来 | 现在 | 键 |
|---|---|---|---|
| 藏品 84：谁的最大生命（日、韩） | その最大HP、최대 HP의 30%，读成挨打的敌人自己的 | その敵が誘爆し、…自身の最大HP；그 적의 최대 HP 30%만큼。按被击败那名敌人算（`relic_fx.gd` 的 `summon_burst`） | `relics.relic_effects.relics.84.desc` |
| 藏品 130：谁回技力（日） | 対象のオペレーター，和同一张卡下面的标签「対象」撞 | そのオペレーター，打出这次追击的那名 | `relics.relic_effects.relics.130.desc`、`run.csv` 里带换行的整句 |
| 藏品 129 的卡面短句（韩） | 보조、촉수 말뚝 배치 가능 수 | 부개체、촉수 기둥 배치 상한，和完整说明同一套词 | `relics.relic_effects.relics.129.desc_squad.ops.wisadel` / `.mizuki` |
| 引导卡「连携」（韩） | 두 명은 … 합동 공격으로 변경：成了「两个人被换成合击」 | 연계 대신 전용 합동 공격을 펼칩니다 | `ui.onboard.cards.link.text` |
| 弹射次数（韩） | 上一行 튕기며，下一行 도약 횟수 | 튕김 횟수 | `run.gd.characters.doctor.034`、成长卡「连锁」的整句 |
| 泪滴演示（英） | Touch to Cleanse，泪滴头顶写的是 Touch to Purify | Touch to Purify | `run.gd.run.enemy_demo.008`、图鉴演示的整句 |
| 漏掉的撇号（英） | Operators ATK、Operators attack range | Operators' | `meta.cards.passives.lane_melee.desc` / `.lane_multi.desc`、`meta.cards.fillers.2.desc`、`ui.balance.vis_nodes.team.exusiai.txt` |
| 紧急作战（英） | Emergency Operation；教士 bishops（主教） | Emergency Ops（§3.5，卡面标题就是它）；clerics | `events.events_v2.events.7.options.1.desc`、`ui.gd.endings.017` / `.021` / `.058` |
| 治疗转伤（英） | Healing-to-Damage | Heal-to-Damage（`review/canon.json`） | `events.events_v2.events.4.options.1.desc` |
| 星熊档案（英） | 特别任务组一段里两个译名；特别督察组写 Special Inspector Group，查不到出处 | Special Service（招聘合同原文）；Special Inspection Unit（国际服陈的档案） | `lore.hoshiguma.lore` |
| 逻各斯的档案和简介（英） | 'Mistress'、'Lady'；Banshee Valley；Originium Arts Adaptability test | 'Hostess'；the Convallis of the Banshees；Originium Arts assimilation | `lore.logos.lore`、`op.logos.gallery.intro` |
| 魂灵之影和残影（英） | 两样东西都叫 Revenant Shadow | 肩上跟着开炮的魂灵之影 = Revenant's Shadow，击杀处会爆的残影 = afterimage，都用国际服技能文本的词；残影标记没有官方写法，跟着写 afterimage mark | `op.wisadel` 的 `talent.desc`、`progression.2`–`.5` 的说明、`gallery.desc`、伤害来源名，`relics.relic_effects.relics.129.desc` / `.129.desc_squad.ops.wisadel` |

- 逻各斯和陈的词在国际服 `handbook_info_table` 里在线核过：young 'Hostess' of the Convallis of the Banshees（wiki.gg 转录成 mistress），Special Inspection Unit。星熊自己的档案把两个组都写成 Special Ops，照抄分不开，所以没用。11-05 暂定的 'Lady' 作废。
- 复核判不改的两处：招募卡的「联动 %d」英文仍写 Synergy %d，词义没错，和协同类卡的位置、样子都不同，换成 Affinity 会读成好感等级；手机标题的「【多弹火力】」仍写 [Barrage]，跟卡片左上角的英文标签（`UI.CAT_EN`）走。
- 查表比对：同样的 9 151 句，新旧译表各查一遍，变了 38 句，都是这次改的；没有哪句退回中文。
- 截断扫描：范围同上一次，另加维什戴尔、水月在队时的藏品 84 / 129 / 130（3、4、5 张一排），脚本错误 0。被截的记录里含这次译文的有 76 条，换回旧译文按同样的字号和宽度再量，没有一条是旧的放得下、新的放不下。引导卡不限行数，单独量过：现行版式新旧都是 4 行。
- 快检：`slim`、`l10n`、`ui_smoke_en / ja / ko` 全过；日 / 韩文缺字 0。

### 16.6 剩下的错译和漏译改完（12-25，从 main f9ce37164 起）

前几轮记在「已知剩余」里的译名问题，和外文下还露中文的几处代码，这次改完，用户 12-25 同意接着改。中文一个字没改，中文界面取到的字也不变。对 `f9ce37164`：改旧行 433（路径键 227），新增 60 行（整句 54，短版 6）。

译表：

| 组 | 原来 | 现在 | 键 |
|---|---|---|---|
| 恐鱼（英） | Sea Seaborn，官方没有这个说法 | Sea Terror（美服 `enemy_handbook_table`、`roguelike_topic_table`）。箱形恐鱼仍写官方名 Chest Seaborn | `lore.mimic` / `.runner` / `.floater` / `.reaper` / `.founder` / `.tracer` / `.nest` 的 lore，`events.waves.events.7` / `.9` / `.11.text`，`events.events_v2.events.4` / `.7` / `.11` / `.15.text` |
| 精英化阶段（日、韩） | エリート、엘리트，本作里是精英敌人 | 昇進0 / 1 / 2、정예화 0 / 1 / 2（日、韩服的叫法） | `ui.gd.endings.065` / `.067` / `.068`、`ui.gd.gallery.174`、`stats_panel.059`、`ui.gd.render.vfx.017`、`run.gd.run.build_affinity.008`、`run.gd.run.progression.011` / `.040` / `.041` / `.048`；日文另有 `elite_moment.000`、`character.019` |
| 填进句子的「一二三四」（日） | 一、二、三、四 | 1、2、3、4，配合「昇進%s」；`%s技能「%s」`、`解锁%s技能 · %s` 改成「スキル1「…」」「スキル1解放・…」，路口编号跟着变成「交差点1」 | `ui.gd.endings.001` / `.002`、`gallery.175` / `.176`、`choice_panel.050`–`.054`、`stats_panel.060` / `.061`、`run.gd.run.demo.004`–`.007`、`elite_moment.001` / `.002`、`progression.049` / `.050`、`character.020` / `.021` |
| 沉默（日） | 押し黙る（不说话） | 沈黙。剧情里真是不说话的不动 | `op.ulpianus.skills.0.desc` / `.response.desc`、`ult.ops.lappland.ult.desc` / `.link_v2.desc`、`run.gd.run.skill_link.005` |
| 寻访凭证（日） | 人材発掘券、資格証 | スカウト券 | `headhunt.014` / `.029` / `.034`、`settlement_screen.000` / `.039`、`settle_report.022` |
| 酒意（英、日） | 说明写 wine、酒意，飘字写 Tipsiness、酔い | 都照飘字 | `op.ling.progression.3.branch_desc` / `.3.branch.fubai.desc` / `.4.desc` |
| 藏品（英） | Relic 和 Collectible 混用 | 都写 Collectible（§3.5，美服 `rogue_2`），85 句，其中 3 句只改大小写。阿戈尔人拿来换钱的「秘宝」仍写 relic，那是文物；`original` 照抄原作，不动 | 中文含「藏品」的行，在 `ui`、`run`、`relics`、`events`、`enemies`、`contract` 六张表里 |
| 伊祖米克的称号（英） | Fountain of Ecology | Source of Ecology（官方 Izumik, Source of Ecology） | `lore.izumik.lore` |
| 恢复默认（日、韩） | デフォルトに回復、기본으로 회복，用了回血的词 | デフォルトに戻す、기본값 복원 | `ui.gd.screens.touch_editor.004` |
| 触发条件的短版（英） | Leader HP < 40%，漏了神经损伤 | HP < 40% / Nerve 80% | `short:队长生命低于 40%，或神经损伤达到 80%` |
| 数字写反（英） | 查表按先后填数，译文把两个数倒了：60 秒内击败 150 显示成 Defeat 60 within 150s，90 秒 +30% 显示成 +90% for the next 30s | 照中文的先后写：Within 60s: Defeat 150；60s to defeat 150 enemies；Next 90s: Enemies +30% HP/DMG。两条横幅省去前缀 Commission:，委托的名字里已有这个词 | `ui.gd.endings.045` / `.057` / `.089` |
| 难度页的解锁条件（三语） | 要解锁的难度粘在句尾：Unlocks after clearing 'High Pressure'Deep Tide | Clear 'High Pressure' to unlock Deep Tide、「高圧」クリア後に深潮を解放、'고압' 클리어 후 깊은 해일 잠금 해제 | `ui.gd.screens.difficulty_screen.016` |
| 三件委托的名字（三语） | 自译，和选项对不上：The Most Troublesome / A Slightly Challenging / A Seemingly Easy Commission | 照选项的官方叫法（`choice_ro2_task_1` / `_2` / `_3`）：Trickiest / Mid-Tier / Simplest Commission，最も厄介な / 比較的手応えのある / 簡単そうな依頼，까다로운 / 도전적인 / 무난한 의뢰。横幅和提示里重复的「委托」省去：日文两条横幅去掉 依頼： 和 この後；「委托完成 / 未完成」英文写 Done: / Incomplete:，日文写 達成： / 未達成： | `events.events_v2.events.0.options.0`–`.2` 的 `ops.0.*.name`，`ui.gd.endings.057` / `.089`（日）、`.090` / `.091`（英、日） |
| 放技能、放终结技（三语） | 日 解放，本表里是「解锁」；韩 방출，是把东西放出去；英 Released，操作说明里 release 是「松手」 | 日 発動，韩 발동 / 사용，英 cast（§3.5、§13、§14）。官方写法见 `relics.relics.items.109` / `.110` / `.175.original` | `ult.ult_note` / `.ult_note_touch` / `.ult_note_aim` / `.ult_note_aim_touch`，`ult.ops.specter_unchained.ult.desc`，`op.logos.response.desc`，`op.lumen.progression.3.branch_desc`，`op.texas.skills.0` / `.2.desc`，`ui.onboard.cards.ult.*`，`ui.guide.pages.4.more.0`，`ui.guide.touch_controls.more.0`，`ui.gd.gallery.198` / `.199`，`settings_panel.027`，`title.045` / `.046`，`choice_panel.057`–`.059`，`elite_show.000`–`.002`，`hud_squad.014`–`.016`，`onboard_demos.016`，`title_op_pick.041`–`.043`，`run.gd.run.ult_aim.004`–`.014`；韩文另有 `op.kaltsit.progression.3.branch_desc`、`relics.relics.items.175.adapt`、`ob_check.015`、`ob_elite.015` |
| 放出冲击波、脉冲、弹幕、爆炸（日） | 解放 | 放つ，爆炸写 起こす。韩文 방출 就是这个意思，不动 | `op.siege.progression.3.branch_desc`、`op.specter_unchained.progression.5.desc` / `.5.attack.desc`、`lore.lappland.lore`、`enemy.offspring.desc`、`relics.relics.items.152.adapt`、`relics.relic_effects.relics.100.desc` |
| 四个小处 | 能天使天赋写成单数；韩「残影标记」写 마크；日「连锁」上一行 跳ね返り、下一行 跳躍；英「净化」有 Purify 和 Cleanse | Angel's Blessings；잔영 표식；都写 跳躍；技能里的「净化」都写 Cleanse，泪滴仍是 Purify | `ui.balance.vis_nodes.team.exusiai.txt`、`op.wisadel.progression.2.attack.desc`、成长卡「连锁」、`ops.csv` 的净化 |

代码（都只在外文下起作用）：

- 先截后译改成先译后截：作战统计总览里「最高单次伤害」「羁绊成立」下面的小字（`run_stats_screen.gd`），认知塑造卡片的合计和手机底栏的说明（`meta_tree_ui.gd`），寻访页逐字出现的标题（`hh_style.gd` 的 `dec`）。
- 用「、」连起来的名字改用 `Loc.list`，各自译了再拼：归队提示（`squad.gd`）、藏品横幅（`elite_show.gd`）、羁绊成立（`run_stats.gd`）、Boss 演练记录（`run_log_screen.gd`）。羁绊名整串在表里有短写的（「深海猎人 ×3」）先用短写。
- 「性能报告」页（`perf_view.gd`）和上次异常退出的提示条（`crash_note.gd`）放进 Label 之前先过 `Loc.s`，另补 54 条整句。点「复制报告」复制出去的仍是中文，那是给开发看的。
- Collectible 比 Relic 长，这几处按译文量宽再摆：属性面板右上角和藏品标题、触屏右上角、对局记录列头、图鉴手机页签和藏品名旁的小标、作战统计手机页签、编队列表的「藏品与支援」。放不下时用 `short:` 行的 Collect.。
- 事件选项的名字和后面的小标排不进一行时，外文先缩名字（22 号，最小 16），还排不下再把小标换成短名（`choice_panel.gd` 的 `_ev_row`）。

翻译工具：Sea Seaborn 是 `translate_vertex.py` 自己改出来的。那条成批修正把模型稿里的 Terror 一律换成 Seaborn，官方的 Sea Terror 就成了 Sea Seaborn，已去掉。提示词术语表补上恐鱼、藏品、酒意（英）和寻访凭证、酒意（日），三种语言的提示词都加上放技能的写法，以后补译照这套写。

检查：

- 中文没动：九张表原有各行的中文、键、先后次序都和 `f9ce37164` 相同。中文界面用改动前后的代码各截 75 张（电脑和手机），除了动画和飘动的粒子，逐像素相同。
- 查表比对：9 196 句，新旧译表各查一遍，变了 223 句，都是这次改的；没有哪句从有译文退回中文，查完还带中文的少了 130 句。
- 截断扫描：标题页各页、511 个选择面板、结算、作战统计，三种外文 × 电脑和手机，脚本错误 0。被截的句子换回旧译文按同样的字号和宽度再量，只有一句是这次变坏的（英文「以上为队长、精零、无藏品时的数值；队长受到的伤害 -10%」），已写短成 Leader, Elite 0, no Collectibles; Damage Taken -10%，三处宽度单独量过都放得下。
- 事件选项 97 条，用界面自己的排版函数量：日、韩文全放得下（改之前日文电脑 5 条、手机 3 条，韩文电脑 2 条伸出），英文 8 条放不下（§16.7 写短了）。
- 快检：本机 `check.py --changed`（判成分支全量精简）227 项，云端全量 253 项，失败都是 0；日 / 韩文缺字 0。
- 数字写反的 3 句随后补的，在真实的局里打开「郁金香的委托」逐个点过，三种语言的数字都对。小标放得下；横幅在电脑上完整，手机上句尾的 DMG 压在瞄准键下，后来委托的名字改短，就避开了。带两个以上占位的 715 行按单位（秒、%）和占位种类再核一遍，两个同类占位中间隔着「的 / 后 / 从」这类字的 53 句三种语言逐句读过，玩家看得到的没有别的写反。补完重跑 `l10n`、`slim`、`ui_smoke_en / ja / ko`，全过。
- 难度页、委托的名字、放技能这三组是最后补的，不动脚本，译表改 128 行（路径键 64）：
  - 7 778 句新旧各查一遍，变了 112 句，都是这次改的。
  - 按字体量宽，只有 3 条变宽（日文 `ult.ult_note`，难度页那句的日、韩文），位置都够。再跑一遍截断扫描，含改过译文而被截的 29 处里，26 处和原来一样长，3 处更短。
  - 难度页、设置页和「郁金香的委托」真开了一遍：手机上 9 条委托横幅都离开了瞄准键（最宽 706），「自动终结技」的英文说明在电脑上放得下了。
  - 完成 / 未完成的提示，横幅都放得下。左侧小字条（Boss 战里，或 60 秒内重复时走这里）日、韩文都放得下；英文电脑上 Incomplete: Trickiest Commission 少三个字母，手机上 6 句里 5 句的句尾被截。
  - 重跑 `l10n`、`slim`、`ui_smoke_en / ja / ko`，全过，日 / 韩文缺字 0。
- 合并：和当时还没合的 8 条 claude 分支各试合一次，没有冲突。译表和界面脚本都改了，合并后重新导入译表、照例重录金样。

还剩的（事件选项、手机横幅、对局记录这些排版问题 12-25 都改了，见 §16.7）：

- 只有开发看得到的英文还有 4 句倒着，没改：无敌测试包汇总里的 `ui.gd.core.god_suite.023`，干员数据的报错 `run.gd.characters.blocks.ob_check.020` / `.021` 和 `run.gd.characters.operator_contract.004`。
- `きずな` 改汉字要重建字体，和其余小问题一起记在交接笔记里。

### 16.7 外文排版：压字、出框、截断（12-25，从 08cc1eb5c 起）

用户 12-25 同意接着修。英、日、韩三种外文在电脑（1280×720）和手机（1688×780 的窗口）上把各页过了一遍，修掉压字、伸出边框、句尾被截、单词从中间折行。界面大小 100% 和 110% 各过一遍：网页版默认就是 110%（`settings.gd` `ui_size_pct`），电脑只剩 1164×655，手机 1071×495，有些字只在这时放不下。中文走原来的排法，画面不变。每一处修前、修后的字宽和格子宽在交接目录的 `l10n_layout_widths_1225.md`：笔记原来列的 56 行，过各页时查出来的 591 行。

**怎么改**

- 先译再量。字宽、底板、按钮都按译文算。
- 放不下时按这个次序：用旁边的空地；缩字，最小到 `text_fit` 原来的下限（菜单里 10 号，原字号小于 12 的缩到 85%；局内手机 14 号，原字号小于 16 的缩到 85%；原来另写了下限的照原来）；折行；最后才在译表里写短。
- 标题、名字、数字写全，不加「…」。英文只在词间断行。
- 卡片只写放得下的整句：正体写不全第一句就换收窄的字体，还不行才停在逗号，不停在引号里和并列的词中间，也不只写条件。句尾的「 …」表示还有后文，手机点「详情」、电脑悬停能看全文。第一句怎么都放不下的 31 张卡，译表里另写一句短的。
- 外文的排法都用 `UI.Loc.on()` 分开，中文不经过新代码。

**公用的排版函数**（`ui.gd`，只给外文用）

| 函数 | 用途 |
|---|---|
| `fit_rows` / `rows_px` / `rows_any` | 一句话排成一行或几行：先原字号，再缩到 85%，再折行，行宽收匀。`rows_any` 排不下时换收窄的字体。两行的名字先从「 - 」「 · 」后面断。返回字号、各行、最宽一行，用 `draw_rows` 画 |
| `word_fit` / `text_w` / `at_w` | 一行写进给定的宽：缩字，再换收窄的字体。`text_w` 按左、中、右对齐画，`at_w` 按角点画（字号不经手机放大） |
| `pair_fit` | 左右两段字共用一行，一起缩，不相压 |
| `tab_cols` | 一排页签按译文分宽，总宽不变，用同一个字号 |
| `slim` | 收窄的字体，按字号给，字形和字距一起收 |
| `fit_para` | 一段长说明放进给定的宽和高：字号、行距（收 1–2）、收窄的字体依次试，还写不全就停在整句 |
| `face_text` / `cut_words` | 从头取放得下的整句或分句；一句都放不下时在词间断 |
| `pill_line` / `pill_rows` / `chip_w` / `chip_rows_h` / `strip_en` | 药丸、标签片、斜体小签按译文排，一个放不下就折成两行 |

- `UI.cond` 只压扁字形，字距不变，量出来的宽度也不变，外文不能靠它省地方。`slim` 连字距一起收：英文窄 12–20%，日文 13–16%，韩文 7–14%。
- 日文折行：「ー」、小写假名、右括号不放行首，左括号不放行尾（`UI.soft`）。24 个字以内的名字、标题（末尾的括号不算）给每个位置打分（`_ja_brk`）：标点和「・」后面最先断，其次是平假名后面、汉字和片假名之间，词里面排在最后。长片假名词列在 `_JA_WORDS`，写明前面和中间哪里能断。字号缩到 65%（不低于下限）还找不到不拆词的折法，才拆词。新译的长片假名名字折得不对，就加进这张表。
- 韩文、英文折完行再和原句核对一遍（`_split_word`），词断在中间就换小一号。中文有一条「末行不留一两个字」的规则，韩文照它排会拆词，外文拆了词就不用它。手机字体里没有连接符 U+2060，它在画面上占一点宽，量的和排的会差一两个像素，光靠量宽会漏。
- `slim` 的字距是负的，看不见的连接符也减了一份，日文排出来的行会比格子宽一两个像素，引擎就把末字裁掉。`_wrap_para` 量到超宽会再排一遍。

**译表**

- 8 条太长的英文事件选项写短，官方名不变：Kiss the Hunters' brows, take their relics；Risk helping him recover his gear；Choose the box with praying hands；Choose the box with crossed keys；Pray to the flames for suffering operators；Haul stone and fuel to the watchtower；Discern their voices；Try to join their conversation。17 号字下原来 238–497 宽，现在 176–364，名字一行空 368（手机）、386（电脑）。
- Boss 弱点「破」：Hit / 隙 / 틈。原来 Break / 破壊 / 파괴 宽 41 / 28 / 26，圆圈里只有 24。手机商店卡的「详情」用短版 Info。
- 卡片短句：`short:<说明原文>` 行，27 件藏品和 4 个干员节点，`Loc.brief_of` 按原文或译文的开头找。没有短句的语言填全文，等于没有。
- 藏品 107 / 108 的英文一句话、成长卡「扩散」和斯卡蒂二技能的英文整句写短。藏品 117 的日文两句用冒号连成一句：手机卡只写第一句，原来只有「出现旗帜」，看不到效果。
- 阵营短标签「深海猎人」写全：A. Hunter 改成 Abyssal Hunter（11 号字 52 → 82），韩文改成官方的 어비설 헌터스。用它的四处都放得下。
- 译名收尾单独提交（`abc23defb`）：凭证（韩 허가증，英文按钮 Exchange for Permits）、Boss 演练（Boss Drill）、击破（Defeated）、护栏（Memory guard / メモリ保護 / 메모리 보호）、释放帧条（Free frame strips）、「再精英化一级」。

**改了哪些地方**（字宽 / 格子宽，界面像素，取最宽的一句；没写语言的是英文）

| 页面 | 原来 | 现在 |
|---|---|---|
| 左侧小字条 | 732 / 498（电脑）、1059 / 457（手机），句尾截掉 | 折成至多 3 行。手机上整列让到倍速、暂停、属性三个键的右边 |
| 横幅 | 1540 / 1280、手机 1815 / 1178，两头出屏；手机句尾压在瞄准、指挥键下 | 底板按译文定宽，长句折两行；手机按那一行右边的空地排 |
| 开局提示、属性提示 | 305 / 300；手机末尾的 direction 压在瞄准键下 | 折两行，避开按键。「点「属性」」原来是中文，已译 |
| 右侧小提示 | 标题 349 压住正文 209 | 标题量译文，正文接着往下排 |
| 束缚、安全区外 | 371 / 180、386 / 240 | 格子放宽到 450、420 |
| Boss 血条「… · 已击败」 | 两只一起倒时两行叠在一起（256 压 256），也压住还活着那只的名字 | 排在血条下面，两只上下排开 |
| 屏外 Boss、商人、宝箱 | Boss 名 283 / 160，商人预告 579 / 320，宝箱标签出屏 9 | 名字和距离分两行；预告折两行；靠边时往里收 |
| 集火目标 | 278 宽的一行盖住终结技的 ULT 40% | 折两行 |
| 触屏键、右上角 | Command 88 / 80，일시정지 77 / 70，Originium Ingot 出右边 | 缩进键里；右上角用短名 |
| 终结技切入、连携标签 | 名字 370 / 260，压住小像 40；连携名 302 / 200 | 名字写在小像和斜边之间，放不下折两行（Boss 在场的窄条见下面的补改）；连携的底板按译文加宽 |
| 选卡 | 左上标签和「详情」相压 75；名字 402 / 212；说明断在半句：手机 209 张、电脑 63 张 | 标签让开「详情」，放不下的职业写到标签下面一行；名字缩到 80% 还放不下就折两行；说明只写整句 |
| 事件 | 选项名被「确定」盖住 90，小标出屏 83；正文截掉 21 段；手机的滚动箭头压在选项名上；电脑上第 10 条起的序号只画出第一位（29 / 24） | 选项条按译文加高，名字、小标、说明各占一行；正文缩一档。电脑上四条选项只超出一点时收掉条里的空白，不用滚动；箭头挪到字的右边；序号写全 |
| 商店 | 名字 321 / 146，标签 265 / 128；说明断在半句 100 张；商人的话 525 / 252；手机「刷新」键的价格伸出按键 2 | 名字、标签折两行；左上角放不下英文小标加译名时只写译名；说明缩字、收行距；商人的话折行；价格收进键里 |
| 路线卡 | 事件名 354 / 272，正文 17 段截掉，右上角「代价」半截在卡外 | 事件名折两行，正文缩到放得下，「代价」放进红三角 |
| 精英化横幅 | 技能名 564 / 408，出屏 54；手机名字被「新技能」盖住 96 | 名字折行，标签放到名字后面 |
| 指挥圆盘、指点 | FORMATION 92 / 82、Current 56 / 36、说明 519 / 290 | 说明折两行，小字缩进圆里 |
| 教程卡、引导页、演示图 | 标题被「跳过演示」盖住 86，日文手机上「移動」折成两个单字；引导页标注相压 34，Nethersea Brand 出框 21，Command 88 盖住 70 的圆圈，「スキップ」压住 ESC 牌 6；字幕 388 / 201；演示图里 Recruit 伸出小卡 4，商人的「60 秒」是中文 | 标题让开，放不下就排到「跳过」下面；标注折两行、收进框里，圆圈和按钮加大；字幕底板按译文；Recruit 缩进小卡，「60 秒」已译 |
| Boss 登场、击败、载入 | 名字 864（出屏 57），手机上的说明 1193 / 1010，句尾截掉，小贴士 1142（出屏 186） | 折两行 |
| 首次进游戏、启动页 | 提示 353 / 219、第二行出屏 40；「开始游戏」一直是中文 | 折行；已译 |
| 主菜单 | Deploy 压到圆盘；测试版标签的字 287 伸出底板；操作说明底部那句 586 钻到「返回」键下面 17 | 缩字；底板按译文量宽；缩进按钮左边 |
| 难度页 | High Pressure 出框 53，Settlement Multiplier 压住数字 44，规则 418 / 310 | 档位名缩字，倍率换行，规则折行 |
| 选人页 | 属性名压住数字 66，羁绊药丸出屏 237，「定位」一排 520 / 405，技能名 230 / 78；特性、技能、终结技的说明断在半句；手机上的长名字写到立绘脸上（290，中文最多 150） | 属性名和数字一起缩；药丸折行；技能名折两行；说明写全，写不下的停在整句；终结技、连携的名字写全；队长小格的名字长时小像收窄；手机上的长名字写到立绘左沿为止，折两行 |
| 寻访 | 两个按钮相压 30，页标题 681 压到卡片，名字 663 / 330，规则 417 / 302 | 按钮文字缩进按钮，标题、名字折行；标题上的小字收字距，不伸出浅色斜板 |
| 认知塑造 | 星名 177 出屏 125，压住按键和说明 | 星名、线名按镜头停下的位置找空地，也让开旁边的星；说明折行 |
| 结算、分享卡 | 队长名 316 / 290，印章 192 / 129，队员名 221 / 100，按钮 278 / 232；手机上左上角两行小英文叠了一格 | 缩字、折两行；按钮文字让开图标；两行拉开 |
| 作战统计 | 藏品浮窗出屏 18，说明截掉 94 种；Environment 压住名字 39；底部按钮 169 / 170；手机受伤页的数字压住占比（五位数 84 加 40，共用 100，压 24）；手机干员详情 Damage Dealt 156 和七位数 128 共用 190，压 94 | 浮窗按译文定宽定高，标签按译文量；数值列按最长的数往左让，隔 12；数目大时标签折两行，还不行就标签在上、数字在下 |
| 对局记录、属性面板 | 标题压住小字 33；节点名压住「已选」47；Light 压住 Bright 11，Support 压住 Medic Drone 35；电脑属性页的技能列表滚到底是空的（水月「深蓝之籽」一行高 156，格子 106） | 小字让开；名字缩字；数值跟在标签后面；太高的一行只写整句，悬停看全文，滚到底停在最后一行 |
| 图鉴 | 页签 109 / 79，名字 125 / 72，标题相压 116，流派出屏 72，提示 486 / 404，效果行 856 / 204；手机上档案、Boss 说明断在半句；成长、技能两页右边的小字被三角盖住；怪物演示底下招式行和操作说明相压 115（552 种组合逐个量，手机 242 种、电脑 6 种） | 页签按译文分宽，不压斜边，序号有一个写不下就都不写；小字让开三角；演示底下的招式和操作说明分成两行，最宽 295 / 300；名字折两到四行，选中的黄条不压末行，标题换行；档案、Boss 说明写全，手机上 10 号还写不下的整段上下拖着看（`gallery.gd` `_scroll_rows`，右边一条细滚动条） |
| 设置、改键、触屏布局、反馈、操作说明、致谢 | 「自动终结技」说明 583 / 425；Restore Default 129 / 100；标题压英文小字 85；もう一度コピー 167 / 150；日文反馈页复制后的提示 614 / 564（电脑）、687 / 664（手机） | 说明折行；按钮缩字；小字让开；提示换收窄的字体 |

第二遍补查（字压到旁边的图标、小人、格子边，条压到数字）又修了这些：

| 页面 | 原来 | 现在 |
|---|---|---|
| 选人页的名册卡 | 名字截成「…」：Skadi the Corrupting Heart 166 / 54（手机）、/ 74（电脑），アンジェリーナ 84 / 54，스카디 더 커럽팅 하트 108 / 54 | 折两行、三行写全，名牌长高多少，小人就上移多少 |
| 图鉴的格子 | 两行的名字盖住图标，最多盖掉 52%；电脑上选中的卡抬起 10，盖住上面那张卡的名字下半截 | 图标缩在名牌上方；外文只抬 3，留在卡间的空隙里 |
| 选卡、商店（手机） | 两行的名字字顶压到小人的脚，最多 5；三行的名字压到图标 6 | 整排小人上移 6；三行时图标上移 14、缩到 86% |
| 选路线 | 选中中间那张时，「确定」牌盖住副标题 90 × 11，手机上抬起的卡再盖住下半截；翻开的卡盖住它中间一段；卡底的信物名 112 / 80，字母丢了 | 副标题上移 5，牌收进卡里，手机上不抬；翻开后不写副标题；信物的格子按名字放宽，最多 132 |
| 作战统计 | 干员详情的回复条压住五位数 11；死因 258 加名字 80，共用 231；手机「藏品」页签写成缩写 Collect.；手机干员详情里折两行的标签伸出那一行（35 / 30），标签和八位数上下排时只隔 0–1 | 条按最长的数让；死因独占下面的行；页签放宽，写 Collectible；两行收紧到 28；上下隔 4 |
| Boss 血条 | 「… 已击败」和「黑潮将至 N」「另有 N 个 Boss」落在同一行，约一秒 | 后两句往下让一行 |
| 屏外的 Boss 在正上方、正下方 | 圆盖住血条上的名字，圆下面的名字压着血条；一只时还会被挪到队长脚下 | 排到顶部计时块的左右两边，名字写在圆的外侧，按 136 宽折行：手机上正好放进声呐和计时块之间，电脑上不碰源石锭的数字。Boss 在正下方时，名字让开队长的脚和指挥台 |
| 指挥圆盘 | 没选时中间写 Select Command：电脑 125，小圆宽 109；手机 141 / 109，末几个字母丢了（手机上点之前一直是这句） | 折两行，先换收窄的字体再缩字；英文版不再重复写 COMMAND。手机上小字 ORDERS 原来压到 指示 / 지시 0–2，往下让 3 |
| 暂停页（手机，网页版离开过页面） | 「自动暂停」那句按屏高排，字顶碰到标题底边 3 | 跟着标题排，隔 7 |
| 选人页的大名字、技能行 | 英文名里的 g、p 压到下面那行紫色小字 5；日韩文技能名下面的英文小字伸进 SP 环 18（WATERLESS DANCE OF THE SHATTERED MAELSTROM，168 / 150，手机） | 小字下移 4（手机 3）；字距收到放得下 |

界面大小 110% 时才放不下的：

| 页面 | 原来 | 现在 |
|---|---|---|
| 事件（电脑） | 选项列右端出屏 26：「确定」键、两位数的序号、长的提示都切掉一截 | 收到屏幕以内 |
| 选卡、商店（电脑） | 底部的提示、结局名、按钮落在指挥台上，压着血量和头像；「婉拒」键压住卡片底边 3 | 提示挪到指挥台右边的空地；结局名垫底板，往左让开提示；按钮垫实；「婉拒」键下移 |
| 换人页（手机） | 副标题两行写不完 | 收窄的字体，最长的一句三行 |
| 屏外的两只 Boss | 圆和名字叠在一起，或者压在瞄准键上 | 两个一起找空位，也让开瞄准键和终结技键 |
| 溟痕提示（手机） | 874，两头碰到按键（空 750） | 按两边按键之间的空当缩 |
| 属性面板（电脑） | 羁绊行、技能名截掉；最长的技能说明少一行 | 羁绊折两行，技能名换收窄的字体，数值行距 28 收到最少 21 |
| 难度页（手机） | 锁着又选中的一档，两行小字压到英文名、伸出黑框；深浅标签出剖面图 34 | 写一行；右端对齐剖面图 |
| 主菜单的合约提示、致谢的邮箱（手机） | 512 压到「开始行动」；邮箱后面半句截掉 | 折两行 |
| 演练结算、演练暂停（手机） | 「演练用时」199 / 138，压住时间 | 数值列右移 |

指挥圆盘的 COMMAND（手机 83 / 82）也只在 110% 时丢末字，日韩文缩进圆里，英文不写。

**复查后补改的**（12-26，从 `4ec744a92` 起）

另有三份审查看了这一轮的代码，查出 13 处，都改了。中文一个字没改，画面不变。

| 页面 | 原来 | 现在 |
|---|---|---|
| 寻访揭示页的名字，寻访各页的标题，致谢页的标题 | 从最大的字号逐号往下量，量过的字号都占着内存；标题每帧都量一遍 | 先估再量，见下面「字形缓存」 |
| 终结技切入的条带（Boss 在场） | 窄条上立绘和斜边之间只剩二三十像素：Specter the Unchained 剩「Spec / ter…」，Fiammetta 断成「Fiamme / tta」，日文名整个不见 | 条带宽度不变。空地里排不下，名字就压住立绘靠里的一边，压到刚好写全，不拆词。窄条 19–24 号字，全宽 21–28 号 |
| 连携的小号条带和标签 | 「甲 × 乙」整串查不到译文；小号条带放不下两行字 | 两个名字分开查，字号按条带的高收。现在的连携不走这里，玩家看不到 |
| 手机商店、选卡页的「详情」框 | 框宽 240，商店的卡宽 105–135，框盖住旁边半张卡，点在框里等于点到底下那张：选中 A，再开 B 的详情，点框想收起来，A 就买了 | 详情开着时，点在框里只收起详情，框外照旧。手柄的确认键不算点框。中文的框不出自己那张卡，没动 |
| 事件页的滚动箭头（界面 110% 起） | 画在 1178，画面只有 1164 宽，看不见 | 收进画面 |
| 平板的选卡页 | 小签离顶边只有 4，副标题每多折一行，小签和标题往上让 18：两行时小签出画面，三行时标题切掉一半 | 小签和标题不动，卡片往下让 |
| 藏品卡左上的标签（英文） | 放不下时整个不画：界面 120%、五张卡时的 ECONOMY、WEAKNESS | 收字距、缩字，写全 |
| 手机卡片的标签行 | 按 11 号字量高，按 12 号画。12 号才折行的标签（英文 Leader · Skadi the Corrupting Heart 等 3 种，日文 1 种）贴住说明的末行 | 按画的字号量 |
| 引导页的三个键（触屏接手柄） | 按 14 号量宽，按 18 号画，日文「スキップ」压到 Ⓑ 牌 8，「前のページ」「次のページ」也压到旁边的牌 | 按画的字号量 |
| Boss 演练菜单（只有测试版有） | 外文换回中文，缩小的字号没撤掉；中文换成外文，长名字截成「…」，说明还是中文 | 每次打开按当前语言重排 |

字形缓存：每量一个字号，字体就留下一套那个字号的字形贴图，不还回来（docs/349）。32 号以内一套 128 KB，33 到 64 号 512 KB，65 号起 2 MB。外文从大往小逐号试，揭示页从 110 号（手机 96）试起，头十个名字多占 47–92 MB。现在先量最大的字号，别的字号按比例估（`ui.gd` `_as_w`）。真实的宽和估的只差在每个字取整，按字数留出余量，肯定放不下的字号不量。`rows_px`、`word_fit`、`pair_fit`、日文折行和两处标题都这样找。选出来的字号和分行跟逐号量的一样：打开各页比了 34589 次，拿整张译表比了 253784 次，标题另比了 17055 次，没有一次不同。

占的内存（MB，排版这一轮之前 → 补改之前 → 现在）：

| | 英 | 日 | 韩 |
|---|---|---|---|
| 揭示页，头 10 个名字，手机 | 22 → 69 → 24 | 13 → 77 → 15 | 7 → 67 → 7 |
| 揭示页，头 10 个名字，电脑 | 24 → 96 → 24 | 13 → 105 → 15 | 7 → 95 → 7 |
| 揭示页，28 个名字，手机 | 43 → 108 → 47 | 31 → 180 → 32 | 25 → 135 → 24 |
| 揭示页，28 个名字，电脑 | 49 → 163 → 55 | 33 → 264 → 34 | 25 → 219 → 24 |
| 寻访各页都打开，手机 | 38 → 84 → 43 | 36 → 162 → 39 | 22 → 86 → 24 |
| 寻访各页都打开，电脑 | 74 → 142 → 83 | 79 → 268 → 81 | 41 → 130 → 39 |
| 标题各页，手机 | 41 → 53 → 40 | 68 → 80 → 71 | 47 → 51 → 47 |
| 标题各页，电脑 | 27 → 40 → 27 | 46 → 48 → 42 | 33 → 34 → 32 |

比原来还多的，是缩字、收窄的字体多用到的字号，和量过才知道差一点放不下的那一号。

每帧重算：教程卡框外那几行（`wrap_px`）、属性面板里太长的技能说明挑整句（`_skill_face`）、事件选项条的多边形（`_ev_bar_shape`）、卡片的标签行（`_chip_layout_loc`），原来每帧重排，现在按内容和尺寸记住。记住的和现算的比了 88656 次，没有一次不同。

看到了、没有改的：

- 手机接手柄时，图鉴的长说明（`gallery.gd` `_scroll_rows`）不能用手柄翻。手柄的键在这一页都有用处，别的菜单也没有用右摇杆翻页的。手指照常能拖。
- 两三只 Boss 在屏外时找空位（`hud_banners.gd` `_ptr_spread`），最多每秒两次。在这台电脑上，一只 0.08–0.15 毫秒，三只 0.45–0.58 毫秒，最长的一次 1.15 毫秒。手机网页上没有量过。
- 触屏接手柄时，引导页的按键牌比字低一点；平板选卡页的标签行碰到「选择」键。中文也一样。

检查：

- 条带：28 名 × 三种语言 × 四种尺寸（电脑、手机，界面 100% 和 110%），窄条、全宽、协同的第三条，加上连携的小号条，共 1068 条，没有截断、拆词、出框的。
- 中文画面：`4ec744a92` 和最后的代码各拍一遍，逐像素比，办法同下。界面 100% 779 张里 637 张全同，136 张只差浮尘，6 张是在动的东西（声呐、流动的虚线、伊祖米克的演示、跟着鼠标的「指点」）。界面 110% 的选卡、结算、局内、事件 574 张里 573 张全同，剩下一张是「指点」。平板的选卡、结算、事件 225 张全同。
- 新快检 `detail_tap`：选中 A，开 B 的详情，点框里落在 A 上的位置，没扣锭、没买、详情收起；商店和选卡页，英、日、韩和中文。旧代码上这条不过。`boss_trial_ui` 加了来回换语言的一段。
- 快检：最后一个动代码的提交 `39f78c186` 跑了云端全量（`l10n-finish-c-1226`）：254 项，失败 0，积木等价和金样相同，§16.8 那批也包括在内。本机 `check.py --changed`（展开成分支全量精简版）228 项，失败 0，里面有 `l10n`、瘦身和三种外文的界面冒烟。
- 合并：和 main、13 条没合的 claude 分支各试合一次，都没有冲突。两边都改过的脚本有 4 个（`hud_banners.gd`、`hud_bars.gd`、`world_tells_draw.gd`、`onboard.gd`），合完没有重名的函数、变量。还在动的 7 条（unify-look、knight-ring、knight-wave、airy-trial、map-upgrade-a58774、op-fx-study-ae0825、sami-bosses-009279）合完的脚本整套载入过，错误 0。
- `f1e55b265`、`98376dc7a` 两个中间提交单独检出不能用：分段提交时 `ui.gd` 有几段插偏了，`92015ddf2` 放回原位。整串合并没有影响，按提交二分查问题时跳过这两个。

**没有改的**

触屏「自动终结技」的说明原来记作中文也放不下（333 / 298）。按 1688×780 的手机窗口量，那一行空 425，中文放得下，三种外文放不下，外文已折行。

- 认知塑造：相邻的星名没有空地时不写出来，点那颗星看名字。点开卡片时，旁边的星名、罗马数字被卡片边盖住 1–2，中文是 5–6。
- 选路线的预告卡，两条路线各两三行，写不下的接「…」，停在词尾。中文也是截到 18 个字（`character.branch_lines`）。
- 图鉴里收起的技能行只写开头，点开看全文，中文一样。
- 日文单独一个长片假名人名放在 42 宽的小头像格里仍折两行（ウィシャ／デル）：写成一行只剩 7 号字。
- 界面 110% 时中文自己也放不下的 5 处（电脑的事件、选卡、商店、属性页，手机指挥圆盘的 COMMAND）：12-27 修了，见本节末尾。
- 界面大小 120%（设置里最大的一档）只用英文录了一遍，没有改。手机放得下，只有正上方那只 Boss 的名字碰到右上角的结局名。电脑只剩 1067×600，事件、商店、选卡三页整块放不下，中文也一样：中文的事件选项列出屏 75，「确定」键和序号都在屏外；商店左边的商人出屏 53，第五张卡出屏 55；中文的「婉拒」键压住第二张卡的「选择」。电脑上只有外文有的：长的事件正文，第三行压在屏幕底边；选卡页右下角的提示被第三张卡盖住前两行；两只 Boss 都在正上方时，右边那只的名字碰到源石锭的数字；从对局记录进的详情页，说明那行伸到「生存」栏下面（444 / 351），「Total (Main source: …)」压到数字 8；致谢页的邮箱折成两行，碰到下面的滚动提示。要让 120% 在电脑上能用，得把这三页的整块排法改掉。中文的三页 12-27 整块缩进去了（见本节末尾），外文没有动。
- 中文自己也放不下、外文修了而中文没动的：怪物演示底下两段说明、手机受伤页数字压住占比、选人编队页的羁绊药丸（323，出屏 68）、双 Boss 的「已击败」、圆盘中心的 FORMATION（手机 94 / 82）、BOSS 小牌（41 / 38）、手机结算页左上角叠着的两行小英文、手机事件选项两行的说明（108 / 100）、手机改键的冲突提示（238 / 220）、电脑事件选项第 10 条起的序号（29 / 24，界面大于 100% 时 12-27 起写全）、手机商店卡的说明、选人页和图鉴的长说明、致谢的网址行、作战统计回复条压五位数、选路线时「确定」牌和抬起的卡盖住副标题、「… 已击败」和「黑潮将至」同一行、图鉴选中的卡盖住上面那张的名字、屏外指示落在瞄准键上、两只 Boss 都在正上方时名字压着血条、选人页技能行的英文小字伸进 SP 环（手机 10 条，最多 80；电脑 2 条）、手机圆盘里「指点」和四个指令名碰到旁边的英文小字、手机暂停页「离开过页面，已自动暂停」碰到标题（界面 100%）、电脑认知塑造页选中「攻击性Ⅰ」时那颗星和名牌压在详情卡下面（星在画布最左边，镜头推不过去）。逐条在交接笔记里。
- 手机图鉴的格子里，最长的三个名字（Derivative Terminal - Supercharged Mod、Chivalric Commandments - New Edition、《제2경제개혁법》）是 8 号字，就是原来的下限，屏上约 12 像素。

**检查**

- 量法：把 `game/` 做成镜像，给 `ui.gd` 和各页的画字、画框函数加记录（像素数字 `TUI.ptext` 也记），再用无窗口的场景把各页逐个打开，读出每行字的位置、宽度和它所在的框。三种外文 × 电脑和手机，每种语言约 18250 个画面，修前修后各一遍，再按 110% 录一遍。修前有毛病的句子 11291 种（同一句在几处出现，各算一次），修后剩 522：511 种是图鉴里收起的技能行，11 种是上面说的星名和罗马数字。
- 字号：改后画的每一段字和原来的下限比，低于下限的 0 处。
- 界面大小 100% 和 110% 三种外文都过了，120% 只录了英文。手柄的按键提示没有另录，按译文宽度和键盘的提示比过，都放得下。
- 怪物演示的说明没有逐页截，把 552 种组合直接算了一遍。测试数据的数目太小时看不出相压（受伤页就是这样漏掉一次），统计页另按四到八位数重录。
- 中文：旧代码（`08cc1eb5c`）和最后的代码（`1f46c3b20`）各拍一遍，逐像素比。拍图的镜像按帧走，同一张图落在同一帧：`--fixed-fps 60`，几处入场动画读的真实时间换成帧数，`core/wall.gd` 的画面时钟写帧号，随机数定种子（按真实时间拍的图，入场动画对不上，比不了）。事件选项、图鉴的干员页、引导、致谢这几页等入场动画放完再拍。界面 100%：779 张里 638 张全同，135 张只差水里零星的浮尘（一片不超过 6 像素），另外 6 张逐张看过，是动画走到不同时刻：伊祖米克演示的动作和状态字、路线卡后面流动的虚线、声呐光点、血条碎片。界面 110%：781 张里 639 张全同，137 张只差浮尘（一片不超过 9 像素），另外 5 张也是这几处动画。界面的字和框没有移动的。
- 画面用时：旧代码和新代码各走一遍（局内英、日、韩各 1180 个画面，卡片和属性页、菜单只走英文，电脑和手机都有），记每个画面一帧的脚本用时。局内中位数 1.6–1.9 毫秒，新代码多 0.03–0.13 毫秒；卡片和菜单的中位数没有变慢。最慢的一类是认知塑造页，多 0.6（手机）和 1.5 毫秒（电脑）。收窄的字体按字号分档，每档第一次用到时多 7–9 毫秒，只有一次。
- 快检：最后一个动代码的提交 `1f46c3b20` 跑了云端全量（`l10n-layout-1226`）：253 项，失败 0。本机的 `check.py --changed` 展开成分支全量（精简版）227 项，失败 0。`l10n`、`slim`、三种外文的界面冒烟、`card_desc` 另外单独跑过，失败 0；日、韩缺字 0 个。
- 合并：和 main、11 条没合的 claude 分支各试合一次，都没有冲突。两边都改过的脚本有 3 个（`hud_banners.gd`、`hud_bars.gd`、`world_tells_draw.gd`），合完没有重名的函数、变量；加过参数的函数有 13 个（12 个只加带默认值的，另一个 `hud_bossbar.gd` 的 `_draw_outro` 只在本文件里用），那些分支没有新加的调用。和 unify-look、airy-trial、map-upgrade-a58774、op-fx-study-ae0825、sami-bosses-009279 合完的脚本整套载入过一遍，错误 0。

**中文在界面 110% 时放不下的 5 处**（12-27，从 `aa51757d2` 起，代码 `a80997404`；第二轮收成一比一，`b923e32a6`）

网页版（包括 B 站 Toy 版）的界面大小默认 110%，电脑上画面只剩 1164×655。事件、选卡、商店三页按 1280×720 排，中文自己也放不下。12-25 那批规定中文不动，这次补上。

| 页面 | 原来 | 现在 |
|---|---|---|
| 事件（电脑） | 选项列右端出屏 26，「确定」键 64 宽只露出 38，第 10 条起的序号切掉；最后一条选项压着指挥台 | 整页缩到 0.91，插画和选项都在屏内、在指挥台上面；序号写全；操作提示写在「选择一项」右边 |
| 选卡（电脑） | 操作提示压着血量和头像；「婉拒」键压住卡片底边 3；路线卡下面的结局名落在指挥台上 | 整页缩到 0.91–0.99，「婉拒」键、结局名跟在卡片下面一起缩；提示排在它们下面，碰到指挥台就挪到右边的空地 |
| 商店（电脑） | 第五张卡的右边框出屏 6；两行提示、两个按键压着血量和头像 | 整页缩到 0.91 |
| 属性页（电脑，水月） | 数值行 10 条（「突击」时 11 条），下面只写得下一条技能 | 挨着的两条短数值并成一行，还不够再收行距（最少 21），写得下两条 |
| 指挥圆盘（手机） | 中间的 COMMAND 83 / 82，丢末字母 | 缩进圆里，做法同日、韩文 |

- 前四处只在中文、电脑、界面大于 100% 时走新的排法（`choice_panel.gd` 的 `squeezed()`），圆盘那处按字宽判断。界面 100% 和三种外文不走。
- 三页缩多少由 `stage_fit` 算：把这一页占的那块放进顶栏和指挥台之间，上面留 92，下面留 109（队长头上的等级牌顶边离画面底 107.5），左右各留 12。做法同触屏的 `ev_frame`。
- 界面放大 1.1 倍，页又缩回来一些。1280×720 的窗口（itch 页面里嵌的就是这么大），画到屏幕上和 100% 时比：事件、商店、带「婉拒」键的招募页、写两行结局名的路线页正好 1 倍，写一行的路线页、五选一藏品 1.04–1.05 倍，升级等别的选卡页 1.09 倍。要再大得重排整页。
- 正好 1 倍是第二轮收出来的，原来这四种页是 0.980–0.998 倍。工程按最近点取样，不到 1 倍时 1 像素的线会整条落空（「婉拒」键的左边、「源石锭 +15」小牌的上边），字也会少一行像素（RECRUIT、SURVIVAL 的 I 断一截）。空地高 498.9 像素，四种页都收到 498：事件收 7（插画的撕纸边收进来，标题小字往下靠），商店收 2（标题往下靠），招募收 11（标题块 7，「婉拒」键矮 4），路线收 9（标题块 7，两行名字的行距各 1）。`stage_fit` 算出来只比 1 倍多一点（1.03 以内）也取正好 1 倍，免得隔一段多画一列像素；界面 105% 时这四种页因此也是一比一。
- 正好 1 倍还不够：边线的两侧正落在半个像素上，往哪边取整全看浮点误差，线照样会丢，或者画成两列。所以这时画的东西都偏 0.02 像素（`STAGE_NUDGE`）：底图在 `stage_fit` 里加，卡片和按键在画法开头调 `nudge_draw`，加在画布的变换上。加在控件的位置上没有用，引擎会取整；加在坐标上也不行，标签行这类画法自己会取整。以后给这几页加新的卡片、按键，画法开头也要调它。
- 选卡页的标题块一共收紧 15。选中的卡抬 6（原来 10）；选中的路线卡抬 4、不放大（原来抬 12、放大 2%），翻开时抬 16（原来 22），「确定」牌收进卡里。都不碰说明行和下面的结局名。
- 页面开着时窗口变形状（网页进出全屏），事件和商店跟着重摆。选卡页要到下一次打开才重排，原来就是这样。
- 界面 115%、120% 时这三页也放得下，但那四种页只有 0.98、0.96 倍，做不到一比一，个别 1 像素的线和字的笔画还会断一截，没有再收（线宽写死在各处的画法里，没有一处能统一加粗）。别的选卡页都不小于 1 倍，没事。外文的 120% 没有动。
- 100% 时中文还有、这次没动的（规定 100% 的画面不变）：选中路线卡时「确定」牌盖住说明行，「婉拒」键和事件的操作提示落在指挥台上，两位数的序号只画出第一位，水月的属性页只写得下一条技能，商店开着时窗口变形状，两个按键留在原处。路线卡右上角的「代价」上半截画在卡外、手机圆盘里的 FORMATION 丢末字母，100% 和 110% 都是，也没动。

检查：

- 新快检 `zh_ui110`：界面按 100%、110%、120%、100% 的次序各走一遍事件（4 条、12 条选项）、选卡（招募 3、4、6 张，升级，五选一藏品，写两行结局名的路线卡）、商店（5 件、6 件）。110% 和 120% 查卡片和按键都在屏内、在指挥台上面，按键不压卡片；110% 再点一次「婉拒」键和第五件货，都选得中，水月的属性页写得下两条技能；换回 100% 后各页的位置和一开始一样。旧代码 115 处不过（110% 58，120% 57），新代码 0。第二轮加了一条：110% 时各页画到屏幕上要正好 1 倍或大于 1.03 倍，第一轮的代码 7 处不过（事件 2、招募 2、路线 1、商店 2），现在 0。
- 中文 100%：旧代码和新代码各拍一遍，逐像素比，办法同前。电脑、手机、平板各 61 张（事件、选卡、商店、属性页、指挥圆盘，加上翻卡、选中后卡片飞出的几帧），183 张全同。
- 外文：英、日、韩，电脑、手机、平板，100% 和 110%，每组 61 张，共 1098 张，全同。
- 中文手机、平板 110%：各 61 张，平板全同，手机只有指挥圆盘的 5 张不同，差的就是中间的 COMMAND。
- 中文电脑 110%：改前改后的画面逐页看过，另外看了 120%、窗口 1920×937 和 1280×960、顶栏有难度那一行的情形。105% 和 115% 也用快检的办法量过，0 处不过。31 个事件都量过，要滚动的只有 `boxes`（5 条选项）和 `heart`（7 条），和 100% 时一样。
- 本机：`l10n`、`slim`、`detail_tap`、四种语言的界面冒烟、`card_desc`、`touch_layout`、`event_fit`、`event_touch_layout`、`shop_touch_layout`、`forced_decline`、`node_cards`、`check_map` 失败 0。
- 云端全量（提交 `a80997404`，标签 `zh-web-110-1227`）：257 项，失败 0，重录的 28 份金样和仓库里的相同（只有时间、提交号、源码指纹不同）。
- 试合（`git merge-tree`）：和 main（`7d1c18e66`）、没合的 11 条 claude 分支各合一次，没有冲突。
- 第二轮（`b923e32a6`，和 `17b97594d` 比）：中文 100% 183 张、中文手机和平板 110% 122 张、外文 1098 张，逐像素全同。中文电脑 110% 的卡片、按键、标题、说明逐块和 100% 时的同一块对着比，边线和字都齐。差的有两样：图标外圈的斜刻度（每张卡几十个点，第一轮整张卡差一千到一万多个点）；招募页的英文小标横向错开半个像素，字是全的。11 种流派的英文标签另外拍了三页，也都齐。105% 到 120% 每 5% 一档量过，卡片和按键都在屏内、在指挥台上面；翻卡、选中、窗口 1920×937 和 1280×960、顶栏有难度那一行的画面也看过。
- 第二轮的快检：本机同上面那些项，失败 0。云端全量（标签 `zh-web-110-1227b`）257 项，失败 0。试合：main（`7d1c18e66`）、没合的 13 条 claude 分支，没有冲突。

### 16.8 核对后补改的译名和叫法（12-26，从 2a77ad631 起）

核对 §16.7 那批时，又查出 11 组译错的、和界面上的名字对不上的译文，依据用户 12-25 同意的「接着改」一起改完。中文一个字没改，中文画面不变。译表改旧行 187（英 67 格、日 116 格、韩 66 格），新增 2 行。

译表：

| 组 | 原来 | 现在 | 键 |
|---|---|---|---|
| 存图提示（三语） | 提示写的文件夹不存在：Arknights Survivor、アークナイツサバイバー、방주 생존자，图其实存在「图片/方舟幸存者」 | 外文下文件夹叫 Arknights Survivors，文件名是 `Record_<时间>.png`，提示写同一个名字 | `share_toy.002` / `.004` |
| 游戏名（三语） | Arknights Survivor 少一个 s；性能报告和测试汇总里写 アークナイツサバイバー、방주 생존자 | 都写 Arknights Survivors，和 itch 页（docs/100）、标题图、导出包名一致 | `settlement_screen.026`、`share_card.000`、`share_toy.001`、`core.god_suite.025`、`core.perf_hud.023`；网页启动页 `boot_shell.html` |
| 覆盖（范围、职业）（日、韩） | 上書き、덮어쓰기，说的是覆盖存档 | 日「攻撃範囲が自身の周囲全体になり」「職業%d種」，韩「자신 주위의 모든 범위를 공격하며」「포지션 %d종」。云存档那几行不动 | `op.mizuki.skills.2.desc`、`op.mizuki.progression.5.desc`、`op.surtr.gallery.desc`、`headhunt.054` |
| 问卷提示（日） | 問題のポジション特定 | 問題の特定 | `feedback_view.015` |
| 没有结算（三语） | 日「未リザルト」不通；「还没有结算的局」三种外文都译成「等待结算的局」 | 日「結果なし」；(No settled runs yet)、（結果の出た探索はまだない）、(아직 결산된 탐험이 없음) | `core.god_suite.018` / `.030` |
| 护队长（英、韩） | Guard Leader，短版 Guard 和近卫职业同一个词；호위대장 是「卫队长」 | Protect Leader，短版 Protect；리더 호위 | `op.kaltsit` / `lumen` / `saria` / `shu.gallery.tags.*`，`short:护队长` |
| 寂灭当死因（三语） | Defeated By: Out、寂滅、꺼짐 | 和 HUD 用同一个整词：Light Out、灯火寂滅、등불 꺼짐 | `run_stats.017`；`.014` 英文改成 Light Out (0 Light) |
| 藏品「遥乡之引」的区域（三语） | Faraway Home、Distant Homeland、遥郷、머나먼 고향 | 照藏品的官方名：Distant Home、遥かなる故郷、먼 고향 | `relic_fx.040`、`relics.items.115.adapt`、`relic_effects.relics.116.desc` 和它的短版 |
| 句子里引的卡名、招式名（英、韩） | 'Multi-Dash'、'Swift'、'Lead Vocal'、'Ground Smash'；逻各斯的 '언' | 照那个东西自己的名字：Chain Dash、Swiftness、Lead Singer、Earthshatter；언령 | `guide.pages.1.more.1`、`op.skalter.attack.desc`、`enemy.path.gallery`；`op.logos.progression.0.desc` / `.2.attack.desc` / `.5.attack.desc` |
| 句子里引的按键名（日、韩） | 日「続ける」「一時停止」「ステータス」，韩 '일시 정지'、'능력치' | 照键上写的：再開、ポーズ、情報；일시정지、정보 | `web_focus.000` / `.001`、`web_fs.000`、`guide.touch_controls.more.1`、`hud_banners.016`、`hud_relics.008` |
| 接潮双体（三语） | Tidal Twins、接潮双体、밀물 쌍둥이；日文图鉴写 蔑死体、斥亡体 | 照官方敌人名：Tidelinked Pair、験潮の双体、파도의 한 쌍；蔑死者、斥死者 | `boss_ai.000`、`lore.bishop.lore`、`enemy.bishop.gallery`、`enemy.bishop.patterns.1.name` |
| 冲撞吸灯（日、韩） | 灯油、등유 | 灯火、등불 | `run.enemies.006` |
| 标签的大小写（英） | knockback、movement speed、squad、run | Knockback、Movement Speed、Squad、Explore（认知塑造的「探索」线）；「对精英」写 Vs. Elites | `op.hoshiguma.gallery.tags.3`、`initial_stats.026` / `.039`、`stats_panel.011` / `.064` / `.077`、`core.stat_defs.010` / `.059` / `.063`、`gallery.048`、`link_bond.005`、`doctor.023`、`meta_tree_ui.010` |
| Boss（日、韩） | 句子里夹着拉丁字母 Boss | ボス、보스。官方原文「BOSS戦闘」（藏品 227）照抄 | 日 `data.013` / `.072`、`command_pick.013`、`core.god_suite.022`、`settle_report.011`、`run_stats.027`、`autotest.010`；韩 `relics.items.30.adapt`、`relic_effects.relics.31.desc`、`command_pick.016`、`hud_bars.026`、`boss_trial_menu.001`、`core.crash_box.001`、`core.god_suite.032`、`core.perf_context.006`、`core.stat_defs.063`、`autotest.010` |
| 成长路线的预告（日） | 只截到半句，以助词开头 | 写成「路线名」：说明 | 安洁莉娜、艾雅法拉、流明、史尔特尔的 `progression.3.branch_desc` |
| 语法（日） | 「人事部の銅印：が…」；「Lv上昇.%d」；「剣気を1道」 | 「人事部の銅印：「テキサス」を辞退」；「…がLv.%dに上昇」；「剣気を1つ」 | `run.progression.037` / `.055`、`relic_effects.relics.63.desc`、`op.lappland.progression.5.desc` |
| 寻访（日、英） | 揭示页按键 再開；单抽结果写 1 Operators | 次へ；1 Operator | 新键 `headhunt.next`；`headhunt.060` |
| 末段形状（英、韩） | 冒号后没有空格 | Shape: 、형태: | `late_shape.005` |
| 敌人招式（日） | 照抄中文：酸沫扇吐、晶刺突起、箱舌突刺、育嗣酸雨、斥亡旋刃、接潮扇浪 | 酸沫噴射、結晶突き上げ、箱舌刺突、母体の酸雨、斥死旋刃、験潮扇浪。斥死、験潮 是官方写法，其余按意思写 | `enemy.spitter` / `founder` / `mimic` / `mother.extra.name`、`enemy.immortal.patterns.0.name`、`enemy.bishop.patterns.1.name`，引到它们的说明一起改 |
| 蚀刻章（日） | 照抄中文：泡影散尽、騎士帰潮、潮声止息、初識深藍 | 消えゆく泡影、潮に帰る騎士、静まる潮の音、紺碧との出会い。日服蚀刻章表里没有这几枚，按意思写 | `medals.1` / `.2` / `.3` / `.8.name` |

代码：

- 存图（`share_toy.gd`）：文件夹名、文件名按语言取。网页版下载的文件名由游戏交给 `share.js`，外文玩家原来拿到的是中文文件名。旧图留在原来的「方舟幸存者」文件夹里，不搬。
- 存图提示（`settlement_screen.gd`）原来限宽 200。外文放宽到页边 354，13 号字英 252、日 282、韩 210。
- 单独的「Boss」标签（`loc.gd` 的 `s()`）：原文没有汉字，原来不查表。现在日、韩文写 ボス、보스，图鉴、作战统计、指挥盘的「锁定 Boss」跟着变。图鉴名字上方的「No.05 // Boss」整串没有汉字，在 `gallery.gd` 里先单独译。
- 寻访揭示页的「继续」（`headhunt.gd`）用自己的键 `headhunt.next`。暂停页的「继续」仍是 再開。
- 翻译工具的术语表补上游戏名、护队长、灯火寂灭、遥乡、接潮、斥亡、Boss，日、韩文的提示词加上「覆盖范围不写 上書き / 덮어쓰기」，以后补译照这套写。
- `l10n_test.gd` 加一项：四种语言各查一遍存图提示里的文件夹名和实际的一致，外文的文件名里没有中文，「Boss」单独出现时译对。

没改的：

- 藏品 58 的日文已经写 1発，没有「1道」。
- `ob_check.063`、`ob_summon.035` 里的 boss 是参数名，给开发看。
- 日文「掠海貫射」「掠海飛刃」：掠海 是官方写法。「海中拾遺」「認知深化」「協同昇進」是日文里有的说法。
- 招式「接潮扇浪」的英、韩文是自译名，没有别处引用，照旧。
- 玩家看不到的几处名字对不上，没改：`relics.items.161.adapt`、`.219.adapt`，`core.stat_defs.004` / `.026`。`ui.gd.gallery.015`–`.031` 是没人查的旧行。

检查：

- 9035 句新旧各查一遍，变了 119 句：112 句出自改过的行，7 句是单独的「Boss」标签。没有别的句子变。
- 三种外文、电脑和手机，改到的字所在的页都拍图看过：结算和分享、作战统计、横幅、成长卡、藏品卡、商店、指挥盘、引导、属性面板、图鉴、蚀刻章、认知塑造、选人、寻访。结算和分享另按界面 110% 看过。都放得下。
- 成长路线的预告：20 名干员 × 3 种语言逐条取出来看，日文没有以助词开头的了。
- 快检：`check.py --changed` 展开成分支全量（精简版）227 项，只有瘦身检查没过：日文字体里没有「騒」。那个词换成字体里有的写法后重跑，过了。日、韩缺字 0 个。最后的提交上又单独跑了 `l10n`、`slim`、三种外文的界面冒烟、`medals`、`web_focus`，失败 0。
- 云端全量和 §16.7 的补改一起跑（`l10n-finish-c-1226`）：254 项，失败 0。

### 16.9 三种外文通读一遍后的改动（12-26，从 75d79ad3b 起）

三种外文的译文全部读了一遍：长句分成九份校对，挑出 602 处；短标签 2,235 条另外逐条读。每一处都对过中文原文、用到它的代码和官方译名，合成一张清单，898 句（英 265、日 345、韩 288）。用脚本写进译表 1,305 行、1,884 格，对不上的 0。依据用户 12-25 同意的「接着改」「接着修」。中文一个字没改，中文画面不变。每格改的理由写在译表的备注列。

| 译表 | 英 | 日 | 韩 |
|---|---|---|---|
| ops 干员 | 150 | 237 | 232 |
| ui 界面 | 213 | 240 | 173 |
| enemies 敌人 | 33 | 44 | 82 |
| relics 藏品 | 44 | 89 | 48 |
| events 事件 | 56 | 50 | 40 |
| run 局内 | 56 | 38 | 29 |
| meta 局外 | 3 | 19 | 6 |
| contract 合约 | — | 2 | — |
| 合计 | 555 | 719 | 610 |

统一的叫法。同一个东西原来有两三种写法，或者照抄汉字，现在各语言一种。「—」是这次没动。三张术语表（`extract.py` 的 `STYLE_TERMS`、`translate_ja.py` 的 `STYLE_JA`、`translate_ko.py` 的 `STYLE_KO`）跟着补齐，以后补译照这套写：

| 中文 | 英 | 日 | 韩 |
|---|---|---|---|
| 护盾 | Shield | シールド | 실드 |
| 屏障 | Barrier | バリア | 보호막 |
| 束缚 | Bind | バインド | 속박 |
| 浮空 | Levitate | 浮遊 | 공중 부양 |
| 寒霜 | — | フロスト | — |
| 破绽 | Opening | 隙 | 빈틈 |
| 假死 | Feigned Death | 仮死 | 가사 상태 |
| 转化 | Transformation | 転化 | 변신 |
| 升华 | Sublimation | 昇華 | 승화 |
| 排异反应 | Rejection | 拒絶反応 | 거부 반응 |
| 噬尘 | devouring dust | 喰塵 | 침식분진 |
| 溶洞 | cave | 鍾乳洞 | 동굴 |
| 深蓝线 | Caerula Animus route | — | 하트 오브 카이룰라 루트 |
| 科学院 | scientific academy | 科学アカデミー | 과학원 |
| 后勤部门 | Logistics | 後方支援部 | 후방지원부 |
| 海民 | the sea people | 海民 | 현지 주민 |
| 教士 | — | 聖職者 | 사제 |
| 主流派 | main build | メイン流派 | 주력 스타일 |
| 成长三选一 | Growth Choice | 成長（3択） | 성장 3택 1 |
| 圆盘 | disk | サークル | 원판 |
| 归队 | Regroup | 復帰 | 복귀 |
| 撤回 | Withdraw | 後退 | 후퇴 |
| 歌域 | song domain | 歌の範囲 | 노래 범위 |
| 环斩 | — | 回転斬り | 원형 베기 |
| 瞬身 | — | — | 순간 이동 |
| 击倒 | — | 撃破 | — |
| 炮手 | Artilleryman | 榴弾射手 | 포격사수 |

- `STYLE_JA` 里有两条原来就是错的：护盾写成 バリア，束缚写成 拘束。
- 一个词有几种意思的不进术语表。「点燃」：状态 ignite / 燃焼 / 점화，点灯标 点灯 / 점화，技能名 Ignition / イグニッション / 이그니션。「升级」：升一级 Level Up / レベルアップ / 레벨 업，藏品升级 Upgrade。「流派」看句子。

触屏说明（`intro.gd`）：手机上的开局指南是把整句译文里的键盘写法换成触屏写法，两处译文差一个词就换不上，手机上照样写键盘按键。要换的片段 5 个，三种外文 15 处，旧表有 11 处换不上（英 5、日 3、韩 3）。清单把 15 处全部对上了。`l10n_test.gd` 加一项 `_touch_check`：每个片段的译文要原样出现在用到它的那句译文里，四种语言都查。旧表上报 11 处，新表 0 处。

通读时留了几句疑问，当天定下来改掉，共 10 句，每句的路径键行和原文键行一起改：

| 键 | 语言 | 原来 | 现在 |
|---|---|---|---|
| `lore.pocket.lore` | 韩 | 파충류（爬虫类） | 기어 다니는 개체，整句改写 |
| `ui.onboard.cards.regroup.text`、`.touch` | 英 | Blocked. | Enemies blocked. |
| `ui.gd.screens.command_pick.019` | 英 | Drop point selected | Point selected |
| `ui.gd.screens.command_pick.030` | 英 | landing point | deployment point |
| `events.waves.events.11.text`、`events.events_v2.events.14.text` | 韩 | 성직자 | 사제 |
| `op.specter_unchained.progression.0.desc`、`.gallery.desc` | 日 | 円形に斬りつけた、近接範囲攻撃 | 回転斬り |
| `op.specter_unchained.response.desc` | 韩 | 한 바퀴 벰 | 원형 베기 |

代码：

- 「归队」有两个意思。指挥圆盘上的命令是 Regroup。队友自己回来时用单独的键 `squad.returned`，写 Returned / 復帰 / 복귀，做法同 §16.8 的 `headhunt.next`。用它的有两处：左上角的提示标题（`squad.gd` `_tick_return`），归溟幽灵鲨替身结束、本体回来时头顶的浮字（`seg_specter.gd` `_h3_doll_tick`，中文仍取数据里的 `back_text`）。`l10n_test.gd` `_share_check` 加一项查这个键。
- Boss 血条右边的状态小字（`hud_bossbar.gd` `_status`）限宽 300，放不下时引擎直接丢掉末尾的字。这次英文「Hovering Form (falls when HP drops to 1/3)」手机上 303 宽（旧译文 295），会丢掉右括号。外文改走 `UI.text_w`：先缩字，再换窄体，不丢字。中文还是原来那一行。

排版：

- 清单列了变宽的短标签 99 个（英 29、日 31、韩 39）。三种外文、电脑和手机，界面 100% 和 120% 各把全部页面录一遍，100% 的再和旧译表的录像比。在页面上看到 49 个，其中 6 个在暂时隐藏的干员的页上。其余 50 个录不到，用游戏的字体量宽，对着代码里那一格的限宽看。99 个都放得下，`short:` 行一条没加。
- 变宽的长句也比了，要修的只有上面 `_status` 一处。日文教程演示的小标签「① サークルを開き、/「集中攻撃」を選択」折成两行，底板跟着长高，英文原来就是两行。
- 120% 下字号和行数同 100%，只有作战统计里两个韩文标签再小 1–2 号。§16.7 那次 120% 只录了英文，这次三种都录了。事件、商店、选卡三页在电脑上仍整块放不下，中文也一样（§16.7）。
- 最挤的是藏品 186 的英文说明，电脑商店卡上 3 行，137 / 140。日文藏品 176–178「直ちに成長（3択）を1回獲得」在商店卡上折成两行，电脑断在「1 / 回」，手机断在「（3 / 択）」：日文按字断行，没改。
- 后补的 10 句里，引导卡「挡住了」的英文多 8 个字符。电脑仍是 11 行，手机仍是 13 行，卡高没变。

留着没改的：

- 原文键 `狙击` 和职业名共用一条，`enemy.gd.saint.015` 仍是职业的写法，复合招式名已经改成 Snipe / 저격。`挣脱` 是事件选项的官方标题。`呼号`、`紺碧の樹`、英文的 Mingse / Fubai 照旧。
- 玩家看不到的不改：`.original`、`.legacy_desc`（原作藏品原文），藏品自带 `desc` 时的 `.adapt`，开发用文字。
- 示意录像的说明字幕（`command_pick.gd` `_caption`）英文放不下，丢掉末尾的字。格子宽 860，`command_pick.030` 电脑上 956 → 987，手机上 1275 → 1318；选目标的那句是 926 / 1245，这次没动过。中文 522 / 671，放得下。这行字要带开发参数 `--democap` 才画，发布版不读开发参数，玩家看不到。
- 藏品 220、242 的中文说明末尾带着「（docs/154）」，玩家看得到（`themes/deep_sea/data/relic_effects.json`）。译文里已经去掉，中文没动。12-28 用户点头，中文也删了（§16.10）。

检查：

- 译表：套用后再跑一遍 `--check`，1,884 格都是新的，对不上 0。和套用前比，改了 1,305 行，中文列、键和次序没变。占位符的种类、个数、次序都和中文一致。审校表里 3,588 个值也和译表逐个比过，不一致 0，以后重新合表不会把旧译文写回来。
- 查表：9,037 句新旧各查一遍，变了 665 句，都出自改过的行。没有别的句子跟着变。
- 触屏说明：旧表上 11 处换不上，新表 0 处。
- 快检（`44b5765d1`）：`l10n`、`slim`、三种外文的界面冒烟失败 0。`check.py --changed` 展开成分支全量（精简版）228 项，失败 0。日、韩缺字 0 个。
- 后补的一批（译表 `ef38f5690`，代码 `3d0fd923f`）：改了旧行 20 行，新增 1 行，中文列和别的行没变，审校表和译表仍然一致。`squad.returned` 的检查在没有这个键的旧表上报 3 处（英、日、韩各 1），新表 0 处。四种语言下各触发一次两处「归队」，写出来的是 归队、Returned、復帰、복귀，圆盘上仍是 Regroup。`l10n`、`slim`、三种外文的界面冒烟失败 0，日、韩缺字 0 个。
- 云端全量（最后一个动代码的提交 `3d0fd923f`，标签 `l10n-finish-d-1226`）：254 项，失败 0，重录的 28 份金样和仓库里的相同（只有时间、提交号、源码指纹不同）。通读那批也包括在内。
- 试合（`git merge-tree`，12-26 15:44）：和 main、还没合的 13 条 claude 分支各合一次，没有冲突。

最后一小批（12-26，从 `251ce0b76` 起）。三种语言的画面全部看过一遍，2,500 多个短标签又对着代码里的用处核了一遍，查出下面五类，main 上原来就有。依据同上。译表改旧行 85 行，新增 5 行，共 146 格（英 60、日 46、韩 40），中文列没动。补缺字的字体在 `4d816613c`，译表在 `146b13947`，代码和测试在 `d853aab7d`。

网页版缺字：

- 网页版没有系统字体，自带字体里没有的字画成方框。电脑上系统字体会补上，以前的截图和检查都看不出来。
- 英文的 Æ、š、í 自带字体里都没有，Wiš'adel 在图鉴名单、合约结算、分享卡上中间是方框。`tools/make_ui_fallback.py` 现在也收译表英文列的非 ASCII 字符，`ui_fallback.otf` 从 253 字变成 256 字，原有的字形逐个相同。源字体没有 š，用它自己的 s 加 ě 的小勾拼，字宽同 s。
- 这个工具扫全部代码里的字，日文、韩文的代码行也算。照旧收，「込」「後」这些字会排到 `ui_ja.otf` 前面，画成简体字形。现在带假名、谚文的行整行不收，字体里原来有的字都留着。
- 有两条译文用到三个新字（髪、꿀、뭐），日、韩字体重做了一遍。源字体用这台电脑上已有的整套 `NotoSansCJK-Bold.ttc` 2.004（`E:/ai_project/ArkBaseSim_ext/noto_cjk/`），没有下载。先和现用的两个文件逐字比过，日文 809 字、韩文 936 字的轮廓和字宽都相同。重做后日文 806 字、韩文 934 字，少掉的 8 个字译文已经不用。`make_ja_font.py`、`make_ko_font.py` 现在能直接读这种整套的文件，以后缺字可以照做。

标题字体：`serif.ttf` 没有假名和谚文。日、韩文的事件标题、选项名、选路线的卡名，一行里汉字是宋体、假名是黑体。奖章页的大标题没挂备用字体，网页版画成方框。现在由 `UI.title_font` 按语言取：日、韩文整行用界面字体，英文给衬线字体挂上界面字体补字。中文不挂，挂了以后字的上沿会变，奖章页标题要挪 1 像素。

图鉴句尾：`gallery.gd` `_skill_rows` 把几段译文拼起来，译文自己带句号，拼的时候又加一个。每种语言 259 行里，日文 30 行、英文 20 行、韩文 20 行句尾是两个句号。外文先去掉译文末尾的句号，拼完再补一个。韩文原来补的是「。」，现在和英文一样用「.」。

Boss 演练页（`boss_trial_menu.gd`）：五行的名称栏取同一个宽度。英文「Growth Phase」「Starting Form」比原来的 96 宽，这两行的箭头和选项框往右错开 15 和 13。

短标签单看没译错，放到用的地方意思就错了。改了 42 句，主要的：

| 中文 | 用在哪 | 原来 | 现在 |
|---|---|---|---|
| 击倒： | 失败结算、分享卡，后面是打倒队长的敌人 | Defeated:、撃破：、처치:，读成我们打倒了它 | Defeated By:、敗因：、패인: |
| 击倒 | 失败时盖在队长像上的章 | 日 撃破、韩 처치 | 戦闘不能、전투 불능 |
| 击倒者 | 承伤来源里贴在敌人名后面的小签 | 和队长卡上的标签同一条 | 新键 `run_stats.final_blow`：Final Blow、敗因、패인 |
| 限时击破 | 合约超时，当击倒者的名字用 | 和合约条目名同一条 | 新键 `run_stats.time_limit`：Time Limit、時間切れ、시간 초과 |
| 击破 / 退出 / 倒下 | 对局记录里 Boss 演练的结果 | 英文 Defeated / Exit / Defeat，赢和输分不清；日、韩 死亡、사망 像在说 Boss | 新键 `run_log.trial_win` / `trial_quit` / `trial_dead`：Victory / Quit Midway / Defeat，勝利 / 途中退出 / 敗北，승리 / 중도 나가기 / 패배 |
| 结算 | 结算页、返回键 | Settlement（定居点、和解） | Results |
| 结算系数 | 难度页，分数换生机细胞的倍数 | Settlement Multiplier、リザルト倍率、결산 계수 | Reward Multiplier、報酬倍率、보상 배율 |
| 下一步 | 属性面板里下一个成长节点 | 日 次へ，是按钮的说法 | 次 |
| 终结 | 引导演示里的按钮 | 日 終結、韩 종결 | 必殺技、필살기，和局内按钮一样 |
| 静守、险些倒下 | 战斗里飘的字 | Standby、Almost Fell，待機、死亡寸前，대기、사망 위기 | Guarded、Close Call，防御態勢、間一髪，방어 태세、구사일생 |
| 战斗画面缩放 | 设置，镜头远近 | 英 Combat Graphics Scale，读成画质 | Battle Zoom |
| 下局重看演示局 | 设置，新手引导那一行 | Replay preview next run | Tutorial replays next run，日、韩同改 |

商人的闲聊没有官方译文，日、韩文统一成随便的口气。清单外只多改了一条同类的：`core.god_suite.018`「未结算」，Settlement 换成 Results，韩文 미결산 换成 결과 없음。

排版：

- 改过的标签在三种外文、电脑和手机、界面 100% 和 120% 下录像，逐处看同页有没有压字、出屏。要改的一处：分享卡上最长的「Defeated By: Ishar'mla, Heart of Corruption」299 宽，格子 288，末尾会被切掉。外文放不下时先缩字（`share_card.gd`）。
- 中文：新旧代码用固定步长各录 14,804 张，只有反馈页背景里一个光点差 0.1 像素，别的全部相同。另拍 203 张图逐像素比，全部相同。

测试，在旧代码上都会失败：

- 瘦身检查（`slim`）加查英文列：每个非 ASCII 字符要在 `ui.ttf` 子集或 `ui_fallback.otf` 里。旧字体上报缺 Æíš。
- `ui_smoke`（英、日、韩）：每一屏打开后，把界面脚本手里的字体全找出来，不靠系统字体也要有译文用到的全部字；日、韩文里不能再有衬线字体；Boss 演练五行要对齐。旧代码上英、日、韩各 2 处失败。切换主题页不查：没有入口，也没译。
- `l10n`：全部干员的图鉴技能说明没有连着两个句号；Boss 演练的赢、输、退出三个词不同，也不互相包含；「击倒：某某」拼好以后画的时候不再变，标签和「击倒」章不是同一个词；合约超时的击倒者译了。旧代码上 13 处失败。

检查：

- 译表：中文列、键和次序没变。审校表和译表比过 3,717 个值，不同 0。
- 网页版的样子：把所有字体的系统补字关掉，标题、图鉴、奖章、合约、结算和局内各页，三种外文在电脑和手机上各走一遍。界面用的字体只缺一个 📝，那是开发提示里的。奖章页、图鉴名单、合约结算另外看过图，没有方框。
- 快检（`d853aab7d`）：`l10n`、`slim`、中文和三种外文的界面冒烟失败 0。`check.py --changed` 展开成分支全量（精简版）229 项，失败 0。日、韩缺字 0 个。
- 云端全量（最后一个动代码的提交 `d853aab7d`，标签 `l10n-finish-e-1226`）：254 项，失败 0，重录的 28 份金样和仓库里的相同（只有时间、提交号、源码指纹不同）。
- 试合（`git merge-tree`，12-26 18:18）：和 main、还没合的 13 条 claude 分支各合一次，没有冲突。

最后一小轮（12-26，从 `ff74e63a4` 起），三处，依据同上。译表在 `97c47725a`，只改英文，4 行 4 格。代码和测试在 `df9a80588`。

英文两句：

- Boss 演练页第二行的默认选项，英文手机上末尾画成「…」。上一批把名称栏从 96 加宽到 116，手机上选项框里只剩 354，原来那句缩到 10 号还要 369。电脑上是 357 / 359，刚好放下，上一批只量了电脑。改成 `Any Leader · Average growth for this Boss`，手机上 16 号，341 宽。五行 41 个选项，三种外文、电脑和手机都放得下，字号都不小于 13。
- 教程卡上的「跳过演示」，英文 Skip Demo 改成 Skip Preview。同一段演示别处都写 Preview。按钮宽了一点，15 张教程卡在电脑和手机上都看过，和标题不碰。

手机上日、韩文一行里有粗有细：

- 手机的界面字体是 Medium（`ui_phone.ttf`），补字字体 `ui_fallback`、`ui_ja`、`ui_ko` 是 Bold。界面字体里有的汉字细，假名、谚文和日文独有的汉字粗。标题页「危機契約」里粗的是 機、約，结算页「探索終了」里粗的是 終。
- 规则：补字的加粗量 = 主字体的加粗量 − 0.35。普通字是 −0.35。压缩字 `UI.cond`、窄体 `UI.slim` 的主字体加粗 0.35，补字是 0。拿 29 个汉字在 15、22、32、48 号上量墨量，Bold 比 Medium 多 20%–25%，减 0.35 以后差 0–1.4%。没有下载字体。
- 只在手机换了 `ui_phone` 时这样。`settings.gd` 换字体数据的地方把 `Loc.fb_thin` 设成 −0.35，电脑上它是 0，什么都不包。
- 做法：`Loc._phone_fallbacks` 把 `ui.ttf` 后面挂的每支补字字体包一层 FontVariation。`UI.cond` 另挂原样的补字字体。FontVariation 套两层时外层的数盖掉里层，`UI._slim_of` 先拆开再按规则算，字距也照旧认得出补字字体。换语言时就地改数，页面手里的字体对象不用换。
- 英文也调。Æ、š、í 由 `ui_fallback` 画，í 的竖笔宽是字号的 147‰，界面字体的 i 是 125‰，减 0.35 以后 í 也是 125‰。
- 中文下 `ui_fallback` 不调，中文画面不变。设置页在每种语言里都会先挂 `ui_ko`，所以中文手机上语言行的「한국어」跟着变细，只有这三个字变。

手机上字形缓存占的内存（MB，`--touch --fontslim`）：

| | 原来 | 只调细 | 现在 |
|---|---|---|---|
| 日文，标题页各屏逛一遍 | 78.8 | 79.3 | 79.3 |
| 韩文，标题页各屏逛一遍 | 50.3 | 49.7 | 49.7 |
| 日文，局内 | 34.4 | 35.1 | 32.5 |
| 韩文，局内 | 27.4 | 26.4 | 26.1 |
| 日文，标题页逛完再进局 | 49.6 | 49.4 | 32.2 |
| 韩文，标题页逛完再进局 | 46.0 | 45.7 | 26.5 |

- 手机进局时 `Cfg.slim_fonts(true)` 清掉标题页用过的字号。原来只清 `ui`、`ui_fallback`、`serif` 三支，现在 `ui_ja`、`ui_ko` 一起清。
- 试过把这两支的亚像素定位也关掉：标题页 79.3 → 79.2、49.7 → 49.3，局内差别在 1 以内。省不到内存，韩文的字宽还会取整，没做。

量过和看过的：

- 排版：日、韩文手机版新旧代码各录一遍全部页面，约 18,000 张、240 万条字，逐条比。放不下、压字、出框的都没有新增。同一字体、同一字号下字宽只减不增，长句一行窄几个像素（例如 431 → 424），所以一行能多排一两个字，有些长句的断行变了。字号变大的有 186 种。变小的有 23 种，都是排法换了一档：窄体换成稍小的普通体；事件选项名和小牌从两行变成一行；选卡说明从短写变成整句。
- 小字：13 号的 選択、獲得、戦闘 看得清。标题、设置、选人、选卡、事件、结算、Boss 演练都对着旧图看过。
- 手机上小字的笔画时粗时细，新旧都有：1688×780 的窗口按 1.246 倍放大，贴图取最近的像素。同一个韩文标签在 10 个位置各画一遍，墨量的标准差 12 号是 2.3%，14 号是 4.6%，调细前后相同。没动。
- 中文：新旧代码各拍 307 张逐像素比，298 张相同，另外 9 张是手机设置页，差别都在「한국어」那一格里。

测试：新加 `l10n_fonts_test`，快检两项，`l10n_fonts` 跑电脑，`l10n_fonts_touch` 跑手机布局。

- 译文里每个字找到画它的字体，按上面的规则查加粗量和窄体的字距。普通字、压缩字、窄体都查，当场换一圈语言再查，清过字形缓存再查。
- 演练页五行每个选项都选一遍，缩完以后要放得下。
- 换回旧代码、旧译文，手机报 19 处（粗细 16、缓存 2、演练页 1），电脑报 2 处（缓存）。

检查：

- 译表：中文列、键和次序没变。审校表和译表比过 3,719 个值，不同 0。日、韩缺字 0 个。
- 快检（`df9a80588`）：`l10n`、`l10n_fonts`、`l10n_fonts_touch`、`slim`、中文和三种外文的界面冒烟失败 0。`check.py --changed` 展开成分支全量（精简版）231 项，失败 0。
- 云端全量（最后一个动代码的提交 `df9a80588`，标签 `l10n-finish-f-1226`）：256 项，失败 0，重录的 28 份金样和仓库里的相同（只有时间、提交号、源码指纹不同）。
- 试合（`git merge-tree`，12-26 19:27）：和 main、还没合的 13 条 claude 分支各合一次，没有冲突。

收尾（12-26，`65c3c3e0b`），依据同上，只动译文：标点和用词的小错 46 格，英 18、日 2、韩 26。

- 名字自己带引号的，外面不再套一层：`''Provocate''` → `'Provocate'`，`''결심''` → `'결심'`。结局提示里的「“深蓝”？！」三种外文都照选项按钮上的字写。韩文「최대 최대 HP」两句改成「최대 HP의 …까지」。英文 difficult to knockback → knock back，韩文 낙하지점 → 낙하 지점。审校表跟着改，和译表比过 3,735 个值，不同 0。日、韩缺字 0 个。
- 检查：本机 `l10n`、`l10n_fonts`、`l10n_fonts_touch`、`slim`、三种外文的界面冒烟失败 0。云端全量（标签 `l10n-finish-g-1226`）256 项，失败 0，重录的 28 份金样和仓库里的相同（只有时间、提交号、源码指纹不同）。12-26 20:35 和 main、还没合的 13 条 claude 分支各试合一次，没有冲突。

### 16.10 中文两处小错（12-28，从 34894a14d 起）

用户 12-28：「改完再合」。改中文 3 句，译表里按中文原文查的行跟着改键，不然外文查不到、会露出中文。

- 藏品 220「主教的研究」、242「深蓝回忆」的说明末尾露着文档编号「（docs/154）」，删掉（`game/themes/deep_sea/data/relic_effects.json` 的 `desc`）。译文早就没有编号，只改 `relics.csv` 的键和中文列。
- 指南「节点卡与结局」的「走向」那条：「与 Tab 面板」→「与属性面板」（`game/data/guide.json` pages.3.more.2）。这句电脑和手机共用，手机没有 Tab 键。三种译文也写着 Tab，一起改成界面上的叫法：Stats panel / ステータス画面 / 능력치 패널（和图鉴博士页那句、键 `属性面板` 相同）。
- 审校表（`tools/l10n/review/`）的键和译文跟着改。藏品自带 `desc` 时 `.adapt` 不显示，里面的编号没动（§16.9）。
- 看过的：指南那一页四种语言各拍一遍，电脑和手机、100% 和 110% 共 16 张，和旧文字的图对着看。页数、每页条数、行数都没变，外文没有露出中文。藏品 220、242 的说明四种语言都打印出来看过，只有中文少了编号。
- 检查：本机 16 项失败 0，有 `l10n`、`l10n_fonts`、`l10n_fonts_touch`、`card_desc`、`card_desc_fit`、`relic_impl`、`desc_values`、`slim`、中文和三种外文的界面冒烟等。云端全量（`0424d889d`，标签 `l10n-zh2-1228`）：257 项，失败 0，重录的 28 份金样和仓库里的相同（只有时间、提交号、源码指纹不同）。12-28 12:05 和 main、没合的 15 条 claude 分支各试合一次，没有冲突。

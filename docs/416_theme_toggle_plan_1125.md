# itch / Windows 包内切换主题（方案，11-25）

用户要的是：itch 与 Windows 版一个包同时带水月和萨米，玩家在游戏里点一下就能切换。Toy 照旧一个主题一个包，不加开关（docs/395 §2，`export_web --theme`）。
本文只是方案，还没改代码。现状依据：main `be8232cb0`；ThemePack / theme_save / run_reload 的实现；萨米各分支的资源量。

## 0. 结论先行

- **切换方式：重启，不做热切换。** 桌面包自己重启进程，网页 itch 版整页重载（复用手机局间重载 `core/run_reload.gd`）。玩家看到的是一段约 2–4 秒的主题过场加载页，不会看到程序关闭。
- **入口**：标题页左上角加一个主题徽记（水月水母纹 / 萨米雪松纹），点开是二选一卡片，确认后进过场。
- **存档**：设置、键位、引导、干员名册两边共用；局外成长（认知塑造、生机细胞、寻访凭证）和各主题进度按主题分开。§3 有完整列表，其中名册共用还是分开需要用户拍板。
- **包体**：萨米现有素材约 4.4 MB（原图）；配乐做齐后估计网页再加 10–15 MB、Windows 再加 25–35 MB。网页版只下载 / 解码当前主题的配乐和贴图，内存基本不涨。
- **水月零差异**：主题解析只多读一个存档键，玩法不动。

## 1. 入口与过场

- **位置**：标题页左上角加一个主题徽记（44 px，键鼠 / 手柄 / 触屏都能选中，纳入标题磁贴的二维导航 `title_menu`）。
  - 徽记图案：水月用水母纹，萨米用雪松 / 冰晶纹，两款都放在各自主题包的 `assets.badge`。
  - 只有包里有 ≥ 2 个主题时才显示，所以 Toy 包自然没有。
- **点开**：二选一卡片（复用难度页的卡片版式，docs/37）。
  - 每张卡写主题名、一行简介、本主题进度（最高难度 / 结局数），当前主题打勾。
  - 选另一个就弹确认：「切换到〈萨米的意志〉？将重新载入游戏」。
- **过场**：盖上目标主题的载入页（萨米的载入背景在 `claude/sami-loading-bg`），文字「正在前往 萨米……」。
  - 重启后的标题背景、配色（UI 主色、卡片底纹，萨米配色在 `claude/sami-ui-impl`）、配乐、载入页都按新主题的清单 `assets` 段读。
  - 前提：T-D1「标题 / 配乐 / 载入页读清单」先做完。现在标题页 `title.gd:44/52` 还是 preload 水月的 logo 和 `title_deep.gd`（docs/390 §11.1）。

## 2. 切换方式：为什么是重启

**热切换不划算**：
- 代码里有 305 个 `static var`，分布在 84 个文件里，主题数据大多在类加载时就读进来了。例如：
  - `data.gd` 的 `ENEMIES` / `THREAT` / `BOSS_TIMES` / `ENDINGS`；
  - `relic_db`、`enemy_db`、`map` 的缓存；
  - `ThemePack._id` / `_man`；
  - `art.gd` 的贴图缓存、`Sfx` 已注册的样本；
  - 配乐分层表。
- 热切换得逐个清空重建，漏一个就是「萨米局里冒出水月数据」这类隐蔽错误，测试面也很大。
- autoload（Sfx / Cfg / Pad / Cloud / MedalToast）本身问题不大，但 Sfx 的样本表和 Cfg 的主题字段都要跟着换。

**重启最干净**，而且现成的机制都有：

| 平台 | 做法 |
|---|---|
| Windows 桌面 | `Cfg.save()` → `OS.set_restart_on_exit(true, 原命令行参数)` → `get_tree().quit()`。Godot 退出后用同一个 exe 再起一个进程。约 2–3 秒（导入缓存都在 pck 里）。启动时先读存档里的 `theme.current`，直接进新主题的载入页。 |
| itch 网页 | 走 `core/run_reload.gd` 的整页重载流程：盖底色 → `Cfg.save()` → 等云存档 / IDBFS 写完 → `location.reload()`。`sessionStorage` 留 `sy_reload = {act: "theme"}`，重载后跳过「开始游戏」直接停在新主题的标题页。手机局间重载已经在用这条路，真机验过。 |
| 调试 | `--theme=<id>` 照旧优先（docs/395），测试不受存档影响。 |

**主题解析顺序**（`ThemePack.id()` 第一次调用时定，之后整局不变）：
1. 开发参数 `--theme=`；
2. `build.json` 的 `theme`（Toy 包锁死单主题）；
3. 存档 `[theme] current`。ThemePack 自己用 `ConfigFile` 读 `user://settings.cfg`，不依赖 Cfg 的加载顺序；
4. 缺省 `deep_sea`。
- 无论哪一步给出的主题，包里没有就退回 `deep_sea`（现有校验）。

## 3. 存档与局外成长

原则（docs/390 §11.2 用户定）：各主题局外成长各自独立，和分开的 Toy 作品一致。itch 一包两主题时，进度也按同样规则分开。共用的只有「玩家本人」层面的东西。

| 类别 | 字段 | 归属 |
|---|---|---|
| 设置 | 音量、画质、显示、键位、手柄、触屏布局、倍速、伤害数字、语言…… | **共用** |
| 新手引导 | onboard、onboard_seen / done、seen_tips、title_tour | **共用**（会玩了就是会玩了；萨米专属机制的提示用自己的 tip id，照样会弹） |
| 开场 / 演出 | opening_seen、seen_shows | 按主题分开（各主题开场不同） |
| 干员名册 | roster_unlocked、roster_fresh | **待用户定**（见下） |
| 寻访 | roster_tickets / spare / wish / pity / draws / seed | 跟名册走 |
| 认知塑造 | meta_shape、meta_shape_t | **按主题分开**（各主题节点树不同；用户定局外成长独立） |
| 生机细胞 | meta_earned、meta_bought | **按主题分开** |
| 主题进度（已按主题分开，docs/366） | endings_cleared、gallery_seen、seen_relics、event_log、diff_unlocked、diff_best、meta_bounty、medals、medal_best、roster_tiers | 按主题分开（现状） |
| 封面干员 | cover_character | 共用（萨米独占干员当封面时，切回水月要退回缺省，同 docs/395 的老存档兜底） |
| 主题选择 | 新键 `[theme] current` | 共用 |

**名册两种做法，要用户拍板**：
- **A. 名册共用（推荐）**：像原作一样，干员是玩家的「罗德岛」，两个主题都能带。寻访凭证跟着名册共用；萨米首通各档照常发凭证（roster_tiers 已经按主题分开）。
  - 代价：itch 玩家在萨米开局就有水月攒下的整队，比 Toy 萨米玩家（从零开始）强。
  - 难度：萨米的难度按「无认知 / 满认知」两端定（memory `difficulty`），名册大小影响不大。
- **B. 名册也按主题分开**：和两个 Toy 作品的体验完全一致，但同一名干员要在两个主题各抽一次，玩家多半会觉得重复。

**正在进行的局**：本作没有局中存档（memory `version-bump`：局中存档先不做），所以切换入口只放在标题页，局内不能切。暂停菜单不加这个入口。

**云存档**：itch 版没有 Toy 云存档。Windows 只有本地存档，不受影响。

## 4. 打包与内存

**现有资源**（各萨米分支按路径去重的原图大小，不含 .import）：
- 敌人 / Boss 帧条与特效：2.8 MB；
- 主题包 `themes/sami`（标题背景、载入页、难度页背景、UI 底纹、数据）：1.4 MB；
- 合计约 **4.4 MB**。

**还没做的**：

| 项 | 估计 | 依据 |
|---|---|---|
| 地图贴图（昧明冻土） | 2–4 MB | 水月地图量级 |
| 萨米 Boss（利刃 / 游荡者 / 意志）帧条 | 2–4 MB | Spine 直转（memory `spine-direct-ok`） |
| 萨米配乐（Suno 分层） | 网页 AAC 10–15 MB / Windows OGG 25–35 MB | 水月配乐网页 20.7 MB（memory `web-package-budget`）；萨米首发曲目少于水月 |

**包体增量**：
- Windows 包约 **+35–45 MB**；
- itch 网页约 **+20–25 MB**，其中配乐 10–15 MB 不进 pck、按需下载；
- Toy 不受影响，仍然一主题一包、≤ 50 MB。

**网页 itch 版内存**：
- 贴图走 `A.tex` 按需加载，不用的主题的贴图不会解码。代价只是 pck 下载变大，pck 增量约 +8–10 MB。
- 配乐已经出包（`web_music.externalize`），按曲目名从网络取。只要曲目表按主题读（清单 `assets.music_layers`），就只取当前主题的。
- 敌人图集要按主题分开打（现在 `enemy_pixels` 已经在主题包里），否则会把两个主题的敌人拼进同一张图集。
- 估计 WASM 堆涨幅 < 5 MB（多了一份主题清单和数据表）。

**导出**：
- itch / Windows 不传 `--theme`，带全部主题（docs/395 现状）。
- `check_release` 加一条：每个主题都有 `assets.badge` / 载入页 / 标题背景。
- `theme_only()` 只用在 Toy。

## 5. 记住选择、首次默认

- 存档 `[theme] current`：每次切换时写入，启动时由 ThemePack 读。
- **首次进入默认水月**，`current` 不存在时按 `deep_sea`：
  - 老玩家的存档都是水月的；
  - 新手引导、演示局也是按水月做的。
- 萨米解锁条件可以由用户另定（比如水月通关一次才亮起萨米徽记）。缺省两个主题都直接可选。
- 标题徽记上加一个小红点：萨米第一次出现时提示一次，记进 seen_shows。

## 6. theme_parity

- 水月路径只多读一个存档键 `[theme] current`。测试局带 `--` 参数，测试里用 `--theme=` 或缺省；建议测试局不读这个存档键，免得开发机存档里选了萨米导致 parity 跑偏。所以 theme_parity 7 局逐帧不变。
- 切换只发生在标题页，而且一律重启，不存在「切过一次后同一进程里的水月数据被污染」的路径。
- 新增回归：
  - `theme_toggle`：存档 current 读写、两主题字段互不串（扩展 `theme_save_test`）、Toy 包不显示徽记；
  - 桌面重启与网页重载各在真机 / 浏览器里手测一次。

## 7. 工作量与顺序

1. **T-D1 前置**：标题背景 / 配色 / 配乐 / 载入页读清单 `assets` 段。这一步本来就挡萨米发布（docs/390 §11.1），1.5–2 天。
2. 主题解析加存档键、切换流程（桌面重启 / 网页重载）、标题徽记和二选一卡片：1 天。
3. 存档拆分：认知塑造和生机细胞进主题段；名册按用户定的 A / B 处理；外加迁移和回归：0.5–1 天。
4. 导出与 `check_release` 补项、包体实测：0.5 天。

**等用户定**：
- 名册 A / B；
- 萨米要不要解锁条件；
- 徽记放左上角还是放在菜单里做成一个磁贴。

## 8. 实现状态（11-25 晚，分支 `claude/theme-toggle`）

用户定：名册共用（方案 A），方案通过。按协调人排的顺序做：

| 步 | 提交 | 内容 |
|---|---|---|
| T-D1 | `eb435ccdf` | 以下几处改为读主题清单：标题背景 `assets.title_bg_script`、载入页 `ui.loading_skin`、启动页 / 载入页提示与强调色 `themes/<id>/data/loading_tips.json`、致谢 `credits_extra.json`、网页加载器提示（`export_web` 注入）、配乐曲目表 `assets.music_layers`。前五项的钩子与萨米分支 `2cd3abf30` / `c0fcfb73e` / `d8a155d25` 的核心改动**逐字相同**，以后合萨米分支不冲突；萨米素材本身不在这里。 |
| 存档 | `48e67f3ed` | `ThemePack.id()` 解析顺序：开发参数 → build.json → 存档 `[theme] current` → 水月（测试局不读存档键）。`ThemeSave.FIELDS` 加认知塑造 / 生机细胞 / 开场 / 解锁演出，规则：<br>- 旧位置 `[meta]` / `[progress]` 仍写水月那一份；<br>- 认知塑造按 `meta_shape_t` 较新的一份整组合并，重置过的节点不复活；<br>- 名册、寻访凭证、设备号、封面共用。 |
| 入口 | `352786d7b`、`dd4447c49` | 标题页底部一行加「切换主题」（`dd4447c49` 从左侧列表挪下来：列表多一项会压到 Boss 演练 / 集结出发；手机横屏底栏也放得下）。能选的主题 ≥ 2 才出现：水月恒在，别的主题清单要写 `"selectable": true`；现在萨米占位包没写，所以不显示。二选一卡片浮层 `screens/theme_pick_view.gd`：主题名、最高难度、已达成结局数，当前主题标「当前主题」，选另一张出确认行。确认后 `core/theme_restart.gd`：存档写 `theme_next` → 桌面 `OS.set_restart_on_exit` + quit；网页走 `run_reload.go(node, "theme")` 整页重载，回来停在标题页。 |

**和方案的出入**：
- 入口没做成左上角徽记，做成了标题页底部一行（设置 / 操作说明 / 退出 前面）的一项。这样键鼠、手柄、触屏导航都是现成的，标题页版式也不用改。验收截图：桌面 1280×720、手机横屏 780×360（`--titleshot --themeopen --themeconfirm`，萨米临时标 selectable）。
- 网页重载时盖的底图（`rl_bg.png`）和加载器提示，还是按打包时的主题来；一包多主题时总是水月的。要按目标主题换，需要加载器在引擎起来之前先读 localStorage 里的选择，留作后续。
- 难度名「常规 / 高压 / 深潮」带水月味，萨米的难度名要另定（memory `theme-terms-no-crossover`）。卡片里暂时沿用。

**萨米接入时要做的**：在 `themes/sami/theme.json` 加 `"selectable": true`，以及 `name` / `assets` / `ui` 各段（萨米分支已有）。

extends Node2D
## 方舟幸存者 —— 对局场景（状态与调度；玩法 / 界面 / 绘制分在 run/、screens/、render/，见 docs/39）
## 敌人/掉落物/特效用数据数组管理，统一在 _draw 中以像素贴图绘制（美术像素 ×2）。
## 灯火是一个真实光源：场景整体偏暗，只有玩家周围被照亮。

const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 主题数据路径门面（docs/359 §2）
const D = preload("res://scripts/data.gd")
const TT = preload("res://scripts/core/theme_text.gd")   # 主题文案覆盖（docs/412）
const UI = preload("res://scripts/ui.gd")
const UM = preload("res://scripts/ui_motion.gd")   # 界面动效时钟与缓动（docs/62 §2.7）
const A = preload("res://scripts/art.gd")
const Telegraph = preload("res://scripts/enemies/telegraph.gd")
const RelicFx = preload("res://scripts/relic_fx.gd")
const Endings = preload("res://scripts/endings.gd")
const Touch = preload("res://scripts/touch.gd")
const Map = preload("res://scripts/world/map.gd")
const PostFx = preload("res://scripts/post_fx.gd")
const Look = preload("res://scripts/render/look.gd")   # 观感预设 render/look（角色受光封顶 / 后期曲线，scripts/render/look.gd）
const EnemyAI = preload("res://scripts/enemies/enemy_ai.gd")
const Character = preload("res://scripts/characters/character.gd")
const Squad = preload("res://scripts/characters/squad.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内按键表（动作 → 键盘 / 手柄 / 触屏，arch_review_1029 P0-2）
const Ult = preload("res://scripts/run/ult.gd")   # 终结技 / 连携技 / 连携终结技（docs/198；ult/on = 0 时为 null）
const MeleeImpact = preload("res://scripts/render/melee_impact.gd")   # 中期 Boss 击杀慢放（docs/291 §7.4）
const Doctor = preload("res://scripts/characters/doctor.gd")
const StatBlock = preload("res://scripts/core/stat_block.gd")
const StatDefs = preload("res://scripts/core/stat_defs.gd")
const Bal = preload("res://scripts/core/balance.gd")   # data/balance.json 数值旋钮（docs/27）
const RunSetup = preload("res://scripts/run/run_setup.gd")   # 开局：难度、批跑 / 测试参数（docs/126 C1）
const RunEnd = preload("res://scripts/run/run_end.gd")   # 局终：局外结算
const PerfReport = preload("res://scripts/core/perf_report.gd")
const CrashBox = preload("res://scripts/core/crash_box.gd")
const RunReload = preload("res://scripts/core/run_reload.gd")
var pause_fonts = preload("res://scripts/core/pause_fonts.gd").new()   # 手机网页暂停时清字形缓存 + 分帧补回（docs/50 §47）
## 各子系统 / 界面模块（combat、world、hud、vfx、spawner……）不在这里 preload，在成员初始化时 load(...).new(self)：
## 它们都 preload 本脚本（g 带类型），本脚本再 preload 它们就成一圈 39 个脚本、约 1.5 MB 源码，读 game.gd 时整圈一次编译，
## 网页 wasm 堆的编译临时内存叠在一起把容量撑到 286 MB（只涨不缩）。拆开后各自只编译自己（docs/50 §51）。
## 出发时 title_base.game_pre 按 data/boot_game_order.json 叶子在前先逐个读好（tools/gen_boot_order.py 扫这里的 load(...).new(self)）
const DEATH_T := 3.8   # 倒下到结算的退场时长（原 hud.gd；10-28 退场演出 docs/62 §3.21c：1.7 → 2.4；11-05 用户「慢动作和时间可以拉长一点」→ 3.8）
const DEATH_LAMP_T := 1.6   # 退场时灯圈收拢时长（原 hud.gd）
const RunStatsScreen = preload("res://scripts/screens/run_stats_screen.gd")
const HeadhuntScreen = preload("res://scripts/screens/headhunt.gd")
const Roster = preload("res://scripts/core/roster.gd")
const Meta = preload("res://scripts/core/meta.gd")
const EliteMoment = preload("res://scripts/run/elite_moment.gd")   # 精英化时刻演出（docs/249 §2，growth/elite_show）
const BuildGuide = preload("res://scripts/run/build_guide.gd")
const PlayClock = preload("res://scripts/run/play_clock.gd")
const BossBench = preload("res://scripts/run/boss_bench.gd")
## 伤害描述符：每次造成伤害前用 _hit(src) 设置，_damage 与藏品规则只读它，不认角色。
##   src      来源名（统计与显示）        emitter  operator / summon / support / relic
##   origin   core / talent / skill / route / support / relic
##   range    近战 / 远程                 kind     物理 / 法术 / 真实（真实不吃任何倍率与防御）
##   tags     basic empowered follow_up skill aftershock area projectile beam pierce ricochet entity control dot detonation execute
## 这里只放共享来源（支援 / 藏品 / 真实）；角色专属来源由 data/characters/<id>.json 的 hit_sources 合并进来。
const HIT_BASE := {
	"援护": {"emitter": "support", "origin": "support", "range": "远程", "kind": "物理", "tags": ["projectile"]},
	"法术援护": {"emitter": "support", "origin": "support", "range": "远程", "kind": "法术", "tags": ["projectile", "area"]},
	"藏品": {"emitter": "relic", "origin": "relic", "range": "远程", "kind": "法术", "tags": ["dot"]},
	"地雷": {"emitter": "relic", "origin": "relic", "range": "远程", "kind": "物理", "tags": ["area", "detonation"]},
	"轰隆隆": {"emitter": "relic", "origin": "relic", "range": "远程", "kind": "物理", "tags": ["area", "detonation"]},   # 支援轰隆隆（211）自爆；11-05 前与地雷共用「地雷」
	"真实": {"emitter": "operator", "origin": "relic", "range": "近战", "kind": "真实", "tags": ["execute"]},
	"岁怒": {"emitter": "relic", "origin": "relic", "range": "远程", "kind": "法术", "tags": ["area"]},
	"净尘": {"emitter": "relic", "origin": "relic", "range": "远程", "kind": "法术", "tags": ["area", "dot"]},
	"食腐": {"emitter": "relic", "origin": "relic", "range": "远程", "kind": "法术", "tags": ["area"]},
}

## 贴图名单 / 特效帧数 / V6 帧条表在 art.gd（纯数据；10-15 从这里搬去，docs/101 S5、docs/55 §6 ①）。
## 这里留同名别名，g.V6_FRAMES / Game.FXF / Game.BASE_TEX 等引用照旧
const BASE_TEX = A.BASE_TEX
const ENEMY_SUFFIXES = A.ENEMY_SUFFIXES
const FXF = A.FXF
const V6_FRAMES = A.V6_FRAMES

enum S { PLAY, CHOICE, PAUSE, DEAD, WIN, SHOP, SHOW, STATS, INTRO, OPENING }

const PX := 2.0                 # 1 个美术像素 = 2 个世界像素
const MERCHANT_TIMES := [120.0, 300.0, 480.0]   # 每次都在 Boss（3:30 / 7:00 / 10:00）之前

var ishar = ThemePack.make_module(self, "ishar")   # 伊莎玛拉遭遇（主题模块 themes/deep_sea/mod/ishar_encounter.gd，docs/368 §3）；没有的主题为 null
var duck = ThemePack.make_module(self, "duck")   # 鸭爵（稀有敌人，docs/216 §11；主题模块 themes/deep_sea/mod/duck_lord.gd）；没有的主题为 null
var trial:   # 用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_trial == null:
			_lz_trial = load("res://scripts/run/boss_trial.gd").new(self)
		return _lz_trial
var _lz_trial
var bench = BossBench.new(self)   # Boss 单场测试台（--benchsnap 录制 / --bossbench 开打，docs/170；只在 --balance）
var victory:   # 用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_victory == null:
			_lz_victory = load("res://scripts/run/victory_flow.gd").new(self)
		return _lz_victory
var _lz_victory
var defeat_outro:   # 失败退场演出（docs/62 §3.21c）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_defeat_outro == null:
			_lz_defeat_outro = load("res://scripts/run/defeat_outro.gd").new(self)
		return _lz_defeat_outro
var _lz_defeat_outro
var vis_t := 0.0   # 只给画面用的时钟偏移：失败慢放里敌人走路帧照常走（g.t 已停）；平时恒为 0
var speed_btn := Rect2()
var state: int = S.PLAY
## 自动测试 / 平衡机器人（docs/29、docs/36）。只在开发版加载（11-06 docs/285：正式包不静态引用 autotest.gd，网页包可以把它和
## 它预载的 outwin_probe / ak_mock 一起排除）；正式包 Cfg.dev_args() 恒空、mode 恒为 PLAY，下面各调用点都在 mode != PLAY 之后
var autotest_sys = load("res://scripts/run/autotest.gd").new(self) if OS.is_debug_build() else null
var demo_sys:   # 图鉴攻击演示 / 精英化演出（gallery.gd 把 game.tscn 以 demo_op 模式放进 SubViewport）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_demo_sys == null:
			_lz_demo_sys = load("res://scripts/run/demo.gd").new(self)
		return _lz_demo_sys
var _lz_demo_sys
var spawner = load("res://scripts/run/spawner.gd").new(self)   # 刷怪
var cfoe = load("res://scripts/run/contract_foes.gd").new(self)   # 危机合约敌招：猎杀小队 / 狙击压制（docs/425 §14.9 N6 / N7；旋钮缺省 0 = 不动）
var shop_sys = load("res://scripts/run/shop.gd").new(self)   # 商人与商店（逻辑）
var web_focus = preload("res://scripts/web_focus.gd").new()   # 失焦保护（docs/317）：清按住状态、网页版自动暂停、回来把焦点还给画布
var web_fs = preload("res://scripts/web_fs.gd").new()   # 网页版全屏与 Esc（docs/299）：退出全屏当暂停、P 键暂停、暂停菜单「返回全屏」；只在网页版桌面生效
var mech_by_id: Dictionary = ThemePack.make_mechanics(self)   # 主题机制 {id: 实例}，清单 mechanics 段的顺序（docs/364；scripts/core/theme_mechanic.gd）
var mechs: Array = mech_by_id.values()   # 挂钩点按这个顺序逐个调
## 本主题有没有灯火机制（docs/391 T-R1）。没有时 g.lamp 钉在 LAMP_NEUTRAL：三十多处干员 / 藏品 / 事件直接加减 g.lamp、读档位（≥70 通明 / <30 昏暗 / ≤0 熄灭），
## 50 落在中间档，这些效果都不触发；加减写进来也会被 setter 拉回 50。灯光判定半径 lamp_r() 按满灯、灯光增伤不生效（combat.gd）
const LAMP_NEUTRAL := 50.0
var has_lamp: bool = mech_by_id.has("lamp")
## 主题的敌人行为挂钩（萨米 themes/sami/mech/mech_foes.gd，docs/392 §13）：清单里 id 为 foes 的机制；水月没有 = null，各挂钩点都先判空
var foe = mech_by_id.get("foes")
var beacon_sys = mech_by_id.get("beacon")  # 引航灯标（主题机制 themes/deep_sea/mech/mech_beacon.gd，docs/49d §13.5 C、docs/364）；没有灯标的主题为 null
var weapons_sys = load("res://scripts/run/weapons.gd").new(self)   # 子弹与支援装置
var pickups = load("res://scripts/run/pickups.gd").new(self)   # 掉落与拾取
var progression = load("res://scripts/run/progression.gd").new(self)   # 升级与藏品发放（逻辑）
var guide: BuildGuide = BuildGuide.new(self)   # 构筑引导：保底与加权规则（run/build_guide.gd）
var music_dir = load("res://scripts/run/music_director.gd").new(self)   # 局内配乐调度
var enemies_sys = load("res://scripts/run/enemies.gd").new(self)   # 敌人的逐帧更新
var combat = load("res://scripts/run/combat.gd").new(self)   # 战斗结算
var arena = load("res://scripts/run/arena.gd").new(self)   # 最终 Boss 场地（通用，docs/364 §7）：冻结 / 插值 / 约束 / 禁生成
var afflict = load("res://scripts/run/afflict.gd").new(self)   # 负面状态门面（神经损伤 / 侵蚀 / 创口，run/afflict.gd）
var vfx = load("res://scripts/render/vfx.gd").new(self)   # 特效与提示
var intro_screen:   # 界面 · 开场与教程；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_intro_screen == null:
			_lz_intro_screen = load("res://scripts/screens/intro.gd").new(self)
		return _lz_intro_screen
var _lz_intro_screen
var onboard = load("res://scripts/screens/onboard.gd").new(self)   # 新手引导：问一次 + 两条线的提示卡与实时小演示（docs/219）
var tour = load("res://scripts/screens/tour.gd").new(self)   # 界面 · 首局聚光框引导 + 到点小提示（取代开局自动弹出的翻页指南）
var boss_intro:   # 界面 · Boss 登场 / 击破演出（纯覆盖层，不影响模拟；用户 10-10）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_boss_intro == null:
			_lz_boss_intro = load("res://scripts/screens/boss_intro.gd").new(self)
		return _lz_boss_intro
var _lz_boss_intro
var show_screen:   # 界面 · 精英化 / 解锁演出（state SHOW）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_show_screen == null:
			_lz_show_screen = load("res://scripts/screens/elite_show.gd").new(self)
		return _lz_show_screen
var _lz_show_screen
var elite_moment = EliteMoment.new(self)   # 精英化时刻：定格 + 横幅 + 爆亮 + 常驻脚下光池（docs/249 §2；开关关时不入队，什么都不做）
var stats_screen:   # 界面 · 属性面板（Tab，state STATS）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_stats_screen == null:
			_lz_stats_screen = load("res://scripts/screens/stats_panel.gd").new(self)
		return _lz_stats_screen
var _lz_stats_screen
var settlement = preload("res://scripts/screens/settlement_screen.gd").new(self)
var result_screen:   # 界面 · 结算（state DEAD / WIN）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_result_screen == null:
			_lz_result_screen = load("res://scripts/screens/result.gd").new(self)
		return _lz_result_screen
var _lz_result_screen
var run_stats = RunStatsScreen.new(self)   # 界面 · 作战记录（结算上的「作战记录」按钮 / Tab 打开，docs/77）
var run_log:   # 界面 · 对局记录（结算「对局记录」，对内包；点一局进它的作战记录）；用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_run_log == null:
			_lz_run_log = load("res://scripts/screens/run_log_screen.gd").new(self)
		return _lz_run_log
var _lz_run_log
var headhunt = HeadhuntScreen.new(self)   # 界面 · 寻访（结算上有待用的券时盖在上面，docs/109 §12）
var roster_new := {}                       # 本局结算发的券（Roster.on_run_end）
var meta_cells := 0                        # 本局带入的认知塑造（已点生机细胞数，core/meta.gd）
var meta_once_heal: Array = []             # 「为了生存」：[生命比例阈值, 回复比例]，用掉后清空
var meta_start_relic := 0                  # 「物由心生」：开局从 n 件基础藏品中选 1（触发后清 0）
var meta_result := {}                      # 本局结算的生机细胞（Meta.on_run_end；结算面板显示）
var meta_basic_pick := false               # 正在开「物由心生」的三选一：藏品池只出基础稀有度
var panel_ui = load("res://scripts/screens/choice_panel.gd").new(self)   # 界面 · 弹窗面板与选卡（state CHOICE）
var shop_ui = load("res://scripts/screens/shop_screen.gd").new(self)   # 界面 · 商店（state SHOP）
var hud_view = load("res://scripts/screens/hud.gd").new(self)   # 界面 · 局内 HUD（hud 画布节点的 draw 信号）
var world = load("res://scripts/render/world.gd").new(self)   # 世界绘制（2.5D）
var telemetry = load("res://scripts/run/telemetry.gd").new(self)   # 局内数据记录（docs/40）
var perf_context := preload("res://scripts/core/perf_context.gd").new()
var auto_play = null   # 无敌测试包自动模式（run/auto_play.gd，网址 auto=1）：机器人玩到结算，对局仍是 Mode.PLAY
var perf_rep = PerfReport.new(self)   # 性能报告（core/perf_report.gd；设置 → 画面 → 性能报告）
var rng := RandomNumberGenerator.new()
var t := 0.0

# ---------- 玩家 ----------
var ppos := Vector2.ZERO
var facing := 1.0
var rej_slow := 1.0         # 排异·深海幻境：幻境内自己也减速
var moving := false
var hp := 100.0
var max_hp := 100.0
var speed := 150.0
var pickup := 70.0
var armor := 0.0
var regen := 0.0
var dmg_mult := 1.0
var lamp_decay := 1.0
var xp_mult := 1.0
var oil_mult := 1.0
var dodge := 0.0
var invuln := 0.0
var panel_grace_until := -1.0   # 低频面板关闭后的保护截止时刻（g.t）：combat.panel_grace 写，world 画脚下淡金环
var invuln_move_until := -1.0   # 纯画面：技能位移给的短暂无敌截止时刻（g.t）；这段无敌不闪烁（world.gd，10-21 推进之王跃空锤「虚化」）
var hurt_flash := 0.0
var walk_t := 0.0
# ---- 角色动画手感（程序叠加在帧动画之上）
var p_sq := Vector2.ONE          # 当前挤压/拉伸
var p_lean := 0.0                # 前倾角
var p_off := Vector2.ZERO        # 受击后坐 / 开场位移
var swing_face := 0.0
var level := 1
var xp := 0.0
var xp_need := 8.0
var kills := 0
var lamp: float = 100.0 if has_lamp else LAMP_NEUTRAL:
	set(v):
		lamp = v if has_lamp else LAMP_NEUTRAL

# ---------- 水月：伞击 / 天赋 / 技能 ----------
var growth := {}                 # 成长项 id -> 已选次数
var lv_times: Array = []         # 每次升级的时间点（秒），--balance 输出用（docs/23 §8）
# ---- 藏品驱动的通用倍率（scripts/relic_fx.gd 写入）
var ally_mult := 1.0             # 援护伤害
var arts_mult := 1.0             # 法术伤害（触手 / 技能 / 术师 / 辅助）
var enemy_dmg_mult := 1.0
var enemy_hp_mult := 1.0
var enemy_cd_mult := 1.0         # 敌人远程攻击间隔倍率（<1 更快）
var low_hp_bonus := 0.0          # 生命低于 50% 的敌人受伤加成
var weak_bonus := 0.0            # 弱点伤害额外加成（基础 +50%）
var regen_pct := 0.0             # 每秒回复最大生命百分比
var control_mult := 1.0          # 晕眩 / 减速持续时间倍率
var shop_price_mult := 1.0
var dmg_taken_mult := 1.0
var melee_mult := 1.0            # 近战伤害
var ranged_mult := 1.0           # 远程伤害
var phys_mult := 1.0             # 物理伤害
var arts_res := 0.0              # 法术抗性（受到的法术伤害 -x%）
var dodge_phys := 0.0            # 物理闪避（额外）
var dodge_arts := 0.0            # 法术闪避（额外）
var followup_mult := 1.0         # 追击与召唤物伤害（docs/35）
var heal_mult := 1.0             # 主控干员受到的回复效果
var phys_taken_mult := 1.0       # 队长受到的物理伤害倍率（生存卡「硬化」，docs/83）
var corrode_taken_mult := 1.0    # 受到的侵蚀
var nerve_taken_mult := 1.0      # 神经损伤累积
# ---- docs/57 新接的属性（原先只在 stat_defs 里有定义、没人读）
var boss_mult := 1.0             # 对 Boss 伤害
var elite_mult := 1.0            # 对精英伤害（认知塑造「攻击性」）
var lamp_loss_mult := 1.0        # 受击 / 黑潮 / 吞噬的灯火流失
var enemy_speed_mult := 1.0      # 非 Boss 敌人移速
var enemy_kb_mult := 1.0         # 非 Boss 敌人受到的击退
var enemy_ranged_cd_mult := 1.0  # 远程杂兵开火间隔
var elite_taken_mult := 1.0      # 精英来源对主控的伤害
var in_type: Array = ["近战", "物理"]   # 当前受到的伤害类型（受击前设置）
var dmg_type_out: Dictionary = {}     # 造成伤害按类型统计
var RL: Dictionary = {}          # 藏品表 id -> {name, cat, desc, rarity, ...}（由 relic_fx 从 data/ 读取）
var tray_cells: Array = []       # 藏品栏格子 [Rect2, id]，用于鼠标悬停提示
var stats_cells: Array = []      # Tab 面板里可悬停的格子 [Rect2, kind, id]
var stats_page := 0              # 触屏版属性面板当前页（属性 / 技能 / 编队，stats_panel.gd；桌面三栏不用）
var rfx: RefCounted = null       # 藏品效果解释器
var sp_mult := 1.0
var flash := 0.0                 # 全屏闪光
# ---------- 藏品带来的附加能力 ----------
var grip := false
var horde_log: Array = []          # 平衡测试：每次大群的统计

var relics: Array = []

# ---------- 援护干员 ----------
var weapons := {}               # 支援 id -> 等级。医疗无人机改为可选（2026-09-26 用户决定）：开局不带，升级卡池里的常规选项（docs/23 §17）
var intro_page := 0
var intro_dots: Array = []          # 指南页码点的点击区 [Rect2, page]
var intro_panel := Rect2()
var intro_btn_prev := Rect2()
var intro_btn_next := Rect2()
var intro_btn_skip := Rect2()
var intro_back := S.PLAY
var intro_t := 0.0
var shield := 0                  # 当前护盾层数
var shield_max := 0
var shield_every := 15.0
var shield_cd := 0.0
var shield_burst := false
var shield_heal := false
var shield_flash := 0.0          # 护盾受击闪光
var shield_pop := 0.0            # 新护盾生成动画
var pvel := Vector2.ZERO
## ④ 移动粘滞（开关 feel/move_sticky，缺省 0 = 关、同 seed 不变；用户 10-24 试）：队长普攻出手瞬间 feel/fire_slow_t 秒移速 −feel/fire_slow，
## 起步 / 停步按 feel/accel_t 秒线性加减速（_mv_s 是平滑后的移动向量，停步时沿原方向滑一小段）
var fire_slow_t := 0.0
var _mv_s := Vector2.ZERO
var sticky_on := false   # 对内包 / 调试版 F8 临时切换（不存档），给用户开 / 关对比试手感
var frame_n := 0
var lobs: Array = []             # 敌方抛射物 {from, to, t, dur, r, dmg}
var drones: Array = []           # 医疗无人机 {pos, cd, ang, beam, face}
var bullets: Array = []

# ---------- 世界 ----------
var enemies: Array = []
var gems: Array = []
var fx: Array = []
var texts: Array = []
var grid := {}
var threat := 0                  # 威胁等级（D.THREAT 下标）
var diff := 0                # 本局难度（累计档位 0–10，D.DIFFICULTY）
var preset := 0              # 本局难度档（D.DIFF_PRESETS 下标；批跑 --tide / --tier / --diff 时为 -1，不推进解锁）
var tier := 0                # 本局潮位（0–10，D.DIFFICULTY_TIERS 下标；10-22 起由三档改为潮位阶梯，docs/109 §5）
var dmod: Dictionary = D.dmod_for_level(0)   # 本局难度修正表（D.DMOD_DEFAULT 的键）；局内难度效果一律读它
var contract_lv := -1        # 危机合约局的合约等级（core/contract.gd apply 写；-1 = 不是合约局）
var diff_new := false
var ending_new := false            # 本局首次达成该结局（结算面板显示）        # 本局通关解锁了新难度
var next_horde := Bal.v("enemy/first_horde", 75.0)   # 第一次大群（balance.json，docs/46 §1.2）
var horde_gap := 0.0          # 本次大群包围圈的缺口方向（弧度），预警箭头会留出这一侧
var horde_streams: Array = []   # 分股合围原型（docs/116 §7.2）：本次大群各股的方向（弧度），空 = 普通整圈；HUD 预警箭头只画这些方向
var horde_hunt := false      # 本次大群是「围猎型」（docs/150，10-25 围猎并进大群）：四面合拢、缺口小，HUD 只在缺口方向画一个小箭头
var horde_stream_rel: Array = []   # 各股出发时刻（与 horde_streams 对应），HUD 出发前 0.8 秒屏边预警
var show_queue: Array = []   # 解锁演出队列
var shop_refreshed := false  # 本次商人只能刷新一次
var show_t := 0.0
var show_shot := false
var horde_warn := 0.0        # 大群预警倒计时（HUD 演出）
var horde_hit := 0.0         # 大群到达后的屏幕演出
var boss = null                 # 当前显示血条的 Boss
var bosses: Array = []
var final_boss = null
var final_t0 := -1.0         # 最终 Boss 登场时刻（危机合约「限时击破」计时起点；第一次看到 final_boss 的那一帧记）
var timed_out := false       # 危机合约「限时击破」超时判负（结算击倒者写「限时击破」）
var mid_boss_down := false   # 本局已击败过中期 Boss（藏品核心延后，docs/191 §6）
var ending := "standard"
var endg: RefCounted = null        # 结局与事件箱（scripts/endings.gd）
var knight: RefCounted = null      # 猎潮的骑士同伴（themes/deep_sea/mod/knight.gd）
var touch: RefCounted = null       # 触屏操作（scripts/touch.gd）
var pick = preload("res://scripts/screens/command_pick.gd").new(self)   # 指点选目标阶段（示意原型，docs/196；缺省关）
var wheel = preload("res://scripts/screens/command_wheel.gd").new(self)   # 指挥圆盘（docs/114 §13）
var cam_fx = preload("res://scripts/run/cam_fx.gd").new(self)   # 镜头演出组合口：基础缩放 × punch()（终结技推镜；arch_review_1029 P1-1）
var tdil = preload("res://scripts/run/time_dilation.gd").new(self)   # 局内时间缩放唯一所有者（圆盘 / 终结技慢动作；arch_review_1029 P0-1）
var frost := 0.0                   # 冰霜：移速 -40%
# 小怪控制（用户 9/29，combat.gd「小怪控制」段；玩法系统的净化按这些字段清除）
var cold := 0                      # 寒霜层数：每层移速 / 攻速减益，满层冻结
var cold_t := 0.0                  # 寒霜剩余秒数（层数整体到时清零）
var cold_immune := 0.0             # 满层冻结后免疫再叠的秒数
var root_t := 0.0                  # 冻结 / 束缚：不能移动（可以攻击，冲刺挣脱）
var root_immune := 0.0             # 硬控后免疫秒数
var frozen_t := 0.0                # 萨米圈外冻结（docs/394 §8.2）：不能移动 / 攻击 / 技能 / 冲刺 / 终结技；水月恒 0
var cold_move := 1.0               # 萨米寒冷值减速（docs/394 §8.1，mech_cold 每帧写）；水月恒 1
var wound := 0                     # 侵蚀创口层数：减受治疗 + 每秒掉血
var wound_t := 0.0
var nerve_lock := 0.0             # 神经损伤满格后不再累积的秒数（combat.update_nerve）
var nerve_aura_k := 1.0            # 神经光环累积倍率（箱形恐鱼尖叫每帧设，update_nerve 读后复位）
var nerve_aura_t := 0.0           # 站在巢涌者神经光环里（按溟痕累积）
var apop := 0.0                    # 凋亡损伤量表 0–100：满了技能充能暂停 apop_t 秒（combat.add_apop）
var apop_t := 0.0                  # 技能充能暂停剩余秒数
var apop_hold := 0.0               # 距上一次累积的秒数（离开来源后回落用）
var lamp_cap := 100.0              # 灯火上限（深蓝之心后 70）
var knight_alive := false          # 猎潮的骑士在队中（结局二）
var force_boss := -1
var atk_slow := 0.0
var ebullets: Array = []
var shocks: Array = []
var warns: Array = []
var shots: RefCounted = null    # 敌方投射物池：抛物 / 敌弹 / 冲击环的推进（scripts/enemies/shot_pool.gd，docs/101 B7 ④）
var tele: RefCounted = null     # 预警服务：g.warns 登记 / 推进 / 判定 / 结算（scripts/enemies/telegraph.gd，docs/101 B2）
var bai: RefCounted = null      # Boss AI（scripts/boss_ai.gd；预警经 tele）            # Boss 招式预警 {shape, pos, ang, r, len, wid, half, t, dur, act, owner, dmg}
var mires: Array = []
var beacons: Array = []          # 引航灯标（run/beacon.gd）：{pos, lit, prog, need, lit_t, count_end, count_max, dead}
var in_mire := 0.0               # 站在溟痕里的程度（0..1，平滑过渡，用于减速与屏幕变暗）
var next_mire := 100.0           # 首次溟痕时间；开局由 map 主题覆盖
# 缩圈（黑潮）
var zone_c := Vector2.ZERO
var zone_r := 99999.0
var zone_next_c := Vector2.ZERO
var zone_next_r := 0.0
var zone_state := 0          # 0 未开始 / 1 预告 / 2 收缩 / 3 稳定
var zone_frozen := false     # 最终 Boss 场地冻结（combat.freeze_zone，docs/38 §1.7）：不再缩圈，圈边画场地描边
var zone_t := 0.0
var merchant := {}
var merchant_idx := 0
var shop_items: Array = []
var ingots := 0
var nerve := 0.0
var pstun := 0.0
var corrode_pool := 0.0
var banner := ""
var banner_t := 0.0

# ---------- 选择面板 ----------
var choices: Array = []
var choice_kind := ""
var pending_levelups := 0
var stats: RefCounted          # 属性块（core/stat_block.gd）：藏品 / 成长 / 难度的所有数值修正都加在这里，下面的旧变量只是同步出来的缓存
var _stats_ver := -1
var squad: RefCounted          # 编队（scripts/characters/squad.gd）：主控与跟随的干员们
var ult_bench = null           # --ultbench（run/ult_bench.gd，docs/198 §3.4）
var ult = null                 # 终结技框架（run/ult.gd）：balance ult/on 关时为 null，旧的响应 / 连携 / 手动技能照旧
var doctor: RefCounted         # 博士层专属逻辑（scripts/characters/doctor.gd）
var ch: RefCounted             # 开局干员（squad.ops[0]）：成长 / 精英化 / HUD 在 P2 之前仍绑定在它身上
var eai: RefCounted            # 小怪行为（scripts/enemies/enemy_ai.gd），按 data/enemies.json 的 pattern 字段分派
var map: RefCounted            # 地图（scripts/world/map.gd）：铺地 / 道具 / 景物 / 碰撞 / 氛围
var draw_off := Vector2.ZERO
var foot_anchor := {}       # 美术交付的 Boss 图以脚底为锚点 # 2.5D：绘制时的高度偏移（击退腾空等）
var fg: Node2D               # 2.5D：前景视差层
var post: CanvasLayer          # 全屏后期（辉光 / 水下滤镜 / 亮度 / 受伤红边）
var dof_layer: CanvasLayer   # 2.5D：景深 / 远景水雾
var optical                  # 光学观感原型（render/optical.gd，balance render/optical，缺省关）
var glow_next: Array = []    # 光学观感：这一帧世界绘制排进来的发光点 [位置, 边长, 颜色]（render/world._glow_pts）
var glow_cur: Array = []     # 上一帧排好的，发光层这一帧画
var glow_tex_next: Array = []   # 光学观感：这一帧排进来的发光贴图 [贴图, 目标矩形, 源矩形, 颜色]（_emit 层：溟痕、经验结晶、溟痕退散）
var glow_tex_cur: Array = []
var optical_ops_hi := false  # 光学观感：干员本体画在高清层（render/optical_ops_hi，缺省关 = 干员和怪物同在低分辨率层、按脚底 y 前后遮挡）
var optical_lo := false      # 光学观感的低分辨率世界层这一帧开着（干员本体改画在高清层）
var optical_on := false      # 光学观感这一帧开着（optical.gd 写）：world / look 据此开朝灯亮线、敌人发光点、荧光颗粒（纯画面）
var lvup_delay := 0.0     # 升级演出：延迟弹出选择面板
var lvup_show := 0.0      # 角色头顶 LEVEL UP 字样
var hud_lv_flash := 0.0   # 左上角等级闪光
var xp_flash := 0.0       # 吃到经验时经验环亮一下
var pending_chests := 0
var chest_src: Array = []   # 与 pending_chests 并行的来源队列（遥测 relic_offer / relic_take 第 4 项，docs/191）：elite / boss / squad / wish / event / meta
## 木桩表（tests/op_dummy_test，docs/79）：只由测试场景置位。为真时不刷怪（含 Boss / 溟痕 / 威胁上升）、不走事件 / 围猎 / 灯标 / 商人 / 拾取，
## 场上只有测试自己摆的目标。缺省 false，正常游戏与其他测试行为完全不变
var sandbox := false

# ---------- 节点与资源 ----------
var cam: Camera2D
var sprite: Sprite2D
var lamp_light: PointLight2D
var actor_mat: ShaderMaterial = null   # 白色保护（render/look_white_lift > 0，scripts/render/look.gd）：挂在本节点上，只作用于干员本体
var merchant_light: PointLight2D
var knight_light: PointLight2D   # 骑士入潮点临时暖光（纯画面）
var hud: Control
var panel: Control
var panel_box: HBoxContainer
var panel_col: VBoxContainer   # 事件选项条（C 版式）的竖排容器
var panel_scroll: ScrollContainer   # 套在 panel_col 外的竖向滚动区（选项放不下时滚，choice_panel）
var panel_fg: Control          # 标题、商人立绘、事件插画画在这层（压暗带之上、卡片之下）
var panel_tip: Control         # 面板最上层：截断说明的完整提示
var font: Font
var tex := {}
## 网页版（OS.has_feature("web")）推迟到首次刷出时才加载的敌人贴图名（本体 / 帧条 / 白色剪影一起），省开局内存与解码时间：
## 老手机（2–3 GB 内存）的标签页在开局就解码全部 Boss 帧条会被系统杀掉（docs/33 移动端）。桌面版永远为空（行为不变）。
## 名单：开局 WEB_EARLY_T 秒内会刷到的种类（威胁表、精英 elite_after、同伴骑士）照常预载，其余在 spawner.new_enemy 里经 ensure_enemy_tex 按需加载
var tex_deferred := {}
## 手机网页：开局没读的干员专属特效帧条（干员 id → [帧条名]），入队时 load_op_fx 补读（docs/287 §3 ①）。--lazyfx：桌面上试
var tex_lazy_fx := {}
var lazy_fx: bool = _lazy_fx_enabled()
const WEB_EARLY_T := 180.0
var panel_title_text := ""
# ---------- 打击感 ----------
var hitstop := 0.0
var shake := 0.0
var hurt_vignette := 0.0
var hurt_duck := 0.0         # 重击后配乐低通保持的剩余秒数（combat.hurt 写，music_director 读，world.update_player_feel 衰减；docs/53）
var tab_hint := 0.0          # 首次升级后再提醒一次 Tab
var _aq_us := 0             # 上一帧的真实时刻（网页帧率自动 _fps_probe 用）
var quality_note := ""       # 自动降档后的提示（hud_banners.draw_open_hints 画）
var quality_note_t := 0.0
var tab_used := false
var hp_trail := 100.0        # 血条上的「被扣掉」残影
var hp_shake := 0.0
var head_bar_t := 0.0        # 头顶血条显示时长
var red_flash := 0.0
var crit_hit := false
var fx_add: Node2D
var foe_top: Node2D   # 敌方顶层（docs/226 §1，render/foe_top）：敌弹 / 预警填充与轮廓 / 主控标记画在友方加色层 fx_add 之上，不再被友方特效改色
var wcv: CanvasItem = self   # 世界绘制当前提交到的画布：平时是 game 自己，敌方顶层那一遍是 foe_top（render/*.gd 一律画到 g.wcv）
var settings: Control
var ui_layer: CanvasLayer   # 界面层（HUD / 面板 / 设置）：触屏时整体放大 Cfg.ui_k
var support_view: Control = null   # B站 Toy「支持作者」浮层（screens/support_view.gd，结算 / 寻访页点了才建，docs/313）；开着时局内 _input 让开
var feedback_view: Control = null   # 结算「反馈」浮层（screens/feedback_view.gd，第一次点时建）；开着时局内 _input 让开
var run_wall_ms := Time.get_ticks_msec()   # 本局开始的真实时刻（反馈码的局时）
var result_btns: Array = []   # [Rect2, action]
var pause_btn := Rect2()      # 右上角暂停按钮（仅游戏中可点）
# ---- 手柄 / 键盘焦点（docs/28）：选卡 / 商店的卡片焦点、暂停与结算按钮焦点
var nav_sel := 0               # 当前焦点卡片（选卡 / 商店共用 panel_box 的下标）
var res_sel := 0               # 暂停 / 结算按钮焦点
var kb_nav := false            # 键盘方向键导航过（显示焦点而不是鼠标悬停），鼠标一动就关
var ui_skip := false            # 本状态的界面动效（暂停表盘 / 失败结算打捞）已被输入跳到终态（docs/62 §2.5）；切状态时清掉
var _skip_frame := -1            # 跳过动效那一帧：同一帧里随之而来的模拟鼠标 / 手柄注入按键一并吞掉
var state_age := 0.0           # 进入当前状态的秒数（防止手柄连按把刚弹出的选卡 / 演出直接点掉）
var _last_state := -1

# ---------- 自测 ----------
## 运行模式（docs/55 §2.6，10-10）：PLAY 正式游玩 / AUTOTEST `--autotest` 自测 / BALANCE `--balance` 批跑（含自测的一切）。
## 各处分支一律比较 mode；下面两个布尔是过渡期的只读派生（hud / vfx / world 与 tools 仍读），赋值只给演练 / 测试把模式拨回 PLAY 用
enum Mode { PLAY, AUTOTEST, BALANCE }
var mode := Mode.PLAY
var autotest: bool:
	get:
		return mode != Mode.PLAY
	set(v):
		mode = (mode if mode != Mode.PLAY else Mode.AUTOTEST) if v else Mode.PLAY
var balance: bool:
	get:
		return mode == Mode.BALANCE
	set(v):
		mode = Mode.BALANCE if v else (Mode.AUTOTEST if mode == Mode.BALANCE else mode)
var bot = null                   # --balance 机器人（docs/29）；--bot=afk|bad|normal|expert
var test_us := 0                 # 测试局累计：机器人挑走位 + 自测那一步的用时（微秒）。真人局没有这笔，帧时报告另列一份扣掉它的（docs/464 §5）
var elites_killed := 0
var dmg_log := {}
var dmg_out: Dictionary = {}     # 造成的伤害按来源统计（balance 输出）
var heal_log: Dictionary = {}    # 有效治疗按来源统计（balance 输出：无人机 / 医疗干员 / 藏品 是不是保底）
var hit_src: Dictionary = {}        # 合并后的伤害来源表（HIT_BASE + 角色 hit_sources）
var hit: Dictionary = {"src": "?", "emitter": "operator", "origin": "core", "range": "近战", "kind": "物理", "tags": []}
var dmg_tag_out: Dictionary = {}    # 造成伤害按 tag 统计（Tab 面板"本局构成"）
var dmg_src := ""
var at_frames := 0
var shot_at := [3400]
var shot_dir := "/tmp/claude-0"     # 自测截图目录（--shotdir= 覆盖，Windows 本地用）
var floor_hits := 0            # --nodeath：生命归零被托住的次数
var floor_times: Array = []

# ---------- 图鉴演示（gallery.gd 把本场景放进 SubViewport，demo_op 为要演示的干员 id）----------
# 不刷怪、不掉落、不升级、没有 HUD 与音乐；按技能分段循环，每段重置干员与右侧怪海（见 _demo_step）
var demo_enemy := ""
var enemy_demo:   # 用到时才读：不随 game.gd 整圈编译（docs/50 §51）
	get:
		if _lz_enemy_demo == null:
			_lz_enemy_demo = load("res://scripts/run/enemy_demo.gd").new(self)
		return _lz_enemy_demo
var _lz_enemy_demo
var demo_op := ""
var dbg_offer := {}              # 平衡输出：各干员深度卡被提供 / 被选中的次数
var dbg_pick := {}
var dbg_relic_offer: Array = []  # 平衡输出：藏品三选一 / 商店的候选（[t, 来源, [id...]]）
var dbg_relic_take: Array = []   # 平衡输出：获得的藏品（[t, id, 当时编队职业]）
var relic_out := 0.0             # 平衡输出：藏品直接造成的伤害（描述符 origin == relic）
var bal_maxt := 780.0            # --maxt=<秒>：平衡 / 冒烟测试提前结束（默认 780 = 终局 Boss 登场后再给 3 分钟）
var realtime := false            # --realtime（仅测试，配合 --balance --perf）：按真实帧间隔推进、不多跑模拟步，测真实游戏的帧时间
var playclock_test := false     # --playclock（仅测试，配合 --balance --realtime）：开垂直同步、按玩家局的 PlayClock 分步推进，测玩家实际帧时间（docs/50 §10）
var upd_n := 0                  # _update 调用次数（--perfdump 逐帧记模拟步数）
var perf_alt := false           # --perfab=N（仅测试）：autotest 每 N 帧轮换，同局对照两种实现（docs/50 §10）
## 2026-10-15（docs/101 S2）：下面 1–32768 这些位的旧实现都已删掉，只有 OPT_HUDB（128）的旧写法还在 HUD 里（归界面与美术）；
## 编号保留不复用，--optab / --optmask / --optold 框架照旧，给以后的对照位（如原生代码 OPT_CPP = 131072，docs/101 §4.7）用。
## 性能优化同局对照（docs/50 §11，仅测试）：--optab=N 每 N 帧在「新实现」与「旧实现」之间轮换；opt_old 是当前走旧实现的优化位（OPT_*），
## --optmask=<位> 只轮换其中几项（缺省全部）；--optold=<位> 整局固定走旧实现。正常游戏恒为 0（全走新实现）。各项新旧实现逐帧结果相同
var opt_old := 0
const OPT_HUDB := 128     # HUD 合批（docs/50 §13）：旧实现已删（docs/101 S2，10-15），位保留不再选路
const OPT_PICKB := 256    # 掉落物剩余断点合批（docs/50 §13：空中影子 / 特殊掉落的圈与光柱进三角形批、贴图成组），画面相同
## docs/50 §14 脚本热点（画面、玩法不变）：
const OPT_CV := 512       # 干员合批画布（characters/batch_canvas.gd）：圆 / 弧 / 线 / 矩形整组生成顶点（单位方向表 × 变换），无索引三角形
const OPT_ZONE := 1024    # 黑潮缩圈：圈外暗区的圆周点按方向表整组生成、一次提交；溟痕带的每段方向与溟痕块的大小 / 偏移 / 翻转按段数缓存
const OPT_SORT := 2048    # 排序实体：键进 PackedFloat64Array 原生排序（不走 sort_custom 闭包），不建每只三元数组
const OPT_EDRAW := 4096   # 敌人绘制：受光封顶逐只走轻量版、缓存路径判定的不变项记一次、词条先判再算头顶、预警 / 巢涌光环不建默认空数组
## （8192 试过「敌人模拟」：循环外取引用、无招式种类跳过 pattern、分离按距离平方粗筛——同局实测只省约 0.02 毫秒，没留，docs/50 §14）
## docs/50 §15 画面小改（用户 10-14 批准 D：几乎看不出的画面变化，玩法不变；同 seed TRACE 与 --optold 逐行相同）：
const OPT_BAND := 8192    # 黑潮溟痕带：带状三角剖分（缓存索引表）一次提交，不再 draw_polygon 当场耳切三角化
const OPT_LIGHT := 16384  # 敌人受光封顶：每帧按「到灯的距离」建一张表（整屏统一算一次），逐只只查表插值，不再逐只算衰减 / 软膝
const OPT_PCAP := 32768   # 干员粒子 / 帧条上层数量上限（render/pfx_cap）：同屏超过上限时最旧的不画（粒子照常走完寿命，不改列表）
const OPT_OPS := 65536    # 干员每帧分配（docs/101 S9）：stat 作用域键缓存、_trigs 按精英化 / 节点数缓存、_sustain 复用缓冲；玩法、画面不变
const OPT_VIS := 262144   # 世界层视野表（docs/101 B4 ①）：draw_world 开头剔除一次、影子 / 排序 / 精英登场 / 敌人预警共用；置位时各层照旧自己扫全表。画面相同
const OPT_CPP := 131072   # 原生代码对照位（docs/101 §4.7 / B8）：置位时走 GDScript 核心（enemies._motion_core 等）；原生库还没接入，现在恒走 GDScript
## docs/50 §21（10-21，网页为主基准）：
const OPT_HUDSQ := 524288   # HUD 编队栏：各干员 skill_hud() / portrait() 每帧取一次共用，每帧层不再算名字 / 精英标签；置位走旧写法（每帧取 2–3 次）。画面相同
const OPT_HUDNC := 2097152   # HUD 块缓存（docs/126 §9.2）：置位时所有 HUD 块每帧画（同 --hudnocache），供 --optab 同局轮换量缓存的净收益。画面相同
const OPT_PARA := 4194304   # 偏执狂二阶段「海嗣滴」弹：两个多边形进 TriBatch（Geometry2D 三角化后随批提交），不再每颗弹 tb_flush + 两次 draw_colored_polygon；置位走旧写法。画面相同（同一三角化）
const OPT_SKDOM := 8388608   # 浊心斯卡蒂歌域笔触弧（fx_pxplane._sk_arc，docs/287 §3 ②）：角度 cos / sin 与粗细按节拍缓存；置位走旧写法（逐点重算），同时不用 OPT_SKMESH 存好的网格，量到的差里含网格省的那部分。两边都带 OPT_SKMESH | OPT_SKARC 再比才逐位相同（--skdomtest 也要带 OPT_SKARC）
const OPT_SZAURA := 16777216   # 铃兰狐火光域（fx_pxplane_sz._put_ring，docs/449 §12）：圈平时两拍变一次，存成网格，没变的帧只平移；置位走最早的写法（逐像素 draw_rect），不是改前那版。画面相同
const OPT_PXSTEP := 33554432   # 转平面条目清理（fx_pxplane._step，docs/287 §3 ⑤）：一帧只跑一次；置位走旧写法（每名干员每层都跑）。画面相同
const OPT_WDFOG := 67108864   # 维什戴尔红色体积雾（fx_pxplane_wd，fx/wd_fog_v）：置位画 11-05 淡薄雾，供 --optab 同局轮换量雾的帧时净差。只改画面
const OPT_SKPAT := 134217728   # 浊心斯卡蒂小图案（fx_pxplane._sk_pat：鱼 / 音符 / 上浮箭头，docs/287 §3 ⑧）：逐像素矩形展开成三角形缓存、一次提交；置位走旧写法（逐个 draw_rect）。画面相同
const OPT_SDPF := 268435456   # 斯卡蒂终结技方向图集预读（run/ult_px_sd._prefetch，docs/287 §3 ⑦）：方向档稳定 3 帧才读、先放旧的；置位走旧写法（每跨一档就读）
const OPT_PXEVICT := 536870912   # 转平面帧条 60 秒没画就放（fx_pxplane._tex_evict，docs/287 §3 ⑥）；置位不放（旧写法）
const OPT_LATEFX := 1073741824   # 后期特效控制（render/late_fx，docs/293）帧时对照（docs/305）：置位时本帧 late_k = 0（同 8:00 前的画法）。只供 --optab 量净差
const OPT_LOWFX := 2147483648   # 低档颗粒（docs/312，11-07）：置位走旧低档（low_grains 0.4、子弹颗粒整层关），只供 --optab 量净差
const OPT_HITREACT := 4294967296   # 受击反应第 1 档（fx/hit_react，render/vfx.gd）帧时对照：置位时本帧按关处理（原小后坐 + 原火星）。只供 --optab 量净差（合入时与 OPT_LOWFX 撞位，改 2^32）
const OPT_DCSQ := 8589934592   # 敌人画法缓存收进受击形变 / 托起（render/world.gd _dc_ok / _dc_emit，docs/313，11-07）：置位走旧写法（这两种状态整只走原路径）。画面相同（--dccheck）
const OPT_EBPREP := 17179869184   # 敌弹绘制前整理（render/world_ebullet_draw，docs/50 §45，12-01）：单遍挑出第二版画法的弹 + 记下位置 / 缩放 / 贴图 / 弹色；置位走旧写法（四遍各自扫、逐遍重算）。画面相同
const OPT_MCHOLD := 137438953472  # 中期 Boss 弹显形期点环（render/mid_card_draw.bullets，docs/50 §45）：同一帧方向表缓存、整圈点一次进批；置位走旧写法（逐点 tb_quad）。画面相同
const OPT_BBPART := 274877906944   # Boss 弹第二版粒子（render/boss_bullet_draw._draw_parts_pk，萨米弹余烬尾焰等，docs/50 §45）：方块顶点直写本地 Packed 数组、一次进批；置位走 _draw_parts_fast（逐个 tb.quad）。画面相同
const OPT_ENMARK := 1099511627776   # docs/430 敌我区分新加的逐帧画面代码（敌方标记：敌弹深色外描边 + 白芯、预警白芯；后期队友第二档）：置位走改前画法。只供 --optab 量净差
const OPT_CUERING := 4398046511104   # 成长节点提示环（render/fx_pxplane_cue._ring，docs/443 §3）：方向表按格数缓存、同一层相邻两步吸附到同一格时只画一次；置位走旧写法（每步三格照画），同时关掉后期提示减量（late_fx_cue_cap / cue_sparks）。不透明时逐像素相同
const OPT_SKARC := 8796093022208   # 浊心斯卡蒂笔触弧（fx_pxplane_sk._sk_arc_new，docs/443 §3）：分段减半（每段约 6 美术像素，弦高 < 0.1 像素），粗细起伏按原来的角度取样；置位走原分段，也不用 OPT_SKMESH 存好的网格。画面近似
const OPT_FARAI := 17592186044416   # 屏幕外普通敌人隔帧决策（run/enemies.gd A 段，balance enemy/far_ai，docs/443 §2）：置位按关处理，供 --optab 同局量净差
const OPT_GCRACK := 35184372088832   # 地面裂纹（render/ground_crack.draw，docs/443 §3）：长满后三层几何缓存成整组三角形、每帧只填颜色；置位走旧写法（逐段画线）。几何相同、层间叠放次序近似
const OPT_NESTAURA := 70368744177664   # 巢穴光环像素环（render/world_aura_draw.draw_nest_auras → px_shape.ring_tb，docs/444）：方块写成三角形一批提交、角度表按 (seed, 段数) 缓存；置位走旧写法（逐块 draw_rect）。画面相同
const OPT_MIREMERGE := 140737488355328   # 溟痕格合并提交（world/map._mire_group_*，docs/444）：互不重叠的相邻几片溟痕的内区 / 围边各合成一次三角形提交（原来每片两次）；置位走旧写法。画面相同
const OPT_PXNAT := 281474976710656   # 逐格像素特效（docs/449）：合批画布的实心矩形在批空着时直接交引擎原生矩形、不再逐格展开成三角形；乌尔比安冲击波等大户按列合并。置位走旧写法；歌蕾蒂娅的旧写法已删（docs/449 §12.3），置位只是把同一批格子逐个画，要和改动前比用 px_ab.py --oldgame。画面相同
const OPT_STORM := 562949953421312   # 萨米风雪边界（render/world_zone_draw，docs/449）：渐变环方向 / 下标缓存、贴图层逐顶点只算一次透明度、雪粒参数预先算好。置位走旧写法。画面相同
const OPT_CUETICK := 1125899906842624   # 两处近似画法（docs/449 §3）：成长节点提示环（render/fx_pxplane_cue._ring_pat，圆心对齐 2 像素格后整圈是只跟半径有关的图案，算一次、之后平移；逐格最多差一格，三层改成分层叠）；安全区在动时圈边溟痕隔 4 像素才重算（render/world_zone_draw.draw_zone_band，停住后和逐帧重算相同）。置位走旧写法
const OPT_ULTPX := 2251799813685248   # 终结技画面（docs/449 §4，render/px_cells.gd）：逐格像素整批提交，共用的多边形 / 圆逐行填充一次进批（run/ult_draw，画面相同）；艾丽妮的收尾斩击和冲击环、水月的冲击环改成多边形 / 存好的采样环（近似）。置位走旧写法
const OPT_SKMESH := 4503599627370496   # 浊心斯卡蒂的圈（docs/449 §11，render/fx_pxplane_sk）：歌域、声浪、余音、潮涌、旋涡的形状算一次存成网格，之后只平移 / 旋转交给引擎；红光柱、水柱同色格子合成一块，音符亮点的位置只算一次。断口花样从 23–97 种里挑改成 8 种里挑，歌域边线最多差一个美术像素，其余画面相同。置位走旧写法
const OPT_LGCELL := 9007199254740992   # 逻各斯的彗星、扇形咒域、咒文（docs/449 §12，render/fx_pxplane_lg）：彗星截面每拍算一次、所有彗星共用，扇形边线和咒文存成网格，格子成批交引擎；置位走旧写法（逐格重算、逐格提交）。画面相同
const OPT_ART451 := 72057594037927936   # 美术体检样张（docs/451）：海床小景物 / 影子 / 世界里的字 / 屏外指示 / 特效统一 / 步子几个旋钮共用一位，置位按关处理，只供 --optab 同局量代价（一次只开一个旋钮）
const OPT_TOUCHB := 1048576  # 触屏按钮（touch.gd draw_hud）：圆 / 弧 / 线进 TriBatch、图标与字随后成组画；置位走旧写法（逐个 draw_*）。画面相同（按钮互不重叠时）
var bal_dt := 0.066             # --dt=<秒>（仅 --balance）：批跑每帧步长，缺省 0.066（9/30 起所有难度校准 / 云端基线的口径）；按位移判定的改动可用 --dt=0.016667 抽查（docs/36 §8.2）
var placebo_n := 0              # --placebo=N（仅测试）：开局多抽 N 次主 rng——机制不变、换一份随机实现，判「改动」还是「这组 seed 的运气」（docs/36 §8.2）
var rt_from := -1.0              # --rtfrom=<秒>（仅测试，配合 --realtime）：游戏时间到这一秒前按批跑步长快进，之后切成真实步长（量后期帧时间时省掉前面几分钟）
var prof_on := false             # --prof：模拟步分段计时，结果随 BALANCE 行输出（docs/36）
var prof := {}                   # 段名 -> 累计微秒
var _prof_t := 0
var trace_every := 0.0           # --trace=<秒>：每隔几秒打印一行状态摘要（排查同 seed 能否复现，docs/36）
## 视觉随机数：火花、飘字抖动等纯表现用它。对局随机数 rng 只给玩法用——表现层按真实帧率运行，
## 如果它们共用 rng，同一个 seed 在机器忙闲不同时就会跑出不同的局（2026-09-26 查明）
var vrng := RandomNumberGenerator.new()
## 按用途派生的玩法随机流（docs/101 B7 ①，10-15；rng_op 积木）：局种子 + 名字 hash 派生，同 seed 可复现；一处多抽 / 少抽只影响自己那条流，
## 原生段（EnemyCore）也不会碰到别处的序列。rng_spawn 刷怪；rng_enemy 敌人 AI、Boss 脚本、吞噬、形变；rng_drop 击杀 / 卡点 / 宝箱掉落。
## 其余玩法（暴击、闪避、藏品、选卡、变动区、地图）仍走 rng
var rng_spawn := RandomNumberGenerator.new()
var rng_enemy := RandomNumberGenerator.new()
var rng_drop := RandomNumberGenerator.new()
var rng_op := RandomNumberGenerator.new()   # 干员积木的玩法随机（docs/101 B7，干员 10-15 同意）
var rng_adv := RandomNumberGenerator.new()  # 危机合约「进阶杂兵」：抽谁换成进阶型 + 进阶型自己的行为随机（docs/425 §12.30）；不开条目时一次不抽，别的流不受影响


## 全部玩法随机流的状态（测试断言「某段代码不掷随机数」用）
func rng_states() -> Array:
	return [rng.state, rng_spawn.state, rng_enemy.state, rng_drop.state, rng_op.state]
var headless_batch := false      # --balance 且无界面：跳过所有重绘
var demo_elite := 0            # 演示时把干员直接推到这个精英化阶段（精英化演出用）
var demo_nodes := -1           # 成长节点验收（docs/202）：>= 0 时图鉴演示按这个数推成长节点（覆盖 demo_stage 的 2 / 5 / 6）；路线用 --route=<干员>:<路线>
var demo_stage := -1           # 三联对照（--compareshot）：0 = 精一前（N1 N2）/ 1 = 精二前（到 N5）/ 2 = 全部；-1 不用
var demo_basic := false        # 只普攻、不放技能（三联对照看普攻形态的成长）
var entry_voice_hold := true   # 开局编队的登场语音先不播：等第一帧局内画面画出来（开场演出则等编队着地）再放（release_entry_voices，用户 10-25）
var first_frame_ms := -1       # 第一帧局内画面画完的时刻（--loadprof 打语音相对它的时差）


## 进局接续层：对局最初几帧仍盖着载入页最后那一帧（压暗的「展开战场 100%」），画满 COVER_FRAMES 帧再撤，下面是开场演出的黑场。
## 网页第一帧之后还有一段十几秒的卡顿（10-25 实测，疑似首次用到的着色器在编译），以前这段停在一帧没盖住的战场上
const COVER_FRAMES := 4
var _cover: CanvasLayer
var _cover_n := 0

func _cover_begin() -> void:
	_cover = CanvasLayer.new()
	_cover.layer = 120
	add_child(_cover)
	var ls = preload("res://scripts/screens/loading_screen.gd").new()
	_cover.add_child(ls)
	ls.hold()
	RenderingServer.frame_post_draw.connect(_cover_tick)


func _cover_tick() -> void:
	_cover_n += 1
	if _cover_n >= COVER_FRAMES and _cover != null:
		RenderingServer.frame_post_draw.disconnect(_cover_tick)
		_cover.queue_free()
		_cover = null


## 放开开局编队的登场语音（每人一次，entry_started 自己去重）：开场演出里编队着地 / 跳过开场时，其余模式在第一帧画完后
func release_entry_voices() -> void:
	if not entry_voice_hold:
		return
	entry_voice_hold = false
	A.mark("entry_voice")
	if Cfg.dev_args().has("--loadprof"):
		print("LOADPROF_VOICE entry_voice=+%d after first_frame_drawn" % (Time.get_ticks_msec() - first_frame_ms) if first_frame_ms >= 0 else "LOADPROF_VOICE entry_voice before first_frame_drawn")
	for o in squad.ops:
		o.entry_started()


## 图鉴「演示」分帧预载的补充名单（10-21）：_ready 里 preload_tex_names 之外的小图——技能图标、特效帧条、
## 武器 / 成长图标、固定敌人的白色剪影贴图。漏了只是建局时当场读（--loadprof 下用 A.late_log 能看到）。
static func demo_warm_names() -> Array:
	var names: Array = legacy_player_names() + ["skill_s1", "skill_s2", "skill_s3"]
	names.append_array(FXF.keys())
	names.append_array(["fx_umbrella_slash", "fx_umbrella_slash_awaken", "fx_umbrella_slash_mirage"])
	names.append_array(load("res://scripts/render/vfx.gd").STRIPS)
	for pid in Doctor.PASSIVES:
		names.append("growth_" + pid)
	for c in Doctor.FILLERS:
		names.append("growth_" + str(c.id))   # 补给卡图标（灯油 / 临时协同，11-01 docs/214 A2）与成长卡同目录同前缀
	for wid in D.WEAPONS:
		names.append("weapon_" + wid)
	for n in BASE_TEX:
		if str(n).begins_with("e_"):
			names.append(str(n) + "_white")
	for cid in Character.list_ids():
		for sd in Character.def_of(cid).get("skills", []):
			if sd.get("icon", "") != "":
				names.append(sd.icon)
	return names


## 旧版主角帧条 player_*（12-02 docs/50 §49）：只是博士没有自己帧条时的兜底（world.update_player_anim 先查博士 sprites.idle），
## 博士 json 有 idle 帧条时一局里画不到，不读（手机网页常驻 1.25 MB）。--bal=render/legacy_player_tex=1 照旧全读
static func legacy_player_names() -> Array:
	var all := ["player_attack_48", "player_idle", "player_run", "player_attack", "player_hurt", "player_death"]
	if Bal.v("render/legacy_player_tex", 0.0) > 0.0:
		return all
	var dj = JSON.parse_string(FileAccess.get_file_as_string(ThemePack.path("doctor")))
	var di = dj.get("sprites", {}).get("idle", "") if dj is Dictionary else ""
	return [] if di is String and di != "" and (A.has_override(di) or A._packed_path(di + "@1x") != "") else all


## 一局开始（_ready）会固定加载的贴图名单，只看静态数据，标题页用它预热法线图（art.gd prewarm_start）。
## 覆盖 _ready 里的固定表、博士与全部干员的帧条、V6 帧、data/enemies.json 的敌人及附加帧条、地图主题的道具与前景。
## 不做法线的前缀（fx_ / proj_ / relic_ …）由 art.gd 过滤，这里不用管；漏掉的名字只是回到当场算（--loadprof 的 sync_names 能看到）
## 开局要读帧条的干员：缺省全部可招募干员；手机网页只读队长（10-26 iPhone 进局即崩，按内存止血；中途入队的由 squad.add → load_op_tex 补读）
static func _op_tex_ids() -> Array:
	if Cfg.mobile_knob("mobile_lazy_ops", 1.0):   # 11-09 全平台（不影响画面；电脑 Chrome 贴图 730 MB 的大头）：其余干员入队时补读，招募卡出现时先分帧预读（prefetch_ops）
		return [Cfg.character_id]
	return Character.list_ids()


static func preload_tex_names() -> Array:
	var names: Array = []
	names.append_array(BASE_TEX)
	names.append_array(legacy_player_names())
	var dj = JSON.parse_string(FileAccess.get_file_as_string(ThemePack.path("doctor")))
	if dj is Dictionary:
		for kind in ["idle", "run", "hurt", "death"]:
			var dn = dj.get("sprites", {}).get(kind, "")
			if dn is String and dn != "":
				names.append(dn)
	for cid in _op_tex_ids():
		var cdef: Dictionary = Character.def_of(cid)
		var csp: Dictionary = cdef.get("sprites", {})
		for kind in ["idle", "run", "attack", "skill", "hurt", "death", "move_attack"] + cdef.get("extra_sprites", []):   # move_attack：移动攻击（docs/128，character._move_swap）
			if csp.has(kind):
				names.append(csp[kind] if csp[kind] is String else csp[kind].tex)
		if csp.has("base"):
			names.append(csp.base)
		var nsa = csp.get("noshield", {}).get("art", {}) if csp.get("noshield", {}) is Dictionary else {}
		for kind in nsa:   # 星熊无盾帧条（_ready 也加载）：以前漏在名单外，开局 / 演示时当场算法线 100–230 ms 一张
			names.append(str(nsa[kind]))
	for v in V6_FRAMES:
		if v6_enemy_base(str(v)) != "":
			names.append(v)
	var etex: Array = ["e_paranoia2", "e_skad_t"]   # 伊莎玛拉变身形态（render/world.gd 原来首次画到才读：变身那一帧同步读图 + 算法线，卡 0.7–0.8 秒，docs/50 §10）
	for k in D.ENEMIES:
		var tn: String = D.ENEMIES[k].tex
		if not etex.has(tn):
			etex.append(tn)
	for n in etex:
		names.append(n)
		for suffix in ENEMY_SUFFIXES:
			names.append(n + suffix)
	var mj = JSON.parse_string(FileAccess.get_file_as_string(ThemePack.map_path(Map.resolve_id(Cfg.map_id))))
	if mj is Dictionary:
		for pr in mj.get("props", []):
			names.append(pr.tex)
		names.append_array(mj.get("big_props", {}).get("list", []))
		names.append_array(mj.get("foreground", {}).get("tex", []))
	return names


## 脚底锚点：enemies.json 写了 anchor = "foot" 的贴图（docs/94 重画的 17 种 + 共用 e_stone 的 spitter，帧条按规格脚底贴画布底边）一律脚底；
## 其余（Boss、骑士、事件 / 宝箱等）沿用原判断：美术交付的图、美术像素高度 ≥ 32（@2x 除以倍率）
func _wants_foot(n: String) -> bool:
	if tex.get(n) == null:
		return false
	for k in D.ENEMIES:
		if str(D.ENEMIES[k].get("anchor", "")) == "foot" and D.ENEMIES[k].get("tex", "") == n:
			return true
	return A.has_override(n) and A.uncropped_height(tex[n]) / A.hires_of(tex[n]) >= 32   # 原帧高（手机网页敌人帧条裁了透明边，art.gd _crop_enemy）


## 一个敌人贴图名的整套加载：本体 + 白色剪影 + 脚底锚点 + ENEMY_SUFFIXES 帧条（_death 不要剪影）。_ready 的预载与网页版按需加载共用
var _enemy_loaded := {}   # 经 _load_enemy_tex 读进来的敌人帧条本体名（手机网页释放只动这些）

func _load_enemy_tex(n: String) -> void:
	if not BASE_TEX.has(n) or MID_BOSS_EXTRA_STRIPS.has(n):
		_enemy_loaded[n] = true
	if tex.get(n) == null:
		tex[n] = A.tex(n)
		if tex[n] != null and not lazy_white:
			tex[n + "_white"] = A.white_of(tex[n])
	if _wants_foot(n):
		foot_anchor[n] = true
	for suffix in ENEMY_SUFFIXES:
		var mn: String = n + suffix
		if tex.get(mn) == null:
			tex[mn] = A.tex(mn)
			if tex[mn] != null and suffix != "_death" and not lazy_white:
				tex[mn + "_white"] = A.white_of(tex[mn])


## 本局是否给贴图生成法线图：无界面运行不画，光学观感开着时也不生成（docs/130 A4，用户 10-24 定：朝灯亮线已取代法线的立体感）。
## render/optical_normals 1 = 光学下也开（对照用）。标题页预热 / 载入页读图按同一判断（title_base._prewarm），缓存的贴图与局内一致
static func wants_normal_maps() -> bool:
	return Cfg.wants_normal_maps()   # 判断搬到 settings.gd（标题页用，不带出对局那一圈，docs/50 §29）


## 进局载入页分帧预读的贴图（title.gd → A.warm_begin）：[名字, 要白色剪影的名字]。和 _ready 读的同一批（preload_tex_names + 图鉴演示补充名单），
## 读进 A 的缓存后 _ready 直接命中，进局不再冻住一整段（10-25 实测网页 ~32 秒、桌面 ~9 秒）。网页推迟加载的敌人（Boss 等）照旧不读
static func loading_warm_lists() -> Array:
	var early: Dictionary = _web_early_enemy_tex() if OS.has_feature("web") else {}
	var skip := {}
	var whites: Array = []
	for k in D.ENEMIES:
		var tn: String = D.ENEMIES[k].tex
		if not early.is_empty() and not early.has(tn):
			skip[tn] = true
			continue
		if not whites.has(tn):
			whites.append(tn)
			for suffix in ENEMY_SUFFIXES:
				if suffix != "_death":
					whites.append(tn + suffix)
	for n in V6_FRAMES:
		var vb := v6_enemy_base(str(n))
		if str(n).begins_with("e_") and vb != "" and not skip.has(vb) and not skip.has(str(n)):
			whites.append(n)   # V6 敌人附加帧条（休眠 / 唤醒 / 狂暴）的白色剪影，_ready 的 tex_v6 段也要
	var names: Array = []
	var skip_fx := _deferred_start_fx(_lazy_fx_enabled())
	if Cfg.mobile_web() and Cfg.mobile_knob("mobile_lazy_white", 1.0):
		whites = []   # 手机网页白剪影按需建（ensure_white），载入页不预建
	for n in preload_tex_names() + ([] if Cfg.mobile_web() else demo_warm_names()):   # 手机网页不预读图鉴演示的补充名单（docs/50 §30）
		var base := str(n)
		for suffix in ENEMY_SUFFIXES:
			if base.ends_with(suffix):
				base = base.trim_suffix(suffix)
				break
		if V6_FRAMES.has(n) and base.begins_with("e_"):
			base = v6_enemy_base(str(n))   # V6 附加帧条（休眠 / 唤醒 …）按所属本体判推迟，不靠后缀表（docs/50 §46）
		if not skip.has(base) and not skip_fx.has(n):
			names.append(n)
	return [names, whites]


## 网页版开局要预载的敌人贴图名：威胁表 WEB_EARLY_T 秒内各档的池子、elite_after ≤ WEB_EARLY_T 的精英（含拟态箱）、同伴骑士（开局就在场上画）
static func _web_early_enemy_tex() -> Dictionary:
	var early := {}
	for i in D.THREAT.size():
		if float(D.THREAT[i].get("t", 0.0)) <= WEB_EARLY_T:
			for k in D.THREAT[i].get("pool", []):
				if D.ENEMIES.has(k):
					early[D.ENEMIES[k].tex] = true
			for mix in D.THREAT[i].get("horde_mix", []):
				for k in mix:
					if D.ENEMIES.has(k):
						early[D.ENEMIES[k].tex] = true
	for k in D.ENEMIES:
		var d: Dictionary = D.ENEMIES[k]
		if d.get("role", "") == "elite" and float(d.get("elite_after", 0.0)) <= WEB_EARLY_T:
			early[d.tex] = true
	if D.ENEMIES.has("knight"):
		early[D.ENEMIES.knight.tex] = true
	# 普通怪 / 精英（Boss 除外）全部预载（docs/50 §12）：帧条合计约 0.2 M 像素，开局要拼进敌人图集；推迟加载留给 Boss 的大帧条。
	# 手机网页不拼图集（docs/50 §30.3），这些也按需读，不在场的种类再释放（_enemy_evict）
	if Cfg.mobile_web() and Cfg.mobile_knob("mobile_evict", 1.0):
		return early
	var adv_on: bool = Bal.v("enemy/adv_frac", 0.0) > 0.0
	for k in D.ENEMIES:
		var dk: Dictionary = D.ENEMIES[k]
		if dk.has("adv_of") and not adv_on:
			continue   # 危机合约「进阶杂兵」的进阶型：没开条目的局用不到，不进开局图集（开了而这里还没套上合约时，首次刷出再读）
		if str(dk.get("role", "")) != "boss" and not dk.get("boss", false):
			early[dk.tex] = true
	return early


## 网页版按需加载（spawner.new_enemy 在生成字典前调用）：n 及其派生名（e_paranoia → e_paranoia2）若在推迟名单里就现在读。
## 桌面版名单为空，直接返回；不碰 g.rng，同 seed 不受影响
## 白剪影按需建、不在场就释放（10-26，手机网页；docs/50 §30.6）：受击闪白 / 轮廓光用的白剪影是本体帧条的整份拷贝，
## 原来开局给每种敌人（含全部变体帧条）都建一份，手机一局约 48 MB。现在某种怪刷出来时才建（spawner.new_enemy → ensure_white），
## 场上没有这种怪满 WHITE_KEEP 秒就把它的白剪影丢掉（g.tex 里的键也删，画白闪处按 has() 判断，场上没有就不会去画）。画面不变
var lazy_white: bool = (Cfg.mobile_web() and Cfg.mobile_knob("mobile_lazy_white", 1.0)) or Cfg.native_lean("native_lazy_white") or Cfg.dev_args().has("--evicttest")   # --evicttest：桌面上试按需建 / 释放
var _white_alive := {}    # 帧条本体名 -> 最近一次在场的 g.t
## 不在场也留着的帧条（桌面的普通怪 / 精英，run/click_warm.gd 备齐时登记）：一种连白剪影约 0.1 MB，放掉省不出内存，再刷出来却要当场重读重建、
## 卡 10–25 毫秒（docs/50 §54.19）。大张的 Boss 照旧放；内存护栏（now）也照旧全放
var keep_tex := {}
var _white_t := 0.0
const WHITE_KEEP := 20.0
const ENEMY_KEEP := 60.0
var _evict_on: bool = (Cfg.mobile_web() and Cfg.mobile_knob("mobile_evict", 1.0)) or Cfg.native_lean("native_evict") or Cfg.dev_args().has("--evicttest")
var _font_t := 0.0


## 中期 Boss 还有不按主体名拼接的动作帧条；和该敌人的白剪影、描边一起回收。
const MID_BOSS_EXTRA_STRIPS := {
	"e_path": ["e_path_slam"],
	"e_syboy": [],
	"e_syevil": ["e_syevil_feign"],
	"e_symon": ["e_symon_feign"],
	"e_symonb": ["e_symonb_feign"],
	"e_udga": [],
	"e_udgb": [],
}


## 手机网页：场上没有这种怪满 ENEMY_KEEP 秒，把它的帧条（本体 + 移动 / 攻击 / 死亡等变体 + V6 附加帧条）从贴图表和 A 缓存里拿掉，
## 记回推迟名单——再刷出来时 spawner.new_enemy → ensure_enemy_tex 重新读（会卡一下，换内存不涨；docs/50 §30.7）。
## 固定表中的中期 Boss 也可重新读入；其余固定帧条（如骑士）常驻。
func _enemy_evict(n: String) -> void:
	if not _enemy_loaded.has(n):
		return
	perf_rep.tag("释放帧条")
	_enemy_loaded.erase(n)
	if MID_BOSS_EXTRA_STRIPS.has(n):
		tex.erase(n + "@1x_portrait")
	for nm in _retired_strips(n) + [n + "_death"]:
		tex.erase(nm + "_white")
		if tex.has(nm):
			tex.erase(nm)
			A.uncache(nm)
	_drop_outlines(n)
	tex_deferred[n] = true


## 这种怪的描边贴图（world._outline_tex 由白剪影合成、整份拷贝）跟着放：原来从不释放，整局只涨（docs/319 §22）
func _drop_outlines(n: String) -> void:
	if world == null:
		return
	var names: Array = _retired_strips(n)
	for key in world._ol_cache.keys():
		var base: String = str(key).split("#")[0]
		if names.has(base):
			world._ol_cache.erase(key)

## 演示局（精英化演出）读特效帧条：正局换成压阶版后原图已经放掉（optical._fxq_drop），压阶版还在缓存里就直接用，
## 不把原图逐张重读一遍再换掉（几十张约 40 毫秒，docs/50 §53.4）
var _fxq_pre: Array = []

func _fx_tex(n: String) -> Texture2D:
	if demo_op != "" and not A.is_cached(n) and A.is_cached("optical_fx/" + n):
		_fxq_pre.append(n)
		return A.tex("optical_fx/" + n)
	return A.tex(n)


static func _lazy_fx_enabled() -> bool:
	return Cfg.mobile_knob("mobile_lazy_fx", 1.0) or Cfg.dev_args().has("--lazyfx")   # 11-09 全平台（同 _op_tex_ids）

## 载入页和进局清理各自读取当时的编队。回标题改选队长后，上局的名单应立即失效。
static func _deferred_start_fx(lazy: bool) -> Dictionary:
	var deferred := {}
	if not lazy:
		return deferred
	var leader: String = Cfg.character_id
	var ids := {}
	for a in Cfg.dev_args():
		if a.begins_with("--op="):
			leader = a.substr(5)
		elif a.begins_with("--squad="):
			for cid in a.substr(8).split(",", false):
				ids[cid] = true
	var tsq := Cfg.test_squad()
	for i in tsq.size():
		if i == 0:
			leader = tsq[0]
		else:
			ids[tsq[i]] = true
	ids[leader if Character.exists(leader) else "mizuki"] = true
	for n in V6_FRAMES:
		var owner := A.fx_owner(n)
		if owner != "" and not ids.has(owner):
			deferred[n] = true
	return deferred


## 手机网页进局（docs/319 §2）：标题页 / 图鉴 / 寻访 / 选人读进缓存、本局固定名单里没有的贴图拿掉（art.gd _outrun）。
## 首次进游戏的新手引导会开图鉴，全员动作帧条、敌人帧条、名册立绘原来整局留在缓存里（iPhone 真机开局贴图 442 vs 343 MB）。
## --bal=web/mobile_drop_outrun=0 退回；12-03 起桌面包也做（native_drop_outrun，docs/50 §52）
func _drop_outrun_tex() -> void:
	if not (Cfg.mobile_web() and Cfg.mobile_knob("mobile_drop_outrun", 1.0)) and not Cfg.native_lean("native_drop_outrun") and not Cfg.dev_args().has("--dropoutrun"):
		A.outrun_track = false
		return
	var keep := {}
	var skip_fx := _deferred_start_fx(lazy_fx)
	for n in preload_tex_names():
		if not skip_fx.has(n):
			keep[str(n)] = true
	var nd := A.drop_outrun(keep)
	if not Cfg.dev_args().is_empty():
		print("PF OUTRUN dropped=%d" % nd)


## 一名干员的帧条（待机 / 跑 / 攻击 / 技能 / 受击 / 倒下 / 移动攻击 + extra_sprites + 无盾帧条）读进 g.tex。
## 开局（tex_chars）与中途入队（choice_panel.load_op_tex）共用这一份槽表：原来入队那份少了受击 / 倒下 / 无盾条（11-09 回归 siege_ulpianus_art 抓到）
func load_op_sprites(cid: String) -> void:
	var cdef: Dictionary = Character.def_of(cid)
	var csp: Dictionary = cdef.get("sprites", {})
	for kind in ["idle", "run", "attack", "skill", "hurt", "death", "move_attack"] + cdef.get("extra_sprites", []):   # move_attack：移动攻击（docs/128，character._move_swap）
		if csp.has(kind):
			var tn: String = csp[kind] if csp[kind] is String else csp[kind].tex
			if tex.get(tn) == null:
				tex[tn] = A.tex(tn)
	var nsa = csp.get("noshield", {}).get("art", {}) if csp.get("noshield", {}) is Dictionary else {}
	for kind in nsa:   # 无盾帧条（星熊，docs/97 H 批）：缺图时为 null，走程序回退
		if tex.get(nsa[kind]) == null:
			tex[nsa[kind]] = A.tex(str(nsa[kind]))


## 招募卡出现时（choice_panel）：把候选干员的帧条 / 专属特效分帧读进贴图缓存（选卡时游戏暂停，每帧 OP_PF_BUDGET 微秒），
## 选中入队时 load_op_fx / load_op_tex 直接命中缓存，不在入队那一帧同步读一串（桌面 / 电脑网页；手机网页不预读，省内存，入队时再读）
const OP_PF_BUDGET := 4000
var _op_pf: Array = []

func prefetch_ops(ids: Array) -> void:
	var obc = _obc()   # 积木段（docs/415 §2.5）：招募卡开着时每帧读一个候选人的段，全平台；帧条照旧手机网页不预读
	for sn in obc.seg_plan(ids):
		if not obc._segs.has(sn) and not _seg_pf.has(sn):
			_seg_pf.append(sn)
	for cid in ids:
		if not _seg_pf.has("px:" + str(cid)):
			_seg_pf.append("px:" + str(cid))   # 各人的转平面文件（docs/415 第 4 步）
	if Cfg.mobile_web():
		return
	for cid in ids:
		var c := str(cid)
		for n in tex_lazy_fx.get(c, []):
			if not _op_pf.has(n):
				_op_pf.append(n)
		var csp: Dictionary = Character.def_of(c).get("sprites", {})
		for kind in ["idle", "run", "attack", "skill", "hurt", "death", "move_attack"]:
			if csp.has(kind):
				var tn: String = csp[kind] if csp[kind] is String else str(csp[kind].get("tex", ""))
				if tn != "" and not _op_pf.has(tn):
					_op_pf.append(tn)


## 招募候选的积木段（docs/415 §2.5）：面板开着（CHOICE）时每帧读一个；面板一关就停（不落在战斗帧），
## 并放掉这一轮候选预读新读进来、但编队里没人用的段（选中的人已由 squad.add → seg_warm 补齐）
var _seg_pf: Array = []
var _seg_pf_new: Array = []
var _obc_ref = null

func _obc():
	if _obc_ref == null:
		_obc_ref = load("res://scripts/characters/blocks/ob_core.gd")
	return _obc_ref


var _seg_got: Array = []   # 后台读好、还没登记的脚本：拿着引用免得被放掉
var _seg_asked := {}
var _seg_req := ""   # 正在后台线程里编译的段（桌面，12-28）：原来在招募卡上每帧当场编译一段，一段 30–80 毫秒，卡片弹出来那一下连着卡几帧

func _seg_pf_step() -> void:
	if _seg_req != "":
		var st := ResourceLoader.load_threaded_get_status(_seg_req)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var rs = ResourceLoader.load_threaded_get(_seg_req) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		var rn := StringName(_seg_req.get_file().get_basename())
		var is_seg: bool = _seg_req.begins_with(_obc()._SEG_DIR)
		_seg_req = ""
		if rs != null and state == S.CHOICE:
			if not is_seg:
				_seg_got.append(rs)
			elif not _obc()._segs.has(rn):
				_obc()._segs[rn] = rs
				_seg_pf_new.append(rn)
	if state == S.CHOICE:
		if not _seg_pf.is_empty():
			var sn = _seg_pf.pop_front()
			var obc = _obc()
			if ClickWarm.threads():
				var is_px: bool = sn is String and sn.begins_with("px:")
				for sp in (load("res://scripts/render/fx_pxplane.gd").px_paths(sn.substr(3)) if is_px else ([] if obc._segs.has(sn) else [obc._SEG_DIR + str(sn) + ".gd"])):
					if not _seg_asked.has(sp) and ResourceLoader.exists(sp) and ResourceLoader.load_threaded_request(sp) == OK:
						_seg_asked[sp] = true
						_seg_req = sp
						if is_px:   # 她的几个文件都读好了，再轮到下面的 px_warm 登记
							_seg_pf.push_front(sn)
						return
				if not is_px:
					return
			if sn is String and sn.begins_with("px:"):
				load("res://scripts/render/fx_pxplane.gd").px_warm([sn.substr(3)])
				_seg_pf_new.append(sn)
			elif not obc._segs.has(sn):
				obc._S(sn)
				_seg_pf_new.append(sn)
		return
	_seg_pf.clear()
	_seg_got.clear()
	_seg_asked.clear()
	if _seg_pf_new.is_empty():
		return
	var obc = _obc()
	var keep := {}
	for sn in obc.seg_plan(squad.ops.map(func(o): return str(o.id))):
		keep[sn] = true
	var pxk := {}
	for o in squad.ops:
		pxk[str(o.id)] = true
	for sn in _seg_pf_new:
		if sn is String and sn.begins_with("px:"):
			continue
		if not keep.has(sn):
			obc._segs.erase(sn)
	_seg_pf_new.clear()
	load("res://scripts/render/fx_pxplane.gd").px_release(pxk)


## 精英化演出左边那一小局要用的特效帧条（正局的已换成光学压阶版、原图放掉了）：选卡里有精英化那张时先分帧读好，
## 不等选下去那一帧一口气读四五十张（12-28，docs/50 §53.3）。只在桌面
func prefetch_show(opts: Array) -> void:
	if not ClickWarm.threads() or mode != Mode.PLAY:
		return
	for o in opts:
		if str(o.get("kind", "")) != "prog":
			continue
		var op = squad.get_op(str(o.get("op", "")))
		if op == null or op.next_node().get("type", "") != "elite":
			continue
		var own := {}
		for m in squad.ops:
			own[str(m.id)] = true
		for n in FXF.keys() + V6_FRAMES.keys():
			var ow: String = A.fx_owner(str(n))
			if not str(n).begins_with("e_") and (ow == "" or own.has(ow)) and not A._cache.has(n) and not _op_pf.has(n):
				_op_pf.append(n)
		return


## 点一下就要用的脚本 / 干员资料在后台备好（run/click_warm.gd，docs/50 §53.3）；备好就不再跑
const ClickWarm = preload("res://scripts/run/click_warm.gd")
var _warm = null
var _warm_done := false

func _warm_step() -> void:
	if _warm == null:
		_warm_done = not ClickWarm.wanted(self)
		if not _warm_done:
			_warm = ClickWarm.new(self)
	else:
		_warm_done = _warm.tick()


func _op_pf_step() -> void:
	if not _warm_done:
		_warm_step()
	_seg_pf_step()
	if _op_pf.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not _op_pf.is_empty() and Time.get_ticks_usec() - t0 < OP_PF_BUDGET:
		A.tex(str(_op_pf.pop_front()))


## 中途入队的干员：补读开局跳过的专属特效帧条；光学压阶（optical._fxq_step）名单已建好时把它们接到名单末尾，照常换压阶版
func load_op_fx(cid: String) -> void:
	var ns: Array = tex_lazy_fx.get(cid, [])
	if ns.is_empty():
		return
	tex_lazy_fx.erase(cid)
	var t0 := Time.get_ticks_msec()
	for n in ns:
		if tex.get(n) == null:
			tex[n] = A.tex(n)
	if optical != null and not optical._fxq_names.is_empty():
		optical._fxq_names.append_array(ns)
	perf_rep.tag("读帧条")
	if not Cfg.dev_args().is_empty():
		print("PF FXLAZY t=%.1f %s n=%d ms=%d" % [t, cid, ns.size(), Time.get_ticks_msec() - t0])


## 手机网页分帧预读（spawner.PF_LEAD：Boss 登场前 10 秒）：队列里一项一张贴图，每帧最多 PF_BUDGET 微秒（至少一项）。
## 读帧条项读完才把这种怪从推迟名单拿掉；期间真的刷出来了，ensure_enemy_tex 照旧当场补读剩下的。白剪影先建变体、最后建本体
## （ensure_white 只看本体有没有白剪影）
const PF_BUDGET := 3000
## 除了帧条还要提前读的图：怪的贴图名 → 路径（读进来留着，画的那边 load 时直接拿到）
const PF_RES := {"e_syevil": "res://themes/deep_sea/fx/tide/canon.png", "e_symon": "res://themes/deep_sea/fx/tide/canon.png", "e_symonb": "res://themes/deep_sea/fx/tide/canon.png", "e_syboy": "res://themes/deep_sea/fx/path/canon.png", "e_udga": "res://themes/deep_sea/fx/saint/canon.png", "e_udgb": "res://themes/deep_sea/fx/saint/canon.png", "e_izu": "res://themes/deep_sea/fx/izumik/canon.png", "e_paranoia": "res://themes/deep_sea/fx/paranoia/canon.png", "e_donq": "res://themes/deep_sea/fx/knight/canon.png", "e_skad": "res://themes/deep_sea/fx/ishar/canon.png", "e_sami_will": "res://themes/sami/fx/will/canon.png", "e_sami_cresson": "res://themes/sami/fx/cresson/canon.png",
	"e_sami_lead": "res://themes/sami/fx/lead/canon.png",
	"e_sami_vine": "res://themes/sami/fx/vine/canon.png", "e_sami_vine2": "res://themes/sami/fx/vine/canon.png",
	"e_sami_shaman": "res://themes/sami/fx/shaman/canon.png", "e_sami_shaman2": "res://themes/sami/fx/shaman/canon.png"}
var _pf_q: Array = []
var _pf_res := {}

func prefetch_enemy(n: String, white_from := 0.0) -> void:
	var ks: Array = []
	for k in tex_deferred:
		if _enemy_strip_of(k, n):
			ks.append(k)
	for k in ks:
		for nm in [k] + Array(ENEMY_SUFFIXES).map(func(sf): return k + sf):
			_pf_q.append(["tex", nm])
		_pf_q.append(["done", k])
	if world.BossPose.on():   # 出招专用帧条（凝视、歌唱……后缀表里没有）：连白剪影一起提前读，不等起手那一帧现读（docs/452 §3）
		for tb in world.BossPose.STRIP:
			if _enemy_strip_of(tb, n):
				for v in world.BossPose.STRIP[tb].values():
					_pf_q.append(["strip", tb + "_" + str(v[0] if v is Array else v)])
	var n2: String = {"e_donq": "e_donq_ride", "e_skad": "e_skad_t"}.get(n, "")
	if n2 != "" and not _enemy_loaded.has(n2):   # 最后的骑士重生后骑马、伊莎玛拉变身后的那一套：和头一套一起提前读
		for sf in [""] + Array(ENEMY_SUFFIXES):
			_pf_q.append(["pre", n2 + sf])
		_pf_q.append(["enemy", n2])
		if lazy_white:
			_pf_q.append(["white", n2, white_from])
	if PF_RES.has(n):
		_pf_q.append(["res", n])
	if lazy_white:
		_pf_q.append(["white", n, white_from])
	if not Cfg.dev_args().is_empty():
		print("PF PREFETCH t=%.1f %s items=%d" % [t, n, _pf_q.size()])


func _prefetch_step() -> void:
	if _pf_q.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not _pf_q.is_empty():
		var it: Array = _pf_q[0]
		var nm: String = it[1]
		match str(it[0]):
			"tex":
				_pf_q.pop_front()
				if tex.get(nm) == null and (tex_deferred.has(nm) or _pf_deferred_of(nm)):
					tex[nm] = A.tex(nm)
			"strip":
				_pf_q.pop_front()
				world._lazy_tex(nm)
			"pre":
				_pf_q.pop_front()
				if tex.get(nm) == null:
					tex[nm] = A.tex(nm)
					if tex[nm] != null and not lazy_white and not nm.ends_with("_death"):
						tex[nm + "_white"] = A.white_of(tex[nm])   # 受击闪白用的剪影一起备好
			"enemy":
				_pf_q.pop_front()
				_load_enemy_tex(nm)
			"res":
				_pf_q.pop_front()
				_pf_res[nm] = load(PF_RES[nm])
			"done":
				_pf_q.pop_front()
				if tex_deferred.has(nm):
					tex_deferred.erase(nm)
					_load_enemy_tex(nm)   # 帧条都已在表里：只补记 _enemy_loaded / 脚底锚点
			"white":
				if t < float(it[2]):
					# 让后到的即时任务（例如鸭爵）先读；本帧不空转。
					if _pf_q.size() > 1:
						_pf_q.push_back(_pf_q.pop_front())
					return
				_white_alive[nm] = t
				var todo: Array = []
				for w in _white_names(nm):
					if tex.get(w) != null and not tex.has(w + "_white"):
						todo.append(w)
				if todo.is_empty():
					_pf_q.pop_front()
				else:
					var w2: String = nm   # 本体留到最后
					for w in todo:
						if w != nm:
							w2 = w
							break
					tex[w2 + "_white"] = A.white_of(tex[w2])
		if Time.get_ticks_usec() - t0 > PF_BUDGET:
			break


## e_saint_dark 是另一位 Boss。最终 Boss 的派生形态仍随主体一起预读。
## V6 附加帧条（A.V6_FRAMES：e_*_death / 休眠 / 唤醒 …）属于本主题哪种敌人（docs/50 §46）。V6_FRAMES 是两个主题的合表，
## 以前不分主题全读：水月局读进萨米全部死亡帧条、萨米局读进水月的。返回本主题里最长的匹配本体名；"" = 不是本主题的敌人帧条（或不是 e_）
## --bal=web/v6_theme_only=0 退回全读（不改画面：别的主题的敌人本局不会刷出来；漏网的照旧走 tex_deferred_miss 补读）
static func v6_enemy_base(v: String) -> String:
	if not v.begins_with("e_") or not Cfg.mobile_knob("v6_theme_only", 1.0):
		return v
	var best := ""
	for b in _theme_enemy_bases():
		var bs := str(b)
		if bs.length() > best.length() and v.begins_with(bs) and not (bs == "e_saint" and v.begins_with("e_saint_dark")):
			best = bs
	return best


static func _theme_enemy_bases() -> Array:
	var etex: Array = ["e_paranoia2", "e_skad_t"]
	for k in D.ENEMIES:
		var tn: String = D.ENEMIES[k].tex
		if not etex.has(tn):
			etex.append(tn)
	return etex


func _enemy_strip_of(strip: String, base: String) -> bool:
	if base == "e_izu":   # 伊祖米克：子代 e_izukid、旧身体 e_izumik 也是这几个字开头
		return strip == base or strip.begins_with("e_izu_")
	return strip.begins_with(base) and not (base == "e_saint" and strip.begins_with("e_saint_dark"))


func _pf_deferred_of(nm: String) -> bool:
	for k in tex_deferred:
		if _enemy_strip_of(nm, k):
			return true
	return false


func ensure_white(n: String) -> void:
	if not lazy_white or n == "":
		return
	_white_alive[n] = t
	if tex.has(n + "_white"):
		return
	perf_rep.tag("建白剪影")
	for nm in _white_names(n):
		if tex.get(nm) != null and not tex.has(nm + "_white"):
			tex[nm + "_white"] = A.white_of(tex[nm])


func _white_names(n: String) -> Array:
	var out: Array = [n]
	for suffix in ENEMY_SUFFIXES:
		if suffix != "_death":
			out.append(n + suffix)
	for v in V6_FRAMES:
		if str(v).begins_with(n + "_") and _enemy_strip_of(v, n) and not out.has(str(v)):
			out.append(str(v))
	return out


func _retired_strips(n: String) -> Array:
	var names := _white_names(n)
	if MID_BOSS_EXTRA_STRIPS.has(n):
		names.append_array(MID_BOSS_EXTRA_STRIPS[n])
	names.append_array(world.BossPose.strips(n).filter(func(v): return not names.has(v)))   # 照原作改的 Boss：出招帧条也跟着走
	# 变形态的 Boss，新形态的名字就是旧形态加后缀（e_skad → e_skad_t、e_donq → e_donq_ride）：新的那套还在用，放旧的时候别一起放（12-29）
	var longer: Array = _white_alive.keys().filter(func(b): return str(b).begins_with(n + "_"))
	if longer.is_empty():
		return names
	return names.filter(func(nm): return not longer.any(func(b): return nm == b or str(nm).begins_with(str(b) + "_")))


## 压力护栏可跳过 20/60 秒宽限；登场预热、名片和死亡帧条仍按正在使用处理。
func _mid_boss_tex_in_use(n: String) -> bool:
	if spawner._pre_idx > spawner.boss_idx:
		for kind in spawner._pre_group:
			if D.ENEMIES[kind].tex == n:
				return true
	for b in boss_intro.cur.get("bosses", []):
		if b.tex == n:
			return true
	var death := n + "_death"
	for f in fx:
		if f.get("name", "") == death:
			return true
	return false


func _white_release(delta: float, now := false) -> void:
	if not lazy_white:
		return
	_white_t += delta
	if _white_t < 5.0 and not now:
		return
	_white_t = 0.0
	var keep_w: float = 0.0 if now else WHITE_KEEP   # now：内存护栏要立刻腾（不在场就放，不等 20 / 60 秒）
	var keep_e: float = 0.0 if now else ENEMY_KEEP
	# 最终阶段（最终 Boss 在场、普通刷怪 / 精英 / 大群都停了）：不在场的怪 3 秒就放帧条和白剪影，给最终 Boss 腾地方
	# （11-09 真机 10:02：前 10 分钟的普通怪帧条一张没放，叠上最终 Boss + 鸭爵帧条与最终曲被杀页，docs/319 §22）。机制召唤再刷出来时照常现读
	if not now and spawner != null and spawner.mobs_stopped() and Bal.v("web/final_evict", 1.0) > 0.0:
		keep_w = minf(keep_w, 3.0)
		keep_e = minf(keep_e, 3.0)
	for e in enemies:
		_white_alive[str(e.get("tex", ""))] = t
	# 每轮（5 秒）最多放一种怪的帧条（内存护栏 now 照旧一次放完）：11-12 iPhone 骑士战 10:24 一帧 684 ms、10:48 一帧 140 ms，那一秒只有「释放帧条」——
	# 最终阶段 3 秒就放，前十分钟的普通怪几十种在同一帧整批 uncache（贴图 + 白剪影 + 描边）。分摊到每 5 秒一种，内存照样腾出来，只是晚几十秒
	var ev_left: int = 1000000 if now or Bal.v("web/evict_one_per_pass", 1.0) <= 0.0 else 1
	for n in _white_alive.keys():
		if keep_tex.has(n) and not now:
			continue
		var idle := t - float(_white_alive[n])
		if idle > keep_w and MID_BOSS_EXTRA_STRIPS.has(n) and _mid_boss_tex_in_use(n):
			continue
		if idle > keep_w and tex.has(n + "_white"):
			for nm in _retired_strips(n):
				if tex.has(nm + "_white"):
					tex.erase(nm + "_white")
					if tex.get(nm) != null:
						A.white_drop(tex[nm])
			_drop_outlines(n)
		if idle > keep_e and _evict_on and ev_left > 0 and _enemy_loaded.has(n):
			ev_left -= 1
			_enemy_evict(n)
			_white_alive.erase(n)
		elif idle > keep_e and _evict_on and not _enemy_loaded.has(n):
			_white_alive.erase(n)   # 本来就没读着（或已放过）：只清记录，不占这一轮的名额
	_font_t += 5.0
	if _font_t >= 60.0 and Bal.v("web/font_clear_minutely", 0.0) > 0.0:
		_font_t = 0.0
		perf_rep.tag("清字形")
		Cfg.slim_fonts(true)   # （10-27 起缺省关，docs/50 §39）原来手机网页每分钟清一次字形缓存（10 分钟约 18 MB），清完全部界面字重新栅格化，
		# 网页仿真里 60 秒前后连着几帧 270–450 ms；内存护栏超线时第一步就清，平时不清


func ensure_enemy_tex(n: String) -> void:
	if not tex_deferred.has(n):
		return
	var t0 := Time.get_ticks_msec()
	var names: Array = []
	for k in tex_deferred:
		if _enemy_strip_of(k, n):
			names.append(k)
	for k in names:
		tex_deferred.erase(k)
		_load_enemy_tex(k)
	var ms: int = Time.get_ticks_msec() - t0
	perf_rep.tag("读帧条")   # 性能报告：这一秒里补读过推迟的敌人帧条（docs/50 §39 尖峰定位）
	if not Cfg.dev_args().is_empty():
		print("PF TEXLAZY t=%.1f %s ms=%d" % [t, ",".join(names), ms])


## 网页版推迟加载漏网的贴图（画到了还没读的敌人）：记一次日志，顺手把它读进来。正常跑不该出现，网页版测试在控制台里 grep TEXMISS
func tex_deferred_miss(n: String) -> void:
	for k in tex_deferred:
		if _enemy_strip_of(n, k):
			print("TEXMISS %s（推迟名单 %s）" % [n, k])
			ensure_enemy_tex(k)
			return


func _ready() -> void:
	A.mark("ready_begin")
	if demo_op == "" and A.outrun_track:
		_drop_outrun_tex()
	load("res://scripts/core/perf_hud.gd").ensure(get_tree())   # 性能自检浮层（缺省关；?perf=1 或性能报告页连点标题 5 次）
	web_fs.setup(self)
	web_focus.setup(self)
	trial.consume()
	RunReload.begin_run(self)
	CrashBox.begin(self)   # 崩溃前快照：局内每 15 秒把内存构成写进本地存储（core/crash_box.gd）
	var AP = load("res://scripts/run/auto_play.gd") if Cfg.test_auto() else null   # 发行包不带 auto_play.gd / god_suite.gd（release_slim DEV_SCRIPTS）
	if AP != null and AP.wanted(self):
		auto_play = AP.new(self)
	# 随机数最先定：招募开局干员时就会用 rng（战斗台词计时等）。以前 --seed 在 _ready 后段才生效，
	# 开局干员的台词计时是随机的，第一句台词一出同 seed 的两局就分叉（2026-09-26 查明，docs/36）
	var seeded := false
	for a in Cfg.dev_args():
		if a.begins_with("--seed="):
			rng.seed = int(a.substr(7))
			# --rngshift（快检「同 seed 复现」第 3 局）：画面随机流与全局随机流换种子；玩法只能用 g.rng 系，结果必须不变
			var shift: int = 1 if Cfg.dev_args().has("--rngshift") else 0
			vrng.seed = int(a.substr(7)) + 7919 + shift
			seed(int(a.substr(7)) + shift)
			seeded = true
		elif a.begins_with("--placebo="):
			placebo_n = maxi(0, int(a.substr(10)))
	if not seeded:
		rng.randomize()
		vrng.randomize()
	perf_context.seeded(rng.seed)
	rng_spawn.seed = hash([rng.seed, "spawn"])
	rng_enemy.seed = hash([rng.seed, "enemy"])
	rng_drop.seed = hash([rng.seed, "drop"])
	rng_op.seed = hash([rng.seed, "op"])
	rng_adv.seed = hash([rng.seed, "adv"])
	for _pk in placebo_n:
		rng.randf()   # 安慰剂实现：只推进主流，派生流已按种子定好；局面从第一次用主流起分叉
	if demo_op == "":
		Sfx.voice_reset()   # 上一局没播完的部署语音不带进新一局
	bai = load("res://scripts/boss_ai.gd").new(self)
	tele = Telegraph.new(self)
	shots = load("res://scripts/enemies/shot_pool.gd").new(self)
	eai = EnemyAI.new(self)
	map = Map.new(self, Map.resolve_id(Cfg.map_id))
	stats = StatBlock.new()
	stats.define_all(StatDefs.PLAYER)
	stats.define_all(StatDefs.ENEMY)
	hit_src = HIT_BASE.duplicate(true)
	doctor = Doctor.new(self)
	# 博士 JSON 的 stats 段覆盖公共属性的基础值（生命 / 回复 / 移速 / 闪避 / 拾取…）
	for k in doctor.def.get("stats", {}):
		if stats.has_stat(k):
			stats.set_base(k, float(doctor.def.stats[k]))
	squad = Squad.new(self)
	ult = Ult.new(self) if Ult.on() else null
	tdil.add("wheel", wheel.slow, "play")   # 圆盘打开：局内放慢（不全停），批跑里也生效
	tdil.add("pick", func() -> float: return Bal.v("command/wheel_slow", 0.2) if pick.active else 1.0, "play")   # 指点选点中：同圆盘放慢（integ-1029 合入）
	tdil.add("hf_boss", func() -> float: return MeleeImpact.boss_slow(self), "fx")   # 中期 Boss 击杀慢放（docs/291 §7.4）：演出性，批跑不缩
	if ult != null:
		tdil.add("ult", ult.time_scale, "fx")   # 终结技瞄准慢动作（docs/198 §2.4）：演出性，批跑不缩
		cam_fx.add("ult", ult.cam_punch)   # 终结技推镜（§7.1）
	# 开局干员：标题页选人写入 Cfg.character_id；--op=<id> 测试覆盖；不存在时退回水月
	for a in Cfg.dev_args():
		if a.begins_with("--op="):
			Cfg.character_id = a.substr(5)
	var tsq := Cfg.test_squad()
	if tsq.size() > 0 and Character.exists(tsq[0]):
		Cfg.character_id = tsq[0]   # 无敌测试包网址 squad=（只测试包）
	if not Character.exists(Cfg.character_id):   # 正式名单 + 测试专用干员（docs/61 §测试，tests/data_ops）
		Cfg.character_id = "mizuki"
	A.mark("map+doctor")
	ch = squad.add(demo_op if demo_op != "" else (str(trial.config.operator) if trial.active else Cfg.character_id))
	# 主控干员的受击属性（2026-09-26 用户要求，按原作换算）：JSON leader 段的 生命 / 物理减伤 / 法抗 覆盖博士 JSON 的基础值；
	# 回复、移速、拾取仍由博士 JSON 统一给（闪避 10-27 起归零，见下方 squad/leader_dodge）
	# --noleader：平衡对照用，退回改动前「所有主控同一条血、无减伤」
	var lead: Dictionary = {} if Cfg.dev_args().has("--noleader") else ch.def.get("leader", {})
	for k in ["max_hp", "armor", "arts_res"]:
		if lead.has(k) and stats.has_stat(k):
			stats.set_base(k, float(lead[k]))
	# 基础砍（docs/109 §14 v4，用户 10-22「砍干员基础数值，把差值留给树」）：干员攻击倍率的基础值；1 = 不变
	# （队长最大生命的 ×0.9 已直接写进各干员 JSON 的 leader.max_hp 与 doctor.json，10-29 去掉 squad/leader_hp_mult）
	if stats.has_stat(&"op_atk"):
		stats.set_base(&"op_atk", Bal.v("squad/op_atk_base", 0.9))
	# 队长基础移速（用户 10-28：150 → 165，+10%；12-03 玩家反馈开局慢 → ×1.2 约 180，轻盈卡同时 ×1.10 → ×1.07）：基础值乘 squad/leader_speed_mult；冲刺距离 / 冷却不动；1 = 不变
	if stats.has_stat(&"move_speed"):
		stats.set_base(&"move_speed", float(stats._base[&"move_speed"]) * Bal.v("squad/leader_speed_mult", 1.2))
	# 闪避移进局外成长（用户 10-27，docs/109 §17）：队长基础闪避归零，少掉的有效生命用受到伤害 × dodge_comp_taken 补回（生命补偿 dodge_comp_hp 恒为 1，10-29 删掉）；部分补回（用户定只补受伤 ×0.9，有意削弱无成长）
	# 回退：squad/leader_dodge 0.25、两个补偿 1
	stats.set_base(&"dodge", Bal.v("squad/leader_dodge", 0.0))
	stats.set_base(&"dmg_taken", Bal.v("squad/dodge_comp_taken", 0.9))
	# 博士动画条（data/doctor.json 的 sprites：idle / run / hurt / death）
	for kind in ["idle", "run", "hurt", "death"]:
		var dn = doctor.def.get("sprites", {}).get(kind, "")
		if dn is String and dn != "":
			tex[dn] = A.tex(dn)
	A.mark("squad_add")
	next_mire = float(map.mire_cfg().get("first_at", 100))
	# 无界面运行（批跑 / 冒烟）不画任何东西，法线图纯属浪费：一局启动要多花十几秒
	# 光学观感开着时也不生成（docs/130 A4，用户 10-24 定）：朝灯亮线已取代法线的立体感，法线在半分辨率世界层里细节大多丢失
	A.normal_maps = wants_normal_maps()
	rfx = RelicFx.new(self)
	endg = Endings.new(self)
	knight = ThemePack.make_module(self, "knight", "res://scripts/core/knight_none.gd")   # 猎潮的骑士同伴（主题模块 themes/deep_sea/mod/knight.gd，docs/368 §3；核心多处直接读，新主题要给空实现）
	touch = Touch.new(self)
	if demo_op == "" and D.ENEMIES.has("knight"):   # 演示局（精英化演出、图鉴）和正局共用这张表，不能替正局重置
		D.ENEMIES.knight.no_spawn = true  # 敌对骑士只在同伴骑士阵亡后进入精英池（每局重置）
	RL = rfx.table()
	Meta.apply_run(self)   # 认知塑造（docs/109 §4）：已点节点写进属性块与开局资源；测试局缺省不带，--meta=N 才带
	A.mark("subsystems")
	font = load("res://fonts/ui.ttf")
	for n in BASE_TEX:
		tex[n] = A.tex(n)
		if n.begins_with("e_") and _wants_foot(n):
			foot_anchor[n] = true
		if n.begins_with("e_") and tex[n] != null:
			tex[n + "_white"] = A.white_of(tex[n]) if A.has_override(n) else A.tex(n + "_white")
	map.apply_shadow()   # 主题软影（萨米 A1，docs/396 §14）：基础贴图读完后换上
	A.mark("tex_base")
	# 可选素材：有图就用，没有就用程序效果
	var optional := legacy_player_names() + ["skill_s1", "skill_s2", "skill_s3"]
	optional.append_array(FXF.keys())
	optional.append_array(["fx_umbrella_slash", "fx_umbrella_slash_awaken", "fx_umbrella_slash_mirage"])
	optional.append_array(load("res://scripts/render/vfx.gd").STRIPS)   # docs/54 §6 事件特效帧条
	for rid in RL:
		optional.append("relic_" + rid)
	for pid in doctor.PASSIVES:
		optional.append("growth_" + pid)
	for c in doctor.FILLERS:
		optional.append("growth_" + str(c.id))
	for wid in D.WEAPONS:
		optional.append("weapon_" + wid)
	for n in optional:
		tex[n] = _fx_tex(n)
	A.mark("tex_optional")
	# 角色贴图集：按 data/characters/<id>.json 的 sprites / icons 覆盖 player_* / skill_s* 槽位
	for o in squad.ops:
		var sp: Dictionary = o.def.get("sprites", {})
		for kind in ["idle", "run", "attack", "skill", "hurt", "death"]:
			if sp.has(kind) and sp[kind] is String and not tex.has(sp[kind]):
				tex[sp[kind]] = A.tex(sp[kind])
		if sp.has("base"):
			tex["player"] = A.tex(sp.base)
	# 干员技能图标（skills[i].icon，可选）：所有干员都加载——中途招募的干员 HUD 技能格、技能强化卡也要用
	for cid in Character.list_ids():
		for sd in Character.def_of(cid).get("skills", []):
			if sd.get("icon", "") != "" and tex.get(sd.icon) == null:
				tex[sd.icon] = A.tex(sd.icon)
	# 所有可招募干员的贴图集（待机 / 跑步 / 攻击）：招募卡与入队后绘制都用得到（手机网页只读队长的，入队时 squad.add 补读，docs/50 §30）
	var tids: Array = _op_tex_ids()
	for o in squad.ops:   # 实际编队（图鉴演示 / Boss 演练的干员、--op / --squad）一定读；其余入队时 load_op_sprites 补
		if not tids.has(str(o.id)):
			tids.append(str(o.id))
	for cid in tids:
		load_op_sprites(cid)
	A.mark("tex_chars")
	# 美术 V6：投射物 / 命中 / 爆炸 / 激光三段（docs/10_art_v6_spec.md）
	var fx_ids := {}
	for o in squad.ops:
		fx_ids[str(o.id)] = true
	if demo_op != "":
		fx_ids[demo_op] = true
	var v6_early := _web_early_enemy_tex() if (OS.has_feature("web") or Cfg.dev_args().has("--bossprefetch")) and demo_op == "" and Cfg.mobile_knob("v6_theme_only", 1.0) else {}
	for n in V6_FRAMES:
		if lazy_fx:
			var ow: String = A.fx_owner(n)
			if ow != "" and not fx_ids.has(ow):
				if not tex_lazy_fx.has(ow):
					tex_lazy_fx[ow] = []
				tex_lazy_fx[ow].append(n)
				continue
		if str(n).begins_with("e_"):
			var vb := v6_enemy_base(str(n))
			if vb == "" or (not v6_early.is_empty() and not v6_early.has(vb)):
				tex_deferred[n] = true   # 别的主题（vb 为空）永远刷不出；本体推迟的随 ensure_enemy_tex 一起读（docs/50 §46）
				continue
		tex[n] = _fx_tex(n)
		# 敌人的附加帧条（休眠 / 唤醒 / 狂暴）也要白色剪影：受击闪白与轮廓光用
		if n.begins_with("e_") and tex[n] != null and not lazy_white:
			tex[n + "_white"] = A.white_of(tex[n])
	A.mark("tex_v6")
	# 敌人贴图按 data/enemies.json 加载：本体 + 白色剪影 + 脚底锚点，以及 _move / _attack / _charge / _death 变体（有图就用）
	var etex: Array = ["e_paranoia2", "e_skad_t"]   # 伊莎玛拉变身形态（render/world.gd 原来首次画到才读：变身那一帧同步读图 + 算法线，卡 0.7–0.8 秒，docs/50 §10）
	for k in D.ENEMIES:
		var tn: String = D.ENEMIES[k].tex
		if not etex.has(tn):
			etex.append(tn)
	# 网页版：开局 WEB_EARLY_T 秒内刷不到的种类（中后期小怪、全部 Boss）先不加载，首次刷出时再读（ensure_enemy_tex）
	var early := _web_early_enemy_tex() if (OS.has_feature("web") or Cfg.dev_args().has("--bossprefetch")) and demo_op == "" else {}   # --bossprefetch：桌面试推迟加载 + 预读
	for n in etex:
		if not early.is_empty() and not early.has(n):
			tex_deferred[n] = true
			continue
		_load_enemy_tex(n)

	world.build_enemy_atlas()   # 普通怪 / 精英帧条图集（docs/50 §12 B）
	A.mark("tex_enemies")
	var cm := CanvasModulate.new()
	cm.color = map.ambient
	add_child(cm)
	map.cm = cm   # 环境光时间关键帧（map.update_env）

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()

	sprite = Sprite2D.new()
	sprite.texture = tex.player
	sprite.scale = Vector2(PX, PX)
	sprite.offset = Vector2(0, -tex.player.get_height() / 2.0)
	add_child(sprite)
	sprite.visible = false   # 2.5D：水月改由 _draw_player 在排序后绘制，节点只负责动画状态

	fx_add = Node2D.new()
	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx_add.material = am
	fx_add.draw.connect(func(): _timed("draw_fxadd", vfx.draw_add_layer))
	add_child(fx_add)
	foe_top = Node2D.new()
	foe_top.use_parent_material = true   # 与世界同一份角色材质（白色保护 / 受光），画面与原来画在世界画布上一致
	foe_top.draw.connect(func(): _timed("draw_foetop", world.draw_top))
	add_child(foe_top)

	# 2.5D 前景视差层（镜头前的虚化海草剪影）
	fg = Node2D.new()
	fg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fg.draw.connect(func(): _timed("draw_fg", func(): if Cfg.dof: map.draw_foreground(fg, view_size(), cam.position)))
	add_child(fg)

	merchant_light = PointLight2D.new()
	merchant_light.texture = tex.light
	merchant_light.color = Color(1.0, 0.75, 0.45)
	merchant_light.energy = 1.0
	merchant_light.height = 80.0   # 法线光照：给光一个高度，否则平面法线接不到光
	merchant_light.texture_scale = 2.2
	merchant_light.visible = false
	add_child(merchant_light)

	# 骑士入潮点的临时暖光（制作人 10-14）：圈心离灯火远、一片黑，入潮演出期间照亮沉入处，随进度淡出；纯画面（render/world.update_visuals 摆位），不进模拟、不碰 lamp 数值
	knight_light = PointLight2D.new()
	knight_light.texture = tex.light
	knight_light.color = Color(1.0, 0.86, 0.62)
	knight_light.energy = 1.0
	knight_light.height = 80.0
	knight_light.texture_scale = 3.0   # 半径约 190（贴图半径 64）
	knight_light.visible = false
	add_child(knight_light)

	lamp_light = PointLight2D.new()
	# 可读灯圈（Codex 10-24 草稿，用户 10-24 定；旧开关 render/lamp_readable 与径向渐变旧灯光 10-29 已删）：70% 半径内固定光强，
	# 圈缘降到余光 render/lamp_readable_tail，余光再延到 world.LAMP_READ_EXT 倍半径才归零（用户 10-24：圈外别全黑）；贴图覆盖的是延长后的半径
	var tail: float = Bal.v("render/lamp_readable_tail", 0.22)
	var ext: float = load("res://scripts/render/world.gd").LAMP_READ_EXT
	var lamp_image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for ly in 128:
		for lx in 128:
			var ld := Vector2(lx - 63.5, ly - 63.5).length() / 64.0 * ext   # 以灯半径为 1
			var la: float = lerpf(0.65, tail, smoothstep(0.70, 1.0, ld)) if ld < 1.0 else tail * (1.0 - smoothstep(1.0, ext, ld))
			lamp_image.set_pixel(lx, ly, Color(1, 1, 1, la))
	lamp_light.texture = ImageTexture.create_from_image(lamp_image)
	lamp_light.color = Color(1.0, 0.86, 0.62)
	lamp_light.energy = 1.15
	lamp_light.height = 90.0
	lamp_light.enabled = Look.dbg("nolamp") == ""   # --lookdbg=nolamp：量灯火对画面的贡献（render/look.gd）
	add_child(lamp_light)
	actor_mat = Look.make_actor_mat()
	if actor_mat != null:
		material = actor_mat

	# 2.5D 景深 / 远景水雾（在 HUD 之下）
	dof_layer = CanvasLayer.new()
	dof_layer.layer = 5
	add_child(dof_layer)
	var dof := ColorRect.new()
	dof.set_anchors_preset(Control.PRESET_FULL_RECT)
	dof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dm := ShaderMaterial.new()
	dm.shader = load("res://shaders/dof.gdshader")
	dof.material = dm
	dof_layer.add_child(dof)
	dof_layer.visible = Cfg.dof
	post = PostFx.new()
	post.world = true   # 观感曲线只叠在对局画面（render/look.gd）
	add_child(post)
	post.set_grade(str(map.theme.get("optical", {}).get("grade_tex", "")))   # 低画质（不走 optical）时的主题调色（docs/429 第 2 项）
	optical = preload("res://scripts/render/optical.gd").new()
	optical.g = self
	optical.fxq_adopt(_fxq_pre)
	add_child(optical)

	var ul := CanvasLayer.new()
	ul.layer = 10
	add_child(ul)
	ui_layer = ul
	# 触屏：整个界面层（HUD / 面板 / 设置）再放大 Cfg.ui_k（手机 1.3），世界层不动；根控件尺寸见 _ui_fit
	Cfg.ui_k = Cfg.ui_scale()
	if Cfg.ui_k != 1.0:
		ul.scale = Vector2(Cfg.ui_k, Cfg.ui_k)
	_font_k()
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ul.add_child(hud)
	hud.draw.connect(func(): _timed("draw_hud", hud_view.draw))
	A.mark("nodes")
	panel_ui.build(ul)
	settings = preload("res://scripts/settings_panel.gd").new()
	settings.game_ref = self   # 触屏按键布局编辑页（局内暂停也能开）
	ul.add_child(settings)
	if Cfg.ui_k != 1.0:
		_ui_fit()
	get_viewport().size_changed.connect(_ui_fit)
	Cfg.view_changed.connect(_ui_fit)      # 设置里改「界面大小」实时生效
	Cfg.view_changed.connect(_apply_zoom)  # 设置里改「战斗画面缩放」实时生效
	get_viewport().size_changed.connect(_apply_zoom)
	_apply_zoom()
	if demo_op == "":
		Sfx.cut_target = 20000.0
		Sfx.vol_target = -4.0
		vfx.show_banner(TT.t("run.open", "深海的潮水正在涌来……"))   # docs/412 B20
	RunSetup.apply_difficulty(self)   # 难度预设 / 批跑难度参数（run/run_setup.gd）
	perf_context.configured(D.diff_name(preset) if preset >= 0 else "", tier, diff, meta_cells)
	sync_stats()
	hp = max_hp
	hp_trail = hp
	xp_need = Bal.v("xp/first", 8.0)
	mode = Mode.BALANCE if Cfg.dev_args().has("--balance") else (Mode.AUTOTEST if Cfg.dev_args().has("--autotest") else Mode.PLAY)
	if demo_op != "":
		stats.add(&"sp_gain", "mult", 3.0, "demo")   # 演示：技能充能加快，几秒就能看到一次技能
		sync_stats()
		# 精英化演出：把干员直接推进到目标阶段（精英化节点有选项时取第一个）
		var guard := 0
		while ch.elite < demo_elite and not ch.next_node().is_empty() and guard < 12:
			guard += 1
			var n: Dictionary = ch.next_node()
			var chs: Dictionary = ch.elite_choices(n) if n.get("type", "") == "elite" else {}
			ch.advance(chs.keys()[0] if not chs.is_empty() else "")
	elif trial.active:
		pass
	elif onboard.dev != "" or onboard.demo_id != "":
		onboard.begin.call_deferred()   # --onboard=… / --onboarddemo=…：自动测试局里跳过开场直接走新手引导（docs/219 录片 / 截图）
	elif tour.demo_active():
		pass   # --tourdemo / --tipdemo=<id>：跳过开场，screens/tour.gd 第 25 帧起接管（录片 / 截图）
	elif Cfg.dev_args().has("--introshot") or Cfg.dev_args().has("--guidepages"):
		# --guidepages：只截局内指南各页（不带标题页 --introshot 的开场分镜截图与 5 秒退出）
		intro_screen.open.call_deferred(S.PAUSE if Cfg.dev_args().has("--guidefull") else S.PLAY)   # --guidefull：截完整版（暂停菜单打开的 lines + more）
	elif mode == Mode.PLAY or Cfg.dev_args().has("--openshot"):
		intro_screen.start_opening.call_deferred()
	A.mark("ready_end")
	if Cfg.font_slim_part("clear"):
		Cfg.slim_fonts(true)   # 手机网页 / 电脑网页：进局清掉标题页 / 载入页用过的字号缓存（docs/50 §30、docs/355）
	if Cfg.dev_args().has("--fpsosd") and demo_op == "":
		_fps_osd_add()
	if mobile_cap():
		spawner.auto_cap = AQ_CAP
	if Cfg.guard_lowered and demo_op == "":   # 演示局开着时正局的内存最紧，不在这时恢复
		Cfg.guard_lowered = false
		# 上局护栏临时降过：这局开局恢复（手选档恢复手选的；推荐档恢复降档前的）
		Cfg.set_quality(Cfg.quality_mode if Cfg.quality_mode != "auto" else (Cfg.guard_prev if Cfg.guard_prev != "" else Cfg.quality))
		Cfg.guard_prev = ""
		if not (Cfg.mobile_web() and Cfg.mobile_knob("mobile_rscale", 0.0)):
			Cfg.set_render_scale(false)
	if mode == Mode.PLAY and demo_op == "" and not trial.active:
		_cover_begin()
	RenderingServer.frame_post_draw.connect(func():
		first_frame_ms = Time.get_ticks_msec()
		if demo_op == "":
			preload("res://scripts/core/frame_rec.gd").mark("game")   # 帧时记录（--ftrec，docs/50 §27）：对局第一帧画完
		if state != S.OPENING:
			release_entry_voices()   # 没有开场演出（测试 / Boss 演练 / 指南截图）：第一帧画完就放；有开场演出的由 intro.gd 在编队着地时放
		, CONNECT_ONE_SHOT)
	if Cfg.dev_args().has("--loadprof"):
		RenderingServer.frame_pre_draw.connect(func(): A.mark("first_frame_pre_draw"), CONNECT_ONE_SHOT)
		RenderingServer.frame_post_draw.connect(func():
			A.mark("first_frame_drawn")
			var s := "LOADPROF"
			var prev: int = A.marks[0][1]
			for m in A.marks:
				s += " %s=+%d" % [m[0], m[1] - prev]
				prev = m[1]
			s += " total=%d %s" % [A.marks[-1][1] - A.marks[0][1], A.normal_stats()]
			print(s)
			, CONNECT_ONE_SHOT)
	RunSetup.apply_test_args(self)   # 批跑 / 测试的命令行参数（run/run_setup.gd）

	trial.setup()


var demo_origin := Vector2.INF   # 场地中心（镜头固定在这里）
var demo_phases: Array = []
var demo_pi := -1
var demo_label := ""


## 镜头看着的位置：平时跟主控；图鉴演示里固定在场地中心（map.gd 按它决定画哪些地块）
## 触屏界面层放大（Cfg.ui_k）：三个根控件撑满 UI 逻辑区（视口 / ui_k）
func _ui_fit() -> void:
	# 视口变了（竖屏进局再转横屏等）或设置里改了「界面大小」：放大倍数重算（Cfg.ui_scale），不然界面层一直按旧比例排
	if ui_layer == null:
		return
	_font_k()
	var k: float = Cfg.ui_scale()
	if k == 1.0 and ui_layer.scale == Vector2.ONE:
		Cfg.ui_k = 1.0
		return   # 桌面缺省：根控件仍是 FULL_RECT 锚点，排版与原来逐像素一致
	Cfg.ui_k = k
	ui_layer.scale = Vector2(k, k)
	for c in [hud, panel, settings]:
		Cfg.ui_fill(c)


## 结算「反馈」（docs/311）：盖在界面层最上面，复制带本局摘要的反馈码，再去问卷 / B站视频评论区
func open_feedback(summary: Dictionary) -> void:
	if feedback_view == null:
		feedback_view = preload("res://scripts/screens/feedback_view.gd").new()
		ui_layer.add_child(feedback_view)
	Cfg.ui_fill(feedback_view)
	ui_layer.move_child(feedback_view, -1)
	feedback_view.open(summary)


## 结算 / 寻访页的「关注作者，领寻访凭证」（11-08 用户）：和标题页同一个浮层
func open_support() -> void:
	if support_view == null:
		support_view = preload("res://scripts/screens/support_view.gd").new()
		ui_layer.add_child(support_view)
	Cfg.ui_fill(support_view)
	ui_layer.move_child(support_view, -1)
	support_view.open()


## 手机横屏正文字号放大（用户 10-13，UI.fk / UI.fs）：局内界面层在 Cfg.phone_ui() 时乘 balance.json ui/phone_font_mult；
## 离开局内（_exit_tree）恢复 1，标题页不受影响。演示局（demo_op：图鉴、精英化演出的实机小窗）不改它（UI.fk 是全局静态量）
func _font_k() -> void:
	if demo_op != "":
		return
	UI.fk = Bal.v("ui/phone_font_mult", 1.18) if Cfg.phone_ui() else 1.0


## 战斗镜头缩放（设置「战斗画面缩放」，手机横屏缺省 1.2）：只改 Camera2D.zoom，刷怪 / 索敌 / 机器人都不读视口（pickups 用的是项目设置里的固定尺寸）。
## 图鉴演示（demo_op）的镜头固定为 balance.json gallery/demo_zoom（缺省 0.68：用户 10-24「图鉴里镜头缩小一点」、10-25 再 ×0.85），不跟设置走
func _apply_zoom() -> void:
	if cam == null:
		return
	if demo_op != "":
		var dz: float = Bal.v("gallery/demo_zoom", 0.68)
		cam.zoom = Vector2(dz, dz)
		return
	var z: float = Cfg.battle_zoom() if Cfg.cam_unified() else Cfg.cam_zoom()   # 三档同一个镜头（Cfg.battle_zoom，docs/50 §32）
	cam.zoom = Vector2(z, z)


## 镜头实际看得到的世界范围（视口 / 镜头 zoom）：地面、前景、雪、光柱、黑潮圈按它铺满。
## 战斗画面缩放 < 100%（拉远）时比视口大，按视口尺寸画会在四周漏出空底（用户 10-13 改下限到 80%）
func view_size() -> Vector2:
	var z: Vector2 = cam.zoom if cam != null else Vector2.ONE
	return get_viewport_rect().size / z


## 世界坐标 → HUD 坐标（界面层放大后 = 画布变换再除以 ui_k；桌面就是画布变换本身）
func hud_ct() -> Transform2D:
	var ct := get_viewport().get_canvas_transform()
	return ct if Cfg.ui_k == 1.0 else ct.scaled(Vector2(1.0 / Cfg.ui_k, 1.0 / Cfg.ui_k))


var view_override := Vector2.INF   # 仅测试截图（autotest --knightshots 等）：镜头临时看向这里，不影响模拟
func view_center() -> Vector2:
	if view_override != Vector2.INF:
		return view_override
	return demo_origin if demo_op != "" and demo_origin != Vector2.INF else ppos


## 镜头一瞥（用户 10-14 批准：骑士入潮、10:00 寒冰重生时镜头扫向黑潮中心约 1 秒再拉回，圈心通常在屏幕外 400–600）：
## 从队长平滑移到目标（ease 秒）→ 停 hold 秒 → 平滑回到队长（ease 秒），全程只动镜头：模拟、输入、拾取回收（pickups 读 view_center）
## 都不看它，回程回到队长当前位置。HUD 在界面层不动；暂停 / 面板时镜头冻结（_glance_step 只在 PLAY / DEAD / WIN 走）。
## 目标本来就在屏幕中央区（render/camera_glance_near × 半视野以内，缺省 0.6）时跳过：对已经看得见的点再摆一下镜头只会像误抖，入潮 / 重生环本身就把视线带过去了。
## 图鉴演示、无头批跑不做；开关 balance.json render/camera_glance（0 关，对照用）。
## 指定队长（squad.swap_leader）：镜头偏移，从「原来看的位置 − 新队长位置」缓动归零；只动镜头，模拟读 ppos
var swap_off := Vector2.ZERO
var swap_t := 0.0
var swap_ease := 0.25
var glance_pos := Vector2.INF
var glance_t := 0.0
var glance_hold := 0.6
var glance_ease := 0.35


func camera_glance(pos: Vector2, hold: float = 0.6, ease_t: float = 0.35) -> void:
	if demo_op != "" or headless_batch or cam == null or Bal.vi("render/camera_glance", 1) <= 0:
		return
	var d: Vector2 = (pos - view_center()).abs()
	var half: Vector2 = view_size() * 0.5 * Bal.v("render/camera_glance_near", 0.6)
	if d.x <= half.x and d.y <= half.y:
		return
	glance_pos = pos
	glance_t = 0.0
	glance_hold = maxf(hold, 0.0)
	glance_ease = maxf(ease_t, 0.01)


## 每渲染帧（render/world.update_visuals）：rd 为真实帧间隔；只在 PLAY / DEAD / WIN 推进，暂停 / 选卡 / 面板时镜头停在原处
func glance_step(rd: float) -> void:
	if swap_off != Vector2.ZERO and (state == S.PLAY or state == S.DEAD or state == S.WIN):
		swap_t += rd
		if swap_t >= swap_ease:
			swap_off = Vector2.ZERO
	if glance_pos == Vector2.INF:
		return
	if state != S.PLAY and state != S.DEAD and state != S.WIN:
		return
	glance_t += rd
	if glance_t >= glance_ease * 2.0 + glance_hold:
		glance_pos = Vector2.INF


## 镜头实际看着的位置 = view_center 加上一瞥的偏移；只给镜头与铺满视野的地面 / 地纹 / 大道具用，玩法一律读 view_center / ppos
func cam_center() -> Vector2:
	var c: Vector2 = view_center()
	if ult != null and t < float(ult.cam_hold_until) and ult.cam_hold != Vector2.INF:
		c = ult.cam_hold   # 终结技钉住镜头（艾丽妮穿梭斩，用户 10-31）
	if swap_off != Vector2.ZERO:
		c += swap_off * (1.0 - smoothstep(0.0, 1.0, clampf(swap_t / swap_ease, 0.0, 1.0)))   # 切队长：镜头从原位置缓动到新队长（0.25 秒，整数像素在 world.gd 取整）
	if glance_pos == Vector2.INF:
		return c
	var k: float
	if glance_t < glance_ease:
		k = glance_t / glance_ease
	elif glance_t < glance_ease + glance_hold:
		k = 1.0
	else:
		k = 1.0 - (glance_t - glance_ease - glance_hold) / glance_ease
	return c.lerp(glance_pos, smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0)))


# =====================================================================
# 主循环
# =====================================================================
## 局中不再按帧率自动降画质（10-27 用户「自动降低特效之类的是不是可以关掉，一般游戏里面都不会这么做吧」，docs/50 §36）：
## 画质只在启动时按设备定一个推荐档（Cfg._guess_quality，设置里「推荐」），之后不变；玩家手选永远优先。原来的逐级降（10-25 docs/50 §28）已删。
## 帧率上限（手机 30、网页开局测一次定 60 / 30）不是降特效，照旧
## 网页内存护栏（10-26 用户「重点是要让所有机型和网页版都不会崩溃」，docs/50 §30）：手机网页每 MG_EVERY 秒估一次内存
## （引擎显存统计 + 网页音频样本解码估算），超线时按下面 10-27 的三步处理。
## 音频样本没法从脚本注销（引擎没开放 unregister），所以手机上战斗乐分轨不预先解码（sfx.warm_begin）。
## 局中后期新怪 / 新音效越积越多时兜底，不等 WebKit 杀页。纯画面 / 声音缓存，不碰对局
## 10-27 改（docs/50 §36 / §39）：只作防崩的最后手段——阈值 MG_BUDGET_MB 520（真机 iPhone 453–533 没崩、766 才崩）；超线先只做不改画面的事（清字形缓存、
## 立刻释放不在场的白剪影 / 敌人帧条），下一次（MG_EVERY 秒后）仍超才降画质「低」（提示玩家），超过 MG_RSCALE_MB 600 才分辨率缩放（会糊）。手选档与推荐档同一阈值
const MG_EVERY := 5.0
const MG_BUDGET_MB := 520.0   # 10-27 真机 iPhone：453 / 471–533 MB 都没崩、766 才崩（docs/50 §39）
const MG_RSCALE_MB := 600.0   # 分辨率缩放（会糊）只在超过这个数时才开
var _mg_t := 0.0
var _mg_stage := 0   # 本局连续超线的次数：1 只清缓存、2 降画质、3 分辨率缩放；回到线下清零
const MG_TRIM_COOLDOWN := 60.0
const MG_RECOVER_MB := 32.0
var _mg_trim_cd := 0.0
var _mg_trim_armed := true

func _mem_guard(delta: float) -> void:
	if not (Cfg.mobile_web() or Cfg.dev_args().has("--memguard")):
		return
	_mg_t += delta
	if _mg_t < MG_EVERY:
		return
	var elapsed := _mg_t
	_mg_t = 0.0
	var vid: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var aud: float = Sfx.sample_mem_mb()
	var budget: float = MG_BUDGET_MB
	for a in Cfg.dev_args():
		if a.begins_with("--memguard="):
			budget = float(a.substr(11))
	_mem_guard_apply(vid + aud, budget, elapsed)


## 清字体会使下一帧重建字形：持续超线只清一次；恢复留 32 MB 余量，且两次清理至少隔一分钟。
## 降档仍按连续超线次数执行，不被清理冷却挡住。
func _mem_guard_apply(used: float, budget: float, elapsed := MG_EVERY) -> void:
	_mg_trim_cd = maxf(0.0, _mg_trim_cd - elapsed)
	if used <= budget:
		_mg_stage = 0
		if used <= budget - MG_RECOVER_MB:
			_mg_trim_armed = true
		return
	_mg_stage = mini(_mg_stage + 1, 3)
	_white_release(0.0, true)   # Newly idle textures must still be reclaimed at every pressure sample.
	var step := ""
	if _mg_trim_armed and _mg_trim_cd <= 0.0:
		_mg_trim_armed = false
		_mg_trim_cd = MG_TRIM_COOLDOWN
		_mem_guard_trim_fonts()
		step = "清缓存"
	if _mg_stage >= 2 and Cfg.quality != "low" and Bal.v("render/mem_guard_lowq", 0.0) > 0.0:   # 11-07 用户：缺省不再自动降画质（balance render/mem_guard_lowq）
		Cfg.guard_prev = Cfg.quality
		Cfg.set_quality("low")
		Cfg.guard_lowered = true
		quality_note = "内存紧张，本局已临时降低画质"
		quality_note_t = 5.0
		step = "低画质"
	elif _mg_stage >= 3 and not Cfg.render_scaled and used > MG_RSCALE_MB + (budget - MG_BUDGET_MB):
		Cfg.set_render_scale(true)
		Cfg.guard_lowered = true
		step = "分辨率缩放"
	if step == "":
		return
	perf_rep.guard_hit = true   # 性能报告：任一阶段触发都记（core/perf_report.gd）
	perf_rep.guard_stage = maxi(perf_rep.guard_stage, 3 if step == "分辨率缩放" else (2 if step == "低画质" else 1))
	perf_rep.tag("护栏" + step)
	if step != "" and not Cfg.dev_args().is_empty():
		print("PF MEMGUARD total=%.0fMB -> %s t=%.0f" % [used, step, t])


func _mem_guard_trim_fonts() -> void:
	Cfg.slim_fonts(true)


## 手机网页后期掉帧（11-08 iPhone：5:12 后同屏 66 只、P50 44 ms，CPU 瓶颈；仿真里界面层每帧画 3 ms、世界层 14 ms、敌人逻辑只 1.9 ms）：
## ① 掉帧时界面层隔帧重画（没重画的那帧引擎沿用上一帧的绘制命令，界面数字 / 血条按 15 次每秒更新），--bal=web/mobile_hud_half=0 退回；
## ② 掉帧时同屏上限降到 AQ_CAP_LOW（超出的照旧排队推迟出场，总只数 / 经验不变，同 docs/50 §39 的大群推迟），帧时回落后升回，--bal=web/mobile_cap_adapt=0 退回。
## 「掉帧」看真实帧间隔的滑动平均：> SLOW_MS 持续 SLOW_HOLD 秒算慢，< FAST_MS 持续 FAST_HOLD 秒算恢复
const AQ_CAP_LOW := 50
const SLOW_MS := 40.0   # 低于约 25 帧
const FAST_MS := 34.5   # 锁 30 帧时稳定在 33.3 ms 也算恢复
const SLOW_HOLD := 3.0
const FAST_HOLD := 8.0
var _ft_ema := 0.0
var _slow_t := 0.0
var _fast_t := 0.0
var slow_mode := false
var _hud_flip := false
var _knob_hud := -1
var _knob_cap := -1


func _slow_track(rd: float) -> void:
	if rd <= 0.0 or rd > 0.25:
		return
	_ft_ema = rd * 1000.0 if _ft_ema <= 0.0 else lerpf(_ft_ema, rd * 1000.0, 0.05)
	if not slow_mode:
		_slow_t = _slow_t + rd if _ft_ema > SLOW_MS else 0.0
		if _slow_t >= SLOW_HOLD:
			slow_mode = true
			_fast_t = 0.0
			_slow_apply()
	else:
		_fast_t = _fast_t + rd if _ft_ema < FAST_MS else 0.0
		if _fast_t >= FAST_HOLD:
			slow_mode = false
			_slow_t = 0.0
			_slow_apply()


func _slow_apply() -> void:
	if _knob_cap < 0:
		_knob_cap = 1 if Cfg.mobile_knob("mobile_cap_adapt", 1.0) else 0
	if mobile_cap() and _knob_cap == 1:
		spawner.auto_cap = AQ_CAP_LOW if slow_mode else AQ_CAP
	perf_rep.tag("掉帧档" if slow_mode else "恢复")
	if not Cfg.dev_args().is_empty():
		print("PF SLOWMODE %s t=%.0f ema=%.1f cap=%d" % [str(slow_mode), t, _ft_ema, spawner.auto_cap])


func _hud_skip() -> bool:
	if not slow_mode or state != S.PLAY or not (Cfg.mobile_web() or Cfg.dev_args().has("--slowmode")):
		return false
	if _knob_hud < 0:
		_knob_hud = 1 if Cfg.mobile_knob("mobile_hud_half", 1.0) else 0
	if _knob_hud == 0 or (optical != null and int(optical.ab_mask) & 256):   # --stackab 第 256 位：同局轮换量净差（置位 = 照常每帧画）
		return false
	_hud_flip = not _hud_flip
	return _hud_flip


const AQ_CAP := 65   # 手机网页开局就开的同屏上限（mobile_cap；帧率会话 10-26 定的低配档参数）

func _auto_quality(delta: float) -> void:
	quality_note_t = maxf(0.0, quality_note_t - delta)
	var now := Time.get_ticks_usec()
	var rd: float = (now - _aq_us) / 1e6 if _aq_us > 0 else 0.0   # 真实帧间隔（--fixed-fps 测量时 delta 是定值，看不出掉帧）
	_aq_us = now
	if demo_op != "" or state != S.PLAY or t < 1.0 or (rt_from >= 0.0 and not realtime) or rd > 0.25 or rd <= 0.0:   # 切窗口 / 读盘那种单次长停顿不算
		return
	if Cfg.mobile_web() or Cfg.dev_args().has("--slowmode"):
		_slow_track(rd)   # 手机网页掉帧档（AQ_CAP_LOW 一段）
	if OS.has_feature("web") and Cfg.max_fps == 0 and not Cfg.fps_probed and ((mode == Mode.PLAY and Cfg.dev_args().is_empty()) or Cfg.dev_args().has("--autoq")):
		_fps_probe(rd)   # 网页帧率自动：开局测一次定 60 还是 30（帧率上限，不改画质）


## 网页帧率自动（10-25 用户定）：先按 60 帧跑，开局 AQ_FPS_T 秒的平均帧率 ≥ 50 就保持 60，否则本次启动锁 30（Engine.max_fps = 30）；
## 只测一次，不在两者之间来回跳。桌面不锁。逻辑按 PlayClock 固定步长，与渲染帧率无关
const AQ_FPS_T := 4.0
var _fps_win := Vector2.ZERO

func _fps_probe(rd: float) -> void:
	_fps_win += Vector2(rd, 1.0)
	if _fps_win.x < AQ_FPS_T:
		return
	var avg_ms: float = _fps_win.x / _fps_win.y * 1000.0
	Cfg.fps_probed = true
	if avg_ms > 1000.0 / 50.0:
		Cfg.fps_lock30 = true
		Engine.max_fps = Cfg.effective_max_fps()
	if not Cfg.dev_args().is_empty():
		print("AUTOFPS avg=%.1fms lock30=%s t=%.1f" % [avg_ms, Cfg.fps_lock30, t])


## --fpsosd（仅测试）：左上角显示实际帧率 / 帧率上限 / 自动降档级（录网页锁 30 的证明片用；独立一层，不走 HUD 缓存）
func _fps_osd_add() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var lb := Label.new()
	lb.position = Vector2(8, 6)
	lb.add_theme_font_size_override("font_size", 18)
	lb.add_theme_color_override("font_color", Color(0.6, 1.0, 0.95))
	lb.add_theme_color_override("font_outline_color", Color.BLACK)
	lb.add_theme_constant_override("outline_size", 4)
	layer.add_child(lb)
	var tm := Timer.new()
	tm.wait_time = 0.25
	tm.autostart = true
	tm.timeout.connect(func(): lb.text = "FPS %.0f   上限 %d%s   画质 %s   %d:%02d" % [Engine.get_frames_per_second(), Engine.max_fps,
		"（自动锁 30）" if Cfg.fps_lock30 else ("（自动 · 测量中）" if Cfg.max_fps == 0 and not Cfg.fps_probed and OS.has_feature("web") else ""),
		Cfg.quality, int(t) / 60, int(t) % 60])
	layer.add_child(tm)


## 手机网页静止界面降帧（10-27 用户「手机发烫」，docs/50 §33）：暂停 / 选卡 / 商店 / 结算这些画面不跑模拟，照 30 帧整屏重画是空耗电。
## 进入这类画面 STATIC_DELAY 秒后（入场动效走完）降到 render/static_fps（缺省 20），回对局立刻恢复。只在帧率设置为「自动」时（手选 60 / 30 照玩家的）；
## 真人局才开（批跑不限帧，测试 --powerseq 照玩家）；--bal=web/mobile_static_fps=0 退回
var power_cap := false
const STATIC_DELAY := 0.5

func _static_fps() -> void:
	if not (Cfg.mobile_web() and Cfg.max_fps == 0 and (mode == Mode.PLAY or power_cap) and Cfg.mobile_knob("mobile_static_fps", 1.0)):
		return
	var still: bool = state != S.PLAY and state != S.INTRO and state != S.OPENING and state != S.SHOW and state_age > STATIC_DELAY and not wheel.is_open
	var want: int = int(Bal.v("render/static_fps", 20.0)) if still else Cfg.effective_max_fps()
	if Engine.max_fps != want:
		Engine.max_fps = want


## 手机网页开局就开同屏上限 65（10-26 晚：满屏帧时约 −21%，用户批过存活上限做软限制；合并补偿照 §26.13）。真人局才开，测试 / 机器人局不变
func mobile_cap() -> bool:
	return Cfg.mobile_web() and Cfg.mobile_knob("mobile_cap", 1.0) and (mode == Mode.PLAY or Cfg.dev_args().has("--mobilecap"))


func _notification(what: int) -> void:
	if web_focus != null and web_focus.g != null:
		web_focus.notify(what)   # 失焦通知（所有平台）→ 清按住状态（docs/317）


func _process(delta: float) -> void:
	UM.advance(delta)   # 界面动效时钟（真实帧间隔，不乘对局倍速；scripts/ui_motion.gd）
	if state != S.PAUSE and abandon_arm_ms > -99999:
		abandon_arm_ms = -99999   # 离开暂停就撤掉「确认放弃？」：否则点一下后回局内、3 秒内再暂停点一下就直接放弃（11-17 体检）
	_pm("engine")   # 上一帧结束到这一帧开始：引擎自身、_draw 回调、其他节点（只在 --prof 下记）
	onboard.update(delta)   # 新手引导（screens/onboard.gd）：真实帧间隔
	if not is_inside_tree():
		return   # 演示局结束等处当帧换场景：已离树就不再跑这一帧（11-04 教程结束闪退）
	tour.update(delta)   # 聚光框引导 / 到点小提示：真实帧间隔（screens/tour.gd）
	web_focus.poll(delta)   # 失焦保护（docs/317）
	web_fs.poll(delta)   # 网页版：局内退出全屏（多半是按了 Esc）→ 打开暂停菜单（docs/299）
	pick.update(delta)
	wheel.update(delta)   # 指挥圆盘：真实帧间隔（悬停 / 松开判定 / 测试计划）
	var dt: float = min(delta, 0.05 * Cfg.test_speed())   # 无敌测试包倍速：time_scale 放大了 delta，封顶同乘（正式包 test_speed 恒 1）
	var simulated_dt := 0.0
	pause_fonts.step(self)
	if state != _last_state:
		_last_state = state
		if trial.active and (state == S.WIN or state == S.DEAD):
			trial.record("win" if state == S.WIN else "dead")   # Boss 演练记录（11-01：原来试炼局一行都不写）
		if not trial.active:
			telemetry.on_state(state)   # 进入胜 / 负时把这一局写进本地记录（docs/40）
			if state == S.WIN or state == S.DEAD:
				RunEnd.settle(self)   # 局外结算：寻访凭证、生机细胞、最佳成绩、云存档（run/run_end.gd）
				perf_rep.finish("win" if state == S.WIN else ("quit" if abandoned else "dead"))
				if demo_op == "":
					CrashBox.end("win" if state == S.WIN else ("quit" if abandoned else "dead"))
		state_age = 0.0
		if state == S.DEAD and abandoned:
			state_age = DEATH_T   # 放弃探索：不演倒下过渡，直接进结算
		ui_skip = false
		res_sel = 0
	else:
		state_age += delta
	if auto_play != null:
		auto_play.step(delta)
	if state == S.WIN or state == S.DEAD:
		settlement.tick(delta)   # Read-only result model; recruitment now opens explicitly from the footer.
		if not is_inside_tree():
			return   # 结算页按钮在这一帧里切走了场景：后面的画面更新都要视口，打包版对空对象调用会直接崩（12-28）
	if demo_op == "":
		Pad.context = "play" if state == S.PLAY else "game_menu"   # 图鉴演示（SubViewport 里）不抢手柄映射：图鉴仍按标题页翻译 LB / RB / Ⓐ
		Pad.menu_of = "stats" if state == S.STATS else ("pause" if state == S.PAUSE and not settings.visible else "")   # 手柄改绑的属性 / 暂停键在面板里也能关（docs/356 §3-4）
	if mode != Mode.PLAY:
		_pm("")
		var ts0 := Time.get_ticks_usec()
		autotest_sys.step()
		test_us += Time.get_ticks_usec() - ts0
		_pm("autotest")
		dt = (minf(delta, 0.05) if realtime else bal_dt) if mode == Mode.BALANCE else 0.05
	if ult != null:
		ult.fx_tick()   # 终结技冲击帧：恢复速度那一刻的音效（真实时间）
	dt *= tdil.factor(mode == Mode.PLAY or realtime or playclock_test)   # 时间缩放只读这一处（run/time_dilation.gd：圆盘 play 类、终结技 fx 类，取最小）
	# 图鉴演示 / 精英化演出不顿帧：演示里攻击不停，每下重击都冻 0.05–0.1 秒，走路看起来一卡一卡（2026-09-26 用户反馈）
	_auto_quality(delta)
	_static_fps()
	if OS.has_feature("web") and state != S.PLAY and state != S.OPENING and state != S.INTRO and state_age > 0.3 and Sfx.warm_pending():
		Sfx.warm_step(20000)   # 静止界面里解码下一批配乐（sfx._queue_next，docs/50 §40）：一帧至少一句，对局画面里不解码
	if cam != null and not optical_lo and demo_op == "" and demo_enemy == "" and Cfg.cam_unified():
		var bz: float = Cfg.battle_zoom() * cam_fx.punch()
		if absf(cam.zoom.x - bz) > 0.0001:
			cam.zoom = Vector2(bz, bz)   # 低档也每帧对齐（中 / 高由光学 _lo_step 每帧算）：漏掉尺寸变化通知时不会停在旧镜头（10-27 用户「低中镜头还是不一样」）
	_mem_guard(delta)
	CrashBox.tick(self, delta)
	_op_pf_step()   # 招募候选分帧预读（prefetch_ops）
	perf_rep.tick(delta)   # 性能报告：帧时分桶 / 最低 1 秒帧率 / 内存与敌人峰值（只加计数）
	_white_release(delta)
	_prefetch_step()
	if EliteMoment.on(self):
		elite_moment.tick(delta)   # 精英化时刻：真实时间（docs/249 §2）
	if victory.active and state == S.PLAY:
		simulated_dt = victory.step(minf(delta, 0.05))   # 最终 Boss 击破演出按慢动作缩放画面步长（run/victory_flow.gd）
	elif hitstop > 0.0 and (mode == Mode.PLAY or playclock_test) and Cfg.hitstop and demo_op == "":
		hitstop -= delta
	elif state == S.PLAY and EliteMoment.on(self) and elite_moment.freezing():
		pass   # 精英化时刻定格（只在玩家局，docs/249 §2）：模拟不走，画面照画
	elif state == S.PLAY:
		if (mode != Mode.PLAY and not playclock_test) or demo_op != "":
			_update(dt)
			simulated_dt += dt
		else:
			for step_dt in PlayClock.steps(dt):
				if state != S.PLAY or victory.active or (hitstop > 0.0 and Cfg.hitstop):
					break
				_update(step_dt)
				simulated_dt += step_dt
		if mode == Mode.BALANCE and not realtime:
			# 平衡测试：每帧多跑几步模拟，绕过无界面模式的帧率上限
			for i in 7:
				if state != S.PLAY:
					break
				_pm("")
				autotest_sys.step()
				_pm("autotest")
				if state == S.PLAY:
					_update(dt)
					simulated_dt += dt
	if not panel.visible and state != S.SHOW and state != S.PAUSE and state != S.INTRO and not (ult != null and ult.cutin_holds_banner()):   # 手机上立绘切入在场时横幅让位、计时冻结（docs/216 D4）
		banner_t -= delta   # 选卡 / 商人面板 / 精英化演出 / 暂停 / 指南时横幅暂停，关掉后再显示（不然会透过压暗带叠在面板标题下）
	_pm("")
	world.update_visuals(simulated_dt if state == S.PLAY else 0.0)
	defeat_outro.step(delta)   # 倒下过渡里只推进画面：最后一击定格 + 慢放、队友化光尘（run/defeat_outro.gd）
	_pm("visuals")
	music_dir.update(delta)
	boss_intro.update(delta)
	panel_ui.animate_cards(delta)
	if state == S.SHOW:
		show_t += delta
	if state == S.INTRO:
		intro_t += delta
	# 无界面批跑什么都不显示：不重绘世界 / 特效 / 前景 / HUD（一局省三成多耗时；docs/36 验证过结果逐字节不变）
	if headless_batch and world.dc_check:
		queue_redraw()   # --dccheck（快检冒烟）：无头也画世界层，敌人画法缓存自检才跑得到（docs/50 §9.9）
	if not headless_batch and not _world_frozen():
		queue_redraw()
		fx_add.queue_redraw()
		foe_top.queue_redraw()   # 排在世界之后：顶层那一遍用本帧世界绘制排好的预警分类 / 视野表
		fg.queue_redraw()
	if not headless_batch:
		dof_layer.visible = Cfg.dof and not optical_on   # 光学开时景深由光学 pass 取代（原来这里开、optical.gd 再关，一帧翻两次）
		fg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if optical_on else CanvasItem.TEXTURE_FILTER_LINEAR   # 前景剪影：光学下像素风（map.draw_foreground）
		if not _hud_skip():
			hud.queue_redraw()
	world.present_step()   # 表现事件步骤（Boss 换幕 / 倒下演出；docs/101 B3）：每帧一次，在本帧绘制之前，无头也走
	_pm("tail")


## 选卡 / 暂停时世界静止（update_visuals 走 0 秒、动画都按模拟时间）：停 0.25 秒后不再重发世界 / 特效 / 前景层的绘制，
## 引擎沿用上一帧的绘制命令，画面一样，省掉每帧约 14 ms 的世界绘制（手机发热，docs/319 §20）。界面层照常重画。
## 开关 render/freeze_paused（缺省 1，全平台；0 = 旧写法每帧重画）
func _world_frozen() -> bool:
	if state != S.CHOICE and state != S.PAUSE:
		return false
	if state_age < 0.25 or Bal.v("render/freeze_paused", 1.0) <= 0.0:
		return false
	return true


func _do_action(act: String) -> void:
	match act:
		"resume":
			state = S.PLAY
		"settings":
			settings.open()
		"guide":
			intro_screen.open(S.PAUSE)
		"demos":
			onboard.open_viewer()
		"restart":
			if RunReload.wanted(self):
				RunReload.go(self, "restart")   # 手机网页：整页重载清掉 WASM 堆，回来直接同队长同难度出发（core/run_reload.gd，docs/319 §14）
				return
			if trial.active:
				trial.retry()
			_restarting = true   # 直接重开不过载入页：离场释放保留同编队的固定名单（_release_run）
			get_tree().reload_current_scene.call_deferred()   # 推迟到这一帧跑完，同下
		"title":
			if RunReload.wanted(self):
				RunReload.go(self, "title")   # 手机网页：整页重载后回标题页（同上）
				return
			# 推迟到这一帧跑完再切：结算页的按钮在 _process 里执行，当场切走后本节点已不在树里，
			# 剩下的 world.update_visuals 拿不到视口——开发版只报错，打包版整个游戏直接关掉（12-28 用户「点击返回主界面会直接关闭游戏」）
			get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		"stats":
			run_stats.open_for_run()
		"abandon":
			if state != S.PAUSE:
				return
			if Time.get_ticks_msec() - abandon_arm_ms > 3000:
				abandon_arm_ms = Time.get_ticks_msec()   # 第一下只把按钮换成「确认放弃？」，防误触
				hud.queue_redraw()
				return
			abandoned = true
			state = S.DEAD


## 指南页的输入放在 _input：先于 GUI 控件处理，左键（或面板右半 / 下一页按钮）下一页，右键 / 面板左半 / 上一页按钮上一页，页码点可直接点
func _input(event: InputEvent) -> void:
	if victory.active:
		# 胜利演出（慢动作 + 收尾）：任意按键 / 点击 / 触屏跳过，直接进结算；这一下不传给结算（docs/62 §3.21c）
		if mode == Mode.PLAY and ((event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
			victory.skip()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and event.relative.length() > 6.0:
		kb_nav = false
	if settings.visible or (feedback_view != null and feedback_view.visible) or (support_view != null and support_view.visible):
		return
	# Result owns terminal input before stale combat touch regions can consume it.
	if settlement.active() and not run_stats.open and not run_log.open and not headhunt.open and (state == S.WIN or state_age >= DEATH_T + 0.35):
		settlement.input(event)
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if _motion_skip(event):
		get_viewport().set_input_as_handled()
		return
	if onboard.input(event):   # 新手引导：问题框 / 演示图鉴 / 提示卡的「跳过」
		get_viewport().set_input_as_handled()
		return
	if pick.input(event):
		get_viewport().set_input_as_handled()
		return
	if wheel.input(event):   # 指挥圆盘打开时吞掉按键 / 点选（移动是轮询的，不受影响）
		get_viewport().set_input_as_handled()
		return
	if state == S.INTRO and tour.active:   # 聚光框引导：点击 / 按键翻步，Esc / 「跳过引导」结束
		if tour.input(event):
			get_viewport().set_input_as_handled()
		return
	if touch.handle(event):
		get_viewport().set_input_as_handled()
		return
	if state != S.INTRO:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match Pad.kc(event):
			KEY_ESCAPE:
				intro_screen.close()
			KEY_LEFT, KEY_A, KEY_PAGEUP, KEY_BACKSPACE:
				intro_screen.prev_page()
			_:
				intro_screen.next_page()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mp: Vector2 = hud.get_local_mouse_position()
		if event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			intro_screen.prev_page()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			intro_screen.next_page()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var hit := false
			for d in intro_dots:
				if d[0].has_point(mp):
					intro_page = d[1]
					intro_t = 0.0
					Sfx.play("ui_move")
					hit = true
					break
			if not hit:
				if intro_btn_prev.has_point(mp):
					intro_screen.prev_page()
				elif intro_btn_skip.has_point(mp):
					intro_screen.close()
				elif intro_btn_next.has_point(mp):
					intro_screen.next_page()
				elif intro_panel.has_point(mp) and mp.x < intro_panel.position.x + intro_panel.size.x * 0.3:
					intro_screen.prev_page()
				else:
					intro_screen.next_page()
		get_viewport().set_input_as_handled()


## 招牌动效进行中（docs/62 §2.5）：选卡和失败结算里，任意按键 / 点击 / 触屏 = 立即跳到终态，不算操作，下一次输入才算。
## 选卡（升级发牌翻面 / 藏品光柱 / 招募落地）任意键都跳；失败结算只有点击 / 触屏 / 确认键跳；暂停表盘跳到终态的同时照常生效（12-29 改）；Esc 与字母快捷键照常（暂停里 Esc = 继续）。
## 商人不拦（从第一帧起就能买）。手柄的 Ⓐ 由 Pad 注入成 Enter，走按键这一支
func _motion_skip(event: InputEvent) -> bool:
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT))
	if not press:
		return false
	if _skip_frame == Engine.get_process_frames():
		return true
	if state == S.CHOICE and panel_ui.motion.running():
		panel_ui.motion.skip()
	elif (state == S.PAUSE or state == S.DEAD) and result_screen.motion_running():
		if event is InputEventKey and not (Pad.kc(event) in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
			return false
		ui_skip = true
		if state == S.PAUSE:
			return false   # 暂停菜单：表盘跳到终态，这一下照样点到按钮（12-28 用户：第一下没反应像没点到）
	else:
		return false
	_skip_frame = Engine.get_process_frames()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if victory.active:
		return
	if settings.visible:
		return
	if state == S.OPENING:
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			intro_screen.end_opening()
		return
	# 倒下过渡中（hud.DEATH_T 秒）：任意键 / 点击直接跳到结算，这次输入不传给结算按钮
	if state == S.DEAD and state_age < DEATH_T:
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			state_age = DEATH_T
			get_viewport().set_input_as_handled()
		return
	# 跳过 / 播完过渡后 0.35 秒（结算面板淡入期间）再挡一下输入：倒下时习惯连按，第二下别落到还在淡入的结算按钮上（架构建议）
	if state == S.DEAD and state_age < DEATH_T + 0.35:
		return
	# 寻访面板打开时独占输入（docs/109 §12）
	if (state == S.DEAD or state == S.WIN) and headhunt.open and not run_stats.open:
		if headhunt.input(event):
			get_viewport().set_input_as_handled()
		return
	# 作战记录打开时独占输入（docs/77）：键盘 / 手柄（Pad 翻成按键）/ 鼠标与触屏点按 / 滚轮
	if (state == S.DEAD or state == S.WIN) and run_stats.open:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				run_stats.click(event.position / Cfg.ui_k)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				run_stats.wheel(-1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				run_stats.wheel(1)
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo:
			if run_stats.key(Pad.kc(event)) and is_inside_tree():
				get_viewport().set_input_as_handled()
		return
	# 对局记录（结算「对局记录」）打开时独占输入；从它进的作战记录走上面那段，关掉后回到这里
	if (state == S.DEAD or state == S.WIN) and run_log.open:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				run_log.click(event.position / Cfg.ui_k)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				run_log.wheel(-1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				run_log.wheel(1)
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo:
			if run_log.key(Pad.kc(event)) and is_inside_tree():
				get_viewport().set_input_as_handled()
		return
	if settlement.active():
		settlement.input(event)
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if state == S.STATS and event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		if stats_screen.wheel(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1):   # 属性面板放不下的列表按滚轮翻（docs/290）
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp0: Vector2 = event.position / Cfg.ui_k   # 界面层放大：视口坐标 → UI 坐标（桌面 ui_k = 1）
		if state == S.PAUSE and web_fs.btn.has_point(mp0):
			Sfx.play("ui_ok")
			web_fs.request()   # 网页版暂停菜单「返回全屏」：点击是用户手势，可以重新请求全屏（docs/299）
			return
		if state == S.PAUSE or state == S.DEAD or state == S.WIN:
			for b in result_btns:
				if b[0].has_point(mp0):
					Sfx.play("ui_ok")
					_do_action(b[1])
					return
		if state == S.PLAY and speed_btn.has_point(mp0):
			PlayClock.cycle()
			return
		if state == S.PLAY and pause_btn.has_area() and pause_btn.has_point(mp0):
			Sfx.play("ui_ok", -4.0)
			state = S.PAUSE
			return
		if state == S.PLAY and ult != null and ult.aim_click():   # 终结技慢动作瞄准中：左键释放（docs/209 §3）
			get_viewport().set_input_as_handled()
			return
		if state == S.PLAY and doctor.click_skill(event.position):   # 左键点场地放选落点技能（乌尔比安 S3，10-26）；放不了时点击照旧
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.device == Pad.SYNTH_DEVICE and state_age < 0.35 and state != S.PLAY:
		return
	if state == S.SHOW:
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
			show_screen.close()
		return
	if state == S.INTRO:
		return  # 指南的输入在 _input() 里处理（先于 GUI，不会被任何控件吞掉）
	# 局内动作按按键表（core/play_keys.gd，玩家可改键）：键盘键 / 鼠标键 / 手柄注入的虚拟键都先翻成动作名
	var act: String = PlayKeys.act(event)
	if ult != null and act == "ult" and ((event is InputEventKey or event is InputEventMouseButton) and not event.pressed):
		release_ult()   # 终结技：松开 Q 放出（按住最多再慢 1 秒）
	if event is InputEventMouseButton:
		if event.pressed and act != "" and _action_press(act, event) and is_inside_tree():
			get_viewport().set_input_as_handled()   # 绑在鼠标键上的动作（侧键冲刺之类）；左键缺省是「按住瞄准」，轮询读，不走这里
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = Pad.kc(event)
	if _pick_key_blocked(act, k, event):
		return
	if _nav_key(k):
		if is_inside_tree():   # 重新开始 / 回到标题已经换了场景：本节点离开场景树，get_viewport() 为 null
			get_viewport().set_input_as_handled()
		return
	if act != "" and _action_press(act, event):
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if state == S.PLAY:
		for m in mechs:
			if m.on_key(k):   # 主题机制的按键（萨米密文板宣告 T，docs/411）；其余主题空操作
				if is_inside_tree():
					get_viewport().set_input_as_handled()
				return
	if k == KEY_F8 and state == S.PLAY and (OS.is_debug_build() or Cfg.build_audience() == "internal"):   # ④ 移动粘滞试手感（用户 10-24）：只在对内包 / 调试版
		sticky_on = not sticky_on
		_mv_s = Vector2.ZERO
		vfx.show_banner("移动粘滞（试验）：%s · F8 切换" % ("开" if sticky_on else "关"), 2)
		get_viewport().set_input_as_handled()
		return
	if state == S.STATS:
		if k == KEY_ESCAPE or k == KEY_TAB:   # 手柄在属性面板里 SELECT 注入 Tab（Pad game_menu）
			state = S.PLAY
		return
	if (k == KEY_TAB or k == KEY_C) and (state == S.DEAD or state == S.WIN) and not trial.active:
		Sfx.play("ui_ok", -6.0)
		run_stats.open_for_run()   # 结算 → 作战记录（docs/77）
		return
	if k == KEY_ESCAPE and state != S.SHOP:
		pass   # 暂停 / 继续走上面的「暂停」动作；其他层 Esc 不做事
	elif k == KEY_F and state == S.PAUSE and web_fs.btn.has_area():
		web_fs.request()   # 网页版暂停菜单「返回全屏」
	elif k == KEY_O and state == S.PAUSE:
		settings.open()
	elif k == KEY_G and state == S.PAUSE:
		intro_screen.open(S.PAUSE)
	elif k == KEY_H and state == S.PAUSE:
		onboard.open_viewer()
	elif k == KEY_T and (state == S.DEAD or state == S.WIN or state == S.PAUSE):
		_do_action("abandon" if state == S.PAUSE and not trial.active else "title")
	elif k == KEY_R and (state == S.DEAD or state == S.WIN or state == S.PAUSE):
		_do_action("restart")
	elif state == S.SHOP:
		if k >= KEY_1 and k <= KEY_5:
			panel_ui.choose(k - KEY_1)   # 选中再确定（choice_panel.choose）：第一次只选中
		elif k == KEY_F:
			shop_sys.refresh()
		elif k == KEY_ESCAPE or k == KEY_E:
			shop_sys.close()
	elif state == S.CHOICE and k >= KEY_1 and k <= KEY_9:
		# 数字键 1..n 对应第 n 张卡（藏品 / Boss 奖励可能多于 3 张，docs/38 B0 第 10 项）
		var i: int = k - KEY_1
		if i < choices.size():
			panel_ui.choose(i)   # 选中再确定：第一次只选中，再按同一个数字 / Enter 才生效


## 选卡 / 商人里攻击、技能类按键不选不确定（11-20 玩家反馈：选升级卡时按攻击键随手选中一张）：缺省绑定不会撞上确认键 / 数字键 / 方向键，
## 但可改键——玩家把终结技、冲刺等绑到 Enter 或数字键上时，这个键在选卡界面里什么都不做。移动键（方向键）照常当导航
const PICK_BLOCK_ACTS := ["ult", "dash", "aim", "command"]

func _pick_key_blocked(act: String, k: int, event: InputEvent) -> bool:
	if state != S.CHOICE and state != S.SHOP:
		return false
	if event.device == Pad.SYNTH_DEVICE or not (act in PICK_BLOCK_ACTS):
		return false
	return k == KEY_ENTER or k == KEY_KP_ENTER or (k >= KEY_1 and k <= KEY_9)


## 局内动作按下（键盘 / 鼠标 / 手柄虚拟键，已按按键表翻成动作名）：返回是否已处理（没处理的落到界面快捷键）。
## 移动 / 瞄准是轮询的（held），这里不管
func _action_press(act: String, event: InputEvent) -> bool:
	match act:
		"dash":
			if state == S.PLAY:
				press_dash()
				return true
		"ult":
			if state == S.PLAY:
				if ult != null:
					press_ult()   # 终结技 Q（docs/198 §2.4）；连携全自动
				else:
					doctor.try_manual_skill()   # ult/on = 0 的旧手动技能：路由到角色已解锁的 manual 技能（三自动角色无动作）
				return true
		"speed":
			if state == S.PLAY:
				PlayClock.cycle()
				return true
		"command":
			if state == S.PLAY:   # 指挥模式（docs/114 §13）：打开指挥圆盘（按住选、松开确认；轻点则点选）
				wheel.open(event)
				return true
		"stats":
			if state == S.PLAY:
				state = S.STATS
				stats_screen.reset_scroll()
				tab_used = true
				tab_hint = 0.0
				Sfx.play("ui_ok", -6.0)
				return true
			if state == S.STATS:
				state = S.PLAY
				return true
			if (state == S.DEAD or state == S.WIN) and not trial.active:
				Sfx.play("ui_ok", -6.0)
				run_stats.open_for_run()   # 结算 → 作战记录（docs/77）
				return true
		"pause":   # Esc 固定在这一格；网页版缺省备用 P（全屏时 Esc 被浏览器拿去退出全屏，docs/299）
			if state == S.PLAY:
				state = S.PAUSE
				return true
			if state == S.PAUSE or state == S.STATS:
				state = S.PLAY
				return true
		"music":
			vfx.show_banner("音乐：关" if Sfx.toggle_music() else "音乐：开")
			return true
	return false


## 方向键 / 手柄导航：选卡与商店左右切换焦点、Enter 确认；暂停 / 结算按钮左右（上下）切换、Enter 执行。返回是否已处理
func _nav_key(k: int) -> bool:
	var dx := 0
	if k == KEY_LEFT or k == KEY_UP:
		dx = -1
	elif k == KEY_RIGHT or k == KEY_DOWN:
		dx = 1
	var enter: bool = k == KEY_ENTER or k == KEY_KP_ENTER
	if state == S.CHOICE or state == S.SHOP:
		var n: int = choices.size() if state == S.CHOICE else shop_items.size()
		if n <= 0:
			return false
		if dx != 0:
			nav_sel = (nav_sel + dx + n) % n
			kb_nav = true
			if panel_ui.confirm_on():
				panel_ui.select(nav_sel)   # 方向键 = 选中（不生效），Enter / Ⓐ 再确定
			else:
				Sfx.play("ui_move")
			return true
		if enter:
			nav_sel = clampi(nav_sel, 0, n - 1)
			panel_ui.confirm_key()   # 选中再确定：还没选中时这一下只选中焦点那张
			return true
	elif state == S.PAUSE or state == S.DEAD or state == S.WIN:
		var m: int = result_btns.size()
		if m <= 0:
			return false
		if dx != 0:
			res_sel = (res_sel + dx + m) % m
			kb_nav = true
			Sfx.play("ui_move")
			return true
		if enter:
			Sfx.play("ui_ok")
			_do_action(result_btns[clampi(res_sel, 0, m - 1)][1])
			return true
	return false


## 主控冲刺（2026-09-26 用户要求）：空格 / Shift / K / 手柄 B·RB / 触屏「冲刺」按钮。沿移动方向（站着不动时沿朝向）
## 0.18 秒冲出 dash/dist 像素（10-13 用户：默认距离缩短，126 → 107），全程无敌；冷却 dash/cd 秒。残影由干员的动态模糊（character.gd ghosts）自动产生。
## 机动卡（docs/83）：冷却 × 属性 dash_cd、距离 × 属性 dash_dist（冲刺时间不变、速度变快，无敌时间不变）、可储存次数 = 属性 dash_charges。
## dash_cd = 还欠的冷却秒数：每冲一次 + 一次冷却，随时间减少；dash_cd ≤ 冷却 × (次数 − 1) 时可以再冲。只有 1 次时等同旧的「冷却归零才能冲」
const DASH_TIME := 0.18
var dash_t := 0.0
var leader_still_t := 0.0   # 响应动作（docs/118）：队长连续站定的秒数（移动 / 冲刺 / 被定身清零）；条件 still >= 秒 读它
var leader_skill_n := 0     # 响应动作：队长自己的技能出手次数（trig.on_leader_skill 看它增长）
var leader_skill_i := -1    # 最近一次出手的技能序号
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
var last_mv := Vector2.ZERO
var move_in := Vector2.ZERO   # 这一帧的移动输入（僵直时也记）：冲刺方向用


## 一次冲刺的冷却（秒）
func dash_cd_full() -> float:
	return Bal.v("dash/cd", 1.2) * (stats.value(&"dash_cd") if stats != null and stats.has_stat(&"dash_cd") else 1.0)


## 一次冲刺的距离（像素）
func dash_dist() -> float:
	return Bal.v("dash/dist", 107.0) * (stats.value(&"dash_dist") if stats != null and stats.has_stat(&"dash_dist") else 1.0)


## 可储存的冲刺次数（+ 危机合约「负重行军」dash/charge_add，docs/425 §14.9 N2；缺省 0）
func dash_max() -> int:
	return (maxi(1, int(round(stats.value(&"dash_charges")))) if stats != null and stats.has_stat(&"dash_charges") else 1) + Bal.vi("dash/charge_add", 0)


## 现在能不能冲（不看是否正在冲刺）
func dash_ready() -> bool:
	return dash_cd <= dash_cd_full() * float(dash_max() - 1) + 0.0001 if dash_max() > 1 else dash_cd <= 0.0


## 现在可用的冲刺次数
func dash_left() -> int:
	return clampi(dash_max() - int(ceil(dash_cd / maxf(0.01, dash_cd_full()) - 0.0001)), 0, dash_max())


## 下一次冲刺的冷却进度 0–1（界面画冷却环 / 冷却条；可冲时为 1）
func dash_frac() -> float:
	if dash_ready():
		return 1.0
	var full: float = maxf(0.01, dash_cd_full())
	return clampf(1.0 - (dash_cd - full * float(dash_max() - 1)) / full, 0.0, 1.0)


## 冲刺任何时候都能按（docs/38 §1.11「永不硬控」）：只看冷却、是否正在冲刺、是否在局内；僵直时也能冲，方向取按住的方向
## 指挥键（键盘 / 手柄 / 触屏共用）
func toggle_command() -> void:
	if state != S.PLAY:
		return
	if squad.cycle_stance():
		Sfx.play("ui_ok", -8.0)
	elif Squad.cmd_on():
		vfx.add_text(ppos + Vector2(0, -70), "作战时限未恢复", UI.SUB, 14)   # 突击耐力（玩家可见名「作战时限」，10-22 定）没回到 command/min_start


## HUD 按「对局进行中」画的块（触屏按键、指挥状态）在聚光框引导期间（state INTRO、tour.active）也要画出来，让方框框得到
func hud_live() -> bool:
	return state == S.PLAY or tour.active


## 输入缓冲（12-29）：冷却或能量只差一点时按下去，也算数，好了就立刻放出来。dash/buffer = 秒数，0 = 关。
## 只管真人按键（键鼠 / 手柄 / 触屏）；机器人、录片和引导直接走 _try_dash / ult.press_q，对局结果不受影响
var _dash_buf := 0      # 到这个毫秒数之前有效；0 = 没有
var _ult_buf := 0
var _ult_buf_up := false   # 等的时候已经松手：放出来时按「点一下」处理


func _buf_until() -> int:
	return Time.get_ticks_msec() + int(Bal.v("dash/buffer", 0.15) * 1000.0)


func press_dash() -> void:
	_dash_buf = 0 if _try_dash() else _buf_until()


func press_ult() -> void:
	_ult_buf_up = false
	_ult_buf = 0 if ult.press_q() or ult.phase != "" else _buf_until()


func release_ult() -> void:
	_ult_buf_up = true
	ult.release_q()


func _input_buffer() -> void:
	var now := Time.get_ticks_msec()
	if _dash_buf > 0 and (now > _dash_buf or _try_dash()):
		_dash_buf = 0
	if _ult_buf > 0:
		if now > _ult_buf or ult == null:
			_ult_buf = 0
		elif ult.press_q():
			_ult_buf = 0
			if _ult_buf_up:
				ult.release_q()


## 冲出去了返回 true
func _try_dash() -> bool:
	if not dash_ready() or dash_t > 0.0 or state != S.PLAY or (ult != null and ult.playing()) or frozen_t > 0.0:
		return false
	dash_dir = (move_in if move_in != Vector2.ZERO else Vector2(facing, 0)).normalized()
	dash_t = DASH_TIME
	dash_cd += dash_cd_full()
	rfx.on_dash(ppos, dash_dir, dash_dist())   # 舞者手链（docs/203）：冲刺后闪避 + 路线伤害
	dash_used = true
	telemetry.dashes += 1   # 作战记录（docs/77）
	combat.on_dash_break()   # 控制遥测：正在冻结就记一次冲刺挣脱
	root_t = 0.0   # 冲刺挣脱冻结 / 束缚
	apop = maxf(0.0, apop - Bal.v("enemy/apop_dash", 40.0))   # 冲刺清掉一部分凋亡损伤
	invuln = maxf(invuln, DASH_TIME + 0.05)
	fx.append({"kind": "ring", "pos": ppos, "r": 36.0, "life": 0.25, "max": 0.25, "col": ch.col() if ch != null else UI.CYAN})
	Sfx.play("dodge", -6.0, 1.2, 0.05)
	return true


func _update(dt: float) -> void:
	_pm("")
	upd_n += 1
	if int(t + dt) != int(t):
		load("res://scripts/run/gallery_progress.gd").observe(self)   # 用到时才读（docs/50 §51）
	t += dt
	if demo_enemy != "":
		enemy_demo.step(dt)
		return
	if mode == Mode.PLAY and not trial.active:
		telemetry.tick(dt)   # 真实玩家局的整局指标；机器人局由 autotest 按原节奏驱动
	_pm("pre_tel")
	sync_stats()
	_pm("pre_sync")
	var mv := Vector2(   # 移动四向按按键表（可改键，缺省 WASD + 方向键）
		float(PlayKeys.held("right")) - float(PlayKeys.held("left")),
		float(PlayKeys.held("down")) - float(PlayKeys.held("up")))
	if demo_op != "":
		mv = demo_sys.wander()
	elif mode == Mode.BALANCE:
		var tb0 := Time.get_ticks_usec()
		mv = bot.move(dt) if bot != null else autotest_sys.bot_move()
		test_us += Time.get_ticks_usec() - tb0
	elif auto_play != null and state == S.PLAY:
		mv = auto_play.move(dt)
	elif touch.active and touch.move_vec() != Vector2.ZERO:
		mv = touch.move_vec()
	elif Pad.move_vec() != Vector2.ZERO:
		mv = Pad.move_vec()   # 手柄左摇杆（模拟量）/ 十字键
	elif mode != Mode.PLAY:
		mv = Vector2.from_angle(t * 0.4)
	if ult_bench != null:
		mv = Vector2.ZERO   # 终结技对齐测试（run/ult_bench.gd）：队长站在场景中心不动
	_pm("pre_bot")
	move_in = mv
	if mode == Mode.BALANCE and autotest_sys.want_dash:
		autotest_sys.want_dash = false
		_try_dash()
	elif auto_play != null and auto_play.want_dash:
		auto_play.want_dash = false
		_try_dash()   # 普通机器人出圈回圈时冲刺（autotest.bot_move）
	elif _dash_buf > 0 or _ult_buf > 0:
		_input_buffer()
	if pstun > 0.0 or root_t > 0.0 or frozen_t > 0.0 or (ult != null and ult.playing()):
		mv = Vector2.ZERO   # 终结技播放中（ult.playing）：移动输入只给瞄准用（move_in 保留），队长原地不动
	moving = mv != Vector2.ZERO
	leader_still_t = 0.0 if moving or dash_t > 0.0 or pstun > 0.0 or root_t > 0.0 else leader_still_t + dt
	if moving:
		mv = mv.normalized() * minf(mv.length(), 1.0)   # 键盘斜向归一；手柄半推 = 慢走
		walk_t += dt * 12.0
		if mv.x != 0.0 and swing_face <= 0.0:
			facing = sign(mv.x)
	# 溟痕：陷在里面移动速度 -45%；Boss 战里僵直 / 攻速减缓换成的减速也乘在这里，Boss 存活期间合计不低于 0.7（combat.move_mult）
	var mspd: float = speed * combat.move_mult((1.0 - 0.45 * in_mire) * rej_slow * combat.ctrl_slow()) * cold_move
	if sticky_on or Bal.v("feel/move_sticky", 0.0) > 0.0:
		if fire_slow_t > 0.0:
			fire_slow_t -= dt
			mspd *= 1.0 - Bal.v("feel/fire_slow", 0.25)
		_mv_s = _mv_s.move_toward(mv, dt / maxf(0.01, Bal.v("feel/accel_t", 0.06)))
		if pstun > 0.0 or root_t > 0.0 or frozen_t > 0.0:
			_mv_s = Vector2.ZERO
		mv = _mv_s
	pvel = mv * mspd
	ppos += mv * mspd * dt
	# 冲刺：主控沿冲刺方向高速位移，期间无敌；僵直时也能冲，冲刺距离不受减速影响
	dash_cd = maxf(0.0, dash_cd - dt)
	var dash_end := false
	if dash_t > 0.0:
		dash_t -= dt
		var dsp: float = dash_dist() / DASH_TIME
		ppos += dash_dir * dsp * dt
		pvel = dash_dir * dsp
		invuln = maxf(invuln, 0.05)
		dash_end = dash_t <= 0.0
	last_mv = mv if moving else last_mv
	if tex.get("prop_pillar") != null:
		var pre := ppos
		ppos = map.push_out(ppos, 12.0)
		# 地形阻挡（terrain/dash_stop）：冲刺撞上景物底座即停（原来沿椭圆边滑过去，看着像穿过）；无敌照常走完剩下的冲刺时间
		if dash_t > 0.0 and map.tb_dash and pre.distance_squared_to(ppos) > map.tb_dash_px * map.tb_dash_px and map.blocks():
			invuln = maxf(invuln, dash_t + 0.05)
			dash_t = 0.0
			map.tb_log.dash += 1
			dash_end = true
	if dash_end:
		vfx.ground_dust(ppos, 20.0, 7)
		vfx.impact_pause(0.022)
	swing_face -= dt

	var rg: float = combat.regen_per_sec() * dt
	if rg > 0.0 and hp > 0.0:
		# 遥测（docs/74 §6）：主控自带回复 + 博士「自愈」+ regen_pct 藏品，只记实际回进去的量；走 heal()（补侵蚀创口减疗）
		combat.heal(rg, "自身回复", "", combat.HEAL_PRESCALED)
	arena.step(dt)   # 最终 Boss 场地插值（run/arena.gd；原在缩圈 update_zone 开头，灯火挂钩不读圈，顺序等价）
	for m in mechs:
		m.on_player_tick(dt)   # 主题机制挂钩（docs/364）：灯火熄灭掉血（mech_lamp）→ 黑潮缩圈（mech_tide_zone）
	if shield_max > 0 and shield < shield_max:
		shield_cd -= dt
		if shield_cd <= 0.0:
			shield += 1
			shield_cd = shield_every * Bal.v("shield/every_x", 1.0)
			rfx.on_shield_gain()   # 嵌体甲片（docs/203）：生成护盾时冲击
			shield_pop = 0.4
			Sfx.play("relic", -12.0, 1.6, 0.0)
	shield_flash = maxf(0.0, shield_flash - dt)
	shield_pop = maxf(0.0, shield_pop - dt)
	invuln -= dt
	hurt_flash -= dt

	frame_n += 1
	_pm("pre")
	if demo_op != "":
		demo_sys.step(dt)
	elif not trial.active and not sandbox:
		spawner.update(dt)
		cfoe.update(dt)
		if duck != null:
			duck.update(dt)
	_pm("spawn")
	enemies_sys.build_grid()
	_pm("grid")
	var nfx0: int = fx.size()
	enemies_sys.update(dt)
	vfx.mark_enemy_fx(nfx0)   # 这一段新加的特效都来自敌人：后期降噪不调淡它们（docs/48 全局 ③）
	_pm("enemies")
	squad.update(dt)
	_pm("squad")
	weapons_sys.update(dt)   # 支援无人机：跟随主控，与编队里有谁无关
	knight.update(dt)
	touch.update(dt)
	weapons_sys.update_bullets(dt)
	_pm("bullets")
	var nfx1: int = fx.size()
	shots.step(dt)   # 抛物 → 敌弹 → 冲击环（docs/101 B7 ④）
	tele.update_warns(dt)
	vfx.mark_enemy_fx(nfx1)
	_pm("ebullets")
	enemies_sys.update_status(dt)
	rfx.tick(dt)
	_pm("relic")
	if not trial.active and not sandbox:
		endg.update(dt)
		endg.tick_final_warning()
		for m in mechs:
			m.on_world_tick(dt)   # 主题机制挂钩（docs/364）：引航灯标（mech_beacon）
		knight.tick_final()   # 结局二：9:00 起走向黑潮中心、到达入潮消失（docs/18 §1）
		if demo_op == "":
			shop_sys.update(dt)
		pickups.update(dt)
	elif trial.active:
		trial.maintain()
	_pm("misc")
	vfx.update(dt)
	lvup_delay -= dt   # 升级演出延迟（模拟：决定选卡面板何时弹出；docs/101 B3 从 vfx.update 移来，顺序不变）
	_pm("fx")
	_cleanup()
	_pm("cleanup")

	if not horde_log.is_empty():
		var hl0: Dictionary = horde_log[horde_log.size() - 1]
		if t - hl0.t < 20.0:
			hl0.minhp = minf(hl0.minhp, hp)
	if mode == Mode.BALANCE and Cfg.dev_args().has("--nodeath"):
		if hp <= 0.0:
			floor_hits += 1   # 本该死掉的次数：不死模式下的生存压力指标（docs/27 §6）
			floor_times.append(int(t))
		hp = maxf(hp, max_hp * 0.5)
	if hp <= 0.0 and Cfg.test_god() and not Cfg.dev_args().has("--mortal"):
		hp = max_hp   # 无敌测试包（Cfg.test_god）：生命归零直接回满，局照常进行到终局
		invuln = maxf(invuln, 1.0)
		vfx.show_banner("无敌测试 —— 生命已回满")
	if not meta_once_heal.is_empty() and hp > 0.0 and hp < max_hp * float(meta_once_heal[0]):
		# 认知塑造「为了生存」：每次探索一次，生命低于阈值时立即回复
		combat.heal(max_hp * float(meta_once_heal[1]), "认知塑造")
		meta_once_heal = []
		vfx.show_banner("为了生存 —— 队长回复 30% 最大生命")
	if hp <= 0.0 and squad.prevent_death():
		hp = 1.0   # 幽灵鲨「求生之渴」：主控生命不会低于 1
	if hp <= 0.0 and rfx.rule("last_stand") > 0:
		# 认知塑造「生存本能」末节：每局一次，致命伤后保留 1 点生命并 meta/last_stand_inv 秒不受伤害
		rfx.use_rule("last_stand")
		hp = 1.0
		invuln = maxf(invuln, Bal.v("meta/last_stand_inv", 1.5))
		fx.append({"kind": "rays", "pos": ppos, "life": 0.9, "max": 0.9, "col": Color(0.8, 0.95, 1.0)})
		vfx.show_banner("生存本能 —— 队长保留 1 点生命")
		Sfx.play("levelup", 0.0, 0.7)
	if hp <= 0.0 and rfx.rule("revive") > 0:
		# 认知塑造「绝处逢生」（调度线末节）：每局一次，倒下时以 meta/revive_hp 最大生命复活，meta/revive_inv 秒不受伤害
		rfx.use_rule("revive")
		hp = max_hp * Bal.v("meta/revive_hp", 0.5)
		invuln = maxf(invuln, Bal.v("meta/revive_inv", 3.0))
		fx.append({"kind": "rays", "pos": ppos, "life": 1.1, "max": 1.1, "col": Color(1.0, 0.9, 0.6)})
		vfx.show_banner("绝处逢生 —— 队长复活")
		Sfx.play("levelup", 0.0, 0.6)
	# 危机合约「限时击破」（docs/425 §12.5）：contract/final_limit 秒内没击破最终 Boss 即失败；缺省 0 = 关，常规局不走这里的分支
	if final_boss != null and final_t0 < 0.0:
		final_t0 = t
	var lim: float = Bal.v("contract/final_limit", 0.0)
	if lim > 0.0 and final_boss != null and not final_boss.dead and not trial.active and t - final_t0 >= lim:
		timed_out = true
		hp = 0.0
		state = S.DEAD
		return
	if hp <= 0.0 and not rfx.on_death():
		hp = 0.0
		state = S.DEAD
		Pad.rumble(0.6, 1.0, 0.6)
		return
	if trial.won() or (not trial.active and final_boss != null and final_boss.dead):
		victory.begin()
		return
	check_pending()


func check_pending() -> void:
	if state != S.PLAY or demo_op != "" or trial.active:
		return
	if ult != null and ult.playing():
		return   # 终结技播放中：升级 / 宝箱三选一、精英化演出、路线选择都等播完再弹（计数照攒，播完逐个按原顺序弹）
	if EliteMoment.on(self) and elite_moment.pending():
		return   # 精英化时刻定格中（只在玩家局）：全屏演出、路线、宝箱、升级都等定格结束再弹（docs/249 §2）
	if not show_queue.is_empty():
		show_screen.open(show_queue.pop_front())
		return
	if progression.open_offer_queued():   # 入队邀请（铜印 / 银印 / 立即招募事件）：接受入队 / 婉拒二选一（docs/252）
		return
	if progression.open_branch_queued():   # 赠送推进（典训 / 博士银印）碰到分支节点：先选路线（docs/119 §4.1）
		return
	if meta_start_relic > 0 and t > 1.0:
		# 认知塑造「物由心生」：开局从基础藏品中选 1 件（build_guide.relic_pool_ids 看 meta_basic_pick）
		meta_start_relic = 0
		meta_basic_pick = true
		pending_chests += 1
		chest_src.append("meta")
	if pending_chests > 0:
		progression.open_relic_choice()
	elif pending_levelups > 0 and lvup_delay <= 0.0:
		progression.open_levelup()


# =====================================================================
# 属性同步与对局工具：sync_stats（stats → 缓存变量）、灯火半径 / 技力倍率、对局随机数洗牌、性能打点
# 刷怪 / 敌人 / 战斗 / 商店 / 无人机 / 掉落 / 升级选卡已拆到 scripts/run/，界面在 screens/，绘制在 render/（docs/39 §1）
# =====================================================================


## 属性块 → 旧变量缓存。stat 名见 core/stat_defs.gd；战斗代码继续读旧变量，所有修改都走 stats.add()
const STAT_SYNC := {
	&"dmg": "dmg_mult", &"physical_dmg": "phys_mult", &"arts_dmg": "arts_mult", &"melee_dmg": "melee_mult", &"ranged_dmg": "ranged_mult",
	&"regen": "regen", &"regen_pct": "regen_pct", &"armor": "armor", &"dodge": "dodge", &"dodge_phys": "dodge_phys", &"dodge_arts": "dodge_arts",
	&"arts_res": "arts_res", &"weak_bonus": "weak_bonus", &"move_speed": "speed", &"pickup": "pickup", &"dmg_taken": "dmg_taken_mult",
	&"sp_gain": "sp_mult", &"control_dur": "control_mult", &"light_decay": "lamp_decay", &"oil_gain": "oil_mult", &"xp_gain": "xp_mult",
	&"shop_price": "shop_price_mult", &"ally_dmg": "ally_mult", &"shield_interval": "shield_every",
	&"enemy_hp": "enemy_hp_mult", &"enemy_dmg": "enemy_dmg_mult",
	&"followup_dmg": "followup_mult", &"heal_mult": "heal_mult", &"phys_taken": "phys_taken_mult", &"corrode_taken": "corrode_taken_mult", &"nerve_taken": "nerve_taken_mult",
	# docs/57 P1–P5 / P7
	&"boss_dmg": "boss_mult", &"light_loss": "lamp_loss_mult", &"enemy_speed": "enemy_speed_mult", &"enemy_kb": "enemy_kb_mult",
	&"enemy_ranged_cd": "enemy_ranged_cd_mult", &"elite_dmg_taken": "elite_taken_mult", &"elite_dmg": "elite_mult",
}


## 属性同步：StatBlock（stats）有变化时，按 STAT_SYNC 回填缓存变量并调 ch.sync_stats()；模块 / 干员改了 stats 后直接调它（没变化时立即返回）
func sync_stats() -> void:
	if stats == null or stats.version == _stats_ver:
		return
	_stats_ver = stats.version
	for k in STAT_SYNC:
		set(STAT_SYNC[k], stats.value(k))
	# 有换算的几项
	enemy_cd_mult = 1.0 / maxf(0.1, stats.value(&"enemy_atk_speed"))
	low_hp_bonus = stats.value(&"enemy_low_hp_dmg_taken") - 1.0
	var new_max: float = maxf(20.0, stats.value(&"max_hp"))
	if new_max != max_hp:
		hp = clampf(hp + maxf(new_max - max_hp, 0.0), 0.0, new_max)
		max_hp = new_max
	var new_shield: int = int(stats.value(&"shield_max"))
	if new_shield != shield_max:
		if shield_max == 0 and new_shield > 0:
			shield_cd = 1.0
		shield_max = new_shield
		if new_shield > 0 and telemetry.shield_t0 < 0.0:
			telemetry.shield_t0 = t
		telemetry.shield_peak = maxi(telemetry.shield_peak, new_shield)
	squad.sync_stats(stats)


## 主题机制实例（docs/364）；本主题没有这个机制时返回 null
func mech(mid: String):
	return mech_by_id.get(mid)


## 灯火：灯光照亮范围（游戏判定用）；没有灯火机制的主题按满灯算
func lamp_r() -> float:
	var ml = mech_by_id.get("lamp")
	return ml.light_radius() if ml != null else 360.0 * squad.light_radius_mult()


func _lamp_sp() -> float:
	var ml = mech_by_id.get("lamp")
	return (ml.sp_mult() if ml != null else 1.0) * rfx.sp_extra()


## 用对局随机数洗牌。Array.shuffle() 走全局随机流，全局流也被纯视觉效果按真实帧率消耗，会让同 seed 的局跑出不同结果
func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp


## --prof：把上一次打点到现在的耗时记到 k 名下（k 为空只重置起点）
## --prof 细分计时：把 t0 起到现在的微秒记进 prof[k]，返回现在（下一段的起点）
func prof_add(k: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	prof[k] = int(prof.get(k, 0)) + (now - t0)
	return now


func _pm(k: String) -> void:
	if not prof_on:
		return
	var now := Time.get_ticks_usec()
	if k != "":
		prof[k] = int(prof.get(k, 0)) + (now - _prof_t)
	_prof_t = now


# =====================================================================
# 主控朝向与实体清理
# =====================================================================
func facing_angle() -> float:
	return 0.0 if facing >= 0.0 else PI


func _cleanup() -> void:
	enemies = enemies_sys.sweep_dead(enemies)   # 去掉已死的并回收槽位（docs/101 B5；顺序与原 filter 相同）
	# 掉落物只在 pickups.gd 里被标记 dead（拾取 / 回收，计数 dead_n）：这一帧没有就不重建（满地几百颗时逐帧 filter 是常驻开销，docs/50 §11）
	if pickups.dead_n > 0:
		gems = gems.filter(func(g): return not g.dead)
		pickups.dead_n = 0
	bullets = bullets.filter(func(b): return b.life > 0.0)
	ebullets = ebullets.filter(func(b): return b.life > 0.0)
	fx = fx.filter(func(f): return f.life > 0.0)
	texts = texts.filter(func(f): return f.life > 0.0)


# =====================================================================
# 博士挂件状态、引擎回调（_exit_tree / _draw 转发）；跟随逻辑在 characters/doctor.gd update_follow，开局指南文本在 data/guide.json（docs/101 S5）
# =====================================================================
## 博士挂件（docs/23 v0.7）的位置 / 跑停 / 朝向：绘制与排序要读，留在这里；每帧由 doctor.update_follow 更新
var doc_pos := Vector2.INF
var doc_moving := false
var doc_face := 1.0


## 离开对局（回标题 / 关游戏）：还没记过的这一局按「中途退出」写进本地记录
func _exit_tree() -> void:
	if Cfg.test_speed() > 1.0:
		Engine.time_scale = 1.0   # 无敌测试包倍速只管局内
	if _lz_intro_screen != null:
		_lz_intro_screen.release_transport()
	if Cfg.dev_args().has("--leakprobe"):
		load("res://scripts/core/heap_probe.gd").leak_mark(self)   # 谁被留到了下一局（docs/50 §55）
	if Cfg.dev_args().has("--cyclefind"):
		print("PF CYCLEFIND ", JSON.stringify(enemies_sys.cyc_stat))   # 成环排查（docs/50 §52）：本局死掉的敌人里还指回自己的路径
	for e in enemies:   # 离局时还活着的成对 Boss：拆掉互相引用，不然这两份字典留到进程结束（docs/50 §52）
		if e is Dictionary and e.has("partner"):
			e.erase("partner")
	if RenderingServer.frame_post_draw.is_connected(_cover_tick):
		RenderingServer.frame_post_draw.disconnect(_cover_tick)
	if demo_op == "":
		UI.fk = 1.0
	if trial.active:
		trial.record("quit")   # 没胜没负就离开的演练按「退出」记（胜 / 负那一刻已经记过的不重复）
		trial.leave()
	else:
		telemetry.on_exit()
		if demo_op == "":
			perf_rep.finish("quit")
			CrashBox.end("quit")
	panel_ui.release()
	if demo_op == "":
		_release_run()


## 手机网页离开一局（回标题 / 重开）：上一局读进静态缓存的贴图、局中补注册的音效与历史语音样本全部退掉（docs/319 §7）。
## 同页连开第二局时原来叠在上一局残留上（iPhone 第二局开局被系统杀页）。--bal=web/mobile_run_release=0 退回
var _restarting := false
var abandoned := false   # 11-15 用户：暂停菜单「放弃探索」——按倒下进结算（作战报告 / 奖励 / 分享照常），不再直接回标题
var abandon_arm_ms := -99999   # 第一次点「放弃探索」的时刻；3 秒内再点才执行

func _release_run() -> void:
	if not Cfg.mobile_knob("mobile_run_release", 1.0) and not Cfg.dev_args().has("--runrelease"):   # 11-08 用户口径：不影响画面的全平台生效（原来只手机网页）
		return
	var nt := 0
	if _restarting:
		var keep := A.boot_keys.duplicate()
		var skip_fx := _deferred_start_fx(lazy_fx)
		for n in preload_tex_names():
			if not skip_fx.has(n):
				keep[str(n)] = true
		nt = A.drop_new(keep)
	else:
		nt = A.drop_run()
	var na: int = Sfx.release_run()
	if not Cfg.dev_args().is_empty():
		print("PF RUNRELEASE tex=%d audio=%d" % [nt, na])


## --prof：给某个绘制回调计时（HUD / 加色层 / 前景），不开 --prof 时直接调用
func _timed(k: String, f: Callable) -> void:
	if not prof_on:
		f.call()
		return
	var t0 := Time.get_ticks_usec()
	f.call()
	prof[k] = int(prof.get(k, 0)) + Time.get_ticks_usec() - t0


## 世界绘制（引擎回调）：转发到 render/world.gd
func _draw() -> void:
	if not prof_on:
		world.draw_world()
		return
	var t0 := Time.get_ticks_usec()
	world.draw_world()
	prof["draw_world"] = int(prof.get("draw_world", 0)) + Time.get_ticks_usec() - t0   # --prof：世界绘制单独计（它也算在下一帧的 engine 里）






## 冲刺提示（用户要求：不提示就不知道有冲刺）：
## ① 屏幕底部中间常驻一枚按键牌「空格 冲刺」，冷却时底色按进度走满，可冲时描边亮起；
## ② 开局前 25 秒（直到第一次冲刺为止）主控头顶浮一行「按 空格 冲刺」。触屏有自己的冲刺按钮，不画这两样
var dash_used := false


func _check_pending() -> void:
	check_pending()

func _glance_step(rd: float) -> void:
	glance_step(rd)

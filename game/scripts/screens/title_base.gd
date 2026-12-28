extends Control
## 标题界面 · 共用部分（docs/126 C2，10-22 由 title.gd 原样拆出）：常量、成员状态与几个共用小函数。
## 继承链：title_base → title_op_pick（选人页）→ title_diff_pick（难度页）→ title.gd（标题主体、菜单、操作说明、致谢）。
## 各段之间按成员 / 函数名直接互调；选人页调难度页的 _diff_step 走下面的占位（title_diff_pick 覆盖）

const UI = preload("res://scripts/ui.gd")
const A = preload("res://scripts/art.gd")
const D = preload("res://scripts/data.gd")
const Character = preload("res://scripts/characters/character.gd")
const Roster = preload("res://scripts/core/roster.gd")   # 干员解锁（docs/109 §12）：选人页只列已解锁的干员（选封面干员时列全部）
## 对局主脚本（game.gd）不在这里 preload：它和各模块互相 preload 成一圈 41 个脚本，读它就整圈编译（网页一帧 0.75 秒、4–6× 节流 12–16 秒）。
## 标题页只在出发时（载入页）和法线预热时才要它，用 _game() 现取；桌面在标题页揭开后后台线程先编译好（title.gd _bg_game），docs/50 §29
static func _game() -> GDScript:
	game_pre()
	return load("res://scripts/game.gd")


## 读 game.gd 之前，先按 data/boot_game_order.json（tools/gen_boot_order.py 生成）把那一圈之外、标题页还没读过的对局脚本
## 逐个读进缓存（叶子在前，每个只编译它自己），最后才读 game.gd 整圈。以前全在那一次 load() 里一起编译，
## 网页 wasm 堆的编译临时内存叠在一起，把容量撑到 286 MB（只涨不缩，docs/50 §51）。直接切到 game.tscn 的地方也先调它
## 表里也有 game.gd 成员初始化时 load(...).new(self) 的各模块（它们不和 game.gd 互相 preload 了）：桌面后台线程只编 game.tscn
## （= game.gd 本身），这些模块也在这里（载入页）逐个读，不留到切场景那一帧
## 读过的留在 _pre_held 里：模块只由这里读、没有别的脚本 preload，不留引用就会被放掉，进局 load() 时再编一遍
static var _pre_items = null
static var _pre_held: Array = []

static func _pre_list() -> Array:
	if _pre_items == null:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/boot_game_order.json"))
		_pre_items = d.get("items", []) if d is Dictionary else []
	return _pre_items


## 桌面：同一份表交给后台线程，一次编一个（12-28：第一次开图鉴在主线程上现编 56 个脚本，画面停住 4 秒）。
## 标题页每帧调一次；返回 true = 全部编好。还没轮到就有人要用（game_pre），主线程照旧接着编剩下的。
static var _pre_at := -1        # 表里编到第几个；-1 还没开始
static var _pre_job := ""       # 正在后台编的脚本 / 场景

static func pre_bg_start(first: String) -> void:
	if _pre_at >= 0:
		return
	_pre_at = 0
	if not ResourceLoader.has_cached(first) and ResourceLoader.load_threaded_request(first) == OK:
		_pre_job = first


static func pre_bg_step() -> bool:
	if _pre_at < 0:
		return true
	if _pre_job != "":
		if ResourceLoader.load_threaded_get_status(_pre_job) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		var r = ResourceLoader.load_threaded_get(_pre_job)
		if r != null:
			_pre_held.append(r)
		_pre_job = ""
	var items := _pre_list()
	while _pre_at < items.size():
		var p := str(items[_pre_at][0])
		_pre_at += 1
		if not ResourceLoader.has_cached(p) and ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			_pre_job = p
			return false
	return true


static func game_pre() -> void:
	for it in _pre_list():
		var p := str(it[0])
		if not ResourceLoader.has_cached(p) and ResourceLoader.exists(p):
			_pre_held.append(load(p))
			A.memlive("pre:" + p.get_file())


const InitialStats = preload("res://scripts/screens/initial_stats.gd")
const TUI = preload("res://scripts/screens/tide_ui.gd")
const DifficultyScreen = preload("res://scripts/screens/difficulty_screen.gd")
const Tiles = preload("res://scripts/screens/title_jelly_menu.gd")
## 选人页的职业顺序（docs/23 §11.1）
const CLASS_ORDER: Array = D.CLASS_ORDER

## 菜单项（深海水母版，docs/67 §13）：0 集结出发 / 1 图鉴 / 2 试炼 / 3 操作说明 / 4 设置 / 5 退出 / 6 认知塑造 / 7 寻访；
## 文字、图标、位置都在 screens/title_jelly_menu.gd 的 MENU 表（docs/126 A2），这里只管按 id 打开（_activate）
const ITEMS: Array = Tiles.MENU

var font: Font
var tex_player: Texture2D
var tex_light: Texture2D
var tex_logo: Texture2D
var player_frames := 1
var t := 0.0
var sel := 0
var item_rects: Array = []
var menu_lay := {}            # 菜单排版（title_jelly_menu.layout，_draw 里按当前尺寸 / 安全区算）
var menu_boss := true         # 有没有「Boss 演练」（_ready 按 Cfg.can_boss_trial()；测试可改）
var menu_exit := true         # 有没有「退出」（网页 / --simweb 没有；测试可改）
var menu_water: Array = Tiles.MENU.map(func(_m): return 0.0)   # 各项选中底条展开度 0–1（选中展开、离开收起）
var guide := false
var credits := false
var credits_rect := Rect2()
var credits_data: Dictionary = {}
var cr_scroll := 0.0         # 致谢与声明：正文滚动（目标，像素）
var cr_scroll_f := 0.0       # 显示用，逐帧逼近（拖动时相等）
var cr_max := 0.0            # 可滚动的最大量（排版时算）
var cr_view: Control         # 正文裁剪子控件：条目画在它里面，按 cr_scroll_f 平移
var cr_vr := Rect2()         # 正文可视区（标题页坐标）
var cr_bar := Rect2()        # 滚动条轨道（命中区左右各放宽）
var cr_back := Rect2()       # 钉在底部的「返回」按钮
var cr_panel := Rect2()
var cr_lay: Dictionary = {}  # 排版缓存（按正文列宽）
var cr_lay_w := -1.0
var cr_drag := 0             # 0 没按 / 1 按在正文（拖动滚动）/ 2 按在滚动条
var cr_moved := false        # 本次按下已拖过 CR_SLOP
var cr_vel := 0.0            # 松手惯性（像素 / 秒）
var cr_press := Vector2.ZERO
var leaving := -1.0
var auto_go := false        # --autotest 开窗口：等法线预热完再进局
var wait_t := 0.0           # 出发后等预热的时间（载入中…）
var settings: Control
var gallery: Control
var boss_trial: Control
var meta_ui: Control             # 认知塑造页（局外成长 P2，docs/109 §4）
var hunt_ui: Control             # 寻访（screens/hunt_host.gd 把结算页的寻访盖到标题上，10-22）
var medals_ui: Control           # 蚀刻章「深蓝之下」（screens/medals_ui.gd，10-25）
var transition: Control
var overlay_was_open := false
var cover_pick := false
var diff_pick := false
var diff_sel := 0
var diff_rects := {}
var difficulty_screen = DifficultyScreen.new()
## 选开局干员（docs/23 §14 P4）：开始探索 → 选人 → 选难度；B+ 版式的其余状态在文件后部「选开局干员」一节
var op_pick := false
var op_sel := 0
var op_defs: Array = []        # [{id, def, tex, frames, lore, numbers, name, en, cls, col, vals, …}]
var op_lore: Dictionary = {}
## 开场动画：从黑暗中浮出海滩 → 标题浮现 → 菜单依次滑入；任意按键 / 点击跳过
## 标题开场（10-24 深海水母版，docs/67 §13）：0.1–1.2 黑幕退去（场景已在动）；1.0 Logo 淡入；1.25 起四个入口依次从左滑入（间隔 0.08 秒）；
## 1.6 集结出发；2.0 底部一行与声明。第一次完整播放；看过以后（Cfg.opening_seen 写入存档）从 INTRO_SHORT 起播简短版；对局返回标题不播；任意键 / 点击 / 触屏跳过
const INTRO_LEN := 2.6
const INTRO_SHORT := 1.0
var intro := 0.0
var title_bg: Control
var logo_ci: Control       # Logo 层（线性取样，title.gd _draw_logo_layer）


## 难度页换档（title_diff_pick 覆盖；选人页「返回」时调）
func _diff_step(_d: int) -> void:
	pass


func _prewarm() -> void:
	A.normal_maps = Cfg.wants_normal_maps()   # 和局内同一判断（光学观感下不生成法线）：以前这里只看设置，光学开着也在后台算整套法线、出发后还要等它
	if A.normal_maps and DisplayServer.get_name() != "headless":
		A.prewarm_start(_game().preload_tex_names())   # 只有要法线时才需要对局贴图名单


func _fa(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


func _shot_dir() -> String:
	for a in Cfg.dev_args():
		if a.begins_with("--shotdir="):
			return a.substr(10)
	return "/tmp/claude-0"

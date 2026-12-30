extends RefCounted
## 战斗里点一下就要用的脚本和干员资料提前备好（用户 12-28「点击一个按钮之后就会卡顿」，docs/50 §53.3）。
## 这些界面脚本改成用到才读是为了手机网页省内存（docs/50 §51）；电脑上改在开局后由后台线程一个个读好，点到时直接有。
## 只在真人局（和按真实步长量帧时的测试局）、有线程的桌面版跑；网页 / 手机 / 批跑 / 图鉴演示照旧。不碰随机数和对局状态
## 后来又加了（docs/50 §54.19）：本主题各只 Boss 的行为脚本（原来登场那一帧现读现编，60–90 毫秒）、敌人帧条的发光点表（第一次画到那条帧条时现算，5–20 毫秒）
const Character = preload("res://scripts/characters/character.gd")
const D = preload("res://scripts/data.gd")
const A = preload("res://scripts/art.gd")
const EmitPts = preload("res://scripts/render/emit_pts.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")

## 顺序 = 先用到的先读
const SCRIPTS := ["res://scripts/run/gallery_progress.gd", "res://scripts/screens/elite_show.gd", "res://scripts/run/demo.gd", "res://scripts/screens/stats_panel.gd",
	"res://scripts/screens/boss_intro.gd", "res://scripts/run/defeat_outro.gd", "res://scripts/run/victory_flow.gd", "res://scripts/screens/result.gd",
	"res://scripts/screens/run_log_screen.gd"]

var g
var _list: Array = SCRIPTS + _boss_scripts()
var _i := 0
var _req := ""
var _emits = null          # 还没算点表的发光层；null = 还没列
var _emit = null           # 正在后台读图的那条
var _keep: Array = []      # 拿着引用，免得读完没人用又被放掉
var _ids: Array = Character.list_ids()
var _whites = null         # 还没备白剪影的普通怪 / 精英帧条


func _init(game) -> void:
	g = game
	var skin := str((ThemePack.manifest().get("ui", {}) as Dictionary).get("event_skin", ""))   # 主题的事件面板外观（choice_panel.ev_skin）
	if skin != "":
		_list.append(skin)
	for m in g.mechs:   # 主题机制用到才读的脚本
		if "WARM_SCRIPTS" in m:
			_list.append_array(m.WARM_SCRIPTS)


## 按真实步长量帧时的测试局（--realtime）也照真人局备：原来不备，普通怪离场 60 秒就放掉帧条、再刷出来当场重读，量出 20–70 毫秒的卡顿，真人局里没有（docs/50 §54.33）
static func wanted(game) -> bool:
	return (game.mode == game.Mode.PLAY or game.realtime) and game.demo_op == "" and game.demo_enemy == "" and threads()


static func threads() -> bool:
	return OS.has_feature("threads") and not OS.has_feature("web") and DisplayServer.get_name() != "headless"


## 每帧一次；全部备好返回 true
func tick() -> bool:
	if not _ids.is_empty():
		Character.def_of(_ids.pop_back())   # 一帧一名，约 2 毫秒
	if _req != "":
		var st := ResourceLoader.load_threaded_get_status(_req)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_keep.append(ResourceLoader.load_threaded_get(_req))
		_req = ""
	while _i < _list.size():
		var p: String = _list[_i]
		_i += 1
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			_req = p
			return false
	return _aim_step() and _mech_step() and _emit_step() and _white_step() and _ids.is_empty()


## 本主题会出现的 Boss 的行为脚本：和 boss_ai.gd script_of 同一口径（enemies.json role = boss，script 缺省 = 种类名）
static func _boss_scripts() -> Array:
	var out: Array = []
	for k in D.ENEMIES:
		var d: Dictionary = D.ENEMIES[k]
		var p: String = "res://scripts/enemies/bosses/%s.gd" % str(d.get("script", k))
		if str(d.get("role", "")) == "boss" and not out.has(p):
			out.append(p)
	return out


## 队长的瞄准剪影（ult_draw._draw_sf）：原来第一次按终结技那一帧现做
var _aim_done := false

func _aim_step() -> bool:
	if _aim_done:
		return true
	_aim_done = true
	var ld = g.squad.leader() if g.squad != null else null
	if ld == null or g.ult == null:
		return true
	var tx = g.tex.get(str(ld.portrait().get("tex", "")))
	if tx != null:
		preload("res://scripts/run/ult_draw.gd")._sf_white(g.ult, tx)
	return false


## 主题机制第一次画到才烘的贴图（萨米的黑雾、国度标记……）：各机制自己分步，一帧一步
func _mech_step() -> bool:
	for k in g.mech_by_id:
		var m = g.mech_by_id[k]
		if m.has_method("warm_step") and not m.warm_step():
			return false
	return true


## 发光点表一条一条来：图在后台线程读好，主线程取回像素算一遍（约 1–2 毫秒）。算完返回 true
func _emit_step() -> bool:
	if _emits == null:
		_emits = EmitPts.todo()
	if _emit != null:
		var st := ResourceLoader.load_threaded_get_status(_emit[2])
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		var tx = ResourceLoader.load_threaded_get(_emit[2]) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		if tx != null:
			EmitPts.warm(_emit[0], _emit[1])   # tx 还拿着：里面的 load 直接命中，不再读盘
		_emit = null
		return false
	if _emits.is_empty():
		return true
	_emit = _emits.pop_front()
	if not ResourceLoader.exists(_emit[2]) or ResourceLoader.load_threaded_request(_emit[2]) != OK:
		_emit = null
	return false


## 普通怪 / 精英的白剪影（受击闪白、描边用）一帧一张先建好：原来某种怪头一次刷出来那一帧现建，一种 4–6 张、10–15 毫秒。
## 备齐一种就登记进 g.keep_tex，不在场也不放
func _white_step() -> bool:
	if not g.lazy_white:
		return true
	if _whites == null:
		_whites = []
		for k in D.ENEMIES:
			var d: Dictionary = D.ENEMIES[k]
			var n := str(d.tex)
			if str(d.get("role", "")) != "boss" and not d.get("boss", false) and not d.get("draw_full", false) and g.tex.get(n) != null and not _whites.has(n):
				_whites.append(n)
	while not _whites.is_empty():
		var n: String = _whites[0]
		for w in g._white_names(n):
			if g.tex.get(w) != null and not g.tex.has(w + "_white"):
				g.tex[w + "_white"] = A.white_of(g.tex[w])
				return false
		g.keep_tex[n] = true
		_whites.pop_front()
	return true

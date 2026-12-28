extends RefCounted
## 下一组 Boss 的动作帧条在登场前 10 秒里一样一样备好（docs/50 §54.19）。原来登场后一帧读一条、描边和白剪影等第一次画到才做：
## 登场那几帧和每个动作第一次出手各卡 10–40 毫秒。一样 = 后台线程先读图 → 压到 1 倍图 → 白剪影 → 描边，每 0.07 秒做一步。
## 主题机制自己的贴图（萨米利刃的同行者、墨棕刀光）排在后面，也是一次一步（mech_fx.gd warm_boss）
## 只备资源，不碰随机数和对局状态；只在桌面的真人局跑（口径同 run/click_warm.gd）。双王（哈兰 / 路加）自己有一套（twin_canon.get_ready），不重复
const D = preload("res://scripts/data.gd")
const A = preload("res://scripts/art.gd")
const BossPose = preload("res://scripts/render/boss_pose.gd")
const ClickWarm = preload("res://scripts/run/click_warm.gd")
const LEAD := 10.0
const GAP := 0.07
## 动作登记表里没有标成动作、但会当场画到的几条
const EXTRA := {
	"e_paranoia": ["_gaze", "_phase2_howl", "_phase2_revive"],
	"e_syevil": ["_feign"], "e_symon": ["_feign"], "e_symonb": ["_feign"],
}

var g
var _for = null         # 正在备哪一组（最终 Boss 登场前结局变了会换组）
var _q: Array = []      # [帧条名, 描边不描边, 做到第几步]
var _ask := {}          # 帧条名 → 后台在读的路径
var _more: Array = []   # 机制给的分步活：叫到返回 true 为止
var _next := 0.0


func _init(game) -> void:
	g = game


## spawner.update 每帧叫一次；group = 已经定下的下一组
func step(group: Array) -> void:
	if _for != group:
		_for = group.duplicate()
		_q = _list(group) if ClickWarm.wanted(g) else []
		_more = _mech_jobs(group) if ClickWarm.wanted(g) else []
		_ask.clear()
	if g.t < _next or (_q.is_empty() and _more.is_empty()):
		return
	_next = g.t + GAP
	if _q.is_empty():
		if _more[0].call():
			_more.pop_front()
		return
	for it in _q.slice(0, 3):
		_ask_strip(str(it[0]))
	var cur: Array = _q[0]
	if _one(str(cur[0]), bool(cur[1]), int(cur[2])):
		_q.pop_front()
	else:
		cur[2] = int(cur[2]) + 1


func _list(group: Array) -> Array:
	var out: Array = []
	if group.has("khan"):
		return out
	for k in group:
		var d: Dictionary = D.ENEMIES.get(k, {})
		var n := str(d.get("tex", ""))
		if n == "":
			continue
		var ol: bool = Cfg.outline and not d.get("no_outline", false)
		var names: Array = [n, n + "_move", n + "_attack"] + BossPose.strips(n)
		for x in EXTRA.get(n, []):
			names.append(n + str(x))
		for nm in names:
			if A.enemy_frames(str(nm), 0) > 0 and not out.any(func(it): return it[0] == nm):
				out.append([nm, ol, 0])
	return out


func _mech_jobs(group: Array) -> Array:
	var out: Array = []
	for m in g.mechs:
		if m.has_method("warm_boss"):
			for k in group:
				out.append_array(m.warm_boss(str(k)))
	return out


func _ask_strip(n: String) -> void:
	if g.tex.has(n) or _ask.has(n) or A.is_cached(n):
		return
	var q: String = A._packed_path(n + "@2x")
	if q != "" and ResourceLoader.load_threaded_request(q) == OK:
		_ask[n] = q


## 做一步；这条全备好了返回 true
func _one(n: String, ol: bool, st: int) -> bool:
	if st == 0:
		var _t = ResourceLoader.load_threaded_get(str(_ask[n])) if _ask.has(n) else null   # 拿在手里，下面读的时候直接就有
		_ask.erase(n)
		return A.tex(n) == null
	if st == 1:
		var t: Texture2D = g.world._lazy_tex(n)
		if t == null:
			return true
		if not g.tex.has(n + "_white"):
			g.tex[n + "_white"] = A.white_of(t)
		return not ol
	g.world._outline_tex(n, A.enemy_frames(n, 1))
	return true

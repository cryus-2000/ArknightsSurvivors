extends RefCounted
## 我方弹体和一次性特效的首尾过渡（render/fx_edge，缺省 1；用户 12-28「特效出现变得很突兀，子弹的出现和消失」）。
## 干员的弹体都由 fx_pxplane 画：原来第一帧就是整颗、最后一帧直接没了。这里在两个公共入口上统一补：
##   弹体   fx_pxplane.sort_items 收齐立起件之后调 collect()：带 eo（哪一颗弹）的件，第一次见到 = 刚出现，前 IN_T 秒由小到大、由淡到实，
##          出手点一小团圆亮；上一帧还在、这一帧不在 = 刚消失，把最后那一件再画 OUT_T 秒：只缩不放、压暗、去白芯、透明度分四级往下掉。
##          落点上本来就有命中画面的不再补；因为同屏上限被挤掉的，也走同一段退场，退完不再冒出来
##   帧条   末帧还亮的一次性帧条（data/fx_tail.json，tools/fx_tail.py 量出来的）：转平面的多停一拍分三级淡掉（fx_pxplane._draw_strip），
##          另一套（vfx.fx_sprite）在自己寿命的末尾几帧里淡（world_fx_draw）
##   上限   满了要丢最早的那一件时改调 retire()：两拍（0.13 秒）里淡掉，不当帧拿走
## 只画：弹字典里只写下划线开头的 _eid / _eout（玩法不读），不取随机数，判定、寿命都不碰；同 seed 逐帧相同。
##
## 件里认的键：eo 弹的字典（几道合成一件的，用 rep() 给的那本）；ek 它的位置键名 + ef 画面偏移，或者直接给 ep 画面位置；o 干员（取颜色）；
##   et 消失那段几秒（0 = 自己有收尾，不补）；em = false 出手点不亮（已有枪口焰）；wv 剑气、飞剑；hv 重弹

const Bal = preload("res://scripts/core/balance.gd")
const TAB := "res://data/fx_tail.json"
const IN_T := 0.066                        # 出现：60 帧下 4 帧
const IN_S := [0.45, 0.7, 0.9]             # 三级大小
const IN_A := [0.6, 0.8, 1.0]
const OUT_T := 0.1                         # 消失：6 帧
const OUT_S := [0.85, 0.65, 0.45, 0.3]     # 只缩不放
const HV_IN_S := [0.75, 0.9, 1.0]          # 重弹（hv，提丰的箭）：出手要有力，一上来就是实的，只略小一点
const HV_IN_A := [0.9, 1.0, 1.0]
const WV_IN_S := [1.0]                     # 剑气、飞剑这类又大又薄的（wv）：缩得太小会缺行缺列，出现只走透明度，消失只收一点点
const WV_IN_A := [0.4, 0.65, 0.85]
const WV_OUT_S := [1.0, 0.92, 0.84, 0.76]
const OUT_A := [0.75, 0.55, 0.36, 0.2]
const DROP_T := 2.0 / 15.0                 # 超上限：两拍
const DROP_A := [0.75, 0.5, 0.3, 0.15]
const TAIL_A := [0.6, 0.35, 0.18]          # 帧条末尾一拍里的三级
const V6_T := 0.066                        # 另一套帧条：寿命最后 4 帧
const FLASH_T := 0.06
const FLASH_R := [2, 2, 1]                 # 出手点圆团的半径（美术像素）
const GHOST_MAX := 24                    # 一件约 0.03 毫秒
const NEAR := 30.0                         # 落点这么近有刚放出来的命中画面，就不再补退场


## 带整体透明度、压色和缩放的画布：各干员的画法照旧往它身上画。只在逐条直画（不攒批）时用
class EdgeCanvas extends "res://scripts/characters/batch_canvas.gd":
	var base := Transform2D.IDENTITY
	var mul := Color.WHITE

	func _dim(c: Color) -> Color:
		return super._dim(Color(c.r * mul.r, c.g * mul.g, c.b * mul.b, c.a))

	func draw_set_transform(p: Vector2, rot := 0.0, sc := Vector2.ONE) -> void:
		_ci.draw_set_transform_matrix(base * Transform2D(rot, sc, 0.0, p))

	func draw_set_transform_matrix(matrix: Transform2D) -> void:
		_ci.draw_set_transform_matrix(base * matrix)

	func put_mesh(m: Mesh, at: Transform2D, a := 1.0) -> void:
		if m != null:
			n_sub += 1
			_ci.draw_mesh(m, null, at, Color(mul.r, mul.g, mul.b, a * amul))

	## ci 原来那张画布；at 缩放中心
	func aim(ci, at: Vector2, sc: float, a: float, m: Color) -> void:
		var under: float = 1.0
		if ci is Object and ci.get("amul") != null:   # 后期队友减淡的那层（world._lf_cv）：透明度接着乘
			under = float(ci.amul)
			ci = ci.g
		g = ci
		mul = m
		base = Transform2D(0.0, Vector2(sc, sc), 0.0, at - at * sc)
		set_mod(under * a, 0.0)
		mod_on = true
		_ci.draw_set_transform_matrix(base)

	func done() -> void:
		_ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static var on := false          # 这一帧开着没有（tick 每帧写；画帧条、画敌弹残影时直接看它）
static var _tab := {}           # {"px": {帧条名: true}, "v6": {…}}
static var _tab_read := false
static var stat := {"in": 0, "out": 0, "own": 0, "drop": 0, "tail": 0, "v6": 0}   # 计数，自测用

var g
var _parent: WeakRef
var r:                          # fx_pxplane。它拿着本对象，这边只记弱引用：两边都强引用就成环，每局整套帧条表都留在内存里（12-29，docs/50 §55）
	get:
		return _parent.get_ref()
var clk := 0.0
var _n := 0
var _id := 0
var _tr := {}                   # 编号 → [弹, 最后一件, 首见时刻, 第几次收集见到]
var _gh: Array = []             # 退场的件 {it, t0, T, S, A, m 压色, b / ek / ef 或 p, y, oid}
var _fl: Array = []             # 出手点圆团 {p, c, t0, y, oid}
var _ec: EdgeCanvas = null


func _init(px) -> void:
	_parent = weakref(px)
	g = px.g


static func live() -> bool:
	return Bal.v("render/fx_edge", 1.0) > 0.0


## 末帧还亮、要收一下的一次性帧条。set 取 "px"（转平面）或 "v6"（vfx.fx_sprite）
static func tail(set: String, k: String) -> bool:
	if not _tab_read:
		_tab_read = true
		var d = JSON.parse_string(FileAccess.get_file_as_string(TAB))
		if d is Dictionary:
			for s in ["px", "v6"]:
				var m := {}
				for q in d.get(s, []):
					m[str(q)] = true
				_tab[s] = m
	return (_tab.get(set, {}) as Dictionary).has(k)


## u：0 = 刚开始，1 = 结束 → 一级一级的值
static func step_of(tab: Array, u: float) -> float:
	return float(tab[clampi(int(u * float(tab.size())), 0, tab.size() - 1)])


## 我方弹这一帧的件都在 out 里了：认新的、认没了的，补上退场和出手点
func collect(out: Array) -> void:
	on = live()
	if not on:
		if not _tr.is_empty() or not _gh.is_empty() or not _fl.is_empty():
			_tr.clear()
			_gh.clear()
			_fl.clear()
		return
	clk += clampf(g.get_process_delta_time(), 0.0, 0.1)
	_n += 1
	var seen := 0
	var cut: Array = []
	for i in out.size():
		var it: Dictionary = out[i]
		var b = it.get("eo")
		if b == null:
			continue
		if b.has("_eout"):   # 被上限挤掉、已经退过场的：不再冒出来
			cut.append(i)
			continue
		var id: int = int(b.get("_eid", 0))
		var t = _tr.get(id)
		if t == null or not is_same(t[0], b):
			_id += 1
			id = _id
			b["_eid"] = id
			t = [b, it, clk, _n]
			_tr[id] = t
			stat["in"] += 1
			if it.get("em", true) and not it.has("wv"):
				_flash(it)
		else:
			t[1] = it
			t[3] = _n
		seen += 1
		var age: float = clk - float(t[2])
		if age < IN_T:
			it["eu"] = age / IN_T
	for i in range(cut.size() - 1, -1, -1):
		out.remove_at(cut[i])
	if _tr.size() > seen:
		for id in _tr.keys():
			var t: Array = _tr[id]
			if int(t[3]) != _n:
				_tr.erase(id)
				_gone(t)
	if not _gh.is_empty():
		_gh = _gh.filter(func(q): return clk - float(q.t0) < float(q.T))
		for q in _gh:
			out.append({"edge": q, "gy": q.y, "oid": q.oid})
	if not _fl.is_empty():
		_fl = _fl.filter(func(q): return clk - float(q.t0) < FLASH_T)
		for q in _fl:
			out.append({"edge": q, "gy": q.y, "oid": q.oid})


## 几道剑气合成一件画的（星熊、德克萨斯）：同一次出手的几道共用一本小字典当「这一件」
static func rep(qs: Array, life: float) -> Dictionary:
	var d = null
	for q in qs:
		if q.has("_erep"):
			d = q._erep
			break
	if d == null:
		d = {}
	for q in qs:
		q["_erep"] = d
	d["life"] = life
	return d


static func _at(it: Dictionary) -> Vector2:
	if it.has("ek"):
		return (it.eo[it.ek] as Vector2) + (it.get("ef", Vector2.ZERO) as Vector2)
	return it.get("ep", it.get("gp", Vector2.ZERO))


func _light_of(it: Dictionary) -> Color:
	var o = it.get("o")
	if o != null and is_instance_valid(o):
		var c = load("res://scripts/render/fx_recipe.gd").of(g).pal(o).get("light")
		if c is Color:
			var m: float = maxf(0.01, maxf(c.r, maxf(c.g, c.b)))
			return Color(c.r / m, c.g / m, c.b / m)
	return Color(0.85, 0.9, 1.0)


func _seen(p: Vector2) -> bool:
	return g.world == null or g.world.view_rect(32.0).has_point(p)


## 这一处刚放出来的画面（命中火花、枪口焰……）：有就不再叠一层
func _own_near(p: Vector2) -> bool:
	var ups: Array = r._upright_items
	for i in range(ups.size() - 1, maxi(-1, ups.size() - 25), -1):
		var q: Dictionary = ups[i]
		if g.t - float(q.t0) > 0.05:
			break
		var a = q.get("gp", q.get("at", q.get("c")))
		if a is Vector2 and (a as Vector2).distance_squared_to(p) < NEAR * NEAR:
			return true
	return false


func _flash(it: Dictionary) -> void:
	var p: Vector2 = _at(it)
	if not _seen(p) or _fl.size() >= 12 or _own_near(p):
		return
	for q in _fl:   # 一次打出好几颗：同一处只亮一团
		if (q.p as Vector2).distance_squared_to(p) < 400.0:
			return
	var c := Color(0.7, 0.75, 0.85)
	var hot := Color(1.0, 1.0, 1.0)
	var o = it.get("o")
	if o != null and is_instance_valid(o):
		var pl: Dictionary = load("res://scripts/render/fx_recipe.gd").of(g).pal(o)
		if pl.has("main"):
			c = (pl.main as Color).lerp(pl.light, 0.5)
			hot = pl.hot
	_fl.append({"p": p, "c": c, "h": hot, "t0": clk, "y": r.sort_key(it) - 0.5, "oid": it.get("oid", "")})


func _gone(t: Array) -> void:
	var it: Dictionary = t[1]
	var b: Dictionary = t[0]
	var T: float = float(it.get("et", OUT_T))
	b["_eout"] = true
	if T <= 0.0 or _gh.size() >= GHOST_MAX:
		return
	var p: Vector2 = _at(it)
	if not _seen(p):
		return
	var flying: bool = float(b.get("life", 0.0)) > 0.0   # 还在飞、被上限挤掉的
	if not flying and _own_near(p):
		stat["own"] += 1
		return
	stat["out"] += 1
	it.erase("eu")
	var c: Color = _light_of(it)
	var wv: bool = it.has("wv")
	var k: float = 0.9 if wv else 0.76
	_gh.append({"it": it, "t0": clk, "T": T, "S": WV_OUT_S if wv else OUT_S, "A": OUT_A, "m": Color(c.r * k, c.g * k, c.b * k), "y": r.sort_key(it), "oid": it.get("oid", "")})


## 满了要丢掉的那一件（立起件）：两拍里淡掉。大小、颜色不动
func retire(it: Dictionary) -> void:
	if not on or _gh.size() >= GHOST_MAX:
		return
	stat["drop"] += 1
	it.erase("eu")
	_gh.append({"it": it, "t0": clk, "T": DROP_T, "S": [1.0], "A": DROP_A, "m": Color.WHITE, "y": r.sort_key(it), "oid": it.get("oid", "")})


## 地面件没有统一的画法入口：标上时刻，画的时候各自乘 drop_a()，两拍后由所在的表清掉
func drop_a(it: Dictionary) -> float:
	var x = it.get("_xt")
	return 1.0 if x == null else step_of(DROP_A, (g.t - float(x)) / DROP_T)


func dropped(it: Dictionary) -> bool:
	return it.has("_xt") and g.t - float(it._xt) >= DROP_T


## 刚出现的弹（件里有 eu）
func draw_young(ci, it: Dictionary) -> void:
	var u: float = it.eu
	it.erase("eu")
	var s: Array = WV_IN_S if it.has("wv") else (HV_IN_S if it.has("hv") else IN_S)
	var a: Array = WV_IN_A if it.has("wv") else (HV_IN_A if it.has("hv") else IN_A)
	_draw(ci, it, _at(it), step_of(s, u), step_of(a, u), Color.WHITE)


func draw(ci, q: Dictionary) -> void:
	if q.has("it"):
		var u: float = (clk - float(q.t0)) / float(q.T)
		var n0: int = g.glow_next.size()
		_draw(ci, q.it, _at(q.it), step_of(q.S, u), step_of(q.A, u), q.m)
		g.glow_next.resize(n0)   # 退场的不发光
		return
	var k: float = (clk - float(q.t0)) / FLASH_T
	var rr: int = int(step_of(FLASH_R, k))
	var c: Color = q.c
	var p: Vector2 = r._snap(q.p)
	_disc(ci, p, rr, Color(c.r, c.g, c.b, step_of([0.95, 0.7, 0.4], k)))
	if rr > 1:
		_disc(ci, p, rr - 2, Color(q.h, 0.9 - 0.4 * k))


## 硬边圆：按行一条一条画，一格 = 1 美术像素
func _disc(ci, p: Vector2, rr: int, c: Color) -> void:
	var px: float = g.PX
	for y in range(-rr, rr + 1):
		var w: int = int(sqrt(float(rr * rr + rr - y * y))) if rr > 1 else rr - absi(y)
		ci.draw_rect(Rect2(p + Vector2(-w, y) * px, Vector2(float(w * 2 + 1) * px, px)), c)


func _draw(ci, it: Dictionary, at: Vector2, sc: float, a: float, m: Color) -> void:
	if _ec == null:
		_ec = EdgeCanvas.new(g)
	_ec.aim(ci, at, sc, a, m)
	r.draw_sorted(g, _ec, it)
	_ec.done()

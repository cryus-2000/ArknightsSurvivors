extends Node
## 转平面开着时不漏画（docs/449 §10）：离队那一刻，塞雷娅立着的晶柱、维什戴尔的魂灵之影、凯尔希 / 浊心斯卡蒂的召唤物都要有退场画面
## （图鉴演示每段重建干员，不播，用户 10-24）；逻各斯「墓志铭」的大咒文爆开要有画面；拉普兰德的反斩被「狼魂」那一道用掉时要画大剑气。
## 快检的无界面局转平面是关的（headless_batch），旧画法照画，这类漏画在别的测试里看不出来；这里把当帧当成开着。
## godot --headless --path game res://tests/plane_gaps_test.tscn -- --balance --seed=1 --op=texas
## 全部通过时打印 "PLANE GAPS failures=0"。

const DT := 1.0 / 60.0


## 只记画了哪些帧条
class Strips extends RefCounted:
	var g
	var seen: Array = []

	func _draw_strip(_ci, k: String, _fi: int, _gp: Vector2, _flip: bool, _once: bool, _mod := Color.WHITE, _emit := true) -> void:
		seen.append(k)

	func draw_rect(_r: Rect2, _c: Color) -> void:
		pass

	func frame_of(_t: float) -> int:
		return 0

	func items_for(_id: String) -> Array:
		return []

	func tier(_o) -> int:
		return 2

	func _wpos(w: Dictionary, _store = null) -> Vector2:
		return w.pos

	func has(head: String) -> bool:
		return seen.any(func(k): return str(k).begins_with(head))


var g
var px
var frames := 0
var n := 0
var fails := 0


func ok(cond: bool, what: String) -> void:
	n += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", what)


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)


func _process(_d: float) -> void:
	frames += 1
	if frames != 5:
		return
	set_process(false)
	g.set_process(false)
	g.state = g.S.PLAY
	g.t = 60.0
	px = preload("res://scripts/render/fx_pxplane.gd").of(g)
	px._mode_frame = Engine.get_process_frames()   # 两个开关都是每帧读一次；整个测试在这一帧里跑完
	px._mode = 1
	var rcp = preload("res://scripts/render/fx_recipe.gd").of(g)
	rcp._on_frame = px._mode_frame
	rcp._on = true
	for demo in [false, true]:
		_saria(demo)
		_wisadel(demo)
		_summon("kaltsit", demo)
		_summon("skalter", demo)
	_logos()
	_lappland()
	print("%d checks, %d failed" % [n, fails])
	print("PLANE GAPS failures=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _join(cid: String):
	for e in g.enemies:
		e.dead = true
	g.enemies = []
	g.enemies_sys.build_grid()
	g.squad.add(cid, false)
	var o = g.squad.get_op(cid)
	for k in 12:   # 推到精二：魂灵之影、海嗣都在精二给
		var nd: Dictionary = o.next_node()
		if nd.is_empty():
			break
		var chs: Dictionary = o.elite_choices(nd) if nd.get("type", "") == "elite" else {}
		o.advance(o.bot_route(nd) if o.needs_route() else (str(chs.keys()[0]) if not chs.is_empty() else ""))
	o.pos = g.ppos
	return o


func _run(o, sec: float) -> void:
	for k in int(sec / DT):
		g.t += DT
		o.follow(DT, g.ppos)
		o.update(DT)


## 离队，返回这一下新进 g.fx 的件
func _leave(cid: String, demo: bool) -> Array:
	px.items = []
	g.fx.clear()
	g.demo_op = cid if demo else ""
	g.squad.remove(cid)
	g.demo_op = ""
	return g.fx.duplicate()


func _saria(demo: bool) -> void:
	var o = _join("saria")
	o.sp = [-10000.0, -10000.0, -10000.0]
	o.sp[2] = o.sp_need(2)
	o.start_skill(Vector2.INF, 2)
	_run(o, 1.7)
	var up: int = o.hw.sa.slots.filter(func(s): return int(s.st) <= 1).size()
	_leave("saria", demo)
	var brk: int = px.items.filter(func(it): return str(it.k).begins_with("sa_cal") and str(it.k).ends_with("_brk")).size()
	ok(up == 10 and brk == (0 if demo else up), "塞雷娅离队：%d 根晶柱立着，%s（实得 %d 件）" % [up, "演示不播碎裂" if demo else "每根都碎一次", brk])
	o = _join("saria")
	load("res://scripts/characters/blocks/seg_saria.gd")._h4_pillars_raise(o, {"n": 6, "life": 3.0}, g.ppos)
	var posts: int = o.hw.sa.crystals.posts.size()
	_leave("saria", demo)
	brk = px.items.filter(func(it): return str(it.k).begins_with("sa_pil") and str(it.k).ends_with("_brk")).size()
	ok(posts == 6 and brk == (0 if demo else posts), "塞雷娅离队：晶柱环 %d 根立着，%s（实得 %d 件）" % [posts, "演示不播碎裂" if demo else "每根都碎一次", brk])


func _wisadel(demo: bool) -> void:
	var o = _join("wisadel")
	_run(o, 0.5)
	var souls: int = o.hw.get("wd", {}).get("souls", []).size()
	var die: int = _leave("wisadel", demo).filter(func(f): return str(f.get("name", "")) == "op_wisadel_soul_native_die").size()
	ok(souls > 0 and die == (0 if demo else souls), "维什戴尔离队：%d 个魂灵之影，%s（实得 %d）" % [souls, "演示不播消散" if demo else "每个都播消散", die])


func _summon(cid: String, demo: bool) -> void:
	var o = _join(cid)
	_run(o, 0.5)
	var k: int = o.sm.get("list", []).size()
	var out: Array = _leave(cid, demo).filter(func(f): return str(f.kind) == "warp_out")
	ok(k > 0 and out.size() == (0 if demo else k + 1), "%s 离队：本人 + %d 个召唤物%s（实得 %d）" % [cid, k, "，演示都不播" if demo else "都就地解散", out.size()])


func _logos() -> void:
	var o = _join("logos")
	var b: Dictionary = o.B.attack.then[0].on_exec[0].duplicate(true)
	b.erase("cond")   # 节点「墓志铭」的条件：只看爆开这一下
	o._exec_list([b], g.ppos + Vector2(120, 0))
	ok(o.hw.pools.size() == 1, "墓志铭大咒文放下了（%d）" % o.hw.pools.size())
	var at: Vector2 = o.hw.pools[0].pos if not o.hw.pools.is_empty() else Vector2.INF
	px.cues.clear()
	_run(o, 0.6)
	ok(not _burst_at(at), "还没到时不画")
	_run(o, 0.9)
	ok(o.hw.pools.is_empty(), "到时爆开")
	ok(_burst_at(at), "爆开在原处画他自己的处决画面（墨柱 + 咒文链 + 地上的墨）")
	ok(px.cues.is_empty(), "不另画圆环（%d）" % px.cues.size())


## 大咒文爆开的画面：立着的和贴地的两张都在 at
func _burst_at(at: Vector2) -> bool:
	var ks: Array = px.items.filter(func(i): return (i.gp as Vector2).distance_to(at) <= 4.0 if i.has("gp") else false).map(func(i): return str(i.k))
	return ks.any(func(k): return k.begins_with("lg_exec_") and k.ends_with("_up")) and ks.any(func(k): return k.begins_with("lg_exec_") and k.ends_with("_gd"))


func _lappland() -> void:
	var o = _join("lappland")
	var seen := Strips.new()
	seen.g = g
	var lp = load("res://scripts/render/fx_pxplane_lp.gd").new(seen)
	for big in [true, false]:
		var w := {"b": {"src": "狼魂", "ll": true}, "big": big, "dir": Vector2.RIGHT, "pos": g.ppos, "max": 300.0, "dist": 0.0}
		o.hw.waves = [w]
		seen.seen.clear()
		lp.draw_floor(o)
		lp._draw_wave(seen, {"w": w, "t": 2, "gp": g.ppos})
		ok(seen.has("lp_qi_big") == big and seen.has("lp_qish_big") == big and seen.has("lp_wolf") != big, "狼魂那一道%s（画了 %s）" % ["用掉反斩：大剑气 + 大影子" if big else "平时：狼首弹、没有影子", seen.seen])
	o.hw.waves = []

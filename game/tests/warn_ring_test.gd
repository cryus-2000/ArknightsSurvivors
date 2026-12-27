extends Node
## 小圆预警存着用的那份（themes/sami/mech/warn_ring.gd，docs/449 §13）要和逐个画的一样：
## 圆心在格子上、倒计时正好走到一档中间、花样号在 PAT 以内时，实底每一团（哪张图、多大、放哪、多浓）、两道边的每个顶点和颜色都相同。
## 再查：同一种只算一次；几十个圈的实底合成一次提交；画质换档以后线宽跟着变；大圈照旧逐个画；
## 刚出来还没有实底的那几帧，两道边当帧就交；攒着的圈在后出的招之前交。
## 扇形预警的实底也只算一次（12-25，mech_fx._cone_blobs）：每一团都要和每帧现算的一样，朝向、半径一变就得重算。
##   godot --headless --path game res://tests/warn_ring_test.tscn -- --theme=sami
## 通过时打印 "WARN RING failures=0"。
const Ring = preload("res://themes/sami/mech/warn_ring.gd")

const TriBatch = preload("res://scripts/render/tri_batch.gd")

var g
var fx
var fails := 0


class Cv:
	extends Node2D
	var l: Array = []
	@warning_ignore("native_method_override")
	func draw_texture_rect(t: Texture2D, r: Rect2, _tile: bool, m := Color.WHITE, _tr := false) -> void:
		l.append([t, r, m])


class Wd:
	var _tbb := TriBatch.new()
	var ring = null
	var late := false   # 画别的招时，圈还攒着没交
	func tb_quad(_a, _b, _c, _d, _col) -> void:
		late = late or ring != null and not ring.epts.is_empty()
	func tb_poly(_p, _col) -> void:
		late = late or ring != null and not ring.epts.is_empty()
	func tb_line(a: Vector2, b: Vector2, c: Color, w := 1.0) -> void:
		_tbb.line_q(a, b, c, w)
	func tb_flush() -> void:
		pass


func _ready() -> void:
	Cfg.character_id = "mizuki"
	AudioServer.set_bus_mute(0, true)
	g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.set_process(false)
	fx = g.mech("fx")
	var gy: float = g.combat.GROUND_Y
	var cv := Cv.new()
	add_child(cv)
	for wp in [4, 6]:
		fx.wpal = wp
		for cell in [0.0, 2.0]:
			for r in ([20.0, 24.0, 30.0, 40.0, 44.0, 45.0, 60.0] if wp == 4 else [40.0]):
				for sd in Ring.PAT:
					for i in Ring.KN:
						_cmp(cv, r, sd, i, gy, cell, i % 5 == 4)
	fx.wpal = 4
	_once(cv, gy)
	_big(cv, gy)
	_order(cv, gy)
	_cone(cv)
	fx.wpal = 0
	cv.free()
	print("WARN RING failures=%d" % fails)
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if fails > 0 else 0)


func _ck(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		if fails <= 12:
			print("FAIL ", what)


func _t(p: Vector2, r: float, k: float) -> Dictionary:
	return {"pos": p, "r": r, "dur": 1.0, "t": k}


## 两种画法各画一个，逐项比
func _cmp(cv: Cv, r: float, sd: int, i: int, gy: float, cell: float, fl: bool) -> void:
	var k: float = Ring.mid(i)
	var p: Vector2 = Ring.FAR + Vector2(38.0, -112.0)
	var tag := "半径 %d 花样 %d 第 %d 档 配色 %d 格 %d" % [int(r), sd, i, fx.wpal, int(cell)]
	var a := Wd.new()
	var b := Wd.new()
	for w in [a, b]:
		w._tbb.cell = cell
		w._tbb.min_w = 2.0
	var ring = Ring.new()
	ring.add(fx, b, cv, p, r, k, sd, fl, gy)
	b._tbb.pts.append_array(ring.epts)
	b._tbb.cols.append_array(ring.ecols)
	cv.l.clear()
	fx.rings_on = false
	# 闪不闪由剩余时间定（最后 0.15 秒、时刻落在亮的那一拍）：要闪就取 0.1 秒的预警，不闪取 10 秒的
	var t: Dictionary = _t(p, r, k)
	t.dur = 0.1 if fl else 10.0
	t.t = t.dur * k
	fx._blast_warn(a, cv, t, k, sd, 1000.01)
	fx.rings_on = true
	_ck(a._tbb.pts == b._tbb.pts, tag + "：两道边的点")
	_ck(a._tbb.cols == b._tbb.cols, tag + "：两道边的颜色")
	var n: int = cv.l.size()
	_ck(ring.pts.size() == n * 6, tag + "：实底 %d 团，存的 %d 团" % [n, ring.pts.size() / 6])
	if ring.pts.size() != n * 6:
		return
	for j in n:
		var q: Array = cv.l[j]
		var h: int = -1
		for x in 4:
			if fx._wblob(x) == q[0]:
				h = x
		var tl: Vector2 = ring.pts[j * 6]
		var br: Vector2 = ring.pts[j * 6 + 2]
		var rc: Rect2 = q[1]
		if tl != rc.position or not br.is_equal_approx(rc.end) or not is_equal_approx(ring.uv[j * 6].x, h * 0.25) or not is_equal_approx(ring.uv[j * 6 + 2].x, (h + 1) * 0.25) \
				or ring.uv[j * 6].y != 0.0 or ring.uv[j * 6 + 2].y != 1.0 or absf(ring.cols[j * 6].a - (q[2] as Color).a) > 0.0001:
			_ck(false, tag + "：第 %d 团" % j)
			return


func _once(cv: Cv, gy: float) -> void:
	var ring = Ring.new()
	var w := Wd.new()
	for j in 60:
		ring.add(fx, w, cv, Vector2(j * 90, j * 7), 40.0, 0.5, j * 37, false, gy)
	_ck(ring.sets.size() == 1, "同一个半径只存一份")
	var made := 0
	for s in ring.sets[40.0]:
		for x in s["in"]:
			made += 1 if x != null else 0
	_ck(made == Ring.PAT, "六十个圈只算 %d 种，算了 %d" % [Ring.PAT, made])
	var n: int = ring.epts.size()
	ring.flush(w, cv)
	_ck(ring.pts.is_empty() and ring.uv.is_empty() and ring.cols.is_empty() and ring.epts.is_empty() and ring.ecols.is_empty(), "提交以后清空")
	_ck(w._tbb.pts.size() == n and w._tbb.cols.size() == n, "两道边交给 w 的批")
	w._tbb.cell = 2.0
	ring.add(fx, w, cv, Vector2.ZERO, 40.0, 0.5, 0, false, gy)
	made = 0
	for s in ring.sets[40.0]:
		for x in s["in"]:
			made += 1 if x != null else 0
	_ck(made == 1, "格长变了要重算")


## 谁先交
func _order(cv: Cv, gy: float) -> void:
	for r in [20.0, 40.0, 60.0]:
		for sd in Ring.PAT:
			var ring = Ring.new()
			var w := Wd.new()
			ring.add(fx, w, cv, Vector2.ZERO, r, 0.01, sd, false, gy)
			ring.flush(w, cv)
			_ck(ring.epts.is_empty() and ring.ecols.is_empty() and not w._tbb.pts.is_empty(), "半径 %d 花样 %d 刚出来：两道边当帧就交" % [int(r), sd])
	var w := Wd.new()
	w.ring = fx.rings
	var own := {"type": "will", "id": 1, "pos": Vector2.ZERO, "dead": false}
	fx.rings_hold = true
	fx._warn_final(w, cv, {"shape": "circle", "pos": Vector2.ZERO, "r": 40.0, "dur": 0.9, "t": 0.5, "dmg": 10.0, "skin": "sami_blade", "skin0": "ice_lance", "owner": own}, 0.55, 5, "will")
	_ck(not fx.rings.epts.is_empty(), "意志连着的圈攒着一起交")
	fx._warn_final(w, cv, {"shape": "line", "pos": Vector2(-60, 0), "ang": 0.0, "len": 200.0, "wid": 24.0, "dur": 0.8, "t": 0.3, "dmg": 10.0, "skin": "sami_blade", "skin0": "", "owner": own}, 0.38, 5, "will")
	fx.rings_hold = false
	_ck(not w.late and fx.rings.epts.is_empty(), "后出的鹿角画之前，攒着的圈先交")


## 大圈不存，照旧逐个画
func _big(cv: Cv, _gy: float) -> void:
	var w := Wd.new()
	cv.l.clear()
	var n: int = fx.rings.sets.size()
	fx._blast_warn(w, cv, _t(Vector2(300, 300), 130.0, 0.5), 0.5, 5, 1000.01)
	_ck(cv.l.size() > 40 and fx.rings.sets.size() == n, "半径 130 照旧逐个画")
	cv.l.clear()
	fx._blast_warn(w, cv, _t(Vector2(300, 300), 40.0, 0.5), 0.5, 5, 1000.01)
	_ck(cv.l.is_empty() and fx.rings.sets.has(40.0) and fx.rings.pts.is_empty(), "半径 40 走存着的那份，当场提交")


## 扇形的实底：和逐格现算的逐团比；只是倒计时在走就用存着的那份，朝向 / 半径变了要重算（不重算，画出来的扇形会和判定错开）
func _cone(cv: Cv) -> void:
	var t := {"pos": Vector2(-310.0, 140.0), "dur": 10.0}
	var old = null
	for v in [[0.03, 0.4, 230.0, 0.6, false], [0.1, 0.4, 230.0, 0.6, true], [0.8, 0.4, 230.0, 0.6, true], [0.8, 2.9, 230.0, 0.6, false], [0.8, 2.9, 150.0, 0.6, false], [0.8, 2.9, 150.0, 1.3, false]]:
		var k: float = v[0]
		t.merge({"t": 10.0 * k, "ang": v[1], "r": v[2], "half": v[3]}, true)
		var tag := "扇形 朝向 %.1f 半径 %d 半角 %.1f 走到 %.2f" % [v[1], int(v[2]), v[3], k]
		cv.l.clear()
		fx._area_warn(Wd.new(), cv, t, "cone", k, 77, 1000.01)
		var want: Array = _cone_ref(t, k, 77)
		_ck(want.size() > (0 if k < 0.2 else 10) and cv.l == want, tag + "：实底 %d 团，现算 %d 团" % [cv.l.size(), want.size()])
		_ck(is_same(old, t.cone_c) == v[4], tag + ("：没变就不重算" if v[4] else "：变了要重算"))
		old = t.cone_c
	# 重算只扫扇形的外框：转一圈，宽的窄的都要和全扫的一样
	for i in 48:
		t.merge({"t": 10.0, "ang": -3.3 + 0.14 * i, "r": [90.0, 230.0, 440.0][i % 3], "half": [0.2, 0.8, 1.6, 3.2][i % 4]}, true)
		cv.l.clear()
		fx._area_warn(Wd.new(), cv, t, "cone", 1.0, 77 + i, 1000.01)
		_ck(cv.l == _cone_ref(t, 1.0, 77 + i), "扇形 朝向 %.2f 半径 %d 半角 %.1f：重算的和全扫的一样" % [t.ang, int(t.r), t.half])


## 逐格现算（存一份之前每帧都这么扫一遍）
func _cone_ref(t: Dictionary, k: float, sd: int) -> Array:
	var out: Array = []
	var n: int = int(ceil(t.r / 26.0))
	for iy in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var hs: int = absi(hash(Vector2i(sd + ix * 31, iy)))
			var off := Vector2(float(ix) * 26.0 + float(hs % 11) - 5.0, float(iy) * 26.0 + float((hs >> 4) % 11) - 5.0)
			var ln: float = off.length()
			var da: float = absf(angle_difference(off.angle(), t.ang)) if ln > 1.0 else 0.0
			if ln > t.r or ln / t.r > clampf(k * 4.0, 0.0, 1.0) or da > t.half:
				continue
			var sz: float = minf(26.0 * (2.1 + float((hs >> 8) % 40) / 100.0) * (1.0 - 0.3 * ln / t.r), minf(t.r - ln, ln * sin(t.half - da) + 8.0) * 2.0 + 14.0)
			if sz >= 8.0:
				out.append([fx._wblob(hs), Rect2(fx._snap(t.pos + off - Vector2(sz, sz) * 0.5), Vector2(sz, sz)), Color(1, 1, 1, (0.45 + 0.35 * k) * (0.75 + 0.5 * float((hs >> 12) % 5) / 4.0))])
	return out

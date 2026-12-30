extends Node
const Draw = preload("res://scripts/render/boss_attack_draw.gd")
var squad = null
var failures := 0
var mask_shift := 0.0
class Recorder:
	extends RefCounted
	var quads: Array = []
	var capture := true
	func tb_quad(a,b,c,d,_col):
		if capture: quads.append([a,b,c,d])
	func tb_arc(_a,_b,_c,_d,_e,_f,_g,_h): pass
func ok(b: bool, label: String):
	if not b:
		failures += 1
		printerr("FAIL: ", label)
func draw_mask_fixture(canvas):
	canvas.draw_circle(Vector2(80.25 + mask_shift, 65.75), 27.0, Color(0.2,0.7,1.0,0.6))
	canvas.draw_rect(Rect2(100.5 + mask_shift,50.5,16.5,45.5),Color(1,0.1,0.2,0.3))
func frames():
	for i in 4: await get_tree().process_frame

func check_pixel_fx_culling() -> void:
	var px = preload("res://scripts/render/fx_pxplane.gd").new()
	px.g = {"t": 1.0, "PX": 2.0, "optical_on": true, "optical_lo": false, "glow_next": []}
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 64)
	add_child(vp)
	var target := Node2D.new()
	vp.add_child(target)
	var cv = preload("res://scripts/characters/batch_canvas.gd").new(target)
	cv.active = true
	cv.mute = true
	var entry := {"w": 8, "h": 4, "ox": 1, "oy": 2, "n": 1, "emit": [[[1, 1, "ffffff"]]]}
	for k in ["pool_gd", "ey_ball_lava_d0", "raw_blade", "tx_raw_line", "missing_strip"]:
		px.meta[k] = entry
	var edge := Vector2(108, 20)
	var far := Vector2(300, 20)
	cv.active = false
	ok(px._strip_in_view(cv, Rect2(far, Vector2.ONE), true) and px._strip_in_view(target, Rect2(far, Vector2.ONE), true),
		"untracked inherited draw transforms remain visible")
	cv.active = true
	px._draw_strip(cv, "pool_gd", 0, edge, false, true)
	ok(not px.tex.has("pool_gd") and px.g.glow_next.size() == 1, "cold offscreen sprite queues original glow without loading")
	px._draw_strip(cv, "missing_strip", 0, far, true, true)
	ok(px.g.glow_next.size() == 1 and px.tex.is_empty(), "missing offscreen source never emits")
	px._draw_strip(cv, "pool_gd", -1, edge, true, true)
	ok(px.tex.is_empty() and px.g.glow_next.size() == 1, "unstarted visible sprite stays cold")
	px._draw_strip(cv, "pool_gd", 0, edge, true, true)
	ok(px.tex.has("pool_gd") and px.g.glow_next.size() == 2, "mirrored asymmetric origin reaches the left edge of the frame")
	px.g.t = 63.0
	px._emit_n = px.EMIT_CAP - 1
	px._draw_strip(cv, "pool_gd", 0, far, true, true)
	ok(px._tex_t["pool_gd"] == 1.0 and px._emit_n == px.EMIT_CAP, "hidden hot strip keeps its old lifetime and claims its glow budget")
	px._tex_evict()
	ok(not px.tex.has("pool_gd"), "hidden hot strip can expire")
	vp.canvas_transform = Transform2D(0.0, Vector2(-260, 0))
	px._draw_strip(cv, "pool_gd", 0, far, false, true)
	ok(px.tex.has("pool_gd") and px.g.glow_next.size() == 3, "same-frame camera move reloads sprite without exceeding glow budget")
	vp.canvas_transform = Transform2D.IDENTITY
	cv.xf = Transform2D(0.0, Vector2(-260, 0))
	px.g.t = 64.0
	px._draw_strip(cv, "pool_gd", 0, far, false, true)
	ok(px._tex_t["pool_gd"] == 64.0, "unflipped strip inherits active batch transform")
	px._draw_raw(cv, "raw_blade", 0, far, PI / 2.0, -2.0)
	ok(not px.tex.has("raw_blade") and cv.xf == Transform2D.IDENTITY, "offscreen raw strip stays cold and restores prior transform")
	cv.xf = Transform2D(0.0, Vector2(8, 4))
	px._draw_raw(cv, "missing_strip", 0, far, 0.0, 2.0)
	ok(cv.xf.origin == Vector2(8, 4), "missing strip preserves caller transform")
	px._draw_raw(cv, "raw_blade", 0, Vector2(98, 20), PI / 2.0, -2.0)
	ok(px.tex.has("raw_blade"), "rotated negative-scale corner enters viewport")
	px._ey_strip_rot(cv, "ey_ball_lava_d0", 0, far, true, PI / 2.0, 0, 0.6)
	ok(not px.tex.has("ey_ball_lava_d0"), "offscreen stretched fireball stays cold")
	px._ey_strip_rot(cv, "ey_ball_lava_d0", 0, Vector2(40, 20), true, PI / 2.0, 0, 0.6)
	ok(px.tex.has("ey_ball_lava_d0") and cv.xf == Transform2D.IDENTITY, "visible stretched fireball restores batch matrix")
	var operator := {"id": "texas", "cv": cv}
	px._tx_draw_raw_lines(operator)
	ok(not px.tex.has("tx_raw_line"), "no active Texas line keeps strip cold")
	px.items = [{"ly": "rawln", "oid": "texas", "t0": px.g.t, "a": Vector2(-200, px.TX_H + 20), "b": Vector2(200, px.TX_H + 20)}]
	px._tx_draw_raw_lines(operator)
	ok(px.tex.has("tx_raw_line"), "line crossing screen loads with both endpoints outside")
	var low := SubViewport.new()
	low.size = Vector2i(60, 32)
	vp.add_child(low)
	low.canvas_transform = Transform2D(0.0, Vector2(0.5, 0.5), 0.0, Vector2.ZERO)
	px.g.optical_lo = true
	px.g.optical = {"lo_vp": low}
	px.g.t = 65.0
	px._draw_strip(cv, "pool_gd", 0, edge, false, true)
	ok(px._tex_t["pool_gd"] == 65.0, "low-resolution padded viewport keeps edge sprite")
	low.size = Vector2i(40, 32)
	px.g.t = 66.0
	px._draw_strip(cv, "pool_gd", 0, edge, false, true)
	ok(px._tex_t["pool_gd"] == 65.0, "same-frame low viewport resize invalidates bounds")
	vp.free()

func check_shield_and_marks() -> void:
	var world = preload("res://scripts/render/world.gd").new(null)
	var reference := preload("res://scripts/render/tri_batch.gd").new()
	for cell in [2.0, 0.0, 2.0, 2.0]:   # 画质切到「低」再切回来：细边跟着换画法
		world._tbb.cell = cell
		reference.cell = cell
		reference.min_w = world._tbb.min_w
		for radius in [34.0, 34.0, 37.5, 34.0]:
			for center in [Vector2(-91.625, 0.0), Vector2(850.75, -412.5)]:
				var col := Color(1.3, 0.85, 0.5, 0.38)
				world._shield_edge(center, radius, col)
				reference.arc_q(center, radius, 0.0, TAU, 2.0, col, 48)
	var same: bool = world._tbb.pts.size() == reference.pts.size()
	for i in mini(world._tbb.pts.size(), reference.pts.size()):
		same = same and (world._tbb.pts[i] as Vector2).distance_squared_to(reference.pts[i]) < 0.000001   # 一格宽时先算偏移再平移，末位舍入不同
	ok(same and world._tbb.cols == reference.cols, "translated shield preserves every vertex and color in order")
	var px = preload("res://scripts/render/fx_pxplane.gd").new()
	px.g = {"PX": 2.0}
	var wd := preload("res://scripts/render/fx_pxplane_wd.gd").new(px)
	for beat in range(-12, 24):
		for gift in [false, true]:
			var expanded := []
			var rows := wd._mark_rows(beat, gift)
			for row in rows:
				var rect: Rect2 = row[0]
				for x in int(rect.size.x / 2.0):
					expanded.append([rect.position / 2.0 + Vector2(x, 0), row[1]])
			ok(expanded == wd._mark(beat, gift) and rows.size() < expanded.size(),
				"mark rows retain ordered overdraw at beat %d gift %s" % [beat, gift])
	ok(wd._mark_runs.size() == 12, "mark geometry bounded across repeated beats")

## 一格宽的线（docs/449 §7）：低分辨率世界层会把顶点吸到整格上。环 / 弧每一段的两头，外扩量都要有一个分量够一格（吸附后不会收成零），
## 沿短轴量的厚度也都要够一格（哪一列 / 行都不缺像素）；两端都落在格子上的细斜线照旧不画
func check_thin_lines() -> void:
	const TB := preload("res://scripts/render/tri_batch.gd")
	# 负数 = 走 arc_q 的整圈。段数会按半径减（_ring_seg）：护盾 48 段、溟痕 36 段、准星 12–20 段都是照实际调用写的
	for c in [[16, 6.5], [16, 8.25], [16, 11.0], [16, 30.0], [24, 24.0], [36, 10.0], [36, 16.0], [36, 27.0], [36, 46.0], [12, 20.0], [20, 13.0], [18, 42.0], [-24, 34.0], [-48, 34.0], [-40, 26.0], [-32, 60.0]]:
		var tb := TB.new()
		tb.min_w = 2.0
		tb.cell = 2.0
		var seg: int = absi(c[0]) if c[0] == 16 else TB._ring_seg(absi(c[0]), c[1])
		if c[0] > 0:
			tb.ring_n(Vector2(3.3, -7.7), c[1], 1.5, Color.WHITE, seg)
		else:
			tb.arc_q(Vector2(3.3, -7.7), c[1], 0.0, TAU, 1.5, Color.WHITE, seg)
		var worst := INF
		for q in seg:
			var pi: Vector2 = tb.pts[q * 6]
			var po: Vector2 = tb.pts[q * 6 + 1]
			var no: Vector2 = tb.pts[q * 6 + 2]
			var ni: Vector2 = tb.pts[q * 6 + 5]
			var d: Vector2 = (ni + no - pi - po) * 0.5
			for e in [po - pi, no - ni]:
				worst = minf(worst, maxf(absf(e.x), absf(e.y)))
				worst = minf(worst, absf(e.y - e.x * d.y / d.x) if absf(d.x) >= absf(d.y) else absf(e.x - e.y * d.x / d.y))
		ok(tb.pts.size() == seg * 6 and worst > 1.999, "thin ring keeps one full cell everywhere: seg %d r %.1f worst %.3f" % [c[0], c[1], worst])
		var leaks := 0
		for k in 24:
			var at := Vector2(3.0 + fmod(k * 0.618034, 1.0) * 2.0, -8.0 + fmod(k * 0.754878, 1.0) * 2.0)   # 圆心落在一格里的不同位置
			tb.pts.clear()
			tb.cols.clear()
			if c[0] > 0:
				tb.ring_n(at, c[1], 1.5, Color.WHITE, c[0])
			else:
				tb.arc_q(at, c[1], 0.0, TAU, 1.5, Color.WHITE, -c[0])
			leaks += int(_ring_leaks(tb.pts, at, c[1]))
		ok(leaks == 0, "thin ring closes on the low-resolution grid: seg %d r %.1f leaks at %d of 24 centres" % [c[0], c[1], leaks])
	var ln := TB.new()
	ln.min_w = 2.0
	ln.cell = 2.0
	ln.line_q(Vector2(10, 20), Vector2(30, 26), Color.WHITE, 2.0)
	ok(ln.pts.is_empty(), "thin slanted line with both ends on the grid stays undrawn")
	ln.line_q(Vector2(10, 20), Vector2(30, 26), Color.WHITE, 4.0)
	ln.line_q(Vector2(10.5, 20), Vector2(30, 26), Color.WHITE, 2.0)
	ln.line_q(Vector2(10, 20), Vector2(30, 20), Color.WHITE, 2.0)
	ok(ln.pts.size() == 18, "thick, off-grid and axis-aligned lines are drawn")
	ln.grid_lines = true
	ln.line_q(Vector2(10, 20), Vector2(30, 26), Color.WHITE, 2.0)
	ok(ln.pts.size() == 24, "fx_line_axis = 2 draws on-grid thin lines too")
	ln.grid_lines = false
	ln.cell = 0.0
	ln.line_q(Vector2(10, 20), Vector2(30, 26), Color.WHITE, 2.0)
	ok(ln.pts.size() == 30, "without the low-resolution layer nothing is skipped")
	var world = preload("res://scripts/render/world.gd").new(null)
	ok(world._tbb.cell == 0.0, "thin-line drawing waits for the low-resolution layer")
	world.line_cell(true)
	var on: float = world._tbb.cell
	world.line_cell(false)
	ok(on == 2.0 and world._tbb.cell == 0.0, "thin-line drawing follows the low-resolution layer")


## 细环落到低分辨率画面上有没有断口：照低分辨率层的规则逐格画一遍（顶点落到整格、格心判内外），再从圆心往外漫，漫得出去就是断了。
## 上面量粗细的办法看不出段太短、两头落进同一格留下的缺口
func _ring_leaks(pts: PackedVector2Array, c: Vector2, r: float) -> bool:
	var n: int = int(r) + 10
	var mid := Vector2i(n / 2, n / 2)
	var off: Vector2i = mid - Vector2i((c * 0.5).floor())
	var on := PackedByteArray()
	on.resize(n * n)
	for i in range(0, pts.size(), 3):
		var p: Array = []
		for j in 3:
			p.append(Vector2i((pts[i + j] * 0.5 + Vector2(0.5, 0.5)).floor()) + off)
		var turn: int = (p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[1].y - p[0].y) * (p[2].x - p[0].x)
		if turn == 0:
			continue
		if turn < 0:
			p = [p[0], p[2], p[1]]
		for y in range(mini(p[0].y, mini(p[1].y, p[2].y)), maxi(p[0].y, maxi(p[1].y, p[2].y))):
			for x in range(mini(p[0].x, mini(p[1].x, p[2].x)), maxi(p[0].x, maxi(p[1].x, p[2].x))):
				var inside := true
				for j in 3:
					var a: Vector2i = p[j]
					var e: Vector2i = p[(j + 1) % 3] - a
					var k: int = e.x * (2 * (y - a.y) + 1) - e.y * (2 * (x - a.x) + 1)
					if k < 0 or (k == 0 and not (e.y < 0 or (e.y == 0 and e.x > 0))):   # 压在边上的格心：左边、上边算里面
						inside = false
						break
				if inside:
					on[y * n + x] = 1
	var todo: Array = [mid]
	on[mid.y * n + mid.x] = 2
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		if q.x == 0 or q.y == 0 or q.x == n - 1 or q.y == n - 1:
			return true
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var z: Vector2i = q + d
			if on[z.y * n + z.x] == 0:
				on[z.y * n + z.x] = 2
				todo.append(z)
	return false


## 画质「低」没有低分辨率世界层：斩线、冲击环逐行填，边都落在整格上，面积和多边形一致，几条色带互不重叠
func check_low_quality_fill() -> void:
	const PC := preload("res://scripts/render/px_cells.gd")
	const TB := preload("res://scripts/render/tri_batch.gd")
	for ang in [0.0, 0.4, PI * 0.5, 2.3, -1.1]:
		var soft := TB.new()
		var hard := TB.new()
		PC.lens(soft, Vector2(13.0, -5.0), Vector2.from_angle(ang), 180.0, 21.0, Color.WHITE, 0.5)
		PC.lens(hard, Vector2(13.0, -5.0), Vector2.from_angle(ang), 180.0, 21.0, Color.WHITE, 0.5, true)
		ok(_on_grid(hard.pts) and hard.cols.size() == hard.pts.size() and absf(_area(hard.pts) / _area(soft.pts) - 1.0) < 0.03,
			"row-filled slash matches the polygon at angle %.1f: %.0f vs %.0f" % [ang, _area(hard.pts), _area(soft.pts)])
	var ed := [201.0, 195.0, 191.0, 187.0, 185.0]
	var tb := TB.new()
	PC.band_rows(tb, Vector2(41.0, 7.0), ed, [Color.WHITE, Color.RED, Color.GREEN, Color.BLUE], 0.72, 2.0)
	var want: float = PI * 0.72 * (ed[0] * ed[0] - ed[4] * ed[4])
	ok(_on_grid(tb.pts) and tb.cols.size() == tb.pts.size() and absf(_area(tb.pts) / want - 1.0) < 0.03, "row-filled ring matches its bands: %.0f vs %.0f" % [_area(tb.pts), want])
	var seen := {}
	var twice := 0
	for i in range(0, tb.pts.size(), 6):   # 每行一条：左上角 i、右下角 i + 2
		for x in range(int(tb.pts[i].x), int(tb.pts[i + 2].x), 2):
			var k := Vector2i(x, int(tb.pts[i].y))
			twice += int(seen.has(k))
			seen[k] = true
	ok(twice == 0, "ring bands never overlap: %d cells twice" % twice)


func _on_grid(p: PackedVector2Array) -> bool:
	for v in p:
		if v != (v / 2.0).round() * 2.0:
			return false
	return not p.is_empty()


func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in range(0, p.size(), 3):
		s += absf((p[i + 1] - p[i]).cross(p[i + 2] - p[i])) * 0.5
	return s


## 浊心的圈存成整块网格画（docs/449 §11）：和逐点画的一样，存的张数有上限
class RingCanvas:
	extends "res://scripts/characters/batch_canvas.gd"
	var got: Array = []   # 逐点画：[顶点, 颜色]，按下标展开
	var put: Array = []   # 整块画：同上，已换到世界坐标
	var loose := false    # 不许存网格：走逐点画的退路，拿它当标准

	func mesh_ok() -> bool:
		return not loose and super()

	func add_tris(p: PackedVector2Array, c: PackedColorArray, i: PackedInt32Array) -> void:
		got.append(_flat(p, c, i, Transform2D.IDENTITY, 1.0))

	func put_mesh(m: Mesh, at: Transform2D, a := 1.0) -> void:
		if m != null:
			var s: Array = m.surface_get_arrays(0)
			var p := PackedVector2Array()
			for v in s[Mesh.ARRAY_VERTEX]:
				p.append(Vector2(v.x, v.y))
			put.append(_flat(p, s[Mesh.ARRAY_COLOR], s[Mesh.ARRAY_INDEX], at, a))

	func _flat(p: PackedVector2Array, c: PackedColorArray, i: PackedInt32Array, at: Transform2D, a: float) -> Array:
		var v := PackedVector2Array()
		var k := PackedColorArray()
		for j in i:
			v.append(at * p[j])
			var q: Color = c[j] if c.size() > 1 else c[0]
			k.append(Color(q.r, q.g, q.b, q.a * a))
		return [v, k]


## 接住 draw_rect，按 2 世界像素一格记下每格依次叠了哪些颜色
class RectCells:
	extends RefCounted
	var at := {}
	var n := 0

	func draw_rect(r: Rect2, c: Color, _filled := true, _w := -1.0) -> void:
		n += 1
		for y in roundi(r.size.y / 2.0):
			for x in roundi(r.size.x / 2.0):
				var k := Vector2i(roundi(r.position.x / 2.0) + x, roundi(r.position.y / 2.0) + y)
				at[k] = at.get(k, "") + "%.3f %.3f %.3f %.3f;" % [c.r, c.g, c.b, c.a]


func check_ring_mesh() -> void:
	const SK := preload("res://scripts/render/fx_pxplane_sk.gd")
	var px = preload("res://scripts/render/fx_pxplane.gd").new()
	px.g = {"t": 292.0 + 0.5 / 15.0, "PX": 2.0, "optical_on": true, "optical_lo": false, "glow_next": [], "world": {"fx_dim": 0.8, "lf_emit_k": 1.0}}
	var node := Node2D.new()
	add_child(node)
	var cv := RingCanvas.new(node)
	cv.active = true
	var n := 0
	for kind in SK.SK_BEATS:
		for f in int(SK.SK_BEATS[kind]):
			for i in 6 if kind == "wave" else 3:   # 声浪还有一种样式：大声浪
				var t: int = i % 3
				var it := {"skr": kind, "c": Vector2(118, -46), "r": 236.0, "tier": t, "t0": px.g.t - float(f) / 15.0}
				it.merge([{}, {"big": true}][i / 3])
				var sd: Array = SK.SK_SEED.get(kind, [0.0, 1])   # 断口花样落在存的那几种里，两种画法才是同一个图形（上面的时刻就是这么挑的）
				ok(int(it.t0 * float(sd[0])) % int(sd[1]) < SK.SK_SEEDS, "%s beat %d uses a stored pattern" % [kind, f])
				var res: Array = []
				for old in [true, false, false]:   # 逐点；整块（新存）；整块（取用）
					cv.loose = old
					px.g.glow_next = []
					px._emit_n = 0
					cv.got = []
					cv.put = []
					SK._sk_draw_gd(px, cv, null, it)
					res.append([_join(cv.got), _join(cv.put), px.g.glow_next.duplicate(true)])
				ok(res[1][0][0].is_empty() and res[2][0][0].is_empty() and not res[1][1][0].is_empty(), "%s beat %d tier %d drawn as one stored mesh" % [kind, f, t])
				ok(_same(res[0][0], res[1][1], 0.03) and _same(res[1][1], res[2][1], 0.0), "%s beat %d tier %d: stored mesh matches point-by-point" % [kind, f, t])
				ok(str(res[0][2]) == str(res[1][2]), "%s beat %d tier %d: same glow points" % [kind, f, t])
				n += 1
	ok(n == 144, "every ring kind, beat, tier and style compared: %d" % n)
	# 常驻的圈：转动交给变换，边线每个顶点离逐点画的不到一格；半径刚变的那一帧仍逐点画
	for st in [[false, false, false], [true, false, false], [false, true, false], [false, false, true]]:
		cv.loose = true
		cv.got = []
		cv.put = []
		SK._sk_domain(px, cv, Vector2(41.3, 17.9), 268.0, 2, st[0], st[1], 77.4, 0.0, st[2], "x")
		var want: Array = cv.got
		cv.loose = false
		for pass_i in 2:
			cv.got = []
			cv.put = []
			SK._sk_domain(px, cv, Vector2(41.3, 17.9), 268.0, 2, st[0], st[1], 77.4, 0.0, st[2], "a")
			ok(cv.put.is_empty() == (pass_i == 0), "zone waits one frame before storing %s" % [st])
		_turned(_join(want), _join(cv.put), "zone %s" % [st])
	# 连携「歌声」：两圈反着转，正在淡出
	var calls: Array = []
	for old in [true, false]:
		cv.loose = old
		cv.got = []
		cv.put = []
		SK._sk_draw_gd(px, cv, null, {"skr": "song", "c": Vector2(41.3, 17.9), "r": 230.0, "t0": px.g.t - 2.8})
		calls.append([_join(cv.got if old else cv.put), cv.put.size()])
	ok(calls[0][1] == 0 and calls[1][1] == 2, "song rings are two stored meshes: %d" % calls[1][1])
	_turned(calls[0][0], calls[1][0], "song")
	# 水柱、音符：同色格子合成一块，每格叠的颜色和逐格画的一样，发光点也一样（逐格的写法抄在 _column_cells / _note_glow 里当标准）
	for f in 8:
		for w in [3, 5, 9, 11]:
			for h in [6.0, 30.0, 96.0]:
				var one := RectCells.new()
				_column_cells(one, Vector2(140, 200), w, h, SK.SK_B, f)
				var cells := RectCells.new()
				px.g.glow_next = []
				SK._sk_column(px, cells, Vector2(140, 200), w, h, SK.SK_B, f)
				ok(one.at == cells.at and px.g.glow_next.is_empty() and cells.n <= one.n, "water column width %d height %d beat %d covers the same cells" % [w, h, f])
	for f in 2:
		for t in [0, 2]:
			var pat: Array = SK.SK_NOTE2 if t >= 2 else SK.SK_NOTE
			var glow: Array = []
			for old in [true, false]:
				px.g.glow_next = []
				px._emit_n = 0
				if old:
					_note_glow(px, pat, Vector2(60, 40), f, SK.SK_R)
				else:
					SK._sk_draw_up(px, cv, {"skr": "note", "c": Vector2(60, 40), "tier": t, "t0": px.g.t - float(f) / 15.0})
				var g2: Array = px.g.glow_next.map(func(e): return str(e))
				g2.sort()
				glow.append(g2)
			ok(glow[0] == glow[1] and not glow[0].is_empty(), "note beat %d tier %d: same glow points" % [f, t])
	# 上限：换着半径画，存的张数到顶就丢最早的，丢下来的留到下一帧
	for i in SK.SK_MESH_MAX + 40:
		SK._sk_draw_gd(px, cv, null, {"skr": "mini", "c": Vector2.ZERO, "r": 40.0 + 2.0 * i, "t0": px.g.t})
	ok(px._sk_ms.size() == SK.SK_MESH_MAX and px._sk_dead.size() >= 40, "stored rings are capped: %d kept, %d waiting" % [px._sk_ms.size(), px._sk_dead.size()])
	# 去饱和（队友）时不能整块画，退回逐点
	cv.dsat = 0.3
	cv.got = []
	cv.put = []
	SK._sk_draw_gd(px, cv, null, {"skr": "mini", "c": Vector2.ZERO, "r": 80.0, "t0": px.g.t})
	ok(cv.put.is_empty() and not cv.got.is_empty(), "desaturated owner falls back to point-by-point")
	px.g = null
	node.queue_free()


## 水柱逐格画：一段三格高，两边深、中间亮（头两拍中线更亮），顶上两段淡一档
func _column_cells(ci, foot: Vector2, W: int, H: float, C: Array, f: int) -> void:
	var px := 2.0
	var x0: float = foot.x - float(W / 2) * px
	var steps: int = maxi(1, int(H / (px * 3.0)))
	for s in steps:
		for x in W:
			var col: Color = C[3] if x == 0 or x == W - 1 else (C[6] if f <= 1 and x == W / 2 else C[5])
			col.a = 1.0 if s < steps - 2 else 0.55
			ci.draw_rect(Rect2(Vector2(x0 + float(x) * px, foot.y - float(s + 1) * px * 3.0), Vector2(px, px * 3.0)), col)


## 音符头两拍的发光点，逐格发：身子一个色，最下两行（符头）亮一档
func _note_glow(px, pat: Array, c: Vector2, f: int, C: Array) -> void:
	var w: float = float((pat[0] as String).length()) * 2.0
	var tl: Vector2 = px._snap(c + Vector2(-w * 0.5 - 10.0, -float(pat.size()) * 2.0 - float(f) * 2.0 - 8.0))
	for y in pat.size():
		var row: String = pat[y]
		for x in row.length():
			if row[x] == "#":
				px._glow(tl + Vector2(x, y) * 2.0, C[6] if y >= pat.size() - 2 else C[5])


## 转动交给变换的圈和逐点画的比：笔触（透明度 0.2 以上）逐顶点比位置和颜色，差不到一格；贴边渐变整圈都一样，只比离圆心多远
func _turned(a: Array, b: Array, label: String) -> void:
	var far := 0.0
	var tint := 0.0
	var ring := 0.0
	var strokes := 0
	for i in mini(a[0].size(), b[0].size()):
		var x: Color = a[1][i]
		var y: Color = b[1][i]
		tint = maxf(tint, maxf(maxf(absf(x.r - y.r), absf(x.g - y.g)), maxf(absf(x.b - y.b), absf(x.a - y.a))))
		if x.a >= 0.2:
			var d: Vector2 = (a[0][i] - b[0][i]).abs()
			far = maxf(far, maxf(d.x, d.y))
			strokes += 1
		else:
			ring = maxf(ring, absf(_ell(a[0][i]) - _ell(b[0][i])))
	ok(a[0].size() == b[0].size() and strokes > 100 and strokes < a[0].size() and far < 1.3 and tint < 0.005 and ring < 2.6,
		"%s: turned mesh matches point-by-point (%d vs %d vertices, %d strokes, off %.2f, colour %.4f, edge glow %.2f)" % [label, a[0].size(), b[0].size(), strokes, far, tint, ring])


func _ell(v: Vector2) -> float:   # 离圆心多远（贴地椭圆还原成正圆）
	return Vector2(v.x - 41.3, (v.y - 17.9) / 0.72).length()


func _join(calls: Array) -> Array:
	var v := PackedVector2Array()
	var k := PackedColorArray()
	for c in calls:
		v.append_array(c[0])
		k.append_array(c[1])
	return [v, k]


## 两组三角形一样；share = 允许多大一部分顶点差一格（正好落在两格中间的点，圆心不同时会取到两边）
func _same(a: Array, b: Array, share: float) -> bool:
	if a[0].size() != b[0].size():
		return false
	var off := 0
	for i in a[0].size():
		var d: Vector2 = (a[0][i] - b[0][i]).abs()
		if maxf(d.x, d.y) > 2.01:
			return false
		off += int(maxf(d.x, d.y) > 0.01)
		var x: Color = a[1][i]
		var y: Color = b[1][i]
		if maxf(maxf(absf(x.r - y.r), absf(x.g - y.g)), maxf(absf(x.b - y.b), absf(x.a - y.a))) > 0.005:   # 存的颜色是 8 位
			return false
	return off <= share * a[0].size()


## 逐格画的假画布：draw_rect、存好的网格、成批交的格子（PxCells.tap）都折成「哪一格依次叠了哪些颜色」；贴图多边形原样记下。
## 提亮和变淡照真画布的办法算：逐个画的先调色，网格乘 modulate，成批交的由被测函数自己调。
## loose = 不给原生画布、不许存网格：被测函数走逐格 draw_rect 的退路，拿它当标准
class CellCanvas:
	extends "res://scripts/characters/batch_canvas.gd"
	var at := {}
	var n := 0
	var off := 0            # 没落在 2 像素格上的有几个：画质「低」一个都不许有
	var meshes := 0
	var polys: Array = []   # [顶点, 贴图坐标, 贴图, 颜色, 剖分]
	var loose := false

	func native() -> CanvasItem:
		return null if loose else super()

	func mesh_ok() -> bool:
		return not loose and super()

	func draw_rect(r: Rect2, c: Color, _filled := true, _w := -1.0, _aa := false) -> void:
		square(r.position, r.size.x, _dim(c) if loose else c)

	func draw_colored_polygon(p: PackedVector2Array, c: Color, uv := PackedVector2Array(), tex: Texture2D = null) -> void:
		polys.append([p, uv, tex, _dim(c) if loose else c, Geometry2D.triangulate_polygon(p)])

	func put_poly(idx: PackedInt32Array, p: PackedVector2Array, uv: PackedVector2Array, tex: Texture2D, c: Color) -> void:
		polys.append([p, uv, tex, _dim(c) if mod_on else c, idx])

	func put_mesh(m: Mesh, xf_: Transform2D, a := 1.0) -> void:
		meshes += 1
		var s: Array = m.surface_get_arrays(0)
		var vs = s[Mesh.ARRAY_VERTEX]
		var cs: PackedColorArray = s[Mesh.ARRAY_COLOR]
		for i in cs.size() / 4:   # 每格四个角，前四分之一是左上角；补档位的格子全透明
			if cs[i].a > 0.0:
				square(xf_ * Vector2(vs[i].x, vs[i].y), 2.0, Color(cs[i].r * boost, cs[i].g * boost, cs[i].b * boost, cs[i].a * a * amul))

	func quads(p: PackedVector2Array, c: PackedColorArray, sz: float) -> void:
		for i in p.size():
			square(p[i], sz, c[i])

	func square(p: Vector2, sz: float, c: Color) -> void:
		n += 1
		var q: Vector2 = (p / 2.0).round()
		off += int(p.distance_to(q * 2.0) > 0.01)
		for y in roundi(sz / 2.0):
			for x in roundi(sz / 2.0):
				var k := Vector2i(q) + Vector2i(x, y)
				if not at.has(k):
					at[k] = []
				at[k].append(c)


## 第 t 种调色（0 照常、1 队友变淡、2 队长提亮）的假画布，接住成批交的格子；loose = 逐格画的退路
func _cells_on(node: Node2D, t: int, loose: bool) -> CellCanvas:
	var cv := CellCanvas.new(node)
	cv.begin()
	cv.set_mod(0.8 if t == 1 else 1.0, 0.0, 1.35 if t == 2 else 1.0, 0.0)
	cv.loose = loose
	preload("res://scripts/render/px_cells.gd").tap = cv.quads
	return cv


## 贴图多边形一样不一样：顶点、贴图坐标、贴图、颜色、剖分（顶点会吸到像素上，剖法不同底纹就错开）。返回差在哪，空 = 一样
func _poly_diff(a: Array, b: Array) -> String:
	if a.size() != 1 or b.size() != 1 or a[0][0].size() != b[0][0].size() or a[0][1].size() != b[0][1].size():
		return "%d vs %d polygons" % [a.size(), b.size()]
	for i in a[0][0].size():
		if a[0][0][i].distance_to(b[0][0][i]) > 0.01:
			return "corner %d: %s vs %s" % [i, a[0][0][i], b[0][0][i]]
		if a[0][1][i].distance_to(b[0][1][i]) > 0.00003:   # 贴图约 200 格宽：百分之一格以内
			return "texture point %d: %s vs %s" % [i, a[0][1][i], b[0][1][i]]
	if a[0][2] == null or a[0][2] != b[0][2]:
		return "texture"
	if not (a[0][3] as Color).is_equal_approx(b[0][3]):
		return "color %s vs %s" % [a[0][3], b[0][3]]
	return "" if a[0][4] == b[0][4] else "triangles"


class FakeWorld:
	var lf_emit_k := 1.0
	func late_fill_k() -> float:
		return 0.9


class FakeGame:
	extends Node
	var t := 0.0
	var PX := 2.0
	var optical_on := true
	var optical_lo := true
	var glow_next: Array = []
	var world := FakeWorld.new()


class FakeOp:
	var id := "logos"
	var elite := 0
	var face := 1.0
	var pos := Vector2.ZERO
	var hw := {}
	var B := {"attack": {"range": 208.0}}
	func stat(_k) -> float:
		return 1.0


## 有几格叠的颜色不一样（正好落在两格中间的点，先转再移和先移再转会取到两边，所以各处都留一点余地）
func _cells_off(a: Dictionary, b: Dictionary) -> int:
	var off := 0
	for k in a:
		var x: Array = a[k]
		var y: Array = b.get(k, [])
		var same: bool = x.size() == y.size()
		for i in (x.size() if same else 0):
			var d: Color = x[i] - y[i]
			same = same and maxf(maxf(absf(d.r), absf(d.g)), maxf(absf(d.b), absf(d.a))) < 0.005   # 存的颜色是 8 位
		off += int(not same)
	for k in b:
		off += int(not a.has(k))
	return off


## 逻各斯（docs/449 §12）：成批画、存成网格画的，和逐格画的退路是同样的格子、同样的颜色和先后、同样的发光点。
## 队友变淡、队长提亮各轮到一遍；画质「低」没有低分辨率画布帮忙对齐，再查每格自己落在 2 像素格上
func check_logos_cells() -> void:
	const LG := preload("res://scripts/render/fx_pxplane_lg.gd")
	var g := FakeGame.new()
	add_child(g)
	var px = preload("res://scripts/render/fx_pxplane.gd").new()
	px.g = g
	var node := Node2D.new()
	add_child(node)
	var op := FakeOp.new()
	# 彗星、咒文行、咒文链、墨笔、消弹字环、墨点、墨环：每种挑几个时刻和远近，两种写法都从真入口画。逐种累计：小件画错不能被大件盖过去
	var foe := func(x: float, y: float) -> Dictionary: return {"pos": Vector2(x, y), "r": 18.0, "dead": false}
	var kinds := {}   # 种类 → [盖住的格子, 不一样的]
	for beat in [0, 1, 2, 7, 8, 40, 41, 42, 43, 171]:
		g.t = 200.0 + (float(beat) + 0.4) / 15.0
		g.optical_lo = beat % 2 == 0
		for t in 3:
			op.elite = t
			op.pos = Vector2(431.7, 262.2)
			var far: Vector2 = op.pos + Vector2.from_angle(0.7 * beat + t) * (90.0 + 17.0 * (beat % 11))
			op.hw = {"lock": {"e": foe.call(far.x, far.y), "n": beat % 3, "tick": 0.13, "t": 1.0, "b": {"tick": 0.25}}}
			var u: float = 0.03 + 0.1 * (beat % 10)
			var its: Array = [{"lrt": "lock", "o": op},
				{"lrt": "bolt", "o": op, "b": {"pos": op.pos.lerp(far, u), "to": far, "rune": beat, "_pxs0": op.pos}},
				{"lrt": "bolt", "o": op, "b": {"pos": op.pos, "to": far, "rune": beat + 1, "visual": {"start": op.pos + Vector2(30, -36), "u": u}}},
				{"lrt": "xbolt", "o": op, "b": {"p": far, "v": Vector2(3.0, 1.0 - t)}},
				{"lrt": "vbolt", "a": op.pos, "b": far, "t0": g.t - 0.2 * u, "life": 0.2, "tier": t, "side": -1.0},
				{"lrt": "vbolt", "a": op.pos, "b": far, "t0": g.t - 0.5 * u, "life": 0.5, "tier": 2, "side": 1.0, "big": true},
				{"lrt": "links", "l": {"t": 0.05 + 0.1 * t, "m": [foe.call(300.0, 200.0), foe.call(far.x, far.y), foe.call(303.0, 201.0), foe.call(160.0, 333.0)]}},
				{"lrt": "jump", "a": op.pos, "b": far, "t0": g.t - float(beat % 5) / 15.0},
				{"lrt": "seal", "c": Vector2(400, 300), "r": 90.0 + 40.0 * t, "t0": g.t - 0.8 * u, "life": 0.8},
				{"lrt": "pop", "c": Vector2(400, 300), "t0": g.t - float((beat + 2 * t) % 7) / 15.0, "gi": beat},
				{"lrt": "ring", "c": Vector2(400, 300), "r": 90.0 + 40.0 * t, "t0": g.t - 0.6 * u, "life": 0.6}]
			for i in its.size():
				var res: Array = []
				for old in [true, false]:
					g.glow_next = []
					px._emit_n = 0
					var cv := _cells_on(node, t, old)
					LG._lg_draw_rt(px, cv, its[i].duplicate(true) if i != 0 else its[i])
					res.append([cv, str(g.glow_next)])
				var k: String = str(its[i].lrt)
				var m: Array = kinds.get_or_add(k, [0, 0])
				m[0] += res[0][0].at.size()
				m[1] += _cells_off(res[0][0].at, res[1][0].at)
				ok(res[0][1] == res[1][1] and res[0][0].n == res[1][0].n, "%s beat %d tier %d: same count and glow (%d vs %d)" % [k, beat, t, res[0][0].n, res[1][0].n])
				ok(g.optical_lo or res[1][0].off == 0, "%s beat %d tier %d: low quality keeps to the grid, %d off" % [k, beat, t, res[1][0].off])
	ok(kinds.size() == 9, "every runtime piece drawn: %s" % [kinds])
	for k in kinds:
		ok(kinds[k][0] > 100 and kinds[k][1] * 1000 <= kinds[k][0], "%s covers the same cells: %d of %d differ" % [k, kinds[k][1], kinds[k][0]])
	# 咒文池的两圈断续墨环：写着的存一次、照用，开始淡了放掉、逐帧算；墓志铭那种一直在长的从来不存
	for i in 4:
		var at: Vector2 = [Vector2(733.3, 190.8), Vector2(-71.0, 33.0), Vector2(402.9, -118.2), Vector2(5.5, 7.7)][i]
		var r: float = [22.5, 14.0, 31.0, 18.3][i]
		g.optical_lo = i != 2
		for st in [[1.0, true], [1.0, true], [0.7, true], [0.1, true], [1.0, false], [0.6, false]]:
			var al: float = st[0]
			var old := _cells_on(node, i % 3, true)
			LG._lg_ell(px, old, at, r, al, 1, int(at.x))
			LG._lg_ell(px, old, at, r + 1.0, al, 1, int(at.x) + 5)
			var cv := _cells_on(node, i % 3, false)
			LG._lg_pool_ring(px, cv, node, at, r, al, st[1])
			var kept := int(al == 1.0 and st[1])
			var d: int = _cells_off(old.at, cv.at)
			ok(old.n > 10 and old.n == cv.n and d <= 3 and (g.optical_lo or cv.off == 0), "rune pool %d fade %.1f: same cells (%d vs %d, %d differ, %d off grid)" % [i, al, old.n, cv.n, d, cv.off])
			ok(cv.meshes == kept and px._lg_pm.size() == kept, "rune pool %d fade %.1f: %d kept" % [i, al, px._lg_pm.size()])
	op.elite = 0
	var n := 0
	var cells := 0
	var bad := 0
	for beat in [0, 1, 2, 7, 8, 40, 41, 42, 43, 171]:
		g.t = 200.0 + (float(beat) + 0.4) / 15.0
		for t in 3:
			for v in 6:
				var a := Vector2(100.3, 80.7)
				var b: Vector2 = a + Vector2.from_angle(0.37 + v * 1.1) * 260.0
				var u: float = [0.03, 0.12, 0.4, 0.7, 0.95, 1.0][v]
				var big: bool = v == 3 and t == 2
				var path: PackedVector2Array = LG._lg_arc_path(px, a, b, u, 36 if big else LG.LG_BOLT_LEN[t], 24.0, 1.0 if v % 2 == 0 else -1.0)
				if v == 5:
					path = LG._lg_line_path(px, b, (b - a).normalized(), 14)
				var res: Array = []
				for old in [true, false]:
					g.glow_next = []
					px._emit_n = 0
					var cv := _cells_on(node, 0, old)
					if old:
						LG._lg_comet(px, cv, path, t, 1.0, big, v * 37)
					else:
						var q: Array = LG._lg_comet_cells(px, cv, path, t, big, v * 37)
						cv.quads(q[0], q[1], 2.0)
					res.append([cv.at, str(g.glow_next), cv.n])
				bad += _cells_off(res[0][0], res[1][0])
				cells += res[0][0].size()
				ok(res[0][1] == res[1][1] and res[0][2] == res[1][2], "comet beat %d tier %d case %d: same count and glow (%d vs %d)" % [beat, t, v, res[0][2], res[1][2]])
				n += 1
	ok(n == 180 and cells > 15000 and bad <= cells / 1000, "comets cover the same cells: %d of %d differ" % [bad, cells])
	n = 0
	cells = 0
	bad = 0
	var glows := 0
	for el in [0.05, 0.2, 0.6, 1.9, 3.3, 7.7, 11.8]:   # 张开、放着、收尾
		g.optical_lo = el != 0.2 and el != 3.3
		for tick in [0.1, 0.49]:   # 平时、每跳那一拍
			for fa in [0.0, 0.9, 2.6, -1.3]:   # 别的都一样、只转向：存着的边线和咒文也得跟着换
				g.t = 300.0 + el
				op.pos = Vector2(431.7, 262.2)
				op.hw = {"fan_ang": fa}
				var fn := {"b": {"deg": 100.0, "dur": 12.0, "tick": 0.5}, "t": 12.0 - el, "tick": tick}
				var res: Array = []
				for old in [true, false, false]:   # 逐格；新存；取用（人挪了一步，形状该照用）
					g.glow_next = []
					px._emit_n = 0
					if res.size() == 2:
						op.pos += Vector2(6, -4)
					var cv := _cells_on(node, n % 3, old)
					LG._lg_fan(px, cv, op, fn)
					res.append([cv, g.glow_next.duplicate(true)])
				var was: CellCanvas = res[0][0]
				var now: CellCanvas = res[1][0]
				var moved := {}
				for k in res[2][0].at:
					moved[k - Vector2i(3, -2)] = res[2][0].at[k]
				bad += _cells_off(was.at, now.at)
				cells += was.at.size()
				ok(_cells_off(now.at, moved) == 0, "fan %.2f / %.1f: kept meshes move with the caster" % [el, fa])
				ok(was.meshes == 0 and now.meshes >= 1 and now.meshes == res[2][0].meshes, "fan %.2f / %.1f drawn as kept meshes" % [el, fa])
				ok(_poly_diff(was.polys, now.polys) == "", "fan %.2f / %.1f: same shading under it, %s" % [el, fa, _poly_diff(was.polys, now.polys)])
				ok(g.optical_lo or now.off == 0, "fan %.2f / %.1f: low quality keeps to the grid, %d off" % [el, fa, now.off])
				var gb := 0
				for i in mini(res[0][1].size(), res[1][1].size()):
					gb += int((res[0][1][i][0] as Vector2).distance_to(res[1][1][i][0]) > 0.01 or not (res[0][1][i][2] as Color).is_equal_approx(res[1][1][i][2]))
				ok(res[0][1].size() == res[1][1].size() and gb <= 1, "fan %.2f / %.1f / %.2f: same glow points (%d vs %d, %d moved)" % [el, fa, tick, res[0][1].size(), res[1][1].size(), gb])
				glows += res[0][1].size()
				n += 1
	ok(n == 56 and cells > 25000 and glows > 500 and bad <= cells / 200, "fans cover the same cells: %d of %d differ" % [bad, cells])
	for k in 6:   # 没动也没转：过了一拍，咒文得换；到了每跳那一拍，边线得换成白的，过后换回来
		g.t = 303.31 + float(mini(k, 3)) / 15.0
		var two: Array = []
		for old in [true, false]:
			var cv := _cells_on(node, 0, old)
			LG._lg_fan(px, cv, op, {"b": {"deg": 100.0, "dur": 12.0, "tick": 0.5}, "t": 303.0 + 12.0 - g.t, "tick": 0.49 if k == 4 else 0.1})
			two.append(cv.at)
		ok(two[0].size() > 300 and _cells_off(two[0], two[1]) <= 3, "standing fan step %d: %d of %d cells differ" % [k, _cells_off(two[0], two[1]), two[0].size()])
	for gi in 10:   # 咒文池上方浮着的细字
		for sc in [1, 2]:
			var cv := _cells_on(node, gi % 3, true)
			LG._lg_glyph(px, cv, Vector2(33.4, 71.9), gi, LG.LG_AC, sc)
			var c2 := _cells_on(node, gi % 3, false)
			var q: Array = LG._lg_glyph_cells(c2, Vector2(33.4, 71.9), gi, LG.LG_AC, float(sc))
			for v in q[0]:
				c2.square(v, 2.0 * sc, q[1])
			ok(cv.n > 6 and _cells_off(cv.at, c2.at) == 0, "glyph %d size %d: same cells" % [gi, sc])
	_cells_done(px, g, node)


func _cells_done(px, g: Node, node: Node) -> void:
	preload("res://scripts/render/px_cells.gd").tap = null
	px.g = null
	g.queue_free()
	node.queue_free()


## 歌蕾蒂娅沉底的锁链：存成网格、逐格画，都和改之前（03b6c4cab）那段循环盖同样的格子；存的张数有上限，换下来的留到下一次画
func check_sunk_chain() -> void:
	const GL := preload("res://scripts/render/fx_pxplane_gl.gd")
	var g := FakeGame.new()
	add_child(g)
	var px = preload("res://scripts/render/fx_pxplane.gd").new()
	px.g = g
	var node := Node2D.new()
	add_child(node)
	for i in 13:
		# 每次只换一样：散掉多少（相邻两条）、终点（隔两条）、起点（隔四条），存的键漏了哪样都会画错；最后一条正在散，不存
		var ch := {"a": Vector2(33.3 + 7.0 * (i / 4), 71.9), "c": Vector2(301.2, -80.4 + 40.0 * (i / 2 % 2)), "phase": "live" if i % 2 == 0 else "burst", "life": 2.0, "t": 1.75 if i == 12 else 0.5}
		var was := _cells_on(node, i % 3, true)
		_sunk_before(was, ch, GL)
		var res: Array = []
		for loose in [true, false]:
			var cv := _cells_on(node, i % 3, loose)
			GL._draw_sunk(px, cv, ch)
			res.append(cv)
			ok(was.n > 100 and was.n == cv.n and _cells_off(was.at, cv.at) == 0, "sunken chain %d / %s: same cells as before (%d vs %d)" % [i, loose, was.n, cv.n])
		ok(res[0].meshes == 0 and res[1].meshes == int(i < 12), "sunken chain %d: stored while it lies still" % i)
	ok(px._gl_sm.size() == 8 and px._gl_old.size() == 4, "stored chains are capped: %d kept, %d waiting" % [px._gl_sm.size(), px._gl_old.size()])
	_cells_done(px, g, node)


func _sunk_before(cv: CellCanvas, ch: Dictionary, GL) -> void:
	var a: Vector2 = ch.a + Vector2(0, 2)
	var c: Vector2 = ch.c + Vector2(0, 2)
	var gone: float = clampf(1.0 - (float(ch.life) - float(ch.t)) / 0.4, 0.0, 1.0) if ch.phase == "live" else 0.6
	var one := Vector2(2, 2)
	var i := -1
	for q in GL._line(a, c):
		i += 1
		var hq: float = GL._h(float(i) * 0.53 + a.x * 0.01)
		if hq < gone:
			continue
		cv.draw_rect(Rect2(q + Vector2(0, -2), one), Color(GL.CYAN, 0.85 * (1.0 - gone)))
		cv.draw_rect(Rect2(q + Vector2(0, 2), one), Color(GL.CYAN, 0.85 * (1.0 - gone)))
		cv.draw_rect(Rect2(q, one), GL.CH[3] if i % 4 == 0 else (GL.CH[2] if i % 2 == 0 else GL.CH[1]))
		if hq > 0.86:
			cv.draw_rect(Rect2(q + Vector2(0, -4), one), GL.C[6])


## 铃兰的光域圈：存成网格只平移，和逐格画的一样；圈一变就换，没变就照用
func check_suzuran_ring() -> void:
	var g := FakeGame.new()
	add_child(g)
	var px = preload("res://scripts/render/fx_pxplane.gd").new()
	px.g = g
	var node := Node2D.new()
	add_child(node)
	var sz = preload("res://scripts/render/fx_pxplane_sz.gd").new(px)
	var built := {}
	for i in 48:   # 平时、暖光、迷雾各 16 拍，中途换一次半径
		var ring: Array = sz._aura_px(52 if i % 16 < 8 else 60, 40 + i, i / 16)
		var two: Array = []
		for loose in [true, false]:
			var cv := _cells_on(node, i % 3, loose)
			sz._put_ring(cv, Vector2(402 + 2 * i, -118), ring)
			two.append(cv)
		built[sz._ring_m] = true
		ok(two[0].n > 60 and two[0].meshes == 0 and two[1].meshes == 1 and two[0].n == two[1].n and _cells_off(two[0].at, two[1].at) == 0, "light ring beat %d: same cells (%d vs %d)" % [i, two[0].n, two[1].n])
	ok(built.size() >= 22 and built.size() <= 26, "light ring rebuilt only when it changes: %d of 48 beats" % built.size())
	_cells_done(px, g, node)


func check_particle_cap() -> void:
	var sq := preload("res://scripts/characters/squad.gd").new(null)
	sq._pcap = 3
	var spark := {"kind": "spark"}
	var a := {"pfx": [spark], "pfx_skip": 0}
	var b := {"pfx": [spark, spark], "pfx_skip": 0}
	sq.ops = [a, b]
	sq._pfx_cap_plan()
	ok(a.pfx_skip == 0 and b.pfx_skip == 0, "particle count exactly at cap")
	a.pfx.append({"kind": "spark", "floor": true})
	b.pfx.append({"kind": "strip", "keep": true})
	sq._pfx_cap_plan()
	ok(a.pfx_skip == 0 and b.pfx_skip == 0, "protected and floor particles excluded from cap")
	a.pfx.append_array([spark, spark])
	sq._pfx_cap_plan()
	ok(a.pfx_skip == 2 and b.pfx_skip == 0, "over-cap skips stay proportional in roster order")

func _ready():
	check_pixel_fx_culling()
	check_shield_and_marks()
	check_thin_lines()
	check_low_quality_fill()
	check_particle_cap()
	var t0 := Time.get_ticks_msec()
	check_ring_mesh()
	print("RING_MESH_MS=", Time.get_ticks_msec() - t0)
	t0 = Time.get_ticks_msec()
	check_logos_cells()
	check_sunk_chain()
	check_suzuran_ring()
	print("LOGOS_CELLS_MS=", Time.get_ticks_msec() - t0)
	var rec = Recorder.new()
	var fake = {"world":rec, "combat":{"GROUND_Y":0.62}}
	var w = {"shape":"circle", "pos":Vector2(123.25,-82.5),"r":360.0,"inner_r":240.0,"col":Color.CYAN}
	Draw._shape(fake,w,0.8,true)
	for i in 40:
		var a: float = TAU*i/40.0
		var b: float = TAU*(i+1)/40.0
		var va = Vector2(cos(a),sin(a)*0.62)
		var vb = Vector2(cos(b),sin(b)*0.62)
		ok(rec.quads[i] == [w.pos+va*w.inner_r,w.pos+va*w.r,w.pos+vb*w.r,w.pos+vb*w.inner_r],"exact quad " + str(i))
	rec.capture=false
	for pass_i in 4:
		var start = Time.get_ticks_usec()
		for i in 10000: Draw._circle_fill(rec,w,0.62,Color.CYAN)
		print("CIRCLE_US_10000=",Time.get_ticks_usec()-start)
	var post = load("res://scripts/post_fx.gd").new()
	add_child(post)
	post.set_process(false)
	var other = ShaderMaterial.new()
	other.shader=load("res://shaders/post.gdshader")
	await frames()
	print("GPU_BEFORE=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	post.zone_amt=0.8
	post.refresh_zone_guards(self)
	post.mask_canvas.draw.connect(draw_mask_fixture.bind(post.mask_canvas))
	post.mask_canvas.queue_redraw()
	post.apply_zone_guards(post.mat)
	post.apply_zone_guards(other)
	await frames()
	print("GPU_ACTIVE=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)," SIZE=",post.zone_mask.size)
	var pixels = PackedByteArray()
	if DisplayServer.get_name() != "headless":
		pixels = post.zone_mask.get_texture().get_image().get_data()
		mask_shift=18.5
		post.refresh_zone_guards(self)
		await frames()
		ok(pixels != post.zone_mask.get_texture().get_image().get_data(),"mask follows moving alpha geometry")
		mask_shift=0.0
	var original_id = post.zone_mask.get_instance_id()
	post.zone_amt=0.0
	post._process(1.0)
	ok(post.zone_mask != null,"cooldown keeps mask")
	post.zone_amt=0.8
	post.refresh_zone_guards(self)
	ok(post.zone_mask.get_instance_id()==original_id,"short pause reuses mask")
	post.zone_amt=0.0
	post._process(2.1)
	await frames()
	print("GPU_IDLE=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	if not Cfg.dev_args().has("--baseline"):
		ok(post.zone_mask==null,"idle mask freed")
		ok(other.get_shader_parameter("zone_mask")==null and post.mat.get_shader_parameter("zone_mask")==null,"all consumers unbound")
	post.zone_amt=0.8
	post.refresh_zone_guards(self)
	if not Cfg.dev_args().has("--baseline"):
		post.mask_canvas.draw.connect(draw_mask_fixture.bind(post.mask_canvas))
	post.mask_canvas.queue_redraw()
	post.apply_zone_guards(other)
	await frames()
	if not pixels.is_empty():
		ok(pixels == post.zone_mask.get_texture().get_image().get_data(),"restored alpha mask pixels identical")
	ok(post.zone_mask != null and other.get_shader_parameter("zone_mask_on"),"lazy restore")
	print("GPU_RESTORE=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	post.queue_free()
	await frames()
	print("RENDER PERF failures=",failures)
	get_tree().quit(0 if failures==0 else 1)

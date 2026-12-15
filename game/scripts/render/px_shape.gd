extends RefCounted
## 硬边像素形状（docs/spec/fx.md §0「硬边像素、不用平涂半透明圆盘 / 细线 / 细环」；协调人 12-06 把旧的细环 / 半透明盘统一改过来）。
## 全部是对齐 2 世界像素（= 1 美术像素，Game.PX）网格的实心方块，直接 draw_rect 进传入的画布（同一画布的矩形 Godot 自己合批）；
## 不抽随机数（摆位用 _h 哈希），只画面。
##   disc     实心像素圆 / 椭圆（逐行一条矩形）
##   ring     断续像素环：沿圆 / 椭圆排方块，每 3 块空 1 块（不是细线：块边 ≥ 2 美术像素）
##   line     像素折线：沿线每格一块（预警框用；先画深色键线再画本色）
##   chunks   n 块硬边碎块从中心往外推（命中溅射 / 清弹碎片 / 爆点碎屑）
##   cross    像素十字闪（白芯 + 本色臂）
## 「pxring」「pxblast」两种 g.fx 特效走 draw_fx（world_fx_draw 转发）。

const G := 2.0


static func _h(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)


static func snap(v: Vector2) -> Vector2:
	return Vector2(floorf(v.x / G) * G, floorf(v.y / G) * G)


static func _sz(s: float) -> float:
	return maxf(G, roundf(s / G) * G)


## 以 p 为中心、边长 s 的实心方块
static func block(ci, p: Vector2, s: float, col: Color) -> void:
	var ss: float = _sz(s)
	ci.draw_rect(Rect2(snap(p - Vector2(ss, ss) * 0.5), Vector2(ss, ss)), col)


static func disc(ci, p: Vector2, r: float, col: Color, sy := 1.0) -> void:
	if r < 1.0:
		return
	var c: Vector2 = snap(p)
	var ry: float = maxf(G, roundf(r * sy / G) * G)
	var y: float = -ry
	while y < ry:
		var yy: float = (y + G * 0.5) / ry
		var hx: float = roundf(r * sqrt(maxf(0.0, 1.0 - yy * yy)) / G) * G
		if hx > 0.0:
			ci.draw_rect(Rect2(c + Vector2(-hx, y), Vector2(hx * 2.0, G)), col)
		y += G


## docs/444 OPT_PXSHAPE：画在 CanvasItem 上时，ring / line 的整组方块写成三角形就地一次提交（画布上的位置与逐块 draw_rect 相同，
## 方块位置同 block() 算式）；world.draw_world 每帧按 g.opt_old 设 fast
static var fast := true
static var _tb = null


static func _direct(ci) -> bool:
	if not fast or not (ci is CanvasItem):
		return false
	if _tb == null:
		_tb = load("res://scripts/render/tri_batch.gd").new()
	return true


## 断续像素环：块边 s，沿半径 r（纵向 × sy）排开，rot 起始角；gap = 每几块空一块（0 = 不空）
static func ring(ci, p: Vector2, r: float, s: float, col: Color, sy := 1.0, rot := 0.0, gap := 3, seed := 0) -> void:
	if r < 2.0:
		return
	if _direct(ci):
		ring_tb(_tb, p, r, s, col, sy, rot, gap, seed)
		_tb.flush(ci)
		return
	var ss: float = _sz(s)
	var n: int = clampi(int(TAU * r / (ss * 1.1)), 6, 180)
	for i in n:
		if gap > 0 and i % gap == gap - 1:
			continue
		var a: float = rot + TAU * (float(i) + 0.25 * _h(seed + i)) / float(n)
		block(ci, p + Vector2(cos(a) * r, sin(a) * r * sy), ss, col)


## ring 的快速写法（docs/444，OPT_NESTAURA）：同一组方块、同一次序，不逐块 draw_rect，而是写成三角形追加进 tb（render/tri_batch.gd），
## 调用方在原来那批 draw_rect 的位置一次提交。角度表 TAU × (i + 0.25 × _h(seed + i)) / n 按 (seed, n) 缓存（与原算式逐位相同，
## 只是把 rot 之外的部分先算好）；方块位置 = block() 同一算式（snap(p + 偏移 − 半边)），矩形三角形点序同 TriBatch.rect
static var _ang := {}

static func ring_tb(tb, p: Vector2, r: float, s: float, col: Color, sy := 1.0, rot := 0.0, gap := 3, seed := 0) -> void:
	if r < 2.0:
		return
	var ss: float = _sz(s)
	var n: int = clampi(int(TAU * r / (ss * 1.1)), 6, 180)
	var key := Vector2i(seed, n)
	var base = _ang.get(key)
	if base == null:
		if _ang.size() > 512:
			_ang.clear()
		base = PackedFloat64Array()
		base.resize(n)
		for i in n:
			base[i] = TAU * (float(i) + 0.25 * _h(seed + i)) / float(n)
		_ang[key] = base
	var pts := PackedVector2Array()
	pts.resize(n * 6)
	var k := 0
	var hs := Vector2(ss, ss) * 0.5
	for i in n:
		if gap > 0 and i % gap == gap - 1:
			continue
		var a: float = rot + base[i]
		var q: Vector2 = p + Vector2(cos(a) * r, sin(a) * r * sy) - hs
		var a0 := Vector2(floorf(q.x / G) * G, floorf(q.y / G) * G)
		var b0: Vector2 = a0 + Vector2(ss, ss)
		pts[k] = a0
		pts[k + 1] = Vector2(b0.x, a0.y)
		pts[k + 2] = b0
		pts[k + 3] = a0
		pts[k + 4] = b0
		pts[k + 5] = Vector2(a0.x, b0.y)
		k += 6
	if k == 0:
		return
	pts.resize(k)
	var cs := PackedColorArray()
	cs.resize(k)
	cs.fill(col)
	tb.tris(pts, cs)


## 像素折线：沿每段每 step 放一块边长 s 的方块
static func line(ci, pts: PackedVector2Array, s: float, col: Color) -> void:
	var ss: float = _sz(s)
	var step: float = maxf(G, ss * 0.5)
	if _direct(ci):
		_line_direct(ci, pts, ss, step, col)
		return
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L: float = a.distance_to(b)
		var n: int = maxi(1, int(L / step))
		for k in n + 1:
			block(ci, a.lerp(b, float(k) / float(n)), ss, col)


## line 的快速写法：方块与次序同上（block(ci, a.lerp(b, k / n), ss, col)），写成三角形一次提交
static func _line_direct(ci, pts: PackedVector2Array, ss: float, step: float, col: Color) -> void:
	var q := PackedVector2Array()
	var hs := Vector2(ss, ss) * 0.5
	var sz := Vector2(ss, ss)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L: float = a.distance_to(b)
		var n: int = maxi(1, int(L / step))
		var k0: int = q.size()
		q.resize(k0 + (n + 1) * 6)
		for k in n + 1:
			var c: Vector2 = a.lerp(b, float(k) / float(n)) - hs
			var a0 := Vector2(floorf(c.x / G) * G, floorf(c.y / G) * G)
			var b0: Vector2 = a0 + sz
			var j: int = k0 + k * 6
			q[j] = a0
			q[j + 1] = Vector2(b0.x, a0.y)
			q[j + 2] = b0
			q[j + 3] = a0
			q[j + 4] = b0
			q[j + 5] = Vector2(a0.x, b0.y)
	if q.is_empty():
		return
	var cs := PackedColorArray()
	cs.resize(q.size())
	cs.fill(col)
	_tb.tris(q, cs)
	_tb.flush(ci)


## n 块碎块从 p 往外推：u = 进度 0..1（推远、缩小）；dist 最远距离；s 初始块边；seed 定方向
static func chunks(ci, p: Vector2, n: int, u: float, dist: float, s: float, col: Color, seed := 0, sy := 1.0) -> void:
	var e: float = 1.0 - (1.0 - u) * (1.0 - u)
	for i in n:
		var a: float = TAU * (float(i) + 0.6 * _h(seed * 7 + i)) / float(n)
		var d: float = dist * (0.6 + 0.4 * _h(seed * 13 + i)) * e
		block(ci, p + Vector2(cos(a) * d, sin(a) * d * sy), s * (1.0 - 0.6 * u), col)


## 像素十字闪：臂长 arm，白芯 → 本色臂；u 进度（缩短）
static func cross(ci, p: Vector2, arm: float, col: Color, u := 0.0) -> void:
	var c: Vector2 = snap(p)
	var L: float = maxf(G, roundf(arm * (1.0 - 0.6 * u) / G) * G)
	var hc := Color(col.r, col.g, col.b, col.a)
	ci.draw_rect(Rect2(c + Vector2(-L, -G * 0.5), Vector2(L * 2.0, G)), hc)
	ci.draw_rect(Rect2(c + Vector2(-G * 0.5, -L), Vector2(G, L * 2.0)), hc)
	ci.draw_rect(Rect2(c - Vector2(G, G), Vector2(G * 2.0, G * 2.0)), Color(2.0, 2.0, 2.0, col.a))


## g.fx 的 pxring / pxblast（world_fx_draw 调）。a = 剩余寿命比例
## pxring：r0 → r 外扩的断续像素环，末 1/3 寿命淡出；字段 col、s（块边，缺省 4）、sy（地面椭圆压扁，缺省 1）、dark（深色衬底）
## pxblast：自爆 / 爆点的兜底画法：白芯实心像素圆缩掉 + 本色碎块往外推 + 深色碎块垫底（代替原来的半透明大盘 + 细环）
static func draw_fx(ci, f: Dictionary, a: float) -> void:
	var u: float = 1.0 - a
	var c: Color = f.col
	var fa: float = minf(1.0, a * 3.0)
	var seed: int = int(absf(f.pos.x * 3.0 + f.pos.y * 5.0)) % 997
	match str(f.kind):
		"pxring":
			var r1: float = float(f.r)
			var r0: float = float(f.get("r0", r1 * 0.6))
			var rr: float = lerpf(r0, r1, 1.0 - (1.0 - u) * (1.0 - u))
			var s: float = float(f.get("s", 4.0))
			var sy: float = float(f.get("sy", 1.0))
			if f.get("dark", true):
				ring(ci, f.pos, rr, s + 2.0, Color(0.03, 0.04, 0.07, 0.8 * fa), sy, 0.0, 3, seed)
			ring(ci, f.pos, rr, s, Color(c.r, c.g, c.b, fa), sy, 0.0, 3, seed)
		"pxblast":
			var r: float = float(f.r)
			if u < 0.45:
				var cu: float = u / 0.45
				disc(ci, f.pos, r * 0.38 * (1.0 - cu), Color(c.r * 1.6 + 0.6, c.g * 1.6 + 0.6, c.b * 1.6 + 0.6, 1.0))
			chunks(ci, f.pos, 10, u, r * 0.95, 8.0, Color(0.05, 0.04, 0.08, fa), seed + 1)
			chunks(ci, f.pos, 10, u, r * 0.9, 6.0, Color(c.r * 1.3, c.g * 1.3, c.b * 1.3, fa), seed + 1)
			chunks(ci, f.pos, 6, u, r * 0.55, 4.0, Color(1.8, 1.8, 1.8, fa), seed + 2)

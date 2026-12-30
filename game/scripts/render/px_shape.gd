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

const FxU = preload("res://scripts/render/fx_unify.gd")   # 特效统一（docs/451 §1，fx/unify）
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


static var _rg := Rings.new()

## 断续像素环：块边 s，沿半径 r（纵向 × sy）排开，rot 起始角；gap = 每几块空一块（0 = 不空）
static func ring(ci, p: Vector2, r: float, s: float, col: Color, sy := 1.0, rot := 0.0, gap := 3, seed := 0) -> void:
	if r < 2.0:
		return
	if ci is CanvasItem:   # 直接画到画布上的：整圈一次提交（docs/50 §54.4），方块、次序同下面逐块的写法
		_rg.ring(p, r, s, col, sy, rot, gap, seed)
		_rg.flush(ci)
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
			_ang.erase(_ang.keys()[0])   # 满了只丢最早的一条，不整表重算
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


## 只画同色方块环的批（docs/50 §54.4，巢涌者光环一帧七八圈、上千块）：方块、次序、颜色同 ring_tb，每块只算左上角，
## 另外三个角由整组平移得到（方块边长是整数，平移后的坐标与逐块相加相同），提交时带索引表。索引表只跟总块数有关，存着重用
class Rings extends RefCounted:
	var c0 := PackedVector2Array()   # 左上、右上、右下、左下
	var c1 := PackedVector2Array()
	var c2 := PackedVector2Array()
	var c3 := PackedVector2Array()
	var cols := PackedColorArray()   # 每块一个
	static var _keep := {}   # (seed, 总块数, gap) → 不空着的各块的单位方向（角度同 _ang 的算式，fposmod 那段 = _h）
	static var _ix := {}     # 块数 → 索引

	func ring(p: Vector2, r: float, s: float, col: Color, sy: float, rot: float, gap: int, seed: int) -> void:
		if r < 2.0:
			return
		var ss: float = maxf(G, roundf(s / G) * G)   # 同 _sz
		var n: int = clampi(int(TAU * r / (ss * 1.1)), 6, 180)
		var key := Vector3i(seed, n, gap)
		var base = _keep.get(key)
		if base == null:
			if _keep.size() > 512:
				_keep.erase(_keep.keys()[0])
			base = PackedVector2Array()
			for i in n:
				if gap > 0 and i % gap == gap - 1:
					continue
				base.append(Vector2.from_angle(TAU * (float(i) + 0.25 * fposmod(sin(float(seed + i) * 12.9898) * 43758.5453, 1.0)) / float(n)))
			_keep[key] = base
		# 转 rot、放大到半径、压扁、平移、换算成格，整组一次算完；逐块只剩取整（docs/50 §54.34：一圈 22 → 4 微秒）
		var cr: float = cos(rot) * r / G
		var sr: float = sin(rot) * r / G
		var at: PackedVector2Array = Transform2D(Vector2(cr, sr * sy), Vector2(-sr, cr * sy), (p - Vector2(ss, ss) * 0.5) / G) * (base as PackedVector2Array)
		var k: int = at.size()
		for i in k:
			at[i] = at[i].floor() * G
		c0.append_array(at)
		c1.append_array(Transform2D(0.0, Vector2(ss, 0.0)) * at)
		c2.append_array(Transform2D(0.0, Vector2(ss, ss)) * at)
		c3.append_array(Transform2D(0.0, Vector2(0.0, ss)) * at)
		var cs := PackedColorArray()
		cs.resize(k)
		cs.fill(col)
		cols.append_array(cs)

	func flush(ci: CanvasItem) -> void:
		var m: int = c0.size()
		if m == 0:
			return
		var ix = _ix.get(m)
		if ix == null:
			if _ix.size() >= 256:
				_ix.erase(_ix.keys()[0])
			ix = PackedInt32Array()
			ix.resize(m * 6)
			var j := 0
			for i in m:
				ix[j] = i
				ix[j + 1] = m + i
				ix[j + 2] = m * 2 + i
				ix[j + 3] = i
				ix[j + 4] = m * 2 + i
				ix[j + 5] = m * 3 + i
				j += 6
			_ix[m] = ix
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), ix, c0 + c1 + c2 + c3, cols + cols + cols + cols)
		c0 = PackedVector2Array()
		c1 = PackedVector2Array()
		c2 = PackedVector2Array()
		c3 = PackedVector2Array()
		cols = PackedColorArray()


## 像素折线：沿每段每 step 放一块边长 s 的方块。一条线一次提交（docs/50 §54）：方块、次序、重叠都同逐块 draw_rect，
## 折线没变（预警框多半站着不动）就用上次算好的三角形
static var _ln := {}   # 边长 → {折线 → 三角形}

static func line(ci, pts: PackedVector2Array, s: float, col: Color) -> void:
	var ss: float = _sz(s)
	var by = _ln.get(ss)
	if by == null:
		by = {}
		_ln[ss] = by
	var tr = by.get(pts)
	if tr == null:
		tr = _line_tris(pts, ss)
		if by.size() >= 48:
			by.clear()
		by[pts.duplicate()] = tr
	if tr.is_empty():
		return
	if ci is CanvasItem:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(), tr, PackedColorArray([col]))
	else:
		ci.tris(tr, PackedColorArray([col]))   # 检查里的假画布：量的是同一份三角形（tests/warn_v2_contract）


static func _line_tris(pts: PackedVector2Array, ss: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var step: float = maxf(G, ss * 0.5)
	var hs := Vector2(ss, ss) * 0.5
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n: int = maxi(1, int(a.distance_to(b) / step))
		var o: int = out.size()
		out.resize(o + (n + 1) * 6)
		for k in n + 1:
			var q: Vector2 = a.lerp(b, float(k) / float(n)) - hs   # 同 block()
			var x0: float = floorf(q.x / G) * G
			var y0: float = floorf(q.y / G) * G
			var p0 := Vector2(x0, y0)
			var p2 := Vector2(x0 + ss, y0 + ss)
			out[o] = p0
			out[o + 1] = Vector2(x0 + ss, y0)
			out[o + 2] = p2
			out[o + 3] = p0
			out[o + 4] = p2
			out[o + 5] = Vector2(x0, y0 + ss)
			o += 6
	return out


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
				var hot := Color(c.r * 1.6 + 0.6, c.g * 1.6 + 0.6, c.b * 1.6 + 0.6, 1.0)
				if not FxU.on:
					disc(ci, f.pos, r * 0.38 * (1.0 - cu), hot)
				elif r * (1.0 - cu) > 16.0:   # 特效统一：白芯不画正圆，画边缘不齐的硬边亮团
					FxU.puff(ci, f.pos, r * 0.38 * (1.0 - cu), hot, seed)
			chunks(ci, f.pos, 10, u, r * 0.95, 8.0, Color(0.05, 0.04, 0.08, fa), seed + 1)
			chunks(ci, f.pos, 10, u, r * 0.9, 6.0, Color(c.r * 1.3, c.g * 1.3, c.b * 1.3, fa), seed + 1)
			chunks(ci, f.pos, 6, u, r * 0.55, 4.0, Color(1.8, 1.8, 1.8, fa), seed + 2)

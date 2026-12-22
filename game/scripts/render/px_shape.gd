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

const PxCells = preload("res://scripts/render/px_cells.gd")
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


## 断续像素环：块边 s，沿半径 r（纵向 × sy）排开，rot 起始角；gap = 每几块空一块（0 = 不空）
static func ring(ci, p: Vector2, r: float, s: float, col: Color, sy := 1.0, rot := 0.0, gap := 3, seed := 0) -> void:
	if r < 2.0:
		return
	var ss: float = _sz(s)
	var n: int = clampi(int(TAU * r / (ss * 1.1)), 6, 180)
	for i in n:
		if gap > 0 and i % gap == gap - 1:
			continue
		var a: float = rot + TAU * (float(i) + 0.25 * _h(seed + i)) / float(n)
		block(ci, p + Vector2(cos(a) * r, sin(a) * r * sy), ss, col)


## ring 的快速写法（OPT_NESTAURA，docs/444、docs/449 §12）：同一组方块、同一次序，整圈一次提交。各块的方向只跟 (seed, 段数, gap) 有关，存着；
## 转动、半径、圆心合成一次变换。返回的左上角没对齐：世界层画布上 1 像素 = 2 世界像素，往左上挪 1 以后盖住的正是 snap 往下取整那一格；
## 画质「低」没有这张画布（lo = false），照旧逐块对齐
static var _dir := {}

static func ring_tl(p: Vector2, r: float, ss: float, lo: bool, sy: float, rot: float, gap: int, seed: int) -> PackedVector2Array:
	var n: int = clampi(int(TAU * r / (ss * 1.1)), 6, 180)
	var key := Vector3i(seed, n, gap)
	var u = _dir.get(key)
	if u == null:
		if _dir.size() > 2048:   # 往里收的那圈段数一直在变，几只巢同时在场要几百份；一份约 0.5 KB
			_dir.clear()
		u = PackedVector2Array()
		for i in n:
			if gap <= 0 or i % gap != gap - 1:
				u.append(Vector2.from_angle(TAU * (float(i) + 0.25 * _h(seed + i)) / float(n)))
		_dir[key] = u
	var x := Vector2.from_angle(rot) * r
	var at: Vector2 = p - Vector2(ss, ss) * 0.5
	var tl: PackedVector2Array = Transform2D(Vector2(x.x, x.y * sy), Vector2(-x.y, x.x * sy), at - Vector2.ONE if lo else at) * (u as PackedVector2Array)
	if not lo:
		for i in tl.size():
			tl[i] = snap(tl[i])
	return tl


static func ring_quads(ci: RID, p: Vector2, r: float, s: float, col: Color, lo: bool, sy := 1.0, rot := 0.0, gap := 3, seed := 0) -> void:
	if r < 2.0:
		return
	var tl: PackedVector2Array = ring_tl(p, r, _sz(s), lo, sy, rot, gap, seed)
	PxCells.quads(ci, tl, PxCells.solid(tl.size(), col), _sz(s))


## 像素折线：沿每段每 step 放一块边长 s 的方块
static func line(ci, pts: PackedVector2Array, s: float, col: Color) -> void:
	var ss: float = _sz(s)
	var step: float = maxf(G, ss * 0.5)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var L: float = a.distance_to(b)
		var n: int = maxi(1, int(L / step))
		for k in n + 1:
			block(ci, a.lerp(b, float(k) / float(n)), ss, col)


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

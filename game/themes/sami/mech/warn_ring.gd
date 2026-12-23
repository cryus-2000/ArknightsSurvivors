extends RefCounted
## 小圆预警的统一画法（mech_fx._blast_warn：墨团实底 + 往里收的亮边 + 判定边）存着用（docs/449 §13）。
## 原来每个圈每帧逐点算一遍，一个圈约 0.15 毫秒；「萨米的意志」一落冰凌就是六七十个圈，光这一样就十毫秒。
## 形状只跟半径、花样、倒计时走到哪有关：各算一次存成三角形，之后整块平移着用；一批圈的实底合成一次提交。
## 和逐个画的差别（有意的，最多挪 1 美术像素）：花样从每个落点一种收成 PAT 种；倒计时分成 KN 档；圆心先对齐到格子。

const TriBatch = preload("res://scripts/render/tri_batch.gd")

const R_MAX := 64.0   # 再大的圈同屏只有一两个，存起来占地方，照旧逐点算

const PAT := 6

const KN := 24

const SEG := 32

const ST := 26.0

const PX := 2.0

const N := 24         # 墨团贴图边长（mech_fx._ink_blob_bake）

const FAR := Vector2(4096, 4096)   # 在这么远的格点上取整再搬回来：场上的坐标都上千，零点几的负尾数会被抹掉；在原点取整会多退一格

const QUAD: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]

var sheets := {}      # 配色号 -> 4 种墨团拼成的一张图

var sets := {}        # 半径 -> 每种花样一份 {out: 判定边, in: 每档一条收缩边, disc: 每档 [点, 贴图坐标, 颜色]}

var inks := {}        # 配色号 × 档 × 闪不闪 -> 收缩边一段段的颜色（衬线、亮边交替）

var line_key := Vector3(-1, -1, -1)   # 线宽下限、格长变了（画质切换）就重算

var pts := PackedVector2Array()       # 这一批还没提交的实底

var uv := PackedVector2Array()

var cols := PackedColorArray()

var epts := PackedVector2Array()      # 这一批的两道边：实底提交以后才进 w 的批，中途有人提交也不会被压到实底下面

var ecols := PackedColorArray()

var pal := -1         # 这一批是谁的颜色


## 第几档；档的正中间代表这一档
static func step(k: float) -> int:
	return clampi(int(k * float(KN)), 0, KN - 1)


static func mid(i: int) -> float:
	return (float(i) + 0.5) / float(KN)


## 记下一个圈，flush 时一起画
func add(fx, w, cv, p: Vector2, r: float, k: float, sd: int, fl: bool, gy: float) -> void:
	var tb = w._tbb
	var lk := Vector3(tb.min_w, tb.cell, 1.0 if tb.grid_lines else 0.0)
	if lk != line_key:
		line_key = lk
		sets.clear()
	var l = sets.get(r)
	if l == null:
		l = []
		for i in PAT:
			l.append({"out": _outer(tb, r, i, gy), "in": [], "disc": []})
			l[i]["in"].resize(KN)
			l[i]["disc"].resize(KN)
		sets[r] = l
	var s: Dictionary = l[sd % PAT]
	var i: int = step(k)
	if s["in"][i] == null:
		s["in"][i] = _inner(tb, r, sd % PAT, i, gy)
		s["disc"][i] = _disc(s["disc"], r, sd % PAT, i, gy)
	if pal != fx.wpal:
		flush(w, cv)
		pal = fx.wpal
		if not sheets.has(pal):
			sheets[pal] = _sheet(fx)
	var xf := Transform2D(0.0, (p / PX).floor() * PX)
	var d: Array = s["disc"][i]
	pts.append_array(xf * (d[0] as PackedVector2Array))
	uv.append_array(d[1])
	cols.append_array(d[2])
	var q: PackedVector2Array = s["in"][i]
	epts.append_array(xf * q)
	ecols.append_array(_ink(fx, i, fl).slice(0, q.size()))
	q = s.out
	epts.append_array(xf * q)
	var n: int = ecols.size()
	ecols.resize(epts.size())
	var c: Color = fx._wout(k, fl)
	for j in range(n, ecols.size()):
		ecols[j] = c


## 攒着的圈：实底一次提交，两道边交给 w 的批（等它提交，盖在实底上）
func flush(w, cv) -> void:
	if epts.is_empty():
		return
	if not pts.is_empty():   # 刚出来的头一档，墨团还没铺开，只有两道边
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), PackedInt32Array(), pts, cols, uv, PackedInt32Array(), PackedFloat32Array(), sheets[pal].get_rid())
	w._tbb.pts.append_array(epts)
	w._tbb.cols.append_array(ecols)
	for a in [pts, uv, cols, epts, ecols]:
		a.clear()


## 4 种墨团排成一行，颜色 = 这只 Boss 的实底色
func _sheet(fx) -> Texture2D:
	var im := Image.create(N * 4, N, false, Image.FORMAT_RGBA8)
	for j in 4:
		im.blit_rect((fx._wblob(j) as Texture2D).get_image(), Rect2i(0, 0, N, N), Vector2i(j * N, 0))
	return ImageTexture.create_from_image(im)


static func _snap(p: Vector2) -> Vector2:
	return ((FAR + p) / PX).floor() * PX - FAR


## 圈上 SEG 个点，半径起伏 ±2；返回 [点, 这一段画不画]
static func _loop(r: float, gy: float, sd: int, gap: int) -> Array:
	var l := PackedVector2Array()
	var on := PackedByteArray()
	for i in SEG + 1:
		var a: float = TAU * float(i) / float(SEG)
		var h: int = absi(hash(Vector2i(sd, i % SEG)))
		l.append(_snap(Vector2(cos(a), sin(a) * gy) * (r + float(h % 5) - 2.0)))
		on.append(1 if h % gap != 0 else 0)
	return [l, on]


static func _like(tb) -> Object:
	var b := TriBatch.new()
	b.min_w = tb.min_w
	b.cell = tb.cell
	b.grid_lines = tb.grid_lines
	return b


## 判定边（宽 2）
static func _outer(tb, r: float, sd: int, gy: float) -> PackedVector2Array:
	var b = _like(tb)
	var q: Array = _loop(r, gy, sd + 9, 7)
	for i in range(1, SEG + 1):
		if q[1][i] == 1:
			b.line_q(q[0][i - 1], q[0][i], Color.WHITE, 2.0)
	return b.pts


## 往里收的亮边：每一段先衬线（宽 5）再亮边（宽 3）
static func _inner(tb, r: float, sd: int, i0: int, gy: float) -> PackedVector2Array:
	var b = _like(tb)
	var q: Array = _loop(r * (1.0 - 0.85 * mid(i0)), gy, sd + 5, 11)
	for i in range(1, SEG + 1):
		if q[1][i] == 1:
			b.line_q(q[0][i - 1], q[0][i], Color.WHITE, 5.0)
			b.line_q(q[0][i - 1], q[0][i], Color.WHITE, 3.0)
	return b.pts


## 收缩边的颜色：一段 12 个顶点，衬线 6 个、亮边 6 个
func _ink(fx, i: int, fl: bool) -> PackedColorArray:
	var key: int = (int(fx.wpal) * KN + i) * 2 + (1 if fl else 0)
	if not inks.has(key):
		var k: float = mid(i)
		var a: Color = fx._wsh()
		var b := Color(fx._wedge(k, fl), 0.75 + 0.25 * k)
		var c := PackedColorArray()
		c.resize(SEG * 12)
		for j in SEG * 12:
			c[j] = a if j % 12 < 6 else b
		inks[key] = c
	return inks[key]


## 实底：26 像素一格撒墨团，前四分之一从圆心往外铺开，之后越来越浓。铺满以后只有颜色在变，点和贴图坐标共用
static func _disc(l: Array, r: float, sd: int, i0: int, gy: float) -> Array:
	var k: float = mid(i0)
	var kf: float = clampf(k * 4.0, 0.0, 1.0)
	var al: float = 0.45 + 0.35 * k
	var o := PackedVector2Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var n: int = int(ceil(r / ST))
	for iy in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var h: int = absi(hash(Vector2i(sd + 3 + ix * 31, iy)))
			var off := Vector2(float(ix) * ST + float(h % 11) - 5.0, float(iy) * ST + float((h >> 4) % 11) - 5.0)
			var d: float = off.length() / r
			if d > kf:
				continue
			var sz: float = ST * (2.1 + float((h >> 8) % 40) / 100.0) * (1.0 - 0.35 * d)
			var tl: Vector2 = _snap(Vector2(off.x, off.y * gy) - Vector2(sz, sz * gy) * 0.5)
			var a: float = al * clampf((kf - d) / 0.25, 0.0, 1.0) * (0.75 + 0.5 * float((h >> 12) % 5) / 4.0)
			for q in QUAD:
				o.append(tl + q * Vector2(sz, sz * gy))
				u.append(Vector2((float(h % 4) + q.x) * 0.25, q.y))
				c.append(Color(1, 1, 1, a))
	if kf >= 1.0:
		for x in l:
			if x is Array and (x[0] as PackedVector2Array) == o:
				return [x[0], x[1], c]
	return [o, u, c]

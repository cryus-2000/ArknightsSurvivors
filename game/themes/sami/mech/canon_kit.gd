extends RefCounted
## 「照原作改画面」的 Boss 共用的小工具（木裂起用；意志、双王、克雷松写在前面，各自留着一份）：烘好的小件怎么贴、崩雪、砸裂的地、震屏、后坐、连着不断的边。
## 只画：不碰判定，随机一律用 g.vrng。子类给 cells（格子表）和 PATH（贴图），每帧先调 begin()。

const Look = preload("res://scripts/render/look.gd")
const FD = preload("res://scripts/render/frame_dst.gd")

const PX := 2.0
const GLOW := Color(1.25, 1.25, 1.25)   # 自己发亮的：抵掉场地压暗
const SNOW := [Color8(238, 246, 252), Color8(196, 214, 234), Color8(142, 164, 200), Color8(92, 108, 152)]

var g
var tx: Texture2D
var cells := {}
var glow := GLOW
var lit_on := false
var fore: Array = []       # 这一帧要压在单位上面的 [画到哪, 取哪块, 颜色]：mid 里排好，front 里画
var clods: Array = []      # 崩起来的雪块 [地上的点, 横着的速度, 往上的速度, 几时, 几秒, 边长, 颜色]
var stars: Array = []      # 砸出来的放射裂痕 [中心, 几时, 种子, 多长, 留几秒]
var kick := {}             # 本体后坐 {d: 往哪边, t0}
var own := Vector2.INF     # 它脚下在哪：站在它身后的东西不压它


func _init(game) -> void:
	g = game


## path：小件贴图（手机网页登场前已经提前读好，game.PF_RES）
func begin(path: String) -> void:
	if tx == null:
		tx = load(path)
	glow = FD.capc(GLOW)
	lit_on = Look.actor_mod_begin(g) == 2
	if lit_on and Look._lt.is_empty():
		Look.actor_mod_lut_build()


func lit(p: Vector2) -> Color:
	return Look.actor_mod_lut(p) if lit_on else Color.WHITE


static func feet(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, float(e.r) * 0.8 + 6.0)


static func h2(a: int, b: int) -> int:
	return absi(hash(Vector2i(a, b)))


## 从 0 到 1 先快后慢
static func ease_out(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return 1.0 - (1.0 - k) * (1.0 - k)


static func snap(p: Vector2) -> Vector2:
	return (p / PX).round() * PX


## 地上的圆：c 为心、半径 r、角度 a 的那一点（纵向压扁，和判定同一个比例）
func gp(c: Vector2, r: float, a: float) -> Vector2:
	return c + Vector2(cos(a), sin(a) * g.combat.GROUND_Y) * r


## ---- 贴小件
func emit(dst: Rect2, src: Rect2, mod: Color, fwd: bool) -> void:
	if fwd:
		fore.append([dst, src, mod])
	else:
		g.wcv.draw_texture_rect_region(tx, dst, src, mod)


## 一格画到 p（foot = 格子里哪一点对准 p，按纹素）；cut = 从下面截掉几纹素（从地里冒出来的）
func spr(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, fwd := false, cut := 0.0) -> void:
	var c: Array = cells[cell]
	var tl: Vector2 = (p / PX).floor() - Vector2(float(c[2]) - foot.x if flip else foot.x, foot.y - floorf(cut)).floor()
	var hh: float = float(c[3]) - floorf(cut)
	if hh <= 0.0:
		return
	emit(Rect2(tl * PX, Vector2(-c[2] if flip else c[2], hh) * PX), Rect2(c[0] + c[2] * i, c[1], c[2], hh), mod, fwd)


## 正中对准 p
func mid_at(cell: String, i: int, p: Vector2, mod: Color, flip := false) -> void:
	spr(cell, i, p, Vector2(cells[cell][2], cells[cell][3]) * 0.5, mod, flip)


## 立着的一件：在队长脚下以南的压在他上面，挡着他就半透明
func stand(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, cut := 0.0) -> void:
	var c: Array = cells[cell]
	var q: Vector2 = g.ppos
	var fwd: bool = p.y > q.y + 16.0 and not (p.y < own.y and absf(p.x - own.x) < float(c[2]) + 60.0 and p.y > own.y - 190.0)
	if fwd and absf(p.x - q.x) < float(c[2]) + 12.0 and p.y - foot.y * PX < q.y + 4.0:
		mod.a *= 0.5
	spr(cell, i, p, foot, mod, flip, fwd, cut)


func flush_fore() -> void:
	for q in fore:
		g.wcv.draw_texture_rect_region(tx, q[0], q[1], q[2])
	fore.clear()


## 沿一串中线点贴一条横着的贴图。us = 每个点取贴图的哪一段（0 = 左头，1 = 右头），hw = 半宽
func strip(p: PackedVector2Array, us: PackedFloat32Array, cell: String, kind: int, hw: float, col: Color, off := Vector2.ZERO, bright := false, hws := PackedFloat32Array()) -> void:
	var n: int = p.size()
	if n < 2:
		return
	var c: Array = cells[cell]
	var sz := Vector2(tx.get_size())
	var v0: float = float(c[1]) / sz.y
	var v1: float = float(c[1] + c[3]) / sz.y
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var d: Vector2 = (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * (hw if hws.is_empty() else hw * hws[i])
		var u: float = (float(c[0] + c[2] * kind) + 0.5 + (float(c[2]) - 1.0) * us[i]) / sz.x
		pts.append(p[i] + d + off)
		pts.append(p[i] - d + off)
		uvs.append(Vector2(u, v1))
		uvs.append(Vector2(u, v0))
		var m: Color = col * lit(p[i]) if bright else col
		cols.append(m)
		cols.append(m)
		if i < n - 1:
			for q in [0, 1, 2, 1, 3, 2]:
				idx.append(i * 2 + q)
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## ---- 边和底
## 连着不断的一圈边：底下深色衬线，上面亮线。判定没有缺口的招都用它，不许断开。
## 亮线别用 2：两头都落在像素格上的斜线，2 宽会一个像素都不剩（tri_batch.line_q），圈就黑了
func rim(w, p: PackedVector2Array, k: float, lo: Color, hi: Color, closed := true, wd := 3.0) -> void:
	w.tb_lines(p, Color(0.02, 0.02, 0.05, 0.42 + 0.3 * k), wd + 4.0, closed)
	w.tb_lines(p, Color(1.2, 1.2, 1.2) if k > 0.92 else lo.lerp(hi, clampf(k * 1.15, 0.0, 1.0)), wd, closed)


## 地上一个圆的外形，边缘带一点点起伏（不超过 2 像素）
func disc(c: Vector2, r: float, sd: int, wob := 2.0) -> PackedVector2Array:
	var n: int = clampi(int(r / 3.5), 18, 72)
	var key := Vector2i(sd, n)
	var u = _dc.get(key)
	if u == null:   # 每个方向和它的起伏量只算一次
		u = PackedVector3Array()
		for i in n:
			var d: Vector2 = gp(Vector2.ZERO, 1.0, TAU * float(i) / float(n))
			u.append(Vector3(d.x, d.y, float(h2(sd, i) % 100) / 50.0 - 1.0))
		if _dc.size() > 400:
			_dc.clear()
		_dc[key] = u
	var p := PackedVector2Array()
	p.resize(n)
	var i := 0
	for q: Vector3 in u:
		p[i] = ((c + Vector2(q.x, q.y) * (r + q.z * wob)) / PX).round() * PX
		i += 1
	return p


static var _dc := {}   # (种子, 点数) → 每个方向的单位向量和起伏


## 扇子一样从中心铺出去的一块：外沿一圈点，三角形一片片铺（不会凹进去出错）
func fan_fill(w, c: Vector2, p: PackedVector2Array, col: Color, closed := true) -> void:
	w.tb_star(c, p, col, closed)


## 折线每 st 取一点，拐角留着
static func along(p: PackedVector2Array, st: float) -> PackedVector2Array:
	var q := PackedVector2Array([p[0]])
	for i in p.size() - 1:
		var n: int = maxi(1, roundi(p[i].distance_to(p[i + 1]) / st))
		for z in n:
			q.append(p[i].lerp(p[i + 1], float(z + 1) / float(n)))
	return q


## 沿折线的一条毛边带子，两头收尖：f0–f1 = 画哪一段，lays = [[占半宽几成, 颜色], …] 从下往上叠
func rag(w, q: PackedVector2Array, f0: float, f1: float, hw: float, sd: int, lays: Array) -> void:
	var n: int = q.size() - 1
	if n < 1 or f1 - f0 < 0.001:
		return
	var i0: int = int(f0 * n)
	var i1: int = mini(ceili(f1 * n), n)
	var m: int = i1 - i0 + 1
	var cs := PackedVector2Array()   # 每一点的中线、往两边伸多远，几层共用
	var ea := PackedVector2Array()
	var eb := PackedVector2Array()
	for x0 in range(i0, i1 + 1):
		var x: float = clampf(float(x0), f0 * n, f1 * n)
		var z: int = mini(int(x), n - 1)
		var nv: Vector2 = (q[mini(x0 + 1, n)] - q[maxi(x0 - 1, 0)]).normalized().orthogonal()
		var h: float = hw * minf(1.0, minf(x - f0 * n, f1 * n - x) / 3.0 + 0.1)
		cs.append(q[z].lerp(q[z + 1], x - float(z)))
		ea.append(nv * h * (0.62 + float(h2(sd, x0) % 50) / 100.0))
		eb.append(nv * h * (0.62 + float(h2(sd + 9, x0) % 50) / 100.0))
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	a.resize(m)
	b.resize(m)
	for lay in lays:
		var k: float = lay[0]
		for i in m:
			a[i] = cs[i] + ea[i] * k
			b[i] = cs[i] - eb[i] * k
		w.tb_band(a, b, lay[1])


## 从 c 往外裂的一道弯弯的缝
func crack(c: Vector2, a: float, r0: float, r1: float, sd: int, bend := 0.35) -> PackedVector2Array:
	var p := PackedVector2Array()
	for z in 7:
		p.append(gp(c, lerpf(r0, r1, float(z) / 6.0), a + (float(h2(sd, z) % 100) / 100.0 - 0.5) * bend))
	return p


## ---- 力量感
func shake(px: float) -> void:
	if g.ult != null:
		g.ult.shake(px, 0.12)


## 崩一把雪块：dir = 往哪边崩（ZERO = 四面），spd = 横着多快，up = 往上多快
func clod(p: Vector2, n: int, dir: Vector2, spd: float, up := 240.0, pal: Array = SNOW) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in maxi(1, roundi(float(n) * Cfg.fx_density())):
		if clods.size() >= 150:
			clods.pop_front()
		var a: float = rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randf_range(-0.7, 0.7)
		clods.append([p + Vector2(rng.randf_range(-7, 7), rng.randf_range(-4, 4)), Vector2(cos(a), sin(a) * 0.7) * spd * rng.randf_range(0.35, 1.0), up * rng.randf_range(0.5, 1.0), g.t, rng.randf_range(0.5, 0.75),
			[4.0, 6.0, 8.0, 10.0][rng.randi() % 4], pal[rng.randi() % pal.size()]])


func clod_line(a: Vector2, b: Vector2, step: float, spd: float, pal: Array = SNOW) -> void:
	var L: float = a.distance_to(b)
	var d: Vector2 = (b - a) / maxf(1.0, L)
	for i in int(L / step):
		var s: float = 1.0 if i % 2 else -1.0
		clod(a + d * step * (float(i) + 0.5) + d.orthogonal() * s * 10.0, 2, d.orthogonal() * s, spd, 240.0, pal)


func clods_draw(w, now: float) -> void:
	clods = clods.filter(func(q): return now - float(q[3]) < float(q[4]))
	for q in clods:
		var u: float = now - float(q[3])
		var ft: float = 2.0 * float(q[2]) / 1000.0   # 落地的时刻：之后停在原地
		var p: Vector2 = (q[0] as Vector2) + (q[1] as Vector2) * minf(u, ft)
		var z: float = maxf(0.0, float(q[2]) * u - 500.0 * u * u)
		var s: float = q[5]
		if float(q[4]) - u < 0.12:
			s = maxf(2.0, s - 4.0)
		var o: Vector2 = snap(p)
		if z > 3.0:
			w.tb_quad(o + Vector2(0, 0), o + Vector2(s, 0), o + Vector2(s, 2), o + Vector2(0, 2), Color(0.05, 0.08, 0.16, 0.35))
		o.y -= roundf(z / PX) * PX + s
		var h: int = h2(int(float(q[3]) * 997.0), int(q[0].x * 7.0))
		var f: float = float(h % 3) * 0.12
		var a: Vector2 = o + Vector2(s * (0.1 + f), -s * 0.15)
		var b: Vector2 = o + Vector2(s * 1.05, s * (0.1 + f))
		var c: Vector2 = o + Vector2(s * (0.95 - f), s)
		var d: Vector2 = o + Vector2(-s * 0.1, s * (0.9 - f))
		w.tb_quad(a, b, c, d, q[6])
		if s > 4.0:   # 背光的下半边
			w.tb_quad(d.lerp(a, 0.42), c.lerp(b, 0.42), c, d, (q[6] as Color).darkened(0.42))
	w.tb_flush()


## 砸裂的地：放射裂缝，头两帧芯子发白，之后变成 dk 的深缝，最后从里往外合上
func stars_draw(w, now: float, dk: Array) -> void:
	stars = stars.filter(func(q): return now - float(q[1]) < float(q[4]))
	for q in stars:
		var u: float = now - float(q[1])
		var life: float = q[4]
		for i in 9:
			var h: int = h2(int(q[2]), i)
			var a: float = TAU * (float(i) + float(h % 60) / 100.0) / 9.0
			var p: PackedVector2Array = crack(q[0], a, float(q[3]) * 0.14, float(q[3]) * (0.6 + float(h / 60 % 90) / 200.0), h)
			rag(w, p, clampf((u - life + 0.4) / 0.4, 0.0, 1.0), clampf(u / 0.07, 0.0, 1.0), 9.0 if u < 0.07 else 7.0, h, [[1.0, dk[2]], [0.6, Color(1.25, 1.25, 1.25)]] if u < 0.07 else [[1.0, dk[1]], [0.6, dk[0]]])
	w.tb_flush()


## 本体压低发抖（left = 离出手还有几秒）、后坐（kick）、落地压扁：写给 world 画本体时用
func body_feel(e: Dictionary, now: float, left: float, since: float) -> void:
	var off := Vector2.ZERO
	var sq := Vector2.ONE
	var k: float = now - float(kick.t0) if not kick.is_empty() else INF
	if k < 0.28:
		off = (kick.d as Vector2) * 12.0 * pow(1.0 - k / 0.28, 2.0)
		sq = Vector2(1.08, 0.93) if k < 0.08 else Vector2.ONE
	elif since < 0.24:
		sq = Vector2(1.12, 0.9) if since < 0.08 else (Vector2(0.96, 1.05) if since < 0.17 else Vector2.ONE)
	elif left < 0.4:
		var c: float = 1.0 - left / 0.4
		sq = Vector2(1.0 + 0.07 * c, 1.0 - 0.08 * c)
		off = Vector2([-PX, PX][int(now * 24.0) % 2] if c > 0.35 else 0.0, 0.0)
	if off == Vector2.ZERO:
		e.erase("sfx_off")
	else:
		e["sfx_off"] = snap(off)
	if sq == Vector2.ONE:
		e.erase("sfx_sq")
	else:
		e["sfx_sq"] = sq

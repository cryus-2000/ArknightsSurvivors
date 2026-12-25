extends RefCounted
## 「照原作改画面」的 Boss 共用的小工具（木裂起用；意志、双王、克雷松写在前面，各自留着一份）：烘好的小件怎么贴、崩雪、砸裂的地、震屏、后坐、连着不断的边。
## 只画：不碰判定，随机一律用 g.vrng。子类给 cells（格子表）和 PATH（贴图），每帧先调 begin()。

const Look = preload("res://scripts/render/look.gd")
const FD = preload("res://scripts/render/frame_dst.gd")
const Hit = preload("res://scripts/render/canon/canon_hit.gd")

const PX := 2.0
const GLOW := Color(1.25, 1.25, 1.25)   # 自己发亮的：抵掉场地压暗
const SNOW := [Color8(238, 246, 252), Color8(196, 214, 234), Color8(142, 164, 200), Color8(92, 108, 152)]

var g
var tx: Texture2D
var cells := {}
var glow := GLOW
var lit_on := false
var fore: Array = []       # 这一帧要压在单位上面的 [画到哪, 取哪块, 颜色]：mid 里排好，front 里画
var hit                    # 命中质感（canon_hit.gd）：照地光、爆亮、碎块、溅痕
var stars: Array = []      # 砸出来的放射裂痕 [中心, 几时, 种子, 多长, 留几秒]
var waves: Array = []      # 往外推的一圈浪 {p, a, half, r0, r1, t0, dur, sd}
var hot: Array = []        # 裂缝刚裂开时的热色 [亮, 中, 暗]：一档一档冷下去；空 = 直接变深缝
var boomy := true          # 整圈的浪头一炸就是一团尖、浪头上一排土尖；水的（伊莎玛拉）关掉，改成零零星星甩出去的水珠
var kick := {}             # 本体后坐 {d: 往哪边, t0}
var own := Vector2.INF     # 它脚下在哪：站在它身后的东西不压它


func _init(game) -> void:
	g = game
	hit = Hit.new(game)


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
		if _rec != null:
			_rec.append([1, dst, src, mod])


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


## 贴地不动的一件：贴到哪、取哪一格，算好存着，画的时候一次 draw_texture_rect_region
func spot(cell: String, i: int, p: Vector2, flip := false) -> Array:
	var c: Array = cells[cell]
	var foot := Vector2(c[2], c[3]) * 0.5
	var tl: Vector2 = (p / PX).floor() - Vector2(float(c[2]) - foot.x if flip else foot.x, foot.y).floor()
	return [Rect2(tl * PX, Vector2(-c[2] if flip else c[2], c[3]) * PX), Rect2(c[0] + c[2] * i, c[1], c[2], c[3])]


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
	if not _bat.is_empty():
		_bat_add(pts, uvs, cols, idx)
		return
	if _rec != null:
		_rec.append([2, idx, pts, cols, uvs])
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 几条贴图带子攒成一次提交：bat_open() 之后的 strip / ribbon 都先攒着，bat_shut() 拿走整包，bat_draw 画（同一包可以连着画好几帧）
var _bat: Array = []

func bat_open() -> void:
	_bat = [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]


func bat_shut() -> Array:
	var b: Array = _bat
	_bat = []
	return b


func bat_draw(b: Array) -> void:
	if not (b[3] as PackedInt32Array).is_empty():
		if _rec != null:
			_rec.append([2, b[3], b[0], b[2], b[1]])
		RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), b[3], b[0], b[2], b[1], PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


func _bat_add(pts: PackedVector2Array, uvs: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array) -> void:
	var at: int = (_bat[0] as PackedVector2Array).size()
	_bat[0].append_array(pts)
	_bat[1].append_array(uvs)
	_bat[2].append_array(cols)
	for i in idx:
		_bat[3].append(at + i)


## 直的一条带子（只有两头），攒进 bat：u1 = 右头取到贴图的哪里
func ribbon(a: Vector2, b: Vector2, u1: float, cell: String, kind: int, hw: float, col: Color) -> void:
	var c: Array = cells[cell]
	var sz := Vector2(tx.get_size())
	var d: Vector2 = (b - a).normalized().orthogonal() * hw
	var x0: float = (float(c[0] + c[2] * kind) + 0.5) / sz.x
	var x1: float = x0 + (float(c[2]) - 1.0) * u1 / sz.x
	var v0: float = float(c[1]) / sz.y
	var v1: float = float(c[1] + c[3]) / sz.y
	var at: int = (_bat[0] as PackedVector2Array).size()
	_bat[0].append_array([a + d, a - d, b + d, b - d])
	_bat[1].append_array([Vector2(x0, v1), Vector2(x0, v0), Vector2(x1, v1), Vector2(x1, v0)])
	_bat[2].append_array([col, col, col, col])
	_bat[3].append_array([at, at + 1, at + 2, at + 1, at + 3, at + 2])


## 慢慢动的一大片（水面、潮边）不用每帧重算：beat 变了才重新算一遍，其余帧把上次算好的三角形和贴图带子原样再交一次。
## fn 里只往批里画，不许自己 tb_flush。贴图带子压在三角形上面
var _held := {}

func held(w, key, beat: int, fn: Callable) -> void:
	var c = _held.get(key)
	if c == null or int(c[0]) != beat:
		var m: int = w.tb_mark()
		bat_open()
		fn.call()
		var b: Array = bat_shut()
		if _held.size() > 40:
			_held.clear()
		_held[key] = [beat, w.tb_cut(m), w.tb_cut_cols(m), b]
		if not (b[3] as PackedInt32Array).is_empty():
			w.tb_flush()
			bat_draw(b)
		return
	w.tb_raw(c[1], c[2])
	if not (c[3][3] as PackedInt32Array).is_empty():
		w.tb_flush()
		bat_draw(c[3])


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
var _rj := {}   # rag 的毛边起伏量：sd → 每点两个数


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
	if f0 <= 0.0 and f1 >= 1.0:   # 整条都画（多数情形）：中线就是 q，起伏量按 sd 只算一次
		cs = q
		var jt = _rj.get(sd)
		if jt == null or jt.size() < m * 2:
			jt = PackedFloat32Array()
			for x0 in m:
				jt.append(0.62 + float(h2(sd, x0) % 50) / 100.0)
				jt.append(0.62 + float(h2(sd + 9, x0) % 50) / 100.0)
			if _rj.size() > 400:
				_rj.clear()
			_rj[sd] = jt
		var last: Vector2 = q[0]
		for x0 in m:
			var nx: Vector2 = q[x0 + 1 if x0 < n else n]
			var nv: Vector2 = (nx - last).normalized().orthogonal() * (hw * minf(1.0, float(mini(x0, n - x0)) / 3.0 + 0.1))
			last = q[x0]
			ea.append(nv * jt[x0 * 2])
			eb.append(nv * jt[x0 * 2 + 1])
		i1 = i0 - 1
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
	hit.clod(p, n, dir, spd, up, pal)


func clod_line(a: Vector2, b: Vector2, step: float, spd: float, pal: Array = SNOW) -> void:
	var L: float = a.distance_to(b)
	var d: Vector2 = (b - a) / maxf(1.0, L)
	for i in int(L / step):
		var s: float = 1.0 if i % 2 else -1.0
		clod(a + d * step * (float(i) + 0.5) + d.orthogonal() * s * 10.0, 2, d.orthogonal() * s, spd, 240.0, pal)


func clods_draw(w, now: float) -> void:
	hit.clods_draw(w, now)


## 砸裂的地：先是溅开的痕，再是放射裂缝。头两帧芯子发白，按 hot 冷下去，之后变成 dk 的深缝，最后从里往外合上
func stars_draw(w, now: float, dk: Array) -> void:
	hit.splats_draw(w, now)
	if not stars.is_empty():
		calm(w, "stars", stars.size(), now, _stars_in.bind(dk))
	w.tb_flush()


## 一整层（三角形、贴图、贴图带子都算）每秒只重算 30 次，中间的帧把上一次交出去的原样再交一遍。
## half = 错开半拍（地面层和单位层轮着算，不挤在同一帧）；live = 这会儿有东西冲得很快，得帧帧重算
var _tape := {}
var _rec = null
func taped(w, key: String, half: bool, live: bool, now: float, fn: Callable) -> void:
	var tk: int = int(now * 30.0 + (0.5 if half else 0.0))
	var had = _tape.get(key)
	w.tb_flush()
	if not live and had != null and had[0] == tk:
		var ci: RID = g.wcv.get_canvas_item()
		for q in had[1]:
			match q[0]:
				0: RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), q[1], q[2])
				1: g.wcv.draw_texture_rect_region(tx, q[1], q[2], q[3])
				2: RenderingServer.canvas_item_add_triangle_array(ci, q[1], q[2], q[3], q[4], PackedInt32Array(), PackedFloat32Array(), tx.get_rid())
		fore.append_array(had[2])
		return
	if live:   # 帧帧重算的时候不录，里头各层自己那份 30 次的存着用
		_tape.erase(key)
		fn.call()
		w.tb_flush()
		return
	var n0: int = fore.size()
	_rec = []
	w._tbb.tape = _rec
	fn.call()
	w.tb_flush()
	w._tbb.tape = null
	_tape[key] = [tk, _rec, fore.slice(n0)]
	_rec = null


## 每秒只重算 30 次的一层：中间的帧把上一次的三角形原样再交一遍（像素特效本来就是一格一格跳的，看不出差别）。
## fn(w, now) 里只许往 w 的三角形批里画、不许 flush；n = 这一层现在有几件，变了就马上重算
var _tk := {}
func calm(w, key, n: int, now: float, fn: Callable) -> void:
	if _rec != null:   # 整层在录：这一帧反正要重算，不用另存一份
		fn.call(w, now)
		return
	var tk: int = int(now * 30.0)
	var had = _tk.get(key)
	if had != null and had[0] == tk and had[1] == n:
		w.tb_raw(had[2], had[3])
		return
	var mk: int = w.tb_mark()
	fn.call(w, now)
	if _tk.size() > 60:   # 预警各有各的种子，攒多了清一次
		_tk.clear()
	_tk[key] = [tk, n, w.tb_cut(mk), w.tb_cut_cols(mk)]


func _stars_in(w, now: float, dk: Array) -> void:
	stars = stars.filter(func(q): return now - float(q[1]) < float(q[4]))
	for q in stars:
		var u: float = now - float(q[1])
		var life: float = q[4]
		if q.size() < 6:   # 九条缝的走法不变，只算一次
			var ps: Array = []
			for i in 9:
				var h: int = h2(int(q[2]), i)
				ps.append(crack(q[0], TAU * (float(i) + float(h % 60) / 100.0) / 9.0, float(q[3]) * 0.14, float(q[3]) * (0.6 + float(h / 60 % 90) / 200.0), h))
			q.append(ps)
		var full: bool = u >= 0.07 and u <= life - 0.4   # 裂到头、还没合上：外形定住了，只换颜色
		if full and q.size() < 7:
			var bk: Array = []
			for i in 9:
				var m: int = w.tb_mark()
				rag(w, q[5][i], 0.0, 1.0, 7.0, h2(int(q[2]), i), [[1.0, dk[1]]])
				var one: PackedVector2Array = w.tb_cut(m)
				m = w.tb_mark()
				rag(w, q[5][i], 0.0, 1.0, 7.0, h2(int(q[2]), i), [[0.55, dk[0]]])
				bk.append([one, w.tb_cut(m)])
			q.append(bk)
		for i in 9:
			var h: int = h2(int(q[2]), i)
			var p: PackedVector2Array = q[5][i]
			var lays: Array = [[1.0, dk[1]], [0.6, dk[0]]]
			if u < 0.07:
				lays = [[1.0, dk[2]], [0.6, Color(1.25, 1.25, 1.25)]]
			elif not hot.is_empty():   # 冷得有快有慢：每条缝差一点
				var v: float = u * (0.8 + float(h % 50) / 100.0)
				if v < 0.17:
					lays = [[1.0, hot[1]], [0.6, hot[0]]]
				elif v < 0.34:
					lays = [[1.0, hot[2]], [0.55, hot[1]]]
				elif v < 0.56:
					lays = [[1.0, dk[1]], [0.5, hot[2]]]
			if full:
				w.tb_solid(q[6][i][0], Vector2.ZERO, lays[0][1])
				w.tb_solid(q[6][i][1], Vector2.ZERO, lays[1][1])
				continue
			rag(w, p, clampf((u - life + 0.4) / 0.4, 0.0, 1.0), clampf(u / 0.07, 0.0, 1.0), 9.0 if u < 0.07 else 7.0, h, lays)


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


## 浪的颜色 [炸开那一下最亮的, 头两帧的浪头, 浪头, 浪身, 底边]
func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.2, 1.2, 1.2), Color(1.12, 1.16, 1.2), SNOW[0], SNOW[1], SNOW[3]]


## 扇面的浪头：连成一道往前拱的料堆，前沿鼓着大小不一的包，迎光、本色、背阴三档，后面拖着碎料；越推越矮，碎成几截
func _roll(w, at: Callable, r: float, f0: float, f1: float, L: float, k: float, sd: int, pal: Array, al: float) -> void:
	var m: int = clampi(int(L / 17.0), 4, 36)   # 几个包
	var big: float = lerpf(1.0, 0.4, k)
	var a := PackedVector2Array()   # 每一列的前沿、后沿
	var b := PackedVector2Array()
	var on := PackedInt32Array()
	for z in m * 3 + 1:
		var h: int = h2(sd + 17, mini(z / 3, m - 1))
		var t: float = (float(z % 3) + 0.5) / 3.0 * 2.0 - 1.0 if z < m * 3 else 1.0
		var bump: float = (5.0 + float(h % 13)) * sqrt(1.0 - t * t * 0.8) * big
		var end: float = clampf(minf(float(z), float(m * 3 - z)) / 4.0, 0.25, 1.0)   # 两头收细
		var f: float = lerpf(f0, f1, float(z) / float(m * 3))
		a.append(snap(at.call(r + bump * end, f)))
		b.append(snap(at.call(r - (13.0 + float(h / 13 % 16)) * big * end, f)))
		on.append(0 if float(h / 200 % 100) / 100.0 < (k - 0.55) * 1.6 else 1)   # 推到头了才散
	var up := Vector2(0, -PX * roundf(5.0 * big))
	for z in a.size() - 1:
		if on[z] == 1:
			w.tb_quad(a[z] + Vector2(0, 6), a[z + 1] + Vector2(0, 6), b[z + 1] + Vector2(0, 6), b[z] + Vector2(0, 6), Color(0.05, 0.08, 0.16, 0.3 * al))
	for z in a.size() - 1:   # 背阴的底
		if on[z] == 1:
			w.tb_quad(a[z], a[z + 1], b[z + 1], b[z], Color(pal[4], al))
	for z in a.size() - 1:
		if on[z] == 1:
			w.tb_quad(a[z] + up, a[z + 1] + up, a[z + 1].lerp(b[z + 1], 0.8) + up, a[z].lerp(b[z], 0.8) + up, Color(pal[3], al))
	for z in a.size() - 1:
		if on[z] == 1:
			w.tb_quad(a[z] + up, a[z + 1] + up, a[z + 1].lerp(b[z + 1], 0.5) + up, a[z].lerp(b[z], 0.5) + up, Color(pal[1] if k < 0.35 else pal[2], al))
	for z in m * 2:   # 前沿甩出去的碎料
		var h: int = h2(sd + 53, z)
		var c: Vector2 = snap(at.call(r + 10.0 + float(h % 26) * (0.4 + k), lerpf(f0, f1, float(h / 30 % 100) / 100.0)) + Vector2(0, -float(h / 7 % 16)))
		var s1: float = PX * float(1 + h / 11 % 2)
		w.tb_quad(c, c + Vector2(s1, 0), c + Vector2(s1, s1), c + Vector2(0, s1), Color(pal[2 + h / 5 % 2], al))


## 往外推的一圈浪：头一帧先炸开一团尖（hit.boom），浪头断成几截、有快有慢地推到边，越推越碎。颜色看 wave_pal
## 每秒重算 30 次，中间的帧照上一次的再交一遍
func _waves(w, now: float) -> void:
	waves = waves.filter(func(q): return now - float(q.t0) < float(q.dur))
	if not waves.is_empty():
		var tk: int = int(now * 30.0) * 64 + waves.size()
		if _wk[0] == tk and is_same(_wk[1], waves[-1]):
			w.tb_raw(_wk[2], _wk[3])
		else:
			var mk: int = w.tb_mark()
			_waves_in(w, now)
			_wk = [tk, waves[-1], w.tb_cut(mk), w.tb_cut_cols(mk)]
		w.tb_flush()
	hit.booms_draw(w, now)


var _wk: Array = [-1, null, PackedVector2Array(), PackedColorArray()]
func _waves_in(w, now: float) -> void:
	for q in waves:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var k: float = u / float(q.dur)
		var al: float = 1.0 - k * k * k
		var pal: Array = wave_pal(q)
		var full: bool = float(q.half) > 3.0
		if full and (boomy or q.get("boom", false)) and not q.has("bm"):   # 只有砸地的整圈才炸；横扫的扇面有自己的弧光
			q["bm"] = true
			hit.boom(q.p, float(q.r1), float(q.t0), int(q.sd), [pal[0], pal[2], pal[3]])
		var at := func(r: float, f: float) -> Vector2:
			var a1: float = float(q.a) + float(q.half) * lerpf(-1.0, 1.0, f)
			return gp(q.p, r, a1) if full else (q.p as Vector2) + Vector2.from_angle(a1) * r
		var hi: Color = pal[1] if u < 0.07 else pal[2]
		var r0: float = lerpf(float(q.r0), float(q.r1) - 12.0, ease_out(k))
		if not full:   # 横扫的扇面：浪头是一整道翻滚的料，不断开（没有缺口的招，边缘不许画断）
			_roll(w, at, r0, 0.0, 1.0, 2.0 * float(q.half) * r0, k, h2(int(q.sd), 0), pal, al)
			continue
		var m: int = 7
		var qp: Vector2 = q.p
		var aa: float = float(q.a) - float(q.half)
		var ah: float = 2.0 * float(q.half)
		var few: int = 2 if q.get("thin", false) else 4   # 一次炸开好几处的（潮汐柱）：浪身疏一半
		for s in m:   # 一截一截的浪头：长短、快慢、碎得早晚都不一样
			var h: int = h2(int(q.sd), s)
			var cut: float = (k * float(h % 26) / 100.0 + 0.5 * k * k) * 0.5
			var f0: float = (float(s) + cut) / float(m)
			var f1: float = (float(s) + 1.0 - cut) / float(m)
			var r: float = r0 * (0.9 + float(h / 20 % 12) / 100.0)
			var n: int = maxi(3, int(float(q.half) * 14.0 * (f1 - f0)))
			var arc := PackedVector2Array()
			for z in n + 1:
				arc.append(gp(qp, r, aa + ah * lerpf(f0, f1, float(z) / float(n))))
			for z in n * few:   # 浪身：一块块翻起来的料，越靠后越稀越小（原来是一片平涂的半透明）
				var hz: int = h2(h + 91, z)
				var bk: float = pow(float(hz % 100) / 100.0, 1.5)
				var s1: float = PX * roundf(lerpf(4.0, 2.0, bk) * (1.0 - 0.4 * k) + float(hz / 100 % 2))
				var c: Vector2 = snap(gp(qp, r * (0.98 - 0.3 * bk), aa + ah * lerpf(f0, f1, float(hz / 200 % 100) / 100.0)))
				var bc: Color = [pal[2], pal[3], pal[3], pal[4]][hz / 20000 % 4]
				w.tb_quad(c, c + Vector2(s1 + PX, 0), c + Vector2(s1 + PX, s1), c + Vector2(0, s1), Color(bc, al))
			for z in n * 2:   # 浪头上溅起的土尖
				var hz: int = h2(h + int(now * 30.0), z)
				if not boomy and hz % 5 >= 2:
					continue
				var c: Vector2 = gp(qp, r, aa + ah * lerpf(f0, f1, (float(z) + 0.5) / float(n * 2)))
				var o: Vector2 = (c - qp).normalized()
				if not boomy:
					var s2: float = PX * float(1 + hz / 5 % 2)
					var c2: Vector2 = snap(c + o * (4.0 + float(hz / 10 % 24)) * al + Vector2(0, -float(hz / 240 % 10)))
					w.tb_quad(c2, c2 + Vector2(s2, 0), c2 + Vector2(s2, s2), c2 + Vector2(0, s2), Color(hi, al))
					continue
				var wd: Vector2 = o.orthogonal() * (4.0 + float(hz % 4))
				w.tb_quad(c + wd, c + o * (8.0 + float(hz % 18)) * al, c - wd, c - o * 4.0, Color(hi, al))
			rag(w, arc, 0.0, 1.0, 12.0 * (0.5 + 0.5 * al), h, [[1.0, Color(pal[4], 0.9 * al)], [0.6, Color(hi, al)]])

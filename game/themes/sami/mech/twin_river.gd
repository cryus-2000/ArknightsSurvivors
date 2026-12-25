extends RefCounted
## 流沙河（twin.gd _sand_river）的画面，跟旋钮 boss/twin_canon 走；docs/448 §10.13。
## 河会推人、会掉血，得看得出边在哪、往哪边流。原来是沙团叠出来的一片褐斑，加几根往下漂的细线，读不出是河。
## 预警那一秒照窄道那套，从路加那头长到哈兰那头；起来以后沙从路加那头灌过去，灌到哪儿，哪儿的描边换成翻起来的沙沿；停了以后从上游流干。
## 沙流是 wash.png 里两行首尾相接的贴图：河底一层、上头的亮沙一层，快慢不一样。铺成一条带子，每帧只挪贴图坐标；形状一条河只算一次。
## 判定、时长不动，不抽随机数。canon = twin_canon、fx = mech_fx，每次当参数传进来，不存（同 twin_ride.gd）。

const TriBatch = preload("res://scripts/render/tri_batch.gd")

const Warn = preload("res://themes/sami/mech/twin_warn.gd")

const HW := 50.0                # 判定半宽（twin.gd _tick_river），两头是圆的
const GROW := 0.4               # 预警多久从路加长到哈兰
const POUR := 0.2               # 沙多久灌到头
const DRY := 0.6                # 停了以后多久流干
const THIN := 130.0             # 流干的时候，上游那头多长一段是渐渐稀下去的
const FLOW := [356, 54, 336]    # wash.png 里那两行：第几行起、多宽、多长一循环（纹素；右边多出来 16 格接着开头再来一段，一段路不能比它长）
const SPEED := [95.0, 150.0]    # 河底、亮沙每秒流多远。推人是 40：照着画看不出在流
const TINT := [Color(0.88, 0.67, 0.38, 0.95), Color(1.0, 0.92, 0.7, 0.85)]
const BANK := [Color(0.34, 0.25, 0.16, 0.5), Color(0.95, 0.87, 0.68, 0.85)]   # 沙沿：背光的、翻出来受光的
const CAP := [1.5708, 1.15, 0.73, 0.35]   # 两头那半个圆分几步

var g
var cur := {}     # 这一条河：t0 哪一次，见 _build


func _init(game) -> void:
	g = game


## 往一侧能铺多宽：拐弯太急的地方，内侧两段岸在弯心那条线上碰头，再宽就叠到自己身上了。dx = 离弯心多远（带正负），yd = 那一点的坡度
static func _room(dx: float, yd: float, k: float, r0: float) -> float:
	var m: float = r0 if absf(yd) < 0.02 else dx * k / yd
	return HW if m <= 0.0 else minf(HW, m)


func _build(canon, rv: Dictionary) -> Dictionary:
	var p0: Vector2 = rv.pts[0]
	var ax: Vector2 = (rv.pts[-1] as Vector2) - p0
	var L0: float = maxf(ax.length(), 1.0)
	var amp: float = rv.amp
	var ux: Vector2 = ax / L0
	var uy: Vector2 = ux.orthogonal()
	var N: int = clampi(int(L0 / 10.0), 14, 56)
	var r0: float = L0 * L0 / (TAU * TAU * maxf(amp, 1.0))
	var b := {"t0": float(rv.t0), "mid": PackedVector2Array(), "nr": PackedVector2Array(), "wa": PackedFloat32Array(), "wb": PackedFloat32Array(), "s": PackedFloat32Array()}
	var last := p0
	var L := 0.0
	var nc: int = CAP.size()
	for i in range(-nc, N + nc + 1):
		var u: float = clampf(float(i) / float(N), 0.0, 1.0)
		var z: float = 0.0
		if i < 0:
			z = CAP[i + nc]
		elif i > N:
			z = CAP[N + nc - i]
		var yd: float = cos(u * TAU) * TAU * amp / L0
		var k: float = sqrt(1.0 + yd * yd)
		var c: Vector2 = p0 + ax * u + uy * (sin(u * TAU) * amp)   # 同 twin.gd _sand_river 的弯法
		L += c.distance_to(last)
		last = c
		var out: float = HW * sin(z) * (-1.0 if i < 0 else 1.0)
		b.mid.append(c + (ux + uy * yd) / k * out)
		b.nr.append((uy - ux * yd) / k)
		b.s.append(L + out)
		b.wa.append(minf(HW * cos(z), _room((u - 0.75) * L0, yd, k, r0)))
		b.wb.append(minf(HW * cos(z), _room((0.25 - u) * L0, yd, k, r0)))
	var n: int = b.mid.size() - 1
	for i in n + 1:   # 从头量起，0 … 全长
		b.s[i] += HW
	b["L"] = L + HW * 2.0
	# 铺沙的带子：一段四个点，段和段不共用（贴图绕回开头的地方才不会拉花）
	b["p"] = PackedVector2Array()
	b["i"] = PackedInt32Array()
	b["lu"] = PackedVector2Array()   # 预警的底：窄道那张图
	b["col"] = PackedColorArray()    # 两头淡进地里
	for i in n:
		b.i.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4 + 1, i * 4 + 2, i * 4 + 3])
		for j in [i, i + 1]:
			b.p.append(b.mid[j] + b.nr[j] * b.wa[j])
			b.p.append(b.mid[j] - b.nr[j] * b.wb[j])
			var x: float = (2.0 + fmod(pingpong(float(b.s[j]) * 0.5, Warn.LANE_SIZE.x - 4.0), Warn.LANE_SIZE.x)) / Warn.LANE_SIZE.x
			b.lu.append(Vector2(x, 0.5 + float(b.wa[j]) * 0.48 / Warn.LANE_SIZE.y))
			b.lu.append(Vector2(x, 0.5 - float(b.wb[j]) * 0.48 / Warn.LANE_SIZE.y))
			var e: float = clampf(minf(float(b.s[j]), float(b.L) - float(b.s[j])) / 70.0, 0.0, 1.0)
			b.col.append(Color(1, 1, 1, e))
			b.col.append(Color(1, 1, 1, e))
	b["n"] = n
	var sd: int = absi(hash(Vector2i(p0))) % 997
	b["side"] = [_edge(canon, b, b.wa, 1.0, sd), _edge(canon, b, b.wb, -1.0, sd + 40)]
	return b


## 一边的岸：预警的两道描边、起来以后的沙沿，都照离头多远排好
func _edge(canon, b: Dictionary, w: PackedFloat32Array, sg: float, sd: int) -> Dictionary:
	var p := PackedVector2Array()
	var at := PackedFloat32Array()
	var n: int = w.size()
	var nc: int = CAP.size()
	var tip = null       # 两段岸碰头的地方
	var far := 0.0
	for i in n:
		var cap: bool = i < nc or i >= n - nc
		if not cap and w[i] < HW - 0.5:
			if w[i] > far:
				far = w[i]
				tip = b.mid[i] + b.nr[i] * sg * w[i]
			continue
		var q: Vector2 = b.mid[i] + b.nr[i] * sg * (w[i] + (0.0 if cap else 0.7 * Warn._j(sd, i)))
		if tip != null and not p.is_empty():   # 抹圆一点，不留一个尖角
			var a: Vector2 = p[-1]
			var s0: float = at[-1]
			for f in [0.3, 0.5, 0.7]:
				p.append(a.lerp(tip, f).lerp((tip as Vector2).lerp(q, f), f))
				at.append(lerpf(s0, b.s[i], f))
			tip = null
			far = 0.0
		p.append(q)
		at.append(b.s[i])
	var o := {"at": at, "dark": TriBatch.strip_tris(p, Warn.RIM), "core": TriBatch.strip_tris(p, Warn.CORE), "bank": []}
	for z in 2:   # 沙沿：一段厚一段薄，两头收没
		var hw := PackedFloat32Array()
		var st := PackedInt32Array()
		for i in p.size():
			var v: float = canon.land._soft(Vector2(at[i], 0.0), 56.0, sd + z)
			hw.append((9.0 if z == 0 else 6.0) * (0.45 + 0.55 * v) * clampf(minf(at[i], float(b.L) - at[i]) / 60.0, 0.05, 1.0))
			if i > 0:
				st.append(clampi(int((1.0 - v) * 3.6), 0, 3))
		canon.brush(canon.brush_of(p, hw, sd + z * 7), st, canon.SCAR[z], BANK[z], 1.0, Vector2(0, 4) if z == 0 else Vector2.ZERO)
		o.bank.append(canon.ink_take())
	return o


func draw(canon, fx, w, cv, rv: Dictionary, now: float) -> void:
	var t: float = now - float(rv.t0)          # −1 … 0 预警，之后是河
	var end: float = now - float(rv.until)     # 0 … DRY 流干
	if t < -1.0 or end > DRY:
		return
	if cur.get("t0", -1.0) != float(rv.t0):
		cur = _build(canon, rv)
	var b := cur
	var L: float = b.L
	var had: float = float(rv.until) - float(rv.t0)
	if had <= 0.0:   # 还在预警就断了（一位倒下）：长到哪儿停在哪儿，0.25 秒淡掉，不灌沙
		if end < 0.25:
			_warn(fx, w, cv, b, 0.0, L * Warn._ease(clampf((had + 1.0) / GROW, 0.0, 1.0)), clampf(had + 1.0, 0.0, 1.0), false, 1.0 - end / 0.25)
		return
	var front: float = L * clampf(t / POUR, 0.0, 1.0)                                  # 沙灌到哪儿
	var seen: float = L * Warn._ease(clampf((t + 1.0) / GROW, 0.0, 1.0))               # 预警长到哪儿
	var dry: float = lerpf(-THIN, L, clampf(end / DRY, 0.0, 1.0))                       # 流干到哪儿
	var al: float = 1.0 - 0.6 * clampf(end / DRY, 0.0, 1.0)
	if t < POUR:
		_warn(fx, w, cv, b, front if t > 0.0 else 0.0, seen, clampf(t + 1.0, 0.0, 1.0), t > -0.15 and t < 0.0 and int(g.t * 20.0) % 2 == 0)
	if t > 0.0:
		_sand(canon, cv, b, dry, front, al, t)


static func _upto(at: PackedFloat32Array, s: float) -> int:   # 前几段在 s 以内
	return maxi(0, at.bsearch(s, false) - 1)


static func _left(at: PackedFloat32Array, q: int, s0: float) -> float:   # 流干到 s0 的时候，第 q 个顶点（一段四个）还剩几成沙
	return clampf((at[(q >> 2) + ((q >> 1) & 1)] - s0) / THIN, 0.0, 1.0)


func _warn(fx, w, cv, b: Dictionary, s0: float, s1: float, k: float, fl: bool, al := 1.0) -> void:
	var c: Array = Warn._cols(fx, 10, k, fl)
	if al < 1.0:
		for j in c.size():
			c[j] = Color(c[j], (c[j] as Color).a * al)
	var i0: int = _upto(b.s, s0)
	var i1: int = mini(_upto(b.s, s1) + 1, b.n)
	if i1 <= i0:
		return
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), (b.i as PackedInt32Array).slice(i0 * 6, i1 * 6), b.p, PackedColorArray([Color(fx.WPAL[10][0], (0.45 + 0.35 * k) * al)]), b.lu, PackedInt32Array(), PackedFloat32Array(), fx.twarn._lane().get_rid())
	var tb = w._tbb
	for z in 2:
		for e in b.side:
			var j0: int = _upto(e.at, s0)
			var j1: int = _upto(e.at, s1) + 1
			Warn._put(tb, e.dark if z == 0 else e.core, 6, j0, j1, Transform2D.IDENTITY, c[z])
			if z == 1 and s1 < float(b.L):
				Warn._put(tb, e.core, 6, j1 - Warn.HOT, j1, Transform2D.IDENTITY, c[4])
	w.tb_flush()
	var off: float = HW * (1.0 - 0.85 * k)
	var nc: int = CAP.size()
	for sg in [1.0, -1.0]:   # 往河心收的两道
		var p := PackedVector2Array()
		var wd: PackedFloat32Array = b.wa if sg > 0.0 else b.wb
		for i in range(maxi(i0, nc), mini(i1, int(b.n) - nc) + 1):
			p.append(b.mid[i] + b.nr[i] * sg * minf(off, wd[i]))
		if p.size() > 1:
			cv.draw_polyline(p, c[3], Warn.CORE)


func _sand(canon, cv, b: Dictionary, s0: float, s1: float, al: float, t: float) -> void:
	var i0: int = _upto(b.s, s0)
	var i1: int = mini(_upto(b.s, s1) + 1, b.n)
	if i1 <= i0:
		return
	var ci: RID = cv.get_canvas_item()
	var tx: RID = canon.wash().get_rid()
	var idx: PackedInt32Array = b.i if i0 == 0 and i1 == int(b.n) else (b.i as PackedInt32Array).slice(i0 * 6, i1 * 6)
	var size: Vector2 = canon.WASH_SIZE
	var s: PackedFloat32Array = b.s
	var wa: PackedFloat32Array = b.wa
	var wb: PackedFloat32Array = b.wb
	for z in 2:
		var U := PackedVector2Array()
		U.resize(int(b.n) * 4)
		var y: float = float(FLOW[0]) + float(FLOW[1]) * (float(z) + 0.5)
		var go: float = float(SPEED[z]) * t * 0.5
		for i in range(i0, i1):
			var x: float = fposmod(s[i] * 0.5 - go, float(FLOW[2]))
			var x2: float = (x + (s[i + 1] - s[i]) * 0.5) / size.x
			x /= size.x
			U[i * 4] = Vector2(x, (y + wa[i] * 0.5) / size.y)
			U[i * 4 + 1] = Vector2(x, (y - wb[i] * 0.5) / size.y)
			U[i * 4 + 2] = Vector2(x2, (y + wa[i + 1] * 0.5) / size.y)
			U[i * 4 + 3] = Vector2(x2, (y - wb[i + 1] * 0.5) / size.y)
		RenderingServer.canvas_item_add_triangle_array(ci, idx, b.p, _tint(b, z, s0, s1, al), U, PackedInt32Array(), PackedFloat32Array(), tx)
	for z in 2:
		for e in b.side:
			var a: Array = e.bank[z]
			var j0: int = _upto(e.at, s0)
			var j1: int = _upto(e.at, s1) + 1
			var ix: PackedInt32Array = a[3] if j0 == 0 and j1 * 6 >= a[3].size() else (a[3] as PackedInt32Array).slice(j0 * 6, j1 * 6)
			if ix.is_empty():
				continue
			var c := Color(BANK[z], BANK[z].a * al)
			var cs := PackedColorArray([c])
			if s0 > -THIN:
				cs.clear()
				for q in a[0].size():
					cs.append(Color(c, c.a * _left(e.at, q, s0)))
			RenderingServer.canvas_item_add_triangle_array(ci, ix, a[0], cs, a[1], PackedInt32Array(), PackedFloat32Array(), tx)
	if s1 < float(b.L):   # 灌过去的那股沙头
		var d: Vector2 = (b.mid[i1] - b.mid[i1 - 1]).normalized()
		for j in 3:
			canon.wisp(b.mid[i1] + b.nr[i1] * (float(j) - 1.0) * 26.0 + d * (16.0 if j == 1 else 0.0), d, 120.0, 20.0, true, 1024 * j + 7, Color(1.0, 0.9, 0.66, 0.95))
		canon.ink_flush(cv)


## 整条都在、不淡的时候颜色不变，存着用
func _tint(b: Dictionary, z: int, s0: float, s1: float, al: float) -> PackedColorArray:
	var key := "c%d" % z
	var still: bool = al >= 1.0 and s1 >= float(b.L) and s0 <= -THIN
	if still and b.has(key):
		return b[key]
	var c: Color = TINT[z]
	var o := PackedColorArray()
	for q in b.col.size():
		o.append(Color(c, c.a * al * (b.col[q] as Color).a * (1.0 if s0 <= -THIN else _left(b.s, q, s0))))
	if still:
		b[key] = o
	return o

extends RefCounted
## 双王的预警（docs/448 §10.10，跟旋钮 boss/twin_canon 走，缺省 0 = 现状）：没有哪一笔是一帧亮起来、一帧没掉的（用户 12-25「不要突然出现这种」）。
## 进场：从出手那头长出来，前沿一截烧亮的边领着走，实底跟着铺；圈是从出手的那位那一侧往两边扫，合拢。
## 落下：往里收到底的那道边从那头冲出去，冲过的地方连底带边扫掉；大圈的边震碎往外飞，收进来的烟沙吹开。
## 里头三样照统一预警那套（mech_fx._area_warn）：实底、往里收的亮边、最后 0.15 秒闪。判定边在这里自己画：连着不断，垫在单位脚下；
## 不再套公共的敌方描边（world._mark_rim：压在人身上，斜着断成一粒粒，整条一帧亮）。
## 形状按「原点、朝右」各算一次存着，之后整块转过去、挪过去用；长到哪、扫到哪都是截一段，不逐点算。判定、时长不动，不抽 g.rng。
## mech_fx 每次当参数传进来，不存（两边互相存着会成环，退出时漏资源）。

const Fill = preload("res://themes/sami/mech/warn_fill.gd")

const TriBatch = preload("res://scripts/render/tri_batch.gd")

const LANE := "res://themes/sami/fx/twin/lane.png"   # 窄道的实底：顺着道走的长绺，白的只有透明度，画的时候染色（tools/sami_twin_land_gen.py）
const LANE_SIZE := Vector2(704, 96)                  # 1 纹素 = 2 世界像素
const IN_T := 0.22      # 多久长出来；短的预警最多占三成
const OUT_T := 0.2      # 落下以后多久扫完
const OUT := {"可汗冲阵": 0.34, "天途": 0.26, "瞬身": 0.13, "鞭梢": 0.15, "鞭扫": 0.15, "战意鞭笞": 0.15, "对决": 0.17, "两军": 0.3}   # 跟着人、骑兵、鞭子走的几招：冲阵扫在马后面，瞬身和人一起到头
const HOT := 3          # 前沿烧亮几段
const VARS := 4         # 同一个形状备几种花样：冲阵四条并排，各不一样
const LATE := [0.05, 0.0, 0.03, 0.08]   # 冲阵、天途那几条道各晚几秒长出来：前后错开着蹿出去，不是一排一起盖上去
const RIM := 7.0        # 判定边、往里收的那道边的深色衬底多宽：比 CORE 宽 4，两侧各露一格；宽 2 的话半格半格时有时无，看着是虚线
const CORE := 3.0       # 判定边中间那道亮的多宽：再细，两头对不上格子会断
const BITS := 5         # 圈边震碎分几格
const REEL_U := [0.075, 0.925]     # 鞭梢回抽的带子从哪到哪（0 梢、1 手）：八个落点在 1/9 … 8/9 处，两头各多出一个半径
const REEL_IN := 0.36   # 从梢长到手多久：第 k 个落点晚 0.05 × k 秒亮（twin.gd _tip_lash），带子长到它那儿正好是那一刻；0.6 秒后照样一路结算
const LEAD_T := 0.075   # 光柱落下前多久先有一线光牵下来：先细后炸开
const FLOOR := Vector2(352, 256)       # wash.png 里实底那块，纹素
const WASH_SIZE := Vector2(352, 560)   # 整张图，同 twin_canon.gd
const KNOWN := [["line", 1280.0, 26.0], ["line", 640.0, 20.0], ["line", 520.0, 30.0], ["line", 480.0, 24.0], ["line", 450.0, 30.0], ["line", 420.0, 26.0], ["line", 470.0, 40.0], ["line", 460.0, 34.0],
	["cone", 260.0, PI / 3.0], ["cone", 220.0, 0.43633], ["cone", 200.0, PI / 4.0], ["cone", 660.0, TAU / 24.0], ["ring", 240.0, 0.0], ["ring", 440.0, 0.0], ["ring", 380.0, 0.0], ["reel", 640.0, 22.0], ["tri", 460.0, 230.0]]   # 开打那一阵先烘好（prep），第一次出招不卡；没列的用到时再烘

var g
var shapes := {}          # 烘好的形状：键 → 见 _mk_line / _mk_cone / _mk_ring
var lane: Texture2D       # 窄道实底的贴图
var shown := {}           # 正在画的：编号 → {q 见 _begin, t 预警 / hg 沙漏}。预警和沙漏里只存编号：它们会被没结算完的招式拿着，存了形状退出时放不掉
var gone: Array = []      # 正在扫掉的 {同 _begin 记的那份, t0 几时落下, hit 真打出来了没有, n 翻了几团沙}
var reels: Array = []     # 鞭梢回抽的那几道带子（twin.gd _tip_lash 给八个落点共用的那份 {p 手, a 朝向, L 多长}），见 _reel
var last := 0.0
var turn := 0
var todo := KNOWN.size() * VARS


func _init(game) -> void:
	g = game


## ---- 形状
static func _j(v: int, i: int) -> float:   # 边上的毛糙：上下一个美术像素
	return float(absi(hash(Vector2i(v, i))) % 5) - 2.0


## 几条段数一样的折线搓成一条：第 i 段挨着放，截前几段就是几条一起长
static func _weave(l: Array, wd: float) -> PackedVector2Array:
	var s: Array = l.map(func(p): return TriBatch.strip_tris(p, wd))
	var o := PackedVector2Array()
	for i in range(0, s[0].size(), 6):
		for q in s:
			o.append_array(q.slice(i, i + 6))
	return o


func _shape(kind: String, a: float, b: float, v: int) -> Dictionary:
	var key := "%s %.2f %.4f %d" % [kind, a, b, v]
	if not shapes.has(key):
		match kind:
			"line":
				shapes[key] = _mk_line(a, b, v)
			"cone":
				shapes[key] = _mk_cone(a, b, v)
			"tri":
				shapes[key] = _mk_tri(a, b, v)
			"reel":
				shapes[key] = _mk_reel(a, b, v)
			_:
				shapes[key] = _mk_ring(a, v)
	return shapes[key]


## 长条：两条长边（两头收尖）、往中线收的边（只有中间那段，两头让给收尖的地方）
func _mk_line(L: float, hw: float, v: int) -> Dictionary:
	var n: int = clampi(int(L / 22.0), 4, 60)
	var tl: float = maxf(1.0, minf(L * 0.3, hw * 1.4))
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var m := PackedVector2Array()
	var m0 := -1
	for i in n + 1:
		var x: float = L * float(i) / float(n)
		var e: float = clampf(minf(x, L - x) / tl, 0.15, 1.0)
		var y: float = hw * e
		var o: float = (2.4 * sin(x / (47.0 + 9.0 * float(v)) + 2.1 * float(v)) + 1.4 * sin(x / (19.0 + 4.0 * float(v)) + 4.7 * float(v))) * e   # 整条缓缓地弯一点（上下不到 4 像素）：只有一格格的毛糙，几条并排看着是同一条描了几遍
		a.append(Vector2(x, y + o + _j(v, i)))
		b.append(Vector2(x, -y + o + _j(v + 40, i)))
		if x >= tl and x <= L - tl:
			m.append(Vector2(x, o + _j(v + 80, i)))
			if m0 < 0:
				m0 = i
	var s := PackedFloat32Array()
	for q in a:
		s.append(q.x)
	var f = _ribbon(a, b, s, v)
	return {"L": L, "hw": hw, "n": n, "m0": maxi(m0, 0), "fill": f, "dark": _weave([a, b], RIM), "core": _weave([a, b], CORE), "ind": TriBatch.strip_tris(m, RIM), "inc": TriBatch.strip_tris(m, CORE)}


## 窄道的实底：一整条贴图顺着道铺，正好填到两条判定边。原来撒墨团，一团就占满整条宽，一团挨一团，缩小看是一格格拼起来的。
## a、b = 两条长边，s = 各点离起头多远（像素）；v 决定取图上哪一段、翻不翻，从哪儿起按长短错开
static func _ribbon(a: PackedVector2Array, b: PackedVector2Array, s: PackedFloat32Array, v: int):
	var f = Fill.new()
	var n: int = a.size() - 1
	var x0: float = 1.0 + float((v * 37 + int(s[n])) % 61) / 60.0 * maxf(0.0, LANE_SIZE.x - s[n] * 0.5 - 2.0)
	var y0: float = LANE_SIZE.y * 0.25 * float(v % 3 + 1)
	for i in n + 1:
		var u: float = (x0 + s[i] * 0.5) / LANE_SIZE.x
		var hv: float = a[i].distance_to(b[i]) * 0.25 / LANE_SIZE.y
		if v % 2 == 1:
			u = 1.0 - u
			hv = -hv
		f.pts.append_array([a[i], b[i]])
		f.uv.append_array([Vector2(u, y0 / LANE_SIZE.y + hv), Vector2(u, y0 / LANE_SIZE.y - hv)])
		if i < n:
			f.idx.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 2, i * 2 + 3])
			f.keys.append(s[i] / s[n])
	return f


## 扇形、圈、沙漏的实底：一整张贴图铺过去，正好填到判定边。原来也撒墨团，26 像素一格，缩小看是一格格的豹纹斑，叠了好几层又太实。
## at(i, j) = 从里往外 i 成、从一侧往另一侧 j 成的那一点；v 定取图上哪一块、翻不翻；sy = 贴在地上还要压扁几成（贴图不跟着压）。
## 序号从里往外排；ways = 2 再给一份从一侧往另一侧排的（鞭子扫过去用）
static func _floor_mesh(at: Callable, rows: int, cols: int, v: int, sy := 1.0, ways := 1) -> Array:
	var p := PackedVector2Array()
	var box := Rect2()   # 原点都在里头
	for i in rows + 1:
		for j in cols + 1:
			p.append(at.call(float(i) / float(rows), float(j) / float(cols)))
			box = box.expand(p[-1])
	var most: Vector2 = FLOOR - Vector2(4, 4)
	var k: Vector2 = Vector2(0.5, 0.5 * sy).min(most / box.size)   # 1 纹素 = 2 世界像素；比图还大就拉开一点，别采到底下那几行烟绺
	var o: Vector2 = Vector2(2, 2) + (most - box.size * k) * [Vector2(0.0, 0.5), Vector2(1.0, 0.0), Vector2(0.5, 1.0)][v % 3]
	var uv := PackedVector2Array()
	for q in p:
		var t: Vector2 = o + (q - box.position) * k
		uv.append(Vector2(FLOOR.x - t.x if v == 1 else t.x, FLOOR.y - t.y if v == 2 else t.y) / WASH_SIZE)
	var out: Array = []
	for z in ways:
		var f = Fill.new()
		f.pts = p
		f.uv = uv
		var n: int = rows if z == 0 else cols
		for i in n:
			for j in (cols if z == 0 else rows):
				var b: int = i * (cols + 1) + j if z == 0 else j * (cols + 1) + i
				f.idx.append_array([b, b + 1, b + cols + 1, b + 1, b + cols + 1, b + cols + 2])
				f.keys.append(float(i + 1) / float(n))
		out.append(f)
	return out


## 往外铺着的底：前沿分三档淡下去，不是一刀切齐的一道
static func _pour(cv, f, tx: Texture2D, upto: float, al: float, c: Color) -> void:
	if upto >= 1.0:
		f.put(cv, tx, 1.0, al, 0.0, c)
		return
	var a := 0.0
	for z in 3:
		var b: float = upto * 1.22 - 0.11 * float(2 - z)
		f.put(cv, tx, minf(b, 1.0), al * (1.0 - float(z) / 3.0), a, c)
		a = b


## 鞭梢回抽的那一道：顺着鞭子落在地上的 S 形，从梢到手，半宽 = 落点的半径，两头收尖
func _mk_reel(L: float, hw: float, v: int) -> Dictionary:
	var n := 48
	var p := PackedVector2Array()
	var nr := PackedVector2Array()
	var s := PackedFloat32Array([0.0])
	for i in n + 1:
		p.append(g.mech("fx").canon.land.s_at(lerpf(REEL_U[0], REEL_U[1], float(i) / float(n)), L))
		if i > 0:
			s.append(s[-1] + p[i - 1].distance_to(p[i]))
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in n + 1:
		nr.append((p[mini(i + 1, n)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * clampf(minf(s[i], s[n] - s[i]) / (hw * 1.4), 0.15, 1.0))
		a.append(p[i] + nr[i] * (hw + _j(v, i)))
		b.append(p[i] - nr[i] * (hw + _j(v + 40, i)))
	var f = _ribbon(a, b, s, v)
	for i in n + 1:
		s[i] /= s[n] if i < n else 1.0
	s[n] = 1.0
	return {"n": n, "hw": hw, "mid": p, "nr": nr, "arc": s, "fill": f, "dark": _weave([a, b], RIM), "core": _weave([a, b], CORE)}


## 扇形：两条直边（从尖往外）、外弧（从 −半角 到 +半角）、实底两份——离尖多远排的一份，从一侧往另一侧排的一份（鞭子扫过去用）
func _mk_cone(r: float, hf: float, v: int) -> Dictionary:
	var n: int = clampi(int(r / 22.0), 4, 40)
	var na: int = clampi(int(hf * 2.0 * r / 18.0), 6, 40)
	var side: Array = []
	for s in [-1.0, 1.0]:
		var d := Vector2.from_angle(hf * s)
		var p := PackedVector2Array()
		for i in n + 1:
			p.append(d * r * float(i) / float(n) + d.orthogonal() * _j(v + int(s) * 9, i) * minf(1.0, float(i) / 3.0))
		side.append(p)
	var arc := PackedVector2Array()
	var h2: float = hf + CORE / r   # 两头各探出去一点，和直边搭严
	for i in na + 1:
		arc.append(Vector2.from_angle(lerpf(-h2, h2, float(i) / float(na))) * (r + _j(v + 60, i)))
	var fl: Array = _floor_mesh(func(i, j): return Vector2.from_angle(lerpf(-hf, hf, j)) * r * i, maxi(4, int(r / 18.0)), na, v, 1.0, 2)
	return {"r": r, "hf": hf, "n": n, "na": na, "fill": fl[0], "swept": fl[1], "arc": arc, "sd": [TriBatch.strip_tris(side[0], RIM), TriBatch.strip_tris(side[1], RIM)], "sc": [TriBatch.strip_tris(side[0], CORE), TriBatch.strip_tris(side[1], CORE)],
		"ad": TriBatch.strip_tris(arc, RIM), "ac": TriBatch.strip_tris(arc, CORE)}


## 沙漏的半个三角：尖 = 腰口，底边离尖 L、半宽 hw。当成外弧是直线的扇形画
func _mk_tri(L: float, hw: float, v: int) -> Dictionary:
	var n: int = clampi(int(Vector2(L, hw).length() / 22.0), 4, 40)
	var na: int = clampi(int(hw * 2.0 / 18.0), 6, 40)
	var side: Array = []
	for s in [-1.0, 1.0]:
		var d := Vector2(L, hw * s)
		var p := PackedVector2Array()
		for i in n + 1:
			p.append(d * float(i) / float(n) + d.orthogonal().normalized() * _j(v + int(s) * 9, i) * minf(1.0, float(i) / 3.0))
		side.append(p)
	var arc := PackedVector2Array()
	for i in na + 1:
		arc.append(Vector2(L + _j(v + 60, i), lerpf(-hw - CORE, hw + CORE, float(i) / float(na))))
	var fl: Array = _floor_mesh(func(i, j): return Vector2(L, lerpf(-hw, hw, j)) * i, maxi(4, int(L / 18.0)), na, v)
	return {"r": L, "hf": atan2(hw, L), "n": n, "na": na, "fill": fl[0], "arc": arc, "sd": [TriBatch.strip_tris(side[0], RIM), TriBatch.strip_tris(side[1], RIM)], "sc": [TriBatch.strip_tris(side[0], CORE), TriBatch.strip_tris(side[1], CORE)],
		"ad": TriBatch.strip_tris(arc, RIM), "ac": TriBatch.strip_tris(arc, CORE)}


## 圈（地面透视压扁）：从正右起顺时针一段段排；带子是一整条连着的，贴图来回折着铺，接得上（原来每 30 像素重贴一次同一小块，读成一圈链条）
func _mk_ring(r: float, v: int) -> Dictionary:
	var gy: float = g.combat.GROUND_Y
	var n: int = clampi(int(TAU * r / 160.0) * 8, 16, 136)
	var p := PackedVector2Array()
	for i in n + 1:
		var a: float = TAU * float(i % n) / float(n)
		p.append(Vector2(cos(a), sin(a) * gy) * (r + 0.5 * _j(v + 20, i % n) * minf(1.0, r / 60.0)))   # 抖一半：再多，大圈看得出一节节的折角
	var f = null
	var fog := PackedVector2Array()
	if r < 250.0:   # 再大的不铺实底（docs/spec/bullets.md §3），只压暗一点点
		f = _floor_mesh(func(i, j): return Vector2.from_angle(TAU * j) * r * i, maxi(3, int(r / 18.0)), clampi(int(TAU * r / 26.0), 12, 56), v, gy)[0]
	else:
		for i in range(0, n, 2):
			fog.append(p[i])
	var bp := PackedVector2Array()
	var bu := PackedVector2Array()
	var bi := PackedInt32Array()
	var laps: float = float(maxi(2, roundi(TAU * r * 0.86 / 512.0) * 2))   # 贴图 128 格 = 256 像素，偶数趟首尾才接得上
	var nb: int = int(laps) * 8
	for i in nb + 1:
		var a: float = TAU * float(i % nb) / float(nb)
		var u: float = pingpong(laps * float(i) / float(nb), 1.0)
		for z in [[r + 9.0, 0.0], [r - 21.0, 1.0]]:
			bp.append(Vector2(cos(a), sin(a) * gy) * maxf(2.0, z[0]))
			bu.append(Vector2(u, z[1]))
		if i < nb:
			bi.append_array(PackedInt32Array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 2, i * 2 + 3]))
	var bits: Array = []
	bits.resize(BITS)
	return {"r": r, "n": n, "pts": p, "fill": f, "fog": fog, "dark": TriBatch.strip_tris(p, RIM), "core": TriBatch.strip_tris(p, CORE), "nb": nb, "bp": bp, "bu": bu, "bi": bi, "bits": bits}


## 圈边震碎的第 k 格：断成长短不一的几截（一到四段连着），各飞各的，越飞越短，有的先没。原来一段一截、一样长，是一圈虚线
func _crumble(s: Dictionary, k: int) -> Array:
	if s.bits[k] != null:
		return s.bits[k]
	var o := [PackedVector2Array(), PackedVector2Array()]
	var u: float = float(k + 1) / float(BITS)
	var far: float = clampf(float(s.r) / 200.0, 0.3, 1.0)
	var i := 0
	while i < int(s.n):
		var h: int = absi(hash(Vector2i(i, 77)))
		var m: int = mini([1, 3, 2, 4, 1, 2, 4, 3][(h >> 14) % 8], int(s.n) - i)
		var i0: int = i
		i += m
		if h % 4 < k - 1:
			continue
		var c: Vector2 = (s.pts[i0] + s.pts[i]) * 0.5
		var go: Vector2 = c.normalized() * (4.0 + 34.0 * float((h >> 4) % 17) / 16.0) * far * (1.0 - (1.0 - u) * (1.0 - u))
		var xf := Transform2D((float((h >> 9) % 9) - 4.0) * 0.16 * u / float(m), c + go) * Transform2D(0.0, Vector2.ONE * (1.0 - 0.75 * u), 0.0, Vector2.ZERO)
		for j in m:
			var a: Vector2 = xf * (s.pts[i0 + j] - c)
			var b: Vector2 = xf * (s.pts[i0 + j + 1] - c)
			for z in 2:
				var e: Vector2 = (b - a).orthogonal().normalized() * (RIM if z == 0 else CORE) * 0.5
				o[z].append_array([a - e, b - e, b + e, a - e, b + e, a + e])
	s.bits[k] = o
	return o


## 开打那一阵一帧烘一份（twin_canon.ground 每帧叫）
func prep(fx) -> void:
	todo -= 1
	var q: Array = KNOWN[todo % KNOWN.size()]
	_shape(q[0], q[1], q[2], todo / KNOWN.size())
	_lane()
	fx.canon.wash()


func _lane() -> Texture2D:
	if lane == null:
		lane = load(LANE)
	return lane


## ---- 截一段画
## 第 i0 到 i1 段（per = 一段几个顶点）
static func _put(tb, q: PackedVector2Array, per: int, i0: int, i1: int, xf: Transform2D, c: Color) -> void:
	i0 = maxi(i0, 0)
	i1 = mini(i1, q.size() / per)
	if i1 <= i0 or c.a <= 0.0:
		return
	tb.pts.append_array(xf * (q if (i1 - i0) * per == q.size() else q.slice(i0 * per, i1 * per)))
	var cs := PackedColorArray()
	cs.resize((i1 - i0) * per)
	cs.fill(c)
	tb.cols.append_array(cs)


## 圈上看得见哪几截：[从第几段起, 几段]。arcs = [从哪个角往两边扫, 最多扫多远]
static func _spans(n: int, arcs: Array, u: float) -> Array:
	var o: Array = []
	for a in arcs:
		var h: float = float(a[1]) * u
		var m: int = mini(roundi(h / PI * float(n)), n)
		if m > 0:
			o.append([posmod(roundi((float(a[0]) - h) / TAU * float(n)), n), m])
	return o


static func _put_ring(tb, q: PackedVector2Array, n: int, sp: Array, xf: Transform2D, c: Color) -> void:
	for a in sp:
		_put(tb, q, 6, a[0], mini(a[0] + a[1], n), xf, c)
		_put(tb, q, 6, 0, a[0] + a[1] - n, xf, c)


## 往里收 / 往外冲的那道圈：放大缩小的是点，线宽不变
static func _hoop(cv, s: Dictionary, sp: Array, p: Vector2, f: float, wd: float, c: Color) -> void:
	var xf := Transform2D(Vector2(f, 0.0), Vector2(0.0, f), p)
	var n: int = s.n
	for a in sp:
		for z in [[a[0], mini(a[0] + a[1], n)], [0, a[0] + a[1] - n]]:
			if z[1] > z[0]:
				cv.draw_polyline(xf * (s.pts as PackedVector2Array).slice(z[0], z[1] + 1), c, wd)


## [判定边衬底, 判定边, 收缩边衬线, 收缩边, 前沿烧亮的]
static func _cols(fx, pal: int, k: float, fl: bool) -> Array:
	var p: Array = fx.WPAL[pal]
	var e: Color = p[3] if fl else (p[1] as Color).lerp(p[2], clampf(k * 1.2, 0.0, 1.0))
	return [Color(p[4], 0.62 + 0.3 * k), Color(e if fl else e.lerp(p[3], 0.25), 0.8 + 0.2 * k), p[5], Color(e, 0.75 + 0.25 * k), Color(p[3], 0.95)]


static func _ease(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)


## ---- 预警亮着的时候
func _begin(t: Dictionary, ot: String) -> Dictionary:
	turn += 1
	var v: int = turn % VARS
	var mv: String = str(t.get("mv", ""))
	var q := {"kind": str(t.shape), "pal": 10 if ot == "lion" else 7, "gold": ot == "lion", "harm": float(t.get("dmg", 0.0)) > 0.0, "sd": absi(hash(Vector2i(t.pos))) % 9973, "in": minf(IN_T, float(t.dur) * 0.3),
		"out": float(OUT.get(mv if mv != "" else str(t.get("name", "")), OUT_T)), "sw": 0.0, "n": 0}
	match q.kind:
		"line":
			q["s"] = _shape("line", float(t.len), float(t.wid), v)
			if mv == "可汗冲阵" or mv == "天途":
				q["late"] = LATE[v]
		"cone":
			q["s"] = _shape("cone", float(t.r), float(t.half), v)
			if t.has("whip"):   # 鞭子从哪一侧扫起：落下跟着梢一起扫掉
				q.sw = -1.0 if float(t.get("whip_s", 1.0)) < 0.0 else 1.0
				q["burn"] = str(t.whip) != "shade"
		_:
			q["s"] = _shape("ring", float(t.r), 0.0, v)
			var gy: float = g.combat.GROUND_Y
			if t.has("gaps"):   # 对决：从两位那两头往两边漫，缺口空着
				var a: Vector2 = Vector2.from_angle(float(t.gaps[0]) - PI * 0.5)
				var a2: float = atan2(a.y / gy, a.x)
				var h: float = PI * 0.5 - float(t.get("gap_half", 0.3)) * 1.2
				q["arcs"] = [[a2, h], [a2 + PI, h]]
			else:
				var e: Dictionary = t.owner
				var o: Vector2 = (e.pos as Vector2) + Vector2(0.0, 0.8 * float(e.r)) - (t.pos as Vector2)
				if o.length() < 40.0:
					o = Vector2(float(e.get("fx", 1.0)), 0.0)
				q["arcs"] = [[atan2(o.y / gy, o.x), PI]]
	return q


## mech_fx._warn_final 调：画一条，画了返回 true
func warn(fx, w, cv, t: Dictionary, k: float, ot: String) -> bool:
	if not str(t.shape) in ["line", "cone", "circle"]:
		return false
	if t.has("reel"):
		t["mark_rim"] = false
		_reel(fx, w, cv, t.reel, float(t.dur))
		return true
	if not shown.has(t.get("tw", -1)):
		var nq: Dictionary = _begin(t, ot)
		shown[turn] = {"t": t, "q": nq}
		t["tw"] = turn
		t["mark_rim"] = false
		if nq.kind == "cone" and nq.gold and nq.harm:
			fx.canon.land.soon("cone", t.pos, float(t.ang), float(t.r), float(t.half))   # 落下来那片沙先排好
	var q: Dictionary = shown[t.tw].q
	q["at"] = g.t
	q["p"] = t.pos
	q["a"] = float(t.get("ang", 0.0))
	var u: float = _ease(clampf((float(t.t) - float(q.get("late", 0.0))) / float(q["in"]), 0.0, 1.0))
	var fl: bool = float(t.dur) - float(t.t) < 0.15 and int(g.t * 20.0) % 2 == 0
	if u <= 0.0:
		return true
	match q.kind:
		"line":
			_line(fx, w, cv, q, k, fl, u)
		"cone":
			_cone(fx, w, cv, q, k, fl, u)
		_:
			_ring(fx, w, cv, q, k, fl, u)
			if q.gold and q.harm and float(t.r) > 200.0 and float(t.dur) - float(t.t) < LEAD_T:
				fx.canon.leads.append(t.pos)
	return true


## 鞭梢往回抽的八个落点（r22，隔 71–95）画成一条连着的带子：顺着鞭子躺的 S 形从梢往手里长出来，之后鞭梢从那头一路收回来，收到哪儿哪儿结算、哪儿扫掉。
## 八个一样大的圈等距串在鞭子上，读成一串珠子（docs/448 §10.11）。圈和圈之间的空当扣掉队长的身位只剩几个像素，本来就站不进去；判定、先后不动。r = 八个落点共用的那份
func _reel(fx, w, cv, r: Dictionary, dur: float) -> void:
	if not r.has("t0"):
		turn += 1
		r["t0"] = g.t
		r["s"] = _shape("reel", float(r.L), 22.0, turn % VARS)
		reels.append(r)
	var fr: int = Engine.get_process_frames()   # 不按 g.t 认：顿帧、暂停、选卡时 g.t 不走，世界照样重画，整条就不见了
	if int(r.get("fr", -1)) == fr:   # 八个落点一帧各叫一次，只画一遍
		return
	r["fr"] = fr
	r["at"] = g.t
	var e: float = g.t - float(r.t0)
	r["f1"] = clampf(e / REEL_IN, 0.0, 1.0)
	r["f0"] = clampf((e - dur) / REEL_IN, 0.0, 1.0)
	_reel_put(fx, w, cv, r, e, dur)


func _reel_put(fx, w, cv, r: Dictionary, e: float, dur: float) -> void:
	var s: Dictionary = r.s
	var n: int = s.n
	var i0: int = int(float(r.f0) * float(n))
	var i1: int = ceili(float(r.f1) * float(n))
	if i1 - i0 < 1:
		return
	var c: Array = _cols(fx, 7, 0.55, false)
	cv.draw_set_transform(r.p, r.a, Vector2.ONE)
	s.fill.put(cv, _lane(), s.arc[i1], 0.66, s.arc[i0], fx.WPAL[7][0])
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var xf := Transform2D(r.a, r.p)
	var tb = w._tbb
	_put(tb, s.dark, 12, i0, i1, xf, c[0])
	_put(tb, s.core, 12, i0, i1, xf, c[1])
	if i1 < n:
		_put(tb, s.core, 12, i1 - HOT, i1, xf, c[4])
	if i0 > 0:
		_put(tb, s.core, 12, i0, i0 + HOT, xf, c[4])
	w.tb_flush()
	# 往中线收的两道：先亮的先收拢，梢那头窄、手那头宽，看得出从哪头来
	for z in [1.0, -1.0]:
		var p := PackedVector2Array()
		for i in range(i0, i1 + 1):
			p.append(s.mid[i] + s.nr[i] * z * float(s.hw) * (1.0 - 0.85 * clampf((e - REEL_IN * float(i) / float(n)) / dur, 0.0, 1.0)))
		cv.draw_polyline(xf * p, c[3], CORE)


func _line(fx, w, cv, q: Dictionary, k: float, fl: bool, u: float) -> void:
	var s: Dictionary = q.s
	var c: Array = _cols(fx, q.pal, k, fl)
	var xf := Transform2D(q.a, q.p)
	var n: int = ceili(u * float(s.n))
	cv.draw_set_transform(q.p, q.a, Vector2.ONE)
	s.fill.put(cv, _lane(), u, 0.45 + 0.35 * k, 0.0, fx.WPAL[q.pal][0])
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tb = w._tbb
	_put(tb, s.dark, 12, 0, n, xf, c[0])
	_put(tb, s.core, 12, 0, n, xf, c[1])
	_squeeze(tb, s, q, 1.0 - 0.85 * k, 0, n, c)
	if u < 1.0:
		_put(tb, s.core, 12, n - HOT, n, xf, c[4])


## 长条里往中线收的两道。窄的不带黑衬底：一条道四道粗线挤在一起像栅栏，几条并排更密；判定边带黑边、收的这两道不带，主次也分得开
func _squeeze(tb, s: Dictionary, q: Dictionary, f: float, i0: int, i1: int, c: Array) -> void:
	var off: Vector2 = Vector2.from_angle(float(q.a)).orthogonal() * float(s.hw) * f
	for d in [off, -off]:
		var xf := Transform2D(q.a, q.p + d)
		if float(s.hw) >= 38.0:
			_put(tb, s.ind, 6, i0 - int(s.m0), i1 - int(s.m0), xf, c[2])
		_put(tb, s.inc, 6, i0 - int(s.m0), i1 - int(s.m0), xf, c[3])


func _cone(fx, w, cv, q: Dictionary, k: float, fl: bool, u: float) -> void:
	var s: Dictionary = q.s
	var c: Array = _cols(fx, q.pal, k, fl)
	var flip := Vector2(1.0, -1.0 if float(q.sw) < 0.0 else 1.0)
	var xf := Transform2D(q.a, flip, 0.0, q.p)
	if not q.get("wait", false):
		cv.draw_set_transform(q.p, q.a, flip)
		if q.kind == "cone":
			s.fill.put(cv, fx.canon.wash(), u, 0.45 + 0.35 * k, 0.0, fx.WPAL[q.pal][0])
		else:
			_pour(cv, s.fill, fx.canon.wash(), minf(u, k * 4.0), 0.45 + 0.35 * k, fx.WPAL[q.pal][0])
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tb = w._tbb
	var n: int = ceili(u * float(s.n))
	for z in 2:
		_put(tb, s.sd[z], 6, 0, n, xf, c[0])
	if u >= 1.0:
		_put(tb, s.ad, 6, 0, s.na, xf, c[0])
	for z in 2:
		_put(tb, s.sc[z], 6, 0, n, xf, c[1])
	if u >= 1.0:
		_put(tb, s.ac, 6, 0, s.na, xf, c[1])
	if not q.get("wait", false):
		_bow(cv, s, xf, minf(u, 1.0 - 0.85 * k), RIM, c[2])
		_bow(cv, s, xf, minf(u, 1.0 - 0.85 * k), CORE, c[3])
	if u < 1.0:   # 前沿：一道弧往外推
		_bow(cv, s, xf, u, RIM, c[0])
		_bow(cv, s, xf, u, CORE + 1.0, c[4])


## 扇形里的一道弧，离尖 f 成
static func _bow(cv, s: Dictionary, xf: Transform2D, f: float, wd: float, c: Color) -> void:
	if f * float(s.r) > 6.0 and c.a > 0.0:
		cv.draw_polyline(xf * (Transform2D(Vector2(f, 0.0), Vector2(0.0, f), Vector2.ZERO) * (s.arc as PackedVector2Array)), c, wd)


## 沙漏的一半（twin_canon.glass 调）：边从腰口往两头长出去，收的那道是往腰口退的底边。wait = 沙还没漏到这一半，边先淡着、不收
func glass(fx, w, cv, hg: Dictionary, i: int, tri: PackedVector2Array, k: float, wait: bool, rem: float) -> void:
	var key := "tw%d" % i
	if not hg.has(key):
		turn += 1
		hg[key] = turn
		var ax: Vector2 = (tri[1] + tri[2]) * 0.5 - tri[0]
		fx.canon.land.soon("tri", tri[0], ax.angle(), ax.length(), (tri[1] - tri[2]).length() * 0.5)
		shown[turn] = {"hg": hg, "q": {"kind": "tri", "pal": 10, "gold": true, "harm": true, "sd": 31 + i * 57, "in": IN_T, "out": OUT_T, "sw": 0.0, "n": 0, "p": tri[0], "a": ax.angle(), "t0": g.t, "s": _shape("tri", roundf(ax.length()), roundf((tri[1] - tri[2]).length() * 0.5), i)}}
	if not shown.has(hg[key]):
		return
	var q: Dictionary = shown[hg[key]].q
	q["at"] = g.t
	q["wait"] = wait
	_cone(fx, w, cv, q, k, rem < 0.15 and int(g.t * 20.0) % 2 == 0, _ease(clampf((g.t - float(q.t0)) / IN_T, 0.0, 1.0)))


## 沙落下来那一刻（这一帧的 leave 已经走过，先画一步）
func glass_down(fx, w, cv, hg: Dictionary, i: int) -> void:
	var id: int = int(hg.get("tw%d" % i, -1))
	if not shown.has(id):
		return
	var q: Dictionary = shown[id].q
	shown.erase(id)
	q["t0"] = g.t
	q["hit"] = true
	gone.append(q)
	_cone_out(fx, w, cv, q, 0.0)


func _ring(fx, w, cv, q: Dictionary, k: float, fl: bool, u: float) -> void:
	var s: Dictionary = q.s
	var r: float = s.r
	var gy: float = g.combat.GROUND_Y
	var c: Array = _cols(fx, q.pal, k, fl)
	var f: float = 1.0 - 0.85 * k
	var sp: Array = _spans(s.n, q.arcs, u)
	if q.harm:
		_floor(fx, cv, q, clampf(k * 4.0, 0.0, 1.0), 0.0, 0.45 + 0.35 * k)
	if r >= 40.0:
		_gusts(fx, cv, q, r * f, k, u, 0.5 + 0.35 * k)
		if fx.rng.randf() < 0.8 * u:   # 圈边的火星 / 沙粒被吸进去
			var i: int = fx.rng.randi() % q.arcs.size()
			var a: float = float(q.arcs[i][0]) + fx.rng.randf_range(-1.0, 1.0) * float(q.arcs[0][1])
			var p: Vector2 = fx._gpoly_ring(q.p, r, gy, a)
			fx._add(p, (q.p - p) * 1.2, 0.6, [fx.LUKA, fx.LUKA_O, fx.SANDC[2]][fx.rng.randi() % 3] if q.gold or i > 0 else [Color(1, 0.95, 0.9), Color(0.1, 0.06, 0.08), fx.KHAN[3]][fx.rng.randi() % 3], 4.0, 0)
	if not q.harm:
		return
	var xf := Transform2D(0.0, q.p)
	if r < 250.0:
		_hoop(cv, s, sp, q.p, f, RIM if r >= 40.0 else 5.0, c[2])   # 鞭梢那几个小圈里头挤，衬底收着点
		_hoop(cv, s, sp, q.p, f, CORE, c[3])
	_put_ring(w._tbb, s.dark, s.n, sp, xf, c[0])
	_put_ring(w._tbb, s.core, s.n, sp, xf, c[1])
	if u < 1.0:   # 两头往中间合拢的那两截
		for a in sp:
			_put_ring(w._tbb, s.core, s.n, [[a[0], mini(HOT, a[1])], [posmod(a[0] + a[1] - HOT, s.n), mini(HOT, a[1])]], xf, c[4])


## 圈边的带子和往里收的烟沙，al = 带子多浓。对决那圈分两半（arcs：先哈兰那边、后路加那边）：一边滚黑烟，一边滚沙。
## 它自己不伤人，只告诉人沙浪往哪边去，所以不描边，两侧的缺口（队长躲的地方）空着
func _gusts(fx, cv, q: Dictionary, rw: float, k: float, u: float, al: float, fade := 1.0, back := 0.0) -> void:
	if q.arcs.size() < 2:
		_band(fx, cv, q, u, al)
	for i in q.arcs.size():
		fx.canon.gust_ring(fx, cv, q.p, float(q.s.r), rw, k, q.sd + i, q.gold or i > 0, [q.arcs[i]], u, fade, back)


## 圈里的底：小圈铺实底，大圈压暗一点点。从 from 铺到 upto（离圆心几成）
func _floor(fx, cv, q: Dictionary, upto: float, from: float, al: float, tint := Color.WHITE) -> void:
	var s: Dictionary = q.s
	if s.fill != null:
		cv.draw_set_transform(q.p, 0.0, Vector2(1.0, g.combat.GROUND_Y))
		if from > 0.0:
			s.fill.put(cv, fx.canon.wash(), 1.0, al, from, (fx.WPAL[q.pal][0] as Color) * tint)
		else:
			_pour(cv, s.fill, fx.canon.wash(), upto, al, fx.WPAL[q.pal][0])
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif al > 0.0:
		cv.draw_colored_polygon(Transform2D(0.0, q.p) * (s.fog as PackedVector2Array), Color(0.03, 0.02, 0.05, 0.19 * al * upto))


## 圈边那条烟 / 沙带
func _band(fx, cv, q: Dictionary, u: float, al: float) -> void:
	var s: Dictionary = q.s
	fx._fin_tex()
	var tx: Texture2D = fx.gold_band if q.gold else fx.canon.band(fx)
	var nb: int = s.nb
	var idx := PackedInt32Array()
	for a in _spans(nb, q.arcs, u):
		idx.append_array((s.bi as PackedInt32Array).slice(a[0] * 6, mini(a[0] + a[1], nb) * 6))
		if a[0] + a[1] > nb:
			idx.append_array((s.bi as PackedInt32Array).slice(0, (a[0] + a[1] - nb) * 6))
	if idx.is_empty() or al <= 0.0:
		return
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), idx, Transform2D(0.0, q.p) * (s.bp as PackedVector2Array), PackedColorArray([Color(1, 1, 1, al)]), s.bu, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## ---- 落下以后
## 每帧画完预警叫一次（mech_fx.draw_ground）：这一帧没再画的就是落下了，或者被撤掉了，从这一刻起扫
func leave(fx, w, cv, now: float) -> void:
	if now < last - 1.0:   # 重开一局，上一局留下的
		shown.clear()
		gone.clear()
		reels.clear()
	last = now
	if not reels.is_empty():
		var rk: Array = []
		for r in reels:
			if float(r.at) < now:   # 没人再叫：抽完了，或者人倒了、预警被撤掉——剩下那截从梢那头扫掉
				if float(r.f0) >= 1.0 or now - float(r.at) > 0.12:
					continue
				var u: float = (now - float(r.at)) / 0.12
				_reel_put(fx, w, cv, r.merged({"f0": lerpf(float(r.f0), float(r.f1), u)}, true), float(r.at) - float(r.t0), 0.6)
			rk.append(r)
		reels = rk
	for id in shown.keys():
		var it: Dictionary = shown[id]
		var q: Dictionary = it.q
		if float(q.at) == now or (it.has("hg") and g.bosses.any(func(b): return is_same(b.get("hourglass"), it.hg))):   # 沙漏排在这一步后面画，看它还在不在
			continue
		shown.erase(id)
		if now - float(q.at) < 0.25:
			q["t0"] = now
			q["hit"] = q.harm and it.has("t") and it.t.done and not it.t.owner.dead
			gone.append(q)
			if q.hit and q.get("burn", false):   # 鞭梢划出来的焦痕：从起头那边长出来，追着鞭子
				fx.canon.scorch(q.p, float(q.s.r) - 6.0, float(q.a) - float(q.s.hf) * float(q.sw), float(q.a) + float(q.s.hf) * float(q.sw))
	if gone.is_empty():
		w.tb_flush()
		return
	var keep: Array = []
	for q in gone:
		var e: float = (now - float(q.t0)) / float(q.out)
		if e >= 1.0:
			continue
		keep.append(q)
		match q.kind:
			"line":
				_line_out(fx, w, cv, q, e)
			"cone", "tri":
				if float(q.sw) != 0.0:
					_whip_out(fx, w, cv, q, e)
				else:
					_cone_out(fx, w, cv, q, e)
			_:
				_ring_out(fx, w, cv, q, e)
	gone = keep
	w.tb_flush()


func _line_out(fx, w, cv, q: Dictionary, e: float) -> void:
	var s: Dictionary = q.s
	var c: Array = _cols(fx, q.pal, 1.0, false)
	var xf := Transform2D(q.a, q.p)
	var n0: int = int(e * float(s.n))
	cv.draw_set_transform(q.p, q.a, Vector2.ONE)
	s.fill.put(cv, _lane(), 1.0, 0.8, e, fx.WPAL[q.pal][0])
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tb = w._tbb
	_put(tb, s.dark, 12, n0, s.n, xf, c[0])
	_put(tb, s.core, 12, n0, s.n, xf, c[4] if q.hit and e * float(q.out) < 0.04 else c[1])
	_squeeze(tb, s, q, 0.15, n0, s.n, c)
	if q.hit:
		_put(tb, s.core, 12, n0, n0 + HOT, xf, c[4])
		_spray(fx, q, xf * Vector2(float(s.L) * e, float(s.hw) * fx.rng.randf_range(-1.0, 1.0)), Vector2.from_angle(q.a))


## 前沿带起来的：哈兰是火星和黑渣，路加是沙
static func _spray(fx, q: Dictionary, p: Vector2, d: Vector2) -> void:
	for i in 2:
		fx._add(p, d.rotated(fx.rng.randf_range(-0.9, 0.9)) * fx.rng.randf_range(60.0, 170.0) + Vector2(0, -fx.rng.randf_range(20.0, 90.0)), fx.rng.randf_range(0.25, 0.4),
			fx.SANDC[fx.rng.randi_range(1, 3)] if q.gold else [fx.KHAN[3], fx.KHAN[2], Color(0.1, 0.06, 0.08)][fx.rng.randi() % 3], 4.0, 3, 420.0)


## 扇形（过去与未来）：收到尖上的那道弧变成沙浪冲出去
func _cone_out(fx, w, cv, q: Dictionary, e: float) -> void:
	var s: Dictionary = q.s
	var c: Array = _cols(fx, q.pal, 1.0, false)
	var xf := Transform2D(q.a, q.p)
	var f: float = lerpf(0.15, 1.0, _ease(e))
	var fade: float = 1.0 - e * e
	cv.draw_set_transform(q.p, q.a, Vector2.ONE)
	s.fill.put(cv, fx.canon.wash(), 1.0, 0.8, f, fx.WPAL[q.pal][0])
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tb = w._tbb
	var n0: int = int(f * float(s.n))
	for z in 2:
		_put(tb, s.sd[z], 6, n0, s.n, xf, c[0])
	_put(tb, s.ad, 6, 0, s.na, xf, Color(c[0], c[0].a * fade))
	for z in 2:
		_put(tb, s.sc[z], 6, n0, s.n, xf, c[1])
	_put(tb, s.ac, 6, 0, s.na, xf, Color(c[1], c[1].a * fade))
	if not q.hit:
		return
	for z in [[0.0, RIM + 4.0, c[2], 1.0], [0.0, RIM, c[3], 1.0], [0.0, CORE, c[4], 1.0], [0.07, CORE + 1.0, c[3], 0.6], [0.13, CORE, c[3], 0.3]]:   # 浪头，后面拖两道浅的
		_bow(cv, s, xf, f - z[0], z[1], Color(z[2], (z[2] as Color).a * z[3] * fade))
	if q.kind == "cone":
		w.tb_flush()
		fx.canon.gust_ring(fx, cv, q.p, s.r, float(s.r) * f, e, q.sd, q.gold, [[q.a, s.hf]], 1.0, 1.0 - e * e * e, float(s.r) * f * 0.6, 1.0)   # 骑在浪头上的沙
	var d := Vector2.from_angle(q.a)
	_spray(fx, q, q.p + d.rotated(fx.rng.randf_range(-1.0, 1.0) * float(s.hf)) * float(s.r) * f, d)


## 鞭子扫的扇形：像折扇合起来——起头那条边追着鞭子转过去，扫过的底和外弧跟着没，并到到头那条边上，最后两条从尖往外收掉
func _whip_out(fx, w, cv, q: Dictionary, e: float) -> void:
	var s: Dictionary = q.s
	var c: Array = _cols(fx, q.pal, 1.0, false)
	var f: float = 1.0 - pow(1.0 - e, 1.6)
	var flip := Vector2(1.0, q.sw)
	var xf := Transform2D(q.a, flip, 0.0, q.p)
	cv.draw_set_transform(q.p, q.a, flip)
	s.swept.put(cv, fx.canon.wash(), 1.0, 0.8, f, fx.WPAL[q.pal][0])
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tb = w._tbb
	var n0: int = int(f * float(s.na))
	var cut: int = int(clampf((e - 0.8) / 0.2, 0.0, 1.0) * float(s.n))
	var on: Transform2D = xf * Transform2D(2.0 * float(s.hf) * f, Vector2.ZERO)
	_put(tb, s.sd[1], 6, cut, s.n, xf, c[0])
	_put(tb, s.sd[0], 6, cut, s.n, on, c[0])
	_put(tb, s.ad, 6, n0, s.na, xf, c[0])
	_put(tb, s.sc[1], 6, cut, s.n, xf, c[1])
	_put(tb, s.ac, 6, n0, s.na, xf, c[1])
	_put(tb, s.sc[0], 6, cut, s.n, on, c[4] if q.hit else c[1])
	if q.hit:
		_put(tb, s.ac, 6, n0, n0 + HOT, xf, c[4])


## 圈：收到圆心的那道边往外冲，底从圆心往外扫干净，圈边震碎，吸进来的烟沙吹开
func _ring_out(fx, w, cv, q: Dictionary, e: float) -> void:
	var s: Dictionary = q.s
	var r: float = s.r
	var c: Array = _cols(fx, q.pal, 1.0, false)
	var f: float = lerpf(0.15, 1.04, _ease(e))
	var fade: float = 1.0 - e * e
	if q.harm:
		_floor(fx, cv, q, 1.0, minf(f, 1.0), (0.8 if s.fill != null else 1.0 - e) * 1.0, Color(2.4, 1.7, 1.5) if q.hit and e < 0.2 else Color.WHITE)
	if r >= 40.0:
		_gusts(fx, cv, q, r * f, 1.0, 1.0, 0.85 * (1.0 - e), fade, r * f * 0.5)
	if not q.harm:
		return
	if q.hit:
		for z in [[RIM + 2.0, c[2]], [RIM - 2.0, c[3]], [CORE, c[4]]]:
			_hoop(cv, s, [[0, s.n]], q.p, minf(f, 1.0), z[0], Color(z[1], (z[1] as Color).a * fade))
	var xf := Transform2D(0.0, q.p)
	var b: Array = _crumble(s, mini(int(e * float(BITS)), BITS - 1))
	_put(w._tbb, b[0], 6, 0, s.n, xf, Color(c[0], c[0].a * (1.0 - 0.6 * e)))
	_put(w._tbb, b[1], 6, 0, s.n, xf, c[4] if q.hit and e < 0.3 else c[1])

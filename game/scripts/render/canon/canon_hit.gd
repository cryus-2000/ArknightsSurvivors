extends RefCounted
## 萨米 Boss 共用的「命中质感」（docs/453）：照地光、不规整的爆亮、会弹会滚的碎块、溅在地上的痕、慢慢冷掉的火星。
## 主形各招自己画；打中以后的光和料一律从这里出，几只 Boss 才是同一种手感。光、火星、碎冰走干员那套公共颗粒（render/fx_grains.gd），同一份光照预算。
## 只画：不碰判定，随机一律用 g.vrng（形状用自带的种子）。

const PX := 2.0
const GRAV := 1000.0
const CLOD_MAX := 170
const SIZES := [4.0, 4.0, 4.0, 4.0, 6.0, 6.0, 6.0, 8.0, 10.0, 14.0]   # 碎块大小：小的多、大的少，才像真崩出来的
const REB := 0.42     # 每弹一下剩几成劲
const SLOW := 0.5     # 每落一下地，横着的速度剩几成
## 碎块翻滚的四个样子（左上、右上、右下、左下，÷ 边长）
const TUMBLE := [
	[Vector2(0.1, -0.15), Vector2(1.05, 0.1), Vector2(0.95, 1.0), Vector2(-0.1, 0.9)],
	[Vector2(0.3, -0.2), Vector2(1.2, 0.35), Vector2(0.75, 1.0), Vector2(-0.15, 0.75)],
	[Vector2(-0.1, 0.15), Vector2(1.15, 0.0), Vector2(1.1, 0.85), Vector2(0.0, 1.0)],
	[Vector2(0.2, 0.0), Vector2(0.85, -0.2), Vector2(1.1, 0.95), Vector2(0.05, 1.0)],
]

var g
var clods: Array = []    # 崩起来的碎块 [地上的点, 横着的速度, 往上的速度, 几时, 几秒, 边长, 颜色, 种子]
var booms: Array = []    # 炸开的那一下 {p, t0, n, out: 一圈外形, tips: [[朝哪, 多长, 多宽]…], pal}
var splats: Array = []   # 溅在地上的痕 {p, t0, life, lay: [[三角形, 颜色]…]}
var _rng := RandomNumberGenerator.new()


func _init(game) -> void:
	g = game


func busy() -> bool:
	return not (clods.is_empty() and booms.is_empty() and splats.is_empty())


static func h2(a: int, b: int) -> int:
	return absi(hash(Vector2i(a, b)))


static func snap(p: Vector2) -> Vector2:
	return (p / PX).round() * PX


## 公共颗粒；低画质 / 测试里没有就是 null
func _grains():
	var o = g.get("optical")
	if o == null or o.grains == null or not o.grains.on():
		return null
	return o.grains


## ---- 光
## 贴地光的形状种子：只留照出来像一摊的，别的会伸出四五个角，圈一大就读成 X、十字
const GLOW := [1.9, 1.95, 2.0, 2.1, 6.0, 6.1]

## 打中的那一下照亮地面：颜色跟着招式走，几步硬边地暗下去
func light(p: Vector2, r: float, col: Color, life: float) -> void:
	var gr = _grains()
	if gr != null:
		gr.light(p, r, col, life, GLOW[h2(int(p.x), int(p.y)) % GLOW.size()])


## 火星：往上崩、落回地上、慢慢变暗。ry = 落点上下散多开
func sparks(p: Vector2, n: int, col: Color, ry: float) -> void:
	var gr = _grains()
	if gr == null:
		return
	for i in maxi(1, n / 4):
		gr.spark(p + Vector2(g.vrng.randf_range(-ry, ry) * 0.6, -6.0), p.y + g.vrng.randf_range(-ry, ry) * 0.6, col, 4)


## 碎冰粒：四面迸，落地弹一下，冷下去
func frost_bits(p: Vector2, n: int, ry: float) -> void:
	var gr = _grains()
	if gr == null:
		return
	for i in n:
		var a: float = g.vrng.randf() * TAU
		gr.push("ice", p + Vector2(cos(a), sin(a) * 0.6) * ry * 0.3 + Vector2(0, -10), Vector2(cos(a), sin(a) * 0.7 - 0.6).normalized(), Color.WHITE, 0.0, p.y + sin(a) * ry * 0.6 + g.vrng.randf_range(2.0, 14.0))


## ---- 炸开的那一下
## 一团长短不齐的尖：头一帧全亮，接着外圈先暗，再从里往外散成一片片碎的飞出去。pal = [最亮, 中间, 最深]
func boom(p: Vector2, r: float, now: float, sd: int, pal: Array) -> void:
	_rng.seed = sd * 7919 + 13
	var gy: float = g.combat.GROUND_Y
	var n: int = 14 + sd % 4
	var out := PackedVector2Array()
	var tips: Array = []
	for i in n:
		var f: float = (float(i) + _rng.randf_range(0.12, 0.88)) / float(n)
		var d := Vector2.from_angle(TAU * f)
		d.y *= gy
		var big: bool = _rng.randf() < 0.36
		var L: float = r * (_rng.randf_range(0.84, 1.0) if big else _rng.randf_range(0.42, 0.74))
		var wd: float = r * (_rng.randf_range(0.07, 0.12) if big else _rng.randf_range(0.04, 0.08))
		var o: Vector2 = d.orthogonal().normalized()
		out.append(d * r * _rng.randf_range(0.26, 0.4) - o * wd * 1.3)
		out.append(d * L * 0.72 - o * wd * 0.55)
		out.append(d * L)
		out.append(d * L * 0.6 + o * wd * 0.7)
		tips.append([d, L, wd])
	booms.append({"p": p, "t0": now, "out": out, "tips": tips, "pal": pal})
	if booms.size() > 14:
		booms.pop_front()


func _star(w, c: Vector2, out: PackedVector2Array, k: float, col: Color) -> void:
	var q := PackedVector2Array()
	q.resize(out.size())
	for i in out.size():
		q[i] = snap(c + out[i] * k)
	w.tb_star(c, q, col)


func booms_draw(w, now: float) -> void:
	booms = booms.filter(func(q): return now - float(q.t0) < 0.2)
	for q in booms:
		var u: float = now - float(q.t0)
		var pal: Array = q.pal
		if u < 0.034:
			_star(w, q.p, q.out, 0.94, pal[1])
			_star(w, q.p, q.out, 0.8, pal[0])
		elif u < 0.068:
			_star(w, q.p, q.out, 1.02, pal[2])
			_star(w, q.p, q.out, 0.86, pal[1])
			_star(w, q.p, q.out, 0.5, pal[0])
		else:   # 散了：每个尖自己飞出去一截，越来越短越细
			var k: float = (u - 0.068) / 0.132
			for t in q.tips:
				var d: Vector2 = t[0]
				var o: Vector2 = d.orthogonal().normalized() * float(t[2]) * (1.0 - 0.75 * k)
				var x0: float = float(t[1]) * lerpf(0.52, 1.0, k)
				var x1: float = float(t[1]) * lerpf(1.04, 1.14, k)
				var m: Vector2 = d * lerpf(x0, x1, 0.35)
				w.tb_quad(snap(q.p + d * x0), q.p + m + o, snap(q.p + d * x1), q.p + m - o, pal[1] if k < 0.34 else pal[2])
	w.tb_flush()


## ---- 溅在地上的痕
## 从 p 往外甩出去的几块：近处大、远处小，顺着几条方向一绺一绺的；到时候从外往里一颗颗没掉（不整片淡）。pal 由深到浅。
## 要少、要大、要快收：最小 4 px，1.5 秒以内（撒多了、留久了就是一地纸屑，规格卡「不碎不脏」）
func splat(p: Vector2, r: float, now: float, sd: int, pal: Array, life: float, n := 36, dir := Vector2.ZERO) -> void:
	_rng.seed = sd * 104729 + 7
	var gy: float = g.combat.GROUND_Y
	n = int(float(n) * Cfg.fx_density())
	var rays: Array = []
	for i in 7 + sd % 4:
		var a: float = _rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + _rng.randfn(0.0, 0.45)
		rays.append([Vector2(cos(a), sin(a) * gy), _rng.randf_range(0.62, 1.2)])
	var pts: Array = []
	for i in n:
		var ray: Array = rays[_rng.randi() % rays.size()]
		var t: float = pow(_rng.randf(), 0.75)
		var d: Vector2 = ray[0]
		var c: Vector2 = d * r * (0.16 + t * float(ray[1])) + d.orthogonal() * _rng.randfn(0.0, 0.05 + 0.05 * t) * r
		var s: float = PX * maxf(2.0, roundf(lerpf(5.0, 1.8, t) * _rng.randf_range(0.6, 1.2)))
		pts.append([t, snap(c), Vector2(s + (PX if absf(d.x) > 0.6 else 0.0), s - PX if s > 4.0 else s), _rng.randi() % pal.size()])
	pts.sort_custom(func(x, y): return x[0] < y[0])
	var lay: Array = []
	for z in pal.size():
		var tri := PackedVector2Array()
		for q in pts:
			if int(q[3]) == z:
				var a: Vector2 = q[1]
				var b: Vector2 = a + q[2]
				tri.append_array([a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)])
		lay.append([tri, pal[z]])
	splats.append({"p": snap(p), "t0": now, "life": life, "lay": lay})
	if splats.size() > 16:
		splats.pop_front()


func splats_draw(w, now: float) -> void:
	splats = splats.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in splats:
		var u: float = now - float(q.t0)
		var k: float = minf(minf(1.0, 0.45 + u / 0.09), (float(q.life) - u) / (0.45 * float(q.life)))
		for l in q.lay:
			var m: int = ceili(float((l[0] as PackedVector2Array).size() / 6) * k / 2.0) * 12   # 两颗两颗地减
			if m > 0:
				w.tb_solid((l[0] as PackedVector2Array).slice(0, m), q.p, l[1])
	w.tb_flush()


## ---- 碎块
## 落地弹两下再停：返回 (横着走了几秒的路, 离地多高, 落过几次地)
static func hop(up: float, u: float, grav := GRAV) -> Vector3:
	var x := 0.0
	var k := 1.0
	for i in 3:
		var t: float = 2.0 * up / grav
		if u < t:
			return Vector3(x + u * k, up * u - 0.5 * grav * u * u, float(i))
		u -= t
		x += t * k
		up *= REB
		k *= SLOW
	return Vector3(x, 0.0, 3.0)


## 弹完要几秒
static func hop_t(up: float, grav := GRAV) -> float:
	return 2.0 * up / grav * (1.0 + REB + REB * REB)


## 崩一把碎块：dir = 往哪边崩（ZERO = 四面），spd = 横着多快，up = 往上多快
func clod(p: Vector2, n: int, dir: Vector2, spd: float, up: float, pal: Array) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in maxi(1, roundi(float(n) * Cfg.fx_density())):
		if clods.size() >= CLOD_MAX:
			clods.pop_front()
		var a: float = rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randf_range(-0.7, 0.7)
		var s: float = SIZES[rng.randi() % SIZES.size()]
		var uz: float = up * rng.randf_range(0.45, 1.0) * (1.0 - 0.025 * s)   # 大块飞不高、飞不远
		clods.append([p + Vector2(rng.randf_range(-7, 7), rng.randf_range(-4, 4)), Vector2(cos(a), sin(a) * 0.7) * spd * rng.randf_range(0.3, 1.0) * (1.1 - 0.035 * s),
			uz, g.t, hop_t(uz) + rng.randf_range(0.25, 0.9), s, pal[rng.randi() % pal.size()], rng.randi() % 997])


const PIT := Color(0.05, 0.08, 0.16, 0.34)   # 飞着的影子、大块落地压出来的小坑
static var _ct := {}   # 碎块的三角形，按（大小, 哪个角朝上）：以左上角为原点；大的带背光的下半边
static var _cc := {}   # 对应的逐点颜色，按（颜色, 带不带暗边）
static var _cs := {}   # 影子 / 小坑的三角形，按（大小, 飞着没有）


static func _clod_tri(s: float, r: int) -> PackedVector2Array:
	var key := Vector2(s, r)
	var had = _ct.get(key)
	if had == null:
		var tm: Array = TUMBLE[r]
		var a: Vector2 = (tm[0] as Vector2) * s
		var b: Vector2 = (tm[1] as Vector2) * s
		var c: Vector2 = (tm[2] as Vector2) * s
		var d: Vector2 = (tm[3] as Vector2) * s
		had = PackedVector2Array([a, b, c, a, c, d])
		if s > 4.0:   # 背光的下半边
			var m: Vector2 = d.lerp(a, 0.42)
			had.append_array([m, c.lerp(b, 0.42), c, m, c, d])
		_ct[key] = had
	return had


static func _clod_col(col: Color, big: bool) -> PackedColorArray:
	var key: Array = [col, big]
	var had = _cc.get(key)
	if had == null:
		had = PackedColorArray()
		for i in 12 if big else 6:
			had.append(col if i < 6 else col.darkened(0.42))
		_cc[key] = had
	return had


static func _clod_pit(s: float, fly: bool) -> PackedVector2Array:
	var key := Vector2(s, 1.0 if fly else 0.0)
	var had = _cs.get(key)
	if had == null:
		var a := Vector2(0.0 if fly else -2.0, -2)
		had = PackedVector2Array([a, Vector2(s + 2.0, -2), Vector2(s + 2.0, 2), a, Vector2(s + 2.0, 2), Vector2(0, 2)])
		_cs[key] = had
	return had


var _ck: Array = [-1, 0, PackedVector2Array(), PackedColorArray()]   # 上一次算的 [第几拍, 几块, 点, 色]
static var _pit6 := PackedColorArray([PIT, PIT, PIT, PIT, PIT, PIT])


## 每秒重算 30 次，中间的帧把上一次的三角形原样再交一遍（块块本来就是一格一格跳的，看不出差别）
func clods_draw(w, now: float) -> void:
	var tk: int = int(now * 30.0)
	if _ck[0] == tk and _ck[1] == clods.size():
		w.tb_raw(_ck[2], _ck[3])
		w.tb_flush()
		return
	var mk: int = w.tb_mark()
	clods = clods.filter(func(q): return now - float(q[3]) < float(q[4]))
	for q in clods:
		var u: float = now - float(q[3])
		var left: float = float(q[4]) - u
		if q.size() > 8 and left >= 0.15:   # 落定了的：照着算好的画
			w.tb_raw(q[8][0], q[8][1])
			continue
		var h: Vector3 = hop(q[2], u)
		var s: float = q[5]
		var r: int = (int(q[7]) + (int(u * (18.0 - s)) if h.z < 3.0 else int(hop_t(q[2]) * (18.0 - s)))) % 4
		if left < 0.15:   # 最后一格一格地缩没
			s = maxf(2.0, s - 2.0 * ceilf((0.15 - left) / 0.05))
			r = (int(q[7]) + (int(u * (18.0 - s)) if h.z < 3.0 else int(hop_t(q[2]) * (18.0 - s)))) % 4
		var o: Vector2 = snap((q[0] as Vector2) + (q[1] as Vector2) * h.x)
		var pit: bool = h.y > 3.0 or s > 5.0
		if pit:
			w.tb_raw(_clod_pit(s, h.y > 3.0), _pit6, o)
		var top := Vector2(o.x, o.y - roundf(h.y / PX) * PX - s)
		var tri: PackedVector2Array = _clod_tri(s, r)
		var col: PackedColorArray = _clod_col(q[6], s > 4.0)
		w.tb_raw(tri, col, top)
		if h.z >= 3.0 and left >= 0.15 and q.size() < 9:
			var v := PackedVector2Array()
			var c := PackedColorArray()
			if pit:
				v.append_array(Transform2D(0.0, o) * _clod_pit(s, false))
				c.append_array(_pit6)
			v.append_array(Transform2D(0.0, top) * tri)
			c.append_array(col)
			q.append([v, c])
	_ck = [tk, clods.size(), w.tb_cut(mk), w.tb_cut_cols(mk)]
	w.tb_flush()

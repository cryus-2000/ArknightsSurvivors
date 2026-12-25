extends "res://scripts/render/canon/canon_moves.gd"
## 水月几只海里来的 Boss 共用的水：水面翻涌、炸起来的水花、往前推的浪头、冲锋前头劈开的水、预警里爬的水纹、往中间收的水。
## 从 knight_canon.gd 挪出来的（docs/448 §18）。子类给 cells（要有 crest / swell / spray，尺寸同骑士那套）和 sea（七档颜色，白沫 → 深水）。
## red = "_r" 时用鲜红那一套贴图（伊莎玛拉末段）

const HARM := Color8(158, 34, 38)         # 伤人的边：暗红起，越近越冷白（几只 Boss 同一套）
const COLD := Color8(232, 242, 250)
const GOLD := Color(1.5, 1.2, 0.45)       # 金 = 对玩家有利
var CREEP := Color(Color8(28, 70, 98), 0.75)   # 地上爬的水纹：最底下那层
const BACK := 14.0        # 浪头那格的中线离判定中线多远（世界像素，往后）
const WFOOT := {"swell": Vector2(30, 25), "spray": Vector2(29, 49)}

var sea: Array = [Color8(246, 253, 255), Color8(208, 234, 244), Color8(146, 198, 218), Color8(86, 152, 182), Color8(48, 104, 136), Color8(28, 70, 98), Color8(15, 42, 62)]
var red := ""
var sprays: Array = []     # 炸起来的水 [点, 几时, 翻不翻]
var swells: Array = []     # 水面翻涌 {p, t0, dur, f}
var foams: Array = []      # 水退下去留的沫 [点, 哪种, 几时, 几秒, 翻不翻, 哪套颜色]
var _sd := 0
var _pc := {}   # 预警编号 → [位置, 方向, 长, 那条线, 半宽, 三层左边, 三层右边]


func spray(p: Vector2, now: float) -> void:
	_sd += 1
	sprays.append([p, now, _sd % 2 == 0])


func _sprays(now: float) -> void:
	sprays = sprays.filter(func(q): return now - float(q[1]) < 0.3)
	for q in sprays:
		var u: float = now - float(q[1])
		if u >= 0.0:
			stand("spray" + red, mini(3, int(u / 0.07)), q[0], WFOOT.spray, lit(q[0]), q[2])


## 水面翻涌 dur 秒，越顶越高；之后的事（浪、人、碎石）自己接上
func swell(p: Vector2, now: float, dur: float) -> void:
	_sd += 1
	swells.append({"p": p, "t0": now, "dur": dur, "f": _sd % 2 == 0})


func _swells(now: float) -> void:
	swells = swells.filter(func(q): return now - float(q.t0) < float(q.dur))
	for q in swells:
		if now < float(q.t0):
			continue
		_churn(q.p, clampf((now - float(q.t0)) / float(q.dur), 0.0, 1.0), now, q.f)


func _churn(p: Vector2, k: float, now: float, fl: bool, bright := 1.0) -> void:
	if not seen(p, 80.0):
		return
	var i: int = clampi(int(k * 4.0), 0, 3)
	if i > 0 and int(now * 11.0) % 3 == 0:   # 一涌一涌地往上顶
		i -= 1
	stand("swell" + red, i, p, WFOOT.swell, Color(lit(p), bright), fl, roundf(12.0 * (1.0 - clampf(k * 6.0, 0.0, 1.0))))


## 一整道往前推的冻浪。pts 从左到右（面朝推的方向时，从右手到左手），fw = 每一点往哪边推；两头收细
func _front(pts: PackedVector2Array, f: int, hw := 32.0, ends := true) -> void:
	var L := 0.0
	for i in pts.size() - 1:
		L += pts[i].distance_to(pts[i + 1])
	if L < 24.0:
		return
	var n: int = maxi(2, roundi(L / 40.0))
	var o := PackedVector2Array()
	var at := 0
	var run := 0.0
	for i in n + 1:   # 等距取点：八段正好铺满一格贴图
		var want: float = L * float(i) / float(n)
		while at < pts.size() - 2 and run + pts[at].distance_to(pts[at + 1]) < want:
			run += pts[at].distance_to(pts[at + 1])
			at += 1
		var sg: float = maxf(0.001, pts[at].distance_to(pts[at + 1]))
		o.append(pts[at].lerp(pts[at + 1], clampf((want - run) / sg, 0.0, 1.0)))
	for s in range(0, n, 8):
		var q := PackedVector2Array()
		var us := PackedFloat32Array()
		var hs := PackedFloat32Array()
		var ex: int = mini(8, n - s)
		for z in ex + 1:
			var i: int = s + z
			var i0: int = maxi(0, i - 1)
			var i1: int = mini(n, i + 1)
			q.append(o[i] + (o[i1] - o[i0]).normalized().orthogonal() * BACK * hw / 32.0)
			us.append(float(z) / 8.0)
			hs.append(clampf(minf(float(i), float(n - i)) / 2.2 + 0.18, 0.0, 1.0) if ends else 1.0)
		var fr: int = (f + s / 8) % 4
		strip(q, us, "crest" + red, fr, hw, Color(0.0, 0.03, 0.06, 0.34), Vector2(0, 12), false, hs)
		strip(q, us, "crest" + red, fr, hw, Color.WHITE, Vector2.ZERO, true, hs)


## 枪尖前面劈开的水：两道冻浪从尖上往后撇开，就是冲锋前头那个三角
func _prow(w, tip: Vector2, a: float, s: float, now: float) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var fr: int = int(now * 14.0)
	for q in [1.0, -1.0]:
		var p := PackedVector2Array()
		var us := PackedFloat32Array()
		var hs := PackedFloat32Array()
		for z in 8:
			var f: float = float(z) / 7.0
			p.append(tip - d * (150.0 * s * f) + nv * q * 74.0 * s * pow(f, 0.72))
			us.append(0.1 + 0.5 * f * s)
			hs.append(clampf(0.2 + 1.7 * f, 0.0, 1.0) * clampf((1.0 - f) * 3.2 + 0.25, 0.0, 1.0))
		if q < 0.0:
			p.reverse()
			us.reverse()
			hs.reverse()
		strip(p, us, "crest" + red, fr % 4, 27.0 * s, Color(0.0, 0.03, 0.06, 0.32), Vector2(0, 12), false, hs)
		strip(p, us, "crest" + red, fr % 4, 27.0 * s, Color.WHITE, Vector2.ZERO, true, hs)
	w.tb_flush()


## 尖上那一道亮口子：压在最上面
func _tipglint(w, tip: Vector2, a: float, s: float, now: float) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var j: float = 1.0 + 0.16 * float(int(now * 30.0) % 2)
	for q in [1.0, -1.0]:
		var b: Vector2 = tip - d * 96.0 * s * j + nv * q * 50.0 * s
		w.tb_quad(tip + d * 10.0 * s, tip - d * 30.0 * s + nv * q * 23.0 * s, b, tip - d * 34.0 * s + nv * q * 15.0 * s, Color(0.55, 0.86, 1.0, 0.55))
		w.tb_quad(tip + d * 10.0 * s, tip - d * 24.0 * s + nv * q * 17.0 * s, tip.lerp(b, 0.72), tip - d * 26.0 * s + nv * q * 12.0 * s, Color(1.2, 1.25, 1.3))


## 后头拖的几道水光：长短、粗细都不一样
func _streaks(w, p: Vector2, a: float, L: float, wid: float, now: float, sd: int, n := 6) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	for i in n:
		var h: int = h2(sd + int(now * 16.0), i)
		var o: float = (float(i) + 0.5) / float(n) * 2.0 - 1.0
		var q0: Vector2 = p + nv * (o * wid + float(h % 9) - 4.0) - d * float(h / 9 % 30)
		var ln: float = L * (0.35 + float(h / 270 % 65) / 100.0)
		var t: float = 1.0 + float(h / 40 % 3)
		w.tb_quad(q0 + nv * t, q0 - nv * t, q0 - d * ln * 0.6 - nv * t * 0.7, q0 - d * ln * 0.6 + nv * t * 0.7, Color([sea[1], sea[2], sea[0]][h % 3], 0.75))
		w.tb_quad(q0 - d * ln * 0.6 + nv * t * 0.7, q0 - d * ln * 0.6 - nv * t * 0.7, q0 - d * ln, q0 - d * ln, Color([sea[1], sea[2], sea[0]][h % 3], 0.4))


## 往前赶的箭头：越近越快
func _arrows(w, p: Vector2, a: float, L: float, s: float, k: float) -> void:
	for i in 3:
		var f: float = fmod(k * k * 1.4 + k * 0.6 + float(i) / 3.0, 1.0)
		_chevron(w, p + Vector2.from_angle(a) * (L * (0.1 + 0.78 * f)), a, s * 0.8, Color(COLD, 0.6 * minf(1.0, minf(f, 1.0 - f) * 6.0)))


## 霜先沿着路爬过去：一道不直的白线，两边岔出短枝
func _creep(w, p: Vector2, a: float, L: float, k: float, sd: int, hw: float) -> void:
	var f: float = ease_out(k * 1.08)
	hw = roundf(hw)
	var had = _pc.get(sd)
	if had == null or had[0] != p or had[1] != a or had[2] != L:
		if _pc.size() > 40:
			_pc.clear()
		had = [p, a, L, _path(p, a, L, sd), -1.0, [], [], -1, PackedVector2Array(), PackedColorArray()]
		_pc[sd] = had
	var tk: int = int(g.t * 30.0)   # 每秒重算 30 次，中间的帧照上一次的再交一遍
	if had[7] == tk and had[4] == hw:
		w.tb_raw(had[8], had[9])
		return
	var mk: int = w.tb_mark()
	var q: PackedVector2Array = had[3]
	if had[4] != hw:   # 三层的两条边整条算好；每帧只截出爬到的那一段、把梢头收尖
		had[4] = hw
		had[5] = []
		had[6] = []
		for lay in [1.0, 0.62, 0.26]:
			var ea := PackedVector2Array()
			var eb := PackedVector2Array()
			for z in q.size():
				var ev: Vector2 = (q[mini(z + 1, q.size() - 1)] - q[maxi(z - 1, 0)]).normalized().orthogonal() * hw * minf(1.0, float(z) / 3.0 + 0.1) * lay
				ea.append(q[z] + ev * (0.62 + float(h2(sd, z) % 50) / 100.0))
				eb.append(q[z] - ev * (0.62 + float(h2(sd + 9, z) % 50) / 100.0))
			had[5].append(ea)
			had[6].append(eb)
	var m: float = f * float(q.size() - 1)
	var mi: int = int(m)
	if mi >= 1:
		var tip: Vector2 = q[mi].lerp(q[mini(mi + 1, q.size() - 1)], m - float(mi))
		for l in 3 if hw > 3.0 else [0, 2]:   # 细的岔枝少叠一层
			var ea: PackedVector2Array = (had[5][l] as PackedVector2Array).slice(0, mi + 1)
			var eb: PackedVector2Array = (had[6][l] as PackedVector2Array).slice(0, mi + 1)
			for z in range(maxi(1, mi - 1), mi + 1):
				var kk: float = minf(1.0, (m - float(z)) / 3.0 + 0.1)
				ea[z] = q[z].lerp(ea[z], kk)
				eb[z] = q[z].lerp(eb[z], kk)
			ea.append(tip)
			eb.append(tip)
			w.tb_band(ea, eb, [CREEP, sea[3], sea[0]][l])
	var nv := Vector2.from_angle(a).orthogonal()
	for i in int(L / 46.0):
		var h: int = h2(sd, i + 60)
		var x: float = (float(i) + 0.3 + float(h % 50) / 100.0) * 46.0
		var g1: float = clampf((f * L - x) / 60.0, 0.0, 1.0)
		if g1 <= 0.0:
			continue
		var c: Vector2 = q[mini(int(x / L * float(q.size() - 1)), q.size() - 1)]
		var dv: Vector2 = (nv * (1.0 if h % 2 else -1.0) + Vector2.from_angle(a) * 0.8).normalized() * (hw * 1.5 + float(h / 50 % 9)) * g1
		w.tb_quad(c - Vector2(0, 1), c + dv, c + dv * 0.9 + Vector2(0, 2), c + Vector2(0, 2), Color(sea[1], 0.9))
	had[7] = tk
	had[8] = w.tb_cut(mk)
	had[9] = w.tb_cut_cols(mk)


func _fill(k: float) -> Color:
	return Color(0.015, 0.05, 0.085, 0.2 + 0.24 * k)


func _ring_w(w, p: Vector2, r: float, k: float, sd: int) -> void:
	calm(w, sd, hash(Vector3(p.x, p.y, r)), g.t, func(w1, _now):
		var d: PackedVector2Array = disc(p, r, sd)
		fan_fill(w1, p, d, _fill(k))
		rim(w1, d, k, HARM, COLD))


## 水打着旋往中间收：每一缕长短、快慢、粗细都不同
func _draw_in(w, c: Vector2, r: float, k: float, sd: int, hi := Color.TRANSPARENT, lo := Color.TRANSPARENT, n := 9) -> void:
	if hi.a <= 0.0:
		hi = sea[1]
		lo = sea[4]
	calm(w, sd + 1000003, hash(Vector3(c.x, c.y, r)), g.t, _draw_in_go.bind(c, r, k, sd, hi, lo, n))


func _draw_in_go(w, _now: float, c: Vector2, r: float, k: float, sd: int, hi: Color, lo: Color, n: int) -> void:
	for i in n:
		var h: int = h2(sd, i)
		var f: float = fmod(k * (1.5 + float(h % 50) / 60.0) + float(h / 50 % 97) / 97.0, 1.0)
		var a0: float = TAU * float(i) * 0.382 + float(h % 30) / 40.0
		var q := PackedVector2Array()
		for z in 6:
			var x: float = clampf(f + float(z) * 0.07 - 0.2, 0.0, 1.0)
			q.append(gp(c, lerpf(r * 0.96, r * 0.14, x), a0 + 1.7 * x))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 7.0) * (0.4 + 0.6 * k)
		rag(w, q, 0.0, 1.0, 4.0 + float(h % 6), h, [[1.0, Color(lo, 0.85 * al)], [0.45, Color(hi, al)]])


## ==== 小件 ====
func _foams(now: float) -> void:
	foams = foams.filter(func(q): return now - float(q[2]) < float(q[3]))
	for q in foams:
		var u: float = now - float(q[2])
		if u < 0.0 or not seen(q[0], 60.0):
			continue
		var al: float = ceilf(clampf(minf(u / 0.12, (float(q[3]) - u) / 0.4), 0.0, 1.0) * 4.0) / 4.0
		mid_at("foam" + str(q[5]), q[1], q[0], Color(lit(q[0]), al * 0.85), q[4])


func foam(p: Vector2, now: float, life := 1.0) -> void:
	_sd += 1
	var h: int = h2(_sd, 5)
	foams.append([p, h % 5, now, life, h / 5 % 2 == 0, red])


## 软的一条（触须、断根）甩出去 u（0–1）：根上粗、梢头细，头是圆的。p = 整条的中线，L = 它多长，hw = 根上半宽，tip = 梢头剩几成粗
func _lash(cell: String, v: int, p: PackedVector2Array, L: float, u: float, hw: float, col: Color, tip := 0.34) -> void:
	var n: int = p.size() - 1
	var m: float = clampf(u, 0.0, 1.0) * float(n)
	if m < 0.5:
		return
	var q := PackedVector2Array()
	var us := PackedFloat32Array()
	var ws := PackedFloat32Array()
	var tl: float = maxf(float(cells[cell][2]) * PX, L)
	var N: int = maxi(4, int(m * 2.0))
	for i in N + 1:
		var x: float = m * float(i) / float(N)
		var z: int = mini(int(x), n - 1)
		var s: float = L * (m - x) / float(n)   # 离梢头多远
		q.append(p[z].lerp(p[z + 1], x - float(z)))
		us.append(clampf(1.0 - s / tl, 0.0, 1.0))
		ws.append(lerpf(tip, 1.0, clampf(s / (L * 0.85), 0.0, 1.0)) * (sqrt(clampf(s / 10.0, 0.06, 1.0)) if s < 10.0 else 1.0))
	strip(q, us, cell, v, hw, col, Vector2.ZERO, true, ws)


## 带子的一段：u0–u1 = 取贴图的哪一截，攒进这一批（bat_open 之后用）
func _seg(a: Vector2, b: Vector2, u0: float, u1: float, cell: String, kind: int, hw: float, col: Color, hw1 := -1.0) -> void:
	var c: Array = cells[cell]
	var sz := Vector2(tx.get_size())
	var d: Vector2 = (b - a).normalized().orthogonal() * hw
	var x0: float = (float(c[0] + c[2] * kind) + 0.5 + (float(c[2]) - 1.0) * u0) / sz.x
	var x1: float = (float(c[0] + c[2] * kind) + 0.5 + (float(c[2]) - 1.0) * u1) / sz.x
	var v0: float = float(c[1]) / sz.y
	var v1: float = float(c[1] + c[3]) / sz.y
	var at: int = (_bat[0] as PackedVector2Array).size()
	var d1: Vector2 = d if hw1 < 0.0 else d * (hw1 / maxf(0.1, hw))
	_bat[0].append_array([a + d, a - d, b + d1, b - d1])
	_bat[1].append_array([Vector2(x0, v1), Vector2(x0, v0), Vector2(x1, v1), Vector2(x1, v0)])
	_bat[2].append_array([col, col, col, col])
	_bat[3].append_array([at, at + 1, at + 2, at + 1, at + 3, at + 2])


## 光往一个点收
func _gather(w, c: Vector2, k: float, sd: int, r: float) -> void:
	w.tb_flush()
	for i in 7:
		var h: int = h2(sd, i + 70)
		var f: float = fmod(k * (1.5 + float(h % 60) / 60.0) + float(h / 60 % 100) / 100.0, 1.0)
		mid_at("mote", 3 - int(f * 2.9), c + Vector2.from_angle(float(h % 628) / 100.0) * r * (0.7 + float(h / 700 % 60) / 100.0) * (1.0 - f), Color(glow, minf(1.0, f * 4.0)))


## 水面上一小圈水纹往外推：声音出不来，只剩这个
func _ripple(p: Vector2, r1: float, now: float, sd: int, dur := 0.5) -> void:
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 26.0, "r1": r1, "t0": now, "dur": dur, "sd": sd})


## 缺口：两边各一道金线，金 = 往这儿站
func _gate(w, c: Vector2, r: float, ga: float, gh: float, k: float) -> void:
	for s in [1.0, -1.0]:
		var a1: float = ga + s * gh
		w.tb_quad(gp(c, r, a1), gp(c, r, a1 - s * 0.05), gp(c, r + 36.0, a1 - s * 0.03), gp(c, r + 36.0, a1), Color(GOLD, 0.35 + 0.5 * k))
	_chevron(w, gp(c, r + 26.0 + 10.0 * fmod(k * 3.0, 1.0), ga), (gp(c, 1.0, ga) - c).angle(), 13.0, Color(GOLD, 0.3 + 0.5 * k))


## 扇形的一口：边连着不断
func _fan(w, t: Dictionary, k: float, sd: int) -> void:
	calm(w, sd, hash([t.pos, t.ang]), g.t, _fan_go.bind(t, k, sd))


func _fan_go(w, _now: float, t: Dictionary, k: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var hf: float = t.half
	var n: int = maxi(6, int(hf * 2.0 * float(t.r) / 26.0))
	var o := PackedVector2Array()
	for i in n + 1:
		o.append(snap(p + Vector2.from_angle(a + hf * (2.0 * float(i) / float(n) - 1.0)) * float(t.r)))
	for i in n:
		w.tb_quad(p, o[i], o[i + 1], p, _fill(k))
	for i in 4:   # 沫从她那头漫过来
		_creep(w, p, a + hf * (float(i) - 1.5) * 0.46, float(t.r) * (0.94 - 0.08 * float(i % 2)), k, sd + i, 5.0)
	o.append(p)
	rim(w, o, k, HARM, COLD)


## 浪头沿一段弧铺过去，白沫朝外
func _crest_arc(w, c: Vector2, r: float, a0: float, a1: float, hw: float, al: float, now: float) -> void:
	w.tb_flush()
	var L: float = absf(a1 - a0) * r
	var n: int = maxi(3, int(L / 40.0))
	for s in range(0, n, 8):
		var q := PackedVector2Array()
		var us := PackedFloat32Array()
		var hs := PackedFloat32Array()
		var show := false
		for z in mini(8, n - s) + 1:
			var f: float = float(s + z)
			var p: Vector2 = gp(c, r, lerpf(a1, a0, f / float(n)))
			q.append(p)
			us.append(float(z) / 8.0)
			hs.append(clampf(minf(f, float(n) - f) / 1.6 + 0.5, 0.0, 1.0))
			show = show or seen(p, 50.0)
		if show:
			strip(q, us, "crest" + red, (int(now * 9.0) + s / 8) % 4, hw, Color(0.0, 0.03, 0.06, 0.34 * al), Vector2(0, 9), false, hs)
			strip(q, us, "crest" + red, (int(now * 9.0) + s / 8) % 4, hw, Color(1, 1, 1, al), Vector2.ZERO, true, hs)

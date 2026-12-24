extends "res://themes/sami/mech/canon_kit.gd"
## 藤蔓、雪祀共用的几样招式画法：一条直路、从中心放出去的几条路合成的外形、长条小件沿线长出来、掀起来的大块、往外推的一圈浪。
## 从 vine_canon.gd 挪出来的（docs/448 §15）；木裂自己留着一份早先的，没有并过来。


var waves: Array = []      # 往外推的一圈浪 {p, a, half, r0, r1, t0, dur, sd}
var chunks: Array = []     # 飞起来的大块 [地上的点, 横着的速度, 往上的速度, 几时, 哪种, 哪一块, 翻不翻]
var chunk_mix := {}        # 掀大块时一半换成哪种
var chunk_spin := {}       # 小片：影子小、边飞边转
var chunk_glow := {}       # 自己发亮的小片
var vr := Rect2(-1e6, -1e6, 2e6, 2e6)   # 屏幕范围，每帧开头取一次


## 在不在屏幕里（r = 这件东西有多大）
func seen(p: Vector2, r: float) -> bool:
	return p.x > vr.position.x - r and p.x < vr.end.x + r and p.y > vr.position.y - r and p.y < vr.end.y + r


## 一条路：两条长边直着走，头上收成尖（藤臂刺过来）或圆头；边连着不断
func _lane(w, p: Vector2, a: float, L: float, hw: float, k: float, sd: int, fill: Color, head: bool, lo: Color, hi: Color) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var bl: float = L - hw * (0.9 if head else 0.2)
	var n: int = maxi(2, int(bl / 26.0))
	var up := PackedVector2Array([p - d * hw * 0.5 + nv * hw * 0.5])
	var dn := PackedVector2Array([p - d * hw * 0.5 - nv * hw * 0.5])
	for i in n + 1:
		var x: float = bl * float(i) / float(n)
		up.append(snap(p + d * x + nv * (hw + float(h2(sd, i) % 3) - 1.0)))
		dn.append(snap(p + d * x - nv * (hw + float(h2(sd + 5, i) % 3) - 1.0)))
	if head:
		up.append(p + d * (L + hw * 0.7))
		dn.append(p + d * (L + hw * 0.7))
	else:
		up.append(p + d * (L + hw * 0.7) + nv * hw * 0.45)
		dn.append(p + d * (L + hw * 0.7) - nv * hw * 0.45)
	for i in up.size() - 1:
		w.tb_quad(up[i], up[i + 1], dn[i + 1], dn[i], fill)
	dn.reverse()
	up.append_array(dn)
	rim(w, up, k, lo, hi)


func _chevron(w, p: Vector2, a: float, s: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	for q in [1.0, -1.0]:
		w.tb_quad(p + d * s * 0.6, p + d * s * 0.28, p + nv * s * q - d * s * 0.42, p + nv * s * q - d * s * 0.1, col)


## 整招的外形：中间的圆 + 从中心放出去的几条路，合成一圈连着的边。每个方向上取伸得最远的
func _outline(c: Vector2, R: float, lanes: Array, hw: float, sd: int) -> PackedVector2Array:
	var gy: float = g.combat.GROUND_Y
	var an: Array = []
	for i in 72:
		an.append(TAU * float(i) / 72.0)
	for l in lanes:
		var L: float = float(l[1]) + 14.0
		for x in [atan2(hw, L - 10.0), atan2(hw * 0.62, L), 0.0, atan2(hw, L * 0.75), atan2(hw, L * 0.5), atan2(hw, L * 0.3)] + ([asin(minf(1.0, hw / (R * 0.8)))] if R > 0.0 else [0.7, 1.1, 1.35]):
			for s in [1.0, -1.0]:
				an.append(fposmod(float(l[0]) + s * x, TAU))
	an.sort()
	var p := PackedVector2Array()
	var last := -1.0
	for a in an:
		if a - last < 0.012:
			continue
		last = a
		var r: float = R / sqrt(pow(cos(a), 2.0) + pow(sin(a) / gy, 2.0)) if R > 0.0 else hw * 0.55
		for l in lanes:
			var d: float = angle_difference(float(l[0]), a)
			if absf(d) > 1.45:
				continue
			var L: float = float(l[1]) + 14.0
			r = maxf(r, minf(minf(hw / maxf(0.0001, absf(sin(d))), L / cos(d)), (hw + L - 10.0) / (absf(sin(d)) + cos(d))))
		p.append(snap(c + Vector2.from_angle(a) * (r + float(h2(sd, p.size()) % 3) - 1.0)))
	return p


## 折线磨圆（每节 6 点，经过原来的点）
func _smooth(v: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	var n: int = v.size()
	for i in n - 1:
		for z in 6:
			o.append(v[i].cubic_interpolate(v[i + 1], v[maxi(0, i - 1)], v[mini(n - 1, i + 2)], float(z) / 6.0))
	o.append(v[n - 1])
	return o


## ==== 藤臂和根 ====
## 从 p 朝 a 长 L：中线轻轻弯，离直线不超过 6 像素（判定是直线）
func _path(p: Vector2, a: float, L: float, sd: int) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var n: int = maxi(4, int(L / 20.0))
	var o := PackedVector2Array()
	var ph: float = float(sd % 628) / 100.0
	for i in n + 1:
		var x: float = L * float(i) / float(n)
		o.append(p + d * x + nv * (sin(x * 0.021 + ph) * 4.0 + sin(x * 0.047 + ph * 2.0) * 2.0) * minf(1.0, x / 50.0))
	return o


## 长条件沿中线长出来 u（0–1）：梢头 / 钩爪一直是整的，从根上往外推。side = -1 上下翻过来（朝右画的时候铃铛才挂在下面）
func _grow(cell: String, v: int, p: PackedVector2Array, L: float, u: float, col: Color, k := 1.0, off := Vector2.ZERO, bright := false, side := 1.0) -> void:
	var c: Array = cells[cell]
	var tl: float = maxf(float(c[2]) * PX, L)
	var m: float = clampf(u, 0.0, 1.0) * float(p.size() - 1)
	var n: int = int(m)
	if m < 1.0:
		return
	var q := PackedVector2Array(p.slice(0, n + 1))
	if m - float(n) > 0.02:
		q.append(p[n].lerp(p[n + 1], m - float(n)))
	var us := PackedFloat32Array()
	for i in q.size():
		us.append(clampf(1.0 - (L * (m - minf(float(i), m)) / float(p.size() - 1)) / tl, 0.0, 1.0))
	strip(q, us, cell, v, float(c[3]) * PX * 0.5 * k * (side if side != 0.0 else 1.0), col, off, bright)


## 掀起几块大的（格子 cell，一半换成 chunk_mix 里配的那种）
func _throw(p: Vector2, n: int, dir: Vector2, spd: float, up: float, cell: String) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in n:
		if chunks.size() >= 44:
			chunks.pop_front()
		var a: float = rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randf_range(-1.0, 1.0)
		var c: String = str(chunk_mix.get(cell, cell)) if i % 2 == 1 else cell
		chunks.append([p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-10, 10)), Vector2(cos(a), sin(a) * 0.7) * spd * rng.randf_range(0.4, 1.0), up * rng.randf_range(0.6, 1.0), g.t, c, rng.randi() % int(cells[c][4]), rng.randi() % 2 == 0])


func _chunks(w, now: float) -> void:
	chunks = chunks.filter(func(q): return now - float(q[3]) < Hit.hop_t(q[2], 1200.0) + 0.55)
	var at: Array = []
	for q in chunks:   # 影子；落了地就是压出来的坑
		var h: Vector3 = Hit.hop(q[2], now - float(q[3]), 1200.0)
		var o: Vector2 = snap((q[0] as Vector2) + (q[1] as Vector2) * h.x)
		var s: float = 8.0 if chunk_spin.has(q[4]) else 16.0
		at.append([o, h])
		w.tb_quad(o + Vector2(-s, -2), o + Vector2(s, -2), o + Vector2(s - 4, 4), o + Vector2(-s + 4, 4), Color(0.05, 0.04, 0.05, 0.36))
	w.tb_flush()
	for i in chunks.size():
		var q: Array = chunks[i]
		var o: Vector2 = at[i][0]
		var h: Vector3 = at[i][1]
		var ft: float = Hit.hop_t(q[2], 1200.0)
		var u: float = now - float(q[3])
		var al: float = ceilf(clampf((ft + 0.55 - u) / 0.2, 0.0, 1.0) * 3.0) / 3.0
		mid_at(q[4], (int(q[5]) + (int(minf(u, ft) * 14.0) if chunk_spin.has(q[4]) else int(h.z))) % int(cells[q[4]][4]), o + Vector2(0, -10.0 - h.y), (glow if chunk_glow.has(q[4]) else lit(o)) * Color(1, 1, 1, al), bool(q[6]) != (h.z == 1.0 or h.z == 2.0))


## 浪的颜色 [炸开那一下最亮的, 头两帧的浪头, 浪头, 浪身, 底边]
func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.2, 1.2, 1.2), Color(1.12, 1.16, 1.2), SNOW[0], SNOW[1], SNOW[3]]


## 往外推的一圈浪：头一帧先炸开一团尖（hit.boom），浪头断成几截、有快有慢地推到边，越推越碎。颜色看 wave_pal
func _waves(w, now: float) -> void:
	waves = waves.filter(func(q): return now - float(q.t0) < float(q.dur))
	for q in waves:
		var u: float = now - float(q.t0)
		var k: float = u / float(q.dur)
		var al: float = 1.0 - k * k * k
		var pal: Array = wave_pal(q)
		var full: bool = float(q.half) > 3.0
		if full and not q.has("bm"):   # 只有砸地的整圈才炸；横扫的扇面有自己的弧光
			q["bm"] = true
			hit.boom(q.p, float(q.r1), float(q.t0), int(q.sd), [pal[0], pal[2], pal[3]])
		var at := func(r: float, f: float) -> Vector2:
			var a1: float = float(q.a) + float(q.half) * lerpf(-1.0, 1.0, f)
			return gp(q.p, r, a1) if full else (q.p as Vector2) + Vector2.from_angle(a1) * r
		var hi: Color = pal[1] if u < 0.07 else pal[2]
		var r0: float = lerpf(float(q.r0), float(q.r1) - 12.0, ease_out(k))
		var m: int = 7 if full else maxi(2, int(float(q.half) * 3.0))
		for s in m:   # 一截一截的浪头：长短、快慢、碎得早晚都不一样
			var h: int = h2(int(q.sd), s)
			var cut: float = (k * float(h % 26) / 100.0 + 0.5 * k * k) * 0.5
			var f0: float = (float(s) + cut) / float(m)
			var f1: float = (float(s) + 1.0 - cut) / float(m)
			var r: float = r0 * (0.9 + float(h / 20 % 12) / 100.0)
			var n: int = maxi(3, int(float(q.half) * 14.0 * (f1 - f0)))
			var arc := PackedVector2Array()
			for z in n + 1:
				var f: float = lerpf(f0, f1, float(z) / float(n))
				arc.append(at.call(r, f))
				if z > 0:
					var e: float = lerpf(f0, f1, float(z - 1) / float(n))
					w.tb_quad(at.call(r, e), at.call(r, f), at.call(r * 0.78, f), at.call(r * 0.78, e), Color(pal[3], 0.36 * al))
			for z in n * 2:   # 浪头上溅起的土尖
				var hz: int = h2(h + int(now * 30.0), z)
				var c: Vector2 = at.call(r, lerpf(f0, f1, (float(z) + 0.5) / float(n * 2)))
				var o: Vector2 = (c - (q.p as Vector2)).normalized()
				var wd: Vector2 = o.orthogonal() * (4.0 + float(hz % 4))
				w.tb_quad(c + wd, c + o * (8.0 + float(hz % 18)) * al, c - wd, c - o * 4.0, Color(hi, al))
			rag(w, arc, 0.0, 1.0, 12.0 * (0.5 + 0.5 * al), h, [[1.0, Color(pal[4], 0.9 * al)], [0.6, Color(hi, al)]])
	w.tb_flush()
	hit.booms_draw(w, now)

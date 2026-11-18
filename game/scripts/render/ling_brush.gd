## 令 v3 像素毛笔（docs/370 §8）：一笔 = 预先算好的一串像素格（按「写到哪」排序），画的时候只取前 k 格 → 笔画逐拍长出来，不会一帧冒出整条线。
## 笔法同 tools/ling_fx_concept.py：起笔顿（前 12% 加宽）→ 行笔 → 收笔出锋（sharp）/ 回锋（round）；笔身按笔宽逐格铺满，
## 笔毛分 hairs 道，尾段有的毛断开（dry 越大断得越早越多）= 飞白。墨团（blot）按离圆心的距离排序 → 从里往外晕开。
## 颜色三档实色：浓墨 / 中墨 / 淡墨，上沿一格青（浓墨处亮青、其余中青）、下沿一格墨边；干墨分三阶段（stage 0 新 / 1 半干 / 2 干，干时成块脱落）。
## 只画、不碰玩法：形状变化用 seed 驱动本地 RandomNumberGenerator（不取 g.rng / g.vrng）。
extends RefCounted

const BatchCanvas = preload("res://scripts/characters/batch_canvas.gd")

const K0 := Color("#0b0e14")
const K1 := Color("#1c242e")
const K2 := Color("#34414d")
const KE := Color("#465664")      # 墨边晕开
const TM := Color("#3a8ca6")      # 中青（上沿）
const T := Color("#6bdcf2")       # 亮青（浓墨上沿，隔几格）
const GD := Color("#c0782a")
const G := Color("#ffcf6a")
const GH := Color("#ffecb4")
const PAPER := Color("#b4a684")   # v4 纸色底晕（宣纸米白压暗一档：深蓝海底上衬出墨，又不发白）
## 色组：ink 墨（缺省）/ gold 金（S3 笔圈、醉卧暖环）
const PAL := {
	"ink": [K0, K1, K2, KE, TM, T],
	"gold": [GD, G, GD, Color("#7a4a1c"), GH, GH],
	"wash": [Color("#2a7f99"), Color("#235f73"), Color("#1c4a5a"), Color("#163a46"), Color("#6bdcf2"), Color("#c8f4ff")],
}


## 路径：缺省按贝塞尔控制点；poly = true 时按折线（弧、圈用：控制点就落在线上）
static func _path(pts: Array, t: float, poly: bool) -> Vector2:
	if not poly:
		return _bez(pts, t)
	var f: float = clampf(t, 0.0, 1.0) * float(pts.size() - 1)
	var i: int = mini(int(f), pts.size() - 2)
	return (pts[i] as Vector2).lerp(pts[i + 1], f - float(i))


static func _bez(pts: Array, t: float) -> Vector2:
	var q: Array = pts.duplicate()
	while q.size() > 1:
		var nq: Array = []
		for i in q.size() - 1:
			nq.append((q[i] as Vector2).lerp(q[i + 1], t))
		q = nq
	return q[0]


## 一笔。pts：贝塞尔控制点（世界坐标）；w0 / w1：笔宽（世界像素）；opt：start 起笔加宽倍数、hairs、dry、tip（sharp / round）、seed、cell（格边长，世界像素，缺省 2 = 1 美术像素）、pal
static func stroke(pts: Array, w0: float, w1: float, opt := {}) -> Dictionary:
	var start: float = float(opt.get("start", 1.6))
	var hairs: int = int(opt.get("hairs", 7))
	var dry: float = float(opt.get("dry", 0.5))
	var sharp: bool = str(opt.get("tip", "sharp")) == "sharp"
	var cell: float = float(opt.get("cell", 2.0))
	var poly: bool = bool(opt.get("poly", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opt.get("seed", 1))
	var cut: Array = []
	for i in hairs:
		cut.append(1.0 - dry * rng.randf_range(0.25, 1.0))
	cut[0] = minf(float(cut[0]), 1.0 - dry)
	cut[hairs - 1] = minf(float(cut[hairs - 1]), 1.0 - dry)
	var L := 0.0
	var prev: Vector2 = _path(pts, 0.0, poly)
	for i in range(1, 25):
		var p0: Vector2 = _path(pts, float(i) / 24.0, poly)
		L += prev.distance_to(p0)
		prev = p0
	var steps: int = maxi(6, int(L / cell * 1.6))
	var occ := {}
	for s in steps + 1:
		var t: float = float(s) / float(steps)
		var p: Vector2 = _path(pts, t, poly)
		var q: Vector2 = _path(pts, minf(1.0, t + 0.01), poly)
		if q == p:
			q = _path(pts, maxf(0.0, t - 0.01), poly)
			q = p + (p - q)
		var d: Vector2 = (q - p).normalized()
		var nv := Vector2(-d.y, d.x)
		var w: float = lerpf(w0, w1, t)
		if t < 0.12:
			w *= 1.0 + (start - 1.0) * (1.0 - t / 0.12)
		if sharp and t > 0.75:
			w *= 1.0 - (t - 0.75) / 0.25 * 0.85
		var n: int = maxi(1, int(w / cell * 1.5))
		for k in n + 1:
			var o: float = -0.5 + float(k) / float(n)
			var hb: int = mini(hairs - 1, int((o + 0.5) * hairs))
			var lv: int = 3 if absf(o) < 0.3 else 2
			if t > float(cut[hb]):
				if (s / 2 + hb) % 4 != 0:
					continue
				lv = 1
			var c: Vector2 = p + nv * o * w
			var key := Vector2i(int(floor(c.x / cell)), int(floor(c.y / cell)))
			var old = occ.get(key)
			if old == null:
				occ[key] = [t, lv, absf(o) * 2.0, hb]   # v4c：横向位置（0 芯 → 1 边）、所在笔毛
			elif lv > int(old[1]):
				old[1] = lv
	return _finish(occ, cell, str(opt.get("pal", "ink")), int(opt.get("seed", 1)), bool(opt.get("rim", true)), opt.get("base", null))


## 墨团：半径 r（世界像素），y 压扁 flat；sats 颗溅出的墨珠；从里往外晕开（按距离排序）；rim = false 不画上沿青 / 下沿墨边（普攻弹头）
static func blot(c: Vector2, r: float, opt := {}) -> Dictionary:
	var cell: float = float(opt.get("cell", 2.0))
	var flat: float = float(opt.get("flat", 0.6))
	var seed: int = int(opt.get("seed", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var occ := {}
	var ph: float = rng.randf() * TAU
	var n: int = int(ceil(r / cell)) + 1
	for yy in range(-n, n + 1):
		for xx in range(-n, n + 1):
			var p := Vector2(xx * cell, yy * cell)
			var d: float = Vector2(p.x, p.y / flat).length()
			var a: float = atan2(p.y, p.x)
			var edge: float = r * (0.85 + 0.15 * sin(a * 5.0 + ph) + 0.08 * sin(a * 11.0 + ph * 2.0))
			if d < edge * 1.25:   # v4c：边外再多一圈，给晕开留地方
				var key := Vector2i(int(floor((c.x + p.x) / cell)), int(floor((c.y + p.y) / cell)))
				occ[key] = [d / maxf(1.0, r), 3 if d < edge * 0.72 else 2, d / maxf(1.0, edge), -1]
	for i in int(opt.get("sats", 4)):
		var a2: float = rng.randf() * TAU
		var d2: float = r * rng.randf_range(1.25, 1.9)
		var sz: int = 1 if rng.randf() < 0.65 else 2
		for yy in sz:
			for xx in sz:
				var q: Vector2 = c + Vector2(cos(a2) * d2, sin(a2) * d2 * flat) + Vector2(xx, yy) * cell
				occ[Vector2i(int(floor(q.x / cell)), int(floor(q.y / cell)))] = [1.1, 3]
	return _finish(occ, cell, str(opt.get("pal", "ink")), seed, bool(opt.get("rim", true)), opt.get("base", null))


## 月牙墨弧（v4，原皮弦惊出手）：圆心 c、朝 ang、半径 r、最厚 thick、张角 span（弧度）；外沿浓墨 → 中墨 → 中青 → 内沿亮青一格，
## 两端尖、中间最厚；按角度从一端扫到另一端（ord = 沿弧位置），y 压扁 sy（贴地透视）
static func crescent(c: Vector2, ang: float, r: float, thick: float, span: float, opt := {}) -> Dictionary:
	var cell: float = float(opt.get("cell", 4.0))
	var sy: float = float(opt.get("sy", 0.72))
	var seed: int = int(opt.get("seed", 1))
	var flip: bool = bool(opt.get("flip", false))
	var occ := {}
	var n: int = int(ceil((r + 2.0) / cell)) + 1
	for yy in range(-n, n + 1):
		for xx in range(-n, n + 1):
			var p := Vector2(xx * cell, yy * cell / sy)
			var d: float = p.length()
			if d > r or d < r - thick:
				continue
			var a: float = wrapf(atan2(p.y, p.x) - ang, -PI, PI)
			if absf(a) > span * 0.5:
				continue
			var u: float = (a / span + 0.5)   # 0..1 沿弧
			var tk: float = thick * sin(u * PI)   # 两端尖
			var depth: float = r - d   # 0 = 外沿
			if depth > tk:
				continue
			var f: float = depth / maxf(1.0, tk)
			var lv: int = 3 if f < 0.38 else (2 if f < 0.6 else (4 if f < 0.86 else 5))   # 3 浓墨 / 2 中墨 / 4 中青 / 5 亮青
			if wash_on:   # v4c：外缘浓墨往里晕淡（按 f 记浓度），青只在内沿隔格一道细光
				lv = 10 + int(round((1.0 - f) * 20.0))
				if f > 0.86:   # 内沿一道连续青光（华丽一点：不再隔格）
					lv = 5
			var hh: int = absi((xx * 73856093) ^ (yy * 19349663) ^ seed)
			if u > 0.82 and hh % 3 == 0:   # 收笔那头断毛
				continue
			var key := Vector2i(int(floor((c.x + p.x) / cell)), int(floor((c.y + p.y * sy) / cell)))
			occ[key] = [(1.0 - u) if flip else u, lv]
	# 颜色：自己定，不走上沿 / 下沿描边（墨弧本身就是外黑内青）
	var keys: Array = occ.keys()
	keys.sort_custom(func(a2, b2): return float(occ[a2][0]) < float(occ[b2][0]))
	var q := PackedVector2Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var c2 := PackedColorArray()
	var ords := PackedFloat32Array()
	var CL := {3: K0, 2: K1, 4: Color("#2f8fa8"), 5: Color("#7fe4f4")}
	var CD := {3: K1, 2: K2, 4: Color("#1f5f70"), 5: Color("#2f8fa8")}
	if wash_on:
		var ka: Array = []
		var visc := {}
		for key in keys:
			var lvw: int = int(occ[key][1])
			if lvw == 5:
				ka.append([key, Color("#7fe4f4"), Color("#2f8fa8", 0.7), Color(0, 0, 0, 0)])
				continue
			var dens: float = float(lvw - 10) / 20.0
			dens = 0.2 + dens * 1.0
			var u2: float = float(occ[key][0])
			dens *= 1.0 - maxf(0.0, u2 - 0.7) * 1.4   # 收笔那头淡下去
			var col: Color = _wash(dens, key, PAL.ink)
			if col.a <= 0.0:
				continue
			ka.append([key, col, _wash(dens * 0.62, key, PAL.ink), _wash(dens * 0.3, key, PAL.ink)])
			visc[key] = [float(occ[key][0]), dens]
		for it in ka:
			var p1 := Vector2(it[0].x * cell, it[0].y * cell)
			q.append_array(PackedVector2Array([p1, p1 + Vector2(cell, 0), p1 + Vector2(cell, cell), p1, p1 + Vector2(cell, cell), p1 + Vector2(0, cell)]))
			for i3 in 6:
				c0.append(it[1])
				c1.append(it[2])
				c2.append(it[3])
			ords.append(float(occ[it[0]][0]))
		_halo(visc, cell, seed, q, c0, c1, c2, ords)
		return _sorted(q, c0, c1, c2, ords)
	for key in keys:
		var lv2: int = int(occ[key][1])
		var p0 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		var hh2: int = absi((key.x * 92837111) ^ (key.y * 689287499) ^ seed)
		var d1: Color = CD[lv2] if hh2 % 10 >= 2 else Color(0, 0, 0, 0)
		var d2: Color = K2 if (lv2 == 3 and hh2 % 10 >= 5) else Color(0, 0, 0, 0)
		for i in 6:
			c0.append(CL[lv2])
			c1.append(d1)
			c2.append(d2)
		ords.append(float(occ[key][0]))
	return {"q": q, "c": [c0, c1, c2], "n": keys.size(), "ord": ords}


## 格子 → 按顺序排好的四边形与三阶段颜色（上沿青 / 下沿墨边；干时退色、成块脱落）
## base（v4）：墨下垫一圈 1–2 格的纸色底晕（不规整：按哈希隔格缺口）；颜色实色，干到第三阶段跟着消失
const BAYER := [0.0, 0.5, 0.125, 0.625, 0.75, 0.25, 0.875, 0.375, 0.1875, 0.6875, 0.0625, 0.5625, 0.9375, 0.4375, 0.8125, 0.3125]
static var wash_on := true   # v4c 墨晕（11-18 用户「太实了，没有墨的感觉」）：fx_pxplane_ling 按 fx/ling_v4 设


## 墨晕：一格的「浓度」→ 颜色 + 透明度（浓墨实 → 中墨 0.75 → 淡墨 0.45 抖点 → 透明），4×4 有序抖点决定淡处哪些格留
static func _wash(dens: float, key: Vector2i, P: Array) -> Color:
	var th: float = BAYER[(key.x & 3) + (key.y & 3) * 4]
	if dens >= 0.78:
		return P[0]
	if dens >= 0.55:
		return Color(P[1], 0.8)
	if dens >= 0.3:
		return Color(P[1], 0.55) if th < 0.75 else Color(0, 0, 0, 0)
	if dens >= 0.12:
		return Color(P[2], 0.4) if th < 0.4 else Color(0, 0, 0, 0)
	return Color(0, 0, 0, 0)


static func _finish(occ: Dictionary, cell: float, pal: String, seed: int, rim := true, base = null) -> Dictionary:
	if wash_on and pal == "ink":
		return _finish_wash(occ, cell, seed)
	if base != null:
		var add := {}
		for key in occ:
			for dv in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 2)]:   # 只往下垫（纸晕在墨下面透出来，不围一圈描边）
				var k2: Vector2i = key + dv
				if occ.has(k2) or add.has(k2):
					continue
				var hh: int = absi((k2.x * 92837111) ^ (k2.y * 689287499) ^ seed)
				if dv.y == 2 and hh % 3 != 0:
					continue
				if hh % 7 == 0:
					continue
				add[k2] = [float(occ[key][0]), -1]
		for k3 in add:
			occ[k3] = add[k3]
	var keys: Array = occ.keys()
	keys.sort_custom(func(a, b): return float(occ[a][0]) < float(occ[b][0]))
	var P: Array = PAL.get(pal, PAL.ink)
	var q := PackedVector2Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var c2 := PackedColorArray()
	var ords := PackedFloat32Array()
	var clear := Color(0, 0, 0, 0)
	for key in keys:
		var lv: int = int(occ[key][1])
		if lv < 0:   # 纸色底晕格
			var pc: Color = base if base is Color else PAPER
			var p1 := Vector2(key.x * cell, key.y * cell)
			q.append_array(PackedVector2Array([p1, p1 + Vector2(cell, 0), p1 + Vector2(cell, cell), p1, p1 + Vector2(cell, cell), p1 + Vector2(0, cell)]))
			for i2 in 6:
				c0.append(pc)
				c1.append(pc)
				c2.append(Color(0, 0, 0, 0))
			ords.append(float(occ[key][0]))
			continue
		var up: bool = not occ.has(key + Vector2i(0, -1)) or int(occ[key + Vector2i(0, -1)][1]) < 0
		var dn: bool = not occ.has(key + Vector2i(0, 1)) or int(occ[key + Vector2i(0, 1)][1]) < 0
		var col: Color = [P[2], P[2], P[1], P[0]][lv]
		var h: int = (key.x * 73856093) ^ (key.y * 19349663) ^ seed
		h = absi(h)
		if rim and up and lv >= 2:
			col = P[5] if (lv == 3 and h % 3 == 0) else P[4]
		elif rim and dn and lv >= 2:
			col = P[3]
		var dry1: Color = col
		if col == P[0]:
			dry1 = P[1]
		elif col == P[1] or col == P[5] or col == P[4]:
			dry1 = P[2]
		if (h >> 3) % 10 < 3:
			dry1 = clear
		var dry2: Color = P[2] if (h >> 5) % 10 >= 6 else clear
		if col == P[3] and (h >> 7) % 2 == 0:
			dry2 = clear
		var p0 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		for i in 6:
			c0.append(col)
			c1.append(dry1)
			c2.append(dry2)
		ords.append(float(occ[key][0]))
	return {"q": q, "c": [c0, c1, c2], "n": keys.size(), "ord": ords}


const WATER := Color("#6f98a4")   # 水痕：墨边外一圈青灰（用户 11-18 同意加），把墨从深色海底上托出来
const GLINT := Color("#bff2fa")   # 墨边青光碎闪（「稍微华丽点」）


## 水痕 + 碎闪：vis = 本笔可见的格（key → [ord, 浓度]）；外一圈 0.5 透明水痕、第二圈 0.28 抖点；浓墨上沿每 6 格一点青光
static func _halo(vis: Dictionary, cell: float, seed: int, q: PackedVector2Array, c0: PackedColorArray, c1: PackedColorArray, c2: PackedColorArray, ords: PackedFloat32Array) -> int:
	var ring1 := {}
	var ring2 := {}
	var glints: Array = []
	for key in vis:
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var k1: Vector2i = key + dv
			if not vis.has(k1) and not ring1.has(k1):
				ring1[k1] = vis[key][0]
		if float(vis[key][1]) >= 0.78 and not vis.has(key + Vector2i(0, -1)):
			var hh: int = absi((key.x * 2246822519) ^ (key.y * 3266489917) ^ seed)
			if hh % 6 == 0:
				glints.append(key)
	for key in ring1:
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var k2: Vector2i = key + dv
			if not vis.has(k2) and not ring1.has(k2) and not ring2.has(k2):
				ring2[k2] = ring1[key]
	var n := 0
	for pair in [[ring1, 0.5, 0.0], [ring2, 0.28, 0.5]]:
		var rg: Dictionary = pair[0]
		for key in rg:
			var th: float = BAYER[(key.x & 3) + (key.y & 3) * 4]
			if th < float(pair[2]):
				continue
			var col := Color(WATER, float(pair[1]))
			var p0 := Vector2(key.x * cell, key.y * cell)
			q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
			for i in 6:
				c0.append(col)
				c1.append(Color(WATER, float(pair[1]) * 0.6))
				c2.append(Color(0, 0, 0, 0))
			ords.append(float(rg[key]))
			n += 1
	for key in glints:
		var p1 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p1, p1 + Vector2(cell, 0), p1 + Vector2(cell, cell), p1, p1 + Vector2(cell, cell), p1 + Vector2(0, cell)]))
		for i in 6:
			c0.append(GLINT)
			c1.append(Color(GLINT, 0.5))
			c2.append(Color(0, 0, 0, 0))
		ords.append(float(vis[key][0]))
		n += 1
	return n


## 加完水痕后按 ord 重排（逐拍长出时水痕跟着墨一起出现）
static func _sorted(q: PackedVector2Array, c0: PackedColorArray, c1: PackedColorArray, c2: PackedColorArray, ords: PackedFloat32Array) -> Dictionary:
	var n: int = ords.size()
	var idx: Array = range(n)
	idx.sort_custom(func(a, b): return ords[a] < ords[b])
	var q2 := PackedVector2Array()
	var a0 := PackedColorArray()
	var a1 := PackedColorArray()
	var a2 := PackedColorArray()
	var o2 := PackedFloat32Array()
	for i in idx:
		q2.append_array(q.slice(i * 6, i * 6 + 6))
		a0.append_array(c0.slice(i * 6, i * 6 + 6))
		a1.append_array(c1.slice(i * 6, i * 6 + 6))
		a2.append_array(c2.slice(i * 6, i * 6 + 6))
		o2.append(ords[i])
	return {"q": q2, "c": [a0, a1, a2], "n": n, "ord": o2}


## v4c 墨晕版：笔画 = 芯浓边淡（横向位置）+ 尾段越写越淡 + 顺着笔毛的飞白丝；墨团 = 中心浓、往外晕淡、边上抖点。不画青描边、不垫纸晕
static func _finish_wash(occ: Dictionary, cell: float, seed: int) -> Dictionary:
	var P: Array = PAL.ink
	var keys: Array = occ.keys()
	keys.sort_custom(func(a, b): return float(occ[a][0]) < float(occ[b][0]))
	var q := PackedVector2Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var c2 := PackedColorArray()
	var ords := PackedFloat32Array()
	var clear := Color(0, 0, 0, 0)
	var vis := {}
	for key in keys:
		var e: Array = occ[key]
		var lv: int = int(e[1])
		if lv < 0:
			continue
		var dens: float
		if e.size() >= 4 and int(e[3]) >= 0:   # 笔画
			var lat: float = float(e[2])
			var t: float = float(e[0])
			dens = (1.0 - lat * 0.8) * (1.0 - maxf(0.0, t - 0.55) * 1.1)
			if lv == 1:
				dens *= 0.5
			var hb: int = int(e[3])
			var hh: int = absi((hb * 2654435761) ^ seed)
			if hh % 5 == 0 and t > 0.25:   # 这根笔毛墨少：一条飞白丝
				dens *= 0.45
		elif e.size() >= 3:   # 墨团
			var rf: float = float(e[2])
			dens = 1.15 - rf * 0.95
			if float(e[0]) > 1.0:   # 溅出的墨珠
				dens = 0.9
		else:
			dens = [0.0, 0.3, 0.65, 1.0][clampi(lv, 0, 3)]
		var col: Color = _wash(dens, key, P)
		if col.a <= 0.0:
			continue
		vis[key] = [float(e[0]), dens]
		var hh2: int = absi((key.x * 73856093) ^ (key.y * 19349663) ^ seed)
		var d1: Color = _wash(dens * 0.62, key, P)
		var d2: Color = _wash(dens * 0.32, key, P) if hh2 % 3 != 0 else clear
		var p0 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		for i in 6:
			c0.append(col)
			c1.append(d1)
			c2.append(d2)
		ords.append(float(e[0]))
	_halo(vis, cell, seed, q, c0, c1, c2, ords)
	return _sorted(q, c0, c1, c2, ords)


## 画前 k（0..1）的一笔，stage = 干的阶段；ci 是合批画布（BatchCanvas）就整批提交，否则逐格画（world 传进来走 tb_quad）
static func draw(ci, br: Dictionary, k: float, stage: int, off := Vector2.ZERO) -> void:
	var n: int = int(br.n)
	if n <= 0 or k <= 0.0:
		return
	var m: int = clampi(int(ceil(float(n) * clampf(k, 0.0, 1.0))), 0, n)
	if m <= 0:
		return
	var cols: PackedColorArray = br.c[clampi(stage, 0, 2)]
	var q: PackedVector2Array = br.q
	if ci is BatchCanvas and ci.active:
		if off != Vector2.ZERO:
			ci.draw_set_transform(off)
		ci.add_quads(q.slice(0, m * 6) if m < n else q, cols.slice(0, m * 6) if m < n else cols)
		if off != Vector2.ZERO:
			ci.draw_set_transform(Vector2.ZERO)
		return
	if ci.has_method("tb_quad"):
		for i in m:
			var col: Color = cols[i * 6]
			if col.a <= 0.0:
				continue
			var j: int = i * 6
			ci.tb_quad(q[j] + off, q[j + 1] + off, q[j + 2] + off, q[j + 5] + off, col)
		return
	for i in m:
		var col2: Color = cols[i * 6]
		if col2.a <= 0.0:
			continue
		ci.draw_rect(Rect2(q[i * 6] + off, q[i * 6 + 2] - q[i * 6]), col2)


## 生长 / 停留 / 干的时间轴 → (k, stage)；按 15 fps 拍子跳（逐拍长出来）；返回 [k, stage]，k < 0 = 结束
static func phase(age: float, grow: float, hold: float, dry: float) -> Array:
	if age < 0.0:
		return [0.0, 0]
	var beat: float = floor(age * 15.0) / 15.0
	if beat < grow:
		return [(beat + 1.0 / 15.0) / maxf(0.001, grow + 1.0 / 15.0), 0]
	if beat < grow + hold:
		return [1.0, 0]
	if beat < grow + hold + dry * 0.5:
		return [1.0, 1]
	if beat < grow + hold + dry:
		return [1.0, 2]
	return [-1.0, 2]

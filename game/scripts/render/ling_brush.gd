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
	# v7（11-19 用户定「全用墨弧画法」）：外缘半径、笔厚按角度随机游走（不成规则圈），起笔顿（前 12% 迅速变厚）、收笔出锋（往后越写越细），
	# 后半段按层断毛 = 飞白，内沿亮青按段断开（像笔触的边，不是描边）
	var v7: bool = bool(opt.get("v7", false))
	var rng7 := RandomNumberGenerator.new()
	rng7.seed = seed * 7 + 3
	var rn := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var wr := 0.0
	var wt := 1.0
	for i7 in 25:
		wr = clampf(wr + rng7.randf_range(-0.035, 0.035), -0.09, 0.09)
		wt = clampf(wt + rng7.randf_range(-0.12, 0.12), 0.75, 1.25)
		rn.append(wr)
		tn.append(wt)
	var occ := {}
	var n: int = int(ceil((r * (1.1 if v7 else 1.0) + 2.0) / cell)) + 1
	# 只扫弧所在的包围盒（性能：原来扫整个 (2n+1)² 方格，张角 ≤ 200° 时一半以上是空的）
	var x0 := n
	var x1 := -n
	var y0 := n
	var y1 := -n
	var ro: float = (r * (1.1 if v7 else 1.0) + 2.0) / cell
	var ri: float = maxf(0.0, r - thick * 1.5) / cell
	for k in 17:
		var ak: float = ang - span * 0.5 + span * float(k) / 16.0
		for rad in [ro, ri]:
			var px: float = cos(ak) * rad
			var py: float = sin(ak) * rad * sy   # 方格的 y 是压扁后的（p.y = yy × cell / sy）
			x0 = mini(x0, int(floor(px)) - 1)
			x1 = maxi(x1, int(ceil(px)) + 1)
			y0 = mini(y0, int(floor(py)) - 1)
			y1 = maxi(y1, int(ceil(py)) + 1)
	for yy in range(maxi(-n, y0), mini(n, y1) + 1):
		for xx in range(maxi(-n, x0), mini(n, x1) + 1):
			var p := Vector2(xx * cell, yy * cell / sy)
			var d: float = p.length()
			var a: float = wrapf(atan2(p.y, p.x) - ang, -PI, PI)
			if absf(a) > span * 0.5:
				continue
			var u: float = (a / span + 0.5)   # 0..1 沿弧
			var uw: float = (1.0 - u) if flip else u   # 写的方向：0 起笔 → 1 收笔
			var r7: float = r
			var tk: float = thick * sin(u * PI)   # 两端尖
			if v7:
				var fi: float = uw * 24.0
				var i0: int = mini(23, int(fi))
				var fr: float = fi - float(i0)
				r7 = r * (1.0 + lerpf(rn[i0], rn[i0 + 1], fr))
				tk = thick * lerpf(tn[i0], tn[i0 + 1], fr) * minf(1.0, uw / 0.12 + 0.35) * pow(maxf(0.0, 1.0 - uw), 0.6) * 1.2
			if d > r7 or d < r7 - thick * 1.5:
				continue
			var depth: float = r7 - d   # 0 = 外沿
			if depth > tk:
				continue
			var f: float = depth / maxf(1.0, tk)
			var lv: int = 3 if f < 0.38 else (2 if f < 0.6 else (4 if f < 0.86 else 5))   # 3 浓墨 / 2 中墨 / 4 中青 / 5 亮青
			if wash_on:   # v4c：外缘浓墨往里晕淡（按 f 记浓度），青只在内沿隔格一道细光
				lv = 10 + int(round((1.0 - f) * 20.0))
				if f > 0.86:   # 内沿一道连续青光（华丽一点：不再隔格）
					lv = 5
			var hh: int = absi((xx * 73856093) ^ (yy * 19349663) ^ seed)
			if v7:
				var band: int = int(depth / maxf(1.0, cell))
				var hb: int = absi((band * 2654435761) ^ seed)
				if uw > 0.5 and hb % 3 == 0 and uw > 0.5 + float(hb % 7) * 0.05:   # 飞白：后半段某几层笔毛断开
					continue
				if lv == 5 and absi((int(uw * 14.0) * 40503) ^ seed) % 10 < 3:   # 内沿青光按段断开
					lv = 22
			elif u > 0.82 and hh % 3 == 0:   # 收笔那头断毛
				continue
			var key := Vector2i(int(floor((c.x + p.x) / cell)), int(floor((c.y + p.y * sy) / cell)))
			occ[key] = [(1.0 - u) if flip else u, lv]
	return _arc_finish(occ, cell, seed, opt)


## v7 墨弧笔触线（docs/370 §13）：同墨弧的配色——一侧深墨大块往另一侧晕淡、那一侧边上一道断续亮青笔边；沿路径写（ord = 写到哪），
## 笔宽随机游走、起笔顿收笔出锋、后半段按层断毛飞白。剑痕、逍遥长横、S2 起手钩、合龙墨流、终结技池边 / 墨迹 / 悬针竖 / 剑气都用这个。
## pts 折线（poly 缺省 true）/ 贝塞尔控制点；w 最宽（世界像素）；opt.side = ±1 青边在路径哪一侧（缺省 1 = 前进方向右手）
static func slash(pts: Array, w: float, opt := {}) -> Dictionary:
	var cell: float = float(opt.get("cell", 2.0))
	var seed: int = int(opt.get("seed", 1))
	var poly: bool = bool(opt.get("poly", true))
	var side: float = float(opt.get("side", 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7 + 5
	var tn := PackedFloat32Array()
	var wt := 1.0
	for i in 25:
		wt = clampf(wt + rng.randf_range(-0.12, 0.12), 0.75, 1.25)
		tn.append(wt)
	var L := 0.0
	var prev: Vector2 = _path(pts, 0.0, poly)
	for i in 24:
		var pp: Vector2 = _path(pts, float(i + 1) / 24.0, poly)
		L += pp.distance_to(prev)
		prev = pp
	var n: int = maxi(4, int(L / (cell * 0.5)))
	var occ := {}
	for i in n + 1:
		var uw: float = float(i) / float(n)
		var p: Vector2 = _path(pts, uw, poly)
		var tg: Vector2 = (_path(pts, minf(1.0, uw + 1.0 / float(n)), poly) - _path(pts, maxf(0.0, uw - 1.0 / float(n)), poly)).normalized()
		var nv := Vector2(-tg.y, tg.x) * side
		var fi: float = uw * 24.0
		var i0: int = mini(23, int(fi))
		var tk: float = w * lerpf(tn[i0], tn[i0 + 1], fi - float(i0)) * minf(1.0, uw / 0.12 + 0.35) * pow(maxf(0.0, 1.0 - uw), 0.6) * 1.2
		if tk < cell * 0.6:
			continue
		var ns: int = int(tk / (cell * 0.5))
		for st in ns + 1:
			var depth: float = float(st) * cell * 0.5   # 0 = 深墨那一侧的外沿
			var f: float = depth / maxf(1.0, tk)
			var band: int = int(depth / maxf(1.0, cell))
			var hb: int = absi((band * 2654435761) ^ seed)
			if uw > 0.5 and hb % 3 == 0 and uw > 0.5 + float(hb % 7) * 0.05:
				continue
			var lv: int = 10 + int(round((1.0 - f) * 20.0))
			if f > 0.86:
				lv = 5 if absi((int(uw * 14.0) * 40503) ^ seed) % 10 >= 3 else 22
			var q: Vector2 = p - nv * (tk * 0.5 - depth)
			var key := Vector2i(int(floor(q.x / cell)), int(floor(q.y / cell)))
			var old = occ.get(key)
			if old == null or (int(old[1]) != 5 and (lv == 5 or lv > int(old[1]))):
				occ[key] = [minf(uw, float(old[0])) if old != null else uw, lv]
	return _arc_finish(occ, cell, seed, opt)


## 逍遥青线配色：内侧亮青为主（#6bdcf2 / 高光 #c8f4ff）、中段中青、外沿一线淡墨（0.45）；干时退成中青 → 透明
static func _teal_finish(occ: Dictionary, keys: Array, cell: float, seed: int) -> Dictionary:
	var q := PackedVector2Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var c2 := PackedColorArray()
	var ords := PackedFloat32Array()
	for key in keys:
		var lv: int = int(occ[key][1])
		var col: Color
		if lv == 5:
			col = Color("#c8f4ff")
		else:
			var dens: float = float(lv - 10) / 20.0
			col = Color(K1, 0.45) if dens > 0.82 else (Color("#2f8fa8", 0.9) if dens > 0.55 else Color("#6bdcf2"))
		var p0 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		var hh: int = absi((key.x * 73856093) ^ (key.y * 19349663) ^ seed)
		for i in 6:
			c0.append(col)
			c1.append(Color(Color("#2f8fa8"), col.a * 0.6))
			c2.append(Color(Color("#1f5f70"), 0.35) if hh % 3 == 0 else Color(0, 0, 0, 0))
		ords.append(float(occ[key][0]))
	return {"q": q, "c": [c0, c1, c2], "n": keys.size(), "ord": ords}


## 清平印（11-19：重、近、低、块——真的像盖章）：实心浓墨印块，方（sq）或圆（round），贴地透视 sy；边缘毛糙（边上一圈按哈希缺格 / 鼓出格），
## 印面里留几道细白缝（印文的意思，不写字）；青只在一角留 1–2 格。ord = 离中心的距离（一拍盖满）
static func seal(c: Vector2, size: float, opt := {}) -> Dictionary:
	var cell: float = float(opt.get("cell", 2.0))
	var seed: int = int(opt.get("seed", 1))
	var sy: float = float(opt.get("sy", 0.62))
	var sq: bool = str(opt.get("shape", "sq")) == "sq"
	var rot: float = float(opt.get("rot", 0.0))
	var hs: float = size * 0.5
	var n: int = int(ceil(hs * 1.5 / cell)) + 1
	var q := PackedVector2Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var c2 := PackedColorArray()
	var ords := PackedFloat32Array()
	var cells: Array = []
	for yy in range(-n, n + 1):
		for xx in range(-n, n + 1):
			var p := Vector2(xx * cell, yy * cell / sy).rotated(-rot)
			var e: float = maxf(absf(p.x), absf(p.y)) / hs if sq else p.length() / hs   # 0 中心 → 1 印边
			var hh: int = absi((xx * 73856093) ^ (yy * 19349663) ^ seed)
			var rough: float = 1.0 + (float(hh % 7) - 3.0) * 0.035   # 边缘毛糙：±10%
			if e > rough:
				continue
			if e > 0.86 and hh % 5 == 0:   # 印边缺口
				continue
			var col := Color(K0, 0.96)
			if e < 0.72 and e > 0.2 and (absi(xx * 3 + yy * 5 + seed) % 11 == 0):   # 印文细白缝（淡一档）
				col = Color(K2, 0.85)
			cells.append([e, xx, yy, col])
	cells.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var tealn := 0
	for it in cells:
		var col: Color = it[3]
		if tealn < 2 and float(it[0]) > 0.8 and int(it[1]) < 0 and int(it[2]) < 0:   # 左上一角 1–2 格亮青
			col = Color("#6bdcf2")
			tealn += 1
		var p0 := Vector2(c.x + int(it[1]) * cell, c.y + int(it[2]) * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		for i in 6:
			c0.append(col)
			c1.append(Color(K1, 0.8) if col.b < 0.3 else Color("#2f8fa8"))
			c2.append(Color(K2, 0.5) if (int(it[1]) + int(it[2])) % 3 != 0 else Color(0, 0, 0, 0))
		ords.append(float(it[0]))
	return {"q": q, "c": [c0, c1, c2], "n": cells.size(), "ord": ords}


## 墨弧 / 墨弧笔触线的配色（occ：key → [ord, lv]；lv 5 = 亮青、10–30 = 墨浓度、2/3/4 = 旧实色档）
static func _arc_finish(occ: Dictionary, cell: float, seed: int, opt := {}) -> Dictionary:
	# 颜色：自己定，不走上沿 / 下沿描边（墨弧本身就是外黑内青）
	var keys: Array = occ.keys()
	keys.sort_custom(func(a2, b2): return float(occ[a2][0]) < float(occ[b2][0]))
	if bool(opt.get("teal", false)):   # 逍遥青线（11-19 用户「清平和逍遥区别不明显」→ 逍遥 = 轻、远、线，青为主、淡墨为辅）
		return _teal_finish(occ, keys, cell, seed)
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
		if not bool(opt.get("v5", false)) and halo_on:
			_halo(visc, cell, seed, q, c0, c1, c2, ords)
		else:   # v5：墨弧也是半透明的墨（压暗身后的画面），不加水痕圈
			for i4 in c0.size():
				var cc: Color = c0[i4]
				if cc.b < 0.3:   # 墨（青光那几格不动）；v6 芯实边透：浓墨格 0.92，其余 ×0.82
					c0[i4] = Color(Color("#06080c"), (0.92 if cc.a >= 0.78 else cc.a * 0.82) if bool(opt.get("v6", false)) else cc.a * 0.82)
					c1[i4] = Color(Color("#06080c"), (c1[i4] as Color).a * 0.6)
					c2[i4] = Color(Color("#06080c"), (c2[i4] as Color).a * 0.35)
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


## v5 洇墨（11-18 用户「墨太拼接、浮在表面」）：先落一个浓点，再沿 n 条不规则路径往外洇开（每条随机拐、越走越细、中途分叉出毛细），
## ord = 墨到达这一格的先后（逐拍画 = 洇开的过程）；颜色是半透明的墨（只压暗底下的地面，地砖纹理透得出来，等于正片叠底）；
## 部分路径的末端留一小段更淡的湿边（不成圈）。tint：墨色（靠近提灯偏暖）；r：洇开的半径（世界像素）
static func seep(c: Vector2, r: float, opt := {}) -> Dictionary:
	var cell: float = float(opt.get("cell", 2.0))
	var seed: int = int(opt.get("seed", 1))
	var flat: float = float(opt.get("flat", 0.55))
	var ink: Color = opt.get("tint", Color("#06080c"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var occ := {}   # key → [ord, 浓度, 湿边]
	var put := func(p: Vector2, o: float, d: float, wet: bool) -> void:
		var key := Vector2i(int(floor(p.x / cell)), int(floor(p.y / cell)))
		var old = occ.get(key)
		if old == null or float(old[1]) < d:
			occ[key] = [minf(o, float(old[0])) if old != null else o, d, wet]
	# 浓点：半径 0.3r，ord 0–0.12
	var r0: float = r * 0.3
	var n0: int = int(ceil(r0 / cell))
	for yy in range(-n0, n0 + 1):
		for xx in range(-n0, n0 + 1):
			var p := Vector2(xx * cell, yy * cell / flat)
			var dd: float = p.length() / maxf(1.0, r0)
			var edge: float = 0.85 + 0.2 * rng.randf()
			if dd < edge:
				put.call(c + Vector2(p.x, p.y * flat), dd * 0.12, 1.0 - dd * 0.15, false)
	# 洇开：n 条路径（含分叉），先后按走到的步数
	var walkers: Array = []
	var n: int = int(opt.get("n", 9))
	for i in n:
		var a: float = TAU * float(i) / float(n) + rng.randf_range(-0.35, 0.35)
		walkers.append([c, a, rng.randf_range(0.55, 1.05) * r, rng.randf_range(1.6, 2.6) * cell, 0.12, i % 3 == 0])
	var guard := 0
	while not walkers.is_empty() and guard < 64:
		guard += 1
		var w: Array = walkers.pop_back()
		var p: Vector2 = w[0]
		var a: float = w[1]
		var L: float = w[2]
		var wd: float = w[3]
		var o0: float = w[4]
		var steps: int = maxi(2, int(L / cell))
		for st in steps:
			var u: float = float(st) / float(steps)
			a += rng.randf_range(-0.55, 0.55)
			p += Vector2(cos(a), sin(a) * flat) * cell
			var rad: float = wd * (1.0 - 0.75 * u)
			var o: float = o0 + (1.0 - o0) * u * (L / r)
			var dens: float = 0.85 - 0.6 * u
			var m: int = int(ceil(rad / cell))
			for yy in range(-m, m + 1):
				for xx in range(-m, m + 1):
					if Vector2(xx, yy).length() * cell <= rad:
						put.call(p + Vector2(xx, yy) * cell, o, dens, false)
			if st > 2 and rng.randf() < 0.1 and guard < 48:   # 毛细分叉
				walkers.append([p, a + rng.randf_range(0.6, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0), L * (1.0 - u) * 0.6, maxf(cell, rad * 0.6), o, false])
		if w[5]:   # 湿边：末端一小段弧（更淡，不成圈）
			for k in 5:
				var aa: float = a + (float(k) - 2.0) * 0.35
				put.call(p + Vector2(cos(aa), sin(aa) * flat) * cell * 2.0, minf(1.0, o0 + 0.95), 0.12, true)
	return _seep_finish(occ, cell, seed, ink, opt)


## 洇墨格 → 半透明墨（浓 0.86 / 中 0.64 / 淡 0.42 / 极淡 0.26 抖点 / 湿边 0.16 抖点），按 ord 排序；三阶段 = 新 / 半干 / 干。
## v6（11-19 用户「现在的墨又看不见了」）：opt.v6 = 芯实边透——浓芯 0.9、中 0.8 接近纯墨，只有洇开的外缘半透（0.5 / 0.26 抖点）透出地砖；
## opt.ldir（朝光方向，屏幕坐标）：沿墨迹轮廓、只在朝光那一侧的边格画 1 格亮青湿光，按轮廓分段断开（每 3 格一段、约一半留），不成圈
static func _seep_finish(occ: Dictionary, cell: float, seed: int, ink: Color, opt := {}) -> Dictionary:
	var v6: bool = bool(opt.get("v6", false))
	var ldir: Vector2 = opt.get("ldir", Vector2.ZERO)
	if v6:
		ink = Color("#030406")
	var keys: Array = occ.keys()
	keys.sort_custom(func(x, y): return float(occ[x][0]) < float(occ[y][0]))
	var als := {}
	for key in keys:
		var e: Array = occ[key]
		var d: float = float(e[1])
		var th: float = BAYER[(key.x & 3) + (key.y & 3) * 4]
		var al: float
		if e[2]:
			al = 0.16 if th < 0.6 else 0.0
		elif v6:
			if d >= 0.8:
				al = 0.9
			elif d >= 0.6:
				al = 0.8
			elif d >= 0.42:
				al = 0.5 if th < 0.85 else 0.36
			else:
				al = 0.26 if th < 0.6 else 0.0
		elif d >= 0.8:
			al = 0.86
		elif d >= 0.6:
			al = 0.64
		elif d >= 0.42:
			al = 0.42 if th < 0.85 else 0.3
		else:
			al = 0.26 if th < 0.6 else 0.0
		if al > 0.0:
			als[key] = al
	var step := Vector2i.ZERO
	if v6 and ldir != Vector2.ZERO:
		var ld: Vector2 = ldir.normalized()
		step = Vector2i(int(sign(ld.x)) if absf(ld.x) > 0.38 else 0, int(sign(ld.y)) if absf(ld.y) > 0.38 else 0)
	var WET := Color("#6bdcf2")
	var q := PackedVector2Array()
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	var c2 := PackedColorArray()
	var ords := PackedFloat32Array()
	for key in keys:
		if not als.has(key):
			continue
		var e: Array = occ[key]
		var al: float = als[key]
		var p0 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		var hh: int = absi((key.x * 73856093) ^ (key.y * 19349663) ^ seed)
		var sheen := false
		if step != Vector2i.ZERO and al >= 0.5 and not als.has(key + step):
			var seg := Vector2i(int(floor(float(key.x) / 3.0)), int(floor(float(key.y) / 3.0)))
			sheen = absi((seg.x * 2654435761) ^ (seg.y * 40503) ^ seed) % 2 == 0
		for i in 6:
			if sheen:
				c0.append(Color(WET, 0.9))
				c1.append(Color(Color("#3a8ca6"), 0.55))
				c2.append(Color(ink, al * 0.32))
			else:
				c0.append(Color(ink, al))
				c1.append(Color(ink, al * 0.62))
				c2.append(Color(ink, al * 0.32) if hh % 3 != 0 else Color(0, 0, 0, 0))
		ords.append(float(e[0]))
	return {"q": q, "c": [c0, c1, c2], "n": q.size() / 6, "ord": ords}


static func _sput(occ: Dictionary, cell: float, p: Vector2, o: float, d: float, wet: bool) -> void:
	var key := Vector2i(int(floor(p.x / cell)), int(floor(p.y / cell)))
	var old = occ.get(key)
	if old == null:
		occ[key] = [o, d, wet]
	elif float(old[1]) < d:
		occ[key] = [minf(o, float(old[0])), d, wet]


## v5 洇墨路径（docs/370 §11）：贴地的笔画（换调圈、束缚圈、剑痕、合龙墨流、终结技池边……）不再是实心笔，而是墨沿路径洇进地面——
## 宽窄随机游走（不重复的纹理，免得像拼接）、偶尔断开一小段（飞白）、两侧零星往外洇出毛细（分叉、越走越淡），部分末端留淡湿边；
## ord = 写到这里的先后（路径方向）+ 毛细晚一点，逐拍画就是一笔洇着写出去。pts 折线（poly 缺省 true）/ 贝塞尔控制点；w 平均宽（世界像素）
static func seep_path(pts: Array, w: float, opt := {}) -> Dictionary:
	var cell: float = float(opt.get("cell", 2.0))
	var seed: int = int(opt.get("seed", 1))
	var flat: float = float(opt.get("flat", 0.55))
	var ink: Color = opt.get("tint", Color("#06080c"))
	var poly: bool = bool(opt.get("poly", true))
	var walk_p: float = float(opt.get("walk", 0.2))
	var lag: float = float(opt.get("lag", 0.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var L := 0.0
	var prev: Vector2 = _path(pts, 0.0, poly)
	for i in 24:
		var pp: Vector2 = _path(pts, float(i + 1) / 24.0, poly)
		L += pp.distance_to(prev)
		prev = pp
	var step: float = maxf(cell, minf(w * 0.3, cell * 2.0))
	var n: int = maxi(2, int(L / step))
	var occ := {}
	var walkers: Array = []
	var wv := 1.0
	var gap := 0
	for i in n + 1:
		var t: float = float(i) / float(n)
		var p: Vector2 = _path(pts, t, poly)
		var tg: Vector2 = (_path(pts, minf(1.0, t + 1.0 / float(n)), poly) - _path(pts, maxf(0.0, t - 1.0 / float(n)), poly)).normalized()
		wv = clampf(wv + rng.randf_range(-0.16, 0.16), 0.5, 1.35)
		var taper: float = (1.15 if t < 0.08 else 1.0) * (1.0 - 0.6 * maxf(0.0, t - 0.78) / 0.22)
		var rad: float = w * 0.5 * wv * taper
		var dm := 1.0
		if gap > 0:
			gap -= 1
			dm = 0.4
		elif t > 0.15 and rng.randf() < 0.025:
			gap = rng.randi_range(2, 4)
		var o: float = t * (1.0 - lag)
		var m: int = int(ceil(rad / cell))
		for yy in range(-m, m + 1):
			for xx in range(-m, m + 1):
				var dd: float = Vector2(xx, yy).length() * cell
				if dd <= rad * (0.82 + 0.3 * rng.randf()):
					_sput(occ, cell, p + Vector2(xx, yy) * cell, o, (0.95 - 0.4 * dd / maxf(1.0, rad)) * dm, false)
		if rng.randf() < walk_p:
			var side: float = 1.0 if rng.randf() < 0.5 else -1.0
			var a: float = tg.angle() + side * PI * 0.5 + rng.randf_range(-0.7, 0.7)
			walkers.append([p, a, rng.randf_range(0.5, 1.5) * w, maxf(cell, rad * 0.55), o + 0.02, rng.randf() < 0.3])
	var guard := 0
	while not walkers.is_empty() and guard < 200:
		guard += 1
		var wk: Array = walkers.pop_back()
		var p2: Vector2 = wk[0]
		var a2: float = wk[1]
		var L2: float = wk[2]
		var wd: float = wk[3]
		var o0: float = wk[4]
		var steps: int = maxi(2, int(L2 / cell))
		for st in steps:
			var u: float = float(st) / float(steps)
			a2 += rng.randf_range(-0.55, 0.55)
			p2 += Vector2(cos(a2), sin(a2) * flat) * cell
			var rr: float = wd * (1.0 - 0.75 * u)
			var mm: int = int(ceil(rr / cell))
			for yy in range(-mm, mm + 1):
				for xx in range(-mm, mm + 1):
					if Vector2(xx, yy).length() * cell <= rr:
						_sput(occ, cell, p2 + Vector2(xx, yy) * cell, minf(1.0, o0 + lag * u), 0.8 - 0.55 * u, false)
			if st > 2 and rng.randf() < 0.08 and guard < 160:
				walkers.append([p2, a2 + rng.randf_range(0.6, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0), L2 * (1.0 - u) * 0.6, maxf(cell, rr * 0.6), o0 + lag * u, false])
		if wk[5]:
			for k in 4:
				var aa: float = a2 + (float(k) - 1.5) * 0.35
				_sput(occ, cell, p2 + Vector2(cos(aa), sin(aa) * flat) * cell * 2.0, minf(1.0, o0 + lag), 0.12, true)
	return _seep_finish(occ, cell, seed, ink, opt)


## v5 光照（docs/370 §11，用户「墨跟场景光照联动」）：p 处受到的光——队长提灯光池（g.lamp_light）、点燃的引航灯标、extra（令自己的提灯等 [位置, 半径, 颜色, 权重]）；
## 返回 Color(光色, a = 强度 0..1)。纯画面：只读灯的位置
const BEACON_LIT := Color(1.0, 0.78, 0.42)
static func light_at(g, p: Vector2, extra: Array = []) -> Color:
	var acc := Color(0, 0, 0, 0)
	var srcs: Array = extra.duplicate()
	var Lm = g.get("lamp_light")
	if Lm != null and Lm.visible and Lm.enabled:
		srcs.append([Lm.global_position + Vector2(0, 20), 64.0 * Lm.texture_scale * 0.7, Lm.color, 1.0])
	var bs = g.get("beacons")
	if bs is Array:
		for b in bs:
			if b.get("lit", false) and not b.get("dead", false):
				srcs.append([b.get("pos", Vector2.ZERO), float(b.get("r", 70.0)) * 2.4, BEACON_LIT, 1.0])
	var tot := 0.0
	for s0 in srcs:
		var d: float = p.distance_to(s0[0])
		var rad: float = maxf(1.0, float(s0[1]))
		if d >= rad:
			continue
		var k: float = pow(1.0 - d / rad, 1.5) * float(s0[3])
		var c: Color = s0[2]
		acc = Color(acc.r + c.r * k, acc.g + c.g * k, acc.b + c.b * k, 0.0)
		tot += k
	if tot <= 0.0:
		return Color(0, 0, 0, 0)
	return Color(acc.r / tot, acc.g / tot, acc.b / tot, minf(1.0, tot))


## 墨色按光照偏：暗处（a≈0）更沉（不透明度 ×1.15、偏冷黑），亮处墨被光透一点（不透明度降到 0.88 倍）并染上一层压暗的光色（暖灯下成赭墨）；
## 只动墨色格（亮青、金不动）
static func lit_cols(cols: PackedColorArray, L: Color) -> PackedColorArray:
	var out: PackedColorArray = cols.duplicate()
	var amt: float = L.a
	var deep: float = 1.0 - amt
	var tgt := Color(L.r * 0.42, L.g * 0.36, L.b * 0.3)
	var cold := Color("#020409")
	var memo := {}   # 一笔里颜色只有几种：按原色查表，每格（6 个顶点同色）只算一次
	for i in range(0, out.size(), 6):
		var c: Color = out[i]
		var res = memo.get(c)
		if res == null:
			if c.a <= 0.0 or c.r + c.g + c.b > 0.6:
				res = c
			else:
				var base: Color = c.lerp(cold, deep * 0.5)
				res = Color(lerpf(base.r, tgt.r, amt * 0.4), lerpf(base.g, tgt.g, amt * 0.4), lerpf(base.b, tgt.b, amt * 0.4), clampf(c.a * (1.0 + 0.15 * deep - 0.12 * amt), 0.0, 1.0))
			memo[c] = res
		if res != c:
			for j in 6:
				out[i + j] = res
	return out


## 整笔按一处光照染好（终结技开招时用：池子不动、光取一次）
static func lit_br(br: Dictionary, L: Color) -> void:
	if br.is_empty():
		return
	br["c"] = [lit_cols(br.c[0], L), lit_cols(br.c[1], L), lit_cols(br.c[2], L)]


## 格子 → 按顺序排好的四边形与三阶段颜色（上沿青 / 下沿墨边；干时退色、成块脱落）
## base（v4）：墨下垫一圈 1–2 格的纸色底晕（不规整：按哈希隔格缺口）；颜色实色，干到第三阶段跟着消失
const BAYER := [0.0, 0.5, 0.125, 0.625, 0.75, 0.25, 0.875, 0.375, 0.1875, 0.6875, 0.0625, 0.5625, 0.9375, 0.4375, 0.8125, 0.3125]
static var wash_on := true
static var halo_on := true   # v5 关：不画规则的两圈水痕（用户「像贴纸外框」）   # v4c 墨晕（11-18 用户「太实了，没有墨的感觉」）：fx_pxplane_ling 按 fx/ling_v4 设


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
	if wash_on and (pal == "ink" or pal == "inkair"):
		return _finish_wash(occ, cell, seed, pal == "inkair")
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
static func _finish_wash(occ: Dictionary, cell: float, seed: int, air := false) -> Dictionary:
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
		if air:   # v5 空中甩墨：半透明（压暗身后的画面），不加水痕
			col = Color(Color("#06080c"), col.a * 0.72)
		vis[key] = [float(e[0]), dens]
		var hh2: int = absi((key.x * 73856093) ^ (key.y * 19349663) ^ seed)
		var d1: Color = _wash(dens * 0.62, key, P)
		var d2: Color = _wash(dens * 0.32, key, P) if hh2 % 3 != 0 else clear
		if air:
			d1 = Color(Color("#06080c"), d1.a * 0.6)
			d2 = Color(Color("#06080c"), d2.a * 0.5)
		var p0 := Vector2(key.x * cell, key.y * cell)
		q.append_array(PackedVector2Array([p0, p0 + Vector2(cell, 0), p0 + Vector2(cell, cell), p0, p0 + Vector2(cell, cell), p0 + Vector2(0, cell)]))
		for i in 6:
			c0.append(col)
			c1.append(d1)
			c2.append(d2)
		ords.append(float(e[0]))
	if not air and halo_on:
		_halo(vis, cell, seed, q, c0, c1, c2, ords)
	return _sorted(q, c0, c1, c2, ords)


## 画前 k（0..1）的一笔，stage = 干的阶段；ci 是合批画布（BatchCanvas）就整批提交，否则逐格画（world 传进来走 tb_quad）
static func draw(ci, br: Dictionary, k: float, stage: int, off := Vector2.ZERO, cols_ov := PackedColorArray()) -> void:
	var n: int = int(br.n)
	if n <= 0 or k <= 0.0:
		return
	var m: int = clampi(int(ceil(float(n) * clampf(k, 0.0, 1.0))), 0, n)
	if m <= 0:
		return
	var cols: PackedColorArray = cols_ov if cols_ov.size() == n * 6 else br.c[clampi(stage, 0, 2)]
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

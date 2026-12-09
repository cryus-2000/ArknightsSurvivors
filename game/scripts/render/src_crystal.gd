extends RefCounted
## 危机合约「源石残留」源石晶簇贴图（12-09 v4b，协调人审：照原作粗块多面体）。
## 参照 PRTS 源石碎片 / 至纯源石 / 活性源石巨像 / 高能源石虫腹部：每块晶体是粗的尖五边形多面体（最长约宽的 2 倍），
## 一条棱把它分成近黑 / 深灰两个大晶面，受光棱边一条冷灰亮边，1 像素黑描边；发光晶缝是横跨晶面的不规则裂纹网，
## 外沿暗橙 → 金 → 芯近黄白（黑:金约 7:3）。
## 按变体 + 生长阶段烘成小贴图（1 像素 = 画面 2 像素，最近邻放大），第一次用到时烘、之后复用：
## body（不透明晶体）、glow（晶缝，芯压成金）、hot（带黄白芯）三张，晶缝绘制时按亮度调制；之后接锚点。只用哈希，不抽随机数

const OUTL := Color(0.02, 0.018, 0.02)
const FACE_A := Color(0.065, 0.058, 0.062)   # 背光大晶面（近黑）
const FACE_B := Color(0.19, 0.185, 0.2)      # 受光大晶面（深灰）
const EDGE_HI := Color(0.5, 0.53, 0.58)      # 受光棱边（冷灰亮边）
const G_OUT := Color(0.55, 0.22, 0.03)       # 晶缝外沿暗橙
const G_MID := Color(0.9, 0.56, 0.12)       # 金
const G_CORE := Color(1.0, 0.84, 0.5)        # 芯（近黄白）

static var _cache := {}


static func h(sd: int, q: int, k: int) -> float:
	return float(((sd * 73856093) ^ ((q + 7) * 19349663) ^ ((k + 3) * 83492791)) & 1023) / 1024.0


## 一块晶体的轮廓（贴图像素坐标）：底两点、两肩、偏一点的尖
static func _poly(bl: Dictionary) -> PackedVector2Array:
	var ax := Vector2.from_angle(float(bl.a))
	var nx := Vector2(-ax.y, ax.x)
	var b: Vector2 = bl.b
	var L: float = bl.L
	var W: float = bl.W
	var tv: float = (h(int(bl.sd), 1, 1) - 0.5) * W * 0.35
	return PackedVector2Array([b + nx * W * 0.42, b + ax * L * 0.62 + nx * W * 0.5, b + ax * L + nx * tv,
		b + ax * L * 0.62 - nx * W * 0.5, b - nx * W * 0.42])


static func _outl(c: Color) -> bool:
	return c.a > 0.5 and c.r < 0.04 and c.g < 0.04 and c.b < 0.04


static func _glow_col(d: float) -> Color:
	if d < 0.15:
		return G_CORE
	if d < 0.75:
		return G_MID
	return G_OUT


## 烘一簇：blocks 按给的顺序从后往前画；ground = 地面裂缝折线（先画，晶体会盖住）
static func _bake(sz: Vector2i, blocks: Array, ground: Array) -> Array:
	var body := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	var glow := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	var rect := Rect2i(Vector2i.ZERO, sz)
	for pl in ground:   # 地面发光裂缝：裂缝上下各压一格黑，任何地面上都读得出
		var pts: PackedVector2Array = pl[0]
		var dc: float = pl[1]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var bb: Vector2 = pts[i + 1]
			var n: int = int(ceil(a.distance_to(bb) * 2.0)) + 1
			for s in n:
				var p := Vector2i(a.lerp(bb, float(s) / float(maxi(n - 1, 1))).floor())
				for o in [Vector2i(0, 1)]:   # 只在裂缝下沿压一格黑（细一档）
					var q: Vector2i = p + o
					if rect.has_point(q) and body.get_pixelv(q).a == 0.0 and glow.get_pixelv(q).a == 0.0:
						body.set_pixelv(q, OUTL)
				if rect.has_point(p):
					body.set_pixelv(p, Color(0, 0, 0, 0))
					glow.set_pixelv(p, _glow_col(dc + 0.3 * float(s) / float(n)))
	for bl in blocks:
		var poly := _poly(bl)
		var ax := Vector2.from_angle(float(bl.a))
		var b: Vector2 = bl.b
		var L: float = bl.L
		var W: float = bl.W
		var sd: int = int(bl.sd)
		var tip: Vector2 = poly[2]
		var rb: Vector2 = b + Vector2(-ax.y, ax.x) * W * (h(sd, 2, 2) - 0.45) * 0.3   # 棱的底端
		var mn := Vector2i(int(floor(minf(minf(poly[0].x, poly[1].x), minf(minf(poly[2].x, poly[3].x), poly[4].x)))) - 1,
			int(floor(minf(minf(poly[0].y, poly[1].y), minf(minf(poly[2].y, poly[3].y), poly[4].y)))) - 1)
		var mx := Vector2i(int(ceil(maxf(maxf(poly[0].x, poly[1].x), maxf(maxf(poly[2].x, poly[3].x), poly[4].x)))) + 1,
			int(ceil(maxf(maxf(poly[0].y, poly[1].y), maxf(maxf(poly[2].y, poly[3].y), poly[4].y)))) + 1)
		var lit_left: bool = ax.x > 0.0   # 光从左上来：晶体朝右倾时左侧晶面受光
		for y in range(mn.y, mx.y + 1):
			for x in range(mn.x, mx.x + 1):
				var q := Vector2i(x, y)
				if not rect.has_point(q):
					continue
				var c := Vector2(x + 0.5, y + 0.5)
				if not Geometry2D.is_point_in_polygon(c, poly):
					continue
				var edge := false
				for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					if not Geometry2D.is_point_in_polygon(c + o, poly):
						edge = true
						break
				var side: float = (tip - rb).cross(c - rb)
				var lit: bool = (side < 0.0) == lit_left
				var col: Color
				if edge:
					col = OUTL
				elif lit:
					# 受光晶面：贴着受光一侧外棱的一格是冷灰亮边
					var near_edge := false
					for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						if not Geometry2D.is_point_in_polygon(c + o * 2.0, poly):
							near_edge = true
							break
					col = EDGE_HI if near_edge and (c - b).dot(ax) > L * 0.25 else FACE_B
				else:
					col = FACE_A
				body.set_pixelv(q, col)
				glow.set_pixelv(q, Color(0, 0, 0, 0))   # 前面的晶体盖住后面的晶缝
		# 晶缝裂纹网：3–4 条从棱上起、横跨晶面走向外沿的折线，带一条分叉；颜色按离晶芯（棱上 35% 处）的距离
		var core: Vector2 = rb.lerp(tip, 0.35)
		var nx := Vector2(-ax.y, ax.x)
		var nc: int = 2 + int(h(sd, 3, 3) * 1.99)
		for k in nc:
			var p: Vector2 = rb.lerp(tip, 0.15 + 0.6 * h(sd, k, 4))
			var dir: Vector2 = (nx * (1.0 if k % 2 == 0 else -1.0) + ax * (h(sd, k, 5) - 0.4) * 0.9).normalized()
			var segs: int = 2
			for sgi in segs:
				var ln: float = W * (0.2 + 0.18 * h(sd, k * 7 + sgi, 6))
				var np: Vector2 = p + dir * ln
				var n: int = int(ceil(ln * 2.0)) + 1
				for s in n:
					var pp: Vector2 = p.lerp(np, float(s) / float(n))
					var qi := Vector2i(pp.floor())
					if not rect.has_point(qi) or _outl(body.get_pixelv(qi)) or not Geometry2D.is_point_in_polygon(pp, poly):
						continue
					glow.set_pixelv(qi, _glow_col(pp.distance_to(core) / maxf(W * 0.75, 1.0)))
				p = np
				dir = dir.rotated((h(sd, k * 5 + sgi, 7) - 0.5) * 1.4)
				if sgi == 0 and k % 2 == 1:   # 分叉
					var bp: Vector2 = p
					var bd: Vector2 = dir.rotated(0.9 if h(sd, k, 8) > 0.5 else -0.9)
					for s in int(W * 0.5):
						var pp: Vector2 = bp + bd * float(s) * 0.5
						var qi := Vector2i(pp.floor())
						if rect.has_point(qi) and not _outl(body.get_pixelv(qi)) and Geometry2D.is_point_in_polygon(pp, poly):
							glow.set_pixelv(qi, _glow_col(pp.distance_to(core) / maxf(W * 0.75, 1.0)))
	# 平时用的晶缝不带黄白芯（芯压成金，免得亮拍发柠檬黄）；hot 保留黄白芯，只给爆裂前最后 0.12 秒
	var cool := glow.duplicate() as Image
	for y in sz.y:
		for x in sz.x:
			if cool.get_pixel(x, y).is_equal_approx(G_CORE):
				cool.set_pixel(x, y, G_MID)
	return [ImageTexture.create_from_image(body), ImageTexture.create_from_image(cool), ImageTexture.create_from_image(glow)]


## 地面残留晶簇：变体 v（0–5）、阶段 st（0–2 = 长出 50 / 75 / 100%）。贴图 40×34，锚点 = 地面中心 (20, 27)
static func pool(v: int, st: int) -> Array:
	var key := "p%d_%d" % [v, st]
	if _cache.has(key):
		return _cache[key]
	var sd: int = 101 + v * 37
	var gk: float = [0.5, 0.75, 1.0][st]
	var n: int = 3 + int(h(sd, 0, 0) * 2.99)
	var blocks: Array = []
	for i in n:
		var off: float = (float(i) / float(n - 1) - 0.5) * 18.0 + (h(sd, i, 1) - 0.5) * 4.0
		var W: float = 7.0 + 4.0 * h(sd, i, 2)
		var tall: float = 1.0 if absf(off) < 5.0 else 0.75
		blocks.append({"b": Vector2(20.0 + off, 27.0 + (h(sd, i, 3) - 0.5) * 4.0), "a": -PI * 0.5 + off * 0.045 + (h(sd, i, 4) - 0.5) * 0.4,
			"W": W, "L": W * (1.4 + 0.6 * h(sd, i, 5)) * tall * gk, "sd": sd + i * 13})
	blocks.sort_custom(func(x, y): return x.b.y < y.b.y)
	# 地面发金光的裂缝：绕各块根部一圈不规则折线（半径锯齿 ±3、断成三段），不是规整的圆环
	var ground: Array = []
	var seg := PackedVector2Array()
	for q in 19:
		var an: float = TAU * float(q) / 18.0
		var rr: float = 1.0 + (h(sd, q, 6) - 0.5) * 0.4
		if q % 6 < 4:   # 每 6 格画 4 格、空 2 格：断成 3 段，间隙约 1/3 圈
			seg.append(Vector2(20.0 + cos(an) * 16.0 * rr, 27.0 + sin(an) * 5.0 * rr + (h(sd, q, 7) - 0.5) * 2.0))
		if q % 6 == 3:
			ground.append([seg, 0.7])
			seg = PackedVector2Array()
	for bl in blocks:
		var b: Vector2 = bl.b
		ground.append([PackedVector2Array([b, b + Vector2((b.x - 20.0) * 0.6, 3.0)]), 0.6])
	_cache[key] = _bake(Vector2i(40, 34), blocks, ground) + [Vector2(20, 27)]
	return _cache[key]


## 精英爆裂预警晶核：变体 v（0–3）、阶段 st（0–3 = 顶出 55 / 70 / 85 / 100%）。贴图 52×52，锚点 = (26, 32)
static func core(v: int, st: int) -> Array:
	var key := "c%d_%d" % [v, st]
	if _cache.has(key):
		return _cache[key]
	var sd: int = 501 + v * 53
	var gk: float = [0.55, 0.7, 0.85, 1.0][st]
	var c := Vector2(26, 32)
	# 本体一块宽短晶块 + 4 块往上扇形顶出的粗晶（最长约宽的 2 倍）+ 1 块斜下的小晶
	var blocks: Array = [{"b": c + Vector2(0, 5), "a": -PI * 0.5 + (h(sd, 0, 9) - 0.5) * 0.3, "W": 15.0, "L": 14.0, "sd": sd}]
	var fan := [-1.0, -0.38, 0.34, 0.95]
	for i in 4:
		var an: float = -PI * 0.5 + fan[i] + (h(sd, i, 9) - 0.5) * 0.25
		var W: float = 9.0 + 3.0 * h(sd, i, 10)
		var d := Vector2.from_angle(an)
		var tall: float = 1.0 if absf(fan[i]) < 0.5 else 0.8
		blocks.append({"b": c - d * W * 0.3, "a": an, "W": W, "L": W * (1.6 + 0.4 * h(sd, i, 11)) * tall * gk, "sd": sd + i * 17})
	var dn: float = PI * 0.5 + (0.9 if h(sd, 5, 12) > 0.5 else -0.9)
	blocks.append({"b": c, "a": dn, "W": 8.0, "L": 11.0 * gk, "sd": sd + 99})
	blocks.sort_custom(func(x, y): return sin(float(x.a)) < sin(float(y.a)))   # 朝上（后方）的先画，朝下的压在前面
	_cache[key] = _bake(Vector2i(52, 52), blocks, []) + [c]
	return _cache[key]


## 爆开飞出的黑金晶块：变体 v（0–5），贴图 20×20，锚点 = 中心
static func chunk(v: int) -> Array:
	var key := "k%d" % v
	if _cache.has(key):
		return _cache[key]
	var sd: int = 901 + v * 29
	var an: float = h(sd, 0, 12) * TAU
	var W: float = 6.0 + 2.0 * h(sd, 0, 13)
	var L: float = W * (1.4 + 0.4 * h(sd, 0, 14))
	var d := Vector2.from_angle(an)
	_cache[key] = _bake(Vector2i(20, 20), [{"b": Vector2(10, 10) - d * L * 0.5, "a": an, "W": W, "L": L, "sd": sd}], []) + [Vector2(10, 10)]
	return _cache[key]

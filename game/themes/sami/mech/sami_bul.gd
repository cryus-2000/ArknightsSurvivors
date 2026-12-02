extends RefCounted
## 萨米 Boss 弹体贴图（用户 11-26 通过样板 v3，docs/401 §19）：白芯 + 原作意象形状 + 「霜气」（外缘棋盘冷白霜点 + 身后雪尘 / 沙尘），
## 不用圆形柔光（那是水月弹型）。运行时按美术像素逐格生成（2×2 超采样落格），有朝向的按 16 向各生成一张，对称的一张；
## 结果缓存，Boss 登场后每帧预生成 2 张，缺图当帧补。只画面：不碰判定、不取玩法随机数（尘点位置按种子哈希）。

const Bal = preload("res://scripts/core/balance.gd")
const SS := 2
const FROST := Color8(232, 244, 255)
const SNOW := [Color8(240, 248, 255), Color8(214, 232, 248), Color8(255, 255, 255)]
const SAND := [Color8(196, 164, 110), Color8(160, 124, 76), Color8(222, 196, 146)]

## 5 阶色带：白 → 淡 → 亮 → 主 → 深（深 = 本色暗一档，不是黑）
static func _ramp(main: Color, deep: Color, light: Color) -> Array:
	return [Color.WHITE, Color.WHITE.lerp(light, 0.55), light, main, deep]

var RAMP := {
	"blade": _ramp(Color8(150, 18, 24), Color8(82, 6, 12), Color8(235, 70, 60)),
	"will": _ramp(Color8(64, 150, 206), Color8(24, 84, 142), Color8(150, 214, 242)),   # 冰棱比样板深一档（用户 11-26：亮雪地上更跳）
	"lead": _ramp(Color8(28, 132, 104), Color8(10, 78, 60), Color8(104, 208, 170)),
	"cresson": _ramp(Color8(176, 120, 236), Color8(104, 60, 166), Color8(226, 196, 255)),
	"khan": _ramp(Color8(196, 40, 30), Color8(110, 14, 10), Color8(250, 120, 92)),
	"lion": _ramp(Color8(244, 172, 36), Color8(164, 98, 12), Color8(255, 230, 124)),
	"lead_k": [Color.WHITE, Color8(232, 238, 246), Color8(176, 186, 198), Color8(128, 26, 30), Color8(40, 12, 16)],   # 11-30 木裂刃片：冷白受光 / 暗红 / 黑红背光（原淡粉白叶形弹环）
	"will_ice": [Color.WHITE, Color8(214, 236, 252), Color8(170, 210, 244), Color8(84, 140, 210), Color8(36, 58, 140)],   # 11-30 意志碎冰：冰白 / 中蓝 / 深靛
	"shaman": _ramp(Color8(150, 172, 250), Color8(64, 86, 196), Color8(214, 226, 255)),   # 11-28 冰屑：冰白 + 浅靛
	"vine": _ramp(Color8(96, 62, 38), Color8(54, 34, 22), Color8(142, 100, 64)),           # 11-28 土块：深褐 + 浅褐
}
## 敌人种类 → [配色, 形状, 是否对称, 尘]
const KIND := {
	"blade": ["blade", "crescent", false, "smoke"], "wanderer": ["blade", "crescent", false, "smoke"],
	"will": ["will_ice", "shard", false, "snow"], "lead": ["lead_k", "shard", false, "snow"], "cresson": ["cresson", "petal", false, "snow"],
	"khan": ["khan", "lance", false, "sand"], "lion": ["lion", "sun", true, "sand"],
	"shaman": ["shaman", "shard", false, "snow"], "shaman2": ["shaman", "shard", false, "snow"],   # 11-28：水滴形 → 不规则棱角碎冰
	"vine": ["vine", "clod", false, "snow"], "vine2": ["vine", "clod", false, "snow"],             # 11-28：绿叶片 → 棱角土块
}

var cache := {}
var queue: Array = []
var _bud: ImageTexture
var _bud_sil: ImageTexture


func has_type(t: String) -> bool:
	return KIND.has(t)


## Boss 登场时登记：把这只的两档尺寸 × 16 向排进预生成队列
func warm(t: String) -> void:
	if not KIND.has(t):
		return
	var k: Array = KIND[t]
	for sz in ([22, 32] if k[1] == "crescent" else [24, 19]):
		for d in (1 if k[2] else 16):
			var key := "%s|%d|%d" % [t, sz, d]
			if not cache.has(key) and not queue.has(key):
				queue.append(key)


func tick() -> void:
	for i in 2:
		if queue.is_empty():
			return
		var key: String = queue.pop_front()
		if not cache.has(key):
			var p := key.split("|")
			cache[key] = _make(p[0], int(p[1]), int(p[2]))


## 取贴图：t = 敌人种类，sz = 美术像素尺寸，ang = 飞行方向
func tex(t: String, sz: int, ang: float) -> ImageTexture:
	var k: Array = KIND[t]
	var d: int = 0 if k[2] else int(posmod(roundi(ang / (TAU / 16.0)), 16))
	var key := "%s|%d|%d" % [t, sz, d]
	var tx = cache.get(key)
	if tx == null:
		tx = _make(t, sz, d)
		cache[key] = tx
	return tx


# ---- 形状：返回 t（0 = 白芯 → 1 = 外沿；< 0 = 外面）
func _shape(kind: String, sz: float, u: float, v: float) -> float:
	match kind:
		"crescent":
			var L: float = sz
			var R1: float = L * 0.62
			var d1: float = Vector2(u + R1 * 0.45, v).length()
			var d2: float = Vector2(u + R1 * 0.45 + L * 0.3, v).length()
			if d1 <= R1 and d2 >= R1 * 0.92 and absf(v) <= L * 0.5:
				var eo: float = R1 - d1
				var ei: float = d2 - R1 * 0.92
				if eo < 1.1: return 0.0
				if eo < 2.0: return 0.55
				if ei < 1.0: return 0.95
				return 0.75
			return -1.0
		"snow":
			var R: float = sz * 0.5
			var r: float = Vector2(u, v).length()
			if r < R * 0.22:
				return 0.1 * r / (R * 0.22)
			if r > R:
				return -1.0
			var a: float = atan2(v, u)
			var step: float = TAU / 6.0
			var da: float = a - roundf(a / step) * step
			var perp: float = absf(r * sin(da))
			var along: float = r * cos(da)
			var hw: float = maxf(1.1, R * 0.13) * (1.0 - 0.45 * along / R)
			if perp <= hw and along > 0.0:
				return (0.25 + 0.75 * perp / hw) if along > R * 0.35 else 0.35 * perp / hw
			if sz >= 22.0 and along > R * 0.45 and along < R * 0.8:
				var bx: float = along - R * 0.55
				if absf(perp - absf(bx) * 0.9) < 0.9 and perp < R * 0.28:
					return 0.8
			if r < R * 0.36:
				return 0.6
			return -1.0
		"lance":
			var L2: float = sz
			var W2: float = sz * 0.42
			var t2: float = (u / (L2 * 0.6) if u >= 0.0 else -u / (L2 * 0.4)) + absf(v) / (W2 * 0.5)
			if t2 <= 1.0:
				if absf(v) < W2 * 0.12 and u > -L2 * 0.25 and u < L2 * 0.45:
					return 0.0
				return 0.3 + 0.7 * t2
			var bu: float = u + L2 * 0.18
			if bu > -L2 * 0.14 and bu < 0.0 and absf(v) > W2 * 0.35 and absf(v) < W2 * 0.5 + (-bu) * 0.3:
				return 0.9
			return -1.0
		"sun":
			var R3: float = sz * 0.5
			var rays: int = 8 if sz >= 22.0 else 4
			var r3: float = Vector2(u, v).length()
			var rc: float = R3 * 0.45
			if r3 <= rc:
				return 0.85 * r3 / rc
			if r3 > R3:
				return -1.0
			var a3: float = atan2(v, u)
			var st3: float = TAU / float(rays)
			var da3: float = absf(a3 - roundf(a3 / st3) * st3)
			if da3 <= (1.0 - (r3 - rc) / (R3 - rc)) * 0.28:
				return 0.55 + 0.4 * (r3 - rc) / (R3 - rc)
			if r3 <= rc + 1.0:
				return 0.95
			return -1.0
		"leaf", "petal":
			var hl: float = sz * 0.5
			var W4: float = sz * 0.54
			if absf(u) >= hl:
				return -1.0
			var wmax: float = W4 * 0.5 * (1.0 - pow(u / hl, 2.0)) * (1.0 + 0.15 * u / hl)
			if absf(v) > wmax:
				return -1.0
			if absf(v) < 0.8 and absf(u) < hl * 0.8:
				return 0.0
			var t4: float = absf(v) / maxf(0.4, wmax)
			if kind == "petal" and v > 0.0 and t4 > 0.62:
				return 0.45 if t4 < 0.85 else 0.95   # 一侧卷边：亮一条
			return 0.3 + 0.7 * t4
		"cone":
			var L5: float = sz
			var W5: float = sz * 0.54
			if u > L5 * 0.5 or u < -L5 * 0.5:
				return -1.0
			if u < -L5 * 0.2:
				var d5: float = Vector2(u + L5 * 0.2, v).length()
				if d5 > W5 * 0.5:
					return -1.0
				if absf(v) < 1.2 and d5 < W5 * 0.35:
					return 0.0
				return 0.3 + 0.7 * d5 / (W5 * 0.5)
			var wm5: float = W5 * 0.5 * (1.0 - (u + L5 * 0.2) / (L5 * 0.7))
			if absf(v) > wm5:
				return -1.0
			if absf(v) < 1.0:
				return 0.0
			return 0.3 + 0.7 * absf(v) / maxf(0.5, wm5)
		"shard":
			# 碎冰（11-30 协调人：极坐标插值的五边形放大后被抹圆，1× 下像淡紫圆蛋 / 叶片）→ 硬折角不规则五边形，真直边（同 clod 按边半平面判定）：
			# 尖角朝飞行方向，两条长直边夹出尖；上两面冰白受光、左面 / 右下面中蓝、左下背光深靛，三档分明，无白芯；外沿深色描边全包（_make）
			var vs7: Array = [Vector2(0.56, 0.0), Vector2(0.02, -0.3), Vector2(-0.44, -0.16), Vector2(-0.36, 0.22), Vector2(0.08, 0.27)]
			var p7 := Vector2(u, v) / float(sz)
			var face7 := -1
			var best7 := -INF
			for e7 in 5:
				var b0: Vector2 = vs7[e7]
				var b1: Vector2 = vs7[(e7 + 1) % 5]
				var ed7: Vector2 = b1 - b0
				if ed7.x * (p7.y - b0.y) - ed7.y * (p7.x - b0.x) > 0.0:
					return -1.0
				var dd7: float = p7.dot(((b0 + b1) * 0.5).normalized())
				if dd7 > best7:
					best7 = dd7
					face7 = e7
			return [0.1, 0.1, 0.75, 0.95, 0.75][face7]
		"clod":
			# 棱角土块（协调人 11-28：1× 下仍像圆蛋）：压扁的不规则凸五边形，真直边（按边做半平面判定，不按极坐标插值），
			# 上两面浅褐（受光）、下三面深褐，无白芯
			var vs8: Array = [Vector2(0.52, 0.02), Vector2(0.18, -0.26), Vector2(-0.4, -0.2), Vector2(-0.5, 0.12), Vector2(0.06, 0.28)]
			var p8 := Vector2(u, v) / float(sz)
			var face := -1
			var best := -INF
			for e8 in 5:
				var a0: Vector2 = vs8[e8]
				var a1: Vector2 = vs8[(e8 + 1) % 5]
				var ed: Vector2 = a1 - a0
				var cr: float = ed.x * (p8.y - a0.y) - ed.y * (p8.x - a0.x)
				if cr > 0.0:
					return -1.0   # 在这条边外面
				var mid: Vector2 = (a0 + a1) * 0.5
				var dd: float = p8.dot(mid.normalized())
				if dd > best:
					best = dd
					face = e8
			return [0.92, 0.6, 0.6, 0.78, 0.92][face]
		"pod":
			var hl6: float = sz * 0.5
			var W6: float = sz * 0.54
			if absf(u) >= hl6:
				return -1.0
			var wm6: float = W6 * 0.5 * pow(sin(PI * (u / hl6 + 1.0) * 0.5), 0.7)
			if absf(v) > wm6:
				return -1.0
			if absf(v) < 0.9 and absf(u) < hl6 * 0.75:
				return 0.0
			return 0.3 + 0.7 * absf(v) / maxf(0.4, wm6)
	return -1.0


func _band(rp: Array, t: float):
	if t < 0.0 or t > 1.0:
		return null
	if t < 0.3: return rp[0]
	if t < 0.48: return rp[1]
	if t < 0.66: return rp[2]
	if t < 0.84: return rp[3]
	return rp[4]


func _make(t: String, sz: int, d: int) -> ImageTexture:
	var k: Array = KIND[t]
	var rp: Array = RAMP[k[0]]
	var kind: String = k[1]
	var ang: float = TAU * float(d) / 16.0
	var S: int = int(float(sz) * 2.2) + 8
	S += S % 2
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var mask := PackedByteArray()
	mask.resize(S * S)
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	var half: float = float(S) * 0.5
	for j in S:
		for i in S:
			var votes := {}
			var cnt := 0
			for sy in SS:
				for sx in SS:
					var x: float = float(i) - half + (float(sx) + 0.5) / float(SS)
					var y: float = float(j) - half + (float(sy) + 0.5) / float(SS)
					var u: float = x * ca + y * sa
					var v: float = -x * sa + y * ca
					var c = _band(rp, _shape(kind, float(sz), u, v))
					if c == null:
						continue
					votes[c] = int(votes.get(c, 0)) + 1
					cnt += 1
			if cnt * 2 >= SS * SS:
				var best = null
				var bn := -1
				for c2 in votes:
					if int(votes[c2]) > bn:
						bn = int(votes[c2])
						best = c2
				img.set_pixel(i, j, best)
				mask[j * S + i] = 1
	# 碎冰 / 土块：实心不透明、外沿 1 格本色最深一档描边，不加霜点和尘（霜点让碎块读成半透明白椭圆）
	if kind == "shard" or kind == "clod":
		var oc: Color = Color(rp[4]).darkened(0.35)
		for j in S:
			for i in S:
				if mask[j * S + i] == 1:
					continue
				for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var xx: int = i + dd.x
					var yy: int = j + dd.y
					if xx >= 0 and yy >= 0 and xx < S and yy < S and mask[yy * S + xx] == 1:
						img.set_pixel(i, j, oc)
						break
		return ImageTexture.create_from_image(img)
	# 霜点：外缘 1 格棋盘抖动、2 格稀疏
	var mark: bool = Bal.v("render/enemy_mark", 1.0) > 0.0
	var mark_c: Color = Color(rp[4]).darkened(0.6)
	mark_c.a = 0.95
	for j in S:
		for i in S:
			if mask[j * S + i] == 1:
				continue
			var n1 := false
			var n2 := false
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var xx: int = i + dx
					var yy: int = j + dy
					if xx < 0 or yy < 0 or xx >= S or yy >= S or mask[yy * S + xx] == 0:
						continue
					if absi(dx) <= 1 and absi(dy) <= 1:
						n1 = true
					else:
						n2 = true
			if mark:
				# 敌方标记（docs/430）：紧贴弹体 1 格深色外描边（同碎冰的本色最深一档再压暗），霜点挪到外面第二圈
				if n1:
					img.set_pixel(i, j, mark_c)
				elif n2 and (i + j) % 2 == 0:
					img.set_pixel(i, j, Color(FROST, 0.7))
			elif n1 and (i + j) % 2 == 0:
				img.set_pixel(i, j, Color(FROST, 0.86))
			elif n2 and not n1 and (i + j) % 4 == 0:
				img.set_pixel(i, j, Color(FROST, 0.55))
	# 身后：国度两团黑烟；3–4 粒飘散雪尘 / 沙尘（位置按种子哈希定）
	var bx: float = -ca
	var by: float = -sa
	if k[3] == "smoke":
		for blob in [[0.55, 0.2, 0.6], [0.8, 0.15, 0.4]]:
			var cx: float = half + bx * float(sz) * float(blob[0])
			var cy: float = half + by * float(sz) * float(blob[0])
			var rr: float = float(sz) * float(blob[1])
			for j in S:
				for i in S:
					if mask[j * S + i] == 0 and Vector2(float(i) + 0.5 - cx, float(j) + 0.5 - cy).length() < rr and img.get_pixel(i, j).a < 0.8:
						img.set_pixel(i, j, Color(0.11, 0.07, 0.1, float(blob[2])))
	var pal: Array = SAND if k[3] == "sand" else SNOW
	for n in 4:
		var hj: int = absi(hash(Vector2i(sz * 31 + d, n)))
		var dist: float = float(sz) * (0.55 + 0.22 * float(n)) + float(hj % 3) - 1.0
		var off: float = (float((hj >> 3) % 100) / 100.0 - 0.5) * float(sz) * 0.5
		var x2: int = int(half + bx * dist - by * off)
		var y2: int = int(half + by * dist + bx * off)
		if x2 >= 0 and y2 >= 0 and x2 < S and y2 < S and mask[y2 * S + x2] == 0:
			img.set_pixel(x2, y2, Color(pal[n % 3], 0.9 - 0.18 * float(n)))
			if n == 0 and x2 + 1 < S:
				img.set_pixel(x2 + 1, y2, Color(pal[0], 0.7))
	return ImageTexture.create_from_image(img)


## 克雷松稳定设施：晶簇花苞（三枚淡紫晶瓣合拢 + 白芯 + 暗石底座 + 霜点），34×44 美术像素，原点在底座中心
func bud() -> ImageTexture:
	if _bud != null:
		return _bud
	var rp: Array = RAMP.cresson
	var img := Image.create(34, 44, false, Image.FORMAT_RGBA8)
	var polys := [
		[[Vector2(5, 41), Vector2(9, 36), Vector2(25, 36), Vector2(29, 41)], Color8(58, 54, 72)],
		[[Vector2(9, 36), Vector2(12, 34), Vector2(22, 34), Vector2(25, 36)], Color8(96, 92, 116)],
		[[Vector2(17, 34), Vector2(8, 22), Vector2(12, 10), Vector2(17, 4)], rp[4]],
		[[Vector2(17, 34), Vector2(26, 22), Vector2(22, 10), Vector2(17, 4)], rp[2]],
		[[Vector2(17, 33), Vector2(13, 20), Vector2(17, 8), Vector2(21, 20)], rp[1]],
		[[Vector2(17, 26), Vector2(15, 18), Vector2(17, 12), Vector2(19, 18)], Color.WHITE],
		[[Vector2(8, 22), Vector2(3, 18), Vector2(6, 12), Vector2(12, 16)], rp[3]],
		[[Vector2(26, 22), Vector2(31, 18), Vector2(28, 12), Vector2(22, 16)], rp[2]],
	]
	for j in 44:
		for i in 34:
			var q := Vector2(float(i) + 0.5, float(j) + 0.5)
			for pp in polys:
				if Geometry2D.is_point_in_polygon(q, PackedVector2Array(pp[0])):
					img.set_pixel(i, j, pp[1])
	var img2: Image = img.duplicate()
	for j in 34:
		for i in 34:
			if img.get_pixel(i, j).a > 0.0 or (i + j) % 2 != 0:
				continue
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx: int = clampi(i + dx, 0, 33)
					var yy: int = clampi(j + dy, 0, 43)
					if img.get_pixel(xx, yy).a > 0.99:
						img2.set_pixel(i, j, Color(FROST, 0.8))
	_bud = ImageTexture.create_from_image(img2)
	return _bud


## 花苞白剪影（金色描边垫底用：染成金色、放大一圈画在花苞下面）
func bud_sil() -> ImageTexture:
	if _bud_sil != null:
		return _bud_sil
	var img: Image = bud().get_image()
	for j in img.get_height():
		for i in img.get_width():
			if img.get_pixel(i, j).a > 0.9:
				img.set_pixel(i, j, Color.WHITE)
			else:
				img.set_pixel(i, j, Color(0, 0, 0, 0))
	_bud_sil = ImageTexture.create_from_image(img)
	return _bud_sil

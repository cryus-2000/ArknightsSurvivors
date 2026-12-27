extends RefCounted
## 双王落下来的东西铺满整个预警范围（用户 12-25「Boss 的特效范围和预警范围要对的上」；旋钮跟 boss/twin_canon，docs/448 §10.11）。
## 征服 / 敕令的圈宽 480、决胜那两下宽 880，原来落下来只有圈心一根 44 px 的光柱、几道细雷，四周空着。现在三层都铺到判定那圈椭圆的边：
##   天上    雷和光柱劈下来，正中那道最粗；
##   炸起来  哈兰每道雷脚下炸起一团黑烟，正中的最大，圈边上再补几处；路加一整道沙墙从光柱底下炸开，滚到圈边才塌；
##   地面    哈兰一片焦土、路加一片被照亮的金沙；雷和光柱落脚的那几处还烧着，先凉、再从边上碎没。
## 判定是一条道、一个扇形、半个沙漏的几招也一样（rows）：鞭子抽直、往回抽，友伴一路犁过去，一团接一团跟着它们走；过去与未来、沙漏的沙墙从尖上一直推到头。
## 都不出尖：地上顶出一丛尖的，别的 Boss 用得太多了（用户 12-26「你特别喜欢用尖刺，这个我觉得也导致重复度过高」）。
## 只画：不动判定、预警时长、伤害，也不抽 g.rng。图 fx/twin/land.png（tools/sami_twin_land_gen.py，1 纹素 = 2 世界像素），格子表和那边一起改。
## 每种半径的排法只算一次存着，每帧按时间截一段、一层一次交出去。

const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const Warn = preload("res://themes/sami/mech/twin_warn.gd")

const PX := 2.0

const SIZE := Vector2(672, 888)

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"k_x": [0, 0, 96, 92, 7],
	"k_l": [0, 92, 60, 76, 6],
	"k_l2": [0, 168, 60, 76, 6],
	"k_m": [0, 244, 44, 56, 12],
	"k_s": [216, 300, 30, 38, 12],
	"r_t": [360, 92, 20, 28, 12],
	"r_s": [480, 648, 30, 38, 6],
	"r_s2": [480, 686, 30, 38, 6],
	"l_b": [0, 496, 56, 44, 12],
	"l_c": [0, 540, 36, 32, 18],
	"l_a": [0, 648, 80, 60, 6],
	"l_a2": [0, 708, 80, 60, 6],
	"s_b": [0, 572, 56, 44, 12],
	"s_c": [0, 616, 36, 32, 18],
	"s_a": [0, 768, 80, 60, 6],
	"s_a2": [0, 828, 80, 60, 6],
	"s_t": [360, 120, 24, 22, 12],
	"k_pit": [0, 412, 44, 30, 12],
	"l_pit": [0, 442, 44, 30, 12],
	"k_hot": [216, 372, 36, 24, 12],
	"l_hot": [0, 472, 36, 24, 12],
	"bolt": [0, 300, 72, 112, 3],
	"flare": [216, 338, 96, 34, 3],
	"k_dab": [360, 142, 22, 15, 12],
	"s_dab": [216, 396, 22, 15, 12],
	"k_ember": [360, 232, 18, 12, 12],
}

const FOOT := 5.0                                         # 炸起来的一团，脚离格子底边几个纹素

const GO := 0.1                                           # 从圆心炸到圈边多久（秒）

const RISE_T := [0.035, 0.085, 0.165, 0.27, 0.39, 0.5]    # 一团六格各到几秒

const BIG_T := [0.035, 0.085, 0.17, 0.3, 0.43, 0.55, 0.66]   # 正中最大那团七格

const HOT_T := [0.07, 0.14, 0.22, 0.3]                    # 烧着的一块四格各到几秒（从它自己着起来算）

const PIT_AGE := 0.06                                     # 焦土 / 金沙碎没的四格，一格多久

const PIT_END := [0.42, 0.8]                              # 最早、最晚的一块几时没掉

const BEAM_T := [0.06, 0.13, 0.21, 0.3, 0.4]              # 粗光柱越来越细，五档各到几秒

const THIN_T := [0.07, 0.15, 0.25, 0.35]                  # 细光柱四档

const BEAM_I := [0, 1, 2, 4, 6]                           # 各档用 twin_canon.SHAFT 里哪一条

const THIN_I := [3, 4, 5, 6]

const PACE := [1.55, 1.2, 1.7, 1.3, 1.45, 1.1]            # 正中以外的光柱各快几成收掉：七根一起变细，最后就是七条一样的细线

const FLARE_T := [0.07, 0.16, 0.26]

const GLOW := Color(1.3, 1.3, 1.3)                        # 自己发亮的：抵掉场地压暗

const HOTK := Color(1.12, 1.08, 1.04)                     # 地上烧着的：面积大，提一点就够，再亮就是一地白

const READY := [["khan", 240.0], ["lion", 240.0], ["khan", 440.0], ["lion", 440.0]]   # 征服 / 敕令（twin.gd ULT_R）、决胜那两下

const FANS := [["cone", 660.0, TAU / 24.0], ["tri", 460.0, 230.0]]                    # 过去与未来、沙漏

var g

var tx: Texture2D

var forms := {}            # "khan240" → {pit, hot, up, sky}

var lands: Array = []      # 砸下来的：[谁, 圆心, 半径, 几时]

var strikes: Array = []    # 天上下来的：[谁, 落点, 几时, 种子, 粗不粗, 画在单位底下, 光柱收得多快]

var todo := READY.size() + FANS.size()

var rows: Array = []       # 不是大圈的几招：{who, t0, end 几秒演完, ups 一团团, dabs 窄道地上的小块, fan 扇形地上那层薄沙, c 原点, a 朝向, cut 打住的 t}

var tracks := {}           # 瞬身沙痕：几时平掉（twin.gd 的 until）→ rows 里那一条

var lanes_t := 0.0         # lanes 上一次画的 g.t

var jobs: Array = []       # 扇形预警一亮就排上，一帧算一块：四块一起落下那一刻现算会卡一下

var ready := {}            # 算好了还没落下的：键 → 一团团

var uvs := {}              # 格子 → 各样子、正反各一份贴图坐标

var _idx := PackedInt32Array()   # 一串方块的序号，用多少截多少


func _init(game) -> void:
	g = game


func sheet() -> Texture2D:
	if tx == null:
		tx = load("res://themes/sami/fx/twin/land.png")
	return tx


## 开打头一秒一帧算一种（twin_canon.ground 每帧叫），省得砸下来那一帧现算
func prep() -> void:
	todo -= 1
	sheet()
	if todo < READY.size():
		form(READY[todo][0], READY[todo][1])
	else:
		var z: Array = FANS[todo - READY.size()]
		_fan_floor(z[0], z[1], z[2])


static func _h(a: int, b: int) -> int:
	return absi(hash(Vector2i(a, b)))


## 平滑的杂凑，0–1：挨着的地方差不多，隔 z 远就不相干。没掉的先后按它走：从好几处破开、越破越大，不是一行一行、也不是一块一块地碎
static func _soft(p: Vector2, z: float, sd: int) -> float:
	var q: Vector2 = p / z + Vector2(500, 500)
	var i := Vector2i(q)
	var f: Vector2 = q - Vector2(i)
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var v := func(x: int, y: int): return float(_h(sd + (i.x + x) * 57, i.y + y) % 101) / 100.0
	return lerpf(lerpf(v.call(0, 0), v.call(1, 0), f.x), lerpf(v.call(0, 1), v.call(1, 1), f.x), f.y)


## 在椭圆里铺满一层：先沿圈边排一圈，再填里头；每块 [放哪, 离圆心几成, 杂凑]。sx / sy = 隔多远一块，m = 一块的半宽半高（边上那圈往里收这么多，正好压到判定边）
func _spread(r: float, sx: float, sy: float, m: Vector2, sd: int) -> Array:
	var gy: float = g.combat.GROUND_Y
	var R := Vector2(r - m.x, r * gy - m.y)
	var o: Array = []
	var n: int = int(TAU * r * 0.86 / sx)
	for i in n:
		var h: int = _h(sd, i)
		var a: float = TAU * (float(i) + 0.5 * float(h % 97) / 97.0) / float(n)
		o.append([Vector2(cos(a), sin(a)) * (R - m * 0.16 * float((h >> 7) % 5) / 4.0), 1.0, h])
	var ny: int = int(R.y / sy) + 1
	var nx: int = int(R.x / sx) + 1
	for iy in range(-ny, ny + 1):
		for ix in range(-nx, nx + 1):
			var h: int = _h(sd + 101 + ix * 31, iy)
			var p := Vector2((float(ix) + 0.5 * float(iy & 1) + 0.8 * (float(h % 97) / 96.0 - 0.5)) * sx, (float(iy) + 0.9 * (float((h >> 7) % 89) / 88.0 - 0.5)) * sy)
			var d: float = (p / R).length()
			if d < 1.0 - 0.45 * sx / r:
				o.append([p, d, h])
	return o


## 把一层排成一张网：顶点一份，四格各一份贴图坐标；on = 几时出来（小的在前），off = 几时没掉（另一份序号按这个排）
func _layer(cell: String, l: Array, on: Callable, off := Callable()) -> Dictionary:
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3]) * PX
	for q in l:
		q.append(on.call(q))
		q.append(off.call(q) if off.is_valid() else 0.0)
	l.sort_custom(func(a, b): return a[3] < b[3])
	var pts := PackedVector2Array()
	var idx := PackedInt32Array()
	var key := PackedFloat32Array()
	var uv: Array = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for q in l:
		var h: int = q[2]
		var tl: Vector2 = ((q[0] - sz * 0.5) / PX).round() * PX
		var b: int = pts.size()
		pts.append_array([tl, tl + Vector2(sz.x, 0), tl + sz, tl + Vector2(0, sz.y)])
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		key.append(q[3])
		for s in 4:
			var r := Rect2((Vector2(c[0] + c[2] * ((h >> 9) % 3 * 4 + s), c[1])) / SIZE, Vector2(c[2], c[3]) / SIZE)
			var x0: float = r.position.x if h & 1 else r.end.x
			var x1: float = r.end.x if h & 1 else r.position.x
			var y0: float = r.position.y if h & 2 else r.end.y
			var y1: float = r.end.y if h & 2 else r.position.y
			uv[s].append_array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	var o := {"pts": pts, "uv": uv, "idx": idx, "key": key}
	if off.is_valid():
		var ord: Array = range(l.size())
		ord.sort_custom(func(a, b): return l[a][4] < l[b][4])
		var i2 := PackedInt32Array()
		var k2 := PackedFloat32Array()
		for i in ord:
			i2.append_array(idx.slice(i * 6, i * 6 + 6))
			k2.append(l[i][4])
		o["idx2"] = i2
		o["key2"] = k2
	return o


## 炸起来的一团：脚下在 p，t 秒时冒出来，k = 演多慢。v = 边炸边往外走多远：go 秒走完（0 = 一直走到散），越走越慢，pw 越大头里越冲；往左走的翻个面
func _up(cell: String, p: Vector2, t: float, h: int, k := 0.9, v := Vector2.ZERO, pw := 2.0, go := 0.0) -> Dictionary:
	p = (p / PX).round() * PX
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3]) * PX
	var T: Array = BIG_T if cell == "k_x" else RISE_T
	if absf(v.x) > 3.0:
		h = (h & ~4) | (4 if v.x < 0.0 else 0)
	return {"p": p + v, "w": float(c[2]), "t": t, "k": k, "T": T, "q": _box(p - Vector2(sz.x * 0.5, sz.y - FOOT * PX), sz), "uv": _uv(cell, T.size(), h),
		"v": v, "pw": pw, "go": go if go > 0.0 else float(T[-1]) * k, "glow": cell[0] != "s"}


static func _box(tl: Vector2, sz: Vector2) -> PackedVector2Array:
	return PackedVector2Array([tl, tl + Vector2(sz.x, 0), tl + sz, tl + Vector2(0, sz.y)])


## 一个格子 n 格一套的贴图坐标：h 定哪个样子、翻不翻
func _uv(cell: String, n: int, h: int) -> Array:
	var c: Array = CELLS[cell]
	var v: int = (h >> 3) % (int(c[4]) / n)
	var k: int = v * 2 + ((h >> 2) & 1)
	if not uvs.has(cell):
		uvs[cell] = {}
	var d: Dictionary = uvs[cell]
	if not d.has(k):
		var o: Array = []
		for f in n:
			var q := Rect2(Vector2(c[0] + c[2] * (v * n + f), c[1]) / SIZE, Vector2(c[2], c[3]) / SIZE)
			var x0: float = q.end.x if k & 1 else q.position.x
			var x1: float = q.position.x if k & 1 else q.end.x
			o.append(PackedVector2Array([Vector2(x0, q.position.y), Vector2(x1, q.position.y), Vector2(x1, q.end.y), Vector2(x0, q.end.y)]))
		d[k] = o
	return d[k]


func form(who: String, r: float) -> Dictionary:
	var nm: String = who + str(int(r))
	if forms.has(nm):
		return forms[nm]
	var gy: float = g.combat.GROUND_Y
	var md: String = "k" if who == "khan" else "l"
	var sd: int = int(r) + (0 if who == "khan" else 7)
	var o := {}
	# 地面
	o["pit"] = _layer(md + "_pit", _spread(r, 44.0, 28.0, Vector2(37, 24), sd), func(q): return GO * float(q[1]) + 0.02 * float(int(q[2]) >> 11 & 7) / 7.0,
		func(q): return PIT_END[0] + (PIT_END[1] - PIT_END[0]) * clampf(1.25 * _soft(q[0], 74.0, sd) - 0.1 + 0.12 * float((int(q[2]) >> 14) % 83) / 82.0, 0.0, 1.0))
	# 天上下来的落在哪、比圆心晚几秒、粗不粗
	var big: bool = r > 300.0
	var sky: Array = [[Vector2.ZERO, 0.0, true]]
	for z in SKY[who + ("440" if big else "240")]:
		sky.append([(Vector2(z[0], z[1] * gy) * r / PX).round() * PX, GO * Vector2(z[0], z[1]).length(), z[2]])
	o["sky"] = sky
	# 还烧着的：只在落脚那几处连成一洼洼，离得远的零星几块；撒得匀就像落了一地叶子
	var hots: Array = _spread(r - 10.0, 42.0, 27.0, Vector2(30, 19), sd + 3).filter(func(q):
		var near := INF
		for z in sky:
			near = minf(near, (((q[0] as Vector2) - z[0]) * Vector2(1.0, 1.4)).length() / (190.0 if z[2] and big else 105.0))
		return float(q[1]) < 0.95 and _soft(q[0], 78.0, sd + 9) > (0.3 + 0.45 * near if near < 1.0 else 0.86))
	o["hot"] = _layer(md + "_hot", hots, func(q): return GO * float(q[1]) + 0.12 * pow(float((int(q[2]) >> 11) % 89) / 88.0, 2.0))
	var ups: Array = _blasts(r, sky, sd) if who == "khan" else _wall(r, sd)
	ups.sort_custom(func(a, b): return a.p.y < b.p.y)
	o["up"] = ups
	forms[nm] = o
	return o


## 天上那几道落在哪：正中一道最粗，其余 [往右几成, 往下几成, 粗不粗]——左右错得开（竖着的，叠在一起就是一根），前后参差
const SKY := {
	"khan240": [[-0.74, 0.18, false], [-0.36, -0.6, false], [0.33, 0.62, false], [0.72, -0.16, false]],
	"lion240": [[-0.54, -0.18, false], [0.47, 0.24, false]],
	"khan440": [[-0.56, -0.22, true], [0.44, 0.12, true], [-0.86, 0.14, false], [-0.33, 0.66, false], [-0.16, -0.66, false], [0.2, 0.74, false], [0.64, -0.5, false], [0.86, 0.1, false]],
	"lion440": [[-0.5, 0.06, true], [0.49, -0.14, true], [-0.82, -0.2, false], [-0.25, -0.62, false], [0.24, 0.66, false], [0.8, 0.26, false]],
}


## 哈兰：每道雷脚下炸起一团，正中的最大；圈边上再补几处，大小间着来，挤的不放（几十团挤在一起就是一堆石子）。一边炸一边往外挪一点
func _blasts(r: float, sky: Array, sd: int) -> Array:
	var big: bool = r > 300.0
	var R := Vector2(r, r * g.combat.GROUND_Y)
	var ups: Array = []
	for i in sky.size():
		var h: int = _h(sd + 5, i)
		var f: Vector2 = (sky[i][0] as Vector2) / R
		var cell: String = "k_x" if big else "k_l"
		if i > 0:
			cell = (["k_l", "k_l2"][i & 1] if sky[i][2] or i % 3 == 0 else "k_m") if big else ("k_m" if i & 1 else "k_s")
		var m: float = 1.0 - float(CELLS[cell][2]) * 0.86 / r   # 宽的往里收，不冲出圈
		ups.append(_up(cell, (sky[i][0] as Vector2) / maxf(1.0, f.length() / m), float(sky[i][1]), h, 1.0 if i == 0 else 1.05, f * Vector2(16, 10)))
	var n: int = 26 if big else 11
	for i in n:
		var h: int = _h(sd + 11, i)
		var cell: String = ["k_m", "k_l", "k_m", "k_s", "k_l2"][(h >> 5) % 5] if big else ["k_s", "k_m", "k_s"][(h >> 5) % 3]
		var w: float = float(CELLS[cell][2])
		var a: float = TAU * (float(i) + 0.7 * (float(h % 97) / 96.0 - 0.5)) / float(n)
		var d := Vector2(cos(a), sin(a))
		var q: float = 0.9 - 0.1 * float((h >> 9) % 7) / 6.0
		var p: Vector2 = d * Vector2(r - w * 0.86, R.y - 8.0) * q
		if ups.all(func(u): return ((p - (u.p as Vector2)) * Vector2(1.0, 1.5)).length() >= (0.92 if big else 0.72) * (w + float(u.w))):
			ups.append(_up(cell, p, GO * q + 0.0075 * float((h >> 13) % 5), h, 0.88 + 0.05 * float((h >> 11) % 5), d * Vector2(14, 9)))
	return ups


## 路加：光柱砸下来，一整道沙墙从底下炸开、滚到圈边才塌。高低按一段一段来，高的地方一大堆顶好几团，低的地方才用小的；
## 原来大小两种随便间着，隔得又一样远，看着是码了一圈沙袋。描边只描整道墙的外沿（_ups）
func _wall(r: float, sd: int) -> Array:
	var gy: float = g.combat.GROUND_Y
	var big: bool = r > 300.0
	var ups: Array = []
	var per: float = TAU * r * sqrt((1.0 + gy * gy) * 0.5)
	var s := 0.0
	var i := 0
	while s < per - 14.0:
		var h: int = _h(sd + 5, i)
		i += 1
		var d := Vector2.from_angle(TAU * s / per)
		var z: float = _soft(d * r, 150.0 if big else 120.0, sd + 1)
		var k: int = 0 if z > 0.58 else (1 if z > 0.3 else 2)   # 大、中、小
		if not big:
			k = mini(k + 1, 2)
		var cell: String = [["l_a", "l_a2"][(h >> 7) & 1], "l_b", "l_c"][k]
		var w: float = float(CELLS[cell][2])
		var to: Vector2 = Vector2(d.x * (r - w * 0.72), d.y * (r * gy - 6.0)) * (1.0 - float([0.05, 0.14, 0.14][k]) * pow(float((h >> 9) % 17) / 16.0, 2.0))
		if to.y < 0.0:   # 圈后半边：沙团有高度，脚往里收一点
			to.y += 14.0 if k == 0 else 8.0
		ups.append(_up(cell, to * 0.16, 0.005 * float((h >> 13) % 5), h, [1.05, 0.94, 0.84][k] + 0.03 * float((h >> 11) % 5), to * 0.84, 5.0))
		var v: float = absf(d.x) * gy / Vector2(d.y, d.x * gy).length()   # 墙在这儿有几成是竖着走的：前后叠着的排密一点，不然断成几堆
		s += w * [0.78, 0.72, 0.8][k] * (0.85 + 0.4 * float((h >> 5) % 13) / 12.0) * (1.0 - 0.38 * v * v)
	return ups


## 砸下来（mech_fx._warn_burst → twin_canon.khan_land / lion_land）
func down(who: String, c: Vector2, r: float) -> void:
	if sheet() == null:
		return
	c = (c / PX).round() * PX
	lands.append([who, c, r, g.t])
	if lands.size() > 4:
		lands.pop_front()
	var sd: int = _h(int(c.x), int(c.y)) % 997
	var first := true
	for z in form(who, r).sky:
		var p: Vector2 = c + z[0]
		# 光柱宽，队长正站在底下就画到他身后去：砸下来的那一下看得见他
		strikes.append([who, p, g.t + float(z[1]), sd + strikes.size() * 5, z[2], who == "lion" and absf(g.ppos.x - p.x) < 74.0, 1.0 if first else PACE[(sd + strikes.size()) % PACE.size()]])
		first = false


func _cut(cv, l: Dictionary, idx: String, i0: int, i1: int, s: int, col: Color) -> void:
	if i1 > i0:
		var ix: PackedInt32Array = l[idx]
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), ix if i0 == 0 and i1 * 6 == ix.size() else ix.slice(i0 * 6, i1 * 6), l.pts, PackedColorArray([col]), l.uv[s], PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 单位底下那一遍（twin_canon.ground）：地面、炸起来的一团团、队长身后的光柱
func ground(canon, now: float) -> void:
	if not jobs.is_empty():
		var z: Array = jobs.pop_front()
		ready[z[0]] = _fan_ups(z[1], z[2], z[3], z[4], z[5])
	if lands.is_empty() and strikes.is_empty():
		return
	var cv = g.wcv
	var keep: Array = []
	for l in lands:
		var t: float = now - float(l[3])
		if t < 0.0 or t > 1.1:
			continue
		keep.append(l)
		var f: Dictionary = form(l[0], l[2])
		var lit: Color = Look.actor_mod(g, l[1]) * Look.enemy_k()
		cv.draw_set_transform(l[1], 0.0, Vector2.ONE)
		_floor(cv, f.pit, t, lit)
		var H: Dictionary = f.hot
		var j0: int = H.key.bsearch(t, false)
		for s in 4:
			var j1: int = H.key.bsearch(t - float(HOT_T[s]), false)
			_cut(cv, H, "idx", j1, j0, s, HOTK)
			j0 = j1
		_ups(cv, f.up, t, lit)
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	lands = keep
	_sky_draw(canon, now, true)


## 地上一层：先按 key 铺开，都铺完了再按 key2 一块块碎没（铺完之前不许有哪块开始碎）
func _floor(cv, P: Dictionary, t: float, lit: Color) -> void:
	if t < float(P.key2[0]) - 3.0 * PIT_AGE:
		_cut(cv, P, "idx", 0, P.key.bsearch(t, false), 0, lit)
		return
	var i0: int = P.key2.bsearch(t, false)
	for s in [3, 2, 1, 0]:
		var i1: int = P.key2.bsearch(t + PIT_AGE * float(4 - s), false) if s > 0 else P.key2.size()
		_cut(cv, P, "idx2", i0, i1, s, lit)
		i0 = i1


## 炸起来的一团团：烟和沙都不描边，受光的前沿实、身子和根上透下去（用户 12-26 嫌 Boss 特效「都太实了」）
func _ups(cv, ups: Array, t: float, lit: Color) -> void:
	var P := PackedVector2Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var hot := PackedColorArray([GLOW, GLOW, GLOW, GLOW])
	var cold := PackedColorArray([lit, lit, lit, lit])
	for b in ups:
		var age: float = t - float(b.t)
		var a: float = age / float(b.k)
		var T: Array = b.T
		if a < 0.0 or a >= float(T[-1]):
			continue
		var f := 0
		while a >= float(T[f]):
			f += 1
		var q: PackedVector2Array = b.q
		if b.v != Vector2.ZERO:
			q = Transform2D(0.0, ((b.v as Vector2) * (1.0 - pow(1.0 - minf(1.0, age / float(b.go)), float(b.pw))) / PX).round() * PX) * q
		P.append_array(q)
		U.append_array(b.uv[f])
		C.append_array(hot if f < 2 and b.glow else cold)
	_quads(cv, P, U, C)


func _quads(cv, P: PackedVector2Array, U: PackedVector2Array, C: PackedColorArray) -> void:
	var n: int = P.size() / 4
	if n == 0:
		return
	while _idx.size() < n * 6:
		var b0: int = _idx.size() / 6 * 4
		_idx.append_array([b0, b0 + 1, b0 + 2, b0, b0 + 2, b0 + 3])
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), _idx.slice(0, n * 6), P, C, U, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 单位上面那一遍（twin_canon.front，在敌弹和预警下面）
func front(canon, now: float) -> void:
	if not strikes.is_empty():
		strikes = strikes.filter(func(s): return now - float(s[2]) < 0.4 and now - float(s[2]) > -1.0)
		_sky_draw(canon, now, false)


func _cell(cell: String, i: int, p: Vector2, foot: Vector2, flip := false) -> void:
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3])
	FD.blit(g.wcv, tx, Rect2(Vector2(c[0] + c[2] * i, c[1]), sz), (p / PX).floor() * PX, sz * PX, foot / sz, flip, GLOW)


func _sky_draw(canon, now: float, under: bool) -> void:
	var feet: Array = []   # 柱脚溅开的一圈压在光柱上头：光柱攒齐了一次画完，再画它们
	for s in strikes:
		var age: float = now - float(s[2])
		if age < 0.0 or bool(s[5]) != under:
			continue
		if s[0] == "khan":
			var ph: int = int(age / 0.066)   # 每 0.066 秒换一条路，最后一拍只剩贴地两段
			if ph > 2:
				continue
			for j in (4 if ph < 2 else 2):
				var h: int = int(s[3]) + ph * 5 + j * 7
				var at: Vector2 = s[1] + Vector2(0, -224.0 * float(j))
				if s[4]:
					_cell("bolt", h % 3, at, Vector2(36, 112), (h / 3) % 2 == 1)
				else:
					canon._spr("bolt", h % 3, at, Vector2(26, 112), GLOW, (h / 3) % 2 == 1)
			continue
		var T: Array = BEAM_T if s[4] else THIN_T
		var a: float = age * float(s[6])
		if a >= float(T[-1]):
			continue
		var i := 0
		while a >= float(T[i]):
			i += 1
		var top: float = 440.0 * (1.0 - pow(clampf((a - float(T[-3])) / (float(T[-1]) - float(T[-3])), 0.0, 1.0), 0.7))   # 细下来以后从上往下收进地里，先快后慢，各收各的
		canon.shaft(s[1], canon.SHAFT[(BEAM_I if s[4] else THIN_I)[i]], floorf(top), int(s[3]), age)
		feet.append([s, a, i])
	canon.ink_flush(g.wcv)
	for z in feet:
		var s: Array = z[0]
		if s[4]:
			for k in 3:
				if float(z[1]) < float(FLARE_T[k]):
					_cell("flare", k, s[1], Vector2(48, 20), int(s[3]) % 2 == 1)
					break
		elif int(z[2]) < 2:
			canon._spr("flare", z[2], s[1], Vector2(22, 11), GLOW)


## ---- 一条道、扇形、半个沙漏
const PUSH := 0.05         # 友伴扬身蹬地多久（twin_leo.PUSH）

const FAN_T := 0.2         # 扇形从尖炸到头多久，同 twin_warn 里那道沙浪（OUT_T、_cone_out）

const BED := [0.34, 0.36, 0.8]      # 扇形地上那层薄沙：几时开始收、收多久、多浓

const BED_C := Color(0.95, 0.81, 0.56)

const REEL_T := 0.45       # 鞭梢从头回抽到手里多久（mech_fx._draw_reel）

const STEP := 13.0         # 窄道上隔多远算一处

const TRACK := [28.0, 2.0, 0.12]   # 瞬身沙痕：半宽（减速的半宽是 30，沙自己还毛出去一点）、留多久（同 twin.gd _leap）、身子几秒飞到头（twin_ride.FLY）


const DRAG_T := 0.55       # 身后拖着的一绺沙留多久

const DRAG_C := [Color(0.95, 0.83, 0.6), Color(0.95, 0.83, 0.6), Color(0.8, 0.64, 0.4)]


## 走到 f 成是第几秒：先快后慢，T 秒到头
static func _reach(f: float, T: float) -> float:
	return T * (1.0 - sqrt(maxf(0.0, 1.0 - f)))


## 窄道上的一条：pts = [[落点, 几时], …]（世界坐标，隔 STEP 一个），dab = 地上的小块，hw = 半宽。
## 地上每处左右各铺一块、前后错开，连成一片，铺满整条宽；哈兰的炸起来的烟疏密、大小、快慢都不一样，不排成一串；路加的是顺着跑的方向拖出去的沙（twin_canon.drag）
func _row(who: String, pts: Array, dab: String, hw: float, sd: int, own := true) -> Dictionary:
	var ups: Array = []
	var dabs: Array = []
	var m: Vector2 = Vector2(CELLS[dab][2], CELLS[dab][3]) * PX
	var e := Vector2(CELLS.k_ember[2], CELLS.k_ember[3]) * PX
	var o: float = maxf(0.0, hw - 13.0)
	var last: float = 0.0
	var drags: Array = []        # 路加：一绺绺拖着的沙 [起来的地方, 往哪边冲, 往哪边散, 几时, 样子]
	var next: int = sd % 2       # 下一绺在第几处
	var gone := 30.0             # 鞭子：离上一团多远了、上一团偏哪边
	var side := 1.0
	for i in pts.size():
		var h: int = _h(sd, i)
		var p: Vector2 = pts[i][0]
		var d: Vector2 = ((pts[mini(i + 1, pts.size() - 1)][0] as Vector2) - (pts[maxi(i - 1, 0)][0] as Vector2)).normalized()
		var n: Vector2 = d.orthogonal()
		var t: float = pts[i][1]
		var up: bool = absf(d.y) > 0.75   # 竖着走的道：一团团前后叠着，照样密就糊成一摞，像一条脊椎骨；左右并排两团又横着卡在道上，像竹节。一处只一团，疏一些、左右错开，中间露出地上那层
		last = maxf(last, t)
		for sg in [-1.0, 1.0]:   # 没掉的先后隔一段一变，从几处破开
			var h2: int = _h(h % 9973, int(sg) + 5)
			var q: Vector2 = ((p + n * sg * o * (0.55 + 0.1 * float(h2 % 6)) + d * float((h2 >> 4) % 13 - 6)) / PX).round() * PX
			dabs.append([t, t + 0.34 + 0.3 * _soft(q, 60.0, sd), Transform2D(d.angle(), q) * _box(-m * 0.5, m), _uv(dab, 4, h2), false])   # 纹路顺着道走
		if who == "khan":
			var x := Vector2(STEP * float(i), 0)
			var red: float = _soft(x, 46.0, sd + 40)
			for j in (0 if red < 0.46 else (1 if red < 0.62 else 2)):   # 上头还红着的连成几段
				var q2: Vector2 = ((p + n * o * (0.3 * float((h >> (3 * j)) % 7) - 0.9) + d * float((h >> (9 + 4 * j)) % 11 - 5)) / PX).round() * PX
				dabs.append([t, t + float(HOT_T[3]) * (0.55 + 0.75 * (red - 0.46) / 0.54), Transform2D(d.angle(), q2) * _box(-e * 0.5, e), _uv("k_ember", 4, h >> (3 + j)), true])
			# 烟一簇一簇地翻起来，簇和簇之间露出焦土
			var z: float = _soft(x, 62.0, sd + 7)
			var k: float = float((h >> 4) % 9) / 8.0
			gone += STEP
			if gone >= (40.0 + 74.0 * k if up else (26.0 if z > 0.62 else (40.0 if z > 0.45 else 105.0)) * (0.8 + 0.5 * k)):
				gone = 0.0
				var big: bool = (h >> 8) % 5 < 3 if up else z > 0.62 or (z > 0.45 and (h >> 8) % 3 == 0)
				side = -side if (h >> 13) % 4 > 0 else side
				ups.append(_up(["r_s", "r_s2"][(h >> 6) & 1] if big else "r_t", p + n * (o + 5.0) * (side * (0.25 + 0.1 * float((h >> 15) % 6)) if up else 0.3 * float((h >> 13) % 7) - 0.9), t + 0.012 * float((h >> 7) % 4), h, (0.8 if big else 0.62) + 0.06 * float((h >> 10) % 6)))
		elif i == next:
			next = i + [2, 3, 3, 4, 5][(h >> 4) % 5]
			side = -side if (h >> 13) % 4 > 0 else side
			drags.append([p + n * side * o * (0.2 + 0.1 * float((h >> 15) % 6)), d, side, t, h])
	ups.sort_custom(func(a, b): return a.p.y < b.p.y)
	var r := {"who": who, "own": own, "t0": g.t, "end": last + 0.75, "ups": ups, "dabs": dabs, "drags": drags}
	rows.append(r)
	return r


## 哈兰的鞭子抽直：T 秒里从手边抽到 L 远，梢过到哪儿哪儿炸起来
func lash(c: Vector2, a: float, L: float, hw: float, T: float) -> void:
	if sheet() == null:
		return
	var d := Vector2.from_angle(a)
	var pts: Array = []
	var x := 34.0
	while x < L - 4.0:
		pts.append([c + d * x, _reach(x / L, T)])
		x += STEP
	var sd: int = _h(int(c.x), int(c.y)) % 997
	var r := _row("khan", pts, "k_dab", hw, sd)
	for z in [["r_s", -6.0, 0.0], ["r_s2", -40.0, 9.0]]:   # 梢上那一下最响：两团不一样的
		r.ups.append(_up(z[0], c + d * (L + float(z[1])) + d.orthogonal() * float(z[2]), T, sd))


## 鞭子往回抽：wait 秒以后从梢那头起，沿着 S 形一路炸回手边（形状、快慢同 mech_fx._draw_reel）
func reel(c: Vector2, a: float, L: float, hw: float, wait: float) -> void:
	if sheet() == null:
		return
	var pts: Array = []
	var u := 0.03
	while u < 0.9:
		pts.append([c + s_at(u, L).rotated(a), wait + REEL_T * u])
		u += STEP / Vector2(L, 90.0 * TAU * cos(u * TAU)).length()
	_row("khan", pts, "k_dab", hw, _h(int(c.y), int(c.x)) % 997)


## 鞭子落在地上那道 S 形，u = 0 梢、1 手（原点是手、朝右）
static func s_at(u: float, L: float) -> Vector2:
	return Vector2(L * (1.0 - u), -90.0 * sin(u * TAU))


## 友伴扑过去：起跳叫一次。paw = 前爪落在道上多远、t1 = 几秒后落地，之后带着劲在 T 秒里犁到道的尽头
func plough(c: Vector2, a: float, L: float, hw: float, paw: float, t1: float, T: float) -> Dictionary:
	if sheet() == null:
		return {}
	var d := Vector2.from_angle(a)
	var pts: Array = []
	var x := 26.0
	while x < L - 6.0:
		pts.append([c + d * x, PUSH + 0.02 + (t1 - PUSH) * x / paw if x < paw else t1 + _reach((x - paw) / (L - paw), T)])
		x += STEP
	return _row("lion", pts, "s_dab", hw, _h(int(c.x), int(c.y)) % 997, false)


## 瞬身沙痕（twin.gd 的 e.trail，踩上去减速）：和友伴犁出来的沟一个样，只是多留一阵，最后 0.4 秒从几处碎开。
## 还在的时候每帧报一次；不报了（换幕、倒下）就当场碎掉，见 lanes
func track(tr: Dictionary) -> void:
	if sheet() == null:
		return
	var k: float = tr.until
	if not tracks.has(k):
		for q in tracks.keys():
			if float(q) < g.t:
				tracks.erase(q)
		var a: Vector2 = tr.a
		var L: float = maxf(1.0, a.distance_to(tr.b))
		var pts: Array = []
		var x := 8.0
		while x < L:
			pts.append([a.lerp(tr.b, x / L), float(TRACK[2]) * x / L])
			x += STEP
		var sd: int = _h(int(a.x), int(a.y)) % 997
		var r := _row("lion", pts, "s_dab", TRACK[0], sd, false)
		r["t0"] = k - float(TRACK[1])
		r["end"] = TRACK[1]
		for b in r.dabs:
			b[1] = float(TRACK[1]) - 0.4 * _soft(b[2][0], 60.0, sd)
		tracks[k] = r
	tracks[k]["seen"] = g.t


## 扇形 / 半个沙漏里头：离尖 u 成、偏左右 v 成（−1…1）在哪（尖是原点、朝右）。w = 扇形的半角，沙漏是底边的一半
static func _in_fan(kind: String, L: float, w: float, u: float, v: float) -> Vector2:
	return Vector2(L * u, w * u * v) if kind == "tri" else Vector2.from_angle(w * v) * L * u


static func _fan_key(kind: String, c: Vector2, a: float) -> String:
	return "%s %d %d %.3f" % [kind, int(c.x), int(c.y), a]


## 预警刚亮：把这一块的沙墙先排好
func soon(kind: String, c: Vector2, a: float, L: float, w: float) -> void:
	if ready.size() > 16:   # 预警被撤掉、没落下来的
		ready.clear()
	jobs.append([_fan_key(kind, c, a), kind, c, a, L, w])


## 一道沙墙从尖上推到外头那条边：当中高、两头低，高的地方一大堆顶好几团；各走各的一条直线，越推越散开，推到头才塌。
## 快慢同预警里那道浪头（twin_warn._cone_out）
func _fan_ups(kind: String, c: Vector2, a: float, L: float, w: float) -> Array:
	var ups: Array = []
	var sd: int = _h(int(c.x) + int(a * 100.0), int(c.y)) % 997
	var half: float = L * (w if kind == "cone" else w / L)   # 外头那条边的一半
	var x := 14.0
	var i := 0
	while x < 2.0 * half - 6.0:
		var h: int = _h(sd, i)
		i += 1
		var v: float = x / half - 1.0
		var z: float = 0.62 * (1.0 - v * v) + 0.62 * _soft(Vector2(x, 0), 90.0, sd)
		var k: int = 0 if z > 0.72 else (1 if z > 0.4 else 2)   # 大、中、小
		var cell: String = [["s_a", "s_a2"][(h >> 7) & 1], "s_b", "s_c"][k]
		var wd: float = float(CELLS[cell][2])
		var m: float = clampf(1.0 - wd * 0.8 / half, 0.0, 1.0)   # 靠边的往里收，不蹿出去
		v = clampf(v, -m, m)
		var u: float = 1.0 - (wd * 0.6 + 26.0 * pow(float((h >> 9) % 17) / 16.0, 2.0)) / L
		var p: Vector2 = c + _in_fan(kind, L, w, 0.15 * u, v).rotated(a)
		ups.append(_up(cell, p, 0.004 * float((h >> 14) % 5), h, [1.0, 0.88, 0.78][k] + 0.03 * float((h >> 16) % 5), c + _in_fan(kind, L, w, u, v).rotated(a) - p, 2.0, FAN_T))
		x += wd * [0.82, 0.7, 0.78][k] * (0.85 + 0.35 * float((h >> 5) % 13) / 12.0) * (1.0 - 0.42 * pow(cos(a), 2.0))   # 朝左右推的，墙是竖着的：前后叠着，排密一点
	ups.sort_custom(func(p, q): return p.p.y < q.p.y)
	return ups


## 扇形扫过的地上：一整张薄沙，和预警的实底是同一张贴图，按「朝右」排一次，之后整块转过去用。
## 原来一格一块撒沙块，转过去就是一片一样长短的斜杠，散的时候碎成一格格
func _fan_floor(kind: String, L: float, w: float):
	var nm: String = "%s %d %.3f" % [kind, int(L), w]
	if not forms.has(nm):
		var half: float = L * w if kind == "cone" else w   # 外头那条边的一半
		forms[nm] = Warn._floor_mesh(func(i, j): return _in_fan(kind, L, w, i, 2.0 * j - 1.0), maxi(4, int(L / 14.0)), clampi(int(half / 9.0), 6, 40), 2)[0]
	return forms[nm]


## 跟着浪头冲出去的一绺绺沙（twin_canon.drag）：顺着半径，靠尖的短、往外的长，按面积匀开铺满整块，不冲出外头那条边
static func _fan_drags(kind: String, c: Vector2, a: float, L: float, w: float) -> Array:
	var o: Array = []
	var sd: int = _h(int(c.x) + int(a * 100.0), int(c.y)) % 997
	var half: float = w if kind == "cone" else w / L
	var n: int = clampi(int(L * L * half / 5200.0), 10, 26)
	for i in n:
		var h: int = _h(sd + 300, i)
		var u: float = sqrt(lerpf(0.03, 0.88, (float(i) + float(h % 17) / 16.0) / float(n)))
		var v: float = 2.0 * fposmod(0.618 * float(i) + 0.012 * float((h >> 5) % 13) + 0.001 * float(sd), 1.0) - 1.0
		var p: Vector2 = _in_fan(kind, L, w, u, v * (1.0 - minf(0.6, 14.0 / (L * u * half)))).rotated(a)
		o.append([c + p, p.normalized(), 0.0, _reach(clampf((u - 0.15) / 0.85, 0.0, 1.0), FAN_T), h, clampf(L * (1.0 - u) - 12.0, 0.0, 60.0 + 6.0 * float((h >> 9) % 9)), clampf(u * L / 260.0, 0.35, 1.2)])
	return o


## 地上那层薄沙：浪头推到哪儿铺到哪儿，停一下，再从尖上往外稀下去，收的那头分几档淡
static func _bed(cv, t2d: Texture2D, f, t: float, c: Color) -> void:
	var to: float = 0.15 + 0.85 * (1.0 - pow(1.0 - clampf(t / FAN_T, 0.0, 1.0), 2.0))
	var s: float = 1.3 * clampf((t - float(BED[0])) / float(BED[1]), 0.0, 1.0)
	var a: float = s - 0.3
	for z in 4:
		var b: float = to if z == 3 else minf(s - 0.2 + 0.1 * float(z), to)
		if b > maxf(a, 0.0):
			f.put(cv, t2d, b, float(BED[2]) * 0.25 * float(z + 1), maxf(a, 0.0), c)
		a = b


## 沙墙从尖上推到头，后头铺一地沙：过去与未来的扇（kind "cone"，w 半角）、沙漏的半个三角（"tri"，w 底边一半）
func fan(kind: String, c: Vector2, a: float, L: float, w: float) -> void:
	if sheet() == null:
		return
	var key: String = _fan_key(kind, c, a)
	var ups: Array = ready[key] if ready.has(key) else _fan_ups(kind, c, a, L, w)
	ready.erase(key)
	rows.append({"who": "lion", "own": false, "t0": g.t, "end": 0.95, "ups": ups, "dabs": [], "drags": _fan_drags(kind, c, a, L, w), "fan": _fan_floor(kind, L, w), "c": c, "a": a})


## 画在预警之上、单位之下（mech_fx._twin_low）
func lanes(canon, now: float) -> void:
	if rows.is_empty():
		return
	var cv = g.wcv
	var f: Dictionary = canon.fallen()
	var P := PackedVector2Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var keep: Array = []
	for r in rows:
		var t: float = now - float(r.t0)
		if t > float(r.end) or t < -1.0:
			continue
		if r.own and not r.has("cut") and f.get("who", "") == r.who:   # 抽到一半倒下了：后头的不再炸
			r["cut"] = now
		if r.has("seen") and not r.has("cut") and float(r.seen) < lanes_t:
			r["cut"] = now
			for b in r.dabs:
				b[1] = minf(b[1], t + 0.12 + 0.2 * _soft(b[2][0], 60.0, 5))
		keep.append(r)
		if r.has("cut"):
			var tc: float = float(r.cut) - float(r.t0)
			r.ups = r.ups.filter(func(b): return float(b.t) <= tc)
			r.dabs = r.dabs.filter(func(b): return float(b[0]) <= tc)
			r.drags = r.get("drags", []).filter(func(b): return float(b[3]) <= tc)
		var lit: Color = Look.actor_mod(g, r.c if r.has("c") else g.ppos) * Look.enemy_k()
		r["lit"] = lit
		if r.has("fan"):
			cv.draw_set_transform(r.c, r.a, Vector2.ONE)
			_bed(cv, canon.wash(), r.fan, t, BED_C * lit)
			cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var c4 := PackedColorArray([lit, lit, lit, lit])
		var h4 := PackedColorArray([HOTK, HOTK, HOTK, HOTK])
		for b in r.dabs:
			if t < float(b[0]) or t >= float(b[1]):
				continue
			var i: int = 0
			if b[4]:
				while i < 3 and t - float(b[0]) >= float(HOT_T[i]):
					i += 1
			else:
				i = clampi(3 - int((float(b[1]) - t) / PIT_AGE), 0, 3)
			P.append_array(b[2])
			U.append_array(b[3][i])
			C.append_array(h4 if b[4] else c4)
	rows = keep
	lanes_t = now
	_quads(cv, P, U, C)
	for r in rows:
		for b in r.get("drags", []):
			canon.drag(b[0], b[1], b[2], now - float(r.t0) - float(b[3]), DRAG_T, b[4], (DRAG_C[(int(b[4]) >> 18) % 3] as Color) * r.lit, b[5] if b.size() > 5 else 40.0, b[6] if b.size() > 5 else 1.0)
	canon.ink_flush(cv)
	for r in rows:
		_ups(cv, r.ups, now - float(r.t0), r.lit)

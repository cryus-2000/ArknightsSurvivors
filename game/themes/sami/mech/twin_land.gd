extends RefCounted
## 双王落下来的东西铺满整个预警范围（用户 12-25「Boss 的特效范围和预警范围要对的上」；旋钮跟 boss/twin_canon，docs/448 §10.11）。
## 征服 / 敕令的圈宽 480、决胜那两下宽 880，原来落下来只有圈心一根 44 px 的光柱、几道细雷，四周空着。现在三层都铺到判定那圈椭圆的边：
##   地面    哈兰一片焦土、路加一片被照亮的金沙；上头还烧着，先凉、再从边上碎没；
##   炸起来  从圆心到圈边 GO 秒里一柱接一柱蹿起来，有大有小、有先有后，不排成圈也不排成行；
##   天上    雷和光柱劈在其中几柱上，正中那道最粗。
## 判定是一条道、一个扇形、半个沙漏的几招也一样（rows）：鞭子抽直、往回抽，友伴一路犁过去，一柱接一柱跟着它们走；过去与未来、沙漏的沙从尖上往外整片炸到头。
## 只画：不动判定、预警时长、伤害，也不抽 g.rng。图 fx/twin/land.png（tools/sami_twin_land_gen.py，1 纹素 = 2 世界像素），格子表和那边一起改。
## 每种半径的排法只算一次存着，每帧按时间截一段、一层一次交出去。

const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const PX := 2.0

const SIZE := Vector2(540, 745)

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"k_l": [0, 0, 60, 100, 6],
	"k_s": [360, 0, 30, 48, 6],
	"k_s2": [360, 48, 30, 48, 6],
	"k_m": [0, 100, 44, 72, 12],
	"k_pit": [0, 172, 44, 30, 12],
	"k_hot": [0, 202, 36, 24, 12],
	"l_l": [0, 226, 60, 100, 6],
	"l_s": [360, 226, 30, 48, 6],
	"l_s2": [360, 274, 30, 48, 6],
	"l_m": [0, 326, 44, 72, 12],
	"l_pit": [0, 398, 44, 30, 12],
	"l_hot": [0, 428, 36, 24, 12],
	"bolt": [0, 452, 72, 112, 3],
	"beam": [216, 452, 56, 64, 5],
	"flare": [216, 516, 96, 34, 3],
	"s_m": [0, 564, 44, 72, 12],
	"s_s": [0, 636, 30, 48, 12],
	"s_t": [0, 684, 20, 34, 12],
	"k_t": [240, 684, 20, 34, 12],
	"k_dab": [0, 718, 22, 15, 12],
	"s_dab": [264, 718, 22, 15, 12],
	"k_ember": [0, 733, 18, 12, 12],
}

const GO := 0.1                                           # 从圆心炸到圈边多久（秒）

const RISE_T := [0.035, 0.085, 0.165, 0.27, 0.39, 0.5]    # 一柱六格各到几秒

const HOT_T := [0.07, 0.14, 0.22, 0.3]                    # 烧着的一块四格各到几秒（从它自己着起来算）

const PIT_AGE := 0.06                                     # 焦土 / 金沙碎没的四格，一格多久

const PIT_END := [0.42, 0.8]                              # 最早、最晚的一块几时没掉

const BEAM_T := [0.06, 0.13, 0.21, 0.3, 0.4]              # 粗光柱五格越来越细

const THIN_T := [0.07, 0.15, 0.25, 0.35]                  # 细光柱四格（props.png 的 beam）

const FLARE_T := [0.07, 0.16, 0.26]

const GLOW := Color(1.3, 1.3, 1.3)                        # 自己发亮的：抵掉场地压暗

const HOTK := Color(1.12, 1.08, 1.04)                     # 地上烧着的：面积大，提一点就够，再亮就是一地白

const READY := [["khan", 240.0], ["lion", 240.0], ["khan", 440.0], ["lion", 440.0]]   # 征服 / 敕令（twin.gd ULT_R）、决胜那两下

const FANS := [["cone", 660.0, TAU / 24.0], ["tri", 460.0, 230.0]]                    # 过去与未来、沙漏

var g

var tx: Texture2D

var forms := {}            # "khan240" → {pit, hot, up, sky}

var lands: Array = []      # 砸下来的：[谁, 圆心, 半径, 几时]

var strikes: Array = []    # 天上下来的：[谁, 落点, 几时, 种子, 粗不粗, 画在单位底下]

var todo := READY.size() + FANS.size()

var rows: Array = []       # 不是大圈的几招：{who, t0, end 几秒演完, ups 一柱柱, dabs 窄道地上的小块, fan 扇形地上那两层, c 原点, a 朝向, cut 打住的 t}

var jobs: Array = []       # 扇形预警一亮就排上，一帧算一块：四块一起落下那一刻现算会卡一下

var ready := {}            # 算好了还没落下的：键 → 一柱柱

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


## 一柱：脚下在 p，t 秒时冒尖，k = 演多慢
func _up(cell: String, p: Vector2, t: float, h: int, k := 0.9) -> Dictionary:
	p = (p / PX).round() * PX
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3]) * PX
	return {"p": p, "t": t, "k": k, "q": _box(p - Vector2(sz.x * 0.5, sz.y - 5.0 * PX), sz), "uv": _uv(cell, 6, h)}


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
	# 还烧着的：几块挨着连成一洼洼，洼和洼之间是空的；大小一样、撒得匀就像落了一地叶子
	var hots: Array = _spread(r - 10.0, 42.0, 27.0, Vector2(30, 19), sd + 3).filter(func(q): return _soft(q[0], 78.0, sd + 9) > (0.62 if who == "khan" else 0.56) - 0.12 * (1.0 - float(q[1])))
	o["hot"] = _layer(md + "_hot", hots, func(q): return GO * float(q[1]) + 0.12 * pow(float((int(q[2]) >> 11) % 89) / 88.0, 2.0))
	# 炸起来的：向日葵那种铺法，哪儿都不空也看不出行列；正中的大、圈边的小，中间夹着来
	var n: int = 19 if r <= 300.0 else 46
	var ups: Array = []
	for i in n:
		var h: int = _h(sd + 5, i)
		var d: float = sqrt((float(i) + 0.35) / float(n))
		var cell: String = md + "_s"
		if d < 0.5:
			cell = md + ("_l" if i < 2 or h % 3 > 0 else "_m")
		elif d < 0.82:
			cell = md + ("_m" if h % 4 > 0 else "_s2")
		elif h % 5 < 2:
			cell = md + "_m"
		elif h & 1:
			cell = md + "_s2"
		var c: Array = CELLS[cell]
		var a: float = float(i) * 2.39996 + 0.5 * (float((h >> 6) % 97) / 96.0 - 0.5) + 0.9
		var R := Vector2(r - float(c[2]) * 0.8, r * gy - 12.0)
		ups.append(_up(cell, Vector2(cos(a), sin(a)) * R * d, maxf(0.0, GO * d + 0.05 * (float((h >> 13) % 83) / 82.0 - 0.3)) if i > 0 else 0.0, h, [1.12, 1.0, 0.9][0 if cell.ends_with("_l") else (1 if cell.ends_with("_m") else 2)]))
	o["sky"] = _sky(who, r, ups)
	ups.sort_custom(func(a, b): return a.p.y < b.p.y)
	o["up"] = ups
	forms[nm] = o
	return o


## 天上那几道落在哪几柱上：正中一道最粗，其余 [往右几成, 往下几成, 粗不粗]——左右错得开（竖着的，叠在一起就是一根），前后参差。返回 [落点, 比圆心晚几秒, 粗不粗]
const SKY := {
	"khan240": [[-0.74, 0.18, false], [-0.36, -0.6, false], [0.33, 0.62, false], [0.72, -0.16, false]],
	"lion240": [[-0.54, -0.18, false], [0.47, 0.24, false]],
	"khan440": [[-0.56, -0.22, true], [0.44, 0.12, true], [-0.86, 0.14, false], [-0.33, 0.66, false], [-0.16, -0.66, false], [0.2, 0.74, false], [0.64, -0.5, false], [0.86, 0.1, false]],
	"lion440": [[-0.5, 0.06, true], [0.49, -0.14, true], [-0.82, -0.2, false], [-0.25, -0.62, false], [0.24, 0.66, false], [0.8, 0.26, false]],
}

func _sky(who: String, r: float, ups: Array) -> Array:
	var o: Array = [[ups[0].p, 0.0, true]]
	var R := Vector2(r, r * g.combat.GROUND_Y)
	var used := {0: true}
	for z in SKY[who + ("440" if r > 300.0 else "240")]:
		var best := -1
		var bd := INF
		for i in ups.size():
			var e: float = ((ups[i].p as Vector2) / R - Vector2(z[0], z[1])).length_squared()
			if e < bd and not used.has(i):
				bd = e
				best = i
		used[best] = true
		o.append([ups[best].p, float(ups[best].t), z[2]])
	return o


## 砸下来（mech_fx._warn_burst → twin_canon.khan_land / lion_land）
func down(who: String, c: Vector2, r: float) -> void:
	if sheet() == null:
		return
	c = (c / PX).round() * PX
	lands.append([who, c, r, g.t])
	if lands.size() > 4:
		lands.pop_front()
	var sd: int = _h(int(c.x), int(c.y)) % 997
	for z in form(who, r).sky:
		var p: Vector2 = c + z[0]
		# 光柱宽，队长正站在底下就画到他身后去：砸下来的那一下看得见他
		strikes.append([who, p, g.t + float(z[1]), sd + strikes.size() * 5, z[2], who == "lion" and absf(g.ppos.x - p.x) < 74.0])


func _cut(cv, l: Dictionary, idx: String, i0: int, i1: int, s: int, col: Color) -> void:
	if i1 > i0:
		var ix: PackedInt32Array = l[idx]
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), ix if i0 == 0 and i1 * 6 == ix.size() else ix.slice(i0 * 6, i1 * 6), l.pts, PackedColorArray([col]), l.uv[s], PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 单位底下那一遍（twin_canon.ground）：地面、炸起来的柱子、队长身后的光柱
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


func _ups(cv, ups: Array, t: float, lit: Color) -> void:
	var P := PackedVector2Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var hot := PackedColorArray([GLOW, GLOW, GLOW, GLOW])
	var cold := PackedColorArray([lit, lit, lit, lit])
	for b in ups:
		var a: float = (t - float(b.t)) / float(b.k)
		if a < 0.0 or a >= float(RISE_T[5]):
			continue
		var f := 0
		while a >= float(RISE_T[f]):
			f += 1
		P.append_array(b.q)
		U.append_array(b.uv[f])
		C.append_array(hot if f < 2 and not b.has("dull") else cold)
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
		if age >= float(T[-1]):
			continue
		var i := 0
		while age >= float(T[i]):
			i += 1
		for j in 7:
			if s[4]:
				_cell("beam", i, s[1] + Vector2(0, -128.0 * float(j)), Vector2(28, 64))
			else:
				canon._spr("beam", i, s[1] + Vector2(0, -128.0 * float(j)), Vector2(11, 64), GLOW)
		if s[4]:
			for k in 3:
				if age < float(FLARE_T[k]):
					_cell("flare", k, s[1], Vector2(48, 20))
					break
		elif i < 2:
			canon._spr("flare", i, s[1], Vector2(22, 11), GLOW)


## ---- 一条道、扇形、半个沙漏
const PUSH := 0.05         # 友伴扬身蹬地多久（twin_leo.PUSH）

const FAN_T := 0.2         # 扇形从尖炸到头多久，同 twin_warn 里那道沙浪（OUT_T、_cone_out）

const REEL_T := 0.45       # 鞭梢从头回抽到手里多久（mech_fx._draw_reel）


## 走到 f 成是第几秒：先快后慢，T 秒到头
static func _reach(f: float, T: float) -> float:
	return T * (1.0 - sqrt(maxf(0.0, 1.0 - f)))


## 窄道上的一条：pts = [[落点, 几时], …]（世界坐标，隔 13 px 一个），cells = 柱子 [小的, 大的]，dab = 地上的小块，hw = 半宽。
## 地上每处左右各铺一块、前后错开，连成一片；柱子疏密、大小、快慢都不一样，不排成一串
func _row(who: String, pts: Array, cells: Array, dab: String, hw: float, sd: int, own := true) -> Dictionary:
	var ups: Array = []
	var dabs: Array = []
	var m: Vector2 = Vector2(CELLS[dab][2], CELLS[dab][3]) * PX
	var e := Vector2(CELLS.k_ember[2], CELLS.k_ember[3]) * PX
	var o: float = maxf(0.0, hw - 13.0)
	var last: float = 0.0
	var next: int = 1 + sd % 2   # 下一柱在第几处
	for i in pts.size():
		var h: int = _h(sd, i)
		var p: Vector2 = pts[i][0]
		var d: Vector2 = ((pts[mini(i + 1, pts.size() - 1)][0] as Vector2) - (pts[maxi(i - 1, 0)][0] as Vector2)).normalized()
		var n: Vector2 = d.orthogonal()
		var t: float = pts[i][1]
		last = maxf(last, t)
		for side in [-1.0, 1.0]:   # 没掉的先后隔一段一变，从几处破开
			var h2: int = _h(h % 9973, int(side) + 5)
			var q: Vector2 = ((p + n * side * o * (0.55 + 0.1 * float(h2 % 6)) + d * float((h2 >> 4) % 13 - 6)) / PX).round() * PX
			dabs.append([t, t + 0.34 + 0.3 * _soft(q, 60.0, sd), _box(q - m * 0.5, m), _uv(dab, 4, h2), false])
		if who == "khan" and h % 5 < 3:   # 上头还红着
			var q2: Vector2 = ((p + n * o * (0.3 * float(h % 7) - 0.9) + d * float((h >> 9) % 11 - 5)) / PX).round() * PX
			dabs.append([t, t + float(HOT_T[3]) * (0.7 + 0.1 * float((h >> 5) % 6)), _box(q2 - e * 0.5, e), _uv("k_ember", 4, h >> 3), true])
		if i == next:
			var up: bool = absf(d.y) > 0.75   # 竖着走的道：一柱柱前后叠着，照样密就是一摞一样宽的蘑菇。疏一些、左右错得开一些，中间露出焦土
			next = i + [1, 2, 2, 3, 4][(h >> 4) % 5] + ((h >> 17) % 3 if up else 0)
			var big: bool = (h >> 8) % 3 == 0
			ups.append(_up(cells[1 if big else 0], p + n * (o + 6.0 if up else o) * (0.3 * float((h >> 13) % 7) - 0.9), t + 0.012 * float((h >> 7) % 4), h, 0.62 + 0.07 * float((h >> 10) % 6)))
			if who == "lion":
				ups[-1]["dull"] = true
	ups.sort_custom(func(a, b): return a.p.y < b.p.y)
	var r := {"who": who, "own": own, "t0": g.t, "end": last + 0.75, "ups": ups, "dabs": dabs}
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
		x += 13.0
	var sd: int = _h(int(c.x), int(c.y)) % 997
	var r := _row("khan", pts, ["k_t", "k_s"], "k_dab", hw, sd)
	for z in [[-6.0, 0.0, "k_s"], [-40.0, 9.0, "k_s2"]]:   # 梢上那一下最响
		r.ups.append(_up(z[2], c + d * (L + float(z[0])) + d.orthogonal() * float(z[1]), T, sd + int(z[1])))


## 鞭子往回抽：wait 秒以后从梢那头起，沿着 S 形一路炸回手边（形状、快慢同 mech_fx._draw_reel）
func reel(c: Vector2, a: float, L: float, hw: float, wait: float) -> void:
	if sheet() == null:
		return
	var pts: Array = []
	var u := 0.03
	while u < 0.9:
		pts.append([c + s_at(u, L).rotated(a), wait + REEL_T * u])
		u += 13.0 / Vector2(L, 90.0 * TAU * cos(u * TAU)).length()
	_row("khan", pts, ["k_t", "k_s2"], "k_dab", hw, _h(int(c.y), int(c.x)) % 997)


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
		x += 13.0
	return _row("lion", pts, ["s_t", "s_s"], "s_dab", hw, _h(int(c.x), int(c.y)) % 997, false)


## 扇形 / 半个沙漏里头：离尖 u 成、偏左右 v 成（−1…1）在哪（尖是原点、朝右）。w = 扇形的半角，沙漏是底边的一半
static func _in_fan(kind: String, L: float, w: float, u: float, v: float) -> Vector2:
	return Vector2(L * u, w * u * v) if kind == "tri" else Vector2.from_angle(w * v) * L * u


static func _fan_key(kind: String, c: Vector2, a: float) -> String:
	return "%s %d %d %.3f" % [kind, int(c.x), int(c.y), a]


## 预警刚亮：把这一块的柱子先排好
func soon(kind: String, c: Vector2, a: float, L: float, w: float) -> void:
	if ready.size() > 16:   # 预警被撤掉、没落下来的
		ready.clear()
	jobs.append([_fan_key(kind, c, a), kind, c, a, L, w])


func _fan_ups(kind: String, c: Vector2, a: float, L: float, w: float) -> Array:
	var ups: Array = []
	var sd: int = _h(int(c.x) + int(a * 100.0), int(c.y)) % 997
	var x := 58.0
	var i := 0
	while x < L - 10.0:
		var big: bool = x > L * 0.46
		var half: float = x * (w if kind == "cone" else w / L)
		var n: int = maxi(1, roundi(2.0 * half / (88.0 if big else 58.0)))
		for j in n:
			var h: int = _h(sd + i * 31, j)
			var cell: String = ["s_m", "s_m", "s_m", "s_s", "s_t"][h % 5] if big else ["s_s", "s_s", "s_t"][h % 3]
			var m: float = clampf(1.0 - float(CELLS[cell][2]) * 0.8 / half, 0.0, 1.0)   # 靠边的往里收，不蹿出去
			var v: float = clampf((float(j) + 0.5 + 0.5 * (float((h >> 4) % 17) / 16.0 - 0.5)) / float(n) * 2.0 - 1.0, -m, m)
			var u: float = clampf((x + 22.0 * (float((h >> 9) % 19) / 18.0 - 0.5)) / L, 0.05, 0.965)
			ups.append(_up(cell, c + _in_fan(kind, L, w, u, v).rotated(a), _reach(clampf((u - 0.15) / 0.85, 0.0, 1.0), FAN_T) + 0.012 * float((h >> 14) % 5), h, 0.52 + 0.05 * float((h >> 16) % 6)))   # 落得快：里头的在往下掉，外头的正往上掀，看得出是一道浪推出去
			ups[-1]["dull"] = true
		x += 70.0 if big else 52.0
		i += 1
	ups.sort_custom(func(p, q): return p.p.y < q.p.y)
	return ups


## 扇形地上那一片沙：靠尖的用小块、往外用大块。和预警的实底一样按「朝右」排一次，之后整块转过去用
func _fan_floor(kind: String, L: float, w: float) -> Array:
	var nm: String = "%s %d %.3f" % [kind, int(L), w]
	if forms.has(nm):
		return forms[nm]
	var o: Array = []
	for z in [["s_dab", 26.0, L * 0.4, 26.0, 17.0], ["l_pit", L * 0.36, L, 46.0, 32.0]]:
		var m := Vector2(CELLS[z[0]][2], CELLS[z[0]][3])   # 一块的半宽半高（世界像素 = 纹素 × 2 ÷ 2）
		var l: Array = []
		var x: float = float(z[1])
		var i := 0
		while x < float(z[2]) - m.x * 0.5:
			var half: float = x * (w if kind == "cone" else w / L)
			var n: int = maxi(1, ceili(2.0 * half / float(z[4])))
			for j in n:
				var h: int = _h(7 + i * 31, j)
				var k: float = clampf(1.0 - m.y * 0.8 / half, 0.0, 1.0)
				var u: float = minf((x + 0.5 * float(z[3]) * (float((h >> 4) % 17) / 16.0 - 0.5)) / L, 1.0 - m.x * 0.8 / L)
				l.append([_in_fan(kind, L, w, u, clampf((float(j) + 0.5 + 0.7 * (float((h >> 9) % 19) / 18.0 - 0.5)) / float(n) * 2.0 - 1.0, -k, k)), u, h])
			x += float(z[3])
			i += 1
		o.append(_layer(z[0], l, func(q): return _reach(clampf((float(q[1]) - 0.15) / 0.85, 0.0, 1.0), FAN_T),
			func(q): return 0.42 + 0.26 * clampf(1.25 * _soft(q[0], 70.0, 5) - 0.1 + 0.12 * float((int(q[2]) >> 14) % 83) / 82.0, 0.0, 1.0)))
	forms[nm] = o
	return o


## 沙从尖上往外整片炸过去：过去与未来的扇（kind "cone"，w 半角）、沙漏的半个三角（"tri"，w 底边一半）
func fan(kind: String, c: Vector2, a: float, L: float, w: float) -> void:
	if sheet() == null:
		return
	var key: String = _fan_key(kind, c, a)
	var ups: Array = ready[key] if ready.has(key) else _fan_ups(kind, c, a, L, w)
	ready.erase(key)
	rows.append({"who": "lion", "own": false, "t0": g.t, "end": 0.95, "ups": ups, "dabs": [], "fan": _fan_floor(kind, L, w), "c": c, "a": a})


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
		keep.append(r)
		if r.has("cut"):
			var tc: float = float(r.cut) - float(r.t0)
			r.ups = r.ups.filter(func(b): return float(b.t) <= tc)
			r.dabs = r.dabs.filter(func(b): return float(b[0]) <= tc)
		var lit: Color = Look.actor_mod(g, r.c if r.has("c") else g.ppos) * Look.enemy_k()
		r["lit"] = lit
		if r.has("fan"):
			cv.draw_set_transform(r.c, r.a, Vector2.ONE)
			for z in r.fan:
				_floor(cv, z, t, lit)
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
	_quads(cv, P, U, C)
	for r in rows:
		_ups(cv, r.ups, now - float(r.t0), r.lit)

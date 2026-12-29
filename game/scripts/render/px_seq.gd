extends RefCounted
## 照原来的先后成批画美术像素格（docs/50 §54.31）：大小可以混着，画出来和按同样先后逐个 draw_rect 逐像素相同，只是整批一次交。
## px_cells 的 spray / flush 先画 1 格的再画 2 格的，叠在一起的格子先后会变；已经定稿、一个像素都不许动的画面用这个。
## 每个方块四个角连着存（左上、右上、右下、左下），下标表按格数档存着反复用。

const TriBatch = preload("res://scripts/render/tri_batch.gd")
const PxCells = preload("res://scripts/render/px_cells.gd")
const PX := 2.0        # 1 美术像素 = 2 世界像素（game.PX）
const CHUNK := 2048    # 一次最多交几格，同 px_cells

static var _ix := {}   # 格数档 → 下标表

var p := PackedVector2Array()
var c := PackedColorArray()
var hot := PackedVector2Array()   # 刚才那次 spray 里白芯颗粒的偏移（没取整），由调用方送进发光层


## 按先后交掉。画布上的先后和同一时刻的 draw_* 一致；_tbb 里还攒着图形时，调用方先 tb_flush
func flush(ci: RID) -> void:
	var n: int = p.size() / 4
	if n == 0:
		return
	if PxCells.tap != null:
		for i in n:
			PxCells.tap.call(PackedVector2Array([p[i * 4]]), PackedColorArray([c[i * 4]]), p[i * 4 + 1].x - p[i * 4].x)
	var i := 0
	while i < n:
		var m: int = mini(n - i, CHUNK)
		var a: PackedVector2Array = p if m == n else p.slice(i * 4, (i + m) * 4)
		var b: PackedColorArray = c if m == n else c.slice(i * 4, (i + m) * 4)
		var cap: int = 64
		while cap < m:
			cap *= 2
		a.resize(cap * 4)   # 补的格子四个角都在原点，画不出东西
		b.resize(cap * 4)
		TriBatch.n_sub += 1
		RenderingServer.canvas_item_add_triangle_array(ci, _index(cap), a, b)
		i += m
	p = PackedVector2Array()
	c = PackedColorArray()


static func _index(cap: int) -> PackedInt32Array:
	var ix = _ix.get(cap)
	if ix == null:
		ix = PackedInt32Array()
		ix.resize(cap * 6)
		for i in cap:
			var k: int = i * 6
			var v: int = i * 4
			ix[k] = v
			ix[k + 1] = v + 1
			ix[k + 2] = v + 2
			ix[k + 3] = v
			ix[k + 4] = v + 2
			ix[k + 5] = v + 3
		_ix[cap] = ix
	return ix


# ================================================================ 怪物崩解喷散（ult_px_* 各自的 _draw_sprays）

## 每颗不随时间变的量，一次喷散算一遍：[横向速度, 纵向速度（没压扁）, 起跳速度, 落地时刻, 最晚落地, 存货]。
## 全用双精度、照原式的先后乘，和原来逐帧现算的结果一位不差。m1000 = 能天使那份哈希（取三位小数）
static func tab(out: Vector2, n: int, sd: int, k: float, spread: float, v0: float, v1: float, m1000 := false) -> Array:
	var cx := PackedFloat64Array()
	var sy := PackedFloat64Array()
	var vh := PackedFloat64Array()
	var tl := PackedFloat64Array()
	cx.resize(n)
	sy.resize(n)
	vh.resize(n)
	tl.resize(n)
	var a0: float = out.angle()
	var h1: int = (sd * 19349663) ^ (71 * 83492791)
	var h2: int = (sd * 19349663) ^ (72 * 83492791)
	var h3: int = (sd * 19349663) ^ (73 * 83492791)
	var tm := 0.0
	for q in n:
		var x: int = q * 73856093
		var u1: float = float(((x ^ h1) & 0xFFFF) % 1000) / 1000.0 if m1000 else float((x ^ h1) & 0xFFFF) / 65535.0
		var u2: float = float(((x ^ h2) & 0xFFFF) % 1000) / 1000.0 if m1000 else float((x ^ h2) & 0xFFFF) / 65535.0
		var u3: float = float(((x ^ h3) & 0xFFFF) % 1000) / 1000.0 if m1000 else float((x ^ h3) & 0xFFFF) / 65535.0
		var ang: float = a0 + (u1 - 0.5) * spread
		var spd: float = (v0 + v1 * u2) * k
		var h: float = 30.0 + 60.0 * u3
		var land: float = 2.0 * h / 260.0
		cx[q] = cos(ang) * spd
		sy[q] = sin(ang) * spd
		vh[q] = h
		tl[q] = land
		tm = maxf(tm, land)
	return [cx, sy, vh, tl, tm, {}]


## 四阶本色轮着用的顶点色（每颗 4 个角），透明度 al
static func _tint(n: int, col: Color, al: float) -> PackedColorArray:
	var o := PackedColorArray()
	for k: Color in [col.lightened(0.45), col.lightened(0.15), col, col.darkened(0.3)]:
		k.a = al
		o.append_array(PackedColorArray([k, k, k, k]))
	while o.size() < n * 4:
		o.append_array(o.duplicate())
	o.resize(n * 4)
	return o


## 一次喷散排进来。base 原点；whole = 原点加偏移之后再对齐格子（能天使），否则 base 已对齐、只对齐偏移。
## is_hot = 头两拍，每三颗一颗白芯
func spray(t: Array, base: Vector2, age: float, col: Color, al: float, is_hot: bool, whole := false) -> void:
	var cx: PackedFloat64Array = t[0]
	var n: int = cx.size()
	var st: Dictionary = t[5]
	var tm: float = minf(age, 0.9)
	hot = PackedVector2Array()
	# 颜色：0.9 秒前只有「有白芯」「没白芯」两份，之后每帧变淡
	if is_hot or al != 1.0:
		var b: PackedColorArray = _tint(n, col, al)
		if is_hot:
			var w := Color(1.0, 1.0, 1.0, al)
			for q in range(0, n, 3):
				var j: int = q * 4
				b[j] = w
				b[j + 1] = w
				b[j + 2] = w
				b[j + 3] = w
		c.append_array(b)
	else:
		if not st.has("c"):
			st.c = _tint(n, col, 1.0)
		c.append_array(st.c)
	# 位置：都落地以后不再动，存着
	var rest: bool = tm >= float(t[4]) and not is_hot
	if rest and st.has("p") and st.base == base:
		p.append_array(st.p)
		return
	var sy: PackedFloat64Array = t[1]
	var vh: PackedFloat64Array = t[2]
	var tl: PackedFloat64Array = t[3]
	var o := PackedVector2Array()
	o.resize(n * 4)
	var j := 0
	for q in n:
		var tt: float = tl[q]
		var hgt := 0.0
		if tm < tt:
			tt = tm
			hgt = maxf(0.0, vh[q] * tt - 130.0 * tt * tt)
		var off := Vector2(cx[q] * tt, sy[q] * tt * 0.72 - hgt)
		var a: Vector2 = ((base + off) / 2.0).round() * 2.0 if whole else base + (off / 2.0).round() * 2.0
		var s: float = PX if q % 3 == 2 else PX * 2.0
		o[j] = a
		o[j + 1] = Vector2(a.x + s, a.y)
		o[j + 2] = Vector2(a.x + s, a.y + s)
		o[j + 3] = Vector2(a.x, a.y + s)
		j += 4
		if is_hot and q % 3 == 0:
			hot.append(off)
	p.append_array(o)
	if rest:
		st.p = o
		st.base = base

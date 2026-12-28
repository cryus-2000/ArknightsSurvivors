extends RefCounted
## 成批画美术像素格（docs/449 §4）：一格只记「左上角 + 颜色」，提交时由引擎原生变换出另外三个角，配一张按格数档缓存的下标表，
## 一次 canvas_item_add_triangle_array 画完。每格只剩两次数组追加，不再逐格展开六个顶点、逐格过四层函数。
## 不用逐格取整：世界层是 1 像素 = 1 美术像素的低分辨率画布（render/optical.gd），边长一格的小方块不论落在哪儿都正好盖住一个像素，
## 和先取整到格子再画是同一个像素。大面（斩线、冲击环）直接画多边形，硬边由同一张画布切出来。
## 画质「低」没有这张画布：flush 时给格子补上取整，大面改成逐行填（lens 的 hard、band_rows）。
## 先后：flush 时先交 w._tbb 里攒着的图形，再画 1 格的，最后画 2 格的；要让图形压在格子上面，先 flush 再往 _tbb 里加。

const TriBatch = preload("res://scripts/render/tri_batch.gd")

static var _idx := {}          # 格数档 → 下标表
static var _pad_p := PackedVector2Array()
static var _pad_c := PackedColorArray()
static var _dirs := {}         # 段数 → 单位方向
static var _bix := {}          # Vector2i(段数, 环带条数) → 下标表
static var _lens := {}         # 收尖指数 → 单位梭形的三角形列表
static var _ln := PackedVector2Array()   # (0,0)、(1,0)、(2,0)……
static var tap = null          # 只给快检用：Callable(左上角, 颜色, 边长)，接住 quads 要交的每一批（tests/render_perf_test）

var g
var p1 := PackedVector2Array()   # 边长 1 格：左上角（世界坐标）
var c1 := PackedColorArray()
var p2 := PackedVector2Array()   # 边长 2 格
var c2 := PackedColorArray()
var gp := PackedVector2Array()   # 发光点候选（左上角、颜色），emit 时一起排进发光层
var gc := PackedColorArray()


## n 个同色。不按个数缓存：个数各不相同，最坏会攒下十几 MB
static func solid(n: int, col: Color) -> PackedColorArray:
	var c := PackedColorArray()
	c.resize(n)
	c.fill(col)
	return c


## 一组 1 格的同色点：模板（美术像素坐标）× 变换
func put(tpl: PackedVector2Array, xf: Transform2D, col: Color) -> void:
	p1.append_array(xf * tpl)
	c1.append_array(solid(tpl.size(), col))


## 一组 1 格的点，逐点颜色
func put_cols(tpl: PackedVector2Array, xf: Transform2D, cols: PackedColorArray) -> void:
	p1.append_array(xf * tpl)
	c1.append_array(cols)


## 一条细线：第 i0 … i1 - 1 个采样点，第 i 个落在 o + v × i（世界坐标），每点一格。
## 细线不能走多边形：低分辨率画布的顶点会吸到像素上，一格宽的斜四边形两条长边可能吸到一起，线就断成虚线、甚至整条不见（12-22）
func run(o: Vector2, v: Vector2, i0: int, i1: int, col: Color, glow := false) -> void:
	i0 = maxi(i0, 0)
	if i1 <= i0:
		return
	var k: int = _ln.size()
	if k < i1:
		_ln.resize((i1 + 255) / 256 * 256)
		while k < _ln.size():
			_ln[k] = Vector2(k, 0.0)
			k += 1
	var p: PackedVector2Array = Transform2D(v, Vector2.ZERO, o) * _ln.slice(i0, i1)
	var c: PackedColorArray = solid(i1 - i0, col)
	p1.append_array(p)
	c1.append_array(c)
	if glow:
		gp.append_array(p)
		gc.append_array(c)


## 一张算好的图案 [位置, 颜色, 发光点, 发光色]（tab_of 的结果）摆到 base；fg = 整张涂成一个颜色（冲击帧剪影，不发光）
func put_tab(t: Array, base: Vector2, fg = null) -> void:
	var xf := Transform2D(0.0, base)
	if fg != null:
		put(t[0], xf, fg)
		return
	put_cols(t[0], xf, t[1])
	gp.append_array(xf * (t[2] as PackedVector2Array))
	gc.append_array(t[3])


## 逐格清单 [x, y, 颜色, 发光 bool / 不透明度 float]（美术像素坐标，边长都是 1 格）→ 可反复平移的图案
static func tab_of(lst: Array, px: float) -> Array:
	var p := PackedVector2Array()
	var cs := PackedColorArray()
	var g_p := PackedVector2Array()
	var g_c := PackedColorArray()
	for q in lst:
		var v: Vector2 = Vector2(q[0], q[1]).round() * px
		var c: Color = q[2]
		if not (q[3] is bool):
			c.a = float(q[3])
		elif q[3]:
			g_p.append(v)
			g_c.append(c)
		p.append(v)
		cs.append(c)
	return [p, cs, g_p, g_c]


## 当帧才算的逐格清单直接进批（格式同 tab_of，第 5 项可选 = 边长几格）
func list(lst: Array, base: Vector2) -> void:
	var px: float = g.PX
	for q in lst:
		var p: Vector2 = base + Vector2(q[0], q[1]).round() * px
		var c: Color = q[2]
		if not (q[3] is bool):
			c.a = float(q[3])
		elif q[3]:
			gp.append(p)
			gc.append(c)
		if q.size() > 4 and float(q[4]) > 1.0:
			p2.append(p)
			c2.append(c)
		else:
			p1.append(p)
			c1.append(c)


## 把攒着的发光点排进发光层，最多 cap 个、亮度 k；返回用掉几个。先画的先占名额，同旧写法
## （试过整批平均抽稀：冲击帧整屏压暗时刀身上露出一串等距白点，12-22 退回）
func emit(cap: int, k: float) -> int:
	var m := 0
	if cap > 0 and g.optical_on:
		m = mini(gp.size(), cap)
		var px: float = g.PX
		for i in m:
			var c: Color = gc[i]
			g.glow_next.append([(gp[i] / px).round() * px, px, Color(c.r, c.g, c.b, k)])   # 发光层不一定是低分辨率画布，对齐到格子
	gp = PackedVector2Array()
	gc = PackedColorArray()
	return m


func flush(w) -> void:
	w.tb_flush()
	if p1.is_empty() and p2.is_empty():
		return
	if not g.optical_lo:   # 画质「低」：世界直接画进窗口，没有那张画布帮忙对齐，转过角度的格子要自己吸到整格上
		p1 = _grid(p1, g.PX)
		p2 = _grid(p2, g.PX)
	var ci: RID = g.wcv.get_canvas_item()
	if not p1.is_empty():
		quads(ci, p1, c1, g.PX)
		p1 = PackedVector2Array()
		c1 = PackedColorArray()
	if not p2.is_empty():
		quads(ci, p2, c2, g.PX * 2.0)
		p2 = PackedVector2Array()
		c2 = PackedColorArray()


static func _grid(p: PackedVector2Array, px: float) -> PackedVector2Array:
	for i in p.size():
		p[i] = (p[i] / px).round() * px
	return p


const CHUNK := 2048   # 一次最多交几格（docs/50 §54.14）

## 左上角 tl、颜色 col、边长 sz（世界像素）的一批小方块。会往 tl / col 尾部补透明格凑到档位，调用方用完即弃
static func quads(ci: RID, tl: PackedVector2Array, col: PackedColorArray, sz: float) -> void:
	if tl.is_empty():
		return
	if tap != null:
		tap.call(tl, col, sz)
	var n: int = tl.size()
	if n <= CHUNK:
		var q: Array = _corners(tl, col, sz)
		TriBatch.n_sub += 1
		RenderingServer.canvas_item_add_triangle_array(ci, q[0], q[1], q[2])
		return
	var i := 0
	while i < n:   # 大批切成几段按原先后交：下标表只要备到一段那么大（一万多格的表现算要两三毫秒，正好落在炸开那一帧）
		var q2: Array = _corners(tl.slice(i, i + CHUNK), col.slice(i, i + CHUNK), sz)
		TriBatch.n_sub += 1
		RenderingServer.canvas_item_add_triangle_array(ci, q2[0], q2[1], q2[2])
		i += CHUNK


## 同 quads，存成网格反复用（位置相对图形自己的原点）；没有格子 = null
static func mesh_of(tl: PackedVector2Array, col: PackedColorArray, sz: float) -> ArrayMesh:
	if tl.is_empty():
		return null
	var q: Array = _corners(tl, col, sz)
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_INDEX] = q[0]
	a[Mesh.ARRAY_VERTEX] = q[1]
	a[Mesh.ARRAY_COLOR] = q[2]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## [下标, 顶点, 颜色]：格子补到档位（64、96、128、192……），下标表按档位存着反复用
static func _corners(tl: PackedVector2Array, col: PackedColorArray, sz: float) -> Array:
	var n: int = tl.size()
	var cap: int = 64
	while cap < n:
		if cap + cap / 2 >= n:
			cap += cap / 2
			break
		cap *= 2
	var left: int = cap - n
	if left > 0:
		if _pad_p.size() < left:
			_pad_p.resize(cap)
			_pad_p.fill(Vector2.ZERO)
			_pad_c.resize(cap)
			_pad_c.fill(Color(0, 0, 0, 0))
		tl.append_array(_pad_p.slice(0, left))
		col.append_array(_pad_c.slice(0, left))
	var ix = _idx.get(cap)
	if ix == null:
		ix = _mk_idx(cap)
		_idx[cap] = ix
	var pts := PackedVector2Array()
	pts.append_array(tl)
	pts.append_array(Transform2D(0.0, Vector2(sz, 0.0)) * tl)
	pts.append_array(Transform2D(0.0, Vector2(sz, sz)) * tl)
	pts.append_array(Transform2D(0.0, Vector2(0.0, sz)) * tl)
	var cs := PackedColorArray()
	for _k in 4:
		cs.append_array(col)
	return [ix, pts, cs]


static func _mk_idx(cap: int) -> PackedInt32Array:
	var ix := PackedInt32Array()
	ix.resize(cap * 6)
	var k := 0
	for i in cap:
		ix[k] = i
		ix[k + 1] = i + cap
		ix[k + 2] = i + cap * 2
		ix[k + 3] = i
		ix[k + 4] = i + cap * 2
		ix[k + 5] = i + cap * 3
		k += 6
	return ix


## 段数 seg 的单位方向（第 q 个 = 角度 q × TAU / seg）
static func dirs(seg: int) -> PackedVector2Array:
	var d: PackedVector2Array = _dirs.get(seg, PackedVector2Array())
	if d.is_empty():
		d.resize(seg)
		for q in seg:
			d[q] = Vector2.from_angle(q * TAU / seg)
		_dirs[seg] = d
	return d


## 几条同心椭圆环带一次画完：edges = 从外到里的半径（世界像素，比 cols 多一个），第 i 条 = edges[i] → edges[i + 1]、颜色 cols[i]；sy 纵向压扁
static func bands(ci: RID, c: Vector2, edges: Array, cols: Array, sy: float, seg := 128) -> void:
	var u: PackedVector2Array = dirs(seg)
	var nb: int = cols.size()
	var key := Vector2i(seg, nb)
	var ix = _bix.get(key)
	if ix == null:
		ix = PackedInt32Array()
		for b in nb:
			var o: int = b * 2 * seg
			for q in seg:
				var q1: int = (q + 1) % seg
				ix.append_array(PackedInt32Array([o + q, o + seg + q, o + q1, o + seg + q, o + q1, o + seg + q1]))
		_bix[key] = ix
	var pts := PackedVector2Array()
	var cs := PackedColorArray()
	for b in nb:
		for k in 2:
			var r: float = maxf(0.0, float(edges[b + k]))
			pts.append_array(Transform2D(Vector2(r, 0.0), Vector2(0.0, r * sy), c) * u)
		cs.append_array(solid(seg * 2, cols[b]))
	TriBatch.n_sub += 1
	RenderingServer.canvas_item_add_triangle_array(ci, ix, pts, cs)


## bands 的逐行版（画质「低」用）：每行左右各一段，按格子中心算进不进、边对齐到整格 G。进 tb（world._tbb）
static func band_rows(tb, c: Vector2, edges: Array, cols: Array, sy: float, G: float) -> void:
	var pts := PackedVector2Array()
	var cs := PackedColorArray()
	var c6: Array = cols.map(func(x): return solid(6, x))
	var r0: float = edges[0]
	var y: float = floorf((c.y - r0 * sy) / G) * G
	while y < c.y + r0 * sy:
		var q: float = pow((y + G * 0.5 - c.y) / sy, 2.0)
		var w0: float = sqrt(maxf(0.0, r0 * r0 - q))
		for b in cols.size():
			var r: float = maxf(0.0, float(edges[b + 1]))
			var w1: float = sqrt(maxf(0.0, r * r - q))
			for s in ([-1.0, 1.0] if w1 > 0.0 else [0.0]):   # 这一行碰不到里圈 = 整段连着
				var xa: float = ceilf((c.x + (-w0 if s <= 0.0 else w1)) / G - 0.5) * G
				var xb: float = ceilf((c.x + (w0 if s >= 0.0 else -w1)) / G - 0.5) * G
				if xb > xa:
					pts.append_array(PackedVector2Array([Vector2(xa, y), Vector2(xb, y), Vector2(xb, y + G), Vector2(xa, y), Vector2(xb, y + G), Vector2(xa, y + G)]))
					cs.append_array(c6[b])
			if w1 <= 0.0:
				break
			w0 = w1
		y += G
	tb.pts.append_array(pts)
	tb.cols.append_array(cs)


## 梭形斩线：中心 c、方向 d、半长 L、最宽处半宽 h（世界像素）；宽度按 sin(πu)^e 往两头收尖。进 tb（world._tbb）。
## hard = 逐行填、按格子中心算进不进（画质「低」用，见文件头）
static func lens(tb, c: Vector2, d: Vector2, L: float, h: float, col: Color, e: float, hard := false) -> void:
	var t: PackedVector2Array = _lens.get(e, PackedVector2Array())
	if t.is_empty():
		const N := 48
		var a := Vector2(-1.0, 0.0)   # 上一段的上沿点（下沿点是它的镜像）
		for i in range(1, N + 1):
			var u: float = (1.0 - cos(PI * i / N)) * 0.5   # 两头密、中间疏
			var b := Vector2(2.0 * u - 1.0, pow(maxf(0.0, sin(PI * u)), e))
			var a2 := Vector2(a.x, -a.y)
			var b2 := Vector2(b.x, -b.y)
			t.append_array(PackedVector2Array([a, a2, b2, a, b2, b]))
			a = b
		_lens[e] = t
	var p: PackedVector2Array = Transform2D(d * L, Vector2(-d.y, d.x) * h, c) * t
	if hard:
		p = _lens_rows(p, h, 2.0)
	tb.pts.append_array(p)
	tb.cols.append_array(solid(p.size(), col))


## 摆好的梭形（每段六个点：上沿起、下沿起、下沿止 …… 上沿止）→ 一行一条、边对齐到整格 G 的三角形列表
static func _lens_rows(p: PackedVector2Array, h: float, G: float) -> PackedVector2Array:
	var a: Vector2 = p[0]
	var z: Vector2 = p[p.size() - 1]
	var top: float = floorf((minf(a.y, z.y) - h) / G) * G
	var n: int = ceili((maxf(a.y, z.y) + h - top) / G) + 1
	var lo := PackedFloat64Array()
	var hi := PackedFloat64Array()
	lo.resize(n)
	hi.resize(n)
	lo.fill(INF)
	hi.fill(-INF)
	for i in range(0, p.size(), 6):
		for k in 2:   # 上沿 i → i + 5，下沿 i + 1 → i + 2
			var u: Vector2 = p[i + k]
			var v: Vector2 = p[i + 5 - 3 * k]
			if u.y == v.y:
				continue
			var sl: float = (v.x - u.x) / (v.y - u.y)
			for r in range(ceili((minf(u.y, v.y) - top) / G - 0.5), ceili((maxf(u.y, v.y) - top) / G - 0.5)):
				var x: float = u.x + (top + (r + 0.5) * G - u.y) * sl
				if x < lo[r]:
					lo[r] = x
				if x > hi[r]:
					hi[r] = x
	var out := PackedVector2Array()
	for r in n:
		if hi[r] < lo[r]:
			continue
		var xa: float = ceilf(lo[r] / G - 0.5) * G
		var xb: float = ceilf(hi[r] / G - 0.5) * G
		if xb > xa:
			var y: float = top + r * G
			out.append_array(PackedVector2Array([Vector2(xa, y), Vector2(xb, y), Vector2(xb, y + G), Vector2(xa, y), Vector2(xb, y + G), Vector2(xa, y + G)]))
	return out


# ================================================================ 几个终结技共用的点云

static func hf(x: int, y: int, k: int) -> float:
	return float(((x * 73856093) ^ (y * 19349663) ^ (k * 83492791)) & 0xFFFF) / 65535.0


## 怪物崩解喷散（ult_px_* 的 _draw_sprays）里每颗不随时间变的量：[水平速度（含压扁）, 起跳速度, 落地时刻, 最晚落地, spray 的存货]
## out 主方向、n 颗数、sd 散布种子、k 倍率；spread 张角、v0 / v1 速度下限与幅度、sq 压扁
static func spray_tab(out: Vector2, n: int, sd: int, k: float, spread: float, v0: float, v1: float, sq: float) -> Array:
	var v := PackedVector2Array()
	var vh := PackedFloat32Array()
	var tl := PackedFloat32Array()
	var a0: float = out.angle()
	var tm := 0.0
	for q in n:
		var ang: float = a0 + (hf(q, sd, 71) - 0.5) * spread
		var spd: float = (v0 + v1 * hf(q, sd, 72)) * k
		var h: float = 30.0 + 60.0 * hf(q, sd, 73)
		v.append(Vector2(cos(ang) * spd, sin(ang) * spd * sq))
		vh.append(h)
		tl.append(2.0 * h / 260.0)
		tm = maxf(tm, tl[q])
	return [v, vh, tl, tm, {}]


## 画一批喷散：base 已对齐格子的原点（世界坐标），col 怪物本色（四阶轮着用），al 透明度，is_hot = 每三颗一颗白芯（发光）。
## 落地的颗粒不再动，位置存着；颜色只在透明度 / 白芯变的那一拍重排（docs/50 §54.14）
func spray(tab: Array, base: Vector2, age: float, col: Color, al: float, is_hot: bool) -> void:
	var v: PackedVector2Array = tab[0]
	var tl: PackedFloat32Array = tab[2]
	var t: float = minf(age, 0.9)
	var px: float = g.PX
	var n: int = v.size()
	var st: Dictionary = tab[4]
	if st.get("al", -1.0) != al or st.hot != is_hot or st.col != col:
		var cols: Array = [Color(col.lightened(0.45), al), Color(col.lightened(0.15), al), Color(col, al), Color(col.darkened(0.3), al)]
		var a := PackedColorArray()
		var b := PackedColorArray()
		for q in n:
			if q % 3 == 2:
				a.append(cols[q % 4])
			else:
				b.append(Color(1, 1, 1, al) if is_hot and q % 3 == 0 else cols[q % 4])
		st.al = al
		st.hot = is_hot
		st.col = col
		st.c1 = a
		st.c2 = b
	c1.append_array(st.c1)
	c2.append_array(st.c2)
	var fin = st.get("fin")
	if fin == null:   # 每颗落地后的位置
		fin = PackedVector2Array()
		var f1 := PackedVector2Array()
		var f2 := PackedVector2Array()
		for q in n:
			var o: Vector2 = (v[q] * tl[q]).round() * px
			fin.append(o)
			if q % 3 == 2:
				f1.append(o)
			else:
				f2.append(o)
		st.fin = fin
		st.f1 = f1
		st.f2 = f2
	if t >= float(tab[3]) and not is_hot:
		var xf := Transform2D(0.0, base)
		p1.append_array(xf * (st.f1 as PackedVector2Array))
		p2.append_array(xf * (st.f2 as PackedVector2Array))
		return
	var vh: PackedFloat32Array = tab[1]
	var dr: float = 130.0 * t * t
	for q in n:
		var p: Vector2
		if t < tl[q]:
			p = v[q] * t
			p.y -= maxf(0.0, vh[q] * t - dr)
			p = base + p.round() * px
		else:
			p = base + fin[q]
		var m: int = q % 3
		if m == 2:
			p1.append(p)
		else:
			p2.append(p)
			if m == 0 and is_hot:
				gp.append(p)
				gc.append(Color(1, 1, 1, al))

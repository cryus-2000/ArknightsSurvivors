extends RefCounted
## 「萨米的意志」的画面（照原作改，12-23 用户定稿，docs/448 §11）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作它只有四样东西：黑根亮尖、斜着砸下来的冰凌；从四面窜来缠人的冰冻枝条（自然涌动）；绕身的寒风；蓝冰里的一双星星眼。
## 本作多出来的招都从这四样里长：冰藤环生（雪震）= 脚下窜出一圈枝条，雪浪 = 枝条在雪底下往前拱，冰藤蔓行（冰河）= 两股冰藤拧着往南爬、一簇簇蓝冰顶着藤走，
## 鹿角 = 藤分叉，冰峰 = 它身上那种蓝冰刺从地里捅出来，寒息 = 绕身的风吹出去，注视（本体压迫）= 那双眼睛看过来。
## 小件烘在 fx/will/canon.png（tools/sami_will_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## 伤人的范围都描到判定边：线外面最多再有 4 像素（docs/38 §1.9）；不伤人的藤描灰蓝边（Vine.soft）。线形判定是两头圆的长条，半宽 wid + 12，量的是脚上 14 像素那一点，落到地上整条往南挪 14（telegraph.hits_leader）。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。


const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const Fill = preload("res://themes/sami/mech/warn_fill.gd")
const Hit = preload("res://scripts/render/canon/canon_hit.gd")

const PX := 2.0

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"spear_l": [0, 0, 38, 78, 3],
	"spear_m": [114, 0, 30, 58, 3],
	"spear_s": [204, 0, 22, 40, 3],
	"chip": [270, 0, 10, 10, 8],
	"lump": [270, 10, 16, 12, 8],
	"eye": [398, 0, 35, 41, 4],
	"flare": [538, 0, 76, 7, 2],
	"stake": [0, 78, 44, 56, 6],
	"hit": [264, 78, 63, 54, 8],
	"vine_o": [0, 134, 24, 24, 32],
	"vine_b": [0, 158, 24, 24, 32],
	"tip_o": [0, 182, 28, 28, 16],
	"tip_b": [0, 210, 28, 28, 16],
	"crys": [448, 182, 38, 34, 4],
	"root": [600, 182, 56, 50, 2],
	"sprout": [0, 238, 48, 54, 12],
	"coil": [0, 296, 52, 40, 4],
	"coil_b": [208, 296, 52, 40, 1],
	"coil_w": [260, 296, 52, 40, 1],
	"burrow": [312, 296, 60, 34, 1],
	"splash": [372, 296, 90, 40, 4],
	"twig": [0, 336, 24, 24, 32],
	"thick": [0, 360, 60, 64, 12],
	"stick": [0, 424, 28, 28, 16],
	"heap_c": [448, 424, 38, 14, 4],
	"heap_p": [448, 438, 66, 18, 4],
	"felled": [0, 464, 46, 46, 9],
	"peak": [414, 464, 66, 66, 4],
	"slide": [0, 530, 104, 300, 6],
	"wave_a": [0, 830, 76, 76, 9],
	"wave_b": [0, 906, 76, 76, 9],
	"wave_c": [0, 982, 76, 76, 9],
	"gust": [0, 1058, 64, 64, 10],
	"puff": [0, 1122, 64, 36, 12],
	"plume": [0, 1158, 64, 58, 12],
	"gaze": [0, 1216, 120, 64, 6],
	"spill": [0, 1280, 66, 28, 3],
	"fat_o": [0, 1308, 24, 24, 16],
	"fat_b": [384, 1308, 24, 24, 16],
	"rut": [0, 1332, 88, 64, 3],
	"wind": [264, 1332, 50, 92, 5],
	"seam": [514, 1332, 50, 92, 5],
}

const SIZE := Vector2(768, 1424)

const STEP: Array[Vector2i] = [Vector2i(11, 0), Vector2i(10, 4), Vector2i(8, 8), Vector2i(4, 10), Vector2i(0, 11), Vector2i(-4, 10), Vector2i(-8, 8), Vector2i(-10, 4),
	Vector2i(-11, 0), Vector2i(-10, -4), Vector2i(-8, -8), Vector2i(-4, -10), Vector2i(0, -11), Vector2i(4, -10), Vector2i(8, -8), Vector2i(10, -4)]

const TIP := {   # 冰凌的尖在格子里哪一点
	"spear_l": [Vector2(30, 74), Vector2(27, 73), Vector2(32, 73)],
	"spear_m": [Vector2(23, 55), Vector2(21, 54), Vector2(25, 54)],
	"spear_s": [Vector2(16, 38), Vector2(15, 36), Vector2(17, 36)],
}

const TILT := [0.2967, 0.2269, 0.3665]   # 三种冰凌从竖直往右斜多少（17° / 13° / 21°），顺着自己的轴砸下来

const THICK_X := [21, 28, 30]            # 大丛的根在格子里的横坐标，三种

const FALL := 0.36                       # 冰凌看得见到砸进雪里几秒

const DROP := 420.0                      # 从多远砸下来

const GLOW := Color(1.3, 1.3, 1.3)       # 自己发亮的（星星眼、冰爆）：抵掉场地压暗

const GOLD := Color(0.957, 0.753, 0.306)
const GLARE := Color(0.42, 0.68, 1.2)    # 砸在雪上的冷光：和雪祀、木裂同一盏
const SPLAT := [Color8(58, 66, 118), Color8(120, 138, 196), Color8(226, 234, 252)]   # 溅开的：雪底下的暗蓝、压实的雪、碎雪

const SOFT := Color(3.0, 2.6, 2.2)      # 墨色 (14, 20, 30) 乘上去是灰蓝

const EYES := [Vector2(-26, -86), Vector2(14, -86)]   # 星星眼离脚下多远（脸朝右）：原骨骼里那块蓝冰哪个动作都不动，不用逐帧记


const WP := 4                            # 预警配色 mech_fx.WPAL[4]：深冷蓝实底、冰白边

const WARN_K := 0.5                      # 占半个屏幕的预警，实底压到五成（木裂 12-09 是四成）

const WARN_KA := 0.36                    # 雪崩四道连着，再淡一档

const RIM := Color(0.86, 0.95, 1.0)      # 判定边

const SOUTH := Vector2(0, 14)            # 线形判定落到地上往南挪这么多

const WAVE_R := 626.0                    # 雪浪最远打到 630

const LANE := 84.0                       # 雪道半宽（判定 86.7，will.gd _tick_aval 看 x0–x1）

var g
var hit                    # 命中质感（canon_hit.gd）：照地光、溅痕、碎冰粒

var tx: Texture2D

var sheet: Texture2D       # 大块预警的实底（warn_fill.gd）

var lit_on := false        # 场上有灯：按离灯多远压暗

var glow := GLOW

var fore: Array = []       # 这一帧要压在单位上面的 [画到哪, 取哪块, 颜色]：mid 里排好，front 里画

var body := Vector2.INF    # 本体脚下

var hits: Array = []       # 砸中的白爆 [落点, 出生 t, 哪一种, 是不是小根]

var chips: Array = []      # 冰碴 / 雪块 / 断藤 [起点, 初速, 出生 t, 哪一件, 图号, 颜色]；断藤的图号 = 从哪个方向转起 + 细的加 16

var mists: Array = []      # 雪沫 [脚下, 出生 t, 哪一件, 第几格起, 翻不翻, 往哪飘, 颜色]

var spills: Array = []     # 铺在地上的碎雪 [位置, 出生 t, 哪一种, 翻不翻, 留几秒]

var bits: Array = []       # 银凇的碎块 [贴图, 起点, 初速, 出生 t, 几秒落地, 转速]

var snaps: Array = []      # 正在从梢往根断的藤 {v, n, t0, t1}

var surges: Array = []     # 自然涌动 {op, vines, p, t1, hit, off}

var groves: Array = []     # 窜出来的一圈枝条 {l: [[位置, 出生 t, 随机数, 大丛, 翻不翻, 缩没缩完]…], t1, hit, seen, wait}（wait = 到 t1 自己窜满，不等预警）

var horns: Array = []      # 鹿角的一节 {v, lv, t0, t1, seen, hit}

var fells: Array = []      # 倒下来的银凇 {p, a, t0, t1, stood, hit, seen, h, fill, rim}

var slides: Array = []     # 雪崩的一道 {x, n, s, spd, t0, b, i, fill, ws}

var beams: Array = []      # 注视落下那一下 [起点, 长, 出生 t]

var glare := [-9.0, 0.0]   # 目光这一帧多亮 [时刻, 多亮]

var river := {}            # 冰藤蔓行 {t0, vines, top, fill, ws, n}

var wave := {}             # 雪浪 {t0, o, a, r, end, l: [[横着在哪 −1…1, 出生 t, 随机数]…], fill, ws, sp}

var breath := {}           # 寒息 {t0, o, a, half, fill, ws}

var hold := {}             # 雪浪、寒息的预警到点了、伤人的那张还没接上的一两帧：预警原样留着 {t, k, until}

var cover := false         # 这一帧有雪浪、雪崩压在队长身上：front 末尾把队长再画一遍

var risky: Array = []      # 这一帧还没到点、伤人的几道（崩落、鹿角、注视）[一头, 另一头, 半宽²]：雪沫落在上面就淡下来

var rope: Vine             # 本体脚下连到冰藤那一根

var rope_p := Vector2.INF

var rope_t := 0.0

var look_t := -9.0         # 星星眼上一次大亮

var wind_up := false       # 本体正要出手

var acted := -9.0          # 上一次大招出手

var kick_t := -9.0

var last_t := -1.0


## 一根藤：一节一节照 16 个方向拼，每节都落在像素格上；长到哪画到哪，整根一次提交
class Vine:
	var q: Vector2i                  # 长到哪（纹素）
	var d := 0                       # 朝哪个方向（22.5° 一格）
	var n := 0                       # 几节
	var fat := 0                     # 根上最粗的有几节
	var thin := 9999                 # 从第几节起换细的
	var lush := 22                   # 一百节里几节岔出小枝
	var sd := 0
	var run := 0.0                   # 边追边长的藤：攒着的节数
	var at: Array[Vector2i] = []     # 每节的接头
	var dirs := PackedInt32Array()
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var it := PackedInt32Array()     # 小枝（压在藤后面）
	var io := PackedInt32Array()     # 描边
	var ib := PackedInt32Array()     # 藤身
	var nt := PackedInt32Array([0])  # 长到第几节时有几根小枝（下标数）
	var idx := PackedInt32Array()    # 这一刻要画的：小枝、描边、藤身
	var c0 := 0                      # 描边从第几个下标起
	var c1 := 0                      # 藤身从第几个下标起
	var shown := 0
	var fork := -1                   # 下一根岔藤从第几节长出来（-1 = 不岔）
	var kids: Array = []             # 岔出去打卷的细藤：[从第几节岔的, 藤]，母藤过去一节它长一节
	var soft := false                # 不伤人的藤：描边不用墨色，用灰蓝

	func _init(a: Vector2, ang: float, s: int, th := 9999, ft := 0) -> void:
		q = Vector2i((a / PX).floor())
		d = posmod(roundi(ang * 8.0 / PI), 16)
		sd = s
		thin = th
		fat = ft
		at.append(q)
		_quad("tip_o", 0, q, Color.WHITE)   # 头两块留给梢头，长到哪挪到哪
		_quad("tip_b", 0, q, Color.WHITE)

	func tip() -> Vector2:
		return Vector2(q) * PX

	func _quad(cell: String, i: int, tl: Vector2i, c: Color, flip := false) -> PackedInt32Array:
		var r: Array = CELLS[cell]
		var b: int = pts.size()
		var s := Vector2(r[2], r[3])
		var u := Vector2(r[0] + r[2] * i, r[1])
		for o in [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]:
			pts.append((Vector2(tl) + o) * PX)
			uv.append((u + (Vector2(s.x - o.x, o.y) if flip else o)) / SIZE)
			col.append(c)
		return PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3])

	## 第 i 节用哪一格（最粗的那几节在 fat_o / fat_b 里，排法一样）
	func cell(i: int) -> int:
		return (0 if i < thin else 16) + absi(hash(Vector2i(sd, i))) % 2 * 8 + dirs[i] % 8

	## 朝 to（世界坐标）长一节，一次最多拐 turn 格
	func step(to: Vector2, turn: int, c: Color) -> void:
		var t := to / PX
		var best := INF
		var nd := d
		for k in range(-turn, turn + 1):
			var j := posmod(d + k, 16)
			var m: float = (Vector2(q + STEP[j]) - t).length_squared()
			if m < best:
				best = m
				nd = j
		go(nd, c)

	## 往 nd 那边长一节
	func go(nd: int, c: Color) -> void:
		d = posmod(nd, 16)
		dirs.append(d)
		var e: Vector2i = q + STEP[d]
		var a: Vector2i = q if d < 8 else e   # 反方向是同一格，两头对调
		var s: Vector2i = STEP[d % 8]
		var tl := a + Vector2i(floori(s.x * 0.5), floori(s.y * 0.5)) - Vector2i(12, 12)
		var i: int = cell(n)
		io.append_array(_quad("fat_o" if n < fat else "vine_o", i, tl, c * SOFT if soft else c))
		ib.append_array(_quad("fat_b" if n < fat else "vine_b", i, tl, c))
		var h: int = absi(hash(Vector2i(sd + 101, n)))
		if n > 0 and h % 100 < lush:   # 小枝朝前斜着岔出去，两边轮着长，有长有短；往另一边弯 = 左右翻
			var k: int = 2 + h / 128 % 2
			var long: int = 16 if h / 512 % 5 < 2 else 0
			if (n + sd) % 2 == 0:
				it.append_array(_quad("twig", long + posmod(d - k, 16), q - Vector2i(12, 12), c))
			else:
				it.append_array(_quad("twig", long + posmod(8 - d - k, 16), q - Vector2i(12, 12), c, true))
		nt.append(it.size())
		q = e
		n += 1
		at.append(q)

	## 画到第 k 节为止
	func show(k: int) -> void:
		k = clampi(k, 0, n)
		if k == shown:
			return
		shown = k
		for o in kids:
			o[1].show(k - o[0])
		if k == 0:
			idx.clear()
			return
		var dd: int = dirs[mini(k, n - 1)]
		var r: Array = CELLS.tip_o
		var o := [Vector2.ZERO, Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])]
		for i in 2:
			var u := Vector2(r[2] * dd, CELLS.tip_o[1] if i == 0 else CELLS.tip_b[1])
			for j in 4:
				pts[i * 4 + j] = (Vector2(at[k] - Vector2i(14, 14)) + o[j]) * PX
				uv[i * 4 + j] = (u + o[j]) / SIZE
				col[i * 4 + j] = col[col.size() - 1] * (SOFT if soft and i == 0 else Color.WHITE)
		idx = it.slice(0, nt[maxi(k - 1, 0)])
		c0 = idx.size()
		idx.append_array(PackedInt32Array([0, 1, 2, 0, 2, 3]))
		idx.append_array(io.slice(0, k * 6))
		c1 = idx.size()
		idx.append_array(ib.slice(0, k * 6))
		idx.append_array(PackedInt32Array([4, 5, 6, 4, 6, 7]))

	## 炸掉以后留在雪上的印子：只有藤身、没有描边，隔几节缺一节
	func gaps() -> PackedInt32Array:
		var a := PackedInt32Array()
		for i in shown:
			if absi(hash(Vector2i(sd + 7, i))) % 5 > 0:
				a.append_array(ib.slice(i * 6, i * 6 + 6))
		return a


func _init(game) -> void:
	g = game
	hit = Hit.new(game)


## ---- 小工具
## 受光查 world 每帧建的那张表，不逐件算
func _lit(p: Vector2) -> Color:
	return Look.actor_mod_lut(p) if lit_on else Color.WHITE


## 雪自己就亮：场地再暗也不压到八成以下
func _snow(p: Vector2) -> Color:
	var m := _lit(p)
	return Color(maxf(m.r, 0.82), maxf(m.g, 0.84), maxf(m.b, 0.88))


func _h(p: Vector2) -> int:
	return absi(hash(Vector2i(int(p.x), int(p.y))))


## 画在单位上面还是下面：在队长脚下以南的在上面；贴着本体、在它脚下以南的也在上面，除非队长就在旁边（会盖住他）
func _fore(p: Vector2) -> bool:
	var q: Vector2 = g.ppos
	return p.y > q.y + 4.0 or (p.y > body.y - 8.0 and p.y < body.y + 100.0 and absf(p.x - body.x) < 150.0 and (q.y - p.y > 90.0 or absf(p.x - q.x) > 90.0))


func _emit(dst: Rect2, src: Rect2, mod: Color, fwd: bool) -> void:
	if fwd:
		fore.append([dst, src, mod])
	else:
		g.wcv.draw_texture_rect_region(tx, dst, src, mod)


## 一格画到 p（foot = 格子里哪一点对准 p，按纹素）
func _spr(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, fwd := false) -> void:
	var c: Array = CELLS[cell]
	var tl: Vector2 = (p / PX).floor() - Vector2(c[2] - foot.x if flip else foot.x, foot.y)
	_emit(Rect2(tl * PX, Vector2(-c[2] if flip else c[2], c[3]) * PX), Rect2(c[0] + c[2] * i, c[1], c[2], c[3]), mod, fwd)


## 立在地上的一件：从雪里冒出 u（0–1）那么高，底边贴着地。挡着队长、挡着被藤缠住的队友的那几件半透明
func _stand(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, u := 1.0, top := false) -> void:
	var c: Array = CELLS[cell]
	var vis: float = float(c[3]) if u >= 1.0 else floorf(foot.y * maxf(u, 0.0))
	if vis < 1.0:
		return
	var up: float = minf(vis, foot.y)
	var fwd: bool = top or _fore(p)
	if fwd and (_hides(p, float(c[2]) * 0.6, up * PX) or _behind_mate(p)) or _on_held(p, fwd):
		mod.a *= 0.5
	var tl: Vector2 = (p / PX).floor() - Vector2(c[2] - foot.x if flip else foot.x, up)
	_emit(Rect2(tl * PX, Vector2(-c[2] if flip else c[2], vis) * PX), Rect2(c[0] + c[2] * i, c[1], c[2], vis), mod, fwd)


## 从雪里升起来、缩回去的一件：切口前头压着脚下那堆雪（和整张图里的同一堆），升满了换整张
func _rise(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, heap: String, flip := false, u := 1.0, top := false) -> void:
	_stand(cell, i, p, foot, mod, flip, u, top)
	if u > 0.0 and u < 1.0:
		_spr(heap, i % 4, p, Vector2(19, 10) if heap == "heap_c" else Vector2(33, 9), mod, flip, top or _fore(p))


## 脚下在 p、半宽 hw、高 h 的东西是不是正挡着队长
func _hides(p: Vector2, hw: float, h: float) -> bool:
	var q: Vector2 = g.ppos
	return absf(p.x - q.x) < hw + 14.0 and p.y > q.y - 4.0 and p.y - h < q.y - 12.0


## 脚下在 p 的东西是不是正立在被藤缠住、等人救的队友身前；fwd = 画在单位上面的，立在他身后也会盖住他
func _on_held(p: Vector2, fwd := false) -> bool:
	for s in surges:
		if s.hit >= 0.0 and s.off < 0.0 and absf(p.x - s.p.x) < 50.0 and p.y > s.p.y - (56.0 if fwd else 0.0) and p.y < s.p.y + 90.0:
			return true
	return false


## 画在单位上面的一件，是不是正盖着站在它前头的队友
func _behind_mate(p: Vector2) -> bool:
	for o in g.squad.ops:
		if not o.is_leader and o.pos != Vector2.INF and absf(o.pos.x - p.x) < 40.0 and o.pos.y >= p.y and o.pos.y < p.y + 56.0:
			return true
	return false


## 斜插着的一根冰凌（尖在 p）是不是正挡着队长：沿着它的中线，看从队长头顶到脚下这一段离他多近
func _bars(p: Vector2, cell: String, i: int) -> bool:
	var q: Vector2 = g.ppos
	var c: Array = CELLS[cell]
	var y0: float = maxf(p.y - float(c[3]) * PX, q.y - 78.0)
	var y1: float = minf(p.y, q.y)
	if y1 <= y0:
		return false
	var k: float = tan(TILT[i])
	var r: float = float(c[2]) * 0.4 + 14.0
	return p.x - k * (p.y - y1) > q.x - r and p.x - k * (p.y - y0) < q.x + r


func _tri(v: Vine, idx: PackedInt32Array, col: PackedColorArray) -> void:
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), idx, v.pts, col, v.uv, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## hot = 描边由墨色烧成冰白几成（要炸的枝条），gain = 藤身亮几倍
func _put(v: Vine, hot := 0.0, gain := 1.0) -> void:
	if v.shown <= 0:
		return
	for o in v.kids:
		_put(o[1], hot, gain)
	if hot <= 0.0 and gain == 1.0:
		_tri(v, v.idx, v.col)
		return
	var m := _lit(Vector2(v.at[v.shown / 2]) * PX) * gain
	m.a = 1.0
	_tri(v, v.idx.slice(0, v.c0), PackedColorArray([m]))
	_tri(v, v.idx.slice(v.c0, v.c1), PackedColorArray([Color(1.0 + 16.0 * hot, 1.0 + 11.5 * hot, 1.0 + 7.5 * hot)]))   # 墨色 (14, 20, 30) 乘上去是冰白
	_tri(v, v.idx.slice(v.c1), PackedColorArray([m]))


## 沿一条线长：线上的点要挨得密（20 像素上下）
func _walk(v: Vine, line: PackedVector2Array) -> void:
	var i := 0
	while v.n < 140:
		while i < line.size() and line[i].distance_to(v.tip()) < 28.0:
			i += 1
		if i >= line.size():
			return
		v.step(line[i], 3, _lit(v.tip()))


## 追着 to 长一节，一个大弯接一个大弯地绕过去（原作的藤是一道道长弧，没有急拐）；到跟前返回 false
func _chase(v: Vine, to: Vector2) -> bool:
	var dv: Vector2 = to - v.tip()
	var L: float = dv.length()
	if L < 24.0 or v.n >= 140:
		return false
	var c := _lit(v.tip()) * Color(0.92, 0.94, 0.98)
	if v.n == v.fork:
		if L > 130.0:
			_kid(v, c)
		v.fork += 7 + absi(hash(v.sd + v.n)) % 5
	var a: float = dv.angle() + 1.15 * minf(1.0, L / 260.0) * sin(float(v.n) * (0.24 + 0.012 * float(v.sd % 7)) + float(v.sd % 97) * 0.065)
	v.step(v.tip() + Vector2.from_angle(a) * 80.0, 1 if L > 90.0 else 2, c)
	return true


## 岔出一根细藤，末了打个卷（原作的枝条梢上都卷着）
func _kid(v: Vine, c: Color) -> void:
	var side: int = 1 if (v.kids.size() + v.sd) % 2 == 0 else -1
	var o := Vine.new(v.tip(), 0.0, v.sd + v.n, 0)
	o.lush = 0
	o.soft = v.soft
	o.d = v.d + side * 2
	var m: int = 4 + absi(hash(Vector2i(v.sd + 53, v.n))) % 2
	for j in m:
		o.go(o.d + (0 if j == 0 else side * (1 if j < m - 2 else 2)), c)
	v.kids.append([v.n, o])


func _bits(fx, p: Vector2, n: int, cell: String, spd: float, up := 1.0) -> void:
	for i in n:
		if chips.size() >= 130:
			return
		var a: float = fx.rng.randf() * TAU
		chips.append([p, Vector2(cos(a) * spd * fx.rng.randf_range(0.35, 1.0), sin(a) * spd * 0.35 - up * fx.rng.randf_range(130.0, 280.0)), g.t, cell, fx.rng.randi() % 8, _snow(p)])


## 一团雪沫：贴地散开的，tall = 往上冲的
func _mist(p: Vector2, wait := 0.0, v := Vector2.ZERO, tall := false) -> void:
	if mists.size() < 90:
		var h := _h(p)
		mists.append([p, g.t + wait, "plume" if tall else "puff", h % 2 * 6, h / 2 % 2 == 0, v, _snow(p)])


func _spill(p: Vector2, stay := 1.2) -> void:
	if spills.size() >= 30:
		spills.pop_front()
	var h := _h(p)
	spills.append([p, g.t, h % 3, h / 3 % 2 == 0, stay])


## 藤从梢往根一截一截断掉
func _snap(v: Vine, dur := 0.3) -> void:
	if v.shown > 0:
		snaps.append({"v": v, "n": v.shown, "t0": g.t, "t1": g.t + dur})


## 第 i 节飞出去一截：各歪各的、有高有低，别排成一串
func _piece(fx, v: Vine, i: int, spd: float) -> void:
	if chips.size() < 150 and i < v.dirs.size():
		var d := Vector2(STEP[v.dirs[i]]).normalized()
		var p: Vector2 = Vector2(v.at[i]) * PX + d * fx.rng.randf_range(-12.0, 12.0)
		var side: Vector2 = d.orthogonal() * (1.0 if fx.rng.randf() < 0.5 else -1.0)
		chips.append([p, side * spd * fx.rng.randf_range(0.5, 1.5) + d * fx.rng.randf_range(-70.0, 70.0) + Vector2(0, -fx.rng.randf_range(60.0, 250.0)), g.t, "stick",
			posmod(int(v.dirs[i]) + fx.rng.randi() % 5 - 2, 16) + (16 if i >= v.thin else 0), _lit(p)])


func _snaps(fx, now: float) -> void:
	var keep: Array = []
	for s in snaps:
		var v: Vine = s.v
		var k: int = ceili(float(s.n) * (1.0 - (now - s.t0) / (s.t1 - s.t0)))
		for i in range(maxi(k, 0), v.shown):
			while chips.size() >= 129:   # 满了先丢最老的碎屑：收藤和炸枝撞在一起，藤也得一截截断
				chips.pop_front()
			var r: float = fx.rng.randf()   # 有的地方飞一截，有的地方崩一把碎的，有的地方空着：一节一样会沿着原路排成一串
			if r < 0.36:
				_piece(fx, v, i, 170.0)
			elif r < 0.6:
				_bits(fx, Vector2(v.at[i]) * PX + Vector2(fx.rng.randf_range(-22.0, 22.0), fx.rng.randf_range(-22.0, 22.0)), 3, "lump" if i % 3 == 1 else "chip", 190.0, 0.8)
		if k <= 0:
			continue
		v.show(k)
		_put(v)
		keep.append(s)
	snaps = keep


## 冰凌砸进雪里就碎：白的硬爆、冰碴，留一小团雾（原作【冰凌】）
func _land(fx, p: Vector2, small: bool, n: int, all: int) -> void:
	var many: bool = all >= 10 or hits.size() >= 10   # 叹息那样一齐落几十根（all = 这一帧一共几根，n = 第几根）：每根都炸，但少崩几块，别让头几根把数占满；一行一行错开几十毫秒，没轮到的先插在雪里（_smoke），隔一根冲起一股雪
	var h: int = _h(p)
	var wait: float = 0.02 * float((n * 3 + n / 8) % 4) if many else 0.0
	if hits.size() < 80:
		hits.append([p, g.t + wait, h % 4, small])
	if not many or h % 3 > 0:
		_mist(p + Vector2(0, 6), maxf(wait, 0.03 + 0.03 * float(h % 3)), Vector2.ZERO, many and h % 3 == 1)
	_bits(fx, p, 1 if many else (3 if small else 5), "chip", 150.0)
	if not many:
		_bits(fx, p, 2, "lump", 90.0, 0.8)
		hit.light(p, 66.0 if small else 104.0, GLARE, 0.3)
		if not small:
			hit.splat(p, 50.0, g.t, h % 997, SPLAT, 1.0, 10)
			hit.frost_bits(p, 3, 50.0)
	elif n % 5 == 0:   # 一齐落的：几根合着亮一片，不一根一盏
		hit.light(p, 150.0, GLARE, 0.34)
	if g.t - kick_t > 0.05:
		kick_t = g.t
		g.world.kick(Vector2(0.3, 1.0), 1, 0.07)


func _mine(t: Dictionary) -> bool:
	return t.get("owner") is Dictionary and str(t.owner.get("type", "")) == "will"


## 预警是哪一种（will.gd 出招时写 wk；冰凌、冰峰本来就带自己的 skin）
func _kind(t: Dictionary) -> String:
	match str(t.get("skin0", t.get("skin", ""))):
		"ice_lance": return "lance"
		"will_pillar": return "peak"
	return str(t.get("wk", ""))


## ---- 预警开始 / 到点
func _watch(fx, w, e: Dictionary, now: float) -> void:
	var eye: Rect2 = w.view_rect(120.0)
	var fell := 0   # 这一帧落到第几根
	var all := 0    # 一共落几根
	for t in g.warns:
		if not _mine(t):
			continue
		var k: String = _kind(t)
		if k == "":
			continue
		if not t.done:
			if k == "surge" and not t.has("wc"):
				t["wc"] = _surge_new(w, e, t, now)
			elif k == "grove" or k == "antler" or k == "fell":
				if not t.has("wc"):
					t["wc"] = _grove_new(t, now) if k == "grove" else (_horn_new(t, now) if k == "antler" else _fell_new(fx, t, now))
					t["shrink"] = 0.35   # 冰藤环生往里收的那圈停在本体外面（半径 150），不缩到它身子底下去
				t.wc.seen = now
			continue
		if t.get("fx_burst", false):
			continue
		t["fx_burst"] = true   # 这几种到点都由这里画，mech_fx 不再另爆
		if t.has("wc"):
			t.wc.hit = now
		match k:
			"lance", "stake":
				if all == 0:
					all = 1 + g.warns.reduce(func(c, o): return c + int(o.done and not o.get("fx_burst", false) and _mine(o) and _kind(o) in ["lance", "stake"]), 0)
				if eye.has_point(t.pos):
					_land(fx, t.pos, k == "stake", fell, all)
					fell += 1
					if fell == 12:   # 叹息：满场一齐砸下来，地皮重重一震
						g.world.kick(Vector2(0.2, 1.0), 3, 0.16)
						kick_t = now + 0.2
				if t.get("crater", false):   # 冰凌列落那几列（12-07 定冰凌样式时定的：落地只有雪尘，不画裂地纹；叹息落完不留坑）
					if fx.lcraters.size() >= 40:
						fx.lcraters.pop_front()
					fx.lcraters.append([t.pos, now])
			"peak":
				_bits(fx, t.pos, 4, "lump", 130.0)
				_bits(fx, t.pos, 3, "chip", 150.0)
				_mist(t.pos + Vector2(0, 6))
				hit.light(t.pos, 110.0, GLARE, 0.32)
				hit.splat(t.pos, 54.0, now, _h(t.pos) % 997, SPLAT, 1.1, 10)
				g.world.kick(Vector2(0.0, -1.0), 1, 0.06)
			"grove":
				look_t = now
				hit.light(t.pos, minf(280.0, float(t.r) * 1.25), GLARE, 0.4)
				hit.splat(t.pos, minf(190.0, float(t.r) * 0.9), now, _h(t.pos) % 997, SPLAT, 1.3, 30)
				for i in 12:
					var q: Vector2 = t.pos + Vector2.from_angle(TAU * float(i) / 12.0) * Vector2(1.0, g.combat.GROUND_Y) * float(t.r) * 0.75
					_bits(fx, q, 2, "lump", 150.0)
					if i % 6 == 0:
						_mist(q + Vector2(0, 8))
			"antler":
				if t.has("wc"):
					var v: Vine = t.wc.v
					if v.shown > 2:
						hit.light(Vector2(v.at[v.shown / 2]) * PX, 120.0, GLARE, 0.3)
					for i in range(1, v.shown):   # 整根都有去处：隔一节飞一截，其余碎成雪和冰碴
						if i % 2 == 1:
							_piece(fx, v, i, 170.0)
						_bits(fx, Vector2(v.at[i]) * PX, 1, "chip" if i % 3 > 0 else "lump", 150.0)
						if i % 4 == 1:
							_mist(Vector2(v.at[i]) * PX + Vector2(0, 10))
			"gaze":
				beams.append([t.pos + SOUTH, float(t.len), now])
				look_t = now
				g.world.kick(Vector2(0.0, 1.0), 2, 0.1)
				for i in 3:   # 目光照亮的一道地
					hit.light(t.pos + SOUTH + Vector2(0, minf(float(t.len), 700.0) * (0.2 + 0.3 * float(i))), 170.0, GLARE, 0.36)
				for i in 8:   # 目光落地，两边的雪被掀开
					var sg: float = -1.0 if i % 2 == 0 else 1.0
					_mist(t.pos + Vector2(sg * 104.0, 60.0 + float(t.len) * (float(i) + 0.5) / 8.0), 0.02 * float(i % 3), Vector2(sg * 90.0, 0.0))
			"wave", "breath":
				look_t = now
				hold = {"t": t, "k": k, "until": now + 0.2}   # 高难度只缩短预警、不缩短出手的定时，空档能到 0.1 秒
			"fell":   # 雪往树身两边掀，别盖住树
				var d := Vector2.from_angle(float(t.ang))
				for j in 6:
					var sd: Vector2 = d.orthogonal() * (1.0 if j % 2 == 0 else -1.0)
					_mist(t.pos + SOUTH + d * (44.0 + 22.0 * float(j)) + sd * (84.0 if absf(sd.x) > 0.7 else (70.0 if sd.y > 0.0 else 34.0)), 0.015 * float(j / 2), sd * 90.0 + d * 30.0, j / 2 == 1 and sd.y < 0.7)   # 一团雪沫宽 128、高 50，站开这么远才不压着树身
					if j < 4:
						_bits(fx, t.pos + SOUTH + d * (90.0 + 40.0 * float(j / 2)) + sd * 60.0, 1, "lump", 110.0)
				_spill(t.pos + SOUTH + d * 112.0)
				hit.light(t.pos + SOUTH + d * 100.0, 190.0, GLARE, 0.38)
				hit.splat(t.pos + SOUTH + d * 150.0, 90.0, now, _h(t.pos) % 997, SPLAT, 1.2, 18, d)


## 没单独画法的招（银凇抖雪、塌落）到点：落点上同一套冰碴、雪块和雾
func burst(fx, t: Dictionary) -> void:
	var pts: Array = [t.pos]
	if str(t.shape) == "circle" and float(t.r) > 30.0:
		for i in 4:
			pts.append(t.pos + Vector2.from_angle(TAU * (float(i) + 0.3) / 4.0) * Vector2(1.0, g.combat.GROUND_Y) * float(t.r) * 0.6)
	for p in pts:
		_bits(fx, p, 2, "chip", 140.0)
		_bits(fx, p, 1, "lump", 90.0, 0.8)
		_mist(p + Vector2(0, 4), 0.02 * float(_h(p) % 4))
	hit.light(t.pos, clampf(float(t.get("r", 60.0)) * 1.5, 70.0, 200.0), GLARE, 0.32)


## 预警怎么画（mech_fx._warn_final 先问这里）；返回 true = 这里画完了
func warn(fx, w, cv, t: Dictionary, k: float, sd: int) -> bool:
	var kind: String = _kind(t)
	if kind in ["antler", "gaze", "wave", "breath", "fell"]:
		fx.rings.flush(w, cv)   # 攒着的冰凌圈先落下去，次序和预警表一样
	match kind:
		"surge", "river", "aval":
			return true   # 追过来的藤自己就是预告，不伤队长；河道、雪道画在 ground 里（过卡点把预警清掉以后它们照样伤人，得一直看得见）
		"antler":
			t["mark_rim"] = false   # 12-03 协调人：一节节矩形框连成折线方框很难看。这里描的是同一刻到点的几节合起来最外那一圈，圆头毛边，不是一节一个框
			if t.has("wc"):
				w.tb_flush()
				_strip(cv, t, k, 0.5 + 0.35 * k, horns)
			return true
		"gaze":
			_gaze_warn(w, cv, t, k, sd)
			return true
		"wave", "breath":   # 伤害由雪浪、寒风自己算，预警登记的是 0 伤害；画面照伤人的画
			_cone_warn(w, cv, t, k, sd)
			return true
		"fell":
			t["mark_rim"] = false
			if t.has("wc"):
				w.tb_flush()
				_strip(cv, t, k, 0.45 + 0.35 * k, fells)
			return true
	return false


## 两头圆的一道（鹿角的一节、砸下来的树）：实底 + 判定边；l = 同一种的都在里头
func _strip(cv, t: Dictionary, k: float, al: float, l: Array) -> void:
	var s: Dictionary = t.wc
	s.fill.put(cv, sheet, minf(1.0, k * 4.0), al)
	var live: int = l.reduce(func(n, o): return n + int(o.hit < 0.0), 0)
	if int(s.get("live", 0)) != live:   # 前一级炸掉、后一级长出来，接头处的边要重新并一遍
		s["live"] = live
		s["out"] = _outline(s, l)
	for pl in s.out:
		_rim(cv, pl, k, _blink(float(t.dur) - float(t.t)))
	_mind(s.o, s.o + Vector2.from_angle(s.a) * s.L, s.r)


## 记下这一道：雪沫落在上面要淡
func _mind(a: Vector2, b: Vector2, r: float) -> void:
	risky.append([a, b, (r + 34.0) * (r + 34.0)])


func _dim(p: Vector2, al: float) -> float:
	for o in risky:
		if al > 0.3 and Geometry2D.get_closest_point_to_segment(p, o[0], o[1]).distance_squared_to(p) < o[2]:
			al = 0.3
	return al


## ---- 大块预警的边。外头一道冰白线是判定，一直亮着；往里收的两道淡的合拢 = 到点。12-07：长条不画横边（连成直角方框不好看）
func _blink(rem: float) -> bool:
	return rem < 0.15 and int(g.t * 20.0) % 2 == 0


func _rim(cv, pl: PackedVector2Array, k: float, fl: bool, al := 1.0) -> void:
	if pl.size() < 2:
		return
	cv.draw_polyline(pl, Color(0.02, 0.05, 0.12, 0.55 * al), 7.0)
	cv.draw_polyline(pl, Color(1, 1, 1, al) if fl else Color(RIM, (0.7 + 0.3 * k) * al), 3.0)


## a → b 一条毛边的线，每三十来像素拐一下
func _ragged(a: Vector2, b: Vector2, sd: int) -> PackedVector2Array:
	var n: int = maxi(2, int(a.distance_to(b) / 36.0))
	var nv := (b - a).orthogonal().normalized()
	var pl := PackedVector2Array()
	for i in n + 1:
		var h: int = absi(hash(Vector2i(sd, i)))
		var u: float = 0.0 if i == 0 or i == n else float(h % 40) / 100.0 - 0.2
		pl.append(((a.lerp(b, (float(i) + u) / float(n)) + nv * (float(h / 40 % 5) - 2.0)) / PX).round() * PX)
	return pl


## 两头圆的长条一圈（线形判定的样子）
func _capsule(p: Vector2, a: float, L: float, r: float, sd: int) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var m: int = maxi(5, int(r / 9.0))
	var pl := PackedVector2Array()
	for j in 2:
		var s: float = 1.0 if j == 0 else -1.0
		var o: Vector2 = p if j == 0 else p + d * L
		pl.append_array(_ragged(o + nv * r * s, o + d * L * s + nv * r * s, sd + j * 9))
		for i in range(1, m):
			var u: float = PI * float(i) / float(m)
			pl.append(((o + d * L * s + (nv * cos(u) + d * sin(u)) * r * s) / PX).round() * PX)
	pl.append(pl[0])
	return pl


## 还没到点的几道叠在一起（崩落的几棵、鹿角前后两级）：压在别的道子里的那段边不描，只剩最外一圈
func _outline(s: Dictionary, l: Array) -> Array:
	var by: Array = l.filter(func(o): return not is_same(o, s) and o.hit < 0.0)
	var out: Array = []
	var cur := PackedVector2Array()
	for i in (s.rim.size() - 1) * 4 + 1:
		var p: Vector2 = s.rim[i / 4].lerp(s.rim[mini(i / 4 + 1, s.rim.size() - 1)], float(i % 4) / 4.0)
		if by.any(func(o): return Geometry2D.get_closest_point_to_segment(p, o.o, o.o + Vector2.from_angle(o.a) * o.L).distance_to(p) < o.r - 4.0):
			if cur.size() > 1:
				out.append(cur)
			cur = PackedVector2Array()
			continue
		cur.append(p)
	if cur.size() > 1:
		out.append(cur)
	return out


## 直的两条边往中间收，off = 收了多远
func _close(cv, ws: Array, off: Vector2, k: float) -> void:
	for j in 2:
		cv.draw_set_transform(off if j == 0 else -off)
		cv.draw_polyline(ws[j], Color(RIM, 0.3 + 0.3 * k), 4.0)
	cv.draw_set_transform(Vector2.ZERO)


## 扇形的边：两条侧边（ws = 沿 +x 摆好的两条毛边线，转到各自的方向上画）+ 最远处一道弧；shut = 往里收几成（< 0 不画）
func _spread(cv, p: Vector2, a: float, half: float, R: float, ws: Array, k: float, fl: bool, shut := -1.0, al := 1.0) -> void:
	for j in 2:
		var sg: float = 1.0 if j == 0 else -1.0
		if shut >= 0.0:
			cv.draw_set_transform(p, a + sg * half * (1.0 - 0.85 * shut))
			cv.draw_polyline(ws[j], Color(RIM, 0.3 + 0.3 * k), 4.0)
		cv.draw_set_transform(p, a + sg * half)
		_rim(cv, ws[j], k, fl, al)
	cv.draw_set_transform(Vector2.ZERO)
	var st: float = 38.0 / R   # 拐点钉在方向上：张开的时候弧往两头长，中间的不动
	var m: int = int(half / st)
	var pl := PackedVector2Array([p + Vector2.from_angle(a - half) * R])
	for i in range(-m, m + 1):
		pl.append(((p + Vector2.from_angle(a + st * float(i)) * (R + float(absi(hash(Vector2i(i, 77))) % 5) - 2.0)) / PX).round() * PX)
	pl.append(p + Vector2.from_angle(a + half) * R)
	_rim(cv, pl, k, fl, al)


## 扇形（雪浪、寒息）。跟着人转的那几帧把铺好的实底整张转过去，锁定了再按准确的方向重铺一次
func _cone_warn(w, cv, t: Dictionary, k: float, sd: int) -> void:
	var a: float = float(t.ang)
	var R: float = float(t.r) + (26.0 if _kind(t) == "wave" else -4.0)   # 雪浪推到 600 为止，浪前后 30 以内都算中
	if not t.has("wf") or float(t.t) >= float(t.get("track", 0.0)) and absf(angle_difference(t.wf.ang, a)) > 0.005:
		t["wf"] = Fill.new()
		t.wf.cone(t.pos, a, float(t.half), R, sd)
	if not t.has("ws"):
		t["ws"] = [_ragged(Vector2(64, 0), Vector2(R, 0), sd), _ragged(Vector2(64, 0), Vector2(R, 0), sd + 5)]
	w.tb_flush()
	var dv: float = angle_difference(t.wf.ang, a)
	if absf(dv) > 0.005:
		cv.draw_set_transform_matrix(Transform2D(dv, t.pos) * Transform2D(0.0, -t.pos))
	t.wf.put(cv, sheet, minf(1.0, k * 4.0), WARN_K * (0.5 + 0.35 * k))
	_spread(cv, t.pos, a, float(t.half), R, t.ws, k, _blink(float(t.dur) - float(t.t)), k)


## ---- 注视（本体压迫）：两只眼睛里落下来的冷光。先是细细一道，越来越亮，到点一下照满整条
func _gaze_warn(w, cv, t: Dictionary, k: float, sd: int) -> void:
	t["mark_rim"] = false
	var c: Vector2 = t.pos + SOUTH
	var r: float = float(t.wid) + 8.0
	var L: float = float(t.len)
	if not t.has("wf"):
		t["wf"] = Fill.new()
		t.wf.line(c, float(t.ang), L, r, sd, true)
		t["rim"] = _capsule(c, float(t.ang), L, r, sd)
		t["ws"] = [_ragged(c + Vector2(-r, 0), c + Vector2(-r, L), sd + 3), _ragged(c + Vector2(r, 0), c + Vector2(r, L), sd + 4)]
	w.tb_flush()
	t.wf.put(cv, sheet, minf(1.0, k * 4.0), WARN_K * (0.5 + 0.35 * k))
	_close(cv, t.ws, Vector2(r * 0.85 * k, 0), k)
	_rim(cv, t.rim, k, _blink(float(t.dur) - float(t.t)))
	_mind(c, c + Vector2.from_angle(float(t.ang)) * L, r)
	glare = [g.t, 0.25 + 0.45 * k * k]
	var y0: float = roundf((_feet(t.owner).y + 4.0) / PX) * PX
	for x in _eyes_x(w, t.owner):
		cv.draw_rect(Rect2(x - 6.0, y0, 12.0, c.y + L + 60.0 - y0), Color(0.62, 0.82, 1.0, 0.6 * glare[1]))
		cv.draw_rect(Rect2(x - 2.0, y0, 4.0, c.y + L + 60.0 - y0), Color(glow, glare[1]))
	look_t = maxf(look_t, g.t - 0.2)


## 地上那一道光，两头收圆（判定就是两头圆的）。i = 哪一格：0、1 照满，2、3 收窄，4 只剩中间一道，5 光点
func _beam(c: Vector2, L: float, i: int, al: float) -> void:
	var q: Array = CELLS.gaze
	var cv = g.wcv
	var x: float = roundf(c.x / PX) - float(q[2]) * 0.5
	var y0: float = roundf(c.y / PX)
	var y1: float = y0 + roundf(L / PX)
	var sx: float = q[0] + q[2] * i
	var m := Color(glow, al)
	var y: float = y0
	while y < y1:
		var hh: float = minf(q[3], y1 - y)
		cv.draw_texture_rect_region(tx, Rect2(Vector2(x, y) * PX, Vector2(q[2], hh) * PX), Rect2(sx, q[1], q[2], hh), m)
		y += hh
	var over: float = fmod(y1 - y0, q[3])   # 南头接着上一块的纹路往下
	for j in 10:
		var hh: float = floorf(sqrt(62.0 * 62.0 - pow((float(j) - 4.5) * 12.0, 2.0)))
		var h1: float = minf(hh, q[3] - over)
		cv.draw_texture_rect_region(tx, Rect2(Vector2(x + 12.0 * j, y1) * PX, Vector2(12, h1) * PX), Rect2(sx + 12.0 * j, q[1] + over, 12, h1), m)
		if hh > h1:
			cv.draw_texture_rect_region(tx, Rect2(Vector2(x + 12.0 * j, y1 + h1) * PX, Vector2(12, hh - h1) * PX), Rect2(sx + 12.0 * j, q[1], 12, hh - h1), m)
		cv.draw_texture_rect_region(tx, Rect2(Vector2(x + 12.0 * j, y0 - hh) * PX, Vector2(12, hh) * PX), Rect2(sx + 12.0 * j, q[1] + q[3] - hh, 12, hh), m)


func _beams(now: float) -> void:
	var keep: Array = []
	for b in beams:
		var age: float = now - float(b[2])
		if age < 0.34:
			keep.append(b)
			var i: int = int(age / 0.025) % 2 if age < 0.05 else (2 + int(age / 0.035) % 2 if age < 0.12 else (4 if age < 0.22 else 5))
			_beam(b[0], b[1], i, 1.0 if age < 0.22 else 0.8)
			glare = [now, 1.0 if age < 0.12 else maxf(0.0, 1.0 - (age - 0.12) / 0.14)]
	beams = keep


## 眼睛到地上那一段：身前两道硬光
func _rays(w, e: Dictionary, al: float) -> void:
	var y1: float = roundf((_feet(e).y + 4.0) / PX) * PX
	var y0: float = roundf((_feet(e).y + w._eoff(e).y + EYES[0].y + 10.0) / PX) * PX
	for x in _eyes_x(w, e):
		g.wcv.draw_rect(Rect2(x - 6.0, y0, 12.0, y1 - y0), Color(0.62, 0.82, 1.0, 0.6 * al))
		g.wcv.draw_rect(Rect2(x - 2.0, y0, 4.0, y1 - y0), Color(glow, al))


## 两只眼睛这一刻在世界里的横坐标
func _eyes_x(w, e: Dictionary) -> Array:
	var x: float = _feet(e).x + w._eoff(e).x
	return EYES.map(func(q): return roundf((x + (q.x if float(e.fx) >= 0.0 else -q.x)) / PX) * PX)


## ---- 鹿角：枝条贴着地窜出去，0.3 秒长满，描边越烧越白，到点整枝炸开；没炸的枝子接在上一节的断茬上。地上压暗的宽窄就是判定
func _horn_new(t: Dictionary, now: float) -> Dictionary:
	var d := Vector2.from_angle(float(t.ang))
	var L: float = float(t.len)
	var lv: int = 0 if L > 200.0 else (2 if t.get("cb") is Callable else 1)   # 主枝、第二节、末梢
	var v := Vine.new(t.pos, float(t.ang), _h(t.pos + d * 50.0), [10, 4, 0][lv], [5, 0, 0][lv])
	var line := PackedVector2Array()
	var n: int = int(L / 20.0)
	for j in n + 1:
		var u: float = float(j) / float(n)
		line.append(t.pos + d * L * u + d.orthogonal() * sin(u * PI * (2.0 if lv == 0 else 1.0)) * (9.0 if v.sd % 2 == 0 else -9.0))
	_walk(v, line)
	var fill := Fill.new()
	fill.line(t.pos + SOUTH, float(t.ang), L, float(t.wid) + 12.0, v.sd, true)
	var s := {"v": v, "lv": lv, "t0": now, "t1": now + float(t.dur) - float(t.t), "seen": now, "hit": -1.0, "fill": fill,
		"o": t.pos + SOUTH, "a": float(t.ang), "L": L, "r": float(t.wid) + 8.0, "rim": _capsule(t.pos + SOUTH, float(t.ang), L, float(t.wid) + 8.0, v.sd)}
	horns.append(s)
	return s


func _horns(now: float) -> void:
	var keep: Array = []
	for s in horns:
		var v: Vine = s.v
		if s.hit < 0.0:
			if now - s.seen > 0.05:   # 过卡点，预警清了：枝条跟着断
				_snap(v, 0.25)
				continue
			keep.append(s)
			v.show(ceili(float(v.n) * minf(1.0, (now - s.t0) / 0.3)))
			_put(v, smoothstep(0.4, 0.85, (now - s.t0) / (s.t1 - s.t0)), 1.5 if _blink(s.t1 - now) else 1.0)
			continue
		var age: float = now - s.hit
		if age > [0.6, 0.3, 0.12][s.lv]:
			continue
		keep.append(s)
		if age < 0.034:
			_put(v, 1.0, 2.4)
			continue
		if not s.has("gap"):
			s["gap"] = v.gaps()
		_tri(v, s.gap, PackedColorArray([Color(_lit(Vector2(v.at[v.n / 2]) * PX) * Color(0.7, 0.76, 0.9), minf(0.7, ([0.6, 0.3, 0.12][s.lv] - age) * 4.0))]))
	horns = keep


## ---- 自然涌动：藤从画面外头窜进来，根粗梢细、一路岔出打卷的细枝，缠住那名队友；挣开（或时候到）就断。不伤队长：地上不压暗、不描边
func _surge_new(w, e: Dictionary, t: Dictionary, now: float) -> Dictionary:
	var h: int = _h(t.pos)
	var eye: Rect2 = w.view_rect(70.0)
	var vs: Array = []
	for i in 3:
		var a: float = TAU * (float(i) + float((h >> (i * 5)) % 32) / 70.0) / 3.0 + float(h % 628) / 100.0
		var d := Vector2.from_angle(a)
		var far := 900.0
		if absf(d.x) > 0.01:
			far = minf(far, ((eye.end.x if d.x > 0.0 else eye.position.x) - t.pos.x) / d.x)
		if absf(d.y) > 0.01:
			far = minf(far, ((eye.end.y if d.y > 0.0 else eye.position.y) - t.pos.y) / d.y)
		far = maxf(far, 260.0)
		var v := Vine.new(t.pos + d * (far + 320.0), a + PI, h + i * 7, 9999, 9999)
		v.soft = true
		while v.n < 40 and v.tip().distance_to(t.pos) > far and _chase(v, t.pos):   # 画面外头那一段先长好：镜头跟着人走，根不会一下露出来
			pass
		v.fat = v.n + int(far * 0.02)      # 看得见的一共 far × 1.3 / 22 节上下：前三成半最粗，后三成细
		v.thin = v.n + int(far * 0.043)
		v.fork = v.n + 3 + v.sd % 4
		vs.append(v)
	var s := {"op": str(t.get("op", "")), "vines": vs, "p": t.pos, "t1": now + float(t.dur) - float(t.t), "hit": -1.0, "off": -1.0}
	surges.append(s)
	if not e.is_empty():   # 起手：本体身前先窜几根短的（原作也是先从它脚下冒出来）
		var l: Array = []
		for i in 4:
			var q: Vector2 = body + Vector2([-74.0, -30.0, 26.0, 70.0][i], [6.0, 22.0, 26.0, 8.0][i])
			l.append([q, now + 0.03 * float(i % 3), _h(q), false, i < 2, false])
		groves.append({"l": l, "t1": now + 0.14, "hit": -1.0, "seen": now, "wait": true})
	return s


func _surge(fx, e: Dictionary, now: float, dt: float) -> void:
	var keep: Array = []
	var held: Array = e.get("surge_ops", [])
	var eye: Rect2 = g.world.view_rect(50.0)
	for s in surges:
		if s.off >= 0.0:
			if now < s.off + 0.12:
				keep.append(s)
			continue
		keep.append(s)
		if e.is_empty() or s.hit >= 0.0 and not s.op in held and now > s.hit + 0.05 or s.hit < 0.0 and now > s.t1 + 0.3:
			s.off = now
			for v in s.vines:
				_snap(v, 0.35)
			if s.hit >= 0.0:
				_bits(fx, s.p, 8, "chip", 160.0)
				_bits(fx, s.p, 4, "lump", 100.0)
				hit.light(s.p, 90.0, GLARE, 0.28)
			continue
		var o = g.squad.get_op(s.op)
		if o != null and o.pos != Vector2.INF:
			s.p = o.pos
		if s.hit >= 0.0 and not s.has("spl"):
			s["spl"] = true
			_bits(fx, s.p, 6, "lump", 150.0)
		var rem: float = maxf(0.06, s.t1 - now)
		for v in s.vines:
			var L: float = v.tip().distance_to(s.p)
			if s.hit < 0.0 or L > 60.0:   # 缠上以后人就不动了，够得着就不再长
				v.run = minf(v.run + dt * L * 1.4 / (22.0 * rem), 12.0)
				while v.run >= 1.0 and _chase(v, s.p):
					v.run -= 1.0
			v.show(v.n)
			var root := Vector2(v.at[0]) * PX
			if eye.has_point(root):
				_spr("burrow", 0, root + Vector2(0, 6), Vector2(30, 21), _snow(root))
			_put(v)
	surges = keep


## 缠在腿上：绕到身后的那半圈和一圈描金（要冲过去的东西都描金，docs/401 §16）在底下，身前的和脚下溅开的冰在上面
func _coils(fx, now: float) -> void:
	for s in surges:
		if s.hit < 0.0:
			continue
		var p: Vector2 = s.p + Vector2(0, 8)
		var m := _lit(s.p)
		var age: float = now - s.hit
		if age < 0.24:
			_spr("splash", int(age / 0.06), p, Vector2(45, 23), glow, false, true)
		if s.off >= 0.0:
			_spr("coil", 3, p, Vector2(26, 31), m, false, true)
			continue
		var i: int = mini(int(age / 0.07), 2)
		if i == 2:
			var hb: float = fx._beat(now)
			for o in ([Vector2.ZERO] if hb < 0.35 else [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]):
				_spr("coil_w", 0, p + o, Vector2(26, 31), Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb)))
		_spr("coil_b", 0, p, Vector2(26, 31), m)
		_spr("coil", i, p, Vector2(26, 31), m, false, true)


## ---- 冰藤环生（雪震）：预警里从雪里冒出短梢，越长越高；到点一齐窜满，往外倒、互相交叉，再碎掉（原作自然涌动起手，本体脚下窜起来的那几根）
func _grove_new(t: Dictionary, now: float) -> Dictionary:
	var gy: float = g.combat.GROUND_Y
	var sd: int = _h(t.pos)
	var l: Array = []
	for j in 2:
		var n: int = [6, 10][j]
		for i in n:
			var h: int = absi(hash(Vector2i(sd + j * 31, i)))
			var a: float = TAU * (float(i) + 0.5 * float(j) + float(h % 40) / 100.0 - 0.2) / float(n)
			var q: Vector2 = t.pos + Vector2(cos(a), sin(a) * gy) * (float(t.r) * [0.5, 0.84][j] + float(h / 40 % 19) - 9.0)
			if absf(q.x - t.pos.x) < 100.0 and q.y < t.pos.y - 20.0:   # 本体正背后的不长：从头顶冒出来像长了犄角
				continue
			l.append([q, now + 0.15 + 0.5 * float(h / 800 % 10) / 10.0 + 0.3 * float(j), h, h / 8000 % 5 < 3, cos(a) < 0.0, false])
	l.sort_custom(func(a, b): return a[0].y < b[0].y)
	var s := {"l": l, "t1": now + float(t.dur) - float(t.t), "hit": -1.0, "seen": now}
	groves.append(s)
	return s


func _groves(fx, now: float) -> void:
	var keep: Array = []
	for s in groves:
		var cut := false
		if s.hit < 0.0:
			if s.has("wait"):
				if now >= s.t1:
					s.hit = now
			elif now - s.seen > 0.05:   # 过卡点，预警没了：立刻缩回去
				s.hit = now - 0.34
				s.l = s.l.filter(func(it): return now >= float(it[1]))
		var age: float = now - s.hit if s.hit >= 0.0 else -1.0
		for it in s.l:
			if now < float(it[1]) or it[5]:
				cut = cut or not it[5]
				continue
			var p: Vector2 = it[0]
			var h: int = it[2]
			var f := 0
			var u: float = lerpf(0.6, 1.0, minf(1.0, (now - float(it[1])) / 0.14))   # 头一格矮：格子上头六成是空的
			if age < 0.0:
				if now - float(it[1]) > 0.55 * (s.t1 - float(it[1])):
					f = 1
				if s.t1 - now < 0.3:
					p.x += 2.0 if (int(now * 24.0) + h) % 2 == 0 else -2.0
			else:
				var top: int = 3 if it[3] or h % 3 > 0 else 2
				var back: float = age - 0.34 - 0.035 * float(h / 3 % 6)   # 站够了，一丛一丛缩回雪里
				f = clampi(1 + int((age - 0.015 * float(h % 4)) / 0.035), 1, top)
				if back > 0.0:
					f = top - 1 - int(back / 0.04)
					if f < 0:
						f = 0
						u = lerpf(1.0, 0.6, (back - 0.04 * float(top)) / 0.1)
						if u <= 0.6:
							it[5] = true
							_bits(fx, p + Vector2(0, -8), 2, "lump", 90.0, 0.6)
							continue
			cut = true
			var v: int = h / 7 % 3
			if it[3]:
				_rise("thick", v * 4 + f, p, Vector2(THICK_X[v], 58), _lit(p), "heap_c", it[4], u if f == 0 else 1.0)
			else:
				_rise("sprout", v * 4 + f, p, Vector2(20, 48), _lit(p), "heap_c", it[4], u if f == 0 else 1.0)
		if cut:
			keep.append(s)
	groves = keep


## ---- 冰藤蔓行（冰河）：两股藤宽松地拧着顺河道往南爬，一股从本体脚下弯过来，一股在河头破雪而出；伤人的那几段由一簇簇蓝冰顶出来，跟着走。
## 整条河道一直压暗、描着边，直到最后一簇过去
func _river_new(e: Dictionary, rv: Dictionary, now: float) -> void:
	var vs: Array = []
	var from: Vector2 = _feet(e) + Vector2(0, -8)
	var top: Vector2 = rv.pts[0]
	var sd: int = int(absf(top.x))
	for j in 2:
		var line := PackedVector2Array()
		var s := 0.0
		for i in rv.pts.size() - 1:
			var a: Vector2 = rv.pts[i]
			var d: Vector2 = (rv.pts[i + 1] as Vector2) - a
			for u in 3:
				line.append(a + d * float(u) / 3.0 + d.orthogonal().normalized() * lerpf(7.0, 24.0, minf(1.0, s / 220.0)) * sin(s / 62.0 + 0.6 + PI * float(j)))
				s += d.length() / 3.0
		if j == 0 and absf(from.x - top.x) > 90.0:   # 从本体脚下弯过来，汇进第四段
			var to: Vector2 = line[9]
			var c := Vector2(lerpf(from.x, to.x, 0.8), from.y + 24.0)
			var n: int = int((from.distance_to(c) + c.distance_to(to)) / 20.0)
			var arc := PackedVector2Array()
			for i in n:
				var u: float = float(i) / float(n)
				arc.append(from.lerp(c, u).lerp(c.lerp(to, u), u) + Vector2(0, 7.0 * sin(u * float(n) * 0.6)))
			arc.append_array(line.slice(9))
			line = arc
		var ln := 0.0
		for i in line.size() - 1:
			ln += line[i].distance_to(line[i + 1])
		var v := Vine.new(line[0], (line[1] - line[0]).angle(), sd + j * 13, int(ln / 22.0 * 0.86), int(ln / 22.0 * 0.45))
		v.soft = true   # 伤人的是顶着藤走的蓝冰，不是藤
		_walk(v, line)
		vs.append(v)
	var fill := Fill.new()
	fill.path(PackedVector2Array(rv.pts), 28.0, sd)
	var ws: Array = [PackedVector2Array(), PackedVector2Array()]
	for i in rv.pts.size():
		var d: Vector2 = (rv.pts[mini(i + 1, rv.pts.size() - 1)] as Vector2) - (rv.pts[maxi(i - 1, 0)] as Vector2)
		var nv: Vector2 = d.orthogonal().normalized()
		var wd: float = 29.0 * sqrt(nv.x * nv.x + pow(nv.y * g.combat.GROUND_Y, 2.0))   # 离冰 30 以内算中，南北向按地面压扁
		for j in 2:
			ws[j].append((((rv.pts[i] as Vector2) + nv * (wd if j == 0 else -wd)) / PX).round() * PX)
	river = {"t0": float(rv.t0), "vines": vs, "top": Vector2(vs[1].at[0]) * PX, "fill": fill, "ws": ws, "n": 0}
	for k in 2:
		_mist(river.top + Vector2(-18.0 + 36.0 * float(k), 8.0), 0.05 * float(k))


func _river(e: Dictionary, now: float) -> void:
	var rv = e.get("river")
	if not river.is_empty() and (not (rv is Dictionary) or river.t0 != float(rv.t0)):
		for v in river.vines:
			_snap(v, 0.35)
		river = {}
	if not (rv is Dictionary):
		return
	if river.is_empty():
		_river_new(e, rv, now)
	var cv = g.wcv
	var el: float = now - (float(rv.t0) - 1.2)
	var k: float = clampf(el / 1.2, 0.0, 1.0)
	var from := 0.0
	if now >= float(rv.until):   # 后头没有冰了：过完的那一段先亮出来
		from = 1.0
		for b in rv.blocks:
			from = minf(from, maxf(0.0, float(b.s) - 0.8) / float(rv.pts.size() - 1))
	river.fill.put(cv, sheet, minf(1.0, k * 2.0), 0.4 + 0.25 * k, from)
	var i0: int = int(ceil(from * float(rv.pts.size() - 1)))
	var i1: int = clampi(ceili(minf(1.0, k * 2.0) * float(rv.pts.size())), 0, rv.pts.size())
	for j in 2:
		_rim(cv, river.ws[j].slice(i0, i1), k, _blink(1.2 - el), 0.85)
	_spr("burrow", 0, river.top + Vector2(0, 6), Vector2(30, 21), _snow(river.top))
	var sh: float = 0.0 if el < 1.2 or el > 1.4 else (2.0 if int(now * 30.0) % 2 == 0 else -2.0)   # 冰顶出来那一下，藤跟着抖
	cv.draw_set_transform(Vector2(sh, 0.0))
	for v in river.vines:
		v.show(ceili(float(v.n) * minf(1.0, el / 1.1)))
		_put(v)
	cv.draw_set_transform(Vector2.ZERO)
	var nb: int = int(maxf(0.0, now - float(rv.t0)) / 0.45)
	if nb != river.n and now < float(rv.until):
		river.n = nb
		_mist(river.top + Vector2(0, 10))


func _crys(e: Dictionary) -> void:
	var rv = e.get("river")
	if not (rv is Dictionary):
		return
	var pts: Array = rv.pts
	for b in rv.blocks:
		if not b.has("pos"):
			continue
		var s: float = float(b.s) * 2.0   # 半段一簇
		for j in range(int(s) - 1, int(s) + 3):
			if j < 0 or j / 2 >= pts.size() - 1:
				continue
			var x: float = s - float(j)   # 冰头过去多远（负 = 还没到）
			var u: float = smoothstep(-1.1, -0.35, x) * (1.0 - smoothstep(0.5, 1.5, x))
			if u > 0.08:
				var p: Vector2 = (pts[j / 2] as Vector2).lerp(pts[j / 2 + 1], 0.5 * float(j % 2))
				var h: int = _h(p)
				p += Vector2(float(h % 13) - 6.0, 4.0 + float(h / 52 % 3) * 2.0)
				_rise("crys", h / 13 % 4, p, Vector2(19, 30), _lit(p), "heap_c", h / 7 % 2 == 0, u)


## ---- 雪浪：枝条在雪底下往前拱，把雪掀成一道弧着往外推的浪。浪脚就是判定的前沿（will.gd _swave_front，按直线距离算，不压扁）；还没推到的地方一直压暗、描着边
func _wave_tick(fx, e: Dictionary, now: float, dt: float) -> void:
	var sw = e.get("swave")
	if sw is Dictionary and float(sw.t0) != float(wave.get("t0", -1.0)):
		var a: float = float(sw.a)
		var sd: int = int(absf(a) * 100.0) + int(float(sw.t0) * 10.0)
		var fill := Fill.new()
		fill.cone(sw.o, a, PI / 6.0, WAVE_R, sd)
		wave = {"t0": float(sw.t0), "o": sw.o, "a": a, "r": 40.0, "end": -1.0, "l": [[-1.0, now, 5], [1.0, now, 11]], "z": [], "sp": 90.0, "fill": fill,
			"ws": [_ragged(Vector2(64, 0), Vector2(WAVE_R, 0), sd), _ragged(Vector2(64, 0), Vector2(WAVE_R, 0), sd + 5)]}
		for i in 3:   # 起步那一下：身前的雪炸开
			var d := Vector2.from_angle(a + 0.42 * float(i - 1))
			_mist(sw.o + d * 80.0 + Vector2(0, 20), 0.02 * float(i), d * 130.0, i == 1)
		_bits(fx, sw.o + Vector2.from_angle(a) * 60.0, 8, "lump", 190.0)
		hit.light(sw.o + Vector2.from_angle(a) * 110.0, 190.0, GLARE, 0.4)
		hit.splat(sw.o + Vector2.from_angle(a) * 70.0, 130.0, now, sd, SPLAT, 1.2, 20, Vector2.from_angle(a))
		g.world.kick(-Vector2.from_angle(a), 2, 0.09)
	if wave.is_empty() or wave.end >= 0.0:
		if not wave.is_empty() and now > wave.end + 0.14:
			wave = {}
		return
	if not (sw is Dictionary):   # 推到头，塌下去
		wave.end = now
		for q in wave.l:
			var p: Vector2 = _wave_at(q[0])
			_mist(p + Vector2(0, 14), 0.02 * float(int(q[2]) % 5), Vector2.ZERO, int(q[2]) % 4 == 0)
			_bits(fx, p, 2, "lump", 110.0, 0.7)
			_spill(p + Vector2(0, 12), 0.5)
		return
	wave.r = 40.0 + (now - float(wave.t0)) * 150.0
	var l: Array = wave.l
	var wide := 44.0
	var at := -1
	var hf: float = _wave_half() * float(wave.r)
	for i in l.size() - 1:
		var q: float = (float(l[i + 1][0]) - float(l[i][0])) * hf
		if q > wide:
			wide = q
			at = i
	if at >= 0:   # 撑得太开，最宽的那道缝里再拱出一段
		l.insert(at + 1, [(float(l[at][0]) + float(l[at + 1][0])) * 0.5, now, absi(hash(Vector2i(l.size(), int(now * 60.0))))])
	if at >= 0 or wave.z.is_empty():
		wave.z = l.duplicate()
		wave.z.sort_custom(func(x, y): return _wave_at(x[0]).y < _wave_at(y[0]).y)
	if fx.rng.randf() < dt * 22.0:
		_bits(fx, _wave_at(fx.rng.randf_range(-1.0, 1.0)) + Vector2(0, -12), 1, "lump", 130.0, 0.6)
	if float(wave.r) > float(wave.sp):   # 推过去，地上留几摊碎雪
		wave.sp += 62.0
		for i in 2 + int(wave.r / 260.0):
			_spill(wave.o + Vector2.from_angle(float(wave.a) + fx.rng.randf_range(-0.42, 0.42)) * (float(wave.r) - 50.0), 1.4)


## 两头那段往里收，雪不出判定的边
func _wave_half() -> float:
	return maxf(0.0, PI / 6.0 - 36.0 / float(wave.r))


## 横着在 u 的那一段，格子中心在哪（图里浪脚在中心往前 20 纹素；脚往前 18 像素，最前头的雪到判定的 30）
func _wave_at(u: float) -> Vector2:
	return wave.o + Vector2.from_angle(float(wave.a) + u * _wave_half()) * (float(wave.r) - 22.0)


func _wave(now: float) -> void:
	if wave.is_empty():
		return
	for q in wave.z:
		var d := Vector2.from_angle(float(wave.a) + float(q[0]) * _wave_half())
		var p: Vector2 = _wave_at(q[0]) - d * 26.0 * maxf(0.0, 1.0 - (now - float(q[1])) / 0.2)
		var i: int = clampi(roundi((PI * 0.5 - atan2(d.y, absf(d.x))) / (PI / 8.0)), 0, 8)
		var f: int = (int(now * 9.0) + int(q[2])) % 3
		var m := _snow(p)
		var fwd := _fore(p + d * 40.0)
		if fwd and absf(p.x - g.ppos.x) < 80.0 and absf(p.y + 34.0 - g.ppos.y) < 100.0:
			cover = true   # 一处叠着两三张，调淡也还是盖住
		_spr(["wave_a", "wave_b", "wave_c"][f], i, p, Vector2(38, 38), m, d.x < 0.0, fwd)


## ---- 雪崩：一整股雪从北边山上顺着道冲下来，一路冲出场地。浪头脚下 = 判定的前沿；道子从亮出来到雪过完一直压暗、描着边（照 e.aval 画，过卡点清了预警也看得见）
func _slide_tick(fx, e: Dictionary, now: float, dt: float) -> void:
	var av = e.get("aval")
	if av is Dictionary and not av.has("wc"):
		av["wc"] = true
		for i in av.lanes.size():
			var ln: Dictionary = av.lanes[i]
			slides.append({"x": (float(ln.x0) + float(ln.x1)) * 0.5, "n": float(av.n), "s": float(av.s), "spd": float(av.spd), "t0": float(ln.t0), "b": now, "i": i, "fill": null})
	var keep: Array = []
	var made := false
	for q in slides:
		if now > q.t0 + (q.s - q.n) / q.spd + 3.0 or e.is_empty() and now < q.t0:   # 它倒下了，还没崩的就不崩了
			continue
		keep.append(q)
		if q.fill == null and not made:   # 一帧铺一道
			made = true
			q.fill = Fill.new()
			q.fill.line(Vector2(q.x, q.n - 32.0), PI * 0.5, q.s - q.n + 64.0, LANE, q.i * 77 + 5, false, 90.0)
			q["ws"] = [_ragged(Vector2(q.x - LANE, q.n - 34.0), Vector2(q.x - LANE, q.s + 34.0), q.i * 5 + 1), _ragged(Vector2(q.x + LANE, q.n - 34.0), Vector2(q.x + LANE, q.s + 34.0), q.i * 5 + 2)]
		var fy: float = q.n + (now - q.t0) * q.spd
		if now > q.t0 and fy < q.s + 200.0 and fx.rng.randf() < dt * 20.0:
			_bits(fx, Vector2(q.x + fx.rng.randf_range(-76.0, 76.0), fy + 6.0), 1, "lump", 170.0, 0.7)
	slides = keep


## 雪道的预警和冲过以后留下的雪堆。往里收的两道只给下一个要崩的：四道挨个收，看得出先后
func _slide_ground(now: float) -> void:
	var cv = g.wcv
	var next := INF
	var last := -INF
	for q in slides:
		if now < q.t0:
			next = minf(next, q.t0)
		else:
			last = maxf(last, q.t0)
	for q in slides:
		var L: float = q.s - q.n + 64.0
		if now < q.t0:
			if q.fill != null:
				var k: float = clampf((now - q.b) / maxf(0.1, q.t0 - q.b), 0.0, 1.0)
				q.fill.put(cv, sheet, minf(1.0, (now - q.b) * 3.0), WARN_KA * (0.6 + 0.4 * k))
				if q.t0 == next:
					var b: float = maxf(q.b, last)
					_close(cv, q.ws, Vector2(LANE * 0.85 * clampf((now - b) / maxf(0.1, q.t0 - b), 0.0, 1.0), 0), k)
				var by: bool = slides.any(func(o): return now < o.t0 and absf(o.x - q.x - 2.0 * LANE) < 10.0)   # 右边紧挨着还有一道：那条边归它描
				for j in (1 if by else 2):
					_fade_rim(cv, q.ws[j], k, _blink(q.t0 - now))
			continue
		var fr: float = (now - q.t0) * q.spd + 32.0
		if fr < L and q.fill != null:
			q.fill.put(cv, sheet, 1.0, WARN_KA * 0.9, fr / L)
			for pl in q.ws:
				_rim(cv, pl.slice(int(fr / L * float(pl.size() - 1))), 1.0, false)
		var c: Array = CELLS.rut
		var y: float = q.n - 20.0 - float(q.i * 23 % 40) * PX   # 几道错开，不排成行
		var n: int = q.i
		var tail: float = q.n + (now - q.t0) * q.spd - 540.0   # 雪的尾巴到哪了
		while y < minf(q.s, tail + 160.0):
			var al: float = clampf(1.0 - ((tail - y) / q.spd - 0.6) / 1.1, 0.0, 1.0)
			if al > 0.0:
				var tl := (Vector2(q.x, y) / PX).floor() - Vector2(c[2] * 0.5, 0)
				cv.draw_texture_rect_region(tx, Rect2(tl * PX, Vector2(c[2] if n % 4 < 2 else -c[2], c[3]) * PX), Rect2(c[0] + c[2] * (n % 3), c[1], c[2], c[3]), Color(1, 1, 1, al))
			y += float(c[3]) * PX
			n += 1


## 雪道的边：北头八十来像素渐渐隐掉，不切成直角
func _fade_rim(cv, pl: PackedVector2Array, k: float, fl: bool) -> void:
	var c0 := PackedColorArray()
	var c1 := PackedColorArray()
	for p in pl:
		var u: float = clampf((p.y - pl[0].y) / 100.0, 0.0, 1.0)
		c0.append(Color(0.02, 0.05, 0.12, 0.55 * u))
		c1.append(Color(1, 1, 1, u) if fl else Color(RIM, (0.7 + 0.3 * k) * u))
	cv.draw_polyline_colors(pl, c0, 7.0)
	cv.draw_polyline_colors(pl, c1, 3.0)


func _slide(now: float) -> void:
	var c: Array = CELLS.slide
	var q0: Vector2 = g.ppos
	for j in slides.size():
		var q: Dictionary = slides[slides.size() - 1 - j]   # 后崩的在北边，先画
		var fy: float = q.n + (now - q.t0) * q.spd + 30.0
		if now < q.t0 - 0.5 or fy > q.s + 860.0:
			continue
		var f: int = (int(now * 12.0) + int(q.i) * 2) % 6
		var tl := Vector2(roundf(q.x / PX) - 52.0, floorf(fy / PX) - float(c[3]) + 8.0)
		var m := _snow(Vector2(q.x, clampf(fy, q.n, q.s)))
		var fl: bool = int(q.i) % 2 == 1
		var sx: float = c[0] + c[2] * f
		var wd: float = -c[2] if fl else c[2]
		var up: float = c[3] - 52.0
		_emit(Rect2((tl + Vector2(3, up + 7.0)) * PX, Vector2(wd, 52) * PX), Rect2(sx, c[1] + up, c[2], 52), Color(0.08, 0.12, 0.24, 0.4), false)   # 浪头投在前面雪地上的影子
		if fy <= q0.y + 4.0:
			_emit(Rect2(tl * PX, Vector2(wd, c[3]) * PX), Rect2(sx, c[1], c[2], c[3]), m, false)
			continue
		_emit(Rect2(tl * PX, Vector2(wd, up) * PX), Rect2(sx, c[1], c[2], up), m, false)   # 浪头过了队长：前脸那一截压在人上面，正好压着他的时候 front 里再把他画一遍
		if absf(q.x - q0.x) < LANE + 22.0 and fy - 104.0 < q0.y:
			cover = true
		_emit(Rect2((tl + Vector2(0, up)) * PX, Vector2(wd, 52) * PX), Rect2(sx, c[1] + up, c[2], 52), m, true)
	# 挨着的两道中间盖一片没描边的雪，从后一道的前脸往上接两片：并成一整股压下来（12-09 协调人审）
	var s: Array = CELLS.seam
	for q in slides:
		var fy: float = q.n + (now - q.t0) * q.spd + 26.0
		if now < q.t0 or fy > q.s + 500.0:
			continue
		for o in slides:
			if absf(absf(o.x - q.x) - 2.0 * LANE) < 10.0 and o.t0 < q.t0 and q.t0 - o.t0 < 0.7:
				var x: float = roundf((q.x + o.x) * 0.5 / PX) - s[2] * 0.5
				for i in 2:
					var y: float = floorf(fy / PX) - s[3] - 58.0 * float(1 - i)
					var f: int = (int(now * 12.0) + int(q.i) * 2 + i * 3) % 5
					_emit(Rect2(Vector2(x, y) * PX, Vector2(s[2] if (int(q.i) + i) % 2 == 0 else -s[2], s[3]) * PX), Rect2(s[0] + s[2] * f, s[1], s[2], s[3]), _snow(Vector2(q.x, clampf(fy, q.n, q.s))), false)


## ---- 寒息：绕身的寒风吹出去，一团团雪沫贴着地往外滚，越刮越宽；压暗的、描着边的就是正在伤人的范围，边跟着张开
func _breath(w, e: Dictionary, now: float) -> void:
	var br = e.get("breath")
	if br is Dictionary and now >= float(br.t0) and breath.get("t0", -1.0) != float(br.t0):
		breath = {"t0": float(br.t0), "o": e.pos, "a": float(br.a), "half": 0.0, "fill": Fill.new(), "ws": [_ragged(Vector2(64, 0), Vector2(600, 0), 3), _ragged(Vector2(64, 0), Vector2(600, 0), 8)]}
		breath.fill.cone(e.pos, float(br.a), deg_to_rad(50.0), 600.0, _h(e.pos), true)
		for i in 5:   # 头一口：从脸上喷出来
			var d := Vector2.from_angle(float(br.a) + 0.24 * float(i - 2))
			_mist(e.pos + d * 66.0 + Vector2(0, 12), 0.02 * absf(float(i - 2)), d * 170.0, i % 2 == 0)
		hit.light(e.pos + Vector2.from_angle(float(br.a)) * 130.0, 190.0, GLARE, 0.4)
	if breath.is_empty():
		return
	if not (br is Dictionary) and now < breath.t0 + 2.95:   # 半路被打断：不再伤人，剩下的飘完
		breath.t0 = now - 3.0
	var el: float = now - breath.t0
	if el > 3.5:
		breath = {}
		return
	var o: Vector2 = breath.o
	var a0: float = breath.a
	if el < 3.0:
		breath.half = deg_to_rad(lerpf(30.0, 50.0, el / 3.0))
		var al: float = minf(1.0, (3.0 - el) / 0.2)
		w.tb_flush()
		breath.fill.put(g.wcv, sheet, breath.half, 0.36 * al)
		_spread(g.wcv, o, a0, breath.half, 596.0, breath.ws, 0.6, false, -1.0, al)
	var half: float = breath.half
	var out: float = clampf((3.5 - el) / 0.4, 0.0, 1.0)
	for i in 36:
		var h0: int = absi(hash(Vector2i(i, 131)))
		var u: float = el * (0.62 + 0.3 * float(h0 % 10) / 10.0) + float(i) / 36.0
		var x: float = fmod(u, 1.0)
		if u < 1.0 and x > el * 2.4 or x < (el - 2.7) * 1.6:   # 风头还没到那么远；最后几口已经离了嘴边，不再出新的
			continue
		var h: int = absi(hash(Vector2i(i, int(u) + 50)))
		var d := Vector2.from_angle(a0 + half * (float(h % 200) / 100.0 - 1.0) * 0.88)
		var p: Vector2 = o + d * (46.0 + 530.0 * pow(x, 0.85)) + Vector2(0, 14)
		var m := _snow(p)
		m.a = minf(out, (1.0 - x) * 3.0) * 0.92
		_spr("puff", h / 800 % 2 * 6 + mini(int(x * 5.0) + int(3.0 * (1.0 - out)), 5), p, Vector2(32, 25), m, d.x < 0.0)
	for i in 7:   # 顺风的几道雪丝，压在人脚下，有几道贴着两边
		var h0: int = absi(hash(Vector2i(i, 77)))
		var u: float = el * (1.05 + 0.4 * float(h0 % 10) / 10.0) + float(i) / 7.0
		var x: float = fmod(u, 1.0)
		if u < 1.0 and x > el * 3.2 or x < (el - 2.8) * 2.4:
			continue
		var h: int = absi(hash(Vector2i(i, int(u))))
		var s: float = float(h % 200) / 100.0 - 1.0 if i % 3 > 0 else (0.93 if h % 2 == 0 else -0.93)
		var a: float = a0 + half * s * 0.97
		_gust(o + Vector2.from_angle(a) * (90.0 + 480.0 * x), a, h / 200 % 2, Color(1, 1, 1, minf(0.85 * out, (1.0 - x) * 5.0)))


## 一阵白风：烘了五个方向，其余左右上下翻
func _gust(p: Vector2, a: float, v: int, mod: Color) -> void:
	var d := Vector2.from_angle(a)
	var c: Array = CELLS.gust
	var sz := Vector2(c[2], c[3]) * PX
	var k: int = clampi(roundi(atan2(absf(d.y), absf(d.x)) / (PI / 8.0)), 0, 4)
	_emit(Rect2(((p - sz * 0.5) / PX).floor() * PX, Vector2(sz.x if d.x >= 0.0 else -sz.x, sz.y if d.y >= 0.0 else -sz.y)), Rect2(c[0] + c[2] * (k + 5 * v), c[1], c[2], c[3]), mod, false)


## ---- 崩落：银凇先被压得一晃一晃地歪过去，最后 0.2 秒整棵被掀起来、顺着道砸出去，在雪里躺一下再碎。已经碎了的那棵先从雪里顶出来
func _fell_new(fx, t: Dictionary, now: float) -> Dictionary:
	for s in fells:
		if s.p == t.pos:   # 上一回倒下的还躺着：先碎掉
			_break_tree(fx, s, now)
	fells = fells.filter(func(s): return s.p != t.pos)
	var a: float = float(t.ang)
	var sd: int = _h(t.pos)
	var fill := Fill.new()
	fill.line(t.pos + SOUTH, a, float(t.len), float(t.wid) + 8.0, sd, true)
	var s := {"p": t.pos, "a": a, "o": t.pos + SOUTH, "L": float(t.len), "r": float(t.wid) + 8.0, "t0": now, "t1": now + float(t.dur) - float(t.t), "stood": t.get("stood", true),
		"hit": -1.0, "seen": now, "h": sd, "fill": fill, "rim": _capsule(t.pos + SOUTH, a, float(t.len), float(t.wid) + 8.0, sd)}
	fells.append(s)
	return s


func _fells(fx, now: float) -> void:
	var c: Array = CELLS.felled
	var keep: Array = []
	for s in fells:
		if s.hit < 0.0 and now - s.seen > 0.05 or s.hit >= 0.0 and now > s.hit + 0.5:
			_break_tree(fx, s, now)
			continue
		keep.append(s)
		var d := Vector2.from_angle(s.a)
		var fl: bool = d.x < 0.0
		var end: int = clampi(roundi((atan2(d.y, absf(d.x)) + PI * 0.5) / (PI / 8.0)), 0, 8)
		var m := _lit(s.p)
		var root: Vector2 = s.p + Vector2(0, -6)   # 树身的根，插在雪堆里
		var rem: float = s.t1 - now
		if s.hit < 0.0 and rem > 0.2:
			var u: float = 1.0 if s.stood else clampf((now - s.t0) / 0.22, 0.0, 1.0)
			var k: float = clampf(1.0 - (rem - 0.2) / 0.8, 0.0, 1.0)
			var lean: float = 7.0 * k * k + (float(int(now * 24.0 + float(s.h)) % 2) if k > 0.45 else 0.0)
			var fwd := _fore(s.p)
			if fwd and _hides(s.p, 34.0, 84.0):
				m.a = 0.5
			for j in 7:   # 一层一层往旁边错开：越靠树尖歪得越多；从雪里顶出来时先见树尖
				var y: float = 5.0 + 5.0 * float(j)
				if y <= 4.0 + 36.0 * u:
					var off: float = roundf(lean * pow(1.0 - (float(j) + 0.5) / 7.0, 1.5)) * (-1.0 if fl else 1.0)
					_emit(Rect2(((root / PX).floor() + Vector2(off - 23.0, y - 40.0 + 36.0 * (1.0 - u))) * PX, Vector2(-c[2] if fl else c[2], 5.0) * PX), Rect2(c[0], c[1] + y, c[2], 5.0), m, fwd)
			_spr("heap_c", s.h % 4, s.p, Vector2(19, 10), m, fl, fwd)
			continue
		var u: float = 1.0 if s.hit >= 0.0 else clampf(1.0 - rem / 0.2, 0.0, 1.0)
		var i: int = roundi(float(end) * u)
		var a: float = -PI * 0.5 + PI / 8.0 * float(i)
		var q: Vector2 = root.lerp(s.p + SOUTH, u) + d * 76.0 * u + Vector2(0, -44.0 * sin(PI * u))
		if s.hit >= 0.0 and now - s.hit < 0.1:   # 砸进雪里：往下一沉，弹一下
			q.y += 4.0 if now - s.hit < 0.05 else -2.0
		_spr("felled", i, q + Vector2(cos(a) * (-1.0 if fl else 1.0), sin(a)) * 34.0, Vector2(23, 23), m, fl, _fore(q))
	fells = keep


## 躺着的树碎成树块：拿现成那套碎块图里大的几块，按倒下的方向摆好，各自弹开
func _break_tree(fx, s: Dictionary, _now: float) -> void:
	var d := Vector2.from_angle(s.a) if s.hit >= 0.0 else Vector2.UP
	var nv := d.orthogonal() * (-1.0 if d.x < 0.0 else 1.0)
	var o: Vector2 = s.p + SOUTH + d * 76.0 if s.hit >= 0.0 else s.p + Vector2(0, -6)
	for i in [0, 3, 4, 7, 10]:
		var q: Dictionary = fx._wchunks("rime").chunks[i]
		var t: Texture2D = fx._wt(str(q.file).get_basename())
		var u: float = 34.0 - float(q.y) - float(t.get_height()) * 0.5      # 离树根多高
		var v: float = float(q.x) + float(t.get_width()) * 0.5 - 12.0
		_chunk(fx, t, o + (d * u + nv * v) * PX, d * (u - 16.0) * 6.0 + nv * signf(v + 0.1) * fx.rng.randf_range(50.0, 110.0) + Vector2(0, -fx.rng.randf_range(110.0, 190.0)))
	_mist(o + d * 40.0)
	_mist(s.p + Vector2(0, 4), 0.04)


func _chunk(fx, t: Texture2D, p: Vector2, v: Vector2) -> void:
	if bits.size() < 60:
		bits.append([t, p, v, g.t, fx.rng.randf_range(0.25, 0.36), fx.rng.randf_range(-5.0, 5.0), _snow(p)])


## 银凇被冰凌砸碎（mech_fx._will_quake）：炸成几大块，树上的雪塌下来
func shatter(fx, p: Vector2) -> void:
	var meta: Dictionary = fx._wchunks("rime")
	var tw: float = float(meta.tree[0])
	var th: float = float(meta.tree[1])
	for i in range(0, meta.chunks.size(), 2):
		var q: Dictionary = meta.chunks[i]
		var t: Texture2D = fx._wt(str(q.file).get_basename())
		var c := Vector2(float(q.x) + t.get_width() * 0.5, float(q.y) + t.get_height() * 0.5)
		var d := (c - Vector2(tw * 0.5, th * 0.6)).normalized()
		_chunk(fx, t, p + (c - Vector2(tw * 0.5, th)) * PX, Vector2(d.x * 230.0, d.y * 120.0 - 150.0) * fx.rng.randf_range(0.7, 1.15))
	hit.light(p, 150.0, GLARE, 0.34)
	hit.splat(p, 84.0, g.t, _h(p) % 997, SPLAT, 1.2, 18)
	hit.frost_bits(p, 8, 80.0)
	for i in 3:
		_mist(p + Vector2(-30.0 + 30.0 * float(i), 4.0 + 6.0 * float(i % 2)), 0.03 * float(i), Vector2(40.0 * float(i - 1), 0.0), i == 1)


## ---- 冰桩（冰凌林）、冰峰：立着挡路的。冰峰照它身上扎出来的蓝冰刺，从地里捅出来（天上落的才是黑根亮尖）。
## 从北往南画，南边的盖着北边的
func _stakes(fx, e: Dictionary, now: float) -> void:
	var l: Array = []   # [脚下, 预警或者立着的, 是不是预警]
	for t in g.warns:
		if not t.done and _mine(t) and _kind(t) == "peak":
			l.append([t.pos, t, true])
	for o in e.get("obst", []):
		if str(o.get("kind", "")) == "pillar" or float(o.r) <= 18.0:
			l.append([o.pos, o, false])
	if l.size() > 1:
		l.sort_custom(func(a, b): return a[0].y < b[0].y)
	var tops := PackedVector2Array()
	for it in l:
		var p: Vector2 = it[0]
		var top := _fore(p)
		if not top and (g.ppos.y - p.y > 90.0 or absf(p.x - g.ppos.x) > 90.0):
			for q in tops:   # 北边挨着的那丛压在单位上面，它更靠南，也得跟上去，不然尖头被那丛的雪堆削平
				top = top or absf(q.x - p.x) < 100.0 and p.y - q.y < 130.0
		if top:
			tops.append(p)
		if it[2]:
			_peak_warn(it[1], now, top)
		else:
			_stake(fx, it[1], now, top)


func _peak_warn(t: Dictionary, now: float, top: bool) -> void:
	var k: float = float(t.t) / maxf(0.01, float(t.dur))
	var h: int = _h(t.pos)
	if k < 0.75 and h % 3 > 0:   # 一路往这边拱过来：两根冰峰中间先冒一簇小的
		var p: Vector2 = t.pos - Vector2.from_angle(float(t.get("pang", PI * 0.5))) * 36.0
		_rise("crys", h % 4, p, Vector2(19, 30), _lit(p), "heap_c", false, 0.75 * sin(PI * clampf(k / 0.75, 0.0, 1.0)), top)
	if k > 0.35:
		var sh: float = (2.0 if (int(now * 24.0) + h) % 2 == 0 else -2.0) if k > 0.7 else 0.0
		_rise("peak", h % 4, t.pos + Vector2(sh, 6.0), Vector2(33, 57), _lit(t.pos), "heap_p", false, 0.34 * (k - 0.35) / 0.65, top)


func _stake(fx, o: Dictionary, now: float, top: bool) -> void:
	var big: bool = str(o.get("kind", "")) == "pillar"
	if not o.has("fx_t0"):
		o["fx_t0"] = now   # 落影（mech_fx._will_lightpass）照它算
	var h: int = _h(o.pos)
	var left: float = float(o.until) - now
	if left < 0.12:   # 从上往下碎：碎冰沿着刺身几处一起崩，底下剩一截残桩矮下去，雪沫漫上来盖住
		if not o.get("fx_shat", false):
			o["fx_shat"] = true
			for j in 4 if big else 2:
				_bits(fx, o.pos + Vector2(0, -8.0 - (26.0 if big else 22.0) * float(j)), 3, "chip", 160.0 if big else 130.0, 0.7)
			_bits(fx, o.pos, 3, "lump", 80.0, 0.8)
			_mist(o.pos + Vector2(0, 6), -0.08)
		var u: float = lerpf(0.2, 0.6, clampf(left / 0.12, 0.0, 1.0))
		if big:
			_rise("peak", h % 4, o.pos + Vector2(0, 6), Vector2(33, 57), _lit(o.pos), "heap_p", false, u, top)
		else:
			_rise("stake", h % 6, o.pos + Vector2(0, 4), Vector2(22, 48), _lit(o.pos), "heap_c", false, u, top)
		return
	if big:
		var u: float = clampf((now - float(o.fx_t0)) / 0.1, 0.0, 1.0)
		fx._ground_shadow(o.pos + Vector2(8, 5), 26.0 * u, 0.9)
		_rise("peak", h % 4, o.pos + Vector2(0, 6), Vector2(33, 57), _lit(o.pos), "heap_p", false, lerpf(0.34, 1.0 if float(o.get("ps", 1.0)) > 0.9 else 0.8, u), top)   # 岔出去的那几根埋得深，矮一截
	else:
		_stand("stake", h % 6, o.pos + Vector2(0, 4), Vector2(22, 48), _lit(o.pos), false, 1.0, top)


## 银凇（立着的、正要倒的）脚下那圈平的雪：贴着地，雪崩、雪浪、光柱都从它上面过
func _skirts(fx, e: Dictionary, now: float) -> void:
	for t in e.get("trees", []):
		if float(t.dead_t) <= 0.0:
			fx._snow_skirt(t.pos, fx._beat(now))
	for s in fells:
		fx._ground_shadow(s.p + Vector2(4, 2), 22.0)
		fx._snow_skirt(s.p, 0.0)


## 地图上的小蘑菇、草丛平常和单位一起排前后，会浮在漫过来的雪、长在它前头的藤上面：雪和藤占着的那一片，改在它们底下画
func _low_props() -> void:
	if slides.is_empty() and wave.is_empty() and groves.is_empty():
		return
	var up: Array = []
	for pr in g.map.sort_props:
		if g.map._props_by_name.has(pr[0]) and _swept(pr[1]):   # 大树、大石头不在这张表里，照旧
			g.map.draw_sort_prop(pr)
		else:
			up.append(pr)
	g.map.sort_props = up


func _swept(p: Vector2) -> bool:
	for q in slides:
		if absf(p.x - float(q.x)) < LANE + 26.0:
			return true
	if not wave.is_empty() and p.distance_to(wave.o) < WAVE_R + 30.0 and (p - (wave.o as Vector2)).dot(Vector2.from_angle(float(wave.a))) > 0.0:
		return true
	for s in groves:
		for it in s.l:
			if absf(p.x - it[0].x) < 60.0 and p.y < it[0].y and p.y > it[0].y - 120.0:
				return true
	return false


## 完好的银凇：树在队长南边的压在人上面，正好挡着他、或者挡着被藤捆住等人救的队友就半透明，其余画在单位底下。弹幕都露在树上面
func _trees(fx, e: Dictionary, over: bool) -> void:
	for t in e.get("trees", []):
		if float(t.dead_t) > 0.0:
			continue
		var p: Vector2 = t.pos
		if (p.y > g.ppos.y + 4.0) == over:
			var hide: bool = over and (_hides(p, 26.0, 84.0) or _on_held(p))
			fx._wdraw("rime_tree_cracked" if int(t.hits) > 0 else "rime_tree", p, 1.0, Color(1, 1, 1, 0.5) if hide else Color.WHITE)


## ---- 本体
func _feet(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, float(e.r) * 0.8 + 6.0)


## 冰甲 = 绕身的寒风（换掉八边形冰壳）：身子两侧各一弯往上卷的风，一前一后；半血后多一对、更快；银凇砸碎的破绽里没有风
func _wind(e: Dictionary, now: float, front: bool) -> void:
	if float(e.get("tree_vuln", 0.0)) > now or e.get("coma", false):
		return
	var low: bool = float(e.hp) <= float(e.maxhp) * 0.5
	var c: Array = CELLS.wind
	var sz := Vector2(c[2], c[3]) * PX
	var o: Vector2 = _feet(e)
	for i in (2 if low else 1):
		var sg: float = 1.0 if front == (i == 0) else -1.0
		var f: int = int(now * (15.0 if low else 9.0) + float(i) * 2.3 + (0.0 if front else 2.6)) % 5
		var x: float = roundf((o.x + sg * (30.0 + 8.0 * float(i))) / PX) * PX
		var y: float = roundf((o.y - 172.0 + 10.0 * float(i)) / PX) * PX
		g.wcv.draw_texture_rect_region(tx, Rect2(x if sg > 0.0 else x - sz.x, y, sz.x * sg, sz.y), Rect2(c[0] + c[2] * f, c[1], c[2], c[3]), Color(1, 1, 1, 0.62 if front else 0.8))


## 星星眼：平时亮着、偶尔闪一下；要出手时渐渐亮起来，出手那一刻大亮，两颗之间拉一道光
func _eyes(w, e: Dictionary, now: float) -> void:
	if e.get("coma", false):
		return
	var a: float = now - look_t
	var i: int = 3 if a < 0.12 else (2 if a < 0.5 or wind_up or fmod(now, 3.1) < 0.1 else 1)
	var o: Vector2 = _feet(e) + w._eoff(e)
	var sg: float = 1.0 if float(e.fx) >= 0.0 else -1.0
	if i > 1:
		_spr("flare", i - 2, o + Vector2(sg * (EYES[0].x + EYES[1].x) * 0.5, EYES[0].y), Vector2(38, 3), glow)
	for q in EYES:
		_spr("eye", i, o + Vector2(sg * q.x, q.y), Vector2(17, 20), glow)


## 看本体这一刻在做什么动作（will.gd 点的名）：大招出手那一下眼睛大亮，身上的雪抖下来
func _acts(fx, e: Dictionary, now: float) -> void:
	wind_up = false
	for sp in e.get("pose_q", []):
		var act: String = str(sp.get("act", ""))
		if act == "":
			continue
		var rel: float = float(sp.rel)
		if rel > now:
			wind_up = wind_up or rel - now < 0.6
		elif rel > acted and now - rel < 0.2:
			acted = rel
			look_t = rel
			var n: int = 9 if act == "sigh" else 5
			for k in n:
				var u: float = float(k) / float(n - 1) - 0.5
				_bits(fx, body + Vector2(u * 170.0, -96.0 + absf(u) * 130.0), 1, "lump", 70.0, 0.35)
			if act == "sigh":
				_mist(body + Vector2(-92, 4), 0.0, Vector2(-60, 0))
				_mist(body + Vector2(88, 6), 0.0, Vector2(60, 0))


## 砸断的冰藤（破绽里可以打的那一截）：从本体脚下贴地爬过来，拱出雪面，断口朝人；描金 + 心跳 = 去打它，挨打白闪
func _rope(fx, e: Dictionary, now: float) -> void:
	var o = e.get("ice_root")
	var live: bool = o is Dictionary and not o.dead
	if rope != null and (not live or rope_p != o.root_p):
		_snap(rope, 0.3)
		_bits(fx, rope_p, 8, "chip", 150.0)
		_mist(rope_p)
		rope = null
	if not live:
		return
	if rope == null:
		rope_p = o.root_p
		rope_t = now
		var a: Vector2 = _feet(e)
		var d: Vector2 = rope_p + Vector2(0, -14) - a
		var line := PackedVector2Array()
		var n: int = maxi(2, int(d.length() / 20.0))
		for i in n + 1:
			var u: float = float(i) / float(n)
			line.append(a + d * u + d.orthogonal().normalized() * sin(u * TAU) * minf(34.0, d.length() * 0.12))
		rope = Vine.new(a, (line[1] - line[0]).angle(), _h(rope_p), 9999, 9999)
		rope.soft = true
		_walk(rope, line)
	rope.show(ceili(float(rope.n) * clampf((now - rope_t) / 0.22, 0.0, 1.0)))
	_put(rope)


## 召来的裂兽族母：落点的雪先一下一下翻起来，到点冲起一股，它从里面钻出来（will.gd _call）
func _pack(fx, e: Dictionary, now: float) -> void:
	var o = e.get("pack")
	if not (o is Dictionary):
		return
	var n: int = int((now - float(o.t0)) / 0.16)
	if now >= float(o.t1):
		e.erase("pack")
		for p in o.p:
			_spill(p, 1.6)
			_mist(p + Vector2(0, 6), 0.0, Vector2.ZERO, true)
			_mist(p + Vector2(-16, 8), 0.04, Vector2(-50, 0))
			_mist(p + Vector2(16, 8), 0.04, Vector2(50, 0))
			_bits(fx, p, 5, "lump", 130.0)
	elif n > int(o.get("n", -1)):
		o["n"] = n
		for i in o.p.size():
			var p: Vector2 = o.p[i] + Vector2(fx.rng.randf_range(-14.0, 14.0), fx.rng.randf_range(0.0, 10.0))
			_mist(p, 0.03 * float(i))
			_bits(fx, p, 1, "lump", 60.0, 0.5)
			if n == 1 or n == 4:
				_spill(o.p[i], 1.2)


func _root(fx, e: Dictionary, now: float) -> void:
	var o = e.get("ice_root")
	if rope == null or not (o is Dictionary):
		return
	var up: float = clampf((now - rope_t - 0.18) / 0.1, 0.0, 1.0)
	if up <= 0.0:
		return
	var hb: float = fx._beat(now)
	var hurt: bool = now - float(o.get("hurt_t", -9.0)) < 0.08
	var fwd: bool = rope_p.y > g.ppos.y + 4.0
	if up >= 1.0:
		var gc := Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb))
		for q in ([Vector2.ZERO] if hb < 0.35 else [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]):
			_spr("root", 1, rope_p + q, Vector2(28, 44), gc, false, fwd)
		_spr("root", 1 if hurt else 0, rope_p, Vector2(28, 44), Color.WHITE if hurt else _lit(rope_p), false, fwd)
	else:
		_rise("root", 0, rope_p, Vector2(28, 44), _lit(rope_p), "heap_p", false, up)


## 落在 p 的是哪一根 [大中小, 哪种斜度]：大的一行里偶尔一根
func _spear(p: Vector2, small: bool) -> Array:
	var h: int = _h(p)
	return ["spear_l" if h % 8 == 0 and not small else ("spear_s" if h % 2 == 0 else "spear_m"), h / 8 % 3]


## ---- 空中：砸下来的冰凌。头两帧还淡着，越落越快；落点在队长北边的画在人底下（under），从他头上过的那根半透明
func _spears(under: bool) -> void:
	var q: Vector2 = g.ppos
	for t in g.warns:
		if t.done or not _mine(t):
			continue
		var rem: float = float(t.dur) - float(t.t)
		if rem >= FALL or (t.pos.y < q.y - 4.0) != under:
			continue
		var k: String = _kind(t)
		if k != "lance" and k != "stake":
			continue
		var s := _spear(t.pos, k == "stake")
		var cell: String = s[0]
		var i: int = s[1]
		var f: float = 1.0 - rem / FALL
		var p: Vector2 = t.pos - Vector2(sin(TILT[i]), cos(TILT[i])) * DROP * (1.0 - 0.35 * f - 0.65 * f * f)
		var m := _lit(t.pos)
		if f < 0.1 or not under and _bars(p, cell, i):
			m.a = 0.5
		_spr(cell, i, p, TIP[cell][i], m)


## 铺在地上的碎雪：垫在所有立着、躺着的东西底下
func _spilt(now: float) -> void:
	var keep: Array = []
	for q in spills:
		var u: float = (now - float(q[1])) / float(q[4])
		if u < 1.0:
			keep.append(q)
			_spr("spill", q[2], q[0], Vector2(33, 14), Color(_snow(q[0]), minf(1.0, (1.0 - u) * 2.0)), q[3])
	spills = keep


## 白爆、雪沫、树块（在队长身后的画在单位下面）
func _smoke(now: float) -> void:
	var cv = g.wcv
	var keep: Array = []
	for m in mists:
		var age: float = now - float(m[1])
		if age >= 0.48:
			continue
		keep.append(m)
		if age >= 0.0:
			var p: Vector2 = m[0] + m[5] * age * (1.0 - age / 0.96)   # 往外飘的，到散时正好停住
			var c: Color = m[6]
			var fwd := _fore(p)
			var tall: bool = m[2] == "plume"
			if fwd and _hides(p, 44.0, 84.0 if tall else 40.0):
				c.a = 0.4
			c.a = _dim(p, c.a)
			_spr(m[2], int(m[3]) + int(age / 0.08), p, Vector2(32, 50) if tall else Vector2(32, 25), c, m[4], fwd)
	mists = keep
	keep = []
	for q in bits:
		var age: float = now - float(q[3])
		if age > float(q[4]) + 0.15:
			continue
		keep.append(q)
		var ta: float = minf(age, float(q[4]))
		var t: Texture2D = q[0]
		var sz := Vector2(t.get_width(), t.get_height()) * PX
		cv.draw_set_transform(((q[1] + q[2] * ta + Vector2(0, 450.0 * ta * ta)) / PX).round() * PX, float(q[5]) * ta)
		cv.draw_texture_rect(t, Rect2(-sz * 0.5, sz), false, Color(q[6], minf(1.0, (float(q[4]) + 0.15 - age) / 0.15)))
	cv.draw_set_transform(Vector2.ZERO)
	bits = keep
	keep = []
	for q in hits:
		var age: float = now - float(q[1])
		if age < 0.0:
			keep.append(q)
			var s := _spear(q[0], q[3])
			var fwd := _fore(q[0])
			_spr(s[0], s[1], q[0], TIP[s[0]][s[1]], _lit(q[0]) * Color(1, 1, 1, 0.5 if fwd and _bars(q[0], s[0], s[1]) else 1.0), false, fwd)
		elif age < 0.2:
			keep.append(q)
			_spr("hit", int(q[2]) / 2 * 4 + int(age / 0.05), q[0], Vector2(31, 35), glow, int(q[2]) % 2 == 1, _fore(q[0]))
	hits = keep


func _chips(now: float) -> void:
	var keep: Array = []
	for q in chips:
		var age: float = now - float(q[2])
		var v: Vector2 = q[1]
		var land: float = -2.0 * v.y / 950.0   # 落回起跳那么高
		if age > land + 0.2:
			continue
		keep.append(q)
		var ta: float = minf(age, land)
		var p: Vector2 = q[0] + v * ta + Vector2(0, 475.0 * ta * ta)
		match q[3]:
			"lump":
				_spr("lump", q[4], p, Vector2(8, 8), q[5])
			"chip":
				_spr("chip", (int(q[4]) + int(ta * 14.0)) % 8, p, Vector2(5, 5), q[5])
			_:   # 断藤：两头是断茬的一截，顺着原来的方向断下来，翻着飞
				var n: int = q[4]
				var c: Color = q[5]
				if absf(p.x - g.ppos.x) < 32.0 and p.y > g.ppos.y - 88.0 and p.y < g.ppos.y + 6.0:   # 从队长身前飞过
					c.a *= 0.5
				_spr("stick", posmod(n + int(ta * 14.0) * (1 if v.x > 0.0 else -1), 8) + (8 if n >= 16 else 0), p, Vector2(14, 14), c)
	chips = keep


## 它倒下以后还有没有没画完的
func busy() -> bool:
	return rope != null or hit.busy() or not (river.is_empty() and wave.is_empty() and breath.is_empty()) or [hits, chips, mists, spills, bits, snaps, surges, groves, horns, fells, slides, beams].any(func(l): return not l.is_empty())


## ---- 每帧三遍，都压在敌弹下面。它倒下以后 e 是空的，还在飞的碎块照样落完
## 地上的藤、河道、雪道：预警底下
func ground(fx, w, e: Dictionary, now: float) -> void:
	if tx == null:   # 手机网页登场前已经提前读好（game.PF_RES）
		tx = load("res://themes/sami/fx/will/canon.png")
	var dt: float = clampf(now - last_t, 0.0, 0.1)
	last_t = now
	body = _feet(e) if not e.is_empty() else Vector2(1e6, 1e6)
	glow = FD.capc(GLOW)
	lit_on = Look.actor_mod_begin(g) == 2
	if lit_on and Look._lt.is_empty():
		Look.actor_mod_lut_build()
	if sheet == null:
		sheet = Fill.sheet(fx, fx.WPAL[WP][0])
	risky.clear()
	_watch(fx, w, e, now)
	_wave_tick(fx, e, now, dt)
	_slide_tick(fx, e, now, dt)
	w.tb_flush()
	if not e.is_empty():
		fx._will_curtain_front(w, g.wcv, e, now)   # 三幕北边雪幕的边：垫在预警、人和弹底下
	_slide_ground(now)
	if not hold.is_empty():
		var br = e.get("breath")
		if now > hold.until or (wave.get("end", 0.0) < 0.0 if hold.k == "wave" else br is Dictionary and now >= float(br.t0)):
			hold = {}
		else:
			_cone_warn(w, g.wcv, hold.t, 1.0, 0)
	if not wave.is_empty() and wave.end < 0.0:
		var i0: int = clampi(ceili((float(wave.r) - 64.0) / (WAVE_R - 64.0) * float(wave.ws[0].size() - 1)), 0, wave.ws[0].size())
		wave.fill.put(g.wcv, sheet, 1.0, WARN_K * 0.8, float(wave.r) / WAVE_R)
		_spread(g.wcv, wave.o, float(wave.a), PI / 6.0, WAVE_R, [wave.ws[0].slice(i0), wave.ws[1].slice(i0)], 0.4, false)
	_river(e, now)
	_rope(fx, e, now)
	_pack(fx, e, now)
	_surge(fx, e, now, dt)
	_snaps(fx, now)
	_breath(w, e, now)   # 贴着地刮：接着来的崩落、冰凌，道子和边都露在雪沫上面


## 立着的、贴地滚的：预警上面。在队长身前的先排着，front 里压到单位上面画
func mid(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	fore.clear()
	cover = false
	if not e.is_empty():
		var open: float = float(e.get("tree_vuln", 0.0)) - now
		if open > 0.0:   # 砸碎银凇的破绽：脚下一圈金沙倒着走（docs/spec/boss.md，最终 Boss 破绽都有这圈；render/break_ring 只认 break_t）
			fx.break_ring({"pos": e.pos + Vector2(0, 10), "r": 84.0}, clampf(open / maxf(0.1, float(e.get("brk_len", open))), 0.0, 1.0), true)   # 亮的那段往身前收：收在背后会被身子挡住
	hit.splats_draw(w, now)
	_spilt(now)
	_skirts(fx, e, now)
	_low_props()
	_beams(now)
	_horns(now)
	_slide(now)
	_root(fx, e, now)
	_coils(fx, now)
	_wave(now)
	_crys(e)
	_fells(fx, now)
	_groves(fx, now)
	_stakes(fx, e, now)
	_trees(fx, e, false)
	_smoke(now)
	_spears(true)
	if not e.is_empty():
		_wind(e, now, false)


func front(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	_trees(fx, e, true)
	for q in fore:
		g.wcv.draw_texture_rect_region(tx, q[0], q[1], q[2])
	fore.clear()
	if cover and g.squad != null:   # 队长什么时候都得看得见；敌弹照样在他上面
		var o = g.squad.leader()
		if o != null and o.pos != Vector2.INF and o.cmd_down <= 0.0 and not o.arriving():
			o.draw_body()
			o._cv_flush()
	_chips(now)
	if not e.is_empty():
		_wind(e, now, true)
		_acts(fx, e, now)
		if glare[0] == now:
			_rays(w, e, glare[1])
	_spears(false)
	if not e.is_empty():
		_eyes(w, e, now)

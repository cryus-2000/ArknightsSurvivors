extends RefCounted
## 双王画面照原作改（docs/448 §10.8，旋钮 boss/twin_canon，缺省 0 = 现状）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 归属照 docs/448 §10.5：沙归场地和路加；哈兰归钢刃、红黑火、黑石和红白雷。
## 小件烘在 fx/twin/props.png（tools/sami_twin_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const D = preload("res://scripts/data.gd")

const Hit = preload("res://themes/sami/mech/canon_hit.gd")

const PX := 2.0

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"khan_flag": [0, 0, 44, 84, 4],
	"luka_flag": [176, 0, 52, 84, 4],
	"star": [0, 84, 64, 72, 5],
	"spark": [320, 84, 26, 30, 4],
	"rock": [320, 114, 13, 13, 8],
	"flare": [320, 128, 44, 18, 2],
	"beam": [0, 156, 22, 64, 4],
	"bolt": [88, 156, 52, 112, 3],
	"smoke": [244, 156, 40, 38, 6],
	"sand": [244, 194, 40, 38, 6],
	"arms": [244, 232, 40, 74, 2],
}

const STAR_T := [0.04, 0.1, 0.17, 0.24, 0.3]     # 四角星五格各到几秒

const STEP_ROLL := [[0.0, -9.0, -46.0, 0.0], [0.05, 11.0, -26.0, 0.03], [0.42, -7.0, 34.0, 0.1], [0.97, 6.0, 40.0, 0.24], [0.92, -12.0, 24.0, 0.2]]   # 退开一步沿路的烟沙：[走到几成, 偏左右, 顺着走的方向滚多远, 晚几秒]

const GLOW := Color(1.3, 1.3, 1.3)               # 自己发亮的（雷、光柱、星）：抵掉场地压暗

const CAMP := {"khan": Vector2(-380, 0), "lion": Vector2(380, 0)}   # 两边营地离场心，同 twin.gd CAMP_DX

const FLAG_T := 0.36                             # 营旗从地里升起来多久

const GLARE := {"khan": Color(1.2, 0.34, 0.26), "lion": Color(1.05, 0.56, 0.14)}   # 照地：哈兰的红雷，路加的金光
const SPLAT := {"khan": [Color8(24, 16, 22), Color8(66, 46, 54), Color8(140, 38, 32)], "lion": [Color8(96, 70, 36), Color8(178, 140, 78), Color8(236, 208, 140)]}   # 溅开的：黑灰带火星 / 沙

var g
var hit                      # 命中质感（canon_hit.gd）：照地光、溅痕、火星

var ride                     # 决胜换形态的坐骑（twin_ride.gd，docs/448 §10.10）
var duel                     # 对冲的起手式、对砍、震退（twin_duel.gd，docs/448 §10.12）

var fall                     # 倒下以后：身子散掉、兵器落下来插进地里（twin_fall.gd，docs/448 §10.10）

var land                     # 大圈砸下来铺满整圈（twin_land.gd，docs/448 §10.11）

var tx: Texture2D

var leads: Array = []      # 光柱要落下的地方：先牵下来一线光（twin_warn 每帧报）

var bolts: Array = []      # [落点, 出生 t, 种子, 几段高]

var stars: Array = []      # [中心, 出生 t, 大不大]

var rocks: Array = []      # [起点, 初速, 出生 t, 落地时比起点低多少, 图号]

var smokes: Array = []     # [脚下, 出生 t, 翻不翻, 往外滚多远, 黑烟还是沙]

var veils: Array = []      # 同上，画在人马前面

var fv := 0.0              # 头上的火攒到第几颗

var fv_t := -1.0

var flags := {}            # 哪一场的营旗已经破土（那一场开打的 t）：谁 → t

var _band: Texture2D

var _gusts := {}           # 圈往里收时的那几团烟沙："khan" 黑烟 / "lion" 金沙 → 六张

var beds := {}             # 地上的沙带，排好一次记着：名 → [哪一次, [两张图各自的顶点 / 贴图坐标 / 序号 / 图], 沙包 [位置, 大小], 全长]

var ahead = null           # 登场前要先读好的动作帧条，从尾上取（null = 还没到时候）

var ahead_t := 0.0

var ahead_ask := {}        # 已经交给后台线程在读的（twin.gd ask_strip）

var ai_src = null          # 双王的行为脚本，开局就载入、一直拿着

var _last := {}            # 两位都倒下以后接着画营旗和插地的兵器用：{c 场心, f 先倒的那位, t 最后一次有人活着}

const LINGER := 8.0        # 最后一位倒下后还画几秒：击破演出不到 3 秒，不让旗和兵器在那一帧凭空没掉


func _init(game) -> void:
	g = game
	hit = Hit.new(game)
	ride = preload("res://themes/sami/mech/twin_ride.gd").new(game)
	duel = preload("res://themes/sami/mech/twin_duel.gd").new(game)
	fall = preload("res://themes/sami/mech/twin_fall.gd").new(game)
	land = preload("res://themes/sami/mech/twin_land.gd").new(game)
	if on():
		ai_src = load("res://scripts/enemies/bosses/sami/twin.gd")   # 编译一次约 0.2 秒。放在载入画面里做，别等第一次用到（登场前 30 秒，正在打怪）


func on() -> bool:
	if Bal.v("boss/twin_canon", 0.0) <= 0.0:
		return false
	if tx == null:
		tx = load("res://themes/sami/fx/twin/props.png")
	return tx != null


## 登场前 30 秒（spawner 这时定下最终 Boss 是哪一组）起，隔 0.15 秒备一样：预警和落地的排布、烟沙贴图、开场要用的动作帧条。
## 等到用的那一帧再做，一样要卡 3–20 毫秒，开场对撞那几秒就一顿一顿的
func get_ready(fx) -> void:
	var s = g.spawner
	if g.t < ahead_t or s._pre_idx <= s.boss_idx or not s._pre_group.has("khan"):
		return
	ahead_t = g.t + 0.15
	var ai = g.bai.boss("khan")
	if ahead == null:   # 手机网页只先备开场对撞那几条（4 MB），别的照旧进场再读：登场前正是小怪最多、内存最高的时候，全备要多占 25 MB
		ahead = ai.duel_strips("e_sami_khan") + ai.duel_strips("e_sami_lion") if Cfg.mobile_web() else ai.first_strips("e_sami_khan") + ai.first_strips("e_sami_lion")
	elif not ahead.is_empty():
		ai.next_strip(ahead, ahead_ask)
		for n in ahead.slice(-2):   # 后面两条让后台线程先读着
			ai.ask_strip(ahead_ask, str(n))
	elif land.todo > 0:
		land.prep()
	elif fx.twarn.todo > 0:
		fx.twarn.prep(fx)
	elif _gusts.size() < 2:
		_gust_set(_gusts.has("khan"))
	else:
		band(fx)


## 哈兰预警用的黑烟带 / 黑烟团：和沙带、沙团同一套烘法，换成近黑带红
func band(fx) -> Texture2D:
	if _band == null:
		_band = fx._fog_tex(128, 32, 2051, false, Color(0.3, 0.05, 0.04), Color(0.07, 0.04, 0.05))
	return _band


## 贴地的一团烟沙：横着拉长、四周散开；1 格 = 2 世界像素
func _gust(w: int, sd: int, lo: Color, hi: Color) -> Texture2D:
	var h: int = w * 5 / 8
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 0.1
	n.fractal_octaves = 3
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var f: float = clampf(1.0 - Vector2((x + 0.5) / w * 2.0 - 1.0, (y + 0.5) / h * 2.0 - 1.0).length(), 0.0, 1.0)
			var v: float = n.get_noise_2d(x * 0.7, y * 1.5) * 0.5 + 0.5
			var a: float = floorf(clampf((v * 1.7 - 0.3) * smoothstep(0.0, 0.6, f) * 1.5, 0.0, 1.0) * 4.0) / 4.0
			img.set_pixel(x, y, Color(lo.lerp(hi, clampf(v * 1.6 - 0.3, 0.0, 1.0)), a))
	return ImageTexture.create_from_image(img)


func _gust_set(gold: bool) -> Array:
	var key: String = "lion" if gold else "khan"
	if not _gusts.has(key):
		var lo: Color = Color(0.7, 0.5, 0.18) if gold else Color(0.34, 0.07, 0.05)
		var hi: Color = Color(0.98, 0.82, 0.4) if gold else Color(0.07, 0.045, 0.055)
		_gusts[key] = range(6).map(func(i): return _gust([18, 28, 40][i / 2], 2071 + i * 13, lo, hi))
	return _gusts[key]


## 地上的沙带：沿路叠一团团贴地的沙，横着错开、上下左右随机翻。沙团边上是虚的，hw 要比判定半宽大三成上下，看得见的沙才铺得到判定边。原来一段路画一个长方形，拐弯处露方角、两头像刀切的。
## 每条只排一次，之后整片交给画布。sz = 用哪一档沙团（0 小 / 1 中 / 2 大）；step = 沿路隔沙团的几成放下一团；gap > 0 时两边再散几个沙包，疏密不等
func _bed(key: String, tag: float, pts: Array, hw: float, sz: int, step: float, gap := 0.0) -> Array:
	if beds.has(key) and beds[key][0] == tag:
		return beds[key]
	var T: Array = _gust_set(true).slice(sz * 2, sz * 2 + 2)
	var ts: Vector2 = T[0].get_size() * PX
	var lay: Array = T.map(func(t): return [PackedVector2Array(), PackedVector2Array(), PackedInt32Array(), t])
	var dunes: Array = []
	var sd: int = int(tag * 1000.0)
	var i := 0
	var s := 0.0
	var next := [gap * 0.3, gap * 0.7]
	var len0 := 0.0
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var L: float = a.distance_to(pts[k + 1])
		if L < 1.0:
			continue
		var d: Vector2 = ((pts[k + 1] as Vector2) - a) / L
		var n: Vector2 = d.orthogonal()
		var room: float = maxf(4.0, hw - 0.36 * (ts * n).length())   # 沙团扁：路横着走时上下错开得多，竖着走时左右错开得少
		while s < L:
			var h: int = absi(hash(Vector2i(sd, i)))
			var side: float = room * (float(h % 97) / 48.0 - 1.0)
			var tl: Vector2 = ((a + d * s + n * side - ts * 0.5) / PX).floor() * PX
			var q: Array = lay[(h >> 5) % 2]
			var b: int = q[0].size()
			var u0: float = float((h >> 8) & 1)
			var v0: float = float((h >> 9) & 1)
			q[0].append_array([tl, tl + Vector2(ts.x, 0), tl + ts, tl + Vector2(0, ts.y)])
			q[1].append_array([Vector2(u0, v0), Vector2(1.0 - u0, v0), Vector2(1.0 - u0, 1.0 - v0), Vector2(u0, 1.0 - v0)])
			q[2].append_array([b, b + 1, b + 2, b, b + 2, b + 3])
			s += (ts * d).length() * step * (0.7 + 0.6 * float((h >> 11) % 83) / 83.0)
			i += 1
		s -= L
		for j in 2:
			while gap > 0.0 and float(next[j]) < len0 + L:
				var h2: int = absi(hash(Vector2i(sd + 7 + j, int(next[j]))))
				dunes.append([(a + d * (float(next[j]) - len0) + n * (hw * 0.8 + 5.0 * (float(h2 % 89) / 44.0 - 1.0)) * (1.0 if j == 0 else -1.0)).snapped(Vector2(PX, PX)), 3.5 + 4.0 * float((h2 >> 7) % 71) / 71.0])
				next[j] = float(next[j]) + gap * (0.45 + 1.4 * float((h2 >> 13) % 79) / 79.0)
		len0 += L
	beds[key] = [tag, lay, dunes, len0]
	return beds[key]


## f = 从头上起画多长一截（0–1）
func _bed_draw(cv, b: Array, col: Color, f := 1.0) -> void:
	for q in b[1]:
		var idx: PackedInt32Array = q[2] if f >= 1.0 else q[2].slice(0, roundi(float(q[2].size() / 6) * f) * 6)
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), idx, q[0], PackedColorArray([col]), q[1], PackedInt32Array(), PackedFloat32Array(), q[3].get_rid())


const RIVER_HW := 68.0   # 沙团边上是虚的：按判定半宽 50 排，40 以外就看不见沙了；按 68 排才铺得到判定边

const RIVER_STEP := 0.12


## 流沙河：暗沙的河床，中间一道亮沙，上面的沙纹顺着弯往下漂（长短不一，头尾渐隐）。往哪边漂就往哪边推。
## 起来之前那一秒是预警：沙从路加那头往哈兰那头漫，漫到哪儿两道沙沿描到哪儿（原来是九个黑烟圈带红裂纹，和哈兰的火一个样）
func river(fx, w, cv, rv: Dictionary, al: float, now: float) -> void:
	var b: Array = _bed("river", float(rv.t0), rv.pts, RIVER_HW, 2, RIVER_STEP)
	var k: float = 1.0 - (float(rv.t0) - now)   # 预警 0 → 1，之后就是河
	_bed_draw(cv, b, Color(0.8, 0.77, 1.1, 0.5 * al), clampf(k * 1.3, 0.0, 1.0))   # 乘在金沙上，调回场地的沙色
	if k < 1.0:
		if b.size() == 4:
			b.append(_shore(rv, float(b[3])))
		_banks(fx, w, b[4], float(rv.t0), k)
		return
	al *= clampf((k - 1.0) / 0.25, 0.0, 1.0)
	_bed_draw(cv, _bed("river2", float(rv.t0), rv.pts, 26.0, 1, 0.23), Color(0.95, 1.0, 1.6, 0.42 * al))
	var L: float = maxf(120.0, float(b[3]))
	if b.size() < 6:   # 沙纹的 [起点, 长, 速度, 偏多少, 颜色] 也只排一次
		b.resize(5)
		b.append(range(clampi(int(L / 50.0), 5, 14)).map(func(i):
			var h: int = absi(hash(Vector2i(int(float(rv.t0) * 1000.0), 500 + i)))
			var f2: float = float((h >> 8) % 89) / 89.0
			return [float(h % 97) / 97.0, (28.0 + 44.0 * f2) / L, (70.0 + 50.0 * f2) / L, 56.0 * (float((h >> 15) % 83) / 82.0 - 0.5), Color(0.93, 0.83, 0.62, 0.85) if h % 3 > 0 else Color(0.36, 0.26, 0.16, 0.7)]))
	var p0: Vector2 = rv.pts[0]
	var ax: Vector2 = (rv.pts[-1] as Vector2) - p0
	var n: Vector2 = ax.orthogonal().normalized()
	var P := PackedVector2Array()
	var C := PackedColorArray()
	for q in b[5]:
		var du: float = q[1]
		var u: float = fposmod(q[0] + (now - float(rv.t0)) * q[2], 1.0) * (1.0 + du) - du
		var col: Color = q[4]
		col.a *= clampf(minf(u + du, 1.0 - u) * L / 36.0, 0.0, 1.0) * al
		var a := Vector2.ZERO
		for j in 4:
			var v: float = clampf(u + du * float(j) / 3.0, 0.0, 1.0)
			var e: Vector2 = p0 + ax * v + n * (sin(v * TAU) * float(rv.amp) + q[3])   # 同 twin.gd _sand_river 的弯法
			if j > 0:
				P.append(a)
				P.append(e)
				C.append(col)
			a = e
	cv.draw_multiline_colors(P, C, 3.0)


## 流沙河的沿：离河心 50（= 判定边）的一整圈外廓，两头是圆的。弯得急的地方内侧那道会折回河里，折进去的点不要。每条河只算一次，[[起, 止, 漫到几成才描], …]
func _shore(rv: Dictionary, L: float) -> Array:
	var p0: Vector2 = rv.pts[0]
	var ax: Vector2 = (rv.pts[-1] as Vector2) - p0
	var n: Vector2 = ax.orthogonal().normalized()
	var N: int = clampi(int(L / 14.0), 16, 72)
	var mid := PackedVector2Array()
	var out: Array = [[], []]   # 两侧各一串 [点, 漫到几成]
	for i in N + 1:
		mid.append(p0 + ax * (float(i) / float(N)) + n * sin(float(i) / float(N) * TAU) * float(rv.amp))   # 同 twin.gd _sand_river 的弯法
	for s in 2:
		var sg: float = 1.0 if s == 0 else -1.0
		var raw: Array = []
		for i in N + 1:
			var o: Vector2 = (ax + n * cos(float(i) / float(N) * TAU) * TAU * float(rv.amp)).orthogonal().normalized() * sg   # 求导得走向
			if i == 0:
				for j in range(4, 0, -1):
					raw.append([mid[0] + o.rotated(-sg * PI * 0.125 * float(j)) * 50.0, 0.0])
			raw.append([mid[i] + o * 50.0, float(i) / float(N)])
			if i == N:
				for j in range(1, 5):
					raw.append([mid[N] + o.rotated(sg * PI * 0.125 * float(j)) * 50.0, 1.0])
		for i in raw.size():
			var q: Vector2 = raw[i][0]
			var inside := false
			for k in N:
				if Geometry2D.get_closest_point_to_segment(q, mid[k], mid[k + 1]).distance_to(q) < 48.5:
					inside = true
					break
			if not inside:
				var h: int = absi(hash(Vector2i(int(float(rv.t0) * 1000.0) + s, i)))
				out[s].append([q + (q - mid[clampi(i - 4, 0, N)]).normalized() * (float(h % 5) - 2.0), raw[i][1]])
	var seg: Array = []
	for l in out:
		for i in range(1, l.size()):
			if (l[i][0] as Vector2).distance_to(l[i - 1][0]) < 44.0:
				seg.append([l[i - 1][0], l[i][0], l[i][1]])
	return seg


## 描沿：颜色照统一预警那套（mech_fx._area_warn），只画漫到的那一截
func _banks(fx, w, seg: Array, t0: float, k: float) -> void:
	var fl: bool = t0 - g.t < 0.15 and int(g.t * 20.0) % 2 == 0
	var keep: int = fx.wpal
	fx.wpal = 10
	var co: Color = fx._wout(k, fl)
	var ci: Color = Color(fx._wedge(k, fl), 0.75 + 0.25 * k)
	fx.wpal = keep
	var u: float = clampf(k * 1.3, 0.0, 1.0)
	for q in seg:
		if q[2] <= u:
			w.tb_line(q[0], q[1], co, 7.0)
	for q in seg:
		if q[2] <= u:
			w.tb_line(q[0], q[1], ci, 3.0)


## 瞬身沙痕：扑过去犁出来的一道，两边翻起几个沙包。沙包分四档变平，换档才重排
func trail(fx, cv, key: String, tr: Dictionary, al: float) -> void:
	var b: Array = _bed(key, float(tr.until), [tr.a, tr.b], 38.0, 0, 0.14, 34.0)   # 踩上去减速的半宽是 30（twin.gd _tick_trail），沙团边上虚，排宽一点才铺得满
	_bed_draw(cv, b, Color(0.8, 0.77, 1.1, 0.5 * al))
	var lv: int = ceili(al * 4.0)
	if b.size() == 4 or b[4][0] != lv:
		var P := PackedVector2Array()
		var C := PackedColorArray()
		var I := PackedInt32Array()
		for q in b[2]:
			var s: float = float(q[1]) * float(lv) / 4.0
			if s < 1.0:
				continue
			for sh in [[[-1.6, 0.0], [-0.6, -0.7], [0.7, -0.6], [1.6, 0.0]], [[-1.2, 0.0], [-0.4, -0.55], [0.5, -0.45], [1.2, 0.0]], [[-0.4, -0.55], [0.5, -0.45], [0.0, -0.2]]]:   # 形状同 mech_fx._dune：暗底、沙身、亮顶
				var i0: int = P.size()
				for v in sh:
					P.append(q[0] + Vector2(v[0], v[1]) * s)
					C.append(fx.SANDC[0 if sh.size() == 4 and sh[0][0] < -1.4 else (2 if sh.size() == 4 else 3)])
				I.append_array([i0, i0 + 1, i0 + 2])
				if sh.size() == 4:
					I.append_array([i0, i0 + 2, i0 + 3])
		b.resize(4)
		b.append([lv, P, C, I])
	if not b[4][3].is_empty():
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), b[4][3], b[4][1], b[4][2])


## 往里收的一圈烟沙（征服 / 敕令 / 决胜的预警）：大小三种各两张，左右上下随机翻，一圈里有浓有淡，边收边转。
## 只有一张图、一个朝向时，预审两次都读成「同一块贴图等距排一圈」
## arcs / u = 只露这几截（twin_warn._spans 的写法），al = 再淡多少，back = 拖着的那些到哪一圈为止（缺省圈边；吹开的时候拖在里头）
func gust_ring(fx, cv, c: Vector2, r: float, rw: float, k: float, sd: int, gold: bool, arcs := [], u := 1.0, al := 1.0, back := 0.0) -> void:
	if back <= 0.0:
		back = r
	var T: Array = _gust_set(gold)
	var gy: float = g.combat.GROUND_Y
	var n: int = clampi(int(TAU * r / 34.0), 12, 84)
	var turn: float = (0.5 if gold else -0.5) * k
	for i in n:
		var h: int = absi(hash(Vector2i(sd, i)))
		var f0: float = float(h % 97) / 97.0
		var f1: float = float((h >> 7) % 89) / 89.0
		var f2: float = float((h >> 14) % 83) / 83.0
		var a: float = TAU * (float(i) + f0) / float(n) + turn
		if not arcs.is_empty() and not arcs.any(func(z): return absf(angle_difference(a, float(z[0]))) < float(z[1]) * u):
			continue
		var den: float = 0.5 + 0.28 * sin(a * 3.0 + float(sd % 7)) + 0.22 * sin(a * 7.0 - float(sd % 5) + g.t * 1.5)
		var t: Texture2D = T[clampi(int(den * 2.0 + f2 * 1.3), 0, 2) * 2 + h % 2]
		_gust_at(cv, t, fx._gpoly_ring(c, rw + (f1 - 0.5) * lerpf(40.0, 18.0, den), gy, a), h, lerpf(0.4, 0.9, den) * al)
		if f2 < 0.75:   # 墙后面拖着的：越靠圈边越稀
			var q: float = f1 * f1
			_gust_at(cv, T[(h >> 3) % 4], fx._gpoly_ring(c, lerpf(rw, back, q), gy, a - turn * 0.4 + 0.1 * f0), h >> 5, (0.25 + 0.3 * k) * (1.0 - 0.6 * q) * al)


func _gust_at(cv, t: Texture2D, p: Vector2, h: int, a: float) -> void:
	var sz: Vector2 = t.get_size() * PX
	cv.draw_texture_rect(t, Rect2(((p - sz * 0.5) / PX).floor() * PX, Vector2(-sz.x if h & 1 else sz.x, -sz.y if h & 2 else sz.y)), false, Color(1, 1, 1, a))


## 一格画到 p（foot = 格子里哪一点对准 p，按纹素）；up < 1 = 只露出 foot 以上的几成，像从地里升起来
func _spr(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, up := 1.0) -> void:
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3])
	if up < 1.0:
		sz.y = floorf(foot.y * maxf(up, 0.0))
		foot.y = sz.y
		if sz.y < 1.0:
			return
	FD.blit(g.wcv, tx, Rect2(Vector2(c[0] + c[2] * i, c[1]), sz), (p / PX).floor() * PX, sz * PX, foot / sz, flip, mod)


func _lit(p: Vector2) -> Color:
	return Look.actor_mod(g, p) * Look.enemy_k()


## ---- 出手 / 落地
## 四角星：原作路加每个技能预制体里都有（cross_star）
func star(p: Vector2, big := false, delay := 0.0) -> void:
	if stars.size() < 24:
		stars.append([p, g.t + delay, big])


## 哈兰【征服】落地：红白雷劈下来，每道脚下炸起一团黑烟，地面烧焦，黑石崩开（原作 smkght_skill_end_01 / 04）
func khan_land(fx, c: Vector2, r: float) -> void:
	land.down("khan", c, r)
	throw_rocks(fx, c, 8, 1.0)
	if r > 300.0:   # 终局那一下圈大，另外两道粗雷底下也崩石头
		for z in land.form("khan", r).sky.slice(1, 3):
			throw_rocks(fx, c + z[0], 5, 0.9)
	hit.light(c, r * 1.15, GLARE.khan, 0.45)
	hit.sparks(c, 12, Color(1.2, 0.5, 0.3), r * 0.7)


## 砸中的那一下：照亮一片地、溅开一圈；dir = 往哪边溅（ZERO = 四面）
func mark(who: String, p: Vector2, r: float, n: int, dir := Vector2.ZERO) -> void:
	hit.light(p, clampf(r * 1.6, 70.0, 280.0), GLARE[who], 0.4)
	if n > 0:
		hit.splat(p, minf(r, 190.0), g.t, absi(hash(Vector2i(p))) % 997, SPLAT[who], 1.3, n, dir)


## 鞭梢在地上划出来的一道弧：长一道短一道，中间断开，前头钝、后头收尖，旁边崩出几粒碎屑，像鞭子真抽在地上；从头到尾一道道没掉
func scorch(c: Vector2, r: float, a0: float, a1: float) -> void:
	var sd: int = absi(hash(Vector2i(c))) % 9973
	var tot: float = absf(a1 - a0) * r
	var dark := PackedVector2Array()
	var hot := PackedVector2Array()
	var s := 4.0
	var i := 0
	while s < tot - 12.0:
		var h: int = absi(hash(Vector2i(sd, i)))
		var x: int = (i + sd) % 7
		var ln: float = minf([112.0, 18.0, 46.0, 84.0, 14.0, 60.0, 28.0][x], tot - s)   # 挨着的两道长短差得开，不成一条虚线
		var hw: float = (2.0 + 0.045 * ln + 0.5 * float((h >> 3) % 4)) * (0.6 + 0.4 * sin(PI * s / tot))
		var off: float = float((h >> 6) % 9) - 4.0
		var m: int = maxi(1, ceili(ln / 18.0))
		var red: bool = ln > 40.0
		var pd: Array = []
		for j in m + 1:
			var u: float = float(j) / float(m)
			var v := Vector2.from_angle(lerpf(a0, a1, (s + ln * u) / tot))
			var q: Vector2 = v * (r + off + 1.5 * float((h >> (8 + j % 5)) % 3) - 1.5)
			var wd: float = hw * minf(1.0, 0.45 + 2.2 * u) * pow(1.0 - 0.94 * u, 0.6)
			pd.append([snap2(q - v * wd), snap2(q + v * wd), snap2(q - v * wd * 0.35), snap2(q + v * wd * 0.35)])
			if j > 0:
				var p: Array = pd[j - 1]
				var n: Array = pd[j]
				dark.append_array([p[0], n[0], n[1], p[0], n[1], p[1]])
				if red and u > 0.1 and u < 0.75:   # 长的几道里头还红着
					hot.append_array([p[2], n[2], n[3], p[2], n[3], p[3]])
		if h % 3 > 0:   # 往外崩的一两粒
			var v2 := Vector2.from_angle(lerpf(a0, a1, (s + ln * 0.6) / tot))
			var b: Vector2 = snap2(v2 * (r + off + 9.0 + float((h >> 12) % 12)))
			var z: float = 4.0 + 2.0 * float((h >> 16) % 2)
			dark.append_array([b, b + Vector2(z, 0), b + Vector2(z, 4), b, b + Vector2(z, 4), b + Vector2(0, 4)])
		s += ln + [6.0, 14.0, 26.0, 4.0, 34.0, 10.0, 18.0][x]
		i += 1
	hit.splats.append({"p": snap2(c), "t0": g.t + 0.04, "life": 0.9, "lay": [[dark, SPLAT.khan[0]], [hot, SPLAT.khan[2]]]})   # 0.04：splats_draw 一上来就画出四成半，往后挪这一点，从头一截截长


static func snap2(p: Vector2) -> Vector2:
	return (p / PX).round() * PX


## 沙漏的一个三角（tri[0] = 腰口）：和别的伤人预警同一套——实底、判定边、往腰口收的亮边，沙粒跟着漏。
## 上半先落；它落完沙才漏到下半（i = 1），在那之前下半只有一圈淡边。rem = 还有几秒结算。边和收场归 twin_warn（glass / glass_down）
func glass(fx, w, hg: Dictionary, i: int, rem: float) -> void:
	var tri: PackedVector2Array = hg.tris[i]
	var cv = g.wcv
	var c: Vector2 = tri[0]
	var ax: Vector2 = (tri[1] + tri[2]) * 0.5 - c
	var hw: Vector2 = (tri[1] - tri[2]) * 0.5
	var k: float = clampf(1.0 - rem / (1.2 if i == 0 else 1.0), 0.0, 1.0)
	var wait: bool = i == 1 and k <= 0.0
	var sd: int = 31 + i * 57
	if rem <= 0.0:   # 落下来：底边那道光冲出去，沙一档档散掉
		fx.twarn.glass_down(fx, w, cv, hg, i)
		if rem > -0.3:
			_glass_sand(cv, c, ax, hw, sd, 1.0, [1.0, 0.8, 0.5, 0.24][int(-rem / 0.076)])
		return
	if not wait:
		_glass_sand(cv, c, ax, hw, sd, clampf(k * 4.0, 0.0, 1.0), 0.34 + 0.3 * k)
	fx.twarn.glass(fx, w, cv, hg, i, tri, k, wait, rem)
	if not wait:   # 沙粒：上半往腰口流，下半从腰口往下淌
		for x in 3:
			var u2: float = sqrt(fx.rng.randf())
			var q2: Vector2 = c + ax * u2 + hw * fx.rng.randf_range(-0.9, 0.9) * u2
			var dv: Vector2 = (c - q2).normalized() * (1.0 if i == 0 else -1.0)
			fx._add(q2, dv * fx.rng.randf_range(90.0, 170.0), 0.42, fx.SANDC[fx.rng.randi_range(1, 3)], 4.0, 0)


## 三角里铺的金沙：和敕令那圈往里收的沙同一套图（_gust）。rev = 从腰口铺到几成，al = 多浓。按图分批画，一张图一批
func _glass_sand(cv, c: Vector2, ax: Vector2, hw: Vector2, sd: int, rev: float, al: float) -> void:
	if not _gusts.has("lion"):
		_gusts["lion"] = range(6).map(func(i): return _gust([18, 28, 40][i / 2], 2071 + i * 13, Color(0.7, 0.5, 0.18), Color(0.98, 0.82, 0.4)))
	var T: Array = _gusts["lion"]
	for z in 4:
		var t: Texture2D = T[2 + z]
		for iy in 13:
			var u: float = (float(iy) + 1.0) / 13.4
			if u > rev:
				break
			var m: int = maxi(1, int(hw.length() * 2.0 * u / 44.0))
			for ix in m:
				var h: int = absi(hash(Vector2i(sd + ix * 31, iy)))
				if h % 4 != z:
					continue
				var v: float = (float(ix) + 0.15 + 0.1 * float((h >> 2) % 8)) / float(m) * 2.0 - 1.0
				_gust_at(cv, t, c + ax * (u + 0.005 * float((h >> 5) % 7 - 3)) + hw * v * u * 0.9, h >> 8, al * (0.7 + 0.1 * float((h >> 10) % 5)))


## 沙漏的一半落下来：沙从高处砸进来，一道沙墙从腰口推到底边（twin_land.fan），正中一颗星
func glass_fall(fx, tri: PackedVector2Array) -> void:
	var c: Vector2 = tri[0]
	var ax: Vector2 = (tri[1] + tri[2]) * 0.5 - c
	var hw: Vector2 = (tri[1] - tri[2]) * 0.5
	land.fan("tri", c, ax.angle(), ax.length(), hw.length())
	for i in 60:
		var u: float = sqrt(fx.rng.randf())
		var p: Vector2 = c + ax * u + hw * fx.rng.randf_range(-0.94, 0.94) * u
		fx._add(p + Vector2(0, -120), Vector2(0, 900), 0.13, fx.SANDC[fx.rng.randi_range(2, 3)], 4.0, 1, 0.0, 0.08 * u)
	var m: Vector2 = c + ax * 0.62
	star(m + Vector2(0, -20), true)
	mark("lion", m, 190.0, 0)
	g.world.kick(Vector2.DOWN, 2, 0.08)


## 一团烟 / 沙从 p 起，贴地往外滚 v 这么远
func roll(cell: String, p: Vector2, v: Vector2, delay := 0.0) -> void:
	if smokes.size() < 48:
		smokes.append([p, g.t + delay, v.x < 0.0, v, cell])


## 盖在人马前面的一团：骑兵从里头跑出来、散进去，友伴从里头拱出来（veils_draw 画，mech_fx._fin_front 最后叫）
func veil(cell: String, p: Vector2, v: Vector2, delay := 0.0) -> void:
	if veils.size() < 32:
		veils.append([p, g.t + delay, v.x < 0.0, v, cell])


func veils_draw(w, now: float) -> void:
	if not veils.is_empty():
		w.tb_flush()
		veils = _puffs(veils, now)


func _puffs(a: Array, now: float) -> Array:
	var keep: Array = []
	for s in a:
		var age: float = now - float(s[1])
		if age >= 0.54 or age < -1.0:   # 后半句：重开一局，上一局留下的
			continue
		keep.append(s)
		if age >= 0.0:
			var u: float = age / 0.54
			var p: Vector2 = s[0] + s[3] * (1.0 - (1.0 - u) * (1.0 - u))   # 贴地往外滚，越滚越慢
			_spr(s[4], int(age / 0.09), p, Vector2(16, 36), _lit(p), bool(s[2]))
	return keep


## 砸下来往外滚的烟 / 沙：分几堆，堆间空开；一堆一到三团挨着，有先有后、有远有近（原来等距一圈、一样大，读成一个圆环）
func _heaps(cell: String, c: Vector2, r: float, piles: int) -> void:
	var gy: float = g.combat.GROUND_Y
	var sd: int = absi(hash(Vector2i(c))) % 997
	var a: float = float(sd % 63) * 0.1
	for i in piles:
		var h: int = absi(hash(Vector2i(sd, i + 3)))
		a += TAU / float(piles) * (0.65 + 0.1 * float(h % 8))
		for j in 1 + (h >> 3) % 3:
			var b: float = a + float([0.0, 0.24, -0.2][j])
			var o := Vector2(cos(b), sin(b) * gy) * r
			roll(cell, c + o * (0.3 + 0.04 * float((h >> (5 + 2 * j)) % 4)), o * float([0.44, 0.3, 0.2][j]) * (0.85 + 0.08 * float((h >> 11) % 4)), float([0.0, 0.05, 0.12][j]) + 0.016 * float((h >> 13) % 4))


func throw_rocks(fx, c: Vector2, n: int, k: float) -> void:
	for i in n:
		if rocks.size() >= 24:
			return
		var a: float = TAU * (float(i) + fx.rng.randf() * 0.6) / float(n)
		var o := Vector2(cos(a), sin(a) * g.combat.GROUND_Y)
		rocks.append([c + o * 18.0 * k, o * fx.rng.randf_range(90.0, 190.0) * k + Vector2(0, -fx.rng.randf_range(260.0, 400.0) * k), g.t, 0.0, (i % 3 / 2) * 4 + i % 4])


## 路加【敕令】落地：正中一道宽光柱 + 一颗四角星（原作实机是高光柱，cross_star 每招都有），沙从光柱底下炸开，一整道沙墙滚到圈边
func lion_land(c: Vector2, r: float) -> void:
	land.down("lion", c, r)
	star(c + Vector2(0, -8), true, 0.03)
	hit.light(c, r * 1.15, GLARE.lion, 0.45)


## 决胜那一位的终局大招砸下：倒下那位留在场上的兵器应一声——哈兰的刀引下一道雷，路加的剑亮一颗星（换掉原来那圈细环）
func answer(fx) -> void:
	var f := fallen()
	var p = fall.pinned(str(f.get("who", "")))
	if p == null:
		return
	if f.who == "khan":
		bolts.append([p, g.t + 0.06, 17, 4])
		throw_rocks(fx, p, 4, 0.7)
		mark("khan", p, 80.0, 10)
	else:
		star(p + Vector2(0, -92), true, 0.06)
		mark("lion", p, 70.0, 0)


const CLASH_ROLL := [[-26.0, -9.0, -78.0, -8.0, 0.0], [-46.0, 6.0, -112.0, 6.0, 0.03], [-12.0, 14.0, -34.0, 20.0, 0.05], [30.0, -7.0, 66.0, -10.0, 0.0], [20.0, 11.0, 104.0, 12.0, 0.02], [58.0, 3.0, 88.0, 2.0, 0.06]]   # 相撞时往两边喷的烟沙 [离交汇点横着、竖着多远, 往哪滚, 晚多久]（哈兰在左边时）：顺着对冲那条线喷，不围成一圈


## 开场对撞 / 对决相撞：兵器交上的地方（up 高）一颗金星，脚下一边滚黑烟、一边扬沙；s = 1 哈兰在左边
func clash(fx, p: Vector2, up := 76.0, s := 1.0) -> void:
	star(p + Vector2(0, -up), true)
	for z in CLASH_ROLL:
		roll("smoke" if float(z[0]) < 0.0 else "sand", p + Vector2(float(z[0]) * s, float(z[1])), Vector2(float(z[2]) * s, float(z[3])), float(z[4]))
	throw_rocks(fx, p, 5, 0.9)
	mark("lion", p, 120.0, 14, Vector2.RIGHT * s)
	hit.splat(p, 110.0, g.t, 31, SPLAT.khan, 1.3, 14, Vector2.LEFT * s)
	hit.sparks(p + Vector2(0, -40), 12, Color(1.2, 0.86, 0.4), 60.0)


## 剩下那位退开一步，给倒下的让地方（twin.gd _give_room，0.3 秒滑到位、越来越慢）：蹬地留一团烟 / 沙，身后留影，站定那儿再扬一小团
func sidestep(e: Dictionary, to: Vector2) -> void:
	var d: Vector2 = to - e.pos
	var L: float = d.length()
	if L < 60.0:
		return
	var dn: Vector2 = d / L
	for z in STEP_ROLL:
		roll("smoke" if str(e.type) == "khan" else "sand", e.pos + d * float(z[0]) + dn.orthogonal() * float(z[1]), dn * float(z[2]), float(z[3]))
	var fr = e.get("fr")
	if fr is Array:
		for i in clampi(roundi(L / 130.0), 1, 3):   # 身宽约 110，隔开一个身位，不叠成一条
			var u: float = (float(i) + 0.1) * 130.0 / L
			if u < 0.8:
				var t0: float = g.t + 0.3 * (1.0 - sqrt(1.0 - u))
				ride.stamps.append([e.pos + d * u + Vector2(0, float(e.r) * 0.8 + 6.0), t0, t0 + ride.STAMP_T, str(fr[0]), int(fr[1]), bool(fr[3])])


## ---- 一直在场的
## 倒下的那位 {who, pos, t0}；场上没有活着的王（或是上一场留下的记录）就是空的，刚打完那几秒照旧（lingers）
func fallen() -> Dictionary:
	var c = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
	if not (c is Dictionary) or (c.get("fall", {}) as Dictionary).is_empty():
		return {}
	for b in g.bosses:
		if not b.dead and str(b.type) in ["khan", "lion"] and int(c.key) in [int(b.id), int(b.get("twin_id", -1))]:
			return c.fall
	return _last.f if lingers(g.t) and is_same(_last.f, c.fall) else {}


## 有一位活着：记下来，两位都倒下以后照这个接着画
func seen(center: Vector2, now: float) -> void:
	_last = {"c": center, "f": fallen(), "t": now}


func lingers(now: float) -> bool:
	return not _last.is_empty() and now >= float(_last.t) and now - float(_last.t) < LINGER


func last_center() -> Vector2:
	return _last.c


func foot(f: Dictionary) -> Vector2:
	return clear_of_camp((f.pos as Vector2) + Vector2(0, float(D.ENEMIES.get(str(f.who), {}).get("r", 28.0)) * 0.8 + 6.0))


## 倒在营旗跟前：兵器往场心让一步，不和旗杆叠成一根
func clear_of_camp(p: Vector2) -> Vector2:
	for c in CAMP:
		var d: Vector2 = p - last_center() - CAMP[c]
		if absf(d.x) < 44.0 and absf(d.y) < 60.0:
			p.x += -signf(CAMP[c].x) * (44.0 - d.x * -signf(CAMP[c].x))
	return p


## 站着的东西（营旗、插地的兵器）平时画在单位下面；只有队长绕到它背后、跟前又没站着哪位王，才画到单位上面（半透，不挡人）
func _behind(p: Vector2, wid: float) -> bool:
	if absf(g.ppos.x - p.x) > wid or g.ppos.y + 10.0 >= p.y or g.ppos.y < p.y - 170.0:
		return false
	for b in g.bosses:
		if not b.dead and absf(b.pos.x - p.x) < wid + 50.0 and b.pos.y > p.y - 40.0 and b.pos.y < p.y + 130.0:
			return false
	return true


## 站着的还露出几成：平时整个，两位都倒下以后撑到最后慢慢沉回地里
func _left(now: float) -> float:
	return clampf((LINGER - now + float(_last.get("t", now))) / 0.5, 0.0, 1.0)


func _standing(front: bool, center: Vector2, now: float) -> void:
	var ctl = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
	var t0: float = float(ctl.start) if ctl is Dictionary else -99.0
	for who in CAMP:
		var p: Vector2 = center + CAMP[who]
		var u: float = (now - t0 - (0.1 if who == "khan" else 0.22)) / FLAG_T   # 开打时从地里升起来，一前一后
		if u <= 0.0:
			continue
		if not front and u < 1.0 and flags.get(who, -99.0) != t0:
			flags[who] = t0
			roll("sand", p + Vector2(-16, 1), Vector2(-30, 3))
			roll("sand", p + Vector2(14, 3), Vector2(26, 2), 0.05)
		if _behind(p, 90.0) != front:
			continue
		var up: float = minf(1.0 - pow(1.0 - minf(u, 1.0), 2.0), _left(now))
		var m := _lit(p)
		if front:
			m.a = 0.5
		_spr("khan_flag" if who == "khan" else "luka_flag", int(now * 7.0 + (0.0 if who == "khan" else 1.7)) % 4, p, Vector2(15 if who == "khan" else 7, 83), m, false, up)


## 战意（0–10 层）：哈兰的头发真的烧起来，层数越高火苗越高越密，尖上带黑烟，往后飘
func fervor(fx, e: Dictionary, now: float) -> void:
	var dt: float = clampf(now - fv_t, 0.0, 0.1)
	fv_t = now
	var n: int = int(e.get("fervor", 0))
	if n <= 0:
		return
	fv += dt * (16.0 + 5.0 * float(n))
	var back: float = -1.0 if float(e.fx) >= 0.0 else 1.0
	var wid: float = 9.0 + 1.1 * float(n)
	var hd: Vector2 = e.get("walk_off", Vector2.ZERO)   # 对决里跑着、冲着：跟着画面上的身子走
	if str(e.tex).ends_with("_ride"):   # 骑在马上：头高出一截，跑起来往前探
		hd = Vector2(-back * (6.0 if str(e.get("fr", [""])[0]).contains("_charge") else -15.0), -31.0)
	while fv >= 1.0:
		fv -= 1.0
		var u: float = fx.rng.randf_range(-1.0, 1.0)
		var q: Vector2 = e.pos + hd + Vector2(back * (2.0 + wid * (u * 0.5 + 0.3)), -72.0 - 6.0 * (1.0 - u * u))
		var v := Vector2(back * fx.rng.randf_range(16.0, 44.0), -fx.rng.randf_range(0.6, 1.15) * (52.0 + 9.0 * float(n)) * (1.0 - 0.5 * absf(u)))
		fx._add(q, v, fx.rng.randf_range(0.36, 0.62), Color.WHITE, fx.rng.randf_range(5.5, 8.5) + 0.12 * float(n), 4)


## 决胜换形态：翻身上去、人立长啸，前蹄落地那一下。哈兰踩起黑烟和碎石，路加的狮子一吼扬起沙
func stomp(fx, who: String, p: Vector2) -> void:
	_heaps("smoke" if who == "khan" else "sand", p, 150.0, 5)
	if who == "khan":
		throw_rocks(fx, p, 5, 0.8)
	mark(who, p, 130.0, 20)


## ---- 每帧两遍：单位下面 / 单位上面（在敌弹和预警下面：光柱、雷不挡弹）
func ground(fx, w, center: Vector2, now: float) -> void:
	w.tb_flush()
	if land.todo > 0:
		land.prep()
	land.ground(self, now)
	hit.splats_draw(w, now)
	_standing(false, center, now)
	fall.watch(self, now)
	fall.draw(self, false, now, _left(now))
	ride.ground(self, fx, w, now)
	duel.ground(self, fx, w, now)
	for b in g.bosses:
		if not b.dead and str(b.type) in ["khan", "lion"] and float(b.get("break_t", 0.0)) > 0.0:
			_open_ring(fx, b)
	if not smokes.is_empty():
		smokes = _puffs(smokes, now)


## 破绽的金圈：铺在脚底下、压在身子下面（公共那圈套在腰上），开时张开、完时收拢；对冲被震退时跟着身子滑。
## 贴图沿着圈走，左右两半从正北各走一遍：公共那圈每一小段都从贴图头上取，圈小了就是一圈等距的短线。亮的那段两头一起往正南收（背后那段被身子挡着）
func _open_ring(fx, e: Dictionary) -> void:
	var bt: float = float(e.break_t)
	var ln: float = maxf(0.1, float(e.get("brk_len", bt)))
	var k: float = clampf(minf((ln - bt) / 0.2, bt / 0.25), 0.0, 1.0)
	if k <= 0.1:
		return
	fx._fin_tex()
	var c: Vector2 = ride.soles(e) - Vector2(0.0, 6.0) + e.get("walk_off", Vector2.ZERO)
	var r: float = ((120.0 if str(e.tex).ends_with("_ride") else 86.0) + 3.0 * sin(g.t * 3.0)) * k
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var run := 0.0
	var last := Vector2.ZERO
	for i in 15:   # 正北（0）到正南（14），左右各一个
		var a: float = PI * float(i) / 14.0
		var o := Vector2(sin(a), -cos(a) * g.combat.GROUND_Y)
		run += 0.0 if i == 0 else o.distance_to(last) * r
		last = o
		var al: float = 0.35 + 0.6 * clampf((a - PI * (1.0 - bt / ln)) / 0.2, 0.0, 1.0)
		for s in [1.0, -1.0]:
			for q in 2:
				pts.append(c + Vector2(o.x * s, o.y) * (r + (11.0 if q == 0 else -11.0)))
				uvs.append(Vector2(run / 256.0, float(q)))
				cols.append(Color(1, 1, 1, al))
			if i < 14:
				var n: int = pts.size() - 2
				for z in [0, 1, 4, 1, 5, 4]:
					idx.append(n + z)
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), (fx.gold_band as Texture2D).get_rid())


func front(fx, w, center: Vector2, now: float) -> void:
	w.tb_flush()
	_standing(true, center, now)
	fall.draw(self, true, now, _left(now))
	if not rocks.is_empty():
		var keep: Array = []
		for r in rocks:
			var age: float = now - float(r[2])
			var v: Vector2 = r[1]
			var land: float = -2.0 * v.y / 1000.0   # 落回起跳那么高
			if age > land + 0.25:
				continue
			keep.append(r)
			var ta: float = minf(age, land)
			var p: Vector2 = r[0] + v * ta + Vector2(0, 500.0 * ta * ta)
			var k: int = int(r[4])
			_spr("rock", k / 4 * 4 + (k + int(ta * 16.0)) % 4, p, Vector2(6, 6), _lit(p))
		rocks = keep
	for p in leads:
		for j in 6:
			_spr("beam", 3, p + Vector2(0, -128.0 * float(j)), Vector2(11, 64), GLOW)
	leads.clear()
	land.front(self, now)
	duel.front(w, now)
	if not bolts.is_empty():
		var keep: Array = []
		for b in bolts:
			var age: float = now - float(b[1])
			if age >= 0.2:
				continue
			keep.append(b)
			if age < 0.0:
				continue
			var ph: int = int(age / 0.066)                     # 每 0.066 秒换一条路，最后一拍只剩贴地两段
			for j in (int(b[3]) if ph < 2 else 2):
				var h: int = int(b[2]) + ph * 5 + j * 7
				_spr("bolt", h % 3, b[0] + Vector2(0, -224.0 * float(j)), Vector2(26, 112), GLOW, (h / 3) % 2 == 1)
		bolts = keep
	if not stars.is_empty():
		var keep: Array = []
		for s in stars:
			var age: float = now - float(s[1])
			if age >= STAR_T[4 if s[2] else 3]:
				continue
			keep.append(s)
			if age < 0.0:
				continue
			var i := 0
			while age >= STAR_T[i]:
				i += 1
			if s[2]:
				_spr("star", i, s[0], Vector2(32, 36), GLOW)
			else:
				_spr("spark", i, s[0], Vector2(13, 15), GLOW)
		stars = keep

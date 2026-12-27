extends RefCounted
## 双王画面照原作改（docs/448 §10.8，旋钮 boss/twin_canon，缺省 0 = 现状）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 归属照 docs/448 §10.5：沙归场地和路加；哈兰归钢刃、红黑火、黑石和红白雷。
## 小件烘在 fx/twin/props.png（tools/sami_twin_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const D = preload("res://scripts/data.gd")

const Art = preload("res://scripts/art.gd")

const BossPose = preload("res://scripts/render/boss_pose.gd")

const Hit = preload("res://scripts/render/canon/canon_hit.gd")

const PX := 2.0

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"khan_flag": [0, 0, 44, 84, 4],
	"luka_flag": [176, 0, 52, 84, 4],
	"star": [0, 84, 64, 72, 5],
	"spark": [320, 84, 26, 30, 4],
	"rock": [320, 114, 13, 13, 8],
	"flare": [320, 128, 44, 18, 2],
	"bolt": [88, 156, 52, 112, 3],
	"smoke1": [244, 156, 40, 38, 6],
	"sand1": [244, 194, 40, 38, 6],
	"arms": [244, 232, 40, 74, 2],
	"smoke2": [0, 306, 40, 38, 6],
	"sand2": [240, 306, 40, 38, 6],
	"smoke3": [0, 344, 40, 38, 6],
	"sand3": [240, 344, 40, 38, 6],
}

const STAR_T := [0.04, 0.1, 0.17, 0.24, 0.3]     # 四角星五格各到几秒

const STEP_ROLL := [[0.0, -9.0, -46.0, 0.0], [0.05, 11.0, -26.0, 0.03], [0.42, -7.0, 34.0, 0.1], [0.97, 6.0, 40.0, 0.24], [0.92, -12.0, 24.0, 0.2]]   # 退开一步沿路的烟沙：[走到几成, 偏左右, 顺着走的方向滚多远, 晚几秒]

const GLOW := Color(1.3, 1.3, 1.3)               # 自己发亮的（雷、光柱、星）：抵掉场地压暗

const CAMP := {"khan": Vector2(-380, 0), "lion": Vector2(380, 0)}   # 两边营地离场心，同 twin.gd CAMP_DX

const FLAG_T := 0.36                             # 营旗从地里升起来多久

const WASH := "res://themes/sami/fx/twin/wash.png"   # 上半张 = 扇形、圈、沙漏的实底（twin_warn._floor_mesh），下头 = 烟绺两行、干笔触两条、沙流两行、光柱七条（tools/sami_twin_land_gen.py）
const WASH_SIZE := Vector2(352, 560)
const WISP := [[256, 88, 22, 4], [278, 44, 14, 8]]   # 烟绺：大的、小的 [第几行起, 多长, 多宽, 几种]，纹素
const SCAR := [[292, 10, 4], [332, 6, 4]]            # 干笔触：宽的、细的 [第几行起, 多宽, 几格]，横着铺满整行，四格越来越碎
const SHAFT := [[464, 28], [492, 24], [516, 16], [532, 12], [544, 8], [552, 5], [557, 3]]   # 光柱的半边，从粗到细 [第几行起, 多宽]，横着铺满整行、头一行是正中
const WISP_C := {"khan": [Color(0.23, 0.18, 0.24), Color(0.52, 0.15, 0.12)], "lion": [Color(0.92, 0.72, 0.36), Color(1.0, 0.9, 0.58)]}   # 本色、零星几绺亮的（火气 / 受光的沙）

const GLARE := {"khan": Color(1.2, 0.34, 0.26), "lion": Color(1.05, 0.56, 0.14)}   # 照地：哈兰的红雷，路加的金光
const EMBER := Color(1.15, 0.52, 0.12)                                 # 哈兰砸中那一下的火光：红雷那个颜色照在浅沙上发粉
const SPLAT := {"khan": [Color8(24, 16, 22), Color8(66, 46, 54), Color8(140, 38, 32)], "lion": [Color8(96, 70, 36), Color8(178, 140, 78), Color8(236, 208, 140)]}   # 溅开的：黑灰带火星 / 沙

var g
var hit                      # 命中质感（canon_hit.gd）：照地光、溅痕、火星

var ride                     # 决胜换形态的坐骑（twin_ride.gd，docs/448 §10.10）
var duel                     # 对冲的起手式、对砍、震退（twin_duel.gd，docs/448 §10.12）

var fall                     # 倒下以后：身子散掉、兵器落下来插进地里（twin_fall.gd，docs/448 §10.10）

var land                     # 大圈砸下来铺满整圈（twin_land.gd，docs/448 §10.11）

var river                    # 两王之间的流沙河（twin_river.gd，docs/448 §10.13）

var tx: Texture2D

var leads: Array = []      # 光柱要落下的地方：先牵下来一线光（twin_warn 每帧报）

var bolts: Array = []      # [落点, 出生 t, 种子, 几段高]

var stars: Array = []      # [中心, 出生 t, 大不大]

var rocks: Array = []      # [起点, 初速, 出生 t, 落地时比起点低多少, 图号]

var smokes: Array = []     # [脚下, 出生 t, 翻不翻, 往外滚多远, 哪一格（黑烟 / 沙各三种样子）, 一格多久]

var veils: Array = []      # 同上，画在人马前面

var fv := 0.0              # 头上的火攒到第几颗

var fv_t := -1.0

var flags := {}            # 哪一场的营旗已经破土（那一场开打的 t）：谁 → t

var _band: Texture2D

var _wash: Texture2D

var scars: Array = []      # 鞭梢的焦痕 {b 笔触（brush_of）, on / off 每一节几时烧着、几时开始碎, t0}

var _ip := PackedVector2Array()   # 攒着的烟绺和笔触（都出自 wash.png），ink_flush 一次交掉
var _iu := PackedVector2Array()
var _ic := PackedColorArray()
var _ii := PackedInt32Array()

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
	river = preload("res://themes/sami/mech/twin_river.gd").new(game)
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
	else:
		band(fx)


## 哈兰预警用的黑烟带 / 黑烟团：一条首尾相接的云带，近黑带红
func band(fx) -> Texture2D:
	if _band == null:
		_band = fx._fog_tex(128, 32, 2051, false, Color(0.3, 0.05, 0.04), Color(0.07, 0.04, 0.05))
	return _band


func wash() -> Texture2D:
	if _wash == null:
		_wash = load(WASH)
	return _wash


## 往里收的一圈烟沙（征服 / 敕令 / 决胜 / 对决的预警，扇形往外冲的浪头）：一绺绺顺着圈走，长短不一，头在前、尾巴甩在后头，边收边转；墙后头还拖着几绺淡的。
## 哈兰的往左转、路加的往右转。原来是一团团横着的小墨团，隔得一样远，圈的左右两侧一团摞一团，又黑又实，像一圈毛毛虫。
## arcs = 只画这一截（twin_warn 的写法：从哪个角往两边、最多多远），u = 长出来几成，al = 再淡多少，back = 拖着的那些到哪一圈为止（缺省圈边；往外吹的时候拖在里头），gy = 压扁几成（0 = 贴地的圈）
func gust_ring(_fx, cv, c: Vector2, r: float, rw: float, k: float, sd: int, gold: bool, arcs := [], u := 1.0, al := 1.0, back := 0.0, gy := 0.0) -> void:
	if back <= 0.0:
		back = r
	if gy <= 0.0:
		gy = g.combat.GROUND_Y
	var mid: float = float(arcs[0][0]) if not arcs.is_empty() else 0.0
	var h: float = float(arcs[0][1]) if not arcs.is_empty() else PI
	var n: int = clampi(int(2.0 * h * r / 50.0), 5, 54)
	var f: float = clampf(rw / r, 0.0, 1.0)
	var sg: float = 1.0 if gold else -1.0
	var far: float = 22.0 if back >= rw else -22.0     # 尾巴往后头甩出去多远
	var col: Array = WISP_C["lion" if gold else "khan"]
	var P := PackedVector2Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for i in n:
		var hs: int = absi(hash(Vector2i(sd, i)))
		var f1: float = float((hs >> 7) % 89) / 89.0
		var lag: bool = i % 3 == 2
		var x: float = fposmod((float(i) + 0.8 * float(hs % 97) / 97.0) / float(n) + sg * k * (0.2 if lag else 0.45) / h, 1.0) * 2.0 - 1.0
		var den: float = 0.5 + 0.28 * sin(x * h * 3.0 + float(sd % 7)) + 0.22 * sin(x * h * 7.0 - float(sd % 5))   # 一圈里有浓有淡
		var big: bool = den > 0.36 and not lag
		var W: Array = WISP[0 if big else 1]
		var q: float = 0.12 + 0.88 * f1 * f1
		var R: float = maxf(16.0, lerpf(rw, back, q) if lag else rw + (f1 - 0.5) * 26.0)
		var L: float = float(W[1]) * PX * (0.85 + 0.3 * float((hs >> 21) % 11) / 10.0) * (0.6 + 0.4 * f)
		var a: float = (0.5 * (1.0 - 0.6 * q) if lag else 0.62 + 0.38 * den) * al
		a *= clampf((f + 0.2 - float((hs >> 14) % 83) / 83.0) * 5.0, 0.0, 1.0)   # 圈越收越小，绺也跟着少，不挤成一圈死黑
		if h < PI or u < 1.0:   # 一截的两头：头和尾巴都不出去，走到头就淡掉
			a *= clampf((h * u - absf(x * h - sg * 0.5 * L / R) - 0.4 * L / R) * R / 30.0, 0.0, 1.0)
		if a < 0.03:
			continue
		var m: int = 6 if big else 3
		var hw: float = float(W[2]) * (0.8 + 0.2 * f)
		var u0: float = float(int(W[1]) * ((hs >> 10) % int(W[3])))
		var vy: Array = [W[0], W[0] + W[2]] if (hs >> 13) & 1 else [W[0] + W[2], W[0]]
		var cc := Color(col[1 if (hs >> 17) % 4 == 0 and not lag else 0], a)
		for j in m + 1:
			var s: float = float(j) / float(m)
			var d := Vector2.from_angle(mid + x * h - sg * s * L / R)
			d.y *= gy
			var ro: float = R + far * s * sqrt(s)
			P.append(c + d * (ro - hw))
			P.append(c + d * (ro + hw))
			U.append(Vector2(u0 + s * float(W[1]), vy[0]) / WASH_SIZE)
			U.append(Vector2(u0 + s * float(W[1]), vy[1]) / WASH_SIZE)
			C.append(cc)
			C.append(cc)
			if j < m:
				var b: int = P.size() - 2
				I.append_array([b, b + 1, b + 2, b + 1, b + 2, b + 3])
	if not I.is_empty():
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), I, P, C, U, PackedInt32Array(), PackedFloat32Array(), wash().get_rid())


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
	if who == "khan":
		hit.light(p, clampf(r * 1.6, 70.0, 280.0), EMBER, 0.24)   # 跟着炸点灭，不在地上多留一摊
	else:
		hit.light(p, clampf(r * 1.6, 70.0, 280.0), GLARE.lion, 0.4)
	if n > 0:
		hit.splat(p, minf(r, 190.0), g.t, absi(hash(Vector2i(p))) % 997, SPLAT[who], 1.3, n, dir)


## 鞭梢在地上划出来的一道焦痕：烧红的头追着鞭梢走，后头凉下来，再从起头那边一路散掉（各处自己碎的那版，断成几截差不多长的短划）。快慢同预警那边扫掉的快慢（twin_warn._whip_out）
func scorch(c: Vector2, r: float, a0: float, a1: float) -> void:
	var sd: int = absi(hash(Vector2i(c))) % 997
	var n: int = clampi(int(absf(a1 - a0) * r / 18.0), 6, 40)
	var pts := PackedVector2Array()
	var hw := PackedFloat32Array()
	var on := PackedFloat32Array()
	var off := PackedFloat32Array()
	for i in n + 1:
		var u: float = float(i) / float(n)
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, u)) * (r + 3.0 * sin(u * 9.0 + float(sd))))
		hw.append(8.0 * minf(1.0, 0.35 + 5.0 * u) * pow(1.0 - u * u * u, 0.7))
		on.append(0.15 * (1.0 - pow(1.0 - u, 0.625)))
		off.append(on[i] + 0.24 + 0.3 * u + 0.12 * land._soft(Vector2(18.0 * float(i), 0.0), 46.0, sd))
	scars.append({"b": brush_of(pts, hw, sd), "on": on, "off": off, "t0": g.t})


const HOT_T := [0.06, 0.16, 0.32]   # 焦痕上烧红的各到几秒
const HOT_C := [Color(1.3, 0.66, 0.36), Color(0.95, 0.24, 0.14), Color(0.5, 0.12, 0.1)]


func scars_draw(cv, now: float) -> void:
	if scars.is_empty():
		return
	scars = scars.filter(func(s): return now - float(s.t0) < 1.3 and now - float(s.t0) > -1.0)
	for s in scars:
		var t: float = now - float(s.t0)
		var n: int = s.on.size() - 1
		var st := PackedInt32Array()
		var hot: Array = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for i in n:
			var a: float = t - float(s.on[i])
			st.append(-1 if a < 0.0 else maxi(0, int((t - float(s.off[i])) / 0.11 + 1.0)))
			for k in 3:
				hot[k].append(k if a >= (0.0 if k == 0 else float(HOT_T[k - 1])) and a < float(HOT_T[k]) else -1)
		brush(s.b, st, SCAR[0], Color(0.12, 0.08, 0.1, 0.92))
		for k in 3:
			brush(s.b, hot[k], SCAR[1], HOT_C[k], 0.55)
	ink_flush(cv)


## 一道笔触先算好：pts 一节一节的中线，hw 每一点半宽（px，SCAR 宽的 ≤ 10、细的 ≤ 6）
func brush_of(pts: PackedVector2Array, hw: PackedFloat32Array, sd: int) -> Dictionary:
	var n: int = pts.size()
	var nr := PackedVector2Array()
	var us := PackedFloat32Array([0.0])
	for i in n:
		nr.append((pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * hw[i])
		if i > 0:
			us.append(us[-1] + pts[i - 1].distance_to(pts[i]) / PX)
	return {"p": pts, "n": nr, "w": hw, "u": us, "u0": 1.0 + float(sd % 97) / 96.0 * maxf(0.0, WASH_SIZE.x - 2.0 - us[-1])}


## 铺一道笔触：st = 每一节用第几格（0 最实、3 最碎，别的不画），row = SCAR 里哪一条，k = 再窄几成
func brush(b: Dictionary, st: PackedInt32Array, row: Array, c: Color, k := 1.0, off := Vector2.ZERO) -> void:
	for i in st.size():
		if st[i] < 0 or st[i] >= int(row[2]):
			continue
		var y: float = float(row[0]) + float(row[1]) * (float(st[i]) + 0.5)
		var o: int = _ip.size()
		for j in [i, i + 1]:
			var e: Vector2 = (b.n[j] as Vector2) * k
			var h: float = float(b.w[j]) * k / PX
			var x: float = 1.0 + pingpong(float(b.u0) - 1.0 + float(b.u[j]), WASH_SIZE.x - 2.0)   # 比贴图还长就折回来接着铺
			_ip.append((b.p[j] as Vector2) - e + off)
			_ip.append((b.p[j] as Vector2) + e + off)
			_iu.append(Vector2(x, y - h) / WASH_SIZE)
			_iu.append(Vector2(x, y + h) / WASH_SIZE)
			_ic.append(c)
			_ic.append(c)
		_ii.append_array([o, o + 1, o + 2, o + 1, o + 2, o + 3])


## 一绺顺着 d 跑的烟沙：p = 头，L 多长、hw 半宽（px）；受光的那沿朝上
func wisp(p: Vector2, d: Vector2, L: float, hw: float, big: bool, hs: int, c: Color) -> void:
	var W: Array = WISP[0 if big else 1]
	var u0: float = float(int(W[1]) * ((hs >> 10) % int(W[3])))
	var n: Vector2 = Vector2(-d.y, d.x) * (hw if d.x >= 0.0 else -hw)
	var q: Vector2 = p - d * L
	var o: int = _ip.size()
	_ip.append_array([p - n, p + n, q - n, q + n])
	_iu.append_array([Vector2(u0, W[0]) / WASH_SIZE, Vector2(u0, W[0] + W[2]) / WASH_SIZE, Vector2(u0 + W[1], W[0]) / WASH_SIZE, Vector2(u0 + W[1], W[0] + W[2]) / WASH_SIZE])
	_ic.append_array([c, c, c, c])
	_ii.append_array([o, o + 1, o + 2, o + 1, o + 2, o + 3])


## 冲过去扬起来的一绺（友伴、瞬身、骑兵）：被身子带着往前滑一截，往两边散、往上飘，越来越淡。原来是一团一团隔着一样远摆在道上，像串珠子。
## p = 起来的地方，d = 往哪边冲，side = 往哪边散（1 / −1 沿法线，0 不散），age 起来多久、life 一共多久，far 带出去多远，sz 放大几倍
func drag(p: Vector2, d: Vector2, side: float, age: float, life: float, hs: int, c: Color, far := 40.0, sz := 1.0) -> void:
	if age < 0.0 or age >= life:
		return
	var k: float = 1.0 - exp(-age * 7.0)
	var big: bool = hs % 3 > 0
	var W: Array = WISP[0 if big else 1]
	var dd: Vector2 = d.rotated(side * (0.03 + 0.012 * float((hs >> 3) % 9)))   # 头往当中收、尾巴往外撇，像船尾的浪
	c.a *= minf(1.0, age / 0.03) * (1.0 - pow(age / life, 1.7))
	wisp(p + dd * (10.0 + far * k) + d.orthogonal() * side * (3.0 + 13.0 * k) - Vector2(0, 26.0 * age), dd, sz * float(W[1]) * PX * (0.85 + 0.04 * float((hs >> 7) % 9)) * (0.45 + 0.55 * minf(1.0, age / 0.06)), sz * float(W[2]) * (0.7 + 0.45 * k), big, hs, c)


## 一根光柱立在 p：row = SHAFT 里哪一条，h 多高（纹素），t 几秒了（光顺着往下淌）。
## 左右两半各从贴图不同的地方接起，每根都不一样；一根到顶不重样，比贴图还长就折回来接着铺
func shaft(p: Vector2, row: Array, h: float, sd: int, t: float) -> void:
	var b: Vector2 = (p / PX).floor() * PX
	var w: float = WASH_SIZE.x
	var y0: float = float(row[0])
	var hw: float = float(row[1])
	var c: Color = FD.capc(GLOW)
	for k in 2:
		var u: float = float(absi(hash(Vector2i(sd, k))) % int(2.0 * w)) + floorf(t * 900.0)
		var x1: float = b.x + (hw if k == 1 else -hw) * PX
		var up := 0.0
		while up < h:
			var a: float = fposmod(u + up, 2.0 * w)
			var back: bool = a >= w
			var m: float = minf(h - up, (2.0 * w if back else w) - a)
			var u0: float = 2.0 * w - a if back else a
			var u1: float = u0 - m if back else u0 + m
			var o: int = _ip.size()
			_ip.append_array([Vector2(b.x, b.y - up * PX), Vector2(x1, b.y - up * PX), Vector2(b.x, b.y - (up + m) * PX), Vector2(x1, b.y - (up + m) * PX)])
			_iu.append_array([Vector2(u0, y0) / WASH_SIZE, Vector2(u0, y0 + hw) / WASH_SIZE, Vector2(u1, y0) / WASH_SIZE, Vector2(u1, y0 + hw) / WASH_SIZE])
			_ic.append_array([c, c, c, c])
			_ii.append_array([o, o + 1, o + 2, o + 1, o + 2, o + 3])
			up += m


## 攒着的先不画，拿走存起来：[顶点, 贴图坐标, 颜色, 序号]
func ink_take() -> Array:
	var a: Array = [_ip, _iu, _ic, _ii]
	_ip = PackedVector2Array()
	_iu = PackedVector2Array()
	_ic = PackedColorArray()
	_ii = PackedInt32Array()
	return a


func ink_flush(cv) -> void:
	if _ii.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), _ii, _ip, _ic, _iu, PackedInt32Array(), PackedFloat32Array(), wash().get_rid())
	_ip.clear()
	_iu.clear()
	_ic.clear()
	_ii.clear()


static func snap2(p: Vector2) -> Vector2:
	return (p / PX).round() * PX


## 沙漏的一个三角（tri[0] = 腰口）：和别的伤人预警同一套——实底、判定边、往腰口收的亮边，沙粒跟着漏，都归 twin_warn（glass / glass_down）。
## 上半先落；它落完沙才漏到下半（i = 1），在那之前下半只有一圈淡边。rem = 还有几秒结算
func glass(fx, w, hg: Dictionary, i: int, rem: float) -> void:
	var tri: PackedVector2Array = hg.tris[i]
	var cv = g.wcv
	if rem <= 0.0:
		fx.twarn.glass_down(fx, w, cv, hg, i)
		return
	var k: float = clampf(1.0 - rem / (1.2 if i == 0 else 1.0), 0.0, 1.0)
	var wait: bool = i == 1 and k <= 0.0
	fx.twarn.glass(fx, w, cv, hg, i, tri, k, wait, rem)
	if wait:
		return
	var c: Vector2 = tri[0]
	var ax: Vector2 = (tri[1] + tri[2]) * 0.5 - c
	var hw: Vector2 = (tri[1] - tri[2]) * 0.5
	for x in 3:   # 沙粒：上半往腰口流，下半从腰口往下淌
		var u2: float = sqrt(fx.rng.randf())
		var q2: Vector2 = c + ax * u2 + hw * fx.rng.randf_range(-0.9, 0.9) * u2
		var dv: Vector2 = (c - q2).normalized() * (1.0 if i == 0 else -1.0)
		fx._add(q2, dv * fx.rng.randf_range(90.0, 170.0), 0.42, fx.SANDC[fx.rng.randi_range(1, 3)], 4.0, 0)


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


## 一团烟 / 沙从 p 起，贴地往外滚 v 这么远。cell = "smoke" / "sand"（三种样子里挑一种），或者点名要哪一种（"smoke1" 大的）
func roll(cell: String, p: Vector2, v: Vector2, delay := 0.0) -> void:
	if smokes.size() < 48:
		smokes.append(_puff(cell, p, v, delay, smokes.size()))


## 盖在人马前面的一团：骑兵从里头跑出来、散进去，友伴从里头拱出来（veils_draw 画，mech_fx._fin_front 最后叫）
func veil(cell: String, p: Vector2, v: Vector2, delay := 0.0) -> void:
	if veils.size() < 32:
		veils.append(_puff(cell, p, v, delay, 7 + veils.size()))


## 三种样子、快慢各不同：几团挨着一起出来，不会一个模样、同一帧变样
func _puff(cell: String, p: Vector2, v: Vector2, delay: float, k: int) -> Array:
	var h: int = absi(hash(Vector2i(int(p.x) * 7 + k, int(p.y))))
	return [p, g.t + delay, v.x < 0.0, v, cell if CELLS.has(cell) else cell + ["1", "2", "1", "2", "3"][h % 5], 0.078 + 0.006 * float((h >> 5) % 5)]


func veils_draw(w, now: float) -> void:
	if not veils.is_empty():
		w.tb_flush()
		veils = _puffs(veils, now)


func _puffs(a: Array, now: float) -> Array:
	var keep: Array = []
	for s in a:
		var u: float = (now - float(s[1])) / (6.0 * float(s[5]))
		if u >= 1.0 or u < -2.0:   # 后半句：重开一局，上一局留下的
			continue
		keep.append(s)
		if u >= 0.0:
			var p: Vector2 = s[0] + s[3] * (1.0 - (1.0 - u) * (1.0 - u))   # 贴地往外滚，越滚越慢
			_spr(s[4], int(u * 6.0), p, Vector2(18, 36), _lit(p), bool(s[2]))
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
		star(p + Vector2(0, -78), true, 0.06)
		mark("lion", p, 70.0, 0)


const CLASH_ROLL := [[-26.0, -9.0, -78.0, -8.0, 0.0], [-46.0, 6.0, -112.0, 6.0, 0.03], [-12.0, 14.0, -34.0, 20.0, 0.05], [30.0, -7.0, 66.0, -10.0, 0.0], [20.0, 11.0, 104.0, 12.0, 0.02], [58.0, 3.0, 88.0, 2.0, 0.06]]   # 相撞时往两边喷的烟沙 [离交汇点横着、竖着多远, 往哪滚, 晚多久]（哈兰在左边时）：顺着对冲那条线喷，不围成一圈


## 开场对撞 / 对决相撞：兵器交上的地方（up 高）一颗金星，脚下一边滚黑烟、一边扬沙；s = 1 哈兰在左边
func clash(fx, p: Vector2, up := 64.0, s := 1.0) -> void:
	star(p + Vector2(0, -up), true)
	for z in CLASH_ROLL:
		roll("smoke" if float(z[0]) < 0.0 else "sand", p + Vector2(float(z[0]) * s, float(z[1])), Vector2(float(z[2]) * s, float(z[3])), float(z[4]))
	throw_rocks(fx, p, 5, 0.9)
	mark("lion", p, 120.0, 14, Vector2.RIGHT * s)
	hit.splat(p, 110.0, g.t, 31, SPLAT.khan, 1.3, 14, Vector2.LEFT * s)
	hit.sparks(p + Vector2(0, -34), 12, Color(1.2, 0.86, 0.4), 60.0)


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
		for i in clampi(roundi(L / 109.0), 1, 3):   # 身宽约 92，隔开一个身位，不叠成一条
			var u: float = (float(i) + 0.1) * 109.0 / L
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
	var wid: float = 7.6 + 0.92 * float(n)
	var hd: Vector2 = e.get("walk_off", Vector2.ZERO)   # 对决里跑着、冲着：跟着画面上的身子走
	if str(e.tex).ends_with("_ride"):   # 骑在马上：头高出一截，跑起来往前探
		hd = Vector2(-back * (5.0 if str(e.get("fr", [""])[0]).contains("_charge") else -12.6), -25.0)
	while fv >= 1.0:
		fv -= 1.0
		var u: float = fx.rng.randf_range(-1.0, 1.0)
		var q: Vector2 = e.pos + hd + Vector2(back * (1.7 + wid * (u * 0.5 + 0.3)), -56.0 - 5.0 * (1.0 - u * u))
		var v := Vector2(back * fx.rng.randf_range(13.0, 37.0), -fx.rng.randf_range(0.6, 1.15) * (44.0 + 7.6 * float(n)) * (1.0 - 0.5 * absf(u)))
		fx._add(q, v, fx.rng.randf_range(0.36, 0.62), Color.WHITE, fx.rng.randf_range(4.6, 7.2) + 0.1 * float(n), 4)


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
	var ctl = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
	if ctl is Dictionary and not (ctl.get("river", {}) as Dictionary).is_empty():
		river.draw(self, fx, w, g.wcv, ctl.river, now)
	land.ground(self, now)
	hit.splats_draw(w, now)
	scars_draw(g.wcv, now)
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
	var r: float = ((101.0 if str(e.tex).ends_with("_ride") else 72.0) + 3.0 * sin(g.t * 3.0)) * k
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
		shaft(p, SHAFT[6], 384.0, absi(hash(Vector2i(p))), now)
	leads.clear()
	ink_flush(g.wcv)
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

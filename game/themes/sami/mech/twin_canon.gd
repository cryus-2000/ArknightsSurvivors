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

const BEAM_T := [0.07, 0.15, 0.25, 0.35]         # 光柱四格越来越细

const DUEL_ROLL := [[0.05, -6.0, 66.0, 0.0], [0.09, 13.0, 40.0, -0.08], [0.16, -15.0, 58.0, 0.03], [0.4, 8.0, 46.0, 0.02], [0.47, -10.0, 26.0, -0.1], [0.74, 4.0, 30.0, 0.05]]   # 对冲沿路的烟沙：[走到几成, 偏左右, 往后滚多远, 晚几秒（负 = 已经散了一截）]

const STEP_ROLL := [[0.0, -9.0, -46.0, 0.0], [0.05, 11.0, -26.0, 0.03], [0.42, -7.0, 34.0, 0.02], [0.97, 6.0, 40.0, 0.06], [0.92, -12.0, 24.0, 0.1]]   # 对决就位沿路的烟沙：[走到几成, 偏左右, 顺着走的方向滚多远, 晚几秒]

const GLASS_FALL := [[0.4, 0.2], [0.58, -0.5], [0.64, 0.5], [0.9, -0.96], [0.97, -0.8], [0.92, -0.62], [0.95, -0.14], [0.98, 0.02], [0.9, 0.42], [0.97, 0.6], [0.92, 0.92]]   # 沙漏落沙扬起来的几团：[离腰口几成, 偏左右几成]；底边分三堆往外推，不等距

const GLOW := Color(1.3, 1.3, 1.3)               # 自己发亮的（雷、光柱、星）：抵掉场地压暗

const CAMP := {"khan": Vector2(-380, 0), "lion": Vector2(380, 0)}   # 两边营地离场心，同 twin.gd CAMP_DX

const ARM_AT := {"khan": 2.35, "lion": 2.75}     # 倒下后几秒兵器落地：两位的倒下帧条到这时人已经散完

const GLARE := {"khan": Color(1.2, 0.34, 0.26), "lion": Color(1.05, 0.56, 0.14)}   # 照地：哈兰的红雷，路加的金光
const SPLAT := {"khan": [Color8(24, 16, 22), Color8(66, 46, 54), Color8(140, 38, 32)], "lion": [Color8(96, 70, 36), Color8(178, 140, 78), Color8(236, 208, 140)]}   # 溅开的：黑灰带火星 / 沙

var g
var hit                      # 命中质感（canon_hit.gd）：照地光、溅痕、火星

var ride                     # 决胜换形态的坐骑（twin_ride.gd，docs/448 §10.10）

var tx: Texture2D

var bolts: Array = []      # [落点, 出生 t, 种子, 几段高]

var pillars: Array = []    # [落点, 出生 t]

var stars: Array = []      # [中心, 出生 t, 大不大]

var rocks: Array = []      # [起点, 初速, 出生 t, 落地时比起点低多少, 图号]

var smokes: Array = []     # [脚下, 出生 t, 翻不翻, 往外滚多远, 黑烟还是沙]

var ghosts: Array = []     # 对决冲过来的残影 [脚下, 出生 t, 灭的 t, 帧条那一格 {name, frames, frame}, 朝左]

var fv := 0.0              # 头上的火攒到第几颗

var fv_t := -1.0

var arm_done := -1.0       # 哪一次倒下的兵器已经落过地（倒下那一刻的 t）

var _band: Texture2D

var _gusts := {}           # 圈往里收时的那几团烟沙："khan" 黑烟 / "lion" 金沙 → 六张

var beds := {}             # 地上的沙带，排好一次记着：名 → [哪一次, [两张图各自的顶点 / 贴图坐标 / 序号 / 图], 沙包 [位置, 大小], 全长]

var _last := {}            # 两位都倒下以后接着画营旗和插地的兵器用：{c 场心, f 先倒的那位, t 最后一次有人活着}

const LINGER := 8.0        # 最后一位倒下后还画几秒：击破演出不到 3 秒，不让旗和兵器在那一帧凭空没掉


func _init(game) -> void:
	g = game
	hit = Hit.new(game)
	ride = preload("res://themes/sami/mech/twin_ride.gd").new(game)


func on() -> bool:
	if Bal.v("boss/twin_canon", 0.0) <= 0.0:
		return false
	if tx == null:
		tx = load("res://themes/sami/fx/twin/props.png")
	return tx != null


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


## 地上的沙带：沿路叠一团团贴地的沙，横着错开、上下左右随机翻，盖满判定半宽 hw。原来一段路画一个长方形，拐弯处露方角、两头像刀切的。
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
				dunes.append([(a + d * (float(next[j]) - len0) + n * (hw + 5.0 * (float(h2 % 89) / 44.0 - 1.0)) * (1.0 if j == 0 else -1.0)).snapped(Vector2(PX, PX)), 3.5 + 4.0 * float((h2 >> 7) % 71) / 71.0])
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


## 流沙河：暗沙的河床，中间一道亮沙，上面的沙纹顺着弯往下漂（长短不一，头尾渐隐）。往哪边漂就往哪边推。
## 起来之前那一秒是预警：沙从路加那头往哈兰那头漫，漫到哪儿两道沙沿描到哪儿（原来是九个黑烟圈带红裂纹，和哈兰的火一个样）
func river(fx, w, cv, rv: Dictionary, al: float, now: float) -> void:
	var b: Array = _bed("river", float(rv.t0), rv.pts, 50.0, 2, 0.15)
	var k: float = 1.0 - (float(rv.t0) - now)   # 预警 0 → 1，之后就是河
	_bed_draw(cv, b, Color(0.8, 0.77, 1.1, 0.5 * al), clampf(k * 1.3, 0.0, 1.0))   # 乘在金沙上，调回场地的沙色
	if k < 1.0:
		_banks(fx, w, rv, k, float(b[3]))
		return
	al *= clampf((k - 1.0) / 0.25, 0.0, 1.0)
	_bed_draw(cv, _bed("river2", float(rv.t0), rv.pts, 26.0, 1, 0.23), Color(0.95, 1.0, 1.6, 0.42 * al))
	var L: float = maxf(120.0, float(b[3]))
	if b.size() == 4:   # 沙纹的 [起点, 长, 速度, 偏多少, 颜色] 也只排一次
		b.append(range(clampi(int(L / 50.0), 5, 14)).map(func(i):
			var h: int = absi(hash(Vector2i(int(float(rv.t0) * 1000.0), 500 + i)))
			var f2: float = float((h >> 8) % 89) / 89.0
			return [float(h % 97) / 97.0, (28.0 + 44.0 * f2) / L, (70.0 + 50.0 * f2) / L, 56.0 * (float((h >> 15) % 83) / 82.0 - 0.5), Color(0.93, 0.83, 0.62, 0.85) if h % 3 > 0 else Color(0.36, 0.26, 0.16, 0.7)]))
	var p0: Vector2 = rv.pts[0]
	var ax: Vector2 = (rv.pts[-1] as Vector2) - p0
	var n: Vector2 = ax.orthogonal().normalized()
	var P := PackedVector2Array()
	var C := PackedColorArray()
	for q in b[4]:
		var du: float = q[1]
		var u: float = fposmod(q[0] + (now - float(rv.t0)) * q[2], 1.0) * (1.0 + du) - du
		var col: Color = q[4]
		col.a *= clampf(minf(u + du, 1.0 - u) * L / 36.0, 0.0, 1.0) * al
		var a := Vector2.ZERO
		for j in 4:
			var v: float = clampf(u + du * float(j) / 3.0, 0.0, 1.0)
			var e: Vector2 = p0 + ax * v + n * (sin(v * TAU) * 90.0 + q[3])   # 同 twin.gd _sand_river 的弯法
			if j > 0:
				P.append(a)
				P.append(e)
				C.append(col)
			a = e
	cv.draw_multiline_colors(P, C, 3.0)


## 流沙河的两道沿（离河心 50 = 判定边）：颜色、断口照统一预警那套（mech_fx._area_warn），只画漫到的那一截
func _banks(fx, w, rv: Dictionary, k: float, L: float) -> void:
	var p0: Vector2 = rv.pts[0]
	var ax: Vector2 = (rv.pts[-1] as Vector2) - p0
	var n: Vector2 = ax.orthogonal().normalized()
	var fl: bool = float(rv.t0) - g.t < 0.15 and int(g.t * 20.0) % 2 == 0
	var keep: int = fx.wpal
	fx.wpal = 10
	var co: Color = fx._wout(k, fl)
	var ci: Color = Color(fx._wedge(k, fl), 0.75 + 0.25 * k)
	fx.wpal = keep
	var N: int = clampi(int(L / 14.0), 16, 72)
	var last := [Vector2.INF, Vector2.INF]
	for i in int(float(N) * clampf(k * 1.3, 0.0, 1.0)) + 1:
		var u: float = float(i) / float(N)
		var t: Vector2 = ax + n * cos(u * TAU) * TAU * 90.0   # 同 twin.gd _sand_river 的弯法，求导得走向
		var o: Vector2 = t.orthogonal().normalized()
		for s in 2:
			var h: int = absi(hash(Vector2i(int(float(rv.t0) * 1000.0) + s, i)))
			var q: Vector2 = p0 + ax * u + n * sin(u * TAU) * 90.0 + o * (50.0 + float(h % 5) - 2.0) * (1.0 if s == 0 else -1.0)
			if last[s] != Vector2.INF and h % 7 > 0:
				w.tb_line(last[s], q, co, 5.0)
				w.tb_line(last[s], q, ci, 3.0)
			last[s] = q


## 瞬身沙痕：扑过去犁出来的一道，两边翻起几个沙包。沙包分四档变平，换档才重排
func trail(fx, cv, key: String, tr: Dictionary, al: float) -> void:
	var b: Array = _bed(key, float(tr.until), [tr.a, tr.b], 30.0, 0, 0.17, 34.0)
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
func gust_ring(fx, cv, c: Vector2, r: float, rw: float, k: float, sd: int, gold: bool) -> void:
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
		var den: float = 0.5 + 0.28 * sin(a * 3.0 + float(sd % 7)) + 0.22 * sin(a * 7.0 - float(sd % 5) + g.t * 1.5)
		var t: Texture2D = T[clampi(int(den * 2.0 + f2 * 1.3), 0, 2) * 2 + h % 2]
		_gust_at(cv, t, fx._gpoly_ring(c, rw + (f1 - 0.5) * lerpf(40.0, 18.0, den), gy, a), h, lerpf(0.4, 0.9, den))
		if f2 < 0.75:   # 墙后面拖着的：越靠圈边越稀
			var q: float = f1 * f1
			_gust_at(cv, T[(h >> 3) % 4], fx._gpoly_ring(c, lerpf(rw, r, q), gy, a - turn * 0.4 + 0.1 * f0), h >> 5, (0.25 + 0.3 * k) * (1.0 - 0.6 * q))


func _gust_at(cv, t: Texture2D, p: Vector2, h: int, a: float) -> void:
	var sz: Vector2 = t.get_size() * PX
	cv.draw_texture_rect(t, Rect2(((p - sz * 0.5) / PX).floor() * PX, Vector2(-sz.x if h & 1 else sz.x, -sz.y if h & 2 else sz.y)), false, Color(1, 1, 1, a))


## 一格画到 p（foot = 格子里哪一点对准 p，按纹素）
func _spr(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false) -> void:
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3])
	FD.blit(g.wcv, tx, Rect2(Vector2(c[0] + c[2] * i, c[1]), sz), (p / PX).floor() * PX, sz * PX, foot / sz, flip, mod)


func _lit(p: Vector2) -> Color:
	return Look.actor_mod(g, p) * Look.enemy_k()


## ---- 出手 / 落地
## 四角星：原作路加每个技能预制体里都有（cross_star）
func star(p: Vector2, big := false, delay := 0.0) -> void:
	if stars.size() < 24:
		stars.append([p, g.t + delay, big])


## 哈兰【征服】落地：红白雷劈在圆心，一圈黑烟窜起来，黑石崩开（原作 smkght_skill_end_01 / 04）
func khan_land(fx, c: Vector2, r: float) -> void:
	var gy: float = g.combat.GROUND_Y
	var sd: int = absi(hash(Vector2i(int(c.x), int(c.y)))) % 997
	bolts.append([c, g.t, sd, 4])
	if r > 300.0:   # 终局那一下圈大，旁边再落两道，错开一点
		for s in [-1.0, 1.0]:
			bolts.append([c + Vector2(r * 0.46 * s, r * gy * 0.22 * s), g.t + 0.05 + 0.03 * s, sd + 5 + int(s), 4])
	_heaps("smoke", c, r, 5 if r <= 300.0 else 7)
	throw_rocks(fx, c, 8, 1.0)
	mark("khan", c, r * 0.9, 36)
	hit.sparks(c, 12, Color(1.2, 0.5, 0.3), r * 0.5)


## 砸中的那一下：照亮一片地、溅开一圈；dir = 往哪边溅（ZERO = 四面）
func mark(who: String, p: Vector2, r: float, n: int, dir := Vector2.ZERO) -> void:
	hit.light(p, clampf(r * 1.6, 70.0, 280.0), GLARE[who], 0.4)
	if n > 0:
		hit.splat(p, minf(r, 190.0), g.t, absi(hash(Vector2i(p))) % 997, SPLAT[who], 1.3, n, dir)


## 鞭梢在地上划出来的一道弧：一截截长短、粗细不一，中间断开，像鞭子真抽在地上；从头到尾一截截没掉
func scorch(c: Vector2, r: float, a0: float, a1: float) -> void:
	var sd: int = absi(hash(Vector2i(c))) % 9973
	var n: int = maxi(3, int(absf(a1 - a0) * r / 26.0))
	var dark := PackedVector2Array()
	var hot := PackedVector2Array()
	for i in n:
		var h: int = absi(hash(Vector2i(sd, i)))
		if h % 7 == 0:
			continue
		var u0: float = (float(i) + 0.05 * float(h % 5)) / float(n)
		var u1: float = (float(i) + 0.85 + 0.07 * float((h >> 5) % 6)) / float(n)
		var p0: Vector2 = Vector2.from_angle(lerpf(a0, a1, u0)) * (r + float((h >> 3) % 7) - 3.0)
		var p1: Vector2 = Vector2.from_angle(lerpf(a0, a1, u1)) * (r + float((h >> 8) % 7) - 3.0)
		var o: Vector2 = (p1 - p0).orthogonal().normalized() * (2.0 + 4.0 * sin(PI * clampf(u0, 0.0, 1.0)) + float((h >> 11) % 2))
		dark.append_array([snap2(p0 - o), snap2(p1 - o * 0.6), snap2(p1 + o * 0.6), snap2(p0 - o), snap2(p1 + o * 0.6), snap2(p0 + o)])
		if (h >> 13) % 5 < 2 and o.length() > 3.5:   # 有几截里头还红着
			hot.append_array([snap2(p0 - o * 0.4), snap2(p1 - o * 0.3), snap2(p1 + o * 0.3), snap2(p0 - o * 0.4), snap2(p1 + o * 0.3), snap2(p0 + o * 0.4)])
	hit.splats.append({"p": snap2(c), "t0": g.t, "life": 0.9, "lay": [[dark, SPLAT.khan[0]], [hot, SPLAT.khan[2]]]})


static func snap2(p: Vector2) -> Vector2:
	return (p / PX).round() * PX


## 沙漏的一个三角（tri[0] = 腰口）：和别的伤人预警同一套——实底、判定边、往腰口收的亮边，沙粒跟着漏。
## 上半先落；它落完沙才漏到下半（i = 1），在那之前下半只有一圈淡边。rem = 还有几秒结算
func glass(fx, w, tri: PackedVector2Array, i: int, rem: float) -> void:
	var cv = g.wcv
	var c: Vector2 = tri[0]
	var ax: Vector2 = (tri[1] + tri[2]) * 0.5 - c
	var hw: Vector2 = (tri[1] - tri[2]) * 0.5
	var k: float = clampf(1.0 - rem / (1.2 if i == 0 else 1.0), 0.0, 1.0)
	var wait: bool = i == 1 and k <= 0.0
	var fl: bool = rem < 0.15 and int(g.t * 20.0) % 2 == 0
	var sd: int = 31 + i * 57
	if rem <= 0.0:   # 落下来：整片亮一下，沙再一档档散掉
		if rem > -0.02:
			w.tb_poly(PackedVector2Array([snap2(tri[0]), snap2(tri[1]), snap2(tri[2])]), Color(1.0, 0.92, 0.68, 0.5))
		if rem > -0.3:
			_glass_sand(cv, c, ax, hw, sd, 1.0, [1.0, 0.8, 0.5, 0.24][int(-rem / 0.076)])
		return
	fx.wpal = int(fx.WPAL_OF.lion)
	if not wait:
		_glass_sand(cv, c, ax, hw, sd, clampf(k * 4.0, 0.0, 1.0), 0.34 + 0.3 * k)
	for z in 1 if wait else 2:   # 判定边，和往腰口收的亮边
		var f: float = 1.0 if z == 0 else 1.0 - 0.85 * k
		var j := 0
		for s in 3:
			var a: Vector2 = c + (tri[s] - c) * f
			var b: Vector2 = c + (tri[(s + 1) % 3] - c) * f
			var n: int = maxi(1, int(a.distance_to(b) / 22.0))
			var o: Vector2 = (b - a).orthogonal().normalized()
			for x in n:
				j += 1
				var h: int = absi(hash(Vector2i(sd + z * 7, j)))
				if h % (7 if z == 0 else 11) == 0:
					continue
				var q0: Vector2 = snap2(a.lerp(b, float(x) / float(n)) + o * (float(absi(hash(Vector2i(sd + z, j))) % 5) - 2.0))
				var q1: Vector2 = snap2(a.lerp(b, float(x + 1) / float(n)) + o * (float(absi(hash(Vector2i(sd + z, j + 1))) % 5) - 2.0))
				if z == 0:
					var oc: Color = fx._wout(k, fl)
					oc.a *= 0.55 if wait else 1.0
					w.tb_line(q0, q1, oc, 3.0)
				else:
					w.tb_line(q0, q1, fx._wsh(), 5.0)
					w.tb_line(q0, q1, Color(fx._wedge(k, fl), 0.75 + 0.25 * k), 3.0)
	fx.wpal = 0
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


## 沙漏的一半落下来：沙从高处砸进整个三角，底边一道沙浪往外推，正中一颗星
func glass_fall(fx, tri: PackedVector2Array) -> void:
	var c: Vector2 = tri[0]
	var ax: Vector2 = (tri[1] + tri[2]) * 0.5 - c
	var hw: Vector2 = (tri[1] - tri[2]) * 0.5
	for j in GLASS_FALL.size():
		var z: Array = GLASS_FALL[j]
		roll("sand", c + ax * float(z[0]) + hw * float(z[1]) * float(z[0]), ax.normalized() * (30.0 + 30.0 * float(z[0]) + 9.0 * float(j * 5 % 4)), 0.1 * float(z[0]) - 0.03 + 0.03 * float(j * 2 % 5))
	for i in 60:
		var u: float = sqrt(fx.rng.randf())
		var p: Vector2 = c + ax * u + hw * fx.rng.randf_range(-0.94, 0.94) * u
		fx._add(p + Vector2(0, -120), Vector2(0, 900), 0.13, fx.SANDC[fx.rng.randi_range(2, 3)], 4.0, 1, 0.0, 0.08 * u)
	var m: Vector2 = c + ax * 0.62
	star(m + Vector2(0, -20), true)
	mark("lion", m, 190.0, 40, ax)
	g.world.kick(Vector2.DOWN, 2, 0.08)


## 一团烟 / 沙从 p 起，贴地往外滚 v 这么远
func roll(cell: String, p: Vector2, v: Vector2, delay := 0.0) -> void:
	if smokes.size() < 48:
		smokes.append([p, g.t + delay, v.x < 0.0, v, cell])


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


## 路加【敕令】落地：一道窄金光柱 + 一颗四角星（原作实机是高光柱，cross_star 每招都有），一圈沙贴地滚开
func lion_land(c: Vector2, r: float) -> void:
	var gy: float = g.combat.GROUND_Y
	pillars.append([c, g.t])
	star(c + Vector2(0, -8), true, 0.03)
	if r > 300.0:
		for s in [-1.0, 1.0]:
			pillars.append([c + Vector2(r * 0.46 * s, r * gy * 0.22 * s), g.t + 0.05 + 0.03 * s])
	_heaps("sand", c, r, 5 if r <= 300.0 else 7)
	mark("lion", c, r * 0.8, 36)


## 决胜那一位的终局大招砸下：倒下那位留在场上的兵器应一声——哈兰的刀引下一道雷，路加的剑亮一颗星（换掉原来那圈细环）
func answer(fx) -> void:
	var f := fallen()
	if f.is_empty() or g.t < float(f.t0) + ARM_AT[f.who]:
		return
	var p: Vector2 = foot(f)
	if f.who == "khan":
		bolts.append([p, g.t + 0.06, 17, 4])
		throw_rocks(fx, p, 4, 0.7)
		mark("khan", p, 80.0, 10)
	else:
		star(p + Vector2(0, -92), true, 0.06)
		mark("lion", p, 70.0, 0)


## 开场对撞 / 对决相撞：头顶兵器交上的地方一颗金星，脚下一边滚黑烟、一边扬沙
func clash(fx, p: Vector2) -> void:
	star(p + Vector2(0, -76), true)
	for i in 6:
		var a: float = TAU * (float(i) + 0.5) / 6.0
		var o := Vector2(cos(a), sin(a) * g.combat.GROUND_Y)
		roll("smoke" if cos(a) < 0.0 else "sand", p + o * 34.0, o * 60.0, 0.012 * float(i % 3))
	throw_rocks(fx, p, 5, 0.9)
	mark("lion", p, 120.0, 14, Vector2.RIGHT)
	hit.splat(p, 110.0, g.t, 31, SPLAT.khan, 1.3, 14, Vector2.LEFT)
	hit.sparks(p + Vector2(0, -40), 12, Color(1.2, 0.86, 0.4), 60.0)


## 对决就位：两位撤到两侧各 460，位置是直接跳过去的 → 蹬地留一团烟 / 沙，一串残影面朝交汇点追过去（近起步的先没），站定那儿再扬一小团
func sidestep(e: Dictionary, to: Vector2, face: Vector2) -> void:
	var d: Vector2 = to - e.pos
	var L: float = d.length()
	if L < 60.0:
		return
	var dn: Vector2 = d / L
	var o: Vector2 = dn.orthogonal()
	for z in STEP_ROLL:
		roll("smoke" if str(e.type) == "khan" else "sand", e.pos + d * float(z[0]) + o * float(z[1]), dn * float(z[2]), float(z[3]))
	var ln: Dictionary = BossPose.line(str(e.tex) + "_command") if Bal.v("boss/twin_pose", 0.0) > 0.0 else {}
	if ln.is_empty():
		return
	var fr: Dictionary = BossPose.pick(ln, {"t0": g.t, "rel": g.t + 1.2}, g.t)   # 起手第一格，和站定以后的样子接得上
	var n: int = clampi(roundi(L / 130.0), 1, 3)   # 身宽约 110，隔开一个身位，不叠成一条
	for i in n:
		var u: float = (float(i) + 0.3) / float(n)
		ghosts.append([e.pos + d * u + Vector2(0, float(e.r) * 0.8), g.t, g.t + 0.1 + 0.2 * u, fr, face.x < to.x])


## 对决：两位从 460 外对冲过来，那一下位置是直接跳过去的 → 沿路补三个残影，一溜烟 / 沙从起步的地方追到相撞点，都往后甩
func duel(fx, p: Vector2, pk: Vector2, pl: Vector2, khan: Dictionary, lion: Dictionary) -> void:
	clash(fx, p)
	for it in [[pk, khan, "smoke"], [pl, lion, "sand"]]:
		var d: Vector2 = p - it[0]
		var o: Vector2 = d.orthogonal().normalized()
		for i in DUEL_ROLL.size():   # 三堆，一堆比一堆小；原来五团一样大、一样远，读成一串珠子
			var z: Array = DUEL_ROLL[i]
			roll(it[2], it[0] + d * float(z[0]) + o * float(z[1]) * (1.0 if d.x > 0.0 else -1.0), -d.normalized() * float(z[2]), float(z[3]))
		var ln: Dictionary = BossPose.line(str(it[1].tex) + "_command") if Bal.v("boss/twin_pose", 0.0) > 0.0 else {}
		if ln.is_empty():
			continue
		var fr: Dictionary = BossPose.pick(ln, {"t0": g.t - 1.2, "rel": g.t}, g.t)   # 挥平指前的那一格
		for i in 3:
			ghosts.append([it[0] + d * (0.4 + 0.18 * float(i)) + Vector2(0, float(it[1].r) * 0.8), g.t, g.t + 0.1 + 0.05 * float(i), fr, d.x < 0.0])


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
	var p: Vector2 = (f.pos as Vector2) + Vector2(0, float(D.ENEMIES.get(str(f.who), {}).get("r", 28.0)) * 0.8 + 6.0)
	for who in CAMP:   # 倒在自己营旗跟前：兵器往场心让一步，不和旗杆叠成一根
		var d: Vector2 = p - g.bai.boss(who).center(f) - CAMP[who]
		if absf(d.x) < 44.0 and absf(d.y) < 60.0:
			p.x += -signf(CAMP[who].x) * (44.0 - d.x * -signf(CAMP[who].x))
	return p


## 站着的东西（营旗、插地的兵器）平时画在单位下面；只有队长绕到它背后、跟前又没站着哪位王，才画到单位上面（半透，不挡人）
func _behind(p: Vector2, wid: float) -> bool:
	if absf(g.ppos.x - p.x) > wid or g.ppos.y + 10.0 >= p.y or g.ppos.y < p.y - 170.0:
		return false
	for b in g.bosses:
		if not b.dead and absf(b.pos.x - p.x) < wid + 50.0 and b.pos.y > p.y - 40.0 and b.pos.y < p.y + 130.0:
			return false
	return true


func _standing(front: bool, center: Vector2, now: float) -> void:
	for who in CAMP:
		var p: Vector2 = center + CAMP[who]
		if _behind(p, 90.0) != front:
			continue
		var m := _lit(p)
		if front:
			m.a = 0.5
		_spr("khan_flag" if who == "khan" else "luka_flag", int(now * 7.0 + (0.0 if who == "khan" else 1.7)) % 4, p, Vector2(15 if who == "khan" else 7, 83), m)


func _arm(fx, front: bool, now: float) -> void:
	var f := fallen()
	if f.is_empty():
		return
	var u: float = now - float(f.t0) - ARM_AT[f.who]
	if u < 0.0:
		return
	var p := foot(f)
	if u >= 0.1 and arm_done != float(f.t0):   # 落地那一下
		arm_done = float(f.t0)
		roll("sand", p + Vector2(-14, 2), Vector2(-26, 4))
		roll("sand", p + Vector2(14, 0), Vector2(26, -2), 0.03)
		g.world.kick(Vector2.DOWN, 2, 0.08)
		if f.who == "lion":
			star(p + Vector2(0, -92))
	if _behind(p, 34.0) != front:
		return
	var m := _lit(p)
	if front:
		m.a = 0.6
	_spr("arms", 0 if f.who == "khan" else 1, p + Vector2(0, -150.0 * maxf(0.0, 1.0 - u / 0.1)), Vector2(20, 72), m)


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
	var hd := Vector2.ZERO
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
	hit.splats_draw(w, now)
	_standing(false, center, now)
	_arm(fx, false, now)
	ride.ground(self, fx, w, now)
	if not ghosts.is_empty():
		var left: Array = []
		for q in ghosts:
			if now >= float(q[2]):
				continue
			left.append(q)
			var fr: Dictionary = q[3]
			var nm: String = str(fr.name)
			if w._lazy_tex(nm) == null:
				continue
			var m := _lit(q[0])
			m.a = 0.65 * (float(q[2]) - now) / (float(q[2]) - float(q[1]))
			g.vfx.spr(nm, int(fr.frames), int(fr.frame), q[0], PX / Art.hires_of(g.tex[nm]) * Art.enemy_pixel_scale(nm), q[4], m, Art.enemy_pixel_anchor(nm, Vector2(0.5, 1.0)))
		ghosts = left
	if smokes.is_empty():
		return
	var keep: Array = []
	for s in smokes:
		var age: float = now - float(s[1])
		if age >= 0.54:
			continue
		keep.append(s)
		if age >= 0.0:
			var u: float = age / 0.54
			var p: Vector2 = s[0] + s[3] * (1.0 - (1.0 - u) * (1.0 - u))   # 贴地往外滚，越滚越慢
			_spr(s[4], int(age / 0.09), p, Vector2(16, 36), _lit(p), bool(s[2]))
	smokes = keep


func front(fx, w, center: Vector2, now: float) -> void:
	w.tb_flush()
	_standing(true, center, now)
	_arm(fx, true, now)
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
	if not pillars.is_empty():
		var keep: Array = []
		for q in pillars:
			var age: float = now - float(q[1])
			if age >= BEAM_T[3]:
				continue
			keep.append(q)
			var i := 0
			while age >= BEAM_T[i]:
				i += 1
			for j in 6:
				_spr("beam", i, q[0] + Vector2(0, -128.0 * float(j)), Vector2(11, 64), GLOW)
			if i < 2:
				_spr("flare", i, q[0], Vector2(22, 11), GLOW)
		pillars = keep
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

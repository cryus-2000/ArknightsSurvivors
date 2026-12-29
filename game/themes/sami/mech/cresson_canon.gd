extends RefCounted
## 「无垠回荡克雷松」的画面（照原作改，12-24 用户定稿，docs/448 §12）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作它身上有四样东西：正中一只空洞的眼、绕着球的金带（= 无敌）、合上又撑开的竖缝、苗圃和无根花。本作多出来的招都从这四样里长：
## 闪现 = 球收进眼里合成一条缝，地上一道暗紫裂缝从旧点走到新点，缝在新点张开、球撑出来；苗圃 = 亮的淡紫星云地，边上飘着无根花；
## 播种 / 花圃蔓生 = 花先冒出来，花开地塌；无之花 = 几片巨大的花瓣，枯黑碎掉露出洞；回荡 = 场景里那座石环往外推；剪枝 = 它把自己的两根触须扎进脚下、从队长身后甩出来；
## 空洞之眼 = 每块苗圃里睁开一只眼；维度回荡 = 它自己的影子沿一道细缝跑；倒下 = 一圈圈黑环和一道竖缝；空间稳定设施 = 金属塔，启动时一道光打碎金带。
## 小件烘在 fx/cresson/canon.png（tools/sami_cresson_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## 力量感（用户 12-24）：起手压低发抖（_feel），命中当帧发白 + 崩雪（_clod）+ 轻震（_shake ≤ 3），出手往后坐、落地压扁，收尾 0.1–0.3 秒收干净。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。


const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const Bal = preload("res://scripts/core/balance.gd")

const BossPose = preload("res://scripts/render/boss_pose.gd")

const Hit = preload("res://scripts/render/canon/canon_hit.gd")

const PX := 2.0

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"band_f": [0, 0, 64, 42, 8],
	"band_b": [512, 0, 64, 42, 8],
	"mist": [0, 42, 96, 80, 5],
	"gape": [480, 42, 62, 92, 7],
	"slit": [914, 42, 25, 61, 4],
	"rings": [0, 134, 62, 62, 4],
	"eye": [248, 134, 33, 33, 6],
	"gold": [248, 168, 11, 11, 8],
	"tower": [446, 134, 44, 64, 4],
	"tower_w": [622, 134, 48, 68, 1],
	"post": [670, 134, 18, 34, 2],
	"flower": [706, 134, 24, 26, 12],
	"big": [706, 160, 40, 48, 4],
	"beam_s": [868, 162, 57, 5, 1],
	"beam_m": [868, 168, 101, 7, 1],
	"beam_l": [868, 176, 151, 7, 1],
	"tent": [0, 246, 320, 34, 2],
	"tear": [0, 280, 80, 48, 4],
	"tear_f": [320, 280, 80, 48, 4],
	"tear_s": [640, 280, 40, 22, 3],
	"echo": [760, 280, 40, 44, 4],
}

const BALL := {   # 每一格里球心在脚下哪里（纹素，脸朝右；从帧条量出来的）
	"": [[-3.3, -27.5], [-3.1, -28.6], [-3.3, -31.3], [-3.2, -32.7], [-3.1, -31.6], [-3.1, -28.7]],
	"attack": [[-3.3, -27.5], [-1.8, -28.5], [-2.9, -30.6], [-1.9, -30.8], [-3.4, -24.9], [-3.7, -26.5], [-2.7, -27.5], [-3.3, -27.5]],
	"close": [[-3.0, -27.6], [-2.7, -27.9], [-3.0, -27.8], [-4.5, -27.2], [-2.8, -25.7], [-3.8, -23.9], [-3.5, -24.2], [-2.0, -26.0]],
	"open": [[-2.9, -27.3], [-3.3, -27.1], [-2.9, -27.3], [-3.2, -27.5], [-3.5, -27.6], [-3.6, -27.7], [-3.8, -27.6], [-1.7, -27.1], [-2.1, -26.9], [-1.8, -27.3]],
	"pulse": [[-3.0, -27.6], [-2.7, -28.0], [-4.0, -27.6], [-4.6, -26.9], [-3.0, -25.2], [-4.1, -23.6], [-2.9, -27.3], [-3.2, -27.5], [-3.5, -27.6], [-3.8, -27.6], [-2.1, -26.9], [-1.9, -27.4]],
	"down": [[-3.2, -26.7], [-2.6, -25.0], [-2.9, -33.8], [-3.9, -38.0], [-2.0, -36.4], [-1.8, -34.3], [-2.9, -31.0], [-2.6, -26.7], [-3.3, -22.3], [-3.6, -15.6]],
	"rise": [[-1.8, -15.6], [-2.1, -18.5], [-1.8, -21.9], [-3.1, -26.0], [-2.8, -29.1], [-2.5, -30.7], [-3.2, -30.3], [-4.0, -29.1], [-2.0, -27.6], [-1.8, -27.3]],
}

const SIZE := Vector2(1024, 246)

const GLOW := Color(1.25, 1.25, 1.25)     # 自己发亮的（眼、金带、缝）：抵掉场地压暗

const GOLD := Color(0.957, 0.753, 0.306)

const UP := Vector2(-3.0, -27.5) * 2.0    # 球心离脚下多远（待机第一格）

const T_CLOSE := 0.4                      # 起跳：合上几秒（cresson.gd _tick_jump：0.4 起跳 + 0.5 空中）

const T_LAND := 0.9

const V_EDGE := Color8(110, 54, 176)

const V_MID := Color8(178, 112, 240)

const V_LIT := Color8(226, 200, 255)

const V_DEEP := Color8(18, 9, 38)
const GLARE := Color(0.62, 0.34, 1.2)    # 缝里漏出来的紫光，照在雪上
const SPLAT := [Color8(34, 20, 62), Color8(92, 58, 150), Color8(206, 190, 240)]   # 溅开的：缝里的暗紫、照紫的雪、碎雪

## 苗圃（实机：亮的淡紫星云地，白色细光丝）：外沿暗边、洞壁、底色、亮云、粉云、深处
const NEB := [Color8(74, 40, 128), Color8(142, 112, 208), Color8(178, 156, 238), Color8(210, 196, 254), Color8(236, 196, 244), Color8(154, 130, 224)]

const PETAL := [   # 无之花的瓣：描边、背光、暗、身、亮、脉
	[Color8(30, 12, 42), Color8(92, 22, 92), Color8(140, 36, 124), Color8(196, 66, 168), Color8(240, 150, 218), Color8(206, 226, 255)],
	[Color8(24, 14, 48), Color8(58, 26, 108), Color8(92, 46, 156), Color8(140, 86, 212), Color8(204, 164, 255), Color8(206, 226, 255)],
]

const FD_SNOW := Color8(226, 238, 250)

const DEAD := [Color8(16, 8, 20), Color8(40, 20, 44), Color8(66, 38, 66)]

var g
var hit                    # 命中质感（canon_hit.gd）：照地光、爆亮、溅痕

var tx: Texture2D

var glow := GLOW

var lit_on := false

var fore: Array = []       # 这一帧要压在单位上面的 [画到哪, 取哪块, 颜色]：mid 里排好，front 里画

var last_t := -1.0

var hid := false           # 本体这一帧不画（空中、倒下）

var jump := {}             # 正在跳 / 刚落地的那一跳 {t0, a, b, dir, land}

var cracks: Array = []     # 地上的裂缝 {t0, end（落地时刻，没落 = INF）, p: 折线点, w: 半宽}

var lands: Array = []      # 落地 [球心, 几时]：竖缝和雾

var down_t := -1.0         # 倒下的时刻，没倒 = −1

var down_c := Vector2.ZERO

var rise_t := -99.0

var bare := false          # 金带碎着（本体在稳定场里）

var band_t := -99.0        # 金带上一次碎 / 开始合的时刻

var golds: Array = []      # 碎金 [起点, 初速, 出生 t, 几秒, 第几格]

var beams: Array = []      # 设施打过来的光 [塔顶, 出生 t]

var whites: Array = []     # 要变苗圃的地先发白 [位置, 半径, 从几时, 几秒]

var blooms: Array = []     # 播种的花 {w: 预警, p, t: 开花时刻（−1 = 还没落）, v: 哪种颜色}

var rows: Array = []       # 花圃蔓生：长出去那条边上的花 {k: 苗圃, a, r, t0, v}

var eyes: Array = []       # 苗圃里睁开的眼 {w, p, safe, t: 睁满时刻（−1 = 还没）}

var petals: Array = []     # 枯黑碎掉的花瓣 [花心, 朝向, 半角, 长, 出生 t, 种子]

var rays: Array = []       # 双击出手那一下从眼里射出去的光 [起点, 朝向, 出生 t]

var cut := {}              # 剪枝 {pivot, a0, t0, end（合死时刻，没合 = −1）}

var rifts: Array = []      # 裂隙 {id, p, q, hw, t0, dur, hit（裂开时刻，没裂 = −1）, sd, fill, rim}

var rift_id := 0

var rift_fr := -1          # 这一帧的裂隙预警画过了没有

var holes := {}            # 无之花的洞 {种子: [张开几成, 外形, 三角形]}

var swells: Array = []     # 花圃蔓生：要被吃掉的那圈地 {k: 苗圃, r1, t0, e}

var hoops: Array = []      # 回荡：画着的石环（判定那份 e.bands 一到头就删，这里多留 0.3 秒，让它沉回地里）

var route := {}            # 维度回荡：影子要跑的那圈缝 {t0, q: 六条边}

var clods: Array = []      # 崩起来的雪块 [地上的点, 横着的速度, 往上的速度, 几时, 几秒, 边长, 颜色]

var stars: Array = []      # 落地砸出来的放射裂痕 [中心, 几时, 种子]

var cores: Array = []      # 命中那一下的白芯 [起点, 朝向, 长, 半宽, 几时]

var kick := {}             # 本体后坐 {d: 往哪边, t0}

var boom_t := -1.0

var tomb_k := {}           # 花墓身下那块苗圃（借苗圃的画法）

var own := Vector2.INF     # 它脚下在哪（这一帧看得见它时）：站在它身后的东西不压它

var strip_t := -1.0        # 裂隙带这一帧画过边了没有


func _init(game) -> void:
	g = game
	hit = Hit.new(game)


## ---- 小工具
func _load() -> void:
	if tx == null:   # 手机网页登场前已经提前读好（game.PF_RES）
		tx = load("res://themes/sami/fx/cresson/canon.png")


func _lit(p: Vector2) -> Color:
	return Look.actor_mod_lut(p) if lit_on else Color.WHITE


func _feet(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, float(e.r) * 0.8 + 6.0)


static func _h(a: int, b: int) -> int:
	return absi(hash(Vector2i(a, b)))


## 从 0 到 1 先快后慢
static func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return 1.0 - (1.0 - k) * (1.0 - k)


func _emit(dst: Rect2, src: Rect2, mod: Color, fwd: bool) -> void:
	if fwd:
		fore.append([dst, src, mod])
	else:
		g.wcv.draw_texture_rect_region(tx, dst, src, mod)


## 一格画到 p（foot = 格子里哪一点对准 p，按纹素）
func _spr(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, fwd := false) -> void:
	var c: Array = CELLS[cell]
	var tl: Vector2 = (p / PX).floor() - Vector2(c[2] - foot.x if flip else foot.x, foot.y).floor()
	_emit(Rect2(tl * PX, Vector2(-c[2] if flip else c[2], c[3]) * PX), Rect2(c[0] + c[2] * i, c[1], c[2], c[3]), mod, fwd)


## 正中对准 p
func _mid(cell: String, i: int, p: Vector2, mod: Color, flip := false) -> void:
	_spr(cell, i, p, Vector2(CELLS[cell][2], CELLS[cell][3]) * 0.5, mod, flip)


## 立着的一件：在队长脚下以南的压在他上面，挡着他就半透明
func _stand(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false) -> void:
	var c: Array = CELLS[cell]
	var q: Vector2 = g.ppos
	var fwd: bool = p.y > q.y + 16.0 and not (p.y < own.y and absf(p.x - own.x) < float(c[2]) + 60.0 and p.y > own.y - 190.0)
	if fwd and absf(p.x - q.x) < float(c[2]) + 12.0 and p.y - foot.y * PX < q.y + 4.0:
		mod.a *= 0.5
	_spr(cell, i, p, foot, mod, flip, fwd)


## 一朵无根花立在 p 上头（飘着，慢慢上下）：fr = 0 花苞 … 3 全开、4 枯、5 碎
func _flower(p: Vector2, fr: int, v: int, sd: int, now: float, mod: Color, over := true) -> void:
	var q: Vector2 = p + Vector2(0, roundf(sin(now * 1.7 + float(sd % 63) * 0.1) * 1.4) * PX - 4.0)
	if over:
		_stand("flower", v * 6 + fr, q, Vector2(12, 24), mod, sd % 2 == 0)
	else:
		_spr("flower", v * 6 + fr, q, Vector2(12, 24), mod, sd % 2 == 0)


## 跟着一条预警走的东西（花、眼）还留不留：到点了记下时刻 q.t，再留 keep 秒；预警半路撤掉的一起撤
func _due(q: Dictionary, now: float, keep: float) -> bool:
	if q.t >= 0.0:
		return now - float(q.t) < keep
	q.p = q.w.pos
	if q.w.get("done", false) or float(q.w.t) >= float(q.w.dur):
		q.t = now
		return true
	return g.warns.any(func(x): return is_same(x, q.w))


## ---- 三层：ground 预警下面，mid 预警上面单位下面，front 单位上面
func ground(fx, w, e: Dictionary, now: float) -> void:
	_load()
	last_t = now
	glow = FD.capc(GLOW)
	lit_on = Look.actor_mod_begin(g) == 2
	if lit_on and Look._lt.is_empty():
		Look.actor_mod_lut_build()
	own = Vector2.INF
	for t in g.warns:   # 结算了的预警：mech_fx 要到最上层才处理，那时下面两层已经画完，会空一帧；这里先接住，同一帧就撕开
		if t.done and not t.has("cr_b") and str(t.shape) in ["line", "cone"] and float(t.get("dmg", 0.0)) > 0.0 and t.get("owner") is Dictionary and str(t.owner.get("type", "")) == "cresson":
			t["cr_b"] = burst(t)
	if not e.is_empty():
		_watch(fx, e, now)
		if not hid:
			own = _feet(e)
		_tomb_ground(fx, w, e, now)
		_feel(e, now)
	_swells(fx, w, now)
	_whites(fx, w, now)
	w.tb_flush()


func mid(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	fore.clear()
	hit.splats_draw(w, now)
	_cracks(w, now)
	_rifts(w, now)
	_rows(fx, w, e, now)
	_blooms(now)
	_wilts(w, now)
	_eyes(w, now)
	if not e.is_empty():
		_scissor(fx, w, e, now)
		_runners(w, e, now)
		_tomb(e, now)
		_devs(fx, w, e, now)
	_lands(w, now)
	hit.booms_draw(w, now)
	_clods(w, now)
	if e.is_empty():
		return
	if down_t >= 0.0 and now - down_t >= 0.7:
		_void_disc(w, e, now)
	var b: Dictionary = _body(e)
	if not b.is_empty():
		_band(e, b, now, false)
	_order(e, now)
	_mist(e, now)
	w.tb_flush()


func front(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	for q in fore:
		g.wcv.draw_texture_rect_region(tx, q[0], q[1], q[2])
	fore.clear()
	if not e.is_empty():
		_pillars(fx, e, now)
		if down_t >= 0.0 and now - down_t < 0.7:
			_void_disc(w, e, now)
		var b: Dictionary = _body(e)
		if not b.is_empty():
			_band(e, b, now, true)
		_eye(w, e, b, now)
		_beam(w, e, b, now)
		if now - rise_t < 0.26 and down_t < 0.0:   # 复起：球从缝里回来，缝压在前面合上
			_mid("slit", 3 if now - rise_t < 0.1 else (2 if now - rise_t < 0.18 else 0), down_c, glow)
	_golds(now)
	w.tb_flush()


## 还有没散完的（它倒下以后照样画完）
func busy() -> bool:
	return not (cracks.is_empty() and golds.is_empty() and petals.is_empty() and blooms.is_empty() and lands.is_empty() and not hit.busy())


## 每帧看一眼它在干什么：起跳、落地、倒下、复起、进出稳定场、几种要自己画的预警
func _watch(fx, e: Dictionary, now: float) -> void:
	var j = e.get("jump")
	var hide := false
	if j is Dictionary:
		if jump.is_empty() or float(jump.t0) != float(j.t0):
			jump = {"t0": float(j.t0), "a": j.from, "b": j.to}
			_crack(jump, e)
		hide = now - float(j.t0) >= T_CLOSE
	elif not jump.is_empty():
		cracks.back()["end"] = now
		if not e.get("coma", false) and (e.pos as Vector2).distance_to(jump.b) < 4.0:
			lands.append([_feet(e) + UP * Vector2(signf(float(e.fx)) if e.fx != 0.0 else 1.0, 1), now, e.pos])
			_land_hit(_feet(e), now)
			for k in 2:   # 1.2 秒后这两处长苗圃（cresson.gd _land）
				whites.append([e.pos + Vector2.from_angle(TAU * k / 2.0 + now + 1.2) * 110.0, 60.0, now, 1.2])
		jump = {}
	if e.get("coma", false):
		if down_t < 0.0:
			down_t = now
			down_c = _feet(e) + Vector2(-3.0 * (1.0 if e.fx >= 0.0 else -1.0), -26.0) * PX
			_shatter(down_c, now, 8)
		hide = hide or now - down_t >= 0.7
	elif down_t >= 0.0:
		down_t = -1.0
		rise_t = now
		band_t = now + 0.85
		bare = false
	if hide:
		e["sfx_sink"] = 1.0
		e["no_shadow"] = true
		g.set_meta("no_shadow_on", true)   # world._draw_shadows：人不在，影子也不画
	elif hid:
		e.erase("sfx_sink")
		e.erase("no_shadow")
	hid = hide
	# 金带跟着受伤倍率走：进稳定场碎，离场合
	if down_t < 0.0 and not hide and j == null:
		var d := {}
		for x in e.get("devs", []):
			if float(x.field) > now and (e.pos as Vector2).distance_to(x.pos) < Bal.v("boss/cresson_field_r", 170.0):
				d = x
		if not d.is_empty() and not bare and now > band_t:
			bare = true
			band_t = now + 0.12
			beams.append([(d.pos as Vector2) + Vector2(0, -78), now])
		elif d.is_empty() and bare:
			bare = false
			band_t = now
	if bare and band_t > 0.0 and now >= band_t:   # 光打到了才碎
		var b: Dictionary = _body(e)
		if not b.is_empty():
			_shatter(b.c, now, 16)
		band_t = -99.0
	for w in g.warns:
		if w.get("done", false) or not is_same(w.owner, e) or w.has("cr_seen"):
			continue
		match str(w.get("mv", w.get("name", ""))):   # 花圃蔓生的扇形只写了招名
			"播种", "满园", "花圃蔓生":
				if str(w.shape) == "circle":
					w["cr_seen"] = true
					blooms.append({"w": w, "p": w.pos, "t": -1.0, "v": _h(int(w.pos.x), int(w.pos.y)) % 2})
				elif str(w.shape) == "cone":
					w["cr_seen"] = true
					_row_new(e, w)
			"空洞之眼":
				w["cr_seen"] = true
				eyes.append({"w": w, "p": w.pos, "t": -1.0, "safe": _safe(e, w.pos)})


## 整个圈都在开着的稳定场里：站进去的人都不受伤，这只眼不睁
func _safe(e: Dictionary, p: Vector2) -> bool:
	return e.get("devs", []).any(func(d): return float(d.field) > g.t + 1.0 and p.distance_to(d.pos) < Bal.v("boss/cresson_field_r", 170.0) - 90.0)


## ---- 本体：眼、金带
## 这一帧画出来的球心（world 画本体时记下画的是哪一格、画在哪）；没画返回 {}
func _body(e: Dictionary) -> Dictionary:
	var fr = e.get("fr")
	if hid or not (fr is Array) or g.t - float(fr[5]) > 0.1:
		return {}
	var act: String = str(fr[0]).trim_prefix("e_sami_cresson").trim_prefix("_")
	var l: Array = BALL.get(act, BALL[""])
	var q: Array = l[clampi(int(fr[1]), 0, l.size() - 1)]
	var fl: bool = fr[3]
	return {"c": (fr[2] as Vector2) + Vector2(-q[0] if fl else q[0], q[1]) * PX * (fr[4] as Vector2), "act": act, "fr": int(fr[1]), "flip": fl}


## 金带在不在：1 = 绕着，0–1 = 正在合，0 = 没有
func _band_k(e: Dictionary, now: float) -> float:
	if bare or down_t >= 0.0:
		return 0.0
	if e.get("jump") is Dictionary:
		return 1.0 if now - float(e.jump.t0) < 0.14 else 0.0
	var t0: float = band_t
	if not lands.is_empty():
		t0 = maxf(t0, float(lands.back()[1]) + 0.45)
	return clampf((now - t0) / 0.3, 0.0, 1.0)


func _band(e: Dictionary, b: Dictionary, now: float, fwd: bool) -> void:
	var k: float = _band_k(e, now)
	if k <= 0.0:
		return
	if k < 1.0:   # 碎金从外头收回来，合成一条
		for i in 12:
			var a: float = TAU * float(i) / 12.0 + now * 2.0
			if (sin(a) >= 0.0) == fwd:
				_mid("gold", (i + int(now * 14.0)) % 8, b.c + Vector2(cos(a) * 28.0, sin(a) * 9.5 + cos(a) * 4.8) * PX * (1.0 + 0.9 * (1.0 - _ease(k))), glow)
		return
	var m: Color = glow
	var t1: float = now - maxf(band_t, float(lands.back()[1]) + 0.45 if not lands.is_empty() else -99.0) - 0.3
	if t1 < 0.12:
		m = Color(1.7, 1.7, 1.5)
	_mid("band_f" if fwd else "band_b", posmod(int(now * 6.0), 8), b.c, FD.capc(m))


func _shatter(c: Vector2, now: float, n: int) -> void:
	for i in n:
		var a: float = TAU * (float(i) + 0.5) / float(n)
		var h: int = _h(i, int(c.x) + 7)
		golds.append([c + Vector2(cos(a) * 28.0, sin(a) * 9.5 + cos(a) * 4.8) * PX, Vector2(cos(a), sin(a) * 0.6) * (90.0 + float(h % 90)) + Vector2(0, -60.0 - float(h / 97 % 70)), now, 0.5 + float(h % 5) * 0.06, h % 8])


func _golds(now: float) -> void:
	golds = golds.filter(func(q): return now - float(q[2]) < float(q[3]))
	for q in golds:
		var u: float = now - float(q[2])
		if u >= 0.0 and (float(q[3]) - u > 0.12 or int(now * 30.0) % 2 == 0):
			_mid("gold", (int(q[4]) + int(u * 16.0)) % 8, (q[0] as Vector2) + (q[1] as Vector2) * u + Vector2(0, 260.0 * u * u), glow)


## 眼现在多亮：离下一下出手还有几秒、上一下过去几秒（跟着出手帧走）
func _beat(e: Dictionary, now: float) -> Array:
	var nx := INF
	var la: float = now - float(e.struck.rel) if e.get("struck") is Dictionary else INF
	for w in g.warns:
		if not w.get("done", false) and is_same(w.owner, e) and BossPose.drives(w):
			nx = minf(nx, float(w.dur) - float(w.t))
	for q in e.get("pose_q", []):
		if float(q.rel) > now:
			nx = minf(nx, float(q.rel) - now)
		else:
			la = minf(la, now - float(q.rel))
	return [nx, la]


func _eye(w, e: Dictionary, b: Dictionary, now: float) -> void:
	var j = e.get("jump")
	if j is Dictionary:
		var u: float = now - float(j.t0)
		var c: Vector2 = b.c if not b.is_empty() else _feet(e) + Vector2(UP.x * (1.0 if e.fx >= 0.0 else -1.0), UP.y)
		if u < 0.16:
			_eye_put(c, 5, "beam_l")
		elif u < 0.28:
			_eye_put(c, 4, "beam_m")
		elif u < T_CLOSE:
			_mid("slit", 2, c, glow)
		return   # 剩下那道缝见 _mist（那时本体已经不在 e.pos）
	if b.is_empty() or down_t >= 0.0:
		return
	var s: float = now - rise_t if now - rise_t < 1.2 else INF
	if not lands.is_empty():
		s = minf(s, now - float(lands.back()[1]) + 0.25)
	if s < 0.5:
		return   # 球先回来，眼后亮
	if s < 0.72:
		_eye_put(b.c, 0 if s < 0.6 else 1, "")
		return
	var q: Array = _beat(e, now)
	if s < 0.85 or q[1] < 0.13:
		_eye_put(b.c, 5, "beam_l")
	elif q[1] < 0.3 or q[0] < 0.12:
		_eye_put(b.c, 4, "beam_l")
	elif q[0] < 0.4:
		_eye_put(b.c, 4, "beam_m")
	else:
		_eye_put(b.c, 2 + int(now * 2.2) % 2, "beam_s")


func _eye_put(c: Vector2, i: int, beam: String) -> void:
	c = (c / PX).round() * PX
	if beam != "":
		_mid(beam, 0, c, glow)
	_mid("eye", i, c, glow)


## ---- 闪现：雾、竖缝、地上的裂缝
func _mist(e: Dictionary, now: float) -> void:
	var j = e.get("jump")
	if now - rise_t < 0.4 and down_t < 0.0:
		_mid("mist", clampi(int((now - rise_t) / 0.08), 0, 4), down_c, _lit(down_c))
	if not (j is Dictionary):
		return
	var u: float = now - float(j.t0)
	var dir: float = 1.0 if e.fx >= 0.0 else -1.0
	var up := Vector2(UP.x * dir, UP.y)
	var ft := Vector2(0, float(e.r) * 0.8 + 6.0)
	if u >= 0.04 and u < 0.46:
		_mid("mist", clampi(int((u - 0.04) / 0.084), 0, 4), (j.from as Vector2) + ft + up, _lit(j.from))
	if u >= T_CLOSE and u < 0.56:
		_mid("slit", 1 if u < 0.48 else 0, (j.from as Vector2) + ft + up, glow)
	if u >= 0.5:   # 落地前 0.4 秒，新的点上先开一道缝
		_mid("slit", clampi(int((u - 0.5) / 0.1), 0, 3), (j.to as Vector2) + ft + up, glow)


## 三重闪现的三个落点先亮着：第几个落就先开几道缝（Ⅰ / Ⅱ / Ⅲ），马上要落的那个最亮；它起跳以后换成落地那道大缝（_mist）
func _order(e: Dictionary, now: float) -> void:
	var ws: Array = g.warns.filter(func(x): return is_same(x.owner, e) and int(x.get("seq_no", 0)) > 0 and not x.get("done", false))
	if ws.is_empty():
		return
	var nx: int = ws.map(func(x): return int(x.seq_no)).min()
	for x in ws:
		var n: int = int(x.seq_no)
		if float(x.dur) - float(x.t) < 0.4:
			continue
		var hot: bool = n == nx
		for i in n:
			_mid("slit", 2 if hot and fmod(now, 0.5) < 0.3 else 1, (x.pos as Vector2) + Vector2((float(i) - float(n - 1) * 0.5) * 32.0, -22.0), Color(glow, glow.a * (1.0 if hot else 0.8)))


## ---- 力量感（只动画面和镜头，判定、伤害、时间都不碰）：蓄力时本体发抖、往下压；出手那一下白芯 + 轻震 + 崩雪块 + 本体往后坐；
## 落地压扁再弹起来，地上砸出放射裂痕。震幅口径同 docs/429 第 6 项（g.ult.shake，≤3 px、0.12 秒，「减少动态效果」时没有）
func _shake(px: float) -> void:
	if g.ult != null:
		g.ult.shake(px, 0.12)


## 从 p 崩起 n 块雪：dir = 主要往哪边（零 = 四面），spd = 横着多快
func _clod(p: Vector2, n: int, dir: Vector2, spd: float, up := 240.0) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in maxi(1, roundi(float(n) * Cfg.fx_density())):
		if clods.size() >= 150:
			clods.pop_front()
		var a: float = rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randf_range(-0.7, 0.7)
		var c: Color = [FD_SNOW, Color8(150, 172, 208), Color8(92, 108, 156), Color8(56, 52, 98)][rng.randi() % 4]
		clods.append([p + Vector2(rng.randf_range(-7, 7), rng.randf_range(-4, 4)), Vector2(cos(a), sin(a) * 0.7) * spd * rng.randf_range(0.35, 1.0), up * rng.randf_range(0.5, 1.0), g.t, rng.randf_range(0.5, 0.75), [4.0, 6.0, 8.0, 10.0][rng.randi() % 4], c])


func _clods(w, now: float) -> void:
	clods = clods.filter(func(q): return now - float(q[3]) < float(q[4]))
	for q in clods:
		var u: float = now - float(q[3])
		var ft: float = 2.0 * float(q[2]) / 1000.0   # 落地的时刻：之后停在原地
		var p: Vector2 = (q[0] as Vector2) + (q[1] as Vector2) * minf(u, ft)
		var z: float = maxf(0.0, float(q[2]) * u - 500.0 * u * u)
		var s: float = q[5]
		if float(q[4]) - u < 0.12:
			s = maxf(2.0, s - 4.0)
		var o: Vector2 = (p / PX).round() * PX
		if z > 3.0:
			w.tb_quad(o + Vector2(0, 0), o + Vector2(s, 0), o + Vector2(s, 2), o + Vector2(0, 2), Color(0.05, 0.08, 0.16, 0.35))
		o.y -= roundf(z / PX) * PX + s
		var h: int = _h(int(float(q[3]) * 997.0), int(q[0].x * 7.0))
		var f: float = float(h % 3) * 0.12
		var a: Vector2 = o + Vector2(s * (0.1 + f), -s * 0.15)
		var b: Vector2 = o + Vector2(s * 1.05, s * (0.1 + f))
		var c: Vector2 = o + Vector2(s * (0.95 - f), s)
		var d: Vector2 = o + Vector2(-s * 0.1, s * (0.9 - f))
		w.tb_quad(a, b, c, d, q[6])
		if s > 4.0:   # 背光的下半边
			w.tb_quad(d.lerp(a, 0.42), c.lerp(b, 0.42), c, d, (q[6] as Color).darkened(0.42))
	w.tb_flush()


## 沿一条线两边崩雪
func _clod_line(a: Vector2, b: Vector2, step: float, spd: float) -> void:
	var L: float = a.distance_to(b)
	var d: Vector2 = (b - a) / maxf(1.0, L)
	for i in int(L / step):
		var s: float = 1.0 if i % 2 else -1.0
		_clod(a + d * step * (float(i) + 0.5) + d.orthogonal() * s * 10.0, 2, d.orthogonal() * s, spd)


func _land_hit(p: Vector2, now: float) -> void:
	_shake(2.5)
	_clod(p, 26, Vector2.ZERO, 300.0, 340.0)
	var sd: int = _h(int(p.x), int(p.y)) % 997
	hit.boom(p, 128.0, now, sd, [Color(1.3, 1.25, 1.35), V_LIT, V_MID])
	hit.light(p, 250.0, GLARE, 0.42)
	hit.splat(p, 150.0, now, sd, SPLAT, 1.4, 40)
	stars.append([p, now, _h(int(p.x), int(p.y)) % 997])


func _stars(w, now: float) -> void:
	stars = stars.filter(func(q): return now - float(q[1]) < 1.1)
	for q in stars:
		var u: float = now - float(q[1])
		for i in 9:
			var h: int = _h(int(q[2]), i)
			var a: float = TAU * (float(i) + float(h % 60) / 100.0) / 9.0
			var L: float = 70.0 + float(h / 60 % 90)
			var p := PackedVector2Array()
			for z in 7:
				var f: float = float(z) / 6.0
				var aa: float = a + (float(_h(h, z) % 100) / 100.0 - 0.5) * 0.35
				p.append((q[0] as Vector2) + Vector2(cos(aa), sin(aa) * g.combat.GROUND_Y) * lerpf(16.0, L, f))
			_rag(w, p, clampf((u - 0.7) / 0.4, 0.0, 1.0), clampf(u / 0.07, 0.0, 1.0), 9.0 if u < 0.07 else 7.0, h, [[1.0, V_LIT], [0.6, Color(1.3, 1.25, 1.35)]] if u < 0.07 else [[1.0, V_EDGE], [0.6, V_DEEP]])   # 砸中的两帧裂缝芯子发白
	w.tb_flush()


func _cores(w, now: float) -> void:
	cores = cores.filter(func(q): return now - float(q[4]) < 0.08)
	for q in cores:
		var d := Vector2.from_angle(q[1])
		var nv: Vector2 = d.orthogonal() * float(q[3]) * (1.0 - (now - float(q[4])) / 0.1)
		for lay in [[1.0, V_MID], [0.8, V_LIT], [0.42, Color(1.3, 1.22, 1.35)]]:   # 光有边有芯：紫边、淡紫、一道白
			var n1: Vector2 = nv * float(lay[0])
			w.tb_poly(PackedVector2Array([q[0], q[0] + d * 40.0 + n1, q[0] + d * (float(q[2]) - 30.0) + n1, q[0] + d * float(q[2]), q[0] + d * (float(q[2]) - 30.0) - n1, q[0] + d * 40.0 - n1]), lay[1])
	w.tb_flush()


## 本体：蓄力时往下压、发抖；出手往后坐；落地压扁再弹起来
func _feel(e: Dictionary, now: float) -> void:
	var off := Vector2.ZERO
	var sq := Vector2.ONE
	if not hid and down_t < 0.0 and not (e.get("jump") is Dictionary):
		var q: Array = _beat(e, now)
		var ld: float = now - float(lands.back()[1]) if not lands.is_empty() else INF
		var k: float = now - float(kick.t0) if not kick.is_empty() else INF
		if ld < 0.26:
			sq = Vector2(1.2, 0.76) if ld < 0.07 else (Vector2(0.92, 1.1) if ld < 0.17 else Vector2(1.04, 0.97))
		elif k < 0.28:
			off = (kick.d as Vector2) * 12.0 * pow(1.0 - k / 0.28, 2.0)
			sq = Vector2(1.08, 0.93) if k < 0.08 else Vector2.ONE
		elif q[1] < 0.24:   # 没有朝向的招：一鼓、一收
			sq = Vector2(1.12, 0.92) if q[1] < 0.08 else (Vector2(0.96, 1.05) if q[1] < 0.17 else Vector2.ONE)
		elif q[0] < 0.4:
			var c: float = 1.0 - float(q[0]) / 0.4
			sq = Vector2(1.0 + 0.07 * c, 1.0 - 0.08 * c)
			off = Vector2([-PX, PX][int(now * 24.0) % 2] if c > 0.35 else 0.0, 0.0)
	if off == Vector2.ZERO:
		e.erase("sfx_off")
	else:
		e["sfx_off"] = (off / PX).round() * PX
	if sq == Vector2.ONE:
		e.erase("sfx_sq")
	else:
		e["sfx_sq"] = sq


func _lands(w, now: float) -> void:
	_stars(w, now)
	_cores(w, now)
	lands = lands.filter(func(q): return now - float(q[1]) < 1.0)
	for q in lands:
		var u: float = now - float(q[1])
		if u < 0.28:
			_mid("slit", 3 if u < 0.12 else (2 if u < 0.2 else 1), q[0], glow)
		if u < 0.4:
			_mid("mist", clampi(int(u / 0.08), 0, 4), q[0], _lit(q[0]))
		if u < 0.3:   # 砸开的一圈，冲到判定边
			var k: float = _ease(u / 0.3)
			var c: Vector2 = q[2]
			for s in [[0.0, 16.0, V_EDGE], [3.0, 9.0, V_MID], [5.0, 4.0, Color(1.25, 1.2, 1.3)]]:
				w.tb_arc(c, 250.0 * (0.2 + 0.8 * k) - s[0], 0.0, TAU, maxf(1.0, s[1] * (1.0 - k)), Color(s[2], 1.0 - 0.5 * k), 40, g.combat.GROUND_Y)


func _crack(j: Dictionary, e: Dictionary) -> void:
	var ft := Vector2(0, float(e.r) * 0.8 + 2.0)
	var a: Vector2 = (j.a as Vector2) + ft
	var b: Vector2 = (j.b as Vector2) + ft
	var n: int = maxi(8, int(a.distance_to(b) / 24.0))
	var nv: Vector2 = (b - a).normalized().orthogonal()
	var p := PackedVector2Array()
	var ws := PackedFloat32Array()
	var sd: int = _h(int(a.x + b.y), int(a.y + b.x)) % 997
	for i in n + 1:
		var f: float = float(i) / float(n)
		var z: float = (float(_h(sd, i) % 100) / 50.0 - 1.0) * 9.0 * minf(1.0, sin(PI * f) * 4.0)
		p.append(a.lerp(b, f) + nv * z)
		ws.append((3.0 + float(_h(sd + 5, i) % 30) / 10.0) * (0.35 + 0.65 * minf(1.0, sin(PI * f) * 5.0)))
	cracks.append({"t0": float(j.t0) + 0.2, "end": INF, "p": p, "w": ws, "sd": sd})


## 暗紫的一道细缝，从旧点走到新点，落地后从旧点那头合上
func _cracks(w, now: float) -> void:
	cracks = cracks.filter(func(c): return now < float(c.end) + 0.5)
	for c in cracks:
		var n: int = c.p.size() - 1
		var h: float = clampf((now - float(c.t0)) / float(c.get("go", 0.66)), 0.0, 1.0) * float(n)
		var t: float = clampf((now - float(c.end)) / 0.45, 0.0, 1.0) * float(n)
		if h <= t:
			continue
		var i0: int = int(t)
		var i1: int = ceili(h)
		for lay in 3:
			for i in range(i0, i1):
				var u0: float = maxf(t - float(i), 0.0)
				var u1: float = minf(h - float(i), 1.0)
				if u1 <= u0:
					continue
				var p0: Vector2 = c.p[i].lerp(c.p[i + 1], u0)
				var p1: Vector2 = c.p[i].lerp(c.p[i + 1], u1)
				var nv: Vector2 = (c.p[i + 1] - c.p[i]).normalized().orthogonal()
				var tip: float = clampf((h - float(i) - u1) + 1.0, 0.0, 1.0) if i < i1 - 1 else 0.3
				var w0: float = float(c.w[i])
				var w1: float = float(c.w[i + 1]) * tip
				if lay == 0:
					w0 += 3.0
					w1 += 3.0 * tip
				elif lay == 2:
					if _h(int(c.sd) + 9, i) % 3 != 0:
						continue
					w0 = 1.0
					w1 = 1.0
				w.tb_quad(p0 + nv * w0, p1 + nv * w1, p1 - nv * w1, p0 - nv * w0, [Color(V_EDGE, 0.95), V_DEEP, V_MID][lay])
		if h < float(n):   # 走在最前头的那点亮
			var q: Vector2 = c.p[mini(int(h), n - 1)].lerp(c.p[mini(int(h) + 1, n)], h - floorf(h))
			for s in [[7.0, V_MID], [4.0, Color(1.2, 1.15, 1.3)]]:
				w.tb_quad(q + Vector2(0, -s[0]), q + Vector2(s[0] * 1.6, 0), q + Vector2(0, s[0]), q + Vector2(-s[0] * 1.6, 0), s[1])
	w.tb_flush()


## ---- 倒下：球沉下去，罩上一圈圈往里收的黑环，正中一道发紫光的缝；复起前黑环收掉
func _void_disc(w, e: Dictionary, now: float) -> void:
	var u: float = now - down_t
	var left: float = Bal.v("boss/pair_race", 8.0) - float(e.get("coma_t", 0.0))
	var k: float = _ease((u - 0.25) / 0.4) * _ease(left / 0.35)
	if u < 0.25:
		return
	if k >= 1.0:
		_mid("rings", posmod(-int(now * 5.0), 4), down_c, Color.WHITE)
	elif k > 0.04:   # 收完只剩那道缝，球从缝里回来
		w.tb_circle(down_c, 60.0 * k, Color8(6, 4, 14), 1.0, 24)
		w.tb_circle(down_c, 54.0 * k, Color8(12, 9, 24), 1.0, 24)
		for i in 3:
			w.tb_ring(down_c, 54.0 * k * float(i + 1) / 3.5, 4.0, Color8(36, 26, 62), 24)
		w.tb_flush()
	if u > 0.6:
		var s: int = clampi(int((u - 0.6) / 0.14), 0, 2)
		_mid("slit", 3 if left < 0.3 else s, down_c, glow)
		if s == 2 and left > 0.3:
			_mid("eye", 1 if fmod(now, 1.4) > 0.12 else 0, down_c, glow)


## ---- 苗圃（国度 nursery）：外形、张开、合拢、绕开设施都照 mech_fx 那套（判定 × 1.2），换掉里面的颜色，加光丝和边上飘的无根花。
## 长定了以后形状不变，三角形存在苗圃自己身上，不每帧重切
func nursery(fx, cv, w, k: Dictionary, now: float, gy: float) -> void:
	_load()
	if not k.has("fx_rs") or (k.fx_rs as Array).size() != 48:
		fx._void_shape(k)
	var age: float = now - float(k.born)
	var open: float = _ease((age - 0.05) / 0.5)
	var left: float = float(k.born) + float(k.life) - now if float(k.life) > 0.0 else INF
	open *= clampf(left / 0.6, 0.0, 1.0)
	if open <= 0.02:
		return
	var devs: Array = []
	for it in fx.cres_list.values():
		if not it[0].dead:
			devs.append_array(it[0].get("devs", []))
	var c: Vector2 = k.pos
	var R: float = float(k.r) * fx.VIS_K * open
	var key := [c, R, devs.size()]
	if k.get("cr_key") != key:
		k["cr_key"] = key
		var outer: PackedVector2Array = fx._void_pts(k, open, gy, devs, fx.VIS_K)
		k["cr_out"] = outer
		k["cr_tri"] = _join(_bake(fx, outer, c, R, gy, int(k.fx_sd)))
	_put(w, k.cr_tri)
	_threads(w, k.cr_out, c, R, gy, int(k.fx_sd), now)
	w.tb_flush()
	for d in devs:
		if c.distance_to(d.pos) < fx.DEV_SAFE * 0.9:
			fx._void_island(w, d.pos, open, gy, clampf(float(k.r) * open * 0.62, 18.0, fx.DEV_SAFE * 0.6))
	# 边上飘 3–5 朵
	var n: int = 3 if R < 80.0 else (4 if R < 130.0 else 5)
	var i0: int = int(k.fx_sd) % 48
	var ps: Array = []
	for i in n:
		var h: int = _h(int(k.fx_sd) + 31, i)
		ps.append([(k.cr_out as PackedVector2Array)[(i0 + i * 48 / n + h % 5) % 48].lerp(c, 0.06 + 0.02 * float(h % 6)), h])
	ps.sort_custom(func(a, b): return a[0].y < b[0].y)
	for q in ps:
		var fr: int = clampi(int((age - 0.25 - float(q[1] % 7) * 0.05) / 0.12), -1, 2 + int(q[1] / 11) % 2)
		if left < 0.5:
			fr = 4 if left > 0.25 else 5
		if fr >= 0:
			_flower(q[0], fr, int(q[1] / 7) % 2, q[1], now, _lit(q[0]), false)


## 裂隙留下的苗圃带：同一套颜色，长条
func strip(fx, w, k: Dictionary, now: float) -> void:
	var a: Vector2 = k.pos
	var L: float = a.distance_to(k.b)
	var age: float = now - float(k.born)
	var open: float = _ease((age - 0.15) / 0.35) * clampf((float(k.born) + float(k.life) - now) / 0.6, 0.0, 1.0)
	if L < 2.0 or open <= 0.02:
		k.erase("cr_rim")
		return
	if k.get("cr_key") != open:
		k["cr_key"] = open
		var d: Vector2 = ((k.b as Vector2) - a) / L
		var sd: int = _h(int(a.x), int(a.y)) % 9973
		var hw: float = float(k.r) * fx.VIS_K * open
		var outer: PackedVector2Array = fx._strip_poly(a, d, L, hw, sd)
		var rim := []
		_tri(rim, outer, NEB[0])
		k["cr_rim"] = _join(rim)
		var o := []
		var inn: PackedVector2Array = fx._strip_poly(a, d, L, maxf(1.0, hw - 3.0), sd)
		_tri(o, inn, NEB[1])
		_clip(o, inn, fx._shift(inn, Vector2(0, 5)), NEB[2])
		var nv: Vector2 = d.orthogonal()
		for i in int(L / 26.0):   # 云块和星点，散着，不连成一条
			var h: int = _h(sd + 3, i)
			var q: Vector2 = a + d * (26.0 * (float(i) + 0.3 + 0.4 * float(h % 10) / 10.0)) + nv * (float(h / 11 % 100) / 50.0 - 1.0) * hw * 0.5
			var e2 := Vector2(6.0 + float(h % 9), 3.0 + float(h / 3 % 4)) * minf(1.0, hw / 14.0)
			_clip(o, inn, PackedVector2Array([q + d * e2.x, q + nv * e2.y, q - d * e2.x, q - nv * e2.y]), NEB[3 + h % 2])
			if h % 2:
				q = ((q + d * 9.0 - nv * 4.0) / PX).floor() * PX
				o.append([PackedVector2Array([q, q + Vector2(2, 0), q + Vector2(2, 2), q, q + Vector2(2, 2), q + Vector2(0, 2)]), Color.WHITE])
		k["cr_tri"] = _join(o)
	if strip_t != now:   # 先把几段的边一起画完，接头处才连成一条
		strip_t = now
		for k2 in g.mech("kingdom").list:
			if k2.has("cr_rim"):
				_put(w, k2.cr_rim)
	_put(w, k.cr_tri)


func _tri(o: Array, p: PackedVector2Array, col: Color) -> void:
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(p)
	if idx.is_empty():
		return
	var q := PackedVector2Array()
	q.resize(idx.size())
	for i in idx.size():
		q[i] = p[idx[i]]
	o.append([q, col])


## o = _join 出来的 [三角形, 逐点颜色]
func _put(w, o: Array) -> void:
	if not o.is_empty():
		w.tb_raw(o[0], o[1])


## 一块里的几十件（底、云、星点、雪唇）按先后并成一份：长定以后每帧只交一次，不再一颗星星一次（docs/50 §54.23）
func _join(o: Array) -> Array:
	var p := PackedVector2Array()
	var c := PackedColorArray()
	for q in o:
		p.append_array(q[0])
		var f := PackedColorArray()
		f.resize((q[0] as PackedVector2Array).size())
		f.fill(q[1])
		c.append_array(f)
	return [p, c]


func _clip(o: Array, a: PackedVector2Array, b: PackedVector2Array, col: Color) -> Array:
	var res: Array = Geometry2D.intersect_polygons(a, b)
	for p in res:
		if p.size() >= 3:
			_tri(o, p, col)
	return res


## 一块苗圃从外到里：冷影、暗边、洞壁、底色、几团亮云、星点、北边的雪唇
func _bake(fx, outer: PackedVector2Array, c: Vector2, R: float, gy: float, sd: int) -> Array:
	var o := []
	if outer.size() < 3:
		return o
	var D: float = clampf(R * 0.14, 4.0, 14.0)
	_tri(o, fx._shift(outer, Vector2(2, 4)), Color(fx.A1_BACK, 0.5))
	_tri(o, outer, NEB[0])
	_clip(o, outer, fx._shift(outer, Vector2(0, D * 0.5)), NEB[1])
	var sc: Vector2 = c + Vector2(0, D * 0.6)
	var skies: Array = _clip(o, fx._shrink(outer, c, 1.0 - 2.5 / maxf(R, 8.0)), fx._shift(outer, Vector2(0, D)), NEB[2])
	if skies.is_empty():
		return o
	var sky: PackedVector2Array = skies[0]
	for i in (4 if R > 70.0 else 2):   # 云：深、亮、粉、亮
		var h: int = _h(sd + 17, i)
		var a: float = TAU * float(i) / 4.0 + float(h % 100) / 60.0
		var q: Vector2 = sc + Vector2(cos(a), sin(a) * gy) * R * 0.38
		var p := PackedVector2Array()
		for j in 14:
			var b: float = TAU * float(j) / 14.0
			var rr: float = R * (0.34 + 0.07 * float(h / 7 % 3)) * (0.78 + 0.34 * float(_h(h, j) % 100) / 100.0)
			p.append(q + Vector2(cos(b) * 1.25, sin(b) * gy) * rr)
		_clip(o, sky, p, NEB[[5, 3, 4, 3][i]])
		if i % 2 == 1:
			_clip(o, sky, fx._shrink(p, q, 0.52), Color8(232, 224, 255))
	for i in int(clampf(R * R / 260.0, 6.0, 60.0)):   # 星点：白的、粉的，靠边多
		var h: int = _h(sd + 77, i)
		var a: float = TAU * float(h % 997) / 997.0
		var q: Vector2 = sc + Vector2(cos(a), sin(a) * gy) * R * sqrt(float(h / 997 % 100) / 100.0)
		if not Geometry2D.is_point_in_polygon(q, sky):
			continue
		var s: float = 4.0 if h % 5 == 0 else 2.0
		q = (q / PX).floor() * PX
		o.append([PackedVector2Array([q, q + Vector2(s, 0), q + Vector2(s, s), q, q + Vector2(s, s), q + Vector2(0, s)]), Color(1, 1, 1) if h % 3 else Color8(255, 150, 206)])
	var n: int = outer.size()
	for i in n:
		var p0: Vector2 = outer[i]
		var p1: Vector2 = outer[(i + 1) % n]
		if maxf(p0.y, p1.y) < c.y + R * 0.1 * gy:
			var up := Vector2(0, -5)
			o.append([PackedVector2Array([p0 + up, p1 + up, p1, p0 + up, p1, p0]), fx.A1_LIT])
	return o


## 无之花碎掉以后露出来的洞：就是那一瓣花的形状，边是撕开的；颜色同苗圃。v = mech_fx.cvoids 的一条 [花心, 朝向, 半角, 长, 出生 t, 种子]
func petal_hole(fx, w, v: Array, open: float, now: float) -> void:
	var sd: int = v[5]
	var o: float = ceilf(open * 8.0) / 8.0   # 张开分八档，长定以后不重切
	var mc: Vector2 = (v[0] as Vector2) + Vector2.from_angle(float(v[1])) * float(v[3]) * 0.52
	var R: float = float(v[3]) * 0.3
	if holes.size() > 12:
		holes.clear()
	if not holes.has(sd) or float(holes[sd][0]) != o:
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for i in 25:
			var f: float = float(i) / 24.0
			var nv: Vector2 = Vector2.from_angle(float(v[1])).orthogonal()
			var j0: float = float(_h(sd, i) % 100) / 100.0 * 13.0 - 5.0
			var j1: float = float(_h(sd + 7, i) % 100) / 100.0 * 13.0 - 5.0
			var tp: float = minf(1.0, minf(f, 1.0 - f) * 8.0)
			a.append(_petal_side(v[0], v[1], v[2], v[3], 1.0, f, o) + nv * j0 * tp * o)
			if i < 24:   # 瓣尖两边是同一点
				b.append(_petal_side(v[0], v[1], v[2], v[3], 1.0, f, -o) - nv * j1 * tp * o)
		b.reverse()
		a.append_array(b)
		holes[sd] = [o, a, _join(_bake(fx, a, mc, R, 1.0, sd))]
	_put(w, holes[sd][2])
	if o >= 1.0:
		_threads(w, holes[sd][1], mc, R, 1.0, sd, now)
	w.tb_flush()


## ---- 裂隙：从它脚下劈到队长那头的一条折线。几段连成一条带子描边（两道叠着的地方并成一片），里面一道口子从它那头往外裂；到点整条撕开
func _along(p: PackedVector2Array, st: float) -> PackedVector2Array:   # 折线每 st 取一点，拐角留着
	var q := PackedVector2Array([p[0]])
	for i in p.size() - 1:
		var n: int = maxi(1, roundi(p[i].distance_to(p[i + 1]) / st))
		for z in n:
			q.append(p[i].lerp(p[i + 1], float(z + 1) / float(n)))
	return q


## 沿一串点的一道撕口：f0–f1 = 画哪一截；两头收尖，两边毛的；lays = [[宽的倍数, 颜色]…]；off = 毛边从第几格数起（让移动的撕口毛边留在地上不跟着跑）
func _rag(w, q: PackedVector2Array, f0: float, f1: float, hw: float, sd: int, lays: Array, off := 0) -> void:
	var n: int = q.size() - 1
	if n < 1 or f1 - f0 < 0.001:
		return
	for lay in lays:
		var pa := Vector2.ZERO
		var pb := Vector2.ZERO
		var i0: int = int(f0 * n)
		var i1: int = mini(ceili(f1 * n), n)
		for i in range(i0, i1 + 1):
			var x: float = clampf(float(i), f0 * n, f1 * n)
			var z: int = mini(int(x), n - 1)
			var c: Vector2 = q[z].lerp(q[z + 1], x - float(z))
			var nv: Vector2 = (q[mini(i + 1, n)] - q[maxi(i - 1, 0)]).normalized().orthogonal()
			var h: float = hw * float(lay[0]) * minf(1.0, minf(x - f0 * n, f1 * n - x) / 3.0 + 0.1)
			var a: Vector2 = c + nv * h * (0.62 + float(_h(sd, i + off) % 50) / 100.0)
			var b: Vector2 = c - nv * h * (0.62 + float(_h(sd + 9, i + off) % 50) / 100.0)
			if i > i0:
				w.tb_quad(pa, a, b, pb, lay[1])
			pa = a
			pb = b


## 把同一刻亮起的几段「裂隙」线按首尾相接连成折线
func _rift_find(o) -> void:
	var cur := {}
	var tail := Vector2.INF
	var made: Array = []
	for x in g.warns:
		if not is_same(x.owner, o) or str(x.shape) != "line" or str(x.get("mv", "")) != "裂隙" or x.has("cr_rift"):
			continue
		var d := Vector2.from_angle(float(x.ang))
		if cur.is_empty() or (x.pos as Vector2).distance_to(tail) > 14.0:
			rift_id += 1
			cur = {"id": rift_id, "p": PackedVector2Array([x.pos]), "hw": float(x.wid), "t0": g.t - float(x.t), "dur": float(x.dur), "hit": -1.0, "sd": _h(int(x.pos.x), int(x.ang * 100.0)) % 9973}
			made.append(cur)
		else:
			cur.p[cur.p.size() - 1] = x.pos   # 每段多画了 10 px 盖住拐角，中线按下一段的起点接
		tail = (x.pos as Vector2) + d * float(x.len)
		cur.p.append(tail)
		x["cr_rift"] = rift_id
		x["mark_rim"] = false   # 敌方标记的外框（world._mark_rim）一段一个矩形，叠成一串方框：不要它描，下面按连好的外形描同一种边
	var all: Array = []
	for c in made:
		var pl: Array = Geometry2D.offset_polyline(c.p, float(c.hw), Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT)
		c["fill"] = []
		for q in pl:
			var rest: Array = [q]
			for r in all:   # 已经铺过的地方不再铺第二层
				var nx: Array = []
				for z in rest:
					nx.append_array(Geometry2D.clip_polygons(z, r))
				rest = nx
			for z in rest:
				if not Geometry2D.is_polygon_clockwise(z):
					_tri(c.fill, z, Color.WHITE)
		for q in pl:
			if Geometry2D.is_polygon_clockwise(q):
				continue
			var m: PackedVector2Array = q
			var keep: Array = []
			for r in all:
				var u: Array = Geometry2D.merge_polygons(m, r).filter(func(z): return not Geometry2D.is_polygon_clockwise(z))
				if u.size() == 1:
					m = u[0]
				else:
					keep.append(r)
			keep.append(m)
			all = keep
		c["q"] = _along(c.p, 20.0)
		for i in range(1, c.q.size() - 1):
			c.q[i] += (c.q[i + 1] - c.q[i - 1]).normalized().orthogonal() * (float(_h(int(c.sd) + 21, i) % 100) / 50.0 - 1.0) * 6.0
		rifts.append(c)
	for i in made.size():
		made[i]["rim"] = all.map(func(z): return z + PackedVector2Array([z[0]])) if i == 0 else []


## 返回 true = 这条是裂隙，已经画了（同一帧里几段只画一次）
func rift(fx, w, t: Dictionary, k: float) -> bool:
	if str(t.shape) != "line" or str(t.get("mv", "")) != "裂隙":
		return false
	if not t.has("cr_rift"):
		_rift_find(t.owner)
	var fr: int = Engine.get_process_frames()
	if rift_fr == fr:
		return true
	rift_fr = fr
	var fl: bool = float(t.dur) - float(t.t) < 0.15 and int(g.t * 20.0) % 2 == 0
	fx.wpal = 6
	var ec: Color = fx._wedge(k, fl)
	fx.wpal = 0
	var live: Array = rifts.filter(func(c): return float(c.hit) < 0.0)
	for c in live:
		for q in c.fill:
			w.tb_solid(q[0], Vector2.ZERO, Color(V_EDGE, 0.14 + 0.16 * k))
	for c in live:
		_rag(w, c.q, 0.0, clampf(k * 1.35, 0.0, 1.0), float(c.hw) * (0.16 + 0.34 * k), int(c.sd), [[1.0, ec], [0.62, V_DEEP]])
	w.tb_flush()
	for c in live:
		for r in c.rim:
			_rim(w, r, k)
	return true


func _rifts(w, now: float) -> void:
	rifts = rifts.filter(func(c): return now - float(c.hit) < 0.6 if float(c.hit) >= 0.0 else now < float(c.t0) + float(c.dur) + 0.3)
	for lay in 2:   # 先画完两道的亮边再画里面：交叉的地方连成一片
		for c in rifts:
			if float(c.hit) < 0.0:
				continue
			var age: float = now - float(c.hit)
			var hw: float = float(c.hw) * (0.45 + 0.75 * clampf(age / 0.06, 0.0, 1.0) * clampf((0.6 - age) / 0.25, 0.0, 1.0))
			_rag(w, c.q, 0.0, clampf(0.25 + age / 0.09, 0.0, 1.0), hw, int(c.sd), [[1.0, Color(1.4, 1.3, 1.45)]] if age < 0.05 else [[[1.0, Color(1.0, 0.42, 0.86)]], [[0.76, Color(0.12, 0.05, 0.2)]]][lay])
			if lay == 1:
				var n: int = c.q.size()
				for i in n * 2:
					var h: int = _h(int(c.sd) + 41, i)
					var p: Vector2 = (c.q[h % n] + Vector2(float(h / 97 % 21) - 10.0, float(h / 2003 % 17) - 8.0) * hw / 26.0).snapped(Vector2(2, 2))
					var s: float = 4.0 if h % 6 == 0 else 2.0
					w.tb_quad(p, p + Vector2(s, 0), p + Vector2(s, s), p + Vector2(0, s), Color(1, 0.95, 1, 0.6 + 0.4 * sin(now * 9.0 + float(h % 31))))
	w.tb_flush()


## 白色细光丝：几条弯的，慢慢扭
func _threads(w, outer: PackedVector2Array, c: Vector2, R: float, gy: float, sd: int, now: float) -> void:
	var tb = w._tbb
	for i in (2 if R < 70.0 else 4):
		var h: int = _h(sd + 51, i)
		var a: float = float(h % 628) / 100.0
		var ca: float = cos(a)
		var sa: float = sin(a)
		var L: float = R * (0.5 + 0.2 * float(h / 7 % 3))
		var o: Vector2 = c + Vector2(cos(a * 2.3), sin(a * 2.3) * gy) * R * 0.3
		var pv := Vector2.INF
		for j in 8:
			var f: float = float(j) / 7.0 - 0.5
			var x: float = f * L * 2.0
			var y: float = sin(f * 5.0 + now * 0.7 + a) * R * 0.13 + sin(f * 11.0 - now * 0.5) * R * 0.04
			var q: Vector2 = o + Vector2(ca * x - sa * y, (sa * x + ca * y) * gy)
			if not Geometry2D.is_point_in_polygon(q, outer):
				pv = Vector2.INF
				continue
			if pv != Vector2.INF:
				tb.line_q(pv, q, Color(1, 1, 1, 0.3), 7.0)
				tb.line_q(pv, q, Color(1, 1, 1, 0.85), 2.5 if j >= 3 and j <= 5 else 2.0)
			pv = q


## 要长苗圃的地方，1.2 秒里先发白
func _whites(fx, w, now: float) -> void:
	whites = whites.filter(func(q): return now - float(q[2]) < float(q[3]) + 0.35)
	for q in whites:
		var u: float = (now - float(q[2])) / float(q[3])
		var c: Vector2 = q[0]
		var rs: Array = fx._organic_rs(_h(int(c.x), int(c.y)) % 9973, 24)
		var al: float = clampf(u * 1.3, 0.0, 1.0) * clampf((1.3 - u) / 0.25, 0.0, 1.0)
		for lay in 2:
			var p := PackedVector2Array()
			for i in 24:
				var a: float = TAU * float(i) / 24.0
				p.append(c + Vector2(cos(a), sin(a) * g.combat.GROUND_Y) * float(q[1]) * float(rs[i]) * (0.5 + 0.55 * _ease(u)) * (1.0 - 0.4 * lay))
			w.tb_polygon(p, Color(V_LIT, 0.55 * al) if lay == 0 else Color(1, 1, 1, 0.75 * al))


## ---- 播种：圈里先冒一朵合着的无根花，落地那一下花开、地塌
func _blooms(now: float) -> void:
	blooms = blooms.filter(func(q): return _due(q, now, 0.7))
	for q in blooms:
		var sd: int = _h(int(q.p.x), int(q.p.y))
		if q.t >= 0.0 and not q.has("go"):   # 花开地塌：崩一圈小块
			q["go"] = true
			_clod(q.p, 6, Vector2.ZERO, 190.0, 200.0)
			hit.light(q.p, 78.0, GLARE, 0.28)
		var fr := 0
		if q.t < 0.0:
			var k: float = float(q.w.t) / maxf(0.01, float(q.w.dur))
			if k < 0.12:
				continue
			fr = 0 if k < 0.55 else 1
		else:
			fr = 2 if now - q.t < 0.07 else 3
		_flower(q.p, fr, q.v, sd, now, _lit(q.p) if q.t < 0.0 or now - q.t > 0.1 else glow)


## ---- 花圃蔓生：要往外长的那条边上先开一排，花开到哪塌到哪
func _row_new(e: Dictionary, w: Dictionary) -> void:
	var km = g.mech("kingdom")
	if km == null:
		return
	for k in km.list:
		if k.kind != "nursery" or int(k.owner_id) != int(e.id) or k.has("b") or k.pos.distance_to(e.pos) >= 480.0:
			continue
		var a: float = (k.pos - e.pos).angle()
		if absf(angle_difference(a, float(w.ang))) < PI / 4.0:
			swells.append({"k": k, "r1": minf(150.0, float(k.r) + 60.0), "t0": g.t, "e": g.t + float(w.dur)})
			for i in 7:   # 从朝着它的那一头起，两边往后传
				rows.append({"k": k, "a": a + PI + (float(i) - 3.0) * TAU / 7.0, "r": minf(150.0, float(k.r) + 60.0), "t0": g.t + 0.1 * absf(float(i) - 3.0), "e": g.t + float(w.dur), "v": (i + int(k.r)) % 2})


## 要被吃掉的那圈地先发白，从现在的洞边一路漫到新的边（和落地后「地先发白再塌」同一个说法）；洞长到哪，白的就被盖到哪
func _swells(fx, w, now: float) -> void:
	swells = swells.filter(func(q): return now < float(q.e) + 0.8)
	var devs: Array = []
	for it in fx.cres_list.values():
		if not it[0].dead:
			devs.append_array(it[0].get("devs", []))
	for q in swells:
		if not q.k.has("fx_rs") or (q.k.fx_rs as Array).size() != 48:
			continue
		var u: float = _ease((now - float(q.t0)) / maxf(0.1, float(q.e) - float(q.t0)) / 0.8)
		var r0: float = float(q.k.r)
		if now >= float(q.e) and not q.has("go"):
			q["go"] = true
			_shake(1.5)
			for i in 12:
				var d := Vector2.from_angle(TAU * float(i) / 12.0)
				_clod(q.k.pos + d * Vector2(1, g.combat.GROUND_Y) * r0 * fx.VIS_K, 1, d, 180.0)
		var a: PackedVector2Array = fx._void_pts(q.k, 1.0, g.combat.GROUND_Y, devs, fx.VIS_K)   # 只白洞边到新边那一圈，不盖住现在的花圃和花
		for lay in 2:
			var b: PackedVector2Array = fx._void_pts(q.k, lerpf(r0, float(q.r1), u * (1.0 - 0.35 * lay)) / maxf(1.0, r0), g.combat.GROUND_Y, devs, fx.VIS_K)
			for i in mini(a.size(), b.size()):
				var j: int = (i + 1) % mini(a.size(), b.size())
				w.tb_quad(a[i], b[i], b[j], a[j], Color(V_LIT, 0.55) if lay == 0 else Color(1, 1, 1, 0.55))


func _rows(fx, w, e: Dictionary, now: float) -> void:
	rows = rows.filter(func(q): return now < float(q.e) + 1.3)
	for q in rows:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var c: Vector2 = q.k.pos
		var d := Vector2(cos(q.a), sin(q.a) * g.combat.GROUND_Y)
		var p: Vector2 = c + d * float(q.r) * fx.VIS_K * 0.92
		if now < float(q.e) + 0.8:   # 从现在的边到花底下，地上先裂一道
			var p0: Vector2 = c + d * float(q.k.r) * fx.VIS_K * 0.9
			w.tb_line(p0, p0.lerp(p, clampf(u / 0.5, 0.0, 1.0)), Color(V_EDGE, 0.8), 4.0)
	w.tb_flush()
	for q in rows:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var left: float = float(q.e) + 1.3 - now
		var fr: int = mini(int(u / 0.16), 1) if now < float(q.e) else mini(2 + int((now - float(q.e)) / 0.2), 3)
		if left < 0.3:
			fr = 4 if left > 0.15 else 5
		var p: Vector2 = q.k.pos + Vector2(cos(q.a), sin(q.a) * g.combat.GROUND_Y) * float(q.r) * fx.VIS_K * 0.92
		_flower(p, fr, q.v, int(q.a * 100.0) + 300, now, _lit(p))


## ---- 回荡：场景里那座圆环。两道灰白石沿夹着一条沟，一圈圈往外推，沟里是星空；第二道（回声）暗一档。画在真正打人的那一圈上：半径 fr、宽 60
## 判定是整圈（没有缺口），石沿也画成连着的一整圈：石缝只刻在石面上，不断开、不缺截，不让人以为有空隙能钻
func _hoop(w, c: Vector2, ds: PackedVector2Array, up: PackedFloat32Array, vis: PackedInt32Array, r0: float, r1: float, dy: float, col: Color) -> void:
	var p := PackedVector2Array()
	p.resize(vis.size() * 6)
	var i := 0
	var last := -2
	var a0 := Vector2.ZERO
	var b0 := Vector2.ZERO
	for j in vis:   # 相邻两截共用的那两点只算一次，整圈一次交出去
		if j != last + 1:
			var o0 := c + Vector2(0, dy + up[j])
			a0 = o0 + ds[j] * r0
			b0 = o0 + ds[j] * r1
		var o1 := c + Vector2(0, dy + up[j + 1])
		var a1 := o1 + ds[j + 1] * r0
		var b1 := o1 + ds[j + 1] * r1
		p[i] = a0
		p[i + 1] = a1
		p[i + 2] = b1
		p[i + 3] = a0
		p[i + 4] = b1
		p[i + 5] = b0
		i += 6
		a0 = a1
		b0 = b1
		last = j
	w.tb_solid(p, Vector2.ZERO, col)


## 整圈 ns 截的方向（首尾同一个），按截数留着
static var _dirs := {}

static func _dir_ring(ns: int) -> PackedVector2Array:
	var had = _dirs.get(ns)
	if had != null:
		return had
	var ds := PackedVector2Array()
	for j in ns + 1:
		ds.append(Vector2.from_angle(TAU * float(j % ns) / float(ns)))
	_dirs[ns] = ds
	return ds


## 一圈里钉死在角度上的星星和石缝（只跟种子有关）：星 = [方向, 离环心几成, 边长, 颜色]；
## 石缝 = 里 / 外两条石沿各四档（10 / 20 / 40 / 80 道），每道 [角度, 方向, 切向, 外头偏几格, 倒角宽, 磕没磕角]
func _ring_marks(sd: int) -> Array:
	var st: Array = []
	for j in 96:
		var h: int = _h(sd, j * 7)
		st.append([Vector2.from_angle(TAU * (float(j) + float(h % 50) / 100.0) / 96.0), (float(h / 31 % 100) / 100.0 - 0.5) * 34.0, 4.0 if h % 5 == 0 else 2.0, Color(1, 1, 1, 0.9) if h % 3 else V_MID])
	var sm: Array = []
	for z in [8, 3]:
		var tiers: Array = []
		for n in [10, 20, 40, 80]:
			var l: Array = []
			for j in n:
				if n > 10 and j % 2 == 0:
					continue
				var h: int = _h(sd + int(z), j * (80 / int(n)) + 11)
				var a: float = TAU * (float(j) + (float(h % 100) / 100.0 - 0.5) * 0.3) / float(n)
				var d := Vector2.from_angle(a)
				l.append([a, d, d.orthogonal(), float(h / 100 % 5) - 2.0, 3.0 + float(h / 500 % 4), h / 7 % 3 == 0])
			tiers.append(l)
		sm.append(tiers)
	return [sd, st, sm]


func rings(fx, w, e: Dictionary, now: float) -> void:
	_load()
	var act: Array = e.get("bands", [])
	for b in act:
		if not b.has("cr_end"):
			b["cr_end"] = INF
			hoops.append(b)
	for b in hoops:
		if b.cr_end == INF and not act.any(func(x): return is_same(x, b)):
			b.cr_end = now
	hoops = hoops.filter(func(b): return now < float(b.cr_end) + 0.3 and now >= float(b.t0) - 1.0)
	for b in hoops:
		var u: float = now - float(b.t0)
		if u < -0.3:
			continue
		var fr: float = 60.0 + maxf(u, 0.0) * 150.0
		if u >= 0.0 and not b.has("cr_go"):   # 石环从地里顶出来那一下
			b["cr_go"] = true
			_shake(2.0)
			_clod(b.c, 16, Vector2.ZERO, 300.0, 280.0)
			hit.light(b.c, 220.0, GLARE, 0.4)
			hit.splat(b.c, 120.0, now, _h(int(b.c.x), int(b.c.y)) % 997, SPLAT, 1.3, 26)
		if u >= 0.0 and b.cr_end == INF and g.vrng.randf() < 0.5:   # 推着走，前沿一路崩雪
			var ra: float = g.vrng.randf() * TAU
			_clod((b.c as Vector2) + Vector2.from_angle(ra) * (fr + 32.0), 2, Vector2.from_angle(ra), 130.0, 180.0)
		var echo: bool = int(b.get("sn", 36)) == 30
		var c: Vector2 = b.c
		var up: float = clampf((u + 0.3) / 0.3, 0.0, 1.0) * clampf(1.0 - (now - float(b.cr_end)) / 0.3, 0.0, 1.0)
		var sd: int = _h(int(c.x), int(c.y)) % 997
		var vr: Rect2 = w.view_rect(60.0)
		var lit: Array = [Color8(214, 216, 230), Color8(146, 146, 168), Color8(74, 70, 96)]   # 石头：受光、身、背光
		if echo:
			lit = [Color8(150, 144, 178), Color8(98, 92, 126), Color8(52, 46, 76)]
		var ns: int = clampi(int(TAU * fr / 20.0), 24, 180)
		var ds: PackedVector2Array = _dir_ring(ns)
		var flat := PackedFloat32Array()
		flat.resize(ns + 1)
		var lift := PackedFloat32Array()   # 石沿离地多高：一道浪沿着环跑，相邻两截共用端点，不会错开
		lift.resize(ns + 1)
		var vis := PackedInt32Array()
		for j in ns:
			if vr.has_point(c + ds[j] * (fr + 34.0)) or vr.has_point(c + ds[j + 1] * (fr - 34.0)):
				vis.append(j)
				if lift[j] == 0.0:   # 画不到的那些截不用算；前一截算过的端点接着用
					lift[j] = -(4.0 + 2.0 * sin(TAU * float(j) / float(ns) * 6.0 - now * 9.0 + float(sd))) * up
				lift[j + 1] = -(4.0 + 2.0 * sin(TAU * float((j + 1) % ns) / float(ns) * 6.0 - now * 9.0 + float(sd))) * up
		_hoop(w, c, ds, flat, vis, fr - 28.0 * up, fr + 28.0 * up, 0.0, Color8(24, 15, 48) if echo else Color8(36, 24, 74))   # 沟：暗紫的星空，中间亮一道云
		_hoop(w, c, ds, flat, vis, fr - 9.0 * up, fr + 9.0 * up, 0.0, Color8(42, 28, 82) if echo else Color8(70, 46, 128))
		var sn: int = 4 if fr < 150.0 else (2 if fr < 300.0 else 1)   # 星星和石缝都钉在固定的角度上，环变大只往中间添，不跳
		var mk: Array = b.get("cr_mk", [])
		if mk.is_empty() or int(mk[0]) != sd:
			mk = _ring_marks(sd)
			b["cr_mk"] = mk
		for j in range(0, 96, sn):
			var x: Array = mk[1][j]
			var q: Vector2 = c + (x[0] as Vector2) * (fr + float(x[1]) * up)
			if vr.has_point(q):
				var s: float = x[2]
				w.tb_quad(q, q + Vector2(s, 0), q + Vector2(s, s), q + Vector2(0, s), x[3])
		for sgn in [-1.0, 1.0]:
			var r0: float = fr + sgn * 20.0 * up
			var r1: float = fr + sgn * 33.0 * up
			_hoop(w, c, ds, lift, vis, r0, r1, 7.0, Color8(18, 12, 34))
			_hoop(w, c, ds, lift, vis, r0 - sgn * 2.0 * up, r1 + sgn * 2.0 * up, 0.0, Color8(18, 12, 34))
			_hoop(w, c, ds, lift, vis, r0, r1, 4.0, lit[2])
			_hoop(w, c, ds, lift, vis, r0, r1, 0.0, lit[1])
			_hoop(w, c, ds, lift, vis, lerpf(r0, r1, 0.22), lerpf(r0, r1, 0.66), -2.0, lit[0])   # 受光面偏上
			var n: int = 10
			var tier := -1
			while n <= 80:   # 石缝：10 道起，环大了在中间添新的，从里往外刻开
				var gap: float = TAU * fr / float(n)
				if n > 10 and gap < 34.0:
					break
				tier += 1
				var grow: float = 1.0 if n == 10 else clampf((gap - 34.0) / 14.0, 0.0, 1.0)
				for x in mk[2][1 if sgn > 0.0 else 0][tier]:
					var d: Vector2 = x[1]
					var o: Vector2 = c + Vector2(0, -(4.0 + 2.0 * sin(float(x[0]) * 6.0 - now * 9.0 + float(sd))) * up)
					if vr.has_point(o + d * r0):
						var tv: Vector2 = x[2]
						var x0: Vector2 = o + d * r0
						var x1: Vector2 = o + d * lerpf(r0, r1, grow) + tv * float(x[3])
						var bv: float = x[4]   # 缝两边倒角：受光面到这里收住，一块一块分得清，石头本身不断
						w.tb_quad(x0 - tv * bv, x0 + tv * bv, x1 + tv * bv, x1 - tv * bv, lit[1])
						w.tb_quad(x0 - tv * 1.5, x0 + tv * 1.5, x1 + tv * 1.5, x1 - tv * 1.5, lit[2])
						if grow >= 1.0 and x[5]:   # 有的石头磕掉一角（只是凹下去一块）
							var o2: Vector2 = x1 + tv * bv
							w.tb_quad(o2, o2 + tv * 7.0, o2 + tv * 5.0 - d * sgn * 5.0, o2 - d * sgn * 4.0, lit[2])
				n *= 2
		w.tb_flush()


## ---- 无之花：一片扇形是一瓣巨大的无根花瓣，从花心长出去；到点枯黑碎掉，露出洞
func _petal_side(c: Vector2, ang: float, half: float, r: float, k: float, s: float, shr: float) -> Vector2:
	var L: float = r * k
	var f: float = lerpf(0.06, 1.0, s)
	var tn: float = tan(minf(half, 0.8)) * L
	var hw: float = minf(tn * f * 0.96, tn * 0.5 * pow(maxf(0.0, sin(PI * pow(f, 1.25))), 1.3 if f > 0.574 else 0.9))   # 根细、中间鼓、尖往里收
	return c + Vector2.from_angle(ang) * L * f + Vector2.from_angle(ang).orthogonal() * hw * shr


func _petal_poly(c: Vector2, ang: float, half: float, r: float, k: float, lo: float, hi: float, s0 := 0.0, s1 := 1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 19:
		p.append(_petal_side(c, ang, half, r, k, lerpf(s0, s1, float(i) / 18.0), hi))
	for i in range(18, -1, -1):
		var q: Vector2 = _petal_side(c, ang, half, r, k, lerpf(s0, s1, float(i) / 18.0), lo)
		if q.distance_squared_to(p[i]) > 0.25:   # 瓣尖两边碰到一点：重合的点留着会三角化失败，整瓣不画
			p.append(q)
	return p


## 敌方标记的外缘（同 world._mark_rim 的颜色和粗细），外形由这里给
func _rim(w, p: PackedVector2Array, k: float) -> void:
	var dc: Color = g.optical.col_danger if g.optical_on else Color(1.0, 0.15, 0.4)
	var a: float = 0.5 + 0.4 * k
	g.wcv.draw_polyline(p, Color(w.WARN_EDGE.r, w.WARN_EDGE.g, w.WARN_EDGE.b, 0.7 * a), 6.0)
	g.wcv.draw_polyline(p, Color(lerpf(dc.r, 1.0, 0.55), lerpf(dc.g, 1.0, 0.55), lerpf(dc.b, 1.0, 0.55), a), 2.0)


## 这一瓣是品红还是紫：预警和碎掉时同一种
static func _petal_v(c: Vector2, ang: float) -> int:
	return _h(int(c.x) + roundi(ang * 40.0), 13) % 2


func _petal(w, t: Dictionary, k: float, sd: int) -> void:
	var c: Vector2 = t.pos
	var ang: float = float(t.ang)
	var half: float = float(t.half)
	var r: float = float(t.r)
	var u: float = _ease(k / 0.6)
	if u < 0.05:
		return
	var P: Array = PETAL[_petal_v(c, ang)]
	w.tb_polygon(_petal_poly(c, ang, half, r, u, -1.0, 1.0), P[0])
	w.tb_polygon(_petal_poly(c, ang, half, r, u, -0.93, 0.93, 0.02, 0.985), P[3])
	w.tb_polygon(_petal_poly(c, ang, half, r, u, 0.42, 0.93, 0.02, 0.97), P[2])
	w.tb_polygon(_petal_poly(c, ang, half, r, u, 0.7, 0.93, 0.05, 0.9), P[1])
	w.tb_polygon(_petal_poly(c, ang, half, r, u, -0.93, -0.72, 0.1, 0.95), P[4])
	for s in [-0.5, 0.0, 0.5]:   # 花脉：从花心往外发蓝白光
		for i in 9:
			var f: float = float(i) / 9.0 * (0.86 if s == 0.0 else 0.66)
			w.tb_line(_petal_side(c, ang, half, r, u, f, s), _petal_side(c, ang, half, r, u, f + 0.09, s), Color(P[5], 0.95 - f * 0.7), 4.0 - 2.0 * f)
	w.tb_polygon(_petal_poly(c, ang, half, r, u, -0.6, 0.6, 0.0, 0.16), Color(P[5], 0.7))


func _wilts(w, now: float) -> void:
	petals = petals.filter(func(q): return now - float(q[4]) < 0.5)
	for q in petals:
		var u: float = (now - float(q[4])) / 0.5
		var pv: Array = PETAL[_petal_v(q[0], q[1])]
		if u < 0.12:   # 打中的两帧：整瓣亮起来，只有中间一道是白的
			for lay in [[1.0, V_MID], [0.84, V_LIT], [0.4, Color(1.3, 1.22, 1.35)]]:
				w.tb_polygon(_petal_poly(q[0], q[1], q[2], q[3], 1.0, -lay[0], lay[0]), lay[1])
			continue
		var p := []
		for i in 12:
			for s in 5:   # 裂口歪着走，边上的点不动
				var h: int = _h(int(q[5]) + i, s)
				var f: float = (float(i) + (float(h % 100) / 100.0 - 0.5) * (0.8 if i > 0 and i < 11 else 0.0)) / 11.0
				p.append(_petal_side(q[0], q[1], q[2], q[3], 1.0, f, [-0.97, -0.5, 0.0, 0.5, 0.97][s] + (float(h / 100 % 100) / 100.0 - 0.5) * (0.3 if s in [1, 2, 3] else 0.0)))
		for i in 11:   # 从瓣尖往里枯、往里碎
			var ui: float = u * 2.0 - 1.0 + float(i) / 11.0
			for s in 4:
				var a: int = i * 5 + s
				for t in 2:
					var h: int = _h(int(q[5]) + a, 50 + t)
					var tri := PackedVector2Array([p[a], p[a + 1], p[a + 5]] if t == 0 else [p[a + 1], p[a + 6], p[a + 5]])
					var o: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
					var m: float = clampf(ui * (0.8 + 0.5 * float(h % 10) / 10.0), 0.0, 1.0)
					if m > 0.95 or absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) < 8.0:
						continue
					var xf := Transform2D((float(h / 10 % 9) - 4.0) * 0.3 * m, Vector2.ONE * (1.0 - m * m), 0.0, o + Vector2(float(h / 90 % 21) - 10.0, 34.0 * m) * m) * Transform2D(0.0, -o)
					w.tb_poly(xf * tri, DEAD[h % 2] if ui > -0.1 else (DEAD[2] if ui > -0.4 else pv[1 + h % 2]))
	w.tb_flush()


## ---- 空洞之眼：每块苗圃里裂开一道竖缝，越睁越大，睁满那一下爆开
func _eyes(w, now: float) -> void:
	eyes = eyes.filter(func(q): return _due(q, now, 0.3))
	for q in eyes:
		if q.safe:
			continue
		var c: Vector2 = q.p + Vector2(0, -14)
		if q.t < 0.0:
			_mid("gape", clampi(int(float(q.w.t) / maxf(0.01, float(q.w.dur)) * 7.0), 0, 6), c, glow)
			continue
		var u: float = (now - float(q.t)) / 0.3
		if not q.has("go"):
			q["go"] = true
			_clod(q.p, 16, Vector2.ZERO, 320.0, 300.0)
			hit.light(q.p, 190.0, GLARE, 0.38)
			hit.splat(q.p, 100.0, now, _h(int(q.p.x), int(q.p.y)) % 997, SPLAT, 1.2, 22)
			_shake(3.0)
			if now != boom_t:   # 这招不走预警结算，那边没有声
				boom_t = now
				Sfx.play("boom", -4.0, 0.8, 0.0)
		var sh: float = now - float(q.t)   # 眼睑合死：一道亮缝上下拉长一闪，再一格格收掉
		if sh < 0.13:
			var hh: float = lerpf(150.0, 96.0, sh / 0.13)
			var ww: float = 11.0 * (1.0 - sh / 0.13) + 2.0
			w.tb_poly(PackedVector2Array([c + Vector2(0, -hh), c + Vector2(ww + 5.0, 0), c + Vector2(0, hh), c + Vector2(-ww - 5.0, 0)]), V_MID)
			w.tb_poly(PackedVector2Array([c + Vector2(0, -hh + 12.0), c + Vector2(ww, 0), c + Vector2(0, hh - 12.0), c + Vector2(-ww, 0)]), Color(1.3, 1.25, 1.35))
		else:
			_mid("slit", 2 if sh < 0.19 else (1 if sh < 0.25 else 0), c, glow)
		for i in 12:   # 碎成一圈往外飞的尖片，飞到判定边
			var a: float = TAU * (float(i) + 0.3) / 12.0
			var d := Vector2(cos(a), sin(a) * g.combat.GROUND_Y)
			var p: Vector2 = q.p + d * 90.0 * _ease(u)
			var s: float = (13.0 - 9.0 * u) * (1.0 + 0.4 * float(i % 3))
			var n: Vector2 = d.normalized().orthogonal() * s * 0.32
			w.tb_poly(PackedVector2Array([p + d * s, p + n, p - d * s * 1.5, p - n]), [V_LIT, V_MID, V_EDGE][i % 3])
	w.tb_flush()


## ---- 剪枝：它把两条触须扎进脚下，从队长身后撕开的洞里甩出来，像剪子一样合拢，合死以后缩回洞里。
## 触须是贴图（canon.png 的 tent，照骨骼图集 Tape_c / Tape_d 的粗细、笔触和颜色烘的），贴着曲线弯；判定是从洞口出去的两条直线，曲线离直线不超过一根触须的半宽
const TENT_N := 40

const TENT_W := 34.0   # 半宽：贴图格高 34 纹素 × PX ÷ 2（真正的身子约 22，其余是透明边）


## 沿一串中线点贴一条触须。f0–f1 = 用贴图的哪一段（0 = 根，1 = 尖）；col = 乘色（影子用黑的半透明）
func _strip(p: PackedVector2Array, kind: int, f0: float, f1: float, hw: float, col: Color, off := Vector2.ZERO, lit := false) -> void:
	var n: int = p.size()
	var c: Array = CELLS["tent"]
	var sz := Vector2(tx.get_size())
	var v0: float = float(c[1]) / sz.y
	var v1: float = float(c[1] + c[3]) / sz.y
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var d: Vector2 = (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal()
		var u: float = (float(c[0] + c[2] * kind) + 0.5 + (float(c[2]) - 1.0) * lerpf(f0, f1, float(i) / float(n - 1))) / sz.x
		pts.append(p[i] + d * hw + off)
		pts.append(p[i] - d * hw + off)
		uvs.append(Vector2(u, v0))
		uvs.append(Vector2(u, v1))
		var m: Color = col * _lit(p[i]) if lit else col
		cols.append(m)
		cols.append(m)
		if i < n - 1:
			for q in [0, 1, 2, 1, 3, 2]:
				idx.append(i * 2 + q)
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 从洞口甩出去的那条：u = 伸出来多少（0–1），s = 往哪边是外侧，lash = 甩动的劲（伸出来时大，合拢时绷直）
func _tent_line(a: Vector2, ang: float, L: float, u: float, s: float, now: float, lash: float) -> PackedVector2Array:
	var d := Vector2.from_angle(ang)
	var out: Vector2 = d.orthogonal() * s
	var p := PackedVector2Array()
	for i in TENT_N + 1:
		var f: float = float(i) / float(TENT_N)
		var o: float = 11.0 * sin(PI * f)   # 往外弓一点，像钳子
		o += (sin(f * 9.0 - now * 7.0) * 9.0 + sin(f * 17.0 - now * 11.0) * 4.0) * lash * minf(1.0, f * 3.0)
		o -= 30.0 * pow(maxf(0.0, (f - 0.8) / 0.2), 2.0) * minf(1.0, u * 1.2)   # 尖往里勾
		p.append(a + d * L * u * f + out * o)
	return p


func _tear(c: Vector2, k: float, front := false) -> void:   # k：撕开多少
	if k > 0.02:
		_mid("tear_f" if front else "tear", clampi(int(k * 4.0), 0, 3), c, glow)


## 本体那头：两条触须从球后面弯下来，扎进脚边的小口里
func _tent_body(e: Dictionary, k: float) -> void:
	var b: Dictionary = _body(e)
	if b.is_empty() or k <= 0.0:
		return
	for i in 2:
		var s: float = [-1.0, 1.0][i]
		var h: Vector2 = own + Vector2(s * 58.0, 10.0)
		_mid("tear_s", clampi(int(k * 3.0), 0, 2), h, glow)
		var q0: Vector2 = b.c + Vector2(s * 20.0, -6.0)
		var q1: Vector2 = b.c + Vector2(s * 104.0, -58.0)
		var p := PackedVector2Array()
		for z in 15:
			var t: float = float(z) / 14.0 * k
			p.append(q0.lerp(q1, t).lerp(q1.lerp(h, t), t))
		_strip(p, i, 0.12, 0.12 + 0.62 * k, 17.0, Color.WHITE, Vector2.ZERO, true)


func _scissor(fx, w, e: Dictionary, now: float) -> void:
	var sc = e.get("scissor")
	if sc is Dictionary:
		if cut.is_empty() or float(cut.t0) != float(sc.t0):
			cut = {"pivot": sc.pivot, "a0": float(sc.a0), "t0": float(sc.t0), "end": -1.0}
			_cut_crack(sc.pivot, now)
	elif cut.is_empty():
		return
	elif float(cut.end) < 0.0:
		cut.end = now
		var bd := Vector2.from_angle(float(cut.a0))
		_clod_line(cut.pivot + bd * 50.0, cut.pivot + bd * 640.0, 30.0, 260.0)
		_shake(3.0)
		for i in 3:   # 两刃合死的那条线，一路亮过去
			hit.light(cut.pivot + bd * (120.0 + 190.0 * float(i)), 150.0, GLARE, 0.38)
		hit.splat(cut.pivot + bd * 90.0, 120.0, now, _h(int(cut.pivot.x), int(cut.pivot.y)) % 997, SPLAT, 1.3, 24, bd)
		Sfx.play("boom", -3.0, 0.75, 0.0)
	if float(cut.end) >= 0.0 and now - float(cut.end) > 0.9:
		cut = {}
		return
	var c: Vector2 = cut.pivot
	var warn_k: float = clampf(1.0 - (float(cut.t0) - now) / 0.9, 0.0, 1.0)
	var past: float = now - float(cut.end) if float(cut.end) >= 0.0 else -1.0
	var full: float = deg_to_rad(60.0)
	var half: float = float((sc as Dictionary).get("half", full)) if sc is Dictionary else 0.0
	var hole: float = clampf((warn_k - 0.18) / 0.22, 0.0, 1.0) if past < 0.0 else clampf(1.0 - (past - 0.26) / 0.2, 0.0, 1.0)
	var u: float = _ease((warn_k - 0.3) / 0.62) if past < 0.0 else clampf(1.0 - (past - 0.13) / 0.24, 0.0, 1.0)
	if past >= 0.0 and past < 0.13:   # 合死弹开一点，抖两下再缩回去
		half = deg_to_rad(3.2) * absf(sin(past * 48.0)) * (1.0 - past / 0.13)
	_cut_ground(w, c, float(cut.a0), full, half, u if past < 0.0 else 0.0, 1.0 if past < 0.0 else clampf(1.0 - past / 0.9, 0.0, 1.0))
	w.tb_flush()
	if own != Vector2.INF and jump.is_empty():
		_tent_body(e, clampf(warn_k / 0.3, 0.0, 1.0) if past < 0.0 else clampf(1.0 - past / 0.28, 0.0, 1.0))
	_tear(c, hole)
	if u > 0.02:
		var lash: float = lerpf(1.0, 0.35, clampf((now - float(cut.t0)) / 0.25, 0.0, 1.0))
		var l: Array = []
		for i in 2:
			l.append(_tent_line(c, float(cut.a0) + [-1.0, 1.0][i] * maxf(half, deg_to_rad(1.6)), 640.0, u, [1.0, -1.0][i], now + float(i) * 1.7, lash))
			_strip(l[i], i, 0.0, 1.0, TENT_W, Color(0.0, 0.0, 0.05, 0.3), Vector2(0, 14))
		for i in 2:
			_strip(l[i], i, 0.0, 1.0, TENT_W, Color.WHITE, Vector2.ZERO, true)
			if past < 0.0 and half < full - 0.01:   # 扫过去：刃前头的雪一路往里掀
				for z in 2:
					var bp: Vector2 = l[i][g.vrng.randi_range(5, TENT_N - 3)]
					var bn: Vector2 = (bp - c).normalized().orthogonal() * [1.0, -1.0][i]
					fx._add(bp + bn * 14.0, bn * g.vrng.randf_range(60.0, 170.0) + Vector2(0, -g.vrng.randf_range(20.0, 70.0)), g.vrng.randf_range(0.25, 0.45), [FD_SNOW, Color8(180, 200, 226)][z], 6.0, 3, 200.0)
				if g.vrng.randf() < 0.35:
					var cp: Vector2 = l[i][g.vrng.randi_range(8, TENT_N - 4)]
					_clod(cp, 1, (cp - c).normalized().orthogonal() * [1.0, -1.0][i], 200.0, 200.0)
	_tear(c, hole, true)
	if past >= 0.0 and past < 0.14:   # 合死那一下：沿刃口一道白
		var d := Vector2.from_angle(float(cut.a0))
		var nv: Vector2 = d.orthogonal() * 9.0 * (1.0 - past / 0.14)
		w.tb_poly(PackedVector2Array([c + d * 60.0, c + d * 330.0 + nv, c + d * 650.0, c + d * 330.0 - nv]), Color(1.25, 1.2, 1.3, 0.9))
		w.tb_flush()


## 从它脚下到洞口：地上一道细缝窜过去（同闪现那道），到了就从它那头合上。插在最前头：闪现按「最后一条」收自己的缝
func _cut_crack(c: Vector2, now: float) -> void:
	if own == Vector2.INF:
		return
	var n: int = maxi(8, int(own.distance_to(c) / 24.0))
	var nv: Vector2 = (c - own).normalized().orthogonal()
	var p := PackedVector2Array()
	var ws := PackedFloat32Array()
	var sd: int = _h(int(own.x + c.y), int(c.x)) % 997
	for i in n + 1:
		var f: float = float(i) / float(n)
		p.append(own.lerp(c, f) + nv * (float(_h(sd, i) % 100) / 50.0 - 1.0) * 10.0 * minf(1.0, sin(PI * f) * 4.0))
		ws.append((3.0 + float(_h(sd + 5, i) % 30) / 10.0) * (0.35 + 0.65 * minf(1.0, sin(PI * f) * 5.0)))
	cracks.push_front({"t0": now, "end": now + 0.3, "p": p, "w": ws, "sd": sd, "go": 0.28})


## 剪口里的地：两刃之间一层淡影（要合到中间来），刃扫过的雪上留下几道弧形划痕
func _cut_ground(w, c: Vector2, a0: float, full: float, half: float, u: float, fade: float) -> void:
	if u > 0.05 and half > 0.03:
		for z in [[610.0, 0.10], [400.0, 0.08], [210.0, 0.08]]:
			var fan := PackedVector2Array([c])
			for i in 13:
				fan.append(c + Vector2.from_angle(a0 + lerpf(-half, half, float(i) / 12.0)) * float(z[0]) * u)
			w.tb_poly(fan, Color(V_EDGE, z[1]))
	if half >= full - 0.01:
		return
	for i in 26:   # 长短远近都不齐，不连成一圈圈
		var h: int = _h(i, 77)
		var s: float = -1.0 if i % 2 else 1.0
		var r: float = 110.0 + float(h % 500)
		var x0: float = full * (1.0 - float(h / 500 % 100) / 105.0)
		var x1: float = maxf(x0 - (0.06 + 0.16 * float(h / 50000 % 100) / 100.0), maxf(half, 0.02))
		if x0 - x1 < 0.015:
			continue
		var wd: float = 3.0 + float(h % 3)
		w.tb_arc(c, r, a0 + minf(s * x0, s * x1), a0 + maxf(s * x0, s * x1), wd, Color(0.20, 0.24, 0.42, 0.24 * fade), 6)
		w.tb_arc(c, r + wd, a0 + minf(s * x0, s * x1), a0 + maxf(s * x0, s * x1), 2.0, Color(0.95, 0.97, 1.0, 0.3 * fade), 6)


## ---- 维度回荡：六个落点之间先裂开一圈细缝（影子要跑的路），两个它自己的影子沿着缝跑，身后拖一道撕开的口子（长 90，那一截都伤人），跑过去就合上
func _route(w, hx: Dictionary, e: Dictionary, now: float) -> void:
	if route.is_empty() or float(route.t0) != float(hx.t0):
		route = {"t0": float(hx.t0), "q": []}
		for i in 6:
			var a: Vector2 = e.cps[i]
			var b: Vector2 = e.cps[(i + 1) % 6]
			var q: PackedVector2Array = _along(PackedVector2Array([a, b]), 22.0)
			var nv: Vector2 = (b - a).normalized().orthogonal()
			for z in range(1, q.size() - 1):
				q[z] += nv * (float(_h(i * 97 + 5, z) % 100) / 50.0 - 1.0) * 6.0
			route.q.append(q)
	var u: float = clampf(1.0 - (float(hx.t0) - now) / 0.95, 0.0, 1.0)
	var al: float = clampf((float(hx.until) - now) / 0.4, 0.0, 1.0) * (0.9 if now < float(hx.t0) else 0.6)
	var rank: Array = []
	for i in 6:   # 从两个影子起步的地方往前裂，裂的方向就是跑的方向
		var m := 6.0
		for r in hx.runners:
			m = minf(m, fposmod(float(i) - floorf(float(r.get("s0", r.s))), 6.0))
		rank.append(m)
	if not hx.has("cr_rank"):
		hx["cr_rank"] = rank
	rank = hx.cr_rank
	var top: float = float(rank.max()) + 1.0
	for i in 6:
		_rag(w, route.q[i], 0.0, clampf(u * top - float(rank[i]), 0.0, 1.0), 5.5, i * 31 + 3, [[1.0, Color(V_EDGE, al)], [0.45, Color(V_LIT, al)]])


func _runners(w, e: Dictionary, now: float) -> void:
	var hx = e.get("hex")
	if not (hx is Dictionary):
		return
	_route(w, hx, e, now)
	for r in hx.runners:
		if not r.has("pos"):
			continue
		var i: int = int(r.s)
		var a: Vector2 = e.cps[i]
		var d: Vector2 = ((e.cps[(i + 1) % 6] as Vector2) - a).normalized()
		var x1: float = (r.pos as Vector2).distance_to(a)
		var j0: int = floori((x1 - 112.0) / 16.0)
		var j1: int = ceili(x1 / 16.0)
		var q := PackedVector2Array()
		for z in range(j0, j1 + 1):
			q.append(a + d * 16.0 * float(z))
		var n: float = float(j1 - j0)
		_rag(w, q, ((x1 - 112.0) / 16.0 - float(j0)) / n, (x1 / 16.0 - float(j0)) / n, 19.0, i * 53 + 7, [[1.0, V_EDGE], [0.86, V_LIT], [0.68, V_DEEP]], j0 + 1000)
		if not r.has("cr_go"):
			r["cr_go"] = i
			_shake(1.5)
			_clod(r.pos, 10, Vector2.ZERO, 230.0, 260.0)
			hit.light(r.pos, 110.0, GLARE, 0.32)
		elif int(r.cr_go) != i:   # 拐角甩一下
			r["cr_go"] = i
			_clod(r.pos, 7, -d, 220.0)
		elif g.vrng.randf() < 0.3:
			_clod((r.pos as Vector2) - d * 14.0, 1, d.orthogonal() * (1.0 if g.vrng.randf() < 0.5 else -1.0), 150.0, 170.0)
	w.tb_flush()
	for r in hx.runners:
		if not r.has("pos"):
			continue
		var i: int = int(r.s)
		var d: Vector2 = ((e.cps[(i + 1) % 6] as Vector2) - (e.cps[i] as Vector2)).normalized()
		for k in [1, 0]:   # 身后一个淡的：回荡
			var m: Color = Color(1, 1, 1, [0.92, 0.32][k])
			_stand("echo", (int(now * 7.0) + k) % 4, (r.pos as Vector2) - d * 40.0 * float(k) + Vector2(0, 12.0 - roundf(absf(sin(now * 5.0 + float(k))) * 2.0) * PX), Vector2(20, 42), m, d.x < 0.0)


## ---- 花墓：倒下的地方一片苗圃，长着一丛无根花；它复起时站在正中，花往两边让开
func _tomb_ground(fx, w, e: Dictionary, now: float) -> void:
	var tb = e.get("tomb")
	if not (tb is Dictionary):
		tomb_k = {}
		return
	if tomb_k.is_empty() or tomb_k.pos != tb.pos:
		tomb_k = {"pos": tb.pos, "r": 0.0, "born": now + 0.6, "life": 0.0}
	if e.get("coma", false):
		tomb_k.born = now   # 倒着的 3 秒里它还不伤人，先不张开
		return
	tomb_k.r = float(tb.get("r", 120.0))
	nursery(fx, g.wcv, w, tomb_k, now, g.combat.GROUND_Y)


func _tomb(e: Dictionary, now: float) -> void:
	var tb = e.get("tomb")
	if not (tb is Dictionary):
		return
	var u: float = now - float(tomb_k.get("born", now)) if not e.get("coma", false) else 0.0
	if u <= 0.0:
		return
	var l: Array = []
	for i in 9:
		var s: float = -1.0 if i % 2 == 0 else 1.0
		var h: int = _h(i, 41)
		l.append([(tb.pos as Vector2) + Vector2(s * (62.0 + float(h % 46)), float(h / 53 % 90) - 38.0), i, h])
	l.sort_custom(func(a, b): return a[0].y < b[0].y)
	var hot: bool = now - float(tb.get("pulse", -9.0)) < 1.2
	for q in l:
		var k: float = u - 0.07 * float(q[1])
		if k < 0.0:
			continue
		if q[1] < 4 and k > 0.35:
			var m: Color = _lit(q[0])
			_stand("big", int(q[2]) % 4, q[0] + Vector2(0, roundf(sin(now * 1.3 + float(q[1]))) * PX - 4.0), Vector2(20, 46), m * (1.15 if hot else 1.0), q[1] % 2 == 0)
		else:
			_flower(q[0], clampi(int(k / 0.12), 0, 3), int(q[2] / 3) % 2, q[2], now, _lit(q[0]))


## ---- 空间稳定设施：黑色格架顶上平放一块银晶；熄 = 晶发灰，能启动 = 金边跳动，充能 = 晶发黄绿、塔里转起光，开着 = 晶放光
func _devs(fx, w, e: Dictionary, now: float) -> void:
	for d in e.get("devs", []):
		var is_on: bool = float(d.field) > now
		var ch: bool = float(d.charge) > 0.0
		var p: Vector2 = d.pos + Vector2(0, 16)
		if is_on:
			for k in 6:
				var a: Vector2 = fx._cres_ring(d.pos, k, g.combat.GROUND_Y)
				var m: Color = _lit(a)
				m.a = clampf((float(d.field) - now) / 0.5, 0.0, 1.0)
				_stand("post", 1, a + Vector2(0, 4), Vector2(9, 32), m)
		if is_on and float(d.get("fx_t0", -1.0)) < 0.0:
			d["fx_t0"] = now
		elif not is_on:
			d["fx_t0"] = -1.0
		if now >= float(d.cd) and not is_on and not ch:
			var hb: float = fx._beat(now)
			_stand("tower_w", 0, p, Vector2(24, 64), Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb)))
			_stand("tower", 1, p, Vector2(22, 62), _lit(p))
		else:
			var m: Color = _lit(p)
			_stand("tower", 3 if is_on else ((2 if fmod(now, 0.24) < 0.12 else 3) if ch else 0), p, Vector2(22, 62), m)


## 塔里的光：充能时黄绿的光绕着塔转上去；开着时照旧立着淡紫光柱
func _pillars(fx, e: Dictionary, now: float) -> void:
	for d in e.get("devs", []):
		var top: Vector2 = d.pos + Vector2(0, -74)
		if float(d.charge) > 0.0:
			var k: float = clampf(1.0 - (float(d.charge) - now), 0.0, 1.0)
			for i in 14:
				var f: float = fmod(float(i) / 14.0 + now * 1.3, 1.0)
				if f > k * 1.2:
					continue
				var a: float = f * 9.0 + now * 5.0
				var q: Vector2 = d.pos + Vector2(cos(a) * 34.0 * (1.0 - 0.4 * f), 12.0 - 112.0 * f + sin(a) * 9.0)
				var s: float = (3.0 if i % 3 else 5.0) * (1.0 - 0.3 * f)
				q = (q / PX).floor() * PX
				g.wcv.draw_rect(Rect2(q, Vector2(ceilf(s), ceilf(s)) * PX * 0.8), Color(1.1, 1.15, 0.7) if i % 2 else Color(0.8, 0.95, 0.45))
		if float(d.field) > now and float(d.get("fx_t0", -1.0)) >= 0.0:
			var al: float = clampf((float(d.field) - now) / 0.5, 0.0, 1.0)
			var up: float = _ease((now - float(d.fx_t0)) / 0.35)
			fx._pillar(g.wcv, top, 240.0 * up, 40.0, al * (0.8 + 0.12 * sin(now * 9.0)))
			for k in 6:
				fx._pillar(g.wcv, fx._cres_ring(d.pos, k, g.combat.GROUND_Y) + Vector2(0, -44), 150.0 * _ease((now - float(d.fx_t0) - 0.05 * float(k)) / 0.35), 24.0, al * 0.75)


## 从塔顶打到它身上的一道紫白光，打到那一下金带碎掉；双击出手那一下，裂口从眼里射出去
func _beam(w, e: Dictionary, b: Dictionary, now: float) -> void:
	beams = beams.filter(func(q): return now - float(q[1]) < 0.42)
	rays = rays.filter(func(q): return now - float(q[2]) < 0.2)
	if b.is_empty():
		return
	for q in beams:
		var u: float = (now - float(q[1])) / 0.42
		var h: Vector2 = (q[0] as Vector2).lerp(b.c, clampf(u / 0.26, 0.0, 1.0))
		var k: float = 1.0 if u < 0.6 else (1.0 - u) / 0.4
		w.tb_line(q[0], h, Color(V_EDGE, 0.85), 18.0 * k + 2.0)
		w.tb_line(q[0], h, V_MID, 12.0 * k + 1.0)
		w.tb_line(q[0], h, Color(1.3, 1.25, 1.3), 6.0 * k)
	for q in rays:
		var k: float = 1.0 - (now - float(q[2])) / 0.2
		var d := Vector2.from_angle(float(q[1]))
		var p: Vector2 = (q[0] as Vector2) + d * 130.0
		var nv: Vector2 = d.orthogonal()
		w.tb_poly(PackedVector2Array([b.c, p + nv * 17.0 * k, p - nv * 17.0 * k]), Color(1.0, 0.42, 0.86, 0.9))
		w.tb_poly(PackedVector2Array([b.c, p + nv * 9.0 * k, p - nv * 9.0 * k]), Color(1.3, 1.25, 1.3))
	w.tb_flush()
	if not beams.is_empty() or not rays.is_empty():
		_mid("eye", 5, (b.c / PX).round() * PX, glow)


## ---- mech_fx 的两个口子
## 伤人的统一预警已经打过底；返回 true = 剩下的不用它画了
func warn(fx, w, t: Dictionary, k: float, sd: int) -> bool:
	match str(t.shape):
		"cone":
			if float(t.get("dmg", 0.0)) > 0.0:
				_petal(w, t, k, sd)
				w.tb_flush()
				t["mark_rim"] = false   # 外框从球体外面起描，不横穿眼睛
				var a0: float = float(t.ang) - float(t.half)
				var p := PackedVector2Array([(t.pos as Vector2) + Vector2.from_angle(a0) * minf(64.0, float(t.r) * 0.4)])
				for i in 17:
					p.append((t.pos as Vector2) + Vector2.from_angle(a0 + float(t.half) * 2.0 * float(i) / 16.0) * float(t.r))
				p.append((t.pos as Vector2) + Vector2.from_angle(a0 + float(t.half) * 2.0) * minf(64.0, float(t.r) * 0.4))
				_rim(w, p, k)
				return true
		"line":
			return str(t.get("mv", "")) in ["剪枝", "维度回荡"]   # 触须自己长出来，见 _scissor；影子的路见 _route
		"circle":
			return str(t.get("mv", "")) == "空洞之眼" and _safe(t.owner, t.pos)
	return false


## 返回 true = 裂口由这里连成一条画（_rifts）
func burst(t: Dictionary) -> bool:
	if str(t.shape) == "cone":
		petals.append([t.pos, float(t.ang), float(t.half), float(t.r), g.t, _h(int(t.pos.x + float(t.ang) * 100.0), int(t.pos.y))])
		for i in 7:   # 花瓣砸塌的地：两边往外崩
			for s in [-1.0, 1.0]:
				_clod(_petal_side(t.pos, t.ang, t.half, t.r, 1.0, 0.25 + 0.11 * float(i), s), 1, Vector2.from_angle(float(t.ang)).orthogonal() * s, 170.0)
		var pd := Vector2.from_angle(float(t.ang))
		hit.light((t.pos as Vector2) + pd * minf(200.0, float(t.r) * 0.55), 180.0, GLARE, 0.38)
		hit.splat((t.pos as Vector2) + pd * float(t.r) * 0.72, 100.0, g.t, _h(int(t.pos.x), int(t.pos.y)) % 997, SPLAT, 1.3, 20, pd)
		_shake(2.0)
	elif str(t.shape) == "line" and "双击" in [str(t.get("mv", "")), str(t.get("name", ""))]:
		rays.append([t.pos, float(t.ang), g.t])
		cores.append([t.pos, float(t.ang), float(t.len), float(t.wid) * 1.1, g.t])
		_clod_line((t.pos as Vector2) + Vector2.from_angle(float(t.ang)) * 60.0, (t.pos as Vector2) + Vector2.from_angle(float(t.ang)) * minf(float(t.len), 760.0), 46.0, 170.0)
		for i in 3:   # 光过去，沿路的雪亮一道
			hit.light((t.pos as Vector2) + Vector2.from_angle(float(t.ang)) * minf(float(t.len), 760.0) * (0.18 + 0.3 * float(i)), 140.0, GLARE, 0.34)
		kick = {"d": -Vector2.from_angle(float(t.ang)), "t0": g.t}
		_shake(2.0)
	elif t.has("cr_rift"):
		for c in rifts:
			if int(c.id) == int(t.cr_rift) and float(c.hit) < 0.0:
				c.hit = g.t
				for i in c.p.size() - 1:
					_clod_line(c.p[i], c.p[i + 1], 38.0, 190.0)
					if i % maxi(1, c.p.size() / 4) == 0:
						hit.light(((c.p[i] as Vector2) + (c.p[i + 1] as Vector2)) * 0.5, 130.0, GLARE, 0.36)
				kick = {"d": ((c.p[0] as Vector2) - (c.p[c.p.size() - 1] as Vector2)).normalized(), "t0": g.t}
				_shake(2.5)
		return true
	return false

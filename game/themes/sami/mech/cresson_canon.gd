extends RefCounted
## 「无垠回荡克雷松」的画面（照原作改，旋钮 boss/cresson_canon，缺省关，docs/448 §12）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作它身上有四样东西：正中一只空洞的眼、绕着球的金带（= 无敌）、合上又撑开的竖缝、苗圃和无根花。本作多出来的招都从这四样里长：
## 闪现 = 球收进眼里合成一条缝，地上一道暗紫裂缝从旧点走到新点，缝在新点张开、球撑出来；苗圃 = 亮的淡紫星云地，边上飘着无根花；
## 播种 / 花圃蔓生 = 花先冒出来，花开地塌；无之花 = 几片巨大的花瓣，枯黑碎掉露出洞；回荡 = 场景里那座石环往外推；剪枝 = 它自己的两根触须；
## 空洞之眼 = 每块苗圃里睁开一只眼；维度回荡 = 它自己的影子；倒下 = 一圈圈黑环和一道竖缝；空间稳定设施 = 金属塔，启动时一道光打碎金带。
## 小件烘在 fx/cresson/canon.png（tools/sami_cresson_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。


const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const Bal = preload("res://scripts/core/balance.gd")

const BossPose = preload("res://scripts/render/boss_pose.gd")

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
	"ball": [550, 212, 28, 32, 2],
	"flower": [706, 134, 24, 26, 12],
	"big": [706, 160, 40, 48, 4],
	"beam_s": [868, 162, 57, 5, 1],
	"beam_m": [868, 168, 101, 7, 1],
	"beam_l": [868, 176, 151, 7, 1],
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

## 苗圃（实机：亮的淡紫星云地，白色细光丝）：外沿暗边、洞壁、底色、亮云、粉云、深处
const NEB := [Color8(74, 40, 128), Color8(142, 112, 208), Color8(178, 156, 238), Color8(210, 196, 254), Color8(236, 196, 244), Color8(154, 130, 224)]

const PETAL := [   # 无之花的瓣：描边、背光、暗、身、亮、脉
	[Color8(30, 12, 42), Color8(92, 22, 92), Color8(140, 36, 124), Color8(196, 66, 168), Color8(240, 150, 218), Color8(206, 226, 255)],
	[Color8(24, 14, 48), Color8(58, 26, 108), Color8(92, 46, 156), Color8(140, 86, 212), Color8(204, 164, 255), Color8(206, 226, 255)],
]

const DEAD := [Color8(16, 8, 20), Color8(40, 20, 44), Color8(66, 38, 66)]

var g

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

var tomb_k := {}           # 花墓身下那块苗圃（借苗圃的画法）

var own := Vector2.INF     # 它脚下在哪（这一帧看得见它时）：站在它身后的东西不压它

var strip_t := -1.0        # 裂隙带这一帧画过边了没有


static func on() -> bool:
	return Bal.v("boss/cresson_canon", 0.0) > 0.0


func _init(game) -> void:
	g = game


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
	if not e.is_empty():
		_watch(fx, e, now)
		if not hid:
			own = _feet(e)
		_tomb_ground(fx, w, e, now)
	_whites(fx, w, now)
	w.tb_flush()


func mid(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	fore.clear()
	_cracks(w, now)
	_rows(fx, w, e, now)
	_blooms(now)
	_wilts(w, now)
	_eyes(w, now)
	if not e.is_empty():
		_scissor(fx, w, e, now)
		_runners(fx, e, now)
		_tomb(e, now)
		_devs(fx, w, e, now)
	_lands(w, now)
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
	return not (cracks.is_empty() and golds.is_empty() and petals.is_empty() and blooms.is_empty() and lands.is_empty())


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
		match str(w.get("mv", "")):
			"播种", "播种·环", "花瓣风":
				if str(w.shape) == "circle":
					w["cr_seen"] = true
					blooms.append({"w": w, "p": w.pos, "t": -1.0, "v": _h(int(w.pos.x), int(w.pos.y)) % 2})
				elif str(w.shape) == "cone":
					w["cr_seen"] = true
					_row_new(e, w)
			"阖眼":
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
			_mid("slit", 1 if hot and fmod(now, 0.5) < 0.3 else 0, (x.pos as Vector2) + Vector2((float(i) - float(n - 1) * 0.5) * 26.0, -22.0), Color(glow, glow.a * (1.0 if hot else 0.6)))


func _lands(w, now: float) -> void:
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
		var h: float = clampf((now - float(c.t0)) / 0.66, 0.0, 1.0) * float(n)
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
		k["cr_tri"] = _bake(fx, outer, c, R, gy, int(k.fx_sd))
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
		k["cr_rim"] = rim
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
		k["cr_tri"] = o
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


func _put(w, o: Array) -> void:
	for q in o:
		w.tb_solid(q[0], Vector2.ZERO, q[1])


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


## 无之花碎掉以后露出来的洞：同一套颜色
func hole(fx, w, outer: PackedVector2Array, c: Vector2, R: float, gy: float, sd: int) -> void:
	_put(w, _bake(fx, outer, c, R, gy, sd))
	w.tb_flush()


## 白色细光丝：几条弯的，慢慢扭
func _threads(w, outer: PackedVector2Array, c: Vector2, R: float, gy: float, sd: int, now: float) -> void:
	for i in (2 if R < 70.0 else 4):
		var h: int = _h(sd + 51, i)
		var a: float = float(h % 628) / 100.0
		var L: float = R * (0.5 + 0.2 * float(h / 7 % 3))
		var o: Vector2 = c + Vector2(cos(a * 2.3), sin(a * 2.3) * gy) * R * 0.3
		var pv := Vector2.INF
		for j in 8:
			var f: float = float(j) / 7.0 - 0.5
			var x: float = f * L * 2.0
			var y: float = sin(f * 5.0 + now * 0.7 + a) * R * 0.13 + sin(f * 11.0 - now * 0.5) * R * 0.04
			var q: Vector2 = o + Vector2(cos(a) * x - sin(a) * y, (sin(a) * x + cos(a) * y) * gy)
			if not Geometry2D.is_point_in_polygon(q, outer):
				pv = Vector2.INF
				continue
			if pv != Vector2.INF:
				w.tb_line(pv, q, Color(1, 1, 1, 0.3), 7.0)
				w.tb_line(pv, q, Color(1, 1, 1, 0.85), 2.5 if j in [3, 4, 5] else 2.0)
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
			for i in 5:
				rows.append({"k": k, "a": a + (float(i) - 2.0) * 0.52, "r": minf(150.0, float(k.r) + 60.0), "t0": g.t + 0.1 * absf(float(i) - 2.0), "e": g.t + float(w.dur), "v": (i + int(k.r)) % 2})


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


## ---- 回荡：场景里那座圆环。断续的灰白石弧一圈圈往外推，沟里是星空；第二道（回声）暗一档。画在真正打人的那一圈上：半径 fr、宽 60
func rings(fx, w, e: Dictionary, now: float) -> void:
	_load()
	for b in e.get("bands", []):
		var u: float = now - float(b.t0)
		if u < -0.3:
			continue
		var fr: float = 60.0 + maxf(u, 0.0) * 150.0
		if fr > 660.0:
			continue
		var echo: bool = int(b.get("sn", 36)) == 30
		var c: Vector2 = b.c
		var up: float = clampf((u + 0.3) / 0.3, 0.0, 1.0)
		var sd: int = _h(int(c.x), int(c.y)) % 997
		var vr: Rect2 = w.view_rect(60.0)
		var ns: int = clampi(int(TAU * fr / 24.0), 16, 160)
		var lit: Array = [Color8(214, 216, 230), Color8(146, 146, 168), Color8(74, 70, 96)]   # 石头：受光、身、背光
		if echo:
			lit = [Color8(150, 144, 178), Color8(98, 92, 126), Color8(52, 46, 76)]
		var pv: Array = []
		for lay in 2:
			pv = []
			for j in ns + 1:
				var a: float = TAU * float(j) / float(ns)
				var h: int = _h(sd, (j % ns) * 7)
				var d := Vector2.from_angle(a)
				var cur := [c + d * (fr + 26.0 * up), c + d * (fr - 26.0 * up), h, d]
				if not pv.is_empty() and (vr.has_point(cur[0]) or vr.has_point(pv[1])):
					if lay == 0:   # 沟：暗紫的星空，中间亮一道云
						w.tb_quad(pv[0], cur[0], cur[1], pv[1], Color8(24, 15, 48) if echo else Color8(36, 24, 74))
						w.tb_quad(pv[0].lerp(pv[1], 0.34), cur[0].lerp(cur[1], 0.34), cur[0].lerp(cur[1], 0.66), pv[0].lerp(pv[1], 0.66), Color8(42, 28, 82) if echo else Color8(70, 46, 128))
						if h % 2 == 0:
							var q: Vector2 = cur[0].lerp(cur[1], 0.15 + 0.7 * float(h / 31 % 100) / 100.0)
							var s: float = 4.0 if h % 8 == 0 else 2.0
							w.tb_quad(q, q + Vector2(s, 0), q + Vector2(s, s), q + Vector2(0, s), Color(1, 1, 1, 0.9) if h % 3 else V_MID)
					else:   # 沟两边断断续续的石沿：每一截高低不齐，南边露出背光的侧面
						for sgn in [1.0, -1.0]:
							var b2: int = _h(sd + (3 if sgn > 0.0 else 8), (j / 3) * 5)
							if b2 % 7 == 0 or (b2 % 7 == 1 and j % 3 == 0):
								continue
							var r0: float = fr + sgn * (20.0 + float(b2 / 7 % 3)) * up
							var r1: float = r0 + sgn * (11.0 + float(b2 / 21 % 5)) * up
							var cut2: float = 0.16 if j % 3 == 0 else 0.0   # 截和截之间留缝
							var d0: Vector2 = (pv[3] as Vector2).lerp(d, cut2)
							var lift := Vector2(0, -(3.0 + float(b2 / 100 % 3)) * up - (roundf(absf(sin(now * 9.0 + float(j / 3) * 2.4)) * 1.5) * PX))
							var q := PackedVector2Array([c + d0 * r0 + lift, c + d * r0 + lift, c + d * r1 + lift, c + d0 * r1 + lift])
							w.tb_quad(q[0] + Vector2(0, 7), q[1] + Vector2(0, 7), q[2] + Vector2(0, 7), q[3] + Vector2(0, 7), Color8(18, 12, 34))
							w.tb_quad(q[0] + Vector2(0, 4), q[1] + Vector2(0, 4), q[2] + Vector2(0, 4), q[3] + Vector2(0, 4), lit[2])
							w.tb_quad(q[0], q[1], q[2], q[3], lit[1])
							w.tb_quad(q[0].lerp(q[3], 0.25), q[1].lerp(q[2], 0.25), q[1].lerp(q[2], 0.6), q[0].lerp(q[3], 0.6), lit[0])
				pv = cur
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
		p.append(_petal_side(c, ang, half, r, k, lerpf(s0, s1, float(i) / 18.0), lo) + Vector2(0.01, 0.01))
	return p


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
		if u < 0.3:
			_mid("gape", 6, c, Color(2.4, 2.4, 2.4))
		for i in 12:   # 碎成一圈往外飞的尖片，飞到判定边
			var a: float = TAU * (float(i) + 0.3) / 12.0
			var d := Vector2(cos(a), sin(a) * g.combat.GROUND_Y)
			var p: Vector2 = q.p + d * 90.0 * _ease(u)
			var s: float = (13.0 - 9.0 * u) * (1.0 + 0.4 * float(i % 3))
			var n: Vector2 = d.normalized().orthogonal() * s * 0.32
			w.tb_poly(PackedVector2Array([p + d * s, p + n, p - d * s * 1.5, p - n]), [V_LIT, V_MID, V_EDGE][i % 3])
	w.tb_flush()


## ---- 剪枝：它自己的两根触须，左边品红梢，右边青白身子红梢
func _tentacle(w, a: Vector2, ang: float, L: float, u: float, kind: int, now: float, al: float) -> void:
	var d := Vector2.from_angle(ang)
	var nv: Vector2 = d.orthogonal()
	var n := 34
	var p := PackedVector2Array()
	var ws := PackedFloat32Array()
	for i in n + 1:
		var f: float = float(i) / float(n)
		p.append(a + d * L * u * f + nv * (sin(f * 15.0 * u - now * 5.0 + float(kind) * 2.0) * 11.0 + sin(f * 31.0 * u + now * 3.0) * 3.0) * minf(1.0, f * 4.0))
		ws.append((16.0 - 12.0 * f) * (0.4 + 0.6 * minf(1.0, f * 8.0)) * (1.0 if i < n else 0.05))
	var tip: Array = [[0.72, Color8(232, 60, 150), Color8(255, 156, 212)], [0.5, Color8(150, 206, 226), Color8(228, 250, 255)]][kind]
	for lay in 3:
		for i in n:
			var f: float = (float(i) + 0.5) / float(n)
			var m: Vector2 = (p[i + 1] - p[i]).normalized().orthogonal()
			var c: Color
			var lo: float = -1.0
			var hi: float = 1.0
			var ex := 0.0
			match lay:
				0:
					c = Color8(8, 6, 20)
					ex = 3.0
				1:
					c = tip[1] if f > float(tip[0]) else Color8(26, 22, 62)
					if kind == 1 and f > 0.86:
						c = Color8(222, 44, 66)
				2:
					lo = -0.75
					hi = -0.2
					c = tip[2] if f > float(tip[0]) else Color8(74, 72, 196)
					if kind == 1 and f > 0.86:
						c = Color8(255, 132, 132)
			c.a = al
			w.tb_quad(p[i] + m * (ws[i] * hi + ex), p[i + 1] + m * (ws[i + 1] * hi + ex), p[i + 1] + m * (ws[i + 1] * lo - ex), p[i] + m * (ws[i] * lo - ex), c)
			if lay == 0 and i % 3 == 1 and i < n - 2:   # 倒刺
				var s: float = 1.0 if i % 2 == 0 else -1.0
				w.tb_poly(PackedVector2Array([p[i] + m * s * ws[i], p[i + 1] + m * s * ws[i + 1], p[i] - d * 9.0 + m * s * (ws[i] + 11.0)]), c)


func _scissor(fx, w, e: Dictionary, now: float) -> void:
	var sc = e.get("scissor")
	if not (sc is Dictionary):
		return
	var k: float = clampf(1.0 - (float(sc.t0) - now) / 0.9, 0.0, 1.0)
	var half: float = float(sc.get("half", deg_to_rad(60.0)))
	for i in 2:
		_tentacle(w, sc.pivot, float(sc.a0) + [-1.0, 1.0][i] * half, 640.0, _ease(k), i, now, 1.0 if now >= float(sc.t0) else 0.72)
	w.tb_flush()
	_mid("slit", clampi(int(k * 6.0), 0, 3), (sc.pivot as Vector2) + Vector2(0, -20), glow)


## ---- 维度回荡：它自己的影子（小黑球带一只眼）沿边绕圈，后面拖着几个渐淡的
func _runners(fx, e: Dictionary, now: float) -> void:
	var hx = e.get("hex")
	if not (hx is Dictionary):
		return
	for r in hx.runners:
		if not r.has("pos"):
			continue
		var i: int = int(r.s)
		var d: Vector2 = ((e.cps[(i + 1) % 6] as Vector2) - (e.cps[i] as Vector2)).normalized()
		for k in [3, 2, 1, 0]:
			var p: Vector2 = (r.pos as Vector2) - d * 30.0 * float(k)
			var m: Color = _lit(p)
			m.a = [0.95, 0.6, 0.42, 0.26][k]
			_stand("ball", (int(now * 7.0) + k) % 2, p + Vector2(0, 10.0 - roundf(absf(sin(now * 5.0 + float(k) * 0.7)) * 2.0) * PX), Vector2(14, 29), m, d.x < 0.0)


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
				return true
		"line":
			return str(t.get("mv", "")) == "剪枝"   # 触须自己长出来，见 _scissor
		"circle":
			return str(t.get("mv", "")) == "阖眼" and _safe(t.owner, t.pos)
	return false


func burst(t: Dictionary) -> void:
	if str(t.shape) == "cone":
		petals.append([t.pos, float(t.ang), float(t.half), float(t.r), g.t, _h(int(t.pos.x + float(t.ang) * 100.0), int(t.pos.y))])
	elif str(t.shape) == "line" and "双击" in [str(t.get("mv", "")), str(t.get("name", ""))]:
		rays.append([t.pos, float(t.ang), g.t])

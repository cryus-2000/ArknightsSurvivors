## 令 · 终结技「诗短梦长」（docs/367 §2.7 设计、docs/370 §3 特效）：落点类。
## 起笔 0–0.3 秒：落点铺开墨池（亮青不规整边 + 低透明淡墨，地面区域只画边）；
## 卷行 0.3–0.9 秒：清平、逍遥从墨池腾起，沿池内反向各绕半圈，身后拖墨迹；所经敌人 0.30 份 + 束缚 0.8 秒（鸣瑟·连 1.2 秒），不触发冲击帧（pre）；
## 下劈 0.9–1.3 秒：弦惊第二形态从池心浮现、持剑下劈（1.05 秒落剑）——全段唯一的冲击帧 + 慢放，池内 0.70 份 + 外推，剑气断刃一圈不规整往外爆开；
## 收尾 1.3 秒起：弦惊沉回墨池，清平、逍遥留在落点 10 秒（计入龙上限，满了先顶掉最早的；散去照算天赋）；浮白路线酒意直接 +2 层。
## v3（11-18 用户「突然出现的线好奇怪」→ 整招像在地上写一首诗，全部一笔一笔写出来，render/ling_brush.gd）：
##   池边 = 一笔圆（起笔重、绕 330°、收笔飞白，0.3 秒写完）；双龙绕行留下的墨迹就是地上的笔画（跟着龙写）；池心一大团墨 + 几团墨（留白露地）；
##   弦惊下劈 = 一笔大「悬针竖」（顶部顿笔、行笔、尖收，落剑前 2 拍写完）+ 冲击帧；剑气 = 8 笔往外甩的弧笔 + 墨珠四溅；收尾所有墨一起干成飞白。
## （以下为 v2 记录）v2 水墨版（11-18 用户「我想要水墨」）：墨池 = 一圈飞白笔触围成的池边（ln_stroke 帧条沿椭圆摆）+ 池里几团浓墨（留白，不铺半透明）；
## 双龙身后拖一串浓墨点；落剑 = 一笔竖直浓墨（青锋）+ 墨团往外甩、剑气断刃是墨色弧笔带青边。帧条见 tools/pxplane_ling_art.py。
## v5（docs/370 §11，fx/ling_v5 缺省 1）：池边一笔圆、双龙墨迹改成洇进地面的墨路（LB.seep_path：半径和笔宽随机游走、两侧毛细，整圈没有重复的纹理），
##   池心 / 墨团 / 墨珠改洇墨（LB.seep，墨珠落在地上、画在地面层）；悬针竖与剑气弧笔改半透明甩墨（inkair）；开招时按落点的光照把墨色染好（LB.light_at）。
## 伤害只走 ult.hit（u.in_circle 按 id 排序），不取随机数；画面变化用位置哈希。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const ArtS = preload("res://scripts/art.gd")

const Pxp = preload("res://scripts/render/fx_pxplane.gd")
const LB = preload("res://scripts/render/ling_brush.gd")   # v3 像素毛笔（docs/370 §8）
const K0 := Color("#0b0e14")
const K1 := Color("#1c242e")
const K2 := Color("#34414d")
const INK0 := Color("#0e1620")
const INK1 := Color("#1c2a3a")
const TEAL0 := Color("#2a7f99")
const TEAL := Color("#6bdcf2")
const TEAL_HI := Color("#c8f4ff")
const WHITE := Color("#ffffff")

const T_POOL := 0.3
const T_ROLL := 0.9
const T_CUT := 1.05
const T_STAY := 1.3
const T_END := 1.8


static func handles(id: String) -> bool:
	return id == "ling"


static func aim_kind(_id: String) -> String:
	return "point"


static func aim_r(_id: String) -> float:
	return Bal.v("ult/ln_r", 420.0)


static func start(u, o, aim: Vector2, _dir: Vector2) -> Dictionary:
	var c: Vector2 = aim if aim != Vector2.INF else o.pos
	var R: float = aim_r("ling")
	o.play_vis_anim("skill")
	if o.has_method("face_to"):
		o.face_to((c - o.pos).angle())
	var bind: float = Bal.v("ult/ln_bind", 0.8) * (1.5 if o.taken.has("ming2") else 1.0)
	var a0: float = (o.pos - c).angle() if o.pos != c else PI
	return {"k": "ling", "cap": 1.0, "fr": {}, "c": c, "R": R, "a0": a0, "bind": bind, "seg_roll": {}, "seg_cut": {}, "done": {}, "no_ring": true}


static func _once(a: Dictionary, k: String) -> bool:
	if a.done.has(k):
		return false
	a.done[k] = true
	return true


## 两条龙在 t 时刻的位置（反向各绕半圈，0.3 → 0.9 秒；起落时离地抬高）
static func roll_pos(a: Dictionary, i: int, t: float) -> Vector2:
	var u: float = clampf((t - T_POOL) / (T_ROLL - T_POOL), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	var R: float = float(a.R) * 0.6
	var sgn: float = 1.0 if i == 0 else -1.0
	var ang: float = float(a.a0) + (0.0 if i == 0 else PI) + sgn * PI * e
	return Vector2(a.c) + Vector2(cos(ang) * R, sin(ang) * R * 0.5) + Vector2(0, -26.0 * sin(u * PI) - 10.0)


static func step(u, a: Dictionary, _dt: float) -> bool:
	var o = a.o
	var t: float = float(a.t)
	var c: Vector2 = a.c
	var R: float = float(a.R)
	if _once(a, "go"):
		u.light(c, R * 0.6, TEAL, 0.3)
		_build(a, u.g)
	if t >= T_POOL and t < T_ROLL + 0.05:   # 卷行：两条龙身边 0.42R 内的敌人（每只只吃一次）
		for i in 2:
			var p: Vector2 = roll_pos(a, i, t)
			for e in u.in_circle(p + Vector2(0, 20), R * 0.42):
				if a.seg_roll.has(int(e.id)) or e.pos.distance_to(c) > R:
					continue
				a.seg_roll[int(e.id)] = true
				u.hit(o, e, Bal.v("ult/ln_roll", 0.3), {"src": "卷行", "stun": float(a.bind), "pre": true})
		if int(t * 20.0) % 2 == 0:
			for i2 in 2:
				u.grain("mote_up", roll_pos(a, i2, t), Vector2.UP, TEAL, 1)
	if t >= T_ROLL and _once(a, "rise"):
		u.light(c + Vector2(0, -40), 220.0, TEAL, 0.25)
	if t >= T_CUT and _once(a, "cut"):   # 下劈：冲击帧 + 慢放（ult.impact）；剑痕进剪影
		a["hf"] = true
		u.act["hf"] = true
		var clear := Color(0, 0, 0, 0)   # 剑痕只进冲击帧剪影（平时透明，画面上的竖笔由 _build 的毛笔写出来，不会一帧冒出）
		u.shape({"kind": "blade", "a": c + Vector2(0, -300.0), "b": c + Vector2(0, 24.0), "w": 12.0, "col": clear, "glow": clear, "grow": 0.0, "life": 0.14, "hf": true})
		for k in 6:   # 剪影里也看得到外爆的断刃
			var ang: float = TAU * float(k) / 6.0 + 0.4
			var p0: Vector2 = c + Vector2(cos(ang) * R * 0.35, sin(ang) * R * 0.18)
			var tg: Vector2 = Vector2(-sin(ang), cos(ang) * 0.5).normalized()
			u.shape({"kind": "blade", "a": p0 - tg * 40.0, "b": p0 + tg * 40.0, "w": 7.0, "col": clear, "glow": clear, "life": 0.12, "hf": true})
		u.impact(c)
		u.shake(3.0, 0.12)
		for e in u.in_circle(c, R):
			if a.seg_cut.has(int(e.id)):
				continue
			a.seg_cut[int(e.id)] = true
			var dv: Vector2 = (e.pos - c).normalized() if e.pos != c else Vector2.RIGHT
			u.hit(o, e, Bal.v("ult/ln_cut", 0.7), {"src": "下劈", "big": 0.7, "kb": dv * 180.0, "edge": e.pos.distance_to(c) > R * 0.85})
		for k2 in 8:   # 斩击类不要碎石（memory impact-fx-power）：只散几粒青光往上飘
			var ang2: float = TAU * float(k2) / 8.0
			u.grain("mote_up", c + Vector2(cos(ang2) * R * 0.3, sin(ang2) * R * 0.15), Vector2(cos(ang2), sin(ang2) * 0.5), TEAL, 2)
		u.light(c, R * 1.1, TEAL, 0.5)
	if t >= T_STAY and _once(a, "stay"):   # 收尾：清平、逍遥从墨池里站起来，留 10 秒
		var SL = load("res://scripts/characters/blocks/seg_ling.gd")
		var life: float = Bal.v("ult/ln_stay", 10.0)
		var b := {"cap0": int(o.base("cap0", 3.0)), "cap1": int(o.base("cap1", 4.0)), "cap2": int(o.base("cap2", 5.0)), "at": "target", "life": life}
		var bq: Dictionary = b.duplicate()
		bq["kind"] = "qp"
		SL.lg_summon(o, bq, c + Vector2(-40.0, 0.0))
		var bx: Dictionary = b.duplicate()
		bx["kind"] = "xy"
		bx["alt_node"] = "xyy"
		bx["alt_kind"] = "xy2"
		SL.lg_summon(o, bx, c + Vector2(40.0, 0.0))
		if o.taken.has("fubai"):   # 浮白：酒意直接 +2 层
			var cap: int = int(o.base("drink_cap", 5.0))
			o.gn["drink"] = mini(cap, int(o.gn.get("drink", 0)) + 2)
			o.gn["drink_t"] = float(u.g.t) + float(o.base("drink_dur", 15.0))
			o._restat()
	return t >= T_END


# ================================================================ 画面（ult.draw_world_back / draw_world 转来；只画）

static func _sn(p: Vector2) -> Vector2:
	return Vector2(floor(p.x / 2.0) * 2.0, floor(p.y / 2.0) * 2.0)


static func _poly(g, pts: PackedVector2Array, c: Color, w: float) -> void:
	var q := PackedVector2Array()
	for p in pts:
		q.append(_sn(p))
	g.draw_polyline(q, c, w)


static func _h(i: int) -> float:
	var x: int = (i * 73856093) ^ 19349663
	x = (x ^ (x >> 13)) * 1274126177
	return float(absi(x) % 1000) / 1000.0


static func _spr(g, name: String, fr: int, pos: Vector2, sc: float, flip: bool, col: Color) -> void:
	var tx: Texture2D = g.tex.get(name) if g.tex.has(name) else null
	if tx == null:
		return
	var h: float = ArtS.hires_of(tx)
	var fw: int = tx.get_width() / 8
	var fh: int = tx.get_height()
	var an := Vector2(48.0, 76.0) * h
	var k: float = 2.0 * sc / h
	g.draw_set_transform(pos, 0.0, Vector2(-k if flip else k, k))
	g.draw_texture_rect_region(tx, Rect2(-an, Vector2(fw, fh)), Rect2(fw * clampi(fr, 0, 7), 0, fw, fh), col)
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 水墨帧条按角度转着画（池边飞白笔沿椭圆切线摆）；越界帧不画
static func _stamp_rot(g, px, k: String, fi: int, at: Vector2, ang: float, dim: float, sc := 3.0, flip := false) -> void:
	var m: Dictionary = px._meta(k)
	if m.is_empty() or fi < 0 or fi >= int(m.n):
		return
	var tx: Texture2D = px._tex(k)
	if tx == null:
		return
	var w: float = float(m.w)
	var h: float = float(m.h)
	var tg := Vector2(cos(ang), sin(ang) * 0.5).normalized()   # 椭圆切线（地面透视）
	g.draw_set_transform(at, tg.angle() if ang != 0.0 else 0.0, Vector2(-sc if flip else sc, sc))
	g.draw_texture_rect_region(tx, Rect2(-w * 0.5, -h * 0.5, w, h), px._frame_region(m, fi), Color(1, 1, 1, dim))
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 开招时把整招的笔画算好（格边长 4 世界像素 = 2 美术像素，大招笔更粗、格更少）
static func _build(a: Dictionary, g = null) -> void:
	var c: Vector2 = a.c
	var R: float = float(a.R)
	var sd: int = int(c.x * 3.0) * 131 + int(c.y * 7.0)
	if Bal.v("fx/ling_v4", 1.0) > 0.0 and Bal.v("fx/ling_v5", 1.0) > 0.0:
		_build_v5(a, g, c, R, sd)
		return
	var ring: Array = []
	for i in 23:
		var ang: float = -2.6 + deg_to_rad(330.0) * float(i) / 22.0
		ring.append(c + Vector2(cos(ang) * R, sin(ang) * R * 0.45))
	a["b_ring"] = LB.stroke(ring, 30.0, 10.0, {"poly": true, "start": 1.6, "hairs": 9, "dry": 0.5, "seed": sd, "cell": 4.0})
	for i2 in 2:   # 双龙走过的路径 = 地上的两笔
		var pts: Array = []
		for m in 13:
			var tt: float = lerpf(T_POOL, T_ROLL, float(m) / 12.0)
			var u: float = (tt - T_POOL) / (T_ROLL - T_POOL)
			pts.append(roll_pos(a, i2, tt) + Vector2(0, 26.0 * sin(u * PI) + 10.0))
		a["b_tr%d" % i2] = LB.stroke(pts, 18.0, 8.0, {"poly": true, "start": 1.3, "hairs": 8, "dry": 0.5, "seed": sd + 3 + i2, "cell": 4.0})
	a["b_core"] = LB.blot(c + Vector2(0, 6), 38.0, {"sats": 10, "seed": sd + 7, "cell": 4.0, "flat": 0.55})
	var isl: Array = []
	for k in 5:
		var ang2: float = TAU * float(k) / 5.0 + _h(k + 3) * 0.8
		var d: float = R * (0.35 + 0.35 * _h(k + 11))
		isl.append(LB.blot(c + Vector2(cos(ang2) * d, sin(ang2) * d * 0.45), 14.0 + 6.0 * _h(k + 5), {"sats": 3, "seed": sd + 20 + k, "cell": 4.0, "flat": 0.6}))
	a["b_isl"] = isl
	a["b_cut"] = LB.stroke([c + Vector2(0, -300.0), c + Vector2(3, -130.0), c + Vector2(0, 12.0)], 30.0, 12.0, {"start": 1.7, "hairs": 9, "dry": 0.2, "seed": sd + 30, "cell": 4.0})
	var outs: Array = []
	for j in 8:   # 剑气：8 笔往外甩的弧笔（长短、弯向不同）
		var aj: float = TAU * float(j) / 8.0 + (_h(j + 7) - 0.5) * 0.4
		var r0: float = R * (0.42 + 0.1 * _h(j + 9))
		var r1: float = R * (0.95 + 0.15 * _h(j + 13))
		var bend: float = (0.25 + 0.2 * _h(j + 17)) * (1.0 if j % 2 == 0 else -1.0)
		var p0: Vector2 = c + Vector2(cos(aj) * r0, sin(aj) * r0 * 0.45)
		var p2: Vector2 = c + Vector2(cos(aj + bend) * r1, sin(aj + bend) * r1 * 0.45)
		var p1: Vector2 = c + Vector2(cos(aj + bend * 0.4) * (r0 + r1) * 0.55, sin(aj + bend * 0.4) * (r0 + r1) * 0.55 * 0.45)
		outs.append(LB.stroke([p0, p1, p2], 20.0, 5.0, {"start": 1.6, "hairs": 8, "dry": 0.55, "seed": sd + 40 + j, "cell": 4.0}))
	a["b_out"] = outs
	var pearls: Array = []
	for j2 in 10:
		var aj2: float = TAU * float(j2) / 10.0 + _h(j2 + 60) * 0.5
		var dj: float = R * (0.55 + 0.5 * _h(j2 + 70))
		pearls.append(LB.blot(c + Vector2(cos(aj2) * dj, sin(aj2) * dj * 0.45), 6.0 + 6.0 * _h(j2 + 80), {"sats": 1, "seed": sd + 60 + j2, "cell": 4.0}))
	a["b_pearl"] = pearls


## v5：墨洇进地面版（池边 / 墨迹 = 墨路，池心 / 墨团 / 墨珠 = 洇墨，竖笔 / 剑气 = 半透明甩墨）
static func _build_v5(a: Dictionary, g, c: Vector2, R: float, sd: int) -> void:
	LB.wash_on = true
	LB.halo_on = false
	a["v5"] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var ring: Array = []
	var a0: float = -2.6 + rng.randf_range(-0.4, 0.4)
	var span: float = deg_to_rad(rng.randf_range(315.0, 340.0))
	var wob := 0.0
	for i in 41:   # 池边：半径随机游走（±6%），整圈纹理不重复
		wob = clampf(wob + rng.randf_range(-0.025, 0.025), -0.06, 0.06)
		var ang: float = a0 + span * float(i) / 40.0
		ring.append(c + Vector2(cos(ang) * R * (1.0 + wob), sin(ang) * R * 0.45 * (1.0 + wob)))
	var v7: bool = Bal.v("fx/ling_v7", 1.0) > 0.0 and Bal.v("fx/ling_v6", 1.0) > 0.0
	a["v7"] = v7
	var so := {"seed": sd, "cell": 4.0, "v5": true, "v6": true}
	if v7:   # v7（11-19 用户定「全用墨弧画法」）：池边 = 一笔墨弧笔触圈（深墨外沿、内沿断续亮青，起笔顿收笔飞白，笔宽随机）
		so["side"] = 1.0
		a["b_ring"] = LB.slash(ring, 44.0, so)
	else:
		a["b_ring"] = LB.seep_path(ring, 30.0, {"seed": sd, "cell": 4.0, "walk": 0.22, "lag": 0.2})
	for i2 in 2:
		var pts: Array = []
		for m in 13:
			var tt: float = lerpf(T_POOL, T_ROLL, float(m) / 12.0)
			var u: float = (tt - T_POOL) / (T_ROLL - T_POOL)
			pts.append(roll_pos(a, i2, tt) + Vector2(0, 26.0 * sin(u * PI) + 10.0))
		if v7:
			a["b_tr%d" % i2] = LB.slash(pts, 26.0, {"seed": sd + 3 + i2, "cell": 4.0, "side": 1.0 if i2 == 0 else -1.0, "v5": true, "v6": true})
		else:
			a["b_tr%d" % i2] = LB.seep_path(pts, 20.0, {"seed": sd + 3 + i2, "cell": 4.0, "walk": 0.15, "lag": 0.15})
	a["b_core"] = LB.seep(c + Vector2(0, 6), 74.0, {"seed": sd + 7, "cell": 4.0, "n": 12})
	var isl: Array = []
	for k in 5:
		var ang2: float = TAU * float(k) / 5.0 + _h(k + 3) * 0.8
		var d: float = R * (0.35 + 0.35 * _h(k + 11))
		isl.append(LB.seep(c + Vector2(cos(ang2) * d, sin(ang2) * d * 0.45), (14.0 + 6.0 * _h(k + 5)) * 1.8, {"seed": sd + 20 + k, "cell": 4.0}))
	a["b_isl"] = isl
	if v7:   # 悬针竖 = 墨弧笔触线（青边在右）
		a["b_cut"] = LB.slash([c + Vector2(0, -300.0), c + Vector2(3, -130.0), c + Vector2(0, 12.0)], 40.0, {"seed": sd + 30, "cell": 4.0, "poly": false, "side": 1.0, "v5": true, "v6": true})
	else:
		a["b_cut"] = LB.stroke([c + Vector2(0, -300.0), c + Vector2(3, -130.0), c + Vector2(0, 12.0)], 30.0, 12.0, {"start": 1.7, "hairs": 9, "dry": 0.2, "seed": sd + 30, "cell": 4.0, "pal": "inkair"})
	var outs: Array = []
	for j in 8:
		var aj: float = TAU * float(j) / 8.0 + (_h(j + 7) - 0.5) * 0.4
		var r0: float = R * (0.42 + 0.1 * _h(j + 9))
		var r1: float = R * (0.95 + 0.15 * _h(j + 13))
		var bend: float = (0.25 + 0.2 * _h(j + 17)) * (1.0 if j % 2 == 0 else -1.0)
		var p0: Vector2 = c + Vector2(cos(aj) * r0, sin(aj) * r0 * 0.45)
		var p2: Vector2 = c + Vector2(cos(aj + bend) * r1, sin(aj + bend) * r1 * 0.45)
		var p1: Vector2 = c + Vector2(cos(aj + bend * 0.4) * (r0 + r1) * 0.55, sin(aj + bend * 0.4) * (r0 + r1) * 0.55 * 0.45)
		if v7:
			outs.append(LB.slash([p0, p1, p2], 26.0, {"seed": sd + 40 + j, "cell": 4.0, "poly": false, "side": 1.0 if j % 2 == 0 else -1.0, "v5": true, "v6": true}))
		else:
			outs.append(LB.stroke([p0, p1, p2], 20.0, 5.0, {"start": 1.6, "hairs": 8, "dry": 0.55, "seed": sd + 40 + j, "cell": 4.0, "pal": "inkair"}))
	a["b_out"] = outs
	var pearls: Array = []
	for j2 in 10:
		var aj2: float = TAU * float(j2) / 10.0 + _h(j2 + 60) * 0.5
		var dj: float = R * (0.55 + 0.5 * _h(j2 + 70))
		pearls.append(LB.seep(c + Vector2(cos(aj2) * dj, sin(aj2) * dj * 0.45), (6.0 + 6.0 * _h(j2 + 80)) * 1.8, {"seed": sd + 60 + j2, "cell": 4.0, "n": 6}))
	a["b_pearl"] = pearls
	if g != null:   # 落点的光照（提灯 / 灯标）一次染好
		var L: Color = LB.light_at(g, c)
		for key in (["b_core"] if v7 else ["b_ring", "b_tr0", "b_tr1", "b_core", "b_cut"]):   # v7 墨弧主形不按光照染（纯墨 + 青边）
			LB.lit_br(a[key], L)
		for key2 in (["b_isl", "b_pearl"] if v7 else ["b_isl", "b_out", "b_pearl"]):
			for br in a[key2]:
				LB.lit_br(br, L)


## 收尾干墨：T_STAY 起半干、再 0.25 秒干透
static func _dry(t: float) -> int:
	if t < T_STAY:
		return 0
	return 1 if t < T_STAY + 0.25 else 2


static func _pool_r(a: Dictionary) -> float:
	var t: float = float(a.t)
	var R: float = float(a.R)
	if t < T_POOL:
		var k: float = t / T_POOL
		return R * (1.0 - (1.0 - k) * (1.0 - k))
	if t < T_STAY + 0.1:
		return R
	return R * (1.0 - 0.25 * clampf((t - T_STAY - 0.1) / (T_END - T_STAY - 0.1), 0.0, 1.0))


static func _pool_a(a: Dictionary) -> float:
	var t: float = float(a.t)
	if t < T_STAY + 0.1:
		return 1.0
	return ceilf(clampf(1.0 - (t - T_STAY - 0.1) / (T_END - T_STAY - 0.1), 0.0, 1.0) * 4.0) / 4.0


## 地面层：墨池（不规整亮青边 + 淡墨填充 ≤ 0.25 + 沿边几团墨点）、卷行墨迹
static func draw_back(u, w, _dim: float) -> void:
	var a: Dictionary = u.act
	if str(a.get("k", "")) != "ling" or not a.has("b_ring"):
		return
	w.tb_flush()
	var t: float = float(a.t)
	var st: int = _dry(t)
	var beat: float = floor(t * 15.0) / 15.0
	LB.draw(w, a.b_ring, minf(1.0, (beat + 1.0 / 15.0) / T_POOL), st)   # 一笔圆：0.3 秒按拍写完
	for i in 2:   # 双龙的笔画：跟着龙写（写到龙当前的位置）
		if t >= T_POOL:
			LB.draw(w, a["b_tr%d" % i], clampf((beat - T_POOL + 1.0 / 15.0) / (T_ROLL - T_POOL), 0.0, 1.0), st)
	var isl: Array = a.b_isl
	for k in isl.size():
		var tk: float = 0.12 + 0.05 * float(k)
		if t >= tk:
			LB.draw(w, isl[k], clampf((beat - tk + 1.0 / 15.0) / 0.13, 0.0, 1.0), st)
	if t >= T_ROLL - 0.1:
		LB.draw(w, a.b_core, clampf((beat - T_ROLL + 0.1 + 1.0 / 15.0) / 0.2, 0.0, 1.0), st)
	if a.get("v5", false) and t >= T_CUT:   # v5：墨珠落在地上洇开（地面层）
		var pearls: Array = a.b_pearl
		for j2 in pearls.size():
			var tp: float = T_CUT + 0.07 + 0.03 * float(j2 % 3)
			if t >= tp:
				LB.draw(w, pearls[j2], clampf((beat - tp + 1.0 / 15.0) / 0.25, 0.0, 1.0), st)
	w.tb_flush()


## 主体层：腾起绕行的两条龙（放大 2 倍的原作召唤物帧条 + 身后墨迹）、弦惊第二形态浮现 / 下劈 / 沉回、剑气断刃爆环
static func draw_front(u, w, dim: float) -> void:
	var a: Dictionary = u.act
	if str(a.get("k", "")) != "ling":
		return
	w.tb_flush()
	var g = u.g
	var t: float = float(a.t)
	var c: Vector2 = a.c
	var R: float = float(a.R)
	var col := Color(1, 1, 1, dim)
	if t >= T_POOL - 0.1 and t < T_ROLL + 0.15:
		var names := ["op_ling_soul1_idle", "op_ling_soul2_idle"]
		for i in 2:
			var p: Vector2 = roll_pos(a, i, minf(t, T_ROLL))
			var pn: Vector2 = roll_pos(a, i, minf(t, T_ROLL) + 0.02)
			var fl: bool = pn.x < p.x
			var k_in: float = clampf((t - (T_POOL - 0.1)) / 0.15, 0.0, 1.0)
			var k_out: float = clampf((T_ROLL + 0.15 - t) / 0.15, 0.0, 1.0)
			var ca := Color(1, 1, 1, dim * minf(k_in, k_out))
			_spr(g, names[i], int(t * 12.0) % 8, p + Vector2(0, 14), 1.7, fl, ca)
	if t >= T_ROLL and t < T_END:
		var nm: String
		var fr: int
		var lift: float = 0.0
		if t < T_CUT:   # 浮现（0.75 秒的 appear 帧条压到 0.15 秒里播完后 4 帧）
			nm = "op_ling_soul3_appear_02"
			fr = 4 + int((t - T_ROLL) / (T_CUT - T_ROLL) * 4.0)
			lift = -40.0 * (1.0 - (t - T_ROLL) / (T_CUT - T_ROLL))
		elif t < T_STAY:
			nm = "op_ling_soul3_attack_02"
			fr = 3 + int((t - T_CUT) / (T_STAY - T_CUT) * 5.0)
		else:
			nm = "op_ling_soul3_death_02"
			fr = int((t - T_STAY) / (T_END - T_STAY) * 8.0)
			lift = 12.0 * (t - T_STAY) / (T_END - T_STAY)
		_spr(g, nm, fr, c + Vector2(0, 30.0 + lift), 1.5, false, col)
	if a.has("b_cut") and t >= T_CUT - 0.14:   # 悬针竖：落剑前 2 拍从上往下写完，冲击帧那一拍正好写满
		var beat2: float = floor(t * 15.0) / 15.0
		w.tb_flush()
		LB.draw(w, a.b_cut, clampf((beat2 - T_CUT + 0.14 + 1.0 / 15.0) / 0.14, 0.0, 1.0), _dry(t))
		if t >= T_CUT:
			var outs: Array = a.b_out
			for j in outs.size():   # 剑气弧笔：落剑后 3 拍往外甩完（各自晚 0–1 拍）
				var tj: float = T_CUT + 0.03 * float(j % 3)
				LB.draw(w, outs[j], clampf((beat2 - tj + 1.0 / 15.0) / 0.2, 0.0, 1.0), _dry(t))
			var pearls: Array = a.b_pearl if not a.get("v5", false) else []
			for j2 in pearls.size():   # 墨珠四溅（晚 1–2 拍落下）
				var tp: float = T_CUT + 0.07 + 0.03 * float(j2 % 3)
				if t >= tp:
					LB.draw(w, pearls[j2], clampf((beat2 - tp + 1.0 / 15.0) / 0.1, 0.0, 1.0), _dry(t))
		w.tb_flush()

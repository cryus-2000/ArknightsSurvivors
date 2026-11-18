## 令 · 终结技「诗短梦长」（docs/367 §2.7 设计、docs/370 §3 特效）：落点类。
## 起笔 0–0.3 秒：落点铺开墨池（亮青不规整边 + 低透明淡墨，地面区域只画边）；
## 卷行 0.3–0.9 秒：清平、逍遥从墨池腾起，沿池内反向各绕半圈，身后拖墨迹；所经敌人 0.30 份 + 束缚 0.8 秒（鸣瑟·连 1.2 秒），不触发冲击帧（pre）；
## 下劈 0.9–1.3 秒：弦惊第二形态从池心浮现、持剑下劈（1.05 秒落剑）——全段唯一的冲击帧 + 慢放，池内 0.70 份 + 外推，剑气断刃一圈不规整往外爆开；
## 收尾 1.3 秒起：弦惊沉回墨池，清平、逍遥留在落点 10 秒（计入龙上限，满了先顶掉最早的；散去照算天赋）；浮白路线酒意直接 +2 层。
## 画面全部运行时程序画（墨池 / 墨迹 / 剑气断刃）+ 原作 Spine 直转的召唤物帧条（op_ling_soul*），不另烤帧条。
## 伤害只走 ult.hit（u.in_circle 按 id 排序），不取随机数；画面变化用位置哈希。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const ArtS = preload("res://scripts/art.gd")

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
		u.shape({"kind": "blade", "a": c + Vector2(0, -300.0), "b": c + Vector2(0, 24.0), "w": 12.0, "col": WHITE, "glow": TEAL, "grow": 0.0, "life": 0.28, "hf": true})
		for k in 6:   # 剪影里也看得到外爆的断刃
			var ang: float = TAU * float(k) / 6.0 + 0.4
			var p0: Vector2 = c + Vector2(cos(ang) * R * 0.35, sin(ang) * R * 0.18)
			var tg: Vector2 = Vector2(-sin(ang), cos(ang) * 0.5).normalized()
			u.shape({"kind": "blade", "a": p0 - tg * 40.0, "b": p0 + tg * 40.0, "w": 7.0, "col": TEAL_HI, "glow": TEAL, "life": 0.12, "hf": true})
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
static func draw_back(u, w, dim: float) -> void:
	var a: Dictionary = u.act
	if str(a.get("k", "")) != "ling":
		return
	w.tb_flush()
	var g = u.g
	var c: Vector2 = a.c
	var rr: float = _pool_r(a)
	var al: float = _pool_a(a) * dim
	if rr < 4.0:
		return
	var pts := PackedVector2Array()
	var n := 64
	for i in n:
		var ang: float = TAU * float(i) / float(n)
		var j: float = 1.0 + (_h(i / 3 + int(c.x)) - 0.5) * 0.05
		pts.append(_sn(c + Vector2(cos(ang) * rr * j, sin(ang) * rr * 0.5 * j)))
	g.draw_colored_polygon(pts, Color(INK0, 0.24 * al))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(_sn(c + (p - c) * 0.55))
	g.draw_colored_polygon(inner, Color(INK0, 0.16 * al))
	var t: float = float(a.t)
	var ring: PackedVector2Array = pts.duplicate()
	ring.append(pts[0])
	var hot: bool = t < T_POOL + 0.1 or (t >= T_CUT and t < T_CUT + 0.2)
	g.draw_polyline(ring, Color(TEAL_HI if hot else TEAL, al), 4.0)
	for k in 14:   # 沿边墨点（硬边块，带一格青光）
		var ang2: float = TAU * float(k) / 14.0 + _h(k) * 0.3
		var d: float = rr * (1.02 + 0.08 * _h(k + 50))
		var q: Vector2 = _sn(c + Vector2(cos(ang2) * d, sin(ang2) * d * 0.5))
		var s: float = 4.0 if _h(k + 9) > 0.4 else 2.0
		g.draw_rect(Rect2(q, Vector2(s * 2.0, s)), Color(INK1, 0.9 * al))
		g.draw_rect(Rect2(q, Vector2(2, 2)), Color(TEAL, al))
	if t >= T_POOL and t < T_ROLL + 0.45:   # 卷行墨迹（地面投影）：两条龙走过的弧，墨色宽带 + 青色细芯，0.45 秒内退掉
		var fade: float = 1.0 if t < T_ROLL else clampf(1.0 - (t - T_ROLL) / 0.45, 0.0, 1.0)
		for i2 in 2:
			var trail := PackedVector2Array()
			var t0: float = maxf(T_POOL, minf(t, T_ROLL) - 0.35)
			for m in 13:
				var tt: float = lerpf(t0, minf(t, T_ROLL), float(m) / 12.0)
				var p2: Vector2 = roll_pos(a, i2, tt)
				trail.append(_sn(Vector2(p2.x, p2.y + 26.0 * sin(clampf((tt - T_POOL) / (T_ROLL - T_POOL), 0.0, 1.0) * PI) + 10.0)))
			g.draw_polyline(trail, Color(INK1, 0.85 * fade * dim), 10.0)
			g.draw_polyline(trail, Color(TEAL, fade * dim), 2.0)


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
			var trail := PackedVector2Array()   # 空中墨迹：身后 0.18 秒
			for m in 7:
				trail.append(_sn(roll_pos(a, i, maxf(T_POOL, minf(t, T_ROLL) - 0.03 * float(m))) + Vector2(0, -14)))
			_poly(g, trail, Color(INK1, 0.9 * dim), 8.0)
			_poly(g, trail, Color(TEAL_HI, dim), 2.0)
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
	if t >= T_CUT and t < T_CUT + 0.42:   # 剑气断刃：14 段弧刃，各自起始半径 / 速度 / 长度不同（不规整），白芯青边，往外爆开后变暗变细
		var k: float = (t - T_CUT) / 0.42
		for i3 in 14:
			var ang: float = TAU * float(i3) / 14.0 + (_h(i3 + 7) - 0.5) * 0.35
			var sp: float = 0.75 + 0.5 * _h(i3 + 21)
			var d: float = R * lerpf(0.15, 1.05, minf(1.0, (1.0 - (1.0 - k) * (1.0 - k)) * sp))
			var L: float = (0.12 + 0.1 * _h(i3 + 33)) * (1.0 - 0.4 * k)
			var arc := PackedVector2Array()
			for m2 in 5:
				var aa: float = ang - L + 2.0 * L * float(m2) / 4.0
				arc.append(c + Vector2(cos(aa) * d, sin(aa) * d * 0.5) + Vector2(0, -10))
			var wk: float = 8.0 if k < 0.35 else (5.0 if k < 0.7 else 3.0)
			_poly(g, arc, Color(TEAL if k < 0.7 else TEAL0, dim), wk)
			if k < 0.7:
				_poly(g, arc, Color(WHITE, dim), 2.0)

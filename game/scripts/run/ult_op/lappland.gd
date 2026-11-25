## docs/415 第 5 步：lappland 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


static func _la_in(a: Dictionary, p: Vector2) -> bool:
	if not a.get("fwd", false):
		return true
	var v: Vector2 = p - Vector2(a.org)
	return v.length() < 60.0 or absf(angle_difference(Vector2(a.d).angle(), v.angle())) <= float(a.half)


static func _la_start(u, o, d := Vector2.ZERO) -> Dictionary:
	var rt := _route(o)
	var n: int = 5 if rt == "rage" else 4
	var gap: float = 0.2 if rt == "rage" else Bal.v("ult/la_gap", 0.25)
	if _la_fwd() and d != Vector2.ZERO:   # 用户 10-31「斩击太卵太短，要连续不断」：朝前版圈与圈拉开到 la_fwd_gap，连续斩约 1.5 秒（狂暴路线同比 × 0.8）
		gap = Bal.v("ult/la_fwd_gap", 0.5) * (0.8 if rt == "rage" else 1.0)
	var segs: Array = []
	var wd: Array = []
	for i in n:
		segs.append({})
		wd.append(false)
	var R: float = Bal.v("ult/la_r", 502.0)
	var fwd: bool = _la_fwd() and d != Vector2.ZERO
	var face := Vector2(1.0 if float(o.face) >= 0.0 else -1.0, 0.0)
	var a := {"c": o.pos, "R": R, "rc": R * Bal.v("ult/la_core", 0.872), "n": n, "gap": gap, "fly": Bal.v("ult/la_fly", 0.24), "f": 1.0 / n,
		"segs": segs, "wd": wd, "fired": 0, "bark": rt == "bark",
		"v3": _la_v3(u), "face": face, "vs": PF.vseed(u, o.pos), "sl_t": 0.0, "sl_i": 0}
	if fwd:
		var dn: Vector2 = d.normalized()
		var bk: float = Bal.v("ult/la_back", 100.0)
		R = Bal.v("ult/la_fr", 860.0)
		a.merge({"fwd": true, "d": dn, "half": Bal.v("ult/la_half", 1.0), "org": o.pos - dn * bk, "R": R + bk, "rc": (R + bk) * Bal.v("ult/la_core", 0.872), "face": dn}, true)
		o.face_to(dn.angle())
	return a


static func _la_wave(u, a: Dictionary, o, i: int) -> void:
	var c: Vector2 = o.pos
	a.c = c
	var R: float = a.R
	var fly: float = a.fly
	var col: Color = u._col(o)
	var glow: Color = col.lerp(Color(0.55, 0.35, 1.0), 0.65)
	var spd: float = (R - 40.0) / fly
	var nb: int = 12
	var a0: float = (PI / nb) * float(i % 2) + 0.13 * i
	var last_bark: bool = a.bark and i == int(a.n) - 1
	if a.get("v3", false):   # 乱砍版：剑气由 _la_frenzy 按时刻撒，这里只播动作，末圈落横斩（不画脚底旋刃：会压在她身上）
		_la_wave_v3(u, a, o, i, c, R)
		return
	if _la_v2(u):
		_la_wave_v2(u, a, o, i, c, R, fly, spd, a0, nb, last_bark)
		return
	for k in nb:
		var dv := Vector2.from_angle(a0 + TAU * k / nb)
		var p: Vector2 = c + dv * 40.0
		var tg: Vector2 = dv.orthogonal()
		if last_bark:   # 断喝：第 4 圈是冲击波（宽弧）
			u.shape({"kind": "blade", "a": p - tg * 70.0, "b": p + tg * 70.0, "w": 12.0, "col": Color.WHITE, "glow": glow, "life": fly, "v": dv * spd})
			continue
		for s in [-1.0, 1.0]:   # 双刃十字：两道交叉的短刃一起往外飞
			var bd: Vector2 = tg.rotated(0.75 * s)
			u.shape({"kind": "blade", "a": p - bd * 30.0, "b": p + bd * 30.0, "w": 7.0, "col": Color.WHITE, "glow": glow, "life": fly, "v": dv * spd})
	u.shape({"kind": "ring", "c": c, "r": R, "r1": 40.0, "w": 2.0, "col": Color(glow, 0.5), "life": fly * 2.0})
	for k in 3:   # 她身边旋舞的剑光
		u.strip("fx_lappland_slash", c + Vector2(0, -16), {"ang": a0 + TAU * k / 3.0, "sc": 1.3, "col": Color(1, 1, 1, 0.9)})
	o.play_vis_anim("attack")
	if i == 0:
		o.screen_shake(0.5)


static func _la_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var n: int = a.n
	var gap: float = a.gap
	var fly: float = a.fly
	var R: float = a.R
	var rc: float = a.rc
	if a.get("v3", false):
		_la_frenzy(u, a, t)
	while int(a.fired) < n and t >= gap * int(a.fired):
		_la_wave(u, a, o, int(a.fired))
		a.fired = int(a.fired) + 1
	var c: Vector2 = a.org if a.get("fwd", false) else a.c
	for i in int(a.fired):
		var el: float = t - gap * i
		if a.wd[i]:
			continue
		if el >= fly:
			a.wd[i] = true   # 剑气飞到 R 的那一帧必扫一次（帧长较粗时不会从外缘漏过去）
		var fr: float = lerpf(40.0, R, clampf(el / fly, 0.0, 1.0))
		var bark: bool = a.bark and i == n - 1
		for e in u.in_circle(c, fr + 16.0):
			if not _la_in(a, e.pos):
				continue
			var dist: float = e.pos.distance_to(c)
			var op := {"src": "剑气", "edge": dist > rc}
			if bark and dist > 1.0:
				op["kb"] = (e.pos - c).normalized() * _kb_v(200.0)
			var hit_now: bool = _once(u, a, o, a.segs[i], e, float(a.f), op)
			if hit_now and _la_r3() and a.get("v3", false):
				_la_hit_fx(u, a, e, t)
			if hit_now and not e.dead and not e.boss:
				var sl: float = Bal.v("ult/la_silence", 4.0) * (0.5 if e.elite else 1.0)
				g.enemies_sys.silence(e, g.t + sl)
				e["seal_t"] = maxf(float(e.get("seal_t", 0.0)), g.t + sl)   # 甲壳 / 潮盾失效（同天赋「精神摧毁」的封印状态）
				e["seal_look"] = "cross"
				e["seal_by"] = str(o.id)
	return int(a.fired) >= n and t >= gap * (n - 1) + fly + 0.05


## ---- 拉普兰德第三轮（用户 11-01「必杀技我觉得需要点打击感，并且现在的有点过于粗糙」，ult/la_r3 缺省 1；0 = 第二轮）：
## ① 命中：剑气扫到谁，谁身上就闪一记细十字刀口（白芯 0.06 秒、一帧到位）+ 一小撮压暗碎屑，每 0.05 秒至多 6 处（不糊屏）；
## ② 剑气本体变细变利：去掉厚暗灰残影和冷蓝十字刃，改成「银灰刀身 + 细亮刀芯」两层，边缘干净；
## ③ 每圈出手轻震 3 px / 0.12 秒（用户 10-31 认可的量级），收尾横斩再震一次并加一道细亮刀芯。只有画面
static func _la_r3() -> bool:
	return Bal.v("ult/la_r3", 1.0) > 0.0


static func _la_hit_fx(u, a: Dictionary, e: Dictionary, t: float) -> void:
	var slot: int = int(t / 0.05)
	if slot != int(a.get("hx_slot", -1)):
		a["hx_slot"] = slot
		a["hx_n"] = 0
	var sd: float = float(e.id) * 0.37 + t * 11.0
	if int(a.hx_n) >= 6 or PF.h(sd + 9.0) < 0.3:   # 限量 + 三成跳过（预审报刀口一串等距重复）
		return
	a.hx_n = int(a.hx_n) + 1
	var p: Vector2 = e.pos + Vector2((PF.h(sd + 4.0) - 0.5) * 14.0, -12.0 + (PF.h(sd + 5.0) - 0.5) * 12.0)
	var ang: float = PF.h(sd) * PI
	var one: bool = PF.h(sd + 6.0) < 0.35   # 有的只一道、有的十字
	for q in (1 if one else 2):   # 刀口：长短 / 交叉角 / 先后都错开
		var dv := Vector2.from_angle(ang + q * (0.9 + 0.9 * PF.h(sd + 2.0)))
		var L: float = (36.0 if q == 0 else 22.0) * (0.6 + 0.8 * PF.h(sd + q * 1.3))
		u.shape({"kind": "blade", "a": p - dv * L, "b": p + dv * L, "w": 3.0 - q, "col": Color(0.9, 0.9, 0.88), "glow": Color(0.35, 0.35, 0.4), "grow": 0.0, "life": 0.05 + 0.04 * PF.h(sd + 7.0), "fo": 0.04, "delay": 0.01 * q + 0.02 * PF.h(sd + 8.0)})
	PF.particles(u, p, 20, "ult_burst_s", [Color(0.46, 0.47, 0.5), LA_ICE.darkened(0.45)], 0.0, sd, 34.0)


## ---- 拉普兰德 pixfx（docs/199 §7.10，开关 ult/la_fx_v2 缺省 1；0 = 程序白刃十字版）
## 审阅 10-30「冷蓝，不要纯白 X」：每圈 12 道双刃十字剑气 = fx_la_x1–4（冷蓝两道弯月刃交叉，每圈按 vseed 挑变体、隔道翻面），往外飞到 R、尾段淡；
## 一圈细弯刃旋环 fx_la_ring2–4（淡、跟剑气同速扩到 R 就散） 从 40 扩到 R（跟剑气同速、转着走）+ 脚底一团小旋刃（地面层，不画在她身上）；断喝末圈 = 加宽加长的十字刃
const LA_X := ["fx_la_x1", "fx_la_x2", "fx_la_x3", "fx_la_x4"]


const LA_RING := ["fx_la_ring2", "fx_la_ring3", "fx_la_ring4"]   # fx_la_ring1 粗旋涡太重（四圈叠成满屏蓝墙），只留给脚底小旋刃 fx_la_whirl


const LA_WHIRL := "fx_la_whirl"


const LA_COL := Color(0.75, 0.9, 1.0)


## ---- 拉普兰德「狂舞乱砍」（docs/199 §7.11，开关 ult/la_fx_v3 缺省 1；0 = §7.10 十字剑气圈版）。用户 10-30 认可方向：
## 对前方扇形高频乱砍，每道剑气角度 / 长短 / 弯度都不同、有交叉有残缺，冷蓝夹狼的银白，越砍越快越乱，最后一道最大的横斩收尾。
## 只改画面：剑气在 0 → 末圈时刻（gap ×（n−1））之间按哈希撒（间隔 0.06 → 0.02 秒），末圈落横斩；判定仍是原来的四圈全向（时序 / 扇形化列给协调人）
const LA_SILVER := Color(0.9, 0.9, 0.88)   # 用户 10-31「剑气改成灰白的」：银白 / 灰两色，去掉冷蓝


const LA_ICE := Color(0.68, 0.68, 0.7)


static func _la_v3(u) -> bool:
	return Bal.v("ult/la_fx_v3", 1.0) > 0.0 and _la_v2(u) and u.fx_ready(IR_SLASH[0])


## 一道乱砍剑气：p 中点、ang 方向、ln 长；sd 哈希定变体 / 弯度 / 翻面 / 残缺 / 颜色
static func _la_cut(u, p: Vector2, ang: float, ln: float, sd: float, life: float, col: Color, thick := 1.0, whole := false, vel := Vector2.ZERO, delay := 0.0) -> void:
	var nm := PF.pick(u, IR_SLASH, sd * 0.41)
	var t: Texture2D = u._strip_tex(nm)
	var tw: float = PF.tex_w(u, nm)
	var dv := Vector2.from_angle(ang)
	var o := {"ang": ang, "o": Vector2(0.0, t.get_height() * 0.5), "sx": ln / tw, "sy": thick * (1.0 if whole else 0.55 + 1.1 * PF.h(sd + 5.0)) * (1.0 if PF.h(sd + 2.0) < 0.5 else -1.0),
		"rev": 0.035, "rev0": 0.1, "life": life, "fade": life * 0.6, "col": col}
	if vel != Vector2.ZERO:   # 飞行剑气：整道跟着飞，不逐渐显现、不残缺
		# 弧面一律朝飞行方向（朝外）：贴图的弧凸向本地 +y，按它和速度的点积定翻面（用户 11-01「剑气的方向应该都是朝外的」，原来按哈希随机翻，一半朝里）
		var conv: float = 1.0 if Vector2.from_angle(ang + PI * 0.5).dot(vel) >= 0.0 else -1.0
		o["sy"] = absf(float(o.sy)) * conv
		o.erase("rev")
		o["v"] = vel
		o["delay"] = delay
		o["fade"] = life * 0.35
		whole = true
	if not whole and PF.h(sd + 8.0) < 0.3:   # 残缺：只截中间一段
		var uw: float = t.get_width() * (0.45 + 0.35 * PF.h(sd + 9.0))
		o["ux"] = floorf(PF.h(sd + 10.0) * (t.get_width() - uw))
		o["uw"] = uw
	u.strip(nm, p - dv * ln * 0.5, o)


## 用户 10-31「剑气是全部往前飞行的，不是凭空出现；相当于她普攻剑气的 pro max 版本」（开关 ult/la_fly_wave 缺省 1）：
## 每道剑气从她身前发出（弧面垂直于飞行方向，像普攻的剑气波），以 ult/la_wave_spd（1900）飞到扇形尽头、尾段淡；长 220–420、粗 2–3 倍，
## 后面拖一层暗冷蓝残影（晚 0.03 秒同速）；方向在扇形里按哈希散、越到后面越乱；偶尔一道双刃十字同飞。判定仍是四圈扫
static func _la_fly_wave(u, a: Dictionary, dv: Vector2, sd: float, pr: float, i: int) -> void:
	var spd: float = Bal.v("ult/la_wave_spd", 1900.0)
	var p0: Vector2 = Vector2(a.org) + Vector2(a.d) * (float(Bal.v("ult/la_back", 100.0)) + 40.0) + dv.orthogonal() * (PF.h(sd + 2.2) - 0.5) * 60.0
	var life: float = float(a.R) / spd
	var ang: float = dv.angle() + PI * 0.5 + (PF.h(sd + 3.0) - 0.5) * lerpf(0.3, 0.8, pr)
	var ln: float = lerpf(150.0, 260.0, PF.h(sd + 4.0))   # 用户 10-31「稍微小一点，现在太粗糙」：长 220–420 → 150–260、粗 2–3 → 1.1–1.5（放大过头像素块糊）
	var th: float = lerpf(1.1, 1.5, PF.h(sd + 5.5))
	var col: Color = LA_SILVER if i % 3 == 1 else LA_ICE
	if _la_r3():   # 第三轮：刀身细一档 + 细亮刀芯，边缘干净；不画厚残影、不叠冷蓝十字刃
		_la_cut(u, p0, ang, ln, sd, life, Color(col.darkened(0.12), 0.85), th * 0.45, true, dv * spd)
		_la_cut(u, p0, ang, ln * 0.92, sd, life * 0.85, Color(0.97, 0.97, 0.95, 0.95), th * 0.16, true, dv * spd)
		if i % 4 == 0:
			PF.particles(u, p0, 30, "ult_burst_s", [Color(0.5, 0.5, 0.53), LA_ICE.darkened(0.3)], 0.0, sd, 40.0)
		return
	_la_cut(u, p0, ang, ln * 0.95, sd + 0.5, life, Color(0.4, 0.4, 0.43, 0.55), th * 1.25, true, dv * spd, 0.03)   # 残影
	_la_cut(u, p0, ang, ln, sd, life, Color(col, 0.95), th, true, dv * spd)
	if PF.h(sd + 7.0) < 0.18:
		var xn := PF.pick(u, LA_X, sd)
		u.strip(xn, p0, {"ang": dv.angle(), "sc": 90.0 / PF.tex_w(u, xn), "life": life, "fade": life * 0.35, "v": dv * spd * 0.9, "col": Color(1.25, 1.0, 0.85)})   # 十字刃原图冷蓝，压成灰白
	if i % 4 == 0:
		PF.particles(u, p0, 40, "ult_burst_s", [LA_ICE, LA_SILVER], 0.0, sd, 50.0)


static func _la_frenzy(u, a: Dictionary, t: float) -> void:
	var T: float = float(a.gap) * (int(a.n) - 1)
	var R: float = a.R
	var fw: Vector2 = a.face
	while float(a.sl_t) <= t and float(a.sl_t) < T - 0.02:
		var i: int = a.sl_i
		var pr: float = float(a.sl_t) / T
		var sd: float = float(a.vs) * 0.37 + i * 3.17
		var spread: float = float(a.half) * 1.8 if a.get("fwd", false) else 2.4
		var dv: Vector2 = fw.rotated((PF.h(sd) - 0.5) * spread)   # 前方（朝前版铺满扇形 ±0.9 半角；旧版 ±69°）
		if a.get("fwd", false) and Bal.v("ult/la_fly_wave", 1.0) > 0.0:
			_la_fly_wave(u, a, dv, sd, pr, i)
			a.sl_i = i + 1
			a.sl_t = float(a.sl_t) + lerpf(0.05, 0.03, pr)
			continue
		var p: Vector2 = (Vector2(a.org) if a.get("fwd", false) else Vector2(a.c)) + dv * R * (0.18 + 0.68 * PF.h(sd + 1.0))
		var ang: float = dv.angle() + PI * 0.5 + (PF.h(sd + 3.0) - 0.5) * PI * lerpf(0.45, 1.0, pr)   # 越砍越乱
		var ln: float = lerpf(260.0, 560.0, PF.h(sd + 4.0)) * (0.9 + 0.3 * pr)
		var col: Color = LA_SILVER if i % 3 == 1 else LA_ICE
		var th: float = lerpf(1.8, 2.8, PF.h(sd + 5.5))   # 粗：用户「太卵」
		_la_cut(u, p - Vector2.from_angle(ang) * 26.0, ang, ln * 0.9, sd + 0.5, 0.18, Color(0.4, 0.4, 0.43, 0.55), th * 1.3)   # 后一层暗灰残影，给刀身厚度
		_la_cut(u, p, ang, ln, sd, 0.26 + 0.1 * PF.h(sd + 6.0), Color(col, 0.95), th)
		if i % 2 == 0:
			PF.particles(u, p + Vector2(0, 10), 40, "ult_ember", [Color(0.6, 0.6, 0.6)], 0.02, sd, 60.0)
		if PF.h(sd + 7.0) < 0.22:   # 偶尔一道双刃十字
			var xn := PF.pick(u, LA_X, sd)
			u.strip(xn, p, {"ang": ang, "sc": 110.0 / PF.tex_w(u, xn), "life": 0.16, "fade": 0.1, "v": dv * 500.0, "col": Color(1.25, 1.0, 0.85)})
		if i % 5 == 0:
			PF.particles(u, p, 60, "ult_burst_s", [LA_ICE, LA_SILVER], 0.0, sd, 60.0)
		a.sl_i = i + 1
		a.sl_t = float(a.sl_t) + (lerpf(0.045, 0.028, pr) if a.get("fwd", false) else lerpf(0.06, 0.02, pow(pr, 1.2)))   # 朝前版：几乎匀速连斩，越到后面略密


static func _la_wave_v3(u, a: Dictionary, o, i: int, c: Vector2, R: float) -> void:
	var vs: float = float(a.vs) + i * 7.0
	o.play_vis_anim("attack")
	if _la_r3() and a.get("fwd", false):
		u.shake(3.0, 0.12)   # 每圈出手一记轻震（用户 10-31 认可 3 px / 0.12 秒）
	if i != int(a.n) - 1:
		return
	# 收尾横斩：屏幕横向贯穿约 2.2R、最长，下面一层冷蓝宽影；顿帧 + 冷光 + 中心一团银蓝粒子
	u.g.vfx.stop(Bal.v("ult/la_hitstop", 0.1), "ult", true)
	var ang: float = (PF.h(vs + 1.0) - 0.5) * 0.24
	if a.get("fwd", false):   # 朝前版：横斩横在扇形中段、垂直于朝向
		c = Vector2(a.org) + Vector2(a.d) * R * 0.45
		ang = Vector2(a.d).orthogonal().angle() + (PF.h(vs + 1.0) - 0.5) * 0.24
		R = R * sin(minf(float(a.half), PI * 0.5)) * 0.5   # 半角超过 90° 后 sin 回落，横斩按 90° 封顶（11-02 扩大范围）
	var dv := Vector2.from_angle(ang)
	var n0: int = u.shapes.size()
	_la_cut(u, c + dv.orthogonal() * 14.0, ang, R * 2.3, vs + 101.0, 0.45, Color(LA_ICE, 0.55), 1.3, true)   # 一整道（两段拼会成海鸥翅膀形）
	_la_cut(u, c, ang, R * 2.2, vs + 101.0, 0.5, Color(0.86, 0.86, 0.84, 0.9), 0.95, true)   # 压暗（预审报横斩发白）
	if _la_r3() and a.get("fwd", false):   # 第三轮：细亮刀芯（一帧到位、0.18 秒冷掉）+ 沿斩线 6 处命中爆点错开炸开
		_la_cut(u, c, ang, R * 2.15, vs + 101.0, 0.18, Color(0.98, 0.98, 0.96, 1.0), 0.3, true)
		for q in 6:
			var hq: float = PF.h(vs + q * 2.9)
			var pq: Vector2 = c + dv * (float(q) / 5.0 - 0.5 + (hq - 0.5) * 0.12) * R * 1.9 + dv.orthogonal() * (hq - 0.5) * 24.0
			u.shape({"kind": "circle", "c": pq, "r": 16.0 + 14.0 * hq, "col": Color(0.88, 0.88, 0.86), "fill": 0.8, "life": 0.05, "delay": 0.02 + 0.025 * q})
			PF.particles(u, pq, 300, "ult_burst", [Color(0.5, 0.51, 0.54), LA_ICE.darkened(0.5)], 0.02 + 0.025 * q, vs + q * 4.0, 60.0 + 40.0 * hq)
		u.shake(3.0, 0.12)
	if a.get("fwd", false) and Bal.v("ult/la_final_hf", 1.0) > 0.0:   # 11-01 细调：收尾横斩是全招最重一拍 → 冲击帧（横斩进剪影）
		PF.hf_since(u, n0)
		PF.hf_on(u, a)
	if a.get("fwd", false) and Bal.v("ult/la_r2", 1.0) > 0.0:   # 11-01 第二轮：横斩在地上留一道暗刀口（先亮后冷、慢慢褪），沿刀口崩出几道不规整细裂缝
		_la_cut(u, c, ang, R * 2.1, vs + 101.0, 1.4, Color(0.14, 0.14, 0.17, 0.85), 0.5, true)
		u.shapes[u.shapes.size() - 1]["layer"] = "back"
		for q in 4:
			var pq: Vector2 = c + dv * (PF.h(vs + q * 3.1) - 0.5) * R * 1.6
			var sg: float = 1.0 if q % 2 == 0 else -1.0
			PF.cracks(u, ["fx_sg_fork1", "fx_sg_fork2", "fx_sg_fork3", "fx_sg_fork4"], pq, [(dv.orthogonal() * sg).angle() + (PF.h(vs + q) - 0.5) * 1.0], [80.0 + 70.0 * PF.h(vs + q * 1.7)],
				{"seed": vs + q * 5.0, "r0": 4.0, "rev": 0.06, "rev0": 0.0, "delay": 0.0, "life": 1.3, "fade": 0.7, "small": 0.4, "big": 0.5,
				"col": Color(0.9, 0.9, 0.92), "col1": Color(0.16, 0.16, 0.19, 0.9), "cold": 0.12})
	u.light(c, R * 1.2, LA_ICE, 0.3 if not (a.get("fwd", false) and Bal.v("ult/la_r2", 1.0) > 0.0) else 0.15)
	PF.particles(u, c, 200 if not a.get("fwd", false) else 60, "ult_burst_s", [LA_ICE, LA_SILVER] if not a.get("fwd", false) else [LA_ICE.darkened(0.3), LA_ICE.darkened(0.5)], 0.04, vs + 3.0, 140.0)   # 11-01：朝前版叠上空气爆破成一团白，压暗减量
	if a.get("fwd", false):   # 用户 10-31：最后接一个空气爆破——横斩之后 0.12 秒，斩线中点一圈冷白气浪炸开（尘浪环三种挑一）+ 一大团银蓝粒子 + 尘
		var bc: Vector2 = c
		var br: float = float(a.R) * 0.55
		# 11-01 细调：原用推进之王粗块尘浪环 + 500 颗灰白粒子（录像里是白团 + 灰烟甜甜圈 + 满屏白点，像放烟花）→
		# 气压一下撕开：两道碎裂细冲击波（一快一慢、带缺口）+ 少量压暗的银灰碎屑沿斩线两侧甩出 + 几团逐帧烟尘
		var r2: bool = Bal.v("ult/la_r2", 1.0) > 0.0
		u.shape({"kind": "ring", "c": bc, "r": br, "r1": br * 0.12, "w": 6.5, "col": Color(0.78, 0.8, 0.82) if not r2 else Color(0.6, 0.62, 0.66), "life": 0.32, "delay": 0.12})
		u.shape({"kind": "ring", "c": bc, "r": br * 0.7, "r1": br * 0.1, "w": 3.0, "col": Color(0.55, 0.58, 0.62), "life": 0.45, "delay": 0.18})
		if r2:   # 11-01 第二轮：录像里中心还是一团白点 → 碎屑只往斩线两侧（垂直斩向）甩、颜色再压一档；烟尘改成沿刀口两侧各一排往外推（气压撕开）
			for sg in [-1.0, 1.0]:
				PF.particles(u, bc + dv.orthogonal() * sg * br * 0.25, 30, "ult_burst_s", [Color(0.38, 0.39, 0.42), LA_ICE.darkened(0.6)], 0.12, vs + 9.0 + sg, br * 0.5)
				for q in 3:
					var pq: Vector2 = bc + dv * (q - 1.0) * br * 0.55 + dv.orthogonal() * sg * 30.0
					PF.dust(u, pq, 130.0 + 50.0 * PF.h(vs + q * 2.0 + sg), 0.13 + 0.04 * q, vs + q + sg * 5.0, dv.orthogonal() * sg * 120.0, Color(0.42, 0.44, 0.48))
		else:
			PF.particles(u, bc, 70, "ult_burst", [Color(0.5, 0.51, 0.53), LA_ICE.darkened(0.5)], 0.12, vs + 9.0, br * 0.9)
			PF.particles(u, bc, 50, "ult_ember", [Color(0.5, 0.5, 0.52)], 0.2, vs + 4.0, br * 0.6)
			for q in 3:
				var dq: Vector2 = dv * (1.0 if q % 2 == 0 else -1.0) * (0.35 + 0.25 * PF.h(vs + q)) * br
				PF.dust(u, bc + dq, 150.0 + 60.0 * PF.h(vs + q * 2.0), 0.14 + 0.05 * q, vs + q, dq.normalized() * 70.0, Color(0.5, 0.52, 0.55))
			u.light(bc, br * 1.4, LA_ICE, 0.3)
		var sfx: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() and not r2 else null   # 第二轮：硬写的通用 boom 去掉（和 ult_audio 的 air 叠成两声）
		if sfx != null:
			sfx.play("boom", -2.0, 1.3)


static func _la_v2(u) -> bool:
	return Bal.v("ult/la_fx_v2", 1.0) > 0.0 and u.fx_ready(LA_X[0]) and u.fx_ready(LA_RING[0]) and u.fx_ready(LA_WHIRL)


static func _la_wave_v2(u, a: Dictionary, o, i: int, c: Vector2, R: float, fly: float, spd: float, a0: float, nb: int, bark: bool) -> void:
	var vs: float = PF.vseed(u, c) + i * 7.0
	var len: float = 150.0 if bark else 96.0   # 剑气宽（世界）
	for k in nb:   # 每道各挑变体、大小 0.75–1.25、转角 ±0.35、起点 30–70（同时飞到 R；飞行方向 = 判定方向不变）
		var dv := Vector2.from_angle(a0 + TAU * k / nb)
		var hh: float = PF.h(vs + k * 1.7)
		var name := PF.pick(u, LA_X, vs * 0.31 + k * 2.3)
		var r0: float = 30.0 + 40.0 * PF.h(hh * 13.0)
		u.strip(name, c + dv * r0, {"ang": dv.angle() + (PF.h(hh * 5.0) - 0.5) * 0.7, "sc": len / PF.tex_w(u, name) * (0.75 + 0.5 * hh), "sx": 1.4 if bark else 1.0,
			"sy": 1.0 if PF.h(hh * 3.0) < 0.5 else -1.0, "v": dv * spd * (R - r0) / (R - 40.0), "life": fly + 0.04, "fade": 0.1, "col": Color(1.05, 1.05, 1.05)})
	PF.ring(u, LA_RING, c, 50.0, R, fly, fly + 0.06, {"seed": vs, "layer": "back", "fade": fly * 0.6, "col": Color(1.0, 1.0, 1.0, 0.3)})
	var rr: float = PF.tex_w(u, LA_WHIRL) * 0.5
	u.strip(LA_WHIRL, c, {"sx": -1.0 if i % 2 == 1 else 1.0, "layer": "back", "sc": 70.0 / rr, "sc1": 95.0 / rr, "scd": 0.2, "spin": 14.0 * (1.0 if i % 2 == 0 else -1.0), "ang": PF.h(vs) * TAU, "life": 0.24, "fade": 0.12})
	u.light(c, 220.0, LA_COL, 0.15)
	o.play_vis_anim("attack")

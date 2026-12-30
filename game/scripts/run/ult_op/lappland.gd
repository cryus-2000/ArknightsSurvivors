## docs/415 第 5 步：lappland 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


## 用户 10-31「拉普兰德改成往前攻击，高频剑气保留但朝前方乱砍，不要绕身」：判定是前方扇形——顶点在她身后 ult/la_back（100），半角 ult/la_half、
## 半径 ult/la_fr（按 ult_bench --area 定到标准面积 950 千平方像素 ±15%，docs/199 §5.10）；四圈剑气按时序从顶点往外扫（每圈 1/n、沉默、断喝末圈击退），
## 只打扇形里的；乱砍剑气铺满扇形、越砍越快越乱，收尾横斩横在扇形中段、垂直于朝向
static func _la_in(a: Dictionary, p: Vector2) -> bool:
	var v: Vector2 = p - Vector2(a.org)
	return v.length() < 60.0 or absf(angle_difference(Vector2(a.d).angle(), v.angle())) <= float(a.half)


static func _la_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var n: int = 5 if rt == "rage" else 4
	# 用户 10-31「斩击太卵太短，要连续不断」：圈与圈拉开到 la_fwd_gap，连续斩约 1.5 秒（狂暴路线同比 × 0.8）
	var gap: float = Bal.v("ult/la_fwd_gap", 0.5) * (0.8 if rt == "rage" else 1.0)
	var segs: Array = []
	var wd: Array = []
	for i in n:
		segs.append({})
		wd.append(false)
	var dn: Vector2 = d.normalized()
	var bk: float = Bal.v("ult/la_back", 100.0)
	var R: float = Bal.v("ult/la_fr", 860.0) + bk
	var a := {"c": o.pos, "R": R, "rc": R * Bal.v("ult/la_core", 0.872), "n": n, "gap": gap, "fly": Bal.v("ult/la_fly", 0.24), "f": 1.0 / n,
		"segs": segs, "wd": wd, "fired": 0, "bark": rt == "bark",
		"d": dn, "half": Bal.v("ult/la_half", 1.0), "org": o.pos - dn * bk, "vs": PF.vseed(u, o.pos), "sl_t": 0.0, "sl_i": 0}
	o.face_to(dn.angle())
	return a


static func _la_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var n: int = a.n
	var gap: float = a.gap
	var fly: float = a.fly
	var R: float = a.R
	var rc: float = a.rc
	_la_frenzy(u, a, t)
	while int(a.fired) < n and t >= gap * int(a.fired):
		_la_wave(u, a, o, int(a.fired))
		a.fired = int(a.fired) + 1
	var c: Vector2 = a.org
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
			if hit_now:
				_la_hit_fx(u, a, e, t)
			if hit_now and not e.dead and not e.boss:
				var sl: float = Bal.v("ult/la_silence", 4.0) * (0.5 if e.elite else 1.0)
				g.enemies_sys.silence(e, g.t + sl)
				e["seal_t"] = maxf(float(e.get("seal_t", 0.0)), g.t + sl)   # 甲壳 / 潮盾失效（同天赋「精神摧毁」的封印状态）
				e["seal_look"] = "cross"
				e["seal_by"] = str(o.id)
	return int(a.fired) >= n and t >= gap * (n - 1) + fly + 0.05


## ---- 拉普兰德第三轮（用户 11-01「必杀技我觉得需要点打击感，并且现在的有点过于粗糙」）：
## ① 命中：剑气扫到谁，谁身上就闪一记细十字刀口（白芯 0.06 秒、一帧到位），每 0.05 秒至多 6 处（不糊屏）；
## ② 剑气本体变细变利：「银灰刀身 + 细亮刀芯」两层，边缘干净；
## ③ 每圈出手轻震 3 px / 0.12 秒（用户 10-31 认可的量级），收尾横斩再震一次并加一道细亮刀芯。只有画面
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
	# docs/429 第 5 项：刀口旁的一小撮压暗碎屑（PF.particles）删了


const LA_SILVER := Color(0.9, 0.9, 0.88)   # 用户 10-31「剑气改成灰白的」：银白 / 灰两色，去掉冷蓝


const LA_ICE := Color(0.68, 0.68, 0.7)


## 一道剑气：p 中点、ang 方向、ln 长；sd 哈希定变体 / 翻面
static func _la_cut(u, p: Vector2, ang: float, ln: float, sd: float, life: float, col: Color, thick := 1.0, vel := Vector2.ZERO) -> void:
	var nm := PF.pick(u, IR_SLASH, sd * 0.41)
	var t: Texture2D = u._strip_tex(nm)
	var tw: float = PF.tex_w(u, nm)
	var dv := Vector2.from_angle(ang)
	var o := {"ang": ang, "o": Vector2(0.0, t.get_height() * 0.5), "sx": ln / tw, "sy": thick * (1.0 if PF.h(sd + 2.0) < 0.5 else -1.0),
		"rev": 0.035, "rev0": 0.1, "life": life, "fade": life * 0.6, "col": col}
	if vel != Vector2.ZERO:   # 飞行剑气：整道跟着飞，不逐渐显现
		# 弧面一律朝飞行方向（朝外）：贴图的弧凸向本地 +y，按它和速度的点积定翻面（用户 11-01「剑气的方向应该都是朝外的」，原来按哈希随机翻，一半朝里）
		var conv: float = 1.0 if Vector2.from_angle(ang + PI * 0.5).dot(vel) >= 0.0 else -1.0
		o["sy"] = absf(float(o.sy)) * conv
		o.erase("rev")
		o["v"] = vel
		o["delay"] = 0.0
		o["fade"] = life * 0.35
	u.strip(nm, p - dv * ln * 0.5, o)


## 用户 10-31「剑气是全部往前飞行的，不是凭空出现；相当于她普攻剑气的 pro max 版本」：
## 每道剑气从她身前发出（弧面垂直于飞行方向，像普攻的剑气波），以 ult/la_wave_spd（1900）飞到扇形尽头、尾段淡；
## 方向在扇形里按哈希散、越到后面越乱。判定仍是四圈扫
static func _la_fly_wave(u, a: Dictionary, dv: Vector2, sd: float, pr: float, i: int) -> void:
	var spd: float = Bal.v("ult/la_wave_spd", 1900.0)
	var p0: Vector2 = Vector2(a.org) + Vector2(a.d) * (float(Bal.v("ult/la_back", 100.0)) + 40.0) + dv.orthogonal() * (PF.h(sd + 2.2) - 0.5) * 60.0
	var life: float = float(a.R) / spd
	var ang: float = dv.angle() + PI * 0.5 + (PF.h(sd + 3.0) - 0.5) * lerpf(0.3, 0.8, pr)
	var ln: float = lerpf(150.0, 260.0, PF.h(sd + 4.0))   # 用户 10-31「稍微小一点，现在太粗糙」：长 220–420 → 150–260、粗 2–3 → 1.1–1.5（放大过头像素块糊）
	var th: float = lerpf(1.1, 1.5, PF.h(sd + 5.5))
	var col: Color = LA_SILVER if i % 3 == 1 else LA_ICE
	# 第三轮：刀身细一档 + 细亮刀芯，边缘干净
	_la_cut(u, p0, ang, ln, sd, life, Color(col.darkened(0.12), 0.85), th * 0.45, dv * spd)
	_la_cut(u, p0, ang, ln * 0.92, sd, life * 0.85, Color(0.97, 0.97, 0.95, 0.95), th * 0.16, dv * spd)


static func _la_frenzy(u, a: Dictionary, t: float) -> void:
	var T: float = float(a.gap) * (int(a.n) - 1)
	while float(a.sl_t) <= t and float(a.sl_t) < T - 0.02:
		var i: int = a.sl_i
		var pr: float = float(a.sl_t) / T
		var sd: float = float(a.vs) * 0.37 + i * 3.17
		var dv: Vector2 = Vector2(a.d).rotated((PF.h(sd) - 0.5) * float(a.half) * 1.8)   # 铺满扇形 ±0.9 半角
		_la_fly_wave(u, a, dv, sd, pr, i)
		a.sl_i = i + 1
		a.sl_t = float(a.sl_t) + lerpf(0.05, 0.03, pr)


## 出一圈：剑气由 _la_frenzy 按时刻撒，这里只播动作 + 轻震，末圈落横斩（不画脚底旋刃：会压在她身上）
static func _la_wave(u, a: Dictionary, o, i: int) -> void:
	a.c = o.pos
	var vs: float = float(a.vs) + i * 7.0
	o.play_vis_anim("attack")
	u.shake(3.0, 0.12)   # 每圈出手一记轻震（用户 10-31 认可 3 px / 0.12 秒）
	if i != int(a.n) - 1:
		return
	# 收尾横斩：横在扇形中段、垂直于朝向，约 2.2R、最长；顿帧 + 冷光
	u.g.vfx.stop(Bal.v("ult/la_hitstop", 0.1), "ult", true)
	var c: Vector2 = Vector2(a.org) + Vector2(a.d) * float(a.R) * 0.45
	var ang: float = Vector2(a.d).orthogonal().angle() + (PF.h(vs + 1.0) - 0.5) * 0.24
	var R: float = float(a.R) * sin(minf(float(a.half), PI * 0.5)) * 0.5   # 半角超过 90° 后 sin 回落，横斩按 90° 封顶（11-02 扩大范围）
	var dv := Vector2.from_angle(ang)
	var n0: int = u.shapes.size()
	_la_cut(u, c + dv.orthogonal() * 14.0, ang, R * 2.3, vs + 101.0, 0.45, Color(LA_ICE, 0.55), 1.3)   # 一整道（两段拼会成海鸥翅膀形）
	_la_cut(u, c, ang, R * 2.2, vs + 101.0, 0.5, Color(0.86, 0.86, 0.84, 0.9), 0.95)   # 压暗（预审报横斩发白）
	# 第三轮：细亮刀芯（一帧到位、0.18 秒冷掉）+ 沿斩线 6 处命中爆点错开炸开
	_la_cut(u, c, ang, R * 2.15, vs + 101.0, 0.18, Color(0.98, 0.98, 0.96, 1.0), 0.3)
	for q in 6:
		var hq: float = PF.h(vs + q * 2.9)
		var pq: Vector2 = c + dv * (float(q) / 5.0 - 0.5 + (hq - 0.5) * 0.12) * R * 1.9 + dv.orthogonal() * (hq - 0.5) * 24.0
		u.shape({"kind": "circle", "c": pq, "r": 16.0 + 14.0 * hq, "col": Color(0.88, 0.88, 0.86), "fill": 0.8, "life": 0.05, "delay": 0.02 + 0.025 * q})
		PF.particles(u, pq, 300, "ult_burst", [Color(0.5, 0.51, 0.54), LA_ICE.darkened(0.5)], 0.02 + 0.025 * q, vs + q * 4.0, 60.0 + 40.0 * hq)
	u.shake(3.0, 0.12)
	if Bal.v("ult/la_final_hf", 1.0) > 0.0:   # 11-01 细调：收尾横斩是全招最重一拍 → 冲击帧（横斩进剪影）
		PF.hf_since(u, n0)
		PF.hf_on(u, a)
	# 11-01 第二轮：横斩在地上留一道暗刀口（先亮后冷、慢慢褪），沿刀口崩出几道不规整细裂缝
	_la_cut(u, c, ang, R * 2.1, vs + 101.0, 1.4, Color(0.14, 0.14, 0.17, 0.85), 0.5)
	u.shapes[u.shapes.size() - 1]["layer"] = "back"
	for q in 4:
		var pq: Vector2 = c + dv * (PF.h(vs + q * 3.1) - 0.5) * R * 1.6
		var sg: float = 1.0 if q % 2 == 0 else -1.0
		PF.cracks(u, ["fx_sg_fork1", "fx_sg_fork2", "fx_sg_fork3", "fx_sg_fork4"], pq, [(dv.orthogonal() * sg).angle() + (PF.h(vs + q) - 0.5) * 1.0], [80.0 + 70.0 * PF.h(vs + q * 1.7)],
			{"seed": vs + q * 5.0, "r0": 4.0, "rev": 0.06, "rev0": 0.0, "delay": 0.0, "life": 1.3, "fade": 0.7, "small": 0.4, "big": 0.5,
			"col": Color(0.9, 0.9, 0.92), "col1": Color(0.16, 0.16, 0.19, 0.9), "cold": 0.12})
	u.light(c, R * 1.2, LA_ICE, 0.15)
	# 用户 10-31：最后接一个空气爆破——横斩之后 0.12 秒在斩线中点炸开。11-01 细调：原用推进之王粗块尘浪环 + 500 颗灰白粒子
	# （录像里是白团 + 灰烟甜甜圈 + 满屏白点，像放烟花）→ 气压一下撕开：两道细冲击波（一快一慢）+ 几团逐帧烟尘
	var bc: Vector2 = c
	var br: float = float(a.R) * 0.55
	u.shape({"kind": "ring", "c": bc, "r": br, "r1": br * 0.12, "w": 6.5, "col": Color(0.6, 0.62, 0.66), "life": 0.32, "delay": 0.12})
	u.shape({"kind": "ring", "c": bc, "r": br * 0.7, "r1": br * 0.1, "w": 3.0, "col": Color(0.55, 0.58, 0.62), "life": 0.45, "delay": 0.18})
	# 11-01 第二轮：录像里中心还是一团白点 → 碎屑只往斩线两侧（垂直斩向）甩、颜色再压一档；烟尘改成沿刀口两侧各一排往外推（气压撕开）
	for sg in [-1.0, 1.0]:   # docs/429 第 5 项：斩线两侧甩出的银灰碎屑（PF.particles）删了，留烟尘
		for q in 3:
			var pq: Vector2 = bc + dv * (q - 1.0) * br * 0.55 + dv.orthogonal() * sg * 30.0
			PF.dust(u, pq, 130.0 + 50.0 * PF.h(vs + q * 2.0 + sg), 0.13 + 0.04 * q, vs + q + sg * 5.0, dv.orthogonal() * sg * 120.0, Color(0.42, 0.44, 0.48))

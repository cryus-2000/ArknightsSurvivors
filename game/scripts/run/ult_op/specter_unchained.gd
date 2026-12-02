## docs/415 第 5 步：specter_unchained 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"


# ================================================================ 归溟幽灵鲨（§4.11）：巨锯放大、围着她转 3 秒，跟着队长走；期间不倒、受到的伤害 −50%


## 每 0.25 秒一圈（12 次），每次 8%；队长生命低于 50% 时每次 × (1 + 已损失生命 × 0.5)（精英 / Boss 封顶由 u.hit 管）。
## 对齐表里队长不动（§3.2 按 3 秒移动 400 算 46%），静止只罩住约 26%；原来加了一股往锯刃卷的吸力（ult/su_pull 每秒 90，锯外 200 内），
## 10-30 对齐表改成锯放大到 505（500 处精英、420 处 Boss 都在锯里），吸力缺省关掉
static func _su_start(u, o) -> Dictionary:
	var rt := _route(o)
	var g = u.g
	var dur: float = Bal.v("ult/su_t", 3.0)
	u.ev["undying_until"] = g.t + dur   # 期间不会倒下（squad.prevent_death 读）
	u.team_buff("ult:specter_saw", dur, [[&"dmg_taken", "mult", Bal.v("ult/su_taken", 0.5)]])
	o.play_vis_anim("attack")
	var col: Color = u._col(o)
	var steel: Color = col.lerp(Color.WHITE, 0.25)
	var a := {"dur": dur, "tick": 0, "n": int(Bal.v("ult/su_ticks", 12.0)), "beast": rt == "beast", "elegy": rt == "elegy", "teeth": [], "fx": [], "spin": 0.0}
	if sp_bounce(u):   # 弹射撕裂（ult/sp_bounce，用户 10-30 新设计）：红黑剪影在敌人间弹射 + 收尾巨锯
		sb_start(u, a, o, o.pos)
	elif sp_v2(u):   # 巨锯 v2：一张整圈锯贴图（ult/sp_saw_v2）
		sp_start(u, a, o.pos)
	else:
		a["rim"] = _keep(u, a, {"kind": "ring", "c": o.pos, "r": 60.0, "w": 14.0, "col": steel, "life": dur + 1.0})
		a["rim2"] = _keep(u, a, {"kind": "ring", "c": o.pos, "r": 40.0, "w": 4.0, "col": Color(0.75, 0.12, 0.16), "life": dur + 1.0})
		a["disk"] = _keep(u, a, {"kind": "circle", "c": o.pos, "r": 60.0, "col": col.darkened(0.4), "fill": 0.12, "life": dur + 1.0})
		for i in int(Bal.v("ult/su_teeth", 30.0)):   # 半径 340 → 505 时 20 → 30，齿距不变
			a.teeth.append(_keep(u, a, {"kind": "blade", "a": o.pos, "b": o.pos, "w": 9.0, "col": Color.WHITE, "glow": steel, "life": dur + 1.0}))
	if a.elegy:
		a["slowr"] = _keep(u, a, {"kind": "ring", "c": o.pos, "r": 60.0, "w": 3.0, "col": Color(0.4, 0.6, 0.9), "life": dur + 1.0})
	return a


static func _su_r(u, a: Dictionary) -> float:
	var R: float = aim_r("specter_unchained")
	if a.beast:   # 困兽：基础 310，随已损失生命放大（最多 +15%）
		var lost: float = 1.0 - clampf(u.g.hp / maxf(1.0, u.g.max_hp), 0.0, 1.0)
		R *= (310.0 / 340.0) * (1.0 + minf(0.15, lost * 0.3))   # 比缺省小同样比例（原 310 对 340）
	return R


static func _su_step(u, a: Dictionary, o, dt: float) -> bool:
	var g = u.g
	var t: float = a.t
	var c: Vector2 = o.pos
	var full_r: float = _su_r(u, a)
	var R: float = full_r * clampf(t / 0.2, 0.3, 1.0)   # 锯刃 0.2 秒放大到位
	var dur: float = a.dur
	a.spin = float(a.spin) + dt * 11.0
	var sp: float = a.spin
	if a.has("sp_saws"):
		sp_step(u, a, c, R, dt)
	elif a.has("rim"):
		a.rim.c = c
		a.rim.r = R
		a.rim2.c = c
		a.rim2.r = R - 30.0
		a.disk.c = c
		a.disk.r = R
	var nt: int = a.teeth.size()
	for i in nt:   # 锯齿：外缘一圈斜向的刃，跟着转
		var ang: float = sp + TAU * float(i) / float(nt)
		var s: Dictionary = a.teeth[i]
		s.a = c + Vector2.from_angle(ang) * (R - 22.0)
		s.b = c + Vector2.from_angle(ang + 0.16) * (R + 26.0)
	if a.has("slowr"):
		a.slowr.c = c
		a.slowr.r = R + 120.0
	for s in a.fx:
		_hold(s)
	# 吸力：锯外 200 以内的敌人往锯刃卷（Boss 不吸），已进锯的不再拉
	var pull: float = Bal.v("ult/su_pull", 0.0)   # 10-30 对齐表：锯放大到 505 后不再需要（原 90）
	if pull > 0.0 and t < dur:
		for e in u.in_circle(c, R + 200.0):
			if e.boss:
				continue
			var off: Vector2 = c - e.pos
			var dd: float = off.length()
			if dd > R * 0.7:
				g.enemies_sys.nudge(e, off / maxf(1.0, dd) * pull * dt)
	if a.elegy and t < dur:   # 阿戈尔挽歌：锯外 120 一圈减速场
		for e in u.in_circle(c, R + 120.0):
			if e.pos.distance_to(c) > R:
				g.enemies_sys.add_cc(e, -INF, 0.3)
	var n: int = a.n
	while int(a.tick) < n and t >= dur * float(int(a.tick) + 1) / float(n):
		a.tick = int(a.tick) + 1
		var hpk: float = clampf(g.hp / maxf(1.0, g.max_hp), 0.0, 1.0)
		var mul: float = (1.0 + (1.0 - hpk) * 0.5) if hpk < 0.5 else 1.0
		var fr: float = Bal.v("ult/su_frac", 1.0 / 12.0) * mul   # 12 次合计 1（原 0.08 × 12 = 0.96）
		var nb := 0
		var sbp: bool = a.has("sb") and int(a.tick) < n   # 弹射版：前 11 圈标 pre，冲击帧 / 顿帧落在最后巨锯落地那一下（用户 10-31）
		if a.has("sb") and int(a.tick) >= n:
			a["hf"] = true
			u.act["hf"] = true
		for e in u.in_circle(c, full_r):
			var de: float = e.pos.distance_to(c)
			_hit(u, a, o, e, fr, {"src": "巨锯", "edge": de > full_r * (1.0 - _edge_w()), "pre": sbp})
			if nb < 6 and de > full_r * 0.4:   # 锯过的地方飞血 / 火星（每圈最多 6 处）
				nb += 1
				if a.has("sp_saws"):
					sp_hit(u, a, e.pos, int(a.tick), nb)
					continue
				if a.has("sb"):
					sb_hit(a, e.pos)
					continue
				var tg: Vector2 = (e.pos - c).orthogonal().normalized()
				u.shape({"kind": "dots", "c": e.pos, "r": 18.0, "n": 5, "col": Color(0.85, 0.15, 0.2), "life": 0.25, "v": tg * 380.0})
				u.shape({"kind": "line", "a": e.pos, "b": e.pos + tg * 30.0, "w": 2.0, "col": Color(1.0, 0.9, 0.7), "life": 0.15, "v": tg * 600.0})
		if a.has("sb"):
			sb_tick(u, a, c, full_r, int(a.tick), n)
		elif a.has("sp_saws"):
			sp_tick(u, a, c, full_r, int(a.tick))
		else:
			_ring(u, c, full_r + 6.0, full_r + 6.0, Color(1, 1, 1), 0.12, 6.0)
		if int(a.tick) % 4 == 1:
			if not a.has("sb"):
				u.strip("fx_specter_saw_blood", c + Vector2(0, -6), {"sc": full_r / 70.0, "sy": 1.8})
			o.play_vis_anim("attack")
		o.screen_shake(0.25)
	if int(a.tick) >= n and a.has("sp_saws"):
		sp_end(u, a)
	return int(a.tick) >= n


# ---------------------------------------------------------------- docs/415：由 ult_fx_c.gd 挪来（只她用）
static func sp_v2(u) -> bool:
	return Bal.v("ult/sp_saw_v2", 1.0) > 0.0 and u.fx_ready(FC.SP_SAW)


static func sp_start(u, a: Dictionary, c: Vector2) -> void:
	var dur: float = a.dur
	a["sp_rr"] = PF.tex_w(u, FC.SP_SAW) * 0.5
	a["sp_vs"] = PF.vseed(u, c)
	a["sp_rot"] = PF.h(float(a.sp_vs)) * TAU
	a["sp_bite"] = 0.0
	a["sp_shadow"] = {"kind": "circle", "c": c, "r": 60.0, "col": Color(0.02, 0.03, 0.05), "fill": 0.28, "life": dur + 1.0, "layer": "back"}
	u.shape(a.sp_shadow)
	var saws: Array = []
	for k in [2, 1, 0]:   # 残影先画、本体最后（压在上面）
		saws.append(u.strip(FC.SP_SAW, c, {"sc": 0.1, "life": dur + 1.0, "col": Color(1, 1, 1, [1.0, 0.38, 0.18][k]), "k": k}))
	a["sp_saws"] = saws
	u.light(c, 260.0, Color(0.75, 0.8, 0.9), 0.2)


## 每帧：R = 当前锯半径（放大中）；锯齿尖落在 R + 26（原程序锯齿外端）
static func sp_step(u, a: Dictionary, c: Vector2, R: float, dt: float) -> void:
	a.sp_rot = float(a.sp_rot) + dt * Bal.v("ult/sp_spin", 7.5)
	a.sp_bite = maxf(0.0, float(a.sp_bite) - dt)
	var sc: float = (R + 26.0) / float(a.sp_rr)
	var bite: float = clampf(float(a.sp_bite) / 0.08, 0.0, 1.0)
	for s in a.sp_saws:
		var k: int = int(s.k)
		s.c = c
		s.sc = sc
		s.ang = -(float(a.sp_rot) - 0.075 * k)   # 顺时针转（锯齿朝顺时针勾）；残影落后
		if k == 0:
			var b: float = 1.0 + 0.35 * bite
			s.col = Color(b, b, b, 1.0)
	a.sp_shadow.c = c
	a.sp_shadow.r = R * 0.98


## 每一圈（0.25 秒）咬一下：亮一拍、短灯、锯缘 3 处迸火星（按哈希挑位置）
static func sp_tick(u, a: Dictionary, c: Vector2, R: float, tick: int) -> void:
	a.sp_bite = 0.08
	u.light(c, R * 1.05, Color(0.7, 0.74, 0.82), 0.12)
	var vs: float = float(a.sp_vs)
	for q in 3:
		var hh: float = PF.h(vs + tick * 7.0 + q * 3.1)
		var p: Vector2 = c + Vector2.from_angle(TAU * (q + hh) / 3.0 + tick * 0.9) * R
		PF.particles(u, p, 40, "ult_burst_s", FC.SP_SPARK, 0.0, vs + tick * 11.0 + q)


## 锯到的敌人（每圈最多 6 处，同原画法的计数）：红 / 银火星沿切线迸
static func sp_hit(u, a: Dictionary, p: Vector2, tick: int, i: int) -> void:
	var vs: float = float(a.sp_vs) + tick * 13.0 + i * 5.0
	PF.particles(u, p, 30, "ult_burst_s", [FC.SP_SPARK[2], FC.SP_SPARK[0]], 0.0, vs)
	if i % 2 == 0:
		u.grain("sh_shard", p, Vector2.from_angle(PF.h(vs) * TAU), Color(0.75, 0.15, 0.18), 4)


static func sp_end(u, a: Dictionary) -> void:
	for s in a.get("sp_saws", []):
		s.max = float(s.age) + 0.3
		s["fade"] = 0.3
	if a.has("sp_shadow"):
		a.sp_shadow.age = 0.0
		a.sp_shadow.max = 0.3


const SZ_SLASH := ["fx_sz_slash1", "fx_sz_slash2", "fx_sz_slash3"]


# ================================================================ 归溟幽灵鲨 · 弹射撕裂（ult/sp_bounce，用户 10-30 新设计）
## 她化成一道红黑剪影，像弹珠一样在敌人之间来回弹射，锯刃每碰到一个就撕开一道口子（撕裂痕 + 血红火花），越弹越快；
## 收尾那一圈落下一把巨型整圈锯（带血色光晕），在敌群中心转一下、锯开后消散。
## 判定 / 时序 / 伤害照旧（每 0.25 秒一圈、圈内全吃）：每圈把这一圈锯到的敌人位置串成弹射路线，第 i 圈弹 1 + i/3 下（越弹越快）。
## 弹射线 / 撕裂痕借铃兰的斩痕贴图染成血红 / 暗红；剪影 = 她待机帧第 0 帧染暗红。
const SB_RED := Color(0.85, 0.12, 0.12)


const SB_DARK := Color(0.22, 0.02, 0.04)


static func sp_bounce(u) -> bool:
	return Bal.v("ult/sp_bounce", 1.0) > 0.0 and u.fx_ready(FC.SP_SAW) and u.fx_ready(SZ_SLASH[0])


static func sb_start(u, a: Dictionary, o, c: Vector2) -> void:
	a["sb"] = true
	a["sb_vs"] = PF.vseed(u, c)
	a["sb_cur"] = c
	a["sb_pts"] = []
	var pr: Dictionary = o.portrait() if o.has_method("portrait") else {}
	a["sb_tex"] = str(pr.get("tex", ""))
	a["sb_fr"] = int(pr.get("frames", 1))
	u.light(c, 200.0, Color(0.5, 0.08, 0.1), 0.25)
	PF.particles(u, c, 60, "ult_burst_s", [SB_RED, SB_DARK], 0.0, float(a.sb_vs), 90.0)


## 这一圈锯到的敌人（每圈最多 6 处，同原计数）：记下位置给弹射路线用
static func sb_hit(a: Dictionary, p: Vector2) -> void:
	a.sb_pts.append(p)


## 红黑剪影闪现在 p（life 秒，delay 后出现），朝向 fs
static func _sb_ghost(u, a: Dictionary, p: Vector2, fs: float, delay: float, life: float) -> void:
	var tn: String = a.sb_tex
	if tn == "" or not u.fx_ready(tn):
		return
	var t: Texture2D = u._strip_tex(tn)
	var fw: float = t.get_width() / float(maxi(1, int(a.sb_fr)))
	u.strip(tn, p, {"ux": 0.0, "uw": fw, "o": Vector2(fw * 0.5, t.get_height() * 0.8), "sx": fs, "delay": delay, "life": life, "fade": life * 0.7,
		"col": Color(0.42, 0.04, 0.07, 0.9)})


static func sb_tick(u, a: Dictionary, c: Vector2, R: float, tick: int, n: int) -> void:
	var vs: float = float(a.sb_vs) + tick * 17.0
	var pts: Array = a.sb_pts
	a.sb_pts = []
	var nb: int = 1 + tick / 3   # 越弹越快：一圈 1 → 5 下
	var dt: float = 0.25 / float(nb)
	var cur: Vector2 = a.sb_cur
	for k in nb:
		var p: Vector2
		if k < pts.size():
			p = pts[int(PF.h(vs + k) * pts.size()) % pts.size()] if k > 0 else pts[0]
		else:   # 这圈没锯到几个：弹到圈内按哈希挑的点（角度 / 距离错开）
			p = c + Vector2.from_angle(PF.h(vs + k * 3.1) * TAU) * R * (0.35 + 0.6 * PF.h(vs + k * 7.7))
		if p.distance_to(cur) < 60.0:   # 同一点：往旁边错开
			p += Vector2.from_angle(PF.h(vs + k * 5.3) * TAU) * 120.0
		var dl: float = dt * k
		var ang: float = (p - cur).angle()
		var L: float = maxf(40.0, cur.distance_to(p))
		var name := PF.pick(u, SZ_SLASH, vs + k * 0.9)
		FC._sz_slash(u, name, cur, ang, L, {"sy": 0.55, "rev": minf(0.06, dt * 0.6), "rev0": 0.05, "delay": dl, "life": 0.3, "fade": 0.2,
			"col": Color(0.95, 0.2, 0.2, 0.95), "col1": Color(0.15, 0.02, 0.03, 0.8), "cold": 0.18})   # 弹射线：血红 → 暗红黑
		_sb_ghost(u, a, p, -1.0 if p.x < cur.x else 1.0, dl, 0.16)
		# 撕裂痕：落点一道短而粗的口子（转角按哈希），血红爆亮冷成暗红，留在地上
		var ta: float = ang + PI * 0.5 + (PF.h(vs + k * 2.3) - 0.5) * 1.2
		var tl: float = 70.0 + 60.0 * PF.h(vs + k * 4.4)
		var tn := PF.pick(u, SZ_SLASH, vs + k * 1.7 + 3.0)
		FC._sz_slash(u, tn, p - Vector2.from_angle(ta) * tl * 0.5, ta, tl, {"layer": "back", "sy": 0.45 * (-1.0 if PF.h(vs + k) < 0.5 else 1.0), "rev": 0.04, "delay": dl + 0.02,
			"life": 0.9, "fade": 0.5, "col": Color(1.0, 0.3, 0.25, 1.0), "col1": SB_DARK, "cold": 0.35})
		PF.particles(u, p, 40, "ult_burst_s", [SB_RED, FC.SP_SPARK[0]], dl, vs + k * 11.0, 80.0)
		# 弹到这里锯一下（用户 10-31「闪出去弹射的时候也要带锯子」）：一把小锯落在落点转一下（缓出放大、快转、淡出）+ 火星
		var rr: float = PF.tex_w(u, FC.SP_SAW) * 0.5
		var sr: float = 80.0 + 24.0 * PF.h(vs + k * 6.1)   # 用户 10-31「小圆锯没看出来，画大一点」
		u.strip(FC.SP_SAW, p + Vector2(0, -6), {"sc": sr * 0.6 / rr, "sc1": sr / rr, "scd": 0.05, "spin": -22.0 * (1.0 if PF.h(vs + k) < 0.6 else -1.0),
			"ang": PF.h(vs + k * 2.2) * TAU, "delay": dl, "life": maxf(0.26, dt + 0.1), "fade": 0.1, "col": Color(1.1, 1.05, 1.05, 1.0)})
		u.strip(FC.SP_SAW, p + Vector2(0, -6), {"sc": sr * 1.15 / rr, "spin": -22.0, "delay": dl, "life": 0.14, "fade": 0.1, "col": Color(1.4, 0.3, 0.3, 0.35)})   # 血色光晕
		u.grain("sh_shard", p, Vector2.from_angle(ang + PI * 0.5), Color(1.0, 0.6, 0.25), 4)
		cur = p
	a.sb_cur = cur
	if tick == n - 1:
		sb_warn(u, a, c, R, pts)
	if tick >= n:
		sb_finale(u, a, c, R, pts)


## 收尾预兆（最后一圈前 0.25 秒）：落点地面阴影一圈圈扩大压暗 + 大锯从上方压下来（越来越近、越转越快），锯缘火星往下掉
static func sb_warn(u, a: Dictionary, c: Vector2, R: float, pts: Array) -> void:
	var ctr: Vector2 = c
	if pts.size() >= 2:
		var sum := Vector2.ZERO
		for p in pts:
			sum += p
		ctr = c.lerp(sum / pts.size(), 0.5)
	a["sb_ctr"] = ctr
	var rr: float = PF.tex_w(u, FC.SP_SAW) * 0.5
	var r1: float = R * 0.75
	var T := 0.25
	u.strip(FC.SP_SAW, ctr + Vector2(0, 6), {"layer": "back", "sc": r1 * 0.4 / rr, "sc1": r1 * 1.05 / rr, "scd": T, "spin": -6.0, "life": T + 0.04,
		"col": Color(0.0, 0.0, 0.02, 0.55)})   # 阴影（锯的剪影压在地上，越来越大）
	u.strip(FC.SP_SAW, ctr + Vector2(0, -170), {"sc": r1 * 1.25 / rr, "sc1": r1 * 1.02 / rr, "scd": T, "spin": -10.0, "v": Vector2(0, 170.0 / T), "life": T,
		"col": Color(0.8, 0.75, 0.78, 0.75)})   # 大锯从上方压下来
	u.light(ctr, r1, Color(0.4, 0.05, 0.08), T)
	for q in 6:
		var hq: float = PF.h(float(a.sb_vs) + q * 4.3)
		u.grain("sh_shard", ctr + Vector2.from_angle(hq * TAU) * r1 * 0.9 + Vector2(0, -120), Vector2.DOWN, Color(1.0, 0.55, 0.25), 2)


## 收尾：巨锯落地——冲击帧（剪影是这把锯）+ 顿帧 → 转一下锯开：血红分叉裂网撕开地面、碎石隆起飞溅、逐帧烟尘，0.3 秒后余震；然后消散
static func sb_finale(u, a: Dictionary, c: Vector2, R: float, pts: Array) -> void:
	var ctr: Vector2 = a.get("sb_ctr", c)
	var rr: float = PF.tex_w(u, FC.SP_SAW) * 0.5
	var r1: float = R * 0.75
	u.strip(FC.SP_SAW, ctr, {"sc": r1 * 1.5 / rr, "sc1": r1 * 1.08 / rr, "scd": 0.18, "spin": -9.0, "life": 0.85, "fade": 0.45,
		"col": Color(1.4, 0.35, 0.35, 0.45)})   # 血色光晕（大一圈、半透明）
	u.strip(FC.SP_SAW, ctr, {"sc": r1 * 1.12 / rr, "sc1": r1 / rr, "scd": 0.06, "spin": -9.0, "life": 0.6, "col": Color(1.05, 1.0, 1.0, 1.0), "hf": true})
	# 收尾（用户 10-31「最后锯子也接一个有表现力的收尾」）：落地后原地狂转磨地 0.5 秒（一圈火星往外甩）→ 收小、飞回她手里
	# 切除（用户 10-31「收招做个冲击力的切除感」）：磨地 0.55 秒后巨锯猛地沿一条直线横切过整片敌群——切口一帧出现、顿 0.12、
	# 切口两侧碎屑往两边喷、地上留一道深切痕慢慢冷却；然后锯收小飞回她手里
	var vs: float = float(a.sb_vs) + 55.0
	var ca: float = PF.h(vs + 77.0) * PI - PI * 0.5
	var cd: Vector2 = Vector2.from_angle(ca)
	var CL: float = R * 2.1
	var cp0: Vector2 = ctr - cd * CL * 0.5
	var T_CUT := 0.6
	u.strip(FC.SP_SAW, ctr, {"sc": r1 / rr, "spin": -30.0, "delay": T_CUT - 0.06, "life": 0.08, "v": cd * CL * 0.5 / 0.08, "col": Color(1.2, 1.1, 1.1, 1.0)})   # 锯冲出去
	var slash: String = PF.pick(u, SZ_SLASH, vs + 5.0)
	FC._sz_slash(u, slash, cp0, ca, CL, {"sy": 2.4, "delay": T_CUT, "life": 0.5, "fade": 0.3, "col": Color(1.15, 0.95, 0.95, 1.0), "col1": Color(0.6, 0.06, 0.08, 0.9), "cold": 0.2})
	FC._sz_slash(u, slash, cp0, ca, CL, {"layer": "back", "sy": 1.4, "delay": T_CUT, "life": 2.2, "fade": 1.0, "col": Color(0.3, 0.03, 0.05, 0.95)})   # 深切痕
	u.stop_later(T_CUT, Bal.v("ult/sb_cut_stop", 0.12))
	u.shape({"kind": "band", "a": cp0, "b": cp0 + cd * CL, "w": 46.0, "col": Color(0.85, 0.75, 0.75), "fill": 0.55, "life": 0.06, "delay": T_CUT})   # 切口一闪（≤ 0.85）
	var nv: Vector2 = cd.orthogonal()
	for q in 8:   # 切口两侧碎屑往两边喷
		var hq: float = PF.h(vs + 90.0 + q * 2.7)
		var pq: Vector2 = cp0 + cd * CL * (q + 0.5) / 8.0
		var side: float = 1.0 if q % 2 == 0 else -1.0
		PF.rock(u, pq, nv * side * (140.0 + 120.0 * hq), 150.0 + 100.0 * hq, hq, 0.34, T_CUT, Color(0.95, 0.75, 0.75))
		PF.particles(u, pq, 40, "ult_burst_s", [SB_RED, Color(1.0, 0.55, 0.2)], T_CUT, vs + q * 7.0, 70.0)
	PF.dust(u, ctr, R * 0.9, T_CUT + 0.03, vs + 13.0, Vector2.ZERO, Color(0.4, 0.28, 0.28))
	u.strip(FC.SP_SAW, ctr + cd * CL * 0.5, {"sc": r1 * 0.8 / rr, "spin": -26.0, "delay": T_CUT + 0.14, "life": 0.3, "sc1": r1 * 0.16 / rr, "scd": 0.3,
		"v": (c - (ctr + cd * CL * 0.5)) / 0.3, "col": Color(1.1, 1.0, 1.0, 1.0)})   # 飞回她手里
	for q in 10:
		var hq: float = PF.h(float(a.sb_vs) + q * 3.9)
		var dq: Vector2 = Vector2.from_angle(TAU * (q + hq) / 10.0)
		PF.particles(u, ctr + dq * r1 * 0.95, 30, "ult_burst_s", [Color(1.0, 0.55, 0.2), SB_RED], 0.15 + 0.04 * q, float(a.sb_vs) + q, 60.0)
	u.light(c, 160.0, Color(0.6, 0.1, 0.12), 0.25)
	u.g.vfx.stop(Bal.v("ult/sb_hitstop", 0.16), "ult", true)
	u.light(ctr, r1 * 1.2, Color(0.55, 0.08, 0.1), 0.35)
	PF.particles(u, ctr, 300, "ult_burst", [SB_RED, SB_DARK], 0.12, float(a.sb_vs) + 99.0, r1)
	for q in 7:   # 锯开的口子：一圈不规整的撕裂痕
		var ta: float = TAU * (q + PF.h(vs + q)) / 7.0
		var tl: float = r1 * (0.4 + 0.4 * PF.h(vs + q * 3.0))
		FC._sz_slash(u, PF.pick(u, SZ_SLASH, vs + q), ctr + Vector2.from_angle(ta) * r1 * 0.3, ta, tl, {"layer": "back", "sy": 0.5, "rev": 0.12, "delay": 0.12,
			"life": 1.0, "fade": 0.5, "col": Color(1.0, 0.3, 0.25, 1.0), "col1": SB_DARK, "cold": 0.4})
	# 地面撕裂 + 碎屑 + 烟尘 + 余震（pixfx §6.6）
	var forks: Array = ["fx_ul_crack_fork", "fx_ul_crack_fork2", "fx_ul_crack_fork3", "fx_ul_crack_fork4"]
	PF.crack_net(u, forks, ctr, r1 * 1.25, 9, PF.h(vs) * TAU, vs, 0.14, Color(1.0, 0.35, 0.3), Color(0.25, 0.05, 0.06), r1 * 0.35)
	PF.heave(u, ctr, r1 * 0.85, vs, 0.02, Color(0.9, 0.8, 0.8))
	PF.heave(u, ctr, r1 * 0.45, vs + 9.0, 0.0, Color(0.9, 0.8, 0.8), 90.0)
	for q in 5:
		var hq: float = PF.h(vs + q * 6.7)
		PF.dust(u, ctr + Vector2.from_angle(TAU * (q + hq) / 5.0) * r1 * (0.6 + 0.4 * hq), 110.0 + 60.0 * hq, 0.04 * q, vs + q,
			Vector2.from_angle(TAU * (q + hq) / 5.0) * 60.0, Color(0.55, 0.45, 0.45) if q % 2 == 0 else Color(0.3, 0.22, 0.22))
	PF.aftershock(u, ctr, r1, vs + 3.0, 0.3, 10, Color(0.9, 0.8, 0.8))
	u.shake(3.0, 0.15)

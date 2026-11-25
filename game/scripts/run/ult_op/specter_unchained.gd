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
	if FC.sp_bounce(u):   # 弹射撕裂（ult/sp_bounce，用户 10-30 新设计）：红黑剪影在敌人间弹射 + 收尾巨锯
		FC.sb_start(u, a, o, o.pos)
	elif FC.sp_v2(u):   # 巨锯 v2：一张整圈锯贴图（ult/sp_saw_v2）
		FC.sp_start(u, a, o.pos)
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
		FC.sp_step(u, a, c, R, dt)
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
					FC.sp_hit(u, a, e.pos, int(a.tick), nb)
					continue
				if a.has("sb"):
					FC.sb_hit(a, e.pos)
					continue
				var tg: Vector2 = (e.pos - c).orthogonal().normalized()
				u.shape({"kind": "dots", "c": e.pos, "r": 18.0, "n": 5, "col": Color(0.85, 0.15, 0.2), "life": 0.25, "v": tg * 380.0})
				u.shape({"kind": "line", "a": e.pos, "b": e.pos + tg * 30.0, "w": 2.0, "col": Color(1.0, 0.9, 0.7), "life": 0.15, "v": tg * 600.0})
		if a.has("sb"):
			FC.sb_tick(u, a, c, full_r, int(a.tick), n)
		elif a.has("sp_saws"):
			FC.sp_tick(u, a, c, full_r, int(a.tick))
		else:
			_ring(u, c, full_r + 6.0, full_r + 6.0, Color(1, 1, 1), 0.12, 6.0)
		if int(a.tick) % 4 == 1:
			if not a.has("sb"):
				u.strip("fx_specter_saw_blood", c + Vector2(0, -6), {"sc": full_r / 70.0, "sy": 1.8})
			o.play_vis_anim("attack")
		o.screen_shake(0.25)
	if int(a.tick) >= n and a.has("sp_saws"):
		FC.sp_end(u, a)
	return int(a.tick) >= n

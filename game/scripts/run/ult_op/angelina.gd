## docs/415 第 5 步：angelina 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const ANF = preload("res://scripts/run/ult_an_fine.gd")   # 安洁莉娜终结技精细版（ult/an_fine）   # docs/415：只有她用，跟着这个文件读


# ================================================================ 安洁莉娜（§4.8）：重力奇点把圈内小怪吸起悬空 → 停半拍 → 全部砸向地面


## 吸起时往奇点收拢（ult/an_pull 0.3：距离 × 0.7），砸地按砸下那一刻的位置判外缘
static func _an_start(u, o, c: Vector2) -> Dictionary:
	var rt := _route(o)
	var R: float = aim_r("angelina")
	var col: Color = _anc(u._col(o))
	var lift: Array = []
	var bosses: Array = []
	for e in u.in_circle(c, R):
		var off: Vector2 = e.pos - c
		if e.boss:
			u.g.enemies_sys.add_cc(e, -INF, 1.5)   # Boss 不吸起，只减速 1.5 秒（吸起 / 砸地照打）
			bosses.append(e)
			continue
		lift.append({"e": e, "d0": off.length(), "a0": off.angle(), "el": e.elite or e.get("part", false)})
		u.g.enemies_sys.add_cc(e, 1.5 if (e.elite or e.get("part", false)) else 1.2, -INF, "airborne")
	o.play_vis_anim("attack")
	var a := {"c": c, "R": R, "lift": lift, "bosses": bosses, "TL": Bal.v("ult/an_lift", 0.6), "TH": Bal.v("ult/an_hold", 0.3), "lifted": false, "slams": 0,
		"nslam": 2 if rt == "pull" else 1, "tide": rt == "lock", "tide_t": 0.0, "ring_t": 0.0, "streak_t": 0.0, "fx": []}
	var fine: bool = ANF.on()   # 精细版（11-06 用户「太粗了」）：旋臂 / 奇点改代码细画，旧的粗光环、宽帧条、收拢圈、速度线都不画
	a["fine"] = fine
	if fine:
		a["core"] = _keep(u, a, ANF.make(c, R, PF.vseed(u, c)))
		a["halo"] = {"r": 0.0}
	else:
		a["core"] = _keep(u, a, {"kind": "circle", "c": c, "r": 30.0, "col": _anc(Color(0.1, 0.02, 0.16)), "fill": 0.9, "life": 3.0})
		a["halo"] = _keep(u, a, {"kind": "ring", "c": c, "r": 60.0, "w": 5.0, "col": col.lerp(Color.WHITE, 0.4), "life": 3.0})
	_keep(u, a, {"kind": "circle", "c": c, "r": R, "col": _anc(Color(0.25, 0.08, 0.35)), "fill": 0.14, "life": 3.0})
	_keep(u, a, {"kind": "ring", "c": c, "r": R, "w": 2.5, "col": col, "life": 3.0})
	var ks: float = R / 470.0   # 帧条按 470 时的比例跟着半径缩放
	if _an_v2(u) and not fine:   # 奇点：Codex 第二批重力核心关键帧（fx_an_core），代码持续旋转、吸起期间缩小变亮
		a["core"] = u.strip("fx_an_core", c, {"sc": 0.8 * ks, "life": 3.0, "col": _anc(Color(1.0, 1.0, 1.0, 0.9))})
		a.fx.append(a.core)
	if not fine:
		a.fx.append(u.strip("fx_angelina_well_back", c, {"sc": 3.2 * ks, "layer": "back", "loop": true, "life": 3.0}))
	if _an_v3():   # 被吸的碎屑（只画面）：一圈地块先慢后快吸向奇点、悬着抖，砸地时弹开落下（用户 10-31「吸入要有重量感」）
		var vs: float = PF.vseed(u, c)
		var deb: Array = []
		for q in 16:
			var hq: float = PF.h(vs + q * 1.7)
			var s: Dictionary = {"kind": "rock", "c": c, "r": 7.0 + 9.0 * hq, "col": _anc(Color(0.3, 0.26, 0.34)), "glow": _anc(Color(0.7, 0.45, 0.95)), "seed": float(q) + vs,
				"rot": hq * TAU, "spin": (hq - 0.5) * 6.0, "life": 3.0}
			u.shape(s)
			deb.append({"s": s, "a0": TAU * (q + hq * 0.8) / 16.0, "r0": R * (0.55 + 0.4 * hq), "h": hq})
		a["deb"] = deb
	if not fine:
		a.fx.append(u.strip("fx_angelina_well_front", c, {"sc": 1.6 * ks, "loop": true, "life": 3.0}))
	return a


static func _an_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	if not a.get("fine", false):
		_an_core_tick(a, float(a.t), 0.45)
	var R: float = a.R
	var TL: float = a.TL
	var TH: float = a.TH
	var col: Color = _anc(u._col(o))
	var g = u.g
	var ts: float = TL + TH   # 第一次砸地的时刻
	var tb: float = 0.32      # 三重引力：弹起再砸的间隔
	var nslam: int = int(a.nslam)
	if not a.lifted and t >= 0.08:
		a.lifted = true   # 吸起：10%（铺垫）
		for p in a.lift:
			_hit(u, a, o, p.e, Bal.v("ult/an_lift_frac", 0.1), {"src": "奇点", "pre": true, "edge": float(p.d0) > R * (1.0 - _edge_w())})
		for e in a.bosses:
			_hit(u, a, o, e, Bal.v("ult/an_lift_frac", 0.1), {"src": "奇点", "pre": true})
	# 悬浮：收拢 + 缓慢绕奇点转 + 抬高（精英一直悬到 1.5 秒）
	var pull: float = Bal.v("ult/an_pull", 0.3)
	for p in a.lift:
		var e: Dictionary = p.e
		if e.dead:
			continue
		var el: bool = p.el
		var k: float = clampf(t / TL, 0.0, 1.0)
		var ke: float = 1.0 - (1.0 - k) * (1.0 - k)
		var dd: float = float(p.d0) * (1.0 - pull * ke)
		var h := 0.0
		if el:
			h = (40.0 * ke + 4.0 * sin(t * 9.0)) if t < 1.5 else 0.0
		else:
			var sl: int = int(a.slams)
			if sl == 0:
				h = 70.0 * ke + 5.0 * sin(t * 10.0 + float(p.a0))
			elif sl < nslam:
				var kb2: float = clampf((t - ts - tb * float(sl - 1)) / tb, 0.0, 1.0)
				h = sin(kb2 * PI) * 45.0   # 弹起
		g.enemies_sys.nudge(e, c + Vector2.from_angle(float(p.a0) + 0.8 * ke) * dd - e.pos)
		g.enemies_sys.set_air(e, h, true)
	# 奇点：核心变大、引力环往里收、碎屑往里拉
	var kc: float = clampf(t / ts, 0.0, 1.0)
	if int(a.slams) == 0 and a.get("fine", false):
		a.core.k = kc
		a.core.tt = t
		ANF.lens_tick(u, a.core)
	elif int(a.slams) == 0:
		a.core.r = lerpf(30.0, 90.0, kc)
		a.halo.r = lerpf(60.0, 120.0, kc) + 6.0 * sin(t * 30.0)
		if t >= float(a.ring_t):
			a.ring_t = t + 0.14
			_ring(u, c, 60.0, R, col.lerp(Color.WHITE, 0.3), 0.36, 3.0)
		if t >= float(a.streak_t):
			a.streak_t = t + 0.05
			var j: int = int(t * 60.0)
			for i in 4:
				var ang: float = float(j * 4 + i) * GA
				var p0: Vector2 = c + Vector2.from_angle(ang) * R * 0.95
				var dv: Vector2 = (c - p0).normalized()
				u.shape({"kind": "line", "a": p0, "b": p0 + dv * 46.0, "w": 2.0, "col": col.lerp(Color.WHITE, 0.5), "life": 0.3, "v": dv * 900.0})
	for s in a.fx:
		_hold(s)
	if a.has("deb") and int(a.slams) == 0:   # 碎屑：吸入 ease-in（越近越快）→ 悬在奇点外一圈发抖
		var kd: float = clampf(t / ts, 0.0, 1.0)
		for db in a.deb:
			var s: Dictionary = db.s
			var r: float = float(db.r0) * (1.0 - 0.8 * kd * kd * kd)
			var ang: float = float(db.a0) + 1.2 * kd * kd
			var jit: Vector2 = Vector2(sin(t * 47.0 + float(db.h) * 9.0), cos(t * 53.0 + float(db.h) * 7.0)) * 3.0 * kd
			s.c = c + Vector2.from_angle(ang) * r + jit + Vector2(0, -40.0 * kd * kd)
			s.age = 0.0
	# 砸地：90%（三重引力：60% + 弹起再砸 50%，按 §4.8 草案）；砸下那一刻的位置判外缘
	while int(a.slams) < nslam and t >= ts + tb * float(int(a.slams)):
		var si: int = int(a.slams)
		a.slams = si + 1
		var fr: float = Bal.v("ult/an_slam", 0.9) if nslam == 1 else (0.6 if si == 0 else 0.5)
		for p in a.lift:
			var e: Dictionary = p.e
			if e.dead:
				continue
			if not p.el:
				g.enemies_sys.set_air(e, 0.0, true)
			var de: float = e.pos.distance_to(c)
			_hit(u, a, o, e, fr, {"src": "砸地", "edge": de > R * (1.0 - _edge_w()), "stun": 0.5 if not p.el else 0.0})
			if not e.dead:
				e["wl_t"] = g.t + 3.0   # 砸地后 3 秒击退 +50%（延续天赋「加速力场」，enemies.kb_taken 读）
				e["wl_kb"] = maxf(float(e.get("wl_kb", 1.0)) if float(e.get("wl_t", 0.0)) > g.t else 1.0, 1.5)
		for e in a.bosses:
			_hit(u, a, o, e, fr, {"src": "砸地", "stun": 0.3})
		var dust := _anc(Color(0.6, 0.5, 0.68))
		if not _an_v2(u):   # v2 不画旧的亮白收拢帧条（预审报砸地发白）
			u.strip("fx_angelina_well_close", c, {"sc": 3.6 * R / 470.0})
		if _an_v2(u):   # v2 砸地：顿帧 + 砸坑（fx_an_crater）+ 紫灰尘环（fx_an_ring）推到 R + 紫色粒子 + 两拍隆起
			var vs3: float = PF.vseed(u, c) + float(si)
			var n0: int = u.shapes.size()
			u.g.vfx.stop(Bal.v("ult/an_hitstop", 0.1), "ult", true)
			if u.fx_ready("fx_an_crater"):
				var cr: float = PF.tex_w(u, "fx_an_crater") * 0.5
				u.strip("fx_an_crater", c, {"layer": "back", "sc": R * 0.3 / cr, "sc1": R * 0.42 / cr, "scd": 0.1, "ang": PF.h(vs3) * TAU, "sx": -1.0 if PF.h(vs3 + 1.0) < 0.5 else 1.0,
					"life": 1.8, "fade": 0.7, "col": _anc(Color(0.95, 0.9, 1.0)), "col1": _anc(Color(0.55, 0.5, 0.6)), "cold": 0.6})
			PF.particles(u, c, 300, "ult_burst", [_anc(Color(0.6, 0.45, 0.85))], 0.0, vs3, R * 0.85)   # 尘环贴图预审报重复拼接，改两层紫灰粒子
			PF.particles(u, c, 300, "ult_burst", [_anc(Color(0.62, 0.58, 0.7))], 0.06, vs3 + 5.0, R * 0.6)
			PF.heave(u, c, R * 0.45, vs3 + 2.0)
			PF.heave(u, c, R * 0.85, vs3 + 3.0, 0.18)
			if _an_v3() and si == 0:   # 打击感（10-31）：冲击帧（粒子 + 弹开的碎屑进剪影）+ 凹坑压深留久 + 外圈六团紫灰逐帧烟尘
				PF.hf_since(u, n0, PF.BURSTS)
				for db in a.get("deb", []):   # 碎屑弹开：往外抛、带重力落下
					var s: Dictionary = db.s
					var dv: Vector2 = (Vector2(s.c) - c).normalized() if Vector2(s.c).distance_to(c) > 1.0 else Vector2.from_angle(float(db.a0))
					s["v"] = dv * (260.0 + 260.0 * float(db.h)) + Vector2(0, -300.0 - 200.0 * float(db.h))
					s["grav"] = 1500.0
					s["hold"] = true
					s.age = 0.0
					s.max = 0.7 + 0.3 * float(db.h)
					s["hf"] = true
				a.erase("deb")
				PF.hf_on(u, a)
				if u.fx_ready("fx_an_crater"):
					var cr2: float = PF.tex_w(u, "fx_an_crater") * 0.5
					u.strip("fx_an_crater", c, {"layer": "back", "sc": R * 0.5 / cr2, "sc1": R * 0.46 / cr2, "scd": 0.12, "ang": PF.h(vs3 + 4.0) * TAU,
						"life": 2.8, "fade": 1.0, "col": _anc(Color(0.75, 0.7, 0.82)), "col1": _anc(Color(0.4, 0.36, 0.45)), "cold": 1.0})
				for q in 6:
					var hq: float = PF.h(vs3 * 3.0 + q)
					var dq := Vector2.from_angle(TAU * (q + hq * 0.6) / 6.0)
					PF.dust(u, c + dq * R * (0.4 + 0.3 * hq), 190.0 + 70.0 * hq, 0.04 + 0.03 * (q % 3), vs3 + q, dq * (60.0 + 40.0 * hq), _anc(Color(0.9, 0.85, 1.0)))
			if a.has("core"):
				u.shapes.erase(a.core)
		else:
			_ring(u, c, R, 50.0, dust, 0.55, 20.0)
			_ring(u, c, R * 0.6, 40.0, col.lerp(Color.WHITE, 0.6), 0.35, 8.0)
			u.shape({"kind": "circle", "c": c, "r": R, "col": col.lerp(Color.WHITE, 0.5), "fill": 0.3, "life": 0.22})
		_spray(u, c, 16, R * 0.35, 700.0, dust.lerp(Color.WHITE, 0.3), 0.45, 0.2 * float(si))
		var nd := 0
		for p in a.lift:   # 每只砸下的敌人脚下一圈尘
			if nd >= 36:
				break
			var e2: Dictionary = p.e
			if not p.el:
				_ring(u, e2.pos, 34.0, 6.0, dust, 0.3, 4.0)
				nd += 1
		if si == 0:
			_fade(u, a, 0.2)
		o.screen_shake(0.8)
		o.play_vis_anim("attack")
	if a.tide and int(a.slams) > 0 and t < 1.5 and t >= float(a.tide_t):
		a.tide_t = t + 0.3   # 潮汐锁：精英悬浮期间每 0.3 秒 3%
		for p in a.lift:
			if p.el and not p.e.dead:
				_hit(u, a, o, p.e, 0.03, {"src": "潮汐锁"})
	if t >= 1.5:   # 精英落地
		for p in a.lift:
			if p.el and not p.e.dead:
				g.enemies_sys.set_air(p.e, 0.0, true)
	var end_t: float = ts + tb * float(nslam - 1) + 0.12
	if bool(a.tide):
		end_t = maxf(end_t, 1.5)
	var has_el := false
	for p in a.lift:
		has_el = has_el or bool(p.el)
	if has_el:
		end_t = maxf(end_t, 1.5)
	return t >= end_t


## 安洁莉娜 v2（ult/an_fx_v2，缺省 1；pixfx，docs/199 §7.8 第一批）：奇点 = Codex 重力核心关键帧持续旋转、越吸越小越亮；
## 砸地 = 顿帧 + 砸坑 + 两层紫 / 紫灰粒子 + 两拍隆起（尘环贴图预审报重复拼接，已去掉）。吸起 / 砸地判定与时序不动
## 安洁莉娜终结技只改颜色（ult/px_plane_angelina，11-06 用户「安洁莉娜终结技过」起缺省 1；11-06 用户看完更喜欢原版：画面、节奏、体量、音效都不动，只把配色对齐到 docs/267 定稿的紫色 8 阶）。
## 程序画的颜色（环、线、尘、粒子、碎屑、砸坑调色）按亮度映射到这 8 阶，alpha 原样，> 1 的过曝倍数原样；帧条贴图本身已是紫色，不动
const AN_V := [Color("#140c24"), Color("#312f5c"), Color("#5c4a8e"), Color("#8765c0"), Color("#b280f2"), Color("#cdacf7"), Color("#e8d9fb"), Color("#ffffff")]


static func _anp() -> bool:
	return Bal.v("ult/px_plane", 0.0) > 0.0 or Bal.v("ult/px_plane_angelina", 0.0) > 0.0


static func _anc(c: Color) -> Color:
	if not _anp():
		return c
	if _an_vl.is_empty():
		for v in AN_V:
			_an_vl.append(0.3 * v.r + 0.59 * v.g + 0.11 * v.b)
	var m: float = maxf(1.0, maxf(c.r, maxf(c.g, c.b)))
	var l: float = clampf((0.3 * c.r + 0.59 * c.g + 0.11 * c.b) / m, 0.0, 1.0)
	var out: Color = AN_V[0]
	for i in range(AN_V.size() - 1):
		var l0: float = float(_an_vl[i])
		var l1: float = float(_an_vl[i + 1])
		if l <= l1 or i == AN_V.size() - 2:
			out = (AN_V[i] as Color).lerp(AN_V[i + 1], clampf((l - l0) / maxf(0.001, l1 - l0), 0.0, 1.0))
			break
	return Color(out.r * m, out.g * m, out.b * m, c.a)


static func _an_v3() -> bool:   # 安洁莉娜打击感（10-31）：被吸碎屑 + 砸地冲击帧 + 深坑 + 逐帧烟尘；0 = 10-30 版
	return Bal.v("ult/an_fx_v3", 1.0) > 0.0


static func _an_v2(u) -> bool:
	return Bal.v("ult/an_fx_v2", 1.0) > 0.0 and u.fx_ready("fx_an_core")


static func _an_core_tick(a: Dictionary, t: float, ks_end: float) -> void:
	if not a.has("core"):
		return
	var k: float = clampf(t / maxf(0.01, float(a.TL) + float(a.TH)), 0.0, 1.0)
	a.core.ang = -t * lerpf(4.0, 14.0, k)
	a.core.sc = lerpf(0.8, ks_end, k * k)
	a.core.col = Color(1.0 + 0.5 * k, 1.0 + 0.4 * k, 1.0 + 0.6 * k, 0.9)

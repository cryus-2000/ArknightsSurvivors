## docs/415 第 5 步：lumen 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


# ================================================================ 流明（§4.20）：队长脚下升起灯塔光柱 → 光圈扩散灼烧 → 光柱亮 2 秒（每 0.5 秒一跳、灯塔光束扫过）后熄灭


static func _lu_start(u, o) -> Dictionary:
	var rt := _route(o)
	var g = u.g
	var c: Vector2 = o.pos
	var dur: float = Bal.v("ult/lu_dur", 2.0)
	var col: Color = LU_S_MAIN
	var hi: Color = LU_S_HI
	var H: float = 620.0
	# 光柱：外层钢蓝、内芯近白；脚下灯塔点亮（fx_beacon_ignite）
	u.shape({"kind": "band", "a": c + Vector2(0, 10), "b": c + Vector2(0, -H), "w": 86.0, "col": col, "fill": 0.45, "life": dur + 0.3})
	u.shape({"kind": "band", "a": c + Vector2(0, 6), "b": c + Vector2(0, -H), "w": 30.0, "col": hi, "fill": 0.85, "life": dur + 0.25})
	u.shape({"kind": "blade", "a": c + Vector2(0, 20), "b": c + Vector2(0, -H - 40.0), "w": 22.0, "col": hi, "glow": col, "grow": 0.15, "life": 0.4})
	u.strip("fx_beacon_ignite_lm", c, {"sc": 3.0, "col": Color.WHITE})
	u.strip("fx_lumen_beam_flare_lm", c + Vector2(0, -H), {"sc": 2.5, "loop": true, "life": dur + 0.2, "col": Color.WHITE})
	g.lamp = maxf(g.lamp, float(g.lamp_cap))   # 附带：灯火补满
	g.nerve = 0.0   # 清除神经损伤，6 秒内不再累积
	g.nerve_lock = maxf(g.nerve_lock, Bal.v("ult/lu_nerve_t", 6.0))
	var ticks: int = 0 if rt == "watch" else 4
	var R: float = Bal.v("ult/lu_r", 502.0)
	var a := {"c": c, "R": R, "rc": R * Bal.v("ult/lu_core", 0.872), "t0": Bal.v("ult/lu_rise", 0.2), "exp": 0.25, "ef": 0.7 if rt == "rain" else 0.8,
		"eseg": {}, "boomed": false, "dur": dur, "tick": 0, "ticks": ticks, "tseg": [{}, {}, {}, {}], "rain": rt == "rain", "rseg": [{}, {}],
		"rn": 0, "rf": 0, "watch": rt == "watch", "wseg": {}, "wcnt": {}, "rot": 0.0}
	return a


static func _lu_step(u, a: Dictionary, o, dt: float) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var col: Color = LU_S_MAIN
	var lc: Color = LU_S_HI
	var rc: float = a.rc
	var t0: float = a.t0
	if t < t0:
		return false
	var el: float = t - t0
	if not a.boomed:
		a.boomed = true
		o.play_vis_anim("attack")
		o.screen_shake(0.6)
		_ring(u, c, R, 40.0, lc, 0.5, 18.0)
		_ring(u, c, R * 0.92, 40.0, col, 0.5, 6.0, 0.05)
		u.shape({"kind": "circle", "c": c, "r": R, "col": LU_S_MAIN, "fill": 0.2, "life": 0.45})
		for j in 12:
			var dv := Vector2.from_angle(j * TAU / 12.0 + 0.13)
			u.shape({"kind": "line", "a": c + dv * 50.0, "b": c + dv * R * 0.85, "w": 2.0, "col": LU_S_HI, "life": 0.22})
		# 不打冲击帧、不叠共用白闪（用户 10-31「流明不加冲击帧，他应该是比较温柔的」）
		a["soft"] = true
		u.act["soft"] = true
		# 余辉（用户 10-31「余辉像弹出来的」）：光圈扩散起就铺一层地面光，随光柱持续慢慢亮起，熄灭后 2 秒褪掉
		a["glow_s"] = {"kind": "circle", "c": c, "r": R * 0.85, "col": LU_S_DEEP, "fill": 0.0, "life": 99.0, "layer": "back"}
		u.shape(a.glow_s)
		a["glow_r"] = {"kind": "ring", "c": c, "r": R * 0.85, "w": 4.0, "col": Color(LU_S_MAIN, 0.0), "solid": true, "life": 99.0}
		u.shape(a.glow_r)
	var T: float = a.exp
	if not a.get("edone", false):   # 光圈扩散：前沿经过时 80%（扩到 R 的那一帧必扫一次）
		a["edone"] = el >= T
		var fr: float = lerpf(40.0, R, clampf(el / T, 0.0, 1.0))
		for e in u.in_circle(c, fr + 16.0):
			_once(u, a, o, a.eseg, e, float(a.ef), {"src": "光圈", "edge": e.pos.distance_to(c) > rc})
	# 灯塔光束：两道旋转光束扫过光圈（画面；灯塔守望路线下真打）
	var dur: float = a.dur
	if el <= dur:
		a.rot = float(a.rot) + TAU / Bal.v("ult/lu_rot_t", 1.0) * dt
		var fade: float = 1.0 - el / dur
		for s in 2:
			var ba: float = float(a.rot) + PI * s
			# 光束贴图缺时仍画扇形
			u.shape({"kind": "sector", "c": c, "r": R, "a": ba, "half": 0.07, "col": lc, "fill": (0.45 if a.watch else 0.22) * fade + 0.05, "life": 0.05})
			if a.watch:
				for e in _in_sector(u, c, R, ba, 0.09):
					var k: int = int(e.id)
					var last: float = float(a.wseg.get(k, -9.0))
					if t - last < 0.4 or int(a.wcnt.get(k, 0)) >= 4:
						continue
					a.wseg[k] = t
					a.wcnt[k] = int(a.wcnt.get(k, 0)) + 1
					_hit(u, a, o, e, 0.05, {"src": "灯塔光束", "edge": e.pos.distance_to(c) > rc})
	# 光柱持续：每 0.5 秒一跳 5%
	while int(a.tick) < int(a.ticks) and el >= 0.5 * (int(a.tick) + 1):
		var i: int = int(a.tick)
		a.tick = i + 1
		_ring(u, c, R, R * 0.75, Color(col.lerp(Color.WHITE, 0.5), 0.8), 0.3, 5.0)   # docs/429 第 5 项：每跳一圈碎点（dots）删了
		for e in u.in_circle(c, R):
			_once(u, a, o, a.tseg[i], e, 0.05, {"src": "光柱", "edge": e.pos.distance_to(c) > rc})
	if a.rain:   # 光雨：光圈内落 2 秒光雨（每秒 5%）
		a.rf = int(a.rf) + 1
		if int(a.rf) % 3 == 0 and el <= dur:
			for k in 3:
				var q: int = int(a.rf) * 3 + k
				var p: Vector2 = c + Vector2.from_angle(q * 2.39996) * R * sqrt(float((q * 37) % 97) / 97.0)
				u.shape({"kind": "line", "a": p + Vector2(0, -60), "b": p + Vector2(0, -20), "w": 2.0, "col": lc, "life": 0.2, "v": Vector2(0, 200)})
		while int(a.rn) < 2 and el >= 1.0 * (int(a.rn) + 1):
			var i2: int = int(a.rn)
			a.rn = i2 + 1
			for e in u.in_circle(c, R):
				_once(u, a, o, a.rseg[i2], e, 0.05, {"src": "光雨", "edge": e.pos.distance_to(c) > rc})
	if a.has("glow_s"):   # 余辉：随光柱持续慢慢亮（smoothstep），熄灭时交给寿命线性褪 2 秒；后半段起小光点慢慢往上飘
		var kg: float = smoothstep(0.0, dur, el)
		if el < dur + 0.05:
			a.glow_s.fill = 0.12 * kg
			a.glow_s.age = 0.0
			a.glow_r.col = Color(LU_S_MAIN, 0.55 * kg)
			a.glow_r.age = 0.0
		elif not a.get("glow_done", false):
			a["glow_done"] = true
			for gs in [a.glow_s, a.glow_r]:
				gs.age = 0.0
				gs.max = 2.0
		# docs/429 第 5 项：余辉后半段往上飘的细光点（grain mote_up）删了
	return el >= dur + 0.05

## docs/415 第 5 步：hoshiguma 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"

const HOP = preload("res://scripts/run/ult_px_ho.gd")   # 星熊终结技配色对齐 + 转平面加强（docs/254 §9，ult/px_plane_hoshiguma，只画）   # docs/415：只有她用，跟着这个文件读


const COL_RED := Color(0.95, 0.25, 0.18)


## 正六边形描边（星熊盾阵）
static func _hex(u, c: Vector2, r: float, rot: float, col: Color, w: float, life: float, delay := 0.0) -> void:
	for i in 6:
		var p0: Vector2 = c + Vector2.from_angle(rot + TAU * i / 6.0) * r
		var p1: Vector2 = c + Vector2.from_angle(rot + TAU * (i + 1) / 6.0) * r
		u.shape({"kind": "line", "a": p0, "b": p1, "w": w, "col": col, "life": life, "delay": delay})


# ================================================================ 星熊（§4.16）：盾「般若」砸地 → 全场嘲讽 + 吸怪到盾前 → 挡 1.5 秒（盾面发红、裂纹扩大）→ 盾甲反震炸开


static func _ho_start(u, o) -> Dictionary:
	var rt := _route(o)
	var g = u.g
	var c: Vector2 = o.pos
	var R: float = Bal.v("ult/ho_r", 502.0)
	var pr: float = Bal.v("ult/ho_pull_r", 438.0)
	var hold: float = Bal.v("ult/ho_hold", 1.5)
	var px: bool = HOP.on()
	var col: Color = HOP.JADE if px else u._col(o)   # 转平面：满屏橙黄 → 青绿（docs/254 §9）
	o.play_vis_anim("attack")
	o.screen_shake(0.6)
	u.strip("fx_hoshiguma_block", c + Vector2(0, -14), {"sc": 3.0, "life": 0.3})
	_hex(u, c, 110.0, 0.0, col, 5.0, hold + 0.1)
	_hex(u, c, 70.0, PI / 6.0, col.lerp(Color.WHITE, 0.4), 3.0, hold + 0.1)
	_ring(u, c, pr, 120.0, Color(col, 0.6), 0.35, 3.0)
	# 吸怪：半径 pr 内小怪吸到盾前（距她 ~100），精英吸近一截
	var n := 0
	for e in u.in_circle(c, pr):
		if e.boss:
			continue
		var dv: Vector2 = c - e.pos
		var dist: float = dv.length()
		if dist < 1.0:
			continue
		var pull: float = maxf(0.0, dist - 100.0) if _minion(e) else maxf(0.0, dist - 150.0)
		g.enemies_sys.apply_kb(e, dv / dist * _kb_v(pull))
		if n < 36 and pull > 60.0:
			n += 1
			u.shape({"kind": "line", "a": e.pos, "b": e.pos + dv / dist * minf(pull, 120.0), "w": 2.0, "col": col.lerp(Color.WHITE, 0.3), "life": 0.2, "v": dv / dist * 500.0})
	var hv2: bool = _ho_v2(u)
	if hv2:   # 盾砸地：顿帧 + 盾下地面碎裂（fx_hs_crack 整张，压出来）+ 碎石掀起 + 灰尘粒子
		u.g.vfx.stop(Bal.v("ult/ho_hitstop", 0.1), "ult", true)
		var vs0: float = PF.vseed(u, c)
		u.strip("fx_hs_crack", c, {"layer": "back", "sc": 0.35, "sc1": 0.55, "scd": 0.1, "ang": PF.h(vs0) * TAU, "sx": -1.0 if PF.h(vs0 + 1.0) < 0.5 else 1.0,
			"life": hold + 1.4, "fade": 0.6, "col": HOP.STONE if px else Color(1.1, 1.08, 1.05), "col1": HOP.STONE_D if px else Color(0.6, 0.58, 0.56), "cold": hold + 0.6})
		PF.heave(u, c, 120.0, vs0 + 3.0, 0.0, HOP.STONE if px else Color.WHITE)
		if _ho_v3():   # 打击感（pixfx §6.6）：盾下四团逐帧烟尘往外推，代替灰点粒子
			for q in 4:
				var hq: float = PF.h(vs0 * 3.0 + q)
				var dq := Vector2.from_angle(TAU * (q + hq * 0.6) / 4.0)
				PF.dust(u, c + dq * 70.0, 170.0 + 60.0 * hq, 0.03 * q, vs0 + q, dq * (60.0 + 40.0 * hq), HOP.STONE if px else Color.WHITE)
		else:
			PF.particles(u, c, 100, "ult_burst_s", [HOP.STONE if px else Color(0.85, 0.82, 0.76)], 0.0, vs0, 140.0)
	return {"v2": hv2, "c": c, "R": R, "rc": R * Bal.v("ult/ho_core", 0.872), "hold": hold, "tick": 0, "tseg": [{}, {}, {}, {}, {}], "rseg": {}, "boom": -1.0,
		"rf": 0.78 if rt == "ember" else Bal.v("ult/ho_boom", 0.9), "wall": rt == "wall", "ember": rt == "ember", "et": 0, "eseg": [{}, {}, {}],
		"glow": u.strip("fx_hoshiguma_guard_glow", c + Vector2(0, -16), {"sc": 2.2, "loop": true, "life": hold}), "px": px}


static func _ho_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var hold: float = a.hold
	var px: bool = a.get("px", false)
	var col: Color = HOP.JADE if px else u._col(o)
	var hot: Color = HOP.AMBER if px else COL_RED   # 转平面：越挡越热走暖金（原版红；红只给危险）
	var rc: float = a.rc
	if t < hold:
		g.invuln = maxf(g.invuln, 0.2)   # 挡的期间队长无敌
		for e in u.in_view(c):   # 全场嘲讽
			if not e.boss:
				g.enemies_sys.set_aggro(e, c)
		var k: float = t / hold
		a.glow.col = HOP.heat(k) if px else Color.WHITE.lerp(COL_RED, k)
		while int(a.tick) < 5 and t >= 0.3 * (int(a.tick) + 1) - 0.01:
			var i: int = int(a.tick)
			a.tick = i + 1
			for e in u.in_circle(c, R):
				_once(u, a, o, a.tseg[i], e, 0.02, {"src": "格挡", "pre": true, "edge": e.pos.distance_to(c) > rc})
			if a.v2:   # 裂纹扩大：每跳地面碎裂再撑大一圈 + 一下震 + 碎石（v2 不画程序线段裂纹）
				var vs1: float = PF.vseed(u, c) + i
				u.strip("fx_hs_crack", c, {"layer": "back", "sc": 0.55 + 0.12 * i, "sc1": 0.6 + 0.12 * (i + 1), "scd": 0.08, "ang": PF.h(vs1) * TAU,
					"life": hold - t + 1.2, "fade": 0.6, "col": Color(HOP.STONE, 0.8) if px else Color(0.95, 0.9, 0.88, 0.8), "col1": Color(HOP.STONE_D, 0.8) if px else Color(0.55, 0.52, 0.5, 0.8), "cold": 0.5})
				u.shake(2.0 + i, 0.12)
				PF.heave(u, c, 130.0 + 40.0 * i, vs1 + 7.0, 0.0, HOP.STONE if px else Color.WHITE)
			for j in (0 if a.v2 else 3 + i):
				var ang: float = j * 2.39996 + i * 0.7
				var dv := Vector2.from_angle(ang)
				u.shape({"kind": "line", "a": c + dv * 60.0, "b": c + dv * (90.0 + 40.0 * i), "w": 3.0, "col": col.lerp(hot, k), "life": hold - t + 0.15})
			_hex(u, c, 110.0, 0.0, col.lerp(hot, k), 6.0, 0.12)
			o.sparks(c + Vector2(0, -16), Vector2.UP, hot.lerp(col, 0.5), 6, 260.0)
		return false
	if float(a.boom) < 0.0:
		a.boom = t
		o.play_vis_anim("attack")
		o.screen_shake(1.0)
		u.shapes.erase(a.glow)
		if a.v2:   # 反震：顿帧 + 石尘冲击环（fx_hs_ring）推到 R + 灰白粒子迸开 + 四拍往外震（节奏同乌尔比安四圈）
			u.g.vfx.stop(Bal.v("ult/ho_hitstop", 0.1), "ult", true)
			var vs2: float = PF.vseed(u, c) + 50.0
			var rs: Dictionary = PF.ring(u, ["fx_hs_ring"], c, 110.0, R * 1.02, 0.16, 0.45, {"seed": vs2, "fade": 0.3, "col": Color(HOP.STONE, 0.85) if px else Color(1.05, 1.0, 0.98, 0.85)})
			if _ho_v3():   # 冲击帧：反震那一下，石尘环 + 盾下碎裂进剪影；外圈八团逐帧烟尘往外推
				a["hf"] = true
				u.act["hf"] = true
				rs["hf"] = true   # 只给石尘环；盾下碎裂是整张圆盘，进剪影会成一大块实心圆
				for q in 8:
					var hq: float = PF.h(vs2 * 3.0 + q)
					var dq := Vector2.from_angle(TAU * (q + hq * 0.7) / 8.0)
					PF.dust(u, c + dq * R * (0.55 + 0.25 * hq), 200.0 + 80.0 * hq, 0.05 + 0.03 * (q % 3), vs2 + q, dq * (70.0 + 50.0 * hq), HOP.STONE if px else Color.WHITE)
			PF.particles(u, c, 300, "ult_burst", [HOP.JADE_L, HOP.AMBER] if px else [Color(0.95, 0.9, 0.85), Color(1.0, 0.55, 0.45)], 0.0, vs2, R * 0.8)
			a["vs"] = vs2
			a["beats"] = [[t, R * 0.3, 0], [t + 0.18, R * 0.55, 1], [t + 0.36, R * 0.8, 2], [t + 0.54, R, 3]]
			PF.aftershock(u, c, R, vs2 + 9.0, 0.84, 10, HOP.STONE if px else Color.WHITE)
		else:
			u.shape({"kind": "circle", "c": c, "r": R, "col": COL_RED.lerp(col, 0.5), "fill": 0.3, "life": 0.22})
			_ring(u, c, R, 80.0, col.lerp(Color.WHITE, 0.3), 0.45, 14.0)
		for j in (0 if a.v2 else 18):   # 盾甲碎片往外飞
			var dv := Vector2.from_angle(j * TAU / 18.0 + 0.17)
			u.shape({"kind": "blade", "a": c + dv * 90.0, "b": c + dv * 130.0, "w": 7.0, "col": Color(1.0, 0.9, 0.7), "glow": COL_RED, "life": 0.4, "v": dv * 900.0})
	if a.v2:
		PF.beats_tick(u, a, t, c, HOP.JADE_L if px else Color(1.0, 0.85, 0.8))
	var el: float = t - float(a.boom)
	var T: float = 0.14
	if el <= T + 0.1:   # 反震：两层六边形从盾前扩到 R（逐帧描，形状一眼是盾阵）
		var r: float = lerpf(110.0, R, clampf(el / T, 0.0, 1.0))
		if px:   # 转平面：每帧只留当前这一圈（原版每圈留 0.06 秒，叠成满屏同心条纹），外圈青绿加粗、内圈暖金芯，真 alpha
			_hex(u, c, r, 0.0, Color(HOP.JADE_L, 0.95), 14.0, 1.0 / 60.0)
			_hex(u, c, r * 0.8, PI / 6.0, Color(HOP.AMBER, 0.85), 8.0, 1.0 / 60.0)
		else:
			_hex(u, c, r, 0.0, col.lerp(Color.WHITE, 0.4), 10.0, 0.06)
			_hex(u, c, r * 0.8, PI / 6.0, COL_RED.lerp(col, 0.4), 6.0, 0.06)
		for e in u.in_circle(c, r + 20.0):
			if a.rseg.has(int(e.id)):
				continue
			var op: Dictionary = {"src": "反震", "edge": e.pos.distance_to(c) > rc}
			if e.pos.distance_to(c) > 1.0:
				op["kb"] = (e.pos - c).normalized() * _kb_v(Bal.v("ult/ho_kb", 300.0))
			if a.wall:
				op["stun"] = 1.0 if _minion(e) else 0.5
			_once(u, a, o, a.rseg, e, float(a.rf), op)
			if px:
				HOP.of(u.g).burst(e, c, R)   # 怪物崩解：冲击扫到那一拍补击杀碎屑 + 本色像素往外喷（只画）
	if a.ember:   # 热砂·余烬：反震圈留热砂，每 0.6 秒 4%（3 跳）
		while int(a.et) < 3 and el >= 0.6 * (int(a.et) + 1):
			var i: int = int(a.et)
			a.et = i + 1
			u.shape({"kind": "circle", "c": c, "r": R, "col": Color(1.0, 0.5, 0.2), "fill": 0.12, "life": 0.6})
			u.shape({"kind": "dots", "c": c, "r": R * 0.95, "n": 30, "col": Color(1.0, 0.6, 0.25), "life": 0.6})
			for e in u.in_circle(c, R):
				_once(u, a, o, a.eseg[i], e, 0.04, {"src": "热砂", "edge": e.pos.distance_to(c) > rc})
		return int(a.et) >= 3
	return el >= T + 0.12


## 星熊 v2（ult/ho_fx_v2，缺省 1；pixfx，docs/199 §7.8 第一批）：盾砸地顿帧 + 盾下地面碎裂整张（fx_hs_crack），格挡每跳裂开一圈；
## 反震顿帧 + 石尘冲击环（fx_hs_ring）+ 粒子 + 四拍隆起；盾阵六边形照旧（形状一眼是盾阵）。灰黑断裂，不用凯尔希的红缝
static func _ho_v3() -> bool:   # 打击感（10-31，pixfx §6.6）：反震冲击帧 + 逐帧烟尘；0 = 10-30 版
	return Bal.v("ult/ho_fx_v3", 1.0) > 0.0


static func _ho_v2(u) -> bool:
	return Bal.v("ult/ho_fx_v2", 1.0) > 0.0 and u.fx_ready("fx_hs_crack") and u.fx_ready("fx_hs_ring")

## docs/415 第 5 步：irene 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"

const IRP = preload("res://scripts/run/ult_px_ir.gd")   # 艾丽妮「宣判」转平面画面（docs/275，ult/px_plane_irene；只画）   # docs/415：只有她用，跟着这个文件读


const COL_WIND := Color(0.9, 0.95, 1.0)


## 弧线（折线近似）
static func _arc_lines(u, c: Vector2, r: float, a0: float, a1: float, n: int, col: Color, w: float, life: float, delay := 0.0) -> void:
	for i in n:
		var p0: Vector2 = c + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r
		var p1: Vector2 = c + Vector2.from_angle(lerpf(a0, a1, float(i + 1) / n)) * r
		u.shape({"kind": "line", "a": p0, "b": p1, "w": w, "col": col, "life": life, "delay": delay})


# ================================================================ 艾丽妮（§4.18）：前方 170° 扇形狂风卷起浮空 → 化风冲进去连斩 → 瞬身回原地 → 手炮朝风眼一枪收尾


static func _ir_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var half: float = deg_to_rad(90.0 if rt == "gale" else 85.0)
	var R: float = Bal.v("ult/ir_r", 860.0) * (sqrt(85.0 / 90.0) if rt == "gale" else 1.0)   # 狂飙：角度放宽、半径按等面积收
	var n: int = 8 if rt == "tide" else 6
	var ang: float = d.angle()
	var home: Vector2 = o.pos
	var org: Vector2 = home - d * Bal.v("ult/ir_back", 130.0)   # 扇形顶点在她身后 ir_back（10-30 对齐 §3.4：前沿仍约 730，身侧罩得更全）
	var col: Color = u._col(o)
	var tw: float = Bal.v("ult/ir_wind", 0.2)
	var v2: bool = _ir_v2(u)
	var vs: float = PF.vseed(u, home)
	# 起风：扇形底色 + 卷风的弧线（沿切向飞）
	u.shape({"kind": "sector", "c": org, "r": R, "a": ang, "half": half, "col": COL_WIND, "fill": 0.06 if v2 else 0.1, "life": 1.0})
	if v2:
		_ir_gale_v2(u, org, R, ang, half, vs)
	for j in (0 if v2 else 4):
		var rr: float = R * (0.3 + 0.22 * j)
		_arc_lines(u, org, rr, ang - half, ang + half, 12, Color(COL_WIND, 0.7), 2.0, 0.5, 0.04 * j)
	for j in (0 if v2 else 28):
		var aj: float = ang - half + 2.0 * half * float((j * 11) % 28) / 27.0
		var rj: float = R * (0.2 + 0.75 * float((j * 7) % 10) / 9.0)
		var p: Vector2 = org + Vector2.from_angle(aj) * rj
		var tg: Vector2 = Vector2.from_angle(aj + PI / 2.0 * (1.0 if j % 2 == 0 else -1.0))
		u.shape({"kind": "line", "a": p, "b": p + tg * 50.0, "w": 2.5, "col": COL_WIND, "life": 0.45, "v": tg * 420.0 + Vector2.from_angle(aj) * 90.0, "delay": 0.01 * (j % 6)})
	o.face_to(ang)
	var cuts: Array = []
	for i in n:
		var lo: float = ang - half + 2.0 * half * i / n
		var hi: float = ang - half + 2.0 * half * (i + 1) / n
		var mid: float = (lo + hi) * 0.5
		var rr: float = R * (0.42 if i % 2 == 0 else 0.68)   # 一近一远，之字形穿过风暴
		cuts.append({"lo": lo, "hi": hi, "p": org + Vector2.from_angle(mid) * rr, "t": tw + 0.02 + float(i) * Bal.v("ult/ir_cut_gap", 0.075), "done": false})
	var tb: float = float(cuts[-1].t) + 0.08
	return {"org": org, "ang": ang, "half": half, "R": R, "tw": tw, "wseg": {}, "wind": false, "cuts": cuts, "cseg": {}, "cf": Bal.v("ult/ir_cut", 0.6),
		"tb": tb, "back": false, "shot": false, "eye": home + Vector2.from_angle(ang) * Bal.v("ult/ir_eye", 420.0), "bseg": {}, "air": [], "prev": home, "home": home,
		"v2": v2, "vs": vs}


static func _ir_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var org: Vector2 = a.org
	var ang: float = a.ang
	var half: float = a.half
	var R: float = a.R
	var col: Color = u._col(o)
	var rc: float = R * _core()
	_air_tick(u, a)
	if not a.wind and t >= float(a.tw) * 0.5:
		a.wind = true
		for e in _in_sector(u, org, R, ang, half):
			_once(u, a, o, a.wseg, e, Bal.v("ult/ir_wind_f", 0.1), {"src": "起风", "pre": true, "edge": e.pos.distance_to(org) > rc})
			if not e.dead:
				_launch(u, a, e, Bal.v("ult/ir_lift", 1.2), 60.0)
	for ai in a.cuts.size():
		var ct: Dictionary = a.cuts[ai]
		if ct.done or t < float(ct.t):
			continue
		ct.done = true
		var p: Vector2 = ct.p
		if a.v2:   # 化风冲刺的残影：沿路线一段风线（不画直线）
			var dd: Vector2 = p - a.prev
			_ir_wind(u, a.prev, dd.normalized(), dd.length(), Vector2.ZERO, 0.18, float(a.vs) + ai * 2.1, Color(0.85, 0.88, 0.94, 0.7))
		else:
			u.shape({"kind": "line", "a": a.prev, "b": p, "w": 7.0, "col": col.lerp(Color.WHITE, 0.4), "life": 0.15})   # 化风冲刺的残影
		_lead_move(u, o, p)
		a.prev = p
		var mid: float = (float(ct.lo) + float(ct.hi)) * 0.5
		o.face_to(mid)
		o.play_vis_anim("attack")
		var pa: Vector2 = org + Vector2.from_angle(float(ct.lo)) * R * 0.2
		var pb: Vector2 = org + Vector2.from_angle(float(ct.hi)) * R * 0.97
		if ai % 2 == 1:
			pa = org + Vector2.from_angle(float(ct.hi)) * R * 0.2
			pb = org + Vector2.from_angle(float(ct.lo)) * R * 0.97
		if a.v2:
			_ir_cut_v2(u, pa, pb, p, float(a.vs) + ai * 3.7, ai)
		else:
			u.shape({"kind": "blade", "a": pa, "b": pb, "w": 10.0, "col": Color.WHITE, "glow": col, "grow": 0.03, "life": 0.2})
			u.strip("fx_irene_crescent_wide", p, {"ang": mid, "sc": 2.4})
		for e in u.in_circle(org, R):
			var dv: Vector2 = e.pos - org
			var ea: float = angle_difference(ang, dv.angle())
			var rel: float = ea + half
			if absf(ea) > half and dv.length() >= 30.0:
				continue
			var lo_r: float = float(ct.lo) - (ang - half)
			var hi_r: float = float(ct.hi) - (ang - half)
			if dv.length() >= 30.0 and (rel < lo_r - 0.0001 or rel > hi_r + 0.0001):
				continue
			_once(u, a, o, a.cseg, e, float(a.cf), {"src": "连斩", "edge": dv.length() > rc})
	var tb: float = a.tb
	if not a.back and t >= tb:
		a.back = true   # 瞬身回原地，转身举手炮
		var home: Vector2 = a.home
		if a.v2:
			var dh: Vector2 = home - o.pos
			_ir_wind(u, o.pos, dh.normalized(), dh.length(), Vector2.ZERO, 0.18, float(a.vs) + 40.0, Color(0.85, 0.88, 0.94, 0.7))
		else:
			u.shape({"kind": "line", "a": o.pos, "b": home, "w": 6.0, "col": col.lerp(Color.WHITE, 0.5), "life": 0.15})
		_lead_move(u, o, home)
		_lead_land(u, o)
		o.face_to(ang)
	var eye: Vector2 = a.eye
	if not a.shot and t >= tb + 0.06:
		a.shot = true
		var home: Vector2 = a.home
		u.shape({"kind": "line", "a": home + Vector2(0, -18), "b": eye, "w": 4.0, "col": Color(1.0, 0.95, 0.75), "life": 0.08})
		u.strip("fx_irene_gun_burst", home + Vector2.from_angle(ang) * 30.0 + Vector2(0, -18), {"ang": ang, "sc": 2.5})
	if a.shot and not a.get("boom", false) and t >= tb + 0.12:
		a["boom"] = true
		o.screen_shake(0.8)
		var br: float = Bal.v("ult/ir_boom_r", 280.0)
		if a.v2:
			_ir_boom_v2(u, eye, br, org, R, ang, half, float(a.vs))
		else:
			u.strip("fx_cannon_burst", eye + Vector2(0, 30), {"o": Vector2(16, 27), "sc": 5.0})
			u.shape({"kind": "circle", "c": eye, "r": br, "col": Color(1.0, 0.8, 0.5), "fill": 0.35, "life": 0.25})
			_ring(u, eye, br, 30.0, col.lerp(Color.WHITE, 0.5), 0.35, 12.0)
			_arc_lines(u, org, R, ang - half, ang + half, 16, Color(COL_WIND, 0.8), 4.0, 0.3)   # 风暴边缘被炸散
		var bf: float = Bal.v("ult/ir_boom", 0.35)
		for e in _in_sector(u, org, R, ang, half):
			var de: float = e.pos.distance_to(eye)
			if de <= br:
				_once(u, a, o, a.bseg, e, bf, {"src": "手炮", "edge": de > br * _core()})
			else:
				_once(u, a, o, a.bseg, e, bf * Bal.v("ult/ir_boom_out", 0.6), {"src": "手炮", "edge": true})
	var air_end: float = Bal.v("ult/ir_lift", 1.2) + float(a.tw) * 0.5
	if a.get("boom", false) and t >= maxf(tb + 0.15, air_end):
		_air_end(u, a)
		return true
	return false


# ================================================================ 艾丽妮「宣判」（用户 10-31 选 A 并修改；docs/199 §7.15；开关 ult/ir_verdict 缺省 1，0 = 原扇形狂风连斩 + 手炮）
## ① 定罪（0.1 秒）：脚下盖下金色审判纹章（fx_irv_seal，从 1.25 倍压到位），圈内敌人被地下伸出的锁链（fx_irv_chain1–4）直接钉住（眩晕，不拖拽）；
## ② 行刑（0.18–0.78 秒）：她原地旋风转身连转 3 圈（狂飙路线 4 圈），细剑扫斩 + 手铳朝四周连射：脚下 smear 弧（fx_irv_smear1–4）跟着转、速度线、枪口火光；
##    第一圈扫到谁就斩谁（按方位角随刀扫过的先后）；
## ③ 收尾（0.85 秒起）：被钉住的敌人按距离由近到远连环炸开（0.4 秒铺满），锁链跟着断，最后纹章碎裂（金色分叉裂纹 + 碎片）；第一下爆炸走冲击帧（全屏），其余是局部光。
## 判定：以她为圆心半径 ult/ir_verdict_r 550（范围统一的标准面积 95 万平方像素，claude/ult-area-unify a3fa40308、docs/199 §5.10；扇形版的 708 是扇形半径，绕身整圈用它面积会超七成）。数值沿用原三段：定罪 ult/ir_wind_f 0.1（pre）、
## 斩 ult/ir_cut 0.6（pre）、炸 ult/ir_boom 0.35（半径一半以外 × ult/ir_boom_out 0.6），等范围统一后再对齐。色调冷白 / 金 / 深蓝（和流明暖金拉开）
const IRV_SEAL := "fx_irv_seal"


const IRV_CHAIN := ["fx_irv_chain1", "fx_irv_chain2", "fx_irv_chain3", "fx_irv_chain4"]


const IRV_SMEAR := ["fx_irv_smear1", "fx_irv_smear2", "fx_irv_smear3", "fx_irv_smear4"]


const IRV_GOLD := Color(0.95, 0.8, 0.45)


const IRV_WHITE := Color(0.88, 0.93, 1.0)


const IRV_NAVY := Color(0.2, 0.3, 0.55)


const IRV_FORKS := ["fx_sg_fork1", "fx_sg_fork2", "fx_sg_fork3", "fx_sg_fork4"]   # 金色碎裂：借推进之王灰白分叉裂缝染金（乌尔比安那组是青色，染金发绿）


static func _irv_start(u, o) -> Dictionary:
	var rt := _route(o)
	var c: Vector2 = o.pos
	var R: float = Bal.v("ult/ir_verdict_r", 550.0)   # 范围统一（claude/ult-area-unify a3fa40308、docs/199 §5.10）：标准面积 95 万平方像素 = 半径约 550 的绕身圆；画面全按它缩放
	var vs: float = PF.vseed(u, c)
	var spins: int = 4 if rt == "gale" else 3
	o.play_vis_anim("attack")
	if _irv3():   # 用户 10-31「镜头不要晃，固定」：整段终结技镜头钉在纹章中心（她穿梭时镜头不跟）
		u.cam_hold = c
		u.cam_hold_until = u.g.t + 1.7
	IRP.ev(u, "start", {"c": c, "R": R})   # 转平面（docs/275）：开着时纹章 / 光链 / 斩线 / 爆 / 收尾斩击都由 ult_px_ir 画，下面只留玩法
	# 定罪前一拍：纹章从 1.25 倍压下来（0.1 秒），金光收拢
	if u.fx_ready(IRV_SEAL) and not IRP.on():
		var rr: float = PF.tex_w(u, IRV_SEAL) * 0.5
		var s: Dictionary = u.strip(IRV_SEAL, c, {"layer": "back", "sc": R * 1.25 / rr, "sc1": R / rr, "scd": 0.1, "ang": PF.h(vs) * TAU, "life": 2.0, "fade": 0.3,
			"col": Color(0.95, 0.9, 0.78, 0.5), "col1": Color(0.75, 0.76, 0.82, 0.32), "cold": 0.5})   # 半透明盖地（深蓝底别盖满屏）
		return {"irv": true, "c": c, "R": R, "rc": R * _core(), "vs": vs, "spins": spins, "seal": s, "pins": [], "wseg": {}, "cseg": {}, "bseg": {},
			"stamped": false, "booms": [], "boomed": false, "air": [], "end_t": 99.0, "cf": Bal.v("ult/ir_cut", 0.6), "shot_t": 0.0, "smear_t": 0.0}
	return {"irv": true, "c": c, "R": R, "rc": R * _core(), "vs": vs, "spins": spins, "seal": {}, "pins": [], "wseg": {}, "cseg": {}, "bseg": {},
		"stamped": false, "booms": [], "boomed": false, "air": [], "end_t": 99.0, "cf": Bal.v("ult/ir_cut", 0.6), "shot_t": 0.0, "smear_t": 0.0}


static func _irv_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var vs: float = a.vs
	var px: bool = IRP.on()   # 转平面（docs/275）：只换画面
	# ① 定罪
	if not a.stamped and t >= 0.1:
		a.stamped = true
		u.g.vfx.stop(0.05, "ult", true)   # 局部顿一下
		if not px:
			u.light(c, R * 0.5, IRV_GOLD, 2.0 if _irv3() else 0.25)   # 用户 10-31「灯火的快速闪动让画面有闪烁感」：第三版只留这一盏、2 秒慢慢暗下去，其余短灯都不点
			PF.dust(u, c, 260.0, 0.0, vs, Vector2.ZERO, Color(0.6, 0.58, 0.55))
		var n := 0
		for e in u.in_circle(c, R):
			_once(u, a, o, a.wseg, e, Bal.v("ult/ir_wind_f", 0.1), {"src": "定罪", "pre": true, "edge": e.pos.distance_to(c) > float(a.rc)})
			if e.dead:
				continue
			if not e.boss:
				u.g.enemies_sys.add_cc(e, Bal.v("ult/ir_lift", 1.2) * (0.5 if e.elite else 1.0))   # 钉住（原来是挑飞浮空，同时长）
			var pin := {"e": e, "d": e.pos.distance_to(c), "chain": {}}
			if n < 18 and px:
				IRP.ev(u, "pin", {"e": e, "delay": 0.02 * (n % 6)})
			elif n < 18 and _irv2():   # 用户 10-31 改表现：锁链从纹章外圈一根根射出、绷直扎到怪身上（链节沿线逐节伸出 0.12 秒），扎中处金色碎光
				var rim: Vector2 = c + (e.pos - c).normalized() * R * 0.97 if e.pos.distance_to(c) > 1.0 else c + Vector2.RIGHT * R
				pin["rim"] = rim
				pin["links"] = _irv_chain(u, rim, e.pos + Vector2(0, -10), 0.02 * (n % 6))
				PF.particles(u, e.pos + Vector2(0, -10), 60, "ult_burst_s", [IRV_GOLD, IRV_WHITE], 0.12 + 0.02 * (n % 6), vs + n * 3.0, 40.0)
			elif n < 18:   # 锁链至多 18 根（伤害照打每一个）
				var nm := PF.pick(u, IRV_CHAIN, vs * 0.3 + n * 1.7)
				if nm != "":
					var tex: Texture2D = u._strip_tex(nm)
					var side: float = -1.0 if PF.h(vs + n) < 0.5 else 1.0
					pin.chain = u.strip(nm, e.pos + Vector2(-26.0 * side, 10.0), {"o": Vector2(0.0 if side > 0.0 else tex.get_width(), tex.get_height()), "sx": side,
						"sc": 70.0 / PF.tex_w(u, nm), "rev": 0.06, "rev0": 0.0, "life": 1.6, "fade": 0.2, "col": Color(1.05, 1.05, 1.1), "delay": 0.01 * (n % 5)})
				PF.particles(u, e.pos + Vector2(0, 6), 60, "ult_burst_s", [IRV_WHITE, Color(0.55, 0.6, 0.7)], 0.0, vs + n * 3.0, 40.0)
			n += 1
			a.pins.append(pin)
		a.pins.sort_custom(func(x, y): return float(x.d) < float(y.d))
	for pn in a.pins:   # 链子末端跟着被锁的怪（被推挤时链子绷着跟）
		if pn.has("links") and not pn.e.dead and not pn.get("done", false):
			_irv_chain_follow(pn.links, Vector2(pn.rim), pn.e.pos + Vector2(0, -10))
	# ② 行刑：旋风转身
	var t0: float = 0.18
	var T: float = 0.6
	if _irv3() and t >= t0 and t < t0 + T:
		_irv_shuttle(u, a, o, (t - t0) / T)
	elif t >= t0 and t < t0 + T:
		var k: float = (t - t0) / T
		var th: float = float(a.spins) * TAU * (k * (1.2 - 0.2 * k))   # 起手猛、尾段略收
		o.face_to(th)
		if int(th / PI) != int(a.get("half", -1)):
			a["half"] = int(th / PI)
			o.play_vis_anim("attack")
		if t >= float(a.smear_t):   # 脚下 smear 弧跟着转（每 0.08 秒一片，转着淡）
			a.smear_t = t + 0.08
			var nm2 := PF.pick(u, IRV_SMEAR, vs * 0.5 + t * 13.0)
			if nm2 != "":
				var rr2: float = PF.tex_w(u, nm2) * 0.5
				var big: float = 1.6 if _irv2() else 1.0   # 用户 10-31 改表现：刀弧加大 + 外面再套一层反向的暗弧
				u.strip(nm2, c + Vector2(0, -6), {"layer": "back", "sc": 150.0 * big / rr2, "sc1": 175.0 * big / rr2, "scd": 0.12, "ang": th, "spin": 30.0, "life": 0.14, "fade": 0.08,
					"col": Color(0.78, 0.84, 0.95, 0.8)})   # 预审：旋斩中心别发白
				if _irv2():
					u.strip(nm2, c + Vector2(0, -6), {"layer": "back", "sc": 300.0 / rr2, "sc1": 340.0 / rr2, "scd": 0.12, "ang": th + 2.0, "spin": 26.0, "sx": -1.0, "life": 0.12, "fade": 0.08,
						"col": Color(0.4, 0.5, 0.72, 0.55)})
					for q in 3:   # 放射速度线：刀扫过的方向甩出三道细冷光
						var sv := Vector2.from_angle(th + q * 0.35)
						u.shape({"kind": "blade", "a": c + sv * 90.0, "b": c + sv * (200.0 + 80.0 * PF.h(t * 7.0 + q)), "w": 2.0, "col": IRV_WHITE, "glow": IRV_NAVY, "life": 0.07, "v": sv * 900.0})
		if t >= float(a.shot_t):   # 手铳朝四周连射：短曳光 + 枪口火光
			a.shot_t = t + 0.08
			var sd: Vector2 = Vector2.from_angle(th + 1.3 + (PF.h(t * 31.0) - 0.5) * 0.6)
			if _irv2() and not a.pins.is_empty():   # 用户 10-31 改表现：子弹真打到被锁的怪身上（金色细曳光一闪到目标 + 命中碎光）
				var pk: Dictionary = a.pins[int(PF.h(t * 17.0) * a.pins.size()) % a.pins.size()]
				if not pk.e.dead:
					sd = (pk.e.pos - c).normalized()
					var mz2: Vector2 = c + Vector2(0, -22) + sd * 26.0
					u.shape({"kind": "blade", "a": mz2, "b": pk.e.pos + Vector2(0, -12), "w": 2.0, "col": IRV_GOLD, "glow": IRV_NAVY, "life": 0.05})
					PF.particles(u, pk.e.pos + Vector2(0, -12), 20, "ult_burst_s", [IRV_GOLD], 0.0, t * 41.0, 24.0)
			var mz: Vector2 = c + Vector2(0, -22) + sd * 26.0
			u.shape({"kind": "blade", "a": mz, "b": mz + sd * 70.0, "w": 2.0, "col": IRV_GOLD, "glow": IRV_NAVY, "life": 0.05, "v": sd * 1600.0})
			PF.particles(u, mz, 20, "ult_burst_s", [IRV_GOLD], 0.0, t * 53.0, 16.0)
		for e in u.in_circle(c, R):   # 第一圈：刀扫过谁斩谁
			if a.cseg.has(int(e.id)):
				continue
			var fa: float = fposmod((e.pos - c).angle(), TAU) / TAU
			if fa <= minf(1.0, k * float(a.spins)):
				_once(u, a, o, a.cseg, e, float(a.cf), {"src": "行刑", "pre": true, "edge": e.pos.distance_to(c) > float(a.rc)})
				if e.dead and a.cseg.size() % 3 == 0:
					PF.particles(u, e.pos, 30, "ult_burst_s", [IRV_WHITE, IRV_NAVY], 0.0, float(e.id), 30.0)
	if t >= t0 + T and not a.has("spun"):
		a["spun"] = true
		o.play_vis_anim("attack")
		if _irv3():   # 穿梭完瞬身回纹章中心
			if px:
				IRP.ev(u, "dash", {"a": o.pos, "b": c})
			else:
				u.shape({"kind": "blade", "a": o.pos, "b": c, "w": 4.0, "col": IRV_WHITE, "glow": IRV_NAVY, "life": 0.12})
			_lead_move(u, o, c)
			_lead_land(u, o)
		for e in u.in_circle(c, R):   # 收刀前扫漏的补斩（刀扫过时还没进圈的）
			_once(u, a, o, a.cseg, e, float(a.cf), {"src": "行刑", "pre": true, "edge": e.pos.distance_to(c) > float(a.rc)})
	# ③ 收尾：由近到远连环炸开
	var tb: float = 0.85
	if t >= tb and not a.boomed:
		a.boomed = true
		var pins: Array = a.pins
		for e in u.in_circle(c, R):   # 圈里后进来、没钉住的也要炸（份额同原手炮）
			var has := false
			for pn in pins:
				if pn.e == e:
					has = true
					break
			if not has:
				pins.append({"e": e, "d": e.pos.distance_to(c), "chain": {}})
		pins.sort_custom(func(x, y): return float(x.d) < float(y.d))
		for i in pins.size():
			pins[i]["tb"] = tb + 0.4 * float(pins[i].d) / R
		a["end_t"] = tb + 0.4 + 0.3
	if a.boomed:
		for pn in a.pins:
			if pn.get("done", false) or t < float(pn.tb):
				continue
			pn["done"] = true
			var e: Dictionary = pn.e
			var bp: Vector2 = e.pos if not e.dead else pn.get("last", e.pos)
			var fr: float = Bal.v("ult/ir_boom", 0.35) * (1.0 if float(pn.d) <= R * 0.5 else Bal.v("ult/ir_boom_out", 0.6))
			var fc: bool = _irv3() and Bal.v("ult/ir_final_cut", 1.0) > 0.0   # 用户 10-31「冲击帧放在最后的斩击」：连环爆都标 pre，冲击帧挪到斩击爆裂
			if e.dead:
				u._seg_sfx("宣判")   # 被钉住的敌人多半已被行刑斩死、_once 不再命中：炸开照样出声（原来只在命中时配声，11-01 终结技审查录像里连环爆一声都没有）
			_once(u, a, o, a.bseg, e, fr, {"src": "宣判", "pre": fc, "edge": float(pn.d) > float(a.rc)})   # 第一下（非 pre）= 冲击帧
			var hh: float = PF.h(vs + float(pn.d))
			if px:
				IRP.ev(u, "boom", {"e": e, "p": bp, "big": float(pn.d) <= R * 0.5})
			elif _irv2():   # 用户 10-31 改表现：每一炸更大更实——金白爆团 + 烟尘 + 地块崩起；链子崩成链节飞散
				PF.particles(u, bp, 200, "ult_burst", [Color(0.8, 0.66, 0.38), Color(0.45, 0.52, 0.7)], 0.0, vs + float(pn.d), 90.0 + 40.0 * hh)   # 预审：连环爆叠起来发白，压暗一档
				PF.dust(u, bp, 120.0, 0.03, vs + float(pn.d) * 0.1, Vector2.ZERO, Color(0.6, 0.58, 0.56))
				PF.aftershock(u, bp, 50.0, vs + float(pn.d), 0.02, 3, Color(0.75, 0.72, 0.7))
				if int(pn.d) % 3 == 0 and not _irv3():
					u.light(bp, 130.0, IRV_GOLD, 0.15)
				if pn.has("links"):
					_irv_chain_break(pn.links, Vector2(pn.rim), bp, vs + float(pn.d))
			else:
				PF.particles(u, bp, 120, "ult_burst_s", [IRV_GOLD, IRV_NAVY], 0.0, vs + float(pn.d), 60.0 + 30.0 * hh)
				if int(pn.d) % 2 == 0:
					PF.dust(u, bp, 90.0, 0.04, vs + float(pn.d) * 0.1, Vector2.ZERO, Color(0.7, 0.72, 0.78))
				u.light(bp, 120.0, IRV_WHITE, 0.15)
			var ch: Dictionary = pn.chain
			if not ch.is_empty():   # 锁链断：链子 0.1 秒内淡掉、迸几颗链节碎片
				ch.max = float(ch.age) + 0.1
				PF.particles(u, bp + Vector2(0, -10), 30, "ult_burst_s", [Color(0.6, 0.65, 0.75), IRV_GOLD], 0.0, vs + float(pn.d) * 2.0, 45.0)
		if t >= float(a.end_t) - 0.3 and not a.has("shatter"):
			a["shatter"] = true   # 纹章碎裂：金色分叉裂纹从中心炸开 + 纹章快淡 + 大光 + 金白粒子
			var s: Dictionary = a.seal
			if _irv3() and Bal.v("ult/ir_final_cut", 1.0) > 0.0:   # 用户 10-31「最后接一个斩击暴烈」
				_irv_final_cut(u, c, R, vs, a)
			if not s.is_empty() and _irv3():   # 用户 10-31「纹章改成缓慢消失，而不是被切碎」：1.4 秒慢慢冷下去、淡掉
				s["col"] = s.get("col1", s.get("col", Color.WHITE))
				s.erase("col1")
				s.max = float(s.age) + 1.4
				s["fade"] = 1.4
			elif not s.is_empty() and _irv2():   # 用户 10-31 改表现：纹章本体碎成 7 条竖片，各自往外崩飞、转着落地淡掉
				_irv_shatter(u, s, c, vs)
				s.max = float(s.age)
			elif not s.is_empty():
				s.max = float(s.age) + 0.25
			var cl_l: Array = []
			for j in 8:   # 纹章碎裂：细、短、长短悬殊的金色裂纹，亮一下很快冷掉（粗长的会像树根）
				cl_l.append(R * (0.3 + 0.35 * PF.h(vs + j * 4.3)))
			if not _irv2():
				PF.cracks(u, IRV_FORKS, c, PF.angles(8, PF.h(vs) * TAU, vs), cl_l, {"seed": vs, "r0": 40.0, "rev": 0.15, "rev0": 0.2, "life": 0.9, "fade": 0.5,
				"big": 0.45, "small": 0.3, "col": Color(1.0, 0.86, 0.5), "col1": Color(0.3, 0.3, 0.34, 0.6), "cold": 0.35})
			if not px:
				PF.particles(u, c, 300, "ult_burst", [Color(0.85, 0.7, 0.4)], 0.0, vs, R * 0.5)   # 深蓝粒子团放大后成一块平的蓝圆盘，只留暗金
			if not _irv3() and not px:
				PF.aftershock(u, c, R * 0.7, vs, 0.05, 10, Color(0.75, 0.72, 0.7))   # 纹章碎块崩起
			if not _irv3() and not px:
				u.light(c, R * 0.6, IRV_GOLD, 0.25)
	return a.boomed and t >= float(a.end_t)


## ---- 「宣判」行刑第三版（用户 10-31「从旋风连斩改成在纹章内来回穿梭斩击，最后爆炸」；开关 ult/ir_verdict3 缺省 1，0 = 旋风连斩）：
## 0.6 秒里她在纹章内来回瞬身穿梭 6 刀（狂飙路线 8 刀）：落点在纹章 0.78 R 圈上按星形跳（每刀转 ~0.62 圈，来回交错），每刀一道冷白细斩线贯穿全程 +
## 刀口迸冷白 / 深蓝粒子 + 沿线一撮金色碎光 + 起落两端尘；结算同旋风版（按刀扫过的方位角先后斩到每只，0.6 份额），穿梭完瞬身回中心，接连环爆
static func _irv3() -> bool:
	return Bal.v("ult/ir_verdict3", 1.0) > 0.0


static func _irv_shuttle(u, a: Dictionary, o, k: float) -> void:
	var c: Vector2 = a.c
	var R: float = a.R
	var vs: float = a.vs
	var nd: int = 8 if int(a.spins) >= 4 else 6
	var j: int = mini(nd - 1, int(k * nd))
	if j != int(a.get("dash", -1)):
		a["dash"] = j
		var a0: float = PF.h(vs) * TAU + j * TAU * 0.62
		var np: Vector2 = c + Vector2.from_angle(a0 + (PF.h(vs + j) - 0.5) * 0.4) * R * (0.65 + 0.2 * PF.h(vs + j * 3.0))
		var fp: Vector2 = o.pos
		var dv: Vector2 = (np - fp).normalized() if np != fp else Vector2.RIGHT
		if IRP.on():   # 转平面（docs/275）：斩线 / 细线 / 落点水花由 ult_px_ir 画
			IRP.ev(u, "dash", {"a": fp, "b": np})
		else:
			u.shape({"kind": "blade", "a": fp - dv * 30.0, "b": np + dv * 40.0, "w": 6.0, "col": IRV_WHITE, "glow": IRV_NAVY, "grow": 0.03, "life": 0.28})   # 斩线
			u.shape({"kind": "blade", "a": fp, "b": np, "w": 2.0, "col": IRV_GOLD, "glow": IRV_NAVY, "life": 0.4})   # 留下的金丝
			for q in 3:
				PF.particles(u, fp.lerp(np, (q + 0.5) / 3.0), 40, "ult_burst_s", [IRV_WHITE, IRV_NAVY], 0.02 * q, vs + j * 7.0 + q, 50.0)
			PF.dust(u, np + Vector2(0, 8), 80.0, 0.0, vs + j, -dv * 60.0, Color(0.62, 0.64, 0.7))
		_lead_move(u, o, np)
		o.face_to(dv.angle())
		o.play_vis_anim("attack")
	for e in u.in_circle(c, R):   # 结算同旋风版：按方位角先后斩到
		if a.cseg.has(int(e.id)):
			continue
		var fa: float = fposmod((e.pos - c).angle(), TAU) / TAU
		if fa <= minf(1.0, k * float(a.spins)):
			_once(u, a, o, a.cseg, e, float(a.cf), {"src": "行刑", "pre": true, "edge": e.pos.distance_to(c) > float(a.rc)})


## 收尾斩击爆裂：连环爆之后一刀横贯整个纹章（冷白主刃 + 金色细刃 + 深蓝宽影，0.05 秒划开），斩线上从中心往两端接连炸开 7 团金白爆 + 烟尘；顿帧 0.06；
## 不点短灯（用户嫌闪）。只有画面，伤害 / 时长不变（图形在终结技结束后自己播完）
static func _irv_final_cut(u, c: Vector2, R: float, vs: float, a := {}) -> void:
	var dv := Vector2.from_angle(PF.h(vs + 77.0) * PI)
	var n0: int = u.shapes.size()
	if not a.is_empty() and Bal.v("ult/ir_cut_hf", 1.0) > 0.0:   # 11-01 细调：原来只调 impact、没开冲击帧 → 走了共用白闪，录像里整屏发白一拍；改成真正的冲击帧（剪影只给斩线 + 主裂缝）
		PF.hf_on(u, a)
	u.impact(c)   # 冲击帧放在这一刀（顿帧 + 慢放，用户 10-31）
	if IRP.on():   # 转平面（docs/275）：斩线 / 裂缝 / 沿线爆 / 碎石 / 尘墙由 ult_px_ir 画（冲击帧剪影也在那边画）；只留声音
		IRP.ev(u, "final", {"c": c, "R": R, "dv": dv})
		var sfx0: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() else null
		if sfx0 != null:
			sfx0.play("boom", -1.0, 1.1)
		return
	# 一刀劈开大地：斩线两侧各一条粗分叉裂缝从中心往两端长出去（先金亮后冷成暗缝）+ 沿线地块崩起 + 两侧尘墙往外推
	var fk: Array = []
	for k in 2:
		fk.append(dv.angle() + PI * k)
	PF.cracks(u, IRV_FORKS, c, fk, [R * 1.15, R * 1.15], {"seed": vs + 3.0, "r0": 10.0, "rev": 0.12, "rev0": 0.1, "life": 2.0, "fade": 0.8,
		"big": 1.05, "small": 1.0, "col": Color(1.0, 0.86, 0.5), "col1": Color(0.3, 0.28, 0.3, 0.8), "cold": 0.5, "delay": 0.0})   # 11-01：1.6 倍粗 + 近黑冷色在录像里成一条黑色大沟，收细、冷成暗灰
	for k in 2:   # 再各补一条细一点、略偏的副裂，避免一根直线
		var side: float = -1.0 if k == 0 else 1.0
		PF.cracks(u, IRV_FORKS, c + dv * side * R * 0.25, [dv.angle() + (PI if side < 0.0 else 0.0) + side * 0.12], [R * 0.8],
			{"seed": vs + 9.0 + k, "rev": 0.15, "rev0": 0.1, "life": 1.8, "fade": 0.7, "big": 0.8, "small": 0.8, "col": Color(0.95, 0.8, 0.45), "col1": Color(0.2, 0.19, 0.2), "cold": 0.5, "delay": 0.04})
	for q in 14:   # 沿线地块崩起（离中心越远越晚）
		var x: float = (float(q) - 6.5) / 6.5
		var hh: float = PF.h(vs + q * 1.9)
		var nv: Vector2 = dv.orthogonal() * (1.0 if q % 2 == 0 else -1.0)
		PF.rock(u, c + dv * R * x * 1.05 + nv * (10.0 + 20.0 * hh), nv * (60.0 + 80.0 * hh), 160.0 + 140.0 * hh, hh, 0.5, 0.03 * absf(x) * 4.0, Color(0.8, 0.76, 0.72))
	for k in 2:
		var nv2: Vector2 = dv.orthogonal() * (1.0 if k == 0 else -1.0)
		for q in 4:
			PF.dust(u, c + dv * R * ((float(q) - 1.5) / 1.5) * 0.8 + nv2 * 20.0, 130.0, 0.05 + 0.03 * q, vs + k * 5.0 + q, nv2 * 140.0, Color(0.6, 0.58, 0.56))
	u.shape({"kind": "blade", "a": c - dv * R * 1.15, "b": c + dv * R * 1.15, "w": 22.0, "col": Color(0.35, 0.45, 0.7), "glow": IRV_NAVY, "grow": 0.0, "life": 0.45})   # 出手一帧到位（pixfx §6.6-1）
	u.shape({"kind": "blade", "a": c - dv * R * 1.1, "b": c + dv * R * 1.1, "w": 10.0, "col": IRV_WHITE, "glow": IRV_NAVY, "grow": 0.0, "life": 0.35, "hf": true})
	u.shape({"kind": "blade", "a": c - dv * R * 1.05, "b": c + dv * R * 1.05, "w": 3.0, "col": IRV_GOLD, "glow": IRV_GOLD, "grow": 0.0, "life": 0.6})
	for i in range(n0, u.shapes.size()):   # 主裂缝进剪影
		if str(u.shapes[i].get("name", "")) in IRV_FORKS:
			u.shapes[i]["hf"] = true
	for i in 7:
		var x: float = (float(i) - 3.0) / 3.0
		var bp: Vector2 = c + dv * R * x * 0.95 + dv.orthogonal() * (PF.h(vs + i) - 0.5) * 30.0
		var dl: float = 0.08 + 0.04 * absf(x) * 3.0
		PF.particles(u, bp, 80, "ult_burst", [Color(0.72, 0.6, 0.34), Color(0.36, 0.42, 0.6)], dl, vs + i * 9.0, 110.0 + 30.0 * PF.h(vs + i * 2.0))   # 11-01 预审：冲击帧后 7 团叠成一片近白 → 减量压暗
		PF.dust(u, bp, 110.0, dl + 0.03, vs + i * 3.0, dv.orthogonal() * (60.0 if i % 2 == 0 else -60.0), Color(0.62, 0.62, 0.66))
	var sfx: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() else null
	if sfx != null:
		sfx.play("boom", -1.0, 1.1)


## ---- 「宣判」表现第二版（用户 10-31「纹章没问题，后面的表现形式需要改」：锁链 / 旋风 / 连环爆 / 碎裂四段都改；开关 ult/ir_verdict2 缺省 1，0 = 第一版）
const IRV_LINK := "fx_ulpianus_chain_tile"   # 链节（乌尔比安锚链那张，染金）


static func _irv2() -> bool:
	return Bal.v("ult/ir_verdict2", 1.0) > 0.0


## 从 a 往 b 逐节铺链节（每节晚 0.012 秒出现 = 链子射出去），返回链节列表（跟随 / 断裂用）
static func _irv_chain(u, a: Vector2, b: Vector2, d0: float) -> Array:
	var out: Array = []
	if not u.fx_ready(IRV_LINK):
		return out
	var arr: Array = u.tiles_line(IRV_LINK, a, b, {"life": 1.8, "fade": 0.2, "col": Color(2.4, 1.9, 1.0), "sc": 1.2, "f": 0})   # 链节原图是暗青，乘亮成金
	var L0: float = maxf(1.0, a.distance_to(b))
	for i in arr.size():
		arr[i].age = -(d0 + 0.012 * i)
		arr[i]["sx0"] = float(arr[i].get("sx", 1.0))
		arr[i]["L0"] = L0
		out.append(arr[i])
	return out


## 链子末端跟着怪：各节按比例重新摆、角度 / 拉伸跟着改
static func _irv_chain_follow(links: Array, a: Vector2, b: Vector2) -> void:
	var n: int = links.size()
	if n == 0:
		return
	var L: float = a.distance_to(b)
	var ang: float = (b - a).angle()
	for i in n:
		var s: Dictionary = links[i]
		s.c = a.lerp(b, float(i) / n)
		s.ang = ang
		s.sx = float(s.sx0) * L / maxf(1.0, float(s.L0))


## 链子断：每节带一点往外的速度 + 重力 + 转，0.4 秒淡掉
static func _irv_chain_break(links: Array, a: Vector2, b: Vector2, sd: float) -> void:
	var n: int = links.size()
	for i in n:
		var s: Dictionary = links[i]
		var k: float = float(i) / maxf(1.0, float(n))
		var dv: Vector2 = ((b - a).normalized().orthogonal() * (PF.h(sd + i) - 0.5) * 2.0 + (b - a).normalized() * k).normalized()
		s["v"] = dv * (120.0 + 160.0 * PF.h(sd + i * 3.0)) + Vector2(0, -120.0)
		s["grav"] = 900.0
		s["spin"] = (PF.h(sd + i * 5.0) - 0.5) * 12.0
		s.max = float(s.age) + 0.4
		s["fade"] = 0.3


## 纹章碎裂：把纹章贴图按 7 条竖片切开（ux / uw），每片放回原位，往外崩飞、转着落地、淡掉
static func _irv_shatter(u, s: Dictionary, c: Vector2, vs: float) -> void:
	var t: Texture2D = u._strip_tex(IRV_SEAL)
	var W: float = t.get_width()
	var H: float = t.get_height()
	var sc: float = float(s.get("sc1", s.get("sc", 1.0)))
	var wk: float = PF.tex_w(u, IRV_SEAL) / W * sc   # 1 纹素 = 多少世界
	var ang: float = float(s.get("ang", 0.0))
	var m := 7
	for k in m:
		var ux: float = floorf(W * k / m)
		var uw: float = floorf(W * (k + 1) / m) - ux
		var xw: float = (ux + uw * 0.5 - W * 0.5) * wk
		var pc: Vector2 = c + Vector2(xw, 0.0).rotated(ang)
		var out: Vector2 = (pc - c).normalized() if pc.distance_to(c) > 1.0 else Vector2.from_angle(PF.h(vs + k) * TAU)
		var hh: float = PF.h(vs + k * 2.3)
		u.strip(IRV_SEAL, pc, {"layer": "back", "sc": sc, "ang": ang, "o": Vector2(uw * 0.5, H * 0.5), "ux": ux, "uw": uw,
			"v": out * (160.0 + 140.0 * hh) + Vector2(0, -60.0), "grav": 260.0, "spin": (hh - 0.5) * 2.4, "life": 0.8, "fade": 0.5,
			"col": Color(1.15, 1.05, 0.85, 0.7), "col1": Color(0.6, 0.6, 0.66, 0.4), "cold": 0.35})


const IR_SMOKE := ["fx_ir_smoke1", "fx_ir_smoke2", "fx_ir_smoke3", "fx_ir_smoke4"]


const IR_GALE := "fx_ir_gale"


const IR_GOLD := Color(1.0, 0.82, 0.48)


static func _ir_v2(u) -> bool:
	return Bal.v("ult/ir_fx_v2", 1.0) > 0.0 and u.fx_ready(IR_GALE) and u.fx_ready(IR_SLASH[0]) and u.fx_ready(IR_SMOKE[0])


## 一段风线：从 p 起沿 dir 铺 len 长（截 fx_ir_gale 的一段，起点按哈希挑），往 v 飞、rev 秒内从尾到头显现
static func _ir_wind(u, p: Vector2, dir: Vector2, len: float, v: Vector2, life: float, hh: float, col: Color, delay := 0.0) -> void:
	var t: Texture2D = u._strip_tex(IR_GALE)
	var kk: float = PF.tex_w(u, IR_GALE) / t.get_width()
	var uw: float = minf(t.get_width() * 0.3, len / kk)
	u.strip(IR_GALE, p, {"layer": "back", "ang": dir.angle(), "o": Vector2(0.0, t.get_height() * 0.5), "ux": floorf(PF.h(hh) * (t.get_width() - uw)), "uw": uw,
		"sy": 1.0 if PF.h(hh + 3.0) < 0.5 else -1.0, "v": v, "rev": 0.12, "rev0": 0.25, "life": life, "fade": life * 0.5, "col": col, "delay": delay})


## 起风：扇形里三圈稀疏风线沿切向卷（同一圈同向、圈与圈反向错开），长短 / 起点 / 时刻按哈希
static func _ir_gale_v2(u, org: Vector2, R: float, ang: float, half: float, vs: float) -> void:
	for j in 3:
		var rr: float = R * (0.35 + 0.28 * j)
		var n: int = maxi(2, roundi(2.0 * half * rr / 420.0))
		var sg: float = 1.0 if j % 2 == 0 else -1.0
		for q in n:
			var hh: float = PF.h(vs * 0.7 + j * 13.0 + q * 3.1)
			var aj: float = ang - half + 2.0 * half * (q + 0.2 + 0.6 * hh) / n
			var rd := Vector2.from_angle(aj)
			var tg: Vector2 = rd.orthogonal() * sg
			var ln: float = 90.0 + 90.0 * PF.h(hh * 7.0)
			_ir_wind(u, org + rd * rr * (0.94 + 0.12 * hh) - tg * ln * 0.5, tg, ln, tg * (380.0 + 160.0 * hh) + rd * 70.0, 0.45 + 0.15 * hh,
				hh * 11.0, Color(0.8, 0.84, 0.9, 0.6), 0.03 * j + 0.06 * PF.h(hh * 5.0))


## 一刀：灰冷白长弧斩光从 pa 划到 pb（0.05 秒划开、0.2 秒淡），隔刀翻面 + 刀口一小撮风线迸开 + 冷光
static func _ir_cut_v2(u, pa: Vector2, pb: Vector2, p: Vector2, sd: float, ai: int) -> void:
	var name := PF.pick(u, IR_SLASH, sd)
	var t: Texture2D = u._strip_tex(name)
	var L: float = pa.distance_to(pb)
	var dv: Vector2 = (pb - pa) / maxf(1.0, L)
	var sx: float = L / PF.tex_w(u, name)
	var fl: float = (1.0 if ai % 2 == 0 else -1.0) * (1.0 if PF.h(sd + 2.0) < 0.7 else -1.0)
	u.strip(name, pa, {"ang": dv.angle(), "o": Vector2(0.0, t.get_height() * 0.5), "sx": sx, "sy": fl * clampf(sx, 0.85, 1.25),
		"rev": 0.05, "rev0": 0.08, "life": 0.2, "fade": 0.14, "col": Color(0.88, 0.9, 0.94, 0.85)})   # 六刀 0.075 秒一刀：寿命短、略暗，免得叠成一片白
	u.light(p, 170.0, Color(0.8, 0.88, 1.0), 0.12)
	for q in 2:
		var dq := Vector2.from_angle(dv.angle() + (PF.h(sd + q) - 0.5) * 1.6)
		_ir_wind(u, p, dq, 70.0 + 40.0 * PF.h(sd * 3.0 + q), dq * 520.0, 0.25, sd + q * 5.0, Color(0.85, 0.88, 0.94, 0.6))


## 手炮落点：亮核 0.08 秒（约 2–3 帧）→ 金褐烟团两团鼓开冷成暗褐 + 金色粒子 + 碎片飞落 + 顿帧；风暴边缘一圈风线往外炸散
static func _ir_boom_v2(u, eye: Vector2, br: float, org: Vector2, R: float, ang: float, half: float, vs: float) -> void:
	u.g.vfx.stop(Bal.v("ult/ir_hitstop", 0.08), "ult", true)   # 停顿感：炸开那一下顿住（画面层）
	u.shape({"kind": "circle", "c": eye, "r": br * 0.42, "col": Color(1.0, 0.93, 0.72), "fill": 0.92, "life": 0.08})
	u.shape({"kind": "circle", "c": eye, "r": br * 0.22, "col": Color(1.0, 0.98, 0.9), "fill": 0.95, "life": 0.06})
	u.light(eye, br * 1.7, IR_GOLD, 0.35)
	for l in 2:
		var name := PF.pick(u, IR_SMOKE, vs * 0.37 + l * 1.9)
		var rr: float = PF.tex_w(u, name) * 0.5
		var r0: float = br * (0.3 if l == 0 else 0.2)
		var r1: float = br * (0.78 if l == 0 else 0.55)
		u.strip(name, eye + Vector2.from_angle(PF.h(vs + l) * TAU) * br * 0.25 * l, {"sc": r0 / rr, "sc1": r1 / rr, "scd": 0.6, "life": 1.1 - 0.2 * l,
			"fade": 0.75, "ang": PF.h(vs * 1.3 + l * 7.0) * TAU, "sx": -1.0 if PF.h(vs + l * 4.0) < 0.5 else 1.0, "delay": 0.06 + 0.06 * l,
			"col": Color(1.15, 1.0, 0.85, 0.8), "col1": Color(0.45, 0.38, 0.33, 0.8), "cold": 0.45})
	PF.particles(u, eye, 600, "ult_burst", [Color(0.8, 0.6, 0.32), Color(0.62, 0.42, 0.22)], 0.03, vs, br * 1.35)
	PF.particles(u, eye, 100, "ult_ember", [Color(0.8, 0.55, 0.3)], 0.25, vs + 9.0)
	PF.aftershock(u, eye, br * 0.8, vs, 0.05, 9, Color(0.85, 0.7, 0.5))
	u.debris(eye, IR_GOLD, 3)
	_ring(u, eye, br, 30.0, Color(1.0, 0.85, 0.6, 0.6), 0.3, 4.0)
	var n: int = 6
	for q in n:   # 风暴边缘被炸散：风线往外甩
		var hh: float = PF.h(vs * 0.9 + q * 2.3)
		var aq: float = ang - half + 2.0 * half * (q + hh) / n
		var rd := Vector2.from_angle(aq)
		_ir_wind(u, org + rd * R * (0.85 + 0.1 * hh), rd, 90.0 + 60.0 * hh, rd * 600.0, 0.35, hh * 17.0, Color(0.85, 0.88, 0.94, 0.6), 0.04)

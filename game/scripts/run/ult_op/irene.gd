## docs/415 第 5 步：irene 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"

const IRP = preload("res://scripts/run/ult_px_ir.gd")   # 艾丽妮「宣判」转平面画面（docs/275；只画）；只有她用，跟着这个文件读


# ================================================================ 艾丽妮「宣判」（用户 10-31 选 A 并修改；docs/199 §7.15、转平面 docs/275）
## ① 定罪（0.1 秒）：脚下盖下审判纹章，圈内敌人被锁链钉住（眩晕，不拖拽）；
## ② 行刑（0.18–0.78 秒）：她在纹章内来回瞬身穿梭 6 刀（狂飙路线 8 刀，用户 10-31「从旋风连斩改成在纹章内来回穿梭斩击，最后爆炸」），
##    落点在纹章里按星形跳（每刀转约 0.62 圈，来回交错），按方位角先后斩到每只，穿梭完瞬身回中心；
## ③ 收尾（0.85 秒起）：被钉住的敌人按距离由近到远连环炸开（0.4 秒铺满），最后一刀横贯纹章走冲击帧（全屏）。
## 纹章 / 光链 / 斩线 / 爆 / 裂缝都由 run/ult_px_ir.gd 画（这里用 IRP.ev 报时刻），这个文件只留玩法、声音和冲击帧
## 判定：以她为圆心半径 ult/ir_verdict_r 550（范围统一的标准面积 95 万平方像素，claude/ult-area-unify a3fa40308、docs/199 §5.10；扇形版的 708 是扇形半径，绕身整圈用它面积会超七成）。数值沿用原三段：定罪 ult/ir_wind_f 0.1（pre）、
## 斩 ult/ir_cut 0.6（pre）、炸 ult/ir_boom 0.35（半径一半以外 × ult/ir_boom_out 0.6），等范围统一后再对齐
static func _irv_start(u, o) -> Dictionary:
	var rt := _route(o)
	var c: Vector2 = o.pos
	var R: float = Bal.v("ult/ir_verdict_r", 550.0)   # 范围统一（claude/ult-area-unify a3fa40308、docs/199 §5.10）：标准面积 95 万平方像素 = 半径约 550 的绕身圆；画面全按它缩放
	var vs: float = PF.vseed(u, c)
	var spins: int = 4 if rt == "gale" else 3
	o.play_vis_anim("attack")
	# 用户 10-31「镜头不要晃，固定」：整段终结技镜头钉在纹章中心（她穿梭时镜头不跟）
	u.cam_hold = c
	u.cam_hold_until = u.g.t + 1.7
	IRP.ev(u, "start", {"c": c, "R": R})
	return {"c": c, "R": R, "rc": R * _core(), "vs": vs, "spins": spins, "pins": [], "wseg": {}, "cseg": {}, "bseg": {},
		"stamped": false, "boomed": false, "end_t": 99.0, "cf": Bal.v("ult/ir_cut", 0.6)}


static func _irv_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var vs: float = a.vs
	# ① 定罪
	if not a.stamped and t >= 0.1:
		a.stamped = true
		u.g.vfx.stop(0.05, "ult", true)   # 局部顿一下
		var n := 0
		for e in u.in_circle(c, R):
			_once(u, a, o, a.wseg, e, Bal.v("ult/ir_wind_f", 0.1), {"src": "定罪", "pre": true, "edge": e.pos.distance_to(c) > float(a.rc)})
			if e.dead:
				continue
			if not e.boss:
				u.g.enemies_sys.add_cc(e, Bal.v("ult/ir_lift", 1.2) * (0.5 if e.elite else 1.0))   # 钉住（原来是挑飞浮空，同时长）
			if n < 18:   # 锁链至多 18 根（伤害照打每一个）
				IRP.ev(u, "pin", {"e": e, "delay": 0.02 * (n % 6)})
			n += 1
			a.pins.append({"e": e, "d": e.pos.distance_to(c)})
		a.pins.sort_custom(func(x, y): return float(x.d) < float(y.d))
	# ② 行刑
	var t0: float = 0.18
	var T: float = 0.6
	if t >= t0 and t < t0 + T:
		_irv_shuttle(u, a, o, (t - t0) / T)
	if t >= t0 + T and not a.has("spun"):
		a["spun"] = true
		o.play_vis_anim("attack")
		# 穿梭完瞬身回纹章中心
		IRP.ev(u, "dash", {"a": o.pos, "b": c})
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
				pins.append({"e": e, "d": e.pos.distance_to(c)})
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
			var fc: bool = Bal.v("ult/ir_final_cut", 1.0) > 0.0   # 用户 10-31「冲击帧放在最后的斩击」：连环爆都标 pre，冲击帧挪到斩击爆裂
			if e.dead:
				u._seg_sfx("宣判")   # 被钉住的敌人多半已被行刑斩死、_once 不再命中：炸开照样出声（原来只在命中时配声，11-01 终结技审查录像里连环爆一声都没有）
			_once(u, a, o, a.bseg, e, fr, {"src": "宣判", "pre": fc, "edge": float(pn.d) > float(a.rc)})   # 第一下（非 pre）= 冲击帧
			IRP.ev(u, "boom", {"e": e, "p": bp, "big": float(pn.d) <= R * 0.5})
		if t >= float(a.end_t) - 0.3 and not a.has("shatter"):
			a["shatter"] = true
			if Bal.v("ult/ir_final_cut", 1.0) > 0.0:   # 用户 10-31「最后接一个斩击暴烈」
				_irv_final_cut(u, c, R, vs, a)
	return a.boomed and t >= float(a.end_t)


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
		# 转平面（docs/275）：斩线 / 细线 / 落点水花由 ult_px_ir 画
		IRP.ev(u, "dash", {"a": fp, "b": np})
		_lead_move(u, o, np)
		o.face_to(dv.angle())
		o.play_vis_anim("attack")
	for e in u.in_circle(c, R):   # 按方位角先后斩到
		if a.cseg.has(int(e.id)):
			continue
		var fa: float = fposmod((e.pos - c).angle(), TAU) / TAU
		if fa <= minf(1.0, k * float(a.spins)):
			_once(u, a, o, a.cseg, e, float(a.cf), {"src": "行刑", "pre": true, "edge": e.pos.distance_to(c) > float(a.rc)})


## 收尾斩击爆裂：连环爆之后一刀横贯整个纹章。不点短灯（用户嫌闪）。只有画面，伤害 / 时长不变（图形在终结技结束后自己播完）
static func _irv_final_cut(u, c: Vector2, R: float, vs: float, a := {}) -> void:
	var dv := Vector2.from_angle(PF.h(vs + 77.0) * PI)
	if not a.is_empty() and Bal.v("ult/ir_cut_hf", 1.0) > 0.0:   # 11-01 细调：原来只调 impact、没开冲击帧 → 走了共用白闪，录像里整屏发白一拍；改成真正的冲击帧（剪影只给斩线 + 主裂缝）
		PF.hf_on(u, a)
	u.impact(c)   # 冲击帧放在这一刀（顿帧 + 慢放，用户 10-31）
	IRP.ev(u, "final", {"c": c, "R": R, "dv": dv})
	var sfx0: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() else null
	if sfx0 != null:
		sfx0.play("boom", -1.0, 1.1)

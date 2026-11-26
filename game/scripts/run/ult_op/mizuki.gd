## docs/415 第 5 步：mizuki 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const MZP = preload("res://scripts/run/ult_px_mz.gd")   # 水月水母群转平面画面（docs/261 §8；只画）   # docs/415：只有她用，跟着这个文件读


# ================================================================ 水月（§4.12）：身后破土一条巨型触手，0.5 秒横扫指定方向的半圆 → 小触手抓漏网


## 半圆半径：§3.2 草案 640（屏内实测只覆盖约 40%），放到 ult/mz_r（700）、扫 200°（两侧各多 10°，免得正侧面漏）；10-30 对齐表扫角再放到 232°
static func _mz_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var col: Color = u._col(o)
	var R: float = Bal.v("ult/mz_r", 700.0)
	var half: float = deg_to_rad(Bal.v("ult/mz_arc", 232.0)) * 0.5   # 10-30 对齐表 200 → 232°（朝上瞄时右下 350 处精英也扫得到，屏内小怪 43% → 约 50%）
	var base: Vector2 = o.pos - d * 90.0
	o.face_to(d.angle())
	o.play_vis_anim("attack")
	var jelly: bool = FC.mz_jelly(u)   # 水母群（ult/mz_jelly，用户 10-30 粗稿）：大触手 / 钻洞 / 小触手都不画
	var v2: bool = FC.mz_v2(u) and not jelly   # 钻洞 / 小触手 v2：pixgen 小触手 + 地块隆起（ult/mz_grab_v2；大触手是上面的 ult/mz_fx_v2）
	if not v2 and not jelly:
		# 破土：身后地面炸开
		u.strip("fx_rock_burst", base, {"sc": 2.6})
		_ring(u, base, 110.0, 20.0, col.lerp(Color.WHITE, 0.3), 0.35, 8.0)
		u.shape({"kind": "circle", "c": base, "r": 70.0, "col": Color(0.08, 0.04, 0.12), "fill": 0.8, "life": 1.2})
	var a := {"d": d, "c": o.pos, "base": base, "R": R, "a0": d.angle() - half, "span": half * 2.0, "T0": Bal.v("ult/mz_rise", 0.15),
		"T": Bal.v("ult/mz_sweep", 0.5), "seg": {}, "kills": 0, "grab": false, "n_grab": 9 if rt == "awaken" else int(Bal.v("ult/mz_grab_n", 6.0)),
		"attach": rt == "bind", "bound": [], "trail_t": 0.0, "fx": [], "chain": [], "no_ring": true, "heal": 0.0}
	if v2:
		FC.mz_start(u, a, base)
	if jelly:
		FC.mz_jelly_start(u, a, o.pos, float(a.a0), float(a.span), R)
	for i in 28:   # 触手：28 节圆，由粗到细
		var w: float = lerpf(60.0, 10.0, float(i) / 27.0)
		a.chain.append(_keep(u, a, {"kind": "circle", "c": base, "r": w * 0.5, "col": col.darkened(0.35).lerp(Color(0.25, 0.1, 0.4), 0.3), "fill": 0.95, "life": 2.0}))
	for i in 8:   # 吸盘高光
		a.chain.append(_keep(u, a, {"kind": "circle", "c": base, "r": 5.0, "col": col.lerp(Color.WHITE, 0.6), "fill": 0.9, "life": 2.0}))
	if jelly:
		for s in a.chain:
			u.shapes.erase(s)
	elif _mz_v2(u):   # 触手 v2：pixgen 整条触手贴图（fx_mz_tent，左粗右细带吸盘）沿贝塞尔切成 MZ_SEGS 段贴，程序圆链不画
		for s in a.chain:
			u.shapes.erase(s)
		var tt: Texture2D = u._strip_tex(MZ_TENT)
		a["tsegs"] = []
		for i in MZ_SEGS:
			var sg: Dictionary = u.strip(MZ_TENT, base, {"ux": floorf(tt.get_width() * float(i) / MZ_SEGS), "uw": ceilf(tt.get_width() / float(MZ_SEGS)) + 2.0,
				"o": Vector2(0.0, tt.get_height() * 0.5), "life": 2.0})
			a.tsegs.append(sg)
			a.fx.append(sg)
	return a


## 水月 v2（ult/mz_fx_v2，缺省 1；用户 10-30「水月的触手需要重新生成」）：pixgen 整条触手（fx_mz_tent）沿 _mz_pose 的贝塞尔切段贴，
## 每段按切线转角、按段长拉伸，粗细跟贴图本身（根部粗、尖端卷曲）
const MZ_TENT := "fx_mz_tent"


const MZ_SEGS := 20   # 段越多弯处接缝越小（预审报 10 段拼接感明显）


static func _mz_v2(u) -> bool:
	return Bal.v("ult/mz_fx_v2", 1.0) > 0.0 and u.fx_ready(MZ_TENT)


static func _mz_tent_pose(u, a: Dictionary, ctrl: Vector2, tip: Vector2) -> void:
	if not a.has("tsegs"):
		return
	var base: Vector2 = a.base
	var tt: Texture2D = u._strip_tex(MZ_TENT)
	var seg_w: float = tt.get_width() / float(MZ_SEGS)   # 纹素
	var k0: float = u.g.PX / A.hires_of(tt)
	for i in MZ_SEGS:
		var ka: float = float(i) / MZ_SEGS
		var kb: float = float(i + 1) / MZ_SEGS
		var pa: Vector2 = base.lerp(ctrl, ka).lerp(ctrl.lerp(tip, ka), ka)
		var pb: Vector2 = base.lerp(ctrl, kb).lerp(ctrl.lerp(tip, kb), kb)
		var s: Dictionary = a.tsegs[i]
		s.c = pa
		s.ang = (pb - pa).angle()
		s.sx = pa.distance_to(pb) / (seg_w * k0) * 1.12   # 段间多叠一点，弯处不露缝
		s.sy = 0.9
		s.age = 0.0


## 触手形状：从身后根部出发，弯一道弧到当前角度的尖端（二次贝塞尔，控制点偏向扫动的来向）
static func _mz_pose(a: Dictionary, ang: float, reach: float) -> void:
	var base: Vector2 = a.base
	var c: Vector2 = a.c
	var tip: Vector2 = c + Vector2.from_angle(ang) * reach
	var ctrl: Vector2 = c + Vector2.from_angle(ang - 0.45) * reach * 0.55
	if a.has("tsegs"):
		a["_ctrl"] = ctrl
		a["_tip"] = tip
	var ch: Array = a.chain
	for i in 28:
		var k: float = float(i) / 27.0
		ch[i].c = base.lerp(ctrl, k).lerp(ctrl.lerp(tip, k), k)
	for j in 8:
		var k2: float = (float(j) + 0.5) / 9.0
		var p: Vector2 = base.lerp(ctrl, k2).lerp(ctrl.lerp(tip, k2), k2)
		var nrm: Vector2 = (ctrl.lerp(tip, k2) - base.lerp(ctrl, k2)).normalized().orthogonal()
		ch[28 + j].c = p + nrm * lerpf(16.0, 3.0, k2)


static func _mz_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var T0: float = a.T0
	var T: float = a.T
	var col: Color = u._col(o)
	var a0: float = a.a0
	var span: float = a.span
	if a.has("jl"):
		FC.mz_jelly_step(u, a, t)
	if t < T0 + T + 0.12:
		var reach: float
		var ang: float
		if t < T0:   # 破土升起：朝起扫角伸长
			reach = R * clampf(t / T0, 0.15, 1.0)
			ang = a0
		else:
			var k: float = clampf((t - T0) / T, 0.0, 1.0)
			var ke: float = k * k * (3.0 - 2.0 * k)   # 起扫慢、中段最快、收尾慢
			reach = R
			ang = a0 + span * ke
			# 扫过的敌人各吃一次 100%（10-30 对齐表 80% → 100%：原来精英 / Boss 只掉 32% / 6.4%）；被打倒的每只给队长回 0.2% 最大生命（至多 5%）
			for e in u.in_circle(c, R):
				if a.seg.has(int(e.id)):
					continue
				var off: Vector2 = e.pos - c
				var rel: float = fposmod(off.angle() - a0, TAU)
				if rel > span * ke + 0.05 and off.length() >= 60.0:
					continue
				a.seg[int(e.id)] = true
				if a.has("jl") and MZP.on():   # 转平面（docs/261 §8）：记下横扫打中的怪，炸开那一拍补崩解（只画）
					if not a.has("mz_hits"):
						a["mz_hits"] = []
					if a.mz_hits.size() < 60:
						a.mz_hits.append(e)
				var tg: Vector2 = Vector2.from_angle(off.angle() + PI / 2.0)
				var ep: Vector2 = e.pos
				_hit(u, a, o, e, Bal.v("ult/mz_sweep_frac", 1.0), {"src": "横扫", "edge": off.length() > R * (1.0 - _edge_w()), "kb": _kb_for(e, tg, 140.0, 60.0), "pre": a.has("jl")})   # 水母群：冲击落在一起炸开那一下
				if a.has("jl"):
					FC.mz_jelly_hit(u, a, ep, t)
				if e.dead and float(a.heal) < 0.05:
					a.heal = float(a.heal) + 0.002
					g.combat.heal(g.max_hp * 0.002, "终结技", "mizuki")
			if t >= float(a.trail_t) and not a.has("jl"):   # 扫过的残影（水母群不画）
				a.trail_t = t + 0.03
				if a.has("mz_vs"):
					u.shape({"kind": "sector", "c": c, "r": R, "a": ang - 0.12, "half": 0.12, "col": Color(0.03, 0.04, 0.1), "fill": 0.22, "life": 0.35, "layer": "back"})
					a["mz_n"] = int(a.get("mz_n", 0)) + 1
					FC.mz_trail(u, a, c + Vector2.from_angle(ang) * R, ang, int(a.mz_n))
				else:
					u.shape({"kind": "sector", "c": c, "r": R, "a": ang - 0.12, "half": 0.12, "col": col, "fill": 0.18, "life": 0.3})
					u.shape({"kind": "line", "a": c + Vector2.from_angle(ang) * R * 0.95, "b": c + Vector2.from_angle(ang - 0.08) * R, "w": 6.0, "col": col.lerp(Color.WHITE, 0.6), "life": 0.2})
		_mz_pose(a, ang, reach)
		if a.has("tsegs"):
			_mz_tent_pose(u, a, a._ctrl, a._tip)
		for s in a.fx:
			_hold(s)
		return false
	if not a.grab:
		a.grab = true
		var v2: bool = a.has("mz_vs")
		if v2:
			FC.mz_retract(u, a)   # 先把大触手段从 a.fx 摘出来淡出（不被 _fade 直接收掉）
		_fade(u, a, 0.3)
		var jelly: bool = a.has("jl")
		if jelly:
			a["hf"] = true   # 冲击帧：水母一起炸开（用户 10-31）
			u.act["hf"] = true
			FC.mz_jelly_burst(u, a, c, t)
		elif not v2:
			u.strip("fx_mizuki_tentacle_mass", a.base, {"sc": 1.6, "o": Vector2(96, 90)})
		# 小触手：从扫过区域与他身边 300 内，抓生命最低的漏网（每根 20%，束缚 1.5 秒）
		var cand: Array = []
		for e in u.in_circle(c, R):
			if e.elite or e.boss or e.get("part", false):
				continue   # 只抓小怪漏网（10-31 精英份额上调到 60–80% 后，横扫后血比最低的精英总被抓、多吃一份超到 89%）
			var off2: Vector2 = e.pos - c
			var rel2: float = fposmod(off2.angle() - a0, TAU)
			if rel2 <= span + 0.05 or off2.length() <= 300.0:
				cand.append(e)
		cand.sort_custom(func(x, y): return float(x.hp) / maxf(1.0, float(x.maxhp)) < float(y.hp) / maxf(1.0, float(y.maxhp)) if not is_equal_approx(float(x.hp) / maxf(1.0, float(x.maxhp)), float(y.hp) / maxf(1.0, float(y.maxhp))) else int(x.id) < int(y.id))
		var ng: int = mini(int(a.n_grab), cand.size())
		for i in ng:
			var e: Dictionary = cand[i]
			if jelly:
				FC.mz_jelly_hit(u, a, e.pos, t)
			elif v2:
				FC.mz_small(u, a, e.pos + Vector2(0, 8), i, 1.0, 0.03 * float(i))
			else:
				u.strip("fx_mizuki_tentacle", e.pos + Vector2(0, 8), {"sc": 1.7, "o": Vector2(24, 108), "delay": 0.03 * float(i)})
			if MZP.on() and jelly:
				MZP.ev(u, "bind", {"e": e, "life": 1.2})   # 转平面：像素触手圈（同 S2 缠绕）
			else:
				u.strip("fx_mizuki_bind_ring", e.pos, {"sc": 2.2, "loop": true, "life": 1.2})
			_hit(u, a, o, e, Bal.v("ult/mz_grab_frac", 0.2), {"src": "小触手", "stun": 1.5})
			if not e.dead:
				a.bound.append(e)
		for i in (0 if jelly else 8):   # 他身边钻出的小触手（画面；水母群不画）
			var p: Vector2 = c + Vector2.from_angle(TAU * float(i) / 8.0 + 0.2) * 300.0 * (0.55 + 0.45 * float(i % 2))
			if v2:   # 位置按哈希错开角度 / 距离（预审：均分一圈像一串贴纸）
				var hq: float = PF.h(float(a.mz_vs) + i * 3.3)
				p = c + Vector2.from_angle(TAU * float(i) / 8.0 + 0.2 + (hq - 0.5) * 0.6) * 300.0 * (0.45 + 0.55 * PF.h(float(a.mz_vs) + i * 5.9))
				FC.mz_small(u, a, p + Vector2(0, 8), 20 + i, 0.6 + 0.35 * hq, 0.02 * float(i) + 0.05 * hq)
			else:
				u.strip("fx_mizuki_tentacle", p + Vector2(0, 8), {"sc": 1.2, "o": Vector2(24, 108), "delay": 0.02 * float(i)})
		if not v2 and not jelly:
			_ring(u, c, 300.0, 40.0, col.lerp(Color.WHITE, 0.4), 0.35, 5.0)
		a["grab_t"] = t
	if a.attach and t < float(a.grab_t) + 0.5:   # 病理性依恋：被束缚的敌人拖到水月身边
		for e in a.bound:
			if not e.dead and not e.boss:
				var tp: Vector2 = o.pos + (e.pos - o.pos).normalized() * 70.0
				g.enemies_sys.nudge(e, (tp - e.pos) * 0.2)
	return t >= float(a.grab_t) + (0.5 if a.attach else 0.1)

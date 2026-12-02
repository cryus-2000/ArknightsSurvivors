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
	var jelly: bool = mz_jelly(u)   # 水母群（ult/mz_jelly，用户 10-30 粗稿）：大触手 / 钻洞 / 小触手都不画
	var v2: bool = mz_v2(u) and not jelly   # 钻洞 / 小触手 v2：pixgen 小触手 + 地块隆起（ult/mz_grab_v2；大触手是上面的 ult/mz_fx_v2）
	if not v2 and not jelly:
		# 破土：身后地面炸开
		u.strip("fx_rock_burst", base, {"sc": 2.6})
		_ring(u, base, 110.0, 20.0, col.lerp(Color.WHITE, 0.3), 0.35, 8.0)
		u.shape({"kind": "circle", "c": base, "r": 70.0, "col": Color(0.08, 0.04, 0.12), "fill": 0.8, "life": 1.2})
	var a := {"d": d, "c": o.pos, "base": base, "R": R, "a0": d.angle() - half, "span": half * 2.0, "T0": Bal.v("ult/mz_rise", 0.15),
		"T": Bal.v("ult/mz_sweep", 0.5), "seg": {}, "kills": 0, "grab": false, "n_grab": 9 if rt == "awaken" else int(Bal.v("ult/mz_grab_n", 6.0)),
		"attach": rt == "bind", "bound": [], "trail_t": 0.0, "fx": [], "chain": [], "no_ring": true, "heal": 0.0}
	if v2:
		mz_start(u, a, base)
	if jelly:
		mz_jelly_start(u, a, o.pos, float(a.a0), float(a.span), R)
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
		mz_jelly_step(u, a, t)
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
					mz_jelly_hit(u, a, ep, t)
				if e.dead and float(a.heal) < 0.05:
					a.heal = float(a.heal) + 0.002
					g.combat.heal(g.max_hp * 0.002, "终结技", "mizuki")
			if t >= float(a.trail_t) and not a.has("jl"):   # 扫过的残影（水母群不画）
				a.trail_t = t + 0.03
				if a.has("mz_vs"):
					u.shape({"kind": "sector", "c": c, "r": R, "a": ang - 0.12, "half": 0.12, "col": Color(0.03, 0.04, 0.1), "fill": 0.22, "life": 0.35, "layer": "back"})
					a["mz_n"] = int(a.get("mz_n", 0)) + 1
					mz_trail(u, a, c + Vector2.from_angle(ang) * R, ang, int(a.mz_n))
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
			mz_retract(u, a)   # 先把大触手段从 a.fx 摘出来淡出（不被 _fade 直接收掉）
		_fade(u, a, 0.3)
		var jelly: bool = a.has("jl")
		if jelly:
			a["hf"] = true   # 冲击帧：水母一起炸开（用户 10-31）
			u.act["hf"] = true
			mz_jelly_burst(u, a, c, t)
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
				mz_jelly_hit(u, a, e.pos, t)
			elif v2:
				mz_small(u, a, e.pos + Vector2(0, 8), i, 1.0, 0.03 * float(i))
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
				mz_small(u, a, p + Vector2(0, 8), 20 + i, 0.6 + 0.35 * hq, 0.02 * float(i) + 0.05 * hq)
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


# ---------------------------------------------------------------- docs/415：由 ult_fx_c.gd 挪来（只她用）
# ================================================================ 水月：钻洞痕 + 小触手（ult/mz_grab_v2；大触手整条贴图是 session-2 的 ult/mz_fx_v2，在 ult_moves_b 里）
## 破土：根部压暗 + 地块隆起 + 暗色颗粒帧条 + 青色短灯；扫动：扫过的扇区淡淡压暗 + 尖端甩水沫；扫完大触手 0.3 秒淡出缩回；
## 小触手 = 3 种 pixgen 小触手（按 vseed 挑、镜像、转角）从地里钻出（rev 从根往上长），脚下一个暗洞 + 颗粒。
const MZ_SMALL := ["fx_mz_small1", "fx_mz_small2", "fx_mz_small3"]


const MZ_CYAN := Color(0.44, 0.88, 0.93)


const MZ_INK := Color(0.12, 0.15, 0.3)


static func mz_v2(u) -> bool:
	return Bal.v("ult/mz_grab_v2", 1.0) > 0.0 and u.fx_ready(MZ_SMALL[0])


static func mz_start(u, a: Dictionary, base: Vector2) -> void:
	var vs: float = PF.vseed(u, base)
	a["mz_vs"] = vs
	u.shape({"kind": "circle", "c": base, "r": 80.0, "col": Color(0.02, 0.02, 0.05), "fill": 0.75, "life": 1.3, "layer": "back"})
	PF.heave(u, base, 70.0, vs, 0.0, Color(0.7, 0.72, 0.85), 60.0)
	PF.particles(u, base, 60, "ult_burst_s", [MZ_INK, Color(0.25, 0.3, 0.5)], 0.0, vs)
	u.light(base, 200.0, MZ_CYAN, 0.25)


## 扫动中（每 0.03 秒）：尖端甩水沫 + 尖端短灯
static func mz_trail(u, a: Dictionary, tip: Vector2, ang: float, n: int) -> void:
	var tg: Vector2 = Vector2.from_angle(ang + PI / 2.0)
	u.grain("water", tip, tg, MZ_CYAN, 5)
	if n % 5 == 0:
		PF.particles(u, tip, 30, "ult_burst_s", [MZ_INK, Color(0.3, 0.5, 0.6)], 0.0, float(a.mz_vs) + n)


## 扫完：大触手缩回（沿原样淡出 0.3 秒）
static func mz_retract(u, a: Dictionary) -> void:
	for s in a.get("tsegs", []):
		a.fx.erase(s)
		s.max = float(s.age) + 0.3
		s["fade"] = 0.3
	PF.particles(u, a.base, 50, "ult_burst_s", [MZ_INK, Color(0.25, 0.3, 0.5)], 0.0, float(a.mz_vs) + 5.0)


## 一根小触手从 p 钻出：i = 序号（错开 + 挑变体）
static func mz_small(u, a: Dictionary, p: Vector2, i: int, sc: float, delay: float) -> void:
	var vs: float = float(a.mz_vs) + i * 7.0
	var name := PF.pick(u, MZ_SMALL, vs)
	if name == "":
		return
	var t: Texture2D = u._strip_tex(name)
	u.strip(name, p, {"ang": -PI / 2.0 + (PF.h(vs + 1.0) - 0.5) * 0.3, "o": Vector2(0.0, t.get_height() * 0.5), "sy": -1.0 if PF.h(vs + 2.0) < 0.5 else 1.0,
		"sc": sc * (0.9 + 0.2 * PF.h(vs + 3.0)), "rev": 0.12, "rev0": 0.1, "delay": delay, "life": 0.85, "fade": 0.3})
	u.shape({"kind": "circle", "c": p, "r": 22.0 * sc, "col": Color(0.02, 0.02, 0.05), "fill": 0.7, "life": 0.9, "delay": delay, "layer": "back"})
	PF.particles(u, p, 20, "ult_burst_s", [MZ_INK], delay, vs, 55.0 * sc)   # 根部土屑：小、暗（预审：每根一样的蓝色颗粒团）


# ================================================================ 水月 · 水母群（ult/mz_jelly，协调人 10-30 转用户「做个大概的给我看看」：粗稿）
## 半透明发光水母从地底缓缓升起、触手像丝带慢慢飘；横扫打到的敌人由最近的水母伸丝带触手贴上去，光沿触手一节节传过去；
## 到原来「小触手抓漏网」那一刻所有水母同步一闪爆开，然后慢慢飘散淡出。节奏慢、要美，和别人的大砸大爆反差。
## 判定 / 时序 / 伤害照旧（横扫扇区、抓漏网都还在原时刻），只是画法换掉：大触手、钻洞、小触手不画。
const MZ_JELLY := ["fx_mz_jelly1", "fx_mz_jelly2", "fx_mz_jelly3"]


const MZ_JN := 9


const MZ_RIB_N := 10   # 丝带段数


const MZ_RIB_MAX := 10


const MZ_GLOW := Color(0.55, 0.9, 0.95)


static func mz_jelly(u) -> bool:
	return Bal.v("ult/mz_jelly", 1.0) > 0.0 and u.fx_ready(MZ_JELLY[0])


static func mz_jelly_start(u, a: Dictionary, c: Vector2, a0: float, span: float, R: float) -> void:
	var px: bool = MZP.on()
	var vs: float = PF.vseed(u, c)
	a["jl"] = []
	a["jl_vs"] = vs
	a["jl_rib"] = []
	for i in MZ_JN:
		var hh: float = PF.h(vs + i * 4.7)
		var ang: float = a0 + span * (float(i) + 0.2 + 0.6 * hh) / MZ_JN
		var p: Vector2 = c + Vector2.from_angle(ang) * R * (0.3 + 0.55 * PF.h(vs + i * 9.1))
		var name := PF.pick(u, MZ_JELLY, vs + i * 1.3)
		var t: Texture2D = u._strip_tex(name)
		var sc: float = (105.0 + 45.0 * PF.h(vs + i * 2.2)) / (PF.tex_w(u, name) * t.get_height() / t.get_width())   # 按高度定大小（三种水母宽窄不一）
		var fs: float = -1.0 if PF.h(vs + i * 6.6) < 0.5 else 1.0
		var s: Dictionary
		if px:   # 转平面：水母由 ult_px_mz 画成海月水母；这里只留同样会被原逻辑更新的位置 / 缩放字典（不进 u.shapes）
			s = {"c": p + Vector2(0, 40), "sc": sc, "sx": fs, "sy": 1.0, "age": 0.0, "max": 4.0, "col": Color(1, 1, 1, 0.0)}
		else:
			s = u.strip(name, p + Vector2(0, 40), {"o": Vector2(t.get_width() * 0.5, t.get_height() * 0.22), "sc": sc, "sx": fs, "life": 4.0, "col": Color(1, 1, 1, 0.0)})
		a.jl.append({"s": s, "p": p, "ph": hh * TAU, "d0": 0.04 * i + 0.1 * hh, "fs": fs, "sc": sc, "rb": (105.0 + 45.0 * PF.h(vs + i * 2.2)) / 4.5})   # rb：海月水母伞半宽（美术像素），按原贴图高度换算
		u.shape({"kind": "circle", "c": p + Vector2(0, 30), "r": 26.0, "col": FC.NOCOL if px else Color(0.02, 0.04, 0.08), "fill": 0.45, "life": 0.8, "delay": 0.04 * i, "layer": "back"})   # 冒出的地面暗斑（出声 rise）
		PF.particles(u, p + Vector2(0, 30), 20, "ult_burst_s", [MZ_INK], 0.04 * i, vs + i, 50.0)
	# 用户 10-31：不贴触手、不收拢；到原「抓漏网」时刻全部水母在各自位置一起炸开（顿帧 + 冲击帧）
	a["jl_c1"] = float(a.T0) + float(a.T) + 0.12
	a["jl_dim"] = {"kind": "circle", "c": c, "r": 2600.0, "col": Color(0.0, 0.01, 0.03), "fill": 0.0, "hold": true, "life": 9.0}   # 压缩时全屏渐暗（蓄力反差）
	u.shape(a.jl_dim)
	if px:
		MZP.ev(u, "start", {"a": a})
		return
	for j in a.jl:   # 水母画在压暗层上面
		u.shapes.erase(j.s)
		u.shapes.append(j.s)


## 每帧：水母缓升 + 上下漂 + 伞盖一张一缩；炸开前 0.45 秒各自压缩、全屏渐暗
static func mz_jelly_step(u, a: Dictionary, t: float) -> void:
	var bt: float = float(a.get("jl_burst", -1.0))
	if a.has("jl_dim") and bt < 0.0:
		var kd: float = clampf((t - (float(a.jl_c1) - 0.45)) / 0.45, 0.0, 1.0)
		a.jl_dim.fill = 0.5 * kd * kd
		a.jl_dim.age = 0.0
	for j in a.jl:
		var s: Dictionary = j.s
		if s.age >= s.max or bt >= 0.0:
			continue
		var k: float = clampf((t - float(j.d0)) / 0.55, 0.0, 1.0)
		var ke: float = 1.0 - (1.0 - k) * (1.0 - k)
		var ph: float = float(j.ph)
		var kp: float = clampf((t - (float(a.jl_c1) - 0.45)) / 0.45, 0.0, 1.0)   # 炸开前 0.32 秒各自往里压缩（用户 10-31「参考上一稿的压缩爆炸」）
		var kq: float = kp * kp
		s.c = Vector2(j.p) + Vector2(0, 40.0 * (1.0 - ke) + 5.0 * sin(t * 2.2 + ph))
		var pulse: float = sin(t * (5.0 + 20.0 * kp) + ph)
		s.sc = float(j.sc) * lerpf(1.0, 0.4, kq)
		s.sy = 1.0 + 0.08 * pulse
		s.sx = float(j.fs) * (1.0 - 0.05 * pulse)
		var b: float = 1.0 + 0.5 * kq
		s.col = Color(b, b, b, 0.78 * ke)
		if kp > 0.0:
			if not j.has("core"):
				j["core"] = {"kind": "circle", "c": s.c, "r": 4.0, "col": Color(0.6, 0.86, 0.9), "fill": 0.0, "hold": true, "life": 2.0}
				j["ring"] = {"kind": "ring", "c": s.c, "r": 90.0, "w": 4.0, "col": Color(0.2, 0.42, 0.52, 0.0), "hold": true, "life": 2.0}
				u.shape(j.core)
				u.shape(j.ring)
			j.core.c = s.c
			j.core.r = lerpf(4.0, 18.0, kq)
			j.core.fill = 0.85 * kp
			j.ring.c = s.c
			j.ring.r = lerpf(95.0, 18.0, kp)
			j.ring.col = Color(0.22, 0.45, 0.55, 0.7 * kp)
			if MZP.on():   # 转平面：收拢的芯 / 环由 ult_px_mz 画（像素断续细环 + 光点吸入）；原图形留着出声（compress），不画
				j.core.fill = 0.0
				j.ring.col = FC.NOCOL
				continue
			if int(t * 60.0) % 4 == int(ph) % 4:
				var hq: float = PF.h(ph + t * 9.0)
				u.grain("mote_in", s.c + Vector2.from_angle(hq * TAU) * 70.0, Vector2.from_angle(hq * TAU + PI), MZ_GLOW, 1)
		if int(t * 60.0) % 9 == int(ph * 3.0) % 9 and not MZP.on():
			u.grain("mote_up", s.c, Vector2.UP, MZ_GLOW, 1)


static func _mz_rib_pose(u, a: Dictionary, r: Dictionary, t: float) -> void:
	var j: Dictionary = r.j
	var p0: Vector2 = Vector2(j.s.c) + Vector2(0, 26)
	var p1: Vector2 = r.e
	var nrm: Vector2 = (p1 - p0).orthogonal().normalized()
	var ph: float = float(j.ph)
	var mid: Vector2 = p0.lerp(p1, 0.5) + nrm * (36.0 * sin(t * 3.0 + ph) + 20.0)
	var age: float = t - float(r.t0)
	var reveal: float = clampf(age / 0.15, 0.0, 1.0) * MZ_RIB_N
	var pk: float = (age - 0.12) / 0.3 * MZ_RIB_N   # 光传到哪一节
	var q0: Vector2 = p0
	for i in MZ_RIB_N:
		var kk: float = float(i + 1) / MZ_RIB_N
		var wob: Vector2 = nrm * 6.0 * sin(t * 6.0 + i * 0.9 + ph) * kk
		var q1: Vector2 = p0.lerp(mid, kk).lerp(mid.lerp(p1, kk), kk) + wob
		var sg: Dictionary = r.segs[i]
		sg.a = q0
		sg.b = q1
		var lit: float = clampf(1.0 - absf(float(i) - pk) / 1.6, 0.0, 1.0)
		var al: float = 0.0 if float(i) >= reveal else 0.5 + 0.45 * lit
		sg.col = Color(0.35 + 0.5 * lit, 0.62 + 0.26 * lit, 0.8 + 0.08 * lit, al)
		sg.w = 2.0 + 2.0 * lit
		q0 = q1
	if pk >= MZ_RIB_N and not r.has("pop"):
		r["pop"] = true
		PF.particles(u, p1, 30, "ult_burst_s", [Color(0.36, 0.6, 0.66), Color(0.5, 0.42, 0.7)], 0.0, float(a.jl_vs) + float(r.t0) * 31.0, 70.0)


## 横扫打到一个敌人（画面）：最近的水母伸一根丝带触手过去
static func mz_jelly_hit(u, a: Dictionary, p: Vector2, t: float) -> void:
	if Bal.v("ult/mz_jelly_rib", 0.0) <= 0.0:   # 用户 10-31：不再贴触手（缺省关）
		return
	if a.jl_rib.size() >= MZ_RIB_MAX:
		return
	var best: Dictionary = a.jl[0]
	var bd: float = INF
	for j in a.jl:
		var dd: float = Vector2(j.p).distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = j
	var segs: Array = []
	for i in MZ_RIB_N:
		var sg := {"kind": "line", "a": p, "b": p, "w": 2.0, "col": Color(0.4, 0.7, 0.85, 0.0), "life": 1.1}
		u.shape(sg)
		segs.append(sg)
	var r := {"j": best, "e": p, "t0": t, "segs": segs}
	a.jl_rib.append(r)
	_mz_rib_pose(u, a, r, t)


## 抓漏网那一刻：所有水母在各自位置同时炸开（用户 10-31「水母一起炸开」）——伞盖一鼓进冲击帧剪影 → 每只一团青紫粒子爆 + 碎环 + 水沫，
## 中心大灯；顿帧 / 冲击帧由框架 impact 给（调用方先把 hf 打开、横扫标 pre，冲击落在这一下）
static func mz_jelly_burst(u, a: Dictionary, c: Vector2, t: float) -> void:
	var px: bool = MZP.on()   # 转平面（docs/261 §8）：粒子云体量照旧、换本人配色；爆闪 / 碎环由 ult_px_mz 画像素版；出声的图形透明保留；水雾（烟）不要
	var cA: Color = MZP.CY if px else Color(0.38, 0.62, 0.68)
	var cB: Color = MZP.AC if px else Color(0.48, 0.4, 0.7)
	var fx_end: Dictionary = {"life": MZP.END_T, "fade": MZP.FADE_T, "fade_q": true} if px else {}   # 11-06 用户「末尾那个要不要加个渐变消失」：粒子云不再一齐消失
	a["jl_burst"] = t
	var vs: float = float(a.jl_vs) + 77.0
	var R: float = float(a.R)
	var sum := Vector2.ZERO
	for i in a.jl.size():
		var j: Dictionary = a.jl[i]
		var s: Dictionary = j.s
		var p: Vector2 = s.c
		sum += p
		s["hf"] = true   # 冲击帧剪影里是一群水母
		s["sc1"] = float(s.sc) * 1.45
		s["scd"] = float(s.age) + 0.06
		s.col = Color(1.3, 1.35, 1.4, 0.9)
		s.max = float(s.age) + 0.1
		s["fade"] = 0.05
		if j.has("core"):
			j.core.max = 0.0
			j.ring.max = 0.0
		var hh: float = PF.h(vs + i * 3.1)
		u.shape({"kind": "circle", "c": p, "r": 34.0, "col": FC.NOCOL if px else Color(0.7, 0.88, 0.9), "fill": 0.85, "life": 0.07})   # 每只的爆闪（≤ 0.9；出声 pop）
		PF.particles(u, p, 600, "ult_burst", [cA, cB], 0.0, vs + i, 190.0 + 90.0 * hh, fx_end)
		PF.particles(u, p, 40, "ult_burst_s", [MZP.CYL if px else Color(0.55, 0.85, 0.9)], 0.0, vs + i * 7.0, 70.0, fx_end)
		if not px:
			PF.ring(u, FC.LU_RINGS, p, 10.0, 130.0 + 60.0 * hh, 0.22, 0.5, {"seed": vs + i * 2.0, "layer": "front", "col": Color(0.55, 0.9, 0.95, 0.8), "col1": Color(0.3, 0.28, 0.6, 0.5), "cold": 0.3, "fade": 0.25})
		u.grain("water", p, Vector2.from_angle(hh * TAU), Color(0.55, 0.85, 0.9), 8)
		u.light(p, 110.0, Color(0.3, 0.55, 0.62), 0.25)
		PF.particles(u, p, 30, "ult_ember", [MZP.C8[5] if px else Color(0.4, 0.66, 0.7)], 0.15 + 0.03 * (i % 3), vs + i * 5.0, 60.0, fx_end)
	var ctr: Vector2 = sum / maxf(1.0, float(a.jl.size()))
	if a.has("jl_dim"):   # 压暗一下撤掉：暗 → 亮的反差就是冲击
		a.jl_dim.max = 0.0
	u.g.vfx.stop(Bal.v("ult/mz_burst_stop", 0.16), "ult", true)
	for i in (0 if px else a.jl.size()):   # 每只一圈碎裂冲击环（外扩先快后慢）+ 逐帧水雾往外翻（转平面：像素细环由 ult_px_mz 画，水雾不要）
		var p2: Vector2 = Vector2(a.jl[i].s.c)
		var hh2: float = PF.h(vs + i * 5.7)
		u.shape({"kind": "ring", "c": p2, "r": 150.0 + 60.0 * hh2, "r1": 20.0, "w": 6.0, "col": Color(0.55, 0.85, 0.92, 0.85), "life": 0.4, "frag": true})
		PF.dust(u, p2, 130.0 + 60.0 * hh2, 0.02, vs + i * 3.0, Vector2.from_angle(hh2 * TAU) * 40.0, Color(0.42, 0.6, 0.66))
	u.shape({"kind": "ring", "c": ctr, "r": R * 1.05, "r1": 60.0, "w": 10.0, "col": FC.NOCOL if px else Color(0.45, 0.75, 0.85, 0.8), "life": 0.55, "frag": true})   # 群心大冲击波（出声 burst）
	if px:
		u.light(ctr, R * 0.6, Color(0.22, 0.42, 0.48), MZP.END_T)   # 照地光跟粒子云一起慢慢减弱（同长）
		MZP.ev(u, "burst", {"c": ctr, "hits": a.get("mz_hits", [])})
	u.light(ctr, R * 1.1, Color(0.3, 0.55, 0.62), 0.4)
	u.shake(3.0, 0.15)

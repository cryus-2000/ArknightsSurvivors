## docs/415 第 5 步：gladiia 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const GLP = preload("res://scripts/run/ult_px_gl.gd")   # 歌蕾蒂娅终结技转平面叠加层（docs/263 §9：配色对齐 + 爆开那一下加强；只画）   # docs/415：只有她用，跟着这个文件读


# ================================================================ 歌蕾蒂娅（§4.7）：海渊漩涡把半径 560 的敌人拖向中心 → 收拢一砸 → 停住 → 潮水从中心爆开
## 10-30 用户「顿挫感不够」返工：三拍节奏——
##   ① 旋转收拢 ult/gl_spin（0.65 秒，越转越快，伤害全标 pre）；
##   ② 收拢到中心那一刻 = 冲击帧（这次终结技第一下真正掉血：ult/gl_crush 30%）+ 轻震，之后 ult/gl_hold（0.2 秒）一瞬静止：漩涡停转、整团收成中心一个亮点，敌人钉在原地；
##   ③ 爆开：剩下的 52% + 加大的击飞（小怪 ult/gl_kb 520、精英 260），水柱 / 水环向四周放射。
## 瞬发型时长上限 1.2 秒（含瞄准慢放 0.125）：0.65 + 0.2 = 0.85 秒处最后一下伤害
static func _gl_start(u, o, c: Vector2) -> Dictionary:
	var rt := _route(o)
	var gp: Dictionary = GLP.pal(u, o)   # 配色（转平面开时对齐深海蓝定稿，docs/263 §9）
	var col: Color = gp.col
	var R: float = aim_r("gladiia")
	var DR: float = Bal.v("ult/gl_drag_r", 520.0) + (60.0 if rt == "brute" else 0.0)   # 10-30 对齐表 560 → 520（屏内小怪 55.6% → 约 50%）；怒海仍比缺省大 60（原 620 对 560）
	var pulled: Array = []
	for e in u.in_circle(c, DR):
		if e.boss:
			continue
		var off: Vector2 = e.pos - c
		var d0: float = off.length()
		# 小怪拖到中心附近（按原距离留一圈，不叠成一点）；精英只拖 160（怒海：拉力更强 +25%）
		var dt0: float = maxf(36.0, d0 * 0.16 + 30.0) if not (e.elite or e.get("part", false)) else maxf(60.0, d0 - 160.0 * (1.25 if rt == "brute" else 1.0))
		pulled.append({"e": e, "d0": d0, "d1": minf(d0, dt0), "a0": off.angle(), "sw": 0.0})
	o.play_vis_anim("attack")
	var a := {"c": c, "R": R, "DR": DR, "T": Bal.v("ult/gl_spin", 0.65), "H": Bal.v("ult/gl_hold", 0.2), "pulled": pulled, "tick": 0, "rot": 0.0,
		"crushed": false, "burst": false, "cseg": {}, "arms": [], "shelter": rt == "shield", "ring_t": 0.0, "fx": [], "no_ring": true}
	_keep(u, a, {"kind": "circle", "c": c, "r": DR, "col": col.darkened(0.5), "fill": 0.16, "life": 3.0})
	_keep(u, a, {"kind": "ring", "c": c, "r": R, "w": 3.0, "col": col.lerp(Color.WHITE, 0.3), "life": 3.0})
	for j in 4:   # 四条旋臂，每条 10 节（外细内粗、越往里越亮）
		var arm: Array = []
		for i in 10:
			arm.append(_keep(u, a, {"kind": "line", "a": c, "b": c, "w": 3.0 + 0.9 * float(i), "col": col.lerp(Color.WHITE, 0.25 + 0.06 * float(i)), "life": 3.0}))
		a.arms.append(arm)
	if _gl_v2(u):   # 漩涡 v2：程序画的四条旋臂换成整张漩涡贴图，外层 + 内层（内圈转得更快）
		for arm in a.arms:
			for s in arm:
				u.shapes.erase(s)
		var rr: float = PF.tex_w(u, GL_VORTEX) * 0.5
		a["vo"] = u.strip(GL_VORTEX, c, {"layer": "back", "sc": DR / rr, "life": 3.0, "col": gp.vo})
		a["vi"] = u.strip(GL_VORTEX, c, {"layer": "back", "sc": DR * 0.5 / rr, "ang": 1.3, "life": 3.0, "col": gp.vi})
		a["vt"] = gp.vo   # 漩涡贴图的底色（凝聚变亮时按它乘）
		a["rr"] = rr
	var op: int = Bal.vi("ult/gl_open", 1)
	a["op"] = op
	var od: float = 0.12 if op > 0 else 0.0   # 开头动作先出手，龙卷晚一拍
	if op > 0:
		_gl_open(u, a, o, c, col)
	a.fx.append(u.strip("fx_gladiia_tornado_open", c, {"sc": 2.6, "o": Vector2(64, 118), "delay": od}))
	a.fx.append(u.strip("fx_gladiia_tornado_loop", c, {"sc": 2.6, "o": Vector2(64, 118), "loop": true, "delay": 0.3 + od, "life": 2.0}))
	return a


## 开头动作（用户 11-01「格雷蒂娅终结技开头的动作是不是可以改一下」→ 选方案 A，ult/gl_open；0 = 原版：原地一挥、漩涡整张直接出现）。
## 「掷枪落涡」：她朝落点掷出长枪（白芯青光的枪影 0.1 秒飞到）→ 枪扎进地面、一帧爆亮 + 细裂缝 + 水花和水雾炸开 → 漩涡从枪尖处淡入转起来。
## （落选的方案 B「旋枪卷潮」已删，见 docs/199 §7.18）
## 只有画面：判定 / 时序 / 伤害不变（漩涡淡入在 _gl_step 里乘 alpha / 缩放）
static func _gl_open(u, a: Dictionary, o, c: Vector2, col: Color) -> void:
	var vs: float = PF.vseed(u, c)
	var p0: Vector2 = o.pos + Vector2(0, -16)
	var d: Vector2 = (c - p0).normalized() if c.distance_to(p0) > 1.0 else Vector2.RIGHT
	var gp: Dictionary = GLP.pal(u, o)
	var foam: Color = gp.foam
	var deep: Color = col.darkened(0.35)
	o.face_to(d.angle())
	# 掷枪：枪影一道飞到落点，扎地后枪身留 0.5 秒
	u.shape({"kind": "blade", "a": p0, "b": c, "w": 5.0, "col": foam, "glow": col, "grow": 0.1, "life": 0.17, "fo": 0.07})
	u.shape({"kind": "blade", "a": c - d * 80.0 + Vector2(0, -30), "b": c + d * 6.0, "w": 4.0, "col": foam, "glow": deep, "life": 0.55, "fo": 0.3, "delay": 0.1})
	u.shape({"kind": "ring", "c": c, "r": 24.0, "r1": a.DR * 0.55, "w": 5.0, "col": Color(foam.r, foam.g, foam.b, 0.7), "life": 0.24, "delay": 0.1})   # 扎地那一下的水圈（缺省碎环）
	PF.particles(u, c, 160, "ult_burst_s", [foam, col, deep], 0.1, vs, 110.0)
	PF.dust(u, c, 180.0, 0.1, vs, Vector2.ZERO, Color(0.42, 0.58, 0.66) if not gp.px else Color(0.29, 0.4, 0.58))
	u.light(c, 160.0, col, 0.3)
	u.shape({"kind": "circle", "c": c, "r": 46.0 if not gp.px else 22.0, "col": Color(0.8, 0.92, 0.95) if not gp.px else foam, "fill": 0.85, "life": 0.06, "delay": 0.1})   # 扎地一帧爆亮（≤ 0.9；转平面收小，不平涂大圆）
	var fa: Array = []
	var fl: Array = []
	for q in 4:   # 枪尖处崩出几道不规整的细裂缝（角度 / 长短按哈希错开）
		fa.append(PF.h(vs + q * 1.7) * TAU)
		fl.append(70.0 + 90.0 * PF.h(vs + q * 3.3))
	PF.cracks(u, ["fx_sg_fork1", "fx_sg_fork2", "fx_sg_fork3", "fx_sg_fork4"], c, fa, fl, {"seed": vs, "r0": 8.0, "rev": 0.08, "rev0": 0.0, "delay": 0.1, "life": 1.0, "fade": 0.5,
		"small": 0.45, "big": 0.6, "col": foam, "col1": Color(0.12, 0.2, 0.26, 0.85) if not gp.px else Color(0.07, 0.12, 0.2, 0.85), "cold": 0.15})


static func _gl_step(u, a: Dictionary, o, dt: float) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var DR: float = a.DR
	var T: float = a.T
	var H: float = a.H
	var gp: Dictionary = GLP.pal(u, o)
	var col: Color = gp.col
	var er: float = R * (1.0 - _edge_w())
	if not a.crushed:
		var k: float = clampf(t / T, 0.0, 1.0)
		var w: float = lerpf(2.5, 13.0, k * k)   # 越转越快
		a.rot = float(a.rot) + w * dt
		# 拖拽：半径按 ease 收拢，同时绕中心转（越靠里转得越快）
		var ke: float = 1.0 - (1.0 - k) * (1.0 - k)
		for p in a.pulled:
			var e: Dictionary = p.e
			if e.dead:
				continue
			var dd: float = lerpf(float(p.d0), float(p.d1), ke)
			p.sw = float(p.sw) + w * dt * clampf(1.2 - dd / DR, 0.25, 1.0) * (0.35 if e.elite else 1.0)
			u.g.enemies_sys.nudge(e, c + Vector2.from_angle(float(p.a0) + float(p.sw)) * dd - e.pos)
		var shrink: float = lerpf(1.0, 0.55, k * k)   # 旋臂跟着往里收
		for j in a.arms.size():
			var arm: Array = a.arms[j]
			for i in arm.size():
				var r0: float = DR * shrink * (1.0 - float(i) / 10.0)
				var r1: float = DR * shrink * (1.0 - float(i + 1) / 10.0)
				var base: float = float(a.rot) + TAU * float(j) / 4.0
				arm[i].a = c + Vector2.from_angle(base + 0.36 * float(i)) * maxf(20.0, r0)
				arm[i].b = c + Vector2.from_angle(base + 0.36 * float(i + 1)) * maxf(20.0, r1)
		for s in a.fx:
			_hold(s)
		if a.has("vo"):   # 凝聚：越转越快、整团往中心收到 0.2，越收越亮越实；内层再快 0.8 倍
			var kc: float = k * k * (3.0 - 2.0 * k)
			var sk: float = lerpf(1.0, 0.2, kc)
			a.vo.ang = -float(a.rot)
			a.vo.sc = DR * sk / float(a.rr)
			var vt: Color = a.get("vt", Color(1, 1, 1, 0.55))
			a.vo.col = Color(vt.r * (1.0 + 0.4 * kc), vt.g * (1.0 + 0.4 * kc), vt.b * (1.0 + 0.4 * kc), lerpf(0.55, 0.95, kc))
			a.vi.ang = 1.3 - float(a.rot) * 1.8
			a.vi.sc = DR * 0.5 * sk / float(a.rr)
			a.vi.col = Color(1.1 + 0.5 * kc, 1.15 + 0.5 * kc, 1.15 + 0.5 * kc, lerpf(0.7, 1.0, kc))
			if int(a.get("op", 0)) > 0 and t < 0.3:   # 开头动作：漩涡等枪扎地才淡入
				var ko: float = smoothstep(0.08, 0.28, t)
				for key in ["vo", "vi"]:
					var cc: Color = a[key].col
					cc.a *= ko
					a[key].col = cc
			if int(t * 60.0) % 3 == 0:   # 外圈的水沫往里吸
				var dq := Vector2.from_angle(float(a.rot) * 1.7 + t * 9.0)
				u.grain("mote_in", c + dq * DR * 0.9, -dq, gp.mote, 3)
		var foam: Color = col.lerp(Color.WHITE, 0.45)
		for j in a.arms.size():   # 旋臂上甩出的水沫（沿切向）+ 中心越转越亮
			var arm2: Array = a.arms[j]
			var sg: Dictionary = arm2[(int(t * 60.0) + j * 3) % arm2.size()]
			u.grain("water", sg.b, (sg.b - sg.a).normalized(), foam, 2)
		if int(t * 60.0) % 8 == 0:
			u.light(c, lerpf(120.0, 300.0, k), col, 0.14)
		if t >= float(a.ring_t):   # 向内收的水环
			a.ring_t = t + 0.13
			_ring(u, c, 40.0, DR, col.lerp(Color.WHITE, 0.45), 0.26, 4.0)
			u.shape({"kind": "dots", "c": c, "r": DR * 0.9, "n": 18, "col": col.lerp(Color.WHITE, 0.6), "life": 0.26})
		# 旋转期：分 ult/gl_ticks 跳，合计 ult/gl_spin_frac（18%），全是铺垫（pre），冲击帧留给收拢那一下
		var nt: int = int(Bal.v("ult/gl_ticks", 5.0))
		while int(a.tick) < nt and t >= T * float(int(a.tick) + 1) / float(nt + 1):
			a.tick = int(a.tick) + 1
			for e in u.in_circle(c, R):
				_hit(u, a, o, e, Bal.v("ult/gl_spin_frac", 0.18) / float(nt), {"src": "漩涡", "pre": true, "edge": e.pos.distance_to(c) > er})
		if t >= T:
			# ② 收拢一砸：冲击帧（第一下非 pre 的掉血）+ 轻震；漩涡停转，整团收成中心一个亮点
			a.crushed = true
			_fade(u, a, 0.08)
			for e in u.in_circle(c, R):
				a.cseg[int(e.id)] = true
				_hit(u, a, o, e, Bal.v("ult/gl_crush", 0.3), {"src": "收拢", "edge": e.pos.distance_to(c) > er, "stun": H + 0.1, "pre": true})   # pre：冲击帧（顿帧 + 慢放）留给爆开那一刻（用户 10-30）
			u.shake(Bal.v("ult/gl_shake", 7.0), 0.3)
			_ring(u, c, 30.0, 220.0, col.lerp(Color.WHITE, 0.5), 0.12, 10.0)
			u.light(c, 260.0, col, H + 0.1)
			for i in 10:   # 收进来的最后一圈水沫
				var dq := Vector2.from_angle(float(i) * TAU / 10.0)
				u.grain("water", c + dq * 150.0, -dq, col.lerp(Color.WHITE, 0.5), 3)
			a["pt"] = _keep(u, a, {"kind": "circle", "c": c, "r": 30.0, "col": col.lerp(Color.WHITE, 0.6), "fill": 0.95, "life": H + 0.3})
			a["pg"] = _keep(u, a, {"kind": "circle", "c": c, "r": 70.0, "col": col.lerp(Color.WHITE, 0.5), "fill": 0.55 if not gp.px else 0.3, "life": H + 0.3})
			a["pk"] = 0.5 if gp.px else 1.0   # 转平面：白光团收到一半
			a["pr"] = _keep(u, a, {"kind": "ring", "c": c, "r": 120.0, "w": 4.0, "col": col.lerp(Color.WHITE, 0.6), "life": H + 0.3})
			o.play_vis_anim("attack")
		return false
	if not a.burst:
		# 一瞬静止：亮点往里收、越收越亮；敌人钉在原地（收拢那下给了 stun）
		var kh: float = clampf((t - T) / maxf(0.01, H), 0.0, 1.0)
		if a.has("vo"):   # 凝住：整团再收一点、越来越亮（爆开前一拍）
			a.vo.sc = DR * lerpf(0.2, 0.14, kh) / float(a.rr)
			a.vi.sc = DR * 0.5 * lerpf(0.2, 0.14, kh) / float(a.rr)
			a.vo.col = Color(1.4 + 0.3 * kh, 1.4 + 0.3 * kh, 1.4 + 0.3 * kh, 1.0)
		var pk: float = float(a.get("pk", 1.0))
		a.pt.r = lerpf(30.0, 12.0, kh) * pk
		a.pg.r = lerpf(70.0, 26.0, kh) * pk
		a.pr.r = lerpf(120.0, 30.0, kh)
		for s in [a.pt, a.pg, a.pr]:
			s.age = 0.0
		if t < T + H:
			return false
		# ③ 爆开：剩下的份额 + 加大的击飞，水柱 / 水环放射
		a.burst = true
		_fade(u, a, 0.05)
		if a.has("vo"):   # 凝住的漩涡被潮水冲开：从当前大小放大淡出 + 更华丽的爆开（用户 10-30）
			for key in ["vo", "vi"]:
				var s: Dictionary = a[key]
				u.shapes.erase(s)
				u.strip(GL_VORTEX, c, {"layer": "back", "sc": float(s.sc), "sc1": float(s.sc) * 1.6, "scd": 0.25, "ang": float(s.ang), "life": 0.3, "fade": 0.3, "col": s.col})
			var n0: int = u.shapes.size()
			_gl_burst_v2(u, c, R, col, gp)
			if Bal.v("ult/gl_fx_v3", 1.0) > 0.0:   # 打击感（10-31）：炸开那一下冲击帧，水花粒子进剪影（水招不加烟尘）
				PF.hf_since(u, n0)
				PF.hf_on(u, a)
		var bf: float = maxf(0.0, Bal.v("ult/gl_burst", 0.52))
		var kb: float = Bal.v("ult/gl_kb", 520.0)
		for e in u.in_circle(c, R):
			var off: Vector2 = e.pos - c
			var dv: Vector2 = off.normalized() if off.length() > 1.0 else Vector2.from_angle(float(int(e.id)) * GA)
			var fr: float = bf + (0.0 if a.cseg.has(int(e.id)) else Bal.v("ult/gl_crush", 0.3))   # 收拢那下没罩到的（后进圈）这下补上
			_hit(u, a, o, e, fr, {"src": "潮涌", "edge": off.length() > er, "kb": _kb_for(e, dv, kb, kb * 0.5)})
		if gp.px:   # 转平面：最大那一下的叠加层（慢动作 / 亮核 / 冲击环 / 贴地水爆 / 崩解 / 满亮灯 / 轻震 3px，docs/263 §9）
			GLP.of(u.g).ev(u, "burst", {"c": c, "R": R, "es": u.in_circle(c, R), "el": int(o.elite)})
		else:
			u.shake(5.0, 0.3)
		var v2: bool = a.has("vo")   # v2：不画卡通水花 / 浪涌帧条和整片淡圆，交给 2 px 水色颗粒（用户 10-30「对齐 Noita 精细像素粒子风」）
		u.strip("fx_gladiia_tornado_close", c, {"sc": 2.6, "o": Vector2(64, 118)})
		if not v2:
			u.strip("fx_skadi_surge", c, {"sc": 5.2})
			u.shape({"kind": "circle", "c": c, "r": R, "col": col.lerp(Color.WHITE, 0.3), "fill": 0.28, "life": 0.28})
		if not gp.px:   # 转平面：中心白光团换成叠加层的小亮核
			u.shape({"kind": "circle", "c": c, "r": 90.0, "col": col.lerp(Color.WHITE, 0.6), "fill": 0.95, "life": 0.1})
		_ring(u, c, R, 40.0, col.lerp(Color.WHITE, 0.5), 0.45, 18.0)
		if not gp.px:
			u.light(c, R, col, 0.45)
		u.debris(c, col, 3)
		_ring(u, c, R * 0.85, 30.0, col.lerp(Color.WHITE, 0.5), 0.45, 10.0, 0.05)
		_ring(u, c, R * 0.6, 20.0, col.lerp(Color.WHITE, 0.3), 0.4, 6.0, 0.1)
		# 水柱：12 道放射的水刃往外冲 + 两圈水花
		var foam: Color = col.lerp(Color.WHITE, 0.7) if not gp.px else gp.foam
		for i in 12:
			var dv2 := Vector2.from_angle(float(i) * TAU / 12.0 + 0.13)
			if not v2:
				u.shape({"kind": "blade", "a": c + dv2 * 50.0, "b": c + dv2 * 230.0, "w": 14.0, "col": foam, "glow": col, "grow": 0.05, "life": 0.34, "v": dv2 * 820.0})
			for m in 3:   # 水柱沿线的水沫（颗粒拼出放射的水柱）
				u.grain("water", c + dv2 * R * (0.25 + 0.3 * float(m)), dv2, foam, 4)
			if i % 3 == 0:
				u.debris(c + dv2 * R * 0.6, col, 1)
		_spray(u, c, 16, 60.0, 1000.0, foam, 0.45)
		for i in (0 if v2 else 10):
			u.strip("fx_water_splash", c + Vector2.from_angle(float(i) * TAU / 10.0 + 0.3) * R * 0.62, {"sc": 1.8, "delay": 0.03 * float(i % 3)})
		for i in (0 if v2 else 8):
			u.strip("fx_water_splash", c + Vector2.from_angle(float(i) * TAU / 8.0) * R * 0.32, {"sc": 1.4, "delay": 0.02 * float(i % 2)})
		if a.shelter:   # 深海的庇护：队长获得 10% 最大生命的护盾（护盾层 API 只有格数，这里先折成回复 10%）
			u.g.combat.heal(u.g.max_hp * 0.1, "终结技", "gladiia")
		o.play_vis_anim("attack")
		return false
	return t >= T + H + 0.15


## ---------------- 歌蕾蒂娅 v2（ult/gl_fx_v2，缺省 1；0 = 程序画四条旋臂版。pixfx，docs/199 §7.8）
## pixgen 整张漩涡（fx_gl_vortex，中心暗）两层：外层按 a.rot 转、内层 1.8 倍更快，跟着收拢缩小；收拢一砸后停顿那一拍不再更新 = 凝住；
## 爆开时从当前大小放大淡出。拖拽 / 判定 / 时序不动
const GL_VORTEX := "fx_gl_vortex"


## 爆开：白芯三连闪 → 两波水色像素粒子（白沫 / 浅青 / 青 / 深青）迸开扩散 + 一圈 9 团水花爆 + 碎裂水环三道 + 大灯
static func _gl_burst_v2(u, c: Vector2, R: float, col: Color, gp := {}) -> void:
	var vs: float = PF.vseed(u, c)
	var px: bool = gp.get("px", false)
	var cols: Array = gp.get("cols", [Color(0.85, 1.0, 1.0), Color(0.5, 0.9, 0.95), Color(0.3, 0.75, 0.85), Color(0.7, 0.95, 1.0)])
	var fc: Color = gp.get("flash", Color(0.9, 1.0, 1.0))
	for m in (0 if px else 3):   # 白芯三连闪（转平面：交给叠加层的小亮核，不平涂大圆）
		u.shape({"kind": "circle", "c": c, "r": 60.0 + 40.0 * m, "col": fc, "fill": 0.9 - 0.25 * m, "life": 0.06, "delay": 0.05 * m})
	PF.particles(u, c, 420, "ult_burst", cols, 0.0, vs)   # 2 px 水色颗粒迸开扩散（原版的粒子云保留，转平面换深海蓝配色）
	PF.particles(u, c, 200, "ult_burst_s", cols, 0.08, vs + 3.0)
	PF.particles(u, c, 80, "ult_ember", [gp.get("ember", Color(0.7, 0.95, 1.0))], 0.12, vs + 5.0)
	for q in 9:
		var hq: float = PF.h(q + vs)
		var p: Vector2 = c + Vector2.from_angle(TAU * (q + hq) / 9.0) * R * (0.45 + 0.3 * hq)
		if not px:
			u.shape({"kind": "circle", "c": p, "r": 26.0, "col": fc, "fill": 0.9, "life": 0.06, "delay": 0.06 + 0.03 * (q % 3)})
		PF.particles(u, p, 34, "ult_burst_s", cols, 0.06 + 0.03 * (q % 3), vs + q * 5.0)
		u.grain("water", p, Vector2.UP, gp.get("foam", Color(0.85, 1.0, 1.0)), 6)
	for m in 3:
		u.shape({"kind": "ring", "c": c, "r": R * (1.0 - 0.18 * m), "r1": 40.0, "w": 12.0 - 3.0 * m, "col": fc.lerp(col, 0.3 * m), "life": 0.55, "delay": 0.04 * m})
	if not px:   # 转平面：满亮照地灯由叠加层点（docs/270 爆发档上限）
		u.light(c, R * 1.1, gp.get("light", Color(0.5, 0.95, 1.0)), 0.6)


static func _gl_v2(u) -> bool:
	return Bal.v("ult/gl_fx_v2", 1.0) > 0.0 and u.fx_ready(GL_VORTEX)

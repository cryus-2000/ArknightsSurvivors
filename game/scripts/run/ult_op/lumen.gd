## docs/415 第 5 步：lumen 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


static func _lu_steel() -> bool:
	return Bal.v("ult/px_plane", 0.0) > 0.0 or Bal.v("ult/px_plane_lumen", 0.0) > 0.0


## 原版暖色 → 钢蓝（开关关时原样返回）
static func _luc(warm: Color, steel: Color) -> Color:
	return steel if _lu_steel() else warm


# ================================================================ 流明（§4.20）：队长脚下升起灯塔光柱 → 光圈扩散灼烧 → 光柱亮 2 秒（每 0.5 秒一跳、灯塔光束扫过）后熄灭


static func _lu_start(u, o) -> Dictionary:
	var rt := _route(o)
	var g = u.g
	var c: Vector2 = o.pos
	var dur: float = Bal.v("ult/lu_dur", 2.0)
	var v3: bool = Bal.v("ult/lu_fx_v3", 1.0) > 0.0
	var col: Color = _luc(LU_WARM, LU_S_MAIN) if v3 else u._col(o)   # v3 暖光（用户 10-31「流明的光现在还是蓝色的」）：干员色偏蓝青、COL_LIGHT 偏冷白，都换暖色
	var hi: Color = _luc(LU_HI, LU_S_HI) if v3 else COL_LIGHT
	var st: bool = v3 and _lu_steel()
	var H: float = 620.0
	var v2: bool = (not v3) and lu_v2(u)   # 光柱 v2（ult-fx-c2 pixgen 光面）只在 v3 暖光关掉时用：流明以 ult-fx-power v3 为准（用户 10-31 确认的 13 人之一）
	if not v2:
		# 光柱：外层干员色、内芯白；脚下灯塔点亮（fx_beacon_ignite）
		u.shape({"kind": "band", "a": c + Vector2(0, 10), "b": c + Vector2(0, -H), "w": 86.0, "col": col, "fill": 0.45, "life": dur + 0.3})
		u.shape({"kind": "band", "a": c + Vector2(0, 6), "b": c + Vector2(0, -H), "w": 30.0, "col": hi, "fill": 0.85, "life": dur + 0.25})
		u.shape({"kind": "blade", "a": c + Vector2(0, 20), "b": c + Vector2(0, -H - 40.0), "w": 22.0, "col": hi, "glow": col, "grow": 0.15, "life": 0.4})
		if st:   # 只改颜色：换色帧条，不再叠暖色调制
			u.strip("fx_beacon_ignite_lm", c, {"sc": 3.0, "col": Color.WHITE})
			u.strip("fx_lumen_beam_flare_lm", c + Vector2(0, -H), {"sc": 2.5, "loop": true, "life": dur + 0.2, "col": Color.WHITE})
		else:
			u.strip("fx_beacon_ignite", c, {"sc": 3.0, "col": Color(1.0, 0.85, 0.6) if v3 else Color(0.85, 0.95, 1.0)})
			u.strip("fx_lumen_beam_flare", c + Vector2(0, -H), {"sc": 2.5, "loop": true, "life": dur + 0.2, "col": Color(1.0, 0.82, 0.55) if v3 else Color.WHITE})
	g.lamp = maxf(g.lamp, float(g.lamp_cap))   # 附带：灯火补满
	g.nerve = 0.0   # 清除神经损伤，6 秒内不再累积
	g.nerve_lock = maxf(g.nerve_lock, Bal.v("ult/lu_nerve_t", 6.0))
	var ticks: int = 0 if rt == "watch" else 4
	var R: float = Bal.v("ult/lu_r", 502.0)
	var a := {"c": c, "R": R, "rc": R * Bal.v("ult/lu_core", 0.872), "t0": Bal.v("ult/lu_rise", 0.2), "exp": 0.25, "ef": 0.7 if rt == "rain" else 0.8,
		"eseg": {}, "boomed": false, "dur": dur, "tick": 0, "ticks": ticks, "tseg": [{}, {}, {}, {}], "rain": rt == "rain", "rseg": [{}, {}],
		"rn": 0, "rf": 0, "watch": rt == "watch", "wseg": {}, "wcnt": {}, "rot": 0.0}
	if v2:
		a["v2"] = true
		lu_start(u, a, c, dur)
	return a


static func _lu_step(u, a: Dictionary, o, dt: float) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var v3: bool = Bal.v("ult/lu_fx_v3", 1.0) > 0.0
	var col: Color = _luc(LU_WARM, LU_S_MAIN) if v3 else u._col(o)
	var lc: Color = _luc(LU_HI, LU_S_HI) if v3 else COL_LIGHT   # v3 暖光：本函数里的「光色」全换暖白（只改颜色开关下换钢蓝白）
	var rc: float = a.rc
	var t0: float = a.t0
	if t < t0:
		return false
	var el: float = t - t0
	if not a.boomed:
		a.boomed = true
		o.play_vis_anim("attack")
		o.screen_shake(0.6)
		if a.has("v2"):
			lu_boom(u, a, c, R)
		else:
			_ring(u, c, R, 40.0, lc, 0.5, 18.0)
			_ring(u, c, R * 0.92, 40.0, col, 0.5, 6.0, 0.05)
			if v3:   # 暖光（用户 10-31「他应该是暖光」「改的有点多了」）：满圈填充浓度同旧版、只换成暖金；放射光芒 20 → 12 道、暖色、更短
				u.shape({"kind": "circle", "c": c, "r": R, "col": _luc(Color(1.0, 0.78, 0.45), LU_S_MAIN), "fill": 0.2, "life": 0.45})
				for j in 12:
					var dv := Vector2.from_angle(j * TAU / 12.0 + 0.13)
					u.shape({"kind": "line", "a": c + dv * 50.0, "b": c + dv * R * 0.85, "w": 2.0, "col": _luc(Color(1.0, 0.86, 0.55), LU_S_HI), "life": 0.22})
			else:
				u.shape({"kind": "circle", "c": c, "r": R, "col": col.lerp(Color.WHITE, 0.4), "fill": 0.22, "life": 0.45})
				for j in 20:   # 光芒放射
					var dv := Vector2.from_angle(j * TAU / 20.0)
					u.shape({"kind": "line", "a": c + dv * 50.0, "b": c + dv * R, "w": 3.0 if j % 2 == 0 else 1.5, "col": lc, "life": 0.3})
			if v3:   # 不打冲击帧、不叠共用白闪（用户 10-31「流明不加冲击帧，他应该是比较温柔的」）
				a["soft"] = true
				u.act["soft"] = true
				# 余辉（用户 10-31「余辉像弹出来的」）：光圈扩散起就铺一层地面暖光，随光柱持续慢慢亮起，熄灭后 2 秒褪掉
				a["glow_s"] = {"kind": "circle", "c": c, "r": R * 0.85, "col": _luc(Color(1.0, 0.72, 0.38), LU_S_DEEP), "fill": 0.0, "life": 99.0, "layer": "back"}
				u.shape(a.glow_s)
				a["glow_r"] = {"kind": "ring", "c": c, "r": R * 0.85, "w": 4.0, "col": Color(_luc(Color(1.0, 0.8, 0.45), LU_S_MAIN), 0.0), "solid": true, "life": 99.0}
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
		if a.has("v2"):
			lu_step(u, a, c, el, dur)
			lu_beams(u, a, c, R, [float(a.rot), float(a.rot) + PI], (0.75 if a.watch else 0.4) * fade + 0.1)
		for s in 2:
			var ba: float = float(a.rot) + PI * s
			if not (a.has("v2") and u.fx_ready(LU_SHAFT)):   # 光束贴图缺时仍画扇形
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
		if a.has("v2"):
			lu_tick(u, a, c, R, i)
		else:
			_ring(u, c, R, R * 0.75, Color(col.lerp(Color.WHITE, 0.5), 0.8), 0.3, 5.0)
			u.shape({"kind": "dots", "c": c, "r": R * 0.9, "n": 20, "col": lc, "life": 0.35})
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
			a.glow_r.col = Color(_luc(Color(1.0, 0.8, 0.45), LU_S_MAIN), 0.55 * kg)
			a.glow_r.age = 0.0
		elif not a.get("glow_done", false):
			a["glow_done"] = true
			for gs in [a.glow_s, a.glow_r]:
				gs.age = 0.0
				gs.max = 2.0
		if el >= dur * 0.4 and el < dur and t >= float(a.get("mote_t", 0.0)):   # 光点：每 0.12 秒在暖光里两处各升起几颗小光点，慢慢往上飘（迸开的粒子像放烟花，用户 10-31）
			a["mote_t"] = t + 0.12
			var mi: int = int(a.get("mote_n", 0))
			a["mote_n"] = mi + 1
			for q in 2:
				var vs: float = PF.h(float(mi * 2 + q) * 0.71 + c.x * 0.01)
				var pm: Vector2 = c + Vector2.from_angle(vs * TAU) * R * 0.8 * sqrt(PF.h(vs * 13.0))
				u.grain("mote_up", pm, Vector2.UP, _luc(Color(1.0, 0.82, 0.48), LU_S_HI), 2)
	if el >= dur + 0.05 and a.has("v2"):
		lu_end(u, a)
	return el >= dur + 0.05


# ---------------------------------------------------------------- docs/415：由 ult_fx_c.gd 挪来（只她用）
# ================================================================ 流明：灯塔光柱 + 光圈（ult/lu_fx_v2）
## 光柱 = pixgen 通透光面（几片竖向光幕 + 漂浮光点，亮度封顶 0.85），两层（本体 + 镜像淡层）从脚底往上长出、呼吸闪动；
## 升起前脚下一圈压暗 → 扩散那一刻大灯 + 碎光环（3 种变体按 vseed 挑）+ 光点颗粒迸开 → 冷成淡青；
## 每 0.5 秒一跳：小一圈碎光环 + 上飘光点；灯塔光束换成 pixgen 探照光束贴图（两道，跟原来同角度）。
const LU_PILLAR := "fx_lu_pillar"


const LU_SHAFT := "fx_lu_shaft"


const LU_WARM_FC := Color(0.92, 0.86, 0.66)   # docs/415：ult_fx_c 里原名 LU_WARM，和父脚本 ult_moves_c 的 LU_WARM（另一个颜色）撞名，挪来改名


const LU_AQUA := Color(0.62, 0.8, 0.82)


const LU_PWARM := Color(0.6, 0.55, 0.4)   # 粒子帧条用（×1.35 后约 0.8，不发白）


const LU_PAQUA := Color(0.4, 0.55, 0.58)


static func lu_v2(u) -> bool:
	return Bal.v("ult/lu_fx_v2", 1.0) > 0.0 and u.fx_ready(LU_PILLAR)


static func lu_start(u, a: Dictionary, c: Vector2, dur: float) -> void:
	var vs: float = PF.vseed(u, c)
	a["lu_vs"] = vs
	var t: Texture2D = u._strip_tex(LU_PILLAR)
	var o := Vector2(0.0, t.get_height() * 0.5)   # 贴图横放：左端 = 柱脚
	var ps: Array = []
	for k in 2:
		ps.append(u.strip(LU_PILLAR, c + Vector2(0, 6), {"ang": -PI / 2.0, "o": o, "sy": -1.0 if k == 1 else 1.0, "sc": 1.0 + 0.12 * k,
			"rev": 0.22 + 0.08 * k, "rev0": 0.05, "life": float(a.t0) + dur + 0.45, "fade": 0.45, "col": Color(1, 1, 1, 0.5 if k == 0 else 0.22)}))   # 透明度压低：中心不能叠成实心白（预审 10-30）
	a["lu_ps"] = ps
	u.shape({"kind": "circle", "c": c, "r": float(a.R), "col": Color(0.0, 0.01, 0.03), "fill": 0.3, "life": float(a.t0) + 0.06, "layer": "back"})   # 升起前压暗
	u.light(c, 140.0, LU_PWARM, float(a.t0) + 0.1)
	for q in 6:
		u.grain("mote_up", c + Vector2((PF.h(vs + q) - 0.5) * 90.0, -10.0), Vector2.UP, LU_WARM_FC, 3)


static func lu_boom(u, a: Dictionary, c: Vector2, R: float) -> void:
	var vs: float = float(a.lu_vs)
	u.light(c, R * 1.0, LU_PWARM, 0.3)   # 灯用暗一档的暖色，免得整片发白
	PF.ring(u, FC.LU_RINGS, c, 40.0, R, float(a.exp), 0.75, {"seed": vs, "col": Color(1.05, 1.0, 0.85, 0.95), "col1": Color(0.55, 0.78, 0.82, 0.8), "cold": 0.45, "fade": 0.4})
	PF.ring(u, FC.LU_RINGS, c, 40.0, R * 0.97, float(a.exp), 0.7, {"seed": vs + 41.0, "col": Color(1.0, 0.96, 0.82, 0.7), "col1": Color(0.5, 0.72, 0.76, 0.6), "cold": 0.45, "fade": 0.4})   # 第二层错开转角，补上第一层的缺口（预审：像一圈等距方块）
	PF.ring(u, FC.LU_RINGS, c, 30.0, R * 0.8, float(a.exp) * 1.3, 0.6, {"seed": vs + 17.0, "col": Color(0.8, 0.88, 0.9, 0.35), "fade": 0.35, "delay": 0.05})
	PF.particles(u, c, 300, "ult_burst", [LU_PWARM, LU_PAQUA], 0.0, vs, R * 0.95)
	_lu_motes(u, c, R, vs + 3.0, 6, 0.1)


static func lu_step(u, a: Dictionary, c: Vector2, el: float, dur: float) -> void:
	var br: float = 0.94 + 0.05 * sin(el * 17.0) + 0.04 * sin(el * 41.0 + 1.3)   # 光幕呼吸闪动（贴图已封顶 0.85，这里不再提亮）
	for s in a.get("lu_ps", []):
		var al: float = float(s.col.a)
		s.col = Color(br, br, br, al)
	if el <= dur and int(el * 60.0) % 4 == 0:   # 柱身漂浮光点
		var vs: float = float(a.lu_vs)
		var hh: float = PF.h(vs + el * 13.0)
		u.grain("mote_up", c + Vector2((hh - 0.5) * 110.0, -40.0 - 420.0 * PF.h(hh * 7.0)), Vector2.UP, LU_WARM_FC if hh < 0.6 else LU_AQUA, 2)


## 灯塔光束：两道探照光束贴图跟原扇形同角度；al = 当前透明度
static func lu_beams(u, a: Dictionary, c: Vector2, R: float, angs: Array, al: float) -> void:
	if not u.fx_ready(LU_SHAFT):
		return
	if not a.has("lu_bs"):
		var t: Texture2D = u._strip_tex(LU_SHAFT)
		var bs: Array = []
		for s in angs.size():
			bs.append(u.strip(LU_SHAFT, c, {"o": Vector2(0.0, t.get_height() * 0.5), "sx": R / PF.tex_w(u, LU_SHAFT), "life": 9.0}))
		a["lu_bs"] = bs
	for s in angs.size():
		var b: Dictionary = a.lu_bs[s]
		b.c = c
		b.ang = float(angs[s])
		b.col = Color(1, 1, 1, al)


static func lu_tick(u, a: Dictionary, c: Vector2, R: float, i: int) -> void:
	var vs: float = float(a.lu_vs) + 31.0 * (i + 1)
	PF.ring(u, FC.LU_RINGS, c, R * 0.72, R, 0.3, 0.4, {"seed": vs, "col": Color(0.95, 0.92, 0.8, 0.55), "fade": 0.3})
	_lu_motes(u, c, R, vs, 4, 0.0)
	u.light(c, R * 0.9, LU_PWARM, 0.15)


## 光圈里散几团小光点（小号粒子帧条只能放到约 100 半径，再大一纹素就成大方块）
static func _lu_motes(u, c: Vector2, R: float, vs: float, n: int, delay: float) -> void:
	for q in n:
		var hh: float = PF.h(vs + q * 2.3)
		var p: Vector2 = c + Vector2.from_angle(TAU * (q + hh) / n) * R * (0.2 + 0.5 * PF.h(vs + q * 4.1))
		PF.particles(u, p, 40, "ult_ember", [LU_PWARM if q % 2 == 0 else LU_PAQUA], delay + 0.04 * (q % 3), vs + q, 90.0)


static func lu_end(u, a: Dictionary) -> void:
	for b in a.get("lu_bs", []):
		b.max = float(b.age) + 0.2
		b["fade"] = 0.2

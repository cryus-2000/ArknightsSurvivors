## docs/415 第 5 步：suzuran 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


# ================================================================ 铃兰（§4.14）：忍冬在她身旁现身 → 化白光瞬身斩出 → 停半拍 → 斩痕爆裂


static func _su_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var hw: float = Bal.v("ult/su_w", 1000.0) * 0.5
	var L: float = Bal.v("ult/su_len", 900.0)
	var bk: float = Bal.v("ult/su_back", 160.0)   # 斩痕带从队长身后 bk 起（10-30 对齐 §3.4：原 60）
	var side: Vector2 = o.pos + d.orthogonal() * -48.0 + d * -10.0
	var tp: float = Bal.v("ult/su_appear", 0.3)
	var col: Color = u._col(o)
	var fe: float = 0.68 if rt == "hearth" else 0.8
	var a := {"org": o.pos, "side": side, "d": d, "hw": hw, "L": L, "bk": bk, "tp": tp, "stall": Bal.v("ult/su_stall", 0.3),
		"pf": 1.0 - fe - (0.12 if rt == "hearth" else 0.0), "ef": fe, "pseg": {}, "eseg": {}, "dashed": false, "boom": false,
		"seal": rt == "seal", "hearth": rt == "hearth", "ht": 0, "hseg": [{}, {}, {}]}
	o.face_to(d.angle())
	if sz_v2(u):   # 斩痕 v2：忍冬本体走路进场 + 拔刀（缺帧条时白光人形）+ 连续冷色斩痕（ult/sz_fx_v2）
		a["v2"] = true
		if sz_body(u):   # 本体版：现身 → 停半拍 → 化光闪出，时序同原来（ult/su_appear 0.3，用户 10-31 去掉走路）
			a.tp = sz_tp()
		sz_start(u, a, side, float(a.tp))
		return a
	# 忍冬：程序剪影（白光人形 + 狐耳 + 刀 + 三条尾巴），淡入
	var gold: Color = col.lerp(Color.WHITE, 0.2)
	u.shape({"kind": "circle", "c": side + Vector2(0, -36), "r": 54.0, "col": COL_LIGHT, "fill": 0.22, "life": tp + 0.05})
	_ring(u, side + Vector2(0, -36), 60.0, 20.0, gold, tp, 3.0)
	for k in 3:
		var ta: float = PI * 0.5 + (k - 1) * 0.5
		u.shape({"kind": "sector", "c": side + Vector2(0, -14), "r": 34.0, "a": ta + PI * 0.15, "half": 0.16, "col": gold, "fill": 0.55, "life": tp + 0.05})
	u.shape({"kind": "blade", "a": side + Vector2(0, -2), "b": side + Vector2(0, -60), "w": 15.0, "col": COL_LIGHT, "glow": gold, "life": tp + 0.05, "grow": 0.12})
	u.shape({"kind": "circle", "c": side + Vector2(0, -68), "r": 9.0, "col": COL_LIGHT, "fill": 0.95, "life": tp + 0.05})
	u.shape({"kind": "blade", "a": side + Vector2(-5, -73), "b": side + Vector2(-11, -88), "w": 5.0, "col": COL_LIGHT, "glow": gold, "life": tp + 0.05})
	u.shape({"kind": "blade", "a": side + Vector2(5, -73), "b": side + Vector2(11, -88), "w": 5.0, "col": COL_LIGHT, "glow": gold, "life": tp + 0.05})
	u.shape({"kind": "line", "a": side + Vector2(6, -40) + d * 4.0, "b": side + Vector2(0, -40) + d * 46.0, "w": 2.5, "col": COL_LIGHT, "life": tp + 0.05})
	u.shape({"kind": "dots", "c": side + Vector2(0, -36), "r": 70.0, "n": 10, "col": gold, "life": tp})
	return a


static func _su_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var org: Vector2 = a.org
	var d: Vector2 = a.d
	var hw: float = a.hw
	var L: float = a.L
	var tp: float = a.tp
	var bk: float = a.bk
	var col: Color = u._col(o)
	var gold: Color = col.lerp(Color.WHITE, 0.2)
	var hc: float = hw * _band_core()
	var tb: float = tp + float(a.stall)
	var v2: bool = a.has("v2")
	if v2:
		sz_appear(u, a, t, tp)   # 本体版整段都要逐帧（拔刀 / 收刀跨过瞬身时刻）
	if t < tp:
		return false
	if not a.dashed and v2:
		a.dashed = true
		sz_dash(u, a, a.side, org + d * L, float(a.stall))
		for e in _in_rect(u, org, d, -bk, L, hw):
			_once(u, a, o, a.pseg, e, float(a.pf), {"src": "瞬身", "stun": 0.3, "pre": true, "edge": absf(_loc(e.pos, org, d).y) > hc})
	if not a.dashed:
		a.dashed = true
		var side: Vector2 = a.side
		var tip: Vector2 = org + d * L
		# 瞬身：一道白光贯穿，留下细长斩痕（停到炸开）
		u.shape({"kind": "blade", "a": side, "b": tip, "w": 26.0, "col": COL_LIGHT, "glow": gold, "grow": 0.04, "life": 0.14})
		u.shape({"kind": "line", "a": side, "b": tip, "w": 3.0, "col": COL_LIGHT, "life": float(a.stall) + 0.1})
		for j in 2:
			var lat: float = 14.0 * (1 if j == 0 else -1)
			u.shape({"kind": "line", "a": side + d.orthogonal() * lat, "b": tip + d.orthogonal() * lat, "w": 1.5, "col": gold, "life": float(a.stall) + 0.05})
		for k in 12:
			var p: Vector2 = side.lerp(tip, (k + 0.5) / 12.0)
			u.shape({"kind": "dots", "c": p, "r": 26.0, "n": 4, "col": COL_LIGHT, "life": 0.25, "delay": 0.01 * k})
		for e in _in_rect(u, org, d, -bk, L, hw):
			_once(u, a, o, a.pseg, e, float(a.pf), {"src": "瞬身", "stun": 0.3, "pre": true, "edge": absf(_loc(e.pos, org, d).y) > hc})
	if not a.boom and t >= tb:
		a.boom = true
		o.play_vis_anim("attack")
		o.screen_shake(0.7)
		# 斩痕爆裂：沿斩痕一串白光爆点 + 横贯带宽的交叉斩
		var n: int = 0 if v2 else 10
		if v2:
			a["hf"] = true   # 冲击帧：斩痕爆裂那一下（这一刀进剪影）
			u.act["hf"] = true
			sz_boom(u, a, org, d, bk, L, hw)
		else:
			u.shape({"kind": "band", "a": org - d * bk, "b": org + d * L, "w": hw * 2.0, "col": COL_LIGHT, "fill": 0.2, "life": 0.3})
		for k in n:
			var x: float = lerpf(30.0 - bk, L - 30.0, (k + 0.5) / n)
			var p: Vector2 = _w(org, d, x, 0.0)
			var dl: float = 0.012 * k
			u.shape({"kind": "circle", "c": p, "r": 90.0, "col": COL_LIGHT, "fill": 0.55, "life": 0.22, "delay": dl})
			_ring(u, p, 150.0, 30.0, gold, 0.3, 6.0, dl)
			var sg: float = 1.0 if k % 2 == 0 else -1.0
			var cd: Vector2 = d.orthogonal().rotated(0.45 * sg)
			u.shape({"kind": "blade", "a": p - cd * hw * 1.02, "b": p + cd * hw * 1.02, "w": 9.0, "col": COL_LIGHT, "glow": gold, "grow": 0.04, "life": 0.24, "delay": dl})
		if not v2:
			u.shape({"kind": "line", "a": org + d * L, "b": org - d * bk, "w": 6.0, "col": gold, "life": 0.2, "delay": 0.15})   # 白光收回
		var st: float = Bal.v("ult/su_seal", 1.0) if a.seal else 0.0
		for e in _in_rect(u, org, d, -bk, L, hw):
			var opt := {"src": "斩痕", "edge": absf(_loc(e.pos, org, d).y) > hc}
			if st > 0.0:
				opt["stun"] = st * (0.5 if e.elite else 1.0)
			if _once(u, a, o, a.eseg, e, float(a.ef), opt) and not e.dead:
				g.enemies_sys.lite_slow(e, Bal.v("ult/su_slow", 0.4), Bal.v("ult/su_slow_t", 4.0))
	if a.hearth:   # 围炉：斩痕留 3 秒狐火（每秒 4%）
		while int(a.ht) < 3 and t >= tb + 1.0 * (int(a.ht) + 1):
			var i: int = int(a.ht)
			a.ht = i + 1
			for k in 8:
				var p: Vector2 = _w(org, d, lerpf(60.0 - bk, L - 60.0, (k + 0.5) / 8.0), hw * 0.4 * (1.0 if (k + i) % 2 == 0 else -1.0))
				u.shape({"kind": "dots", "c": p, "r": 60.0, "n": 7, "col": COL_AMBER, "life": 0.8})
			for e in _in_rect(u, org, d, -bk, L, hw):
				_once(u, a, o, a.hseg[i], e, 0.04, {"src": "狐火", "edge": absf(_loc(e.pos, org, d).y) > hc})
		return int(a.ht) >= 3
	return t >= tb + 0.25


# ---------------------------------------------------------------- docs/415：由 ult_fx_c.gd 挪来（只她用）
# ================================================================ 铃兰：忍冬现身 → 瞬身斩 → 斩痕爆裂（ult/sz_fx_v2）
## 忍冬 = pixgen 白光人形（照 Codex 忍冬关键帧的轮廓），淡入；瞬身 = pixgen 连续冷色斩痕（亮芯 ≤ 0.9、边缘冷蓝灰）从她身边飞速显现到尽头，
## 停半拍 → 爆裂：只有这一道斩痕（用户 10-30「忍冬的应该只有一道」；3 种斩痕按 vseed 挑）——爆亮再冷却、沿痕冷白粒子从起点往尽头依次爆开 + 狐火橙余烬 + 大灯。
const SZ_FIG := "fx_sz_vulpis"   # 白光人形（本体帧条缺时的回退）


const SZ_WALK := "op_vulpis_walk"   # 忍冬本体（Spine 自产，PRTS 原作骨架 char_4026_vulpis，docs/207 §6.3）：96 画布、foot (48, 76)、朝右


const SZ_CUT := "op_vulpis_slash"


const SZ_FOOT := Vector2(48.0, 76.0)   # 1x 像素；按实际取到的贴图倍率换算（网页包可能是 @1x）


const SZ_SC := 1.25   # 忍冬比队员略大一点，一眼认得出是她出手


const SZ_RSLASH := ["fx_sz_rslash1", "fx_sz_rslash2", "fx_sz_rslash3"]   # 忍冬一刀：冷白为主、红只留最外刃边（用户 10-31「红色少一点，冷白为主」；幽灵鲨用的那份不动）


const SZ_ICE := Color(0.8, 0.85, 0.92)   # 冷白（用户 10-31「刀光冷白 + 红」）


const SZ_RED := Color(0.78, 0.1, 0.08)


const SZ_FOX := Color(0.7, 0.42, 0.16)


static func sz_v2(u) -> bool:
	return Bal.v("ult/sz_fx_v2", 1.0) > 0.0 and u.fx_ready(SZ_RSLASH[0])


## 忍冬本体帧条到了没有（用户 10-30「忍冬刚出现不能说是发光的，得能看出人，然后是走路进场，一刀砍过去」）
static func sz_body(u) -> bool:
	return Bal.v("ult/sz_body_v2", 1.0) > 0.0 and u.fx_ready(SZ_WALK) and u.fx_ready(SZ_CUT)


## 本体版的现身段长度：用户 10-31 改为不走路（现身 → 停半拍 → 化光闪出），和原来一样 ult/su_appear（0.3 秒），不再加长时序
static func sz_tp() -> float:
	return Bal.v("ult/su_appear", 0.3)


static func sz_start(u, a: Dictionary, side: Vector2, tp: float) -> void:
	var vs: float = PF.vseed(u, side)
	a["sz_vs"] = vs
	if sz_body(u):   # 本体版（用户 10-31）：她在铃兰身旁现身（本人形象）→ 停半拍、拔刀蓄势 → 化作一道光闪出去
		var d: Vector2 = a.d
		a["sz_fs"] = -1.0 if d.x < -0.05 else 1.0
		var out: Vector2 = (side - Vector2(a.org)).normalized()
		var stand: Vector2 = side + out * 50.0   # 站位离铃兰再远一点，不和她的身体叠在一起
		a["sz_stand"] = stand
		a["sz_cut"] = u.strip(SZ_CUT, stand, {"o": SZ_FOOT * A.hires_of(u._strip_tex(SZ_CUT)), "sc": SZ_SC, "f": 0, "sx": float(a.sz_fs), "life": tp + 0.3,
			"col": Color(1, 1, 1, 0.0)})
		a["sz_dim"] = {"kind": "circle", "c": stand, "r": 2600.0, "col": Color(0.0, 0.0, 0.03), "fill": 0.0, "hold": true, "life": tp + 1.0}   # 全局压暗（用户 10-31「突出忍冬」）
		u.shape(a.sz_dim)
		a.sz_cut["life"] = tp + 1.0
		u.shapes.erase(a.sz_cut)
		u.shapes.append(a.sz_cut)   # 忍冬画在压暗层上面
		u.light(stand + Vector2(0, -40), 140.0, Color(0.85, 0.82, 0.7), tp)
		return
	# 入场（用户 10-30「要把忍冬的入场停顿做出来，得让玩家知道是她来出手」）：周围压暗一圈 → 她放大现身 → 到位那一刻顿帧 ult/sz_appear_stop
	a["sz_dim"] = {"kind": "circle", "c": side + Vector2(0, -30), "r": 150.0, "col": Color(0.0, 0.0, 0.03), "fill": 0.0, "life": tp + 0.08}
	u.shape(a.sz_dim)
	if u.fx_ready(SZ_FIG):
		var t: Texture2D = u._strip_tex(SZ_FIG)
		a["sz_fig"] = u.strip(SZ_FIG, side, {"o": Vector2(t.get_width() / 2.0, t.get_height() - 3.0), "sc": 1.7, "life": tp + 0.06, "col": Color(1, 1, 1, 0.0),
			"sx": -1.0 if Vector2(a.d).x < 0.0 else 1.0})
	u.light(side + Vector2(0, -40), 140.0, Color(0.85, 0.82, 0.7), tp + 0.1)
	for q in 5:
		u.grain("mote_up", side + Vector2((PF.h(vs + q) - 0.5) * 60.0, -10.0 - 70.0 * PF.h(vs + q * 3.0)), Vector2.UP, Color(0.85, 0.75, 0.5), 2)


## 本体版每帧（现身段）：前 35% 淡入现身 → 到位顿帧停半拍 + 狐火 → 剩下的时间拔刀蓄势（逐帧 f0–f3）
static func sz_body_step(u, a: Dictionary, t: float, tp: float) -> void:
	if not a.has("sz_cut"):
		return
	var k: float = clampf(t / (tp * 0.35), 0.0, 1.0)
	a.sz_cut.col = Color(1, 1, 1, k)
	a.sz_dim.fill = 0.6 * k
	a.sz_dim.age = 0.0
	if k >= 1.0 and not a.has("sz_pop"):
		a["sz_pop"] = t
		var side: Vector2 = a.sz_stand
		u.g.vfx.stop(0.06, "ult", true)
		u.prep_slow(Bal.v("ult/sz_prep_slow_t", 0.55), Bal.v("ult/sz_prep_slow", 0.3))   # 预备式慢动作：拔刀蓄势那段放慢（演出类，不改模拟）
		u.light(side + Vector2(0, -40), 180.0, Color(0.75, 0.78, 0.85), 0.3)
		PF.particles(u, side + Vector2(0, -30), 24, "ult_ember", [SZ_RED, SZ_ICE], 0.0, float(a.sz_vs) + 7.0, 70.0)
	a.sz_cut.f = clampi(int(clampf((t - tp * 0.35) / (tp * 0.65), 0.0, 0.999) * 4.0), 0, 3)


## 现身期间每帧：前 35% 淡入 + 周围压暗；到位那一刻顿帧 + 亮一下 + 狐火迸开
static func sz_appear(u, a: Dictionary, t: float, tp: float) -> void:
	if a.has("sz_stand"):
		sz_body_step(u, a, t, tp)
		return
	var k: float = clampf(t / (tp * 0.35), 0.0, 1.0)
	if a.has("sz_fig"):
		var b: float = 1.0 + (0.25 if a.has("sz_pop") and t - float(a.sz_pop) < 0.06 else 0.0)
		a.sz_fig.col = Color(b, b, b, k * 0.95)
	a.sz_dim.fill = 0.4 * k
	if k >= 1.0 and not a.has("sz_pop"):
		a["sz_pop"] = t
		var side: Vector2 = a.side
		u.g.vfx.stop(Bal.v("ult/sz_appear_stop", 0.22), "ult", true)   # 画面层顿帧，不改模拟步长
		u.light(side + Vector2(0, -50), 200.0, Color(0.8, 0.78, 0.68), 0.3)
		PF.particles(u, side + Vector2(0, -40), 40, "ult_ember", [SZ_FOX, Color(0.62, 0.55, 0.36)], 0.0, float(a.sz_vs) + 7.0, 80.0)


## 一刀（用户 10-31「切回一刀，杀手快准狠」）：化光闪出那一下斩痕几乎一帧伸满、细而锐；停半拍后只在这一道上爆亮、
## 上下错开成两半（斩开），沿线只迸几颗火星，地上留一道暗红刀口。不加副斩、不铺爆点。
static func sz_dash(u, a: Dictionary, side: Vector2, tip: Vector2, stall: float) -> void:
	var vs: float = float(a.sz_vs)
	if a.has("sz_stand"):
		side = Vector2(a.sz_stand) + Vector2(0, -24)   # 刀口高度
		if a.has("sz_cut"):   # 化光闪出：人形亮成冷白一闪即消，沿斩向拖两层冷白残影
			var cs: Dictionary = a.sz_cut
			cs.col = Color(1.6, 1.6, 1.7, 1.0)
			cs.f = 4
			cs.max = float(cs.age) + 0.05
			if a.has("sz_dim"):   # 压暗撤掉
				a.sz_dim.max = float(a.sz_dim.age) + 0.1
				a.sz_dim["hold"] = false
			var dd: Vector2 = (tip - side).normalized()
			for g in 2:
				u.strip(SZ_CUT, Vector2(a.sz_stand) + dd * 60.0 * (g + 1), {"o": cs.o, "sc": SZ_SC, "f": 4, "sx": float(a.sz_fs) * (1.0 + 0.5 * (g + 1)),
					"life": 0.07, "fade": 0.07, "delay": 0.01 * g, "col": Color(0.82, 0.88, 0.96, 0.5 - 0.2 * g)})
	if a.has("sz_fig"):
		a.sz_fig.max = float(a.sz_fig.age) + 0.06
	var name: String = PF.pick(u, SZ_RSLASH, vs)
	var L: float = side.distance_to(tip)
	var ang: float = (tip - side).angle()
	a["sz_main"] = FC._sz_slash(u, name, side, ang, L, {"sy": 0.5, "rev": 0.03, "rev0": 0.0, "life": stall + 0.12, "col": Color(1.0, 1.0, 1.04, 1.0)})
	u.light(side.lerp(tip, 0.5), 200.0, SZ_ICE, 0.12)


static func sz_boom(u, a: Dictionary, org: Vector2, d: Vector2, bk: float, L: float, hw: float) -> void:
	var vs: float = float(a.sz_vs) + 50.0
	var a0: Vector2 = org - d * bk
	var b0: Vector2 = org + d * L
	var ang: float = d.angle()
	var sname: String = PF.pick(u, SZ_RSLASH, vs)
	if a.has("sz_main"):
		var m: Dictionary = a.sz_main
		a0 = m.c
		ang = float(m.ang)
		b0 = a0 + Vector2.from_angle(ang) * float(m.sx) * PF.tex_w(u, str(m.name))
		sname = str(m.name)
		m.max = float(m.age)
	var SL: float = a0.distance_to(b0)
	var dv: Vector2 = Vector2.from_angle(ang)
	var nv: Vector2 = dv.orthogonal()
	# 这一道爆亮（冲击帧）：冷白 → 冷钢灰迅速冷却
	var KW: float = Bal.v("ult/sz_cut_w", 1.35)   # 11-01 细调：原作录像里这一道偏细、隔远看像一根线 → 斩痕整体加粗 1.35 倍
	FC._sz_slash(u, sname, a0, ang, SL, {"sy": 0.95 * KW, "life": 0.3, "fade": 0.18, "col": Color(1.08, 1.08, 1.12, 1.0), "col1": Color(0.42, 0.46, 0.54, 0.9), "cold": 0.14, "hf": true})
	# 斩开：上下两半往两边错开、同时沿刀向滑一点
	for sd in [1.0, -1.0]:
		FC._sz_slash(u, sname, a0 + nv * sd * 4.0, ang, SL, {"sy": 0.45 * sd * KW, "delay": 0.04, "life": 0.26, "fade": 0.2, "v": nv * sd * 70.0 + dv * 60.0 * sd,
			"col": Color(0.95, 0.95, 1.0, 0.9), "col1": Color(0.42, 0.46, 0.54, 0.7), "cold": 0.16})
	# 刀口：地上一道暗红细痕，慢慢褪
	FC._sz_slash(u, sname, a0, ang, SL, {"layer": "back", "sy": 0.32, "delay": 0.04, "life": 1.6, "fade": 0.7, "col": Color(0.16, 0.08, 0.09, 0.9)})
	# 刀痕爆裂（用户 10-31「最后接一个刀痕爆裂」→「喷溅去掉，要收敛但冲击力足」）：不加任何喷溅，力量全靠一条线上的反差——
	# 斩开后周围再压暗静一拍，刀口独亮；然后整条刀痕一下子绷开（一帧冷白细芯 + 爆宽冷白 + 顿帧），立刻收回成更深更宽的刀口
	var TB: float = Bal.v("ult/sz_rupt_t", 0.32)
	u.shape({"kind": "circle", "c": a0.lerp(b0, 0.5), "r": 2600.0, "col": Color(0.0, 0.0, 0.02), "fill": 0.35, "hold": true, "delay": 0.14, "life": TB - 0.14})   # 静一拍：压暗
	FC._sz_slash(u, sname, a0, ang, SL, {"sy": 0.32, "delay": 0.14, "life": TB - 0.14, "col": Color(0.72, 0.76, 0.84, 0.95)})   # 刀口在压暗层上独亮
	FC._sz_slash(u, sname, a0, ang, SL, {"sy": 1.35 * KW, "delay": TB, "life": 0.2, "fade": 0.14,
		"col": Color(1.08, 1.08, 1.12, 1.0), "col1": Color(0.42, 0.46, 0.54, 0.9), "cold": 0.1})   # 绷开：爆宽后收
	u.shape({"kind": "band", "a": a0, "b": b0, "w": 8.0, "col": Color(0.86, 0.89, 0.93), "fill": 0.85, "life": 0.05, "delay": TB})   # 冷白细芯一帧（≤ 0.9）
	u.stop_later(TB, Bal.v("ult/sz_rupt_stop", 0.1))
	FC._sz_slash(u, sname, a0, ang, SL, {"layer": "back", "sy": 0.5 * KW, "delay": TB, "life": 1.2, "fade": 0.8, "col": Color(0.15, 0.06, 0.07, 0.95)})   # 收成更深更宽的刀口
	for k in 2:   # 11-01 细调：绷开那一下刀口两侧各掀起一团冷灰逐帧烟尘往外推（体积；不是喷溅）
		var sd2: float = 1.0 if k == 0 else -1.0
		PF.dust(u, a0.lerp(b0, 0.35 + 0.3 * k) + nv * sd2 * 18.0, 140.0, TB + 0.02, vs + 30.0 + k, nv * sd2 * 90.0, Color(0.5, 0.53, 0.58))
	u.light(a0.lerp(b0, 0.5), SL * 0.45, SZ_ICE, 0.22)
	if Bal.v("ult/sz_rupt_chain", 1.0) > 0.0:
		_sz_rupt_chain(u, a0, b0, dv, nv, SL, TB, vs)
		return
	for k in 3:   # 只迸几颗火星：刀口三处
		var hh: float = PF.h(vs + k * 3.7)
		var p: Vector2 = a0.lerp(b0, (k + 0.3 + 0.4 * hh) / 3.0)
		PF.particles(u, p, 18, "ult_burst_s", [SZ_ICE, SZ_RED], 0.02 * k, vs + k, 50.0)


## 刀痕连环爆裂（用户 11-01「忍冬最后的爆裂要做出来」，ult/sz_rupt_chain；0 = 10-31 收敛版只迸三颗火星）：
## 绷开那一拍起，爆裂沿刀痕从起点一路炸到尽头（7 处、每处晚 0.03 秒、间距和大小错开）——每处冷白爆亮迅速冷成钢灰的粒子团 + 一缕狐火红余烬，
## 刀口两侧各崩出一两道不规整的暗红细裂缝，最后一处最大；不喷溅（10-31「喷溅去掉」），烟尘往刀口两侧推。只有画面
const SZ_FORKS := ["fx_sg_fork1", "fx_sg_fork2", "fx_sg_fork3", "fx_sg_fork4"]


static func _sz_rupt_chain(u, a0: Vector2, b0: Vector2, dv: Vector2, nv: Vector2, SL: float, TB: float, vs: float) -> void:
	var N := 7
	for k in N:
		var hh: float = PF.h(vs + k * 3.7)
		var p: Vector2 = a0.lerp(b0, clampf((k + 0.1 + 0.8 * hh) / float(N), 0.0, 1.0)) + nv * (PF.h(vs + k * 5.3) - 0.5) * 16.0
		var dl: float = TB + 0.045 * k + 0.02 * PF.h(vs + k * 2.9)
		var big: float = (1.0 if k < N - 1 else 1.6) * (0.65 + 0.7 * hh)
		PF.particles(u, p, 600, "ult_burst", [Color(0.66, 0.7, 0.78), Color(0.5, 0.54, 0.6)], dl, vs + k * 5.0, 170.0 * big)   # 第二轮录像里 85 太小、看着像火星 → 加大到 170、两层；颜色压一档（粒子着色 ×1.35，冷白原色会成纯白团）
		u.shape({"kind": "circle", "c": p, "r": 34.0 * big, "col": Color(0.86, 0.89, 0.94), "fill": 0.85, "life": 0.05, "delay": dl})   # 每处爆亮一帧（≤ 0.9），随后粒子冷成钢灰
		if k % 3 == 2:
			PF.particles(u, p, 20, "ult_ember", [SZ_RED.darkened(0.45)], dl + 0.06, vs + k * 5.0 + 2.0, 50.0 * big)   # 狐火红只留零星几缕（红点团像血珠）
		var sgn: float = 1.0 if PF.h(vs + k * 1.9) < 0.5 else -1.0
		PF.dust(u, p + nv * sgn * 14.0, 90.0 * big, dl + 0.03, vs + 60.0 + k, nv * sgn * 70.0, Color(0.46, 0.48, 0.53))
		if k % 2 == 0 or k == N - 1:   # 刀口两侧崩出的细裂缝（斜着岔出去、长短不一）
			var fa: Array = [(nv * sgn).angle() + (PF.h(vs + k) - 0.5) * 1.1]
			if k == N - 1:
				fa.append((-nv * sgn).angle() + (PF.h(vs + k + 9.0) - 0.5) * 1.1)
			var fl: Array = []
			for q in fa.size():
				fl.append(70.0 + 70.0 * PF.h(vs + k * 2.3 + q))
			PF.cracks(u, SZ_FORKS, p, fa, fl, {"seed": vs + k * 7.0, "r0": 6.0, "rev": 0.06, "rev0": 0.0, "delay": 0.0, "life": 1.3, "fade": 0.7,
				"small": 0.4, "big": 0.55, "col": Color(1.0, 0.95, 0.95), "col1": Color(0.2, 0.08, 0.09, 0.9), "cold": 0.12})
	u.light(b0, SL * 0.3, SZ_ICE, 0.2)

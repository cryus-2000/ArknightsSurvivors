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
	var fe: float = 0.68 if rt == "hearth" else 0.8
	var a := {"org": o.pos, "d": d, "hw": hw, "L": L, "bk": bk, "tp": tp, "stall": Bal.v("ult/su_stall", 0.3),
		"pf": 1.0 - fe - (0.12 if rt == "hearth" else 0.0), "ef": fe, "pseg": {}, "eseg": {}, "dashed": false, "boom": false,
		"seal": rt == "seal", "hearth": rt == "hearth", "ht": 0, "hseg": [{}, {}, {}]}
	o.face_to(d.angle())
	sz_start(u, a, side, tp)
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
	var hc: float = hw * _band_core()
	var tb: float = tp + float(a.stall)
	sz_body_step(u, a, t, tp)   # 整段都要逐帧（拔刀 / 收刀跨过瞬身时刻）
	if t < tp:
		return false
	if not a.dashed:
		a.dashed = true
		sz_dash(u, a, org + d * L, float(a.stall))
		for e in _in_rect(u, org, d, -bk, L, hw):
			_once(u, a, o, a.pseg, e, float(a.pf), {"src": "瞬身", "stun": 0.3, "pre": true, "edge": absf(_loc(e.pos, org, d).y) > hc})
	if not a.boom and t >= tb:
		a.boom = true
		o.play_vis_anim("attack")
		o.screen_shake(0.7)
		a["hf"] = true   # 冲击帧：斩痕爆裂那一下（这一刀进剪影）
		u.act["hf"] = true
		sz_boom(u, a)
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


# ================================================================ 画面：忍冬现身 → 瞬身斩 → 斩痕爆裂
## 忍冬 = 本人形象（用户 10-30「忍冬刚出现不能说是发光的，得能看出人」「要把忍冬的入场停顿做出来，得让玩家知道是她来出手」；10-31 不走路）：
## 现身 → 到位顿帧停半拍、拔刀蓄势 → 化作一道光闪出去，时序就是 ult/su_appear；只有这一道斩痕（用户 10-30「忍冬的应该只有一道」）
const SZ_CUT := "op_vulpis_slash"   # 忍冬本体（Spine 自产，PRTS 原作骨架 char_4026_vulpis，docs/207 §6.3）：96 画布、foot (48, 76)、朝右


const SZ_FOOT := Vector2(48.0, 76.0)   # 1x 像素；按实际取到的贴图倍率换算（网页包可能是 @1x）


const SZ_SC := 1.25   # 忍冬比队员略大一点，一眼认得出是她出手


const SZ_RSLASH := ["fx_sz_rslash1", "fx_sz_rslash2", "fx_sz_rslash3"]   # 忍冬一刀：冷白为主、红只留最外刃边（用户 10-31「红色少一点，冷白为主」；幽灵鲨用的那份不动）


const SZ_ICE := Color(0.8, 0.85, 0.92)   # 冷白（用户 10-31「刀光冷白 + 红」）


static func sz_start(u, a: Dictionary, side: Vector2, tp: float) -> void:
	var vs: float = PF.vseed(u, side)
	a["sz_vs"] = vs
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


## 每帧（现身段）：前 35% 淡入现身 → 到位顿帧停半拍 + 狐火 → 剩下的时间拔刀蓄势（逐帧 f0–f3）
static func sz_body_step(u, a: Dictionary, t: float, tp: float) -> void:
	var k: float = clampf(t / (tp * 0.35), 0.0, 1.0)
	a.sz_cut.col = Color(1, 1, 1, k)
	a.sz_dim.fill = 0.6 * k
	a.sz_dim.age = 0.0
	if k >= 1.0 and not a.has("sz_pop"):
		a["sz_pop"] = t
		var side: Vector2 = a.sz_stand
		u.g.vfx.stop(0.06, "ult", true)
		u.prep_slow(Bal.v("ult/sz_prep_slow_t", 0.55), Bal.v("ult/sz_prep_slow", 0.3))   # 预备式慢动作：拔刀蓄势那段放慢（演出类，不改模拟）
		u.light(side + Vector2(0, -40), 180.0, Color(0.75, 0.78, 0.85), 0.3)   # docs/429 第 5 项：现身迸的狐火余烬（ult_ember）删了
	a.sz_cut.f = clampi(int(clampf((t - tp * 0.35) / (tp * 0.65), 0.0, 0.999) * 4.0), 0, 3)


## 一刀（用户 10-31「切回一刀，杀手快准狠」）：化光闪出那一下斩痕几乎一帧伸满、细而锐；停半拍后只在这一道上爆亮、
## 上下错开成两半（斩开），沿线只迸几颗火星，地上留一道暗红刀口。不加副斩、不铺爆点。
static func sz_dash(u, a: Dictionary, tip: Vector2, stall: float) -> void:
	var vs: float = float(a.sz_vs)
	var side: Vector2 = Vector2(a.sz_stand) + Vector2(0, -24)   # 刀口高度
	# 化光闪出：人形亮成冷白一闪即消，沿斩向拖两层冷白残影
	var cs: Dictionary = a.sz_cut
	cs.col = Color(1.6, 1.6, 1.7, 1.0)
	cs.f = 4
	cs.max = float(cs.age) + 0.05
	a.sz_dim.max = float(a.sz_dim.age) + 0.1   # 压暗撤掉
	a.sz_dim["hold"] = false
	var dd: Vector2 = (tip - side).normalized()
	for g in 2:
		u.strip(SZ_CUT, Vector2(a.sz_stand) + dd * 60.0 * (g + 1), {"o": cs.o, "sc": SZ_SC, "f": 4, "sx": float(a.sz_fs) * (1.0 + 0.5 * (g + 1)),
			"life": 0.07, "fade": 0.07, "delay": 0.01 * g, "col": Color(0.82, 0.88, 0.96, 0.5 - 0.2 * g)})
	var name: String = PF.pick(u, SZ_RSLASH, vs)
	var L: float = side.distance_to(tip)
	var ang: float = (tip - side).angle()
	a["sz_main"] = FC._sz_slash(u, name, side, ang, L, {"sy": 0.5, "rev": 0.03, "rev0": 0.0, "life": stall + 0.12, "col": Color(1.0, 1.0, 1.04, 1.0)})
	u.light(side.lerp(tip, 0.5), 200.0, SZ_ICE, 0.12)


static func sz_boom(u, a: Dictionary) -> void:
	var vs: float = float(a.sz_vs) + 50.0
	var m: Dictionary = a.sz_main   # 瞬身那一道斩痕：爆裂就在这一条上
	var a0: Vector2 = m.c
	var ang: float = float(m.ang)
	var b0: Vector2 = a0 + Vector2.from_angle(ang) * float(m.sx) * PF.tex_w(u, str(m.name))
	var sname: String = str(m.name)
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
	_sz_rupt_chain(u, a0, b0, dv, nv, SL, TB, vs)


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
		# docs/429 第 5 项：每三处一缕狐火红余烬（ult_ember）删了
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

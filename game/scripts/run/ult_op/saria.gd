## docs/415 第 5 步：saria 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


static func _sa_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var cone: bool = _sa_cone()
	var half: float = Bal.v("ult/sa_half", 1.05)   # 朝前打：扇形半角 60°、射程 ult/sa_len_k 1.70 倍（终结技范围统一，协调人 10-31，docs/199 §5.10：面积 384 → 866）
	var R: float = Bal.v("ult/sa_r", 502.0) * (Bal.v("ult/sa_len_k", 1.70) if cone else 1.0)
	var cf: float = 0.3 if rt == "shatter" else Bal.v("ult/sa_crack", 0.2)
	var nc: int = 14 if rt == "shatter" else int(Bal.v("ult/sa_cracks", 10.0))
	var c: Vector2 = o.pos
	var ch: float = Bal.v("ult/sa_charge", 0.2)
	var ks: float = clampf(u.seg("saria", "spread", 1.0), 0.2, 1.0)   # 裂地蔓延时间倍率（docs/216 §7，出拳 / 顿帧不乘）
	var tr: float = Bal.v("ult/sa_travel", 0.25) * ks
	var cspd: float = R / (Bal.v("ult/sa_crack_t", 0.3) * ks)   # 裂纹往外长的速度
	# 裂纹：每道是一条折线（节长 75，侧向按序号摆 ±18，不抽随机数）；第 1 / 3 / 5 节的端点是爆点
	var cracks: Array = []
	var booms: Array = []
	var a0: float = d.angle() + 0.2
	for i in nc:
		var ang: float = a0 + TAU * float(i) / float(nc) + 0.12 * sin(float(i) * 2.7)
		if cone:   # 朝前打：裂纹 / 爆点都在前方扇形里散开
			ang = d.angle() + (float(i) / maxf(1.0, float(nc - 1)) - 0.5) * 2.0 * half * 0.9 + 0.06 * sin(float(i) * 2.7)
		var dv := Vector2.from_angle(ang)
		var nv: Vector2 = dv.orthogonal()
		var pts: Array = [c + dv * 26.0]
		var x := 26.0
		var j := 0
		while x < R - 20.0:
			x = minf(R - 20.0, x + 75.0)
			j += 1
			pts.append(c + dv * x + nv * 18.0 * sin(float(i) * 7.3 + float(j) * 2.1))
		cracks.append(pts)
		for k in range(1, pts.size(), 2):
			booms.append({"p": pts[k], "t": ch + 0.06 + c.distance_to(pts[k]) / cspd, "done": false})
	var fist: Vector2 = c + Vector2(0, -58)
	var col: Color = u._col(o)
	# 举拳蓄力：琥珀光往高举的拳头收束
	_ring(u, fist, 22.0, 170.0, col.lerp(Color.WHITE, 0.3), ch + 0.02, 5.0)
	for k in 12:
		var dv := Vector2.from_angle(k * TAU / 12.0 + 0.3)
		u.shape({"kind": "line", "a": fist + dv * 150.0, "b": fist + dv * 105.0, "w": 3.0, "col": COL_AMBER, "life": ch, "v": -dv * 480.0})
	u.shape({"kind": "dots", "c": fist, "r": 100.0, "n": 16, "col": COL_AMBER.lerp(Color.WHITE, 0.4), "life": ch})
	u.shape({"kind": "circle", "c": fist, "r": 26.0, "col": COL_AMBER.lerp(Color.WHITE, 0.3), "fill": 0.8, "life": ch})
	u.light(fist, 140.0, COL_AMBER, ch)
	for k in 8:
		var dq := Vector2.from_angle(k * TAU / 8.0)
		u.grain("mote_in", fist + dq * 120.0, -dq, COL_AMBER, 2)
	u.shake(2.0, 0.15)
	var v2: bool = _sa_v2(u)
	if v2:   # 举拳那一下脚下一大片压暗
		u.shape({"kind": "circle", "c": c, "r": R * 1.05, "col": Color(0.0, 0.0, 0.01), "fill": 0.45, "life": ch + 0.03, "layer": "back"})
	return {"v2": v2, "ks": ks, "fa": d.angle(), "cone": cone, "half": half, "org": c, "R": R, "ch": ch, "tr": tr, "cspd": cspd, "wf": 1.0 - cf, "cf": cf, "cracks": cracks, "booms": booms,
		"rc": R * Bal.v("ult/sa_core", 0.872), "wseg": {}, "cseg": {}, "punched": false, "punched2": false, "heal": rt == "syringe", "end_t": ch + maxf(tr, R / cspd + 0.06) + 0.12, "healed": false}


static func _sa_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var ch: float = a.ch
	var org: Vector2 = a.org
	var R: float = a.R
	var tr: float = a.tr
	var col: Color = u._col(o)
	if t < ch:
		return false
	if not a.punched:
		a.punched = true
		o.play_vis_anim("attack")
		u.shake(Bal.v("ult/sa_shake", 8.0), 0.35)
		# 砸地：落点白闪 + 拳风冲击环（白芯 + 两道琥珀，生长段 = 冲击环走到 R 的时间）+ 往外飞的拳风速度线
		u.shape({"kind": "circle", "c": org, "r": 110.0, "col": COL_AMBER.lerp(Color.WHITE, 0.25 if a.get("v2", false) else 0.45), "fill": 0.7 if a.get("v2", false) else 0.95, "life": 0.07 if a.get("v2", false) else 0.1})   # v2 压白闪（预审 1/3 报发白）
		u.shape({"kind": "ellipse", "c": org + Vector2(0, 8), "rx": 150.0, "ry": 70.0, "col": COL_ROCK.darkened(0.45), "fill": 0.6, "life": 1.2, "layer": "back"})   # 砸出的浅坑
		u.light(org, 380.0, COL_AMBER, 0.45)
		u.debris(org, COL_AMBER, 3)
		u.debris(org, COL_ROCK, 2)
		u.spark(org, COL_AMBER, 10, 30.0)
		if a.v2:
			_sa_punch_v2(u, a, org, R, tr)
	if not a.punched2 and not a.v2:
		a.punched2 = true
		u.shape({"kind": "circle", "c": org, "r": R, "col": COL_AMBER, "fill": 0.16, "life": tr + 0.15})
		_ring(u, org, R, 40.0, COL_AMBER.lerp(Color.WHITE, 0.5), tr * 2.0, 26.0)   # 缺省碎裂：拳风是一圈往外崩的碎块
		_ring(u, org, R * 0.96, 30.0, COL_AMBER.lerp(Color.WHITE, 0.25), tr * 2.0, 14.0, 0.03)
		_ring(u, org, R * 0.9, 20.0, COL_AMBER, tr * 2.0 + 0.1, 6.0, 0.07)
		_ring(u, org, 160.0, 20.0, COL_AMBER.lerp(Color.WHITE, 0.5), 0.2, 10.0)
		var spd: float = R / tr
		for k in 20:
			var dv := Vector2.from_angle(float(k) * TAU / 20.0 + 0.05)
			var r0: float = 40.0 + 30.0 * float(k % 3)
			u.shape({"kind": "line", "a": org + dv * r0, "b": org + dv * (r0 + 120.0), "w": 4.0 if k % 2 == 0 else 2.5,
				"col": COL_AMBER.lerp(Color.WHITE, 0.5 if k % 2 == 0 else 0.2), "life": tr * 0.95, "v": dv * spd})
		u.shape({"kind": "dots", "c": org, "r": R * 0.5, "n": 30, "col": COL_ROCK.lerp(COL_AMBER, 0.4), "life": 0.5})
		# 裂纹：从脚下往外一节节长出去（每节按离她的距离延迟），琥珀粗线 + 前段白芯，0.9 秒后淡掉
		var cspd: float = a.cspd
		for pts in a.cracks:
			for j in pts.size() - 1:
				var p0: Vector2 = pts[j]
				var p1: Vector2 = pts[j + 1]
				var dl: float = org.distance_to(p0) / cspd
				var wk: float = 1.0 - float(j) / float(pts.size())
				u.shape({"kind": "line", "a": p0, "b": p1, "w": 3.0 + 6.0 * wk, "col": COL_AMBER.darkened(0.15), "life": 1.1 - dl, "delay": dl, "layer": "back"})   # 裂纹画在地面层（怪脚下）
				if j < 2:
					u.shape({"kind": "line", "a": p0, "b": p1, "w": 1.5 + 1.5 * wk, "col": COL_AMBER.lerp(Color.WHITE, 0.45), "life": 0.6 - dl, "delay": dl, "layer": "back"})
	if a.punched and not a.get("shielded", false):
		a["shielded"] = true
		g.shield = mini(g.shield + 1, maxi(g.shield_max, 1) + 1)   # 附带：队长护盾（本作护盾按层；docs 写 15% 最大生命，没有按量的护盾，先给一层）
		g.shield_pop = 1.0
	if a.v2:
		PF.beats_tick(u, a, t, org, Color(1.0, 0.9, 0.7))
	# 拳风冲击环：波前扫过的敌人各吃一次，往外击飞、短硬直
	var f: float = R * clampf((t - ch) / tr, 0.0, 1.0)
	var hc: float = a.rc
	var kb: float = _kb_v(Bal.v("ult/sa_kb", 360.0))
	for e in u.in_circle(org, f):
		var off: Vector2 = e.pos - org
		if a.get("cone", false) and off.length() > 70.0 and absf(wrapf(off.angle() - float(a.fa), -PI, PI)) > float(a.half):
			continue   # 朝前打：扇形外（脚边 70 内照打）不吃拳风
		var dv: Vector2 = off.normalized() if off.length() > 1.0 else Vector2.RIGHT
		_once(u, a, o, a.wseg, e, float(a.wf), {"src": "拳风", "edge": off.length() > hc, "kb": dv * kb, "stun": 0.3})
	# 拳风扫地扬尘：波前所到的半径上撒一圈尘（颗粒拼出往外推的环）
	if f < R and int(t * 60.0) % 2 == 0:
		for k in 14:
			var dq := Vector2.from_angle(float(k) * TAU / 14.0 + t * 3.0)
			u.grain("bfx_dust", org + dq * f, dq, Color(0.62, 0.6, 0.56) if a.v2 else COL_ROCK.lerp(COL_AMBER, 0.5), 2)
	# 沿裂纹接连爆开
	for b in a.booms:
		if b.done or t < float(b.t):
			continue
		b.done = true
		var p: Vector2 = b.p
		for e in u.in_circle(p, 80.0):
			_once(u, a, o, a.cseg, e, float(a.cf), {"src": "裂地", "edge": e.pos.distance_to(org) > hc})
		if a.v2:   # v2：沿裂口崩起一簇碎石 + 尘，不画琥珀圆盘 / 晶柱（用户 10-30 嫌琥珀）
			var hb: float = PF.h(float(a.booms.find(b)) + PF.vseed(u, org))
			if hb < 0.3:   # 爆点沿判定裂纹等距，每处都崩碎石会排成一串方块（预审报），只给约三成、一块
				PF.rock(u, p, Vector2.from_angle(TAU * hb) * 70.0, 200.0 + 90.0 * PF.h(hb), PF.h(hb * 7.0), 0.45, 0.0)
			u.grain("bfx_dust", p, Vector2.UP, Color(0.62, 0.6, 0.56), 5)
		else:
			u.shape({"kind": "circle", "c": p, "r": 54.0, "col": COL_AMBER.lerp(Color.WHITE, 0.2), "fill": 0.7, "life": 0.14})
			_ring(u, p, 92.0, 16.0, COL_AMBER.lerp(Color.WHITE, 0.3), 0.26, 6.0)
			u.strip("fx_saria_pillar_break", p + Vector2(0, -16), {"sc": 1.4})
		var bi: int = a.booms.find(b)
		u.grain("sh_shard", p, Vector2.UP, Color(0.7, 0.68, 0.64) if a.v2 else COL_AMBER, 5)
		u.grain("bfx_dust", p, Vector2.UP, COL_ROCK, 3)
		if bi % 3 == 0 and not a.v2:   # 灯只有 16 盏、碎屑也抽稀
			u.light(p, 130.0, COL_AMBER, 0.2)
			u.debris(p, COL_AMBER, 1)
			u.spark(p, COL_AMBER, 3, 18.0)
	if t >= float(a.end_t):
		if a.heal and not a.healed:
			a.healed = true
			g.combat.heal(g.max_hp * Bal.v("ult/sa_heal", 0.06), "终结技", "saria")
		return true
	return false


## ---------------- 塞雷娅 v2（ult/sa_fx_v2，缺省 1；0 = 程序画同心碎裂环 + 琥珀折线裂纹 + 速度线版。pixfx，docs/199 §7.8）
## 举拳时脚下压暗 → 砸地（爆点 / 判定 / 时序不动）。第一版（琥珀冲击环贴图 + 琥珀裂网）已撤：
## 用户 10-30 第四轮：「往前打一拳，面前的拳风撕裂空气和大地，在地上留下一个漏斗形的裂地印子，要有空气爆炸的感觉」：
## 顿帧 → 朝出拳方向（fa）一团空气爆炸（fx_sa_air，白 / 淡金气浪弧往前炸开，两层错开）+ 前方锥内速度线 → 地面撕出漏斗形裂地印子
## （fx_sa_funnel1/2，窄端在她脚下、往前张开，0.12 秒撕开、慢慢冷却）+ 四拍隆起。判定仍是以她为圆心的拳风环 + 放射裂纹爆点（只改画面），
## 圈的范围留一道淡的细环提示。旧版的分叉裂网 / 尘石墙 / 360° 速度线不画
const SA_FUNNELS := ["fx_sa_funnel1", "fx_sa_funnel2"]


const SA_AIR := "fx_sa_air"


static func _sa_v2(u) -> bool:
	return Bal.v("ult/sa_fx_v2", 1.0) > 0.0 and PF.pick(u, SA_FUNNELS, 0.0) != "" and u.fx_ready(SA_AIR)


static func _sa_punch_v2(u, a: Dictionary, org: Vector2, R: float, tr: float) -> void:
	# 用户 10-30 第六轮：「漏斗范围更大、停顿不够、先裂地再拳风爆炸」——顿帧加长到 ult/sa_hitstop（0.2）→ 地面先撕开（三道漏斗印子铺满前方扇形）
	# → 0.16 秒后拳风空气爆炸往前炸开 → 四拍隆起
	var vs: float = PF.vseed(u, org)
	var fa: float = float(a.get("fa", 0.0)) + (PF.h(vs) - 0.5) * 0.08
	var fw := Vector2.from_angle(fa)
	var half: float = float(a.get("half", 0.55))
	var ks: float = float(a.get("ks", 1.0))   # 裂地蔓延时间倍率：撕开 / 拳风 / 烟尘 / 隆起的延迟都乘它
	u.g.vfx.stop(Bal.v("ult/sa_hitstop", 0.2), "ult", true)
	u.light(org + fw * R * 0.4, R * 0.7, Color(1.0, 0.92, 0.75), 0.4)
	u.debris(org + fw * 60.0, Color(0.85, 0.8, 0.7), 3)
	u.shape({"kind": "ellipse", "c": org + Vector2(0, 6), "rx": 80.0, "ry": 38.0, "col": Color(0.08, 0.07, 0.06), "fill": 0.6, "life": 1.8, "layer": "back"})
	var v3: bool = Bal.v("ult/sa_fx_v3", 1.0) > 0.0
	var n0: int = u.shapes.size()
	if v3:   # 拳影拖影（smear）：出拳一帧拉长的拳风带，代替补间（pixfx §6.6）
		u.shape({"kind": "band", "a": org + fw * 20.0, "b": org + fw * 220.0, "w": 70.0, "col": Color(1.0, 0.95, 0.85), "fill": 0.55, "life": 0.08})
		u.shape({"kind": "band", "a": org + fw * 20.0, "b": org + fw * 300.0, "w": 26.0, "col": Color(1.0, 0.85, 0.55), "fill": 0.8, "life": 0.1})
	# ① 先裂地：中间一道主漏斗 + 两侧两道小一点的，铺满前方扇形
	# 11-02 扇形加宽到半角 106°（ult/sa_half 1.85）：只拉宽三道会横向拉出条纹 → 半角 > 1.2 时铺五道，每道的拉宽倍数和 60° 时同一量级
	var nf: int = 3 if half <= 1.2 else 5
	for m in nf:
		var side: float = 0.0 if m == 0 else (half * 0.6 * (1.0 if m == 1 else -1.0))
		if nf == 5 and m > 0:
			side = half * ([0.0, 0.4, -0.52, 0.88, -0.8][m] + (PF.h(vs + 11.0 + m) - 0.5) * 0.1)   # 不对称、不等距（预审报五道等距排开）
		var wk: float = maxf(1.0, half / 0.62 * 3.0 / float(nf))   # 扇形开宽（范围统一 60°）后漏斗跟着变宽，仍铺满前方
		var rk: int = m if nf == 3 else [2, 1, 3, 0, 4][m]   # 五道按从左到右的位置排序，相邻两道必换贴图、翻面交替（预审报同侧两道一样）
		var fn: String = SA_FUNNELS[(rk + int(PF.h(vs) * 2.0)) % SA_FUNNELS.size()]   # 中间和两侧换不同的漏斗（预审报三道一样）
		var ft: Texture2D = u._strip_tex(fn)
		var k: float = R * ((1.0 if m == 0 else (0.78 if m == 1 else 0.66)) if nf == 3 else [1.0, 0.84, 0.76, 0.7, 0.64][m]) / PF.tex_w(u, fn)
		var flip: float = (1.0 if PF.h(vs + 1.0 + m) < 0.5 else -1.0) if nf == 3 else (1.0 if (rk + int(PF.h(vs + 1.0) * 2.0)) % 2 == 0 else -1.0)
		if nf == 5:   # 五道：长短 / 宽窄再各错开一点
			k *= 0.85 + 0.3 * PF.h(vs + 3.0 + m)
		u.strip(fn, org - Vector2.from_angle(fa + side) * 10.0, {"layer": "back", "ang": fa + side + (PF.h(vs + m) - 0.5) * (0.1 if nf == 3 else 0.2), "o": Vector2(0.0, ft.get_height() * 0.5),
			"sx": k, "sy": k * (1.5 if m == 0 else 1.15) * wk * (1.0 if nf == 3 else 0.85 + 0.3 * PF.h(vs + 5.0 + m)) * flip,
			"rev": (0.12 if v3 else 0.14 + 0.05 * mini(m, 2)) * ks, "rev0": 0.1, "delay": (([0.0, 0.02, 0.03] if v3 else [0.0, 0.05, 0.09])[m] if nf == 3 else [0.0, 0.03, 0.05, 0.09, 0.07][m]) * ks, "life": 2.6, "fade": 0.8, "col": Color(1.0, 0.96, 0.9), "col1": Color(0.55, 0.5, 0.46), "cold": 0.6})   # v3：两侧漏斗和中间一样快撕开（用户 10-31「最旁边的出现太慢」）
	if v3:   # 冲击帧（用户 10-31）：出拳那一下，拳影 + 三道漏斗印子进剪影（往前张开的一把扇）
		PF.hf_since(u, n0)
		PF.hf_on(u, a)
	# ② 再拳风空气爆炸：两层气浪往前炸开
	var at: Texture2D = u._strip_tex(SA_AIR)
	var ka: float = R * 0.8 / PF.tex_w(u, SA_AIR)
	for m in 2:
		u.strip(SA_AIR, org + fw * (20.0 + 30.0 * m), {"ang": fa + (0.08 if m == 1 else 0.0), "o": Vector2(0.0, at.get_height() * 0.5),
			"sc": ka * 0.45, "sc1": ka * (1.0 - 0.25 * m), "scd": 0.14 * ks, "delay": (0.16 + 0.05 * m) * ks, "life": 0.3, "fade": 0.18,
			"col": Color(1.0, 1.0, 1.0, 0.65 - 0.25 * m), "sy": -1.0 if m == 1 else 1.0})
	var spd: float = R / tr
	for q in 12:
		var dv := Vector2.from_angle(fa + (PF.h(q * 5.1 + vs) - 0.5) * 2.0 * half)
		var r0: float = 30.0 + 80.0 * PF.h(q * 3.0 + vs)
		u.shape({"kind": "line", "a": org + dv * r0, "b": org + dv * (r0 + 60.0 + 110.0 * PF.h(q + 7.0 + vs)), "w": 4.0 if q % 3 == 0 else 2.5,
			"col": Color(0.95, 0.95, 0.9), "life": tr * (0.6 + 0.4 * PF.h(q + 11.0)), "delay": (0.16 + 0.03 * PF.h(q + 13.0 + vs)) * ks, "v": dv * spd * (0.9 + 0.4 * PF.h(q + 17.0))})
	if v3:   # 拳风卷起的逐帧烟尘：前方扇形里五团、由近到远依次冒、往前推（代替灰点粒子）
		for q in 5:
			var hq: float = PF.h(vs * 3.0 + q)
			var dq := Vector2.from_angle(fa + (float(q) / 4.0 - 0.5) * 1.6 * half + (hq - 0.5) * 0.2)
			PF.dust(u, org + dq * R * (0.3 + 0.35 * hq), 200.0 + 80.0 * hq, (0.16 + 0.04 * q) * ks, vs + q, dq * (90.0 + 60.0 * hq), Color(1.0, 0.95, 0.88))
	else:
		PF.particles(u, org + fw * R * 0.35, 160, "ult_burst_s", [Color(1.0, 0.95, 0.85)], 0.16 * ks, vs, R * 0.35)
	a["vs"] = vs
	a["beats"] = [[float(a.t) + 0.0, R * 0.3, 0], [float(a.t) + 0.18 * ks, R * 0.55, 1], [float(a.t) + 0.36 * ks, R * 0.8, 2], [float(a.t) + 0.54 * ks, R * 1.0, 3]]
	if a.get("cone", false):
		a["beat_fan"] = [fa, half]
	PF.aftershock(u, org + fw * R * 0.4, R * 0.6, 3.0 + vs, 0.84, 10)

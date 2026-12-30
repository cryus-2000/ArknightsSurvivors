## docs/415 第 5 步：mizuki 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const MZP = preload("res://scripts/run/ult_px_mz.gd")   # 水月水母群转平面画面（docs/261 §8；只画）；只有她用，跟着这个文件读


# ================================================================ 水月（§4.12）：水母群——九只海月水母从地底升起，0.5 秒横扫指定方向的半圆 → 抓漏网那一刻一起炸开
## 判定仍是「横扫半圆 → 抓漏网」那两段；画面是水母群（用户 10-30 / 10-31 定，下面「水母群」一节），原来的巨型触手、钻洞、小触手不画

## 半圆半径：§3.2 草案 640（屏内实测只覆盖约 40%），放到 ult/mz_r（700）、扫 200°（两侧各多 10°，免得正侧面漏）；10-30 对齐表扫角再放到 232°
static func _mz_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var R: float = Bal.v("ult/mz_r", 700.0)
	var half: float = deg_to_rad(Bal.v("ult/mz_arc", 232.0)) * 0.5   # 10-30 对齐表 200 → 232°（朝上瞄时右下 350 处精英也扫得到，屏内小怪 43% → 约 50%）
	o.face_to(d.angle())
	o.play_vis_anim("attack")
	var a := {"c": o.pos, "R": R, "a0": d.angle() - half, "span": half * 2.0, "T0": Bal.v("ult/mz_rise", 0.15),
		"T": Bal.v("ult/mz_sweep", 0.5), "seg": {}, "grab": false, "n_grab": 9 if rt == "awaken" else int(Bal.v("ult/mz_grab_n", 6.0)),
		"attach": rt == "bind", "bound": [], "no_ring": true, "heal": 0.0, "mz_hits": []}
	mz_jelly_start(u, a, o.pos, float(a.a0), float(a.span), R)
	return a


static func _mz_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var T0: float = a.T0
	var T: float = a.T
	var a0: float = a.a0
	var span: float = a.span
	mz_jelly_step(u, a, t)
	if t < T0 + T + 0.12:
		if t >= T0:
			var k: float = clampf((t - T0) / T, 0.0, 1.0)
			var ke: float = k * k * (3.0 - 2.0 * k)   # 起扫慢、中段最快、收尾慢
			# 扫过的敌人各吃一次 100%（10-30 对齐表 80% → 100%：原来精英 / Boss 只掉 32% / 6.4%）；被打倒的每只给队长回 0.2% 最大生命（至多 5%）
			for e in u.in_circle(c, R):
				if a.seg.has(int(e.id)):
					continue
				var off: Vector2 = e.pos - c
				var rel: float = fposmod(off.angle() - a0, TAU)
				if rel > span * ke + 0.05 and off.length() >= 60.0:
					continue
				a.seg[int(e.id)] = true
				if a.mz_hits.size() < 60:   # 转平面（docs/261 §8）：记下横扫打中的怪，炸开那一拍补崩解（只画）
					a.mz_hits.append(e)
				var tg: Vector2 = Vector2.from_angle(off.angle() + PI / 2.0)
				_hit(u, a, o, e, Bal.v("ult/mz_sweep_frac", 1.0), {"src": "横扫", "edge": off.length() > R * (1.0 - _edge_w()), "kb": _kb_for(e, tg, 140.0, 60.0), "pre": true})   # 水母群：冲击落在一起炸开那一下
				if e.dead and float(a.heal) < 0.05:
					a.heal = float(a.heal) + 0.002
					g.combat.heal(g.max_hp * 0.002, "终结技", "mizuki")
		return false
	if not a.grab:
		a.grab = true
		a["hf"] = true   # 冲击帧：水母一起炸开（用户 10-31）
		u.act["hf"] = true
		mz_jelly_burst(u, a, t)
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
			MZP.ev(u, "bind", {"e": e, "life": 1.2})   # 转平面：像素触手圈（同 S2 缠绕）
			_hit(u, a, o, e, Bal.v("ult/mz_grab_frac", 0.2), {"src": "小触手", "stun": 1.5})
			if not e.dead:
				a.bound.append(e)
		a["grab_t"] = t
	if a.attach and t < float(a.grab_t) + 0.5:   # 病理性依恋：被束缚的敌人拖到水月身边
		for e in a.bound:
			if not e.dead and not e.boss:
				var tp: Vector2 = o.pos + (e.pos - o.pos).normalized() * 70.0
				g.enemies_sys.nudge(e, (tp - e.pos) * 0.2)
	return t >= float(a.grab_t) + (0.5 if a.attach else 0.1)


# ---------------------------------------------------------------- docs/415：由 ult_fx_c.gd 挪来（只她用）
# ================================================================ 水母群
## 半透明发光水母从地底缓缓升起、慢慢飘；到「抓漏网」那一刻所有水母在各自位置一起炸开，然后慢慢飘散淡出（用户 10-31：不贴触手、不收拢）。
## 节奏慢、要美，和别人的大砸大爆反差。水母本身由 ult_px_mz 画成海月水母（docs/261 §8），这里管时间轴、位置、压缩和出声的图形
const MZ_INK := Color(0.12, 0.15, 0.3)


const MZ_JN := 9


static func mz_jelly_start(u, a: Dictionary, c: Vector2, a0: float, span: float, R: float) -> void:
	var vs: float = PF.vseed(u, c)
	a["jl"] = []
	a["jl_vs"] = vs
	for i in MZ_JN:
		var hh: float = PF.h(vs + i * 4.7)
		var ang: float = a0 + span * (float(i) + 0.2 + 0.6 * hh) / MZ_JN
		var p: Vector2 = c + Vector2.from_angle(ang) * R * (0.3 + 0.55 * PF.h(vs + i * 9.1))
		# c 现在的位置、k 压缩比例（1 → 0.4）由 mz_jelly_step 每帧更新；rb 海月水母伞半宽（美术像素），按水母高 105–150 世界像素换算
		a.jl.append({"c": p + Vector2(0, 40), "k": 1.0, "p": p, "ph": hh * TAU, "d0": 0.04 * i + 0.1 * hh, "rb": (105.0 + 45.0 * PF.h(vs + i * 2.2)) / 4.5})
		u.shape({"kind": "circle", "c": p + Vector2(0, 30), "r": 26.0, "col": FC.NOCOL, "fill": 0.45, "life": 0.8, "delay": 0.04 * i, "layer": "back"})   # 冒出的地面暗斑（出声 rise）
		PF.particles(u, p + Vector2(0, 30), 20, "ult_burst_s", [MZ_INK], 0.04 * i, vs + i, 50.0)
	# 用户 10-31：不贴触手、不收拢；到原「抓漏网」时刻全部水母在各自位置一起炸开（顿帧 + 冲击帧）
	a["jl_c1"] = float(a.T0) + float(a.T) + 0.12
	a["jl_dim"] = {"kind": "circle", "c": c, "r": 2600.0, "col": Color(0.0, 0.01, 0.03), "fill": 0.0, "hold": true, "life": 9.0}   # 压缩时全屏渐暗（蓄力反差）
	u.shape(a.jl_dim)
	MZP.ev(u, "start", {"a": a})


## 每帧：水母缓升 + 上下漂；炸开前 0.45 秒各自往里压缩、全屏渐暗（用户 10-31「参考上一稿的压缩爆炸」）
static func mz_jelly_step(u, a: Dictionary, t: float) -> void:
	if a.has("jl_burst"):
		return   # 已经一起炸开
	var kp: float = clampf((t - (float(a.jl_c1) - 0.45)) / 0.45, 0.0, 1.0)
	a.jl_dim.fill = 0.5 * kp * kp
	a.jl_dim.age = 0.0
	for j in a.jl:
		var k: float = clampf((t - float(j.d0)) / 0.55, 0.0, 1.0)
		var ke: float = 1.0 - (1.0 - k) * (1.0 - k)
		j.c = Vector2(j.p) + Vector2(0, 40.0 * (1.0 - ke) + 5.0 * sin(t * 2.2 + float(j.ph)))
		j.k = lerpf(1.0, 0.4, kp * kp)
		if kp > 0.0:   # 压缩：每只一圈环，为的是出声（compress），画出来只剩几粒深色碎点；往里收的细环和光点由 ult_px_mz 画
			if not j.has("ring"):
				j["ring"] = {"kind": "ring", "c": j.c, "r": 90.0, "w": 4.0, "col": FC.NOCOL, "hold": true, "life": 2.0}
				u.shape(j.ring)
			j.ring.c = j.c
			j.ring.r = lerpf(95.0, 18.0, kp)


## 抓漏网那一刻：所有水母在各自位置同时炸开（用户 10-31「水母一起炸开」）——伞盖一鼓进冲击帧剪影 → 每只一团青紫粒子爆 + 碎环 + 水沫，
## 中心大灯；顿帧 / 冲击帧由框架 impact 给（调用方先把 hf 打开、横扫标 pre，冲击落在这一下）
static func mz_jelly_burst(u, a: Dictionary, t: float) -> void:
	var cA: Color = MZP.CY
	var cB: Color = MZP.AC
	var fx_end: Dictionary = {"life": MZP.END_T, "fade": MZP.FADE_T, "fade_q": true}   # 11-06 用户「末尾那个要不要加个渐变消失」：粒子云不再一齐消失
	a["jl_burst"] = t
	var vs: float = float(a.jl_vs) + 77.0
	var R: float = float(a.R)
	var sum := Vector2.ZERO
	for i in a.jl.size():
		var p: Vector2 = a.jl[i].c
		sum += p
		a.jl[i].ring.max = 0.0
		var hh: float = PF.h(vs + i * 3.1)
		u.shape({"kind": "circle", "c": p, "r": 34.0, "col": FC.NOCOL, "fill": 0.85, "life": 0.07})   # 每只的爆闪（≤ 0.9；出声 pop）
		PF.particles(u, p, 600, "ult_burst", [cA, cB], 0.0, vs + i, 190.0 + 90.0 * hh, fx_end)
		PF.particles(u, p, 40, "ult_burst_s", [MZP.CYL], 0.0, vs + i * 7.0, 70.0, fx_end)
		u.light(p, 110.0, Color(0.3, 0.55, 0.62), 0.25)   # docs/429 第 5 项：每只的水沫颗粒（grain water）和余烬（ult_ember）删了
	var ctr: Vector2 = sum / maxf(1.0, float(a.jl.size()))
	a.jl_dim.max = 0.0   # 压暗一下撤掉：暗 → 亮的反差就是冲击
	u.g.vfx.stop(Bal.v("ult/mz_burst_stop", 0.16), "ult", true)
	u.shape({"kind": "ring", "c": ctr, "r": R * 1.05, "r1": 60.0, "w": 10.0, "col": FC.NOCOL, "life": 0.55, "frag": true})   # 群心大冲击波（出声 burst）
	u.light(ctr, R * 0.6, Color(0.22, 0.42, 0.48), MZP.END_T)   # 照地光跟粒子云一起慢慢减弱（同长）
	MZP.ev(u, "burst", {"c": ctr, "hits": a.mz_hits})
	u.light(ctr, R * 1.1, Color(0.3, 0.55, 0.62), 0.4)
	u.shake(3.0, 0.15)

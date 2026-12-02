## docs/415 第 5 步：kaltsit 的终结技招式（由 ult_moves.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves.gd"


## 10-30 用户「太快了，突然就炸了，不知道发生了什么」返工：Mon3tr 本体（真召唤物，leap 帧条 + 残影）跃到落点 ult/ka_leap（0.28–0.5 秒，按距离）→
## 落地蓄力 ult/ka_wind（0.6 秒，不伤害）：地面预警圈（实线外圈 + 由外往里收的光圈 + 往中心聚的光点 + 淡色危险区）、Mon3tr 身上聚能光团越长越大、震屏渐强 →
## 爆点（「Mon3tr，就在这」）：Mon3tr 身上白芯爆闪 → 从它脚下扩出整圈冲击环 + 放射斩光 + 掀起的地块（带重力）+ 碎屑 / 大灯，同时它解体（8 秒后照旧重构）；
## 三圈熔毁伤害与原来一致（每圈 ult/ka_ring 份、合计 cap 1），只是整体推后到蓄力之后；冲击帧（顿帧 + 慢放）由第一圈命中自动触发，碎裂冲击波改由这里在落点画（no_ring）
const KA_COL := Color(0.35, 0.95, 0.85)


const KA_HOT := Color(1.0, 0.35, 0.2)


static func _ka_start(u, o, aim: Vector2) -> Dictionary:
	var rt := _route(o)
	var sc: float = Bal.v("ult/ka_r", 580.0) / 460.0 * (400.0 / 460.0 if rt == "melt" else 1.0)
	var m3 = _ka_m3(o)
	var p0: Vector2 = m3.pos if m3 != null else o.pos
	var c: Vector2 = aim if aim != Vector2.INF else o.pos
	var cd: float = clampf(p0.distance_to(c) / Bal.v("ult/ka_leap_v", 1400.0), Bal.v("ult/ka_leap", 0.28), 0.5)
	var wind: float = Bal.v("ult/ka_wind", 0.6)
	if m3 != null:
		_ka_leap(o, m3, c, cd, cd + wind + 0.2)   # 跃过去后原地蓄力（不出手、不跟人），爆点时解体
	o.play_vis_anim("attack")
	o.face_to((c - o.pos).angle())
	# 三圈都是实心圆、由内往外依次炸：每圈对圈内敌人打 ult/ka_ring（0.6）份预算，每名敌人合计至多 1 份（cap / fr）——
	# 小怪在它所在的最内一圈就倒（不再只有内两圈打得死）；精英 / Boss 第一下就吃满 1 份（docs/198 §3.4 对齐，10-30）
	var kf: float = Bal.v("ult/ka_ring", 0.6)
	var rs: Array = [180.0 * sc, 320.0 * sc, 460.0 * sc]
	var a := {"k": "kaltsit", "cap": 1.0, "fr": {}, "p0": p0, "c": c, "cd": cd, "wind": wind, "rs": rs, "fs": [kf, kf, kf], "sc": sc,
		"ring": 0, "segs": [{}, {}, {}], "push": {}, "prev": p0, "had": m3 != null, "m3": m3, "shell": rt == "shell", "no_ring": true,
		"rebuild_t": 0.0 if rt == "melt" else Bal.v("ult/ka_gone", 8.0), "melt_t": -1.0, "back": false, "ci_t": 0.0, "fx": []}
	return a


## Mon3tr 跃到落点：直接写召唤物的 dash 状态（同精英化段的跃回，ob_elite._el_dash_start 的字段）——位移 / leap 帧条 / 残影都由召唤物自己画；
## dash 期间召唤物不选目标、不出手（end = 蓄力结束后再留 0.2 秒兜底，正常在爆点就解体了）
static func _ka_leap(o, s: Dictionary, to: Vector2, dur: float, hold: float) -> void:
	if not s.has("ak"):
		return
	s["dash"] = {"k": "leap", "from": s.pos, "to": to, "t": 0.0, "t0": 0.0, "dur": dur, "end": hold, "h": 80.0, "h_now": 0.0, "land": {}, "done": false, "hist": []}
	s.act = hold
	s.fire = -1.0
	s.pend = []
	if absf(to.x - s.pos.x) > 2.0:
		s.face = signf(to.x - s.pos.x)
		s.flip_t = o.g.t
	s.ak = "leap"
	s.at = 0.0


static func _ka_alive(a: Dictionary) -> bool:
	var m3 = a.m3
	return m3 != null and not m3.get("gone", false)


static func _ka_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var cd: float = a.cd
	var c: Vector2 = a.c
	var rs: Array = a.rs
	var R: float = float(rs[2])
	if t < cd:   # 跃过去：Mon3tr 本体在飞（召唤物自己画），这里补一道青绿能量拖尾；冲锋路径撞开小怪（不伤害）
		var k: float = t / cd
		var p: Vector2 = a.m3.pos if _ka_alive(a) else Vector2(a.p0).lerp(c, 1.0 - (1.0 - k) * (1.0 - k))
		for e in u.in_band(a.prev, p, 50.0):
			if e.elite or e.boss or a.push.has(int(e.id)):
				continue
			a.push[int(e.id)] = true
			var dv: Vector2 = (p - Vector2(a.prev)).normalized().orthogonal()
			if dv.dot(e.pos - p) < 0.0:
				dv = -dv
			g.enemies_sys.apply_kb(e, dv * _kb_v(90.0))
		var hy: Vector2 = Vector2(0, -40.0 - 80.0 * sin(k * PI)) if _ka_alive(a) else Vector2.ZERO
		u.shape({"kind": "line", "a": Vector2(a.prev) + Vector2(0, -40.0), "b": p + hy, "w": 9.0, "col": KA_COL, "life": 0.22})
		if not _ka_alive(a):
			u.shape({"kind": "circle", "c": p, "r": 20.0, "col": KA_COL, "fill": 0.9, "life": 0.05})
		u.grain("mote_up", p + hy, (Vector2(a.prev) - p).normalized(), KA_COL, 2)
		# 落点预警从起跳就开始淡淡亮起（让人先看见「要砸到哪」）
		if not a.has("warn"):
			a["warn"] = _ka_keep(u, a, {"kind": "ring", "c": c, "r": R, "w": 6.0, "col": KA_COL, "solid": true, "life": 9.0, "layer": "back"})
			a["zone"] = _ka_keep(u, a, {"kind": "circle", "c": c, "r": R, "col": KA_COL.darkened(0.55), "fill": 0.0, "life": 9.0, "layer": "back"})
			a["inner"] = _ka_keep(u, a, {"kind": "circle", "c": c, "r": float(rs[0]), "col": KA_HOT.darkened(0.3), "fill": 0.0, "life": 9.0, "layer": "back"})
		_ka_warn(a, k * 0.35, t)
		a.prev = p
		return false
	var wind: float = a.wind
	var t1: float = cd + wind
	if t < t1:   # 落地蓄力：不伤害；地面预警越来越亮、光往落点收、Mon3tr 身上聚能
		var kw: float = (t - cd) / wind
		var core: Vector2 = (a.m3.pos if _ka_alive(a) else c) + Vector2(0, -38.0)
		if not a.get("charged", false):
			a["charged"] = true
			# 落地：一圈尘、轻震，熔毁蓄力帧条（fx_ult_kaltsit_melt_front charge 0–2）铺满蓄力时长
			u.strip("fx_ult_kaltsit_melt_front", c, {"o": Vector2(192, 192), "seg": [0, 2], "fps": 3.0 / wind, "life": t1 - t, "sc": float(a.sc)})
			_ring(u, c, 150.0, 30.0, KA_COL.lerp(Color.WHITE, 0.4), 0.3, 8.0)
			u.grain("bfx_dust", c, Vector2.UP, Color(0.75, 0.8, 0.8), 10)
			u.shake(3.0, 0.15)
			a["aura"] = _ka_keep(u, a, {"kind": "ring", "c": core, "r": 40.0, "w": 4.0, "col": KA_COL.lerp(Color.WHITE, 0.3), "solid": true, "life": 9.0})   # 罩住 Mon3tr 本体的聚能圈（不盖住它）
			a["glow"] = _ka_keep(u, a, {"kind": "circle", "c": core, "r": 8.0, "col": KA_COL, "fill": 0.45, "life": 9.0})
			a["hot"] = _ka_keep(u, a, {"kind": "circle", "c": core, "r": 4.0, "col": Color(0.9, 1.0, 0.97), "fill": 0.95, "life": 9.0})
			if _ka_v2(u):   # 蓄力压暗：落点一大片地面渐暗
				a["v2"] = true
				a["dark"] = _ka_keep(u, a, {"kind": "circle", "c": c, "r": R * 1.12, "col": Color(0.0, 0.01, 0.02), "fill": 0.0, "life": 9.0, "layer": "back"})
		var pul: float = 1.0 + 0.15 * sin(t * (30.0 + 40.0 * kw))
		a.glow.c = core
		a.glow.r = lerpf(8.0, 36.0, kw * kw) * pul
		a.hot.c = core + Vector2(0, -6.0)
		a.hot.r = lerpf(4.0, 13.0, kw) * pul
		a.aura.c = core
		a.aura.r = lerpf(58.0, 42.0, kw) * (1.0 + 0.06 * sin(t * 45.0))
		a.aura.w = lerpf(3.0, 6.0, kw)
		for s in [a.glow, a.hot, a.aura]:
			s.age = 0.0
		_ka_warn(a, 0.35 + 0.65 * kw, t)
		if a.has("dark"):
			a.dark.fill = 0.65 * kw
			a.dark.age = 0.0
		# 收光：越到后面越密（0.14 → 0.06 秒一道），外圈往落点收的光圈 + 光点
		if t >= float(a.ci_t):
			a.ci_t = t + lerpf(0.14, 0.06, kw)
			var j: int = int(t * 100.0)
			u.shape({"kind": "ring", "c": c, "r": 24.0, "r1": R * lerpf(0.95, 0.6, kw), "w": 6.0, "col": KA_COL.lerp(Color.WHITE, 0.3 if j % 2 == 0 else 0.0), "solid": true, "life": 0.3, "layer": "back"})
			for m in 8:
				var dv := Vector2.from_angle(float(m) * TAU / 8.0 + float(j) * 0.37)
				u.grain("mote_in", c + dv * R * 0.8, -dv, KA_COL if m % 2 == 0 else Color(0.9, 1.0, 0.97), 2)
			u.light(core, lerpf(80.0, 260.0, kw), KA_COL, 0.16)
		u.shake(1.0 + 3.0 * kw, 0.12)
		return false
	while int(a.ring) < 3 and t >= t1 + 0.15 * float(a.ring):
		var i: int = int(a.ring)
		var r0: float = 0.0 if i == 0 else float(rs[i - 1])
		if i == 0:
			_ka_blast(u, a, o)
		var opt := {"src": "熔毁", "big": 1.0}
		if i == 0:
			opt["stun"] = Bal.v("ult/ka_stun", 1.0)
		_hit_circle(u, a, o, c, float(rs[i]), float(a.fs[i]), a.segs[i], opt, R)
		var col: Color = KA_HOT.lerp(Color.WHITE, 0.5 - 0.2 * i)
		_ring(u, c, float(rs[i]), maxf(30.0, r0), col, 0.35, 10.0 - 2.0 * i)
		if a.get("v2", false):   # v2：不再画同心炽热实线 + 弧段裂纹；沿圈地块隆起，最外圈尘土墙外推 + 余震
			_ka_ring_v2(u, c, float(rs[i]), i, R)
		else:
			# 每圈：沿圈一道连续的炽热实线（程序画，整圈不断）+ 一圈掀起的地块；裂纹帧条（fx_ult_kaltsit_crack_back，地面层）只作点缀
			u.shape({"kind": "ring", "c": c, "r": float(rs[i]), "w": 9.0 - 2.0 * i, "col": KA_HOT.lerp(Color(1.0, 0.85, 0.5), 0.4), "solid": true, "life": 0.55, "layer": "back"})
			_arc(u, "fx_ult_kaltsit_crack_back", c, float(rs[i]), {"layer": "back", "fps": 14.0, "life": 0.7})
			_ka_chunks(u, c, float(rs[i]), 6 + 2 * i, i)
		if i > 0:
			u.shake(5.0 - 1.0 * i, 0.2)
		if i == 0 and a.shell:
			u.team_buff("ult:kaltsit_shell", Bal.v("ult/ka_shell_t", 5.0), [[&"dmg_taken", "mult", Bal.v("ult/ka_shell", 0.7)]])
		a.ring = i + 1
		if a.ring == 3:
			a.melt_t = t
	if int(a.ring) < 3:
		return false
	_fx_end(u, a)
	if float(a.rebuild_t) <= 0.0:
		_m3_back(u, o, true)
	else:   # 动作到最后一圈就结束（下一次终结技不用等 8 秒）；重构由 tick_bg 每帧看点
		o.set_meta("ult_m3_back", u.g.t + float(a.rebuild_t))
		o.set_meta("ult_m3_heal", true)
	return true


static func _ka_keep(u, a: Dictionary, s: Dictionary) -> Dictionary:
	u.shape(s)
	a.fx.append(s)
	return s


## 地面预警（k 0..1 越来越亮；后段闪烁加快）
static func _ka_warn(a: Dictionary, k: float, t: float) -> void:
	if not a.has("warn"):
		return
	var fl: float = 0.75 + 0.25 * sin(t * lerpf(12.0, 40.0, k))
	a.warn.col = Color(KA_COL, 1.0)
	a.warn.w = lerpf(4.0, 9.0, k)
	a.zone.fill = lerpf(0.06, 0.22, k) * fl
	a.inner.fill = lerpf(0.0, 0.3, k * k) * fl
	for s in [a.warn, a.zone, a.inner]:
		s.age = 0.0


## 爆点：Mon3tr 身上白芯爆闪 → 它脚下扩出整圈冲击环 + 放射斩光 + 掀起的地块 + 碎屑 / 大灯；Mon3tr 解体（8 秒后照旧重构）
static func _ka_blast(u, a: Dictionary, o) -> void:
	var c: Vector2 = a.c
	var R: float = float(a.rs[2])
	var core: Vector2 = (a.m3.pos if _ka_alive(a) else c) + Vector2(0, -38.0)
	for key in ["glow", "hot", "aura", "dark"]:
		if a.has(key):
			u.shapes.erase(a[key])
			a.fx.erase(a[key])
	if a.has("warn"):   # 预警圈闪白后淡掉
		a.warn.col = Color.WHITE
		a.warn.age = 0.0
		a.warn.max = 0.18
		a.fx.erase(a.warn)
		for key in ["zone", "inner"]:
			u.shapes.erase(a[key])
			a.fx.erase(a[key])
	if _ka_alive(a):
		o.ObSummon._sm_end(o, a.m3, "leave")   # Mon3tr 炸开用掉：8 秒内不在场（不执行 on_expire）
		o.set_meta("ult_m3_back", u.g.t + 9.0)   # 兜底：动作被中途清掉时，下次任何人放终结技会补回 Mon3tr
	if a.get("v2", false):
		var n0: int = u.shapes.size()
		_ka_blast_v2(u, c, core, R)
		if Bal.v("ult/ka_fx_v3", 1.0) > 0.0:   # 打击感（10-31）：红色粒子爆炸进冲击帧剪影 + 顿帧；Mon3tr 不加烟团（用户 10-30）
			PF.hf_since(u, n0)
			PF.hf_on(u, a)
			u.g.vfx.stop(Bal.v("ult/ka_hitstop", 0.12), "ult", true)
		u.light(core, R * 0.9, KA_RED, 0.6)
		u.light(c, 300.0, Color(1.0, 0.55, 0.45), 0.25)
		u.shake(9.0, 0.4)
		return
	# 白芯爆闪（Mon3tr 身上）+ 青绿外焰
	u.shape({"kind": "circle", "c": core, "r": 150.0, "col": KA_COL, "fill": 0.55, "life": 0.18})
	u.shape({"kind": "circle", "c": core, "r": 78.0, "col": Color(0.95, 1.0, 0.98), "fill": 1.0, "life": 0.12})
	u.shape({"kind": "circle", "c": c, "r": float(a.rs[0]), "col": KA_HOT, "fill": 0.35, "life": 0.2, "layer": "back"})
	# 从落点扩出去的整圈冲击环（实线，0.25 秒扩到外圈）+ 紧跟一圈碎裂冲击
	u.shape({"kind": "ring", "c": c, "r": R, "r1": 40.0, "w": 15.0, "col": Color(0.9, 1.0, 0.97), "solid": true, "life": 0.5})
	u.shape({"kind": "ring", "c": c, "r": R * 1.08, "r1": 30.0, "w": 10.0, "col": KA_COL, "life": 0.7, "delay": 0.05})
	for m in 14:   # 放射斩光
		var dv := Vector2.from_angle(TAU * float(m) / 14.0 + 0.15)
		u.shape({"kind": "blade", "a": c + dv * 50.0, "b": c + dv * (180.0 + 40.0 * float(m % 3)), "w": 11.0, "col": Color(0.9, 1.0, 0.97), "glow": KA_COL if m % 2 == 0 else KA_HOT,
			"life": 0.3, "v": dv * 950.0})
	_ka_chunks(u, c, 60.0, 10, 7)
	u.debris(c, KA_COL, 3)
	u.debris(c, KA_HOT, 3)
	u.light(core, R * 0.8, KA_COL, 0.6)
	u.light(c, 260.0, Color(1.0, 0.95, 0.85), 0.25)
	for m in 12:
		var dq := Vector2.from_angle(TAU * float(m) / 12.0)
		u.grain("bfx_burst", c + dq * 40.0, dq, KA_COL if m % 2 == 0 else KA_HOT, 8)
		u.grain("bfx_dust", c + dq * 120.0, dq, Color(0.7, 0.75, 0.75), 4)
	u.shake(9.0, 0.4)


## ---------------- 爆点 v2（ult/ka_blast_v2，缺省 1；0 = 程序画白圈 + 放射斩光版。pixfx 技能，docs/199 §7.7）
## 蓄力时落点一片地面渐暗（压暗）+ 预兆细裂纹 → 爆点：压暗撤掉、pixgen 红色大爆炸（fx_ka_blast，白亮 → 暗色余烬、缓出放大）+ 细实线冲击环扩到外圈
## 用户 10-30 两轮：「m3 的爆炸用红色比较好」→「都改成全红色，不需要裂地，更突出红色的粒子爆炸感」：不画裂网 / 预兆裂纹 / 尘土墙，
## 每圈沿圈接连炸几团小红爆 + 红色颗粒 / 火星→ 每圈地块隆起、最外圈尘土墙外推 + 余震碎石。三圈判定 / 时序 / 伤害不动
const KA_RED := Color(0.9, 0.16, 0.12)


static func _ka_v2(u) -> bool:
	return Bal.v("ult/ka_blast_v2", 1.0) > 0.0


static func _ka_blast_v2(u, c: Vector2, core: Vector2, R: float) -> void:
	# 用户 10-30 第七轮：「Mon3tr 不是爆炸物也不是纯生物，做成粒子爆炸就可以」——不放烟团 / 血肉 / 散落小爆：
	# 红白爆闪 → 三层红色粒子帧条（fx_px_burst，预烘焙）错开 0.05 秒从核心叠着迸开、由大到小（外层先到外圈）+ 一层近爆密核 + 一道红环 + 落地余烬
	var vs: float = PF.vseed(u, core)
	u.shape({"kind": "circle", "c": core, "r": 80.0, "col": Color(1.0, 0.32, 0.28), "fill": 0.95, "life": 0.07})
	var reds := [Color(0.95, 0.07, 0.07), Color(1.0, 0.14, 0.12), Color(0.8, 0.04, 0.06)]   # 用户 10-30「更红一点，现在像橙色」：去掉橙调
	for l in 3:
		PF.particles(u, core, 300, "ult_burst", [reds[l]], 0.05 * l, vs + l * 11.0, R * (0.9 - 0.18 * l))
	PF.particles(u, core, 100, "ult_burst_s", [Color(1.0, 0.2, 0.16)], 0.02, vs + 40.0, 150.0)
	u.shape({"kind": "ring", "c": c, "r": R, "r1": 40.0, "w": 8.0, "col": Color(0.95, 0.3, 0.22), "life": 0.5})
	u.spark(core, Color(1.0, 0.18, 0.14), 14, 40.0)
	u.light(core, R * 0.9, KA_RED, 0.5)


## 每圈：v2 不再沿圈散小爆（像烟花），只在圈上扬一圈尘（尘土墙预审报拼接感，去掉）
static func _ka_ring_v2(u, c: Vector2, r: float, i: int, R: float) -> void:
	for q in 8:
		var dq := Vector2.from_angle(TAU * (q + PF.h(q + i)) / 8.0)
		u.grain("bfx_dust", c + dq * r, dq, Color(0.5, 0.42, 0.4), 3)
	if i == 0:
		u.light(c, R * 0.7, KA_RED, 0.4)


## 掀起的地块：沿半径 r 的圈抛出 n 块碎岩（带重力，往外上方飞、转着落下）
static func _ka_chunks(u, c: Vector2, r: float, n: int, seed0: int) -> void:
	for m in n:
		var h: float = fposmod(float(m * 7 + seed0 * 13) * 0.618, 1.0)
		var dv := Vector2.from_angle(TAU * (float(m) + h * 0.5) / float(n) + float(seed0) * 0.4)
		var p: Vector2 = c + dv * r
		u.shape({"kind": "rock", "c": p, "r": 9.0 + 9.0 * h, "col": Color(0.24, 0.27, 0.3), "glow": KA_HOT if seed0 % 2 == 0 else KA_COL, "seed": float(m + seed0 * 11),
			"rot": h * TAU, "spin": (h - 0.5) * 9.0, "v": dv * (160.0 + 160.0 * h) + Vector2(0, -360.0 - 200.0 * h), "grav": 1500.0, "hold": true, "life": 0.6 + 0.2 * h})
	u.grain("bfx_dust", c, Vector2.UP, Color(0.7, 0.72, 0.72), 3)

## docs/415 第 5 步：exusiai 的终结技招式（由 ult_moves.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves.gd"

const UPX = preload("res://scripts/run/ult_px_exusiai.gd")   # 能天使终结技转平面（docs/262 §11，ult/px_plane，只画）：原画面照旧，最大那一下叠冲击环 / 照地光 / 崩解 / 粒子云   # docs/415：只有她用，跟着这个文件读


# ================================================================ 能天使（§4.2）：自动锁定半径 ult/ex_r，2.5 秒 24 发 / 秒爆裂弹
## 10-30 用户「现在看不出来」返工：她本人双枪举起、左右两侧枪口火光常亮、每发在枪口闪；锁定目标套红金锁定框（菱形框 + 金环，跟着目标走）；
## 爆裂弹爆点加大加亮，同一发的溅射之间有短连锁闪线（10-30 第二轮：相邻两发之间的长连线、整条长曳光已删，改成一颗颗在飞的子弹，见 _ex_bullet）；曳光加粗、红金两色交替；锁定的都打完后剩余发数打圈内空地（只有画面），
## 持续期间满屏都是她的弹道与爆炸。锁定半径 480 → ult/ex_r（505 → 545，10-30 §3.4 对齐：均匀场景小怪倒下 44 → 51%；聚怪由 ult/ex_tgt 目标上限压在 75% 内）：参考场景 500 处那只精英原来锁不上（精英只到 27%）
const EX_RED := Color(0.95, 0.16, 0.2)


const EX_GOLD := Color(1.0, 0.8, 0.28)


const EX_VERM := Color("#f07048")   # 转平面配色对齐（docs/262 §11，ult_brief §9）：原红 (0.95, 0.16, 0.2) 是危险红，换成普攻 / 技能定稿的朱橙


const EX_GOLD2 := Color("#ffd86a")


## 能天使终结技的红 / 金：ult/px_plane 开着时对齐到普攻 / 技能定稿的朱橙 / 金（docs/262），关着照原色
static func _exr() -> Color:
	return EX_VERM if UPX.on() else EX_RED


static func _exg() -> Color:
	return EX_GOLD2 if UPX.on() else EX_GOLD


const EX_MZ := [Vector2(-30.0, -30.0), Vector2(30.0, -30.0)]   # 左右两把枪的枪口（脚底为原点）


static func _ex_start(u, o) -> Dictionary:
	var rt := _route(o)
	var R: float = Bal.v("ult/ex_r", 545.0) * (1.1 if rt == "range" else 1.0)
	var elites: Array = []
	var normals: Array = []
	for e in u.in_circle(o.pos, R):
		if e.elite or e.boss or e.get("part", false):
			elites.append(e)
		else:
			normals.append(e)
	var c: Vector2 = o.pos
	elites.sort_custom(func(x, y): return x.pos.distance_squared_to(c) < y.pos.distance_squared_to(c))
	normals.sort_custom(func(x, y): return x.pos.distance_squared_to(c) < y.pos.distance_squared_to(c))
	# 演出时长统一（段表 dur，docs/216 §7 v2）：射速节拍不变、扫射时长缩短，总发数 / 每名精英的发数按比例减，
	# 每名精英合计份额不变（每发 1/ne）；普通目标多于剩余发数时本来就一发分几颗（_ex_land），覆盖面照旧
	var dur0: float = Bal.v("ult/ex_dur", 2.5)
	var dur: float = clampf(u.seg("exusiai", "dur", dur0), 0.5, dur0)
	var kd: float = dur / maxf(0.01, dur0)
	var ne: int = maxi(2, roundi(Bal.v("ult/ex_elite_shots", 7.0) * kd))
	var cap: int = maxi(12 + ne, roundi(Bal.v("ult/ex_cap", 60.0) * kd))
	var eq: Array = []
	for e in elites:
		for k in ne:
			if eq.size() < cap - 12:   # 至少留 12 发给普通目标
				eq.append(e)
	# 锁定标记（fx_ult_exusiai_lock_orbit 放大 1.5 倍、调成红金 + 程序菱形框 + 金环）：精英 / Boss 先、再按距离挑普通目标，至多 ult/ex_lock_fx（24）个
	var locks: Array = []
	var lk_cap: int = int(Bal.v("ult/ex_lock_fx", 24.0))
	for e in elites + normals:
		if locks.size() >= lk_cap:
			break
		var sc: float = clampf((float(e.get("r", 14.0)) + 10.0) / 24.0, 0.8, 3.0) * 1.5
		var s: Dictionary = u.strip("fx_ult_exusiai_lock_orbit", e.pos, {"o": Vector2(48, 48), "f": 0, "sc": sc, "life": dur + 0.5, "col": Color(1.0, 0.72, 0.55)})
		var fr: Array = []
		for j in 4:
			fr.append(_ex_keep(u, {"kind": "line", "a": e.pos, "b": e.pos, "w": 4.0 if not (e.elite or e.boss) else 6.0, "col": _exr(), "life": dur + 0.5}))
		fr.append(_ex_keep(u, {"kind": "ring", "c": e.pos, "r": 20.0, "w": 3.0, "col": _exg(), "life": dur + 0.5, "solid": true}))
		locks.append({"e": e, "out": -1.0, "s": s, "fr": fr, "h": float(e.get("r", 14.0)) + (26.0 if (e.elite or e.boss) else 16.0), "i": locks.size()})
	# 出手：双枪举起（两侧往上斜举的白芯金光 + 枪口火光亮起）、脚下一道红金光柱、锁定圈从她身上扩出去
	o.play_vis_anim("attack")
	for k in 2:
		var mz: Vector2 = c + EX_MZ[k]
		var up: Vector2 = Vector2(-0.55 if k == 0 else 0.55, -1.0).normalized()
		if not UPX.on():   # 转平面：两道斜举光刃（一对翅膀）换成头顶大光环（UPX.halo，循环到扫射结束）
			u.shape({"kind": "blade", "a": mz - up * 10.0, "b": mz + up * 120.0, "w": 10.0, "col": _exg().lerp(Color.WHITE, 0.3), "glow": _exr(), "grow": 0.08, "life": 0.4})
		u.shape({"kind": "circle", "c": mz, "r": 30.0, "col": _exg(), "fill": 0.9, "life": 0.25})
		u.grain("bul_spawn", mz, up, _exg(), 10)
		u.light(mz, 150.0, _exg(), 0.4)
	u.shape({"kind": "band", "a": c + Vector2(0, 10), "b": c + Vector2(0, -300), "w": 60.0, "col": _exr(), "fill": 0.35, "life": 0.35})
	u.shape({"kind": "band", "a": c + Vector2(0, 10), "b": c + Vector2(0, -300), "w": 24.0, "col": _exg(), "fill": 0.7, "life": 0.25})
	u.grain("mote_up", c, Vector2.UP, _exg(), 14)
	_ring(u, c, R, 40.0, _exr(), 0.5, 8.0)
	if UPX.on():
		UPX.halo(u, o, dur)
	_ring(u, c, R, 60.0, _exg(), 0.6, 4.0, 0.06)
	u.shake(4.0, 0.2)
	# 枪口火光（持续期间常亮，每发闪一下）
	var mzf: Array = []
	for k in 2:
		mzf.append(_ex_keep(u, {"kind": "circle", "c": c + EX_MZ[k], "r": 16.0, "col": _exg(), "fill": 0.75, "life": dur + 0.2}))
	return {"k": "exusiai", "R": R, "mult": 0.9 if rt == "range" else 1.0, "rico": rt == "ricochet", "eq": eq, "ne": ne,
		"normals": normals, "done": {}, "fired": 0, "ncap": cap, "nhit": 0, "tcap": int(Bal.v("ult/ex_tgt", 100.0)), "dur": dur, "rate": Bal.v("ult/ex_rate", 24.0), "ring_t": 0.5,
		"locks": locks, "lk_done": {}, "bt": [], "mzf": mzf, "fx": mzf.duplicate(), "no_ring": true, "bul": [], "hitd": {}, "pt": 0.0}


## 跟着动的程序图形（锁定框、枪口火光）：每帧改位置、age 拨回 0 保持不透明；收掉时改成短寿命自然淡出
static func _ex_keep(u, s: Dictionary) -> Dictionary:
	u.shape(s)
	return s


static func _ex_drop(s: Dictionary, fade: float) -> void:
	s.age = 0.0
	s.max = fade


## 锁定框一帧：菱形四条边绕目标慢转、金环呼吸；精英 / Boss 框更大更粗
static func _ex_frame(lk: Dictionary, t: float) -> void:
	var p: Vector2 = lk.s.c
	var h: float = float(lk.h) * (1.0 + 0.08 * sin(t * 14.0 + float(lk.i)))
	var rot: float = t * 1.6 + float(lk.i) * 0.4
	var fr: Array = lk.fr
	for j in 4:
		var s: Dictionary = fr[j]
		s.a = p + Vector2.from_angle(rot + TAU * j / 4.0) * h
		s.b = p + Vector2.from_angle(rot + TAU * (j + 1) / 4.0) * h
		s.age = 0.0
	var rg: Dictionary = fr[4]
	rg.c = p
	rg.r = h * 0.62
	rg.age = 0.0


## 锁定标记推进：start 0–3 锁上 → loop 4–5 保持（跟着目标走）→ 被打到（精英：最后一发打完）/ 目标倒下 / 扫射结束 → out 6–7 碎掉（框同时闪白散开）
static func _ex_locks(u, a: Dictionary) -> void:
	var t: float = a.t
	for k in range(a.locks.size() - 1, -1, -1):
		var lk: Dictionary = a.locks[k]
		var e: Dictionary = lk.e
		var s: Dictionary = lk.s
		if not e.dead:
			s.c = e.pos
		if float(lk.out) < 0.0 and (e.dead or a.hitd.has(int(e.id)) or a.lk_done.has(int(e.id)) or t >= float(a.dur)):
			lk.out = t
			_ex_break(u, lk)
		if float(lk.out) >= 0.0:
			var j: int = int((t - float(lk.out)) * 24.0)
			if j >= 2:
				u.shapes.erase(s)
				a.locks.remove_at(k)
				continue
			s.f = 6 + j
		else:
			var j2: int = int(t * 24.0)
			s.f = j2 if j2 < 4 else 4 + (j2 - 4) % 2
			_ex_frame(lk, t)


## 框碎：四条边往外飞散淡出 + 金环闪白
static func _ex_break(u, lk: Dictionary) -> void:
	var p: Vector2 = lk.s.c
	for j in 4:
		var s: Dictionary = lk.fr[j]
		_ex_drop(s, 0.16)
		s["v"] = ((s.a + s.b) * 0.5 - p).normalized() * 260.0
		s.col = _exg()
	_ex_drop(lk.fr[4], 0.12)
	lk.fr[4].col = _exg().lerp(Color.WHITE, 0.3)
	u.grain("sh_shard", p, Vector2.UP, _exr(), 5)
	lk.fr = []


## 爆裂弹爆点（fx_ult_exusiai_burst_front 放大 + 金色闪光 + 红色冲击环）：同一时刻在场超过 ult/ex_burst_fx（48）个就跳过这一个（只少画、不少打）
static func _ex_burst(u, a: Dictionary, p: Vector2, sc: float) -> void:
	var t: float = a.t
	var bt: Array = a.bt
	while not bt.is_empty() and t - float(bt[0]) >= 0.2:
		bt.pop_front()
	if bt.size() >= int(Bal.v("ult/ex_burst_fx", 48.0)):
		return
	bt.append(t)
	u.strip("fx_ult_exusiai_burst_front", p, {"o": Vector2(64, 64), "sc": sc * 1.5})
	if UPX.on():   # 转平面（docs/262 §11）：原爆点照旧，上面叠一层闪烁粒子云（朱橙 / 金，加强原版的粒子云）
		UPX.cloud(u, p + Vector2(0, -12), int(a.fired) * 7 + bt.size(), 30.0, 30)
	if not UPX.on():   # 转平面：平涂实心圆去掉（docs/280），体量交给粒子云
		u.shape({"kind": "circle", "c": p, "r": 46.0 * sc, "col": _exg(), "fill": 0.4 if _ex_v3() else 0.7, "life": 0.1})
	u.shape({"kind": "ring", "c": p, "r": 92.0 * sc, "r1": 20.0, "w": 6.0, "col": _exr(), "life": 0.24})   # 缺省碎裂：一圈红色碎块往外崩
	var i: int = bt.size()
	u.grain("bul_pop", p, Vector2.from_angle(float(int(a.fired)) * 2.39996), _exg() if i % 2 == 0 else _exr(), 7)
	if int(a.fired) % 3 == 0:   # 灯只有 16 盏：每 3 发一盏，火星 / 碎屑同样抽稀
		u.light(p, 150.0 * sc, _exr().lerp(_exg(), 0.5), 0.18)
		u.spark(p, _exg(), 3, 20.0)
	if int(a.fired) % 5 == 0:
		u.debris(p, _exr(), 1)


## 连锁闪线：红色外层 + 金白芯
static func _ex_chain(u, p0: Vector2, p1: Vector2, life: float) -> void:
	u.shape({"kind": "line", "a": p0, "b": p1, "w": 6.0, "col": _exr(), "life": life})
	u.shape({"kind": "line", "a": p0, "b": p1, "w": 2.0, "col": _exg().lerp(Color.WHITE, 0.5), "life": life * 0.8})


## 子弹（10-30 用户「到后面变成了光束」返工）：原来每发画一整条枪口 → 落点的长曳光（0.09 秒、24 发 / 秒、两层），几发叠在一起就连成光束，
## 发与发之间的爆点连锁线又把落点连成网。现在每发是一颗真的在飞的子弹：短曳光 ult/ex_tr_len（40）+ 白芯 + 弹头亮点，
## 以 ult/ex_bspd（2600 / 秒）飞向目标（跟着目标走），飞到才结算伤害、开爆点；相邻两发间隔约 100（同一把枪约 200），飞行中同时在场约 4–6 颗，各自分得开。
## 一发分打多个框 / 跳弹同样从爆点飞出一颗子弹（不再画长连线）；只保留爆点到溅射目标（≤ 60）的短连锁闪线
static func _ex_bullet(u, a: Dictionary, p0: Vector2, dest: Vector2, tg, k: int, info: Dictionary) -> void:
	var cc: Color = _exr() if k % 2 == 0 else _exg()
	var sh: Array = [
		_ex_keep(u, {"kind": "line", "a": p0, "b": p0, "w": 6.0, "col": cc, "life": 2.0}),
		_ex_keep(u, {"kind": "line", "a": p0, "b": p0, "w": 3.0, "col": _exg() if _ex_v3() else Color(1.0, 0.95, 0.75), "life": 2.0}),   # v3 芯改金色：近距离连射白芯叠成一片白（预审 10-31）
		_ex_keep(u, {"kind": "circle", "c": p0, "r": 4.0 if _ex_v3() else 5.0, "col": Color(1.0, 0.88, 0.55) if _ex_v3() else Color(1.0, 0.97, 0.85), "fill": 1.0, "life": 2.0}),
	]
	a.fx.append_array(sh)
	a.bul.append({"p": p0, "tg": tg, "dest": dest, "sh": sh, "info": info, "age": 0.0, "L0": maxf(1.0, p0.distance_to(dest)),
		"bend": (1.0 if int(info.get("n", k)) % 2 == 0 else -1.0) * (14.0 + 22.0 * PF.h(float(info.get("n", k)) * 0.73))})


static func _ex_fly(u, a: Dictionary, o, dt: float) -> void:
	var spd: float = Bal.v("ult/ex_bspd", 2600.0)
	var ln: float = Bal.v("ult/ex_tr_len", 26.0 if _ex_v3() else 40.0)   # v3 曳光再短一截：同方向连射时弹与弹之间空隙更大（用户「到后面会连成光束」，10-31 预审仍报）
	var arrived: Array = []
	for b in a.bul:
		var tg = b.tg
		if tg != null and not tg.dead:
			b.dest = tg.pos
		var p: Vector2 = b.p
		var dv: Vector2 = Vector2(b.dest) - p
		var dl: float = dv.length()
		b.age = float(b.age) + dt
		var step: float = spd * dt
		if dl <= step or float(b.age) > 0.6:
			arrived.append(b)
			continue
		var d: Vector2 = dv / dl
		p += d * step
		b.p = p
		var tl: float = minf(ln, Vector2(p).distance_to(Vector2(b.info.get("from", p))))
		var vp: Vector2 = p   # 画面位置：v3 每颗子弹往左 / 右各弯一点（中途最弯、落点不变），同方向连射散成交错的弧，不排成一条虚线
		var vd: Vector2 = d
		if _ex_v3():
			var pr: float = clampf(1.0 - (dl - step) / float(b.L0), 0.0, 1.0)
			var bend: float = float(b.bend)
			vp = p + d.orthogonal() * bend * sin(pr * PI)
			vd = (d + d.orthogonal() * bend * cos(pr * PI) * PI / float(b.L0)).normalized()
		var s0: Dictionary = b.sh[0]
		s0.a = vp - vd * tl
		s0.b = vp
		var s1: Dictionary = b.sh[1]
		s1.a = vp - vd * tl * 0.45
		s1.b = vp
		var s2: Dictionary = b.sh[2]
		s2.c = vp
		for s in b.sh:
			s.age = 0.0
	for b in arrived:
		a.bul.erase(b)
		for s in b.sh:
			u.shapes.erase(s)
		_ex_land(u, a, o, b)


## 子弹到了：结算这一发（主弹：主目标 + 半径 60 溅射 + 分发 + 跳弹；分发 / 跳弹：只打自己那一名；打空地：只有爆点）
static func _ex_land(u, a: Dictionary, o, b: Dictionary) -> void:
	var info: Dictionary = b.info
	var tg = b.tg
	var imp: Vector2 = b.dest
	var R: float = a.R
	var er: float = R * (1.0 - _edge_w())
	var kind: String = str(info.get("kind", "ground"))
	# 冲击帧（用户 10-31「放在第一轮爆炸最多的时候」）：0.2 秒内落地的爆点第一次达到 ult/ex_hf_n（5）个时（1 秒还没到就在 1 秒时）
	# 这一发打冲击帧（这一发的爆点 + 一道红金碎环 + 同屏在场的爆点帧条进剪影）+ 短顿帧
	var fv: bool = _ex_v3() and not a.get("fv", false) and (a.bt.size() + 1 >= int(Bal.v("ult/ex_hf_n", 5.0)) or float(a.t) >= 1.0)
	var n0: int = u.shapes.size()
	if fv:
		a["fv"] = true
		u.strip("fx_ult_exusiai_burst_front", imp, {"o": Vector2(64, 64), "sc": 2.4})
		u.shape({"kind": "ring", "c": imp, "r": 170.0, "r1": 30.0, "w": 10.0, "col": _exg(), "life": 0.35})
		PF.hf_since(u, n0)
		for s in u.shapes:   # 同屏还在炸的爆点一起进剪影（第一轮一片爆点）
			if str(s.get("name", "")) == "fx_ult_exusiai_burst_front":
				s["hf"] = true
		PF.hf_on(u, a)
		u.g.vfx.stop(Bal.v("ult/ex_hitstop", 0.08), "ult", true)
		if UPX.on():   # 转平面（docs/262 §11）：原画面照旧，最大那一下再叠冲击环 / 照地灯 / 轻震 / 粒子云 / 崩解，共用冲击慢放落在这一下
			UPX.big_blast(u, a, imp, _exg(), _exr())
	if kind == "ground":
		_ex_burst(u, a, imp, 0.8)
		return
	if tg != null and not tg.dead:
		_ex_hit(u, a, o, tg, float(info.frac), {"src": str(info.get("src", "爆裂弹")), "edge": imp.distance_to(o.pos) > er})
	if tg != null:
		if not (tg.elite or tg.boss or tg.get("part", false)):
			a.hitd[int(tg.id)] = true
		if info.get("last", false):
			a.lk_done[int(tg.id)] = true   # 打它的最后一发到了：锁定标记收
	if kind != "main":
		_ex_burst(u, a, imp, 0.75)
		return
	# 爆裂：半径 60 内锁定圈里还没打过的普通目标各吃整份（溅射计入预算），爆点到它们的短连锁闪线
	var n_sp := 0
	for e in u.in_circle(imp, 60.0):
		if e == tg or e.elite or e.boss or e.get("part", false) or a.done.has(int(e.id)) or e.pos.distance_to(o.pos) > R or _ex_full(a):
			continue
		_ex_mark(a, e)
		a.hitd[int(e.id)] = true
		_ex_hit(u, a, o, e, float(a.mult), {"src": "爆裂弹", "edge": e.pos.distance_to(o.pos) > er})
		_ex_chain(u, imp, e.pos, 0.1)
		n_sp += 1
	_ex_burst(u, a, imp, 1.0 if n_sp > 0 else 0.85)   # 爆裂半径 60 ≈ 帧条峰值帧 120 宽
	# 目标多于剩余发数：一发打多个框（就近再分几名，各飞一颗分弹）
	var left: int = maxi(1, int(a.ncap) - int(a.fired))
	var und: Array = _ex_undone(a)
	var kk: int = int(ceil(float(und.size()) / float(left)))
	if kk > 1:
		und.sort_custom(func(x, y): return x.pos.distance_squared_to(imp) < y.pos.distance_squared_to(imp))
		for j in mini(kk - 1, und.size()):
			var e: Dictionary = und[j]
			if _ex_full(a):
				break
			_ex_mark(a, e)
			_ex_bullet(u, a, imp, e.pos, e, j + 1, {"kind": "split", "frac": float(a.mult), "from": imp})
	# 跳弹路线：每 5 发里 2 发（按序号，不抽随机数）弹向圈内另一个还没锁上的敌人
	if a.rico and (int(info.get("n", 0)) * 2) % 5 < 2 and not _ex_full(a):
		var best = null
		var bd := 220.0 * 220.0
		for e in u.in_circle(imp, 220.0):
			if e == tg or a.done.has(int(e.id)) or e.elite or e.boss or e.pos.distance_to(o.pos) > R:
				continue
			var d2: float = e.pos.distance_squared_to(imp)
			if d2 < bd:
				bd = d2
				best = e
		if best != null:
			_ex_mark(a, best)
			_ex_bullet(u, a, imp, best.pos, best, 1, {"kind": "split", "frac": float(a.mult), "src": "跳弹", "from": imp})


## 开枪：枪口短火舌 + 火光闪一下，射出一颗子弹（两把枪交替）
static func _ex_shoot(u, a: Dictionary, o, dest: Vector2, tg, info: Dictionary) -> void:
	var k: int = int(a.fired) % 2
	var mz: Vector2 = o.pos + EX_MZ[k]
	var d: Vector2 = (dest - mz).normalized() if dest.distance_to(mz) > 1.0 else Vector2.RIGHT
	u.shape({"kind": "blade", "a": mz - d * 4.0, "b": mz + d * 30.0, "w": 8.0, "col": _exg().lerp(Color.WHITE, 0.3), "glow": _exr(), "life": 0.05})
	u.grain("bul_spawn", mz + d * 14.0, d, _exg(), 2)
	var mf: Dictionary = a.mzf[k]
	mf.r = 30.0
	if _ex_v3():   # 火药烟（每把枪每 3 发一小团逐帧烟尘）+ 弹壳（每 2 发往外侧后方抛一枚黄铜壳，带重力落地）
		var nf: int = int(a.fired)
		var side: Vector2 = Vector2(-1.0 if k == 0 else 1.0, 0.0)
		if nf % 3 == k:
			PF.dust(u, mz + d * 26.0, 70.0, 0.0, float(nf) * 0.37, d * 40.0 + Vector2(0, -30), Color(0.85, 0.82, 0.78))
		if nf % 2 == 0:
			var hs: float = PF.h(float(nf) * 0.61)
			u.shape({"kind": "rock", "c": mz + Vector2(0, 6), "r": 3.0, "col": Color(0.85, 0.65, 0.25), "glow": Color(1.0, 0.85, 0.4), "seed": float(nf), "rot": hs * TAU,
				"spin": 18.0 * (hs - 0.5), "v": side * (120.0 + 80.0 * hs) + Vector2(0, -260.0 - 80.0 * hs), "grav": 1500.0, "hold": true, "life": 0.55})
	info["n"] = int(a.fired)
	info["from"] = mz + d * 16.0
	_ex_bullet(u, a, mz + d * 16.0, dest, tg, k, info)


static func _ex_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var dur: float = a.dur
	var due: int = mini(int(a.ncap), int(t * float(a.rate)) + 1)
	while int(a.fired) < due and t < dur:
		_ex_fire(u, a, o)
		a.fired = int(a.fired) + 1
	var dt: float = maxf(0.0, t - float(a.pt))
	a.pt = t
	_ex_fly(u, a, o, dt)
	if t >= float(a.ring_t) and t < dur:
		a.ring_t = float(a.ring_t) + 0.5
		u.shape({"kind": "ring", "c": o.pos, "r": a.R, "w": 3.0, "col": _exr().lerp(_exg(), 0.5), "life": 0.5})
	for k in a.mzf.size():   # 枪口火光跟着她，闪过之后缩回常亮大小
		var mf: Dictionary = a.mzf[k]
		mf.c = o.pos + EX_MZ[k]
		mf.r = maxf(16.0 + 2.0 * sin(t * 40.0 + k), float(mf.r) - 6.0)
		mf.age = 0.0
	_ex_locks(u, a)
	if t >= dur and a.bul.is_empty():
		for lk in a.locks:   # 还挂着的锁定标记就地碎掉（独立实例，动作照常结束）
			u.shapes.erase(lk.s)
			if not lk.fr.is_empty():
				_ex_break(u, lk)
			u.strip("fx_ult_exusiai_lock_orbit", lk.s.c, {"o": Vector2(48, 48), "sc": lk.s.sc, "seg": [6, 7], "col": Color(1.0, 0.72, 0.55)})
		a.locks.clear()
		for mf in a.mzf:
			_ex_drop(mf, 0.2)
		a.mzf = []
		a.fx = []
		var ext = o.get("ext")   # 天赋「快速弹匣」：弹匣直接装满（天赋没解锁 / 计数器没建立就跳过）
		if ext is Dictionary and ext.has("cap") and ext.has("cnt") and ext.cap.has("mag"):
			ext.cnt["mag"] = float(ext.cap["mag"])
		return true
	return false


## 能天使打击感（10-31，pixfx §6.6）：收尾齐射冲击帧 + 火药烟 + 弹壳；0 = 10-30 版
static func _ex_v3() -> bool:
	return Bal.v("ult/ex_fx_v3", 1.0) > 0.0


## 普通目标（含重型）一次终结技至多打 ult/ex_tgt（100）只：锁定数有上限，聚怪时不会整屏清空（docs/198 §3.4 聚怪 ≤ 75%）；打满后剩余发数打空地
static func _ex_full(a: Dictionary) -> bool:
	return int(a.nhit) >= int(a.tcap)


static func _ex_mark(a: Dictionary, e: Dictionary) -> void:
	a.done[int(e.id)] = true
	a.nhit = int(a.nhit) + 1


static func _ex_undone(a: Dictionary) -> Array:
	var out: Array = []
	if _ex_full(a):
		return out
	for e in a.normals:
		if not e.dead and not a.done.has(int(e.id)):
			out.append(e)
	return out


## 选这一发的目标（开枪时就记「已打」，后面的发数不再挑它；伤害等子弹飞到再结算）
static func _ex_fire(u, a: Dictionary, o) -> void:
	var R: float = a.R
	var tg = null
	var frac := 0.0
	var last := false
	while not a.eq.is_empty():
		var e: Dictionary = a.eq.pop_front()
		if not e.dead:
			tg = e
			frac = 1.0 / float(a.ne)
			last = a.eq.is_empty() or int(a.eq[0].id) != int(e.id)
			break
	var und: Array = []
	if tg == null:
		und = _ex_undone(a)
		if und.is_empty() and not _ex_full(a):   # 锁定的都打完了：重新锁圈内新进来的
			for e in u.in_circle(o.pos, R):
				if not (e.elite or e.boss or e.get("part", false)) and not a.done.has(int(e.id)):
					a.normals.append(e)
			und = _ex_undone(a)
		if und.is_empty():   # 圈里没东西可打：这一发打向圈内空地（按发数黄金角散布，只有画面），弹幕不断
			var i: int = int(a.fired)
			var p: Vector2 = o.pos + Vector2.from_angle(float(i) * 2.39996) * R * (0.35 + 0.6 * fposmod(float(i) * 0.618, 1.0))
			_ex_shoot(u, a, o, p, null, {"kind": "ground"})
			return
		tg = und[0]
		frac = 1.0
	if not (tg.elite or tg.boss or tg.get("part", false)):
		_ex_mark(a, tg)
	_ex_shoot(u, a, o, tg.pos, tg, {"kind": "main", "frac": frac * float(a.mult), "last": last})
	if int(a.fired) % 4 == 0:
		o.face_to((tg.pos - o.pos).angle())
		o.play_vis_anim("attack")

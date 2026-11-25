## docs/415 第 5 步：siege 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


## 队友技力 +pct（各技能按所需技力的比例加，已满 / 常驻的不动；不含自身）
static func _team_sp(u, o, pct: float) -> void:
	for m in u.g.squad.ops:
		if m == o or m.pos == Vector2.INF or not m.has_method("skill_unlocked"):
			continue
		for i in 3:
			if m.skill_unlocked(i) and m.sp_need(i) > 0.0 and not m.perm[i]:
				m.sp[i] = minf(m.sp_need(i), float(m.sp[i]) + m.sp_need(i) * pct)


## ---------------- 推进之王 v2（ult/sg_fx_v2，缺省 1；0 = 程序画同心环 + 直线裂地 + 碎石刀光版。pixfx，docs/199 §7.8）
## 跃空时落点地面渐暗（压暗）→ 砸落：白闪 + 顿帧 + pixgen 灰黑尘浪环（fx_sg_shock 3 种）扩到 R、乌尔比安同形灰裂网（fx_sg_fork）11–15 条往外长、
## 三圈地块隆起、外圈尘土墙外推、余震；岩刺 / 碎石帧条照旧。不用凯尔希的红白熔缝（验收员 10-30）
## 变体：尘浪环 3 种；裂网（用户 10-30「推进之王的裂地感太直」「都跟乌尔比安的对齐」）用乌尔比安同形的分叉裂缝 4 种转灰（fx_sg_fork1–4：灰白尘光、冷灰岩唇）
const SG_RINGS := ["fx_sg_shock", "fx_sg_shock2", "fx_sg_shock3"]


const SG_FORKS := ["fx_sg_fork1", "fx_sg_fork2", "fx_sg_fork3", "fx_sg_fork4"]


static func _sg_v3() -> bool:   # 推进之王打击感（10-31）：冲击帧 + 逐帧烟尘 + 浮空落地扬尘；0 = 10-30 版
	return Bal.v("ult/sg_fx_v3", 1.0) > 0.0


static func _sg_v2(u) -> bool:
	return Bal.v("ult/sg_fx_v2", 1.0) > 0.0 and PF.pick(u, SG_RINGS, 0.0) != "" and PF.pick(u, SG_FORKS, 0.0) != ""


static func _sg_smash_v2(u, c: Vector2, R: float, a := {}) -> void:
	var vs: float = PF.vseed(u, c)
	var n0: int = u.shapes.size()
	PF.ring(u, SG_RINGS, c, 60.0, R * 1.02, 0.28, 0.4, {"seed": vs, "fade": 0.3, "col": Color(1, 1, 1, 0.7)})
	_ring(u, c, R, 60.0, COL_ROCK.lerp(Color.WHITE, 0.2), 0.4, 6.0)   # 细的范围环
	PF.crack_net(u, SG_FORKS, c, R, 11 + int(PF.h(vs + 1.0) * 5.0), PF.h(vs + 2.0) * TAU, vs, 0.54, Color(1.1, 1.08, 1.05), Color(0.3, 0.29, 0.28), 30.0, true)   # crop：预审报同形瓦片重复
	u.g.vfx.stop(Bal.v("ult/sg_hitstop", 0.1), "ult", true)
	if _sg_v3():   # 打击感（10-31，pixfx §6.6）：冲击帧（冲击环 + 裂网剪影）+ 锤坑六团逐帧烟尘往外推，代替灰点粒子
		PF.hf_since(u, n0)
		PF.hf_on(u, a)
		for q in 6:
			var hq: float = PF.h(vs * 3.0 + q)
			var dq := Vector2.from_angle(TAU * (q + hq * 0.6) / 6.0)
			PF.dust(u, c + dq * R * (0.2 + 0.25 * hq), 200.0 + 80.0 * hq, 0.03 * (q % 3), vs + q, dq * (60.0 + 50.0 * hq))
	else:
		PF.particles(u, c, 200, "ult_burst_s", [Color(0.95, 0.92, 0.85), Color(0.7, 0.68, 0.62)], 0.0, vs)   # 锤坑迸出的碎石尘
	PF.aftershock(u, c, R, 7.0 + vs, 0.54 + 0.3, 12)   # 尘土墙（同一张截段排一圈）预审报瓦片重复，去掉


# ================================================================ 推进之王（§4.17）：高高跃起 → 0.6 秒后巨锤砸落点 → 冲击波横扫、碎石飞溅、敌人震上半空 0.8 秒后落地


static func _sg_start(u, o, aim: Vector2, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var c: Vector2 = aim if aim != Vector2.INF else o.pos + d * 260.0
	var T: float = Bal.v("ult/sg_air", 0.6)
	var R: float = Bal.v("ult/sg_r", 540.0) * (450.0 / 480.0 if rt == "leap" else 1.0)
	var col: Color = u._col(o)
	# 起跳尘 + 落点预兆（影子在落点由大缩小、越来越深）
	_ring(u, o.pos, 110.0, 30.0, COL_ROCK.lerp(Color.WHITE, 0.3), 0.3, 5.0)
	u.shape({"kind": "dots", "c": o.pos, "r": 80.0, "n": 10, "col": COL_ROCK, "life": 0.35})
	_ring(u, c, 50.0, R, Color(col, 0.7), T, 3.0)
	o.play_vis_anim("attack")
	return {"p0": o.pos, "c": c, "T": T, "R": R, "H": Bal.v("ult/sg_h", 170.0), "landed": false, "mseg": {}, "fseg": {}, "air": [], "still": [],
		"fall": false, "sp": 0.4 if rt == "cmd" else Bal.v("ult/sg_sp", 0.25), "cmd": rt == "cmd", "leap": rt == "leap",
		"l2": {}, "l2seg": {}, "prev": o.pos}


static func _sg_smash(u, a: Dictionary, o, c: Vector2, R: float, frac: float, seg: Dictionary, big: bool) -> void:
	var col: Color = u._col(o)
	var rc: float = R * _core()
	o.play_vis_anim("attack")
	o.screen_shake(1.0 if big else 0.6)
	u.shape({"kind": "circle", "c": c, "r": 100.0, "col": Color.WHITE, "fill": 0.9, "life": 0.1})
	var v2: bool = big and _sg_v2(u)
	if v2:
		_sg_smash_v2(u, c, R, a)
	else:
		u.shape({"kind": "circle", "c": c, "r": R, "col": COL_ROCK, "fill": 0.22, "life": 0.3})
		_ring(u, c, R, 60.0, col.lerp(Color.WHITE, 0.3), 0.4, 16.0 if big else 10.0)
		_ring(u, c, R * 0.7, 40.0, COL_ROCK.lerp(col, 0.5), 0.35, 8.0, 0.04)
	var nc: int = 0 if v2 else (14 if big else 8)
	for j in nc:   # 放射裂地
		var dv := Vector2.from_angle(j * TAU / nc + 0.2)
		var ln: float = R * (0.55 + 0.4 * float((j * 5) % 4) / 3.0)
		u.shape({"kind": "line", "a": c + dv * 40.0, "b": c + dv * ln, "w": 5.0, "col": COL_ROCK.lerp(Color(0.2, 0.15, 0.1), 0.4), "life": 0.9})
	# 碎石飞溅（fx_rock_burst）+ 一圈岩刺（fx_siege_rock_spike）由内往外冒
	var rings: Array = [[R * 0.3, 6], [R * 0.58, 9], [R * 0.85, 13]] if big else [[R * 0.5, 6]]
	for ri in rings.size():
		var rr: float = rings[ri][0]
		var nn: int = rings[ri][1]
		for j in nn:
			var p: Vector2 = c + Vector2.from_angle(TAU * (j + 0.5 * (ri % 2)) / nn + 0.3 * ri) * rr
			if v2:   # v2 不画黄色岩刺 / fx_rock_burst（用户 10-30 不喜欢那团黄色烟尘），碎石交给隆起
				continue
			if j % 2 == 0:
				u.strip("fx_siege_rock_spike", p, {"o": Vector2(16, 54), "sc": 1.5, "delay": 0.05 * ri})
			else:
				u.strip("fx_rock_burst", p, {"sc": 1.6, "delay": 0.05 * ri})
	for j in (0 if v2 else 16):   # 碎石块往外飞
		var dv := Vector2.from_angle(j * 2.39996)
		u.shape({"kind": "blade", "a": c + dv * 50.0, "b": c + dv * 64.0, "w": 6.0, "col": COL_ROCK.lerp(Color.WHITE, 0.2), "glow": COL_ROCK, "life": 0.45, "v": dv * (500.0 + 120.0 * float(j % 3))})
	for e in u.in_circle(c, R):
		if seg.has(int(e.id)):
			continue
		var edge: bool = e.pos.distance_to(c) > rc
		e["_sg_edge"] = edge
		_once(u, a, o, seg, e, frac, {"src": "砸地", "edge": edge})
		if e.boss and big:
			a.still.append(e)   # Boss 不浮空，落地那一份照样记（不然 Boss 只吃到 75%）
		elif not e.dead:
			_launch(u, a, e, Bal.v("ult/sg_lift", 0.8), 70.0)


static func _sg_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var T: float = a.T
	var c: Vector2 = a.c
	var col: Color = u._col(o)
	_air_tick(u, a)
	if t < T:   # 跃空：沿抛物线过去（画面抬高 H），影子留在地上
		var k: float = t / T
		var gp: Vector2 = Vector2(a.p0).lerp(c, k)
		var p: Vector2 = gp + Vector2(0, -sin(k * PI) * float(a.H))
		_lead_move(u, o, p)
		u.shape({"kind": "circle", "c": gp, "r": 22.0 - 8.0 * sin(k * PI), "col": Color(0.05, 0.04, 0.03), "fill": 0.5, "life": 0.04})
		u.shape({"kind": "circle", "c": c, "r": lerpf(30.0, 70.0, k), "col": Color(0.05, 0.04, 0.03), "fill": 0.35 * k, "life": 0.04})
		u.shape({"kind": "line", "a": a.prev, "b": p, "w": 6.0, "col": col.lerp(Color.WHITE, 0.3), "life": 0.2})
		if _sg_v2(u):   # 落点一大片地面跟着渐暗（压暗，砸下那一刻撤掉）
			u.shape({"kind": "circle", "c": c, "r": float(a.R) * 1.05, "col": Color(0.0, 0.0, 0.01), "fill": 0.5 * k * k, "life": 0.04, "layer": "back"})
		a.prev = p
		return false
	if not a.landed:
		a.landed = true
		_lead_move(u, o, c)
		_lead_land(u, o)
		_sg_smash(u, a, o, c, float(a.R), Bal.v("ult/sg_smash", 0.75), a.mseg, true)
		if _sg_v2(u):   # 节奏：一拍一圈往外震（对齐乌尔比安四圈，间隔 0.18）
			var Rr: float = float(a.R)
			a["vs"] = PF.vseed(u, c)
			a["beats"] = [[t, Rr * 0.3, 0], [t + 0.18, Rr * 0.55, 1], [t + 0.36, Rr * 0.8, 2], [t + 0.54, Rr * 1.0, 3]]
		_team_sp(u, o, float(a.sp))
		if a.cmd:   # 万兽之王：金色号令波
			_ring(u, c, 620.0, 100.0, Color(1.0, 0.85, 0.3), 0.6, 6.0, 0.1)
			_ring(u, c, 520.0, 80.0, Color(1.0, 0.95, 0.6), 0.5, 3.0, 0.18)
		if a.leap:
			var nx: Vector2 = u._densest(c, 420.0, 220.0)
			a.l2 = {"from": c, "to": nx if nx != Vector2.INF and nx.distance_to(c) > 120.0 else c + (c - Vector2(a.p0)).normalized() * 260.0, "t0": t + 0.25, "dur": 0.3, "done": false}
	PF.beats_tick(u, a, t, c, Color(0.95, 0.9, 0.8))
	var lt: float = T
	if not a.fall and t >= lt + Bal.v("ult/sg_lift", 0.8):
		a.fall = true   # 震上半空的落地：25%
		var n := 0
		for ar in a.air:
			var e: Dictionary = ar.e
			if e.dead or not a.mseg.has(int(e.id)):
				continue
			_once(u, a, o, a.fseg, e, Bal.v("ult/sg_fall", 0.25), {"src": "落地", "edge": bool(e.get("_sg_edge", false))})
			if n < 30:
				n += 1
				if _sg_v3() and _sg_v2(u):   # 浮空的落地：前 8 只各扬一小团逐帧烟尘（有重量）
					if n <= 8:
						PF.dust(u, ar.e.pos, 90.0, 0.0, float(e.id) * 0.37, Vector2.ZERO)
				else:
					u.shape({"kind": "dots", "c": ar.e.pos, "r": 20.0, "n": 5, "col": COL_ROCK, "life": 0.3})
		for e in a.still:
			if not e.dead:
				_once(u, a, o, a.fseg, e, Bal.v("ult/sg_fall", 0.25), {"src": "落地", "edge": bool(e.get("_sg_edge", false))})
		_air_end(u, a)
	var l2: Dictionary = a.l2
	if not l2.is_empty() and not l2.done and t >= float(l2.t0):
		var k2: float = clampf((t - float(l2.t0)) / float(l2.dur), 0.0, 1.0)
		var gp2: Vector2 = Vector2(l2.from).lerp(l2.to, k2)
		_lead_move(u, o, gp2 + Vector2(0, -sin(k2 * PI) * 90.0))
		if k2 >= 1.0:
			l2.done = true
			_lead_land(u, o)
			for e in u.in_circle(l2.to, 220.0):   # 再跃：砸到的只算主体没打到的
				if a.mseg.has(int(e.id)):
					a.l2seg[int(e.id)] = true
			_sg_smash(u, a, o, l2.to, 220.0, 0.75, a.l2seg, false)
	var tend: float = lt + Bal.v("ult/sg_lift", 0.8) + 0.05
	if not l2.is_empty():
		tend = maxf(tend, float(l2.t0) + float(l2.dur) + 0.1)
	if a.fall and t >= tend and (l2.is_empty() or l2.done):
		_air_end(u, a)
		return true
	return false

## 终结技形态（docs/198 §4.1–4.5，第一批 5 人）+ 连携终结技通用版（§7.3）。框架在 run/ult.gd（u），本文件只写各人怎么出招。
## 约定：start 返回动作状态字典，step 每帧推进、返回 true = 结束；伤害一律走 u.hit（按目标生命定的预算，frac = 这段占预算的比例）；
## 画面：5 人专属终结技走 Codex 第一批帧条（u.strip / tiles_line / tiles_arc，规格 art/incoming/ult_batch1_1029/manifest.json），
## 帧条接上的部分占位图形已删或减淡；瞄准指示、冲击环、其余 15 人通用版、连携终结技里队友那几下仍是 u.shape 程序占位。
## 每段命中各记一张已命中表（e.id），同一敌人同一段只打一次；外缘 15% 宽的衰减带传 edge（§3.3）。不抽随机数，散布按序号算。
## 其余 15 人暂无专属终结技：以自身为中心半径 460 的冲击环（0.3 秒扩满，100% 预算）。
## 连携终结技：start_cult 按 ult/cult_style 分派（0 = 通用版：队长终结技形态 + 队友冲到敌群打放大冲击，同时落地时屏内敌人一次补满预算）。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const A = preload("res://scripts/art.gd")
## 其余 15 人（用户 10-29「20 个干员的都做好」）：分两个文件写，接口同本文件（handles / aim_kind / aim_r / start / step）
const MB = preload("res://scripts/run/ult_moves_b.gd")   # 斯卡蒂 / 歌蕾蒂娅 / 安洁莉娜 / 艾雅法拉 / 维什戴尔 / 归溟幽灵鲨 / 水月
const MC = preload("res://scripts/run/ult_moves_c.gd")   # 塞雷娅 / 铃兰 / 逻各斯 / 星熊 / 推进之王 / 艾丽妮 / 拉普兰德 / 流明

const POINT_OPS := ["texas", "kaltsit", "ulpianus"]
const COL_SK_RED := Color(0.78, 0.06, 0.14)
const COL_SK_TEAL := Color(0.25, 0.95, 0.82)
const COL_STEEL := Color(0.72, 0.8, 0.9)




static func aim_kind(id: String) -> String:
	if MB.handles(id):
		return MB.aim_kind(id)
	if MC.handles(id):
		return MC.aim_kind(id)
	if id == "typhon":   # 提丰「冰原的影子」（docs/404 §3，招式在 ult_op/typhon.gd）：方向类
		return "dir"
	if id == "sbell2":   # 圣聆初雪「千分之一的心」（docs/403 §9，招式在 ult_op/sbell2.gd）
		return "none"
	return "point" if id in POINT_OPS else "none"


## 瞄准指示的半径（选落点：落点圆；不瞄：以自身为中心的圈）
static func aim_r(id: String) -> float:
	if MB.handles(id):
		return MB.aim_r(id)
	if MC.handles(id):
		return MC.aim_r(id)
	if id == "typhon":
		return Bal.v("ult/ty_len", 1100.0)
	if id == "sbell2":
		return Bal.v("ult/sb_r", 420.0)
	match id:
		"exusiai":
			return Bal.v("ult/ex_r", 545.0)
		"skalter":
			return Bal.v("ult/sk_r", 515.0)
		"texas":
			return Bal.v("ult/tx_r", 605.0)
		"kaltsit":
			return Bal.v("ult/ka_r", 580.0)
		"ulpianus":
			return Bal.v("ult/ul_r", 615.0)
	return 460.0


static func start(u, o, aim: Vector2, dir: Vector2) -> Dictionary:
	_m3_watch(u)
	if o == null or o.pos == Vector2.INF:
		return {}
	var a: Dictionary
	match str(o.id):
		"texas":
			a = _OP("texas")._tx_start(u, o, aim, dir)
		"exusiai":
			a = _OP("exusiai")._ex_start(u, o)
		"skalter":
			a = _OP("skalter")._sk_start(u, o, dir)
		"kaltsit":
			a = _OP("kaltsit")._ka_start(u, o, aim)
		"ulpianus":
			a = _OP("ulpianus")._ul_start(u, o, aim)
		"typhon":
			a = _OP("typhon").start(u, o, aim, dir)
			a["k"] = "ty"
		"sbell2":
			a = _OP("sbell2").start(u, o, aim, dir)
			a["k"] = "sb"
		_:
			if MB.handles(str(o.id)):
				a = MB.start(u, o, aim, dir)
				a["k"] = "mb"
			elif MC.handles(str(o.id)):
				a = MC.start(u, o, aim, dir)
				a["k"] = "mc"
			else:
				a = _gen_start(u, o)
	a["o"] = o
	a["t"] = 0.0
	return a


static func step(u, a: Dictionary, dt: float) -> bool:
	if a.is_empty():
		return true
	var o = a.o
	if o == null or o.pos == Vector2.INF:
		_abort(u, a)
		return true
	a.t = float(a.t) + dt
	match str(a.k):
		"texas":
			return _OP("texas")._tx_step(u, a, o)
		"exusiai":
			return _OP("exusiai")._ex_step(u, a, o)
		"skalter":
			return _OP("skalter")._sk_step(u, a, o, dt)
		"kaltsit":
			return _OP("kaltsit")._ka_step(u, a, o)
		"ulpianus":
			return _OP("ulpianus")._ul_step(u, a, o)
		"mb":
			return MB.step(u, a, dt)
		"mc":
			return MC.step(u, a, dt)
		"ty":
			return _OP("typhon").step(u, a, dt)
		"sb":
			return _OP("sbell2").step(u, a, dt)
	return _gen_step(u, a, o)


static func start_cult(u, o, aim: Vector2, dir: Vector2) -> Dictionary:
	match int(Bal.v("ult/cult_style", 0)):
		_:
			return _cult_generic_start(u, o, aim, dir)


static func step_cult(u, a: Dictionary, dt: float) -> bool:
	if a.is_empty():
		return true
	match str(a.get("style", "generic")):
		_:
			return _cult_generic_step(u, a, dt)


# ================================================================ 公用


## 一段伤害：带 cap 的动作（连携终结技）每名敌人合计不超过 cap（份预算）
static func _hit(u, a: Dictionary, o, e: Dictionary, frac: float, opt: Dictionary = {}) -> float:
	if a.has("cap"):
		var k: int = int(e.id)
		var done: float = float(a.fr.get(k, 0.0))
		frac = minf(frac, float(a.cap) - done)
		if frac <= 0.0001:
			return 0.0
		a.fr[k] = done + frac
	return u.hit(o, e, frac, opt)


## 圆形区：一次性打这一段（seg = 已命中表），外缘 15% 宽算衰减带；opt.big = 精英 / Boss 在这一段吃的份额（缺省同 frac）
static func _hit_circle(u, a: Dictionary, o, c: Vector2, r: float, frac: float, seg: Dictionary, opt: Dictionary = {}, edge_r := -1.0) -> int:
	var n := 0
	var er: float = (edge_r if edge_r > 0.0 else r) * (1.0 - _edge_w())
	for e in u.in_circle(c, r):
		if seg.has(int(e.id)):
			continue
		seg[int(e.id)] = true
		var op: Dictionary = opt.duplicate()
		op.erase("big")
		op["edge"] = e.pos.distance_to(c) > er
		_hit(u, a, o, e, float(opt.big) if (opt.has("big") and (e.elite or e.boss or e.get("part", false))) else frac, op)
		n += 1
	return n


static func _edge_w() -> float:
	return Bal.v("ult/edge_w", 0.15)


static func _route(o) -> String:
	var r = o.get("route")
	return str(r) if r != null else ""


## 击退距离 → 冲量（敌人 kb 每秒衰减 900）
static func _kb_v(dist: float) -> float:
	return sqrt(1800.0 * maxf(0.0, dist))


static func _ring(u, c: Vector2, r: float, r1: float, col: Color, life: float, w := 6.0, delay := 0.0) -> void:
	u.shape({"kind": "ring", "c": c, "r": r, "r1": r1, "w": w, "col": col, "life": life, "delay": delay})


static func _abort(u, a: Dictionary) -> void:
	_fx_end(u, a)
	if str(a.get("k", "")) == "kaltsit":
		_m3_back(u, a.o, false)
	if str(a.get("k", "")) == "texas" and a.get("dash", false):
		u.cam_hold_until = -99.0   # 冲出去途中被打断：放开镜头


# ================================================================ 帧条公用


## 弧状拼接段的参考半径（1x 像素，manifest arc_reference_radius_logical）：素材按这个半径画弧
const ARC_R0 := {"fx_ult_skalter_domain_back": 123.6385, "fx_ult_kaltsit_crack_back": 185.4578, "fx_ult_ulpianus_crack_back": 185.4578}


## 弧状拼接段铺到半径 r：沿切向缩放 k = √(r / 参考半径)、径向反缩 1 / k —— 弧的曲率正好变成 r（小角度近似），
## 厚度保持素材原样，段与段的两端切线对齐、不露缝（直接等比缩放会让小圈细得看不见、大圈粗过伤害区）
static func _arc(u, name: String, c: Vector2, r: float, opt: Dictionary = {}) -> Array:
	var r0: float = float(ARC_R0.get(name, r / u.g.PX)) * u.g.PX
	var k: float = sqrt(maxf(1.0, r) / r0)
	var op: Dictionary = opt.duplicate()
	op["sc"] = k * float(opt.get("sc", 1.0))
	op["sy"] = float(opt.get("sy", 1.0)) / k
	return u.tiles_arc(name, c, r, op)


## 拿掉一组帧条实例（每帧重铺的光束 / 锁链、提前收掉的锁定标记）：直接从 u.shapes 移除，当帧就不画
static func _kill(u, arr: Array) -> void:
	for s in arr:
		u.shapes.erase(s)
	arr.clear()


## 动作里挂着的长寿命帧条（a.fx 列表；锁定标记、海嗣、巨锚、光束、锁链）：动作结束 / 中途被清掉时一起收
static func _fx_end(u, a: Dictionary) -> void:
	for key in ["fx", "beam", "chain"]:
		if a.get(key) is Array:
			_kill(u, a[key])
	if a.get("locks") is Array:
		for lk in a.locks:
			u.shapes.erase(lk.s)
			for s in lk.get("fr", []):
				u.shapes.erase(s)
		a.locks.clear()


# ================================================================ 通用占位（无专属终结技）


static func _gen_start(u, o) -> Dictionary:
	var c: Vector2 = o.pos
	var col: Color = u._col(o)
	_ring(u, c, 460.0, 40.0, col.lerp(Color.WHITE, 0.3), 0.6, 10.0)
	u.shape({"kind": "circle", "c": c, "r": 460.0, "col": col, "fill": 0.18, "life": 0.5})
	u.shape({"kind": "dots", "c": c, "r": 440.0, "n": 28, "col": col.lerp(Color.WHITE, 0.5), "life": 0.6})
	o.screen_shake(0.5)
	return {"k": "gen", "c": c, "seg": {}}


static func _gen_step(u, a: Dictionary, o) -> bool:
	var T := 0.3
	var r: float = lerpf(40.0, 460.0, clampf(float(a.t) / T, 0.0, 1.0))
	_hit_circle(u, a, o, a.c, r, 1.0, a.seg, {"src": "冲击"}, 460.0)
	return float(a.t) >= T


## 能天使的伤害：连携终结技时份额上限在 a.share（_hit 读 cap，这里换名避免和总发数冲突）
static func _ex_hit(u, a: Dictionary, o, e: Dictionary, frac: float, opt: Dictionary) -> void:
	if a.has("share"):
		var k: int = int(e.id)
		var done: float = float(a.fr.get(k, 0.0))
		frac = minf(frac, float(a.share) - done)
		if frac <= 0.0001:
			return
		a.fr[k] = done + frac
	u.hit(o, e, frac, opt)


# ================================================================ 凯尔希（§4.4）：Mon3tr 冲到落点 → 熔毁三圈 → 8 秒后重构


static func _ka_m3(o):
	var sm = o.get("sm")
	if sm is Dictionary and sm.has("list"):
		for s in sm.list:
			if str(s.kind) == "mon3tr" and not s.get("gone", false):
				return s
	return null


## Mon3tr 重构（heal = 队长回复 8% 最大生命）
static func _m3_back(u, o, heal: bool) -> void:
	if o.has_meta("ult_m3_back"):
		o.remove_meta("ult_m3_back")
	if o.has_meta("ult_m3_heal"):
		o.remove_meta("ult_m3_heal")
	if o.pos == Vector2.INF or _ka_m3(o) != null:
		return
	var kd: Dictionary = o.ObSummon.sm_kind(o, "mon3tr")
	if kd.is_empty():
		return
	o.ObSummon.sm_spawn(o, {"kind": "mon3tr", "at": "rest"}, Vector2.INF)
	var m3 = _ka_m3(o)
	if m3 != null:   # 重构（fx_ult_kaltsit_rebuild_orbit，底部中心 = 脚底，12 帧 0.75 秒）：只是结构线特效，本体就是这只真 Mon3tr；_m3_watch 让它跟着走
		o.set_meta("ult_m3_fx", u.strip("fx_ult_kaltsit_rebuild_orbit", m3.pos, {"o": Vector2(128, 253)}))
	if heal:
		u.g.combat.heal(u.g.max_hp * Bal.v("ult/ka_heal", 0.08), "终结技", "kaltsit")


## 每帧（ult.tick）：凯尔希熔毁后到点重构 Mon3tr（ult_m3_heal = 正常结束，重构时给队长回血；动作被中途清掉的兜底不回血）
static func tick_bg(u) -> void:
	_m3_watch(u)
	_sk_zones(u)


static func _sk_zones(u) -> void:
	if not u.has_meta("sk_zones"):
		return
	var g = u.g
	var zs: Array = u.get_meta("sk_zones")
	for k in range(zs.size() - 1, -1, -1):
		var z: Array = zs[k]
		if g.t >= float(z[1]):
			zs.remove_at(k)
			continue
		if g.t < float(z[4]):
			continue
		z[4] = g.t + 0.1   # 每 0.1 秒刷一次（减速 / 增伤各给 0.25 秒，走出地带很快失效）
		var p: Vector2 = z[0]
		var r: float = z[2]
		for j in g.enemies_sys.query(p, r):
			var e: Dictionary = g.enemies[j]
			if e.dead or e.get("friendly", false) or e.pos.distance_squared_to(p) > r * r:
				continue
			g.enemies_sys.add_cc(e, -INF, 0.25)
			var amp: float = float(z[3])
			if float(e.get("frag_t", 0.0)) <= g.t or float(e.get("frag_v", 0.0)) <= amp:
				e["frag_v"] = amp if float(e.get("frag_t", 0.0)) <= g.t else maxf(float(e.get("frag_v", 0.0)), amp)
				e["frag_t"] = maxf(float(e.get("frag_t", 0.0)), g.t + 0.25)
	if zs.is_empty():   # docs/429 第 5 项：共鸣地带上飘的细光点（grain mote_up）删了
		u.remove_meta("sk_zones")


static func _m3_watch(u) -> void:
	if u.g.squad == null:
		return
	for m in u.g.squad.ops:
		if m.has_meta("ult_m3_back") and u.g.t >= float(m.get_meta("ult_m3_back")):
			_m3_back(u, m, m.has_meta("ult_m3_heal"))
		if m.has_meta("ult_m3_fx"):
			var s: Dictionary = m.get_meta("ult_m3_fx")
			var m3 = _ka_m3(m)
			if m3 == null or float(s.age) >= float(s.max):
				m.remove_meta("ult_m3_fx")
			else:
				s.c = m3.pos


const UL_FORK := "fx_ul_crack_fork"


const PF = preload("res://scripts/run/ult_pixfx.gd")


static func _ulh(x: float) -> float:
	return fposmod(sin(x * 12.9898 + 78.233) * 43758.5453, 1.0)


static func _ul_rock(u, p: Vector2, v: Vector2, vy: float, hh: float, sc: float, delay: float) -> void:
	PF.rock(u, p, v, vy, hh, sc, delay)   # 两组地块按哈希挑、随机镜像


# ================================================================ 连携终结技通用版（§7.3）


static func _cult_generic_start(u, o, aim: Vector2, dir: Vector2) -> Dictionary:
	var g = u.g
	var lead: Dictionary = start(u, o, aim, dir)
	var fr := {}
	if str(lead.get("k", "")) == "exusiai":
		lead["share"] = 1.0
	else:
		lead["cap"] = 1.0
	lead["fr"] = fr
	var mates: Array = []
	var others: Array = []
	for m in g.squad.ops:
		if m != o and not m.is_leader and m.pos != Vector2.INF and m.cmd_down <= 0.0:
			others.append(m)
	var hx: float = u.VIEW.x * 0.5 - 80.0
	var hy: float = u.VIEW.y * 0.5 - 80.0
	var land: float = Bal.v("ult/cult_land", 0.45)
	for i in others.size():
		var m = others[i]
		var org: Vector2 = g.ppos + Vector2.from_angle(dir.angle() + TAU * (float(i) + 0.5) / float(others.size())) * 320.0
		var tp: Vector2 = m.densest_point(260.0, org)
		if tp == Vector2.INF or tp.distance_to(org) > 360.0:
			tp = org
		tp = Vector2(clampf(tp.x, g.ppos.x - hx, g.ppos.x + hx), clampf(tp.y, g.ppos.y - hy, g.ppos.y + hy))
		var stop: Vector2 = tp - (tp - m.pos).normalized() * 30.0 if tp.distance_to(m.pos) > 30.0 else m.pos
		var dur: float = land * 0.8
		m.syn_mv = {"from": m.pos, "to": stop, "t": 0.0, "dur": dur}
		m.cmd_inv = maxf(m.cmd_inv, land + 0.4)
		m._set_face(1.0 if stop.x >= m.pos.x else -1.0, true)
		u.shape({"kind": "line", "a": m.pos, "b": stop, "w": 8.0, "col": u._col(m), "life": land + 0.15})
		mates.append({"m": m, "p": stop})
	_ring(u, g.ppos, 120.0, 20.0, u._col(o).lerp(Color.WHITE, 0.5), land, 6.0)
	return {"style": "generic", "o": o, "lead": lead, "lead_done": lead.is_empty(), "mates": mates, "t": 0.0, "land": land, "landed": false, "cleared": false}


static func _cult_generic_step(u, a: Dictionary, dt: float) -> bool:
	var g = u.g
	a.t = float(a.t) + dt
	var o = a.o
	if not a.lead_done:
		a.lead_done = step(u, a.lead, dt)
	var lead: Dictionary = a.lead
	var land: float = a.land
	if not a.landed and float(a.t) >= land:
		a.landed = true
		var mr: float = Bal.v("ult/cult_mate_r", 300.0)
		for mt in a.mates:   # 队友的放大冲击（打在各自落点；份额和队长共用，合计不超过 1）
			var m = mt.m
			var p: Vector2 = mt.p
			var col: Color = u._col(m)
			_ring(u, p, mr, 40.0, col.lerp(Color.WHITE, 0.4), 0.5, 12.0)
			u.shape({"kind": "circle", "c": p, "r": mr, "col": col, "fill": 0.3, "life": 0.4})
			u.shape({"kind": "dots", "c": p, "r": mr, "n": 18, "col": col.lerp(Color.WHITE, 0.5), "life": 0.5})
			if m.pos != Vector2.INF:
				m.play_vis_anim("attack")
			if not lead.is_empty():
				for e in u.in_circle(p, mr):
					_cult_hit(u, lead, m, e, {"src": "放大冲击"})
		# 屏内所有敌人按连携终结技档一次补满（u.tier = cult）
		var vr: float = u.VIEW.length() * 0.5
		var cc: Color = u._col(o).lerp(Color.WHITE, 0.5)
		_ring(u, g.ppos, vr, 100.0, cc, 0.8, 14.0)
		u.shape({"kind": "circle", "c": g.ppos, "r": vr, "col": u._col(o), "fill": 0.18, "life": 0.45})
		u.shape({"kind": "dots", "c": g.ppos, "r": vr * 0.9, "n": 48, "col": cc, "life": 0.7})
		for e in u.in_view(g.ppos):
			if lead.is_empty():
				u.hit(o, e, 1.0, {"src": "合围"})
			else:
				_cult_hit(u, lead, o, e, {"src": "合围"})
		o.screen_shake(1.0)
	if not a.cleared and float(a.t) >= land + 0.25:
		a.cleared = true
		for mt in a.mates:
			mt.m.syn_mv = {}   # 编队跟随把队友拉回队形
	return a.lead_done and a.cleared and float(a.t) >= land + 0.3


## 连携终结技补满：按队长动作里已打的份额补到 1
static func _cult_hit(u, lead: Dictionary, o, e: Dictionary, opt: Dictionary) -> void:
	if lead.has("share"):
		_ex_hit(u, lead, o, e, 1.0, opt)
	else:
		_hit(u, lead, o, e, 1.0, opt)


# ================================================================ docs/415 第 5 步：各人招式按编队运行时读
## 各人文件 run/ult_op/<id>.gd（extends 本文件）。载入页 / 招募卡预读 / 入队经 fx_pxplane.px_warm → ult_ops.warm 先读，这里兜底同步读；跨局经 px_release → ult_ops.release 放掉编队外的
const UltOp = preload("res://scripts/run/ult_ops.gd")
static func _OP(id: String) -> GDScript:
	return UltOp.get_op(id)

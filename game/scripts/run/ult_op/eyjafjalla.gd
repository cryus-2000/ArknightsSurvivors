## docs/415 第 5 步：eyjafjalla 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"


## 圆内按黄金角均匀散布的第 i 个点（共 n 个）
static func _spiral(c: Vector2, r: float, i: int, n: int, a0 := 0.0) -> Vector2:
	return c + Vector2.from_angle(a0 + float(i) * GA) * r * sqrt((float(i) + 0.5) / float(n))


# ================================================================ 艾雅法拉（§4.9）：地面龟裂 → 火柱 → 熔岩块落满一圈 → 中间留熔岩地面


## 熔岩落点半径：§3.2 草案 460；实测外缘带打不死普通小怪时屏内只倒 30%，这里放到 ult/ey_r（520，10-30 对齐表再放到 590）。
## 熔岩地面草案 4 秒；短持续型上限 3.5 秒，缩到 2.2 秒（5 跳各 3%，合计 15%）。
## 火柱 25% 只打中心 140；喷发同时一圈热浪把同样 25% 给 140 外的人（草案里外圈只有 60% + 地面，精英只掉 30%，这里补齐到每人合计约 1）
static func _ey_start(u, o, c: Vector2) -> Dictionary:
	var rt := _route(o)
	var R: float = aim_r("eyjafjalla")
	var col: Color = u._col(o)
	var t_col: float = Bal.v("ult/ey_crack", 0.4)
	var blobs: Array = []   # [落点, 落地时刻]
	var nb: int = int(Bal.v("ult/ey_blobs", 38.0))   # 半径 520 → 590 时 30 → 38，熔岩块密度不变
	var t_fall: float = t_col + 0.15
	var span: float = Bal.v("ult/ey_fall", 0.45)
	for i in nb:   # 从里往外落满（按黄金角散布，序号小的先落）
		blobs.append([_spiral(c, R * 0.97, i, nb, 0.4), t_fall + span * float(i) / float(nb)])
	if rt == "ignite":   # 星火燎原：再向外抛 8 团（落在 460–560 环带）
		for i in 8:
			blobs.append([c + Vector2.from_angle(TAU * float(i) / 8.0 + 0.2) * lerpf(R * 0.9, R * 1.08, float(i % 2)), t_fall + span + 0.05 * float(i % 3)])
	var pre: Array = []
	if rt == "meteor":   # 熔岩天降：喷发前先落一轮 6 发熔岩弹预热（各 3%）
		for i in 6:
			pre.append([_spiral(c, R * 0.8, i, 6, 1.1), 0.05 + 0.05 * float(i)])
	var v2: bool = _ey_v2(u)
	if v2:   # 海底火山 ①：地面压暗，暗红裂纹从落点渗开、越来越亮（压力往上顶），裂缝里一串串气泡往上冒
		var vs: float = PF.vseed(u, c)
		u.shape({"kind": "circle", "c": c, "r": R * 0.6, "col": _eyc(Color(0.02, 0.0, 0.0)), "fill": 0.35, "life": t_col + 0.1, "layer": "back"})
		PF.crack_net(u, _eyf(), c, R * 0.75, 9 + int(PF.h(vs + 1.0) * 4.0), PF.h(vs + 2.0) * TAU, vs, t_col, Color(0.62, 0.3, 0.14) if _ey_px() else Color(0.6, 0.22, 0.18), Color(1.15, 0.78, 0.48) if _ey_px() else Color(1.15, 0.7, 0.5), 20.0)   # 裂缝贴图的冷 / 热乘色：只改颜色时换成同亮度、偏橙的一对（原来那对会把换过色的裂缝又乘回红）
		_ey_bubbles(u, c, R * 0.6, t_col, vs)
		pass   # 鼓包（fx_ey_dome）用户 10-30 改成「熔岩池 + 熔岩」后不用
	# 龟裂：8 道裂纹从落点往外爬（0.4 秒）
	for i in (0 if v2 else 8):
		var ang: float = TAU * float(i) / 8.0 + 0.3 * float(i % 3)
		var pa: Vector2 = c
		for kq in 4:
			var pb: Vector2 = c + Vector2.from_angle(ang + 0.18 * float((kq * 5 + i) % 3 - 1)) * (40.0 + 45.0 * float(kq + 1))
			u.shape({"kind": "line", "a": pa, "b": pb, "w": 5.0 - float(kq), "col": col.lerp(_eyc(Color(1, 0.9, 0.5)), 0.3), "life": t_col + 0.3 - 0.08 * float(kq), "delay": 0.08 * float(kq)})
			pa = pb
	if not v2:
		u.shape({"kind": "circle", "c": c, "r": 140.0, "col": _eyc(Color(1.0, 0.35, 0.05)), "fill": 0.3, "life": t_col + 0.05})
		_ring(u, c, 140.0, 20.0, col.lerp(Color.WHITE, 0.4), t_col, 4.0)
	# 熔岩块：从火柱顶上落下（下落小球带速度）+ 落地溅射帧条
	var top: Vector2 = c + Vector2(0.0, -620.0)
	for bi in blobs.size():
		var p: Vector2 = blobs[bi][0]
		var tl: float = blobs[bi][1]
		var fl: float = 0.16
		if v2:   # 海底火山 ③：火山弹（fx_ey_bomb，拖着黑烟）雨点般斜砸下来；落地留浮石（fx_ey_pumice 4 种）从亮橙冷成黑
			var hb: float = PF.h(p.x * 0.017 + p.y * 0.031)
			var dl2: float = 0.06 * PF.h(hb * 37.0)
			var p0: Vector2 = p + Vector2(-140.0 - 120.0 * hb, -420.0 - 160.0 * PF.h(hb * 5.0))
			u.strip(_eyt(EY_BOMB), p0, {"o": _ey_bomb_o(u), "sc": 0.45 + 0.3 * hb, "ang": (p - p0).angle() - PI / 4.0, "life": fl, "delay": tl - fl + dl2, "v": (p - p0) / fl})
			u.strip(_eyt(EY_PUMICE), p, {"layer": "back", "f": int(hb * 97.0) % 4, "sc": 0.55 + 0.55 * PF.h(hb * 13.0), "sx": -1.0 if hb < 0.5 else 1.0,
				"life": 2.6, "fade": 0.6, "delay": tl + dl2, "col": Color(1.25, 1.1, 1.0), "col1": Color(0.2, 0.17, 0.17), "cold": 1.4})
			if bi % 3 == 0:
				PF.particles(u, p, 60, "ult_burst_s", [_eyc(Color(1.0, 0.45, 0.1))], tl + dl2, hb * 40.0, 80.0)
		else:
			u.shape({"kind": "circle", "c": top.lerp(p, 0.55), "r": 12.0, "col": _eyc(Color(1.0, 0.55, 0.15)), "fill": 0.95, "life": fl, "delay": tl - fl,
				"v": (p - top.lerp(p, 0.55)) / fl})
			u.strip("fx_eyja_lava_splash", p, {"sc": 2.0, "delay": tl, "o": Vector2(40, 50)})
			_ring(u, p, 120.0, 20.0, _eyc(Color(1.0, 0.5, 0.15)), 0.3, 5.0, tl)
	for pi in pre.size():
		var pp: Vector2 = pre[pi][0]
		var tp: float = pre[pi][1]
		u.shape({"kind": "circle", "c": pp + Vector2(-40, -360), "r": 14.0, "col": _eyc(Color(1.0, 0.5, 0.1)), "fill": 0.95, "life": 0.18, "delay": tp - 0.18 + 0.05,
			"v": Vector2(40, 360) / 0.18})
		u.strip("fx_fire_explode", pp, {"sc": 1.4, "delay": tp + 0.05})
	o.play_vis_anim("attack")
	# 段表 lava_t / lava_n（docs/216 §7 v2）：熔岩地面跳数 / 持续缩短，合计份额不变（每跳 ey_lava_frac / 跳数）
	return {"c": c, "R": R, "t_col": t_col, "col_done": false, "blobs": blobs, "bi": 0, "fseg": {}, "fall_end": t_fall + span + (0.2 if rt == "ignite" else 0.0),
		"filled": false, "pre": pre, "pi": 0, "pseg": {}, "lava_r": Bal.v("ult/ey_lava_r", 300.0), "lava_t": u.seg("eyjafjalla", "lava_t", Bal.v("ult/ey_lava_t", 2.2)),
		"lava_n": maxi(1, int(u.seg("eyjafjalla", "lava_n", Bal.v("ult/ey_lava_n", 5.0)))), "tick": 0, "t_lava": t_fall + span + 0.05, "fall_frac": 0.5 if rt == "ignite" else Bal.v("ult/ey_fall_frac", 0.6),
		"pool": false, "fx": [], "v2": v2}


static func _ey_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	var col: Color = u._col(o)
	var er: float = R * (1.0 - _edge_w())
	while int(a.pi) < a.pre.size() and t >= float(a.pre[int(a.pi)][1]) + 0.05:
		var pp: Vector2 = a.pre[int(a.pi)][0]
		a.pi = int(a.pi) + 1
		for e in u.in_circle(pp, 110.0):
			_hit(u, a, o, e, 0.03, {"src": "熔岩弹", "pre": true, "edge": e.pos.distance_to(c) > er})
	if not a.col_done and t >= float(a.t_col):
		a.col_done = true   # 火柱：25%，只打中心半径 140
		var top: Vector2 = c + Vector2(0.0, -640.0)
		if a.get("v2", false):   # 喷发 v2：顿帧 + _ey_erupt（火山锥鼓起 + 火山口喷发 + 黑蒸汽）；不画程序带子 / 旧爆炸帧条
			u.g.vfx.stop(Bal.v("ult/ey_hitstop", 0.1), "ult", true)
			var n0: int = u.shapes.size()
			_ey_erupt(u, c, R, a)
			if Bal.v("ult/ey_fx_v3", 1.0) > 0.0:   # 打击感（10-31）：喷发冲击帧（熔岩柱 + 崩飞碎块进剪影）+ 外圈四团暗灰火山灰逐帧烟尘往外推
				for i in range(n0, u.shapes.size()):   # 熔岩柱原来晚 0.03 秒出，冲击帧那一拍它还不在：喷发那一刻就冒
					if str(u.shapes[i].get("name", "")) == _eyt(EY_FOUNT):
						u.shapes[i].age = 0.0
				PF.hf_since(u, n0, [_eyt(EY_FOUNT), "fx_ul_rock", "fx_ul_rock2"])
				PF.hf_on(u, a)
				var vs4: float = PF.vseed(u, c) + 21.0
				for q in 4:
					var hq: float = PF.h(vs4 + q * 1.9)
					var dq := Vector2.from_angle(TAU * (q + hq * 0.6) / 4.0)
					PF.dust(u, c + dq * R * (0.3 + 0.2 * hq), 210.0 + 80.0 * hq, 0.08 + 0.05 * q, vs4 + q, dq * (60.0 + 40.0 * hq) + Vector2(0, -20), _eyc(Color(0.62, 0.55, 0.55)))
			PF.particles(u, c, 300, "ult_burst", [_eyc(Color(0.85, 0.32, 0.06))], 0.04, PF.vseed(u, c), 260.0)
			PF.heave(u, c, 160.0, PF.vseed(u, c) + 3.0)
			u.light(c, 380.0, _eyc(Color(1.0, 0.5, 0.15)), 0.5)
		if not a.get("v2", false):
			u.shape({"kind": "band", "a": c + Vector2(0, 20), "b": top, "w": 290.0, "col": _eyc(Color(1.0, 0.42, 0.08)), "fill": 0.5, "life": 0.6})
			u.shape({"kind": "band", "a": c + Vector2(0, 10), "b": top + Vector2(0, 60), "w": 120.0, "col": _eyc(Color(1.0, 0.92, 0.6)), "fill": 0.85, "life": 0.45})
			u.shape({"kind": "circle", "c": c, "r": 150.0, "col": _eyc(Color(1.0, 0.8, 0.4)), "fill": 0.6, "life": 0.3})
			u.strip("fx_eyja_ignite_boom", top, {"sc": 3.2})
			u.strip("fx_missile_explode", c, {"sc": 2.4})
			_ring(u, c, 160.0, 30.0, _eyc(Color(1.0, 0.85, 0.5)), 0.35, 10.0)
		for i in (0 if a.get("v2", false) else 8):   # 火柱两侧往上喷的火星
			u.shape({"kind": "dots", "c": c + Vector2(-110.0 + 220.0 * float(i) / 7.0, -20.0), "r": 22.0, "n": 5, "col": _eyc(Color(1.0, 0.7, 0.3)), "life": 0.5,
				"v": Vector2((float(i) - 3.5) * 40.0, -900.0 - 80.0 * float(i % 3))})
		for e in u.in_circle(c, R):
			var de: float = e.pos.distance_to(c)
			_hit(u, a, o, e, Bal.v("ult/ey_col_frac", 0.25), {"src": "火柱" if de <= 140.0 else "热浪", "edge": de > er})
		_ring(u, c, R, 140.0, _eyc(Color(1.0, 0.6, 0.25)), 0.4, 12.0 if not a.get("v2", false) else 6.0)
		if not a.get("v2", false):
			u.shape({"kind": "circle", "c": c, "r": R, "col": _eyc(Color(1.0, 0.45, 0.1)), "fill": 0.16, "life": 0.3})
		o.screen_shake(0.8)
	# 熔岩落下：每块打落点 120 内；全部落完时圈内没被砸到的补一下（落满）
	var ff: float = a.fall_frac
	while int(a.bi) < a.blobs.size() and t >= float(a.blobs[int(a.bi)][1]):
		var p: Vector2 = a.blobs[int(a.bi)][0]
		a.bi = int(a.bi) + 1
		for e in u.in_circle(p, 120.0):
			if a.fseg.has(int(e.id)):
				continue
			a.fseg[int(e.id)] = true
			_hit(u, a, o, e, ff + _ey_out(a, e), {"src": "熔岩", "edge": e.pos.distance_to(c) > er})
	if not a.filled and t >= float(a.fall_end):
		a.filled = true
		for e in u.in_circle(c, R):
			if a.fseg.has(int(e.id)):
				continue
			a.fseg[int(e.id)] = true
			_hit(u, a, o, e, ff + _ey_out(a, e), {"src": "熔岩", "edge": e.pos.distance_to(c) > er})
	# 熔岩地面：半径 300，2.5 秒，每 0.5 秒一跳（合计 15%）
	var lr: float = a.lava_r
	if not a.pool and t >= float(a.t_lava):
		a.pool = true
		var lt: float = float(a.lava_t) + 0.2
		if a.get("v2", false):   # 熔岩地面 v2：池子已在喷发时铺开（_ey_erupt），这里不再另铺
			pass
		else:
			u.shape({"kind": "circle", "c": c, "r": lr, "col": _eyc(Color(0.55, 0.1, 0.02)), "fill": 0.45, "life": lt})
			u.shape({"kind": "ring", "c": c, "r": lr, "w": 4.0, "col": _eyc(Color(1.0, 0.45, 0.1)), "life": lt})
		for i in (0 if a.get("v2", false) else 12):
			u.strip("fx_eyja_lava_pool", _spiral(c, lr * 0.82, i, 12, 0.7), {"sc": 1.7, "layer": "back", "loop": true, "life": lt, "fps": 8.0 + float(i % 3)})
	var n_t: int = a.lava_n
	while bool(a.pool) and int(a.tick) < n_t and t >= float(a.t_lava) + float(a.lava_t) * float(int(a.tick) + 1) / float(n_t):
		a.tick = int(a.tick) + 1
		for e in u.in_circle(c, lr):
			_hit(u, a, o, e, Bal.v("ult/ey_lava_frac", 0.15) / float(n_t), {"src": "熔岩地面", "edge": false})
		if a.get("v2", false):
			PF.particles(u, c + Vector2.from_angle(float(a.tick) * 2.4) * lr * 0.4, 60, "ult_ember", [_eyc(Color(1.0, 0.45, 0.12))], 0.0, float(a.tick) * 7.0, lr * 0.5)
		else:
			u.shape({"kind": "dots", "c": c, "r": lr * 0.9, "n": 20, "col": _eyc(Color(1.0, 0.6, 0.2)), "life": 0.4, "v": Vector2(0, -60)})
	return bool(a.pool) and int(a.tick) >= n_t


## 艾雅法拉 v2「海底火山」（协调人 10-30 转用户认可的新设计）：① 地面压暗、暗红裂纹渗开越来越亮、裂缝里一串串气泡往上冒（压力往上顶）
## → ② 顿帧、地面撑破：碎块崩飞、熔岩从裂口冲起（fx_ey_fount）、黑蒸汽往上翻，熔岩池同时从裂口漫开（0.9 秒铺满、判定结束后再留 1.6 秒结壳）
##   （水环、火山锥、地壳鼓包用户先后说去掉；10-30「熔岩池 + 熔岩更合理、熔岩池太快了」）
## → ③ 火山弹（fx_ey_bomb）拖黑烟雨点般斜砸，落地浮石（fx_ey_pumice）从亮橙冷成黑 → 中间熔岩池结壳。判定 / 时序 / 伤害不动。
## 旧注：龟裂 = 熔岩色分叉裂网（乌尔比安 4 种裂缝转色）；火柱 = 顿帧 + Codex 火柱关键帧窜起冷却 + 粒子 + 隆起；
## 熔岩块 = Codex 熔岩块关键帧（拖尾下落 → 落地溅射）；熔岩地面 = Codex 地纹铺成整张圆池、慢慢结壳 + 冒火星。判定 / 时序不动
const EY_FORKS := ["fx_ey_fork1", "fx_ey_fork2", "fx_ey_fork3", "fx_ey_fork4"]


const EY_POOL := "fx_ey_pool"


const EY_STEAM := "fx_ey_steam"


const EY_FOUNT := "fx_ey_fount"


const EY_BOMB := "fx_ey_bomb"


const EY_PUMICE := "fx_ey_pumice"


## 气泡：沿 8 个渗口，每口一串 5–7 颗由小到大往上冒、冒到顶破掉；铺满蓄压的 t_col 秒
static func _ey_bubbles(u, c: Vector2, r: float, dur: float, vs: float) -> void:
	for k in 8:
		var hk: float = PF.h(vs + k * 3.7)
		var p: Vector2 = c + Vector2.from_angle(TAU * (k + hk) / 8.0) * r * (0.25 + 0.7 * PF.h(hk * 11.0))
		var n: int = 5 + int(PF.h(hk * 7.0) * 3.0)
		for m in n:
			var hm: float = PF.h(hk * 13.0 + m)
			u.shape({"kind": "circle", "c": p + Vector2((hm - 0.5) * 14.0, 0.0), "r": 3.0 + 3.0 * float(m) / n, "col": _eyc(Color(0.75, 0.88, 0.9)), "fill": 0.75,
				"life": 0.35 + 0.2 * hm, "delay": dur * float(m) / (n + 1) * (0.6 + 0.4 * hk), "v": Vector2((hm - 0.5) * 20.0, -110.0 - 60.0 * hm)})


## 喷发：地面鼓起（隆起暗影 + 三圈地块顶起）+ 黑蒸汽裹着熔岩柱往上翻 + 底部翻滚水环往外推 + 一点橙色粒子
static func _ey_erupt(u, c: Vector2, R: float, a: Dictionary) -> void:
	# 用户 10-30：「直接出现个火山有点奇怪」→ 鼓包被撑破：地壳碎块往外崩飞（高抛 + 一圈顶起）、熔岩从裂口喷泉般冲上去（fx_ey_fount 底部贴地）、
	# 黑蒸汽从裂口翻起；不再画火山锥
	var vs: float = PF.vseed(u, c) + 9.0
	u.shape({"kind": "ellipse", "c": c + Vector2(0, 6), "rx": R * 0.45, "ry": R * 0.22, "col": _eyc(Color(0.05, 0.02, 0.02)), "fill": 0.6, "life": 0.9, "layer": "back"})
	for q in 14:   # 地壳碎块往外崩飞
		var hq: float = PF.h(vs + q * 2.3)
		var dv := Vector2.from_angle(TAU * (q + hq) / 14.0)
		PF.rock(u, c + dv * 60.0 * hq, dv * (160.0 + 160.0 * hq), 300.0 + 200.0 * PF.h(hq * 7.0), hq, 0.6 + 0.3 * hq, 0.0)
	for i in 3:
		PF.heave(u, c, R * (0.25 + 0.22 * i), vs + i, 0.04 * i)
	if u.fx_ready(_eyt(EY_FOUNT)):
		u.strip(_eyt(EY_FOUNT), c + Vector2(0, 12), {"o": Vector2(95, 352), "sc": 0.7, "sc1": 1.6, "scd": 0.14, "delay": 0.03, "life": 0.75, "fade": 0.35,
			"col": Color(0.95, 0.85, 0.82), "col1": Color(0.55, 0.28, 0.22), "cold": 0.35})
	if u.fx_ready(_eyt(EY_STEAM)):
		var sh: float = float(u._strip_tex(_eyt(EY_STEAM)).get_height())
		var sw: float = float(u._strip_tex(_eyt(EY_STEAM)).get_width())
		for m in 3:
			var off := Vector2((float(m) - 1.0) * 70.0, 0.0)
			u.strip(_eyt(EY_STEAM), c + off + Vector2(0, 16), {"o": Vector2(sw * 0.5, sh * 0.95), "sc": 0.7 + 0.15 * m, "sc1": 1.05 + 0.15 * m, "scd": 0.6,
				"sx": -1.0 if m == 1 else 1.0, "life": 1.5, "fade": 0.7, "delay": 0.1 + 0.05 * m, "v": Vector2((float(m) - 1.0) * 30.0, -60.0),
				"col": Color(1.0, 0.95, 0.95, 0.9), "col1": Color(0.75, 0.75, 0.78, 0.75), "cold": 1.2})
	PF.particles(u, c, 220, "ult_burst_s", [_eyc(Color(1.0, 0.5, 0.15))], 0.02, vs, 170.0)
	# 熔岩池（用户 10-30「熔岩池 + 熔岩更合理、熔岩池太快了」）：喷发那一刻从裂口开始漫开，0.9 秒铺满，判定结束后再留 1.6 秒慢慢结壳淡掉
	var lr: float = float(a.lava_r)
	var pr: float = PF.tex_w(u, _eyt(EY_POOL)) * 0.5 * 0.92
	var tl: float = float(a.t_lava) - float(a.t) + float(a.lava_t) + 1.6
	u.strip(_eyt(EY_POOL), c, {"layer": "back", "sc": lr * 0.15 / pr, "sc1": lr / pr, "scd": 0.9, "sx": -1.0 if PF.h(vs) < 0.5 else 1.0, "life": tl, "fade": 1.2,
		"col": Color(0.95, 0.85, 0.8, 0.9), "col1": Color(0.4, 0.33, 0.32, 0.9), "cold": tl - 0.4})


static func _ey_bomb_o(u) -> Vector2:   # 火山弹贴图里岩块在右下 0.72 处（烟拖在左上），原点放在岩块上
	var t: Texture2D = u._strip_tex(_eyt(EY_BOMB))
	return Vector2(t.get_width() * 0.72, t.get_height() * 0.72) if t != null else Vector2.ZERO


## 只改颜色（docs/259 §8，11-06 用户：原版画面 / 节奏 / 体量 / 音效全部不动，只把配色对齐到普攻 / 技能定稿的熔岩色阶）：开关 ult/px_plane_eyjafjalla（缺省关）。
## 开着时贴图换用 tools/ult_eyja_recolor.py 烤的 fx_ey_*_pxe（暖色按亮度对位换到熔岩 9 阶，纯红 / 深红落到偏橙的暖红；灰黑岩壳 / 蒸汽不动），程序色走同一个映射 _eyc
const EY_RAMP := [Color("#1a0705"), Color("#4a110a"), Color("#8f1d0d"), Color("#d2330f"), Color("#f6561a"), Color("#ff8a3d"), Color("#ffaa45"), Color("#ffd59a"), Color("#fff0e0")]


const EY_RAMP_L := [0.043, 0.112, 0.204, 0.322, 0.454, 0.617, 0.709, 0.854, 0.949]


static func _ey_px() -> bool:
	return Bal.v("ult/px_plane_eyjafjalla", 0.0) > 0.0


static func _eyt(n: String) -> String:
	return n + "_pxe" if _ey_px() else n


static func _eyf() -> Array:
	return EY_FORKS.map(func(n): return n + "_pxe") if _ey_px() else EY_FORKS


## 程序色同贴图映射：暖色（红≥绿≥蓝、饱和度够）换到熔岩阶上亮度相同的位置；HDR 色先按最大通道归一、映射后乘回；其余原样
static func _eyc(c: Color) -> Color:
	if not _ey_px():
		return c
	var m: float = maxf(1.0, maxf(c.r, maxf(c.g, c.b)))
	var r: float = c.r / m
	var gg: float = c.g / m
	var b: float = c.b / m
	var mx: float = maxf(r, maxf(gg, b))
	var mn: float = minf(r, minf(gg, b))
	var sat: float = (mx - mn) / maxf(mx, 0.004)
	if not (r >= gg and gg >= b - 0.03 and sat > 0.3 and (mx > 0.47 or sat > 0.75)):
		return c
	var key: float = maxf(0.2126 * r + 0.7152 * gg + 0.0722 * b, 0.35 * mx)
	var t: float = 0.0
	for i in EY_RAMP_L.size() - 1:
		if key >= EY_RAMP_L[i]:
			t = float(i) + clampf((key - EY_RAMP_L[i]) / (EY_RAMP_L[i + 1] - EY_RAMP_L[i]), 0.0, 1.0)
	var i0: int = int(floor(t))
	var i1: int = mini(i0 + 1, EY_RAMP.size() - 1)
	var o: Color = (EY_RAMP[i0] as Color).lerp(EY_RAMP[i1], t - float(i0))
	return Color(o.r * m, o.g * m, o.b * m, c.a)


static func _ey_v2(u) -> bool:
	return Bal.v("ult/ey_fx_v2", 1.0) > 0.0 and u.fx_ready(_eyt(EY_FOUNT)) and u.fx_ready(_eyt(EY_BOMB)) and u.fx_ready(_eyt(EY_PUMICE)) and u.fx_ready(_eyt(EY_POOL))


## 熔岩地面（半径 lava_r）外的人吃不到地面那 15%：落熔岩时直接补上，圈内每人合计都是 1（10-30 对齐表：原来外圈精英 / Boss 只掉 85%）
static func _ey_out(a: Dictionary, e: Dictionary) -> float:
	return Bal.v("ult/ey_lava_frac", 0.15) if e.pos.distance_to(a.c) > float(a.lava_r) else 0.0

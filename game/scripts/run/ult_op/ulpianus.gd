## docs/415 第 5 步：ulpianus 的终结技招式（由 ult_moves.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves.gd"


## 乌尔比安打击感试点（10-31，pixfx §6.6）：冲击帧剪影 + 冲锋拖影 + 团块尘；0 = 10-30 用户认可版
static func _ul_v3() -> bool:
	return Bal.v("ult/ul_fx_v3", 1.0) > 0.0


# ================================================================ 乌尔比安（§4.5）：掷锚 → 沿锁链冲过去 → 落地 4 圈裂地


static func _ul_start(u, o, aim: Vector2) -> Dictionary:
	var rt := _route(o)
	var c: Vector2 = aim if aim != Vector2.INF else o.pos
	var sc: float = Bal.v("ult/ul_r", 615.0) / 440.0 * (410.0 / 440.0 if rt == "drag" else 1.0)
	# 四圈实心圆由内往外依次裂开：每圈对圈内敌人打 ult/ul_ring（0.6）份预算，锁链 ult/ul_path（0.2），每名敌人合计至多 1 份（cap / fr）——
	# 小怪在它所在的最内一圈就倒；精英 / Boss 裂地第一下补满 1 份（docs/198 §3.4 对齐，10-30）
	var uf: float = Bal.v("ult/ul_ring", 0.6)
	return {"k": "ulpianus", "cap": 1.0, "fr": {}, "sc": sc, "p0": o.pos, "c": c, "ta": Bal.v("ult/ul_throw", 0.18), "td": Bal.v("ult/ul_dash", 0.22),
		"hw": 110.0 if rt == "rift" else 80.0, "rift": rt == "rift", "drag": rt == "drag", "pseg": {}, "landed": false, "thrown": false,
		"rs": [110.0 * sc, 220.0 * sc, 330.0 * sc, 440.0 * sc], "fs": [uf, uf, uf, uf], "ring": 0, "segs": [{}, {}, {}, {}]}


static func _ul_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var p0: Vector2 = a.p0
	var c: Vector2 = a.c
	var ta: float = a.ta
	var td: float = a.td
	if t < ta:   # 锚飞出去
		var tip: Vector2 = p0.lerp(c, t / ta)
		_ul_anchor(u, a, tip, (c - p0).angle())
		_ul_chain(u, a, o.pos, tip, (c - p0).angle())
		return false
	if not a.thrown:
		a.thrown = true
		_ul_anchor(u, a, c, (c - p0).angle())   # 锚扎在落点，等他冲过来
		_ring(u, c, 90.0, 20.0, COL_STEEL, 0.25, 5.0)
		if Bal.v("ult/ul_crack_v2", 1.0) > 0.0 and u.fx_ready(UL_CRACK):
			_ul_pre(u, a, c)
		if a.drag:   # 不容挣脱：锚落地瞬间把半径 560 内的敌人往落点拖 120
			for e in u.in_circle(c, 560.0 * float(a.sc) / (410.0 / 440.0)):
				if not e.boss and e.pos.distance_to(c) > 30.0:
					g.enemies_sys.apply_kb(e, (c - e.pos).normalized() * _kb_v(120.0) * (0.5 if e.elite else 1.0))
	if not a.landed:   # 沿锁链冲过去：队长本人位移，期间无敌
		var k: float = clampf((t - ta) / td, 0.0, 1.0)
		var p: Vector2 = p0.lerp(c, k * k)
		g.ppos = p
		o.pos = p
		g.invuln = maxf(g.invuln, 0.15)
		g.invuln_move_until = g.t + 0.15
		var hw: float = a.hw
		for e in u.in_band(p0, p, hw * 0.5):
			if a.pseg.has(int(e.id)):
				continue
			a.pseg[int(e.id)] = true
			_hit(u, a, o, e, Bal.v("ult/ul_path", 0.2), {"src": "锁链", "stun": 0.8 if a.rift else 0.0, "pre": true})   # pre：冲击帧留给第一圈裂地
			if a.rift and not e.boss:
				g.enemies_sys.add_cc(e, 0.8, -INF, "airborne")
		u.shape({"kind": "band", "a": p0, "b": p, "w": hw, "col": COL_STEEL, "fill": 0.07, "life": 0.1})
		if _ul_v3() and k > 0.3 and int(t * 60.0) % 2 == 0:   # 冲锋拖影（smear）：身后一条拉长的淡带，代替补间（pixfx §6.6）
			u.shape({"kind": "band", "a": p.lerp(p0, 0.35), "b": p, "w": 46.0, "col": Color(0.75, 0.9, 1.0), "fill": 0.35, "life": 0.06})
		_ul_chain(u, a, o.pos, c, (c - p0).angle())
		if k >= 1.0 and not a.landed:
			a.landed = true
			a["land_t"] = t
			_fx_end(u, a)   # 落地：收锚、收锁链
			if g.get("map") != null and g.map.has_method("push_out"):
				g.ppos = g.map.push_out(g.ppos, 12.0)
				o.pos = g.ppos
			var hw4 = o.get("hw")   # 落地后 5 秒锚击间隔 −30%：沿用 S3 的 haste 计时（他的数据里没有这个计时就跳过）
			if hw4 is Dictionary and hw4.has("timers"):
				hw4.timers["haste"] = maxf(float(hw4.timers.get("haste", 0.0)), Bal.v("ult/ul_haste", 5.0))
			o.play_vis_anim("attack")
		return false
	var lt: float = a.land_t
	var rs: Array = a.rs
	var lc: Vector2 = c
	while int(a.ring) < 4 and t >= lt + 0.18 * float(a.ring):
		var i: int = int(a.ring)
		var opt := {"src": "裂地"}
		if i == 3:
			opt["stun"] = Bal.v("ult/ul_stun", 1.2)
		var r: float = rs[i]
		var r0: float = 0.0 if i == 0 else float(rs[i - 1])
		for e in u.in_circle(lc, r):
			if a.segs[i].has(int(e.id)):
				continue
			a.segs[i][int(e.id)] = true
			var op: Dictionary = opt.duplicate()
			op["edge"] = e.pos.distance_to(lc) > float(rs[3]) * (1.0 - _edge_w())
			if i == 3 and e.pos.distance_to(lc) > 1.0:
				op["kb"] = (e.pos - lc).normalized() * _kb_v(Bal.v("ult/ul_kb", 200.0))
			_hit(u, a, o, e, 1.0 if (e.elite or e.boss or e.get("part", false)) else float(a.fs[i]), op)
		var col: Color = COL_STEEL.lerp(Color(1.0, 0.55, 0.3), 0.25 * i)
		_ring(u, lc, r, maxf(30.0, r0), col, 0.35, 8.0 + 2.0 * i)
		# 裂地：v2 = pixgen 整条裂缝沿圈接成一圈 + 掀起地块 / 尘土（_ul_crack_v2）；0 = fx_ult_ulpianus_crack_back 弧状拼接段（地面层）
		if Bal.v("ult/ul_crack_v2", 1.0) > 0.0 and u.fx_ready(UL_CRACK):
			_ul_crack_v2(u, a, lc, i, r, r0)
		else:
			_arc(u, "fx_ult_ulpianus_crack_back", lc, r, {"layer": "back", "fps": 14.0, "life": 0.7, "a0": 0.21 * i})
		# 沿圈撒喷发单元（fx_ult_ulpianus_burst_front，底部中心；喷 0–3 / 落 4–7）
		var nb: int = clampi(roundi(TAU * r / 140.0), 5, int(Bal.v("ult/ul_burst_fx", 14.0)))
		var bsc: float = 0.6 + 0.07 * i   # 水柱是竖着的高度，外圈也压在 0.8 以内，免得顶上一圈高出伤害区太多
		for j in nb:
			var ang: float = 0.37 * i + TAU * (float(j) + 0.5 * float(i % 2)) / float(nb)
			u.strip("fx_ult_ulpianus_burst_front", lc + Vector2.from_angle(ang) * r, {"o": Vector2(64, 192), "sc": bsc,
				"delay": 0.02 * float((j * 3) % 4)})
		o.screen_shake(0.35 + 0.15 * i)
		a.ring = i + 1
	return int(a.ring) >= 4 and t >= lt + 0.18 * 3.0 + 0.1


## 裂地 v2（ult/ul_crack_v2，缺省 1；0 = 原弧状拼接段。pixgen 出的大贴图 + 代码动画，docs/199 §7.6）。用户 10-30 两轮反馈：
## 放射 6 条「像大海星」→ 沿圈粗裂缝「力量感不够」→ 本版按「不规整 + 明暗冷却 + 地面隆起 + 前后节奏」：
##   预兆：锚扎地时落点先冒几道细裂纹（_ul_pre）；
##   裂网：第一圈裂开时从落点放 UL_CRACKS 条分叉裂缝（fx_ul_crack_fork，左端粗、往右变细带分叉，原点左端中心），
##         长短 / 角度 / 起裂时刻都按哈希错开，跟着四圈的时序逐段往外长；先爆亮再冷成暗色余烬（col1）；
##   隆起：每圈沿圈地块（fx_ul_rock）被顶起一小跳落回，少数高飞；第一圈尘土环扩散，最外圈尘土墙（fx_ul_dust_wall 截段）往外推；
##   余震：最外圈 0.3 秒后再跳一批碎石。水柱、范围环照旧。只画画面：不调 u.hit、不抽模拟随机数（散布按 _ulh 哈希）
const UL_CRACK := "fx_ul_crack_line"


const UL_FORKS := ["fx_ul_crack_fork", "fx_ul_crack_fork2", "fx_ul_crack_fork3", "fx_ul_crack_fork4"]   # 变体（用户 10-30「多做几种」）


const UL_CRACKS := 13


const UL_HOT := Color(1.0, 1.0, 1.0)


const UL_COLD := Color(0.42, 0.4, 0.48)


static func _ul_tex(u) -> String:
	return UL_FORK if u.fx_ready(UL_FORK) else UL_CRACK


## 预兆：锚扎进落点那一刻，落点冒几道短而暗的细裂纹，等他冲过来（约 0.22 秒）
static func _ul_pre(u, a: Dictionary, c: Vector2) -> void:
	var name := _ul_tex(u)
	var t: Texture2D = u._strip_tex(name)
	var tw: float = t.get_width() / A.hires_of(t) * u.g.PX
	for j in 5:
		u.strip(name, c, {"layer": "back", "ang": TAU * (j + _ulh(j + 40.0)) / 5.0, "o": Vector2(0.0, t.get_height() * 0.5),
			"sx": (90.0 + 40.0 * _ulh(j + 50.0)) / tw, "sy": 0.35, "rev": float(a.td), "life": float(a.td) + 0.5, "fade": 0.3,
			"col": Color(0.55, 0.7, 0.8, 0.7)})


static func _ul_crack_v2(u, a: Dictionary, lc: Vector2, i: int, r: float, r0: float) -> void:
	var R: float = float(a.rs[3])
	var span: float = 0.18 * 3.0
	if i == 0:   # 裂网一次铺好，靠 delay / rev 跟着四圈往外长；每次出招按 vseed 挑变体、条数、角度、长短、镜像
		if _ul_v3():
			a["hf"] = true   # 冲击帧剪影（打击感试点，pixfx §6.6）
			u.act["hf"] = true
		var vs: float = PF.vseed(u, lc)
		a["vs"] = vs
		var base: float = (a.c - a.p0).angle() if a.c.distance_to(a.p0) > 1.0 else 0.0
		var nc: int = UL_CRACKS - 2 + int(_ulh(vs + 3.0) * 5.0)   # 11–15 条
		var turn: float = (_ulh(vs + 5.0) - 0.5) * 0.6   # 整体偏一点，第一条不再死对冲锋方向
		for j in nc:
			var name := PF.pick(u, UL_FORKS, vs * 0.37 + j * 1.7)
			if name == "":   # 变体都没导入（新拉的工作树没 ensure_imported）时别拿空贴图
				name = UL_CRACK
			var t: Texture2D = u._strip_tex(name)
			var tw: float = t.get_width() / A.hires_of(t) * u.g.PX
			var h1: float = _ulh(j + 1.0 + vs)
			var h2: float = _ulh(j + 21.0 + vs)
			var ang: float = base + turn + TAU * (float(j) + (h1 - 0.5) * 0.75) / nc
			var lk: float = 0.62 + 0.45 * h2   # 长短不一，长的伸出外圈一点
			var big: bool = _ulh(j + 9.0 + vs) < 0.33
			var dl: float = 0.06 * _ulh(j + 33.0 + vs)
			u.strip(name, lc, {"layer": "back", "ang": ang, "o": Vector2(0.0, t.get_height() * 0.5), "hf": true,
				"sx": R * lk / tw, "sy": (0.85 if big else 0.55) * (1.0 if _ulh(j + 17.0 + vs) < 0.5 else -1.0),
				"delay": dl, "rev": span * lk + 0.08, "rev0": 0.18, "life": span + 1.6, "fade": 0.7,
				"col": UL_HOT, "col1": UL_COLD, "cold": span + 0.45})
		u.light(lc, R * 0.8, Color(0.4, 0.9, 1.0), 0.35)
		if u.fx_ready("fx_ul_dust_ring"):   # 贴图半径约 210，只给第一圈，放到外圈像素格会糊成大块
			var dt: Texture2D = u._strip_tex("fx_ul_dust_ring")
			var dr: float = dt.get_width() * 0.5 / A.hires_of(dt) * u.g.PX
			u.strip("fx_ul_dust_ring", lc, {"layer": "back", "sc": r * 0.6 / dr, "sc1": r * 1.15 / dr, "scd": 0.35,
				"life": 0.55, "fade": 0.3, "col": Color(1, 1, 1, 0.7)})
	# 隆起：沿这一圈地块被顶起一小跳落回；每 4 块里 1 块高飞
	var nr: int = roundi(TAU * r / 120.0 * Bal.v("ult/ul_rock_fx", 1.0))
	for q in nr:
		var hh: float = _ulh(i * 31.0 + q * 7.0 + float(a.get("vs", 0.0)))
		var dirv: Vector2 = Vector2.from_angle(0.37 * i + float(a.get("vs", 0.0)) + TAU * (q + 0.6 * hh) / maxf(1.0, nr))
		var p: Vector2 = lc + dirv * r * (0.86 + 0.16 * hh)
		var high: bool = q % 4 == 0
		var vy: float = (260.0 + 160.0 * hh + 30.0 * i) if high else (110.0 + 60.0 * hh)
		_ul_rock(u, p, dirv * ((60.0 + 80.0 * hh) if high else 25.0), vy, hh, (0.55 if high else 0.45) + 0.06 * i, 0.02 * (q % 3))
		if q % 3 == 0:
			u.debris(p, Color(0.35, 0.8, 0.95), 2 if i < 3 else 3)
			u.grain("bfx_dust", p, dirv, Color(0.55, 0.6, 0.62), 3)
	if i == 3:
		# 尘土墙（同张截段排一圈）改逐帧烟尘：外圈 7 团、延迟错开、往外推（pixfx §6.6 烟尘；预审曾报尘土墙拼接）；ult/ul_fx_v3 0 = 旧尘土墙
		if not _ul_v3():
			_ul_wall(u, lc, r)
		for q in (7 if _ul_v3() else 0):
			var hq: float = _ulh(q * 4.1 + float(a.get("vs", 0.0)))
			var pq: Vector2 = lc + Vector2.from_angle(TAU * (q + hq) / 7.0) * r * (0.85 + 0.2 * hq)
			PF.dust(u, pq, 190.0 + 80.0 * hq, 0.03 * (q % 3), hq * 40.0 + q, (pq - lc).normalized() * (50.0 + 40.0 * hq), Color(0.85, 0.92, 0.95))   # 逐帧烟尘往外推（偏冷灰，配深海）
		for q in 10:   # 余震：0.3 秒后满圈再跳一批碎石
			var hh2: float = _ulh(q * 5.0 + 99.0 + float(a.get("vs", 0.0)))
			var p2: Vector2 = lc + Vector2.from_angle(TAU * (q + hh2) / 10.0) * R * (0.25 + 0.7 * hh2)
			_ul_rock(u, p2, Vector2.ZERO, 120.0 + 60.0 * hh2, hh2, 0.4, 0.3 + 0.05 * (q % 3))
	u.light(lc, r * 1.1, Color(0.3, 0.75, 0.95), 0.22)


## 最外圈尘土墙：fx_ul_dust_wall 截成弦长段沿圈摆一圈，整圈往外推、淡出
static func _ul_wall(u, lc: Vector2, r: float) -> void:
	if not u.fx_ready("fx_ul_dust_wall"):
		return
	var t: Texture2D = u._strip_tex("fx_ul_dust_wall")
	var k: float = u.g.PX / A.hires_of(t)
	var n: int = maxi(12, roundi(TAU * r / 150.0))
	var chord: float = 2.0 * r * sin(PI / n)
	var uw: float = minf(t.get_width(), chord * 1.15 / k)
	for q in n:
		var a0: float = TAU * q / n
		var p0: Vector2 = lc + Vector2.from_angle(a0) * r
		var p1: Vector2 = lc + Vector2.from_angle(a0 + TAU / n) * r
		var d: Vector2 = (p1 - p0).normalized()
		var out: Vector2 = Vector2.from_angle(a0 + PI / n)
		u.strip("fx_ul_dust_wall", p0 - d * chord * 0.07, {"layer": "back", "ang": d.angle(), "o": Vector2(0.0, t.get_height() * 0.5),
			"ux": floorf(_ulh(q * 3.0 + 7.0) * (t.get_width() - uw)), "uw": uw, "v": out * 140.0,
			"life": 0.6, "fade": 0.4, "col": Color(1, 1, 1, 0.85)})


## 巨锚（fx_ult_ulpianus_anchor_front）：4 个角度帧 f0–f3 = 锚头朝下（+90°）起每帧顺时针 45°；
## 按飞行方向取最近的角度帧（超过 180° 的用对面那帧转半圈），剩下的差角用旋转补；不按 fps 播
static func _ul_anchor(u, a: Dictionary, p: Vector2, dir_ang: float) -> void:
	var rho: float = dir_ang - PI / 2.0
	var k: int = posmod(roundi(rho / (PI / 4.0)), 8)
	var f: int = k % 4
	if not a.has("anc"):
		a["anc"] = u.strip("fx_ult_ulpianus_anchor_front", p, {"o": Vector2(96, 96), "f": f, "life": float(a.ta) + float(a.td) + 0.3})
		if not a.has("fx"):
			a["fx"] = []
		a.fx.append(a.anc)
	var s: Dictionary = a.anc
	s.c = p
	s.f = f
	s.ang = rho - f * PI / 4.0


## 锁链（fx_ult_ulpianus_chain_front 拼接段，循环 0–1）：从他手边铺到锚尾（锚中心往回 60），每帧重铺
static func _ul_chain(u, a: Dictionary, from: Vector2, tip: Vector2, dir_ang: float) -> void:
	if not a.has("chain"):
		a["chain"] = []
	_kill(u, a.chain)
	var b: Vector2 = tip - Vector2.from_angle(dir_ang) * 60.0
	var p: Vector2 = from + Vector2(0, -20)
	if (b - p).dot(Vector2.from_angle(dir_ang)) < 8.0:
		return
	a.chain = u.tiles_line("fx_ult_ulpianus_chain_front", p, b, {"f": int(float(a.t) * 12.0) % 2, "life": 0.3})

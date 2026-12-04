## docs/415 第 5 步：texas 的终结技招式（由 ult_moves.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves.gd"


# ================================================================ 德克萨斯（§4.1）：落点圆内连闪刀痕 → 同时斩开（10-31 起剑雨缺省去掉，ult/tx_rain）


static func _tx_start(u, o, aim: Vector2, dir: Vector2) -> Dictionary:
	var rt := _route(o)
	var R: float = Bal.v("ult/tx_r", 605.0) * (430.0 / 460.0 if rt == "back" else 1.0)
	var c: Vector2 = aim if aim != Vector2.INF else o.pos
	var n: int = 5 + int(u.serial) % 3
	var base: float = dir.angle() + 0.35
	var lines: Array = []
	for i in n:
		var ang: float = base + PI * float(i) / float(n) + 0.12 * float((i * 5) % 3 - 1)
		var d: Vector2 = Vector2.from_angle(ang)
		var off: float = (float((i * 37) % 9) - 4.0) / 4.0 * R * 0.4
		var ln: float = 2.0 * sqrt(maxf(0.0, R * R - off * off)) * 0.98   # 圆内的一条弦（用户 10-29：斩线收回刀网范围内，两端尖细收在圆边；圆本身不画）
		var mid: Vector2 = c + d.orthogonal() * off
		lines.append([mid - d * ln * 0.5, mid + d * ln * 0.5])
	# 剑雨落点：沿刀痕每 40 一把，只落在落点圆内；按序号交错，各刀痕同时往外铺
	var per: Array = []
	var most := 0
	for ln in lines:
		var pts: Array = []
		var L: float = ln[0].distance_to(ln[1])
		var k := 0
		while k * 40.0 <= L:
			var p: Vector2 = ln[0].lerp(ln[1], k * 40.0 / L)
			if p.distance_to(c) <= R:
				pts.append(p)
			k += 1
		per.append(pts)
		most = maxi(most, pts.size())
	var swords: Array = []
	for j in most:
		for pts in per:
			if j < pts.size():
				swords.append(pts[j])
	# 用户 10-31「剑雨可以去掉了，留下斩击就行」：ult/tx_rain 缺省 0 = 不落剑雨（输出按范围统一 ult/dmgk_texas，docs/199 §5.10）；
	# 剑雨分支（route rain，原两轮各 0.15）改成斩开 0.7 后隔 0.35 秒换角度再斩一次 0.3。1 = 旧版斩开 + 剑雨
	var rain_on: bool = Bal.v("ult/tx_rain", 0.0) > 0.0
	var lines2: Array = []
	if not rain_on:
		swords = []
		if rt == "rain":
			for ln in lines:
				var mid2: Vector2 = (ln[0] + ln[1]) * 0.5
				var d2: Vector2 = (ln[1] - ln[0]).rotated(PI / float(2 * n))
				var mid3: Vector2 = c + (mid2 - c).rotated(PI / float(2 * n))
				var L2: float = d2.length() * 0.5
				lines2.append([mid3 - d2.normalized() * L2, mid3 + d2.normalized() * L2])
	for e in u.in_circle(c, R):
		if not e.boss:
			u.g.enemies_sys.add_cc(e, Bal.v("ult/tx_hold", 0.6))   # 定住，暂不受伤
	# 用户 10-29：松手斩开后不画任何圆 / 环，范围由斩线本身表达（瞄准时的落点提示由框架画，淡）
	var rounds: Array = [[0.75, 0.3]]
	if rt == "rain":
		rounds = [[0.75, 0.15], [1.05, 0.15]]
	if not rain_on:
		rounds = []
	# 剑雨帧条：一把 0.3 秒、一轮 0.8 秒铺完，同时在场约 剑数 × 0.375 × 轮数；超过 ult/tx_sword_fx（56）就隔把画（伤害照打每一把）
	var stride: int = maxi(1, ceili(float(swords.size()) * 0.375 * float(rounds.size()) / Bal.v("ult/tx_sword_fx", 56.0)))
	# cap / fr：每名敌人本次合计至多 1 份预算（斩开 0.7 + 剑雨 0.3；精英 / Boss 斩开直接吃满 1 份，剑雨不再加）
	var cut_d: float = Bal.v("ult/tx_cut", 0.7)   # 剑雨去掉后的输出由范围统一的 ult/dmgk_texas 一并管（协调人 10-31，docs/199 §5.10）
	return {"k": "texas", "cap": 1.0, "fr": {}, "no_ring": true, "c": c, "R": R, "lines": lines, "drawn": 0, "cut": false, "cut_seg": {}, "swords": swords,
		"cut_d": cut_d, "lines2": lines2, "cut2": false, "cut2_seg": {},
		"rounds": rounds, "rain": [], "sv": [], "stride": stride, "back": rt == "back", "back_done": false, "end": 0.0,
		"dash": _tx_dash_start(u, o), "home": o.pos, "ret": false}


## 冲出去打（用户 11-01「德克萨斯的终结技人也要出去，同时镜头原地不变，终结技结束回到原点」，ult/tx_dash 0 = 原地版）：
## 刀网一道道显现时她沿每道斩线闪身划过（白芯橙光的一道身影线）→ 斩开前落到圆心 → 收刀后冲回原位；整段镜头钉在原位（cam_hold）。
## 只对队长本人（位移走 _lead_move，期间无敌）；判定 / 时序 / 伤害不变
static func _tx_dash_start(u, o) -> bool:
	if Bal.v("ult/tx_dash", 1.0) <= 0.0 or o.pos.distance_to(u.g.ppos) > 1.0:
		return false
	u.cam_hold = o.pos
	u.cam_hold_until = u.g.t + 3.0   # 回到原位那一刻放开（_tx_dash_to ret）
	return true


static func _tx_dash_to(u, a: Dictionary, o, p0: Vector2, p1: Vector2, w := 4.0) -> void:
	var d: Vector2 = (p1 - p0).normalized() if p1 != p0 else Vector2.RIGHT
	u.shape({"kind": "blade", "a": p0 - d * 20.0, "b": p1 + d * 20.0, "w": w, "col": Color(1.0, 0.97, 0.9), "glow": TX_GLOW, "grow": 0.025, "life": 0.13, "fo": 0.08})   # 身影线：一闪划过
	var vs: float = PF.h(p0.x * 0.007 + p1.y * 0.013)
	PF.dust(u, p0 + Vector2(0, 8), 60.0 + 30.0 * vs, 0.0, vs * 9.0, -d * 50.0, Color(0.6, 0.58, 0.56))   # 起步蹬地一小团烟
	MC._lead_move(u, o, p1)
	o.face_to(d.angle())
	o.play_vis_anim("attack")


## 斩线（用户 10-29：次元斩式「乱刃」——笔直、细长、贯穿，白芯 + 冷青蓝辉光、两端尖细，1–2 帧出现、停 ult/tx_blade_hold 秒后碎裂）。
## Codex 的 fx_ult_texas_slash_front 偏宽偏弧，这里改程序画（地面残痕帧条照用）
const TX_GLOW := Color(1.0, 0.55, 0.2)   # 她的主题色（texas.json col）：白芯 + 橙色辉光（用户 10-29，和青蓝环境拉开）


static func _tx_blade(u, ln: Array, v2 := false) -> void:
	var hold: float = Bal.v("ult/tx_blade_hold", 0.2)
	# v2（打击感试点，pixfx §6.6）：出手 1 帧到位（不长出来）、斩痕进冲击帧剪影
	u.shape({"kind": "blade", "a": ln[0], "b": ln[1], "w": Bal.v("ult/tx_blade_w", 10.0), "col": Color.WHITE, "glow": TX_GLOW, "grow": 0.0 if v2 else 0.035, "life": hold + (Bal.v("ult/tx_fade", 0.7) if v2 else 0.035), "fo": Bal.v("ult/tx_fade", 0.7) if v2 else 0.08, "hf": v2})


## 斩开 v2 的余部：沿刀痕的拖影（smear）+ 逐帧烟尘（五团、大小 / 延迟错开、往刀痕两侧散）；不飞碎石（用户 10-31）
static func _tx_cut_v2(u, ln: Array) -> void:
	var a: Vector2 = ln[0]
	var b: Vector2 = ln[1]
	var d: Vector2 = (b - a).normalized()
	var vs: float = PF.h(a.x * 0.013 + b.y * 0.029)
	# smear：冲击帧过后（0.13 秒）沿刀痕一条又宽又亮、两头拉出去的拖影带，0.1 秒
	var hf2: float = 2.0 * Bal.v("ult/hit_frame_t", 0.067)
	u.shape({"kind": "band", "a": a - d * 90.0, "b": b + d * 90.0, "w": 56.0, "col": Color(1.0, 0.95, 0.85), "fill": 0.7, "life": 0.1, "delay": hf2})
	u.shape({"kind": "band", "a": a - d * 140.0, "b": b + d * 140.0, "w": 22.0, "col": Color(1.0, 0.85, 0.6), "fill": 0.9, "life": 0.14, "delay": hf2})
	var nrm: Vector2 = d.orthogonal()
	for k in 3:   # 烟尘团（生成大贴图）：沿刀痕三处、大小 / 延迟错开，往刀痕两侧飘开
		var hk: float = PF.h(vs + k * 1.7)
		var p: Vector2 = a.lerp(b, 0.2 + 0.3 * k + 0.12 * (hk - 0.5))
		var side: float = 1.0 if hk < 0.5 else -1.0
		PF.dust(u, p, 170.0 + 90.0 * hk, hf2 + 0.03 * k, vs + k * 3.0, nrm * side * (40.0 + 30.0 * hk))
	for k in 2:   # 碎石去掉（用户 10-31「这里是烟雾比较好」）→ 刀痕上再补两团小烟，贴着刀痕往两侧散开、晚一拍
		var hk: float = PF.h(vs * 3.0 + k)
		var p2: Vector2 = a.lerp(b, 0.35 + 0.3 * k + 0.1 * (hk - 0.5))
		PF.dust(u, p2, 110.0 + 40.0 * hk, hf2 + 0.08 + 0.04 * k, vs + 11.0 + k, nrm * (1.0 if k == 0 else -1.0) * (60.0 + 30.0 * hk))


## 碎裂：每条斩线断成 8 段，各段往两侧飞散、略转一点角度、0.25 秒淡出
static func _tx_shatter(u, ln: Array, i0: int) -> void:
	var a: Vector2 = ln[0]
	var b: Vector2 = ln[1]
	var d: Vector2 = (b - a).normalized()
	var nrm: Vector2 = d.orthogonal()
	for k in 8:
		var p0: Vector2 = a.lerp(b, (k + 0.12) / 8.0)
		var p1: Vector2 = a.lerp(b, (k + 0.88) / 8.0)
		var m: Vector2 = (p0 + p1) * 0.5
		var tw: float = 0.18 * (1.0 if (k + i0) % 2 == 0 else -1.0)
		var h: Vector2 = (p1 - p0).rotated(tw) * 0.5
		var sgn: float = 1.0 if (k * 3 + i0) % 2 == 0 else -1.0
		u.shape({"kind": "blade", "a": m - h, "b": m + h, "w": 5.0, "col": Color(1.0, 0.88, 0.72), "glow": TX_GLOW, "life": 0.25,
			"v": nrm * sgn * (70.0 + 25.0 * float((k * 7 + i0) % 4)) + d * 30.0 * float((k % 3) - 1)})


static func _tx_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var col: Color = u._col(o)
	var hi: Color = col.lerp(Color.WHITE, 0.6)
	var lines: Array = a.lines
	var n: int = lines.size()
	while int(a.drawn) < n and t >= float(a.drawn) * 0.5 / float(n):
		# 画网：一道道橙色发丝线显现（斩开前的预兆）
		var pl: Array = lines[int(a.drawn)]
		u.shape({"kind": "line", "a": pl[0], "b": pl[1], "w": 1.5, "col": TX_GLOW, "life": maxf(0.05, 0.75 - t)})
		a.drawn = int(a.drawn) + 1
		if a.dash:   # 沿这道斩线闪身划过：从离她近的一端进、远的一端出
			var near0: bool = o.pos.distance_to(pl[0]) <= o.pos.distance_to(pl[1])
			_tx_dash_to(u, a, o, pl[0] if near0 else pl[1], pl[1] if near0 else pl[0])
	if a.dash and not a.get("landed", false) and int(a.drawn) >= n and t >= 0.6:   # 斩开前落到圆心，刀网在她周围同时斩开
		a["landed"] = true
		_tx_dash_to(u, a, o, o.pos, a.c, 6.0)
		MC._lead_land(u, o)
	if not a.cut and t >= 0.75:
		a.cut = true
		var v2: bool = Bal.v("ult/tx_fx_v2", 1.0) > 0.0
		if v2:
			a["hf"] = true   # 冲击帧（ult.gd _draw_hit_frame）
			u.act["hf"] = true
			u.g.vfx.stop(Bal.v("ult/tx_hitstop", 0.12), "ult", true)
		for ln in lines:   # 斩开：5–7 条直线斩痕同时出现、停一下再碎；地面残痕沿刀痕拼接，0.8 秒走完 4 帧淡出
			_tx_blade(u, ln, v2)
			u.tiles_line("fx_ult_texas_scar_back", ln[0], ln[1], {"layer": "back", "fps": 5.0, "life": 1.8 if v2 else 0.8})
			if v2:
				_tx_cut_v2(u, ln)
		_hit_circle(u, a, o, a.c, a.R, float(a.cut_d), a.cut_seg, {"src": "斩开", "big": 1.0})
		o.screen_shake(0.6)
		o.play_vis_anim("attack")
	if a.cut and not a.get("shattered", false) and t >= 0.75 + Bal.v("ult/tx_blade_hold", 0.2) and Bal.v("ult/tx_fx_v2", 1.0) <= 0.0:   # v2：斩线不碎，停住后慢慢淡出（用户 10-31）
		a["shattered"] = true
		for li in (lines.size() if Bal.vi("ult/tx_star", 0) > 0 else 0):   # 斩线碎裂随星芒一起去掉
			_tx_shatter(u, lines[li], li)
	var t2: float = 0.75 + Bal.v("ult/tx_blade_hold", 0.2) + 0.15   # 剑雨分支的第二斩（无剑雨时）：第一斩碎掉后再来一轮
	if not a.lines2.is_empty() and not a.cut2 and t >= t2:
		a.cut2 = true
		u.g.vfx.stop(Bal.v("ult/tx_hitstop", 0.12) * 0.6, "ult", true)
		for ln in a.lines2:
			_tx_blade(u, ln, true)
			u.tiles_line("fx_ult_texas_scar_back", ln[0], ln[1], {"layer": "back", "fps": 5.0, "life": 1.8})
			_tx_cut_v2(u, ln)
		_hit_circle(u, a, o, a.c, a.R, Bal.v("ult/tx_cut2", 0.3), a.cut2_seg, {"src": "斩开", "big": 0.3})
		o.screen_shake(0.4)
	var sw: Array = a.swords
	var last := 0.0
	if a.rounds.is_empty():   # 无剑雨：最后一道斩线碎完再收
		last = (t2 if not a.lines2.is_empty() else 0.75) + Bal.v("ult/tx_blade_hold", 0.2) + 0.3
	for ri in a.rounds.size():
		var rd: Array = a.rounds[ri]
		var t0: float = rd[0]
		last = maxf(last, t0 + 0.8)
		# 剑帧条比伤害早 3 帧（落 0–2）放下去，插地那一帧（f3）正好是这把剑打到的时刻；伤害时序不动
		var lead: float = 3.0 / 20.0
		if t >= t0 - lead:
			if a.sv.size() <= ri:
				a.sv.append(0)
			var due_v: int = mini(sw.size(), int(ceil((t + lead - t0) / 0.8 * float(sw.size()))))
			while int(a.sv[ri]) < due_v:
				var j: int = int(a.sv[ri])
				if j % int(a.stride) == 0:
					u.strip("fx_ult_texas_sword_front", sw[j], {"o": Vector2(32, 224)})
				a.sv[ri] = j + 1
		if t < t0:
			continue
		if a.rain.size() <= ri:
			a.rain.append({"i": 0, "seg": {}})
		var st: Dictionary = a.rain[ri]
		var due: int = mini(sw.size(), int(ceil((t - t0) / 0.8 * float(sw.size()))))
		while int(st.i) < due:
			var p: Vector2 = sw[int(st.i)]
			for e in u.in_circle(p, 30.0 + 8.0):
				if st.seg.has(int(e.id)):
					continue
				st.seg[int(e.id)] = true
				_hit(u, a, o, e, float(rd[1]), {"stun": Bal.v("ult/tx_rain_stun", 0.4), "src": "剑雨",
					"edge": e.pos.distance_to(a.c) > float(a.R) * (1.0 - _edge_w())})
			st.i = int(st.i) + 1
	if a.dash and not a.ret and t >= last - 0.12:   # 收刀冲回原位（回马剑路线回到原位再斩那一圈）
		a.ret = true
		_tx_dash_to(u, a, o, o.pos, a.home, 6.0)
		u.cam_hold_until = u.g.t + 0.05
	if a.back and not a.back_done and t >= last:
		a.back_done = true   # 回马剑：收刀时在她身后再斩一圈（斩开打过的不再打）
		var br: float = 240.0 * float(a.R) / 430.0
		if Bal.v("ult/tx_fx_v2", 1.0) > 0.0:
			# 10-31 用户「为什么还有六芒星」：三道交于她脚下、各差 60° 的旧画法叠成六芒星 → 三道弦各自错开（偏离圆心 ±0.2–0.45 r）、
			# 角度按 hash 打乱、长短不一，和主斩同一画法（一帧到位、慢慢淡出 + 烟尘碎石）
			var vs: float = PF.h(o.pos.x * 0.011 + o.pos.y * 0.017 + float(u.serial))
			for bi in 3:
				var hb: float = PF.h(vs * 5.0 + bi * 1.3)
				var ang: float = vs * TAU + bi * 1.15 + (hb - 0.5) * 0.5
				var bd: Vector2 = Vector2.from_angle(ang)
				var off: float = (0.2 + 0.25 * hb) * br * (1.0 if bi % 2 == 0 else -1.0)
				var half: float = sqrt(maxf(0.0, br * br - off * off)) * (0.75 + 0.2 * PF.h(hb * 7.0))
				var mid: Vector2 = o.pos + bd.orthogonal() * off
				var ln: Array = [mid - bd * half, mid + bd * half]
				_tx_blade(u, ln, true)
				_tx_cut_v2(u, ln)
		else:
			for bi in 3:   # 回马剑：身后三道短斩线（不画圈）
				var bd: Vector2 = Vector2.from_angle(bi * PI / 3.0 + 0.4)
				_tx_blade(u, [o.pos - bd * br, o.pos + bd * br])
		_hit_circle(u, a, o, o.pos, 220.0 * float(a.R) / 430.0, Bal.v("ult/tx_cut", 0.7), a.cut_seg, {"src": "回马剑", "big": 1.0})
	if t >= last + 0.05:
		_tx_sp(u, o)
		return true
	return false


## 放完：队友技力 +2 秒（各技能按自然充能的秒数加，已满 / 常驻的不动）
static func _tx_sp(u, o) -> void:
	var add: float = Bal.v("ult/tx_sp", 2.0)
	for m in u.g.squad.ops:
		if m == o or m.pos == Vector2.INF or not m.has_method("skill_unlocked"):
			continue
		for i in 3:
			if m.skill_unlocked(i) and m.sp_need(i) > 0.0 and not m.perm[i]:
				m.sp[i] = minf(m.sp_need(i), float(m.sp[i]) + add)

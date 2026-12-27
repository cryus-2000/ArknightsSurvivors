## 「木裂」埃克提尔尼尔（结局二 直至冬夜降临）：照原作改（docs/448 §13）。他使一柄方头战锤，荆棘从锤子指的方向长出去，寒气从自己身上迸出来。
## 画面在 themes/sami/mech/lead_canon.gd，认预警上的 lc 标记（这条是哪一招的哪一段）；这里只管判定、节奏、弹和点名身体动作（pose）。
## 追击型近战（移速 90），主轴「停驻」：场上 4 只盖雪的箱子，搁着他留下的盔。队长在旁边站 1.5 秒点亮（5 秒有效），他走到跟前就停下、跪倒，5 秒内受伤 ×2.5（平时 ×0.3）；
## 三幕只剩 3 处，霜息会把 180 内点亮的重新冻住；末段（10% 以下）全没了。
## 【自我泯灭】过 70% / 40% / 10% 卡点时各一次（原作）：几段折线狂奔、期间受伤 ×0.2，进出各迸一次寒气，结束时两名战士站起来。
## 一幕 树痕重锤 / 冬夜 / 荆棘所指 / 扫雪；二幕 英雄之誓 / 追迹 / 黑痕 / 重锤 / 荆棘所指；三幕 战士碑林（立完接英雄之誓）/ 重锤 / 战士之誓 / 追迹；
## 末段 剥离本我（冬夜同时往里收）/ 重锤（五道根）/ 泯灭冲。霜息每 5 秒一次，黑雪是背景弹。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const FoeRise = preload("res://scripts/render/foe_rise.gd")
const STOP_R := 60.0
const TIER_SH := 2   # 冰屑成组弹的档位（12-03 弹密度：中档时当量 54 / 109 掉出最终 Boss 线 → 大档）
## 荆棘类的招甩棘刺，霜雪类的招甩黑雪和雪球（docs/448 §13.3）
## no_extend：最终 Boss 场地冻结后弹会被续命飞到场边（shot_pool._arena_fly），余波弹要按招里写的寿命散掉，图案才不糊成满屏
const THORN := {"bshape": "thorn", "bR": 7.0, "no_extend": true}
const FLAKE := {"bshape": "flake", "bR": 6.5, "no_extend": true}
const FLAKE_L := {"bshape": "flake", "bR": 9.0, "no_extend": true}
const SNOW := {"bshape": "snow", "bR": 6.0, "no_extend": true}
const SNOW_S := {"bshape": "snow", "bR": 4.5, "no_extend": true}


func _o(base: Dictionary, x: Dictionary) -> Dictionary:
	var d: Dictionary = base.duplicate()
	d.merge(x, true)
	return d


## 预警的边由 lead_canon 自己画（连着不断），公用的危险描边不再套一层
func _warn(e: Dictionary, shape: String, dur: float, d: Dictionary) -> Dictionary:
	d["mark_rim"] = false
	return super(e, shape, dur, d)


## 背景弹（黑雪）让路：招式出手 → 余波结算后 1.5 秒不出新环
func _quiet(e: Dictionary, secs: float) -> void:
	e["bg_quiet"] = maxf(float(e.get("bg_quiet", 0.0)), g.t + secs)


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	if not e.has("pose_warm"):   # 动作帧条先一张张读好，不在出招那一帧卡
		e["pose_warm"] = BossPose.strips(str(e.tex))
	elif not e.pose_warm.is_empty():
		g.world._lazy_tex(str(e.pose_warm.pop_back()))
	_brush(e)
	obst_tick(e)
	e.cd_k = pow(0.8, float(act_i(e)))   # 11-30 角色节奏「英雄」（docs/393 §15.8）：每过一道卡点招式冷却 ×0.8（一幕 1.0 → 末段 0.51）
	_shard_ring(e, dt)
	var c: Vector2 = center(e)
	if not e.has("stops"):
		e["stops"] = []
		for k in 4:
			e.stops.append({"pos": c + Vector2.from_angle(TAU * k / 4.0 + PI / 4.0) * 240.0, "next": 0.0, "lit": 0.0, "gone": false})
	var ai: int = act_i(e)
	if ai >= 2 and e.stops.size() > 3:
		e.stops[3].gone = true
	# 停驻
	if float(e.get("annihil_t", 0.0)) <= g.t and ai < 3:
		for s in e.stops:
			if s.gone:
				continue
			# 12-03 §16.7「占点」：队长站在停驻点 40 内累计 1.5 秒点亮（5 秒有效；原二幕规则提前到一幕）；
			# 战士之誓的木裂战士守在点上时点不亮（s.guard），s.occ 给画面画进度
			var gd = s.get("guard")
			var guarded: bool = gd is Dictionary and not gd.get("dead", false) and float(gd.get("hp", 0.0)) > 0.0
			if not guarded:
				s.erase("guard")
			if not guarded and g.ppos.distance_to(s.pos) < 40.0:
				s["occ"] = float(s.get("occ", 0.0)) + dt
				if float(s.occ) >= 1.5:
					s.lit = g.t + 5.0
					s.occ = 0.0
			else:
				s["occ"] = 0.0
			var on: bool = g.t >= float(s.next) and float(s.lit) > g.t
			if on and e.pos.distance_to(s.pos) < STOP_R + float(e.r):
				s.next = g.t + 6.0
				s.lit = 0.0
				e.channel = 2.5
				e["helm_until"] = g.t + 5.0
				e["helm_p"] = s.pos
				e["break_ring_until"] = g.t + 5.0   # 金圈按 helm_until 走满 5 秒（mech_fx.break_ring）
				_kneel(e, 2.5)
				g.combat.start_break(e, 2.5)
	if e.get("channel", 0.0) > 0.0:
		e.channel = maxf(0.0, e.channel - dt)
	# 霜息：主拍，固定每 5 秒一次（12-03 节奏卡 docs/393 §16.4；原作「每 5 秒对半径 2 格施加寒冷」），不占出招令牌、不随卡点变速；
	# 三幕会冻住 180 内点亮的停驻点；自我泯灭狂奔中、冻僵时顺延
	if g.t >= float(e.get("breath_t", 0.0)) and ai < 3 and float(e.get("annihil_t", 0.0)) <= g.t and not e.get("coma", false):
		e.breath_t = g.t + 5.0
		_breath(e)
	_tick_ice(e, dt)
	_tick_branch(e)
	_tick_winter(e)
	_tick_pull(e, dt)
	pick(e, ready and float(e.get("annihil_t", 0.0)) <= g.t, dir, dist)


## 停驻 / 冲完喘息：弓身踉跄、单膝跪 secs 秒再站起来（kneel 帧条，原作倒下的前半段）
func _kneel(e: Dictionary, secs: float) -> void:
	var l: Dictionary = BossPose.line(str(e.tex) + "_kneel")
	if not l.is_empty():
		pose(e, 0.3, "kneel", {"hold": maxf(0.1, secs - 0.3 - (float(l.h.x) - float(l.at)) - (float(l.dur) - float(l.h.y))), "fx": float(e.get("fx", 1.0))})


## ---- 背景弹「黑雪」：从他身上抖落的六角雪片。间隔随卡点加速 1.3 × 0.85^幕（一幕 1.3 → 末段 0.8 秒）。
## 12-03 协调人审 v3（整圈同心环 = 被否过的规整图形）：每次改成 2–3 段不完整弧（_arc_spans：每段 60–140°、开口不对齐、朝队长 ±20° 不出），
## 各段起点离本体 10 / 55 / 100（顺序随机，相差 ≥40），同段内刺的间距 14–24° 不等。原作霜息是本体周围一圈寒冷（半径 2 格），弧段沿用「从本体往外」的走向
func _shard_ring(e: Dictionary, dt: float) -> void:
	if e.get("coma", false) or e.get("invuln", false):
		return
	e["amb_acc"] = float(e.get("amb_acc", 0.0)) + dt
	var iv: float = 1.3 * pow(0.85, float(act_i(e)))
	while float(e.amb_acc) >= iv:
		e.amb_acc = float(e.amb_acc) - iv
		if g.t < float(e.get("bg_quiet", 0.0)):
			continue   # 12-18 §19：招式余波那段黑雪让路，本招的弹图案才读得出
		e["amb_n"] = int(e.get("amb_n", 0)) + 1
		# 12-07 协调人审片（黑雪弹链太粗太密、同时 2–3 圈）：寿命 = 间隔（场上同时最多 1 圈），速 80 → 150（一圈飞 120–195 就散）
		_shard_groups(e, e.pos, 150.0, 0.03, _o(FLAKE, {"life": iv}))


## 12-03 弹密度（协调人：浅白小圆弹均匀撒满全屏，同双王 / 意志）：黑雪每次约 13 枚小弹 → 2 组 × 4 枚大档（不带 small），
## 组内相隔 7°、起点离本体 30–105 前后错开（一股一股往外飞），两组组心 ≥60° 且朝队长 ±20° 不出；颗数约 60%
func _shard_groups(e: Dictionary, c: Vector2, spd: float, pct: float, o: Dictionary) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	var pa: float = (g.ppos - c).angle()
	var cs: Array = []
	for t in 30:
		if cs.size() >= 2:
			break
		var a: float = rng.randf() * TAU
		if absf(angle_difference(a, pa)) < deg_to_rad(20.0) + deg_to_rad(7.0):
			continue
		if cs.all(func(b): return absf(angle_difference(a, float(b))) >= deg_to_rad(60.0)):
			cs.append(a)
	for cm in cs:
		for j in 4:   # 一组 4 枚（大档补当量）
			var a2: float = float(cm) + deg_to_rad(7.0) * (float(j) - 1.5)
			shot(e, c + Vector2.from_angle(a2) * (30.0 + 25.0 * float(j)), a2, spd, 1, pct, o)   # 12-07：大档 → 中档（小一档）


func _arc_shards(e: Dictionary, c: Vector2, spd: float, pct: float, o: Dictionary) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	var spans: Array = _arc_spans((g.ppos - c).angle(), deg_to_rad(20.0))
	var r0s: Array = [10.0, 55.0, 100.0]
	for i in range(r0s.size() - 1, 0, -1):   # 12-22 打乱改用 g.rng_enemy（原来 Array 自带的打乱走全局随机，同种子两局起点次序会不同；写法同克雷松无之花）
		var k: int = rng.randi_range(0, i)
		var tmp: float = r0s[i]
		r0s[i] = r0s[k]
		r0s[k] = tmp
	for j in spans.size():
		var a: float = float(spans[j][0]) + rng.randf_range(0.0, deg_to_rad(8.0))
		while a <= float(spans[j][1]):
			shot(e, c + Vector2.from_angle(a) * float(r0s[j]), a, spd, 1, pct, o)
			a += rng.randf_range(deg_to_rad(14.0), deg_to_rad(24.0))


## 2–3 段弧 [[起角, 止角], …]：每段 60–140°，段间开口各 ≥30° 且大小不一；avoid ± half 这一片不出（half = 0 时起角随机）。
## 开口个数 = 段数（首尾之间那个开口在 half > 0 时就是 avoid 那片，再加上余量）
func _arc_spans(avoid: float, half: float) -> Array:
	var rng: RandomNumberGenerator = g.rng_enemy
	var n: int = rng.randi_range(2, 3)
	var gmin: float = deg_to_rad(30.0)
	var spans: Array = []
	var tot := 0.0
	for i in n:
		var sp: float = rng.randf_range(deg_to_rad(60.0), deg_to_rad(140.0))
		spans.append(sp)
		tot += sp
	var room: float = TAU - 2.0 * half - gmin * float(n)   # 弧 + 开口余量能用的角度
	if tot > room:
		for i in n:
			spans[i] = float(spans[i]) * room / tot
		tot = room
	var extra: float = room - tot
	var w: Array = []
	var ws := 0.0
	for i in n:
		var x: float = rng.randf_range(0.15, 1.0)
		w.append(x)
		ws += x
	var cur: float = avoid + half if half > 0.0 else rng.randf() * TAU
	var out: Array = []
	for i in n:
		if i > 0 or half <= 0.0:
			cur += gmin + extra * float(w[i]) / ws
		out.append([cur, cur + float(spans[i])])
		cur += float(spans[i])
	return out


## 指向队员 / 队长附近的方向（各加 ±20° 偏角），两两 ≥35° 且不正对（180° ± 25°），最多 n 条
func _aim_dirs(c: Vector2, n: int) -> Array:
	var rng: RandomNumberGenerator = g.rng_enemy
	var tg: Array = [g.ppos]
	for o in g.squad.ops:
		if not o.is_leader and o.pos != Vector2.INF:
			tg.append(o.pos)
	var out: Array = []
	for t in 30:
		if out.size() >= n:
			break
		var q: Vector2 = tg[t % tg.size()]
		var a: float = (q - c).angle() + rng.randf_range(-deg_to_rad(20.0), deg_to_rad(20.0))
		var ok := true
		for b in out:
			var d: float = absf(angle_difference(a, float(b)))
			if d < deg_to_rad(35.0) or d > PI - deg_to_rad(25.0):
				ok = false
				break
		if ok:
			out.append(a)
	return out


func moves(e: Dictionary) -> Array:
	match act_i(e):
		0:
			return [["树痕重锤", 3.5, 0.0, 520.0, _slam], ["冬夜", 8.0, 0.0, WN_CAST, _winter], ["荆棘所指", 6.0, 120.0, 800.0, _point], ["扫雪", 7.0, 0.0, 520.0, _sweep]]
		1:   # 荆棘所指留下来：他越往前压，荆棘长得越远
			return [["英雄之誓", 9.0, 0.0, 9999.0, _oath], ["追迹", 8.0, 0.0, 700.0, _track], ["黑痕", 8.0, 0.0, 9999.0, _scar], ["树痕重锤", 3.5, 0.0, 520.0, _slam], ["荆棘所指", 8.0, 120.0, 800.0, _point]]
		2:
			return [["战士碑林", 14.0, 0.0, 9999.0, _steles], ["树痕重锤", 3.5, 0.0, 520.0, _slam], ["战士之誓", 14.0, 0.0, 9999.0, _oath_warriors], ["追迹", 9.0, 0.0, 700.0, _track]]
	return [["剥离本我", 12.0, 0.0, WN_CAST, _strip], ["树痕重锤", 6.0, 0.0, 520.0, _slam], ["泯灭冲", 9.0, 0.0, 9999.0, _cross]]


func all_moves(_e: Dictionary) -> Array:
	return [["树痕重锤", 3.5, 0.0, 9999.0, _slam], ["霜息", 5.0, 0.0, 9999.0, _m_breath], ["荆棘所指", 6.0, 0.0, 9999.0, _point], ["冬夜", 8.0, 0.0, 9999.0, _winter],
		["追迹", 9.0, 0.0, 9999.0, _track], ["英雄之誓", 10.0, 0.0, 9999.0, _oath], ["扫雪", 7.0, 0.0, 9999.0, _sweep], ["黑痕", 9.0, 0.0, 9999.0, _scar],
		["战士碑林", 14.0, 0.0, 9999.0, _steles], ["战士之誓", 14.0, 0.0, 9999.0, _oath_warriors],
		["泯灭冲", 4.0, 0.0, 9999.0, _cross], ["剥离本我", 9.0, 0.0, 9999.0, _strip], ["自我泯灭", 99.0, 0.0, 9999.0, _m_annihil]]


## 主轴收益（docs/392 §15.2 A「树痕之盔」）：平时 ×0.5，盔落地 4 秒 ×1.5；自我泯灭期间 ×0.2
func base_taken(e: Dictionary) -> float:
	if float(e.get("annihil_t", 0.0)) > g.t:
		return 0.2
	return 2.5 if float(e.get("helm_until", 0.0)) > g.t else 0.3


func _m_breath(e: Dictionary, _a: Vector2, _b: float) -> float:
	_breath(e)
	return 1.4


func _m_annihil(e: Dictionary, _a: Vector2, _b: float) -> float:
	_annihilate(e)
	return 3.2


## 过卡点 = 【自我泯灭】
func on_gate(e: Dictionary) -> void:
	_annihilate(e)


func _annihilate(e: Dictionary) -> void:
	# 每过一道卡点多冲一段（一次 4 段、二次 5 段、三次 6 段），段间 0.75 秒；路半宽 40（原 60：只亮 0.6 秒，走路让不开）
	var n: int = 3 + clampi(act_i(e), 1, 3)
	var dur: float = 0.15 + 0.75 * float(n) + 0.3
	e.annihil_t = g.t + dur
	e["annihil_n"] = int(e.get("annihil_n", 0)) + 1   # 身上留几道裂痕（画面用）
	e.move_name = "自我泯灭"
	e.move_t = g.t
	mat_snd(e, "自我泯灭")
	_pulse(e, 180.0, 1.9)
	for k in n:
		later(e, 0.15 + 0.75 * k, func():
			var from: Vector2 = _slide_to(e, 0.6)   # 第 2 段起身体还在滑：起点、角度、长度都按出手那一刻的位置算
			var a: float = (g.ppos - from).angle()
			pose(e, 0.6, "dash", {"hold": 0.35, "fx": cos(a)})
			var w := w_stab(e, a, clampf(from.distance_to(g.ppos) + 80.0, 200.0, 460.0), 40.0, 0.6, 0.20, "", {"pos": from, "lc": "rush"})
			w.cb = func(ww): _shed(e, from, float(ww.ang), float(ww.len)))
	later(e, dur, _annihil_end.bind(e))
	if act_i(e) >= 3:
		for s in e.stops:
			s.gone = true


## 狂奔时从身上甩落的黑雪：沿路中段朝两侧各 2 枚一股
func _shed(e: Dictionary, from: Vector2, a: float, ln: float) -> void:
	var dv := Vector2.from_angle(a)
	for sd in [-1.0, 1.0]:
		for j in 2:
			shot(e, from + dv * (ln * 0.5 + 26.0 * (float(j) * 2.0 - 1.0)), a + sd * PI * 0.5, 150.0, TIER_SH, 0.05, _o(FLAKE_L, {"hold": 0.15, "life": 1.6}))


## 连冲（自我泯灭 / 追迹）第 2 段起：上一段冲完才 0.15 秒就画下一段的预警，身体还在滑，到出手时又滑出 180–300 px；
## 预警要从那时的位置画起（协调人 12-22）。v = |e.kb|，每秒减 dash_decel（冲刺 900、横穿 CROSS_DC），dur 秒里滑 v·t − 减速·t² ÷ 2
func _slide_to(e: Dictionary, dur: float) -> Vector2:
	var kb: Vector2 = e.get("kb", Vector2.ZERO)
	var v: float = kb.length()
	if v < 1.0 or not e.get("kb_self", false):
		return e.pos
	var dc: float = maxf(1.0, float(e.get("dash_decel", 900.0)))
	var t: float = minf(dur, v / dc)
	return g.combat.arena_clamp(e.pos + kb / v * (v * t - 0.5 * dc * t * t), 80.0)


func _annihil_end(e: Dictionary) -> void:
	_pulse(e, 180.0, 1.9)
	pose(e, 0.3, "point", {"hold": 0.6})   # 横锤一指，战士站起来
	_raise(e, 2, 50.0, e.pos)


## 战士顶开积雪站起来：登场画面由 lead_canon 画（e.rises），不用通用的精英光圈
func _raise(e: Dictionary, n: int, r: float, at: Vector2) -> Array:
	var ms: Array = summon(e, "warrior", n, r, at)
	for m in ms:
		m["own_rise"] = true
		FoeRise.none(g, m)
		e.get_or_add("rises", []).append(m.pos)
	return ms


func _cold_hit(e: Dictionary, r: float) -> void:
	if g.ppos.distance_to(e.pos) < r + 12.0:
		var c = g.mech("cold")
		if c != null:
			c.add_cold(float(D.ENEMIES[e.type].get("cold_pulse", 40.0)), true)


## 从自己身上迸一次寒气（自我泯灭进出、泯灭冲收尾）
func _pulse(e: Dictionary, r: float, dur: float) -> void:
	var w := w_self(e, r, dur, 0.08, "", {"lc": "pulse", "pose": false, "lock": false})
	w.cb = func(_ww): _cold_hit(e, r)


## ---- 一幕
## 霜息：寒气从他自己身体里迸出来，自身 r180（1.9 秒），8% + 寒冷；三幕冻住 180 内点亮的停驻点。不占动作，靠身上的光
func _breath(e: Dictionary) -> void:
	var w := w_self(e, 180.0, 1.9, 0.08, "霜息", {"lc": "breath", "pose": false})
	w.cb = func(_ww):
		_cold_hit(e, 180.0)
		if act_i(e) >= 2:
			for s in e.stops:
				if s.pos.distance_to(e.pos) < 180.0:
					s.lit = 0.0


## 树痕重锤：举过头砸下来，120° r200（1.9 秒）18%；三道荆棘根从坑里拱出去（各到 420，0.8 秒后冒头 10%；末段五道）。
## 队长离他 >260 时先压上 240（跃斩，写 0.45，按 Boss 预警下限实际 0.6；不追踪，锁定 0.6 ≥ (40 + 12) ÷ 105 + 0.1 = 0.595，追迹同）
func _slam(e: Dictionary, dir: Vector2, d: float) -> float:
	var lead_t := 0.0
	if d > 260.0:
		w_stab(e, dir.angle(), 240.0, 40.0, 0.45, 0.06, "", {"lc": "step"})
		pose(e, 0.6, "dash", {"hold": 0.3, "fx": dir.x})
		lead_t = 0.55
	later(e, lead_t, _slam_go.bind(e))
	e.channel = 2.0 + lead_t
	return 2.1 + lead_t


func _slam_go(e: Dictionary) -> void:
	_quiet(e, 1.9 + 0.8 + 1.5)
	var ai: int = act_i(e)
	var a0: float = (g.ppos - e.pos).angle()
	pose(e, 1.9, "slam", {"hold": 0.8, "fx": cos(a0)})
	var w := w_cone(e, a0, PI / 3.0, 200.0, 1.9, 0.18, "树痕重锤", {"track": 0.1, "lc": "slam"})
	w.cb = func(ww):
		for s in ([-1.0, -0.5, 0.0, 0.5, 1.0] if ai >= 3 else [-0.6, 0.0, 0.6]):
			_root(e, e.pos, float(ww.ang) + s, ai)


## 一道裂缝：沿线 5 处冰板由近到远先后掀起来，朝两侧崩一对黑雪，尽头迸 3 枚；二幕、末段每处多一对，斜着往前；三幕已经有碑林，隔一处多一对
func _root(e: Dictionary, p0: Vector2, a: float, ai: int) -> void:
	var m := w_line(e, a, 420.0, 14.0, 0.8, 0.10, "", {"lock": false, "lc": "root", "lc_len": 1.3})
	m.pos = p0
	m.cb = func(_m2):
		for k in 5:
			var q: Vector2 = p0 + Vector2.from_angle(a) * (110.0 + 75.0 * float(k))
			later(e, 0.07 * float(k), func():
				for sd in [-1.0, 1.0]:
					shot(e, q, a + sd * PI * 0.5, 125.0, 1, 0.04, _o(FLAKE, {"life": 3.0}))
					if ai == 1 or ai >= 3 or (ai == 2 and k % 2 == 0):
						shot(e, q, a + sd * PI * 0.25, 95.0, 1, 0.04, _o(FLAKE, {"life": 3.0})))
		later(e, 0.3, func(): fan(e, p0 + Vector2.from_angle(a) * 420.0, a, 0.3, 3, 160.0, 1, 0.04, _o(FLAKE, {"life": 3.0})))


## 荆棘所指：横锤一指，一根主藤朝那边长出去 720，沿途岔出 4 根（各 220，宽 28），都长在主藤上，最后一起枯掉。
## 主藤前 0.4 秒还跟着队长转，已经亮出来的岔枝跟着它转（_tick_branch）
func _point(e: Dictionary, dir: Vector2, _d: float) -> float:
	var a: float = (g.ppos + g.pvel.limit_length(150.0) * 0.3 - e.pos).angle()
	_quiet(e, 0.8 + 0.45 + 1.5)
	pose(e, 0.8, "point", {"hold": 1.2, "fx": dir.x})
	var o0: Vector2 = e.pos
	var t1: float = g.t + 0.8 + 0.45 + 1.0
	var wm := w_line(e, a, 720.0, 14.0, 0.8, 0.16, "荆棘所指", {"track": 0.4, "lc": "trunk", "lc_end": t1})
	wm.cb = func(ww): fan(e, o0 + Vector2.from_angle(float(ww.ang)) * 720.0, float(ww.ang), 0.55, 7, 170.0, 1, 0.04, _o(THORN, {"life": 3.0}))   # 长到头，梢上迸出 7 枚棘刺
	e["thorn"] = {"w": wm, "o": o0, "br": []}
	for k in 4:
		later(e, 0.15 * k, func():
			var s: float = 1.0 if k % 2 == 0 else -1.0
			var b := w_line(e, float(wm.ang) + s * 0.6, 220.0, 14.0, 0.8, 0.16, "", {"lock": false, "lc": "twig", "lc_end": t1})
			b.pos = o0 + Vector2.from_angle(float(wm.ang)) * (160.0 + 130.0 * k)
			b.cb = func(ww): fan(e, (ww.pos as Vector2) + Vector2.from_angle(float(ww.ang)) * 220.0, float(ww.ang), 0.4, 5, 150.0, 1, 0.04, _o(THORN, {"life": 3.0}))
			if e.get("thorn") is Dictionary and is_same(e.thorn.w, wm):
				e.thorn.br.append([b, 160.0 + 130.0 * k, s * 0.6]))
	return 1.2


func _tick_branch(e: Dictionary) -> void:
	var th = e.get("thorn")
	if not (th is Dictionary):
		return
	var a: float = float(th.w.ang)
	for b in th.br:
		if not b[0].done:
			b[0].pos = (th.o as Vector2) + Vector2.from_angle(a) * float(b[1])
			b[0].ang = a + float(b[2])
	if th.w.done:
		e.erase("thorn")


## 冬夜：荆棘拧成一整圈往里收（原作剧情里他用荆棘围住邪魔），只有他身边不冷。
## 竖锤顿地 0.9 秒（2–3 根荆棘指向队员，12%）→ 荆棘圈从他身周 700 以每秒 200 往里收到 r 220，收到后保持，总长 4 秒；圈外每 0.5 秒 4% + 寒冷。
## 圈跟着他走，要贴着他打。圈画成压扁的椭圆，判定也照画的算（ground_d）。画面字段 e.winter2 = {t0 开始收, t1 结束, r 当前半径}，圆心读 e.pos
const WN_R0 := 700.0
const WN_R1 := 220.0
const WN_V := 200.0
const WN_T := 4.0
const WN_CAST := 420.0   # 人离他这么近才起冬夜：起手 0.9 秒加圈收拢 2.4 秒，走路 150 px/秒刚好进得了圈（横穿完他在场边，人可能在六七百外）


func _winter(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 0.9, "plant", {"hold": 1.0})
	_winter_on(e, "冬夜")
	return 1.4


func _winter_on(e: Dictionary, nm: String) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	w_self(e, WN_R1, 0.9, 0.0, nm, {"lc": "night"})
	var first := true
	_quiet(e, 0.9 + 1.5)
	for a in _aim_dirs(e.pos, 3):
		var ln: float = rng.randf_range(380.0, 620.0)
		var w := w_line(e, float(a), ln, 28.0, 0.9, 0.12, "", {"lock": first, "lc": "aim", "lc_len": 1.1, "pose": false})
		w.pos = e.pos
		first = false
		var o0: Vector2 = e.pos
		# 荆棘冒头，沿线 7 处向两侧各崩 1 枚棘刺（快慢交替）
		w.cb = func(ww):
			for k in 7:
				var q: Vector2 = o0 + Vector2.from_angle(float(ww.ang)) * (ln * (0.2 + 0.12 * float(k)))
				for sd in [-1.0, 1.0]:
					shot(e, q, float(ww.ang) + sd * (PI * 0.5 - 0.3), 120.0 + 25.0 * float(k % 2), 1, 0.04, _o(THORN, {"life": 3.0}))
	e["winter2"] = {"t0": g.t + 0.9, "t1": g.t + 0.9 + WN_T, "r": WN_R0, "tick": g.t + 0.9}


func _tick_winter(e: Dictionary) -> void:
	var wi = e.get("winter2")
	if not (wi is Dictionary) or g.t < float(wi.t0):
		return
	if g.t >= float(wi.t1) or e.get("dead", false):
		e.erase("winter2")
		return
	wi.r = maxf(WN_R1, WN_R0 - WN_V * (g.t - float(wi.t0)))
	if g.t >= float(wi.get("roll", 0.0)):
		# 12-18 §19：冬夜寒风从霜线往他身边卷雪——每 0.5 秒霜线上 6 处（角度不等距）各卷进 1 枚雪团（圆珠，慢，飞到离他 120 处散掉、不在他身上聚成一团），安全区里也要躲
		wi["roll"] = g.t + 0.5
		var a: float = g.rng_enemy.randf() * TAU
		var nr: int = 9 if act_i(e) >= 3 else 6   # 末段卷得更密
		for i in nr:
			var q: Vector2 = e.pos + Vector2(cos(a), sin(a) * g.combat.GROUND_Y) * float(wi.r)
			shot(e, q, (e.pos - q).angle() + g.rng_enemy.randf_range(-0.25, 0.25), 110.0, 1, 0.03, _o(SNOW, {"life": clampf((float(wi.r) - 120.0) / 110.0, 0.4, 2.2)}))
			a += g.rng_enemy.randf_range(0.8, 1.2) * TAU / float(nr)
	if g.t >= float(wi.tick):
		wi.tick = g.t + 0.5
		if g.combat.ground_d(g.ppos, e.pos) > float(wi.r) + 6.0:
			hit_now(e, g.ppos, 1.0, 0.04, {"chill": 1.0})


## ---- 二幕
## 追迹：拖着锤三段压上（各 280、≥720 px/秒），一路留脚印；1 秒后荆棘从脚印里按走过的顺序冒出来（r30，0.9 秒）
func _track(e: Dictionary, _dir: Vector2, _d: float) -> float:
	for k in 3:
		later(e, 0.75 * k, _track_step.bind(e, k))
	return 3.2


func _track_step(e: Dictionary, k: int) -> void:
	var from: Vector2 = _slide_to(e, 0.6)   # 同自我泯灭：按出手那一刻的位置画
	var a: float = (g.ppos + g.pvel.limit_length(150.0) * 0.3 - from).angle()
	pose(e, 0.6, "dash", {"hold": 0.3, "fx": cos(a)})
	var w := w_stab(e, a, 280.0, 40.0, 0.5, 0.15, "追迹" if k == 0 else "", {"pos": from, "lc": "step"})   # 实际 0.6（Boss 预警下限），不追踪，同跃斩
	if k == 0:
		_quiet(e, 0.75 * 2.0 + 0.5 + 0.84 + 0.9 + 1.5)
	w.cb = func(ww):
		var aa: float = float(ww.ang)
		later(e, 0.3, func():   # 冲到头，锤子往前掀出 5 团雪：从锤头那段弧上出来，不叠在一个点
			for i in 5:
				var a1: float = aa + lerpf(-0.5, 0.5, float(i) / 4.0)
				shot(e, from + Vector2.from_angle(aa) * 215.0 + Vector2.from_angle(a1) * 72.0, a1, 180.0, 1, 0.04, _o(SNOW, {"life": 2.6})))
		for j in 3:
			var p: Vector2 = from + Vector2.from_angle(aa) * (70.0 + 90.0 * j)
			# 防重叠：和 3 秒内还没冒完的荆棘距离 < 70 的就不再落（折返时足迹叠在一起）
			var live: Array = e.get("trk_pts", []).filter(func(x): return float(x[1]) > g.t)
			if live.any(func(x): return (x[0] as Vector2).distance_to(p) < 70.0):
				continue
			live.append([p, g.t + 2.0])
			e["trk_pts"] = live
			later(e, 0.6 + 0.12 * j, func():
				var sw := w_circle(e, p, 30.0, 0.9, 0.15, "", {"lock": false, "lc": "print", "lc_a": aa})
				sw.cb = func(_s):
					for da in ([-PI * 0.5, PI * 0.5, -0.5, 0.5, PI - 0.6, PI + 0.6] if act_i(e) < 2 else [-PI * 0.5, PI * 0.5, -0.5, 0.5]):
						shot(e, p + Vector2.from_angle(aa + da) * 14.0, aa + da, 130.0, 1, 0.03, _o(FLAKE, {"life": 2.8})))   # 脚印里的霜炸开，黑雪朝脚印两侧、斜前方、斜后方各崩 1 枚（三幕不崩斜后方：同时还有碑林）


## 英雄之誓：每个停驻点站起一个青色的战士影子，荆棘从他们的武器汇到他高举的锤上（宽 24，1.0 秒 14%）
func _oath(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var src: Array = []
	for s in e.stops:
		if not s.gone:
			src.append(s.pos)
	if src.is_empty():
		return -1.0
	_oath_from(e, src, "英雄之誓")
	return 1.3


func _oath_from(e: Dictionary, src: Array, nm: String) -> void:
	pose(e, 1.0, "slam", {"hold": 0.6})
	var few: bool = src.size() > 5
	for i in src.size():
		var sp: Vector2 = src[i]
		var ln: float = sp.distance_to(e.pos)
		var w := w_line(e, (e.pos - sp).angle(), ln, 12.0, 1.0, 0.14, nm if i == 0 else "", {"lock": i == 0, "lc": "oath", "lc_len": 0.9})
		w.pos = sp
		# 荆棘冒头，线上几处向两侧各崩 1 枚棘刺
		w.cb = func(ww):
			for f in ([0.5] if ln < 110.0 else ([0.3, 0.62] if ln < 200.0 else ([0.25, 0.5, 0.75] if few else [0.2, 0.4, 0.6, 0.8]))):   # 他就站在旁边时线很短：少崩几枚，不叠成一坨
				var q: Vector2 = sp + Vector2.from_angle(float(ww.ang)) * ln * f
				for sd in [-1.0, 1.0]:
					shot(e, q, float(ww.ang) + sd * PI * 0.5, 135.0, 1, 0.04, _o(THORN, {"life": 3.0}))
	e.channel = 1.0
	_quiet(e, 1.0 + 1.5)


## 黑痕：锤三下，三处冰面裂开（r45，0.9 秒 14%，追着队长落），渗出黑血，踩上去发黏 3 秒（扫雪能把它踢碎）
func _scar(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_quiet(e, 0.6 * 2.0 + 0.9 + 1.5)
	e["frost_pts"] = []
	for k in 3:
		later(e, 0.6 * k, _scar_one.bind(e, k))
	e.channel = 2.1
	return 2.2


## 防重叠：第 2、3 个落点离前面的落点 < 110 就沿队长移动的横向挪开（不再跟踪），3 块冰面不叠在一起
func _scar_one(e: Dictionary, k: int) -> void:
	var p: Vector2 = g.ppos
	var pts: Array = e.get("frost_pts", [])
	var x := {"lock": k == 0, "lc": "scar"}
	if k == 0 or pts.all(func(q): return (q as Vector2).distance_to(p) >= 110.0):
		x.merge({"track_pos": "leader", "track": 0.26}, true)
	else:
		var side: Vector2 = (g.pvel.normalized() if g.pvel.length() > 10.0 else (g.ppos - e.pos).normalized()).orthogonal()
		for t in 6:
			var sd: float = 1.0 if (k + t) % 2 == 0 else -1.0
			var cand: Vector2 = g.ppos + side * sd * 110.0 * float(1 + t / 2)
			if pts.all(func(q): return (q as Vector2).distance_to(cand) >= 110.0):
				p = cand
				break
	pts.append(p)
	e["frost_pts"] = pts
	pose(e, 0.9, "slam", {"hold": 0.25, "fx": p.x - e.pos.x})
	var w := w_circle(e, p, 45.0, 0.9, 0.14, "黑痕" if k == 0 else "", x)
	w.cb = func(ww):
		if not e.has("ice"):
			e["ice"] = []
		e.ice.append({"pos": ww.pos, "r": 60.0, "until": g.t + 3.0, "t0": g.t})
		# 落地溅一圈霜粉（16 枚雪球，快慢交替、角度不等距、朝队长 ±20° 不出；从冰面边上出来，不叠在一个点）
		var pa: float = (g.ppos - (ww.pos as Vector2)).angle()
		var a: float = pa + deg_to_rad(20.0) + g.rng_enemy.randf_range(0.0, 0.3)
		for i in 16:
			shot(e, (ww.pos as Vector2) + Vector2.from_angle(a) * 22.0, a, 90.0 + 35.0 * float(i % 2), 0, 0.03, _o(SNOW_S, {"life": 3.2}))
			a += g.rng_enemy.randf_range(deg_to_rad(15.0), deg_to_rad(22.0))


func _tick_ice(e: Dictionary, _dt: float) -> void:
	if not e.has("ice"):
		return
	e.ice = e.ice.filter(func(x): return float(x.until) > g.t)
	for x in e.ice:
		if g.ppos.distance_to(x.pos) < float(x.r):
			g.combat.slow_leader("lead_ice", 0.3, 0.7)
			break


## 扫雪：锤头贴地一扫，身前 80°、r420 掀起一扇积雪；里头有黑痕的冰面就一起踢碎，碎冰朝外溅
func _sweep(e: Dictionary, dir: Vector2, _d: float) -> float:
	var a: float = dir.angle()
	_quiet(e, 0.8 + 1.5)
	pose(e, 0.8, "sweep", {"hold": 0.6, "fx": dir.x})
	var src: Array = (e.get("ice", []) as Array).filter(func(x): return x.pos.distance_to(e.pos) < 420.0 and absf(angle_difference((x.pos - e.pos).angle(), a)) < deg_to_rad(40.0))
	w_cone(e, a, deg_to_rad(40.0), 420.0, 0.8, 0.0, "扫雪", {"lc": "sweep"})
	e.channel = 1.0
	later(e, 0.8, _sweep_go.bind(e, a, src))
	return 1.4


func _sweep_go(e: Dictionary, a: float, src: Array) -> void:
	for x in src:
		e.ice.erase(x)
		for k in 8:
			var a1: float = a + lerpf(-0.6, 0.6, k / 7.0)
			shot(e, (x.pos as Vector2) + Vector2.from_angle(a1) * 24.0, a1, 260.0, 2, 0.12, _o(FLAKE_L, {"life": 2.5}))
	if src.is_empty():
		# 三排雪球，6 / 5 / 4 枚由快到慢、排间错开半格；从锤头扫过的那段弧上出来，不叠在一个点
		for row in [[6, 0.55, 250.0, 2.6, 92.0], [5, 0.44, 175.0, 3.4, 78.0], [4, 0.33, 120.0, 4.0, 64.0]]:
			for k in int(row[0]):
				var a1: float = a + lerpf(-float(row[1]), float(row[1]), float(k) / float(int(row[0]) - 1))
				shot(e, e.pos + Vector2.from_angle(a1) * float(row[4]), a1, float(row[2]), 1, 0.05, _o(SNOW, {"life": float(row[3])}))


## ---- 三幕
## 战士碑林：他砸一锤，场上 8 处站起覆雪的战士立像（r50，1.0 秒 13%），立 4 秒挡路，之后按次序一尊尊碎成黑雪；队长冲刺掠过能把雪拂掉（_brush）。
## 三幕里立完就接英雄之誓：石像和停驻点的战士一起举起武器，荆棘从他们身上汇到锤上
func _steles(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = center(e)
	var rng: RandomNumberGenerator = g.rng_enemy
	var spots: Array = []   # 立在哪
	for t in 120:   # 随机角、两两 ≥30°，半径 160–320 各不相同，不立在盔上
		if spots.size() >= 8:
			break
		var a: float = rng.randf() * TAU
		var q: Vector2 = c + Vector2.from_angle(a) * rng.randf_range(160.0, 320.0)
		if spots.all(func(b): return absf(angle_difference(a, ((b as Vector2) - c).angle())) >= deg_to_rad(30.0)) and e.get("stops", []).all(func(s): return s.gone or q.distance_to(s.pos) > 84.0):
			spots.append(q)
	pose(e, 1.0, "slam", {"hold": 1.3})
	e.channel = 2.4
	for k in spots.size():
		later(e, 0.15 * k, _stele.bind(e, spots[k], k))
	if act_i(e) < 2:
		return 2.4
	later(e, 2.4, func():
		var src: Array = []
		for o in e.get("obst", []):
			if o.has("lc_v") and not o.has("off"):
				src.append(o.pos)
				o["lc_up"] = g.t
		for s in e.stops:
			if not s.gone and src.all(func(q): return (q as Vector2).distance_to(s.pos) > 90.0):
				src.append(s.pos)
		if not src.is_empty():
			_oath_from(e, src, ""))
	return 3.8


## 拂去积雪（用户 12-24；依据 RO3-END-2：寒檀走过碑林，用风拂去断角上的雪）：队长冲刺掠过一尊石像，它身上的雪和黑雪就被带走，
## 不再响应英雄之誓（正冒头的那根荆棘也收回）、不再散黑雪、也不再挡路。只认冲刺，走过去碰到照样挡
func _brush(e: Dictionary) -> void:
	if g.dash_t <= 0.0:
		return
	for o in e.get("obst", []):
		if not o.has("lc_v") or o.has("off") or g.ppos.distance_to(o.pos) > float(o.r) + 22.0:
			continue
		o["off"] = g.t
		o["off_d"] = g.dash_dir
		o.r = -10.0   # 不再挡路（obst_tick 按 r + 10 推人）
		g.warns = g.warns.filter(func(w): return w.done or str(w.get("lc", "")) != "oath" or not is_same(w.owner, e) or (w.pos as Vector2).distance_to(o.pos) > 6.0)
		Sfx.play("dodge", -8.0, 0.8, 0.05)


func _stele(e: Dictionary, p: Vector2, k: int) -> void:
	var w := w_circle(e, p, 50.0, 1.0, 0.13, "战士碑林" if k == 0 else "", {"lock": k == 0, "lc": "stele", "lc_k": k})
	w.cb = func(_ww):
		add_obst(e, p, 30.0, 4.0)
		e.obst.back()["lc_v"] = k % 3
		var ob: Dictionary = e.obst.back()
		if act_i(e) >= 2:
			later(e, 4.0, func():   # 碎成黑雪：慢慢飘开一圈
				if ob.has("off"):
					return   # 雪已经被拂走了
				var a0: float = g.rng_enemy.randf() * TAU
				for i in 10:
					shot(e, p + Vector2.from_angle(a0 + TAU * float(i) / 10.0) * 24.0, a0 + TAU * float(i) / 10.0, 85.0 + 30.0 * float(i % 2), 1, 0.04, _o(FLAKE, {"hold": 0.3, "life": 3.6})))


## ---- 末段
## 泯灭冲（原作【自我泯灭】的加速）：三次横穿全场。每次先亮路 0.6 秒，从队长身上直穿到场边（半宽 40，和追迹一样）；
## 冲完弓身喘 1.4 秒（受伤 ×1.4，反击窗口），身上迸一次 r120 的寒气（提示 1.4 秒）：先打他，再走开。冬夜的圈还在时不放：一个要贴着他，一个要躲开他
const CROSS_N := 3
const CROSS_ST := 1.4      # 两次之间：亮路 0.6 + 穿过去约 0.8
const CROSS_DC := 2400.0   # 减速：穿 800 用 0.8 秒


func _cross(e: Dictionary, _dir: Vector2, _d: float) -> float:
	if e.get("winter2") is Dictionary:
		return -1.0
	e.move_name = "泯灭冲"
	e.move_t = g.t
	mat_snd(e, "泯灭冲")
	e["cross_t"] = g.t + CROSS_ST * float(CROSS_N)   # 画面：身上冒黑烟、拖残影
	for k in CROSS_N:
		later(e, CROSS_ST * float(k), _cross_one.bind(e, k))
	later(e, CROSS_ST * float(CROSS_N), func():
		_pulse(e, 120.0, 1.4)
		_kneel(e, 1.4)
		later(e, 1.4, func(): _arc_shards(e, e.pos, 180.0, 0.08, _o(FLAKE, {"life": 3.0})))
		vuln(e, 1.4, 1.4)
		g.combat.start_break(e, 1.4))
	return CROSS_ST * float(CROSS_N) + 1.4


func _cross_one(e: Dictionary, k: int) -> void:
	var from: Vector2 = _slide_to(e, 0.6)
	var a: float = (g.ppos - from).angle()
	var ln: float = clampf(_to_edge(from, a) - 40.0, 260.0, 1000.0)
	pose(e, 0.6, "dash", {"hold": 0.7, "fx": cos(a)})
	var w := w_stab(e, a, ln, 40.0, 0.6, 0.18, "", {"pos": from, "lc": "rush", "spd": sqrt(2.0 * CROSS_DC * ln)})
	w.cb = func(ww):
		later(e, 0.0, func(): e.dash_decel = CROSS_DC)
		var n: int = clampi(int(ln / 50.0), 5, 15)   # 沿路每隔约 50 往两侧各甩一枚，快慢交替
		for i in n:
			var q: Vector2 = from + Vector2.from_angle(float(ww.ang)) * ln * (float(i) + 0.7) / float(n)
			for sd in [-1.0, 1.0]:
				shot(e, q, float(ww.ang) + sd * PI * 0.5, 110.0 + 40.0 * float(i % 2), 1, 0.05, _o(FLAKE, {"hold": 0.15, "life": 3.0}))
		if k >= CROSS_N - 1:
			return   # 最后一次停下是反击窗口，身边不堵弹
		later(e, minf(0.75, sqrt(2.0 * ln / CROSS_DC)), func():   # 冲到场边站住，回身往场里迸一把
			var back: float = (center(e) - e.pos).angle()
			for i in 11:
				var a1: float = back + lerpf(-1.0, 1.0, float(i) / 10.0)
				shot(e, e.pos + Vector2.from_angle(a1) * 60.0, a1, 150.0 + 40.0 * float(i % 2), 1, 0.05, _o(FLAKE, {"hold": 0.15, "life": 3.2})))


## 从 p 朝 a 走到场边多远（没冻结场地时按 700）
func _to_edge(p: Vector2, a: float) -> float:
	if not g.zone_frozen:
		return 700.0
	var d := Vector2.from_angle(a)
	var f: Vector2 = p - g.zone_next_c
	var h: float = f.dot(d)
	var q: float = h * h - f.length_squared() + g.zone_next_r * g.zone_next_r
	return -h + sqrt(maxf(0.0, q))


## 战士之誓（原作关卡「萨米之熵」同场木裂战士）：他横锤一指（0.6 秒），两名战士顶开积雪站起来，
## 在离队长最近的 2 个停驻点各召 1 只木裂战士（现成敌人 warrior）守点；战士活着，那个点就点不亮（s.guard）。本作拟：守点规则
func _oath_warriors(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var ss: Array = e.stops.filter(func(s): return not s.gone and not (s.get("guard") is Dictionary))
	if ss.is_empty():
		return -1.0
	ss.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(g.ppos) < (y.pos as Vector2).distance_to(g.ppos))
	pose(e, 0.6, "point", {"hold": 0.8})
	e.move_name = "战士之誓"
	e.move_t = g.t
	mat_snd(e, "战士之誓")
	later(e, 0.6, func(): mat_snd(e, "战士之誓", "hit", true))   # 战士顶开积雪站起来
	for s in ss.slice(0, 2):
		var st: Dictionary = s
		later(e, 0.6, func():
			var ms: Array = _raise(e, 1, 0.0, st.pos)
			if not ms.is_empty():
				st["guard"] = ms[0]
				st.lit = 0.0)
	return 1.0


## 剥离本我：竖锤杵地，场边三处雪地裂成黑水（r60，1.0 秒 15%），手从里面伸出来，把队长往最近那处拽（40 px/秒，3 秒）。
## 末段冬夜同时往里收：圈逼着人贴近他，手把人往外拽
func _strip(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = center(e)
	var ar: float = float(D.ENEMIES[e.type].get("arena_r", 520.0))
	var pts: Array = []
	var a0: float = (g.ppos - c).angle()
	for k in 3:
		pts.append(c + Vector2.from_angle(a0 + TAU * k / 3.0 + 0.5 + g.rng_enemy.randf_range(-0.35, 0.35)) * ar * g.rng_enemy.randf_range(0.75, 0.9))   # 不摆成正三角
	pose(e, 1.0, "plant", {"hold": 1.8})
	for k in 3:
		var pw := w_circle(e, pts[k], 60.0, 1.0, 0.15, "剥离本我" if k == 0 else "", {"lock": k == 0, "lc": "pool"})
		if act_i(e) >= 3:
			pw.cb = func(_w):   # 手一下下往外够，每够一下往场里甩一扇黑雪，三处错开
				for j in 4:
					later(e, 0.3 * float(k) + 0.95 * float(j), func():
						var a1: float = (c - (pts[k] as Vector2)).angle() + g.rng_enemy.randf_range(-0.35, 0.35)
						for i in 7:
							var a2: float = a1 + lerpf(-0.9, 0.9, float(i) / 6.0)
							shot(e, (pts[k] as Vector2) + Vector2.from_angle(a2) * 46.0, a2, 115.0 + 35.0 * float(i % 2), 1, 0.04, _o(FLAKE, {"hold": 0.15, "life": 3.4})))
	e["pull"] = {"pts": pts, "t0": g.t, "t1": g.t + 3.0}
	e.channel = 1.6
	if act_i(e) >= 3:
		_winter_on(e, "")
		e.pull.t1 = float(e.winter2.t1)
		return 0.9 + WN_T + 0.3
	return 1.6


func _tick_pull(e: Dictionary, dt: float) -> void:
	var pl = e.get("pull")
	if not (pl is Dictionary):
		return
	if g.t >= float(pl.t1):
		e.erase("pull")
		return
	var best: Vector2 = pl.pts[0]
	for p in pl.pts:
		if p.distance_to(g.ppos) < best.distance_to(g.ppos):
			best = p
	if best.distance_to(g.ppos) > 70.0:
		g.ppos += (best - g.ppos).normalized() * 40.0 * dt


func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.final_draw(e)   # 登记：画面都在 lead_canon.gd
		return
	for s in e.get("stops", []):   # 别的主题借脚本、没有画面模块时的占位
		if not s.gone:
			cv.draw_circle(s.pos, 18.0, Color(1.0, 0.85, 0.4, 0.75) if float(s.lit) > g.t else Color(0.6, 0.7, 0.85, 0.45))


## 机器人主轴：挑一个能用的停驻点，没亮先站过去点亮，亮了就站到「停驻点在自己和木裂连线上、点后 80」的位置让他走过去
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	if float(e.get("annihil_t", 0.0)) > g.t or act_i(e) >= 3:
		return Vector2.INF
	var best = null
	var bd := INF
	for s in e.get("stops", []):
		if s.gone or g.t < float(s.next) - 2.0:
			continue
		var d: float = s.pos.distance_to(p) + s.pos.distance_to(e.pos) * 0.5
		if d < bd:
			bd = d
			best = s
	if best == null:
		return Vector2.INF
	if float(best.lit) <= g.t + 1.0:
		return go_to(p, best.pos, 20.0)
	var away: Vector2 = (best.pos - e.pos)
	if away.length() < 1.0:
		return Vector2.INF
	return go_to(p, best.pos + away.normalized() * 80.0, 20.0)


## 不理主轴：绕开停驻点（离任何一个点都保持 120 以上）
func axis_ignore(e: Dictionary, p: Vector2) -> Vector2:
	for s in e.get("stops", []):
		if not s.gone and s.pos.distance_to(p) < 120.0:
			return (p - s.pos).normalized()
	return Vector2.INF


## 机器人危险区：冬夜的荆棘圈以外
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	var wi = e.get("winter2")
	if wi is Dictionary and g.t >= float(wi.t0) - 0.3:
		return g.combat.ground_d(q, e.pos) > float(wi.r) - 40.0 - pad   # 往他身边走
	return false

## 「木裂」埃克提尔尼尔（结局二 直至冬夜降临）：招式按 docs/393 §11.6（15 招），范围 / 位移按 §12.4 / 359 §2.6 威慑下限。
## 整只的读法：地上的刻痕和冰面——弹都从地面来（斩痕、裂纹、冰面、足迹），他狂奔时撞碎场上的冰柱。
## 追击型近战（移速 90），主轴「停驻」：场上 4 个停驻点，他走到 45 内就停 2.5 秒、「树痕之盔」落地，4 秒内受伤 ×1.5（平时 ×0.5，docs/392 §15.2 A），点 8 秒后重亮；
## 二幕停驻点冻住，队长先跑过点亮（5 秒有效）；三幕只剩 3 个，霜息会把 180 内点亮的重新冻住；末段（10% 以下）停驻点全碎。
## 【自我泯灭】过 70% / 40% / 10% 卡点时各一次（原作）：3 段折线狂奔、期间受伤 ×0.2，进出各一次寒冷脉冲，结束召 2 只木裂战士。
## 招：一幕 树痕劈 ③（含跃斩）/ 霜息 ① / 冰痕 ② / 冬夜 ④；二幕 追迹 ① / 英雄之誓 ② / 横踢冰屑 ③ / 冻土 ①；
## 三幕 树痕阵 ② / 长冬 ①+障碍 / 连息 ① / 劈山 ②；末段 泯灭冲 ②×4 / 坍缩 ①+牵引。画面全部占位，正式特效交 fx-declutter。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const STOP_R := 60.0
const TIER_SH := 2   # 冰屑成组弹的档位（12-03 弹密度：中档时当量 54 / 109 掉出最终 Boss 线 → 大档）
## 12-18 通用口径（docs/393 §19）：冰屑 / 碎冰 = 菱形长弹、弹头朝飞行方向；雪 / 霜粉 = 圆珠
## no_extend：最终 Boss 场地冻结后弹会被续命飞到场边（shot_pool._arena_fly），余波弹要按招里写的寿命散掉，图案才不糊成满屏
const ICE := {"bshape": "diamond", "bR": 7.0, "no_extend": true}
const ICE_L := {"bshape": "diamond", "bR": 8.5, "no_extend": true}
const SNOW := {"bshape": "orb", "bR": 6.0, "no_extend": true}


func _o(base: Dictionary, x: Dictionary) -> Dictionary:
	var d: Dictionary = base.duplicate()
	d.merge(x, true)
	return d


## 背景弹（冰屑环）让路：招式出手 → 余波结算后 1.5 秒不出新环
func _quiet(e: Dictionary, secs: float) -> void:
	e["bg_quiet"] = maxf(float(e.get("bg_quiet", 0.0)), g.t + secs)


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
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
				e["brk_len"] = 5.0
				e["break_ring_until"] = g.t + 5.0
				g.combat.start_break(e, 2.5)
	if e.get("channel", 0.0) > 0.0:
		e.channel = maxf(0.0, e.channel - dt)
	# 霜息：主拍，固定每 5 秒一次（12-03 节奏卡 docs/393 §16.4；原作「每 5 秒对半径 2 格施加寒冷」），不占出招令牌、不随卡点变速；
	# 三幕会冻住 180 内点亮的停驻点；自我泯灭狂奔中、冻僵时顺延
	if g.t >= float(e.get("breath_t", 0.0)) and ai < 3 and float(e.get("annihil_t", 0.0)) <= g.t and not e.get("coma", false):
		e.breath_t = g.t + 5.0
		_breath(e)
	_tick_ice(e, dt)
	_tick_winter(e)
	_tick_pull(e, dt)
	# 12-03 §16.7：「他撞碎冰柱」删掉（免得和其他 Boss 撞成引导型），冰柱只当障碍
	_tick_rush(e, dt)
	pick(e, ready and float(e.get("annihil_t", 0.0)) <= g.t, dir, dist)


## ---- 压力层「冰屑环」（11-30，替换公共 ambient shard）：间隔随卡点加速 1.3 × 0.85^幕（一幕 1.3 → 末段 0.8 秒）。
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
			continue   # 12-18 §19：招式余波那段冰屑环让路，本招的弹图案才读得出
		e["amb_n"] = int(e.get("amb_n", 0)) + 1
		# 12-07 协调人审片（冰屑环弹链太粗太密、同时 2–3 圈）：寿命 = 间隔（场上同时最多 1 圈），速 80 → 150（一圈飞 120–195 就散）
		_shard_groups(e, e.pos, 150.0, 0.03, _o(ICE, {"life": iv}))


## 12-03 弹密度（协调人：浅白小圆弹均匀撒满全屏，同双王 / 意志）：冰屑环每次约 13 枚小弹 → 2 组 × 4 枚大档（不带 small），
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
			# 12-03 节奏卡（docs/393 §16.4）：每幕 4 招 + 个性（自我泯灭 / 停驻）；横踢冰屑从二幕挪来补满一幕，二幕删它、三幕删连息（和主拍霜息重复）
			return [["树痕劈", 3.5, 0.0, 520.0, _cleave], ["冬夜", 8.0, 0.0, 9999.0, _winter], ["冰痕", 6.0, 120.0, 800.0, _crack], ["横踢冰屑", 7.0, 0.0, 520.0, _kick]]
		1:
			return [["英雄之誓", 10.0, 0.0, 9999.0, _oath], ["追迹", 9.0, 0.0, 700.0, _track], ["冻土", 9.0, 0.0, 9999.0, _frostland], ["树痕劈", 3.5, 0.0, 520.0, _cleave]]
		2:
			# 12-03 §16.7：树痕阵 / 劈山删（直线第 3、4 招），补原作木裂战士「战士之誓」，追迹挪进来
			return [["长冬", 14.0, 0.0, 9999.0, _long_winter], ["树痕劈", 3.5, 0.0, 520.0, _cleave], ["战士之誓", 14.0, 0.0, 9999.0, _oath_warriors], ["追迹", 9.0, 0.0, 700.0, _track]]
	return [["坍缩", 9.0, 0.0, 9999.0, _collapse], ["泯灭冲", 4.0, 0.0, 9999.0, _sprint4]]


func all_moves(_e: Dictionary) -> Array:
	return [["树痕劈", 3.5, 0.0, 9999.0, _cleave], ["霜息", 5.0, 0.0, 9999.0, _m_breath], ["冰痕", 6.0, 0.0, 9999.0, _crack], ["冬夜", 8.0, 0.0, 9999.0, _winter],
		["追迹", 9.0, 0.0, 9999.0, _track], ["英雄之誓", 10.0, 0.0, 9999.0, _oath], ["横踢冰屑", 7.0, 0.0, 9999.0, _kick], ["冻土", 9.0, 0.0, 9999.0, _frostland],
		["长冬", 14.0, 0.0, 9999.0, _long_winter], ["战士之誓", 14.0, 0.0, 9999.0, _oath_warriors],
		["泯灭冲", 4.0, 0.0, 9999.0, _sprint4], ["坍缩", 9.0, 0.0, 9999.0, _collapse], ["自我泯灭", 99.0, 0.0, 9999.0, _m_annihil]]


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
	# 11-30「冲成一片」：每过一道卡点多冲一段（一次 4 段、二次 5 段、三次 6 段），段间 0.75 秒（原 1.0），每段沿冲线两侧崩冰屑
	var n: int = 3 + clampi(act_i(e), 1, 3)
	var dur: float = 0.15 + 0.75 * float(n) + 0.3
	e.annihil_t = g.t + dur
	e.move_name = "自我泯灭"
	e.move_t = g.t
	_pulse(e)
	pose(e, 0.75)
	for k in n:
		later(e, 0.15 + 0.75 * k, func():
			var from: Vector2 = _slide_to(e, 0.6)   # 第 2 段起身体还在滑：起点、角度、长度都按出手那一刻的位置算
			var w := w_stab(e, (g.ppos - from).angle(), clampf(from.distance_to(g.ppos) + 80.0, 200.0, 460.0), 60.0, 0.6, 0.20, "", {"pos": from})
			w.cb = func(ww):
				var dv: Vector2 = Vector2.from_angle(float(ww.ang))
				# 12-03 弹密度：沿冲线 4 处 × 两侧 8 枚小弹 → 中段 1 处两侧各 2 枚一股（共 4 枚中档）
				var q: Vector2 = from + dv * float(ww.len) * 0.5
				for sd in [-1.0, 1.0]:
					for j in 2:
						shot(e, q + dv * (14.0 * float(j)), dv.angle() + sd * PI * 0.5, 150.0, TIER_SH, 0.05, _o(ICE_L, {"hold": 0.15, "life": 1.6})))
	later(e, dur, _annihil_end.bind(e))
	if act_i(e) >= 3:
		for s in e.stops:
			s.gone = true


## 连冲（自我泯灭 / 追迹）第 2 段起：上一段冲完才 0.15 秒就画下一段的预警，身体还在滑，到出手时又滑出 180–300 px；
## 预警要从那时的位置画起（协调人 12-22）。v = |e.kb|，每秒减 900，dur 秒里滑 v·t − 450·t²；这段时间里停得下来就是 v² ÷ 1800
func _slide_to(e: Dictionary, dur: float) -> Vector2:
	var kb: Vector2 = e.get("kb", Vector2.ZERO)
	var v: float = kb.length()
	if v < 1.0 or not e.get("kb_self", false):
		return e.pos
	var t: float = minf(dur, v / 900.0)
	return g.combat.arena_clamp(e.pos + kb / v * (v * t - 450.0 * t * t), 80.0)


func _annihil_end(e: Dictionary) -> void:
	_pulse(e)
	summon(e, "warrior", 2, 50.0)


func _cold_hit(e: Dictionary, r: float) -> void:
	if g.ppos.distance_to(e.pos) < r + 12.0:
		var c = g.mech("cold")
		if c != null:
			c.add_cold(float(D.ENEMIES[e.type].get("cold_pulse", 40.0)), true)


func _pulse(e: Dictionary) -> void:
	var w := w_self(e, 180.0, 1.9, 0.08, "")
	w.cb = func(_ww): _cold_hit(e, 180.0)


## ---- 一幕
## 霜息：自身 r180（1.9 / 1.8），8% + 寒冷；三幕冻住 180 内点亮的停驻点
func _breath(e: Dictionary) -> void:
	var w := w_self(e, 180.0, 1.9, 0.08, "霜息")
	w.cb = func(_ww):
		_cold_hit(e, 180.0)
		if act_i(e) >= 2:
			for s in e.stops:
				if s.pos.distance_to(e.pos) < 180.0:
					s.lit = 0.0


## 树痕劈：120° r200（1.9 / 1.8），劈完在扇区地面刻 3 道树痕（各到 420），0.8 秒后裂开 10%；队长离他 >260 时先跃进 240（跃斩，写 0.45，按 Boss 预警下限实际 0.6；
## 不追踪，锁定 0.6 ≥ (40 + 12) ÷ 105 + 0.1 = 0.595，12-22 四次复核去掉 0.1 秒追踪，追迹同）
func _cleave(e: Dictionary, dir: Vector2, d: float) -> float:
	var lead_t := 0.0
	if d > 260.0:
		w_stab(e, dir.angle(), 240.0, 40.0, 0.45, 0.06, "")
		lead_t = 0.55
	later(e, lead_t, _cleave_go.bind(e))
	e.channel = 2.0 + lead_t
	return 2.1 + lead_t


func _cleave_go(e: Dictionary) -> void:
	_quiet(e, 1.9 + 0.8 + 1.5)
	var w := w_cone(e, (g.ppos - e.pos).angle(), PI / 3.0, 200.0, 1.9, 0.18, "树痕劈", {"track": 0.1, "shake": 2.5})   # 结算轻震（docs/429 第 6 项 C2）
	w.cb = func(ww):
		for s in [-0.6, 0.0, 0.6]:
			var a: float = float(ww.ang) + s
			var p0: Vector2 = e.pos
			var m := w_line(e, a, 420.0, 14.0, 0.8, 0.10, "", {"lock": false})
			m.pos = p0
			# 12-18 §19：树痕裂开，沿痕 5 处朝两侧崩一对冰屑（离本体由近到远先后崩，读成「裂缝一路炸开」）
			m.cb = func(_m2):
				for k in 5:
					var q: Vector2 = p0 + Vector2.from_angle(a) * (110.0 + 75.0 * float(k))
					later(e, 0.07 * float(k), func():
						for sd in [-1.0, 1.0]:
							shot(e, q, a + sd * PI * 0.5, 125.0, 1, 0.04, _o(ICE, {"life": 3.0})))
				later(e, 0.3, func(): fan(e, p0 + Vector2.from_angle(a) * 420.0, a, 0.3, 3, 160.0, 1, 0.04, _o(ICE, {"life": 3.0})))   # 痕尾迸 3 枚


## 冰痕：朝队长跺脚，一道冰裂贴地向前跑 720，沿途分出 4 道支裂（宽 28）
func _crack(e: Dictionary, dir: Vector2, _d: float) -> float:
	var a: float = (g.ppos + g.pvel.limit_length(150.0) * 0.3 - e.pos).angle()
	_quiet(e, 0.8 + 0.45 + 1.5)
	var wm := w_line(e, a, 720.0, 14.0, 0.8, 0.16, "冰痕", {"track": 0.4})
	var o0: Vector2 = e.pos
	wm.cb = func(ww):
		# 12-18 §19：主裂跑到头，尽头迸出 7 枚扇形冰刺（顺裂缝方向）
		fan(e, o0 + Vector2.from_angle(float(ww.ang)) * 720.0, float(ww.ang), 0.55, 7, 170.0, 1, 0.04, _o(ICE, {"life": 3.0}))
	for k in 4:
		var p: Vector2 = e.pos + Vector2.from_angle(a) * (160.0 + 130.0 * k)
		var s: float = 1.0 if k % 2 == 0 else -1.0
		later(e, 0.15 * k, _branch.bind(e, p, a + s * 0.6, 220.0))
	return 1.2


func _branch(e: Dictionary, p: Vector2, a: float, ln: float) -> void:
	var w := w_line(e, a, ln, 14.0, 0.8, 0.16, "", {"lock": false})
	w.pos = p
	w.cb = func(_ww): fan(e, p + Vector2.from_angle(a) * ln, a, 0.4, 5, 150.0, 1, 0.04, _o(ICE, {"life": 3.0}))   # 12-18 §19：支裂尽头 5 枚冰刺


## 冬夜（12-03 §16.7 改「区域封锁 + 贴身」：原来外扩弧 + 找开口，和意志 / 雪祀撞型）：他是英雄，冬夜里只有他身边不冷。
## 起手 0.9 秒（本体 tell 圈 + 2–3 道冰刺线指向队员，照旧 12%）→ 场上结霜：霜线从他身周 700 以每秒 200 往里收到 r 220，
## 收到后保持，总长 4 秒；霜线以外每 0.5 秒 4% + 寒冷。安全区跟着他走（圆心 = 他当下位置），要贴着他打。
## 画面字段 e.winter2 = {t0 开始收, t1 结束, r 当前霜线半径}，圆心读 e.pos。原作依据：「每 5 秒对周围施加寒冷」反过来用，本作拟
const WN_R0 := 700.0
const WN_R1 := 220.0
const WN_V := 200.0
const WN_T := 4.0


func _winter(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var rng: RandomNumberGenerator = g.rng_enemy
	w_self(e, WN_R1, 0.9, 0.0, "冬夜")
	var first := true
	_quiet(e, 0.9 + 1.5)
	for a in _aim_dirs(e.pos, 3):
		var ln: float = rng.randf_range(380.0, 620.0)
		var w := w_line(e, float(a), ln, 28.0, 0.9, 0.12, "", {"lock": first})
		w.pos = e.pos
		first = false
		var o0: Vector2 = e.pos
		# 12-18 §19：冰刺线结算碎开，沿线 7 处向两侧各崩 1 枚冰屑（快慢交替）
		w.cb = func(ww):
			for k in 7:
				var q: Vector2 = o0 + Vector2.from_angle(float(ww.ang)) * (ln * (0.2 + 0.12 * float(k)))
				for sd in [-1.0, 1.0]:
					shot(e, q, float(ww.ang) + sd * (PI * 0.5 - 0.3), 120.0 + 25.0 * float(k % 2), 1, 0.04, _o(ICE, {"life": 3.0}))
	e["winter2"] = {"t0": g.t + 0.9, "t1": g.t + 0.9 + WN_T, "r": WN_R0, "tick": g.t + 0.9}
	return 1.4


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
		for i in 6:
			var q: Vector2 = e.pos + Vector2.from_angle(a) * float(wi.r)
			shot(e, q, (e.pos - q).angle() + g.rng_enemy.randf_range(-0.25, 0.25), 110.0, 1, 0.03, _o(SNOW, {"life": clampf((float(wi.r) - 120.0) / 110.0, 0.4, 2.2)}))
			a += g.rng_enemy.randf_range(deg_to_rad(48.0), deg_to_rad(72.0))
	if g.t >= float(wi.tick):
		wi.tick = g.t + 0.5
		if g.ppos.distance_to(e.pos) > float(wi.r) + 6.0:
			hit_now(e, g.ppos, 1.0, 0.04, {"chill": 1.0})


## ---- 二幕
## 追迹：三段突进（各 280、≥720 px/秒），每步留冰足迹；1 秒后足迹按走过的顺序冒冰刺（r30，0.9 / 0.5）
func _track(e: Dictionary, _dir: Vector2, _d: float) -> float:
	for k in 3:
		later(e, 0.75 * k, _track_step.bind(e, k))
	return 3.2


func _track_step(e: Dictionary, k: int) -> void:
	var from: Vector2 = _slide_to(e, 0.6)   # 同自我泯灭：按出手那一刻的位置画
	var a: float = (g.ppos + g.pvel.limit_length(150.0) * 0.3 - from).angle()
	var w := w_stab(e, a, 280.0, 40.0, 0.5, 0.15, "追迹" if k == 0 else "", {"pos": from})   # 实际 0.6（Boss 预警下限），不追踪，同跃斩
	if k == 0:
		_quiet(e, 0.75 * 2.0 + 0.5 + 0.84 + 0.9 + 1.5)
	w.cb = func(ww):
		var aa: float = float(ww.ang)
		fan(e, from + Vector2.from_angle(aa) * 280.0, aa, 0.5, 5, 180.0, 1, 0.04, _o(ICE, {"life": 2.6}))   # 12-18 §19：每段突进冲到头，前方甩出 5 枚扇形冰屑
		for j in 3:
			var p: Vector2 = from + Vector2.from_angle(aa) * (70.0 + 90.0 * j)
			# 12-18 §19 防重叠：和 3 秒内还没冒完的冰刺距离 < 70 的就不再落（折返时足迹叠在一起）
			var live: Array = e.get("trk_pts", []).filter(func(x): return float(x[1]) > g.t)
			if live.any(func(x): return (x[0] as Vector2).distance_to(p) < 70.0):
				continue
			live.append([p, g.t + 2.0])
			e["trk_pts"] = live
			later(e, 0.6 + 0.12 * j, func():
				var sw := w_circle(e, p, 30.0, 0.9, 0.15, "", {"lock": false})
				sw.cb = func(_s):
					for da in [-PI * 0.5, PI * 0.5, -0.5, 0.5]:
						shot(e, p, aa + da, 130.0, 1, 0.03, _o(ICE, {"life": 2.8})))   # 冰刺碎开，朝足迹两侧 + 斜前方两枚各崩 1 枚


## 英雄之誓：他举刃，每个停驻点向他射一道冰线（宽 24，1.0 / 0.5）
func _oath(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var first := true
	for s in e.stops:
		if s.gone:
			continue
		var ln: float = s.pos.distance_to(e.pos)
		var w := w_line(e, (e.pos - s.pos).angle(), ln, 12.0, 1.0, 0.14, "英雄之誓" if first else "", {"lock": first})
		w.pos = s.pos
		first = false
		var sp: Vector2 = s.pos
		# 12-18 §19：誓言冰线结算崩碎，线上 1/5–4/5 四处向两侧各崩 1 枚冰屑
		w.cb = func(ww):
			for f in [0.2, 0.4, 0.6, 0.8]:
				var q: Vector2 = sp + Vector2.from_angle(float(ww.ang)) * ln * f
				for sd in [-1.0, 1.0]:
					shot(e, q, float(ww.ang) + sd * PI * 0.5, 135.0, 1, 0.04, _o(ICE, {"life": 3.0}))
	e.channel = 1.0
	if not first:
		_quiet(e, 1.0 + 1.5)
	return -1.0 if first else 1.3


## 冻土：3 个追踪落点（r45，0.9 / 0.64），落地留 3 秒冰面（减速，横踢冰屑的弹源）
func _frostland(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_quiet(e, 0.6 * 2.0 + 0.9 + 1.5)
	e["frost_pts"] = []
	for k in 3:
		later(e, 0.6 * k, _frost_one.bind(e, k))
	return 2.2


## 12-18 §19 防重叠：第 2、3 个落点离前面的落点 < 110 就沿队长移动的横向挪开（不再跟踪），3 块冰面不叠在一起
func _frost_one(e: Dictionary, k: int) -> void:
	var p: Vector2 = g.ppos
	var pts: Array = e.get("frost_pts", [])
	var x := {"lock": k == 0}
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
	var w := w_circle(e, p, 45.0, 0.9, 0.14, "冻土" if k == 0 else "", x)
	w.cb = func(ww):
		if not e.has("ice"):
			e["ice"] = []
		e.ice.append({"pos": ww.pos, "r": 60.0, "until": g.t + 3.0})
		# 12-18 §19：冻土落地溅一圈霜粉（12 枚圆珠，角度不等距、朝队长 ±20° 不出）
		var pa: float = (g.ppos - (ww.pos as Vector2)).angle()
		var a: float = pa + deg_to_rad(20.0) + g.rng_enemy.randf_range(0.0, 0.3)
		for i in 12:
			shot(e, ww.pos, a, 100.0, 0, 0.03, _o(SNOW, {"life": 3.0}))
			a += g.rng_enemy.randf_range(deg_to_rad(20.0), deg_to_rad(29.0))


func _tick_ice(e: Dictionary, _dt: float) -> void:
	if not e.has("ice"):
		return
	e.ice = e.ice.filter(func(x): return float(x.until) > g.t)
	for x in e.ice:
		if g.ppos.distance_to(x.pos) < float(x.r):
			g.combat.slow_leader("lead_ice", 0.3, 0.7)
			break


## 横踢冰屑：身前 80°、r420 里地上的冰面被踢碎，碎冰朝外溅（冰面越多弹越密，没冰面就没弹）
func _kick(e: Dictionary, dir: Vector2, _d: float) -> float:
	var a: float = dir.angle()
	_quiet(e, 0.8 + 1.5)
	var src: Array = (e.get("ice", []) as Array).filter(func(x): return x.pos.distance_to(e.pos) < 420.0 and absf(angle_difference((x.pos - e.pos).angle(), a)) < deg_to_rad(40.0))
	w_cone(e, a, deg_to_rad(40.0), 420.0, 0.8, 0.0, "横踢冰屑", {"track": 0.2})
	later(e, 0.8, _kick_go.bind(e, a, src))
	return 1.4


func _kick_go(e: Dictionary, a: float, src: Array) -> void:
	for x in src:
		e.ice.erase(x)
		for k in 8:
			shot(e, x.pos, a + lerpf(-0.6, 0.6, k / 7.0), 260.0, 2, 0.12, _o(ICE_L, {"life": 2.5}))
	if src.is_empty():
		# 12-18 §19：身前没冰面（一幕没有冻土）就踢起一扇积雪：三排雪团，6 / 5 / 4 枚由快到慢、排间错开半格
		var p: Vector2 = e.pos + Vector2.from_angle(a) * 40.0
		for k in 6:
			shot(e, p, a + lerpf(-0.55, 0.55, float(k) / 5.0), 250.0, 1, 0.05, _o(SNOW, {"life": 2.6}))
		for k in 5:
			shot(e, p, a + lerpf(-0.44, 0.44, float(k) / 4.0), 175.0, 1, 0.05, _o(SNOW, {"life": 3.4}))
		for k in 4:
			shot(e, p, a + lerpf(-0.33, 0.33, float(k) / 3.0), 120.0, 1, 0.05, _o(SNOW, {"life": 4.0}))   # 第三排更慢


## ---- 三幕
## 树痕阵：以队长为心浮现部落图腾（三道平行刻痕 + 一道斜划，各长 560、宽 24），1.2 秒后整片一起裂开
func _totem(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = g.ppos
	var a: float = (c - e.pos).angle()
	var nrm: Vector2 = Vector2.from_angle(a).orthogonal()
	var first := true
	for k in [-1.0, 0.0, 1.0]:
		var p: Vector2 = c + nrm * 110.0 * k - Vector2.from_angle(a) * 280.0
		var w := w_line(e, a, 560.0, 12.0, 1.2, 0.14, "树痕阵" if first else "", {"lock": first})
		w.pos = p
		first = false
	var w2 := w_line(e, a + 0.9, 560.0, 12.0, 1.2, 0.14, "", {"lock": false})
	w2.pos = c - Vector2.from_angle(a + 0.9) * 280.0
	return 1.6


## 长冬：场上 8 处积雪依次冻成冰柱（r50，1.0 / 0.69），立 4 秒挡路；他狂奔撞上会撞碎、溅 4 块大冰块
func _long_winter(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = center(e)
	var rng: RandomNumberGenerator = g.rng_enemy
	var angs: Array = []
	for t in 80:   # 12-03：不再等角排一圈；随机角、两两 ≥30°，半径 160–320 各不相同
		if angs.size() >= 8:
			break
		var a: float = rng.randf() * TAU
		if angs.all(func(b): return absf(angle_difference(a, float(b))) >= deg_to_rad(30.0)):
			angs.append(a)
	for k in angs.size():
		var p: Vector2 = c + Vector2.from_angle(float(angs[k])) * rng.randf_range(160.0, 320.0)
		later(e, 0.15 * k, _pillar.bind(e, p, k == 0))
	return 2.4


func _pillar(e: Dictionary, p: Vector2, first: bool) -> void:
	var w := w_circle(e, p, 50.0, 1.0, 0.13, "长冬" if first else "", {"lock": first})
	w.cb = func(_ww): add_obst(e, p, 30.0, 4.0)


## 连息：三次寒冷脉冲由小到大（r140 / 230 / 320，间隔 0.6）
func _breaths(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var rs: Array = [[140.0, 1.6], [230.0, 2.4], [320.0, 3.3]]
	for k in 3:
		var r: float = rs[k][0]
		var du: float = rs[k][1]
		later(e, 0.6 * k, func():
			var w := w_self(e, r, du, 0.10, "连息" if k == 0 else "")
			later(e, du, func(): ring(e, e.pos, 16 + 8 * k, 170.0, 1, 0.08, gaps_at(e.pos), 0.0, {"life": 3.0}))   # 脉冲外沿溅冰屑（11-26 加密）
			w.cb = func(_ww): _cold_hit(e, r))
	e.channel = 4.6
	return 4.6


## 劈山：双手一劈，前后各刻一道长树痕（各 720、半宽 36，1.0 / 0.5）
func _split(e: Dictionary, dir: Vector2, _d: float) -> float:
	var a: float = dir.angle()
	w_line(e, a, 720.0, 36.0, 1.0, 0.18, "劈山", {"track": 0.5, "shake": 2.5})   # 结算轻震（docs/429 第 6 项 C2）
	w_line(e, a + PI, 720.0, 36.0, 1.0, 0.18, "", {"track": 0.0, "lock": false})
	e.channel = 1.0
	return 1.4


## ---- 末段
## 泯灭冲（12-03 §16.7 改：补原作【自我泯灭】「移速 ×3」）：不再画折线，起手 0.6 秒（本体 tell）后以 3 倍移速（270 px/秒）满场追队长 3 秒，
## 贴身每 0.6 秒撞一下（r = 本体 + 24，12%）；追完原地喘 1.2 秒（受伤 ×1.4，反击窗口）+ 一次 r120 寒冷脉冲 + 不完整弧冰屑。
## 画面字段 e.rush3 = {t0, t1}（rush 已被大群冲锋占用）（追击中），喘息沿用 vuln
const RUSH_SPD := 270.0
const RUSH_T := 3.0


func _sprint4(e: Dictionary, _dir: Vector2, _d: float) -> float:
	w_self(e, float(e.r) + 24.0, 0.6, 0.0, "泯灭冲")
	pose(e, 0.6)
	e["rush3"] = {"t0": g.t + 0.6, "t1": g.t + 0.6 + RUSH_T, "hit": 0.0}
	later(e, 0.6 + RUSH_T, func():
		e.erase("rush3")
		w_self(e, 120.0, 0.6, 0.08, "", {"lock": false})
		_arc_shards(e, e.pos, 180.0, 0.08, {"hold": 0.6, "life": 3.0})
		vuln(e, 1.2, 1.4)
		g.combat.start_break(e, 1.2))
	return 0.6 + RUSH_T + 1.2


func _tick_rush(e: Dictionary, dt: float) -> void:
	var ru = e.get("rush3")
	if not (ru is Dictionary) or g.t < float(ru.t0) or e.get("coma", false):
		return
	e.pos = g.combat.arena_clamp(e.pos.move_toward(g.ppos, RUSH_SPD * dt), 40.0)
	e.kb = Vector2.ZERO
	if g.t >= float(ru.hit) and e.pos.distance_to(g.ppos) < float(e.r) + 24.0:
		ru.hit = g.t + 0.6
		hit_now(e, g.ppos, 1.0, 0.12)


## 战士之誓（三幕，12-03 §16.7：召唤 + 打掉；原作关卡「萨米之熵」同场木裂战士）：他举盔一喝（0.6 秒），
## 在离队长最近的 2 个停驻点各召 1 只木裂战士（现成敌人 warrior）守点；战士活着，那个点就点不亮（s.guard）。本作拟：守点规则
func _oath_warriors(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var ss: Array = e.stops.filter(func(s): return not s.gone and not (s.get("guard") is Dictionary))
	if ss.is_empty():
		return -1.0
	ss.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(g.ppos) < (y.pos as Vector2).distance_to(g.ppos))
	pose(e, 0.6)
	e.move_name = "战士之誓"
	e.move_t = g.t
	for s in ss.slice(0, 2):
		var st: Dictionary = s
		later(e, 0.6, func():
			var ms: Array = summon(e, "warrior", 1, 0.0, st.pos)
			if not ms.is_empty():
				st["guard"] = ms[0]
				st.lit = 0.0)
	return 1.0


## 坍缩：场边 3 个坍缩点同时把队长往里吸（40 px/秒，3 秒），坍缩点本身 r60 伤人
func _collapse(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = center(e)
	var ar: float = float(D.ENEMIES[e.type].get("arena_r", 520.0))
	var pts: Array = []
	var a0: float = (g.ppos - c).angle()
	for k in 3:
		pts.append(c + Vector2.from_angle(a0 + TAU * k / 3.0 + 0.5 + g.rng_enemy.randf_range(-0.35, 0.35)) * ar * g.rng_enemy.randf_range(0.75, 0.9))   # 12-03：不再正三角
	var first := true
	for p in pts:
		w_circle(e, p, 60.0, 1.0, 0.15, "坍缩" if first else "", {"lock": first})
		first = false
	e["pull"] = {"pts": pts, "t0": g.t, "t1": g.t + 3.0}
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
		fxm.lead_draw(e)   # 墨绿剥落（docs/401 §14）
		fxm.final_draw(e)  # 冻土冰面 / 长冬冰柱 / 冬夜前沿 / 坍缩点 / 树痕之盔（docs/401 §18）
		fxm.obj_draw(e)    # 停驻点 = 要去碰的东西：金色描边 + 心跳（docs/142b §1 第 2 条，docs/401 §16）
		return
	var ai: int = act_i(e)
	for s in e.get("stops", []):
		if s.gone:
			continue
		var on: bool = g.t >= float(s.next) and (ai == 0 or float(s.lit) > g.t)
		cv.draw_circle(s.pos, 18.0, Color(1.0, 0.85, 0.4, 0.75) if on else Color(0.6, 0.7, 0.85, 0.45))
		cv.draw_arc(s.pos, STOP_R, 0.0, TAU, 24, Color(1.0, 0.85, 0.4, 0.5 if on else 0.15), 2.0)
	for x in e.get("ice", []):
		cv.draw_circle(x.pos, float(x.r), Color(0.75, 0.9, 1.0, 0.3))
	for o in e.get("obst", []):
		cv.draw_circle(o.pos, float(o.r), Color(0.8, 0.92, 1.0, 0.9))
	var wi = e.get("winter2")
	if wi is Dictionary and g.t >= float(wi.t0):
		cv.draw_arc(e.pos, float(wi.r), 0.0, TAU, 64, Color(0.85, 0.92, 1.0, 0.6), 8.0)   # 冬夜霜线（占位）：线外结霜
	var pl = e.get("pull")
	if pl is Dictionary:
		for p in pl.pts:
			cv.draw_circle(p, 40.0, Color(0.35, 0.25, 0.5, 0.6))
	if float(e.get("helm_until", 0.0)) > g.t:
		cv.draw_arc(e.pos, float(e.r) + 10.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.4, 0.9), 3.0)


## 机器人主轴：挑一个能用的停驻点，站到「停驻点在自己和木裂连线上、点后 80」的位置让他走过去；二幕起点没亮先跑过去点亮
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	if float(e.get("annihil_t", 0.0)) > g.t or act_i(e) >= 3:
		return Vector2.INF
	var ai: int = act_i(e)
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
	if ai >= 1 and float(best.lit) <= g.t + 1.0:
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


## 机器人危险区：冬夜冰雾前沿（外扩环，停驻点方向的出口除外）
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	var wi = e.get("winter2")
	if wi is Dictionary and g.t >= float(wi.t0) - 0.3:
		return q.distance_to(e.pos) > float(wi.r) - 40.0 - pad   # 冬夜：霜线以外都危险，往他身边走
	return false

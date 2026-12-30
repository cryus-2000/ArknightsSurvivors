extends RefCounted
## 平衡测试机器人（docs/29）：四档玩家画像（走位 + 选卡）。局内指标采集在 run/telemetry.gd（docs/40，玩家局共用）。
## 只在 `--balance` 下由 game.gd 创建；`--bot=afk|bad|normal|expert` 选档，缺省 normal（= 原有机器人，便于和旧基线对比）。
##
##   afk     挂机：原地不动，只靠干员自动攻击；选卡随机。            → 下限：什么都不做能活多久
##   bad     手残：随机乱走，看到危险只有 30% 概率、延迟 0.4 秒才躲；选卡随机。
##   normal  普通：躲预警 / 溟痕 / 弹幕、保持距离、捡东西（原 _bot_move）；选卡按 balance.json bot 权重。
##   expert  高手：每帧对 16 个方向打分找空地、持续绕圈风筝、提前躲预警；选卡按编队缺口与局势打分。
##   master  熟练真人（2026-09-29，校准新难度用）：在 expert 上加敌人 / 弹幕外推预判、冲刺无敌躲招（含必须冲刺的解读冲击）、
##           防包围（找最大缺口）、按编队射程拉开输出、Boss 环形弹幕钻缺口；选卡认流派凑套、按藏品强度档、受伤优先回复，商店同规则。
##   human   像用户本人（2026-11-07，docs/308，判难度用）：master 走位 + 分心窗口（这段时间不看预警 / 弹幕）、新预警反应延迟、
##           冲刺当走路用、终结技满了晚放、少用指点、Boss 贴得更近、偶尔停步；选卡同 master 再偏机动卡。旋钮在 balance.json bot/human，--ht_<名>=<值> 覆盖。
##   walk    录像用（11-08 博士帧条验收）：按局内时间走走停停——站 2 秒、跑 2.5 秒、站 1.5 秒、反向跑 2 秒，循环；选卡同 afk。
##
## 所有随机都走自己的 RandomNumberGenerator（按 --seed 派生），不碰全局随机流，同 seed 可复现性不变差。

const PROFILES := ["afk", "bad", "normal", "expert", "master", "circle", "human", "walk"]

var g                           # game.gd
var profile := "normal"
var rng := RandomNumberGenerator.new()

# ---- bad：随机走位状态
var wander_dir := Vector2.ZERO
var wander_t := 0.0
var dodge_t := 0.0              # >0：正在躲（延迟后才开始）
var dodge_delay := 0.0
var react_t := 0.0

# ---- expert：动量（让它绕圈而不是原地抖）
var last_dir := Vector2.RIGHT
# 引航灯标「靠近后站定」（协调人 9/30：只把灯标当目标方向时，安全打分和绕圈惯性会把机器人带出 70 的光圈，点燃率只有 17%）：
# 150 内有未点燃的灯标时记下位置，目标权重 2 → 6；进到 55 内、脚下不危险就停下，直到点燃
var beacon_hold := Vector2.INF
var b_dbg: bool = Cfg.dev_args().has("--bdbg")   # 灯标诊断（仅测试）：每 60 秒一行 BDBG 帧占比；每次离开光圈一行 BDBG leave（原因 / 圈内秒数 / 进度）
var b_stat := {"hold": 0, "in55": 0, "stand": 0, "danger": 0, "frames": 0, "next": 60.0}
# 进出光圈事件：在未点燃灯标 70 内算「在圈里」，离开时按上一帧状态记原因——danger 脚下危险 / switch 目标换了 / pushed 其余（冲刺、击退、围猎夹回等）
var bd := {"in": false, "pos": Vector2.INF, "t0": 0.0, "last_t": 0.0, "last_danger": false, "last_hold": Vector2.INF, "maxp": 0.0}
var beacon_w := 2.0               # 灯标加权：150 内 6，150 到 bot/beacon_seek_r（缺省 300）之间 4
var keep := 100.0               # 与敌人保持的距离：近战编队要贴近些让干员打得到
const MELEE := ["近卫", "重装", "先锋", "特种"]

# 整局指标（受击 / 低血 / 死因 / 曲线……）2026-09-26 挪到 run/telemetry.gd，所有对局共用

# ---- 流派专精（--lane=<docs/197 分类键>，如 melee / summon / class，docs/35 流派平衡）：藏品三选一与商店优先拿该流派，测「认准一条流派」的体验；
# 该流派拿了几件由 tools/balance_run.py 从记录的 relic_take 推算
var lane := ""
const RARITY_RANK := {"升华": 4, "核心": 3, "稀有": 2, "基础": 1}


## 冲刺请求：批跑走 autotest；无敌包自动模式（run/auto_play.gd，发行包没有 autotest）走 auto_play
func _dash() -> void:
	if g.autotest_sys != null:
		g.autotest_sys.want_dash = true
	elif g.get("auto_play") != null:
		g.auto_play.want_dash = true


func _init(game, p: String, seed_v: int) -> void:
	g = game
	profile = p if p in PROFILES else "normal"
	rng.seed = hash("bot:%s:%d" % [profile, seed_v])
	for a in Cfg.dev_args():
		if a.begins_with("--lane="):
			lane = a.substr(7)
		elif a.begins_with("--mt_") and a.contains("="):
			var kv: PackedStringArray = a.substr(5).split("=")
			if m_tune.has(kv[0]):
				m_tune[kv[0]] = float(kv[1])
	if profile == "human":
		_human_init()


# =====================================================================
# 移动
# =====================================================================
func move(dt: float) -> Vector2:
	if profile == "human" and g.get("squad") != null:
		h_point_t -= dt
		if h_point_t <= 0.0:
			h_point_t = h_tune.point_every   # 真人很少用指点（11-07 真人 sorties 均 1.6 次 / 局，master 17 次）：每 point_every 秒才看一次
			g.squad.bot_point(999.0)
	elif profile != "afk" and g.get("squad") != null:
		g.squad.bot_point(dt)   # 指点：Boss 在场集火、被包围时肃清最密的一块（10-30，command/bot_point）
	if profile in ["normal", "expert", "master", "human"]:
		var dd: Vector2 = g.duck.bot_dash(g.ppos) if g.duck != null else Vector2.ZERO
		if dd != Vector2.ZERO:
			_dash()   # 鸭爵跑得比走路快：冲刺好了就朝它冲（docs/216 §11.3）
			return dd
	match profile:
		"afk":
			return Vector2.ZERO
		"walk":
			var ph: float = fmod(float(g.t), 8.0)
			if ph < 2.0 or (ph >= 4.5 and ph < 6.0):
				return Vector2.ZERO
			return Vector2(1.0, 0.25) if ph < 4.5 else Vector2(-1.0, -0.25)
		"bad":
			return _move_bad(dt)
		"expert":
			return _move_expert()
		"master":
			return _move_master(dt)
		"circle":
			return _move_circle(dt)
		"human":
			return _move_human(dt)
	return g.autotest_sys.bot_move()


## 绕圈（仅测试，10-28 用户实玩「一直在骑士旁边转圈，他放不出攻击」）：不躲，贴着最近的 Boss 按 circle_gap（缺省 50）绕圈；
## 每 0.5 秒打一行 CIRCLE（距离 / 硬直 / 连段 / 本帧的有伤预警）
var circle_log := 0.0
func _move_circle(dt: float) -> Vector2:
	var e = null
	for b in g.bosses:
		if not b.dead:
			e = b
	if e == null:
		return g.autotest_sys.bot_move()
	var d: Vector2 = g.ppos - e.pos
	var gap: float = d.length() - float(e.r)
	circle_log -= dt
	if circle_log <= 0.0:
		circle_log = 0.5
		var ws: Array = []
		for w in g.warns:
			if is_same(w.owner, e) and not w.done:
				ws.append("%s%s" % [str(w.get("name", "")), "" if float(w.get("dmg", 0.0)) > 0.0 else "(0)"])
		print("CIRCLE t=%.1f gap=%.0f wind=%.2f brk=%.2f stun=%.2f combo=%s q=%s kb_self=%s hz=%d warns=%s hp=%.0f" % [g.t, gap, float(e.get("wind", 0.0)),
			float(e.get("break_t", 0.0)), float(e.stun), str(e.get("knight_combo_active", false)), str(e.get("knight_combo_queue", [])),
			str(e.get("kb_self", false)), g.bai.finals.hazards.filter(func(h): return is_same(h.owner, e)).size(), str(ws), float(g.hp)])
	var tang := Vector2(-d.y, d.x).normalized()
	return (tang + d.normalized() * clampf((g.Bal.v("bot/circle_gap", 50.0) - gap) / 40.0, -1.0, 1.0)).normalized()


## 手残：随机方向走 0.8–2.2 秒再换；每 0.5 秒检查一次危险，30% 概率在 0.4 秒后躲 0.5 秒（用普通机器人的躲法）
func _move_bad(dt: float) -> Vector2:
	wander_t -= dt
	if wander_t <= 0.0:
		wander_t = rng.randf_range(0.8, 2.2)
		wander_dir = Vector2.ZERO if rng.randf() < 0.25 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.5, 1.0)
	react_t -= dt
	if react_t <= 0.0 and dodge_t <= 0.0 and dodge_delay <= 0.0:
		react_t = 0.5
		if _in_danger(g.ppos, 30.0) and rng.randf() < 0.3:
			dodge_delay = 0.4
	if dodge_delay > 0.0:
		dodge_delay -= dt
		if dodge_delay <= 0.0:
			dodge_t = 0.5
	if dodge_t > 0.0:
		dodge_t -= dt
		return g.autotest_sys.bot_move()
	# 缩圈外会被烧死：手残玩家也知道往圈里走，但慢半拍
	for m in g.mechs:
		var rd: Vector2 = m.bot_return_dir(g.ppos, 40.0)   # 主题机制（docs/364 §6）：黑潮缩圈
		if rd != Vector2.ZERO:
			return rd
	return wander_dir


## 高手：16 个方向 × 两个步长打分，挑最安全又有收益的方向；弹幕按 0.15/0.3/0.45 秒后的位置预判；
## 带动量，自然形成绕圈风筝；附近危险时降低捡东西 / 贴 Boss 的欲望
func _move_expert() -> Vector2:
	var p: Vector2 = g.ppos
	var near: Array = []
	for j in g.enemies_sys.query(p, 380.0):
		var e: Dictionary = g.enemies[j]
		if e.dead or e.get("chest", false) or float(e.get("dmg", 1.0)) <= 0.0:
			continue
		near.append(e)
	_prep_near(near)
	var bullets: Array = []
	for bl in g.ebullets:
		if bl.life > 0.0 and bl.pos.distance_to(p) < 320.0:
			bullets.append(bl)
	var melee := 0
	for o in g.squad.ops:
		if MELEE.has(o.def.get("class", "")):
			melee += 1
	keep = lerpf(100.0, 50.0, float(melee) / maxf(1.0, g.squad.size()))
	var goal := _expert_goal(p, near)
	var spd: float = g.speed
	var here := _score_point(p, near) + _bullet_risk(p, Vector2.ZERO, 0.0, bullets)
	var best_dir := Vector2.ZERO
	var best := here - (0.8 if here > -1.0 else 0.0)   # 安全时也保持移动；危险时静止不额外扣分
	for k in 16:
		var d := Vector2.from_angle(TAU * k / 16.0)
		var s1 := _score_point(p + d * 70.0, near)
		var s := 0.55 * s1 + 0.45 * _score_point(p + d * 150.0, near) + _bullet_risk(p, d, spd, bullets)
		if goal != Vector2.ZERO:
			s += (beacon_w if beacon_hold != Vector2.INF else 2.0) * d.dot(goal) * (1.0 if s1 > -1.5 else 0.35)
		s += 0.6 * d.dot(last_dir)
		if s > best:
			best = s
			best_dir = d
	if b_dbg:
		_bdbg(p, here)
	if beacon_hold != Vector2.INF and p.distance_to(beacon_hold) < 55.0 and _stand_ok(p, bullets):
		return Vector2.ZERO   # 站在灯标光圈里等点燃（只躲预警 / 弹幕 / 溟痕，普通怪贴近照站）
	# bot/beacon_walk_r（缺省 120）内直接走进光圈（诊断：机器人有 9% 的帧在追灯标，却只有 0.8% 的帧到过 55 内——被怪群的安全分挡在外面）；
	# 走的方向上没有预警 / 弹幕 / 溟痕、血量 ≥40% 才走，否则照常按打分躲
	if beacon_hold != Vector2.INF and p.distance_to(beacon_hold) < g.Bal.v("bot/beacon_walk_r", 120.0):
		var bdir: Vector2 = (beacon_hold - p).normalized()
		if _stand_ok(p + bdir * 40.0, bullets):
			last_dir = bdir
			return bdir
	if best_dir != Vector2.ZERO:
		last_dir = best_dir
	return best_dir


## 沿 d 方向走 0.15 / 0.3 / 0.45 秒后，会不会和弹幕重叠
func _bullet_risk(p: Vector2, d: Vector2, spd: float, bullets: Array) -> float:
	var s := 0.0
	for bl in bullets:
		for tau in [0.15, 0.3, 0.45]:
			var q: Vector2 = p + d * spd * tau
			var b: Vector2 = bl.pos + bl.vel * tau
			if q.distance_to(b) < float(bl.get("r", 6.0)) + 20.0:
				s -= 9.0
				break
	return s


## 每步把附近敌人的打分参数先算好（位置、半径、权重、速度余量、远程射程），33 个候选点共用，
## 不再每个点都去字典里取一遍（机器人原来占一局耗时的四分之一；算式与原来逐项相同，行为不变）
var _np := PackedVector2Array()
var _nr := PackedFloat64Array()
var _nw := PackedFloat64Array()
var _nf := PackedFloat64Array()
var _nrg := PackedFloat64Array()   # 远程怪（非 Boss）的「射程 + 10」；不是远程为 -1


func _prep_near(near: Array) -> void:
	var n := near.size()
	_np.resize(n)
	_nr.resize(n)
	_nw.resize(n)
	_nf.resize(n)
	_nrg.resize(n)
	for i in n:
		var e: Dictionary = near[i]
		_np[i] = e.pos
		_nr[i] = float(e.r)
		_nw[i] = 3.0 if (e.elite or e.boss) else 1.0
		_nf[i] = 1.0 + clampf((float(e.get("spd", 50.0)) - 50.0) / 60.0, 0.0, 1.0)   # 快的怪要留更大余量
		_nrg[i] = float(e.get("range", 200.0)) + 10.0 if (e.get("ai", "") == "ranged" and not e.boss) else -1.0


## 一个位置的安全分（越高越安全）：敌人距离、预警、溟痕、弹幕、缩圈。敌人部分读 _prep_near 的缓存
func _score_point(q: Vector2, _near: Array) -> float:
	var s := 0.0
	for i in _np.size():
		var dd: float = q.distance_to(_np[i]) - _nr[i]
		var w: float = _nw[i]
		# 远程怪：待在射程外沿
		if _nrg[i] >= 0.0 and dd < _nrg[i]:
			s -= 0.6
		var fast: float = _nf[i]
		if dd < 30.0 * fast:
			s -= 12.0 * w
		elif dd < keep * fast:
			s -= (keep * fast - dd) / (keep * fast) * 3.0 * w
		elif dd < 220.0:
			s -= (220.0 - dd) / 220.0 * 0.35 * w
	for wv in g.warns:
		if wv.done or (h_on and not _h_sees(wv)):
			continue
		if _in_warn(wv, q, 36.0):
			s -= 25.0
	if _boss_hazard(q, 36.0):
		s -= 25.0
	for m in g.mires:
		if g.combat.ground_d(q, m.pos) < float(m.r) + 26.0:
			s -= 18.0
	for m in g.mechs:
		s = m.bot_score(q, s)   # 主题机制（docs/364 §6）：黑潮缩圈的圈边扣分
	return s


## 高手的目标方向：灯火低先找灯油，其次宝箱 / 商人 / 经验；满血时贴近 Boss 让干员输出（但不贴身）
func _expert_goal(p: Vector2, near: Array) -> Vector2:
	var best_v := Vector2.ZERO
	var best_w := 999999.0
	for gm in g.gems:
		var d: float = gm.pos.distance_to(p)
		if d > 420.0:
			continue
		var w := d
		if gm.kind == "oil":
			w *= 0.25 if g.lamp < 60.0 else 0.8
		elif gm.kind == "pack":
			# 应急补给：机器人残血（< crate/bot_below × 最大生命）才去捡，满血不绕路（docs/133 §6）
			if g.hp > g.max_hp * g.Bal.v("crate/bot_below", 0.85):
				continue
			w *= 0.4
		elif gm.kind == "chest" or gm.kind == "heal":
			w *= 0.4
		if w < best_w:
			best_w = w
			best_v = (gm.pos - p).normalized()
	var dk: Vector2 = g.duck.chase_dir(p) if g.duck != null else Vector2.ZERO
	if dk != Vector2.ZERO:
		beacon_hold = Vector2.INF
		return dk   # 鸭爵（docs/216 §11）：追得到就优先追（掉藏品），排在补给箱 / 灯标 / 商人之前
	for e in g.enemies:
		if e.get("chest", false) and not e.dead and e.pos.distance_to(p) < 450.0:
			return (e.pos - p).normalized()
	beacon_hold = Vector2.INF
	beacon_w = 2.0
	for m in g.mechs:
		var mg: Vector2 = m.bot_goal(self, p)   # 主题机制（docs/364 §6）：引航灯标（可写 beacon_hold / beacon_w）
		if mg != Vector2.INF:
			return mg
	var ax: Vector2 = _boss_axis(p)
	if ax != Vector2.INF:
		return ax
	if not g.merchant.is_empty() and g.merchant.pos.distance_to(p) < 600.0 and not g.merchant.near and not (g.auto_play != null and g.merchant.get("auto_done", false)):   # 无敌包自动模式：这个商人逛过就不再回去（11-11 用户：没钱也反复进商店）；平衡 / 批跑 auto_play 为 null 不变
		return (g.merchant.pos - p).normalized()
	# 不死的自动试玩（--god）：血少也照样贴上去，而且贴到近战够得着的地方。不然不死又回不满血，一直在远处打不到、拖到超时（12-30 萨米的意志那局）
	var god: bool = Cfg.test_god()
	if god or g.hp > g.max_hp * 0.55:
		for bb in g.bosses:
			if not bb.dead and not bb.get("invuln", false):
				var bd: float = bb.pos.distance_to(p)
				if bd > (150.0 if god else 320.0):
					return (bb.pos - p).normalized() * (1.0 if god else 0.6)
				elif bd < (90.0 if god else 200.0):
					return (p - bb.pos).normalized() * 0.8
				break
	if best_v == Vector2.ZERO and not near.is_empty() and g.hp > g.max_hp * 0.5:
		# 附近没东西捡：朝稀疏一侧的敌人靠一点，保持干员有目标
		var c := Vector2.ZERO
		for e in near:
			c += e.pos
		c /= near.size()
		if c.distance_to(p) > keep + 80.0:
			best_v = (c - p).normalized() * (0.4 if keep > 80.0 else 0.8)
	return best_v


func _in_warn(w: Dictionary, q: Vector2, pad: float) -> bool:
	match w.shape:
		"circle":
			return q.distance_to(w.pos) < float(w.r) + pad
		"line":
			var b: Vector2 = w.pos + Vector2.from_angle(w.ang) * float(w.len)
			return Geometry2D.get_closest_point_to_segment(q, w.pos, b).distance_to(q) < float(w.wid) + pad
		"cone":
			var dv: Vector2 = q - w.pos
			if dv.length() > float(w.r) + pad:
				return false
			return absf(angle_difference(dv.angle(), float(w.ang))) < float(w.get("half", 0.8)) + 0.15
	return g.combat.ground_d(q, w.pos) < float(w.get("r", 60.0)) + pad   # 与游戏判定共用地面椭圆（§1.9）


func _in_danger(q: Vector2, pad: float) -> bool:
	for wv in g.warns:
		if not wv.done and _in_warn(wv, q, pad):
			return true
	if _boss_hazard(q, pad):
		return true
	for m in g.mires:
		if g.combat.ground_d(q, m.pos) < float(m.r) + pad:
			return true
	for j in g.enemies_sys.query(q, 60.0):
		var e: Dictionary = g.enemies[j]
		if not e.dead and not e.get("chest", false) and q.distance_to(e.pos) < float(e.r) + 30.0:
			return true
	for bl in g.ebullets:
		if bl.life > 0.0 and bl.pos.distance_to(q) < 80.0:
			return true
	return false


# =====================================================================
# 选卡
# =====================================================================
## 返回 -1 表示交给 game.gd 原有的加权选卡（normal）
func pick(choices: Array) -> int:
	if choices.is_empty():
		return 0
	if lane != "":
		var li := _lane_best(choices)
		if li >= 0:
			return li
	match profile:
		"afk", "bad", "walk":
			return rng.randi() % choices.size()
		"expert":
			return _pick_expert(choices)
		"master", "human":
			return _pick_expert(choices, true)
	return -1


## 流派专精：候选里属于该流派的藏品，取稀有度最高的一张（同稀有度取靠前的，确定性）；没有则返回 -1（交给原有选法）
func _lane_best(items: Array, ingots := -1) -> int:
	var best := -1
	var best_r := -1
	for i in items.size():
		var c: Dictionary = items[i]
		if c.get("kind", "") != "relic" or c.get("sold", false):
			continue
		if ingots >= 0 and not g.shop_sys.can_buy(c):
			continue
		var r: Dictionary = g.RL.get(c.get("id", ""), {})
		if str(r.get("lane", "")) != lane:
			continue
		var rk: int = RARITY_RANK.get(r.get("rarity", ""), 0)
		if rk > best_r:
			best_r = rk
			best = i
	return best


## 商店：流派专精时先买买得起的该流派藏品；返回 -1 交给原有买法（从上往下买第一件买得起的）
func shop_pick() -> int:
	for i in g.shop_items.size():
		if g.shop_items[i].get("line", false) and g.endg.bot_wants_line() and g.shop_sys.can_buy(g.shop_items[i]):
			return i   # 走结局四的机器人先买视界邀约（docs/410 §5）
	if lane == "" and profile in ["master", "human"]:
		return _shop_master()
	if lane == "":
		return -1
	return _lane_best(g.shop_items, g.ingots)


## 高手选卡：精英化 > 补齐编队（缺治疗 / 保护优先）> 技能 / 成长 > 全队被动（按局势）> 藏品稀有度
func _pick_expert(choices: Array, master := false) -> int:
	var classes: Array = g.squad.ops.map(func(o): return o.def.get("class", "") if "def" in o else "")
	var has_sustain := classes.has("医疗") or classes.has("重装")
	var hurting: bool = g.hp < g.max_hp * 0.6 or g.telemetry.low_hp_s > 20.0
	if master:
		m_lane = g.guide.main_lane()
	var best := 0
	var best_s := -999.0
	for i in choices.size():
		var c: Dictionary = choices[i]
		var s := 1.0
		match c.get("kind", ""):
			"prog":
				s = 12.0 if int(c.get("elite", 0)) > 0 else 7.0
				if c.get("op", "") == g.ch.id:
					s += 0.5
			"skill":
				s = 6.5
			"recruit":
				s = 10.0 if g.squad.size() < 3 else 4.0
				var cls: String = c.get("cls", "")
				if not has_sustain and (cls == "医疗" or cls == "重装"):
					s += 3.0
				elif classes.has(cls):
					s -= 1.5
				var tier: String = g.Bal.sec("operators").get(c.get("id", ""), {}).get("tier", "A")
				s += {"S+": 1.0, "S": 0.6, "A+": 0.3}.get(tier, 0.0)
			"growth":
				var id: String = c.get("id", "")
				var early := {"squad_atk": 6.0, "sp": 5.8, "squad_aspd": 5.2, "squad_crit": 4.5, "squad_range": 3.5,
					"hp": 4.0, "regen": 3.5, "armor": 4.0, "dodge": 3.8, "wick": 3.0, "speed": 3.0, "pickup": 2.5,
					"lane_melee": 4.5, "lane_multi": 5.0, "lane_summon": 4.5, "lane_control": 4.5, "lane_weak": 4.5, "lane_shield": 4.0,
					"dash_cd": 3.2, "dash_charge": 3.4, "dash_dist": 2.4, "pierce": 3.6}
				s = float(early.get(id, 3.0))
				if id.begins_with("dash_") and not master:
					s -= 1.5   # 冲刺卡（docs/83）：熟练机器人会主动冲刺躲招，高手机器人只在出圈时冲，价值低
				if hurting and id in ["hp", "regen", "armor", "dodge", "wick"]:
					s += 2.5
				if master and g.hp < g.max_hp * 0.4 and id in ["hp", "regen"]:
					s += 3.0   # 熟练玩家：残血先拿回复
				if g.lamp < 40.0 and id == "wick":
					s += 2.0
				if h_on and (id.begins_with("dash_") or id == "speed"):
					s += h_tune.mob_pick   # 真人偏机动卡（10-29 起 20 局：冲刺 / 移速卡 1.25 张 / 局，expert 0.09）
			"weapon":
				s = 2.0 if has_sustain else 5.0
			"filler":
				s = 0.3
			"relic":
				var r: Dictionary = g.RL.get(c.get("id", ""), {})
				s = {"升华": 6.0, "核心": 5.0, "稀有": 4.0, "基础": 3.0, "遭诅古物": 0.5}.get(r.get("rarity", "基础"), 3.0)
				if g.t < 420.0 and str(r.get("lane", "")) == "shield":
					s += 1.0
				if master:
					s += _master_relic_bonus(r, hurting)
			_:
				s = 1.0
		s += rng.randf() * 0.2
		if s > best_s:
			best_s = s
			best = i
	return best


# =====================================================================
# master：熟练真人（2026-09-29，用来校准新难度）
# =====================================================================
const M_DIRS := 24
var m_lane := ""                 # 当前认定的藏品流派
var m_zone_out := -1.0
var m_bins := PackedInt32Array()
var m_dbg: bool = Cfg.dev_args().has("--mdbg")   # 每 10 秒打印一行 MDBG：缺口 / 围猎占比、附近掉落物、冲刺次数
## 调参旋钮（仅测试）：--mt_<名>=<值> 覆盖，例如 --mt_keep=110
var m_tune := {"keep": 100.0, "keep_melee": 50.0, "gem": 0.35, "gem_cap": 5.0, "gem_r": 80.0, "pred": 0.1, "boss_lo": 170.0, "boss_hi": 260.0, "boss_hp": 0.35}
var m_stat := {"frames": 0, "gap": 0, "gems": 0, "dash": 0, "next": 10.0}


## 走位：24 方向 × 3 步长打分（近战怪按速度外推 0.25 秒、弹幕外推到 0.6 秒）；被围时往最大缺口走；
## 躲不开时用冲刺无敌（0.18 秒冲刺 + 0.05 秒余量）：预警快结算、弹幕马上命中、贴身精英 / Boss、出圈都会冲
func _move_master(_dt: float) -> Vector2:
	var p: Vector2 = g.ppos
	var near: Array = []
	for j in g.enemies_sys.query(p, 400.0):
		var e: Dictionary = g.enemies[j]
		if e.dead or e.get("chest", false) or float(e.get("dmg", 1.0)) <= 0.0:
			continue
		near.append(e)
	_prep_near(near)
	for i in near.size():
		var e2: Dictionary = near[i]
		var ai: String = str(e2.get("ai", ""))
		if ai != "ranged" and ai != "static":
			var to: Vector2 = p - e2.pos
			var l := to.length()
			if l > 1.0:
				_np[i] = e2.pos + to / l * minf(l * 0.5, float(e2.get("spd", 50.0)) * m_tune.pred)
	var bullets: Array = []
	for bl in g.ebullets:
		if bl.life > 0.0 and bl.pos.distance_to(p) < 380.0:
			bullets.append(bl)
	var melee := 0
	for o in g.squad.ops:
		if MELEE.has(o.def.get("class", "")):
			melee += 1
	keep = lerpf(m_tune.keep, m_tune.keep_melee, float(melee) / maxf(1.0, g.squad.size()))
	var goal := _expert_goal(p, near)
	var bg := _master_boss_goal(p)
	if bg != Vector2.INF:
		goal = bg
		beacon_hold = Vector2.INF   # 目标换成 Boss 站位，灯标不再加权
	var gap_dir := Vector2.ZERO if (h_on and h_tune.gap <= 0.0) else _master_gap(p, near)   # human：真人不会找最大缺口突围
	if gap_dir != Vector2.ZERO:
		goal = gap_dir if goal == Vector2.ZERO else (goal * 0.4 + gap_dir).normalized()
		beacon_hold = Vector2.INF
	var dk: Vector2 = g.duck.chase_dir(p) if g.duck != null else Vector2.ZERO
	if dk != Vector2.ZERO:
		goal = dk   # 鸭爵（docs/216 §11）：追得到就优先追，压过 Boss 站位与找空隙（同高手 _expert_goal）
		beacon_hold = Vector2.INF
	# 经验 / 灯油 / 回复：候选点附近的掉落物加分（真人会顺路吸经验，不会只追最近的一颗）
	var gems := PackedVector2Array()
	for gm in g.gems:
		if gm.pos.distance_to(p) < 330.0:
			gems.append(gm.pos)
	var spd: float = g.speed
	var rings: Array = []
	for w in g.warns:
		if not w.done and str(w.get("act", "")) in ["pattern_ring", "pattern_fan"]:
			rings.append(w)
	var here := _score_point(p, near) + _master_bullets(p, Vector2.ZERO, 0.0, bullets) + _master_pattern(p, rings)
	var best_dir := Vector2.ZERO
	var best := here - (0.8 if here > -1.0 else 0.0)
	for k in M_DIRS:
		var d := Vector2.from_angle(TAU * k / M_DIRS)
		var s1 := _score_point(p + d * 60.0, near)
		var s := 0.45 * s1 + 0.35 * _score_point(p + d * 130.0, near) + 0.2 * _score_point(p + d * 200.0, near)
		s += _master_bullets(p, d, spd, bullets) + _master_pattern(p + d * 90.0, rings)
		if s1 > -1.5 and not gems.is_empty():
			var q := p + d * 100.0
			var nq := 0
			for gp in gems:
				if gp.distance_to(q) < m_tune.gem_r:
					nq += 1
			s += m_tune.gem * minf(float(nq), m_tune.gem_cap)
		if goal != Vector2.ZERO:
			s += (beacon_w if beacon_hold != Vector2.INF else 2.0) * d.dot(goal) * (1.0 if s1 > -1.5 else 0.35)
		s += 0.6 * d.dot(last_dir)
		if s > best:
			best = s
			best_dir = d
	if b_dbg:
		_bdbg(p, here)
	if beacon_hold != Vector2.INF and p.distance_to(beacon_hold) < g.Bal.v("bot/beacon_walk_r", 120.0) and p.distance_to(beacon_hold) >= 55.0:
		var bdir2: Vector2 = (beacon_hold - p).normalized()
		if _stand_ok(p + bdir2 * 40.0, bullets):
			best_dir = bdir2   # 120 内直接走进光圈（同高手）
	if beacon_hold != Vector2.INF and p.distance_to(beacon_hold) < 55.0 and _stand_ok(p, bullets):
		best_dir = Vector2.ZERO   # 站在灯标光圈里等点燃（脚下危险时照常躲；冲刺判定照常）
	if best_dir != Vector2.ZERO:
		last_dir = best_dir
	if m_dbg:
		m_stat.frames += 1
		m_stat.gap += int(gap_dir != Vector2.ZERO)
		m_stat.gems += gems.size()
		if g.t >= m_stat.next:
			m_stat.next += 10.0
			print("MDBG t=%d lv=%d hp=%d gap=%.2f gems_near=%.0f dash=%d near=%d" % [g.t, g.level, g.hp, float(m_stat.gap) / m_stat.frames, float(m_stat.gems) / m_stat.frames, m_stat.dash, near.size()])
			m_stat.frames = 0; m_stat.gap = 0; m_stat.gems = 0; m_stat.dash = 0
	if g.dash_ready() and g.dash_t <= 0.0:
		var dd := _master_dash_dir(p, best_dir, spd, bullets, near, gap_dir)
		if dd != Vector2.ZERO:
			_dash()
			if m_dbg:
				m_stat.dash += 1
			return dd
	return best_dir


## 弹幕：沿 d 走 0.1–0.6 秒后会不会和弹幕重叠；越早撞上扣得越多
func _master_bullets(p: Vector2, d: Vector2, spd: float, bullets: Array) -> float:
	if h_on and h_blind > 0.0:
		return 0.0   # human 分心窗口：不看弹幕
	var s := 0.0
	for bl in bullets:
		var r: float = float(bl.get("r", 6.0)) + 18.0
		for tau in [0.1, 0.2, 0.3, 0.45, 0.6]:
			if (p + d * spd * tau).distance_to(bl.pos + bl.vel * tau) < r:
				s -= 11.0 - tau * 8.0
				break
	return s * (h_tune.bullet_w if h_on else 1.0)


## Boss 环形弹幕：站到留缺口的方向；扇形弹幕：离开扇面（子弹飞得比预警画出的 140 像素远）
func _master_pattern(q: Vector2, rings: Array) -> float:
	var s := 0.0
	for w in rings:
		if h_on and not _h_sees(w):
			continue
		var dv: Vector2 = q - w.pos
		if dv.length() < 40.0:
			continue
		if w.act == "pattern_ring":
			if absf(angle_difference(dv.angle(), float(w.gap_ang))) < float(w.gap_half) * 0.8:
				s += 5.0
		elif dv.length() < 700.0 and absf(angle_difference(dv.angle(), float(w.ang))) < float(w.half) + 0.12:
			s -= 6.0
	return s


## 被围：190 像素内敌人按 16 个方位统计，占满 11 格以上就返回最长空缺的中间方向（没有空缺时返回敌人最少的方位）
func _master_gap(p: Vector2, near: Array) -> Vector2:
	m_bins.resize(16)
	m_bins.fill(0)
	for i in near.size():
		var dv: Vector2 = _np[i] - p
		if dv.length() - _nr[i] > 190.0:
			continue
		m_bins[posmod(floori(dv.angle() / TAU * 16.0), 16)] += 1
	var tight := false
	for i in near.size():
		if _np[i].distance_to(p) - _nr[i] < 70.0:
			tight = true
			break
	if not tight:
		return Vector2.ZERO
	var covered := 0
	for b in m_bins:
		if b > 0:
			covered += 1
	if covered < 11:
		return Vector2.ZERO
	var best_len := 0
	var best_mid := -1.0
	for st in 16:
		if m_bins[st] != 0 or m_bins[posmod(st - 1, 16)] == 0:
			continue
		var ln := 0
		while ln < 16 and m_bins[posmod(st + ln, 16)] == 0:
			ln += 1
		if ln > best_len:
			best_len = ln
			best_mid = st + ln * 0.5
	if best_mid < 0.0:
		var lo := 0
		for k in 16:
			if m_bins[k] < m_bins[lo]:
				lo = k
		best_mid = lo + 0.5
	return Vector2.from_angle(best_mid / 16.0 * TAU)


## 该不该冲刺：返回冲刺方向，零向量 = 不冲。落点在溟痕里、或往圈外更远处就不冲
func _master_dash_dir(p: Vector2, best_dir: Vector2, spd: float, bullets: Array, near: Array, gap_dir: Vector2) -> Vector2:
	var dir := best_dir if best_dir != Vector2.ZERO else (gap_dir if gap_dir != Vector2.ZERO else last_dir)
	var need := false
	# ① 预警 0.2 秒内结算且走不出去（必须冲刺的解读冲击也在这里）
	for w in g.warns:
		if w.done or (h_on and not _h_sees(w)):
			continue
		var rem: float = float(w.dur) - float(w.t)
		if rem > 0.2 or not _in_warn(w, p, 12.0):
			continue
		if w.get("must_dash", false) or _in_warn(w, p + best_dir * spd * rem, 12.0):
			need = true
			break
	# ② 弹幕 0.12 秒内命中，沿选定方向走也躲不开
	if not need and not (h_on and h_blind > 0.0):
		for bl in bullets:
			var r: float = float(bl.get("r", 6.0)) + 14.0
			for tau in [0.04, 0.08, 0.12]:
				if (p + best_dir * spd * tau).distance_to(bl.pos + bl.vel * tau) < r:
					need = true
					break
			if need:
				break
	# ③ 精英 / Boss 贴身，或被围住且已有敌人贴身（朝缺口冲）
	if not need:
		for i in near.size():
			var gap: float = p.distance_to(near[i].pos) - _nr[i]
			if gap < 16.0 and (_nw[i] > 1.0 or gap_dir != Vector2.ZERO):
				need = true
				if gap_dir != Vector2.ZERO:
					dir = gap_dir
				break
	# ④ 出圈 0.3 秒以上：朝圈心冲
	var odir := Vector2.ZERO
	for m in g.mechs:
		if odir == Vector2.ZERO:
			odir = m.bot_outside_dir(p)   # 主题机制（docs/364 §6）：黑潮缩圈
	if odir != Vector2.ZERO:
		if m_zone_out < 0.0:
			m_zone_out = g.t
		elif g.t - m_zone_out > 0.3:
			need = true
			dir = odir
	else:
		m_zone_out = -1.0
	if not need or dir == Vector2.ZERO:
		return Vector2.ZERO
	var land: Vector2 = p + dir.normalized() * g.dash_dist()   # 冲刺距离（balance.json dash/dist × 机动卡）
	for m in g.mires:
		if g.combat.ground_d(land, m.pos) < float(m.r):
			return Vector2.ZERO
	for m in g.mechs:
		if m.bot_land_bad(land, p):   # 主题机制（docs/364 §6）：黑潮缩圈（落点在圈外且更远）
			return Vector2.ZERO
	return dir.normalized()


## 藏品加分：强度档（A +1.5 / C −0.5 / D −1）、认定流派 +2、受伤时生存类 +1.5
func _master_relic_bonus(r: Dictionary, hurting: bool) -> float:
	var s: float = {"A": 1.5, "B": 0.0, "C": -0.5, "D": -1.0}.get(r.get("tier", "B"), 0.0)
	if str(r.get("lane", "")) == m_lane:
		s += 2.0
	if hurting and str(r.get("lane", "")) in ["survival", "shield", "heal"]:
		s += 1.5
	return s


## 商店：买得起的藏品里挑分最高的一件（与三选一同一套分）；没有值得买的返回 -1 交给原有买法
func _shop_master() -> int:
	m_lane = g.guide.main_lane()   # 认定流派 = 游戏的主流派（build_guide，docs/184 §2.2 → docs/197 §4）
	var hurting: bool = g.hp < g.max_hp * 0.6
	var best := -1
	var best_s := 3.5
	for i in g.shop_items.size():
		var c: Dictionary = g.shop_items[i]
		if c.get("kind", "") != "relic" or c.get("sold", false) or not g.shop_sys.can_buy(c):
			continue
		var r: Dictionary = g.RL.get(c.get("id", ""), {})
		var s: float = {"升华": 6.0, "核心": 5.0, "稀有": 4.0, "基础": 3.0, "遭诅古物": 0.5}.get(r.get("rarity", "基础"), 3.0)
		s += _master_relic_bonus(r, hurting)
		if s > best_s:
			best_s = s
			best = i
	return best


## Boss 脚本自己结算的危险区（萨米 11-28：雪浪积雪面、苗圃环、雪幕、冰链围笼、链扫…不进 g.warns，机器人原来看不见）；
## 脚本有 bot_hazard 就问它（水月 Boss 没有这个函数 = 原样）
func _boss_hazard(q: Vector2, pad: float) -> bool:
	if h_on and h_blind > 0.0:
		return false
	for bb in g.bosses:
		if bb.dead:
			continue
		var sc = g.bai.boss(bb.type)
		if sc != null and sc.has_method("bot_hazard") and sc.bot_hazard(bb, q, pad):
			return true
	return false


## Boss 战站位：生命 35% 以上就按主控射程贴上去（近战主控 60–120，远程 170–260），不像 expert 那样一律站 200–320 外；
## 返回 Vector2.INF = 不管（没有 Boss / 残血 / 无敌）
## Boss 主轴（docs/142b 第 7 条）：Boss 脚本有 bot_axis 就问它（萨米 Boss；水月 Boss 没有这个函数 = 原样）
func _boss_axis(p: Vector2) -> Vector2:
	for bb in g.bosses:
		if bb.dead:
			continue
		var sc = g.bai.boss(bb.type)
		if sc != null and sc.has_method("bot_axis"):
			var v: Vector2 = sc.bot_axis(bb, p)
			if v != Vector2.INF:
				return v
	return Vector2.INF


func _master_boss_goal(p: Vector2) -> Vector2:
	var ax: Vector2 = _boss_axis(p)
	if ax != Vector2.INF:
		return ax
	if g.hp < g.max_hp * m_tune.boss_hp:
		return Vector2.INF
	var melee_lead: bool = MELEE.has(g.ch.cls) if g.ch != null else false
	var lo: float = 60.0 if melee_lead else m_tune.boss_lo
	var hi: float = 120.0 if melee_lead else m_tune.boss_hi
	for bb in g.bosses:
		if bb.dead or bb.get("invuln", false):
			continue
		var bd: float = bb.pos.distance_to(p) - float(bb.get("r", 30.0))
		if bd > hi:
			return (bb.pos - p).normalized()
		if bd < lo:
			return (p - bb.pos).normalized() * 0.8
		return Vector2.ZERO
	return Vector2.INF


## 灯标光圈里能不能站定（协调人 9/30 定，诊断：Ⅷ 离圈 88% 是「脚下危险」，而危险多半只是普通怪贴近）：
## 只躲预警、弹幕、溟痕，普通怪贴近照样站（真人会硬扛着点灯）；血量低于 40% 立刻不站，免得硬扛送死把 Ⅷ 的校准带偏
func _stand_ok(p: Vector2, bullets: Array) -> bool:
	if g.hp < g.max_hp * 0.4:
		return false
	for wv in g.warns:
		if not wv.done and not (h_on and not _h_sees(wv)) and _in_warn(wv, p, 12.0):
			return false
	for m in g.mires:
		if g.combat.ground_d(p, m.pos) < float(m.r) + 10.0:
			return false
	return _bullet_risk(p, Vector2.ZERO, 0.0, bullets) >= 0.0

func _bdbg(p: Vector2, here: float) -> void:
	var cur = null
	for b in g.beacons:
		if not b.lit and b.pos.distance_to(p) < 70.0:
			cur = b
			break
	if cur != null:
		if not bd.in or bd.pos != cur.pos:
			bd.in = true
			bd.pos = cur.pos
			bd.t0 = g.t
			bd.maxp = 0.0
		bd.maxp = maxf(bd.maxp, float(cur.get("prog", 0.0)))
	elif bd.in:
		bd.in = false
		var left = null
		for b in g.beacons:
			if b.pos == bd.pos:
				left = b
		if left != null and not left.lit:
			var why := "danger" if bd.last_danger else ("switch" if bd.last_hold != bd.pos else "pushed")
			# keep = 离圈这一刻灯标还剩的进度
			print("BDBG leave why=%s in_s=%.1f prog=%.2f need=%.1f hp=%d lamp=%d t=%d keep=%.2f" % [why, g.t - bd.t0, bd.maxp, float(left.get("need", 2.5)), int(100.0 * g.hp / g.max_hp), int(g.lamp), g.t,
				float(left.get("prog", 0.0))])
			print("BDBGC why=%s %s" % [why, JSON.stringify(bd.get("comp", {}))])
	bd.last_danger = here <= -4.0
	bd.last_hold = beacon_hold
	# --bdbg 离圈拆分（docs/49g §0，只在诊断开关下算）：最后一帧在圈内时的打分拆成 敌人贴近 / 预警 / 溟痕 / 子弹弹幕，
	# 并记预警与子弹的出手者（B = Boss、m = 杂兵）；离圈时打一行 BDBGC 给 A/B 汇总
	if cur != null:
		var es := 0.0
		var n60 := 0
		var near_types := {}
		for i in _np.size():
			var dd: float = p.distance_to(_np[i]) - _nr[i]
			var w: float = _nw[i]
			var fast: float = _nf[i]
			if dd < 30.0 * fast:
				es -= 12.0 * w
			elif dd < keep * fast:
				es -= (keep * fast - dd) / (keep * fast) * 3.0 * w
			elif dd < 220.0:
				es -= (220.0 - dd) / 220.0 * 0.35 * w
		for e in g.enemies:
			if not e.dead and not e.boss and e.pos.distance_to(p) < 60.0 + float(e.r):
				n60 += 1
				near_types[e.type] = int(near_types.get(e.type, 0)) + 1
		var wh := false
		var wsrc := []
		for wv in g.warns:
			if not wv.done and _in_warn(wv, p, 36.0):
				wh = true
				var ow = wv.get("owner")
				wsrc.append("%s:%s:%s" % [("B" if ow is Dictionary and ow.get("boss", false) else "m"), (ow.type if ow is Dictionary else "?"), str(wv.get("act", ""))])
		var bsrc := []
		for bl in g.ebullets:
			if bl.pos.distance_to(p) < 90.0:
				bsrc.append("B" if bl.get("boss", false) else str(bl.get("src_type", "m")))
		var mh := false
		for m in g.mires:
			if g.combat.ground_d(p, m.pos) < float(m.r) + 26.0:
				mh = true
		bd.comp = {"here": here, "enemy": es, "warn": wh, "mire": mh, "other": here - es - (-25.0 if wh else 0.0) - (-18.0 if mh else 0.0), "n60": n60, "types": near_types, "hp": int(100.0 * g.hp / g.max_hp), "dash": g.dash_t > 0.0, "boss": g.spawner.boss_alive(), "wsrc": wsrc, "bsrc": bsrc}
	b_stat.frames += 1
	if beacon_hold != Vector2.INF:
		b_stat.hold += 1
		if p.distance_to(beacon_hold) < 55.0:
			b_stat.in55 += 1
			if here > -4.0:
				b_stat.stand += 1
			else:
				b_stat.danger += 1
	if g.t >= b_stat.next:
		b_stat.next += 60.0
		var unlit := 0
		for b in g.beacons:
			if not b.lit:
				unlit += 1
		print("BDBG t=%d hp=%d frames=%d hold=%d in55=%d stand=%d danger=%d unlit=%d" % [g.t, int(100.0 * g.hp / g.max_hp), b_stat.frames, b_stat.hold, b_stat.in55, b_stat.stand, b_stat.danger, unlit])
		b_stat.frames = 0; b_stat.hold = 0; b_stat.in55 = 0; b_stat.stand = 0; b_stat.danger = 0


# =====================================================================
# human：像用户本人（2026-11-07，docs/308；用户 11-07「按照我的操作习惯迭代一下机器人」）
# =====================================================================
## 在 master 走位 / 选卡上叠真人的毛病，参数来自用户真人局（runs.jsonl，bot.profile == "player"）。
## 旋钮缺省在 balance.json bot/human（带 _doc），--ht_<名>=<值> 覆盖。随机只走本机器人的 rng，不碰玩法随机流。
var h_on := false
var h_tune := {"blind_p": 0.6, "blind_win": 0.8, "warn_lag": 0.4, "bullet_w": 0.5, "dash_wait": 1.4,
	"ult_hold_lo": 5.0, "ult_hold_hi": 25.0, "point_every": 90.0, "mob_pick": 3.0,
	"keep": 70.0, "keep_melee": 40.0, "boss_lo": 120.0, "boss_hi": 200.0, "boss_hp": 0.25, "still_p": 0.04, "still_lo": 0.3, "still_hi": 0.8,
	"autopilot": 1.0, "gap": 0.0}
var h_blind := 0.0        # >0：分心窗口剩余秒数（不看预警 / 弹幕）
var h_win_t := 0.0        # 下一次判定「这一段看不看屏幕」的倒计时
var h_still_t := 0.0      # >0：停步剩余秒数
var h_still_chk := 1.0
var h_dash_at := -1.0     # 冲刺好了以后，打算在这一刻冲（-1 = 还没定）
var h_point_t := 0.0
var h_full_t := -1.0      # 终结技充满的时刻（本机器人自己记）
var h_hold := 0.0
var h_ult_n := 0


func _human_init() -> void:
	h_on = true
	var sec: Dictionary = g.Bal.sec("bot").get("human", {})
	for k in h_tune.keys():
		if sec.has(k):
			h_tune[k] = float(sec[k])
	for a in Cfg.dev_args():
		if a.begins_with("--ht_") and a.contains("="):
			var kv: PackedStringArray = a.substr(5).split("=")
			if h_tune.has(kv[0]):
				h_tune[kv[0]] = float(kv[1])
	for k in ["keep", "keep_melee", "boss_lo", "boss_hi", "boss_hp"]:
		m_tune[k] = h_tune[k]   # 走位距离 / Boss 站位沿用 master 的实现，只换取值
	h_point_t = h_tune.point_every


## 这条预警现在「看见」了没有：分心窗口里看不见；新出现的预警要 warn_lag 秒后才反应过来
func _h_sees(w: Dictionary) -> bool:
	return h_blind <= 0.0 and float(w.get("t", 9.0)) >= h_tune.warn_lag


func _move_human(dt: float) -> Vector2:
	h_win_t -= dt
	if h_blind > 0.0:
		h_blind -= dt
	if h_win_t <= 0.0:
		h_win_t = h_tune.blind_win
		if rng.randf() < h_tune.blind_p:
			h_blind = h_tune.blind_win   # 这一段在看别处（选卡后回神、看招募 / 血条、手忙脚乱）
	h_still_chk -= dt
	if h_still_chk <= 0.0:
		h_still_chk = 1.0
		if h_still_t <= 0.0 and rng.randf() < h_tune.still_p:
			h_still_t = rng.randf_range(h_tune.still_lo, h_tune.still_hi)
	if h_still_t > 0.0:
		h_still_t -= dt
		return Vector2.ZERO
	var d := Vector2.ZERO
	var zone_edge: bool = g.zone_state != 0 and g.ppos.distance_to(g.zone_c) > g.zone_r - 90.0   # 缩圈边上真人会看圈（真人 0 局出圈死，h2c 7 / 84）
	if h_blind > 0.0 and h_tune.autopilot > 0.0 and not zone_edge:
		d = last_dir   # 分心窗口：不重新规划，沿原方向直走（真人接触伤害占比 35%，master 打分走位只有 15–19%）
	else:
		d = _move_master(dt)
	# 冲刺当走路用（真人 23 次 / 分，cd 1.2 秒）：冲刺好了以后等 0–2×dash_wait 秒，朝当前走的方向冲；master 的躲招冲刺照常
	if h_tune.dash_wait >= 0.0 and d != Vector2.ZERO and g.dash_ready() and g.dash_t <= 0.0:
		if h_dash_at < 0.0:
			h_dash_at = g.t + rng.randf() * 2.0 * h_tune.dash_wait
		elif g.t >= h_dash_at:
			_dash()
			h_dash_at = -1.0
	elif not g.dash_ready():
		h_dash_at = -1.0
	return d


## 终结技（run/ult.gd _auto_cast 每帧问）：true = 先不放。human 充满后再等 ult_hold_lo–hi 秒（真人满了不放 均 69 秒 / 局，expert 25）
func ult_hold(u) -> bool:
	if not h_on:
		return false
	var n: int = int(u.stats.get("ult", 0))
	if n != h_ult_n:
		h_ult_n = n
		h_full_t = -1.0
	if h_full_t < 0.0:
		h_full_t = g.t
		h_hold = rng.randf_range(h_tune.ult_hold_lo, h_tune.ult_hold_hi)
	return g.t - h_full_t < h_hold

extends RefCounted
## 刷怪：按波次表（data/waves.json）和威胁曲线在屏幕外刷怪、刷精英 / 宝箱 / 拟态箱，生成敌人字典。
## 敌人的行为在 enemies/enemy_ai.gd，敌人的逐帧更新仍在 game.gd _update_enemies。2026-09-26 从 game.gd 拆出。

const D = preload("res://scripts/data.gd")
const TT = preload("res://scripts/core/theme_text.gd")   # 主题文案覆盖（docs/412）
const FoeRise = preload("res://scripts/render/foe_rise.gd")
const DmgCurve = preload("res://scripts/run/dmg_curve.gd")
const UI = preload("res://scripts/ui.gd")
const Bal = preload("res://scripts/core/balance.gd")   # data/balance.json 数值旋钮（docs/27）
const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 主题门面（萨米中期 Boss 刷怪旋钮）

const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
var g: Game
const MAX_ENEMIES := 300   # 同屏敌人上限缺省（× 密度，见 max_alive）
var next_id := 0
var spawn_acc := 0.0
var next_elite: float = Bal.v("enemy/first_elite", 60.0)   # 首只精英出现时间（balance.json）
var _lead_slot := 0.0   # 大群领头精英已占的精英名额（不足一个时攒着）
var horde_warned := -1.0
var fixed_i := 0        # 中段固定节拍大群已出到第几波（docs/150）
var last_horde_t := -INF  # 上一波大群落地时刻（enemy/horde_min_gap 用，docs/331 §8）
var barren_spawned := 0   # 漫灌贫瘠标记（enemy/horde_barren，docs/425 §12.6）：刷出 / 击倒只数，BALANCE 遥测用
var barren_killed := 0
var boss_idx := 0
var mid_used: Array = []
## 手机网页 Boss 预读（11-08 iPhone：3:31 中期 Boss 登场那一帧 172 ms——一次读 28 张帧条 + 建白剪影）：登场前 PF_LEAD 秒先定下是哪一组
## （中期 Boss 的随机挑选提前到这时做，手机网页上 rng_spawn 的取用次序因此前移，各组概率不变），交给 g.prefetch_enemy 分帧在后台读。
## 桌面不变（同种子 TRACE / 金样不受影响）。--bal=web/mobile_boss_prefetch=0 退回
const PF_LEAD := 10.0
const PF_LEAD_FINAL := 30.0   # 最终 Boss（10:00）提前 30 秒（9:30 起）分帧预读：帧条多、登场同时还要换最终曲（11-09 真机 10:02 被杀页，docs/319 §22）
const BossReady = preload("res://scripts/run/boss_ready.gd")
var _ready_boss = null   # 登场前 10 秒把动作帧条、白剪影、描边备好（桌面真人局）
var _pre_group: Array = []
var _pre_idx := -1
var _pre_end := ""   # 定下 _pre_group 时的结局：之后结局又变了（萨米「重构」可能拖到 9:30 以后才修完）就重新定，不然登场的还是旧结局的 Boss
## 同一人物的不同档（docs/38 §2.2，用户 10-01 按原作核对：圣徒卡门 / 圣徒伊比利亚是同一人两档）：中期 Boss 抽取按人物排除，同局只出一位
## 同一人物（中期池不重复出场）：enemies.json 的 person 字段（docs/367 §3，原 SAME_PERSON 写死卡门 / 伊比利亚）
static func _person(t) -> String:
	return str(D.ENEMIES.get(str(t), {}).get("person", ""))
var next_chest := 20.0


func _init(game: Game) -> void:
	g = game
	if DmgCurve.norm_full():
		DmgCurve.target_eff(0.0)   # 900 秒的伤害表建局时先算好（约 8 毫秒）：原来第一只怪刷出来那一帧才算（docs/50 §54.19）


func edge_pos() -> Vector2:
	var ang: float = g.rng_spawn.randf() * TAU
	var dist: float = g.rng_spawn.randf_range(720.0, 820.0)
	# 背光刷怪（docs/56 候选 e，beacon/shade_deg > 0 开）：朝向未点燃灯标 ±shade_deg 的扇区不刷杂兵。
	# 不重掷：把 [0, TAU) 的随机角均匀映射到扇区以外的那段弧上，随机数调用次数与旋钮无关，同 seed 同旋钮可复现
	var sh: Array = g.beacon_sys.shade_sector() if g.beacon_sys != null else []
	if not sh.is_empty():
		var half: float = sh[1]
		var u: float = fposmod(ang - (sh[0] + half), TAU)   # 从扇区末端起量的角度 [0, TAU)
		ang = sh[0] + half + u * (TAU - 2.0 * half) / TAU
	if Cfg.touch_device():
		# 手机镜头 11-08 拉远到可见高 688（横屏可见半宽约 745–800，比 720–820 的刷怪圈还宽）：沿这个角度推到可见矩形外 60，免得左右边缘看到怪凭空出现。
		# 只触屏局；不多用随机数；按名义镜头倍率（同 _view_half_diag），不读实时画布
		var hv: Vector2 = g.get_viewport_rect().size / maxf(0.01, Cfg.battle_zoom()) * 0.5
		var c := absf(cos(ang))
		var sn := absf(sin(ang))
		var need: float = minf(hv.x / c if c > 0.001 else 1.0e9, hv.y / sn if sn > 0.001 else 1.0e9) + 60.0
		dist = maxf(dist, need)
	return g.ppos + Vector2.from_angle(ang) * dist


## 持续缩圈中的非战斗交互物，保留立绘与交互的安全边距。
func safe_event_pos(p: Vector2, margin := 100.0) -> Vector2:
	if g.zone_state == 0:
		return p
	var lim: float = maxf(0.0, g.zone_r - margin)
	var d: Vector2 = p - g.zone_c
	return p if d.length() <= lim else g.zone_c + d.normalized() * lim


## 在有效圈内挑离玩家足够远的候选；极小圈不可能满足距离时选最远的可达点。
func event_pos(min_distance: float, max_distance: float, margin := 100.0) -> Vector2:
	var start: float = g.rng_spawn.randf() * TAU
	var radius: float = g.rng_spawn.randf_range(min_distance, max_distance)
	var best := safe_event_pos(g.ppos, margin)
	var best_d := -1.0
	for i in 16:
		var p := safe_event_pos(g.ppos + Vector2.from_angle(start + i * TAU / 16.0) * radius, margin)
		var distance := p.distance_to(g.ppos)
		if distance > best_d:
			best = p
			best_d = distance
		if distance >= min_distance:
			return p
	return best


func pick_type() -> String:
	var pool: Array = D.THREAT[g.threat].pool
	var pick: String = ""
	var fw := final_knob("trickle_fresh_w", 1.0) if trickling() else (Bal.v("spawn/mid_fresh_w", 1.0) if mid_boss_up() else 1.0)
	if fw != 1.0 and g.threat > 0:
		# 最终 Boss 战少量补怪（docs/38 §8.14 10-12）：本级威胁新出现的种类（上一级池里没有的）权重 × trickle_fresh_w，池里重复项照常算权重
		# 中期 Boss 在场（10-29）：同样按 spawn/mid_fresh_w 压本级新种类（高阶）占比
		var prev: Array = D.THREAT[g.threat - 1].pool
		var ws: Array = []
		var tot := 0.0
		for x in pool:
			var w := maxf(0.0, fw) if not prev.has(x) else 1.0
			ws.append(w)
			tot += w
		var r := g.rng_spawn.randf() * tot
		pick = pool[pool.size() - 1]
		for k in pool.size():
			r -= float(ws[k])
			if r < 0.0:
				pick = pool[k]
				break
	else:
		pick = pool[g.rng_spawn.randi() % pool.size()]
	if type_cap(pick) > 0 and type_n(pick) >= dens_cap(type_cap(pick)):   # 同种上限按怪物密度同比缩（density 1 = 原值）
		# 中后段（裂隙起）到上限时改从本级池里没到上限的种类里抽（docs/158 §6）；原来一律换成底海滑动者，中后段滑动者因此占到七成
		# 前段照旧换骨海漂流体（改成从池里抽会把同种上限挡下的狂奔者换进来，前段明显变难）
		var ok: Array = []
		if g.threat >= 3:
			for x in pool:
				if type_cap(x) <= 0 or type_n(x) < dens_cap(type_cap(x)):
					ok.append(x)
		# 池里全到上限（怪物密度 0.4 把同种上限缩得很小，后段常见）：中后段在骨海漂流体 / 底海滑动者里二选一，不再全给滑动者
		var late: Array = D.CAP_FALLBACK.late   # waves.json cap_fallback（docs/367 §3）：late 等概率抽、early 固定（不抽随机数）
		pick = ok[g.rng_spawn.randi() % ok.size()] if not ok.is_empty() else ((late[g.rng_spawn.randi() % late.size()]) if g.threat >= 3 else str(D.CAP_FALLBACK.early))
	return pick


## 场上同种存活上限（0 = 不限；和 alive_cap 的全场存活上限是两回事）：普通刷怪抽到已满的种类换成杂兵；投嗣育母的投嗣落地时拟嗣到上限只造成伤害不孵化（run/enemies._brood_land）
func type_cap(kind: String) -> int:
	if D.ENEMIES[kind].has("cap"):
		var cm: float = float(D.THREAT[g.threat].get("cap_mult", 1.0)) if D.ENEMIES[kind].has("tier_cap") else 1.0
		return int(round(float(D.ENEMIES[kind].cap) * cm))   # enemies.json 的 cap：场上同种上限（V8 新敌人）；tier_cap 的高阶怪在中后段 × threat.cap_mult（docs/158 §6）
	var steps = D.ENEMIES[kind].get("cap_steps")   # enemies.json cap_steps：[[到这一秒为止, 上限], …, [-1, 之后]]（docs/367 §3，原来按种类写死在这里）
	if steps is Array:
		for st in steps:
			if float(st[0]) < 0.0 or g.t < float(st[0]):
				return int(st[1])
	return 0


## 场上某一类的存活数：走 enemies_sys 的种类登记（docs/101 S7：原来每次刷怪抽到有上限的种类都扫全表），结果相同
func type_n(kind: String) -> int:
	return g.enemies_sys.type_alive(kind)


func pick_elite() -> String:
	var pool: Array = []
	for k in D.ENEMIES:
		var d: Dictionary = D.ENEMIES[k]
		if d.get("role", "") == "elite" and g.t >= float(d.get("elite_after", 0.0)) and not d.get("no_spawn", false):
			pool.append(k)
	if pool.is_empty():
		return "pocket"
	return pool[g.rng_spawn.randi() % pool.size()]


## 最终 Boss 登场时，还没打死的中期 Boss 撤场、不给奖励（用户 9/27，docs/38 B1 ②）：直接移除，不走 kill()（不掉落、不计击杀），
## 顺带取消它的预警；7:00 时两只中期 Boss 共存，不撤
## 中期池第 i 组里有没有和已出场的 Boss 是同一人物（SAME_PERSON）
## mid_prefer_new_family 用：这一组里有没有和已抽组同 family 的 Boss
func _family_used(i: int) -> bool:
	var used := {}
	for u in mid_used:
		for t in D.MID_POOL[u]:
			var f := str(D.ENEMIES.get(str(t), {}).get("family", ""))
			if f != "":
				used[f] = true
	for t in D.MID_POOL[i]:
		if used.has(str(D.ENEMIES.get(str(t), {}).get("family", ""))):
			return true
	return false


## 中期池第 i 组和已抽组是否撞同一个互斥组（waves.json mid_exclusive，12-04 萨米：利刃 / 游荡者同局最多一只）
func excl_used(i: int) -> bool:
	for grp in D.MID_EXCLUSIVE:
		var hit_used := false
		for u in mid_used:
			for t in D.MID_POOL[u]:
				if grp.has(str(t)):
					hit_used = true
		if not hit_used:
			continue
		for t in D.MID_POOL[i]:
			if grp.has(str(t)):
				return true
	return false


func person_used(i: int) -> bool:
	var used := {}
	for u in mid_used:
		for t in D.MID_POOL[u]:
			if _person(t) != "":
				used[_person(t)] = true
	for t in D.MID_POOL[i]:
		if _person(t) != "" and used.has(_person(t)):
			return true
	return false


func retreat_mid_bosses() -> void:
	for b in g.bosses:
		if b.dead:
			continue
		b.retreated = true
		b.dead = true
		g.warns = g.warns.filter(func(w): return not is_same(w.owner, b))
		g.fx.append({"kind": "ring", "pos": b.pos, "r": b.r * 2.0, "life": 0.6, "max": 0.6, "col": Color(0.6, 0.7, 0.9)})
		g.vfx.add_alert(b.pos + Vector2(0, -b.r - 30.0), "%s 撤离" % b.name, Color(0.75, 0.8, 0.95), 16)


## 最终 Boss 登场：冻结场地并净化禁生成圆区内的溟痕；圈外溟痕长期保留。
func enter_arena(type: String) -> void:
	g.combat.freeze_zone(float(D.ENEMIES.get(type, {}).get("arena_r", Bal.v("boss/arena_r", 520.0))))


## 后期词条（用户 9/29「后期小怪太容易被秒」，数值旋钮，缺省 enemy/affix_start = 永不 = 关）：普通怪（非精英 / Boss / 固定 / 箱子）
## 刷出时按概率带一条词条，概率从 affix_start 秒起线性涨到 affix_start + affix_ramp 秒时的 affix_max。两种各半：
##   甲壳 armor：非真实伤害 ×affix_armor（写进 e.def）；潮盾 shield：额外护盾 = 最大生命 × affix_shield，先扣盾（combat.damage）
func roll_affix(e: Dictionary) -> void:
	var st: float = g.combat.enemy_knob("affix_start", 1.0e9)
	if g.t < st or e.elite or e.boss or e.chest or e.ai == "static":
		return
	var p: float = g.combat.enemy_knob("affix_max", 0.35) * clampf((g.t - st) / maxf(1.0, Bal.v("enemy/affix_ramp", 180.0)), 0.0, 1.0)
	if g.rng_spawn.randf() >= p:
		return
	if g.rng_spawn.randf() < 0.5:
		e.affix = "armor"
		e.def *= Bal.v("enemy/affix_armor", 0.75)
	else:
		e.affix = "shield"
		e.shield_hp = e.maxhp * Bal.v("enemy/affix_shield", 0.30)


## 活着的非 Boss 敌人数（不算宝箱 / 友方单位，如伊莎玛拉的泪滴）
func mob_count() -> int:
	var n := 0
	for e in g.enemies:
		if not e.dead and not e.boss and not e.get("chest", false) and not e.get("friendly", false):
			n += 1
	return n


## 同屏敌人上限：enemy/max_alive（缺省 300）× 怪物密度 ≈ 120。不分画质、真人与机器人 / 自动测试同一个值（用户 11-16「中高画质和低画质是不是应该上限一致，都是 120」；
## 之前中高画质 450 × 0.4 ≈ 180、真人低画质 300 × 0.4 = 120，docs/50 §43）。上限会改玩法，所以不能跟玩家设置走
func max_alive() -> int:
	return dens_cap(int(Bal.v("enemy/max_alive", float(MAX_ENEMIES))))


## Boss 在场时还能刷几只普通怪：最终 Boss 读 boss/final_mob_cap（120）；中期 Boss 在场按同屏上限 × spawn/mid_boss_cap_mult（10-28 协调人定，缺省 1.0）；
## 没有 Boss 或上限为 0 时按同屏上限 max_alive()。final_mob_cap
## 按怪物密度同比缩（dens_cap），trickle_cap 不缩——它是「登场后 N 秒内场上敌人数不低于登场前百分之多少」这类目标直接
## 反推出来的只读数字（docs/117 §6），写多少就是多少，不想再绕一层密度换算（10-21 协调人定，同 seed 不变）
func boss_mob_room() -> int:
	var cap := 0
	var raw := false   # true：cap 是 trickle_cap，不再乘密度
	if g.final_boss != null and not g.final_boss.dead:
		cap = int(Bal.v("boss/final_mob_cap", 120.0))
		if trickling() and final_knob("trickle_cap") > 0.0:
			cap = int(final_knob("trickle_cap"))   # 少量补怪的存活杂兵上限（final/trickle_cap，直接数值）
			raw = true
	elif mid_boss_up():
		return int(max_alive() * mid_knob("mid_boss_cap_mult")) - mob_count()
	if cap <= 0:
		return max_alive()
	return (cap if raw else dens_cap(cap)) - mob_count()


## 最终 Boss 战停刷（用户 10-11「最终 boss 出现以后小怪就可以不用刷了」，docs/38 §8.14）：旋钮 final/<key>，难度表 final_<key> ≥ 0 时优先。
## 代码缺省 0 = 关 = 旧行为（balance.json 里 stop_mobs 填 1）
func final_knob(key: String, def := 0.0) -> float:
	var v := float(g.dmod.get("final_" + key, -1.0))
	return v if v >= 0.0 else Bal.v("final/" + key, def)


## 最终 Boss（10:00 四只，is_final_boss_type）在场时停止普通刷怪、精英、大群与威胁增援；保留既有敌人和机制召唤。
## 中期 Boss 在场照常刷（用户 10-28「中期 Boss 在场的时候怪物还是要刷的，就最后 4 个 Boss 不刷」；10-29 定速率 50%）；
## spawn/mid_boss_rate 0 = 改前（任意 Boss 在场都停刷，精英 / 大群 / 威胁波按旧规则，不挂起补放）
func mobs_stopped() -> bool:
	if Bal.v("spawn/mid_boss_rate", 1.0) <= 0.0:
		return boss_alive()
	for b in g.bosses:
		if not b.dead and is_final_boss_type(str(b.get("type", ""))):
			return true
	return false


## 中期 Boss 在场时的刷怪旋钮：萨米主题优先读 spawn/<键>_sami（协调人 11-26：萨米中期 Boss 要让玩家怕 Boss 本人，普通怪再压低；水月不动）
func mid_knob(key: String) -> float:
	if ThemePack.id() == "sami" and Bal.v("spawn/" + key + "_sami", -1.0) >= 0.0:
		return Bal.v("spawn/" + key + "_sami", 1.0)
	return Bal.v("spawn/" + key, 1.0)


## 中期 Boss（3:30 / 7:00）在场且最终 Boss 未到：普通刷怪照常（× spawn/mid_boss_rate、上限 × mid_boss_cap_mult），
## 大群、精英、威胁上升小波挂起，Boss 全倒下后 spawn/mid_release_delay 秒起按 威胁波 → 大群 → 精英 依次放出，
## 每项间隔 spawn/mid_release_gap 秒（10-28 协调人定：别同时砸下来）
func mid_boss_up() -> bool:
	return boss_alive() and not mobs_stopped()


## 中期 Boss 在场时普通刷怪避开 Boss（10-29）：刷怪点离任一活着的 Boss 不到 spawn/mid_boss_clear_r 就换到队长另一侧（关于队长对称）
func _mid_clear_pos(p: Vector2) -> Vector2:
	var r: float = Bal.v("spawn/mid_boss_clear_r", 0.0)
	if r <= 0.0:
		return p
	for b in g.bosses:
		if not b.dead and b.pos.distance_to(p) < r:
			return g.ppos * 2.0 - p
	return p


var _held_threat := -1      # 挂起的威胁上升小波（威胁等级下标，-1 = 没有）
var _held_elite := 0        # 挂起的精英名额
var _mid_was_up := false
var _rel_plan: Array = []   # [{"kind": "threat" / "horde" / "elite", "at": 秒}]
var _horde_gate := 0.0      # 大群不早于这个时刻（放出计划给挂起的那波排的时刻）


## 主题的局内特殊战斗（萨米黄沙幻境，docs/410 §2.3）进行中：普通刷怪停；大群、精英、威胁波挂起，打完按中期 Boss 倒下那套依次放出
var side_fight := false


func _mid_hold_update() -> void:
	var up := mid_boss_up() or side_fight
	if up:
		_rel_plan.clear()
		_horde_gate = INF
	elif _mid_was_up:
		# 中期 Boss 刚全倒下（或撤场）：排放出计划
		var at: float = g.t + Bal.v("spawn/mid_release_delay", 6.0)
		var gap: float = Bal.v("spawn/mid_release_gap", 5.0)
		if _held_threat >= 0:
			_rel_plan.append({"kind": "threat", "at": at})
			at += gap
		_horde_gate = at   # 大群若已过点，排在这一格（预警照常提前 3 秒）
		at += gap
		for k in _held_elite:
			_rel_plan.append({"kind": "elite", "at": at})
			at += gap
		_held_elite = 0
	_mid_was_up = up
	if mobs_stopped():
		_rel_plan.clear()
		_held_threat = -1
		return
	while not _rel_plan.is_empty() and g.t >= float(_rel_plan[0].at):
		var it: Dictionary = _rel_plan.pop_front()
		if it.kind == "threat":
			_threat_wave(_held_threat)
			_held_threat = -1
		else:
			_spawn_elites()


## 兼容旧调用口；10-27 起 Boss 战不再启用低频补怪。
func trickling() -> bool:
	return false


## 最终 Boss 战不刷普通小怪（用户 10-25：「最终 boss 那里小怪就不刷了，换成我们设定里面的」，docs/142b §1.5）：
## 最终 Boss 在场时不补怪、不来护卫波；场上只有 Boss 自己机制里的小怪（伊莎玛拉的合唱海嗣、伊祖米克的子代、骑士重生那一波），
## 10-27：现有杂兵保留；该旋钮不再覆盖统一的 Boss 战停刷规则。
func final_duel() -> bool:
	var fb = g.final_boss
	return fb != null and not fb.get("dead", false) and Bal.v("boss/final_duel", 1.0) > 0.0


func boss_alive() -> bool:
	for b in g.bosses:
		if not b.dead:
			return true
	return false


## 第 idx 个 Boss（从 1 数）是哪一组；中期 Boss 在这里随机挑并记进 mid_used
func _boss_group(idx: int) -> Array:
	if idx == D.BOSS_TIMES.size():
		# 测试开关（仅开发版，Cfg.dev_args；发布版屏蔽）：--forceending=<结局> 指定最终 Boss（standard 泡影 / deep 伊莎玛拉 / knight 骑士 / resolve 伊祖米克）
		for a in Cfg.dev_args():
			if a.begins_with("--forceending=") and D.ENDINGS.has(a.substr(14)):
				g.ending = a.substr(14)
		var tb: String = Cfg.test_boss_ending()
		if tb != "" and D.ENDINGS.has(tb):
			g.ending = tb   # 无敌测试包网址 boss=（只测试包）：强制最终 Boss
			if g.get("endg") != null:
				g.endg.cur = tb   # 结局色 / 结算标题同步
		return D.ENDINGS[g.ending].get("boss_group", [D.ENDINGS[g.ending].boss])   # 双 Boss 结局（萨米终始：哈兰杜汗 + 路加萨尔古斯）；水月结局没有 boss_group
	var pool: Array = []
	for i in D.MID_POOL.size():
		if not mid_used.has(i) and (idx != 1 or D.MID_FIRST.is_empty() or D.MID_FIRST.has(i)) and not person_used(i):
			pool.append(i)
	if not D.MID_EXCLUSIVE.is_empty():
		var ok: Array = pool.filter(func(i): return not excl_used(i))
		if not ok.is_empty():   # 互斥后没得抽（数据写错）就不排除，免得空池崩
			pool = ok
	if D.MID_PREFER_NEW_FAMILY and not mid_used.is_empty():
		var fresh: Array = pool.filter(func(i): return not _family_used(i))
		if not fresh.is_empty():
			pool = fresh
	var pick: int = pool[g.rng_spawn.randi() % pool.size()]
	if g.force_boss >= 0 and not mid_used.has(g.force_boss):
		pick = g.force_boss
	# 测试开关（仅开发版）：--forceboss2=<MID_POOL 下标> 指定第二个（7:00）中期 Boss，例如 3 = 主教 + 蔑视体、4 = 主教 + 斥亡者
	for a in Cfg.dev_args():
		if a.begins_with("--forceboss2=") and idx == 2 and not mid_used.has(int(a.substr(13))):
			pick = int(a.substr(13))
	mid_used.append(pick)
	return D.MID_POOL[pick]


func _boss_prefetch_on() -> bool:
	return Cfg.mobile_knob("mobile_boss_prefetch", 1.0) or Cfg.dev_args().has("--bossprefetch")   # 11-09 全平台（不影响画面；电脑 Chrome 中期 Boss 演出也卡 116 ms）


## 预定的是最终 Boss，而结局在那以后改过
func _pre_stale() -> bool:
	return _pre_idx == D.BOSS_TIMES.size() and _pre_end != g.ending


func update(dt: float) -> void:
	# 手机网页：登场前 PF_LEAD 秒定下下一组 Boss，分帧预读它们的帧条与白剪影（见 PF_LEAD）
	if boss_idx < D.BOSS_TIMES.size() and (_pre_idx != boss_idx + 1 or _pre_stale()) and g.t >= D.BOSS_TIMES[boss_idx] - (PF_LEAD_FINAL if boss_idx + 1 == D.BOSS_TIMES.size() else PF_LEAD) and _boss_prefetch_on():
		_pre_idx = boss_idx + 1
		_pre_group = _boss_group(_pre_idx)
		_pre_end = g.ending
		for k in _pre_group:
			if D.ENEMIES.has(k):
				# 帧条可提前 30 秒读，白剪影只提前 10 秒建，避免离场满 20 秒被回收后在登场帧重建。
				g.prefetch_enemy(str(D.ENEMIES[k].tex), float(D.BOSS_TIMES[boss_idx]) - PF_LEAD)
				if not Cfg.dev_args().has("--nobossprewarm"):
					g.boss_intro.prewarm(str(k))   # 登场名片音效 / 头像（docs/319 §20）
	if _pre_idx == boss_idx + 1 and boss_idx < D.BOSS_TIMES.size() and g.t >= D.BOSS_TIMES[boss_idx] - BossReady.LEAD:
		if _ready_boss == null:
			_ready_boss = BossReady.new(g)
		_ready_boss.step(_pre_group)
	# Boss 按时间登场
	if boss_idx < D.BOSS_TIMES.size() and g.t >= D.BOSS_TIMES[boss_idx]:
		boss_idx += 1
		var group: Array = _pre_group if _pre_idx == boss_idx and not _pre_stale() else _boss_group(boss_idx)
		group = g.bench.on_boss_group(boss_idx, group)   # Boss 单场测试台：录制快照 / 换成要测的 Boss（docs/170；不开时原样返回）
		var base := edge_pos()
		if g.zone_state != 0 and base.distance_to(g.zone_c) > g.zone_r - 90.0:
			base = g.zone_c + (base - g.zone_c).normalized() * maxf(60.0, g.zone_r - 110.0)
		var knight_takeover := false
		if boss_idx == D.BOSS_TIMES.size() and group == ["knight_boss"]:
			# 结局二：骑士（已入潮或仍在）重生为最终 Boss，从黑潮中心出现（take_over 返回位置）；若骑士已不在，则从边缘出现
			if g.knight.alive or g.knight.submerged:
				base = g.knight.take_over()
				knight_takeover = true
			g.vfx.show_banner("寒冰重生 —— 最后的骑士")
		if boss_idx == D.BOSS_TIMES.size():
			final_at = g.t
			retreat_mid_bosses()
			enter_arena(group[0])
			base = g.combat.arena_clamp(base, 80.0)   # 场地内、离圈边 ≥80 登场
		if knight_takeover:
			# 10-20 修：一瞥要用 arena_clamp 之后的最终落点——enter_arena 会 freeze_zone 把场地圆心拉向主控，
			# 原来镜头瞥的是冻结前的旧 g.zone_c，和骑士实际出现的位置可能差一截，镜头看的地方是空的（正式局「刚开始骑士没有出现」）
			g.camera_glance(base)   # 镜头一瞥黑潮中心看寒冰重生（用户 10-14；只动镜头，game.camera_glance）
		var spawned: Array = []
		for k in group.size():
			var b := spawn_enemy(group[k], base + Vector2(k * 90.0, 0))
			# 最终 Boss 标记在加进 bosses、跑第一次 AI 之前就设好（docs/38 B0 第 9 项）
			if k == 0 and boss_idx == D.BOSS_TIMES.size():
				g.final_boss = b
			g.bosses.append(b)
			spawned.append(b)
			g.boss = b
		# Boss arrival stops reinforcements; existing enemies remain alive and keep their drops.
		if spawned.size() == 2:
			spawned[0].partner = spawned[1]
			spawned[1].partner = spawned[0]
		var names: Array = []
		for g_item in group:
			names.append(D.ENEMIES[g_item].name)
		# 双体 Boss：「两体需同时击倒」只在出场横幅里说一次（10-27 Boss 细血条改版后血条上不再常驻这行字，只留连环小标）
		var pair_note: String = " —— 两体需同时击倒" if spawned.size() == 2 and D.ENEMIES[spawned[0].type].get("pair", false) else ""
		g.vfx.show_banner("%s 出现了%s" % [" 与 ".join(names), pair_note])
		Sfx.play("roar", 2.0, 0.7, 0.0)
		Sfx.play_overlay("boss_in")
		g.boss_intro.on_spawn(spawned)   # 登场演出（纯覆盖层；无头批跑 / 设置关时不跑，不碰 g.rng）
		g.vfx.shake_screen(1.2)
	# 威胁等级上升：横幅 + 刷一小波新种类
	if g.threat < D.THREAT.size() - 1 and g.t >= D.THREAT[g.threat + 1].t:
		g.threat += 1
		var tr: Dictionary = D.THREAT[g.threat]
		g.vfx.show_banner(TT.t("threat.up", "威胁上升 · %s —— 新的海嗣浮现") % tr.name)   # docs/412 B19
		Sfx.play("roar", -1.0, 0.75, 0.0)
		g.vfx.shake_screen(0.8)
		if mid_boss_up() or side_fight:
			_held_threat = g.threat   # 中期 Boss 在场：横幅照出，那一小波等 Boss 倒下再放（_mid_hold_update）
		else:
			_threat_wave(g.threat)
	_mid_hold_update()
	# 刷怪率：spawn_knee 之后按 spawn_late_div 放缓（docs/46 §1.4；缺省拐点在无穷远，行为不变）
	var sp_div: float = Bal.v("enemy/spawn_div", 40.0)
	var sp_knee: float = Bal.v("enemy/spawn_knee", 520.0)
	var rate := Bal.v("enemy/spawn_base", 2.3) + minf(g.t, sp_knee) / sp_div + maxf(g.t - sp_knee, 0.0) / Bal.v("enemy/spawn_late_div", sp_div)
	# Boss 在场 / 灯火不足时的刷怪倍率（balance.json enemy 段，docs/38 B0 第 11 项；现值 0.8 / 1.15）
	# 最终 Boss 在场停刷（mobs_stopped），这里的倍率只剩中期 Boss：spawn/mid_boss_rate（用户 10-28，缺省 1.0 = 与平时相同）
	if boss_alive():
		var fin: bool = g.final_boss != null and not g.final_boss.dead
		if fin and trickling():
			rate *= final_knob("trickle_mult")   # 少量补怪：相对正常刷怪率的倍率
		elif fin:
			rate *= Bal.v("enemy/spawn_boss_mult_final", Bal.v("enemy/spawn_boss_mult", 0.8))
		else:
			rate *= mid_knob("mid_boss_rate")
	if g.lamp < 30.0:
		rate *= Bal.v("enemy/spawn_dark_mult", 1.15)
	var dens := density()
	if dens != 1.0:
		rate *= dens   # 怪物密度：普通刷怪率 × density（spawn_acc 本身就是累计余数）
	if g.t < Bal.v("enemy/early_until", 0.0):
		rate *= Bal.v("enemy/early_spawn_mult", 0.9)   # 前期压力段：大群加密的那部分从普通刷怪里扣（总经验约不变，docs/116 §7）
	if not (g.final_boss != null and not g.final_boss.dead and trickling()):
		rate *= float(D.THREAT[g.threat].get("rate_mult", 1.0))   # 分级调整（docs/158 §6）：中后段换高阶、压普通刷怪只数，waves.json threat.rate_mult；最终 Boss 少量补怪不乘
	spawn_acc += rate * dt
	# Boss 在场时的存活杂兵上限（协调人 9/30 定，最终 boss/final_mob_cap，0 = 关；中期 Boss 10-28 起按平时）：活着的非 Boss 敌人到上限就不再刷普通怪，
	# 现有的不杀；精英、Boss 召唤物照常。杂兵墙挡住干员索敌是伊莎玛拉 / 偏执泡影超时的主因（Boss A/B 9/30）
	var mob_room: int = boss_mob_room()
	var stop := mobs_stopped()   # 最终 Boss 战停刷（final/stop_mobs）：累积照常扣掉，不刷
	var mobs_off := (stop and not trickling()) or side_fight   # 少量补怪开着时普通怪仍按低倍率 + 低上限补；精英 / 大群仍看 stop
	var cap: int = alive_cap()
	if int(g.t) != _samp_s and g.t >= 420.0 and not Cfg.dev_args().is_empty():
		_samp_s = int(g.t)
		var nc := normal_count()
		q_samp.append(nc)   # 测试统计：7 分钟后每秒一次的普通怪存活数（queue_report 给分布）
		if g.t < 600.0:
			q_samp710.append(nc)   # 7–10 分钟（最终 Boss 之前）单独一组（docs/50 §16 怪物密度）
	while spawn_acc >= 1.0:
		spawn_acc -= 1.0
		if mob_room <= 0 or mobs_off:
			continue
		mob_room -= 1
		if cap > 0:
			q_t.append(g.t)   # 存活上限开着：普通刷怪先进队，下面按空位依次放出（没到上限时同一帧就放出，次序与原来相同）
		elif g.enemies.size() < max_alive():
			_spawn_mob()
	if cap > 0 and not side_fight:
		_release_queue(cap, stop, mobs_off)
	# 精英计时在 Boss 在场时照常走（用户 9/27 撤回 B0 第 8 项的冻结：按时间刷，快慢玩家精英数相同）；
	# 数值留的旋钮 enemy/elite_during_boss：Boss 在场时精英计时的速度（1 = 照常、0 = 冻结、0.5 = 减半）
	if boss_alive():
		next_elite += dt * (1.0 - Bal.v("enemy/elite_during_boss", 0.5))
	if stop and g.t >= next_elite:
		next_elite += D.THREAT[g.threat].elite * float(g.dmod.elite_interval)   # 最终 Boss 战停刷：精英计时照走，不出精英
	elif g.t >= next_elite and (mid_boss_up() or side_fight):
		next_elite += D.THREAT[g.threat].elite * float(g.dmod.elite_interval)
		_held_elite += 1   # 中期 Boss 在场：这个精英名额挂起，Boss 倒下后放出
	elif g.t >= next_elite:
		next_elite += D.THREAT[g.threat].elite * float(g.dmod.elite_interval)
		_spawn_elites()
	# 大群：中期 Boss 在场时挂起（连预警也不出），Boss 倒下后按放出计划的时刻（_horde_gate）出；最终 Boss 停刷；
	# Boss 先倒下则按 kill() 的「至少推迟 12 秒」；难度修正 horde_in_boss 时不挂起、不顺延；9:30 之后不再刷（给最终 Boss 留空间）
	_update_horde(stop)
	_horde_tail_rest()


## 一小波威胁上升新种类（原在 update 里；中期 Boss 在场时挂起，倒下后由 _mid_hold_update 放出）
func _threat_wave(ti: int) -> void:
	if ti <= 0 or ti >= D.THREAT.size() or mobs_stopped():
		return
	var fresh: Array = D.THREAT[ti].pool.filter(func(x): return not D.THREAT[ti - 1].pool.has(x))
	if fresh.is_empty():
		return
	_norm = true
	for k in dens_count(6, "threat"):   # 只数 × 怪物密度（累计余数取整）
		var ft: String = fresh[k % fresh.size()]
		if g.mobile_cap():
			var ep := edge_pos()
			_wave_q.append({"at": g.t, "rel": ep - g.ppos, "fn": func(pp: Vector2): _wave_one(ft, pp)})   # 手机：计入同屏上限（docs/50 §39）
		else:
			spawn_enemy(ft, edge_pos())
	_norm = false


## 一个精英名额（原在 update 里）：威胁 ≥ 4 出 2 只、「坚决」规则再 +1
func _spawn_elites() -> void:
	if true:
		var et := pick_elite()
		_norm = true   # 精英也吃怪物体型 enemy/scale（不吃密度）
		_elite_guards(spawn_enemy(et, edge_pos()))
		if g.rfx.rule("resolve_elite") > 0:
			_elite_guards(spawn_enemy(pick_elite(), edge_pos()))
		var et2 := pick_elite() if g.threat >= 4 else ""
		if et2 != "":
			_elite_guards(spawn_enemy(et2, edge_pos()))
		_norm = false
		if g.threat >= 4:
			var n1: String = D.ENEMIES[et].name
			var n2: String = D.ENEMIES[et2].name
			g.vfx.show_banner(("两只精英「%s」同时出现！击败它们有概率获得藏品" % n1) if n1 == n2 else ("精英「%s」与「%s」同时出现！击败它们有概率获得藏品" % [n1, n2]))
		else:
			g.vfx.show_banner("精英「%s」出现！击败它有概率获得藏品" % D.ENEMIES[et].name)
		Sfx.play("roar", -3.0)


## 危机合约「精英护卫」（docs/425 §14.9 N5）：enemy/elite_guard 只普通怪围在精英身边一起出场，移速与精英相同（成一团推进）；
## 种类按当时刷怪池抽，掉落 / 经验照常。缺省 0 = 直接返回、一次不抽
func _elite_guards(el: Dictionary) -> void:
	var n: int = int(Bal.v("enemy/elite_guard", 0.0))
	if n <= 0 or el.is_empty():
		return
	var gid: int = g.cfoe.guard_open(el, n)   # 护卫计数（精英减伤看它，run/contract_foes.gd）
	for k in n:
		var a: float = TAU * float(k) / float(n)
		var ge := spawn_enemy(pick_type(), el.pos + Vector2.from_angle(a) * (float(el.r) + 30.0))
		ge.dormant = false
		ge.spd = float(el.spd)
		ge["cc_guard"] = true
		ge["cc_gof"] = gid
		ge["barren"] = true   # S10（§14.11）：护卫不掉经验 / 不充能 / 不触发藏品击杀（同漫灌 barren）
	if Cfg.dev_args().has("--balance"):
		print("CFOE guard t=%.1f n=%d elite=%s" % [g.t, n, el.type])


func _update_horde(stop: bool) -> void:
	# 终局护卫波（docs/116 §9，10-22）：最终 Boss 少量补怪期间每 final/escort_every 秒一波分股小群（final/escort_n 只，不乘密度、不受补怪上限），
	# 登场后 final/escort_first 秒第一波；0 = 关（旧行为：最终 Boss 战不来大群）
	# Boss 生命低于 final/escort_stop_frac 后停（收尾不拖成超时）
	var escort: bool = trickling() and Bal.v("final/escort_every", 50.0) > 0.0 and g.final_boss.hp > g.final_boss.maxhp * Bal.v("final/escort_stop_frac", 0.5)
	if escort and g.next_horde < final_at + Bal.v("final/escort_first", 15.0):
		g.next_horde = final_at + Bal.v("final/escort_first", 15.0)
	# 中段固定节拍（docs/150，10-25 用户「把围猎和大群合并」，docs/146 方案 A）：enemy/horde_fixed_1..3 秒各一波，
	# horde_fixed_hunt_N = 1 的那波是围猎型；窗口内不走常规节拍——常规的下一波若落在第一波前 40 秒到最后一波后 40 秒之间，推到最后一波之后一个间隔
	var fixed_due := -1.0
	if not escort and fixed_i < 3 and Bal.v("enemy/horde_fixed_%d" % (fixed_i + 1), -1.0) >= 0.0:
		fixed_due = Bal.v("enemy/horde_fixed_%d" % (fixed_i + 1), -1.0)
		var last_fixed: float = maxf(maxf(Bal.v("enemy/horde_fixed_1", 225.0), Bal.v("enemy/horde_fixed_2", 300.0)), Bal.v("enemy/horde_fixed_3", 375.0))
		if g.next_horde > Bal.v("enemy/horde_fixed_1", 225.0) - 40.0 and g.next_horde < last_fixed + 40.0:
			g.next_horde = last_fixed + float(D.THREAT[g.threat].get("horde_every", 120.0))
	var is_fixed: bool = fixed_due >= 0.0 and fixed_due <= g.next_horde
	var due: float = fixed_due if is_fixed else g.next_horde
	var hunt_type: bool = is_fixed and Bal.v("enemy/horde_fixed_hunt_%d" % (fixed_i + 1), 0.0) > 0.0
	if int(g.dmod.horde_in_boss) <= 0 and not escort:
		if mid_boss_up() or side_fight:
			return   # 中期 Boss 在场：大群挂起，连预警也不出
		due = maxf(due, _horde_gate)   # 中期 Boss 刚倒下：过点的那波排到放出计划的时刻
		if boss_alive():
			due += Bal.v("boss/horde_defer_max", 40.0)
	# 大群最小间隔（docs/331 §8，11-11 用户「4 分钟多一点那个波峰很奇怪」）：中期 Boss 倒下后挂起的固定节拍大群会连着放出（实测 4:41 / 5:04 两波隔 23 秒），
	# 撞上 280 秒换池；任意两波之间至少隔 enemy/horde_min_gap 秒，过点的那波顺延。0 = 关（改前行为）
	var min_gap: float = Bal.v("enemy/horde_min_gap", 0.0)
	if min_gap > 0.0 and not escort:
		due = maxf(due, last_horde_t + min_gap)
	var horde_ok: bool = (g.t < 570.0 and not stop) or escort   # 最终 Boss 战停刷时连预警也不出（护卫波除外）
	if g.t >= due - 3.0 and horde_warned != due and horde_ok:
		horde_warned = due
		g.horde_warn = 3.0
		g.horde_gap = g.rng_spawn.randf() * TAU
		g.horde_streams = []
		g.horde_hunt = hunt_type
		if not hunt_type:
			# 分股合围（docs/116 §7.2，10-22 起所有大群；围猎型除外）：缺口对面 3 股，股心相隔 close_ring_spread 弧度；HUD 预警箭头只画这几个方向
			for i in 3:
				g.horde_streams.append(g.horde_gap + PI + (i - 1) * deg_to_rad(Bal.v("enemy/close_ring_spread_deg", 110.0)) + i * deg_to_rad(Bal.v("enemy/close_ring_rot", 35.0)))
		Sfx.play("roar", -2.0, 0.55, 0.0)
	if g.t >= due and horde_ok:
		last_horde_t = g.t
		if is_fixed:
			fixed_i += 1   # 固定节拍那波：不动常规节拍
		else:
			g.next_horde = g.t + Bal.v("final/escort_every", 50.0) if escort else g.next_horde + D.THREAT[g.threat].get("horde_every", 120.0)
		g.horde_hunt = hunt_type
		g.horde_warn = 0.0
		g.horde_hit = 1.2
		g.vfx.shake_screen(1.4)
		# 分股合围（docs/116 §7.2，用户 10-22 看 gif 后定：不整圈同步收；除围猎型外所有大群）：
		# 仍从屏外刷入，分 3 股从缺口对面的不同方向先后压来（每股晚 close_ring_delay 秒出发、速度依次 +close_ring_spd），后出发的股向一侧偏 close_ring_rot 度（缺口跟着转）
		var close_ring: bool = not g.horde_streams.is_empty()
		g.horde_stream_rel = []
		for i in g.horde_streams.size():
			g.horde_stream_rel.append(g.t + i * Bal.v("enemy/close_ring_delay", 1.5))   # 各股出发时刻：HUD 在出发前 0.8 秒于该方向屏边亮预警
		# 分股合围的入场镜头轻推（cam_kick）10-22b 用户取消：「海嗣注意到了你的存在……」只留文字（纯画面）
		var ring_r := 600.0
		if hunt_type:
			ring_r = clampf(_view_half_diag() * Bal.v("enemy/horde_hunt_spawn_mul", 1.15), 650.0, 1000.0)   # 围猎型：从屏外更远处合拢（离主控 1300 外的静止敌人会被清掉，夹在 1000 内）
		Sfx.play("roar", 2.0, 0.8, 0.0)
		# 数量：32 → 88（10 分钟），× 难度修正 horde；包围圈留 70° 缺口（预警时的箭头也留出这一侧），给玩家一条突围路线
		# horde_grow_until 秒后只数不再随时间涨（docs/116 §9：8–9 分钟大群最大、压力堆在一处）
		var n := int((Bal.v("enemy/horde_base", 20.0) + int(minf(g.t, Bal.v("enemy/horde_grow_until", 570.0)) / Bal.v("enemy/horde_div", 12.0))) * float(g.dmod.horde))
		var early: bool = g.t < Bal.v("enemy/early_until", 0.0)   # 前期压力段（docs/116 §7）：大群加密、单体伤害不打折，普通刷怪同期打折抵消经验
		if early:
			n = int(round(n * Bal.v("enemy/early_horde_mult", 1.8)))
		var n_base := n   # 未乘只数倍率前的只数：经验按「实际刷出只数 / 这个数」折算，被同屏上限裁掉时不多折（docs/116 §7.3）
		if hunt_type:
			n = int(round(n * Bal.v("enemy/horde_hunt_count_mult", 1.5)))   # 围猎型多来一些（docs/150），经验同样按只数折算守恒
		n = int(round(n * Bal.v("enemy/horde_count_mult", 1.5)))   # 压力型大群（docs/116 §7.3）：只数倍率，经验按只数折算守恒（下面 xp）
		n = int(round(n * float(D.THREAT[g.threat].get("horde_mult", 1.0))))   # 分级调整（docs/158 §6）：中后段大群只数倍率，经验同样按只数折算守恒
		n = dens_count(n, "horde")   # 怪物密度：只数 × density（累计余数取整；在 Boss 余量裁剪之前）
		# Boss 在场时（Ⅷ horde_in_boss 让大群不顺延）超出存活杂兵上限的部分裁掉（协调人 9/30）；没有 Boss 时余量 = 同屏上限 max_alive()，不裁
		n = mini(n, maxi(0, boss_mob_room()))
		if escort:
			n = int(Bal.v("final/escort_n", 16.0))
			n_base = int(round(float(n) / density()))   # 护卫波经验不折算
		# 本波实际能刷出的只数（下面循环到同屏上限 + 60 就停）与「不乘只数倍率时」会刷出的只数之比，用来折算单只经验
		var room_now: int = maxi(1, max_alive() + 60 - g.enemies.size())
		var n_real: int = mini(n, room_now)
		var n_old: int = mini(mini(int(round(float(n_base) * density())), maxi(0, boss_mob_room())), room_now)
		var xp_ratio: float = clampf(float(n_old) / maxf(1.0, float(n_real)), 0.0, 1.0)
		var gap_half := deg_to_rad(Bal.v("enemy/horde_hunt_gap_deg", 16.0) if hunt_type else 35.0)
		var span: float = TAU - gap_half * 2.0
		var mix := horde_mix()
		var plan := horde_plan(mix, n)
		_norm = true
		var comp := {}
		for s in plan:
			comp[s.id] = int(comp.get(s.id, 0)) + 1
		var hl := {"t": int(g.t), "n": n, "hp": 0.0, "killed": 0, "t80": -1, "minhp": g.hp, "hp0": g.hp, "mix": str(mix.get("name", "")), "comp": comp}
		g.horde_log.append(hl)
		# 危机合约「漫灌」贫瘠标记（docs/425 §12.6，enemy/horde_barren）：多出来的 1 − 1/horde 按序号均匀挑（不耗随机数）；
		# horde_in_boss 让 Boss 在场时照常来的这波整波贫瘠（领头一起）。护卫波是常规内容，不标
		var barren_all := false
		var barren_k := 0.0
		if Bal.v("enemy/horde_barren", 0.0) > 0.0 and not escort:
			barren_all = int(g.dmod.horde_in_boss) > 0 and boss_alive()
			barren_k = maxf(0.0, 1.0 - 1.0 / maxf(1.0, float(g.dmod.horde)))
		var bi := 0
		var pidx := 0
		var defer: bool = g.mobile_cap()   # 手机网页：大群计入同屏上限，分 HORDE_SPREAD 秒进场、超上限排队（docs/50 §39；总只数 / 经验不变，只推迟出场）
		var qi := 0
		for s in plan:
			if not defer and g.enemies.size() >= max_alive() + 60:
				break
			var ang: float = g.horde_gap + gap_half + span * float(s.u)
			var si := 0
			var row := 0.0   # 股内前后位置 0 = 最前排、1 = 最后排（潮水形：前排密集、后排拖长，docs/116 §7.3）
			if close_ring:
				si = pidx % g.horde_streams.size()
				row = float(pidx / g.horde_streams.size()) / maxf(1.0, ceilf(float(plan.size()) / g.horde_streams.size()) - 1.0)
				pidx += 1
				ang = float(g.horde_streams[si]) + (fposmod(float(s.u) * 3.0, 1.0) - 0.5) * deg_to_rad(Bal.v("enemy/close_ring_arc", 115.0)) * (0.45 + 0.55 * row)
			var p := g.ppos + Vector2.from_angle(ang) * (g.rng_spawn.randf_range(ring_r - 40.0, ring_r + 40.0) + float(s.dr) + pow(row, 1.6) * Bal.v("enemy/horde_tail", 260.0))
			var bar: bool = barren_all or (barren_k > 0.0 and floori(float(bi + 1) * barren_k) > floori(float(bi) * barren_k))
			bi += 1
			var mk := func(pp: Vector2) -> void:
				_horde_member(s.id, pp, hl, si, close_ring, early, hunt_type, xp_ratio, bar)
			if defer:
				_wave_q.append({"at": g.t + HORDE_SPREAD * float(qi) / maxf(1.0, float(plan.size())), "rel": p - g.ppos, "fn": mk})
				qi += 1
			else:
				mk.call(p)
		_norm = false
		_horde_leads(hl, early, hunt_type, escort, ring_r, barren_all)


## 大群里的一只（原来在 update 的大群循环里；手机分批进场时由 _wave_q 延后调用）
func _horde_member(id: String, p: Vector2, hl: Dictionary, si: int, close_ring: bool, early: bool, hunt_type: bool, xp_ratio: float, barren := false) -> void:
	_norm = true
	if true:
			var he := spawn_enemy(id, p)
			he["horde"] = g.horde_log.size() - 1
			if barren:
				he["barren"] = true   # 漫灌加出来的：不掉落、不充能、不触发藏品击杀（combat.kill / damage）
				barren_spawned += 1
			he.dormant = false
			_horde_loose(he, hunt_type)
			if close_ring:
				he["rush"] = Bal.v("enemy/horde_rush", 1.6)   # 冲锋段：进到 horde_rush_r 内回正常速度（run/enemies.gd）
				if si > 0:
					he["depart_t"] = float(he.get("depart_t", 0.0)) + si * Bal.v("enemy/close_ring_delay", 1.5)   # 后几股原地等一下再出发（depart_t 期间不行动，run/enemies.gd 倒计时；叠在 _horde_loose 的分批之上，docs/158）
					he.spd *= 1.0 + si * Bal.v("enemy/close_ring_spd", 0.1)
			# 群体个体的接触伤害 ×0.7：被包围时不至于两下暴毙，压力来自数量而不是单体
			he.dmg *= Bal.v("enemy/early_horde_dmg", 1.0) if early else Bal.v("enemy/horde_dmg", 1.4)   # 大群单体接触伤害倍率（原写死 0.7）
			if hunt_type:
				he.dmg *= Bal.v("enemy/horde_hunt_dmg", 1.0)   # 围猎型额外接触伤害倍率（docs/150，不给奖励的收紧旋钮）
			var ehp: float = Bal.v("enemy/horde_hp_mult", 2.0) * (Bal.v("enemy/early_horde_hp", 1.0) if early else 1.0)   # 大群单只生命倍率（不加经验）
			he.hp *= ehp
			he.maxhp *= ehp
			var xm: float = Bal.v("enemy/horde_xp_mult", -1.0)
			# 大群经验按只数折算：缺省 -1 = 原只数 / 本波实际可刷只数（≤ 1），大群总经验不变；后期被同屏上限裁掉时折得少（10-22 修：原按固定 1 / 只数倍率，后期少给 15–30%）
			he.xp *= xp_ratio if xm < 0.0 else xm
			hl.hp += he.maxhp
	_norm = false


## 大群的领头（原来在 update 的大群循环后面）
func _horde_leads(hl: Dictionary, early: bool, hunt_type: bool, escort: bool, ring_r: float, barren := false) -> void:
	_norm = true
	if true:
		# 领头精英（docs/116 §7.3，用户 10-22）：每次大群 1 只（horde_elite_late_t 秒起 2 只）走在第一股前列；
		# 占用精英计时的一个名额（next_elite 顺延一个间隔），精英总数、经验、掉箱不变
		var ne := 0 if escort else 1   # 护卫波不带领头（最终 Boss 战不出精英）
		if ne > 0 and g.t >= Bal.v("enemy/horde_elite_late_t", 420.0):
			ne = int(Bal.v("enemy/horde_elite_late", float(ne)))
		for k in ne:
			var lead_ang: float = float(g.horde_streams[0]) if not g.horde_streams.is_empty() else g.horde_gap + PI
			var lp := g.ppos + Vector2.from_angle(lead_ang + (k - 0.5 * (ne - 1)) * 0.2) * (ring_r - 60.0)
			# 领头从本威胁等级的 horde_lead 表里抽（waves.json）：elite = 当时可出的精英（占精英计时名额），其余是提前露面的后期重型普通怪（按当时曲线算血 / 伤害）
			var leads: Array = D.THREAT[g.threat].get("horde_lead", ["elite"])
			var lid: String = str(leads[g.rng_spawn.randi() % leads.size()])
			var le := spawn_enemy(pick_elite() if lid == "elite" else lid, lp)
			le["rush"] = Bal.v("enemy/horde_rush_lead", 1.8)   # 领头跑在最前面冲进来
			le["lead_charge"] = true   # 第一次逼近时一次带预警的冲撞（run/enemies.gd）
			if barren:
				le["barren"] = true   # 漫灌：Boss 在场时照常来的整波，领头同样贫瘠
				barren_spawned += 1
			if lid == "elite":
				# 一个精英名额平时出 1 只（威胁 ≥ 4 出 2 只、「坚决」规则再 +1）：领头精英按只数折成名额，攒满一个才顺延，精英总数不少
				_lead_slot += 1.0 / float(1 + (1 if g.threat >= 4 else 0) + (1 if g.rfx.rule("resolve_elite") > 0 else 0))
				while _lead_slot >= 0.999:
					_lead_slot -= 1.0
					next_elite += D.THREAT[g.threat].elite * float(g.dmod.elite_interval)
			else:
				le["horde"] = g.horde_log.size() - 1
				le.dormant = false
	_norm = false


## 手机网页的分批进场队列（大群 / 威胁升级波，docs/50 §39）：到了进场时刻、且普通怪没到同屏上限才放（每帧最多 WAVE_PER_FRAME 只）；
## 位置按「相对队长」存，放出时贴着队长现在的位置。最终 Boss 停刷时作废
const HORDE_SPREAD := 3.5
const WAVE_PER_FRAME := 4
var _wave_q: Array = []

func _release_wave_q() -> void:
	if _wave_q.is_empty():
		return
	if mobs_stopped() and not trickling():
		_wave_q.clear()
		return
	var cap: int = alive_cap()
	var room: int = (cap - normal_count()) if cap > 0 else WAVE_PER_FRAME
	var k := 0
	while k < _wave_q.size() and k < WAVE_PER_FRAME and room > 0 and float(_wave_q[k].at) <= g.t:
		var it: Dictionary = _wave_q[k]
		(it.fn as Callable).call(g.ppos + (it.rel as Vector2))
		room -= 1
		k += 1
	if k > 0:
		_wave_q = _wave_q.slice(k)


func _wave_one(id: String, p: Vector2) -> void:
	_norm = true
	spawn_enemy(id, p)
	_norm = false


func _horde_tail_rest() -> void:
	_release_wave_q()
	# 补给箱
	if g.t >= next_chest:
		# 刷出间隔前松后紧（docs/133）：crate/early_until 秒前 [early_lo, early_hi]，crate/mid_until 秒前 [mid_lo, mid_hi]，之后 [late_lo, late_hi]；
		# crate/pack_p 0（关）时仍是原来的 35–50 秒
		if Bal.v("crate/pack_p", 0.9) > 0.0:
			var tier: String = "early" if g.t < Bal.v("crate/early_until", 300.0) else ("mid" if g.t < Bal.v("crate/mid_until", 480.0) else "late")
			next_chest = g.t + g.rng_spawn.randf_range(Bal.v("crate/%s_lo" % tier, 35.0), Bal.v("crate/%s_hi" % tier, 50.0))
		else:
			next_chest = g.t + g.rng_spawn.randf_range(35.0, 50.0)
		var nch := 0
		for e in g.enemies:
			if e.chest and e.get("event", "") == "":
				nch += 1
		if nch < 3:
			spawn_chest(g.ppos + Vector2.from_angle(g.rng_spawn.randf() * TAU) * g.rng_spawn.randf_range(260.0, 420.0))
	for m in g.mechs:
		m.on_spawn_tick()   # 主题机制挂钩（docs/364）：自然溟痕刷新（mech_mire）
	# 商人
	if g.merchant.is_empty() and g.merchant_idx < g.MERCHANT_TIMES.size() and g.t >= g.MERCHANT_TIMES[g.merchant_idx]:
		g.merchant_idx += 1
		g.merchant = {"pos": event_pos(260.0, 320.0, 100.0), "life": 60.0, "near": false, "purchases": 0}
		g.shop_items.clear()
		g.shop_refreshed = false
		# 第一位商人（docs/119 §4.5）：生成时定货架。出现横幅 10-22b 用户取消（只留屏边头像圈 + 箭头与音效）
		g.shop_sys.prepare_first()
		g.rfx.econ_merchant()   # 经济藏品（docs/324）：商人到来时给源石锭
		Sfx.play("relic", -4.0)


## 普通刷怪的一只（原来刷怪循环里的那段，原样搬出来；推迟出场的也走这里，按出场那一刻的威胁等级抽种类）
func _spawn_mob() -> void:
	var mid := mid_boss_up()
	_norm = true
	var ne := spawn_enemy(pick_type(), _mid_clear_pos(edge_pos()) if mid else edge_pos())
	_norm = false
	n_mob += 1
	# 6 分钟后一部分海嗣直接以进化体出现（数量不变，质量提升）；中期 Boss 在场时概率 × spawn/mid_evo_mult
	if not ne.elite and ne.ai != "static" and g.rng_spawn.randf() < D.THREAT[g.threat].get("evo", 0.0) * (2.0 if g.ending == "deep" else 1.0) * (Bal.v("spawn/mid_evo_mult", 1.0) if mid else 1.0):
		g.enemies_sys.evolve(ne)
	if mid:
		ne.dmg *= Bal.v("spawn/mid_mob_dmg", 1.0)   # 中期 Boss 在场时刷出的普通怪伤害（招式与杂兵叠加，10-29）；Boss 倒下后这批怪保持原倍率
	if g.ending == "resolve" and g.t >= 520.0:
		ne.weak = ""
	if owed > 0 and not ne.elite and str(D.ENEMIES.get(str(ne.type), {}).get("role", "")) == "":
		_merge_apply(ne)   # 硬上限合并欠账（docs/50 §26.10）：进化之后再乘，进化重设生命也不会把吸收的量冲掉


## 同屏普通怪存活上限（docs/50 §15 B，用户 10-14 批准「同屏普通怪存活上限 120」；balance.json enemy/alive_cap，0 = 关 = 原行为）。
## 计入上限的「普通怪」：活着的非 Boss、非精英、非宝箱 / 祭坛、非友方、非事件怪（normal_count）；大群、威胁上升那一小波、Boss 召唤、
## 分裂 / 剧本刷怪照算进存活数，但它们自己不排队、照原时机出（包围圈、招式、剧本要完整）。
## 到上限时不删怪：普通刷怪（刷怪率累积出的每一只）进先进先出队列，有空位（normal_count < 上限）时按先后放出；排满 enemy/alive_cap_wait 秒
## （缺省 10）的不再等空位、直接出（保底：后期击杀速度跟不上刷怪率时，硬上限的队列会越排越长、永远排不完，见 docs/50 §15）。
## 种类 / 位置 / 进化在放出那一刻按原来的同一段代码抽，经验 / 掉落随怪本身。没到上限时同一帧进队同一帧放出，随机数次序与原来相同。
## 原来就会「不刷」的两种情况照旧作废、不排队：Boss 在场的存活杂兵余量（boss_mob_room）用完、全场到 max_alive（计入 drop_room）；
## 最终 Boss 停刷（final/stop_mobs）时，登场前还在排队的那些按停刷的规则作废（停刷本来就把累积扣掉不刷），计入 drop_final
var final_at := -1.0
var q_t := PackedFloat64Array()   # 排队中的普通刷怪：进队时的游戏时间（先进先出）
var n_mob := 0                    # 普通刷怪实际刷出的只数（含推迟后放出的）
var q_stat := {"queued": 0, "deferred": 0, "wait_sum": 0.0, "wait_max": 0.0, "q_peak": 0, "drop_final": 0, "drop_room": 0, "forced": 0, "merged": 0, "merge_spawns": 0}
## 硬上限合并（docs/50 §26.10，用户 10-25「同屏怪物上限可以修改，那还是得修改怪物的数值」）：普通怪已到 enemy/alive_hard（> 0 才开）时，
## 队列里的普通刷怪立刻不刷（不再排队等空位——10-25 本地两 seed：排队推迟本身让压力明显变小，机器人从 7–8 分钟阵亡变成撑到最后），记进 owed；之后每刷出一只普通怪（role 为空）吸收 a = min(owed, enemy/merge_max) 只：
## 生命 / 潮盾 × (1 + a)^enemy/merge_hp_exp（缺省 1 = 血量池不变）、经验 / 击杀权重 dk × (1 + a)（经验、灯油与掉率期望都和「多刷 a 只」相同），伤害 × (1 + a)^enemy/merge_dmg_exp
## （缺省 0.5，同怪物密度的伤害指数：只数少了、贴身次数少，单发不按只数等比放大）。体型、速度、画面不变
var owed := 0
var q_waits := PackedFloat32Array()   # 每只推迟出场的等待秒数（只在测试参数下记，用于分布）
var q_samp := PackedInt32Array()
var q_samp710 := PackedInt32Array()
var _samp_s := -1


func alive_cap() -> int:
	var v := _plat_knob("alive_cap")
	return v if v > 0 else auto_cap


## 普通怪硬上限（docs/50 §26.10）：强制放出时普通怪已到这个数就合并进后来的怪（owed），0 = 不合并（原行为：排满就放）
func alive_hard() -> int:
	var v := _plat_knob("alive_hard")
	return v if v > 0 else auto_cap


## 同屏上限（手机网页开局就开，game.mobile_cap，docs/50 §30.6；0 = 没开）：上限与硬上限都取它，合并补偿照 balance.json（§26.13）
var auto_cap := 0


## 同屏上限按平台单独覆盖（enemy/<键>_web，缺省 0 = 不覆盖，桌面 / 网页同一套）
func _plat_knob(key: String) -> int:
	if OS.has_feature("web"):
		var w := int(Bal.v("enemy/%s_web" % key, 0.0))
		if w > 0:
			return w
	return int(Bal.v("enemy/" + key, 0.0))


## 刷出的普通怪吸收合并欠账（见 owed）
func _merge_apply(e: Dictionary) -> void:
	if owed <= 0:
		return
	# 经验 / 击杀权重把欠账一次吸收完（总量守恒，10-26：新版大群下每只只吸 2 只跟不上，一局欠 500 多只的经验）；生命 / 伤害只按至多 merge_max 只放大
	var all: int = owed
	var a: int = mini(owed, int(Bal.v("enemy/merge_max", 2.0)))
	owed = 0
	q_stat.merge_spawns += 1
	var m := 1.0 + float(a)
	var mx := 1.0 + float(all)
	var hm: float = pow(m, Bal.v("enemy/merge_hp_exp", 1.0))   # 生命指数（10-26 第二轮）：1 = 血量池不变；< 1 = 合并怪更薄（10-25 云端：×2–×3 血让范围攻击收益掉、反而变难）
	e.hp *= hm
	e.maxhp *= hm
	e.shield_hp *= hm
	e.xp *= mx
	e.dmg *= pow(m, Bal.v("enemy/merge_dmg_exp", 1.0))
	e["dk"] = float(e.get("dk", 1.0)) * mx
	e["merged"] = all


## 排队保底（enemy/alive_cap_wait 秒，0 = 不保底）：排满这么久的普通刷怪不再等空位，直接出（可短暂超过上限）
func alive_cap_wait() -> float:
	return Bal.v("enemy/alive_cap_wait", 10.0)


func normal_count() -> int:
	var n := 0
	for e in g.enemies:
		if not e.dead and not e.boss and not e.get("elite", false) and not e.get("chest", false) and not e.get("friendly", false) and str(e.get("event", "")) == "":
			n += 1
	return n


func _release_queue(cap: int, stop: bool, mobs_off: bool) -> void:
	if q_t.is_empty():
		return
	if stop:
		# 最终 Boss 停刷：登场前排的队作废（少量补怪开着时，登场后新进队的照常按补怪上限放）
		var k := 0
		while k < q_t.size() and (mobs_off or q_t[k] < final_at):
			k += 1
		if k > 0:
			q_stat.drop_final += k
			q_t = q_t.slice(k)
		if q_t.is_empty():
			return
	if q_t.size() > int(q_stat.q_peak):
		q_stat.q_peak = q_t.size()
	var nn: int = normal_count()
	var k2 := 0
	var rec: bool = not Cfg.dev_args().is_empty()
	var wmax: float = alive_cap_wait()
	# 有空位就按先后放；排满 wmax 秒的不再等空位（保底：推迟有上限，不会一直排不进去，刷出总数与经验掉落不丢）
	# Boss 在场的存活杂兵余量（boss_mob_room）/ 全场 max_alive 挡住的照原规则作废（原来这两种情况就是不刷），只有存活上限是推迟
	var room: int = boss_mob_room()
	var hard: int = alive_hard()
	while k2 < q_t.size():
		var w: float = g.t - q_t[k2]
		var at_hard: bool = hard > 0 and nn >= hard
		if not at_hard and nn >= cap and not (wmax > 0.0 and w >= wmax):
			break
		k2 += 1
		if room <= 0 or g.enemies.size() >= max_alive():
			q_stat.drop_room += 1
			continue
		if at_hard:
			owed += 1   # 硬上限：这一只立刻不刷（不排队等），生命 / 经验 / 伤害并进之后刷出的普通怪（_merge_apply）
			q_stat.merged += 1
			continue
		if nn >= cap:
			q_stat.forced += 1
		room -= 1
		nn += 1
		q_stat.queued += 1
		if w > 0.0:
			q_stat.deferred += 1
			q_stat.wait_sum += w
			q_stat.wait_max = maxf(float(q_stat.wait_max), w)
			if rec:
				q_waits.append(w)
		_spawn_mob()
	if k2 > 0:
		q_t = q_t.slice(k2)


## 刷怪队列统计（--balance 结束时 autotest 打 SPAWNQ 行）：放出 / 推迟只数、等待分布、队列峰值、结束时还在排的
func queue_report() -> Dictionary:
	var w: Array = Array(q_waits)
	w.sort()
	var pc := func(q: float) -> float: return snappedf(float(w[mini(w.size() - 1, int(q * (w.size() - 1) + 0.5))]), 0.01) if not w.is_empty() else 0.0
	var hist := {"<1s": 0, "1-3s": 0, "3-10s": 0, "10-30s": 0, ">=30s": 0}
	for x in w:
		var b: String = "<1s" if x < 1.0 else ("1-3s" if x < 3.0 else ("3-10s" if x < 10.0 else ("10-30s" if x < 30.0 else ">=30s")))
		hist[b] += 1
	return {"cap": alive_cap(), "spawned": n_mob, "queued": q_stat.queued, "deferred": q_stat.deferred, "pending_end": q_t.size(),
		"q_peak": q_stat.q_peak, "drop_final": q_stat.drop_final, "drop_room": q_stat.drop_room, "forced": q_stat.forced, "hard": alive_hard(), "merged": q_stat.merged, "merge_spawns": q_stat.merge_spawns, "owed_end": owed, "wait_cap": alive_cap_wait(), "wait_mean": snappedf(float(q_stat.wait_sum) / maxf(1.0, float(q_stat.deferred)), 0.01),
		"alive_420_med": _pct_i(q_samp, 0.5), "alive_420_p95": _pct_i(q_samp, 0.95), "alive_420_max": _pct_i(q_samp, 1.0),
		"density": density(), "alive_710_med": _pct_i(q_samp710, 0.5), "alive_710_p95": _pct_i(q_samp710, 0.95), "alive_710_max": _pct_i(q_samp710, 1.0),
		"wait_p50": pc.call(0.5), "wait_p90": pc.call(0.9), "wait_p99": pc.call(0.99), "wait_max": snappedf(float(q_stat.wait_max), 0.01), "hist": hist}


func _pct_i(a: PackedInt32Array, q: float) -> int:
	if a.is_empty():
		return 0
	var b: Array = Array(a)
	b.sort()
	return int(b[mini(b.size() - 1, int(q * (b.size() - 1) + 0.5))])


## 是不是结局的最终 Boss（偏执泡影 / 最后的骑士 / 伊莎玛拉 / 伊祖米克，按 waves.json 的结局表）；其余 Boss 都是中期 Boss
## 按类型记住（docs/50 §54）：后期每帧问五十多次，结局表读进来以后不变；换了主题 / 换了表（不是同一份字典）就重记
static var _fin := {}
static var _fin_src = null

func is_final_boss_type(type: String) -> bool:
	if not is_same(_fin_src, D.ENDINGS):
		_fin_src = D.ENDINGS
		_fin = {}
	var r = _fin.get(type)
	if r == null:
		r = _is_final_boss_type(type)
		_fin[type] = r
	return r


func _is_final_boss_type(type: String) -> bool:
	for k in D.ENDINGS:
		if str(D.ENDINGS[k].get("boss", "")) == type:
			return true
		if type in D.ENDINGS[k].get("boss_group", []):
			return true   # 12-22 docs/448 第三步补充 B17：双 Boss 结局的另一位（萨米终始的路加萨尔古斯）也是最终 Boss（血量 / 停刷 / 破绽字 / 金环同哈兰）；目前只有这一个结局写 boss_group
	return false


## 双 Boss 结局（ENDINGS.boss_group）里 type 所在的那一组；不在任何组里返回 []（12-22 docs/448 二次复核 twin:F1：音乐二段按两王合计血量判）
func final_group(type: String) -> Array:
	for k in D.ENDINGS:
		var grp: Array = D.ENDINGS[k].get("boss_group", [])
		if type in grp:
			return grp
	return []


## 普通怪移速加成（用户 10-28：队长基础移速 150 → 165 的同时普通怪 +5%）：基础移速 ≥ enemy/spd_gain_below（90）的快怪（狂奔者 / 收割者 / 裂变体）不加，Boss 不动；1 = 关
func _spd_gain(base_spd: float, role: String) -> float:
	if role == "boss" or base_spd >= Bal.v("enemy/spd_gain_below", 90.0):
		return 1.0
	return Bal.v("enemy/spd_gain", 1.05)


func new_enemy(type: String, pos: Vector2) -> Dictionary:
	if not D.ENEMIES.has(type):   # 别的主题的怪名写死在公用代码里：打包版读不到会整个退出，换成本主题最普通的那种（12-29）
		push_warning("没有这种怪：%s" % type)
		type = str(D.CAP_FALLBACK.early)
	var d: Dictionary = D.ENEMIES[type]
	var role: String = d.get("role", "")
	g.ensure_enemy_tex(d.tex)   # 网页版推迟加载的贴图在这里补读（桌面版名单为空，直接返回）；要在下面查 tex_* 变体之前
	g.ensure_white(d.tex)   # 手机网页白剪影按需建（其余平台开局已建，直接返回）

	# 生命曲线：前 8 分钟线性到 ×4.4，之后放缓（后期靠进化体与远程比例提升压力，而不是堆血）
	# 曲线参数见 data/balance.json enemy 段（docs/27 §4）
	var hpm: float = g.combat.enemy_hp_time_mult() * float(g.dmod.enemy_hp)
	# 最终 Boss 在场时新刷的杂兵（含大群、Boss 召唤物）改用 dmod.boss_fight_enemy_hp（-1 = 跟 enemy_hp 走）；已在场的不回溯改血
	# （docs/38 §8.5：Ⅷ 杂兵血 ×1.7 把干员输出吸走，泡影 on_boss 只有标准档的 1/3）
	var bf: float = g.combat.enemy_knob("boss_fight_enemy_hp", -1.0)   # difficulty/<档>/ 优先，其次 enemy/boss_fight_enemy_hp
	if bf >= 0.0 and role != "boss" and g.final_boss != null and not g.final_boss.dead:
		hpm = g.combat.enemy_hp_time_mult() * bf
	var dmm := float(g.dmod.enemy_dmg)
	var dmg_t: float
	if DmgCurve.enabled():
		# 一条按时间的伤害曲线（docs/194，用户 10-29）：池平均一下伤害严格沿 dmg_curve/knots 走；旧的多段加成（dmg_div / early / late_cap / gain / trim_early_dmg）不再叠
		dmg_t = DmgCurve.mult(g.t, g.threat)
	else:
		dmg_t = 1.0 + minf(g.t, Bal.v("enemy/dmg_knee", 480.0)) / Bal.v("enemy/dmg_div", 340.0)
		# 前期敌人伤害加成（用户 9/27 前 3 分钟方案 A，数值旋钮，缺省 1.0 = 不变）：开局 ×enemy/dmg_early，到 enemy/dmg_early_until 秒线性回到 ×1。
		# 只作用于普通怪和精英（Boss 在下面另算 e.dmg，不吃 dmg_t）；敌弹、抛石、冲击环、自爆、预警招式都按 e.dmg 算，自动跟上
		dmg_t *= lerpf(Bal.v("enemy/dmg_early", 1.3), 1.0, clampf(g.t / maxf(1.0, Bal.v("enemy/dmg_early_until", 240.0)), 0.0, 1.0))
		# 后期敌人伤害（用户 10-01「后期怪物攻击力轻微上调」，数值方案 a）：dmg_late_start 秒起，按 dmg_late_div 秒涨 1.0 的斜率叠加，最多 +dmg_late_cap。
		# dmg_late_cap 可按难度档覆盖（difficulty/<档>/dmg_late_cap，-1 = 跟 enemy 段）；代码缺省 0 = 现行为
		var late_cap: float = g.combat.enemy_knob("dmg_late_cap", 0.0)
		if late_cap > 0.0:
			dmg_t += minf(maxf(g.t - Bal.v("enemy/dmg_late_start", 420.0), 0.0) / maxf(1.0, Bal.v("enemy/dmg_late_div", 900.0)), late_cap)
		# 危险感回调（用户 10-28）：开局到 enemy/dmg_gain_from 秒 ×dmg_gain_early，之后 ×dmg_gain_late；Boss 不吃，1 = 关
		if role != "boss":
			dmg_t *= Bal.v("enemy/dmg_gain_early", 1.15) if g.t < Bal.v("enemy/dmg_gain_from", 300.0) else Bal.v("enemy/dmg_gain_late", 1.0)
	next_id += 1
	var e := {
		"id": next_id, "type": type, "name": d.name, "tex": d.tex, "pos": pos,
		"hp": d.hp * hpm * g.enemy_hp_mult, "maxhp": d.hp * hpm * g.enemy_hp_mult,
		"spd": d.spd * _spd_gain(d.spd, role) * g.rng_spawn.randf_range(0.9, 1.1) * D.THREAT[g.threat].get("spd", 1.0), "dmg": d.dmg * dmg_t * dmm * g.enemy_dmg_mult * Bal.v("enemy/dmg_x_" + D.base_type(type), 1.0),   # 进阶型按基础型的系数（只改生命和行为，docs/425 §12.31）
		"r": d.r, "r0": d.r, "xp": d.xp, "age": 0.0,
		"evo": false, "elite": role == "elite", "boss": role == "boss", "stun": 0.0,
		"kb": Vector2.ZERO, "flash": 0.0, "squash": 0.0, "slow": 0.0, "jhit": 0.0, "dead": false, "bt": 0.0, "fx": 1.0,
		"ai": d.ai, "range": d.get("range", 0.0), "cd": d.get("cd", 0.0) * g.enemy_cd_mult, "cdt": g.rng_spawn.randf() * d.get("cd", 1.0),
		"frost": d.get("frost", 0.0), "corrode": d.get("corrode", 0.0), "nerve": d.get("nerve", 0.0), "def": float(d.get("armor", 1.0)), "set_t": 0.0, "set_done": false,
		"chest": false, "hidden": false, "invuln": false, "friendly": false, "hits": 0, "phase": 1, "charge": 0.0, "feed": false,
		# 状态字段统一在此初始化（Boss 招式 / 假死 / 冲刺 / 流血），避免各处 get() 默认值不一致
		"coma": false, "wind": 0.0, "pose": 0.0, "pose_max": 0.0, "haste": 0.0, "air": 0.0, "channel": 0.0,
		"dash_t": 0.0, "dash_w": 0.0, "nova_w": 0.0, "burst_w": 0.0, "burst_cd": 0.0, "bleed": 0.0, "bleed_t": 0.0, "mv_until": 0.0, "dpos": pos,
		# 贴图变体在生成时查一次，绘制时不再每帧拼字符串
		"tex_move": g.tex.get(d.tex + "_move") != null, "tex_feign": g.tex.get(d.tex + "_feign") != null, "tex_attack": g.tex.get(d.tex + "_attack") != null,
		"tex_charge": g.tex.get(d.tex + "_charge") != null, "tex_death": g.tex.get(d.tex + "_death") != null,
		"weak": d.get("weak", ""),
		"aggro": Vector2.INF, "corr_t": 0.0, "corr_dmg": 0.0,
		# V8 新敌人（enemy_ai.gd）：自爆鼓胀 / 休眠与唤醒 / 狂暴与铺痕 / 光环计时 / 小怪攻击帧条
		"blast_w": 0.0, "dormant": bool(d.get("dormant", false)), "wake_t": 0.0, "enraged": false, "trail_t": 0.0, "aura_t": 0.0, "atk_until": 0.0,
		"affix": "", "shield_hp": 0.0,   # 后期词条（甲壳 / 潮盾，roll_affix）
		"extra_next": g.t + float(d.get("extra", {}).get("first_delay", 3.0)) + (float(next_id % 5) * 0.1 if d.get("extra", {}).has("first_delay") else float(next_id % 7) * 0.43),
	}
	roll_affix(e)
	if tmpl_keys.is_empty():
		tmpl_keys = e.keys()   # 字段模板（check_enemy 用）：取字面量本身，不含下面按类型追加的字段
	if _norm and role == "" and density() != 1.0:
		_dens_apply(e)
	if _norm and role == "" and d.has("hp_late"):
		_late_hp_apply(e, float(d.hp_late))
	if _norm and role == "":
		_trim_apply(e)
	if _norm and d.has("tier_cap"):
		var th: float = DmgCurve.tier_k("tier_hp", g.t, g.threat) * Bal.v("enemy/tier_hp_scale", 1.0)   # 分级调整（docs/158 §6）：中后段换进来的高阶怪生命打折，三段生命池不变
		e.hp *= th
		e.maxhp = e.hp
		e.dmg *= DmgCurve.tier_k("tier_dmg", g.t, g.threat) * Bal.v("enemy/tier_dmg_scale", 1.0)   # 同上，单只伤害打折（高阶接触伤害是普通怪的 1.5–3 倍，只数多了以后中后段死亡集中）；换档后 enemy/tier_ramp 秒内渐入（docs/335 §7），dmg_curve/norm_full 时平均伤害已在归一化里扣回，这里只定相对强弱
	if _norm and (role == "" or role == "elite") and escale() != 1.0:
		e.r *= escale()   # 怪物体型：判定半径 × scale，r0 不动，画面缩放 enemy_scale = PX × r / r0 跟着放大
		e["sc"] = escale()
	if e.elite:
		e.hp *= Bal.v("enemy/elite_hp_mult", 7.0)
		e.maxhp = e.hp
		e.xp *= Bal.v("enemy/elite_xp_mult", 10.0)
		e.dmg *= Bal.v("enemy/elite_dmg_mult", 1.3)
	if e.boss:
		# Boss 吃削血藏品（镶金骨骰 / 黑夜呢喃 / 大静谧）最多 -20%（docs/42 §3.3：原来全额生效，2 件以上时 Boss 9 秒被秒）
		e.hp = d.hp * (1.0 + g.t / Bal.v("enemy/boss_hp_time_div", 600.0)) * float(g.dmod.boss_hp) * maxf(Bal.v("boss/hp_mult_floor", 0.8), g.enemy_hp_mult)
		# Boss 血量旋钮（数值会话在 balance.json 的 boss 段填）：中期 / 最终各一个总倍率，另有每只 Boss 单独的倍率；缺省都是 1.0
		e.hp *= Bal.v("boss/hp_final" if is_final_boss_type(type) else "boss/hp_mid", 1.0) * Bal.v("boss/hp_x_" + type, 1.0)
		if Bal.v("growth/late_shape", 0.0) > 0.0:
			e.hp *= Bal.v("shape_lv/comp_boss_hp", 1.0)   # 后期形状原型的难度补偿（docs/248）
		if not is_final_boss_type(type) and type != "carmen":
			e.hp *= float(g.dmod.get("mid_boss_hp", 1.0))   # 按档只乘中期 Boss 的血（深潮抵消 hp_mid 加血，docs/335 §8；卡门本来没加血）
		if is_final_boss_type(type):
			e.hp *= float(g.dmod.get("final_boss_hp", 1.0))   # 按档只加最终 Boss 的血（停刷补偿，docs/38 §8.14；缺省 1.0）
		e.maxhp = e.hp
		e.spd = d.spd
		e.dmg = d.dmg * dmm * float(g.dmod.boss_dmg) * g.enemy_dmg_mult * Bal.v("boss/dmg_x_" + type, 1.0)   # 单只 Boss 伤害旋钮（缺省 1.0，同 hp_x_<id>）
		if Bal.v("growth/late_shape", 0.0) > 0.0:
			e.dmg *= Bal.v("shape_lv/comp_boss_dmg", 1.0)   # 后期形状原型的难度补偿（docs/248）
		g.combat.gate_init(e, type)   # 阶段卡点与每幕最短时长（docs/38 §1.3）
	if type == "pocket":
		e.burst_at = e.maxhp * (2.0 / 3.0)   # 节点 66% / 33%（enemies.gd 囊海爬行者）
	if type == "ishar":
		# 人形可受伤（boss/ishar_p1_hit，10-28）：不再标友方 / 无敌，治疗与充能仍走 IsharEncounter（enemies.gd 看 ishar_p1）
		e.ishar_p1 = Bal.v("boss/ishar_p1_hit", 1.0) > 0.0
		e.friendly = not e.ishar_p1
		e.invuln = not e.ishar_p1
	if type == "izumik":
		e.hp = e.maxhp * 0.35
		e.invuln = true
	if d.has("ammo"):
		e.ammo = d.ammo
		e.reload_t = 20.0
		e.channel = 0.0
	return e


## 怪物密度（docs/50 §16，用户 10-14「提高怪物血量和数值，削减同屏数量」「60只左右是不是比较合理的上限」，性能试验）：
## balance.json enemy/density = k（缺省 1.0 = 原行为，同 seed 逐行相同）。k < 1 时：
##   只数：普通刷怪率、大群只数、威胁上升那一小波只数 × k（后两者用各自的累计余数取整，不耗 g.rng）；
##         同屏 / Boss 在场的存活杂兵上限（max_alive、boss/final_mob_cap、final/trickle_cap）与同种上限（pick_type 的 caps）同比 × k；
##   单只（只对这三条路径刷出的普通怪，role 为空；精英 / Boss / 事件 / 剧本 / Boss 召唤 / 友方不动）：生命、潮盾、经验 ÷ k，
##         接触 / 子弹 / 招式伤害（都从 e.dmg 算）÷ k^density_dmg_exp（缺省 1）；e.dk = 1/k 记在敌人上，
##         击杀时灯油量、磁铁 / 回复药剂掉率、部件削血、击杀回复 / 252 的击杀权重按 dk 放大（combat.kill、relic_fx.on_kill），总量期望不变。
##   体型、速度、画面、击退 / 控制都不变。
## 怪物体型（docs/50 §16，用户 10-14「普通小怪能不能大一点」）：enemy/scale = s（缺省 1.0 = 不变）。上面三条普通刷怪路径、精英刷怪（含箱形恐鱼现形）
## 刷出的普通怪 / 精英：判定半径 e.r × s（受击 / 接触 / 分离 / 吞噬都按 e.r），e.r0 不动，所以两条绘制路径（缓存 / 原路径）的缩放 PX × r / r0 同步 × s；
## 影子、头顶标记、弱点、击杀爆点、溶解都按 e.r 走；e.sc = s 记在敌人上（死亡帧条按它放大、击杀顿帧 / 音高按原体型判）。Boss / 召唤物 / 友方 / 事件不动
var _norm := false      # 本次 spawn_enemy 是不是普通刷怪 / 大群 / 威胁上升小波 / 精英刷怪（密度只对其中 role 为空的普通怪，体型对普通怪与精英）
var _dacc := {}         # 各渠道的累计余数（"horde" / "threat"）


func density() -> float:
	return Bal.v("enemy/density", 0.4) * g.onboard.dens_k()   # 引导局（docs/219）× onboard/density，其余恒 1


func escale() -> float:
	return Bal.v("enemy/scale", 1.5)


## 只数 × 密度，按渠道累计余数取整（density 1 时原样返回）
func dens_count(n: int, ch: String) -> int:
	var k := density()
	if k == 1.0:
		return n
	var f: float = float(n) * k + float(_dacc.get(ch, 0.0))
	var m := int(floor(f))
	_dacc[ch] = f - float(m)
	return m


## 上限 × 密度（四舍五入，至少 1；density 1 时原样返回）
func dens_cap(c: int) -> int:
	var k := density()
	if k == 1.0 or c <= 0:
		return c
	return maxi(1, roundi(float(c) * k))


func _dens_apply(e: Dictionary) -> void:
	var inv := 1.0 / density()
	# 单只生命 × (1/k)^density_hp_exp（缺省 1 = 总血量池不变；< 1 = 单只更薄、总血量池 × k^(1−exp)，用户 10-14「普通小怪 1–2 下打死」，docs/50 §16.9）
	var hpm: float = pow(inv, Bal.v("enemy/density_hp_exp", 0.75))
	e.hp *= hpm
	e.maxhp *= hpm
	e.shield_hp *= hpm
	e.xp *= inv
	e.dmg *= pow(inv, Bal.v("enemy/density_dmg_exp", 0.5))
	e.normal_scale = e.get("normal_scale", Vector3.ONE) * Vector3(hpm, pow(inv, Bal.v("enemy/density_dmg_exp", 0.5)), inv)
	e["dk"] = inv


## 后期按类型抬血（docs/116 §6，10-21 用户「全程秒杀有点无聊」）：普通刷出的该类型单只生命 / 潮盾在 enemy/hp_late_t0 → t1 秒间
## 从 ×1 线性升到 ×hp_late（enemies.json 按类型写，缺省不写 = 不变），之后保持。经验、伤害不变（加血不加经验，避免「加血变易」）；
## 精英 / Boss / 召唤 / 事件不吃
## 普通怪前后期微调（用户 10-25「后期小怪血量稍高、略降；前期小怪伤害和血量略提」）：
## 0 → trim_early_until 秒生命 / 伤害 × trim_early_hp / trim_early_dmg，其后 trim_early_fade 秒线性回到 ×1；
## trim_late_t0 → t1 秒生命从 ×1 线性降到 × trim_late_hp。只作用于普通怪（role ""），精英 / Boss / 友方 / 事件不动
## trim_all_hp：全程普通怪生命再乘（10-29 整局校准用，缺省 1）
func _trim_apply(e: Dictionary) -> void:
	var f: float = Bal.v("enemy/trim_all_hp", 1.0)
	var fd := 1.0
	var u: float = Bal.v("enemy/trim_early_until", 180.0)
	var k := 1.0 - clampf((g.t - u) / maxf(1.0, Bal.v("enemy/trim_early_fade", 60.0)), 0.0, 1.0)
	f *= lerpf(1.0, Bal.v("enemy/trim_early_hp", 1.08), k)
	if not DmgCurve.enabled():
		fd *= lerpf(1.0, Bal.v("enemy/trim_early_dmg", 1.08), k)   # 曲线开时伤害只走 dmg_curve（docs/194）
	var t0: float = Bal.v("enemy/trim_late_t0", 420.0)
	var t1: float = Bal.v("enemy/trim_late_t1", 480.0)
	f *= lerpf(1.0, Bal.v("enemy/trim_late_hp", 0.92), clampf((g.t - t0) / maxf(1.0, t1 - t0), 0.0, 1.0))
	if f != 1.0:
		e.hp *= f
		e.maxhp *= f
		e.shield_hp *= f
	e.dmg *= fd
	e.normal_scale = e.get("normal_scale", Vector3.ONE) * Vector3(f, fd, 1.0)


func _late_hp_apply(e: Dictionary, mult: float) -> void:
	var t0: float = Bal.v("enemy/hp_late_t0", 240.0)
	var t1: float = Bal.v("enemy/hp_late_t1", 360.0)
	var f := lerpf(1.0, mult, clampf((g.t - t0) / maxf(1.0, t1 - t0), 0.0, 1.0))
	e.hp *= f
	e.maxhp *= f
	e.shield_hp *= f
	e.normal_scale = e.get("normal_scale", Vector3.ONE) * Vector3(f, 1.0, 1.0)


## 大群「慢慢来」（docs/150，10-25 用户：不要整圈像平移飘过来）：每只怪速度散布 ±horde_spd_spread、分 horde_batches 批先后出发（批间 horde_batch_gap 秒 + 每只 0–horde_jitter 秒抖动），
## 走动时左右摆 ±horde_wob_deg 度（频率 horde_wob_f，相位各不相同），离队长 horde_wob_r 内摆幅逐渐收到 0、自然聚拢成圈（run/enemies.gd 读 e.wob）。
## 围猎型（hunt=true）：批数 / 批间隔用 horde_hunt_batches / horde_hunt_batch_gap，入场速度 × horde_hunt_rush（慢慢收拢，进到 horde_rush_r 内回正常速度）。
## 随机只用 g.rng_spawn（同 seed 可复现）
func _horde_loose(he: Dictionary, hunt: bool) -> void:
	var sp: float = Bal.v("enemy/horde_spd_spread", 0.15)
	if sp > 0.0:
		he.spd *= 1.0 + g.rng_spawn.randf_range(-sp, sp)
	var nb: int = int(Bal.v("enemy/horde_hunt_batches" if hunt else "enemy/horde_batches", 1.0))
	if nb > 1:
		var b: int = g.rng_spawn.randi() % nb
		# 出发延迟写 depart_t（docs/158）：原来借用收割者的 wake_t，而 wake_t 只在收割者的招式里倒计时，其他怪永远走不完、一直站在原地
		he["depart_t"] = maxf(float(he.get("depart_t", 0.0)), 0.0) + b * Bal.v("enemy/horde_hunt_batch_gap" if hunt else "enemy/horde_batch_gap", 0.8) + g.rng_spawn.randf() * Bal.v("enemy/horde_jitter", 0.4)
	var wd: float = Bal.v("enemy/horde_wob_deg", 22.0)
	if wd > 0.0:
		he["wob"] = [deg_to_rad(wd) * g.rng_spawn.randf_range(0.6, 1.0), Bal.v("enemy/horde_wob_f", 1.6) * g.rng_spawn.randf_range(0.7, 1.3), g.rng_spawn.randf() * TAU]
	if hunt:
		he["rush"] = Bal.v("enemy/horde_hunt_rush", 0.9)


## 画面对角线一半（世界坐标）：围猎型大群的出生半径按它算
## 按名义镜头倍率换算，不读实时画布变换：镜头缩放每个引擎帧按真实时间走（cam_fx.punch 等），批跑一帧跑 8 步模拟，
## 读实时变换会让同 seed 的出生半径随机器快慢变、整局分叉（10-30 查明，docs/36 §7.7）
func _view_half_diag() -> float:
	return (g.get_viewport_rect().size / maxf(0.01, Cfg.battle_zoom())).length() * 0.5


## 本次大群的编成（data/waves.json，EA 1.1 大群混编）：威胁等级写了 horde_mix 就从中随机抽一套（g.rng，同 seed 可复现），
## 和上一次大群同名时换下一套，不连着来两次一样的；没写就沿用旧格式 horde（主体列表）。
## 编成 = body 主体（按列表循环填满）+ extra 特种（远程 / 冲锋 / 坦克按比例混入）
func horde_mix() -> Dictionary:
	var tr: Dictionary = D.THREAT[g.threat]
	var mixes: Array = tr.get("horde_mix", [])
	if mixes.is_empty():
		return {"name": "", "body": tr.horde, "extra": []}
	var i := g.rng_spawn.randi() % mixes.size()
	if mixes.size() > 1 and not g.horde_log.is_empty() and str(g.horde_log[g.horde_log.size() - 1].get("mix", "")) == str(mixes[i].name):
		i = (i + 1) % mixes.size()
	return mixes[i]


## 把编成展开成 n 个刷怪位 {id, u 包围圈上的位置 0–1, dr 半径偏移}。特种先排（刷怪上限截断时先截主体）。
## extra 每项：id、pct 占总数比例（四舍五入后夹在 min–max）、at 站位：
##   ring 沿整圈均匀分布 / back 均匀分布且靠后 90（远程站后排）/ front 靠前 70（慢速坦克顶在前面）/ pack 挤在一段弧上成群冲来
## 特种合计最多占一半，主体至少一半，保证「大群」仍是一大群
func horde_plan(mix: Dictionary, n: int) -> Array:
	var out: Array = []
	var body: Array = mix.get("body", D.THREAT[g.threat].horde)
	var room := n / 2
	var ei := 0
	for ex in mix.get("extra", []):
		var k := clampi(roundi(n * float(ex.get("pct", 0.0))), int(ex.get("min", 0)), int(ex.get("max", 99)))
		k = mini(k, room)
		room -= k
		var at: String = ex.get("at", "ring")
		var dr := {"back": 90.0, "front": -70.0}.get(at, 0.0) as float
		# 不同特种错开一点角度，免得和上一种叠在同一个方位
		var off := 0.37 * ei
		var pc := g.rng_spawn.randf_range(0.15, 0.85) if at == "pack" else 0.0
		for j in k:
			var u: float
			if at == "pack":
				u = clampf(pc + (j - (k - 1) * 0.5) * 0.025, 0.0, 1.0)
			else:
				u = fposmod((j + 0.5 + off) / k, 1.0)
			out.append({"id": ex.id, "u": u, "dr": dr})
		ei += 1
	var nb := n - out.size()
	var rp: float = Bal.v("enemy/horde_runner_pct", 0.0)   # 压力型大群（docs/116 §7.4）：主体里按比例换成壳海狂奔者（快怪），均匀穿插
	var racc := 0.0
	var rleft := maxi(0, nb - (n - n / 2))   # 换成狂奔者后主体仍 ≥ 一半
	for i in nb:
		var bid: String = body[i % body.size()]
		racc += rp
		if racc >= 1.0 and rleft > 0:
			rleft -= 1
			racc -= 1.0
			bid = "runner"
		out.append({"id": bid, "u": (i + 0.5) / nb, "dr": 0.0})
	return out


func spawn_enemy(type: String, pos: Vector2) -> Dictionary:
	var e := new_enemy(adv_swap(type), pos)
	# 休眠的敌人（钵海收割者）从屏幕外刷出来就看不到了：改放到主控周围 330–480 的海床上当伏兵；大群里的会在刷出后唤醒
	if e.dormant and pos.distance_to(g.ppos) > 700.0:
		e.pos = g.map.push_out(g.ppos + Vector2.from_angle(g.rng_spawn.randf() * TAU) * g.rng_spawn.randf_range(330.0, 480.0), e.r)
	if g.foe != null:
		g.foe.on_enemy_spawned(e)   # 主题（萨米）：坍缩范式改生命 / 移速（docs/394 §2）
	g.enemies_sys.admit(e)   # 唯一出生口（docs/101 B5）：槽位 + id 表
	FoeRise.born(g, e)   # 刷在镜头里的从水里（萨米从雪里）冒出来，不凭空出现（纯画面）
	check_enemy(e, type)
	return e


## 危机合约「进阶杂兵」（docs/425 §12.30）：有进阶型的基础型按 balance enemy/adv_frac 换掉（Ⅰ 1/3、Ⅱ 全部）。
## 用独立随机流 g.rng_adv（不碰 rng_spawn，同种子配对的刷怪序列不变）；全换（≥ 1）时不抽；没开条目时直接返回、一次不抽
func adv_swap(type: String) -> String:
	var a: String = D.ADV_OF.get(type, "")
	if a == "":
		return type
	var f: float = Bal.v("enemy/adv_frac", 0.0)
	if f <= 0.0:
		return type
	if f >= 1.0 or g.rng_adv.randf() < f:
		return a
	return type


## 敌人字典字段校验（2026-09-26，docs/39）：以 new_enemy 的字段为模板，测试运行（带 --xxx 参数）时检查每个加入 g.enemies 的字典；
## 缺字段直接 assert 失败（快检记为 SCRIPT ERROR）。另起炉灶拼敌人字典的地方（如补给箱）最容易漏字段，读到时才报「key 不存在」。
## 导出的正式版不执行 assert。模板在第一次正常刷怪时记下，不为此额外生成敌人（会消耗对局随机数）。
var tmpl_keys: Array = []


func check_enemy(e: Dictionary, where: String) -> void:
	if tmpl_keys.is_empty() or Cfg.dev_args().is_empty():
		return
	var miss: Array = tmpl_keys.filter(func(k): return not e.has(k))
	assert(miss.is_empty(), "敌人字典缺字段（%s）：%s" % [where, ", ".join(miss)])


## 补给箱；约 15% 是伪装的箱形恐鱼
func spawn_chest(pos: Vector2) -> void:
	next_id += 1
	g.enemies_sys.admit({
		"id": next_id, "type": "chest", "name": "补给箱", "tex": "e_chest", "pos": pos, "hp": 22.0, "maxhp": 22.0,
		"event": "",
		"spd": 0.0, "dmg": 0.0, "r": 13.0, "r0": 13.0, "xp": 0.0, "age": 0.0, "evo": false, "elite": false, "boss": false,
		"stun": 0.0, "kb": Vector2.ZERO, "flash": 0.0, "squash": 0.0, "slow": 0.0, "jhit": 0.0, "dead": false, "bt": 0.0, "fx": 1.0,
		"ai": "static", "range": 0.0, "cd": 0.0, "cdt": 0.0, "frost": 0.0, "corrode": 0.0, "nerve": 0.0, "def": 1.0, "set_t": 0.0, "set_done": true,
		"chest": true, "hidden": _mimic_roll(), "invuln": false, "friendly": false, "hits": 0, "phase": 1, "charge": 0.0, "feed": false,
		"coma": false, "wind": 0.0, "pose": 0.0, "pose_max": 0.0, "haste": 0.0, "air": 0.0, "channel": 0.0,
		"dash_t": 0.0, "dash_w": 0.0, "nova_w": 0.0, "burst_w": 0.0, "burst_cd": 0.0, "bleed": 0.0, "bleed_t": 0.0, "mv_until": 0.0, "dpos": pos,
		"tex_move": false, "tex_feign": false, "tex_attack": false, "tex_charge": false, "tex_death": false,
		"weak": "", "aggro": Vector2.INF, "corr_t": 0.0, "corr_dmg": 0.0,   # 与 new_enemy 对齐（check_enemy 查出来的缺口）
		"blast_w": 0.0, "dormant": false, "wake_t": 0.0, "enraged": false, "trail_t": 0.0, "aura_t": 0.0, "atk_until": 0.0,
		"affix": "", "shield_hp": 0.0,
		"extra_next": INF,
	})
	check_enemy(g.enemies[-1], "chest")


## 是否伪装成箱形恐鱼：约 15%；持有补给箱钥匙（docs/57 P17）期间不出。随机数先抽再判断，钥匙不改变 g.rng 的消耗
func _mimic_roll() -> bool:
	var roll: bool = g.rng_spawn.randf() < 0.15
	return roll and g.rfx.rule("chest_keys") <= 0 and D.ENEMIES.has("mimic")   # 主题没有箱形恐鱼（萨米）就不伪装；随机数照抽


## 箱形恐鱼现形
func reveal_mimic(e: Dictionary) -> void:
	_norm = true   # 箱形恐鱼现形算精英刷怪（怪物体型）
	var m := new_enemy("mimic", e.pos)
	_norm = false
	for k in m.keys():
		if k != "id":
			e[k] = m[k]
	e.flash = 0.2
	e.vis_act = "reveal"   # 重画 e_mimic_reveal 现形帧条（纯画面）
	e.vis_t0 = g.t
	if D.ENEMIES["mimic"].has("scream_r"):
		g.eai.start_scream(e, D.ENEMIES["mimic"])   # 现形尖叫（docs/145 §4 A）
	g.vfx.show_banner("箱形恐鱼！")
	g.vfx.add_alert(e.pos + Vector2(0, -30), "伪装！", UI.RED, 20)
	Sfx.play("roar", -2.0, 1.3)
	g.vfx.shake_screen(0.6)
	g.vfx.sparks(e.pos, Vector2.ZERO, Color(1.0, 0.8, 0.4), 14, 260.0)

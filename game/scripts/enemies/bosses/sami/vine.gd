## 纠缠藤蔓（3:30）/ 古老藤蔓（7:00）：主轴与数值 docs/393 §2.5–§2.6，招式照原作改 docs/448 §14（出招由来、改名、逐段加难都在那里），画面 themes/sami/mech/vine_canon.gd。
## 主轴「引火」：环境伤害让它脆弱、受伤 ×2.0（on_env，冰爆虫爆炸同样算，mech_foes.env_blast）。纠缠怕火 = 热泵通道喷出来的熔岩、高能源石虫自爆；古老怕源石 = 踩上活性源石。
## 出招分两条线：主拍 _vbeat（藤臂横抽 / 藤臂直刺 ×2 → 致幻缠绕）；出招组 _groups，一幕「自然之怒 → 纠缠」（古老：大地醒转 → 古根合围）、
## 二幕「自然之怒 → 热泵轮喷」（古老：大地醒转 → 盘根）。位移「破土」每 9 秒一次。
## 常驻：纠缠 = 藤蔓走过的地上裂开熔岩口（_vents_follow：轮着喷、往外抛熔岩团），古老 = 根涌（_root_surge）；两只都留藤痕（_trail）。
## 二幕比一幕难在：横抽接直刺、大招有第二波（从头一波的缝里再翻出来）、熔岩口更多更勤、根涌更密。
## 每条预警带 vc 标记，vine_canon 按它画；身体动作一律脚本点名（pose），场地上自己喷的那些 pose = false。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const LASH_R := 200.0   # 11-28 难度 r3：170 → 200（+18%，覆盖面属数值，协调人授权）
# 弹形按元素分（docs/393 §19、docs/448 §14.4）：断枝 = 从藤臂上甩下来的，土块 = 冻土，熔岩滴 = 热泵口溅出来的
const TWIG := {"bshape": "twig", "bR": 7.0}
const CLOD := {"bshape": "lump", "bR": 6.0}
const CLOD_S := {"bshape": "lump", "bR": 4.5}   # 用户 12-22 定：背景弹用小档——根涌（古老压力层）崩的土块，配 tier 0（bR 4.5 = 小档画面，6 会画得比判定大）
const CLOD_L := {"bshape": "lump", "bR": 8.5, "life": 1.2}   # 12-22 第三步补充 B24：自然之怒自身圈 r150，土块从圈心飞 150 × 1.0 正好停在圈边（重击大弹大半落在已结算的圈里）→ 飞 1.2 秒（180，出圈 ≥30）
const LAVA := {"bshape": "lava", "bR": 6.0}
const LAVA_S := {"bshape": "lava", "bR": 4.5}
const LOB_SEP := 90.0   # §19 #5：同一轮落点圈（r45）互相尽量 ≥ 1 个直径（按地面椭圆距离 ground_d，同圈的判定和画法；_apart 抽 30 次取最远，不保证）


func _old(e: Dictionary) -> bool:
	return e.type == "vine2"


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	if not e.has("vc_in"):   # 登场：从地里拱出来
		e["vc_in"] = g.t
		pose(e, 0.0, "rise")
	if act_i(e) >= 1 and not e.has("vc_act2"):   # 进二幕：抖一下身子，马上砸一次大的
		e["vc_act2"] = g.t
		if not e.get("demo_hold", false) and not e.get("under", false):
			if g.t >= float(e.get("busy_t", 0.0)):
				pose(e, 0.5, "shake")
				e.busy_t = g.t + 0.8
			e.grp = [_h(e)]
			e.grp_i = 1
	e.cd_k = (0.81 if _old(e) else 1.0) * Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 11-26 中期加强：出招间隔倍率；12-03 古老 0.9 → 0.81（中期线 40 / 90 冷却兜底）
	var c: Vector2 = center(e)
	if not _old(e):
		_vents_follow(e)
		_bugs(e, 14.0, 2 if act_i(e) < 1 else 3)   # 12-03 §16.7 协调人：高能源石虫按原作（关卡「自然之怒」）对调到纠缠
	else:
		_root_surge(e)
		_ori(e, dt)   # 12-03 §16.7 协调人选 ①：古老主轴改「活性源石」（结晶虫移除）
	# 抖落余烬 / 源石剥落：脆弱结束自动放（不占出招）
	if e.get("burning", false) and float(e.get("vuln_until", 0.0)) <= g.t:
		e.burning = false
		if act_i(e) >= 1:
			_f_fire(e)
	_trail(e, dt)
	_thorns(e)
	_burrow(e, ready)
	_tick_roots(e)
	_vbeat(e, ready, dist)
	_group_pick(e, ready, dir, dist)


## ---- 活性源石（古老主轴，12-03 §16.7 协调人选 ①）。
## 原作依据：PRTS「ISW-NO 大地醒转」特殊地形「活性源石」——部署在上面的我方干员和经过的敌方单位，每秒受 150 真实伤害，攻击力 +50%、攻速 +50（300 秒）。
## （PRTS 页面没写内部代码；它对应 §1.5 的 tile_infection 是按关卡和效果推断的。）
## 本作：开场在场上铺 4 块活性源石（r 70，两两 ≥220，离藤蔓 / 队长出场点 ≥160），一直在。
##   队长站在上面：全队攻击 ×1.5、攻速 ×1.5，每秒掉 2.5% 最大生命（不致死，最低留 1 点）——站上去换输出；
##   藤蔓站在上面：它的招伤害 ×1.5（dmg_k），每秒掉 0.3% 最大生命，**身上长出源石、变脆（受伤 ×2.0）**，离开 1.5 秒后恢复（docs/448 §14.5，待用户确认）。
##   原来它踩上去只有变强，和原作反着：PRTS 纠缠 / 古老两页都写环境伤害让它脆弱，古老怕的正是「高纯度的源石」。
## 数值换算（2.5% / 0.3% / ×1.5 攻速）和「不致死」是本作拟；反应 = 取舍：站上去换输出；把藤蔓引上去它脆，但它打人也更疼
const ORI_R := 70.0
const ORI_N := 4


func _ori(e: Dictionary, dt: float) -> void:
	if not e.has("ori"):
		var rng: RandomNumberGenerator = g.rng_enemy
		var c: Vector2 = center(e)
		var out: Array = []
		for t in 80:
			if out.size() >= ORI_N:
				break
			var p: Vector2 = g.combat.arena_clamp(c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(140.0, 380.0), 80.0)
			if p.distance_to(e.pos) < 160.0 or p.distance_to(g.ppos) < 160.0:
				continue
			if out.all(func(q): return (q as Vector2).distance_to(p) >= 220.0):
				out.append(p)
		e["ori"] = out
	var me_on := false
	var p_on := false
	for p in e.ori:
		if (p as Vector2).distance_to(e.pos) < ORI_R + float(e.r) * 0.5:
			me_on = true
		if (p as Vector2).distance_to(g.ppos) < ORI_R:
			p_on = true
	e.dmg_k = 1.5 if me_on else 1.0
	e["ori_on"] = me_on   # 画面：藤蔓身上泛源石光
	if me_on and not e.get("coma", false):
		e.hp = maxf(1.0, float(e.hp) - float(e.maxhp) * 0.003 * dt)
		on_env(e, 1.5)
	if p_on:
		# 12-22 docs/448 B5：原来直接改 g.hp，绕过 Boss 2 秒窗 / 终结技充能 / 测试台 / 作战记录；改走 lose_hp（Boss 截断，单独 src），仍不致死（最低留 1 点）
		var lose: float = minf(g.max_hp * 0.025 * dt, g.hp - 1.0)
		if lose > 0.0:
			g.combat.lose_hp(lose, "vine_ori", true)
	if p_on != bool(e.get("ori_p", false)):
		e["ori_p"] = p_on
		if p_on:
			g.rfx._apply_stat("op_atk", "mult", 1.5, "vine_ori")
			g.rfx._apply_stat("op_aspd", "mult", 1.5, "vine_ori")
		else:
			g.stats.remove_source("vine_ori")
			g.sync_stats()


## 高能源石虫（纠缠，12-03 §16.7：原作「自然之怒」同场敌人）：每 iv 秒从队长身边 420 处来 n 只（数值借染污躯壳，外形是原作的石虫：黑壳橙裂纹、死前肚子鼓起来），
## 死后 1 秒自爆（on_crystal：r60，队长 12%，环境伤害 → 藤蔓在范围里脆弱）。玩家要在藤蔓身边打掉虫（借怪）
const BUG_TEX := "e_sami_bslime"


func _bugs(e: Dictionary, iv: float, n: int) -> void:
	if not e.has("bug_t"):
		e.bug_t = g.t + 6.0
		if g.tex.get(BUG_TEX + "_move") == null:
			g._load_enemy_tex(BUG_TEX)
			g.tex[BUG_TEX + "_death"] = g.A.tex(BUG_TEX + "_death")
	if g.t < float(e.bug_t):
		return
	e.bug_t = g.t + iv
	var a0: float = g.rng_enemy.randf() * TAU
	for k in n:
		var p: Vector2 = g.ppos + Vector2.from_angle(a0 + TAU * k / float(n)) * 420.0
		var m: Dictionary = g.spawner.spawn_enemy("husk", p)
		m["crystal_of"] = int(e.id)
		m["tex"] = BUG_TEX
		m["name"] = "高能源石虫"
		for sf in ["move", "feign", "attack", "charge", "death"]:
			m["tex_" + sf] = g.tex.get(BUG_TEX + "_" + sf) != null


## ---- 招式表 [名, 冷却, 最近, 最远, 函数]。名字按原作关卡和技能取（docs/448 §14.2）
func _a() -> Array:
	return ["藤臂横抽", 4.0, 0.0, 220.0, _a_lash]


func _w() -> Array:
	return ["藤臂直刺", 3.0, 0.0, 9999.0, _w_whip]


func _b() -> Array:
	return ["致幻缠绕", 10.0, 0.0, 9999.0, _b_root_force]


func _d(e: Dictionary) -> Array:
	return ["古根合围" if _old(e) else "纠缠", 7.0, 0.0, 9999.0, _d_coil]   # 11-28 r4：冷却 9 → 7


func _g() -> Array:
	return ["盘根", 11.0, 0.0, 9999.0, _g_track]


func _h(e: Dictionary) -> Array:
	return ["大地醒转" if _old(e) else "自然之怒", 11.0, 0.0, 9999.0, _h_quake]


func _l() -> Array:
	return ["热泵轮喷", 12.0, 0.0, 9999.0, _l_fire]


func moves(e: Dictionary) -> Array:
	# 12-03 节奏卡「抽、抽、缠」（docs/393 §16.2）：横抽 / 直刺和致幻缠绕走主拍 _vbeat，不进出招表；出招表每幕 2 招
	if act_i(e) >= 1:
		return [_h(e), _g() if _old(e) else _l()]
	return [_h(e), _d(e)]


func all_moves(e: Dictionary) -> Array:
	return [_h(e), _a(), _w(), _b(), _d(e), _g() if _old(e) else _l()].map(func(m): return [m[0], m[1], 0.0, 9999.0, m[4]])


## 出招组：每 8 秒（古老 ×0.81）起一组，一幕「自然之怒 → 纠缠」、二幕「自然之怒 → 热泵轮喷（古老：盘根）」交替
func _groups(e: Dictionary) -> Array:
	return moves(e).map(func(m): return [m])


## ---- 主拍（12-03 节奏卡，docs/393 §16.2；原作攻击间隔 3.0 / 古老 2.5、【致幻缠绕】数次攻击后晕眩）：
## 固定 3.0 秒（古老 2.5；二幕 2.7 / 2.25）一拍，数 1、2、3 循环：第 1、2 拍藤臂横抽（队长 ≤260）或藤臂直刺（远），第 3 拍致幻缠绕（两条地下根追过来破土）。
## 钻地 / 出招占用中 / 冻僵时主拍顺延（不叠在招式上），之后从顺延处重新计时
const VB_NEAR := 260.0


func _vbeat(e: Dictionary, _ready: bool, dist: float) -> void:
	var iv: float = (2.5 if _old(e) else 3.0) * (0.9 if act_i(e) >= 1 else 1.0)
	if not e.has("vb_t"):
		e.vb_t = g.t + 2.0
	if e.get("under", false) or e.get("coma", false) or g.t < float(e.get("busy_t", 0.0)):   # 主拍不占出招令牌（同利刃处刑）
		e.vb_t = maxf(float(e.vb_t), g.t + 0.4)
		return
	if g.t < float(e.vb_t):
		return
	e.vb_t = g.t + iv
	e.vb_n = int(e.get("vb_n", 0)) + 1
	var busy: float
	if int(e.vb_n) % 3 == 0:
		busy = _b_root_force(e, Vector2.ZERO, dist)
	elif dist <= VB_NEAR:
		busy = _a_lash(e, (g.ppos - e.pos).normalized(), dist)
	else:
		busy = _w_whip(e, Vector2.ZERO, dist)
	e.busy_t = g.t + busy + MC.REC1


func _group_pick(e: Dictionary, ready: bool, dir: Vector2, dist: float) -> void:
	if not ready or g.t < float(e.get("busy_t", 0.0)) or e.get("coma", false) or e.get("under", false):
		return
	if not e.has("grp_t"):
		e.grp_t = g.t + 5.0
	var q: Array = e.get("grp", [])
	if q.is_empty() and g.t >= float(e.grp_t):
		var gs: Array = _groups(e)
		var gi: int = int(e.get("grp_i", 0))
		e.grp_i = gi + 1
		q = gs[gi % gs.size()].duplicate()
		e.grp_t = g.t + 8.0 * float(e.get("cd_k", 1.0))
	while not q.is_empty():
		var m: Array = q.pop_front()
		e.grp = q
		var busy: float = cast(e, m, dir, dist)   # 12-22 第三步补充 P0：共用出招入口（§19 #3 A 档按招让路，见 quiet_moves）
		if busy >= 0.0:
			_cd(e, str(m[0]), float(m[1]) * float(e.get("cd_k", 1.0)))
			e.busy_t = g.t + busy + MC.REC1
			return
	e.grp = []   # 12-03：组外不再按表补招，空档留给主拍


## §19 #3 A 档让路的招（12-22 第三步补充 P0）：自然之怒 / 大地醒转（崩土块 + 引爆近处熔岩口，静场盖到连锁喷发的余波）、热泵轮喷 / 盘根（大范围 / 弹图案）；
## 纠缠是短的纯预警招、主拍不算招，都不让。让路的层：古老根涌，期间暂停计时
func quiet_moves(e: Dictionary) -> Array:
	return ["大地醒转", "盘根"] if _old(e) else ["自然之怒", "热泵轮喷"]


func _count(e: Dictionary) -> void:
	e["atk_n"] = int(e.get("atk_n", 0)) + 1


## ---- 不等分的根线方向（12-03 协调人审藤蔓 v2：6 条等角放射读成「米字」，规整放射用户否过多次）：
## 先放 first（加 ±j0 随机偏角），再按 prefer 里的方向（各加 ±jp），不够就随机补；任意两条至少相隔 gap、且不正对（180° ± 25°），最多取 n 条
func _scatter_angles(first: float, j0: float, prefer: Array, jp: float, n: int, gap: float) -> Array:
	var rng: RandomNumberGenerator = g.rng_enemy
	var out: Array = [first + rng.randf_range(-j0, j0)]
	var cands: Array = []
	for a in prefer:
		cands.append(float(a) + rng.randf_range(-jp, jp))
	for t in 40:
		cands.append(rng.randf() * TAU)
	for a in cands:
		if out.size() >= n:
			break
		if _angle_ok(float(a), out, gap):
			out.append(a)
	return out


## 12-03 协调人（fx 实录：两对近似对称读成 X）：新方向和已有每条的夹角 ≥ gap，且不落在 180° ± 25°（不正对）
func _angle_ok(a: float, out: Array, gap: float) -> bool:
	for b in out:
		var d: float = absf(angle_difference(a, float(b)))
		if d < gap or d > PI - deg_to_rad(25.0):
			return false
	return true


## 离 p 最近的几只小怪的方向（自然之怒的根路优先指向小怪群）
func _mob_dirs(p: Vector2, k: int) -> Array:
	var ms: Array = []
	for m in g.enemies:
		if not m.dead and not m.boss and not m.get("chest", false) and (m.pos as Vector2).distance_to(p) < 520.0:
			ms.append(m)
	ms.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(p) < (y.pos as Vector2).distance_to(p))
	return ms.slice(0, k).map(func(m): return ((m.pos as Vector2) - p).angle())


## ---- 自然之怒（纠缠）/ 大地醒转（古老）：两关的关卡名（ISW-NO / ISW-DF 藤蔓那一对），动作 = 原作技能动作：身子缩下去压着抖，再抡起藤臂砸地。
## 蓄 1.7 秒 → 一次爆发：自身圈 r 150（锁定 ≥1.64）+ 根路（半宽 44，判定带另加队长半径 12；用户 12-22 定维持代码值，393 §20.1；同时结算）；
## 根路一幕 3 条、二幕 4 条。12-03 去米字：第 1 条指向队长（±15°），其余指向最近的小怪方向（±25°），没有就随机，任意两条 ≥35°；长度各自 380–560 随机。
## 二幕第二波（docs/448 §14.6）：头一波落地后，从剩下最宽的几道缝里再翻出 3 条（1.0 秒，长 340–460，12%）——躲进缝里的要马上换位子，头一波的根路已经空了。
## 爆发时 300 内的熔岩口连锁喷发（12-22 docs/448 C3：由近到远、每口隔 0.3 秒；原来同时），崩出 12 块大档土块（§19 #2 重击用大档）。冷却 11，每幕连段打头
const QUAKE_R := 150.0
const QUAKE_T := 1.7


func _h_quake(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_count(e)
	var two: bool = act_i(e) >= 1
	pose(e, QUAKE_T, "quake", {"hold": 1.2 if two else 0.5})
	var rng: RandomNumberGenerator = g.rng_enemy
	var nm: String = str(_h(e)[0])
	var c: Vector2 = e.pos
	var a0: float = (g.ppos - c).angle()
	var angs: Array = _scatter_angles(a0, deg_to_rad(15.0), _mob_dirs(c, 3), deg_to_rad(25.0), 4 if two else 3, deg_to_rad(35.0))
	var lanes: Array = angs.map(func(a): return [float(a), rng.randf_range(380.0, 560.0)])
	var w := w_self(e, QUAKE_R, QUAKE_T, 0.24, nm, {"vc": "quake", "lanes": lanes, "pose": false})
	for l in lanes:
		w_line(e, l[0], l[1], 44.0, QUAKE_T, 0.16, "", {"lock": false, "pos": c, "mv": nm, "vc": "part"})
	w.cb = func(_ww):
		_chips(e, c, a0, 12, PI, CLOD_L, 2)
		for l in lanes:   # 每条根路的梢头顶穿地面，朝前崩一把冻土
			_chips(e, c + Vector2.from_angle(float(l[0])) * float(l[1]), float(l[0]), 5, 1.2, CLOD)
		var vs: Array = (e.get("vents", []) as Array).filter(func(v): return (v as Vector2).distance_to(c) <= 300.0)
		vs.sort_custom(func(x, y): return (x as Vector2).distance_to(c) < (y as Vector2).distance_to(c))
		for i in vs.size():
			var v: Vector2 = vs[i]
			if i == 0:
				_erupt_one(e, v)
			else:
				later(e, 0.3 * float(i), func(): _erupt_one(e, v))
		if two:
			_quake_echo(e, c, angs, nm)
	return QUAKE_T + (1.3 if two else 0.4)


func _quake_echo(e: Dictionary, c: Vector2, used: Array, nm: String) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	var a: Array = used.map(func(x): return fposmod(float(x), TAU))
	a.sort()
	var gaps: Array = []   # [缝有多宽, 缝中间朝哪]
	for i in a.size():
		var wd: float = fposmod(float(a[(i + 1) % a.size()]) - float(a[i]), TAU)
		gaps.append([wd, float(a[i]) + wd * 0.5])
	gaps.sort_custom(func(x, y): return x[0] > y[0])
	var lanes: Array = gaps.slice(0, 3).map(func(q): return [float(q[1]) + rng.randf_range(-0.12, 0.12), rng.randf_range(340.0, 460.0)])
	for i in lanes.size():
		w_line(e, lanes[i][0], lanes[i][1], 44.0, 1.0, 0.12, "", {"lock": false, "pos": c, "mv": nm, "vc": "echo" if i == 0 else "part", "lanes": lanes}).cb = func(_ww):
			_chips(e, c + Vector2.from_angle(float(lanes[i][0])) * float(lanes[i][1]), float(lanes[i][0]), 5, 1.2, CLOD)


## ---- 藤臂横抽（主拍第 1、2 拍、队长 ≤260 时；动作 = 原作技能的抡臂，贴着地横扫）：100° 扇形 r 200，预警 2.0（追踪 0.3、锁定 1.7；
## 12-22 docs/448 B7 底线：扇形侧向半宽 153 →（153 + 12）÷ 105 + 0.1 = 1.67），22%；扫过的扇区翻出细须 2 秒（每 0.5 秒站在里面 2%），藤臂甩出 5 截断枝。
## 二幕横抽落地后接一下直刺（docs/448 §14.6）
const LASH_T := 2.0


func _a_lash(e: Dictionary, dir: Vector2, _d: float) -> float:
	_count(e)
	pose(e, LASH_T, "lash")
	var w := w_cone(e, dir.angle(), deg_to_rad(50.0), LASH_R, LASH_T, 0.22, "藤臂横抽", {"track": 0.3, "vc": "lash", "pose": false})
	w.cb = func(ww):
		_chips(e, e.pos + Vector2.from_angle(float(ww.ang)) * LASH_R, float(ww.ang), 5, 0.75, TWIG)
		if not e.has("thorns"):
			e["thorns"] = []
		e.thorns.append({"pos": e.pos, "ang": float(ww.ang), "t0": g.t, "until": g.t + 2.0, "next": g.t + 0.5})
		if act_i(e) >= 1:
			later(e, 0.2, func(): _w_whip(e, Vector2.ZERO, 0.0))
	return LASH_T + (1.5 if act_i(e) >= 1 else 0.2)


## ---- 藤臂直刺（主拍第 1、2 拍、队长 >260 时）：原作普攻就是一条藤臂直着刺出去。直线，长 = 到队长 + 60（封顶 600），
## 半宽 44，预警 1.0（追踪 0.3、锁定 0.7），14%；钩爪扎进地里崩 5 块土，梢上 90 内的熔岩口被引爆
func _w_whip(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_count(e)
	pose(e, 1.0, "thrust")
	var p: Vector2 = e.pos
	var ln: float = clampf(p.distance_to(g.ppos) + 60.0, 200.0, 600.0)
	var w := w_line(e, (g.ppos - p).angle(), ln, 44.0, 1.0, 0.14, "藤臂直刺", {"track": 0.3, "pos": p, "vc": "thrust", "pose": false})
	w.cb = func(ww):
		var tip: Vector2 = p + Vector2.from_angle(float(ww.ang)) * float(ww.len)
		_chips(e, tip, float(ww.ang), 5, 0.9, CLOD)
		_vent_near(e, tip, 90.0)
	return 1.2


func _thorns(e: Dictionary) -> void:
	if not e.has("thorns") or e.thorns.is_empty():
		return
	var keep: Array = []
	for t in e.thorns:
		if float(t.until) <= g.t:
			continue
		keep.append(t)
		if g.t >= float(t.next):
			t.next = g.t + 0.5
			var d: Vector2 = g.ppos - t.pos
			if d.length() < LASH_R and absf(angle_difference(float(t.ang), d.angle())) < deg_to_rad(50.0):
				_hit_at(e, g.ppos, 20.0, 0.02)
	e.thorns = keep


## 持续伤害区（细须 / 焚痕）每跳：按队长最大生命的固定比例（同藤痕；12-22 docs/448 B4：原来走 pd 会乘 pat_x，
## 每跳是设计值的 12–18 倍、顶到 hit_cap 36%；spec/bullets 持续 ≤ 4% / 秒）
func _hit_at(e: Dictionary, pos: Vector2, r: float, pct: float) -> void:
	g.tele.warn_damage({"shape": "circle", "pos": pos, "r": r, "owner": e, "dmg": g.max_hp * pct, "act": "lob", "corrode": 0.0, "mv": "藤痕/细须/焚痕"})


## ---- 致幻缠绕（原作同名技能：数次攻击后，藤臂抡过头顶砸在地上、按着不放，目标晕眩）：主拍第 3 拍。
## 0.35 秒砸地 → 两条根钻进地里，地面隆起两道土线朝队长两侧追（每 0.1 秒走 52、最多转 24°），追到离队长 ≤50 或走满 14 步后破土：
## 破土圈 r 75，队长 16%（古老 25%）并被缠住减速（纠缠 0.8 秒、古老 1.2 秒，冲刺挣开）；破土崩 6 块土块；离熔岩口 ≤90 的那个口提前喷发。土线（e.mounds）只画不判
func _b_root_force(e: Dictionary, _dir: Vector2, _d: float) -> float:
	e.atk_n = 0
	pose(e, 0.35, "root", {"hold": 1.7})
	var pct: float = 0.25 if _old(e) else 0.16
	e["rid"] = int(e.get("rid", 0)) + 2
	for sg in [1.0, -1.0]:
		var id: int = int(e.rid) + (0 if sg > 0.0 else 1)
		later(e, 0.35, func():
			_root_go(e, {"id": id, "p": e.pos, "a": (g.ppos - e.pos).angle() - 0.44 * sg, "left": 14, "pct": pct, "nm": "致幻缠绕" if sg > 0.0 else "", "side": sg}))
	return 1.35


## 12-22 docs/448 B3：两条根 / 两链不再朝队长本人钻，各朝队长一侧的点钻（side ±1：垂直于藤蔓 → 队长方向偏 min(SIDE_OFF, 离队长 × 0.5)，
## 越近越收），一路保持两侧夹 / V 形，最后在队长身边合拢（原来左右各偏 25° / 30° 起步、每步朝队长转 ≤24° / 30°，一两步后两条就塌成一路）
const SIDE_OFF := 150.0


func _side_pt(e: Dictionary, from: Vector2, side: float) -> Vector2:
	if side == 0.0:
		return g.ppos
	var nv: Vector2 = (g.ppos - e.pos).orthogonal()
	nv = nv.normalized() if nv.length() > 1.0 else Vector2.UP
	return g.ppos + nv * side * minf(SIDE_OFF, from.distance_to(g.ppos) * 0.5)


## 地下根往前钻一步：每步重新朝队长当前位置一侧的点转（最多 24°，side 见 _side_pt），步长 52；钻满 left 步或贴近队长就破土
func _root_go(e: Dictionary, r: Dictionary) -> void:
	if e.get("dead", false):
		return
	var want: float = (_side_pt(e, r.p, r.side) - (r.p as Vector2)).angle()
	r.a += clampf(wrapf(want - float(r.a), -PI, PI), -deg_to_rad(24.0), deg_to_rad(24.0))
	if not e.has("mounds"):
		e["mounds"] = []
	if int(r.left) == 14:
		e.mounds.append({"pos": r.p, "until": g.t + 1.8, "id": r.id})
	r.p = g.combat.arena_clamp((r.p as Vector2) + Vector2.from_angle(r.a) * 52.0, 40.0)
	e.mounds.append({"pos": r.p, "until": g.t + 1.8, "id": r.id})
	r.left -= 1
	if int(r.left) <= 0 or (r.p as Vector2).distance_to(g.ppos) <= 50.0:
		_surface(e, r.p, 75.0, r.pct, r.nm, true)
		return
	later(e, 0.1, _root_go.bind(e, r))


## 破土：r 圈（锁定按公式），到点崩 6 块土块；离熔岩口 ≤90 的那个口提前喷
## 【致幻缠绕】（原作两只都有，stun 15）：root = true 时破土命中队长 → 根须缠腿减速，冲刺立刻挣开；中招的人眼里藤蔓身边多出两重影（致幻，只画，1 秒）。
## 用户 12-22 定：不再定身队长（docs/38：硬控只打编队，永远不打主控；12-03 §16.7 曾写 g.root_t 定身 1.2 秒）。倍率用 frost 减速的 0.6（combat.ctrl_slow），
## Boss 战里同样有移速下限 0.7（180 → 126 px/秒）；走 slow_leader 的单独种类 entangle，不写 g.frost——那是全局一个计时，冲刺清它会把小怪给的寒冷一起清掉
const ROOT_T := 1.2       # 古老
const ROOT_T1 := 0.8      # 纠缠（docs/448 §14.2：原作同一个技能，原来只有古老会缠）
const ROOT_MULT := 0.6


func _surface(e: Dictionary, p: Vector2, r: float, pct: float, nm: String, root := false) -> void:
	var w := w_circle(e, p, r, (r + 12.0) / 105.0 + 0.12, pct, nm, {"lock": nm != "", "mv": "致幻缠绕", "vc": "root", "pose": false})
	w.cb = func(_ww):
		if root and g.combat.ground_d(g.ppos, p) < r and g.invuln <= 0.0 and g.dash_t <= 0.0:   # 和伤害同一个圈，画即判（12-22 四次复核：原来多判 10 px）
			g.combat.slow_leader("entangle", ROOT_T if _old(e) else ROOT_T1, ROOT_MULT)   # 冲刺挣开：combat.DASH_SLOWS
			e["rooted_at"] = g.t   # 画面：根须缠腿
		_chips(e, p, (p - e.pos).angle(), 6, PI * 0.7, CLOD)
		_vent_near(e, p, 90.0)


## 点 p 附近 ≤rr 的熔岩口立刻喷一次（不打乱 10 秒一轮的节奏；同一个口 3 秒内只被引一次）
func _vent_near(e: Dictionary, p: Vector2, rr: float) -> void:
	for v in e.get("vents", []):
		if (v as Vector2).distance_to(p) <= rr:
			var key: String = "vt_%d_%d" % [int(v.x), int(v.y)]
			if g.t < float(e.get(key, 0.0)):
				continue
			e[key] = g.t + 3.0
			_erupt_one(e, v)


## 余波：n 颗短程断枝 / 土块 / 熔岩滴，沿 ang 两侧 ±spread 散开，飞约 150 就消失（大档土块 180）。
## el = 弹形（TWIG 断枝 / CLOD 土块 / CLOD_L 大档土块 / CLOD_S 小档土块 / LAVA 熔岩滴），tier = 档位（§19 #2：重击 2，余波主体 1，背景层 0）
func _chips(e: Dictionary, p: Vector2, ang: float, n: int, spread := 0.6, el := {}, tier := 1) -> void:
	for i in n:
		var u: float = 0.0 if n == 1 else (float(i) / float(n - 1) * 2.0 - 1.0)
		if spread >= PI - 0.001:
			u = float(i) / float(n) * 2.0 - 1.0   # 12-22 docs/448 B8：满圈时 u = ±1 是同一方向（12 块实际 11 个方向），改按 i / n 均分
		var o: Dictionary = el.duplicate()
		o["life"] = float(el.get("life", 1.0))   # 缺省飞 1.0 秒（150）；CLOD_L 1.2（B24）
		shot(e, p, ang + u * spread, 150.0, tier, 0.05 / maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0)), o)   # 11-30 修：余波不吃 pat_x（原来 0.05 × 19.2 每块都顶到 25% 封顶）


func _tick_roots(e: Dictionary) -> void:
	if e.has("mounds"):
		e.mounds = e.mounds.filter(func(m): return float(m.until) > g.t)


## 熔岩口喷发溅出来的熔岩滴（docs/448 §14.2：代替原来的「喷口吐弹」——热泵通道只会喷发，不会朝人瞄着吐）：朝四面乱飞，快慢不一，不瞄人
func _splash(e: Dictionary, p: Vector2, n: int, lay := "熔岩飞溅") -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	var a0: float = rng.randf() * TAU
	var ppx: float = maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))
	for i in n:
		var a: float = a0 + TAU * (float(i) + rng.randf_range(-0.35, 0.35)) / float(n)
		shot(e, p + Vector2.from_angle(a) * 24.0, a, rng.randf_range(95.0, 165.0), 1 if i % 3 == 0 else 0, 0.05 / ppx, (LAVA if i % 3 == 0 else LAVA_S).merged({"life": 2.2, "lay": lay}))


## ---- 纠缠（纠缠藤蔓的名字）/ 古根合围（古老：大地醒转「最古老的植物也起身」）：藤臂砸地，队长身边 3 处（古老 4 处）拱起土包（0.8 秒），
## 每处一条根破土、沿弯线往队长原位长（4 节，半宽 44，第 k 节 0.8 + 0.15k 秒结算，12%）；背离藤蔓那一侧不出根（缺口）。
## 12-03 去米字：落点角度在整圈里随机取（任意两处 ≥50°），起点半径各自 300–380 随机
func _d_coil(e: Dictionary, _dir: Vector2, _dist: float) -> float:
	_count(e)
	pose(e, 0.35, "root", {"hold": 1.0})
	var nm: String = str(_d(e)[0])
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = g.ppos
	var ga: float = (c - e.pos).angle()
	var want: int = 4 if _old(e) else 3
	var angs: Array = []
	for t in 60:
		if angs.size() >= want:
			break
		var a: float = rng.randf() * TAU
		if absf(angle_difference(a, ga)) < deg_to_rad(40.0):
			continue   # 缺口：背离藤蔓那侧
		if _angle_ok(a, angs, deg_to_rad(50.0)):
			angs.append(a)
	var n := 0
	for a in angs:
		var st: Vector2 = c + Vector2.from_angle(float(a)) * rng.randf_range(300.0, 380.0)
		w_circle(e, st, 30.0, 0.8, 0.0, "", {"lock": false, "mv": nm, "vc": "mound"})
		var sg: float = 1.0 if n % 2 == 0 else -1.0
		var vp := PackedVector2Array([st])   # 整条根的折线：四节的边要连成一条画
		for k in 4:
			var u: float = float(k + 1) / 4.0
			vp.append(st.lerp(c, u) + (c - st).orthogonal().normalized() * sin(PI * u) * 50.0 * sg)
		for k in 4:
			w_line(e, (vp[k + 1] - vp[k]).angle(), vp[k].distance_to(vp[k + 1]) + 6.0, 44.0, 0.8 + 0.15 * k, 0.12, nm if n == 0 and k == 0 else "", {"pos": vp[k], "lock": n == 0 and k == 0, "mv": nm, "vc": "coil", "vk": k, "vp": vp, "pose": false}).cb = func(_ww):
				if k % 2 == 1:   # 根长到第 2、4 节，两侧各甩下两截断枝
					var fa: float = (vp[k + 1] - vp[k]).angle()
					for s in [1.0, -1.0]:
						_chips(e, vp[k + 1], fa + s * 1.25, 2, 0.3, TWIG)
		n += 1
	return 1.6


## ---- 抖落余烬（纠缠）/ 源石剥落（古老）（二幕，脆弱结束自动放）：抖身子，把着火的树皮 / 身上长出来的源石抖下来，身边落成 6 处（r 30，0.8 / 0.5）
func _f_fire(e: Dictionary) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	if g.t >= float(e.get("busy_t", 0.0)):
		pose(e, 0.45, "shake")
	var angs: Array = _scatter_angles(rng.randf() * TAU, 0.0, [], 0.0, 6, deg_to_rad(40.0))   # 12-03：不再等角排一圈
	for k in angs.size():
		var p: Vector2 = e.pos + Vector2.from_angle(float(angs[k])) * rng.randf_range(90.0, 150.0)
		w_circle(e, p, 30.0, 0.8, 0.10, "", {"lock": false, "mv": "源石剥落" if _old(e) else "抖落余烬", "vc": "ember", "from": e.pos})


## ---- G 盘根（古老，11-28 改）：两条古老根系同时从脚下朝队长钻过来（左右各偏 30°），每条 5 个破土点（r 55，11-28 r3 从 45 放大；0.9 / 0.74，14%），
## 每步 70、最多转 30°、间隔 0.25–0.35 秒随机；每个破土点崩 4 块土块，离熔岩口 ≤90 会引爆
func _g_track(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 0.35, "root", {"hold": 1.7})
	var a: float = (g.ppos - e.pos).angle()
	_g_step(e, e.pos, a - 0.52, 0, true, 1.0)
	_g_step(e, e.pos, a + 0.52, 0, false, -1.0)
	return 2.2


func _g_step(e: Dictionary, from: Vector2, a: float, k: int, named: bool, side := 0.0) -> void:
	if k >= 5 or e.get("dead", false):
		return
	var want: float = (_side_pt(e, from, side) - from).angle()   # 12-22 docs/448 B3：两链各朝队长一侧，V 形包抄
	a += clampf(wrapf(want - a, -PI, PI), -PI / 6.0, PI / 6.0)
	var p: Vector2 = g.combat.arena_clamp(from + Vector2.from_angle(a) * 70.0, 40.0)
	var w := w_circle(e, p, 55.0, 0.9, 0.14, "盘根" if named and k == 0 else "", {"lock": named and k == 0, "mv": "盘根", "vc": "chain", "from": from, "pose": false})
	w.cb = func(_ww):
		_chips(e, p, a, 4, 1.3, CLOD)
		_vent_near(e, p, 90.0)
	later(e, g.rng_enemy.randf_range(0.25, 0.35), _g_step.bind(e, p, a, k + 1, named, side))


## ---- 持续压力「藤痕」：每 0.3 秒记一个脚印点，留 6 秒；队长踩在藤痕上（距离 <24）每秒 2%；着火的点踩上 4%（每秒最多一次；
## 12-22 docs/448 B4：原设计 10% / 次超过「持续 ≤ 4% / 秒」，重定到 4%）。二次复核 vine:F5：踩着火的点时只算这 4%，不再另扣藤痕的 2%/秒
## （原来合计 6%/秒，仍超 spec/bullets.md:40「持续 ≤ 4% / 秒」）
func _trail(e: Dictionary, dt: float) -> void:
	if not e.has("vtrail"):
		e["vtrail"] = []
	if g.t >= float(e.get("vtr_t", 0.0)) and not e.get("under", false):
		e.vtr_t = g.t + 0.3
		e.vtrail.append({"pos": e.pos, "until": g.t + 6.0, "fire": 0.0})
	e.vtrail = e.vtrail.filter(func(p): return float(p.until) > g.t)
	var on := false
	var burn := false
	for p in e.vtrail:
		if g.combat.ground_d(g.ppos, p.pos) < 24.0:
			on = true
			if float(p.fire) > g.t:
				burn = true
	if on and not burn and g.state == g.S.PLAY:
		g.combat.lose_hp(g.max_hp * 0.02 * dt, "vine_trail", true)
	if burn and float(e.get("burn_hit_t", 0.0)) <= g.t:
		e.burn_hit_t = g.t + 1.0
		_hit_at(e, g.ppos, 30.0, 0.04)


## 喷发点 p 半径 r 内的藤痕点着火 2 秒，并沿相连的点（相邻 <60）一路烧过去
func _ignite(e: Dictionary, p: Vector2, r: float) -> void:
	var tr: Array = e.get("vtrail", [])
	var lit: Dictionary = {}
	for i in tr.size():
		if tr[i].pos.distance_to(p) < r:
			lit[i] = true
	var grew := true
	while grew:
		grew = false
		for i in tr.size():
			if lit.has(i):
				continue
			if (lit.has(i - 1) and tr[i].pos.distance_to(tr[i - 1].pos) < 60.0) or (lit.has(i + 1) and tr[i].pos.distance_to(tr[i + 1].pos) < 60.0):
				lit[i] = true
				grew = true
	for i in lit:
		tr[i].fire = g.t + 2.0


## ---- 位移「破土」（§12.4）：每 9 秒钻地 1.0 秒（11-28 r4 冷却 12 → 9），从队长侧面 320 处钻出（离熔岩口 <110 就换另一侧），钻出圈 r 150（预警 1.65，16%），拱出来时朝四面崩 10 块冻土（12-22 docs/448 D1 改正注释）
func _burrow(e: Dictionary, ready: bool) -> void:
	if not e.has("bur_t"):
		e.bur_t = g.t + 9.0
	if e.get("under", false) or g.t < float(e.bur_t) or not ready or g.t < float(e.get("busy_t", 0.0)) or e.get("coma", false):
		return
	e.bur_t = g.t + 9.0
	var side: Vector2 = (g.ppos - e.pos).orthogonal().normalized() * (1.0 if int(g.t) % 2 == 0 else -1.0)
	var to: Vector2 = g.combat.arena_clamp(g.ppos + side * 320.0, 80.0)
	for v in e.get("vents", []):
		if to.distance_to(v) < 110.0:
			to = g.combat.arena_clamp(g.ppos - side * 320.0, 80.0)
			break
	e.busy_t = g.t + 2.0
	pose(e, 0.3, "sink")   # 先沉下去再算钻地：身子一点点没进土里，留一道往目的地拱过去的土脊
	var from: Vector2 = e.pos
	later(e, 0.3, func():
		e.under = true
		e["bur"] = {"a": from, "b": to, "t0": g.t, "t1": g.t + 1.35})
	var w := w_circle(e, to, 150.0, 1.65, 0.16, "", {"lock": false, "mv": "破土", "vc": "burrow"})   # 12-22 docs/448 B7：r150 底线（150 + 12）÷ 105 + 0.1 = 1.64，1.6 → 1.65
	later(e, 1.3, func(): e.pos = to)
	w.cb = func(_ww):
		e.pos = to
		e.under = false
		pose(e, 0.0, "rise")
		_chips(e, to, (g.ppos - to).angle(), 10, PI, CLOD)


## ---- 古老藤蔓压力层「根涌」（11-30，docs/393 §15.10.3；关卡「大地醒转」：「最古老的植物也起身向着北方而去」，本作拟）：
## 每 1.5 秒（二幕 1.2；11-30 云端由 1.2 / 1.0 放慢，12-22 docs/448 D1 改正注释）古老根系在队长 0.4 秒后的位置周围破土 5 处（0–110 内，r 45，预警 1.0 / 锁定 ≥0.6），破土时各溅 4 块土块（飞 150）。
## 单发：破土 8%、土块 5%（都不吃 pat_x）。压力来源 = 场地。
## 12-22 第三步补充 P0（§19 #3 A 档）：本招让路期间暂停计时，整轮（破土 + 土块）顺延（C3 原为「照常破土、只是不崩土块」）
func _root_surge(e: Dictionary) -> void:
	if e.get("coma", false) or e.get("under", false):
		return
	if q_hold(e, "rs_t") or g.t < float(e.get("rs_t", 0.0)):
		return
	e.rs_t = g.t + (1.3 if act_i(e) >= 1 else 1.7) / dens_k(e)   # 11-30 云端：古老 47% 偏难 → 1.2 / 1.0 → 1.5 / 1.2；12-22 D1 ÷ boss/<种类>_dens
	var ppx: float = maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))
	var rng: RandomNumberGenerator = g.rng_enemy
	var pp: Vector2 = g.combat.arena_clamp(g.ppos + g.pvel.limit_length(150.0) * 0.4, 50.0)
	var pts: Array = []
	for k in cnt_k(e, 5 if act_i(e) >= 1 else 4, "src"):   # 12-22 D1：处数 × boss/<种类>_src
		var q: Vector2 = pp if k == 0 else _apart(pp, 110.0, pts, LOB_SEP)   # 12-22 §19 #5：第一处固定落在预测点 pp，其余离已有点尽量 ≥90（第三步补充 B19：原写「互相 ≥90，不叠」不成立）
		pts.append(q)
		var w := w_circle(e, q, 45.0, 1.0, 0.08 / ppx, "", {"lock": false, "mv": "根涌", "vc": "surge"})
		w.cb = func(_ww): _chips(e, q, rng.randf() * TAU, cnt_k(e, 4), PI, CLOD_S.merged({"lay": "根涌"}), 0)   # lay：12-22 docs/448 A5 记来源（只记账）；用户 12-22 定：背景层小档（1 → 0）


## §19 #5 落点防重叠：在 c 周围 0–rr 内随机取点（arena_clamp 40），离 taken 里每个点 ≥ sep；抽 30 次都不行就取离得最远的那次（不保证 ≥ sep）。
## 12-22 第三步补充 B19：距离按地面椭圆（g.combat.ground_d，r45 圈的判定和画法都是椭圆，纵向 ×0.72），抽样 10 → 30 次；
## 原来按欧氏距离抽 10 次，94–96% 的轮次回退、按地面距离 74–78% 的轮次真重叠。调用处第一处固定落在预测点（预测点仍有圈）
func _apart(c: Vector2, rr: float, taken: Array, sep: float) -> Vector2:
	var rng: RandomNumberGenerator = g.rng_enemy
	var best: Vector2 = c
	var best_d := -1.0
	for t in 30:
		var q: Vector2 = g.combat.arena_clamp(c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, rr), 40.0)
		var md := INF
		for p in taken:
			md = minf(md, g.combat.ground_d(q, p))
		if md >= sep:
			return q
		if md > best_d:
			best_d = md
			best = q
	return best


## ---- 热泵轮喷（纠缠二幕；原作关卡「自然之怒」的「热泵通道」分上中下三路，隔几秒一路轮着喷）：
## 取离队长最近的 3 个熔岩口（不够 2 个就不出），从离藤蔓最近的那个起排成喷发链，
## 第 k 个口在 FIRE_T0 + 0.6k 秒喷发（r 130，15%，环境伤害照旧——藤蔓在圈里也脆弱）；口之间的裂缝在前一个口喷完后 0.3 秒烧过去（半宽 48；12%）。
## 藤蔓怕火：地一裂它就缩着发抖，不是它在施法。先喷哪个看哪个口亮得快，从已经喷过的口那边穿过去；把藤蔓引到最后一个口上在规则上成立，实际很难引到（docs/448 §4 第 17 条）。
## 12-22 二次复核 vine:F3：只锁首口（同纠缠 / 盘根 lock: k == 0），后两口和裂缝不锁身，藤蔓照常朝队长走（393:3023「也可以把藤蔓引到最后一个口」，第三轮复核 docs:F8：实际很难做到）；
## 原来三口和裂缝全锁，藤蔓定身到末口结算（2.66 秒）
const FIRE_T0 := 1.46   # 12-22 docs/448 B7：首口 r130 底线（130 + 12）÷ 105 + 0.1 = 1.45，原 1.2；后两口照旧每口 +0.6 顺延


func _l_fire(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var vs: Array = e.get("vents", []).duplicate()
	if vs.size() < 2:
		return -1.0
	vs.sort_custom(func(x, y): return (x as Vector2).distance_to(g.ppos) < (y as Vector2).distance_to(g.ppos))
	vs = vs.slice(0, 3)
	vs.sort_custom(func(x, y): return (x as Vector2).distance_to(e.pos) < (y as Vector2).distance_to(e.pos))
	pose(e, FIRE_T0, "shake", {"hold": 0.6 * float(vs.size() - 1)})
	for k in vs.size():
		var p: Vector2 = vs[k]
		var key: String = "vt_%d_%d" % [int(p.x), int(p.y)]
		e[key] = g.t + FIRE_T0 + 0.6 * k + 3.0   # 链里的口这段时间不再被别的招提前引爆
		var w := w_circle(e, p, 130.0, FIRE_T0 + 0.6 * k, 0.15, "热泵轮喷" if k == 0 else "", {"lock": k == 0, "mv": "热泵轮喷", "vc": "vent", "pose": false})
		w.cb = func(_ww):
			_ignite(e, p, 130.0)
			_splash(e, p, 6, "热泵轮喷")
			if g.foe != null:
				g.foe.env_blast(p, 130.0, 10.0)
		if k > 0:
			var q: Vector2 = vs[k - 1]
			w_line(e, (p - q).angle(), q.distance_to(p), 48.0, FIRE_T0 + 0.6 * (k - 1) + 0.3, 0.12, "", {"pos": q, "lock": false, "mv": "热泵轮喷", "vc": "fissure"})
	e.move_name = "热泵轮喷"
	e.move_t = g.t
	return FIRE_T0 + 0.6 * float(vs.size() - 1) + 0.4


## ---- 熔岩口跟着藤蔓走（11-30 用户定，docs/393 §15.10；原作关卡「自然之怒」：地表裂开、迸出熔岩，场上有轮着喷的「热泵通道」；它自己很容易被火伤到）：
## 藤蔓走过的地面裂开熔岩口——每 4.2 秒（二幕 3.2），在它 4.5 秒前站过的位置开一个新口（离别的口 ≥120、离队长 ≥110），最多 4 个（二幕 6 个），多了先封最老的。
## 每个口开出 3.5 秒后第一次喷发，之后照原作三路的 6 / 7 / 8 秒轮着喷（二幕 5 / 6 / 7；① r130，预警 1.5），喷发时往四面溅熔岩滴（_splash，不瞄人）。
## 藤蔓追着队长走，熔岩口就一路铺在队长身后和身边——打不到人的问题由场地解决；把藤蔓引到正在喷的口上，它照样脆弱（火焰弱点）。
## 二幕：口喷发时顺着裂缝烧到上一个口（② 直线，半宽 48）
func _vents_follow(e: Dictionary) -> void:
	if not e.has("vents"):
		e["vents"] = []
		e["vent_next"] = []
		e["vent_iv"] = []
		e["vpath"] = []
		e["vent_new_t"] = g.t + 2.0
	if g.t >= float(e.get("vpath_t", 0.0)):
		e.vpath_t = g.t + 0.3
		e.vpath.append(e.pos)
		if (e.vpath as Array).size() > 15:   # 4.5 秒前的位置（藤蔓 30 px/秒，离它约 135；首喷时它已走开约 240，不会自己站在火里）
			e.vpath.pop_front()
	var vs: Array = e.vents
	var two: bool = act_i(e) >= 1
	if g.t >= float(e.vent_new_t) and not (e.vpath as Array).is_empty() and not e.get("under", false):
		e.vent_new_t = g.t + (3.2 if two else 4.2) / dens_k(e)   # 12-22 D1：新口 / 喷发 / 落点的间隔都 ÷ boss/<种类>_dens
		var np: Vector2 = e.vpath[0]
		var ok: bool = np.distance_to(g.ppos) >= 110.0
		for v in vs:
			if (v as Vector2).distance_to(np) < 120.0:
				ok = false
		if ok:
			if vs.size() >= (6 if two else 4):
				vs.pop_front()
				e.vent_next.pop_front()
				e.vent_iv.pop_front()
			e["vent_k"] = int(e.get("vent_k", -1)) + 1
			vs.append(np)
			e.vent_next.append(g.t + 3.5)
			e.vent_iv.append(6.0 + float(int(e.vent_k) % 3))
			if g.mech("fx") == null:   # 有萨米特效机制时开口动画由 mech_fx._vent_open 画（细橙裂纹读成蜘蛛）
				g.fx.append({"kind": "gcrack", "pos": np, "r": 50.0, "life": 0.8, "max": 0.8, "col": Color(1.0, 0.45, 0.15), "enemy": true, "opts": {"n": 6}})
	var ppx: float = maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))
	for i in vs.size():
		var p: Vector2 = vs[i]
		if g.t >= float(e.vent_next[i]):
			e.vent_next[i] = g.t + (float(e.vent_iv[i]) - (1.0 if two else 0.0)) / dens_k(e)
			_erupt_one(e, p, "喷口喷发")
			if two and i > 0:
				var q: Vector2 = vs[i - 1]
				later(e, 1.3, func():
					var w2 := w_line(e, (q - p).angle(), p.distance_to(q), 48.0, 1.0, 0.15, "", {"pos": p, "lock": false, "mv": "喷口喷发", "vc": "fissure"})   # 12-22 第三步补充 B18：二幕裂缝也不锁身（原 lock true，每次喷发再锁 1.0 秒）
					w2.cb = func(_ww):
						if g.foe != null:
							g.foe.env_blast(p.lerp(q, 0.5), p.distance_to(q) * 0.5, 10.0))
	# 11-30 协调人批（docs/393 §15.10.2）：熔岩团改抛物线落点——每 1.0 秒一轮（11-30 云端 1.2 → 1.0），从离队长最近的口抛出 5 团：3 团落在队长 0.4 秒后的位置周围（第一团正中预测点，另两团散在 0–110 内；用户 12-22 定，原 0–80 放不开三个互隔 90 的点），
	# 2 团从两侧夹击（队长左右 140）；每团先在地上画落点（① r45，1.0 秒，锁定 ≥0.6），熔岩团沿抛物线飞过去落下（画面：w.src = 出口位置）。单发 10%（不吃 pat_x）
	if not vs.is_empty() and g.t >= float(e.get("lob_t", 0.0)):
		e.lob_t = g.t + (1.3 if two else 1.4) / dens_k(e)   # 11-30 云端：纠缠 92% 偏易 → 1.2 → 1.0 秒；docs/448 §14.6 一幕 1.4、二幕 1.3
		var order: Array = vs.duplicate()
		order.sort_custom(func(x, y): return (x as Vector2).distance_to(g.ppos) < (y as Vector2).distance_to(g.ppos))
		var pp: Vector2 = g.combat.arena_clamp(g.ppos + g.pvel.limit_length(150.0) * 0.4, 50.0)
		var side: Vector2 = (pp - (order[0] as Vector2)).orthogonal().normalized()
		var sides: Array = [g.combat.arena_clamp(pp + side * 140.0, 40.0), g.combat.arena_clamp(pp - side * 140.0, 40.0)]
		var pts: Array = []
		for k in cnt_k(e, 3 if two else 2):   # 12-22 D1：近身落点团数 × boss/<种类>_cnt（两侧夹击 2 团不变）
			pts.append(pp if k == 0 else _apart(pp, 110.0, pts + sides, LOB_SEP))   # 12-22 §19 #5：第一团固定落在预测点 pp，其余离已有点和两侧夹击点尽量 ≥90（第三步补充 B19：原写「都 ≥90，不叠」不成立）
		pts.append_array(sides)
		for k in pts.size():
			var src: Vector2 = order[k % mini(order.size(), 3)]
			var q: Vector2 = pts[k]
			w_circle(e, q, 45.0, 1.0, 0.10 / ppx, "", {"lock": false, "src": src, "mv": "熔岩团落点", "vc": "lob"})


## 单个熔岩口喷发：① r130 预警 1.5（11-30 从 r70 / 1.2 改）；喷发溅熔岩滴（_splash；招式引爆的少溅几颗），点燃相连藤痕，环境伤害（藤蔓在圈里 → 脆弱）
func _erupt_one(e: Dictionary, p: Vector2, lay := "") -> void:
	var w := w_circle(e, p, 130.0, 1.5, 0.15, "", {"mv": lay if lay != "" else "喷口引爆", "lock": false, "vc": "vent"})   # 11-30：r85 → 130（锁定 ≥1.45）；12-22 D2 mv：常驻喷发 / 招式引爆分开记
	# 12-22 第三步补充 B18：lock false。喷发是场地装置，不是藤蔓出招：原来缺省锁身，每次喷发藤蔓停步 1.5 秒、ready 为假（口一多组招 / 破土大半时间被挡，
	# 和 393「移速 30、一直朝队长走，把它引过熔岩口」相反；393 没有写有意锁身）
	w.cb = func(_ww):
		_ignite(e, p, 130.0)
		_splash(e, p, cnt_k(e, 8 if act_i(e) >= 1 else 7) if lay != "" else 5)
		if g.foe != null:
			g.foe.env_blast(p, 130.0, 10.0)


## 环境伤害打到它：脆弱 dur 秒、受伤 ×2.0（古老的结晶 6 秒由 on_crystal 传）
func on_env(e: Dictionary, dur: float) -> void:
	vuln(e, (dur if not _old(e) else minf(dur, 6.0)) * Bal.v("boss/" + str(e.type) + "_vuln_t", 1.0), Bal.v("boss/" + str(e.type) + "_vuln_x", 2.0))   # 12-22 docs/448 D1：时长 × boss/<种类>_vuln_t、受伤倍率 boss/<种类>_vuln_x（缺省 = 现值）
	e["burning"] = true


## 纠缠藤蔓的高能源石虫死了（12-03 §16.7 起源石虫对调到纠缠；原写古老）：1.0 秒后自爆 r60（原作：爆炸半径 1.25、延迟 1 秒；尸体的肚子在这一秒里鼓起来），队长 12%，藤蔓在范围里脆弱 6 秒
func on_crystal(e: Dictionary, pos: Vector2) -> void:
	var w := w_circle(e, pos, 60.0, 1.0, 0.12, "", {"mv": "源石虫自爆", "lock": false, "vc": "slime"})   # 12-22 第三步补充 B18：结晶是源石虫留下的，不锁藤蔓（原缺省锁身）
	w.cb = func(_ww):
		if g.foe != null:
			g.foe.env_blast(pos, 60.0, 6.0)


## 正式画面在 themes/sami/mech/vine_canon.gd；下面是没有 fx 机制时的占位
func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.vine_draw(e)
		return
	for p in e.get("ori", []):   # 活性源石占位（只在没有 fx 机制时画；正式画面 mech_fx f285dfdb7）
		cv.draw_circle(p, ORI_R, Color(0.55, 0.45, 0.15, 0.35))
		cv.draw_arc(p, ORI_R, 0.0, TAU, 32, Color(1.0, 0.8, 0.3, 0.6), 2.0)
	for p in e.get("vents", []):
		cv.draw_circle(p, 22.0, Color(0.9, 0.35, 0.1, 0.55))
		cv.draw_arc(p, 70.0, 0.0, TAU, 28, Color(0.9, 0.4, 0.1, 0.25), 1.5)
	for p in e.get("vtrail", []):
		cv.draw_circle(p.pos, 8.0, Color(1.0, 0.5, 0.1, 0.7) if float(p.fire) > g.t else Color(0.3, 0.45, 0.2, 0.45))
	for t in e.get("thorns", []):
		cv.draw_arc(t.pos, LASH_R * 0.6, float(t.ang) - deg_to_rad(50.0), float(t.ang) + deg_to_rad(50.0), 16, Color(0.35, 0.55, 0.2, 0.6), LASH_R * 0.8)
	if e.get("under", false):
		cv.draw_circle(e.pos, float(e.r), Color(0.25, 0.18, 0.1, 0.8))
	for m in e.get("mounds", []):   # 地下根拱起的土线（占位）
		cv.draw_circle(m.pos, 14.0, Color(0.35, 0.25, 0.12, 0.75 * clampf(float(m.until) - g.t, 0.0, 1.0)))


## 测试台逐招对账：没有名字的后续段（第 2、3 发、回程、碎片圈…）记到最近一次有名字的招下（boss_trial.move_tag 读 mv）
func _warn(e: Dictionary, shape: String, dur: float, d: Dictionary) -> Dictionary:
	d["mark_rim"] = false   # 预警的边由 vine_canon 自己画（连着不断），公用的危险描边不再套一层
	if str(d.get("name", "")) != "":
		e["cur_mv"] = str(d.name)
	elif not d.has("mv"):
		d["mv"] = str(e.get("cur_mv", ""))
	return super(e, shape, dur, d)


## 中期 Boss 的弹按自己写的 life 消失，不吃场地续飞（shot_pool._arena_fly 会给出界前的弹续 6 秒；11-26 雪祀慢雪片因此叠满 150 上限）
func shot(e: Dictionary, pos: Vector2, ang: float, spd: float, tier: int, pct: float, o := {}) -> void:
	var n0: int = g.ebullets.size()
	super(e, pos, ang, spd, tier, pct, o)
	if g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["no_extend"] = true


## 机器人主轴（12-22 docs/448 D2；docs/393 §2.5 机器人条）。
## 纠缠「引火」：某个熔岩口 3 秒内要起喷发预警（或已在预警）时，挑离藤蔓最近的那个口 P，站到 P 背向藤蔓 80 处把它引进口里；
## 预警亮起后退到圈外（r130 + 30）仍站在背向藤蔓那侧。古老「活性源石」（docs/448 §14.5）：站到离藤蔓最近那块源石的背面 150 处，把它引上去；它在上面时就来回换边，让它多待一会儿。
## 破土钻地中没意见
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	if e.get("under", false):
		return Vector2.INF
	if _old(e):
		var ori: Array = e.get("ori", [])
		if ori.is_empty():
			return Vector2.INF
		var best: Vector2 = ori[0]
		for q in ori:
			if (q as Vector2).distance_to(e.pos) < best.distance_to(e.pos):
				best = q
		var away: Vector2 = best - (e.pos as Vector2)
		return go_to(p, g.combat.arena_clamp(best + (away.normalized() if away.length() > 6.0 else ((best - p).normalized())) * 150.0, 60.0), 24.0)
	var vs: Array = e.get("vents", [])
	var bi := -1
	var warned := false
	for i in vs.size():
		var v: Vector2 = vs[i]
		var on: bool = _vent_warned(e, v)
		var soon: bool = float(e.vent_next[i]) - g.t <= 3.0
		if not (on or soon):
			continue
		if bi < 0 or v.distance_to(e.pos) < (vs[bi] as Vector2).distance_to(e.pos):
			bi = i
			warned = on
	if bi < 0:
		return Vector2.INF
	var pv: Vector2 = vs[bi]
	var aw: Vector2 = (pv - (e.pos as Vector2)).normalized() if pv.distance_to(e.pos) > 1.0 else (p - pv).normalized()
	return go_to(p, g.combat.arena_clamp(pv + aw * (160.0 if warned else 80.0), 60.0), 16.0)


## 这个口有没有正在亮的喷发预警（常驻喷发 / 招式引爆 / 热泵轮喷）
const VENT_MV := ["喷口喷发", "喷口引爆", "热泵轮喷"]


func _vent_warned(e: Dictionary, v: Vector2) -> bool:
	for w in g.warns:
		if not w.done and is_same(w.get("owner"), e) and (str(w.get("mv", "")) in VENT_MV or str(w.get("name", "")) in VENT_MV) and (w.get("pos", Vector2.INF) as Vector2).distance_to(v) < 4.0:
			return true
	return false


## 不理主轴：纠缠离熔岩口 150 以上（不引火）；古老不踩源石（离每块 ORI_R + 20 以上）
func axis_ignore(e: Dictionary, p: Vector2) -> Vector2:
	if _old(e):
		for q in e.get("ori", []):
			if (q as Vector2).distance_to(p) < ORI_R + 20.0:
				return (p - (q as Vector2)).normalized()
		return Vector2.INF
	for v in e.get("vents", []):
		if (v as Vector2).distance_to(p) < 150.0:
			return (p - (v as Vector2)).normalized()
	return Vector2.INF


## 机器人危险区：细须地（横抽扫过的扇区）、藤痕（着火的段更要躲）、地下根土线将要破土的位置（土线头附近）
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	for t in e.get("thorns", []):
		var d: Vector2 = q - t.pos
		if d.length() < LASH_R + pad and absf(angle_difference(float(t.ang), d.angle())) < deg_to_rad(50.0) + 0.1:
			return true
	for p in e.get("vtrail", []):
		if g.combat.ground_d(q, p.pos) < 24.0 + pad * 0.5:
			return true
	var ms: Array = e.get("mounds", [])
	if not ms.is_empty():
		var head: Vector2 = ms[ms.size() - 1].pos
		if q.distance_to(head) < 60.0 + pad:
			return true
	return false

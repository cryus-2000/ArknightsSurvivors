## 纠缠藤蔓（3:30）/ 古老藤蔓（7:00）：主轴与数值 docs/393 §2.5–§2.6，招式 §11.4（11-25 差异化定稿），尺寸 §12.4（威慑改数）。
## 主轴「引火」：环境伤害让它脆弱、受伤 ×2.0（on_env，冰爆虫爆炸同样算，mech_foes.env_blast）。
## 纠缠：场上 4 个熔岩口，每 10 秒 2 个依次喷发（① r130、预警 1.5，11-30 从 r70 / 1.2 改；队长 15%）；喷发时藤蔓在圈里 → 脆弱 10 秒。二幕熔岩口之间连裂缝，
## 沿裂缝烧过去（② 393 半宽 24，代码 wid 48：wid 和画面是设计的 2 倍，判定带（wid + 12 队长半径）60 对 36 约 1.67 倍，docs/448 §4 第 5 条）。（口数 / 节奏后来改过，现行见 _vents_follow / _erupt_one）
## 古老：没有熔岩口；主轴 12-03 §16.7 改「活性源石」（_ori），「高能源石虫」对调到纠缠（_bugs，每 14 秒 2 只、二幕 3 只）；下面这句是 11-25 原设计：
##   每 12 秒从场边来 3 只「高能源石虫」（占位：染污躯壳带结晶标记；二幕 5 只），死后留结晶 1.0 秒（二幕 1.5）爆开 r60，藤蔓在范围里脆弱 6 秒。
## 招：一幕 A 抽击·荆地 ③ / B 致幻缠绕 ② S 形（每 3 次攻击一次）/ C 落种·食草花 ①（接近触发）/ D 缠绕 ④（根须弧线爬向队长，留荆棘）；常驻「荆刺」地刺 / 藤鞭；
## 二幕加 E 根网（6 根蜿蜒根）/ F 焚根（脆弱结束自动放，身边 6 团火）；古老加 G 盘根（9 步追踪根），冷却 ×0.9。
## 持续压力「藤痕」：走过的路留 6 秒藤痕（每秒 2%）；熔岩口喷发时，连着喷口的藤痕一起着火 2 秒（踩上每秒 4%，不再叠藤痕；B4）。
## 位移「破土」（§12.4；11-28 r4 冷却 12 → 9）：每 9 秒钻地 1.0 秒，从队长侧面 320 处钻出，钻出圈 r 150（预警 1.65 秒）；不选熔岩口 r 内的落点。
## 出招组（每幕 2）：一幕「抽缠」A→B、「落种」C→D→A；二幕「根网」E→B→A、「缠绕」D→C；古老二幕「缠绕」换「盘根」G→E。
## 11-28 表现改版（docs/393 §14.6）：主要表现 = 根须钻地破土，熔岩口喷发为辅。常驻「荆刺」（地刺 / 藤鞭）删掉；B 改地下根追踪后破土；
## D 缠绕的根尖 / 荆棘弹改成往里长的地面根线；E 根网爬过熔岩口会引爆它；G 盘根改两条地下根同时追；破土点离熔岩口 ≤90 也会引爆。
## 弹只剩余波：熔岩喷发溅火星、破土崩土块、抽击 / 食草花甩几根荆刺（_chips）。
## 画面占位；未做：藤痕减速 0.85（要动公共移动代码）。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const LASH_R := 200.0   # 11-28 难度 r3：170 → 200（+18%，覆盖面属数值，协调人授权）
# 12-22 §19 #1 弹形按元素分（docs/393 §19、docs/448 §3）：荆刺 = 菱形长弹，土块 = 圆珠；大地之怒崩的大档土块画大一号（同木裂大档冰块 8.5）。
# 火星 / 熔岩团的弹形与暖色待定（docs/448 §4），先照旧
const THORN := {"bshape": "diamond", "bR": 7.0}
const CLOD := {"bshape": "orb", "bR": 6.0}
const CLOD_S := {"bshape": "orb", "bR": 4.5}   # 用户 12-22 定：背景弹用小档——根涌（古老压力层）崩的土块，配 tier 0（bR 4.5 = 小档画面，6 会画得比判定大）
const CLOD_L := {"bshape": "orb", "bR": 8.5, "life": 1.2}   # 12-22 第三步补充 B24：大地之怒自身圈 r150，土块从圈心飞 150 × 1.0 正好停在圈边（重击大弹大半落在已结算的圈里）→ 飞 1.2 秒（180，出圈 ≥30）
const LOB_SEP := 90.0   # §19 #5：同一轮落点圈（r45）互相尽量 ≥ 1 个直径（按地面椭圆距离 ground_d，同圈的判定和画法；_apart 抽 30 次取最远，不保证）


func _old(e: Dictionary) -> bool:
	return e.type == "vine2"


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	e.cd_k = (0.81 if _old(e) else 1.0) * Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 11-26 中期加强：出招间隔倍率；12-03 古老 0.9 → 0.81（中期线 40 / 90 冷却兜底）
	var c: Vector2 = center(e)
	if not _old(e):
		_vents_follow(e)
		_bugs(e, 14.0, 2 if act_i(e) < 1 else 3)   # 12-03 §16.7 协调人：高能源石虫按原作（关卡「自然之怒」）对调到纠缠
	else:
		_root_surge(e)
		_ori(e, dt)   # 12-03 §16.7 协调人选 ①：古老主轴改「活性源石」（结晶虫移除）
	# F 焚根：脆弱结束自动放（不占出招）
	if e.get("burning", false) and float(e.get("vuln_until", 0.0)) <= g.t:
		e.burning = false
		if act_i(e) >= 1:
			_f_fire(e)
	_trail(e, dt)
	_thorns(e)
	_flowers(e)
	_burrow(e, ready)
	_tick_roots(e)
	_vbeat(e, ready, dist)
	_group_pick(e, ready, dir, dist)


## ---- 活性源石（古老主轴，12-03 §16.7 协调人选 ①）。
## 原作依据：PRTS「ISW-NO 大地醒转」特殊地形「活性源石」——部署在上面的我方干员和经过的敌方单位，每秒受 150 真实伤害，攻击力 +50%、攻速 +50（300 秒）。
## （PRTS 页面没写内部代码；它对应 §1.5 的 tile_infection 是按关卡和效果推断的。）
## 本作：开场在场上铺 4 块活性源石（r 70，两两 ≥220，离藤蔓 / 队长出场点 ≥160），一直在。
##   队长站在上面：全队攻击 ×1.5、攻速 ×1.5，每秒掉 2.5% 最大生命（不致死，最低留 1 点）——站上去换输出；
##   藤蔓站在上面：它的招伤害 ×1.5（dmg_k），每秒掉 0.3% 最大生命——别让它踩着源石打你。
## 数值换算（2.5% / 0.3% / ×1.5 攻速）和「不致死」是本作拟；反应 = 取舍（站上去换输出）+ 把藤蔓从源石上引开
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


## 高能源石虫（纠缠，12-03 §16.7：原作「自然之怒」同场敌人）：每 iv 秒从队长身边 420 处来 n 只（占位：染污躯壳带结晶标记 crystal_of），
## 死后结晶爆开（on_crystal：r60，队长 12%，环境伤害 → 藤蔓在范围里脆弱）。玩家要在藤蔓身边打掉虫（借怪）
func _bugs(e: Dictionary, iv: float, n: int) -> void:
	if not e.has("bug_t"):
		e.bug_t = g.t + 6.0
	if g.t < float(e.bug_t):
		return
	e.bug_t = g.t + iv
	var a0: float = g.rng_enemy.randf() * TAU
	for k in n:
		var p: Vector2 = g.ppos + Vector2.from_angle(a0 + TAU * k / float(n)) * 420.0
		var m: Dictionary = g.spawner.spawn_enemy("husk", p)
		m["crystal_of"] = int(e.id)


func _l() -> Array:
	return ["地火", 12.0, 0.0, 9999.0, _l_fire]


## ---- 招式表 [名, 冷却, 最近, 最远, 函数]
func _a() -> Array:
	return ["抽击·荆地", 4.0, 0.0, 220.0, _a_lash]


func _b() -> Array:
	return ["致幻缠绕", 7.0, 0.0, 700.0, _b_root]   # 11-28 r4：冷却 10 → 7


func _c() -> Array:
	return ["落种·食草花", 8.0, 0.0, 9999.0, _c_flower]


func _d() -> Array:
	return ["缠绕", 7.0, 0.0, 9999.0, _d_coil]   # 11-28 r4：冷却 9 → 7


func _e() -> Array:
	return ["根网", 12.0, 0.0, 9999.0, _e_roots]


func _g() -> Array:
	return ["盘根", 11.0, 0.0, 9999.0, _g_track]


func _h() -> Array:
	return ["大地之怒", 11.0, 0.0, 9999.0, _h_quake]


func moves(e: Dictionary) -> Array:
	# 12-03 节奏卡「抽、抽、缠」（docs/393 §16.2）：藤鞭（抽击 / 根鞭）和致幻缠绕走主拍 _vbeat，不进出招表；出招表每幕 2 招
	# 12-03 §16.7：纠缠二幕 根网 → 地火（直线第 3 招删掉）；古老二幕仍是盘根
	if act_i(e) >= 1:
		return [_h(), _g() if _old(e) else _l()]
	return [_h(), _d()]


func all_moves(e: Dictionary) -> Array:
	var a: Array = [_h(), _a(), ["根鞭", 3.0, 0.0, 9999.0, _w_whip], ["致幻缠绕", 10.0, 0.0, 9999.0, _b_root_force], _d()]
	a.append(_g() if _old(e) else _l())
	return a.map(func(m): return [m[0], m[1], 0.0, 9999.0, m[4]])


## 出招组：每 9 秒（古老 ×0.9）起一组，一幕「大地之怒 → 缠绕」、二幕「大地之怒 → 根网（古老：盘根）」交替
func _groups(e: Dictionary) -> Array:
	if act_i(e) < 1:
		return [[_h()], [_d()]]
	return [[_h()], [_g()] if _old(e) else [_l()]]


## ---- 主拍「藤鞭」（12-03 节奏卡，docs/393 §16.2；原作攻击间隔 3.0 / 古老 2.5、【致幻缠绕】数次攻击后晕眩）：
## 固定 3.0 秒（古老 2.5）一拍，数 1、2、3 循环：第 1、2 拍抽击（队长 ≤260）或根鞭（远），第 3 拍致幻缠绕（两条地下根追过来破土）。
## 钻地 / 出招占用中 / 冻僵时主拍顺延（不叠在招式上），之后从顺延处重新计时
const VB_NEAR := 260.0


func _vbeat(e: Dictionary, _ready: bool, dist: float) -> void:
	var iv: float = 2.5 if _old(e) else 3.0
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
		e.grp_t = g.t + 9.0 * float(e.get("cd_k", 1.0))
	while not q.is_empty():
		var m: Array = q.pop_front()
		e.grp = q
		var busy: float = cast(e, m, dir, dist)   # 12-22 第三步补充 P0：共用出招入口（§19 #3 A 档按招让路，见 quiet_moves）
		if busy >= 0.0:
			_cd(e, str(m[0]), float(m[1]) * float(e.get("cd_k", 1.0)))
			e.busy_t = g.t + busy + MC.REC1
			return
	e.grp = []   # 12-03：组外不再按表补招，空档留给主拍藤鞭


## §19 #3 A 档让路的招（12-22 第三步补充 P0）：大地之怒（崩土块 + 引爆近处熔岩口，静场盖到连锁喷发的余波）、地火 / 盘根（大范围 / 弹图案）；
## 缠绕是短的纯预警招、主拍藤鞭不算招，都不让。让路的层：纠缠常驻直线熔岩团（喷口吐弹）、古老根涌，期间暂停计时
func quiet_moves(e: Dictionary) -> Array:
	return ["大地之怒", "盘根"] if _old(e) else ["大地之怒", "地火"]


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


## 离 p 最近的几只小怪的方向（大地之怒的根线优先指向小怪群）
func _mob_dirs(p: Vector2, k: int) -> Array:
	var ms: Array = []
	for m in g.enemies:
		if not m.dead and not m.boss and not m.get("chest", false) and (m.pos as Vector2).distance_to(p) < 520.0:
			ms.append(m)
	ms.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(p) < (y.pos as Vector2).distance_to(p))
	return ms.slice(0, k).map(func(m): return ((m.pos as Vector2) - p).angle())


## ---- H 大地之怒（11-30 角色节奏「大地」：长蓄力、少而巨大的爆发；本作拟，取关卡「自然之怒」「大地醒转」）：
## 本体蓄力 1.7 秒（扎根、身体压低，pose 标在 1.7 秒出手）→ 一次爆发：自身圈 r 150（锁定 ≥1.64）+ 3–4 道根线（393 半宽 22，代码 wid 44：wid 和画面是设计的 2 倍，判定带（wid + 12）56 对 34 约 1.65 倍，docs/448 §4 第 5 条；同时结算）；
## 12-22：自身圈 r130 → 150、预警 1.5 → 1.7（docs/359 §2.6 近战半径 ≥150；docs/448 §3）。
## 12-03 去米字：第 1 条指向队长（±15°），其余指向最近的小怪方向（±25°），没有就随机，任意两条 ≥35°；长度各自 380–560 随机。
## 爆发时 300 内的熔岩口连锁喷发（12-22 docs/448 C3：由近到远、每口隔 0.3 秒；原来同时），崩出 12 块大档土块（§19 #2 重击用大档）。冷却 11，每幕连段打头
const QUAKE_R := 150.0
const QUAKE_T := 1.7


func _h_quake(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_count(e)
	pose(e, QUAKE_T)
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = e.pos
	var a0: float = (g.ppos - c).angle()
	var angs: Array = _scatter_angles(a0, deg_to_rad(15.0), _mob_dirs(c, 3), deg_to_rad(25.0), rng.randi_range(3, 4), deg_to_rad(35.0))
	var w := w_self(e, QUAKE_R, QUAKE_T, 0.24, "大地之怒", {"shake": 2.5})   # 结算轻震（docs/429 第 6 项 C2）
	for a in angs:
		w_line(e, float(a), rng.randf_range(380.0, 560.0), 44.0, QUAKE_T, 0.16, "", {"lock": false, "pos": c, "mv": "大地之怒"})
	w.cb = func(_ww):
		_chips(e, c, a0, 12, PI, CLOD_L, 2)
		var vs: Array = (e.get("vents", []) as Array).filter(func(v): return (v as Vector2).distance_to(c) <= 300.0)
		vs.sort_custom(func(x, y): return (x as Vector2).distance_to(c) < (y as Vector2).distance_to(c))
		for i in vs.size():
			var v: Vector2 = vs[i]
			if i == 0:
				_erupt_one(e, v)
			else:
				later(e, 0.3 * float(i), func(): _erupt_one(e, v))
	return QUAKE_T + 0.4


## ---- A 抽击·荆地（③，主拍第 1、2 拍、队长 ≤260 时）：100° 扇形 r 200，预警 2.0（追踪 0.3、锁定 1.7；12-03 节奏卡：原 1.7 双抽 → 单抽，
## 节拍改由主拍 3.0 秒给），22%；抽过的扇区长出荆棘 2 秒（每 0.5 秒站在里面 2%），鞭梢甩 3 根荆刺。
## 12-22 docs/448 B7：原预警 1.0（锁定 0.7）低于底线——扇形侧向半宽 153 →（153 + 12）÷ 105 + 0.1 = 1.67，锁定补到 1.7
const LASH_T := 2.0


func _a_lash(e: Dictionary, dir: Vector2, _d: float) -> float:
	_count(e)
	pose(e, LASH_T)
	var w := w_cone(e, dir.angle(), deg_to_rad(50.0), LASH_R, LASH_T, 0.22, "抽击·荆地", {"track": 0.3})
	w.cb = func(ww):
		_chips(e, e.pos + Vector2.from_angle(float(ww.ang)) * LASH_R, float(ww.ang), 3, 0.5, THORN)
		if not e.has("thorns"):
			e["thorns"] = []
		e.thorns.append({"pos": e.pos, "ang": float(ww.ang), "until": g.t + 2.0, "next": g.t + 0.5})
	return LASH_T + 0.2


## ---- 根鞭（主拍第 1、2 拍、队长 >260 时；12-03 本作拟：近战藤蔓够不着时一条根沿地面朝队长抽出去）：直线，长 = 到队长 + 60（封顶 600），
## 393 半宽 22，代码 wid 44（docs/448 §4 第 5 条），预警 1.0（追踪 0.3、锁定 0.7），14%；鞭梢崩 3 块土块，梢上 90 内的熔岩口被引爆
func _w_whip(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_count(e)
	pose(e, 1.0)
	var p: Vector2 = e.pos
	var ln: float = clampf(p.distance_to(g.ppos) + 60.0, 200.0, 600.0)
	var w := w_line(e, (g.ppos - p).angle(), ln, 44.0, 1.0, 0.14, "根鞭", {"track": 0.3, "pos": p, "fx": "whip"})
	w.cb = func(ww):
		var tip: Vector2 = p + Vector2.from_angle(float(ww.ang)) * float(ww.len)
		_chips(e, tip, float(ww.ang), 3, 0.6, CLOD)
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


## 持续伤害区（荆地 / 焚痕）每跳：按队长最大生命的固定比例（同藤痕；12-22 docs/448 B4：原来走 pd 会乘 pat_x，
## 每跳是设计值的 12–18 倍、顶到 hit_cap 36%；spec/bullets 持续 ≤ 4% / 秒）
func _hit_at(e: Dictionary, pos: Vector2, r: float, pct: float) -> void:
	g.tele.warn_damage({"shape": "circle", "pos": pos, "r": r, "owner": e, "dmg": g.max_hp * pct, "act": "lob", "corrode": 0.0, "mv": "藤痕/荆地/焚痕"})


## ---- B 致幻缠绕（11-28 改地下根）：每 3 次攻击后一次。根须钻进地里，地面隆起一条土线朝队长追（每 0.1 秒走 42、最多转 20°），
## 追到离队长 ≤50 或走满 14 步后破土：破土圈 r 75（11-28 r3 从 60 放大；锁定按公式 0.95），队长 16%（古老 25%，两条根，开局左右各偏 25°）；破土崩 4 块土块；
## 破土点离熔岩口 ≤90 时那个口提前喷发。土线（e.mounds）只画不判
func _b_root(e: Dictionary, dir: Vector2, d: float) -> float:
	if int(e.get("atk_n", 0)) < 1:   # 11-28 r4：每 3 次攻击 → 每 1 次（远程队长不进抽击范围时原来几乎不出）
		return -1.0
	return _b_root_force(e, dir, d)


func _b_root_force(e: Dictionary, _dir: Vector2, _d: float) -> float:
	e.atk_n = 0
	var a: float = (g.ppos - e.pos).angle()
	if _old(e):   # 12-03 §16.7：古老的破土命中 → 缠住队长（_surface 里 root）
		_root_go(e, e.pos, a - 0.44, 0, 14, 0.25, "致幻缠绕", 24.0, 52.0, 1.0)
		_root_go(e, e.pos, a + 0.44, 0, 14, 0.25, "", 24.0, 52.0, -1.0)
	else:
		_root_go(e, e.pos, a - 0.44, 0, 14, 0.16, "致幻缠绕", 24.0, 52.0, 1.0)   # 11-28 r4：纠缠也两条根（左右各偏 25°），每步 42 → 52、转角 20° → 24°
		_root_go(e, e.pos, a + 0.44, 0, 14, 0.16, "", 24.0, 52.0, -1.0)
	return 1.0


## 12-22 docs/448 B3：两条根 / 两链不再朝队长本人钻，各朝队长一侧的点钻（side ±1：垂直于藤蔓 → 队长方向偏 min(SIDE_OFF, 离队长 × 0.5)，
## 越近越收），一路保持两侧夹 / V 形，最后在队长身边合拢（原来左右各偏 25° / 30° 起步、每步朝队长转 ≤24° / 30°，一两步后两条就塌成一路）
const SIDE_OFF := 150.0


func _side_pt(e: Dictionary, from: Vector2, side: float) -> Vector2:
	if side == 0.0:
		return g.ppos
	var nv: Vector2 = (g.ppos - e.pos).orthogonal()
	nv = nv.normalized() if nv.length() > 1.0 else Vector2.UP
	return g.ppos + nv * side * minf(SIDE_OFF, from.distance_to(g.ppos) * 0.5)


## 地下根往前钻一步（B 致幻缠绕）：每步重新朝队长当前位置一侧的点转（最多 turn 度，side 见 _side_pt），步长 stp；钻满 left 步或贴近队长就破土
func _root_go(e: Dictionary, from: Vector2, a: float, i: int, left: int, pct: float, nm: String, turn: float, stp: float, side := 0.0) -> void:
	if e.get("dead", false):
		return
	var want: float = (_side_pt(e, from, side) - from).angle()
	a += clampf(wrapf(want - a, -PI, PI), -deg_to_rad(turn), deg_to_rad(turn))
	var p: Vector2 = g.combat.arena_clamp(from + Vector2.from_angle(a) * stp, 40.0)
	if not e.has("mounds"):
		e["mounds"] = []
	e.mounds.append({"pos": p, "until": g.t + 1.6})
	if left <= 1 or p.distance_to(g.ppos) <= 50.0:
		_surface(e, p, 75.0, pct, nm, _old(e) and turn == 24.0)   # 11-28 r3：破土 r 60 → 75；古老致幻缠绕（turn 24，盘根是 30）带缠绕
		return
	later(e, 0.1, _root_go.bind(e, p, a, i + 1, left - 1, pct, nm, turn, stp, side))


## 破土：r 圈（锁定按公式），到点崩 4 块土块；离熔岩口 ≤90 的那个口提前喷
## 古老【致幻缠绕】（原作数次攻击后晕眩我方，stun 15）：root = true 时破土命中队长 → 根须缠腿减速 1.2 秒，冲刺立刻挣开。
## 用户 12-22 定：不再定身队长（docs/38：硬控只打编队，永远不打主控；12-03 §16.7 曾写 g.root_t 定身 1.2 秒）。倍率用 frost 减速的 0.6（combat.ctrl_slow），
## Boss 战里同样有移速下限 0.7（180 → 126 px/秒）；走 slow_leader 的单独种类 entangle，不写 g.frost——那是全局一个计时，冲刺清它会把小怪给的寒冷一起清掉
const ROOT_T := 1.2
const ROOT_MULT := 0.6


func _surface(e: Dictionary, p: Vector2, r: float, pct: float, nm: String, root := false) -> void:
	var w := w_circle(e, p, r, (r + 12.0) / 105.0 + 0.12, pct, nm, {"lock": nm != "", "fx": "root" if root else "", "mv": "致幻缠绕"})
	w.cb = func(_ww):
		if root and g.combat.ground_d(g.ppos, p) < r and g.invuln <= 0.0 and g.dash_t <= 0.0:   # 和伤害同一个圈，画即判（12-22 四次复核：原来多判 10 px）
			g.combat.slow_leader("entangle", ROOT_T, ROOT_MULT)   # 冲刺挣开：combat.DASH_SLOWS
			e["rooted_at"] = g.t   # 画面：根须缠腿

		_chips(e, p, (p - e.pos).angle(), 4, PI * 0.6, CLOD)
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


## 余波：n 根短程荆刺 / 土块 / 火星，沿 ang 两侧 ±spread 散开，飞约 150 就消失（大档土块 180）。
## el = 弹形（THORN 荆刺 / CLOD 土块 / CLOD_L 大档土块 / CLOD_S 小档土块；空 = 火星，照旧），tier = 档位（§19 #2：重击 2，余波主体 1，背景层 0）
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


## ---- C 落种·食草花（① 接近触发）：种荚落地（r 50 圈 0.9 秒，只画不伤）长成一朵食草花；4 秒内队长走进 r 50，它抖 0.7 秒再合上（15%）
func _c_flower(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_count(e)
	var p: Vector2 = g.combat.arena_clamp(g.ppos + g.pvel.limit_length(float(g.speed) * 1.5) * 0.4, 60.0)
	var w := w_circle(e, p, 50.0, 0.9, 0.0, "落种·食草花", {"lock": true})
	w.cb = func(_ww):
		if not e.has("flowers"):
			e["flowers"] = []
		e.flowers.append({"pos": p, "until": g.t + 4.0, "armed": false})
	return 1.2


func _flowers(e: Dictionary) -> void:
	if not e.has("flowers") or e.flowers.is_empty():
		return
	var keep: Array = []
	for f in e.flowers:
		if float(f.until) <= g.t and not f.armed:
			continue
		if f.armed:
			if g.t >= float(f.close_t):
				continue
			keep.append(f)
			continue
		keep.append(f)
		if g.combat.ground_d(g.ppos, f.pos) < 50.0 + 10.0:
			f.armed = true
			f.close_t = g.t + 0.7
			var fw := w_circle(e, f.pos, 50.0, 0.7, 0.18, "", {"lock": false, "mv": "落种·食草花"})
			var fp: Vector2 = f.pos
			fw.cb = func(_ww): _chips(e, fp, (g.ppos - fp).angle(), 3, 0.7, THORN)   # 11-28：合上时 10 发弹圈 → 3 根荆刺
	e.flowers = keep


## ---- D 缠绕（11-28 改地面根线）：队长身边 3–4 个地点拱起土包（0.8 秒），每处一条根须破土、沿弯线往队长原位长（4 节，
## 393 半宽 18，代码 wid 44（docs/448 §4 第 5 条），第 k 节 0.8 + 0.15k 秒结算，12%）；背离藤蔓那一侧不出根（缺口）。
## 12-03 去米字：落点角度在整圈里随机取（任意两处 ≥50°），起点半径各自 300–380 随机
func _d_coil(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_count(e)
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = g.ppos
	var ga: float = (c - e.pos).angle()
	var want: int = rng.randi_range(3, 4)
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
		w_circle(e, st, 30.0, 0.8, 0.0, "", {"lock": false, "mv": "缠绕"})
		var sg: float = 1.0 if n % 2 == 0 else -1.0
		var prev: Vector2 = st
		for k in 4:
			var u: float = float(k + 1) / 4.0
			var q: Vector2 = st.lerp(c, u) + (c - st).orthogonal().normalized() * sin(PI * u) * 50.0 * sg
			w_line(e, (q - prev).angle(), prev.distance_to(q) + 6.0, 44.0, 0.8 + 0.15 * k, 0.12, "缠绕" if n == 0 and k == 0 else "", {"pos": prev, "lock": n == 0 and k == 0, "vseg": k, "vn": 4, "mv": "缠绕"})   # vseg：画面按第几节收细
			prev = q
		n += 1
	return 1.6


## ---- E 根网（二幕）：3–4 根主根从藤蔓脚下乱窜着爬出去（每节 170，400/秒），根尖路线提前 1.0 秒画出；
## 12-03 去米字：一根朝队长，其余随机角（任意两根 ≥40°）；每根 3–5 节不等，每节在上一节方向上随机转 ±35°（不再是 sin 平滑摆动）。
## 根爬过一段的同时那段两侧冒刺（每段一条直线，半宽 48）
func _e_roots(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var rng: RandomNumberGenerator = g.rng_enemy
	var c: Vector2 = e.pos
	var angs: Array = _scatter_angles((g.ppos - c).angle(), 0.0, [], 0.0, rng.randi_range(3, 4), deg_to_rad(40.0))
	var r := 0
	for a0 in angs:
		var a: float = float(a0)
		var prev: Vector2 = c
		var dist := 0.0
		var segs: int = rng.randi_range(3, 5)
		for k in segs:
			if k > 0:
				a += rng.randf_range(-deg_to_rad(35.0), deg_to_rad(35.0))
			var q: Vector2 = prev + Vector2.from_angle(a) * 170.0
			dist += 170.0
			var w := w_line(e, (q - prev).angle(), 172.0, 48.0, 1.0 + dist / 400.0, 0.10, "根网" if r == 0 and k == 0 else "", {"pos": prev, "lock": r == 0 and k == 0, "vseg": k, "vn": segs, "mv": "根网"})
			var qq: Vector2 = q
			w.cb = func(_ww): _vent_near(e, qq, 90.0)   # 11-28：根爬过熔岩口就引爆它
			prev = q
		r += 1
	return 2.0


## ---- F 焚根（二幕，脆弱结束自动放）：抖落燃烧的树皮，身边落成 6 团火（r 30，0.8 / 0.5）
func _f_fire(e: Dictionary) -> void:
	var rng: RandomNumberGenerator = g.rng_enemy
	var angs: Array = _scatter_angles(rng.randf() * TAU, 0.0, [], 0.0, 6, deg_to_rad(40.0))   # 12-03：不再等角排一圈
	for k in angs.size():
		var p: Vector2 = e.pos + Vector2.from_angle(float(angs[k])) * rng.randf_range(90.0, 150.0)
		w_circle(e, p, 30.0, 0.8, 0.10, "", {"lock": false, "mv": "焚根"})


## ---- G 盘根（古老，11-28 改）：两条古老根系同时从脚下朝队长钻过来（左右各偏 30°），每条 5 个破土点（r 55，11-28 r3 从 45 放大；0.9 / 0.74，14%），
## 每步 70、最多转 30°、间隔 0.25–0.35 秒随机；每个破土点崩 2 块土块，离熔岩口 ≤90 会引爆
func _g_track(e: Dictionary, _dir: Vector2, _d: float) -> float:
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
	var w := w_circle(e, p, 55.0, 0.9, 0.14, "盘根" if named and k == 0 else "", {"lock": named and k == 0, "mv": "盘根"})
	w.cb = func(_ww):
		_chips(e, p, a, 2, 0.8, CLOD)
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


## ---- 位移「破土」（§12.4）：每 9 秒钻地 1.0 秒（11-28 r4 冷却 12 → 9），从队长侧面 320 处钻出（离熔岩口 <110 就换另一侧），钻出圈 r 150（预警 1.65，16%）（12-22 docs/448 D1 改正注释）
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
	e.under = true
	e.busy_t = g.t + 1.8
	var w := w_circle(e, to, 150.0, 1.65, 0.16, "", {"lock": false, "mv": "破土"})   # 12-22 docs/448 B7：r150 底线（150 + 12）÷ 105 + 0.1 = 1.64，1.6 → 1.65
	later(e, 1.0, func(): e.pos = to)
	w.cb = func(_ww):
		e.under = false
		_chips(e, to, (g.ppos - to).angle(), 4, PI * 0.6, CLOD)


## ---- 古老藤蔓压力层「根涌」（11-30，docs/393 §15.10.3；关卡「大地醒转」：「最古老的植物也起身向着北方而去」，本作拟）：
## 每 1.5 秒（二幕 1.2；11-30 云端由 1.2 / 1.0 放慢，12-22 docs/448 D1 改正注释）古老根系在队长 0.4 秒后的位置周围破土 5 处（0–110 内，r 45，预警 1.0 / 锁定 ≥0.6），破土时各溅 4 块土块（飞 150）。
## 单发：破土 8%、土块 5%（都不吃 pat_x）。压力来源 = 场地。
## 12-22 第三步补充 P0（§19 #3 A 档）：本招让路期间暂停计时，整轮（破土 + 土块）顺延（C3 原为「照常破土、只是不崩土块」）
func _root_surge(e: Dictionary) -> void:
	if e.get("coma", false) or e.get("under", false):
		return
	if q_hold(e, "rs_t") or g.t < float(e.get("rs_t", 0.0)):
		return
	e.rs_t = g.t + (1.2 if act_i(e) >= 1 else 1.5) / dens_k(e)   # 11-30 云端：古老 47% 偏难 → 1.2 / 1.0 → 1.5 / 1.2；12-22 D1 ÷ boss/<种类>_dens
	var ppx: float = maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))
	var rng: RandomNumberGenerator = g.rng_enemy
	var pp: Vector2 = g.combat.arena_clamp(g.ppos + g.pvel.limit_length(150.0) * 0.4, 50.0)
	var pts: Array = []
	for k in cnt_k(e, 5, "src"):   # 12-22 D1：处数 × boss/<种类>_src
		var q: Vector2 = pp if k == 0 else _apart(pp, 110.0, pts, LOB_SEP)   # 12-22 §19 #5：第一处固定落在预测点 pp，其余离已有点尽量 ≥90（第三步补充 B19：原写「互相 ≥90，不叠」不成立）
		pts.append(q)
		var w := w_circle(e, q, 45.0, 1.0, 0.08 / ppx, "", {"lock": false, "root": true, "mv": "根涌"})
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


## ---- 地火（纠缠二幕，12-03 §16.7：地形 + 卡时机；原作熔岩地块 tile_volcano，关卡「自然之怒」：地表迸出熔岩）：
## 取离队长最近的 3 个熔岩口（不够 2 个就不出），从离藤蔓最近的那个起排成喷发链，各口亮顺序号（seq 1–3），
## 第 k 个口在 FIRE_T0 + 0.6k 秒喷发（r 130，15%，环境伤害照旧——藤蔓在圈里也脆弱）；口之间的裂缝在前一个口喷完后 0.3 秒烧过去（393 半宽 24，代码 wid 48，docs/448 §4 第 5 条；12%）。
## 看准顺序从已经喷过的口那边穿过去；把藤蔓引到最后一个口上在规则上成立，实际很难引到（docs/448 §4 第 17 条）。「串链 + 顺序号」是本作拟。
## 12-22 二次复核 vine:F3：只锁首口（同缠绕 / 盘根 lock: k == 0），后两口和裂缝不锁身，藤蔓照常朝队长走（393:3023「也可以把藤蔓引到最后一个口」，第三轮复核 docs:F8：实际很难做到）；
## 原来三口和裂缝全锁，藤蔓定身到末口结算（2.66 秒）
const FIRE_T0 := 1.46   # 12-22 docs/448 B7：首口 r130 底线（130 + 12）÷ 105 + 0.1 = 1.45，原 1.2；后两口照旧每口 +0.6 顺延


func _l_fire(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var vs: Array = e.get("vents", []).duplicate()
	if vs.size() < 2:
		return -1.0
	vs.sort_custom(func(x, y): return (x as Vector2).distance_to(g.ppos) < (y as Vector2).distance_to(g.ppos))
	vs = vs.slice(0, 3)
	vs.sort_custom(func(x, y): return (x as Vector2).distance_to(e.pos) < (y as Vector2).distance_to(e.pos))
	pose(e, 0.6)
	for k in vs.size():
		var p: Vector2 = vs[k]
		var key: String = "vt_%d_%d" % [int(p.x), int(p.y)]
		e[key] = g.t + FIRE_T0 + 0.6 * k + 3.0   # 链里的口这段时间不再被别的招提前引爆
		var w := w_circle(e, p, 130.0, FIRE_T0 + 0.6 * k, 0.15, "地火" if k == 0 else "", {"lock": k == 0, "seq": k + 1, "fx": "fire_chain", "mv": "地火"})
		w.cb = func(_ww):
			_ignite(e, p, 130.0)
			_chips(e, p, (g.ppos - p).angle(), 4, PI)
			if g.foe != null:
				g.foe.env_blast(p, 130.0, 10.0)
		if k > 0:
			var q: Vector2 = vs[k - 1]
			w_line(e, (p - q).angle(), q.distance_to(p), 48.0, FIRE_T0 + 0.6 * (k - 1) + 0.3, 0.12, "", {"pos": q, "lock": false, "mv": "地火"})
	e.move_name = "地火"
	e.move_t = g.t
	return FIRE_T0 + 0.6 * float(vs.size() - 1) + 0.4


## ---- 熔岩口跟着藤蔓走（11-30 用户定，docs/393 §15.10；关卡「自然之怒」：「萨米的地表迸出熔岩」；图鉴：「很容易受到火焰影响」）：
## 藤蔓走过的地面裂开熔岩口——每 3.5 秒，在它 4.5 秒前站过的位置开一个新口（离别的口 ≥120、离队长 ≥110），最多 6 个，多了先封最老的。
## 每个口开出 3.5 秒后第一次喷发，之后每 6 秒喷一次（① r130，预警 1.5）；口一直在往外吐熔岩团：每 1.6 秒朝队长甩 3 团（±0.3 弧度，150 px/秒，飞 2.4 秒）（12-22 docs/448 D1 改正注释：原写 r110 / 1.3、每 1.2 秒 4 团 ±0.36 飞 360）。
## 藤蔓追着队长走，熔岩口就一路铺在队长身后和身边——打不到人的问题由场地解决；把藤蔓引到正在喷的口上，它照样脆弱（火焰弱点）。
## 二幕：口喷发时顺着裂缝烧到上一个口（② 直线，393 半宽 24，代码 wid 48，docs/448 §4 第 5 条）
func _vents_follow(e: Dictionary) -> void:
	if not e.has("vents"):
		e["vents"] = []
		e["vent_next"] = []
		e["vent_spit"] = []
		e["vpath"] = []
		e["vent_new_t"] = g.t + 2.0
	if g.t >= float(e.get("vpath_t", 0.0)):
		e.vpath_t = g.t + 0.3
		e.vpath.append(e.pos)
		if (e.vpath as Array).size() > 15:   # 4.5 秒前的位置（藤蔓 30 px/秒，离它约 135；首喷时它已走开约 240，不会自己站在火里）
			e.vpath.pop_front()
	var vs: Array = e.vents
	if g.t >= float(e.vent_new_t) and not (e.vpath as Array).is_empty() and not e.get("under", false):
		e.vent_new_t = g.t + 3.5 / dens_k(e)   # 12-22 D1：新口 / 喷发 / 吐弹 / 落点的间隔都 ÷ boss/<种类>_dens
		var np: Vector2 = e.vpath[0]
		var ok: bool = np.distance_to(g.ppos) >= 110.0
		for v in vs:
			if (v as Vector2).distance_to(np) < 120.0:
				ok = false
		if ok:
			if vs.size() >= 6:
				vs.pop_front()
				e.vent_next.pop_front()
				e.vent_spit.pop_front()
			vs.append(np)
			e.vent_next.append(g.t + 3.5)
			e.vent_spit.append(g.t + 1.0)
			if g.mech("fx") == null:   # 有萨米特效机制时开口动画由 mech_fx._vent_open 画（细橙裂纹读成蜘蛛）
				g.fx.append({"kind": "gcrack", "pos": np, "r": 50.0, "life": 0.8, "max": 0.8, "col": Color(1.0, 0.45, 0.15), "enemy": true, "opts": {"n": 6}})
	var ppx: float = maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))
	var vq: bool = quiet_now(e)   # 12-22 第三步补充 P0（§19 #3）：本招让路期间直线熔岩团暂停计时（原来照样计时、这一排不甩）
	var vk: float = q_k(e)   # 二次复核：按档位 k 后挪（1 全停，0.5 半速）
	for i in vs.size():
		var p: Vector2 = vs[i]
		if vq:
			e.vent_spit[i] = float(e.vent_spit[i]) + float(e.get("q_dt", 0.0)) * vk
		if g.t >= float(e.vent_next[i]):
			e.vent_next[i] = g.t + 6.0 / dens_k(e)
			_erupt_one(e, p, "喷口喷发")
			if act_i(e) >= 1 and i > 0:
				var q: Vector2 = vs[i - 1]
				later(e, 1.3, func():
					var w2 := w_line(e, (q - p).angle(), p.distance_to(q), 48.0, 1.0, 0.15, "", {"pos": p, "lock": false, "mv": "喷口喷发"})   # 12-22 第三步补充 B18：二幕裂缝也不锁身（原 lock true，每次喷发再锁 1.0 秒）
					w2.cb = func(_ww):
						if g.foe != null:
							g.foe.env_blast(p.lerp(q, 0.5), p.distance_to(q) * 0.5, 10.0))
		if (not vq or vk < 1.0) and g.t >= float(e.vent_spit[i]):   # 口里平时还往外甩直线熔岩团（每 1.6 秒 3 团，单发 5%）：压力层底色，落点弹是主菜
			e.vent_spit[i] = g.t + 1.6 / dens_k(e)
			if p.distance_to(g.ppos) > 90.0:
				var a0: float = (g.ppos - p).angle()
				for sd in fan_k([-0.3, 0.0, 0.3], cnt_k(e, 3)):   # 12-22 D1：团数 × boss/<种类>_cnt
					shot(e, p, a0 + sd, 150.0, 0, 0.05 / ppx, {"hold": 0.2, "life": 2.4, "lay": "喷口吐弹"})   # 用户 12-22 定：背景层小档（1 → 0）
	# 11-30 协调人批（docs/393 §15.10.2）：熔岩团改抛物线落点——每 1.0 秒一轮（11-30 云端 1.2 → 1.0），从离队长最近的口抛出 5 团：3 团落在队长 0.4 秒后的位置周围（第一团正中预测点，另两团散在 0–110 内；用户 12-22 定，原 0–80 放不开三个互隔 90 的点），
	# 2 团从两侧夹击（队长左右 140）；每团先在地上画落点（① r45，1.0 秒，锁定 ≥0.6），熔岩团沿抛物线飞过去落下（画面：w.src = 出口位置）。单发 10%（不吃 pat_x）
	if not vs.is_empty() and g.t >= float(e.get("lob_t", 0.0)):
		e.lob_t = g.t + 1.0 / dens_k(e)   # 11-30 云端：纠缠 92% 偏易 → 1.2 → 1.0 秒
		var order: Array = vs.duplicate()
		order.sort_custom(func(x, y): return (x as Vector2).distance_to(g.ppos) < (y as Vector2).distance_to(g.ppos))
		var pp: Vector2 = g.combat.arena_clamp(g.ppos + g.pvel.limit_length(150.0) * 0.4, 50.0)
		var side: Vector2 = (pp - (order[0] as Vector2)).orthogonal().normalized()
		var sides: Array = [g.combat.arena_clamp(pp + side * 140.0, 40.0), g.combat.arena_clamp(pp - side * 140.0, 40.0)]
		var pts: Array = []
		for k in cnt_k(e, 3):   # 12-22 D1：近身落点团数 × boss/<种类>_cnt（两侧夹击 2 团不变）
			pts.append(pp if k == 0 else _apart(pp, 110.0, pts + sides, LOB_SEP))   # 12-22 §19 #5：第一团固定落在预测点 pp，其余离已有点和两侧夹击点尽量 ≥90（第三步补充 B19：原写「都 ≥90，不叠」不成立）
		pts.append_array(sides)
		for k in pts.size():
			var src: Vector2 = order[k % mini(order.size(), 3)]
			var q: Vector2 = pts[k]
			w_circle(e, q, 45.0, 1.0, 0.10 / ppx, "", {"lock": false, "src": src, "lob": true, "mv": "熔岩团落点"})


## 单个熔岩口喷发：① r130 预警 1.5（11-30 从 r70 / 1.2 改）；喷发溅 6 粒火星（全场唯一的火弹，短程余波），点燃相连藤痕，环境伤害（藤蔓在圈里 → 脆弱）
func _erupt_one(e: Dictionary, p: Vector2, lay := "") -> void:
	var w := w_circle(e, p, 130.0, 1.5, 0.15, "", {"mv": lay if lay != "" else "喷口引爆", "lock": false})   # 11-30：r85 → 130（锁定 ≥1.45）；12-22 D2 mv：常驻喷发 / 招式引爆分开记
	# 12-22 第三步补充 B18：lock false。喷发是场地装置，不是藤蔓出招：原来缺省锁身，每次喷发藤蔓停步 1.5 秒、ready 为假（口一多组招 / 破土大半时间被挡，
	# 和 393「移速 30、一直朝队长走，把它引过熔岩口」相反；393 没有写有意锁身）
	w.cb = func(_ww):
		_ignite(e, p, 130.0)
		_chips(e, p, (g.ppos - p).angle(), cnt_k(e, 6) if lay != "" else 6, PI, {"lay": lay} if lay != "" else {})   # lay：常驻喷发记来源（12-22 docs/448 A5，只记账；招式引爆的不记）
		if g.foe != null:
			g.foe.env_blast(p, 130.0, 10.0)


## 环境伤害打到它：脆弱 dur 秒、受伤 ×2.0（古老的结晶 6 秒由 on_crystal 传）
func on_env(e: Dictionary, dur: float) -> void:
	vuln(e, (dur if not _old(e) else minf(dur, 6.0)) * Bal.v("boss/" + str(e.type) + "_vuln_t", 1.0), Bal.v("boss/" + str(e.type) + "_vuln_x", 2.0))   # 12-22 docs/448 D1：时长 × boss/<种类>_vuln_t、受伤倍率 boss/<种类>_vuln_x（缺省 = 现值）
	e["burning"] = true


## 纠缠藤蔓的高能源石虫死了（12-03 §16.7 起源石虫对调到纠缠；原写古老）：1.0 秒（二幕 1.5）后结晶爆开 r60，队长 12%，藤蔓在范围里脆弱 6 秒
func on_crystal(e: Dictionary, pos: Vector2) -> void:
	var w := w_circle(e, pos, 60.0, 1.5 if act_i(e) >= 1 else 1.0, 0.12, "", {"mv": "结晶", "lock": false})   # 12-22 第三步补充 B18：结晶是源石虫留下的，不锁藤蔓（原缺省锁身）
	w.cb = func(_ww):
		if g.foe != null:
			g.foe.env_blast(pos, 60.0, 6.0)


## 占位画法：熔岩口、藤痕（着火变橙）、荆棘地、食草花（抖动时变红）、钻地时的土包
func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.vine_draw(e)   # 根须钻地 / 破土坑 / 根簇 / 地面根线 / 熔岩口（11-28，fm_v1；themes/sami/mech/mech_fx.gd）
		for f in e.get("flowers", []):   # 食草花还是占位
			var shake0: float = sin(g.t * 60.0) * 3.0 if f.armed else 0.0
			cv.draw_circle(f.pos + Vector2(shake0, 0), 18.0, Color(0.85, 0.2, 0.25, 0.9) if f.armed else Color(0.5, 0.8, 0.3, 0.85))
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
	for f in e.get("flowers", []):
		var shake: float = sin(g.t * 60.0) * 3.0 if f.armed else 0.0
		cv.draw_circle(f.pos + Vector2(shake, 0), 18.0, Color(0.85, 0.2, 0.25, 0.9) if f.armed else Color(0.5, 0.8, 0.3, 0.85))
		cv.draw_arc(f.pos, 50.0, 0.0, TAU, 24, Color(0.5, 0.8, 0.3, 0.35), 1.5)
	if e.get("under", false):
		cv.draw_circle(e.pos, float(e.r), Color(0.25, 0.18, 0.1, 0.8))
	for m in e.get("mounds", []):   # 地下根拱起的土线（占位）
		cv.draw_circle(m.pos, 14.0, Color(0.35, 0.25, 0.12, 0.75 * clampf(float(m.until) - g.t, 0.0, 1.0)))


## 测试台逐招对账：没有名字的后续段（第 2、3 发、回程、碎片圈…）记到最近一次有名字的招下（boss_trial.move_tag 读 mv）
func _warn(e: Dictionary, shape: String, dur: float, d: Dictionary) -> Dictionary:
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
## 预警亮起后退到圈外（r130 + 30）仍站在背向藤蔓那侧。古老「活性源石」：藤蔓踩上源石就把它往外引（站到藤蔓背向源石 160 处）；
## 否则生命 > 50% 时站上离自己最近、藤蔓不在上面的源石输出。破土钻地中没意见
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	if e.get("under", false):
		return Vector2.INF
	if _old(e):
		var ori: Array = e.get("ori", [])
		if ori.is_empty():
			return Vector2.INF
		for q in ori:
			if (q as Vector2).distance_to(e.pos) < ORI_R + float(e.r) * 0.5 + 20.0:
				var away: Vector2 = ((e.pos as Vector2) - (q as Vector2)).normalized()
				return go_to(p, g.combat.arena_clamp((e.pos as Vector2) + away * 160.0, 60.0), 20.0)
		if g.hp <= g.max_hp * 0.5:
			return Vector2.INF
		var best = null
		for q in ori:
			if (q as Vector2).distance_to(e.pos) < ORI_R + float(e.r) + 60.0:
				continue
			if best == null or (q as Vector2).distance_to(p) < (best as Vector2).distance_to(p):
				best = q
		return go_to(p, best, ORI_R * 0.5) if best != null else Vector2.INF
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


## 这个口有没有正在亮的喷发预警（常驻喷发 / 招式引爆 / 地火链）
const VENT_MV := ["喷口喷发", "喷口引爆", "地火"]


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


## 机器人危险区：荆棘地（抽过的扇区）、藤痕（着火的段更要躲）、地下根土线将要破土的位置（土线头附近）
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

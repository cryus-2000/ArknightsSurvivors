extends Node
## 双王先倒下的那位（docs/393 §8 第 7 条「不掉额外奖励」、docs/448 §6.5；12-22 三次复核 complete:F1 / 第 10 条；check.py 场景回归 twin_down）：
##   godot --headless --path game res://tests/twin_down_test.tscn -- --regression --seed=1 --balance --theme=sami --op=kaltsit
## 走正式刷怪器（萨米终始，boss_group = 哈兰 + 路加）在 10:00 刷出双王：两位都按类型算最终 Boss（is_final_boss_type、final_group、
## 血量同吃最终 Boss 倍率），final_boss 是哈兰。哈兰先被打倒（combat.last_hold_end：先问 on_lethal 再 kill，同正式归零路径）、路加还在：
## 哈兰记 first_down，什么都不掉（宝箱 / 经验 / 源石锭 / 磁铁 / 回复），不算中期 Boss（mid_boss_down、结算 mid 不加），final_boss 交给路加；
## 击杀计数照旧。之后路加倒下按最终 Boss 照常掉（宝箱、源石锭）。全部通过打印 "TWIN DOWN failures=0"。
## 另并进拖圈公平（用户 12-22 定「走路能躲开」，_drag_walk）：最坏站位（锁定时站在圈心）直线走，落下前必须出圈；
## 终结技一路（第三轮复核 verify-fixes:M3，_ult_final）：ult._final / budget / hit / _cast_rec 都按类型认两位王是最终 Boss。
## 大招途中倒下（第四轮复核 1，_mid_ult / _survivor_walks）：一幕哈兰拖圈途中倒下、二幕双大招互瞄途中路加倒下，剩下那位定格 3 秒进决胜后照样追队长，
## 定格前没走完的破绽窗口不带进决胜；倒下那一刻两位在场的弹都散、没翻完的沙漏撤掉（12-22 补弹审查 C4 / C5）。
## 决胜换形态（用户 12-25，docs/448 §10.10，旋钮 boss/twin_form，_form_swap）：两位各先倒一次，剩下那位在定格 3 秒里骑上坐骑，再倒下换回步行。
## 对决（docs/448 §10.12，_duel）：靠着圈边打也都往外退；兵器交上之前另一位倒下，这一冲作废。
## 沙地和场外的沙尘暴（docs/393 §13.6，用户 12-28，_sand）：进场换完归它画，三幕跟着两王合计血量走，倒下认出剩下的是谁，场外提示改说沙尘暴。
const Game = preload("res://scripts/game.gd")
const D = preload("res://scripts/data.gd")
const Meta = preload("res://scripts/core/meta.gd")
const Bal = preload("res://scripts/core/balance.gd")
const Art = preload("res://scripts/art.gd")
const TT = preload("res://scripts/core/theme_text.gd")

const DT := 1.0 / 60.0

var failures := 0
var _land_n := 0   # 决胜开打时脚下滚开几颗（_step 每帧清弹，清之前数）
var g


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)


func _n_gems(kind: String) -> int:
	var n := 0
	for x in g.gems:
		if not x.dead and str(x.kind) == kind:
			n += 1
	return n


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 4:
		await get_tree().process_frame
	g.set_process(false)
	g.set_physics_process(false)
	Bal.run_over({"boss/twin_form": 0.0, "boss/twin_pose": 0.0, "boss/twin_canon": 0.0, "boss/spill_x_twin": 0.0})   # 前两对测旋钮关着：明写，不靠 balance.json 的缺省（总分支上是开的）
	g.state = Game.S.PLAY
	var ek := ""
	for k in D.ENDINGS:
		if (D.ENDINGS[k].get("boss_group", []) as Array).has("lion"):
			ek = str(k)
	check(ek != "", "有双王结局（boss_group 含路加；要用 --theme=sami）")
	if ek == "":
		_end()
		return
	g.ending = ek
	check(g.spawner.is_final_boss_type("khan") and g.spawner.is_final_boss_type("lion"), "哈兰 / 路加都按类型算最终 Boss")
	check(g.spawner.final_group("lion") == ["khan", "lion"] and g.spawner.final_group("khan") == ["khan", "lion"], "final_group 认两种类型")
	var pair := _spawn_pair()
	var kh = pair[0]
	var li = pair[1]
	check(kh != null and li != null, "刷出哈兰与路加")
	if kh == null or li == null:
		_end()
		return
	check(is_same(g.final_boss, kh), "final_boss 是哈兰（group[0]）")
	check(absf(float(li.maxhp) - float(kh.maxhp)) < 1.0, "路加血量同吃最终 Boss 倍率（%.0f / %.0f）" % [float(li.maxhp), float(kh.maxhp)])
	_drag_walk(kh, li)
	_drag_walk(li, kh)
	_ult_final(kh)
	_ult_final(li)
	var wt := _mid_ult(kh, li, "drag")
	# 哈兰先倒（拖圈途中）
	var gems0: int = g.gems.size()
	var ing0 := _n_gems("ingot")
	var kills0: int = int(g.kills)
	var base0: int = int(Meta.run_reward(g, false).base)
	var il0: Dictionary = g.pickups.item_log.duplicate()
	check(not g.mid_boss_down, "开打前 mid_boss_down 为假")
	kh.hp = 1.0
	g.combat.last_hold_end(kh)
	check(kh.dead and bool(kh.get("first_down", false)), "哈兰倒下、记 first_down")
	check(g.gems.size() == gems0, "先倒的王什么都不掉（新掉落 %d 个）" % (g.gems.size() - gems0))
	check(_n_gems("ingot") == ing0, "先倒的王不掉源石锭")
	check(int(g.pickups.item_log.magnet_elite) == int(il0.magnet_elite) and int(g.pickups.item_log.heal_elite) == int(il0.heal_elite), "先倒的王不掉磁铁 / 回复")
	check(not g.mid_boss_down, "先倒的王不算中期 Boss（mid_boss_down）")
	check(int(Meta.run_reward(g, false).base) == base0, "结算 mid 不加（base %d → %d）" % [base0, int(Meta.run_reward(g, false).base)])
	check(is_same(g.final_boss, li), "final_boss 交给路加")
	check(int(g.kills) == kills0 + 1, "击杀计数照旧（%d → %d）" % [kills0, int(g.kills)])
	_survivor_walks(li, wt, "拖圈途中哈兰倒下，路加")
	# 路加倒下：最终 Boss 照常掉
	var chest0 := _n_gems("chest")
	var ing1 := _n_gems("ingot")
	li.hp = 1.0
	g.combat.last_hold_end(li)
	check(li.dead and not bool(li.get("first_down", false)), "路加倒下、不记 first_down")
	check(_n_gems("chest") == chest0 + 1, "路加掉 Boss 宝箱")
	check(_n_gems("ingot") > ing1, "路加掉源石锭（%d → %d）" % [ing1, _n_gems("ingot")])
	# 第二对：二幕双大招互瞄途中路加倒下
	pair = _spawn_pair()
	kh = pair[0]
	li = pair[1]
	check(kh != null and li != null, "刷出第二对")
	if kh != null and li != null:
		wt = _mid_ult(li, kh, "mate")
		li.hp = 1.0
		g.combat.last_hold_end(li)
		check(li.dead, "互瞄途中路加倒下")
		_survivor_walks(kh, wt, "互瞄途中路加倒下，哈兰")
		check(not str(kh.tex).ends_with("_ride"), "旋钮关着不换形态")
		kh.hp = 1.0
		g.combat.last_hold_end(kh)
	Bal.run_over({"boss/twin_form": 1.0, "boss/twin_pose": 1.0, "boss/twin_canon": 1.0, "boss/spill_x_twin": 1.0})
	for i in 2:
		pair = _spawn_pair()
		check(pair[0] != null and pair[1] != null, "刷出第 %d 对" % (i + 3))
		if pair[0] != null and pair[1] != null:
			_form_swap(pair[1 - i], pair[i], [0.1, 0.8][i])
	pair = _spawn_pair()
	check(pair[0] != null and pair[1] != null, "刷出第 5 对")
	if pair[0] != null and pair[1] != null:
		_duel(pair[0], pair[1])
	pair = _spawn_pair()
	check(pair[0] != null and pair[1] != null, "刷出第 6 对")
	if pair[0] != null and pair[1] != null:
		_sand(pair[0], pair[1])
	Bal.run_over({})
	_end()


## 正式刷怪器：拨到最终 Boss 登场时刻，刷出这一组。返回 [哈兰, 路加]
func _spawn_pair() -> Array:
	g.spawner.boss_idx = D.BOSS_TIMES.size() - 1
	g.t = maxf(g.t, float(D.BOSS_TIMES[D.BOSS_TIMES.size() - 1]) + 0.01)
	g.spawner.update(0.016)
	var out := [null, null]
	for b in g.bosses:
		if b.dead:
			continue
		if str(b.type) == "khan":
			out[0] = b
		elif str(b.type) == "lion":
			out[1] = b
	return out


## 按正式局推进 secs 秒（60 帧）：敌人一整步（Boss 脚本 + 移动）和预警；队长不受伤，弹不留
func _step(secs: float) -> void:
	for k in int(round(secs / DT)):
		g.t += DT
		g.invuln = 9.0
		g.enemies_sys.build_grid()
		g.enemies_sys.update(DT)
		g.tele.update_warns(DT)
		_land_n += g.ebullets.filter(func(b): return str(b.get("spill", "")) == "落地").size()
		g.ebullets.clear()


## 走正式流程起大招（drag = 一幕到换手时间，mate = 二幕导演的双大招互瞄），再走半秒。e 施放、m 走来接手；返回 m 的接手点
func _mid_ult(e: Dictionary, m: Dictionary, mode: String) -> Vector2:
	var sc = g.bai.boss(str(e.type))
	var c: Dictionary = {}
	for k in [e, m]:
		sc.mate_of(k)
		c = sc._ctl(k)
		if mode == "mate":
			k.hp = float(k.maxhp) * 0.5   # 合计 50% = 二幕
	c.start = g.t - 5.0   # 开场已经演完
	if mode == "mate":
		c.double_t = g.t
	else:
		c.attacker = sc._nm(e)
		c.swap_t = g.t
	_step(0.5)
	check(e.has("ult") and str(e.get("ult", {}).get("mode", "")) == mode, "%s 起了大招（%s）" % [str(e.type), mode])
	check(m.has("walk_to"), "%s 走来接手" % str(m.type))
	return m.get("walk_to", m.pos)


## 施放者倒下之后：定格 3 秒进决胜，队长站在接手点对面。前 4 秒够他走到接手点（旧代码到了就不动），看后 4 秒离接手点最远多少
func _survivor_walks(e: Dictionary, wt: Vector2, what: String) -> void:
	g.combat.start_break(e, 4.0)   # 刚被圈砸中、窗口 4 秒：定格 3 秒之后还剩 1 秒
	g.bai.boss(str(e.type)).vuln(e, 4.0, 3.5)
	e["hourglass"] = {"tris": [PackedVector2Array(), PackedVector2Array()], "t": [g.t + 0.5, g.t + 1.0], "done": [false, false]}
	g.ebullets.clear()
	for id in [e.id, e.twin_id]:
		g.bai.boss(str(e.type)).shot(e, g.ppos + Vector2(200, 0), 0.0, 50.0, 1, 0.05, {"hold": 1.0, "life": 5.0})
		g.ebullets.back()["source_id"] = id
	var bl: Array = g.ebullets.duplicate()
	var hp0: float = float(e.hp)
	_step(0.1)
	check(bl.size() == 2 and bl.all(func(b): return b.life <= 0.0), "%s：倒下时两位在场的弹都散" % what)
	check(not e.has("hourglass"), "%s：没翻完的沙漏撤掉" % what)
	check(bool(e.invuln) and not e.get("decisive", false), "%s 先定格（无敌）" % what)
	_step(3.0)
	check(bool(e.get("decisive", false)) and not e.invuln, "%s 进决胜" % what)
	check(is_equal_approx(float(e.hp), hp0) and absf(g.bai.boss(str(e.type)).taken_mult(e) - 1.0) < 0.001, "%s：旋钮关着血不补、受伤照旧 ×1.0" % what)
	check(float(e.vuln_until) <= g.t and float(e.break_t) <= 0.0, "%s 的破绽窗口不带进决胜（还剩 %.2f / %.2f 秒）" % [what, float(e.vuln_until) - g.t, float(e.break_t)])
	g.ppos = g.combat.arena_clamp(g.zone_c - (wt - g.zone_c).normalized() * 400.0, 80.0)
	_step(4.0)
	var far := 0.0
	for k in 8:
		_step(0.5)
		far = maxf(far, (e.pos as Vector2).distance_to(wt))
	check(far > 120.0, "%s 决胜里还会走（后 4 秒离接手点最远 %.0f px，队长在 %.0f px 外）" % [what, far, g.ppos.distance_to(wt)])
	print("%s：后 4 秒离接手点最远 %.0f px" % [what, far])


## 决胜换形态：f 倒下、e 留下。1 秒时坐骑在路上、人还站在地上；2.2 秒已经骑着，脚底没挪、还是无敌；3 秒进决胜，招表多出一招；
## 骑着的每条动作都有帧条可画（没点名动作的招用攻击条，缺了本体会整个不见，12-25）。再被打倒：换回步行那套（跪倒的帧条只有步行的），坐骑自己跑开
## h0 = 倒下那一刻 e 还剩几成血：骑上去、进决胜都不补（用户 12-26）；骑着受伤 ×FORM_TAKEN
func _form_swap(f: Dictionary, e: Dictionary, h0: float) -> void:
	var sc = g.bai.boss(str(e.type))
	var who := str(e.type)
	var ride = g.mech("fx").canon.ride
	for b in [f, e]:
		sc.mate_of(b)
	sc._ctl(e).start = g.t - 5.0   # 开场已经演完
	_step(0.1)
	var r0: float = e.r
	_land_n = 0
	e["demo_hold"] = true   # 不让他自己挑招：后面要看他站定和走路
	e["ride_t"] = g.t + 99.0
	e.pos = (f.pos as Vector2) + Vector2(10.0, 8.0)   # 对决撞完常常叠在一起
	e.hold_pos = e.pos
	e.hp = float(e.maxhp) * h0
	g.combat.start_break(e, 4.0)   # 刚被大招圈砸晕，又吃了眩晕：照样站直了送对方一程、骑上去
	e.stun = 1.0
	sc._ctl(e).river = {"pts": range(9).map(func(i): return (f.pos as Vector2) + Vector2(50.0 * float(i), 0.0)), "t0": g.t + (-1.0 if who == "khan" else 0.5), "until": g.t + 5.0, "tick": 0.0, "amp": 60.0}   # 流沙河：一次正淌着，一次还在预警
	f.hp = 1.0
	g.combat.last_hold_end(f)
	_step(0.8)
	check(float(sc._ctl(e).river.until) <= float(sc._ctl(e).fall.t0), "%s：对方倒下，流沙河当场断流" % who)
	check(float(e.break_t) <= 0.0 and float(e.stun) <= 0.0 and str(g.world._sfx_pose(e).get("name", "")).contains("_command"), "%s：对方倒下时在破绽里，照样举起兵器（%s）" % [who, str(g.world._sfx_pose(e))])
	check(absf(float(e.hp) / float(e.maxhp) - h0) < 0.001, "%s：坐骑还没叫来，血先不动（%.2f）" % [who, float(e.hp) / float(e.maxhp)])
	_step(0.2)
	var foot: Vector2 = sc._soles(e)
	check(absf(float(e.pos.x) - float(f.pos.x)) >= 140.0, "%s：叠在一起倒下时退开一步（横着隔 %.0f px）" % [who, absf(float(e.pos.x) - float(f.pos.x))])
	check(bool(f.dead) and str(ride.coming.get("who", "")) == who and str(e.tex) == "e_sami_" + who and is_equal_approx(e.r, r0), "%s：倒下 1 秒时坐骑在路上、人还没骑上去" % who)
	_step(1.2)
	e.stun = 0.5
	check(str(g.world._sfx_pose(e).get("name", "")).contains("_ride_mount"), "%s：被晕着也在上马（%s）" % [who, str(g.world._sfx_pose(e))])
	check((e.form_warm as Array).size() <= 3, "%s：2.2 秒时骑着的帧条快备完了，还剩 %d 条" % [who, (e.form_warm as Array).size()])
	check(str(e.tex) == "e_sami_%s_ride" % who and float(e.r) > r0, "%s：2.2 秒已经骑上去（%s，受击半径 %.0f → %.0f）" % [who, str(e.tex), r0, float(e.r)])
	check((sc._soles(e) as Vector2).distance_to(foot) < 0.5, "%s：骑上去脚底挪了 %.1f px" % [who, (sc._soles(e) as Vector2).distance_to(foot)])
	check(bool(e.invuln) and not e.get("decisive", false), "%s：骑上去时还在定格（无敌）" % who)
	check(absf(float(e.hp) / float(e.maxhp) - h0) < 0.001, "%s：骑上去时血 %.2f（倒下时 %.2f，不补）" % [who, float(e.hp) / float(e.maxhp), h0])
	e["demo_hold"] = false   # 从落地那一帧起放开挑招：第一招该是终局大招，落地站定那半秒里别的一样都不许起
	var n0: Dictionary = (e.get("cast_n", {}) as Dictionary).duplicate()
	_step(0.9)
	check(bool(e.get("decisive", false)) and not e.invuln, "%s 进决胜" % who)
	check(_land_n >= 20, "%s：前蹄落地，脚下滚开 %d 颗（该 ≥20）" % [who, _land_n])
	check(absf(sc.taken_mult(e) - sc.FORM_TAKEN) < 0.001 and absf(float(e.hp) / float(e.maxhp) - h0) < 0.001, "%s：骑着受伤 ×%.2f，血 %.2f" % [who, sc.taken_mult(e), float(e.hp) / float(e.maxhp)])
	check((sc.moves(e) as Array).size() == 4, "%s 骑着的招表 %d 招（该 4）" % [who, (sc.moves(e) as Array).size()])
	for a in ["", "_move", "_attack"]:
		check(g.world._lazy_tex(str(e.tex) + a) != null and int(Art.enemy_redraw(str(e.tex) + a).get("frames", 0)) > 1, "%s%s 有帧条" % [str(e.tex), a])
	# 撞到队长还按步行的大小算：受击半径大了一圈，站在冲锋线外沿的人不该被马身蹭到
	for q in [[r0 + 15.0, false], [r0 + 9.0, true]]:
		g.shield = 0
		g.dodge = 0.0
		g.hp = g.max_hp
		g.invuln = 0.0
		g.ppos = (e.pos as Vector2) + Vector2(q[0], 0.0)
		g.enemies_sys.build_grid()
		g.enemies_sys.update(0.001)
		check((g.hp < g.max_hp) == q[1], "%s：骑着时离 %.0f px，该%s碰到（生命 %.0f / %.0f）" % [who, q[0], "" if q[1] else "不", g.hp, g.max_hp])
	g.hp = g.max_hp
	_step(0.6)
	var cn: Dictionary = e.get("cast_n", {})
	var new: Array = cn.keys().filter(func(k): return int(cn[k]) > int(n0.get(k, 0)))
	var up: float = float(e.get("ult", {}).get("t0", 0.0)) - float(sc._ctl(e).decisive_t)
	check(new == ["决胜·征服" if who == "khan" else "决胜·敕令"] and absf(up - 0.5) < 0.1, "%s：上马以后第一招是终局大招，落地 %.2f 秒起手（起过的：%s）" % [who, up, str(new)])
	e["demo_hold"] = true
	_step(5.0)
	check(not e.has("ult"), "%s：终局大招落完" % who)
	e.final_t = g.t + 99.0
	# 站定出招：举着动作那几秒不挪地方（坐骑的腿是站着的），放完接着走
	_step(1.5)
	g.ppos = (e.pos as Vector2) + Vector2(300.0, 0.0)
	sc.pose(e, 0.5, "command" if who == "khan" else "cast", {"hold": 1.0})
	var p0: Vector2 = e.pos
	_step(1.4)
	check((e.pos as Vector2).distance_to(p0) < 1.0, "%s：骑着举动作时滑了 %.0f px" % [who, (e.pos as Vector2).distance_to(p0)])
	_step(1.6)
	check((e.pos as Vector2).distance_to(p0) > 40.0, "%s：动作放完接着走（走了 %.0f px）" % [who, (e.pos as Vector2).distance_to(p0)])
	_mounted_dash(sc, e, who, ride)
	var r1: float = e.r
	e.hp = 1.0
	g.combat.last_hold_end(e)
	check(bool(e.dead) and str(e.tex) == "e_sami_" + who and str(ride.going.get("who", "")) == who, "%s：再倒下换回步行、坐骑跑开（%s）" % [who, str(e.tex)])
	print("%s 骑上去：受击半径 %.0f → %.0f" % [who, r0, r1])


## 换形态开着时的对决。队长贴着圈边站一圈、两位的连线也转一圈：撞完两位都往外退，不能被圈边夹得往对手那边滑。
## 兵器交上前一瞬间路加倒下：哈兰的真实位置还在站位上，画面从走到的地方回到那里，不会自己冲到场中砍一刀再闪回来
func _duel(kh: Dictionary, li: Dictionary) -> void:
	var sc = g.bai.boss("khan")
	var fxm = g.mech("fx")
	var du = fxm.canon.duel
	for b in [kh, li]:
		sc.mate_of(b)
	sc._ctl(kh).start = g.t - 5.0   # 开场已经演完
	_step(0.1)
	check(g.zone_frozen, "最终战有圈边")
	var cp: Vector2 = sc.center(kh)
	var back := INF
	var off := 0.0
	var bend := 0.0
	var over := 0.0
	var far := Vector3.ZERO   # 起手时离队长最远：横着、往上（连身子）、往下
	g.warns.clear()   # 上一段测试留下的
	for i in 16:
		for j in 8:
			g.ppos = g.combat.arena_clamp(cp + Vector2.from_angle(TAU * float(i) / 16.0) * 2000.0, 20.0)
			var v := Vector2.from_angle(TAU * (float(j) + 0.3) / 8.0) * 120.0
			kh.pos = cp + v
			li.pos = cp - v
			sc._duel(kh, li)
			for q in du.duels:
				var o: Vector2 = q.c - q.x
				back = minf(back, ((q.z as Vector2) - q.c).dot(o.normalized()))
				off = maxf(off, absf(o.y) / absf(o.x))
				var b: Vector2 = (q.b as Vector2) - g.ppos
				far = far.max(Vector3(absf(b.x), 140.0 - b.y, b.y))
			var ln: Array = g.warns.filter(func(w): return str(w.shape) == "line")
			check(ln.size() == 2, "两条冲锋线（%d）" % ln.size())
			bend = maxf(bend, absf(angle_difference(float(ln[0].ang), float(ln[1].ang) + PI)))
			for w in ln:
				over = maxf(over, ((w.pos as Vector2) + Vector2.from_angle(float(w.ang)) * float(w.len)).distance_to((du.duels[0].x as Vector2) - (sc._soles(kh) - (kh.pos as Vector2))))
			g.warns.clear()
			kh.sq = []
			li.sq = []
	check(back > 40.0, "贴着圈边对决，撞完都往外退（最少退 %.0f px）" % back)
	check(off < 0.3, "两位隔着横着的一段交上兵器（竖着差 ÷ 横着差最多 %.2f）" % off)
	check(bend < 0.01 and over < 11.0, "两条预警成一条直线（拐 %.1f°），画到交兵的地方为止（多出 %.0f px）" % [rad_to_deg(bend), over])
	check(far.x < 460.0 and maxf(far.y, far.z) < 344.0, "手机上（可见高 688）两位起手时整个人都在画面里（横着最远 %.0f、往上 %.0f、往下 %.0f）" % [far.x, far.y, far.z])
	g.ppos = cp
	kh.pos = cp + Vector2(120, 40)
	li.pos = cp - Vector2(120, 40)
	sc._duel(kh, li)
	_step(1.15)
	li.hp = 1.0
	g.combat.last_hold_end(li)
	_step(0.1)   # 该交上的时刻已经过了
	du.ground(fxm.canon, fxm, g.world, g.t)
	check(du.duels.size() == 1 and du.duels[0].has("quit"), "交上之前路加倒下：哈兰这一冲作废")
	_step(0.15)
	du.ground(fxm.canon, fxm, g.world, g.t)
	check(du.duels.is_empty() and (g.world._eoff(kh) as Vector2).length() < 1.0 and (kh.pos as Vector2).distance_to(cp) > 300.0, "哈兰的画面回到站位上")
	kh.hp = 1.0
	g.combat.last_hold_end(kh)
	print("贴着圈边对决：最少往外退 %.0f px；起手时离队长横着最远 %.0f、往上 %.0f、往下 %.0f；两条线拐 %.2f°" % [back, far.x, far.y, far.z, rad_to_deg(bend)])


## 沙地：前几秒自西向东换过去（不倒退、不跳），换完以后场外的景归它画、雪墙和飘雪都不画；
## 第几幕跟着两王合计血量走（12-28 以前读 gates_passed，双王没有血线，正式局里一直停在一幕）；场外那两句跟着改口，新一局改回风雪
func _sand(kh: Dictionary, li: Dictionary) -> void:
	var m = g.mech("sand")
	m._tex = load(m.TEX)
	var ice: Array = _bury(false)
	check(not m.on and m.floor_cover() == 0.0 and TT.t("zone.out", "").contains("风雪"), "沙地没盖过来之前，场外还是风雪（%s）" % TT.t("zone.out", ""))
	g.ppos = g.zone_c
	var cm = g.mech("cold")
	cm.immune = 0.0
	cm.add_cold(40.0, false, true)   # 沙尘暴吹过来的时候身上已经有四成冰
	var was := 0.0
	var jump := 0.0
	var secs := 0.0
	while m.floor_cover() < 1.0 and secs < 6.0:
		m.vt += DT
		m._update(DT)
		secs += DT
		jump = maxf(jump, m.floor_cover() - was) if m.floor_cover() >= was else INF
		was = m.floor_cover()
	check(m.floor_cover() == 1.0 and secs < 4.1 and jump < 0.05, "沙地 %.1f 秒换完，一帧最多换 %.3f" % [secs, jump])
	check(TT.t("zone.out", "").contains("沙尘暴") and TT.t("zone.status", "") == "沙尘暴", "换完以后场外改说沙尘暴（%s / %s）" % [TT.t("zone.out", ""), TT.t("zone.status", "")])
	_old_ice(cm)
	var grit: Array = _bury(true)
	check(ice == grit, "积沙和寒冷是同一套规则：涨多快、冻多久、放多慢都一样（%s / %s）" % [ice, grit])
	var sc = g.bai.boss("khan")
	for b in [kh, li]:
		sc.mate_of(b)
	sc._ctl(kh).start = g.t - 5.0   # 开场已经演完
	for q in [[0.9, 0], [0.5, 1], [0.2, 2]]:
		kh.hp = float(kh.maxhp) * q[0]
		li.hp = float(li.maxhp) * q[0]
		_step(0.1)
		m._update(DT)
		check(m.phase == q[1], "两王合计剩 %.0f%% 血：沙地该在第 %d 幕，现在第 %d 幕" % [q[0] * 100.0, q[1] + 1, m.phase + 1])
	kh.hp = 1.0
	g.combat.last_hold_end(kh)
	m._update(DT)
	check(m.phase == 3 and m.winner == "lion", "哈兰倒下：沙地进决胜，剩下的是路加（%d / %s）" % [m.phase, m.winner])
	li.hp = 1.0
	g.combat.last_hold_end(li)
	m._update(DT)
	check(m.phase == 4 and m.floor_cover() == 1.0, "都倒下：沙地收尾，场外不变回雪")
	m.get_script().new(g)
	check(TT.t("zone.out", "").contains("风雪") and TT.t("tip.cold.title", "寒冷") == "寒冷", "新一局场外改回风雪，提示改回寒冷")
	print("沙地 %.1f 秒换完，三幕、决胜、收尾都跟上；场外积沙、沙埋的数和寒冷、冻结一样" % secs)


## 沙尘暴吹到的时候身上已经有冰：在沙尘暴里接着积、冻住、化开都还是冰，不半路变成沙；退到零再积的才是沙
func _old_ice(cm) -> void:
	var keep: Array = [g.ppos, g.hp, g.zone_state, g.zone_frozen]
	g.zone_state = 3
	g.zone_frozen = true
	cm._txt_t = 0.0
	g.texts.clear()
	g.vfx._word_t.clear()
	check(cm.cold == 40.0 and not cm.sandy(), "带着四成冰进沙尘暴：还是冰（寒冷 %.0f）" % cm.cold)
	g.ppos = g.zone_c + Vector2(g.zone_r + 60.0, 0)
	var flips := 0
	for i in 600:
		g.hp = g.max_hp
		cm.on_player_tick(DT)
		flips += int(cm.sandy())
		if g.frozen_t > 0.0:
			break
	var frz: bool = g.frozen_t > 0.0
	while g.frozen_t > 0.0:
		g.hp = g.max_hp
		flips += int(cm.sandy())
		cm.on_player_tick(DT)
	var words: Array = g.texts.map(func(t): return str(t.text))
	check(frz and flips == 0 and words == ["寒冷", "冻结"], "接着积到冻住再化开，一路是冰（变成沙的帧数 %d，字 %s）" % [flips, words])
	cm.immune = 0.0
	cm.on_player_tick(DT)
	check(cm.cold > 0.0 and cm.sandy(), "化完再积的就是沙（寒冷 %.1f，其中沙 %.1f）" % [cm.cold, cm.sand])
	cm.cleanse()
	g.cold_move = 1.0
	g.texts.clear()
	g.ppos = keep[0]
	g.hp = keep[1]
	g.zone_state = keep[2]
	g.zone_frozen = keep[3]


## 站在圈外积到冻住、再走回圈里：换成沙尘暴以后头上的字和提示改说沙，冰弹打出来的照旧是冰（docs/448 §10.16）。
## 返回 [每 0.5 秒的寒冷值…, 冻住那一刻, 冻多久, 冻住时的移速系数]，前后两次要一样
func _bury(sand: bool) -> Array:
	var cm = g.mech("cold")
	var out: Array = []
	var keep: Array = [g.ppos, g.hp, g.zone_state, g.zone_frozen, cm.zone_phase]
	g.zone_state = 3
	g.zone_frozen = true
	cm.zone_phase = 4
	cm.cleanse()
	cm.immune = 0.0
	cm._txt_t = 0.0
	g.texts.clear()
	g.vfx._word_t.clear()
	check(TT.t("tip.cold.title", "寒冷") == ("积沙" if sand else "寒冷"), "小字提示的标题（%s）" % TT.t("tip.cold.title", "寒冷"))
	check(TT.t("tip.cold.text", "安全区外会积累寒冷").contains("沙尘暴") == sand, "小字提示的正文（%s）" % TT.t("tip.cold.text", "安全区外会积累寒冷"))
	g.ppos = g.zone_c + Vector2(g.zone_r + 60.0, 0)
	var n := 0
	while g.frozen_t <= 0.0 and n < 600:
		g.hp = g.max_hp
		cm.on_player_tick(DT)
		n += 1
		if n % 30 == 0:
			out.append(snappedf(cm.cold, 0.001))
	check(g.frozen_t > 0.0 and cm.sandy() == sand, "圈外站到冻住（%d 帧）：%s" % [n, "算沙" if cm.sandy() else "算冰"])
	out.append_array([n, snappedf(g.frozen_t, 0.001), snappedf(g.cold_move, 0.001)])
	var words: Array = g.texts.map(func(t): return str(t.text))
	check(words == (["积沙", "沙埋"] if sand else ["寒冷", "冻结"]), "头上冒的字（%s）" % [words])
	g.ppos = g.zone_c
	cm.on_player_tick(DT)
	check(g.frozen_t == 0.0, "回到圈里立刻脱身")
	# 冰弹占大半：在沙尘暴里也照旧是寒冷
	cm.cleanse()
	cm.immune = 0.0
	cm.add_cold(10.0, false, true)
	check(cm.sandy() == sand, "只有场外给的 10：%s" % ("算沙" if cm.sandy() else "算冰"))
	cm.add_cold(40.0)
	check(cm.cold == 50.0 and not cm.sandy(), "冰弹又打了 40：照旧算冰（寒冷 %.0f，其中沙 %.0f）" % [cm.cold, cm.sand])
	for i in 45:
		cm.on_player_tick(DT)
	check(cm.cold > 0.0 and cm.cold < 20.0 and not cm.sandy(), "回圈里退到 %.0f：还是冰，不半路变样（其中沙 %.1f）" % [cm.cold, cm.sand])
	cm.cleanse()
	cm.immune = 0.0
	g.cold_move = 1.0
	g.texts.clear()
	g.ppos = keep[0]
	g.hp = keep[1]
	g.zone_state = keep[2]
	g.zone_frozen = keep[3]
	cm.zone_phase = keep[4]
	return out


## 骑着冲出去：哈兰一路全速、最后一小段才刹，停在预警画到的地方（原来一出手就减速，滑一秒多）；狮子扑出去画面上飞过去
func _mounted_dash(sc, e: Dictionary, who: String, ride) -> void:
	g.warns.clear()
	ride.stamps.clear()
	e.pos = sc.center(e) + Vector2(-240.0, 0.0)
	e.hold_pos = e.pos
	g.ppos = e.pos + Vector2(430.0, 60.0)
	if who == "khan":
		sc._vee(e, "")
	else:
		sc._leap(e, "")
	var w: Dictionary = g.warns.filter(func(x): return is_same(x.owner, e))[0]
	var n := 0
	while not w.done and n < 120:
		_step(DT)
		n += 1
	var a: Vector2 = w.pos
	if who != "khan":
		var far: float = (g.world._eoff(e) as Vector2).length()
		check((e.pos as Vector2).distance_to(a) > 380.0 and far > 300.0 and not (ride.stamps as Array).is_empty(), "狮子扑出去：判定到了落点，画面还在路上（扑了 %.0f px，还差 %.0f）" % [(e.pos as Vector2).distance_to(a), far])
		check(absf(sc.LEAP_FLY - ride.FLY) < 0.001, "两边写的飞行时间一样")
		check(e.has("no_shadow"), "飞着的时候公共那片影子先不画")
		_step(0.15)
		ride.settle(g.t)
		check((g.world._eoff(e) as Vector2).length() < 6.0 and not e.has("no_shadow") and (ride.land as Dictionary).is_empty(), "0.15 秒后画面也到了，影子还回来")
		return
	check(not (ride.rush as Dictionary).is_empty(), "哈兰冲出去那一刻身边带起风和沙")
	var want: float = float(w.len) - float(e.r)
	var half := 0.0
	n = 0
	while e.get("kb_self", false) and n < 120:
		if half == 0.0 and (e.pos as Vector2).distance_to(a) > want * 0.5:
			half = (e.kb as Vector2).length()
		_step(DT)
		n += 1
	var got: float = (e.pos as Vector2).distance_to(a)
	check(absf(got - want) < 14.0, "哈兰骑着冲了 %.0f px，预警画到 %.0f" % [got, want])
	check(is_equal_approx(half, sc.GAL_V), "冲到一半还是全速（%.0f）" % half)
	check(absf(float(n) * DT - sc._gal_t(want, float(w.dash_run))) < 0.05, "哈兰冲了 %.2f 秒，算出来 %.2f" % [float(n) * DT, sc._gal_t(want, float(w.dash_run))])
	check(not e.has("dash_run"), "停下来以后不留着没跑完的路")
	print("哈兰骑着冲：%.0f px / %.2f 秒" % [got, float(n) * DT])


## 拖圈逐帧走一遍（真的 _start_ult / _tick_ult，60 帧）：追踪段队长站着不动 → 锁定时圈心就在脚下（最坏站位）；锁定 0.1 秒后才起步，
## 按 359 §2.3 的保守速度 105 px/秒直线走（走路 180，Boss 战减速下限 0.7 时还有 126），8 个方向都要在落下前出圈；接手的王锁定后站住不走
func _drag_walk(e: Dictionary, m: Dictionary) -> void:
	var sc = g.bai.boss(str(e.type))
	check(float(sc.DRAG_SPD) < 180.0, "拖动速度 %.0f 低于走路 180" % float(sc.DRAG_SPD))
	var c: Dictionary = sc._ctl(e)
	var p0: Vector2 = g.ppos
	var t0: float = g.t
	var dt := 1.0 / 60.0
	for k in 8:
		var dir := Vector2.from_angle(TAU * float(k) / 8.0)
		g.ppos = p0
		sc._start_ult(e, m, "drag")
		var w: Dictionary = e.ult.w
		var walk_t := INF
		while g.t - float(e.ult.t0) < float(w.dur) - dt * 0.5:
			g.t += dt
			sc._tick_ult(e, c, m, dt)
			if e.ult.has("locked"):
				if walk_t == INF:
					walk_t = g.t + 0.1
					check((w.pos as Vector2).distance_to(g.ppos) < 1.0, "站着不动时锁定的圈心就在队长脚下")
					check((m.walk_to as Vector2).distance_to(m.pos) < 1.0, "%s 锁定后站住" % str(m.type))
				if g.t >= walk_t:
					g.ppos += dir * 105.0 * dt
		var d: float = g.combat.ground_d(g.ppos, w.pos)
		check(d >= float(w.r), "%s 拖圈方向 %d：落下时离圈心 %.0f，没走出 r%.0f" % [str(e.type), k, d, float(w.r)])
		g.warns.erase(w)
		e.erase("ult")
		m.erase("walk_to")
	e.channel = 0.0
	e.wind = 0.0
	g.ppos = p0
	g.t = t0


## 终结技按类型认最终 Boss：预算取最终档（普通 / 连携），一次终结技反复命中合计不超过它，记录键带 f:（路加原来按中期档，一发最多削 47%）
func _ult_final(e: Dictionary) -> void:
	var u = g.ult
	var ty := str(e.type)
	check(bool(u._final(e)), "%s：ult._final" % ty)
	var tier0 = u.tier
	u.tier = "cult"
	check(absf(float(u.budget(e)) - float(e.maxhp) * Bal.v("ult/cult_final", 0.08)) < 0.5, "%s：连携终结技预算按最终 Boss 档" % ty)
	u.tier = "ult"
	var cap: float = float(e.maxhp) * Bal.v("ult/final", 0.06)
	check(absf(float(u.budget(e)) - cap) < 0.5, "%s：终结技预算按最终 Boss 档（%.0f / %.0f）" % [ty, float(u.budget(e)), cap])
	check(Bal.v("ult/boss", 0.08) > Bal.v("ult/final", 0.06) * 1.5, "中期档和最终档差得开（不然下面分不出来）")
	var hp0: float = e.hp
	var inv = e.invuln
	e.invuln = false
	u.serial += 1
	for k in 4:
		u.hit(g.ch, e, 1.0)
	var cut: float = hp0 - float(e.hp)
	check(cut > 0.0 and cut <= cap * float(u.build_mult(g.ch)) * 1.02 + 1.0, "%s：一次终结技合计 %.0f ≤ 最终档 %.0f" % [ty, cut, cap * float(u.build_mult(g.ch))])
	e.hp = hp0
	e.invuln = inv
	u.tier = tier0
	var rec := {"d": 0.0, "b": {}, "bk": 0}
	u._cast_rec(rec, e, 1.0, true)
	check((rec.b as Dictionary).keys() == ["f:" + ty], "%s：终结技记录键 f:%s（实际 %s）" % [ty, ty, str((rec.b as Dictionary).keys())])


func _end() -> void:
	print("TWIN DOWN failures=%d" % failures)
	get_tree().quit()

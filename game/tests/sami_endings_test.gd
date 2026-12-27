extends Node
## 萨米结局二、三、四的整条线（docs/410；check.py 场景回归 sami_endings；参数 --balance --theme=sami，不读不写存档）：
## 1. 什么都不拿 = 结局一；解锁顺序：二要通一、三要通二、四要通任意一个；
## 2. 结局二：低地市集帮助雪祀 → 伤痕·空无 → 木裂前兆拿到头盔 → 9:00 戴上；没有头盔那项不能选；
## 3. 结局三：探寻前路征求意见 → 路网让怪变强 → 路口二必出「凛视画出的路线」→ 清完弹悲观者囚笼 → 捧花；没翻那张卡就断线；
## 4. 结局四：商店里的邀约 → 变化里出示 → 黄沙幻境（普通刷怪停、风沙伤害留底、背风不受影响、限时、打完还原）→ 重构三处 → 坍缩值不再涨；
##    幻境没打过 / 三处没修完都不进结局四；
## 5. 同时满足几条时按 四 > 三 > 二 > 一；机器人四条路线各自选得对。
const TT = preload("res://scripts/core/theme_text.gd")
const Game = preload("res://scripts/game.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")

var failures := 0
var n := 0
var g
var en
var tm
var ln
var cm


func check(ok: bool, what: String) -> void:
	n += 1
	if not ok:
		failures += 1
		push_error("SAMI ENDINGS: " + what)
		print("FAIL ", what)


## 每一段都从新的一局开始（结局线的状态很散，重开比逐个清可靠）
func _fresh() -> void:
	if g != null:
		g.free()
	g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	await get_tree().process_frame
	g.set_process(false)
	en = g.endg
	tm = g.mech("totem")
	ln = g.mech("lines")
	cm = g.mech("collapse")
	tm._started = true
	tm._demo_done = true
	en._checked = true
	en.lines_on = true
	en.enabled = true
	g.state = Game.S.PLAY
	g.t = 200.0


func _held(id: String) -> bool:
	return g.relics.has(id)


## 翻开一张必出卡后的事件：直接打开、选第 k 项
func _event(id: String, k: int) -> void:
	en.picks.append(["test", "incident", id])
	en.open(id)
	check(g.state == Game.S.CHOICE, id + " 弹出来了")
	_choose(id, k)


func _choose(id: String, k: int) -> void:
	for i in g.choices.size():
		if str(g.choices[i].id) == "%s:%d" % [id, k]:
			g.progression.pick(i)
			return
	check(false, "%s 有第 %d 项：%s" % [id, k, g.choices.map(func(c): return c.id)])


func _opt(id: String, k: int) -> Dictionary:
	for c in g.choices:
		if str(c.id) == "%s:%d" % [id, k]:
			return c
	return {}


func _must(deck: Array) -> Array:
	return deck.filter(func(c): return c.get("must", false)).map(func(c): return str(c.get("event", c.type)))


func _ready() -> void:
	await _fresh()
	check(ThemePack.id() == "sami", "要用 --theme=sami 跑")
	check(ln != null, "结局线机制在")
	if ln == null:
		_done()
		return
	await _unlock()
	await _winter()
	await _abyss()
	await _eternal()
	await _order()
	await _bots()
	_done()


func _done() -> void:
	print("SAMI ENDINGS checks=%d failures=%d" % [n, failures])
	get_tree().quit()


# 1.
func _unlock() -> void:
	en.recalc()
	check(en.cur == "standard", "默认结局一：" + en.cur)
	var keep: Array = Cfg.endings_cleared.duplicate()
	var au: bool = en.all_unlocked
	en.all_unlocked = false
	g.mode = Game.Mode.PLAY
	for c in [[[], false, false], [["standard"], true, false], [["standard", "winter"], true, true], [["winter"], false, true]]:
		Cfg.endings_cleared.assign(c[0])
		check(en._event_ok(en.ev_by_id["s_lowland"]) == c[1], "低地市集：通过 %s" % [c[0]])
		check(en._event_ok(en.ev_by_id["s_scout_path"]) == c[2], "探寻前路：通过 %s" % [c[0]])
	Cfg.endings_cleared.assign(keep)
	g.mode = Game.Mode.BALANCE
	en.all_unlocked = au


# 2.
func _winter() -> void:
	await _fresh()
	check("s_lowland" in _must(en.build_deck(1)), "路口一必出低地市集")
	var c0: float = cm.value
	_event("s_lowland", 1)
	check(tm.hand.has("rogue_3_totem_boss2_a") and tm.hand.has("rogue_3_totem_boss2_b"), "帮助雪祀：拿到伤痕和空无 %s" % [tm.hand])
	check(is_equal_approx(cm.value, c0 + 4.0), "坍缩值 +4")
	check(tm.declare("rogue_3_totem_boss2_a", "rogue_3_totem_boss2_b", [], true), "伤痕·空无能宣告")
	en.cross_done = 1
	g.state = Game.S.CHOICE
	var d: Array = en.build_deck(2)
	tm.on_deck(d)
	check("sami_omen_winter" in _must(d), "下一个路口出木裂前兆 %s" % [d])
	g.state = Game.S.PLAY
	# 没有头盔：9:00 那项不能选
	g.t = 541.0
	en.cross_done = 2
	en.update(0.016)
	check(en.shown_id == "sami_arm" and g.state == Game.S.CHOICE, "9:00 弹走过萨米的臂膀：%s" % en.shown_id)
	check(_opt("sami_arm", 1).get("disabled", false), "没有头盔，戴上那项灰掉")
	_choose("sami_arm", 0)
	en.recalc()
	check(en.cur == "standard", "没拿头盔是结局一")
	# 拿到头盔再走一次
	en.omen_done = false
	var i0: int = g.ingots
	_event("sami_omen_winter", 0)
	check(_held("3226") and g.ingots == i0 + 30, "搜索营地：头盔 + 30 源石锭")
	check(en.cur == "standard", "还没戴上")
	en.update(0.016)
	_choose("sami_arm", 1)
	check(en.cur == "winter", "戴上头盔 → 结局二：" + en.cur)
	check(not en.omen_wait() or g.t < en.omen_t + 2.0, "选完 2 秒后出终局预告")


# 3.
func _abyss() -> void:
	await _fresh()
	check("s_scout_path" in _must(en.build_deck(1)), "路口一必出探寻前路")
	g.spawner._norm = true
	var e0: Dictionary = g.spawner.spawn_enemy("hound", g.ppos + Vector2(500, 0))
	_event("s_scout_path", 2)
	check(_held("3228"), "征求凛视的意见：路网")
	var e1: Dictionary = g.spawner.spawn_enemy("hound", g.ppos + Vector2(500, 0))
	g.spawner._norm = false
	check(absf(e1.maxhp / e0.maxhp - 1.25) < 0.02 and absf(e1.dmg / e0.dmg - 1.15) < 0.02, "路网：生命 ×%.2f、伤害 ×%.2f" % [e1.maxhp / e0.maxhp, e1.dmg / e0.dmg])
	en.cross_done = 1
	en.cross_due = 2
	g.t = 400.0
	en._deal(2)
	var at := -1
	for i in en.deck.size():
		if en.deck[i].has("line"):
			at = i
	check(at >= 0 and en.deck[at].must and en.deck[at].ends == ["abyss"], "路口二必出凛视画出的路线")
	check(en.deck.filter(func(c): return str(c.type) == "elite").size() <= 1, "有了凛视的路线，不再随机发一张长得一样的紧急作战")
	if at < 0:
		return
	g.enemies.clear()
	en.flip(at)
	check(g.state == Game.S.PLAY, "翻开就开打")
	en.update(0.016)
	check(en.elites.size() > 0 and en.elites.all(func(e): return e.xp == 0.0), "小队 %d 只，没有经验" % en.elites.size())
	check(is_equal_approx(en.line_k, 1.3), "7:00 前开打：生命 ×%.2f" % en.line_k)
	var si: Array = ln.status_items()
	check(si.size() == 1 and ("精英 %d" % en.line_foes()) in str(si[0][0]), "状态栏有剩余只数和秒数：%s" % [si])
	var p0: int = g.pickups.size() if g.pickups is Array else 0
	var guard := 0
	while (not en.elites.is_empty() or not en.squad_pending.is_empty()) and guard < 20:
		guard += 1
		for e in en.elites:
			e.dead = true
		g.enemies = g.enemies.filter(func(e): return not e.dead)
		en.update(0.016)
	check(ln.status_items().is_empty(), "清完状态栏收掉")
	check(en.shown_id == "s_cage" and g.state == Game.S.CHOICE, "清完弹悲观者囚笼：%s" % en.shown_id)
	check((g.pickups.size() if g.pickups is Array else 0) == p0, "没有宝箱")
	var c0: float = cm.value
	_choose("s_cage", 0)
	check(_held("3227") and is_equal_approx(cm.value, c0 + 3.0), "捧花：无垠赠礼、坍缩值 +3")
	check(en.cur == "abyss", "结局三：" + en.cur)
	# 路口二来得晚：剩的时间短，小队生命跟着少
	await _fresh()
	_event("s_scout_path", 2)
	g.t = 520.0
	en.squad_reward = "line"
	en.line_sq = en.deck_cfg.line_cards[0]
	en._spawn_elites()
	check(absf(en.line_k - 0.8) < 0.01, "8:40 开打：生命 ×%.2f" % en.line_k)
	# 没翻那张卡：断线
	await _fresh()
	_event("s_scout_path", 2)
	en.cross_done = 2
	g.t = 541.0
	en.update(0.016)
	_choose("sami_arm", 0)
	check(en.cur == "standard", "没走那条路：结局一")


# 4.
func _buy_invite() -> void:
	# 上架是 70%：换商人序号直到它在架上
	for k in 30:
		g.merchant_idx = k
		if not en.shop_line().is_empty():
			break
	g.ingots = 100
	g.state = Game.S.SHOP
	g.shop_sys.roll()
	var at := -1
	for i in g.shop_items.size():
		if g.shop_items[i].get("line", false):
			at = i
	check(at >= 0 and int(g.shop_items[at].price) == 10, "视界邀约在架上，10 源石锭")
	if at >= 0:
		g.shop_sys.buy(at)
	check(_held("3237") and g.ingots == 90, "买到邀约，剩 %d" % g.ingots)
	g.shop_sys.roll()
	check(not g.shop_items.any(func(it): return it.get("line", false)), "买过就不再上架")
	g.state = Game.S.PLAY


func _step(sec: float) -> void:
	var t1: float = g.t + sec
	while g.t < t1:
		g.t += 0.1
		ln.on_world_tick(0.1)


## 队长四周 5 格里的大景物：name = 掩体那种的个数，"" = 其他的个数
func _props(name: String) -> int:
	var k := 0
	var o := Vector2i((g.ppos / 560.0).floor())
	for x in range(o.x - 5, o.x + 6):
		for y in range(o.y - 5, o.y + 6):
			var it: Array = g.map._big_prop(x, y)
			if not it.is_empty() and (str(it[0]) == "prop_sami_windbreak") == (name != ""):
				k += 1
	return k


func _start_mirage() -> void:
	g.t = 420.0
	en.cross_done = 1
	check("s_change" in _must(en.build_deck(2)), "持邀约时路口二必出变化")
	en.cross_done = 2
	g.enemies.clear()
	g.spawner.spawn_enemy("hound", g.ppos + Vector2(300, 0))
	_event("s_change", 0)
	check(not _held("3237"), "邀约交出去了")
	_step(0.2)
	check(ln.mirage_on() and g.spawner.side_fight and en.hold, "幻境开始：普通刷怪停、9:00 等着")


## 沙地画面的状态往前走 sec 秒（无头不画，自己推）
func _sand_vis(sec: float) -> void:
	var m = g.mech("sand")
	for i in int(sec * 30.0):
		m.vt += 1.0 / 30.0
		m._update(1.0 / 30.0)


func _eternal() -> void:
	await _fresh()
	check(not ("s_change" in _must(en.build_deck(2))), "没有邀约不出变化")
	_buy_invite()
	_start_mirage()
	var spd: float = g.stats.value(&"enemy_speed")
	check(spd < 0.7, "敌人移速 ×%.2f" % spd)
	_step(5.0)
	_sand_vis(6.0)
	check(g.mech("sand").near and TT.t("tip.cold.title", "寒冷") == "积沙", "沙子盖过来：场外的提示说积沙")
	check(not g.enemies.any(func(e): return not e.dead and not e.get("mirage", false)), "原来的怪被沙子带走")
	check(ln.mir.cov.size() == 4 and _props("prop_sami_windbreak") == 4 and _props("") == 0, "四块掩体，雪地的大景物都收了：%d / %d" % [_props("prop_sami_windbreak"), _props("")])
	# 场地里：掩体背风 / 迎风
	var c: Vector2 = ln.mir.cov[0].p
	var w: Vector2 = ln.wind_dir()
	check(ln.sheltered(c + w * 60.0) and not ln.sheltered(c - w * 60.0), "背风一侧有遮挡，迎风一侧没有")
	g.ppos = c - w * 60.0
	g.hp = g.max_hp
	_step(2.2)
	check(absf(g.hp / g.max_hp - 0.98) < 0.011, "每 2 秒 2%%：%.3f" % (g.hp / g.max_hp))
	check(ln.mir.storm, "风里我方伤害降低")
	g.ppos = c + ln.wind_dir() * 60.0
	var h1: float = g.hp
	_step(0.2)
	check(not ln.mir.storm and g.hp == h1, "背风：不掉血、伤害还原")
	g.hp = g.max_hp * 0.151
	g.ppos = c + Vector2(4000, 0)
	_step(6.0)
	check(g.hp >= g.max_hp * 0.1499, "掉血留 15%%：%.3f" % (g.hp / g.max_hp))
	var w0: Vector2 = ln.wind_dir()
	_step(15.0)
	check(ln.wind_dir() != w0 or g.t < float(ln.mir.wind_t), "风向换过")
	check(ln.mir.foes.size() == 22, "一共 22 名敌人：%d" % ln.mir.foes.size())
	check(ln.status_items().size() == 1, "HUD 有剩余时间")
	for e in ln.mir.foes:
		e.dead = true
	_step(0.2)
	check(not ln.mirage_on() and ln.mir.win and _held("3238"), "打完拿到维度流质")
	# 沙子退走：场外的说法改回风雪；身上剩的沙退完为止还是沙，再积就是冰
	var cold = g.mech("cold")
	cold.cleanse()
	cold.immune = 0.0
	cold.add_cold(10.0, false, true)
	check(cold.sandy(), "幻境里场外积的是沙")
	_sand_vis(6.0)
	check(not g.mech("sand").near and not g.mech("sand").on and TT.t("tip.cold.title", "寒冷") == "寒冷", "沙子退干净：提示改回寒冷")
	check(cold.sandy(), "身上剩的沙不半路变成冰")
	cold.cleanse()
	cold.immune = 0.0
	cold.add_cold(10.0, false, true)
	check(not cold.sandy(), "退沙以后再积的是冰")
	cold.cleanse()
	cold.immune = 0.0
	check(not g.spawner.side_fight and not en.hold, "刷怪恢复、9:00 放行")
	check(absf(g.stats.value(&"enemy_speed") - spd / 0.6) < 0.01, "敌人移速还原")
	check(en.cur == "standard", "三处没修，还不是结局四")
	# 重构：第一处坍缩值 +3，第二处源石锭，第三处深度灼痕
	g.t = 541.0
	g.ingots = 60
	en.update(0.016)
	check(en.shown_id == "sami_rebuild1", "9:00 先弹重构：" + en.shown_id)
	check(_opt("sami_rebuild1", 2).is_empty(), "没有安玛的爱就没有那项")
	_choose("sami_rebuild1", 1)
	check(en.shown_id == "sami_rebuild2" and g.state == Game.S.CHOICE, "接第二处")
	_choose("sami_rebuild2", 1)
	check(g.ingots == 10 and en.shown_id == "sami_rebuild3", "接第三处，剩 %d" % g.ingots)
	check(_opt("sami_rebuild3", 1).get("disabled", false), "源石锭不够 200")
	# 幻境收得晚：9:30 已经按「结局一」定下最终 Boss 去预读，这时才修完第三处
	var sp = g.spawner
	sp.boss_idx = g.D.BOSS_TIMES.size() - 1
	g.t = 575.0
	sp.update(0.0)
	check(sp._pre_group == ["will"], "9:35 先按结局一预读：%s" % [sp._pre_group])
	_choose("sami_rebuild3", 0)
	check(_held("3241") and en.cur == "eternal", "三处修完 → 结局四：" + en.cur)
	var c0: float = cm.value
	cm.add(5.0)
	check(cm.value == c0, "重构以后坍缩值不再涨")
	cm.add(-1.0)
	check(cm.value < c0 or c0 <= 0.0, "还能降")
	g.t = 600.0
	sp.update(0.0)
	check(g.final_boss != null and g.final_boss.type == "khan" and g.bosses.size() == 2, "结局四登场的是双王：%s" % [g.bosses.map(func(b): return b.type)])
	# 超时：断线
	await _fresh()
	_buy_invite()
	_start_mirage()
	_step(91.0)
	check(not ln.mirage_on() and not ln.mir.win and not _held("3238"), "超时没有维度流质")
	_step(6.0)
	check(not g.enemies.any(func(e): return e.get("mirage", false) and not e.dead), "没打完的敌人随沙子退走")
	check(_props("prop_sami_windbreak") == 0 and _props("") > 0, "退沙以后掩体没了、雪地的树和石头回来了：%d" % _props(""))
	g.t = 541.0
	en.update(0.016)
	check(en.shown_id == "sami_arm", "没有流质就不弹重构")
	_choose("sami_arm", 0)
	check(en.cur == "standard", "幻境没过：结局一")
	# 开得晚：最晚收在最终 Boss 登场前
	await _fresh()
	g.t = 540.0
	ln.start()
	check(float(ln.mir.end) <= 585.01, "最晚 9:45 收：%.1f" % float(ln.mir.end))


# 5.
func _order() -> void:
	await _fresh()
	for r in ["3226", "3227"]:
		g.progression.gain_relic(r, "event")
	en.flags["sami_helm_on"] = true
	en.recalc()
	check(en.cur == "abyss", "三和二都满足：三")
	g.progression.gain_relic("3238", "event")
	en.recalc()
	check(en.cur == "winter", "拿着流质没修完：三被挡住，落到二：" + en.cur)
	# 重构第二处交出头盔、第三处交出赠礼
	g.t = 541.0
	en.update(0.016)
	_choose("sami_rebuild1", 1)
	_choose("sami_rebuild2", 2)
	check(not _held("3226"), "第二处交出头盔")
	_choose("sami_rebuild3", 2)
	check(not _held("3227") and en.cur == "eternal", "第三处交出赠礼 → 结局四：" + en.cur)
	# 选空间碎片：队友离队 → 接第三处，之后不能再招募
	await _fresh()
	g.progression.gain_relic("3238", "event")
	g.t = 541.0
	en.update(0.016)
	_choose("sami_rebuild1", 0)
	check(_held("3239"), "第一处拿坍缩之种")
	_choose("sami_rebuild2", 0)
	if g.choices.size() > 0 and str(g.choices[0].id).begins_with("sub"):
		g.progression.pick(0)
	check(_held("3240") and en.shown_id == "sami_rebuild3" and g.state == Game.S.CHOICE, "空间碎片后接第三处：" + en.shown_id)
	check(g.rfx.rule("no_recruit") > 0, "不能再招募")


func _bots() -> void:
	for want in ["winter", "abyss", "eternal", "none"]:
		await _fresh()
		en.route = want
		check(en.bot_route() == want, "路线 " + want)
		for q in [["s_lowland", {"winter": 1}], ["s_scout_path", {"abyss": 2}], ["s_cage", {"abyss": 0, "*": 1}], ["s_change", {"eternal": 0, "*": 1}]]:
			if q[0] == "s_change":
				g.progression.gain_relic("3237", "event")
			en.picks.append(["test", "incident", q[0]])
			en.open(q[0])
			var k: int = en.bot_choice()
			var id: String = str(g.choices[k].id) if k >= 0 and k < g.choices.size() else "?"
			var w: int = int(q[1].get(want, q[1].get("*", -1)))
			if w >= 0:
				check(id == "%s:%d" % [q[0], w], "%s 路线在 %s 选 %s" % [want, q[0], id])
			else:
				check(id != "%s:%d" % [q[0], int((q[1] as Dictionary).values()[0])], "%s 路线不走 %s 的入口" % [want, q[0]])
			g.state = Game.S.PLAY

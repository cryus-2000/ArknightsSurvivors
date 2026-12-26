extends Node
## 萨米密文板规则（docs/394 §5、docs/411、docs/459；check.py 场景回归 sami_totem；参数 --balance --theme=sami，不读不写存档）：
## 1. 每一对能宣告的组合宣告以后至少有一个时机，而且没有一个时机是落空的（自选逐项、随机多抽几次）；
## 2. 落空的不让宣告、不消耗：没有路口了配路口布局、中期 Boss 打完了配「乔木」；
## 3. 路口：憧憬在路口时机里翻倍、选完卡才结算；同一个路口两次宣告改两张卡；折扣两份不叠乘、出了路口还原；空卡组不算数；树冠 / 爱恋改出不期而遇；
## 4. 时机：两次宣告的「下一场精英」落在同一只上，同一次宣告的几处依次往后排；中期 Boss 打完，等着的收掉；
## 6. 面板的时机图（docs/459 §2）：前路上没走过的路口 / 中期 Boss 数和规则一致；能宣告的每一对至少点亮一处，点到定完就能宣告；
## 5. 文字：坍缩值消耗（巡视 −2 / −3）、呼救写明「生命」。
const Game = preload("res://scripts/game.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")

var failures := 0
var n_pairs := 0
var g
var tm
var by_name := {}


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("SAMI TOTEM: " + what)
		print("FAIL ", what)


func _reset(t := 0.0) -> void:
	for w in tm.wins:
		g.stats.remove_source("totem_%d" % int(w.id))
	tm.wins.clear()
	tm.hand.clear()
	tm.drones.clear()
	tm.guards.clear()
	tm._price_restore = 0.0
	g.shop_price_mult = 1.0
	g.bosses.clear()
	g.enemies.clear()
	g.t = t
	g.state = Game.S.PLAY
	g.spawner.boss_idx = 0
	var en = g.endg
	en.enabled = true
	en.frozen = false
	en.cross_done = 0
	en.mid_done = 0
	en.c1_deal_t = -1.0
	en.used_common.clear()


func _give(l: String, e: String) -> Array:
	tm.give(by_name[l], true)
	tm.give(by_name[e], true)
	return [by_name[l], by_name[e]]


func _deck(types: Array) -> Array:
	return types.map(func(x): return {"type": x, "must": false, "ends": []})


## 发一副牌再当作选完卡回到战斗
func _cross(types: Array) -> Array:
	var d := _deck(types)
	g.state = Game.S.CHOICE
	tm.on_deck(d)
	tm._tick_windows(0.0)
	return d


func _back() -> void:
	g.state = Game.S.PLAY
	tm.on_world_tick(0.016)


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 4:
		await get_tree().process_frame
	g.set_process(false)
	check(ThemePack.id() == "sami", "要用 --theme=sami 跑")
	tm = g.mech("totem")
	check(tm != null, "萨米有密文板机制")
	if tm == null:
		_done()
		return
	tm._started = true
	tm._demo_done = true   # 机器人不自己宣告
	for b in tm.T.get("boards", []):
		by_name[str(b.name)] = str(b.id)
	_all_pairs()
	_void()
	_crosses()
	_timings()
	_texts()
	_panel()
	_done()


func _done() -> void:
	print("SAMI TOTEM pairs=%d failures=%d" % [n_pairs, failures])
	get_tree().quit()


# 1.
func _all_pairs() -> void:
	var ls: Array = by_name.values().filter(func(x): return tm.is_layout(x))
	var es: Array = by_name.values().filter(func(x): return not tm.is_layout(x))
	for l in ls:
		for e in es:
			_reset()
			if tm.boards[e].has("needs") or tm.why_not(l, e) != "":
				continue
			var nm: String = "%s·%s" % [tm.boards[l].name, tm.boards[e].name]
			if str(tm.boards[l].name) == "乔木" and str(tm.boards[e].kind) == "cross":   # 颜色配得上，但乔木只指中期 Boss、没有卡可改：灰掉，不让白白消耗
				check(tm.why_now(l, e) == "路口类本因要配路口时机", nm + " 灰掉并写原因（%s）" % tm.why_now(l, e))
				continue
			check(tm.why_now(l, e) == "", nm + " 开局就能宣告：" + tm.why_now(l, e))
			n_pairs += 1
			var specs: Array = tm.pick_specs(l)
			var sets: Array = [[]]
			for of in specs:
				var nx: Array = []
				for s in sets:
					for o in of:
						nx.append(s + [str(o)])
				sets = nx
			for picks in sets:
				for rep in (4 if "random" in JSON.stringify(tm.boards[l].normal) else 1):
					_reset()
					tm.give(l, true)
					tm.give(e, true)
					var bad: bool = tm.why_now(l, e, picks) != ""
					var ok: bool = tm.declare(l, e, picks, true)
					check(ok != bad, "%s %s：能不能宣告和 why_now 说的一致" % [nm, picks])
					if not ok:
						check(tm.hand.size() == 2, nm + " 没宣告成就不消耗")
						continue
					check(tm.hand.is_empty(), nm + " 宣告成了两块都消耗")
					check(not tm.wins.is_empty(), nm + " 至少有一个时机")
					for w in tm.wins:
						var cross: bool = str(w.t) in ["cross", "cross_all"]
						if str(w.kind) == "fight":
							check(not cross, nm + " 战斗类本因不落在路口")
						elif str(w.kind) == "cross":
							check(cross, nm + " 路口类本因只落在路口")
			# 机器人选的也都能宣告
			_reset()
			tm.give(l, true)
			tm.give(e, true)
			check(tm.declare(l, e, tm._bot_picks(l, e), true), nm + " 机器人的选法能宣告")


# 2.
func _void() -> void:
	_reset(500.0)
	g.endg.cross_done = 2
	check(tm.crosses_left() == 0, "两个路口都过了，后面没有路口")
	var p := _give("水面", "歇息")
	check(tm.why_now(p[0], p[1]) == "已经没有可指向的路口", "没有路口：写原因（%s）" % tm.why_now(p[0], p[1]))
	check(not tm.declare(p[0], p[1]) and tm.hand.size() == 2, "没有路口：不让宣告、不消耗")
	check(tm.pairs().is_empty(), "没有路口：不算能宣告的一对")
	_reset(500.0)
	g.spawner.boss_idx = 2
	p = _give("乔木", "朗诵")
	check(tm.mids_left() == 0 and tm.why_now(p[0], p[1]) == "后面没有中期 Boss 了", "中期 Boss 打完了：写原因")
	_reset()
	check(tm.crosses_left() == 5, "开局后面 5 个路口（实际 %d）" % tm.crosses_left())
	g.endg.mid_done = 2
	g.endg.cross_done = 1
	g.endg.c1_deal_t = 230.0
	check(tm.crosses_left() == 2, "路口一刚过：还有途中三和路口二（实际 %d）" % tm.crosses_left())


# 3.
func _crosses() -> void:
	# 憧憬协语（路口）：路口里得到的源石锭翻倍，选完卡才结算
	_reset()
	g.ingots = 0
	var p := _give("水面", "憧憬")
	tm.declare(p[0], p[1], [], true)
	tm.on_deck([])
	check(tm.wins.size() == 1 and str(tm.wins[0].st) == "wait", "空卡组不算一个路口")
	_cross(["wish", "rest"])
	check(tm.wins.size() == 1 and str(tm.wins[0].st) == "on", "发牌时时机打开，还没结算")
	g.rfx.gain_ingots(10, "-")
	g.ingots -= 5   # 在商店花掉的不影响
	_back()
	check(tm.wins.is_empty() and g.ingots == 15, "路口里得到 10、花掉 5，选完卡再得 10（实际 %d）" % g.ingots)
	# 同一个路口两次宣告：改两张不同的卡
	_reset()
	p = _give("水面", "惊讶")
	tm.declare(p[0], p[1], [], true)
	p = _give("水面", "歇息")
	tm.declare(p[0], p[1], [], true)
	var d := _cross(["wish", "elite", "incident"])
	var ty: Array = d.map(func(c): return c.type)
	check(ty.has("shop") and ty.has("rest") and ty.has("elite"), "两次宣告改两张非战斗卡（实际 %s）" % str(ty))
	check(is_equal_approx(g.shop_price_mult, 0.5), "惊讶协语半价")
	_back()
	check(is_equal_approx(g.shop_price_mult, 1.0), "出了路口价格还原")
	# 两份半价不叠乘
	_reset()
	for i in 2:
		p = _give("水面", "惊讶")
		tm.declare(p[0], p[1], [], true)
	d = _cross(["wish", "rest", "incident"])
	check(d.filter(func(c): return c.type == "shop").size() == 2, "两份惊讶改两张卡")
	check(is_equal_approx(g.shop_price_mult, 0.5), "两份半价不叠乘（实际 %.2f）" % g.shop_price_mult)
	_back()
	check(is_equal_approx(g.shop_price_mult, 1.0), "两份半价也还原干净（实际 %.2f）" % g.shop_price_mult)
	# 眼睛：第 1 张是结局卡时轮到下一张
	_reset()
	p = _give("眼睛", "歇息")
	tm.declare(p[0], p[1], [], true)
	d = _deck(["incident", "wish"])
	d[0].must = true
	d[0].event = "x"
	g.state = Game.S.CHOICE
	tm.on_deck(d)
	check(str(d[0].type) == "incident" and str(d[1].type) == "rest", "结局卡不改，改下一张")
	_back()
	# 爱恋：普通改出不期而遇，协语改出得偿所愿；树冠挑不期而遇那张
	_reset()
	p = _give("源石", "爱恋")
	tm.declare(p[0], p[1], ["next_cross_card"], true)
	d = _cross(["wish", "rest"])
	var inc: Array = d.filter(func(c): return c.type == "incident" and str(c.get("event", "")) != "")
	check(inc.size() == 1, "爱恋：一张变不期而遇、带着事件（实际 %s）" % str(d))
	_back()
	_reset()
	p = _give("树冠", "爱恋")
	tm.declare(p[0], p[1], [], true)
	d = _deck(["rest", "incident"])
	d[1].event = "x"
	g.state = Game.S.CHOICE
	tm.on_deck(d)
	check(str(d[1].type) == "wish" and not d[1].has("event") and str(d[0].type) == "rest", "树冠·爱恋：不期而遇那张变得偿所愿（实际 %s）" % str(d))
	_back()
	# 大地：每个路口各结算一次，路口都过了就收掉
	_reset()
	g.ingots = 0
	p = _give("大地", "喜悦")
	tm.declare(p[0], p[1], [], true)
	for i in 2:
		_cross(["wish", "rest"])
		_back()
	check(tm.wins.size() == 1 and g.ingots == 56, "大地·喜悦：两个路口各 +28（实际 %d）" % g.ingots)
	g.endg.cross_done = 2
	_back()
	check(tm.wins.is_empty(), "路口都过了，「剩下所有路口」收掉")


# 4.
func _elite(eid: int) -> Dictionary:
	var e := {"id": eid, "elite": true, "boss": false, "dead": false, "pos": g.ppos + Vector2(200, 0), "type": "x"}
	g.enemies.append(e)
	return e


func _timings() -> void:
	_reset()
	var p := _give("猎手", "歌唱")
	tm.declare(p[0], p[1], ["next_elite"], true)
	p = _give("萨满", "沉默")
	tm.declare(p[0], p[1], [], true)
	check(tm.wins.size() == 4, "猎手 1 处 + 萨满 3 处")
	_elite(900001)
	tm._tick_windows(0.0)
	var on: Array = tm.wins.filter(func(w): return w.st == "on")
	check(on.size() == 2 and on.all(func(w): return int(w.target) == 900001), "两次宣告落在同一只精英上（实际开着 %d）" % on.size())
	g.enemies.clear()
	_elite(900002)
	_elite(900003)
	tm._tick_windows(0.0)
	on = tm.wins.filter(func(w): return w.st == "on")
	check(on.size() == 2 and int(on[0].target) != int(on[1].target), "同一次宣告的两处分到两只上（实际开着 %d）" % on.size())
	_reset()
	p = _give("乔木", "朗诵")
	tm.declare(p[0], p[1], [], true)
	check(tm.wins.size() == 1, "乔木等中期 Boss")
	g.spawner.boss_idx = 2
	tm._tick_windows(0.0)
	check(tm.wins.is_empty(), "中期 Boss 都打完了，等着的收掉")


# 5.
func _texts() -> void:
	check(tm.collapse_cost(by_name["巡视"], false) == -2 and tm.collapse_cost(by_name["巡视"], true) == -3, "巡视消耗 2 / 3 点坍缩值")
	check(tm.collapse_cost(by_name["歌唱"], true) == -1, "其余消耗 1 点")
	check(str(tm.effect_text(by_name["呼救"], false)).contains("生命"), "呼救写明回复的是生命")


# 6.
func _panel() -> void:
	for st in [[0.0, 0, 0, 0, -1.0], [100.0, 0, 1, 0, -1.0], [205.0, 0, 2, 0, -1.0], [250.0, 1, 2, 1, 240.0], [370.0, 1, 2, 0, -1.0], [400.0, 1, 3, 1, 380.0], [430.0, 2, 3, 1, 240.0], [560.0, 2, 3, 2, 240.0]]:
		_reset(st[0])
		g.spawner.boss_idx = st[1]
		g.endg.mid_done = st[2]
		g.endg.cross_done = st[3]
		g.endg.c1_deal_t = st[4]
		var r: Array = tm.route()
		var nc: int = r.filter(func(x): return x.k == "cross" and not x.past).size()
		var nm: int = r.filter(func(x): return x.k == "mid" and not x.past).size()
		check(nc == tm.crosses_left(), "t=%s 时机图剩 %d 个路口，规则剩 %d 个" % [st[0], nc, tm.crosses_left()])
		check(nm == tm.mids_left(), "t=%s 时机图剩 %d 个中期 Boss，规则剩 %d 个" % [st[0], nm, tm.mids_left()])
		tm._open_overlay()
		var pn = tm._pn
		for l in by_name.values():
			if not tm.is_layout(l):
				continue
			for e in by_name.values():
				if tm.is_layout(e) or tm.boards[e].has("needs") or tm.why_now(l, e) != "":
					continue
				tm.hand = [l, e]
				pn._pick_layout(l)
				pn.sel_e = e
				pn._fix_picks()
				pn._refresh()
				var good: Array = pn._marks.keys().filter(func(k): return str(pn._marks[k].why) == "")
				var name: String = "t=%s %s·%s" % [st[0], tm.boards[l].name, tm.boards[e].name]
				check(not good.is_empty(), name + " 至少点亮一处")
				for k in good:
					if int(pn._marks[k].slot) >= 0 and pn.picks.has(""):
						pn._act({"kind": "timing", "slot": int(pn._marks[k].slot), "opt": str(pn._marks[k].opt)})
				check(pn._ready_to_declare(), name + " 定完时机就能宣告")
		pn.visible = false
		tm._end_panel()

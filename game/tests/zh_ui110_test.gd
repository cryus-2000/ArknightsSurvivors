extends Node
## 中文电脑端界面放大（docs/276 §16.7）：网页版界面大小缺省 110%，画面只剩约 1164×655，按 1280×720 排的几页会出屏、压住指挥台。
## 110%（和设置里最大的 120%）下逐页量：事件（4 条 / 12 条选项）、选卡（招募 3 / 4 / 6 张带「婉拒」、升级、五选一藏品、卡下写两行结局名的
## 路线卡）、商店（5 / 6 件）的卡片和按键都在屏内、在指挥台上面，按键不压卡片，点得到；水月的属性页写得下头两条技能。
## 110% 时各页画到屏幕上不小于 1 倍：小于 1 倍，1 像素的边线会整条落空、小字会少一行像素；要么正好 1 倍，要么大出不少，不留 1.002 这种零头。
## 最后换回 100%：各页和一开始的 100% 位置一样（放大时挪过的都放得回去）
const Loc = preload("res://scripts/core/loc.gd")
const UM = preload("res://scripts/ui_motion.gd")
const CONSOLE := 107.5   # 指挥台最高处（队长头上的等级牌）离画面底边（hud_v3._leader）
var game: Node
var failures := 0
var at100 := {}


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	run.call_deferred()


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func buttons(box: Node) -> Array:
	return box.get_children().filter(func(c): return c is Button and c.visible and not c.is_queued_for_deletion())


## 面板（界面逻辑）坐标里的位置，算上缩放
func rects(list: Array) -> Array:
	return list.map(func(c): return game.panel.get_global_transform().affine_inverse() * c.get_global_rect())


func cards() -> Array:
	return rects(buttons(game.panel_col if game.panel_scroll.visible else game.panel_box))


func keys() -> Array:
	return rects(buttons(game.panel))


## 这一页画到屏幕上是几倍（设计像素 → 屏幕像素）。有按键的页量按键：6 张招募整排还要按宽度再缩一次，100% 时也缩
func screen_k() -> float:
	var ks := buttons(game.panel)
	var c: Control = ks[0] if not ks.is_empty() else (game.panel_scroll if game.panel_scroll.visible else game.panel_box)
	return c.get_global_transform_with_canvas().get_scale().x


func click(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p * Cfg.ui_k
		e.global_position = e.position
		e.pressed = pressed
		Input.parse_input_event(e)
		await frames(2)


## 点一下，返回点到的是第几项（一项也没点到 = -1）。面板刚弹出时有防误触的锁（choice_panel._tap_ok），锁里点中只移高亮、不生效：
## 把锁拉长，借它看点到了谁，页面不变
func aim(p: Vector2) -> int:
	game.nav_sel = -1
	game.panel_ui.sel_t0 = UM.now() + 5.0
	await click(p)
	return game.nav_sel


## below：卡片下面还要写字的高（设计像素，跟着卡片一起缩）
func measure(tag: String, pct: int, below := 0.0) -> void:
	var cs := cards()
	var ks := keys()
	if pct == 100:
		var now: Array = cs + ks + rects([game.panel_scroll])
		if at100.has(tag):
			var same: bool = now.size() == at100[tag].size()
			for i in now.size():
				same = same and (now[i] as Rect2).is_equal_approx(at100[tag][i])
			check(same, "%s：换回 100%% 后位置和原来不一样\n  原来 %s\n  现在 %s" % [tag, str(at100[tag]), str(now)])
		else:
			at100[tag] = now
		return
	tag = "%d%% %s" % [pct, tag]
	var vs: Vector2 = game.panel.size
	var free := Rect2(0.0, 0.0, vs.x, vs.y - CONSOLE)
	check(not cs.is_empty(), tag + "：没有卡片")
	if pct == 110:
		var k := screen_k()
		check(k > 0.9995 and (k < 1.0005 or k > 1.03), "%s：画到屏幕上是 %.4f 倍，应正好 1 倍或大于 1.03 倍" % [tag, k])
	for i in cs.size():
		var r: Rect2 = cs[i]
		r.size.y += below * r.size.x / (game.panel_box.get_child(0) as Control).size.x if below > 0.0 else 0.0
		if game.panel_scroll.visible and game.choices.size() > 4:   # 条数多的要滚，竖着看滚动区
			r = Rect2(r.position.x, 0.0, r.size.x, 1.0)
		check(free.encloses(r), "%s：第 %d 张 %s 不在屏内、指挥台以上（%s）" % [tag, i + 1, r, free.size])
	if game.panel_scroll.visible:
		var sr: Rect2 = rects([game.panel_scroll])[0]
		check(free.encloses(sr), "%s：选项列 %s 不在屏内、指挥台以上（%s）" % [tag, sr, free.size])
	for i in ks.size():
		check(free.encloses(ks[i]), "%s：第 %d 个按键 %s 不在屏内、指挥台以上（%s）" % [tag, i + 1, ks[i], free.size])
		for r in cs:
			check(not (ks[i] as Rect2).intersects(r), "%s：第 %d 个按键 %s 压着卡片 %s" % [tag, i + 1, ks[i], r])


func show_cards(title: String, opts: Array, kind: String, sub := "") -> void:
	game.panel.visible = false
	game.state = game.S.PLAY
	game.panel_ui.show_choices(title, opts, kind, sub)
	game.panel_ui.motion.skip()


func run() -> void:
	game = load("res://game.tscn").instantiate()
	add_child(game)
	await frames(30)
	game.intro_screen.release_transport()
	game.show_queue.clear()
	game.pending_levelups = 0
	game.pending_chests = 0
	check(not Loc.on() and Cfg.ui_form() == 0, "这条查的是中文电脑端")
	Cfg.ui_size_set = true
	for pct in [100, 110, 120, 100]:
		Cfg.ui_size_pct = pct
		Cfg.view_changed.emit()
		await frames()
		check(is_equal_approx(game.panel.size.x, 1280.0 / Cfg.ui_k) and is_equal_approx(Cfg.ui_k, pct / 100.0), "%d%%：界面宽 %.1f，倍数 %.2f" % [pct, game.panel.size.x, Cfg.ui_k])
		await pages(pct)
	print("ZH UI110 failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func pages(pct: int) -> void:
	# ---- 事件
	game.panel.visible = false
	game.state = game.S.PLAY
	game.ingots = 30
	game.endg.open("opening")
	await frames()
	check(game.choices.size() == 4, "事件「开端」应有 4 条选项（现在 %d）" % game.choices.size())
	await measure("事件 4 条", pct)
	var many: Array = []
	for i in 12:
		many.append({"kind": "event", "id": "sub:give:%d" % i, "name": "藏品 %d" % (i + 1), "desc": "说明", "chips": [], "cat": "事件"})
	show_cards("选择交出的藏品", many, "event", "只收纯属性藏品。")
	await frames()
	await measure("事件 12 条", pct)
	# ---- 选卡
	var rc: Array = game.progression.recruit_cards()
	for n in [3, 4, 6]:
		show_cards("招募干员", rc.slice(0, n), "level")
		game.panel_ui.add_recruit_decline()
		await frames()
		await measure("招募 %d 张" % n, pct)
	if pct == 110:
		check(await aim(keys()[0].get_center()) == 6, "点「婉拒」应点到它（现在点到的是 %d）" % game.nav_sel)
	var ids: Array = game.RL.keys()
	var ro: Array = ids.slice(0, 5).map(func(id): return {"kind": "relic", "id": id, "name": game.rfx.display_name(id), "desc": game.rfx.display_desc(id), "cat": "藏品"})
	show_cards("升级！", ro.slice(0, 3), "level", "选择一项强化")
	await frames()
	await measure("升级 3 张", pct)
	show_cards("获得藏品", ro, "relic")
	await frames()
	await measure("藏品 5 张", pct)
	Cfg.endings_cleared.assign(["knight", "deep"])
	var node := {"kind": "event", "name": "", "ends": ["knight", "deep"]}
	show_cards("深入海洋 · 路口一", [node, node, node].map(func(c): return {"kind": "node", "id": "x", "name": "", "desc": "", "node": c}), "cross", "选一张翻开，翻开即生效")
	await frames()
	await measure("路线 3 张", pct, 42.0)
	# ---- 商店
	game.panel.visible = false
	game.state = game.S.PLAY
	game.ingots = 40
	game.merchant = {"pos": game.ppos, "life": 60.0, "near": false, "purchases": 0}
	game.shop_sys.open()
	await frames()
	check(game.shop_items.size() == 5 and keys().size() == 2, "商店应是 5 件货、2 个按键（现在 %d、%d）" % [game.shop_items.size(), keys().size()])
	await measure("商店 5 件", pct)
	if pct == 110:
		check(await aim(cards()[4].get_center()) == 4, "点第五件货应点到它（现在点到的是 %d）" % game.nav_sel)
	game.shop_items.insert(1, game.shop_items[1].duplicate())
	game.shop_ui.build(true)
	await frames()
	await measure("商店 6 件", pct)
	game.merchant = {}   # 主控就站在商人这儿，不撤掉的话关了又自动开
	game.shop_items.clear()
	game.shop_sys.close()
	await frames()
	# ---- 属性：水月的数值行最多
	if pct == 110:
		game.panel.visible = false
		game.dmg_out = {"水月": 5200.0, "触手": 3100.0, "烛火": 900.0}
		game.state = game.S.STATS
		await frames(4)
		var sr: Rect2 = game.stats_screen._sc_rect.get("skills", Rect2())
		var need := 0.0
		for row in game.stats_screen.skill_rows_data().slice(0, 2):
			need += game.result_screen.skill_row_full_h(Rect2(0.0, 0.0, sr.size.x + 14.0, 100.0), row, 11)
		check(need > 0.0 and sr.size.y + 0.5 >= need, "110%% 属性页（%s）：头两条技能要 %.0f，只留了 %.0f" % [game.ch.display_name(), need, sr.size.y])
		game.state = game.S.PLAY

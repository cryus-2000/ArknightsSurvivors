extends Node
## 手机「详情」框里的点击（docs/276 §16.7，12-26 审查）：外文把框放宽到至少 240，会盖住旁边的卡，框自己又不接点击。
## 界面 110%（网页版缺省）：100% 时选卡页的框只比卡宽一点，盖不到邻卡。
## 商店：选中 A → 开 B 的「详情」→ 点框里落在 A 上的地方 → 只收起说明，没扣锭、没买、选中的还是 A；框外再点 A 照旧买下；
## 点框里落在 B 自己身上的地方也只收起。选卡页（五选一藏品）同样。中文：框不出自己那张卡，点在框里照旧算点这张卡。
## 全程走 Input.parse_input_event 的真实触点（缺省会跟着补一个模拟鼠标键，卡片按钮认的是它）
var failures := 0
var game: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("DETAIL TAP: " + what)


func _ready() -> void:
	call_deferred("run")


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


## 一次点按（按下 + 抬起），p = 界面坐标
func tap(p: Vector2) -> void:
	var sp: Vector2 = p * Cfg.ui_k * Vector2(get_tree().root.size) / get_viewport().get_visible_rect().size
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = sp
		e.pressed = pressed
		Input.parse_input_event(e)
		await frames(2)


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
	await frames(2)


func cards() -> Array:
	return game.panel_box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())


## 说明框（面板坐标）换成全局坐标
func box() -> Rect2:
	var b: Rect2 = game.panel_ui._detail_box
	return Rect2(b.position + game.panel_tip.get_global_rect().position, b.size)


## 点第 i 张卡的「详情」键，等框画出来
func open_detail(i: int) -> void:
	var c: Button = cards()[i]
	await tap(c.get_global_transform() * (c.get_meta("detail_r") as Rect2).get_center())
	await frames(3)
	check(game.panel_ui.detail_i == i, "点「详情」键应展开第 %d 张的说明（现在 %d）" % [i, game.panel_ui.detail_i])


## 卡底部的操作条：说明框盖不到的地方
func foot(i: int) -> Vector2:
	var r: Rect2 = cards()[i].get_global_rect()
	return Vector2(r.get_center().x, r.end.y - 16.0 * r.size.y / cards()[i].size.y)


## 第 a 张卡上没被说明框盖住、也不在「详情」键上的一点（从下往上找）
func bare(a: int) -> Vector2:
	var c: Button = cards()[a]
	var r: Rect2 = c.get_global_rect()
	var chip: Rect2 = c.get_global_transform() * (c.get_meta("detail_r", Rect2()) as Rect2).grow(12.0)
	for y in range(int(r.end.y) - 10, int(r.position.y) + 10, -8):
		for x in range(int(r.position.x) + 8, int(r.end.x) - 8, 8):
			if not box().grow(4.0).has_point(Vector2(x, y)) and not chip.has_point(Vector2(x, y)):
				return Vector2(x, y)
	return Vector2.INF


## 有「详情」的卡 b，和被它的说明框盖住一块的邻卡 a；找不到返回 []
func pair() -> Array:
	var cs := cards()
	for b in cs.size():
		if not cs[b].get_meta("more", false) or not (cs[b].get_meta("detail_r", Rect2()) as Rect2).has_area():
			continue
		await open_detail(b)
		for a in cs.size():
			var hit: Rect2 = cs[a].get_global_rect().intersection(box())
			if a != b and hit.size.x > 8.0 and hit.size.y > 12.0:
				await open_detail_off(b)
				return [a, b]
		await open_detail_off(b)
	return []


func open_detail_off(b: int) -> void:
	game.panel_ui.detail_i = -1
	await frames(2)


## 关张，收走商人和货（商人就在脚下，不收走主循环会马上再开张；下一种语言重新上货）
func shut() -> void:
	game.merchant = {}
	game.shop_items.clear()
	game.shop_sys.close()
	await frames(4)


func shop(lang: String) -> void:
	Cfg.Loc.setup(lang)
	game.state = game.S.PLAY
	game.ingots = 200
	game.merchant = {"pos": game.ppos, "life": 60.0, "near": false, "purchases": 0}
	game.merchant_idx = 1
	for k in 40:   # 货是随机的：重上到有一件说明长、手机卡面写不全的为止
		seed(k)
		game.shop_items.clear()
		game.shop_sys.roll()
		if game.shop_items.any(func(it): return it.kind == "relic" and str(it.desc).length() > 40):
			break
	game.shop_sys.open()
	await wait(0.6)
	var U = game.panel_ui
	if lang == "zh":
		var i: int = range(cards().size()).filter(func(k): return cards()[k].get_meta("more", false)).front() if cards().any(func(c): return c.get_meta("more", false)) else -1
		if i >= 0:
			await open_detail(i)
			check(not box().has_area(), "中文不记说明框")
			await tap(cards()[i].get_global_rect().get_center())
			check(U.detail_i == -1 and U.sel_i == i, "中文：点在框里照旧选中这张卡（选中 %d，要 %d）" % [U.sel_i, i])
		await shut()
		return
	var ab: Array = await pair()
	check(not ab.is_empty(), "%s：货架上应有一张卡的说明框盖住邻卡" % lang)
	if ab.is_empty():
		return
	var a: int = ab[0]
	var b: int = ab[1]
	await tap(foot(a))
	check(U.sel_i == a, "%s：点操作条选中第 %d 张（现在 %d）" % [lang, a, U.sel_i])
	var gold: int = game.ingots
	await open_detail(b)
	var p: Vector2 = cards()[a].get_global_rect().intersection(box()).get_center()
	await tap(p)
	check(U.detail_i == -1, "%s：点在框里应收起说明" % lang)
	check(game.ingots == gold and not game.shop_items[a].get("sold", false), "%s：点在框里不能买下旁边那件（锭 %d → %d）" % [lang, gold, game.ingots])
	check(U.sel_i == a, "%s：选中的不变（%d → %d）" % [lang, a, U.sel_i])
	await open_detail(b)
	await tap(cards()[b].get_global_rect().intersection(box()).get_center())
	check(U.detail_i == -1 and U.sel_i == a and game.ingots == gold, "%s：点在框里落在自己那张卡上也只收起（选中 %d）" % [lang, U.sel_i])
	var ga: Rect2 = cards()[a].get_global_rect()
	var gb: Rect2 = cards()[b].get_global_rect()
	await open_detail(b)
	await tap(Vector2((minf(ga.end.x, gb.end.x) + maxf(ga.position.x, gb.position.x)) / 2.0, box().get_center().y))
	check(U.detail_i == -1 and U.sel_i == a and game.ingots == gold, "%s：点在框里、两张卡中间的空处也收起（说明 %d）" % [lang, U.detail_i])
	await open_detail(b)
	check(bare(a) != Vector2.INF, "%s：第 %d 张应有露在框外的地方" % [lang, a])
	await tap(bare(a))
	check(game.shop_items[a].get("sold", false), "%s：框外再点选中的那张，照旧买下（锭 %d → %d）" % [lang, gold, game.ingots])   # 有的藏品自己给锭，不看锭数
	await shut()


func choice(lang: String) -> void:
	Cfg.Loc.setup(lang)
	game.state = game.S.PLAY
	var opts: Array = game.RL.keys().filter(func(id): return str(game.RL[id].get("desc", "")).length() > 40).slice(0, 5).map(func(id): return {"kind": "relic", "id": id, "name": game.RL[id].name, "desc": game.RL[id].desc})
	game.panel_ui.show_choices("选择藏品", opts, "relic")
	await wait(1.2)
	var U = game.panel_ui
	var ab: Array = await pair()
	check(not ab.is_empty(), "%s：五选一时应有一张卡的说明框盖住邻卡" % lang)
	if ab.is_empty():
		return
	await tap(foot(ab[0]))
	check(U.sel_i == ab[0], "%s：选中第 %d 张（现在 %d）" % [lang, ab[0], U.sel_i])
	await open_detail(ab[1])
	await tap(cards()[ab[0]].get_global_rect().intersection(box()).get_center())
	check(U.detail_i == -1 and U.sel_i == ab[0] and game.state == game.S.CHOICE, "%s：选卡页点在框里只收起说明（选中 %d，状态 %d）" % [lang, U.sel_i, game.state])
	var c: int = range(cards().size()).filter(func(k): return not ab.has(k)).front()
	await open_detail(ab[1])
	Pad._set_using(true)
	cards()[c].pressed.emit()
	Pad._set_using(false)
	check(U.sel_i == c, "%s：手柄按确认照旧选中焦点那张（选中 %d，要 %d）" % [lang, U.sel_i, c])
	game.panel.visible = false
	game.choices.clear()


func run() -> void:
	get_window().size = Vector2i(1688, 780)
	game = load("res://game.tscn").instantiate()
	add_child(game)
	await frames(20)
	game.pending_levelups = 0
	game.pending_chests = 0
	for lang in ["en", "ja", "ko", "zh"]:
		await shop(lang)
	for lang in ["en", "ja", "ko"]:
		await choice(lang)
	print("DETAIL TAP: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

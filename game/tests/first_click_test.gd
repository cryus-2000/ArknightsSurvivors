extends Node
## 打开页面、入场动画还在放时，第一下点击 / 按键就要生效（12-28 用户「第一下没有任何反馈感觉是没点到」，docs/62 §2.5）。
## 图鉴点卡 / Esc、寻访 Esc（入口、本次寻访）、蚀刻章返回键 / Esc、危机合约主页返回 / Esc、暂停菜单「继续」、不期而遇选项点一下就进下一步。
## 反例也查：寻访入口第一下按回车只收起开场，不能直接花掉凭证。
const UIMo = preload("res://scripts/ui_motion.gd")
const Roster = preload("res://scripts/core/roster.gd")
var bad := 0


func _ready() -> void:
	call_deferred("run")


func _ck(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FIRST CLICK 不对：", what)


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


## 视口坐标点一下（按下 + 抬起）
func _click(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = down
		get_viewport().push_input(e, true)
		await _frames(1)


func _key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = down
		get_viewport().push_input(e, true)
		await _frames(1)


func _idle(title) -> void:
	for i in 400:
		await get_tree().process_frame
		if not title.transition.busy:
			return


func run() -> void:
	Cfg.reduce_motion = false
	Cfg._touch = 0
	UIMo.force_play = true
	var title = load("res://main.tscn").instantiate()
	add_child(title)
	await _frames()
	title.intro = title.INTRO_LEN
	await _gallery(title)
	await _hunt(title)
	await _medals(title)
	await _contract(title)
	title.queue_free()
	await _frames(5)
	await _pause()
	UIMo.force_play = false
	print("FIRST CLICK failures=%d" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _gallery(title) -> void:
	var gal = title.gallery
	gal.open()
	await _frames(4)
	gal.intro.skip()   # 开场的权限板另算；这里查的是页面自己的入场
	_ck(not gal.entries[gal.sel].get("locked", false), "图鉴：干员页一打开要停在已招募的干员上")
	gal.open_t0 = gal._now()
	_ck(gal._busy(), "图鉴：测试前提是入场动画还在放")
	var want: int = gal.vlist[3]
	for h in gal.hits:
		if h[1] == "card" and h[2] == want:
			await _click(gal.get_global_transform() * (gal.doff + h[0].get_center() * gal.dk))
			break
	_ck(gal.sel == want, "图鉴：第一下点卡要选中（现在 %d，要 %d）" % [gal.sel, want])
	gal.open_t0 = gal._now()
	await _key(KEY_ESCAPE)
	_ck(not gal.visible, "图鉴：第一下 Esc 要关掉")
	if gal.visible:
		gal.close()
	await _idle(title)


func _hunt(title) -> void:
	var had: Dictionary = Cfg.roster_tickets.duplicate()
	var unlocked: Array = Cfg.roster_unlocked.duplicate()
	Cfg.roster_tickets = {"hunt": 9}
	Cfg.roster_unlocked = Roster.STARTERS + ["lumen", "skadi", "specter_unchained", "siege", "ulpianus"]
	var host = title.hunt_ui
	_ck(host.open(), "寻访：要能打开")
	var hh = host.hh
	_ck(hh.intro.active(), "寻访：测试前提是开场还在放")
	var n: int = hh._vouchers()
	await _key(KEY_ENTER)
	_ck(hh.open and hh.mode == "entry" and hh._vouchers() == n, "寻访：第一下回车只收起开场，不能花凭证")
	hh.open = false
	await _frames(4)
	await _idle(title)   # 关页后标题有一小段转场，锁输入
	host.open()
	_ck(hh.intro.active(), "寻访：再打开也有开场")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_ck(not host.visible, "寻访：第一下 Esc 要关掉")
	hh.open = false
	await _frames(4)
	await _idle(title)
	# 拉链袋：点一下回车就自动拉开（12-29：原来要按住，点一下没有任何反应）
	host.open()
	hh.intro.skip()
	hh.results = [{"id": Roster.STARTERS[0]}]
	hh._play()
	_ck(hh.mode == "bag", "寻访：测试前提是进到拉链袋（现在 %s）" % hh.mode)
	hh._tr = ""
	await _key(KEY_ENTER)
	_ck(hh._open_to == 1.0 or hh._open >= 1.0 or hh.mode != "bag", "寻访：拉链袋点一下回车要自动拉开")
	hh.open = false
	await _frames(4)
	await _idle(title)
	host.open()
	hh.intro.skip()
	hh.results = [{"id": Roster.STARTERS[0]}]
	hh._summary()
	await _frames(2)
	await _key(KEY_ESCAPE)
	_ck(hh.mode == "entry", "寻访：「本次寻访」按 Esc 要回到入口（现在 %s）" % hh.mode)
	hh.open = false
	await _frames(4)
	Cfg.roster_tickets = had
	Cfg.roster_unlocked = unlocked
	await _idle(title)


func _medals(title) -> void:
	var m = title.medals_ui
	m.open()
	await _frames()
	m.open_t = 0.2
	await _key(KEY_ESCAPE)
	_ck(not m.visible, "蚀刻章：第一下 Esc 要关掉")
	if m.visible:
		m.close()
	await _idle(title)


func _contract(title) -> void:
	var c = title.contract_ui
	c.open("hub")
	await _frames(4)
	c.t = 0.3
	await _key(KEY_ESCAPE)
	await _idle(title)
	await _frames(30)
	_ck(not c.visible, "危机合约：第一下 Esc 要退出主页")
	if c.visible:
		c.close()
	c.open("hub")
	await _frames(4)
	c.t = 0.3
	var hit := false
	for h in c._hits:
		if str(h[1]) == "@back":
			hit = true
			await _click(c.get_global_transform() * (h[0] as Rect2).get_center())
			break
	_ck(hit, "危机合约：主页要有返回键")
	await _idle(title)
	await _frames(30)
	_ck(not c.visible, "危机合约：第一下点「返回」要退出主页")


func _pause() -> void:
	var g = load("res://game.tscn").instantiate()
	add_child(g)
	await _frames(20)
	g.pending_levelups = 0
	g.pending_chests = 0
	g.state = g.S.PLAY
	await _frames()
	g.state = g.S.PAUSE
	await _frames(4)
	_ck(g.result_screen.motion_running(), "暂停：测试前提是表盘还在转")
	var hit := false
	for b in g.result_btns:
		if str(b[1]) == "resume":
			hit = true
			await _click((b[0] as Rect2).get_center() * Cfg.ui_k)
			break
	_ck(hit, "暂停：要有「继续」按钮（现有 %s）" % str(g.result_btns.map(func(x): return x[1])))
	_ck(g.state == g.S.PLAY, "暂停：第一下点「继续」要回到对局（状态 %d）" % g.state)
	await _event(g)
	g.queue_free()
	await _frames(3)


## 不期而遇：弹出防误触的 0.3 秒过后，点一下选项就进下一步，不用再点「确定」
func _event(g) -> void:
	g.pending_levelups = 0
	g.pending_chests = 0
	g.show_queue.clear()
	g.state = g.S.PLAY
	g.endg.open("meeting")
	await _frames(3)
	_ck(g.state == g.S.CHOICE and g.choice_kind == "event", "不期而遇：测试前提是事件页开着")
	await get_tree().create_timer(1.2, true, false, true).timeout
	var i := -1
	for k in g.choices.size():
		if not g.choices[k].get("disabled", false):
			i = k
			break
	var before: Array = g.choices.duplicate()
	var card: Control = g.panel_col.get_child(i)
	await _click(card.get_global_rect().get_center())
	await _frames(3)
	_ck(g.state != g.S.CHOICE or g.choices != before, "不期而遇：点一下选项就要生效（第 %d 项）" % i)

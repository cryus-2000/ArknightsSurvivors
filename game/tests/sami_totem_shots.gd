extends Node
## 萨米密文宣告面板截图（自审 / 对照用，docs/459 §2）：各种手牌、时刻、时机状态各一张，宣告演出按时间截几张，最后一张是战斗里的 HUD。
## 用法：godot --path game --fixed-fps 60 --resolution 1280x720 res://tests/sami_totem_shots.tscn -- --balance --realtime --theme=sami --shots-out=<目录> [--touch] [--rec]
## --rec：另外按 30 帧 / 秒存一段「选布局 → 选本因 → 定时机 → 宣告」的操作录像（r_#####.png）
const Game = preload("res://scripts/game.gd")

var g
var tm
var pn
var out := ""
var by_name := {}
var rec := false
var rec_n := 0


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("s_%s.png" % name))


func _wait(sec: float) -> void:
	for k in int(sec * 60.0):
		await get_tree().process_frame
		if rec and k % 2 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("r_%05d.png" % rec_n))
			rec_n += 1


func _hand(names: Array) -> void:
	tm.hand.clear()
	for n in names:
		tm.give(by_name[n], true)


func _at(t: float, boss_idx: int, mid_done: int, cross_done: int, c1 := -1.0) -> void:
	g.t = t
	g.spawner.boss_idx = boss_idx
	g.endg.enabled = true
	g.endg.frozen = false
	g.endg.mid_done = mid_done
	g.endg.cross_done = cross_done
	g.endg.c1_deal_t = c1


func _open(l := "", e := "", picks: Array = []) -> void:
	if pn != null and pn.visible:
		pn.visible = false
		tm._end_panel()
	g.state = g.S.PLAY
	tm.open_panel()
	pn = tm._pn
	pn.process_mode = Node.PROCESS_MODE_ALWAYS
	if l != "":
		pn._pick_layout(by_name[l])
		pn.sel_e = by_name[e] if e != "" else ""
		pn._fix_picks()
		for i in picks.size():
			pn.picks[i] = picks[i]
	for k in 2:
		await get_tree().process_frame


func _ready() -> void:
	var od := "build/totem_shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots-out="):
			od = arg.get_slice("=", 1)
		if arg == "--rec":
			rec = true
	out = od if od.is_absolute_path() else ProjectSettings.globalize_path("res://../" + od)
	DirAccess.make_dir_recursive_absolute(out)
	var do_rec := rec
	rec = false
	g = load("res://game.tscn").instantiate()
	add_child(g)
	await _wait(1.0)
	tm = g.mech("totem")
	tm._started = true
	tm._demo_done = true
	g.bot = null
	g.pending_levelups = 0
	g.pending_chests = 0
	g.show_queue.clear()
	for b in tm.T.get("boards", []):
		by_name[str(b.name)] = str(b.id)
	g.process_mode = Node.PROCESS_MODE_DISABLED   # 局面停住，只有面板在走
	await _hand_shots()
	if do_rec:
		await _record()
	g.process_mode = Node.PROCESS_MODE_INHERIT
	# HUD：两处开着的时机 + 手里还有能宣告的
	pn.visible = false
	tm._end_panel()
	g.state = g.S.PLAY
	tm.wins.clear()
	_at(150.0, 0, 2, 0)
	_hand(["黜人", "歌唱", "战士", "沉默", "猎手", "朗诵", "眼睛", "惊讶"])
	tm.declare(by_name["黜人"], by_name["歌唱"], [], true)
	tm.declare(by_name["战士"], by_name["沉默"], [], true)
	tm.give(by_name["辩论"])
	tm._np_t = -9.0
	await _wait(0.35)
	await _shot("20_hud")
	print("TOTEM SHOTS done")
	get_tree().quit(0)


func _hand_shots() -> void:
	_at(22.0, 0, 0, 0)
	_hand(["猎手", "眼睛", "歌唱", "惊讶", "呼救"])
	await _open()
	await _shot("01_open")
	await _open("猎手", "歌唱")
	await _shot("02_pick")
	await _open("猎手", "歌唱", ["next_boss"])
	pn.hover = {"kind": "declare"}
	await _shot("03_ready")
	_at(262.0, 1, 2, 1, 240.0)
	_hand(["兽类", "猎手", "拱门", "喜悦", "捕猎", "筑巢", "筑巢"])
	await _open("兽类", "筑巢")
	await _shot("04_beast")
	_hand(["大地", "光芒", "树冠", "惊讶", "憧憬", "爱恋", "歌唱"])
	await _open("大地", "惊讶")
	await _shot("05_earth")
	_at(425.0, 2, 3, 1, 240.0)
	_hand(["英雄", "人类", "萨满", "雪祀", "黜人", "战士", "歌唱", "沉默", "朗诵", "慰藉", "呼救", "辩论", "告解", "巡视", "掠夺", "歇息"])
	tm.declare(by_name["黜人"], by_name["沉默"], [], true)
	tm.declare(by_name["萨满"], by_name["朗诵"], [], true)
	await _open("英雄", "歌唱")
	await _shot("06_hero")
	pn.scroll = 420.0
	for k in 3:
		await get_tree().process_frame
	await _shot("07_scrolled")
	await _open("人类", "歇息")
	await _shot("08_void")
	tm.wins.clear()
	_at(590.0, 2, 3, 2, 240.0)
	_hand(["眼睛", "乔木", "惊讶", "筑巢"])
	await _open()
	await _shot("09_late")
	_hand([])
	await _open()
	await _shot("10_empty")
	_at(22.0, 0, 0, 0)
	_hand(["砂石", "巡视"])
	await _open("砂石", "巡视")
	pn._declare()
	for q in [0.12, 0.28, 0.40, 0.55, 0.9]:
		pn.decl_t = q
		pn.set_process(false)
		pn.queue_redraw()
		await get_tree().process_frame
		await _shot("11_decl_%02d" % int(q * 100))
	pn.set_process(true)
	pn.decl_t = -1.0
	tm.wins.clear()


func _record() -> void:
	_at(22.0, 0, 0, 0)
	_hand(["猎手", "眼睛", "歌唱", "惊讶", "呼救"])
	await _open()
	rec = true
	await _wait(0.9)
	pn._act({"kind": "layout", "id": by_name["眼睛"], "ok": true})
	await _wait(0.9)
	pn._act({"kind": "layout", "id": by_name["猎手"], "ok": true})
	await _wait(0.8)
	pn._act({"kind": "cause", "id": by_name["歌唱"], "ok": true})
	await _wait(1.0)
	pn._act({"kind": "timing", "slot": 0, "opt": "next_boss"})
	await _wait(1.0)
	pn._act({"kind": "declare"})
	await _wait(1.9)
	rec = false

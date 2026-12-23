extends Node
## 英文 / 日文版界面截图（docs/276 §10 第三步验收用；§13 日文加商人 / 事件 / 分享卡 / 新手引导）：标题页（选人 / 图鉴干员档案·属性·技能·成长 / 敌人 / Boss / 设置）与局内（HUD / 招募卡 / 升级卡）各截一张。
##   godot --path game --resolution 1280x720 res://tests/l10n_shots.tscn -- --lang=en --shot_dir=<目录>（不带 --balance / --op 等开局参数，否则标题页直接开局换场景）
## --part=title,contract,ccrun,game 只跑其中几段（缺省全跑；ccrun = 合约局内，docs/276 §15）。--part=ccres 只截合约的结算几张（contract 段的一部分）
## 不判对错，只出图；脚本错误由调用方扫输出。--lang=zh 出中文对照。打印 "L10N SHOTS done=<张数>"
const Loc = preload("res://scripts/core/loc.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const Contract = preload("res://scripts/core/contract.gd")
const Character = preload("res://scripts/characters/character.gd")

var dir := "res://../build/l10n_shots"
var tag := "desk"
var parts := ["title", "contract", "ccrun", "game"]
var title: Control
var game: Node
var count := 0


func _ready() -> void:
	for a in Cfg.dev_args():
		if a.begins_with("--shot_dir="):
			dir = a.substr(11)
		if a.begins_with("--shot_tag="):
			tag = a.substr(11)
		if a.begins_with("--part="):
			parts = Array(a.substr(7).split(",", false))
	DirAccess.make_dir_recursive_absolute(dir)
	call_deferred("run")


func frames(k := 8) -> void:
	for i in k:
		await get_tree().process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join("%s_%s_%s.png" % [Loc.lang, tag, name]))
	count += 1
	print("SHOT ", name)


func run() -> void:
	print("L10N lang=", Loc.lang)
	Loc.record_missing = true
	if parts.has("title"):
		await title_part()
	if parts.has("contract"):
		await contract_part()
	elif parts.has("ccres"):
		await contract_part(true)
	if parts.has("ccrun"):
		await contract_run_part()
	if parts.has("game"):
		await game_part()
	# 英文模式下仍是中文的原文（拆段后查不到的片段等）：写进出图目录，tools/l10n 收去补翻
	if Loc.lang != "zh":
		var mf := FileAccess.open(dir.path_join("missing_%s.txt" % tag), FileAccess.WRITE)
		if mf != null:
			for t in Loc.missing.keys():
				mf.store_line(JSON.stringify(t))
	print("L10N MISSING %d" % Loc.missing.size())
	print("L10N SHOTS done=%d" % count)
	get_tree().quit(0)


func _open_title() -> void:
	title = load("res://main.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	title.intro = title.INTRO_LEN
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	title.position = Vector2.ZERO
	title.size = get_viewport().get_visible_rect().size   # 桌面 1280×720 / 手机比例（--touch + 窄窗口）都按实际视口
	await frames(6)


func title_part() -> void:
	await _open_title()
	await shot("01_title")
	# 标题页其余各屏（同 ui_smoke 清单）
	var extra: Array = [
		["01b_difficulty", func(): title.diff_pick = true, func(): title.diff_pick = false],
		["01c_meta_tree", func(): title.meta_ui.open(), func(): title.meta_ui.close()],
		["01d_medals", func(): title.medals_ui.open(), func(): title.medals_ui.close()],
		["01e_guide", func(): title.guide = true, func(): title.guide = false],
		["01f_credits", func(): title._open_credits(), func(): title.credits = false],
	]
	if preload("res://scripts/core/roster.gd").active():
		extra.append(["01g_headhunt", func(): title.hunt_ui.open(), func(): title.hunt_ui.hh.open = false])
	if Cfg.can_boss_trial():
		extra.append(["01h_boss_trial", func(): title.boss_trial.open(), func(): title.boss_trial.close()])
	for e in extra:
		e[1].call()
		await frames(30)
		await shot(e[0])
		e[2].call()
		await frames(4)
	title._open_op_pick(false)
	await frames(30)
	await shot("02_op_pick")
	title.op_pick = false
	await frames(4)
	var gl = title.gallery
	gl.open()
	await frames(10)
	for cid in ["mizuki", "skadi", "kaltsit"]:
		gl._set_tab(0)
		gl.select_id(cid)
		for it in [0, 2, 3]:
			gl.info_tab = it
			gl.row_sel = -1
			await frames(20)
			await shot("03_gallery_%s_%s" % [cid, ["lore", "stats", "skills", "growth"][it]])
	for pair in [[1, "bone"], [1, "reaper"], [2, "mimic"], [3, "izumik"], [3, "bishop"]]:
		gl._set_tab(pair[0])
		gl.select_id(pair[1])
		await frames(20)
		await shot("04_gallery_%s" % pair[1])
	for ti in [4, 5, 6, 7]:   # 道具 / 藏品 / 结局 / 事件：各页第一条
		gl._set_tab(ti)
		gl.sel = mini(1, gl.entries.size() - 1)
		await frames(20)
		await shot("04b_gallery_tab%d" % ti)
	gl.close()
	await frames(4)
	title.settings.open()
	await frames(10)
	await shot("05_settings")
	title.settings.close()
	title.queue_free()
	await frames(3)


## 危机合约（docs/276 §15）：标题入口（未开放 / 已开放）、通道主页（没纪录 / 有纪录）、条目板（没选 / 全选 / 逐条说明）、
## 结算（首个纪录 / 新纪录 / 没破纪录 / 失败，手机另截详情层）、图鉴里合约才出现的强化个体。
## 纪录和结果都是假的，只改内存（带启动参数时 Cfg.save 不落盘）；队长、队员挑本语言名字最长的几个。res_only = 只截结算
func contract_part(res_only := false) -> void:
	var rm: bool = Cfg.reduce_motion
	Cfg.reduce_motion = true   # 各屏直接画定格
	Cfg.diff_best.erase("0")
	Cfg.contract_rec = {}
	await _open_title()
	var ui = title.contract_ui
	if not res_only:
		title.sel = 12
		title.cc_deny = title.t   # 没开放时点一下：底部提示
		await frames(20)
		await shot("c01_title_locked")
		ui.open("hub")
		await frames(6)
		await shot("c02_hub_locked")
		ui.close()
		Cfg.diff_best["0"] = {"wins": 1}
		ui.open("hub")
		await frames(6)
		await shot("c03_hub_empty")
		ui.open("board")
		await frames(6)
		await shot("c04_board_empty")
		ui.close()
	Cfg.diff_best["0"] = {"wins": 1}
	var th: String = Contract.cur_theme()
	var full := {}
	for e in CD.entries(th):
		full[e.id] = e.lv.size()
	var f: Font = load("res://fonts/ui.ttf")
	var ids: Array = Array(Character.list_ids())
	var nw := {}
	for id in ids:
		nw[id] = f.get_string_size(Loc.s(str(Character.load_def(id).get("name", id))), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	ids.sort_custom(func(a, b): return nw[a] > nw[b])
	if not res_only:
		var runs := []
		for i in 5:
			runs.append({"lv": 31 - i * 4, "cid": ids[i], "t": 648.0 + i * 37.0, "date": "12-%02d" % (22 - i)})
		Cfg.contract_rec = {th: {"top": 31, "top_t": 648.0, "top_cid": ids[0], "top_date": "2026-12-22", "last": full, "runs": runs}}
		title._cc_best = 31
		title.cc_deny = -9.0
		await frames(20)
		await shot("c05_title_open")
		ui.open("hub")
		await frames(6)
		await shot("c06_hub_record")
		ui.open("board")
		ui._tot = float(CD.total(th, full))
		await frames(6)
		await shot("c07_board_full")
		ui.pick = {}
		for e in CD.entries(th):
			ui.focus_id = e.id
			ui.pick = {e.id: e.lv.size()}
			await frames(3)
			await shot("c08_entry_%s" % e.id)
	var four := {}   # 每组最多 4 条：中文这时要和收紧之前一模一样
	var n4 := {}
	for e in CD.entries(th):
		n4[e.group] = int(n4.get(e.group, 0)) + 1
		if n4[e.group] <= 4:
			four[e.id] = e.lv.size()
	var some := {}
	for e in CD.entries(th).slice(0, 7):
		some[e.id] = 1
	var longest := _cc_result(th, full, ids, true, 0, -1.0)   # 名字最长的当队长，又拿两枚称号（输出最高 + 击倒 Boss）：手机排行右侧两列最挤
	longest.cid = ids[0]
	longest.stat[ids[1]].erase("boss")
	longest.stat[ids[0]]["boss"] = 1
	for q in [["c09_res_first", _cc_result(th, full, ids, true, 0, -1.0)], ["c10_res_record", _cc_result(th, full, ids, true, 31, 700.0)],
			["c10c_res_long", longest], ["c10d_res_four", _cc_result(th, four, ids, true, 31, 700.0)],
			["c11_res_win", _cc_result(th, some, ids, true, 31, 648.0)], ["c12_res_fail", _cc_result(th, some, ids, false, 31, 648.0)]]:
		if q[0] == "c11_res_win":   # 另外三种称号
			q[1]["share"] = {}
			for id in q[1].stat:
				q[1].stat[id].erase("heal")
				q[1].stat[id].erase("boss")
		ui.open("res", q[1])
		await frames(6)
		await shot(q[0])
		if Cfg.touch_device() and q[0] in ["c10_res_record", "c10d_res_four"]:
			ui._res_detail = true
			await frames(6)
			await shot("c10b_res_detail" if q[0] == "c10_res_record" else "c10e_detail_four")
	ui.close()
	if res_only:
		Cfg.reduce_motion = rm
		title.queue_free()
		await frames(3)
		return
	var gl = title.gallery
	gl.open()
	gl.intro.skip()   # 开场凭证动画不截
	await frames(10)
	for eid in ["slider_adv", "runner_adv", "nest_adv"]:
		gl._set_tab(1)
		gl.select_id(eid)
		await frames(20)
		await shot("c13_gallery_%s" % eid)
	gl.close()
	Cfg.reduce_motion = rm
	title.queue_free()
	await frames(3)


## 一份假结算：6 人、有占比 / 治疗 / 击倒 Boss（称号三枚）
func _cc_result(th: String, pk: Dictionary, ids: Array, won: bool, prev: int, prev_t: float) -> Dictionary:
	var share := {}
	var stat := {}
	for i in 6:
		share[ids[i]] = [31, 22, 17, 14, 9, 7][i]
		stat[ids[i]] = {"kills": 455 - i * 60, "casts": 19 + i * 5, "best": 2210 - i * 200}
	stat[ids[4]]["heal"] = 1840
	stat[ids[1]]["boss"] = 1
	return {"won": won, "lv": CD.total(th, pk), "pick": pk, "cid": ids[1], "t": 648.0 if won else 492.0, "prev": prev, "prev_t": prev_t, "hp": 0.41 if won else 0.0,
		"squad": ids.slice(0, 6), "date": "2026/12/22 22:41", "share": share, "stat": stat}


## 合约局内的文字：最终 Boss 在场时的「限时击破」倒计时（条目已下板，代码还在）+ 场上的进阶杂兵；结算页的超时判负、被进阶杂兵击倒。只改内存，不走局终流程（不写纪录）
func contract_run_part() -> void:
	const Bal = preload("res://scripts/core/balance.gd")
	const RS = preload("res://scripts/run/run_stats.gd")
	const D = preload("res://scripts/data.gd")
	var g = load("res://game.tscn").instantiate()
	add_child(g)
	g.headless_batch = false
	await frames(30)
	g.intro_screen.release_transport()   # 不等开场运输机；不走 end_opening()：那里会接新手引导
	g.state = g.S.PLAY
	await frames(4)   # 走几帧把运输机那一帧的画面换掉再停
	g.set_process(false)
	g.t = 900.0
	Bal.run_over({"contract/final_limit": 180.0})
	g.enemies.clear()
	var ids: Array = D.ENEMIES.keys().filter(func(k): return str(k).ends_with("_adv"))
	for i in ids.size():
		g.enemies.append(g.spawner.new_enemy(ids[i], g.ppos + Vector2.from_angle(TAU * i / ids.size()) * 170.0))
	var b: Dictionary = g.spawner.new_enemy("izumik", g.ppos + Vector2(0, -210))
	g.enemies.append(b)
	g.bosses = [b]
	g.boss = b
	g.final_boss = b
	g.final_t0 = g.t - 1.0
	await _cards(g, 20)
	await shot("c14_run_limit")
	g.set_process(true)   # 结算页入场动画靠 _process 推进（同 game_part）
	var killers := {"limit": {"type": "", "env": "limit", "name": "限时击破", "cause": "最终 Boss 登场后 3:00 内未击破"}}
	for id in ["reaper_adv", "tracer_adv"]:
		killers[id] = RS.killer_info({"key": "e:" + id})
	g.state = g.S.DEAD
	await _cards(g, 3)   # 换状态的那一帧 state_age 会清零，先过几帧再往后拨
	for k in killers:
		var raw: Dictionary = RS.fake_raw()
		raw.result = "dead"
		raw.killer = killers[k]
		g.state_age = g.DEATH_T + 0.1   # 倒下过渡（「探索终止」）放完才画结算
		g.settlement.set_model(RS.model(raw))
		await _cards(g, 6)
		g.settlement.skip()
		await _cards(g, 12)
		await shot("c15_dead_%s" % k)
	g.queue_free()
	await frames(2)
	Bal.run_over({})


func game_part() -> void:
	game = load("res://game.tscn").instantiate()
	add_child(game)
	await frames(30)
	var g = game
	g.headless_batch = false
	await frames(30)
	await shot("06_hud")
	# 新手引导（docs/219）：演示图鉴第一页 + 一张提示卡（11-15 日文验收补）
	g.onboard.open_viewer()
	await frames(20)
	await shot("06b_onboard_viewer")
	g.onboard.view_i = mini(3, g.onboard.all_ids().size() - 1)
	await frames(20)
	await shot("06c_onboard_viewer_p4")
	g.onboard._view_close()
	await frames(4)
	g.set_process(false)
	var pg = g.progression
	var opts: Array = []
	for c in pg.recruit_cards():
		if ["wisadel", "suzuran", "kaltsit", "logos", "exusiai"].has(str(c.id)) and opts.size() < 3:
			opts.append(c)
	g.panel_ui.show_choices("招募干员", opts, "level")
	g.panel_ui.motion.skip()
	await _cards(g, 40)
	await shot("07_recruit_cards")
	g.panel.visible = false
	g.state = g.S.PLAY
	for i in 3:
		pg.open_levelup()
		g.panel_ui.motion.skip()
		await _cards(g, 40)
		await shot("08_levelup_%d" % i)
		g.panel.visible = false
		g.state = g.S.PLAY
	pg.open_relic_choice()
	g.panel_ui.motion.skip()
	await _cards(g, 40)
	await shot("08b_relic_choice")
	g.panel.visible = false
	g.state = g.S.PLAY
	# 商人货架（同 shop_layout_shots）与不期而遇事件（同 safe_screens_shots）
	g.set_process(true)
	g.pending_levelups = 0
	g.pending_chests = 0
	g.ingots = 40
	g.merchant = {"pos": g.ppos, "life": 60.0, "near": false, "purchases": 0}
	g.merchant_idx = 1
	g.endg.open("madness")   # 事件先截：商人关掉后货架底栏按钮会残留到下一个面板（测试里连开两个面板才有）
	await _cards(g, 60)
	await shot("08d_event")
	g.panel.visible = false
	g.state = g.S.PLAY
	g.set_process(false)
	g.state = g.S.STATS
	await _cards(g, 20)
	await shot("09_stats")
	g.state = g.S.PAUSE
	await _cards(g, 20)
	await shot("10_pause")
	# 局内指南（暂停菜单打开的完整版；11-12 指南页改版后逐页截，按正文栏高度自动拆页）
	g.intro_screen.open(g.S.PAUSE)
	g.set_process(true)   # 指南正文的淡入靠 _process（停住时正文是空的）
	for vi in g.intro_screen.view_count():
		g.intro_page = vi
		await _cards(g, 40)
		await shot("10b_guide_%02d" % vi)
	g.set_process(false)
	g.state = g.S.PAUSE   # 不走 close()：那里会写存档
	g.state = g.S.PLAY
	const RS = preload("res://scripts/run/run_stats.gd")
	var fake = RS.model(RS.fake_raw())
	g.set_process(true)   # 结算 / 作战记录的入场动画靠 _process 推进（ui_smoke 同样开着）
	g.state = g.S.WIN; g.state_age = 3.0; g.settlement.set_model(fake)
	await _cards(g, 40)
	await shot("11_settlement_win")
	g.settlement._open_share(false)   # 战绩分享卡（结算自动弹出的那张）
	await _cards(g, 50)
	await shot("11b_share_card")
	g.settlement._close_share()
	await _cards(g, 4)
	g.run_stats.show_model(fake)
	await _cards(g, 30)
	await shot("12_run_stats")
	g.run_stats.close()
	g.state = g.S.DEAD; g.state_age = 3.0; g.settlement.set_model(fake)
	await _cards(g, 40)
	await shot("13_settlement_dead")
	g.state = g.S.PLAY
	# 商人货架放最后截：商人界面关掉后货架层会留在后面几张图上（只在测试里连开面板时出现）
	g.set_process(true)
	g.pending_levelups = 0
	g.pending_chests = 0
	g.ingots = 40
	g.merchant = {"pos": g.ppos, "life": 60.0, "near": false, "purchases": 0}
	g.merchant_idx = 1
	g.shop_sys.open()
	await _cards(g, 50)
	await shot("14_shop")
	g.queue_free()
	await frames(2)


## 停住对局时卡片动效与重画要手推（同 build_cards_capture）
func _cards(g, k: int) -> void:
	for i in k:
		for c in g.panel_box.get_children():
			c.queue_redraw()
		g.panel_fg.queue_redraw()
		g.hud.queue_redraw()
		g.panel_ui.animate_cards(1.0 / 60.0)
		await get_tree().process_frame

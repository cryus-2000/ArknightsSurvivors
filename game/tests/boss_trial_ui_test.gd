extends Node
## Uses the actual menu request and scene change; leaves progress untouched.
const Menu = preload("res://scripts/screens/boss_trial_menu.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Boss trial UI: " + message)

func _ready() -> void:
	call_deferred("run")

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not Cfg.dev_args().has("--capture-ui"):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../build/" + name + ".png")

## 选中的那一项有没有写全（同 boss_trial_menu._fit_pick 算的宽）
func fits(p: OptionButton) -> bool:
	var ar: Texture2D = p.get_theme_icon("arrow")
	var room: float = p.size.x - 26.0 - ((ar.get_width() + p.get_theme_constant("h_separation")) if ar != null else 0)
	return p.get_theme_font("font").get_string_size(p.tr(p.get_item_text(p.selected)), HORIZONTAL_ALIGNMENT_LEFT, -1, p.get_theme_font_size("font_size")).x <= room + 1.0

## 菜单只建一次，换语言以后再打开（docs/276 §16.7）：中文建的菜单换成外文，每个 Boss 名都写全；换回中文，缩过的字号和窄体都撤掉，说明是中文
func languages(menu) -> void:
	var note: String = menu.note.text
	menu.size = Vector2(800, 450)
	var shrunk := false
	for lang in ["en", "ja", "ko"]:
		Cfg.Loc.setup(lang)
		menu.open()
		await get_tree().process_frame
		check(menu.note.text != note, lang + ": note follows the language")
		for i in menu.boss_pick.item_count:
			menu.boss_pick.select(i)
			menu.boss_pick.item_selected.emit(i)
			check(fits(menu.boss_pick), "%s: boss name %d not cut (%s)" % [lang, i, menu.boss_pick.tr(menu.boss_pick.get_item_text(i))])
			shrunk = shrunk or menu.boss_pick.has_theme_font_size_override("font_size")
	check(shrunk, "small window: some foreign name needs a smaller size")
	Cfg.Loc.setup("zh")
	menu.open()
	await get_tree().process_frame
	check(menu.note.text == note, "note is Chinese again")
	for p in [menu.boss_pick, menu.op_pick, menu.growth_pick, menu.phase_pick]:
		check(not p.has_theme_font_size_override("font_size") and not p.has_theme_font_override("font"), "Chinese rows back to the normal size")

func run() -> void:
	if Cfg.dev_args().has("--ishar-human"):
		# 人形演练按「中立阶段」验：关掉 10-28 的人形可受伤（boss/ishar_p1_hit，同 friendly_target_regression），可受伤路径在 ishar_combo_test
		var Bal = preload("res://scripts/core/balance.gd")
		Bal.v("boss/ishar_p1_hit", 1.0)
		Bal._data["boss"]["ishar_p1_hit"] = 0
	var menu := Menu.new()
	add_child(menu)
	menu.open()
	for dims in [Vector2(1113, 626), Vector2(800, 450), Vector2(480, 320)]:
		menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
		menu.size = dims
		await get_tree().process_frame
		await get_tree().process_frame
		check(menu.panel.size.x <= dims.x - 32.0, "panel width fits " + str(dims))
		check(menu.scroll.size.x <= dims.x and menu.scroll.size.y <= dims.y, "scroll viewport fits " + str(dims))
		check(menu.action_buttons.size() == 2, "start and return always available")
		for button in menu.action_buttons:
			menu.scroll.ensure_control_visible(button)
			await get_tree().process_frame
			var hit: Rect2 = menu.scroll.get_global_rect().intersection(button.get_global_rect())
			check(hit.size.y >= button.size.y - 1.0, "action button reachable " + str(dims))
		if dims == Vector2(1113, 626):
			await capture("ea_boss_menu_touch")
		elif dims == Vector2(480, 320):
			await capture("ea_boss_menu_small")
	await languages(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.boss_pick.select(menu.boss_groups.find(["ishar"]))
	var initial_phase := 1 if Cfg.dev_args().has("--ishar-human") else 2
	var operator_id := "suzuran" if initial_phase == 1 else "wisadel"
	menu.op_pick.select(menu.op_ids.find(operator_id))
	menu.phase_pick.select(initial_phase - 1)
	menu.growth_pick.select(0 if initial_phase == 1 else 2)
	menu.safe_pick.button_pressed = true
	Cfg.play_speed = 1.0
	# Keep only this test harness alive while the real menu replaces current_scene.
	get_tree().current_scene = null
	menu._start()
	await get_tree().scene_changed
	var g = get_tree().current_scene
	check(g != null and g.trial.active, "menu enters actual trial scene")
	check(Cfg.boss_trial_request.is_empty(), "request consumed exactly once")
	check(g.ch.id == operator_id and g.ch.elite == (0 if initial_phase == 1 else 2), "requested operator and growth")
	check(g.bosses.size() == 1 and g.final_boss.type == "ishar" and g.final_boss.phase == initial_phase, "requested Boss and phase")
	check(is_zero_approx(g.t - g.trial.started_at), "trial clock starts at zero")
	if initial_phase == 1:
		check(g.final_boss.friendly and g.enemies.size() >= 4, "neutral practice starts with real sea monsters")
		check(g.hud_view.bars.hostile_boss_bars().is_empty(), "neutral practice has no hostile pointer")
	menu.queue_free()
	if DisplayServer.get_name() != "headless" and Cfg.dev_args().has("--capture-ui"):
		var waited := 0
		while g.t - g.trial.started_at < 3.0 and waited < 60:
			await get_tree().create_timer(0.2).timeout
			waited += 1
		check(not g.final_boss.dead, "Boss alive for actual battle preview")
		# Capture between genuine hit flashes so the transformed body is visible.
		for frame in 120:
			if g.final_boss.flash <= 0.0:
				break
			await get_tree().process_frame
		g.set_process(false)
		g.queue_redraw()
		await capture("ea_boss_trial_ishar_human" if initial_phase == 1 else "ea_boss_trial_wisadel_ishar")
	g.set_process(false)
	g.queue_free()
	await get_tree().process_frame
	Sfx.set_process(false)
	await get_tree().create_timer(0.25, true, false, true).timeout
	for player in Sfx.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
			player.queue_free()
	await get_tree().create_timer(0.2, true, false, true).timeout
	print("Boss trial UI regression: %d failures" % failures)
	get_tree().quit(1 if failures else 0)

extends Node
var g
var frames := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
func _process(_dt: float) -> void:
	frames += 1
	if frames != 5:
		return
	set_process(false)
	g.set_process(false)
	var op = g.squad.get_op("wisadel")
	var OB = load("res://scripts/characters/blocks/ob_hw.gd")   # 维什戴尔已迁成数据干员（docs/61 §21）：落地 / 爆炸画面在积木段 h4_impact_fx / h4_burst_fx
	check(op != null, "Wisadel initialized")
	check(g.tex.get("fx_wisadel_cannon") != null, "cannon artwork loaded")
	if op != null:
		for variant in 4:
			g.fx.clear()
			if variant < 2:
				load("res://scripts/characters/blocks/seg_wisadel.gd").h4_impact_fx(op, g.ppos + Vector2(150, 0), 80.0, variant == 0)
			else:
				load("res://scripts/characters/blocks/seg_wisadel.gd").h4_burst_fx(op, g.ppos + Vector2(150, 0), 110.0, variant == 2)
			var sprites: Array = g.fx.filter(func(f): return f.get("name", "") in ["fx_wisadel_cannon", "fx_wd_cannon_nr"])   # fx_wd_cannon_nr：fx/wd_ring = 0 的去蓝紫环帧条（docs/220 §5）
			check(sprites.size() == 1, "basic/skill cannon uses one animation: %d" % variant)
			if not sprites.is_empty():
				check(sprites[0].scale <= 3.2, "cannon respects shared visual size cap")
			if variant == 3 and OS.get_cmdline_user_args().has("--capture-fx"):
				for fr in 4:
					for f in sprites:
						f.life = f.max * (1.0 - (fr + 0.1) / 4.0)
					g.queue_redraw()
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("../build/wisadel_cannon_%d.png" % fr)
		# Missing art keeps the legacy fallback alive rather than dropping impact FX.
		var saved = g.tex["fx_wisadel_cannon"]
		var saved_nr = g.tex.get("fx_wd_cannon_nr")
		g.tex["fx_wisadel_cannon"] = null
		g.tex["fx_wd_cannon_nr"] = null
		g.fx.clear()
		load("res://scripts/characters/blocks/seg_wisadel.gd").h4_burst_fx(op, g.ppos, 100.0)
		check(not op.pfx.is_empty(), "missing texture procedural fallback")
		g.tex["fx_wisadel_cannon"] = saved
		g.tex["fx_wd_cannon_nr"] = saved_nr
		check_density_target(op, OB)
	print("WISADEL CANNON failures=", failures)
	op = null
	g.queue_free()
	g = null
	Sfx.set_process(false)
	await get_tree().create_timer(0.25, true, false, true).timeout
	for player in Sfx.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
			player.queue_free()
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit(0 if failures == 0 else 1)


func check_density_target(op, blocks) -> void:
	g.enemies.clear()
	g.bosses.clear()
	g.frame_n += 1
	op.pos = g.ppos
	var first: Dictionary = g.spawner.spawn_enemy("bone", g.ppos + Vector2(-100, 0))
	var spec := {"aoe": 35.0, "slack": 5.0}
	g.enemies_sys.build_grid()
	check(is_same(load("res://scripts/characters/blocks/seg_wisadel.gd")._h4_wd_target(op, spec, 200.0), first), "single cannon target")
	var second: Dictionary = g.spawner.spawn_enemy("bone", g.ppos + Vector2(103, 0))
	g.spawner.spawn_enemy("bone", g.ppos + Vector2(118, 0))
	g.enemies_sys.build_grid()
	check(is_same(load("res://scripts/characters/blocks/seg_wisadel.gd")._h4_wd_target(op, spec, 200.0), second), "denser cannon target inside distance slack")
	spec.slack = 2.0
	check(is_same(load("res://scripts/characters/blocks/seg_wisadel.gd")._h4_wd_target(op, spec, 200.0), first), "denser cannon target outside slack is ignored")

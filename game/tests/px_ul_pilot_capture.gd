extends Node
const Bal = preload("res://scripts/core/balance.gd")
## Test-only visual demonstration. Normal game process, animation and time dilation.
## No player save writes: the launcher always supplies user arguments.

func _ready() -> void:
	print("PX_UL_CAPTURE_READY ms=", Time.get_ticks_msec())
	var who := "mizuki"
	var output := ""
	var sanity := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-op="): who = arg.get_slice("=", 1)
		if arg.begins_with("--capture-out="): output = arg.trim_prefix("--capture-out=")
		if arg == "--capture-sanity": sanity = true
	assert(who in ["mizuki", "eyjafjalla"] and output != "")
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	var manifest := {"operator": who, "fps": 30, "stages": [], "frames": 0}
	var frame_index := 0
	for stage in ["attack", "s1", "s2", "s3", "ult", "tm"]:
		var normal_count := 1 if sanity else 2
		for repetition in normal_count + 1:
			var core_only: bool = repetition == normal_count
			print("PX_UL_STAGE_START op=", who, " stage=", stage, " repeat=", repetition + 1, " core_only=", core_only, " ms=", Time.get_ticks_msec())
			Bal.sec("fx")["px_deco_k"] = 0.0 if core_only else 1.0
			Bal.clear_cache()
			var g = load("res://game.tscn").instantiate()
			add_child(g)
			g.set_process(false)
			await get_tree().process_frame
			if not sanity:
				while Time.get_ticks_msec() < 7000:
					await get_tree().process_frame
				get_window().content_scale_factor = 1.0
				get_window().size = Vector2i(1920, 1080)
				for warm in 30: await get_tree().process_frame
			g.mode = g.Mode.PLAY
			g.state = g.S.PLAY
			g.sandbox = true
			g.headless_batch = sanity
			g.t = 60.0
			g.invuln = 999.0
			g.xp_need = 1000000000.0
			g.bot = null
			g.panel.hide()
			var o = g.squad.get_op(who)
			assert(o != null)
			if stage != "attack":
				g.mode = g.Mode.BALANCE  # Fixture growth chooses the configured bot route instead of opening a choice panel.
				var guard := 0
				while not o.next_node().is_empty() and guard < 12:
					o.advance("")
					guard += 1
			g.mode = g.Mode.PLAY
			g.show_queue.clear()
			g.progression.branch_queue.clear()
			g.state = g.S.PLAY
			g.panel.hide()
			g.fx.clear()
			o.pfx.clear()
			g.banner_t = 0.0
			if stage == "tm":
				var ld = g.squad.add("saria", false)
				assert(ld != null and g.squad.swap_leader(ld))
				ld.no_attack = true
				ld.sp = [-100000.0, -100000.0, -100000.0]
			var center: Vector2 = g.ppos
			for e in g.enemies: e.dead = true
			g.enemies.clear()
			var targets := []
			for k in 4:
				var at: Vector2 = center + Vector2(90.0 + k * 22.0, -24.0 + (k % 3) * 24.0)
				var e: Dictionary = g.spawner.spawn_enemy("stone", at)
				e.hp = 100000000.0
				e.maxhp = e.hp
				e.spd = 0.0
				targets.append({"e": e, "pos": at})
			g.enemies_sys.build_grid()
			o.sp = [-100000.0, -100000.0, -100000.0]
			o.cancel_skill_action()
			o.cd = 10000.0
			var seconds := 14.0 if stage == "ult" else 7.0
			var nframes := 90 if sanity else int(seconds * 30.0)
			var skill_index := (0 if repetition == 0 else 2) if stage == "tm" else (int(stage.substr(1)) - 1 if stage.begins_with("s") else -1)
			var entry := {"stage": stage, "repeat": repetition + 1, "frame": frame_index, "seconds": frame_index / 30.0, "triggered": false}
			entry["deco_k"] = float(Bal.v("fx/px_deco_k", 1.0))
			assert(entry.deco_k == (0.0 if core_only else 1.0))
			entry["skill_index"] = skill_index
			var layer := CanvasLayer.new()
			layer.layer = 100
			var label := Label.new()
			label.text = "%s  %s  %s" % [who, stage.to_upper(), "CORE ONLY  deco=0" if core_only else "%d/%d  deco=1" % [repetition + 1, normal_count]]
			label.position = Vector2(32, 150)
			label.add_theme_font_size_override("font_size", 26)
			layer.add_child(label)
			add_child(layer)
			for f in nframes:
				g.hp = g.max_hp
				g.ppos = center
				o.sp = [-100000.0, -100000.0, -100000.0]
				for item in targets:
					item.e.pos = item.pos
					item.e.kb = Vector2.ZERO
				g.enemies_sys.build_grid()
				if f > 15 and stage == "attack":
					o.cd = 10000.0  # One ordinary attack per repeat; use its normal release timing.
				if f >= 15 and skill_index >= 0 and not entry.triggered:
					o.sp[skill_index] = o.sp_need(skill_index)
				if f == 15:
					if stage == "ult":
						g.ult.energy = g.ult.FULL
						g.ult.cells = 0
						assert(g.ult.press_q())
						g.ult.aim = targets[1].pos
						g.ult.aim_dir = Vector2.RIGHT
						g.ult.release_q()
						g.ult.confirm_aim()
					else:
						if skill_index < 0: o.cd = 0.0
				var prior_fire: float = o.fire_t
				g._process(1.0 / 30.0)
				if f >= 15:
					if stage == "ult":
						entry.triggered = entry.triggered or g.ult.phase == "cast"
					elif skill_index >= 0:
						entry.triggered = entry.triggered or o.skill_on(skill_index)
						entry.triggered = entry.triggered or (prior_fire >= 0.0 and o.fire_t < 0.0 and o.act_kind == "skill")
						if entry.triggered: o.cd = 0.0 if o.cd > 100.0 else o.cd
					else:
						entry.triggered = entry.triggered or (prior_fire >= 0.0 and o.fire_t < 0.0 and o.act_kind == "attack")
				await get_tree().process_frame
				if not sanity:
					await RenderingServer.frame_post_draw
					var im := get_viewport().get_texture().get_image()
					assert(not im.is_empty())
					assert(im.save_png(output.path_join("rec_%05d.png" % frame_index)) == OK)
				frame_index += 1
			entry["frames"] = nframes
			if not entry.triggered:
				push_error("No release observed: %s repeat %d" % [stage, repetition + 1])
				get_tree().quit(1)
				return
			manifest.stages.append(entry)
			print("PX_UL_STAGE_DONE op=", who, " stage=", stage, " repeat=", repetition + 1, " triggered=", entry.triggered, " ms=", Time.get_ticks_msec())
			layer.queue_free()
			for e in g.enemies:
				for key in ["partner", "owner", "spawned_after", "core"]: e.erase(key)
			g.world._gc_sink = null
			var hud = g.hud_view
			for section in [hud.bars, hud.relics, hud.squad, hud.banners]: section.h = null
			g.queue_free()
			await get_tree().process_frame
			hud._layers.clear()
			await get_tree().process_frame
	manifest.frames = frame_index
	var file := FileAccess.open(output.path_join("showcase.json"), FileAccess.WRITE)
	assert(file != null)
	file.store_string(JSON.stringify(manifest, "\t"))
	file.close()
	if sanity:
		print("PX_UL_SANITY_OK stages=", manifest.stages.size())
		get_tree().quit(0)
		return
	Sfx.set_process(false)
	for player in Sfx.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	await get_tree().process_frame
	print("PX_UL_SHOWCASE_OK frames=", frame_index)
	get_tree().quit(0)

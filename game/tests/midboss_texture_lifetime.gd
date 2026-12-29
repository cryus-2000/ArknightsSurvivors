extends RefCounted

const Run = preload("res://scripts/game.gd")

static func run(check: Callable) -> void:
	var g = Run.new()
	g.lazy_white = true
	g._evict_on = true
	for cfg in [["path", "e_syboy", "e_syboy_slam"], ["carmen", "e_udga", "e_udga_lob"], ["bishop", "e_syevil", "e_syevil_cast"], ["archon", "e_symon", "e_symon_slam"], ["immortal", "e_symonb", "e_symonb_feign"]]:
		var kind: String = cfg[0]
		var body: String = cfg[1]
		var special: String = cfg[2]
		check.call(not g._white_names(body).has(special), kind + " does not prewarm special whites")
		if kind == "carmen":
			check.call(not g._white_names(body).has("e_udgb_death"), "carmen leaves iberia death texture alone")
		g.ensure_white(body)
		g._load_enemy_tex(body)
		g.world._lazy_tex(special)
		g.boss_intro.prewarm(kind)
		var portrait: String = body + "@1x_portrait"
		var image_ref: WeakRef = weakref(g.tex[portrait])
		var special_ref: WeakRef = weakref(g.tex[special])
		g.world._ol_cache[special + "#4"] = GradientTexture1D.new()
		g.t += 100.0
		g.spawner._pre_group = [kind]
		g.spawner._pre_idx = 1
		g.spawner.boss_idx = 0
		g._white_release(5.0, true)
		check.call(g.tex.has(portrait) and g.tex.has(special) and g.tex.get(body) != null, kind + " prefetch retained under pressure")
		g.spawner.boss_idx = 1
		g.boss_intro.cur = {"bosses": [{"tex": body}]}
		g._white_release(5.0, true)
		check.call(g.tex.has(portrait), kind + " intro retains portrait")
		g.boss_intro.cur = {}
		g.fx = [{"name": body + "_death", "life": 1.0}]
		g._white_release(5.0, true)
		check.call(g.tex.get(body + "_death") != null, kind + " death animation retained")
		g.fx.clear()
		g._white_release(5.0)
		check.call(g.tex_deferred.has(body) and not g.tex.has(body), kind + " retires body")
		check.call(not g.tex.has(special) and not g.tex.has(special + "_white") and not g.world._ol_cache.has(special + "#4"), kind + " retires special and derivatives")
		check.call(not g.tex.has(portrait) and image_ref.get_ref() == null and special_ref.get_ref() == null, kind + " retired objects freed")
		g.tex_deferred["e_udgb"] = true
		g.ensure_enemy_tex(body)
		check.call(g.tex_deferred.has("e_udgb"), "respawn leaves the other saint deferred")
		g.ensure_white(body)
		g.boss_intro.prewarm(kind)
		check.call(g.tex.get(body) != null and g.world._lazy_tex(special) != null and g.tex.get(portrait) != null, kind + " reloads all three on next appearance")
	# 变形态的 Boss：旧形态放掉时，名字更长的新形态正在场上，不能一起放（12-29：伊莎玛拉变身后倒下那一帧取不到倒地帧条，正式包会退出）
	for cfg in [["ishar", "e_skad", "e_skad_t"], ["knight", "e_donq", "e_donq_ride"]]:
		var old: String = cfg[1]
		var now: String = cfg[2]
		for n in [old, now]:
			g.ensure_white(n)
			g._load_enemy_tex(n)
			for v in g.world.BossPose.strips(n):
				g.world._lazy_tex(v)
		g.world._ol_cache[now + "#4"] = GradientTexture1D.new()
		var mine: Array = g.tex.keys().filter(func(k): return str(k) == now or str(k).begins_with(now + "_"))
		check.call(g.tex.get(now + "_death") != null, cfg[0] + " second form has a death strip")
		for pressure in [false, true]:
			g.t += 100.0
			g.enemies = [{"tex": now}]
			for i in (1 if pressure else 12):   # 平时每轮只放一种，多走几轮
				g._white_release(5.0, pressure)
			check.call(mine.all(func(k): return g.tex.has(k)) and g.world._ol_cache.has(now + "#4"), "%s second form keeps its strips while on stage (pressure=%s): lost %s" % [cfg[0], pressure, mine.filter(func(k): return not g.tex.has(k))])
			check.call(not g.tex.has(old), cfg[0] + " first form is still released")
		g.enemies = []
		g.t += 100.0
		g._white_release(5.0, true)
		check.call(not g.tex.has(now) and not g.tex.has(now + "_death"), cfg[0] + " second form is released once gone")
	# 骑马的骑士：出场按徒步那套判「没有倒下的帧条」，上马以后要补上，不然当场碎掉，画好的倒地动作从来不播（12-29）
	var rider := {"tex": "e_donq_ride", "tex_death": false}
	load("res://scripts/enemies/bosses/knight_boss.gd").new(g)._ride_death(rider)
	check.call(rider.tex_death, "mounted knight plays its own fall")
	g.free()

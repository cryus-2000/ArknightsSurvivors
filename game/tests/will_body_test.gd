extends Node
## 萨米的意志：银凇被砸碎、塌树处伸出冰藤以后，本体要照样画（12-23）。
## 原来 world.draw_enemy 用 e.has("ice_root") 认那截冰藤来跳过；意志自己身上也有这个字段（指着冰藤），于是第一棵银凇一碎，本体整只就再也不画了。
## 这里照正式路径砸碎一棵树，真的走一遍绘制，用 --prof 那套计数看 draw_enemy 有没有画：本体要画，冰藤不画（它由 will.gd draw 画）。
##   godot --headless --path game res://tests/will_body_test.tscn -- --theme=sami
## 再查叹息：等前一招的时候护盾不倒数，叹息落得下来（12-23 测试台：错开时刻以后四成落不下来）。
## 通过时打印 "WILL BODY failures=0"。
var g
var fails := 0


func _ready() -> void:
	Cfg.character_id = "mizuki"
	AudioServer.set_bus_mute(0, true)
	g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.set_process(false)
	g.state = g.S.PLAY
	g.mode = g.Mode.PLAY
	g.panel.hide()
	g.t = 100.0
	var e: Dictionary = g.spawner.new_enemy("will", Vector2.ZERO)
	e.invuln = false
	e.age = 20.0
	g.enemies.append(e)
	g.bosses = [e]
	g.boss = e
	g.final_boss = e
	var h = g.bai.boss("will")
	h.step(e, 1.0 / 30.0, Vector2.DOWN, 200.0, false, null)
	_ck(await _drawn(e), "登场以后本体在画")
	var tree: Dictionary = e.trees[0]
	g.ppos = tree.pos + Vector2(0, 80)
	h._tree_hit(e, tree)
	var o = e.get("ice_root")
	_ck(o is Dictionary and g.enemies.has(o), "银凇砸碎，伸出冰藤")
	_ck(await _drawn(e), "伸出冰藤以后本体还在画")
	if o is Dictionary:
		_ck(not await _drawn(o), "冰藤不走小怪画法")
		o.dead = true
	_ck(await _drawn(e), "冰藤收回以后本体还在画")
	for wait in [0.0, 0.5, 1.5, 3.0]:
		_sigh(h, wait, 2.0)
		_sigh(h, wait, 11.0)   # 这一幕只差 2 秒就满最短时长
	print("WILL BODY failures=%d" % fails)
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if fails > 0 else 0)


## 最后 3% 升起护盾（3 秒）那一刻，手上那一招还要 wait 秒才打完：叹息等它打完再起手，2.5 秒后落下来之前本体不能倒；落完以后护盾照样到时就碎
func _sigh(h, wait: float, act_t: float) -> void:
	var e: Dictionary = g.spawner.new_enemy("will", Vector2.ZERO)
	e.invuln = false
	e.age = 20.0
	e["gates"] = []
	e["gates_passed"] = 3
	e["press_act"] = 3
	e["fell"] = true
	e["call_t"] = 1e9
	e["last_done"] = false
	e["act_min"] = 13.0
	e["act_t"] = act_t
	e.hp = e.maxhp * 0.03
	e["gate_hold"] = true
	e["hold_t"] = 0.0
	e["strike_end"] = g.t + wait
	g.enemies.append(e)
	var t0: float = g.t
	var dt := 1.0 / 30.0
	while not e.dead and g.t - t0 < 12.0:
		g.t += dt
		g.combat.gate_update(e, dt)
		if not e.dead:
			h.step(e, dt, Vector2.DOWN, 200.0, false, null)
	var st: float = float(e.get("sigh_t", -1.0))
	var at: float = st - t0
	var last: float = g.t - st
	_ck(st > 0.0 and at >= wait and at <= wait + 0.6, "前一招还要 %.1f 秒：叹息第 %.2f 秒起手" % [wait, at])
	_ck(e.dead and last > 2.55 and last <= 3.1, "前一招还要 %.1f 秒：叹息起手 %.2f 秒后本体倒下，要在落下（2.5 秒）以后" % [wait, last])


func _ck(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


## 在一张临时画布的 draw 里画这一只，看它走没走到画本体那一步
func _drawn(who: Dictionary) -> bool:
	var cv := Node2D.new()
	var n := [-1]
	cv.draw.connect(func() -> void:
		var was = g.wcv
		g.wcv = cv
		g.prof_on = true
		g.prof.clear()
		g.world.draw_enemy(who)
		n[0] = int(g.prof.get("edn_full", 0))
		g.prof_on = false
		g.wcv = was)
	add_child(cv)
	for i in 5:
		if n[0] >= 0:
			break
		await get_tree().process_frame
	cv.queue_free()
	_ck(n[0] >= 0, "画布画到了")
	return n[0] > 0

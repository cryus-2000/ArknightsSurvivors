extends Node
## 萨米的意志：银凇被砸碎、塌树处伸出冰根以后，本体要照样画（12-23）。
## 原来 world.draw_enemy 用 e.has("ice_root") 认那截冰根来跳过；意志自己身上也有这个字段（指着冰根），于是第一棵银凇一碎，本体整只就再也不画了。
## 这里照正式路径砸碎一棵树，真的走一遍绘制，用 --prof 那套计数看 draw_enemy 有没有画：本体要画，冰根不画（它由 will.gd draw 画）。
##   godot --headless --path game res://tests/will_body_test.tscn -- --theme=sami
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
	_ck(o is Dictionary and g.enemies.has(o), "银凇砸碎，伸出冰根")
	_ck(await _drawn(e), "伸出冰根以后本体还在画")
	if o is Dictionary:
		_ck(not await _drawn(o), "冰根不走小怪画法")
		o.dead = true
	_ck(await _drawn(e), "冰根收回以后本体还在画")
	print("WILL BODY failures=%d" % fails)
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if fails > 0 else 0)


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

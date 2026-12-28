extends Node
## 精英化演出和图鉴里那一小局实机演示（run/demo.gd），两个主题各跑一遍：
##   godot --headless --path game res://tests/promo_demo_test.tscn -- --regression --theme=sami
## 12-29：演示刷的怪写死成水月的 bone，萨米没有这种怪；编辑器里只报错，打包版整个游戏直接退出（docs/50 §54.16）。
## 普通跑局（--balance）不开这段演出，所以单独查。全部通过时打印 "PROMO DEMO checks=N failures=0"。
const D = preload("res://scripts/data.gd")
const OPS := ["mizuki", "wisadel", "skadi", "logos", "saria"]   # 近战 / 远程 / 重装各有

var checks := 0
var failures := 0


func ok(v: bool, what: String) -> void:
	checks += 1
	if not v:
		failures += 1
		printerr("FAIL: PROMO DEMO ", what)


func _ready() -> void:
	var ops: Array = OPS
	for a in Cfg.dev_args():
		if a.begins_with("--ops="):   # 手动把全部干员过一遍：--ops=mizuki,wisadel,…
			ops = Array(a.substr(6).split(","))
	for op in ops:
		for el in [1, 2]:
			var g = load("res://game.tscn").instantiate()
			g.demo_op = op
			g.demo_elite = el
			g.demo_sys.demo_skill = el
			add_child(g)
			await get_tree().process_frame
			g.set_process(false)
			for i in 90:
				g._update(1.0 / 60.0)
			ok(g.enemies.size() > 0, "%s 精英 %d：演示里有怪" % [op, el])
			ok(g.enemies.all(func(e): return e.type == "chest" or D.ENEMIES.has(e.type)), "%s 精英 %d：怪都是本主题的" % [op, el])
			g.queue_free()
			await get_tree().process_frame
	# 名字写错或来自别的主题：换成本主题最普通的那种，不能让打包版退出
	var g2 = load("res://game.tscn").instantiate()
	g2.demo_op = "mizuki"
	add_child(g2)
	await get_tree().process_frame
	g2.set_process(false)
	var e: Dictionary = g2.spawner.spawn_enemy("no_such_enemy", g2.ppos + Vector2(200, 0))
	ok(str(e.get("type", "")) == str(D.CAP_FALLBACK.early), "没有的怪名换成保底怪")
	print("PROMO DEMO checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

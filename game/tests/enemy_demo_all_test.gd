extends Node
## 图鉴里每只怪的实机演示各跑 2 秒（Boss 两个阶段都跑），两个主题各一遍；报错由快检按 SCRIPT ERROR 判失败：
##   godot --headless --path game res://tests/enemy_demo_all_test.tscn -- --regression --theme=sami
## 12-29：公用代码里写死别的主题的怪、演示没走模块自己的出生函数，编辑器里只报错，打包版会整个退出。
const D = preload("res://scripts/data.gd")
func _ready() -> void:
	var g = load("res://game.tscn").instantiate()
	g.demo_op = "skadi"
	g.demo_enemy = str(D.CAP_FALLBACK.early)
	add_child(g)
	await get_tree().process_frame
	g.set_process(false)
	g.t = 100.0
	var n := 0
	for id in D.ENEMIES:
		for ph in ([0, 2] if D.ENEMIES[id].get("role", "") == "boss" or D.ENEMIES[id].get("boss", false) else [0]):
			g.demo_enemy = id
			g.enemy_demo.phase_mode = ph
			g.enemy_demo.reset()
			for i in 120:
				g._update(1.0 / 60.0)
			n += 1
	print("ENEMY DEMO ALL done=%d" % n)
	get_tree().quit()

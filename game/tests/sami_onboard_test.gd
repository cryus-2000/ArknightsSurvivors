extends Node
## 萨米新手引导与指南（docs/413 §4，check.py 场景回归 sami_onboard；参数 --theme=sami --onboard=ask，不读不写存档）：
## 1. 指南（ThemePack.load_merged guide）合并后不含水月词（灯火 / 灯油 / 海嗣 / 溟痕 / 黑潮），第 0 页是「生命与寒冷」；
## 2. 演示局步骤：两条线都有 cold、totem，没有 lamp、beacon；
## 3. 「寒冷」一步：开场把队长寒冷值拉到 ≥ 70；
## 4. 「密文板」一步：开场发一对能配的板；机器人代按宣告后算做完。
const Game = preload("res://scripts/game.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")

var failures := 0
var g


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("SAMI ONBOARD: " + what)
		print("FAIL ", what)


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 4:
		await get_tree().process_frame
	g.set_process(false)
	check(ThemePack.id() == "sami", "要用 --theme=sami 跑")
	# 1. 指南
	var gd: Dictionary = ThemePack.load_merged("guide")
	var txt := JSON.stringify(gd.get("pages", []))
	for w in ["灯火", "灯油", "海嗣", "溟痕", "黑潮"]:
		check(not txt.contains(w), "指南里还有「%s」" % w)
	check(str((gd.get("pages", [{}]) as Array)[0].get("title", "")) == "生命与寒冷", "指南第 0 页是「生命与寒冷」")
	# 2. 演示局步骤
	var ob = g.onboard
	for key in ["drill", "drill_vet"]:
		var lst: Array = ob.data.get(key, [])
		check(lst.has("cold") and lst.has("totem"), key + " 有 cold / totem")
		check(not lst.has("lamp") and not lst.has("beacon"), key + " 没有 lamp / beacon")
	check(not JSON.stringify(ob.data.get("cards", {})).contains("灯火、指挥"), "演示结束卡不再写灯火")
	# 3. 寒冷
	g.state = Game.S.PLAY
	ob.drill = true
	ob.cur = ""
	var cm = g.mech("cold")
	check(cm != null, "萨米有寒冷机制")
	if cm != null:
		cm.cold = 0.0
		ob._show("cold")
		check(float(cm.cold) >= 70.0, "寒冷一步：寒冷值拉到 ≥ 70（实际 %.0f）" % float(cm.cold))
	# 4. 密文板
	var tm = g.mech("totem")
	check(tm != null, "萨米有密文板机制")
	if tm != null:
		tm.hand.clear()
		ob.cur = ""
		ob._show("totem")
		check(not (tm.pairs() as Array).is_empty(), "密文板一步：手里有一对能配的板")
		check(not ob._done("totem"), "还没宣告时不算做完")
		ob.cur_t = 2.0
		ob.dev = "1"
		ob._dev_act()
		check(ob._done("totem"), "宣告后算做完")
	print("SAMI ONBOARD failures=%d" % failures)
	get_tree().quit()

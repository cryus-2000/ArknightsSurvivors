extends Node
## 双王先倒下的那位（docs/393 §8 第 7 条「不掉额外奖励」、docs/448 §6.5；12-22 三次复核 complete:F1 / 第 10 条；check.py 场景回归 twin_down）：
##   godot --headless --path game res://tests/twin_down_test.tscn -- --regression --seed=1 --balance --theme=sami --op=kaltsit --squad=wisadel
## 走正式刷怪器（萨米终始，boss_group = 哈兰 + 路加）在 10:00 刷出双王：两位都按类型算最终 Boss（is_final_boss_type、final_group、
## 血量同吃最终 Boss 倍率），final_boss 是哈兰。哈兰先被打倒（combat.last_hold_end：先问 on_lethal 再 kill，同正式归零路径）、路加还在：
## 哈兰记 first_down，什么都不掉（宝箱 / 经验 / 源石锭 / 磁铁 / 回复），不算中期 Boss（mid_boss_down、结算 mid 不加），final_boss 交给路加；
## 击杀计数照旧。之后路加倒下按最终 Boss 照常掉（宝箱、源石锭）。全部通过打印 "TWIN DOWN failures=0"。
const Game = preload("res://scripts/game.gd")
const D = preload("res://scripts/data.gd")
const Meta = preload("res://scripts/core/meta.gd")

var failures := 0
var g


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)


func _n_gems(kind: String) -> int:
	var n := 0
	for x in g.gems:
		if not x.dead and str(x.kind) == kind:
			n += 1
	return n


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 4:
		await get_tree().process_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.state = Game.S.PLAY
	var ek := ""
	for k in D.ENDINGS:
		if (D.ENDINGS[k].get("boss_group", []) as Array).has("lion"):
			ek = str(k)
	check(ek != "", "有双王结局（boss_group 含路加；要用 --theme=sami）")
	if ek == "":
		_end()
		return
	g.ending = ek
	check(g.spawner.is_final_boss_type("khan") and g.spawner.is_final_boss_type("lion"), "哈兰 / 路加都按类型算最终 Boss")
	check(g.spawner.final_group("lion") == ["khan", "lion"] and g.spawner.final_group("khan") == ["khan", "lion"], "final_group 认两种类型")
	# 正式刷怪器：拨到最终 Boss 登场时刻，刷出这一组
	g.spawner.boss_idx = D.BOSS_TIMES.size() - 1
	g.t = float(D.BOSS_TIMES[D.BOSS_TIMES.size() - 1]) + 0.01
	g.spawner.update(0.016)
	var kh = null
	var li = null
	for b in g.bosses:
		if str(b.type) == "khan":
			kh = b
		elif str(b.type) == "lion":
			li = b
	check(kh != null and li != null, "刷出哈兰与路加")
	if kh == null or li == null:
		_end()
		return
	check(is_same(g.final_boss, kh), "final_boss 是哈兰（group[0]）")
	check(absf(float(li.maxhp) - float(kh.maxhp)) < 1.0, "路加血量同吃最终 Boss 倍率（%.0f / %.0f）" % [float(li.maxhp), float(kh.maxhp)])
	# 哈兰先倒
	var gems0: int = g.gems.size()
	var ing0 := _n_gems("ingot")
	var kills0: int = int(g.kills)
	var base0: int = int(Meta.run_reward(g, false).base)
	var il0: Dictionary = g.pickups.item_log.duplicate()
	check(not g.mid_boss_down, "开打前 mid_boss_down 为假")
	kh.hp = 1.0
	g.combat.last_hold_end(kh)
	check(kh.dead and bool(kh.get("first_down", false)), "哈兰倒下、记 first_down")
	check(g.gems.size() == gems0, "先倒的王什么都不掉（新掉落 %d 个）" % (g.gems.size() - gems0))
	check(_n_gems("ingot") == ing0, "先倒的王不掉源石锭")
	check(int(g.pickups.item_log.magnet_elite) == int(il0.magnet_elite) and int(g.pickups.item_log.heal_elite) == int(il0.heal_elite), "先倒的王不掉磁铁 / 回复")
	check(not g.mid_boss_down, "先倒的王不算中期 Boss（mid_boss_down）")
	check(int(Meta.run_reward(g, false).base) == base0, "结算 mid 不加（base %d → %d）" % [base0, int(Meta.run_reward(g, false).base)])
	check(is_same(g.final_boss, li), "final_boss 交给路加")
	check(int(g.kills) == kills0 + 1, "击杀计数照旧（%d → %d）" % [kills0, int(g.kills)])
	# 路加倒下：最终 Boss 照常掉
	var chest0 := _n_gems("chest")
	var ing1 := _n_gems("ingot")
	li.hp = 1.0
	g.combat.last_hold_end(li)
	check(li.dead and not bool(li.get("first_down", false)), "路加倒下、不记 first_down")
	check(_n_gems("chest") == chest0 + 1, "路加掉 Boss 宝箱")
	check(_n_gems("ingot") > ing1, "路加掉源石锭（%d → %d）" % [ing1, _n_gems("ingot")])
	_end()


func _end() -> void:
	print("TWIN DOWN failures=%d" % failures)
	get_tree().quit()

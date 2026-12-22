extends Node
## 双王先倒下的那位（docs/393 §8 第 7 条「不掉额外奖励」、docs/448 §6.5；12-22 三次复核 complete:F1 / 第 10 条；check.py 场景回归 twin_down）：
##   godot --headless --path game res://tests/twin_down_test.tscn -- --regression --seed=1 --balance --theme=sami --op=kaltsit
## 走正式刷怪器（萨米终始，boss_group = 哈兰 + 路加）在 10:00 刷出双王：两位都按类型算最终 Boss（is_final_boss_type、final_group、
## 血量同吃最终 Boss 倍率），final_boss 是哈兰。哈兰先被打倒（combat.last_hold_end：先问 on_lethal 再 kill，同正式归零路径）、路加还在：
## 哈兰记 first_down，什么都不掉（宝箱 / 经验 / 源石锭 / 磁铁 / 回复），不算中期 Boss（mid_boss_down、结算 mid 不加），final_boss 交给路加；
## 击杀计数照旧。之后路加倒下按最终 Boss 照常掉（宝箱、源石锭）。全部通过打印 "TWIN DOWN failures=0"。
## 另并进拖圈公平（用户 12-22 定「走路能躲开」，_drag_walk）：最坏站位（锁定时站在圈心）直线走，落下前必须出圈；
## 终结技一路（第三轮复核 verify-fixes:M3，_ult_final）：ult._final / budget / hit / _cast_rec 都按类型认两位王是最终 Boss。
const Game = preload("res://scripts/game.gd")
const D = preload("res://scripts/data.gd")
const Meta = preload("res://scripts/core/meta.gd")
const Bal = preload("res://scripts/core/balance.gd")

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
	_drag_walk(kh, li)
	_drag_walk(li, kh)
	_ult_final(kh)
	_ult_final(li)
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


## 拖圈逐帧走一遍（真的 _start_ult / _tick_ult，60 帧）：追踪段队长站着不动 → 锁定时圈心就在脚下（最坏站位）；锁定 0.1 秒后才起步，
## 按 359 §2.3 的保守速度 105 px/秒直线走（走路 180，Boss 战减速下限 0.7 时还有 126），8 个方向都要在落下前出圈；接手的王锁定后站住不走
func _drag_walk(e: Dictionary, m: Dictionary) -> void:
	var sc = g.bai.boss(str(e.type))
	check(float(sc.DRAG_SPD) < 180.0, "拖动速度 %.0f 低于走路 180" % float(sc.DRAG_SPD))
	var c: Dictionary = sc._ctl(e)
	var p0: Vector2 = g.ppos
	var t0: float = g.t
	var dt := 1.0 / 60.0
	for k in 8:
		var dir := Vector2.from_angle(TAU * float(k) / 8.0)
		g.ppos = p0
		sc._start_ult(e, m, "drag")
		var w: Dictionary = e.ult.w
		var walk_t := INF
		while g.t - float(e.ult.t0) < float(w.dur) - dt * 0.5:
			g.t += dt
			sc._tick_ult(e, c, m, dt)
			if e.ult.has("locked"):
				if walk_t == INF:
					walk_t = g.t + 0.1
					check((w.pos as Vector2).distance_to(g.ppos) < 1.0, "站着不动时锁定的圈心就在队长脚下")
					check((m.walk_to as Vector2).distance_to(m.pos) < 1.0, "%s 锁定后站住" % str(m.type))
				if g.t >= walk_t:
					g.ppos += dir * 105.0 * dt
		var d: float = g.combat.ground_d(g.ppos, w.pos)
		check(d >= float(w.r), "%s 拖圈方向 %d：落下时离圈心 %.0f，没走出 r%.0f" % [str(e.type), k, d, float(w.r)])
		g.warns.erase(w)
		e.erase("ult")
		m.erase("walk_to")
	e.channel = 0.0
	e.wind = 0.0
	g.ppos = p0
	g.t = t0


## 终结技按类型认最终 Boss：预算取最终档（普通 / 连携），一次终结技反复命中合计不超过它，记录键带 f:（路加原来按中期档，一发最多削 47%）
func _ult_final(e: Dictionary) -> void:
	var u = g.ult
	var ty := str(e.type)
	check(bool(u._final(e)), "%s：ult._final" % ty)
	var tier0 = u.tier
	u.tier = "cult"
	check(absf(float(u.budget(e)) - float(e.maxhp) * Bal.v("ult/cult_final", 0.08)) < 0.5, "%s：连携终结技预算按最终 Boss 档" % ty)
	u.tier = "ult"
	var cap: float = float(e.maxhp) * Bal.v("ult/final", 0.06)
	check(absf(float(u.budget(e)) - cap) < 0.5, "%s：终结技预算按最终 Boss 档（%.0f / %.0f）" % [ty, float(u.budget(e)), cap])
	check(Bal.v("ult/boss", 0.08) > Bal.v("ult/final", 0.06) * 1.5, "中期档和最终档差得开（不然下面分不出来）")
	var hp0: float = e.hp
	var inv = e.invuln
	e.invuln = false
	u.serial += 1
	for k in 4:
		u.hit(g.ch, e, 1.0)
	var cut: float = hp0 - float(e.hp)
	check(cut > 0.0 and cut <= cap * float(u.build_mult(g.ch)) * 1.02 + 1.0, "%s：一次终结技合计 %.0f ≤ 最终档 %.0f" % [ty, cut, cap * float(u.build_mult(g.ch))])
	e.hp = hp0
	e.invuln = inv
	u.tier = tier0
	var rec := {"d": 0.0, "b": {}, "bk": 0}
	u._cast_rec(rec, e, 1.0, true)
	check((rec.b as Dictionary).keys() == ["f:" + ty], "%s：终结技记录键 f:%s（实际 %s）" % [ty, ty, str((rec.b as Dictionary).keys())])


func _end() -> void:
	print("TWIN DOWN failures=%d" % failures)
	get_tree().quit()

extends Node
## Boss 测试台快照还原（12-22 三次复核 gauge:F1 / F2，docs/448 §6.5；check.py 场景回归 bench_restore）：
##   godot --headless --path game res://tests/bench_restore_test.tscn -- --regression --seed=1 --balance --theme=sami --op=angelina --squad=kaltsit
## 第一局：队长安洁莉娜放出 S2（永久技能，队长移速 ×1.08）；摆三个密文板时机——开着的「沉默」式（最大生命 ×1.5 + 盾卫，盾卫掉了 40% 血）、
## 开着且绑在一只精英身上的（技力回复 + 无人机）、等着 Boss 的；再刷几只杂兵，拍快照（过一遍 JSON，同写文件）。
## 第二局（v2 快照）：先塞一个「开局自己宣告」的时机，按快照还原——永久技能与技力、三个时机（开着的重挂修正与友军、精英改绑到重生的那只、
## 等着的照等、时刻平移）、开局那个撤掉；fp_diff 为空、fp_tmp 没有 lost、speed 与最大生命一致；手动走两步时机 / 友军不提前收。
## 第三局：同一份快照去掉 v / tmp / ops / totem_live、mobs 去掉第 5 项（旧快照）照常读：不比 speed、不还原时机和永久技能，fp_diff 只报最大生命；
## 开局自己宣告的时机同样撤掉（旧快照按没有时机还原）。
## 第四局：v2 快照去掉 ops（模拟永久技能漏还原）：fp_diff 报 speed（S7 那种把漏还原藏起来的情况现在会报）。
## 第五局（第三轮 bench:F1）：快照拍在安洁莉娜 S2 起手到出手之间（perm 真、perm_on 假）：还原后指纹照旧一致，随后补放出来——不能只写回 perm，那样整场放不出。
## 第六局（第三轮 bench:F2 / verify-bench:M1 / M2）：铃兰暖光之后才入队的浊心斯卡蒂没有场地加成（补放不能按全队重写）；提丰 S2 放过两次（永久、绑 permanent）；
## 安洁莉娜 S3 正开着（光环行 = rebuild）、浊心 S1 正开着（灯火流失 light_loss 行 = rebuild，四次复核补，原来没有灯火行、那条断言是空的）、
## 浊心歌域的 in_zone 光环（队员位置不进快照）都不报 lost / extra。录制时没有暖光加成的，还原后也没有（四次复核）。
## 全部通过打印 "BENCH RESTORE failures=0"。
const Game = preload("res://scripts/game.gd")
const D = preload("res://scripts/data.gd")

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)


func _new_game():
	var g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 4:
		await get_tree().process_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.state = Game.S.PLAY
	return g


func _free(g) -> void:
	g.queue_free()
	for i in 3:
		await get_tree().process_frame


func _has_src(g, stat: StringName, src: String) -> bool:
	for m in g.stats._mods.get(stat, []):
		if str(m.source) == src:
			return true
	return false


func _win(tm, id: int):
	for w in tm.wins:
		if int(w.id) == id:
			return w
	return null


func _restore(g, s: Dictionary):
	g.bench.snap = s
	g.bench.on = true
	g.bench._restore()
	return g.bench


func _ready() -> void:
	# ---------------- 第一局：摆状态、拍快照
	var g = await _new_game()
	var tm = g.mech("totem")
	var an = g.squad.get_op("angelina")
	check(tm != null, "要用 --theme=sami 跑（有密文板）")
	check(an != null and an.is_leader, "队长是安洁莉娜（--op=angelina）")
	if tm == null or an == null:
		_end()
		return
	for w in tm.wins:   # 撤掉开局机器人自己宣告的时机：快照里只留下面摆的三个
		if str(w.st) == "on":
			g.stats.remove_source("totem_%d" % int(w.id))
	tm.wins.clear()
	tm.drones.clear()
	tm.guards.clear()
	g.sync_stats()
	var sp0: float = g.stats.value(&"move_speed")
	an.cur_skill = 1
	an.perm[1] = true
	an.sp[1] = an.sp_need(1)
	an._release_skill()
	an._restat()
	g.sync_stats()
	check(bool(an.perm_on[1]), "安洁莉娜 S2 放出后 perm_on")
	check(absf(g.stats.value(&"move_speed") / maxf(1.0, sp0) - 1.08) < 0.002, "S2 队长移速 ×1.08（实际 ×%.4f）" % (g.stats.value(&"move_speed") / maxf(1.0, sp0)))
	an.sp[0] = 3.25   # 技力随快照还原
	var mh0: float = g.max_hp
	var wid0: int = int(tm._wid)
	var w1 := {"t": "now", "dur": 30.0, "id": wid0 + 1, "ef": {"maxhp": 0.5, "ally": "guard"}, "kind": "fight", "st": "wait", "t0": g.t, "name": "测试 · 沉默", "deals": tm._deals}
	tm.wins.append(w1)
	tm._open(w1, g.t + 30.0)
	var et := ""
	for k in D.ENEMIES:
		if str(D.ENEMIES[k].get("role", "")) == "elite" and not D.ENEMIES[k].get("no_spawn", false):
			et = str(k)
			break
	var el: Dictionary = g.spawner.spawn_enemy(et, g.ppos + Vector2(230, -40))
	check(not el.is_empty() and bool(el.get("elite", false)), "刷出一只精英（%s）" % et)
	tm._seen_elites[int(el.id)] = true
	var w2 := {"t": "elite", "id": wid0 + 2, "ef": {"sp_regen": 0.3, "ally": "drone"}, "kind": "fight", "st": "wait", "t0": g.t, "name": "测试 · 精英", "deals": tm._deals}
	tm.wins.append(w2)
	w2["target"] = int(el.id)
	tm._open(w2, g.t + 40.0)
	var w3 := {"t": "boss", "id": wid0 + 3, "ef": {"atk_spd": 0.2}, "kind": "fight", "st": "wait", "t0": g.t, "name": "测试 · Boss", "deals": tm._deals}
	tm.wins.append(w3)
	tm._wid = wid0 + 3
	var body: Array = D.THREAT[g.threat].get("horde", [])
	for k in 5:
		g.spawner.spawn_enemy(str(body[k % body.size()]) if not body.is_empty() else et, g.ppos + Vector2(-200.0 + 80.0 * k, 170.0))
	g.sync_stats()
	check(absf(g.max_hp / maxf(1.0, mh0) - 1.5) < 0.01, "「沉默」最大生命 ×1.5")
	check(tm.guards.size() == 1 and tm.drones.size() == 1, "盾卫 / 无人机各一")
	if tm.guards.size() == 1:
		tm.guards[0].hp = float(tm.guards[0].maxhp) * 0.6
	var t1: float = g.t
	var end1: float = float(w1.end)
	var el_type := str(el.type)
	var el_pos: Vector2 = el.pos
	var gd_hp: float = float(tm.guards[0].hp) if tm.guards.size() == 1 else 0.0
	var mh1: float = g.max_hp
	var spd1: float = g.speed
	var s: Dictionary = JSON.parse_string(JSON.stringify(g.bench.snapshot(2, ["vine2"])))
	check(int(s.fp.get("v", 0)) == 2 and s.has("ops") and s.has("totem_live"), "快照是 v2（带 ops / totem_live）")
	check(s.fp.stats.has("speed") and absf(float(s.fp.stats.speed) - spd1) < 0.01, "快照指纹带 speed（S2 永久不剔）")
	await _free(g)

	# ---------------- 第二局：v2 快照还原
	var g2 = await _new_game()
	var tm2 = g2.mech("totem")
	var ph := {"t": "now", "dur": 45.0, "id": 999, "ef": {"maxhp": 0.2}, "kind": "fight", "st": "wait", "t0": g2.t, "name": "开局自己宣告", "deals": 0}
	tm2.wins.append(ph)
	tm2._open(ph, g2.t + 45.0)
	var b2 = _restore(g2, s)
	check(b2.fp_diff.is_empty(), "v2 还原后 fp 一致：%s" % JSON.stringify(b2.fp_diff))
	check(not b2.fp_tmp.has("lost") and not b2.fp_tmp.has("extra"), "临时项没有 lost / extra：%s" % JSON.stringify(b2.fp_tmp))
	var an2 = g2.squad.get_op("angelina")
	check(an2 != null and bool(an2.perm_on[1]) and bool(an2.perm[1]), "安洁莉娜 S2 永久生效还原")
	check(an2 != null and absf(float(an2.sp[0]) - 3.25) < 0.001, "技力还原")
	check(absf(g2.speed - spd1) < 0.01, "speed 一致（%.2f / %.2f）" % [g2.speed, spd1])
	check(absf(g2.max_hp - mh1) < 0.5, "最大生命还原（%.1f / %.1f）" % [g2.max_hp, mh1])
	var ids: Array = tm2.wins.map(func(w): return int(w.id))
	ids.sort()
	check(ids == [wid0 + 1, wid0 + 2, wid0 + 3], "时机换成快照里的三个、开局那个撤掉（%s）" % str(ids))
	check(not _has_src(g2, &"max_hp", "totem_999"), "开局那个时机的修正撤掉")
	var r1 = _win(tm2, wid0 + 1)
	var r2 = _win(tm2, wid0 + 2)
	var r3 = _win(tm2, wid0 + 3)
	check(r1 != null and str(r1.st) == "on" and _has_src(g2, &"max_hp", "totem_%d" % (wid0 + 1)), "「沉默」开着、最大生命修正重挂")
	check(r1 != null and absf(float(r1.end) - g2.t - (end1 - t1)) < 0.05, "开着的时机结束时刻按还原后的时间平移")
	check(r2 != null and str(r2.st) == "on" and _has_src(g2, &"op_skill_sp", "totem_%d" % (wid0 + 2)), "精英时机开着、技力回复修正重挂")
	var e2 = g2.enemies_sys.by_id(int(r2.target)) if r2 != null else null
	check(e2 != null and str(e2.type) == el_type and (e2.pos as Vector2).distance_to(el_pos) < 1.0, "精英时机改绑到重生的那只精英")
	check(e2 != null and tm2._seen_elites.has(int(e2.id)), "重生的精英记成已见过")
	check(r3 != null and str(r3.st) == "wait", "等 Boss 的时机照等")
	check(tm2.guards.size() == 1 and absf(float(tm2.guards[0].hp) - gd_hp) < 0.5, "盾卫按快照放回（剩余血量）")
	check(tm2.drones.size() == 1, "无人机放回")
	tm2._tick_windows(0.016)
	tm2._tick_allies(0.016)
	check(tm2.wins.size() == 3 and tm2.guards.size() == 1 and tm2.drones.size() == 1, "走两步：时机 / 友军都还在")
	await _free(g2)

	# ---------------- 第三局：旧快照照常读
	var old: Dictionary = s.duplicate(true)
	old.erase("ops")
	old.erase("totem_live")
	for k in ["v", "tmp", "tmp_op"]:
		old.fp.erase(k)
	old.fp.stats.erase("speed")
	old.mobs = (old.mobs as Array).map(func(m): return (m as Array).slice(0, 4))
	var g3 = await _new_game()
	var tm3 = g3.mech("totem")
	var ph3 := {"t": "now", "dur": 45.0, "id": 998, "ef": {"maxhp": 0.2, "shield": 2}, "kind": "fight", "st": "wait", "t0": g3.t, "name": "开局自己宣告", "deals": 0}
	var bot3: int = tm3.wins.size()   # 机器人开局可能已经自己宣告过一对（看开局抽到哪几块）
	tm3.wins.append(ph3)
	tm3._open(ph3, g3.t + 45.0)
	var b3 = _restore(g3, old)
	var sh3: int = int(g3.shield)
	var fd := JSON.stringify(b3.fp_diff)
	check(b3.fp_tmp.is_empty(), "旧快照不出 fp_tmp")
	check(fd.contains("stats.max_hp") and not fd.contains("speed"), "旧快照：报最大生命（时机没存）、不比 speed：%s" % fd)
	check(not bool(g3.squad.get_op("angelina").perm_on[1]), "旧快照不还原永久技能")
	check(tm3.wins.is_empty() and not _has_src(g3, &"max_hp", "totem_998"), "旧快照：开局自己宣告的时机撤掉、修正撤掉")
	check(b3.totem_fresh.size() == bot3 + 1 and str(b3.totem_fresh[-1]).begins_with("998 on now"), "旧快照：撤掉的记进 totem_fresh：%s" % JSON.stringify(b3.totem_fresh))
	g3.mech("totem")._tick_windows(0.016)
	check(int(g3.shield) == sh3, "旧快照：撤掉的不结算（护盾 %d → %d）" % [sh3, int(g3.shield)])
	await _free(g3)

	# ---------------- 第四局：v2 快照缺 ops（永久技能漏还原）→ fp_diff 报 speed
	var nops: Dictionary = s.duplicate(true)
	nops.erase("ops")
	var g4 = await _new_game()
	var b4 = _restore(g4, nops)
	check(JSON.stringify(b4.fp_diff).contains("stats.speed"), "永久技能漏还原时 fp_diff 报 speed：%s" % JSON.stringify(b4.fp_diff))
	await _free(g4)
	await _windup_case()
	await _tmp_rows_case()
	_end()


## 撤掉开局机器人自己宣告的时机
func _clear_wins(g) -> void:
	var tm = g.mech("totem")
	for w in tm.wins:
		if str(w.st) == "on":
			g.stats.remove_source("totem_%d" % int(w.id))
	tm.wins.clear()
	tm.drones.clear()
	tm.guards.clear()
	g.sync_stats()


func _windup_case() -> void:
	var g = await _new_game()
	_clear_wins(g)
	var an = g.squad.get_op("angelina")
	var spd0: float = g.speed
	an.start_skill(Vector2.RIGHT, 1)
	check(bool(an.perm[1]) and not bool(an.perm_on[1]), "起手到出手之间：perm 真、perm_on 假")
	var s: Dictionary = JSON.parse_string(JSON.stringify(g.bench.snapshot(2, ["vine2"])))
	await _free(g)
	var g2 = await _new_game()
	var b2 = _restore(g2, s)
	var an2 = g2.squad.get_op("angelina")
	check(b2.fp_diff.is_empty(), "起手中的快照：fp 一致（补放在核对之后）：%s" % JSON.stringify(b2.fp_diff))
	check(bool(an2.perm_on[1]) and bool(an2.perm[1]), "起手中的永久技能补放出来（perm_on %s / perm %s）" % [str(an2.perm_on[1]), str(an2.perm[1])])
	check(absf(g2.speed / maxf(1.0, spd0) - 1.08) < 0.002, "补放后队长移速 ×1.08（实际 ×%.4f）" % (g2.speed / maxf(1.0, spd0)))
	check(JSON.stringify(b2.fp_tmp.get("windup", [])) == JSON.stringify(["angelina S2"]), "记进 fp_tmp.windup：%s" % JSON.stringify(b2.fp_tmp))
	await _free(g2)


func _join(g, id: String, ev: Array):
	ev.append(["add", [id, false], str(g.rng.state), g.t])
	var o = g.squad.add(id, false)
	check(o != null, "%s 入队" % id)
	return o


func _cast(o, i: int) -> void:
	o.cur_skill = i
	if o.skill_def(i).get("permanent", false):
		o.perm[i] = true
		o.sp[i] = o.sp_need(i)
	o._release_skill()


func _field(g) -> Array:
	var out: Array = []
	for m in g.stats._mods.get(&"op_atk", []):
		if str(m.source) == "blk4:suzuran:field":
			out.append("%s|%.4f" % [str(m.scope), float(m.value)])
	out.sort()
	return out


func _tmp_rows_case() -> void:
	var g = await _new_game()
	_clear_wins(g)
	g.squad.extra_slot = true   # 四人：安洁莉娜、提丰（换下凯尔希）、铃兰、浊心斯卡蒂
	var ev: Array = [["replace", ["kaltsit", "typhon", ""], str(g.rng.state), g.t]]
	g.squad.replace("kaltsit", "typhon", "")
	var ty = g.squad.get_op("typhon")
	var sz = _join(g, "suzuran", ev)
	if ty == null or sz == null:
		check(false, "提丰 / 铃兰没入队")
		return
	_cast(sz, 1)
	check(bool(sz.perm_on[1]), "铃兰 S2 永久生效")
	_join(g, "skalter", ev)
	_cast(ty, 1)
	_cast(ty, 1)
	check(bool(ty.perm_on[1]) and int(ty.ext.ty.s2n) == 2, "提丰 S2 放两次后永久（s2n %d）" % int(ty.ext.ty.s2n))
	_cast(g.squad.get_op("angelina"), 2)
	_cast(g.squad.get_op("skalter"), 0)
	g.ppos = Vector2(1500.0, -400.0)   # 离开局位置远：还原那一帧队员还在开局位置，都在歌域外（同实战快照）
	for o in g.squad.ops:
		o.pos = g.ppos + Vector2(20, 10)
	for k in 2:   # 第一遍算出歌域半径，第二遍光环才按站位写
		for o in g.squad.ops:
			o._restat()
	g.sync_stats()
	var f0: Array = _field(g)
	check(f0.size() == 2 and not JSON.stringify(f0).contains("skalter"), "暖光加成只给施放时在队的两人：%s" % JSON.stringify(f0))
	g.bench.events = ev
	var s: Dictionary = JSON.parse_string(JSON.stringify(g.bench.snapshot(2, ["vine2"])))
	var zone_n := 0
	for k in s.fp.tmp:
		for row in s.fp.tmp[k]:
			if (s.fp.tmp_zone.get(k, []) as Array).has(row):
				zone_n += 1
	check(zone_n > 0, "录制时有歌域 in_zone 光环行（%d 条）" % zone_n)
	check(JSON.stringify(s.fp.tmp_op).contains("blk:angelina|op:"), "安洁莉娜 S3 的光环行记成临时积木")
	var lr: Array = s.fp.tmp.get("light_loss", [])
	check(lr.size() == 1 and JSON.stringify(lr) == JSON.stringify(s.fp.tmp_op.get("light_loss", [])), "浊心 S1 的灯火流失行记成临时积木：%s / %s" % [JSON.stringify(lr), JSON.stringify(s.fp.tmp_op.get("light_loss", []))])
	g.stats.remove_source("blk4:suzuran:field")   # 录制时暖光加成不在了：快照写 []，还原也得没有
	var s0: Dictionary = JSON.parse_string(JSON.stringify(g.bench.snapshot(2, ["vine2"])))
	var fz: Array = (s0.ops as Array).filter(func(d): return str(d.id) == "suzuran").map(func(d): return d.get("field", null))
	check(fz == [[]], "没有暖光加成时快照写 []：%s" % JSON.stringify(fz))
	await _free(g)
	var g2 = await _new_game()
	g2.squad.extra_slot = true
	var b2 = _restore(g2, s)
	check(b2.fp_diff.is_empty(), "临时积木那局 fp 一致：%s" % JSON.stringify(b2.fp_diff))
	check(not b2.fp_tmp.has("lost") and not b2.fp_tmp.has("extra"), "光环 / 灯火行不报 lost / extra：%s" % JSON.stringify(b2.fp_tmp))
	check(JSON.stringify(b2.fp_tmp.get("rebuild", [])).contains("light_loss"), "灯火行还原后缺、记进 rebuild：%s" % JSON.stringify(b2.fp_tmp.get("rebuild", [])))
	check(JSON.stringify(_field(g2)) == JSON.stringify(f0), "补放后暖光加成按快照（后入队的没有）：%s" % JSON.stringify(_field(g2)))
	var ty2 = g2.squad.get_op("typhon")
	check(ty2 != null and bool(ty2.perm_on[1]) and int(ty2.ext.ty.s2n) == 2 and str(ty2.lifecycle.get("skill:1", {}).get("unit", "")) == "permanent", "提丰 S2：永久、次数 2、绑 permanent 生命周期")
	await _free(g2)
	var g3 = await _new_game()
	g3.squad.extra_slot = true
	var b3 = _restore(g3, s0)
	check(_field(g3).is_empty() and not b3.fp_tmp.has("extra"), "录制时没有暖光加成，还原后也没有：%s / %s" % [JSON.stringify(_field(g3)), JSON.stringify(b3.fp_tmp.get("extra", []))])
	await _free(g3)


func _end() -> void:
	print("BENCH RESTORE failures=%d" % failures)
	get_tree().quit()

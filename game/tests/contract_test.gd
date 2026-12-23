extends Node
## 危机合约（docs/425 §12，core/contract.gd + screens/contract_data.gd，check.py 场景回归 contract）：
## 条目表完整（各级递增、文字 / 效果条数对得上、图标存在、修正键都登记过）；出发 → 开局套用（常规底板 × 条目倍率、balance 覆盖层按原值乘）；
## 覆盖层还原；局终记纪录 / 待结算、回标题取走并收起；徽记分段。不写玩家存档（测试参数下 Cfg.save 直接返回）。
const Contract = preload("res://scripts/core/contract.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const CU = preload("res://scripts/screens/contract_ui.gd")
const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")


class FakeSquad:
	func ids() -> Array:
		return ["mizuki", "skadi"]


class FakeG:
	enum Mode { PLAY, AUTOTEST, BALANCE }
	var mode := 0
	var preset := 2
	var tier := 10
	var diff := 10
	var dmod: Dictionary = D.dmod_for_preset(2)
	var contract_lv := -1
	var demo_op := ""
	var t := 640.0
	var hp := 40.0
	var max_hp := 100.0
	var squad := FakeSquad.new()

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("CONTRACT: " + what)
		print("FAIL ", what)


func _ready() -> void:
	call_deferred("run")


func run() -> void:
	var saved_rec = Cfg.contract_rec
	Cfg.contract_rec = {}
	_keys()
	_data()
	_apply()
	_finish()
	_adv()
	await _regen_first_run()
	Cfg.contract_rec = saved_rec
	Bal.run_over({})
	print("CONTRACT failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## 按钮上的键名小牌（CU.key_cap）：触屏没接手柄不画；用手柄时写手柄键，清空没有对应键、不画；键盘照旧
func _keys() -> void:
	var was := [Pad.touch, Pad.using]
	for c in [[false, false, ["ESC", "ENTER", "BKSP"]], [true, false, ["", "", ""]], [false, true, ["B", "A", ""]], [true, true, ["B", "A", ""]]]:
		Pad.touch = c[0]
		Pad.using = c[1]
		var got: Array = ["ESC", "ENTER", "BKSP"].map(func(k): return CU.key_cap(k))
		check(got == c[2], "按钮键名（触屏 %s，手柄 %s）应为 %s，实为 %s" % [c[0], c[1], c[2], got])
	Pad.touch = was[0]
	Pad.using = was[1]


func _data() -> void:
	var seen := {}
	for th in CD.THEMES:
		for e in CD.entries(th):
			var id := str(e.id)
			check(not seen.has(th + id), "条目重复 " + id)
			seen[th + id] = true
			var n: int = e.lv.size()
			check(n >= 1 and n <= 3, "%s 级数 %d" % [id, n])
			check(e.fx.size() == n and e.eff.size() == n, "%s 效果文字 / 效果条数与级数不符" % id)
			check(int(e.lv[0]) >= 1, "%s Ⅰ 级应 ≥ 1" % id)
			for k in range(1, n):
				check(int(e.lv[k]) > int(e.lv[k - 1]), "%s 等级不递增" % id)
			check(CU.ICONS.has(str(e.icon)), "%s 图标 %s 不存在" % [id, e.icon])
			check(int(e.group) >= 0 and int(e.group) < CD.GROUPS.size(), "%s 分组越界" % id)
			check(["ok", "human", "judged", "code"].has(str(e.cal)), "%s 状态 %s" % [id, e.cal])
			for t in e.get("lock", []):
				check(int(t) >= 1 and int(t) <= n, "%s 锁的级越界" % id)
			for ef in e.eff:
				for key in ef.get("dm", {}):
					check(D.DMOD_DEFAULT.has(key), "%s 的 dm 键 %s 没在 DMOD_DEFAULT 登记" % [id, key])
				for key in ef.get("ds", {}):
					check(D.DMOD_DEFAULT.has(key), "%s 的 ds 键 %s 没在 DMOD_DEFAULT 登记" % [id, key])
				for path in ef.get("bm", {}).keys() + ef.get("bs", {}).keys():
					check(str(path).count("/") == 1, "%s 的 balance 路径 %s 应是「段/键」" % [id, path])
	check(CD.total("deep_sea", {"active": 2, "stim": 2, "nope": 1, "erosion": 9, "slowgrow": 1}) == 4 + 4, "合约等级只算认识的条目与合法的级（删掉的条目不计）")
	check(CD.entry("deep_sea", "active").lv.size() == 2 and CD.entry("deep_sea", "stim").lv.size() == 2, "v0.7：活性 / 刺激去掉 Ⅲ")
	check(CD.clean("deep_sea", {"active": 0, "stim": 4, "candle": 2}) == {"candle": 2}, "clean 去掉 0 级 / 越界 / 不认识的")
	# v1.3（docs/425 §14.17）：按主题覆盖分数
	for e in CD.ENTRIES:
		for th in e.get("by_theme", {}):
			check(CD.THEMES.has(th), "%s 的 by_theme 主题 %s 不存在" % [e.id, th])
	check(CD.entry("deep_sea", "intel").lv == [1, 2] and CD.entry("sami", "intel").lv == [1, 3], "情报受限：水月 1 / 2，萨米沿用 1 / 3")
	check(CD.entry("sami", "advmob").lv == [1, 2] and CD.entry("deep_sea", "advmob").lv == [2, 4], "强化个体：萨米 1 / 2，水月 2 / 4")
	check(CD.entry("sami", "boss_hp").lv == [1, 2, 3] and CD.entry("deep_sea", "boss_hp").lv == [1, 3, 4] and CD.entry("sami", "boss_hp").get("lock", []) == [3], "Boss 强化：萨米 1 / 2 / 3（Ⅲ 仍上锁），水月 1 / 3 / 4")
	var si := CD.entry("sami", "inert")
	check(si.lv == [1] and si.fx.size() == 1 and si.eff.size() == 1 and not si.eff[0].ds.has("ctrl_start") and not str(si.fx[0]).contains("寒霜"), "萨米惰性只留 Ⅰ：只有词条提前，文字不提寒霜")
	check(CD.entry("deep_sea", "inert").lv == [2, 3] and CD.entry("deep_sea", "inert").eff[0].ds.has("ctrl_start"), "水月惰性不受萨米覆盖影响")
	check(CD.clean("sami", {"inert": 2, "advmob": 2}) == {"advmob": 2} and CD.total("sami", {"inert": 1, "advmob": 2, "boss_hp": 3}) == 1 + 2 + 3, "萨米旧存档的惰性 Ⅱ 丢掉；合约等级按萨米分数算")
	check(CD.entry("deep_sea", "candle").lv == [1, 3] and CD.entry("deep_sea", "antimob").cal == "human", "残烛 1 / 3；反机动待真人")
	check(absf(float(CD.entry("deep_sea", "abyss").eff[1].dm.mire_dmg) - 2.0) < 1e-6 and absf(float(CD.entry("deep_sea", "abyss").eff[1].dm.nerve_rate) - 2.0) < 1e-6 and CD.entry("deep_sea", "abyss").lv == [1, 2], "深渊之息 Ⅱ 加到 +100%，分数 1 / 2")
	check(CD.entry("sami", "inert") != CD.entry("deep_sea", "inert") and (CD.ENTRIES.filter(func(x): return x.id == "inert")[0].lv as Array) == [2, 3], "覆盖不改通用表")


func _apply() -> void:
	var xa := Bal.v("xp/a", 24.0)
	var rm := Bal.v("pickup/range_mult", 1.0)
	var pick := {"scatter": 1, "active": 2, "inert": 2, "candle": 1, "erosion": 1}
	Contract.arm(pick)
	check(Contract.armed() and Contract.pending(), "出发后应是待开的合约局")
	check(Contract.record().get("last", {}) == pick, "上次合约应记下组合")
	var g := FakeG.new()
	Contract.apply(g)
	var base := D.dmod_for_preset(0)
	check(g.preset == 0 and g.tier == int(D.DIFF_PRESETS[0].tide), "底板应固定常规（原来选的是深潮）")
	check(absf(float(g.dmod.enemy_hp) - float(base.enemy_hp) * 1.28) < 1e-4, "活性 Ⅱ（12-17）：敌人生命 = 常规 × 1.28，实为 %s" % g.dmod.enemy_hp)
	check(absf(float(g.dmod.lamp_hit) - float(base.lamp_hit) * 1.2) < 1e-4, "残烛 Ⅰ（12-17）：受击灯火损失 × 1.2")
	check(float(g.dmod.ctrl_start) == 300.0 and float(g.dmod.affix_start) == 300.0, "惰性：控制 / 词条提前到 5:00")
	check(float(g.dmod.horde) == float(base.horde), "没选的条目不动常规的值")
	check(Bal.v("pickup/recall_lost", 0.0) > 0.5 and Bal.v("pickup/no_magnet", 0.0) < 0.5 and absf(Bal.v("pickup/range_mult", 1.0) - rm) < 1e-4, "结晶散逸 Ⅰ（12-15）：只剩屏外结晶散逸，磁铁照常、拾取范围不变")
	check(CD.clean("deep_sea", {"scatter": 2, "active": 1}) == {"active": 1}, "旧存档的结晶散逸 Ⅱ（12-15 删）应被 clean 剔除")
	check(absf(float(g.dmod.max_hp) - float(base.max_hp) * 0.93) < 1e-4, "侵蚀 Ⅰ（12-17）：队长生命 × 0.93")
	check(absf(Bal.v("enemy/ctrl_dur_mult", 1.0) - 1.3) < 1e-4, "惰性 Ⅱ（12-17）：控制时间 × 1.3")
	check(absf(Bal.v("relic/elite_drop_chance", 0.0) - Contract.CONTRACT_ELITE_DROP) < 1e-4 and absf(Bal.v("relic/elite_drop_from", 0.0) - Contract.CONTRACT_ELITE_DROP_FROM) < 1e-4, "合约局精英藏品掉率加底（12-17）")
	check(absf(Bal.base_v("pickup/range_mult", 1.0) - rm) < 1e-4, "base_v 应返回不算覆盖层的原值")
	check(absf(Bal.v("xp/a", 0.0) - xa) < 1e-4, "没选的 balance 键不动")
	check(g.contract_lv == CD.total("deep_sea", pick) and g.contract_lv == 3 + 4 + 3 + 1 + 1, "合约等级（12-17 下调） %d" % g.contract_lv)
	# 同一局再套一次（局内重开）：倍率不应乘两遍
	Contract.apply(g)
	check(absf(float(g.dmod.enemy_hp) - float(base.enemy_hp) * 1.28) < 1e-4, "重开再套一次不应叠乘")
	# 叠加收敛（12-17）：满选等级超过 SOFT_FROM，数值类偏离按 s 收敛；物资匮乏仍把精英掉落压成 0
	var full := {}
	for e in CD.entries("deep_sea"):
		full[e.id] = e.lv.size()
	Contract.arm(full)
	var gf := FakeG.new()
	Contract.apply(gf)
	var sf := Contract.soft_scale(CD.max_total("deep_sea"))
	check(sf < 0.3 and sf > 0.1, "满选收敛系数应在 0.1–0.3（45 级以上再压），实为 %s" % sf)
	check(absf(float(gf.dmod.enemy_hp) - float(base.enemy_hp) * (1.0 + 0.28 * sf)) < 1e-3, "满选活性 Ⅱ 收敛：%s" % gf.dmod.enemy_hp)
	check(Bal.v("relic/elite_drop_chance", 1.0) == 0.0, "物资匮乏仍压过合约藏品加底")
	check(absf(Bal.v("enemy/death_pool_dps", 0.0) - 0.5 * 0.35 * sf) < 1e-4, "源石残留池伤害往 0 收敛，不往原值 0.5 收：%s" % Bal.v("enemy/death_pool_dps", 0.0))
	check(Bal.v("enemy/adv_frac", 0.0) < 0.6 and Bal.v("enemy/adv_frac", 0.0) > 0.0, "强化个体占比收敛：%s" % Bal.v("enemy/adv_frac", 0.0))
	check(absf(Bal.v("enemy/hunt_every", 0.0) - 35.0 / sf) < 1e-3, "猎杀小队 Ⅱ 间隔 ÷ s：%s" % Bal.v("enemy/hunt_every", 0.0))
	check(Contract.soft_scale(Contract.SOFT_FROM) == 1.0 and Contract.soft_scale(30) * 30.0 < Contract.soft_scale(45) * 45.0 and Contract.soft_scale(46) < Contract.soft_scale(45), "25 级以内不收敛；25–45 级数值总强度仍上升，45 级以上再压")
	Contract.arm(pick)
	Bal.run_over({})
	check(absf(Bal.v("pickup/range_mult", 1.0) - rm) < 1e-4, "run_over({}) 应还原原值")


## 进阶杂兵（docs/425 §12.30）：进阶型条目由 tools/gen_adv_mobs.py 生成——基础型存在、生命 ×1.3、经验不变、不进刷怪池；
## 基础型 → 进阶型映射；条目 Ⅰ / Ⅱ 写 enemy/adv_frac 覆盖层，没选时为 0
func _adv() -> void:
	var n := 0
	for k in D.ENEMIES:
		var d: Dictionary = D.ENEMIES[k]
		if not d.has("adv_of"):
			continue
		n += 1
		var b: String = str(d.adv_of)
		check(D.ENEMIES.has(b), "%s 的基础型 %s 不存在" % [k, b])
		if not D.ENEMIES.has(b):
			continue
		check(absf(float(d.hp) - float(D.ENEMIES[b].hp) * 1.3) < 0.02, "%s 生命应为基础型 ×1.3" % k)
		check(float(d.xp) == float(D.ENEMIES[b].xp), "%s 经验应与基础型相同" % k)
		check(d.get("no_spawn", false), "%s 不应进刷怪池（no_spawn）" % k)
		check(D.ADV_OF.get(b, "") == k and D.base_type(k) == b, "%s ↔ %s 映射" % [b, k])
	check(n >= 8, "当前主题的进阶型条目太少：%d" % n)
	check(D.base_type("bone") == "bone" and D.base_type("nope") == "nope", "没有进阶型的种类 base_type 原样返回")
	Bal.run_over({})
	check(Bal.v("enemy/adv_frac", -1.0) == 0.0, "常规局 adv_frac 应为 0")
	for x in [[1, 0.25], [2, 0.6]]:
		Contract.arm({"advmob": x[0]})
		Contract.apply(FakeG.new())
		check(absf(Bal.v("enemy/adv_frac", 0.0) - float(x[1])) < 1e-4, "进阶杂兵 %d 级：adv_frac = %s，实为 %s" % [x[0], x[1], Bal.v("enemy/adv_frac", 0.0)])
	Contract.disarm()
	Bal.run_over({})


## 真开局（game.tscn，约 12 秒）：降回复的条目第一局就要降到队长自带回复上。12-22 前队长入队比覆盖层早，第一局不降、「再来一局」才降
func _regen_first_run() -> void:
	Bal.run_over({})
	Contract.arm({"medshort": 1})
	var g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	var v: float = float(g.stats.breakdown(&"regen").base)
	Bal.run_over({})   # 撤掉覆盖层再写一遍 = 不带合约的值
	g.squad._apply_leader_regen(g.squad.leader())
	var base: float = float(g.stats.breakdown(&"regen").base)
	check(base > 0.0 and absf(v - base * 0.55) < 1e-4, "医疗短缺：第一局队长自带回复应为 %.3f，实为 %.3f" % [base * 0.55, v])
	g.queue_free()
	await get_tree().process_frame
	Contract.disarm()


func _finish() -> void:
	var g := FakeG.new()
	Contract.arm({"active": 1, "stim": 1})
	Contract.apply(g)
	check(g.contract_lv == 4, "活性 Ⅰ + 刺激 Ⅰ = 4（12-17），实为 %d" % g.contract_lv)
	Contract.finish(g, true)
	var rec := Contract.record()
	check(int(rec.get("top", 0)) == 4, "通关记最高合约等级")
	check(str(rec.get("top_cid", "")) == str(Cfg.character_id) and not rec.has("best"), "通关记最高那局的队长，不再记各队长纪录（12-08 删记录徽记）")
	var r := Contract.take_result()
	check(not r.is_empty() and bool(r.won) and int(r.lv) == 4 and int(r.prev) == 0, "回标题取走待结算的结果")
	check(r.get("squad", []) == ["mizuki", "skadi"], "结果带编队")
	check(not Contract.armed() and Contract.take_result().is_empty(), "取走后收起合约、不再重复结算")
	# 失败：不刷新纪录，但照样有结算
	var g2 := FakeG.new()
	Contract.arm({"active": 2})
	Contract.apply(g2)
	Contract.finish(g2, false)
	check(int(Contract.record().get("top", 0)) == 4, "失败不刷新最高合约等级")
	var r2 := Contract.take_result()
	check(not r2.is_empty() and not bool(r2.won) and int(r2.prev) == 4, "失败也有结算（prev = 之前的最高）")
	# Ⅲ 级逐条解锁（用户 12-06 定）：带这一条 Ⅱ 级通关一次才开；失败不算；别的条目不跟着开
	check(Contract.tier_best("active") == 1 and not Contract.tier_open("boss_hp", 3), "Boss 强化没带过，Ⅲ 仍锁")
	var g4 := FakeG.new()
	Contract.arm({"boss_hp": 2})
	Contract.apply(g4)
	Contract.finish(g4, true)
	Contract.take_result()
	check(Contract.tier_open("boss_hp", 3) and not Contract.tier_open("limit", 2), "带 Boss 强化 Ⅱ 通关后只开它的 Ⅲ")
	# 旧纪录（没有 tier 键）从各队长最佳组合补出来
	var old := Contract.record()
	old.erase("tier")
	old["best"] = {"skadi": {"lv": 9, "date": "12-01", "pick": {"limit": 1}}}
	Contract._save_record(old)
	check(Contract.tier_open("limit", 2) and not Contract.tier_open("boss_hp", 3), "旧纪录兼容：按最佳组合补条目最高级")
	check(not Contract.record().has("best"), "旧纪录的各队长最佳读出时即丢掉")
	# 非合约局：apply 只还原覆盖层，contract_lv = -1
	var g3 := FakeG.new()
	Contract.apply(g3)
	check(g3.contract_lv == -1 and g3.preset == 2, "非合约局不动难度档")
	Bal.run_over({})
	# 排行（§14.2）：等级优先，同级比通关总用时（胜局局终 g.t），短者靠前；只记胜局
	check(Contract.better(31, 700.0, 30, 600.0) and not Contract.better(30, 700.0, 31, 600.0), "等级更高即新纪录")
	check(Contract.better(31, 600.0, 31, 700.0) and not Contract.better(31, 700.0, 31, 600.0), "同级用时更短才算新纪录")
	check(not Contract.better(31, 600.0, 31, -1.0), "旧纪录没有用时：同级不覆盖")
	var sc: int = Contract.score_of(31, 648.4)
	check(sc == 31 * 10000 + 9999 - 649 and Contract.score_lv(sc) == 31 and Contract.score_t(sc) == 649, "排行分 = 等级 × 10000 + (9999 − 秒)，可解码，实为 %d" % sc)
	var js: String = Contract._submit_js(319351)
	check(js.contains("Promise.resolve(toy.isSupport('submitScore')).then(") and js.contains("if(ok){return toy.submitScore({board:1,score:319351})") and not js.contains("&&toy.isSupport('submitScore')"), "交分要等 isSupport 的 Promise 解出 true（docs/439 B2）")
	check(Contract.score_of(31, 500.0) > Contract.score_of(31, 600.0) and Contract.score_of(32, 9000.0) > Contract.score_of(31, 1.0), "同级用时短分高，等级高恒在前")
	# 开榜垫底成绩（用户 12-12）：10 条左右，只显示前五；真人和垫底同分时真人在前，高分真人插到前面
	check(Contract.BOARD_SEED.size() >= 8 and Contract.BOARD_SEED.size() <= 12, "垫底成绩 8–12 条")
	Contract._board_real = []
	var b0: Array = Contract.board_rows(5)
	check(b0.size() == 5 and int(b0[0][1]) >= int(b0[4][1]), "无真人时前五全是垫底且按等级降序")
	var s0: Array = Contract.BOARD_SEED[0]
	Contract._board_real = [["真人甲", Contract.score_of(int(s0[1]), float(s0[2]))], ["真人乙", Contract.score_of(40, 900.0)]]
	var b1: Array = Contract.board_rows(5)
	check(str(b1[0][0]) == "真人乙" and str(b1[1][0]) == "真人甲" and str(b1[2][0]) == str(s0[0]), "高分真人第一，同分真人排在垫底前，实为 %s" % str(b1))
	check(int(b1[0][1]) == 40 and int(b1[0][2]) == 900, "行 = [昵称, 等级, 用时秒]")
	Contract._board_real = []
	Cfg.contract_rec = {}
	var g5 := FakeG.new()
	Contract.arm({"active": 1, "stim": 1})
	Contract.apply(g5)
	g5.t = 690.0
	Contract.finish(g5, true)
	Contract.take_result()
	var g6 := FakeG.new()
	Contract.arm({"active": 1, "stim": 1})
	Contract.apply(g6)
	g6.t = 655.0
	Contract.finish(g6, true)
	var r6 := Contract.take_result()
	check(absf(float(Contract.record().get("top_t", -1.0)) - 655.0) < 0.01 and absf(float(r6.get("prev_t", -1.0)) - 690.0) < 0.01, "同级更快通关刷新纪录用时（11:30 → 10:55）")
	var g7 := FakeG.new()
	Contract.arm({"active": 1, "stim": 1})
	Contract.apply(g7)
	g7.t = 300.0
	Contract.finish(g7, false)
	Contract.take_result()
	check(absf(float(Contract.record().get("top_t", -1.0)) - 655.0) < 0.01, "失败局不进纪录（用时再短也不算）")
	# docs/439 B1：通关用时按击破那一帧（victory_flow.begin 记 clear_t），不按局终时刻——胜利演出期间 g.t 还在走、且可按键跳过
	var g9 := FakeG.new()
	Contract.arm({"active": 1, "stim": 1})
	Contract.apply(g9)
	g9.set_meta("clear_t", 640.0)
	g9.t = 642.7   # 看完演出后的局终时刻
	Contract.finish(g9, true)
	var r9 := Contract.take_result()
	check(absf(float(r9.get("t", -1.0)) - 640.0) < 0.01 and absf(float(Contract.record().get("top_t", -1.0)) - 640.0) < 0.01, "通关用时取击破时刻 640，不取局终 642.7，实为 %s" % r9.get("t", -1.0))
	# 我的纪录（12-15 用户，非 Toy 版主页）：本主题通关局按 score_of 排，失败局不进；旧存档只有 top 时补一条；最多留 RUNS_KEEP 局
	var mr: Array = Contract.my_runs()
	check(mr.size() == 3 and absf(float(mr[0].t) - 640.0) < 0.01 and absf(float(mr[2].t) - 690.0) < 0.01, "我的纪录 = 三局通关按用时排（640 / 655 / 690），失败局不进，实为 %s" % str(mr))
	var mo: Array = Contract.my_runs({"top": 9, "top_t": -1.0, "top_cid": "skadi", "top_date": "12-01"})
	check(mo.size() == 1 and int(mo[0].lv) == 9 and str(mo[0].cid) == "skadi", "旧存档没有 runs：由 top 补一条")
	for k in Contract.RUNS_KEEP + 2:
		var gk := FakeG.new()
		Contract.arm({"active": 1, "stim": 1})
		Contract.apply(gk)
		gk.t = 700.0 + k
		Contract.finish(gk, true)
		Contract.take_result()
	check(Contract.my_runs().size() == Contract.RUNS_KEEP and absf(float(Contract.my_runs()[0].t) - 640.0) < 0.01, "最多留 RUNS_KEEP 局，最好的不被挤掉")
	Bal.run_over({})
	# §14.5 v0.5：S5 测出 < 1 级的条目下板（SHELVED），不再写覆盖层；在板的新条目照常写
	var cd0 := Bal.v("dash/cd", 1.2)
	Contract.arm({"scatter": 1, "burden": 1, "heavy": 2, "limit": 1, "residue": 1, "suppress": 2, "ban_cls": 1, "ult_cap": 2, "spec": 2, "elite": 2, "hunt": 1, "snipe": 2})
	var g8 := FakeG.new()
	Contract.apply(g8)
	check(Bal.v("pickup/no_magnet", 0.0) < 0.5 and Bal.v("pickup/recall_lost", 0.0) > 0.5, "结晶散逸 Ⅰ（12-15）：屏外结晶散逸，磁铁照常掉落")
	check(Bal.v("levelup/ban_medic", 0.0) < 0.5 and Bal.v("levelup/ban_support", 0.0) > 0.5 and Bal.vi("levelup/medic_max", 0) == 1 and Bal.v("levelup/ban_guard", 0.0) < 0.5 and absf(Bal.v("sustain/base_regen_mult", 1.0) - Bal.base_v("sustain/base_regen_mult", 1.0)) < 1e-4, "编制禁令 Ⅰ（v0.8）：禁辅助 + 医疗最多 1 人，回复不变")
	check(Bal.vi("ult/max_casts", 0) == 2 and absf(Bal.v("ult/combo_cd_mult", 1.0) - Bal.base_v("ult/combo_cd_mult", 1.0) * 2.5) < 1e-4, "阻抑 Ⅱ（12-17）：终结技一局 2 次 + 连携冷却 ×2.5")
	check(Bal.vi("enemy/elite_guard", 0) == 0 and Bal.v("enemy/hunt_every", 0.0) == 45.0 and Bal.vi("enemy/hunt_n", 0) == 4 and Bal.vi("enemy/hunt_routes", 0) == 2 and absf(Bal.v("enemy/hunt_hp_mult", 1.0) - 1.8) < 1e-4 and absf(Bal.v("enemy/hunt_pounce_gap", 0.0) - 1.6) < 1e-4 and absf(Bal.v("enemy/snipe_hp_frac", 0.0) - 0.4) < 1e-4 and Bal.v("enemy/snipe_every", 0.0) == 14.0 and absf(Bal.v("enemy/snipe_lock", 0.4) - 0.15) < 1e-4, "精英护卫已下板不生效、猎杀小队 Ⅰ 45 秒 4 名猎手两路、生命 ×1.8、扑击间隔 1.6、狙击压制 Ⅱ 14 秒锁定 0.15 伤害 0.4（12-17）")
	check(Bal.v("enemy/elite_hp_mult", 7.0) == Bal.base_v("enemy/elite_hp_mult", 7.0), "旧精英强化（生命倍率）不再生效")
	check(Bal.v("levelup/ban_mobility", 0.0) > 0.5 and Bal.v("levelup/ban_squad", 0.0) > 0.5 and Bal.vi("levelup/e2_delay_lv", 0) == 4, "专精限制 Ⅱ（12-17）：禁机动 + 协同 + 精二推迟 4 级")
	check(absf(Bal.v("dash/cd", 0.0) - cd0 * 5.0) < 1e-4 and Bal.vi("dash/charge_add", 0) == 1, "负重行军 Ⅰ（v0.7）：每格 6 秒、多一格")
	check(absf(Bal.v("ult/rw_e_mult", 1.0) - 1.0) < 1e-4, "旧阻抑（充能倍率）不再生效")
	check(absf(Bal.v("squad/skill_cd_mult", 1.0) - 1.0) < 1e-4, "删掉的条目（重负）不生效")
	check(absf(Bal.v("contract/final_limit", 0.0) - Bal.base_v("contract/final_limit", 0.0)) < 1e-4, "限时击破已下板（v1.0）不生效")
	check(CD.EXCLUSIVE.is_empty() and CD.max_total("deep_sea") == 67 and CD.max_total("sami") == 56, "12-17 满选 水月 67 / 萨米 56（整体下调，无互斥），实为 %d / %d" % [CD.max_total("deep_sea"), CD.max_total("sami")])
	check(Bal.v("enemy/death_burst", 0.0) < 0.5 and Bal.v("enemy/death_pool", 0.0) > 0.5 and absf(Bal.v("enemy/death_pool_secs", 0.0) - 2.0) < 1e-4, "源石残留 Ⅰ：只留 2 秒伤害区")
	for e in CD.SHELVED:
		check(CD.entry("deep_sea", str(e.id)).is_empty(), "下板条目不在条目板：%s" % e.name)
	Contract.take_result()
	Bal.run_over({})
	check(Bal.v("pickup/range_mult", 1.0) == 1.0, "还原拾取范围倍率")

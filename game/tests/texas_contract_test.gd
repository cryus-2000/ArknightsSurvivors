extends Node
## 新契约「只填 json」试点（docs/108 §9.1，德克萨斯）：帧条不变，只在 json 写 sprites.skills / extra_sprites。
##   godot --headless --path game res://tests/texas_contract_test.tscn -- --regression --balance --seed=1 --op=texas
## 校验：数据契约零错误；S1 / S2 单条与原来相同；S3 起手播 s3_start → 持续期站立播 idle、移动播 run → 结束播剑雨收势 → 回普通状态；
## 冲刺按进度换播（native_motion：普攻 attack 2–7、技能 s3_dash、回马剑等待 / 反冲 back_native）；
## S2 永久技能由生命周期默认绑定（后台、permanent）。全部通过时打印 "TEXAS CONTRACT failures=0"。

const Ch = preload("res://scripts/characters/character.gd")
const C = preload("res://scripts/characters/operator_contract.gd")
const DT := 1.0 / 60.0

var game: Node
var frames := 0
var n := 0
var fails := 0


func _ready() -> void:
	game = load("res://game.tscn").instantiate()
	add_child(game)


func _process(_d: float) -> void:
	frames += 1
	if frames != 5:
		return
	set_process(false)
	game.set_process(false)
	var d: Dictionary = Ch.load_def("texas")
	ok(Ch.validate_operator("texas", d) and C.errors(d).is_empty(), "德克萨斯 json 通过契约校验")
	var o = game.squad.get_op("texas")
	ok(o != null, "德克萨斯在编队里（--op=texas）")
	if o != null:
		test_s1(o)
		test_s3(o)
		test_s2(o)
		test_leader_charges()
		test_dash(o)
		test_storm(o)
		test_rift(o)
		test_gate(o)
		test_leader_dash(o)
	print("%d checks, %d failed" % [n, fails])
	print("TEXAS CONTRACT failures=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func ok(cond: bool, what: String) -> void:
	n += 1
	if not cond:
		fails += 1
		printerr("FAIL: ", what)


func kind(o) -> String:
	return str(o.anim_state().get("kind", ""))


## 推进 t 秒；vel ≠ 0 时每帧把目标往前挪（主控 follow 把 pos 设成目标，速度由位移算）
func step(o, t: float, vel := Vector2.ZERO) -> void:
	for i in int(round(t / DT)):
		o.follow(DT, o.pos + vel * DT)


func settle(o) -> void:
	o.s_t = [0.0, 0.0, 0.0]
	step(o, 1.0)


func test_s1(o) -> void:
	o.start_skill(Vector2.INF, 0)
	ok(o.sq_ph == 0 and o.act_anim == "skill", "S1 单条 anim = skill，不进序列")
	ok(absf(o.attack_t - 7.0 / 12.0) < 0.002 and absf(o.fire_t - 3.5 / 12.0) < 0.002, "S1 窗口 / 出手与原单条相同（7 帧 12fps，f3 中点）")
	settle(o)


func test_s3(o) -> void:
	o.start_skill(Vector2.INF, 2)
	ok(o.sq_ph == 1 and o.act_anim == "s3_start" and kind(o) == "s3_start", "S3 进序列起手段，播 s3_start（10-20 换 64 画布）")
	ok(absf(o.attack_t - 7.0 / 12.0) < 0.002 and absf(o.fire_t - 3.5 / 12.0) < 0.002, "S3 起手窗口与原单条相同")
	step(o, 0.7)
	ok(o.skill_active_left(2) > 0.0 and o.sq_ph == 2 and kind(o) == "idle", "S3 持续期站立：循环播 idle")
	step(o, 0.5, Vector2(240, 0))
	ok(o.sq_ph == 2 and kind(o) == "run", "S3 持续期移动：播 run")
	step(o, 0.5)
	o.s_t[2] = 0.0
	step(o, 0.05)
	ok(o.sq_ph == 3 and kind(o) == "skill", "S3 结束：收势播剑雨（skill 后 6 帧）")
	step(o, 0.6)
	ok(o.sq_ph == 0, "S3 收势播完，序列退出")
	ok(kind(o) in ["idle", "run"], "S3 结束回普通待机 / 跑步")


func test_s2(o) -> void:
	o.start_skill(Vector2.INF, 1)
	step(o, 1.0)
	var st: Array = o.skill_effect_status(1)
	ok(o.perm_on[1] and not st.is_empty() and st[0].unit == "permanent" and st[0].background, "S2 永久：生命周期默认绑定为后台 permanent")
	ok(not o.skills_occupied(), "S2 永久不占用技能通道")


## 方案 A「阻挡」（10-24 用户拍板，取代疾刃三连）：拔刀命中里离她最近的两名被阻挡（精英减半 / Boss 免疫沿用 st.stun）；
## 每第 4 次出手改为骤雨（replace + no_combo + 三个 delay 的追加段，360° 连斩 4 下）；没有敌人照常拔刀。
## 钉剑挂在阻挡上（精一起定住延长）、余像挂在骤雨第一下（精二起前方留下残像）
func test_storm(o) -> void:
	var g = game
	for e in g.enemies: e.dead = true
	g.enemies.clear()
	o.s_t = [0.0, 0.0, 0.0]
	o.no_attack = false
	o.attack_t = 0.0
	o.fire_t = -1.0
	o.tx.erase("dash")
	o.pos = g.ppos
	o.elite = 0
	o.refresh_stats()
	g.enemies_sys.build_grid()
	ok(o._replace_trig(4).is_empty(), "骤雨：场上没有敌人 → 第 4 次出手照常拔刀（不 replace）")
	var es: Array = []
	for dx in [50, 80, 105]:
		var e1: Dictionary = g.spawner.spawn_enemy("stone", g.ppos + Vector2(dx, 0))
		e1.hp = 100000.0
		e1.max_hp = e1.hp
		e1.spd = 0.0
		es.append(e1)
	g.enemies_sys.build_grid()
	ok(not o._replace_trig(4).is_empty() and bool(o._replace_trig(4).no_combo), "骤雨：普攻范围内有敌人 → 第 4 次出手 replace（no_combo）")
	ok(o._replace_trig(1).is_empty() and o._replace_trig(2).is_empty() and o._replace_trig(3).is_empty() and o._replace_trig(5).is_empty() and not o._replace_trig(8).is_empty(), "骤雨：只在第 4 / 8 … 次出手")
	var storm_do: Array = o.B.trait[1].do
	for el in [0, 1, 2]:
		o.elite = el
		o.refresh_stats()
		for e in es:
			e.stun = 0.0
			e.hp = e.max_hp
			e.pos = g.ppos + Vector2([50, 80, 105][es.find(e)], 0)
		g.enemies_sys.build_grid()
		o.pos = g.ppos
		o.tx["trails"] = []
		o._exec_list([o.B.attack])
		var st: Array = es.map(func(e): return float(e.get("stun", 0.0)))
		var want := 0.4 if el < 1 else 0.7
		ok(st[0] > 0.0 and st[1] > 0.0 and st[2] == 0.0 and absf(st[0] - want) < 0.05, "阻挡：精英 %d 拔刀只定住离她最近的两名，时长 %.2f（实得 %s）" % [el, want, str(st)])
		o.tx["trails"] = []
		o._exec_list(storm_do)
		var trails: int = o.tx.get("trails", []).size()
		ok((trails > 0) == (el >= 2), "余像：精英 %d 骤雨出手 → %s（残像 %d 道）" % [el, "留残像" if el >= 2 else "没有残像", trails])
	# 四下：追加段 delay 0.2 / 0.4 / 0.6 各一次，入排队列
	o.elite = 0
	o.refresh_stats()
	o.pending.clear()
	o.atk_n = 3
	o.cd = 0.0
	o._release()
	ok(o.atk_n == 4 and o.pending.size() == 3 and absf(float(o.pending[0].t) - 0.2) < 0.0001 and absf(float(o.pending[2].t) - 0.6) < 0.0001, "骤雨：第 4 次出手排了三个追加斩（0.2 / 0.4 / 0.6 秒），没有接回马剑（排队 %d 个）" % o.pending.size())
	for e in es: e.dead = true


## 剑雨滂沱·次元斩（10-24 用户定）：技能期间普攻换成它——出手排好 5 道斩，本体逻辑位置不动，到点依次判定、留刀痕，序列结束本体现身
func test_rift(o) -> void:
	var g = game
	for e in g.enemies: e.dead = true
	g.enemies.clear()
	o.elite = 0
	o.refresh_stats()
	o.tx.erase("dash")
	o.tx.erase("rift")
	o.tx["scars"] = []
	o.pos = g.ppos
	var p0: Vector2 = o.pos
	o.s_t = [0.0, 0.0, 8.0]
	var es: Array = []
	for k in 3:
		var ce: Dictionary = g.spawner.spawn_enemy("stone", g.ppos + Vector2(70.0 + 40.0 * k, -20.0 + 20.0 * k))
		ce.hp = 100000.0
		ce.max_hp = ce.hp
		ce.spd = 0.0
		es.append(ce)
	g.enemies_sys.build_grid()
	ok(not o._replace_trig(1).is_empty() and str(o._replace_trig(1).do[0].get("_tag", "")) == "verb.rift_slash", "次元斩：S3 期间每次普攻 replace 成 verb.rift_slash")
	ok(o._replace_trig(4).do[0].get("_tag", "") == "verb.rift_slash", "次元斩：S3 期间第 4 次也是次元斩（骤雨让位）")
	o._exec_list(o._replace_trig(1).do)   # 按 replace 触发取次元斩，不写死 trait 下标（10-25 队友短突进删后下标会变）
	ok(o.tx.has("rift") and int(o.tx.rift.n) == 5, "次元斩：出手排了 5 刀")
	for i in 200:
		o.update(DT)
	var hurt: int = es.filter(func(e): return e.hp < e.max_hp).size()
	ok(hurt >= 1, "次元斩：路径上的敌人受伤（%d / 3 个）" % hurt)
	ok(o.pos.distance_to(p0) < 1.0, "次元斩：本体逻辑位置不动")
	ok(not o.tx.has("rift"), "次元斩：序列结束，本体现身")
	ok(o.tx.get("scars", []).size() == 5, "次元斩：3 名敌人轮着斩满 5 刀、都留刀痕（%d 道）" % o.tx.get("scars", []).size())
	o.s_t = [0.0, 0.0, 0.0]
	o.tx["scars"] = []
	for e in es: e.dead = true


## 自动技能需要敌人（10-23）：剑雨（S1）技力满了，没有敌人不放、技力保留；有敌人才放
func test_gate(o) -> void:
	var g = game
	for e in g.enemies: e.dead = true
	g.enemies.clear()
	g.enemies_sys.build_grid()
	o.elite = 0
	o.refresh_stats()
	o.s_t = [0.0, 0.0, 0.0]
	o.perm = [false, false, false]
	o.pos = g.ppos
	o.sp = [o.sp_need(0) + 1.0, 0.0, 0.0]
	ok(o.charge_skills(DT) == -1, "剑雨：技力满、没有敌人 → 不放")
	ok(o.sp[0] >= o.sp_need(0), "剑雨：没敌人时技力保留满格（%.1f / %.1f）" % [o.sp[0], o.sp_need(0)])
	var e1: Dictionary = g.spawner.spawn_enemy("stone", g.ppos + Vector2(100, 0))
	e1.hp = 100000.0
	e1.max_hp = e1.hp
	e1.spd = 0.0
	g.enemies_sys.build_grid()
	ok(o.charge_skills(DT) == 0, "剑雨：射程内有敌人 → 放")
	e1.pos = g.ppos + Vector2(400, 0)
	g.enemies_sys.build_grid()
	ok(o.charge_skills(DT) == -1, "剑雨：敌人在射程（130）外 → 不放")
	e1.dead = true
	o.sp = [0.0, 0.0, 0.0]


## 专属冲刺与天赋「战术快递」（12-31 补回，docs/465 §6）：队长按下冲刺时——
## 她当队长：精零是「冲刺斩」、精一起是「战术快递」，都只扫队长冲过的那段路，她自己不另外位移；她当队友：精一起沿同一方向自己冲一段，精零不动。
## 路上放 3 名敌人：队友技力 精零 +hit_sp，精一起 +talent_sp + talent_many_sp
func test_leader_dash(o) -> void:
	var g = game
	var mate = g.squad.add("siege", false)
	ok(mate != null, "加一名队友看技力")
	if mate == null:
		return
	var bs: Dictionary = o.def.base
	var sp1: float = float(bs.talent_sp) + float(bs.talent_many_sp)
	for c in [[true, 0, "冲刺斩", float(bs.hit_sp)], [true, 1, "战术快递", sp1], [false, 1, "战术快递", sp1], [false, 0, "", 0.0]]:
		var who: String = "%s · 精%s" % ["队长" if c[0] else "队友", ["零", "一"][c[1]]]
		for e in g.enemies: e.dead = true
		g.enemies.clear()
		for dx in [45.0, 70.0, 95.0]:
			var e1: Dictionary = g.spawner.spawn_enemy("stone", g.ppos + Vector2(dx, 0))
			e1.hp = 100000.0
			e1.max_hp = e1.hp
			e1.spd = 0.0
		g.enemies_sys.build_grid()
		o.is_leader = c[0]
		o.elite = c[1]
		o.refresh_stats()
		o.s_t = [0.0, 0.0, 0.0]
		o.sp = [0.0, 0.0, 0.0]
		o.cd = 99.0   # 不出普攻，只看冲刺
		o.attack_t = 0.0
		o.fire_t = -1.0
		o.pos = g.ppos
		mate.sp = [0.0, 0.0, 0.0]
		g.dmg_out.erase("冲刺斩")
		g.dmg_out.erase("战术快递")
		g.dash_dir = Vector2.RIGHT
		g.dash_t = 0.0
		o.update(DT)
		g.dash_t = 0.18
		var from: Vector2 = o.pos
		for i in 40:
			if c[0]:
				g.ppos += Vector2.RIGHT * (8.0 if i < 11 else 0.0)
				o.pos = g.ppos
			g.dash_t = maxf(0.0, g.dash_t - DT)
			o.update(DT)
		for s in ["冲刺斩", "战术快递"]:
			var dmg: float = float(g.dmg_out.get(s, 0.0))
			ok((dmg > 0.0) == (s == c[2]), "%s 冲刺：「%s」%s（%.0f）" % [who, s, "打出伤害" if s == c[2] else "不出手", dmg])
		ok(absf(float(mate.sp[0]) - float(c[3])) < 0.001, "%s 冲刺：队友技力 +%.2f 秒（实得 %.2f）" % [who, c[3], mate.sp[0]])
		if not c[0]:
			ok(absf(o.pos.x - from.x) > 100.0 if c[1] == 1 else o.pos == from, "%s：%s（位移 %.0f）" % [who, "沿同一方向冲一段" if c[1] == 1 else "不跟着冲", o.pos.x - from.x])
	o.is_leader = true
	g.squad.remove("siege")


## 冲刺换播（10-20，docs/108 §3.5）：伪造一次冲刺 / 回马剑等待，只看画面槽与帧，不推进玩法
func test_dash(o) -> void:
	var tags := {"basic": ["basic"], "skill": ["skill"], "reverse": ["follow_up"]}
	var want := {"basic": ["attack", 2, 7], "skill": ["s3_dash", 0, 7], "reverse": ["back_native", 3, 7]}
	for k in tags:
		var b := {"aim": "reverse" if k == "reverse" else "nearest", "tags": tags[k]}
		for t in [0.0, 0.43]:
			o.tx["dash"] = {"b": b, "t": t, "dur": 0.24, "hold": 0.2}
			var st: Dictionary = o.anim_state()
			var w: Array = want[k]
			var fr: int = int(w[1]) if t == 0.0 else int(w[2])
			ok(str(st.get("kind", "")) == w[0] and int(st.get("frame", -1)) == fr, "冲刺 %s 进度 %.2f：播 %s 第 %d 帧（实得 %s %d）" % [k, t, w[0], fr, st.get("kind", ""), st.get("frame", -1)])
		o.tx.erase("dash")
	o.tx["queue"] = [{"t": 0.3, "t0": 0.3, "do": [{"_tag": "shape.dash_line", "aim": "reverse"}], "ctx": {}}]
	var sw: Dictionary = o.anim_state()
	ok(str(sw.get("kind", "")) == "back_native" and int(sw.get("frame", -1)) == 0, "回马剑等待开始：back_native 第 0 帧")
	o.tx["queue"] = []


## 队长冲刺自带 2 次充能、距离略短（10-29 用户）
func test_leader_charges() -> void:
	ok(game.dash_max() == 2, "德克萨斯当队长：冲刺自带 2 次充能（实得 %d）" % game.dash_max())
	var full: float = float(game.Bal.v("dash/dist", 107.0))
	ok(absf(game.dash_dist() - full * 0.88) < 0.5, "德克萨斯当队长：冲刺距离 ×0.88（%.1f / %.1f）" % [game.dash_dist(), full])

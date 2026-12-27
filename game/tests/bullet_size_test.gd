extends Node
## 弹体画出来不小于判定（用户 12-23「弹幕的大小得和谐，不要比例很奇怪」）：逐只 Boss、逐幕跑真实 AI 并逐招点名，每一步把场上每颗 Boss 弹「画出来的半宽」和「判定半径」对一遍，
## 半宽小于判定 = 没碰到画面就掉血，报失败。只管 render/boss_bullet_draw.gd 画的弹（mine() 为真的）；带自己贴图的（骑士冰屑、偏执泡影泡膜）不在这里。
##   godot --headless --path game res://tests/bullet_size_test.tscn -- [--only=izumik,ishar] [--secs=12] [--gap=2.5] [--table] [--trace] [--theme=sami]
## 双王（khan+lion）跑五段：三幕，加决胜两段（倒下一位，量剩下那位）；没量到该量的那一段也算失败。
## --table = 把每种弹的弹形 / 画多大 / 判定都打出来（写文档、改档位时用）；--trace = 每半秒打一行正在放什么。全部通过时打印 "BULLET SIZE failures=0"。
const Bal = preload("res://scripts/core/balance.gd")
const DT := 1.0 / 30.0
const TYPES := ["path", "bishop", "bishop+archon", "bishop+immortal", "archon+immortal", "iberia", "carmen", "izumik", "ishar", "paranoia", "knight_boss"]   # a+b = 接潮双人（合招才放弹）
const TWIN := "khan+lion"
const EPS := 0.51          # 世界像素：不到一格的取整误差不算
var g
var bbd
var boss: Dictionary
var failures := 0
var secs := 12.0
var gap := 2.5
var table := false
var trace := false
var rows := {}             # "类型|弹形|R|r" → {half, len, hit, n, moves}
var other := {}            # 不归这套画法的弹：类型 → 颗数
var _sz := {}              # 弹形格 → [半宽, 半长]（世界像素，含深色描边，不含光晕）


func _ready() -> void:
	var types: Array = TYPES.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): types = Array(a.substr(7).split(","))
		if a.begins_with("--secs="): secs = float(a.substr(7))
		if a.begins_with("--gap="): gap = float(a.substr(6))
		if a == "--table": table = true
		if a == "--trace": trace = true
	Cfg.character_id = "mizuki"
	AudioServer.set_bus_mute(0, true)
	g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.set_process(false)
	g.state = g.S.PLAY
	g.mode = g.Mode.PLAY
	g.panel.hide()
	g.zone_frozen = true
	g.zone_state = 3
	g.zone_c = Vector2.ZERO
	g.zone_next_c = Vector2.ZERO
	g.zone_r = 650.0
	g.zone_next_r = 650.0
	bbd = g.world.bbv2
	for t in types:
		var acts: int = 3 if g.spawner.is_final_boss_type(str(t).get_slice("+", 0)) else 2
		if str(t) == TWIN:
			acts = 5
		for act in acts:
			_run(str(t), act)
			await get_tree().process_frame
	_report()
	print("BULLET SIZE failures=%d" % failures)
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures > 0 else 0)


func _run(kind: String, act: int) -> void:
	g.t = 100.0
	g.warns.clear()
	g.enemies.clear()
	g.fx.clear()
	g.ebullets.clear()
	g.bai.finals.hazards.clear()
	g.bai.token_owner = null
	g.rng.seed = 271027 + act
	g.rng_enemy.seed = 271027 + act
	seed(271029 + act)
	g.bosses = []
	for one in kind.split("+"):
		var e: Dictionary = g.spawner.new_enemy(one, Vector2(-80 * g.bosses.size(), 40 * g.bosses.size()))
		e.age = 20.0
		g.enemies_sys.admit(e)   # 走正式登记：双王按编号互相找，直接 append 的话第二帧起都以为对方倒下了
		g.bosses.append(e)
	boss = g.bosses[0]
	if g.bosses.size() > 1:
		boss.partner = g.bosses[1]
		g.bosses[1].partner = boss
	g.boss = boss
	if g.spawner.is_final_boss_type(boss.type):
		g.final_boss = boss
	for e in g.bosses:
		if act > 0 or e.type in ["ishar", "izumik"]:
			g.bai.setup_preview_phase2(e)
		if act > 0:
			e.gates_passed = mini(act, 2)
			g.bai.boss(e.type).on_gate(e)
		e.invuln = false
		e.friendly = false
	var moves: Array = []   # [放招的那位, 招名]
	for e in g.bosses if kind == TWIN else [boss]:
		var h = g.bai.boss(e.type)
		if h != null and act < 3:   # 决胜只有四样招，让它自己挑
			moves.append_array(h.demo_moves(e).map(func(n): return [e, str(n)]))
	var every := int(gap / DT)   # 每隔 gap 秒点名放一招，其余时间走正式 AI：招招都量得到
	var lead: int = int(3.2 / DT) if kind == TWIN else 0   # 双王先演完开场对撞（位置每帧写死）
	var n_step: int = int(18.0 / DT) if act >= 3 else lead + maxi(int(secs / DT), every * (moves.size() + 1))
	for i in n_step:
		var k: int = i - lead
		if k >= 0 and k % every == every / 2 and k / every < moves.size():
			var c: Dictionary = moves[k / every][0]
			g.bai.boss(c.type).force_move(c, moves[k / every][1], (g.ppos - c.pos).normalized(), c.pos.distance_to(g.ppos))
		if act >= 3 and i == 2:   # 两位已经互相认上：3 = 可汗倒下，4 = 路加倒下，剩下那位定格 3 秒后开打
			g.bosses[act - 3].dead = true
			g.enemies = g.enemies_sys.sweep_dead(g.enemies)
			boss = g.bosses[4 - act]
		g.invuln = 999.0
		g.ppos = Vector2.from_angle(PI * 0.15 + i * DT * 105.0 / 260.0) * Vector2(260.0, 220.0)
		g.t += DT
		for e in g.bosses:
			e.hp = e.maxhp * [0.8, 0.55, 0.3][mini(act, 2)]
			e.stun = 0.0
		g.enemies_sys.build_grid()
		g.enemies_sys.update(DT)
		g.shots.step(DT)
		g.tele.update_warns(DT)
		g.enemies_sys.update_status(DT)
		g.vfx.update(DT)
		g.fx = g.fx.filter(func(f): return f.life > 0.0)
		g.ebullets = g.ebullets.filter(func(b): return b.life > 0.0)
		for b in g.ebullets:
			_measure(b, kind, act)
		if trace and i % 15 == 0:
			print("TRACE %s %d幕 %.1fs 招 %s 弹 %d 破绽 %.1f 引导 %.1f 无敌 %s 昏 %s" % [kind, act + 1, i * DT, str(boss.get("move_name", "")), g.ebullets.size(), float(boss.get("break_t", 0.0)), float(boss.get("channel", 0.0)), str(boss.get("invuln", false)), str(boss.get("coma", false))])
	if kind == TWIN and bool(boss.get("decisive", false)) != (act >= 3):
		failures += 1
		print("FAIL 双王第 %d 段没量到该量的：%s 决胜 = %s" % [act + 1, boss.type, str(boss.get("decisive", false))])


func _measure(b: Dictionary, kind: String, act: int) -> void:
	if not b.get("boss", false):
		return
	var t: String = str(b.get("src_type", ""))
	if not bbd.mine(b):
		other[t] = int(other.get(t, 0)) + 1
		return
	if b.vel.length_squared() <= 0.0 and float(b.get("hold", 0.0)) > 0.0:
		return   # 显形期还不伤人
	var kr = b.get("_bv2k")   # 和 draw() 同一口径：第一次画时定下来、之后不变
	if kr == null:
		kr = bbd._kind(t, b)
		b["_bv2k"] = kr
	var hit: float = g.shots.hit_r(b)
	var s: Array = _size(t, str(kr[0]), float(kr[1]))
	var key: String = "%s|%s|%.2f|%.2f" % [t, kr[0], kr[1], b.r]
	if not rows.has(key):
		rows[key] = {"t": t, "sh": kr[0], "R": float(kr[1]), "r": float(b.r), "half": s[0], "len": s[1], "hit": hit, "n": 0, "moves": {}}
	var w: Dictionary = rows[key]
	w.n = int(w.n) + 1
	w.hit = maxf(float(w.hit), hit)
	var mv: String = str(b.get("izu", b.get("kind", "")))
	w.moves["%d幕 %s" % [act + 1, mv if mv != "" else str(boss.get("move_name", ""))]] = true


## 一格弹体图的半宽（垂直于飞行方向）/ 半长，世界像素；只数不透明的（弹体 + 深色描边），光晕、曳光尾、碎光不算
func _size(t: String, sh: String, R: float) -> Array:
	var k: String = "%s|%s|%.2f" % [t, sh, R]
	if _sz.has(k):
		return _sz[k]
	var im: Image = bbd._make(t, sh, R, 0, 0)[0]
	var x0 := 9999
	var x1 := -1
	var y0 := 9999
	var y1 := -1
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a >= 0.9:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	_sz[k] = [(y1 - y0 + 1) * 0.5 * bbd.PX, (x1 - x0 + 1) * 0.5 * bbd.PX]
	return _sz[k]


func _report() -> void:
	var ks: Array = rows.values()
	ks.sort_custom(func(a, b): return a.half / a.hit < b.half / b.hit if a.t == b.t else a.t < b.t)
	for w in ks:
		var bad: bool = float(w.half) + EPS < float(w.hit)
		if bad:
			failures += 1
		if bad or table:
			print("%s %s %s R%.2f 画 %.0f×%.0f 判定直径 %.0f（r %.1f）比 %.2f 次 %d ｜ %s" % ["FAIL 画得比判定小" if bad else "  ", w.t, w.sh, w.R, w.half * 2.0, w.len * 2.0, w.hit * 2.0, w.r,
				w.half / w.hit, w.n, "、".join(w.moves.keys().slice(0, 9))])
	# 战斗里只贴图、不现算（docs/453 §7）：实战用到的每一种大小都得在烘好的图集里
	# （连同碎开的小块、溅开的帧、脚下的影子；缺了也能画，只是出现的那一帧要现算）
	var cells := {}
	for w in ks:
		if not cells.has(w.t):
			cells[w.t] = bbd._new_atlas(w.t).cells
		var miss := {}
		for q in bbd.needs(w.t, [[w.sh, w.R]]):
			if not cells[w.t].has(bbd._key(q[0], q[1], q[2], q[3], false)):
				miss["%s %.1f" % [q[0], q[1]]] = true
		if not miss.is_empty():
			failures += 1
			print("FAIL 没有预先烘好：%s [\"%s\", %.1f] → %s（加进 bullet_atlas_test 的 USE 再重烘）" % [w.t, w.sh, w.R, "、".join(PackedStringArray(miss.keys()))])
	if table:
		print("不归这套画法的弹：", other)

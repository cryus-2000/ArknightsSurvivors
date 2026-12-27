extends Node
## Boss 出招动作跟着预警走（用户 12-23「这种细节也得注意，在所有的boss设计里面」；render/boss_pose.gd，docs/452 §3）：逐只 Boss、逐幕跑真实 AI 并逐招点名，
## 每一步记下身体画的是哪一格，再和真正打出来的时刻对三件事：
##   准时 = 打出来前后 0.1 秒内身体到了出手格；不抢拍 = 更早的时候没有先到出手格；不重播 = 打完以后没有退回起手格
## 两下挨得太近（< BossPose.CHAIN）按设计停在打出去的姿势里，不查；昏迷 / 无敌 / 变身中不查。眩晕、破绽、阶段护盾里招照打，身体也要跟（另有一轮每 3 秒晕 0.8 秒）。
## 另查：表里写的帧条都登记过、格号在范围里、贴图读得到；登场前的预读会把它们读完（连白剪影），不留到起手那一帧；开关关着时一个字段都不写。
##   godot --headless --path game res://tests/boss_pose_test.tscn -- [--only=path,bishop+archon] [--secs=10] [--gap=2.4] [--table] [--theme=sami]
## 全部通过时打印 "BOSS POSE failures=0"。
const Bal = preload("res://scripts/core/balance.gd")
const A = preload("res://scripts/art.gd")
const D = preload("res://scripts/data.gd")
const BossPose = preload("res://scripts/render/boss_pose.gd")
const DT := 1.0 / 30.0
const OWN := ["will", "cresson", "lead", "vine", "vine2", "shaman", "shaman2", "blade", "wanderer", "knight_boss", "path", "bishop", "archon", "immortal"]   # 每招自己点名动作的：总开关关着也要准
const TYPES := {
	"deep_sea": ["bishop+archon", "path", "bishop+immortal", "archon+immortal", "iberia", "carmen", "izumik", "ishar", "paranoia", "knight_boss"],
	"sami": ["blade", "wanderer", "shaman", "shaman2", "vine", "vine2", "will", "lead", "cresson", "khan+lion", "lion+khan"],
}
const TWINS := ["khan+lion", "lion+khan"]   # 双王多跑一段决胜：倒下后写的那位，量剩下那位
var g
var failures := 0
var secs := 10.0
var gap := 2.4
var table := false
var recs := {}    # Boss id → [[时刻, 帧条, 格, 查不了的原因], …]
var hits := {}    # Boss id → [{t, l 时间表, wind 起手多长（0 = 没有起手）, own 脚本点名的, n 招名}, …]
var tally := {}   # 类型 → [准时查了几下, 不抢拍, 不重播]


func _ready() -> void:
	var theme := "deep_sea"
	var types: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--theme="): theme = a.substr(8)
		if a.begins_with("--only="): types = Array(a.substr(7).split(","))
		if a.begins_with("--secs="): secs = float(a.substr(7))
		if a.begins_with("--gap="): gap = float(a.substr(6))
		if a == "--table": table = true
	var all := types.is_empty()
	if all:
		types = TYPES[theme]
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
	var own: bool = types.size() == 1 and types[0] in OWN
	Bal.run_over({"render/boss_pose_sync": 0.0})
	_run(types[0], 0, 6.0)
	_ck(g.bosses.all(func(e): return (str(e.type) in OWN) == (e.has("struck") or e.has("pose_q"))), "开关关着：不写 struck / pose_q（自己点名动作的照写）")
	_prefetch(theme, false)
	Bal.run_over({} if own else {"render/boss_pose_sync": 1.0})
	_prefetch(theme, true)
	_static(theme)
	for t in types:
		var acts: int = 3 if g.spawner.is_final_boss_type(str(t).get_slice("+", 0)) else 2
		if str(t) in TWINS:
			acts = 4
		for act in acts:
			_run(str(t), act, secs if act < 3 else maxf(secs, 24.0))
			if str(t) in TWINS:
				_ck(bool(g.bosses[0].get("decisive", false)) == (act == 3), "%s 第 %d 段量的是该量的那一段" % [t, act + 1])
			_check(act)
			await get_tree().process_frame
		_run(str(t), 0, secs, 0.8)
		_check(0)
		await get_tree().process_frame
	_states(theme, own)
	for k in tally:
		print("  %s：准时 %d 下、不抢拍 %d 下、不重播 %d 下" % [k, tally[k][0], tally[k][1], tally[k][2]])
		_ck(tally[k][0] >= 3, "%s 至少查到 3 下出手" % k)
	Bal.run_over({})
	print("BOSS POSE failures=%d" % failures)
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures > 0 else 0)


func _ck(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", what)


## 登场前的预读（spawner 提前 10 / 30 秒调 prefetch_enemy）：出招专用的帧条也在里面；开关关着不多读
func _prefetch(theme: String, on: bool) -> void:
	g._pf_q.clear()
	for kind in TYPES[theme]:
		for one in str(kind).split("+"):
			g.prefetch_enemy(str(D.ENEMIES[one].tex))
	_ck(on or not g._pf_q.any(func(it): return it[0] == "strip"), "开关关着：预读不多读出招帧条")
	if not on or theme != "deep_sea":
		g._pf_q.clear()
		return
	for i in 600:
		g._prefetch_step()
	_ck(g._pf_q.is_empty(), "预读队列走得完")
	for tb in BossPose.STRIP:
		if tb == "e_knight" and str(D.ENEMIES.knight_boss.tex) != tb:
			continue   # 旧身体：开关 boss/knight_canon 关掉才用，不提前读
		if str(tb).begins_with("e_ishar") and str(D.ENEMIES.ishar.tex) == "e_skad":
			continue   # 同上，boss/ishar_canon
		if tb == "e_izumik" and str(D.ENEMIES.izumik.tex) != tb:
			continue   # 同上，boss/izumik_canon
		if str(tb).begins_with("e_saint") and str(D.ENEMIES.carmen.tex) == "e_udga":
			continue   # 同上，boss/saint_canon
		if tb == "e_path" and str(D.ENEMIES.path.tex) != tb:
			continue   # 同上，boss/path_canon
		if tb in ["e_archon", "e_immortal"]:
			continue   # 同上，boss/tide_canon（这两条只有出手格，没有专用帧条）
		if not BossPose.on() and not str(tb).begins_with("e_donq") and not str(tb).begins_with("e_skad") and tb != "e_izu" and not str(tb).begins_with("e_sy") and not str(tb).begins_with("e_udg"):
			continue   # 只查他一只：总开关关着，别的 Boss 不读
		for v in BossPose.STRIP[tb].values():
			var strip: String = tb + "_" + str(v[0] if v is Array else v)
			_ck(g.tex.get(strip) != null and (g.tex.get(strip + "_white") != null or g.lazy_white), "登场前预读到 %s 和它的白剪影" % strip)


## 表本身：写到的帧条都在，格号不越界
func _static(theme: String) -> void:
	for tb in BossPose.STRIP:
		if (str(tb).begins_with("e_donq") or str(tb).begins_with("e_skad") or str(tb).begins_with("e_udg") or tb == "e_izu" or str(tb).begins_with("e_sy")) and theme != "deep_sea":
			continue   # 骑士、伊莎玛拉的新帧条只登记在水月主题里
		for k in BossPose.STRIP[tb]:
			var v = BossPose.STRIP[tb][k]
			var strip: String = tb + "_" + str(v[0] if v is Array else v)
			_ck(not A.enemy_redraw(strip).is_empty() and g.world._lazy_tex(strip) != null, "STRIP 里的 %s 有登记、贴图读得到" % strip)
	for strip in BossPose.CUT:
		if strip.begins_with("e_sami_") and theme != "sami":
			continue
		var rd: Dictionary = A.enemy_redraw(strip)
		var c: Array = BossPose.CUT[strip]
		_ck(not rd.is_empty() and int(c[0]) < int(rd.get("frames", 0)) and int(c[1]) <= int(c[0]) and int(c[1]) >= 0, "CUT 里的 %s %s 在帧数以内" % [strip, str(c)])


## 几种特殊状态各摆一次：还会打出来的跟到底，不会打出来的不举
func _states(theme: String, own: bool) -> void:
	var at := func(e: Dictionary) -> String:
		return str(g.world.boss_pose_now(e).get("name", ""))
	for kind in ["archon", "iberia", "carmen", "ishar", "knight_boss", "izumik"] if theme == "deep_sea" else (["will"] if own else ["blade", "vine", "will", "khan", "shaman"]):
		var e: Dictionary = _fresh(kind, 1)
		var tb: String = BossPose.base(e)
		var w: Dictionary = g.tele.warn(e, "circle", 1.0, {"pos": g.ppos, "r": 60.0, "act": "shot", "name": "试招", "dmg": 1.0})
		w.t = 0.8
		var up: String = at.call(e)
		_ck(up.begins_with(tb + "_"), "%s 预警在走：举着（%s）" % [kind, up])
		for st in [["stun", 0.6], ["gate_hold", true], ["break_t", 2.0]]:
			var was = e.get(st[0])
			e[st[0]] = st[1]
			_ck(at.call(e) == up, "%s %s 里招照打，手不放下（%s）" % [kind, st[0], at.call(e)])
			w.act = "final_attack"
			_ck((at.call(e) != "" and not str(at.call(e)).ends_with("_droop") and not str(at.call(e)).ends_with("_daze")) == (st[0] == "gate_hold"), "%s %s 里公共大招作废就不举（%s）" % [kind, st[0], at.call(e)])
			w.act = "shot"
			e[st[0]] = was
		e.stun = 0.1
		w.act = "final_attack"
		_ck(at.call(e) != "", "%s 打出来以前就醒了：公共大招照举" % kind)
		w.act = "shot"
		e.stun = 0.0
		w.lock = false
		w.dur = 3.0
		_ck(at.call(e) == "", "%s 不锁身体的招还早着：照常走路（%s）" % [kind, at.call(e)])
		w.dur = 1.0
		_ck(at.call(e) == up, "%s 不锁身体的招临出手：举" % kind)
		g.warns.clear()
		_ck(at.call(e) == "", "%s 没有招：不动" % kind)
	if own:
		return
	if theme != "deep_sea":
		var s: Dictionary = _fresh("shaman", 0)
		var h = g.bai.boss("shaman")
		h.pose(s, 0.35, "drum")
		g.t += 0.2
		_ck(at.call(s) == "e_sami_shaman_drum", "雪祀抬杖（%s）" % at.call(s))
		h._freeze(s, 2.0)
		g.t += 0.2
		_ck(at.call(s) == "e_sami_shaman_frozen", "雪祀抬杖时冻僵：杖不落下，换成冻住（%s）" % at.call(s))
		return
	# 普通弹：真会打出来才举
	var e: Dictionary = _fresh("paranoia", 0)
	e.cdt = 0.2
	e.pos = g.ppos + Vector2(float(e.range) * 0.5, 0)
	_ck(at.call(e) != "", "快开火：举")
	for st in [["ishar_p1", true], ["friendly", true], ["spd", 0.0], ["channel", 1.0], ["seal_t", g.t + 1.0], ["age", 1.0]]:
		var was = e.get(st[0])
		e[st[0]] = st[1]
		_ck(at.call(e) == "", "%s（人形伊莎玛拉、站死的伊祖米克、读条、封印、刚登场）：不会开火，不举（%s）" % [st[0], at.call(e)])
		e[st[0]] = was
		if was == null:
			e.erase(st[0])
	# 骑士边走边甩冰屑：甩之前举、甩完很快接着走
	var k: Dictionary = _fresh("knight_boss", 0)
	k.wind = 0.0
	k.kn_walk_shard_at = g.t + 0.1
	var kn: String = BossPose.base(k) + ("_thrust" if str(k.tex).begins_with("e_donq") else "_attack")
	_ck(at.call(k) == kn, "骑士走路甩冰屑：先举枪（%s）" % at.call(k))
	k.kn_walk_shard_at = g.t
	g.bai.boss("knight_boss")._extra_shards(k, DT)
	var p: Dictionary = g.world.boss_pose_now(k)
	_ck(str(p.get("name", "")) == kn and int(p.get("frame", -1)) >= 2, "骑士甩出那一刻在出手格 %s" % str(p))
	g.t += 0.3
	k.mv_until = g.t + 0.2
	_ck(at.call(k) == "", "甩完接着走（%s）" % at.call(k))
	# 圣徒退避：开炮那一格撑着滑完
	for kind in ["iberia", "carmen"]:
		var s: Dictionary = _fresh(kind, 0)
		g.bai.boss(kind)._hop(s, Vector2.RIGHT, 740.0)
		for i in 8:
			s.mv_until = g.t + 0.2
			_ck(at.call(s) == str(s.tex) + ("_recoil" if BossPose.saintc(s) else "_attack"), "%s 退避第 %.1f 秒还端着炮（%s）" % [kind, i * 0.1, at.call(s)])
			g.t += 0.1


## 只放一只、什么都不在走的 Boss
func _fresh(kind: String, act: int) -> Dictionary:
	_run(kind, act, 0.0)
	var e: Dictionary = g.bosses[0]
	g.warns.clear()
	for k in ["struck", "pose_q", "vis_act", "transform_until", "learn_t", "kn_walk_shard_at"]:
		e.erase(k)
	for k in ["wind", "stun", "break_t", "channel", "cdt"]:
		e[k] = 0.0
	return e


## daze > 0：每 3 秒晕这么久（有韧性的 Boss 会按正式规则换成韧性、攒满进破绽）
func _run(kind: String, act: int, dur: float, daze := 0.0) -> void:
	g.t = 100.0
	for l in [g.warns, g.enemies, g.fx, g.ebullets, g.bai.finals.hazards]:
		l.clear()
	g.bai.token_owner = null
	g.rng.seed = 271027 + act
	g.rng_enemy.seed = 271027 + act
	seed(271029 + act)
	recs.clear()
	hits.clear()
	g.bosses = []
	for one in kind.split("+"):
		var e: Dictionary = g.spawner.new_enemy(one, Vector2(-80 * g.bosses.size(), 40 * g.bosses.size()))
		e.age = 20.0
		g.enemies_sys.admit(e)   # 走正式登记：双王按编号互相找，直接 append 的话第二帧起都以为对方倒下了
		g.bosses.append(e)
		recs[e.id] = []
		hits[e.id] = []
	var boss: Dictionary = g.bosses[0]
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
	var h = g.bai.boss(boss.type)
	var moves: Array = h.demo_moves(boss) if act < 3 else []   # 决胜只有四样招，让它自己挑
	var every := int(gap / DT)   # 每隔 gap 秒点名放一招，其余时间走正式 AI
	var solo: bool = boss.type in ["lead", "vine", "vine2"] or kind in TWINS   # 双王的大招、合招两位一起蓄；木裂的追迹 / 泯灭冲 / 剥离本我连着做三五秒，藤蔓横抽后面接直刺、破土要在地下走一段，硬插一招会把后半段的动作顶掉（正式打的时候不会）：等上一招做完再点名
	var done := 0
	var lead: int = int(3.2 / DT) if kind in TWINS and dur >= secs else 0   # 双王先演完开场对撞
	var due_i := lead + every / 2
	var seen := {}
	for i in lead + maxi(int(dur / DT), every * (moves.size() * (2 if solo else 1) + 1) if dur >= secs else 0):
		if act == 3 and i == 2:   # 两位已经互相认上：剩下那位定格 3 秒再开打
			g.bosses[1].dead = true
			g.enemies = g.enemies_sys.sweep_dead(g.enemies)
		if i >= due_i and done < moves.size() and (not solo or (float(boss.get("busy_t", 0.0)) <= g.t and not boss.get("under", false) and not boss.has("ult"))):
			var dv: Vector2 = g.ppos - boss.pos
			if solo:
				var m: Array = h.all_moves(boss).filter(func(x): return str(x[0]) == str(moves[done]))[0]
				boss.busy_t = g.t + maxf(0.0, h.cast(boss, m, dv.normalized(), dv.length()))
			else:
				h.force_move(boss, str(moves[done]), dv.normalized(), dv.length())
			done += 1
			due_i = maxi(due_i + every, i)
		var due := {}   # 上一步还挂着的预警：Boss id → [[结算时刻, 总长], …]
		for w in g.warns:
			if w.owner is Dictionary and hits.has(w.owner.get("id")) and not w.done:
				for o in [w.owner, w.get("b_owner")]:
					if o is Dictionary and hits.has(o.get("id")):
						due.get_or_add(o.id, []).append([g.t + float(w.dur) - float(w.t), float(w.dur) - float(w.get("tell_after", 0.0))])
		g.invuln = 999.0
		g.ppos = Vector2.from_angle(PI * 0.15 + i * DT * 105.0 / 260.0) * Vector2(260.0, 220.0)
		g.t += DT
		for e in g.bosses:
			e.hp = e.maxhp * [0.8, 0.55, 0.3][mini(act, 2)]
			e.stun = daze if daze > 0.0 and i % 90 == 60 else (float(e.stun) if daze > 0.0 else 0.0)
		g.enemies_sys.build_grid()
		g.enemies_sys.update(DT)
		g.shots.step(DT)
		g.tele.update_warns(DT)
		g.enemies_sys.update_status(DT)
		g.vfx.update(DT)
		g.fx = g.fx.filter(func(f): return f.life > 0.0)
		g.ebullets = g.ebullets.filter(func(b): return b.life > 0.0)
		for e in g.bosses:
			if e.pos.distance_squared_to(e.get("dpos", e.pos)) > 0.04:   # 和 world._draw_enemy_full 同一句：在走路
				e.mv_until = g.t + 0.2
			e.dpos = e.pos
			_note(e, due.get(e.id, []), seen)


## 记这一步：身体画哪一格、有没有东西刚打出来
func _note(e: Dictionary, due: Array, seen: Dictionary) -> void:
	var why := ""
	for q in ["dead", "coma", "invuln"]:
		if e.get(q, false): why = q
	if g.t < float(e.get("transform_until", -1.0)): why = "transform"
	var p: Dictionary = g.world._vis_anim(e)
	if not p.is_empty():
		why = "vis"
	elif BossPose.on_e(e):
		p = g.world.boss_pose_now(e)
		if not p.is_empty() and p.name in ["e_knight_charge_form", "e_izumik_root_begin", "e_izumik_root_loop", "e_izu_drink_begin", "e_izu_drink_loop", "e_izu_drink_end", "e_izu_droop"] or e.has("stake_cast") and str(e.stake_cast.get("stage", "")) != "wind":
			why = "held"   # 一直保持的姿势（冲着、扎着）
	recs[e.id].append([g.t, str(p.get("name", "")), int(p.get("frame", 0)), why])
	var tb: String = BossPose.base(e)
	var la = e.get("struck")
	if la is Dictionary and not seen.has([e.id, la.rel]):
		seen[[e.id, la.rel]] = true
		var wind := BossPose.PRE if str(la.act) == "shoot" else 0.0
		for d in due:
			if absf(float(d[0]) - float(la.rel)) < 0.06:
				wind = maxf(wind, float(d[1]))
		hits[e.id].append({"t": float(la.rel), "l": BossPose.line_of(tb, la), "wind": wind, "own": false, "n": "%s·%s" % [str(e.get("move_name", "")), str(la.act)]})
	for sp in e.get("pose_q", []):
		if float(sp.rel) <= g.t and not seen.has([e.id, sp.rel, "own"]):
			seen[[e.id, sp.rel, "own"]] = true
			var l: Dictionary = BossPose.line(tb + "_" + str(sp.act)) if sp.has("act") else {}
			hits[e.id].append({"t": float(sp.rel), "l": l if not l.is_empty() else BossPose.line_of(tb, {}), "wind": float(sp.rel) - float(sp.t0), "own": true,
				"hold": float(sp.get("hold", 0.0)), "n": "%s·点名 %s" % [str(e.get("move_name", "")), str(sp.get("act", ""))]})


func _check(act: int) -> void:
	for e in g.bosses:
		var l: Array = []
		var raw: Array = hits[e.id]
		raw.sort_custom(func(a, b): return a.t < b.t)
		for x in raw:   # 同一刻（0.1 秒内）的并成一下，听脚本点名的
			if not l.is_empty() and x.t - l[-1].t < 0.1:
				if x.own and not l[-1].own:
					l[-1] = x
				continue
			l.append(x)
		var n: Array = tally.get_or_add(e.type, [0, 0, 0])
		for i in l.size():
			var x: Dictionary = l[i]
			if x.l.is_empty():
				continue
			var hf: Array = x.l.f[0]   # 出手格
			for q in x.l.f:
				if float(q[3]) <= float(x.l.at) + 0.0001:
					hf = q
			var before: float = x.t - l[i - 1].t if i > 0 else x.t - 100.0
			var after: float = l[i + 1].t - x.t if i + 1 < l.size() else recs[e.id][-1][0] - x.t
			var near: Array = recs[e.id].filter(func(r): return absf(r[0] - x.t) <= 0.45)
			if near.any(func(r): return r[3] != "" and r[0] - x.t < 0.3 and r[0] - x.t > -0.3) or before < BossPose.CHAIN + 0.05 or after < 0.12:
				continue
			var tag := "%s %d幕 %s（%.2f 秒，起手 %.2f，前一下 %.2f 后一下 %.2f）" % [e.type, act + 1, x.n, x.t, x.wind, before, after]
			var trail := " ".join(near.map(func(r): return "%+.2f:%s#%d" % [r[0] - x.t, str(r[1]).trim_prefix(e.tex), r[2]]))
			var at_hit := func(r): return r[1] == hf[0] and r[2] == hf[2]
			n[0] += 1
			var ok: bool = near.any(func(r): return absf(r[0] - x.t) < 0.105 and at_hit.call(r))
			_ck(ok, "准时：" + tag)
			if table or not ok:
				print("    ", trail)
			var held: float = float(l[i - 1].get("hold", 0.0)) if i > 0 else 0.0   # 上一招的手还伸着（弹幕没放完）：这中间的普通弹不另外起手
			if x.wind >= 0.45 and before >= held + 1.0 and float(x.l.at) < float(x.l.dur) - 0.01:   # 演到头才算数的（瞬身散掉）最后一格本来就要占一会儿
				n[1] += 1
				ok = not near.any(func(r): return r[0] - x.t < -0.105 and r[0] - x.t > -0.25 and at_hit.call(r))
				_ck(ok, "不抢拍：" + tag)
				if not ok:
					print("    ", trail)
			if after >= 1.0:
				n[2] += 1
				ok = not near.any(func(r): return r[0] - x.t > 0.105 and r[0] - x.t < 0.28 and r[1] == hf[0] and r[2] < hf[2])
				_ck(ok, "不重播：" + tag)
				if not ok:
					print("    ", trail)

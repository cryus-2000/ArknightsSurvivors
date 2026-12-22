extends Node
## 羁绊连携（docs/217，link/bond）：挑人（羁绊优先、群体优先、轮换、synergy 占用让路、开关 0 照 v2 挑人）、
## 8 条合击都能跑完且双方都记到伤害、队长不位移、界面标签（选人 / 招募卡点亮灰显、图鉴行）。用真游戏场景，直接调连携函数（不跑整局）。
## godot --headless --path game res://tests/bond_link_test.tscn -- --regression --balance --seed=1 --op=texas --squad=exusiai,hoshiguma
## 全部通过时打印 "BOND LINK checks=N failures=0"

const Bal = preload("res://scripts/core/balance.gd")
const Link = preload("res://scripts/run/skill_link.gd")
const LinkV2 = preload("res://scripts/run/link_v2.gd")
const Bond = preload("res://scripts/run/link_bond.gd")

var checks := 0
var failures := 0
var g


func ok(v: bool, what: String) -> void:
	checks += 1
	if not v:
		failures += 1
		printerr("FAIL: ", what)


func _foe(p: Vector2, elite := false) -> Dictionary:
	var e: Dictionary = g.spawner.spawn_enemy("bone", p)
	e.hp = 1.0e9
	e.maxhp = 1.0e9
	e.spd = 0.0
	e.ai = "melee"
	if elite:
		e.elite = true
	return e


func _clear() -> void:
	for e in g.enemies:
		e.dead = true
	g.enemies.clear()
	g.enemies_sys.build_grid()


func _swarm(c: Vector2, n := 12) -> void:
	_clear()
	for k in n:
		_foe(c + Vector2.from_angle(k * 2.39996) * (20.0 + 12.0 * k))
	g.enemies_sys.build_grid()


## 把队友换成 ids（队长不动）
func _team(ids: Array) -> void:
	var sq = g.squad
	for o in sq.ops.duplicate():
		if not o.is_leader and not ids.has(str(o.id)):
			sq.remove(str(o.id))
	for id in ids:
		if not sq.has(id):
			sq.add(id, false)
	for o in sq.ops:
		o.syn_mv = {}
		o.pos = g.ppos + Vector2(-60.0 + 30.0 * o.slot, 40.0)


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 5: await get_tree().process_frame
	g.set_process(false)
	g.mode = g.Mode.PLAY
	g.state = g.S.PLAY
	g.sandbox = true
	g.t = 60.0
	g.xp_need = 1000000000.0
	g.bot = null
	_clear()
	var sq = g.squad
	sq.extra_slot = true
	var u = g.ult
	var ld = sq.leader()
	ok(u != null and LinkV2.on() and Bond.on() and str(ld.id) == "texas", "连携 v2 / 羁绊开着，队长德克萨斯")
	if u == null or ld == null:
		_done()
		return
	# 1. 数据：8 条、id 唯一、合击名不重名、成员都是本作干员
	var ids := {}
	var names := {}
	for b in Link.BONDS:
		ids[str(b.id)] = true
		names[str(b.name)] = true
		for m in b.get("ops", b.get("group", [])):
			ok(FileAccess.file_exists("res://data/characters/%s.json" % m), "羁绊成员 %s 是本作干员" % m)
	ok(Link.BONDS.size() == 8 and ids.size() == 8 and names.size() == 8, "8 条羁绊、id / 合击名各不相同")
	# 2. 挑人：德克萨斯队长 + 能天使 + 星熊，随行姿态本该挑掩护类（星熊），羁绊开时改由能天使接「急件专送」
	_team(["exusiai", "hoshiguma"])
	_swarm(g.ppos + Vector2(160, 0))
	u.queue.clear()
	ok(LinkV2.lit(u, "guard", Vector2.INF), "羁绊：有队友接")
	var q0: Dictionary = u.queue[0] if not u.queue.is_empty() else {}
	ok(not q0.is_empty() and str(q0.o.id) == "exusiai" and str(q0.info.get("link", "")) == "b_penguin", "企鹅物流：能天使优先接、换急件专送（%s）" % str(q0.get("info", {}).get("link", "")))
	ok(not q0.is_empty() and q0.info.has("v2") and q0.info.from == ld, "羁绊照 v2 记姿态、来源是队长")
	u.queue.clear()
	# 开关 0：照 v2 按姿态挑（随行 = 掩护类星熊）
	Bal.sec("link")["bond"] = 0
	ok(LinkV2.lit(u, "guard", Vector2.INF) and str(u.queue[0].o.id) == "hoshiguma" and not u.queue[0].info.has("bond"), "link/bond 0：随行照旧挑星熊、没有羁绊字段")
	ok(Bond.tags_for("texas", ["exusiai"]).size() > 0 and not Bond.ui_on(), "link/bond 0：界面不列羁绊")
	Bal.sec("link")["bond"] = 1
	u.queue.clear()
	# 3. 轮换：德克萨斯同队能天使与拉普兰德，两对交替
	_team(["exusiai", "lappland"])
	var seen: Array = []
	for k in 2:
		u.queue.clear()
		g.t += 1.0
		LinkV2.lit(u, "guard", Vector2.INF)
		seen.append(str(u.queue[0].info.get("bond", "")) if not u.queue.is_empty() else "")
	ok(seen.has("b_penguin") and seen.has("b_rival"), "两对羁绊轮换（%s）" % str(seen))
	u.queue.clear()
	# 4. synergy（docs/160）的小合击正占用搭档：羁绊让路
	if sq.get("syn") is Dictionary and sq.syn.has("acts"):
		var ex = sq.get_op("exusiai")
		var lp = sq.get_op("lappland")
		sq.syn.acts.append({"p": ex})
		sq.syn.acts.append({"p": lp})
		var bd: Dictionary = Bond.pick(u, ld, [[ex, 0, -INF], [lp, 0, -INF]])
		ok(bd.is_empty(), "搭档被 synergy 占用：不走羁绊")
		sq.syn.acts.pop_back()
		sq.syn.acts.pop_back()
	# 5. 群体优先（用假的干员字典测 pick，不改编队）
	var fk := func(id: String) -> Dictionary: return {"id": id, "pos": Vector2.ZERO}
	var bh: Dictionary = Bond.pick(u, fk.call("skadi"), [[fk.call("ulpianus"), 0, -INF], [fk.call("gladiia"), 0, -INF], [fk.call("saria"), 0, -INF]])
	ok(str(bh.get("bond", {}).get("id", "")) == "b_hunt" and bh.mates.size() == 2, "≥3 名深海猎人：群猎优先、两名猎人出手")
	var b1: Dictionary = Bond.pick(u, fk.call("skadi"), [[fk.call("ulpianus"), 0, -INF], [fk.call("saria"), 0, -INF]])
	ok(str(b1.get("bond", {}).get("id", "")) == "b_lesson", "两名猎人：走对子（潮下授课）")
	ok(Bond.pick(u, fk.call("saria"), [[fk.call("texas"), 0, -INF]]).is_empty(), "队长没有羁绊：不走羁绊")
	ok(Bond.pick(u, fk.call("irene"), [[fk.call("lumen"), 0, -INF]]).get("bond", {}).get("id", "") == "b_inq", "审判庭：艾丽妮 × 流明")
	# 6. 8 条合击：都跑得完、双方都记到伤害；队长原地出手（德克萨斯队长时不位移）
	var plan := [["b_penguin", ["exusiai"], ["texas", "exusiai"]], ["b_rival", ["lappland"], ["texas", "lappland"]],
		["b_lesson", ["ulpianus", "skadi"], ["ulpianus", "skadi"]], ["b_tide", ["gladiia", "specter_unchained"], ["gladiia", "specter_unchained"]],
		["b_vortex", ["gladiia", "ulpianus"], ["gladiia", "ulpianus"]], ["b_fins", ["skadi", "specter_unchained"], ["skadi", "specter_unchained"]],
		["b_inq", ["irene", "lumen"], ["irene"]], ["b_hunt", ["skadi", "specter_unchained", "skalter"], ["skadi", "specter_unchained"]]]
	for pl in plan:
		var bid: String = pl[0]
		_team(pl[1])
		var members: Array = pl[1].map(func(id): return sq.get_op(id))
		if members.has(null):
			ok(false, "%s：编队凑不齐 %s" % [bid, str(pl[1])])
			continue
		var from = ld if pl[2].has("texas") else members[0]
		var mates: Array = members.filter(func(m): return m != from)
		var c: Vector2 = g.ppos + Vector2(170, 0)
		_swarm(c)
		var hp0: float = 0.0
		for e in g.enemies:
			hp0 += e.hp
		var b: Dictionary = Link.BONDS.filter(func(x): return str(x.id) == bid)[0]
		var info: Dictionary = Bond.info(u, b, from, c, LinkV2.area_r(), mates)
		var lp0: Vector2 = ld.pos
		var a: Dictionary = Link.fire(u, mates[0], info)
		var done := false
		for f in 240:
			g.t += 1.0 / 60.0
			for m in sq.ops:
				if not m.syn_mv.is_empty():
					m.pos = m.syn_step(1.0 / 60.0) if m.has_method("syn_step") else m.pos
			if Bond.step(u, a, 1.0 / 60.0):
				done = true
				break
		ok(done, "%s：4 秒内演完" % bid)
		var hp1: float = 0.0
		for e in g.enemies:
			hp1 += e.hp
		ok(hp1 < hp0, "%s：打出伤害" % bid)
		for who in pl[2]:
			ok(g.hit_src.has("技能连携·%s·%s" % [str(b.name), who]), "%s：%s 记到伤害来源" % [bid, who])
		if from == ld:
			ok(ld.syn_mv.is_empty() and ld.pos == lp0, "%s：队长原地出手、不位移" % bid)
		for m in sq.ops:
			m.syn_mv = {}
	# 7. 常驻加成（docs/217 §7）：成对同队挂来源 "bond"，拆开就摘；新成立记进 bond_log；开关 0 不动属性
	_team(["exusiai", "hoshiguma"])
	var asp: float = g.stats.value(&"op_aspd")
	ok(g.stats.breakdown(&"op_aspd").sources.any(func(x): return str(x.source) == "bond"), "企鹅物流成立：攻速挂了羁绊来源")
	_team(["hoshiguma", "saria"])
	ok(g.stats.value(&"op_aspd") < asp - 0.05, "能天使离队：攻速加成摘掉（%.3f → %.3f）" % [asp, g.stats.value(&"op_aspd")])
	var lg: Array = g.get_meta("bond_log", [])
	ok(lg.any(func(x): return str(x.id) == "b_penguin"), "企鹅物流记进本局羁绊")
	Bal.sec("link")["bond_buff"] = 0
	var v0: float = g.stats.value(&"op_aspd")
	_team(["exusiai", "hoshiguma"])
	ok(g.stats.value(&"op_aspd") == v0, "link/bond_buff 0：成对也不加")
	Bal.sec("link")["bond_buff"] = 1
	var seen_stat := {}
	for k in Bond.BUFF:
		seen_stat[str(Bond.BUFF[k][0])] = true
		ok(Bond.buff_text(k) != "" and not Bond.buff_text(k).contains("%%") and not Bond.buff_text(k).contains("%s"), "%s：加成文案「%s」" % [k, Bond.buff_text(k)])
	ok(Bond.BUFF.size() == 8 and seen_stat.size() == 8, "8 条加成各用不同属性")
	ok(str(Bond.tags_for("texas", ["exusiai"])[0][2]) == "全队攻速 +8%", "选人 / 招募卡小字带加成")
	var rs = preload("res://scripts/run/run_stats.gd")
	var m: Dictionary = rs.model(rs.snapshot(g))
	ok(m.stats.any(func(x): return str(x.label) == "羁绊成立"), "作战记录列出本局成立的羁绊")
	# 8. 界面：标签点亮 / 灰显、图鉴行
	var tg: Array = Bond.tags_for("texas", ["exusiai"])
	ok(tg.size() == 2 and tg[0][0] == "企鹅物流" and tg[0][1] and tg[1][0] == "宿敌" and not tg[1][1], "德克萨斯：企鹅物流点亮、宿敌灰显（%s）" % str(tg))
	var th: Array = Bond.tags_for("skadi", ["ulpianus"])
	ok(th.size() == 1 and th[0][0] == "深海猎人" and th[0][1], "深海猎人同名标签合并、有一对成立就点亮（%s）" % str(th))
	ok(str(th[0][2]) == "全队技力回复 +8%", "点亮的标签只写已成立那条的加成（%s）" % str(th[0][2]))
	ok(str(Bond.tags_for("skadi", [])[0][2]).split("，").size() == 3 and not Bond.tags_for("skadi", [])[0][1], "一条都没成立：三条加成全列、灰显")
	ok(Bond.tags_for("saria", ["texas"]).is_empty(), "没有羁绊的干员不列")
	for oid in ["texas", "skadi", "lumen", "skalter"]:
		var rows: Array = Bond.gallery_rows(oid)
		ok(not rows.is_empty() and rows.all(func(r): return not str(r[2]).contains("{") and str(r[2]).contains("羁绊 · ")), "%s：图鉴有羁绊行、无占位" % oid)
	ok(Bond.gallery_rows("skalter").size() == 1 and str(Bond.gallery_rows("skalter")[0][2]).contains("至少 2 人"), "浊心斯卡蒂只在群猎里，写明人数条件")
	# 9. 招募卡「与 X 连携」（docs/434 对比 2，12-22 改读羁绊表）：只写队长是当事人、入队就能打出来的合击，名字都在 BONDS 里
	var af = g.progression.affinity
	_team(["hoshiguma"])   # 队长德克萨斯
	ok(af.synergy_names("exusiai") == ["德克萨斯"] and str(af.synergy_line("exusiai")).contains("急件专送"), "德克萨斯队招能天使：与德克萨斯连携「急件专送」（%s）" % af.synergy_line("exusiai"))
	ok(af.synergy_names("lappland") == ["德克萨斯"] and str(af.synergy_line("lappland")).contains("旧怨交锋"), "德克萨斯队招拉普兰德：旧怨交锋（%s）" % af.synergy_line("lappland"))
	ok(af.synergy_names("saria").is_empty() and af.synergy_line("saria") == "", "塞雷娅没有羁绊：不写")
	_team(["skadi"])
	ok(af.synergy_names("ulpianus").is_empty(), "斯卡蒂是队友、队长是德克萨斯：招乌尔比安打不出合击，不写连携")
	ok(Bond.tags_for("ulpianus", ["texas", "skadi"])[0][1], "这时羁绊标签仍点亮（全队加成照给）")
	for c in preload("res://scripts/characters/character.gd").list_ids():
		for x in af.synergy_partners(str(c), sq.ops):
			ok(names.has(str(x.name)), "%s 卡上的连携名「%s」在羁绊表里" % [c, x.name])
	# 10. 群猎凑齐时只写群猎（队长放技能「群体优先」，两人的合击轮不到）；译文里名字、短句逐个译再拼
	var Loc = preload("res://scripts/core/loc.gd")
	var af2 = preload("res://scripts/run/build_affinity.gd").new({"ch": {"id": "skadi"}, "squad": {"ops": [{"id": "skadi"}, {"id": "gladiia"}]}})
	ok(af2.synergy_line("ulpianus") == "连携：与斯卡蒂、歌蕾蒂娅「群猎」", "群猎凑齐时只写群猎（%s）" % af2.synergy_line("ulpianus"))
	for lang in ["en", "ja", "ko"]:
		Loc.setup(lang)
		var one: String = Loc.s("与%s连携" % Loc.list(["德克萨斯"]))
		var two: String = Loc.s("与%s连携" % Loc.list(af2.synergy_names("ulpianus")))
		var line: String = Loc.s(af2.synergy_line("ulpianus"))
		var tag: String = Loc.s("羁绊 · 深海猎人：" + str(Bond.tags_for("skadi", [])[0][2]))
		print("  ", lang, " | ", one, " | ", two, " | ", line, " | ", tag)
		ok(one.contains(Loc.s("德克萨斯")), "%s：一个名字不被拆开（%s）" % [lang, one])
		for rid in af2.STACK:   # 藏品卡「与 X 取高 / 叠加」
			for other in af2.STACK[rid]:
				var rn: String = str(g.RL[other].name)
				var stk: String = Loc.s("与%s%s" % [rn, af2.STACK[rid][other]])
				ok(Loc.s(rn) != rn and stk.contains(Loc.s(rn)) and not stk.contains("取高") and not stk.contains("叠加"), "%s：藏品叠加说明译完整（%s）" % [lang, stk])
		for nm in ["斯卡蒂", "歌蕾蒂娅"]:
			ok(two.contains(Loc.s(nm)) and line.contains(Loc.s(nm)), "%s：「%s」译出来了（%s / %s）" % [lang, nm, two, line])
		for bid in ["b_hunt", "b_lesson", "b_fins"]:
			ok(tag.contains(Loc.s(Bond.buff_text(bid))), "%s：标签里「%s」译出来了（%s）" % [lang, Bond.buff_text(bid), tag])
	# 11. 玩家看到的整段文字：说明 +「影响」+ 联动 / 连携、藏品说明 + 叠加、换人卡全文、成长卡、升级卡悬停。
	# 单条都译得出，拼成一段才留中文或粘成一行，所以要整段查（docs/449 §10）
	for lang in ["en", "ja", "ko"]:
		Loc.setup(lang)
		_paragraphs(Loc, lang)
	Loc.setup("zh")
	_done()


func _paragraphs(Loc, lang: String) -> void:
	const CP := preload("res://scripts/screens/choice_panel.gd")
	const Affects := preload("res://scripts/run/affects.gd")
	const Character := preload("res://scripts/characters/character.gd")
	var af = g.progression.affinity
	var texts := {}
	for sq in [["hoshiguma"], ["skadi", "gladiia"]]:
		_team([])
		_team(sq)   # 重建队友：干员说明按当前语言读
		for rs in [[], ["54"], ["97", "95"], ["130", "171", "234"]]:
			g.relics = rs.duplicate()
			for cid in ["exusiai", "lappland", "angelina", "ulpianus", "wisadel", "saria"]:
				var chips: Array = Affects.chips(g, {"kind": "recruit", "id": cid})
				if not af.synergy_names(cid).is_empty():
					chips = [["与%s连携" % Loc.list(af.synergy_names(cid)), Color.WHITE]] + chips
				for bt in Bond.tags_for(cid, g.squad.ops.map(func(p): return str(p.id))):
					chips.append(["羁绊 · " + str(bt[0]) + ("：" + str(bt[2]) if str(bt[2]) != "" else ""), Color.WHITE])
				texts[CP.tip_text(str(Character.load_def(cid).get("gallery", {}).get("intro", "")), chips, af.recruit_lines(cid))] = "招募"
	for rid in af.STACK:   # 每件都摆成「别的全有了」
		g.relics = (af.STACK as Dictionary).keys().filter(func(x): return x != rid)
		var o := {"kind": "relic", "id": rid, "desc": g.rfx.display_desc(rid)}
		texts[CP.tip_text(g.panel_ui.option_description(o), Affects.chips(g, o), "")] = "藏品"
	g.relics = ["54", "171", "234"]
	for sq in [["kaltsit", "gladiia"], ["ulpianus", "exusiai"]]:
		_team([])
		_team(sq)
		for el in 3:
			for op in g.squad.ops:
				op.elite = el if not op.is_leader else op.elite
				op.prog = el * 3 if not op.is_leader else op.prog
			for cid in ["skadi", "saria"]:
				g.choices = []
				g.progression.open_swap({"kind": "recruit", "id": cid, "name": "斯卡蒂" if cid == "skadi" else "塞雷娅", "cls": "近卫"}, 0)
				for c in g.choices:
					texts[str(c.get("full", c.get("desc", "")))] = "换人"
	g.relics = []
	for cid in ["exusiai", "kaltsit", "skalter", "hoshiguma"]:   # 多弹 / 召唤 / 控场 / 近战各一名，末句各不相同
		_team([])
		_team([cid])
		var op = g.squad.get_op(cid)
		for k in 8:
			var n: Dictionary = op.next_node()
			if n.is_empty():
				break
			for c in op.deep_cards():
				texts[str(c.get("desc", ""))] = "成长"
			var chs: Dictionary = op.elite_choices(n) if n.get("type", "") == "elite" else {}
			op.advance(op.bot_route(n) if op.needs_route() else (str(chs.keys()[0]) if not chs.is_empty() else ""))
	for pid in g.doctor.PASSIVES:
		texts[g.doctor.passive_desc(pid) + "\n" + g.doctor.passive_preview(pid)] = "升级"
	# 英 / 韩文不该剩汉字；日文自己也用汉字，查只有中文才这么写的词
	var zh := RegEx.create_from_string("[\\x{4e00}-\\x{9fff}]" if lang != "ja" else "影响|入队|新增|失去|受益|联动|连携|羁绊|叠加|取高|不算|接替|继承|离队|当前|选定后|攻击|普攻|伤害|编队|干员|炸裂之手|岁怒|悬丝傀儡|凯旋号角|衍生者|近战扩域|控场引爆|德克萨斯|歌蕾蒂娅")
	var n_kind := {}
	var bad := {"留着中文": [], "行数变了": [], "再译一遍又变": []}
	for p in texts:
		n_kind[texts[p]] = int(n_kind.get(texts[p], 0)) + 1
		var out: String = Loc.s(p)
		if zh.search(out) != null:
			bad["留着中文"].append(out)
		if out.count("\n") != str(p).count("\n"):
			bad["行数变了"].append(out)
		if Loc.s(out) != out:
			bad["再译一遍又变"].append(out)
	print("  ", lang, " 整段 ", n_kind)
	ok(n_kind.size() == 5 and texts.size() > 60, "%s：五类整段文字都收到了（%s）" % [lang, n_kind])
	for b in bad:
		ok(bad[b].is_empty(), "%s：%d 段%s，例如：%s" % [lang, bad[b].size(), b, str(bad[b][0]).replace("\n", "⏎") if not bad[b].is_empty() else ""])


func _done() -> void:
	print("BOND LINK checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)

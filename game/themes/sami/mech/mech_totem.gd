extends "res://scripts/core/theme_mechanic.gd"
## 萨米主题机制 · 密文板（docs/394 §5 规则与数值、docs/411 本批范围；数据读 themes/sami/data/mechanics.json totem）。
## 布局（何时生效）+ 本因（给什么）组成一次宣告：随时按 T / 手柄 Y / 触屏「密文」键 → 暂停面板 → 选布局 → 选本因 →（自选时机）→ 两块消耗，坍缩值 −1（巡视 −2 / −3）。
## 同色或全色布局触发协语（本因按 synergy 结算）；无色空无 / 伤痕只能互配，宣告后下一个路口出结局二入口卡「木裂前兆」。
## 时机：fight（立刻 N 秒 / 精英 / Boss / 中期 Boss / 敌群来袭 / 本阶段剩余）与 cross（下一个 / 之后 / 接下来 n 个 / 剩下所有路口）。
##   战斗类本因只在 fight 时机生效，路口类只在 cross 时机生效，「经过」类在每个时机结束时结算一次；路口时机从发牌开到选完卡、面板都关了。
##   落空的时机（配不上、没有路口 / 中期 Boss 了）不进 wins，全落空的组合不让宣告（void_why / why_now，docs/459）。
## 本批不进掉落池：带 needs 的 6 块（依赖萨米事件 / 招募卡 / 抗干扰）；协语友军「精英干员临时加入」下批（辩论协语只结算普通版）。
## 随机数走自己的 rng（种子 = 局种子 + "totem"），不动主 rng；机器人（g.bot）不开面板，直接按策略宣告。

const Game = preload("res://scripts/game.gd")
const D = preload("res://scripts/data.gd")
const MJ := "res://themes/sami/data/mechanics.json"
const WARM_SCRIPTS := ["res://themes/sami/ui/totem_panel.gd"]   # 开局后由后台线程先读（run/click_warm.gd）：原来第一次捡到密文板那一帧现读现编，80 毫秒
const COLS := {"RED": Color(0.95, 0.42, 0.38), "GREEN": Color(0.45, 0.88, 0.5), "BLUE": Color(0.42, 0.66, 1.0), "ALL": Color(0.95, 0.85, 0.5), "NONE": Color(0.75, 0.75, 0.8)}
const CN_COL := {"RED": "红", "GREEN": "绿", "BLUE": "蓝", "ALL": "全色", "NONE": "无色"}
const CN_RAR := {"NORMAL": "普通", "RARE": "稀有", "SUPER_RARE": "超稀有"}
const PICK_DEFAULT := ["now45", "next_elite", "next_boss", "next_cross_card"]
const TIMING_CN := {"now45": "立刻 45 秒", "next_elite": "下一场精英", "next_boss": "下一个 Boss", "next_cross_card": "下一个路口的 1 张卡"}

var g: Game
var T: Dictionary = {}
var boards: Dictionary = {}      # id → 定义
var hand: Array = []             # 手里的板 id（按获得顺序）
var wins: Array = []             # 进行中 / 等待中的时机
var rng := RandomNumberGenerator.new()
var _seeded := false
var _started := false
var _ui: Dictionary = {}         # 面板进行中：{step, li, ei, picks}
var _seen_elites: Dictionary = {}
var _prev_warn := 0.0
var _prev_threat := -1
var _deals := 0
var _price_restore := 0.0        # 惊讶协语打折：那个路口结束时还原
var _own_ing := 0                # 密文板自己发出去的源石锭（憧憬 ×2 的基数里要扣掉）
var _wid := 0
var _did := 0                    # 第几次宣告：同一次宣告的几个时机依次占用精英 / 敌群，不同宣告各算各的
var _bot_t := 0.0
var _demo_done := false
var _demo_t := -1.0              # --totemdemo=<秒>（调试，录像用）：到点打开宣告面板，之前机器人不自动宣告
var drones: Array = []           # 斗志昂扬无人机 {end, t, w}
var guards: Array = []           # 友方盾卫 {pos, hp, maxhp, end, w}
var log_decl: Array = []         # [时刻, 布局, 本因, 协语]
var drops := 0
var uses: Dictionary = {}        # 板名 → 用过几次
var _marks: Array = []           # 被盾卫吸引的敌人「!」提示 [敌人, 时刻]（只画）
var _shots: Array = []           # 无人机射击闪线 [目标点, 时刻]（只画）
var _got: Array = []             # 刚拿到的板 [板 id, 时刻, 在哪拿的]：头顶冒一下板面（只画）


func _init(game) -> void:
	g = game
	var f := FileAccess.open(MJ, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			T = d.get("totem", {})
	for b in T.get("boards", []):
		boards[str(b.id)] = b


func _rng() -> RandomNumberGenerator:
	if not _seeded:
		_seeded = true
		rng.seed = hash(str(g.rng.seed) + "totem")
	return rng


# ---------- 持有 / 掉落 ----------

func is_layout(bid: String) -> bool:
	return str(boards.get(bid, {}).get("pos", "")) == "LOCATION"


func layouts() -> Array:
	return hand.filter(func(b): return is_layout(b))


func effects() -> Array:
	return hand.filter(func(b): return not is_layout(b))


func give(bid: String, quiet := false) -> void:
	if not boards.has(bid):
		return
	hand.append(bid)
	drops += 1
	if not quiet:
		var b: Dictionary = boards[bid]
		g.vfx.add_text(g.ppos + Vector2(0, -96), "密文板「%s」" % b.name, COLS.get(b.color, Color.WHITE), 15)
		_got.append([bid, g.t, g.ppos])
		Sfx.play("relic", -10.0, 1.3, 0.0)


## 随机掉 1 块：稀有度按权重；手里布局 / 本因不均时 kind_balance 概率补少的那类；带 needs / only_with 的不进池
func drop_one(force_pos := "", force_rare := false) -> void:
	var dr: Dictionary = T.get("drops", {})
	var pos := force_pos
	if pos == "":
		var nl: int = layouts().size()
		var ne: int = effects().size()
		pos = "LOCATION" if _rng().randf() < 0.5 else "EFFECT"
		if nl != ne and _rng().randf() < float(dr.get("kind_balance", 0.7)):
			pos = "LOCATION" if nl < ne else "EFFECT"
	var rw: Dictionary = dr.get("rarity_w", {"NORMAL": 60, "RARE": 32, "SUPER_RARE": 8})
	var tot := 0.0
	for k in rw:
		tot += float(rw[k])
	var u: float = _rng().randf() * tot
	var rar := "NORMAL"
	for k in rw:
		u -= float(rw[k])
		if u <= 0.0:
			rar = str(k)
			break
	if force_rare and rar == "NORMAL":
		rar = "RARE"   # 事件「较为稀有的密文板」（请君入戏，docs/414）
	var pool: Array = []
	for b in T.get("boards", []):
		if str(b.pos) == pos and str(b.rarity) == rar and _in_pool(b):
			pool.append(str(b.id))
	if pool.is_empty():
		for b in T.get("boards", []):
			if str(b.pos) == pos and _in_pool(b):
				pool.append(str(b.id))
	if not pool.is_empty():
		give(pool[_rng().randi() % pool.size()])


func _in_pool(b: Dictionary) -> bool:
	return not b.has("needs") and not (b.get("normal", {}) as Dictionary).has("only_with")


## mech_foes.on_enemy_killed 转来：精英 / 中期 Boss / 宝箱
func on_kill(e: Dictionary) -> void:
	var dr: Dictionary = T.get("drops", {})
	if e.get("chest", false):
		if _rng().randf() < float(dr.get("chest", 0.1)):
			drop_one()
		return
	if e.boss:
		if not _final_boss(e):
			for k in int(dr.get("mid_boss", 2)):
				drop_one("LOCATION" if k % 2 == 0 else "EFFECT")
		return
	if e.elite and _rng().randf() < float(dr.get("elite", 0.15)):
		drop_one()


## mech_kingdom 瓦解国度时调
func on_kingdom_break() -> void:
	if _rng().randf() < float(T.get("drops", {}).get("kingdom", 0.2)):
		drop_one()


func _final_boss(e: Dictionary) -> bool:
	var en: Dictionary = D.ENDINGS.get(g.ending, {})
	var grp: Array = en.get("boss_group", [en.get("boss", "")])
	return grp.has(str(e.type))


# ---------- 组合规则 ----------

func _kind(bid: String) -> String:
	return str(boards.get(bid, {}).get("kind", ""))


## 能不能配；返回 "" = 能，否则写原因
func why_not(lid: String, eid: String) -> String:
	var L: Dictionary = boards.get(lid, {})
	var E: Dictionary = boards.get(eid, {})
	var lw = (L.get("normal", {}) as Dictionary).get("only_with", null)
	var ew = (E.get("normal", {}) as Dictionary).get("only_with", null)
	if lw != null or ew != null:
		var ok2: bool = lw != null and ew != null and eid.ends_with(str(lw)) and lid.ends_with(str(ew))
		return "" if ok2 else "只能和「%s」组合" % _partner_name(L, E)
	var ok: Array = (T.get("compat", {}) as Dictionary).get(_kind(eid), [])
	if not ok.has(_kind(lid)):
		return "战斗类本因要配战斗时机" if _kind(eid) == "fight" else "路口类本因要配路口时机"
	return ""


func _partner_name(L: Dictionary, E: Dictionary) -> String:
	var want: String = str(L.get("normal", {}).get("only_with", E.get("normal", {}).get("only_with", "")))
	for b in T.get("boards", []):
		if str(b.id).ends_with(want) or str(b.id) == want:
			return str(b.name)
	return "?"


func synergy(lid: String, eid: String) -> bool:
	var L: Dictionary = boards.get(lid, {})
	var E: Dictionary = boards.get(eid, {})
	if E.get("synergy", null) == null:
		return false
	if bool(L.get("normal", {}).get("force_synergy", false)) or str(L.color) == "ALL":
		return true
	return str(L.color) == str(E.color) and str(L.color) != "NONE"


## 现在能宣告的组合（同名板只算一次）：能配，而且至少有一个时机还来得及
func pairs() -> Array:
	var out: Array = []
	var seen := {}
	for l in layouts():
		for e in effects():
			if not seen.has(l + e):
				seen[l + e] = true
				if why_now(l, e) == "":
					out.append([l, e])
	return out


## 后面最多还有几个路口（途中路口可能被路口一顶掉，所以是「最多」）；路口面板开着时不算当前这个
func crosses_left() -> int:
	var en = g.endg
	if en == null or en.frozen:
		return 0
	if not en.enabled or en.cross_done >= 2:
		return 0
	var n: int = 2 - int(en.cross_done)
	var win: Array = en.deck_cfg.get("mid", [])
	var aft: Array = en.deck_cfg.get("mid_after", [0, 1])
	for i in range(int(en.mid_done), win.size()):
		var w0: float = float(win[i][0])
		if int(aft[mini(i, aft.size() - 1)]) >= 1:
			if float(en.c1_deal_t) >= w0 or (float(en.c1_deal_t) < 0.0 and g.t >= w0):
				continue
		elif int(en.cross_done) >= 1:
			continue
		n += 1
	return n


## 后面还有几个中期 Boss（在场的也算）
func mids_left() -> int:
	var n: int = maxi(0, D.BOSS_TIMES.size() - 1 - int(g.spawner.boss_idx))
	for b in g.bosses:
		if not b.dead and not _final_boss(b):
			n += 1
			break
	return n


## 这一局的前路：[{k 种类 cross / mid / final, name, t 大概几秒（路口跟着 Boss 走时 = 那场 Boss 的时刻）, sub 时刻文字, past, live}]，按先后排（面板的时机图用）
## 没走过的路口数和 crosses_left() 是同一套判断（sami_totem 测试对账）
func route() -> Array:
	var out: Array = []
	var bt: Array = D.BOSS_TIMES
	var live_mid := false
	var live_final := false
	for b in g.bosses:
		if not b.dead:
			if _final_boss(b):
				live_final = true
			else:
				live_mid = true
	var bi: int = int(g.spawner.boss_idx)
	for i in bt.size():
		var fin: bool = i == bt.size() - 1
		var lv: bool = live_final if fin else (live_mid and i == bi - 1)
		out.append({"k": "final" if fin else "mid", "name": "最终 Boss" if fin else "中期 Boss", "t": float(bt[i]), "sub": _mmss(float(bt[i])), "past": bi > i and not lv, "live": lv, "o": float(bt[i])})
	var en = g.endg
	if en != null and en.enabled:
		var win: Array = en.deck_cfg.get("mid", [])
		var aft: Array = en.deck_cfg.get("mid_after", [0, 1])
		for i in win.size():
			var w0: float = float(win[i][0])
			var gone: bool = int(en.mid_done) > i or en.frozen or int(en.cross_done) >= 2
			if int(aft[mini(i, aft.size() - 1)]) >= 1:
				if float(en.c1_deal_t) >= w0 or (float(en.c1_deal_t) < 0.0 and g.t >= w0):
					gone = true
			elif int(en.cross_done) >= 1:
				gone = true
			out.append({"k": "cross", "name": "途中", "t": w0, "sub": _mmss(w0) + " 起", "past": gone, "live": false, "o": w0})
		for i in 2:
			var ta: Array = en.deck_cfg.get("t1" if i == 0 else "t2", [210, 390])
			out.append({"k": "cross", "name": "路口" + ["一", "二"][i], "t": float(ta[0]) + 30.0, "sub": "Boss 之后", "past": int(en.cross_done) > i or en.frozen, "live": false, "o": float(ta[0]) + 1.0})
	out.sort_custom(func(a, b): return float(a.o) < float(b.o))
	return out


static func _mmss(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


const WHY_FIGHT := "路口没有战斗，这一处不生效"
const WHY_CROSS := "这里没有卡可改，这一处不生效"


## 这个时机对这块本因有没有用；"" = 有用，否则写原因（docs/394 §5.5 作废的那一份、docs/411 §3 没有路口了）
func void_why(eid: String, w: Dictionary) -> String:
	var t: String = str(w.t)
	var cross: bool = t == "cross" or t == "cross_all"
	var k: String = _kind(eid)
	if k == "fight" and cross:
		return WHY_FIGHT
	if k == "cross" and not cross:
		return WHY_CROSS
	if cross and crosses_left() <= int(w.get("skip", 0)):
		return "已经没有可指向的路口"
	if t == "mid" and mids_left() <= 0:
		return "后面没有中期 Boss 了"
	return ""


## 自选 / 随机里的一项（now45 / next_elite / next_boss / next_cross_card）对这块本因有没有用
func opt_why(eid: String, opt: String) -> String:
	for w in _one(opt):
		var y := void_why(eid, w)
		if y != "":
			return y
	return ""


func _one(opt: String) -> Array:
	var out: Array = []
	_expand({"timing": opt}, out, [], [0], 0)
	return out


## 现在宣告这一对有没有用："" = 能宣告；配不上写配不上的原因，每个时机都落空写落空的原因
func why_now(lid: String, eid: String, picks: Array = []) -> String:
	var why := why_not(lid, eid)
	if why != "":
		return why
	var chosen: bool = not picks.is_empty() and not picks.has("")
	for q in preview(lid, eid, picks):
		if chosen and int(q.slot) >= 0 and not bool(q.on):
			continue   # 自选都选好了：没选的那几项不算
		if str(q.why) == "":
			return ""
		why = str(q.why)
	if why == WHY_FIGHT or why == WHY_CROSS:
		why = "战斗类本因要配战斗时机" if why == WHY_FIGHT else "路口类本因要配路口时机"   # 布局颜色配得上、时机全配不上（乔木 + 路口类）
	return why


## 布局指到哪几处（不掷随机数，面板画时机图用）：[{w 时机, why 落空原因, slot 第几处自选 / -1, opt 自选项, rnd 随机处数}]
## 自选没选时列出全部选项（on = false）；随机列出全部候选
func preview(lid: String, eid: String, picks: Array = []) -> Array:
	var out: Array = []
	_preview(boards[lid].get("normal", {}), eid, picks, [0], out)
	return out


func _preview(t: Dictionary, eid: String, picks: Array, pi: Array, out: Array) -> void:
	match str(t.get("timing", "")):
		"multi":
			for s in t.get("of", []):
				_preview(s, eid, picks, pi, out)
		"pick":
			var slot: int = pi[0]
			pi[0] += 1
			for op in t.get("of", PICK_DEFAULT):
				for w in _one(str(op)):
					out.append({"w": w, "why": void_why(eid, w) if eid != "" else "", "slot": slot, "opt": str(op), "on": slot < picks.size() and str(picks[slot]) == str(op), "rnd": 0})
		"random":
			for op in PICK_DEFAULT:
				for w in _one(str(op)):
					out.append({"w": w, "why": void_why(eid, w) if eid != "" else "", "slot": -1, "opt": str(op), "on": false, "rnd": int(t.get("n", 1))})
		_:
			var ws: Array = []
			_expand(t, ws, [], [0], 0)
			for w in ws:
				out.append({"w": w, "why": void_why(eid, w) if eid != "" else "", "slot": -1, "opt": "", "on": true, "rnd": 0})


## 这一次宣告坍缩值变多少（巡视 −2 / 协语 −3，其余 −1）
func collapse_cost(eid: String, syn: bool) -> int:
	var E: Dictionary = boards.get(eid, {})
	var ef = E.get("synergy" if syn else "normal", {})
	return int(ef.get("declare_collapse", T.get("declare", {}).get("collapse", -1))) if ef is Dictionary else -1


# ---------- 时机 ----------

## 布局的时机展开成若干窗口说明；picks = 面板里「自选」的结果（按出现顺序）；给了 eid 时随机的那几处先从对这块本因有用的里抽（本作拟：不抽落空的）
func expand(lid: String, picks: Array, eid := "") -> Array:
	var out: Array = []
	var pi := [0]
	_expand(boards[lid].get("normal", {}), out, picks, pi, 0, eid)
	return out


func _expand(t: Dictionary, out: Array, picks: Array, pi: Array, skip: int, eid := "") -> void:
	match str(t.get("timing", "")):
		"now":
			out.append({"t": "now", "dur": float(t.get("dur", 45))})
		"now45":
			out.append({"t": "now", "dur": 45.0})
		"next_elite":
			out.append({"t": "elite"})
		"next_boss":
			out.append({"t": "boss"})
		"next_mid_boss":
			out.append({"t": "mid"})
		"next_elites":
			for k in int(t.get("n", 1)):
				out.append({"t": "elite"})
		"next_hordes":
			for k in int(t.get("n", 1)):
				out.append({"t": "horde", "cap": float(t.get("dur_cap", 30))})
		"stage_rest":
			out.append({"t": "stage", "min": float(t.get("min", 60)), "plus": str(t.get("plus", ""))})
		"next_cross":
			out.append({"t": "cross", "skip": skip, "cards": str(t.get("cards", "pick")), "n": int(t.get("n", 1))})
		"next_cross_card":
			out.append({"t": "cross", "skip": skip, "cards": "pick", "n": 1})
		"later_cross":
			for k in int(t.get("n", 1)):
				out.append({"t": "cross", "skip": 1 + k, "cards": str(t.get("cards", "random_noncombat")), "n": 1})
		"next_crosses":
			for k in int(t.get("n", 1)):
				out.append({"t": "cross", "skip": k, "cards": str(t.get("cards", "random_noncombat")), "n": 1})
		"all_crosses":
			out.append({"t": "cross_all", "cards": str(t.get("cards", "all_noncombat"))})
		"random":
			var opts: Array = PICK_DEFAULT.filter(func(x): return eid == "" or opt_why(eid, str(x)) == "")
			for k in mini(int(t.get("n", 1)), opts.size()):
				var j: int = _rng().randi() % opts.size()
				_expand({"timing": opts[j]}, out, picks, pi, skip)
				opts.remove_at(j)
		"pick":
			var of: Array = t.get("of", PICK_DEFAULT)
			var ch: String = str(picks[pi[0]]) if pi[0] < picks.size() else str(of[0])
			pi[0] += 1
			_expand({"timing": ch}, out, picks, pi, skip)
		"multi":
			for s in t.get("of", []):
				_expand(s, out, picks, pi, skip, eid)


## 布局里要自选的次数与每次的选项
func pick_specs(lid: String) -> Array:
	var out: Array = []
	_pick_specs(boards[lid].get("normal", {}), out)
	return out


func _pick_specs(t: Dictionary, out: Array) -> void:
	if str(t.get("timing", "")) == "pick":
		out.append(t.get("of", PICK_DEFAULT))
	elif str(t.get("timing", "")) == "multi":
		for s in t.get("of", []):
			_pick_specs(s, out)


func timing_text(lid: String) -> String:
	return _ttext(boards[lid].get("normal", {}))


func _ttext(t: Dictionary) -> String:
	var tm: Dictionary = T.get("timings", {})
	match str(t.get("timing", "")):
		"now":
			return "立刻 %d 秒" % int(t.get("dur", 45))
		"next_elites":
			return "接下来 %d 场精英" % int(t.get("n", 1))
		"next_hordes":
			return "接下来 %d 次敌群来袭" % int(t.get("n", 1))
		"next_crosses":
			return "接下来 %d 个路口" % int(t.get("n", 1))
		"random":
			return "随机 %d 个时机" % int(t.get("n", 1))
		"stage_rest":
			return "本阶段剩余（至少 %d 秒）+ 本阶段的 Boss" % int(t.get("min", 60))
		"pick":
			return "自选：" + " / ".join((t.get("of", PICK_DEFAULT) as Array).map(func(x): return TIMING_CN.get(str(x), str(x))))
		"multi":
			return " + ".join((t.get("of", []) as Array).map(func(x): return _ttext(x)))
		"next_cross":
			var c: String = {"first": "第 1 张卡", "pick_noncombat": "1 张非战斗卡", "all": "全部卡", "pick": "1 张卡", "encounter": "不期而遇卡"}.get(str(t.get("cards", "")), "")
			return "下一个路口" + (" · " + c if c != "" else "")
		"later_cross":
			return "之后的路口随机 %d 张非战斗卡" % int(t.get("n", 1))
	return str(tm.get(str(t.get("timing", "")), t.get("timing", "")))


## 本因效果文字（syn = 协语版）
func effect_text(eid: String, syn: bool) -> String:
	var E: Dictionary = boards[eid]
	var ef = E.get("synergy" if syn else "normal", {})
	if ef == null:
		return ""
	var s: Array = []
	for k in ef:
		var v = ef[k]
		match str(k):
			"atk_spd": s.append("全队攻速 +%d%%" % int(round(float(v) * 100.0)))
			"maxhp": s.append("最大生命 +%d%%" % int(round(float(v) * 100.0)))
			"sp_regen": s.append("技力回复 +%d%%" % int(round(float(v) * 100.0)))
			"ally": s.append({"drone": "斗志昂扬无人机助战", "guard": "友方盾卫助战", "operator": "精英干员临时加入（协语效果暂未开放）"}.get(str(v), str(v)))
			"heal_end": s.append("时机结束时回复 %d%% 生命" % int(round(float(v) * 100.0)))
			"maxhp_perm": s.append("最大生命 +%d%%（永久）" % int(round(float(v) * 100.0)))
			"ingots_end": s.append("时机结束时源石锭 +%d" % int(v))
			"relic": s.append("得到 1 件藏品")
			"heal_per_target": s.append("每个时机立即回复 %d%% 生命" % int(round(float(v) * 100.0)))
			"ingots_per_target": s.append("每个时机立即源石锭 +%d" % int(v))
			"ingot_mult": s.append("时机内拾取的源石锭 ×%d" % int(v))
			"heal_mult": s.append("时机内回复 ×%d" % int(v))
			"shield": s.append("护盾 +%d 层" % int(v))
			"card": s.append({"shop": "那张卡变诡意行商", "emergency": "那张卡变紧急作战", "rest": "那张卡变安全的角落", "ending2_omen": "那张卡变「木裂前兆」", "sacrifice": "那张卡变失与得", "encounter": "那张卡变不期而遇", "wish": "那张卡变得偿所愿", "ahead": "那张卡变先行一步"}.get(str(v), str(v)))
			"shop_price": s.append("售价 −%d%%" % int(round(-float(v) * 100.0)))
			"reveal": s.append("那个路口的卡全部翻开")
			"declare_collapse": s.append("这次宣告坍缩值 −%d" % absi(int(v)))
	return "，".join(s)


# ---------- 宣告 ----------

## 返回宣告成没成；quiet = 面板自己放宣告演出，不再弹横幅
func declare(lid: String, eid: String, picks: Array = [], quiet := false) -> bool:
	if not (hand.has(lid) and hand.has(eid)) or why_now(lid, eid, picks) != "":
		return false
	var specs: Array = expand(lid, picks, eid).filter(func(w): return void_why(eid, w) == "")
	if specs.is_empty():   # 自选全选在落空的地方：不消耗
		return false
	var syn: bool = synergy(lid, eid)
	var E: Dictionary = boards[eid]
	var ef: Dictionary = E.get("synergy", {}) if syn else E.get("normal", {})
	if syn and str(ef.get("ally", "")) == "operator":
		ef = E.get("normal", {})   # 精英干员临时加入下批做：协语只结算普通版（docs/411 §2.3）
	hand.erase(lid)
	hand.erase(eid)
	var cm = g.mech("collapse")
	if cm != null:
		cm.add(float(ef.get("declare_collapse", T.get("declare", {}).get("collapse", -1))), "totem")
	# 每个时机立即结算的（呼救 / 满足）
	if ef.has("heal_per_target"):
		g.combat.heal(g.max_hp * float(ef.heal_per_target) * specs.size(), "密文板")
	if ef.has("ingots_per_target"):
		_gain(int(ef.ingots_per_target) * specs.size())
	_did += 1
	for sp in specs:
		_wid += 1
		var w: Dictionary = sp.duplicate()
		w.merge({"id": _wid, "did": _did, "ef": ef, "kind": _kind(eid), "st": "wait", "t0": g.t, "name": "%s · %s" % [boards[lid].name, E.name], "l": lid, "e": eid, "syn": syn, "deals": _deals})
		wins.append(w)
	log_decl.append([snappedf(g.t, 0.1), str(boards[lid].name), str(E.name), syn])
	uses[str(boards[lid].name)] = int(uses.get(str(boards[lid].name), 0)) + 1
	uses[str(E.name)] = int(uses.get(str(E.name), 0)) + 1
	if not quiet:
		g.vfx.show_banner("宣告：%s · %s%s" % [boards[lid].name, E.name, "（柯瓦狄协语）" if syn else ""])
	Sfx.play("relic", -4.0, 0.8, 0.0)
	g.fx.append({"kind": "ring", "pos": g.ppos, "r": 140.0, "life": 0.6, "max": 0.6, "col": COLS.get(str(boards[lid].color), Color.WHITE)})
	_tick_windows(0.0)
	return true


## 密文板发源石锭：记下自己发了多少（憧憬不把这部分再翻倍）
func _gain(n: int) -> void:
	var t0: int = int(g.telemetry.ingots_got)
	g.rfx.gain_ingots(n, "密文板 · ")
	_own_ing += int(g.telemetry.ingots_got) - t0


## 这一局到现在拾取的源石锭（花掉的不扣，熔铸进池的也算；不含密文板自己发的）
func _ing_sum() -> int:
	return int(g.telemetry.ingots_got) - _own_ing


# ---------- 每帧 ----------

func on_world_tick(dt: float) -> void:
	if not _started:
		_started = true
		_start_hand()
	if _price_restore > 0.0 and g.state == g.S.PLAY:
		g.shop_price_mult /= _price_restore
		_price_restore = 0.0
	_tick_windows(dt)
	_tick_allies(dt)
	for gd in guards:
		if gd.get("demo", false):
			gd.pos = g.ppos + Vector2(150, 10)   # 审图开关 --totem=allies：盾卫跟着队长，截图里总在画面中
	if _demo_t == -1.0:
		_demo_t = INF
		for a in Cfg.dev_args():
			if a.begins_with("--totemdemo="):
				_demo_t = float(a.substr(12))
	if _demo_t < INF:
		if g.t >= _demo_t and g.state == g.S.PLAY:
			_demo_t = INF
			_demo_done = true   # 演示只开一次；之后机器人也不自动宣告，录像里只有演示这一次
			open_panel()
		return
	if _demo_done:
		return
	if g.bot != null:
		_bot_tick(dt)


func _start_hand() -> void:
	for a in Cfg.dev_args():
		if a == "--totem=boss2":
			for b in T.get("boards", []):
				if (b.get("normal", {}) as Dictionary).has("only_with"):
					give(str(b.id), true)
		elif a == "--totem=demo":
			for nm in ["猎手", "眼睛", "歌唱", "惊讶", "呼救"]:
				for b in T.get("boards", []):
					if str(b.name) == nm:
						give(str(b.id), true)
		elif a == "--totem=allies":   # 审图用（11-30）：开局直接放一架无人机 + 一个盾卫，不走宣告
			var gd0: Dictionary = T.get("allies", {}).get("guard", {})
			var hp0: float = maxf(100.0, g.max_hp) * float(gd0.get("hp_mult", 2.0))
			drones.append({"w": -1, "t": 0.0, "end": 1.0e9})
			guards.append({"w": -1, "pos": g.ppos + Vector2(150, 10), "hp": hp0, "maxhp": hp0, "end": 1.0e9, "demo": true})
		elif a.begins_with("--totem=all"):
			for b in T.get("boards", []):
				if _in_pool(b):
					give(str(b.id), true)
	for st in T.get("drops", {}).get("start", []):
		var pool: Array = []
		var col := ""
		if not hand.is_empty():
			col = str(boards[hand[-1]].color)
		for b in T.get("boards", []):
			if str(b.pos) == str(st[0]) and str(b.rarity) == str(st[1]) and _in_pool(b) and (col == "" or str(b.color) == col):
				pool.append(str(b.id))
		if not pool.is_empty():
			give(pool[_rng().randi() % pool.size()], true)
	drops = 0


func _tick_windows(dt: float) -> void:
	var horde_start: bool = g.horde_warn > 0.0 and _prev_warn <= 0.0
	_prev_warn = g.horde_warn
	var stage_change: bool = _prev_threat >= 0 and g.threat != _prev_threat
	_prev_threat = g.threat
	var new_elites: Array = []
	for e in g.enemies:
		if e.elite and not e.dead and not e.boss and not _seen_elites.has(int(e.id)):
			_seen_elites[int(e.id)] = true
			new_elites.append(int(e.id))
	var el_n := {}        # 宣告号 → 这一帧占了几只新精英：同一次宣告的几处依次往后排，不同宣告可以落在同一只上
	var horde_by := {}    # 宣告号 → 这次敌群已经占了
	var playing: bool = g.state == g.S.PLAY
	for w in wins:
		if w.st == "done":
			continue
		match str(w.t):
			"now":
				if w.st == "wait":
					_open(w, g.t + float(w.dur))
			"elite":
				if w.st == "wait":
					var q: int = int(el_n.get(int(w.get("did", 0)), 0))
					if q < new_elites.size():
						el_n[int(w.get("did", 0))] = q + 1
						w.target = new_elites[q]
						_open(w, g.t + 40.0)
				else:
					var e = g.enemies_sys.by_id(int(w.target))
					if e == null or e.dead:
						w.end = g.t
			"boss", "mid":
				if w.st == "wait":
					for b in g.bosses:
						if not b.dead and (w.t == "boss" or not _final_boss(b)):
							w.target = int(b.id)
							_open(w, INF)
							break
				else:
					var b = g.enemies_sys.by_id(int(w.target))
					if b == null or b.dead:
						w.end = g.t
				if w.st == "wait" and w.t == "mid" and mids_left() <= 0:
					w.st = "done"   # 中期 Boss 都打完了，等不到了
			"horde":
				if w.st == "wait" and horde_start and not horde_by.has(int(w.get("did", 0))):
					horde_by[int(w.get("did", 0))] = true
					_open(w, g.t + float(w.cap))
			"cross", "cross_all":
				if w.st == "on" and playing:   # 那个路口选完卡、面板都关了：结算（docs/394 §5.5）
					if w.t == "cross":
						w.end = g.t
					else:
						w.st = "wait"
						_settle(w)
				if w.st == "wait" and playing and crosses_left() <= 0:
					w.st = "done"
			"stage":
				if w.st == "wait":
					_open(w, INF)
					w.stage_end = false
				else:
					if stage_change:
						w.stage_end = true
					var boss_live: bool = g.bosses.any(func(b): return not b.dead)
					var age: float = g.t - float(w.t_open)
					if (w.stage_end and age >= float(w.min) and not (str(w.plus) != "" and boss_live)) or age >= 600.0:
						w.end = g.t
		if w.st == "on" and g.t >= float(w.get("end", INF)):
			_close(w)
	wins = wins.filter(func(w): return w.st != "done")


func _open(w: Dictionary, end: float) -> void:
	w.st = "on"
	w.t_open = g.t
	w.end = end
	w.ing0 = _ing_sum()
	w.heal0 = _heal_sum()
	if str(w.kind) == "fight":
		var ef: Dictionary = w.ef
		fight_mods(w)
		match str(ef.get("ally", "")):
			"drone":
				drones.append({"w": int(w.id), "t": 0.0, "end": minf(end, g.t + float(T.get("allies", {}).get("drone", {}).get("max_dur", 60)))})
			"guard":
				var gd: Dictionary = T.get("allies", {}).get("guard", {})
				var hp: float = g.max_hp * float(gd.get("hp_mult", 2.0))
				guards.append({"w": int(w.id), "pos": g.ppos + Vector2(40, 0), "hp": hp, "maxhp": hp, "end": minf(end, g.t + float(gd.get("max_dur", 60)))})


## 战斗类时机生效期间的属性修正（来源 totem_<id>）；Boss 测试台还原开着的时机时也调（run/boss_bench.gd _restore_totem，12-22 三次复核）
func fight_mods(w: Dictionary) -> void:
	var ef: Dictionary = w.ef
	var src := "totem_%d" % int(w.id)
	if ef.has("atk_spd") and g.stats.has_stat(&"op_aspd"):
		g.stats.add(&"op_aspd", "mult", 1.0 + float(ef.atk_spd), src)
	if ef.has("maxhp") and g.stats.has_stat(&"max_hp"):
		g.stats.add(&"max_hp", "mult", 1.0 + float(ef.maxhp), src)
	if ef.has("sp_regen") and g.stats.has_stat(&"op_skill_sp"):
		g.stats.add(&"op_skill_sp", "mult", 1.0 + float(ef.sp_regen), src)


func _close(w: Dictionary) -> void:
	w.st = "done"
	g.stats.remove_source("totem_%d" % int(w.id))
	g.hp = minf(g.hp, g.max_hp)
	drones = drones.filter(func(d): return int(d.w) != int(w.id))
	guards = guards.filter(func(d): return int(d.w) != int(w.id))
	_settle(w)


## 「经过」类：每个时机结束时结算一次
func _settle(w: Dictionary) -> void:
	var ef: Dictionary = w.ef
	if ef.has("heal_end"):
		g.combat.heal(g.max_hp * float(ef.heal_end), "密文板")
	if ef.has("ingots_end"):
		_gain(int(ef.ingots_end))
	if ef.has("shield"):
		g.shield += int(ef.shield)
	if ef.has("maxhp_perm"):
		g.rfx._apply_stat("max_hp", "mult", 1.0 + float(ef.maxhp_perm), "totem_perm_%d" % int(w.id), "")
	if ef.has("relic"):
		g.endg._gain_lane_relic("", [])
	if ef.has("ingot_mult") and w.has("ing0"):
		var got: int = maxi(0, _ing_sum() - int(w.ing0))
		if got > 0:
			_gain(int(got * (float(ef.ingot_mult) - 1.0)))
	if ef.has("heal_mult") and w.has("heal0"):
		var hh: float = _heal_sum() - float(w.heal0)
		if hh > 0.0:
			g.combat.heal(hh * (float(ef.heal_mult) - 1.0), "密文板", "", 1)   # combat.HEAL_NO_MULT


func _heal_sum() -> float:
	var s := 0.0
	for k in g.heal_log:
		s += float(g.heal_log[k])
	return s


# ---------- 路口 ----------

## endings._show_deck 发牌前调：等着这个路口的时机改卡；结算等选完卡、面板都关了（_tick_windows）
func on_deck(deck: Array) -> void:
	if deck.is_empty():
		return   # 这个路口不会弹面板（endings._show_deck），不算数
	_deals += 1
	for w in wins:
		if w.st != "wait":
			continue
		var t: String = str(w.t)
		if t == "cross":
			if _deals - int(w.deals) - 1 != int(w.skip):
				continue
		elif t != "cross_all":
			continue
		_apply_cards(deck, w)
		_open(w, INF)


## 本因的 card → 路口卡种
const CARD_TYPE := {"shop": "shop", "emergency": "elite", "rest": "rest", "wish": "wish", "ending2_omen": "incident", "encounter": "incident"}


func _apply_cards(deck: Array, w: Dictionary) -> void:
	var ef: Dictionary = w.ef
	if ef.get("reveal", false):
		for c in deck:
			if str(c.type) == "fog" and not c.get("must", false):
				c.type = g.endg._fog_type()
				if c.type == "incident":
					c.event = g.endg._pick_common()
					if str(c.event) == "":
						c.type = "wish"
	var card: String = str(ef.get("card", ""))
	if not CARD_TYPE.has(card):
		return
	var pick: String = str(w.cards)
	var idx: Array = []
	for i in deck.size():
		var c: Dictionary = deck[i]
		if c.get("must", false):
			continue
		if pick in ["pick_noncombat", "random_noncombat", "all_noncombat", "encounter"] and str(c.type) == "elite" and not c.has("_tt"):
			continue
		idx.append(i)
	if pick == "encounter":   # 树冠：指「不期而遇」；没有就取一张非战斗卡
		var inc: Array = idx.filter(func(i): return str(deck[i].type) == "incident")
		if not inc.is_empty():
			idx = inc
	if pick != "all" and pick != "all_noncombat":
		# 只改一张：先挑别的宣告没改过、本来也不是这种卡的，免得两次宣告落在同一张上
		for ok in [func(i): return not deck[i].has("_tt"), func(i): return str(deck[i].type) != CARD_TYPE[card]]:
			var q: Array = idx.filter(ok)
			if not q.is_empty():
				idx = q
		if not idx.is_empty():
			idx = [idx[_rng().randi() % idx.size()] if pick == "random_noncombat" else idx[0]]
	else:
		var q2: Array = idx.filter(func(i): return not deck[i].has("_tt"))
		if not q2.is_empty():
			idx = q2
	for i in idx:
		var c: Dictionary = deck[i]
		var ev := ""
		if card == "encounter":
			ev = str(c.get("event", "")) if str(c.type) == "incident" else str(g.endg._pick_common())
			if ev == "":
				continue   # 事件都出过了：这张不改
		elif card == "ending2_omen":
			ev = "sami_omen_winter"   # 「木裂前兆」事件随结局线事件一批做（docs/410 §2.1）；事件表里没有时翻开即关
			c.must = true
			c.ends = ["winter"]
		c.type = CARD_TYPE[card]
		c.erase("event")
		if ev != "":
			c.event = ev
		c.erase("fog")
		c.erase("double")
		c.trade = not c.get("must", false) and g.endg._is_trade(c)
		c["_tt"] = true
	if ef.has("shop_price") and card == "shop" and not idx.is_empty():
		var k: float = 1.0 + float(ef.shop_price)
		if _price_restore <= 0.0 or k < _price_restore:   # 同一个路口两份打折不叠乘，取低的
			g.shop_price_mult *= k / (_price_restore if _price_restore > 0.0 else 1.0)
			_price_restore = k


# ---------- 友军（协语） ----------

func _tick_allies(dt: float) -> void:
	var D0: Dictionary = T.get("allies", {}).get("drone", {})
	for d in drones:
		d.t = float(d.t) - dt
		if d.t <= 0.0:
			d.t = float(D0.get("interval", 0.8))
			var near = g.enemies_sys.nearest(1, 320.0, g.ppos)
			if not near.is_empty():
				var e = near[0]
				var dmg: float = float(D0.get("atk_base", 30.0)) * float(D0.get("atk_mult", 0.6)) * (g.stats.value(&"op_atk") if g.stats.has_stat(&"op_atk") else 1.0)
				g.combat.damage(e, dmg, g.combat.make_hit("援护"))   # 共享来源「援护」（支援、远程物理弹）
				_shots.append([e.pos, g.t])
	drones = drones.filter(func(d): return g.t < float(d.end))
	var G0: Dictionary = T.get("allies", {}).get("guard", {})
	var tr: float = float(G0.get("taunt_r", 180))
	for gd in guards:
		for j in g.enemies_sys.query(gd.pos, tr):
			var e: Dictionary = g.enemies[j]
			if e.dead or e.boss or e.pos.distance_to(gd.pos) > tr:
				continue
			if not e.get("_tt", false):
				e["_tt"] = true   # 第一次被盾卫吸引：头顶冒一下「!」（只画，11-30 协调人：范围本是本作拟，不画圆盘）
				_marks.append([e, g.t])
			var off: Vector2 = gd.pos - e.pos
			var dd: float = off.length()
			if dd > 20.0:
				e.pos += off / dd * minf(dd - 20.0, 60.0 * dt)   # 吸引：往盾卫身上靠
			else:
				gd.hp = float(gd.hp) - float(e.dmg) * dt
				if g.t - float(gd.get("hurt_t", -9.0)) > 0.6:
					gd.hurt_t = g.t   # 只画：受击闪白（持续挨打时最多每 0.6 秒闪一下，不整个发白）
	guards = guards.filter(func(d): return g.t < float(d.end) and float(d.hp) > 0.0)


# ---------- 机器人 ----------

func _bot_tick(dt: float) -> void:
	_bot_t -= dt
	if _bot_t > 0.0 or g.state != g.S.PLAY:
		return
	_bot_t = 2.0
	var ps: Array = pairs()
	if ps.is_empty():
		return
	var best: Array = ps[0]
	var bs := -INF
	for p in ps:
		var s: float = 2.0 if synergy(p[0], p[1]) else 0.0
		if _kind(p[1]) == "fight":
			s += 1.0 if g.bosses.any(func(b): return not b.dead) else -0.5
		if (boards[p[0]].get("normal", {}) as Dictionary).has("only_with"):
			s += 10.0
		if s > bs:
			bs = s
			best = p
	declare(best[0], best[1], _bot_picks(best[0], best[1]))


## 自选的每一处：Boss 在场先选 Boss，否则选第一个对这块本因有用的
func _bot_picks(lid: String, eid := "") -> Array:
	var out: Array = []
	var boss_live: bool = g.bosses.any(func(b): return not b.dead)
	for of in pick_specs(lid):
		var ok: Array = (of as Array).filter(func(x): return eid == "" or opt_why(eid, str(x)) == "")
		if ok.is_empty():
			ok = of
		out.append("next_boss" if boss_live and ok.has("next_boss") else str(ok[0]))
	return out


## 面板里机器人（autotest 非批跑、录像）选哪项：布局 → 第一对能配的；本因 → 协语优先；自选 → 第一个；取消排最后
func choice_bot() -> int:
	if g.bosses.any(func(b): return not b.dead):
		for i in g.choices.size():
			if str(g.choices[i].get("id", "")) == "P:next_boss":
				return i
	for i in g.choices.size():
		if not g.choices[i].get("disabled", false) and str(g.choices[i].get("id", "")) != "back":
			return i
	return 0


# ---------- 面板（玩家） ----------

## 自动玩家（run/auto_play.gd）：手里有能配的一对就照玩家那样打开面板；选哪对走机器人策略（choice_pick 的 "auto"）
func auto_open() -> bool:
	if pairs_n() <= 0:
		return false
	open_panel()
	return true


func on_key(k: int) -> bool:
	if k != KEY_T or g.state != g.S.PLAY or g.bot != null:
		return false
	open_panel()
	return true


## 触屏按钮：手里有能宣告的就带上几对
func touch_btn() -> String:
	if g.state != g.S.PLAY:
		return ""
	var n := pairs_n()
	return "密文×%d" % n if n > 0 else "密文"


## 能宣告几对（HUD 每帧问）：手牌、剩下的路口、中期 Boss 有变才重算，每半秒看一次
var _np := 0
var _np_key := 0
var _np_t := -9.0


func pairs_n() -> int:
	if g.t - _np_t < 0.5 and g.t >= _np_t:
		return _np
	_np_t = g.t
	var k: int = hash([hand, crosses_left(), mids_left()])
	if k != _np_key:
		_np_key = k
		_np = pairs().size()
	return _np


## HUD 状态行：开着的战斗时机，写本因名和还剩几秒（同一块本因开着几处只写最晚结束的）
const _NO_ST: Array = []


func status_items() -> Array:
	if wins.is_empty():
		return _NO_ST
	var by := {}
	for w in wins:
		if w.st != "on" or str(w.t) == "cross" or str(w.t) == "cross_all":
			continue
		var e: String = str(w.e)
		if not by.has(e) or float(w.end) > float(by[e].end):
			by[e] = w
	var out: Array = []
	for e in by:
		var w: Dictionary = by[e]
		var nm: String = str(boards[e].name)
		var fin: bool = float(w.end) < 1.0e8
		var left: float = maxf(0.0, float(w.end) - g.t) if fin else 0.0
		out.append([("%s %d 秒" % [nm, int(ceil(left))]) if fin else "%s · %s" % [nm, "本阶段" if str(w.t) == "stage" else "Boss 战"], COLS.get(str(boards[e].color), Color.WHITE),
			clampf(left / maxf(1.0, float(w.end) - float(w.t_open)), 0.0, 1.0) if fin else -1.0])
	return out


func hud_key_sig():
	return -1 if g.touch.active or g.bot != null and not Cfg.dev_args().has("--totemkey") else pairs_n() * 2 + int(Pad.using)


## 桌面底栏冲刺行左边的空位：有能宣告的一对时画「T 密文 ×n」（hud_v3 转来，p = 这一行的底线左端）
func hud_key_row(hv, p: Vector2, s: float) -> void:
	if g.touch.active or g.bot != null and not Cfg.dev_args().has("--totemkey"):
		return
	var n := pairs_n()
	if n <= 0:
		return
	var x: float = p.x + hv.key_box(p, "Y" if Pad.using else "T", s) + 5.0 * s
	var fs: int = int(round(8.5 * s))
	hv.h.v2.txt(Vector2(x, p.y), "密文", fs, Color(hv.WHITE, 0.88))
	hv.h.v2.txt(Vector2(x + hv.h.v2.twidth("密文", fs) + 4.0 * s, p.y), "×%d" % n, fs, hv.GREY)


func on_touch_btn() -> void:
	if g.state == g.S.PLAY:
		open_panel()


const PAGE := 2   # 面板一行最多 4 张卡：不超过 3 块全放 +「取消」；超过 3 块每页 2 块 +「下一页」+「取消」


var _pn = null   # 密文宣告面板（themes/sami/ui/totem_panel.gd，docs/397 §8 方向 A 精修 v2，用户 11-25 认可）


func open_panel() -> void:
	if not Cfg.dev_args().has("--totemcards"):   # --totemcards：退回旧的三选一卡片面板（对照用）；自绘面板没有布局也能打开（看前路和进行中的宣告）
		_open_overlay()
		return
	if layouts().is_empty():
		g.vfx.show_banner("手里没有布局密文板")
		return
	_ui = {"step": "L", "picks": [], "page": 0}
	_show_layouts()


## 自绘面板：暂停沿用选卡状态；g.choices 只放一项 "auto"（机器人 / 自动模式按 choice_bot → choice_pick 走自动宣告），玩家输入全在面板里
func _open_overlay() -> void:
	if _pn == null or not is_instance_valid(_pn):
		_pn = load("res://themes/sami/ui/totem_panel.gd").new(self)
		g.panel.get_parent().add_child(_pn)
	_pn.get_parent().move_child(_pn, -1)
	_ui = {"step": "A"}
	g.choices = [{"kind": "mech", "mech": id, "id": "auto", "name": "自动宣告", "desc": "", "icon": "e_event", "chips": []}]
	g.choice_kind = "mech"
	g.panel.visible = false
	g.state = g.S.CHOICE
	_pn.open()


## 同一块板合并成一张卡（名字后写 ×n）；能配的排前面
func _grouped(ids: Array, ok_fn: Callable) -> Array:
	var seen: Dictionary = {}
	var order: Array = []
	for bid in ids:
		if not seen.has(bid):
			seen[bid] = 0
			order.append(bid)
		seen[bid] = int(seen[bid]) + 1
	var good: Array = order.filter(func(b): return ok_fn.call(b))
	var bad: Array = order.filter(func(b): return not ok_fn.call(b))
	return (good + bad).map(func(b): return [b, int(seen[b])])


func _page(items: Array, opts_fn: Callable) -> Array:
	var n: int = items.size()
	var per: int = n if n <= PAGE + 1 else PAGE
	var pages: int = maxi(1, int(ceil(n / float(maxi(1, per)))))
	var p: int = int(_ui.get("page", 0)) % pages
	_ui.page = p
	var opts: Array = []
	for it in items.slice(p * per, p * per + per):
		opts.append(opts_fn.call(it))
	if pages > 1:
		opts.append({"kind": "mech", "mech": id, "id": "next", "name": "下一页", "desc": "第 %d / %d 页" % [p + 1, pages], "icon": "e_event", "chips": [], "cat": "翻页  MORE", "col": Color(0.6, 0.7, 0.8)})
	opts.append(_cancel())
	return opts


func _show_layouts() -> void:
	_ui.step = "L"
	var items: Array = _grouped(layouts(), func(lid): return effects().any(func(e): return why_not(lid, e) == ""))
	var opts: Array = _page(items, func(it):
		var lid: String = it[0]
		var b: Dictionary = boards[lid]
		var ok: bool = effects().any(func(e): return why_not(lid, e) == "")
		var o := {"kind": "mech", "mech": id, "id": "L:" + lid, "name": str(b.name) + (" ×%d" % int(it[1]) if int(it[1]) > 1 else ""), "desc": "时机：" + timing_text(lid) + ("" if ok else "（手里没有能配的本因）"),
			"icon": "e_event", "cat": "布局 · %s · %s  LAYOUT" % [CN_COL.get(str(b.color), ""), CN_RAR.get(str(b.rarity), "")], "chips": [], "col": COLS.get(str(b.color), Color.WHITE)}
		if not ok:
			o.disabled = true
		return o)
	g.panel_ui.show_choices("宣告密文板 · 选布局", opts, "mech", "布局决定何时生效 · 本因 %d 块 · 宣告后坍缩值 −1" % effects().size(), int(_ui.get("shown", 0)) > 0)
	_ui.shown = 1


func _cancel() -> Dictionary:
	return {"kind": "mech", "mech": id, "id": "back", "name": "取消", "desc": "回到战斗，不消耗密文板", "icon": "exit", "chips": [], "cat": "取消  CANCEL", "col": Color(0.6, 0.6, 0.65)}


func _effects_panel(lid: String) -> void:
	if str(_ui.get("step", "")) != "E":
		_ui.page = 0
	_ui.step = "E"
	_ui.lid = lid
	var items: Array = _grouped(effects(), func(eid): return why_not(lid, eid) == "")
	var opts: Array = _page(items, func(it):
		var eid: String = it[0]
		var b: Dictionary = boards[eid]
		var why := why_not(lid, eid)
		var syn: bool = why == "" and synergy(lid, eid)
		var txt: String = effect_text(eid, syn)
		if syn and str(b.get("synergy", {}).get("ally", "")) == "operator":
			txt = effect_text(eid, false) + "（协语效果暂未开放）"
		var chips: Array = []
		if syn:
			chips.append(["柯瓦狄协语", Color(1.0, 0.85, 0.45)])
		var o := {"kind": "mech", "mech": id, "id": "E:" + eid, "name": str(b.name) + (" ×%d" % int(it[1]) if int(it[1]) > 1 else ""), "desc": txt if why == "" else "%s（%s）" % [txt, why], "icon": "e_event", "chips": chips, "cat": "本因 · %s · %s  CAUSE" % [CN_COL.get(str(b.color), ""), CN_RAR.get(str(b.rarity), "")], "col": COLS.get(str(b.color), Color.WHITE)}
		if why != "":
			o.disabled = true
		return o)
	g.panel_ui.show_choices("宣告「%s」· 选本因" % boards[lid].name, opts, "mech", "时机：" + timing_text(lid), true)


func _pick_panel(of: Array) -> void:
	_ui.step = "P"
	var opts: Array = []
	for t in of:
		opts.append({"kind": "mech", "mech": id, "id": "P:" + str(t), "name": TIMING_CN.get(str(t), str(t)), "desc": "这一份在%s生效" % TIMING_CN.get(str(t), str(t)), "icon": "e_event", "chips": [], "cat": "时机  TIMING", "col": Color(0.42, 0.66, 1.0)})
	opts.append(_cancel())
	g.panel_ui.show_choices("宣告「%s · %s」· 自选时机" % [boards[_ui.lid].name, boards[_ui.eid].name], opts, "mech", "这块布局要你选一次在什么时候生效", true)


## progression.pick 在 choice_kind == "mech" 时转到这里
func choice_pick(i: int) -> void:
	var o: Dictionary = g.choices[i]
	var oid: String = str(o.get("id", ""))
	if oid == "auto":   # 自绘面板开着时机器人选「自动宣告」：关面板，按机器人策略宣告
		if _demo_done and _pn != null and is_instance_valid(_pn) and _pn.visible and _pn._ready_to_declare():
			_pn._declare()   # 演示录像（--totemdemo）：按面板里已选的组合宣告，放宣告演出（演出结束面板自己关）
			return
		if _pn != null and is_instance_valid(_pn):
			_pn.visible = false
		_end_panel()
		_bot_t = 0.0
		_bot_tick(0.0)
		return
	if oid == "back":
		_end_panel()
		return
	if o.get("disabled", false):
		Sfx.play("ui_move", -6.0, 0.7)
		return
	Sfx.play("ui_ok", -6.0)
	if oid == "next":
		_ui.page = int(_ui.get("page", 0)) + 1
		if str(_ui.step) == "E":
			_effects_panel(str(_ui.lid))
		else:
			_show_layouts()
		return
	if oid.begins_with("L:"):
		_effects_panel(oid.substr(2))
	elif oid.begins_with("E:"):
		_ui.eid = oid.substr(2)
		_ui.specs = pick_specs(str(_ui.lid))
		_next_pick()
	elif oid.begins_with("P:"):
		_ui.picks.append(oid.substr(2))
		_next_pick()


func _next_pick() -> void:
	var done: int = (_ui.picks as Array).size()
	if done < (_ui.specs as Array).size():
		_pick_panel(_ui.specs[done])
		return
	var lid: String = _ui.lid
	var eid: String = _ui.eid
	var picks: Array = _ui.picks
	_end_panel()
	declare(lid, eid, picks)


func _end_panel() -> void:
	_ui = {}
	g.panel.visible = false
	g.state = g.S.PLAY
	g.check_pending()


# ---------- 画面 ----------
# 协语友军用原作精灵（tools/sami_totem_px.py：PRTS Spine 像素化 + A1 月光，11-30）：
#   友方盾卫 = 原作装置「盾卫」（trap_024_npcsld），斗志昂扬无人机 = 原作敌人「斗志昂扬无人机」（enemy_1106_byokai）。
# 盾卫吸引范围（本作拟，原作盾卫只有「列阵！」更易被攻击）不画范围，被吸引的敌人头顶冒「!」；接地影统一用 g.tex.shadow（A1 右下软影）。
const ArtLib = preload("res://scripts/art.gd")
const GUARD_FPS := 2.0     # 原作 Idle 2 秒 4 帧
const DRONE_FPS := 3.16    # 原作 Idle 1.27 秒 4 帧


func _spr(name: String, frame: int, pos: Vector2, anchor: Vector2, col := Color.WHITE) -> void:
	var tx: Texture2D = g.tex.get(name)
	if tx == null:
		tx = ArtLib.tex(name)
		if tx == null:
			return
		g.tex[name] = tx   # vfx.spr 按 g.tex 取图：首次画时登记
	g.vfx.spr(name, 4, frame, pos, Game.PX / ArtLib.hires_of(tx), false, col, anchor)


## 刚拿到的板：板面在「密文板「…」」那行字上面跟着往上飘（0.9 秒，先从中线展开、再淡出）；几块一起到就左右排开
const GOT_T := 0.9
const GOT_N := 24
const ICONS_S := preload("res://themes/sami/ui/board_icons_s.png")   # tools/sami_board_icons.py


func draw_air(_w) -> void:
	if _got.is_empty():
		return
	_got = _got.filter(func(x): return g.t >= float(x[1]) and g.t - float(x[1]) < GOT_T)
	var UIp = load("res://themes/sami/ui/totem_panel.gd")
	for i in _got.size():
		var u: float = (g.t - float(_got[i][1])) / GOT_T
		var rows: int = clampi(int(ceil(u / 0.12 * 6.0)), 1, 6) * 4
		var src: Rect2 = UIp.icon_src(str(_got[i][0]), GOT_N)
		src = Rect2(src.position + Vector2(0, (GOT_N - rows) / 2), Vector2(GOT_N, rows))
		var p: Vector2 = (_got[i][2] + Vector2((i - (_got.size() - 1) / 2.0) * 60.0, -158.0 - 26.0 * minf(1.0, u * 1.6))).round()
		g.wcv.draw_texture_rect_region(ICONS_S, Rect2(p - Vector2(GOT_N, rows), Vector2(GOT_N, rows) * 2.0), src, Color(1, 1, 1, 1.0 if u < 0.7 else (0.66 if u < 0.85 else 0.33)))


func draw_ground(_w) -> void:
	var cv = g.wcv
	if Cfg.dev_args().has("--totemdbg"):
		_draw_debug(cv)   # 原脚下调试字（布局 / 本因张数、时机倒计时）：只在调试开关下画，正式局不画（11-30 协调人）
	_shots = _shots.filter(func(x): return g.t - float(x[1]) < 0.08)
	var dpos: Vector2 = g.ppos + Vector2(-52, -98) + Vector2(0, sin(g.t * 4.0) * 3.0)   # 悬停在队长左上、头顶之外（不压干员）
	for sh in _shots:
		cv.draw_line(dpos + Vector2(0, 8), sh[0], Color(1.0, 0.85, 0.5, 0.9), 2.0)
	for gd in guards:
		g.vfx.shadow(gd.pos + Vector2(2, 2), 1.5)
		var fr: int = int(g.t * GUARD_FPS) % 4
		var hit: bool = float(gd.get("hurt_t", -9.0)) > g.t - 0.08
		_spr("totem_guard", fr, gd.pos, Vector2(0.5, 1.0), Color(1.25, 1.25, 1.25) if hit else Color.WHITE)
		var hp: float = clampf(float(gd.hp) / maxf(1.0, float(gd.maxhp)), 0.0, 1.0)
		var top: Vector2 = gd.pos + Vector2(-16, -88)   # 头顶上方（盾卫约 78 世界像素高）
		cv.draw_rect(Rect2(top - Vector2(1, 1), Vector2(34, 5)), Color(0.07, 0.11, 0.16, 0.85))
		cv.draw_rect(Rect2(top, Vector2(32.0 * hp, 3)), Color(0.55, 0.92, 0.66, 0.95))
	for d in drones:
		g.vfx.spr("shadow", 1, 0, g.ppos + Vector2(-46, -10), Game.PX * 1.0)   # 悬停机的影子落在正下方偏右的地面
		_spr("totem_drone", int(g.t * DRONE_FPS) % 4, dpos, Vector2(0.5, 0.5))
	_marks = _marks.filter(func(x): return g.t - float(x[1]) < 0.7 and not x[0].dead)
	for mk in _marks:   # 最后画：不被盾卫精灵盖住；抬到敌人头顶之上
		_bang(cv, mk[0].pos + Vector2(0, -float(mk[0].get("r", 14.0)) - 46.0), (g.t - float(mk[1])) / 0.7)


## 被吸引的敌人头顶的「!」：像素块拼的感叹号（暖白 + 深冷描边），先弹起再淡出
func _bang(cv, p: Vector2, k: float) -> void:
	var a: float = 1.0 - smoothstep(0.6, 1.0, k)
	var up: float = -6.0 * minf(1.0, k * 5.0)
	var o: Vector2 = (p + Vector2(0, up)).round()
	var dark := Color(0.11, 0.15, 0.2, a)
	var lite := Color(1.0, 0.93, 0.72, a)
	# 1 美术像素 = 2 世界像素：亮芯 2×5 + 2×2 点，外包 1 像素深描边
	cv.draw_rect(Rect2(o + Vector2(-4, -16), Vector2(8, 14)), dark)
	cv.draw_rect(Rect2(o + Vector2(-4, 0), Vector2(8, 8)), dark)
	cv.draw_rect(Rect2(o + Vector2(-2, -14), Vector2(4, 10)), lite)
	cv.draw_rect(Rect2(o + Vector2(-2, 2), Vector2(4, 4)), lite)


func _draw_debug(cv) -> void:
	var f: Font = ThemeDB.fallback_font
	var nl: int = layouts().size()
	var ne: int = effects().size()
	if nl + ne > 0 or not wins.is_empty():
		var np: int = pairs().size()
		var s: String = "密文板 布局 %d · 本因 %d%s" % [nl, ne, ("  · 可宣告 %d 对 [T]" % np) if np > 0 else ""]
		cv.draw_string(f, g.ppos + Vector2(-90, 60), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.88, 1.0, 0.85))
		var row := 0
		for w in wins:
			if w.st == "on":
				var left: float = float(w.end) - g.t
				cv.draw_string(f, g.ppos + Vector2(-90, 74 + row * 12), "%s%s" % [w.name, (" %d 秒" % int(left)) if left < 999.0 else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.9, 0.6, 0.8))
				row += 1


## 批跑遥测（telemetry 收进 BALANCE 行的 mech_totem）
## 事件 {"mech": {"totem": n, "rare": bool}}（docs/414）
func event_op(d: Dictionary) -> void:
	for b in d.get("boards", []):
		give(str(b))   # 指名给（低地市集的空无 + 伤痕，docs/410 §2.1）
	for k in int(d.get("totem", 0)):
		drop_one("", bool(d.get("rare", false)))


func report() -> Dictionary:
	return {"decl": log_decl.size(), "syn": log_decl.filter(func(x): return x[3]).size(), "drops": drops, "held": hand.size(), "log": log_decl.duplicate(), "uses": uses.duplicate()}

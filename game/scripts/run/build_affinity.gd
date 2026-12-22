extends RefCounted
## 构筑匹配（只读，docs/119 §4.3 / §4.4 / §4.5 → docs/197）：给定干员与藏品，回答「这件藏品对这名干员生不生效」。
## 选卡界面（招募 / 换人 / 藏品 / 商品卡的说明行）、强制招募保底和首位商人预告都读同一个结果，不各自判断。
##
## 10-29 起与卡底「影响」标签（run/affects.gd）同一口径（docs/197 §4，「谁受益」只此一套）：
##   只认 7 条流派的藏品（relics.json lane ∈ melee / multi / summon / control / weak / shield / heal）；
##   干员受益 = 干员 JSON 的 lanes 含这条流派（docs/181，与 affects._by_lane、character.in_lane 相同）。
##   流派是干员固有的，入队即生效，不再有「培养后」一档。职业 / 通用 / 生存 / 经济件不显示匹配。
## 旧版按出手来源推算的三条链（控制 97/95/96、追击 130/171/234、技能 85/110/111）已并入：控制 → 控场引爆，追击 → 召唤驻场；
## 技能三件归通用，不再写说明行。

const Character = preload("res://scripts/characters/character.gd")
const Bal = preload("res://scripts/core/balance.gd")

const RelicDb = preload("res://scripts/core/relic_db.gd")
const Synergy = preload("res://scripts/characters/synergy.gd")
const Bond = preload("res://scripts/run/link_bond.gd")
const Loc = preload("res://scripts/core/loc.gd")
## 卡面上的触发条件补充（技术手册口吻，docs/76 §1.1）：藏品说明本身已写明触发时机（命中 / 开启 / 每 8 秒……），这里只补说明里
## 没有、判定上容易误会的一句；没有补充的不写（卡面空间有限，10-21 桌面 / 手机截图实测三行说明 + 三行受益就会截断）
const COND := {
	"97": "浮空 / 失重不算",
	"95": "浮空 / 失重不算",
	"96": "浮空 / 失重不算",
}
## 与已持有的相近藏品的关系（只列核实过的：95 / 96 取 dot_mult 较高者；其余各自结算、同时生效）
const STACK := {
	"95": {"96": "取高", "97": "叠加"}, "96": {"95": "取高", "97": "叠加"},
	"97": {"95": "叠加", "96": "叠加"},
	"130": {"171": "叠加", "234": "叠加"}, "171": {"130": "叠加", "234": "叠加"}, "234": {"130": "叠加", "171": "叠加"},
}

var g
static var _cache := {}   # cid -> profile（干员数据是静态的，跨局复用）


func _init(game) -> void:
	g = game


## 开关：balance.json build 段（缺省开；关掉时卡面不加说明行、强制招募与商人按原规则，随机数消耗与改前相同）
static func ui_on() -> bool:
	return Bal.vi("build/affinity_ui", 1) != 0


## 藏品所属流派（7 条之一）；职业 / 通用 / 生存 / 经济件返回 ""
static func chain_of(rid: String) -> String:
	var ln: String = str(_lane_of(rid))
	return ln if RelicDb.LANES7.has(ln) else ""


static var _db = null

static func _lane_of(rid: String) -> String:
	if _db == null:
		_db = RelicDb.new()
		_db.load_files()
	return str(_db.get_relic(rid).get("lane", ""))


## ---------------------------------------------------------------- 干员侧：成长档案

## {"lanes": [流派], "nodes": 节点数, "elite_need": [0, 精一节点数, 精二节点数], "node_names": [], "node_ids": []}
static func profile(cid: String) -> Dictionary:
	if _cache.has(cid):
		return _cache[cid]
	var d: Dictionary = Character.load_def(cid)
	var p := {"lanes": [], "nodes": 0, "elite_need": [0, 0, 0], "node_names": [], "node_ids": []}
	if d.is_empty():
		_cache[cid] = p
		return p
	p.lanes = (d.get("lanes", []) as Array).map(func(x): return str(x))
	var prog: Array = d.get("progression", [])
	p.nodes = prog.size()
	for k in prog.size():
		var n = prog[k]
		p.node_names.append(str(n.get("name", "")) if n is Dictionary else "")
		p.node_ids.append(str(n.get("id", "")) if n is Dictionary else "")
		if n is Dictionary and n.get("type", "") == "elite":
			p.elite_need[clampi(int(n.get("level", 0)), 0, 2)] = k + 1
	_cache[cid] = p
	return p


## ---------------------------------------------------------------- 匹配

## 一名干员对一件藏品：{"chain", "ok", "now": [流派名], "later": []}。流派是固有的，later 恒为空（保留字段给调用方）
static func match_at(cid: String, rid: String, _prog: int) -> Dictionary:
	var res := {"chain": chain_of(rid), "ok": false, "now": [], "later": []}
	if res.chain == "":
		return res
	if (profile(cid).lanes as Array).has(res.chain):
		res.now.append(Character.OpDefs.LANES.get(res.chain, res.chain))
	res.ok = not res.now.is_empty()
	return res


## 在队干员按实际成长判
static func match_op(op, rid: String) -> Dictionary:
	return match_at(str(op.id), rid, int(op.prog))


## 换入继承（squad.replace：继承节点数，上限是新干员的节点数）后的成长数
static func inherit_prog(old_op, new_cid: String) -> int:
	return mini(int(old_op.prog), profile(new_cid).nodes)


## 这件藏品当前有没有在队干员能让它生效（now）；后两个参数给预览用
func relic_live(rid: String) -> bool:
	for o in g.squad.ops:
		if not match_op(o, rid).now.is_empty():
			return true
	return false


## 持有的流派藏品
func owned_chain_relics() -> Array:
	return g.relics.filter(func(r): return chain_of(str(r)) != "")


## 候选干员与已持有藏品的互动：2 = 有已持有的本流派藏品，0 = 没有（强制招募保底按 2 > 0 选；流派入队即生效，没有「培养后」的 1 档）
func candidate_interaction(cid: String) -> int:
	for rid in owned_chain_relics():
		if match_at(cid, str(rid), 0).ok:
			return 2
	return 0


## ---------------------------------------------------------------- 卡面说明行（docs/76：短句、数字、不堆标签）

## 招募卡：入队后会受益的已持有流派藏品；没有互动返回 ""
func recruit_lines(cid: String) -> String:
	if not ui_on():
		return ""
	var now: Array = []
	for rid in owned_chain_relics():
		var m := match_at(cid, str(rid), 0)
		if not m.now.is_empty():
			now.append("%s（%s）" % [g.RL[rid].name, _join(m.now)])
	var out: Array = []
	if not now.is_empty():
		out.append(Loc.label("入队即生效：", Loc.list(now)))
	var cb := combo_line(cid)
	if cb != "":
		out.append(cb)
	var sl := synergy_line(cid)
	if sl != "":
		out.append(sl)
	return "\n".join(out)


## 招募卡的联动数（10-23 用户：正文不再写「入队即生效 / 培养后生效」，标签行只放「联动 N」，悬停提示列 recruit_lines）：
## 能被这名干员激活的已持有藏品件数 + 同队专属联动人数
func recruit_link_count(cid: String) -> int:
	if not ui_on():
		return 0
	var n := 0
	for rid in owned_chain_relics():
		var m := match_at(cid, str(rid), 0)
		if m.ok:
			n += 1
	return n + combo_partners(cid, g.squad.ops).size()


## 干员专属联动（docs/123 §2.7「钩与锚」）：干员 JSON 顶层 combo {with, name, knob, desc}，只在两人同队时出现。
## 候选 cid 入队后会和在队的哪些干员形成联动（任一方的 combo.with 指向对方即算）；knob 关掉的不写
func combo_partners(cid: String, ops: Array) -> Array:
	var out: Array = []
	var d: Dictionary = Character.load_def(cid)
	for o in ops:
		if str(o.id) == cid:
			continue
		var od: Dictionary = o.def if o.get("def") is Dictionary else Character.load_def(str(o.id))
		var c: Dictionary = {}
		if d.get("combo", null) is Dictionary and str(d.combo.get("with", "")) == str(o.id):
			c = d.combo
		elif od.get("combo", null) is Dictionary and str(od.combo.get("with", "")) == cid:
			c = od.combo
		if c.is_empty() or (str(c.get("knob", "")) != "" and Bal.vi(str(c.knob), 1) == 0):
			continue
		out.append({"op": str(o.id), "name": str(od.get("name", o.id)), "combo": str(c.get("name", "联动"))})
	return out


## 招募卡写的连携对象（12-04 docs/434 §对比 2，用户批）：候选 cid 入队后能和在队的谁打出合击。
## 局里真正触发的是羁绊连携（docs/217，skill_link.BONDS）：队长放技能触发，队长和羁绊搭档一起出手，所以只列队长是当事人的那几条
##（队长不在其中时两人只有全队加成，由「羁绊 · X」标签写）。12-22 前这里读的是旧连携技表 synergy.json，终结技开着时它根本不运行，
## 卡上写的名字局里看不到（docs/449 §6）；羁绊关掉时才退回旧表。
## 旧表（docs/160，data/synergy.json）：
## 不计入「联动 N」（那是藏品 + 专属联动）；招募卡单独一个标签「与 X 连携」，悬停列连携名。
## pairs：另一方在队即成立；groups（集群狩猎）：在队成员 + 候选 ≥ min 才成立，列在队的成员。synergy/on 关掉时为空
func synergy_partners(cid: String, ops: Array) -> Array:
	var out: Array = []
	var ids: Array = []
	for o in ops:
		if str(o.id) != cid:
			ids.append(str(o.id))
	if Bond.ui_on():
		var lid: String = str(g.ch.id) if g.ch != null else ""
		if lid == cid:
			return out
		for r in Bond.of(cid):
			var b: Dictionary = r.bond
			var here: Array = r.mates.filter(func(m): return ids.has(str(m)))
			if here.has(lid) and here.size() + 1 >= int(b.get("min", 2)):
				if b.has("group"):   # 凑够人数后队长放技能只出群体这招（link_bond.pick「群体优先」），两人的合击不再写
					return [{"name": str(b.name), "with": here}]
				out.append({"name": str(b.name), "with": here})
		return out
	if not Synergy.on() or g.ult != null:   # 终结技开着时旧连携技不运行（squad.syn_skill）
		return out
	var d: Dictionary = Synergy.data()
	for pr in d.get("pairs", []):
		var mem := {}
		for dr in pr.get("dirs", []):
			mem[str(dr.from)] = true
			mem[str(dr.to)] = true
		if not mem.has(cid):
			continue
		var with: Array = []
		for k in mem:
			if k != cid and ids.has(k):
				with.append(k)
		if not with.is_empty():
			out.append({"name": str(pr.get("name", "")), "with": with})
	for gr in d.get("groups", []):
		var ms: Array = gr.get("members", []).map(func(x): return str(x))
		if not ms.has(cid):
			continue
		var with: Array = ms.filter(func(x): return x != cid and ids.has(x))
		if with.size() + 1 >= int(gr.get("min", 2)):
			out.append({"name": str(gr.get("name", "")), "with": with})
	return out


## 连携对象的名字（去重，按出现顺序）：招募卡标签「与 A、B 连携」用
func synergy_names(cid: String) -> Array:
	var names: Array = []
	for s in synergy_partners(cid, g.squad.ops):
		for k in s.with:
			var nm := str(Character.load_def(k).get("name", k))
			if not names.has(nm):
				names.append(nm)
	return names


func synergy_line(cid: String) -> String:
	var ss := synergy_partners(cid, g.squad.ops)
	if ss.is_empty():
		return ""
	return "连携：" + Loc.list(ss.map(func(s): return "与%s「%s」" % [Loc.list(s.with.map(func(k): return str(Character.load_def(k).get("name", k)))), s.name]), "；")


func combo_line(cid: String) -> String:
	var ps := combo_partners(cid, g.squad.ops)
	if ps.is_empty():
		return ""
	return "联动：" + _combo_list(ps)


## 「与 X「招名」」几段拼一行：逐段译完再拼（整串再查，模板会把第二段吞进第一段的招名里）
static func _combo_list(ps: Array) -> String:
	return Loc.list(ps.map(func(x): return "与%s「%s」" % [x.name, x.combo]))


## 换人卡（换下 old_op、换上 new_cid）：继承后的阶段与技能、新增 / 失去的藏品受益
func swap_lines(old_op, new_cid: String) -> String:
	if not ui_on():
		return ""
	var prog := inherit_prog(old_op, new_cid)
	var p := profile(new_cid)
	var nd: Dictionary = Character.load_def(new_cid)
	var elite := 0
	for lv in [1, 2]:
		if int(p.elite_need[lv]) > 0 and prog >= int(p.elite_need[lv]):
			elite = lv
	var skills: Array = []
	var sk: Array = nd.get("skills", [])
	for i in mini(sk.size(), elite + 1):
		skills.append(str(sk[i].get("name", "")))
	var out: Array = ["继承后：%s，技能 %s" % [["精英零", "精英一", "精英二"][elite], Loc.list(skills, " / ") if not skills.is_empty() else "无"]]
	var gain: Array = []
	var lose: Array = []
	for rid in owned_chain_relics():
		var was: bool = not match_op(old_op, str(rid)).now.is_empty()
		var will: bool = not match_at(new_cid, str(rid), prog).now.is_empty()
		var nm: String = g.RL[rid].name
		if will and not was:
			gain.append(nm)
		elif was and not will:
			lose.append(nm)
	if not gain.is_empty():
		out.append(Loc.label("新增受益：", Loc.list(gain)))
	if not lose.is_empty():
		out.append(Loc.label("失去受益：", Loc.list(lose)))
	var rest: Array = g.squad.ops.filter(func(o): return o != old_op)   # 换人后留下的队友
	var cb_gain := combo_partners(new_cid, rest)
	var cb_lose := combo_partners(str(old_op.id), rest)
	if not cb_gain.is_empty():
		out.append(Loc.label("新增联动：", _combo_list(cb_gain)))
	if not cb_lose.is_empty():
		out.append(Loc.label("失去联动：", _combo_list(cb_lose)))
	return "\n".join(out)


## 藏品卡 / 商品卡：触发条件与已持有相近藏品的关系（一行）；非流派藏品或没有补充时返回 ""。
## 受益人不在这里写：卡底「影响」标签（run/affects.gd）已按流派列出在队成员 / 「编队无 X 干员」，docs/197 §4 只留这一处
func relic_lines(rid: String, compact := false) -> String:
	if not ui_on() or chain_of(rid) == "":
		return ""
	if compact and g.relics.has(rid):
		return ""
	var tail: Array = []
	if COND.has(rid):
		tail.append(COND[rid])
	for other in STACK.get(rid, {}):
		if g.relics.has(other):
			tail.append("与%s%s" % [g.RL[other].name, STACK[rid][other]])
	return Loc.list(tail, " · ")   # 逐句译完再拼：两件都叠加时，整串查会被「与%s叠加」模板吞成一句


static func _join(names: Array) -> String:
	return "、".join(names.slice(0, 2)) + ("等" if names.size() > 2 else "")

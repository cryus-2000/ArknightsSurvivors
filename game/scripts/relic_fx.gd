## 藏品效果解释器（从 data/relic_effects.json 的 effects 数组落到 game.gd 的变量与钩子上）
## 数据：scripts/core/relic_db.gd 读取 data/relics.json + data/relic_effects.json；本文件只负责"生效"。
## 支持的 effect：
##   stat    {stat, op: add|mult|flat, value, scope?} —— 见 _apply_stat；scope 为 class:<职业> / range:近战|远程 时只对对应干员生效
##   trigger {event, if, do, args}              —— 由 game.gd 在对应时机调用 on_*()
##   status  {status: bind|stun, args.dot_mult} —— 受控敌人每秒受法术伤害
##   spawn   {every, do: spawn, args.what}      —— 周期生成（地雷）
##   rule    {rule, value, args?}               —— 开关型规则，game.gd 查询 rule()；squad_scale 按编队构成生效（refresh_squad）
##   on_gain {do, args}                         —— 获得时执行一次：light / ingots / heal / shield_fill / growth_pick /
##                                                 advance_class / silver_seal / extra_slot / contract / rejection / recruit_knight
## 条目字段 requires_class（docs/35）：编队里有其中任一职业时才会出现在三选一 / 商店。
## docs/57（第二批 129 件）新增：
##   trigger 事件 LevelUp / Recruited / BossKilled / Dodge(invuln) / SkillStarted(refund, stack_stat, 带 class) / DamageTaken(damage_all, stun_near) /
##     EnemyKilled(sp 带 class) / Tick damage_area 带 class（职业周期伤害，174 / 153 / 168 共用）；args 一律从数据读（_targs / _triggers）
##   rule：per_relic（按持有藏品数）/ zone（旗帜）/ sp_pulse / hp_dmg / low_hp_haste / far_dmg / chest_keys / choice_extra / recruit_extra /
##     rej_immune / def_pierce / medkit / unhurt_light；带参数的规则用 _rule_args(name) 取第一件持有者的 args
##   spawn what：supply / bomb / crane / stakes / fill_random / rejection
##   on_gain：heal_flat / levels / random_relic / clear_rejection / recruit_one
##   条目字段 new: true = 第二批，balance.json relic/new_pool = 0 时不进池
## docs/74（用户 10-12）：
##   rule lifesteal（吸血，数值 balance.json relic/steal_*）/ killheal（击杀回复，relic/killheal_*）；
##   源石锭熔铸：最后一位商人离开后源石锭一律走 gain_ingots 进熔铸池（relic/fuse_*）；条目字段 late_fuse = 熔铸后获得时折算的源石锭
extends RefCounted

const BossBench = preload("res://scripts/run/boss_bench.gd")   # 录制钩子（docs/170）
const LateRead = preload("res://scripts/render/late_read.gd")   # 后期可读性第一批（docs/247）
const D = preload("res://scripts/data.gd")
const RelicDb = preload("res://scripts/core/relic_db.gd")
const Loc = preload("res://scripts/core/loc.gd")
const Bal = preload("res://scripts/core/balance.gd")
const Meta = preload("res://scripts/core/meta.gd")   # 队长攻击基数（改打法件的冲击 / 冲刺伤害，docs/203）

var g
var db: RefCounted
var rules := {}            # rule -> value
var temps: Array = []      # 限时修正 {stat, value, until, key}：同一藏品再次触发只刷新时长，不叠乘
var timers: Array = []     # 周期生成 {every, left, what}
var mines: Array = []      # 地雷 {pos, life}
var dot_mult := 0.0        # 受控敌人每秒法术伤害（基础伤害倍数）
var _haste_last := 1.0     # 上次写入的攻速藏品倍率
var dot_tick := 0.0
var perm_dmg := 0.0        # 刻勋之手：击杀永久累加（上限 0.3）
var tulip_t := 0.0         # 黑色郁金香：技能未生效的持续时间
var no_hurt_t := 0.0       # 深蓝之树：连续未受伤时间
var calm_t := 0.0          # 认知塑造「自我保护」末节：连续未受伤秒数（任何规则下都计，on_hurt 归零）
var stun_all_cd := 0.0
var revived := false
var king_n := 0            # 国王套装件数
var lv := {}               # id -> 等级（纯属性型藏品可叠到 3 级，每级效果递减 100% / 70% / 50%）
const LV_SCALE := [1.0, 0.7, 0.5]


## 第 cur 次叠加的递减系数：超过表长（可叠加藏品叠到第 4 层起）沿用最后一档（10-29 修 Out of bounds get index '3'）
static func lv_scale(cur: int) -> float:
	return LV_SCALE[clampi(cur, 0, LV_SCALE.size() - 1)]
var vg_ver := 0            # 可见成长（docs/163）：藏品等级变化计数，vis_growth.summary 的缓存键
var vg_on := false         # 拿到过带 growth 效果的藏品（之后编队变化要重挂 vgrowth 属性来源）
const VisGrowth = preload("res://scripts/characters/blocks/vis_growth.gd")
# ---- docs/35 新增
var sp_budget := {}        # 按「藏品:干员」计的本秒已回复技力（每秒上限），每秒清零
var sp_budget_t := 0.0
var wrath_cd := 0.0        # 岁怒：冷却到 0 后，下一次追击引爆
var wrath_q: Array = []    # 岁怒：待引爆的位置（下一帧结算，避免在伤害结算里递归）
var shatter := 0           # 碎靶之手：术师命中叠层
var shatter_t := 0.0       # 最近一次术师命中的时间
var coin_q: Array = []     # 古高卢银币：{t, op} 技能结束时给该干员回技力
var overheal := 0.0        # 食腐者手杖：累计溢出回复
var overheal_t := 0.0
var home_pos := Vector2.INF   # 遥乡之引：区域中心
var home_t := 0.0             # 距下次换位置
var contract_op := ""      # 生还者合约：被选中的干员
var hurt_sp_cd := 0.0      # 铁卫-无锋：受击回技力冷却
# ---- docs/57 新增
var zones := {}            # 旗帜类区域：id -> {pos, t}
var pulses := {}           # sp_pulse 计时：id -> 剩余秒
var cpulse := {}           # 职业周期伤害计时：id -> 剩余秒
var unhurt := {}           # unhurt_light 计时：id -> 连续未受伤秒数
var hurt_cd := {}          # DamageTaken 冷却：id -> 可再次触发的时刻
var sp_stack := {}         # stack_stat 层数：id -> 层
var medkits := {}          # 急救包剩余：id -> 个数
var used := {}             # 一次性触发（args.once）已用：id -> true
var ingot_floor := 0       # 商店按售价保底（docs/218）：shop.buy 在 gain_relic 前设、后清；「立即获得源石锭」至少给这么多
var bombs: Array = []      # 轰隆隆：{pos, life, dmg}
var stakes: Array = []     # 防暴桩：{pos, life}
## 放置物第二版画法（render/placeable_v2，docs/246）：只画不改玩法
const PlaceDraw = preload("res://scripts/render/placeable_draw.gd")
const LateRead2 = preload("res://scripts/render/late_read2.gd")   # docs/251 V9：遥乡 / 旗帜地圈只画边
var pdraw = null
# ---- docs/74（用户 10-12）：吸血 / 击杀回复 / 源石锭熔铸
var steal_used := 0.0      # 吸血：本秒已回复（未乘受治疗加成），随 sp_budget_t 每秒清零
var kh_cnt := 0            # 击杀回复：累计击杀权重（精英 / Boss 按权重计）
var kh_frac := 0.0         # 击杀回复：怪物密度缩放过的普通怪的小数击杀权重（docs/50 §16）
var fuse_on := false       # 源石锭熔铸：最后一位商人离开后为 true
var econ_kills := 0        # 经济藏品（docs/324）：ingot_kills 的击杀计数
var econ_spent := 0        # 经济藏品（docs/324）：ingot_rebate 的累计花费（满 10 枚折一次）
var fuse_pool := 0         # 已熔铸的源石锭（剩余 + 之后获得）
var fuse_t := -1           # 熔铸开始时刻（秒，遥测）
var fuse_left := 0         # 熔铸那一刻剩余的源石锭（遥测）
var _trig_cache := {}      # 事件名 -> [[id, effect], …]，获得藏品时重建
var _rule_cache := {}      # 规则名 / "id:规则名" -> args，获得藏品时重建
const HOME_R := 95.0
## 国王套装「低血」门槛（relic/king_low）：30%（9-27 前）→ 50% → 70%（docs/65：高手生命 < 50% 只占 1.5–2.2% 时间，用户 10-11 定）→ 30%（10-28 危险感回调：
## 防暴毙保护放松后队长会真的掉到低血，门槛回到原作味的 30%，倍率不变）→ 40%（10-28 云端 low-hp-buffer B 组：30% 几乎触发不到，40% 能真正触发、胜率不变）
const MINE_N := 3          # 支援地雷组：每次朝敌群抛出几枚
const DEEP_LAMP := 50.0   # 深蓝·低灯火的门槛（火油与药膏 / 无字珊瑚 / 佣兵保单）：原来 30，自然流程里灯火低于 30 的时间只有 4–5%，收益几乎触发不了


func _init(game) -> void:
	g = game
	db = RelicDb.new()
	db.load_files()


## 供 game.gd 建表：id -> {name, cat, desc, rarity, tags, lanes, requires, conflicts, requires_class, shop_allowed, price_class}
func table() -> Dictionary:
	var out := {}
	for r in db.implemented():
		out[r.id] = r
	return out


func has(id: String) -> bool:
	return db.items.has(id) and db.items[id].implemented


## 有专属代码的藏品（docs/126 A5，10-22）：代码里只认这些名字，编号只写在这一处。
## 新藏品能用 relic_effects.json 的 stat / rule / trigger / on_gain 表达的就写数据，不进这张表；要专属代码的才在这里登记一个名字
const RELIC_ID := {
	"gaul_coin": "85",   # 古高卢银币：技能结束回技力
	"bloom": "94",   # 「绽放」：受伤回技力
	"scavenger_staff": "102",   # 食腐者手杖：溢出治疗转伤害
	"greens_can": "110",   # 绿叶菜罐头：开技能后 3 秒增伤
	"syracusan_wrath": "111",   # 叙拉古人的愤怒：开技能后 1 秒增伤
	"glory_ribbon": "112",   # 荣耀绶带：单体攻击增伤
	"home_zone": "116",   # 遥乡之引：遥乡回复区
	"kazimierz_glory": "120",   # 《光耀卡西米尔》：闪避后增伤
	"return": "121",   # 《归来》：闪避后增伤（强）
	"broken_halberd": "139",   # 折戟-浴血：近卫命中回技力
	"iron_guard": "145",   # 铁卫-无锋：受击时重装回技力
	"throat_hand": "169",   # 扼喉之手：狙击处决
	"scratch_hand": "170",   # 扣挠之手：追击附加当前生命伤害
	"burst_hand": "171",   # 炸裂之手：追击回技力
	"shatter_hand": "175",   # 碎靶之手：术师命中叠伤害
	"rocinante": "223",   # 退行的罗辛南特：骑士退行（结局二）
	"time_end": "228",   # 「时光之末」：复活一次
	"inquisition_fire": "229",   # 「审判庭之火」
	"little_granfaloon": "231",   # 「小格兰法洛」：受伤全场眩晕
	"wrath": "234",   # 「岁怒」：追击法术爆炸
	"coral": "246",   # 无字珊瑚：低灯火追击增伤
	"medal_hand": "252",   # 刻勋之手：击杀永久增伤
	"merc_policy": "255",   # 佣兵保单：低灯火减伤
	"survivor_contract": "261",   # 生还者合约：指定干员增伤
}
var _held := {}      # 已持有藏品编号的集合（g.relics 只会追加，按长度判断是否要重建）
var _held_n := -1


## 是否持有某件有专属代码的藏品（名字见 RID）；比逐次 g.relics.has 扫数组快
func has_relic(key: String) -> bool:
	if _held_n != g.relics.size():
		_held.clear()
		for r in g.relics:
			_held[r] = true
		_held_n = g.relics.size()
	return _held.has(RELIC_ID[key])


func rule(name: String) -> int:
	return int(rules.get(name, 0))


## 计数型规则用掉一次（补给箱钥匙 / 排异免疫 / 一次性加选项）
func use_rule(name: String) -> void:
	if rules.get(name, 0) > 0:
		rules[name] = rules[name] - 1


## 「下一次三选一多一个选项」：有就用掉一次，返回 1；否则 0（docs/57 P27）
func take_choice_extra() -> int:
	if rule("choice_extra") > 0:
		use_rule("choice_extra")
		return 1
	return 0


## 带参数的规则：返回第一件持有该规则的藏品的 args（没有则空字典）。每次伤害 / 每帧都会查，按规则名缓存，获得藏品时清
## 公开给别的系统读规则参数（指路鳞 → beacon.gd）；没持有返回 {}
func rule_args(name: String) -> Dictionary:
	return _rule_args(name) if rule(name) > 0 else {}


func _rule_args(name: String) -> Dictionary:
	if _rule_cache.has(name):
		return _rule_cache[name]
	var out: Dictionary = {}
	for id in g.relics:
		for ef in db.get_relic(id).get("effects", []):
			if ef.get("type", "") == "rule" and ef.get("rule", "") == name:
				out = ef.get("args", {})
				break
		if not out.is_empty():
			break
	_rule_cache[name] = out
	return out


## 持有藏品里某事件的全部 trigger：[[id, effect], …]（缓存，获得藏品时重建）
func _triggers(event: String) -> Array:
	if _trig_cache.has(event):
		return _trig_cache[event]
	var out: Array = []
	for id in g.relics:
		for ef in db.get_relic(id).get("effects", []):
			if ef.get("type", "") == "trigger" and str(ef.get("event", "")) == event:
				out.append([id, ef])
	_trig_cache[event] = out
	return out


## 纯属性型藏品可升到 3 级；带触发 / 规则 / 一次性效果的只有 1 级
func max_lv(id: String) -> int:
	var r: Dictionary = db.get_relic(id)
	if r.is_empty():
		return 1
	if int(r.get("max_lv", 0)) > 0:
		return int(r.max_lv)
	if r.rarity in ["升华", "遭诅古物", "结局"]:
		return 1
	for ef in r.effects:
		if ef.get("type", "stat") != "stat":
			return 1
	return 3


## 能否出现在三选一 / 商店：未拥有，或已拥有但还能升级；前置条件按拥有判断；职业门槛按当前编队判断
## 核心延后（用户 10-29，docs/191 §6）：relic/core_gate 1 时，升华 / 核心（实际稀有度，73 件）在第一只中期 Boss 被击败前不进任何来源
## （三选一、商店、事件、随机给）；兜底 relic/core_gate_late 秒后照常（第一只 Boss 没打死的局）
func can_offer(r: Dictionary, for_shop: bool, has_recruits: Variant = null) -> bool:
	if not r.get("pool", true):
		return false   # 精简停用件（docs/203）
	if for_shop and not r.shop_allowed:
		return false
	if not for_shop and r.rarity == "遭诅古物":
		return false
	if r.rarity == "结局" or r.get("source", "any") == "event":
		return false
	if g.guide.core_gated(r):
		return false
	if g.relics.has(r.id) and lv.get(r.id, 0) >= max_lv(r.id):
		return false
	for q in r.requirements:
		if not g.relics.has(str(q)):
			return false
	for c in r.conflicts:
		if g.relics.has(str(c)):
			return false
	var rc: Array = r.get("requires_class", [])
	if not rc.is_empty() and not g.squad.ops.any(func(o): return o.cls in rc):
		return false
	for ef in r.effects:
		match ef.get("do", ""):
			"extra_slot":
				# 编队上限类（每局最多一次）：第 4 位已解锁（藏品或事件）就不再出现
				if g.squad.extra_slot:
					return false
			"advance_class":
				# 典训：该职业里没有能推进的干员就不出（避免废卡）
				if _advance_target(str(ef.get("args", {}).get("class", ""))) == null:
					return false
			"recruit_one":
				if g.squad.is_full():
					return false
			"clear_rejection":
				# 排异类（docs/57 P18）：发生过排异、或走在深蓝线上才有意义
				if g.doctor.rej_count <= 0 and rule("deep_sea") <= 0:
					return false
		# 罗德岛战术电台（docs/74 #189，用户 10-12 定最小修）：只作用于强制招募那一屏（编队不满 3 人），
		# 常规编队满员（或没人可招）后就不出，和招募事件类一致
		var radio: bool = ef.get("type", "") == "rule" and ef.get("rule", "") == "recruit_extra"
		if radio and g.squad.size() >= g.squad.REGULAR_MAX:
			return false
		# 招募事件和战术电台都需要可招人选；单件查询只在遇到这类效果时查。
		if radio or (ef.get("type", "") == "trigger" and ef.get("event", "") == "Recruited"):
			if has_recruits == null:
				has_recruits = not g.progression.recruit_cards(true).is_empty()
			if not has_recruits:
				return false
	return true


func display_name(id: String) -> String:
	var r: Dictionary = db.get_relic(id)
	var cur: int = lv.get(id, 0)
	return r.name + ("  Lv.%d → %d" % [cur, cur + 1] if cur > 0 else ("  (可升级)" if max_lv(id) > 1 else ""))


## 卡面一句话（relic_effects.json 手写 brief）：自动截句（choice_panel.brief）会在第一个逗号处切，「编队每有 1 名…」「失去 20% 生命」这类只剩条件 / 代价的写在数据里；没写为空
func display_brief(id: String) -> String:
	return str(db.get_relic(id).get("brief", ""))


func display_desc(id: String, full := false) -> String:
	var r: Dictionary = db.get_relic(id)
	var cur: int = lv.get(id, 0)
	var d: String = r.desc if full else squad_desc(id)
	if cur > 0:
		return "%s\n（可叠加，本级 %d%%）" % [d,int(lv_scale(cur) * 100.0)]
	# 源石锭熔铸之后（docs/74）：给源石锭 / 商店折扣的藏品写出折算后的伤害
	if fuse_on:
		var n := ingot_value_of(id)
		if n > 0:
			return "%s\n（商人已全部离开：源石锭改为熔铸，%d 枚 ≈ 全队伤害 +%s%%；当前熔铸 +%s%% / 上限 +%d%%）" % [
				d, n, _pct_s(n * fuse_rate()), _pct_s(fuse_pct()), int(round(Bal.v("relic/fuse_cap", 0.2) * 100.0))]
	return d


## 点名干员的藏品（数据 desc_squad，如 #129 散轶诗简）卡面只写当前编队相关的那部分（10-28 用户：编队一个都没有时三人规则全写读起来乱）：
## head + 在队干员的分句（按 ops 顺序，「；」连接）+ tail；没人在队时整句换成 none（把能吃到的部分写在最前，手机一句话取它）。完整规则 = desc（悬停 / 详情 / 图鉴）
func squad_desc(id: String) -> String:
	var r: Dictionary = db.get_relic(id)
	var ds: Dictionary = r.get("desc_squad", {})
	if ds.is_empty() or g == null or g.get("squad") == null:
		return r.desc
	# 外语版：拼出来的整句在表里查不到（11-17 体检：英文卡面「增殖: 水月的触手桩在场上限 +1」半中半英），各段先按原文查表再拼；中文 Loc.s 原样返回
	var parts: Array = []
	var ops: Dictionary = ds.get("ops", {})
	for cid in ops:
		if g.squad.has(cid):
			parts.append(_sq_tr(str(ops[cid])))
	var sep: String = _sq_tr("；")
	if parts.is_empty():
		# 只吃伤害、不增殖的干员（dmg_ops：凯尔希 Mon3tr / 幽灵鲨替身，11-08 用户嫌「Mon3tr 不增加数量」读不懂）：卡面写她能拿到的那部分
		var dops: Dictionary = ds.get("dmg_ops", {})
		var dparts: Array = []
		for cid in dops:
			if g.squad.has(cid):
				dparts.append(_sq_tr(str(dops[cid])))
		if not dparts.is_empty():
			return RelicDb.fill_desc(sep.join(PackedStringArray(dparts)) + _sq_tr(str(ds.get("dmg_tail", ""))))
		return RelicDb.fill_desc(str(ds.get("none", r.desc)))
	var head: String = _sq_tr(str(ds.get("head", "")))
	if Loc.lang != "zh" and head.ends_with(":"):
		head += " "
	return RelicDb.fill_desc(head + sep.join(PackedStringArray(parts)) + _sq_tr(str(ds.get("tail", ""))))


## squad_desc 的分段翻译：带 {$…} 占位的段 Loc.s 也能按模板查；空串原样
static func _sq_tr(t: String) -> String:
	return t if t == "" else Loc.s(t)


## 这件藏品在熔铸后折算成多少枚源石锭：获得时的源石锭 + 招募 / 击败 Boss 时的源石锭（按一次计）+ late_fuse（锈蚀的铁锤）
func ingot_value_of(id: String) -> int:
	var r: Dictionary = db.get_relic(id)
	var n := int(r.get("late_fuse", 0))
	for ef in r.get("effects", []):
		var a: Dictionary = ef.get("args", {})
		if str(ef.get("do", "")) == "ingots":
			n += int(a.get("amount", a.get("ingots", 0)))
		elif a.has("ingots"):
			n += int(a.ingots)
	return n


## ---------- 经济藏品的不同获得方式（docs/324，11-08 用户「货架上名字不同、效果一样」）----------
## rule 值：ingot_merchant 每位商人到来 +N；ingot_rebate 在商人处每花 10 枚返 N；ingot_level 每升一级 +N；
## ingot_crate 每打碎一个补给箱 +N；ingot_kills 每击败 N 名敌人 +1。熔铸后照常进熔铸池（gain_ingots）
func _econ_name(rule_name: String) -> String:
	for id in g.relics:
		for ef in db.get_relic(id).get("effects", []):
			if ef.get("type", "") == "rule" and str(ef.get("rule", "")) == rule_name:
				return str(db.get_relic(id).name) + " · "
	return ""


func econ_merchant() -> void:
	if rule("ingot_merchant") > 0:
		gain_ingots(rule("ingot_merchant"), _econ_name("ingot_merchant"))


func econ_spend(paid: int) -> void:
	if rule("ingot_rebate") <= 0 or paid <= 0:
		return
	econ_spent += paid
	var k: int = int(econ_spent / 10.0)
	if k > 0:
		econ_spent -= k * 10
		gain_ingots(k * rule("ingot_rebate"), _econ_name("ingot_rebate"))


## 获得时「立即获得源石锭」的数额（on_gain ingots；招募 / 击败 Boss 时的不算）。商店按售价保底用（docs/218）
func instant_ingots(id: String) -> int:
	var n := 0
	for ef in db.get_relic(id).get("effects", []):
		if ef.get("type", "") == "on_gain" and str(ef.get("do", "")) == "ingots":
			n += int(ef.get("args", {}).get("amount", 0))
	return n


func _pct_s(v: float) -> String:
	return ("%.1f" % (v * 100.0)).trim_suffix(".0")


## ---------- 源石锭熔铸（docs/74 §7 第 2 条，用户 10-12 定）----------
## 最后一位商人离开后，剩余的源石锭与之后获得的源石锭一律熔铸：每 fuse_per 枚 = 全队伤害 +fuse_pct（连续折算，封顶 fuse_cap）
func fuse_rate() -> float:
	return Bal.v("relic/fuse_pct", 0.01) / maxf(1.0, Bal.v("relic/fuse_per", 15.0))


func fuse_pct() -> float:
	return minf(Bal.v("relic/fuse_cap", 0.2), fuse_pool * fuse_rate())


## 源石锭的唯一入口（藏品 / 拾取 / 事件 / 宝箱补偿）：熔铸前加进 g.ingots，熔铸后进熔铸池。
## text 是飘字前缀（例如藏品名，可为空串）；"-" = 不飘字（拾取）
func gain_ingots(n: int, text := "") -> void:
	if n <= 0:
		return
	g.telemetry.ingots_got += n   # 作战记录：获得源石锭（含熔铸后进池的，docs/77）
	if not fuse_on:
		g.ingots += n
		if text != "-":
			g.vfx.add_text(g.ppos + Vector2(0, -90), "%s源石锭 +%d" % [text, n], Color(1.0, 0.85, 0.4), 16)
		return
	var before := fuse_pct()
	fuse_pool += n
	_fuse_sync()
	if text != "-":
		g.vfx.add_text(g.ppos + Vector2(0, -90), "%s熔铸 · 全队伤害 +%s%%" % [text, _pct_s(fuse_pct() - before)], Color(1.0, 0.6, 0.3), 16)


## 投币玩具类按「源石锭总值」算：熔铸后剩余的锭进了熔铸池，不让它们因此失效
func ingot_total() -> int:
	return g.ingots + fuse_pool


func _fuse_check() -> void:
	if fuse_on or g.merchant_idx < g.MERCHANT_TIMES.size() or not g.merchant.is_empty():
		return
	fuse_on = true
	fuse_t = int(g.t)
	fuse_left = g.ingots
	fuse_pool += g.ingots
	g.ingots = 0
	_fuse_sync()
	if fuse_pool > 0:
		g.vfx.show_banner("源石锭熔铸：全队伤害 +%s%%（%d 枚）" % [_pct_s(fuse_pct()), fuse_left])
	else:
		g.vfx.show_banner("商人已全部离开：此后获得的源石锭将熔铸为全队伤害")
	Sfx.play("relic", -4.0, 0.8)


func _fuse_sync() -> void:
	if g.stats == null:
		return
	g.stats.remove_source("ingot_fuse")
	var p := fuse_pct()
	if p > 0.0:
		g.stats.add(&"dmg", "add", p, "ingot_fuse")
	g.sync_stats()


## ---------- 获得藏品 ----------
func apply(id: String) -> void:
	var r: Dictionary = db.get_relic(id)
	if r.is_empty():
		return
	var cur: int = lv.get(id, 0)
	if cur >= max_lv(id):
		return
	lv[id] = cur + 1
	var sc: float = lv_scale(cur)
	if (r.effects as Array).any(func(x): return x is Dictionary and x.get("type", "") == "growth"):
		vg_ver += 1
		vg_on = true
		VisGrowth.refresh(g)
	if cur > 0:
		# 升级：只重复属性型效果（按递减系数）
		for ef in r.effects:
			if ef.get("type", "stat") == "stat":
				_apply_stat(ef.stat, ef.get("op", "add"), float(ef.value) * sc if ef.get("op", "add") != "mult" else 1.0 - (1.0 - float(ef.value)) * sc, "relic:" + id, ef.get("scope", ""))
		g.vfx.add_text(g.ppos + Vector2(0, -96), "%s Lv.%d" % [r.name, cur + 1], Color(1.0, 0.9, 0.5), 16)
		if fuse_on and int(r.get("late_fuse", 0)) > 0:
			gain_ingots(int(round(int(r.late_fuse) * sc)), r.name + " · ")
		return
	if r.get("set", "") == "king":
		king_n += 1
	_trig_cache.clear()
	_rule_cache.clear()
	var squad_dep := false
	for ef in r.effects:
		match ef.get("type", "stat"):
			"stat":
				_apply_stat(ef.stat, ef.get("op", "add"), float(ef.value), "relic:" + id, ef.get("scope", ""))
			"rule":
				rules[ef.rule] = rules.get(ef.rule, 0) + int(ef.get("value", 1))
				var ra: Dictionary = ef.get("args", {})
				if ef.rule == "squad_scale":
					squad_dep = true
				# deep_sea（深蓝之心）原来还把灯火上限压到 70：docs/154 结局线不再拿灯火当代价，只留「海嗣更快进化」与商店遭诅栏
				if ef.rule == "shield_burst":
					g.shield_burst = true
				elif ef.rule == "shield_heal":
					g.shield_heal = true
				# docs/57 带状态的规则
				elif ef.rule == "zone":
					zones[id] = {"pos": Vector2.INF, "t": 0.0}
				elif ef.rule == "sp_pulse":
					pulses[id] = float(ra.get("every", 3.0))
				elif ef.rule == "medkit":
					medkits[id] = int(ra.get("n", 3))
				elif ef.rule == "unhurt_light":
					unhurt[id] = 0.0
			"status":
				dot_mult = maxf(dot_mult, float(ef.get("args", {}).get("dot_mult", 0.0)))
			"spawn":
				timers.append({"every": float(ef.every), "left": float(ef.get("first", ef.every)), "what": ef.get("args", {}).get("what", "mine"), "id": id, "args": ef.get("args", {})})
			"on_gain":
				_on_gain(str(ef.do), ef.get("args", {}))
			"trigger":
				if str(ef.get("event", "")) == "Tick" and ef.get("args", {}).has("class"):
					cpulse[id] = 0.0   # 第一帧就打一次（与原 174 的 dust_t 行为相同）
	if squad_dep:
		refresh_squad()
	if rule("per_relic") > 0:
		refresh_relic_count()
	# 商店类藏品（锈蚀的铁锤）在熔铸后获得：按 late_fuse 枚源石锭熔铸（docs/74）
	if fuse_on and int(r.get("late_fuse", 0)) > 0:
		gain_ingots(int(r.late_fuse), r.name + " · ")


func _on_gain(what: String, args: Dictionary) -> void:
	BossBench.rb("gain", [what, args])   # Boss 单场测试台录制（docs/170）：事件直接给的效果
	_on_gain_impl(what, args)
	BossBench.re()


func _on_gain_impl(what: String, args: Dictionary) -> void:
	var amt: float = float(args.get("amount", 0))
	match what:
		"light":
			# 扣灯火最低降到 10，不清零
			g.lamp = minf(g.lamp, maxf(10.0, g.lamp + amt)) if amt < 0.0 else minf(g.lamp_cap, g.lamp + amt)   # 原本低于 10 时不因付代价反而加灯火
			g.vfx.add_text(g.ppos + Vector2(0, -90), "灯火 %+d" % int(amt), Color(1.0, 0.8, 0.45), 16)
		"rejection":
			var what2: String = g.doctor.apply_rejection()
			g.vfx.show_banner("排异反应：%s" % what2)
			g.fx.append({"kind": "rays", "pos": g.ppos, "life": 0.9, "max": 0.9, "col": Color(0.7, 0.4, 1.0)})
			Sfx.play("roar", -6.0, 1.4, 0.0)
		"recruit_knight":
			g.knight_alive = true
			g.vfx.show_banner("猎潮的骑士加入编队")
		"ingots":
			gain_ingots(maxi(int(amt), ingot_floor))
		"heal":
			# amount = 最大生命的比例
			g.combat.heal(g.max_hp * amt, "藏品")
			g.vfx.add_text(g.ppos + Vector2(0, -90), "生命 +%d%%" % int(amt * 100.0), Color(0.55, 1.0, 0.6), 16)
		"shield_fill":
			# args.ensure（191 阿卡胡拉饭碗，11-06 用户）：没有护盾的队长先给 1 层上限（每 shield_interval 秒回一层）
			if int(args.get("ensure", 0)) > 0 and g.shield_max <= 0:
				_apply_stat("shield_max", "flat", 1.0)
			if g.shield_max > 0:
				g.shield = g.shield_max
		"growth_pick":
			var gn: int = int(args.get("n", 1))
			g.pending_levelups += gn
			g.vfx.show_banner("获得一次成长三选一" if gn == 1 else "获得 %d 次成长三选一" % gn)
		"advance_class":
			var cls: String = str(args.get("class", ""))
			var o = _advance_target(cls)
			if o == null:
				g.pending_levelups += 1
				g.vfx.show_banner("典训：没有可推进的%s干员，改为一次成长三选一" % cls)
			else:
				o.advance("")
				g.vfx.show_banner("典训：%s 推进一个成长节点" % o.display_name())
		"silver_seal":
			_silver_seal()
		"extra_slot":
			g.squad.extra_slot = true
			g.vfx.show_banner("编队上限 +1")
		"contract":
			_contract_start()
		# ---- docs/57
		"sp":
			_gain_sp(float(args.get("pct", 0.2)))
			g.vfx.add_text(g.ppos + Vector2(0, -90), "全队技力 +%d%%" % int(float(args.get("pct", 0.2)) * 100.0), Color(0.8, 0.9, 1.0), 16)
		"heal_flat":
			g.combat.heal(amt, "藏品")
			g.vfx.add_text(g.ppos + Vector2(0, -90), "生命 +%d" % int(amt), Color(0.55, 1.0, 0.6), 16)
		"levels":
			# 立即升 n 级：每级补足到下一级所需经验（走 pickups.gain_xp，升级选卡照常弹出）
			for k in int(args.get("n", 1)):
				g.pickups.gain_xp(maxf(0.0, g.xp_need - g.xp) + 0.001)
			g.vfx.show_banner("等级 +%d" % int(args.get("n", 1)))
		"random_relic":
			_random_relics(int(args.get("n", 1)), str(args.get("rarity", "")))
		"clear_rejection":
			var n := 0
			for o in g.squad.ops:
				while o.clear_rejection():
					n += 1
					if not bool(args.get("all", false)):
						break
				if n > 0 and not bool(args.get("all", false)):
					break
			if n > 0:
				g.vfx.show_banner("排异反应解除 ×%d" % n)
		"recruit_one":
			_recruit_one()


## 典训的推进对象：该职业里下一个节点可用、进度最少的干员
func _advance_target(cls: String):
	var best = null
	for o in g.squad.ops:
		if o.cls != cls:
			continue
		var n: Dictionary = o.next_node()
		if n.is_empty() or not o.node_available(n):
			continue
		if best == null or o.prog < best.prog:
			best = o
	return best


## 博士银印：邀请一名随机干员以精英一入队（可婉拒：全队各推进 1 个节点 + 一次成长三选一，docs/252）；编队已满时全队各推进 1 个节点
func _silver_seal() -> void:
	var cards: Array = g.progression.recruit_cards()
	if cards.is_empty():
		g.progression.offer_full("silver")   # 满员：全队各推进一个节点
		return
	var c: Dictionary = cards[g.rng.randi() % cards.size()]
	g.progression.offer_recruit("silver", str(c.id))


## 人事部铜印（docs/57）：邀请一名随机干员入队并推进 1 个成长节点（可婉拒：一次成长三选一，docs/252）；编队已满时改为一次成长三选一
func _recruit_one() -> void:
	var cards: Array = g.progression.recruit_cards()
	if cards.is_empty():
		g.pending_levelups += 1
		g.vfx.show_banner("人事部铜印：编队已满，改为一次成长三选一")
		return
	var c: Dictionary = cards[g.rng.randi() % cards.size()]
	g.progression.offer_recruit("copper", str(c.id))


## 随机获得 n 件藏品（大教堂拼图 / “绝唱”，docs/57 P19）：从当前可出现的候选里按 g.rng 抽，rarity 非空时只抽该档
func _random_relics(n: int, rarity: String) -> void:
	for k in n:
		var has_recruits: bool = not g.progression.recruit_cards(true).is_empty()
		var cands: Array = []
		for r in db.implemented():
			if g.relics.has(r.id) or (rarity != "" and r.rarity != rarity):
				continue
			if r.get("source", "any") != "any" or not can_offer(r, false, has_recruits) or not g.progression.can_gain_relic(r.id):
				continue
			cands.append(r.id)
		if cands.is_empty():
			gain_ingots(12, "暂无可得藏品 · ")
			continue
		var rid: String = cands[g.rng.randi() % cands.size()]
		g.progression.gain_relic(rid, "relicfx")
		g.vfx.show_banner("获得藏品：%s" % db.get_relic(rid).name)


## 按持有藏品数生效（docs/57 P11）：per_relic {stat, per, cap?, classes?, rarity?}；获得藏品时重算来源 relic_count
func refresh_relic_count() -> void:
	if g.stats == null:
		return
	g.stats.remove_source("relic_count")
	for id in g.relics:
		for ef in db.get_relic(id).get("effects", []):
			if ef.get("type", "") != "rule" or ef.get("rule", "") != "per_relic":
				continue
			var a: Dictionary = ef.get("args", {})
			var want: String = str(a.get("rarity", ""))
			var n := 0
			for rid in g.relics:
				if want == "" or db.get_relic(rid).get("rarity", "") == want:
					n += 1
			n = mini(n, int(a.get("cap", 99)))
			if n <= 0:
				continue
			var v: float = float(a.get("per", 0.0)) * n
			var scs: Array = a.get("classes", [])
			if scs.is_empty():
				g.stats.add(StringName(a.stat), "add", v, "relic_count")
			else:
				for c in scs:
					g.stats.add(StringName(a.stat), "add", v, "relic_count", "class:" + str(c))
	g.sync_stats()


## 生还者合约：随机一名干员伤害 +20%，此后每击败一个 Boss 再 +20%
func _contract_start() -> void:
	if g.squad.ops.is_empty():
		return
	var o = g.squad.ops[g.rng.randi() % g.squad.size()]
	contract_op = o.id
	g.stats.add(&"dmg", "add", 0.2, "relic:261", "op:" + o.id)
	g.sync_stats()
	g.vfx.show_banner("生还者合约：%s 伤害 +20%%" % o.display_name())


## stat 名 -> 属性块（core/stat_defs.gd）。add = 百分比加算；mult = 直接乘；flat = 直接加
## 数据里的别名："regen"（按最大生命百分比）→ regen_pct
const STAT_ALIAS := {"regen": &"regen_pct"}


func _apply_stat(stat: String, op: String, v: float, source := "relic", scope := "") -> void:
	var name: StringName = STAT_ALIAS.get(stat, StringName(stat))
	if stat == "regen":
		v *= 0.01
	if not g.stats.has_stat(name):
		push_warning("未知藏品属性: " + stat)
		return
	g.stats.add(name, op, v, source, scope)
	g.sync_stats()


## 按编队构成生效的藏品（协议 / 老蒲扇 / 断杖-破解 / 支柱-援护 / 极速之手）：编队变化与获得时重算
##   squad_scale {stat, per, count: [职业…] | "distinct" | "all", classes?: [职业…], cap?}
##     n = 编队里 count 职业的人数（distinct = 不同职业数，all = 编队人数，上限 cap），效果 per × n；classes 给了就只加到这些职业的干员
##   （原 lone_haste「编队只有 1 人时攻速 +35%」随「独狼」一起删除，2026-09-27 用户定；极速之手改为 squad_scale all）
func refresh_squad() -> void:
	if g.stats == null:
		return
	if vg_on:
		VisGrowth.refresh(g)
	g.stats.remove_source("relic_squad")
	var classes: Array = g.squad.ops.map(func(o): return o.cls)
	for id in g.relics:
		var r: Dictionary = db.get_relic(id)
		for ef in r.get("effects", []):
			if ef.get("type", "") != "rule":
				continue
			var a: Dictionary = ef.get("args", {})
			match ef.rule:
				"squad_scale":
					var n := 0
					var cnt = a.get("count", [])
					if cnt is String and cnt == "all":
						n = classes.size()
					elif cnt is String and cnt == "distinct":
						var seen := {}
						for c in classes:
							seen[c] = true
						n = seen.size()
					else:
						for c in classes:
							if c in cnt:
								n += 1
					n = mini(n, int(a.get("cap", 99)))
					if n <= 0:
						continue
					var v: float = float(a.get("per", 0.0)) * n
					var scs: Array = a.get("classes", [])
					if scs.is_empty():
						g.stats.add(StringName(a.stat), "add", v, "relic_squad")
					else:
						for c in scs:
							g.stats.add(StringName(a.stat), "add", v, "relic_squad", "class:" + str(c))
	g.sync_stats()


## ---------- 每帧 ----------
func tick(dt: float) -> void:
	# 限时修正过期
	if not temps.is_empty():
		temps = temps.filter(func(x): return x.until > g.t)
	# 攻速类藏品（国王的新枪 / 投币玩具）：对全队生效，写进 op_aspd（变化时才重写，避免每帧刷新属性）
	var hm := umbrella_interval_mult()
	if absf(hm - _haste_last) > 0.001:
		_haste_last = hm
		g.stats.remove_source("relic_haste")
		if absf(hm - 1.0) > 0.001:
			g.stats.add(&"op_aspd", "mult", 1.0 / hm, "relic_haste")
		g.sync_stats()
	# 黑色郁金香：技能未生效时累计，最多 60 秒
	# 黑色郁金香（docs/65，用户 10-11 定）：技能生效时暂停计时、不清零
	if rule("black_tulip") > 0 and not g.squad.any_skill_active():
		tulip_t = minf(float(_rule_args("black_tulip").get("t", 60.0)), tulip_t + dt)
	# 深蓝之树：每连续 t 秒未受伤 → 灯火 +amount（数据 relic_effects.json #243 args；docs/65：60 秒窗口 6 分钟后实测 0 次触发，改 15 秒）
	if rule("tree_light") > 0:
		var ta: Dictionary = _rule_args("tree_light")
		no_hurt_t += dt
		if no_hurt_t >= float(ta.get("t", 15.0)):
			no_hurt_t = 0.0
			g.lamp = minf(g.lamp_cap, g.lamp + float(ta.get("amount", 6.0)))
			g.vfx.add_text(g.ppos + Vector2(0, -90), "深蓝之树 · 灯火 +%d" % int(ta.get("amount", 6.0)), Color(0.5, 0.8, 1.0), 15)
	# 夜阳花（docs/240）：灯火低于 below 时每秒回复 per_sec，回到 below 为止——只托住暗淡，不往通明推
	if rule("lamp_floor") > 0:
		var fa: Dictionary = _rule_args("lamp_floor")
		var below: float = float(fa.get("below", 40.0))
		if g.lamp < below:
			var lf0: float = g.lamp
			g.lamp = minf(below, g.lamp + float(fa.get("per_sec", 0.5)) * dt)
			g.telemetry.lamp_note("藏品", g.lamp - lf0)
	calm_t += dt
	stun_all_cd -= dt
	hurt_sp_cd -= dt
	wrath_cd -= dt
	# 每秒技力上限计量
	sp_budget_t -= dt
	if sp_budget_t <= 0.0:
		sp_budget_t = 1.0
		sp_budget.clear()
		steal_used = 0.0
	_fuse_check()
	# 岁怒：上一帧追击命中登记的引爆
	if not wrath_q.is_empty():
		var q: Array = wrath_q
		wrath_q = []
		for p in q:
			_wrath_blast(p)
	_tick_trim()   # 改打法件的连带伤害（docs/203）
	# 碎靶之手：3 秒没有术师命中就清空
	if shatter > 0 and g.t - shatter_t > 3.0:
		shatter = 0
	# 古高卢银币：技能结束时该干员回复技力
	if not coin_q.is_empty():
		var keep: Array = []
		for c in coin_q:
			if g.t >= c.t:
				if c.op != null and g.squad.ops.has(c.op):
					c.op.gain_sp(Bal.v("relic/coin_sp", 0.12))
			else:
				keep.append(c)
		coin_q = keep
	# 职业周期伤害（净尘之手 174 / 断杖-凝神 153 / 尖刺之手 168）：Tick damage_area 带 class，数据给 every / radius / dmg
	for id in cpulse:
		cpulse[id] -= dt
		if cpulse[id] <= 0.0:
			var a: Dictionary = _targs(id)
			cpulse[id] = float(a.get("every", 1.0))
			_class_pulse(id, a)
	# docs/57：定时回技力 / 旗帜区域 / 未受伤回灯火 / 急救包 / 轰隆隆 / 防暴桩
	for id in pulses:
		pulses[id] -= dt
		if pulses[id] <= 0.0:
			var a2: Dictionary = _rule_args_of(id, "sp_pulse")
			pulses[id] = float(a2.get("every", 3.0))
			g.squad.gain_sp(float(a2.get("pct", 0.02)))
	for id in zones:
		_tick_zone(id, dt)
	for id in unhurt:
		var a3: Dictionary = _rule_args_of(id, "unhurt_light")
		unhurt[id] += dt
		if unhurt[id] >= float(a3.get("t", 15.0)):
			unhurt[id] = 0.0
			g.lamp = minf(g.lamp_cap, g.lamp + float(a3.get("amount", 3.0)))
			g.vfx.add_text(g.ppos + Vector2(0, -90), "%s · 灯火 +%d" % [db.get_relic(id).name, int(a3.get("amount", 3.0))], Color(0.5, 0.8, 1.0), 15)
	for id in medkits:
		var a4: Dictionary = _rule_args_of(id, "medkit")
		if medkits[id] > 0 and g.hp > 0.0 and g.hp < g.max_hp * float(a4.get("at", 0.3)):
			medkits[id] -= 1
			g.combat.heal(g.max_hp * float(a4.get("heal", 0.3)), "藏品")
			g.fx.append({"kind": "ring", "pos": g.ppos, "r": 90.0, "life": 0.5, "max": 0.5, "col": Color(0.5, 1.0, 0.65)})
			g.vfx.show_banner("支援急救包：回复 %d%%（剩 %d 个）" % [int(float(a4.get("heal", 0.3)) * 100.0), medkits[id]])
			Sfx.play("relic", -4.0, 1.5, 0.0)
	if not bombs.is_empty():
		_tick_bombs(dt)
	if not stakes.is_empty():
		_tick_stakes(dt)
	# 食腐者手杖：溢出回复每 0.5 秒结算一次
	if overheal > 0.0:
		overheal_t -= dt
		if overheal_t <= 0.0:
			overheal_t = 0.5
			_scavenge()
	# 遥乡之引
	if has_relic("home_zone"):
		_tick_home(dt)
	# 周期生成：地雷 / 支援装置 / 随机充满 / 定时排异（docs/57 P21 P24 P18）
	for tm in timers:
		tm.left -= dt
		if tm.left <= 0.0:
			tm.left = tm.every
			match tm.what:
				"mine":
					_throw_mines()
				"supply":
					var p: Vector2 = g.ppos + Vector2.from_angle(g.rng.randf() * TAU) * 70.0
					g.pickups.drop(p, "heal", 0.0)
					g.vfx.add_text(p + Vector2(0, -30), "补给站 · 回复药剂", Color(0.5, 1.0, 0.65), 14)
				"bomb":
					bombs.append({"pos": g.ppos + Vector2(0, 30), "life": 12.0, "dmg": float(tm.args.get("dmg", 60.0)), "r": float(tm.args.get("radius", 120.0))})
					g.vfx.add_text(g.ppos + Vector2(0, -90), "轰隆隆先生出发", Color(1.0, 0.7, 0.4), 14)
				"crane":
					_crane(tm.args)
				"stakes":
					var dir := Vector2.RIGHT if g.facing >= 0.0 else Vector2.LEFT
					for k in int(tm.args.get("n", 2)):
						var sp: Vector2 = g.ppos + dir * 120.0 + Vector2(0, -40.0 + 80.0 * k)
						stakes.append({"pos": sp, "life": float(tm.args.get("life", 20.0)), "r": float(tm.args.get("radius", 46.0))})
						g.fx.append({"kind": "ring", "pos": sp, "r": 20.0, "life": 0.3, "max": 0.3, "col": Color(0.8, 0.7, 0.5)})
				"fill_random":
					if not g.squad.ops.is_empty():
						var o = g.squad.ops[g.rng.randi() % g.squad.size()]
						o.fill_sp()
						g.vfx.add_text(o.pos + Vector2(0, -60), "技能充满", Color(0.8, 0.9, 1.0), 14)
				"rejection":
					var what2: String = g.doctor.apply_rejection()
					g.vfx.show_banner("排异反应：%s" % what2)
	for mn in mines:
		mn.life -= dt
		if mn.life <= 0.0:
			continue
		for j in g.enemies_sys.query(mn.pos, 50.0):
			var e: Dictionary = g.enemies[j]
			if not e.dead and not e.chest and e.pos.distance_to(mn.pos) < e.r + 26.0:
				_explode_mine(mn)
				break
	mines = mines.filter(func(x): return x.life > 0.0)
	# 受控敌人持续法术伤害
	if dot_mult > 0.0:
		dot_tick -= dt
		if dot_tick <= 0.0:
			dot_tick = 0.5
			# 按敌人生命的时间倍率缩放（与岁怒 / 净尘一致）：固定 18 到 8:00 只剩开局的 1/5，而童趣玩偶 7:00 后才出现
			var per: float = 18.0 * (g.ch.u_dmg_mult if "u_dmg_mult" in g.ch else 1.0) * g.dmg_mult * dot_mult * 0.5 * g.combat.enemy_hp_time_mult()
			var hd: Dictionary = g.combat.make_hit("藏品")
			for e in g.enemies:
				if not e.dead and not e.chest and (e.stun > 0.0 or e.slow > 0.0) and e.pos.distance_squared_to(g.ppos) < 700.0 * 700.0:
					g.combat.damage(e, per, hd)


## 支援地雷组：朝主控身边最密的敌群抛出 MINE_N 枚，落在前方 150–250（原来放在脚下，主控一直在跑，地雷留在身后，
## 实测只占全队伤害 0.75%）。敌群取 400 内至多 24 只里「110 内邻居最多」的那只；没有敌人就朝面向抛。落点散布用 g.rng
func _throw_mines() -> void:
	var near: Array = []
	for j in g.enemies_sys.query(g.ppos, 400.0):
		var e: Dictionary = g.enemies[j]
		if not e.dead and not e.chest:
			near.append(e.pos)
			if near.size() >= 24:
				break
	var dir := Vector2.RIGHT if g.facing >= 0.0 else Vector2.LEFT
	var dist := 180.0
	var best := -1
	for a in near:
		var n := 0
		for b in near:
			if a.distance_squared_to(b) < 110.0 * 110.0:
				n += 1
		if n > best:
			best = n
			dir = (a - g.ppos).normalized() if a.distance_to(g.ppos) > 1.0 else dir
			dist = clampf(a.distance_to(g.ppos), 150.0, 250.0)
	var c: Vector2 = g.ppos + dir * dist
	for k in MINE_N:
		var p: Vector2 = c + Vector2.from_angle(g.rng.randf() * TAU) * g.rng.randf_range(0.0, 45.0)
		mines.append({"pos": p, "life": 25.0})
		g.fx.append({"kind": "ring", "pos": p, "r": 22.0, "life": 0.4, "max": 0.4, "col": Color(1.0, 0.7, 0.3)})
	g.vfx.sparks(g.ppos + Vector2(0, -20), dir, Color(1.0, 0.7, 0.4), 6, 220.0)


func _explode_mine(mn: Dictionary) -> void:
	mn.life = 0.0
	var r := 110.0
	var hd: Dictionary = g.combat.make_hit("地雷")
	for j in g.enemies_sys.query(mn.pos, r + 20.0):
		var e: Dictionary = g.enemies[j]
		if not e.dead and e.pos.distance_to(mn.pos) < r + e.r:
			g.combat.damage(e, Bal.v("relic/mine_dmg", 42.0) * g.dmg_mult * g.combat.enemy_hp_time_mult(), hd)
			if not e.boss:
				g.enemies_sys.apply_kb(e, (e.pos - mn.pos).normalized() * 360.0)
	if PlaceDraw.on():
		_pd().boom("mine", mn.pos)   # 第二版：暖橙爆点 + 焦痕 + 三团烟 + 地面点光（不加外扩光环）
	else:
		g.fx.append({"kind": "explode", "pos": mn.pos, "r": r, "life": 0.4, "max": 0.4, "col": Color(1.0, 0.6, 0.3)})
		g.vfx.sparks(mn.pos, Vector2.ZERO, Color(1.0, 0.7, 0.4), 14, 260.0)
	g.vfx.shake_screen(0.5)
	Sfx.play("boom", -6.0, 1.0, 0.05)


## 藏品直接伤害的范围结算（岁怒 / 净尘 / 食腐）：不打宝箱；描述符显式传，不碰 g.hit（docs/101 B7 ⑤）
func _area(src: String, p: Vector2, r: float, dmg: float) -> void:
	var hd: Dictionary = g.combat.make_hit(src)
	for j in g.enemies_sys.query(p, r + 24.0):
		var e: Dictionary = g.enemies[j]
		if not e.dead and not e.chest and e.pos.distance_to(p) < r + e.r:
			g.combat.damage(e, dmg, hd)


## 岁怒：追击命中处引爆一次大范围法术伤害（按敌人生命的时间倍率缩放）
func _wrath_blast(p: Vector2) -> void:
	var r := 130.0
	_area("岁怒", p, r, Bal.v("relic/wrath_dmg", 45.0) * g.combat.enemy_hp_time_mult())
	g.fx.append({"kind": "explode", "pos": p, "r": r, "life": 0.45, "max": 0.45, "col": Color(1.0, 0.45, 0.3)})
	g.vfx.sparks(p, Vector2.ZERO, Color(1.0, 0.6, 0.35), 16, 280.0)
	Sfx.play("boom", -8.0, 0.8, 0.05)


## 职业周期伤害：该职业每名干员对身边 radius 内的敌人造成法术伤害（dmg × 敌人生命的时间倍率 × 该干员的伤害倍率）。
## 净尘之手（174）的 dmg 缺省读 balance.json relic/dust_dmg，行为与原来相同
func _class_pulse(id: String, a: Dictionary) -> void:
	var cls: String = str(a.get("class", ""))
	var r: float = float(a.get("radius", 120.0))
	var base: float = float(a.get("dmg", Bal.v("relic/dust_dmg", 10.0)))
	var src: String = "净尘" if id == "174" else "藏品"
	var col := Color(0.85, 1.0, 0.9, 0.45) if id == "174" else Color(1.0, 0.75, 0.5, 0.5)
	for o in g.squad.ops:
		if o.cls != cls or o.pos == Vector2.INF:
			continue
		var dmg: float = base * g.combat.enemy_hp_time_mult() * o._dmg_bonus()
		_area(src, o.pos, r, dmg)
		_hit_ring({"pos": o.pos, "r": r, "life": 0.35, "max": 0.35, "col": col})
		if id != "174":
			g.vfx.sparks(o.pos, Vector2.ZERO, col, 10, 220.0)


## 某件藏品里某条规则的 args（缓存同上）
func _rule_args_of(id: String, name: String) -> Dictionary:
	var key := id + ":" + name
	if _rule_cache.has(key):
		return _rule_cache[key]
	var out: Dictionary = {}
	for ef in db.get_relic(id).get("effects", []):
		if ef.get("type", "") == "rule" and ef.get("rule", "") == name:
			out = ef.get("args", {})
			break
	_rule_cache[key] = out
	return out


## 支援起重机（docs/57）：吊起身边 420 内最强的一名非 Boss 敌人（优先精英，其次生命最高），束缚 dur 秒
func _crane(a: Dictionary) -> void:
	var best: Dictionary = {}
	var score := -1.0
	for j in g.enemies_sys.query(g.ppos, float(a.get("range", 420.0))):
		var e: Dictionary = g.enemies[j]
		if e.dead or e.chest or e.boss or e.get("friendly", false) or e.invuln:
			continue
		var s: float = e.maxhp + (1.0e6 if e.elite else 0.0)
		if s > score:
			score = s
			best = e
	if best.is_empty():
		return
	g.enemies_sys.add_cc(best, float(a.get("dur", 3.0)) * g.control_mult)
	best.kb = Vector2.ZERO
	g.fx.append({"kind": "ring", "pos": best.pos, "r": best.r + 18.0, "life": 0.6, "max": 0.6, "col": Color(1.0, 0.85, 0.4)})
	g.vfx.add_text(best.pos + Vector2(0, -best.r - 20.0), "吊起", Color(1.0, 0.85, 0.4), 16)
	Sfx.play("skill", -6.0, 1.2)


## 轰隆隆先生：朝最近的敌人跑，撞上或寿命到就自爆（伤害随时间成长）
func _tick_bombs(dt: float) -> void:
	for b in bombs:
		b.life -= dt
		var tgt: Dictionary = {}
		var bd := 1.0e9
		for j in g.enemies_sys.query(b.pos, 520.0):
			var e: Dictionary = g.enemies[j]
			if e.dead or e.chest or e.get("friendly", false):
				continue
			var d: float = e.pos.distance_squared_to(b.pos)
			if d < bd:
				bd = d
				tgt = e
		if not tgt.is_empty():
			b.pos += (tgt.pos - b.pos).normalized() * 170.0 * dt
			if tgt.pos.distance_to(b.pos) < tgt.r + 12.0:
				b.life = 0.0
		else:
			b.pos = b.pos.move_toward(g.ppos + Vector2(0, 30), 120.0 * dt)
		if b.life <= 0.0:
			_area("轰隆隆", b.pos, b.r, b.dmg * g.dmg_mult * g.combat.enemy_hp_time_mult())   # 11-05 起与地雷分开统计（docs/246 §4）
			for j in g.enemies_sys.query(b.pos, b.r + 20.0):
				var e2: Dictionary = g.enemies[j]
				if not e2.dead and not e2.boss and e2.pos.distance_to(b.pos) < b.r + e2.r:
					g.enemies_sys.apply_kb(e2, (e2.pos - b.pos).normalized() * 300.0)
			if PlaceDraw.on():
				_pd().boom("bomb", b.pos)   # 第二版：薄荷白冷色震荡 + 两道静电折线 + 地面点光
			else:
				g.fx.append({"kind": "explode", "pos": b.pos, "r": b.r, "life": 0.4, "max": 0.4, "col": Color(1.0, 0.6, 0.3)})
				g.vfx.sparks(b.pos, Vector2.ZERO, Color(1.0, 0.7, 0.4), 14, 260.0)
			g.vfx.shake_screen(0.5)
			Sfx.play("boom", -6.0, 1.0, 0.05)
	bombs = bombs.filter(func(x): return x.life > 0.0)


## 防暴桩：靠近的非 Boss 敌人被减速并推开（「阻挡」的简化，docs/57 P21）
func _tick_stakes(dt: float) -> void:
	for s in stakes:
		s.life -= dt
		if s.life <= 0.0:
			continue
		for j in g.enemies_sys.query(s.pos, s.r + 24.0):
			var e: Dictionary = g.enemies[j]
			if e.dead or e.chest or e.boss or e.get("friendly", false):
				continue
			if e.pos.distance_to(s.pos) < s.r + e.r:
				g.enemies_sys.add_cc(e, -INF, 0.3)
				g.enemies_sys.apply_kb(e, (e.pos - s.pos).normalized() * 140.0 * dt * 10.0)
	stakes = stakes.filter(func(x): return x.life > 0.0)


## 溢出回复登记（game.gd _heal / 自然回复调用）
func on_overheal(v: float) -> void:
	if has_relic("scavenger_staff"):
		overheal += v


## 藏品范围伤害的命中圈（会反复触发的五种：职业范围伤、食腐、护盾脉冲、击杀爆炸、冰冻扩散）；fx/ring_lite 1 = 不画，
## 与 10-13「去掉攻击 / 技能命中的装饰扩散环」一致（docs/450 样张；缺省 0 = 照旧）。布置 / 救命类的圈（医疗包、地雷、归处……）不走这里
func _hit_ring(d: Dictionary) -> void:
	if Bal.v("fx/ring_lite", 0.0) > 0.0 or g.world.fxu:   # 特效统一（docs/451 §1）也不画
		return
	d["kind"] = "ring"
	g.fx.append(d)


## 食腐者手杖：把累计的溢出回复转成主控身边的法术伤害
func _scavenge() -> void:
	var amt := overheal
	overheal = 0.0
	var dmg: float = amt * Bal.v("relic/scavenge_mult", 8.0) * g.combat.enemy_hp_time_mult()
	if dmg < 1.0:
		return
	_area("食腐", g.ppos, 150.0, dmg)
	_hit_ring({"pos": g.ppos, "r": 150.0, "life": 0.3, "max": 0.3, "col": Color(0.6, 1.0, 0.55, 0.4)})


## 遥乡之引：区域每 60 秒换一次位置（主控身边 220–360，且在黑潮圈内）；站在里面每秒回复 3% 生命、技力回复 +30%
func _tick_home(dt: float) -> void:
	home_t -= dt
	if home_pos == Vector2.INF or home_t <= 0.0:
		home_t = 60.0
		var p: Vector2 = g.ppos
		for k in 8:
			p = g.ppos + Vector2.from_angle(g.rng.randf() * TAU) * g.rng.randf_range(220.0, 360.0)
			if p.distance_to(g.zone_c) < g.zone_r - HOME_R:
				break
		home_pos = p
		g.fx.append({"kind": "ring", "pos": home_pos, "r": HOME_R, "life": 0.8, "max": 0.8, "col": Color(0.5, 1.0, 0.9)})
	if in_home():
		g.combat.heal(g.max_hp * 0.03 * dt, "遥乡")


func in_home() -> bool:
	return home_pos != Vector2.INF and g.ppos.distance_to(home_pos) < HOME_R


## 旗帜类区域（遗落之帜，docs/57 P12）：rule zone {r, every, dmg, aspd, heal, sp}；每 every 秒换一次位置（主控身边 220–360 且在黑潮圈内）
func _tick_zone(id: String, dt: float) -> void:
	var z: Dictionary = zones[id]
	var a: Dictionary = _rule_args_of(id, "zone")
	var r: float = float(a.get("r", HOME_R))
	z.t -= dt
	if z.pos == Vector2.INF or z.t <= 0.0:
		z.t = float(a.get("every", 60.0))
		var p: Vector2 = g.ppos
		for k in 8:
			p = g.ppos + Vector2.from_angle(g.rng.randf() * TAU) * g.rng.randf_range(220.0, 360.0)
			if p.distance_to(g.zone_c) < g.zone_r - r:
				break
		z.pos = p
		g.fx.append({"kind": "ring", "pos": p, "r": r, "life": 0.8, "max": 0.8, "col": Color(1.0, 0.8, 0.4)})
	if in_zone(id) and float(a.get("heal", 0.0)) > 0.0:
		g.combat.heal(g.max_hp * float(a.get("heal", 0.0)) * dt, "藏品")


func in_zone(id: String) -> bool:
	var z: Dictionary = zones.get(id, {})
	if z.is_empty() or z.pos == Vector2.INF:
		return false
	return g.ppos.distance_to(z.pos) < float(_rule_args_of(id, "zone").get("r", HOME_R))


## 站在区域里的某项加成合计（dmg / aspd / sp）
func _zone_bonus(key: String) -> float:
	var v := 0.0
	for id in zones:
		if in_zone(id):
			v += float(_rule_args_of(id, "zone").get(key, 0.0))
	return v


func _pd():
	if pdraw == null:
		pdraw = PlaceDraw.new(g)
	return pdraw


## 放置物第二版的敌人之上一遍（world._draw_sorted_entities 之后调用）；开关关着时什么都不画
func draw_upper() -> void:
	if PlaceDraw.on():
		_pd().draw_upper(self)


func draw() -> void:
	var v2 := PlaceDraw.on()
	if v2:
		_pd().draw_ground(self)   # 警示虚线圈 / 影子 / 焦痕；装置本体在 draw_upper
	var lr_top: bool = LateRead.on("s3") and not v2   # docs/247 S3：地雷 / 轰隆隆改在敌人之上由 draw_placed_top 画（放置物第二版开着时由它画，S3 不接管）
	for mn in (mines if not (v2 or lr_top) else []):
		var bl: float = 0.5 + 0.5 * sin(g.t * 8.0)
		g.draw_set_transform(mn.pos, 0.0, Vector2(1.0, 0.6))
		g.draw_circle(Vector2.ZERO, 9.0, Color(0.25, 0.22, 0.2))
		g.draw_circle(Vector2.ZERO, 4.0, Color(1.0 + bl, 0.5 + bl * 0.5, 0.3, 0.8))
		g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 遥乡：地面上一片淡青色的圈，呼吸光
	if home_pos != Vector2.INF and has_relic("home_zone"):
		var bl2: float = 0.5 + 0.5 * sin(g.t * 2.5)
		var inside := in_home()
		g.draw_set_transform(home_pos, 0.0, Vector2(1.0, 0.55))
		g.draw_circle(Vector2.ZERO, HOME_R, Color(0.4, 1.0, 0.85, LateRead2.fill_a(0.07 + 0.05 * bl2 + (0.06 if inside else 0.0))))   # docs/251 V9：填充封顶 0.04（边本来就呼吸）
		var rv: float = LateRead2.ring_vis()
		g.draw_arc(Vector2.ZERO, HOME_R, 0.0, TAU, 48, Color(0.55, 1.0, 0.9, (0.45 + 0.25 * bl2) * rv), 2.0)
		if not g.world.fxu:   # 特效统一（docs/451 §1）：里面往外扩的细圈不画，范围线留着
			g.draw_arc(Vector2.ZERO, HOME_R * (0.35 + 0.6 * fmod(g.t * 0.4, 1.0)), 0.0, TAU, 40, Color(0.7, 1.0, 0.95, 0.35 * (1.0 - fmod(g.t * 0.4, 1.0)) * rv), 1.5)
		g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 旗帜：金色地圈 + 旗杆与飘动的三角旗
	for id in zones:
		var z: Dictionary = zones[id]
		if z.pos == Vector2.INF:
			continue
		var zr: float = float(_rule_args_of(id, "zone").get("r", HOME_R))
		var ins := in_zone(id)
		var wv: float = sin(g.t * 6.0) * 4.0
		g.draw_set_transform(z.pos, 0.0, Vector2(1.0, 0.55))
		g.draw_circle(Vector2.ZERO, zr, Color(1.0, 0.8, 0.4, LateRead2.fill_a(0.06 + (0.06 if ins else 0.0))))   # docs/251 V9：填充封顶 0.04、边呼吸（站在里面时边更亮）
		g.draw_arc(Vector2.ZERO, zr, 0.0, TAU, 48, Color(1.0, 0.85, 0.5, (0.7 * LateRead2.ring_vis() if ins and LateRead2.on("ground_ring_edge") else 0.5 * LateRead2.edge_breath(g.t, float(z.pos.x) * 0.003))), 2.0)
		g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		g.draw_line(z.pos, z.pos + Vector2(0, -54), Color(0.5, 0.4, 0.3), 2.0)
		g.draw_colored_polygon(PackedVector2Array([z.pos + Vector2(0, -54), z.pos + Vector2(26 + wv, -46), z.pos + Vector2(0, -38)]), Color(1.0, 0.75, 0.3, 0.9))
	# 轰隆隆：小圆身子 + 红灯
	for b in (bombs if not (v2 or lr_top) else []):
		g.draw_circle(b.pos, 8.0, Color(0.35, 0.35, 0.4))
		g.draw_circle(b.pos + Vector2(0, -3), 3.0, Color(1.0, 0.3 + 0.4 * (0.5 + 0.5 * sin(g.t * 12.0)), 0.3))
	# 防暴桩：木桩
	for s in (stakes if not v2 else []):
		g.draw_rect(Rect2(s.pos + Vector2(-5, -26), Vector2(10, 30)), Color(0.55, 0.42, 0.3))
		g.draw_rect(Rect2(s.pos + Vector2(-7, -28), Vector2(14, 5)), Color(0.85, 0.75, 0.3))


## 后期可读性 S3（docs/247，render/late_read）：地雷 / 轰隆隆在敌人之上画，尺寸下限 + 我方青白描边 + 0.8 秒呼吸（LateRead.placed）。
## 地雷贴地扁圆、中心闪灯改成我方青白；轰隆隆立体圆身、头顶一格暖白灯（不用红：红只留给危险）。只画不改状态
func draw_placed_top(ci: CanvasItem) -> void:
	if not LateRead.on("s3") or PlaceDraw.on():   # 放置物第二版开着时它自己画在敌人之上
		return
	var rmin: float = LateRead.k("s3_rmin", 14.0)
	for mn in mines:
		LateRead.placed(ci, mn.pos, rmin, LateRead.ALLY_COL, Color(0.16, 0.2, 0.24), g.t, fmod(mn.pos.x * 0.013, 1.0), true)
	for b in bombs:
		LateRead.placed(ci, b.pos + Vector2(0, -4), rmin + 2.0, LateRead.ALLY_COL, Color(0.22, 0.26, 0.32), g.t, fmod(b.pos.y * 0.017, 1.0), false, Color(1.0, 0.95, 0.8, 0.6 + 0.4 * (0.5 + 0.5 * sin(g.t * 12.0))))


## ---------- 动态倍率（每次伤害查询）----------
## 国王套装的「低血」状态（主控生命 < KING_LOW）
func king_low() -> bool:
	return g.hp < g.max_hp * Bal.v("relic/king_low", 0.4)


## 黑色郁金香当前加成（技能生效时为 0；HUD 也读这个）
func tulip_bonus() -> float:
	if int(rules.get("black_tulip", 0)) <= 0 or tulip_t <= 0.0 or g.squad.any_skill_active():
		return 0.0
	var a: Dictionary = _rule_args("black_tulip")
	return float(a.get("max", 0.6)) * tulip_t / float(a.get("t", 60.0))


## 额外伤害倍率：限时修正 + 国王的冠冕 + 黑色郁金香 + 刻勋之手
func dmg_extra() -> float:
	var m := 1.0 + perm_dmg
	for x in temps:
		if x.stat == "dmg":
			m *= 1.0 + x.value
	if int(rules.get("king_crown", 0)) > 0:
		m *= (2.5 if king_n >= 3 else 1.5) if king_low() else 1.1
	m *= 1.0 + tulip_bonus()
	# 火油与药膏：低灯火时全队伤害 +50%（深蓝·低灯火不挑编队的收益）
	if int(rules.get("low_light_sp", 0)) > 0 and g.lamp < DEEP_LAMP:
		m *= 1.5
	# docs/57：古乔治营养原浆（生命越高伤害越高）、旗帜区域
	if int(rules.get("hp_dmg", 0)) > 0:
		m *= 1.0 + float(_rule_args("hp_dmg").get("max", 0.3)) * clampf(g.hp / maxf(1.0, g.max_hp), 0.0, 1.0)
	if not zones.is_empty():
		m *= 1.0 + _zone_bonus("dmg")
	return m


## 追击与召唤物的额外倍率：无字珊瑚（低灯火）
func followup_extra(op = null) -> float:
	if op != null and not op.in_lane("summon"):
		return 1.0   # 召唤驻场专属（docs/181 §3.3）
	return 1.0 + Bal.v("relic/coral_followup", 0.6) if has_relic("coral") and g.lamp < DEEP_LAMP else 1.0


## 按命中描述符的倍率：碎靶之手（术师叠层）、荣耀绶带（不带范围效果的单体攻击）、Scout的狙击镜（远程命中按距离，docs/57 P15）
func hit_mult(h: Dictionary, e: Dictionary = {}) -> float:
	var m := 1.0
	if shatter > 0 and h.get("class", "") == "术师" and has_relic("shatter_hand"):
		m *= 1.0 + 0.05 * shatter
	if has_relic("glory_ribbon") and not h.tags.has("area") and h.get("origin", "") != "relic":
		m *= 1.5
	if int(rules.get("far_dmg", 0)) > 0 and h.get("range", "") == "远程" and h.get("origin", "") != "relic" and not e.is_empty():
		var o = g.squad.get_op(str(h.get("op", "")))
		if o != null and o.pos != Vector2.INF:
			var a: Dictionary = _rule_args("far_dmg")
			m *= 1.0 + float(a.get("max", 0.5)) * clampf(o.pos.distance_to(e.pos) / float(a.get("at", 300.0)), 0.0, 1.0)
	if not e.is_empty():
		m *= _trim_mult(h, e)   # 改打法件（docs/203）
	return m


## 攻击间隔倍率（<1 更快）：国王的新枪、投币玩具 / 骑士戒律（极速之手改为按编队人数生效，见 refresh_squad）
func umbrella_interval_mult() -> float:
	var m := 1.0
	if rule("king_gun") > 0:
		m *= 0.667 if king_low() else 1.0 / 1.1
	# 投币玩具（rule 3）/ 骑士戒律（5）：终局源石锭中位 144–214，实际一直顶格，上限 30% / 50% → 20% / 30%（2026-09-27）
	var coin: int = rule("coin_toy")
	if coin > 0:
		var cap: float = 0.2 if coin == 3 else 0.3
		m /= 1.0 + minf(cap, float(ingot_total() / 5) * coin * 0.01)   # 熔铸后按源石锭总值算（docs/74）
	# docs/57：限时攻速（疗养卡）、紧急活性剂（生命越低越快）、旗帜区域
	for x in temps:
		if x.stat == "op_aspd":
			m /= 1.0 + x.value
	if rule("low_hp_haste") > 0:
		var a: Dictionary = _rule_args("low_hp_haste")
		var at: float = float(a.get("at", 0.3))
		var k: float = clampf((1.0 - g.hp / maxf(1.0, g.max_hp)) / maxf(0.01, 1.0 - at), 0.0, 1.0)
		m /= 1.0 + float(a.get("max", 0.6)) * k
	if not zones.is_empty():
		m /= 1.0 + _zone_bonus("aspd")
	# 《旧高卢地名源流考》（docs/203）：护盾满层时全队攻速
	if rule("shield_full_haste") > 0 and g.shield_max > 0 and g.shield >= g.shield_max:
		m /= 1.0 + float(_rule_args("shield_full_haste").get("value", 0.15))
	return m


## 受伤倍率：佣兵保单（低灯火）、国王的圆饼
func taken_mult() -> float:
	var m: float = g.dmg_taken_mult
	if has_relic("merc_policy") and g.lamp < DEEP_LAMP:
		m *= 0.7
	if rule("king_cake") > 0:
		m *= 0.7 if king_low() else 0.95
	if rule("bone_blood") > 0 and g.knight_alive:
		m *= 1.8   # 骑士骨血：骑士阵亡 / 离队后不再加受伤（EA 验收 P1-4）
	for x in temps:
		if x.stat == "dmg_taken":
			m *= maxf(0.0, 1.0 + x.value)   # 铁卫-临时要塞（docs/57 P8）
	# 铁卫-高塔（docs/203）：每层护盾减伤
	if rule("shield_dr") > 0 and g.shield > 0:
		var sd: Dictionary = _rule_args("shield_dr")
		m *= 1.0 - minf(float(sd.get("cap", 0.4)), float(sd.get("per", 0.08)) * float(g.shield))
	return m


## 技力回复倍率：火油与药膏、国王的枝条、遥乡之引
func sp_extra() -> float:
	var m := 1.0
	if rule("low_light_sp") > 0 and g.lamp < DEEP_LAMP:
		m *= 1.5
	if rule("king_branch") > 0:
		m *= 1.5 if king_low() else 1.1
	if has_relic("home_zone") and in_home():
		m *= 1.3
	if not zones.is_empty():
		m *= 1.0 + _zone_bonus("sp")
	return m


## ---------- 事件钩子（game.gd 调用）----------
func on_dodge() -> void:
	if has_relic("return"):
		_temp("dmg", 1.3, 6.0, "121")
	elif has_relic("kazimierz_glory"):
		_temp("dmg", 0.6, 6.0, "120")
	# 锈刃-可视静谧（docs/57）：闪避后无敌
	for t in _triggers("Dodge"):
		if t[1].get("do", "") == "invuln":
			g.invuln = maxf(g.invuln, float(t[1].get("args", {}).get("dur", 1.0)))


## 技能开始（character.spend_sp）：o 为施放的干员，i 为技能序号
func on_skill_start(o = null, i := -1) -> void:
	if has_relic("greens_can"):
		_temp("dmg", 0.6, 3.0, "110")
	if has_relic("syracusan_wrath"):
		_temp("dmg", 1.0, 1.0, "111")
	if has_relic("gaul_coin") and o != null and i >= 0:
		coin_q.append({"t": g.t + float(o.skill_def(i).get("dur", 0.0)), "op": o})
	# docs/57：数据驱动的 SkillStarted（refund / stack_stat / 带职业的 temp_stat）；110 / 111 仍走上面的写法
	for t in _triggers("SkillStarted"):
		var id: String = t[0]
		if id in ["110", "111", "85"]:
			continue
		var a: Dictionary = t[1].get("args", {})
		var cls: String = str(a.get("class", ""))
		if cls != "" and (o == null or o.cls != cls):
			continue
		match str(t[1].get("do", "")):
			"refund":
				if o != null and i >= 0 and not o.perm[i]:
					o.sp[i] = maxf(o.sp[i], o.sp_need(i) * float(a.get("pct", 0.35)))
			"stack_stat":
				sp_stack[id] = mini(int(a.get("max", 4)), int(sp_stack.get(id, 0)) + 1)
				g.stats.remove_source("relic_stack:" + id)
				g.stats.add(StringName(a.stat), str(a.get("op", "add")), float(a.get("per", 0.0)) * sp_stack[id], "relic_stack:" + id)
				g.sync_stats()
			"temp_stat":
				_temp(str(a.stat), float(a.value), float(a.get("dur", 3.0)), id)
				if a.has("stat2"):
					_temp(str(a.stat2), float(a.value2), float(a.get("dur", 3.0)), id + "b")


## 升级（pickups.gain_xp）：疗养体验卡 / 疗养特供卡（docs/57 P9）
func on_levelup(_n: int) -> void:
	if rule("ingot_level") > 0 and _n > 0:   # 经济藏品（docs/324）：每升一级源石锭 +N
		gain_ingots(rule("ingot_level") * _n, _econ_name("ingot_level"))
	for t in _triggers("LevelUp"):
		var a: Dictionary = t[1].get("args", {})
		if str(t[1].get("do", "")) == "temp_stat":
			_temp(str(a.stat), float(a.value), float(a.get("dur", 10.0)), t[0])


## 招募一名干员入队（squad.add；开局干员不算）：docs/57 P10
func on_recruit(op) -> void:
	for t in _triggers("Recruited"):
		var id: String = t[0]
		var a: Dictionary = t[1].get("args", {})
		if bool(a.get("once", false)) and used.get(id, false):
			continue
		var cls: String = str(a.get("class", ""))
		if cls != "" and op.cls != cls:
			continue
		match str(t[1].get("do", "")):
			"advance":
				if not op.next_node().is_empty() and op.node_available(op.next_node()):
					op.advance("")
					g.vfx.show_banner("%s：%s 推进一个成长节点" % [db.get_relic(id).name, op.display_name()])
			"sp":
				op.gain_sp(float(a.get("pct", 0.2)))
			"ingots":
				gain_ingots(int(a.get("amount", 10)))
			"growth_pick":
				g.pending_levelups += int(a.get("n", 1))
		if bool(a.get("once", false)):
			used[id] = true


func on_hurt(src_corrode: bool, amount := 0.0) -> void:
	no_hurt_t = 0.0
	calm_t = 0.0
	for id in unhurt:
		unhurt[id] = 0.0
	# docs/57 P23：受击全屏真伤（碎片大厦的回忆，带冷却）、受重击周围晕眩（荣耀套餐）
	for t in _triggers("DamageTaken"):
		var id: String = t[0]
		var a: Dictionary = t[1].get("args", {})
		match str(t[1].get("do", "")):
			"damage_all":
				if g.t < float(hurt_cd.get(id, -1.0)):
					continue
				hurt_cd[id] = g.t + float(a.get("cd", 30.0))
				var dmg: float = float(a.get("dmg", 120.0)) * g.combat.enemy_hp_time_mult()
				var hd: Dictionary = g.combat.make_hit("真实")
				for e in g.enemies:
					if e.dead or e.chest or e.get("friendly", false):
						continue
					g.combat.damage(e, minf(dmg, e.maxhp * float(a.get("boss_pct", 0.03))) if e.boss else dmg, hd)
				g.fx.append({"kind": "rays", "pos": g.ppos, "life": 0.8, "max": 0.8, "col": Color(1.0, 0.95, 0.8)})
				g.vfx.show_banner("%s：全场真实伤害" % db.get_relic(id).name)
				Sfx.play("boom", -4.0, 0.9, 0.05)
			"stun_near":
				if amount < g.max_hp * float(a.get("min_pct", 0.1)):
					continue
				var r: float = float(a.get("r", 180.0))
				for j in g.enemies_sys.query(g.ppos, r + 24.0):
					var e2: Dictionary = g.enemies[j]
					if not e2.dead and not e2.chest and not e2.boss and e2.pos.distance_to(g.ppos) < r + e2.r:
						g.enemies_sys.add_cc(e2, float(a.get("dur", 3.0)) * g.control_mult)
				g.fx.append({"kind": "ring", "pos": g.ppos, "r": r, "life": 0.5, "max": 0.5, "col": Color(1.0, 0.9, 0.6)})
				g.vfx.add_text(g.ppos + Vector2(0, -96), "荣耀套餐 · 周围眩晕", Color(1.0, 0.9, 0.6), 15)
	# 盘蛇之匣：受伤回技力 pct，神经损伤来源再加 corrode_extra（数据 relic_effects.json #94）
	if has_relic("bloom"):
		var a: Dictionary = _targs("94")
		_gain_sp(float(a.get("pct", 0.03)) + (float(a.get("corrode_extra", 0.03)) if src_corrode else 0.0))
	# 铁卫-无锋：主控受击时该职业回技力 pct，内置冷却 icd 秒（#145；pct 可被 balance.json relic/iron_sp 覆盖）
	if has_relic("iron_guard") and hurt_sp_cd <= 0.0:
		var a: Dictionary = _targs("145")
		hurt_sp_cd = float(a.get("icd", 0.5))
		for o in g.squad.ops:
			if o.cls == str(a.get("class", "重装")):
				o.gain_sp(Bal.v("relic/iron_sp", float(a.get("pct", 0.05))))
	if has_relic("little_granfaloon") and stun_all_cd <= 0.0:
		stun_all_cd = 30.0
		for e in g.enemies:
			if not e.dead and not e.chest and not e.boss:
				g.enemies_sys.add_cc(e, 3.0)
		g.fx.append({"kind": "rays", "pos": g.ppos, "life": 0.7, "max": 0.7, "col": Color(1.0, 0.9, 0.6)})
		g.vfx.show_banner("小格兰法洛：全场眩晕")
		Sfx.play("skill", -2.0, 0.7)


## 生命归零：时光之末复活一次。返回 true 表示已复活
func on_death() -> bool:
	if has_relic("time_end") and not revived:
		revived = true
		g.hp = g.max_hp * 0.5
		g.invuln = 2.0
		g.fx.append({"kind": "rays", "pos": g.ppos, "life": 0.9, "max": 0.9, "col": Color(1.0, 0.85, 0.5)})
		g.vfx.show_banner("时光之末 —— 队长重新站了起来")
		Sfx.play("levelup", 0.0, 0.7)
		return true
	return false


func on_kill(e: Dictionary, h: Dictionary = {}) -> void:
	_trim_on_kill(e, h)   # 改打法件（docs/203）
	if not e.get("dead", false):   # 经济藏品（docs/324）：补给箱 / 击杀计数（只数一次）
		if e.get("chest", false):
			if rule("ingot_crate") > 0:
				gain_ingots(rule("ingot_crate"), _econ_name("ingot_crate"))
		elif rule("ingot_kills") > 0:
			econ_kills += 1
			if econ_kills >= rule("ingot_kills"):
				econ_kills = 0
				gain_ingots(1, "-")
	var dk: float = float(e.get("dk", 1.0))   # 怪物密度缩放过的普通怪：击杀权重 1/density（docs/50 §16），其余 1
	if has_relic("medal_hand"):
		perm_dmg = minf(0.3, perm_dmg + 0.001 * dk)
	# 生还者合约：每击败一个 Boss，被选中的干员再 +20%
	if e.get("boss", false) and not e.get("dead", false) and contract_op != "" and has_relic("survivor_contract"):
		g.stats.add(&"dmg", "add", 0.2, "relic:261", "op:" + contract_op)
		g.sync_stats()
		g.vfx.show_banner("生还者合约：伤害再 +20%")
	if e.get("dead", false):
		return
	# 击杀回复（docs/74 L2）：每 killheal_n 击杀权重回复 killheal_pct 最大生命；精英算 killheal_elite、Boss 算 killheal_boss。
	# 宝箱 / 友方 / 泪滴（不计击杀数）不算
	if rule("killheal") > 0 and not e.get("chest", false) and not e.get("friendly", false) and str(e.get("type", "")) != "tear":
		if e.get("boss", false) or e.get("elite", false) or dk == 1.0:
			kh_cnt += int(Bal.v("relic/killheal_boss", 60.0)) if e.get("boss", false) else (int(Bal.v("relic/killheal_elite", 10.0)) if e.get("elite", false) else 1)
		else:
			kh_frac += dk
			kh_cnt += int(kh_frac)
			kh_frac -= floorf(kh_frac)
		var need: int = maxi(1, int(Bal.v("relic/killheal_n", 60.0)))
		while kh_cnt >= need:
			kh_cnt -= need
			if g.hp > 0.0:
				g.combat.heal(g.max_hp * Bal.v("relic/killheal_pct", 0.02), "击杀回复")
				g.vfx.add_text(g.ppos + Vector2(0, -84), "+%s%%" % _pct_s(Bal.v("relic/killheal_pct", 0.02)), Color(0.55, 1.0, 0.6), 13)
	# 聚火源石虫（docs/240）：击败精英 / Boss 时灯火 +elite / +boss（宝箱、友方不算）
	if rule("elite_light") > 0 and (e.get("elite", false) or e.get("boss", false)) and not e.get("chest", false) and not e.get("friendly", false):
		var la: Dictionary = _rule_args("elite_light")
		var ladd: float = float(la.get("boss", 15.0)) if e.get("boss", false) else float(la.get("elite", 4.0))
		var le0: float = g.lamp
		g.lamp = minf(g.lamp_cap, g.lamp + ladd)
		g.telemetry.lamp_note("藏品", g.lamp - le0)
		if g.lamp > le0:
			g.vfx.add_text(g.ppos + Vector2(0, -90), "聚火源石虫 · 灯火 +%d" % int(ladd), Color(1.0, 0.8, 0.45), 15)
	# docs/57 P25：击杀回技力（积攒之手，按出手干员的职业）
	for t in _triggers("EnemyKilled"):
		var a: Dictionary = t[1].get("args", {})
		if str(t[1].get("do", "")) == "sp" and a.has("class") and g.hit.get("class", "") == str(a.class):
			_budget_sp(t[0], str(g.hit.get("op", "")), float(a.get("pct", 0.03)) * (float(e.get("dk", 1.0)) if Bal.v("enemy/density_kill_comp", 1.0) > 0.0 else 1.0), float(a.get("cap", 0.09)))   # 按击杀权重（docs/50 §16.8），每秒上限不变
	# docs/57 P16：击败 Boss 时（赤金的远征 / 立体艺术装置 / 判官经文布 / 国王的水晶）
	if e.get("boss", false):
		for t in _triggers("BossKilled"):
			var a2: Dictionary = t[1].get("args", {})
			var nm: String = db.get_relic(t[0]).name
			if a2.has("lose_hp"):
				g.combat.lose_hp(g.hp * float(a2.lose_hp), "relic")
				g.hp = maxf(g.hp, 1.0)
			if a2.has("heal"):
				g.combat.heal(g.max_hp * float(a2.heal), "藏品")
			if a2.has("ingots"):
				gain_ingots(int(a2.ingots), "-")
			if a2.has("growth_pick"):
				g.pending_levelups += int(a2.growth_pick)
			if a2.has("choice_extra"):
				rules["choice_extra"] = rule("choice_extra") + int(a2.choice_extra)
			g.vfx.show_banner("%s：击败 Boss 的报偿" % nm)


## 旧接口（水月伞击调用）：荣耀绶带已改为按描述符生效（hit_mult），这里恒为 1，避免重复加成
func single_hit_mult(_hit_count: int) -> float:
	return 1.0


## 任意命中（带伤害描述符）。藏品自己造成的伤害（origin == relic）不再触发藏品，避免连锁。
## amount：这一下打进敌人生命的伤害（护盾之后、扣血之前；combat.damage 传入，缺省 0 = 不知道）
func on_hit(e: Dictionary, h: Dictionary, amount := 0.0) -> void:
	if h.get("origin", "") == "relic":
		return
	_trim_on_hit(e, h, amount)   # 改打法件（docs/203）
	# 吸血（docs/74 L1）：食腐者手杖的伤害显式排除（它的 origin 已是 relic，这里再保一道，防回路）
	if amount > 0.0 and int(rules.get("lifesteal", 0)) > 0 and str(h.get("src", "")) != "食腐":
		_lifesteal(minf(amount, maxf(0.0, float(e.get("hp", amount)))))
	if has_relic("inquisition_fire"):
		_budget_sp("229", "", 0.002, Bal.v("relic/judge_cap", 0.04))
	var cls: String = h.get("class", "")
	if cls == "近卫" and has_relic("broken_halberd"):
		_budget_sp("139", h.get("op", ""), 0.0025, 0.02)
	if cls == "术师" and has_relic("shatter_hand"):
		shatter = mini(10, shatter + 1)
		shatter_t = g.t
	# docs/57：数据驱动的「命中回技力」（衍生者终端 130 等）；229 / 139 / 171 仍走上面 / 下面的写法
	for t in _triggers("Hit"):
		if t[0] in ["229", "139", "171", "170", "234", "169", "112", "175"] or str(t[1].get("do", "")) != "sp":
			continue
		var a: Dictionary = t[1].get("args", {})
		if a.has("class") and cls != str(a.class):
			continue
		var cond: Dictionary = t[1].get("if", {})
		if cond.has("tags_any") and not g.combat.is_followup(h):
			continue
		if not _lane_ok(t[0], h):
			continue
		_budget_sp(t[0], h.get("op", "") if a.has("class") or cond.has("tags_any") else "", float(a.get("pct", 0.002)), float(a.get("cap", 0.01)))
	if not g.combat.is_followup(h):
		return
	# 追击命中：扣挠之手（目标当前生命 pct，Boss boss_pct，每个敌人每 icd 秒一次；数据 #170）
	if has_relic("scratch_hand") and not e.dead and g.t >= float(e.get("claw_t", 0.0)) and _lane_ok("170", h):
		var a: Dictionary = _targs("170")
		e["claw_t"] = g.t + float(a.get("icd", 0.5))
		g.combat.damage(e, e.hp * (float(a.get("boss_pct", 0.005)) if e.boss else float(a.get("pct", 0.03))), g.combat.make_hit("真实"))
	# 炸裂之手：造成这次追击的干员回技力（每秒最多 2.5%）
	if has_relic("burst_hand") and _lane_ok("171", h):
		_budget_sp("171", h.get("op", ""), 0.005, 0.025)
	# 岁怒：冷却好了就在这次追击的目标处引爆
	if has_relic("wrath") and wrath_cd <= 0.0 and _lane_ok("234", h):
		wrath_cd = 8.0
		wrath_q.append(e.pos)


## 触发条件里的流派（docs/181：if.lane）：出手干员要属于这一流派；没写 lane 的藏品不限
func _lane_ok(id: String, h: Dictionary) -> bool:
	var l: String = str(_trigger(id).get("if", {}).get("lane", ""))
	if l == "":
		return true
	var o = g.squad.get_op(str(h.get("op", "")))
	return o != null and o.in_lane(l)


## 狙击命中：扼喉之手处决（该职业干员的任意命中；数据 #169：args.class / not_boss、if.target_hp_below）
func sniper_execute(e: Dictionary, h: Dictionary) -> bool:
	if not has_relic("throat_hand"):
		return false
	var ef: Dictionary = _trigger("169")
	var a: Dictionary = ef.get("args", {})
	if h.get("class", "") != str(a.get("class", "狙击")):
		return false
	if bool(a.get("not_boss", true)) and e.boss:
		return false
	return e.hp < e.maxhp * float(ef.get("if", {}).get("target_hp_below", 0.2))


## 某件藏品的第一条 trigger 效果（没有则空字典）；藏品的触发参数一律从 relic_effects.json 读，不在代码里写死（docs/55 §4）
func _trigger(id: String) -> Dictionary:
	for ef in db.get_relic(id).get("effects", []):
		if ef.get("type", "") == "trigger":
			return ef
	return {}


func _targs(id: String) -> Dictionary:
	return _trigger(id).get("args", {})


## 限时修正。key 相同（同一件藏品）再次触发只刷新时长：原来每次闪避 / 施放各追加一条、在 dmg_extra 里逐条相乘，
## 挨打多的玩家闪避几次就是 ×2.3ⁿ（2026-09-26 纸面核算发现）
func _temp(stat: String, value: float, dur: float, key := "") -> void:
	if key != "":
		for x in temps:
			if x.get("key", "") == key:
				x.until = maxf(x.until, g.t + dur)
				return
	temps.append({"stat": stat, "value": value, "until": g.t + dur, "key": key})


## 藏品回技力：全队干员按各自需求的百分比充能
func _gain_sp(pct: float) -> void:
	g.squad.gain_sp(pct)


## 吸血（docs/74 L1）：伤害的 steal_pct 转为主控生命；每秒上限 steal_cap 最大生命，生命低于 steal_low_at 时上限 × steal_low_mult。
## 上限按未乘受治疗加成的量计（之后 combat.heal 再乘受治疗加成 / 侵蚀创口）；多段 / 持续伤害都算，由每秒上限兜住
var _steal_k: Array = []   # [pct, cap, low_at, low_mult]：每次命中都查，首次用时从 balance.json 取一次


func _lifesteal(dmg: float) -> void:
	if g.hp <= 0.0 or g.max_hp <= 0.0:
		return
	if _steal_k.is_empty():
		_steal_k = [Bal.v("relic/steal_pct", 0.0005), Bal.v("relic/steal_cap", 0.005), Bal.v("relic/steal_low_at", 0.5), Bal.v("relic/steal_low_mult", 2.0)]
	var cap: float = g.max_hp * float(_steal_k[1])
	if g.hp < g.max_hp * float(_steal_k[2]):
		cap *= float(_steal_k[3])
	var room: float = cap - steal_used
	if room <= 0.0:
		return
	var v: float = minf(dmg * float(_steal_k[0]), room)
	if v <= 0.0:
		return
	steal_used += v
	g.combat.heal(v, "吸血")


## 带每秒上限的回技力：oid 为空时全队，否则只给该干员；上限按「藏品:干员」分别计
func _budget_sp(rid: String, oid: String, pct: float, cap: float) -> void:
	var key := rid + ":" + oid
	var used: float = sp_budget.get(key, 0.0)
	if used >= cap:
		return
	var add := minf(pct, cap - used)
	sp_budget[key] = used + add
	if oid == "":
		g.squad.gain_sp(add)
	else:
		var o = g.squad.get_op(oid)
		if o != null:
			o.gain_sp(add)


## ---------------------------------------------------------------- 改打法件（藏品精简 docs/203 §1.1）
## 规则名见 relic_effects.json（trim = play）。命中 / 击杀里登记的连带伤害一律排进 trim_q 下一帧结算（同岁怒，避免在伤害结算里递归）；
## 连带伤害用「真实」描述符（origin relic、带 trim 标签），不再触发本节的任何效果，也不算吸血

var trim_q: Array = []        # [kind, ...]：splash / thrust / burst / pass / freeze / chain / kb
var crowd_cache := {}         # 近战聚怪（81）：干员 id -> [时刻, 身边敌人数]
var thrust_n := {}            # 突刺（55）：干员 id -> 近战命中计数
var dash_dodge_until := -1.0  # 舞者手链（75）：冲刺后闪避加成到这个时刻


func _trim_op(h: Dictionary):
	if h.get("origin", "") == "relic" or (h.get("tags", []) as Array).has("trim") or not h.has("op") or g.squad == null:
		return null
	return g.squad.get_op(str(h.op))


func _is_weak_hit(e: Dictionary, h: Dictionary) -> bool:
	var kind: String = str(h.get("kind", ""))
	if kind == "真实":
		return false
	var wk: String = str(e.get("weak", ""))
	return wk == kind or (wk == "双") or int(rules.get("all_weak", 0)) > 0


func _ctrl_on(e: Dictionary) -> bool:
	return float(e.get("stun", 0.0)) > 0.0 or float(e.get("slow", 0.0)) > 0.0


## 伤害倍率部分（hit_mult 里调用；h 是出手干员的命中）
func _trim_mult(h: Dictionary, e: Dictionary) -> float:
	var m := 1.0
	if float(e.get("expose_t", 0.0)) > g.t:
		m *= 1.0 + float(_rule_args("weak_expose").get("mult", 0.2))   # 残破合影：破绽
	if int(rules.get("ctrl_amp", 0)) > 0 and _ctrl_on(e):
		m *= 1.0 + float(_rule_args("ctrl_amp").get("mult", 0.2))   # 凯旋号角
	if g.foe != null:
		m *= g.foe.hit_mult(e)   # 主题藏品（萨米猎人的洞察，docs/414）；水月 g.foe 为 null
	var o = _trim_op(h)
	if o == null:
		return m
	var rg: String = str(h.get("range", ""))
	if rg == "近战" and int(rules.get("melee_crowd", 0)) > 0 and o.in_lane("melee"):
		var a: Dictionary = _rule_args("melee_crowd")
		m *= 1.0 + minf(float(a.get("cap", 0.3)), float(a.get("per", 0.03)) * float(_crowd(o, float(a.get("r", 140.0)))))
	elif rg == "远程" and int(rules.get("multi_far", 0)) > 0 and o.in_lane("multi") and o.pos != Vector2.INF:
		var a2: Dictionary = _rule_args("multi_far")
		m *= 1.0 + float(a2.get("max", 0.3)) * clampf(o.pos.distance_to(e.pos) / float(a2.get("at", 300.0)), 0.0, 1.0)
	if int(rules.get("weak_crit", 0)) > 0 and o.in_lane("weak") and _is_weak_hit(e, h):
		var a3: Dictionary = _rule_args("weak_crit")
		if g.rng.randf() < float(a3.get("chance", 0.25)):
			m *= 2.0
			if not e.get("boss", false) and o.pos != Vector2.INF:
				trim_q.append(["kb", e, (e.pos - o.pos).normalized() * float(a3.get("kb", 160.0))])
	return m


## 身边敌人数（每名干员 0.25 秒查一次）
func _crowd(o, r: float) -> int:
	var c: Array = crowd_cache.get(o.id, [-1.0, 0])
	if g.t - float(c[0]) >= 0.25:
		c = [g.t, g.enemies_sys.query(o.pos, r).size()]
		crowd_cache[o.id] = c
	return int(c[1])


## 命中后（on_hit 里调用；amount = 这次实际伤害）
func _trim_on_hit(e: Dictionary, h: Dictionary, amount: float) -> void:
	var o = _trim_op(h)
	if o == null or amount <= 0.0:
		return
	var rg: String = str(h.get("range", ""))
	if rg == "近战" and o.in_lane("melee"):
		if int(rules.get("melee_sweep", 0)) > 0:
			var a: Dictionary = _rule_args("melee_sweep")
			if g.rng.randf() < float(a.get("chance", 0.15)):
				trim_q.append(["splash", e, e.pos, float(a.get("r", 110.0)), amount * float(a.get("mult", 0.5)), -1])
		if int(rules.get("melee_thrust", 0)) > 0:
			var a2: Dictionary = _rule_args("melee_thrust")
			thrust_n[o.id] = int(thrust_n.get(o.id, 0)) + 1
			if int(thrust_n[o.id]) >= int(a2.get("every", 4)) and o.pos != Vector2.INF:
				thrust_n[o.id] = 0
				trim_q.append(["thrust", o.pos, (e.pos - o.pos).normalized(), float(a2.get("len", 220.0)), float(a2.get("w", 26.0)), amount * float(a2.get("mult", 1.0))])
	elif rg == "远程" and int(rules.get("multi_split", 0)) > 0 and o.in_lane("multi"):
		var a3: Dictionary = _rule_args("multi_split")
		trim_q.append(["splash", e, e.pos, float(a3.get("r", 140.0)), amount * float(a3.get("mult", 0.4)), int(a3.get("n", 2))])
	if int(rules.get("weak_expose", 0)) > 0 and o.in_lane("weak") and _is_weak_hit(e, h):
		e["expose_t"] = g.t + float(_rule_args("weak_expose").get("dur", 3.0))
	if int(rules.get("summon_echo", 0)) > 0 and o.in_lane("summon") and g.combat.is_followup(h):
		if g.rng.randf() < float(_rule_args("summon_echo").get("chance", 0.2)):
			trim_q.append(["splash", null, e.pos, 1.0, amount, 0, e])   # 再追击一次：只打这名敌人


## 击败后（on_kill 里调用；h = 击杀那一下的描述符，可能为空）
func _trim_on_kill(e: Dictionary, h: Dictionary) -> void:
	if e.get("boss", false):
		return
	if rule("ctrl_freeze") > 0 and _ctrl_on(e):
		var a: Dictionary = _rule_args("ctrl_freeze")
		trim_q.append(["freeze", e.pos, float(a.get("r", 120.0)), float(a.get("stun", 1.5))])
	if h.is_empty():
		return
	var o = _trim_op(h)
	if o == null:
		return
	if rule("summon_burst") > 0 and o.in_lane("summon") and g.combat.is_followup(h):
		var a2: Dictionary = _rule_args("summon_burst")
		trim_q.append(["splash", e, e.pos, float(a2.get("r", 90.0)), float(e.get("maxhp", 0.0)) * float(a2.get("pct", 0.3)), -1, null, "殉爆"])
	if rule("weak_pass") > 0 and o.in_lane("weak") and str(e.get("weak", "")) != "":
		trim_q.append(["pass", e.pos, str(e.weak), float(_rule_args("weak_pass").get("r", 160.0))])


## 高闪相机（98）：眩晕自然结束（enemies.gd 每帧扣眩晕时调用）
func stun_ended(e: Dictionary) -> void:
	if e.get("boss", false) or e.get("dead", false) or float(e.get("chain_t", 0.0)) > g.t:
		return
	var a: Dictionary = _rule_args("ctrl_chain")
	trim_q.append(["chain", e, float(a.get("r", 90.0)), float(a.get("stun", 0.5))])


## 安洁莉娜的创想（103）：击退附带眩晕（enemies.apply_kb 调用）
func kb_stun(e: Dictionary, v: Vector2) -> void:
	if e.get("boss", false) or e.get("dead", false):
		return
	var a: Dictionary = _rule_args("kb_stun")
	if v.length() >= float(a.get("min", 40.0)):
		g.enemies_sys.add_cc(e, float(a.get("stun", 0.4)))


## 舞者手链（75）：冲刺开始（game._try_dash 调用）
func on_dash(from: Vector2, dir: Vector2, dist: float) -> void:
	if rule("dash_dodge") <= 0:
		return
	var a: Dictionary = _rule_args("dash_dodge")
	dash_dodge_until = g.t + float(a.get("dur", 1.5))
	trim_q.append(["thrust", from, dir, dist, float(a.get("w", 40.0)), Meta.leader_atk(g) * float(a.get("mult", 1.0))])


## 闪避加成（combat.enemy_hit 的闪避率里加）
func dodge_extra() -> float:
	if g.t < dash_dodge_until:
		return float(_rule_args("dash_dodge").get("dodge", 0.4))
	return 0.0


## 嵌体甲片（200）：生成一层护盾（game.gd 护盾回复时调用）
func on_shield_gain() -> void:
	if rule("shield_pulse") <= 0:
		return
	var a: Dictionary = _rule_args("shield_pulse")
	var r: float = float(a.get("r", 120.0))
	_area("真实", g.ppos, r, Meta.leader_atk(g) * float(a.get("mult", 1.5)))
	_hit_ring({"pos": g.ppos, "r": r, "life": 0.35, "max": 0.35, "col": Color(0.55, 0.9, 1.0)})


func _tick_trim() -> void:
	if trim_q.is_empty():
		return
	var q: Array = trim_q
	trim_q = []
	var hd: Dictionary = g.combat.make_hit("真实", ["trim"])
	for x in q:
		match str(x[0]):
			"splash":
				var p: Vector2 = x[2]
				var r: float = x[3]
				var n: int = x[5]
				var cands: Array = []
				if n == 0:
					cands = [x[6]]
				else:
					for j in g.enemies_sys.query(p, r + 24.0):
						var e2: Dictionary = g.enemies[j]
						if e2.dead or e2.chest or (x[1] != null and is_same(e2, x[1])) or e2.pos.distance_to(p) >= r + e2.r:
							continue
						cands.append(e2)
					if n > 0 and cands.size() > n:
						cands.sort_custom(func(a, b): return a.pos.distance_squared_to(p) < b.pos.distance_squared_to(p))
						cands = cands.slice(0, n)
				for e2 in cands:
					if not e2.dead:
						g.combat.damage(e2, float(x[4]), hd)
						if n > 0:
							g.fx.append({"kind": "tracer", "a": p, "b": e2.pos, "life": 0.15, "max": 0.15, "col": Color(1.0, 0.85, 0.5), "wid": 4.0})
				if n < 0:
					_hit_ring({"pos": p, "r": r, "life": 0.25, "max": 0.25, "col": Color(1.0, 0.75, 0.45) if x.size() < 8 else Color(0.75, 1.0, 0.6)})
			"thrust":
				var a0: Vector2 = x[1]
				var dir: Vector2 = x[2]
				var ln: float = x[3]
				var w: float = x[4]
				var b0: Vector2 = a0 + dir * ln
				for j in g.enemies_sys.query((a0 + b0) * 0.5, ln * 0.5 + w + 24.0):
					var e3: Dictionary = g.enemies[j]
					if e3.dead or e3.chest:
						continue
					if Geometry2D.get_closest_point_to_segment(e3.pos, a0, b0).distance_to(e3.pos) < w + e3.r:
						g.combat.damage(e3, float(x[5]), hd)
				g.fx.append({"kind": "tracer", "a": a0, "b": b0, "life": 0.18, "max": 0.18, "col": Color(1.0, 0.9, 0.6), "wid": w * 0.5})
			"freeze", "chain":
				var c: Vector2 = x[1] if str(x[0]) == "freeze" else (x[1] as Dictionary).pos
				var rr: float = x[2]
				for j in g.enemies_sys.query(c, rr + 24.0):
					var e4: Dictionary = g.enemies[j]
					if e4.dead or e4.chest or e4.boss or e4.pos.distance_to(c) >= rr + e4.r:
						continue
					if str(x[0]) == "chain":
						if is_same(e4, x[1]):
							continue
						e4["chain_t"] = g.t + float(x[3]) + 0.2   # 被波及的不再炸开
					g.enemies_sys.add_cc(e4, float(x[3]))
				_hit_ring({"pos": c, "r": rr, "life": 0.3, "max": 0.3, "col": Color(0.6, 0.85, 1.0)})
			"pass":
				var pp: Vector2 = x[1]
				var best = null
				var bd: float = float(x[3])
				for j in g.enemies_sys.query(pp, bd + 24.0):
					var e5: Dictionary = g.enemies[j]
					if e5.dead or e5.chest or e5.boss or str(e5.get("weak", "")) != "":
						continue
					var d: float = e5.pos.distance_to(pp)
					if d < bd:
						bd = d
						best = e5
				if best != null:
					best.weak = str(x[2])
					g.fx.append({"kind": "tracer", "a": pp, "b": best.pos, "life": 0.2, "max": 0.2, "col": Color(1.0, 0.5, 0.5), "wid": 4.0})
			"kb":
				var e6: Dictionary = x[1]
				if not e6.dead:
					g.enemies_sys.apply_kb(e6, x[2])

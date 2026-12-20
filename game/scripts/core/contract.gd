extends RefCounted
## 危机合约玩法（docs/425 §11 / §12）：本局选了哪些条目、开局怎么套、局终怎么记。界面在 screens/contract_screen.gd，条目表在 screens/contract_data.gd。
## 流程：标题「危机合约」→ 通道主页 → 条目板「开始行动」（arm）→ 选队长 → 直接出发（底板固定常规，不经难度页）
##   → 对局（run_setup 调 apply：常规修正表 × 条目倍率、balance 覆盖层；Meta.apply_run 跳过）→ 局终 finish 记结果
##   → 回标题（title._ready 调 take_result）自动打开结算两段。
## 「已出发」与「待结算」都写进存档（Cfg.contract_rec），手机网页局间整页重载（core/run_reload.gd）回来照样认：
##   局内「重开」仍按同一份合约开；回到标题页就收起（disarm），之后的「集结出发」是普通局。
## 批跑 / 云端定级：--contract=id:级,id:级（只在 debug 构建，走同一条 apply）。
## 用户 12-02 定：合约局一律不带局外成长（§12.1）。排行榜只交合约等级、只在通关时交（§11.7），开榜开关 contract/board_open 缺省关。

const CD = preload("res://scripts/screens/contract_data.gd")
const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")


static func cur_theme() -> String:
	return CD.theme_of(str(preload("res://scripts/core/theme_pack.gd").id()))


## 条目板「开始行动」：记下组合，下一局按合约开
static func arm(p: Dictionary) -> void:
	var rec := record()
	var pk := CD.clean(cur_theme(), p)
	rec["last"] = pk.duplicate()
	rec["armed"] = pk
	_save_record(rec)


static func armed() -> bool:
	if Cfg.dev_args().has("--balance"):
		return false   # 批跑只认 --contract=，不吃存档里已出发的合约
	return record().get("armed") is Dictionary


static func disarm() -> void:
	var rec := record()
	if rec.has("armed"):
		rec.erase("armed")
		_save_record(rec)


## 下一局（正在建的这一局）是合约局：条目板已出发，或命令行给了 --contract=
static func pending() -> bool:
	return armed() or _dev_pick() != null


## 本局条目：命令行优先，其次存档里已出发的那份
static func pick() -> Dictionary:
	var dp = _dev_pick()
	if dp != null:
		return CD.clean(cur_theme(), dp)
	var a = record().get("armed")
	return CD.clean(cur_theme(), a) if a is Dictionary else {}


## 命令行 --contract=id:级,...（批跑 / 截图）：返回 null = 没给
static func _dev_pick():
	for a in Cfg.dev_args():
		if a.begins_with("--contract="):
			var out := {}
			for part in a.substr(11).split(",", false):
				var kv := part.split(":")
				out[kv[0]] = int(kv[1]) if kv.size() > 1 else 1
			return out
	return null


## run_setup.apply_difficulty 末尾调：合约局把底板换成常规并套条目；非合约局只还原上一局的覆盖层
static func apply(g) -> void:
	if not pending():
		Bal.run_over({})
		g.contract_lv = -1
		return
	var th := cur_theme()
	var pk := pick()
	g.preset = 0   # 底板固定常规（§11.5），不吃标题页上次选的档
	g.tier = int(D.DIFF_PRESETS[0].tide)
	g.diff = g.tier
	g.dmod = D.dmod_for_preset(0)
	g.set_meta("contract_pick", pk)
	var over := {}
	var dm0: Dictionary = g.dmod.duplicate()
	# 12-17 合约局藏品掉落加底（用户：打到最终 Boss 才 14 件藏品；目标中位约 20）。物资匮乏照样把精英掉落压成 0
	over["relic/elite_drop_chance"] = CONTRACT_ELITE_DROP
	over["relic/elite_drop_from"] = CONTRACT_ELITE_DROP_FROM
	for e in CD.entries(th):
		var k := int(pk.get(e.id, 0))
		if k <= 0:
			continue
		var ef: Dictionary = e.eff[k - 1]
		for key in ef.get("dm", {}):
			g.dmod[key] = float(g.dmod.get(key, 1.0)) * float(ef.dm[key])
		for key in ef.get("ds", {}):
			g.dmod[key] = float(ef.ds[key])
		for path in ef.get("bm", {}):
			over[path] = float(over.get(path, Bal.base_v(path, 1.0))) * float(ef.bm[path])
		for path in ef.get("bs", {}):
			over[path] = float(ef.bs[path])
	_soften(g, dm0, over, CD.total(th, pk))
	for a in Cfg.dev_args():   # 仅调试：命令行 --bal=键=值 压过条目覆盖（录演示片缩短时限等）；对外包 dev_args 为空
		if a.begins_with("--bal=") and a.count("=") == 2 and over.has(a.substr(6).split("=")[0]):
			over[a.substr(6).split("=")[0]] = float(a.split("=")[2])
	Bal.run_over(over)
	g.contract_lv = CD.total(th, pk)
	if Cfg.dev_args().has("--balance"):   # 批跑日志：apply 在 game.mode 设好之前调，所以看命令行
		print("CONTRACT lv=%d pick=%s over=%s" % [g.contract_lv, JSON.stringify(pk), JSON.stringify(over)])


## 12-17 合约局精英掉藏品的概率与起始秒（常规局 0.2 / 120 秒）
const CONTRACT_ELITE_DROP := 0.55
const CONTRACT_ELITE_DROP_FROM := 60.0
## 叠加收敛（12-17 用户「至少保证组合起来能打得过」，docs/425 §14.18）：合约等级超过 SOFT_FROM 后，
## 数值类效果（下列键）偏离原值的部分乘 s = (SOFT_FROM ÷ 等级)^SOFT_POW。等级越高总难度仍单调上升，只是不再线性叠满。
## 行为类（禁卡、次数上限、猎手 / 狙击的人数与路数、结晶散逸等）不收敛
const SOFT_FROM := 25
const SOFT_POW := 0.9
const SOFT_DM := ["enemy_hp", "enemy_dmg", "boss_hp", "final_boss_hp", "max_hp", "lamp_hit", "oil_drop", "mire_dmg", "nerve_rate", "horde"]
const SOFT_BAL := {"enemy/hunt_hp_mult": 1.0, "enemy/hunt_dmg_mult": 1.0, "enemy/snipe_hp_frac": 0.12, "enemy/death_pool_dps": 1.0,
	"enemy/ctrl_dur_mult": 1.0, "protect/any_2s_cap": 0.7, "sustain/base_regen_mult": 1.0, "squad/regen_per_member": 1.0,
	"pickup/heal_kill_chance": 1.0, "crate/pack_pct": 1.0, "enemy/adv_frac": 0.0, "enemy/spd_gain": 1.05}
## 收敛的「原值」一般取 balance 原值；下列键原值不代表「没有这个效果」，直接给中性值。
## death_pool_dps 原值 0.5 是池子开着时的伤害，不选源石残留时根本没有池子，中性 = 0（复测发现按 0.5 收敛反而把池伤害调高）
const SOFT_NEUTRAL := {"enemy/death_pool_dps": 0.0}
## 刷出间隔类：间隔 ÷ s（等级越高间隔越长）。复测里叠高后 reaper（猎杀小队）接触伤害是主要死因
const SOFT_EVERY := ["enemy/hunt_every", "enemy/snipe_every"]


## 12-17 再压一轮（满选水月 0/56）：SOFT_HI 级以上再乘 (SOFT_HI ÷ 等级)^SOFT_HI_POW，只影响满选附近的最高段
const SOFT_HI := 45
const SOFT_HI_POW := 2.5


static func soft_scale(lv: int) -> float:
	if lv <= SOFT_FROM:
		return 1.0
	var s := pow(float(SOFT_FROM) / float(lv), SOFT_POW)
	if lv > SOFT_HI:
		s *= pow(float(SOFT_HI) / float(lv), SOFT_HI_POW)
	return s


static func _soften(g, dm0: Dictionary, over: Dictionary, lv: int) -> void:
	var s := soft_scale(lv)
	if s >= 1.0:
		return
	for k in SOFT_DM:
		if g.dmod.has(k):
			var b := float(dm0.get(k, 1.0))
			g.dmod[k] = b + (float(g.dmod[k]) - b) * s
	for path in SOFT_BAL:
		if over.has(path):
			var b: float = float(SOFT_NEUTRAL[path]) if SOFT_NEUTRAL.has(path) else Bal.base_v(path, float(SOFT_BAL[path]))
			over[path] = b + (float(over[path]) - b) * s
	for path in SOFT_EVERY:
		if over.has(path):
			over[path] = float(over[path]) / s


## 局终（run_end.settle）：结果写进存档给结算屏；通关才记纪录、交排行榜。演练 / 批跑 / 新手引导局不记纪录
static func finish(g, won: bool) -> void:
	if int(g.get("contract_lv")) < 0:
		return
	var lv: int = int(g.contract_lv)
	var pk: Dictionary = g.get_meta("contract_pick", {})
	var cid: String = str(Cfg.character_id)
	var rec := record()
	var prev: int = int(rec.get("top", 0))
	var prev_t: float = float(rec.get("top_t", -1.0))
	# 通关总用时（§14.2）：胜局 = 10:00 + 最终 Boss 击杀用时 = 击破那一帧的 g.t（victory_flow.begin 记的 clear_t）。
	# 不用局终时刻：胜利演出约 2.7 秒局内时间里 g.t 还在走，且任意键可跳过，同级排行会因为看不看演出差 2–3 分（docs/439 B1）
	var tt: float = float(g.get_meta("clear_t", g.t)) if won else float(g.t)
	var real: bool = g.mode == g.Mode.PLAY and g.demo_op == "" and not Cfg.practice_active
	if not real:
		return
	rec["pending"] = {"won": won, "lv": lv, "pick": pk.duplicate(), "cid": cid, "t": tt, "prev": prev, "prev_t": prev_t,
		"squad": g.squad.ids() if g.get("squad") != null else [], "hp": (float(g.hp) / maxf(1.0, float(g.max_hp))) if won else 0.0,
		"date": Time.get_datetime_string_from_system(false, true).substr(0, 16).replace("-", "/").replace("T", " "),
		"share": _dmg_share(g), "stat": _op_stat(g)}
	if won:
		var rs := my_runs(rec)
		# 只记本主题最高一局（等级优先、同级比用时，§14.2）；每名队长的纪录徽记 12-08 用户删，荣誉只留排行榜
		if better(lv, tt, prev, prev_t):
			rec["top"] = lv
			rec["top_t"] = tt
			rec["top_cid"] = cid
			rec["top_date"] = str(rec.pending.date).substr(5, 5).replace("/", "-")
		# 本主题前 RUNS_KEEP 局（12-15 用户：非 Toy 版主页排行改「我的纪录」）；旧存档没有 runs 时拿 top 补一条（rs 在改 top 之前取）
		rs.append({"lv": lv, "t": tt, "cid": cid, "date": str(rec.pending.date).substr(5, 5).replace("/", "-")})
		rec["runs"] = _sort_runs(rs).slice(0, RUNS_KEEP)
		# 按条目记最高通关级（§11.4，用户 12-06 定：带某条 Ⅱ 级通关一次，这一条的 Ⅲ 级就开）
		var tb: Dictionary = _tier_rec(rec)
		for eid in pk:
			tb[str(eid)] = maxi(int(tb.get(str(eid), 0)), int(pk[eid]))
		rec["tier"] = tb
	_save_record(rec)
	if won and lv > 0:
		submit_score(score_of(lv, tt))


## 本主题通关局（12-15「我的纪录」）：[{lv, t（旧纪录 −1）, cid, date}]，按 score_of 从高到低。旧存档只有 top 一局时由它补一条
const RUNS_KEEP := 10

static func my_runs(rec := {}) -> Array:
	if rec.is_empty():
		rec = record()
	var out: Array = []
	var rs = rec.get("runs", null)
	if rs is Array:
		for r in rs:
			if r is Dictionary and int(r.get("lv", 0)) > 0:
				out.append({"lv": int(r.lv), "t": float(r.get("t", -1.0)), "cid": str(r.get("cid", "")), "date": str(r.get("date", ""))})
	elif int(rec.get("top", 0)) > 0:
		out.append({"lv": int(rec.top), "t": float(rec.get("top_t", -1.0)), "cid": str(rec.get("top_cid", "")), "date": str(rec.get("top_date", ""))})
	return _sort_runs(out)


static func _sort_runs(rs: Array) -> Array:
	rs.sort_custom(func(a, b): return _run_score(a) > _run_score(b))
	return rs


## 旧纪录没有用时（t < 0）：同级排在有用时的后面
static func _run_score(r: Dictionary) -> int:
	return score_of(int(r.lv), float(r.t)) if float(r.t) >= 0.0 else int(r.lv) * 10000


## 新纪录判定（§14.2）：等级更高，或等级相同且用时更短。旧纪录没有用时（t < 0）时同级算不上更好（不覆盖、不报新纪录）
static func better(lv: int, t: float, plv: int, pt: float) -> bool:
	if lv != plv:
		return lv > plv
	return pt >= 0.0 and t >= 0.0 and t < pt


## 交 Toy 的整数分（§14.2）：Toy submitScore 只收一个整数，编码 = 等级 × 10000 + (9999 − min(⌈通关总用时秒⌉, 9999))。
## 等级占万位以上，所以等级高的恒在前；同级时用时越短，低四位越大、分越高。例：31 级 10:48（648 秒）→ 310000 + 9351 = 319351。
## 只交胜局（finish 里 won 才交）。解码见 score_lv / score_t
static func score_of(lv: int, t: float) -> int:
	return lv * 10000 + (9999 - mini(int(ceil(maxf(t, 0.0))), 9999))


static func score_lv(s: int) -> int:
	return s / 10000


static func score_t(s: int) -> int:
	return 9999 - s % 10000


## 结算页每人下面的伤害占比（作战记录同一份计数 telemetry.op_out；藏品 / 支援等无主伤害计入总数不归人）：干员 id → 整数百分比
static func _dmg_share(g) -> Dictionary:
	var tm = g.get("telemetry")
	if tm == null:
		return {}
	var per := {}
	var total := 0.0
	for op in tm.op_out:
		var s := 0.0
		for src in tm.op_out[op]:
			s += float(tm.op_out[op][src])
		total += s
		per[str(op)] = s
	var out := {}
	if total <= 0.0:
		return out
	for op in per:
		if op != "_other":
			out[op] = int(round(per[op] / total * 100.0))
	return out


## 结算页称号用的每人数据（12-04 r4 / r5）：只取作战记录里按干员记了的——参与击杀 op_kills、技能发动 op_casts、
## 治疗 heal_log（按来源名记，用入队记录的名字对回干员 id）、最高单次伤害 best_hit.op、击倒 Boss op_boss_kill、终结技击杀 op_ult_kills。
## 队员承伤不按人记来源，不做
static func _op_stat(g) -> Dictionary:
	var tm = g.get("telemetry")
	if tm == null:
		return {}
	var out := {}
	for op in tm.op_kills:
		if str(op) != "_other":
			out[str(op)] = {"kills": int(tm.op_kills[op])}
	for op in tm.op_casts:
		if str(op) != "_other":
			var d: Dictionary = out.get(str(op), {})
			d["casts"] = int(tm.op_casts[op])
			out[str(op)] = d
	var hl: Dictionary = g.get("heal_log") if g.get("heal_log") is Dictionary else {}
	for j in tm.joins:
		var v := float(hl.get(str(j.name), 0.0))
		if v >= 1.0:
			var d: Dictionary = out.get(str(j.id), {})
			d["heal"] = int(round(v))
			out[str(j.id)] = d
	for pair in [["boss", tm.op_boss_kill], ["ult", tm.op_ult_kills]]:
		for op in pair[1]:
			if str(op) != "_other" and int(pair[1][op]) > 0:
				var d: Dictionary = out.get(str(op), {})
				d[pair[0]] = int(pair[1][op])
				out[str(op)] = d
	var bo := str(tm.best_hit.get("op", ""))
	if bo != "" and bo != "_other":
		var d: Dictionary = out.get(bo, {})
		d["best"] = int(round(float(tm.best_hit.get("v", 0.0))))
		out[bo] = d
	return out


## 标题页 _ready：取走待结算的结果（没有返回空字典），同时收起合约
static func take_result() -> Dictionary:
	var rec := record()
	var r = rec.get("pending")
	if not (r is Dictionary) and not rec.has("armed"):
		return {}
	rec.erase("pending")
	rec.erase("armed")
	_save_record(rec)
	return r if r is Dictionary else {}


## 本主题纪录：{"top": 最高, "top_t": 最高那局的通关总用时（秒，§14.2；旧纪录没有）, "top_cid" / "top_date": 那局的队长与日期,
## "runs": 本主题前 RUNS_KEEP 局通关（my_runs），"tier": {条目: 最高通关级}, "last": 上次组合, "armed": 已出发的组合, "pending": 待结算}
static func record() -> Dictionary:
	var all = Cfg.contract_rec
	if not (all is Dictionary):
		return {}
	var r = all.get(cur_theme(), {})
	return _migrate((r as Dictionary).duplicate(true)) if r is Dictionary else {}


## 旧存档的「各队长最佳」（best，12-08 删记录徽记后不再写）：并进 tier 和 top_cid / top_date 后丢掉，下次存盘即消失
static func _migrate(rec: Dictionary) -> Dictionary:
	if not (rec.get("best") is Dictionary):
		rec.erase("best")
		return rec
	var best: Dictionary = rec.best
	var tb: Dictionary = (rec.get("tier", {}) as Dictionary).duplicate() if rec.get("tier") is Dictionary else {}
	var o := {}
	var ocid := ""
	for cid in best:
		if not (best[cid] is Dictionary):
			continue
		var pk = (best[cid] as Dictionary).get("pick", {})
		if pk is Dictionary:
			for eid in pk:
				tb[str(eid)] = maxi(int(tb.get(str(eid), 0)), int(pk[eid]))
		if better(int(best[cid].get("lv", 0)), float(best[cid].get("t", -1.0)), int(o.get("lv", -1)), float(o.get("t", -1.0))):
			o = best[cid]
			ocid = str(cid)
	rec["tier"] = tb
	if ocid != "" and not rec.has("top_cid"):
		rec["top_cid"] = ocid
		rec["top_date"] = str(o.get("date", ""))
	rec.erase("best")
	return rec


static func _save_record(rec: Dictionary) -> void:
	var all: Dictionary = Cfg.contract_rec if Cfg.contract_rec is Dictionary else {}
	all[cur_theme()] = rec
	Cfg.contract_rec = all
	Cfg.save()


## 通道开放：本主题通关常规一次（§11.4）
static func channel_open() -> bool:
	return int((Cfg.diff_best.get("0", {}) as Dictionary).get("wins", 0)) > 0 or Cfg.dev_args().has("--ccopen") or Cfg.preview_unlock()


## 各条目最高通关级：{条目 id: 级}（旧存档的各队长最佳在 record() 里已并进来）
static func _tier_rec(rec: Dictionary) -> Dictionary:
	return (rec.get("tier", {}) as Dictionary).duplicate() if rec.get("tier") is Dictionary else {}


static func tier_best(eid: String) -> int:
	return int(_tier_rec(record()).get(eid, 0))


## 条目某一级是否开放（§11.4，用户 12-06 定，原作做法）：逐条解锁，带这一条的上一级通关一次就开；
## 原「合约等级 ≥ 18 通关或通关深潮、全局一起开」作废
static func tier_open(eid: String, tier: int) -> bool:
	return tier_best(eid) >= tier - 1 or Cfg.dev_args().has("--ccopen") or Cfg.preview_unlock()


## 排行榜（§11.7）：只交合约等级。开榜前（contract/board_open = 0）不交；只有 B站 Toy 网页版有 window.toy
static func board_open() -> bool:
	return Bal.v("contract/board_open", 0.0) > 0.0


static func submit_score(score: int) -> void:
	if not board_open() or not OS.has_feature("web") or Cfg.unlock_all:
		return   # 全部解锁的包（对内 / 预览解锁包）不交分，免得测试成绩进真榜
	JavaScriptBridge.eval(_submit_js(score), true)


## 交分的 JS（单列出来给 contract_test 查）：SDK 的 isSupport 返回 Promise<boolean>（.claude/skills/bilibili-toy-sdk），
## 要等它解出 true 再交；原写法 `isSupport(...) && submitScore` 拿 Promise 当真值，判断形同虚设（docs/439 B2）。失败一律吞掉，不进日志
static func _submit_js(score: int) -> String:
	return ("try{if(window.toy&&toy.isSupport){Promise.resolve(toy.isSupport('submitScore')).then(function(ok){"
		+ "if(ok){return toy.submitScore({board:1,score:%d}).then(function(){window.__akRank=null;});}}).catch(function(){});}}catch(e){}") % score


## 开榜初期垫底成绩（用户 12-12：榜上没几个人很尴尬，放 10 个左右，界面只显示前五，不对玩家标出）。
## [昵称, 合约等级, 通关总用时秒]；和真实榜单按同一套分数（score_of）一起排，同分真人在前，真人多了自然挤掉。
const BOARD_SEED := [
	["夜班理智不够用", 24, 671], ["企鹅物流常客", 22, 655], ["龙门外环跑腿", 20, 692], ["源石虫饲养员", 19, 640],
	["咸鱼刀客塔", 17, 703], ["罗德岛食堂打饭", 15, 668], ["深海潜水爱好者", 13, 684], ["切城晚报订户", 12, 712],
	["整合运动退休", 10, 697], ["今天也想抽到", 8, 725]]

static var _board_real: Array = []    # [[昵称, 分数], ...]（Toy getRankList 解出来的）
static var _board_state := 0          # 0 未拉 / 1 拉取中 / 2 已有
static var _live := -1                # board_live 缓存（-1 未判）


## 榜单是否走真数据：开榜 + 网页 + 有 window.toy（B站 Toy）。itch 网页 / 桌面没有 Toy 排行，仍显示示例
static func board_live() -> bool:
	if not board_open() or not OS.has_feature("web"):
		return false
	if _live < 0:
		_live = 1 if bool(JavaScriptBridge.eval("!!(window.toy&&toy.getRankList)", true)) else 0
	return _live == 1


## 主页排行：真榜（拉到多少算多少）+ 垫底成绩合排，取前 n 行 [昵称, 等级, 用时秒]。首次调用发起拉取，之后每帧调用只是读结果
static func board_rows(n: int) -> Array:
	_board_poll()
	var all: Array = []
	for r in _board_real:
		all.append([str(r[0]), int(r[1]), 1])
	for s in BOARD_SEED:
		all.append([str(s[0]), score_of(int(s[1]), float(s[2])), 0])
	all.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[2] > b[2]))
	var out: Array = []
	for r in all.slice(0, n):
		out.append([r[0], score_lv(int(r[1])), score_t(int(r[1]))])
	return out


static func _board_poll() -> void:
	if not OS.has_feature("web"):
		return
	if _board_state == 2 and JavaScriptBridge.eval("window.__akRank===null", true):
		_board_state = 0   # 刚交过分：重拉一次，让自己上榜
	if _board_state == 0:
		_board_state = 1
		JavaScriptBridge.eval("try{window.__akRank=undefined;toy.getRankList({board:1,period:'all',limit:50}).then(function(l){"
			+ "window.__akRank=JSON.stringify((l||[]).map(function(x){return [String(x.nickname||''),x.score|0];}));})"
			+ ".catch(function(){window.__akRank='[]';});}catch(e){window.__akRank='[]';}", true)
	elif _board_state == 1:
		var s = JavaScriptBridge.eval("typeof window.__akRank==='string'?window.__akRank:''", true)
		if s is String and s != "":
			var v = JSON.parse_string(s)
			_board_real = v if v is Array else []
			_board_state = 2

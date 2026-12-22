## 干员积木 · ob_hw（docs/101 §7.3 B6 ①，10-15：由 op_blocks.gd 按段拆出，内容与注释照搬；继承链与门面见 op_blocks.gd）
extends "res://scripts/characters/blocks/ob_elite.gd"


# ================================================================ 手写迁移段（精英化第 2 批：逻各斯 / 艾雅法拉 / 斯卡蒂 / 乌尔比安，docs/91 §19 批 2；docs/61 §17）
# 只往后加。四名手写干员迁到积木时缺的积木 / 参数都在这里；手写参照在 tests/data_ops/<id>_legacy.gd（check.py blocks_eq 同 seed 逐行对照）。
# 运行时状态在干员的 hw 字典（data_operator.gd var hw）：没用到本段的数据干员 hw 为空，本段的分支一个都不走（同 seed 逐行不变）。
# 确定性：玩法随机只在手写版也取 g.rng 的地方取（同样的次数、同样的顺序）；画面一律 g.vrng。
#
# 基础（任何数据干员都能用）：
#  blocks.follow {leash, gap}     近战前压：队友时站到队长 leash 内最近敌人的身前 gap 处（character.melee_spot）
#  blocks.hit_fx [fx…]            本干员每打中一名敌人（melee_hit / area_hit）在它身上播的画面
#  attack.first / idle            首击冷却 / 没目标时的重试间隔（缺省 0.5 / 0.2）
#  attack.anim / turn             普攻播的帧条（sprites 键）/ false = 起手不转身（swap_attack 换上的形状也能写）
#  attack.combo [{cond, delay, do}]  连斩：普攻出手后第 1 段 cond 成立就 delay 秒后执行它的 do，执行完再看下一段；最后一段执行完（或第 1 段不成立）触发 trig.on_combo_end
#  trig.on_combo_end              一轮连斩收尾（basis attack = 这一轮普攻的伤害）
#  形状参数 basis                 attack（本轮普攻这一下的伤害）/ prev（上一个伤害形状这一下的伤害）/ hit（触发事件的伤害：弹体命中、爆炸）× mult
#  shape.cone 参数                origin_off [x, y]（判定原点偏移）、aim_pad（找目标的半径 = r + aim_pad，缺省 30）、face（true / 条件串：朝目标转身）、
#                                 dir: back（本次普攻的反方向）、half（半角弧度）、ring: false
#  shape.circle / cone 参数       r_mult（半径 × op_range × r_mult）
#  trig.tick 参数 countdown       倒计时：生效当帧起算 every 秒，到点执行并重置为 every（手写干员的计时写法）
#  verb.buff_self 局部 mult + power   局部倍率也吃技能强度（例：潮汐期间普攻 ×1.5 × 技能强度）
#  技能积木 aim: nearest + aim_r   起手朝 aim_r（世界像素）内最近的敌人
#  fx 程序条目 blade / aura_ring / outline（见 hw_fx_spawn / hw_draw_rings / hw_draw_outline）
# 斯卡蒂：shape.wave（推进的浪墙）

const HW_TAGS := ["shape.wave", "trig.on_combo_end"]

const HW_FX_KINDS := ["blade", "aura_ring", "outline", "slam", "whirl"]

const HW_FX_COMMON := ["cond", "if_tex", "at", "off", "fade", "_doc"]

const HW_WAVE_MAX := 2           # 同时推进的浪墙上限（手写 skadi WAVE_MAX）


## 本段状态（data_operator.hw）；on = 本干员用到了本段
static func hw_st(o) -> Dictionary:
	if o.hw.is_empty():
		o.hw.merge({"on": true, "atk_dmg": 0.0, "atk_ang": 0.0, "atk_c": Vector2.INF, "prev_dmg": 0.0, "prev_ang": 0.0, "prev_r": 0.0, "prev_c": Vector2.INF,
			"hit_dmg": 0.0, "cc": {}, "waves": []})
	return o.hw


static func hw_on(o) -> bool:
	var h = o.get("hw")
	return h is Dictionary and not h.is_empty()


## data_operator._init：本干员 JSON 用到本段的积木 / 参数时打开 hw
static func hw_init(o) -> void:
	if not _hw_uses(o.B):
		return
	hw_st(o)
	var tags := {}
	_hw_tags(o.B, tags)
	for t in tags:   # 各段的状态一开始就建好（免得「第一次用到才建」时，之前的询问读不到）
		if t in HW2_TAGS:
			_hw2(o)
		elif t in HW3_TAGS:
			_S(&"seg_logos")._hw3(o)
		elif t in HW4_TAGS:
			_S(&"seg_ulpianus")._hw4(o)
		elif t in HW5_TAGS:
			_hw5(o)
	h3_init(o, tags)   # 手写迁移段第 3 批
	h4_init(o, tags)   # 手写迁移段第 4 批
	if o.B.get("attack", {}).has("lob"):
		_hw5(o)


static func _hw_tags(n, out: Dictionary) -> void:
	if n is Dictionary:
		if n.has("_tag"):
			out[str(n._tag)] = true
		for k in n:
			_hw_tags(n[k], out)
	elif n is Array:
		for x in n:
			_hw_tags(x, out)


static func _hw_uses(n) -> bool:
	if n is Dictionary:
		for k in n:
			if k in ["follow", "basis", "combo", "countdown", "origin_off", "aim_pad", "hit_fx", "cast", "pulses"]:
				return true
			if k == "_tag" and (str(n[k]) in HW_TAGS or str(n[k]) in HW2_TAGS or str(n[k]) in HW3_TAGS or str(n[k]) in HW4_TAGS or str(n[k]) in HW5_TAGS or str(n[k]) in H3_TAGS or str(n[k]) in H4_TAGS):
				return true
			if _hw_uses(n[k]):
				return true
	elif n is Array:
		for x in n:
			if _hw_uses(x):
				return true
	return false


## basis 的值：attack = 本轮普攻这一下的伤害；prev = 上一个伤害形状；hit = 触发事件的伤害
static func hw_basis(o, k: String) -> float:
	if not hw_on(o):
		return 0.0
	match k:
		"attack":
			return float(o.hw.atk_dmg)
		"prev":
			return float(o.hw.prev_dmg)
		"hit":
			return float(o.hw.hit_dmg)
		"atk":   # 逻各斯段：攻击值（base × 加成 × attack.atk_mults）
			return hw_atk(o)
	return 0.0


## 伤害形状执行后记一笔（data_operator.atk_live = 普攻出手的那一下时同时记成 attack）
static func hw_record(o, dmg: float, ang: float, r: float, c: Vector2) -> void:
	if not hw_on(o):
		return
	var h: Dictionary = o.hw
	h.prev_dmg = dmg
	h.prev_ang = ang
	h.prev_r = r
	h.prev_c = c
	if o.get("atk_live") == true:
		h.atk_dmg = dmg
		h.atk_ang = ang
		h.atk_c = c


## 延迟执行（every_n delay / 连斩）要带着的 basis 快照
static func hw_snap(o) -> Dictionary:
	if not hw_on(o):
		return {}
	var h: Dictionary = o.hw
	return {"atk_dmg": h.atk_dmg, "atk_ang": h.atk_ang, "atk_c": h.atk_c, "prev_dmg": h.prev_dmg, "prev_ang": h.prev_ang, "prev_r": h.prev_r, "prev_c": h.prev_c, "hit_dmg": h.hit_dmg}


## 换上快照（返回原值，执行完 hw_pop 还原）
static func hw_push(o, snap: Dictionary) -> Dictionary:
	if snap.is_empty() or not hw_on(o):
		return {}
	var keep := hw_snap(o)
	o.hw.merge(snap, true)
	return keep


static func hw_pop(o, keep: Dictionary) -> void:
	if not keep.is_empty():
		o.hw.merge(keep, true)


static func hw_off(b: Dictionary) -> Vector2:
	var v = b.get("origin_off", null)
	return Vector2(float(v[0]), float(v[1])) if v is Array and v.size() == 2 else Vector2.ZERO


## face：布尔，或条件串（缓存解析结果）
static func hw_face_ok(o, v) -> bool:
	if v is bool:
		return v
	if v is Dictionary:
		return cond_true(o, v)
	if not (v is String):
		return false
	var cc: Dictionary = hw_st(o).cc
	if not cc.has(v):
		cc[v] = parse_cond(v, o.def.get("base", {}))
	return cond_true(o, cc[v])


# ---------------------------------------------------------------- 连斩（attack.combo / trig.on_combo_end）

## 普攻出手后（data_operator._release 末尾）：第 1 段成立就排进延迟队列，否则这一击就是收尾
static func hw_combo_start(o) -> void:
	var a: Dictionary = o.B.get("attack", {})
	if not a.has("combo"):
		return
	_hw_combo_from(o, a.combo, 0)


static func _hw_combo_from(o, cb: Array, k: int) -> void:
	if k < cb.size() and cond_true(o, cb[k].get("cond", _ED)):
		o.pending.append({"t": float(cb[k].get("delay", 0.12)), "do": cb[k].get("do", []), "combo": k, "bs": hw_snap(o)})
	else:
		hw_combo_end(o)


## 第 k 段执行完（data_operator._tick_pending）：下一段 / 收尾
static func hw_combo_next(o, k: int) -> void:
	_hw_combo_from(o, o.B.get("attack", _ED).get("combo", []), k + 1)


static func hw_combo_end(o) -> void:
	for t in o._trigs():
		if str(t.get("_tag", "")) == "trig.on_combo_end" and cond_true(o, t.get("cond", _ED)):
			o._exec_list(t.get("do", []))


# ---------------------------------------------------------------- 每帧（data_operator.update：技能计时之后、延迟队列之前）

## 返回 true = 本帧不再起手（手写干员的「这件事没做完就 return」）
static func hw_tick(o, dt: float) -> bool:
	if not hw_on(o):
		return false
	var h: Dictionary = o.hw
	var b3 := false
	if h3_on(o):   # 手写迁移段第 3 批（各人手写 update 的先后；true = 本帧不起手：替身在场 / 倒下中）
		b3 = h3_tick(o, dt)
	if h4_on(o):   # 手写迁移段第 4 批（true = 本帧不起手：跃空锤在空中）
		b3 = h4_tick(o, dt) or b3
	if h.has("anchor"):   # 乌尔比安段：计时 → 锚 → 掀飞（手写 update 开头的先后）
		_S(&"seg_ulpianus")._hw4_tick(o, dt)
	if not h.waves.is_empty():
		_S(&"seg_skadi")._hw_waves(o, dt)
	if h.has("bolts"):   # 逻各斯段：锁定 → 咒域（手写 update 的先后：锁定、咒域、地面咒文、咒文弹）
		if not h.lock.is_empty():
			_S(&"seg_logos")._hw3_lock(o, dt)
		if not h.fan.is_empty():
			_S(&"seg_logos")._hw3_fan(o, dt)
	var busy := false
	if h.has("shells"):   # 艾雅法拉段：地面 / 点燃 / 抛射 / 后续弹 / 喷发；喷发序列期间不起手
		busy = _hw2_tick(o, dt)
	if h.has("bolts"):
		_S(&"seg_logos")._hw3_bolts(o, dt)
	if h.has("links"):   # 精英化第 2 批段：咒文链、低弧抛射、掷锚
		_hw5_tick(o, dt)
	return busy or b3


## 延迟队列之后、起手之前再问一次：这件事没做完就不起手（锚在外面）
static func hw_busy(o) -> bool:
	return hw4_busy(o)


## 技能上层（data_operator._draw_skill_over）
static func hw_draw_over(o) -> void:
	if hw_on(o) and not o.hw.waves.is_empty():   # docs/415：同 hw_draw_waves 开头的返回条件
		_S(&"seg_skadi").hw_draw_waves(o, true)
	if o.hw.has("shells") and (not o.hw.erupts.is_empty() or not o.hw.lobs.is_empty() or _segs.has(&"seg_eyjafjalla")):   # 喷发 / 抛射 / 火弹只由艾雅法拉段产生
		_S(&"seg_eyjafjalla").hw_draw_shells(o)
	if o.hw.has("links"):   # 精英化第 2 批段
		_S(&"seg_eyjafjalla").hw_draw_lobs(o)
		hw_draw_links(o)
		hw_draw_runes(o)
		_S(&"seg_ulpianus").hw_draw_hooks(o)
	if o.hw.has("anchor"):
		_S(&"seg_ulpianus").hw_draw_tether(o)
		_S(&"seg_ulpianus").hw_draw_mute(o)
	if o.hw.has("bolts"):
		_S(&"seg_logos").hw_draw_logos_over(o)
	h3_draw_over(o)   # 手写迁移段第 3 批
	if h4_on(o):
		h4_draw_over(o)   # 手写迁移段第 4 批


## 区域层（data_operator.draw_auras）
static func hw_draw_auras(o) -> void:
	h3_draw_auras(o)   # 手写迁移段第 3 批
	if h4_on(o):
		h4_draw_auras(o)   # 手写迁移段第 4 批
	if o.hw.has("shells") and (not o.hw.pulse.is_empty() or _segs.has(&"seg_eyjafjalla")):   # docs/415：pulse 只由艾雅法拉段设置；段没读过就永远不亮（只画）
		_S(&"seg_eyjafjalla").hw_draw_pulse_ring(o)
	hw_draw_look(o, "auras")
	if o.hw.has("fan"):
		_S(&"seg_logos").hw_draw_fan(o)


## 地面层（data_operator.draw_entities_floor）
static func hw_draw_floor(o) -> void:
	h3_draw_floor(o)   # 手写迁移段第 3 批
	if h4_on(o):
		h4_draw_floor(o)   # 手写迁移段第 4 批
	if o.hw.has("links"):
		hw_draw_melt(o)
	if o.hw.has("glc"):
		_S(&"seg_gladiia").gl_draw_floor(o)   # docs/202 歌蕾蒂娅：沉底的锁链
	if hw_on(o) and not o.hw.waves.is_empty():
		_S(&"seg_skadi").hw_draw_waves(o)
	if o.hw.has("pools") and not o.hw.pools.is_empty():   # docs/415：两个函数都只是遍历 pools 画图，空就什么都不画
		_S(&"seg_eyjafjalla").hw_draw_pools(o)
		_S(&"seg_logos").hw_draw_rune_floor(o)


## 本体前后（data_operator.draw_body）
static func hw_draw_body(o, front: bool) -> void:
	if not front:
		hw_draw_look(o, "body")
		if o.hw.has("wd") and h4_on(o):
			_S(&"seg_wisadel").h4wd_draw_back(o)   # 维什戴尔：魂灵之影在本体身后
	if o.hw.has("fan"):
		_S(&"seg_logos").hw_draw_fan_body(o, front)


# ---------------------------------------------------------------- 瞬时（data_operator._exec_list 缺省分支）

static func hw_exec(o, b: Dictionary, at: Vector2) -> void:
	match str(b.get("_tag", "")):
		"shape.wave":
			_S(&"seg_skadi").hw_wave_start(o, b)
		"shape.shell":
			_S(&"seg_eyjafjalla").hw_shell_fire(o, b, false)
		"verb.lob":
			_S(&"seg_eyjafjalla").hw_lob(o, b, at)
		"verb.affect":
			hw_affect(o, b, at)
		"shape.pool":
			_S(&"seg_eyjafjalla").hw_pool(o, b, at)
		"shape.bolt":
			_S(&"seg_logos").hw_bolt_fire(o, b, false)
		"shape.hit":
			_S(&"seg_logos").hw_shape_hit(o, b)
		"verb.execute":
			_S(&"seg_logos").hw_execute(o, b)
		"verb.lock":
			_S(&"seg_logos").hw_lock_start(o, b)
		"verb.fan":
			_S(&"seg_logos").hw_fan_start(o, b)
		"verb.tether":
			_S(&"seg_ulpianus").hw_tether_start(o, b)
		"verb.stack":
			_S(&"seg_ulpianus").hw_stack(o, b)
		"verb.arm":
			_S(&"seg_ulpianus").hw_arm(o, b)
		"verb.timer":
			_S(&"seg_ulpianus").hw_timer(o, b)
		"verb.link":
			_S(&"seg_logos").hw_link(o, b)
		"shape.hookshot":
			_S(&"seg_ulpianus").hw_hook_start(o, b)
		_:
			h3_exec(o, b, at)   # 手写迁移段第 3 批
			if h4_on(o):
				h4_exec(o, b, at)   # 手写迁移段第 4 批


# ================================================================ 精英化第 2 批（docs/91 §19 批 2：逻各斯 / 艾雅法拉 / 斯卡蒂 / 乌尔比安的精一 / 精二形态，docs/61 §18，10-14）
# 只往后加，建在手写迁移段上（hw 状态）。新积木：
#  verb.requiem_stack  常驻：本干员挂的「安魂」可叠层——再挂一次 +1 层（至多 max），每层受到的法术伤害 + per（combat.gd 读 e.requiem_k；不叠层时照旧 +15%）；
#                      look：按层数分档的头顶符文帧条（[1 层, 2 层, 3 层]）。逻各斯精一「剜魂」
#  verb.link           瞬时（命中 then）：从命中的敌人向 r 内最近 n 名拉出链 dur 秒（同时 ≤ cap 组）；链上任一名受到本干员 kinds 类伤害（来源不在 exclude 里）时，
#                      同组其他人各受到这次伤害 × share（src；链内不再互相传递）。tile / anchor / pulse：链节平铺、两端咒文结、传递时亮起。逻各斯精二「连缀」
#  shape.shell 的 lob  法术弹改低弧抛射：n 发（第 k 发 × mults[k]、晚 gap × k 秒出手）在目标周围呈三角（相邻落点间距 spacing）落下，飞 flight 秒、顶点 apex，
#                      落地在 aoe 内爆炸（同 fire 子弹：伤害发射时定、不乘 vs_elite），再执行 on_explode；整组落完在三角中心执行 pool（target = 中心，basis hit = 第一发）。
#                      没有落点预示圈，只有地面小影子。艾雅法拉精二「三重咏唱·低抛」
#  shape.wave 的 from: self / aim: nearest / fan / proj / hit_fx / release_fx   从本干员脚底朝最近敌人（aim_r 内，没有朝面向）放出，fan = 几道的偏角（度）；
#                      proj = 旋转的弹体帧条；命中 / 出手画面。斯卡蒂精二「涌潮」潮刃
#  verb.displace 的 r: attack + r_mult、r_in: attack   半径按当前普攻半径；r_in 内（已被这一下打到的）不拉。乌尔比安精一「收链」
#  shape.hookshot      瞬时：把锚掷向 range（× op_range）内离本干员最远、且在 min_d 外的敌人（没有就最近的），飞 clamp(距离 / speed, 0.1, 0.24) 秒（低弧 apex），
#                      落地 r 内 basis × mult（src），锁链绷直 taut 秒后把本干员与锚之间宽 w 的一线非 Boss 敌人连同锚拖回身前 front 处（drag 秒），
#                      到了再受 basis × back_mult（back_src）；lock = 锚在外面时不普攻。乌尔比安精二「掷锚」
#                      at: leader = 掷向队长所在处（超出 range 掷到 range 处），不找敌人（响应动作 docs/118，冲刺落点）
# 确定性：本段不取 g.rng；画面只用 g.vrng 与 g.t。

const HW5_TAGS := ["verb.requiem_stack", "verb.link", "shape.hookshot"]

const HW_LINK_CAP := 8

const HW_HOOK_MAX := 2


static func _hw5(o) -> Dictionary:
	var h := hw_st(o)
	if not h.has("links"):
		h.merge({"links": [], "rq": {}, "rq_list": [], "melt_list": [], "lobvol": [], "hooks": [], "link_busy": false, "vid": 0})
	return h


# ---------------------------------------------------------------- 常驻（data_operator._sustain 末尾转来）：本帧生效的叠层安魂
static func hw_sustain(o, act: Array) -> void:
	if not o.hw.has("links"):
		return
	o.hw.rq = {}
	for b in act:
		if str(b.get("_tag", "")) == "verb.requiem_stack":
			o.hw.rq = b
			break


## st.requiem 叠层（hw_status 转来）：返回 true = 已按叠层处理
static func hw_requiem_stack(o, e: Dictionary, s: Dictionary) -> bool:
	var h: Dictionary = o.hw
	var rq: Dictionary = h.get("rq", {})
	if rq.is_empty():
		return false
	var n0: int = int(e.get("requiem_n", 0)) if float(e.get("requiem", 0.0)) > 0.0 else 0
	var n: int = mini(int(e.get("requiem_n", 0)) + 1, int(rq.get("max", 3))) if float(e.get("requiem", 0.0)) > 0.0 else 1
	if n > n0:   # 剜魂叠层提示（docs/310 §4.2，只画）：每加一层头顶符文处亮一圈，层数越多越大，叠满再迸一簇
		ncue(o, {"p": e.pos + Vector2(0, -float(e.r) * 2.0 - 8.0), "shape": "burst", "top": true, "r": 10.0 + 5.0 * n, "r0": 4.0, "c": Color("#b4bdff"), "n": 2 + 2 * n, "life": 0.3})
		if n >= int(rq.get("max", 3)):
			ncue(o, {"p": e.pos, "fe": e, "shape": "mark", "c": Color("#b4bdff"), "life": 0.45})
	e["requiem_n"] = n
	e["requiem_k"] = float(rq.get("per", 0.06)) * n
	e["requiem"] = float(s.dur)
	var lst: Array = h.rq_list
	if not lst.any(func(x): return is_same(x, e)):
		lst.append(e)
		if lst.size() > 96:
			lst.pop_front()
	return true


# ---------------------------------------------------------------- 每帧（hw_tick 末尾转来）

static func _hw5_tick(o, dt: float) -> void:
	var h: Dictionary = o.hw
	if not h.links.is_empty():
		_S(&"seg_logos")._hw5_links(o, dt)
	if not h.lobvol.is_empty():
		_S(&"seg_eyjafjalla")._hw5_lobs(o, dt)
	if not h.hooks.is_empty():
		_S(&"seg_ulpianus")._hw5_hooks(o, dt)
	if h.has("glc"):   # docs/202 歌蕾蒂娅：沉底的锁链 / 暗涌（seg_gladiia）
		_S(&"seg_gladiia").gl_tick(o, dt)


# ---------------------------------------------------------------- 本段的校验

static func _hw5_block(b: Dictionary, p: String, kind: String, ctx: Dictionary, tag: String) -> bool:
	if not tag in HW5_TAGS:
		return false
	var errs: Array = ctx.errs
	var where_ok := {
		"verb.requiem_stack": ["sustain", "skill"],
		"verb.link": ["instant"],
		"shape.hookshot": ["skill", "instant"],
	}
	if not kind in where_ok[tag]:
		errs.append("%s：「%s」不能放在这里（%s；只能在 %s）" % [p, tag, kind, " / ".join(where_ok[tag])])
		return true
	match tag:
		"verb.requiem_stack":
			_num(b, "per", p, ctx, true, 0.0, 1.0)
			_num(b, "max", p, ctx, true, 1.0, 10.0)
			var lk = b.get("look", [])
			if not (lk is Array) or lk.any(func(x): return not str(x).begins_with("fx_")):
				errs.append(p + ".look 必须是 fx_* 帧条名的数组（按层数分档）")
		"verb.link":
			_num(b, "n", p, ctx, true, 1.0, 6.0)
			_num(b, "r", p, ctx, true, 1.0, 600.0)
			_num(b, "dur", p, ctx, true, 0.1, 10.0)
			_num(b, "share", p, ctx, true, 0.0, 2.0)
			_num(b, "cap", p, ctx, false, 1.0, float(HW_LINK_CAP))
			for k in ["tile", "pulse", "anchor"]:
				if b.has(k) and not str(b[k]).begins_with("fx_"):
					errs.append("%s.%s 必须是 fx_* 帧条名" % [p, k])
			_src(b, p, ctx, true)
		"shape.hookshot":
			_num(b, "range", p, ctx, true, 10.0, 1000.0)
			if b.has("at") and str(b.at) != "leader":
				errs.append(p + ".at 只能是 leader")
			_num(b, "r", p, ctx, true, 1.0, 400.0)
			_num(b, "mult", p, ctx, true, 0.0, 20.0)
			_num(b, "back_mult", p, ctx, false, 0.0, 20.0)
			_num(b, "w", p, ctx, false, 1.0, 200.0)
			_num(b, "taut", p, ctx, false, 0.0, 2.0)
			_num(b, "drag", p, ctx, false, 0.02, 2.0)
			if b.has("basis") and not str(b.basis) in ["attack", "prev", "hit", "atk"]:
				errs.append(p + ".basis 只能是 attack / prev / hit / atk")
			if b.has("chain") and not str(b.chain).begins_with("fx_"):
				errs.append(p + ".chain 必须是 fx_* 帧条名")
			if b.has("head") and not str(b.head).begins_with("proj_"):
				errs.append(p + ".head 必须是 proj_* 帧条名（钩头贴图）")
			if b.has("thin_chain") and not b.thin_chain is bool:
				errs.append(p + ".thin_chain 应是 true / false")
			if b.has("push_out") and not b.push_out is bool:
				errs.append(p + ".push_out 应是 true / false")
			_num(b, "arrive_stun", p, ctx, false, 0.0, 3.0)          # 拖回到位的敌人眩晕秒数（精英减半，同 st.stun）
			_num(b, "arrive_stun_elite1", p, ctx, false, 0.0, 3.0)   # 精一起改用这个值（精英化节点的「锚定」）
			if b.has("pull_cc") and not b.pull_cc is bool:
				errs.append(p + ".pull_cc 应是 true / false（拖回的敌人打断 + 眩晕 + 沉默，乌尔比安）")
			if b.has("heavy_half") and not b.heavy_half is bool:
				errs.append(p + ".heavy_half 应是 true / false（当队长时精英与自爆怪只拖半程，歌蕾蒂娅）")
			if b.has("drag_only") and not str(b.drag_only) in ["all", "ranged"]:
				errs.append(p + ".drag_only 只能是 all / ranged（只拖回远程怪）")
			_src(b, p, ctx, true)
			if b.has("back_src") and not ctx.srcs.has(str(b.back_src)):
				errs.append("%s.back_src「%s」没在 hit_sources 里登记" % [p, str(b.back_src)])
			for k in ["fx", "impact_fx", "arrive_fx", "dust_fx"]:
				if b.has(k) and k != "fx":
					_fx(b[k], p + "." + k, ctx, "shape.circle")
	return true


# ================================================================ 手写迁移段（第 3 批：归溟幽灵鲨 / 水月 / 艾丽妮 / 流明，docs/91 §19 批 3；docs/61 §19）
# 只往后加，建在手写迁移段上（o.hw 状态、hw_tick / hw_exec / hw_draw_* 挂钩），前缀 h3_ / _h3。各人一个子字典：
#   ir（刺击 / 浮空 / 手炮连射 / 二次斩）、sp（锯环 / 替身 / 血痕）、mz（伞击 / 触手 / 水母）、lm（光弹 / 发光单元 / 灯塔）。
# 确定性：玩法随机只在手写版也取 g.rng 的地方取（同样的次数、同样的顺序）；画面一律 g.vrng。
#
# 艾丽妮段（IR_TAGS）：
#  shape.thrust     直线穿刺（普攻）：长 len × op_range（× len_mults）、宽 w（× w_mults），判定原点 = 脚底 + (0, y)，按离原点远近逐个命中、穿透；
#                   stages = 剑豪多段：出手后每隔 gap（按 attack 帧条 second − fire 帧）再刺一段（第 k 段 cond 成立才有，mult 乘在这一轮倍率上）；
#                   次数型技能补丁（dur.next_n 的 attack_patch：mult / power / src / on_first / then_first）只作用于第一段；
#                   ctrl = 吃 verb.ctrl_bonus（对受控敌人增伤）；pursue {cond, cd, mult[], r, src}：刺中浮空 / 被控住的敌人时追加一发手炮
#  shape.cleave     扇形 / 环形斩（按手写的结算顺序：逐个 伤害 → 命中状态）：半径 r（× op_range，或 "attack" = 当前刺击长度）× r_mult，
#                   原点 = 脚底 + origin_off；aim: nearest + aim_r（世界像素）朝最近敌人（face 转身），没有 aim = 朝 ang（弧度）；
#                   order: near = 按离脚底远近、max_n 个；伤害 = atk × mult[] × 加成 [× 技能强度] × post[]
#  verb.barrage     手炮连射：n 发，第 i 发在 t0 + i × gap 秒；每发优先打本段浮空表里离发动点 r（× op_range）内的敌人，没有就打身边 r × near_k 内最近 near_n 个，
#                   g.rng_op 随机挑一个（同手写），转身开火，执行 cannon {mult[], power, r, src}
#  verb.followup    delay 秒后再执行 do：那一刻正在出手就直接执行，否则先起一个技能动作（不扣技力），出手帧执行
#  verb.ctrl_bonus  常驻（天赋）：写了 ctrl 的形状对浮空 / 眩晕 / 束缚中的敌人伤害 × (1 + value)
#  verb.lift_around 瞬时：以 target 为心、r 内（查询多给 pad）的敌人（不含刚才那个首中目标）浮空 dur 秒、高 h
#  st.launch        命中状态：浮空（同手写艾丽妮：精英时长减半、Boss 不受；已浮空的刷新时长，每帧清击退，sin 弧线抬高 h）

const H3_TAGS := ["shape.thrust", "shape.cleave", "verb.barrage", "verb.followup", "verb.ctrl_bonus", "verb.lift_around", "st.launch",
	"shape.saw", "verb.undying", "verb.substitute",
	"shape.lantern", "verb.mend", "verb.purge", "verb.light_rain", "verb.beam_window", "verb.tower", "verb.beam", "verb.heal_lamp",
	"shape.umbrella", "verb.kill_heal", "verb.cast_push"]

const H3_ATTACKS := ["thrust", "saw", "lantern", "umbrella"]   # 第 3 批的普攻形状（起手 / 出手由本段接管）

const H3_PINK := Color(0.95, 0.6, 0.8)

const H3_SILVER := Color(0.9, 0.92, 1.0)

const H3_LAMP := Color(1.0, 0.85, 0.5)


static func h3_on(o) -> bool:
	return hw_on(o) and (o.hw.has("ir") or o.hw.has("sp") or o.hw.has("mz") or o.hw.has("lm"))


## hw_init 转来：本段的状态一开始就建好
static func h3_init(o, tags: Dictionary) -> void:
	for t in tags:
		if t in SP_TAGS:
			_S(&"seg_specter")._h3sp(o)
		elif t in LM_TAGS:
			_S(&"seg_lumen")._h3lm(o)
		elif t in MZ_TAGS:
			_S(&"seg_mizuki")._h3mz(o)
		elif t in H3_TAGS:
			_h3ir(o)


static func _h3ir(o) -> Dictionary:
	var h := hw_st(o)
	if not h.has("ir"):
		h["ir"] = {"air": [], "strikes": [], "jc": Vector2.INF, "st_t": -1.0, "st_ang": 0.0, "st_mult": 1.0, "st_i": 0, "tn": 0, "pcd": 0.0,
			"fu_t": -1.0, "fu": {}, "swing": {}, "spin_t": 0.0, "first": {}, "judge": 0.0}
	return h.ir


static func _h3_sfx(o, kind: String, db := 0.0, pitch := 1.0, vary := 0.0) -> void:
	var g = o.g
	var sfx: Node = g.get_node_or_null("/root/Sfx") if g != null and g.is_inside_tree() else null
	if sfx != null:
		sfx.op(o.id, kind, db, pitch, vary)


## 条件成立的倍率依次乘（[{cond, mult}]）
static func _h3_mults(o, v: float, arr) -> float:
	if arr is Array:
		for m in arr:
			if m is Dictionary and cond_true(o, m.get("cond", _ED)):
				v *= float(m.get("mult", 1.0))
	return v


# ---------------------------------------------------------------- 每帧（hw_tick 开头转来，手写 update 的先后：浮空 → 连射 → 追诉冷却 → 后续段 → 后续斩）

static func h3_tick(o, dt: float) -> bool:
	var h: Dictionary = o.hw
	if h.has("sp"):
		return _S(&"seg_specter")._h3sp_tick(o, h.sp, dt)
	if h.has("lm"):
		_S(&"seg_lumen")._h3lm_tick(o, h.lm, dt)
	if h.has("ir"):
		var ir: Dictionary = h.ir
		_S(&"seg_irene")._h3_air_tick(o, ir, dt)
		_S(&"seg_irene")._h3_strikes_tick(o, ir, dt)
		ir.pcd = maxf(0.0, float(ir.pcd) - dt)
		_S(&"seg_irene")._h3_stage_tick(o, ir, dt)
		_S(&"seg_irene")._h3_followup_tick(o, ir, dt)
		_S(&"seg_irene")._e3_ir_tick(o, ir, dt)
	return false


## hw_exec 转来
static func h3_exec(o, b: Dictionary, at: Vector2) -> void:
	match str(b.get("_tag", "")):
		"shape.thrust":
			pass
		"shape.cleave":
			_S(&"seg_irene").h3_cleave(o, b, at)
		"verb.barrage":
			_S(&"seg_irene").h3_barrage(o, b)
		"verb.followup":
			_S(&"seg_irene").h3_followup(o, b)
		"verb.lift_around":
			_S(&"seg_irene").h3_lift_around(o, b, at)
		"verb.mend":
			_S(&"seg_lumen").h3_mend(o, b)
		"verb.purge":
			_S(&"seg_lumen").h3_purge(o, b)
		"verb.light_rain":
			_S(&"seg_lumen").h3_light_rain(o, b)
		"verb.beam_window":
			_S(&"seg_lumen")._h3lm(o).beam_t = float(b.get("dur", 3.0))
		"verb.tower":
			_S(&"seg_lumen").h3_tower_start(o, b)
		"verb.cast_push":
			_S(&"seg_mizuki").h3_cast_push(o, b)
		"verb.kill_heal":
			_S(&"seg_mizuki").h3_kill_heal(o, b)
		"verb.heal_lamp":
			_S(&"seg_lumen")._h3_heal_lamp(o)
		"verb.doll_flash":
			_S(&"seg_specter").h3_doll_flash(o, b)
		"verb.saw_echo":
			_S(&"seg_specter").h3_saw_echo(o, b)


# ---------------------------------------------------------------- 画面

## 技能上层（hw_draw_over 转来）
static func h3_draw_over(o) -> void:
	if o.hw.has("ir"):
		_h3ir_draw_over(o)
	if o.hw.has("sp"):
		_S(&"seg_specter")._h3sp_draw_over(o)
	if o.hw.has("lm"):
		_S(&"seg_lumen")._h3lm_draw_over(o)
	if o.hw.has("mz"):
		_S(&"seg_mizuki")._h3mz_draw_over(o)


## 地面层（hw_draw_floor 转来）
static func h3_draw_floor(o) -> void:
	if o.hw.has("sp"):
		_S(&"seg_specter")._h3sp_draw_floor(o)
	if o.hw.has("mz"):
		_S(&"seg_mizuki")._h3mz_draw_floor(o)


## 区域层（hw_draw_auras 转来）
static func h3_draw_auras(o) -> void:
	if o.hw.has("sp"):
		_S(&"seg_specter")._h3sp_draw_auras(o)
	if o.hw.has("lm"):
		_S(&"seg_lumen")._h3lm_draw_auras(o)
	if o.hw.has("mz"):
		_S(&"seg_mizuki")._h3mz_draw_auras(o)


## 加色层（data_operator.draw_fx_add 转来）
static func h3_draw_add_all(o, ci, loop: int) -> void:
	if not hw_on(o):
		return
	if o.hw.has("lm"):
		_S(&"seg_lumen").h3_draw_add(o, ci)
	if o.hw.has("mz"):
		_S(&"seg_mizuki")._h3mz_draw_add(o, ci, loop)


## 附属实体（替身 / 灯塔）参与 2.5D 排序
static func h3_extra_bodies(o) -> Array:
	if not hw_on(o):
		return []
	if o.hw.has("sp"):
		return _S(&"seg_specter").h3_bodies(o)
	if o.hw.has("lm"):
		return _S(&"seg_lumen")._h3lm_bodies(o)
	return []


static func h3_draw_body_extra(o, it: Dictionary) -> void:
	if str(it.get("h3", "")) == "tower":
		_S(&"seg_lumen")._h3lm_draw_tower(o)
	else:
		_S(&"seg_specter").h3_draw_extra(o, it)


static func h3_shadows(o) -> void:
	if not hw_on(o):
		return
	if o.hw.has("sp"):
		_S(&"seg_specter").h3_draw_shadows(o)
	if o.hw.has("lm"):
		_S(&"seg_lumen")._h3lm_shadow(o)


static func h3_rows(o) -> Array:
	if hw_on(o) and o.hw.has("mz"):
		return _S(&"seg_mizuki")._h3mz_rows(o)
	return []


static func _h3ir_draw_over(o) -> void:
	var g = o.g
	var cv = o.cv
	var ir: Dictionary = o.hw.ir
	if o.pos == Vector2.INF:
		return
	var lk: Dictionary = o.B.get("attack", _ED).get("look", {})
	var lamp_on: bool = o.skill_active_left(2) > 0.0 or (o.acting() and o.act_kind == "skill")
	if lamp_on and lk.get("lantern", true):
		var raised: bool = o.acting() and o.act_kind == "skill"
		var p: Vector2 = o.pos + (Vector2(20.0 * o.face, -56.0) if raised else Vector2(16.0 * o.face, -15.0))
		cv.draw_circle(p, 5.0 + sin(g.t * 20.0), Color(1.6, 1.3, 0.7, 0.8))
		cv.draw_circle(p, 12.0, Color(1.0, 0.85, 0.5, 0.2))
	if float(ir.spin_t) > 0.0:
		var k: float = float(ir.spin_t) / 0.12
		var c: Vector2 = o.pos + Vector2(0, -24)
		var a0: float = PI * 0.5 if o.face > 0.0 else -PI * 0.5
		cv.draw_arc(c, 22.0, a0, a0 + PI, 16, Color(H3_PINK.r * 1.5, H3_PINK.g * 1.4, H3_PINK.b * 1.4, 0.7 * k), 4.0)
		o.draw_body_at(o.pos, o.face > 0.0, Color(H3_PINK.r * 1.3, H3_PINK.g * 1.2, H3_PINK.b * 1.3, 0.45 * k))
	for a in ir.air:
		if not a.e.dead:
			cv.draw_set_transform(a.e.pos + Vector2(0, a.e.r * 0.8), 0.0, Vector2(1.0, 0.5))
			cv.draw_arc(Vector2.ZERO, a.e.r * 0.9, 0.0, TAU, 20, Color(H3_PINK.r, H3_PINK.g, H3_PINK.b, 0.5), 1.5)
			cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 程序粒子（hw_draw_pfx 转来）：h3_thrust（刺击光束）/ h3_gale（卷风旋风弧）
static func h3_draw_pfx(o, f: Dictionary, a: float) -> bool:
	match str(f.kind):
		"h3_saw":
			_S(&"seg_specter")._h3_draw_saw(o, f, a)
			return true
		"h3_beam":
			_S(&"seg_lumen")._e3_draw_beam(o, f, a)
			return true
		"h3_thrust":
			_h3_draw_thrust(o, f, a)
			return true
		"h3_gale":
			var cv = o.cv
			var u0: float = 1.0 - a
			cv.draw_set_transform(f.pos + Vector2(0, 4), 0.0, Vector2(1.0, 0.5))
			for q in 3:
				var rr: float = f.r * (1.0 - 0.6 * u0) * (1.0 - q * 0.22)
				var a0: float = u0 * 9.0 + q * TAU / 3.0
				cv.draw_arc(Vector2.ZERO, rr, a0, a0 + 2.0, 12, Color(H3_PINK.r * 1.5, H3_PINK.g * 1.4, H3_PINK.b * 1.5, 0.8 * a), 3.0 - q * 0.6)
			cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return true
	return false


static func _h3_quad(cv, q: PackedVector2Array, c: Color) -> void:
	if q[1].distance_to(q[3]) < 2.0:
		cv.draw_line(q[0], q[2], c, 2.0)
	else:
		cv.draw_colored_polygon(q, c)


## 刺击光束：前 30% 伸到最长（缓出），之后宽度收细、淡出；顶点对齐 2 像素网格
static func _h3_draw_thrust(o, f: Dictionary, a: float) -> void:
	var cv = o.cv
	var u: float = 1.0 - a
	var ext: float = 1.0 - pow(1.0 - minf(1.0, u / 0.3), 3.0)
	var d: Vector2 = f.dir
	var n: Vector2 = d.orthogonal()
	var L: float = f.len * ext
	var org: Vector2 = f.pos + d * 14.0 * u
	var tip: Vector2 = org + d * L
	var wide: float = f.w * (1.0 - 0.7 * maxf(0.0, (u - 0.3) / 0.7))
	var c: Color = f.col
	var P := func(v: Vector2) -> Vector2: return (v / 2.0).round() * 2.0
	if L < 12.0:
		return
	_h3_quad(cv, PackedVector2Array([P.call(org + d * 6.0), P.call(org + d * L * 0.7 + n * wide * 0.5), P.call(tip), P.call(org + d * L * 0.7 - n * wide * 0.5)]), Color(c.r, c.g, c.b, 0.55 * a))
	_h3_quad(cv, PackedVector2Array([P.call(org + d * L * 0.25), P.call(org + d * L * 0.72 + n * wide * 0.18), P.call(tip + d * 2.0), P.call(org + d * L * 0.72 - n * wide * 0.18)]), Color(2.2, 2.1, 2.2, 0.95 * a))
	for s in [-1.0, 1.0]:
		var off: Vector2 = n * s * (wide * 0.5 + 5.0)
		cv.draw_line(P.call(org + d * L * 0.35 + off), P.call(org + d * L * 0.85 + off), Color(c.r * 1.4, c.g * 1.4, c.b * 1.4, 0.45 * a), 1.0)
	if u > 0.2 and u < 0.75 and o.g.tex.get(str(f.get("star", "fx_star_hit_rose"))) == null:
		var k: float = 1.0 - absf(u - 0.35) / 0.4
		var sz: float = 7.0 * k
		cv.draw_line(P.call(tip - d * sz), P.call(tip + d * sz), Color(2.4, 2.2, 2.4, k), 2.0)
		cv.draw_line(P.call(tip - n * sz * 0.6), P.call(tip + n * sz * 0.6), Color(2.4, 2.2, 2.4, k), 2.0)


## 状态条（hw_status_items 转来）：次数型技能（没写 %d 的 status 也显示）、技能剩余（审判）
static func h3_status_items(o) -> Array:
	var out: Array = []
	if o.hw.has("sp"):
		out += _S(&"seg_specter")._h3sp_status(o)
	if o.hw.has("lm"):
		out += _S(&"seg_lumen")._h3lm_status(o)
	if o.hw.has("mz"):
		return _S(&"seg_mizuki")._h3mz_status(o)
	var sk: Array = o.B.get("skills", [])
	for i in mini(3, sk.size()):
		var st: String = str(sk[i].get("status", ""))
		if st == "" or "%d" in st:
			continue
		if o.ammo[i] > 0 or (sk[i].get("status_active", false) and o.s_t[i] > 0.0):
			out.append([st, _mf_col(sk[i].get("status_col", []), o.col())])
	return out


# ---------------------------------------------------------------- 本段的校验

static func _h3_block(b: Dictionary, p: String, kind: String, ctx: Dictionary, tag: String) -> bool:
	if not tag in H3_TAGS:
		return false
	var errs: Array = ctx.errs
	var where_ok := {
		"shape.thrust": ["attack"],
		"shape.cleave": ["skill", "instant"],
		"verb.barrage": ["skill", "instant"],
		"verb.followup": ["skill", "instant"],
		"verb.ctrl_bonus": ["sustain"],
		"verb.lift_around": ["skill", "instant"],
		"st.launch": ["on_hit"],
		"shape.saw": ["attack"],
		"verb.undying": ["skill"],
		"verb.substitute": ["skill"],
		"shape.lantern": ["attack"],
		"verb.mend": ["skill", "instant"],
		"verb.purge": ["skill", "instant"],
		"verb.light_rain": ["skill", "instant"],
		"verb.beam_window": ["skill", "instant"],
		"verb.tower": ["skill"],
		"verb.beam": ["sustain"],
		"verb.heal_lamp": ["sustain", "skill", "instant"],
		"shape.umbrella": ["attack"],
		"verb.kill_heal": ["instant"],
		"verb.cast_push": ["skill", "instant"],
	}
	if not kind in where_ok[tag]:
		errs.append("%s：「%s」不能放在这里（%s；只能在 %s）" % [p, tag, kind, " / ".join(where_ok[tag])])
		return true
	match tag:
		"shape.thrust":
			_num(b, "len", p, ctx, true, 10.0, 800.0)
			_num(b, "w", p, ctx, true, 1.0, 200.0)
			_num(b, "y", p, ctx, false, -100.0, 100.0)
			_num(b, "aim_pad", p, ctx, false, 0.0, 400.0)
			_num(b, "fire_pad", p, ctx, false, 0.0, 400.0)
			for k in ["len_mults", "w_mults"]:
				_h3_cond_mults(b, k, p, ctx)
			var stg = b.get("stages", [])
			if not (stg is Array) or stg.size() > 4:
				errs.append(p + ".stages 必须是 0–4 段的数组")
			else:
				for i in stg.size():
					var q := "%s.stages[%d]" % [p, i]
					if not (stg[i] is Dictionary):
						errs.append(q + " 必须是对象 {cond, mult}")
						continue
					for k in stg[i]:
						if not k in ["cond", "mult", "on_first", "_doc"]:
							errs.append("%s.%s：一段只有 cond / mult / on_first" % [q, k])
					_list(stg[i].get("on_first", []), q + ".on_first", "on_hit", ctx)
					if stg[i].has("cond") and (not (stg[i].cond is String) or parse_cond(stg[i].cond, ctx.base).has("err")):
						errs.append(q + ".cond 看不懂")
					_num(stg[i], "mult", q, ctx, false, 0.0, 10.0)
			if b.has("pursue"):
				var pu = b.pursue
				if not (pu is Dictionary):
					errs.append(p + ".pursue 必须是对象 {cond, cd, mult, r, src}")
				else:
					_num(pu, "cd", p + ".pursue", ctx, true, 0.0, 10.0)
					_num(pu, "r", p + ".pursue", ctx, false, 1.0, 200.0)
					_src(pu, p + ".pursue", ctx, true)
			if b.has("finisher"):   # 精英化第 3 批：收尾换斩
				var fn = b.finisher
				if not (fn is Dictionary):
					errs.append(p + ".finisher 必须是对象 {cond, every, anim, do, volley}")
				else:
					_num(fn, "every", p + ".finisher", ctx, true, 1.0, 20.0)
					if fn.has("anim") and not (ctx.sprites is Dictionary and ctx.sprites.has(str(fn.anim))):
						errs.append("%s.finisher.anim「%s」不是 sprites 里的帧条键" % [p, str(fn.anim)])
					_list(fn.get("do", []), p + ".finisher.do", "instant", ctx)
					if fn.get("volley", null) is Dictionary:
						_num(fn.volley, "n", p + ".finisher.volley", ctx, true, 1.0, 12.0)
						_src(fn.volley, p + ".finisher.volley", ctx, true)
			_src(b, p, ctx, true)
		"shape.cleave":
			if str(b.get("r", "")) != "attack":
				_num(b, "r", p, ctx, true, 1.0, 1000.0)
			_num(b, "half", p, ctx, false, 0.05, 3.2)   # ≥ PI = 整圈（不看角度）
			_num(b, "aim_r", p, ctx, false, 1.0, 2000.0)
			_num(b, "max_n", p, ctx, false, 1.0, 99.0)
			if b.has("aim") and not str(b.aim) in ["nearest", "thrust"]:
				errs.append(p + ".aim 只能是 nearest / thrust")
			if b.has("order") and str(b.order) != "near":
				errs.append(p + ".order 只能是 near")
			if b.has("origin_off") and not (b.origin_off is Array and b.origin_off.size() == 2):
				errs.append(p + ".origin_off 必须是 [x, y]")
			_list(b.get("on_hit", []), p + ".on_hit", "on_hit", ctx)
			_src(b, p, ctx, true)
		"verb.barrage":
			_num(b, "n", p, ctx, true, 1.0, 40.0)
			_num(b, "gap", p, ctx, true, 0.02, 5.0)
			_num(b, "r", p, ctx, true, 1.0, 1000.0)
			var cb = b.get("cannon", null)
			if not (cb is Dictionary):
				errs.append(p + ".cannon 必须是对象 {mult, power, r, src}")
			else:
				_src(cb, p + ".cannon", ctx, true)
		"verb.followup":
			_num(b, "delay", p, ctx, true, 0.0, 5.0)
			_list(b.get("do", []), p + ".do", "instant", ctx)
		"verb.ctrl_bonus":
			_num(b, "value", p, ctx, true, 0.0, 5.0)
		"verb.lift_around":
			_num(b, "r", p, ctx, true, 1.0, 400.0)
			_num(b, "dur", p, ctx, true, 0.0, 10.0)
			if b.has("center") and not str(b.center) in ["self", "leader"]:
				errs.append(p + ".center 只能是 self / leader（响应动作：没有命中点时的中心）")
		"st.launch":
			_num(b, "dur", p, ctx, true, 0.0, 10.0)
			_num(b, "h", p, ctx, false, 0.0, 100.0)
		"shape.saw":
			_num(b, "r", p, ctx, true, 1.0, 800.0)
			_num(b, "kb", p, ctx, false, 0.0, 1000.0)
			_h3_cond_mults(b, "r_mults", p, ctx)
			for k in ["spin2", "trail", "whirl", "low_hp"]:
				if b.has(k) and not (b[k] is Dictionary):
					errs.append("%s.%s 必须是对象" % [p, k])
			if b.get("trail", null) is Dictionary:
				_src(b.trail, p + ".trail", ctx, true)
			_src(b, p, ctx, true)
		"verb.substitute":
			_num(b, "life", p, ctx, true, 0.1, 60.0)
			if b.has("anim") and not (ctx.sprites is Dictionary and ctx.sprites.has(str(b.anim))):
				errs.append("%s.anim「%s」不是 sprites 里的帧条键" % [p, str(b.anim)])
			if b.get("doll_aura", null) is Dictionary:
				_src(b.doll_aura, p + ".doll_aura", ctx, true)
		"shape.lantern":
			_num(b, "range", p, ctx, true, 10.0, 2000.0)
			if not (b.get("heal", null) is Dictionary) or not (b.get("bolt", null) is Dictionary):
				errs.append(p + "：shape.lantern 要写 heal {every, pct} 与 bolt {atk_key, speed, src}")
			else:
				_num(b.heal, "every", p + ".heal", ctx, true, 0.1, 60.0)
				_num(b.heal, "pct", p + ".heal", ctx, true, 0.0, 0.2)
				_src(b.bolt, p + ".bolt", ctx, true)
			if b.get("units", null) is Dictionary:
				_src(b.units, p + ".units", ctx, true)
			if b.get("bolt", null) is Dictionary and b.bolt.get("refract", null) is Dictionary:   # 精英化第 3 批：折光
				_num(b.bolt.refract, "r", p + ".bolt.refract", ctx, true, 1.0, 600.0)
				_src(b.bolt.refract, p + ".bolt.refract", ctx, true)
			if b.has("beam"):   # 精英化第 3 批：灯塔光柱
				if not (b.beam is Dictionary):
					errs.append(p + ".beam 必须是对象")
				else:
					_num(b.beam, "need", p + ".beam", ctx, true, 1.0, 50.0)
					_num(b.beam, "len", p + ".beam", ctx, true, 10.0, 800.0)
					_src(b.beam, p + ".beam", ctx, true)
		"verb.mend":
			_num(b, "pct", p, ctx, true, 0.0, 0.5)
		"verb.purge":
			_num(b, "immune", p, ctx, false, 0.0, 30.0)
		"verb.light_rain":
			_num(b, "dur", p, ctx, true, 0.1, 30.0)
			_num(b, "r", p, ctx, true, 1.0, 800.0)
			_src(b, p, ctx, true)
		"verb.beam_window":
			_num(b, "dur", p, ctx, true, 0.1, 30.0)
		"verb.tower":
			_num(b, "r", p, ctx, true, 1.0, 1000.0)
			if b.get("burst", null) is Dictionary:
				_src(b.burst, p + ".burst", ctx, true)
		"verb.beam":
			_num(b, "len", p, ctx, true, 1.0, 1000.0)
			_num(b, "tick", p, ctx, true, 0.02, 5.0)
			_src(b, p, ctx, true)
		"verb.heal_lamp":
			_num(b, "add", p, ctx, kind == "sustain", 0.0, 100.0)
		"shape.umbrella":
			_num(b, "r", p, ctx, true, 1.0, 800.0)
			_h3_cond_mults(b, "r_mults", p, ctx)
			_h3_cond_mults(b, "dmg_mults", p, ctx)
			_h3_cond_mults(b, "interval_mults", p, ctx)
			if not (b.get("tentacle", null) is Dictionary):
				errs.append(p + ".tentacle 必须是对象")
			else:
				_src(b.tentacle, p + ".tentacle", ctx, true)
			if b.has("full_circle"):
				var area = b.full_circle
				if not area is Dictionary or not area.get("cond") is String or parse_cond(area.cond, ctx.base).has("err"):
					errs.append(p + ".full_circle 必须有合法 cond 条件")
			if b.has("jelly"):   # 精英化第 3 批：深蓝之籽
				if not (b.jelly is Dictionary):
					errs.append(p + ".jelly 必须是对象")
				else:
					_num(b.jelly, "every", p + ".jelly", ctx, true, 0.1, 10.0)
					_num(b.jelly, "r", p + ".jelly", ctx, true, 1.0, 800.0)
					_src(b.jelly, p + ".jelly", ctx, true)
			_src(b, p, ctx, true)
		"verb.kill_heal":
			_num(b, "pct", p, ctx, true, 0.0, 0.2)
		"verb.cast_push":
			_num(b, "r", p, ctx, true, 1.0, 800.0)
	return true


static func _h3_cond_mults(b: Dictionary, k: String, p: String, ctx: Dictionary) -> void:
	if not b.has(k):
		return
	var arr = b[k]
	if not (arr is Array):
		ctx.errs.append("%s.%s 必须是 [{cond, mult}] 数组" % [p, k])
		return
	for i in arr.size():
		var q := "%s.%s[%d]" % [p, k, i]
		if not (arr[i] is Dictionary):
			ctx.errs.append(q + " 必须是对象 {cond, mult}")
			continue
		if arr[i].has("cond") and (not (arr[i].cond is String) or parse_cond(arr[i].cond, ctx.base).has("err")):
			ctx.errs.append(q + ".cond 看不懂")
		_num(arr[i], "mult", q, ctx, true, 0.0, 20.0)


# ================================================================ 精英化第 3 批（docs/91 §5 / §8 / §9 / §14、§25；docs/61 §20，10-14）
# 只往后加，建在第 3 批手写迁移段上（o.hw 的 ir / sp / lm / mz）。新积木 / 新参数：
#  trig.on_windup     普攻起手时（第 3 批的普攻形状）执行 do。幽灵鲨精一「卷刃」：起手把外圈敌人吸近（verb.displace，环斩在出手帧）
#  verb.saw_echo      瞬时（trig.on_hurt 的 do）：原地追加一次环斩（伤害同当前一圈主环斩，docs/202）。幽灵鲨节点 4A「困兽」：S1 期间队长每被命中一次（cd 0.5 秒）
#  verb.doll_flash    瞬时（trig.every_n 的 do）：替身人偶在 range（× op_range）内敌群最密处从水花里现身 appear 秒 → spins 次以自身为心的法术脉冲
#                     （r × op_range，命中最近 max_n 个、Boss / 精英优先，basis × mult，src；10-21 原为旋身锯环）→ 碎成泡沫 burst 秒；同时最多 1 个，本体离场（替身跟随）时不出。幽灵鲨精二「替身闪现」
#  shape.thrust 的 stages[k].on_first           第 k 段命中的第一个敌人吃的状态（艾丽妮精一「挑刺」：第 2 段挑起，cd 门）
#  shape.thrust 的 finisher {cond, every, anim, do, volley}  每第 every 次刺击，最后一段换成 do（艾丽妮精二「裂潮余波」：新月斩 + 浮空），
#                     volley {delay, n, mult[], r, src}：收尾 delay 秒后手炮补射这一斩里浮空的至多 n 名
#  shape.cleave 的 aim: thrust（沿这一轮刺击的方向，不转身）、look: crescent
#  shape.lantern 的 bolt.refract {cond, r, mult, src}  光弹打中已被照亮的敌人时折向 r 内最近的未照亮敌人（流明精一「折光」）
#  shape.lantern 的 beam {cond, need, shots, len, w, mult, heal, src}  流明与发光单元每射满 need 发，接下来 shots 发变为直线光柱（流明精二「灯塔光柱」）
#  shape.umbrella 的 tentacle.pull {cond, dist, elite_mult}  触手命中把目标拖向自己（水月精一「拖拽」）
#  shape.umbrella 的 jelly {cond, every, s3, r, speed, back, mult, stun, src}  身后小水母离身游猎蜇刺（水月精二「深蓝之籽」）
# 确定性：本段不取 g.rng（选目标都按距离 / 次序）；画面只用 g.vrng 与 g.t。

const E3_TAGS := ["trig.on_windup", "verb.doll_flash", "verb.saw_echo"]

const H3_COLD := Color(0.6, 0.8, 1.05)


## 起手（h3_attack_start 转来）：trig.on_windup
static func _e3_windup(o) -> void:
	for t in o._trigs():
		if str(t.get("_tag", "")) == "trig.on_windup" and cond_true(o, t.get("cond", _ED)):
			o._exec_list(t.get("do", []), o.pos)


## 当前普攻的判定半径（verb.displace r_in: attack 用；第 3 批的形状按各自的长度 / 半径）
static func h3_attack_r(o, a: Dictionary) -> float:
	match str(a.get("shape", "")):
		"thrust":
			return _S(&"seg_irene").h3_thrust_len(o, a)
		"saw":
			return _S(&"seg_specter").h3_saw_r(o, a)
		"umbrella":
			return _S(&"seg_mizuki").h3_umb_radius(o, a)
	return shape_radius(o, a)


# ---------------------------------------------------------------- 本段的校验

static func _e3_block(b: Dictionary, p: String, kind: String, ctx: Dictionary, tag: String) -> bool:
	if not tag in E3_TAGS:
		return false
	var errs: Array = ctx.errs
	var where_ok := {"trig.on_windup": ["trig"], "verb.doll_flash": ["skill", "instant"], "verb.saw_echo": ["skill", "instant"]}
	if not kind in where_ok[tag]:
		errs.append("%s：「%s」不能放在这里（%s；只能在 %s）" % [p, tag, kind, " / ".join(where_ok[tag])])
		return true
	match tag:
		"trig.on_windup":
			_list(b.get("do", []), p + ".do", "instant", ctx)
		"verb.doll_flash":
			_num(b, "range", p, ctx, true, 10.0, 1000.0)
			_num(b, "r", p, ctx, true, 1.0, 400.0)
			_num(b, "mult", p, ctx, true, 0.0, 10.0)
			for k in ["appear", "spin", "burst", "spin_gap"]:
				_num(b, k, p, ctx, false, 0.0, 3.0)
			_num(b, "spins", p, ctx, false, 1.0, 6.0)
			_num(b, "max_n", p, ctx, false, 0.0, 64.0)   # 每次脉冲命中上限（0 = 不限；10-21 改法术脉冲）
			if b.has("basis") and not str(b.basis) in ["attack", "prev", "hit", "atk"]:
				errs.append(p + ".basis 只能是 attack / prev / hit / atk")
			if b.has("anim") and not (ctx.sprites is Dictionary and ctx.sprites.has(str(b.anim))):
				errs.append("%s.anim「%s」不是 sprites 里的帧条键" % [p, str(b.anim)])
			_src(b, p, ctx, true)
	return true


# ================================================================ 手写迁移段（第 4 批：推进之王 / 铃兰 / 维什戴尔 / 塞雷娅，docs/91 §19 批 4；docs/61 §21）
# 只往后加，建在手写迁移段上（o.hw 状态、hw_tick / hw_exec / hw_draw_* 挂钩），前缀 h4_ / _h4。各人一个子字典：
#   sg（锤击 / 跃空锤 / 号令波 / 地裂）、sz（狐火 / 光域 / 大狐火 / 金印）、wd（炮弹 / 余震 / 残影 / 标记 / 魂灵之影）、sa（拳击 / 阻挡圈 / 钙晶 / 投射物 / 护服 / 钙质化）。
# 确定性：玩法随机只在手写版也取 g.rng 的地方取（推进之王碎颅的 50% 眩晕、塞雷娅钙质化晶柱的落点与碎晶挑哪根），次数与顺序同手写；画面一律 g.vrng。
# 常驻的「系统积木」（光域、阻挡圈、钙晶、魂灵之影……）写在 trait / talent / 成长节点的 passive do 里，每帧按 _h4_live 现查（不缓存，精英化 / 选节点当帧生效，同手写）。
#
# 推进之王段（SG_TAGS）：
#  shape.hammer     扇形锤击（普攻）：半径 r × op_range、半角 half、kb、判定原点 脚底 + (0, y)；次数型补丁（dur.next_n 的 attack_patch：mult / power）乘在这一锤上；
#                   heavy {cond, mult, power, interval, stun_chance, stun, anim}：cond 成立时（碎颅）每一锤 × mult [× 技能强度]、间隔 × interval、用 anim 帧条起手（出手走技能出手帧）、
#                   命中的非 Boss 敌人 stun_chance 概率（g.rng，同手写）眩晕 stun 秒（精英减半）；hit_sp + hit_sp_mults：命中时其他干员技力 + 秒数（第一条 cond 成立的倍率）；
#                   quake {cond, r, mult, src, roar {cond, r_mult, kb}}：落点一圈贴地冲击环；breach {cond, len, w, mult, life, max, src}：沿锤击方向的直线地裂
#  verb.leap_slam   跃空锤：朝 aim_r 内最近的敌人跃过去（至多 dist，落在它面前 24 处），t 秒、高 h 的空中翻转，落地 r × op_range 内 × mult × 技能强度、kb、stun，
#                   其他干员技力 + sp × 技能强度；again {cond, range, dist, mult, near}：落地后再跃向身边敌人最密处砸第二下（× mult，不回技力）；
#                   响应动作（docs/118）：from: leader = 找队长 aim_r 内离队长最近的敌人（本人是队长时原地砸）、power: false = 不吃技能强度、
#                   sp_secs = 改为砸中敌人时其他干员技力 + 秒数（取代 sp）；已在空中时不另跳
#  verb.cmd_wave    号令波：以自身为心向外扩张到 r（dur 秒，先快后慢），扫到的敌人 × mult × 技能强度、非精英击退 kb；同时至多 max 道
#  verb.sp_team 的 power / motes（第 4 批追加）：技力 × 技能强度；金色技力粒子飞向每名队友；exclude_self: false = 含自身（跳过自己正在放的技能）

const H4_TAGS := ["shape.hammer", "verb.leap_slam", "verb.cmd_wave",
	"shape.foxfire", "verb.foxlight", "verb.fox_cast",
	"shape.cannon", "verb.cannon_exec", "verb.cannon_load", "verb.souls",
	"shape.bash", "verb.guard_ring", "verb.calc_orbs", "verb.saria_heal", "verb.calc_field", "verb.suit", "verb.amber_ring"]

const H4_ATTACKS := ["hammer", "foxfire", "cannon", "bash"]   # 第 4 批的普攻形状（起手 / 出手由本段接管）

const SG_TAGS := ["shape.hammer", "verb.leap_slam", "verb.cmd_wave"]

const SZ_TAGS := ["shape.foxfire", "verb.foxlight", "verb.fox_cast"]

const WD_TAGS := ["shape.cannon", "verb.cannon_exec", "verb.cannon_load", "verb.souls"]

const SA_TAGS := ["shape.bash", "verb.guard_ring", "verb.calc_orbs", "verb.saria_heal", "verb.calc_field", "verb.suit", "verb.amber_ring"]

const H4_GOLD := Color(1.0, 0.78, 0.35)

const H4_FLAME := Color(1.0, 0.55, 0.15)

const H4_FOX := Color(1.0, 0.82, 0.45)

const H4_RED := Color(0.95, 0.22, 0.2)

const H4_BOLT := Color(0.9, 0.08, 0.1)

const H4_EMBER := Color(1.0, 0.55, 0.3)

const H4_DARK := Color(0.1, 0.06, 0.08)

const H4_AMBER := Color(1.0, 0.72, 0.38)


static func h4_on(o) -> bool:
	return hw_on(o) and (o.hw.has("sg") or o.hw.has("sz") or o.hw.has("wd") or o.hw.has("sa"))


## hw_init 转来：本段的状态一开始就建好
static func h4_init(o, tags: Dictionary) -> void:
	for t in tags:
		if t in SG_TAGS:
			_S(&"seg_siege")._h4sg(o)
		elif t in SZ_TAGS:
			_S(&"seg_suzuran")._h4sz(o)
		elif t in WD_TAGS:
			_S(&"seg_wisadel")._h4wd(o)
		elif t in SA_TAGS:
			_S(&"seg_saria")._h4sa(o)


## 本帧生效的某块积木（trait → talent → 已选节点 → elite1 / elite2；passive 的 do 里找，各自的 cond 都成立）；没有 = {}
static func _h4_live(o, tag: String) -> Dictionary:
	for t in o._trigs():
		if not cond_true(o, t.get("cond", _ED)):
			continue
		var tg: String = str(t.get("_tag", ""))
		if tg == tag:
			return t
		if tg == "trig.passive":
			for b in t.get("do", _EA):
				if str(b.get("_tag", "")) == tag and cond_true(o, b.get("cond", _ED)):
					return b
	return {}


## 条件成立的第一条 [{cond, mult}] 的倍率；没有 = 1.0
static func _h4_first_mult(o, arr, key := "mult") -> float:
	if arr is Array:
		for m in arr:
			if m is Dictionary and cond_true(o, m.get("cond", _ED)):
				return float(m.get(key, 1.0))
	return 1.0


## 子参数块 {cond, …} 成立时返回它，否则 {}
static func _h4_sub(o, v) -> Dictionary:
	if v is Dictionary and not v.is_empty() and cond_true(o, v.get("cond", _ED)):
		return v
	return {}


## 次数型技能的补丁（dur.next_n 的 attack_patch）：先到先用，用掉一次
static func _h4_take_patch(o) -> Dictionary:
	var sk: Array = o.B.get("skills", [])
	for i in 3:
		if o.ammo[i] > 0 and i < sk.size():
			o.ammo[i] -= 1
			return sk[i].get("attack_patch", {})
	return {}


static func _h4_patch_pending(o) -> bool:
	return o.ammo[0] > 0 or o.ammo[1] > 0 or o.ammo[2] > 0


## 普攻起手（data_operator.update：技能判定之后）
static func h4_attack_start(o, a: Dictionary, _dt: float) -> void:
	match str(a.get("shape", "")):
		"hammer":
			_S(&"seg_siege")._h4_hammer_start(o, a)
		"foxfire":
			_S(&"seg_suzuran")._h4_fox_start(o, a)
		"cannon":
			_S(&"seg_wisadel")._h4_cannon_start(o, a)
		"bash":
			_S(&"seg_saria")._h4_bash_start(o, a)


## 普攻出手（data_operator._release）；音效由各形状自己播（同手写）
static func h4_attack_fire(o, a: Dictionary) -> void:
	match str(a.get("shape", "")):
		"hammer":
			_S(&"seg_siege")._h4_hammer_release(o, a)
		"foxfire":
			_S(&"seg_suzuran")._h4_fox_release(o, a)
		"cannon":
			_S(&"seg_wisadel")._h4_cannon_release(o, a)
		"bash":
			_S(&"seg_saria")._h4_bash_release(o, a)


## data_operator._release_skill 开头：碎颅期间用技能动作起手的那一锤（出手走技能出手帧）。返回 true = 已处理
static func h4_release_skill(o) -> bool:
	if not o.hw.has("sg") or not o.hw.sg.heavy_swing:
		return false
	o.hw.sg.heavy_swing = false
	o._release()
	return true


## 每帧（hw_tick 转来，手写 update 的先后）。返回 true = 本帧不起手（跃空锤在空中）
static func h4_tick(o, dt: float) -> bool:
	var h: Dictionary = o.hw
	if h.has("sg"):
		return _S(&"seg_siege")._h4sg_tick(o, h.sg, dt)
	if h.has("sz"):
		_S(&"seg_suzuran")._h4sz_tick(o, h.sz, dt)
	if h.has("wd"):
		_S(&"seg_wisadel")._h4wd_tick(o, h.wd, dt)
	if h.has("sa"):
		_S(&"seg_saria")._h4sa_tick(o, h.sa, dt)
	return false


## hw_exec 转来
static func h4_exec(o, b: Dictionary, _at: Vector2) -> void:
	match str(b.get("_tag", "")):
		"verb.leap_slam":
			_S(&"seg_siege").h4_leap(o, b)
		"verb.cmd_wave":
			_S(&"seg_siege").h4_cmd_wave(o, b)
		"verb.fox_cast":
			_S(&"seg_suzuran").h4_fox_cast(o, b)
		"verb.cannon_exec":
			_S(&"seg_wisadel").h4_cannon_exec(o, b)
		"verb.cannon_load":
			_S(&"seg_wisadel").h4_cannon_load(o, b)
		"verb.saria_heal":
			_S(&"seg_saria").h4_saria_heal(o, b)
		"verb.calc_field":
			_S(&"seg_saria").h4_calc_start(o, b)
		"verb.amber_ring":
			_S(&"seg_saria").h4_amber_ring(o, b)


## 起手朝向（mf_skill_aim 转来）：elite = 精英 / Boss 优先（血最多）；cluster = 离队长最近、相仿时挑落点最密
static func h4_skill_aim(o, i: int, aim: String) -> Vector2:
	var sk: Array = o.B.get("skills", [])
	var a: Dictionary = o.B.get("attack", {})
	var reach: float = _S(&"seg_wisadel")._h4_wd_reach(o, a, float(sk[i].get("aim_r", 520.0)))
	var tg: Dictionary = _S(&"seg_wisadel")._h4_exec_target(o, a, reach) if aim == "elite" else _S(&"seg_wisadel")._h4_wd_target(o, a, reach)
	return tg.pos if not tg.is_empty() else Vector2.INF


## 击杀（data_operator.on_kill 转来）：维什戴尔带残影标记的敌人殉爆
static func h4_on_kill(o, e: Dictionary) -> void:
	if o.hw.has("wd"):
		_S(&"seg_wisadel")._h4wd_on_kill(o, e)


## 受击询问（data_operator.dmg_taken_mult 转来）：verb.dr 按本刻生效的积木现算（精英化当帧就生效，同手写；不等下一帧 _sustain）
static func h4_live_dr(o) -> float:
	var dr := 1.0
	for t in o._trigs():
		if not cond_true(o, t.get("cond", _ED)) or str(t.get("_tag", "")) != "trig.passive":
			continue
		for b in t.get("do", _EA):
			if str(b.get("_tag", "")) == "verb.dr" and cond_true(o, b.get("cond", _ED)):
				dr *= 1.0 - float(b.value)
	return dr


## 状态条（hw_status_items 转来）
static func h4_status_items(o) -> Array:
	var out: Array = []
	if o.hw.has("wd") and int(o.hw.wd.ammo) > 0:
		out.append([str(o.hw.wd.get("status", "×%d")) % int(o.hw.wd.ammo), Color(1.0, 0.55, 0.45)])
	if o.hw.has("sa"):
		var sa: Dictionary = o.hw.sa
		if float(sa.hot_t) > 0.0:
			out.append([str(sa.get("hot_name", "")), H4_AMBER])
		if float(sa.calc) > 0.0:
			out.append([str(sa.get("calc_name", "")), H4_AMBER])
		var su: Dictionary = _h4_live(o, "verb.suit")
		if not su.is_empty():
			var segs: int = int(su.get("segs", 4))
			out.append([str(su.get("name", "")) + " %d/%d" % [int(sa.seg), segs], H4_AMBER, float(sa.seg) / float(segs)])
	return out


# ---------------------------------------------------------------- 画面分发（hw_draw_* 转来）

static func h4_draw_pfx(o, f: Dictionary, a: float) -> bool:
	if not h4_on(o):
		return false
	if o.hw.has("sg") and _S(&"seg_siege")._h4sg_draw_pfx(o, f, a):
		return true
	if o.hw.has("wd") and _S(&"seg_wisadel")._h4wd_draw_pfx(o, f, a):
		return true
	if o.hw.has("sa") and _S(&"seg_saria")._h4sa_draw_pfx(o, f, a):
		return true
	return _h4e_draw_pfx(o, f, a)


## 精英化第 4 批的程序粒子：h4_spike（岩刺缺图回退：拔起 → 停 → 缩回的金色尖刺）
static func _h4e_draw_pfx(o, f: Dictionary, a: float) -> bool:
	if str(f.kind) != "h4_spike":
		return false
	var cv = o.cv
	var u: float = 1.0 - a
	var k: float = minf(1.0, u / 0.25) if u < 0.6 else maxf(0.0, 1.0 - (u - 0.6) / 0.4)
	var h: float = float(f.h) * k
	if h < 2.0:
		return true
	var p: Vector2 = f.pos
	cv.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(0, -h), p + Vector2(6, 0)]), Color(1.1, 0.8, 0.4, 0.95))
	cv.draw_colored_polygon(PackedVector2Array([p + Vector2(-2, 0), p + Vector2(0, -h * 0.85), p + Vector2(2, 0)]), Color(2.2, 1.8, 0.9, 0.9))
	return true


static func h4_draw_over(o) -> void:
	if o.hw.has("sz"):
		_S(&"seg_suzuran")._h4sz_draw_over(o)
	if o.hw.has("wd"):
		_S(&"seg_wisadel")._h4wd_draw_over(o)
	if o.hw.has("sa"):
		_S(&"seg_saria")._h4sa_draw_over(o)
	_h4e_draw_over(o)


## 精英化第 4 批的上层画面：铃兰狐火拖尾、塞雷娅钙化拳的琥珀斑
static func _h4e_draw_over(o) -> void:
	var g = o.g
	var cv = o.cv
	if o.hw.has("sz") and not o.hw.sz.trails.is_empty():
		var tr: Dictionary = o.B.get("attack", _ED).get("merge", {}).get("trail", {})
		var tn: String = str(tr.get("tex", "fx_suzuran_bigfox_trail"))
		var life: float = float(tr.get("life", 1.0))
		var spec: Array = g.V6_FRAMES.get(tn, [5, 12.0])
		var has_tex: bool = g.tex.get(tn) != null
		for tg in o.hw.sz.trails:
			var i := 0
			for q in tg.pts:
				var u: float = clampf(1.0 - float(q.t) / life, 0.0, 1.0)
				if has_tex:
					fx_frame(cv, g, tn, int(spec[0]), mini(int(spec[0]) - 1, int(u * int(spec[0]))), q.pos + Vector2(0, -4), g.PX, Color(1, 1, 1, 0.95))
				elif not o._fx_strip("fx_suzuran_wisp", 4, int(g.t * 8.0) + i, q.pos + Vector2(0, -6), Vector2(0.5, 0.5), 0.0, Color(1, 1, 1, 1.0 - u)):
					_S(&"seg_suzuran")._h4_flame(o, q.pos + Vector2(0, 4), 12.0 * (1.0 - 0.5 * u), 1.0 - u)
				i += 1
	if o.hw.has("sa") and not o.hw.sa.slowed.is_empty():
		var cf: Dictionary = o.B.get("attack", _ED).get("calcify", {})
		var tn2: String = str(cf.get("tex", "fx_saria_amber_spot"))
		var spec2: Array = g.V6_FRAMES.get(tn2, [4, 8.0])
		var has2: bool = g.tex.get(tn2) != null
		for s in o.hw.sa.slowed:
			var e: Dictionary = s.e
			var left: float = float(s.until) - g.t
			var age: float = g.t - float(s.t0)
			var fr: int = 0 if age < 0.12 else (1 if left > 0.4 else (2 if left > 0.2 else 3))   # 出现 → 停在中间帧 → 最后 0.4 秒淡出
			for q in 2:
				var sd: float = float(s.seed) + q * 2.1
				var off := Vector2(sin(sd) * float(e.r) * 0.55, -float(e.r) * (0.35 + 0.4 * fmod(sd * 0.7, 1.0)))
				if has2:
					fx_frame(cv, g, tn2, int(spec2[0]), fr, e.pos + off, g.PX * 0.8, Color(1, 1, 1, clampf(left / 0.4, 0.0, 1.0)))
				else:
					cv.draw_circle(e.pos + off, 2.5, Color(H4_AMBER.r * 1.5, H4_AMBER.g * 1.3, H4_AMBER.b, 0.85 * clampf(left / 0.4, 0.0, 1.0)))


static func h4_draw_floor(o) -> void:
	if o.hw.has("sg"):
		_S(&"seg_siege")._h4sg_draw_floor(o)
	if o.hw.has("sz"):
		_S(&"seg_suzuran")._h4sz_draw_floor(o)
	if o.hw.has("wd"):
		_S(&"seg_wisadel")._h4wd_draw_floor(o)
	_h4e_draw_floor(o)


## 精英化第 4 批的地面画面：塞雷娅晶柱之间一圈淡琥珀墙脚（看得出哪里挡路）
static func _h4e_draw_floor(o) -> void:
	if not o.hw.has("sa") or o.hw.sa.crystals.is_empty():
		return
	var g = o.g
	var cv = o.cv
	var cr: Dictionary = o.hw.sa.crystals
	var t: float = float(cr.t)
	var al: float = clampf(t / 0.15, 0.0, 1.0) * clampf((float(cr.life) - t) / 0.2, 0.0, 1.0)
	var posts: Array = cr.posts
	var n: int = posts.size()
	if float(cr.b.get("wall", 6.0)) < 0.0:
		return
	for k in n:
		var a2: Vector2 = posts[k]
		var b2: Vector2 = posts[(k + 1) % n]
		cv.draw_line(a2, b2, Color(H4_AMBER.r, H4_AMBER.g, H4_AMBER.b, 0.16 * al), 7.0)
		cv.draw_line(a2, b2, Color(1.6, 1.25, 0.7, (0.32 + 0.08 * sin(g.t * 8.0 + k)) * al), 1.5)


static func h4_draw_auras(o) -> void:
	if o.hw.has("sg"):
		_S(&"seg_siege")._h4sg_draw_auras(o)
	if o.hw.has("sz"):
		_S(&"seg_suzuran")._h4sz_draw_auras(o)
	if o.hw.has("sa"):
		_S(&"seg_saria")._h4sa_draw_auras(o)


# ---------------------------------------------------------------- 本段的校验

static func _h4_block(b: Dictionary, p: String, kind: String, ctx: Dictionary, tag: String) -> bool:
	if not tag in H4_TAGS:
		return false
	var errs: Array = ctx.errs
	var where_ok := {
		"shape.hammer": ["attack"], "shape.foxfire": ["attack"], "shape.cannon": ["attack"], "shape.bash": ["attack"],
		"verb.leap_slam": ["skill", "instant"], "verb.cmd_wave": ["skill", "instant"], "verb.fox_cast": ["skill", "instant"],
		"verb.cannon_exec": ["skill", "instant"], "verb.cannon_load": ["skill", "instant"], "verb.saria_heal": ["skill", "instant"], "verb.calc_field": ["skill", "instant"], "verb.amber_ring": ["skill", "instant"],
		"verb.foxlight": ["sustain"], "verb.souls": ["sustain"], "verb.guard_ring": ["sustain"], "verb.calc_orbs": ["sustain"], "verb.suit": ["sustain"],
	}
	if not kind in where_ok[tag]:
		errs.append("%s：「%s」不能放在这里（%s；只能在 %s）" % [p, tag, kind, " / ".join(where_ok[tag])])
		return true
	match tag:
		"shape.hammer":
			_num(b, "r", p, ctx, true, 1.0, 600.0)
			_num(b, "half", p, ctx, true, 0.05, PI)
			_num(b, "hit_sp", p, ctx, false, 0.0, 10.0)
			_src(b, p, ctx, true)
			for k in ["quake", "breach"]:
				if b.has(k):
					if not (b[k] is Dictionary):
						errs.append("%s.%s 必须是对象" % [p, k])
					else:
						_src(b[k], p + "." + k, ctx, true)
						_num(b[k], "mult", p + "." + k, ctx, true, 0.0, 20.0)
			if b.has("heavy") and not (b.heavy is Dictionary and b.heavy.has("cond")):
				errs.append(p + ".heavy 必须是带 cond 的对象")
			if b.has("heavy") and b.heavy is Dictionary and b.heavy.has("anim") and not (ctx.sprites is Dictionary and ctx.sprites.has(str(b.heavy.anim))):
				errs.append("%s.heavy.anim「%s」不是 sprites 里的帧条键" % [p, str(b.heavy.anim)])
			_h4e_check(b, p, ctx, tag)
		"verb.leap_slam":
			for k in ["r", "mult", "t", "dist"]:
				_num(b, k, p, ctx, true, 0.0, 1000.0)
			if not str(b.get("from", "self")) in ["self", "leader"]:
				errs.append(p + ".from 只能是 self / leader")
			_src(b, p, ctx, true)
		"verb.cmd_wave":
			for k in ["r", "dur", "mult"]:
				_num(b, k, p, ctx, true, 0.0, 1000.0)
			_src(b, p, ctx, true)
		"shape.foxfire":
			_num(b, "range", p, ctx, true, 10.0, 2000.0)
			_num(b, "shots", p, ctx, true, 1.0, 12.0)
			_num(b, "speed", p, ctx, true, 10.0, 3000.0)
			_src(b, p, ctx, true)
			if b.has("merge") and not (b.merge is Dictionary and b.merge.has("mult")):
				errs.append(p + ".merge 必须是对象 {cond, every, all, mult, spd, life, r}")
			if b.has("tip") and not (b.tip is Array and b.tip.size() == 2):
				errs.append(p + ".tip 必须是 [x, y]")
			_h4e_check(b, p, ctx, tag)
		"verb.foxlight":
			_num(b, "r", p, ctx, true, 1.0, 1000.0)
			for k in ["slow", "heal"]:
				if b.has(k) and not (b[k] is Array):
					errs.append("%s.%s 必须是数组" % [p, k])
			if b.has("hearth") and b.hearth is Dictionary:
				_src(b.hearth, p + ".hearth", ctx, true)
		"verb.fox_cast":
			_num(b, "buff", p, ctx, true, 0.0, 5.0)
			_num(b, "haze", p, ctx, false, 0.1, 60.0)
		"shape.cannon":
			_num(b, "range", p, ctx, true, 10.0, 2000.0)
			_num(b, "aoe", p, ctx, true, 1.0, 400.0)
			_src(b, p, ctx, true)
			for k in ["quake_src"]:
				if not ctx.srcs.has(str(b.get(k, ""))):
					errs.append("%s.%s「%s」没在 hit_sources 里登记" % [p, k, str(b.get(k, ""))])
			if b.has("shade") and b.shade is Dictionary:
				_src(b.shade, p + ".shade", ctx, true)
			if b.has("giant") and b.giant is Dictionary:
				_src(b.giant, p + ".giant", ctx, true)
			_h4e_check(b, p, ctx, tag)
		"verb.cannon_exec":
			_num(b, "mult", p, ctx, true, 0.0, 20.0)
			_src(b, p, ctx, true)
		"verb.cannon_load":
			_num(b, "n", p, ctx, true, 1.0, 60.0)
		"verb.souls":
			_num(b, "n", p, ctx, true, 1.0, 6.0)
			_num(b, "cd", p, ctx, not b.get("follow", false), 0.1, 60.0)
			_h4e_check(b, p, ctx, tag)
		"shape.bash":
			_num(b, "r", p, ctx, true, 1.0, 600.0)
			_src(b, p, ctx, true)
			_h4e_check(b, p, ctx, tag)
		"verb.guard_ring":
			_num(b, "r", p, ctx, true, 1.0, 400.0)
			_num(b, "every", p, ctx, true, 0.05, 10.0)
		"verb.calc_orbs":
			if not (b.get("n_by", null) is Array):
				errs.append(p + ".n_by 必须是数组 [{cond, n}]")
			_src(b, p, ctx, true)
		"verb.saria_heal":
			_num(b, "pct", p, ctx, true, 0.0, 1.0)
			if b.has("syringe") and b.syringe is Dictionary:
				_src(b.syringe, p + ".syringe", ctx, true)
		"verb.calc_field":
			_num(b, "dur", p, ctx, true, 0.1, 60.0)
			_num(b, "r", p, ctx, true, 1.0, 1000.0)
			_num(b, "slots", p, ctx, false, 0.0, 24.0)
			_num(b, "regrow", p, ctx, false, 0.5, 30.0)
			_num(b, "kb", p, ctx, false, 0.0, 600.0)
			_num(b, "stun", p, ctx, false, 0.0, 3.0)
			_num(b, "touch", p, ctx, false, 4.0, 60.0)
			if b.has("shatter") and b.shatter is Dictionary:
				_src(b.shatter, p + ".shatter", ctx, true)
		"verb.amber_ring":
			_num(b, "n", p, ctx, true, 2.0, 16.0)
			_num(b, "r", p, ctx, true, 10.0, 400.0)
			_num(b, "life", p, ctx, true, 0.1, 20.0)
			_num(b, "mult", p, ctx, true, 0.0, 20.0)
			_src(b, p, ctx, true)
		"verb.suit":
			_num(b, "seg_t", p, ctx, true, 0.1, 60.0)
			_num(b, "r", p, ctx, true, 1.0, 1000.0)
			_num(b, "mult", p, ctx, true, 0.0, 20.0)
			_h4e_check(b, p, ctx, tag)
	return true


## 精英化第 4 批的参数校验（迁移时没有）
static func _h4e_check(b: Dictionary, p: String, ctx: Dictionary, tag: String) -> void:
	var errs: Array = ctx.errs
	var subs := {"shape.hammer": ["crush"], "shape.foxfire": ["brand"], "shape.cannon": ["gift"], "shape.bash": ["calcify"], "verb.souls": ["fire"], "verb.suit": ["pillars"]}
	for k in subs.get(tag, []):
		if b.has(k) and not (b[k] is Dictionary and b[k].has("cond")):
			errs.append("%s.%s 必须是带 cond 的对象" % [p, k])
	match tag:
		"shape.hammer":
			if b.get("crush", null) is Dictionary:
				_src(b.crush, p + ".crush", ctx, true)
				_num(b.crush, "r", p + ".crush", ctx, true, 1.0, 400.0)
				_num(b.crush, "mult", p + ".crush", ctx, true, 0.0, 10.0)
				_num(b.crush, "cap", p + ".crush", ctx, false, 1.0, 12.0)
			var br = b.get("breach", null)
			if br is Dictionary and br.get("spikes", null) is Dictionary:
				_num(br.spikes, "step", p + ".breach.spikes", ctx, true, 8.0, 400.0)
		"shape.foxfire":
			if b.get("brand", null) is Dictionary:
				_num(b.brand, "value", p + ".brand", ctx, true, 0.0, 1.0)
				_num(b.brand, "dur", p + ".brand", ctx, true, 0.1, 10.0)
			var mg = b.get("merge", null)
			if mg is Dictionary and mg.has("trail"):
				if not (mg.trail is Dictionary and mg.trail.has("cond")):
					errs.append(p + ".merge.trail 必须是带 cond 的对象")
				else:
					_src(mg.trail, p + ".merge.trail", ctx, true)
					for k in ["life", "every", "mult", "r", "step"]:
						_num(mg.trail, k, p + ".merge.trail", ctx, true, 0.0, 100.0)
		"shape.cannon":
			if b.get("gift", null) is Dictionary:
				_num(b.gift, "mult", p + ".gift", ctx, true, 0.0, 10.0)
		"verb.souls":
			if b.get("fire", null) is Dictionary:
				_src(b.fire, p + ".fire", ctx, true)
				_num(b.fire, "every", p + ".fire", ctx, not b.get("follow", false), 0.1, 60.0)
				_num(b.fire, "mult", p + ".fire", ctx, true, 0.0, 10.0)
				_num(b.fire, "gap", p + ".fire", ctx, false, 0.0, 2.0)
				_num(b.fire, "spread", p + ".fire", ctx, false, 0.0, 600.0)
		"shape.bash":
			if b.get("calcify", null) is Dictionary:
				_num(b.calcify, "pct", p + ".calcify", ctx, true, 0.0, 0.9)
				_num(b.calcify, "dur", p + ".calcify", ctx, true, 0.1, 10.0)
		"verb.suit":
			if b.get("pillars", null) is Dictionary:
				var pc: Dictionary = b.pillars
				_src(pc, p + ".pillars", ctx, true)
				_num(pc, "n", p + ".pillars", ctx, true, 3.0, 16.0)
				_num(pc, "r", p + ".pillars", ctx, true, 20.0, 400.0)
				_num(pc, "life", p + ".pillars", ctx, true, 0.1, 10.0)
				_num(pc, "mult", p + ".pillars", ctx, true, 0.0, 10.0)
				_num(pc, "elite_push", p + ".pillars", ctx, false, 0.0, 1.0)

# ================================================================ docs/415：从各人段挪来的公用函数（谁都会走到，不能留在按编队加载的段里）

## （docs/415 由 seg_skalter 挪来）
## blocks 里有没有写 among 的积木（data_operator._init 查一次；没有就不记命中表）
static func e5_scan(n) -> bool:
	if n is Dictionary:
		if n.has("among"):
			return true
		for k in n:
			if e5_scan(n[k]):
				return true
	elif n is Array:
		for x in n:
			if e5_scan(x):
				return true
	return false


## （docs/415 由 seg_eyjafjalla 挪来）
## 技能剩余（data_operator.skill_active_left 转来）：喷发序列 = 剩余次数 × every；-1 = 本段不管
static func hw_active_left(o, i: int) -> float:
	if not hw_on(o):
		return -1.0
	var pu = o.hw.get("pulse", {})
	if pu is Dictionary and not pu.is_empty() and int(pu.i) == i:
		return float(int(pu.n)) * float(pu.every)
	if o.hw.has("bolts"):
		return _S(&"seg_logos")._hw3_left(o, i)
	if o.hw.has("anchor"):
		return _S(&"seg_ulpianus")._hw4_left(o, i)
	return -1.0


## （docs/415 由 seg_eyjafjalla 挪来）
## 状态条：次数型技能（status 里的 %d = 剩余发数）、喷发序列
static func hw_status_items(o) -> Array:
	var out: Array = _S(&"seg_logos").hw3_status_items(o) if o.hw.has("bolts") else []
	if o.hw.has("anchor"):
		out += _S(&"seg_ulpianus").hw4_status_items(o)
	if h3_on(o):   # 手写迁移段第 3 批
		out += h3_status_items(o)
	if h4_on(o):   # 手写迁移段第 4 批
		out += h4_status_items(o)
	var sk: Array = o.B.get("skills", [])
	for i in mini(3, sk.size()):
		var st: String = str(sk[i].get("status", ""))
		if st != "" and "%d" in st and o.ammo[i] > 0:
			out.append([st % o.ammo[i], _mf_col(sk[i].get("status_col", []), o.col())])
	return out


## （docs/415 由 seg_skadi 挪来）
## 常驻程序圈（aura_ring：挂在常驻积木上，生效期间在 at 画一圈地面椭圆）：r = attack（当前普攻半径）/ 数字；col、a（透明度）、w（线宽）、
## pulse（呼吸幅度）、hz（呼吸频率）、fill（实心底透明度）、sy（压扁，缺省 0.55）。draw_auras 调
static func hw_draw_rings(o) -> void:
	if o.pos == Vector2.INF:
		return
	var g = o.g
	for u in o._fxb:
		var e: Dictionary = o._fxb[u]
		for f in e.b.get("fx", _EA):
			if not (f is Dictionary) or not f.has("aura_ring") or not fx_on(o, f):
				continue
			var rv: Dictionary = f.aura_ring
			var r: float
			if str(rv.get("r", "attack")) == "attack":
				r = shape_radius(o, o.cur_attack())
			else:
				r = float(rv.r)
			var c: Vector2 = o.lead_pos() if str(f.get("at", "self")) == "leader" else o.pos
			var ov = f.get("off", [0, 4])
			c += Vector2(float(ov[0]), float(ov[1])) if ov is Array and ov.size() == 2 else Vector2.ZERO
			var al: float = fx_hold_alpha(f, e)
			var col: Color = _mf_col(rv.get("col", []), o.col())
			var hz: float = float(rv.get("hz", 5.0))
			var pul: float = float(rv.get("pulse", 0.1)) * sin(g.t * hz)
			o.cv.draw_set_transform(c, 0.0, Vector2(1.0, float(rv.get("sy", 0.55))))
			if float(rv.get("fill", 0.0)) > 0.0:
				o.cv.draw_circle(Vector2.ZERO, r, Color(col.r, col.g, col.b, (float(rv.fill) + pul * 0.5) * al))
			o.cv.draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(col.r, col.g, col.b, (float(rv.get("a", 0.3)) + pul) * al), float(rv.get("w", 2.0)))
			o.cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## （docs/415 由 seg_ulpianus 挪来）
## 原生动作信号（native_motion.gd 按 json native_motion.states / exits 取用，docs/108 §3.5）：
## tether.<阶段> / zip.<阶段> = 掷锚（mode zip 的掷锚归 zip），hook.<阶段> = 最后一条钩索，whirl = 甩锚；值为该阶段进度 0–1
static func hw_native_signals(o, out: Dictionary) -> void:
	var an: Dictionary = o.hw.get("anchor", {})
	if not an.is_empty() and str(an.get("phase", "")) != "":
		var fam := "zip" if str(an.phase) == "zip" or str(an.get("b", {}).get("mode", "")) == "zip" else "tether"
		out[fam + "." + str(an.phase)] = clampf(float(an.t) / maxf(float(an.dur), 0.001), 0.0, 1.0)
	var hooks: Array = o.hw.get("hooks", [])
	if not hooks.is_empty():
		var hk: Dictionary = hooks[-1]
		out["hook." + str(hk.phase)] = clampf(float(hk.t) / maxf(float(hk.dur), .001), 0.0, 1.0)
	for f in o.pfx:
		if str(f.get("kind", "")) == "whirl":
			out["whirl"] = 1.0 - float(f.life) / float(f.max)
			break


## （docs/415 由 seg_ulpianus 挪来）
## 锚在外面：不起手（hw_busy 转来）
static func hw4_busy(o) -> bool:
	return o.hw.has("anchor") and not o.hw.anchor.is_empty()


## （docs/415 由 seg_ulpianus 挪来）
## blocks.look：按 cond 常驻的画面（aura_ring 在区域层、outline 在本体后）
static func hw_draw_look(o, layer: String) -> void:
	if o.pos == Vector2.INF:
		return
	for f in o.B.get("look", _EA):
		if not (f is Dictionary) or not fx_on(o, f):
			continue
		if layer == "body" and f.has("outline"):
			hw_draw_outline(o, f)
		elif layer == "auras" and f.has("aura_ring"):
			_hw_ring_one(o, f, 1.0)


## （docs/415 由 seg_ulpianus 挪来）
static func _hw_ring_one(o, f: Dictionary, al: float) -> void:
	var g = o.g
	var rv: Dictionary = f.aura_ring
	var r: float = shape_radius(o, o.cur_attack()) if str(rv.get("r", "attack")) == "attack" else float(rv.r)
	var c: Vector2 = o.lead_pos() if str(f.get("at", "self")) == "leader" else o.pos
	var ov = f.get("off", [0, 4])
	c += Vector2(float(ov[0]), float(ov[1])) if ov is Array and ov.size() == 2 else Vector2.ZERO
	var col: Color = _mf_col(rv.get("col", []), o.col())
	var pul: float = 0.5 + 0.5 * sin(g.t * float(rv.get("hz", 5.0)))
	o.cv.draw_set_transform(c, 0.0, Vector2(1.0, float(rv.get("sy", 0.55))))
	if float(rv.get("fill", 0.0)) > 0.0:
		o.cv.draw_circle(Vector2.ZERO, r, Color(col.r, col.g, col.b, (float(rv.fill) + float(rv.get("fill_pulse", 0.0)) * pul) * al))
	o.cv.draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(col.r * float(rv.get("arc_k", 1.0)), col.g, col.b, float(rv.get("a", 0.3)) * (1.0 - float(rv.get("pulse", 0.0)) + float(rv.get("pulse", 0.0)) * pul) * al), float(rv.get("w", 2.0)))
	o.cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## （docs/415 由 seg_ulpianus 挪来）
## blocks.look 里的轮廓光（outline，draw_body 前）：当前帧贴图的白色剪影向 8 个方向偏移、染色，两圈（rings [[偏移, 透明度倍率]…]），呼吸
static func hw_draw_outline(o, f: Dictionary) -> void:
	var g = o.g
	var ol: Dictionary = f.outline
	var st: Dictionary = o.anim_state()
	if st.is_empty():
		return
	var hz: float = float(ol.get("hz", 2.5))
	var pul: float = 0.5 + 0.5 * sin(g.t * hz)
	var av = ol.get("a", [0.3, 0.2])
	var al: float = float(av[0]) + float(av[1]) * pul
	var fo: float = o.foot_off(st.tex, st.get("kind", ""))
	var sil: Dictionary = _S(&"seg_ulpianus")._hw4(o).sil
	var wt: Texture2D = sil.get(st.tex)
	if wt == null:
		wt = ArtS.white_of(st.tex)
		sil[st.tex] = wt
	var cc: Color = _mf_col(ol.get("col", []), Color(1.0, 0.45, 0.5))
	for ring in ol.get("rings", [[4.0, 0.3], [2.0, 0.9]]):
		var c := Color(cc.r, cc.g, cc.b, al * float(ring[1]))
		for i in 8:
			var off: Vector2 = Vector2.from_angle(i * TAU / 8.0) * float(ring[0])
			o.draw_sprite_at(o.pos + off + Vector2(o.foot_dx(st), 0), st.flip, c, st.frame, wt, st.hf, fo)


## （docs/415 由 seg_ulpianus 挪来）
static func hw_parse_cond(s: String) -> Dictionary:
	var neg := s.begins_with("!")
	var t := s.substr(1).strip_edges() if neg else s
	for k in ["timer", "armed"]:
		if t.begins_with(k + ":") and t.length() > k.length() + 1:
			return {"neg": neg, "k": k, "a": t.substr(k.length() + 1), "op": "", "v": 0.0}
	return {}


## （docs/415 由 seg_eyjafjalla 挪来）
## apply_status 转来：本段的状态（Boss 也吃，所以在「Boss 缺省不受」之前截下）。返回 true = 已处理
static func hw_status(o, e: Dictionary, s: Dictionary) -> bool:
	match "st." + str(s.get("st", "")):
		"st.burn":
			var dps: float = hw_basis(o, str(s.get("basis", "hit"))) * float(s.get("mult", 0.1))
			_hw2(o).burns.append({"e": e, "t": float(s.dur), "dps": dps, "ft": 0.0, "s": s})
			return true
		"st.requiem":   # 逻各斯段：安魂（直接覆盖剩余时间，同手写）
			e["requiem_v"] = float(o.base("requiem_bonus", 0.15))   # 安魂增伤读 base.requiem_bonus（10-14 起不再写死 15%）
			if o.hw.has("rq") and hw_requiem_stack(o, e, s):   # 精英化第 2 批段：叠层安魂（剜魂）
				return true
			e["requiem"] = float(s.dur)
			return true
		"st.fragile":
			if str(s.get("kind", "")) == "arts":
				var g = o.g
				var mv: float = float(e.get("melt_v", 0.0)) if float(e.get("melt_t", 0.0)) > float(g.t) else 0.0
				e["melt_t"] = maxf(float(e.get("melt_t", 0.0)), float(g.t) + float(s.dur))
				e["melt_v"] = maxf(mv, float(s.get("value", 0.08)))
				if s.has("fx"):
					fx_play(o, s.fx, e.pos, float(e.r), [e])
				if s.has("look"):   # 精英化第 2 批段：脚下裂纹（熔蚀）
					hw_melt_mark(o, e, s)
					if mv <= 0.0:   # 新挂上熔蚀：暗红火星迸一下（docs/310 §4.2，只画）
						ncue(o, {"p": e.pos, "shape": "burst", "r": float(e.r) + 14.0, "r0": float(e.r) * 0.5, "c": Color("#d2330f"), "n": 7, "life": 0.35, "tag": "熔蚀"})
			else:
				e["aura_weak"] = maxf(float(e.get("aura_weak", 0.0)), float(s.dur))
			return true
	return false


## （docs/415 由 seg_skadi 挪来）
static func hw_fx_is(f) -> bool:
	if not (f is Dictionary):
		return false
	for k in HW_FX_KINDS:
		if f.has(k):
			return true
	return false

## （docs/415 由 seg_logos 挪来）
## 攻击值（basis atk）：base(atk) × 加成 × atk_mults
static func hw_atk(o) -> float:
	var a: Dictionary = o.B.get("attack", {})
	var v: float = o.base(str(a.get("atk_key", "atk")), 0.0) * o._dmg_bonus()
	for m in a.get("atk_mults", _EA):
		if cond_true(o, m.get("cond", _ED)):
			v *= float(m.get("mult", 1.0))
	return v

## （docs/415 由 seg_logos 挪来）
## 本干员造成伤害之后（data_operator.deal_damage 转来）：链上传递
static func hw_dealt(o, e: Dictionary, dmg: float) -> void:
	var h: Dictionary = o.hw
	if not h.has("links") or h.links.is_empty() or h.link_busy or dmg <= 0.0:
		return
	var g = o.g
	var src: String = str(g.hit.get("src", ""))
	var hs: Dictionary = o.def.get("hit_sources", _ED).get(src, {})
	var keep = g.hit
	h.link_busy = true
	for lk in h.links:
		var b: Dictionary = lk.b
		if src in b.get("exclude", []) or not str(hs.get("kind", "")) in b.get("kinds", ["法术"]):
			continue
		var at: int = -1
		for i in lk.m.size():
			if is_same(lk.m[i], e):
				at = i
				break
		if at < 0:
			continue
		for i in lk.m.size():
			var q: Dictionary = lk.m[i]
			if i == at or q.dead:
				continue
			o.log_hit(str(b.get("src", "")), b.get("tags", []))
			o.deal_damage(q, dmg * float(b.get("share", 0.3)))
			lk.pulse[i] = 0.2
		lk.pulse[at] = 0.2
	h.link_busy = false
	g.hit = keep


## （docs/415 由 seg_logos 挪来）
static func hw_draw_links(o) -> void:
	var g = o.g
	var h: Dictionary = o.hw
	if not h.has("links"):
		return
	for lk in h.links:
		var b: Dictionary = lk.b
		var al: float = clampf(float(lk.t) / 0.25, 0.0, 1.0) * clampf((float(lk.dur) - float(lk.t)) / 0.12, 0.0, 1.0)
		var m: Array = lk.m
		var a0: Dictionary = m[0]
		if a0.dead:
			continue
		var pa: Vector2 = a0.pos + Vector2(0, -float(a0.r) * 0.6)
		for i in range(1, m.size()):
			var q: Dictionary = m[i]
			if q.dead:
				continue
			var pb: Vector2 = q.pos + Vector2(0, -float(q.r) * 0.6)
			var tile: String = str(b.get("tile", ""))
			if tile != "" and g.tex.get(tile) != null:
				_hw_draw_tiled(o, tile, pa, pb, g.PX, fmod(g.t * 40.0, 16.0 * g.PX), i, Color(1, 1, 1, al))
				var pl: String = str(b.get("pulse", ""))
				if pl != "" and g.tex.get(pl) != null and (float(lk.pulse.get(i, 0.0)) > 0.0 or float(lk.pulse.get(0, 0.0)) > 0.0):
					var k: float = clampf(float(lk.pulse.get(i, lk.pulse.get(0, 0.0))) / 0.2, 0.0, 1.0)
					_hw_draw_tiled(o, pl, pa, pb, g.PX, 0.0, 0, Color(1, 1, 1, al * k))
			else:
				o.cv.draw_line(pa, pb, Color(0.03, 0.03, 0.08, 0.6 * al), 3.0)
				o.cv.draw_line(pa, pb, Color(HW_PALE.r * 1.4, HW_PALE.g * 1.4, HW_PALE.b * 1.5, 0.8 * al), 1.0)
		var an: String = str(b.get("anchor", ""))
		for q in m:
			if q.dead:
				continue
			var p: Vector2 = q.pos + Vector2(0, -float(q.r) * 0.6)
			if an != "" and g.tex.get(an) != null and g.V6_FRAMES.has(an):
				var spec: Array = g.V6_FRAMES[an]
				fx_frame(o.cv, g, an, int(spec[0]), int(g.t * float(spec[1])), p, g.PX, Color(1, 1, 1, al))
			else:
				o.cv.draw_arc(p, 6.0, 0.0, TAU, 12, Color(HW_PALE.r, HW_PALE.g, HW_PALE.b, 0.8 * al), 1.5)


## （docs/415 由 seg_logos 挪来）
## 叠层安魂的头顶符文（look：[1 层, 2 层, 3 层] 帧条，n 层横排 n 枚）
static func hw_draw_runes(o) -> void:
	var g = o.g
	var h: Dictionary = o.hw
	if not h.has("rq_list") or h.rq_list.is_empty():
		return
	h.rq_list = h.rq_list.filter(func(e): return not e.dead and float(e.get("requiem", 0.0)) > 0.0)
	var rq: Dictionary = h.get("rq", {})
	var look: Array = rq.get("look", [])
	for e in h.rq_list:
		var n: int = clampi(int(e.get("requiem_n", 1)), 1, 3)
		var al: float = clampf(float(e.requiem) / 0.4, 0.0, 1.0)
		var tn: String = str(look[n - 1]) if look.size() >= n else ""
		var top: Vector2 = e.pos + Vector2(0, -float(e.r) * 2.0 - 12.0)
		for i in n:
			var p: Vector2 = top + Vector2((i - (n - 1) * 0.5) * 9.0, 0)
			if tn != "" and g.tex.get(tn) != null and g.V6_FRAMES.has(tn):
				var spec: Array = g.V6_FRAMES[tn]
				fx_frame(o.cv, g, tn, int(spec[0]), int(g.t * float(spec[1])) + i, p, g.PX, Color(1, 1, 1, al))
			else:
				o.cv.draw_rect(Rect2(p - Vector2(2, 3), Vector2(4, 6)), Color(1.3, 1.1, 0.5, 0.9 * al))


## （docs/415 由 seg_logos 挪来）
static func hw_draw_melt(o) -> void:
	var g = o.g
	var h: Dictionary = o.hw
	if not h.has("melt_list") or h.melt_list.is_empty():
		return
	h.melt_list = h.melt_list.filter(func(m): return not m.e.dead and float(m.until) > float(g.t))
	for m in h.melt_list:
		var tn: String = str(m.tn)
		var e: Dictionary = m.e
		var el: float = float(g.t) - float(m.t0)
		var left: float = float(m.until) - float(g.t)
		if tn != "" and g.tex.get(tn) != null and g.V6_FRAMES.has(tn):
			var spec: Array = g.V6_FRAMES[tn]
			var nf: int = int(spec[0])
			var fps: float = float(spec[1])
			var fr: int = mini(int(el * fps), nf / 2)
			if left < 0.3:
				fr = clampi(nf - 1 - int(left / 0.3 * (nf - 1 - nf / 2)), nf / 2, nf - 1)
			fx_frame(o.cv, g, tn, nf, fr, e.pos + Vector2(0, float(e.r) * 0.6), g.PX * clampf(float(e.r) / 10.0, 1.0, 2.2), Color(1, 1, 1, 0.9))
		else:
			o.cv.draw_set_transform(e.pos + Vector2(0, float(e.r) * 0.6), 0.0, Vector2(1.0, 0.45))
			for q in 3:
				var a: float = q * TAU / 3.0 + float(e.id) * 0.7
				o.cv.draw_arc(Vector2.ZERO, float(e.r) + 3.0, a, a + 0.8, 4, Color(0.9, 0.3, 0.1, 0.7 * clampf(left / 0.5, 0.0, 1.0)), 2.0)
			o.cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## （docs/415 由 seg_logos 挪来）
## 熔蚀：被打中的敌人脚下暗红裂纹（st.fragile kind arts 的 look 帧条：前三成出现、中段停在中间帧、最后 0.3 秒淡出）
static func hw_melt_mark(o, e: Dictionary, s: Dictionary) -> void:
	var h := _hw5(o)
	for m in h.melt_list:
		if is_same(m.e, e):
			m.until = float(e.melt_t)
			m.tn = str(s.get("look", ""))
			return
	h.melt_list.append({"e": e, "t0": float(o.g.t), "until": float(e.melt_t), "tn": str(s.get("look", ""))})
	if h.melt_list.size() > 96:
		h.melt_list.pop_front()


## （docs/415 由 seg_logos 挪来）
## mult：数字，或数组（依次乘）
static func hw_mul(v: float, m) -> float:
	if m is Array:
		for x in m:
			v *= float(x)
		return v
	return v * float(m)


## （docs/415 由 seg_logos 挪来）
const HW_PALE := Color(0.85, 0.9, 1.0)


## （docs/415 由 seg_logos 挪来）
## 沿 a→b 平铺一张横向帧条（每段一帧宽），offset 为沿方向的滚动位移；最后一段按端点裁剪
static func _hw_draw_tiled(o, tn: String, a: Vector2, b: Vector2, sc: float, offset: float, frame_off: int = 0, col := Color.WHITE, fixed := -1, fade_to_target := false, bend := 0.0) -> void:
	var g = o.g
	var tx: Texture2D = g.tex.get(tn)
	if tx == null or not g.V6_FRAMES.has(tn):
		return
	o._cv_flush()
	var cv = o.cv
	var frames: int = g.V6_FRAMES[tn][0]
	var fw: float = tx.get_width() / frames
	var fh: float = tx.get_height()
	var k: float = sc / ArtS.hires_of(tx)
	var seg: float = fw * k
	var L: float = a.distance_to(b)
	if L < 2.0:
		return
	var fr: int = (int(g.t * float(g.V6_FRAMES[tn][1])) + frame_off) % frames if fixed < 0 else fixed % frames   # fixed：停在这一帧（锁链松 / 绷直）
	var variation: float = 1.5 if tn == "fx_logos_s1_chain" and bend != 0.0 else 0.0
	cv.draw_set_transform(a + g.draw_off, (b - a).angle(), Vector2(k, k))
	var x: float = -fposmod(offset, seg)
	while x < L:
		var x0: float = maxf(x, 0.0)
		var x1: float = minf(x + seg, L)
		if x1 > x0:
			var u0: float = (x0 - x) / k
			var u1: float = (x1 - x) / k
			if fade_to_target or bend != 0.0:
				# 小段沿同一浅弧线排布，明暗按整条法术进度计算。
				var parts: int = maxi(1, ceili((x1 - x0) / (4.0 if variation > 0.0 else 8.0)))
				for j in parts:
					var lo: float = lerpf(x0, x1, float(j) / parts)
					var hi: float = lerpf(x0, x1, float(j + 1) / parts)
					var t0: float = lo / L
					var t1: float = hi / L
					var c0 := _hw_tile_curve(lo, L, bend, offset, variation)
					var c1 := _hw_tile_curve(hi, L, bend, offset, variation)
					var p0 := Vector2(lo, c0.x) / k
					var p1 := Vector2(hi, c1.x) / k
					var n0 := Vector2(-c0.y, 1).normalized() * fh / 2.0
					var n1 := Vector2(-c1.y, 1).normalized() * fh / 2.0
					var tint: Color = col
					if fade_to_target:
						tint *= Color(0.55, 0.55, 0.55, 0.55).lerp(Color(1.15, 1.15, 1.15, 1.0), smoothstep(0.0, 1.0, (t0 + t1) * 0.5))
					var uv0: float = (fw * fr + (lo - x) / k) / tx.get_width()
					var uv1: float = (fw * fr + (hi - x) / k) / tx.get_width()
					cv.draw_colored_polygon(PackedVector2Array([p0 - n0, p1 - n1, p1 + n1, p0 + n0]), tint,
						PackedVector2Array([Vector2(uv0, 0), Vector2(uv1, 0), Vector2(uv1, 1), Vector2(uv0, 1)]), tx)
			else:
				cv.draw_texture_rect_region(tx, Rect2(Vector2(x0 / k, -fh / 2.0), Vector2(u1 - u0, fh)), Rect2(fw * fr + u0, 0, u1 - u0, fh), col)
		x += seg
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## （docs/415 由 seg_logos 挪来）
static func _hw_tile_curve(x: float, length: float, bend: float, offset: float, variation: float) -> Vector2:
	var t: float = x / length
	var curve := Vector2(-4.0 * bend * t * (1.0 - t), -4.0 * bend * (1.0 - 2.0 * t) / length)
	if variation > 0.0:
		# 局部曲线随符文前进，两端衰减为零以固定手部和命中点。
		var phase: float = (x + offset) * TAU / 64.0
		var wave: float = 0.75 * sin(phase) + 0.25 * sin(phase * 0.73 + 1.2)
		var slope: float = (0.75 * cos(phase) + 0.1825 * cos(phase * 0.73 + 1.2)) * TAU / 64.0
		var envelope: float = 4.0 * t * (1.0 - t)
		curve.x += variation * envelope * wave
		curve.y += variation * (4.0 * (1.0 - 2.0 * t) * wave / length + envelope * slope)
	return curve


## （docs/415 由 seg_irene 挪来）
## 同 character.gd fx_sparks，散布用 g.vrng（纯画面）
static func _h3_vsparks(o, p: Vector2, c: Color, n: int, spd: float, life := 0.4, sz := 3.0, grav := 0.0, floor_layer := false) -> void:
	var g = o.g
	n = int(round(n * (1.0 + 0.2 * o.node_lv)))
	for k in n:
		o.fx({"kind": "spark", "pos": p, "vel": Vector2.from_angle(g.vrng.randf() * TAU) * g.vrng.randf_range(spd * 0.4, spd), "life": life * g.vrng.randf_range(0.7, 1.2),
			"col": c, "sz": sz, "drag": 2.0, "grav": grav, "floor": floor_layer})


## （docs/415 由 seg_irene 挪来）
## 普攻起手（data_operator.update：技能判定之后）：荧光先累计计时；其余同数据干员的起手（冷却、闸门、replace 帧条），间隔按 h3_attack_cd
static func h3_attack_start(o, a: Dictionary, dt: float) -> void:
	if str(a.get("shape", "")) == "umbrella":
		_S(&"seg_mizuki").h3_umbrella_start(o, a)
		return
	if str(a.get("shape", "")) == "lantern":
		_S(&"seg_lumen")._h3_lantern_start(o, a, dt)
		return
	if o.no_attack or o.cd > 0.0 or el_attack_locked(o) or (o.hw.has("hooks") and _S(&"seg_ulpianus").hw_attack_locked(o)):   # docs/415：同 hw_attack_locked 开头的返回条件
		return
	var at: Vector2 = h3_attack_aim(o, a)
	if at == Vector2.INF:
		o.cd = float(a.get("idle", 0.2))
		return
	o.cd = h3_attack_cd(o, a)
	var rp: Dictionary = o._replace_trig(o.atk_n + 1)
	var an: String = str(rp.get("anim", ""))
	if an == "" and a.has("anim"):
		an = str(a.anim)
	o.start_attack(at if a.get("turn", true) else Vector2.INF, 0.5, 0.25, an)
	if str(a.get("shape", "")) == "thrust" and o.ammo.size() > 0 and int(o.ammo[0]) > 0:   # 转平面（docs/272）：起风那一刺的蓄光，只画（只读弹药）
		_FXR.ev(o, "ir_charge", {"ang": (at - o.pos).angle()})
	_e3_windup(o)   # 精英化第 3 批：trig.on_windup（卷刃）
	if str(a.get("shape", "")) == "saw":
		_FXR.ev(o, "su_windup", {})   # 转平面（docs/268）：卷刃水纹，只画


## （docs/415 由 seg_irene 挪来）
## 普攻出手（data_operator._release）
static func h3_attack_fire(o, a: Dictionary) -> void:
	match str(a.get("shape", "")):
		"thrust":
			_S(&"seg_irene")._h3_thrust_release(o, a)
		"saw":
			_S(&"seg_specter")._h3_saw_release(o, a)
		"lantern":
			_S(&"seg_lumen")._h3_lantern_release(o, a)


## （docs/415 由 seg_irene 挪来）
## 普攻起手（data_operator.update，按住瞄准 A 类）
static func h3_attack_aim(o, a: Dictionary) -> Vector2:
	match str(a.get("shape", "")):
		"thrust":
			var L: float = _S(&"seg_irene").h3_thrust_len(o, a)
			return o.atk_point(o.nearest_enemies(1, L + float(a.get("aim_pad", 20.0)), o.pos), L)
		"saw":
			var r: float = _S(&"seg_specter").h3_saw_r(o, a)
			return o.atk_point(o.nearest_enemies(1, r + float(a.get("aim_pad", 30.0)), o.pos), r)
	return Vector2.INF


## （docs/415 由 seg_irene 挪来）
const IrVg = preload("res://scripts/characters/blocks/vis_growth.gd")   # 老近卫军之锋 #56（docs/163D）：刺击 / 环斩命中 ≥ 3 名


## （docs/415 由 seg_eyjafjalla 挪来）
static func _hw2(o) -> Dictionary:
	var h := hw_st(o)
	if not h.has("shells"):
		h.merge({"shells": [], "lobs": [], "pools": [], "burns": [], "erupts": [], "pulse": {}, "hit_r": 0.0, "pg": {}})
	return h


## （docs/415 由 seg_eyjafjalla 挪来）
static func hw_affect(o, b: Dictionary, at: Vector2) -> void:
	var c: Vector2 = _S(&"seg_hoshiguma").field_center(o, b, at)
	if c == Vector2.INF:
		return
	var rv = b.get("r", "hit")
	var r: float = float(_hw2(o).hit_r) if str(rv) == "hit" else float(rv) * o.stat(&"op_range")
	if b.get("cue") is Dictionary:   # 成长节点专属提示（docs/310 §4.2，只画）
		cue_shape(o, b.cue, c, r)
	for e in o.arc_targets(c, 0.0, PI, r):
		if e.dead:
			continue
		for s in b.get("on_hit", _EA):
			apply_status(o, e, s, c)


## （docs/415 由 seg_eyjafjalla 挪来）
## 艾雅其余特效颗粒化（10-24 用户「艾雅法拉的所有特效也需要粒子画一下」，docs/138 §14；旧开关 fx/eyja_grains 10-29 已删）：颗粒池可用时返回它，否则 null（照原画法）
static func _eg(o):
	return o.g.optical.grains if MagmaProjectile.material_on(o) else null


## （docs/415 由 seg_eyjafjalla 挪来）
## cast: instant 的技能（data_operator.update 充满当帧）：扣技力、次数型技能装填、画面 / 飘字。返回 true = 已处理
static func hw_instant(o, i: int) -> bool:
	var sk: Array = o.B.get("skills", [])
	if i < 0 or i >= sk.size() or str(sk[i].get("cast", "")) != "instant":
		return false
	var sb: Dictionary = sk[i]
	o.spend_sp(i)
	var dv = sb.get("dur", 0)
	if dv is Dictionary and dv.has("next_attacks"):
		o.load_skill_attacks(i, int(dv.next_attacks))
	if sb.has("fx"):
		_eg_fx(o, sb.fx, o.pos, 30.0)
	if str(o.id) == "eyjafjalla":
		_FXR.ev(o, "skill", {"i": i})   # 转平面（docs/259）：二重咏唱起手（cast: instant 不走 data_operator 的技能事件），只画
	o.effect_skill = i
	o._exec_list(sb.get("do", []))
	o.effect_skill = -1
	o.bind_skill_duration(i)
	return true


## （docs/415 由 seg_eyjafjalla 挪来）
## fx 列表里的白色软圆光（pfx kind glow，HDR 核心）换成一小圈火星 + 一盏短灯，其余条目照原样播
static func _eg_fx(o, list: Array, at: Vector2, r: float, ang := 0.0) -> void:
	var gr = _eg(o)
	if gr == null:
		fx_play(o, list, at, r, [], ang)
		return
	var rest: Array = []
	for e in list:
		if e is Dictionary and e.get("pfx", {}) is Dictionary and str(e.get("pfx", {}).get("kind", "")) == "glow":
			var gr_r: float = float(e.pfx.get("r", 12.0))
			var n: int = clampi(int(gr_r * 0.5), 4, 12)
			var c: Color = _mf_col(e.pfx.get("col", []), MagmaProjectile.HOT)
			var p: Vector2 = at + (Vector2(float(e.pfx.off[0]), float(e.pfx.off[1])) if e.pfx.get("off", null) is Array else Vector2.ZERO)
			for k in n:
				gr.push("fire", p, Vector2.from_angle(float(k) * TAU / float(n)), c)
			gr.light(p, gr_r * 3.5, c, float(e.pfx.get("life", 0.15)))
		else:
			rest.append(e)
	if not rest.is_empty():
		fx_play(o, rest, at, r, [], ang)


## （docs/415 由 seg_eyjafjalla 挪来）
const MagmaProjectile = preload("res://scripts/characters/magma_projectile.gd")


## （docs/415 由 seg_eyjafjalla 拆来）手写迁移段第 2 批的每帧计时：前两段（池跳伤、灼烧）是 affect / burn / pool 积木的通用部分；
## 其后的火弹拖尾 / 抛射 / 后续弹 / 喷发 / 连续喷发都只由艾雅法拉段里的函数产生：她的段没读过（或这些状态全空）就没有可做的事，不进段。顺序与原来完全一样
static func _hw2_tick(o, dt: float) -> bool:
	var g = o.g
	var h: Dictionary = o.hw
	if not h.pools.is_empty():
		for l in h.pools:   # 第一遍：持续跳伤的（手写：先铭文 / 熔岩池）
			var b: Dictionary = l.b
			if b.get("burst", false):
				continue
			l.t -= dt
			l.tick -= dt
			l.bub -= dt
			if l.tick <= 0.0 and l.t > float(b.get("tail", -INF)):
				l.tick = (l.tick + float(b.every)) if b.get("accum", false) else float(b.every)
				o.area_hit(str(b.get("src", "")), l.pos, l.r, l.dmg, 0.0, 0.0, b.get("tags", []))
			if str(b.get("look", "")) == "lava" and not b.get("weighted", false) and l.bub <= 0.0 and l.t > 0.4:   # 熔岩冒泡（画面，g.vrng）
				l.bub = 0.18
				var a: float = g.vrng.randf() * TAU
				var rr: float = g.vrng.randf() * l.r * 0.8
				o.fx({"kind": "mote", "pos": l.pos + Vector2(cos(a) * rr, sin(a) * rr * 0.55), "vel": Vector2(0, -28), "life": 0.55, "col": HW_ORANGE, "sz": 2.0})
		for l in h.pools:   # 第二遍：到时炸一次的（手写：再墓志铭）
			var b2: Dictionary = l.b
			if not b2.get("burst", false):
				continue
			l.t -= dt
			if l.t <= 0.0:
				var hs: Array = o.area_hit(str(b2.get("src", "")), l.pos, l.r, l.dmg, float(b2.get("kb", 0.0)), 0.0, b2.get("tags", []))
				_FXR.ev(o, "shape", {"src": str(b2.get("src", "")), "circle": true, "c": l.pos, "r": l.r, "es": hs, "tags": b2.get("tags", [])})   # 转平面：墓志铭大咒文爆开（fx_pxplane_lg），只画（docs/449 §10）
				if b2.has("fx"):
					fx_play(o, b2.fx, l.pos, l.r)
		h.pools = h.pools.filter(func(l): return l.t > 0.0)
	if not h.burns.is_empty():
		for bu in h.burns:
			var s: Dictionary = bu.s
			bu.t -= dt
			bu.ft -= dt
			if bu.e.dead or bu.has("x"):
				bu.t = 0.0
				continue
			if bu.ft <= 0.0 and _eg(o) != null:   # 灼烧颗粒版（docs/138 §14）：敌人身上往上飘的火星，最后 0.6 秒变稀
				bu.ft = 0.14
				for k in (2 if bu.t > 0.6 else 1):
					_eg(o).push("fire", bu.e.pos + Vector2(g.vrng.randf_range(-bu.e.r * 0.5, bu.e.r * 0.5), -bu.e.r * 0.4), Vector2.UP, HW_ORANGE)
			elif bu.ft <= 0.0:   # 火舌（画面）
				bu.ft = 0.14
				o.fx({"kind": "flame", "pos": bu.e.pos + Vector2(g.vrng.randf_range(-bu.e.r * 0.5, bu.e.r * 0.5), -bu.e.r * 0.4), "vel": Vector2(0, -20), "life": 0.3, "col": HW_ORANGE, "sz": 9.0})
			var ev: float = float(s.get("every", 0.5))
			var k: float = 1.0 / ev
			if int((bu.t + dt) * k) != int(bu.t * k):
				o.log_hit(str(s.get("src", "")), s.get("tags", []))
				o.deal_damage(bu.e, bu.dps * ev)
		h.burns = h.burns.filter(func(bu): return bu.t > 0.0)
	if h.lobs.is_empty() and h.shells.is_empty() and h.erupts.is_empty() and h.pulse.is_empty() and not _segs.has(&"seg_eyjafjalla"):
		return false
	return _S(&"seg_eyjafjalla")._hw2_tick_rest(o, dt)

## （docs/415 由 seg_eyjafjalla 挪来）
const HW_ORANGE := Color(1.0, 0.5, 0.2)

## （docs/415 由 seg_specter 挪来）
## 普攻间隔（data_operator 起手）：every ÷ 攻速，再按 cd_div / cd_mult（同手写的除乘顺序），× 局部 interval
static func h3_attack_cd(o, a: Dictionary) -> float:
	var cdv: float = float(a.get("every", 1.0)) / o.stat(&"op_aspd")
	for m in a.get("cd_div", _EA):
		if cond_true(o, m.get("cond", _ED)):
			cdv /= float(m.get("value", 1.0))
	for m in a.get("cd_mult", _EA):
		if cond_true(o, m.get("cond", _ED)):
			cdv *= float(m.get("value", 1.0))
	return cdv * float(o.loc.interval)

## 无垠回荡克雷松（结局三 自深处的一瞥）：招式按 docs/393 §11.7（18 招，淡紫 270°），范围 / 跳跃按 §12.4 / 359 §2.6。
## 整只的读法：花瓣和回声——弹是苗圃里长出来的花和打旋的花瓣；招式会隔 0.8 秒在上一个落点重放。
## 移动 = 真跳（§12.4，用户 11-25）：6 个检查点（圈半径 320）隔点跳（1→3→5→2→6→4，每跳跨度 ≥554；12-22 原 6→1 回头那跳只有 320，改顺序，docs/448 §3）：起跳 0.4 秒 → 空中 0.5 秒（抛物弧 + 4 残影，空中不可受击）→ 落地落击 r250（一幕 12%，二幕起 20%）。
## 落点眼纹提前 2.7 秒亮；跳的间隔 6 / 4.5 / 3.5（一 / 二 / 三幕），回荡段 3.0。
## 主轴「稳定」：3 台空间稳定设施（内移到 r250，避开维度回荡的六边形跑道），队长跑过（r40）启动，充能 1.0 秒（三幕 1.6）后放稳定场 r170，9 秒（三幕 7），设施冷却 11 秒；
## 平时受伤 ×0.35（数据 phys_taken / arts_taken），在稳定场里 ×1.22（stab_taken；用户 12-22 定：照意志把两档收到 3–4 倍（取 3.5；绝对值按用时不变取，按占时加权的平均 0.65 → 0.48），原 0.2 / 3.5 差 17.5 倍，docs/393 §20.4；现值以 enemies.json 为准，也可用 boss/cresson_phys_taken / arts_taken / stab_taken 覆盖，缺省 = enemies.json）。二幕被苗圃缠住的设施要 2 秒内跑过两次。
## 「回荡」段：第一条命打空后倒下 3 秒，以一半最大生命重生，招式伤害 ×1.5，设施自动轮流启动；倒下处留「花墓」。
## 招：一幕 双击 ② / 播种 ① / 花瓣风 ③ / 回荡 ④ / 萌发 ③；二幕 裂隙 ② / 无之花 ① / 回荡·双击 ② / 剪枝 ②（闪现落击 = 每次落地）；
## 三幕 阖眼 ① / 花雨 / 维度回荡 / 播种·环 ① / 眼中之园 ①；回荡段 三跳 ① / 播种·终 ① / 花墓 ③。画面全部占位。
## 11-28 表现改版（docs/393 §14.9）：主要表现 = 空间侵蚀（苗圃吃地 + 闪现落地内爆）。删萌发、花雨、常驻花瓣；花瓣风 → 苗圃蔓延；
## 回荡 → 苗圃环（地面环带外推，不再是两层弹圈）；每次落地 0.5 秒后内爆：300 内它的苗圃往落点收 40% 并合成一块；花墓改成脉动的苗圃；
## 播种 / 播种·终 / 眼中之园 / 落地铺苗圃都按簇落、相邻并块（_nursery_merge）。弹只剩苗圃边缘飘出的少量花瓣。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const CP_R := 320.0
const DEV_R := 250.0
const LAND_R := 250.0
const ORDER := [0, 2, 4, 1, 5, 3]   # 12-22：每跳隔点（554 / 640）；原 [0,2,4,1,3,5] 从 5 回 0 是相邻点（320），不合 §12.4「隔点跳」和 359 §2.6 注 2「单跳 ≥450」
# 12-22 docs/448 C2（§19 #5 落点防重叠 / §14.9 / §12.4）
const SOW_GAP := 90.0     # 播种：第 2 簇离第 1 簇任一圈的下限
const RING_GAP := 110.0   # 播种·环：队长脚下那簇离两个检查点簇的下限
const PETAL_LANE := 0.1745   # 无之花：相邻两片之间至少留的安全道（10°；中心角差 ≥ 两片半角之和 + 它，且仍 ≥40°）
const RIFT_HW := 20.0     # 裂隙裂过的地方留的苗圃带：半宽 20（宽 40）、3 秒、3%/秒（同苗圃）
const RIFT_LIFE := 3.0
const TRI_R := 265.0      # 三跳落点圈：250 → 265（相距 554 的两跳两圈合计 530 仍不重叠；三圈并集占屏稳定 ≥45%）


func _gap(e: Dictionary) -> float:
	if e.get("echo", false):
		return 3.0
	return [6.0, 4.5, 3.5][clampi(act_i(e), 0, 2)]


## 12-07 协调人审片（苗圃 25 秒后铺满、没路走）：它自己的苗圃同时最多 NURSERY_MAX 块，多了先挤掉最旧的（花墓自己结算、不在表里）
const NURSERY_MAX := 6


## ---- 逐段加难（用户 12-24「每个阶段都更难」；旋钮 boss/cresson_ramp，缺省关；docs/448 §12.6）：每进一段多一样压力，前一段的照旧
## 一幕：只加少量余波，单招单躲。二幕：余波加密，出招窗口放宽（每次闪现之间多出一招），裂隙同时裂向两个目标（原作能力「同时攻击两个目标」）。
## 三幕：再加三重闪现，进幕第一次落地就来，之后每 4 次普通闪现一次、约 20 秒（原作园丁情报「每 20 秒连换三次位置」），三次落定接剪枝；苗圃上限 7。
## （真打一局三幕只有 16 秒左右，原来等满 4 次才来，多数对局见不到）三重闪现途中照样双击（原作换位之间一直在普通攻击），伤害 ×1.2
## 回荡段：再加维度回荡（它走过的位置在重放），苗圃上限 8（原作拖久后全场变苗圃），余波最密
const RAMP_SPILL := [0.6, 0.7, 1.1, 1.2]   # 余波颗数倍率：一幕 / 二幕 / 三幕 / 回荡段
const RAMP_NURSERY := [6, 6, 7, 8]
const RAMP_TRI := 4   # 三幕每几次普通闪现接一次三重闪现
const RAMP_DMG := [1.0, 1.0, 1.2]   # 一到三幕的伤害倍率；回荡段是原作的 +50%（echo_dmg_k）。三幕最重的闪现落击 20% → 24%，仍在单发 20–35% 里


func _ramp() -> float:
	return Bal.v("boss/cresson_ramp", 0.0)


## 第几段：0 / 1 / 2 = 一到三幕，3 = 回荡段
func _stage(e: Dictionary) -> int:
	return 3 if e.get("echo", false) else clampi(act_i(e), 0, 2)


## 开了逐段加难：余波按段给（× 旋钮）；没开照旧读 boss/spill_x_cresson
func spill_x(e: Dictionary) -> float:
	var k: float = _ramp()
	return k * float(RAMP_SPILL[_stage(e)]) if k > 0.0 else super(e)


## ---- 照原作改的画面（旋钮 boss/cresson_canon，缺省关，docs/448 §12；themes/sami/mech/cresson_canon.gd 画）：这里只点名身体动作，判定、时间都不动
func _canon() -> bool:
	return Bal.v("boss/cresson_canon", 0.0) > 0.0


## 一次放完的动作：close 收进眼里 / open 撑开 / down 倒下 / rise 复起
func _act(e: Dictionary, a: String) -> void:
	if _canon():
		e["vis_act"] = a
		e["vis_t0"] = g.t


## 收拢再撑开，rel 秒后撑开；赶得上起跳就不做（身子要先合上）
func _pulse(e: Dictionary, rel: float, x := {}) -> void:
	if _canon() and float(e.blink_t) - 0.9 - g.t > rel + 0.2:
		pose(e, rel, "pulse", x)


func _nursery(e: Dictionary, p: Vector2, r: float, life: float) -> void:
	var km = kingdoms()
	if km != null:
		var mine: Array = km.list.filter(func(k): return k.kind == "nursery" and int(k.owner_id) == int(e.id) and not k.has("b"))   # 裂隙留的苗圃带（带 b）不占名额
		while mine.size() >= (int(RAMP_NURSERY[_stage(e)]) if _ramp() > 0.0 else NURSERY_MAX):
			km._remove(mine.pop_front(), false)
		var nk: Dictionary = km.add(p, r, "nursery", e, life)
		nk.dps = 0.03


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	e.cd_k = Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 12-22 docs/448 D1：出招冷却倍率（同 will.gd；缺省 1 = 现行为）
	var c: Vector2 = center(e)
	if not e.has("cps"):
		# 12-22 docs/448 D1：平时受伤改可用键调——boss/cresson_phys_taken / arts_taken（缺省 = enemies.json 现值；combat.gd 按实例读 e.phys_taken / e.arts_taken）
		var dd: Dictionary = D.ENEMIES[e.type]
		e["phys_taken"] = Bal.v("boss/" + str(e.type) + "_phys_taken", float(dd.get("phys_taken", 1.0)))
		e["arts_taken"] = Bal.v("boss/" + str(e.type) + "_arts_taken", float(dd.get("arts_taken", 1.0)))
		if _canon():
			e["fr_want"] = true   # world 记下画的是哪一格，眼和金带照着放
			e["no_glow"] = true   # 眼自己会亮，不再另点暖色光点
		e["cps"] = []
		for k in 6:
			e.cps.append(c + Vector2.from_angle(TAU * k / 6.0) * CP_R)
		e["devs"] = []
		for k in 3:
			e.devs.append({"pos": c + Vector2.from_angle(TAU * (2 * k + 1) / 6.0) * DEV_R, "cd": 0.0, "charge": -1.0, "field": 0.0, "taps": [], "auto": false})
		e["cp"] = 0
		e["ord_i"] = 0
		e["prev_pos"] = e.pos
		e.pos = e.cps[0]
		e.blink_t = g.t + 6.0
		e.next_cp = ORDER[1]
	_tick_jump(e)
	_tick_bands(e)
	_tick_implode(e)
	_tick_scissor(e)
	_tick_hex(e, dt)
	_tick_tomb(e, dt)
	_tick_devs(e)
	_tick_spill(e)
	# 空中不出招；错拍：只在两次跳点之间的「半拍」窗口出招（11-30，docs/393 §15.7）
	if _ramp() > 0.0 and not e.get("echo", false) and not e.get("coma", false):
		e.dmg_k = float(RAMP_DMG[clampi(act_i(e), 0, 2)])
	if not e.has("jump") and _offbeat(e):
		if _ramp() > 0.0 and e.has("tri_q") and not e.get("echo", false):
			e["only_mv"] = "双击"   # 三幕的三重闪现途中只出双击
		pick(e, ready, dir, dist)
		e.erase("only_mv")
	# 12-22 第三步补充 P0：星屑挪到出招之后（原来在前，出招 / 三跳起手那一帧星屑先放，复核：回荡段剩下的星屑约 95% 出在选招帧）
	_stardust(e)


## ---- 错拍（11-30 角色节奏「虚空」：主拍 = 闪现落地，招式只落在两次落地之间的半拍上，再由回荡 0.8 秒后重放 → 主拍 / 半拍 / 回声三层错开）。
## 窗口：离下一次落地还剩 gap × (0.35–0.75) 的那一段；回荡段（echo）不限。本作拟，取「无垠回荡」之名
func _offbeat(e: Dictionary) -> bool:
	if e.get("echo", false):
		return true
	var gap: float = _gap(e)
	var left: float = float(e.blink_t) - g.t
	var top := 0.75
	if _ramp() > 0.0:
		if e.has("tri_q"):
			return true   # 三幕的三重闪现途中只出双击（step 里限定），大招留给回荡段叠
		if act_i(e) >= 1:
			top = 0.9
	return left >= gap * 0.35 and left <= gap * top


## ---- 压力层「星屑」（不算招）：离队长最近的 3 块它的苗圃，每 1.6 秒（三幕 1.2）各冒 2 枚星屑，慢慢飘向队长当时的位置（90 px/秒，飞 3 秒），
## 落地前一直在场 → 苗圃越多场上星屑越多（压力来源 = 场地）。单发 3.5%（12-22 docs/448 D1 改正注释：原写 4 块 / 飞 4 秒 / 5%）；
## 间隔 ÷ boss/cresson_dens、块数 × cresson_src、每块枚数 × cresson_cnt（缺省 1）
func _stardust(e: Dictionary) -> void:
	if e.get("coma", false) or e.has("jump"):
		return
	if q_hold(e, "sd_t"):
		return   # 12-22 第三步补充 P0（§19 #3 A 档）：本招让路期间暂停计时（原来照样计时、这一对不冒，二、三幕星屑几乎删光）
	if g.t < float(e.get("sd_t", 0.0)):
		return
	e.sd_t = g.t + (1.2 if act_i(e) >= 2 else 1.6) / dens_k(e)   # 12-07 协调人审片（25 秒后紫弹 + 苗圃铺满）：回到 1.6 / 1.2 秒（11-30 曾压到 1.2 / 0.9）
	var km = kingdoms()
	if km == null:
		return
	var ns: Array = km.list.filter(func(k): return k.kind == "nursery" and int(k.owner_id) == int(e.id) and not k.has("b") and (k.pos as Vector2).distance_to(g.ppos) > 90.0)
	ns.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(g.ppos) < (y.pos as Vector2).distance_to(g.ppos))
	var i := 0
	for k in ns.slice(0, cnt_k(e, 3, "src")):   # 12-07：最近 10 块 → 3 块（场上同时约 100 枚 → 约 15 枚，读得出「从苗圃里飘出来」）
		var kp: Vector2 = k.pos
		var a: float = (g.ppos - kp).angle()
		for sd in fan_k([-0.2, 0.2], cnt_k(e, 2)):   # 12-07：每块 3 → 2 枚（一对对飘出）
			shot(e, kp + Vector2.from_angle(a + sd) * minf(float(k.r), 50.0), a + sd, 90.0, 0, 0.035, {"life": 3.0, "hold": 0.3, "turn": 0.25 if i % 2 == 0 else -0.25, "turn_until": 1.5, "no_extend": true, "lay": "星屑"}.merged({"bshape": "star4", "bR": 7.0} if _canon() else {}))   # 12-07：飞 4 → 3 秒；12-22 §19 #4 no_extend；用户 12-22 定：背景弹用小档（1 → 0），圆珠，和花瓣余波的米粒分开
		i += 1


## ---- 跳：落点眼纹提前 2.7 秒亮（落击圈 r250），落地前 0.9 秒起跳（0.4 起跳 + 0.5 空中）
func _tick_jump(e: Dictionary) -> void:
	if e.get("coma", false):
		return
	if not e.has("land_warned") and g.t >= float(e.blink_t) - 2.7:
		e.land_warned = true
		var to: Vector2 = e.cps[int(e.next_cp)]
		var pct: float = 0.12 if act_i(e) == 0 and not e.get("echo", false) else 0.20
		w_circle(e, to, LAND_R, 2.7, pct, "闪现落击" if act_i(e) >= 1 else "", {"lock": false, "mv": "闪现落击" if act_i(e) >= 1 else "落击"}.merged({"pose": false} if _canon() else {}))   # 三跳的三个落点圈（带轻震）由 _triple_go 一起画，这里只画普通落击
	if not e.has("jump") and g.t >= float(e.blink_t) - 0.9:
		e["jump"] = {"from": e.pos, "to": e.cps[int(e.next_cp)], "t0": g.t}
		_act(e, "close")
	if e.has("jump"):
		var j: Dictionary = e.jump
		var k: float = (g.t - float(j.t0) - 0.4) / 0.5
		if k >= 0.0:
			e.invuln = true
			e.pos = (j.from as Vector2).lerp(j.to, clampf(k, 0.0, 1.0))
			e["air_h"] = sin(PI * clampf(k, 0.0, 1.0)) * 120.0
		if k >= 1.0:
			_land(e)


func _land(e: Dictionary) -> void:
	var j: Dictionary = e.jump
	e.erase("jump")
	e.erase("land_warned")
	e.invuln = false
	e.air_h = 0.0
	e.prev_pos = j.from
	e["prev_cp"] = int(e.cp)   # 12-22 第三步补充 B25：上一落点（三跳选方向、下一跳避开折返用）
	e.pos = j.to
	_act(e, "open")
	e.cp = int(e.next_cp)
	e.ord_i = ORDER.find(int(e.cp))   # 12-22：按落下的点在轮转里的位置接着跳（三跳插队之后原来会接到相邻点甚至原地）
	e.next_cp = _next_cp(int(e.cp), int(e.prev_cp))
	if e.has("tri_q") and not (e.tri_q as Array).is_empty():
		e.next_cp = int(e.tri_q.pop_front())
		e.blink_t = g.t + 1.9
		e.land_warned = true   # 12-22 docs/448 B9：后两跳的落点圈 _triple_go 已一起画好（原来这里清掉 land_warned，_tick_jump 又补一个 2.7 秒普通圈，落地 0.8 秒后同一点再结算一次）
	else:
		var tri_end: bool = e.has("tri_q")
		if tri_end:
			e["tri_end"] = true   # 三跳的第 3 次落地：余波多开一层（下面 _land_spill 读完就清）
			if _ramp() > 0.0 and not e.get("echo", false):   # 三幕：三次落定后先出剪枝（选招按最久没用的先出，记成从没用过、冷却清掉）
				e.get("cds", {}).erase("剪枝")
				e.get("used_t", {})["剪枝"] = -9.0
		e.erase("tri_q")   # 三跳用完就清（原来空数组留着，之后每次落地圈都带三跳的轻震）
		e.blink_t = g.t + _gap(e)
		if e.get("echo", false) and not tri_end:
			e.echo_n = int(e.get("echo_n", 0)) + 1
			if int(e.echo_n) >= 2:
				_tri_go(e)   # 12-22 docs/448 B11：回荡段「2 普 1 三」
		elif _ramp() > 0.0 and act_i(e) >= 2 and not tri_end:
			e.echo_n = int(e.get("echo_n", 0)) + 1
			if int(e.echo_n) >= RAMP_TRI or not e.has("tri_in"):
				e["tri_in"] = true
				_tri_go(e)
	var land: Vector2 = e.pos
	if spill_x(e) > 0.0:
		_land_spill(e, e.has("tri_end"))
	e.erase("tri_end")
	later(e, 0.5, _implode.bind(e, land))
	later(e, 1.2, func():
		for k in 2:
			_nursery_merge(e, land + Vector2.from_angle(TAU * k / 2.0 + g.t) * 110.0, 60.0, 12.0))   # 12-07：落地苗圃留 20 → 12 秒


## 12-22 第三步补充 B25：下一跳 = 轮转里的下一点；正好是上一落点（三跳插队之后才会出现，A→B→A 折返）就改取离当前点同样隔点、
## 不是上一点的那个（按 +2 / −2 / 对面的顺序取第一个）。三跳后的接点因此避开 q1。
## 模拟（回荡段 2 普 1 三，18 种（起点, 上一点）× 60 跳）：折返 144 → 0 次，没有相邻跳（320），6 个点都落到
func _next_cp(cpi: int, prev: int) -> int:
	var nx: int = ORDER[(ORDER.find(cpi) + 1) % 6]
	if nx != prev:
		return nx
	for d in [2, 4, 3]:
		var c: int = (cpi + d) % 6
		if c != prev:
			return c
	return nx


## ---- 招式余波（docs/448 §8.2，协调人 12-22；缺省关，见 sami_boss.spill）：花瓣顺着线斜飞、打旋。
## 离 Boss 不到 CLEAR_R 的不出，免得一团花瓣盖住 Boss（协调人 12-22 审样片）。身子画在脚点上方，头顶那边从身子中心量
const CLEAR_R := 100.0
const BODY_UP := 39.0


func _off_boss(e: Dictionary, p: Vector2, more := 0.0) -> bool:
	return p.distance_to(e.pos) >= CLEAR_R + more and p.distance_to((e.pos as Vector2) - Vector2(0, BODY_UP)) >= CLEAR_R + more


## 一片：沿 base 出去，先往 s 侧偏 50°，0.8 秒里再卷回 base 的方向
func _petal(e: Dictionary, mv: String, p: Vector2, base: float, s: float, spd: float, tier: int, stay: float, o := {}) -> void:
	if _off_boss(e, p):
		spill(e, mv, p, base + s * 0.9, spd, tier, stay, {"turn": -s * 1.0, "turn_until": SPILL_HOLD + 0.8}.merged(o, true))


## 前后两拨不叠成一团（docs/448 §8.1）：场上的余波 [现在在哪, 0.6 秒后飞到哪]。挑位置要试好几处，先收成这一份再比，不反复扫全场的弹
const PILE_R := 55.0


func _spill_ahead() -> Array:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for s in g.ebullets:
		if s.life > 0.0 and s.has("spill"):
			var v: Vector2 = s.v0 if (s.vel as Vector2) == Vector2.ZERO else s.vel
			a.append(s.pos)
			b.append((s.pos as Vector2) + v * 0.6)
	return [a, b]


## 在 c 开一簇、往 v 飞：现在和 0.6 秒后，PILE_R 里各有几片别的余波
func _crowd(old: Array, c: Vector2, v: Vector2) -> int:
	var n := 0
	for k in 2:
		for p in old[k]:
			n += int((p as Vector2).distance_squared_to(c + v * 0.6 * float(k)) < PILE_R * PILE_R)
	return n


## 从 c 朝 a 开一簇（簇心离 c 有 r 远、速度 v）：那边挤就往两侧一点点换，都挤就挑最空的。不出圈、不朝队长、不贴着同一把的别的簇（used）。
## lim = [中线, 半宽]：只换到这个范围里的朝向，空 = 不限
func _open_dir(c: Vector2, a: float, r: float, v: float, used: Array, lim := []) -> float:
	var la: float = (g.ppos - c).angle()
	var best := a
	var bn := 1 << 30
	var old: Array = _spill_ahead()
	for d in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
		var x: float = a + d
		var u := Vector2.from_angle(x)
		if d != 0.0 and not lim.is_empty() and absf(angle_difference(float(lim[0]), x)) > float(lim[1]):
			continue
		if d != 0.0 and (not spill_in(c + u * r, 36.0) or not spill_in(c + u * (r + v * 0.6)) or absf(angle_difference(x, la)) < SPILL_FACE or used.any(func(y): return Vector2.from_angle(float(y)).distance_to(u) * r < minf(90.0, r * 1.3))):
			continue
		var n: int = _crowd(old, c + u * r, u * v)
		if n < bn:
			bn = n
			best = x
		if n == 0:
			break
	return best


## 一簇 n 片摆哪（+x 朝外）：小瓣是一小团，8 片一组；大瓣 5 片起用 BLOB_L：头 6 片窄长、像一整片花瓣，再多就散在两侧和前头，不成排。一组用完往外再接一组，不叠
const BLOB := [Vector2(0, 0), Vector2(23, 7), Vector2(7, -24), Vector2(-20, 14), Vector2(30, -20), Vector2(4, 30), Vector2(-22, -12), Vector2(27, 30)]
const BLOB_L := [Vector2(-34, 0), Vector2(-9, -14), Vector2(-7, 15), Vector2(16, -13), Vector2(18, 12), Vector2(42, 2),
	Vector2(42, -29), Vector2(56, 24), Vector2(4, -39), Vector2(71, -6), Vector2(11, 37), Vector2(-27, -36), Vector2(-15, 43), Vector2(70, -34), Vector2(86, 16),
	Vector2(32, 53), Vector2(30, -55), Vector2(96, -27), Vector2(75, 41), Vector2(112, 17), Vector2(60, -58), Vector2(-17, -61), Vector2(86, -54), Vector2(3, 69)]


func _spots(n: int, big: bool) -> Array:
	var l: bool = big and n > 4
	var sh: Array = BLOB_L if l else BLOB
	var out: Array = []
	for j in n:
		out.append((sh[j % sh.size()] as Vector2) + Vector2(172.0 if l else 76.0, 0.0) * float(j / sh.size()))
	return out


## 从一点旋出去的几簇：dirs 各簇朝向，每簇是一小团（不排成环、不排成一条臂），径向偏 35° 出去再卷回来；sw = 打旋方向。
## 刚开时几簇挨得近，飞开 0.5–1 秒后簇间空 80。返回各簇实际开出去的朝向（_open_dir 会换，lim 见那里）
func _bloom_out(e: Dictionary, mv: String, c: Vector2, dirs: Array, n: int, r0: float, r1: float, v0: float, v1: float, tier: int, stay: float, sw: float, lim := []) -> Array:
	if not spill_on(e):
		return []
	var rng: RandomNumberGenerator = g.rng_enemy
	var bs: float = 1.3 if tier >= 2 else 1.0   # 2 档的瓣大，放疏了才看得出一瓣一瓣
	var used: Array = []
	for i in dirs.size():
		var a: float = _open_dir(c, float(dirs[i]), (r0 + r1) * 0.5, (v0 + v1) * 0.5, used + dirs.slice(i + 1), lim)
		used.append(a)
		var cnt: int = n / dirs.size() + (1 if i < n % dirs.size() else 0)
		var cc: Vector2 = c + Vector2.from_angle(a) * rng.randf_range(r0, r1)
		if c == e.pos:
			cc += Vector2.from_angle(a) * BODY_UP * maxf(0.0, -sin(a))   # 朝上开的再往外挪，让开身子
		var v: float = rng.randf_range(v0, v1)
		for s in _spots(cnt, tier >= 2):
			var q: Vector2 = cc + (s as Vector2).rotated(a) * bs
			if _off_boss(e, q):
				spill(e, mv, q, a + sw * 0.6 + rng.randf_range(-0.12, 0.12), v * rng.randf_range(0.9, 1.1), tier, stay, {"turn": -sw * 0.9, "turn_until": SPILL_HOLD + 0.8})
	return used


## 三跳第二层朝哪开：第一层（ds = 实际开出去的朝向）相邻两簇之间的空当，窄的正中一处、宽的两处。
## 不往最外那簇的外侧开：那边贴着圈边，花瓣大多飞出圈。第一层只开出 1 簇时放在它朝场内（ina）的那一侧
func _between(ds: Array, ina: float) -> Array:
	var rs: Array = ds.map(func(a): return angle_difference(ina, float(a)))
	rs.sort()
	var out: Array = []
	for i in rs.size() - 1:
		var w: float = float(rs[i + 1]) - float(rs[i])
		var m: int = maxi(1, int(w / 0.72))   # 一层里相邻两簇至少隔 0.72 弧度，离第一层的簇至少一半
		for j in m:
			out.append(ina + float(rs[i]) + w * (float(j) + 0.5) / float(m))
	if out.is_empty():
		out.append(ina + (float(rs[0]) + (0.87 if float(rs[0]) < 0.0 else -0.87) if not rs.is_empty() else 0.0))
	return out


## 三跳第二层：从 p 往第一层（d1 = 实际开出去的朝向）的空当里开。嫌挤要换地方，也只在第一层最外两簇以内 0.3 弧度换，不挪到外侧去；
## 让开队长以后和上一簇隔不到 0.7 弧度的不加，颗数摊给别的簇。返回各簇实际开出去的朝向
func _tri_spill(e: Dictionary, p: Vector2, d1: Array, ina: float, sw: float) -> Array:
	if not spill_on(e):
		return []
	var rs: Array = d1.map(func(a): return angle_difference(ina, float(a)))
	var lim: Array = []
	if rs.size() > 1:
		lim = [ina + (float(rs.min()) + float(rs.max())) * 0.5, (float(rs.max()) - float(rs.min())) * 0.5 - 0.3]
	var dirs: Array = []
	for a in _between(d1, ina):
		var x: float = spill_aside(p, float(a))
		if dirs.is_empty() or absf(angle_difference(float(dirs[-1]), x)) >= 0.7:
			dirs.append(x)
	return _bloom_out(e, "三跳", p, dirs, spill_n(e, 24), 145.0, 160.0, 80.0, 120.0, 2, 2.4, sw, lim)


## 落击：从落点开 4 簇，只朝场内；一、二幕 0.8 秒后上一个落点回声一次（先留花印，朝向在留印时定）；三幕 / 回荡段落得密，不回声、在场缩到 1.6 秒。
## tri = 三跳的第 3 次落地，0.6 秒后再开一层（_tri_spill）：等第一层飞开再接上，看得清是两层。返回第一层各簇实际开出去的朝向
func _land_spill(e: Dictionary, tri: bool) -> Array:
	if not spill_on(e):
		return []
	e["land_n"] = int(e.get("land_n", 0)) + 1
	var p: Vector2 = e.pos
	var dense: bool = e.get("echo", false) or act_i(e) >= 2
	var ina: float = (center(e) - p).angle()
	var sw: float = 1.0 if int(e.ord_i) % 2 == 0 else -1.0
	var d1: Array = _bloom_out(e, "落击", p, spill_dirs(p, ina, 1.9, 4, 0.87), spill_n(e, 14), 126.0, 156.0, 95.0, 145.0, 2, 1.6 if dense else 2.2, sw)   # 簇心这么远，簇里最靠内的一片刚好在 CLEAR_R 外
	if tri:
		later(e, 0.6, func(): return _tri_spill(e, p, d1, ina, -sw))
	if dense:
		return d1
	var pp: Vector2 = e.prev_pos
	var dirs: Array = spill_dirs(pp, (center(e) - pp).angle(), 1.9, 3, 1.0)
	_mark(e, dirs.map(func(a): return [pp + Vector2.from_angle(float(a)) * 62.0, float(a) - sw * 0.6]), 0.8)
	later(e, 0.8, func(): _bloom_out(e, "落击·回声", pp, dirs.map(func(a): return spill_aside(pp, float(a))), spill_n(e, 12), 50.0, 80.0, 90.0, 125.0, 1, 2.2, -sw))
	return d1


## 花印：地上先留几片低亮花瓣，dur 秒后那里开花（mech_fx 地面层画；只画）。pts = [[点, 朝向], …]
func _mark(e: Dictionary, pts: Array, dur: float) -> void:
	if not e.has("spill_marks"):
		e["spill_marks"] = []
	e.spill_marks.append({"pts": pts, "t0": g.t, "t1": g.t + dur})


## 双击：线结算时每侧 2–3 簇花瓣剥开、再卷回顺线飞；一幕瞄队长那条 0.8 秒后回声一次（换到空着的位置，先留印，反向打旋）。
## 两条线常常只差十来度（队友就在队长旁边）：瞄队友那条离队长 <220 时只往背着队长的一侧剥，不然队长从自己那条线往外跑，正好穿过它的花瓣
func _double_spill(e: Dictionary, ww: Dictionary, lead_line: bool) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var echo: bool = e.get("echo", false)
	var a: float = float(ww.ang)
	var p0: Vector2 = ww.pos
	var p1: Vector2 = p0 + Vector2.from_angle(a) * (560.0 if echo else float(ww.len))   # 回荡段每分钟 16 次，只留近处
	var ps: Vector2 = p0 + Vector2.from_angle(a) * 30.0   # 分簇从这里起，头一簇正好在 CLEAR_R 外，不用减颗数
	var n: int = 8 if echo else (18 if act_i(e) == 0 else 16)
	var sides: Array = [1.0, -1.0]
	var off: float = (g.ppos - p0).dot(Vector2.from_angle(a).orthogonal())
	if not lead_line and absf(off) < 220.0:
		sides = [-1.0 if off >= 0.0 else 1.0]
	for q in spill_line(ps, p1, spill_n(e, n), 14.0, sides):
		_petal(e, "双击", q[0], float(q[2]), -float(q[1]), rng.randf_range(95.0, 125.0), 1, 2.0 if echo else 2.2)   # 侧 +1 在线的逆时针那边（orthogonal），往外要取负
	if echo or act_i(e) != 0 or not lead_line:
		return
	var pts: Array = spill_line(ps, p1, spill_n(e, 16), 26.0, [1.0, -1.0], 0.5 / 3.0)
	_mark(e, pts.map(func(q): return [q[0], float(q[2]) + PI + float(q[1]) * 0.9]), 0.8)   # 花印朝着花要飞的方向（同 _petal：base + s × 0.9）
	later(e, 0.8, func():
		for q in pts:
			_petal(e, "双击·回声", q[0], float(q[2]) + PI, float(q[1]), rng.randf_range(90.0, 115.0), 1, 2.2))


## 回荡：环带推过去，身后每隔约 80 留一簇，慢速切向打旋；簇心离队长 ≥120，离这道的别的簇 ≥170（簇间空 80；实在找不到才放宽到 120）。
## 从 Boss 脚下推的那道，头一簇的地方贴着它自己、开不了：从第 2 簇开始（b.sk0 = 1），颗数全分给后 5 簇
func _band_spill(e: Dictionary, b: Dictionary, fr: float) -> void:
	if not spill_on(e):
		return
	var k0: int = int(b.get("sk0", 0))
	var k: int = int(b.get("sk", k0))
	if k >= 6 or fr < 130.0 + 80.0 * float(k):
		return
	b["sk"] = k + 1
	var tot: int = spill_n(e, int(b.sn))
	var cnt: int = tot / (6 - k0) + (1 if k - k0 < tot % (6 - k0) else 0)
	var rng: RandomNumberGenerator = g.rng_enemy
	var got: Array = b.get("sp", [])
	var r: float = fr - 45.0
	var old: Array = _spill_ahead()
	for t in 40:
		var a: float = rng.randf() * TAU
		var c: Vector2 = (b.c as Vector2) + Vector2.from_angle(a) * r
		if not spill_in(c, 60.0) or c.distance_to(g.ppos) < 120.0 or not _off_boss(e, c, 40.0) or got.any(func(x): return (x as Vector2).distance_to(c) < (170.0 if t < 30 else 120.0)) or (t < 30 and _crowd(old, c, Vector2.ZERO) > 0):
			continue
		got.append(c)
		var sw: float = 1.0 if rng.randf() < 0.5 else -1.0
		var v: float = rng.randf_range(48.0, 68.0)
		for s in _spots(cnt, false):
			spill(e, "回荡", c + (s as Vector2).rotated(a), a + sw * (PI * 0.5) + rng.randf_range(-0.15, 0.15), v * rng.randf_range(0.9, 1.1), 1, 2.2, {"turn": sw * 0.9, "turn_until": 1.8})
		break
	b["sp"] = got


## 播种 / 播种·环：一圈落下，花瓣从圈沿旋着飘出去
func _sow_spill(e: Dictionary, mv: String, c: Vector2, n: int, nc: int, stay: float) -> void:
	if not spill_on(e):
		return
	var sw: float = 1.0 if g.rng_enemy.randf() < 0.5 else -1.0
	_bloom_out(e, mv, c, spill_dirs(c, (center(e) - c).angle(), 2.4, nc, 1.6), spill_n(e, n), 38.0, 52.0, 92.0, 128.0, 1, stay, sw)


## 队长躲招站的地方，余波花瓣一进去就散（docs/448 §8.1「不堵路」）：阖眼那段（起手到爆开后 2.6 秒）是开着的稳定场（r170），
## 无之花是瓣间（起手到最后一片凋落）。回荡段的场一直轮流开着、不是躲招用的，不挡。顺带清掉开完的花印
func _tick_spill(e: Dictionary) -> void:
	if e.has("spill_marks"):
		e.spill_marks = (e.spill_marks as Array).filter(func(m): return g.t < float(m.t1) + 0.3)
	if not spill_on(e):
		return
	if g.t <= float(e.get("eye_t", -1.0)):
		var fs: Array = e.get("devs", []).filter(func(d): return float(d.field) > g.t)
		var fr: float = _fk(e, "field_r", 170.0)
		if not fs.is_empty():
			spill_clear(func(b): return fs.any(func(d): return (b.pos as Vector2).distance_squared_to(d.pos) < fr * fr))
	var fl = e.get("fl_lane")
	if fl is Dictionary:
		if g.t > float(fl.until):
			e.erase("fl_lane")
		else:
			spill_clear(func(b): return _in_lane(fl, b.pos))


## 无之花的瓣间：离花心 410（最长的一片）以内、不在任何一片扇区里。fl = {c 花心, ps [[中线角, 半角, 半径], …], until 最后一片凋落}
func _in_lane(fl: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = p - (fl.c as Vector2)
	var r: float = d.length()
	return r < 410.0 and not (fl.ps as Array).any(func(x): return r < float(x[2]) and absf(angle_difference(float(x[0]), d.angle())) < float(x[1]))


## 落击 / 三跳不走招表，按落地次数记把
func spill_batch(e: Dictionary, mv: String) -> int:
	return int(e.get("land_n", 0)) if mv.begins_with("落击") or mv == "三跳" else super(e, mv)


## ---- 设施
func _tick_devs(e: Dictionary) -> void:
	var ai: int = act_i(e)
	var echo: bool = e.get("echo", false)
	var fdur: float = _fk(e, "field_t3", 7.0) if ai >= 2 else _fk(e, "field_t", 9.0)   # 12-22 docs/448 D1：场时长 / 充能 / 冷却 / 回荡段轮转都改读键（缺省 = 现值）
	var chg: float = _fk(e, "charge_t3", 1.6) if ai >= 2 else _fk(e, "charge_t", 1.0)
	for k in e.devs.size():
		var d: Dictionary = e.devs[k]
		if echo:
			d.auto = true
			var slot: int = int(g.t / _fk(e, "echo_rot", 5.0)) % 3
			d.field = g.t + 0.1 if slot == k else d.field
			continue
		if float(d.charge) > 0.0 and g.t >= float(d.charge):
			d.charge = -1.0
			d.field = g.t + fdur
			d.cd = g.t + _fk(e, "field_cd", 11.0)
		if g.t >= float(d.cd) and float(d.charge) < 0.0 and g.ppos.distance_to(d.pos) < 40.0:
			var tangled: bool = ai >= 1 and kingdoms() != null and kingdoms().inside(d.pos, ["nursery"])
			if tangled:
				var taps: Array = d.taps.filter(func(t): return g.t - float(t) < 2.0)
				if taps.is_empty() or g.t - float(taps[taps.size() - 1]) > 0.6:
					taps.append(g.t)
				d.taps = taps
				if taps.size() < 2:
					continue
				d.taps = []
			d.charge = g.t + chg
			d.cd = g.t + 99.0


## 12-22 docs/448 D1：稳定场参数读 boss/cresson_<k>（field_t / field_t3 时长、charge_t / charge_t3 充能、field_cd 冷却、field_r 半径、echo_rot 回荡段轮转；缺省 = 现值）
func _fk(e: Dictionary, k: String, dv: float) -> float:
	return Bal.v("boss/" + str(e.type) + "_" + k, dv)


func _in_field(e: Dictionary, p := Vector2.INF) -> bool:
	var q: Vector2 = e.pos if p == Vector2.INF else p
	for d in e.get("devs", []):
		if float(d.field) > g.t and q.distance_to(d.pos) < _fk(e, "field_r", 170.0):
			return true
	return false


## 平时受伤 × phys_taken / arts_taken（combat 已乘）；在稳定场里按 stab_taken 算，这里乘回差值（现值见 enemies.json，取值见 docs/393 §20.4）。
## 12-22 docs/448 D1：三个都可用键调——boss/cresson_phys_taken / arts_taken（step 写进 e，combat 按实例读）、boss/cresson_stab_taken；缺省 = enemies.json 现值。
## phys_taken 和 arts_taken 要同值：这里只除以 phys_taken，单调 arts_taken 时稳定场里的法术倍率会算错（arts 单独翻倍，场内的法术伤害也跟着翻倍；
## main 起就是这个公式，二次复核 cresson:F7，收敛前不改）。真伤没乘过 phys_taken（combat 的抗性只管物理 / 法术），所以场外 ×1.0、场内 ×3.49，也留到收敛时定（四次复核）
func base_taken(e: Dictionary) -> float:
	if not _in_field(e):
		return 1.0
	var d: Dictionary = D.ENEMIES[e.type]
	var st: float = Bal.v("boss/" + str(e.type) + "_stab_taken", float(d.get("stab_taken", 1.5)))
	return st / maxf(0.01, float(e.get("phys_taken", d.get("phys_taken", 1.0))))


## 第一条命打空：倒下 3 秒后以一半最大生命重生（回荡段）；倒下处留「花墓」
func on_lethal(e: Dictionary) -> bool:
	if e.get("echo", false):
		return false
	e.echo = true
	e.hp = 1.0
	e.coma = true
	e.invuln = true
	_act(e, "down")
	e.stun = 0.0
	e.coma_t = maxf(0.0, Bal.v("boss/pair_race", 8.0) - 3.0)
	e.revives = 0
	e.sq = []
	if e.has("jump") and (g.t - float(e.jump.t0) - 0.4) / 0.5 >= 0.0:
		# 12-22 第三步补充 B26：空中被打空（最终护盾计时到点也走这里）：先落到这一跳的落点（不内爆、不落苗圃）再倒下；
		# 原来停在半空插值处，cp / next_cp 不变，复活后第一跳从半路起跳，可能不到 450。
		# 二次复核 cresson:F1：只在真在空中（k ≥ 0）时这样落；起跳段（前 0.4 秒还站在原检查点、可受击）倒下按 d4e5 原地取消
		# （原来起跳段倒下也一帧瞬移 554–640 到落点）
		var j: Dictionary = e.jump
		e.prev_pos = j.from
		e["prev_cp"] = int(e.cp)
		e.pos = j.to
		e.cp = int(e.next_cp)
		e.ord_i = ORDER.find(int(e.cp))
		e.next_cp = _next_cp(int(e.cp), int(e.prev_cp))
		e.air_h = 0.0
	e.erase("jump")
	e.erase("land_warned")
	# 二次复核 cresson:F6：撤掉本 Boss 还没结算的落击 / 闪现落击圈（复活后落点重排，Boss 不会落到那里；原来倒地 3 秒里照样在空点落击）
	g.warns = g.warns.filter(func(w): return not (is_same(w.owner, e) and not w.get("done", false) and str(w.get("mv", "")) in ["落击", "闪现落击"]))
	e["tomb"] = {"pos": e.pos, "next": g.t + 4.5}
	# 倒下的 3 秒里没人推进它的弹：还没出发的花瓣会定在原地扣血，散掉；要回声的花印也撤（延时队列上面清了，花不会来）
	spill_clear(func(b): return int(b.get("source_id", -1)) == int(e.id) and float(b.hold) > 0.0)
	e.erase("spill_marks")
	return true


func on_revive(e: Dictionary) -> void:
	e.maxhp *= float(D.ENEMIES[e.type].get("echo_hp_frac", 0.5))
	e.hp = e.maxhp
	e.dmg_k = float(D.ENEMIES[e.type].get("echo_dmg_k", 1.5))
	e.gates = []
	e.invuln = false
	e.blink_t = g.t + 3.0
	_act(e, "rise")
	g.vfx.add_alert(e.pos + Vector2(0, -50), "回荡", col(e), 18)
	_tri_go(e)   # 12-22 docs/448 B11：回荡段一开始就是三跳（同原来复活那一帧冷却正好到），之后每 2 次普通落地一次


func moves(e: Dictionary) -> Array:
	if e.get("echo", false):
		# 12-03 §16.7：播种·终并进播种·环（落点招只留播种 / 播种·环两招）
		# 12-22 docs/448 B11：三跳不进招式表，按「2 普 1 三」由 _land / on_revive 直接起（_tri_go）
		var em: Array = [["播种·环", 10.0, 0.0, 9999.0, _sow_ring], ["双击", 4.0, 0.0, 9999.0, _double]]
		if _ramp() > 0.0:
			em.append(["维度回荡", 12.0, 0.0, 9999.0, _dim_echo])
		return em
	match act_i(e):
		0:
			return [["回荡", 9.0, 0.0, 9999.0, _echo_ring], ["播种", 8.0, 0.0, 9999.0, _sow],   # 11-28 删萌发
				["花瓣风", 6.0, 0.0, 9999.0, _petal_wind], ["双击", 4.0, 0.0, 9999.0, _double]]
		1:
			return [["无之花", 10.0, 0.0, 9999.0, _flower], ["裂隙", 8.0, 0.0, 9999.0, _rift], ["剪枝", 8.0, 0.0, 9999.0, _scissor],
				["播种", 8.0, 0.0, 9999.0, _sow]]   # 12-03 §16.7：回荡·双击删（直线第 3 招），播种补进二幕
	var m3: Array = [["阖眼", 13.0, 0.0, 9999.0, _close_eye], ["播种·环", 12.0, 0.0, 9999.0, _sow_ring],   # 11-28 删花雨
		["维度回荡", 10.0, 0.0, 9999.0, _dim_echo], ["双击", 4.0, 0.0, 9999.0, _double]]   # 12-03 §16.7：眼中之园删（落点第 3 招），双击补进三幕
	if _ramp() > 0.0:
		m3.append(["剪枝", 8.0, 0.0, 9999.0, _scissor])
	return m3 if not e.has("only_mv") else m3.filter(func(m): return m[0] == e.only_mv)


func all_moves(e: Dictionary) -> Array:
	var out: Array = []
	var keep_a: int = int(e.get("gates_passed", 0))
	var keep_e: bool = e.get("echo", false)
	for st in [[0, false], [1, false], [2, false], [2, true]]:
		e["gates_passed"] = st[0]
		e["echo"] = st[1]
		for m in moves(e):
			if not out.any(func(x): return x[0] == m[0]):
				out.append([m[0], m[1], 0.0, 9999.0, m[4]])
	e["gates_passed"] = keep_a
	e["echo"] = keep_e
	out.append(["三跳", 12.0, 0.0, 9999.0, _triple])   # 不在招式表里（规则起手），图鉴 / 演示照样列
	out.append(["花墓", 99.0, 0.0, 9999.0, _m_tomb])
	return out


## ---- 一幕
## 双击：两道花刺线（长 1000、半宽 22），一道瞄队长，一道瞄最近的队友。预警 0.7、锁定 0.43 ≥ (22 + 12) ÷ 105 + 0.1 = 0.424（12-22 四次复核：追踪 0.3 → 0.27）
func _double(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_double_from(e, e.pos, "双击", 0.14)
	return 1.0


func _double_from(e: Dictionary, p: Vector2, nm: String, pct: float) -> void:
	var a: float = (g.ppos + g.pvel.limit_length(150.0) * 0.25 - p).angle()
	var mates: Array = g.squad.ops.filter(func(o): return not o.is_leader and o.pos != Vector2.INF)
	mates.sort_custom(func(x, y): return x.pos.distance_to(p) < y.pos.distance_to(p))
	var t2: Vector2 = mates[0].pos if not mates.is_empty() else g.ppos + Vector2.from_angle(a + 1.2) * 120.0
	var w1 := w_line(e, a, 1000.0, 22.0, 0.7, pct, nm, {"track": 0.27, "lead": 0.25})
	w1.pos = p
	var w2 := w_line(e, (t2 - p).angle(), 1000.0, 22.0, 0.7, pct, "", {"lock": false, "mv": nm})
	w2.pos = p
	if spill_x(e) > 0.0:
		w1.cb = func(ww): _double_spill(e, ww, true)
		w2.cb = func(ww): _double_spill(e, ww, false)


## 播种（11-28 改）：2 簇 × 2 圈（r45，1.0 / 0.64）。每簇第一圈追踪队长 0.36 秒，第二圈落在第一圈旁 60–70 处、晚 0.2 秒；
## 落地留 6 秒苗圃，相邻的并成一块
func _sow(e: Dictionary, _dir: Vector2, _d: float) -> float:
	e["sow_ws"] = []
	for k in 2:
		later(e, 0.9 * k, _sow_one.bind(e, k == 0))
	return 2.4


## 12-22 docs/448 C2（§19 #5，同木裂冻土）：第 2 簇起手时队长离第 1 簇任一圈 < SOW_GAP，就不追踪、沿队长移动的横向挪到 ≥SOW_GAP 处；
## 每簇第二圈的方位也避开前一簇的圈（最多试 6 个方位，都不行取离得最远的）。第 1 簇照旧追踪、方位只抽一次
func _sow_one(e: Dictionary, first: bool) -> void:
	var prev: Array = (e.get("sow_ws", []) as Array).duplicate()
	var p: Vector2 = g.ppos
	var x := {"lock": first}
	if prev.all(func(ww): return (ww.pos as Vector2).distance_to(p) >= SOW_GAP):
		x.merge({"track_pos": "leader", "track": 0.36}, true)
	else:
		var side: Vector2 = (g.pvel.normalized() if g.pvel.length() > 10.0 else (g.ppos - e.pos).normalized()).orthogonal()
		for t in 6:
			var sd: float = 1.0 if t % 2 == 0 else -1.0
			var cand: Vector2 = g.combat.arena_clamp(g.ppos + side * sd * SOW_GAP * float(1 + t / 2), 90.0)
			if prev.all(func(ww): return (ww.pos as Vector2).distance_to(cand) >= SOW_GAP):
				p = cand
				break
	var w := w_circle(e, p, 45.0, 1.0, 0.12, "播种" if first else "", x.merged({"mv": "播种"}))
	w.cb = _sow_done.bind(e)
	if e.has("sow_ws"):
		e.sow_ws.append(w)
	later(e, 0.2, func():
		var p2: Vector2 = w.pos
		var best := -1.0
		for t in 6:
			var c2: Vector2 = w.pos + Vector2.from_angle(g.rng_enemy.randf() * TAU) * g.rng_enemy.randf_range(60.0, 70.0)
			var md := INF
			for ww in prev:
				md = minf(md, (ww.pos as Vector2).distance_to(c2))
			if md > best:
				best = md
				p2 = c2
			if md >= SOW_GAP:
				break
		var w2 := w_circle(e, p2, 45.0, 1.0, 0.12, "", {"lock": false, "mv": "播种"})
		w2.cb = _sow_done.bind(e)
		if e.has("sow_ws"):
			e.sow_ws.append(w2))


func _sow_done(ww: Dictionary, e: Dictionary) -> void:
	_nursery_merge(e, ww.pos, 50.0, 6.0)
	if spill_x(e) > 0.0:
		_sow_spill(e, "播种", ww.pos, 10 if act_i(e) == 0 else 12, 2, 2.2 if act_i(e) == 0 else 2.4)


## 花瓣风（11-28 改成苗圃蔓延）：身前 90°、r480 里它的苗圃 0.8 秒后一起往外长 60（封顶 150，长出来的部分就是苗圃，照样伤人）；
## 扇区里一块苗圃都没有时，改成在队长预判位置落一簇 2 圈（r50）铺出新苗圃。蔓延的每块边缘飘 4 片花瓣（短程余波）
func _petal_wind(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a: float = (g.ppos - e.pos).angle()
	var w := w_cone(e, a, PI / 4.0, 480.0, 0.8, 0.0, "花瓣风", {"track": 0.3})
	_pulse(e, 0.8)
	later(e, 0.8, func(): _petal_wind_go(e, float(w.ang)))
	return 1.6


func _petal_wind_go(e: Dictionary, a: float) -> void:
	var km = kingdoms()
	var grown := 0
	if km != null:
		for k in km.list:
			if k.kind == "nursery" and int(k.owner_id) == int(e.id) and not k.has("b") and k.pos.distance_to(e.pos) < 480.0 and absf(angle_difference((k.pos - e.pos).angle(), a)) < PI / 4.0:
				k["grow"] = {"r0": float(k.r), "r1": minf(150.0, float(k.r) + 60.0), "t0": g.t}
				grown += 1
				if grown <= 2:   # 12-07 协调人审片（场上紫弹太多）：飘花瓣的苗圃 4 → 2 块、每块 4 → 3 片
					for i in 3:
						var aa: float = (k.pos - e.pos).angle() + lerpf(-0.6, 0.6, i / 2.0)
						shot(e, k.pos + Vector2.from_angle(aa) * (float(k.r) + 50.0), aa, 120.0, 1, 0.05, {"turn": 1.0 if i % 2 == 0 else -1.0, "turn_until": 0.8, "life": 1.6, "no_extend": true})   # 12-22 §19 #4
	if grown == 0:
		var p: Vector2 = g.ppos + g.pvel.limit_length(150.0) * 0.4
		for i in 2:
			var q: Vector2 = p + Vector2.from_angle(a + PI * 0.5 * (1.0 if i == 0 else -1.0)) * 35.0
			var w := w_circle(e, q, 50.0, 0.9, 0.12, "", {"lock": false, "mv": "花瓣风"})
			w.cb = func(ww): _nursery_merge(e, ww.pos, 50.0, 8.0)


## 回荡（11-28 改成苗圃环）：一圈苗圃从落点往外推（环带宽 60，150 px/秒，推到 660），对着稳定设施的方向不长 = 出口（缺口弧长 ≥100）；
## 0.8 秒后上一个落点再推一次。环带扫过队长（不在出口里）→ 13%，每圈一次。预警 0.9 秒：落点处的圈 + 出口方向的线
func _echo_ring(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_bloom(e, e.pos, "回荡")
	var pp: Vector2 = e.get("prev_pos", e.pos)
	later(e, 0.8, _bloom.bind(e, pp, ""))
	return 1.8


## 12-03 §16.7：回荡从「找缺口」改「卡时机」——删掉对着稳定设施的出口（和意志 / 雪祀的前沿 + 找缺口撞型）。
## 环带整圈外推，躲法：起手 0.9 秒内跑进落点 r60 里（环从 60 起推，里面安全），或冲刺穿过环带；第二道回声 0.8 秒后从上一个落点再推一次
func _bloom(e: Dictionary, p: Vector2, nm: String) -> void:
	var gaps: Array = []
	w_circle(e, p, 60.0, 0.9, 0.0, nm, {"lock": nm != "", "fx": "echo_core", "mv": "回荡"})
	if not e.has("bands"):
		e["bands"] = []
	e.bands.append({"c": p, "t0": g.t + 0.9, "gaps": gaps, "hit": false, "sn": 36 if nm != "" else 30, "sk0": 1 if p.distance_to(e.pos) < 130.0 else 0})   # sn：余波颗数（第一道 / 回声，docs/448 §8.2）；sk0：从第几簇起（_band_spill）


func _band_front(b: Dictionary) -> float:
	return 60.0 + (g.t - float(b.t0)) * 150.0


func _band_gap(fr: float) -> float:
	return maxf(0.25, 50.0 / maxf(1.0, fr))   # 半个缺口角：弧长 ≥100


func _tick_bands(e: Dictionary) -> void:
	if not e.has("bands"):
		return
	var keep: Array = []
	for b in e.bands:
		if g.t < float(b.t0):
			keep.append(b)
			continue
		var fr: float = _band_front(b)
		if fr > 660.0:
			continue
		keep.append(b)
		if spill_x(e) > 0.0:
			_band_spill(e, b, fr)
		if b.hit:
			continue
		var dv: Vector2 = g.ppos - (b.c as Vector2)
		if absf(dv.length() - fr) < 30.0:
			var in_gap := false
			for ga in b.gaps:
				if absf(angle_difference(dv.angle(), float(ga))) < _band_gap(fr):
					in_gap = true
			if not in_gap:
				b.hit = true
				hit_now(e, g.ppos, 1.0, 0.13, {"mv": "回荡"})
	e.bands = keep


## 闪现内爆（11-28，docs/393 §14.9）：落地 0.5 秒后，落点 300 内它的苗圃 0.5 秒里往落点收 40%（收的过程中照样伤人），收完合成一块
## （圆心 = 面积加权、半径 = 面积相加开方，封顶 150）；每块被吸的苗圃边缘飘 2 片花瓣
func _implode(e: Dictionary, c: Vector2) -> void:
	var km = kingdoms()
	if km == null:
		return
	var ks: Array = km.list.filter(func(k): return k.kind == "nursery" and int(k.owner_id) == int(e.id) and not k.has("b") and (k.pos as Vector2).distance_to(c) < 300.0)
	if ks.is_empty():
		return
	var arr: Array = []
	for k in ks:
		arr.append({"k": k, "p0": k.pos})
		var aa: float = (c - (k.pos as Vector2)).angle() + PI
		for s2 in fan_k([-0.5, 0.5], cnt_k(e, 2)):   # 12-22 D1：每块片数 × boss/cresson_cnt
			shot(e, (k.pos as Vector2) + Vector2.from_angle(aa + s2) * float(k.r), aa + s2, 110.0, 1, 0.05, {"turn": 1.0 if s2 > 0.0 else -1.0, "turn_until": 0.6, "life": 1.4, "no_extend": true, "lay": "内爆"})   # 12-22 §19 #4；lay：每次落地都放，记来源（docs/448 A5）
	e["imp"] = {"c": c, "t0": g.t, "ks": arr}


func _tick_implode(e: Dictionary) -> void:
	# 苗圃蔓延（花瓣风）：0.8 秒长满
	var km = kingdoms()
	if km != null:
		for k in km.list:
			if k.has("grow"):
				var u: float = clampf((g.t - float(k.grow.t0)) / 0.8, 0.0, 1.0)
				k.r = lerpf(float(k.grow.r0), float(k.grow.r1), u)
				if u >= 1.0:
					k.erase("grow")
	var im = e.get("imp")
	if not (im is Dictionary) or km == null:
		return
	var u2: float = clampf((g.t - float(im.t0)) / 0.5, 0.0, 1.0)
	var live: Array = (im.ks as Array).filter(func(x): return km.list.has(x.k))
	for x in live:
		x.k.pos = (x.p0 as Vector2).lerp(im.c, 0.4 * u2)
	if u2 < 1.0:
		return
	e.erase("imp")
	if live.size() < 2:
		return
	var sa := 0.0
	var sp := Vector2.ZERO
	var life := 0.0
	for x in live:
		var a: float = float(x.k.r) * float(x.k.r)
		sa += a
		sp += (x.k.pos as Vector2) * a
		life = maxf(life, float(x.k.life) - (g.t - float(x.k.born)))
	var keep: Dictionary = live[0].k
	keep.pos = sp / sa
	keep.r = minf(150.0, sqrt(sa))
	keep.life = (g.t - float(keep.born)) + maxf(life, 4.0)
	for i in range(1, live.size()):
		km._remove(live[i].k, false)


## ---- 二幕
## 裂隙：从落点到队长，地面裂开一道闪电状折线（半宽 22，0.9 / 0.5）。
## 12-22 docs/448 C2（§14.9「裂过的地方留 3 秒苗圃（宽 40）」）：每段结算时沿线留一条苗圃带（_rift_strip）
func _rift(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var tgt: Vector2 = g.ppos + g.pvel.limit_length(150.0) * 0.3
	_rift_to(e, tgt, true)
	if _ramp() > 0.0:
		_rift_to(e, _rift_second(e, tgt), false)
	return 1.3


## 一道裂隙：5 段折线到 tgt，再直着延 300。main = 瞄队长的那道（带招名、出余波）
func _rift_to(e: Dictionary, tgt: Vector2, main: bool) -> void:
	var d: Vector2 = tgt - e.pos
	var n := 5
	var amp: float = 60.0 if _ramp() <= 0.0 else clampf(d.length() * 0.15, 15.0, 60.0)   # 队长贴得近时折幅收窄：两道都从脚下裂出去，不缠成一团
	var prev: Vector2 = e.pos
	for k in n:
		var q: Vector2 = e.pos + d * float(k + 1) / float(n) + d.orthogonal().normalized() * (amp if k % 2 == 0 else -amp) * (0.0 if k == n - 1 else 1.0)
		var w := w_line(e, (q - prev).angle(), prev.distance_to(q) + 10.0, 22.0, 0.9, 0.16, "裂隙" if k == 0 and main else "", {"lock": k == 0 and main, "mv": "裂隙"})
		w.pos = prev
		w.cb = _rift_done.bind(e, k, main)
		prev = q
	var ext := w_line(e, d.angle(), 300.0, 22.0, 0.9, 0.16, "", {"lock": false, "mv": "裂隙"})
	ext.pos = prev
	ext.cb = _rift_done.bind(e, n, main)


func _rift_done(ww: Dictionary, e: Dictionary, k: int, main: bool) -> void:
	_rift_strip(e, ww)
	if main and spill_x(e) > 0.0:
		_rift_spill(e, ww, k)


## 第二道裂向谁：和队长方向差 0.5–2.2 弧度里最接近队长的队友（两道裂隙叉开，中间留得出路）；没有这样的队友就朝场心那侧偏 0.7 弧度
func _rift_second(e: Dictionary, tgt: Vector2) -> Vector2:
	var d: Vector2 = tgt - e.pos
	var best := Vector2.INF
	var bd := 2.2
	for o in g.squad.ops:
		if o.is_leader or o.pos == Vector2.INF or (o.pos as Vector2).distance_to(e.pos) < 120.0:
			continue
		var x: float = absf(angle_difference(d.angle(), ((o.pos as Vector2) - e.pos).angle()))
		if x >= 0.5 and x < bd:
			bd = x
			best = o.pos
	if best != Vector2.INF:
		return best
	var s: float = signf(angle_difference(d.angle(), (center(e) - e.pos).angle()))
	return e.pos + Vector2.from_angle(d.angle() + (s if s != 0.0 else 1.0) * 0.7) * maxf(200.0, d.length())


## 裂隙的余波：每段裂开时往一侧剥一簇，段与段左右交替；顺着裂缝往回飘（队长多半在裂缝那头，不追着他去圈边）
func _rift_spill(e: Dictionary, ww: Dictionary, k: int) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var a: float = float(ww.ang)
	var s: float = 1.0 if k % 2 == 0 else -1.0
	var c: Vector2 = (ww.pos as Vector2) + Vector2.from_angle(a) * float(ww.len) * 0.5 + Vector2.from_angle(a).orthogonal() * s * 40.0
	for q in _spots(spill_n(e, 7), false):
		_petal(e, "裂隙", c + (q as Vector2).rotated(a), a + PI, s, rng.randf_range(90.0, 120.0), 1, 2.4)


## 苗圃带：沿结算的裂线铺 a→b 的条带苗圃（半宽 RIFT_HW、RIFT_LIFE 秒、3%/秒，同苗圃口径）。走 add_strip：
## 不占国度名额、不算 NURSERY_MAX，也不当星屑 / 花瓣风 / 内爆 / 阖眼 / 合并的源（这些都按「不带 b」筛）
func _rift_strip(e: Dictionary, ww: Dictionary) -> void:
	var km = kingdoms()
	if km == null:
		return
	var a: Vector2 = ww.pos
	km.add_strip(a, a + Vector2.from_angle(float(ww.ang)) * float(ww.len), RIFT_HW, e, RIFT_LIFE, "nursery", 0.03)


## 无之花：落点开一朵巨花（r360）：5 片花瓣是 5 个窄扇区，瓣间是安全道，按顺序凋落（0.3 秒一片）
func _flower(e: Dictionary, _dir: Vector2, _d: float) -> float:
	# 12-03 去风车（fx 录克雷松 v4：5 片等角扇形 = 规整放射）：3–4 片；第 1 片指向队长 ±15°，其余随机角，
	# 两两 ≥40° 且不正对（180° ± 25°）；各片半角 14–24°、半径 260 / 310 / 360 / 410 打乱（相差 ≥40）
	# 12-22 docs/448 C2（§19 #5）：各片半角先抽好，两片中心角差 ≥ 两片半角之和 + PETAL_LANE（且仍 ≥40°）——原来只要 ≥40°，
	# 半角 14–24° 时相邻两片最多叠 8°，瓣间安全道被吃掉。半径打乱改用 g.rng_enemy（原来 rs.shuffle() 走全局随机，同种子对不上）
	var rng: RandomNumberGenerator = g.rng_enemy
	var angs: Array = [(g.ppos - e.pos).angle() + rng.randf_range(-deg_to_rad(15.0), deg_to_rad(15.0))]
	var want: int = rng.randi_range(3, 4)
	var halfs: Array = []
	for k in want:
		halfs.append(deg_to_rad(rng.randf_range(14.0, 24.0)))
	for t in 60:
		if angs.size() >= want:
			break
		var a: float = rng.randf() * TAU
		var ha: float = halfs[angs.size()]
		var ok := true
		for j in angs.size():
			var d: float = absf(angle_difference(a, float(angs[j])))
			if d < maxf(deg_to_rad(40.0), ha + float(halfs[j]) + PETAL_LANE) or d > PI - deg_to_rad(25.0):
				ok = false
				break
		if ok:
			angs.append(a)
	var rs: Array = [260.0, 310.0, 360.0, 410.0]
	for i in range(rs.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = rs[i]
		rs[i] = rs[j]
		rs[j] = tmp
	var ps: Array = []
	var last := 0.0
	for k in angs.size():
		var w := w_cone(e, float(angs[k]), float(halfs[k]), float(rs[k]), 1.0 + 0.3 * k, 0.13, "无之花" if k == 0 else "", {"lock": k == 0})
		w.follow = false
		if k == 0:
			_pulse(e, float(w.dur), {"hold": 0.3 * (angs.size() - 1)})
		ps.append([float(angs[k]), float(halfs[k]), float(rs[k])])
		last = maxf(last, float(w.dur))   # 难度会拉长预警，按实际时长记
	if spill_x(e) > 0.0:
		e["fl_lane"] = {"c": e.pos, "ps": ps, "until": g.t + last}   # 瓣间是队长躲的路，余波不进（_tick_spill）
		later(e, last + 0.05, _flower_spill.bind(e, e.pos, ps))
	return 2.4


## 无之花的余波：最后一片凋落以后，花瓣从每片的外缘旋出去（凋落完才出，瓣间那条路一直是空的）。外缘在圈外的那几片不出，颗数摊给别的
func _flower_spill(e: Dictionary, c: Vector2, ps: Array) -> void:
	if not spill_on(e):
		return
	var ok: Array = ps.filter(func(x): return spill_in(c + Vector2.from_angle(float(x[0])) * (float(x[2]) - 20.0), 36.0))
	for i in ok.size():
		var a: float = float(ok[i][0])
		_bloom_out(e, "无之花", c + Vector2.from_angle(a) * (float(ok[i][2]) - 20.0), [a], mini(spill_n(e, 40) / ok.size(), spill_n(e, 14)), 0.0, 10.0, 85.0, 115.0, 1, 2.4, 1.0 if i % 2 == 0 else -1.0, [a, 0.9])


## 剪枝：两条长刃（640、半宽 20）从队长两侧出现，绕身后 200 处的支点像剪刀一样转着合拢（60°/秒）；往远离支点的方向跑出剪口
func _scissor(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var back: Vector2 = (g.ppos - e.pos).normalized()
	var pivot: Vector2 = g.ppos + back * 200.0
	var a0: float = (g.ppos - pivot).angle()
	for s in [-1.0, 1.0]:
		var w := w_line(e, a0 + s * deg_to_rad(60.0), 640.0, 20.0, 0.9, 0.0, "剪枝" if s < 0 else "", {"lock": s < 0, "mv": "剪枝"})
		w.pos = pivot
	_pulse(e, 0.9)
	e["scissor"] = {"pivot": pivot, "a0": a0, "t0": g.t + 0.9, "hit": false}
	return 2.2


func _tick_scissor(e: Dictionary) -> void:
	var sc = e.get("scissor")
	if not (sc is Dictionary) or g.t < float(sc.t0):
		return
	var el: float = g.t - float(sc.t0)
	if el > 1.0:
		e.erase("scissor")
		if spill_x(e) > 0.0:
			_scissor_spill(e, sc)
		return
	var half: float = deg_to_rad(60.0) * (1.0 - el)
	for s in [-1.0, 1.0]:
		var a: float = float(sc.a0) + s * half
		var b: Vector2 = sc.pivot + Vector2.from_angle(a) * 640.0
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(g.ppos, sc.pivot, b)
		if not sc.hit and q.distance_to(g.ppos) < 32.0:
			sc.hit = true
			hit_now(e, g.ppos, 1.0, 0.13, {"mv": "剪枝"})
	sc["half"] = half


## 剪枝的余波：两条刃合到底那一下，沿刃两侧剥开，背着支点飞（队长多半从支点那头跑出去）；队长离刃不到 220 就只往背着他的一侧剥
func _scissor_spill(e: Dictionary, sc: Dictionary) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var u := Vector2.from_angle(float(sc.a0))
	var off: float = (g.ppos - (sc.pivot as Vector2)).dot(u.orthogonal())
	var sides: Array = [1.0, -1.0] if absf(off) >= 220.0 else [-1.0 if off >= 0.0 else 1.0]
	for q in spill_line(sc.pivot, (sc.pivot as Vector2) + u * 640.0, spill_n(e, 40 if sides.size() == 2 else 28), 14.0, sides):
		_petal(e, "剪枝", q[0], float(q[2]), -float(q[1]), rng.randf_range(95.0, 125.0), 1, 2.4)


## ---- 三幕
## 阖眼：全场苗圃同时枯萎爆开（r90，1.2 / 0.79）；稳定场里不受影响
func _close_eye(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var km = kingdoms()
	if km == null:
		return -1.0
	var ns: Array = km.list.filter(func(k): return k.kind == "nursery" and not k.has("b"))
	if ns.is_empty():
		return -1.0
	var first := true
	for k in ns:
		w_circle(e, k.pos, 90.0, 1.2, 0.0, "阖眼" if first else "", {"lock": first, "mv": "阖眼"})
		first = false
	var pts: Array = ns.map(func(k): return k.pos)
	e["eye_t"] = g.t + 1.2 + 2.6   # 这段稳定场里不进余波（_tick_spill）
	_pulse(e, 1.2)
	later(e, 1.2, _close_eye_go.bind(e, pts))
	return 1.6


func _close_eye_go(e: Dictionary, pts: Array) -> void:
	if spill_x(e) > 0.0:
		for p in pts:
			_eye_spill(e, p)
	if _in_field(e, g.ppos):
		return
	for p in pts:
		if g.combat.ground_d(g.ppos, p) < 90.0:
			hit_now(e, p, 90.0, 0.15, {"mv": "阖眼"})
			return


## 阖眼的余波：每块苗圃爆开时旋出一簇
func _eye_spill(e: Dictionary, p: Vector2) -> void:
	if not spill_on(e):
		return
	_bloom_out(e, "阖眼", p, spill_dirs(p, (center(e) - p).angle(), 2.4, 1, 1.0), spill_n(e, 7), 55.0, 75.0, 85.0, 120.0, 1, 2.4, 1.0 if g.rng_enemy.randf() < 0.5 else -1.0)


## 维度回荡：6 个检查点连成的六边形上，花瓣串沿边绕圈（逆时针 120 px/秒），当前和上一个落点各一串
func _dim_echo(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var first := true
	for i in 6:
		var a: Vector2 = e.cps[i]
		var b: Vector2 = e.cps[(i + 1) % 6]
		var w := w_line(e, (b - a).angle(), a.distance_to(b), 18.0, 1.0, 0.0, "维度回荡" if first else "", {"lock": first, "mv": "维度回荡"})
		w.pos = a
		first = false
	_pulse(e, 1.0)
	var i0: int = int(e.cp)
	var i1: int = e.cps.find(e.get("prev_pos", e.pos))
	if i1 < 0 or i1 == i0:
		i1 = (i0 + 3) % 6   # 12-22 docs/448 B11：上一个落点不在检查点上（或同点）才放对面；原来 maxi(i1, 对面) 在 i1 比对面小时把上一个落点丢了
	e["hex"] = {"t0": g.t + 1.0, "until": g.t + 7.0, "runners": [{"s": float(i0), "hit": false}, {"s": float(i1), "hit": false}]}
	return 1.4


func _tick_hex(e: Dictionary, dt: float) -> void:
	var hx = e.get("hex")
	if not (hx is Dictionary) or g.t < float(hx.t0):
		return
	if g.t > float(hx.until):
		e.erase("hex")
		return
	var seg: float = CP_R   # 正六边形边长 = 外接圆半径
	for r in hx.runners:
		r.s = fmod(float(r.s) + 120.0 * dt / seg, 6.0)
		var i: int = int(r.s)
		var p: Vector2 = (e.cps[i] as Vector2).lerp(e.cps[(i + 1) % 6], r.s - float(i))
		r["pos"] = p
		if spill_x(e) > 0.0:
			_hex_spill(e, r, ((e.cps[(i + 1) % 6] as Vector2) - (e.cps[i] as Vector2)).angle())
		for k in 4:
			var tail: Vector2 = p - ((e.cps[(i + 1) % 6] as Vector2) - (e.cps[i] as Vector2)).normalized() * 30.0 * k
			if g.combat.ground_d(g.ppos, tail) < 20.0 and g.t >= float(r.get("cd", 0.0)):
				r.cd = g.t + 1.0
				hit_now(e, tail, 20.0, 0.12, {"mv": "维度回荡"})


## 维度回荡的余波：影子跑过的地方，每隔约 1.7 秒留一簇，切向慢飘；离队长 120 以内、已经有余波的地方不留，过一会儿再试
func _hex_spill(e: Dictionary, r: Dictionary, a: float) -> void:
	if not spill_on(e) or g.t < float(r.get("sp_t", 0.0)):
		return
	var c: Vector2 = (r.pos as Vector2) - Vector2.from_angle(a) * 110.0
	if c.distance_to(g.ppos) < 120.0 or _crowd(_spill_ahead(), c, Vector2.ZERO) > 0:
		r["sp_t"] = g.t + 0.2
		return
	r["sp_t"] = g.t + 1.7
	var rng: RandomNumberGenerator = g.rng_enemy
	var sw: float = 1.0 if rng.randf() < 0.5 else -1.0
	var v: float = rng.randf_range(48.0, 68.0)
	for s in _spots(spill_n(e, 7), false):
		if _off_boss(e, c + (s as Vector2).rotated(a)):
			spill(e, "维度回荡", c + (s as Vector2).rotated(a), a + PI + sw * 0.5 + rng.randf_range(-0.15, 0.15), v * rng.randf_range(0.9, 1.1), 1, 2.0, {"turn": sw * 0.9, "turn_until": 1.6})


## 播种·环（11-28 改，docs/393 §12.2）：不再 6 个检查点各落一圈，改成离队长最近的 2 个检查点 + 队长脚下各落一簇，
## 每簇 3 圈（r55，簇内间距 50–70、错开 0–0.25 秒）互相压住连成一片；落地变苗圃，碰到自己已有的苗圃就并进去（见 _nursery_merge）
func _sow_ring(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var rng: RandomNumberGenerator = g.rng_enemy
	var cps: Array = (e.cps as Array).duplicate()
	cps.sort_custom(func(x, y): return (x as Vector2).distance_squared_to(g.ppos) < (y as Vector2).distance_squared_to(g.ppos))
	# 12-22 docs/448 C2（§19 #5）：队长脚下那簇离两个检查点簇 < RING_GAP 就沿队长移动的横向挪开（同木裂冻土），
	# 6 个候选都不行就从最近的检查点径向推到 RING_GAP（两检查点相距 320，推开后离另一个仍 ≥210）
	var foot: Vector2 = g.ppos
	if foot.distance_to(cps[0]) < RING_GAP or foot.distance_to(cps[1]) < RING_GAP:
		var side: Vector2 = (g.pvel.normalized() if g.pvel.length() > 10.0 else (g.ppos - e.pos).normalized()).orthogonal()
		var found := false
		for t in 6:
			var sd: float = 1.0 if t % 2 == 0 else -1.0
			var cand: Vector2 = g.combat.arena_clamp(g.ppos + side * sd * RING_GAP * float(1 + t / 2), 90.0)
			if cand.distance_to(cps[0]) >= RING_GAP and cand.distance_to(cps[1]) >= RING_GAP:
				foot = cand
				found = true
				break
		if not found:
			var dv: Vector2 = g.ppos - (cps[0] as Vector2)
			foot = (cps[0] as Vector2) + (dv.normalized() if dv.length() > 1.0 else Vector2.RIGHT) * RING_GAP
	var cores: Array = [cps[0], cps[1], foot]
	var first := true
	for ci in cores.size():
		var c0: Vector2 = cores[ci]
		var a0: float = rng.randf() * TAU
		for k in 3:
			var p: Vector2 = c0 + (Vector2.ZERO if k == 0 else Vector2.from_angle(a0 + k * TAU / 3.0 + rng.randf_range(-0.4, 0.4)) * rng.randf_range(50.0, 70.0))
			var nm: String = "播种·环" if first else ""
			var lk: bool = first
			first = false
			later(e, 0.35 * ci + rng.randf_range(0.0, 0.25), func():
				var w := w_circle(e, p, 55.0, 1.0, 0.14, nm, {"lock": lk, "mv": "播种·环"})
				w.cb = func(ww):
					_nursery_merge(e, ww.pos, 55.0, 12.0)
					if spill_x(e) > 0.0:
						_sow_spill(e, "播种·环", ww.pos, 4, 1, 2.2))
	return 2.0


## 苗圃落地：离自己已有的苗圃够近（圆心距 < 两半径和的 0.8）就并成一块——圆心按面积加权、半径按面积相加（封顶 150）、寿命取长
func _nursery_merge(e: Dictionary, p: Vector2, r: float, life: float) -> void:
	var km = kingdoms()
	if km == null:
		return
	for k in km.list:
		if k.kind == "nursery" and int(k.owner_id) == int(e.id) and not k.has("b") and (k.pos as Vector2).distance_to(p) < (float(k.r) + r) * 0.8:
			var a1: float = float(k.r) * float(k.r)
			var a2: float = r * r
			k.pos = ((k.pos as Vector2) * a1 + p * a2) / (a1 + a2)
			k.r = minf(150.0, sqrt(a1 + a2))
			var left: float = float(k.life) - (g.t - float(k.born))
			if float(k.life) > 0.0 and left < life:
				k.life = float(k.life) + (life - left)
			return
	_nursery(e, p, r, life)


## ---- 回荡段
## 三跳：连跳 3 个检查点（每跳都按跳跃过程，每跳落击 r265（12-22 docs/448 C2：原 r250，同普通落击）），3 个落点开始时一起亮出（标 1 / 2 / 3，都是 15%），每点停 1.0 秒。
## 12-22 docs/448 B9 / B11：三个落点圈都由这里一次画出（原来第 1 跳走普通 0.20 圈、第 2、3 跳落地后又各补一个普通圈再结算一次）；
## 回荡段按「2 普 1 三」规则起手（_tri_go），不走招式表；_triple 只给图鉴 / 演示用（空中或落点圈已亮时放不出）
func _triple(e: Dictionary, _dir: Vector2, _d: float) -> float:
	if e.has("jump") or e.has("land_warned"):
		return -1.0
	return _triple_go(e)


func _tri_go(e: Dictionary) -> void:
	if e.has("jump") or e.get("coma", false):
		return
	e.echo_n = 0
	var q0: String = str(e.get("q_cx", ""))
	e["q_cx"] = "三跳" if quiet_on(e) else ""   # 不走招式表，同 cast 记出招上下文：三个落点圈结算后 1.5 秒都让路
	_triple_go(e)
	note_cast(e, "三跳")   # 量具记账（不走 cast）
	e["q_cx"] = q0
	e.busy_t = maxf(float(e.get("busy_t", 0.0)), g.t + 0.5)


## §19 #3 A 档让路的招（12-22 第三步补充 P0）：有弹图案或大范围的招；双击 / 裂隙 / 播种 / 花瓣风这类短预警、铺地的招不让
func quiet_moves(_e: Dictionary) -> Array:
	return ["回荡", "无之花", "剪枝", "阖眼", "播种·环", "维度回荡", "三跳"]


func _triple_go(e: Dictionary) -> float:
	var q: Array = []
	var cur: int = int(e.cp)
	for k in 3:
		cur = (cur + 2 + k) % 6
		q.append(cur)
	if int(q[0]) == int(e.get("prev_cp", -1)):
		# 12-22 第三步补充 B25：第 1 跳会折回上一落点（A→B→A）→ 整组镜像成 [cp−2, cp−5, cp−3]（跳距仍 554 / 640 / 554；只换第 1 跳会让第 1→2 跳变成相邻点 320）
		var c0: int = int(e.cp)
		q = [(c0 + 4) % 6, (c0 + 1) % 6, (c0 + 3) % 6]
	e.next_cp = q[0]
	e["tri_q"] = q.slice(1)
	# 第 1 点提前时间按圆圈锁定公式 (r + 12) / 105 + 0.1（TRI_R 265 → 2.738 秒，原 2.7 差 0.04；12-22 三次复核 docs:F3）；
	# 后两点跟着顺延，间隔 1.9 不变，起跳落地和圈结算仍对齐
	var lead: float = maxf(2.7, (TRI_R + 12.0) / 105.0 + 0.1)
	e.blink_t = g.t + lead
	e.land_warned = true   # 第 1 跳的圈也在这里画，_tick_jump 不再补普通圈
	e.move_name = "三跳"
	e.move_t = g.t
	for k in 3:
		w_circle(e, e.cps[int(q[k])], TRI_R, lead + 1.9 * k, 0.15, "三跳" if k == 0 else "", {"lock": false, "mv": "三跳", "seq_no": k + 1, "seq_show": _ramp() > 0.0 and not _canon(), "shake": 2.5, "cres_land": true}.merged({"pose": false} if _canon() else {}))   # 结算轻震（docs/429 第 6 项 C2）
	return 0.5


## 花墓（11-28 改）：第一条命倒下的地方留一朵巨花，身下一片苗圃（r120，自己结算、不占国度名额），每 3 秒往外长到 r200 再缩回（1.2 秒一个来回）；不再吐花瓣弹
func _m_tomb(e: Dictionary, _dir: Vector2, _d: float) -> float:
	e["tomb"] = {"pos": e.pos, "next": g.t}
	return 0.5


func _tick_tomb(e: Dictionary, dt: float) -> void:
	var tb = e.get("tomb")
	if not (tb is Dictionary) or e.get("coma", false):
		return
	if g.t >= float(tb.next):
		tb.next = g.t + 3.0
		tb.pulse = g.t
		if tb.get("named", false) == false:
			tb.named = true
			e.move_name = "花墓"
			e.move_t = g.t
	var u: float = (g.t - float(tb.get("pulse", -99.0))) / 1.2
	tb.r = 120.0 + 80.0 * sin(PI * u) if u >= 0.0 and u <= 1.0 else 120.0
	# 不占国度名额（BOSS_CAP 12，常驻的会被挤掉再补、来回抖）：自己按苗圃同口径结算，站在里面每秒 3% 最大生命。
	# 12-22 docs/448 B10：改成同苗圃按秒 lose_hp（原来每 0.25 秒 hit_now 一下，每下给 0.45 秒受击无敌——一半落空，站在里面约 90% 时间对弹和预警招无敌）
	if g.combat.ground_d(g.ppos, tb.pos) < float(tb.r) and g.state == g.S.PLAY:
		g.combat.lose_hp(g.max_hp * 0.03 * dt, "cresson_tomb", true)


func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.cresson_draw(e)   # 锚桩光柱稳定场（docs/401 §14）
		fxm.final_draw(e)     # 检查点符印 / 跳跃 / 紫花 / 剪枝 / 维度回荡 / 花墓（docs/401 §18）
		return
	for p in e.get("cps", []):
		cv.draw_arc(p, 16.0, 0.0, TAU, 16, Color(0.75, 0.6, 0.95, 0.3), 1.5)
	if e.has("land_warned") and e.has("cps"):
		cv.draw_circle(e.cps[int(e.next_cp)], 22.0, Color(0.78, 0.6, 1.0, 0.5))
	for d in e.get("devs", []):
		var on: bool = float(d.field) > g.t
		cv.draw_rect(Rect2(d.pos - Vector2(10, 10), Vector2(20, 20)), Color(1.0, 0.85, 0.4, 0.9) if g.t >= float(d.cd) else Color(0.5, 0.5, 0.5, 0.7))
		if on:
			cv.draw_arc(d.pos, _fk(e, "field_r", 170.0), 0.0, TAU, 48, Color(1.0, 0.9, 0.5, 0.5), 2.5)
		elif float(d.charge) > 0.0:
			cv.draw_arc(d.pos, 30.0, 0.0, TAU * clampf(1.0 - (float(d.charge) - g.t), 0.0, 1.0), 20, Color(1.0, 0.9, 0.5, 0.8), 3.0)
	var j = e.get("jump")
	if j is Dictionary:
		for k in 4:
			var u: float = clampf((g.t - float(j.t0) - 0.4) / 0.5 - 0.12 * (k + 1), 0.0, 1.0)
			var p: Vector2 = (j.from as Vector2).lerp(j.to, u) - Vector2(0, sin(PI * u) * 120.0)
			cv.draw_circle(p, 22.0, Color(0.78, 0.6, 1.0, 0.25 - 0.05 * k))
		cv.draw_circle(e.pos, 18.0, Color(0.2, 0.1, 0.3, 0.4))   # 地上投影
	for b in e.get("bands", []):   # 苗圃环（占位）
		if g.t >= float(b.t0):
			var fr: float = _band_front(b)
			cv.draw_arc(b.c, fr, 0.0, TAU, 64, Color(0.75, 0.85, 0.35, 0.45), 60.0)
			for ga in b.gaps:
				cv.draw_arc(b.c, fr, float(ga) - _band_gap(fr), float(ga) + _band_gap(fr), 8, Color(0.08, 0.06, 0.1, 0.9), 62.0)
	var sc = e.get("scissor")
	if sc is Dictionary and sc.has("half"):
		for s in [-1.0, 1.0]:
			cv.draw_line(sc.pivot, sc.pivot + Vector2.from_angle(float(sc.a0) + s * float(sc.half)) * 640.0, Color(0.85, 0.7, 1.0, 0.9), 6.0)
	var hx = e.get("hex")
	if hx is Dictionary:
		for r in hx.runners:
			if r.has("pos"):
				cv.draw_circle(r.pos, 16.0, Color(0.8, 0.6, 1.0, 0.9))
	var tb = e.get("tomb")
	if tb is Dictionary:
		cv.draw_circle(tb.pos, float(tb.get("r", 120.0)), Color(0.75, 0.85, 0.35, 0.18))
		cv.draw_circle(tb.pos, 30.0, Color(0.8, 0.55, 1.0, 0.8))


## 机器人主轴：去离他下一个（或当前）落点最近、能启动的稳定设施；被苗圃缠住的设施来回过两次；稳定场开着时站在场里
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	if e.get("echo", false) or not e.has("devs"):
		return Vector2.INF
	# 下一个落点旁有设施、离眼纹亮起还有 0.4 秒以上：先去开稳定场（设施在落击圈里，眼纹亮了就进不去）
	var nxt: Vector2 = e.cps[int(e.get("next_cp", e.cp))]
	var until_warn: float = float(e.blink_t) - 2.7 - g.t
	var fr: float = _fk(e, "field_r", 170.0)   # 12-22 docs/448 D2：同 _in_field 的场半径键（缺省 170）
	var lr: float = maxf(LAND_R, TRI_R)   # 12-22 docs/448 D2：三跳落点圈 TRI_R 比普通落击大，避让按大的算
	for d in e.devs:
		if d.pos.distance_to(nxt) < fr and until_warn > 0.4 and g.t >= float(d.cd) and float(d.charge) < 0.0 and float(d.field) < float(e.blink_t) + 1.0:
			if not (d.taps as Array).is_empty():
				return go_to(p, d.pos + Vector2(70.0 if int(g.t * 2.0) % 2 == 0 else -70.0, 0), 10.0)
			return go_to(p, d.pos, 12.0)
	var tgt: Vector2 = nxt if e.has("land_warned") else e.pos
	for d in e.devs:
		if float(d.field) > g.t and tgt.distance_to(d.pos) < fr:
			var q: Vector2 = d.pos + (tgt - d.pos) * 0.4
			if q.distance_to(tgt) < lr + 20.0 and e.has("land_warned"):
				q = tgt + (d.pos - tgt).normalized() * (lr + 30.0)   # 别站在落击圈里
			return go_to(p, q, 30.0)
	var best = null
	for d in e.devs:
		if g.t >= float(d.cd) and float(d.charge) < 0.0 and (best == null or d.pos.distance_to(tgt) < best.pos.distance_to(tgt)):
			best = d
	if best == null:
		return Vector2.INF
	if not (best.taps as Array).is_empty():
		var off: float = 70.0 if int(g.t * 2.0) % 2 == 0 else -70.0   # 缠住的设施：在点两边来回跑，0.6 秒后再踩一次
		return go_to(p, best.pos + Vector2(off, 0), 10.0)
	return go_to(p, best.pos, 12.0)


## 不理主轴：不碰稳定设施（离每台 80 以上）
func axis_ignore(e: Dictionary, p: Vector2) -> Vector2:
	for d in e.get("devs", []):
		if d.pos.distance_to(p) < 80.0:
			return (p - d.pos).normalized()
	return Vector2.INF


## 机器人危险区：苗圃环（环带前沿，出口除外）、剪枝刃、花墓苗圃
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	var hx = e.get("hex")   # 12-22 docs/448 D2：维度回荡的跑点（_tick_hex 自己 hit_now 结算，不进 g.warns）：4 个尾点 r20 + 前方 30 / 60（约 0.5 秒）
	if hx is Dictionary and g.t >= float(hx.t0) - 0.2 and e.has("cps"):
		for r in hx.runners:
			var i: int = int(r.s)
			var a: Vector2 = e.cps[i]
			var dv: Vector2 = ((e.cps[(i + 1) % 6] as Vector2) - a).normalized()
			var rp: Vector2 = r.get("pos", a.lerp(e.cps[(i + 1) % 6], float(r.s) - float(i)))
			for k in range(-2, 4):
				if (rp - dv * 30.0 * k).distance_to(q) < 20.0 + pad:
					return true
	for b in e.get("bands", []):
		if g.t < float(b.t0) - 0.3:
			continue
		var dv: Vector2 = q - (b.c as Vector2)
		var fr: float = _band_front(b) if g.t >= float(b.t0) else 60.0
		if front_hit(dv.length(), fr, 150.0, pad):
			var in_gap := false
			for ga in b.gaps:
				if absf(angle_difference(dv.angle(), float(ga))) < _band_gap(maxf(fr, dv.length())) * 0.8:
					in_gap = true
			if not in_gap:
				return true
	var sc = e.get("scissor")
	if sc is Dictionary and g.t >= float(sc.t0) - 0.2:
		var half: float = float(sc.get("half", deg_to_rad(60.0)))
		for s in [-1.0, 1.0]:
			var bb: Vector2 = sc.pivot + Vector2.from_angle(float(sc.a0) + s * half) * 640.0
			if Geometry2D.get_closest_point_to_segment(q, sc.pivot, bb).distance_to(q) < 32.0 + pad:
				return true
		var dq: Vector2 = q - (sc.pivot as Vector2)
		if dq.length() < 640.0 and absf(angle_difference(dq.angle(), float(sc.a0))) < half:
			return true   # 剪口正在合拢：站在两刃之间也危险
	var tb = e.get("tomb")
	if tb is Dictionary and g.combat.ground_d(q, tb.pos) < float(tb.get("r", 120.0)) + 80.0 + pad:
		return true
	return false

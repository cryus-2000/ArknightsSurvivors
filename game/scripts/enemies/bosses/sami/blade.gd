## “邪魔的利刃”（3:30）/ “邪魔的利刃”，游荡者（7:00）：招式按 docs/393 §11.2（11-26 改写：伤人的都是 Boss 本体，国度只做场地）+ §12.4 威慑改数。
## 原作（PRTS）：远程、攻击范围 2.4 / 2.0 格；对国度里的单位攻击倍率 250%；国度本身只让我方攻速 −50。B 站 BV1ru41157cJ 166.6–167.2 秒：本体聚暗红漩涡 → 红色斩光。
## 主轴「裂国度」不变：它沿脚印按格铺国度（12-01：利刃格 110 / r 70、游荡者格 200 / r 170；国度里的队员攻速 −50%、挨它的招 ×1.5——mech_foes.player_hit_mult）；
## 二幕起每 12 秒召 3 只染污躯壳；在国度里 / 边缘击杀让裂纹长，6 秒内碎 3 块 → 踉跄 2.5 秒、受伤 ×1.5。游荡者国度连片 220、碎一块相连的裂纹 +50%（mech_kingdom）。
## 国度里不冒刃、不爆、不扫边：所有伤害都从本体（挥刃、冲斩、引爆、从雾里钻出来斩、红漩斩光）出来。
## 招（12-02 用户定，水月框架每幕 4 招，处刑是固定节拍不占招位）：一幕 A 斩击·横扫 / C 雾中突袭 / D 黑毯·回旋 / H 定点引爆；二幕 E 追猎·冲锋 / F 国度猎斩 / A / H；游荡者把 H 换成 G 皇帝的猎杀（一幕也带），整体冷却 ×0.9。B 投刃·切雾删掉。
## （12-02 删）国度「呼吸」胀缩：原作国度静止铺地，判定和画面都按铺下时的半径。
## 11-28 表现改版（docs/393 §14.4）：主要表现 = 国度 + 斩击；常驻「碎刃」与各招的月牙弹扇 / 弹圈全部删掉，只在刀口 / 斩光尽头溅 2–3 片短程碎屑（chips）。
## A 大横斩按概念图 fm_b1 放大到 r 300，出招前先沉进国度、从黑雾里冲出来再斩（国度是出招起点）；E 改三段突进斩；D 改旋身斩 r 200。
## 位移「雾行」（12-02 并进 C 雾中突袭，不再单独每 9 秒沉一次）。
## 出招组（每幕 2）：一幕「斩爆」A→H、「突袭」C→D；二幕「追猎」E→F→A、「猎爆」E→H（游荡者一幕 A→G / C→D，二幕 E→F→A / G→F→E）。
## 画面全是占位（draw）：沉入 = 本体位置画黑影椭圆 + 露出雾面的刃尖；最终特效交 fx-declutter。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const LEAD := 0.35        # 预判秒数（落点类）
const SWEEP_R := 180.0    # A 大横斩（11-30 水月框架重排，docs/393 §15）：90° r 180，半宽 127 → 锁定 ≥1.43；远处由刀出的刃波补（飞到 620）
const SWEEP_T := 1.75     # A 预警总长（12-03 重骑士 1.5 → 1.75，原地举刃、不再冲出国度）
const CHIP_SPD := 190.0   # 刀口碎屑：短程（约 200 px）、低伤，只是余波
const GLIDE := 700.0      # 雾下黑影滑行速度
const WAVE_SPD := 220.0   # 刃波（剑气月牙）速度；hold 0.25 秒先排出弧形再飞（东方式「先显形后放」，本身就是预警）
const WAVE_PCT := 0.028   # 刃波单发（11-30 长斩波：一道一串小弹、受击无敌 0.45 秒内只扣一次；覆盖面比月牙大，6% → 4.5%）
const BEAT := [3.2, 2.4]  # 压力层「挥刃」节拍：一幕 / 二幕（11-30 长斩波后 2.4 / 1.8 → 3.2 / 2.4；水月塑路者 2.6–3.6）


## 12-02 强度（docs/393 §15.22）：中期 Boss 招式倍率 pat_x_blade 7.2 / wanderer 9.1，处刑 / 追猎名义 % 乘完都远超 40%，
## 实际每下都顶在 combat 的单发上限 40%（测试台每击均 36–38%），只降名义 % 不起作用 → 这两招按队长最大生命直接封顶到原实际的约 2/3
const HIT_EXEC := 0.31    # 处刑（原实际 ≈ 38–40%；12-02 回拉 26 → 31，§15.24）
const HIT_CHASE := 0.28   # 追猎·冲锋（12-03 起一记重冲，原三段 + 收尾横斩）（原实际 ≈ 36%；12-02 回拉 24 → 28）

func _hpcap(w: Dictionary, k: float) -> void:
	w.dmg = minf(float(w.dmg), k * g.max_hp)


func _wand(e: Dictionary) -> bool:
	return e.type == "wanderer"


func _kr(e: Dictionary) -> float:
	return 170.0 if _wand(e) else 70.0   # 12-01 协调人（393 §15.15）：游荡者国度面积再大一倍（120 → 170，面积 ×2）   # 11-30 角色节奏（docs/393 §15.6）：游荡者国度 r 90 → 120（PRTS：在更大范围生成国度）


## 队长 s 秒后的位置（冲刺速度按步行 1.5 倍封顶，同 telegraph 的 lead）
func _pred(s: float) -> Vector2:
	return g.combat.arena_clamp(g.ppos + g.pvel.limit_length(float(g.speed) * 1.5) * s, 60.0)


func _fwd(e: Dictionary) -> Vector2:
	if g.pvel.length() > 20.0:
		return g.pvel.normalized()
	var d: Vector2 = g.ppos - e.pos
	return d.normalized() if d.length() > 1.0 else Vector2.RIGHT


func _sunk(e: Dictionary) -> bool:
	return float(e.get("sunk_until", 0.0)) > g.t


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	e.cd_k = (1.5 if _wand(e) else 1.3) * Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 11-26 中期加强：出招间隔倍率
	var km = kingdoms()
	if km != null and not _sunk(e):
		_footprint(e, km)
	if act_i(e) >= 1 and g.t >= float(e.get("call_t", 0.0)):
		e.call_t = g.t + 12.0
		summon(e, "husk", 3, 70.0)
	_glide(e, dt)
	_leap(e)
	_ents(e, dt, km)
	_trim_cover(e, km)
	_beat(e, km)
	_hounds(e)
	_spread(e, dt)
	_shades(e, km, dt)
	_danmaku(e, km)
	_group_pick(e, ready, dir, dist)


## ---- 国度总覆盖封顶（12-02 协调人：v10 国度铺成十字 / 米字长臂、横贯半屏）：它自己的国度（脚印 / 引爆 / 猎杀铺的都算）并集面积
## 超过一屏（1280×720）的 1/4 就从最旧的删起。并集按 40 px 格点估（每块只扫自己包围盒里的格，12 块约 900 次距离判断），只在块数变了时重算
const COVER_K := 0.25
const COVER_STEP := 40.0

## 12-02 用户批（docs/393 §15.25）：它铺的国度（脚印 / 追猎路径 / 定点引爆 / 皇帝的猎杀）不再按时间消散，一直留着；只在三种情况下移除：
## 并集超 1/4 屏从最旧挤掉、裂纹满碎（照旧）、Boss 倒下全散（mech_foes → km.clear_owner）。
## 已到上限（12 块或 1/4 屏）时，新块离某块旧块够近（中心距 < 两块半径和 × 0.85，相邻格都算）就「并进」那块、不新铺，
## 避免一边铺一边挤、读成一闪一闪；离得远时：脚印 / 追猎路径（evict = false）不铺，定点引爆 / 皇帝的猎杀（招式落点）才挤最旧的。返回的地块带 _new = true 表示真的新铺了（调用方读完删掉）
const MERGE_K := 0.85
const FAR_EVICT := 700.0   # 屏宽 1280 的一半多一点：队长看不到的旧块

func _kadd(e: Dictionary, km, p: Vector2, r: float, evict := true) -> Dictionary:
	var mine: Array = _mine(e, km)
	var budget: float = 1280.0 * 720.0 * COVER_K
	var full: bool = mine.size() >= 12 or _cover(mine + [{"pos": p, "r": r}]) > budget
	if full:
		var best: Dictionary = {}
		var bd := INF
		for k in mine:
			var d: float = (k.pos as Vector2).distance_to(p) - (float(k.r) + r) * MERGE_K
			if d < bd:
				bd = d
				best = k
		if not best.is_empty() and bd < 0.0:
			e["k_merge"] = int(e.get("k_merge", 0)) + 1
			return best
		# 脚印 / 追猎路径（evict = false）：只挤屏外的旧块（离队长 > 700，看不见挤掉，不闪），屏内全在就不铺；定点引爆 / 皇帝的猎杀照挤最旧的
		var old: Dictionary = mine[0]
		if not evict:
			old = {}
			for k in mine:
				if (k.pos as Vector2).distance_to(g.ppos) > FAR_EVICT:
					old = k
					break
			if old.is_empty():
				return {}
		if mine.size() >= 12 or not evict:
			km._remove(old, false)
			e["k_evict"] = int(e.get("k_evict", 0)) + 1
	var k2: Dictionary = km.add(p, r, "boss", e, -1.0)
	k2["_new"] = true
	return k2


func _trim_cover(e: Dictionary, km) -> void:
	if km == null:
		return
	var mine: Array = _mine(e, km)
	if mine.size() == int(e.get("cov_n", -1)) and (mine.is_empty() or is_same(mine[mine.size() - 1], e.get("cov_last"))):
		return
	var budget: float = 1280.0 * 720.0 * COVER_K
	while mine.size() > 1 and _cover(mine) > budget:
		km._remove(mine[0], false)
		mine.remove_at(0)
		e["k_evict"] = int(e.get("k_evict", 0)) + 1
	e.cov_n = mine.size()
	e.cov_last = mine[mine.size() - 1] if not mine.is_empty() else null


func _cover(ks: Array) -> float:
	var seen := {}
	for k in ks:
		var c: Vector2 = k.pos
		var r: float = float(k.r)
		for ix in range(floori((c.x - r) / COVER_STEP), floori((c.x + r) / COVER_STEP) + 1):
			for iy in range(floori((c.y - r) / COVER_STEP), floori((c.y + r) / COVER_STEP) + 1):
				var q := Vector2((float(ix) + 0.5) * COVER_STEP, (float(iy) + 0.5) * COVER_STEP)
				if q.distance_to(c) < r:
					seen[Vector2i(ix, iy)] = true
	return float(seen.size()) * COVER_STEP * COVER_STEP


## ---- 国度沿脚印铺格（12-01 原作对照，docs/393 §15.15：原作「本体走到哪，黑烟铺到哪」，按格铺、连成大片）：
## 场地按 _cell 划格，本体所在格还没有它的国度就在格心铺一块（r = _kr，存活 40 秒，上限仍是 mech_kingdom 的 12 块、超出删最旧 = 拖尾尾巴散掉）；
## 原地站着不重复铺。地块带 foot / cell / gx / gy 给特效按格画黑烟（fx-declutter 新画法；born 可用来画 0.4 秒渗出）
## 脚印格距：本体每走进一个新格就在格心铺一块国度（利刃 110 / 游荡者 200，都小于连片距离 150 / 220 → 自动连成拖尾）
func _cell(e: Dictionary) -> float:
	return 200.0 if _wand(e) else 110.0


func _footprint(e: Dictionary, km) -> void:
	var c: float = _cell(e)
	var gx: int = floori(e.pos.x / c)
	var gy: int = floori(e.pos.y / c)
	if int(e.get("ft_gx", 1 << 30)) == gx and int(e.get("ft_gy", 1 << 30)) == gy:
		return
	e.ft_gx = gx
	e.ft_gy = gy
	for k in km.list:
		if k.get("foot", false) and int(k.owner_id) == int(e.id) and int(k.gx) == gx and int(k.gy) == gy:
			return   # 走回旧格：不新铺（12-02 起国度常驻，不用续命）
	var p := Vector2((float(gx) + 0.5) * c, (float(gy) + 0.5) * c)
	var k2: Dictionary = _kadd(e, km, p, _kr(e), false)
	if not k2.get("_new", false):
		return   # 并进了相邻旧块
	k2.erase("_new")
	k2["foot"] = true
	k2["cell"] = c
	k2["gx"] = gx
	k2["gy"] = gy


## ---- 招式表 [名, 冷却, 最近, 最远, 函数]
func _a() -> Array:
	return ["斩击·横扫", 4.0, 0.0, 520.0, _a_sweep]   # 12-03 重骑士：不再从国度冲出来，原地举刃；刃波飞 450，所以只在 520 内出


func _h() -> Array:
	return ["定点引爆", 8.0, 0.0, 9999.0, _h_blast]


func _c() -> Array:
	return ["雾中突袭", 9.0, 180.0, 900.0, _c_ambush]


func _d() -> Array:
	return ["黑毯·回旋", 7.0, 0.0, 9999.0, _d_carpet]


func _e() -> Array:
	return ["追猎·冲锋", 8.0, 100.0, 700.0, _e_chase]


func _f() -> Array:
	return ["国度猎斩", 10.0, 0.0, 9999.0, _f_hunt]


func _g() -> Array:
	return ["皇帝的猎杀", 12.0, 0.0, 9999.0, _g_hunt]


func _k() -> Array:
	return ["放猎犬", 12.0, 0.0, 9999.0, _k_hounds]


func _s() -> Array:
	return ["国度蔓延", 11.0, 0.0, 9999.0, _s_spread]


## 12-03 招式类型表（docs/393 §16.7，协调人审过）：利刃「贴身反打」、游荡者「风筝远离」，一贴一放。
## 利刃：一幕 横扫 / 雾中突袭 / 放猎犬 / 定点引爆，二幕 追猎·冲锋 / 国度猎斩 / 横扫 / 定点引爆（黑毯·回旋挪给游荡者）；
## 游荡者：一幕 雾中突袭 / 黑毯·回旋 / 皇帝的猎杀 / 国度蔓延，二幕 国度猎斩 / 皇帝的猎杀 / 国度蔓延 / 雾中突袭（不带横扫、冲锋）
func moves(e: Dictionary) -> Array:
	if _wand(e):
		if act_i(e) >= 1:
			return [_f(), _g(), _s(), _c()]
		return [_c(), _d(), _g(), _s()]
	if act_i(e) >= 1:
		return [_e(), _f(), _a(), _h()]
	return [_a(), _c(), _k(), _h()]


func all_moves(e: Dictionary) -> Array:
	var a: Array = [_c(), _d(), _f(), _g(), _s()] if _wand(e) else [_a(), _c(), _k(), _e(), _f(), _h()]
	return a.map(func(m): return [m[0], m[1], 0.0, 9999.0, m[4]])


## 出招组：每 9 秒（游荡者 ×0.9）起一组，组里按顺序放（跳过放不出的），组外照常按表挑
func _groups(e: Dictionary) -> Array:
	if _wand(e):
		if act_i(e) < 1:
			return [[_s(), _d()], [_c(), _g()]]
		return [[_s(), _g()], [_c(), _f()]]
	if act_i(e) < 1:
		return [[_a(), _h()], [_k(), _c()]]
	return [[_e(), _f(), _a()], [_e(), _h()]]


func _group_pick(e: Dictionary, ready: bool, dir: Vector2, dist: float) -> void:
	if not ready or g.t < float(e.get("busy_t", 0.0)) or e.get("coma", false) or _sunk(e):
		return
	if not e.has("grp_t"):
		e.grp_t = g.t + 5.0
	var q: Array = e.get("grp", [])
	if q.is_empty() and g.t >= float(e.grp_t):
		var gs: Array = _groups(e)
		var gi: int = int(e.get("grp_i", 0))
		e.grp_i = gi + 1
		q = gs[gi % gs.size()].duplicate()
		e.grp_t = g.t + 9.0 * float(e.get("cd_k", 1.0))
	while not q.is_empty():
		if str(q[0][0]) == "定点引爆" and not _blast_ok(e) and not e.get("coma", false):
			e.grp = q   # 定点引爆只在处刑后的空拍出：窗口没开就整组等着（窗口每 4 秒开一次）
			return
		var m: Array = q.pop_front()
		e.grp = q
		var busy: float = float((m[4] as Callable).call(e, dir, dist))
		if busy >= 0.0:
			_cd(e, str(m[0]), float(m[1]) * float(e.get("cd_k", 1.0)))
			e.busy_t = g.t + busy + MC.REC1
			return
	e.grp = []
	pick(e, ready, dir, dist)


## 大斩冲击波（12-03 协调人选「大斩只甩 1 道宽冲击波」）：大斩结算时从本体朝队长甩出一道宽而慢的斩波——一道，不散；
## 判定照长斩波写法沿弧排一串重弹（r12，间距 32，受击无敌内只扣一次），弧长 300、弓高 34，hold 0.3 显形后 150/秒飞到 560。
## 画面：bb.wv 组字段同 _wave（mech_fx._long_wave 画成一整道），grp.big = true 给 fx 认作大档
const SHOCK_L := 300.0
const SHOCK_SPD := 150.0
const SHOCK_REACH := 560.0


func _shock(e: Dictionary) -> void:
	var c: Vector2 = e.pos
	var a: float = (g.ppos - c).angle()
	var dir := Vector2.from_angle(a)
	var nv: Vector2 = dir.orthogonal()
	var grp := {"a": a, "L": SHOCK_L, "bow": 34.0, "th": 14.0, "hold": 0.3, "sd": absi(hash(Vector2i(int(g.t * 60.0), int(c.x)))) % 9973, "big": true}
	var k: int = int(ceil(SHOCK_L / 32.0)) + 1
	for j in k:
		var f: float = float(j) / float(k - 1) * 2.0 - 1.0
		var sp: float = f * SHOCK_L * 0.5
		var fw: float = 34.0 * (1.0 - f * f)
		var n0: int = g.ebullets.size()
		shot(e, c + dir * 60.0 + nv * sp + dir * fw, a, SHOCK_SPD, 3, _wpct(e), {"hold": 0.3, "life": (SHOCK_REACH - 60.0) / SHOCK_SPD})
		if g.ebullets.size() > n0:
			var bb: Dictionary = g.ebullets[g.ebullets.size() - 1]
			bb["wv"] = grp
			bb["wv_s"] = sp
			bb["wv_f"] = fw


## ---- 放猎犬（利刃，12-03 招式类型表 §16.7：召唤 + 打掉；原作「利刃所指」同场敌人乌萨斯裂兽）：
## 本体举刃 0.6 秒，从离队长最近的国度（没有就本体身边）窜出 2 只裂兽（现成敌人 uterer，生命 ×4）；
## 裂兽照常追人，另外每 2.2 秒各扑一次：短线预警 0.5 秒（长 180、半宽 20，8%）→ 朝预警方向扑出。
## 8 秒内没全清掉 → 下一记处刑伤害 ×1.3（本作拟）。猎犬不回收，留到被打死
const HOUND_N := 2
const HOUND_HP := 4.0
const HOUND_T := 8.0


func _k_hounds(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var km = kingdoms()
	var at: Vector2 = e.pos
	var k: Dictionary = _near_kingdom(e, g.ppos, km)
	if not k.is_empty() and (k.pos as Vector2).distance_to(g.ppos) > 160.0:
		at = k.pos
	pose(e, 0.6)
	_plant(e, 0.6)
	e.move_name = "放猎犬"
	e.move_t = g.t
	later(e, 0.6, func():
		var hs: Array = summon(e, "uterer", HOUND_N, 50.0, at)
		for h in hs:
			if h is Dictionary and h.has("hp"):
				h.hp = float(h.hp) * HOUND_HP
				h.maxhp = float(h.maxhp) * HOUND_HP
				h["pounce_t"] = g.t + 1.2
		e["hounds"] = hs
		e["hound_t"] = g.t + HOUND_T
		_fx("rise", at, 0.0, 0.0))
	return 1.0


func _hounds(e: Dictionary) -> void:
	var hs: Array = e.get("hounds", [])
	if hs.is_empty():
		return
	var live: Array = hs.filter(func(h): return h is Dictionary and not h.get("dead", false) and float(h.get("hp", 0.0)) > 0.0)
	e.hounds = live
	if live.is_empty():
		e.erase("hound_t")
		return
	if e.has("hound_t") and g.t >= float(e.hound_t):
		e.erase("hound_t")
		e.exec_buff = true
	if e.get("coma", false):
		return
	for h in live:
		if g.t < float(h.get("pounce_t", 0.0)) or (h.pos as Vector2).distance_to(g.ppos) > 420.0:
			continue
		h.pounce_t = g.t + 2.2
		var hp: Vector2 = h.pos
		var w := w_line(e, (g.ppos - hp).angle(), 180.0, 40.0, 0.5, 0.08, "", {"pos": hp, "track": 0.2, "fx": "pounce"})
		var hh: Dictionary = h
		w.cb = func(ww):
			if not hh.get("dead", false):
				hh.kb = Vector2.from_angle(float(ww.ang)) * 520.0


## ---- 国度蔓延（游荡者，12-03 §16.7：地形 + 远离；原作「在更大范围生成国度」，关卡「呼吸」描述「国度随之扩散」）：
## 本体站定 1.0 秒（预警：身周 3 块国度边缘亮起）→ 这 3 块每秒向外长 60（最大 r 360），持续 4 秒，期间本体照常缓步逼近；
## 之后 1.0 秒缩回铺下时的半径。国度规则照旧（里面攻速 −50%、挨招 ×1.5）
const SPREAD_V := 60.0
const SPREAD_MAX := 360.0
const SPREAD_T := 4.0


func _s_spread(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var km = kingdoms()
	if km == null:
		return -1.0
	var ks: Array = _mine(e, km)
	if ks.is_empty():
		return -1.0
	ks.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(e.pos) < (y.pos as Vector2).distance_to(e.pos))
	ks = ks.slice(0, 3)
	pose(e, 1.0)
	_plant(e, 1.0)
	for k in ks:
		w_circle(e, k.pos, float(k.r), 1.0, 0.0, "国度蔓延" if k == ks[0] else "", {"lock": true, "fx": "spread"})
	e["spread"] = {"t0": g.t + 1.0, "ks": ks.map(func(k): return {"k": k, "r0": float(k.r)})}
	return 1.4


func _spread(e: Dictionary, _dt: float) -> void:
	var sp = e.get("spread")
	if not (sp is Dictionary) or g.t < float(sp.t0):
		return
	var u: float = g.t - float(sp.t0)
	for it in sp.ks:
		var k: Dictionary = it.k
		var r0: float = float(it.r0)
		var top: float = minf(SPREAD_MAX, r0 + SPREAD_V * SPREAD_T)
		if u < SPREAD_T:
			k.r = minf(top, r0 + SPREAD_V * u)
		elif u < SPREAD_T + 1.0:
			k.r = lerpf(top, r0, u - SPREAD_T)
		else:
			k.r = r0
	if u >= SPREAD_T + 1.0:
		e.erase("spread")


## ---- 余波碎屑（11-28，docs/393 §14.1）：刀口 / 斩光尽头溅出 n 片短程碎刃，沿 ang 两侧 ±spread 散开；不瞄队长，飞约 200 就消失
func _chips(e: Dictionary, p: Vector2, ang: float, n: int, spread := 0.5) -> void:
	for i in n:
		var u: float = 0.0 if n == 1 else (float(i) / float(n - 1) * 2.0 - 1.0)
		shot(e, p, ang + u * spread, CHIP_SPD, 1, 0.05, {"life": 1.05})


## 离点 p 最近的一块国度（它自己的优先，其次混沌国度）；没有就返回 {}
func _near_kingdom(e: Dictionary, p: Vector2, km) -> Dictionary:
	if km == null:
		return {}
	var best: Dictionary = {}
	var bd := INF
	for k in km.list:
		if k.kind != "boss" and k.kind != "chaos":
			continue
		var d: float = (k.pos as Vector2).distance_to(p) - (60.0 if int(k.owner_id) == int(e.id) else 0.0)
		if d < bd:
			bd = d
			best = k
	return best


## ---- 刃波（11-30 水月框架，docs/393 §15.2）：刀走过的弧上排出 n 枚剑气月牙（中弹，可见半径 7），hold 0.25 秒显形后朝外飞；
## half = 弧的半角，r0 = 从离刀心多远处排出；life 按飞到 reach 算。所有刃波都从「本体的一刀」长出来（挥刃 / 横斩 / 旋身 / 猎斩）
func _wave(e: Dictionary, c: Vector2, ang: float, half: float, n: int, r0: float, reach := 450.0, gaps: Array = [], nfull := 5) -> void:   # 11-30 长斩波：缺省射程 620 → 450
	# 11-30 协调人（画面）：小月牙排成整齐弧 / 整圈 = 被否过的等距月牙弹幕 → 每刀 3–5 道又长又薄的弯斩波（长 120–180、宽窄 / 长短 / 间距错开），
	# 压力靠覆盖面不靠颗数。判定：每道沿弧排一串小弹（间距 22，同速同向，画面由 mech_fx._long_wave 画成一整道）；
	# 同一帧碰到多颗只扣一次（受击无敌）。n 只决定道数（n / 3 取 3–5），原 n 颗等距弹改成 nw 道长斩波——判定弹数和覆盖都变了，等 Boss 设计按长斩波重算
	var full: bool = half >= PI - 0.01
	var nw: int = clampi(roundi(float(n) / 3.0), 3, 5) if not full else nfull
	# 12-02：nfull = 整圈时的道数（缺省 5；雾中突袭钻出 3）
	var sd0: int = absi(hash(Vector2i(int(g.t * 60.0), int(c.x))))
	for i in nw:
		var h0: int = absi(hash(Vector2i(sd0, i)))
		var jit: float = (float(h0 % 100) / 100.0 - 0.5) * 0.5
		var a: float = (ang + TAU * (float(i) + 0.5 + jit) / float(nw)) if full else (ang + lerpf(-half, half, (float(i) + 0.5 + jit) / float(nw)))
		var skip := false
		for ga in gaps:
			if absf(angle_difference(a, float(ga))) < 0.35:
				skip = true
		if skip:
			continue
		var L: float = 120.0 + float((h0 >> 4) % 61)
		var spd: float = WAVE_SPD * (0.88 + float((h0 >> 9) % 25) / 100.0)
		var rr: float = r0 + float((h0 >> 12) % 30)
		var grp := {"a": a, "L": L, "bow": 16.0 + float((h0 >> 15) % 14), "th": 8.0 + float((h0 >> 18) % 5), "hold": 0.25, "sd": h0 % 9973}
		var dir := Vector2.from_angle(a)
		var nv: Vector2 = dir.orthogonal()
		var k: int = int(ceil(L / 32.0)) + 1   # 12-01 合并（docs/393 §15.16）：串珠 22 px 一颗中弹 → 32 px 一颗重弹（r12），珠间净缝 8 不变
		for j in k:
			var f: float = float(j) / float(k - 1) * 2.0 - 1.0
			var sp: float = f * L * 0.5
			var fw: float = float(grp.bow) * (1.0 - f * f)
			var n0: int = g.ebullets.size()
			shot(e, c + dir * rr + nv * sp + dir * fw, a, spd, 3, _wpct(e), {"hold": 0.25, "life": maxf(0.6, (reach - rr) / spd)})
			if g.ebullets.size() > n0:
				var bb: Dictionary = g.ebullets[g.ebullets.size() - 1]
				bb["wv"] = grp
				bb["wv_s"] = sp
				bb["wv_f"] = fw


## 刃波单发：不吃招式倍率 pat_x（那是给招式的；弹体照水月中期单发约 5–6%）
func _wpct(e: Dictionary) -> float:
	return WAVE_PCT / maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))


## ---- 本体节拍「处刑」（11-30 用户定：按原作改成远程、出手慢、每一下很重，docs/393 §15.9）：每 4.0 秒（原作攻击间隔 4.0；游荡者 4.8）一记重击，
## 不占出招令牌。刃尖先聚暗红漩涡（0.9 秒，锁定 ≥0.46）→ 一道红色斩光（长 = 锁定时到队长投影 + 40，上限 900；半宽 26），伤害 26%；斩光打在国度里的人身上 ×1.5（国度规则照旧）。
## 原作依据：BV1ru41157cJ 166.6–167.2 秒「暗红漩涡 → 红色斩光」；攻击范围 2.4 格（远程）
func _beat(e: Dictionary, km) -> void:
	if _sunk(e) or e.get("coma", false):
		return
	if not e.has("beat_t"):
		e.beat_t = g.t + 2.0
	if g.t < float(e.beat_t) or g.t < float(e.get("busy_t", 0.0)) - 0.6:
		return
	e.beat_t = g.t + (4.8 if _wand(e) else 4.0)
	e.beat_at = g.t
	e.beat_n = int(e.get("beat_n", 0)) + 1
	pose(e, EXEC_T)
	_plant(e, EXEC_T)
	_ent(e, {"k": "vortex", "pos": e.pos, "r": 22.0, "life": EXEC_T})
	var p: Vector2 = e.pos
	# 12-02：判定长度 = 锁定时刃尖到队长投影 + 40（上限原射程 900），和红线 / 刑道缝同一个字段 w.len（telegraph aim_len）
	# 12-02 强度（docs/393 §15.22）：26% → 17%（约 2/3），不吃国度 ×1.5
	# 12-03 重骑士（§15.26）：起手 0.9 → 1.15、追踪 0.4 → 0.55（锁定段仍 0.6）；出手后收招硬直 0.45 秒（站定不走）
	var w := w_line(e, (g.ppos - p).angle(), 900.0, 52.0, EXEC_T, 0.17, "处刑", {"track": 0.55, "pos": p, "aim_len": 900.0, "no_kingdom": true})
	_hpcap(w, HIT_EXEC)
	if e.get("exec_buff", false):   # 12-03 放猎犬：猎犬 8 秒没清掉 → 这一记处刑 ×1.3（单下仍受 40% 上限）
		e.exec_buff = false
		w.dmg = float(w.dmg) * 1.3
		w["buff"] = true
	w.cb = func(ww):
		_recover(e, 0.45)
		_ent(e, {"k": "redslash", "pos": p, "ang": float(ww.ang), "r": float(ww.len), "life": 0.25})
	_fx("beat", p, (g.ppos - p).angle(), 0.0)


## ---- H 定点引爆（12-02 用户加、同日改进招序替换投刃，docs/393 §15.18；只利刃，游荡者不带）：
## 本体抬手、手上凝一团暗红 / 墨黑光团（0.3 秒）→ 队长脚下 + 突击中离队长 ≥200 的队友脚下各一个预警圈（12-02 用户加大：r 80 → 120，
## 最多 3 个，出现即锁定、不追踪，0.9 → 1.2 秒）→ 引爆，伤害 16%；队长圈和第一个队友圈原地各留一块国度（r 70 → 100，12 秒，和脚印国度同一套地块 /
## 上限 12 / 1/4 屏总覆盖封顶）。只在处刑斩光落下后的空拍里出：处刑起手 +1.2 到 +1.9 之间抬手，引爆最晚 +3.4 落下，不进下一记处刑的静场，4 秒重拍不动；
## 出招组排到它而窗口没开时整组等着（不跳过），场上还有它别的伤害预警也等。
const BLAST_R := 120.0    # 12-02 加大：150 移速 0.8 秒走出圈心，预警 1.2（余量 0.4）
const BLAST_T := 1.2
const BLAST_PCT := 0.16
const BLAST_KR := 100.0   # 留下的国度半径（脚印国度 70）

func _blast_ok(e: Dictionary) -> bool:
	if _wand(e) or kingdoms() == null or _sunk(e) or e.get("coma", false):
		return false
	var t0: float = float(e.get("beat_at", -INF))
	if float(e.get("bl_last", -INF)) >= t0 or g.t < t0 + 1.6 or g.t > t0 + 2.1:   # 12-03 重骑士：处刑结算 1.15 + 硬直 0.45 之后才抬手，引爆最晚 +3.6 落下
		return false
	for w in g.warns:
		if is_same(w.owner, e) and not w.done and float(w.dmg) > 0.0:
			return false
	return true


func _h_blast(e: Dictionary, _dir: Vector2, _d: float) -> float:
	if not _blast_ok(e):
		return -1.0
	e.bl_last = float(e.get("beat_at", -INF))
	pose(e, 0.3 + BLAST_T)
	_ent(e, {"k": "orb", "pos": e.pos, "r": 18.0, "life": 0.3 + BLAST_T})   # 抬手光团（画面由 fx 画；0.3 秒凝成，引爆时散）
	later(e, 0.3, func():
		var pts: Array = [g.ppos]
		if g.get("squad") != null:
			for o in g.squad.ops:
				if pts.size() >= 3:
					break
				if g.squad.roaming_op(o) and pts.all(func(q): return (q as Vector2).distance_to(o.pos) >= 200.0):
					pts.append(o.pos)
		for i in pts.size():
			var p: Vector2 = pts[i]
			var w := w_circle(e, p, BLAST_R, BLAST_T, BLAST_PCT, "定点引爆" if i == 0 else "", {"lock": false})
			w["blast"] = true
			w.cb = func(_ww):
				_ent(e, {"k": "blast", "pos": p, "r": BLAST_R, "life": 0.4})
				if i < 2 and kingdoms() != null:
					var k: Dictionary = _kadd(e, kingdoms(), p, BLAST_KR)
					if k.get("_new", false):
						k.erase("_new")
						k["blast"] = true)
	return 0.3 + BLAST_T


## 处刑前后静场（12-01 原作对照 §15.15：原作「安静—一击」）：下一记处刑起手前 0.6 秒到斩光落下后 0.2 秒（起手 0.9 + 0.2），
## 压力层和同行者都不出手，让每 4 秒的处刑成为重拍
func _quiet(e: Dictionary) -> bool:
	if g.t >= float(e.get("beat_t", INF)) - 0.6:
		return true
	return g.t < float(e.get("beat_at", -INF)) + 1.1


## ---- 同行者（11-30，docs/393 §15.9；关卡「利刃所指」：「它为死亡铺就了黑色的地毯，杀不死它的，都将与它同行」）：
## 从它的国度 / 黑毯里升起的亡者残影（原作图鉴：它是失控的皇帝内卫，「将被生前所有同僚猎杀」——本作反过来：倒在它刀下的都成了它的随行）。
## 开场 2 个，之后每 7 秒从离它最近的国度里再升起 1 个；上限一幕 4、二幕 6（游荡者 3 / 4：它靠铺场，不靠随从）。
## 同行者绕着本体走（半径 150–230，不能被打、不挡路），轮流挥刀：每 2.2 秒（二幕 1.8）有一个朝队长斩出一道 30° 刃波（3 道短斩波，飞 320），
## 挥刀前 0.35 秒举刀（hold 显形）。压力来源 = 召唤物；本体自己只负责每 4 秒一记重击
func _shades(e: Dictionary, km, dt: float) -> void:
	if e.get("coma", false):
		return
	if not e.has("shades"):
		e["shades"] = []
		e.shades.append({"a": 0.0, "r": 180.0, "pos": e.pos})   # 12-01：开场 2 → 1（别抢本体）
		e["sh_rise"] = g.t + 10.0
		e["sh_hit"] = g.t + 2.5
		e["sh_i"] = 0
	var p2: bool = act_i(e) >= 1
	var cap: int = (2 if p2 else 1) if _wand(e) else (3 if p2 else 2)   # 12-01 原作对照：利刃 4 / 6 → 2 / 3、游荡者 2 / 3 → 1 / 2（别抢本体）
	if g.t >= float(e.sh_rise) and (e.shades as Array).size() < cap:
		e.sh_rise = g.t + 10.0
		var k: Dictionary = _near_kingdom(e, e.pos, km)
		var from: Vector2 = (k.pos as Vector2) if not k.is_empty() else e.pos
		e.shades.append({"a": (from - e.pos).angle(), "r": 200.0, "pos": from, "rise": g.t})
		_fx("rise", from, 0.0, 0.0)
	var n: int = (e.shades as Array).size()
	for i in n:
		var sh: Dictionary = e.shades[i]
		sh.a = float(sh.a) + dt * 0.5
		sh.r = 150.0 + 80.0 * (0.5 + 0.5 * sin(g.t * 0.7 + float(i)))
		var tgt: Vector2 = e.pos + Vector2.from_angle(float(sh.a) + TAU * float(i) / float(n)) * float(sh.r)
		sh.pos = (sh.pos as Vector2).move_toward(tgt, 260.0 * dt)
	if g.t >= float(e.sh_hit) and n > 0 and not _sunk(e) and not _quiet(e):
		e.sh_hit = g.t + (1.8 if p2 else 2.2)
		var sh2: Dictionary = e.shades[int(e.sh_i) % n]
		e.sh_i = int(e.sh_i) + 1
		var sp: Vector2 = sh2.pos
		if sp.distance_to(g.ppos) > 110.0:
			sh2["swing"] = g.t + 0.35
			later(e, 0.35, func(): aim(e, sp, 1, 0.0, 200.0, 2, _bpct(e), {"life": 2.2}))   # 12-01 合并：3 中 → 1 大   # 12-01：同行者斩出 3 枚米粒弹（水月弹），不再是长斩波
	# 游荡者「铺场」：每 2.6 秒（二幕 2.0）离队长最近的 2 块国度里竖起黑毯之刃，朝队长斩出 40° 刃波（4 道短斩波，飞 340）；队长脚下 120 内的国度不出
	if _wand(e) and km != null and g.t >= float(e.get("kd_hit", 0.0)) and not _quiet(e):
		e.kd_hit = g.t + (2.6 if p2 else 3.2)   # 11-30 云端：游荡者胜率 50%（目标 56–73 / 78–95）→ 2.6 / 2.0 放到 3.2 / 2.6
		var ks: Array = _mine(e, km)
		ks.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(g.ppos) < (y.pos as Vector2).distance_to(g.ppos))
		var used := 0
		for k2 in ks:
			if (k2.pos as Vector2).distance_to(g.ppos) < 120.0:
				continue
			var kp: Vector2 = k2.pos
			later(e, 0.3, func(): fan(e, kp, (g.ppos - kp).angle(), deg_to_rad(20.0), 3, 190.0, 2, _bpct(e), {"life": 2.2}))   # 12-01：黑毯之刃改 40° 5 枚米粒弹
			_fx("beat", kp, (g.ppos - kp).angle(), 1.0)
			used += 1
			if used >= 2:
				break


## ---- 沉入 / 雾下滑行 / 钻出：e.glide = {pts: [途经点…], spd}；滑行期间每帧直接改 e.pos（同克雷松闪现的写法），
## 本体在 sunk_until 前画成黑影（draw），出招表不选新招
func _sink(e: Dictionary, dur: float) -> void:
	e.sunk_until = maxf(float(e.get("sunk_until", 0.0)), g.t + dur)


func _glide_to(e: Dictionary, pts: Array, spd: float) -> void:
	e.glide = {"pts": pts.duplicate(), "spd": spd}


func _glide(e: Dictionary, dt: float) -> void:
	var gl = e.get("glide")
	if gl == null:
		return
	var pts: Array = gl.pts
	var mv: float = float(gl.spd) * dt
	while mv > 0.0 and not pts.is_empty():
		var q: Vector2 = pts[0]
		var d: float = e.pos.distance_to(q)
		if d <= mv:
			e.pos = q
			mv -= d
			pts.pop_front()
		else:
			e.pos = e.pos.move_toward(q, mv)
			mv = 0.0
	e.kb = Vector2.ZERO
	if pts.is_empty():
		e.erase("glide")


func _mine(e: Dictionary, km) -> Array:
	if km == null:
		return []
	return km.list.filter(func(k): return int(k.owner_id) == int(e.id) and k.kind == "boss")


## ---- 场上实体：刀光（slash / upslash / spin / redslash，纯画面）、红漩（vortex，纯画面）；判定一次、画面占位
## {k, pos, vel, r, pct, t, hold, life, hit, ...}
func _ent(e: Dictionary, d: Dictionary) -> void:
	if not e.has("ents"):
		e["ents"] = []
	d.merge({"t": 0.0, "hold": 0.0, "hit": false, "vel": Vector2.ZERO, "pct": 0.0}, false)
	e.ents.append(d)


func _hit_at(e: Dictionary, pos: Vector2, r: float, pct: float, src := "") -> void:
	var hp0: float = g.hp
	g.tele.warn_damage({"shape": "circle", "pos": pos, "r": r + 10.0, "owner": e, "dmg": pd(e, pct), "act": "lob", "corrode": 0.0, "mv": src})
	if src != "" and g.hp < hp0:
		var hl: Dictionary = e.get("hit_log", {})
		hl[src] = float(hl.get(src, 0.0)) + (hp0 - g.hp) / maxf(1.0, g.max_hp)   # 测试台对账：脚本自己判定的几种伤害各吃了多少（占最大生命）
		e["hit_log"] = hl


func _ents(e: Dictionary, dt: float, km) -> void:
	if not e.has("ents") or e.ents.is_empty():
		return
	var keep: Array = []
	for x in e.ents:
		x.t = float(x.t) + dt
		if x.t >= float(x.hold):
			x.pos += x.vel * dt
		if float(x.pct) > 0.0 and not x.hit and g.combat.ground_d(g.ppos, x.pos) < float(x.r) + 10.0:
			x.hit = true
			_hit_at(e, x.pos, float(x.r), float(x.pct), str(x.k))
		if x.t < float(x.hold) + float(x.life):
			keep.append(x)
	e.ents = keep


## 12-02 原作对照：国度静止铺地 → 删掉「呼吸」胀缩（原每 3 / 2.4 秒把它的国度 r 胀 40 / 60 再缩回）；k.r 恒为铺下时的半径，画面按同一半径画


## ---- 重骑士（12-03 用户看冲刺样片：一直在冲、不厚重；原作重甲、移速 0.6、远程、出手不快 → docs/393 §15.26）：
## 本体只走不跑（步行 50 / 游荡者 40，步频 mech_foes GAIT），起手时站定（plant_until）、出手后收招硬直站定（recover_until）——硬直是玩家的反击窗口。
## 只有追猎·冲锋（一记直线重冲）、雾中突袭（雾下短滑 + 跃起重砸）、皇帝的猎杀（游荡者，段间停顿）三招会快速位移。
const EXEC_T := 1.15      # 处刑起手（0.9 → 1.15）
const CHARGE_T := 0.9     # 追猎·冲锋压身蓄力（预警，锁定段 0.6）
const CHARGE_REC := 0.6   # 冲锋刹地后硬直
const LEAP_T := 0.8       # 跃起 → 落地（空中）
const SLAM_R := 130.0     # 重砸落地判定半径
## 12-03 用户看 v23：小斩击太多太散 → 每招「一记大斩 + 紧跟一记小斩」：各招刀出的刃波（3–5 道散开的长斩波）全部删掉，
## 大斩落地后补一刀收尾小斩：从本体朝队长当下方向，扇形半角 18°、r 150（短、窄），预警 0.4（锁定 0.25 前追踪），实际伤害封顶最大生命 12%
const FOLLOW_T := 0.4
const FOLLOW_R := 150.0
const FOLLOW_HALF := 0.314   # 18°
const HIT_FOLLOW := 0.12


func _follow(e: Dictionary, delay := 0.0) -> void:
	later(e, delay, func():
		var o: Vector2 = e.pos
		var w := w_cone(e, (g.ppos - o).angle(), FOLLOW_HALF, FOLLOW_R, FOLLOW_T, 0.10, "", {"track": 0.15, "follow": false, "pos": o, "fx": "follow"})
		_hpcap(w, HIT_FOLLOW)
		w.cb = func(ww): _ent(e, {"k": "slash", "pos": o, "ang": float(ww.ang), "r": FOLLOW_R, "life": 0.25, "small": true}))


func _plant(e: Dictionary, dur: float) -> void:
	e.plant_until = maxf(float(e.get("plant_until", 0.0)), g.t + dur)


func _recover(e: Dictionary, dur: float) -> void:
	e.recover_until = maxf(float(e.get("recover_until", 0.0)), g.t + dur)


## 跃起：e.leap = {t0 起跳, t1 落地, from, to, h 弧顶高}；空中每帧按 t 插值改 e.pos，e.air = 弧高（画面抬高、空中无接触伤害）
func _leap(e: Dictionary) -> void:
	var lp = e.get("leap")
	if lp == null:
		return
	var u: float = clampf((g.t - float(lp.t0)) / maxf(0.01, float(lp.t1) - float(lp.t0)), 0.0, 1.0)
	e.pos = (lp.from as Vector2).lerp(lp.to, u)
	e.kb = Vector2.ZERO
	e.air = sin(PI * u) * float(lp.h)
	if u >= 1.0:
		e.air = 0.0
		e.erase("leap")


## ---- A 斩击·横扫（③；12-03 重骑士）：原地站定、双手举刃 1.75 秒（原 1.5，且不再潜进国度冲出来），一刀横扫 90° r 180，刀出刃波飞到 450；
## 挥完收刃硬直 0.6 秒。刃波：刀弧上 9 枚（二幕 11 枚）hold 0.25 后飞出
func _a_sweep(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var o: Vector2 = e.pos
	var ang: float = (g.ppos - o).angle()
	_plant(e, SWEEP_T)
	pose(e, SWEEP_T)
	var w := w_cone(e, ang, PI / 4.0, SWEEP_R, SWEEP_T, 0.24, "斩击·横扫", {"track": 0.07, "follow": false, "pos": o})
	w.cb = func(ww):
		_recover(e, 0.6 + FOLLOW_T)
		_ent(e, {"k": "slash", "pos": o, "ang": float(ww.ang), "r": SWEEP_R, "life": 0.35})
		_shock(e)   # 12-03 协调人：大斩只甩 1 道宽而慢的冲击波（补删刃波后的当量）
		_follow(e, 0.15)   # 12-03：刃波 → 收尾小斩
	return SWEEP_T + 0.15 + FOLLOW_T + 0.45


## ---- C 雾中突袭（①；12-03 重骑士改「雾下短滑 + 跃起重砸」）：落点圈 r 130 画在队长 1.2 秒后的预判位置（锁定、不追），预警 1.6；
## 0–0.3 沉进国度 → 0.3–0.8 雾下黑影滑到落点前 220 处（原来一路滑到圈心）→ 0.8 钻出即跃起（e.leap，空中 0.8 秒，弧顶 90）→ 1.6 重砸落地结算；
## 落地背向队长 200° 扇甩 7 道刃波（朝队长那侧留缺口，已躲出圈的打不到），落地硬直 0.7 秒。钻出后的接续横斩删掉
func _c_ambush(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var p: Vector2 = _pred(1.2)
	var off: Vector2 = p - e.pos
	if off.length() > 620.0:
		p = e.pos + off.normalized() * 620.0
	var w := w_circle(e, p, SLAM_R, 0.8 + LEAP_T, 0.18, "雾中突袭", {"lock": true, "fx": "slam"})
	var back: Vector2 = (e.pos - p).normalized() if e.pos.distance_to(p) > 1.0 else Vector2.RIGHT
	var q: Vector2 = p + back * minf(220.0, e.pos.distance_to(p))
	_sink(e, 0.8)
	later(e, 0.3, func(): _glide_to(e, [q], maxf(300.0, e.pos.distance_to(q) / 0.5)))
	later(e, 0.8, func():
		e.erase("glide")
		e.pos = q
		e.sunk_until = g.t
		_ent(e, {"k": "burst", "pos": q, "ang": (p - q).angle(), "r": 40.0, "life": 0.35})
		e.leap = {"t0": g.t, "t1": g.t + LEAP_T, "from": q, "to": p, "h": 90.0})
	w.cb = func(_ww):
		e.erase("leap")
		e.air = 0.0
		e.pos = p
		_recover(e, 0.7 + FOLLOW_T)
		_ent(e, {"k": "slam", "pos": p, "r": SLAM_R, "life": 0.4})
		_shock(e)   # 12-03 协调人：大斩只甩 1 道宽而慢的冲击波（补删刃波后的当量）
		_follow(e, 0.2)   # 12-03：背向 200° 扇 7 道刃波 → 收尾小斩
	return 0.8 + LEAP_T + 0.2 + FOLLOW_T + 0.5


## ---- D 黑毯·回旋（④；11-30 水月框架重排）：本体把刃插进地里原地旋身一圈：旋身斩 r 130（本体圈，预警 1.5，锁定 ≥1.34）；
## 旋身甩出一圈 20 枚刃波（hold 0.25 后外扩到 620），缺口 2 个开在正对 / 背对队长的方向。
## 12-02：删掉十字铺开的四条黑毯和出口预警线（v10 读成原作对照里批过的十字黑线）；本体站的格本来就有脚印国度。
## 本体动作：0–0.6 刃插地（pose）→ 1.5 旋身结算 → 收刃硬直 0.5（12-03 重骑士）
func _d_carpet(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 1.5)
	_plant(e, 1.5)
	var w := w_self(e, 130.0, 1.5, 0.16, "黑毯·回旋")
	w.cb = func(_ww):
		_recover(e, 0.5 + FOLLOW_T)
		_ent(e, {"k": "spin", "pos": e.pos, "r": 130.0, "life": 0.4})
		_shock(e)   # 12-03 协调人：大斩只甩 1 道宽而慢的冲击波（补删刃波后的当量）
		_follow(e, 0.15)   # 12-03：一圈 5 道刃波 → 收尾小斩
	return 1.5 + 0.15 + FOLLOW_T + 0.4


## ---- E 追猎·冲锋（12-03 重骑士：三段突进 → 一记重冲锋）：压身蓄力 0.9 秒（预警线，追踪 0.3、锁定 0.6）→ 一次直线冲
## （长 = 到队长预判位置 + 80，夹在 360–560；按击退写法冲出、900/s² 减速刹地，约 0.9–1.1 秒滑完）→ 刹地后硬直 0.6 秒。
## 伤害 15%、按最大生命封顶 HIT_CHASE，不吃国度 ×1.5；冲过的路径按格铺国度；刹地处朝前甩 5 道刃波（60° 扇）。收尾横斩删掉
func _e_chase(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var tgt: Vector2 = _pred(LEAD)
	var a: float = (tgt - e.pos).angle()
	var ln: float = clampf(e.pos.distance_to(tgt) + 80.0, 360.0, 560.0)
	_plant(e, CHARGE_T)
	pose(e, CHARGE_T)
	var w := w_stab(e, a, ln, 80.0, CHARGE_T, 0.15, "追猎·冲锋", {"track": 0.3, "lead": LEAD, "no_kingdom": true, "fx": "charge"})
	_hpcap(w, HIT_CHASE)
	var from: Vector2 = e.pos
	var ts: float = sqrt(1800.0 * ln) / 900.0   # 滑行时长（初速 √(1800·len)，900/s² 减速）
	w.cb = func(ww):
		e.charge = {"t0": g.t, "t1": g.t + ts, "from": from, "ang": float(ww.ang), "len": float(ww.len)}
		_recover(e, ts + CHARGE_REC)
		_fx("dash", from, float(ww.ang), float(ww.len))   # 画面：冲刺残影 + 地上斩痕（mech_fx）
		var dv: Vector2 = Vector2.from_angle(float(ww.ang))
		var km2 = kingdoms()
		if km2 != null:   # 沿冲过的路径按格铺国度（和脚印同一套地块）
			var cl: float = _cell(e)
			var sx: float = cl * 0.5
			while sx < float(ww.len):
				_kadd(e, km2, from + dv * sx, _kr(e), false).erase("_new")
				sx += cl
		later(e, ts, func():
			e.erase("charge")
			_ent(e, {"k": "brake", "pos": e.pos, "ang": dv.angle(), "r": 60.0, "life": 0.4})
			_shock(e)   # 12-03 协调人：大斩只甩 1 道宽而慢的冲击波（补删刃波后的当量）
			_follow(e, 0.1))   # 12-03：刹地 60° 扇 5 道刃波 → 收尾小斩（刹地回身补一刀）
	return CHARGE_T + ts + CHARGE_REC + FOLLOW_T


## ---- F 国度猎斩（② ×3）：沉进国度，依次从离队长最近的 3 块国度里钻出（每块 1.3 秒）：钻出时刃尖聚一团暗红漩涡（0.7 秒预警，
## 锁定 0.5，半宽 26，长 900——11-28 从 700 提到 900、删掉斩光后的 7 发月牙扇），然后朝队长打出一道红色斩光，尽头溅 2 片碎屑；再沉下去，黑影滑到下一块
func _f_hunt(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var km = kingdoms()
	if km == null:
		return -1.0
	var ks: Array = km.list.filter(func(k): return (k.kind == "boss" or k.kind == "chaos") and k.pos.distance_to(g.ppos) > 140.0)
	if ks.is_empty():
		return -1.0
	ks.sort_custom(func(x, y): return x.pos.distance_to(g.ppos) < y.pos.distance_to(g.ppos))
	var pts: Array = ks.slice(0, 3).map(func(k): return k.pos)
	var n: int = pts.size()
	for i in n:
		var p: Vector2 = pts[i]
		var t0: float = 0.3 + 1.0 * i   # 11-30：每块 1.3 → 1.0 秒
		later(e, t0 - 0.3, func():
			_sink(e, 0.3)
			_glide_to(e, [p], maxf(GLIDE, e.pos.distance_to(p) / 0.28)))
		later(e, t0, func():
			e.pos = p
			e.erase("glide")
			e.sunk_until = g.t
			_ent(e, {"k": "vortex", "pos": p, "r": 22.0, "life": 0.7})
			# 12-02：判定长度同处刑 = 锁定时刃尖到队长投影 + 40（上限 900，aim_len），画面沿用处刑整套；三块都带 fx = hunt 给画面认
			var w := w_line(e, (g.ppos - p).angle(), 900.0, 52.0, 0.7, 0.14, "国度猎斩" if i == 0 else "", {"track": 0.2, "pos": p, "aim_len": 900.0, "fx": "hunt"})
			var last: bool = i == n - 1
			w.cb = func(ww):
				_ent(e, {"k": "redslash", "pos": p, "ang": float(ww.ang), "r": float(ww.len), "life": 0.25})
				if last:   # 12-03：每块的 40° 刃波删掉；最后一块斩光后补收尾小斩
					_recover(e, 0.1 + FOLLOW_T + 0.3)
					_shock(e)   # 12-03 协调人：大斩只甩 1 道宽而慢的冲击波（补删刃波后的当量）
					_follow(e, 0.1))
	_sink(e, 0.3)
	return 0.3 + 1.0 * n + FOLLOW_T


## ---- G 皇帝的猎杀（游荡者，② 折线）：在队长前进方向铺 4 块国度（r 140，场地）；然后本体沿 4 块中心逐段冲斩过去
## （800/秒，整条折线一起预警，半宽 40；每段的结算时刻 = 本体走到这段末端的时刻，锁定 ≥0.6）。
## 12-03 重骑士：每到一块国度站定 0.45 秒（落刀 + 停顿）再冲下一段（原来一路不停）；冲完硬直 0.6 秒
const HUNT_PAUSE := 0.45


func _g_hunt(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var km = kingdoms()
	if km == null:
		return -1.0
	var f: Vector2 = _fwd(e)
	var pts: Array = []
	for k in 4:
		pts.append(g.combat.arena_clamp(g.ppos + f * (-150.0 + 170.0 * k), 60.0))
	for k in 4:
		var p: Vector2 = pts[k]
		later(e, 0.15 * k, func(): _kadd(e, km, p, 140.0).erase("_new"))
	var prev: Vector2 = e.pos
	var t := 0.9   # 第一段起冲时刻
	for k in 4:
		var q: Vector2 = pts[k]
		var ln: float = maxf(40.0, prev.distance_to(q))
		var seg_t: float = ln / 800.0
		var w := w_line(e, (q - prev).angle(), ln, 80.0, t + seg_t, 0.20, "皇帝的猎杀" if k == 0 else "", {"pos": prev, "lock": k == 0})
		var qq: Vector2 = q
		var last: bool = k == 3
		w.cb = func(_ww):
			e.erase("glide")
			e.pos = qq
			_ent(e, {"k": "spin", "pos": qq, "r": 50.0, "life": 0.25})
			if last:   # 12-03：每段 60° 刃波 5 道删掉；冲完最后一段补收尾小斩
				_shock(e)   # 12-03 协调人：大斩只甩 1 道宽而慢的冲击波（补删刃波后的当量）
				_follow(e, 0.1)
			_recover(e, 0.6 + FOLLOW_T if last else HUNT_PAUSE)
		later(e, t, func(): _glide_to(e, [qq], 800.0))
		t += seg_t + HUNT_PAUSE
		prev = q
	_plant(e, 0.9)
	return t - HUNT_PAUSE + 0.6 + FOLLOW_T


## ---- 东方感压力层（12-01 标准 Boss 样张，docs/spec/bullets.md §4、docs/393 §10.3 利刃那行 / §15.14）：
## 图案弹幕，规律可学，用水月现行弹（小 = 尖刃菱、中 = 米粒，`boss_bullet_draw` 利刃色带）；不占出招令牌，和处刑 / 同行者 / 国度叠成两层。
## 一幕两种图案逐拍交替（2.6 秒一拍）：
##   A「刃雨」：本体周身 16 枚尖刃对称环（每拍转半格）+ 朝队长 3 连米粒（自机狙）；
##   B「停刃」：本体朝队长甩出 70° 扇 8 枚米粒，飞 0.55 秒后定住（停刃）0.5 秒，再各自重新瞄准队长射出（停滞再瞄准）。
## 二幕两种（2.1 秒一拍）：
##   C「刃雨·双」：两层环反向错位（16 + 16，一层快一层慢）+ 自机狙 5 连；
##   D「刃墙」：队长前方 360 处横着排一堵 600 宽的尖刃墙（间距 34），墙上一个 100 宽的缝（离队长投影位置 ±120 随机），显形 0.6 秒后朝队长推进（130 px/秒）。
## 游荡者：同一套图案，节拍 ×1.25（它靠铺场），刃墙改从离队长最近的国度一侧推过来。
## 单发 4%（不吃 pat_x）；画面：`move_name` 记图案名，起手 `pose(e, 0.25)`（挥刃）
const DM_BEAT := [2.6, 2.1]   # 12-03 重骑士（§15.26）2.6 / 2.1 → 3.4 / 2.8；同日大斩 + 小斩删掉刃波后当量掉一半 → 回到 2.6 / 2.1（§15.27）


func _bpct(e: Dictionary) -> float:
	return 0.04 / maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))


func _danmaku(e: Dictionary, km) -> void:
	if _sunk(e) or e.get("coma", false):
		return
	if not e.has("dm_t"):
		e.dm_t = g.t + 3.0
	if g.t < float(e.dm_t) or _quiet(e):
		return
	var p2: bool = act_i(e) >= 1
	e.dm_t = g.t + float(DM_BEAT[1 if p2 else 0]) * (1.25 if _wand(e) else 1.0)
	e.dm_n = int(e.get("dm_n", 0)) + 1
	var odd: bool = int(e.dm_n) % 2 == 1
	var c: Vector2 = e.pos
	var pc: float = _bpct(e)
	pose(e, 0.25)
	if not p2 and odd:   # A 刃雨
		var rot: float = float(e.dm_n) * PI / 12.0   # 12-01 合并（§15.16）：16 小 → 12 大（每拍仍转半格，r150 处角向净缝 49 → 58），自机狙 3 中 → 1 重
		later(e, 0.25, func():
			ring(e, e.pos, 12, 150.0, 2, pc, [], rot, {"life": 4.0, "hold": 0.25})
			aim(e, e.pos, 1, 0.0, 230.0, 3, pc, {"life": 3.0}))
	elif not p2:   # B 停刃
		var a: float = (g.ppos - c).angle()
		later(e, 0.25, func():
			for i in 5:   # 12-01 合并：8 中 → 5 大（扇角不变）
				var aa: float = a + lerpf(-deg_to_rad(35.0), deg_to_rad(35.0), float(i) / 4.0)
				shot(e, e.pos, aa, 220.0, 2, pc, {"life": 0.55})
				var stop: Vector2 = e.pos + Vector2.from_angle(aa) * 220.0 * 0.55
				later(e, 0.55, func():   # 原处定住 0.5 秒（显形），再朝队长当下位置射出
					shot(e, stop, (g.ppos - stop).angle(), 240.0, 2, pc, {"hold": 0.5, "life": 3.0})))
	elif odd:   # C 刃雨·双
		var rot2: float = float(e.dm_n) * PI / 12.0   # 12-01 合并：两层 16 小 → 两层 12 大，自机狙 5 中 → 2 重
		later(e, 0.25, func():
			ring(e, e.pos, 12, 170.0, 2, pc, [], rot2, {"life": 3.8, "hold": 0.25})
			ring(e, e.pos, 12, 110.0, 2, pc, [], -rot2 + PI / 12.0, {"life": 5.0, "hold": 0.25})
			aim(e, e.pos, 2, deg_to_rad(10.0), 240.0, 3, pc, {"life": 3.0}))
	else:   # D 刃墙
		var src: Vector2 = c
		if _wand(e) and km != null:
			var k: Dictionary = _near_kingdom(e, g.ppos, km)
			if not k.is_empty():
				src = k.pos
		var dirv: Vector2 = (g.ppos - src).normalized() if g.ppos.distance_to(src) > 1.0 else Vector2.RIGHT
		var nrm: Vector2 = dirv.orthogonal()
		var mid: Vector2 = g.ppos - dirv * 360.0
		var gap: float = g.rng_enemy.randf_range(-120.0, 120.0)
		e.move_name = "刃墙"
		e.move_t = g.t
		var x := -300.0
		while x <= 300.0:
			if absf(x - gap) > 55.0:   # 12-01 合并：间距 34 小弹 → 48 大弹（墙内净缝 24 → 28）；缺口排除区 ±50 → ±55，净宽不比原来窄
				shot(e, mid + nrm * x, dirv.angle(), 130.0, 2, pc, {"hold": 0.6, "life": 6.0})
			x += 48.0


## 主轴：它的国度碎掉（mech_kingdom._break 通知）；6 秒内碎 3 块 → 踉跄 2.5 秒、受伤 ×1.5
func on_kingdom_break(e: Dictionary) -> void:
	var hist: Array = e.get("kb_hist", [])
	hist.append(g.t)
	hist = hist.filter(func(t): return g.t - float(t) <= 6.0)
	e["kb_hist"] = hist
	if hist.size() >= 3:
		e.kb_hist = []
		g.combat.start_break(e, 2.5)
		vuln(e, 2.5, 1.5 / maxf(0.01, Bal.v("boss/break_mult", 1.4)))


## ---- 占位画面（fx-declutter 换正式特效）：黑毯 = 铺开的暗带；大刃片 = 旋转的黑菱形；刀光 = 暗红月牙；红漩 = 暗红螺旋；
## 沉入 = 黑影椭圆 + 一截刃尖
func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.blade_draw(e)   # 正式特效（themes/sami/mech/mech_fx.gd，docs/401 §11；同行者残影也在那边画）；没有 fx 机制时画下面的占位
		return
	for sh in e.get("shades", []):   # 同行者（占位：半透明黑影 + 刃尖；举刀时刃尖发红）
		var sp: Vector2 = sh.pos
		cv.draw_set_transform(sp, 0.0, Vector2(1.0, 1.4))
		cv.draw_circle(Vector2.ZERO, 14.0, Color(0.05, 0.04, 0.07, 0.55))
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var hot: bool = float(sh.get("swing", 0.0)) > g.t
		cv.draw_line(sp + Vector2(6, -6), sp + Vector2(16, -26), Color(0.85, 0.1, 0.15, 0.95) if hot else Color(0.75, 0.78, 0.85, 0.6), 2.0)
	var cb: Color = col(e)
	var red := Color(0.62, 0.08, 0.12)
	if _sunk(e):
		cv.draw_set_transform(e.pos, 0.0, Vector2(1.0, 0.45))
		cv.draw_circle(Vector2.ZERO, float(e.r) * 1.3, Color(0.03, 0.03, 0.05, 0.85))
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		cv.draw_line(e.pos + Vector2(4, -2), e.pos + Vector2(10, -20), Color(0.9, 0.92, 0.96, 0.9), 2.0)
	for x in e.get("ents", []):
		var fade: float = clampf(1.0 - float(x.t) / maxf(0.05, float(x.life)), 0.0, 1.0)
		match str(x.k):
			"slash":
				cv.draw_arc(x.pos, float(x.r) * 0.85, float(x.ang) - PI / 3.0, float(x.ang) + PI / 3.0, 24, Color(red.r, red.g, red.b, 0.8 * fade), 10.0)
			"upslash", "spin", "slam", "brake":
				cv.draw_arc(x.pos, float(x.r) * 0.7, 0.0, TAU, 32, Color(red.r, red.g, red.b, 0.75 * fade), 8.0)
			"vortex":
				for j in 3:
					var a0: float = float(x.t) * 9.0 + TAU * j / 3.0
					cv.draw_arc(x.pos + Vector2(0, -24), 6.0 + 5.0 * j, a0, a0 + 2.2, 10, Color(0.75, 0.1, 0.15, 0.9), 2.5)
			"burst":   # 从黑雾里冲出来：一团向冲出方向喷开的黑雾（占位）
				for j in 5:
					var q: Vector2 = x.pos + Vector2.from_angle(float(x.ang) + (j - 2) * 0.35) * (20.0 + 50.0 * (1.0 - fade))
					cv.draw_circle(q, 14.0 * fade + 4.0, Color(0.04, 0.04, 0.06, 0.7 * fade))
			"redslash":
				cv.draw_line(x.pos, x.pos + Vector2.from_angle(float(x.ang)) * float(x.r), Color(0.9, 0.12, 0.15, 0.85 * fade), 6.0)


## 机器人主轴（同前）：没有 axis_do 覆写 = 走 mech_kingdom.bot_score（不站国度）+ 通用躲招


## 测试台逐招对账：没有名字的后续段（第 2、3 发、回程、碎片圈…）记到最近一次有名字的招下（boss_trial.move_tag 读 mv）
func _warn(e: Dictionary, shape: String, dur: float, d: Dictionary) -> Dictionary:
	if str(d.get("name", "")) != "":
		e["cur_mv"] = str(d.name)
	elif not d.has("mv"):
		d["mv"] = str(e.get("cur_mv", ""))
	return super(e, shape, dur, d)


## 中期 Boss 的弹按自己写的 life 消失，不吃场地续飞（shot_pool._arena_fly 会给出界前的弹续 6 秒；11-26 雪祀慢雪片因此叠满 150 上限）
func shot(e: Dictionary, pos: Vector2, ang: float, spd: float, tier: int, pct: float, o := {}) -> void:
	var n0: int = g.ebullets.size()
	super(e, pos, ang, spd, tier, pct, o)
	if g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["no_extend"] = true

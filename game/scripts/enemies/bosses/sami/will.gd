## “萨米的意志”（结局一 越过群山）：招式按 docs/393 §11.5（19 招），范围按 §12.4 / 359 §2.6 威慑下限。
## 固定在场地北侧中央、不动（场地型，位移下限豁免）；主轴「借银凇」：场上 5 棵积雪银凇，瞄队长的那列冰凌经过完好的银凇就砸它一下，落下来的照样穿过去（12-16 用户：招式不受地形影响）
## （队长站在树后时砸 1 次就碎 → 开破绽窗口，平时有「冰甲」，倍率都在 base_taken，docs/392 §15.1；银凇原地塌落，隔 boss/will_regrow 秒重新长出）。整只的读法：把冰凌引到银凇上。
## 一幕：冰凌林 / 冰凌连落 / 雪震 / 雪浪；二幕：暴风雪 / 自然涌动 / 鹿角 / 冰峰；银凇塌落（自动）；
## 三幕（12-09 用户定）：雪崩 / 冰河 / 冰凌交叉 / 冰凌列落；叹息段（最后一道卡点后）：崩落 / 寒息 / 冰凌。
## 破绽（11-26 定招，12-07 用户改：意志完全不动、不跪，docs/393 §3.1）：银凇被冰凌砸碎后开破绽窗口（boss/will_brk_len，现在 10 秒；受伤 ×2.2、不出新招），只靠破绽环表示，本体留在北侧原位。
## 会主轴 = 引冰凌砸树开破绽窗口；不理主轴 = 冰甲（boss/will_armor，现在 ×0.65；12-18 v9d 用户批 A：0.25 → 0.5）。
## 12-18 v9d 用户批 B：砸碎银凇开破绽时，塌树处伸出一截冰根（部件，自动攻击先打），打它的伤害原样转给意志；本体仍不动。
## 12-18 v10（用户批：意志按阵亡率 + 用时算，加强靠弹幕密度 / 威胁 / 压迫走位，不加生命）：旋钮全在 V10_* 常量，docs/393 §19.5。
## 12-19 v11（用户批）：pat_x_will 7 → 4、雪浪 / 暴风雪前沿 / 冰峰 / 雪崩降到 11–12%，单发落最大生命 20–35%；弹体另乘 bul_x_will，密度 will_dens 3.0、冷却 cd_x_will 0.38，docs/393 §19.7。
## 持续威压（不算招）：每幕开头和每次过卡点，从本体往南压一道（_press）；boss/will_canon 开着时画成它的目光，叫「注视」。
## 11-28 表现改版（docs/393 §14.7）：主要表现 = 天气 / 地形。常驻落雪不再判伤（只留画面，交特效）；雪浪从弧形弹改成推进的积雪面；
## 暴风雪挪到二幕（压到场地 1/2），三幕起北侧 1/3 常驻雪幕（3% / 秒 + 寒冷）。12-09 删冰凌斜落、群山回响改冰凌列落。
## 画面在 themes/sami/mech/mech_fx.gd（_warn_final / final_draw）和 will_canon.gd（照原作改，docs/448 §11），这里的 draw 只剩兜底。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"

const COL_W := 80.0        # 冰凌列宽（§12.4：64 → 80，冰凌实体可见半径约 24）
const TREE_R := 26.0
const SHADOW_HW := 40.0    # 银凇身后阴影半宽
# 12-18 v10 加强旋钮（docs/393 §19.5）
const V10_STORM := [7.0, 8.0, 9.0]    # 风暴段时长（原 5 / 6 / 7）
const V10_CALM := [4.0, 3.0, 2.5]     # 平静段时长（原 6 / 5 / 4）
const V10_DRZ_IV := 1.4               # 平静段冰凌一拍（原 2.0）；再除以 boss/will_dens
const V10_CURTAIN := [1.3, 0.95, 0.8, 0.8]   # 雪帘一排间隔（原 2.0 / 1.4 / 1.2 / 1.2）；再除以 boss/will_dens
# 另有 balance.json boss/cd_x_will（出招冷却倍率）、boss/pat_x_will（只乘招式与弹幕，接触伤害不变）
const V10_SHARD_SPD := 185.0          # 风暴段冰柱崩锥速度（原 160）


## 画面照原作改（themes/sami/mech/will_canon.gd，docs/448 §11，缺省 0）：预警里的 wk = 哪一种画法，只给画面看
func _canon() -> bool:
	return Bal.v("boss/will_canon", 0.0) > 0.0


func _ice_shape() -> String:
	return "icicle" if _canon() else "diamond"


## 招式崩出来的冰锥画多大（只管画，判定不变）：冰凌崩的 8，冰桩、冰峰崩的小一档 7，雪帘 6（雪震的两圈、暴风雪的雪粒是雪团 4.5，见 _snow）；和判定的比值都在 1.0–1.6（docs/452 §1）
func _ice_r(tier := 1) -> float:
	return 8.0 if _canon() and tier > 0 else 7.0


## 招名（只换显示的字，moves() 里的键不动）：照原作改以后，这几招画的就是冰藤
const NAMES := {"雪震": "冰藤环生", "冰河": "冰藤蔓行", "冰根": "冰藤", "本体压迫": "注视"}


func _move_nm(nm: String) -> String:
	return NAMES.get(nm, nm) if _canon() else nm


## 本体动作照原作（docs/452a，只画）：空 = 攻击（顶一下刺，落冰凌用）；surge = 刺沉下去，出手那一刻顶到最高、撑住（自然涌动）；
## sigh = 整个身子往下压，出手那一刻顶起来。rel 秒后出手，出手后再撑 hold 秒；tag = 撑多久由 _hold 改
func _body(e: Dictionary, rel: float, act := "", hold := 0.0, tag := "") -> void:
	if not _canon():
		return
	var x := {}
	if hold > 0.0:
		x["hold"] = hold
	if tag != "":
		x["tag"] = tag
	pose(e, rel, act, x)


## 带这个记号的那一下撑到 until 为止（冰峰还在长就一直撑着，队友挣开了就放下）
func _hold(e: Dictionary, tag: String, until: float) -> void:
	for sp in e.get("pose_q", []):
		if str(sp.get("tag", "")) == tag:
			sp["hold"] = maxf(0.05, until - float(sp.rel))


## 身子闲着：点过名的专用动作没有还没打出来的，上一下也放完了（主拍那种顶一下刺随时可以打断，不算）
func _body_free(e: Dictionary) -> bool:
	return e.get("pose_q", []).all(func(sp): return not sp.has("act") or g.t > float(sp.rel) + float(sp.get("hold", 0.0)) + 0.4)


## 没有预警可跟的两处起手：平静段最后一秒沉下去、风暴起的那一刻顶起来；召唤前一秒也顶一下
func _body_tick(e: Dictionary, brk: bool) -> void:
	if not _canon() or e.get("coma", false):
		return
	var u: float = float(e.get("br_end", 0.0)) - g.t
	if act_i(e) < 3 and not brk and not e.get("br_storm", true) and u > 0.0 and u <= 1.0 and float(e.get("br_told", -1.0)) != float(e.br_end):
		if Bal.v("boss/will_slot", 0.0) > 0.0:
			if u < 0.4 or g.t < float(e.get("strike_end", 0.0)) + 0.2:
				return
			e["strike_end"] = float(e.br_end)
		e["br_told"] = e.br_end
		_body(e, u, "surge", 0.3)
	if Bal.v("boss/will_slot", 0.0) > 0.0:
		return
	var c: float = float(e.get("call_t", 0.0)) - g.t
	if act_i(e) >= 2 and c > 0.0 and c <= 1.0 and float(e.get("call_told", -1.0)) != float(e.call_t):
		e["call_told"] = e.call_t
		if _body_free(e):
			_body(e, c, "surge", 0.5)


## ---- 召唤、注视、叹息排队出手（12-23 用户定，docs/448 §11.10）：这三样不走选招，原来到点就放，常和正在打的招撞在一起，身体只能做一个动作。
## 现在等手上这一招打出去 OWN_GAP 秒再起手，从到点到打出来这段不挑新招
const OWN_GAP := 0.4
## 每招从出手到最后一下打出来要几秒（没写的 0.8）
const STRIKE := {"冰凌连落": 2.0, "雪震": 2.3, "冰凌林": 1.6, "暴风雪": 1.0, "鹿角": 1.4, "冰峰": 0.9, "雪崩": 2.2, "冰河": 1.2, "冰凌列落": 3.2, "崩落": 1.0}
const CALL_WIND := 1.0


func cast(e: Dictionary, m: Array, dir: Vector2, dist: float) -> float:
	var busy: float = super(e, m, dir, dist)
	if busy >= 0.0:
		e["strike_end"] = g.t + float(STRIKE.get(str(m[0]), 0.8))
	return busy


## f(e) 返回从起手到打出来几秒；delay 秒后到点，先到点的先放
func _own(e: Dictionary, f: Callable, delay := 0.0) -> void:
	if not e.has("own_q"):
		e["own_q"] = []
	e.own_q.append([g.t + delay, f])
	e.own_q.sort_custom(func(a, b): return float(a[0]) < float(b[0]))


func _own_tick(e: Dictionary) -> void:
	if Bal.v("boss/will_slot", 0.0) <= 0.0 or e.get("coma", false):
		return
	if act_i(e) >= 2:
		if not e.has("call_t"):
			e["call_t"] = g.t + CALL_WIND
		if g.t >= float(e.call_t) - CALL_WIND:
			e.call_t = float(e.call_t) + 20.0
			_own(e, _call)
	var q: Array = e.get("own_q", [])
	if q.is_empty() or g.t < float(q[0][0]):
		return
	if g.t < float(e.get("strike_end", 0.0)) + OWN_GAP:
		e.busy_t = maxf(float(e.get("busy_t", 0.0)), g.t + 0.1)   # 轮到它了：等着，不挑新招
		return
	var it: Array = q.pop_front()
	var dur: float = float((it[1] as Callable).call(e))
	if OS.has_environment("WILL_LOG"):
		print("OWN t=%.2f late=%.2f dur=%.1f act=%d %s" % [g.t, g.t - float(it[0]), dur, act_i(e), (it[1] as Callable).get_method()])
	e["strike_end"] = g.t + dur
	e.busy_t = maxf(float(e.get("busy_t", 0.0)), g.t + dur + OWN_GAP)


func _call(e: Dictionary) -> float:
	_body(e, CALL_WIND, "surge", 0.5)
	later(e, CALL_WIND, func(): _call_in(e))
	return CALL_WIND


func _call_in(e: Dictionary) -> void:
	var n: int = int(Bal.v("boss/will_call", 0.0))
	summon(e, "uterer2" if n > 0 else "husk", n if n > 0 else 4, 160.0, center(e))


func _ar(e: Dictionary) -> float:
	return float(D.ENEMIES[e.type].get("arena_r", 520.0))


func _north(e: Dictionary) -> float:
	return center(e).y - _ar(e) * 0.5


func _south(e: Dictionary) -> float:
	return center(e).y + _ar(e) * 0.95


func _trees_alive(e: Dictionary) -> Array:
	return e.get("trees", []).filter(func(t): return float(t.dead_t) < 0.0)


## 点 p 在不在某棵完好银凇身后的阴影里（北边来的东西被树挡住）
func _in_shadow(e: Dictionary, p: Vector2) -> bool:
	for t in _trees_alive(e):
		if absf(p.x - t.pos.x) < SHADOW_HW and p.y > t.pos.y:
			return true
	return false


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	e.cd_k = Bal.v("boss/cd_x_will", 1.0)   # 12-18 v10：出招冷却倍率（同中期 Boss 的 cd_x_<种类>）
	if _canon():
		tint2_col = Color.WHITE   # 原作半血后身上不变色，换成绕身的风加倍
		e["no_glow"] = true       # 眼睛自己会亮（will_canon._eyes），不再另点暖色光点
		if not e.has("pose_warm"):   # 动作帧条一帧读一条，第一次放招不卡
			e["pose_warm"] = BossPose.strips(str(e.tex))
		elif not e.pose_warm.is_empty():
			g.world._lazy_tex(str(e.pose_warm.pop_back()))
	tick(e, dt)
	obst_tick(e)
	var c: Vector2 = center(e)
	var home: Vector2 = c + Vector2(0, -_ar(e) * 0.55)
	var brk: bool = float(e.get("tree_vuln", 0.0)) > g.t   # 破绽窗口（打碎银凇后 boss/will_brk_len 秒）
	e.pos = home   # 12-07 用户：意志完全不动（docs/393 §3.1），钉在 home；原「滑到碎树前跪 8 秒 + 冰甲碎屑」是本作自加演出，删掉
	if not e.has("trees"):
		e["trees"] = []
		for p in [Vector2(-240, -40), Vector2(0, 70), Vector2(240, -40), Vector2(-130, 200), Vector2(130, 200)]:
			e.trees.append({"pos": c + p, "hits": 0, "dead_t": -1.0, "orig": c + p})
		e["tree_c"] = c
	if (e.tree_c as Vector2).distance_to(c) > 1.0:   # 场地中心出场后才冻结到缩圈圆心（11-26 seed 1：银凇留在旧中心、离场地 600 px，一局砸不到）
		var sh: Vector2 = c - (e.tree_c as Vector2)
		for t in e.trees:
			t.pos += sh
			t.orig += sh
		e.tree_c = c
	for t in e.trees:
		if float(t.dead_t) > 0.0 and g.t - float(t.dead_t) > Bal.v("boss/will_regrow", 20.0) and not e.get("fell", false):   # 12-19 v12：银凇重生秒数做成旋钮
			t.dead_t = -1.0
			t.hits = 0
	# 12-16 用户：招式不受地形影响，弹穿过银凇（原「银凇挡雪：弹碰到完好银凇就停」删掉）；树后阴影现在只挡三幕常驻的雪幕（_tick_curtain）
	# 每幕开头 / 过卡点：本体阴影南压
	if act_i(e) != int(e.get("press_act", -1)):
		e.press_act = act_i(e)
		if Bal.v("boss/will_slot", 0.0) > 0.0:
			_own(e, _press, 0.9)
		else:
			later(e, 0.9, func(): _press(e))
	if Bal.v("boss/will_slot", 0.0) <= 0.0 and act_i(e) >= 2 and g.t >= float(e.get("call_t", 0.0)):
		e.call_t = g.t + 20.0
		_call_in(e)
	_own_tick(e)
	_body_tick(e, brk)
	_root_tick(e)
	_tick_surge(e)
	_tick_breath(e, dt)
	_tick_river(e, dt)
	_tick_swave(e)
	_tick_aval(e)
	_tick_curtain(e)
	_snowfall(e, dt)
	if act_i(e) >= 3 and not e.get("fell", false):
		e.fell = true
		_fall(e)
		e["strike_end"] = g.t + 1.0
	if not e.get("sighed", false) and e.hp <= e.maxhp * 0.03 and act_i(e) >= 3:
		e.sighed = true
		if Bal.v("boss/will_slot", 0.0) > 0.0:
			_own(e, _sigh, -99.0)
		else:
			_sigh(e)
	if brk:
		return   # 破绽窗口里不出新招（已排好的冰凌照落）
	if not _storm(e):
		_drizzle(e)
		return   # 平静段：不出招，只落零星冰凌
	pick(e, ready, dir, dist)


func moves(e: Dictionary) -> Array:
	match act_i(e):
		0:
			# 12-03 节奏卡（docs/393 §16.3）：每幕 4 招 + 个性；「冰凌」已是平静段主拍，不再当招
			return [["冰凌林", 10.0, 0.0, 9999.0, _m_forest], ["冰凌连落", 9.0, 0.0, 9999.0, _m_triple], ["雪震", 8.0, 0.0, 9999.0, _m_quake],
				["雪浪", 7.0, 0.0, 9999.0, _m_wave]]
		1:
			# 12-03 §16.7：冻原删（和雪浪同型）、冰凌双列并成半血后的主拍规则（原作「半血后冰凌 2 列」，_drizzle 已做）、冰峰提前到二幕
			return [["暴风雪", 16.0, 0.0, 9999.0, _m_blizzard], ["自然涌动", 14.0, 0.0, 9999.0, _m_surge], ["鹿角", 10.0, 0.0, 9999.0, _m_antler],
				["冰峰", 11.0, 0.0, 9999.0, _m_peaks]]
		2:
			# 12-07 用户：最终 Boss 招式不跨幕复用（10-28 规矩）→ 暴风雪 / 冰峰只留二幕；12-09 用户：删冰凌斜落、群山回响改冰凌列落，三幕 4 招（docs/393 §17.5）
			return [["雪崩", 15.0, 0.0, 9999.0, _m_aval], ["冰河", 12.0, 0.0, 9999.0, _m_river], ["冰凌交叉", 10.0, 0.0, 9999.0, _m_cross],
				["冰凌列落", 9.0, 0.0, 9999.0, _m_echo]]
	return [["崩落", 12.0, 0.0, 9999.0, _m_fall], ["寒息", 10.0, 0.0, 9999.0, _m_breath], ["冰凌", 4.0, 0.0, 9999.0, _m_lance]]


func all_moves(e: Dictionary) -> Array:
	var out: Array = []
	for a in [0, 1, 2, 3]:
		var keep: int = int(e.get("gates_passed", 0))
		e["gates_passed"] = a
		for m in moves(e):
			if not out.any(func(x): return x[0] == m[0]):
				out.append([m[0], m[1], 0.0, 9999.0, m[4]])
		e["gates_passed"] = keep
	out.append(["叹息", 99.0, 0.0, 9999.0, _m_sigh])
	return out


## 主轴收益（docs/392 §15.1 A「冰甲」）：平时受伤 ×boss/will_armor（现在 0.65）；银凇碎后 boss/will_brk_len 秒里 ×2.2
func base_taken(e: Dictionary) -> float:
	return Bal.v("boss/will_armor", 0.5) if float(e.get("tree_vuln", 0.0)) <= g.t else 2.2   # 12-19 v12：冰甲倍率做成旋钮（缺省 0.5 = 12-18 用户批值）


## ---- 冰凌列：以 x 为列（宽 80），从北往南每 0.2 秒落一根，一直落到场地南边（12-16 用户：不受地形影响，不再停在银凇 / 冰桩 / 冰峰前）；
## 瞄队长的那一列经过完好银凇时仍记一次砸树（破绽主轴不变）
func _column(e: Dictionary, x: float, nm: String, delay := 0.0, pct := 0.12, aimed := true, crater := false, roll := false) -> void:
	var beat: bool = e.get("drizzling", false)   # 平静段主拍的列（落地时只算一次，later 执行时 drizzling 已复位）
	var on_tree := false
	if aimed:
		for t in _trees_alive(e):
			if absf(g.ppos.x - t.pos.x) < SHADOW_HW and g.ppos.y > t.pos.y:
				x = t.pos.x   # 队长躲在银凇身后：瞄队长的冰凌正落在这棵树上（站对了就一定砸得到，不靠提前量碰运气）
				on_tree = true
				break
	# 12-18 用户（v8 约 6 秒好几根 / 两排叠在一起）：同时在场的列互相错开——和还没落完的列 x 距离 < 1 列宽就往旁边挪一格
	# （先挪向离队长远的一侧，再另一侧，最多 3 格），同一排不会再叠影
	# 12-18 v9c（协调人：v9 把瞄队长那列挪离银凇，砸树破绽从 2.7 掉到 0.56 次 / 100 秒）：对准银凇的那一列不参与错开、原地落下砸树，
	# 它照样记进在场列表，之后的列去避开它（已经在落的旧列来不及挪，这种情况允许和它叠一次）
	var live: Array = e.get("col_live", []).filter(func(cl): return float(cl[1]) > g.t)
	var x_want: float = x
	var sd0: float = 1.0 if x >= g.ppos.x else -1.0
	for off in ([0.0] if on_tree else [0.0, sd0, -sd0, 2.0 * sd0, -2.0 * sd0, 3.0 * sd0, -3.0 * sd0]):
		var xt: float = x_want + off * COL_W
		if not live.any(func(cl): return absf(float(cl[0]) - xt) < COL_W * 0.95):
			x = xt
			break
	var y0c: float = _north(e)
	live.append([x, g.t + delay + 0.2 * (int((_south(e) - y0c) / COL_W) + 1) + 1.0])
	e["col_live"] = live
	if not e.has("last_cols"):
		e["last_cols"] = []
	e.last_cols.append(x)
	if e.last_cols.size() > 4:
		e.last_cols.pop_front()
	var y0: float = _north(e)
	var y1: float = _south(e)
	var tree = null
	for t in _trees_alive(e):
		if absf(t.pos.x - x) < COL_W * 0.6 and t.pos.y > y0 and (tree == null or t.pos.y < tree.pos.y):
			tree = t
	var stop_y: float = y1
	var k := 0
	var y: float = y0
	var nk: int = int((stop_y - y0) / COL_W) + 1
	while y <= stop_y:
		later(e, delay + 0.2 * k, _lance_at.bind(e, Vector2(x, y), nm if k == 0 else "", pct, crater, beat and k % 2 == 1, roll and k == nk - 1))
		y += COL_W
		k += 1
	if tree != null and aimed:
		later(e, delay + 0.2 * int((tree.pos.y - y0) / COL_W) + 0.8, func(): _tree_hit(e, tree))   # 只有瞄队长的那一列算砸银凇（主轴靠站位，不靠运气，11-26 测试台）


func _lance_at(e: Dictionary, p: Vector2, nm: String, pct: float, crater := false, beat := false, roll := false) -> void:
	var w := w_circle(e, p, COL_W * 0.5, 0.8, pct, nm, {"skin": "ice_lance", "lock": nm != "", "crater": crater})
	var storm: bool = _storm(e)
	w.cb = func(_ww):
		if storm or beat:
			# 11-30 压力层：风暴段冰柱破土即碎，向东西两侧各崩 1 枚冰锥（160 px/秒，飞 300）；
			# 12-16 §18：平静段主拍的列也崩（隔一根一对，慢一档 130），平静段不再整段空屏
			for sd in [-1.0, 1.0]:
				shot(e, p, (0.0 if sd > 0.0 else PI) + 0.15 * sd, V10_SHARD_SPD if storm else 130.0, 1, 0.05, {"life": 1.9, "hold": 0.2, "bshape": _ice_shape(), "bR": _ice_r()})
		if roll:
			# 12-16 §18 冰凌连落：每列最后一根落地，向东西各滚出一串 3 枚雪球（贴地，快慢错开读成一串）
			for sd in [-1.0, 1.0]:
				for i in 3:
					shot(e, p + Vector2(sd * 12.0, 6.0), 0.0 if sd > 0.0 else PI, 110.0 + 30.0 * float(i), 1, 0.03, _snow({"life": 3.0, "bshape": "orb", "bR": 6.0}))


## ---- 呼吸（11-30 角色节奏「风雪」，docs/393 §15.7）：平静段 → 风暴段交替。平静段只落零星冰凌、不出招；风暴段招式连着出（冷却在平静段照常走完，
## 一进风暴就猛扑），冰柱碎出冰锥。各幕多长见 V10_CALM / V10_STORM；叹息段一直是风暴。
## 原作依据：攻击间隔 6.0（全场最慢）、自然涌动冷却 60；深寒造像「暴风雪装置」周期启动
func _storm(e: Dictionary) -> bool:
	var ai: int = act_i(e)
	if ai >= 3:
		return true
	if not e.has("br_end"):
		e["br_storm"] = false
		e["br_end"] = g.t + 3.0
	if g.t >= float(e.br_end):
		e.br_storm = not bool(e.br_storm)
		e.br_end = g.t + (float(V10_STORM[ai]) if e.br_storm else float(V10_CALM[ai]))
		if e.br_storm:
			e.move_name = "风暴"
			e.move_t = g.t
			if not _canon():
				pose(e, 0.3)
	return bool(e.br_storm)


## 平静段的零星冰凌：每 V10_DRZ_IV ÷ boss/will_dens 秒一拍，瞄队长（主轴照常：引冰凌砸银凇）。
## 每拍 2 列，第二列落在队长左 / 右 160 处（逐拍交替）；生命 ≤50% 起两侧各一列（原作半血后冰凌多一列），平静段读法 = 站在两列中间
func _drizzle(e: Dictionary) -> void:
	if g.t < float(e.get("drz_t", 0.0)) or e.get("coma", false):
		return
	e.drz_t = g.t + V10_DRZ_IV / maxf(0.2, Bal.v("boss/will_dens", 1.0))
	e.drizzling = true
	_column(e, g.ppos.x, "", 0.0, 0.10, true)
	# 12-18 v10：第二列从开场就落（队长左 / 右 160 逐拍交替，不吸附银凇）；半血后两侧各一列，平静段读法 = 站在两列中间的通道里
	e.drz_n = int(e.get("drz_n", 0)) + 1
	if int(e.drz_n) % 3 == 1 and float(e.get("br_end", 0.0)) - g.t > 1.8 and _body_free(e):
		_body(e, 0.8)   # 主拍约半秒一列：每三拍顶一下刺，第一根砸下来那一刻顶到最高；雪浪还举着、注视还没压完时不插进来
	var sd: float = 160.0 if int(e.drz_n) % 2 == 0 else -160.0
	_column(e, g.ppos.x + sd, "", 0.0, 0.10, false)
	if float(e.hp) <= float(e.maxhp) * 0.5:
		_column(e, g.ppos.x - sd, "", 0.0, 0.10, false)
	e.drizzling = false


func _tree_hit(e: Dictionary, t: Dictionary) -> void:
	if float(t.dead_t) > 0.0:
		return
	if not (absf(g.ppos.x - t.pos.x) < SHADOW_HW and g.ppos.y > t.pos.y):
		return   # 只有队长站在这棵树身后（借银凇）时砸碎才算，误砸不算（11-26 测试台：不理主轴也有 26% 时间在窗口里）
	t.hits = int(t.hits) + 1
	if t.hits >= 1:   # 11-26 测试台：挨 1 次就碎（2 次时窗口只占约 10%，会主轴拉不开）
		t.dead_t = g.t
		var bl: float = Bal.v("boss/will_brk_len", 8.0)   # 12-19 v12：破绽窗口秒数做成旋钮
		e["tree_vuln"] = g.t + bl
		e["brk_len"] = bl
		e["break_ring_until"] = g.t + bl
		_collapse_tree(e, t)
		_root_spawn(e, t)


## 12-18 v9d（用户批 B，docs/393 §19.3）：冰凌砸碎银凇开破绽时，塌树处朝南（队长站的那侧）伸出一截冰根，破绽窗口里一直在。
## 冰根 = 部件（e.part，自动攻击先打、金色描边），带 dmg_to：打它的伤害原样转给意志本体结算（combat._damage），自己不掉血。
## 生命跟意志同步，按「当前生命 %」结算的效果打它和打本体一样，不会因为冰根生命大而放大。本体仍钉在北侧不动（12-07）。
func _root_spawn(e: Dictionary, t: Dictionary) -> void:
	var old = e.get("ice_root")
	if old is Dictionary and not old.dead:
		old.dead = true
	var p: Vector2 = (t.orig as Vector2) + Vector2(0, 28)
	var o: Dictionary = g.spawner.spawn_enemy("husk", p)
	o.name = _move_nm("冰根")
	o.tex_move = false
	o.tex_attack = false
	o.r = 24.0
	o.r0 = 24.0
	o.xp = 0.0
	o.dmg = 0.0
	o.spd = 0.0
	o.ai = "static"
	o.affix = ""
	o.shield_hp = 0.0
	o.maxhp = e.maxhp
	o.hp = e.hp
	o.dmg_to = e
	o.ice_root = true
	o.root_p = p
	o.no_shadow = true
	if _canon():
		g.set_meta("no_shadow_on", true)   # 藤断口自己带雪堆，不要怪物那种圆影子（world._draw_shadows）
	o["dcs"] = true
	o.part = true
	g.enemies_sys.part_add(o)
	e["ice_root"] = o


func _root_tick(e: Dictionary) -> void:
	var o = e.get("ice_root")
	if not (o is Dictionary) or o.dead:
		return
	if e.dead or float(e.get("tree_vuln", 0.0)) <= g.t:
		o.dead = true
		o.part = false
		return
	o.pos = o.root_p   # 不被击退 / 推挤挪走
	o.maxhp = e.maxhp
	o.hp = maxf(e.hp, 1.0)


## 银凇塌落（自动，二 / 三幕）：树周 8 个小落点 r20 原地塌下
func _collapse_tree(e: Dictionary, t: Dictionary) -> void:
	# docs/429 第 5 项：塌落白环删掉（银凇塌落 = 碎块 + 冰雾）
	if act_i(e) < 1:
		return
	for i in 8:
		var p: Vector2 = t.pos + Vector2.from_angle(TAU * i / 8.0) * (34.0 + 16.0 * (i % 2))
		w_circle(e, p, 20.0, 0.8, 0.10, "银凇塌落" if i == 0 else "", {"lock": false, "pose": false} if _canon() else {"lock": false})   # 树自己塌的，本体不动


## ---- 本体压迫：往南一道，长 1.21 倍场地半径、半宽 120（预警 1.2），里头 10%；boss/will_canon 开着时画成目光（注视）
func _press(e: Dictionary) -> float:
	var ln: float = _ar(e) * 0.55 + _ar(e) * 0.66
	var free: bool = Bal.v("boss/will_slot", 0.0) > 0.0 or _body_free(e) and act_i(e) < 3
	w_line(e, PI * 0.5, ln, 120.0, 1.2, 0.10, "", {"track": 0.0, "lock": false, "skin": "mc_line", "wk": "gaze"})
	if free:
		_body(e, 1.2, "sigh")
	return 1.2


## ---- 一幕
func _m_lance(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_column(e, g.ppos.x + g.pvel.x * 0.3, "冰凌")
	_column(e, g.ppos.x + (240.0 if int(g.t) % 2 == 0 else -240.0), "", 0.3, 0.12, false)   # 密度（11-26 用户）：旁边再落一列
	return 1.6


func _m_triple(e: Dictionary, _dir: Vector2, _d: float) -> float:
	e["sf_quiet"] = g.t + 4.4   # 雪帘让路（出手 → 余波结算后 1.5 秒）
	_column(e, g.ppos.x, "冰凌连落", 0.0, 0.12, true, false, true)
	for dl in [0.6, 1.2]:
		later(e, dl, func():
			_column(e, g.ppos.x + g.pvel.x * 0.3, "", 0.0, 0.12, true, false, true)
			_body(e, 0.8))
	return 2.6


## 背景的小弹（雪帘）：照原作改以后也是小冰凌，比招式崩出来的小一号
func _ice_small(o: Dictionary) -> Dictionary:
	if _canon():
		o["bshape"] = "icicle"
		o["bR"] = 6.0
	return o


## 雪团弹（冰凌连落滚出来的、雪浪甩出来的 6；雪震荡出来的两圈、暴风雪吹出来的雪粒 4.5）：照原作改以后画成滚着的雪球；大小和原来的圆弹一样
func _snow(o: Dictionary, r := 6.0, grow := 0.0) -> Dictionary:
	if _canon():
		o["bshape"] = "snow"
		o["bR"] = r
		if grow > 0.0:
			o["grow"] = grow
	return o


## 雪震：自身 r230（2.3）25%；同时每棵银凇抖雪 r60（1.0 / 0.8）12%
func _m_quake(e: Dictionary, _dir: Vector2, _d: float) -> float:
	e["sf_quiet"] = g.t + 4.3   # 雪帘让路（出手 → 余波结算后 1.5 秒）
	w_self(e, 230.0, 2.3, 0.25, _move_nm("雪震"), {"shake": 2.5, "wk": "grove"})   # 结算轻震（docs/429 第 6 项 C2）
	_body(e, 2.3, "sigh")
	# 12-16 §18：震开的积雪从本体脚下荡出两圈雪粒环（第二圈晚 0.25 秒错半格）
	var a0: float = float(int(g.t * 31.0) % 100) / 100.0 * TAU
	later(e, 2.3, func(): ring(e, e.pos + Vector2(0, 30), 16, 110.0, 0, 0.02, [], a0, _snow({"small": true, "life": 2.4}, 4.5, 0.8)))
	later(e, 2.55, func(): ring(e, e.pos + Vector2(0, 30), 16, 110.0, 0, 0.02, [], a0 + PI / 16.0, _snow({"small": true, "life": 2.4}, 4.5, 0.8)))
	for t in _trees_alive(e):
		later(e, 1.3, func(): w_circle(e, t.pos, 60.0, 1.0, 0.12, "", {"lock": false}))
	return 2.5


## 雪浪（11-28 改，docs/393 §14.7）：不再是两层大弹弧面，改成一整块积雪面从意志向南推进：60° 楔形，前沿从 40 推到 600（150 px/秒），
## 前沿扫过队长（前后各 30，所以最远打到 630）→ 11%，一次，银凇挡不住（12-18 用户）；预警仍是 0.8 秒的扇形
func _m_wave(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a: float = (g.ppos - e.pos).angle()
	e["sf_quiet"] = g.t + 4.0   # 雪帘让路（出手 → 余波结算后 1.5 秒）
	var w := w_cone(e, a, PI / 6.0, 600.0, 0.8, 0.0, "雪浪", {"track": 0.3, "wk": "wave"})
	_body(e, 0.8, "surge", 3.7)   # 撑到浪推完
	later(e, 0.8, func(): e["swave"] = {"t0": g.t, "a": float(w.ang), "o": e.pos, "hit": false})
	# 12-16 §18：浪头推到 300 时从浪顶往前甩出一排 12 枚雪团（比浪快，飞在浪前面）
	# 12-18 v10：一排 12 → 16 枚，浪头推到 480 再甩一排（错半格）
	for wi in 2:
		var rr: float = [300.0, 480.0][wi]
		later(e, 0.8 + (rr - 40.0) / 150.0, func():
			var sw = e.get("swave")
			if sw is Dictionary:
				for i in 16:
					var aa: float = float(sw.a) + lerpf(-PI / 6.0, PI / 6.0, (float(i) + 0.5 * float(wi + 1)) / 16.0)
					shot(e, (sw.o as Vector2) + Vector2.from_angle(aa) * rr, aa, 230.0, 1, 0.03, _snow({"life": 1.6, "bshape": "orb", "bR": 6.0})))
	return 1.8


func _swave_front(sw: Dictionary) -> float:
	return 40.0 + (g.t - float(sw.t0)) * 150.0


func _tick_swave(e: Dictionary) -> void:
	var sw = e.get("swave")
	if not (sw is Dictionary):
		return
	var fr: float = _swave_front(sw)
	if fr > 600.0:
		e.erase("swave")
		return
	if sw.hit:
		return
	var dv: Vector2 = g.ppos - (sw.o as Vector2)
	if absf(angle_difference(dv.angle(), float(sw.a))) < PI / 6.0 and absf(dv.length() - fr) < 30.0:   # 12-18 用户：雪浪不被银凇 / 地形挡
		sw.hit = true
		hit_now(e, g.ppos, 1.0, 0.11)   # 12-19 v11：pat_x_will 7 → 4 后单发落最大生命 20–35%，不顶 40%（雪浪 15 → 11%）


## 三幕起常驻雪幕（11-28，不算招）：北侧 1/3 一直是暴风雪（0 样式场地），队长在里面且不在银凇阴影里 → 每 0.25 秒 0.75%（3% / 秒）+ 寒冷
func _curtain_y(e: Dictionary) -> float:
	return _north(e) + (_south(e) - _north(e)) / 3.0


func _tick_curtain(e: Dictionary) -> void:
	if act_i(e) < 2:
		return
	if g.ppos.y < _curtain_y(e) and not _in_shadow(e, g.ppos) and g.t >= float(e.get("cur_tick", 0.0)):
		e.cur_tick = g.t + 0.25
		hit_now(e, g.ppos, 1.0, 0.0075, {"chill": 0.5})


## 冰凌林：队长周围 12 根冰凌落地插成两排交错冰桩（间距 ≥80），立 5 秒：只挡路（12-16 起招式不受地形影响，冰凌照穿）
## 11-30 协调人：等距成排像栅栏 → 打散。两排前后交错（后排起点错半格），排内间距 100 ± 30%（相邻两根最近 70，扣掉冰桩半径 16 后缝 ≥38，仍能钻），
## 排的纵向位置 ±25 抖动、每根再随机偏 ±18；落下次序也打乱（每根 0.05–0.11 秒）。仍是 12 根、立 5 秒
func _m_forest(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var base: Vector2 = g.ppos
	var rng: RandomNumberGenerator = g.rng_enemy
	var pts: Array = []
	for row in 2:
		var x: float = -250.0 + 50.0 * row + rng.randf_range(-20.0, 20.0)
		var y: float = -90.0 + 180.0 * row + rng.randf_range(-25.0, 25.0)
		for i in 6:
			pts.append(base + Vector2(x, y) + Vector2(rng.randf_range(-18.0, 18.0), rng.randf_range(-18.0, 18.0)))
			x += 100.0 * rng.randf_range(0.7, 1.3)
	e["sf_quiet"] = g.t + 3.9   # 雪帘让路（出手 → 余波结算后 1.5 秒）
	_body(e, 0.8, "surge", 0.9)   # 十二根落完才收
	var t := 0.0
	var first := true
	while not pts.is_empty():
		var j: int = rng.randi() % pts.size()
		later(e, t, _stake.bind(e, pts[j], first))
		pts.remove_at(j)
		first = false
		t += rng.randf_range(0.05, 0.11)
	return 1.8


func _stake(e: Dictionary, p: Vector2, first: bool) -> void:
	var w := w_circle(e, p, 24.0, 0.8, 0.08, "冰凌林" if first else "", {"lock": first, "wk": "stake"})
	w.cb = func(_ww):
		add_obst(e, p, 16.0, 5.0)
		# 12-16 §18：冰桩破土朝东西崩一对小冰锥（按位置上下斜 30° 交替，12 根织成斜网；4 枚一圈同屏过密，减成一对）
		var a0: float = 0.52 if (int(p.x / 50.0) + int(p.y / 50.0)) % 2 == 0 else -0.52
		ring(e, p, 2, 120.0, 0, 0.02, [], a0, {"life": 2.2, "bshape": _ice_shape(), "bR": _ice_r(0)})


## ---- 二幕
## 自然涌动：冻住一名队友 3 秒（攻速压到 5%），队长冲刺穿过它就解冻
func _m_surge(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var mates: Array = g.squad.ops.filter(func(o): return not o.is_leader and o.pos != Vector2.INF)
	if mates.is_empty():
		return -1.0
	# 12-03 §16.7：补原作「半血后涌动 2 个目标」。原作的每秒 0.2 倍攻击伤害没做：本作队友没有独立生命（全队共用队长生命），直接扣会变成无从躲避的白伤
	var two: bool = float(e.hp) <= float(e.maxhp) * 0.5 and mates.size() >= 2
	var i0: int = int(g.t * 3.0) % mates.size()
	var tg: Array = [mates[i0]]
	if two:
		tg.append(mates[(i0 + 1) % mates.size()])
	e["surge_ops"] = []
	_body(e, 0.8, "surge", 0.2, "nature")   # 真缠住了才一直撑着
	for k in tg.size():
		var o = tg[k]
		var w := w_circle(e, o.pos, 44.0, 0.8, 0.0, "自然涌动" if k == 0 else "", {"wk": "surge", "op": str(o.id)})
		w.cb = func(_ww):
			e.surge_ops.append(str(o.id))
			e["surge_until"] = g.t + 3.0
			_hold(e, "nature", g.t + 3.0)
			g.squad.hold_until[str(o.id)] = g.t + 3.0   # 12-18 用户：被冻的这名队友原地不动（其余照常跟队长），解冻后再追上
			g.rfx._apply_stat("op_aspd", "mult", 0.05, "will_surge_" + str(o.id), "op:" + str(o.id))
	return 1.0


func _tick_surge(e: Dictionary) -> void:
	var ops: Array = e.get("surge_ops", [])
	if ops.is_empty():
		return
	var keep: Array = []
	for oid in ops:
		var o = g.squad.get_op(str(oid))
		var thaw: bool = g.t >= float(e.surge_until) or o == null
		if not thaw and float(g.get("dash_t")) > 0.0 and o.pos != Vector2.INF and g.ppos.distance_to(o.pos) < 70.0:
			thaw = true
		if thaw:
			g.stats.remove_source("will_surge_" + str(oid))
			g.squad.hold_until.erase(str(oid))
			g.sync_stats()
		else:
			keep.append(oid)
	if keep.is_empty():
		_hold(e, "nature", g.t)
	e.surge_ops = keep
	e["surge_op"] = str(keep[0]) if not keep.is_empty() else ""   # 画面 / 机器人沿用单个字段


## 冰凌双列：一列瞄队长，一列瞄最近银凇的东侧
func _m_double(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_column(e, g.ppos.x, "冰凌双列")
	var best = null
	for t in _trees_alive(e):
		if best == null or t.pos.distance_to(g.ppos) < best.pos.distance_to(g.ppos):
			best = t
	_column(e, (best.pos.x + COL_W) if best != null else g.ppos.x + 180.0, "", 0.0, 0.12, false)
	return 1.8


## 冻原：冻结地面从意志脚下向南扩张（160 px/秒），推过时 10% + 寒冷 1 秒；出口 = 银凇身后的阴影（提前 1.0 秒标出）
func _m_tundra(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var first := true
	for t in _trees_alive(e):
		var w := w_line(e, PI * 0.5, _south(e) - t.pos.y, SHADOW_HW, 1.0, 0.0, "冻原" if first else "", {"lock": first})
		w.pos = t.pos
		first = false
	if first:
		w_self(e, 60.0, 1.0, 0.0, "冻原")
	e["tundra"] = {"t0": g.t + 1.0, "y0": e.pos.y, "spd": 160.0, "hit": false}
	return 1.6


## 鹿角：从两支鹿角方向长出冰枝，每根分叉两次，长到头 0.6 秒后碎（主枝 280 + 两级分叉 140，总长约 560）
func _m_antler(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a0: float = (g.ppos - e.pos).angle()
	var first := true
	_body(e, 0.8, "surge", 0.7)   # 撑到末梢碎开
	for s in [-1.0, 1.0]:
		var a: float = a0 + s * 0.35
		var p0: Vector2 = e.pos
		var p1: Vector2 = p0 + Vector2.from_angle(a) * 280.0
		e["sf_quiet"] = g.t + 3.0   # 雪帘让路（出手 → 余波结算后 1.5 秒）
		_branch(e, p0, a, 280.0, 0.0, "鹿角" if first else "")
		first = false
		for s2 in [-1.0, 1.0]:
			var a2: float = a + s2 * 0.5
			var p2: Vector2 = p1 + Vector2.from_angle(a2) * 140.0
			_branch(e, p1, a2, 140.0, 0.3, "")
			for s3 in [-1.0, 1.0]:
				_branch(e, p2, a2 + s3 * 0.45, 140.0, 0.6, "", true)
	return 2.0


func _branch(e: Dictionary, p: Vector2, a: float, ln: float, delay: float, nm: String, tip := false) -> void:
	later(e, delay, _branch_go.bind(e, p, a, ln, nm, tip))


func _branch_go(e: Dictionary, p: Vector2, a: float, ln: float, nm: String, tip := false) -> void:
	var w := w_line(e, a, ln, 24.0, 0.8, 0.13, nm, {"lock": nm != "", "wk": "antler"})
	w.pos = p
	if tip:
		w.cb = func(_ww): fan(e, p + Vector2.from_angle(a) * ln, a, 0.3, 3, 150.0, 1, 0.03, {"life": 2.2, "bshape": _ice_shape(), "bR": 8.0})   # 12-16 §18：末梢冰枝碎开，梢头顺枝射 3 枚扇形冰刺


## ---- 暴风雪（12-18 用户改，v9）：风从队长所在那一侧的场边起，风雪带横向朝另一侧延伸（预警 1.0 秒、420 px/秒），
## 伸到 1.25 倍场地半径（越过场地中线一点）停住，变成一块持续 BZ_HOLD 秒的风雪区，逼队长横穿到另一侧；再 0.8 秒散去。
## 前沿扫过 11%（一次）；站在风雪区里每 0.25 秒 2% + 寒冷。不被银凇 / 地形挡（原「3 条缝 + 银凇阴影安全」删掉）
const BZ_SPD := 420.0
const BZ_HOLD := 6.0   # 12-18 v10：5 → 6


func _m_blizzard(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = center(e)
	var ar: float = _ar(e)
	var sd: float = 1.0 if g.ppos.x < c.x else -1.0   # 风朝这个方向吹（从队长那一侧吹向另一侧）
	var x0: float = c.x - sd * ar * 1.15
	var ln: float = ar * 1.25
	var yn: float = _north(e) - 60.0
	var ys: float = _south(e) + 40.0
	var w := w_line(e, 0.0 if sd > 0.0 else PI, ln, (ys - yn) * 0.5, 1.0, 0.0, "暴风雪", {"lock": true})
	w.pos = Vector2(x0, (yn + ys) * 0.5)
	_body(e, 1.0, "surge", 3.0)
	var run: float = ln / BZ_SPD
	e["sf_quiet"] = g.t + 1.0   # 12-18 v10：雪帘只在预警 1 秒里让路（原到风雪区成形后 1.5 秒），风雪区停留时剩下的半场照落雪帘
	e["blizz"] = {"t0": g.t + 1.0, "x0": x0, "dir": sd, "len": ln, "yn": yn, "ys": ys, "hit": false, "tick": 0.25}
	# 余波弹：风雪区成形后，从风雪区前沿顺风甩出 3 排雪粒（每排 8 枚，上下错半格，略往南斜），逼队长别贴着前沿站
	# 12-18 v10：3 排 × 8 → 4 排 × 10
	for si in 4:
		later(e, 1.0 + run + 0.3 + 1.3 * float(si), func():
			if not (e.get("blizz") is Dictionary):
				return
			var fx: float = x0 + sd * ln
			for i in 10:
				var yy: float = lerpf(_north(e) + 20.0, _south(e) - 20.0, (float(i) + 0.25 + 0.5 * float(si % 2)) / 10.0)
				shot(e, Vector2(fx, yy), (0.0 if sd > 0.0 else PI) + 0.18 * sd, 200.0, 0, 0.02, _snow({"small": true, "life": 2.6}, 4.5)))
	# 12-18 v10 压迫走位：风雪区成形后，每 1.3 秒在没被风雪盖住的那半场瞄队长落一列冰凌（和风雪区一起把人往一角挤；列照常互相错开、照常能砸树）
	for ci in 4:
		later(e, 1.0 + run + 0.6 + 1.3 * float(ci), func():
			if not (e.get("blizz") is Dictionary):
				return
			var fx2: float = x0 + sd * ln
			var xx: float = g.ppos.x
			if (xx - fx2) * sd < COL_W * 0.5:
				xx = fx2 + sd * COL_W * 0.5   # 队长还在风雪区里：冰凌落在风雪区边上那一列，别叠进风雪里
			_column(e, xx, "", 0.0, 0.10, true))
	return 4.0


## 暴风雪当前形状：[前沿离起点的距离, 画面浓度 0..1]（mech_fx 画面共用）
func bz_state(bz: Dictionary, t: float) -> Array:
	var el: float = t - float(bz.t0)
	var run: float = float(bz.len) / BZ_SPD
	var fr: float = clampf(el * BZ_SPD, 0.0, float(bz.len))
	var a: float = 1.0 if el < run + BZ_HOLD else clampf(1.0 - (el - run - BZ_HOLD) / 0.8, 0.0, 1.0)
	return [fr, a]


## ---- 三幕
## 冰凌交叉：一列竖 + 一行横（横行从东往西扫）
func _m_cross(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_column(e, g.ppos.x, "冰凌交叉")
	var c: Vector2 = center(e)
	var ar: float = _ar(e)
	var y: float = g.ppos.y
	var k := 0
	var x: float = c.x + ar * 0.95
	while x >= c.x - ar * 0.95:
		later(e, 0.15 * k, _lance_at.bind(e, Vector2(x, y), "", 0.12))
		x -= COL_W
		k += 1
	return 2.0


## 冰凌列落（三幕，12-09 用户定，替换群山回响）：贴原作【冰凌】——目标所在那一整列从北往南每 0.2 秒落一根（PRTS 意志技能：冰凌对一列逐格依次造成伤害；
## 半血后冰凌多选 1 列）；本作拟：1.2 秒后左右各回声一列（±1 列），2.4 秒后再往外各一列（±2 列）。落点砸坑（地面层重画，不贴图，mech_fx _crater）。
## 只有瞄队长的第一列算砸银凇；回声列不算，也不受地形影响
func _m_echo(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var x0: float = g.ppos.x
	_column(e, x0, "冰凌列落", 0.0, 0.12, true, true)
	for dx in [-COL_W, COL_W]:
		later(e, 1.2, func(): _column(e, x0 + dx, "", 0.0, 0.12, false, true))
	for dx in [-2.0 * COL_W, 2.0 * COL_W]:
		later(e, 2.4, func(): _column(e, x0 + dx, "", 0.0, 0.12, false, true))
	if _canon():
		for dl in [1.2, 2.4]:
			later(e, dl, func(): _body(e, 0.8))
	return 3.4


## 雪崩（三幕，12-07 新招，本作拟）：北侧积雪把场地切成 6 条竖道，其中 4 条依次崩下（0.3 秒一条），雪面从北往南滑（620 px/秒）一直冲到南边；
## 留 2 条不崩的道（不含队长当下所在那条），雪穿过银凇、树后不再安全（12-16 用户）。预警 = 4 条竖道同时画出，各自在崩下那一刻到点；雪面前沿扫过队长 → 12%，一次。
## 依据：原作没有雪崩招式；取关卡「巍峨银凇」的积雪山坡 + 深寒造像暴风雪装置「从北边来」的方向，和二幕暴风雪（整片压下再退回、3 条窄缝）区分成「分道依次崩、一路冲到底」
const AVAL_LANES := 6
const AVAL_SPD := 620.0


func _m_aval(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var c: Vector2 = center(e)
	var ar: float = _ar(e)
	var lw: float = 2.0 * ar / float(AVAL_LANES)
	var pl: int = clampi(int((g.ppos.x - (c.x - ar)) / lw), 0, AVAL_LANES - 1)
	var others: Array = []
	for i in AVAL_LANES:
		if i != pl:
			others.append(i)
	var h: int = int(g.t * 17.0)
	var gap_a: int = others[h % others.size()]
	others.erase(gap_a)
	var gap_b: int = others[(h / 7) % others.size()]
	var order: Array = []
	for i in AVAL_LANES:
		if i != gap_a and i != gap_b:
			order.append(i)
	if h % 2 == 1:
		order.reverse()   # 自西往东或自东往西依次崩
	var lanes: Array = []
	var ln: float = _south(e) - _north(e) + 60.0
	for k in order.size():
		var i: int = order[k]
		var x0: float = c.x - ar + lw * float(i)
		var dur: float = 1.3 + 0.3 * float(k)
		var w := w_line(e, PI * 0.5, ln, lw * 0.5 - 6.0, dur, 0.0, "雪崩" if k == 0 else "", {"lock": k == 0, "shake": 2.0 if k == 0 else 0.0, "wk": "aval"})
		w.pos = Vector2(x0 + lw * 0.5, _north(e) - 30.0)
		lanes.append({"x0": x0, "x1": x0 + lw, "t0": g.t + dur})
	_body(e, 1.3, "sigh", 0.9)   # 第一道崩下那一刻顶起来，撑到第四道
	e["aval"] = {"lanes": lanes, "hit": false, "n": _north(e) - 30.0, "s": _south(e) + 40.0, "spd": AVAL_SPD, "end": g.t + 1.3 + 0.3 * float(order.size()) + ln / AVAL_SPD + 0.6}
	return 3.6


func _aval_front(e: Dictionary, ln: Dictionary) -> float:
	return _north(e) - 30.0 + (g.t - float(ln.t0)) * AVAL_SPD


func _tick_aval(e: Dictionary) -> void:
	var av = e.get("aval")
	if not (av is Dictionary):
		return
	if g.t > float(av.end):
		e.erase("aval")
		return
	if av.hit:
		return   # 12-16 用户：雪崩穿过银凇，树后不再安全（每次留 2 条空道）
	for ln in av.lanes:
		if g.t < float(ln.t0) or g.ppos.x < float(ln.x0) or g.ppos.x >= float(ln.x1):
			continue
		var fy: float = _aval_front(e, ln)
		if fy < _south(e) + 40.0 and absf(g.ppos.y - fy) < 36.0:
			av.hit = true
			hit_now(e, g.ppos, 1.0, 0.12)   # 12-19 v11：pat_x_will 7 → 4 后单发落最大生命 20–35%，不顶 40%（雪崩 22 → 12%）
			return


## 冰峰（11-28 改，docs/393 §12.2）：冰峰沿一条裂纹从意志脚下朝队长推进——每一步重新瞄准队长当下位置（每步最多转 28°）、
## 步长 60–90、间隔 0.22–0.36 秒随机，第 3 / 6 步各岔出一条 2 节的短支（±30–45°，r32）；冲过队长 80 后收尾。
## 单节 r40、0.9 / 0.6 不变，留 3 秒当障碍（只挡路）
const PEAK_MAX := 12


func _m_peaks(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a: float = (g.ppos - e.pos).angle()
	e["sf_quiet"] = g.t + 7.0   # 雪帘让路（出手 → 余波结算后 1.5 秒）
	_body(e, 0.9, "surge", 0.4, "peaks")
	_peak_step(e, e.pos, a, 0, true, 40.0, PEAK_MAX)
	return 1.2 + 0.29 * PEAK_MAX * 0.75


## 裂纹往前长一节：i = 第几节，left = 这条裂纹还能长几节；主干 r40，支干 r32
func _peak_step(e: Dictionary, from: Vector2, a: float, i: int, main: bool, r: float, left: int) -> void:
	if left <= 0 or not e.get("alive", true):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	if main:
		var want: float = (g.ppos - from).angle()
		a += clampf(wrapf(want - a, -PI, PI), -deg_to_rad(28.0), deg_to_rad(28.0))
	a += rng.randf_range(-0.2, 0.2)
	var p: Vector2 = from + Vector2.from_angle(a) * rng.randf_range(60.0, 90.0)
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.will_crack(from, p, 1, 0.22, 0.9 + 3.0, 0.0, r / 40.0)   # 冰柱破土（11-28，fm_w4）：这一节裂纹 0.22 秒从上一节长过来，冰柱从缝里顶出
	_peak(e, p, i == 0 and main, r, a)
	if main and i > 0:
		_hold(e, "peaks", g.t + 0.9 + 0.2)   # 冰峰还在往前长，身子就一直撑着
	if main and (i == 2 or i == 5):
		var side: float = 1.0 if rng.randf() < 0.5 else -1.0
		var ba: float = a + side * deg_to_rad(rng.randf_range(30.0, 45.0))
		later(e, rng.randf_range(0.18, 0.3), _peak_step.bind(e, p, ba, i + 1, false, 32.0, 2))
	if main and p.distance_to(g.ppos) > 80.0 and (p - from).dot(g.ppos - p) < 0.0:
		left = mini(left, 1)   # 已冲过队长：再长一节就收
	later(e, rng.randf_range(0.22, 0.36), _peak_step.bind(e, p, a, i + 1, main, r, left - 1))


func _peak(e: Dictionary, p: Vector2, first: bool, r := 40.0, ang := PI * 0.5) -> void:
	var w := w_circle(e, p, r, 0.9, 0.14, "冰峰" if first else "", {"lock": first, "skin": "will_pillar", "pang": ang, "ps": r / 40.0})
	w.cb = func(_ww):
		add_obst(e, p, r * 0.65, 3.0)
		e.obst.back()["kind"] = "pillar"
		e.obst.back()["ps"] = r / 40.0   # 支干冰柱小一档
		e.obst.back()["ang"] = ang       # 簇朝裂纹走向斜
		# 12-16 §18：主干冰柱 3 秒后碎开，崩一圈 4 枚冰锥（斜十字）；支干不崩（全崩同屏近百）
		if r >= 40.0:
			later(e, 3.0, func(): ring(e, p, 4, 105.0, 0, 0.02, [], ang + PI / 4.0, {"life": 2.2, "bshape": _ice_shape(), "bR": _ice_r(0)}))


## 冰河：一条冰河从北往南蜿蜒流下（宽 90，河道先画 1.2 秒），冰块顺河道流下（碰到 11%）
func _m_river(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var x0: float = g.ppos.x
	var amp: float = 140.0
	var ph: float = float(int(g.t * 13.0) % 628) / 100.0
	var pts: Array = []
	var y: float = _north(e)
	while y <= _south(e):
		pts.append(Vector2(x0 + amp * sin(ph + (y - g.ppos.y) / 140.0) - amp * sin(ph), y))
		y += 50.0
	var first := true
	for p in pts:
		w_circle(e, p, 45.0, 1.2, 0.0, _move_nm("冰河") if first else "", {"lock": first, "wk": "river"})
		first = false
	_body(e, 1.2, "surge", 4.0)   # 撑到最后一簇冰冒出来
	e["river"] = {"pts": pts, "t0": g.t + 1.2, "blocks": [], "next": 0.0, "until": g.t + 1.2 + 4.0}
	return 2.0


func _tick_river(e: Dictionary, dt: float) -> void:
	var rv = e.get("river")
	if not (rv is Dictionary) or g.t < float(rv.t0):
		return
	if g.t >= float(rv.until) and (rv.blocks as Array).is_empty():
		e.erase("river")
		return
	if g.t < float(rv.until) and g.t >= float(rv.next):
		rv.next = g.t + 0.45
		rv.blocks.append({"s": 0.0, "hit": false})
	var pts: Array = rv.pts
	var keep: Array = []
	for b in rv.blocks:
		b.s = float(b.s) + 260.0 * dt / 50.0
		var i: int = int(b.s)
		if i >= pts.size() - 1:
			continue
		var p: Vector2 = (pts[i] as Vector2).lerp(pts[i + 1], b.s - float(i))
		b["pos"] = p
		if not b.hit and g.combat.ground_d(g.ppos, p) < 30.0:
			b.hit = true
			hit_now(e, p, 30.0, 0.11)   # 12-19 v11：pat_x_will 7 → 4 后单发落最大生命 20–35%，不顶 40%（冰峰 13 → 11%）
		keep.append(b)
	rv.blocks = keep


## ---- 叹息段
## 崩落：银凇全部倒下（进叹息段一次 + 冷却 12）：每棵先倾斜 1 秒（倒向画出），再整棵砸向那个方向（长 160、半宽 30）
func _fall(e: Dictionary) -> void:
	_m_fall(e, Vector2.ZERO, 0.0)


func _m_fall(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var any := false
	for t in e.trees:
		var src: Vector2 = t.orig
		var a: float = (g.ppos - src).angle()
		var w := w_line(e, a, 160.0, 30.0, 1.0, 0.15, "崩落" if not any else "", {"lock": not any, "shake": 2.5, "wk": "fell", "stood": float(t.dead_t) <= 0.0})   # 结算轻震（docs/429 第 6 项 C2）
		w.pos = src
		t.dead_t = g.t
		t["felled"] = g.t   # 只给画面：树是倒下去的，不是当场碎的
		any = true
	_body(e, 1.0, "sigh")
	return 1.4


## 寒息：白雾锥从北向南 3 秒内慢慢张大（60° → 100°），雾里每秒 4% + 寒冷
func _m_breath(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var a: float = (g.ppos - e.pos).angle()
	w_cone(e, a, PI / 6.0, 600.0, 0.8, 0.0, "寒息", {"wk": "breath"})
	_body(e, 0.8, "surge", 3.0)   # 撑到吹完
	e["breath"] = {"t0": g.t + 0.8, "a": a, "tick": 0.0}
	return 1.2


func _tick_breath(e: Dictionary, dt: float) -> void:
	var br = e.get("breath")
	if br is Dictionary and g.t >= float(br.t0):
		var k: float = (g.t - float(br.t0)) / 3.0
		if k >= 1.0:
			e.erase("breath")
		else:
			br.tick = float(br.tick) - dt
			var half: float = deg_to_rad(lerpf(30.0, 50.0, k))
			var dv: Vector2 = g.ppos - e.pos
			if br.tick <= 0.0 and dv.length() < 600.0 and absf(angle_difference(dv.angle(), float(br.a))) < half:
				br.tick = 0.25
				hit_now(e, g.ppos, 1.0, 0.01, {"chill": 0.5})
	# 冻原推进
	var tu = e.get("tundra")
	if tu is Dictionary and g.t >= float(tu.t0):
		var y: float = float(tu.y0) + (g.t - float(tu.t0)) * float(tu.spd)
		if y > _south(e):
			e.erase("tundra")
		elif not tu.hit and absf(g.ppos.y - y) < 14.0 and not _in_shadow(e, g.ppos):
			tu.hit = true
			hit_now(e, g.ppos, 1.0, 0.10, {"chill": 1.0})
	# 暴风雪：前沿延伸 → 停住成区 → 散去（12-18 v9）
	var bz = e.get("blizz")
	if bz is Dictionary and g.t >= float(bz.t0):
		var el: float = g.t - float(bz.t0)
		var run: float = float(bz.len) / BZ_SPD
		if el > run + BZ_HOLD + 0.8:
			e.erase("blizz")
		elif el < run + BZ_HOLD:
			var fr: float = minf(el * BZ_SPD, float(bz.len))
			var dd: float = (g.ppos.x - float(bz.x0)) * float(bz.dir)
			if g.ppos.y > float(bz.yn) and g.ppos.y < float(bz.ys) and dd > -60.0:
				if not bz.hit and el <= run + 0.05 and absf(dd - fr) < 30.0:
					bz.hit = true
					hit_now(e, g.ppos, 1.0, 0.11)   # 12-19 v11：pat_x_will 7 → 4 后单发落最大生命 20–35%，不顶 40%（暴风雪前沿 15 → 11%）
				if dd < fr:
					bz.tick = float(bz.tick) - dt
					if float(bz.tick) <= 0.0:
						bz.tick = 0.25
						hit_now(e, g.ppos, 1.0, 0.02, {"chill": 0.5})   # 12-18 v10：1.5 → 2%


func _m_sigh(e: Dictionary, _dir: Vector2, _d: float) -> float:
	_sigh(e)
	return 3.0


## 叹息（最后 3%）：全场冰凌一次性齐落（2.5 秒），只留银凇原址那几列不落
func _sigh(e: Dictionary) -> float:
	e.move_name = "叹息"
	e.move_t = g.t
	_body(e, 2.5, "sigh", 0.6)
	if OS.has_environment("WILL_LOG"):
		print("OWN SIGH t=%.2f" % g.t)
		later(e, 2.55, func(): print("OWN SIGHLAND t=%.2f" % g.t))
	var c: Vector2 = center(e)
	var ar: float = _ar(e)
	var x: float = c.x - ar
	while x <= c.x + ar:
		var safe := false
		for t in e.trees:
			if absf(x - (t.orig as Vector2).x) < COL_W * 0.6:
				safe = true
		if not safe:
			var y: float = _north(e)
			while y <= _south(e):
				w_circle(e, Vector2(x, y), COL_W * 0.5, 2.5, 0.30, "", {"skin": "ice_lance", "lock": false})
				y += COL_W
		x += COL_W
	return 2.5


func draw(e: Dictionary, cv) -> void:
	var ro = e.get("ice_root")
	if ro is Dictionary and not ro.dead and not _canon():   # 冰根占位：三根冰刺 + 金色心跳描边（部件读法同 world PART_COL），挨打白闪
		var rp: Vector2 = ro.root_p
		var hit: bool = g.t - float(ro.get("hurt_t", -9.0)) < 0.08
		var ic: Color = Color(1.0, 1.0, 1.0) if hit else Color(0.72, 0.88, 1.0)
		for k in 3:
			var bx: float = (float(k) - 1.0) * 12.0
			var hh: float = 34.0 if k == 1 else 24.0
			cv.draw_colored_polygon(PackedVector2Array([rp + Vector2(bx - 8, 8), rp + Vector2(bx + 8, 8), rp + Vector2(bx + 2.0 * (float(k) - 1.0), 8 - hh)]), ic)
		var pu: float = 0.5 + 0.5 * sin(g.t * 6.0)
		cv.draw_arc(rp + Vector2(0, -6), 26.0 + 2.0 * pu, 0.0, TAU, 24, Color(1.0, 0.82, 0.35, 0.55 + 0.35 * pu), 2.0)
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.final_draw(e)   # 冰桩 / 冰峰 / 冻原 / 暴风雪 / 冰河 / 寒息 / 冰壳（docs/401 §18）
		fxm.obj_draw(e)     # 银凇 = 要去碰的东西：金色描边 + 心跳（docs/401 §16）
		return
	for t in e.get("trees", []):
		if float(t.dead_t) > 0.0:
			cv.draw_circle(t.orig, 10.0, Color(0.8, 0.9, 1.0, 0.35))
			continue
		cv.draw_circle(t.pos, TREE_R, Color(0.85, 0.92, 1.0, 0.75))
		cv.draw_line(t.pos, Vector2(t.pos.x, _south(e)), Color(0.4, 0.5, 0.7, 0.12), SHADOW_HW * 2.0)
		for h in int(t.hits):
			cv.draw_circle(t.pos + Vector2(-10 + 10 * h, -34), 3.0, Color(0.6, 0.5, 1.0, 0.9))
	var sw = e.get("swave")   # 雪浪积雪面（占位）：楔形里前沿以内铺白
	if sw is Dictionary:
		var fr: float = _swave_front(sw)
		cv.draw_arc(sw.o, fr * 0.5, float(sw.a) - PI / 6.0, float(sw.a) + PI / 6.0, 20, Color(0.92, 0.96, 1.0, 0.25), fr)
		cv.draw_arc(sw.o, fr, float(sw.a) - PI / 6.0, float(sw.a) + PI / 6.0, 20, Color(0.95, 0.98, 1.0, 0.8), 6.0)
	if act_i(e) >= 2:   # 三幕常驻雪幕（占位）
		var cy: float = _curtain_y(e)
		var ar: float = _ar(e)
		cv.draw_rect(Rect2(center(e).x - ar * 1.2, _north(e) - 80.0, ar * 2.4, cy - _north(e) + 80.0), Color(0.85, 0.9, 1.0, 0.12))
	for o in e.get("obst", []):
		cv.draw_circle(o.pos, float(o.r), Color(0.8, 0.92, 1.0, 0.9))
		cv.draw_arc(o.pos, float(o.r), 0.0, TAU, 16, Color(0.95, 0.98, 1.0), 2.0)
	var tu = e.get("tundra")
	if tu is Dictionary and g.t >= float(tu.t0):
		var y: float = float(tu.y0) + (g.t - float(tu.t0)) * float(tu.spd)
		var c: Vector2 = center(e)
		cv.draw_line(Vector2(c.x - _ar(e), y), Vector2(c.x + _ar(e), y), Color(0.75, 0.9, 1.0, 0.6), 6.0)
	var bzd = e.get("blizz")
	if bzd is Dictionary and g.t >= float(bzd.t0):
		var fr2: float = float(bz_state(bzd, g.t)[0])
		var xa: float = minf(float(bzd.x0), float(bzd.x0) + float(bzd.dir) * fr2)
		cv.draw_rect(Rect2(xa, float(bzd.yn), fr2, float(bzd.ys) - float(bzd.yn)), Color(0.9, 0.95, 1.0, 0.25))
	var rv = e.get("river")
	if rv is Dictionary:
		for b in rv.blocks:
			if b.has("pos"):
				cv.draw_rect(Rect2(b.pos - Vector2(16, 16), Vector2(32, 32)), Color(0.8, 0.92, 1.0, 0.9))
	if str(e.get("surge_op", "")) != "":
		var o = g.squad.get_op(str(e.surge_op))
		if o != null and o.pos != Vector2.INF:
			cv.draw_arc(o.pos, 30.0, 0.0, TAU, 20, Color(0.7, 0.9, 1.2), 4.0)


## 机器人主轴：站到最近一棵完好银凇正南 70（冰凌瞄队长这一列落下，先砸到银凇）；队友被冻时冲过去
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	var ro = e.get("ice_root")
	if ro is Dictionary and not ro.dead:
		return go_to(p, (ro.root_p as Vector2) + Vector2(0, 50), 16.0)   # 破绽窗口：站到冰根南边打它（真人也会这么打）
	if str(e.get("surge_op", "")) != "":
		var o = g.squad.get_op(str(e.surge_op))
		if o != null and o.pos != Vector2.INF:
			return go_to(p, o.pos, 10.0)
	var best = null
	for t in _trees_alive(e):
		var sc: float = t.pos.distance_to(e.pos) + t.pos.distance_to(p) * 0.5
		if best == null or sc < best.pos.distance_to(e.pos) + best.pos.distance_to(p) * 0.5:
			best = t
	if best == null:
		return Vector2.INF
	return go_to(p, best.pos + Vector2(0, 70), 16.0)   # 离意志最近的那棵树身后（输出距离近）


## 不理主轴：离银凇所在的列远一点（站在两棵之间的空列）
func axis_ignore(e: Dictionary, p: Vector2) -> Vector2:
	for t in _trees_alive(e):
		if absf(t.pos.x - p.x) < COL_W:
			return Vector2(signf(p.x - t.pos.x + 0.01), 0.0)   # 整列都避开（站在树北边同一列，冰凌照样落到树上）
	return Vector2.INF


## 机器人危险区：雪浪积雪面、三幕常驻雪幕、冻原前沿、暴风雪、寒息雾锥（都是脚本自己结算的）
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	var sw = e.get("swave")
	if sw is Dictionary:
		var dv: Vector2 = q - (sw.o as Vector2)
		if absf(angle_difference(dv.angle(), float(sw.a))) < PI / 6.0 + 0.1 and front_hit(dv.length(), _swave_front(sw), 150.0, pad):
			return true
	if act_i(e) >= 2 and q.y < _curtain_y(e) + pad and not _in_shadow(e, q):
		return true
	var tu = e.get("tundra")
	if tu is Dictionary and g.t >= float(tu.t0) and not _in_shadow(e, q):
		var y: float = float(tu.y0) + (g.t - float(tu.t0)) * float(tu.spd)
		if front_hit(q.y - float(tu.y0), y - float(tu.y0), float(tu.spd), pad, 14.0):
			return true
	var bz = e.get("blizz")
	if bz is Dictionary:   # 暴风雪：整块会铺到的范围都算（伸到头之前就先躲开）
		var dq: float = (q.x - float(bz.x0)) * float(bz.dir)
		if q.y > float(bz.yn) - pad and q.y < float(bz.ys) + pad and dq > -60.0 - pad and dq < float(bz.len) + pad:
			return true
	var av = e.get("aval")
	if av is Dictionary:   # 雪崩：没崩完的道整条都算危险（前沿 620 px/秒，站在道里来不及）
		for ln in av.lanes:
			if q.x > float(ln.x0) - pad and q.x < float(ln.x1) + pad and _aval_front(e, ln) < _south(e) + 40.0:
				return true
	var br = e.get("breath")
	if br is Dictionary and g.t >= float(br.t0):
		var dv2: Vector2 = q - e.pos
		var half: float = deg_to_rad(lerpf(30.0, 50.0, clampf((g.t - float(br.t0)) / 3.0, 0.0, 1.0)))
		if dv2.length() < 600.0 + pad and absf(angle_difference(dv2.angle(), float(br.a))) < half + 0.1:
			return true
	return false


## ---- 压力层「风雪」（11-30 结局密度目标：均值 ≥60、峰值 ≥200，docs/393 §15.11）：北边整排落雪（小弹，飞到场地南边），
## 跟着呼吸走——平静段不落，风暴段一排排往下压（多密见 V10_CURTAIN），穿过银凇。单发 2%（密度上去，单发压低）
func _snowfall(e: Dictionary, dt: float) -> void:
	if e.get("coma", false) or e.get("invuln", false):
		return
	# 12-07 协调人审片（水滴弹常驻满屏、平静段也满，看不出图案和节奏）：
	# 平静段不落雪弹（只落冰凌，节奏卡「平静只落冰凌」）；风暴段改成成形的「雪帘」——每 1.4 秒（三幕起 1.2）从北边落一排
	# （以队长 x 为中心、宽 1.1 × 场地半径，间距 56），排里空 2 格当缺口，缺口位置一排排往一个方向扫（扫到头折返），读成一道道往下压、缺口在挪的雪帘。
	# 速 150，一排落到南边约 5 秒 → 场上同时约 3–4 排（原来随机簇约 100 枚 → 约 30 枚）。单发 2% 不变
	if not _storm(e):
		e["sf_acc"] = 0.0
		return
	e["sf_acc"] = float(e.get("sf_acc", 0.0)) + dt
	var iv: float = float(V10_CURTAIN[mini(act_i(e), 3)]) / maxf(0.2, Bal.v("boss/will_dens", 1.0))   # 12-18 v10 加密（原 2.0 / 1.4 / 1.2 / 1.2）   # 12-16 §18：一幕招式自带余波弹，雪帘放慢到 2.0 秒一排（同屏目标 30–40）
	var c: Vector2 = center(e)
	var ar: float = _ar(e)
	while float(e.sf_acc) >= iv:
		e.sf_acc = float(e.sf_acc) - iv
		if g.t < float(e.get("sf_quiet", 0.0)):
			continue   # 12-16 协调人审 v7：招式余波那段雪帘让路（不落新排），本招的弹图案才读得出
		e["sf_n"] = int(e.get("sf_n", 0)) + 1
		var k: int = int(e.sf_n)
		var hw: float = ar * 0.55
		var x0: float = clampf(g.ppos.x, c.x - ar + hw, c.x + ar - hw) - hw
		var n: int = int(hw * 2.0 / 56.0) + 1
		var span: int = maxi(1, n - 2)
		var ph: int = k % (span * 2)
		var gap: int = ph if ph < span else span * 2 - ph   # 缺口格 0..span 来回扫
		for j in n:
			if j == gap or j == gap + 1:
				continue
			shot(e, Vector2(x0 + 56.0 * float(j), _north(e) - 20.0), PI * 0.5, 150.0, 1, 0.02, _ice_small({"life": (_south(e) - _north(e) + 54.0) / 150.0}))

## 萨米 Boss 公共基类（docs/393、docs/392 §6；11-21 先接招式与数值，画面一律占位：预警走现成 telegraph 样式，弹幕走 mid_cards 通用弹体 + 专属色 bcol）。
## 伤害一栏按 docs/393 口径写「占队长最大生命的比例」：pd(e, 0.2) = e.dmg × 0.2 × 100 ÷ 数据 dmg，所以生命 / 伤害倍率、难度档照常作用在 e.dmg 上，
## 比例只决定招与招之间谁重谁轻。弹体伤害再除掉 mid_cards 的 boss/mid_pattern_dmg 与敌弹 enemy/bullet_dmg_mult，保证一发也是 pd。
## 每只 Boss 写 moves(e) 返回本幕可用的招式表 [[名, 冷却, 最近距离, 最远距离, Callable(e, dir, dist) -> 占用秒数（<0 = 放不出）], …]，
## 基类按顺序挑第一条冷却好、距离合适的；延时段（连发、波次）用 later(e, 秒, Callable) 排进 e.sq，每帧 tick 推进。
extends "res://scripts/enemies/bosses/boss_base.gd"

const MC = preload("res://scripts/enemies/mid_cards.gd")
const GAP := 0.38   # 缺口环每个缺口的半角（150 px 处约 110 px 弧长，≥80，docs/359 §2.3）

var tint2_col := Color(0.9, 0.95, 1.1)


func base_dmg(e: Dictionary) -> float:
	return maxf(1.0, float(D.ENEMIES.get(e.type, {}).get("dmg", 16.0)))


## 占队长最大生命 pct 的一下（再乘回荡段 / 决胜等脚本自己的倍率 e.dmg_k）
## 11-26 中期 Boss 加强：boss/pat_x_<种类> 只乘招式与弹幕（接触伤害不变）；pd / shot 对每只萨米 Boss 都按种类读键，结局 Boss 也读（没列的键按缺省 1；12-22 docs/448 D1 改正，原写「只六只中期 Boss 有键，结局 Boss 不读」）；
## boss/hit_cap_<种类> >0 时单下封顶到队长最大生命的这个比例（减伤前），抬高倍率后大招不越过单发上限 40%（docs/359 §2.6）
## tele = true：w_cone / w_line / w_circle / w_self / w_stab 这类有显形预警、能躲开的大招，改读 boss/tele_cap_<种类>
## （11-27 用户选方案 1：放到 45–50%）；无预警的地面残留、弹射、弹体仍按 hit_cap / bul_cap
func pd(e: Dictionary, pct: float, tele := false) -> float:
	var v: float = e.dmg * pct * 100.0 / base_dmg(e) * float(e.get("dmg_k", 1.0)) * Bal.v("boss/sami_dmg_k", 1.0) * Bal.v("boss/pat_x_" + str(e.type), 1.0)
	var cap: float = Bal.v("boss/hit_cap_" + str(e.type), 0.0)
	if tele:
		cap = Bal.v("boss/tele_cap_" + str(e.type), cap)
	return minf(v, cap * g.max_hp) if cap > 0.0 else v


func col(e: Dictionary) -> Color:
	return g.vfx.boss_color(e.type)


func act_i(e: Dictionary) -> int:
	return int(e.get("gates_passed", 0))


## 图鉴 / --flashspawn=<类型>2 直接进二幕（12-02 fx 录像要用；同 path.gd 写法）
func setup_preview_phase2(e: Dictionary) -> void:
	e.gates_passed = maxi(1, int(e.get("gates_passed", 0)))


## ---- 弹幕（mid_cards 通用弹体：tier 0 小 / 1 中 / 2 大；o 同 MC.shot：hold 显形秒、acc、turn、split、life）
func shot(e: Dictionary, pos: Vector2, ang: float, spd: float, tier: int, pct: float, o := {}) -> void:
	var o2: Dictionary = o.duplicate()
	var bc: float = Bal.v("boss/bul_cap_" + str(e.type), 0.0)   # 11-26：弹体单发另封顶（比招式低，免得几发小弹叠成秒杀）
	var pb: float = pct * Bal.v("boss/bul_x_" + str(e.type), 1.0)   # 12-19 弹体单独倍率（缺省 1；意志 v11 用）
	var dv: float = minf(pd(e, pb), bc * g.max_hp) if bc > 0.0 else pd(e, pb)
	o2["mult"] = dv / maxf(0.01, e.dmg) / maxf(0.01, Bal.v("boss/mid_pattern_dmg", 0.7) * Bal.v("enemy/bullet_dmg_mult", 0.75))
	var n0: int = g.ebullets.size()
	MC.shot(g, e, pos, ang, spd, tier, o2)
	if g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["born"] = g.t   # 测试台拍点统计用（boss_bench.gd _beat_stat）
	if o.has("bshape") and g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["bshape"] = o.bshape
		g.ebullets[g.ebullets.size() - 1]["bR"] = float(o.get("bR", 6.0))
		if o.has("grow"):
			g.ebullets[g.ebullets.size() - 1]["grow"] = float(o.grow)   # 画面：从小长到大用几秒（boss_bullet_draw._grow）
		if o.get("calm", false):
			g.ebullets[g.ebullets.size() - 1]["calm"] = true   # 画面：不照亮地面、出现时不闪十字（同上 _prep / _on_spawn）
	if o.get("no_extend", false) and g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["no_extend"] = true   # 12-18：余波弹按招里写的寿命散掉（不被最终 Boss 场地冻结续命飞到场边）
	if o.get("small", false) and g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["sfx_small"] = true   # 画面：成片铺满的招用 19 号小弹（docs/401 §19）
	if o.has("lay") and g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["lay"] = str(o.lay)   # 12-22 docs/448 A5：压力层 / 常驻层的弹记来源（演示 SAMI_FX_DEMO_SRC 按来源分开计数）；只记账，不影响判定和画面
	if g.ebullets.size() > n0:
		g.ebullets[g.ebullets.size() - 1]["bpct"] = pct   # 12-22 docs/448 D2：原始 pct（只记账）；shot_pool 命中时设 bench_pct / bench_lay，测试台单发分布按 pct 和来源分开
	if str(e.get("q_cx", "")) != "":
		quiet_to(e, g.t + float(o.get("hold", 0.0)) + QUIET_TAIL)   # §19 #3 A 档：本招的弹显形放出后 1.5 秒（见 cast）


## ---- 招式余波（docs/448 §8，协调人 12-22；缺省关）：招式结算时从结算点再出一把弹，来了就散，补威胁当量，不加常驻层。
## 旋钮 boss/spill_x_<knob_key>（颗数倍率，缺省 0）：0 = 一颗不出、也不抽随机数，同种子结果不变；各招的 *_spill 入口第一句都问 spill_on(e)，
## 快检 sami_fx_demo._spill_check 在旋钮 0 和 1 下把每个入口都调一遍。
## 共同规矩：只在场内出、离队长 SPILL_NEAR 以内不出、冲着队长不到 SPILL_REACT 秒就碰上的不出；no_extend + spill 标记，最终场地里飞出圈边当帧散（shot_pool._arena_fly）；
## 分簇、簇间净空 ≥80（SPILL_CLEAR = 80 + 弹的判定直径约 20）；单颗实打队长最大生命 SPILL_PCT。每只的飞法写在各自脚本里
const SPILL_PCT := 0.05
const SPILL_HOLD := 0.2
const SPILL_NEAR := 60.0
const SPILL_REACT := 0.7   # 从显形到碰着队长（按他此刻的位置、弹的初速和朝向）至少这么久，来得及躲
const SPILL_EDGE := 18.0
const SPILL_STEP := 24.0
const SPILL_CLEAR := 100.0
const SPILL_FACE := 0.2618   # 圈和扇：朝队长 ±15° 不出


func spill_x(e: Dictionary) -> float:
	return Bal.v("boss/spill_x_" + knob_key(e), 0.0)


## 旋钮开着、Boss 也没倒在地上（克雷松第一条命打空的 3 秒里没人推进它的弹，放出来只会定在原地）
func spill_on(e: Dictionary) -> bool:
	return spill_x(e) > 0.0 and not e.get("coma", false)


func spill_n(e: Dictionary, n: int) -> int:
	return roundi(float(n) * spill_x(e))


## 单颗的 pct：shot() 打到人是 pct × 100 × pat_x × bul_x × dmg_x × dmg_k，这里全除回去，再按队长现在的最大生命折（pd 的 100% 按 100 点生命算）；
## 难度档和局内涨伤（dmod / enemy_dmg_mult）照常乘在上面
func spill_pct(e: Dictionary) -> float:
	var t: String = str(e.type)
	var k: float = Bal.v("boss/pat_x_" + t, 1.0) * Bal.v("boss/bul_x_" + t, 1.0) * Bal.v("boss/dmg_x_" + t, 1.0) * Bal.v("boss/sami_dmg_k", 1.0) * float(e.get("dmg_k", 1.0))
	return SPILL_PCT * g.max_hp / 100.0 / maxf(0.01, k)


## 出点在场内（离圈边 SPILL_EDGE 以上）；没冻结场地时不限
func spill_in(p: Vector2, edge := SPILL_EDGE) -> bool:
	return not g.zone_frozen or p.distance_to(g.zone_next_c) <= g.zone_next_r - edge


## 放一颗：mv 记账用的招名，stay = 在场秒数（含显形）。返回放没放出来
func spill(e: Dictionary, mv: String, p: Vector2, ang: float, spd: float, tier: int, stay: float, o := {}) -> bool:
	if not p.is_finite() or not spill_on(e) or p.distance_to(g.ppos) < SPILL_NEAR or not spill_in(p):
		return false   # 坐标坏掉的弹打不到人，可照地光会跟着它铺满全屏
	var to: Vector2 = g.ppos - p
	var fw: float = to.dot(Vector2.from_angle(ang))
	if fw > 0.0 and to.length_squared() - fw * fw < 900.0 and float(o.get("hold", SPILL_HOLD)) + (fw - 25.0) / maxf(1.0, spd) < SPILL_REACT:   # 横着差不到 30 = 会碰上；25 = 队长 + 弹的判定半径再留一点
		return false
	var o2: Dictionary = {"hold": SPILL_HOLD, "no_extend": true, "lay": "余波"}
	o2.merge(o, true)
	o2["life"] = maxf(0.1, stay - float(o2.hold))
	var n0: int = g.ebullets.size()
	shot(e, p, ang, spd, tier, spill_pct(e), o2)
	if g.ebullets.size() == n0:
		return false
	var b: Dictionary = g.ebullets[g.ebullets.size() - 1]
	b["spill"] = mv
	b["spill_b"] = spill_batch(e, mv)
	b["bpct"] = SPILL_PCT
	return true


## 这颗算哪一把：一次出手的余波算一把，回声另算一把（docs/448 §8.6 的中弹率按把数）。只记账
func spill_batch(e: Dictionary, mv: String) -> int:
	return int((e.get("cast_n", {}) as Dictionary).get(mv.trim_suffix("·回声"), 0))


## 场上的余波里 hit.call(弹) 为真的，按到期散掉（让路、倒下时用）。只碰带 spill 标记的弹
func spill_clear(hit: Callable) -> void:
	for b in g.ebullets:
		if b.life > 0.0 and b.has("spill") and hit.call(b):
			b.life = 0.0
			b["_die"] = "expire"


## a→b 落在场内（离圈边 SPILL_EDGE 以上）的那一段 [a', b']；整条在外面、两头叠在一起（12-24：没有方向，除出来是 nan）返回 []
func spill_seg(a: Vector2, b: Vector2) -> Array:
	if not g.zone_frozen:
		return [a, b] if a.distance_squared_to(b) > 1.0 else []
	var d: Vector2 = b - a
	var f: Vector2 = a - g.zone_next_c
	var rr: float = g.zone_next_r - SPILL_EDGE
	var l2: float = d.length_squared()
	if l2 < 1.0:
		return []
	var h: float = f.dot(d)
	var q: float = h * h - l2 * (f.length_squared() - rr * rr)
	if q <= 0.0:
		return []
	var t0: float = clampf((-h - sqrt(q)) / l2, 0.0, 1.0)
	var t1: float = clampf((-h + sqrt(q)) / l2, 0.0, 1.0)
	return [a + d * t0, a + d * t1] if (t1 - t0) * sqrt(l2) > 40.0 else []


## 一簇 n 颗的位置：以 c 为心，沿 u 每排 row 颗，多的朝 v 叠排。排里随机往中间收一点、排间错几像素，不排成格子（只往里收，簇间净空不变）
func spill_clump(c: Vector2, u: Vector2, v: Vector2, n: int, row: int) -> Array:
	var rng: RandomNumberGenerator = g.rng_enemy
	var out: Array = []
	for i in n:
		var in_row: int = mini(row, n - (i / row) * row)
		out.append(c + u * (float(i % row) - float(in_row - 1) * 0.5) * SPILL_STEP * rng.randf_range(0.75, 1.0) + v * (float(i / row) * SPILL_STEP + rng.randf_range(-6.0, 6.0)))
	return out


## 沿线分簇：先裁到场内，每侧 2–3 簇（放不下就 1 簇），两侧错开，簇间净空 ≥80，颗数不减（簇里放不下的朝外叠排）。
## sides = [1, -1] 两侧都出，[1] 只出一侧；shift 让整组沿线挪一段（回声换位置用）。返回 [[点, 侧, 线的方向角], …]，往哪飞由调用方定
func spill_line(a: Vector2, b: Vector2, n: int, off: float, sides: Array = [1.0, -1.0], shift := 0.0) -> Array:
	var sg: Array = spill_seg(a, b)
	if sg.is_empty() or n <= 0:
		return []
	var u: Vector2 = (sg[1] as Vector2) - (sg[0] as Vector2)
	var ln: float = u.length()
	u /= ln
	var m0: float = minf(40.0, ln * 0.1)   # 两端各让开一点，簇铺开不会伸出圈外
	ln -= 2.0 * m0
	var out: Array = []
	for s in sides.size():
		var m: int = n / sides.size() + (1 if s < n % sides.size() else 0)
		var nc := 1
		var row: int = clampi(int(ln * 0.4 / SPILL_STEP) + 1, 1, 4)
		for k in [3, 2]:
			var rw: int = int(floor((ln / float(k) - SPILL_CLEAR) / SPILL_STEP)) + 1
			if rw >= 2 and m >= k * 2:
				nc = k
				row = clampi(rw, 2, 4)
				break
		var v: Vector2 = u.orthogonal() * float(sides[s])
		var u0: float = 0.5 if sides.size() == 1 else (0.3 if s == 0 else 0.7)
		for i in nc:
			var cnt: int = m / nc + (1 if i < m % nc else 0)
			var c: Vector2 = (sg[0] as Vector2) + u * (m0 + ln * fposmod((float(i) + u0) / float(nc) + shift, 1.0)) + v * off
			for p in spill_clump(c, u, v, cnt, row):
				out.append([p, float(sides[s]), u.angle()])
	return out


## 从一点往外开时各簇的朝向：[a0 ± half] 里随机取 nc 个，两两隔 sep 以上，不正对队长 ±15°；取不够就少几簇。
## at > 0：簇心离 c 这么远，那里要在场内、near 以内没有别的余波弹
func spill_dirs(c: Vector2, a0: float, half: float, nc: int, sep: float, at := 0.0, near := 100.0) -> Array:
	var la: float = (g.ppos - c).angle()
	var old: PackedVector2Array = _spill_old() if at > 0.0 else PackedVector2Array()
	var out: Array = []
	for t in 60:
		if out.size() >= nc:
			break
		var a: float = a0 + g.rng_enemy.randf_range(-half, half)
		if at > 0.0 and not (spill_in(c + Vector2.from_angle(a) * at, 36.0) and _spill_free(old, c + Vector2.from_angle(a) * at, near)):
			continue
		if absf(angle_difference(a, la)) >= SPILL_FACE and out.all(func(x): return absf(angle_difference(a, float(x))) >= sep):
			out.append(a)
	return out


## 场上还活着的余波弹在哪（挑新簇的地方时避开，免得前后两波叠成一团）
func _spill_old() -> PackedVector2Array:
	var out := PackedVector2Array()
	for b in g.ebullets:
		if b.life > 0.0 and b.has("spill"):
			out.append(b.pos)
	return out


func _spill_free(old: PackedVector2Array, p: Vector2, d: float) -> bool:
	for q in old:
		if q.distance_squared_to(p) < d * d:
			return false
	return true


## 一绺 n 颗每排几颗：两头细、中间宽。12 颗以内最宽 3，再多最宽 4
func spill_rows(n: int) -> Array:
	if n < 6:
		return [[], [1], [1, 1], [1, 2], [1, 2, 1], [1, 2, 2]][maxi(n, 0)]
	var m: int = 3 if n <= 12 else 4
	var rows: Array = [1, 2]
	for k in (n - 6) / m:
		rows.append(m)
	rows.append_array([[2, 1], [2, 1, 1], [2, 2, 1], [3, 2, 1]][(n - 6) % m])
	return rows


## 沿弧挑簇心：圆心 c、半径 r、[ang ± half] 的弧上随机取 nc 个，两两隔 sep 以上；离圈边 edge 以内、朝队长 ±15°、120 px 里已经有余波弹的地方不用，放不下就少取几个。
## gy = 纵向压扁：扇形的边是正圆，传 1；落地圈画和判都是椭圆，传 combat.GROUND_Y。skip(点, 径向角) 返回真 = 这个位置不用。返回 [[点, 径向角], …]，沿弧从 ang − half 数起；簇排成什么样由调用方定
func spill_arc(c: Vector2, r: float, ang: float, half: float, nc: int, sep: float, gy := 1.0, edge := 42.0, skip := Callable()) -> Array:
	var la: float = (g.ppos - c).angle()
	var old: PackedVector2Array = _spill_old()
	var ok: Array = []
	for i in 48:
		var a: float = ang - half + 2.0 * half * (float(i) + 0.5) / 48.0
		var p: Vector2 = c + Vector2(cos(a), sin(a) * gy) * r
		var pa: float = (p - c).angle()
		if absf(angle_difference(pa, la)) >= SPILL_FACE and spill_in(p, edge) and _spill_free(old, p, 120.0):
			ok.append([p, pa])
	var cs: Array = []
	var no := {}
	for t in 60:
		if ok.is_empty() or cs.size() >= nc:
			break
		var k: int = g.rng_enemy.randi_range(0, ok.size() - 1)
		if not no.has(k) and cs.all(func(j): return (ok[k][0] as Vector2).distance_to(ok[j][0]) >= sep):
			if skip.is_valid() and skip.call(ok[k][0], ok[k][1]):
				no[k] = true   # 抽到才算：skip 可能不便宜
			else:
				cs.append(k)
	cs.sort()
	return cs.map(func(j): return ok[j])


## 朝向 a 正对队长（±15° 以内）时挪到 ±17°：先定好朝向、晚一会儿才出的簇用（这段时间队长可能走到那个方向上）
func spill_aside(c: Vector2, a: float) -> float:
	var la: float = (g.ppos - c).angle()
	var d: float = angle_difference(la, a)
	return a if absf(d) >= SPILL_FACE else la + (0.3 if d >= 0.0 else -0.3)


func ring(e: Dictionary, c: Vector2, n: int, spd: float, tier: int, pct: float, gaps: Array = [], a0 := 0.0, o := {}) -> void:
	for i in n:
		var a: float = a0 + TAU * float(i) / float(n)
		var skip := false
		for ga in gaps:
			if absf(angle_difference(a, float(ga))) < GAP:
				skip = true
		if not skip:
			shot(e, c, a, spd, tier, pct, o)


func fan(e: Dictionary, c: Vector2, ang: float, half: float, n: int, spd: float, tier: int, pct: float, o := {}) -> void:
	for i in n:
		var a: float = ang + (lerpf(-half, half, float(i) / float(n - 1)) if n > 1 else 0.0)
		shot(e, c, a, spd, tier, pct, o)


func aim(e: Dictionary, c: Vector2, n: int, step: float, spd: float, tier: int, pct: float, o := {}) -> void:
	fan(e, c, (g.ppos - c).angle(), step * float(n - 1) * 0.5, n, spd, tier, pct, o)


## 缺口朝向：缺口环两个缺口，一个朝主控（保证能躲），一个对面偏 90°
func gaps_at(c: Vector2, k := 2) -> Array:
	var a: float = (g.ppos - c).angle()
	return [a] if k <= 1 else [a, a + PI * 0.6]


## ---- 预警（结算走 telegraph 现成 act：sweep 扇形 / shot 直线 / lob 落点圈 / stab 突进）
## 12-22 docs/448 D2：w_* 预警都带 bpct（原始 pct，只记账）：测试台单发分布按招式 pct 分开（telegraph.warn_damage 命中时设 bench_pct，同 hit_now）
func w_cone(e: Dictionary, ang: float, half: float, r: float, dur: float, pct: float, nm: String, x := {}) -> Dictionary:
	var d := {"ang": ang, "half": half, "r": r, "follow": true, "act": "sweep", "name": nm, "col": col(e), "dmg": pd(e, pct, true), "bpct": pct, "skin": "mc_cone"}
	if pct <= 0.0:
		d.act = "tell"   # 只画预警（雪幕扇形、道标线等弹幕前的提示），结算不判伤害
	d.merge(x, true)
	return _warn(e, "cone", dur, d)


func w_line(e: Dictionary, ang: float, ln: float, wid: float, dur: float, pct: float, nm: String, x := {}) -> Dictionary:
	var d := {"ang": ang, "len": ln, "wid": wid, "act": "shot", "name": nm, "col": col(e), "dmg": pd(e, pct, true), "bpct": pct, "skin": "mc_line"}
	if pct <= 0.0:
		d.act = "tell"   # 只画预警（雪幕扇形、道标线等弹幕前的提示），结算不判伤害
	d.merge(x, true)
	return _warn(e, "line", dur, d)


func w_circle(e: Dictionary, pos: Vector2, r: float, dur: float, pct: float, nm: String, x := {}) -> Dictionary:
	var d := {"pos": pos, "r": r, "act": "lob", "name": nm, "col": col(e), "dmg": pd(e, pct, true), "bpct": pct}
	if pct <= 0.0:
		d.act = "tell"   # 只画预警（雪幕扇形、道标线等弹幕前的提示），结算不判伤害
	d.merge(x, true)
	return _warn(e, "circle", dur, d)


func w_self(e: Dictionary, r: float, dur: float, pct: float, nm: String, x := {}) -> Dictionary:
	var d := {"follow": true, "r": r, "act": "lob", "name": nm, "col": col(e), "dmg": pd(e, pct, true), "bpct": pct}
	if pct <= 0.0:
		d.act = "tell"   # 只画预警（雪幕扇形、道标线等弹幕前的提示），结算不判伤害
	d.merge(x, true)
	return _warn(e, "circle", dur, d)


## 直线突进：沿线冲 ln（结算时一次性判定整条线 + 本体被推过去），冲完 e.kb 按 900/s² 减速
func w_stab(e: Dictionary, ang: float, ln: float, wid: float, dur: float, pct: float, nm: String, x := {}) -> Dictionary:
	var d := {"ang": ang, "len": ln, "wid": wid, "act": "stab", "spd": sqrt(1800.0 * ln), "name": nm, "col": col(e), "dmg": pd(e, pct, true), "bpct": pct, "skin": "mc_line"}
	if pct <= 0.0:
		d.act = "tell"   # 只画预警（雪幕扇形、道标线等弹幕前的提示），结算不判伤害
	d.merge(x, true)
	return _warn(e, "line", dur, d)


## ---- 直接判定（脚本自己的场上实体、地形推进等）：按落点圈结算一次，伤害口径同预警（docs/393 §12）
func hit_now(e: Dictionary, pos: Vector2, r: float, pct: float, x := {}) -> bool:
	var hp0: float = g.hp
	var w := {"shape": "circle", "pos": pos, "r": r, "owner": e, "dmg": pd(e, pct), "act": "lob", "corrode": 0.0}
	w.merge(x, true)
	g.set_meta("bench_pct", pct)   # 12-19 测试台按招式 pct 分开记单发（boss_bench on_lose）
	g.tele.warn_damage(w)
	g.remove_meta("bench_pct")
	return g.hp < hp0


## ---- 临时障碍（冰桩 / 冰峰 / 冰柱，docs/393 §11.10）：e.obst = [{pos, r, until}]；只挡队长走路（每帧推出去）；12-16 用户：招式不受地形影响，不再挡 Boss 的弹
func add_obst(e: Dictionary, pos: Vector2, r: float, life: float) -> void:
	if not e.has("obst"):
		e["obst"] = []
	e.obst.append({"pos": pos, "r": r, "until": g.t + life})


func obst_tick(e: Dictionary) -> void:
	if not e.has("obst") or e.obst.is_empty():
		return
	e.obst = e.obst.filter(func(o): return float(o.until) > g.t)
	for o in e.obst:
		var d: Vector2 = g.ppos - o.pos
		var rr: float = float(o.r) + 10.0
		if d.length() < rr:
			g.ppos = o.pos + (d.normalized() if d.length() > 0.1 else Vector2.DOWN) * rr


func obst_at(e: Dictionary, p: Vector2, pad := 0.0) -> bool:
	for o in e.get("obst", []):
		if p.distance_to(o.pos) < float(o.r) + pad:
			return true
	return false


## ---- 延时队列
func later(e: Dictionary, delay: float, f: Callable) -> void:
	if not e.has("sq"):
		e["sq"] = []
	e.sq.append([g.t + delay, f, str(e.get("q_cx", ""))])   # 第 3 项：出招上下文（§19 #3 让路，见 cast）


func tick(e: Dictionary, dt: float) -> void:
	e["q_cx"] = ""   # 出招上下文只在同步调用里有效（cast / later 回调 / 预警结算回调各自设回），每帧开头清一次防残留
	e["q_dt"] = dt
	if str(e.type) in ["will", "lead", "cresson", "khan", "lion"]:
		e["shot_cap"] = 320   # 11-30 结局 Boss 密度目标：均值 ≥60、峰值 ≥200（docs/393 §15.11）
	MC.step_shots(g, e, dt)
	if e.has("sq") and not e.sq.is_empty():
		var due: Array = []
		var keep: Array = []
		for it in e.sq:
			if g.t >= float(it[0]):
				due.append(it)
			else:
				keep.append(it)
		e.sq = keep
		for it in due:
			if not e.dead and not e.get("coma", false):
				e["q_cx"] = str(it[2]) if (it as Array).size() > 2 else ""
				(it[1] as Callable).call()
				e["q_cx"] = ""
	if act_i(e) >= 1:
		_tint2(e, tint2_col)


## 选招：本帧可以出招且不在上一招的占用时间里 → 可放的招里挑最久没放过的（11-26：原来按表顺序放第一条，表尾的招会被冷却短的招一直挤掉）
func pick(e: Dictionary, ready: bool, dir: Vector2, dist: float) -> void:
	if not ready or g.t < float(e.get("busy_t", 0.0)) or e.get("coma", false) or e.get("demo_hold", false):
		return   # demo_hold：只有演示（tests/sami_fx_demo --ai）置，逐招强制出招时不让它自己挑招（12-22 docs/448 A1：原来靠每帧顶 busy_t，连主拍 / 压力层一起饿死）
	if not e.has("used_t"):
		e["used_t"] = {}
	var cand: Array = []
	for m in moves(e):
		if dist < float(m[2]) or dist > float(m[3]):
			continue
		if float(e.get("cds", {}).get(str(m[0]), 0.0)) > g.t:
			continue
		cand.append(m)
	cand.sort_custom(func(x, y): return float(e.used_t.get(str(x[0]), -1.0)) < float(e.used_t.get(str(y[0]), -1.0)))
	for m in cand:
		var busy: float = cast(e, m, dir, dist)
		if busy < 0.0:
			continue
		_cd(e, str(m[0]), float(m[1]) * float(e.get("cd_k", 1.0)))
		e.used_t[str(m[0])] = g.t
		e.busy_t = g.t + busy
		return


## 本幕招式表（子类覆写）
func moves(_e: Dictionary) -> Array:
	return []


## 验收用：全部招式（各幕合起来）
func all_moves(e: Dictionary) -> Array:
	return moves(e)


func demo_moves(e: Dictionary) -> Array:
	return all_moves(e).map(func(m): return str(m[0]))


func force_move(e: Dictionary, nm: String, dir: Vector2, dist: float) -> bool:
	for m in all_moves(e):
		if str(m[0]) == nm:
			return cast(e, m, dir, dist) >= 0.0   # 12-22 第三步补充 P0：走共用出招入口，BOSSMOVES / 演示也让路
	return false


## ---- §19 #3 背景弹让路（12-22 docs/448 第三步补充 P0，协调人定；二次复核改小数档、缺省 0）：
## 只给大招 / 合招 / 带弹图案的招让路（子类 quiet_moves 列招名），短的纯预警招不让。静场 = 出招 → 本招最后一段结算后 1.5 秒：
## 招函数里建的预警和弹，连同 later 延后段、预警结算回调里补的段（冲击波、收尾小斩、连锁喷发…），都带着出招的招名（e.q_cx），
## 各自把 bg_quiet 推到「结算 + 1.5」（预警 = 到点，弹 = 显形放出）；出招当帧先按占用时间垫底。
## 招式自己逐帧结算的持续段（克雷松维度回荡跑点、回荡环带、剪枝合拢）不推静场；出招前已定的压力层延后段照样落下（docs/448 §4 第 7 条）。
## boss/<knob_key>_bg_quiet = k（0–1）：静场里压力层计时的暂停比例，q_hold 每帧把到点时刻往后挪 q_dt × k（不丢轮次、结束后不扎堆补发）。
## 1 = A 档（全停），0.5 = 静场里压力层半速，0 = 只关让路（缺省，用户 12-22 定先关，定密度时再按 docs/448 §7.2 的三档选）。
## 0 只关让路，不等于 main：d4e5fa48f 以来的 §3、第三步 C1–C3、B1–B27、历盘射程（P7）、二次复核 F 项都照旧（如游荡者静场尾 1.35、B21、
## 回旋 1.65、克雷松星屑挪到选招之后）；直接改压力层的是 §19 #4 no_extend：克雷松星屑和双王全部弹不再被冻结场地续飞 6 秒
## （main 刻度最长约 11 秒、星屑约 9 秒）（docs/448 §4 第 7 条 / §6.4；12-22 三次复核 yield:F1）。
## pick / force_move / 各只出招组都走 cast，BOSSMOVES 和演示同样让路。双王由 _quiet_both 按招预先算好（同一档）。
## 雪祀不走这里：祭鼓节奏卡「招式在场第 2 拍减半」按 cast_until = 出招 + busy 判，一幕从不触发，二幕只在寒灾第一小节和空洞道标触发，
## 不等于 §19 #3 让路（docs/448 §4 第 7 条，等用户定）；利刃冻结，不设
const QUIET_TAIL := 1.5


func quiet_moves(_e: Dictionary) -> Array:
	return []


## 让路档位 k（0–1；缺省 0 = 只关让路）
func quiet_k(e: Dictionary) -> float:
	return clampf(Bal.v("boss/" + knob_key(e) + "_bg_quiet", 0.0), 0.0, 1.0)


func quiet_on(e: Dictionary) -> bool:
	return quiet_k(e) > 0.0


func quiet_now(e: Dictionary) -> bool:
	return g.t < float(e.get("bg_quiet", 0.0))


func quiet_to(e: Dictionary, t: float) -> void:
	e["bg_quiet"] = maxf(float(e.get("bg_quiet", 0.0)), t)


## 这一帧压力层计时的暂停比例：静场外 0，静场里 = 档位 k（1 = 全停）
func q_k(e: Dictionary) -> float:
	return quiet_k(e) if quiet_now(e) else 0.0


## 压力层让路：静场里把到点时刻 e[key] 往后挪这一帧的 dt × k（k = 1 暂停计时、0.5 半速），返回 true = 这一帧不出（只有 k = 1 全停）
func q_hold(e: Dictionary, key: String) -> bool:
	var k: float = q_k(e)
	if k <= 0.0:
		return false
	if e.has(key):
		e[key] = float(e[key]) + float(e.get("q_dt", 0.0)) * k
	return k >= 1.0


## 共用出招入口：m = [名, 冷却, 最近, 最远, 函数]；返回招函数的占用（<0 = 放不出）
func cast(e: Dictionary, m: Array, dir: Vector2, dist: float) -> float:
	var nm: String = str(m[0])
	var q0: String = str(e.get("q_cx", ""))
	var qm: String = nm if nm in quiet_moves(e) and quiet_on(e) else ""
	e["q_cx"] = qm
	var busy: float = float((m[4] as Callable).call(e, dir, dist))
	if busy >= 0.0:
		note_cast(e, nm)
	if busy >= 0.0 and qm != "":
		quiet_to(e, g.t + busy)   # 出招当帧先按占用垫底（只在 later 里出段的招，到点前也算在静场里）
	e["q_cx"] = q0
	return busy


## 量具记账（12-22 二次复核 M1，只记账）：每出手一次 e.cast_n[招名] + 1，演示 --free 按它记招。
## 原来按冷却表 cds 变大记，漏了组内不查冷却的招、克雷松三重闪现、双王一幕拖圈大招 / 导演招；不走 cast 的出手各自补调这里
func note_cast(e: Dictionary, nm: String) -> void:
	var cn: Dictionary = e.get("cast_n", {})
	cn[nm] = int(cn.get(nm, 0)) + 1
	e["cast_n"] = cn


## ---- 受伤倍率：脆弱窗口 vuln(e, 秒, 倍率) + 子类 base_taken
func vuln(e: Dictionary, dur: float, mult: float) -> void:
	var live: bool = g.t < float(e.get("vuln_until", 0.0))
	e["vuln_until"] = maxf(float(e.get("vuln_until", 0.0)), g.t + dur)
	# 12-22 第三步补充 B20：窗口没过期时倍率取大（原来直接覆盖，后开的低倍率会把没走完的高倍率窗口降档：双王的对决后仰和借刀砸中会叠上，每 60 秒至少一次；现值 ×2.95 / ×2.5）
	e["vuln_mult"] = maxf(float(e.get("vuln_mult", 1.0)), mult) if live else mult
	e["brk_len"] = dur
	e["break_ring_until"] = e.vuln_until


func taken_mult(e: Dictionary) -> float:
	var m: float = base_taken(e)
	if float(e.get("vuln_until", 0.0)) > g.t:
		m *= float(e.get("vuln_mult", 1.0))
	return m


func base_taken(_e: Dictionary) -> float:
	return 1.0


## 召机制小怪（照常掉经验）
func summon(e: Dictionary, type: String, n: int, r := 60.0, at := Vector2.INF) -> Array:
	var out: Array = []
	if not D.ENEMIES.has(type):
		return out
	var c: Vector2 = e.pos if at == Vector2.INF else at
	for i in n:
		var p: Vector2 = c + Vector2.from_angle(TAU * float(i) / float(maxi(1, n)) + float(e.id % 7)) * r
		out.append(g.spawner.spawn_enemy(type, p))
	return out


func kingdoms():
	return g.mech("kingdom")


## 攻击特效模块（themes/sami/mech/mech_fx.gd，docs/401；只画）。没装（别的主题借脚本）时返回 null，调用方判空
func sfx():
	return g.mech("fx")


## ---- 常驻弹幕（11-26 用户：结局 Boss 弹幕密度不低于水月最终 Boss，同屏均值 ≥60）：慢、可躲、低伤的底层图案，招式叠在上面
## kind：snow（意志，北边落雪，银凇挡）/ shard（木裂，周身冰屑环，朝队长留缺口）/ petal（克雷松，苗圃飘出的打旋花瓣）/ sand（双王，自西向东的沙粒条）
## ---- 12-22 docs/448 D1 密度键（等值接线：缺省 1 = 现行为，不动数值）：压力层间隔 ÷ dens_k(e)、每股颗数 × cnt_k(e, n)（取整、≥1）。
## 键 boss/<knob_key>_dens、_cnt；cnt_k 第三个参数换后缀另数「几处源」（_src：几块苗圃 / 几处破土 / 几组刻度）和「几只小怪」（_relay：抽链 / 部族应和）。
## knob_key 缺省 = 种类（shaman / shaman2 / vine / vine2 / cresson）；双王两只共用 twin（twin.gd 覆盖）。意志用自己的 will_dens，不走这里；利刃冻结中不接
func knob_key(e: Dictionary) -> String:
	return str(e.type)


func dens_k(e: Dictionary) -> float:
	return maxf(0.2, Bal.v("boss/" + knob_key(e) + "_dens", 1.0))


func cnt_k(e: Dictionary, n: int, kk := "cnt") -> int:
	return maxi(1, roundi(float(n) * Bal.v("boss/" + knob_key(e) + "_" + kk, 1.0)))


## 一股弹的角度偏移：n 等于原颗数时原样返回 base（逐字节等值），否则在 base 首尾之间均分 n 份
func fan_k(base: Array, n: int) -> Array:
	if n == base.size():
		return base
	if n <= 1:
		return [0.5 * (float(base[0]) + float(base[base.size() - 1]))]
	var o: Array = []
	for i in n:
		o.append(lerpf(float(base[0]), float(base[base.size() - 1]), float(i) / float(n - 1)))
	return o


func ambient(e: Dictionary, dt: float, kind: String) -> void:
	if e.get("coma", false) or e.get("invuln", false):
		return
	e["amb_acc"] = float(e.get("amb_acc", 0.0)) + dt
	var c: Vector2 = center(e)
	var ar: float = float(D.ENEMIES[e.type].get("arena_r", 520.0))
	var k: int = int(e.get("amb_n", 0))
	match kind:
		"snow":
			while float(e.amb_acc) >= 0.14:   # 每秒 7 片，速 90，约 9 秒落到底
				e.amb_acc = float(e.amb_acc) - 0.14
				k += 1
				var x: float = c.x + (float((k * 7919) % 1000) / 1000.0 * 2.0 - 1.0) * ar
				shot(e, Vector2(x, c.y - ar * 0.55), PI * 0.5 + (float((k * 31) % 7) - 3.0) * 0.04, 90.0, 1, 0.03, {"life": 9.5, "small": true})
		"shard":
			while float(e.amb_acc) >= 1.3:   # 每 1.3 秒一圈 14 片，速 80，朝队长留缺口
				e.amb_acc = float(e.amb_acc) - 1.3
				k += 1
				ring(e, e.pos, 14, 80.0, 1, 0.04, [(g.ppos - e.pos).angle()], float(k) * 0.26, {"life": 6.0, "small": true})
		"petal":
			while float(e.amb_acc) >= 0.25:   # 每秒 4 片，从苗圃（没有就从本体）飘出、打旋
				e.amb_acc = float(e.amb_acc) - 0.25
				k += 1
				var src: Vector2 = e.pos
				var km = kingdoms()
				if km != null:
					var ns: Array = km.list.filter(func(x): return x.kind == "nursery" and not x.has("b"))   # 裂隙留的苗圃带不当花瓣源（12-22 docs/448 C2）
					if not ns.is_empty():
						src = ns[k % ns.size()].pos
				shot(e, src, float((k * 137) % 360) * PI / 180.0, 70.0, 1, 0.04, {"turn": 0.8 if k % 2 == 0 else -0.8, "life": 7.0, "small": true})
		"sand":
			var iv: float = 3.2 / dens_k(e)   # 12-22 docs/448 D1：÷ boss/twin_dens（缺省 1）
			while float(e.amb_acc) >= iv:   # 每 3.2 秒一股（12-07 协调人审片：双王总量减半，1.6 → 3.2），自西向东 110
				e.amb_acc = float(e.amb_acc) - iv
				k += 1
				# 12-03 弹密度（协调人审 695bbce2c 第 4 条：满屏小红弹均匀点阵太散）：一行 6 枚 → 相邻 3 道成一组的 3 枚（用户 12-22 定：背景弹用小档，档位 2 → 0，成组不变），
				# 组的位置每行换（7 道里取连续 3 道，起点按 k 跳），读成一股一股的沙流
				var i0: int = (k * 3) % 5
				for i in range(i0, mini(i0 + cnt_k(e, 3), 7)):   # 12-22 D1：道数 × boss/twin_cnt（7 道封顶）
					var y: float = c.y - ar * 0.85 + ar * 1.7 * (float(i) + 0.5) / 7.0 + float(k % 3) * 20.0
					shot(e, Vector2(c.x - ar - 20.0, y), 0.0, 110.0, 0, 0.04, {"life": 9.8, "lay": "沙流"})   # 小档（用户 12-22 定，大小表示威胁轻重；12-03 起曾用大档补当量）
	e["amb_n"] = k


## 场地中心（最终 Boss 冻结场地 = 缩圈圆心；中期 Boss 用出场时队长的位置）
func center(e: Dictionary) -> Vector2:
	if g.zone_frozen:
		return g.zone_c
	if not e.has("home"):
		e["home"] = g.ppos
	return e.home


## 占位画法挂钩（mech_kingdom.draw_ground 之后由 sami_draw 统一调；子类画自己的场上实体）
func draw(_e: Dictionary, _cv) -> void:
	pass


## ---- 测试机器人的主轴行为（docs/142b 第 7 条「测试机器人必须会主轴」；core/bot.gd 在 Boss 战里问这里）----
## 返回想去的方向（不必归一，长度当权重）；Vector2.INF = 没意见，走机器人原来的逻辑。
## --axisbot=0（调试）：机器人故意不理主轴（测「不理主轴用时 ×2」那一档）；各 Boss 的 axis_ignore 可写反着来的走法
static var _axis_mode := -1


func axis_on() -> bool:
	if _axis_mode < 0:
		_axis_mode = 0 if Cfg.dev_args().has("--axisbot=0") else 1
	return _axis_mode == 1


func bot_axis(e: Dictionary, p: Vector2) -> Vector2:
	return axis_do(e, p) if axis_on() else axis_ignore(e, p)


func axis_do(_e: Dictionary, _p: Vector2) -> Vector2:
	return Vector2.INF


func axis_ignore(_e: Dictionary, _p: Vector2) -> Vector2:
	return Vector2.INF


## 走到 q：到了（< tol）返回 ZERO（站定），否则单位方向
func go_to(p: Vector2, q: Vector2, tol := 14.0) -> Vector2:
	var d: Vector2 = q - p
	return Vector2.ZERO if d.length() < tol else d.normalized()


## 特效挂钩（docs/401 §11–14）：只画，不改玩法状态；没有 fx 机制时什么都不做
func _fx(kind: String, p: Vector2, a := 0.0, b := 0.0) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.blade_event(kind, p, a, b)


## 出招动作（纯画面，不进判定）：rel 秒后出手；world.gd._sfx_pose 按 <tex>_attack 帧条的出手帧对齐（docs/401 §17）。
## act = 这一招对应的原作动作（<tex>_<act> 帧条，render/boss_pose.gd，docs/448 §9.3），空 = 攻击条；x 见 boss_pose.gd（hold 出手后多撑几秒、fx 脸朝哪边）
func pose(e: Dictionary, rel: float, act := "", x := {}) -> void:
	if BossPose.on_e(e):
		super(e, rel, act, x)
		return
	var sp := {"t0": g.t, "rel": g.t + maxf(0.0, rel)}
	if act != "":
		var o = e.get("sfx_pose")
		if o is Dictionary and str(o.get("act", "")) == act and g.t >= float(o.rel) and g.t < float(o.rel) + float(o.get("hold", 0.0)) + 0.05:
			sp["again"] = float(o.rel)   # 同一个动作还举着：接着打下一拍，不从头举
		sp["act"] = act
		sp.merge(x)
	e["sfx_pose"] = sp


## 起手 / 命中音按材料选（docs/455 第 13–17 号，用户 12-25 定；放音在 sfx.play_mat / mat_tap）：先看招名，再看是哪只 Boss。
## 表里没有的（利刃 / 游荡者、克雷松）照旧用共用的 cue_*。--bal=sfx/boss_mat=0 全部退回旧音
const SND_MAT := {"shaman": "ice", "shaman2": "ice", "will": "ice", "lead": "wood", "vine": "wood", "vine2": "wood", "khan": "fire", "lion": "sand"}
const SND_MV := {"自然之怒": "earth", "大地醒转": "earth", "破土": "earth", "根涌": "earth", "源石剥落": "earth", "源石虫自爆": "earth",
	"热泵轮喷": "fire", "喷口喷发": "fire", "喷口引爆": "fire", "熔岩团落点": "fire", "抖落余烬": "fire", "霜息": "ice", "扫雪": "ice", "流沙": "sand"}


static func snd_mat(type: String, nm: String) -> String:
	if not SND_MAT.has(type) or Bal.v("sfx/boss_mat", 1.0) <= 0.0:
		return ""
	return str(SND_MV.get(nm, SND_MAT[type]))


## 不走预警的招（历盘、沙漏、战士之誓这类）没有人替它出声，在这里放：材料同上。soft = 一下接一下的，放轻的一声
func mat_snd(e: Dictionary, nm: String, stage := "start", soft := false) -> void:
	var m := snd_mat(str(e.type), nm)
	if m == "":
		return
	if soft:
		Sfx.mat_tap(m)
	else:
		Sfx.play_mat(m, stage)


## 预警画法（docs/401 §12 / §15）：利刃 / 游荡者与结局四 Boss 有 fx 机制时挂 skin sami_blade，通用描边 / 填充跳过（telegraph_draw.quiet），
## 由 mech_fx 按各自元素画有体积的预警（裂缝 / 渗雾 / 实物先冒头）；原 skin 存 skin0
const FX_WARN := ["blade", "wanderer", "will", "lead", "cresson", "khan", "lion", "shaman", "shaman2", "vine", "vine2"]


func _warn(e: Dictionary, shape: String, dur: float, d: Dictionary) -> Dictionary:
	# 12-22 docs/448 D2：没有名字、也没写 mv 的段记到 4 秒内最近一次有名字的招下（boss_trial.move_tag 先读 mv；原来落到 skin「sami_blade」）；
	# 压力层 / 常驻层的预警各自显式写 mv，不靠这里；只记账
	if str(d.get("name", "")) == "" and str(d.get("mv", "")) == "":
		var mn: String = str(e.get("move_name", ""))
		d["mv"] = mn if mn != "" and g.t - float(e.get("move_t", -99.0)) < 4.0 else "无名"
	d["smat"] = snd_mat(str(e.type), str(d.get("name", "")) if str(d.get("name", "")) != "" else str(d.get("mv", "")))
	if g.mech("fx") != null and str(e.type) in FX_WARN:
		d["skin0"] = d.get("skin", "")
		d["skin"] = "sami_blade"
		if shape == "line" and str(e.type) in ["blade", "wanderer"]:
			d["mark_rim"] = false   # 12-07 协调人审片（游荡者 3:44 / 3:51 / 4:11）：敌方标记外缘在长条上是直角细线框（12-03 已否）；判定范围由统一预警实底 + 收缩边交代
	var w: Dictionary = super(e, shape, dur, d)
	var qc: String = str(e.get("q_cx", ""))
	if qc != "":
		w["q_cx"] = qc   # telegraph._resolve 调结算回调时把出招上下文设回去（回调里补的段也算本招）
		quiet_to(e, g.t + float(w.dur) + QUIET_TAIL)   # §19 #3 A 档：这一段结算后 1.5 秒（见 cast）
	# 出手帧对齐（docs/429 第 6 项 A④）：结局 Boss 带名字的招式预警自动按结算时刻 pose（只写画面字段 sfx_pose，不抽随机数）；
	# 脚本已先手写了 pose 且还没出手的不覆盖；利刃 / 游荡者由 mech_fx 自己对齐，雪祀每招已手写
	if BossPose.on_e(e):   # 身体自己跟着预警走（render/boss_pose.gd）：不锁身体、又没招名的是背景层或附带的一段，不动
		if not w.has("pose") and not w.get("lock", true) and str(w.get("name", "")) == "":
			w["pose"] = false
	elif str(e.type) in POSE_AUTO and str(w.get("name", "")) != "" and float(w.dur) > 0.25:
		var sp = e.get("sfx_pose")
		if not (sp is Dictionary and g.t < float(sp.rel)):
			pose(e, float(w.dur))
	return w


const POSE_AUTO := ["will", "lead", "cresson", "khan", "lion", "vine", "vine2"]


## ---- 测试机器人看的危险区（11-28，docs/393 §14.15）：脚本自己结算、不进 g.warns 的东西（推进的地形前沿、环带、雪幕、围笼…）
## 子类覆写；q 在危险区（含 pad 余量）返回 true。只给 core/bot.gd 打分用，不画、不判伤。
## 前沿类按「已经在前沿上 + 前沿 0.7 秒内会扫到」算，免得机器人站在前沿正前方等着挨
func bot_hazard(_e: Dictionary, _q: Vector2, _pad: float) -> bool:
	return false


## 推进前沿：前沿当前在 fr、速度 spd，点到起点的距离 d；在 [fr − pad, fr + spd × 0.7 + pad] 里算危险
func front_hit(d: float, fr: float, spd: float, pad: float, wid := 30.0) -> bool:
	return d > fr - wid - pad and d < fr + wid + spd * 0.7 + pad

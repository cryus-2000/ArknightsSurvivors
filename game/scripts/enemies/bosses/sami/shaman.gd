## 陷落雪祀（3:30）/ 空洞雪祀（7:00）：主轴与数值 docs/393 §2.3–§2.4，招式 §11.3（11-25 差异化定稿），尺寸 §12.4（威慑改数）。主轴「挡馈赠」：
## 每 2 小节画出链路 0.8 秒（12-03 祭鼓起放在偶数小节第 4 拍空拍，12.8 / 12.0 秒；原每 15 秒）（雪祀 → 最近 3 只小怪，首跳 ≤ hop × 2.5 = 275、之后每跳 ≤110；空洞 4 只，首跳 ≤362、之后 ≤145），馈赠球沿链以 220（空洞 260）px/秒跳；
## 队长碰到球 → 链断、雪祀冻僵 2.5 秒受伤 ×1.5（二幕两条链：挡一条 1.5 秒、两条 3 秒）；没挡住，跳到的小怪 10 秒移速 ×2（封顶 140，mech_foes）。
## 空洞雪祀：场上 2 棵族树，链的最后一跳附近有树就跳树，树腐化 20 秒、每 8 秒刷 3 只躯壳。
## 移动：ai ranged 保持 220–300；队长贴近 160 内「踏雪」跳开 280（冷却 4）；空拍主动换位跳 340（每 ≥10 秒一次，落地不甩弹；原每 10 秒 ≥320、落地溅 8 粒雪，§12.4）。寒冷：命中 +30（cold_add）。
## 招：一幕 A 寒链·弹射 ② / B 风雪·斜飘 ③ / C 霜陷·冰晶 ① / D 冰柱寒链 ④；二幕加 E 寒灾（波动雪带）/ F 踏雪·收屑 ②；空洞加 G 虚无道标 ② 三角，冷却 ×0.9。
## 持续压力「风向」：场上一直有风，每 12 秒换方向；雪祀自己的弹顺风偏 30 px/秒（B / E 的雪按风向飘）。
## 11-28 表现改版（docs/393 §14.5）：主要表现 = 冰链。常驻「风雪幕 / 雪旋」删掉；A 冰链在小怪之间弹跳（跳距按概念图 fm_s1 放大到 240 / 300），每个落点炸一团冰晶；
## B 风雪·斜飘删掉；D 改冰链围笼（围着队长收拢）；E 改链扫；F 冰脚印连成冰链再断；G 改四边形道标围笼；各招的弹只剩冰棱余波（现走 _icicles；_chips 已无调用方）。
## 12-03 祭鼓（docs/393 §16.1）：4 拍一小节（1.6 / 1.5 秒一拍），招式结算对齐第 1 拍、每幕 4 招轮换（_plan / _rotation），第 4 拍真空（只放馈赠 / 换位 / <33% 齐鸣）；原出招组删
## 12-06 v4（docs/393 §17.4）：删「风向」（本作拟，原作无；弹不再顺风漂，寒灾链扫改由本体朝队长方向甩出）；
## 弹分三档（水月 danmaku_v2 4.5 / 6 / 9）：齐鸣本体圈 = 大（tier 2），祭鼓甩链（重拍 / 第 2 拍扇）/ 各招余波主体 = 中（tier 1；重拍原为大，用户 12-22 定背景层 ≤1 档；余波 12-22 docs/448 C1 从小档升上来，
## 判定半径 9 → 10、面积 +23%，画面都是 bR 7 不变），小怪崩出 = 小（tier 0）；
## 围笼 / 链扫打中队长加轻震（打击反馈）。
extends "res://scripts/enemies/bosses/sami/sami_boss.gd"


const ICE_SPD := 200.0    # 冰棱（11-30 水月框架，docs/393 §15.4）：冰链甩出的冰棱，中弹，hold 0.25 秒显形后飞
const ICE_PCT := 0.06     # 冰棱单发（不吃 pat_x，同利刃刃波）
const T_S := 0            # 12-06 弹三档（spec/bullets §1，水月 danmaku_v2）：小 4.5 = 小怪崩出
const T_M := 1            # 中 6 = 祭鼓甩链扇（重拍 / 第 2 拍）/ 各招余波主体（12-22 docs/448 C1，§19 #2：A 落点、C 冰枝、D 链崩、F 链断、G 笼边；原来是小档）
const T_L := 2            # 大 9 = 齐鸣本体圈（点名招）


func _hol(e: Dictionary) -> bool:
	return e.type == "shaman2"


func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, _mate) -> void:
	tick(e, dt)
	e.cd_k = (0.9 if _hol(e) else 1.0) * Bal.v("boss/cd_x_" + str(e.type), 1.0)   # 11-26 中期加强：出招间隔倍率
	_tick_cage(e)
	_tick_sweep(e)
	_tick_snow(e)
	if _hol(e) and not e.has("trees"):
		var c: Vector2 = center(e)
		e["trees"] = [{"pos": c + Vector2(-260, 120), "rot": 0.0, "next": 0.0}, {"pos": c + Vector2(260, -120), "rot": 0.0, "next": 0.0}]
	for t in e.get("trees", []):
		if float(t.rot) > g.t and g.t >= float(t.next):
			t.next = g.t + 8.0
			summon(e, "husk", 3, 40.0, t.pos)
	var frozen: bool = float(e.get("break_t", 0.0)) > 0.0
	if frozen:
		e.still_until = g.t + float(e.break_t)   # 12-22 docs/448 B1：冻僵期间站定（sami mech_foes.enemy_spd 读 still_until）
		BossPose.drop(e, g.t, "beat")   # 抬起的那一拍作废（见 _strike）：杖放下，不空挥（只给画面）
	# 踏雪：队长贴近 160 内跳开 280（§12.4）；冻僵中不跳（12-22 docs/448 B1：原来近身打冻僵窗口反而会被踏雪跳开）
	if dist < 160.0 and float(e.get("hop_t", 0.0)) <= g.t and e.get("dash_t", 0.0) <= 0.0 and not frozen:
		e.hop_t = g.t + 4.0
		_hop(e, -dir, 280.0)
	# 12-03 祭鼓（docs/393 §16.1）：主动换位、馈赠挪到小节第 4 拍（空拍），出招结算对齐第 1 拍，都在 _beat 里
	e.ready_now = ready
	_balls(e, dt)
	_chop(e, dt)
	_beat(e)
	_poke(e, dt, dir, dist)


## 默认远程普攻改走 shot()（12-22 docs/448 B1）：数据 ai ranged / range 300 / cd 99，原来引擎 enemies.gd ranged 分支每 cd × 0.82 秒在射程内
## 直接 eai.shoot 一发圆弹（e.dmg × 0.7，命中再 × 0.75；不吃 bul_x / bul_cap、不带 born / no_extend，冻僵中照打；一场 0–1 发）。
## 现在由脚本接管引擎计时器 cdt（顶住不让引擎开火，首发时刻沿用出生时随机的 cdt），同射程、同节奏发一枚冰棱（中档）；
## 伤害等值（pct 除掉 pat_x，同冰棱 _ipct；= e.dmg × 0.525），冻僵中不打。
## 12-22 二次复核 shaman:F3：门槛补齐原引擎（enemies.gd）：晕眩时整段跳过、计时不走（held）；封印 / 锁身预警（wind）/ 蓄力（channel）时不开火、冷却留着；
## 出手动作 pose 0.0：出手帧对齐当帧出弹，之后播收势（同 twin.gd 历盘）。12-22 三次复核 mid:F1：原 pose 0.4 照抄 eai.shoot 的出手后姿态，
## 放进萨米 pose()（rel = 离出手还有几秒）变成冰棱先飞出约 134 px、0.4 秒后才抬杖；祭鼓每拍 pose(e, PRE) 与普攻互相覆盖的窗口是 0.2 秒
func _poke(e: Dictionary, dt: float, dir: Vector2, dist: float) -> void:
	if not e.has("poke_t"):
		e.poke_t = float(e.get("cdt", 0.0))
	e.cdt = 1e9
	if float(e.get("stun", 0.0)) > 0.0:
		return
	e.poke_t = float(e.poke_t) - dt
	if float(e.poke_t) > 0.0 or dist >= float(e.get("range", 0.0)) or e.age < 2.0 or float(e.get("break_t", 0.0)) > 0.0 or e.get("coma", false):
		return
	if float(e.get("seal_t", 0.0)) > g.t or float(e.get("wind", 0.0)) > 0.0 or float(e.get("channel", 0.0)) > 0.0:
		return
	e.poke_t = float(e.cd) * 0.82
	pose(e, 0.0)
	Sfx.enemy(g.eai.shot_sfx(e, g.eai.def_of(e)), e.pos.distance_to(g.ppos))
	var pct: float = 0.525 * base_dmg(e) / 100.0 / maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))
	shot(e, e.pos, dir.angle(), 336.0, T_M, pct, _ice(T_M, {"life": 2.0, "lay": "普攻"}))


## ---- 余波冰屑（11-28，docs/393 §14.1）：n 片短程冰屑，沿 ang 两侧 ±spread 散开，飞约 150 就化掉；不瞄队长
func _chips(e: Dictionary, p: Vector2, ang: float, n: int, spread := 0.6) -> void:
	for i in n:
		var u: float = 0.0 if n == 1 else (float(i) / float(n - 1) * 2.0 - 1.0)
		shot(e, p, ang + u * spread, 150.0, T_S, _ipct(e), _ice(T_S, {"life": 1.0}))


## 12-22 docs/393 §19 #1（docs/448 §3）：雪祀的弹全是冰棱 / 冰屑 → 菱形长弹、弹头朝飞行方向（小 / 中档 bR 7、大档 8.5；木裂冰弹只有中档 ICE bR 7 / 大档 ICE_L 8.5，
## 雪祀多一个小档、也画 bR 7，补充更正：原写「同木裂」）。
## 只改画面（boss_bullet_draw._kind），判定半径仍按档
func _ice(tier: int, o: Dictionary) -> Dictionary:
	var d: Dictionary = o.duplicate()
	d["bshape"] = "diamond"
	d["bR"] = 8.5 if tier >= T_L else 7.0
	return d


## 冰棱 / 冰屑单发：不吃招式倍率 pat_x（11-30 修：原来冰屑 0.05 × pat_x 7.7 每片都顶到 25% 封顶）
func _ipct(e: Dictionary) -> float:
	return ICE_PCT / maxf(0.1, Bal.v("boss/pat_x_" + str(e.type), 1.0))


## ---- 招式余波（docs/448 §8.4，协调人 12-22；缺省关，见 sami_boss.spill）。冰块只崩一小段就停；雪在原地慢飘、左右摆，不外冲。
## 只跟重拍上的招，最晚重拍后 3.4 秒散光，第 4 拍（空拍，重拍后 4.8 秒）里没有
const SNOW := {"bshape": "orb", "bR": 6.0}
const SNOW_K := 18.0   # 一片雪 n 颗，半径 18·√n；相邻约 34，弹画出来约 30


## 一小把冰块：从 c 朝 a 呈扇面崩出去，前排快、后排慢，约 1.6 秒停下，走 0.8 × v
func _ice_bits(e: Dictionary, mv: String, c: Vector2, a: float, n: int, tier: int, stay: float, v := 150.0) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var d := Vector2.from_angle(a)
	for i in n:
		var row: int = i / 3
		var j: float = float(i % 3) - float(mini(3, n - row * 3) - 1) * 0.5
		var v1: float = v * (1.0 - 0.2 * float(row)) * rng.randf_range(0.92, 1.08)
		spill(e, mv, c + (d.orthogonal() * j - d * float(row)) * 34.0, a - j * 0.3 + rng.randf_range(-0.08, 0.08), v1, tier, stay, _ice(tier, {"acc": -v1 / 1.6, "vmin": 8.0}))


## 一片松松散开的雪：以 c 为心葵花籽式铺开，不叠；先后落下，大致朝 a 慢慢飘，左右摆（_tick_snow）
func _snow(e: Dictionary, mv: String, c: Vector2, a: float, n: int, stay: float) -> void:
	if not spill_on(e):
		return
	var rng: RandomNumberGenerator = g.rng_enemy
	var a1: float = rng.randf() * TAU
	for i in n:
		var p: Vector2 = c + Vector2.from_angle(a1 + 2.4 * float(i)) * SNOW_K * sqrt(float(i) + 0.5) + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0))
		if spill(e, mv, p, a + rng.randf_range(-0.5, 0.5), rng.randf_range(20.0, 45.0), 1, stay, SNOW.merged({"hold": SPILL_HOLD + rng.randf_range(0.0, 0.35)})):
			var b: Dictionary = g.ebullets[g.ebullets.size() - 1]
			b["sway"] = rng.randf_range(3.0, 4.5)
			b["sway_ph"] = rng.randf() * TAU


func _tick_snow(e: Dictionary) -> void:
	if not spill_on(e):
		return
	for b in g.ebullets:
		if b.life > 0.0 and b.has("sway") and int(b.source_id) == int(e.id):
			b["turn"] = float(b.sway) * cos(TAU * float(b.age) / 1.3 + float(b.sway_ph))


## 倒下以后没人推进它的弹：冰块不再减速、没出发的定在原地，所以余波按到期散掉（它自己的冰棱照旧）
func on_kill(e: Dictionary) -> void:
	spill_clear(func(b): return int(b.get("source_id", -1)) == int(e.id))


## 沿一段链子两侧掉雪：每侧 2 片或 1 片，哪种落得多用哪种（一片最多 9 颗，两片之间隔不开时每片再少几颗），沿链挪一挪，
## 和同一侧别的雪净空 ≥80 才落；一侧落不下的归另一侧。run = [起点, 终点]：队长正往外跑的那一路，盖得住它的位置不落。返回落了几颗
func _snow_along(e: Dictionary, mv: String, a: Vector2, b: Vector2, n: int, off: float, run := []) -> int:
	var sg: Array = spill_seg(a, b)
	if sg.is_empty() or not spill_on(e):
		return 0
	var u: Vector2 = (sg[1] as Vector2) - (sg[0] as Vector2)
	var ln: float = u.length()
	u /= ln
	var cap: int = mini(9, int(pow(maxf(0.0, ln * 0.5 - SNOW_GAP) * 0.5 / SNOW_K, 2.0)))   # 每侧两片时一片最多几颗
	var put := 0
	for s in 2:
		var v: Vector2 = u.orthogonal() * (1.0 if s == 0 else -1.0)
		var want: int = (n + 1) / 2 if s == 0 else n - put
		var done := false
		for nc in ([2, 1] if mini(want, cap * 2) >= mini(want, 9) else [1, 2]):
			var m: int = mini(want, cap * 2 if nc == 2 else 9)
			var r: float = SNOW_K * sqrt(ceilf(float(m) / float(nc)))
			if m < 3 * int(nc):
				continue
			for f in ([0.5, 0.36, 0.64] if nc == 2 else [0.5, 0.34, 0.66, 0.2, 0.8]):
				var cs: Array = range(nc).map(func(i): return (sg[0] as Vector2) + u * ln * (float(i) + float(f)) / float(nc) + v * (off + r))
				if cs.all(func(c): return spill_in(c, 30.0) and _snow_free(c, r, a, v) and (run.is_empty() or Geometry2D.get_closest_point_to_segment(c, run[0], run[1]).distance_to(c) > r + SNOW_RUN)):
					for i in int(nc):
						_snow(e, mv, cs[i], v.angle(), m / int(nc) + (1 if i < m % int(nc) else 0), 2.2)
					put += m
					done = true
					break
			if done:
				break
	return put


const SNOW_GAP := 110.0   # 两片雪之间：净空 80 + 一颗弹画出来的大小
const SNOW_RUN := 40.0    # 雪离队长往外跑的那一路：两边的判定半径约 17 + 他跑到之前雪飘的二十来 px


## c 处半径 r 的一片雪，和场上别的雪隔没隔开。只比同一侧的（过 a、朝 v 那半边）：隔着链子的另一侧不挡路
func _snow_free(c: Vector2, r: float, a: Vector2, v: Vector2) -> bool:
	for b in g.ebullets:
		if b.life > 0.0 and b.has("sway") and ((b.pos as Vector2) - a).dot(v) > 0.0 and (b.pos as Vector2).distance_to(c) < r + SNOW_GAP - 15.0:
			return false
	return true


## 寒链：落点 b 顺着链子抽来的方向多崩几小把冰；连到这个落点的那节链子（a → b）抖下雪。
## sn = {ice 还剩几颗冰, left 还剩几颗雪, segs 还剩几节}：冰和雪都按落点平分，这一节落不下的留给后面
func _chain_spill(e: Dictionary, a: Vector2, b: Vector2, sn: Dictionary) -> void:
	if not spill_on(e):
		return
	var segs: float = maxf(1.0, float(sn.segs))
	var m: int = ceili(float(sn.ice) / segs)
	var ds: Array = spill_dirs(b, (b - a).angle(), 1.9, clampi(ceili(float(m) / 6.0), 2, 3), 1.3, 90.0)   # 平时两把；整条链只有一个落点时冰多，分三把
	for i in ds.size():
		var c1: int = m / ds.size() + (1 if i < m % ds.size() else 0)
		_ice_bits(e, "寒链·弹射", b + Vector2.from_angle(float(ds[i])) * (62.0 + 34.0 * float(maxi(0, (c1 + 2) / 3 - 2))), float(ds[i]), c1, T_M, 2.2)   # 超过两排的往外挪，后排不退到落点上
	if not ds.is_empty():
		sn.ice = int(sn.ice) - m
	# 躲这招是背着落点往外直跑（1.6 秒约 290）。雪几乎不动，SPILL_REACT 只按弹自己的速度算，管不到他自己跑进刚落下的雪里：那一路不落
	var d: Vector2 = g.ppos - b
	var run: Array = [g.ppos, g.ppos + d.normalized() * 290.0] if d.length() > 1.0 and d.length() < 260.0 else []
	sn.left = int(sn.left) - _snow_along(e, "寒链·弹射", a, b, ceili(float(sn.left) / segs), 22.0, run)
	sn.segs = int(sn.segs) - 1


## 霜陷：冰晶炸开的大块分三把从冰枝之间崩出去，0.6 秒后雪粉落在每把冰块走过的地方；三把之间是空的。a0 = 冰枝的起始角。
## 冰枝之间有 6 个空，隔一个用一个；雪祀就在旁边时取不朝着他的那三个，免得糊在他身上
func _crystal_spill(e: Dictionary, p: Vector2, a0: float) -> void:
	if not spill_on(e):
		return
	var n1: int = spill_n(e, 14)
	var n2: int = spill_n(e, 20)
	var ab: float = ((e.pos as Vector2) - p).angle()
	var far: Array = [0.25, 0.75].map(func(o): return range(3).map(func(k): return absf(angle_difference(ab, a0 + TAU * (float(k) + float(o)) / 3.0))).min())
	var o0: float = 0.25 if float(far[0]) >= float(far[1]) else 0.75
	for k in 3:
		var a: float = spill_aside(p, a0 + TAU * (float(k) + o0) / 3.0 + g.rng_enemy.randf_range(-0.12, 0.12))
		_ice_bits(e, "霜陷·冰晶", p + Vector2.from_angle(a) * 78.0, a, n1 / 3 + (1 if k < n1 % 3 else 0), T_L, 2.2, 185.0)
		later(e, 0.6, func(): _snow(e, "霜陷·冰晶", p + Vector2.from_angle(a) * 118.0, a, n2 / 3 + (1 if k < n2 % 3 else 0), 2.2))


## 冰柱寒链：四段好链崩开，每段几块大冰往外崩，0.6 秒后链子收过的那片地落雪；两段断口是出口，不出。mid = 这一段的中点方向，r = 收到底的半径，k = 四段好链里的第几段
func _cage_spill(e: Dictionary, c: Vector2, mid: float, r: float, k: int) -> void:
	if not spill_on(e):
		return
	var n1: int = spill_n(e, 12)
	var n2: int = spill_n(e, 24)
	_ice_bits(e, "冰柱寒链", c + Vector2.from_angle(mid) * (r + 40.0), mid + 0.17, n1 / 4 + (1 if k < n1 % 4 else 0), T_L, 2.2, 185.0)   # 0.17：和原有那 3 枚冰棱（中点 ±0.35）错开
	later(e, 0.6, func(): _snow(e, "冰柱寒链", c + Vector2.from_angle(mid) * 200.0, mid, n2 / 4 + (1 if k < n2 % 4 else 0), 2.0))


## ---- 冰棱（11-30 水月框架，docs/393 §15.4）：从 c 处沿 ang ±half 排出 n 枚冰棱，hold 0.25 秒显形后以 200 px/秒飞到 reach；
## half ≥ π 时绕一圈均分；gaps 里的方向 ±0.3 弧度不出（缺口）
func _icicles(e: Dictionary, c: Vector2, ang: float, half: float, n: int, r0: float, reach := 520.0, gaps: Array = [], tier := T_S, lay := "") -> void:
	for i in n:
		var u: float = 0.0 if n == 1 else float(i) / float(n - 1)
		var a: float = ang + lerpf(-half, half, u) if half < PI - 0.01 else ang + TAU * float(i) / float(n)
		var skip := false
		for ga in gaps:
			if absf(angle_difference(a, float(ga))) < 0.3:
				skip = true
		if skip:
			continue
		var o := {"hold": 0.25, "life": maxf(0.6, (reach - r0) / ICE_SPD)}
		if lay != "":
			o["lay"] = lay   # 12-22 docs/448 A5：祭鼓压力层记来源（只记账）
		shot(e, c + Vector2.from_angle(a) * r0, a, ICE_SPD, tier, _ipct(e), _ice(tier, o))


## ---- 祭鼓（12-03 节奏卡，docs/393 §16.1；11-30 角色：祭司 = 固定节拍像打鼓、逐段加密、末段齐鸣）。
## 鼓点固定：陷落 1.6 秒 / 空洞 1.5 秒一拍，一幕二幕都不变速；4 拍一小节（6.4 / 6.0 秒），网格从 bar0 起算、不漂：
##   第 1 拍「重拍」：本小节的招式结算落在这一拍（出招时刻 = 重拍 − 该招预警时长，见 LEAD），每小节最多 1 招；没招就甩链 A；
##   第 2 拍「甩链 A」：雪祀朝队长甩扇形冰棱（按剩余生命 7 / 9 / 11 枚；招式在场时减半）；
##   第 3 拍「抽链 B」：冰链抽中最近 2 / 3 / 4 只小怪，每只崩 3 枚冰棱朝队长；没小怪改回 A；
##   第 4 拍「空拍」：压力层全停，只放馈赠球（偶数小节）和主动换位跳；生命 <33% 时奇数小节的空拍改「齐鸣」
##   （本体一圈 12 枚 + 520 内最多 6 只小怪各一圈 6 枚，冰链同时连上所有小怪）。
## 每拍一记鼓声（重拍 shaman_drum_hi，其余 shaman_drum，空拍更轻）+ 本体击鼓动作（pose：拍前 0.2 秒抬杖、拍上落下）；
## e.drum = {t 落拍时刻, k 拍位 0–3, bar 小节号, heavy 是否重拍} 给画面会话做本体击鼓 / 挥杖，不用地面圆环。
const PRE := 0.2   # 抬杖提前量：拍前 0.2 秒 pose，落杖 = 鼓声 = 拍点


func _bt(e: Dictionary) -> float:
	return (1.5 if _hol(e) else 1.6) / dens_k(e)   # 12-22 docs/448 D1：拍长 ÷ boss/<种类>_dens（缺省 1；测试台 _beat_stat 同读）


## 各招「出招 → 第一下结算」的时长（结算对齐重拍）；E 链扫两道分在相邻两个小节的重拍上，占 2 小节
func _lead(nm: String) -> float:
	return {"寒链·弹射": 1.05, "霜陷·冰晶": 0.9, "冰柱寒链": 2.1, "寒灾": 1.0 + SWEEP_LEN * 0.5 / SWEEP_SPD, "踏雪·收屑": 0.8, "虚无道标": 0.9}.get(nm, 1.0)


func _bars(nm: String) -> int:
	return 2 if nm == "寒灾" else 1


func _beat(e: Dictionary) -> void:
	if not e.has("bar0"):
		e.bar0 = g.t + 2.5
		e.beat_n = 0
		e.mv_bars = {}
		_plan(e, 0)
	var k: int = int(e.beat_n)
	var bt: float = _bt(e)
	var at: float = float(e.bar0) + float(k) * bt
	if g.t < at - PRE:
		return
	e.beat_n = k + 1
	var pos: int = k % 4
	var bar: int = k / 4
	if pos == 0:
		_plan(e, bar + 1)   # 下一小节的招：出招时刻 = 下一个重拍 − 预警时长（≥ 3 拍之后，够排）
	if e.get("coma", false) or float(e.get("break_t", 0.0)) > 0.0:
		return   # 冻僵（馈赠反噬 / 砍树都走 start_break 写 break_t）：网格照走，这几拍不敲（12-22 docs/448 B1：原来只看 coma，雪祀从不置 coma，冻僵时照敲）
	pose(e, PRE, "", {"beat": true})
	e["drum"] = {"t": at, "k": pos, "bar": bar, "heavy": pos == 0}
	later(e, PRE, func(): _strike(e, pos, bar))


func _strike(e: Dictionary, pos: int, bar: int) -> void:
	if float(e.get("break_t", 0.0)) > 0.0:
		return   # 抬杖后 0.2 秒内被冻僵：这一拍不落（docs/448 B1）
	var hpf: float = float(e.hp) / maxf(1.0, float(e.maxhp))
	var seg: int = 0 if hpf > 0.66 else (1 if hpf > 0.33 else 2)
	var a: float = (g.ppos - e.pos).angle()
	if pos == 0:
		Sfx.play("shaman_drum_hi", -2.0, 1.0, 0.02)
		if not e.mv_bars.has(bar):   # 本小节没招结算：重拍上甩链 A
			_icicles(e, e.pos, a, deg_to_rad(25.0), cnt_k(e, [7, 9, 11][seg]), 30.0, 520.0, [], T_M, "祭鼓")   # 没招时的压力层：中档（用户 12-22 定背景层 ≤1 档，原大档）
		return
	if pos == 3:
		Sfx.play("shaman_drum", -10.0, 0.9, 0.03)
		_rest(e, seg, bar)
		return
	Sfx.play("shaman_drum", -6.0, 1.0, 0.04)
	var moving: bool = g.t < float(e.get("mv_until", 0.0))
	var ms: Array = _relay(e)
	if pos == 1 or ms.is_empty():
		var na: int = cnt_k(e, 13)   # 12-22 D1 × boss/<种类>_cnt；12-03 协调人补当量：第 2 拍扇形冰棱 7 / 9 / 11 → 13（中档 tier 1；招式在场时仍减半）
		_icicles(e, e.pos, a, deg_to_rad(25.0), (na + 1) / 2 if moving else na, 30.0, 520.0, [], T_M, "祭鼓")
		return
	var path2: Array = [e.pos]
	for m in ms.slice(0, cnt_k(e, [2, 3, 4][seg], "relay")):   # 12-22 D1：只数 × boss/<种类>_relay
		var mp2: Vector2 = m.pos
		path2.append(mp2)
		_icicles(e, mp2, (g.ppos - mp2).angle(), deg_to_rad(12.0), cnt_k(e, 5), 16.0, 420.0, [], T_S, "祭鼓")   # 12-03 协调人补当量：每只崩 3 → 5 枚，收成一束（±12°）朝队长一侧，不成圈
	if not e.has("links"):
		e["links"] = []
	e.links.append({"path": path2, "until": g.t + 0.5, "t0": g.t})


## 12-22 docs/448 D1：冻僵秒数倍率（馈赠反噬 2.5 / 1.5 / 3.0、砍树 2.0 都乘；缺省 1）
func _frz_k(e: Dictionary) -> float:
	return Bal.v("boss/" + str(e.type) + "_freeze_k", 1.0)


## 抽链 / 齐鸣用的小怪：离队长 ≥120、离雪祀 <520，按离队长近排
func _relay(e: Dictionary) -> Array:
	var ms: Array = []
	for m in g.enemies:
		if not m.dead and not m.boss and not m.get("chest", false) and (m.pos as Vector2).distance_to(g.ppos) >= 120.0 and (m.pos as Vector2).distance_to(e.pos) < 520.0:
			ms.append(m)
	ms.sort_custom(func(x, y): return (x.pos as Vector2).distance_to(g.ppos) < (y.pos as Vector2).distance_to(g.ppos))
	return ms


## 空拍：压力层停；<33% 奇数小节齐鸣；偶数小节放馈赠球；换位跳（每 ≥10 秒一次，落地不再甩冰棱）
func _rest(e: Dictionary, seg: int, bar: int) -> void:
	if e.get("demo_hold", false):
		return   # 演示（tests/sami_fx_demo --ai）逐招强制出招：空拍的齐鸣 / 馈赠 / 换位跳都不自己放（齐鸣另作一招演，12-22 docs/448 A2）
	if seg == 2 and bar % 2 == 1:
		_chorus(e)
		return
	if bar % 2 == 0 and e.get("ready_now", true) and e.get("balls", []).is_empty():
		_gift(e)
		return
	if g.t >= float(e.get("relo_t", 0.0)) and g.t >= float(e.get("mv_until", 0.0)) and float(e.get("break_t", 0.0)) <= 0.0:
		e.relo_t = g.t + 10.0
		var dir: Vector2 = (g.ppos - e.pos).normalized()
		_hop(e, dir.orthogonal() * (1.0 if bar % 4 < 2 else -1.0), 340.0)


## 齐鸣（<33% 奇数小节的空拍）：本体一圈 12 枚大弹 + 520 内最多 6 只小怪各一圈 6 枚，冰链同时连上所有小怪
func _chorus(e: Dictionary) -> void:
	e.move_name = "齐鸣"
	e.move_t = g.t
	_icicles(e, e.pos, (g.ppos - e.pos).angle() + PI / 12.0, PI, cnt_k(e, 12), 30.0, 460.0, [], T_L)   # 12-22 D1：颗数 / 只数接 boss/<种类>_cnt / _relay
	var path: Array = [e.pos]
	for m in _relay(e).slice(0, cnt_k(e, 6, "relay")):
		var mp: Vector2 = m.pos
		path.append(mp)
		_icicles(e, mp, (g.ppos - mp).angle() + PI / 6.0, PI, cnt_k(e, 6), 16.0, 360.0)
	if not e.has("links"):
		e["links"] = []
	e.links.append({"path": path, "until": g.t + 0.6, "t0": g.t})


## 排第 bar 小节的招：按本幕轮换表挑下一个冷却好的，出招时刻倒推到该小节重拍 − 预警时长
func _plan(e: Dictionary, bar: int) -> void:
	if e.get("demo_hold", false):
		return   # 演示逐招强制出招，不自己排招（12-22 docs/448 A2）
	if int(e.get("busy_bar", -1)) >= bar:
		return   # 上一招（寒灾）还占着这一小节
	var rot: Array = _rotation(e)
	if int(e.get("rot_act", -1)) != act_i(e):
		e.rot_act = act_i(e)
		e.rot_i = 0
	var at: float = float(e.bar0) + float(bar * 4) * _bt(e)
	for j in rot.size():
		var m: Array = rot[(int(e.rot_i) + j) % rot.size()]
		var nm: String = str(m[0])
		var t_cast: float = at - _lead(nm)
		if t_cast < g.t:
			continue
		if float(e.get("cds", {}).get(nm, 0.0)) > t_cast:
			continue
		e.rot_i = (int(e.rot_i) + j + 1) % rot.size()
		e.mv_bars[bar] = true
		if _bars(nm) > 1:
			e.mv_bars[bar + 1] = true
		e.busy_bar = bar + _bars(nm) - 1
		later(e, t_cast - g.t, func(): _cast(e, m, bar))
		return


func _cast(e: Dictionary, m: Array, bar: int) -> void:
	if float(e.get("break_t", 0.0)) > 0.0:
		return   # 12-22 docs/448 B1：被冻僵取消的招，这一小节仍记作有招（mv_bars 留着），冻僵过后的重拍不补甩链大弹扇
	if not e.get("ready_now", true):
		e.mv_bars.erase(bar)
		return
	var dv: Vector2 = g.ppos - e.pos
	var busy: float = float((m[4] as Callable).call(e, dv.normalized(), dv.length()))
	if busy < 0.0:
		e.mv_bars.erase(bar)
		return
	_cd(e, str(m[0]), float(m[1]) * float(e.get("cd_k", 1.0)))
	note_cast(e, str(m[0]))   # 量具记账（雪祀按祭鼓出招，不走 cast）
	e.busy_t = g.t + busy
	e.mv_until = g.t + busy


## 本幕招式轮换（每幕 4 招；个性招 = 馈赠 + 齐鸣，在空拍上，不进轮换）
func _rotation(e: Dictionary) -> Array:
	# 12-03 招式类型表（docs/393 §16.7）：空洞招牌「腐树 + 砍树」——一幕 A / D / C / 腐树，二幕 E / A / G 道标 / 腐树；陷落不变
	if _hol(e):
		if act_i(e) < 1:
			return [_a(), _d(), _c(), _r()]
		return [_e(), _a(), _g(), _r()]
	if act_i(e) < 1:
		return [_a(), _d(), _c(), _f()]
	return [_e(), _a(), _f(), _d()]


## 跳步：按击退写法自推 ln（初速 √(1800·ln)，900/s² 减速）
func _hop(e: Dictionary, d: Vector2, ln: float) -> void:
	e.kb = d.normalized() * sqrt(1800.0 * ln)
	e.kb_self = true
	e.dash_decel = 900.0


## ---- 招式表 [名, 冷却, 最近, 最远, 函数]
func _a() -> Array:
	return ["寒链·弹射", 4.0, 0.0, 9999.0, _a_chain]


func _c() -> Array:
	return ["霜陷·冰晶", 8.0, 0.0, 9999.0, _c_crystal]


func _d() -> Array:
	return ["冰柱寒链", 8.0, 0.0, 9999.0, _d_hex]


func _e() -> Array:
	return ["寒灾", 12.0, 0.0, 9999.0, _e_bands]


func _f() -> Array:
	return ["踏雪·收屑", 9.0, 0.0, 700.0, _f_hop]


func _g() -> Array:
	return ["虚无道标", 12.0, 0.0, 9999.0, _g_beacon]


func _r() -> Array:
	return ["腐树", 14.0, 0.0, 9999.0, _r_rot]


func moves(e: Dictionary) -> Array:
	return _rotation(e)   # 12-03 祭鼓：每幕 4 招按小节轮换（_plan）


func all_moves(e: Dictionary) -> Array:
	var a: Array = [_a(), _c(), _d(), _e(), _g(), _r()] if _hol(e) else [_a(), _c(), _d(), _e(), _f()]
	return a.map(func(m): return [m[0], m[1], 0.0, 9999.0, m[4]])


## ---- A 寒链·弹射（11-28 改冰链，按概念图 fm_s1）：冰链从雪祀射出，在小怪之间弹跳——第一跳找离雪祀 ≤520 的小怪，之后每跳找
## 离上一个落点 ≤240（空洞 ≤300）、离队长最近的小怪，最多 3 跳（空洞 4 跳），最后一跳跳向队长。每个落点 0.3 秒后依次亮一个冰晶圈
## （r 85，11-28 r3 从 70 放大；预警 1.05，12-22 B2 起队长落点按预判位置落、不追踪，锁定 1.05），到点炸开（小怪落点 12%、队长落点 16%，
## 12-03 起两只都每跳 ×0.85；原写空洞每跳 ×0.9），炸开处甩一圈 5 枚冰棱（11-30；原写崩 2 片冰屑）。没有小怪就直接一跳打队长。
## 链本身是空中的弧（只画），伤人的是每个落点的冰晶；离小怪远就安全
func _a_chain(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 0.3)   # 本体动作（11-30，docs/393 §15.4）：抬杖 0.3 → 冰链射出
	var hop: float = 300.0 if _hol(e) else 240.0
	var jumps: int = 4 if _hol(e) else 3
	var cur: Vector2 = e.pos
	var used: Dictionary = {}
	var path: Array = [e.pos]
	for j in jumps:
		var best = null
		var bs := INF
		for m in g.enemies:
			if m.dead or m.boss or m.get("chest", false) or used.has(m.id):
				continue
			var dd: float = (m.pos as Vector2).distance_to(cur)
			if dd > (520.0 if j == 0 else hop):
				continue
			if _chain_crowded(m.pos, path):
				continue
			var sc: float = (m.pos as Vector2).distance_to(g.ppos)
			if sc < bs:
				bs = sc
				best = m
		if best == null:
			break
		used[best.id] = true
		cur = best.pos
		path.append(cur)
	var n: int = path.size()   # 小怪落点数 = n - 1，再加一个队长落点
	var sn := {"ice": spill_n(e, 18), "left": spill_n(e, 24), "segs": n}   # 余波：整条链子崩的冰、抖下的雪
	# 画面：链一节节拱到每只小怪、最后到队长落点。12-22 二次复核 shaman:F5：最后一节画到实际的队长落点圈（先按出手时的队长位置占位，
	# 队长落点生成时改成 q）；原来一直画到出手时的队长位置，B2 预判、B22 横挪后链尾和冰晶圈对不上
	var full: Array = path.duplicate()
	full.append(g.ppos)
	for i in range(1, n + 1):
		var last: bool = i == n
		var pct: float = (0.16 if last else 0.12) * pow(0.85, i - 1)   # 12-03 §16.7：按原作每跳 ×0.85（两只都衰减；原来只有空洞 ×0.9）
		var p: Vector2 = Vector2.INF if last else path[i]
		later(e, 0.3 * (i - 1), func():
			# 12-22 docs/448 B2：最后一跳原来追踪队长 0.2 秒（锁定只剩 0.85，低于 r85 的底线 1.02）；改成出手时按预判位置落圈（同霜陷），全程锁定 1.05
			var q: Vector2 = _chain_aside(e, g.combat.arena_clamp(g.ppos + g.pvel.limit_length(float(g.speed) * 1.5) * 0.3, 90.0), path) if last else p
			if last:
				full[full.size() - 1] = q
			var w := w_circle(e, q, 85.0, 1.05, pct, "寒链·弹射" if i == 1 else "", {"lock": i == 1, "mv": "寒链·弹射"})
			w.cb = func(ww):
				_icicles(e, ww.pos, (ww.pos - e.pos).angle(), PI, 5, 30.0, 280.0, [], T_M)   # 11-30：每个落点冰晶炸开甩一圈 5 枚冰棱
				if spill_x(e) > 0.0:
					_chain_spill(e, full[i - 1], ww.pos, sn))
	if not e.has("links"):
		e["links"] = []
	e.links.append({"path": full, "until": g.t + 0.3 * n + 0.9, "t0": g.t})
	return 0.3 * n + 0.5


## 12-22 docs/393 §19 #5（docs/448 §3）：同一条寒链的落点圈（r85）互相离开 ≥ 1 个直径；离队长 < 1 个直径的小怪也不跳
## （否则它的 12% 落点会和最后一跳的队长落点 16% 叠在一起连吃）
const CHAIN_SEP := 170.0

func _chain_crowded(p: Vector2, path: Array) -> bool:
	if p.distance_to(g.ppos) < CHAIN_SEP:
		return true
	for i in range(1, path.size()):
		if p.distance_to(path[i]) < CHAIN_SEP:
			return true
	return false


## 12-22 第三步补充 B22：队长落点离这条链任一小怪落点 < 1 个直径（170）就沿队长移动的横向挪开（照木裂冻土 _frost_one）：两侧交替、
## 每轮多挪 170，6 次都不行就留在预判位置。原来只在选跳时排除离队长 <170 的小怪（按出手时的队长位置），
## 队长落点要等 0.3·(n−1) 秒才生成，期间队长可能走到小怪落点旁边，两个圈叠在一起连吃
## 二次复核 shaman:F4：按地面椭圆比（ground_d，同落点圈的画法和判定，同藤蔓 B19），只比队长落点生成时还没结算的小怪落点：
## 第 i 个落点 0.3·(i−1) 秒生成、再 1.05 秒结算，队长落点 0.3·(n−1) 秒生成 → 只有 i ≥ n − 3 的还在场（§19 #5「同时在场的落点」）。
## 原来按欧氏 170 比全部落点，纵向错开 122–170 的两圈其实不相交也挪、已炸开的落点也算，模型估计多挪 6–20 个百分点
func _chain_far(c: Vector2, path: Array) -> bool:
	var n: int = path.size()
	for i in range(1, n):
		if 0.3 * float(i - 1) + 1.05 <= 0.3 * float(n - 1):
			continue
		if g.combat.ground_d(c, path[i]) < CHAIN_SEP:
			return false
	return true


func _chain_aside(e: Dictionary, q: Vector2, path: Array) -> Vector2:
	if _chain_far(q, path):
		return q
	var side: Vector2 = (g.pvel.normalized() if g.pvel.length() > 10.0 else (g.ppos - e.pos).normalized()).orthogonal()
	for t in 6:
		var sd: float = 1.0 if t % 2 == 0 else -1.0
		var cand: Vector2 = g.combat.arena_clamp(q + side * sd * CHAIN_SEP * (1.0 + floorf(float(t) / 2.0)), 90.0)
		if _chain_far(cand, path):
			return cand
	return q


## ---- C 霜陷·冰晶（①）：队长预判位置落圈 r 45（0.9 / 0.64），落地后长出六角冰晶：6 根冰枝（长 70；393 宽 16 = 半宽 8，代码 wid 16 是半宽：wid 和画面是设计的 2 倍，判定带（wid + 12 队长半径）28 对 20 约 1.4 倍，docs/448 §4 第 5 条）0.6 秒长满
func _c_crystal(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 0.9)   # 本体动作（11-30，docs/393 §15.4）：杖尖指地 0.9 → 落点结晶
	var p: Vector2 = g.combat.arena_clamp(g.ppos + g.pvel.limit_length(float(g.speed) * 1.5) * 0.3, 60.0)
	var w := w_circle(e, p, 45.0, 0.9, 0.20, "霜陷·冰晶")
	w.cb = func(_ww):
		var a0: float = g.t
		for k in 6:
			w_line(e, a0 + TAU * k / 6.0, 70.0, 16.0, 0.6, 0.06, "", {"lock": false, "pos": p, "mv": "霜陷·冰晶"})
		later(e, 0.6, func():
			for k in 6:
				_icicles(e, p + Vector2.from_angle(a0 + TAU * k / 6.0) * 70.0, a0 + TAU * k / 6.0, 0.0, 1, 0.0, 360.0, [], T_M)   # 11-30：6 根冰枝末端各射出 1 枚冰棱
			if spill_x(e) > 0.0:
				_crystal_spill(e, p, a0))
	return 1.2


## ---- D 冰链围笼（11-28 改）：围着队长立 6 根冰柱（r 220，冰柱可见半径 24），柱间连冰链，显形 0.9 秒后 1.2 秒内收到 r 120；
## 2 段链断开 = 出口（背对雪祀一段、再偏 120° 一段，断口提前 0.9 秒标出）；链扫过队长（不在断口里）12%，一次；收到底链崩断，每段迸 2 片冰屑
const CAGE_R0 := 220.0
const CAGE_R1 := 120.0


func _d_hex(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 0.9)   # 本体动作（11-30，docs/393 §15.4）：杖插地 0.9 → 冰柱立起、开始收
	var c: Vector2 = g.ppos
	var a0: float = (c - e.pos).angle()
	var gaps: Array = [a0, a0 + TAU / 3.0]   # 断口方向（段中点）：背对雪祀那段 + 偏 120°
	w_circle(e, c, CAGE_R0, 0.9, 0.0, "冰柱寒链", {"lock": true})
	for ga in gaps:
		w_line(e, float(ga), CAGE_R0 + 40.0, 30.0, 0.9, 0.0, "", {"lock": false, "pos": c, "mv": "冰柱寒链"})
	e["cage"] = {"c": c, "t0": g.t + 0.9, "a0": a0 - PI / 6.0, "gaps": gaps, "hit": false}
	return 2.3


func _cage_r(cg: Dictionary) -> float:
	return lerpf(CAGE_R0, CAGE_R1, clampf((g.t - float(cg.t0)) / 1.2, 0.0, 1.0))


func _tick_cage(e: Dictionary) -> void:
	var cg = e.get("cage")
	if not (cg is Dictionary) or g.t < float(cg.t0):
		return
	var r: float = _cage_r(cg)
	var dv: Vector2 = g.ppos - (cg.c as Vector2)
	if not cg.hit and absf(dv.length() - r) < 28.0:   # 11-28 r3：链判定半宽 22 → 28
		var in_gap := false
		for ga in cg.gaps:
			if absf(angle_difference(dv.angle(), float(ga))) < PI / 6.0:
				in_gap = true
		if not in_gap:
			cg.hit = true
			if hit_now(e, g.ppos, 1.0, 0.12, {"mv": "冰柱寒链"}) and g.ult != null:
				g.ult.shake(2.0, 0.12)   # 打击反馈：链抽中轻震（只动镜头）
	if g.t - float(cg.t0) >= 1.2:
		var sk := 0
		for k in 6:
			var mid: float = float(cg.a0) + TAU * (float(k) + 0.5) / 6.0
			var broken := false
			for ga in cg.gaps:
				if absf(angle_difference(mid, float(ga))) < PI / 6.0:
					broken = true
			if not broken:
				_icicles(e, (cg.c as Vector2) + Vector2.from_angle(mid) * r, mid, 0.35, 3, 0.0, 420.0, [], T_M)   # 11-30：链崩断每段外甩 3 枚
				if spill_x(e) > 0.0:
					_cage_spill(e, cg.c, mid, r, sk)
				sk += 1
		e.erase("cage")


## ---- E 寒灾（11-28 改链扫；补充 3 提速）：上风处立两根冰柱，柱间一根冰链（宽 30）顺风扫过（200 px/秒，从队长上风 280 扫到下风 280，共 560），
## 链上留 1 个断口（宽 120，11-28 r3 从 140 收窄）；两道，第二道落在下一小节的重拍（12-03 祭鼓：间隔 4 拍 = 6.4 / 6.0 秒，按那时的队长位置和方向重摆；
## 原间隔 1.2 秒），两道断口相距 100–180；每道预警 1.0 秒、链扫 2.8 秒，整招占用 4 拍 + 3.8 = 10.2 / 9.8 秒（原写 5.0 秒）。
## 扫速超过步行（180 = 150 × squad/leader_speed_mult 1.2），只能靠断口躲：断口离队长最远约 100，预警 1.0 + 链走到队长 1.4 秒 = 2.4 秒够走到；扫到 10%，每道一次
func _e_bands(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 1.0)   # 本体动作（11-30，docs/393 §15.4）：举杖 1.0 → 链扫开始
	var wv: Vector2 = (g.ppos - e.pos).normalized()   # 12-06 v4：删风向，链从雪祀这一侧朝队长扫过去（本体甩出）
	if wv == Vector2.ZERO:
		wv = Vector2.RIGHT
	var nrm: Vector2 = wv.orthogonal()
	var c: Vector2 = g.ppos
	if not e.has("sweeps"):
		e["sweeps"] = []
	for k in 2:
		var gap_off: float = [-70.0, 70.0][k] + g.rng_enemy.randf_range(-20.0, 20.0)   # 两道断口相距 100–180，第二道晚 4 拍到（6.4 / 空洞 6.0 秒），走得过去
		later(e, 4.0 * _bt(e) * k, func():   # 12-03 祭鼓：第二道落在下一小节的重拍，按那时的队长位置重新摆
			var cc: Vector2 = c if k == 0 else g.ppos
			if k == 1:   # 第二道按那时雪祀 → 队长的方向重新摆（sweeps 每道自带方向）
				var w1: Vector2 = (g.ppos - e.pos).normalized()
				if w1 != Vector2.ZERO:
					wv = w1
					nrm = wv.orthogonal()
			var p0: Vector2 = cc - wv * SWEEP_LEN * 0.5
			w_line(e, wv.angle(), SWEEP_LEN, 70.0, 1.0, 0.0, "寒灾" if k == 0 else "", {"lock": k == 0, "pos": p0 + nrm * gap_off, "mv": "寒灾"})
			e.sweeps.append({"p0": p0, "w": wv, "n": nrm, "gap": gap_off, "t0": g.t + 1.0, "hit": false}))
	return 4.0 * _bt(e) + 3.8


const SWEEP_SPD := 200.0
const SWEEP_LEN := 560.0
const SWEEP_GAP := 60.0   # 断口半宽（宽 120；11-28 r3 从 140 收窄）


func _sweep_front(sw: Dictionary) -> float:
	return (g.t - float(sw.t0)) * SWEEP_SPD


func _tick_sweep(e: Dictionary) -> void:
	if not e.has("sweeps") or e.sweeps.is_empty():
		return
	var keep: Array = []
	for sw in e.sweeps:
		if g.t < float(sw.t0):
			keep.append(sw)
			continue
		var fr: float = _sweep_front(sw)
		if fr > SWEEP_LEN:
			continue
		keep.append(sw)
		if sw.hit:
			continue
		var dv: Vector2 = g.ppos - (sw.p0 as Vector2)
		if absf(dv.dot(sw.w) - fr) < 22.0 and absf(dv.dot(sw.n) - float(sw.gap)) > SWEEP_GAP and absf(dv.dot(sw.n)) < 700.0:
			sw.hit = true
			if hit_now(e, g.ppos, 1.0, 0.10, {"mv": "寒灾"}) and g.ult != null:
				g.ult.shake(2.0, 0.12)   # 打击反馈：链抽中轻震（只动镜头）
	e.sweeps = keep


## ---- F 踏雪·收屑（二幕 ②）：沿一条穿过队长身边的直线跳 420（393 半宽 30，代码 wid 60；方向偏队长 0.25 rad，队长站着不动、离雪祀 ≲290 也会被扫到，
## 按 393 半宽约 ≲170；docs/448 §4 第 5 条）（0.8 / 0.6），留 6 个冰脚印；
## 11-28：脚印连成冰链（0.6 秒）再崩断，不再飞回冰屑弹
func _f_hop(e: Dictionary, dir: Vector2, _d: float) -> float:
	pose(e, 0.8)   # 本体动作（11-30，docs/393 §15.4）：蹲身 0.8 → 跳出
	var a: float = dir.rotated(0.25).angle()
	var from: Vector2 = e.pos
	var w := w_stab(e, a, 420.0, 60.0, 0.8, 0.16, "踏雪·收屑", {"shake": 2.5})   # 结算轻震（docs/429 第 6 项 C2）
	w.cb = func(ww):
		var dv: Vector2 = Vector2.from_angle(float(ww.ang))
		var land: Vector2 = from + dv * (float(ww.len) - float(e.r))
		var prints: Array = []
		for k in 6:
			prints.append(from + dv * (60.0 * k + 30.0) + dv.orthogonal() * (14.0 if k % 2 == 0 else -14.0))
		e["prints"] = {"pts": prints, "until": g.t + 1.2}
		if spill_x(e) > 0.0:   # 余波：起跳的地方往后踢起一把雪
			_snow(e, "踏雪·收屑", from - dv * 60.0, dv.angle() + PI, spill_n(e, 10), 2.2)
		# 11-28 改连链：6 个冰脚印连成一条冰链（393 半宽 14，代码 wid 28，docs/448 §4 第 5 条；0.6 / 0.6），亮完从两头往中间崩断（中点迸 2 片冰屑）；不再飞回冰屑弹
		var w2 := w_line(e, dv.angle(), from.distance_to(land), 28.0, 0.6, 0.10, "", {"lock": true, "pos": from, "mv": "踏雪·收屑"})
		w2.cb = func(_ww):
			for kk in 4:   # 11-30：冰链崩断，沿链 4 处向两侧各甩 1 枚冰棱
				var q: Vector2 = from.lerp(land, 0.2 + 0.2 * kk)
				_icicles(e, q, dv.angle() + PI * 0.5, 0.0, 1, 0.0, 300.0, [], T_M)
				_icicles(e, q, dv.angle() - PI * 0.5, 0.0, 1, 0.0, 300.0, [], T_M)
			if spill_x(e) > 0.0:
				_snow_along(e, "踏雪·收屑", from, land, spill_n(e, 28), 34.0)
	return 1.8


## ---- G 虚无道标（11-28 改四边形围笼）：4 个道标落成以队长为心、外接半径 300 的正方形（边长约 424），道标之间连冰链（逐段预警 0.9 + 0.6k 秒结算；道标显示 3 秒）；
## 四条边按顺时针每 0.6 秒亮一条结算（0.9 + 0.6k 秒，12-03 §16.7 从 0.5 拉开；代码 wid 16 是半宽，393 写「链宽 16」：wid 和画面是设计的 2 倍，判定带（wid + 12）28 对 20 约 1.4 倍，
## docs/448 §4 第 5 条），往还没亮的那条边外走；每条边结算朝笼内甩 3 枚冰棱（11-30；原写最后一条迸 2 片冰屑）
func _g_beacon(e: Dictionary, _dir: Vector2, _d: float) -> float:
	pose(e, 0.4)   # 本体动作（11-30，docs/393 §15.4）：抛道标 0.4
	var c: Vector2 = g.ppos
	var a0: float = (e.pos - c).angle() + PI / 4.0
	var vs: Array = []
	for k in 4:
		vs.append(c + Vector2.from_angle(a0 + TAU * k / 4.0) * 300.0)
	e["beacons"] = {"pts": vs, "until": g.t + 3.0}
	for k in 4:
		var p: Vector2 = vs[k]
		var q: Vector2 = vs[(k + 1) % 4]
		# 12-03 §16.7：读法从「找缺口」改「卡时机」——四条边顺序结算拉开到每 0.6 秒一条，跨过已结算的那条边出去；带 seq 给画面标顺序号
		var w := w_line(e, (q - p).angle(), p.distance_to(q), 16.0, 0.9 + 0.6 * k, 0.14, "虚无道标" if k == 0 else "", {"lock": k == 0, "pos": p, "seq": k + 1, "mv": "虚无道标"})
		w.cb = func(_ww): _icicles(e, p.lerp(q, 0.5), (c - p.lerp(q, 0.5)).angle(), 0.5, 3, 0.0, 300.0, [], T_M)   # 11-30：每条边结算朝笼内甩 3 枚冰棱
	return 2.9


## ---- 腐树（空洞，12-03 招式类型表 §16.7：可破坏物 + 打掉；关卡「夺树者」：它引来躯壳，要把萨米的族树尽数腐化）：
## 雪祀抬杖 0.4 秒，朝离队长最近的一棵完好族树甩出一颗腐化球（同馈赠球：沿链 260 px/秒，队长身体 / 冲刺可拦下，拦下同馈赠——冻僵 2.5 秒受伤 ×1.5）；
## 球到树 → 树腐化 20 秒、每 8 秒刷 3 只躯壳（原有逻辑）。腐化中的树可以砍：队长站在树 70 内累计 3 秒（e.trees[i].chop 0–3，给画面画进度），
## 砍倒 → 腐化结束、树倒 15 秒（这期间不能再被腐化），雪祀冻僵 2 秒。「站着砍」是本作拟（树不是敌人实体，没有生命条）
const CHOP_R := 70.0
const CHOP_T := 3.0


func _r_rot(e: Dictionary, _dir: Vector2, _d: float) -> float:
	var best = null
	var bd := INF
	for t in e.get("trees", []):
		if float(t.rot) > g.t or float(t.get("fell", 0.0)) > g.t:
			continue
		var dd: float = (t.pos as Vector2).distance_to(g.ppos)
		if dd < bd:
			bd = dd
			best = t
	if best == null:
		return -1.0
	pose(e, 0.4)
	if not e.has("balls") or (e.balls as Array).is_empty():
		e["balls"] = []
		e["gift_hit"] = 0
	e.balls.append({"path": [e.pos, best.pos], "tgts": [], "tree": best, "seg": 0, "p": e.pos, "t0": g.t + 0.4, "dead": false, "rot": true})
	e.move_name = "腐树"
	e.move_t = g.t
	return 1.0


func _chop(e: Dictionary, dt: float) -> void:
	for t in e.get("trees", []):
		if float(t.rot) <= g.t:
			t["chop"] = 0.0
			continue
		if g.ppos.distance_to(t.pos) < CHOP_R:
			t["chop"] = float(t.get("chop", 0.0)) + dt
			if float(t.chop) >= CHOP_T:
				t.chop = 0.0
				t.rot = g.t
				t["fell"] = g.t + 15.0
				g.combat.start_break(e, 2.0 * _frz_k(e))   # 砍树冻僵 2 秒 × boss/<种类>_freeze_k（12-22 D1）
				g.fx.append({"kind": "ring", "pos": t.pos, "r": 40.0, "life": 0.5, "max": 0.5, "col": Color(0.5, 0.85, 0.5)})


## ---- 馈赠：链路 = 雪祀 → 最近的小怪（每跳 ≤ hop），球沿链跳；二幕两条（左右各一）
func _gift(e: Dictionary) -> void:
	var hop: float = 145.0 if _hol(e) else 110.0
	var n: int = 4 if _hol(e) else 3
	var chains: int = 2 if act_i(e) >= 1 else 1
	var used: Dictionary = {}
	e["balls"] = []
	e["gift_hit"] = 0
	for c in chains:
		var side: Vector2 = Vector2.from_angle((g.ppos - e.pos).angle() + (PI * 0.5 if c == 0 else -PI * 0.5)) if chains > 1 else Vector2.ZERO
		var path: Array = [e.pos]
		var cur: Vector2 = e.pos + side * 60.0
		var tgts: Array = []
		for j in n:
			var best = null
			var bd: float = hop * (2.5 if j == 0 else 1.0)
			for m in g.enemies:
				if m.dead or m.boss or m.get("chest", false) or used.has(m.id):
					continue
				var dd: float = m.pos.distance_to(cur)
				if dd < bd:
					bd = dd
					best = m
			if best == null:
				break
			used[best.id] = true
			tgts.append(best)
			cur = best.pos
			path.append(best.pos)
		var tree = null
		if _hol(e):
			for t in e.get("trees", []):
				if float(t.rot) <= g.t and float(t.get("fell", 0.0)) <= g.t and (c == 1 or t.pos.distance_to(cur) < hop * 2.0):
					tree = t
					break
			if tree != null:
				path.append(tree.pos)
		if path.size() < 2:
			continue
		e.balls.append({"path": path, "tgts": tgts, "tree": tree, "seg": 0, "p": e.pos, "t0": g.t + 0.8, "dead": false})
	if not e.balls.is_empty():
		e.move_name = "反自然馈赠"
		e.move_t = g.t


func _balls(e: Dictionary, dt: float) -> void:
	var bs: Array = e.get("balls", [])
	if bs.is_empty():
		return
	var spd: float = 260.0 if _hol(e) else 220.0
	var live := 0
	for b in bs:
		if b.dead:
			continue
		live += 1
		if g.t < float(b.t0):
			continue
		var path: Array = b.path
		var nxt: int = int(b.seg) + 1
		if nxt >= path.size():
			b.dead = true
			continue
		var to: Vector2 = path[nxt]
		if nxt - 1 < b.tgts.size() and nxt >= 1 and nxt - 1 < b.tgts.size():
			var m = b.tgts[nxt - 1]
			if not m.dead:
				to = m.pos
		b.p = b.p.move_toward(to, spd * dt)
		# 队长身体（或冲刺）挡下
		if g.ppos.distance_to(b.p) < 26.0 or (g.dash_t > 0.0 and g.ppos.distance_to(b.p) < 40.0):
			b.dead = true
			e.gift_hit = int(e.gift_hit) + 1
			var two: bool = bs.size() > 1
			var t: float = ((3.0 if e.gift_hit >= 2 else 1.5) if two else 2.5) * _frz_k(e)   # 12-22 docs/448 D1：冻僵秒数 × boss/<种类>_freeze_k（缺省 1）
			g.combat.start_break(e, t)
			vuln(e, t, Bal.v("boss/" + str(e.type) + "_freeze_x", 1.5) / maxf(0.01, Bal.v("boss/break_mult", 1.4)))   # 冻僵期间受伤 ×1.5（已含破绽 break_mult；12-22 D1 键 boss/<种类>_freeze_x）
			g.fx.append({"kind": "ring", "pos": b.p, "r": 30.0, "life": 0.4, "max": 0.4, "col": Color(1.0, 0.85, 0.4)})
			continue
		if b.p.distance_to(to) < 2.0:
			b.seg = nxt
			if nxt - 1 < b.tgts.size():
				var m2 = b.tgts[nxt - 1]
				if not m2.dead:
					m2["gift_until"] = g.t + 10.0
					if g.foe != null:
						g.foe.gifts += 1
			elif b.tree != null:
				b.tree.rot = g.t + 20.0
				b.tree.next = g.t
	if live == 0:
		e.balls = []


## 占位画法：链路（预画 0.8 秒）、馈赠球（金描边）、族树
func _draw_gift(e: Dictionary, cv) -> void:
	for t in e.get("trees", []):
		if float(t.get("fell", 0.0)) > g.t:
			cv.draw_line(t.pos, t.pos + Vector2(30, 8), Color(0.35, 0.3, 0.25, 0.7), 8.0)   # 倒下的树（占位）
			continue
		cv.draw_circle(t.pos, 26.0, Color(0.45, 0.2, 0.5, 0.7) if float(t.rot) > g.t else Color(0.3, 0.5, 0.35, 0.7))
		if float(t.get("chop", 0.0)) > 0.0:
			cv.draw_arc(t.pos, 34.0, -PI * 0.5, -PI * 0.5 + TAU * float(t.chop) / CHOP_T, 24, Color(0.6, 1.0, 0.6, 0.9), 3.0)
	for b in e.get("balls", []):
		if b.dead:
			continue
		var path: Array = b.path
		for i in range(maxi(0, int(b.seg)), path.size() - 1):
			cv.draw_line(path[i], path[i + 1], Color(1.0, 0.85, 0.4, 0.35), 2.0)
		if g.t >= float(b.t0):
			cv.draw_circle(b.p, 9.0, Color(0.6, 0.65, 1.0, 0.95))
			cv.draw_arc(b.p, 11.0, 0.0, TAU, 16, Color(1.0, 0.85, 0.4, 1.0), 2.0)


## 占位画法：馈赠 + 弹跳细链、冰脚印、道标、风向箭头（雪祀头顶）
func draw(e: Dictionary, cv) -> void:
	var fxm = g.mech("fx")
	if fxm != null:
		fxm.shaman_draw(e)   # 冰链（寒链 / 围笼 / 链扫 / 踏雪 / 道标 / 馈赠）全由 mech_fx 画（11-28，fm_s1）；下面是没有 fx 机制时的占位
		return
	_draw_gift(e, cv)
	var ind := Color(0.55, 0.6, 1.0)
	for l in e.get("links", []):   # 冰链（占位）：相邻落点之间画上拱的弧，链粗 6
		if float(l.until) > g.t:
			var pts: Array = l.path
			for i in range(pts.size() - 1):
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[i + 1]
				var arc := PackedVector2Array()
				for j in 9:
					var u: float = float(j) / 8.0
					arc.append(a.lerp(b, u) + Vector2(0, -sin(PI * u) * minf(90.0, a.distance_to(b) * 0.35)))
				cv.draw_polyline(arc, Color(ind.r, ind.g, ind.b, 0.85), 6.0)
	var cg = e.get("cage")
	if cg is Dictionary:
		var r: float = _cage_r(cg) if g.t >= float(cg.t0) else CAGE_R0
		for k in 6:
			var va: float = float(cg.a0) + TAU * k / 6.0
			var pa: Vector2 = (cg.c as Vector2) + Vector2.from_angle(va) * r
			var pb: Vector2 = (cg.c as Vector2) + Vector2.from_angle(va + TAU / 6.0) * r
			cv.draw_circle(pa, 24.0, Color(0.85, 0.92, 1.0, 0.85))
			var mid: float = va + PI / 6.0
			var broken := false
			for ga in cg.gaps:
				if absf(angle_difference(mid, float(ga))) < PI / 6.0:
					broken = true
			if not broken:
				cv.draw_line(pa, pb, Color(ind.r, ind.g, ind.b, 0.9), 6.0)
	for sw in e.get("sweeps", []):
		if g.t >= float(sw.t0):
			var ctr: Vector2 = (sw.p0 as Vector2) + (sw.w as Vector2) * _sweep_front(sw)
			var n: Vector2 = sw.n
			cv.draw_line(ctr - n * 700.0, ctr + n * (float(sw.gap) - SWEEP_GAP), Color(ind.r, ind.g, ind.b, 0.9), 8.0)
			cv.draw_line(ctr + n * (float(sw.gap) + SWEEP_GAP), ctr + n * 700.0, Color(ind.r, ind.g, ind.b, 0.9), 8.0)
	var pr = e.get("prints")
	if pr != null and float(pr.until) > g.t:
		for p in pr.pts:
			cv.draw_circle(p, 9.0, Color(0.85, 0.9, 1.0, 0.6))
	var bc = e.get("beacons")
	if bc != null and float(bc.until) > g.t:
		for p in bc.pts:
			cv.draw_circle(p, 12.0, Color(0.9, 0.92, 1.0, 0.85))
			cv.draw_arc(p, 16.0, 0.0, TAU, 16, Color(ind.r, ind.g, ind.b, 0.9), 2.0)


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


## 机器人主轴（12-22 docs/448 D2；docs/393 §2.3–§2.4 机器人条）：馈赠球在路上就去拦——站到球剩下这段路上离自己最近的点
## （空洞优先拦朝树那条：打分减 400）；没有球、有腐化中的族树就站进树 CHOP_R 内砍；都没有返回 INF（走通用站位）
func axis_do(e: Dictionary, p: Vector2) -> Vector2:
	var best = null
	var bs := INF
	var bq := Vector2.ZERO
	for b in e.get("balls", []):
		if b.dead:
			continue
		var path: Array = b.path
		var nxt: int = mini(int(b.seg) + 1, path.size() - 1)
		var to: Vector2 = path[nxt]
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, b.p, to)
		var s: float = q.distance_to(p) - (400.0 if b.tree != null else 0.0)
		if s < bs:
			bs = s
			best = b
			bq = q
	if best != null:
		return go_to(p, bq, 6.0)
	for t in e.get("trees", []):
		if float(t.rot) > g.t:
			return go_to(p, t.pos, CHOP_R * 0.5)
	return Vector2.INF


## 不理主轴：躲开馈赠球（离球 80 以上）、不砍树（离腐化中的树 CHOP_R + 20 以上）
func axis_ignore(e: Dictionary, p: Vector2) -> Vector2:
	for b in e.get("balls", []):
		if not b.dead and (b.p as Vector2).distance_to(p) < 80.0:
			return (p - (b.p as Vector2)).normalized()
	for t in e.get("trees", []):
		if float(t.rot) > g.t and (t.pos as Vector2).distance_to(p) < CHOP_R + 20.0:
			return (p - (t.pos as Vector2)).normalized()
	return Vector2.INF


## 机器人危险区：冰链围笼（链所在的圈，断口除外；收拢中算到 r1）、链扫前沿（断口除外）
func bot_hazard(e: Dictionary, q: Vector2, pad: float) -> bool:
	var cg = e.get("cage")
	if cg is Dictionary:
		var dv: Vector2 = q - (cg.c as Vector2)
		var r: float = _cage_r(cg) if g.t >= float(cg.t0) else CAGE_R0
		var d: float = dv.length()
		if d > CAGE_R1 - 22.0 - pad and d < r + 22.0 + pad:
			var in_gap := false
			for ga in cg.gaps:
				if absf(angle_difference(dv.angle(), float(ga))) < PI / 6.0 * 0.8:
					in_gap = true
			if not in_gap:
				return true
	for sw in e.get("sweeps", []):
		if g.t < float(sw.t0) - 0.3:
			continue
		var dv2: Vector2 = q - (sw.p0 as Vector2)
		var fr: float = _sweep_front(sw) if g.t >= float(sw.t0) else 0.0
		if absf(dv2.dot(sw.n)) < 700.0 and absf(dv2.dot(sw.n) - float(sw.gap)) > SWEEP_GAP - 20.0 and front_hit(dv2.dot(sw.w), fr, SWEEP_SPD, pad, 22.0):
			return true
	return false

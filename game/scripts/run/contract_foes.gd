extends RefCounted
## 危机合约敌招（docs/425 §14.9 N6 / N7，v0.7）：两条只在合约里开的「敌人新行为」，旋钮缺省 0 = 每帧直接返回、一次不抽随机数。
##   猎杀小队 enemy/hunt_every（秒）：v3（12-09 用户「像是送人头来的」，协调人转：改行为不改数值）——每波 enemy/hunt_n 名「猎手」
##     （水月 = 收割者、萨米 = 雪原猎犬，红色描边同精英小队，生命 × hunt_hp_mult、伤害 × hunt_dmg_mult，自身招式封住只走这里的行为），
##     分 hunt_routes 路从屏边包抄进场（出发前 hunt_warn 秒来向屏边亮箭头），先在队长周围 hunt_ring_r 的圈上各自停位，
##     合围预警 hunt_ring_warn 秒（圈 + 站位标，hud 层画）后轮流扑击：每 hunt_pounce_gap 秒一名猎手起 hunt_pounce_warn 秒的短直线预警
##     （瞄准队长，同大群领头冲撞的 telegraph dash），扑完退回圈上；整个圈跟着队长走。全灭或 hunt_life 秒后撤走（出屏即移除，不算击杀）。
##   狙击压制 enemy/snipe_every（秒，Ⅰ 20 / Ⅱ 12）：屏外狙击点朝队长拉 1 秒预警线（前 0.6 秒跟着队长转、后 0.4 秒锁定，锁定段两侧夹线收紧倒计时），
##     预警结束瞬间沿线判定（telegraph act "shot"：线宽内即中），画面是一闪而过的弹道 + 一颗中档高速弹（水月 danmaku_v2，src_type cc_sniper，
##     只作画面）+ 线末擦地火花；伤害 = 队长最大生命 × enemy/snipe_hp_frac（0.12）× enemy/bullet_dmg_mult（同原来的子弹口径）。
## 都从 1:00 起；最终 Boss 登场后猎杀小队停（大群也停），狙击照常。随机走独立流 rng（局种子派生），不碰刷怪 / 敌人流，同种子配对的其余序列不变

const Bal = preload("res://scripts/core/balance.gd")
const D = preload("res://scripts/data.gd")
const START := 60.0   # 缺省起始时刻；录像可用 --bal=enemy/cc_foe_start=<秒> 提前（_start()）
const SNIPE_COL := Color(1.0, 0.42, 0.18)
const SNIPE_RAMP := [Color8(255, 255, 255), Color8(255, 236, 214), Color8(255, 196, 150), Color8(246, 128, 64), Color8(168, 58, 24), Color8(58, 18, 8)]

var g
var rng := RandomNumberGenerator.new()
var next_hunt := -1.0
var next_snipe := -1.0
var hunts: Array = []    # 预警中的猎杀小队：{"ang", "at"}（at = 出发时刻）
var n_hunt := 0          # 本局出了几队（批跑统计）
var n_snipe := 0
var _reg := false
var _seeded := false
var _trail_t := 0.0
var squads: Array = []   # 进场中的猎手（画速度线用；到位 / 死亡后移出）
var packs: Array = []    # 场上的猎杀小队：{"m": [猎手], "t0", "ph"（0 进场 / 1 合围预警 / 2 扑击 / 3 撤走）, "ph_t", "rot", "next", "k"}
var guards := {}         # 精英护卫计数 gid → 还活着的护卫数（spawner._elite_guards 开，combat.kill 减）
var _gid := 0
var guard_t := {}       # gid → 出场时刻：护卫被清出画面（不经 kill）时计数不减，60 秒后减伤自动失效


## 精英护卫（docs/425 §14.11 S10）：精英带护卫出场时登记，返回 gid；精英身上记 cc_gid
func guard_open(el: Dictionary, n: int) -> int:
	_gid += 1
	guards[_gid] = n
	guard_t[_gid] = g.t
	el["cc_gid"] = _gid
	return _gid


func guard_down(gid: int) -> void:
	if guards.has(gid):
		guards[gid] = maxi(0, int(guards[gid]) - 1)


## 精英受到伤害的倍率：护卫还有活着的 → 1 − enemy/elite_guard_dr，否则 1
func guard_dr(e: Dictionary) -> float:
	var gid := int(e.cc_gid)
	if int(guards.get(gid, 0)) <= 0 or g.t - float(guard_t.get(gid, -999.0)) > 60.0:
		return 1.0
	return 1.0 - Bal.v("enemy/elite_guard_dr", 0.0)


func _init(game) -> void:
	g = game


func on() -> bool:
	return Bal.v("enemy/hunt_every", 0.0) > 0.0 or Bal.v("enemy/snipe_every", 0.0) > 0.0


func _start() -> float:
	return Bal.v("enemy/cc_foe_start", START)


func update(dt: float) -> void:
	if g.state != g.S.PLAY or not on():
		return
	if not _seeded:
		_seeded = true
		rng.seed = hash([g.rng.seed, "cc_foes"])   # 局种子在 game 建好之后才定，第一次用到时再派生
	_hunt_tick()
	_hunt_step(dt)
	_hunt_trail(dt)
	_snipe_tick()


# ---------------------------------------------------------------- 猎杀小队

func _hunt_tick() -> void:
	var every: float = Bal.v("enemy/hunt_every", 0.0)
	if every <= 0.0:
		return
	if next_hunt < 0.0:
		next_hunt = _start()
	var stop: bool = g.final_boss != null or g.t >= 570.0
	var warn: float = Bal.v("enemy/hunt_warn", 1.5)
	if not stop and g.t >= next_hunt - warn:
		next_hunt += every
		var a0: float = rng.randf() * TAU
		var routes: int = clampi(int(Bal.v("enemy/hunt_routes", 2.0)), 1, 4)
		var angs: Array = []
		for r in routes:
			angs.append(a0 + TAU * (float(r) + 0.5) / float(routes))   # 每路对着自己那一段站位的中间
		hunts.append({"ang": a0, "angs": angs, "at": g.t + warn})
		Sfx.play("roar", -9.0, 1.5, 0.0)
	for i in range(hunts.size() - 1, -1, -1):
		var h: Dictionary = hunts[i]
		if g.t >= float(h.at):
			hunts.remove_at(i)
			if not stop:
				_hunt_spawn(float(h.ang), h.angs)
	if stop:
		for pk in packs:
			if int(pk.ph) < 3:
				pk.ph = 3


## 猎手种类：水月收割者 / 萨米雪原猎犬（都是主题里体型偏大的近战，红色描边一眼分得出），都没有时按当前刷怪表抽
func _hunter_type() -> String:
	for tp in ["reaper", "hound"]:
		if D.ENEMIES.has(tp):
			return tp
	g.spawner._norm = true
	var t: String = g.spawner.pick_type()
	g.spawner._norm = false
	return t


func _hunt_spawn(a0: float, angs: Array) -> void:
	var n: int = maxi(1, int(Bal.v("enemy/hunt_n", 5.0)))
	n_hunt += 1
	if Cfg.dev_args().has("--balance"):
		print("CFOE hunt t=%.1f n=%d" % [g.t, n])
	var tp := _hunter_type()
	var routes: int = maxi(1, angs.size())
	var pk := {"m": [], "t0": g.t, "ph": 0, "ph_t": g.t, "rot": a0, "next": 0.0, "k": 0}
	var far: float = g.spawner._view_half_diag() + 60.0
	g.spawner._norm = true
	for k in n:
		# 站位：圈上均分；按站位角分到最近的一路（每路从自己那一侧屏边进场）
		var slot: float = TAU * float(k) / float(n)
		var ri: int = int(floor(float(k) * routes / n)) % routes
		var dir := Vector2.from_angle(float(angs[ri]))
		var p: Vector2 = g.ppos + dir * far + dir.orthogonal() * (float(k % 3) - 1.0) * 36.0
		var e: Dictionary = g.spawner.spawn_enemy(tp, p)
		e.dormant = false
		e["cc_hunt"] = true
		e["cc_slot"] = slot
		e["cc_busy"] = 0.0
		e["squad"] = true   # 头顶红 ▼ + 不进绘制缓存（同精英小队，render/world.gd；纯画面）
		e["sfx_rim"] = HUNTER_RIM   # 12-09 协调人审片：1 倍尺寸下红描边看不见 → 四向偏移约 2 像素实心信号红（world.gd sfx_rim）
		e["draw_k"] = Bal.v("enemy/hunt_draw_k", 1.15)   # 身形 ×1.15（只放大画面，判定 e.r 不变）
		e["silence_t"] = 1.0e9   # 封住自身招式（收割者收割 / 猎犬冲刺），只走猎杀小队的包抄 + 扑击
		var hm: float = Bal.v("enemy/hunt_hp_mult", 1.0)
		e.hp = float(e.hp) * hm
		e.maxhp = float(e.maxhp) * hm
		e.dmg = float(e.dmg) * Bal.v("enemy/hunt_dmg_mult", 1.0)
		e["barren"] = true   # S10（§14.11）：猎杀小队不掉经验 / 不充能 / 不触发藏品击杀
		e["_cc_prev"] = e.pos
		pk.m.append(e)
		squads.append(e)
	g.spawner._norm = false
	packs.append(pk)


const HUNTER_RIM := Color(1.5, 0.08, 0.05, 1.0)


func _slot_pos(pk: Dictionary, e: Dictionary) -> Vector2:
	return g.ppos + Vector2.from_angle(float(pk.rot) + float(e.cc_slot)) * Bal.v("enemy/hunt_ring_r", 300.0)


## 每帧：按阶段给每名猎手定目标点（enemies.gd 的 aggro：本帧朝这个点走）与速度；扑击走 telegraph 的 dash（预警线 + 冲出）
func _hunt_step(dt: float) -> void:
	if packs.is_empty():
		return
	var spd: float = Bal.v("enemy/hunt_spd", 200.0)
	var far: float = g.spawner._view_half_diag() + 120.0
	for i in range(packs.size() - 1, -1, -1):
		var pk: Dictionary = packs[i]
		var alive: Array = pk.m.filter(func(x): return not x.dead)
		pk.m = alive
		if alive.is_empty():
			packs.remove_at(i)
			continue
		var ph: int = int(pk.ph)
		if ph < 3 and g.t - float(pk.t0) >= Bal.v("enemy/hunt_life", 25.0):
			ph = 3
		pk.rot = float(pk.rot) + dt * Bal.v("enemy/hunt_ring_spin", 0.2)
		if ph == 0:
			var ready := true
			for e in alive:
				if e.pos.distance_to(_slot_pos(pk, e)) > 60.0:
					ready = false
			if ready or g.t - float(pk.t0) >= 6.0:
				ph = 1
				pk.ph_t = g.t
				Sfx.play("roar", -10.0, 1.2, 0.0)
		elif ph == 1 and g.t - float(pk.ph_t) >= Bal.v("enemy/hunt_ring_warn", 1.0):
			ph = 2
			pk.next = g.t
		if ph == 2 and g.t >= float(pk.next):
			pk.next = g.t + Bal.v("enemy/hunt_pounce_gap", 1.0)
			for j in alive.size():
				var e: Dictionary = alive[(int(pk.k) + j) % alive.size()]
				if float(e.cc_busy) <= g.t and e.stun <= 0.0:
					pk.k = (int(pk.k) + j + 1) % maxi(1, alive.size())
					_pounce(e)
					break
		pk.ph = ph
		for e in alive:
			var p: Vector2
			if ph == 3:
				var out: Vector2 = (e.pos - g.ppos).normalized()
				p = e.pos + out * 400.0
				e.spd = spd * 1.6
				if e.pos.distance_to(g.ppos) > far:
					e.dead = true   # 撤出画面：直接移除（不走击杀，不掉落、不算击杀数）
					continue
			elif float(e.cc_busy) > g.t:
				p = e.pos   # 扑击中：预警段原地（telegraph lock）、冲出段靠 kb，不再往站位拉
				if float(e.get("dash_t", 0.0)) > 0.0 and g.vfx != null:
					_pounce_dust(e)
			else:
				p = _slot_pos(pk, e)
				var d: float = e.pos.distance_to(p)
				e.spd = spd * (1.8 if ph == 0 else 1.0) * clampf(d / 40.0, 0.15, 1.0)   # 到位减速，免得在站位点来回抖
			e.aggro = p


## 扑击冲刺中脚下踢起的尘迹：硬边像素颗粒（vfx.motes，3 像素方块、不透明、带重力落地），不画半透明带（12-09 协调人审片）
func _pounce_dust(e: Dictionary) -> void:
	var t: float = float(e.get("cc_dust", 0.0))
	if g.t < t:
		return
	e["cc_dust"] = g.t + 0.035
	var back: Vector2 = -(e.get("dash_dir", Vector2.RIGHT) as Vector2)
	g.vfx.motes(e.pos + Vector2(0, 2), back, Color(0.62, 0.55, 0.47), 3, 110.0, 0.4, 260.0, 2.5, 3.0, 0.9)
	g.vfx.motes(e.pos + Vector2(0, 2), back, Color(0.38, 0.33, 0.3), 2, 70.0, 0.5, 260.0, 2.5, 3.0, 1.2)


func _pounce(e: Dictionary) -> void:
	var to: Vector2 = g.ppos - e.pos
	var warn: float = Bal.v("enemy/hunt_pounce_warn", 0.6)
	e.cc_busy = g.t + warn + 0.9
	g.tele.warn(e, "line", warn, {"ang": to.angle(), "len": clampf(to.length() + 90.0, 160.0, 560.0), "wid": 22.0, "track": warn * 0.5, "act": "dash", "fit_len": true,
		"name": "", "col": Color(1.0, 0.36, 0.16), "dmg": 0.0, "no_fx": true})   # no_fx：结算只闪轮廓，不铺整条白带（12-09 协调人审片）


## 进场中的猎手每 0.05 秒拖一段橙色速度线（g.fx tracer，0.22 秒淡出）+ 脚下尘土，到达站位（小队进入合围预警）或死亡就停。纯画面，不抽 rng
func _hunt_trail(dt: float) -> void:
	if squads.is_empty():
		return
	_trail_t -= dt
	if _trail_t > 0.0:
		return
	_trail_t = 0.05
	for i in range(squads.size() - 1, -1, -1):
		var e: Dictionary = squads[i]
		if e.dead or _pack_phase(e) != 0:
			squads.remove_at(i)
			continue
		var a: Vector2 = e._cc_prev
		e._cc_prev = e.pos
		if a.distance_squared_to(e.pos) < 4.0:
			continue
		g.fx.append({"kind": "tracer", "a": a + Vector2(0, -12), "b": e.pos + Vector2(0, -12), "life": 0.22, "max": 0.22, "col": Color(1.0, 0.5, 0.18), "wid": 5.0, "enemy": true})
		if g.vfx != null:
			g.vfx.sparks(e.pos, (a - e.pos).normalized(), Color(0.75, 0.62, 0.48), 1, 60.0)


func _pack_phase(e: Dictionary) -> int:
	for pk in packs:
		if pk.m.has(e):
			return int(pk.ph)
	return -1


## HUD（hud.gd 大群箭头之后）：预警中的每一队在来向屏边（离边 100，避开四角 HUD）亮三枚大箭头指向队长 + 沿屏边一条橙色光带，
## 越近出发闪得越快、箭头往里推；颜色取水月预警橙红（同大群来向）
func draw_hud(vs: Vector2) -> void:
	if (hunts.is_empty() and packs.is_empty()) or g.panel.visible:
		return
	_draw_ring_warn()
	var c := vs / 2.0
	var arrows: Array = []
	for h in hunts:
		for ang in h.get("angs", [h.ang]):
			arrows.append([h, ang])
	for ha in arrows:
		var h: Dictionary = ha[0]
		var lead: float = float(h.at) - g.t
		var k: float = clampf(1.0 - lead / maxf(0.01, Bal.v("enemy/hunt_warn", 1.5)), 0.0, 1.0)
		var dir := Vector2.from_angle(float(ha[1]))
		var ins := Vector2(vs.x / 2 - 100.0, vs.y / 2 - 100.0)
		var ed: Vector2 = c + dir * minf(absf(ins.x / maxf(absf(dir.x), 0.01)), absf(ins.y / maxf(absf(dir.y), 0.01)))
		var pk := 0.5 + 0.5 * sin(g.t * (12.0 if lead > 0.6 else 24.0))
		var col := Color(1.0, 0.36, 0.16)
		# 屏边光带：箭头所在那条边，长 360，从边往里渐隐
		var nrm: Vector2
		if absf(dir.x) * ins.y > absf(dir.y) * ins.x:
			nrm = Vector2(signf(dir.x), 0.0)
		else:
			nrm = Vector2(0.0, signf(dir.y))
		var along := nrm.orthogonal()
		var edge_pt: Vector2 = c + Vector2(nrm.x * vs.x / 2, nrm.y * vs.y / 2) + along * along.dot(ed - c)
		var a0: float = 0.25 + 0.35 * pk
		var q0 := edge_pt - along * 180.0
		var q1 := edge_pt + along * 180.0
		g.hud.draw_polygon(PackedVector2Array([q0, q1, q1 - nrm * 70.0, q0 - nrm * 70.0]),
			PackedColorArray([Color(col, a0), Color(col, a0), Color(col, 0.0), Color(col, 0.0)]))
		for j in 3:
			var tip: Vector2 = ed - dir * (20.0 + 34.0 * j + 18.0 * k + 6.0 * pk)
			var sd := dir.orthogonal() * 26.0
			var back := tip + dir * 26.0
			var pts := PackedVector2Array([tip, back + sd, back + dir * -4.0, back - sd])
			g.hud.draw_colored_polygon(pts, Color(0.05, 0.02, 0.02, 0.6))
			g.hud.draw_polyline(PackedVector2Array([back + sd, tip, back - sd]), Color(col.r, col.g, col.b, 1.0 - 0.22 * j), 7.0)
			g.hud.draw_polyline(PackedVector2Array([back + sd, tip, back - sd]), Color(1.0, 0.9, 0.75, (0.7 - 0.2 * j) * pk), 2.5)


## 合围预警（小队进入阶段 1 起 hunt_ring_warn 秒）：队长周围一圈橙红断续环从外往里收到站位半径，每名猎手的站位点亮一枚朝内的小三角；
## 画在 hud 层（世界坐标经 g.hud_ct() 换算），不进世界绘制缓存
func _draw_ring_warn() -> void:
	var ct: Transform2D = g.hud_ct()
	var R: float = Bal.v("enemy/hunt_ring_r", 300.0)
	var dur: float = maxf(0.05, Bal.v("enemy/hunt_ring_warn", 1.0))
	for pk in packs:
		if int(pk.ph) != 1:
			continue
		var k: float = clampf((g.t - float(pk.ph_t)) / dur, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(g.t * 22.0)
		var col := Color(1.0, 0.36, 0.16, 0.55 + 0.35 * pulse)
		var rr: float = R * (1.35 - 0.35 * k)
		var cen: Vector2 = ct * g.ppos
		var sx: float = ct.x.length()
		var segs := 28
		for i in segs:
			var a0: float = float(pk.rot) + TAU * float(i) / segs
			var a1: float = a0 + TAU / segs * 0.6
			g.hud.draw_arc(cen, rr * sx, a0, a1, 4, col, 4.0, true)
		for e in pk.m:
			var sp: Vector2 = ct * _slot_pos(pk, e)
			var inn: Vector2 = (cen - sp).normalized()
			var tip: Vector2 = sp + inn * 14.0
			var sd: Vector2 = inn.orthogonal() * 9.0
			g.hud.draw_colored_polygon(PackedVector2Array([tip, sp - inn * 6.0 + sd, sp - inn * 6.0 - sd]), Color(1.0, 0.55, 0.3, 0.9))


# ---------------------------------------------------------------- 狙击压制

func _snipe_tick() -> void:
	var every: float = Bal.v("enemy/snipe_every", 0.0)
	if every <= 0.0:
		return
	if next_snipe < 0.0:
		next_snipe = _start()
	if g.t < next_snipe:
		return
	next_snipe += every
	if not _reg and g.world != null and g.world.bbv2 != null:
		_reg = true
		g.world.bbv2.register("cc_sniper", SNIPE_RAMP, ["orb", "orb"], ["glint", 0.1, 0.15, 0.35])
	var dir := Vector2.from_angle(rng.randf() * TAU)
	var dist: float = g.spawner._view_half_diag() + 40.0
	var p: Vector2 = g.ppos + dir * dist
	var dmg: float = float(g.max_hp) * Bal.v("enemy/snipe_hp_frac", 0.12) * Bal.v("enemy/bullet_dmg_mult", 0.75)   # 原来走子弹（× bullet_dmg_mult），改线判定后同口径
	# 代理施法者（同源石残留爆裂）：不进 g.enemies，只给预警系统一个出手位置与伤害
	var src := {"type": "cc_sniper", "boss": false, "elite": false, "dead": false, "pos": p, "r": 10.0, "dmg": dmg, "fx": 1.0}
	n_snipe += 1
	g.tele.warn(src, "line", 1.0, {"pos": p, "ang": (g.ppos - p).angle(), "len": dist + 420.0, "wid": 10.0, "track": 1.0 - Bal.v("enemy/snipe_lock", 0.4), "lock": false,
		"act": "shot", "dmg": dmg, "col": SNIPE_COL, "no_afx": true, "skin": "cc_sniper", "cb": _snipe_fire})
	Sfx.play("skill", -14.0, 1.8, 0.0)


## 结算回调（在 telegraph act "shot" 的判定之前）：伤害由预警线判定（线宽内即中，同 Boss 射线），这里只出画面——
## 从屏边沿线射出一颗中档高速弹（ghost：不判定，只画；spd_k 1 不吃 Boss 弹限速），线末端擦地火花；act shot 自带 0.35 秒弹道闪光
func _snipe_fire(w: Dictionary) -> void:
	var dv := Vector2.from_angle(float(w.ang))
	# 弹从线上离队长最近点往回 640 处（约屏边）出现，不从屏外狙击点慢慢飞进来：结算这一帧就在画面里
	var o: Vector2 = w.pos
	var near: float = clampf((g.ppos - o).dot(dv), 0.0, float(w.len))
	var s0: float = maxf(0.0, near - 640.0)
	var a: Vector2 = o + dv * s0
	var spd: float = Bal.v("enemy/snipe_spd", 3200.0)
	g.ebullets.append({"pos": a, "vel": dv * spd, "dmg": 0.0, "slow": false, "r": 8.0, "ghost": true, "spd_k": 1.0,
		"life": (float(w.len) - s0) / spd, "corrode": 0.0, "nerve": 0.0, "true": false, "kind": "orb", "home": false, "boss": true, "src_type": "cc_sniper",
		"no_rock": true, "no_extend": true, "atk": "物理"})
	var tail: Vector2 = (w.pos as Vector2) + dv * float(w.len)
	if g.vfx != null:
		g.vfx.sparks(tail, -dv, Color(2.0, 1.2, 0.6), 10, 260.0)
	Sfx.play("shot", -8.0, 0.7, 0.0)
	if Cfg.dev_args().has("--balance"):
		print("CFOE snipe t=%.1f hp=%.0f/%.0f" % [g.t, g.hp, g.max_hp])

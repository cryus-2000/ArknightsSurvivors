extends RefCounted
## 危机合约敌招（docs/425 §14.9 N6 / N7，v0.7）：两条只在合约里开的「敌人新行为」，旋钮缺省 0 = 每帧直接返回、一次不抽随机数。
##   猎杀小队 enemy/hunt_every（秒，Ⅰ 60 / Ⅱ 40）：每隔这么久从屏外一个方向冲来一队快速突击兵（enemy/hunt_n 只，缺省 6），
##     出发前 enemy/hunt_warn 秒（1.5）在来向屏边亮一组大箭头 + 屏边橙色光带（hud.gd 调 draw_hud）；同一种怪排成一横队，
##     冲锋段 × enemy/hunt_rush（2.8）走大群的 rush（进到队长 horde_rush_r 内回正常速度），冲锋中拖橙色速度线 + 尘土（12-08 协调人审片 v2）。
##   狙击压制 enemy/snipe_every（秒，Ⅰ 20 / Ⅱ 12）：屏外狙击点朝队长拉 1 秒预警线（前 0.6 秒跟着队长转、后 0.4 秒锁定，锁定段两侧夹线收紧倒计时），
##     预警结束瞬间沿线判定（telegraph act "shot"：线宽内即中），画面是一闪而过的弹道 + 一颗中档高速弹（水月 danmaku_v2，src_type cc_sniper，
##     只作画面）+ 线末擦地火花；伤害 = 队长最大生命 × enemy/snipe_hp_frac（0.12）× enemy/bullet_dmg_mult（同原来的子弹口径）。
## 都从 1:00 起；最终 Boss 登场后猎杀小队停（大群也停），狙击照常。随机走独立流 rng（局种子派生），不碰刷怪 / 敌人流，同种子配对的其余序列不变

const Bal = preload("res://scripts/core/balance.gd")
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
var squads: Array = []   # 冲锋中的猎杀小队成员（画速度线用；进圈 / 死亡后移出）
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
		hunts.append({"ang": rng.randf() * TAU, "at": g.t + warn})
		Sfx.play("roar", -9.0, 1.5, 0.0)
	for i in range(hunts.size() - 1, -1, -1):
		var h: Dictionary = hunts[i]
		if g.t >= float(h.at):
			hunts.remove_at(i)
			if not stop:
				_hunt_spawn(float(h.ang))


func _hunt_spawn(ang: float) -> void:
	var n: int = maxi(1, int(Bal.v("enemy/hunt_n", 6.0)))
	var dir := Vector2.from_angle(ang)
	var base: Vector2 = g.ppos + dir * (g.spawner._view_half_diag() + 60.0)
	var side := dir.orthogonal()
	n_hunt += 1
	if Cfg.dev_args().has("--balance"):
		print("CFOE hunt t=%.1f n=%d" % [g.t, n])
	g.spawner._norm = true
	var tp: String = g.spawner.pick_type()   # 一队同一种怪：读得出是「一支小队」
	for k in n:
		var off: float = (float(k) - (n - 1) * 0.5) * 30.0
		var p: Vector2 = base + side * off + dir * float(k % 2) * 18.0
		var e: Dictionary = g.spawner.spawn_enemy(tp, p)
		e.dormant = false
		e["rush"] = Bal.v("enemy/hunt_rush", 2.8)   # 冲锋段倍速（run/enemies.gd 合围冲锋同一套）
		e["cc_hunt"] = true
		# v0.9（§14.13）：更硬、更快——生命 × enemy/hunt_hp_mult、移速 × enemy/hunt_spd_mult（冲锋段与贴身后都算），画面不变
		var hm: float = Bal.v("enemy/hunt_hp_mult", 1.0)
		e.hp = float(e.hp) * hm
		e.maxhp = float(e.maxhp) * hm
		e.spd = float(e.spd) * Bal.v("enemy/hunt_spd_mult", 1.0)
		e["barren"] = true   # S10（§14.11）：猎杀小队不掉经验 / 不充能 / 不触发藏品击杀
		e["_cc_prev"] = e.pos
		squads.append(e)
	g.spawner._norm = false


## 冲锋中的成员每 0.05 秒拖一段橙色速度线（g.fx tracer，0.22 秒淡出）+ 脚下尘土，进到队长 horde_rush_r 内（rush 归零）或死亡就停。纯画面，不抽 rng
func _hunt_trail(dt: float) -> void:
	if squads.is_empty():
		return
	_trail_t -= dt
	if _trail_t > 0.0:
		return
	_trail_t = 0.05
	for i in range(squads.size() - 1, -1, -1):
		var e: Dictionary = squads[i]
		if e.dead or float(e.get("rush", 0.0)) <= 0.0:
			squads.remove_at(i)
			continue
		var a: Vector2 = e._cc_prev
		e._cc_prev = e.pos
		if a.distance_squared_to(e.pos) < 4.0:
			continue
		g.fx.append({"kind": "tracer", "a": a + Vector2(0, -12), "b": e.pos + Vector2(0, -12), "life": 0.22, "max": 0.22, "col": Color(1.0, 0.5, 0.18), "wid": 5.0, "enemy": true})
		if g.vfx != null:
			g.vfx.sparks(e.pos, (a - e.pos).normalized(), Color(0.75, 0.62, 0.48), 1, 60.0)


## HUD（hud.gd 大群箭头之后）：预警中的每一队在来向屏边（离边 100，避开四角 HUD）亮三枚大箭头指向队长 + 沿屏边一条橙色光带，
## 越近出发闪得越快、箭头往里推；颜色取水月预警橙红（同大群来向）
func draw_hud(vs: Vector2) -> void:
	if hunts.is_empty() or g.panel.visible:
		return
	var c := vs / 2.0
	for h in hunts:
		var lead: float = float(h.at) - g.t
		var k: float = clampf(1.0 - lead / maxf(0.01, Bal.v("enemy/hunt_warn", 1.5)), 0.0, 1.0)
		var dir := Vector2.from_angle(float(h.ang))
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

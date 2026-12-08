extends RefCounted
## 危机合约敌招（docs/425 §14.9 N6 / N7，v0.7）：两条只在合约里开的「敌人新行为」，旋钮缺省 0 = 每帧直接返回、一次不抽随机数。
##   猎杀小队 enemy/hunt_every（秒，Ⅰ 60 / Ⅱ 40）：每隔这么久从屏外一个方向冲来一队快速突击兵（enemy/hunt_n 只，缺省 6），
##     出发前 enemy/hunt_warn 秒（1.5）在来向屏边亮一组箭头（hud.gd 调 draw_hud）；冲锋段走大群的 rush（进到队长 horde_rush_r 内回正常速度）。
##   狙击压制 enemy/snipe_every（秒，Ⅰ 20 / Ⅱ 12）：屏外狙击点朝队长拉 1 秒预警线（前 0.6 秒跟着队长转、后 0.4 秒锁定），
##     结算时沿线打一发中档弹（水月 danmaku_v2，src_type cc_sniper），伤害 = 队长最大生命 × enemy/snipe_hp_frac（0.12）。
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


func _init(game) -> void:
	g = game


func on() -> bool:
	return Bal.v("enemy/hunt_every", 0.0) > 0.0 or Bal.v("enemy/snipe_every", 0.0) > 0.0


func _start() -> float:
	return Bal.v("enemy/cc_foe_start", START)


func update(_dt: float) -> void:
	if g.state != g.S.PLAY or not on():
		return
	if not _seeded:
		_seeded = true
		rng.seed = hash([g.rng.seed, "cc_foes"])   # 局种子在 game 建好之后才定，第一次用到时再派生
	_hunt_tick()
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
	for k in n:
		var off: float = (float(k) - (n - 1) * 0.5) * 26.0
		var p: Vector2 = base + side * off + dir * float(k % 2) * 22.0
		var e: Dictionary = g.spawner.spawn_enemy(g.spawner.pick_type(), p)
		e.dormant = false
		e["rush"] = Bal.v("enemy/hunt_rush", 2.2)   # 冲锋段倍速（run/enemies.gd 合围冲锋同一套）
		e["cc_hunt"] = true
	g.spawner._norm = false


## HUD（hud.gd 大群箭头之后）：预警中的每一队在来向屏边亮三枚向内的箭头，越近出发闪得越快
func draw_hud(vs: Vector2) -> void:
	if hunts.is_empty() or g.panel.visible:
		return
	var c := vs / 2.0
	for h in hunts:
		var lead: float = float(h.at) - g.t
		var dir := Vector2.from_angle(float(h.ang))
		var ed: Vector2 = c + dir * minf(absf((vs.x / 2 - 40) / maxf(absf(dir.x), 0.01)), absf((vs.y / 2 - 40) / maxf(absf(dir.y), 0.01)))
		var pk := 0.5 + 0.5 * sin(g.t * (10.0 if lead > 0.7 else 20.0))
		for j in 3:
			var tip: Vector2 = ed - dir * (12.0 + 16.0 * j + 6.0 * pk)
			var sd := dir.orthogonal() * 14.0
			g.hud.draw_colored_polygon(PackedVector2Array([tip, tip + dir * 14.0 + sd, tip + dir * 14.0 - sd]), Color(1.0, 0.62, 0.2, 0.9 - 0.2 * j))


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
		g.world.bbv2.register("cc_sniper", SNIPE_RAMP, ["diamond", "diamond"], ["glint", 0.1, 0.15, 0.35])
	var dir := Vector2.from_angle(rng.randf() * TAU)
	var dist: float = g.spawner._view_half_diag() + 40.0
	var p: Vector2 = g.ppos + dir * dist
	var dmg: float = float(g.max_hp) * Bal.v("enemy/snipe_hp_frac", 0.12)
	# 代理施法者（同源石残留爆裂）：不进 g.enemies，只给预警系统一个出手位置与伤害
	var src := {"type": "cc_sniper", "boss": false, "elite": false, "dead": false, "pos": p, "r": 10.0, "dmg": dmg, "fx": 1.0}
	n_snipe += 1
	g.tele.warn(src, "line", 1.0, {"pos": p, "ang": (g.ppos - p).angle(), "len": dist + 420.0, "wid": 10.0, "track": 0.6, "lock": false,
		"act": "cc_snipe", "dmg": dmg, "col": SNIPE_COL, "no_afx": true, "cb": _snipe_fire})
	Sfx.play("skill", -14.0, 1.8, 0.0)


func _snipe_fire(w: Dictionary) -> void:
	var dmg: float = float(w.dmg)
	w.dmg = 0.0   # 伤害只走子弹：预警线结算本身不伤人（也不让 squad.warn_hit 按线判定队友）
	g.ebullets.append({"pos": w.pos, "vel": Vector2.from_angle(float(w.ang)) * Bal.v("enemy/snipe_spd", 560.0), "dmg": dmg, "slow": false, "r": 9.0,
		"life": 3.0, "corrode": 0.0, "nerve": 0.0, "true": false, "kind": "orb", "home": false, "boss": true, "src_type": "cc_sniper",
		"no_rock": true, "atk": "物理"})
	Sfx.play("shot", -10.0, 0.8, 0.0)
	if Cfg.dev_args().has("--balance"):
		print("CFOE snipe t=%.1f hp=%.0f/%.0f" % [g.t, g.hp, g.max_hp])

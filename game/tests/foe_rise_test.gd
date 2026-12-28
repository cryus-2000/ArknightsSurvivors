extends Node
## 场上的东西不凭空出现、不凭空没掉（render/foe_rise.gd，用户 12-25）：刷在镜头里的要冒出来，收走的要沉下去，打死的、镜头外的、自己有出场画面的不动。
const D = preload("res://scripts/data.gd")
var g
var bad := 0


func _ck(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FOE_RISE_TEST 不对：", what)


func _wells(body := false) -> int:
	return g.fx.filter(func(f): return f.kind == "foe_well" and (not body or f.has("body"))).size()


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 3:
		await get_tree().process_frame
	g.process_mode = Node.PROCESS_MODE_DISABLED
	g.enemies.clear()
	g.fx.clear()
	var near: Vector2 = g.world.view_rect(0.0).get_center() + Vector2(120, 40)
	var a: Dictionary = g.spawner.spawn_enemy("bone" if D.ENEMIES.has("bone") else "husk", near)
	_ck(float(a.get("sfx_sink", 0.0)) < 0.0 and _wells() == 1, "镜头里刷的要从水里冒出来")
	_ck(not g.world._dc_ok(a), "正冒出来的不能走画法缓存")
	var b: Dictionary = g.spawner.spawn_enemy(a.type, near + Vector2(5000, 0))
	_ck(not b.has("sfx_sink") and _wells() == 1, "镜头外的不用")
	g.t += 1.0
	g.world._draw_enemy_full(a)
	_ck(not a.has("sfx_sink"), "冒完要把标记去掉，回到画法缓存")
	# 半截在水里的画完，水面高度不能带给下一只（12-28：旁边挨打压扁的普通怪被裁掉下半身，看着突然沉下去又出现）
	var half: Dictionary = g.spawner.spawn_enemy(a.type, near + Vector2(60, 0))
	half["sfx_sink"] = 0.9
	half["rise_cut"] = true
	g.world._draw_enemy_full(half)
	_ck(g.world._sunk > 0.0, "半截在水里的要裁")
	a["squash"] = 0.14
	g.world.draw_enemy(a)
	_ck(g.world._sunk == 0.0, "下一只普通怪不能跟着被裁（_sunk=%.2f）" % g.world._sunk)
	half.dead = true
	g.enemies.erase(half)
	a.erase("squash")
	g.fx.clear()
	a.dead = true
	g.enemies = g.enemies_sys.sweep_dead(g.enemies)
	_ck(_wells(true) == 1, "不是打死的要沉下去")
	g.fx.clear()
	var c: Dictionary = g.spawner.spawn_enemy(a.type, near)
	g.fx.clear()
	g.combat.kill(c)
	g.fx = g.fx.filter(func(f): return f.kind == "foe_well")
	g.enemies = g.enemies_sys.sweep_dead(g.enemies)
	_ck(_wells(true) == 0, "打死的走自己的倒下画面")
	g.fx.clear()
	var p: Dictionary = g.spawner.spawn_enemy(a.type, near)   # 换位：到点前沉下去，没换成也要自己冒回来
	p.erase("sfx_sink")
	p.erase("rise_cut")
	p["dive_at"] = g.t + 0.1
	g.world._draw_enemy_full(p)
	_ck(float(p.get("sfx_sink", 0.0)) > 0.0, "换位前要先沉下去")
	g.t += 0.3
	g.world._draw_enemy_full(p)
	_ck(float(p.get("sfx_sink", 1.0)) < 0.0 and not p.has("dive_at"), "换位没换成也要冒回来")
	g.fx.clear()
	for i in 40:
		var m: Dictionary = g.spawner.spawn_enemy(a.type, near + Vector2(i * 3, 0))
		m.dead = true
	g.enemies = g.enemies_sys.sweep_dead(g.enemies)
	_ck(_wells(true) <= g.world.FoeRise.GHOSTS, "一次清一大片时影子要封顶，现在 %d" % _wells(true))
	print("FOE_RISE_TEST %s" % ("通过" if bad == 0 else "失败 %d 项" % bad))
	get_tree().quit(1 if bad else 0)

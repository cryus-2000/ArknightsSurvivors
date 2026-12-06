extends Node
## 静默录帧夹具（docs/425 §12.32）：图鉴敌人演示（真实 AI、不死演示靶）里录进阶杂兵的出手特效样张。
## 用法：经 tools/godot_runner.py 启动本场景，-- --theme=<主题> --enemy=<id> --advfx=<0/1/2> --frames=<N> --capture=<绝对目录>
##   [--orbit=<像素/秒>] 演示靶绕原点慢慢走（滑动者冲空才会二段冲）；[--frozen_from=<帧>] 从该帧起把队长置为冻结（演示凿冰人打冻结目标，场景条件）
##   [--cold_demo] 凿冰人连中冻住（12-06 协调人：要录出被打到冻住的过程）：再放一只同种敌人从另一侧夹击，逐帧推进萨米寒冷量表（mech_cold.on_player_tick），
##     并把圈内寒冷回落（decay_in 50/秒）关掉——正式局里单只凿冰人 1.8 秒一击 +20 冻不住人（回落更快、冷却 1.8 长过冻结 1.75），冻住要靠圈外或多只围攻，这是场景条件
##   [--crowd_from=<帧>] 从该帧起再放两只同种敌人从上 / 下方围上来（12-06 用户：多只别挤成一团，演示出手位错开）
## 每个 1/30 秒步长存一帧 PNG（30 fps 原速）
var vp: SubViewport
var g: Node
func _ready() -> void:
	var Bal = preload("res://scripts/core/balance.gd")
	var eid := "slider_adv"
	var dir := "res://../build/adv_fx_capture"
	var frames := 300
	var orbit := 0.0
	var frozen_from := -1
	var advfx := 1
	var cold_demo := false
	var crowd_from := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--enemy="): eid = a.substr(8)
		elif a.begins_with("--capture="): dir = a.substr(10)
		elif a.begins_with("--frames="): frames = int(a.substr(9))
		elif a.begins_with("--orbit="): orbit = float(a.substr(8))
		elif a.begins_with("--frozen_from="): frozen_from = int(a.substr(14))
		elif a.begins_with("--advfx="): advfx = int(a.substr(8))
		elif a == "--cold_demo": cold_demo = true
		elif a.begins_with("--crowd_from="): crowd_from = int(a.substr(13))
	Bal.v("enemy/adv_fx", 1.0)
	Bal._data["enemy"]["adv_fx"] = advfx
	vp = SubViewport.new()
	vp.size = Vector2i(960, 540)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	g = load("res://game.tscn").instantiate()
	g.demo_op = "mizuki"
	g.demo_enemy = eid
	vp.add_child(g)
	for i in 8:
		await get_tree().process_frame
	g.set_process(false)
	g.t = 100.0
	g.enemy_demo.reset()
	var e: Dictionary = g.enemy_demo.subject
	e.hp = 99999.0
	e.maxhp = 99999.0
	var c0: Vector2 = g.ppos
	var cm = g.mech("cold") if cold_demo else null
	if cm != null:
		cm.C["decay_in"] = {"per_sec": 0.0}
		g.zone_frozen = true   # 不跑缩圈日程（队长一直在「圈内」）
	var e2_from: Vector2 = g.ppos + (g.ppos - e.pos)
	DirAccess.make_dir_recursive_absolute(dir)
	var ang := 0.0
	for frame in frames:
		g.t += 1.0 / 30.0
		if orbit > 0.0:
			# 靶子以 c0 为圆心、半径 70 慢慢绕（只动演示靶位置，敌人 AI 照常追）
			ang += orbit / 70.0 / 30.0
			g.ppos = c0 + Vector2(cos(ang) - 1.0, sin(ang)) * 70.0
			g.ch.pos = g.ppos
		if frozen_from >= 0 and frame >= frozen_from:
			g.frozen_t = 1.0
		if cm != null and frame == 27:
			# 第二只晚 0.9 秒、从另一侧同距离生出：两只出手错开半个冷却（同时出手第二下会撞上队长受击无敌）
			var e2: Dictionary = g.spawner.spawn_enemy(eid, e2_from)
			e2.hp = 99999.0
			e2.maxhp = 99999.0
		if crowd_from >= 0 and (frame == crowd_from or frame == crowd_from + 12):
			var ec: Dictionary = g.spawner.spawn_enemy(eid, g.ppos + (Vector2(30.0, -190.0) if frame == crowd_from else Vector2(-40.0, 190.0)))
			ec.hp = 99999.0
			ec.maxhp = 99999.0
		g.enemy_demo.step(1.0 / 30.0)
		if cm != null:
			cm.on_player_tick(1.0 / 30.0)
		if e.dead or not g.enemies.has(e):
			e = g.enemy_demo.subject
			e.hp = 99999.0
			e.maxhp = 99999.0
		if frame % 15 == 0 and OS.has_environment("ADVFX_DEBUG"):
			print("ADVPOS f=%d e=%s p=%s chop=%.2f dash=%.2f/%.2f decal=%d" % [frame, str(e.pos.round()), str(g.ppos.round()), float(e.get("chop_t", -1.0)), float(e.get("dash_w", 0.0)), float(e.get("dash_t", 0.0)), g.fx.filter(func(x): return x.kind == "decal").size()] + (" cold=%.0f frz=%.2f all=%s" % [cm.cold, g.frozen_t, str(g.enemies.map(func(x): return [x.type, x.pos.round(), snappedf(float(x.get("chop_t", -1.0)), 0.01)]))] if cm != null else ""))
		g.queue_redraw()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/f%04d.png" % [dir, frame])
	print("ADVFX CAPTURE frames=%d enemy=%s advfx=%d" % [frames, eid, advfx])
	get_tree().quit(0)

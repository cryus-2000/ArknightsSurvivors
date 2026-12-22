extends Node
## 触屏指挥「点选 → 预选 → 再点确认」回归（docs/315，11-07 用户「手机端指挥圆盘一点不明确」）。
## 全程走 Input.parse_input_event 的真实触点（Godot 缺省 emulate_mouse_from_touch，会跟着补一个模拟鼠标键，正是旧流程「点完就下令」的来源）：
##   点「指挥」键 → 点圆盘「集火」→ 手指抬起后不能下令 → 点精英 B = 预选 → 点精英 A = 换预选 → 再点 A = 下令（order_target = A）；
##   「部署」：点地面 = 预选 → 点别处 = 换落点 → 再点落点 = 下令（order_pos ≈ 落点）；
##   取消：信息板「取消」键、集火时点空白；圈外的地面点了不预选。手机比例（1560×720）一遍；
##   末尾 boss_mark()：中期 Boss 锁定框的「BOSS」小标不盖顶部血条（docs/451 §3.2）
const UI = preload("res://scripts/ui.gd")
var failures := 0
var game: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("TOUCH COMMAND: " + what)


func _ready() -> void:
	call_deferred("run")


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func hold_play(n: int) -> void:
	for i in n:
		game.state = game.S.PLAY
		game.pending_levelups = 0
		game.pending_chests = 0
		game.invuln = 1.0
		await get_tree().process_frame


## 一次点按（按下 + 抬起），p = UI 坐标
func tap(p: Vector2, idx := 0) -> void:
	# 事件坐标是窗口坐标：视口有拉伸时（无头 1560×720 窗口 → 视口按比例缩放）要乘回窗口 / 视口比
	var sp: Vector2 = p * Cfg.ui_k * Vector2(get_tree().root.size) / get_viewport().get_visible_rect().size
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = idx
		e.position = sp
		e.pressed = pressed
		Input.parse_input_event(e)
		await hold_play(2)


func cmd_btn() -> Vector2:
	for b in game.touch.btn_rects:
		if str(b[1]) == "cmd":
			return (b[0] as Rect2).get_center()
	return Vector2.INF


func wheel_item(id: String) -> Vector2:
	var W = game.wheel
	var i: int = W.item_index(id)
	return W.center + Vector2.from_angle(deg_to_rad(float(W.ANG[i]))) * (W.R_IN + W.R_OUT) * 0.5 * W._k()


func target_pt(e: Dictionary) -> Vector2:
	return game.hud_ct() * e.pos + Vector2(0, -float(e.r) * 0.5)


func begin(id: String) -> void:
	game.squad.stamina = 1.0
	var cb: Vector2 = cmd_btn()
	check(cb != Vector2.INF, "找不到「指挥」键")
	await tap(cb, 3)
	check(game.wheel.is_open, id + "：点「指挥」键应打开圆盘")
	await tap(wheel_item(id), 4)
	check(game.pick.active and game.pick.tap, id + "：选完指令应进入点选（active=%s tap=%s）" % [game.pick.active, game.pick.tap])
	check(not game.pick.pre_set, id + "：手指抬起 / 模拟鼠标键不能直接预选或下令")


## 中期 Boss 站在屏幕的 at 处（UI 坐标，锁定框的中心）画两帧；返回 [画的时候小标在不在框下面, 小标占的矩形]
func mark_at(b: Dictionary, at: Vector2) -> Array:
	var up := Vector2(0, -float(b.r) * game.world.mid_boss_k(b) * 0.6)   # 框的中心比脚底高这么多（command_pick._draw_boss_marks）
	for i in 2:
		b.pos = game.hud_ct().affine_inverse() * at - up
		game.hud.queue_redraw()
		await get_tree().process_frame
	var w: float = 5.0 + UI.cwidth(game.font, "BOSS", 11)   # 手机上字放大，比底色块（38）宽
	var low: Dictionary = game.pick._low.duplicate()   # 只认绘制时留下的状态：下面这次调用不留痕迹
	var m := Rect2(game.pick._mark_at(b, game.hud_ct() * (b.pos + up), mark_r(b), w), Vector2(w, 14))
	game.pick._low = low
	return [low.has(b.id), m]


func mark_r(b: Dictionary) -> float:
	return (float(b.r) * game.world.mid_boss_k(b) * 1.1 + 8.0) * game.hud_ct().get_scale().x


## Boss 沿 x 这条竖线依次站到 ys 各高度；每一步小标都不压血条、离框不远。返回小标上下换位时的高度
func mark_walk(b: Dictionary, x: float, ys: Array, bar: Rect2) -> Array:
	var out: Array = []
	var was: bool = game.pick._low.has(b.id)
	for y in ys:
		var q: Array = await mark_at(b, Vector2(x, y))
		check(not q[1].intersects(bar), "小标：框在 (%d, %d) 时盖住了血条 %s，小标 %s" % [x, y, bar, q[1]])
		if q[0]:
			var gap: float = q[1].position.y - (float(y) + mark_r(b))
			check(gap >= 0.0 and gap <= bar.size.y + 16.0, "小标：框在 (%d, %d) 时小标离框 %d 像素" % [x, y, gap])
		if q[0] != was:
			out.append(y)
		was = q[0]
	return out


## 顶部血条占的地方：名字行到条的下沿，共 rows 行（hud_bars.BB_Y、hud_bossbar.ROW_H）
func mark_bar(rows: int) -> Rect2:
	var bars = game.hud_view.bars
	var w: float = minf(bars.BB_W_MAX, game.hud.size.x * 0.5)
	return Rect2((game.hud.size.x - w) * 0.5, bars.BB_Y - 2.0, w, 40.0 * rows - 8.0)


## Boss 在 xs 各条竖线上从上到下、从下到上各走一遍，再在小标换位的高度附近来回抖 12 像素
func mark_cross(b: Dictionary, xs: Array, bar: Rect2) -> void:
	var down := range(20, 260, 8)
	var back := down.duplicate()
	back.reverse()
	for x in xs:
		for ys in [down, back]:
			var sw: Array = await mark_walk(b, x, ys, bar)
			check(sw.size() == 2 and not game.pick._low.has(b.id), "小标：从头到尾走过血条应放下、放回各一次，实际在 %s 换位" % [sw])
			for y in sw:
				await mark_at(b, Vector2(x, bar.end.y + mark_r(b)))
				var at: float = float(y) + (4.0 if ys == back else -4.0)
				var n: int = (await mark_walk(b, x, [at - 6.0, at + 6.0, at - 6.0, at + 6.0, at - 6.0, at + 6.0], bar)).size()
				check(n <= 1, "小标：框在 %d 高处抖动时上下换了 %d 次" % [at, n])
			await mark_at(b, Vector2(x, ys[-1]))


## 「BOSS」小标：Boss 在画面中间时在框的左上角外；走到上沿、会压到血条时放到框下面，框离开血条再放回去
func boss_mark() -> void:
	game.set_process(false)   # 停住模拟，Boss 站着不动
	game.state = game.S.PLAY
	var b: Dictionary = game.spawner.spawn_enemy("carmen", game.ppos)
	game.bosses.append(b)
	check(game.world.is_mid_boss(b), "小标：测试用的 Boss 应是中期 Boss")
	var bars = game.hud_view.bars
	var vs: Vector2 = game.hud.size
	var r: float = mark_r(b)
	var mid := vs * 0.5
	var q: Array = await mark_at(b, mid)
	check(bars.boss_bottom > bars.BB_Y, "小标：Boss 在场时应有血条")
	check(not q[0] and q[1].end.y <= mid.y - r, "小标：Boss 在画面中间时应在框的上方")
	var bar: Rect2 = mark_bar(1)
	await mark_cross(b, [bar.position.x + r, mid.x, bar.end.x + r - 10.0], bar)
	var b2: Dictionary = game.spawner.spawn_enemy("carmen", game.ppos + Vector2(4000, 0))   # 两只 Boss 在场：血条两行
	game.bosses.append(b2)
	await mark_at(b, mid)
	check(bars.boss_bottom > mark_bar(2).end.y, "小标：两只 Boss 在场时血条应有两行")
	await mark_cross(b, [mid.x], mark_bar(2))
	game.bosses.erase(b2)
	q = await mark_at(b, Vector2(bar.position.x - 60.0, bar.end.y))
	check(not q[0], "小标：在血条左边、没碰到时应留在上面")
	# 集火锁定的「LOCK // BOSS」、触屏选目标时的「BOSS」画在同一个地方，一样要让
	game.squad.order_kind = "focus"
	game.squad.order_target = b
	for what in ["集火锁定", "触屏选目标"]:
		if what == "触屏选目标":
			game.pick.active = true
			game.pick.tap = true
			game.pick.mode = "focus"
			game.pick.pre_set = false
		q = await mark_at(b, mid)
		check(not q[0], "小标（%s）：Boss 在画面中间时应在框的上方" % what)
		q = await mark_at(b, Vector2(mid.x, bar.end.y + r))
		check(q[0], "小标（%s）：Boss 在血条底下时应放到框下面" % what)


func run() -> void:
	check(Cfg.touch_device(), "--touch 应开启触屏")
	get_tree().root.size = Vector2i(1560, 720)
	await frames(2)
	game = load("res://game.tscn").instantiate()
	add_child(game)
	await frames(6)
	await hold_play(4)
	check(game.touch.active, "触屏应开启")
	check(game.pick.proto_on(), "command/target_proto 应开")
	var A: Dictionary = game.spawner.spawn_enemy("knight", game.ppos + Vector2(260, -60))
	var B: Dictionary = game.spawner.spawn_enemy("mimic", game.ppos + Vector2(-300, 60))
	A.age = 5.0
	B.age = 5.0
	await hold_play(4)
	# ---- 集火
	await begin("focus")
	await tap(target_pt(B))
	check(game.pick.active and game.pick.pre_set and is_same(game.pick.pre_target, B), "集火：点 B 应预选 B")
	check(game.squad.order_kind != "focus", "集火：预选时还不能下令")
	await tap(target_pt(A))
	check(game.pick.active and is_same(game.pick.pre_target, A), "集火：点 A 应换成预选 A")
	await tap(target_pt(A))
	check(not game.pick.active, "集火：再点 A 应结束选点")
	check(game.squad.order_kind == "focus" and is_same(game.squad.order_target, A), "集火：应对 A 下令（kind=%s）" % game.squad.order_kind)
	# ---- 集火：点空白 = 取消
	if game.squad.has_method("clear_order"):
		game.squad.clear_order()
	await begin("focus")
	var vs: Vector2 = game.hud.size
	await tap(Vector2(vs.x * 0.62, vs.y * 0.12))
	check(not game.pick.active, "集火：点空白应取消")
	# ---- 部署
	await hold_play(30)
	await begin("point")
	var ct: Transform2D = game.hud_ct()
	var p1: Vector2 = ct * (game.ppos + Vector2(200, -80))
	var p2: Vector2 = ct * (game.ppos + Vector2(-220, 90))
	await tap(p1)
	check(game.pick.active and game.pick.pre_set, "部署：点地面应预选落点")
	check(game.squad.order_kind != "point", "部署：预选时还不能下令")
	await tap(p2)
	var w2: Vector2 = game.hud_ct().affine_inverse() * p2
	check(game.pick.active and game.pick.pre_pt.distance_to(w2) < 4.0, "部署：点别处应换落点")
	await tap(game.hud_ct() * game.pick.pre_pt)
	check(not game.pick.active, "部署：再点落点应结束选点")
	check(game.squad.order_kind == "point" and game.squad.order_pos.distance_to(w2) < 40.0, "部署：应在第二个落点下令（kind=%s pos=%s）" % [game.squad.order_kind, game.squad.order_pos])
	# ---- 部署：圈外不预选；「取消」键
	await hold_play(30)
	await begin("point")
	var far: Vector2 = game.hud_ct() * (game.ppos + Vector2(load("res://scripts/core/balance.gd").v("command/order_r", 560.0) + 200.0, 0))
	if Rect2(Vector2.ZERO, game.hud.size).has_point(far):
		await tap(far)
		check(game.pick.active and not game.pick.pre_set, "部署：圈外的地面不该预选")
	await hold_play(2)
	check(game.pick._cancel_r.has_area(), "部署：信息板应有「取消」键")
	var kind0: String = game.squad.order_kind
	var pos0: Vector2 = game.squad.order_pos
	await tap(game.pick._cancel_r.get_center())
	check(not game.pick.active, "部署：点「取消」应退出")
	check(game.squad.order_kind == kind0 and game.squad.order_pos == pos0, "部署：取消不应改指令")
	await boss_mark()
	print("TOUCH COMMAND: %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)

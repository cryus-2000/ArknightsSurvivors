extends Node
## 输入缓冲（12-29，game.gd press_dash / press_ult / _input_buffer）：冷却或能量只差一点时提前按下，好了就放出来；
## 按得太早不算；松手太早按「点一下」处理；_try_dash / press_q 直接调用（机器人、录片）没有缓冲。
##   godot --headless --path game res://tests/input_buffer_test.tscn -- --regression --balance --seed=1 --op=skadi
## 全部通过时打印 "INPUT BUFFER checks=N failures=0"

var checks := 0
var failures := 0
var g


func ok(v: bool, what: String) -> void:
	checks += 1
	if not v:
		failures += 1
		printerr("FAIL: INPUT BUFFER ", what)


## 推进到真实时间过了 sec 秒（缓冲按真实毫秒算）；返回期间有没有冲出去
func run(sec: float, until_dash := false) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		g._update(1.0 / 60.0)
		if until_dash and g.dash_t > 0.0:
			return true
		await get_tree().process_frame
	return g.dash_t > 0.0


func settle() -> void:   # 冲刺走完、冷却清零、缓冲清空
	g._dash_buf = 0
	g._ult_buf = 0
	g.dash_t = 0.0
	g.dash_cd = 0.0


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 5: await get_tree().process_frame
	g.set_process(false)
	g.mode = g.Mode.PLAY
	g.state = g.S.PLAY
	g.sandbox = true
	g.t = 60.0
	g.xp_need = 1000000000.0
	for e in g.enemies: e.dead = true
	g.enemies.clear()
	var ev := InputEventKey.new()
	# 差一点：按下时没冲，冷却一好就冲
	settle()
	g.dash_cd = 0.05
	g._action_press("dash", ev)
	ok(g.dash_t <= 0.0, "冷却没好时按下不立刻冲")
	ok(await run(0.14, true), "差 0.05 秒时提前按下，冷却好了自动冲出去")
	ok(g._dash_buf == 0, "冲出去后缓冲清掉，不会再冲一次")
	# 触屏冲刺键走同一条
	settle()
	g.dash_cd = 0.05
	g.touch._do("dash")
	ok(await run(0.14, true), "触屏冲刺键同样有缓冲")
	# 太早：过期作废
	settle()
	g.dash_cd = 5.0
	g._action_press("dash", ev)
	await run(0.25)
	g.dash_cd = 0.0
	ok(not await run(0.05), "按得太早（超过 0.15 秒）不会过后突然冲出去")
	# 机器人直接调用没有缓冲
	settle()
	g.dash_cd = 0.05
	ok(not g._try_dash() and g._dash_buf == 0, "_try_dash 直接调用没有缓冲")
	# 终结技：能量差一点时按下并松手，满了进入瞄准
	settle()
	var u = g.ult
	u.phase = ""
	u.energy = u.FULL - 1.0
	g._action_press("ult", ev)
	g.release_ult()
	ok(u.phase == "", "能量没满时按下不立刻放")
	u.energy = u.FULL
	g._update(1.0 / 60.0)
	ok(u.phase != "", "差一点时提前按下，能量满了就开始放")
	ok(g._ult_buf == 0 and not u.q_held, "已经松手的按「点一下」处理，不当成一直按着")
	print("INPUT BUFFER checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

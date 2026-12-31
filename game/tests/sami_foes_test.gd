extends Node
## 萨米小怪的移速规则（themes/sami/mech/mech_foes.gd enemy_spd；check.py 场景回归 sami_foes，参数 --balance --theme=sami）：
## 歪曲施法者 4 秒没出手移速翻倍，蓄力中和出手后 4 秒内不翻倍；画不画蓄力动作，每一刻的移速都一样（docs/465 §2.4）
var g
var bad := 0


func _ck(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("SAMI FOES 不对：", what)


func _ready() -> void:
	g = load("res://game.tscn").instantiate()
	add_child(g)
	for i in 4:
		await get_tree().process_frame
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var plain: Array = _walk(false)
	var drawn: Array = _walk(true)
	_ck(plain == drawn, "画蓄力动作会改移速：不画 %s，画 %s" % [plain, drawn])
	print("SAMI FOES failures=%d" % bad)
	get_tree().quit(1 if bad > 0 else 0)


## 走一遍：很久没出手 → 蓄力（被打断，没打出来）→ 又 4 秒没出手 → 蓄力 → 出手。返回每一刻的移速倍率
func _walk(draw: bool) -> Array:
	var foes = g.mech("foes")
	g.enemies.clear()
	g.t = 100.0
	var e: Dictionary = g.spawner.spawn_enemy("caster", g.ppos + Vector2(200, 0))
	e["born_t"] = 90.0
	var out: Array = []
	var step := func(t: float, want: float, what: String) -> void:
		g.t = t
		if draw:
			g.world._draw_enemy_full(e)
		var m: float = foes.enemy_spd(e, 10.0, 200.0, 0.016) / 10.0
		out.append(m)
		_ck(is_equal_approx(m, want), "%s：应 ×%.0f，实得 ×%.2f（%s）" % [what, want, m, "画" if draw else "不画"])
	step.call(100.0, 2.0, "很久没出手")
	e["shot_wind_until"] = 100.35
	for t in [100.0, 100.1, 100.2, 100.3, 100.34]:
		step.call(t, 1.0, "蓄力中")
	if draw:
		_ck(float(e.atk_until) > 100.34, "画蓄力动作没有往后推 atk_until，这一条就白测了")
	step.call(104.2, 1.0, "蓄力后不到 4 秒")
	step.call(104.5, 2.0, "蓄力后过了 4 秒，一直没打出来")
	e["shot_wind_until"] = 104.85
	step.call(104.6, 1.0, "第二次蓄力")
	g.t = 104.9
	g.eai.shoot(e, Vector2.LEFT)
	step.call(104.9, 1.0, "刚出手")
	step.call(108.8, 1.0, "出手后不到 4 秒")
	step.call(109.0, 2.0, "出手后过了 4 秒")
	return out

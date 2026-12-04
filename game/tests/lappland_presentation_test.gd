extends Node
const Ch = preload("res://scripts/characters/character.gd")
const Op = preload("res://scripts/characters/data_operator.gd")
const Wave = preload("res://scripts/characters/blocks/ob_hw.gd")
const NM = preload("res://scripts/characters/native_motion.gd")
const Fx = preload("res://scripts/characters/blocks/ob_fx.gd")
class CanvasProbe extends RefCounted:
	var frames: Array = []
	var alphas: Array = []
	func draw_set_transform(_pos, _ang, _scale): pass
	var ghosts := 0
	func draw_texture_rect_region(tx, _rect, region, _col):
		if _col.a < 0.5:   # 剑气猛冲段的残影（sword_ease.gd，docs/170）：不计入弹体本身
			ghosts += 1
			return
		frames.append(int(region.position.x / (tx.get_width()/4)))
		alphas.append(_col.a)
class WaveView extends RefCounted:
	var hw: Dictionary
	var g
	var cv
var checks := 0
var failures := 0
var configured_waves := 0
func ok(value: bool, label: String):
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + label)
func check_config(v):
	if v is Dictionary:
		if v.get("shape")=="wave" and v.get("proj")=="proj_lappland_sword":
			configured_waves+=1
			ok(v.get("proj_hold")==1 and v.get("proj_front")==true, "all sword variants use approved playback and layer")
		for child in v.values(): check_config(child)
	elif v is Array:
		for child in v: check_config(child)
func _ready():
	var g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.set_process(false)
	var o = Op.new(g, Ch.load_def("lappland").duplicate(true))
	o.pos = g.ppos
	check_config(o.def)
	ok(configured_waves==9, "base, skills and progression sword variants covered (%d)" % configured_waves)   # docs/202 成长节点去数值化后 9 处剑气
	var b = {"from":"self", "basis":"atk", "mult":1.0, "dist":220.0, "speed":500.0,
		"w":60.0, "cap":9, "fan":[-18,0,18], "fan_once":true, "proj":"proj_lappland_sword", "proj_hold":1,
		"release_pose":{"slot":"throw", "skill":2, "cycle":0.6}}
	o.s_t[2] = 8.0
	o.sq_i = 2
	o.sq_ph = 2
	Wave._S(&"seg_skadi").hw_wave_start(o,b)
	ok(o.hw.waves.size()==3, "one event launches three blades")
	o.hw.waves[0].hit[123] = true
	ok(o.hw.waves[2].hit.has(123), "fan shares hit registry")
	var probe = CanvasProbe.new()
	var view = WaveView.new()
	view.hw = o.hw
	view.g = g
	view.cv = probe
	for age in [0.0,0.04,0.07,0.2,0.4]:
		for global_time in [0.0,0.1,13.7]:
			g.t = global_time
			for w in o.hw.waves:
				w.dist = age*500.0
				if w.has("ez"): w.t = age   # 非线性剑气（docs/170）按飞行时间取帧
			probe.frames.clear()
			Wave._S(&"seg_skadi").hw_draw_waves(view)
			ok(probe.frames.size()==3 and probe.frames.all(func(fr):return fr==(0 if age<0.0625 else 1)), "blade holds local flight pose age=%s clock=%s" % [age,global_time])
	ok(probe.alphas.all(func(a): return is_equal_approx(a,1.0)), "flight never fades before terminal frames")
	ok(probe.ghosts > 0, "sword ease draws burst afterimages")
	b["proj_front"]=true
	probe.frames.clear()
	Wave._S(&"seg_skadi").hw_draw_waves(view)
	ok(probe.frames.is_empty(), "front blades are excluded from floor pass")
	Wave._S(&"seg_skadi").hw_draw_waves(view,true)
	ok(probe.frames.size()==3, "front blades drawn once in over pass")
	var fallback = {"kind":"idle","frame":0}
	ok(NM.state(o,fallback).get("frame")==3, "actual wave event starts at release pose")
	o.act_kind="attack"
	o.act_anim="attack"
	NM.tick(o,0.15)
	var pose_before: Dictionary = NM.state(o,fallback)
	NM.started(o)
	ok(NM.state(o,fallback).frame==pose_before.frame, "ordinary attack does not restart skill event clock")
	o.mv=100.0
	ok(NM.state(o,fallback).kind=="run", "movement overrides throw pose")
	o.anim_kind="throw"
	o.run_ph=4.25
	o.anim_t=0.0
	NM.tick(o,0.1)
	var phase: float=o.run_ph
	ok(phase>4.25, "run phase advances while attack slot is underneath")
	o.mv=200.0
	NM.tick(o,0.1)
	ok(o.run_ph-phase > phase-4.25, "run phase follows movement speed")
	phase=o.run_ph
	NM.started(o)
	ok(NM.state(o,fallback).frame==int(phase)%int(o.sprite_spec("run").frames), "ordinary attack preserves running frame")
	ok(NM.state(o,{"kind":"run","frame":-1}).frame==int(o.run_ph)%int(o.sprite_spec("run").frames), "sequence run uses same continuous phase as attack override")
	o.mv=0.0
	ok(NM.state(o,fallback).kind=="throw", "stopping resumes current event")
	o.sq_ph=1
	ok(NM.state(o,{"kind":"skill","frame":6}).frame==6, "wave does not interrupt skill startup")
	o.sq_ph=2
	NM.tick(o,0.6)
	ok(NM.state(o,fallback).get("frame")==2, "between events holds prepared pose without fake release")
	o.s_t[2]=0.0
	NM.tick(o,0.01)
	ok(NM.state(o,fallback)==fallback, "skill expiration yields body")
	for w in o.hw.waves:
		w.dist=219.0
		w.pos=o.pos+w.dir*219.0
		if w.has("ez"): w.t = w.T - 0.005
	o.pfx.clear()
	Wave._S(&"seg_skadi")._hw_waves(o,0.01)
	ok(o.hw.waves.is_empty(), "range completion removes damaging waves")
	ok(o.pfx.size()==3, "range completion emits visual tails")
	for f in o.pfx:
		ok(not f.floor, "terminal tails stay on front layer")
		probe.frames.clear()
		Fx.fx_draw(probe,g,f,1.0)
		f.life-=0.07
		Fx.fx_draw(probe,g,f,1.0)
		ok(probe.frames==[2,3], "tail plays only terminal frames")
	# 新一轮先播起手，不继承旧事件；站定后下一轮实际发射才恢复掷刃。
	o.s_t[2]=8.0
	o.sq_ph=1
	Wave._S(&"seg_skadi").hw_wave_start(o,b)
	ok(not o.native_motion.has("wave_pose"), "new startup never inherits old event")
	o.hw.waves.clear()
	o.sq_ph=2
	o.face=1.0
	var enemy = g.spawner.spawn_enemy("stone",o.pos-Vector2(120,0))
	enemy.hp=1000000.0
	g.enemies_sys.build_grid()
	b["aim"]="nearest"
	b["aim_r"]=260.0
	Wave._S(&"seg_skadi").hw_wave_start(o,b)
	ok(cos(o.native_motion.wave_pose.angle)<0.0 and o.face==1.0, "event records opposite aim without changing logic facing")
	ok(NM.state(o,fallback).flip != o.sprite_mirror("throw"), "release pose faces opposite target")
	o.act_kind="skill"
	o.attack_t=0.5
	var casting = {"kind":"skill","frame":5}
	ok(NM.state(o,casting)==casting, "another skill takes visual priority")
	NM.tick(o,0.01)
	ok(not o.native_motion.has("wave_pose"), "another skill clears obsolete event")
	# S3「噤声」（10-25，verb.mark）：走真实 follow/update，命中叠「观察」，叠满三层十字斩 + 封印；技能结束层数清空
	enemy.pos=o.pos+Vector2(60,0)
	g.enemies_sys.build_grid()
	var live=Op.new(g,Ch.load_def("lappland").duplicate(true))
	live.pos=g.ppos
	live.elite=2
	live.refresh_stats()
	live.start_skill(enemy.pos,2)
	var max_layer:=0
	var sealed_seen:=false
	for i in 480:
		enemy.pos=live.pos+Vector2(60,0)
		enemy.hp=1000000.0
		g.enemies_sys.build_grid()
		live.follow(1.0/60.0,live.pos)
		live.update(1.0/60.0)
		var mk: Dictionary=live.sm.get("marks",{})
		if mk.has(int(enemy.id)):
			max_layer=maxi(max_layer,int(mk[int(enemy.id)].n))
		sealed_seen=sealed_seen or float(enemy.get("seal_t",0.0))>g.t
	ok(not live.sm.get("mark_b",{}).is_empty() or live.skill_active_left(2)<=0.0, "S3 activates verb.mark")
	ok(max_layer>=1 and max_layer<=2, "observe layers stack below the harvest count (%d)" % max_layer)
	ok(live.sm.get("mark_fx",[]).size()>=1, "three observes trigger the cross cut (%d)" % live.sm.get("mark_fx",[]).size())
	ok(sealed_seen, "cross cut seals the target")
	for i in 120:
		live.update(1.0/60.0)
	ok(live.skill_active_left(2)<=0.0 and live.sm.get("mark_b",{}).is_empty() and live.sm.get("marks",{}).is_empty(), "skill end clears observe layers")
	print("LAPPLAND PRESENTATION %d checks, %d failed" % [checks,failures])
	get_tree().quit(0 if failures==0 else 1)

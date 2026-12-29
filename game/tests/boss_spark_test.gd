extends Node
## Boss 弹沿途掉的光粒：定长数组写法（render/boss_spark.gd）和逐粒小字典的旧写法（boss_bullet_draw，render/bb_spark = 0）逐帧比。
## 快检没有显卡，比的是交出去的每一格：顶点、颜色、先后完全相同，画出来就逐像素相同（闪掉的格新写法收成一个点，等于不画，比之前先去掉）。
## 两边同一颗随机数种子；分 1 / 2 / 3 / 8 份、忽快忽慢、定格、手机上限、满员都比
const BB = preload("res://scripts/render/boss_bullet_draw.gd")
const Jobs = preload("res://scripts/core/jobs.gd")
const Tri = preload("res://scripts/render/tri_batch.gd")
var failures := 0

class FakeWorld extends RefCounted:
	var _tbb = Tri.new()
	func wd_new(_bit: int) -> bool:
		return true
	func view_rect(_m: float) -> Rect2:
		return Rect2(-420, -300, 840, 600)

class FakeGame extends RefCounted:
	var world = FakeWorld.new()
	var opt_old := 0


func ok(b: bool, label: String) -> void:
	if not b:
		failures += 1
		print("FAIL: ", label)


## 一帧交出去的三角形，去掉收成一个点的
func _tris(g) -> Array:
	var tb = g.world._tbb
	var P: PackedVector2Array = tb.pts
	var C: PackedColorArray = tb.cols
	var p := PackedVector2Array()
	var c := PackedColorArray()
	for i in range(0, P.size(), 3):
		if P[i] == P[i + 1] and P[i] == P[i + 2]:
			continue
		for k in 3:
			p.append(P[i + k])
			c.append(C[i + k])
	tb.pts = PackedVector2Array()
	tb.cols = PackedColorArray()
	return [p, c]


func _make(on: bool, mobile: bool):
	var g = FakeGame.new()
	var bb = BB.new(g)
	bb._spk_read = true
	bb._mobile = mobile
	if on:
		bb.spk = BB.Spark.new(bb)
	return [g, bb]


func _case(lanes: int, mobile: bool, per_frame: int, frames: int) -> void:
	Jobs._force = lanes
	var o: Array = _make(false, mobile)
	var n: Array = _make(true, mobile)
	var src := RandomNumberGenerator.new()
	src.seed = 77 + lanes
	var types: Array = BB.new(FakeGame.new()).RAMP.keys()
	var seen := {}
	var most := 0
	var quads := 0
	for f in frames:
		var dt: float = [1.0 / 60.0, 1.0 / 60.0, 1.0 / 30.0, 0.1, 0.0, 0.004][src.randi() % 6]
		if f % 90 < 70:
			for i in per_frame:
				var kd: int = src.randi() % BB.KINDS.size()
				var a: Array = [types[src.randi() % types.size()], Vector2(src.randf_range(-460, 460), src.randf_range(-340, 340)), src.randf_range(0.0, 30.0),
					Vector2(src.randfn(0, 60), src.randfn(0, 60)), src.randf_range(-20, 120), src.randf_range(0.1, 1.6), kd]
				seen[kd] = true
				o[1].callv("_emit", a)
				n[1].callv("_emit", a)
		for q in [o, n]:
			q[1]._dt = dt
			q[1]._step_parts([])
		if f % 11 == 5:
			continue   # 派出去了、画的那一步没走到：下一帧接着撒、接着推进，也要和旧写法一样
		for q in [o, n]:
			q[1]._draw_parts(q[0].world, q[0].world.view_rect(48.0))
		var x: Array = _tris(o[0])
		var y: Array = _tris(n[0])
		quads += x[0].size() / 6
		most = maxi(most, o[1].parts.size())
		if x[0] != y[0] or x[1] != y[1] or o[1].parts.size() != n[1].spk.count() or o[1].rng.state != n[1].rng.state:
			ok(false, "分 %d 份%s 第 %d 帧不同：旧 %d 格 %d 粒，新 %d 格 %d 粒" % [lanes, " 手机" if mobile else "", f, x[0].size() / 6, o[1].parts.size(), y[0].size() / 6, n[1].spk.count()])
			break
	ok(seen.size() == BB.KINDS.size() and quads > 1000, "分 %d 份：没比全（%d 种，%d 格）" % [lanes, seen.size(), quads])
	ok(most == (BB.PART_CAP / 2 if mobile else BB.PART_CAP) or per_frame < 20, "分 %d 份：没撒满，最多 %d 粒" % [lanes, most])
	print("分 %d 份%s：%d 帧 %d 格，最多 %d 粒" % [lanes, " 手机" if mobile else "", frames, quads, most])


func _ready() -> void:
	for lanes in [1, 2, 3, 8]:
		_case(lanes, false, 24, 400)
	_case(1, true, 24, 200)
	_case(4, false, 3, 400)
	# 派出去还没收：又撒一粒、又推进一次、整个丢掉，都不丢粒、不报错
	Jobs._force = 4
	var q: Array = _make(true, false)
	for i in 300:
		q[1]._emit(BB.new(FakeGame.new()).RAMP.keys()[0], Vector2(i, 0), 9.0, Vector2.ZERO, 0.0, 9.0, 0)
	q[1].spk.step(0.016, Rect2(-420, -300, 840, 600))
	q[1]._emit(q[1].RAMP.keys()[0], Vector2.ZERO, 9.0, Vector2.ZERO, 0.0, 9.0, 0)
	ok(q[1].spk.count() == 301, "派出去以后再撒：%d 粒，要 301" % q[1].spk.count())
	q[1].spk.step(0.016, Rect2(-420, -300, 840, 600))
	q[1].spk.step(0.016, Rect2(-420, -300, 840, 600))
	q[1].spk.draw(q[0].world._tbb, Rect2(-420, -300, 840, 600))
	ok(q[1].spk.count() == 301, "连着推进两次：%d 粒，要 301" % q[1].spk.count())
	q.clear()
	# 派完就释放（换局、退出时会遇到）：要等工作线程做完，不许停住，也不许留着不放。工作线程可能晚一点才松手，等几帧再看
	var left: Array[WeakRef] = []
	for k in 200:
		var r: Array = _make(true, false)
		for i in BB.PART_CAP:
			r[1]._emit(r[1].RAMP.keys()[0], Vector2(i % 400, 0), 9.0, Vector2.ZERO, 0.0, 9.0, 0)
		r[1].spk.step(0.016, Rect2(-420, -300, 840, 600))
		left.append(weakref(r[1]))
		left.append(weakref(r[1].spk))
	for i in 5:
		await get_tree().process_frame
	ok(left.filter(func(x): return x.get_ref() != null).is_empty(), "派完就释放：有没放掉的")
	# 满员时派出去、那一步有粒到寿：再撒的这一粒要进得去（旧写法先推进再数）
	var u: Array = _make(true, false)
	for i in BB.PART_CAP + 5:
		u[1]._emit(u[1].RAMP.keys()[0], Vector2(i % 400, 0), 9.0, Vector2.ZERO, 0.0, 0.01 if i < 10 else 9.0, 0)
	u[1].spk.step(0.016, Rect2(-420, -300, 840, 600))
	u[1]._emit(u[1].RAMP.keys()[0], Vector2.ZERO, 9.0, Vector2.ZERO, 0.0, 9.0, 0)
	ok(u[1].spk.count() == BB.PART_CAP - 9, "满员时派出去再撒：%d 粒，要 %d" % [u[1].spk.count(), BB.PART_CAP - 9])
	u.clear()
	Jobs._force = 0
	print("BOSS SPARK failures=%d" % failures)
	Sfx.set_process(false)
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)

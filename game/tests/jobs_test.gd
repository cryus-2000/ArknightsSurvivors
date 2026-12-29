extends Node
## 分核心做活（core/jobs.gd，docs/464 §3）：分几份结果都和一个核心做的相同；没有线程 / 双核 / 旋钮关掉时不分；反复派活不丢不重

const Jobs := preload("res://scripts/core/jobs.gd")
var bad := 0
var src: Array = []


func _ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("JOBS FAIL ", what)


## 读共用的字典，算一圈顶点，写进自己那一份
func _shape(i: int, a: int, b: int, out: Array) -> void:
	var p := PackedVector2Array()
	for k in range(a, b):
		var o: Dictionary = src[k]
		var c: Vector2 = o.pos
		for j in 12:
			var u: float = float(o.a) + j * TAU / 12.0
			p.append(c + Vector2(cos(u), sin(u)) * float(o.r))
	out[i] = p


func _all(count: int, lanes: int, min_each: int) -> Array:
	Jobs._force = lanes
	var out: Array = []
	out.resize(8)
	var n: int = Jobs.each(count, _shape.bind(out), min_each)
	var r := PackedVector2Array()
	for i in n:
		r.append_array(out[i])
	return [r, n]


func _ready() -> void:
	for row in [[16, true, 1, 4], [8, true, 1, 4], [6, true, 1, 3], [4, true, 1, 2], [2, true, 1, 1], [16, false, 1, 1], [16, true, 0, 1], [16, true, 6, 6], [4, true, 8, 3]]:
		var got: int = Jobs.lanes_for(row[0], row[1], row[2])
		_ok(got == row[3], "%d 核 线程 %s 旋钮 %d → %d（要 %d）" % [row[0], row[1], row[2], got, row[3]])
	for i in 1000:
		src.append({"pos": Vector2(i * 7 % 900, i * 13 % 600), "r": 8.0 + i % 9, "a": i * 0.3})
	for count in [0, 1, 7, 8, 9, 31, 33, 240, 1000]:
		var one: Array = _all(count, 1, 8)
		_ok(one[0].size() == count * 12, "%d 件：一个核心就没做全" % count)
		for lanes in [2, 3, 4, 8]:
			var many: Array = _all(count, lanes, 8)
			_ok(many[0] == one[0], "%d 件分 %d 份：和一个核心做的不同" % [count, lanes])
			_ok(many[1] <= lanes, "%d 件分成了 %d 份，多过 %d" % [count, many[1], lanes])
	var want: PackedVector2Array = _all(240, 1, 8)[0]
	var wrong := 0
	for k in 3000:   # 反复派活
		if _all(240, 4, 8)[0] != want:
			wrong += 1
	_ok(wrong == 0, "派 3000 次有 %d 次不同" % wrong)
	for lanes in [1, 4]:   # 先派出去、主核心干别的、再收
		Jobs._force = lanes
		for k in 500:
			var out: Array = []
			out.resize(4)
			var id: int = Jobs.start(4, func(i: int) -> void: _shape(i, i * 60, i * 60 + 60, out))
			var mine := 0
			for q in 200:
				mine += q
			Jobs.join(id)
			var r := PackedVector2Array()
			for i in 4:
				r.append_array(out[i])
			if r != want or mine != 19900:
				wrong += 1
	_ok(wrong == 0, "先派后收有 %d 次不同" % wrong)
	Jobs._force = 0
	print("JOBS 本机分 %d 份" % Jobs.lanes())
	print("JOBS_OK" if bad == 0 else "JOBS failures=%d" % bad)
	Sfx.set_process(false)
	get_tree().quit(1 if bad else 0)

extends SceneTree
## docs/50 §50 测量用（12-02）：桌面无头调试版里按类别量引擎记账内存（OS.get_static_memory_usage）。
## 顺序：起步（自动加载已就绪）→ settings_panel.gd（网页开机那一下 +90 MB 的那个）→ 其余全部脚本 → 数据表 json → 字体。
## 桌面是 64 位，指针 / Variant 比 wasm32 大，绝对数偏高，只看比例。打印 HEAPB 行。

var rows: Array = []


func _mb(x: float) -> float:
	return x / 1048576.0


func _st() -> float:
	return _mb(float(OS.get_static_memory_usage()))


func _pk() -> float:
	return _mb(float(OS.get_static_memory_peak_usage()))


func _walk(dir: String, ext: Array, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		var p := dir.path_join(f.trim_suffix(".remap"))
		for e in ext:
			if p.ends_with(e) and not out.has(p):
				out.append(p)
	for d in DirAccess.get_directories_at(dir):
		_walk(dir.path_join(d), ext, out)


func _initialize() -> void:
	var keep: Array = []
	var s0 := _st()
	print("HEAPB start static=%.1f peak=%.1f" % [s0, _pk()])
	_leaves_first(keep)
	var a := _st()
	var p0 := _pk()
	keep.append(load("res://scripts/settings_panel.gd"))
	print("HEAPB settings_panel delta=%.1f peak_rise=%.1f static=%.1f" % [_st() - a, _pk() - p0, _st()])
	var scripts: Array = []
	_walk("res://scripts", [".gd"], scripts)
	var per: Array = []
	a = _st()
	p0 = _pk()
	for p in scripts:
		var b := _st()
		keep.append(load(p))
		per.append([_st() - b, p])
	per.sort_custom(func(x, y): return x[0] > y[0])
	var top: Array = []
	for r in per.slice(0, 15):
		top.append("%s=%.1f" % [str(r[1]).get_file(), r[0]])
	print("HEAPB scripts n=%d delta=%.1f peak_rise=%.1f static=%.1f top %s" % [scripts.size(), _st() - a, _pk() - p0, _st(), " ".join(top)])
	var datas: Array = []
	_walk("res://data", [".json"], datas)
	a = _st()
	var bytes := 0
	for p in datas:
		var t := FileAccess.get_file_as_string(p)
		bytes += t.length()
		keep.append(JSON.parse_string(t))
	print("HEAPB data_json n=%d text=%.1f delta=%.1f static=%.1f" % [datas.size(), _mb(bytes), _st() - a, _st()])
	var fonts: Array = []
	_walk("res://fonts", [".ttf", ".otf"], fonts)
	a = _st()
	for p in fonts:
		keep.append(load(p))
	print("HEAPB fonts n=%d delta=%.1f static=%.1f" % [fonts.size(), _st() - a, _st()])
	print("HEAPB end static=%.1f peak=%.1f" % [_st(), _pk()])
	quit(0)


## 叶子优先逐个加载：每个脚本的差量只算它自己（编译后的代码 + 它的静态变量初始化），不连带依赖。
func _deps(p: String) -> Array:
	var out: Array = []
	var src := FileAccess.get_file_as_string(p)
	var re := RegEx.create_from_string(r'preload\("(res://[^"]+\.gd)"\)')
	for m in re.search_all(src):
		if not out.has(m.get_string(1)):
			out.append(m.get_string(1))
	return out


func _visit(p: String, seen: Dictionary, order: Array) -> void:
	if seen.has(p):
		return
	seen[p] = true
	for d in _deps(p):
		_visit(d, seen, order)
	order.append(p)


func _leaves_first(keep: Array) -> void:
	var scripts: Array = []
	_walk("res://scripts", [".gd"], scripts)
	var seen := {}
	var order: Array = []
	for p in scripts:
		_visit(p, seen, order)
	var per: Array = []
	var a := _st()
	var p0 := _pk()
	var src := 0
	for p in order:
		var b := _st()
		var pb := _pk()
		keep.append(load(p))
		var sz := FileAccess.get_file_as_string(p).length()
		src += sz
		per.append([_st() - b, p, sz, maxf(0.0, _pk() - maxf(pb, b))])
	per.sort_custom(func(x, y): return x[0] > y[0])
	var top: Array = []
	for r in per.slice(0, 25):
		top.append("%s=%.1f(src%.0fK,pk+%.0f)" % [str(r[1]).get_file(), r[0], r[2] / 1024.0, r[3]])
	print("HEAPB leaves n=%d src=%.1fMB delta=%.1f peak_rise=%.1f static=%.1f" % [order.size(), src / 1048576.0, _st() - a, _pk() - p0, _st()])
	print("HEAPB leaves_top " + " ".join(top))

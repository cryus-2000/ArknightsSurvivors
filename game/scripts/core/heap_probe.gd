extends RefCounted
## 手机网页 wasm 堆分项（12-02，docs/50 §50；只在测量参数 --heapprobe 下由 frame_rec._print_mem 调用，正常游戏不加载）。
## 计量：调试版模板 OS.get_static_memory_usage()（引擎 Memory::alloc 记账，发布版恒 0）；发布版退回 window.__syLiveMB（1 MB 粒度）。
## 分项用「差量」量：深拷一份某个数组 / 字典，看记账涨多少就是它占的（Variant 容器的真实开销，含哈希表与字符串）；
## 字形缓存在最后一个检查点清一次看降多少（会改字形缓存，只在 --heapprobe 局里）；贴图有没有在堆里留 CPU 副本用一张 1024² 测试图量。
## 打印 PF HEAP <标记> <项>=<MB> …

const FONT_DIR := "res://fonts"


static func meter() -> float:
	var s := float(OS.get_static_memory_usage())
	if s > 0.0:
		return s / 1048576.0
	if OS.has_feature("web"):
		var l = JavaScriptBridge.eval("window.__syLiveMB?window.__syLiveMB():-1", true)
		return float(l) if l != null else -1.0
	return -1.0


## 深拷前先限深、限量走一遍：带环（字典互相引用，比如敌人记着目标）的深拷会撞「Max recursion reached」，
## 每次打一行错误，网页上整局卡死在那个检查点（12-03 水月测量局停在 t=240 就是这个，docs/50 §51）；走不完就跳过、记 -1
const WALK_DEPTH := 24
const WALK_BUDGET := 400000


static func _walk_ok(v, depth: int, left: Array) -> bool:
	if depth > WALK_DEPTH:
		return false
	left[0] -= 1
	if left[0] < 0:
		return false
	if v is Dictionary:
		for k in v:
			var x = v[k]
			if (x is Array or x is Dictionary) and not _walk_ok(x, depth + 1, left):
				return false
	elif v is Array:
		for x in v:
			if (x is Array or x is Dictionary) and not _walk_ok(x, depth + 1, left):
				return false
	return true


static func _deep_mb(v) -> float:
	if not _walk_ok(v, 0, [WALK_BUDGET]):
		return -1.0
	var m0 := meter()
	var c = v.duplicate(true)
	var m1 := meter()
	c = null
	return m1 - m0


static func _fonts() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(FONT_DIR):
		var p := FONT_DIR + "/" + f.trim_suffix(".import").trim_suffix(".remap")
		if (p.ends_with(".ttf") or p.ends_with(".otf")) and ResourceLoader.has_cached(p) and not out.has(p):
			out.append(p)
	return out


static func _audio_bytes(sfx) -> Array:
	var seen := {}
	var n := 0
	var b := 0
	var lists: Array = []
	if sfx != null:
		if "streams" in sfx:
			lists.append_array(sfx.streams.values())
		for child in sfx.get_children():
			if child is AudioStreamPlayer and child.stream != null:
				lists.append(child.stream)
	for st in lists:
		if not (st is AudioStream) or seen.has(st):
			continue
		seen[st] = true
		n += 1
		if st is AudioStreamWAV:
			b += st.data.size()
		elif st is AudioStreamMP3:
			b += st.data.size()
		elif st is AudioStreamOggVorbis and st.packet_sequence != null:
			for page in st.packet_sequence.packet_data:
				for pk in page:
					b += pk.size()
	return [n, b / 1048576.0]


static func report(tag: String, tree: SceneTree, last := false) -> void:
	var st := float(OS.get_static_memory_usage()) / 1048576.0
	var pk := float(OS.get_static_memory_peak_usage()) / 1048576.0
	var parts: Array = ["static=%.1f" % st, "static_peak=%.1f" % pk]
	# 字体文件本身（解析后的字体数据常驻堆里）
	var fdata := 0
	for p in _fonts():
		var ff = load(p)
		if ff is FontFile:
			fdata += ff.data.size()
	parts.append("font_data=%.1f" % (fdata / 1048576.0))
	# 音频：wasm 这边留着的流数据（网页样本解码后的 PCM 在浏览器 AudioBuffer 里，不在 wasm 堆）
	var au := _audio_bytes(tree.root.get_node_or_null("/root/Sfx"))
	parts.append("audio_streams=%d audio_wasm=%.1f" % [au[0], au[1]])
	# 当前场景的数组 / 字典（敌人、子弹、粒子、特效、数据表引用……），按深拷差量
	var sc = tree.current_scene
	var rows: Array = []
	var tot := 0.0
	var skipped: Array = []   # 带环 / 太大没深拷的
	if sc != null:
		for pr in sc.get_property_list():
			if not (pr.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var v = sc.get(pr.name)
			if (v is Array or v is Dictionary) and v.size() > 0:
				var mb := _deep_mb(v)
				if mb < 0.0:
					skipped.append(str(pr.name))
				elif mb > 0.05:
					rows.append([mb, str(pr.name), v.size()])
					tot += mb
	rows.sort_custom(func(a, b): return a[0] > b[0])
	parts.append("scene_vars=%.1f" % tot)
	if not skipped.is_empty():
		parts.append("scene_skip=%s" % ",".join(skipped))
	var top: Array = []
	for r in rows.slice(0, 12):
		top.append("%s(%d)=%.1f" % [r[1], r[2], r[0]])
	# 自动加载节点上的数组 / 字典（存档、配置、音频表……）
	var al := 0.0
	var arows: Array = []
	for n in tree.root.get_children():
		if n == sc or n.get_script() == null:
			continue
		for pr in n.get_property_list():
			if not (pr.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var v = n.get(pr.name)
			if (v is Array or v is Dictionary) and v.size() > 0:
				var mb := _deep_mb(v)
				if mb > 0.05:
					al += mb
					arows.append("%s.%s=%.1f" % [n.name, pr.name, mb])
	parts.append("autoload_vars=%.1f" % al)
	# 贴图在堆里有没有 CPU 副本：建一张 1024² RGBA 贴图（4 MB），图像本身放掉后看记账还剩多少
	var m0 := meter()
	var img := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.2, 0.1, 1.0))
	var tt := ImageTexture.create_from_image(img)
	img = null
	var m1 := meter()
	tt = null
	parts.append("tex_cpu_copy_per_4MB=%.1f" % (m1 - m0))
	parts.append("tex_gpu=%.1f" % (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0))
	if last:
		# 字形缓存（CPU 侧页图）：清一次看降多少
		var f0 := meter()
		Cfg.slim_fonts(true)
		parts.append("font_cache_freed=%.1f" % (f0 - meter()))
	print("PF HEAP %s %s" % [tag, " ".join(parts)])
	print("PF HEAPTOP %s %s | autoload %s" % [tag, " ".join(top), " ".join(arows.slice(0, 10))])

extends SceneTree
## docs/50 §50 测量用：按命令行给的顺序逐个 load 脚本（-- a.gd b.gd …），打印每个的引擎记账差量与峰值上升。
func _initialize() -> void:
	var keep: Array = []
	for p in OS.get_cmdline_user_args():
		var b := OS.get_static_memory_usage()
		var pb := OS.get_static_memory_peak_usage()
		keep.append(load(p))
		print("HEAPO %s delta=%.1f peak+%.1f static=%.1f" % [p.get_file(), (OS.get_static_memory_usage() - b) / 1048576.0, maxf(0, OS.get_static_memory_peak_usage() - maxi(pb, b)) / 1048576.0, OS.get_static_memory_usage() / 1048576.0])
	quit(0)

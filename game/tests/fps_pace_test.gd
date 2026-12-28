extends Node
## 桌面「自动」帧率跟着屏幕走（settings.gd paced_fps；用户 12-28「帧率感觉也有问题」）：刷新率除以整数、不低于约 60；读不到按 60；手选的照旧

func _ready() -> void:
	var bad := 0
	for row in [[-1.0, 60], [0.0, 60], [50.0, 60], [59.94, 60], [60.0, 60], [75.0, 75], [100.0, 100], [119.98, 60], [120.0, 60], [143.0, 72], [143.97, 72], [144.0, 72],
			[165.0, 83], [180.0, 60], [240.0, 60], [360.0, 60]]:
		var got: int = Cfg.paced_fps(row[0])
		# 上限略高于「整数次刷新」才不会每帧晚一拍；高出太多又会漏进下一档
		var hz: float = row[0]
		var off: float = 0.0 if hz < 58.0 else got - hz / roundf(hz / got)
		if got != row[1] or off < -0.1 or off > 1.0:
			bad += 1
			print("FPS_PACE FAIL %s Hz → %d（要 %d，差 %.2f）" % [row[0], got, row[1], off])
	var keep: int = Cfg.max_fps
	for v in [60, 30]:
		Cfg.max_fps = v
		if Cfg.effective_max_fps() != v:
			bad += 1
			print("FPS_PACE FAIL 手选 %d 没照用" % v)
	Cfg.max_fps = keep
	print("FPS_PACE_OK" if bad == 0 else "FPS_PACE failures=%d" % bad)
	Sfx.set_process(false)
	get_tree().quit(1 if bad else 0)

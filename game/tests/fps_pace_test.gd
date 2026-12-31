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
	bad += _steady()
	print("FPS_PACE_OK" if bad == 0 else "FPS_PACE failures=%d" % bad)
	Sfx.set_process(false)
	get_tree().quit(1 if bad else 0)


## 稳帧（core/steady_fps.gd）：每档每帧多等一次刷新、不低于约 30；撑不住几秒就降，偶尔一两秒的大场面不降，降完不再降过头
func _steady() -> int:
	var bad := 0
	for row in [[60.0, [60, 30, 30]], [75.0, [75, 38, 38]], [120.0, [60, 40, 30, 30]], [144.0, [72, 48, 36, 36]], [165.0, [83, 55, 42, 33, 33]], [50.0, [60, 30, 30]]]:
		for k in row[1].size():
			if Cfg.paced_fps(row[0], k) != row[1][k]:
				bad += 1
				print("FPS_PACE FAIL 稳帧 %s Hz 降 %d 档 → %d（要 %d）" % [row[0], k, Cfg.paced_fps(row[0], k), row[1][k]])
	# [名字, 屏幕赫兹, 上限, 网页, 每帧要算多久（毫秒，按秒轮着取）, 该不该降, 降到的档再跑一遍该不该再降]
	for c in [["一直轻松", 60.0, 60, false, [10.0], false], ["60 赫兹屏上每帧 17.5", 60.0, 60, false, [17.5], true], ["降到 30 以后", 60.0, 30, false, [17.5], false],
			["144 赫兹屏上每帧 15", 144.0, 72, false, [15.0], true], ["降到 48 以后", 144.0, 48, false, [15.0], false], ["48 也跟不上", 144.0, 48, false, [22.0], true],
			["一秒大场面、三秒轻松", 60.0, 60, false, [20.0, 10.0, 10.0, 10.0], false], ["网页、144 赫兹屏、每帧 12", 144.0, 60, true, [12.0], false], ["网页、60 赫兹屏、每帧 19", 60.0, 60, true, [19.0], true]]:
		var st = preload("res://scripts/core/steady_fps.gd").new()
		st.late = st.LATE_WEB if c[3] else st.LATE_PACED
		var now := 0.0
		var due := 0.0
		var hit := -1.0
		while now < 40.0 and hit < 0.0:
			var work: float = float(c[4][int(now) % c[4].size()]) / 1000.0
			due = maxf(due + 1.0 / c[2], now)                                 # 上限：这一刻以前不出下一帧
			var next: float = ceilf((maxf(now + work, due) - 0.0001) * c[1]) / c[1]   # 出帧时刻对到屏幕刷新
			if st.feed(next - now, c[2]):
				hit = next
			now = next
		if (hit >= 0.0) != c[5]:
			bad += 1
			print("FPS_PACE FAIL 稳帧「%s」：%s" % [c[0], "第 %.1f 秒降了" % hit if hit >= 0.0 else "没降"])
	Cfg.max_fps = 0
	Cfg.fps_cut = 0
	var top: int = Cfg.effective_max_fps()   # 无头按 60 赫兹算
	if not Cfg.cut_fps() or Cfg.effective_max_fps() != 30 or Cfg.cut_fps() or Cfg.fps_cut != 1:
		bad += 1
		print("FPS_PACE FAIL 稳帧档位：%d → %d，降了 %d 档" % [top, Cfg.effective_max_fps(), Cfg.fps_cut])
	Cfg.fps_cut = 0
	return bad

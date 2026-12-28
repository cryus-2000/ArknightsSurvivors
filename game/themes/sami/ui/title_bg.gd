extends Control
## 萨米标题页背景·暴风雪原（11-25 用户定方向 1；docs/396 §12）。title.gd 按主题清单 assets.title_bg_script 用它代替深海水母（title_deep.gd），
## 对外接口相同：paused / fade / corner 三个字段由 title.gd 每帧给；屏幕空间压暗（菜单衬底、暗角、开场黑幕、手机右下）沿用 title_deep_view.gdshader。
## 场景画进 640×360 的 SubViewport（1 美术像素 = 2 逻辑像素 = 1080p 的 3 屏幕像素，与萨米载入页同格），最多每秒 30 次，最近邻铺满屏幕。
## 11-25 用户定：画面整体不动（镜头、视差、整层都不动），里面的细节多动一点。会动的：
##   · 枝叶轻摆：4 处枝梢（3 根掉雪枝 + 1 根只摆的）、右下枯草各自一段 12 帧循环，慢、幅度小（枝梢 ±1.6、草梢 ±2.2 美术像素）、周期和相位各不相同；
##     根部不动——每处只在自己的区域里离线形变后像素化（sway_*.png），前景其余部分（front.png，摆动区已挖空）完全静止；
##   · 雪枝掉雪（3 根枝轮流，间隔 6–12 秒）：等这根枝摆回静止位那一帧开始——积雪松动下坠 → 压弯 → 回弹 → 余振 → 回到静止位，
##     接着按秃枝的轻摆帧继续摆；雪块在下落中散成雪团和雪粉，越落越快、越来越淡，从画面下沿出去（雪枝是近景、镜头在中段高度：
##     雪不落到远处雪面上、下落时不缩小，11-25 用户）；秃枝几秒后在同一相位上淡回有雪的帧。
##     去雪是 GCP Gemini 以前景原图做的局部重绘；所有帧与前景同一套调色板（tools/sami_title_bake.py）；
##   · 空中零星落雪：很少、很慢；
##   · 角兽在中景雪面一小块区域里「走走路，再吃草」：慢步走几步 → 停下 → 低头吃草（吃 / 嚼交替）→ 抬头张望（甩耳）→ 换方向再走。
##     走路 12 帧（deer_walk.png）与吃草 4 帧（deer_graze.png）同一张底图、同一体型、同一落位和脚底基线（身体以上逐像素相同，只换腿 / 头颈）。
## 减少动态效果：只画一次静帧（角兽停在低头吃草）。标题被别的界面整屏盖住时（paused）不再更新。

const HZ := 30.0
const GRID := Vector2i(640, 360)
const DIR := "res://themes/sami/ui/title/"
const LAYER := Vector2(656, 372)            # 图层尺寸（比屏幕大 16×12，居中裁）
const GW := 64                              # 角兽帧格
const GH := 64
const DEER_Y := 289.0                       # 角兽脚底（屏幕坐标）：中景靠前的雪面
const DEER_X := [300.0, 380.0]              # 帧格左边 x 的活动范围：雪枝梢（右缘 ~266）与前景枯草（左缘 ~455）之间，不进菜单区
const WALK_FPS := 9.0
const WALK_SPEED := 10.0                    # 美术像素 / 秒（慢步）
const AIR_SNOW := 22
const AIR_SPEED := 6.0
const BRANCH_FPS := 8.0
const SWAY_N := 12                          # 轻摆一个来回的帧数
const SWAY_PERIOD := [6.2, 7.0, 5.6, 6.6, 4.8]   # 各处一个来回的秒数（最后一个是草）：错开
const SWAY_PHASE := [0.0, 0.37, 0.71, 0.55, 0.2]
const DROP_GAP := [6.0, 12.0]
const RELEASE := 0.25                       # 掉雪开始后多久雪块离枝
const GRAV := 520.0
const HOLD := 4.0                           # 枝梢秃着保持几秒
const REGROW := 5.0                         # 再用几秒长回
## 摆动区（tools/sami_title_bake.py 烘焙时打印；导出只带清单里的 json，所以写成常量）：rect = 帧在前景层里的矩形，tip = 枝梢（层坐标），
## drop = 会掉雪（帧条：0–11 有雪轻摆、12–23 秃枝轻摆、24–30 掉雪 7 帧）；grass = 右下枯草（12 帧轻摆）
const SWAY := [
	{"rect": [313, 62, 76, 71], "tip": [354.0, 96.0], "drop": true},
	{"rect": [221, 158, 91, 107], "tip": [277.0, 230.0], "drop": true},
	{"rect": [145, 251, 92, 82], "tip": [203.0, 298.5], "drop": true},
	{"rect": [316, 0, 69, 63], "tip": [350.0, 28.0], "drop": false},
	{"rect": [360, 150, 296, 221], "grass": true},
]
const DROP_N := 3                           # 前 3 个是掉雪枝

var paused := false
var fade := 0.0               # 开场黑幕 0–1（title.gd 每帧给）
var corner := 0.0             # 手机版式：右下压暗（集结出发挪到右下）
var _vp: SubViewport
var _back: Node2D
var _deer_ci: Node2D
var _top: Node2D
var _view: TextureRect
var _far: Texture2D
var _mid: Texture2D
var _front: Texture2D
var _graze: Texture2D
var _walk: Texture2D
var _clump: Texture2D
var _sw_tex: Array = []
var _clock := 0.0
var _acc := 0.0
var _still := -1.0
var _rng := RandomNumberGenerator.new()
var _air: Array = []
# 掉雪：每根枝的状态 0 有雪轻摆、1 等摆回静止位、2 掉雪中、3 秃枝轻摆（HOLD 后淡回有雪）；_br_t = 进入当前状态后的秒数；
# _sw_t0 = 该处轻摆的时间零点（掉完雪时重置，让秃枝从静止位接着摆）
var _br_s: Array = [0, 0, 0]
var _br_t: Array = [0.0, 0.0, 0.0]
var _sw_t0: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _drop_next := 3.0
var _drop_i := 0
var _falls: Array = []        # [pos, vel, age, ground_y]
var _bits: Array = []         # 雪粉：[pos, vel, age, life]
# 角兽
# 吃草帧条（deer_graze.png）里的帧号
const F_EAT := 0
const F_CHEW := 1
const F_UP := 2
const F_EAR := 3
const F_MID := 4                            # 半低头：低头 / 抬头的过渡，也用作吃草时半抬头
const F_FACE := 5                           # 头转向镜头：张望、转身的中间帧
const F_TAIL := 6
const WALK_STRIDE := 1.15                   # 走路每帧对应的前进距离（美术像素）：腿帧按走过的距离推进，脚不打滑
const ACCEL := 0.7                          # 起步 / 停步的缓冲秒数
var _dx := 370.0
var _deer_y := DEER_Y - (24.0 if preload("res://scripts/screens/title_menu_look.gd").mode() == 2 else 0.0)   # 方案 B 底部有一排入口：角兽往湖里站一点
var _dir := -1.0
var _walking := true
var _walk_len := 36.0         # 这一段要走的距离
var _walk_done := 0.0
var _walk_t := 0.0
var _walk_dist := 0.0         # 累计走过的距离（推腿帧用）
var _seq: Array = []          # 动作片段队列：[帧号, 秒数, 叠在上面半透明的帧号（-1 无）, 片段开始时换方向（0 / ±1）]
var _seg_t := 0.0
var _plan := 0                # 下一步：0 吃草一轮，1 张望后走


## 新背景样片「冰原断环」（ui/title_bg ≥ 1，docs/460）：底图连细节动画都在 title_ice.gdshader 里，角兽站到近处雪面上；
## 旧的枝条掉雪不画
var _ice: ShaderMaterial = null
const ICE_X := [214.0, 292.0]
const ICE_Y := 312.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261125
	_far = load(DIR + "far.png")
	_mid = load(DIR + "mid.png")
	_front = load(DIR + "front.png")
	_graze = load(DIR + "deer_graze.png")
	_walk = load(DIR + "deer_walk.png")
	_clump = load(DIR + "fx_clump.png")
	for i in SWAY.size():
		_sw_tex.append(load(DIR + ("sway_grass.png" if SWAY[i].get("grass", false) else "sway_%d.png" % i)))
	for i in SWAY.size():
		_sw_t0[i] = -float(SWAY_PHASE[i]) * float(SWAY_PERIOD[i])
	for i in AIR_SNOW:
		_air.append([_rng.randf() * GRID.x, _rng.randf() * GRID.y, _rng.randf_range(0.7, 1.3)])
	_vp = SubViewport.new()
	_vp.size = GRID
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	if preload("res://scripts/title_deep.gd").plate() > 0:
		_ice = ShaderMaterial.new()
		_ice.shader = load("res://themes/sami/ui/title_ice.gdshader")
		var day: bool = preload("res://scripts/title_deep.gd").plate() == 2
		_ice.set_shader_parameter("bg", load(DIR + ("plate_ice_day.png" if day else "plate_ice.png")))
		_ice.set_shader_parameter("mask", load(DIR + ("mask_ice_day.png" if day else "mask_ice.png")))
		_ice.set_shader_parameter("tree_x", 230.0 if day else 350.0)
		var cr := ColorRect.new()
		cr.size = Vector2(GRID)
		cr.material = _ice
		_vp.add_child(cr)
		_deer_y = ICE_Y
		_dx = 270.0
	_back = Node2D.new()
	_back.draw.connect(_draw_back)
	_vp.add_child(_back)
	_deer_ci = Node2D.new()
	var dm := ShaderMaterial.new()
	dm.shader = load("res://themes/sami/ui/title_deer.gdshader")
	_deer_ci.material = dm
	_deer_ci.draw.connect(_draw_deer)
	_vp.add_child(_deer_ci)
	_top = Node2D.new()
	_top.draw.connect(_draw_top)
	_vp.add_child(_top)
	_view = TextureRect.new()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.texture = _vp.get_texture()
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://shaders/title_deep_view.gdshader")
	vm.set_shader_parameter("look", preload("res://scripts/screens/title_menu_look.gd").mode())
	vm.set_shader_parameter("grid", Vector2(GRID))
	vm.set_shader_parameter("foot", 1.0 if _ice != null else 0.0)
	_view.material = vm
	add_child(_view)
	_redraw()


func _process(delta: float) -> void:
	var vm := _view.material as ShaderMaterial
	vm.set_shader_parameter("fade", fade)
	vm.set_shader_parameter("br", corner)
	var still := 1.0 if Cfg.reduce_motion else 0.0
	if still != _still:
		_still = still
		_redraw()
	if paused or still > 0.5:
		return
	_clock += delta
	_acc += delta
	if _acc >= 1.0 / HZ - 0.002:
		_step(_acc)
		_acc = 0.0
		_redraw()


func _redraw() -> void:
	if _ice != null:
		_ice.set_shader_parameter("time", fmod(_clock, 7200.0))
		_ice.set_shader_parameter("still", 1.0 if _still > 0.5 else 0.0)
	for ci in [_back, _deer_ci, _top]:
		(ci as CanvasItem).queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _layer_off() -> Vector2:
	return (-(LAYER - Vector2(GRID)) * 0.5).round()


# ------------------------------------------------------------------ 更新

func _step(dt: float) -> void:
	_step_snow(dt)
	_step_deer(dt)


func _sway_k(i: int) -> int:
	return int(fposmod((_clock - float(_sw_t0[i])) / float(SWAY_PERIOD[i]), 1.0) * SWAY_N) % SWAY_N


func _step_snow(dt: float) -> void:
	if _ice != null:
		return
	if _clock >= _drop_next:
		_drop_next = _clock + _rng.randf_range(DROP_GAP[0], DROP_GAP[1])
		var i := _drop_i % DROP_N
		_drop_i += 1 + (_rng.randi() % 2)   # 轮流，偶尔跳一根
		if _br_s[i] == 0:
			_br_s[i] = 1
			_br_t[i] = 0.0
	for i in DROP_N:
		_br_t[i] += dt
		match int(_br_s[i]):
			1:   # 等这根枝摆回静止位（第 0 帧）再开始，压弯 / 回弹与摆动接得上
				if _sway_k(i) == 0:
					_br_s[i] = 2
					_br_t[i] = 0.0
			2:
				if _br_t[i] - dt < RELEASE and _br_t[i] >= RELEASE:   # 雪块离枝
					var tip: Vector2 = Vector2(SWAY[i].tip[0], SWAY[i].tip[1]) + _layer_off()
					_falls.append([tip + Vector2(-2, 2), Vector2(_rng.randf_range(-3, 4), 18.0), 0.0, tip.y])
					for k in 6:
						_bits.append([tip + Vector2(_rng.randf_range(-5, 4), _rng.randf_range(-2, 3)), Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-4, 10)), 0.0, _rng.randf_range(0.9, 1.6)])
				if _br_t[i] >= 6.0 / BRANCH_FPS:   # 掉雪 6 帧放完，回到静止位：秃枝从第 0 帧接着摆
					_br_s[i] = 3
					_br_t[i] = 0.0
					_sw_t0[i] = _clock
			3:
				if _br_t[i] >= HOLD + REGROW:
					_br_s[i] = 0
	var keep: Array = []
	for f in _falls:
		f[2] += dt
		var v: Vector2 = f[1] + Vector2(0, GRAV) * dt
		f[1] = v
		f[0] += v * dt
		# 下落中散成雪粉：越落越快、散得越多；雪粉跟着往下掉（近景，不往远处缩、不落地），慢慢淡掉
		if _rng.randf() < clampf(0.3 + v.y / 400.0, 0.3, 0.9):
			_bits.append([f[0] + Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-3, 1)), Vector2(_rng.randf_range(-10, 10), v.y * _rng.randf_range(0.5, 0.8)), 0.0, _rng.randf_range(0.5, 0.9)])
		if (f[0] as Vector2).y < float(GRID.y) + 16.0:   # 从画面下沿出去为止
			keep.append(f)
	_falls = keep
	var bk: Array = []
	for b in _bits:
		b[2] += dt
		var v2: Vector2 = b[1] + Vector2(1.0, 90.0) * dt   # 雪粉跟着往下掉
		v2.x *= 1.0 - 0.8 * dt
		b[1] = v2
		b[0] += v2 * dt
		if b[2] < b[3]:
			bk.append(b)
	_bits = bk


## 角兽（11-25 用户嫌突兀）：走路有起步 / 停步缓冲、腿帧按距离推进；停下后抬头站一下 → 低头（半低头过渡 + 一帧半透明叠帧当动势）→
## 不规律地吃草（每口嚼的次数、停顿随机，偶尔半抬头停一下）→ 抬头（同样过渡）→ 张望（有时转头看镜头、甩耳、甩尾）→
## 要换方向就先转头看镜头、在这一帧上翻面、再转回侧面 → 再走
func _step_deer(dt: float) -> void:
	if _walking:
		_walk_t += dt
		var left := _walk_len - _walk_done
		# 速度：起步 ACCEL 秒内从 0 升到全速，剩最后一段时按剩余距离降速
		var v := WALK_SPEED * minf(1.0, _walk_t / ACCEL) * clampf(left / (WALK_SPEED * ACCEL * 0.5), 0.15, 1.0)
		var mv := minf(v * dt, left)
		var nx := clampf(_dx + _dir * mv, _rx()[0], _rx()[1])
		mv = absf(nx - _dx)
		_dx = nx
		_walk_done += mv
		_walk_dist += mv
		if left - mv <= 0.05 or (nx <= _rx()[0] or nx >= _rx()[1]) and mv < 0.001:
			_walking = false
			_plan = 0
			_queue([[F_UP, _rng.randf_range(0.4, 0.9), -1, 0]])
			if _rng.randf() < 0.4:
				_queue([[F_TAIL, 0.18, -1, 0], [F_UP, 0.3, -1, 0]])
		return
	_seg_t += dt
	while not _seq.is_empty() and _seg_t >= float(_seq[0][1]):
		_seg_t -= float(_seq[0][1])
		_seq.pop_front()
		if not _seq.is_empty() and int(_seq[0][3]) != 0:
			_dir = float(_seq[0][3])
	if _seq.is_empty():
		_seg_t = 0.0
		if _plan == 2:
			_walking = true
			_walk_t = 0.0
			_walk_done = 0.0
			_walk_len = _rng.randf_range(24.0, 44.0)
		else:
			_next_action()


func _rx() -> Array:
	return ICE_X if _ice != null else DEER_X


func _queue(steps: Array) -> void:
	for st in steps:
		_seq.append(st)


func _lower() -> void:
	_queue([[F_UP, 0.07, F_MID, 0], [F_MID, 0.14, -1, 0], [F_MID, 0.07, F_EAT, 0]])


func _raise() -> void:
	_queue([[F_EAT, 0.07, F_MID, 0], [F_MID, 0.14, -1, 0], [F_MID, 0.07, F_UP, 0]])


func _next_action() -> void:
	if _plan == 0:
		# 吃草一轮：低头 → 若干口（每口嚼 1–3 下、停顿随机）→ 偶尔半抬头张一下再低头 → 抬头
		_lower()
		for bite in _rng.randi_range(2, 4):
			_queue([[F_EAT, _rng.randf_range(0.35, 1.1), -1, 0]])
			for c in _rng.randi_range(1, 3):
				_queue([[F_CHEW, _rng.randf_range(0.18, 0.3), -1, 0], [F_EAT, _rng.randf_range(0.15, 0.3), -1, 0]])
			if _rng.randf() < 0.25:
				_queue([[F_EAT, 0.08, F_MID, 0], [F_MID, _rng.randf_range(0.6, 1.3), -1, 0], [F_MID, 0.08, F_EAT, 0]])
		_raise()
		_plan = 1
		return
	# 张望：抬头站着，有时转头看镜头、甩耳、甩尾
	_queue([[F_UP, _rng.randf_range(0.5, 1.0), -1, 0]])
	if _rng.randf() < 0.6:
		_queue([[F_UP, 0.1, F_FACE, 0], [F_FACE, _rng.randf_range(0.8, 1.8), -1, 0], [F_FACE, 0.1, F_UP, 0]])
	if _rng.randf() < 0.7:
		_queue([[F_UP, _rng.randf_range(0.3, 0.7), -1, 0], [F_EAR, 0.15, -1, 0]])
	if _rng.randf() < 0.5:
		_queue([[F_UP, _rng.randf_range(0.2, 0.5), -1, 0], [F_TAIL, 0.2, -1, 0]])
	_queue([[F_UP, _rng.randf_range(0.3, 0.6), -1, 0]])
	# 下一段往哪走：离哪头近就往另一头；要换方向先转身（侧 → 看镜头 → 翻面 → 侧）
	var nd := -1.0 if _dx > (_rx()[0] + _rx()[1]) * 0.5 else 1.0
	if nd != _dir:
		_queue([[F_UP, 0.1, F_FACE, 0], [F_FACE, 0.22, -1, 0], [F_FACE, 0.22, -1, int(nd)], [F_FACE, 0.1, F_UP, 0], [F_UP, 0.25, -1, 0]])
	_queue([[-1, 0.0, -1, 0]])   # 哨兵：走完这串就开始走
	_plan = 2


# ------------------------------------------------------------------ 绘制

func _draw_back() -> void:
	var o := _layer_off()
	if _ice == null:
		_back.draw_texture(_far, o)
		_back.draw_texture(_mid, o)
	# 角兽脚下淡影（跟着走）
	_back.draw_set_transform(Vector2(_dx + 32.0, _deer_y), 0.0, Vector2(1.0, 0.25))
	_back.draw_circle(Vector2.ZERO, 20.0, Color(0.16, 0.2, 0.26, 0.3))
	_back.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_deer() -> void:
	var still: bool = _still > 0.5
	var tex: Texture2D = _graze
	var f := F_EAT
	var f2 := -1
	var a2 := 0.0
	if not still:
		if _walking:
			tex = _walk
			f = int(_walk_dist / WALK_STRIDE) % 12
		elif not _seq.is_empty() and int(_seq[0][0]) >= 0:
			f = int(_seq[0][0])
			f2 = int(_seq[0][2])
			a2 = 0.5
		else:
			f = F_UP
	# 帧条朝右；往左时以格子中线水平翻转
	var cx := roundf(_dx) + GW * 0.5
	_deer_ci.draw_set_transform(Vector2(cx, _deer_y), 0.0, Vector2(_dir if not still else -1.0, 1.0))
	var dst := Rect2(Vector2(-GW * 0.5, -GH), Vector2(GW, GH))
	_deer_ci.draw_texture_rect_region(tex, dst, Rect2(f * GW, 0, GW, GH))
	if f2 >= 0:   # 过渡：下一帧半透明叠上，当作动势
		_deer_ci.draw_texture_rect_region(_graze, dst, Rect2(f2 * GW, 0, GW, GH), Color(1, 1, 1, a2))
	_deer_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_top() -> void:
	var ci := _top
	var o := _layer_off()
	# 贴地薄雾：只在蹄下一线（跟着角兽）
	ci.draw_set_transform(Vector2(_dx + 32.0, _deer_y + 1.0), 0.0, Vector2(1.0, 0.2))
	ci.draw_circle(Vector2.ZERO, 30.0, Color(0.78, 0.83, 0.88, 0.12))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _ice == null:
		ci.draw_texture(_front, o)
	var still: bool = _still > 0.5
	for i in (SWAY.size() if _ice == null else 0):
		var r: Array = SWAY[i].rect
		var w := float(r[2])
		var dst := Rect2(Vector2(r[0], r[1]) + o, Vector2(r[2], r[3]))
		var k := 0 if still else _sway_k(i)
		if i < DROP_N and not still:
			match int(_br_s[i]):
				2:
					var ek := 24 + mini(1 + int(float(_br_t[i]) * BRANCH_FPS), 6)
					ci.draw_texture_rect_region(_sw_tex[i], dst, Rect2(ek * w, 0, w, r[3]))
					continue
				3:
					# 秃枝轻摆；HOLD 秒后在 REGROW 秒内淡回同一相位的有雪帧
					var a := 1.0 - clampf((float(_br_t[i]) - HOLD) / REGROW, 0.0, 1.0)
					ci.draw_texture_rect_region(_sw_tex[i], dst, Rect2(k * w, 0, w, r[3]))
					ci.draw_texture_rect_region(_sw_tex[i], dst, Rect2((12 + k) * w, 0, w, r[3]), Color(1, 1, 1, a))
					continue
		ci.draw_texture_rect_region(_sw_tex[i], dst, Rect2(k * w, 0, w, r[3]))
	# 下落的雪块：5 帧散开（按已落的时间），尺寸不变（近景），越往下越淡，从画面下沿出去
	for f in _falls:
		var fi: int = mini(int(float(f[2]) / 0.16), 4)
		var p: Vector2 = (f[0] as Vector2).round()
		var fa := 1.0 - 0.75 * clampf((p.y - float(f[3])) / maxf(1.0, float(GRID.y) - float(f[3])), 0.0, 1.0)
		ci.draw_texture_rect_region(_clump, Rect2(p - Vector2(12, 12), Vector2(24, 24)), Rect2(fi * 24, 0, 24, 24), Color(1, 1, 1, fa))
	for b in _bits:
		var a2: float = (1.0 - float(b[2]) / float(b[3])) * 0.6
		ci.draw_rect(Rect2((b[0] as Vector2).round(), Vector2.ONE), Color(0.88, 0.91, 0.95, a2))
	# 空中零星落雪
	var tt := 0.0 if _still > 0.5 else _clock
	for s2 in _air:
		var kk: float = s2[2]
		var x := fposmod(float(s2[0]) + AIR_SPEED * kk * 0.3 * tt, float(GRID.x))
		var y := fposmod(float(s2[1]) + AIR_SPEED * kk * tt, float(GRID.y))
		ci.draw_rect(Rect2(Vector2(x, y).floor(), Vector2.ONE), Color(0.88, 0.91, 0.95, 0.6))

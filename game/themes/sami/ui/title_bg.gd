extends Control
## 萨米标题页背景·冰原断环（用户 12-28 选定亮天那张，docs/460）。title.gd 按主题清单 assets.title_bg_script 用它，
## 对外接口和水月那张（title_deep.gd）相同：paused / fade / corner 三个字段由 title.gd 每帧给；屏幕空间压暗沿用 title_deep_view.gdshader。
## 场景画进 640×360 的 SubViewport（1 美术像素 = 2 逻辑像素），最多每秒 30 次，最近邻铺满屏幕。底图和遮罩由 tools/title_bg_bake.py 烘焙。
## 镜头和构图不动，会动的都跟着同一阵风（_gust 大小、_wind 走过的路程）：
##   · 云慢飘、日晕和天光起伏、云影扫过冰原、枝叶枯草摆（title_ice.gdshader part 0）
##   · 贴地吹雪一阵阵推过来，风大时埋住角兽的蹄子（part 1）；雪粒贴着地面飞；断环尖顶被风刮下雪粉
##   · 三层落雪：远的小而慢，近的大而快；枝头隔几秒掉一团雪，枝条压下去再弹回来
##   · 太阳附近的冰晶一闪一闪
##   · 角兽「走走路，再吃草」（11-25 用户定的动作），逆光深灰，脚下拖一条跟着动作走的影子，抬头时呵气
## 减少动态效果：只画一次静帧（角兽低头吃草）。标题被别的界面整屏盖住时（paused）不再更新。

const HZ := 30.0
const GRID := Vector2i(640, 360)
const DIR := "res://themes/sami/ui/title/"
const GW := 64                              # 角兽帧格
const GH := 64
const DEER_Y := 320.0                       # 角兽脚底：两道冰缝之间那块雪面（再高，角就叠进后面那道冰缝里看不清）
const FOCUS := Vector2(0.62, 0.42)           # 窗口比例不是 16:9 要裁掉一截时，围着这一点裁：断环的弯钩和角兽都留住
const DEER_X := [234.0, 280.0]              # 帧格左边 x 的活动范围：菜单圆盘右边，枯草左边
const WALK_FPS := 9.0
const WALK_SPEED := 10.0                    # 美术像素 / 秒（慢步）
const FLAKES := [[48, 10.0, 8.0, 0.50], [34, 22.0, 16.0, 0.75], [14, 48.0, 34.0, 0.85]]   # 落雪三层：几片、下落速度、横飘速度、浓淡
const GRAINS := 80                          # 贴地飞的雪粒
const TIPS := [Vector2(212, 130), Vector2(207, 205), Vector2(192, 52), Vector2(150, 192)]   # 会掉雪的枝梢
const DROP_GAP := [4.0, 8.0]
const SAG := 0.9                            # 掉之前往下沉的秒数
const GRAV := 420.0
const PEAKS := [[Vector2(482, 17), 16.0], [Vector2(500, 112), 12.0]]   # 断环两处尖顶：位置、横向散开的宽
const SNOW := Color(0.878, 0.835, 0.776)

var paused := false
var fade := 0.0               # 开场黑幕 0–1（title.gd 每帧给）
var corner := 0.0             # 手机版式：右下压暗（集结出发挪到右下）
var _vp: SubViewport
var _view: TextureRect
var _deer_y := DEER_Y
var _mats: Array = []         # 底图、吹雪两层的材质
var _shadow_ci: Node2D
var _deer_ci: Node2D
var _top: Node2D
var _graze: Texture2D
var _walk: Texture2D
var _clump: Texture2D
var _clock := 0.0
var _acc := 0.0
var _still := -1.0
var _rng := RandomNumberGenerator.new()
var _gust := 0.3
var _wind := 0.0
var _air: Array = []          # 落雪：[pos, 层, 相位]
var _grain: Array = []        # 雪粒：[pos, 离地高低的相位, 已飞秒数, 能飞几秒]
var _plume: Array = []        # 尖顶雪粉：[pos, vel, age, life]
var _drop_i := -1             # 正在掉雪的枝（-1 = 没有）
var _drop_t := 0.0
var _drop_next := 2.5
var _falls: Array = []        # 雪团：[pos, vel, age, 落到哪一行]
var _bits: Array = []         # 雪粉：[pos, vel, age, life]
var _breath: Array = []       # 呵气：[pos, vel, age]
var _breath_t := 2.0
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
var _dx := 270.0
var _dir := -1.0
var _walking := true
var _walk_len := 36.0         # 这一段要走的距离
var _walk_done := 0.0
var _walk_t := 0.0
var _walk_dist := 0.0         # 累计走过的距离（推腿帧用）
var _seq: Array = []          # 动作片段队列：[帧号, 秒数, 叠在上面半透明的帧号（-1 无）, 片段开始时换方向（0 / ±1）]
var _seg_t := 0.0
var _plan := 0                # 下一步：0 吃草一轮，1 张望后走


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261228
	_graze = load(DIR + "deer_graze.png")
	_walk = load(DIR + "deer_walk.png")
	_clump = load(DIR + "fx_clump.png")
	for l in FLAKES.size():
		for i in int(FLAKES[l][0]):
			_air.append([Vector2(_rng.randf() * GRID.x, _rng.randf() * GRID.y), l, _rng.randf() * TAU])
	_vp = SubViewport.new()
	_vp.size = GRID
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_vp.add_child(_layer(0))
	_shadow_ci = _deer_node(_draw_shadow, 1.0)
	_vp.add_child(_layer(1))
	_deer_ci = _deer_node(_draw_deer, 0.0)
	_top = Node2D.new()
	_top.draw.connect(_draw_top)
	_vp.add_child(_top)
	_view = TextureRect.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.texture = _vp.get_texture()
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://shaders/title_deep_view.gdshader")
	vm.set_shader_parameter("look", preload("res://scripts/screens/title_menu_look.gd").mode())
	vm.set_shader_parameter("grid", Vector2(GRID))
	_view.material = vm
	add_child(_view)
	resized.connect(_fit)
	_fit()
	_redraw()


## 竖屏只露得出一窄条：对准断环。横屏下沿被裁时角兽往上站，脚别出画
func _fit() -> void:
	var f := FOCUS if size.x > size.y * 0.8 else Vector2(0.71, FOCUS.y)
	var k: float = preload("res://scripts/title_deep.gd").cover(_view, size, Vector2(GRID), f)
	_deer_y = floorf(minf(DEER_Y, (size.y - _view.position.y) / k - 8.0))


func _layer(part: int) -> ColorRect:
	var m := ShaderMaterial.new()
	m.shader = load("res://themes/sami/ui/title_ice.gdshader")
	m.set_shader_parameter("bg", load(DIR + "ice_base.png"))
	m.set_shader_parameter("mask", load(DIR + "ice_mask.png"))
	m.set_shader_parameter("part", part)
	_mats.append(m)
	var cr := ColorRect.new()
	cr.size = Vector2(GRID)
	cr.material = m
	return cr


func _deer_node(fn: Callable, shade: float) -> Node2D:
	var n := Node2D.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://themes/sami/ui/title_deer.gdshader")
	m.set_shader_parameter("shade", shade)
	n.material = m
	n.draw.connect(fn)
	_vp.add_child(n)
	return n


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
		_step(minf(_acc, 0.1))
		_acc = 0.0
		_redraw()


func _redraw() -> void:
	var kick := Vector4.ZERO
	if _drop_i >= 0:   # 先沉下去，雪一掉就弹起来，晃两下停住
		var tip: Vector2 = TIPS[_drop_i]
		var k: float = 2.6 * _drop_t / SAG if _drop_t < SAG else -3.4 * exp(-2.4 * (_drop_t - SAG)) * cos((_drop_t - SAG) * 9.0)
		kick = Vector4(tip.x, tip.y, k, 0.0)
	for m in _mats:
		m.set_shader_parameter("time", fmod(_clock, 7200.0))
		m.set_shader_parameter("wind", fmod(_wind, 7200.0))
		m.set_shader_parameter("gust", _gust)
		m.set_shader_parameter("still", 1.0 if _still > 0.5 else 0.0)
		m.set_shader_parameter("kick", kick)
	for ci in [_shadow_ci, _deer_ci, _top]:
		(ci as CanvasItem).queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# ------------------------------------------------------------------ 更新

func _step(dt: float) -> void:
	# 阵风：两条慢波叠起来，十来秒一阵，不规律
	_gust = clampf(0.36 + 0.40 * sin(_clock * 0.52) + 0.26 * sin(_clock * 0.83 + 1.7), 0.0, 1.0)
	_wind += dt * (0.55 + 1.5 * _gust)
	_step_snow(dt)
	_step_drop(dt)
	_step_deer(dt)
	_step_breath(dt)


func _step_snow(dt: float) -> void:
	for f in _air:
		var l: Array = FLAKES[f[1]]
		var p: Vector2 = f[0]
		p.y += float(l[1]) * dt
		p.x -= float(l[2]) * (0.35 + 1.9 * _gust) * dt + sin(_clock * 1.3 + float(f[2])) * 5.0 * dt
		f[0] = Vector2(fposmod(p.x, float(GRID.x)), fposmod(p.y, float(GRID.y)))
	# 雪粒：从断环那一带贴着地面往左前方飞，越近越快；风大才多
	if _grain.size() < GRAINS and _rng.randf() < 0.25 + 1.6 * _gust:
		for i in 1 + int(3.0 * _gust):
			_grain.append([Vector2(_rng.randf_range(250, 640), _rng.randf_range(196, 246)), _rng.randf() * TAU, 0.0, _rng.randf_range(1.0, 2.6)])
	var keep: Array = []
	for g in _grain:
		var near: float = clampf((g[0].y - 188.0) / 130.0, 0.0, 1.0)
		g[0] += Vector2(-(46.0 + 190.0 * near), 6.0 + 30.0 * near) * (0.45 + 0.9 * _gust) * dt
		g[2] += dt
		if g[2] < g[3] and g[0].x > 60.0 and g[0].y < 356.0:
			keep.append(g)
	_grain = keep
	# 尖顶被风刮下的雪粉
	for pk in PEAKS:
		if _rng.randf() < 0.10 + 0.75 * _gust:
			var at: Vector2 = pk[0] + Vector2(_rng.randf_range(-0.5, 0.5) * float(pk[1]), _rng.randf_range(-1, 3))
			_plume.append([at, Vector2(_rng.randf_range(-34, -16) * (0.5 + _gust), _rng.randf_range(1, 9)), 0.0, _rng.randf_range(0.8, 2.0)])
	_plume = _fly(_plume, dt, 5.0)


## 雪枝掉雪：沉一下 → 雪团离枝 → 枝条弹回来；雪团落到雪面上散成一小片粉
func _step_drop(dt: float) -> void:
	if _drop_i < 0:
		if _clock >= _drop_next:
			_drop_i = _rng.randi() % TIPS.size()
			_drop_t = 0.0
	else:
		var was := _drop_t
		_drop_t += dt
		var tip: Vector2 = TIPS[_drop_i]
		if was < SAG and _drop_t >= SAG:
			for k in 2:
				_falls.append([tip + Vector2(-7.0 * k - 2.0, 3.0 + 2.0 * k), Vector2(_rng.randf_range(-10, 0), 12.0), 0.0, 316.0 + _rng.randf_range(-6, 8)])
			_puff(tip + Vector2(-4, 1), 10, 16.0)
		if _drop_t > SAG + 2.2:
			_drop_i = -1
			_drop_next = _clock + _rng.randf_range(DROP_GAP[0], DROP_GAP[1])
	var keep: Array = []
	for f in _falls:
		f[2] += dt
		f[1] += Vector2(-14.0 * _gust, GRAV) * dt
		f[0] += f[1] * dt
		if _rng.randf() < 0.6:
			_bits.append([f[0] + Vector2(_rng.randf_range(-4, 4), -3), Vector2(_rng.randf_range(-14, 2), f[1].y * 0.35), 0.0, _rng.randf_range(0.5, 1.1)])
		if f[0].y < float(f[3]):
			keep.append(f)
		else:
			_puff(Vector2(f[0].x, f[3]), 14, 26.0)
	_falls = keep
	_bits = _fly(_bits, dt, 34.0)


func _puff(at: Vector2, n: int, v: float) -> void:
	for i in n:
		_bits.append([at + Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-2, 1)), Vector2(_rng.randf_range(-1.2, 0.8) * v, -_rng.randf() * v), 0.0, _rng.randf_range(0.6, 1.4)])


func _fly(list: Array, dt: float, grav: float) -> Array:
	var keep: Array = []
	for b in list:
		b[2] += dt
		b[1] += Vector2(-20.0 * _gust, grav) * dt
		b[0] += b[1] * dt
		if b[2] < b[3]:
			keep.append(b)
	return keep


## 呵气：抬头站着或走着的时候，几秒一口，被风带走
func _step_breath(dt: float) -> void:
	_breath_t -= dt
	var head_up: bool = _walking or (not _seq.is_empty() and int(_seq[0][0]) in [F_UP, F_EAR, F_TAIL])
	if _breath_t <= 0.0 and head_up:
		_breath_t = _rng.randf_range(2.6, 4.0)
		for i in 7:
			_breath.append([Vector2(roundf(_dx) + GW * 0.5 + 8.0 * _dir, _deer_y - 35.0) + Vector2(_rng.randf() * 2.0 * _dir, _rng.randf_range(-1, 1)), Vector2(_dir * _rng.randf_range(4, 9), _rng.randf_range(-5, -1)), -0.07 * i])
	var keep: Array = []
	for b in _breath:
		b[2] += dt
		if b[2] > 0.0:
			b[1] += Vector2(-10.0 * (0.3 + _gust), -1.0) * dt
			b[0] += b[1] * dt
		if b[2] < 1.1:
			keep.append(b)
	_breath = keep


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
		var nx := clampf(_dx + _dir * mv, DEER_X[0], DEER_X[1])
		mv = absf(nx - _dx)
		_dx = nx
		_walk_done += mv
		_walk_dist += mv
		if left - mv <= 0.05 or (nx <= DEER_X[0] or nx >= DEER_X[1]) and mv < 0.001:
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
	var nd := -1.0 if _dx > (DEER_X[0] + DEER_X[1]) * 0.5 else 1.0
	if nd != _dir:
		_queue([[F_UP, 0.1, F_FACE, 0], [F_FACE, 0.22, -1, 0], [F_FACE, 0.22, -1, int(nd)], [F_FACE, 0.1, F_UP, 0], [F_UP, 0.25, -1, 0]])
	_queue([[-1, 0.0, -1, 0]])   # 哨兵：走完这串就开始走
	_plan = 2


# ------------------------------------------------------------------ 绘制

func _deer_frames(ci: CanvasItem) -> void:
	var tex: Texture2D = _graze
	var f := F_EAT
	var f2 := -1
	if _still < 0.5:
		if _walking:
			tex = _walk
			f = int(_walk_dist / WALK_STRIDE) % 12
		elif not _seq.is_empty() and int(_seq[0][0]) >= 0:
			f = int(_seq[0][0])
			f2 = int(_seq[0][2])
		else:
			f = F_UP
	var dst := Rect2(Vector2(-GW * 0.5, -GH), Vector2(GW, GH))
	ci.draw_texture_rect_region(tex, dst, Rect2(f * GW, 0, GW, GH))
	if f2 >= 0:   # 过渡：下一帧半透明叠上，当作动势
		ci.draw_texture_rect_region(_graze, dst, Rect2(f2 * GW, 0, GW, GH), Color(1, 1, 1, 0.5))


func _side() -> float:
	return _dir if _still < 0.5 else -1.0


## 影子：同一帧往左前方放倒（太阳在右后方、很低）
func _draw_shadow() -> void:
	_shadow_ci.draw_set_transform_matrix(Transform2D(Vector2(_side(), 0.0), Vector2(0.80, -0.42), Vector2(roundf(_dx) + GW * 0.5, _deer_y - 1.0)))
	_deer_frames(_shadow_ci)


func _draw_deer() -> void:
	(_deer_ci.material as ShaderMaterial).set_shader_parameter("side", _side())
	(_deer_ci.material as ShaderMaterial).set_shader_parameter("gust", _gust)
	_deer_ci.draw_set_transform(Vector2(roundf(_dx) + GW * 0.5, _deer_y), 0.0, Vector2(_side(), 1.0))   # 帧条朝右；往左时以格子中线水平翻转
	_deer_frames(_deer_ci)


func _dot(p: Vector2, a: float, w := 1.0, h := 1.0, col := SNOW) -> void:
	_top.draw_rect(Rect2(p.floor(), Vector2(w, h)), Color(col.r, col.g, col.b, a))


## 浓淡只走四档
func _q(a: float) -> float:
	return ceilf(clampf(a, 0.0, 1.0) * 4.0) / 4.0


func _draw_top() -> void:
	for f in _air:
		var l: int = f[1]
		_dot(f[0], float(FLAKES[l][3]), 2.0 if l == 2 else 1.0, 2.0 if l == 2 else 1.0)
	if _still > 0.5:
		return
	for g in _grain:
		var near: float = clampf((g[0].y - 188.0) / 130.0, 0.0, 1.0)
		var hop: float = absf(sin(float(g[1]) + float(g[2]) * 7.0)) * (1.0 + 5.0 * near)
		_dot(g[0] - Vector2(0, hop), _q(sin(PI * float(g[2]) / float(g[3]))) * (0.40 + 0.35 * near), 1.0 + floorf(1.0 + 5.0 * near))
	for b in _plume:
		_dot(b[0], _q(1.0 - float(b[2]) / float(b[3])) * 0.75, 2.0 if float(b[2]) < 0.4 else 1.0)
	for b in _bits:
		_dot(b[0], _q(1.0 - float(b[2]) / float(b[3])) * 0.8)
	for f in _falls:
		var fi: int = mini(int(float(f[2]) / 0.13), 4)
		_top.draw_texture_rect_region(_clump, Rect2((f[0] as Vector2).round() - Vector2(12, 12), Vector2(24, 24)), Rect2(fi * 24, 0, 24, 24), Color(0.86, 0.82, 0.80))
	for b in _breath:
		if b[2] > 0.0:
			_dot(b[0], _q(1.0 - float(b[2]) / 1.1) * 0.6, 2.0 if float(b[2]) > 0.25 else 1.0)
	# 冰晶：太阳附近一闪一闪，闪到最亮时带四个小尖
	for i in 16:
		var per: float = 2.2 + 1.9 * fposmod(i * 0.618, 1.0)
		var n: float = floorf(_clock / per + i * 0.37)
		var u: float = fposmod(_clock / per + i * 0.37, 1.0) * per / 0.55
		if u < 1.0:
			var h1: float = fposmod(sin(n * 12.9898 + i * 78.233) * 43758.5453, 1.0)
			var h2: float = fposmod(sin(n * 39.425 + i * 11.135) * 24634.6345, 1.0)
			var p := Vector2(460, 112) + Vector2.from_angle(h1 * TAU) * (24.0 + 120.0 * h2) * Vector2(1.25, 0.8)
			if p.y < 4.0 or p.y > 214.0:
				continue
			var e: float = sin(PI * u)
			_dot(p, _q(e), 1.0, 1.0, Color(1.0, 0.98, 0.93))
			if e > 0.8:
				for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					_dot(p + d, 0.5, 1.0, 1.0, Color(1.0, 0.98, 0.93))

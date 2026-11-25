extends Control
## 萨米标题页背景·暴风雪原（11-25 用户定方向 1；docs/396 §12）。title.gd 按主题清单 assets.title_bg_script 用它代替深海水母（title_deep.gd），
## 对外接口相同：paused / fade / corner 三个字段由 title.gd 每帧给；屏幕空间压暗（菜单衬底、暗角、开场黑幕、手机右下）沿用 title_deep_view.gdshader。
## 场景画进 640×360 的 SubViewport（1 美术像素 = 2 逻辑像素 = 1080p 的 3 屏幕像素，与萨米载入页同格），最多每秒 30 次，最近邻铺满屏幕。
## 11-25 用户定：画面整体不动（镜头、视差、整层都不动），里面的细节多动一点。会动的：
##   · 枝叶轻摆：4 处枝梢（3 根掉雪枝 + 1 根只摆的）、右下枯草各自一段 12 帧循环，慢、幅度小（枝梢 ±1.6、草梢 ±2.2 美术像素）、周期和相位各不相同；
##     根部不动——每处只在自己的区域里离线形变后像素化（sway_*.png），前景其余部分（front.png，摆动区已挖空）完全静止；
##   · 雪枝掉雪（3 根枝轮流，间隔 6–12 秒）：等这根枝摆回静止位那一帧开始——积雪松动下坠 → 压弯 → 回弹 → 余振 → 回到静止位，
##     接着按秃枝的轻摆帧继续摆；雪块在空中散开成雪团和雪粉，落到下方雪面溅起一小团雪雾再散掉；秃枝几秒后在同一相位上淡回有雪的帧。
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
const GROUND := [300.0, 302.0, 340.0]       # 每根枝下方雪面（屏幕 y）
const HOLD := 4.0                           # 枝梢秃着保持几秒
const REGROW := 5.0                         # 再用几秒长回
const SPLASH_FPS := 10.0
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
var _splash: Texture2D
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
var _splashes: Array = []     # [pos, age]
var _bits: Array = []         # 雪粉：[pos, vel, age, life]
# 角兽
enum D { WALK, STOP, GRAZE, LOOK }
var _ds := D.WALK
var _dt := 0.0
var _dlen := 3.5
var _dx := 370.0
var _dir := -1.0
var _walk_left := 36.0
var _flick_at: Array = []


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
	_splash = load(DIR + "fx_splash.png")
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
					_falls.append([tip + Vector2(-2, 2), Vector2(_rng.randf_range(-3, 4), 18.0), 0.0, float(GROUND[i])])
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
		if _rng.randf() < 0.5:   # 下落时拖出雪粉
			_bits.append([f[0] + Vector2(_rng.randf_range(-3, 3), -2), Vector2(_rng.randf_range(-8, 8), v.y * 0.25), 0.0, _rng.randf_range(0.5, 1.0)])
		if (f[0] as Vector2).y >= float(f[3]):
			_splashes.append([Vector2((f[0] as Vector2).x, float(f[3])), 0.0])
		else:
			keep.append(f)
	_falls = keep
	var sk: Array = []
	for s in _splashes:
		s[1] += dt
		if s[1] < 5.0 / SPLASH_FPS:
			sk.append(s)
	_splashes = sk
	var bk: Array = []
	for b in _bits:
		b[2] += dt
		var v2: Vector2 = b[1] + Vector2(1.0, 14.0) * dt   # 雪粉飘得慢
		v2.x *= 1.0 - 0.8 * dt
		b[1] = v2
		b[0] += v2 * dt
		if b[2] < b[3]:
			bk.append(b)
	_bits = bk


## 角兽：走（WALK）→ 停（STOP，抬头站一下）→ 吃草（GRAZE：吃 / 嚼交替）→ 张望（LOOK，甩耳）→ 换方向再走
func _step_deer(dt: float) -> void:
	_dt += dt
	match _ds:
		D.WALK:
			var mv: float = minf(WALK_SPEED * dt, _walk_left)
			_dx += _dir * mv
			_walk_left -= mv
			if _walk_left <= 0.01 or _dx <= DEER_X[0] or _dx >= DEER_X[1]:
				_dx = clampf(_dx, DEER_X[0], DEER_X[1])
				_go(D.STOP, 0.6)
		D.STOP:
			if _dt >= _dlen:
				_go(D.GRAZE, _rng.randf_range(4.5, 6.5))
		D.GRAZE:
			if _dt >= _dlen:
				_go(D.LOOK, _rng.randf_range(1.6, 2.6))
				_flick_at = [_rng.randf_range(0.4, _dlen - 0.4)]
		D.LOOK:
			if _dt >= _dlen:
				# 换方向：离哪头近就往另一头走，几步（24–44 像素）
				_dir = -1.0 if _dx > (DEER_X[0] + DEER_X[1]) * 0.5 else 1.0
				_walk_left = _rng.randf_range(24.0, 44.0)
				_go(D.WALK, 0.0)


func _go(s: int, len: float) -> void:
	_ds = s
	_dt = 0.0
	_dlen = len


# ------------------------------------------------------------------ 绘制

func _draw_back() -> void:
	var o := _layer_off()
	_back.draw_texture(_far, o)
	_back.draw_texture(_mid, o)
	# 角兽脚下淡影（跟着走）
	_back.draw_set_transform(Vector2(_dx + 32.0, DEER_Y), 0.0, Vector2(1.0, 0.25))
	_back.draw_circle(Vector2.ZERO, 20.0, Color(0.16, 0.2, 0.26, 0.3))
	_back.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_deer() -> void:
	var still: bool = _still > 0.5
	var tex: Texture2D = _graze
	var f := 0
	if still:
		f = 0
	else:
		match _ds:
			D.WALK:
				tex = _walk
				f = int(_dt * WALK_FPS) % 12
			D.STOP:
				f = 2
			D.GRAZE:
				f = int(_dt / 0.55) % 2
			D.LOOK:
				f = 2
				for ft in _flick_at:
					if _dt >= float(ft) and _dt < float(ft) + 0.15:
						f = 3
	# 帧条朝右；往左时以格子中线水平翻转
	var cx := roundf(_dx) + GW * 0.5
	_deer_ci.draw_set_transform(Vector2(cx, DEER_Y), 0.0, Vector2(_dir if not still else -1.0, 1.0))
	_deer_ci.draw_texture_rect_region(tex, Rect2(Vector2(-GW * 0.5, -GH), Vector2(GW, GH)), Rect2(f * GW, 0, GW, GH))
	_deer_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_top() -> void:
	var ci := _top
	var o := _layer_off()
	# 贴地薄雾：只在蹄下一线（跟着角兽）
	ci.draw_set_transform(Vector2(_dx + 32.0, DEER_Y + 1.0), 0.0, Vector2(1.0, 0.2))
	ci.draw_circle(Vector2.ZERO, 30.0, Color(0.78, 0.83, 0.88, 0.12))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_texture(_front, o)
	var still: bool = _still > 0.5
	for i in SWAY.size():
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
	# 下落的雪块：5 帧散开（按已落的时间）
	for f in _falls:
		var fi: int = mini(int(float(f[2]) / 0.16), 4)
		var p: Vector2 = (f[0] as Vector2).round()
		ci.draw_texture_rect_region(_clump, Rect2(p - Vector2(12, 12), Vector2(24, 24)), Rect2(fi * 24, 0, 24, 24))
	# 落地雪雾：5 帧，底贴地
	for s in _splashes:
		var si: int = mini(int(float(s[1]) * SPLASH_FPS), 4)
		var sp: Vector2 = (s[0] as Vector2).round()
		ci.draw_texture_rect_region(_splash, Rect2(sp - Vector2(20, 22), Vector2(40, 24)), Rect2(si * 40, 0, 40, 24))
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

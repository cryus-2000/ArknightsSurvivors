extends Control
## 萨米标题页背景·暴风雪原（11-25 用户定方向 1；docs/396 §12）。title.gd 按主题清单 assets.title_bg_script 用它代替深海水母（title_deep.gd），
## 对外接口相同：paused / fade / corner 三个字段由 title.gd 每帧给；屏幕空间压暗（菜单衬底、暗角、开场黑幕、手机右下）沿用 title_deep_view.gdshader。
## 场景画进 640×360 的 SubViewport（1 美术像素 = 2 逻辑像素 = 1080p 的 3 屏幕像素，与萨米载入页同格），最多每秒 30 次，最近邻铺满屏幕。
## 11-25 用户定：画面整体静止（「屏幕是不要晃动的，只是偶尔树上的积雪会掉下来」）——没有视差、雪枝枯草不摆、雾不动。会动的只有：
##   · 每 3–6 秒从某根雪枝梢掉一小撮积雪，带少量雪粉飘散；掉落处的积雪先少一块（压成枝叶的深色），约 5 秒慢慢长回来；
##   · 空中零星落雪：很少、很慢；
##   · 角兽常驻中景雪面原地吃草：低头吃 / 嚼交替 → 偶尔抬头张望（其间甩一两下耳朵）→ 再低头。
## 图层（tools/sami_title_bake.py 烘焙，Gemini 出图 → 656×372、≤32 色）由后往前：远天山 far → 中雪原林线 mid → 角兽影子 → 角兽（title_deer.gdshader）
##   → 贴地薄雾（只盖蹄下）→ 雪枝枯草 front → 积雪缺口 / 抖落的雪 → 空中落雪。
## 角兽帧（deer_graze.png，4 帧横排、每格 64×64、朝右、脚底贴格底）：0 低头吃、1 低头嚼、2 抬头张望、3 抬头甩耳。
##   GCP（Vertex Gemini）用同一张底图局部重绘、只动头颈，身体后半与四蹄逐像素相同、一套调色板（tools/sami_title_bake.py graze_frames；11-25 用户：不交 Codex）。
## 减少动态效果：只画一次静帧（角兽停在低头吃草）。标题被别的界面整屏盖住时（paused）不再更新。

const HZ := 30.0
const GRID := Vector2i(640, 360)
const DIR := "res://themes/sami/ui/title/"
const LAYER := Vector2(656, 372)            # 图层尺寸（比屏幕大 16×12，居中裁）
const GW := 64                              # 角兽帧格
const GH := 64
const DEER_POS := Vector2(330.0, 289.0)     # 帧格左下角对应的屏幕点（脚底）：中景靠前的雪面，雪枝梢与前景枯草之间
const AIR_SNOW := 22                        # 空中落雪粒数
const AIR_SPEED := 6.0                      # 下落速度（美术像素 / 秒）
const SNOW_COL := Color(0.86, 0.89, 0.93)
## 雪枝枝梢（front 层坐标，美术像素）：积雪从这里掉
const TIPS := [Vector2(387, 117), Vector2(328, 122), Vector2(262, 168), Vector2(272, 235), Vector2(200, 318), Vector2(150, 92), Vector2(232, 60)]
const DROP_GAP := [3.0, 6.0]                # 两次掉雪的间隔
const REGROW := 5.0                         # 缺口长回来的秒数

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
var _deer: Texture2D
var _clock := 0.0
var _acc := 0.0
var _still := -1.0
var _rng := RandomNumberGenerator.new()
var _drop_next := 2.5
var _bits: Array = []         # 抖落的雪 / 雪粉：[pos, vel, life, max_life, size, alpha]
var _holes: Array = []        # 积雪缺口：[像素表 PackedVector2Array, 颜色 Color, 已过秒数]
var _tip_px: Array = []       # 每个枝梢附近的亮雪像素（层坐标）与那一带枝叶的深色：[PackedVector2Array, Color]
var _air: Array = []
var _deer_f := 0              # 当前帧
var _deer_state := 0          # 0 低头吃草、1 抬头张望
var _deer_t := 0.0            # 当前状态已过秒数
var _deer_len := 6.0          # 当前状态持续秒数
var _flick_at: Array = []     # 张望期间甩耳的时刻


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261125
	_far = load(DIR + "far.png")
	_mid = load(DIR + "mid.png")
	_front = load(DIR + "front.png")
	_deer = load(DIR + "deer_graze.png")
	_scan_tips()
	for i in AIR_SNOW:
		_air.append([_rng.randf() * GRID.x, _rng.randf() * GRID.y, _rng.randf_range(0.7, 1.3)])
	_deer_len = _rng.randf_range(5.0, 8.0)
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


## 每个枝梢附近（往上 / 左右 8 像素内）的亮雪像素：掉雪时这些像素先压成枝叶深色、再慢慢长回来
func _scan_tips() -> void:
	var img: Image = _front.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	for tp in TIPS:
		var snow := PackedVector2Array()
		var dark := Color(0, 0, 0, 0)
		var nd := 0
		for dy in range(-8, 4):
			for dx in range(-9, 4):
				var p := Vector2i(int(tp.x) + dx, int(tp.y) + dy)
				if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
					continue
				var c := img.get_pixelv(p)
				if c.a < 0.5:
					continue
				if c.get_luminance() > 0.62:
					snow.append(Vector2(p))
				elif c.get_luminance() < 0.35:
					dark += c
					nd += 1
		if nd > 0:
			dark /= float(nd)
		else:
			dark = Color(0.2, 0.26, 0.32)
		# 只取最上面一层（积雪是压在枝上的一层），最多 14 个像素
		if snow.size() > 14:
			var arr := Array(snow)
			arr.sort_custom(func(a, b): return a.y < b.y)
			snow = PackedVector2Array(arr.slice(0, 14))
		_tip_px.append([snow, Color(dark.r, dark.g, dark.b, 1.0)])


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


func _step(dt: float) -> void:
	# 掉雪
	if _clock >= _drop_next:
		_drop_next = _clock + _rng.randf_range(DROP_GAP[0], DROP_GAP[1])
		_drop_snow()
	var keep: Array = []
	for b in _bits:
		b[2] += dt
		var v: Vector2 = b[1] + Vector2(2.0, 34.0 * float(b[4])) * dt   # 雪块落得快，雪粉飘得慢
		v.x *= 1.0 - 0.6 * dt
		b[1] = v
		b[0] += v * dt
		if b[2] < b[3]:
			keep.append(b)
	_bits = keep
	var hk: Array = []
	for h in _holes:
		h[2] += dt
		if h[2] < REGROW:
			hk.append(h)
	_holes = hk
	# 角兽：低头吃草（吃 / 嚼每 0.55 秒换一帧）5–8 秒 → 抬头张望 2–3.5 秒（其间甩耳 1–2 下，每下 0.15 秒）→ 再低头
	_deer_t += dt
	if _deer_t >= _deer_len:
		_deer_t = 0.0
		_deer_state = 1 - _deer_state
		if _deer_state == 1:
			_deer_len = _rng.randf_range(2.0, 3.5)
			_flick_at = []
			for i in _rng.randi_range(1, 2):
				_flick_at.append(_rng.randf_range(0.5, _deer_len - 0.4))
		else:
			_deer_len = _rng.randf_range(5.0, 8.0)
	if _deer_state == 0:
		_deer_f = int(_deer_t / 0.55) % 2
	else:
		_deer_f = 2
		for ft in _flick_at:
			if _deer_t >= float(ft) and _deer_t < float(ft) + 0.15:
				_deer_f = 3


func _drop_snow() -> void:
	var i := _rng.randi() % TIPS.size()
	var base := _layer_off()
	var tp: Vector2 = TIPS[i] + base
	var px: PackedVector2Array = _tip_px[i][0] if i < _tip_px.size() else PackedVector2Array()
	if px.size() > 0:
		_holes.append([px, _tip_px[i][1], 0.0])
	# 雪块：几个 2 像素的块直落
	for k in _rng.randi_range(3, 5):
		_bits.append([tp + Vector2(_rng.randf_range(-4, 3), _rng.randf_range(-3, 1)), Vector2(_rng.randf_range(-2, 4), _rng.randf_range(4, 12)), 0.0, _rng.randf_range(2.2, 3.0), 2.0, 0.9])
	# 雪粉：1 像素，散开、飘得慢、淡
	for k in _rng.randi_range(6, 10):
		_bits.append([tp + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-4, 2)), Vector2(_rng.randf_range(-8, 10), _rng.randf_range(-3, 4)), 0.0, _rng.randf_range(1.6, 2.8), 1.0, 0.55])


func _layer_off() -> Vector2:
	return (-(LAYER - Vector2(GRID)) * 0.5).round()


func _draw_back() -> void:
	var o := _layer_off()
	_back.draw_texture(_far, o)
	_back.draw_texture(_mid, o)
	# 角兽脚下淡影（贴地）
	var g := DEER_POS + Vector2(20, 0)
	_back.draw_set_transform(g, 0.0, Vector2(1.0, 0.25))
	_back.draw_circle(Vector2.ZERO, 20.0, Color(0.16, 0.2, 0.26, 0.3))
	_back.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_deer() -> void:
	var f := 0 if _still > 0.5 else _deer_f
	_deer_ci.draw_texture_rect_region(_deer, Rect2(DEER_POS - Vector2(0, GH), Vector2(GW, GH)), Rect2(f * GW, 0, GW, GH))


func _draw_top() -> void:
	var ci := _top
	var o := _layer_off()
	# 贴地薄雾：只在蹄下一线，静止
	ci.draw_set_transform(DEER_POS + Vector2(22, 1), 0.0, Vector2(1.0, 0.2))
	ci.draw_circle(Vector2.ZERO, 30.0, Color(0.78, 0.83, 0.88, 0.12))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_texture(_front, o)
	# 积雪缺口：先整块压成枝叶深色，REGROW 秒内渐渐长回（越晚越淡）
	for h in _holes:
		var a: float = 1.0 - smoothstep(0.0, REGROW, float(h[2]))
		var c: Color = h[1]
		for p in h[0]:
			ci.draw_rect(Rect2(p + o, Vector2.ONE), Color(c.r, c.g, c.b, a))
	for b in _bits:
		var a2: float = (1.0 - float(b[2]) / float(b[3])) * float(b[5])
		ci.draw_rect(Rect2((b[0] as Vector2).round(), Vector2(b[4], b[4])), Color(SNOW_COL, a2))
	# 空中零星落雪：很少、很慢，略斜
	var tt := 0.0 if _still > 0.5 else _clock
	for s in _air:
		var k: float = s[2]
		var x := fposmod(float(s[0]) + AIR_SPEED * k * 0.3 * tt, float(GRID.x))
		var y := fposmod(float(s[1]) + AIR_SPEED * k * tt, float(GRID.y))
		ci.draw_rect(Rect2(Vector2(x, y).floor(), Vector2.ONE), Color(0.88, 0.91, 0.95, 0.6))

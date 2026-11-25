extends Control
## 萨米标题页背景·暴风雪原（11-25 用户定方向 1；docs/396 §12）。title.gd 在主题清单 ui.title_bg 存在时用它代替深海水母（title_deep.gd），
## 对外接口相同：paused / fade / corner 三个字段由 title.gd 每帧给；屏幕空间压暗（菜单衬底、暗角、开场黑幕、手机右下）沿用 title_deep_view.gdshader。
## 画法：场景画进 640×360 的 SubViewport（1 美术像素 = 2 逻辑像素 = 1080p 的 3 屏幕像素，与萨米载入页同格），最多每秒 30 次，最近邻铺满屏幕。
## 图层（tools/sami_title_bake.py 烘焙，Gemini 出图 → 656×372、≤32 色）：远天山 far → 中雪原林线 mid → 角兽 → 前景雪枝枯草 front；
##   视差：鼠标偏离屏幕中心时 far 0.15 / mid 0.4 / front 1.0（最大 ±6 美术像素），手机没有指针就不动；
##   前景轻晃 ±2 美术像素、周期 3.5 秒，每 8–12 秒雪枝抖落一小撮雪；三层落雪（远细慢 → 近大快，斜 20°）；两条低雾带向右横移。
## 角兽（deer_leap.png，6 帧横排、朝右、脚底贴格底）：进标题 3 秒后第一次，之后每 14–20 秒一次，从右侧雪脊后跃出、向左连跳 3 次没入林线雾中
##   （每跳 0.6 秒、6 帧，落地扬起雪尘）。帧条现在是 Gemini 试做占位，Codex 正式帧条同格式替换（Claude outputs/codex_brief_sami_title_deer_1125.md）。
## 减少动态效果：只画一次静帧（不出角兽）。标题被别的界面整屏盖住时（paused）不再更新。

const HZ := 30.0
const GRID := Vector2i(640, 360)
const DIR := "res://themes/sami/ui/title/"
const LAYER := Vector2(656, 372)            # 图层尺寸：比屏幕大出 16×12 给视差
const PAR := [0.15, 0.4, 1.0]               # 远 / 中 / 前景视差系数
const PAR_MAX := 6.0                        # 前景最大偏移（美术像素）
const FW := 96                              # 角兽帧格
const FH := 72
const FRAMES := 6
const HOP := 0.6                            # 每跳秒数
const HOPS := 3
const HOP_DX := 70.0                        # 每跳水平距离（美术像素，向左）
const DEER_X0 := 505.0                      # 起跳点（右侧雪脊后）
const DEER_Y0 := 236.0                      # 起跳点脚底
const DEER_Y1 := 224.0                      # 终点脚底（林线更远、更高）
const SNOW := [[70, 1.0, 9.0], [50, 1.0, 17.0], [26, 2.0, 32.0]]   # 三层落雪：粒数、像素大小、下落速度（美术像素 / 秒）
const SLANT := 0.36                         # 斜 20°：横向速度 = 下落速度 × tan20°
const FOG_COL := Color(0.78, 0.83, 0.88)

var paused := false
var fade := 0.0               # 开场黑幕 0–1（title.gd 每帧给）
var corner := 0.0             # 手机版式：右下压暗（集结出发挪到右下）
var _vp: SubViewport
var _scene: Node2D
var _view: TextureRect
var _far: Texture2D
var _mid: Texture2D
var _front: Texture2D
var _deer: Texture2D
var _clock := 0.0
var _acc := 0.0
var _still := -1.0
var _par := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _deer_next := 3.0
var _deer_t := -1.0
var _clump_next := 6.0
var _bits: Array = []         # 抖落的雪 / 落地雪尘：[pos, vel, life, max_life, size]
var _snow: Array = []         # 三层：每层 [[x0, y0, 速度系数]…]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261125
	_far = load(DIR + "far.png")
	_mid = load(DIR + "mid.png")
	_front = load(DIR + "front.png")
	_deer = load(DIR + "deer_leap.png")
	for layer in SNOW:
		var arr: Array = []
		for i in int(layer[0]):
			arr.append([_rng.randf() * GRID.x, _rng.randf() * GRID.y, _rng.randf_range(0.75, 1.25)])
		_snow.append(arr)
	_vp = SubViewport.new()
	_vp.size = GRID
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_scene = Node2D.new()
	_scene.draw.connect(_draw_scene)
	_vp.add_child(_scene)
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


func _process(delta: float) -> void:
	var vm := _view.material as ShaderMaterial
	vm.set_shader_parameter("fade", fade)
	vm.set_shader_parameter("br", corner)
	var still := 1.0 if Cfg.reduce_motion else 0.0
	if still != _still:
		_still = still
		_scene.queue_redraw()
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if paused or still > 0.5:
		return
	_clock += delta
	_acc += delta
	if _acc >= 1.0 / HZ - 0.002:
		_step(_acc)
		_acc = 0.0
		_scene.queue_redraw()
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _step(dt: float) -> void:
	# 视差：鼠标相对屏幕中心（触屏 / 手柄没有指针移动就停在 0）
	var vr := get_viewport_rect().size
	var m := Vector2.ZERO
	if vr.x > 0.0 and not Cfg.touch_device():
		m = (get_viewport().get_mouse_position() / vr - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_par = _par.lerp(-m * 2.0 * PAR_MAX, minf(1.0, dt * 3.0))
	# 角兽
	if _deer_t < 0.0 and _clock >= _deer_next:
		_deer_t = 0.0
	if _deer_t >= 0.0:
		var hop0 := int(_deer_t / HOP)
		_deer_t += dt
		var hop1 := int(_deer_t / HOP)
		if hop1 != hop0 and hop0 < HOPS:   # 每跳落地：雪尘
			var p := _deer_foot(float(hop1) * HOP - 0.001)
			for i in 7:
				_bits.append([p + Vector2(_rng.randf_range(-6, 6), 0), Vector2(_rng.randf_range(-14, 10), _rng.randf_range(-16, -6)), 0.0, _rng.randf_range(0.4, 0.7), 1.0])
		if _deer_t >= HOP * HOPS:
			_deer_t = -1.0
			_deer_next = _clock + _rng.randf_range(14.0, 20.0)
	# 雪枝抖落一小撮
	if _clock >= _clump_next:
		_clump_next = _clock + _rng.randf_range(8.0, 12.0)
		var c := Vector2(_rng.randf_range(210, 330), _rng.randf_range(96, 132))
		for i in 9:
			_bits.append([c + Vector2(_rng.randf_range(-5, 5), _rng.randf_range(-2, 2)), Vector2(_rng.randf_range(2, 10), _rng.randf_range(0, 8)), 0.0, _rng.randf_range(1.6, 2.4), 2.0 if i % 3 == 0 else 1.0])
	var keep: Array = []
	for b in _bits:
		b[2] += dt
		b[1] += Vector2(3.0, 38.0) * dt   # 重力 + 一点风
		b[0] += b[1] * dt
		if b[2] < b[3]:
			keep.append(b)
	_bits = keep


## 角兽脚底位置（中景坐标，未加视差）：第 i 跳从 DEER_X0 - i·HOP_DX 跳到下一点，脚底高度沿路线插值，空中按正弦抬起
func _deer_foot(t: float) -> Vector2:
	var u := clampf(t / (HOP * HOPS), 0.0, 1.0)
	var x := DEER_X0 - HOP_DX * HOPS * u
	var ph := fmod(t, HOP) / HOP
	var y := lerpf(DEER_Y0, DEER_Y1, u) - sin(ph * PI) * 14.0
	return Vector2(x, y)


func _layer_pos(i: int, extra := Vector2.ZERO) -> Vector2:
	return (-(LAYER - Vector2(GRID)) * 0.5 + _par * float(PAR[i]) + extra).round()


func _draw_scene() -> void:
	var ci := _scene
	var t := _clock
	var still: bool = _still > 0.5
	ci.draw_texture(_far, _layer_pos(0))
	_draw_snow(ci, 0, t, still)
	_draw_fog(ci, 214.0, 0.05, t, 0.6)
	var mp := _layer_pos(1)
	ci.draw_texture(_mid, mp)
	_draw_snow(ci, 1, t, still)
	if _deer_t >= 0.0 and not still:
		_draw_deer(ci, (_par * float(PAR[1])).round())
	_draw_fog(ci, 262.0, 0.07, t, 1.0)
	for b in _bits:
		var a: float = 1.0 - float(b[2]) / float(b[3])
		ci.draw_rect(Rect2((b[0] as Vector2).round(), Vector2(b[4], b[4])), Color(0.9, 0.93, 0.96, 0.85 * a))
	var sway := 0.0 if still else 2.0 * sin(t * TAU / 3.5)
	ci.draw_texture(_front, _layer_pos(2, Vector2(sway, 0.0)))
	_draw_snow(ci, 2, t, still)


func _draw_snow(ci: CanvasItem, layer: int, t: float, still: bool) -> void:
	var spec: Array = SNOW[layer]
	var sz: float = spec[1]
	var v: float = spec[2]
	var col := Color(0.88, 0.91, 0.95, 0.55 + 0.2 * layer)
	var off: Vector2 = _par * float(PAR[layer])
	for s in _snow[layer]:
		var k: float = s[2]
		var tt := 0.0 if still else t
		var x := fposmod(float(s[0]) + v * k * SLANT * tt + off.x, float(GRID.x))
		var y := fposmod(float(s[1]) + v * k * tt + off.y, float(GRID.y))
		ci.draw_rect(Rect2(Vector2(x, y).floor(), Vector2(sz, sz)), col)


## 低雾带：一串软圆团沿 y 排开、向右横移（约 8 美术像素 / 秒），在 SubViewport 里自然成像素块
func _draw_fog(ci: CanvasItem, y: float, a: float, t: float, spd: float) -> void:
	var span := float(GRID.x) + 240.0
	for i in 14:
		var h := float((i * 7919) % 997) / 997.0
		var x := fposmod(h * span + t * 8.0 * spd, span) - 120.0
		var r := 34.0 + 26.0 * float((i * 104729) % 13) / 13.0
		var yy := y + (h - 0.5) * 18.0
		ci.draw_set_transform(Vector2(x, yy), 0.0, Vector2(1.0, 0.34))
		ci.draw_circle(Vector2.ZERO, r, Color(FOG_COL, a))
		ci.draw_circle(Vector2.ZERO, r * 0.6, Color(FOG_COL, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_deer(ci: CanvasItem, base: Vector2) -> void:
	var t := _deer_t
	var foot := _deer_foot(t) + base
	var hop := int(t / HOP)
	var ph := fmod(t, HOP) / HOP
	var f := clampi(int(ph * FRAMES), 0, FRAMES - 1)
	var a := clampf(t / 0.25, 0.0, 1.0)                           # 雪脊后跃出：头 0.25 秒淡入
	if hop >= HOPS - 1:
		a *= 1.0 - clampf((ph - 0.35) / 0.65, 0.0, 1.0)         # 最后一跳没入林线雾中
	# 身后一团冷光
	ci.draw_circle(foot + Vector2(0, -30).round(), 30.0, Color(0.75, 0.9, 1.0, 0.07 * a))
	ci.draw_circle(foot + Vector2(0, -30).round(), 18.0, Color(0.8, 0.93, 1.0, 0.08 * a))
	# 帧条朝右；向左跑 → 水平翻转
	var p := foot.round()
	ci.draw_set_transform(p, 0.0, Vector2(-1.0, 1.0))
	ci.draw_texture_rect_region(_deer, Rect2(Vector2(-FW / 2.0, -FH), Vector2(FW, FH)), Rect2(f * FW, 0, FW, FH), Color(1, 1, 1, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

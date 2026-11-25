extends Control
## 萨米标题页背景·暴风雪原（11-25 用户定方向 1；docs/396 §12）。title.gd 按主题清单 assets.title_bg_script 用它代替深海水母（title_deep.gd），
## 对外接口相同：paused / fade / corner 三个字段由 title.gd 每帧给；屏幕空间压暗（菜单衬底、暗角、开场黑幕、手机右下）沿用 title_deep_view.gdshader。
## 场景画进 640×360 的 SubViewport（1 美术像素 = 2 逻辑像素 = 1080p 的 3 屏幕像素，与萨米载入页同格），最多每秒 30 次，最近邻铺满屏幕。
## 图层（tools/sami_title_bake.py 烘焙，Gemini 出图 → 656×372、≤32 色）由后往前：
##   _back  远天山 far → 远雪 → 远雾带 → 中雪原林线 mid → 中雪 → 角兽影子 / 冷光
##   _deer  角兽（title_deer.gdshader：乘中景色调、亮度封顶、混大气色——融进中景景深）
##   _haze  贴地雾带（挡住角兽腿脚）→ 雪粉 → 近雾带
##   _front 雪枝 + 枯草：逐帧摆动（front_sway.png 6 帧一个来回，帧间交叉淡入；离线在 4 倍分辨率上以枝根为锚平滑形变后
##          各自像素化、共用调色板——11-25 第二次退回：着色器逐像素位移像扫描仪）；平时一个来回 5 秒，阵风时加快
##   _top   枝梢抖落的雪 → 近雪
## 视差：鼠标偏离屏幕中心时 far 0.15 / mid 0.4（林线、雪原、角兽、贴地雾同速）/ 近雾 0.7 / front 1.0（最大 ±6 美术像素），触屏不动。
## 角兽（deer_leap.png，6 帧横排、每格 96×64、身高 52、朝右、脚底贴格底）：进标题 4 秒后第一次，之后每 8–10 秒一次（一段连跳 1.8 秒），
##   沿中景雪原的雪面（雪脊脚下，不上岩石）向左连跳 3 次没入林线雾中（每跳 0.6 秒、6 帧，起跳 / 落地踢起雪粉，脚下有贴地影子）。帧条现为 Gemini 试做占位，
##   Codex 正式帧条同格式替换（Claude outputs/codex_brief_sami_title_deer_1125.md）。
## 减少动态效果：只画一次静帧（不出角兽、枝不动）。标题被别的界面整屏盖住时（paused）不再更新。

const HZ := 30.0
const GRID := Vector2i(640, 360)
const DIR := "res://themes/sami/ui/title/"
const LAYER := Vector2(656, 372)            # 图层尺寸：比屏幕大出 16×12 给视差
const PAR := [0.15, 0.4, 1.0]               # 远 / 中 / 前景视差系数
const PAR_MAX := 6.0                        # 前景最大偏移（美术像素）
const FW := 96                              # 角兽帧格
const FH := 64
const FRAMES := 6
const HOP := 0.6                            # 每跳秒数
const HOPS := 3
const HOP_DX := 52.0                        # 每跳水平距离（美术像素，向左）
const HOP_H := 13.0                         # 每跳腾空高度
const DEER_X0 := 420.0                      # 起跳点；路线 420→264 在中景靠前的雪面上（雪脊与前景枯草之间），落在雪枝梢（右缘 ~190）与枯草（左缘 ~455）之间的空当，角兽不从前景物件后面穿出来
const DEER_Y0 := 290.0                      # 起跳点脚底（屏幕坐标，未加视差）：下方雪原，枯草雪丘上沿之上
const DEER_Y1 := 286.0                      # 终点脚底（略远）
const FOG_PAR := [0.25, 0.4, 0.7]           # 三条雾带的视差：远雾 / 贴地雾（与中景同速）/ 近雾
const SWAY_CYCLE := 5.0                     # 雪枝一个来回的秒数（阵风时缩到约 2.3 秒）
const SNOW := [[70, 1.0, 9.0], [50, 1.0, 17.0], [26, 2.0, 32.0]]   # 三层落雪：粒数、像素大小、下落速度（美术像素 / 秒）
const SLANT := 0.36                         # 斜 20°：横向速度 = 下落速度 × tan20°
const FOG_COL := Color(0.78, 0.83, 0.88)
const SNOW_COL := Color(0.86, 0.89, 0.93)
## 雪枝枝梢（front 层坐标，美术像素）：抖雪从这里落
const TIPS := [Vector2(387, 117), Vector2(328, 122), Vector2(262, 168), Vector2(272, 235), Vector2(200, 318)]

var paused := false
var fade := 0.0               # 开场黑幕 0–1（title.gd 每帧给）
var corner := 0.0             # 手机版式：右下压暗（集结出发挪到右下）
var _vp: SubViewport
var _back: Node2D
var _deer_ci: Node2D
var _haze: Node2D
var _front: Node2D
var _sway: Texture2D
var _sway_rect := Rect2(0, 0, 656, 372)
var _sway_n := 6
var _sway_ph := 0.0
var _top: Node2D
var _view: TextureRect
var _deer_mat: ShaderMaterial
var _far: Texture2D
var _mid: Texture2D
var _deer: Texture2D
var _clock := 0.0
var _acc := 0.0
var _still := -1.0
var _par := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _deer_next := 4.0   # 标题开场黑幕约 1.2 秒，等它完全亮起再出
var _deer_t := -1.0
var _gust := 0.0              # 阵风 0–1：起 0.6 秒、落 2.2 秒
var _gust_t := -1.0
var _gust_next := 5.0
var _drop_next := 9.0
var _bits: Array = []         # 抖落的雪 / 雪粉：[pos, vel, life, max_life, size, color_k]
var _snow: Array = []         # 三层：每层 [[x0, y0, 速度系数]…]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 20261125
	_far = load(DIR + "far.png")
	_mid = load(DIR + "mid.png")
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
	_back = Node2D.new()
	_back.draw.connect(_draw_back)
	_vp.add_child(_back)
	_deer_ci = Node2D.new()
	_deer_mat = ShaderMaterial.new()
	_deer_mat.shader = load("res://themes/sami/ui/title_deer.gdshader")
	_deer_ci.material = _deer_mat
	_deer_ci.draw.connect(_draw_deer)
	_vp.add_child(_deer_ci)
	_haze = Node2D.new()
	_haze.draw.connect(_draw_haze)
	_vp.add_child(_haze)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	_vp.add_child(_front)
	_sway = load(DIR + "front_sway.png")
	var jf := FileAccess.open(DIR + "front_sway.json", FileAccess.READ)
	if jf != null:
		var j: Dictionary = JSON.parse_string(jf.get_as_text())
		var r: Array = j.get("rect", [0, 0, 656, 372])
		_sway_rect = Rect2(r[0], r[1], r[2], r[3])
		_sway_n = int(j.get("n", 6))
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
	_apply()


func _process(delta: float) -> void:
	var vm := _view.material as ShaderMaterial
	vm.set_shader_parameter("fade", fade)
	vm.set_shader_parameter("br", corner)
	var still := 1.0 if Cfg.reduce_motion else 0.0
	if still != _still:
		_still = still
		_apply()
	if paused or still > 0.5:
		return
	_clock += delta
	_acc += delta
	if _acc >= 1.0 / HZ - 0.002:
		_step(_acc)
		_acc = 0.0
		_apply()


func _apply() -> void:
	for ci in [_back, _deer_ci, _haze, _front, _top]:
		(ci as CanvasItem).queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _step(dt: float) -> void:
	# 视差：鼠标相对屏幕中心（触屏 / 手柄没有指针移动就停在 0）
	var vr := get_viewport_rect().size
	var m := Vector2.ZERO
	if vr.x > 0.0 and not Cfg.touch_device():
		m = (get_viewport().get_mouse_position() / vr - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_par = _par.lerp(-m * 2.0 * PAR_MAX, minf(1.0, dt * 3.0))
	# 雪枝逐帧：平时一个来回 SWAY_CYCLE 秒，阵风时最多快 1.2 倍
	_sway_ph = fmod(_sway_ph + dt / SWAY_CYCLE * (1.0 + 1.2 * _gust), 1.0)
	# 阵风：每 6–14 秒一阵，起 0.6 秒、落 2.2 秒；阵风顶点时枝梢抖落积雪
	if _gust_t < 0.0 and _clock >= _gust_next:
		_gust_t = 0.0
	if _gust_t >= 0.0:
		_gust_t += dt
		_gust = smoothstep(0.0, 0.6, _gust_t) if _gust_t < 0.6 else 1.0 - smoothstep(0.6, 2.8, _gust_t)
		if _gust_t >= 0.6 and _gust_t - dt < 0.6 and _rng.randf() < 0.75:
			_drop_snow()
		if _gust_t >= 2.8:
			_gust_t = -1.0
			_gust = 0.0
			_gust_next = _clock + _rng.randf_range(6.0, 14.0)
	if _clock >= _drop_next:   # 无风时也偶尔掉一小撮
		_drop_next = _clock + _rng.randf_range(10.0, 16.0)
		_drop_snow()
	# 角兽
	if _deer_t < 0.0 and _clock >= _deer_next:
		_deer_t = 0.0
		_kick(_deer_ground(0.0), 6, 0.7)
	if _deer_t >= 0.0:
		var hop0 := int(_deer_t / HOP)
		_deer_t += dt
		var hop1 := int(_deer_t / HOP)
		if hop1 != hop0 and hop0 < HOPS:   # 每跳落地：踢起雪粉（最后一跳在雾里，少一点）
			_kick(_deer_ground(float(hop1) * HOP - 0.001), 16 if hop1 < HOPS else 8, 1.2)
		if _deer_t >= HOP * HOPS:
			_deer_t = -1.0
			_deer_next = _clock + _rng.randf_range(8.0, 10.0)   # 11-25：每次停留标题页都能看到几次
	var keep: Array = []
	for b in _bits:
		b[2] += dt
		b[1] += Vector2(4.0, 30.0) * dt   # 重力 + 一点风
		b[0] += b[1] * dt
		if b[2] < b[3]:
			keep.append(b)
	_bits = keep


func _drop_snow() -> void:
	var tip: Vector2 = TIPS[_rng.randi() % TIPS.size()] + _layer_pos(2)
	for i in _rng.randi_range(6, 10):
		_bits.append([tip + Vector2(_rng.randf_range(-4, 4), _rng.randf_range(-2, 2)), Vector2(_rng.randf_range(0, 8), _rng.randf_range(2, 10)), 0.0, _rng.randf_range(1.6, 2.6), 2.0 if i % 3 == 0 else 1.0, 1.0])


## 雪粉：贴地向后（右）上扬、很快落下，颜色比雪略灰（在中景里）
func _kick(p: Vector2, n: int, k: float) -> void:
	for i in n:
		_bits.append([p + Vector2(_rng.randf_range(-5, 7), _rng.randf_range(-1, 0)), Vector2(_rng.randf_range(4, 26), _rng.randf_range(-20, -6)) * k, 0.0, _rng.randf_range(0.35, 0.8), 1.0, 0.82])


## 角兽脚下地面（屏幕坐标，含中景视差）：路线从雪脊前到林线脚下，越往左越远（越高）
func _deer_ground(t: float) -> Vector2:
	var u := clampf(t / (HOP * HOPS), 0.0, 1.0)
	return Vector2(DEER_X0 - HOP_DX * HOPS * u, lerpf(DEER_Y0, DEER_Y1, u)) + _par * float(PAR[1])


func _deer_lift(t: float) -> float:
	return sin(fmod(t, HOP) / HOP * PI) * HOP_H


func _deer_alpha(t: float) -> float:
	var ph := fmod(t, HOP) / HOP
	var a := clampf(t / 0.2, 0.0, 1.0)                                   # 头 0.2 秒淡入
	if int(t / HOP) >= HOPS - 1:
		a *= 1.0 - clampf((ph - 0.6) / 0.4, 0.0, 1.0)                    # 最后一跳的后半段才没入雾中：整段连跳都看得清
	return a


func _layer_pos(i: int, extra := Vector2.ZERO) -> Vector2:
	return (-(LAYER - Vector2(GRID)) * 0.5 + _par * float(PAR[i]) + extra).round()


func _draw_back() -> void:
	var ci := _back
	var t := _clock
	var still: bool = _still > 0.5
	ci.draw_texture(_far, _layer_pos(0))
	_draw_snow(ci, 0, t, still)
	_draw_fog(ci, 214.0 + _par.y * float(FOG_PAR[0]), 0.05, t, 0.6, 14, 34.0, _par.x * float(FOG_PAR[0]))
	ci.draw_texture(_mid, _layer_pos(1))
	_draw_snow(ci, 1, t, still)
	if _deer_t >= 0.0 and not still:
		var g := _deer_ground(_deer_t).round()
		var h := _deer_lift(_deer_t)
		var a := _deer_alpha(_deer_t)
		var k := 1.0 - 0.45 * h / HOP_H   # 腾空时影子变小变淡
		ci.draw_set_transform(g + Vector2(1, 0), 0.0, Vector2(1.0, 0.28))
		ci.draw_circle(Vector2.ZERO, 17.0 * k, Color(0.16, 0.2, 0.26, 0.34 * k * a))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ci.draw_circle(g + Vector2(0, -26 - h).round(), 26.0, Color(0.74, 0.88, 0.97, 0.05 * a))   # 微弱冷光（不比 Logo 亮）
		ci.draw_circle(g + Vector2(0, -26 - h).round(), 16.0, Color(0.78, 0.9, 0.98, 0.05 * a))


func _draw_deer() -> void:
	if _deer_t < 0.0 or _still > 0.5:
		return
	var t := _deer_t
	var g := _deer_ground(t)
	var p := (g - Vector2(0, _deer_lift(t))).round()
	var f := clampi(int(fmod(t, HOP) / HOP * FRAMES), 0, FRAMES - 1)
	var u := clampf(t / (HOP * HOPS), 0.0, 1.0)
	_deer_mat.set_shader_parameter("haze_amt", lerpf(0.04, 0.1, u))   # 中景靠前：大气透视很轻，往左略远
	# 帧条朝右；向左跑 → 水平翻转
	_deer_ci.draw_set_transform(p, 0.0, Vector2(-1.0, 1.0))
	_deer_ci.draw_texture_rect_region(_deer, Rect2(Vector2(-FW / 2.0, -FH), Vector2(FW, FH)), Rect2(f * FW, 0, FW, FH), Color(1, 1, 1, _deer_alpha(t)))
	_deer_ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_haze() -> void:
	var t := _clock
	# 贴地雾带：在角兽脚下那一线，挡住腿脚（越往左越浓）
	_draw_fog(_haze, DEER_Y1 + 1.0 + _par.y * float(FOG_PAR[1]), 0.11, t, 0.8, 18, 15.0, _par.x * float(FOG_PAR[1]))   # 只盖腿部和脚下
	_draw_bits(_haze, false)
	_draw_fog(_haze, 290.0 + _par.y * float(FOG_PAR[2]), 0.07, t, 1.0, 14, 34.0, _par.x * float(FOG_PAR[2]))


## 前景雪枝 / 枯草：第 k 帧打底，下一帧按相位小数交叉淡入
func _draw_front() -> void:
	var p := _layer_pos(2) + _sway_rect.position
	var w := _sway_rect.size.x
	var still: bool = _still > 0.5
	var f := 0.0 if still else _sway_ph * float(_sway_n)
	var k := int(f) % _sway_n
	var k2 := (k + 1) % _sway_n
	var fr := f - floorf(f)
	_front.draw_texture_rect_region(_sway, Rect2(p, _sway_rect.size), Rect2(k * w, 0, w, _sway_rect.size.y))
	if fr > 0.02:
		_front.draw_texture_rect_region(_sway, Rect2(p, _sway_rect.size), Rect2(k2 * w, 0, w, _sway_rect.size.y), Color(1, 1, 1, fr))


func _draw_top() -> void:
	_draw_bits(_top, true)
	_draw_snow(_top, 2, _clock, _still > 0.5)


## 雪点：front = true 画枝梢抖落的雪（在雪枝前面），false 画角兽踢起的雪粉（在中景）
func _draw_bits(ci: CanvasItem, front: bool) -> void:
	for b in _bits:
		if (float(b[5]) >= 0.99) != front:
			continue
		var a: float = 1.0 - float(b[2]) / float(b[3])
		var c: Color = SNOW_COL * float(b[5])
		ci_rect(ci, b[0], b[4], Color(c.r, c.g, c.b, 0.85 * a))


func ci_rect(ci: CanvasItem, p: Vector2, s: float, c: Color) -> void:
	ci.draw_rect(Rect2(p.round(), Vector2(s, s)), c)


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


## 低雾带：一串压扁的软圆团沿 y 排开、向右横移（约 8 美术像素 / 秒），在 SubViewport 里自然成像素块
func _draw_fog(ci: CanvasItem, y: float, a: float, t: float, spd: float, n: int, r0: float, px := 0.0) -> void:
	var span := float(GRID.x) + 240.0
	for i in n:
		var h := float((i * 7919) % 997) / 997.0
		var x := fposmod(h * span + t * 8.0 * spd, span) - 120.0 + px
		var r := r0 + r0 * 0.75 * float((i * 104729) % 13) / 13.0
		var yy := y + (h - 0.5) * r0 * 0.5
		ci.draw_set_transform(Vector2(x, yy), 0.0, Vector2(1.0, 0.34))
		ci.draw_circle(Vector2.ZERO, r, Color(FOG_COL, a))
		ci.draw_circle(Vector2.ZERO, r * 0.6, Color(FOG_COL, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

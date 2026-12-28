extends Control
## 水月标题页背景·蓝眼泪（用户 12-28 选定「夜潮海岸」并要求浪改成蓝眼泪，docs/460；之前的深海水母见 docs/67 §13）。
## 场景着色器（shaders/title_deep.gdshader）画进 428×240 的 SubViewport（1 美术像素 = 3 逻辑像素），最多每秒更新 30 次；
## 这里把它最近邻铺满屏幕（保持比例裁切），叠屏幕空间压暗（title_deep_view.gdshader）。
## 减少动态效果：只画一次静帧。标题被别的界面整屏盖住时（paused）不再更新。素材由 tools/title_bg_bake.py 烘焙。
## 同目录的 bg / jelly_* / jglow_* 是载入页（screens/loading_screen.gd、网页 loader）在用。

const HZ := 30.0
const GRID := Vector2i(428, 240)
const DIR := "res://art/ui/title_deep/"
const FOCUS := Vector2(0.72, 0.5)   # 窗口比例不是 16:9 要裁掉一截时，围着这一点裁（灯塔和它前面的浪）
var paused := false
var fade := 0.0               # 开场黑幕 0–1（title.gd 每帧给）
var corner := 0.0             # 手机版式：右下压暗（集结出发挪到右下）
var _vp: SubViewport
var _mat: ShaderMaterial
var _view: TextureRect
var _clock := 0.0
var _acc := 0.0
var _still := -1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.size = GRID
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	var rect := ColorRect.new()
	rect.size = Vector2(GRID)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/title_deep.gdshader")
	for k in ["base", "mask", "zone"]:
		_mat.set_shader_parameter(k, load(DIR + "tears_%s.png" % k))
	rect.material = _mat
	_vp.add_child(rect)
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


func _fit() -> void:
	cover(_view, size, Vector2(GRID), FOCUS if size.x > size.y * 0.8 else Vector2(0.80, FOCUS.y))   # 竖屏只露得出一窄条：对准灯塔


## 按比例放大到盖满 area，多出来的裁掉；裁的时候让 focus（画面里的位置，0–1）尽量留在中间。返回放大倍数
static func cover(view: Control, area: Vector2, grid: Vector2, focus: Vector2) -> float:
	var k := maxf(maxf(area.x / grid.x, area.y / grid.y), 0.001)
	view.size = grid * k
	view.position = (area * 0.5 - focus * view.size).clamp(area - view.size, Vector2.ZERO)
	(view.material as ShaderMaterial).set_shader_parameter("tall", 1.0 if area.x < area.y * 0.8 else 0.0)
	return k


func _process(delta: float) -> void:
	var vm := _view.material as ShaderMaterial
	vm.set_shader_parameter("fade", fade)
	vm.set_shader_parameter("br", corner)
	var still := 1.0 if Cfg.reduce_motion else 0.0
	if still != _still:
		_still = still
		_mat.set_shader_parameter("still", still)
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if paused or still > 0.5:
		return
	_clock += delta
	_acc += delta
	if _acc >= 1.0 / HZ - 0.002:
		_acc = 0.0
		_mat.set_shader_parameter("time", fmod(_clock, 7200.0))   # 两小时取一次模，长挂机浮点精度不变差
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

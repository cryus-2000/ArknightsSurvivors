extends Control
## 页面切换的短潮色遮罩；只管理展示与输入锁，不持有玩法状态。
const UI = preload("res://scripts/ui.gd")
var busy := false
var opacity := 0.0
var tween: Tween
var slash := -1.0   # 斜切黑带进度 0–1（图鉴 C4' 打开，docs/58 §11.2）；< 0 = 不在斜切
## 扫线切换（11-05 用户「页面切换可以加一下」；同日嫌快门「有点奇怪」，选「轻量扫线」）：旧页压暗 0.1 秒 → 换页 →
## 一道白细线带淡青拖尾从左扫到右（0.32 秒，缓出），扫过的地方暗幕退去、没扫到的仍暗着。
## shut：压暗段 0–1 = 暗幕浓度；opening 段 shut 1 → 0 = 扫线还剩多少没走（1 = 刚开始）。减少动态效果退回原来的短压暗
var shut := -1.0
var opening := false
## 三角格铺开（危机合约通道，docs/62 §3.26 / docs/425 §10.3）：整屏按三角格切开，以入口为圆心由近到远逐格翻出（信号红前缘 → 炭黑），
## 盖满换页，再同样由近到远逐格收走露出合约主页。tri：0–1 盖上、1–2 揭开；< 0 = 不在三角转场
var tri := -1.0
var tri_o := Vector2.ZERO
var tri_in := false   # 反向（12-15 返回用）：由远到近逐格盖上、再由远到近收走，收拢到 tri_o（返回按钮）

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(false)

func switch_page(change: Callable) -> void:
	if busy:
		return
	_lock()
	if not Cfg.reduce_motion:
		opening = false
		tween = create_tween()
		tween.tween_method(_set_shut, 0.0, 1.0, 0.1).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(change)
		tween.tween_callback(func(): opening = true)
		tween.tween_method(_set_shut, 1.0, 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func():
			shut = -1.0
			opening = false
			queue_redraw()
			_unlock())
		return
	tween = create_tween()
	tween.tween_method(_set_opacity, 0.0, 1.0, 0.13).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(change)
	tween.tween_method(_set_opacity, 1.0, 0.0, 0.20).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_unlock)

## 斜切转场（图鉴 C4'）：600 ms ease-in-out，黑色平行四边形带（前缘 26 px 警示黄）从左扫过，过半那一帧换页，再扫出。
## 「减少动态效果」时退回普通的短压暗切换
func switch_slash(change: Callable) -> void:
	if busy:
		return
	if Cfg.reduce_motion:
		switch_page(change)
		return
	_lock()
	slash = 0.0
	tween = create_tween()
	tween.tween_method(_set_slash, 0.0, 0.5, 0.3)
	tween.tween_callback(change)
	tween.tween_method(_set_slash, 0.5, 1.0, 0.3)
	tween.tween_callback(func():
		slash = -1.0
		queue_redraw()
		_unlock())

## 三角格转场：0.3 秒盖上（out_cubic）→ 换页 → 0.32 秒揭开；减少动态效果退回普通切换。
## inward = 反向（合约通道内「返回」，12-15）：格子从远处向 origin 收拢。转场中任意键 / 点击把剩下的部分 4 倍速放完（不吞成空按）
func switch_tri(origin: Vector2, change: Callable, inward := false) -> void:
	if busy:
		return
	if Cfg.reduce_motion:
		switch_page(change)
		return
	_lock()
	tri_o = origin
	tri_in = inward
	tri = 0.0
	tween = create_tween()
	tween.tween_method(_set_tri, 0.0, 1.0, 0.3)
	tween.tween_callback(change)
	tween.tween_method(_set_tri, 1.0, 2.0, 0.32)
	tween.tween_callback(func():
		tri = -1.0
		queue_redraw()
		_unlock())


func _set_tri(v: float) -> void:
	tri = v
	queue_redraw()


const TRI_H := 60.0
const TRI_INK := Color(0.071, 0.071, 0.078)   # 合约炭黑 #121214（contract_ui.BG）
const TRI_RED := Color(0.784, 0.157, 0.176)
const TRI_RED_HI := Color(0.925, 0.29, 0.275)


func _draw_tri() -> void:
	var h := TRI_H
	var tw := h * 1.1547   # 正三角边长
	var cover := tri <= 1.0
	var e := tri if cover else tri - 1.0
	var maxd := 0.0
	for cnr in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		maxd = maxf(maxd, tri_o.distance_to(cnr))
	maxd = maxf(maxd, 1.0)
	var rows := int(ceil(size.y / h)) + 1
	var cols := int(ceil(size.x / (tw * 0.5))) + 2
	for ry in rows:
		var y0 := ry * h
		for cx in range(-1, cols):
			var up := (cx + ry) % 2 == 0
			var x0 := cx * tw * 0.5
			var a := Vector2(x0, y0 + h) if up else Vector2(x0, y0)
			var b := Vector2(x0 + tw, y0 + h) if up else Vector2(x0 + tw, y0)
			var c := Vector2(x0 + tw * 0.5, y0) if up else Vector2(x0 + tw * 0.5, y0 + h)
			var ctr := (a + b + c) / 3.0
			var dn := ctr.distance_to(tri_o) / maxd
			var dl := (1.0 - dn if tri_in else dn) * 0.55
			var q := clampf((e - dl) / 0.45, 0.0, 1.0)
			q = floorf(q * 3.0) / 3.0   # 三档硬切（像素风 steps(3)）
			if not cover:
				q = 1.0 - q
			if q <= 0.0:
				continue
			var col := TRI_INK if q >= 1.0 else (TRI_RED_HI if q < 0.5 else TRI_RED)
			draw_colored_polygon(PackedVector2Array([ctr + (a - ctr) * q, ctr + (b - ctr) * q, ctr + (c - ctr) * q]), col)


func _set_slash(v: float) -> void:
	slash = v
	queue_redraw()

func reveal_page() -> void:
	if busy:
		return
	_lock()
	if not Cfg.reduce_motion:   # 只打开段（从合拢处分开）
		opening = true
		_set_shut(1.0)
		tween = create_tween()
		tween.tween_method(_set_shut, 1.0, 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func():
			shut = -1.0
			opening = false
			queue_redraw()
			_unlock())
		return
	_set_opacity(0.65)
	tween = create_tween()
	tween.tween_method(_set_opacity, 0.65, 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_unlock)

func _lock() -> void:
	busy = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_input(true)

func _unlock() -> void:
	busy = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(false)

func _input(event: InputEvent) -> void:
	if busy:
		get_viewport().set_input_as_handled()
		if tri >= 0.0 and tween != null and tween.is_valid() and event.is_pressed() and not event.is_echo() \
				and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch):
			tween.set_speed_scale(4.0)   # 三角格转场可被按键催完（docs/62 §3.26）

func _set_shut(v: float) -> void:
	shut = v
	queue_redraw()


func _set_opacity(value: float) -> void:
	opacity = value
	queue_redraw()

func _draw() -> void:
	if tri >= 0.0:
		_draw_tri()
		return
	if slash >= 0.0:
		_draw_slash()
		return
	if shut >= 0.0:
		_draw_shutter()
		return
	if opacity <= 0.0:
		return
	var ink: Color = UI.BG2
	ink.a = opacity
	draw_rect(Rect2(Vector2.ZERO, size), ink)
	var tide: Color = UI.CYAN
	tide.a = opacity * 0.25
	draw_rect(Rect2(0, size.y * 0.5, size.x * opacity, 2), tide)

func _draw_slash() -> void:
	var w := size.x
	var h := size.y
	var t := UI.ease_io(slash)
	var span := w + h + 400.0
	var ink := UI.C_D_BG
	if t < 0.5:
		var lead := -h - 200.0 + span * t * 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(-h - 400.0, 0), Vector2(lead + h, 0), Vector2(lead, h), Vector2(-h - 400.0, h)]), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(lead + h, 0), Vector2(lead + h + 26.0, 0), Vector2(lead + 26.0, h), Vector2(lead, h)]), UI.C_ACC)
	else:
		var lead2 := -h - 200.0 + span * (t - 0.5) * 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(lead2 + h, 0), Vector2(w + h + 400.0, 0), Vector2(w + h + 400.0, h), Vector2(lead2, h)]), ink)
		draw_colored_polygon(PackedVector2Array([Vector2(lead2 + h - 26.0, 0), Vector2(lead2 + h, 0), Vector2(lead2, h), Vector2(lead2 - 26.0, h)]), UI.C_ACC)


func _draw_shutter() -> void:
	var w := size.x
	var h := size.y
	var ink: Color = UI.BG2
	if not opening:   # 压暗段
		draw_rect(Rect2(Vector2.ZERO, size), Color(ink, 0.82 * shut))
		return
	var e: float = 1.0 - shut   # 扫线走了多少（0 → 1）
	var x: float = w * e
	draw_rect(Rect2(x, 0, w - x, h), Color(ink, 0.82))   # 没扫到的仍暗
	draw_rect(Rect2(0, 0, x, h), Color(ink, 0.82 * clampf(1.0 - e * 2.5, 0.0, 1.0)))   # 扫过的很快退去
	if e > 0.0 and e < 1.0:
		var cyan: Color = UI.CYAN
		draw_rect(Rect2(x - 48.0, 0, 48.0, h), Color(cyan, 0.06))   # 淡青拖尾
		draw_rect(Rect2(x - 14.0, 0, 14.0, h), Color(cyan, 0.08))
		draw_rect(Rect2(x - 1.0, 0, 1.0, h), Color(1, 1, 1, 0.85))   # 白细线

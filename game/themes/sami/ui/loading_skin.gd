extends RefCounted
## 萨米主题的进局载入页（用户 11-25：一主题一 Toy，启动 / 载入按 build.json 的主题各一套，萨米单独一套）。
## loading_screen.gd 在主题清单 ui.loading_skin 存在时整块交给这里画（水月照旧深海水母「潮汐航标」）。
## 画面：底图 loading_bg.png（11-25 用户定方向 B：雪原 + 远处发光角兽；Gemini 出图 → 640×360 美术像素、32 色，
##   16:9 下 1 美术像素 = 2 逻辑像素 = 1080p 的 3 屏幕像素，整数倍、最近邻；docs/396 §11）+ 底部压暗渐变（进度 / 提示读得清）+ 斜落的雪；
## 进度 = 雪原上一道霜线从左往右结成，前端一枚菱形航标（密文板的切角菱形），百分比 / 阶段照旧在下面一行；提示走 loading_tips.gd tips()。
## 「减少动态效果」：雪与极光不动。

const UI = preload("res://scripts/ui.gd")
const UM = preload("res://scripts/ui_motion.gd")

const SKY0 := Color(0.07, 0.09, 0.12)
const SKY1 := Color(0.13, 0.16, 0.2)
const RIDGE_FAR := Color(0.17, 0.2, 0.24)
const RIDGE_NEAR := Color(0.1, 0.12, 0.15)
const SNOW_FIELD := Color(0.2, 0.23, 0.27)
const INK := Color(0.86, 0.9, 0.92)
const SUBC := Color(0.62, 0.68, 0.72)
const FROST := Color(0.88, 0.92, 0.95)
const AURORA := Color(0.44, 0.27, 0.76)

var _ridges := {}
var _bg: TextureRect = null   # 底图挂成载入页的子节点、画在父节点之后面（show_behind_parent）：只有它用最近邻，标志 / 文字不受影响


func _ridge(seed: int, n: int, amp: float) -> PackedFloat32Array:
	if _ridges.has(seed):
		return _ridges[seed]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := PackedFloat32Array()
	var v := 0.0
	for i in n + 1:
		v = clampf(v + rng.randf_range(-0.28, 0.28), -1.0, 1.0)
		out.append(v * amp + (amp * 0.6 if i % 7 == 3 else 0.0) * rng.randf())
	_ridges[seed] = out
	return out


func _draw_ridge(ci: CanvasItem, vs: Vector2, base_y: float, seed: int, amp: float, col: Color, a: float) -> void:
	var n := 48
	var h := _ridge(seed, n, amp)
	var pts := PackedVector2Array()
	for i in n + 1:
		pts.append(Vector2(vs.x * i / float(n), base_y - h[i]))
	pts.append(Vector2(vs.x, vs.y))
	pts.append(Vector2(0, vs.y))
	var c := col
	c.a *= a
	ci.draw_colored_polygon(pts, c)
	# 雪线：脊线上一道浅色
	var top := PackedVector2Array()
	for i in n + 1:
		top.append(Vector2(vs.x * i / float(n), base_y - h[i]))
	ci.draw_polyline(top, Color(0.8, 0.85, 0.9, 0.18 * a), 1.0)


func draw(ls, vs: Vector2, a: float, k: float, tip: String, ta: float) -> void:
	var ci: CanvasItem = ls
	var rm: bool = Cfg.reduce_motion
	var t: float = ls.t
	_bg_node(ls, a)
	_bottom_shade(ci, vs, a)
	_draw_snow(ci, vs, a, k, t, rm)
	_draw_ui(ls, ci, vs, a, k, tip, ta, t, rm)


## 底图：铺满（等比、裁边），最近邻
func _bg_node(ls, a: float) -> void:
	if _bg == null or not is_instance_valid(_bg):
		_bg = TextureRect.new()
		_bg.texture = load("res://themes/sami/ui/loading_bg.png")
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg.show_behind_parent = true
		_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ls.add_child.call_deferred(_bg)   # 在 _draw 里建，挂树延后一帧
	_bg.modulate = Color(1, 1, 1, a)


## 底部 30% 渐暗（进度霜线与 TIPS 压在上面）；左上一角轻压给标志行
func _bottom_shade(ci: CanvasItem, vs: Vector2, a: float) -> void:
	var y0 := vs.y * 0.66
	var c0 := Color(SKY0, 0.0)
	var c1 := Color(SKY0, 0.78 * a)
	ci.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(vs.x, y0), vs, Vector2(0, vs.y)]), PackedColorArray([c0, c0, c1, c1]))


func _draw_snow(ci: CanvasItem, vs: Vector2, a: float, k: float, t: float, rm: bool) -> void:
	# 雪：固定撒点 + 斜落（不取运行时随机数）；底图里已有风雪，这里只留稀疏一层
	for i in 90:
		var sx := fmod(float(i * 7919 % 1000) / 1000.0 * vs.x + (0.0 if rm else t * (18.0 + (i % 5) * 6.0) * k), vs.x)
		var sy := fmod(float(i * 104729 % 1000) / 1000.0 * vs.y + (0.0 if rm else t * (30.0 + (i % 7) * 9.0) * k), vs.y)
		var r: float = (0.6 + float(i % 3) * 0.5) * k
		ci.draw_circle(Vector2(sx, sy), r, Color(0.9, 0.93, 0.96, (0.2 + 0.08 * float(i % 4)) * a))


func _draw_ui(ls, ci: CanvasItem, vs: Vector2, a: float, k: float, tip: String, ta: float, t: float, rm: bool) -> void:
	# 标志
	var lx: float = 24 * k + Cfg.edge_l()
	var ew := UI.en(ci, ls.font, Vector2(lx, 32 * k), "ARKNIGHTS FAN GAME", 11, Color(SUBC, a), 4.0)
	UI.text(ci, ls.font, Vector2(lx + ew + 14.0, 33 * k), "明日方舟同人作品 · 非商业", 11, Color(SUBC, a))
	var lsz := Vector2(482, 86) * k
	ci.draw_texture_rect(ls.tex_logo, Rect2(Vector2(vs.x / 2.0 - lsz.x / 2.0, vs.y * 0.42), lsz), false, Color(1, 1, 1, a))
	# 霜线进度
	var x0 := vs.x * 0.16
	var x1 := vs.x * 0.84
	var y := vs.y * 0.84
	var p: float = clampf(ls.shown, 0.0, 1.0)
	ci.draw_line(Vector2(x0, y), Vector2(x1, y), Color(1, 1, 1, 0.14 * a), 1.0)
	var xe := lerpf(x0, x1, p)
	ci.draw_line(Vector2(x0, y), Vector2(xe, y), Color(FROST, 0.9 * a), 2.0)
	# 霜花：结成段上每隔一段一枚小菱刺
	var step := 28.0 * k
	var xx := x0 + step
	while xx < xe - 4.0:
		var hh := (3.0 + float(int(xx) % 3)) * k
		ci.draw_line(Vector2(xx, y), Vector2(xx - hh, y - hh), Color(FROST, 0.45 * a), 1.0)
		ci.draw_line(Vector2(xx, y), Vector2(xx + hh, y - hh), Color(FROST, 0.45 * a), 1.0)
		xx += step
	# 前端航标：切角菱形
	var d := 7.0 * k
	var blink: float = 1.0 if rm else 0.8 + 0.2 * sin(t * 4.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(xe, y - d), Vector2(xe + d, y), Vector2(xe, y + d), Vector2(xe - d, y)]), Color(FROST, a * blink))
	ci.draw_polyline(PackedVector2Array([Vector2(xe, y - d - 4 * k), Vector2(xe + d + 4 * k, y), Vector2(xe, y + d + 4 * k), Vector2(xe - d - 4 * k, y), Vector2(xe, y - d - 4 * k)]), Color(1, 1, 1, 0.3 * a), 1.0)
	var ly2 := y + 22.0 * k
	UI.en(ci, ls.font, Vector2(x0, ly2), "LOADING", 11, Color(INK, a), 4.0)
	UI.text(ci, ls.font, Vector2(x0 + 84.0, ly2), ls.stage, 13, Color(SUBC, a))
	var rt := "%d%%" % int(round(clampf(ls.target, 0.0, 1.0) * 100.0))
	if ls.count.y > 0:
		rt += "　%d / %d" % [ls.count.x, ls.count.y]
	UI.text(ci, ls.font, Vector2(x1 - 300.0, ly2), rt, 13, Color(SUBC, a), HORIZONTAL_ALIGNMENT_RIGHT, 300.0)
	# 提示
	var tw: float = ls.font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 52.0
	var tx := vs.x / 2.0 - tw / 2.0
	var ty := vs.y * 0.935
	UI.en(ci, ls.font, Vector2(tx, ty), "TIPS", 12, Color(INK, ta), 2.0)
	UI.text(ci, ls.font, Vector2(tx + 52.0, ty), tip, 14, Color(SUBC, ta))

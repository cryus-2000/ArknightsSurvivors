extends Control
## 标题页「切换主题」（docs/416 §9；用户 11-25 定方向 A「斜切双幕」，设计稿 build/theme_pick_mock/DESIGN.md，sami-ui-design 出）。
## 整屏一斜线分成两幕，每幕是该主题标题背景的实时画面（清单 assets.title_bg_script 放进 SubViewport），徽记 + 主题全称 + 英文名 + 细线 + 进度压在左下。
## 悬停：那一幕展开到约 2/3、名字放大加字距外发光、细线点亮、出「ENTER 切换到这个主题（游戏会重新载入）」（当前主题写「正在游玩的主题」，不能确认）；
##   另一幕压暗约 60%、去色约 70%（每幕一个 ShaderMaterial）。
## 确认别的主题 → 过场：0–0.12 秒整屏轻闪；被选的一幕 0.45 秒铺满、顶栏底栏淡出；0.3 秒起徽记和主题名居中；招牌效果（萨米三圈宣告菱形外扩 + 风雪白屏，
##   水月水纹椭圆扩散 + 沉入深蓝）；约 1.5 秒压黑；2.0 秒「正在载入「主题名」」+ 三个菱形点；之后 core/theme_restart.gd 存档并重启。减少动态效果：不展开，直接淡黑。
## 每个主题的显示数据在清单 pick 段：en_pre / en / name_font（serif / heavy）/ en_font（serif / montserrat）/ emblem / accent / fx（snow / ripple）。
## 字体：主题名、英文名和外发光叠层用的每个字体都挂 ui_fallback.otf、逐字画，逐字回退（「凇」serif / ui_heavy 都没有）。
## 输入：←→ / 方向键 / 摇杆选，Enter / Ⓐ 确认，Esc / Ⓑ 返回；鼠标移上去 = 悬停、点击 = 确认；触屏点一下 = 展开、再点那一幕或 CTA = 确认。
## 只做两个主题的版式（当前 selectable 的就是水月 + 萨米）；多于两个时取前两个。

signal closed

const UI = preload("res://scripts/ui.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")
const Restart = preload("res://scripts/core/theme_restart.gd")
const D = preload("res://scripts/data.gd")

const SLANT := 95.0            # 斜线上下端的水平差（设计像素，1280×720）
const CYAN := Color("9de5ef")
const INK := Color(0.93, 0.95, 0.96)
const MUTED := Color(0.62, 0.68, 0.72)
const GO_RESTART := 2.6        # 过场开始后多少秒存档重启
const SHADER := """shader_type canvas_item;
uniform float desat = 0.0;
uniform float dim = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(g), desat) * (1.0 - dim);
	COLOR = c;
}
"""

var ids: Array = []
var info: Array = []           # 每个主题 {name, en, en_pre, font, en_font, emblem, accent, fx}
var hover := -1                # 展开的一幕（-1 = 两幕各半）
var sel := 0                   # 键盘起点（当前主题）
var confirm := false           # 展开的是别的主题（可以确认）
var going := false
var go_i := -1                 # 过场的目标幕
var go_t := 0.0
var _restarted := false
var split := 0.5               # 斜线中点的位置（屏宽比例，缓动）
var ex: Array = [0.0, 0.0]     # 每幕的展开量 0–1（缓动）
var dk: Array = [0.0, 0.0]     # 每幕的压暗量 0–1（缓动）
var thumbs: Array = []         # 每幕 {vp, bg}
var panels: Array = []         # 每幕一个画背景的 Control（各自的 ShaderMaterial）
var fg: Control                # 文字 / 顶栏底栏 / 过场
var back_rect := Rect2()
var cta_rect := Rect2()
var _fonts := {}
var _rec := -1                 # --themerec 录像：帧号
var _rec_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	position = Vector2.ZERO
	if size.x <= 0.0:   # 标题页挂在 CanvasLayer 下、打开前会给 size；测试里没给就按界面尺寸
		size = Cfg.ui_size()
	ids = ThemePack.selectable_ids().slice(0, 2)
	info = ids.map(func(t): return _info(t))
	hover = -1
	sel = maxi(0, ids.find(ThemePack.id()))
	confirm = false
	going = false
	go_i = -1
	go_t = 0.0
	_restarted = false
	split = 0.5
	ex = [0.0, 0.0]
	dk = [0.0, 0.0]
	_build()
	visible = true
	Sfx.play("ui_ok")
	if Cfg.dev_args().has("--themerec"):
		_rec = 0
		_rec_t = 0.0


## 换参与的主题并重建（测试用：萨米还没标 selectable 时手动给两个）
func set_ids(a: Array) -> void:
	ids = a.slice(0, 2)
	info = ids.map(func(t): return _info(t))
	sel = maxi(0, ids.find(ThemePack.id()))
	_build()


func close() -> void:
	if not visible or going:
		return
	visible = false
	_teardown()
	Sfx.play("ui_ok")
	closed.emit()


# ---------------------------------------------------------------- 数据

func _info(tid: String) -> Dictionary:
	var man: Dictionary = ThemePack.manifest_of(tid)
	var pk: Dictionary = man.get("pick", {}) if man.get("pick") is Dictionary else {}
	var em = null
	var ep := str(pk.get("emblem", ""))
	if ep != "" and ResourceLoader.exists(ep):
		em = load(ep)
	return {"name": str(man.get("name", tid)), "en": str(pk.get("en", "")), "en_pre": str(pk.get("en_pre", "")),
		"font": _font("res://fonts/ui_heavy_pick.ttf" if str(pk.get("name_font", "")) == "heavy" else "res://fonts/serif.ttf"),
		"en_font": _font("res://fonts/montserrat_bold.ttf" if str(pk.get("en_font", "")) == "montserrat" else "res://fonts/serif.ttf"),
		"emblem": em, "accent": accent(tid), "fx": str(pk.get("fx", ""))}


## 字体：每个都挂 ui_fallback.otf（逐字回退，「凇」等 serif / ui_heavy 缺的字从这里取）
func _font(path: String) -> Font:
	if _fonts.has(path):
		return _fonts[path]
	# 包里没有的字体读出来是空的，拿去画字整个游戏会直接关掉（12-28 打包实测）：退回界面字体
	var f = load(path) if ResourceLoader.exists(path) else load("res://fonts/ui.ttf")
	if f is FontFile and (f as FontFile).fallbacks.is_empty():
		(f as FontFile).fallbacks = [load("res://fonts/ui_fallback.otf")]
	_fonts[path] = f
	return f


func ui_font() -> Font:
	return _font("res://fonts/ui.ttf")


## 某个主题的进度（最高难度档 0–2、已达成结局数）
func progress(tid: String) -> Dictionary:
	if tid == Cfg.theme_cur:
		return {"diff": int(Cfg.diff_unlocked), "end": (Cfg.endings_cleared as Array).size()}
	var d: Dictionary = Cfg.theme_saves.get(tid, {})
	return {"diff": int(d.get("diff_unlocked", 0)), "end": (d.get("endings_cleared", []) as Array).size()}


## 某个主题的难度档名：那个主题自己的 strings.json 的 diff.<档>.name（萨米「高寒 / 冻土 / 极地」），没有就用 DIFF_PRESETS 原名
func diff_name(tid: String, k: int) -> String:
	k = clampi(k, 0, D.DIFF_PRESETS.size() - 1)
	var p := "res://themes/%s/data/strings.json" % tid
	if FileAccess.file_exists(p):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary and str(j.get("diff.%d.name" % k, "")) != "":
			return str(j["diff.%d.name" % k])
	return str(D.DIFF_PRESETS[k].name)


func theme_name(tid: String) -> String:
	return str(ThemePack.manifest_of(tid).get("name", tid))


## 强调色：清单 pick.accent → loading_tips.json boot_accent → 水月青
func accent(tid: String) -> Color:
	var pk = ThemePack.manifest_of(tid).get("pick", {})
	if pk is Dictionary and str(pk.get("accent", "")) != "":
		return Color.html(str(pk.accent))
	var p := "res://themes/%s/data/loading_tips.json" % tid
	if FileAccess.file_exists(p):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary and str(j.get("boot_accent", "")) != "":
			return Color.html(str(j.boot_accent))
	return CYAN


# ---------------------------------------------------------------- 节点

func _build() -> void:
	_teardown()
	var sh := Shader.new()
	sh.code = SHADER
	var tsz := Vector2i(int(clampf(size.x, 320.0, 1600.0)), int(clampf(size.y, 180.0, 900.0)))
	for i in ids.size():
		var sp := str((ThemePack.manifest_of(ids[i]).get("assets", {}) as Dictionary).get("title_bg_script", ""))
		if sp != "" and ResourceLoader.exists(sp):
			var vp := SubViewport.new()
			vp.size = tsz
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			var bg: Control = load(sp).new()
			bg.size = Vector2(tsz)
			vp.add_child(bg)
			add_child(vp)
			for key in ["fade", "corner"]:
				if key in bg:
					bg.set(key, 0.0)
			if "paused" in bg:
				bg.paused = false
			thumbs.append({"vp": vp, "bg": bg})
		else:
			thumbs.append({})
		var pn := Control.new()
		pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pn.size = size
		var m := ShaderMaterial.new()
		m.shader = sh
		pn.material = m
		pn.draw.connect(_draw_panel.bind(i, pn))
		add_child(pn)
		panels.append(pn)
	fg = Control.new()
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fg.size = size
	fg.draw.connect(_draw_fg)
	add_child(fg)


func _teardown() -> void:
	for n in panels:
		(n as Node).queue_free()
	for t in thumbs:
		if t is Dictionary and t.has("vp"):
			(t.vp as Node).queue_free()
	if fg != null:
		fg.queue_free()
	panels = []
	thumbs = []
	fg = null


# ---------------------------------------------------------------- 版式

func _k() -> float:
	var k := minf(size.x / 1280.0, size.y / 720.0)
	return maxf(k, 0.95 if size.y < 640.0 else 0.58)   # 手机横屏（逻辑高约 514）字放大到接近桌面，否则缩到窗口里太小（DESIGN.md 手机样张）


## 斜线在高度 y 处的 x
func _lx(y: float) -> float:
	return split * size.x + (0.5 - y / size.y) * SLANT * _k()


## 第 i 幕在 [y0, 底] 之间的斜切多边形（y0 缺省 = 整幕）
func _poly(i: int, y0 := 0.0) -> PackedVector2Array:
	var w := size.x
	var h := size.y
	if i == 0:
		return PackedVector2Array([Vector2(0, y0), Vector2(_lx(y0), y0), Vector2(_lx(h), h), Vector2(0, h)])
	return PackedVector2Array([Vector2(_lx(y0), y0), Vector2(w, y0), Vector2(w, h), Vector2(_lx(h), h)])


func _panel_at(p: Vector2) -> int:
	return 0 if p.x < _lx(p.y) else 1


func _split_target() -> float:
	var s := _k() * SLANT / size.x
	if going and go_i >= 0:
		return 1.0 + s if go_i == 0 else -s   # 被选的一幕铺满
	if hover == 0:
		return 2.0 / 3.0
	if hover == 1:
		return 1.0 / 3.0
	return 0.5


func _compact() -> bool:
	return size.x < 960.0


# ---------------------------------------------------------------- 选择

## 展开第 i 幕
func pick(i: int) -> void:
	if going or i < 0 or i >= ids.size():
		return
	if hover != i:
		Sfx.play("ui_move")
	hover = i
	sel = i
	confirm = ids[i] != ThemePack.id()


## 确认展开的那一幕
func go() -> void:
	if going or hover < 0 or hover >= ids.size():
		return
	if ids[hover] == ThemePack.id():
		Sfx.play("ui_move", -4.0, 0.6)   # 正在游玩的主题：不能确认
		return
	going = true
	go_i = hover
	go_t = 0.0
	Cfg.theme_next = str(ids[hover])   # 先记下（过场中途不能取消）
	Sfx.play("ui_ok")


func _input(event: InputEvent) -> void:
	if not visible or going:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		pick(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		pick(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		if hover < 0:
			pick(sel)
		else:
			go()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if not Pad.touch_ui():
			var i := _panel_at(event.position)
			if i != hover:
				pick(i)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position
		if back_rect.has_point(p):
			close()
		elif cta_rect.has_point(p) and hover >= 0:
			go()
		else:
			var i := _panel_at(p)
			if Pad.touch_ui() and hover != i:
				pick(i)   # 触屏：点一下 = 展开，再点同一幕 = 确认
			else:
				pick(i)
				go()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 每帧

func _process(delta: float) -> void:
	if not visible:
		return
	var rm: bool = Cfg.reduce_motion
	if going:
		go_t += delta
		if go_t >= (1.0 if rm else GO_RESTART) and not _restarted:
			_restarted = true
			Restart.go(get_parent() if get_parent() != null else self, str(ids[go_i]))
	var st := _split_target()
	if rm:
		split = st if not going else split
	elif going:
		split = lerpf(split, st, clampf(go_t / 0.45, 0.0, 1.0))
	else:
		split = lerpf(split, st, 1.0 - exp(-delta * 9.0))
	for i in ids.size():
		var e := 1.0 if (i == hover or (going and i == go_i)) else 0.0
		ex[i] = e if rm else move_toward(float(ex[i]), e, delta * 2.6)
		var d := 1.0 if (hover >= 0 and i != hover and not going) else 0.0
		dk[i] = d if rm else move_toward(float(dk[i]), d, delta * 2.6)
		if i < panels.size():
			var m := (panels[i] as Control).material as ShaderMaterial
			m.set_shader_parameter("desat", 0.7 * _ease(float(dk[i])))
			m.set_shader_parameter("dim", 0.6 * _ease(float(dk[i])))
			(panels[i] as Control).queue_redraw()
	if fg != null:
		fg.queue_redraw()
	if _rec >= 0:
		_rec_tick(delta)


## --themerec：按时间表演一遍（悬停萨米 → 水月 → 萨米 → 确认 → 过场），每帧存图到 <shotdir>/themerec/，过场结束后退出（配 --fixed-fps 30 --themenorestart）
func _rec_tick(delta: float) -> void:
	_rec_t += delta
	for p in [[0.8, 1], [1.9, 0], [3.0, 1], [4.1, -2]]:
		if _rec_t - delta < float(p[0]) and _rec_t >= float(p[0]):
			if int(p[1]) == -2:
				go()
			else:
				pick(int(p[1]))
	var dir := ""
	for a in Cfg.dev_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir + "/themerec")
		get_viewport().get_texture().get_image().save_png(dir + "/themerec/%04d.png" % _rec)
	_rec += 1
	if going and go_t > GO_RESTART + 0.4:
		get_tree().quit()


# ---------------------------------------------------------------- 画

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.01, 0.02))


## 一幕的背景：该主题标题背景的实时画面，按这一幕的中心「铺满」，裁进斜切多边形（压暗 / 去色在着色器里）
func _draw_panel(i: int, pn: Control) -> void:
	var poly := _poly(i)
	var th = thumbs[i] if i < thumbs.size() else {}
	if not (th is Dictionary and th.has("vp")):
		pn.draw_colored_polygon(poly, Color(0.075, 0.153, 0.204))
		return
	var tex: Texture2D = (th.vp as SubViewport).get_texture()
	var cx := (_lx(size.y * 0.5) * 0.5) if i == 0 else (_lx(size.y * 0.5) + size.x) * 0.5
	if going and i == go_i:
		cx = lerpf(cx, size.x * 0.5, clampf(go_t / 0.45, 0.0, 1.0))
	var ts := Vector2(tex.get_size())
	var sc := maxf(size.x / ts.x, size.y / ts.y) * 1.04
	var rs := ts * sc
	var foc: float = th.bg.FOCUS.x if "FOCUS" in th.bg else 0.5   # 主体在画面里的横向位置：对准这一幕的中心；过场铺满整屏时回到正中
	if going and i == go_i:
		foc = lerpf(foc, 0.5, clampf(go_t / 0.45, 0.0, 1.0))
	var rp := Vector2(cx - rs.x * foc, (size.y - rs.y) * 0.5)
	var x0 := INF
	var x1 := -INF
	for p in poly:
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
	rp.x = clampf(rp.x, x1 - rs.x, x0)   # 画面中心对准这一幕的中心（灯塔 / 断环和角兽在幕里），只保证盖满这一幕（不是整屏）
	var uvs := PackedVector2Array()
	for p in poly:
		uvs.append((p - rp) / rs)
	pn.draw_polygon(poly, PackedColorArray([Color.WHITE]), uvs, tex)


func _draw_fg() -> void:
	var w := size.x
	var h := size.y
	var k := _k()
	var ba := 1.0 - (clampf(go_t / 0.3, 0.0, 1.0) if going else 0.0)   # 顶栏 / 底栏淡出
	var f := ui_font()
	# 每一幕的衬底 + 徽记 / 名字 / 进度
	if not going or go_t < 0.3:
		var ta := 1.0 - clampf(go_t / 0.25, 0.0, 1.0) if going else 1.0
		for i in ids.size():
			_draw_block(i, ta)
	# 两幕之间的斜线（亮线）与中点菱形
	if not going or go_t < 0.3:
		var la := 1.0 - clampf(go_t / 0.25, 0.0, 1.0) if going else 1.0
		fg.draw_line(Vector2(_lx(0), 0), Vector2(_lx(h), h), Color(0.7, 0.9, 0.95, 0.7 * la), 1.5 * k, true)
		var mc := Vector2(_lx(h * 0.5), h * 0.5)
		_diamond(mc, 9.0 * k, Color(0.02, 0.05, 0.07, 0.9 * la), true)
		_diamond(mc, 9.0 * k, Color(0.8, 0.92, 0.95, la), false)
		_diamond(mc, 3.5 * k, Color(0.8, 0.92, 0.95, la), true)
		for s in [-1.0, 1.0]:
			var tp := mc + Vector2(s * 22.0 * k, 0)
			fg.draw_colored_polygon(PackedVector2Array([tp + Vector2(s * 4.0 * k, 0), tp + Vector2(-s * 3.0 * k, -5.0 * k), tp + Vector2(-s * 3.0 * k, 5.0 * k)]), Color(0.8, 0.92, 0.95, 0.85 * la))
	# 顶栏
	if ba > 0.0:
		var tc := Color(INK.r, INK.g, INK.b, ba)
		var mu := Color(MUTED.r, MUTED.g, MUTED.b, ba)
		_diamond(Vector2(44, 40) * k, 5.0 * k, tc, true)
		UI.text(fg, f, Vector2(58, 48) * k, "切换主题", int(19 * k), tc)
		_spaced(fg, _font("res://fonts/montserrat_semibold.ttf"), Vector2(152, 45) * k, "THEME SELECT", int(9 * k), mu, 2.6 * k)
		fg.draw_line(Vector2(40, 60) * k, Vector2(330, 60) * k, Color(MUTED.r, MUTED.g, MUTED.b, 0.6 * ba), 1.0)
		var bx := w - 112.0 * k
		if not Pad.touch_ui():
			var kw: float = UI.keycap(fg, f, Vector2(bx, 31 * k), Pad.hint("ESC", "Ⓑ"), tc, int(10 * k))
			UI.text(fg, f, Vector2(bx + kw + 10 * k, 47 * k), "返回", int(14 * k), tc)
		else:
			UI.text(fg, f, Vector2(bx + 30 * k, 47 * k), "返回", int(15 * k), tc)
		back_rect = Rect2(bx - 10 * k, 20 * k, 112 * k, 40 * k)
		# 底栏：键位提示（跟输入设备换；触屏不画键位）+ 共用说明（放不下就不显示）
		var by := h - 24.0 * k
		var x := 44.0 * k
		if not Pad.touch_ui():
			for pr in [[Pad.hint("←", "◀"), Pad.hint("→", "▶"), "选择"], [Pad.hint("ENTER", "Ⓐ"), "", "切换"], [Pad.hint("ESC", "Ⓑ"), "", "返回"]]:
				x += UI.keycap(fg, f, Vector2(x, by - 15 * k), str(pr[0]), tc, int(10 * k)) + 3.0 * k
				if str(pr[1]) != "":
					x += UI.keycap(fg, f, Vector2(x, by - 15 * k), str(pr[1]), tc, int(10 * k)) + 3.0 * k
				UI.text(fg, f, Vector2(x + 6 * k, by), str(pr[2]), int(13 * k), mu)
				x += f.get_string_size(str(pr[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x + 34.0 * k
		var note := "设置与干员名册两边共用；认知塑造与进度各自独立"
		var nw: float = f.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k)).x
		if w - 44.0 * k - nw > x + 20.0 * k:
			UI.text(fg, f, Vector2(w - 44.0 * k - nw, by), note, int(11 * k), Color(MUTED.r, MUTED.g, MUTED.b, 0.85 * ba))
	if going:
		_draw_transition()


## 一幕左下：衬底、徽记、名字（外发光）、英文名、细线、进度、CTA。e = 展开量
func _draw_block(i: int, a: float) -> void:
	var h := size.y
	var k := _k()
	var it: Dictionary = info[i]
	var tid: String = ids[i]
	var e := _ease(float(ex[i]))
	var compact := _compact() and e < 0.5
	var ac: Color = it.accent
	var x := 64.0 * k if i == 0 else _lx(h) + 58.0 * k
	var f := ui_font()
	var white := Color(INK.r, INK.g, INK.b, a)
	var muted := Color(MUTED.r, MUTED.g, MUTED.b, a)
	# 底部渐暗衬底（只在这一幕里，顶边跟着斜线）
	var dark := Color(0, 0.01, 0.02, 0.72 * a)
	var clear := Color(0, 0.01, 0.02, 0.0)
	fg.draw_polygon(_poly(i, h - 330.0 * k), PackedColorArray([clear, clear, dark, dark]))
	var name_fs := int(lerpf(29.0, 40.0, e) * k)
	var name_y := h - lerpf(158.0, 182.0, e) * k
	var em_sz := lerpf(50.0, 74.0, e) * k
	var em_c := Vector2(x + em_sz * 0.5, h - lerpf(228.0, 290.0, e) * k)
	var name_x := x
	if compact:   # 窄屏没展开的一幕：徽记放到名字左边
		em_sz = 34.0 * k
		name_fs = int(22 * k)
		em_c = Vector2(x + em_sz * 0.5, name_y - name_fs * 0.35)
		name_x = x + em_sz + 10.0 * k
	if it.emblem != null:
		fg.draw_texture_rect(it.emblem, Rect2(em_c - Vector2(em_sz, em_sz) * 0.5, Vector2(em_sz, em_sz)), false, Color(1, 1, 1, a))
	if str(it.en_pre) != "" and not compact:
		_spaced(fg, _font("res://fonts/montserrat_semibold.ttf"), Vector2(name_x, name_y - name_fs - 6.0 * k), it.en_pre, int(lerpf(8.0, 10.0, e) * k), Color(0.85, 0.9, 0.93, 0.85 * a), lerpf(2.4, 3.6, e) * k)
	var sp := lerpf(0.0, 5.0, e) * k
	if e > 0.01:   # 外发光：强调色淡影叠几层（同一字体、同样逐字回退）
		for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			_spaced(fg, it.font, Vector2(name_x, name_y) + o * k, it.name, name_fs, Color(ac.r, ac.g, ac.b, 0.16 * e * a), sp)
	_spaced(fg, it.font, Vector2(name_x, name_y), it.name, name_fs, white, sp)
	var en_y := name_y + lerpf(17.0, 26.0, e) * k
	if str(it.en) != "":
		_spaced(fg, it.en_font, Vector2(name_x + 2.0 * k, en_y), it.en, int(lerpf(12.0, 19.0, e) * k), Color(0.86, 0.91, 0.94, a), lerpf(2.2, 4.0, e) * k)
	# 细线：灰底 + 强调色一段（展开时整条点亮）
	var ly := en_y + 10.0 * k
	var lw := 300.0 * k
	var le := x + lerpf(36.0 * k, lw, e)
	fg.draw_line(Vector2(x, ly), Vector2(x + lw, ly), Color(MUTED.r, MUTED.g, MUTED.b, 0.45 * a), 1.0)
	fg.draw_line(Vector2(x, ly), Vector2(le, ly), Color(ac.r, ac.g, ac.b, a), 2.0 if e > 0.5 else 1.5)
	_diamond(Vector2(le, ly), 2.5 * k, Color(ac.r, ac.g, ac.b, a), true)
	# 进度
	var py := ly + 30.0 * k
	var pg := progress(tid)
	var px := x
	UI.text(fg, f, Vector2(px, py), "最高难度", int(12 * k), muted)
	px += f.get_string_size("最高难度", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x + 8 * k
	var dn := diff_name(tid, int(pg.diff))
	UI.text(fg, f, Vector2(px, py), dn, int(14 * k), white)
	px += f.get_string_size(dn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x + 16 * k
	fg.draw_line(Vector2(px, py - 13 * k), Vector2(px, py + 3 * k), Color(MUTED.r, MUTED.g, MUTED.b, 0.6 * a), 1.0)
	px += 16 * k
	UI.text(fg, f, Vector2(px, py), "已达成结局", int(12 * k), muted)
	px += f.get_string_size("已达成结局", HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x + 8 * k
	UI.text(fg, f, Vector2(px, py), str(int(pg.end)), int(14 * k), white)
	px += 24 * k
	if tid == ThemePack.id():
		var tag := "当前主题"
		var tw: float = f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k)).x + 14 * k
		var tr := Rect2(px, py - 14 * k, tw, 19 * k)
		fg.draw_rect(tr, Color(0, 0.02, 0.04, 0.6 * a))
		fg.draw_rect(tr, Color(ac.r, ac.g, ac.b, a), false, 1.0)
		UI.text(fg, f, tr.position + Vector2(0, 14 * k), tag, int(11 * k), Color(ac.r, ac.g, ac.b, a), HORIZONTAL_ALIGNMENT_CENTER, tw)
	# CTA（展开时）
	if i == hover:
		cta_rect = Rect2()
	if e > 0.35 and not compact:
		var ca := clampf((e - 0.35) / 0.4, 0.0, 1.0) * a
		var cy := py + 42.0 * k
		var cur := tid == ThemePack.id()
		var txt := "正在游玩的主题" if cur else "切换到这个主题（游戏会重新载入）"
		var cx := x
		if not cur and not Pad.touch_ui():
			cx += UI.keycap(fg, f, Vector2(x, cy - 15 * k), Pad.hint("ENTER", "Ⓐ"), Color(INK.r, INK.g, INK.b, ca), int(10 * k)) + 10 * k
		UI.text(fg, f, Vector2(cx, cy), txt, int(13 * k), Color(INK.r, INK.g, INK.b, ca) if not cur else Color(MUTED.r, MUTED.g, MUTED.b, ca))
		if i == hover and not cur:
			cta_rect = Rect2(x - 6 * k, cy - 22 * k, cx - x + f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x + 12 * k, 32 * k)


## 过场：轻闪 → 主题名居中 → 招牌效果 → 压黑 → 「正在载入」
func _draw_transition() -> void:
	var k := _k()
	var t := go_t
	var it: Dictionary = info[go_i]
	var ac: Color = it.accent
	var c := Vector2(size.x * 0.5, size.y * 0.46)
	if Cfg.reduce_motion:
		fg.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.02, clampf(t / 0.4, 0.0, 1.0)))
		if t > 0.4:
			_loading_text(it, clampf((t - 0.4) / 0.2, 0.0, 1.0))
		return
	if t < 0.12:
		fg.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.3 * (1.0 - t / 0.12)))
	var snow := str(it.fx) == "snow"
	# 招牌效果（0.5–1.6 秒）
	if t > 0.5 and t < 1.6:
		for j in 3:
			var tt := (t - 0.5 - 0.14 * j) / 0.9
			if tt <= 0.0 or tt >= 1.0:
				continue
			var al := (1.0 - tt) * 0.8
			if snow:   # 三圈宣告菱形外扩
				var r := lerpf(60.0, 760.0, _ease(tt)) * k
				fg.draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)]), Color(0.92, 0.96, 1.0, al), 2.0 * k, true)
			else:      # 水纹椭圆扩散
				var rx := lerpf(40.0, 820.0, _ease(tt)) * k
				var pts := PackedVector2Array()
				for s in 49:
					var an := TAU * s / 48.0
					pts.append(c + Vector2(cos(an) * rx, sin(an) * rx * 0.32))
				fg.draw_polyline(pts, Color(ac.r, ac.g, ac.b, al), 2.0 * k, true)
	var wash := 0.0     # 萨米风雪白屏 / 水月沉入深蓝
	if t > 0.75:
		wash = clampf((t - 0.75) / 0.35, 0.0, 1.0) * (1.0 - clampf((t - 1.25) / 0.3, 0.0, 1.0)) if snow else clampf((t - 0.75) / 0.5, 0.0, 1.0)
	if wash > 0.0:
		fg.draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.93, 0.95, 0.9 * wash) if snow else Color(0.01, 0.06, 0.13, 0.8 * wash))
	var black := clampf((t - 1.3) / 0.5, 0.0, 1.0)
	if black > 0.0:
		fg.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.01, 0.02, black))
	# 徽记 + 主题名居中（0.3 秒起）
	var na := clampf((t - 0.3) / 0.35, 0.0, 1.0) * (1.0 - clampf((t - 1.45) / 0.3, 0.0, 1.0))
	if na > 0.0:
		var on_white := snow and wash > 0.5
		var col := Color(0.1, 0.14, 0.18, na) if on_white else Color(INK.r, INK.g, INK.b, na)
		var em_sz := 64.0 * k
		if it.emblem != null:
			fg.draw_texture_rect(it.emblem, Rect2(c - Vector2(em_sz * 0.5, em_sz + 46.0 * k), Vector2(em_sz, em_sz)), false, Color(1, 1, 1, na))
		var fs := int(40 * k)
		var sp := 6.0 * k * (0.6 + 0.4 * na)
		if str(it.en_pre) != "":
			_spaced_c(fg, _font("res://fonts/montserrat_semibold.ttf"), Vector2(c.x, c.y - fs - 2.0 * k), it.en_pre, int(9 * k), col, 3.4 * k)
		if not on_white:
			for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
				_spaced_c(fg, it.font, c + Vector2(0, 8.0 * k) + o * k, it.name, fs, Color(ac.r, ac.g, ac.b, 0.18 * na), sp)
		_spaced_c(fg, it.font, c + Vector2(0, 8.0 * k), it.name, fs, col, sp)
		if str(it.en) != "":
			_spaced_c(fg, it.en_font, c + Vector2(0, 36.0 * k), it.en, int(18 * k), col, 4.4 * k)
	if t > 2.0:
		_loading_text(it, clampf((t - 2.0) / 0.2, 0.0, 1.0))


func _loading_text(it: Dictionary, a: float) -> void:
	var k := _k()
	var f := ui_font()
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	var s := "正在载入「%s」" % it.name
	var sw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k)).x
	UI.text(fg, f, Vector2(c.x - sw * 0.5, c.y), s, int(14 * k), Color(MUTED.r, MUTED.g, MUTED.b, a))
	for j in 3:
		var ph := fmod(go_t * 2.0 + j * 0.33, 1.0)
		_diamond(c + Vector2((j - 1) * 14.0 * k, 22.0 * k), 3.0 * k, Color(INK.r, INK.g, INK.b, a * (0.35 + 0.65 * (1.0 - absf(ph - 0.5) * 2.0))), true)


# ---------------------------------------------------------------- 小件

func _diamond(c: Vector2, r: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	if filled:
		fg.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		fg.draw_polyline(pts, col, 1.0, true)


## 逐字画（字距 sp）：每个字单独 draw_string，字体的 fallbacks 逐字生效
func _spaced(ci: CanvasItem, font: Font, pos: Vector2, s: String, fs: int, col: Color, sp: float) -> float:
	var x := pos.x
	for ch in s:
		ci.draw_string(font, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + sp
	return x - pos.x - sp


func _spaced_w(font: Font, s: String, fs: int, sp: float) -> float:
	var x := 0.0
	for ch in s:
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + sp
	return x - sp


func _spaced_c(ci: CanvasItem, font: Font, c: Vector2, s: String, fs: int, col: Color, sp: float) -> void:
	_spaced(ci, font, Vector2(c.x - _spaced_w(font, s, fs, sp) * 0.5, c.y), s, fs, col, sp)


func _ease(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)

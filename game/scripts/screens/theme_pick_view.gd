extends Control
## 标题页「切换主题」浮层（docs/416 §1）：包里能选的主题（ThemePack.selectable_ids）并排成卡片，当前主题打勾；
## 选另一张 → 卡片下方出确认行「切换到〈名字〉？将重新载入游戏」→ 确认后 core/theme_restart.gd 存档并重启。
## 每张卡：底图 = 该主题的标题背景实时缩略（清单 assets.title_bg_script 放进一个小 SubViewport：水月深海水母、萨米暴风雪原与角兽，会动），
## 主题名压在图上，进度在下方（最高难度档、已达成结局数；当前主题读 Cfg 字段，其余读 Cfg.theme_saves）。
## 选中描边用该主题的强调色（themes/<id>/data/loading_tips.json 的 boot_accent，萨米霜白；没有 = 水月青）；悬停轻微放大。
## 缩略图只在浮层开着时存在，关掉即释放（标题页自己的背景在浮层开着时暂停）。
## 键盘 / 手柄：←→ 选卡、Enter / Ⓐ 确认（再按一次执行）、Esc / Ⓑ 关闭（确认行开着时先收起确认行）；鼠标 / 触屏点卡片、点按钮。

signal closed

const UI = preload("res://scripts/ui.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")
const Restart = preload("res://scripts/core/theme_restart.gd")
const D = preload("res://scripts/data.gd")

var font: Font
var ids: Array = []
var sel := 0
var confirm := false          # 确认行开着（已选了另一个主题）
var cards: Array = []         # [Rect2]，与 ids 同序
var btn_ok := Rect2()
var btn_back := Rect2()
var going := false            # 已确认、正在重启（测试读）
var hover := -1               # 鼠标悬停的卡片
var zoom: Array = []          # 每张卡的放大量 0–1（悬停 / 选中缓动）
var thumbs: Array = []        # 每张卡 {vp: SubViewport, bg: Control}；没有背景脚本的为 {}
const THUMB := Vector2i(428, 240)   # 缩略图渲染尺寸（与标题背景的像素画同比例 16:9）
const CYAN := Color(0.616, 0.898, 0.937)


func _ready() -> void:
	font = load("res://fonts/ui.ttf")
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	position = Vector2.ZERO
	size = (get_parent() as Control).size if get_parent() is Control and (get_parent() as Control).size.x > 0.0 else Cfg.ui_size()
	ids = ThemePack.selectable_ids()
	sel = maxi(0, ids.find(ThemePack.id()))
	confirm = false
	going = false
	hover = -1
	zoom = []
	zoom.resize(ids.size())
	zoom.fill(0.0)
	_make_thumbs()
	visible = true
	Sfx.play("ui_ok")
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	_free_thumbs()
	Sfx.play("ui_ok")
	closed.emit()


## 各主题的标题背景放进各自的 SubViewport（接口同标题页：paused / fade / corner）
func _make_thumbs() -> void:
	_free_thumbs()
	for tid in ids:
		var sp := str((ThemePack.manifest_of(tid).get("assets", {}) as Dictionary).get("title_bg_script", ""))
		if sp == "" or not ResourceLoader.exists(sp):
			thumbs.append({})
			continue
		var vp := SubViewport.new()
		vp.size = THUMB
		vp.transparent_bg = false
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var bg: Control = load(sp).new()
		bg.size = Vector2(THUMB)
		vp.add_child(bg)
		add_child(vp)
		for k in ["fade", "corner"]:
			if k in bg:
				bg.set(k, 0.0)
		if "paused" in bg:
			bg.paused = false
		thumbs.append({"vp": vp, "bg": bg})


func _free_thumbs() -> void:
	for t in thumbs:
		if t is Dictionary and t.has("vp"):
			(t.vp as Node).queue_free()
	thumbs = []


func _process(delta: float) -> void:
	if not visible:
		return
	for i in zoom.size():
		var want := 1.0 if (i == hover and not going) else 0.0
		zoom[i] = move_toward(float(zoom[i]), want, delta / (0.001 if Cfg.reduce_motion else 0.14))
	queue_redraw()   # 缩略图在动


## 主题的强调色：themes/<id>/data/loading_tips.json 的 boot_accent（萨米霜白 #C8D6DE）；没有 = 水月青
func accent(tid: String) -> Color:
	var p := "res://themes/%s/data/loading_tips.json" % tid
	if FileAccess.file_exists(p):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary and str(j.get("boot_accent", "")) != "":
			return Color.html(str(j.boot_accent))
	return CYAN


## 某个主题的进度（最高难度档 0–2、已达成结局数）
func progress(tid: String) -> Dictionary:
	if tid == Cfg.theme_cur:
		return {"diff": int(Cfg.diff_unlocked), "end": (Cfg.endings_cleared as Array).size()}
	var d: Dictionary = Cfg.theme_saves.get(tid, {})
	return {"diff": int(d.get("diff_unlocked", 0)), "end": (d.get("endings_cleared", []) as Array).size()}


## 某个主题的难度档名：那个主题自己的文案表 themes/<id>/data/strings.json 的 diff.<档>.name（萨米「高寒 / 冻土 / 极地」，claude/sami-term-clean 21279a56b、docs/413），
## 没有就用 DIFF_PRESETS 原名（水月）。卡片要同时显示两个主题，所以不走只认当前主题的 theme_text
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


## 选中第 i 张：当前主题 = 只收起确认行；别的主题 = 打开确认行
func pick(i: int) -> void:
	if i < 0 or i >= ids.size():
		return
	if sel != i:
		Sfx.play("ui_move")
	sel = i
	confirm = ids[i] != ThemePack.id()
	queue_redraw()


func go() -> void:
	if going or not confirm or sel < 0 or sel >= ids.size():
		return
	going = true
	Sfx.play("ui_ok")
	queue_redraw()
	Restart.go(get_parent() if get_parent() != null else self, str(ids[sel]))


func _input(event: InputEvent) -> void:
	if not visible or going:
		return
	if event.is_action_pressed("ui_cancel"):
		if confirm:
			confirm = false
			queue_redraw()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var d := -1 if event.is_action_pressed("ui_left") else 1
		sel = clampi(sel + d, 0, ids.size() - 1)
		confirm = false
		Sfx.play("ui_move")
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		if confirm:
			go()
		else:
			pick(sel)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		hover = -1
		for i in cards.size():
			if (cards[i] as Rect2).has_point(event.position):
				hover = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position
		if confirm and btn_ok.has_point(p):
			go()
		elif confirm and btn_back.has_point(p):
			confirm = false
			queue_redraw()
		else:
			var hit := -1
			for i in cards.size():
				if (cards[i] as Rect2).has_point(p):
					hit = i
			if hit >= 0:
				pick(hit)
			else:
				close()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.02, 0.04, 0.82))
	var n := maxi(1, ids.size())
	var cw := minf(380.0, (vs.x - 80.0 - 28.0 * (n - 1)) / n)
	var ih := cw * 9.0 / 16.0            # 缩略图高（16:9）
	var ch := ih + 64.0                  # 下方进度两行
	var tw := cw * n + 28.0 * (n - 1)
	var x0 := (vs.x - tw) * 0.5
	var y0 := vs.y * 0.5 - ch * 0.5 - 34.0
	UI.text(self, font, Vector2(0, y0 - 30.0), "切换主题", 26, Color(0.914, 0.941, 0.953), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	cards.clear()
	for i in ids.size():
		var tid: String = ids[i]
		var r := Rect2(x0 + i * (cw + 28.0), y0, cw, ch)
		cards.append(r)   # 命中区按不放大的矩形
		var on := i == sel
		var cur := tid == ThemePack.id()
		var ac := accent(tid)
		var zk: float = 1.0 + 0.035 * _ease(float(zoom[i]) if i < zoom.size() else 0.0)
		var cc := r.get_center()
		draw_set_transform(cc - cc * zk, 0.0, Vector2(zk, zk))   # 以卡片中心轻微放大
		draw_rect(r, Color(0.04, 0.07, 0.09, 0.96))
		var img := Rect2(r.position, Vector2(cw, ih))
		var th = thumbs[i] if i < thumbs.size() else {}
		if th is Dictionary and th.has("vp"):
			draw_texture_rect((th.vp as SubViewport).get_texture(), img, false)
		else:
			draw_rect(img, Color(0.075, 0.153, 0.204))
		# 主题名压在图上：底部一条渐暗衬底
		var band := 46.0
		for k in 8:
			draw_rect(Rect2(img.position.x, img.end.y - band + band * k / 8.0, cw, band / 8.0), Color(0.0, 0.02, 0.04, 0.1 + 0.08 * k))
		UI.text(self, font, Vector2(img.position.x + 16, img.end.y - 14), theme_name(tid), 22, Color(0.96, 0.97, 0.98))
		if cur:
			var tag := "当前主题"
			var tw2: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 16.0
			var tr := Rect2(img.end.x - tw2 - 10, img.position.y + 10, tw2, 22)
			draw_rect(tr, Color(0.0, 0.02, 0.04, 0.72))
			draw_rect(tr, ac, false, 1.0)
			UI.text(self, font, tr.position + Vector2(0, 16), tag, 13, ac, HORIZONTAL_ALIGNMENT_CENTER, tw2)
		var pg := progress(tid)
		UI.text(self, font, Vector2(r.position.x + 16, img.end.y + 26), "最高难度：%s" % diff_name(tid, int(pg.diff)), 15, Color(0.635, 0.725, 0.784))
		UI.text(self, font, Vector2(r.position.x + 16, img.end.y + 50), "已达成结局：%d" % int(pg.end), 15, Color(0.635, 0.725, 0.784))
		draw_rect(r, ac if on else Color(0.275, 0.38, 0.443, 0.9), false, 2.0 if on else 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var by := y0 + ch + 36.0
	if confirm and sel < ids.size():
		UI.text(self, font, Vector2(0, by), ("正在前往 %s……" if going else "切换到「%s」？将重新载入游戏") % theme_name(ids[sel]), 17, Color(0.914, 0.941, 0.953), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		btn_ok = Rect2(vs.x * 0.5 - 150.0, by + 18.0, 140.0, 40.0)
		btn_back = Rect2(vs.x * 0.5 + 10.0, by + 18.0, 140.0, 40.0)
		if not going:
			var bac := accent(ids[sel])   # 「切换」按钮用目标主题的强调色
			draw_rect(btn_ok, Color(bac.r, bac.g, bac.b, 0.25))
			draw_rect(btn_ok, bac, false, 1.0)
			UI.text(self, font, btn_ok.position + Vector2(0, 27), "切换", 16, Color(0.914, 0.941, 0.953), HORIZONTAL_ALIGNMENT_CENTER, btn_ok.size.x)
			draw_rect(btn_back, Color(0.275, 0.38, 0.443), false, 1.0)
			UI.text(self, font, btn_back.position + Vector2(0, 27), "取消", 16, Color(0.635, 0.725, 0.784), HORIZONTAL_ALIGNMENT_CENTER, btn_back.size.x)
	else:
		btn_ok = Rect2()
		btn_back = Rect2()
		UI.text(self, font, Vector2(0, by), "选择另一个主题后会重新载入游戏；设置与干员名册两边共用，认知塑造与进度各自独立", 14, Color(0.635, 0.725, 0.784), HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _ease(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)

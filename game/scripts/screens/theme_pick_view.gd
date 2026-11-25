extends Control
## 标题页「切换主题」浮层（docs/416 §1）：包里能选的主题（ThemePack.selectable_ids）并排成卡片，当前主题打勾；
## 选另一张 → 卡片下方出确认行「切换到〈名字〉？将重新载入游戏」→ 确认后 core/theme_restart.gd 存档并重启。
## 每张卡：主题名（清单 name）、本主题进度（最高难度档、已达成结局数；当前主题读 Cfg 字段，其余读 Cfg.theme_saves）。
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
	visible = true
	Sfx.play("ui_ok")
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	Sfx.play("ui_ok")
	closed.emit()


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
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.02, 0.04, 0.78))
	var n := maxi(1, ids.size())
	var cw := minf(340.0, (vs.x - 80.0 - 24.0 * (n - 1)) / n)
	var ch := 200.0
	var tw := cw * n + 24.0 * (n - 1)
	var x0 := (vs.x - tw) * 0.5
	var y0 := vs.y * 0.5 - ch * 0.5 - 30.0
	UI.text(self, font, Vector2(0, y0 - 34.0), "切换主题", 26, Color(0.914, 0.941, 0.953), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	cards.clear()
	for i in ids.size():
		var tid: String = ids[i]
		var r := Rect2(x0 + i * (cw + 24.0), y0, cw, ch)
		cards.append(r)
		var on := i == sel
		var cur := tid == ThemePack.id()
		draw_rect(r, Color(0.075, 0.153, 0.204, 0.92))
		draw_rect(r, Color(0.616, 0.898, 0.937) if on else Color(0.275, 0.38, 0.443), false, 2.0 if on else 1.0)
		UI.text(self, font, r.position + Vector2(20, 44), theme_name(tid), 22, Color(0.914, 0.941, 0.953))
		if cur:
			UI.text(self, font, r.position + Vector2(20, 72), "当前主题", 14, Color(0.616, 0.898, 0.937))
		var pg := progress(tid)
		UI.text(self, font, r.position + Vector2(20, ch - 52), "最高难度：%s" % diff_name(tid, int(pg.diff)), 15, Color(0.635, 0.725, 0.784))
		UI.text(self, font, r.position + Vector2(20, ch - 26), "已达成结局：%d" % int(pg.end), 15, Color(0.635, 0.725, 0.784))
	var by := y0 + ch + 34.0
	if confirm and sel < ids.size():
		UI.text(self, font, Vector2(0, by), ("正在前往 %s……" if going else "切换到「%s」？将重新载入游戏") % theme_name(ids[sel]), 17, Color(0.914, 0.941, 0.953), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		btn_ok = Rect2(vs.x * 0.5 - 150.0, by + 18.0, 140.0, 40.0)
		btn_back = Rect2(vs.x * 0.5 + 10.0, by + 18.0, 140.0, 40.0)
		if not going:
			draw_rect(btn_ok, Color(0.616, 0.898, 0.937, 0.25))
			draw_rect(btn_ok, Color(0.616, 0.898, 0.937), false, 1.0)
			UI.text(self, font, btn_ok.position + Vector2(0, 27), "切换", 16, Color(0.914, 0.941, 0.953), HORIZONTAL_ALIGNMENT_CENTER, btn_ok.size.x)
			draw_rect(btn_back, Color(0.275, 0.38, 0.443), false, 1.0)
			UI.text(self, font, btn_back.position + Vector2(0, 27), "取消", 16, Color(0.635, 0.725, 0.784), HORIZONTAL_ALIGNMENT_CENTER, btn_back.size.x)
	else:
		btn_ok = Rect2()
		btn_back = Rect2()
		UI.text(self, font, Vector2(0, by), "选择另一个主题后会重新载入游戏；设置与干员名册两边共用，认知塑造与进度各自独立", 14, Color(0.635, 0.725, 0.784), HORIZONTAL_ALIGNMENT_CENTER, vs.x)

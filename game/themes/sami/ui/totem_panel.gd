extends Control
## 萨米密文宣告面板（docs/397 §8 方向 A「原作分栏」· 精修 v2，用户 11-25 认可；原作版式查证见 §8.1）。
## 左栏：分组头「布局 / 艾塔布局」「本因 / 法玛谋篇」（撕边墨条 + 半实心菱形 + 萨米文字 KVAMA / AESTAR，官方字体）+ 族色钢板行；
## 右侧：时机图（原作在地图上点节点 → 本作点时机节点）；底栏：拼合槽（布局上 / 本因下）+ 合成效果（协语红字）+「✓开始宣告」。
## 宣告后放一段宣告演出（大菱形 + 上下两板 + 协语小字），点击可跳过。
## 只是界面：规则全在 mech_totem.gd（why_not / synergy / pick_specs / timing_text / effect_text / declare 不动）。
## 暂停沿用选卡状态（g.state = CHOICE），g.choices 只放一项 "auto" 给机器人（autotest / 自动模式按 choice_bot → choice_pick 走自动宣告）；
## 玩家的键鼠 / 手柄 / 触屏输入都在这里吃掉，不落到选卡的数字键 / 确认键上。

const UI = preload("res://scripts/ui.gd")
const Runes = preload("res://themes/sami/ui/runes.gd")

const DW := 1280.0
const DH := 720.0
const INK := Color(0.88, 0.9, 0.9)
const SUBC := Color(0.56, 0.59, 0.61)
const SYN := Color(0.88, 0.35, 0.31)
const COLLAPSE := Color(0.435, 0.27, 0.765)   # #6f45c3（docs/397 §7.1）
const FAM := {"RED": Color("#9f2c2c"), "GREEN": Color("#1f6458"), "BLUE": Color("#214d6e"), "NONE": Color("#464646"), "ALL": Color("#6e6d6e")}
const FAM3 := [Color("#c14141"), Color("#2a5778"), Color("#1e9782")]   # 全色板的三色（PRTS 模板 conic-gradient）
const DECL_LEN := 1.6

var m                      # mech_totem
var g
var sel_l := ""
var sel_e := ""
var picks: Array = []      # 每一处自选时机选了哪项（与 m.pick_specs(sel_l) 对齐；"" = 还没选）
var focus := 0             # 键盘 / 手柄焦点（_targets 的下标）
var hover := -1
var scroll := 0.0
var _targets: Array = []   # 本帧的可点区域 [Rect2（设计坐标）, 动作 Dictionary]
var _k := 1.0
var _o := Vector2.ZERO
var decl_t := -1.0         # 宣告演出计时；< 0 = 没在演出
var decl := {}             # 演出内容 {l, e, syn}
var _t0 := 0.0


func _init(mech) -> void:
	m = mech
	g = mech.g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	sel_l = ""
	sel_e = ""
	picks = []
	focus = 0
	hover = -1
	scroll = 0.0
	decl_t = -1.0
	_t0 = Time.get_ticks_msec() / 1000.0
	# 能配的布局里第一块先选上（原作打开后要自己点；这里少点一下，仍可改）
	for it in _layout_items():
		if it[2]:
			_pick_layout(str(it[0]))
			break
	# 演示录像（--totemdemo，调试）：把本因与自选时机也先选上，截图看得到完整的拼合状态
	if Array(Cfg.dev_args()).any(func(x): return str(x).begins_with("--totemdemo")) and sel_l != "":
		for it in _effect_items():
			if it[2] and (sel_e == "" or m.synergy(sel_l, str(it[0]))):
				sel_e = str(it[0])
		for i in picks.size():
			var of: Array = m.pick_specs(sel_l)[i]
			picks[i] = str(of[of.size() - 1])
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	m._end_panel()


# ---------------- 数据 ----------------

## [[bid, n, 能配], …]：同名合并 ×n，能配的排前（mech._grouped）
func _layout_items() -> Array:
	var out: Array = []
	for it in m._grouped(m.layouts(), func(lid): return m.effects().any(func(e): return m.why_not(lid, e) == "")):
		var lid: String = it[0]
		out.append([lid, int(it[1]), m.effects().any(func(e): return m.why_not(lid, e) == "")])
	return out


func _effect_items() -> Array:
	var out: Array = []
	for it in m._grouped(m.effects(), func(eid): return sel_l != "" and m.why_not(sel_l, eid) == ""):
		var eid: String = it[0]
		out.append([eid, int(it[1]), sel_l != "" and m.why_not(sel_l, eid) == ""])
	return out


func _pick_layout(lid: String) -> void:
	sel_l = lid
	picks = []
	for _s in m.pick_specs(lid):
		picks.append("")
	if sel_e != "" and m.why_not(sel_l, sel_e) != "":
		sel_e = ""


func _ready_to_declare() -> bool:
	return sel_l != "" and sel_e != "" and m.why_not(sel_l, sel_e) == "" and not picks.has("")


func _declare() -> void:
	if not _ready_to_declare():
		Sfx.play("ui_move", -6.0, 0.7)
		return
	Sfx.play("ui_ok", -6.0)
	decl = {"l": sel_l, "e": sel_e, "syn": m.synergy(sel_l, sel_e)}
	m.declare(sel_l, sel_e, picks.duplicate())
	decl_t = 0.0
	queue_redraw()


# ---------------- 输入 ----------------

func _to_design(p: Vector2) -> Vector2:
	return (p - _o) / _k


func _hit(p: Vector2) -> int:
	var d := _to_design(p)
	for i in _targets.size():
		if (_targets[i][0] as Rect2).has_point(d):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var h := _hit(event.position)
		if h != hover:
			hover = h
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if decl_t >= 0.0:
			_end_decl()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var h2 := _hit(event.position)
			if h2 >= 0:
				focus = h2
				_act(_targets[h2][1])
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll += 40.0
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll = maxf(0.0, scroll - 40.0)
			queue_redraw()
	accept_event()


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = Pad.kc(event)
	get_viewport().set_input_as_handled()
	if decl_t >= 0.0:
		_end_decl()
		return
	var n := _targets.size()
	if k == KEY_ESCAPE or k == KEY_T or k == KEY_BACKSPACE:
		_cancel()
	elif n > 0 and (k == KEY_DOWN or k == KEY_RIGHT or k == KEY_S or k == KEY_D):
		focus = (focus + 1) % n
		Sfx.play("ui_move", -6.0)
	elif n > 0 and (k == KEY_UP or k == KEY_LEFT or k == KEY_W or k == KEY_A):
		focus = (focus - 1 + n) % n
		Sfx.play("ui_move", -6.0)
	elif n > 0 and (k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE):
		_act(_targets[clampi(focus, 0, n - 1)][1])
	queue_redraw()


func _cancel() -> void:
	Sfx.play("ui_move", -6.0)
	close()


func _act(a: Dictionary) -> void:
	match str(a.get("kind", "")):
		"layout":
			if not a.get("ok", true):
				Sfx.play("ui_move", -6.0, 0.7)
				return
			Sfx.play("ui_ok", -8.0)
			_pick_layout(str(a.id))
		"cause":
			if not a.get("ok", true):
				Sfx.play("ui_move", -6.0, 0.7)
				return
			Sfx.play("ui_ok", -8.0)
			sel_e = str(a.id)
		"timing":
			Sfx.play("ui_ok", -8.0)
			picks[int(a.slot)] = str(a.opt)
		"declare":
			_declare()
		"back":
			_cancel()
	queue_redraw()


func _end_decl() -> void:
	decl_t = -1.0
	close()


func _process(delta: float) -> void:
	if not visible:
		return
	if decl_t >= 0.0:
		decl_t += delta
		if decl_t >= DECL_LEN:
			_end_decl()
			return
	queue_redraw()


# ---------------- 画 ----------------

func _draw() -> void:
	var vs := size
	_k = minf(vs.x / DW, vs.y / DH)
	_o = ((vs - Vector2(DW, DH) * _k) / 2.0).round()
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.016, 0.02, 0.78))
	draw_set_transform(_o, 0.0, Vector2(_k, _k))
	_targets = []
	if decl_t >= 0.0:
		_draw_decl()
	else:
		_draw_top()
		_draw_left()
		_draw_map()
		_draw_bottom()
		focus = clampi(focus, 0, maxi(0, _targets.size() - 1))
		if not _targets.is_empty() and (Pad.using or g.kb_nav):
			var fr: Rect2 = (_targets[focus][0] as Rect2).grow(3.0)
			draw_rect(fr, Color(1, 1, 1, 0.55), false, 1.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## 按宽度截断（超出加「…」）
func _clip(s: String, sz: int, w: float) -> String:
	if _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x <= w:
		return s
	var t := s
	while t.length() > 1 and _font().get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"


## 右对齐（UI.text 不给宽度时对齐无效）：量宽后左移
func _rtext(pos: Vector2, s: String, sz: int, col: Color) -> void:
	var w := _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x
	UI.text(self, _font(), pos - Vector2(w, 0), s, sz, col)


func _font() -> Font:
	return g.font


func _serif() -> Font:
	return g.panel_ui.serif if g.panel_ui != null and g.panel_ui.serif != null else g.font


func _plate(r: Rect2, col: Color, a: float) -> void:
	# 钢板：上浅下深 + 一道顶部高光
	var c0 := Color(0.12, 0.15, 0.17, a)
	var c1 := Color(0.04, 0.055, 0.067, a)
	draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([c0, c0, c1, c1]))
	if col.a > 0.0:
		# 族色斜纹带：左浓右淡
		var w := minf(200.0, r.size.x)
		var f0 := Color(col, 0.92 * a)
		var f1 := Color(col, 0.0)
		draw_polygon(PackedVector2Array([r.position, r.position + Vector2(w, 0), r.position + Vector2(w, r.size.y), r.position + Vector2(0, r.size.y)]), PackedColorArray([f0, f1, f1, f0]))
		var x := r.position.x - r.size.y
		while x < r.position.x + w:
			var p0 := Vector2(maxf(r.position.x, x), r.end.y - maxf(0.0, r.position.x - x))
			var p1 := Vector2(minf(r.position.x + w, x + r.size.y), r.position.y + maxf(0.0, (x + r.size.y) - (r.position.x + w)))
			draw_line(p0, p1, Color(0, 0, 0, 0.12 * a * (1.0 - (x - r.position.x) / w)), 2.0)
			x += 7.0
	draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(1, 1, 1, 0.22 * a), 1.0)
	draw_line(r.position + Vector2(0, r.size.y), r.end, Color(0, 0, 0, 0.7 * a), 1.0)


func _chamfer(r: Rect2, col: Color, w := 1.5, c := 12.0) -> void:
	var p := PackedVector2Array([r.position, r.position + Vector2(r.size.x - c, 0), r.position + Vector2(r.size.x, c), r.end, r.position + Vector2(c / 2.0, r.size.y), r.position + Vector2(0, r.size.y - c / 2.0), r.position])
	draw_polyline(p, col, w)


func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])


## 板图标（贴图交付前的程序画法）：族色菱形 + 白边 + 内菱；全色三色分块
func _board_icon(bid: String, c: Vector2, r: float, a := 1.0) -> void:
	var col: String = str(m.boards.get(bid, {}).get("color", "NONE"))
	draw_colored_polygon(_diamond(c, r + 3.0), Color(0.02, 0.03, 0.04, a))
	if col == "ALL":
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c]), Color(FAM3[0], a))
		draw_colored_polygon(PackedVector2Array([c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c]), Color(FAM3[2], a))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r), c]), Color(FAM3[1], a))
	else:
		draw_colored_polygon(_diamond(c, r), Color(FAM.get(col, FAM.NONE), a))
	var rim := _diamond(c, r)
	rim.append(rim[0])
	draw_polyline(rim, Color(1, 1, 1, 0.9 * a), 2.0)
	var inner := _diamond(c, r * 0.45)
	inner.append(inner[0])
	draw_polyline(inner, Color(1, 1, 1, 0.55 * a), 1.5)


func _half_diamond(c: Vector2, r: float, top: bool) -> void:
	var p := _diamond(c, r)
	p.append(p[0])
	draw_polyline(p, INK, 1.2)
	if top:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r), c + Vector2(r, 0)]), INK)
	else:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, r), c + Vector2(r, 0)]), INK)


func _torn(r: Rect2, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var n := 20
	for i in n + 1:
		pts.append(r.position + Vector2(r.size.x * i / float(n), rng.randf_range(0.0, 3.0)))
	for i in range(n, -1, -1):
		pts.append(r.position + Vector2(r.size.x * i / float(n), r.size.y - rng.randf_range(0.0, 3.0)))
	pts[0].x -= rng.randf_range(4.0, 10.0)
	UI.fill_poly(self, pts, Color(0.11, 0.135, 0.16, 0.88))
	for i in 14:
		draw_circle(r.position + Vector2(rng.randf_range(10, r.size.x - 6), rng.randf_range(0, r.size.y)), rng.randf_range(0.5, 1.2), Color(0.9, 0.93, 0.95, rng.randf_range(0.2, 0.5)))


func _draw_top() -> void:
	draw_rect(Rect2(0, 0, DW, 44), Color(0.03, 0.04, 0.05, 0.98))
	draw_line(Vector2(0, 44), Vector2(DW, 44), Color(1, 1, 1, 0.12), 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(14, 22), Vector2(24, 12), Vector2(24, 32)]), INK)
	_targets.append([Rect2(4, 4, 30, 36), {"kind": "back"}])
	UI.text(self, _font(), Vector2(38, 29), "密文宣告", 18, INK)
	UI.en(self, _font(), Vector2(124, 22), "TOTEM", 10, Color(1, 1, 1, 0.8), 2.0)
	UI.en(self, _font(), Vector2(124, 35), "DECLARATION", 7, SUBC, 1.5)
	# 坍缩值：等级菱格（8 格），右侧数值（宣告后 −1 的预告）
	var cm = g.mech("collapse")
	if cm != null:
		var x := DW - 330.0
		UI.text(self, _font(), Vector2(x, 24), "坍缩值", 13, INK)
		UI.en(self, _font(), Vector2(x, 37), "COLLAPSE", 7, SUBC, 1.5)
		for i in 8:
			var c := Vector2(x + 70 + i * 17, 22)
			if i < int(cm.level):
				draw_colored_polygon(_diamond(c, 7), COLLAPSE)
			else:
				var p := _diamond(c, 7)
				p.append(p[0])
				draw_polyline(p, Color(1, 1, 1, 0.25), 1.0)
		var v := int(floor(float(cm.value)))
		UI.text(self, _font(), Vector2(x + 220, 28), ("%d → %d" % [v, maxi(0, v - 1)]) if _ready_to_declare() else str(v), 14, INK)


func _group_head(x: float, y: float, w: float, cn: String, sub: String, en: String, top: bool, rune: String, seed: int) -> void:
	_torn(Rect2(x - 12, y, w * 0.62, 32), seed)
	_half_diamond(Vector2(x + 12, y + 16), 9, top)
	UI.text(self, _font(), Vector2(x + 30, y + 23), cn, 19, INK)
	var sx: float = x + 30 + _font().get_string_size(cn, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(19)).x + 10.0
	UI.text(self, _font(), Vector2(sx, y + 15), sub, 11, SUBC)
	UI.en(self, _font(), Vector2(sx, y + 28), en, 8, SUBC, 1.5)
	Runes.draw(self, Vector2(x + 196, y + 24), rune, 17, Color(0.88, 0.9, 0.91, 0.78))
	draw_line(Vector2(x, y + 36), Vector2(x + w, y + 36), Color(1, 1, 1, 0.3), 1.0)
	draw_line(Vector2(x, y + 36), Vector2(x + 60, y + 36), Color(1, 1, 1, 0.9), 2.0)


func _row(x: float, y: float, w: float, idx: int, bid: String, n: int, ok: bool, sel: bool, kind: String) -> void:
	var h := 64.0
	var b: Dictionary = m.boards.get(bid, {})
	var col: Color = FAM.get(str(b.get("color", "NONE")), FAM.NONE)
	var a := 1.0 if ok else 0.4
	var r := Rect2(x, y, w, h)
	_plate(r, col, a * (1.08 if sel else 1.0))
	var hot := _targets.size() == hover
	if sel:
		_chamfer(r, Color(1, 1, 1, 0.92), 1.5)
	elif hot and ok:
		_chamfer(r, Color(1, 1, 1, 0.35), 1.0)
	var ic := Vector2(x + 40, y + h / 2.0)
	_board_icon(bid, ic, 20.0, a)
	if sel:
		for rr in [28.0, 33.0]:
			var p := _diamond(ic, rr)
			p.append(p[0])
			draw_polyline(p, Color(1, 1, 1, 0.85 if rr < 30.0 else 0.4), 1.2)
		for sx in [-1.0, 1.0]:
			var ax: float = ic.x + sx * 40.0
			draw_colored_polygon(PackedVector2Array([Vector2(ax + sx * 6.0, ic.y), Vector2(ax, ic.y - 4), Vector2(ax, ic.y + 4)]), INK)
	var tx := x + 96.0
	UI.en(self, _font(), Vector2(tx, y + 16), "%02d" % idx, 10, Color(1, 1, 1, 0.55 * a), 1.0)
	UI.en(self, _font(), Vector2(tx + 22, y + 16), "%s · %s" % ["LAYOUT" if kind == "layout" else "CAUSE", str(b.get("color", ""))], 7, Color(0.8, 0.82, 0.84, 0.5 * a), 1.0)
	var nm: String = str(b.get("name", bid))
	UI.text(self, _font(), Vector2(tx, y + 42), nm, 16, Color(INK, a))
	if n > 1:
		var nx: float = tx + _font().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(16)).x + 16.0
		draw_colored_polygon(_diamond(Vector2(nx, y + 36), 9), Color(0.02, 0.03, 0.04, a))
		var dp := _diamond(Vector2(nx, y + 36), 9)
		dp.append(dp[0])
		draw_polyline(dp, Color(INK, a), 1.0)
		UI.text(self, _font(), Vector2(nx - 9, y + 40), str(n), 9, Color(INK, a), HORIZONTAL_ALIGNMENT_CENTER, 18)
	var desc := ""
	var syn := false
	if kind == "layout":
		desc = "时机：" + m.timing_text(bid)
	else:
		syn = sel_l != "" and ok and m.synergy(sel_l, bid)
		desc = m.effect_text(bid, false)
	var ex := x + 206.0
	var dw := w - 216.0
	if syn:
		# 协语行：普通效果一行 + 协语一行，各自按宽度截断（不出左栏）
		UI.text(self, _font(), Vector2(ex, y + 28), _clip(desc, 12, dw), 12, Color(INK, a))
		UI.text(self, _font(), Vector2(ex, y + 48), _clip("【协语】" + str(m.effect_text(bid, true)), 11, dw), 11, SYN)
	else:
		var fd: Dictionary = UI.fit(_font(), desc, dw, 38.0, [12, 11])
		UI.draw_fit(self, _font(), Vector2(ex, y + 22.0), fd, Color(INK, a))
	if not ok:
		_rtext(Vector2(x + w - 12, y + h - 8), "无可配布局" if kind == "cause" else "手里没有能配的本因", 10, SUBC)
	if sel:
		_rtext(Vector2(x + w - 14, y + 16), "已选", 11, INK)
	_targets.append([r, {"kind": kind, "id": bid, "ok": ok}])


func _draw_left() -> void:
	var colw := 424.0
	draw_rect(Rect2(0, 44, colw, DH - 44 - 84), Color(0.03, 0.04, 0.05, 0.62))
	draw_line(Vector2(colw, 44), Vector2(colw, DH - 84), Color(1, 1, 1, 0.22), 1.0)
	var L := _layout_items()
	var E := _effect_items()
	var need: float = 44.0 + L.size() * 68.0 + 10.0 + 44.0 + maxi(1, E.size()) * 68.0
	var room: float = DH - 84.0 - 54.0
	scroll = clampf(scroll, 0.0, maxf(0.0, need - room))
	var y: float = 54.0 - scroll
	var x := 10.0
	var w := colw - 22.0
	_group_head(x, y, w, "布局", "艾塔布局", "LAYOUT", true, Runes.HEAD.layout, 71)
	y += 44.0
	for i in L.size():
		_row(x, y, w, i + 1, str(L[i][0]), int(L[i][1]), bool(L[i][2]), str(L[i][0]) == sel_l, "layout")
		y += 68.0
	y += 10.0
	_group_head(x, y, w, "本因", "法玛谋篇", "CAUSE", false, Runes.HEAD.cause, 72)
	y += 44.0
	if E.is_empty():
		UI.text(self, _font(), Vector2(x + 12, y + 30), "收集密文以窥探萨米的意志", 13, SUBC)   # 原作本因栏为空时的提示（17173 截图）
	for i in E.size():
		_row(x, y, w, i + 1, str(E[i][0]), int(E[i][1]), bool(E[i][2]), str(E[i][0]) == sel_e, "cause")
		y += 68.0


func _node(r: Rect2, label: String, state: String, act: Dictionary) -> void:
	var hot := _targets.size() == hover
	var a := 1.0 if state != "normal" else 0.65
	_plate(r, Color(0, 0, 0, 0), a)
	_chamfer(r, Color(1, 1, 1, 0.92 if state != "normal" else (0.45 if hot else 0.2)), 1.5 if state != "normal" else 1.0, 8.0)
	var dc := Vector2(r.position.x + 14, r.position.y + r.size.y / 2.0)
	if state != "normal":
		draw_colored_polygon(_diamond(dc, 5), INK)
	else:
		var p := _diamond(dc, 5)
		p.append(p[0])
		draw_polyline(p, Color(INK, 0.6), 1.0)
	UI.text(self, _font(), Vector2(r.position.x + 26, r.position.y + r.size.y / 2.0 + 5), label, 13, INK if state != "normal" else SUBC)
	if state == "chosen":
		var c := r.get_center()
		for k in range(-2, 3):
			var o := k * 5.0
			draw_line(Vector2(c.x - 54 + o, c.y - 40), Vector2(c.x - 32 + o, c.y - 24), Color(0.9, 0.92, 0.94, 0.6), 1.0)
			draw_line(Vector2(c.x + 54 + o, c.y + 40), Vector2(c.x + 32 + o, c.y + 24), Color(0.9, 0.92, 0.94, 0.6), 1.0)
		_rtext(Vector2(r.end.x - 8, r.position.y + 14), "◆ 已定", 10, INK)
	if not act.is_empty():
		_targets.append([r, act])


func _draw_map() -> void:
	var x0 := 470.0
	var y0 := 96.0
	UI.en(self, _font(), Vector2(x0, y0), "TIMING", 10, Color(1, 1, 1, 0.6), 2.0)
	UI.text(self, _font(), Vector2(x0 + 60, y0 + 1), "时机", 13, SUBC)
	draw_line(Vector2(x0, y0 + 12), Vector2(DW - 40, y0 + 12), Color(1, 1, 1, 0.15), 1.0)
	if sel_l == "":
		UI.text(self, _font(), Vector2(x0, y0 + 60), "先在左侧选一块布局", 14, SUBC)
		return
	var specs: Array = m.pick_specs(sel_l)
	var bname: String = str(m.boards[sel_l].get("name", ""))
	if specs.is_empty():
		_node(Rect2(x0, y0 + 40, 300, 54), m.timing_text(sel_l), "lit", {})
		UI.text(self, _font(), Vector2(x0, y0 + 124), "布局「%s」的时机是固定的" % bname, 12, SUBC)
	else:
		var y := y0 + 40.0
		for si in specs.size():
			var of: Array = specs[si]
			UI.text(self, _font(), Vector2(x0, y - 8), "第 %d 处 · 自选" % (si + 1) if specs.size() > 1 else "自选时机", 11, SUBC)
			var xx := x0
			var prev := Vector2.ZERO
			for oi in of.size():
				var opt := str(of[oi])
				var r := Rect2(xx, y, 170, 50)
				var st := "chosen" if picks[si] == opt else "lit"
				if prev != Vector2.ZERO:
					draw_line(prev, Vector2(r.position.x, r.position.y + 25), Color(1, 1, 1, 0.35), 1.2)
					draw_colored_polygon(_diamond((prev + Vector2(r.position.x, r.position.y + 25)) / 2.0, 2.5), Color(1, 1, 1, 0.5))
				_node(r, str(m.TIMING_CN.get(opt, opt)), st, {"kind": "timing", "slot": si, "opt": opt})
				prev = Vector2(r.end.x, r.position.y + 25)
				xx += 210.0
			y += 96.0
		UI.text(self, _font(), Vector2(x0, y + 4), "布局「%s」：点节点自选时机" % bname, 12, SUBC)
	# 本因效果预览
	if sel_e != "":
		var syn: bool = m.synergy(sel_l, sel_e)
		var py := 420.0
		UI.en(self, _font(), Vector2(x0, py), "EFFECT", 10, Color(1, 1, 1, 0.6), 2.0)
		UI.text(self, _font(), Vector2(x0 + 64, py + 1), "本因 · " + str(m.boards[sel_e].get("name", "")), 13, SUBC)
		var f: Dictionary = UI.fit(_font(), str(m.effect_text(sel_e, false)), 700.0, 60.0, [14, 13])
		UI.draw_fit(self, _font(), Vector2(x0, py + 18), f, INK)
		if syn:
			UI.text(self, _font(), Vector2(x0, py + 80), "【柯瓦狄协语】" + m.effect_text(sel_e, true), 13, SYN)


func _draw_bottom() -> void:
	var y := DH - 84.0
	draw_rect(Rect2(0, y, DW, 84), Color(0.03, 0.04, 0.05, 0.94))
	draw_line(Vector2(0, y), Vector2(DW, y), Color(1, 1, 1, 0.35), 1.0)
	var cx := 50.0
	# 拼合槽：布局上 / 本因下两枚菱形顶点相接
	for pair in [[sel_l, y + 22.0], [sel_e, y + 62.0]]:
		if str(pair[0]) != "":
			_board_icon(str(pair[0]), Vector2(cx, pair[1]), 17.0)
		else:
			var p := _diamond(Vector2(cx, pair[1]), 19.0)
			p.append(p[0])
			draw_polyline(p, Color(1, 1, 1, 0.3), 1.2)
	var tx := 104.0
	if _ready_to_declare():
		var nm := "%s · %s" % [m.boards[sel_l].get("name", ""), m.boards[sel_e].get("name", "")]
		UI.text(self, _font(), Vector2(tx, y + 26), nm, 15, INK)
		var tt: String = "时机：" + str(m.timing_text(sel_l))
		if not picks.is_empty():
			tt = "时机：" + " / ".join(PackedStringArray(picks.map(func(p): return str(m.TIMING_CN.get(p, p)))))
		UI.text(self, _font(), Vector2(tx + _font().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15)).x + 12.0, y + 26), tt, 12, SUBC)
		if m.synergy(sel_l, sel_e):
			UI.text(self, _font(), Vector2(tx, y + 54), "【柯瓦狄协语】", 13, SYN)
			UI.text(self, _font(), Vector2(tx + _font().get_string_size("【柯瓦狄协语】", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13)).x, y + 54), m.effect_text(sel_e, true), 13, INK)
		else:
			UI.text(self, _font(), Vector2(tx, y + 54), m.effect_text(sel_e, false), 13, INK)
	else:
		UI.text(self, _font(), Vector2(tx, y + 48), "密文宣告可降低坍缩值。使用同色密文组合可以触发协语，使效果增强", 13, SUBC)   # 原作底栏提示（17173 截图）
	# 按钮（原作：未选满灰「拼合本因和布局」→ 选满「✓开始宣告」，无底板）
	var br := Rect2(DW - 260, y + 14, 240, 56)
	var ok := _ready_to_declare()
	var c := Vector2(br.position.x + 26, br.position.y + 28)
	if ok:
		draw_circle(c, 19.0, Color(0.91, 0.93, 0.95))
		draw_polyline(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(10, -7)]), Color(0.02, 0.03, 0.04), 3.0)
		UI.text(self, _font(), Vector2(br.position.x + 56, br.position.y + 32), "开始宣告", 24, INK)
		UI.text(self, _font(), Vector2(br.position.x + 58, br.position.y + 50), "坍缩值 −1", 10, SUBC)
	else:
		draw_circle(c, 17.0, Color(0.35, 0.38, 0.4))
		UI.text(self, _font(), Vector2(br.position.x + 52, br.position.y + 34), "拼合本因和布局", 17, SUBC)
	_targets.append([br, {"kind": "declare"}])


## 宣告演出（照原作截图：压暗 → 大菱形多重线框 + 交叉线束 + 两侧菱圈 → 布局上顶点、本因下顶点 → 协语小字）
func _draw_decl() -> void:
	var u := clampf(decl_t / 0.35, 0.0, 1.0)
	var fade := clampf((DECL_LEN - decl_t) / 0.3, 0.0, 1.0)
	var a := u * fade
	var c := Vector2(DW / 2.0, 330.0)
	for side in [-1.0, 1.0]:
		for o in [Vector2(200, -70), Vector2(200, 70), Vector2(300, 0), Vector2(400, -70), Vector2(400, 70)]:
			var p := c + Vector2(side * o.x, o.y)
			var dp := _diamond(p, 62.0)
			dp.append(dp[0])
			draw_polyline(dp, Color(1, 1, 1, 0.16 * a), 1.0)
			draw_arc(p, 34.0, 0, TAU, 32, Color(1, 1, 1, 0.16 * a), 1.0)
	for k in range(-3, 4):
		var o2 := k * 7.0
		draw_line(Vector2(c.x - 230 + o2, c.y - 260), Vector2(c.x + 230 + o2, c.y + 260), Color(0.8, 0.82, 0.84, (0.24 if k == 0 else 0.11) * a), 1.5)
		draw_line(Vector2(c.x + 230 + o2, c.y - 260), Vector2(c.x - 230 + o2, c.y + 260), Color(0.8, 0.82, 0.84, (0.24 if k == 0 else 0.11) * a), 1.5)
	var R := 150.0 * (0.85 + 0.15 * u)
	draw_colored_polygon(_diamond(c, R), Color(0.04, 0.05, 0.06, 0.92 * a))
	for rr in [R, R + 8.0, R + 20.0]:
		var dp2 := _diamond(c, rr)
		dp2.append(dp2[0])
		draw_polyline(dp2, Color(1, 1, 1, (0.9 if rr == R else 0.35) * a), 2.0 if rr == R else 1.0)
	var col: Color = FAM.get(str(m.boards.get(decl.l, {}).get("color", "NONE")), FAM.NONE)
	for k2 in 3:
		var r2 := 60.0 - k2 * 16.0
		var tri := PackedVector2Array([c + Vector2(0, -r2), c + Vector2(r2 * 0.9, r2 * 0.6), c + Vector2(-r2 * 0.9, r2 * 0.6), c + Vector2(0, -r2)])
		draw_polyline(tri, Color(col.lightened(0.25), a), 4.0 if k2 == 0 else 2.5)
	# 两板从上下顶点合拢到位
	var dy := 176.0 + 40.0 * (1.0 - u)
	_board_icon(str(decl.l), c + Vector2(0, -dy), 30.0, a)
	_board_icon(str(decl.e), c + Vector2(0, dy), 30.0, a)
	draw_rect(Rect2(c.x - 400, c.y - 20, 800, 40), Color(0, 0, 0, 0.6 * a))
	_rtext(Vector2(c.x - 30, c.y + 6), str(m.boards.get(decl.l, {}).get("name", "")), 18, Color(1, 1, 1, a))
	UI.text(self, _font(), Vector2(c.x + 30, c.y + 6), str(m.boards.get(decl.e, {}).get("name", "")), 18, Color(1, 1, 1, a))
	for o3 in [Vector2(-6, 0), Vector2(6, 0), Vector2(0, -6), Vector2(0, 6)]:
		var dp3 := _diamond(c + o3, 5.0)
		dp3.append(dp3[0])
		draw_polyline(dp3, Color(1, 1, 1, a), 1.5)
	if bool(decl.get("syn", false)):
		var s := "触发了「%s」之柯瓦狄协语" % str(m.boards.get(decl.e, {}).get("name", ""))
		UI.text(self, _font(), Vector2(c.x - 300, c.y + 226), s, 14, Color(SYN, a), HORIZONTAL_ALIGNMENT_CENTER, 600)

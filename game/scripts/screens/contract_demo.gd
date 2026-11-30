extends Control
## 危机合约三屏原型（docs/425 §10，协调人 11-30 口径）：通道主页 / 条目板 / 合约结算（两段）。
## 先用演示数据（contract_data.DEMO_PICK），玩法接入后把 pick / 纪录 / 排行换成真数据即可。
## 调试入口：--ccdemo=hub|board|res|res1|res2（标题页 _ready 里挂上来，盖住标题）；--cctheme=sami 换萨米点缀色；
## --ccshot=<秒> 到点截图到 --shotdir 后退出（shot_cc_<屏>.png）。
const TUI = preload("res://scripts/screens/tide_ui.gd")
const CU = preload("res://scripts/screens/contract_ui.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const Character = preload("res://scripts/characters/character.gd")
const A = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const OpFig = preload("res://scripts/screens/op_figure.gd")

var mode := "hub"
var theme_id := "deep_sea"
var th: Dictionary
var font: Font
var pick: Dictionary = CD.DEMO_PICK.duplicate()
var focus_id := "active"
var t := 0.0               # 本屏打开后的秒数（动效）
var _hits: Array = []      # [Rect2, 条目 id, 级]
var _idle := {}
var best := 31             # 演示：本主题最佳
var prev_best := 12        # 演示：结算前的纪录


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = load("res://fonts/ui.ttf")
	for a in Cfg.dev_args():
		if a.begins_with("--ccdemo="):
			mode = a.substr(9)
		elif a.begins_with("--cctheme="):
			theme_id = "sami" if a.substr(10) == "sami" else "deep_sea"
	if mode == "res":
		mode = "res1"
	th = CD.THEMES[theme_id]
	for a in Cfg.dev_args():
		if a.begins_with("--ccshot="):
			var at := float(a.substr(9))
			get_tree().create_timer(at).timeout.connect(func():
				var d := "/tmp/claude-0"
				for b in Cfg.dev_args():
					if b.begins_with("--shotdir="):
						d = b.substr(10)
				get_viewport().get_texture().get_image().save_png(d + "/shot_cc_%s.png" % mode)
				get_tree().quit())


func _process(dt: float) -> void:
	t += dt
	var vr := get_viewport_rect().size
	if size != vr:
		position = Vector2.ZERO
		size = vr
	if mode == "res1" and t > 3.2 and not Cfg.dev_args().has("--ccstay"):
		_open("res2")
	queue_redraw()


func _open(m: String) -> void:
	mode = m
	t = 0.0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and mode == "board":
		for h in _hits:
			if (h[0] as Rect2).has_point(e.position):
				_toggle(str(h[1]), int(h[2]))
				return


func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed):
		return
	match (e as InputEventKey).keycode:
		KEY_1: _open("hub")
		KEY_2: _open("board")
		KEY_3: _open("res1")
		KEY_4: _open("res2")
		KEY_BACKSPACE:
			if mode == "board":
				pick.clear()


## 同条目只亮一级：点亮级 → 亮这一级（其余自动熄灭）；再点已亮的 → 取消这条。跨条目互斥按 CD.EXCLUSIVE 降级
func _toggle(id: String, tier: int) -> void:
	focus_id = id
	var e := _entry(id)
	if e.is_empty() or tier > e.lv.size() or (e.get("lock", []) as Array).has(tier):
		return
	if int(pick.get(id, 0)) == tier:
		pick.erase(id)
		return
	pick[id] = tier
	for x in CD.EXCLUSIVE:
		if id == x[0] and tier >= int(x[1]) and int(pick.get(x[2], 0)) >= int(x[3]):
			pick[x[2]] = int(x[3]) - 1
		elif id == x[2] and tier >= int(x[3]) and int(pick.get(x[0], 0)) >= int(x[1]):
			pick[x[0]] = int(x[1]) - 1


func _entry(id: String) -> Dictionary:
	for e in CD.entries(theme_id):
		if e.id == id:
			return e
	return {}


func _draw() -> void:
	var c := CU.ctx(self)
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), CU.BG)
	_hits.clear()
	match mode:
		"board": _draw_board(c, vs)
		"res1": _draw_res1(c, vs)
		"res2": _draw_res2(c, vs)
		_: _draw_hub(c, vs)


# ---------------------------------------------------------------- 公共

## 顶栏：红色短条 + 标题 + 副标题（右侧可放页码）
func _top(c: Dictionary, vs: Vector2, title: String, sub: String, page := "") -> void:
	CU.panel(self, c, Rect2(0, 0, vs.x, 60), 0, CU.PANEL)
	CU.bar_v(self, c, 32, 16, 44, 3, CU.RED)
	CU.txt(self, font, Vector2(48, 30), title, 26, CU.WHITE)
	CU.txt(self, font, Vector2(48 + CU.txt_w(font, title, 26) + 16, 31), sub, 15, CU.GREY)
	if page != "":
		TUI.ptext(self, c, Vector2(vs.x - 36, 30), page, 2.0, CU.GREY, 1, 2)
	CU.bar_h(self, c, 0, vs.x, 60, 2, CU.PANEL3)
	CU.bar_h(self, c, 0, 220, 60, 2, CU.RED)


## 底栏：返回 + 右侧主按钮
func _bottom(c: Dictionary, vs: Vector2, main_s: String, main_key: String) -> void:
	CU.panel(self, c, Rect2(0, vs.y - 64, vs.x, 64), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, vs.y - 64, 2, CU.PANEL3)
	CU.button(self, c, font, Rect2(28, vs.y - 50, 150, 38), "返回", "ESC", false, 18)
	if main_s != "":
		CU.button(self, c, font, Rect2(vs.x - 268, vs.y - 54, 240, 46), main_s, main_key, true, 22)


func _level_tag(c: Dictionary, pos: Vector2, lv: int, k: float) -> void:
	TUI.ptext(self, c, pos, str(lv), k, CU.WHITE, 1, 0)


func _op_idle(cid: String) -> Dictionary:
	if _idle.has(cid):
		return _idle[cid]
	var out := {}
	if Character.list_ids().has(cid):
		var d: Dictionary = Character.load_def(cid)
		var sp = d.get("sprites", {}).get("idle", null)
		if sp != null:
			var tn: String = sp if sp is String else sp.get("tex", "")
			var tx: Texture2D = A.tex_hi(tn)
			if tx != null:
				var frames: int = int(sp.get("frames", 0)) if sp is Dictionary else 0
				if frames <= 0:
					frames = maxi(1, tx.get_width() / tx.get_height())
				if Character.strip_mirror(d, "idle"):
					tx = A.mirror_strip(tx, frames)
				var fw: int = tx.get_width() / frames
				var ft = (sp.get("foot") if sp is Dictionary else null)
				if ft == null:
					ft = d.get("sprites", {}).get("foot", null)
				out = {"tex": tx, "fw": fw, "fh": tx.get_height(), "win": UI.op_win(fw, tx.get_height(), A.hires_of(tx), ft), "foot": ft, "frames": frames,
					"name": str(d.get("name", cid))}
	_idle[cid] = out
	return out


# ---------------------------------------------------------------- ① 通道主页

func _draw_hub(c: Dictionary, vs: Vector2) -> void:
	_top(c, vs, "危机合约", "%s · 常驻合约" % th.name, "01/03")
	# 左：赛季徽章 + 行动名
	var ec := Vector2(300, 292)
	CU.emblem(self, c, ec, 300, th)
	CU.bar_v(self, c, 120, 498, 548, 3, CU.RED)
	CU.txt(self, font, Vector2(138, 512), str(th.op), 36, CU.WHITE)
	TUI.ptext(self, c, Vector2(138 + CU.txt_w(font, str(th.op), 36) + 14, 514), "#1", 4.0, th.accent, 1, 0)
	CU.txt(self, font, Vector2(140, 546), "第一季 · 行动名为占位", 15, CU.GREY)
	CU.bar_h(self, c, 120, 560, 572, 1, CU.PANEL3)
	CU.txt(self, font, Vector2(120, 596), "通关常规后开放 · 已开放", 15, CU.GREY2)
	# 中：关卡卡片
	var cr := Rect2(620, 92, 380, 500)
	CU.panel(self, c, cr, 5, CU.PANEL, CU.PANEL3, 2)
	CU.panel(self, c, Rect2(cr.position.x + 16, cr.position.y + 16, 118, 30), 2, CU.RED, Color(0, 0, 0, 0), 0, true, false)
	CU.txt(self, font, Vector2(cr.position.x + 75, cr.position.y + 31), "常驻合约", 16, CU.WHITE, 1)
	CU.txt(self, font, Vector2(cr.position.x + 24, cr.position.y + 82), "%s · 全程" % th.name, 30, CU.WHITE)
	CU.txt(self, font, Vector2(cr.position.x + 24, cr.position.y + 116), "底板固定常规 · 条目 21 条", 15, CU.GREY)
	CU.bar_h(self, c, cr.position.x + 24, cr.end.x - 24, cr.position.y + 138, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(cr.position.x + 24, cr.position.y + 168), "最高合约等级", 17, CU.GREY)
	TUI.ptext(self, c, Vector2(cr.position.x + 24, cr.position.y + 236), str(best), 10.0, CU.WHITE, 2, 0)
	CU.txt(self, font, Vector2(cr.position.x + 150, cr.position.y + 218), "斯卡蒂", 17, CU.WHITE)
	CU.txt(self, font, Vector2(cr.position.x + 150, cr.position.y + 246), "11-29 通关", 15, CU.GREY)
	CU.tri_bar(self, c, Vector2(cr.position.x + 24, cr.position.y + 290), 30, mini(best, 30), 7, 1.0)
	_scale_ticks(c, Vector2(cr.position.x + 24, cr.position.y + 290), 7, 1.0)
	CU.bar_h(self, c, cr.position.x + 24, cr.end.x - 24, cr.position.y + 350, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(cr.position.x + 24, cr.position.y + 378), "上次合约", 15, CU.GREY)
	CU.txt(self, font, Vector2(cr.end.x - 24, cr.position.y + 378), "合约等级 %d · %d 条" % [CD.total(theme_id, pick), pick.size()], 15, CU.WHITE, 2)
	var x := cr.position.x + 24
	var shown := 0
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0 or shown >= 6:
			continue
		var r := Rect2(x + (shown % 3) * 112, cr.position.y + 396 + (shown / 3) * 30, 106, 24)
		CU.panel(self, c, r, 1, CU.PANEL2)
		CU.txt(self, font, Vector2(r.position.x + 8, r.get_center().y), str(e.short), 13, CU.WHITE)
		TUI.ptext(self, c, Vector2(r.end.x - 8, r.get_center().y), ["", "I", "II", "III"][tier], 1.0, CU.RED_HI, 1, 2)
		shown += 1
	CU.button(self, c, font, Rect2(cr.position.x + 24, cr.end.y - 70, cr.size.x - 48, 48), "进入合约", "ENTER", true, 22)
	# 右：排行
	var lr := Rect2(1018, 92, 236, 500)
	CU.panel(self, c, lr, 4, CU.PANEL, CU.PANEL3, 2)
	CU.txt(self, font, Vector2(lr.position.x + 18, lr.position.y + 30), "排行", 22, CU.WHITE)
	CU.panel(self, c, Rect2(lr.end.x - 116, lr.position.y + 16, 50, 28), 1, CU.RED)
	CU.txt(self, font, Vector2(lr.end.x - 91, lr.position.y + 30), "全部", 14, CU.WHITE, 1)
	CU.txt(self, font, Vector2(lr.end.x - 40, lr.position.y + 30), "本周", 14, CU.GREY, 1)
	CU.bar_h(self, c, lr.position.x + 14, lr.end.x - 14, lr.position.y + 54, 2, CU.PANEL3)
	var names := ["潮汐守望", "深蓝之树", "灯火未熄", "猎潮人", "礁石下的歌", "归溟", "伊比利亚旧梦"]
	var lvls := [46, 44, 41, 39, 38, 36, 35]
	for i in names.size():
		var y := lr.position.y + 80 + i * 44
		TUI.ptext(self, c, Vector2(lr.position.x + 22, y), "%02d" % (i + 1), 2.0, CU.RED_HI if i < 3 else CU.GREY, 1, 0)
		CU.panel(self, c, Rect2(lr.position.x + 52, y - 13, 26, 26), 1, CU.PANEL2)
		CU.txt(self, font, Vector2(lr.position.x + 88, y), names[i], 15, CU.WHITE)
		TUI.ptext(self, c, Vector2(lr.end.x - 18, y), str(lvls[i]), 2.0, CU.WHITE, 1, 2)
	var me := Rect2(lr.position.x + 10, lr.end.y - 60, lr.size.x - 20, 46)
	CU.panel(self, c, me, 2, CU.RED_DK, CU.RED, 1)
	CU.txt(self, font, Vector2(me.position.x + 12, me.get_center().y), "我", 16, CU.WHITE)
	CU.txt(self, font, Vector2(me.position.x + 40, me.get_center().y), "第 37 名", 15, CU.WHITE)
	TUI.ptext(self, c, Vector2(me.end.x - 12, me.get_center().y), str(best), 2.0, CU.WHITE, 1, 2)
	_bottom(c, vs, "开始", "ENTER")


## 三角条下方刻度：高压 ≈ 6 / 深潮 ≈ 18 / 30
func _scale_ticks(c: Dictionary, tl: Vector2, w: int, unit: float) -> void:
	var p := CU.P(c) * unit
	var h := (w + 1) / 2 + 1
	for m in [[6, "高压"], [18, "深潮"], [30, "30"]]:
		var x: float = tl.x + ((int(m[0]) - 1) * h + (w - 1) * 0.5) * p
		CU.bar_v(self, c, x, tl.y + h * p + 4, tl.y + h * p + 14, 1, CU.GREY2)
		CU.txt(self, font, Vector2(x, tl.y + h * p + 26), str(m[1]), 13, CU.GREY2, 1)


# ---------------------------------------------------------------- ② 条目板

const COLS := [[0, 1], [2, 3], [4]]   # 三列各放哪几组
const ROW_H := 38.0
const HEAD_H := 30.0


func _draw_board(c: Dictionary, vs: Vector2) -> void:
	_top(c, vs, "危机合约", "%s · 条目板" % th.name, "02/03")
	var total := CD.total(theme_id, pick)
	# 顶栏右侧：本主题最佳
	var br := Rect2(vs.x - 330, 10, 150, 40)
	CU.panel(self, c, br, 2, CU.PANEL2)
	CU.txt(self, font, Vector2(br.position.x + 12, br.get_center().y), "本主题最佳", 14, CU.GREY)
	TUI.ptext(self, c, Vector2(br.end.x - 12, br.get_center().y), str(best), 2.5, CU.WHITE, 1, 2)
	var all := CD.entries(theme_id)
	var x0 := 24.0
	var cw := 268.0
	for ci in COLS.size():
		var x := x0 + ci * (cw + 12.0)
		var y := 76.0
		for gi in COLS[ci]:
			CU.panel(self, c, Rect2(x, y + 6, 8, 16), 0, CU.RED)
			CU.txt(self, font, Vector2(x + 16, y + 14), CD.GROUPS[gi], 16, CU.WHITE)
			CU.bar_h(self, c, x + 22 + CU.txt_w(font, CD.GROUPS[gi], 16), x + cw, y + 13, 1, CU.PANEL3)
			y += HEAD_H
			for e in all:
				if int(e.group) != gi:
					continue
				_row(c, Rect2(x, y, cw, ROW_H - 4), e)
				y += ROW_H
			y += 6
		if ci == 2:
			_focus_box(c, Rect2(x, y + 4, cw, 628 - y - 4))
	_selected_panel(c, Rect2(868, 76, vs.x - 868 - 24, 552), total)
	# 底栏：清空 · 危机等级 + 三角条 · 开始行动
	CU.panel(self, c, Rect2(0, vs.y - 76, vs.x, 76), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, vs.y - 76, 2, CU.PANEL3)
	CU.button(self, c, font, Rect2(28, vs.y - 58, 132, 40), "返回", "ESC", false, 17)
	CU.button(self, c, font, Rect2(172, vs.y - 58, 132, 40), "清空", "BKSP", false, 17)
	CU.txt(self, font, Vector2(330, vs.y - 38), "危机等级", 16, CU.GREY)
	TUI.ptext(self, c, Vector2(408, vs.y - 38), str(total), 5.0, CU.WHITE, 1, 0)
	var bx := 408.0 + TUI.ptext_w(c, str(total), 5.0) + 22.0
	CU.tri_bar(self, c, Vector2(bx, vs.y - 54), 30, mini(total, 30), 7, 1.0)
	_scale_ticks(c, Vector2(bx, vs.y - 54), 7, 1.0)
	if total >= 18:
		CU.icon(self, c, "warn", Vector2(vs.x - 430, vs.y - 38), 1.0, CU.RED_HI)
		CU.txt(self, font, Vector2(vs.x - 410, vs.y - 48), "当前合约难度极大", 14, CU.RED_HI)
		CU.txt(self, font, Vector2(vs.x - 410, vs.y - 28), "请谨慎行动", 14, CU.RED_HI)
	CU.button(self, c, font, Rect2(vs.x - 268, vs.y - 62, 240, 48), "开始行动", "ENTER", true, 22)


## 一行条目：左图标 + 名，右 Ⅰ / Ⅱ / Ⅲ 三格
func _row(c: Dictionary, r: Rect2, e: Dictionary) -> void:
	var cur := int(pick.get(e.id, 0))
	var foc: bool = e.id == focus_id
	CU.panel(self, c, r, 2, CU.PANEL2 if (cur > 0 or foc) else CU.PANEL, CU.WHITE if foc else Color(0, 0, 0, 0), 1 if foc else 0)
	if cur > 0:
		CU.bar_v(self, c, r.position.x, r.position.y + 2, r.end.y - 2, 2, CU.RED)
	var ib := Rect2(r.position.x + 6, r.position.y + 3, r.size.y - 6, r.size.y - 6)
	CU.panel(self, c, ib, 0, Color8(8, 8, 10))
	CU.icon(self, c, str(e.icon), ib.get_center(), 1.0, CU.WHITE if cur > 0 else CU.GREY)
	CU.txt(self, font, Vector2(ib.end.x + 8, r.get_center().y), str(e.short), 15, CU.WHITE if cur > 0 else CU.GREY)
	var tw := 42.0
	var locks: Array = e.get("lock", [])
	for k in 3:
		var tier := k + 1
		var tr := Rect2(r.end.x - 6 - (3 - k) * (tw + 4) + 4, r.position.y + 3, tw, r.size.y - 6)
		if tier > e.lv.size():
			continue
		_hits.append([tr, e.id, tier])
		var roman: String = ["I", "II", "III"][k]
		if locks.has(tier):
			CU.panel(self, c, tr, 2, CU.LOCK)
			CU.icon(self, c, "lock", tr.get_center(), 1.0, CU.GREY2)
		elif tier == cur:
			CU.panel(self, c, tr, 2, CU.RED, CU.RED_HI, 1)
			TUI.ptext(self, c, Vector2(tr.position.x + 7, tr.get_center().y), roman, 1.0, CU.WHITE, 1, 0)
			TUI.ptext(self, c, Vector2(tr.end.x - 6, tr.get_center().y), str(e.lv[k]), 1.5, CU.WHITE, 1, 2)
		else:
			CU.panel(self, c, tr, 2, CU.PANEL, CU.PANEL3, 1)
			TUI.ptext(self, c, Vector2(tr.position.x + 7, tr.get_center().y), roman, 1.0, CU.GREY2, 1, 0)
			TUI.ptext(self, c, Vector2(tr.end.x - 6, tr.get_center().y), str(e.lv[k]), 1.5, CU.GREY, 1, 2)


## 焦点条目说明：全名 + 各级效果 + 校准状态
func _focus_box(c: Dictionary, r: Rect2) -> void:
	var e := _entry(focus_id)
	if e.is_empty() or r.size.y < 80:
		return
	CU.panel(self, c, r, 4, CU.PANEL, CU.PANEL3, 2)
	CU.txt(self, font, Vector2(r.position.x + 16, r.position.y + 26), str(e.name), 18, CU.WHITE)
	var st := {"ok": "已校准", "human": "待真人数据", "code": "待校准"}
	CU.txt(self, font, Vector2(r.end.x - 16, r.position.y + 26), st.get(str(e.cal), ""), 13, CU.GREY2, 2)
	CU.bar_h(self, c, r.position.x + 16, r.end.x - 16, r.position.y + 44, 1, CU.PANEL3)
	var y := r.position.y + 66
	for k in e.lv.size():
		var lit: bool = int(pick.get(e.id, 0)) == k + 1
		CU.tier_glyph(self, c, Vector2(r.position.x + 16, y - 5), k + 1, CU.RED_HI if lit else CU.GREY2, 1.0)
		TUI.ptext(self, c, Vector2(r.position.x + 62, y), str(e.lv[k]), 1.5, CU.WHITE if lit else CU.GREY, 1, 2)
		var lines := _wrap(str(e.fx[k]), r.size.x - 92, 14)
		for li in lines.size():
			CU.txt(self, font, Vector2(r.position.x + 74, y + li * 20), lines[li], 14, CU.WHITE if lit else CU.GREY)
		y += 20 * lines.size() + 10


func _wrap(s: String, w: float, sz: int) -> Array:
	var out := []
	var cur := ""
	for ch in s:
		if CU.txt_w(font, cur + ch, sz) > w and cur != "":
			out.append(cur)
			cur = ch
		else:
			cur += ch
	if cur != "":
		out.append(cur)
	return out


## 右栏：已选效果（▲ 分数 + 效果文字）+ 分组小计
func _selected_panel(c: Dictionary, r: Rect2, total: int) -> void:
	CU.panel(self, c, r, 5, Color8(14, 14, 16), CU.PANEL3, 2)
	CU.panel(self, c, Rect2(r.position.x + 2 * CU.P(c), r.position.y + 2 * CU.P(c), r.size.x - 4 * CU.P(c), 44), 0, CU.RED_DK, Color(0, 0, 0, 0), 0, false, false)
	CU.txt(self, font, Vector2(r.position.x + 18, r.position.y + 26), "已选合约", 18, CU.WHITE)
	CU.txt(self, font, Vector2(r.end.x - 18, r.position.y + 26), "%d 条" % pick.size(), 15, CU.WHITE, 2)
	var y := r.position.y + 70
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var lv: int = e.lv[tier - 1]
		var tag := Rect2(r.position.x + 14, y - 12, 48, 24)
		CU.panel(self, c, tag, 1, CU.WHITE)
		CU.ptri(self, c, Vector2(tag.position.x + 6, tag.get_center().y - 2 * CU.P(c)), 5, true, CU.RED)
		TUI.ptext(self, c, Vector2(tag.end.x - 6, tag.get_center().y), str(lv), 1.5, Color8(20, 20, 24), 1, 2)
		var lines := _wrap(str(e.fx[tier - 1]), r.size.x - 96, 15)
		for li in lines.size():
			CU.txt(self, font, Vector2(r.position.x + 74, y + li * 21), lines[li], 15, CU.WHITE)
		y += 21 * lines.size() + 12
	# 分组小计
	var gs := CD.group_sums(theme_id, pick)
	var gy := r.end.y - 128
	CU.bar_h(self, c, r.position.x + 14, r.end.x - 14, gy - 14, 2, CU.PANEL3)
	for gi in 5:
		var yy := gy + gi * 22
		CU.txt(self, font, Vector2(r.position.x + 18, yy), CD.GROUPS[gi], 13, CU.GREY)
		var bx := r.position.x + 110
		for k in mini(int(gs[gi]), 24):
			CU.panel(self, c, Rect2(bx + k * 9, yy - 5, 6, 10), 0, CU.RED)
		TUI.ptext(self, c, Vector2(r.end.x - 18, yy), str(gs[gi]), 1.5, CU.WHITE if int(gs[gi]) > 0 else CU.GREY2, 1, 2)


# ---------------------------------------------------------------- ③ 合约结算 · 第一段

func _draw_res1(c: Dictionary, vs: Vector2) -> void:
	var total := CD.total(theme_id, pick)
	var sweep := clampf(t / 0.45, 0.0, 1.0)
	sweep = 1.0 - pow(1.0 - sweep, 3.0)
	# 背景大字「结算」
	CU.txt(self, font, Vector2(vs.x * 0.62, vs.y * 0.5), "结算", 260, Color(1, 1, 1, 0.04), 1)
	# 红色斜带：从左外扫进来
	var off := (1.0 - sweep) * -900.0
	var band := PackedVector2Array([Vector2(260 + off, -20), Vector2(640 + off, -20), Vector2(260 + off, vs.y + 20), Vector2(-120 + off, vs.y + 20)])
	draw_colored_polygon(band, CU.RED)
	var band2 := PackedVector2Array([Vector2(660 + off, -20), Vector2(700 + off, -20), Vector2(320 + off, vs.y + 20), Vector2(280 + off, vs.y + 20)])
	draw_colored_polygon(band2, CU.RED_DK)
	if sweep < 0.6:
		return
	var fade := clampf((t - 0.3) / 0.35, 0.0, 1.0)
	# 左：分组得分（深色切角块压在红带上）
	var gr := Rect2(70, 150, 430, 380)
	CU.panel(self, c, gr, 5, Color(CU.BG, 0.94 * fade), Color(CU.WHITE, 0.9 * fade), 1)
	CU.txt(self, font, Vector2(gr.position.x + 24, gr.position.y + 32), "分组得分", 20, Color(CU.WHITE, fade))
	CU.bar_h(self, c, gr.position.x + 24, gr.end.x - 24, gr.position.y + 54, 2, Color(CU.PANEL3, fade))
	var gs := CD.group_sums(theme_id, pick)
	var gmax := 0
	for v in gs:
		gmax = maxi(gmax, int(v))
	for gi in 5:
		var y := gr.position.y + 94 + gi * 56
		CU.txt(self, font, Vector2(gr.position.x + 24, y), CD.GROUPS[gi], 17, Color(CU.WHITE if int(gs[gi]) > 0 else CU.GREY, fade))
		var grow := clampf((t - 0.6 - gi * 0.08) / 0.4, 0.0, 1.0)
		var n := int(round(int(gs[gi]) * grow))
		var bx := gr.position.x + 138
		CU.panel(self, c, Rect2(bx, y - 9, 214, 18), 0, Color(CU.PANEL2, fade))
		for k in mini(n, 16):
			CU.panel(self, c, Rect2(bx + 2 + k * 13.3, y - 7, 10, 14), 0, Color(CU.RED, fade))
		TUI.ptext(self, c, Vector2(gr.end.x - 24, y), str(n), 3.0, Color(CU.WHITE if n > 0 else CU.GREY2, fade), 1, 2)
	# 右：合约等级大数字
	var cx := 900.0
	var cnt := int(round(total * clampf((t - 0.5) / 0.9, 0.0, 1.0)))
	CU.txt(self, font, Vector2(cx, 176), "合约等级", 24, Color(CU.GREY, fade), 1)
	TUI.ptext(self, c, Vector2(cx, 300), str(cnt), 18.0, Color(CU.WHITE, fade), 2, 1)
	# 括号
	var bw := TUI.ptext_w(c, str(total), 18.0, 2) * 0.5 + 34.0
	for s in [-1.0, 1.0]:
		var bxx: float = cx + s * bw - (8.0 if s > 0 else 0.0)
		CU.bar_v(self, c, bxx, 222, 380, 3, Color(CU.RED, fade))
		CU.bar_h(self, c, bxx - (14.0 if s > 0 else 0.0), bxx + (8.0 if s > 0 else 22.0), 222, 3, Color(CU.RED, fade))
		CU.bar_h(self, c, bxx - (14.0 if s > 0 else 0.0), bxx + (8.0 if s > 0 else 22.0), 372, 3, Color(CU.RED, fade))
	if t > 1.5 and total > prev_best:
		var nr := Rect2(cx - 62, 400, 124, 32)
		CU.panel(self, c, nr, 2, CU.RED)
		CU.txt(self, font, nr.get_center(), "新纪录", 18, CU.WHITE, 1)
		CU.txt(self, font, Vector2(cx, 452), "合约纪录  %d → %d" % [prev_best, total], 17, CU.GREY, 1)
	CU.tri_bar(self, c, Vector2(cx - 159, 486), 30, mini(cnt, 30), 7, 1.0)
	CU.txt(self, font, Vector2(cx, 548), "斯卡蒂 · 通关 · 10:48", 16, Color(CU.GREY, fade), 1)
	if t > 1.6:
		CU.button(self, c, font, Rect2(vs.x - 228, vs.y - 64, 200, 42), "继续", "ENTER", false, 18)


# ---------------------------------------------------------------- ③ 合约结算 · 第二段：合约签名卡

const SQUAD := ["skadi", "mizuki", "gladiia", "exusiai", "lappland", "saria"]


func _draw_res2(c: Dictionary, vs: Vector2) -> void:
	var total := CD.total(theme_id, pick)
	var slide := clampf(t / 0.35, 0.0, 1.0)
	slide = 1.0 - pow(1.0 - slide, 3.0)
	# 顶部完成带
	CU.panel(self, c, Rect2(0, 0, vs.x, 56), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, 56, 2, CU.RED)
	CU.txt(self, font, Vector2(36, 28), "危机等级 已完成", 18, CU.GREY)
	TUI.ptext(self, c, Vector2(36 + CU.txt_w(font, "危机等级 已完成", 18) + 14, 29), str(total), 3.0, CU.WHITE, 1, 0)
	CU.txt(self, font, Vector2(vs.x - 36, 28), "合约纪录  %d ▶ %d" % [prev_best, total], 18, th.accent, 2)
	# 左栏：签名卡
	var lx := 36.0 - (1.0 - slide) * 400.0
	var lr := Rect2(lx, 76, 470, 560)
	CU.panel(self, c, lr, 6, CU.PANEL, CU.PANEL3, 2)
	var eb := Rect2(lr.position.x + 18, lr.position.y + 18, lr.size.x - 36, 132)
	CU.panel(self, c, eb, 3, Color8(12, 22, 28) if theme_id == "deep_sea" else Color8(24, 28, 34), Color(th.accent, 0.5), 1)
	CU.emblem(self, c, Vector2(eb.position.x + 74, eb.get_center().y + 4), 116, th, Color8(12, 22, 28) if theme_id == "deep_sea" else Color8(24, 28, 34))
	CU.txt(self, font, Vector2(eb.position.x + 150, eb.position.y + 42), "%s #1" % th.op, 24, CU.WHITE)
	CU.txt(self, font, Vector2(eb.position.x + 150, eb.position.y + 76), "%s · 常驻合约" % th.name, 16, CU.GREY)
	CU.txt(self, font, Vector2(eb.position.x + 150, eb.position.y + 104), "结局二 · 剩余生命 41%", 15, CU.GREY)
	# 危机等级
	var ly := lr.position.y + 176
	CU.txt(self, font, Vector2(lr.position.x + 22, ly), "危机等级", 16, CU.GREY)
	TUI.ptext(self, c, Vector2(lr.position.x + 22, ly + 48), str(total), 8.0, CU.WHITE, 2, 0)
	CU.tri_bar(self, c, Vector2(lr.position.x + 146, ly + 26), 24, mini(total, 24), 7, 1.0)
	CU.bar_h(self, c, lr.position.x + 18, lr.end.x - 18, ly + 88, 2, CU.PANEL3)
	# 已处理合约
	CU.txt(self, font, Vector2(lr.position.x + 22, ly + 112), "已处理合约", 16, CU.GREY)
	var gi := 0
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var tr := Rect2(lr.position.x + 22 + (gi % 6) * 72, ly + 132 + (gi / 6) * 72, 64, 64)
		CU.panel(self, c, tr, 2, Color8(8, 8, 10), CU.WHITE, 2)
		CU.icon(self, c, str(e.icon), tr.get_center() + Vector2(0, -2), 1.6, CU.WHITE)
		# 角标：红块 + 级数
		var p := CU.P(c)
		CU.panel(self, c, Rect2(tr.position.x + 2 * p, tr.end.y - 2 * p - 20, 20, 20), 0, CU.RED)
		TUI.ptext(self, c, Vector2(tr.position.x + 2 * p + 10, tr.end.y - 2 * p - 10), str(tier), 1.5, CU.WHITE, 1, 1)
		gi += 1
	# 签名
	var sy := lr.end.y - 74
	CU.bar_h(self, c, lr.position.x + 18, lr.end.x - 18, sy - 14, 2, CU.PANEL3)
	CU.emblem(self, c, Vector2(lr.position.x + 52, sy + 26), 54, {"accent": CU.GREY, "motif": "peak"})
	CU.txt(self, font, Vector2(lr.position.x + 96, sy + 6), "合约签名", 13, CU.GREY2)
	CU.txt(self, font, Vector2(lr.position.x + 96, sy + 34), "Dr.博士", 22, CU.WHITE)
	CU.txt(self, font, Vector2(lr.end.x - 22, sy + 6), "签署日期", 13, CU.GREY2, 2)
	TUI.ptext(self, c, Vector2(lr.end.x - 22, sy + 34), "2026/11/30 22:41", 2.0, CU.WHITE, 1, 2)
	# 中：队长
	var cap := Rect2(560, 150, 240, 440)
	var fade := clampf((t - 0.2) / 0.4, 0.0, 1.0)
	CU.bar_h(self, c, cap.position.x + 10, cap.end.x - 10, cap.end.y - 30, 3, Color(CU.PANEL3, fade))
	var idle := _op_idle(SQUAD[0])
	if not idle.is_empty():
		OpFig.draw(self, idle, Rect2(cap.position.x, cap.position.y + 120, cap.size.x, cap.size.y - 150), 0, Color(1, 1, 1, fade))
	CU.txt(self, font, Vector2(cap.get_center().x, cap.end.y - 6), "队长 · %s" % str(idle.get("name", "")), 17, Color(CU.WHITE, fade), 1)
	# 右：编队格
	var gx := 850.0 + (1.0 - slide) * 400.0
	for i in 12:
		var r := Rect2(gx + (i % 3) * 132, 76 + (i / 3) * 140, 124, 132)
		if i < SQUAD.size():
			CU.panel(self, c, r, 3, CU.PANEL2, CU.PANEL3, 1)
			var od := _op_idle(SQUAD[i])
			if not od.is_empty():
				OpFig.draw(self, od, Rect2(r.position.x + 6, r.position.y + 6, r.size.x - 12, r.size.y - 36), 0)
			CU.bar_h(self, c, r.position.x + 3, r.end.x - 3, r.end.y - 30, 1, CU.PANEL3)
			CU.txt(self, font, Vector2(r.position.x + 10, r.end.y - 14), str(od.get("name", SQUAD[i])), 14, CU.WHITE)
			TUI.ptext(self, c, Vector2(r.end.x - 10, r.end.y - 14), "90", 1.5, CU.GREY, 1, 2)
		else:
			CU.panel(self, c, r, 3, Color8(22, 22, 25), Color8(40, 40, 46), 1)
			var m := r.get_center() + Vector2(0, -8)
			CU.bar_h(self, c, m.x - 10, m.x + 10, m.y, 1, CU.PANEL3)
			CU.bar_v(self, c, m.x, m.y - 10, m.y + 10, 1, CU.PANEL3)
			CU.txt(self, font, Vector2(m.x, r.end.y - 22), "无信息", 14, CU.GREY2, 1)
	_bottom(c, vs, "同合约再来", "ENTER")

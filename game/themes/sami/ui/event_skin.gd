extends RefCounted
## 萨米主题事件面板外观（docs/397 §9 E1「贴近原作」，用户 11-25 定）。choice_panel 在主题清单里有 ui.event_skin 时
## 把事件底（draw_bg）和选项条（draw_bar）交给这里；版式几何（选项列位置、条宽 596、说明排版 fit、点击区）不动，只换画法：
## - 整屏插画（有事件图就铺满并压冷色，没有就用萨米的载入画面压暗），事件名在左上、正文压在左下；
## - 选项条 = 上面一条撕边墨条（标题居中，冰霜白点、斜刮痕）+ 下面右实左渐隐的黑色说明块，最右大号线描图标；
## - 选中（确定步骤）：说明块变浅钢灰霜面，右侧「确定这么做？」+ 圆形对勾。
## 图标：给藏品的选项 = 那件藏品；离开 = 原作跑出门小人、涉及密文板的选项 = 原作萨米结纹（都从原作截图裁出，ui/icon_*.png；其余选项原作图标未查全，不画）。
## 水月清单里没有 ui.event_skin = 走 choice_panel 原来的画法（theme_parity 零差异）。

const UI = preload("res://scripts/ui.gd")
const ICON_LEAVE := preload("res://themes/sami/ui/icon_leave.png")
const ICON_TOTEM := preload("res://themes/sami/ui/icon_totem.png")

const INK := Color(0.91, 0.93, 0.94)
const SUBC := Color(0.78, 0.82, 0.85)
const STRIP := Color(0.10, 0.125, 0.15, 0.93)
const STRIP_HI := Color(0.17, 0.2, 0.235, 0.96)
const COLD := Color(0.52, 0.59, 0.68)   # 插画压冷色（原作蓝白冷光；不用 194° 冰蓝）
const BACK := "res://themes/sami/ui/loading_bg.png"   # 没有插画的事件：载入画面那张雪湖
const BACK_DIM := Color(0.6, 0.63, 0.68)
const TX0 := 112.0   # 说明左边（choice_panel 同值）
const ICON := 64.0
const CHECK := Color(0.24, 0.43, 0.63)

var _strip_cache := {}
var _back: Texture2D


## 选项 i 的撕边墨条多边形（单位坐标 0..1，按条宽高缩放；同一 i 每次一样）
func _strip_poly(i: int) -> PackedVector2Array:
	if _strip_cache.has(i):
		return _strip_cache[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (i + 1)
	var n := 28
	var pts := PackedVector2Array()
	for k in n + 1:
		pts.append(Vector2(float(k) / n, 0.06 + rng.randf_range(-0.05, 0.05)))
	for k in range(1, 8):
		pts.append(Vector2(1.0 + rng.randf_range(0.0, 0.02), float(k) / 8.0))
	for k in range(n, -1, -1):
		pts.append(Vector2(float(k) / n, 0.94 + rng.randf_range(-0.05, 0.05)))
	for k in range(7, 0, -1):
		pts.append(Vector2(rng.randf_range(-0.035, 0.0), float(k) / 8.0))
	_strip_cache[i] = pts
	return pts


func draw_strip(ci: CanvasItem, r: Rect2, i: int, hot: bool) -> void:
	var poly := PackedVector2Array()
	for p in _strip_poly(i):
		poly.append(r.position + Vector2(p.x * r.size.x, p.y * r.size.y))
	UI.fill_poly(ci, poly, STRIP_HI if hot else STRIP)
	# 左段冷光（原作条子左段偏亮）
	var gl := PackedVector2Array([r.position + Vector2(0, 3), r.position + Vector2(r.size.x * 0.45, 3), r.position + Vector2(r.size.x * 0.45, r.size.y - 3), r.position + Vector2(0, r.size.y - 3)])
	var c0 := Color(0.75, 0.82, 0.88, 0.14)
	var c1 := Color(0.75, 0.82, 0.88, 0.0)
	ci.draw_polygon(gl, PackedColorArray([c0, c1, c1, c0]))
	# 冰霜白点 + 斜刮痕（固定随机，不闪）
	var rng := RandomNumberGenerator.new()
	rng.seed = 104729 * (i + 1)
	for k in 26:
		var x := rng.randf_range(8.0, r.size.x - 6.0)
		var y: float
		if rng.randf() < 0.7:
			y = rng.randf_range(0.0, 4.0) if rng.randf() < 0.5 else rng.randf_range(r.size.y - 4.0, r.size.y)
		else:
			y = rng.randf_range(0.0, r.size.y)
		ci.draw_circle(r.position + Vector2(x, y), rng.randf_range(0.5, 1.3), Color(0.9, 0.93, 0.95, rng.randf_range(0.25, 0.65)))
	for k in 5:
		var x2 := rng.randf_range(r.size.x * 0.2, r.size.x * 0.95)
		ci.draw_line(r.position + Vector2(x2, 0), r.position + Vector2(x2 + rng.randf_range(6, 14), r.size.y), Color(0.82, 0.86, 0.9, 0.16), 1.0)


## 说明块：右端实黑、向左渐隐；选中 = 浅钢灰霜面
func draw_body(ci: CanvasItem, r: Rect2, sel: bool) -> void:
	var a := r.position
	var b := r.position + Vector2(r.size.x, 0)
	var c := r.end
	var d := r.position + Vector2(0, r.size.y)
	var m := r.position + Vector2(r.size.x * 0.42, 0)
	var md := r.position + Vector2(r.size.x * 0.42, r.size.y)
	if sel:
		var s0 := Color(0.46, 0.52, 0.56, 0.0)
		var s1 := Color(0.46, 0.52, 0.56, 0.88)
		var s2 := Color(0.33, 0.38, 0.42, 0.92)
		ci.draw_polygon(PackedVector2Array([a, m, md, d]), PackedColorArray([s0, s1, s2, s0]))
		ci.draw_polygon(PackedVector2Array([m, b, c, md]), PackedColorArray([s1, s1, s2, s2]))
	else:
		var k0 := Color(0.015, 0.02, 0.025, 0.0)
		var k1 := Color(0.015, 0.02, 0.025, 0.9)
		ci.draw_polygon(PackedVector2Array([a, m, md, d]), PackedColorArray([k0, k1, k1, k0]))
		ci.draw_polygon(PackedVector2Array([m, b, c, md]), PackedColorArray([k1, k1, k1, k1]))


func _icon_for(g, o: Dictionary) -> Texture2D:
	var icn := str(o.get("icon", ""))
	if icn == "exit":
		return ICON_LEAVE
	if icn.begins_with("relic_") and g.tex.get(icn) != null:
		return g.tex.get(icn)
	if (str(o.get("name", "")) + str(o.get("desc", ""))).contains("密文板"):
		return ICON_TOTEM
	return null


## 说明最多排多宽（choice_panel 排版时问）：右边让开图标和选中后的「确定这么做？」，不压字
func text_w(g, o: Dictionary, w: float, dw: float) -> float:
	var itx := _icon_for(g, o)
	var iw: float = ICON * itx.get_width() / float(itx.get_height()) if itx != null else 0.0
	var qw: float = g.font.get_string_size(UI.Loc.s("确定这么做？"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15)).x
	return minf(dw, w - TX0 - 18.0 - maxf(iw, qw) - 12.0)


## 选项条（choice_panel.draw_event_bar 交过来）：cp = choice_panel；说明排版起点与原画法一致（tx0 / fit 不变）
func draw_bar(cp, card: Button, o: Dictionary, i: int) -> void:
	var g = cp.g
	var dis: bool = o.get("disabled", false)
	var hov: bool = cp.card_on(card, i) and not dis
	var hint_hov: bool = cp.card_hover_only(card, i) and not dis
	card.self_modulate.a = 0.45 if dis else 1.0
	var ox: float = card.get_meta("ox", 0.0)
	var w := card.size.x
	var h := card.size.y
	var base := Vector2(ox, 0)
	var tx0 := TX0
	var sel: bool = hov and cp.confirm_on()
	draw_body(card, Rect2(base + Vector2(0, 30), Vector2(w, h - 32)), sel)
	# 标题条：未悬停短一截靠右，悬停 / 选中拉满
	var hot: bool = hov or hint_hov
	var sx: float = 8.0 if hot else 40.0
	var sr := Rect2(base + Vector2(sx, 0), Vector2(w - sx - 12.0, 40))
	draw_strip(card, sr, i, hot)
	var title: String = UI.Loc.s(o.name)
	var tw: float = cp.serif.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var tcx: float = sr.position.x + sr.size.x / 2.0
	card.draw_string(cp.serif, Vector2(tcx - tw / 2.0, 29), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE if hov else INK)
	var x := tcx + tw / 2.0 + 12.0
	for chp in o.get("chips", []):
		var cw: float = g.font.get_string_size(UI.Loc.s(chp[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
		var cr := Rect2(Vector2(x, 11), Vector2(cw, 18))
		card.draw_rect(cr, Color(chp[1].r, chp[1].g, chp[1].b, 0.9), false, 1.0)
		card.draw_string(g.font, cr.position + Vector2(6, 13), UI.Loc.s(chp[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, chp[1])
		x += cw + 6.0
	var fb: Dictionary = card.get_meta("fit", {})
	if not fb.is_empty():
		UI.draw_fit(card, g.font, base + Vector2(tx0, 50.0), fb, INK if sel else SUBC)
	if sel:
		# 原作：右侧「确定这么做？」+ 圆形对勾（再点这一条生效）
		var qw: float = g.font.get_string_size("确定这么做？", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15)).x
		UI.text(card, g.font, base + Vector2(w - 16.0 - qw, 60.0), "确定这么做？", 15, INK)
		var cc := base + Vector2(w - 44.0, maxf(80.0, h - 28.0))
		card.draw_circle(cc, 17.0, Color(0.91, 0.93, 0.95, 0.97))
		card.draw_arc(cc, 21.0, 0, TAU, 40, Color(1, 1, 1, 0.25), 1.0)
		card.draw_polyline(PackedVector2Array([cc + Vector2(-7, 0), cc + Vector2(-2, 6), cc + Vector2(8, -6)]), CHECK, 3.0)
	else:
		var itx := _icon_for(g, o)
		if itx != null and itx != ICON_LEAVE and itx != ICON_TOTEM:   # 藏品图标：整数倍放大
			cp.draw_icon_fit(card, itx, base + Vector2(w - 18.0 - ICON / 2.0, 32.0 + (h - 34.0) / 2.0), ICON)
		elif itx != null:
			var ih: float = minf(h - 44.0, ICON)
			var iw: float = ih * itx.get_width() / float(itx.get_height())
			card.draw_texture_rect(itx, Rect2(base + Vector2(w - 18.0 - iw, 36.0 + (h - 40.0 - ih) / 2.0), Vector2(iw, ih)), false, Color(1, 1, 1, 0.9 if hot else 0.75))
	# 序号（数字键）：原作没有，小字放在说明块左侧；触屏不画
	if not Pad.touch_ui():
		UI.ctext(card, g.font, base + Vector2(56.0, 50.0 + 26.0), str(i + 1), 22, Color(0.82, 0.86, 0.9) if hot else Color(0.45, 0.5, 0.54), HORIZONTAL_ALIGNMENT_CENTER, 24)


## 事件底（choice_panel.draw_event_bg 交过来）：整屏冷色插画 + 左上事件名 + 左下正文 + 选项列下操作提示
func draw_bg(cp, vs: Vector2) -> void:
	var g = cp.g
	var ci: CanvasItem = g.panel_fg
	cp.check_event_panel()
	var cg: Texture2D = cp.event_cg()
	if cg != null:
		var ts := Vector2(cg.get_width(), cg.get_height())
		var k: float = maxf(vs.x / ts.x, vs.y / ts.y)
		var sz := ts * k
		ci.draw_texture_rect(cg, Rect2((vs - sz) / 2.0, sz), false, COLD)
	else:
		if _back == null:
			_back = load(BACK)
		var bk: float = maxf(vs.x / _back.get_width(), vs.y / _back.get_height())
		var bs := Vector2(_back.get_width(), _back.get_height()) * bk
		ci.draw_texture_rect(_back, Rect2((vs - bs) / 2.0, bs), false, BACK_DIM)
	# 左下 / 左上压暗（文字压在插画上）
	var z := Color(0.01, 0.015, 0.02, 0.0)
	var dk := Color(0.01, 0.015, 0.02, 0.85)
	ci.draw_polygon(PackedVector2Array([Vector2(0, vs.y * 0.5), Vector2(vs.x * 0.6, vs.y * 0.5), Vector2(vs.x * 0.6, vs.y), Vector2(0, vs.y)]), PackedColorArray([z, z, z, dk]))
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vs.x * 0.5, 0), Vector2(vs.x * 0.5, 160), Vector2(0, 160)]), PackedColorArray([dk, z, z, z]))
	var F: Dictionary = cp.ev_frame()
	var touch: bool = bool(cp.lay().touch)
	if touch:
		cp.ev_place()
		ci.draw_set_transform(F.o, 0.0, Vector2(F.k, F.k))
	var cx: float = F.cx
	var lx: float = cx - 560.0
	var ew := UI.en(ci, g.font, Vector2(lx, 58), "EVENT", 12, Color(0.75, 0.8, 0.84), 3.0)
	UI.text(ci, g.font, Vector2(lx + ew + 6, 58), "·  " + cp.NodeIcons.NAMES[cp.event_node_kind()], 12, Color(0.75, 0.8, 0.84))
	ci.draw_string(cp.serif, Vector2(lx, 100), UI.Loc.s(g.panel_title_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	ci.draw_line(Vector2(lx, 114), Vector2(lx + 200, 114), Color(1, 1, 1, 0.35), 1.0)
	var sub: String = cp.panel_sub_text
	if sub != "":
		var by: float = cp.EV_DY0 + cp.EV_DH - 170.0
		if touch:
			var fs := UI.fit(g.font, UI.soft(UI.Loc.s(sub)), 540.0, 170.0, cp.EV_SUB_TOUCH)
			UI.draw_fit(ci, g.font, Vector2(lx, by), fs, INK)
		else:
			ci.draw_multiline_string(g.font, Vector2(lx, by + 16), UI.soft(UI.Loc.s(sub)), HORIZONTAL_ALIGNMENT_LEFT, 540, 16, 6, INK, UI.BRK)
	var col_top: float = cp.EV_COL_TOP if touch else g.panel_scroll.offset_top
	var L: Dictionary = cp.lay()
	var hint := "←→ 选择 · Ⓐ 确认" if Pad.using else ("点击选项" if Pad.touch else "点击选项，或按 1–%d" % g.choices.size())
	if cp.confirm_on():
		hint = "←→ 选中 · Ⓐ 确定" if Pad.using else ("点击选项选中，再点一次确定" if Pad.touch else "点击或按 1–%d 选中，再点一次或按 Enter 确定" % g.choices.size())
	var hy: float = col_top + minf(cp.ev_bars_h, g.panel_scroll.size.y) + (20.0 if touch else 6.0)
	UI.text(ci, g.font, Vector2(cx + 20, hy), hint, int(L.ev_hint_fs), Color(0.7, 0.75, 0.78))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

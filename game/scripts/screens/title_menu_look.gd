extends RefCounted
## 主界面改版样片（12-28 用户「我们的主界面是不是可以升级一下」）。开关 ui/title_look：0 = 现在的样子；1 = 方案 A「左栏收拾」；
## 2 = 方案 B「底部一排」。只换排版与画法，入口、命中、导航接口都走 title_jelly_menu.gd 的同一套（layout 返回的字段相同）。
## 只管桌面版式；手机紧凑版式仍走原来的画法，选定方案后再铺。
## 共同的规则：小英文只留主按钮上一处；字号只有三档；入口图标改像素图标（tools/title_menu_bake.py，和升级卡图标一个画法）；
## 深色衬底由背景着色器画（shaders/title_deep_view.gdshader 的 look），边缘按背景的像素格散开。

const Bal = preload("res://scripts/core/balance.gd")
const UI = preload("res://scripts/ui.gd")
const ICONS := preload("res://art/ui/title_menu/icons.png")
const DIAL := preload("res://art/ui/title_menu/dial.png")
const ICON := {"headhunt": 0, "cognition": 1, "gallery": 2, "medals": 3, "contract": 4, "trial": 5, "support": 6, "contract_off": 7}

const C := Color(0.616, 0.898, 0.937)
const INK := Color(0.043, 0.094, 0.129)
const WHITE := Color(0.945, 0.965, 0.976)
const SUB := Color(0.635, 0.725, 0.784)
const LINE := Color(0.275, 0.380, 0.443)
const RED := Color(0.941, 0.361, 0.322)
const GREY := Color(0.545, 0.584, 0.627)
const GOLD := Color8(255, 206, 0)
const FS := 24                      # 入口
const FS_S := 14                    # 小字（开放条件、测试版）
const FS_T := 17                    # 方案 B 图标下的名字

static var _mode := -1


static func mode() -> int:
	if _mode < 0:
		_mode = int(Bal.v("ui/title_look", 0.0))
	return _mode


static func _w(font: Font, s: String, fs: int) -> float:
	return font.get_string_size(UI.Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


static func _fa(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


## 左对齐一行字，y = 这一行的竖直中心
static func _txt(ci: CanvasItem, font: Font, x: float, cy: float, s: String, fs: int, col: Color) -> float:
	s = UI.Loc.s(s)
	ci.draw_string(font, Vector2(round(x), round(cy + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## 像素图标：24×24 放 2 倍，落在 2 像素格上；c = 中心
static func _icon(ci: CanvasItem, c: Vector2, kind: String, a: float, lit := 1.0) -> void:
	var i: int = ICON.get(kind, 0)
	var p := ((c - Vector2(24, 24)) / 2.0).round() * 2.0
	ci.draw_texture_rect_region(ICONS, Rect2(p, Vector2(48, 48)), Rect2(i * 24, 0, 24, 24), Color(lit, lit, lit, a))


# ---------------------------------------------------------------- 排版

static func layout(vs: Vector2, list_ids: Array, foot_ids: Array, has_deploy: bool, ins: Array, touch: bool, font: Font, item: Callable) -> Dictionary:
	var lay := {"compact": false, "rects": {}, "vs": vs, "look": mode()}
	var il: float = maxf(0.0, ins[0])
	var dy := vs.y - 720.0
	var fo: Vector2
	if mode() == 1:
		var x0 := 84.0 + il
		lay.logo = {"o": Vector2(x0 + 6.0, 44.0 + ins[1]), "k": 1.12}
		lay.deploy = {"o": Vector2(x0, 476.0 + dy - ins[3]), "k": 1.0}
		fo = Vector2(x0, 646.0 + dy - ins[3])
		var rows: Array = []
		var y := 0.0
		var last := -9
		for id in list_ids:
			var it: Dictionary = item.call(id)
			var g: int = 2 if id == 12 else int(it.tier)   # 成长 / 档案 / 危机合约：组与组之间空一档，不写组名
			if id == 2:
				g = 3
			if last != -9 and g != last:
				y += 10.0 if g != 3 else 4.0
			last = g
			var h := 46.0 if g != 3 else 28.0
			if touch:
				h = maxf(h, 44.0)
			rows.append({"id": id, "tier": int(it.tier), "y": y, "h": h, "pad": 0.0})
			y += h + 2.0
		var top: float = 158.0 + ins[1]
		var room: float = lay.deploy.o.y - 10.0 - top
		lay.list = {"o": Vector2(x0, top + maxf(0.0, (room - y) * 0.45)), "k": 1.0, "ids": list_ids, "rows": rows, "labels": [], "h": y}
		for r in rows:
			lay.rects[r.id] = Rect2(x0, lay.list.o.y + r.y, 312.0, r.h)
		if has_deploy:
			lay.rects[0] = Rect2(lay.deploy.o, Vector2(312, 158))
	else:
		var x1 := 60.0 + il
		var yb: float = 562.0 + dy - ins[3]
		lay.logo = {"o": Vector2(x1 + 4.0, 44.0 + ins[1]), "k": 1.42}
		lay.deploy = {"o": Vector2(x1, yb), "k": 1.0}
		fo = Vector2(x1 - 7.0, 662.0 + dy - ins[3])
		if has_deploy:
			lay.rects[0] = Rect2(x1, yb, 316, 92)
		var tx := x1 + 316.0 + 16.0
		var n := list_ids.size()
		var tw: float = minf(168.0, floorf((vs.x - 60.0 - ins[2] - tx - 8.0 * (n - 1)) / maxf(1.0, n)))
		var rows2: Array = []
		for j in n:
			rows2.append({"id": list_ids[j], "tier": 0, "y": 0.0, "h": 92.0, "pad": 0.0})
			lay.rects[list_ids[j]] = Rect2(tx + j * (tw + 8.0), yb, tw, 92)
		lay.list = {"o": Vector2(tx, yb), "k": 1.0, "ids": list_ids, "rows": rows2, "labels": [], "h": 92.0}
	var xs: Array = []
	var x := 7.0
	for j in foot_ids.size():
		if j > 0:
			x += 30.0
		var w := _w(font, item.call(foot_ids[j]).cn, 15)
		xs.append([x, w])
		var h2 := 44.0 if touch else 34.0
		lay.rects[foot_ids[j]] = Rect2(fo + Vector2(x - 8.0, 25.0 - h2 / 2.0), Vector2(w + 16.0, h2))
		x += w
	lay.foot = {"o": fo, "k": 1.0, "ids": foot_ids, "xs": xs, "end": fo.x + x}
	lay.legal = {"pos": Vector2(vs.x - 60.0 - ins[2], fo.y + 30.0), "align": "r", "max_x": vs.x}
	return lay


## 按几何方向找最近的一项（方案 B：上排横着走，下排底部一行）；不循环
static func nav(lay: Dictionary, sel: int, d: Vector2i) -> int:
	if not lay.rects.has(sel):
		return sel
	var c: Vector2 = (lay.rects[sel] as Rect2).get_center()
	var best := sel
	var bd := INF
	for id in lay.rects:
		if id == sel:
			continue
		var v: Vector2 = (lay.rects[id] as Rect2).get_center() - c
		var along := v.dot(Vector2(d))
		var side := absf(v.dot(Vector2(d.y, d.x)))
		if along < 8.0 or (d.x != 0 and side > 40.0):
			continue
		var s := along + side * (2.0 if d.x != 0 else 1.0)
		if s < bd:
			bd = s
			best = id
	return best


# ---------------------------------------------------------------- 绘制

static func draw(ci: CanvasItem, lay: Dictionary, st: Dictionary, item: Callable) -> void:
	var font: Font = st.font
	var a_mode := int(lay.look) == 1
	for i in lay.list.rows.size():
		var r: Dictionary = lay.list.rows[i]
		var a: float = st.a_list[i]
		if a <= 0.0:
			continue
		var rc: Rect2 = lay.rects[r.id]
		if a_mode:
			rc.position.x -= st.slide * (1.0 - a)
			_row(ci, rc, font, item.call(r.id), st, a)
		else:
			rc.position.y += st.slide * (1.0 - a)
			_tile(ci, rc, font, item.call(r.id), st, a)
	if lay.rects.has(0) and st.a_deploy > 0.0:
		if a_mode:
			_deploy_dial(ci, lay.deploy.o, font, st)
		else:
			_deploy_plate(ci, lay.rects[0], font, st)


static func _cc(st: Dictionary) -> Dictionary:
	return st.get("cc", {})


## 右侧附带的小信息：寻访凭证 / 没领的奖励 / 合约最高等级 / 开放条件。返回 [文字, 底色（透明 = 只写字）, 字色]
static func _note(id: int, st: Dictionary) -> Array:
	match id:
		7:
			if int(st.tickets) > 0:
				return ["×%d" % int(st.tickets), GOLD, Color(0.07, 0.07, 0.09)]
		10:
			if int(st.get("sup_badge", 0)) > 0:
				return ["可领取" if st.get("sup_ready", false) else "领 %d 张" % int(st.sup_badge), GOLD if st.get("sup_ready", false) else C, INK]
		12:
			if not bool(_cc(st).get("open", false)):
				return ["通关常规后开放", Color(0, 0, 0, 0), GREY]
			if int(_cc(st).get("best", 0)) > 0:
				return ["最高 %d" % int(_cc(st).best), Color(0, 0, 0, 0), WHITE]
	return []


static func _chip(ci: CanvasItem, font: Font, x: float, cy: float, n: Array, a: float) -> float:
	var w := _w(font, n[0], FS_S)
	if (n[1] as Color).a > 0.0:
		ci.draw_rect(Rect2(round(x), round(cy - 10.0), w + 12.0, 20.0), _fa(n[1], a))
		_txt(ci, font, x + 6.0, cy, n[0], FS_S, _fa(n[2], a))
		return w + 12.0
	_txt(ci, font, x, cy, n[0], FS_S, _fa(n[2], a))
	return w


## 方案 A 一行：图标 + 名字；选中 = 整行亮底 + 左边标 + 右端箭头
static func _row(ci: CanvasItem, rc: Rect2, font: Font, m: Dictionary, st: Dictionary, a: float) -> void:
	var id := int(m.id)
	var w := _ease(st.water[id])
	var open := id != 12 or bool(_cc(st).get("open", false))
	var hi := (RED if open else GREY) if id == 12 else C
	var small: bool = id == 2
	var cy := rc.position.y + rc.size.y * 0.5
	if w > 0.0:
		ci.draw_rect(Rect2(rc.position, Vector2(rc.size.x * w, rc.size.y)), _fa(Color(hi.r, hi.g, hi.b, 0.16), a))
		ci.draw_rect(Rect2(rc.position, Vector2(4, rc.size.y)), _fa(hi, a * w))
	var dm := 0.5 if st.dim.has(id) else 1.0
	var tx := rc.position.x + 70.0
	var fs := 16 if small else FS
	if not small:
		_icon(ci, Vector2(rc.position.x + 36.0, cy), "contract_off" if id == 12 and not open else str(m.icon), a * dm, lerpf(0.86, 1.0, w))
	var col: Color = (GREY if not open else WHITE) if not small else SUB
	tx += _txt(ci, font, tx, cy, m.cn, fs, _fa(col.lerp(Color.WHITE, w), a * dm)) + 12.0
	var n := _note(id, st)
	if not n.is_empty():
		_chip(ci, font, tx, cy, n, a)
	elif m.has("tag"):
		_txt(ci, font, tx, cy, m.tag, FS_S, _fa(LINE.lerp(SUB, 0.6), a))
	if w > 0.0:
		_chev(ci, Vector2(rc.end.x - 20.0, cy), _fa(hi, a * w))


## 像素箭头（2 像素一格，和图标同格）
static func _chev(ci: CanvasItem, c: Vector2, col: Color, n := 4, u := 2.0) -> void:
	c = (c / 2.0).round() * 2.0
	for i in range(-n, n + 1):
		ci.draw_rect(Rect2(c.x + (n - absi(i)) * u, c.y + i * u, u * 2.0, u), col)


## 方案 A 主按钮：像素刻度圆盘 + 双行大字
static func _deploy_dial(ci: CanvasItem, o: Vector2, font: Font, st: Dictionary) -> void:
	var a: float = st.a_deploy
	var w := _ease(st.water[0])
	var p := ((o + Vector2(134, -10)) / 2.0).round() * 2.0
	ci.draw_texture_rect(DIAL, Rect2(p, Vector2(176, 176)), false, _fa(Color(1, 1, 1, lerpf(0.75, 1.0, w)), a))
	# 指针：右上 45°，一格一格画；选中时往外走 1 格
	var c := p + Vector2(88, 88)
	var push := 0.0 if st.rm else floorf(w * (0.5 + 0.5 * sin(st.now * TAU / 3.2)) * 2.0) * 2.0
	for i in range(-12, 14):
		ci.draw_rect(Rect2(c + Vector2(i * 2.0 + push, -i * 2.0 - push), Vector2(4, 2)), _fa(C, a))
	for i in 9:
		ci.draw_rect(Rect2(c + Vector2(16.0 + i * 2.0 + push, -34.0 - push), Vector2(2, 2.0 + i * 2.0)), _fa(C, a))
	ci.draw_rect(Rect2(c + Vector2(-30, 24), Vector2(8, 8)), _fa(C, a))
	var fs := 50
	var l1 := "集结"
	var l2 := "出发"
	if UI.Loc.ja():
		l1 = "作戦"
		l2 = "開始"
	elif UI.Loc.ko():
		l1 = "작전"
		l2 = "개시"
	if UI.Loc.en():
		ci.draw_string(font, o + Vector2(8, 82), "Deploy", HORIZONTAL_ALIGNMENT_LEFT, 170, 44, _fa(Color.WHITE, a))
	else:
		ci.draw_string(font, o + Vector2(8, 50), l1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(Color.WHITE, a))
		ci.draw_string(font, o + Vector2(38, 108), l2, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(Color.WHITE, a))
	ci.draw_rect(Rect2(o + Vector2(10, 126), Vector2(76, 18)), _fa(C, a))
	UI.en(ci, font, o + Vector2(17, 139), "DEPLOY", 11, _fa(INK, a), 2.6)
	ci.draw_rect(Rect2(o + Vector2(86, 142), Vector2(226.0 * lerpf(0.4, 1.0, w), 2)), _fa(LINE.lerp(C, w), a))


## 方案 B 一格：图标在上、名字在下；选中 = 亮底 + 顶边亮线
static func _tile(ci: CanvasItem, rc: Rect2, font: Font, m: Dictionary, st: Dictionary, a: float) -> void:
	var id := int(m.id)
	var w := _ease(st.water[id])
	var open := id != 12 or bool(_cc(st).get("open", false))
	var hi := (RED if open else GREY) if id == 12 else C
	var dm := 0.5 if st.dim.has(id) else 1.0
	ci.draw_rect(rc, _fa(Color(0.055, 0.086, 0.114, 0.88), a))
	if w > 0.0:
		ci.draw_rect(Rect2(rc.position.x, rc.end.y - rc.size.y * w, rc.size.x, rc.size.y * w), _fa(Color(hi.r, hi.g, hi.b, 0.22), a))
	ci.draw_rect(Rect2(rc.position, Vector2(rc.size.x, 2.0 + 2.0 * w)), _fa((LINE if id != 12 else hi.darkened(0.45)).lerp(hi, w), a))
	var cx := rc.get_center().x
	_icon(ci, Vector2(cx, rc.position.y + 34.0), "contract_off" if id == 12 and not open else str(m.icon), a * dm, lerpf(0.86, 1.0, w))
	var nw := _w(font, m.cn, FS_T)
	_txt(ci, font, cx - nw * 0.5, rc.position.y + 72.0, m.cn, FS_T, _fa((WHITE if open else GREY).lerp(Color.WHITE, w), a * dm))
	var n := _note(id, st)
	if not n.is_empty():
		var nw2 := _w(font, n[0], FS_S)
		if (n[1] as Color).a > 0.0:
			_chip(ci, font, rc.end.x - nw2 - 12.0, rc.position.y + 12.0, n, a)
		elif open:   # 最高等级：右上角，不加底
			_txt(ci, font, rc.end.x - nw2 - 8.0, rc.position.y + 14.0, n[0], FS_S, _fa(n[2], a))
		elif w > 0.0:   # 开放条件：选到这一格才在上方出一条
			ci.draw_rect(Rect2(cx - nw2 * 0.5 - 10.0, rc.position.y - 32.0, nw2 + 20.0, 26.0), _fa(Color(0.055, 0.086, 0.114, 0.92), a * w))
			_txt(ci, font, cx - nw2 * 0.5, rc.position.y - 19.0, n[0], FS_S, _fa(WHITE, a * w))


## 方案 B 主按钮：整块青底深字，全屏唯一的实心亮块
static func _deploy_plate(ci: CanvasItem, rc: Rect2, font: Font, st: Dictionary) -> void:
	var a: float = st.a_deploy
	var w := _ease(st.water[0])
	var body := C.darkened(0.2).lerp(C.darkened(0.06), w)
	ci.draw_rect(rc, _fa(body, a))
	ci.draw_rect(Rect2(rc.position.x, rc.end.y - 4.0, rc.size.x, 4.0), _fa(C.darkened(0.42), a))
	if w > 0.0:   # 选中：外面套一圈细框，留 4 像素缝
		var g := 4.0 + 4.0 * (1.0 - w)
		for q in [Rect2(rc.position.x - g - 2, rc.position.y - g - 2, rc.size.x + g * 2 + 4, 2), Rect2(rc.position.x - g - 2, rc.end.y + g, rc.size.x + g * 2 + 4, 2),
				Rect2(rc.position.x - g - 2, rc.position.y - g, 2, rc.size.y + g * 2), Rect2(rc.end.x + g, rc.position.y - g, 2, rc.size.y + g * 2)]:
			ci.draw_rect(q, _fa(C, a * w))
	# 刻度圆盘印在底上（深一档的青），露出中间一段
	ci.draw_texture_rect_region(DIAL, Rect2(rc.end.x - 128.0, rc.position.y, 128.0, rc.size.y - 4.0), Rect2(0, 22, 64, 44), Color(0.55, 0.62, 0.66, a * 0.8))
	var cy := rc.position.y + 38.0
	_txt(ci, font, rc.position.x + 24.0, cy, "集结出发", 40, _fa(INK, a))
	UI.en(ci, font, Vector2(rc.position.x + 26.0, rc.position.y + 77.0), "DEPLOY", 11, _fa(Color(INK.r, INK.g, INK.b, 0.7), a), 3.0)
	var run := 0.0 if st.rm else fposmod(st.now * 0.9, 1.0)
	for k in 3:
		var lit := 1.0 if w <= 0.0 else 0.45 + 0.55 * (1.0 - absf(fposmod(run - k / 3.0 + 0.5, 1.0) - 0.5) * 2.0)
		_chev(ci, Vector2(rc.end.x - 92.0 + k * 20.0, rc.get_center().y - 2.0), _fa(INK, a * lit), 7)

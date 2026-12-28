extends RefCounted
## 界面 · 商店（state SHOP）：商人货架的卡片、按钮与背景。货架内容、定价与购买结算在 run/shop.gd；面板框架与按钮在 screens/choice_panel.gd。
## 界面层约定（docs/39 §3）。2026-09-26 从 game.gd 拆出。

const UI = preload("res://scripts/ui.gd")
const A = preload("res://scripts/art.gd")
const Affects = preload("res://scripts/run/affects.gd")

const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
var g: Game
## 商人（A4）：左侧商人立绘框（暖色提灯光）+ 右上「货架」与持有源石锭 + 底部提示；五张货品卡在 panel_box
const CARD_H := 330.0          # 货品卡高度（含两行作用对象标签）；卡片顶边见 choice_panel.layout("shop")
## 布局参数（docs/126 C6）：11-08 起触屏也用桌面一档（lay() 恒取 LAY[0]，整页在 frame() 里等比缩放）；后两档留作旧手机版式参考
## touch：卡片横跨整屏；card_max_w：卡宽上限；btn_h：按钮高；name_fs：名字放得下时的字号（0 = 按卡宽 15 / 12）
const LAY := [
	{"touch": false, "card_max_w": 160.0, "btn_h": 40.0, "name_fs": 0},
	{"touch": true, "card_max_w": 176.0, "btn_h": 44.0, "name_fs": 18},
	{"touch": true, "card_max_w": 176.0, "btn_h": 44.0, "name_fs": 18},
]


## 11-08 用户选「电脑版整页等比缩进手机」（同事件页）：触屏也用桌面版式（LAY[0]），整页在 frame() 里按安全区等比缩放
func lay() -> Dictionary:
	return LAY[0]


func card_h(_vs: Vector2) -> float:
	return CARD_H


## 设计坐标：桌面版式，中线 600（DVS 宽 1200）；DBOX = 标题小字到按钮行底（商人框左缘 20、卡片右缘 1188）
const DVS := Vector2(1200, 655)
const DBOX := Rect2(14, 88, 1180, 524)
const DTOP := 222.0           # 货架卡片顶边（同 choice_panel.layout("shop")）
const HUD_TOP := 56.0         # 触屏顶栏（击杀 / 时间 / 源石锭 / 暂停）让出
## 11-08 用户 iPhone Toy 实测：界面大小 110% 后卡片、按钮、提示字压在底栏（灯火条 / 编队头像）上，底部让出 13%
const HUD_RES_PHONE := 0.13
## 中文电脑端界面放大时整页缩进顶栏和指挥台之间（choice_panel.squeezed / stage_fit，docs/276 §16.7）：标题小字（这时标题块下移 14、说明行往标题靠）到按钮行底
const SBOX := Rect2(14, 109, 1180, 498)
const HEAD_DY := 14.0


func scaled() -> bool:
	return Cfg.ui_form() > 0


## 设计坐标 d 画到面板上是 o + k * d：桌面 k = 1、o = 0（原样）；触屏把 DBOX 等比缩进安全区（灵动岛 / B站胶囊 / 顶栏 / 底栏），k ≤ 1、居中；
## 中文电脑端界面放大时把 SBOX 缩进顶栏和指挥台之间
func frame() -> Dictionary:
	var vs: Vector2 = g.panel.size
	if g.panel_ui.squeezed():
		var S: Dictionary = g.panel_ui.stage_fit(SBOX, DVS.x / 2.0)
		S["vs"] = DVS
		return S
	if not scaled():
		return {"k": 1.0, "o": Vector2.ZERO, "vs": vs}
	var ins: Array = Cfg.safe_insets()
	var t: float = maxf(float(ins[1]), HUD_TOP)
	var b: float = maxf(float(ins[3]), vs.y * HUD_RES_PHONE)
	var sr := Rect2(float(ins[0]), t, vs.x - float(ins[0]) - float(ins[2]), vs.y - t - b)
	var k: float = minf(1.0, minf(sr.size.x / DBOX.size.x, sr.size.y / DBOX.size.y))
	return {"k": k, "o": (sr.get_center() - k * DBOX.get_center()).round(), "vs": DVS}
const MERCHANT_LINES := ["灯火暗下来之前，把源石锭花掉吧。", "深海里什么都能换，只要你出得起价。", "别盯着我看，看货。", "都是从沉船里捞上来的，保真。"]
const TT = preload("res://scripts/core/theme_text.gd")   # 主题文案覆盖（docs/412）


## 商人台词：主题覆盖表 shop.lines（「|」分隔）优先，没有 = MERCHANT_LINES（docs/412 B29–B31）
func _lines() -> Array:
	var s := TT.t("shop.lines", "")
	return Array(s.split("|")) if s != "" else MERCHANT_LINES


func _init(game: Game) -> void:
	g = game


## restart：打开商店 / 刷新货架时为 true（货架从第一格重新点亮，docs/62 §3.15）；买东西重建卡片时不重放
func build(restart := false) -> void:
	if restart:
		g.panel_ui.motion.start_shop()
	g.panel_ui.sel_reset(restart)   # 选中再确定：开张 / 刷新重新计弹出锁；买完一件重建卡片只清选中
	g.nav_sel = clampi(g.nav_sel, 0, maxi(0, g.shop_items.size() - 1))
	for c in g.panel_box.get_children():
		c.queue_free()
	g.choice_kind = "shop"
	g.panel_ui.layout("shop")
	var n := g.shop_items.size()
	var sep: float = 14.0 if n <= 5 else 10.0
	g.panel_box.add_theme_constant_override("separation", int(sep))
	var cw: float = minf(160.0, (868.0 - sep * (n - 1)) / maxf(1.0, n))
	g.panel_title_text = "诡意行商" if g.shop_sys.trader else "流浪商人"
	g.panel_ui.detail_i = -1
	for a in Cfg.dev_args():   # --carddetail=<n>（截图验收）：直接展开第 n 张货品的详情
		if a.begins_with("--carddetail="):
			g.panel_ui.detail_i = int(a.substr(13))
		elif a.begins_with("--cardsel=") and restart:   # 截图验收：开张时直接选中第 n 件
			g.panel_ui.sel_i = int(a.substr(10))
	var ph := false   # 11-08 起触屏同桌面版式：卡上写说明，放不下的给「详情」（下面 sc_on）
	var sc_on: bool = scaled()
	var F: Dictionary = frame()
	for c in g.panel.get_children():
		if c.has_meta("shopbtn"):
			c.queue_free()
	var vs0: Vector2 = F.vs   # 触屏：设计坐标（桌面版式）
	var cx := vs0.x / 2.0
	var L: Dictionary = lay()
	var touch: bool = L.touch   # LAY[0]：恒为 false（触屏也走桌面版式）
	var ch: float = card_h(vs0)
	var bl: float = cx - 280.0   # 按钮行左边
	var by: float = DTOP + ch + 14.0
	var bh: float = float(L.btn_h)
	var free: bool = g.shop_sys.refresh_free()
	g.panel_ui.button("刷新货架", Rect2(bl, by, 214, bh), g.shop_sys.refresh, not g.shop_refreshed and (free or g.ingots >= g.shop_sys.price("refresh")), "refresh",
		("本局免费一次" if free else "仅一次") if not g.shop_refreshed else "已刷新过", -1 if (g.shop_refreshed or free) else g.shop_sys.price("refresh"))
	g.panel_ui.button("离开", Rect2(bl + 228, by, 150, bh), g.shop_sys.close, true, "", "", -1, "ESC")
	for i in n:
		var it: Dictionary = g.shop_items[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(cw, ch)
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card.focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			card.add_theme_stylebox_override(st, empty)
		card.set_meta("born", Time.get_ticks_msec() + i * 50)
		card.set_meta("oy", 0.0)
		card.set_meta("lift", 0.0)
		card.set_meta("item", it)
		card.draw.connect(func():
			draw_card(card, it, i)
			g.panel_ui.motion.shop_card_post(card, i))
		card.mouse_entered.connect(func(): card.queue_redraw())
		card.mouse_exited.connect(card.queue_redraw)
		if sc_on:
			card.pressed.connect(func():
				if not g.panel_ui.detail_close() and not g.panel_ui.detail_tap(card, i):
					g.panel_ui.detail_i = -1
					g.panel_ui.choose(i))
		else:
			card.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS   # 电脑：按下就生效，不等松开（同 choice_panel）
			card.pressed.connect(g.panel_ui.choose.bind(i))
		# 触屏说明字先试大 2 号（手机上 12 号只有约 6.5 pt），放不下再退回原字号；手机一句话 20 起、最小 17
		var szs: Array = ([18, 17, 16, 15, 14] if touch else [14, 13, 12, 11]) if (Pad.touch_ui() and not sc_on) else ([14] if sc_on else [13])   # 电脑说明一律 13（docs/37 最小字号；D9 同排同字号）；触屏同版式整页缩小，大一号 14（11-08 用户），放不下写一句 +「详情」
		if ph:
			szs = [15, 14, 13]   # 11-06：原 20 起，放大后比名字（18 ≈ 21）还大；改成比名字小一级（≈ 18 / 17 / 15）
		var chips := Affects.chips(g, it)
		# 触屏：说明区底边留到「影响」标签上方（标签行底在卡底上方 52，每行 22 高，最多 2 行）。原来固定留 60，
		# 标签一行时压 10、两行时压 32（10-13 手机实测「炸裂之手」说明末行压在标签上）
		var bot: float = 60.0
		if touch and not chips.is_empty():
			bot = 52.0 + (22.0 if UI.chip_fits(g.font, chips, cw - 16.0, 1, 10) else 44.0) + 6.0
			if UI.Loc.on():   # 外文的一个片可能折成两行
				bot = 52.0 + UI.chip_rows_h(g.font, chips, _chip_w(cw), 2, 10) + 6.0
		# 商品卡说明 + 构筑受益行（docs/119 §4.4，build_affinity.relic_lines；非三条链 / 开关关为空）
		var sdesc: String = str(it.desc)
		if it.kind == "relic":
			var bline: String = g.progression.affinity.relic_lines(str(it.id), true)
			if bline != "":
				sdesc += "\n" + bline
		var sfull := sdesc
		if str(it.get("full", it.desc)) != str(it.desc):
			# 卡面只写本编队相关的部分（relic_fx.squad_desc，10-28）：完整规则进悬停 / 详情
			sfull = str(it.full) + sdesc.substr(str(it.desc).length())
			card.set_meta("full_desc", sfull)
			card.set_meta("squad_cut", true)
		if ph:
			card.set_meta("full_desc", sfull)
			var bf: String = g.panel_ui.brief(sdesc)
			card.set_meta("brief", bf)
			card.set_meta("more", bf != sfull.strip_edges())
			sdesc = bf
		var fs0 := UI.fit(g.font, sdesc, cw - 20.0, (ch - 164.0 - bot) if touch else 64.0, szs)
		var sc_compact: bool = not fs0.fit
		if sc_compact:
			fs0 = UI.fit(g.font, sdesc, cw - 20.0, (ch - 152.0 - bot) if touch else 80.0, szs)
			if not fs0.fit and (sc_on or not Pad.touch_ui()):
				# 电脑 13 号紧凑版还放不下：卡面只写一句（同手机），完整说明悬停看（11-01 docs/211 D9：以前这张单独缩到 12，同排字号不一）
				card.set_meta("full_desc", sfull)
				card.set_meta("squad_cut", true)
				var hb: String = str(it.get("brief", ""))   # 数据里手写的一句话优先（自动截句可能只剩条件 / 代价）
				var face: String = hb if hb != "" else ("" if UI.Loc.on() else g.panel_ui.brief(sdesc))
				var dh := 80.0
				var dgap := 0.0
				var df: Font = g.font
				if UI.Loc.on():   # 外文：只写放得下的整句（docs/276 §16.7）；标签只有一行时说明多用一行的高，触屏字号多让一档
					dh = ch - 152.0 - 52.0 - UI.chip_rows_h(g.font, chips, _chip_w(cw), 2, 10) - 1.0
					if sc_on:
						szs = [14, 13]
					if face == "":
						face = sdesc
					var part := ""
					var tries: Array = [[g.font, szs, 0.0], [g.font, szs + [12], -4.0], [g.font, szs + [12, 11], -4.0], [g.font, szs + [12, 11, 10], -4.0], [UI.slim(g.font, UI.fs(10)), [10], -4.0]]   # 一整句都放不下：行距收一点、逐档缩小，最后换收窄的字体
					for q in tries + tries.map(func(a): return a + [true]):   # 还不行：同样三档再试译表里的短句
						df = q[0]
						szs = q[1]
						dgap = q[2]
						var ok := func(t): return UI.fit(q[0], t, cw - 20.0, dh, q[1], q[2]).fit
						part = g.panel_ui.short_text(sdesc, ok) if q.size() > 3 else UI.face_text(face, ok)
						if part != "":
							break
					face = part if part != "" else UI.cut_words(UI.Loc.s(face), func(t): return UI.fit(df, t, cw - 20.0, dh, szs, dgap).fit)   # 按词截，不断在半个词上
				fs0 = UI.fit(df, face, cw - 20.0, dh, szs, dgap)
				fs0.font = df
		card.set_meta("fit", fs0)
		card.set_meta("compact", sc_compact)
		card.set_meta("affects", chips)
		card.set_meta("chips_cut", not UI.chip_fits(g.font, chips, _chip_w(cw), 2, 10))
		if sc_on and (card.has_meta("squad_cut") or card.get_meta("chips_cut")):
			# 触屏没有悬停：说明被截 / 只写本编队部分 / 影响对象收起的卡，右上给「详情」，完整说明盖在这张卡上
			card.set_meta("brief", sdesc)
			card.set_meta("phone", true)
			card.set_meta("more", true)
		g.panel_box.add_child(card)
	if sc_on or g.panel_ui.squeezed():
		_place(F)
	g.panel.visible = true
	g.panel_fg.queue_redraw()


## 整页缩放时按 frame() 摆按键和货架：按键在 build 里按设计坐标建，原位记在 meta "at"（窗口变了还要从原位重算）
var _at := {}
func _place(F: Dictionary) -> void:
	_at = F
	var k: float = F.k
	for c in g.panel.get_children():
		if c.has_meta("shopbtn") and not c.is_queued_for_deletion():
			if not c.has_meta("at"):
				c.set_meta("at", c.position)
			c.position = F.o + k * c.get_meta("at")
			c.scale = Vector2(k, k)
	g.panel_box.anchor_left = 0.0
	g.panel_box.anchor_right = 0.0
	g.panel_box.offset_left = F.o.x + k * (F.vs.x / 2.0 - 280.0)
	g.panel_box.offset_right = g.panel_box.offset_left + 868.0
	g.panel_box.offset_top = F.o.y + k * DTOP
	g.panel_box.pivot_offset = Vector2.ZERO
	g.panel_box.scale = Vector2(k, k)


## 货品卡（A4）：炭灰卡 + 节点标签条 + 序号 + 图标光环 + 名称 + 说明 + 作用对象标签（至多两行）+ 底部价格条
## （可买：钢蓝，悬停青底；买不起：洋红细边 +「不足」；已售出：整卡变暗、图标去色）
func draw_card(card: Button, it: Dictionary, i: int) -> void:
	g.panel_ui.nudge_draw(card)
	var hov: bool = g.panel_ui.card_on(card, i) and not it.sold   # 强高亮 = 已选中（确定步骤关掉时 = 悬停 / 焦点）
	var afford: bool = g.ingots >= it.price
	var blocked: bool = it.kind == "relic" and (g.shop_sys.relic_buys_left() <= 0 or not g.progression.can_gain_relic(it.id))
	var r := Rect2(Vector2(0, card.get_meta("oy", 0.0)), card.size)
	var a := 0.55 if it.sold else 1.0
	if hov:
		for k in 3:
			card.draw_rect(r.grow(2.0 + k * 3.0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.12 - k * 0.035), false, 3.0)
	var top := Color(0.118, 0.129, 0.153, 0.95 * a)
	var bot := Color(0.059, 0.067, 0.082, 0.95 * a)
	card.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, bot, bot]))
	card.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.14 * a))
	card.draw_rect(r, UI.CYAN if hov else Color(1, 1, 1, 0.11 * a), false, 1.0)
	if g.panel_ui.card_hover_only(card, i) and not it.sold:
		card.draw_rect(r.grow(1.0), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.6), false, 1.0)   # 悬停 / 焦点未选中：只一道细青边
	var en_s := "SUPPLY"
	var cn_s := "补给"
	if it.kind == "relic":
		var rd: Dictionary = g.RL[it.id]
		en_s = UI.CAT_EN.get(rd.lane_name, "RELIC")
		cn_s = rd.lane_name
	elif it.kind == "oil":
		en_s = "LIGHT"
		cn_s = "灯火"
	var sc: Color = UI.CYAN if hov else Color(1, 1, 1, 0.88 * a)
	# 序号在底部价格条里（[ 1 ]）；标签条放不下就只留英文
	if UI.strip_width(g.font, en_s, cn_s, 11) > r.size.x - 20.0:
		if UI.Loc.on() and not card.get_meta("more", false) and UI.strip_width(g.font, "", cn_s, 11) <= r.size.x - 20.0:
			en_s = ""   # 外文：两段放不下时留译名、去掉英文小标（docs/276 §16.7）
		else:
			cn_s = ""
	if card.get_meta("more", false):
		cn_s = ""   # 手机：右上有「详情」键，标签条只留英文
	if UI.Loc.on() and card.get_meta("more", false):
		UI.strip_en(card, g.font, r.position + Vector2(10, 10), en_s, sc, 11, r.size.x - 20.0 - g.panel_ui.detail_chip_w(true))   # 外文「详情」键更宽：标签缩进左边剩下的地方（docs/276 §16.7）
	else:
		UI.strip(card, g.font, r.position + Vector2(10, 10), en_s, cn_s, sc, UI.TEXT, 11)
	if card.get_meta("more", false) and not it.sold:
		g.panel_ui.draw_detail_chip(card, r, i, true)
	if it.get("deep", false):
		UI.chip(card, g.font, r.position + Vector2(10, 36), TT.t("shop.cursed_tag", "深海馈赠"), Color(UI.PURPLE.r, UI.PURPLE.g, UI.PURPLE.b, a), 10)
	var sc_compact: bool = card.get_meta("compact", false)
	var c := r.position + Vector2(r.size.x / 2.0, 76.0 if sc_compact else 88.0)
	var nrw := {}   # 外文名字排好的几行；三行时图标上移、缩一档让开
	if UI.Loc.on():
		if not card.has_meta("name_rows"):
			card.set_meta("name_rows", name_rows(r.size.x - 14.0, it))
		nrw = card.get_meta("name_rows")
	var isz := 1.0
	if nrw.get("lines", []).size() > 2:
		c.y -= 8.0 if sc_compact else 14.0
		isz = 0.86
	UI.halo(card, c, 32.0, UI.CYAN, hov, a)
	var mod := Color(1, 1, 1, a) if not it.sold else Color(0.45, 0.45, 0.45, a)
	var ic: Texture2D = g.tex.get("relic_" + it.id) if it.kind == "relic" else null
	if ic != null:
		g.panel_ui.draw_icon_fit(card, ic, c, 64.0 * isz, mod)
	elif it.kind == "oil" and g.tex.get("oil") != null:
		g.panel_ui.draw_icon_fit(card, g.tex.oil, c, 52.0, mod)
	elif it.kind == "heal" and g.tex.get("pickup_heal") != null:
		g.panel_ui.draw_icon_fit(card, g.tex.pickup_heal, c, 56.0, mod)
	else:
		UI.text(card, g.font, c + Vector2(-30, 10), UI.Loc.s(str(it.name)).substr(0, 1), 28, Color(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, a), HORIZONTAL_ALIGNMENT_CENTER, 60, 3)
	# 10-31 TA 审阅 docs/208 H8（同组卡字号统一，商人货架同样检查）：原来逐张判断，长名字那张单独缩到 12。改成整排取都放得下的最大字号
	var fit_all := func(sz: int) -> bool:
		return g.shop_items.all(func(x): return g.font.get_string_size(UI.Loc.s(str(x.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x <= r.size.x - 14.0)   # 按译文量（11-17 体检：英文长名被卡宽截断）
	var fs := 11
	for sz in [15, 14, 13, 12]:
		if fit_all.call(sz):
			fs = sz
			break
	var nfs: int = int(lay().name_fs)
	if nfs > 0 and fit_all.call(nfs):
		fs = nfs   # 手机：名字 18（整排都放得下才用）
	if UI.Loc.on():   # 外文名字长：折行（往图标那边长），整排同一个字号，写全（docs/276 §16.7）
		var ny: float = (144.0 if sc_compact else 156.0) - (nrw.lines.size() - 1) * float(nrw.lh)
		UI.draw_rows(card, nrw.font, r.position + Vector2(0, ny), nrw, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 2)
	else:
		var nm: String = str(UI.fit_line(UI.name_font(g.font), str(it.name), fs, r.size.x - 14.0, fs)[0])   # 最小字号仍放不下：末尾「…」，不被卡宽硬切
		UI.text(card, UI.name_font(g.font), r.position + Vector2(0, 144.0 if sc_compact else 156.0), nm, fs, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 2)
	var fd: Dictionary = card.get_meta("fit", {})
	if not fd.is_empty():
		var dc := Color(0.86, 0.9, 0.93, a) if (card.has_meta("brief") or scaled()) else Color(0.655, 0.69, 0.725, a)   # 触屏整页缩小后灰字发虚：提亮（11-08 用户「说明的字实一点」）
		UI.draw_fit(card, fd.get("font", g.font), r.position + Vector2(10, 152.0 if sc_compact else 164.0), fd, dc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 20.0)
	# 作用对象（run/affects.gd）：卡窄，不带「影响」小字，放不下折到第二行；贴着价格条（说明区最多到 232）
	var chips: Array = card.get_meta("affects", [])
	if not chips.is_empty():
		UI.chip_row(card, g.font, r.position + Vector2(r.size.x / 2.0, r.size.y - 52.0), chips, _chip_w(r.size.x), 2, "", 10, a)
	var pb := Rect2(r.position + Vector2(10, r.size.y - 44), Vector2(r.size.x - 20, 32))
	if blocked and not it.sold and UI.Loc.on():   # 外文长（手机「Purchase Limit Full」138）：放进价格条（docs/276 §16.7）
		card.draw_rect(pb, Color(1, 1, 1, 0.06))
		UI.text_w(card, g.font, Vector2(pb.get_center().x, pb.position.y + 21), "本次限购已满" if g.shop_sys.relic_buys_left() <= 0 else "空间已预留", 12, UI.SUB, pb.size.x - 8.0)
		return
	if blocked and not it.sold:
		card.draw_rect(pb, Color(1, 1, 1, 0.06))
		UI.text(card, g.font, Vector2(pb.position.x, pb.position.y + 21), "本次限购已满" if g.shop_sys.relic_buys_left() <= 0 else "空间已预留", 12, UI.SUB, HORIZONTAL_ALIGNMENT_CENTER, pb.size.x)
		return
	if it.sold:
		card.draw_rect(pb, Color(1, 1, 1, 0.06))
		UI.text(card, g.font, Vector2(pb.position.x, pb.position.y + 21), "已售出", 13, UI.SUB, HORIZONTAL_ALIGNMENT_CENTER, pb.size.x)
		return
	var pc := Color.WHITE
	var kc := Color(1, 1, 1, 0.7)
	if hov and afford:
		card.draw_rect(pb, UI.CYAN)
		pc = Color(0.04, 0.07, 0.09)
		kc = pc
	elif not afford:
		card.draw_rect(pb, Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.12))
		card.draw_rect(pb, Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.55), false, 1.0)
		pc = Color(1.0, 0.48, 0.66)
		kc = Color(1.0, 0.48, 0.66, 0.8)
	else:
		card.draw_rect(pb, Color(UI.STEEL.r, UI.STEEL.g, UI.STEEL.b, 0.4))
	card.draw_texture_rect(g.tex.ingot, Rect2(pb.position + Vector2(10, 9), Vector2(18, 14)), false)
	UI.ctext(card, g.font, pb.position + Vector2(34, 24), str(it.price), 21, pc)
	if not afford and UI.Loc.on():
		var px0: float = 40.0 + UI.cwidth(g.font, str(it.price), 21)
		UI.text_w(card, g.font, pb.position + Vector2(px0, 21), "不足", 11, pc, pb.size.x - px0 - 6.0, HORIZONTAL_ALIGNMENT_LEFT)
	elif not afford:
		UI.text(card, g.font, pb.position + Vector2(40 + UI.cwidth(g.font, str(it.price), 21), 21), "不足", 11, pc)
	elif hov and g.panel_ui.confirm_on() and pb.size.x - 10.0 - g.font.get_string_size(UI.Loc.s("确定"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(14)).x >= 40.0 + UI.cwidth(g.font, str(it.price), 21):   # 窄卡放不下就只靠青底表示已选中
		UI.text(card, g.font, Vector2(pb.position.x, pb.position.y + 22), "确定", 14, pc, HORIZONTAL_ALIGNMENT_RIGHT, pb.size.x - 10.0)   # 已选中：价格条右端写「确定」，再点生效
	# 10-31 TA H7：价签不再写「[ n ]」（底部提示行已写「按 1–N 购买」）


## 卡底标签片一行最宽多少：外文长，左右各多用 4（docs/276 §16.7）
func _chip_w(cw: float) -> float:
	return cw - (8.0 if UI.Loc.on() else 16.0)


## 这个名字按 q（[窄体, 行数, 最小字号, 不许拆词]）写不写得全
func _name_ok(f: Font, nm: String, px: int, w: float, q: Array) -> bool:
	var rf := UI.rows_px(f, nm, px, w, q[1], px, true, q[0])
	return rf.fit and not (q.size() > 3 and rf.get("cut", false))


## 外文的商品名：整排取都能写全（只在词间断）的最大字号；先两行，再换窄体，再三行；手机先试版式里的名字字号。返回 rows_px 的字段
func name_rows(w: float, it: Dictionary) -> Dictionary:
	var f: Font = UI.name_font(g.font)
	var szs: Array = [15, 14, 13, 12, 11, 10]
	if int(lay().name_fs) > 0:
		szs.push_front(int(lay().name_fs))
	var px: int = UI.fs(10)
	var best: Array = [true, 3, px]
	var tries := [[false, 2, 12], [true, 2, 12], [true, 3, 12], [true, 3, 10]]   # [窄体, 行数, 最小字号]
	if UI.Loc.lang == "ja":   # 日文：先找名字不用拆开的字号
		tries = [[false, 2, 13, true], [true, 2, 13, true], [true, 3, 12, true]] + tries
	for q in tries:
		var hit := false
		for sz in szs:
			if sz < q[2]:
				break
			px = UI.fs(sz)
			if g.shop_items.all(func(x): return _name_ok(f, str(x.name), px, w, q)):
				best = [q[0], q[1], px]
				hit = true
				break
		if hit:
			break
	return UI.rows_px(f, str(it.name), best[2], w, best[1], best[2], true, best[0])


func draw_bg(vs: Vector2) -> void:
	var F: Dictionary = frame()
	var sq: bool = g.panel_ui.squeezed()
	if not scaled() and not sq:
		_draw_bg(vs, g.panel_box.offset_top)
		return
	if sq and F != _at:
		_place(F)   # 开着商店时窗口变了（网页进出全屏）：按键、货架跟着底图走
	_xo = F.o
	_xk = F.k
	g.panel_fg.draw_set_transform(_xo, 0.0, Vector2(_xk, _xk))
	_draw_bg(F.vs, DTOP)
	_xo = Vector2.ZERO
	_xk = 1.0
	g.panel_fg.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _xo := Vector2.ZERO   # 触屏整页缩放（draw_bg 里设）：中途要另设变换的地方（脚下影子）在它上面叠加，画完还原到它
var _xk := 1.0


func _draw_bg(vs: Vector2, top: float) -> void:
	var cx := vs.x / 2.0
	# 纵向：标题 92 起；货架卡片顶边 = top（222），下面是按钮；商人框与卡片 + 按钮等高
	var note: String = "第 %d 次交易 · 当前价格 ×%.2f · %s" % [maxi(1, g.merchant_idx), g.shop_sys.price_mult(), g.shop_sys.step_note()]
	if not g.shop_sys.relic_buy_unlimited():
		note += " · 藏品还可买 %d 件（刷新不重置）" % g.shop_sys.relic_buys_left()
	g.panel_ui.header(vs, "SHOP  ·  WANDERING TRADER", "流浪商人", note, top - 130.0 + (HEAD_DY if g.panel_ui.squeezed() else 0.0))
	# 藏品额度一行：原来在标题说明行下面 8 像素（top − 52），两行字压在一起（10-11）；挪到「货架 GOODS」同一行、GOODS 之后
	var gw: float = UI.en_width(g.font, "GOODS  ·  %d" % g.shop_items.size(), 12, 3.0)
	var hw: float = maxf(48.0, g.font.get_string_size(UI.Loc.s("货架"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(20)).x + 8.0)   # 按译文量（11-17 体检：英文「Stock」压住 GOODS）   # 手机字号放大后「货架」变宽，GOODS 跟在它后面
	UI.text(g.panel_fg, g.font, Vector2(cx - 280 + hw + gw + 18.0, top - 20.0), g.progression.relic_count_text() + ("" if g.progression.relic_cap() < 0 else "；满后仍可升级已有藏品"), 12, UI.SUB)
	var mr := Rect2(Vector2(cx - 580, top - 42.0), Vector2(280, CARD_H + 96.0))
	var mt := Color(0.125, 0.11, 0.094, 0.95)
	var mb := Color(0.055, 0.051, 0.047, 0.95)
	g.panel_fg.draw_polygon(PackedVector2Array([mr.position, Vector2(mr.end.x, mr.position.y), mr.end, Vector2(mr.position.x, mr.end.y)]), PackedColorArray([mt, mt, mb, mb]))
	# 立绘与名牌整体下移 20，框底留出和原来差不多的空
	var my := 20.0
	var gc := mr.position + Vector2(mr.size.x / 2.0, 236 + my)
	for k in 6:
		g.panel_fg.draw_circle(gc, 150.0 - k * 22.0, Color(1.0, 0.66, 0.31, 0.035))
	g.panel_fg.draw_set_transform(_xo + _xk * (mr.position + Vector2(mr.size.x / 2.0, 330 + my)), 0.0, Vector2(_xk, 0.16 * _xk))
	g.panel_fg.draw_circle(Vector2.ZERO, 76.0, Color(0, 0, 0, 0.5))
	g.panel_fg.draw_set_transform(_xo, 0.0, Vector2(_xk, _xk))
	var mtx: Texture2D = g.tex.get("merchant")
	if mtx != null:
		var fw := mtx.get_width() / 2
		var fh := mtx.get_height()
		var ks: float = 5.0 / A.hires_of(mtx)
		var sz := Vector2(fw, fh) * ks
		var fr := int(g.t * 2.0) % 2
		var mdst := Rect2((mr.position + Vector2(mr.size.x / 2.0 - sz.x / 2.0, 334 + my - sz.y)).round(), sz)
		g.panel_fg.draw_texture_rect_region(mtx, mdst, Rect2(fw * fr, 0, fw, fh))
		g.panel_ui.motion.draw_shop_lantern(g.panel_fg, mdst, fr)   # 货物暖光一明一暗、货架逐格亮起（docs/62 §3.15；10-21 新商人无提灯）
	g.panel_fg.draw_rect(mr, Color(1, 1, 1, 0.11), false, 1.0)
	g.panel_fg.draw_rect(Rect2(mr.position, Vector2(14, 2)), UI.GOLD)
	UI.strip(g.panel_fg, g.font, mr.position + Vector2(12, 12), "STAY", "还会停留 %d 秒" % int(g.merchant.get("life", 0.0)), UI.GOLD, Color(0.95, 0.87, 0.68))
	var mtw: float = UI.tab(g.panel_fg, g.font, mr.position + Vector2(16, 340 + my), "流浪商人", UI.TAB_LAMP)
	if 16.0 + mtw + 10.0 + UI.en_width(g.font, "WANDERING TRADER", 10, 2.0) <= mr.size.x - 8.0:   # 外语名牌宽（「Wandering Merchant」）时英文副标放不下就不画，原来固定 x=90 压在名牌上
		UI.en(g.panel_fg, g.font, mr.position + Vector2(maxf(90.0, 16.0 + mtw + 10.0), 353 + my), "WANDERING TRADER", 10, UI.SUB, 2.0)
	var say: String = "「%s」" % _lines()[maxi(0, g.merchant_idx - 1) % _lines().size()]
	if UI.Loc.on():   # 外文长：折两行写全（docs/276 §16.7）
		var srw := UI.rows_any(g.font, say, UI.fs(13), mr.size.x - 28.0, 2, UI.fs(10))
		UI.draw_rows(g.panel_fg, srw.font, mr.position + Vector2(16, 378 + my - (4.0 if srw.lines.size() > 1 else 0.0)), srw, Color(0.85, 0.87, 0.89))
	else:
		UI.text_fit(g.panel_fg, g.font, mr.position + Vector2(16, 378 + my), say, 13, Color(0.85, 0.87, 0.89), mr.size.x - 28.0, 10)
	# 右上：货架 + 持有源石锭（明日方舟费用框）
	UI.text(g.panel_fg, g.font, Vector2(cx - 280, top - 18.0), "货架", 20, UI.TEXT)
	UI.en(g.panel_fg, g.font, Vector2(cx - 280 + hw, top - 20.0), "GOODS  ·  %d" % g.shop_items.size(), 12, UI.SUB, 3.0)
	var dp := Rect2(Vector2(cx + 460, top - 46.0), Vector2(128, 34))
	if UI.Loc.on():   # 外文标签长：框按译文往左放宽（docs/276 §16.7）
		var dw: float = maxf(128.0, maxf(84.0, 44.0 + UI.cwidth(g.font, str(g.ingots), 26)) + g.font.get_string_size(UI.Loc.s("源石锭"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI._ks(g.panel_fg, 10)).x + 10.0)
		dp = Rect2(Vector2(dp.end.x - dw, dp.position.y), Vector2(dw, 34))
	g.panel_fg.draw_rect(dp, Color(0.03, 0.035, 0.045, 0.86))
	g.panel_fg.draw_rect(Rect2(dp.position, Vector2(3, dp.size.y)), UI.GREEN)
	g.panel_fg.draw_texture_rect(g.tex.ingot, Rect2(dp.position + Vector2(12, 10), Vector2(18, 14)), false)
	UI.ctext(g.panel_fg, g.font, dp.position + Vector2(38, 27), str(g.ingots), 26, UI.TEXT)
	if UI.Loc.on():
		UI.text(g.panel_fg, g.font, dp.position + Vector2(maxf(84.0, 44.0 + UI.cwidth(g.font, str(g.ingots), 26)), 22), "源石锭", 10, UI.SUB)
	else:
		UI.text(g.panel_fg, g.font, dp.position + Vector2(84, 22), "源石锭", 10, UI.SUB)
	UI.text(g.panel_fg, g.font, Vector2(dp.position.x - 110, dp.position.y + 22), "持有", 12, Color(0.81, 0.84, 0.86), HORIZONTAL_ALIGNMENT_RIGHT, 100)
	# 按键提示：分两行放在按钮右边（再往右是底栏的技能图标，一行长字会压上去）
	var hints: Array = ["←→ 选择 · Ⓐ 购买", "Ⓨ 刷新 · Ⓑ 离开"] if Pad.using else (["点击卡片购买", "点「刷新货架」/「离开」"] if Pad.touch else ["点击或按 1–%d 购买" % g.shop_items.size(), "F 刷新  ·  ESC 离开"])
	if g.panel_ui.confirm_on():   # 选中再确定（choice_panel.choose）
		hints[0] = "←→ 选中 · Ⓐ 确定购买" if Pad.using else ("点击选中，再点一次购买" if Pad.touch else "按 1–%d 选中，Enter 购买" % g.shop_items.size())
	var hfs := 12
	if not g.panel_ui.squeezed() and g.panel_ui._hint_aside(vs, hints, top + CARD_H + 47.0):   # 外文、界面 110%：两行提示落在队友头像上，挪到指挥台右边（中文整页缩过，压不到）
		return
	UI.text(g.panel_fg, g.font, Vector2(cx + 116, top + CARD_H + 30.0), hints[0], hfs, UI.SUB)
	UI.text(g.panel_fg, g.font, Vector2(cx + 116, top + CARD_H + 49.0 if hfs > 12 else top + CARD_H + 47.0), hints[1], hfs, UI.SUB)

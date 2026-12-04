extends Control
## 危机合约三屏（docs/425 §10，协调人 11-30 口径；12-03 由原型 contract_demo.gd 接成真功能）：通道主页 / 条目板 / 合约结算（两段）。
## 标题页浮层（title._open_contract），按 1280×720 设计坐标画、整体等比缩进当前窗口；条目表 contract_data.gd，玩法与纪录 core/contract.gd。
##   主页：赛季徽记、本主题最高合约等级与队长 + 分段刻度 + 下一目标、排行（开榜前放示例占位行，标「示例 · 下次更新开放」）；「进入合约」→ 条目板（通道未开放时置灰）。
##   条目板：点格亮级 / 再点取消；Ⅲ 级未解锁显示锁；「开始行动」→ Contract.arm → 标题页选队长（不经难度页，底板固定常规）。
##   结算（12-03 用户：两段合成一页）：局终回标题时 title._ready 取 Contract.take_result 打开；左栏等级 + 六维雷达 + 签名，右侧队长与队员站位，底部已处理合约；「同合约再来」→ 选队长。
## 键盘 / 手柄：Esc 返回、Enter 主按钮、Backspace 清空（条目板）；鼠标 / 触屏点按钮与级格。
## 调试：--ccdemo=hub|board|res|emblems 启动后直接打开这一屏（结算没有真结果时用上次组合拼一份示例；emblems = 徽记三方向样张）；--ccshot=<秒> 截图到 --shotdir 后退出。
const TUI = preload("res://scripts/screens/tide_ui.gd")
const CU = preload("res://scripts/screens/contract_ui.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const Contract = preload("res://scripts/core/contract.gd")
const Character = preload("res://scripts/characters/character.gd")
const A = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const OpFig = preload("res://scripts/screens/op_figure.gd")
const DESIGN := Vector2(1280, 720)

var host: Node = null      # 标题页（go_captain / 关闭后回菜单）
var mode := "hub"
var theme_id := "deep_sea"
var th: Dictionary
var font: Font
var pick: Dictionary = {}
var focus_id := ""
var res: Dictionary = {}   # 结算屏用的结果（Contract.take_result）
var t := 0.0               # 本屏打开后的秒数（动效）
var _hits: Array = []      # [Rect2, 条目 id, 级] 或 [Rect2, "@按钮", 0]
var _idle := {}
var _flash := {}           # 条目 id → 点了锁格 / 互斥降级时的红字提示剩余秒数


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = load("res://fonts/ui.ttf")
	visible = false
	for a in Cfg.dev_args():   # 截图：雷达两个方案对照（12-04）
		if a.begins_with("--ccradar="):
			CU.radar_style = int(a.substr(10))


func open(m: String, result := {}) -> void:
	theme_id = Contract.cur_theme()
	th = CD.THEMES[theme_id]
	var rec := Contract.record()
	pick = CD.clean(theme_id, rec.get("last", {}))
	var dp = Contract._dev_pick()   # 截图：--contract= 预填条目板
	if dp != null and pick.is_empty():
		pick = CD.clean(theme_id, dp)
	if focus_id == "" or CD.entry(theme_id, focus_id).is_empty():
		focus_id = str(CD.entries(theme_id)[0].id)
	if not result.is_empty():
		res = result
		pick = CD.clean(theme_id, result.get("pick", {}))
	visible = true
	_open("res" if m.begins_with("res") else m)


func close() -> void:
	visible = false
	if host != null and host.has_method("_contract_closed"):
		host._contract_closed()


func _open(m: String) -> void:
	mode = m
	t = 0.0


func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	for k in _flash.keys():
		_flash[k] -= dt
		if _flash[k] <= 0.0:
			_flash.erase(k)
	var vs := get_viewport_rect().size
	var k := minf(vs.x / DESIGN.x, vs.y / DESIGN.y)
	scale = Vector2(k, k)
	size = DESIGN
	position = ((vs - DESIGN * k) * 0.5).floor()
	queue_redraw()


# ---------------------------------------------------------------- 输入

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for h in _hits:
			if (h[0] as Rect2).has_point(e.position):
				accept_event()
				if str(h[1]).begins_with("@"):
					_button(str(h[1]).substr(1))
				else:
					_toggle(str(h[1]), int(h[2]))
				return
		accept_event()


func _unhandled_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey and e.pressed and not e.echo):
		return
	get_viewport().set_input_as_handled()
	match Pad.kc(e):
		KEY_ESCAPE:
			_button("back")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_button("main")
		KEY_BACKSPACE, KEY_DELETE:
			_button("clear")


func _button(b: String) -> void:
	match mode:
		"hub":
			match b:
				"back":
					Sfx.play("ui_move")
					close()
				"main":
					if not Contract.channel_open():
						Sfx.play("ui_move", -4.0, 0.6)
						return
					Sfx.play("ui_ok")
					_open("board")
		"board":
			match b:
				"back":
					Sfx.play("ui_move")
					_open("hub")
				"clear":
					if not pick.is_empty():
						Sfx.play("ui_move")
						pick.clear()
				"main":
					_go(pick)
		"emblems":
			if b == "back":
				close()
		"res":
			match b:
				"back":
					Sfx.play("ui_move")
					_open("hub")
				"main":
					_go(res.get("pick", pick))


## 出发：记下合约，交给标题页选队长（选完直接出发，不经难度页）
func _go(p: Dictionary) -> void:
	if not Contract.channel_open():
		Sfx.play("ui_move", -4.0, 0.6)
		return
	Sfx.play("ui_ok")
	Contract.arm(p)
	visible = false
	if host != null and host.has_method("_contract_captain"):
		host._contract_captain()


## 同条目只亮一级：点亮级 → 亮这一级（其余自动熄灭）；再点已亮的 → 取消这条。锁着的级只闪红字；跨条目互斥按 CD.EXCLUSIVE 降级
func _toggle(id: String, tier: int) -> void:
	focus_id = id
	var e := CD.entry(theme_id, id)
	if e.is_empty() or tier > e.lv.size():
		return
	if _locked(e, tier):
		_flash[id] = 1.6
		Sfx.play("ui_move", -4.0, 0.6)
		return
	Sfx.play("ui_move")
	if int(pick.get(id, 0)) == tier:
		pick.erase(id)
		return
	pick[id] = tier
	for x in CD.EXCLUSIVE:
		if id == x[0] and tier >= int(x[1]) and int(pick.get(x[2], 0)) >= int(x[3]):
			pick[x[2]] = int(x[3]) - 1
			_flash[str(x[2])] = 1.6
		elif id == x[2] and tier >= int(x[3]) and int(pick.get(x[0], 0)) >= int(x[1]):
			pick[x[0]] = int(x[1]) - 1
			_flash[str(x[0])] = 1.6
	for k in pick.keys():
		if int(pick[k]) <= 0:
			pick.erase(k)


func _locked(e: Dictionary, tier: int) -> bool:
	return (e.get("lock", []) as Array).has(tier) and not Contract.tier3_open()


# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	var c := CU.ctx(self)
	var vs := DESIGN
	var k := maxf(0.001, scale.x)
	draw_rect(Rect2(-position / k, get_viewport_rect().size / k), CU.BG)   # 设计框外也铺底色（宽屏 / 手机比例）
	_hits.clear()
	match mode:
		"board": _draw_board(c, vs)
		"res": _draw_res(c, vs)
		"emblems": _draw_emblems(c, vs)
		_: _draw_hub(c, vs)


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


func _btn(c: Dictionary, r: Rect2, s: String, key: String, primary: bool, sz: int, id: String, enabled := true) -> void:
	if enabled:
		CU.button(self, c, font, r, s, key, primary, sz)
	else:
		CU.panel(self, c, r, 3, CU.LOCK, CU.PANEL3, 1)
		CU.txt(self, font, r.get_center(), s, sz, CU.GREY2, 1)
	_hits.append([r, "@" + id, 0])


## 底栏：返回 + 右侧主按钮
func _bottom(c: Dictionary, vs: Vector2, main_s: String, main_key: String, main_on := true) -> void:
	CU.panel(self, c, Rect2(0, vs.y - 64, vs.x, 64), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, vs.y - 64, 2, CU.PANEL3)
	_btn(c, Rect2(28, vs.y - 50, 150, 38), "返回", "ESC", false, 18, "back")
	if main_s != "":
		_btn(c, Rect2(vs.x - 268, vs.y - 54, 240, 46), main_s, main_key, true, 22, "main", main_on)


func _op_idle(cid: String) -> Dictionary:
	if _idle.has(cid):
		return _idle[cid]
	var out := {}
	if Character.list_ids().has(cid):
		var d: Dictionary = Character.load_def(cid)
		out = {"name": str(d.get("name", cid))}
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
				out.merge({"tex": tx, "fw": fw, "fh": tx.get_height(), "win": UI.op_win(fw, tx.get_height(), A.hires_of(tx), ft), "foot": ft, "frames": frames})
	_idle[cid] = out
	return out


func _op_name(cid: String) -> String:
	return str(_op_idle(cid).get("name", cid)) if cid != "" else ""


## 三角条下方刻度：只写数字（12-03 用户：原作没有「高压 / 深潮」这类分档名）
func _scale_ticks(c: Dictionary, tl: Vector2, w: int, unit: float, n := 30) -> void:
	var p := CU.P(c) * unit
	var h := (w + 1) / 2 + 1
	for m in range(6, n + 1, 6):
		var x: float = tl.x + ((m - 1) * h + (w - 1) * 0.5) * p
		CU.bar_v(self, c, x, tl.y + h * p + 4, tl.y + h * p + 12, 1, CU.GREY2)
		TUI.ptext(self, c, Vector2(x, tl.y + h * p + 22), str(m), 1.5, CU.GREY2, 1, 1)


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


func _mmss(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


# ---------------------------------------------------------------- ① 通道主页
# 12-04 用户意见改版：背景加红黑斜块 + 网点 + 大徽记水印；「最高合约等级」做成大数字 + 分段刻度（未挑战有目标提示）；
# 删「上次合约」；排行开榜前放示例占位行（明确标「示例 · 下次更新开放」），底部「我的最高」行。

const HUB_DEMO_BOARD := [["示例博士", 38], ["示例博士", 35], ["示例博士", 31], ["示例博士", 27], ["示例博士", 24], ["示例博士", 20]]


## 主页用的本主题最佳：[等级, 队长 id, 日期]；截图可用 --ccrec=<等级>:<队长 id> 假一份（只影响显示，不写存档）
func _hub_best() -> Array:
	for a in Cfg.dev_args():
		if a.begins_with("--ccrec="):
			var p := a.substr(8).split(":")
			return [int(p[0]), p[1] if p.size() > 1 else "", "2026-12-04"]
	var be: Array = Contract.best_entry()
	return [int(Contract.record().get("top", 0)), str(be[0]), str((be[1] as Dictionary).get("date", ""))]


## 背景：左侧更黑的斜切大块 + 斜块右缘红带 + 网点渐变 + 大三角水印
func _hub_bg(c: Dictionary, vs: Vector2) -> void:
	var p := CU.P(c)
	var y0 := 60.0
	var y1 := vs.y - 64.0
	# 大徽记水印（52 档贴图放大，粗像素当底纹），出框裁掉
	draw_colored_polygon(PackedVector2Array([Vector2(0, y0), Vector2(600, y0), Vector2(470, y1), Vector2(0, y1)]), Color8(11, 11, 13))
	# 大三角水印：只描边、放大出框（呼应徽记 280 档里那枚暗三角），顶栏 / 底栏盖掉出框部分
	var tri := PackedVector2Array([Vector2(300, -40), Vector2(760, 820), Vector2(-160, 820), Vector2(300, -40)])
	draw_polyline(tri, Color(th.accent, 0.05), 16.0)
	draw_polyline(PackedVector2Array([Vector2(300, 60), Vector2(708, 820)]), Color(th.accent, 0.03), 40.0)
	# 网点：沿斜块右缘、越靠下越大
	var step := 6.0 * p
	var gy := y0 + step
	var row := 0
	while gy < y1:
		var edge := 600.0 - (gy - y0) / (y1 - y0) * 130.0
		var gx := edge - step * (0.5 if row % 2 else 0.0)
		var k := 0
		while k < 18:
			var f := (1.0 - k / 18.0) * ((gy - y0) / (y1 - y0))
			var ds := snappedf(f * 3.0 * p, p)
			if ds >= p:
				draw_rect(Rect2(CU.snap(c, Vector2(gx, gy)) - Vector2(ds, ds) * 0.5, Vector2(ds, ds)), Color8(34, 34, 40))
			gx -= step
			k += 1
		gy += step
		row += 1
	# 红带：一粗一细
	draw_colored_polygon(PackedVector2Array([Vector2(600, y0), Vector2(616, y0), Vector2(486, y1), Vector2(470, y1)]), CU.RED)
	draw_colored_polygon(PackedVector2Array([Vector2(626, y0), Vector2(630, y0), Vector2(500, y1), Vector2(496, y1)]), CU.RED_DK)


## 分段刻度条：n 段斜切块，亮到 fill；下方数字刻度 6 / 12 / … ；fill 段上方插红色标记
func _seg_scale(c: Dictionary, r: Rect2, n: int, fill: int) -> void:
	var p := CU.P(c)
	var gap := p
	var w := (r.size.x - gap * (n - 1)) / n
	var sk := minf(r.size.y * 0.35, w * 0.4)
	for i in n:
		var x0 := r.position.x + i * (w + gap)
		var pts := PackedVector2Array([Vector2(x0 + sk, r.position.y), Vector2(x0 + w, r.position.y), Vector2(x0 + w - sk, r.end.y), Vector2(x0, r.end.y)])
		var on := i < fill
		draw_colored_polygon(pts, (CU.RED_HI if i == fill - 1 else CU.RED) if on else Color8(44, 44, 50))
		if (i + 1) % 6 == 0:
			var tx := x0 + w * 0.5
			CU.bar_v(self, c, tx, r.end.y + 4, r.end.y + 10, 1, CU.GREY if on else CU.GREY2)
			TUI.ptext(self, c, Vector2(tx, r.end.y + 20), str(i + 1), 1.5, CU.GREY if on else CU.GREY2, 1, 1)
	if fill > 0:
		var mx := r.position.x + (mini(fill, n) - 1) * (w + gap) + w * 0.5
		CU.ptri(self, c, Vector2(mx - 3.5 * p, r.position.y - 7 * p), 7, false, CU.WHITE)


func _draw_hub(c: Dictionary, vs: Vector2) -> void:
	var open := Contract.channel_open()
	var hb := _hub_best()
	var best := int(hb[0])
	var p := CU.P(c)
	_hub_bg(c, vs)
	_top(c, vs, "危机合约", "%s · 常驻合约" % th.name, "01/03")
	# 左：赛季徽记（280 档贴图自带行动名字标）+ 季 + 状态
	CU.emblem(self, c, Vector2(290, 286), 280, th)
	var sr := Rect2(150, 458, 64, 26)
	CU.panel(self, c, sr, 1, CU.WHITE)
	CU.txt(self, font, sr.get_center(), "第一季", 14, Color8(16, 16, 20), 1)
	CU.txt(self, font, Vector2(sr.end.x + 12, sr.get_center().y), "常驻合约 · %s全程" % th.name, 15, CU.GREY)
	CU.bar_h(self, c, 150, 430, 500, 1, CU.PANEL3)
	CU.txt(self, font, Vector2(150, 524), "底板固定常规 · 条目 %d 条 · 不带局外成长" % CD.entries(theme_id).size() if open else "通关常规难度一次后开放", 14, CU.GREY2 if open else CU.RED_HI)
	# 中：最高合约等级卡
	var cr := Rect2(648, 92, 352, 500)
	var x := cr.position.x + 24
	CU.panel(self, c, cr, 5, CU.PANEL, CU.PANEL3, 2)
	CU.panel(self, c, Rect2(cr.position.x + 2 * p, cr.position.y + 2 * p, cr.size.x - 4 * p, 46), 0, CU.RED_DK, Color(0, 0, 0, 0), 0, false, false)
	CU.bar_v(self, c, x, cr.position.y + 14, cr.position.y + 36, 3, CU.RED)
	CU.txt(self, font, Vector2(x + 14, cr.position.y + 25), "最高合约等级", 18, CU.WHITE)
	TUI.ptext(self, c, Vector2(cr.end.x - 20, cr.position.y + 25), "BEST", 1.5, Color(CU.WHITE, 0.6), 1, 2)
	var ny := cr.position.y + 132
	if best > 0:
		var s := str(best)
		var nw := TUI.ptext_w(c, s, 13.0, 1)
		# 红色方括号夹住大数字
		var bx0 := x
		var bx1 := x + 18 + nw + 18
		for bx in [bx0, bx1]:
			CU.bar_v(self, c, bx, ny - 56, ny + 56, 3, CU.RED)
			var dx := 10.0 if bx == bx0 else -10.0
			CU.bar_h(self, c, minf(bx, bx + dx), maxf(bx, bx + dx) + 3 * p, ny - 56, 3, CU.RED)
			CU.bar_h(self, c, minf(bx, bx + dx), maxf(bx, bx + dx) + 3 * p, ny + 56 - 3 * p, 3, CU.RED)
		TUI.ptext(self, c, Vector2(x + 18, ny), s, 13.0, CU.WHITE, 1, 0)
		var ix := bx1 + 22
		CU.txt(self, font, Vector2(ix, ny - 34), "队长", 13, CU.GREY2)
		CU.txt(self, font, Vector2(ix, ny - 12), _op_name(str(hb[1])) if str(hb[1]) != "" else "—", 20, CU.WHITE)
		CU.txt(self, font, Vector2(ix, ny + 16), "通关日期", 13, CU.GREY2)
		TUI.ptext(self, c, Vector2(ix, ny + 36), str(hb[2]), 1.5, CU.GREY, 1, 0)
	else:
		TUI.ptext(self, c, Vector2(x + 6, ny), "-", 13.0, CU.GREY2, 2, 0)
		CU.txt(self, font, Vector2(x + 110, ny - 16), "未挑战", 30, CU.WHITE)
		CU.txt(self, font, Vector2(x + 112, ny + 22), "本主题还没有合约纪录", 14, CU.GREY2)
	# 分段刻度
	var sy := cr.position.y + 256
	CU.txt(self, font, Vector2(x, sy - 30), "合约刻度", 13, CU.GREY2)
	_seg_scale(c, Rect2(x, sy, cr.size.x - 48, 18), 30, mini(best, 30))
	# 目标提示
	var gr := Rect2(x, sy + 64, cr.size.x - 48, 64)
	CU.panel(self, c, gr, 2, Color8(20, 20, 24), CU.PANEL3, 1)
	CU.icon(self, c, "warn" if best <= 0 else "cards", Vector2(gr.position.x + 22, gr.get_center().y), 1.0, CU.RED_HI)
	var g1 := ""
	var g2 := ""
	if best <= 0:
		g1 = "首个目标：带条目通关一次"
		g2 = "条目越多、级越高，合约等级越高"
	elif best < CD.TIER3_LV:
		g1 = "下一目标：合约等级 %d 通关" % CD.TIER3_LV
		g2 = "解锁全部条目的 Ⅲ 级"
	else:
		var nxt := mini(30, (best / 6 + 1) * 6)
		g1 = "下一刻度：合约等级 %d" % nxt if best < 30 else "已越过最后一道刻度"
		g2 = "还差 %d 级" % (nxt - best) if best < 30 else "继续刷新本主题纪录"
	CU.txt(self, font, Vector2(gr.position.x + 44, gr.position.y + 22), g1, 15, CU.WHITE)
	CU.txt(self, font, Vector2(gr.position.x + 44, gr.position.y + 44), g2, 13, CU.GREY)
	_btn(c, Rect2(x, cr.end.y - 58, cr.size.x - 48, 44), "进入合约" if open else "未开放", "ENTER" if open else "", true, 22, "main", open)
	_hub_board(c, Rect2(1018, 92, 236, 500), best, str(hb[1]))
	_bottom(c, vs, "进入条目板" if open else "", "ENTER")


## 右：排行。开榜前全是示例占位（压暗 + 「示例」标），开榜后（§11.7）换真数据
func _hub_board(c: Dictionary, lr: Rect2, best: int, cid: String) -> void:
	var p := CU.P(c)
	var demo := not Contract.board_open()
	CU.panel(self, c, lr, 4, CU.PANEL, CU.PANEL3, 2)
	CU.txt(self, font, Vector2(lr.position.x + 18, lr.position.y + 28), "排行", 22, CU.WHITE)
	TUI.ptext(self, c, Vector2(lr.position.x + 72, lr.position.y + 30), "RANKING", 1.5, CU.GREY2, 1, 0)
	if demo:
		var tg := Rect2(lr.end.x - 62, lr.position.y + 16, 48, 24)
		CU.panel(self, c, tg, 1, CU.PANEL, CU.RED_HI, 1)
		CU.txt(self, font, tg.get_center(), "示例", 14, CU.RED_HI, 1)
	CU.bar_h(self, c, lr.position.x + 14, lr.end.x - 14, lr.position.y + 50, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(lr.get_center().x, lr.position.y + 70), "下次更新开放 · 以下为示例" if demo else "通关后自动提交合约等级", 13, CU.GREY2, 1)
	var dk := func(col: Color) -> Color: return col.lerp(CU.PANEL, 0.45) if demo else col
	var y := lr.position.y + 90
	for i in HUB_DEMO_BOARD.size():
		var row: Array = HUB_DEMO_BOARD[i]
		var rr := Rect2(lr.position.x + 10, y, lr.size.x - 20, 44)
		var top3 := i < 3
		CU.panel(self, c, rr, 1, dk.call(Color8(36, 36, 42) if top3 else Color8(24, 24, 28)))
		if i == 0:
			CU.panel(self, c, Rect2(rr.position.x, rr.position.y, 3 * p, rr.size.y), 0, dk.call(CU.RED))
		# 名次
		var rk := Rect2(rr.position.x + 8, rr.get_center().y - 13, 26, 26)
		if top3:
			CU.panel(self, c, rk, 1, dk.call(CU.RED if i == 0 else CU.WHITE))
		TUI.ptext(self, c, rk.get_center(), str(i + 1), 2.0, dk.call((CU.WHITE if i == 0 else Color8(16, 16, 20)) if top3 else CU.GREY), 1, 1)
		# 头像框（示例：斜纹占位）
		var av := Rect2(rk.end.x + 8, rr.get_center().y - 15, 30, 30)
		CU.panel(self, c, av, 1, dk.call(Color8(14, 14, 16)), dk.call(CU.GREY2 if not top3 else CU.GREY), 1)
		for k in 4:
			var o := av.position + Vector2(4 + k * 7, 4)
			draw_line(o + Vector2(0, 22), o + Vector2(6, 0), dk.call(CU.GREY2), p)
		# 昵称 + 等级
		CU.txt(self, font, Vector2(av.end.x + 8, rr.get_center().y - 8), str(row[0]), 14, dk.call(CU.WHITE if top3 else CU.GREY))
		TUI.ptext(self, c, Vector2(av.end.x + 8, rr.get_center().y + 10), "#%03d" % (i + 1), 1.0, dk.call(CU.GREY2), 1, 0)
		TUI.ptext(self, c, Vector2(rr.end.x - 10, rr.get_center().y), str(row[1]), 2.5 if top3 else 2.0, dk.call(CU.WHITE if top3 else CU.GREY), 1, 2)
		y += 48
	# 我的最高
	var me := Rect2(lr.position.x + 10, lr.end.y - 70, lr.size.x - 20, 56)
	CU.panel(self, c, me, 2, CU.RED_DK, CU.RED, 1)
	CU.panel(self, c, Rect2(me.position.x, me.position.y, 4 * p, me.size.y), 0, CU.RED_HI)
	var av2 := Rect2(me.position.x + 14, me.get_center().y - 17, 34, 34)
	CU.panel(self, c, av2, 1, Color8(14, 14, 16), CU.WHITE, 1)
	var idle := _op_idle(cid) if cid != "" else {}
	if idle.has("tex"):
		OpFig.draw(self, idle, Rect2(av2.position.x + 2, av2.position.y + 2, av2.size.x - 4, av2.size.y - 4), 0, Color(1, 1, 1, 1))
	else:
		CU.txt(self, font, av2.get_center(), "博", 16, CU.GREY, 1)
	CU.txt(self, font, Vector2(av2.end.x + 10, me.get_center().y - 10), "我的最高", 15, CU.WHITE)
	CU.txt(self, font, Vector2(av2.end.x + 10, me.get_center().y + 12), "未上榜" if demo else "已提交", 12, Color(CU.WHITE, 0.6))
	TUI.ptext(self, c, Vector2(me.end.x - 12, me.get_center().y), str(best) if best > 0 else "-", 3.0, CU.WHITE, 1, 2)


# ---------------------------------------------------------------- ② 条目板

const COLS := [[0, 1], [2, 3], [4, 5]]   # 三列各放哪几组
const ROW_H := 38.0
const HEAD_H := 30.0


func _draw_board(c: Dictionary, vs: Vector2) -> void:
	_top(c, vs, "危机合约", "%s · 条目板" % th.name, "02/03")
	var total := CD.total(theme_id, pick)
	var best := int(Contract.record().get("top", 0))
	# 顶栏右侧：本主题最佳
	var br := Rect2(vs.x - 330, 10, 150, 40)
	CU.panel(self, c, br, 2, CU.PANEL2)
	CU.txt(self, font, Vector2(br.position.x + 12, br.get_center().y), "本主题最佳", 14, CU.GREY)
	TUI.ptext(self, c, Vector2(br.end.x - 12, br.get_center().y), str(best) if best > 0 else "-", 2.5, CU.WHITE, 1, 2)
	var all := CD.entries(theme_id)
	var x0 := 24.0
	var cw := 268.0
	for ci in COLS.size():
		var x := x0 + ci * (cw + 12.0)
		var y := 76.0
		for gi in COLS[ci]:
			var n := 0
			for e in all:
				if int(e.group) == gi:
					n += 1
			if n == 0:
				continue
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
	# 底栏：返回 · 清空 · 危机等级 + 三角条 · 开始行动
	CU.panel(self, c, Rect2(0, vs.y - 76, vs.x, 76), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, vs.y - 76, 2, CU.PANEL3)
	_btn(c, Rect2(28, vs.y - 58, 132, 40), "返回", "ESC", false, 17, "back")
	_btn(c, Rect2(172, vs.y - 58, 132, 40), "清空", "BKSP", false, 17, "clear")
	CU.txt(self, font, Vector2(330, vs.y - 38), "危机等级", 16, CU.GREY)
	TUI.ptext(self, c, Vector2(408, vs.y - 38), str(total), 5.0, CU.WHITE, 1, 0)
	var bx := 408.0 + TUI.ptext_w(c, str(total), 5.0) + 22.0
	CU.tri_bar(self, c, Vector2(bx, vs.y - 54), 30, mini(total, 30), 7, 1.0)
	_scale_ticks(c, Vector2(bx, vs.y - 54), 7, 1.0)
	if total >= 18:
		CU.icon(self, c, "warn", Vector2(vs.x - 430, vs.y - 38), 1.0, CU.RED_HI)
		CU.txt(self, font, Vector2(vs.x - 410, vs.y - 48), "当前合约难度极大", 14, CU.RED_HI)
		CU.txt(self, font, Vector2(vs.x - 410, vs.y - 28), "请谨慎行动", 14, CU.RED_HI)
	_btn(c, Rect2(vs.x - 268, vs.y - 62, 240, 48), "开始行动", "ENTER", true, 22, "main")


## 一行条目：左图标 + 名，右 Ⅰ / Ⅱ / Ⅲ 格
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
	var nm := Rect2(r.position.x, r.position.y, r.size.x - 3 * (tw + 4) - 6, r.size.y)
	_hits.append([nm, e.id, 0])   # 点名字只看说明
	for k in 3:
		var tier := k + 1
		var tr := Rect2(r.end.x - 6 - (3 - k) * (tw + 4) + 4, r.position.y + 3, tw, r.size.y - 6)
		if tier > e.lv.size():
			continue
		_hits.append([tr, e.id, tier])
		var roman: String = ["I", "II", "III"][k]
		if _locked(e, tier):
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


## 焦点条目说明：各级效果（第一行写效果，§12.8）+ 名字 + 状态；锁着的级写解锁条件
func _focus_box(c: Dictionary, r: Rect2) -> void:
	var e := CD.entry(theme_id, focus_id)
	if e.is_empty() or r.size.y < 80:
		return
	CU.panel(self, c, r, 4, CU.PANEL, CU.PANEL3, 2)
	CU.txt(self, font, Vector2(r.position.x + 16, r.position.y + 26), str(e.name), 18, CU.WHITE)
	var st := {"ok": "", "human": "等级待真人数据", "code": "等级暂定"}
	CU.txt(self, font, Vector2(r.end.x - 16, r.position.y + 26), st.get(str(e.cal), ""), 13, CU.GREY2, 2)
	CU.bar_h(self, c, r.position.x + 16, r.end.x - 16, r.position.y + 44, 1, CU.PANEL3)
	var y := r.position.y + 66
	for k in e.lv.size():
		var lit: bool = int(pick.get(e.id, 0)) == k + 1
		CU.tier_glyph(self, c, Vector2(r.position.x + 16, y - 5), k + 1, CU.RED_HI if lit else CU.GREY2, 1.0)
		TUI.ptext(self, c, Vector2(r.position.x + 62, y), str(e.lv[k]), 1.5, CU.WHITE if lit else CU.GREY, 1, 2)
		var s := str(e.fx[k])
		if _locked(e, k + 1):
			s = "以合约等级 %d 以上通关或通关深潮后开放" % CD.TIER3_LV
		var lines := _wrap(s, r.size.x - 92, 14)
		for li in lines.size():
			CU.txt(self, font, Vector2(r.position.x + 74, y + li * 20), lines[li], 14, (CU.RED_HI if _flash.has(e.id) and _locked(e, k + 1) else CU.WHITE) if lit or _locked(e, k + 1) else CU.GREY)
		y += 20 * lines.size() + 10


## 右栏：已选效果（▲ 分数 + 效果文字）+ 分组小计
func _selected_panel(c: Dictionary, r: Rect2, total: int) -> void:
	CU.panel(self, c, r, 5, Color8(14, 14, 16), CU.PANEL3, 2)
	CU.panel(self, c, Rect2(r.position.x + 2 * CU.P(c), r.position.y + 2 * CU.P(c), r.size.x - 4 * CU.P(c), 44), 0, CU.RED_DK, Color(0, 0, 0, 0), 0, false, false)
	CU.txt(self, font, Vector2(r.position.x + 18, r.position.y + 26), "已选合约", 18, CU.WHITE)
	CU.txt(self, font, Vector2(r.end.x - 18, r.position.y + 26), "%d 条" % pick.size(), 15, CU.WHITE, 2)
	var y := r.position.y + 70
	var gy := r.end.y - 196
	if pick.is_empty():
		CU.txt(self, font, Vector2(r.get_center().x, y + 20), "不选任何条目也能出发（算一局常规）", 14, CU.GREY2, 1)
	# 放不下时先收紧行距（12 → 4），仍放不下就在末尾写「另 N 条」（左侧条目卡仍可看全）
	var gap := 12
	var need := 0
	for e in CD.entries(theme_id):
		var t0 := int(pick.get(e.id, 0))
		if t0 > 0:
			need += 21 * _wrap(str(e.fx[t0 - 1]), r.size.x - 96, 15).size() + 12
	if y + need > gy - 20:
		gap = 4
	var shown := 0
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var lines := _wrap(str(e.fx[tier - 1]), r.size.x - 96, 15)
		if y + 21 * lines.size() > gy - 20:
			CU.txt(self, font, Vector2(r.position.x + 74, y), "另 %d 条（见左侧条目）" % (pick.size() - shown), 14, CU.GREY)
			break
		shown += 1
		var lv: int = e.lv[tier - 1]
		var tag := Rect2(r.position.x + 14, y - 12, 48, 24)
		CU.panel(self, c, tag, 1, CU.WHITE)
		CU.ptri(self, c, Vector2(tag.position.x + 6, tag.get_center().y - 2 * CU.P(c)), 5, true, CU.RED)
		TUI.ptext(self, c, Vector2(tag.end.x - 6, tag.get_center().y), str(lv), 1.5, Color8(20, 20, 24), 1, 2)
		for li in lines.size():
			CU.txt(self, font, Vector2(r.position.x + 74, y + li * 21), lines[li], 15, CU.WHITE)
		y += 21 * lines.size() + gap
	# 分组得分：六维雷达（每轴按本组满选分归一）
	CU.bar_h(self, c, r.position.x + 14, r.end.x - 14, gy - 14, 2, CU.PANEL3)
	CU.radar(self, c, font, Vector2(r.get_center().x, gy + 92), 64.0, CD.group_sums(theme_id, pick), CD.group_max(theme_id), CD.GROUPS)


# ---------------------------------------------------------------- ③ 合约结算（一页）

func _draw_res(c: Dictionary, vs: Vector2) -> void:
	var total := int(res.get("lv", CD.total(theme_id, pick)))
	var won: bool = res.get("won", false)
	var prev := int(res.get("prev", 0))
	var squad: Array = res.get("squad", [])
	var cid := str(res.get("cid", squad[0] if not squad.is_empty() else ""))
	var slide := 1.0 - pow(1.0 - clampf(t / 0.4, 0.0, 1.0), 3.0)
	var fade := clampf((t - 0.15) / 0.4, 0.0, 1.0)
	var band_col := CU.RED if won else CU.PANEL3
	# 右侧斜带（队长背后）：从右滑入
	var off := (1.0 - slide) * 700.0
	draw_colored_polygon(PackedVector2Array([Vector2(700 + off, 56), Vector2(900 + off, 56), Vector2(760 + off, 640), Vector2(560 + off, 640)]), Color(band_col, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(912 + off, 56), Vector2(936 + off, 56), Vector2(796 + off, 640), Vector2(772 + off, 640)]), CU.RED_DK if won else CU.PANEL2)
	CU.txt(self, font, Vector2(1010, 330), "结算", 200, Color(1, 1, 1, 0.035), 1)
	# 顶栏：结果 + 危机等级 + 纪录
	CU.panel(self, c, Rect2(0, 0, vs.x, 56), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, 56, 2, band_col)
	CU.bar_v(self, c, 32, 14, 42, 3, CU.RED)
	CU.txt(self, font, Vector2(48, 28), "危机合约", 24, CU.WHITE)
	var tag := "新纪录" if won and total > prev else ("合约完成" if won else "行动失败")
	var tr := Rect2(48 + CU.txt_w(font, "危机合约", 24) + 18, 14, CU.txt_w(font, tag, 16) + 28, 28)
	CU.panel(self, c, tr, 2, CU.RED if won else CU.PANEL3)
	CU.txt(self, font, tr.get_center(), tag, 16, CU.WHITE, 1)
	var rec_s := ("合约纪录  %d ▶ %d" % [prev, total]) if won and total > prev else ("失败不计入纪录 · 本主题最佳 %d" % prev if not won else "本主题最佳  %d" % maxi(prev, total))
	CU.txt(self, font, Vector2(vs.x - 36, 28), rec_s, 17, th.accent, 2)
	# 左栏：主题徽记 + 行动名 · 危机等级 · 六维雷达 · 签名
	var lr := Rect2(32.0 - (1.0 - slide) * 420.0, 74, 430, 566)
	CU.panel(self, c, lr, 6, CU.PANEL, CU.PANEL3, 2)
	var ebg := Color8(12, 22, 28) if theme_id == "deep_sea" else Color8(24, 28, 34)
	var eb := Rect2(lr.position.x + 16, lr.position.y + 16, lr.size.x - 32, 104)
	CU.panel(self, c, eb, 3, ebg, Color(th.accent, 0.5), 1)
	CU.emblem(self, c, Vector2(eb.position.x + 56, eb.get_center().y), 88, th, ebg)
	CU.txt(self, font, Vector2(eb.position.x + 116, eb.position.y + 30), "%s #1" % th.op, 22, CU.WHITE)
	CU.txt(self, font, Vector2(eb.position.x + 116, eb.position.y + 58), "%s · 常驻合约" % th.name, 15, CU.GREY)
	var line3 := ("通关 · 用时 %s · 剩余生命 %d%%" % [_mmss(float(res.get("t", 0.0))), int(round(float(res.get("hp", 0.0)) * 100.0))]) if won else ("倒下 · 坚持 %s" % _mmss(float(res.get("t", 0.0))))
	CU.txt(self, font, Vector2(eb.position.x + 116, eb.position.y + 84), line3, 14, CU.GREY)
	var ly := lr.position.y + 140
	CU.txt(self, font, Vector2(lr.position.x + 20, ly + 6), "危机等级", 16, CU.GREY)
	var cnt := int(round(total * clampf((t - 0.3) / 0.8, 0.0, 1.0)))
	TUI.ptext(self, c, Vector2(lr.position.x + 20, ly + 56), str(cnt), 8.0, CU.WHITE, 2, 0)
	CU.tri_bar(self, c, Vector2(lr.position.x + 150, ly + 34), 24, mini(cnt, 24), 7, 1.0, CU.RED if won else CU.GREY2)
	CU.bar_h(self, c, lr.position.x + 16, lr.end.x - 16, ly + 96, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(lr.position.x + 20, ly + 120), "分组得分", 16, CU.GREY)
	var grow := clampf((t - 0.4) / 0.5, 0.0, 1.0)
	CU.radar(self, c, font, Vector2(lr.get_center().x, ly + 240), 80.0, CD.group_sums(theme_id, pick), CD.group_max(theme_id), CD.GROUPS, 1.0 - pow(1.0 - grow, 3.0), 1.0, 14)
	var sy := lr.end.y - 46
	CU.bar_h(self, c, lr.position.x + 16, lr.end.x - 16, sy - 18, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(lr.position.x + 20, sy), "合约签名", 13, CU.GREY2)
	CU.txt(self, font, Vector2(lr.position.x + 90, sy), "博士", 20, CU.WHITE)
	TUI.ptext(self, c, Vector2(lr.end.x - 20, sy), str(res.get("date", "")), 2.0, CU.GREY, 1, 2)
	# 右侧：队长（大）站在斜带前；队员按人数排成一到两排，站在同一条地线上，没有空格
	var cap := Rect2(520, 80, 300, 420)
	var idle := _op_idle(cid)
	var gl := cap.end.y
	if idle.has("tex"):
		OpFig.draw(self, idle, Rect2(cap.position.x, cap.position.y + 40, cap.size.x, cap.size.y - 40), 0, Color(1, 1, 1, fade))
	CU.bar_h(self, c, cap.position.x + 20, cap.end.x - 20, gl, 3, Color(CU.WHITE, 0.85 * fade))
	var np := Rect2(cap.get_center().x - 110, gl + 14, 220, 36)
	CU.panel(self, c, np, 2, Color(CU.BG, 0.92 * fade), Color(CU.WHITE, 0.8 * fade), 1)
	CU.panel(self, c, Rect2(np.position.x, np.position.y, 58, np.size.y), 0, Color(CU.RED, fade), Color(0, 0, 0, 0), 0, false, false)
	CU.txt(self, font, Vector2(np.position.x + 29, np.get_center().y), "队长", 15, Color(CU.WHITE, fade), 1)
	CU.txt(self, font, Vector2(np.position.x + 70, np.get_center().y), _op_name(cid), 18, Color(CU.WHITE, fade))
	var mates := []
	for x in squad:
		if str(x) != cid:
			mates.append(str(x))
	var area := Rect2(860, 80, 392, 440)
	if mates.is_empty():
		CU.txt(self, font, area.get_center(), "单人行动", 18, Color(CU.GREY2, fade), 1)
	else:
		var per := 3 if mates.size() > 4 else mates.size()
		var rows := int(ceil(mates.size() / float(per)))
		var rh := minf(220.0, area.size.y / rows)
		var cw := area.size.x / per
		for i in mates.size():
			var row := i / per
			var in_row := mini(per, mates.size() - row * per)
			var col := i - row * per
			var x0 := area.position.x + (area.size.x - in_row * cw) * 0.5 + col * cw
			var y1 := area.position.y + (row + 1) * rh
			var a := clampf((t - 0.3 - i * 0.06) / 0.3, 0.0, 1.0)
			var od := _op_idle(mates[i])
			if od.has("tex"):
				OpFig.draw(self, od, Rect2(x0 + 8, y1 - rh + 14, cw - 16, rh - 50), 0, Color(1, 1, 1, a))
			CU.bar_h(self, c, x0 + 14, x0 + cw - 14, y1 - 36, 2, Color(CU.PANEL3, a))
			TUI.ptext(self, c, Vector2(x0 + 14, y1 - 18), "%02d" % (i + 2), 1.5, Color(CU.GREY2, a), 1, 0)
			CU.txt(self, font, Vector2(x0 + 40, y1 - 18), str(od.get("name", mates[i])), 15, Color(CU.WHITE, a))
	# 底部：已处理合约（图标 + 级）
	var iy := 580.0
	CU.txt(self, font, Vector2(500, iy + 18), "已处理合约" if won else "本次合约", 15, CU.GREY)
	var gi := 0
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var ir := Rect2(600 + gi * 38, iy, 34, 34)
		if ir.end.x > vs.x - 24:
			break
		CU.panel(self, c, ir, 1, Color8(8, 8, 10), CU.WHITE if won else CU.GREY2, 1)
		CU.icon(self, c, str(e.icon), ir.get_center() + Vector2(0, -2), 1.0, CU.WHITE if won else CU.GREY)
		CU.panel(self, c, Rect2(ir.end.x - 13, ir.end.y - 13, 13, 13), 0, CU.RED if won else CU.PANEL3)
		TUI.ptext(self, c, Vector2(ir.end.x - 6.5, ir.end.y - 6.5), str(tier), 1.0, CU.WHITE, 1, 1)
		gi += 1
	if gi == 0:
		CU.txt(self, font, Vector2(600, iy + 18), "未选条目（常规）", 15, CU.GREY2)
	_bottom(c, vs, "同合约再来", "ENTER")


# ---------------------------------------------------------------- 徽记方向样张（--ccdemo=emblems，审稿用）

func _draw_emblems(c: Dictionary, vs: Vector2) -> void:
	_top(c, vs, "危机合约", "赛季徽记 · 三个方向（待审）")
	var sami: Dictionary = CD.THEMES.sami
	var i := 0
	for st in CU.EMBLEM_STYLES:
		var cx := 220.0 + i * 420.0
		CU.emblem(self, c, Vector2(cx, 250), 280, th, CU.BG, st)
		CU.txt(self, font, Vector2(cx, 420), "%s · %s" % [st, CU.EMBLEM_STYLES[st]], 22, CU.WHITE, 1)
		# 小尺寸：结算抬头卡里（88）、萨米主题、签名（灰）
		var card := Rect2(cx - 190, 456, 380, 130)
		var ebg := Color8(12, 22, 28)
		CU.panel(self, c, card, 3, CU.PANEL, CU.PANEL3, 1)
		CU.panel(self, c, Rect2(card.position.x + 12, card.position.y + 12, 120, 106), 2, ebg, Color(th.accent, 0.5), 1)
		CU.emblem(self, c, Vector2(card.position.x + 72, card.get_center().y), 88, th, ebg, st)
		CU.panel(self, c, Rect2(card.position.x + 144, card.position.y + 12, 120, 106), 2, Color8(24, 28, 34), Color(sami.accent, 0.5), 1)
		CU.emblem(self, c, Vector2(card.position.x + 204, card.get_center().y), 88, sami, Color8(24, 28, 34), st)
		CU.emblem(self, c, Vector2(card.position.x + 322, card.get_center().y), 52, {"accent": CU.GREY, "motif": "peak"}, CU.PANEL, st)
		i += 1
	CU.txt(self, font, Vector2(vs.x * 0.5, 620), "每格左起：水月 88 / 萨米 88 / 签名灰 52。上排为主页尺寸 280", 15, CU.GREY2, 1)
	_bottom(c, vs, "", "")

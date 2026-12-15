extends Control
## 危机合约三屏（docs/425 §10，协调人 11-30 口径；12-03 由原型 contract_demo.gd 接成真功能）：通道主页 / 条目板 / 合约结算（两段）。
## 标题页浮层（title._open_contract），按 1280×720 设计坐标画、整体等比缩进当前窗口；条目表 contract_data.gd，玩法与纪录 core/contract.gd。
##   主页：本主题合约徽记、本主题最高合约等级与队长 + 分段刻度 + 上次合约、排行（Toy 开榜：真榜 + 垫底成绩；itch 网页 / 桌面没有全服榜，12-15 起换本机「我的纪录」前 5 局）；「进入合约」→ 条目板（通道未开放时置灰）。
##   12-08 用户删记录徽记、不做赛季、不要推荐线（docs/425 §14.8）：主页原「下一刻度 / 还差 N 级」一块换成「上次合约」，徽记样张模式删。
##   条目板：点格亮级 / 再点取消；Ⅲ 级未解锁显示锁（逐条解锁：带这一条 Ⅱ 级通关一次）；「开始行动」→ Contract.arm → 标题页选队长（不经难度页，底板固定常规）。
##   结算（12-03 用户：两段合成一页）：局终回标题时 title._ready 取 Contract.take_result 打开；左栏等级 + 六维雷达 + 签名，右侧队长大台 + 队员阶梯（整数倍、接地阴影、伤害占比），底部已处理合约；「再次作战」（原「同合约再来」，12-04 改名）→ 选队长。
## 键盘 / 手柄：Esc 返回、Enter 主按钮、Backspace 清空（条目板）；鼠标 / 触屏点按钮与级格。
## 动效（docs/62 §3.26，合约通道以三角 / 信号红为母题，和其他界面区分）：标题 → 主页走 scene_transition.switch_tri（三角格铺开）；
##   主页：徽记从下往上盖章落定 + 2 格像素震动，最高等级数字滚到终值、刻度逐段填亮，排行逐行「红带切入」；
##   条目板：三列逐列落入；点级格时红块从原级滑到新级（同条目互斥）、新亮一格两档弹出，被跨条目互斥降级的那行抖一下，危机等级数字像计数器一样滚动；
##   结算：新纪录红戳放大砸下 + 抖动 + 溅墨点（docs/62 §3.21）。入场动效期间任意键 / 点击先跳到定格。减少动态效果时全部直接到终态。
## 调试：--ccdemo=hub|board|res 启动后直接打开这一屏（结算没有真结果时用上次组合拼一份示例）；--ccshot=<秒> 截图到 --shotdir 后退出；
##   --ccflow 走一遍演示流程录帧（contract_flow_rec.gd）。
const TUI = preload("res://scripts/screens/tide_ui.gd")
const CU = preload("res://scripts/screens/contract_ui.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const Contract = preload("res://scripts/core/contract.gd")
const Character = preload("res://scripts/characters/character.gd")
const A = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const OpFig = preload("res://scripts/screens/op_figure.gd")
const HudUltV = preload("res://scripts/screens/hud_ult_v.gd")
const DESIGN := Vector2(1280, 720)
const PHONE_H := 560.0      # 手机结算排行的设计高度
var _des := DESIGN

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
var _dev_detail := false
var _dev_step := 0
var _res_step := 0        # 手机 E1 分两步（12-05 r3 学原作）：0 作战结果 → 1 本局贡献
var _res_detail := false  # 手机 E1：「已处理合约 N 条」点开的详情层
var _flash := {}           # 条目 id → 点了锁格 / 互斥降级时的红字提示剩余秒数
var _cell := {}            # 条目 id → [原级, 新级, 起始 t]：级格红块滑动 / 弹出 / 熄灭（T2）
var _shake := {}           # 条目 id → 起始 t：被跨条目互斥降级时这一行抖一下
var _tot := 0.0            # 条目板危机等级显示值（计数器式滚动追到 CD.total）
var _shk := Vector2.ZERO   # 结算新纪录落章时的整页抖动偏移
var dev_best: Array = []   # 录片（contract_flow_rec.gd）：结算后回主页显示的本主题最佳（不写存档）
var dev_last := {}         # 录片：主页「上次合约」
const HUB_END := 1.0       # 主页入场动效结束时刻
const BOARD_END := 0.62    # 条目板入场动效结束时刻


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font = load("res://fonts/ui.ttf")
	visible = false
	for a in Cfg.dev_args():   # 截图：结算两个方向对照（12-04）
		if a.begins_with("--ccres="):
			res_style = a.substr(8)
		if a == "--ccdetail":   # 截图：手机 E1 结算直接打开「已处理合约」详情层
			_dev_detail = true
		if a == "--ccstep2":   # 截图：手机 E1 结算直接到第二步「本局贡献」
			_dev_step = 1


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
	if Cfg.reduce_motion or DisplayServer.get_name() == "headless":
		t = _anim_end(m)
	_cell.clear()
	_shake.clear()
	_tot = float(CD.total(theme_id, pick)) if m != "board" or Cfg.reduce_motion else 0.0
	_res_detail = _dev_detail and m == "res"
	_res_step = _dev_step if m == "res" else 0


## 本屏入场动效结束时刻（之前的第一下按键 / 点击只跳到定格）
func _anim_end(m := "") -> float:
	match m if m != "" else mode:
		"hub": return HUB_END
		"board": return BOARD_END
		"res": return RES_ANIM_END
	return 0.0


func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	if mode == "board":   # 危机等级计数器：约 0.3 秒追到新值（差得多就滚得快），减少动态效果直接到位
		var goal := float(CD.total(theme_id, pick))
		if Cfg.reduce_motion:
			_tot = goal
		else:
			_tot = move_toward(_tot, goal, maxf(10.0, absf(goal - _tot) / 0.3) * dt)
	for k in _flash.keys():
		_flash[k] -= dt
		if _flash[k] <= 0.0:
			_flash.erase(k)
	var vs := get_viewport_rect().size
	# 手机结算排行（D）：设计高度压到 PHONE_H、宽度随屏幕，整体放大约 1.3 倍（12-04 审片：844×390 下字认不出）
	_des = DESIGN
	if mode == "res" and res_style in ["d", "dm", "e1", "e2"] and Cfg.touch_device():
		_des = Vector2(maxf(1100.0, vs.x / (vs.y / PHONE_H)), PHONE_H)
	var k := minf(vs.x / _des.x, vs.y / _des.y)
	scale = Vector2(k, k)
	size = _des
	position = ((vs - _des * k) * 0.5).floor()
	queue_redraw()


# ---------------------------------------------------------------- 输入

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if t < _anim_end():
			t = _anim_end()
			accept_event()
			return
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
	if t < _anim_end():   # 入场动效可跳过：第一下只跳到定格（docs/62 §2.5）
		t = _anim_end()
		return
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
					_tri("back", close, true)
				"main":
					if not Contract.channel_open():
						Sfx.play("ui_move", -4.0, 0.6)
						return
					Sfx.play("ui_ok")
					_tri("main", _open.bind("board"))
		"board":
			match b:
				"back":
					Sfx.play("ui_move")
					_tri("back", _open.bind("hub"), true)
				"clear":
					if not pick.is_empty():
						Sfx.play("ui_move")
						pick.clear()
				"main":
					_go(pick)
		"res":
			if _res_detail:   # 详情层开着：任何按钮 / 按键先关详情
				Sfx.play("ui_move")
				_res_detail = false
				return
			match b:
				"detail":
					Sfx.play("ui_ok")
					_res_detail = true
				"step":
					Sfx.play("ui_move")
					_res_step = 1 - _res_step
					t = maxf(t, RES_ANIM_END) if _res_step == 0 else 0.55   # 第二步：排行照常从后往前滑入
				"back":
					Sfx.play("ui_move")
					_tri("back", _open.bind("hub"), true)
				"main":
					_go(res.get("pick", pick))


## 出发：记下合约，交给标题页选队长（选完直接出发，不经难度页）
func _go(p: Dictionary) -> void:
	if not Contract.channel_open():
		Sfx.play("ui_move", -4.0, 0.6)
		return
	Sfx.play("ui_ok")
	Contract.arm(p)
	if _trans() != null:   # 三角格从「开始行动」铺开，盖满时关合约层、直接换到选队长页（12-15）
		_tri("main", func():
			visible = false
			host._contract_captain(true))
		return
	visible = false
	if host != null and host.has_method("_contract_captain"):
		host._contract_captain()


## 合约通道内的跳转（12-15 用户「进入 / 返回没有动效」，docs/62 §3.26）：走标题页的三角格转场，
## 进入从按下的按钮向外铺开，返回（inward）由远处向「返回」按钮收拢；没有转场层（无头测试）时直接换页
func _trans() -> Object:
	if host == null or DisplayServer.get_name() == "headless":
		return null
	var tr = host.get("transition")
	return tr if tr is Node and tr.has_method("switch_tri") else null


func _tri(btn: String, change: Callable, inward := false) -> void:
	var tr = _trans()
	if tr == null:
		change.call()
		return
	if tr.busy:
		return
	var o := get_viewport_rect().size * 0.5
	for h in _hits:
		if str(h[1]) == "@" + btn:
			o = get_global_transform_with_canvas() * (h[0] as Rect2).get_center()
			break
	tr.switch_tri(o, change, inward)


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
	var was := int(pick.get(id, 0))
	if was == tier:
		pick.erase(id)
		_cell[id] = [tier, 0, t]
		return
	pick[id] = tier
	_cell[id] = [was, tier, t]
	for x in CD.EXCLUSIVE:
		if id == x[0] and tier >= int(x[1]) and int(pick.get(x[2], 0)) >= int(x[3]):
			_bump(str(x[2]), int(pick[x[2]]), int(x[3]) - 1)
			pick[x[2]] = int(x[3]) - 1
			_flash[str(x[2])] = 1.6
		elif id == x[2] and tier >= int(x[3]) and int(pick.get(x[0], 0)) >= int(x[1]):
			_bump(str(x[0]), int(pick[x[0]]), int(x[1]) - 1)
			pick[x[0]] = int(x[1]) - 1
			_flash[str(x[0])] = 1.6
	for k in pick.keys():
		if int(pick[k]) <= 0:
			pick.erase(k)


## 跨条目互斥降级：那一行抖一下 + 红块从原级滑到降后的级（降到 0 = 熄灭）
func _bump(id: String, from: int, to: int) -> void:
	_shake[id] = t
	_cell[id] = [from, maxi(0, to), t]


func _locked(e: Dictionary, tier: int) -> bool:
	return (e.get("lock", []) as Array).has(tier) and not Contract.tier_open(str(e.id), tier)


# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	var c := CU.ctx(self)
	var vs := _des
	var k := maxf(0.001, scale.x)
	draw_rect(Rect2(-position / k, get_viewport_rect().size / k), CU.BG)   # 设计框外也铺底色（宽屏 / 手机比例）
	_hits.clear()
	_shk = Vector2.ZERO
	if mode == "res" and not Cfg.reduce_motion and t >= 1.45 and t < 1.6 and _res_info().newrec:
		_shk = Vector2(0, (3.0 if int((t - 1.45) / 0.04) % 2 == 0 else -2.0))
		draw_set_transform(_shk)
	match mode:
		"board": _draw_board(c, vs)
		"res": _draw_res(c, vs)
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
	_hits.append([r.grow(14.0) if Cfg.touch_device() else r, "@" + id, 0])   # 触屏触控区外扩（docs/37 点击区）


## 底栏：返回 + 右侧主按钮
func _bottom(c: Dictionary, vs: Vector2, main_s: String, main_key: String, main_on := true) -> void:
	CU.panel(self, c, Rect2(0, vs.y - 64, vs.x, 64), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, vs.y - 64, 2, CU.PANEL3)
	_btn(c, Rect2(28, vs.y - 50, 150, 38), "返回", "ESC", false, 22 if Cfg.touch_device() else 18, "back")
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


## 雷达轴端小图标：每组取本主题第一条条目的图标
func _group_icons() -> Array:
	var out := []
	for gi in CD.GROUPS.size():
		var k := "affix"
		for e in CD.entries(theme_id):
			if int(e.group) == gi:
				k = str(e.icon)
				break
		out.append(k)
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
# 12-04 第二轮（用户：左边空、右边挤；第一名要放大）：左半 = 身份 + 成绩（徽记、季、最高合约等级大数字 + 分段刻度 + 下一目标、进入合约），
# 压在一块更黑的斜切大底上；斜底右缘红带当左右分界；右半 = 排行一整块（第 1 名大一号独立一行、2–3 名次一级、4 名起紧凑）。
# 「进入合约」只留左栏成绩下面一个（底栏只剩返回）：主按钮紧跟它要进的那份成绩，免得两处同名按钮。

const HUB_SPLIT := 770.0   # 斜底右缘顶端 x（底端 = 这个值 − 70）


## 主页用的本主题最佳：[等级, 队长 id, 日期, 总用时秒（旧纪录 −1）]；截图可用 --ccrec=<等级>:<队长 id>[:<秒>] 假一份（只影响显示，不写存档）
func _hub_best() -> Array:
	if not dev_best.is_empty():
		return dev_best
	for a in Cfg.dev_args():
		if a.begins_with("--ccrec="):
			var p := a.substr(8).split(":")
			return [int(p[0]), p[1] if p.size() > 1 else "", "2026-12-04", float(p[2]) if p.size() > 2 else 612.0]
	var rec := Contract.record()
	return [int(rec.get("top", 0)), str(rec.get("top_cid", "")), str(rec.get("top_date", "")), float(rec.get("top_t", -1.0))]


## 背景：左半更黑的斜切大底 + 大三角水印 + 沿右缘的网点渐变 + 右缘一粗一细红带
func _hub_bg(c: Dictionary, vs: Vector2) -> void:
	var p := CU.P(c)
	var y0 := 60.0
	var y1 := vs.y - 64.0
	var sx := HUB_SPLIT
	draw_colored_polygon(PackedVector2Array([Vector2(0, y0), Vector2(sx, y0), Vector2(sx - 70, y1), Vector2(0, y1)]), Color8(11, 11, 13))
	var tri := PackedVector2Array([Vector2(230, -60), Vector2(700, 820), Vector2(-240, 820), Vector2(230, -60)])
	draw_polyline(tri, Color(th.accent, 0.045), 16.0)
	var step := 6.0 * p
	var gy := y0 + step
	var row := 0
	while gy < y1:
		var edge := sx - 8.0 - (gy - y0) / (y1 - y0) * 70.0
		var gx := edge - step * (0.5 if row % 2 else 0.0)
		for k in 14:
			var f := (1.0 - k / 14.0) * (0.35 + 0.65 * (gy - y0) / (y1 - y0))
			var ds := snappedf(f * 3.0 * p, p)
			if ds >= p:
				draw_rect(Rect2(CU.snap(c, Vector2(gx, gy)) - Vector2(ds, ds) * 0.5, Vector2(ds, ds)), Color8(34, 34, 40))
			gx -= step
		gy += step
		row += 1
	draw_colored_polygon(PackedVector2Array([Vector2(sx, y0), Vector2(sx + 14, y0), Vector2(sx - 56, y1), Vector2(sx - 70, y1)]), CU.RED)
	draw_colored_polygon(PackedVector2Array([Vector2(sx + 24, y0), Vector2(sx + 28, y0), Vector2(sx - 42, y1), Vector2(sx - 46, y1)]), CU.RED_DK)


## 动效进度：t 从 t0 起 dur 秒内 0 → 1（线性，调用处自己套缓动）
func _q(t0: float, dur: float) -> float:
	return clampf((t - t0) / dur, 0.0, 1.0)


func _oc(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## 原作横带切入（排行行进场）：q 0–0.5 红带从左长满整行（行还没出现），0.5–1 行已出现、红带向右退走；返回行本身是否该画
func _red_wipe(c: Dictionary, r: Rect2, q: float) -> bool:
	if q >= 1.0:
		return true
	if q <= 0.0:
		return false
	var p := CU.P(c)
	if q < 0.5:
		draw_rect(Rect2(r.position, Vector2(snappedf(r.size.x * q / 0.5, p), r.size.y)), CU.RED)
		return false
	var x0 := snappedf(r.size.x * (q - 0.5) / 0.5, p)
	return true if x0 >= r.size.x else _wipe_tail(Rect2(r.position.x + x0, r.position.y, r.size.x - x0, r.size.y))


var _tail := Rect2()
func _wipe_tail(r: Rect2) -> bool:
	_tail = r   # 行画完后再盖（_hub_board 里按行画完调 _tail_draw）
	return true


func _tail_draw() -> void:
	if _tail.size.x > 0.0:
		draw_rect(_tail, CU.RED)
	_tail = Rect2()


## 红方括号夹大数字（主页 / 结算共用）；返回右括号外侧 x。disp：滚动中显示的值（括号仍按终值 s 的宽度，数字右对齐）
func _big_lv(c: Dictionary, x: float, ny: float, s: String, k: float, col := CU.WHITE, disp := "") -> float:
	var p := CU.P(c)
	var nw := TUI.ptext_w(c, s, k, 1)
	var hh := k * 4.3
	var bx1 := x + 16 + nw + 16
	for bx in [x, bx1]:
		CU.bar_v(self, c, bx, ny - hh, ny + hh, 3, CU.RED)
		var dx := 10.0 if bx == x else -10.0
		CU.bar_h(self, c, minf(bx, bx + dx), maxf(bx, bx + dx) + 3 * p, ny - hh, 3, CU.RED)
		CU.bar_h(self, c, minf(bx, bx + dx), maxf(bx, bx + dx) + 3 * p, ny + hh - 3 * p, 3, CU.RED)
	if disp != "":
		TUI.ptext(self, c, Vector2(x + 16 + nw, ny), disp, k, col, 1, 2)
	else:
		TUI.ptext(self, c, Vector2(x + 16, ny), s, k, col, 1, 0)
	return bx1 + 3 * p


## 分段刻度条：n 段斜切块，亮到 fill；下方数字刻度 6 / 12 / … ；fill 段上方白色标记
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
	_hub_bg(c, vs)
	_top(c, vs, "危机合约", "%s · 常驻合约" % th.name, "01/03")
	# 左半 · 身份：徽记（280 档自带行动名字标）+ 季 + 规则
	var ex := 178.0
	# 入场（docs/425 §10.4）：徽记从下往上盖章，0.25 秒落定，落定后 2 格像素上下震 0.16 秒
	var p := CU.P(c)
	var eq := _q(0.0, 0.25)
	var ey := 278.0 + snappedf((1.0 - _oc(eq)) * 64.0, p)
	var je := t - 0.25
	if je >= 0.0 and je < 0.16:
		ey += 2.0 * p * (1.0 if int(je / 0.04) % 2 == 0 else -1.0)
	CU.emblem(self, c, Vector2(ex, ey), 280, th, CU.BG, "", eq)
	var sr := Rect2(ex - 140, 452, 64, 26)
	CU.panel(self, c, sr, 1, CU.WHITE)
	CU.txt(self, font, sr.get_center(), "常驻", 14, Color8(16, 16, 20), 1)   # 不做赛季轮换（12-08 用户），原「第一季」
	CU.txt(self, font, Vector2(sr.end.x + 10, sr.get_center().y), "%s全程" % th.name, 15, CU.GREY)
	CU.bar_h(self, c, ex - 140, ex + 140, 494, 1, CU.PANEL3)
	if open:
		CU.txt(self, font, Vector2(ex - 140, 516), "底板固定常规 · 条目 %d 条" % CD.entries(theme_id).size(), 14, CU.GREY2)
		CU.txt(self, font, Vector2(ex - 140, 538), "不带局外成长", 14, CU.GREY2)
	else:
		CU.txt(self, font, Vector2(ex - 140, 516), "通关常规难度一次后开放", 14, CU.RED_HI)
	# 左半 · 成绩
	var x := 398.0
	var cw := 296.0
	CU.bar_v(self, c, x, 114, 136, 3, CU.RED)
	CU.txt(self, font, Vector2(x + 14, 125), "最高合约等级", 18, CU.WHITE)
	TUI.ptext(self, c, Vector2(x + cw, 126), "BEST", 1.5, Color(CU.WHITE, 0.5), 1, 2)
	CU.bar_h(self, c, x, x + cw, 150, 1, CU.PANEL3)
	var ny := 220.0
	var shown := int(round(best * _oc(_q(0.3, 0.45))))   # 最高等级数字从 0 滚到终值
	if best > 0:
		var ix := _big_lv(c, x, ny, str(best), 12.0, CU.WHITE, str(shown)) + 18
		CU.txt(self, font, Vector2(ix, ny - 34), "队长", 13, CU.GREY2)
		CU.txt(self, font, Vector2(ix, ny - 12), _op_name(str(hb[1])) if str(hb[1]) != "" else "—", 20, CU.WHITE)
		CU.txt(self, font, Vector2(ix, ny + 16), "通关日期", 13, CU.GREY2)
		TUI.ptext(self, c, Vector2(ix, ny + 36), str(hb[2]), 1.5, CU.GREY, 1, 0)
		if float(hb[3]) >= 0.0:   # 同级比通关总用时（§14.2）
			CU.txt(self, font, Vector2(ix + 92, ny - 34), "总用时", 13, CU.GREY2)   # 和队长同一行（日期一行放不下）
			CU.txt(self, font, Vector2(ix + 92, ny - 12), _mmss(float(hb[3])), 20, CU.WHITE)
	else:
		CU.txt(self, font, Vector2(x, ny - 14), "未挑战", 44, CU.WHITE)
		CU.txt(self, font, Vector2(x + 2, ny + 34), "本主题还没有合约纪录", 15, CU.GREY2)
	var sy := 330.0
	CU.txt(self, font, Vector2(x, sy - 28), "合约刻度", 13, CU.GREY2)
	_seg_scale(c, Rect2(x, sy, cw, 18), 30, mini(shown, 30))
	# 上次合约（12-08 用户：不加推荐线，原「下一刻度 / 还差 N 级」删）
	var gr := Rect2(x, sy + 60, cw, 64)
	CU.panel(self, c, gr, 2, Color8(20, 20, 24), CU.PANEL3, 1)
	CU.icon(self, c, "cards", Vector2(gr.position.x + 22, gr.get_center().y), 1.0, CU.RED_HI)
	var last := CD.clean(theme_id, dev_last if not dev_last.is_empty() else Contract.record().get("last", {}))
	var g1 := "上次合约 · 合约等级 %d" % CD.total(theme_id, last)
	var g2 := "%d 条条目 · 进入后可沿用或修改" % last.size()
	if last.is_empty():
		g1 = "暂无合约记录"
		g2 = "选择条目后出发"
	CU.txt(self, font, Vector2(gr.position.x + 44, gr.position.y + 22), g1, 15, CU.WHITE)
	CU.txt(self, font, Vector2(gr.position.x + 44, gr.position.y + 44), g2, 13, CU.GREY)
	_btn(c, Rect2(x, 494, cw, 50), "进入合约" if open else "未开放", "ENTER" if open else "", true, 24, "main", open)
	_hub_board(c, Rect2(812, 80, 444, 560), best, str(hb[1]), float(hb[3]))
	_bottom(c, vs, "", "")


## 右：排行（Toy 开榜时的真榜 + 垫底成绩，§11.7；非 Toy 版走 _hub_mine「我的纪录」）。
## 三级：第 1 名大一号（头像 56、数字 4 倍、红描边红底条）> 2、3 名（头像 38、名次白牌）> 4 名起紧凑（头像 26）
func _hub_board(c: Dictionary, lr: Rect2, best: int, cid: String, best_t := -1.0) -> void:
	var p := CU.P(c)
	# 开榜且在 Toy 上：真榜 + 垫底成绩合排取前五（Contract.board_rows）；--ccboard 在桌面看开榜样子（只有垫底行）
	# 12-15 用户：itch 网页 / 桌面没有全服榜，不再放示例，换成本机「我的纪录」
	if not (Contract.board_live() or Cfg.dev_args().has("--ccboard")):
		_hub_mine(c, lr)
		return
	var rows: Array = Contract.board_rows(5)
	CU.panel(self, c, lr, 4, CU.PANEL, CU.PANEL3, 2)
	CU.txt(self, font, Vector2(lr.position.x + 20, lr.position.y + 30), "排行", 24, CU.WHITE)
	TUI.ptext(self, c, Vector2(lr.position.x + 78, lr.position.y + 32), "RANKING", 1.5, CU.GREY2, 1, 0)
	CU.bar_h(self, c, lr.position.x + 14, lr.end.x - 14, lr.position.y + 56, 2, CU.PANEL3)
	var dk := func(col: Color) -> Color: return col
	var y := lr.position.y + 70
	for i in rows.size():
		var row: Array = rows[i]
		var tier := 0 if i == 0 else (1 if i < 3 else 2)
		var h: float = [86.0, 60.0, 46.0][tier]
		var avs: float = [58.0, 38.0, 26.0][tier]
		var rr := Rect2(lr.position.x + 12, y, lr.size.x - 24, h)
		# 排行进场：从第 1 名起逐行红带切入（错开 0.07 秒，每行 0.24 秒）
		if not _red_wipe(c, rr, _q(0.32 + i * 0.07, 0.24)):
			y += h + (10.0 if tier == 0 else 6.0)
			continue
		if tier == 0:
			CU.panel(self, c, rr, 2, dk.call(Color8(44, 20, 22)), dk.call(CU.RED), 1)
			CU.panel(self, c, Rect2(rr.position.x, rr.position.y, 5 * p, rr.size.y), 0, dk.call(CU.RED_HI))
		else:
			CU.panel(self, c, rr, 1, dk.call(Color8(36, 36, 42) if tier == 1 else Color8(26, 26, 30)))
		# 名次
		var rx := rr.position.x + (22.0 if tier == 0 else 20.0)
		if tier == 0:
			var rk := Rect2(rx - 6, rr.get_center().y - 22, 40, 44)
			CU.panel(self, c, rk, 2, dk.call(CU.RED))
			TUI.ptext(self, c, rk.get_center(), "1", 4.0, dk.call(CU.WHITE), 1, 1)
			rx = rk.end.x + 14
		elif tier == 1:
			var rk := Rect2(rx - 6, rr.get_center().y - 14, 28, 28)
			CU.panel(self, c, rk, 1, dk.call(CU.WHITE))
			TUI.ptext(self, c, rk.get_center(), str(i + 1), 2.5, dk.call(Color8(16, 16, 20)), 1, 1)
			rx = rk.end.x + 12
		else:
			TUI.ptext(self, c, Vector2(rx + 8, rr.get_center().y), str(i + 1), 2.0, dk.call(CU.GREY), 1, 1)
			rx += 30
		# 头像框（示例：斜纹占位）
		var av := Rect2(rx, rr.get_center().y - avs * 0.5, avs, avs)
		CU.panel(self, c, av, 1, dk.call(Color8(14, 14, 16)), dk.call(CU.WHITE if tier == 0 else (CU.GREY if tier == 1 else CU.GREY2)), 1)
		var nk := int(avs / 8.0)
		for k in nk:
			var o := av.position + Vector2(5 + k * (avs - 10) / nk, 5)
			draw_line(o + Vector2(0, avs - 10), o + Vector2((avs - 10) / nk * 0.8, 0), dk.call(CU.GREY2), p)
		# 昵称 + 编号
		var tx := av.end.x + 12
		var nsz: int = [20, 16, 14][tier]
		if tier == 2:
			CU.txt(self, font, Vector2(tx, rr.get_center().y), str(row[0]), nsz, dk.call(CU.GREY))
		else:
			CU.txt(self, font, Vector2(tx, rr.get_center().y - (12 if tier == 0 else 8)), str(row[0]), nsz, dk.call(CU.WHITE))
			TUI.ptext(self, c, Vector2(tx, rr.get_center().y + (14 if tier == 0 else 11)), "#%03d" % (i + 1), 1.0 if tier else 1.5, dk.call(CU.GREY2), 1, 0)
		if tier == 0:
			TUI.ptext(self, c, Vector2(rr.end.x - 118, rr.get_center().y + 1), "TOP", 1.5, dk.call(CU.RED_HI), 1, 2)
		TUI.ptext(self, c, Vector2(rr.end.x - 14, rr.get_center().y), str(row[1]), [5.0, 3.0, 2.0][tier], dk.call(CU.WHITE if tier < 2 else CU.GREY), 1, 2)
		_tail_draw()
		y += h + (10.0 if tier == 0 else 6.0)
	# 我的最高
	var me := Rect2(lr.position.x + 12, lr.end.y - 78, lr.size.x - 24, 62)
	var mq := _oc(_q(0.78, 0.2))   # 「我的最高」最后从下沿升上来（像素步进）
	if mq <= 0.0:
		return
	me.position.y += snappedf((1.0 - mq) * 18.0, p)
	CU.panel(self, c, me, 2, CU.RED_DK, CU.RED, 1)
	CU.panel(self, c, Rect2(me.position.x, me.position.y, 5 * p, me.size.y), 0, CU.RED_HI)
	var av2 := Rect2(me.position.x + 18, me.get_center().y - 20, 40, 40)
	CU.panel(self, c, av2, 1, Color8(14, 14, 16), CU.WHITE, 1)
	var idle := _op_idle(cid) if cid != "" else {}
	if idle.has("tex"):
		OpFig.draw(self, idle, Rect2(av2.position.x + 2, av2.position.y + 2, av2.size.x - 4, av2.size.y - 4), 0, Color(1, 1, 1, 1))
	else:
		CU.txt(self, font, av2.get_center(), "博", 18, CU.GREY, 1)
	CU.txt(self, font, Vector2(av2.end.x + 12, me.get_center().y - 10), "我的最高" + ((" · 总用时 " + _mmss(best_t)) if best > 0 and best_t >= 0.0 else ""), 17, CU.WHITE)
	CU.txt(self, font, Vector2(av2.end.x + 12, me.get_center().y + 13), "已提交", 12, Color(CU.WHITE, 0.6))
	TUI.ptext(self, c, Vector2(me.end.x - 16, me.get_center().y), str(best) if best > 0 else "-", 3.5, CU.WHITE, 1, 2)


## 本机通关局（Contract.my_runs）；截图可用 --ccruns=<等级>:<队长 id>:<秒>;… 假一份，--ccruns=none 看空纪录（只影响显示）
func _hub_runs() -> Array:
	for a in Cfg.dev_args():
		if a.begins_with("--ccruns="):
			var out: Array = []
			for it in a.substr(9).split(";", false):
				var q := it.split(":")
				if q.size() >= 1 and int(q[0]) > 0:
					out.append({"lv": int(q[0]), "cid": q[1] if q.size() > 1 else "", "t": float(q[2]) if q.size() > 2 else -1.0, "date": "12-%02d" % (14 - out.size())})
			return out
	return Contract.my_runs()


## 右（非 Toy 版，12-15 用户）：「我的纪录」——本主题本机最好的 5 局（按 score_of：等级优先、同级比用时），排版沿用排行三级；
## 没有纪录一行空状态；底部一行小字指向 B站版的全服排行
func _hub_mine(c: Dictionary, lr: Rect2) -> void:
	var p := CU.P(c)
	var runs: Array = _hub_runs().slice(0, 5)
	CU.panel(self, c, lr, 4, CU.PANEL, CU.PANEL3, 2)
	CU.txt(self, font, Vector2(lr.position.x + 20, lr.position.y + 30), "我的纪录", 24, CU.WHITE)
	TUI.ptext(self, c, Vector2(lr.position.x + 20 + CU.txt_w(font, "我的纪录", 24) + 12, lr.position.y + 32), "RECORDS", 1.5, CU.GREY2, 1, 0)
	CU.bar_h(self, c, lr.position.x + 14, lr.end.x - 14, lr.position.y + 56, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(lr.get_center().x, lr.end.y - 26), "全服排行在 B站版", 13, CU.GREY2, 1)
	if runs.is_empty():
		if _q(0.32, 0.2) > 0.0:
			CU.txt(self, font, Vector2(lr.get_center().x, lr.position.y + 150), "暂无通关纪录", 17, CU.GREY, 1)
		return
	var y := lr.position.y + 70
	for i in runs.size():
		var r: Dictionary = runs[i]
		var tier := 0 if i == 0 else (1 if i < 3 else 2)
		var h: float = [86.0, 60.0, 46.0][tier]
		var avs: float = [58.0, 38.0, 26.0][tier]
		var rr := Rect2(lr.position.x + 12, y, lr.size.x - 24, h)
		y += h + (10.0 if tier == 0 else 6.0)
		if not _red_wipe(c, rr, _q(0.32 + i * 0.07, 0.24)):   # 逐行红带切入，同排行
			continue
		if tier == 0:
			CU.panel(self, c, rr, 2, Color8(44, 20, 22), CU.RED, 1)
			CU.panel(self, c, Rect2(rr.position.x, rr.position.y, 5 * p, rr.size.y), 0, CU.RED_HI)
		else:
			CU.panel(self, c, rr, 1, Color8(36, 36, 42) if tier == 1 else Color8(26, 26, 30))
		var rx := rr.position.x + (22.0 if tier == 0 else 20.0)
		if tier == 0:
			var rk := Rect2(rx - 6, rr.get_center().y - 22, 40, 44)
			CU.panel(self, c, rk, 2, CU.RED)
			TUI.ptext(self, c, rk.get_center(), "1", 4.0, CU.WHITE, 1, 1)
			rx = rk.end.x + 14
		elif tier == 1:
			var rk := Rect2(rx - 6, rr.get_center().y - 14, 28, 28)
			CU.panel(self, c, rk, 1, CU.WHITE)
			TUI.ptext(self, c, rk.get_center(), str(i + 1), 2.5, Color8(16, 16, 20), 1, 1)
			rx = rk.end.x + 12
		else:
			TUI.ptext(self, c, Vector2(rx + 8, rr.get_center().y), str(i + 1), 2.0, CU.GREY, 1, 1)
			rx += 30
		# 队长头像
		var cid := str(r.cid)
		var av := Rect2(rx, rr.get_center().y - avs * 0.5, avs, avs)
		CU.panel(self, c, av, 1, Color8(14, 14, 16), CU.WHITE if tier == 0 else (CU.GREY if tier == 1 else CU.GREY2), 1)
		var idle := _op_idle(cid) if cid != "" else {}
		if idle.has("tex"):
			OpFig.draw(self, idle, Rect2(av.position.x + 2, av.position.y + 2, av.size.x - 4, av.size.y - 4), 0, Color(1, 1, 1, 1))
		# 队长名 + 用时 · 日期
		var tx := av.end.x + 12
		var nm := _op_name(cid) if cid != "" else "—"
		var ts := _mmss(float(r.t)) if float(r.t) >= 0.0 else "--:--"
		if tier == 2:
			CU.txt(self, font, Vector2(tx, rr.get_center().y), nm, 14, CU.GREY)
			TUI.ptext(self, c, Vector2(rr.end.x - 72, rr.get_center().y), ts, 1.5, CU.GREY2, 1, 2)
		else:
			CU.txt(self, font, Vector2(tx, rr.get_center().y - (12 if tier == 0 else 8)), nm, 20 if tier == 0 else 16, CU.WHITE)
			var sub := "总用时 " + ts + ((" · " + str(r.date)) if str(r.date) != "" else "")
			CU.txt(self, font, Vector2(tx, rr.get_center().y + (14 if tier == 0 else 11)), sub, 13 if tier == 0 else 12, CU.GREY2)
		TUI.ptext(self, c, Vector2(rr.end.x - 14, rr.get_center().y), str(int(r.lv)), [5.0, 3.0, 2.0][tier], CU.WHITE if tier < 2 else CU.GREY, 1, 2)
		_tail_draw()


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
	var p := CU.P(c)
	for ci in COLS.size():
		var x := x0 + ci * (cw + 12.0)
		var y := 76.0
		var ri := 0
		for gi in COLS[ci]:
			var n := 0
			for e in all:
				if int(e.group) == gi:
					n += 1
			if n == 0:
				continue
			# 入场：三列逐列落入（列间 0.09 秒、行间 0.025 秒，每行 0.2 秒从上方 16 落位，像素步进）
			var hq := _q(ci * 0.09 + ri * 0.025, 0.2)
			if hq > 0.0:
				draw_set_transform(Vector2(0, -snappedf((1.0 - _oc(hq)) * 16.0, p)))
				CU.panel(self, c, Rect2(x, y + 6, 8, 16), 0, CU.RED)
				CU.txt(self, font, Vector2(x + 16, y + 14), CD.GROUPS[gi], 16, CU.WHITE)
				CU.bar_h(self, c, x + 22 + CU.txt_w(font, CD.GROUPS[gi], 16), x + cw, y + 13, 1, CU.PANEL3)
				draw_set_transform(Vector2.ZERO)
			y += HEAD_H
			for e in all:
				if int(e.group) != gi:
					continue
				ri += 1
				var rq := _q(ci * 0.09 + ri * 0.025, 0.2)
				var dx := 0.0
				var se := t - float(_shake.get(e.id, -9.0))   # 被互斥降级：左右抖 0.3 秒
				if se >= 0.0 and se < 0.3 and not Cfg.reduce_motion:
					dx = snappedf(sin(se * 60.0) * 4.0 * (1.0 - se / 0.3), p)
				if rq > 0.0:
					draw_set_transform(Vector2(dx, -snappedf((1.0 - _oc(rq)) * 16.0, p)))
					_row(c, Rect2(x, y, cw, ROW_H - 4), e)
					draw_set_transform(Vector2.ZERO)
				else:
					_row_hits(Rect2(x, y, cw, ROW_H - 4), e)
				y += ROW_H
			y += 6
		if ci == 2 and _q(0.3, 0.1) > 0.0:
			_focus_box(c, Rect2(x, y + 4, cw, 628 - y - 4))
	var sq := _oc(_q(0.24, 0.3))   # 已选合约栏从右侧滑入
	if sq > 0.0:
		draw_set_transform(Vector2(snappedf((1.0 - sq) * 40.0, p), 0))
		_selected_panel(c, Rect2(868, 76, vs.x - 868 - 24, 552), total)
		draw_set_transform(Vector2.ZERO)
	# 底栏：返回 · 清空 · 危机等级 + 三角条 · 开始行动
	CU.panel(self, c, Rect2(0, vs.y - 76, vs.x, 76), 0, CU.PANEL)
	CU.bar_h(self, c, 0, vs.x, vs.y - 76, 2, CU.PANEL3)
	_btn(c, Rect2(28, vs.y - 58, 132, 40), "返回", "ESC", false, 17, "back")
	_btn(c, Rect2(172, vs.y - 58, 132, 40), "清空", "BKSP", false, 17, "clear")
	CU.txt(self, font, Vector2(330, vs.y - 38), "危机等级", 16, CU.GREY)
	_odometer(c, Vector2(408, vs.y - 38), _tot, 5.0, 26.0)
	var bx := 408.0 + TUI.ptext_w(c, str(maxi(total, int(ceil(_tot)))), 5.0) + 22.0
	CU.tri_bar(self, c, Vector2(bx, vs.y - 54), 30, mini(int(round(_tot)), 30), 7, 1.0)
	_scale_ticks(c, Vector2(bx, vs.y - 54), 7, 1.0)
	# 原「当前合约难度极大 请谨慎行动」警告删（12-09 用户否推荐线一类提示，等级数字本身就够）
	_btn(c, Rect2(vs.x - 268, vs.y - 62, 240, 48), "开始行动", "ENTER", true, 22, "main")


## 计数器式数字：显示值 v 的整数部分和下一个数上下错开（小数部分 = 滚动进度），往上滚新数从下面来，往下滚从上面来
func _odometer(c: Dictionary, pos: Vector2, v: float, k: float, h: float) -> void:
	var n0 := int(floor(v + 0.0001))
	var f := v - n0
	if f < 0.02:
		TUI.ptext(self, c, pos, str(n0), k, CU.WHITE, 1, 0)
		return
	var p := CU.P(c)
	TUI.ptext(self, c, pos - Vector2(0, snappedf(f * h, p)), str(n0), k, Color(CU.WHITE, 1.0 - f), 1, 0)
	TUI.ptext(self, c, pos + Vector2(0, snappedf((1.0 - f) * h, p)), str(n0 + 1), k, Color(CU.WHITE, f), 1, 0)


## 级格的位置（_row 与动效共用）；tier 从 1 起
func _tier_rect(r: Rect2, tier: int) -> Rect2:
	var tw := 42.0
	return Rect2(r.end.x - 6 - (4 - tier) * (tw + 4) + 4, r.position.y + 3, tw, r.size.y - 6)


## 入场还没落到的行只登记命中区（命中区始终按终态位置，docs/62 §2.5）
func _row_hits(r: Rect2, e: Dictionary) -> void:
	_hits.append([Rect2(r.position.x, r.position.y, r.size.x - 3 * 46.0 - 6, r.size.y), e.id, 0])
	for k in mini(3, e.lv.size()):
		_hits.append([_tier_rect(r, k + 1), e.id, k + 1])


## 一行条目：左图标 + 名，右 Ⅰ / Ⅱ / Ⅲ 格
## 级格动效（_cell，T2 0.16 秒）：原级 → 新级 红块横滑（同条目互斥）；从无到有 = 新格两档弹出（1.25 → 1，steps）；取消 = 红块缩没
func _row(c: Dictionary, r: Rect2, e: Dictionary) -> void:
	var cur := int(pick.get(e.id, 0))
	var an: Array = _cell.get(e.id, [])
	var aq := -1.0
	if not an.is_empty() and not Cfg.reduce_motion:
		aq = clampf((t - float(an[2])) / 0.16, 0.0, 1.0)
		if aq >= 1.0:
			aq = -1.0
	var draw_cur := cur if aq < 0.0 or int(an[0]) == 0 else 0   # 滑动 / 熄灭途中：各格先按未亮画，红块另画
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
		var tr := _tier_rect(r, tier)
		if tier > e.lv.size():
			continue
		_hits.append([tr, e.id, tier])
		var roman: String = ["I", "II", "III"][k]
		if _locked(e, tier):
			CU.panel(self, c, tr, 2, CU.LOCK)
			CU.icon(self, c, "lock", tr.get_center(), 1.0, CU.GREY2)
		elif tier == draw_cur:
			if aq >= 0.0 and int(an[0]) == 0:   # 从无到有：两档弹出（前半 1.25 倍 + 亮边）
				var g := tr.grow(snappedf(tr.size.y * 0.125, CU.P(c))) if aq < 0.5 else tr
				CU.panel(self, c, g, 2, CU.RED, CU.WHITE if aq < 0.5 else CU.RED_HI, 1)
			else:
				CU.panel(self, c, tr, 2, CU.RED, CU.RED_HI, 1)
			TUI.ptext(self, c, Vector2(tr.position.x + 7, tr.get_center().y), roman, 1.0, CU.WHITE, 1, 0)
			TUI.ptext(self, c, Vector2(tr.end.x - 6, tr.get_center().y), str(e.lv[k]), 1.5, CU.WHITE, 1, 2)
		else:
			CU.panel(self, c, tr, 2, CU.PANEL, CU.PANEL3, 1)
			TUI.ptext(self, c, Vector2(tr.position.x + 7, tr.get_center().y), roman, 1.0, CU.GREY2, 1, 0)
			TUI.ptext(self, c, Vector2(tr.end.x - 6, tr.get_center().y), str(e.lv[k]), 1.5, CU.GREY, 1, 2)
	if aq >= 0.0 and int(an[0]) > 0:
		var fr := _tier_rect(r, int(an[0]))
		var m: Rect2
		if int(an[1]) > 0:   # 横滑到新级（in_out_cubic）
			var u := aq * aq * (3.0 - 2.0 * aq)
			m = Rect2(fr.position.lerp(_tier_rect(r, int(an[1])).position, u), fr.size)
		else:   # 取消：缩没
			m = Rect2(fr.get_center() - fr.size * 0.5 * (1.0 - aq), fr.size * (1.0 - aq))
		m.position = CU.snap(c, m.position)
		if m.size.x >= 2.0:
			CU.panel(self, c, m, 2 if m.size.y > 12 else 0, CU.RED, CU.RED_HI, 1)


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
			s = "带 %s 级通关后解锁" % ["Ⅰ", "Ⅱ", "Ⅲ"][k - 1]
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
	var gy := r.end.y - 250   # 雷达区（12-06 常见样式放大到占满面板宽）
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
	var gmx: Array = CD.group_max(theme_id)
	var gh := r.end.y - gy - 6.0
	var rR := CU.radar_fit(font, Vector2(r.size.x * 0.5 - 14.0, gh * 0.5), CD.GROUPS, gmx, 13)
	CU.radar(self, c, font, Vector2(r.get_center().x, gy + gh * 0.5), rR, CD.group_sums(theme_id, pick), gmx, CD.GROUPS, clampf(t / 0.5, 0.0, 1.0), 1.0, 13)


# ---------------------------------------------------------------- ③ 合约结算（一页）
# 12-04 第三轮（用户：「参考一下方舟本体的设计」）。参照板 build/cc_result_ref_1204/_board.png：原作结算从不放大 Q 版小人，
# 危机合约 / 集成战略都用「竖条半身卡」排成格或一排。本作对应：待机帧（@2x）按整数倍裁进卡框——裁到框里不出框、整数倍不发糊、
# 卡框本身就是落脚处不悬空。两个方向待审（--ccres=a|b，缺省 RES_STYLE）：
#   A 合约档案：借危机合约定格页的骨架——左边干员卡格（队长一张全身大卡 + 队员半身卡），右栏自上而下 危机等级大数字 → 刻度 →
#     六维雷达 → 本局数据条 → 签名 → 行动名；红黑斜切只在入场用（红 V 色块扫过后退成右栏左缘一道红带）。
#   B 行动记录：借集成战略结局记录页——抬头「合约完成」大字 + 一句叙事（谁当队长、几人、用时、等级，关键词高亮）；
#     中段 左大数字 / 中雷达 / 右「已处理合约」分项表（借得分明细页：图标 + 名 + 级 + ▲ 等级）；底部全队一排竖卡（队长卡红签）。
# 两个方向共用：伤害占比（Contract.finish 从作战记录 telemetry.op_out 取，没有就不画）、新纪录红戳、签名日期。

const RES_STYLE := "e1"   # e1 = 方舟终端一条条排行（用户 12-05 定，§12.26–12.29；12-07 协调人：缺省切到 e1，电脑 / 手机都走它）；c（B 布局 + 干员排行，12-04 r4）代码先留着，--ccres=c 可看，用户看过再删
var res_style := RES_STYLE


## 干员直接站在页面上（r3，用户「不喜欢那个方框」）：整帧按整数倍画、脚底对齐地面线。
## k = 本地单位每美术像素（8/3 → 1080p 下 4 屏幕像素、4 → 6、16/3 → 8，都是整数，不发糊）
func _stand_op(c: Dictionary, foot_at: Vector2, cid: String, k: float, a: float) -> void:
	var od := _op_idle(cid)
	if not od.has("tex"):
		return
	var p := CU.P(c)
	var tx: Texture2D = od.tex
	var fw := float(od.fw)
	var fh := float(od.fh)
	var hi: float = A.hires_of(tx)
	var ft = od.get("foot")
	var foot := Vector2(fw * 0.5, fh * 0.97)
	if ft is Array and ft.size() >= 2:
		foot = Vector2(float(ft[0]), float(ft[1])) * hi
	var s := k / hi   # 本地单位每贴图像素
	# 接地阴影：两层压扁的像素椭圆
	var w := 22.0 * k
	draw_rect(Rect2(CU.snap(c, foot_at + Vector2(-w * 0.5, -p)), Vector2(w, 2 * p)), Color(0, 0, 0, 0.45 * a))
	draw_rect(Rect2(CU.snap(c, foot_at + Vector2(-w * 0.34, -2 * p)), Vector2(w * 0.68, 4 * p)), Color(0, 0, 0, 0.35 * a))
	var src := Rect2(float(int(t * 8.0) % maxi(1, int(od.get("frames", 1)))) * fw, 0, fw, fh)
	draw_texture_rect_region(tx, Rect2(CU.snap(c, foot_at - foot * s), Vector2(fw, fh) * s), src, Color(1, 1, 1, a))


## 脚下的名字 + 参与度条（不加框）；队长名字前加红色「队长」签
func _op_tag(c: Dictionary, foot_at: Vector2, cid: String, idx: int, lead: bool, share: int, a: float) -> void:
	var nm := _op_name(cid)
	var fs := 17 if lead else 15
	var y := foot_at.y + 16
	var tw := CU.txt_w(font, nm, fs)
	if lead:
		var x0 := foot_at.x - (tw + 48) * 0.5
		var tg := Rect2(x0, y - 10, 40, 20)
		CU.panel(self, c, tg, 0, Color(CU.RED, a))
		CU.txt(self, font, tg.get_center(), "队长", 13, Color(CU.WHITE, a), 1)
		CU.txt(self, font, Vector2(tg.end.x + 8, y), nm, fs, Color(CU.WHITE, a))
	else:
		TUI.ptext(self, c, Vector2(foot_at.x - tw * 0.5 - 6, y), "%02d" % idx, 1.0, Color(CU.GREY2, a), 1, 2)
		CU.txt(self, font, Vector2(foot_at.x, y), nm, fs, Color(CU.WHITE, a), 1)
	if share >= 0:
		var bw := 120.0 if lead else 84.0
		var bx := foot_at.x - bw * 0.5 - 14
		var by := y + 16
		draw_rect(Rect2(bx, by, bw, 3), Color(CU.PANEL3, a))
		draw_rect(Rect2(bx, by, bw * clampf(share / 100.0, 0.0, 1.0), 3), Color(CU.RED_HI if lead else CU.GREY, a))
		TUI.ptext(self, c, Vector2(bx + bw + 6, by + 1.5), "%d%%" % share, 1.0, Color(CU.GREY, a), 1, 0)


## 地面线：一条细线贯穿，队长脚下一段红
func _ground(c: Dictionary, x0: float, x1: float, y: float, lead_x: float, lead_w: float, won: bool) -> void:
	CU.bar_h(self, c, x0, x1, y, 1, CU.PANEL3)
	if lead_x >= 0.0:
		CU.bar_h(self, c, lead_x - lead_w * 0.5, lead_x + lead_w * 0.5, y, 2, CU.RED if won else CU.GREY2)


func _res_info() -> Dictionary:
	var total := int(res.get("lv", CD.total(theme_id, pick)))
	var won: bool = res.get("won", false)
	var prev := int(res.get("prev", 0))
	var squad: Array = res.get("squad", [])
	var cid := str(res.get("cid", squad[0] if not squad.is_empty() else ""))
	var mates := []
	for x in squad:
		if str(x) != cid:
			mates.append(str(x))
	var tt := float(res.get("t", 0.0))
	return {"total": total, "won": won, "prev": prev, "cid": cid, "mates": mates, "share": res.get("share", {}),
		"prev_t": float(res.get("prev_t", -1.0)),
		"newrec": won and Contract.better(total, tt, prev, float(res.get("prev_t", -1.0))),   # 同级用时更短也算新纪录（§14.2）
		"cnt": int(round(total * clampf((t - 0.5) / 0.8, 0.0, 1.0)))}


## 结果标题：通关 / 行动失败（12-08 波次制搁置，没有「行动超时」）
func _res_title(I: Dictionary) -> String:
	return "合约完成" if I.won else "行动失败"


func _res_en(I: Dictionary) -> String:
	return "CONTRACT CLEAR" if I.won else "OPERATION FAILED"


## 失败说明：只记胜局（§14.2）
func _fail_note(_I: Dictionary) -> String:
	return "不计入纪录"


## 纪录对照：「此前最高 31 · 10:48」（旧纪录没有用时只写等级）；新纪录且此前没有纪录时写「本主题首个纪录」
func _prev_note(I: Dictionary, was: bool) -> String:
	if I.prev <= 0:
		return "本主题首个纪录" if was else ""
	var s := ("此前最高 %d" if was else "本主题最高 %d") % I.prev
	if float(I.get("prev_t", -1.0)) >= 0.0:
		s += " · " + _mmss(float(I.prev_t))
	return s


## 新纪录红戳 / 失败说明
func _res_stamp(c: Dictionary, x: float, y: float, I: Dictionary) -> void:
	if I.newrec:
		var sa := clampf((t - 1.3) / 0.15, 0.0, 1.0)
		var st := Rect2(x, y - 24, 132, 48)
		CU.panel(self, c, st, 3, Color(CU.RED, sa), Color(CU.RED_HI, sa), 1)
		CU.txt(self, font, Vector2(st.get_center().x, st.position.y + 19), "新纪录", 20, Color(CU.WHITE, sa), 1)
		TUI.ptext(self, c, Vector2(st.get_center().x, st.position.y + 38), "NEW RECORD", 1.0, Color(CU.WHITE, 0.8 * sa), 1, 1)
	elif not I.won:
		CU.txt(self, font, Vector2(x, y), "%s · 不计入纪录" % _res_title(I), 14, CU.GREY2)   # 大数字旁只写短句（长说明在抬头第二行），别压到雷达


func _res_sign(c: Dictionary, x0: float, x1: float, y: float) -> void:
	CU.txt(self, font, Vector2(x0, y), "合约签名", 13, CU.GREY2)
	CU.txt(self, font, Vector2(x0 + 70, y), "博士", 20, CU.WHITE)
	TUI.ptext(self, c, Vector2(x1, y), str(res.get("date", "")), 1.5, CU.GREY, 1, 2)


func _draw_res(c: Dictionary, vs: Vector2) -> void:
	var I := _res_info()
	if res_style in ["d", "dm", "e1", "e2"] and Cfg.touch_device():
		_draw_res_phone(c, vs, I)
		_bottom(c, vs, "再次作战", "ENTER")
		if res_style == "e1" and _res_detail:
			_detail_e1(c, vs, I)
		return
	if res_style == "e1":
		_draw_res_e1(c, vs, I)
	elif res_style in ["b", "c", "d", "dm", "e2"]:
		_draw_res_b(c, vs, I)
	else:
		_draw_res_a(c, vs, I)
	_bottom(c, vs, "再次作战", "ENTER")


# ---- A 合约档案

func _draw_res_a(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	var p := CU.P(c)
	var won: bool = I.won
	# 右栏底块（斜切左缘）+ 左缘红带；入场时一块大红 V 色块从左扫过再退掉
	var rx := 772.0
	draw_colored_polygon(PackedVector2Array([Vector2(rx, 56), Vector2(vs.x, 56), Vector2(vs.x, vs.y - 64), Vector2(rx - 60, vs.y - 64)]), Color8(24, 24, 29))
	draw_colored_polygon(PackedVector2Array([Vector2(rx - 10, 56), Vector2(rx, 56), Vector2(rx - 60, vs.y - 64), Vector2(rx - 70, vs.y - 64)]), CU.RED if won else CU.PANEL3)
	# 左：干员直接站在页面上——队长前排放大，队员后排 3 人 + 前排 2 人，两条地面线
	var mates: Array = I.mates
	var share: Dictionary = I.share
	var ca := clampf((t - 0.75) / 0.3, 0.0, 1.0)
	var back := mini(3, mates.size())
	_ground(c, 300, 700, 290, -1.0, 0.0, won)
	_ground(c, 36, 700, 470, 170.0, 200.0, won)
	_stand_op(c, Vector2(170, 470), I.cid, 16.0 / 3.0, ca)
	_op_tag(c, Vector2(170, 470), I.cid, 1, true, int(share.get(I.cid, -1)), ca)
	for i in mates.size():
		var a := clampf((t - 0.85 - i * 0.07) / 0.3, 0.0, 1.0)
		var fp := Vector2(350 + i * 150, 290) if i < back else Vector2(425 + (i - back) * 150, 470)
		_stand_op(c, fp, mates[i], 8.0 / 3.0, a)
		_op_tag(c, fp, mates[i], i + 2, false, int(share.get(mates[i], -1)), a)
	if mates.is_empty():
		CU.txt(self, font, Vector2(480, 290), "单人行动", 18, CU.GREY2, 1)
	# 左下：已处理合约（图标格，借原作 2×4 合约格：图标 + 级）
	var iy := 524.0
	CU.txt(self, font, Vector2(36, iy + 8), "已处理合约" if won else "本次合约", 15, CU.GREY)
	_res_icons(c, Vector2(36, iy + 26), 680.0, 34.0, won)
	# 右栏：危机等级大数字 → 刻度 → 雷达 → 本局数据 → 签名 → 行动名
	var x := rx + 18
	var xr := vs.x - 32
	var la := clampf((t - 0.25) / 0.3, 0.0, 1.0)
	CU.txt(self, font, Vector2(x, 86), "危机等级", 16, Color(CU.GREY, la))
	TUI.ptext(self, c, Vector2(xr, 87), "CONTINGENCY LEVEL", 1.0, Color(CU.GREY2, la), 1, 2)
	var nx := _big_lv(c, x, 146, str(I.cnt), 9.0, CU.WHITE if won else CU.GREY)
	_res_stamp(c, nx + 16, 146, I)
	_seg_scale(c, Rect2(x, 204, xr - x, 12), 30, mini(int(I.cnt), 30))
	CU.bar_h(self, c, x, xr, 256, 1, CU.PANEL3)
	var grow := clampf((t - 0.5) / 0.5, 0.0, 1.0)
	CU.radar(self, c, font, Vector2((x + xr) * 0.5, 368), 64.0, CD.group_sums(theme_id, pick), CD.group_max(theme_id), CD.GROUPS, grow, 1.0, 13)
	var sr := Rect2(x, 470, xr - x, 28)
	draw_rect(sr, Color(th.accent, 0.16))
	draw_rect(Rect2(sr.position, Vector2(3 * p, sr.size.y)), th.accent)
	var line := ("用时 %s  ·  剩余生命 %d%%" % [_mmss(float(res.get("t", 0.0))), int(round(float(res.get("hp", 0.0)) * 100.0))]) if won else ("倒下  ·  坚持 %s" % _mmss(float(res.get("t", 0.0))))
	CU.txt(self, font, Vector2(sr.position.x + 14, sr.get_center().y), line, 15, CU.WHITE)
	_res_sign(c, x, xr, 526)
	CU.bar_h(self, c, x, xr, 548, 1, CU.PANEL3)
	CU.emblem(self, c, Vector2(x + 26, 594), 52, th, Color8(24, 24, 29))
	CU.txt(self, font, Vector2(x + 64, 578), "%s · 常驻合约" % th.name, 13, CU.GREY)
	CU.txt(self, font, Vector2(x + 64, 604), "%s #1" % th.op, 26, CU.WHITE)
	# 入场：大红 V 色块从左扫过（0–0.7 秒）
	if t < 0.7:
		var k := t / 0.7
		var ox := -900.0 + k * 2600.0
		var va := 1.0 - clampf((k - 0.6) / 0.4, 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(ox, 56), Vector2(ox + 380, 56), Vector2(ox + 620, 356), Vector2(ox + 380, vs.y - 64), Vector2(ox, vs.y - 64), Vector2(ox + 240, 356)]), Color(CU.RED, 0.92 * va))


## 已处理合约图标格（两方向共用）：x 起点、宽度内换行
func _res_icons(c: Dictionary, o: Vector2, w: float, sz: float, won: bool) -> void:
	var gi := 0
	var per := int(w / (sz + 4))
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var ir := Rect2(o.x + (gi % per) * (sz + 4), o.y + (gi / per) * (sz + 4), sz, sz)
		CU.panel(self, c, ir, 1, Color8(8, 8, 10), CU.WHITE if won else CU.GREY2, 1)
		CU.icon(self, c, str(e.icon), ir.get_center() + Vector2(0, -2), 1.0, CU.WHITE if won else CU.GREY)
		CU.panel(self, c, Rect2(ir.end.x - 13, ir.end.y - 13, 13, 13), 0, CU.RED if won else CU.PANEL3)
		TUI.ptext(self, c, Vector2(ir.end.x - 6.5, ir.end.y - 6.5), str(tier), 1.0, CU.WHITE, 1, 1)
		gi += 1
	if gi == 0:
		CU.txt(self, font, o + Vector2(0, sz * 0.5), "未选条目（常规）", 15, CU.GREY2)


# ---- B 行动记录

func _draw_res_b(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	var p := CU.P(c)
	var won: bool = I.won
	# 抬头：大字结果 + 英文小字 + 一句叙事（关键词主题色）+ 右侧徽记
	var ha := clampf(t / 0.35, 0.0, 1.0)
	CU.bar_v(self, c, 36, 82, 150, 4, CU.RED if won else CU.PANEL3)
	CU.txt(self, font, Vector2(52, 108), _res_title(I), 46, Color(CU.WHITE, ha))
	TUI.ptext(self, c, Vector2(54, 144), _res_en(I), 1.5, Color(th.accent, ha), 1, 0)
	var n_ops: int = (I.mates as Array).size() + 1
	var seg1 := [["博士以 ", false], [_op_name(I.cid), true], [" 为队长，率 ", false], ["%d 名干员" % n_ops, true], ["，用时 ", false], [_mmss(float(res.get("t", 0.0))), true],
		[" 完成「" if won else " 挑战「", false], ["%s #1" % th.op, true], ["」", false]]
	var seg2 := [["合约等级 ", false], [str(I.total), true], [(("，刷新本主题纪录（%s）。" % _prev_note(I, true)) if I.prev > 0 else "，创下本主题首个纪录。") if I.newrec else ("。" if won else "，%s。" % _fail_note(I)), false]]
	if won:
		seg2.append(["剩余生命 ", false])
		seg2.append(["%d%%" % int(round(float(res.get("hp", 0.0)) * 100.0)), true])
	var tx0 := 300.0
	for li in 2:
		var x := tx0
		for sg in [seg1, seg2][li]:
			CU.txt(self, font, Vector2(x, 100 + li * 30), str(sg[0]), 17, Color(th.accent if sg[1] else CU.GREY, ha))
			x += CU.txt_w(font, str(sg[0]), 17)
	_res_sign(c, tx0, tx0 + 420, 162)
	var ebg := Color8(12, 22, 28) if theme_id == "deep_sea" else Color8(24, 28, 34)
	var eb := Rect2(vs.x - 136, 70, 100, 100)
	CU.panel(self, c, eb, 3, ebg, Color(th.accent, 0.5), 1)
	CU.emblem(self, c, eb.get_center(), 88, th, ebg)
	CU.bar_h(self, c, 36, vs.x - 36, 186, 2, CU.PANEL3)
	CU.bar_h(self, c, 36, 260, 186, 2, CU.RED if won else CU.PANEL3)
	# 中段左：危机等级大数字 + 红戳 + 刻度
	var la := clampf((t - 0.25) / 0.3, 0.0, 1.0)
	CU.txt(self, font, Vector2(40, 214), "危机等级", 16, Color(CU.GREY, la))
	var rk := res_style == "c"
	var tb := res_style in ["d", "dm", "e1", "e2"]   # D / E：下方整块给排行，中段压矮
	var ny := 264.0 if tb else (270.0 if rk else 278.0)
	var nx := _big_lv(c, 40, ny, str(I.cnt), 8.0 if tb else (9.0 if rk else 11.0), CU.WHITE if won else CU.GREY)
	_res_stamp(c, nx + 14, ny, I)
	_seg_scale(c, Rect2(40, 306 if tb else (318 if rk else 348), 330, 12), 30, mini(int(I.cnt), 30))
	if rk:   # 通关总用时（§14.2：同级比用时）——刻度下面单独一行，和等级一起读
		var ty := 392.0
		CU.txt(self, font, Vector2(40, ty), "总用时", 16, Color(CU.GREY, la))
		TUI.ptext(self, c, Vector2(104, ty + 1), _mmss(float(res.get("t", 0.0))), 3.0, Color(CU.WHITE if won else CU.GREY, la), 1, 0)
	# 中段中：六维雷达
	var grow := clampf((t - 0.5) / 0.5, 0.0, 1.0)
	var gmx: Array = CD.group_max(theme_id)
	CU.radar(self, c, font, Vector2(580, 276) if tb else Vector2(580, 310), 50.0 if tb else CU.radar_fit(font, Vector2(175, 106), CD.GROUPS, gmx, 13), CD.group_sums(theme_id, pick), gmx, CD.GROUPS, grow, 1.0, 13)
	# 中段右：已处理合约分项表（图标 + 名 + 级 + ▲ 等级），两列
	var tx := 800.0
	CU.txt(self, font, Vector2(tx, 214), "已处理合约" if won else "本次合约", 15, CU.GREY)
	var gi := 0
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var col := gi / 7
		var row := gi % 7
		if col > 1:
			break
		var rr := Rect2(tx + col * 226, 226 + row * 20, 218, 18) if tb else Rect2(tx + col * 226, 232 + row * 27, 218, 24)
		var ra := clampf((t - 0.6 - gi * 0.04) / 0.2, 0.0, 1.0)
		draw_rect(rr, Color(Color8(24, 24, 29), ra))
		CU.icon(self, c, str(e.icon), Vector2(rr.position.x + 13, rr.get_center().y), 2.0 / 3.0, Color(CU.WHITE if won else CU.GREY, ra))
		CU.txt(self, font, Vector2(rr.position.x + 28, rr.get_center().y), str(e.short), 14, Color(CU.WHITE, ra))
		TUI.ptext(self, c, Vector2(rr.end.x - 52, rr.get_center().y), ["", "I", "II", "III"][tier], 1.0, Color(CU.GREY, ra), 1, 2)
		CU.ptri(self, c, Vector2(rr.end.x - 44, rr.get_center().y - 3 * p), 5, true, Color(CU.RED_HI, ra))
		TUI.ptext(self, c, Vector2(rr.end.x - 8, rr.get_center().y), str(int(e.lv[tier - 1])), 1.5, Color(CU.WHITE, ra), 1, 2)
		gi += 1
	if gi == 0:
		CU.txt(self, font, Vector2(tx, 250), "未选条目（常规）", 15, CU.GREY2)
	if rk:
		_res_rank(c, vs, I)
		return
	if res_style == "e1":
		_rank_e1(c, Rect2(36, 370, vs.x - 72, 280), I, false)
		return
	if res_style == "e2":
		_rank_e2(c, Rect2(36, 370, vs.x - 72, 280), I, false)
		return
	if tb:
		_res_table(c, vs, I, res_style == "dm")
		return
	# 底部：全队站在同一条地面线上（队长最左、放大、脚下红段）
	var mates: Array = I.mates
	var share: Dictionary = I.share
	var gy := 600.0
	_ground(c, 36, vs.x - 36, gy, 170.0, 220.0, won)
	var ca := clampf((t - 0.75) / 0.3, 0.0, 1.0)
	_stand_op(c, Vector2(170, gy), I.cid, 4.0, ca)
	_op_tag(c, Vector2(170, gy), I.cid, 1, true, int(share.get(I.cid, -1)), ca)
	var n := mates.size()
	for i in n:
		var a := clampf((t - 0.85 - i * 0.07) / 0.3, 0.0, 1.0)
		var fp := Vector2(400 + i * (740.0 / maxf(1.0, n - 1)) if n > 1 else 760.0, gy)
		_stand_op(c, fp, mates[i], 8.0 / 3.0, a)
		_op_tag(c, fp, mates[i], i + 2, false, int(share.get(mates[i], -1)), a)


# ---- E1 视觉整理（12-05 用户确认 6 条）：顶部合成一条（结果 + 危机等级 + 新纪录）+ 一行总结；雷达 + 按类别分组的已处理合约合成一块；
# 红色只留「新纪录」与「再次作战」；数字只用大号展示字（等级）和表格点阵字；视觉重点只留等级与第一名一行

## 顶部一条：结果字 · 危机等级大数字 · 新纪录 · 纪录说明；右侧签名日期；下面一行总结。返回下沿 y
func _head_e1(c: Dictionary, vs: Vector2, I: Dictionary, ph: bool) -> float:
	var won: bool = I.won
	var ha := clampf(t / 0.35, 0.0, 1.0)
	var x := 40.0
	var cy := 40.0 if ph else 62.0
	var ttl := _res_title(I)
	var tfs := 30
	CU.txt(self, font, Vector2(x, cy), ttl, tfs, Color(CU.WHITE, ha))
	x += CU.txt_w(font, ttl, tfs) + (36.0 if ph else 44.0)
	CU.bar_v(self, c, x - (18.0 if ph else 22.0), cy - 22, cy + 22, 1, CU.PANEL3)
	var la := clampf((t - 0.25) / 0.3, 0.0, 1.0)
	var lfs := 20 if ph else 14
	CU.txt(self, font, Vector2(x, cy), "危机等级", lfs, Color(CU.GREY, la))
	x += CU.txt_w(font, "危机等级", lfs) + 14.0
	x += TUI.ptext(self, c, Vector2(x, cy), str(I.cnt), 4.0 if ph else 7.5, CU.WHITE if won else CU.GREY, 1, 0) + 18.0
	var sa := clampf((t - 1.3) / 0.15, 0.0, 1.0)
	if I.newrec:
		var st := Rect2(x, cy - (19 if ph else 18), 96 if ph else 92, 38 if ph else 36)
		_stamp(c, st, ph)
		x = st.end.x + 14.0
	var note := ""
	if not won:
		note = _fail_note(I)
	elif I.newrec:
		note = _prev_note(I, true)
	elif I.prev > 0:
		note = _prev_note(I, false)
	if note != "":
		CU.txt(self, font, Vector2(x, cy), note, lfs, Color(CU.GREY2, sa if won else la))
	if ph:   # 手机：总结并进标题行（12-07：用时 / 剩余生命 / 队长）
		var segs2 := [["总用时", _mmss(float(res.get("t", 0.0)))]]
		if won:
			segs2.append(["剩余生命", "%d%%" % int(round(float(res.get("hp", 0.0)) * 100.0))])
		segs2.append(["队长", _op_name(I.cid)])
		var rx := vs.x - 40.0
		for si in range(segs2.size() - 1, -1, -1):
			var sg: Array = segs2[si]
			rx -= CU.txt_w(font, str(sg[1]), lfs)
			CU.txt(self, font, Vector2(rx, cy), str(sg[1]), lfs, Color(Color8(206, 206, 212), ha))
			rx -= CU.txt_w(font, str(sg[0]), lfs) + 8.0
			CU.txt(self, font, Vector2(rx, cy), str(sg[0]), lfs, Color(CU.GREY2, ha))
			if si > 0:
				rx -= 28.0
				CU.txt(self, font, Vector2(rx + 14.0, cy), "·", lfs, Color(CU.GREY2, ha), 1)
		var by0 := cy + 34.0
		CU.bar_h(self, c, 36, vs.x - 36, by0, 1, CU.PANEL3)
		return by0
	if not ph:
		var dx := vs.x - 40.0
		dx -= TUI.ptext(self, c, Vector2(dx, cy), str(res.get("date", "")), 1.5, Color(CU.GREY2, ha), 1, 2) + 12.0
		CU.txt(self, font, Vector2(dx, cy), "博士", 15, Color(CU.GREY, ha), 2)
	# 一行总结：主题 / 用时 / 剩余生命 / 队长
	var sy := cy + (48.0 if ph else 46.0)
	var sfs := 20 if ph else 15
	var segs := [["", "%s #1" % th.op], ["总用时", _mmss(float(res.get("t", 0.0)))]]
	if won:
		segs.append(["剩余生命", "%d%%" % int(round(float(res.get("hp", 0.0)) * 100.0))])
	segs.append(["队长", _op_name(I.cid)])
	var sx := 40.0
	for si in segs.size():
		var sg: Array = segs[si]
		if si > 0:
			CU.txt(self, font, Vector2(sx + 12.0, sy), "·", sfs, Color(CU.GREY2, ha), 1)
			sx += 24.0
		if str(sg[0]) != "":
			CU.txt(self, font, Vector2(sx, sy), str(sg[0]), sfs, Color(CU.GREY2, ha))
			sx += CU.txt_w(font, str(sg[0]), sfs) + 6.0
		CU.txt(self, font, Vector2(sx, sy), str(sg[1]), sfs, Color(Color8(206, 206, 212), ha))
		sx += CU.txt_w(font, str(sg[1]), sfs)
	var by := sy + (24.0 if ph else 22.0)
	CU.bar_h(self, c, 36, vs.x - 36, by, 1, CU.PANEL3)
	return by


## 雷达（中性灰白、只写组名）+ 右侧六列：按雷达六类分组列出已处理条目，组标题「类别 当前/上限」
## 新纪录红戳（docs/62 §3.21 盖章）：1.3 秒起 0.15 秒从 1.5 倍砸到 1 倍（out_cubic），落定时整页抖 2–3 像素（_draw 里 _shk）、
## 四周溅 6 粒红墨点 0.45 秒淡出；减少动态效果直接定格、不抖不溅
const INK_DOTS := [[-0.62, -0.9, 3], [0.7, -1.0, 2], [1.12, 0.1, 3], [-1.1, 0.35, 2], [0.35, 1.05, 2], [-0.3, 1.15, 3]]
func _stamp(c: Dictionary, st: Rect2, ph: bool) -> void:
	var sq := _q(1.3, 0.15)
	if sq <= 0.0:
		return
	var sc := 1.0 if Cfg.reduce_motion else lerpf(1.5, 1.0, _oc(sq))
	var ctr := st.get_center()
	draw_set_transform(_shk + ctr * (1.0 - sc), 0.0, Vector2(sc, sc))
	CU.panel(self, c, st, 2, CU.RED, CU.RED_HI if sq < 1.0 else Color(0, 0, 0, 0), 1 if sq < 1.0 else 0)
	CU.txt(self, font, ctr, "新纪录", 20 if ph else 18, CU.WHITE, 1)
	draw_set_transform(_shk)
	var ie := t - 1.45
	if ie >= 0.0 and ie < 0.45 and not Cfg.reduce_motion:
		var p := CU.P(c)
		for d in INK_DOTS:
			var dp: Vector2 = ctr + Vector2(d[0] * st.size.x * 0.5, d[1] * st.size.y * 0.5) * (1.0 + ie * 0.6)
			var ds := float(d[2]) * p
			draw_rect(Rect2(CU.snap(c, dp), Vector2(ds, ds)), Color(CU.RED_HI, 1.0 - ie / 0.45))


func _groups_e1(c: Dictionary, R: Rect2, won: bool, ph := false) -> void:
	var p := CU.P(c)
	var grow := 1.0 if ph else clampf((t - 0.5) / 0.5, 0.0, 1.0)
	var sums: Array = CD.group_sums(theme_id, pick)
	var maxs: Array = CD.group_max(theme_id)
	var rad_w := 330.0 if ph else 290.0
	var rr := CU.radar_fit(font, Vector2(rad_w * 0.5 - 8.0, R.size.y * 0.5 - 2.0), CD.GROUPS, maxs, 23 if ph else 13, true)
	CU.radar(self, c, font, Vector2(R.position.x + rad_w * 0.5 - (5.0 if ph else 15.0), R.get_center().y), rr, sums, maxs, CD.GROUPS, grow, 1.0, 23 if ph else 13, true)
	# 电脑：六列一排；手机：3 × 2 格，字号按手机正文下限
	var ncol := 3 if ph else CD.GROUPS.size()
	var gx0 := R.position.x + rad_w
	var cw := (R.end.x - gx0) / ncol
	var ch := R.size.y / (2.0 if ph else 1.0)
	var fs_h := 23 if ph else 15
	var fs_e := 23 if ph else 14
	var pk := 3.0 if ph else 1.5
	for gi in CD.GROUPS.size():
		var x := gx0 + (gi % ncol) * cw
		var y := R.position.y + (12.0 if not ph else 18.0) + floorf(gi / float(ncol)) * ch
		var ga := 1.0 if ph else clampf((t - 0.55 - gi * 0.04) / 0.2, 0.0, 1.0)
		CU.txt(self, font, Vector2(x, y), str(CD.GROUPS[gi]), fs_h, Color(CU.GREY, ga))
		var vx := x + CU.txt_w(font, str(CD.GROUPS[gi]), fs_h) + 10.0
		vx += TUI.ptext(self, c, Vector2(vx, y), str(int(sums[gi])), pk, Color(CU.WHITE if int(sums[gi]) > 0 else CU.GREY2, ga), 1, 0)
		TUI.ptext(self, c, Vector2(vx + 2.0, y), "/%d" % int(maxs[gi]), pk, Color(CU.GREY2, ga), 1, 0)
		CU.bar_h(self, c, x, x + cw - (24.0 if ph else 16.0), y + (20.0 if ph else 14.0), 1, CU.PANEL3)
		var ey := y + (46.0 if ph else 36.0)
		var n_g := 0
		for e in CD.entries(theme_id):
			if int(e.group) == gi and int(pick.get(e.id, 0)) > 0:
				n_g += 1
		var step := minf(36.0, (ch - 60.0) / maxf(1.0, n_g)) if ph else 24.0
		var any := false
		for e in CD.entries(theme_id):
			if int(e.group) != gi:
				continue
			var tier := int(pick.get(e.id, 0))
			if tier <= 0:
				continue
			any = true
			CU.icon(self, c, str(e.icon), Vector2(x + (10 if ph else 7), ey), 1.0 if ph else 2.0 / 3.0, Color(CU.GREY, ga))
			CU.txt(self, font, Vector2(x + (28 if ph else 20), ey), str(e.short), fs_e, Color(Color8(206, 206, 212) if won else CU.GREY, ga))
			var rx := x + cw - (28.0 if ph else 18.0)
			rx -= TUI.ptext(self, c, Vector2(rx, ey), str(int(e.lv[tier - 1])), pk, Color(CU.WHITE, ga), 1, 2) + 4.0
			var tk := 8.0 if ph else 5.0
			CU.ptri(self, c, Vector2(rx - tk * p, ey - (4.0 if ph else 3.0) * p), int(tk), true, Color(CU.GREY, ga))
			TUI.ptext(self, c, Vector2(rx - (tk * 2.0 + 4.0) * p, ey), ["", "I", "II", "III"][tier], 2.0 if ph else 1.0, Color(CU.GREY2, ga), 1, 2)
			ey += step
		if not any:
			CU.txt(self, font, Vector2(x, ey), "—", fs_e, Color(CU.GREY2, ga))


func _draw_res_e1(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	var y := _head_e1(c, vs, I, false)
	var gh := 136.0
	_groups_e1(c, Rect2(36, y + 10, vs.x - 72, gh), I.won)
	var ry := y + 10 + gh + 8
	CU.bar_h(self, c, 36, vs.x - 36, ry, 1, CU.PANEL3)
	_rank_e1(c, Rect2(36, ry + 10, vs.x - 72, vs.y - 72 - ry - 10), I, false)


## 手机 E1（12-07 用户：分两步「左边大块空、12 很大、排行藏在按钮后面」，改成照电脑版结构一页排开）：
##   顶部一条（结果 + 危机等级 + 新纪录 + 总用时 / 剩余生命 / 队长）→ 一行小雷达 + 已处理条目图标格（点格子开详情层）→ 排行（占比条 + 参与击杀 + 技能）
func _phone_e1(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	var y := _head_e1(c, vs, I, true)
	var gh := 118.0
	_strip_e1(c, Rect2(36, y + 8, vs.x - 72, gh))
	var ry := y + 8 + gh + 6
	CU.bar_h(self, c, 36, vs.x - 36, ry, 1, CU.PANEL3)
	_rank_e1(c, Rect2(36, ry + 6, vs.x - 72, vs.y - 64 - 6 - ry - 6), I, true)


## 手机 E1 中间一行：左小雷达（轴端「组名 n/上限」）+ 右已处理条目图标格（每格图标 + ▲等级，点开详情层）
func _strip_e1(c: Dictionary, R: Rect2) -> void:
	var ga := clampf((t - 0.55) / 0.3, 0.0, 1.0)
	var sums: Array = CD.group_sums(theme_id, pick)
	var maxs: Array = CD.group_max(theme_id)
	var rad_w := 300.0
	var rr := CU.radar_fit(font, Vector2(rad_w * 0.5 - 6.0, R.size.y * 0.5 - 2.0), CD.GROUPS, maxs, 17, true)
	var grow := clampf((t - 0.5) / 0.5, 0.0, 1.0)
	CU.radar(self, c, font, Vector2(R.position.x + rad_w * 0.5, R.get_center().y), rr, sums, maxs, CD.GROUPS, grow, 1.0, 17, true)
	var es: Array = []
	for e in CD.entries(theme_id):
		if int(pick.get(e.id, 0)) > 0:
			es.append(e)
	var gx := R.position.x + rad_w + 24.0
	CU.txt(self, font, Vector2(gx, R.position.y + 12), "已处理合约 %d 条" % es.size(), 17, Color(CU.GREY, ga))
	if not es.is_empty():
		var hint := "点格子看详情"
		CU.txt(self, font, Vector2(R.end.x - CU.txt_w(font, hint, 17), R.position.y + 12), hint, 17, Color(CU.GREY2, ga))
	var top := R.position.y + 30.0
	var gap := 6.0
	var cw := 64.0
	var ncol := maxi(1, int((R.end.x - gx + gap) / (cw + gap)))
	var rows := maxi(1, ceili(es.size() / float(ncol)))
	var chh := minf(78.0, (R.end.y - top - gap * (rows - 1)) / rows)
	var p := CU.P(c)
	for ei in es.size():
		var e: Dictionary = es[ei]
		var tier := int(pick.get(e.id, 0))
		var cr := Rect2(gx + (ei % ncol) * (cw + gap), top + floorf(ei / float(ncol)) * (chh + gap), cw, chh)
		draw_rect(cr, Color(Color8(28, 28, 34), ga))
		var ik := 1.5 if chh >= 60.0 else 1.0
		CU.icon(self, c, str(e.icon), Vector2(cr.get_center().x, cr.position.y + chh * 0.38), ik, Color(Color8(206, 206, 212), ga))
		var ly := cr.end.y - chh * 0.2
		TUI.ptext(self, c, Vector2(cr.get_center().x + 4, ly), str(int(e.lv[tier - 1])), 1.5, Color(CU.WHITE, ga), 1, 0)
		CU.ptri(self, c, Vector2(cr.get_center().x - 5 - 4 * p, ly - 3 * p), 4, true, Color(CU.GREY, ga))
	if not es.is_empty():
		var used := mini(es.size(), ncol)
		_hits.append([Rect2(gx, top, used * (cw + gap) - gap, rows * (chh + gap) - gap), "@detail", 0])
	else:
		CU.txt(self, font, Vector2(gx, R.get_center().y), "无", 17, Color(CU.GREY2, ga))


func _n_pick() -> int:
	var n := 0
	for e in CD.entries(theme_id):
		if int(pick.get(e.id, 0)) > 0:
			n += 1
	return n


## 手机 E1 详情层：压暗 + 面板，内容与电脑版同一块（雷达 + 六组条目），字号放大；点任意处 / 任意键关闭
func _detail_e1(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	_hits.clear()
	var k := maxf(0.001, scale.x)
	draw_rect(Rect2(-position / k, get_viewport_rect().size / k), Color(0, 0, 0, 0.72))
	var R := Rect2(28, 20, vs.x - 56, vs.y - 40)
	CU.panel(self, c, R, 3, CU.PANEL, CU.PANEL3, 1)
	CU.txt(self, font, Vector2(R.position.x + 28, R.position.y + 34), "已处理合约 %d 条" % _n_pick(), 26, CU.WHITE)
	_btn(c, Rect2(R.end.x - 150, R.position.y + 12, 130, 44), "关闭", "", false, 23, "detail_close")
	CU.bar_h(self, c, R.position.x + 16, R.end.x - 16, R.position.y + 68, 1, CU.PANEL3)
	_groups_e1(c, Rect2(R.position.x + 16, R.position.y + 80, R.size.x - 32, R.size.y - 92), I.won, true)
	_hits.append([Rect2(-position / k, get_viewport_rect().size / k), "@detail_close", 0])


# ---- C 干员排行（B 布局的下排换成按贡献排名；12-04 r4）

const RES_ANIM_END := 1.6   # 入场动效（含名次揭晓、条增长、称号）结束的时刻；之前按键 / 点击先跳到定格
const RANK_STEP := 0.08      # 名次从后往前揭晓的间隔
## 称号：按优先级挑，每局最多 3 枚、一人最多 2 枚；没有数据的项不出。
## 只用作战记录里按干员记了的（docs/425 §12.23）：伤害占比 / 治疗 / 击倒 Boss / 参与击杀 / 最高单次伤害 / 技能发动
## （「终结技击杀最多」12-07 删：只有队长放终结技，比不出东西）
const TITLES := [["share", "输出最高", false], ["heal", "治疗最多", false], ["boss", "击倒 Boss", true],
	["kills", "参与击杀最多", false], ["best", "最高一击", false], ["casts", "技能发动最多", false]]


func _op_titles(ids: Array, share: Dictionary, stat: Dictionary) -> Dictionary:
	var out := {}
	var n := 0
	for td in TITLES:
		if n >= 3:
			break
		var best := ""
		var bv := 0.0
		for id in ids:
			var v := float(share.get(id, 0)) if td[0] == "share" else float((stat.get(id, {}) as Dictionary).get(td[0], 0))
			if v > bv:
				bv = v
				best = id
		if best == "" or (out.get(best, []) as Array).size() >= 2:
			continue
		if not out.has(best):
			out[best] = []
		out[best].append(td)
		n += 1
	return out


## 待机帧最高的不透明点在脚底上方几个美术像素（称号贴在头顶用）
var _head := {}
func _head_art(cid: String) -> float:
	if _head.has(cid):
		return _head[cid]
	var od := _op_idle(cid)
	var h := 50.0
	if od.has("tex"):
		var hi: float = A.hires_of(od.tex)
		var bb := UI.idle_bb(od.tex, int(od.frames))
		var ft = od.get("foot")
		var fy := float(od.fh) * 0.97 if not (ft is Array and ft.size() >= 2) else float(ft[1]) * hi
		if bb.has_area():
			h = (fy - bb.position.y) / hi
	_head[cid] = h
	return h


func _res_rank(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	var p := CU.P(c)
	var won: bool = I.won
	var share: Dictionary = I.share
	var ids: Array = [I.cid] + (I.mates as Array)
	ids.sort_custom(func(x, y): return int(share.get(x, -1)) > int(share.get(y, -1)))   # 贡献从高到低；没数据的排后
	var titles := _op_titles(ids, share, res.get("stat", {}))
	var n := ids.size()
	var gy := 600.0
	CU.bar_h(self, c, 36, vs.x - 36, gy, 1, CU.PANEL3)
	CU.txt(self, font, Vector2(40, 446), "本局贡献", 15, CU.GREY)
	TUI.ptext(self, c, Vector2(40, 466), "RANKING", 1.0, CU.GREY2, 1, 0)
	var t_tl := 0.65 + (n - 1) * RANK_STEP + 0.45   # 称号出现：最后一条长完之后
	for i in n:
		var id: String = ids[i]
		var first := i == 0
		var d := 0.65 + (n - 1 - i) * RANK_STEP          # 从最后一名往前揭晓
		var a := clampf((t - d) / 0.2, 0.0, 1.0)
		if a <= 0.0:
			continue
		var gr := 1.0 - pow(1.0 - clampf((t - d - 0.1) / 0.35, 0.0, 1.0), 3.0)
		var fx := 190.0 if first else 430.0 + (i - 1) * (700.0 / maxf(1.0, n - 2))
		if n == 2 and not first:
			fx = 640.0
		var k := 10.0 / 3.0 if first else 8.0 / 3.0   # 第一名 5 屏幕像素 / 美术像素，其余 4
		var fp := Vector2(fx, gy)
		if first:   # 第一名脚下高亮：主题色地面段（不加底块，12-04 用户不要框）
			CU.bar_h(self, c, fx - 110, fx + 110, gy, 2, Color(th.accent, a))
		_stand_op(c, fp, id, k, a)
		# 脚下：名次 + 名字（+ 队长签），下一行贡献条 + 百分比
		var y := gy + 16
		var nm := _op_name(id)
		var fs := 17 if first else 15
		var rs := "%02d" % (i + 1)
		var rkk := 2.0 if first else 1.5
		var rw := TUI.ptext_w(c, rs, rkk, 1)
		var lead: bool = id == str(I.cid)
		var tw := rw + 8 + CU.txt_w(font, nm, fs) + (44 if lead else 0)
		var x0 := fx - tw * 0.5
		TUI.ptext(self, c, Vector2(x0, y), rs, rkk, Color(th.accent if first else CU.GREY, a), 1, 0)
		CU.txt(self, font, Vector2(x0 + rw + 8, y), nm, fs, Color(CU.WHITE, a))
		if lead:
			var tg := Rect2(x0 + tw - 36, y - 9, 36, 18)
			CU.panel(self, c, tg, 0, Color(CU.RED, a))
			CU.txt(self, font, tg.get_center(), "队长", 12, Color(CU.WHITE, a), 1)
		var sv := int(share.get(id, -1))
		if sv >= 0:
			var bw := 150.0 if first else 110.0
			var bx := fx - bw * 0.5 - 16
			var by := y + 16
			draw_rect(Rect2(bx, by, bw, 4 if first else 3), Color(CU.PANEL3, a))
			draw_rect(Rect2(bx, by, bw * clampf(sv / 100.0, 0.0, 1.0) * gr, 4 if first else 3), Color(th.accent if first else CU.GREY, a))
			TUI.ptext(self, c, Vector2(bx + bw + 6, by + 2), "%d%%" % int(round(sv * gr)), 1.0, Color(CU.WHITE if first else CU.GREY, a), 1, 0)
		# 头顶称号：自下往上叠
		var tl: Array = titles.get(id, [])
		if tl.is_empty() or t < t_tl:
			continue
		var ta := clampf((t - t_tl) / 0.15, 0.0, 1.0)
		var hy := gy - _head_art(id) * k - 8
		for j in tl.size():
			var td: Array = tl[j]
			var s: String = td[1]
			var bw2 := CU.txt_w(font, s, 13) + 16
			var br := Rect2(CU.snap(c, Vector2(fx - bw2 * 0.5, hy - 20 - j * 24 + (1.0 - ta) * 6)), Vector2(bw2, 20))
			if td[2]:
				CU.panel(self, c, br, 1, Color(CU.RED, ta))
			else:
				CU.panel(self, c, br, 1, Color(Color8(14, 14, 17), ta), Color(th.accent, ta), 1)
			CU.txt(self, font, br.get_center(), s, 13, Color(CU.WHITE, ta), 1)


# ---- D 一条条的排行（12-04 r5，用户「做成那种一条条的排行呢」）：--ccres=d 整宽一张表；--ccres=dm 左侧第一名全身 + 右侧表

const TROW_H := 34.0      # 普通行高（满编 7 人也放得下）
const ROW_H1 := 50.0     # 第一名行高
const AV_ART := 24.0     # 头像裁切：脚底以上「头顶 − 1」起 24×24 美术像素（头肩）


## 行内头像：待机帧第 0 帧裁头肩，整数倍（k 本地单位 / 美术像素：4/3 → 1080p 2 屏幕像素，2 → 3）
func _avatar(c: Dictionary, o: Vector2, cid: String, k: float, a: float) -> void:
	var od := _op_idle(cid)
	if not od.has("tex"):
		return
	var tx: Texture2D = od.tex
	var hi: float = A.hires_of(tx)
	var ft = od.get("foot")
	var foot := Vector2(float(od.fw) * 0.5, float(od.fh) * 0.97)
	if ft is Array and ft.size() >= 2:
		foot = Vector2(float(ft[0]), float(ft[1])) * hi
	var top := foot.y - (_head_art(cid) + 1.0) * hi
	var src := Rect2(foot.x - AV_ART * hi * 0.5, top, AV_ART * hi, AV_ART * hi).intersection(Rect2(0, 0, float(od.fw), float(od.fh)))
	draw_texture_rect_region(tx, Rect2(CU.snap(c, o), src.size / hi * k), src, Color(1, 1, 1, a))


func _res_table(c: Dictionary, vs: Vector2, I: Dictionary, mvp: bool) -> void:
	var p := CU.P(c)
	var share: Dictionary = I.share
	var stat: Dictionary = res.get("stat", {})
	var ids: Array = [I.cid] + (I.mates as Array)
	ids.sort_custom(func(x, y): return int(share.get(x, -1)) > int(share.get(y, -1)))
	var titles := _op_titles(ids, share, stat)
	var n := ids.size()
	var mx := 0
	for id in ids:
		mx = maxi(mx, int(share.get(id, 0)))
	var base := maxf(10.0, ceilf(mx / 10.0) * 10.0)   # 所有条同一基准：最大值向上取整到 10%
	# 小列只放有数据的：参与击杀 / 终结技击杀 / 技能次数（最高单次伤害只记全局最高那一下，做称号不做列）
	var cols := []
	for cd in [["kills", "参与击杀"], ["casts", "技能"]]:
		for id in ids:
			if (stat.get(id, {}) as Dictionary).has(cd[0]):
				cols.append(cd)
				break
	var x0 := 36.0
	if mvp:
		x0 = 330.0
		_res_mvp(c, Rect2(36, 372, 270, 280), ids[0], I, titles.get(ids[0], []))
	var x1 := vs.x - 36
	var w := x1 - x0
	# 列位置（相对 x0）：名次 | 头像 | 名字 | 条 | 百分比 | 小列 | 称号
	var cx_av := 46.0
	var cx_nm := cx_av + 56.0
	var cx_bar := cx_nm + 150.0
	var bar_w := w * (0.30 if not mvp else 0.26)
	var cx_pct := cx_bar + bar_w + 10.0
	var col_w := 74.0
	var cx_col := cx_pct + 56.0
	var cx_tl := cx_col + cols.size() * col_w + 12.0
	var y := 372.0
	# 表头
	CU.txt(self, font, Vector2(x0 + 6, y + 8), "本局贡献", 14, CU.GREY)
	TUI.ptext(self, c, Vector2(x0 + cx_nm, y + 8), "RANKING", 1.0, CU.GREY2, 1, 0)
	TUI.ptext(self, c, Vector2(x0 + cx_bar, y + 8), "0", 1.0, CU.GREY2, 1, 0)
	TUI.ptext(self, c, Vector2(x0 + cx_bar + bar_w, y + 8), "%d%%" % int(base), 1.0, CU.GREY2, 1, 2)
	for ci in cols.size():
		CU.txt(self, font, Vector2(x0 + cx_col + ci * col_w + col_w - 8, y + 8), cols[ci][1], 12, CU.GREY2, 2)
	if not titles.is_empty():
		CU.txt(self, font, Vector2(x0 + cx_tl, y + 8), "称号", 12, CU.GREY2)
	y += 20.0
	CU.bar_h(self, c, x0, x1, y, 1, CU.PANEL3)
	y += 2.0
	for i in n:
		var id: String = ids[i]
		var first := i == 0
		var rh := ROW_H1 if first else TROW_H
		var d := 0.6 + (n - 1 - i) * 0.07          # 从最后一行往上依次滑入
		var e := clampf((t - d) / 0.22, 0.0, 1.0)
		var a := e
		var gr := 1.0 - pow(1.0 - clampf((t - d - 0.1) / 0.35, 0.0, 1.0), 3.0)
		var ry := y + (1.0 - (1.0 - pow(1.0 - e, 3.0))) * 22.0
		var cy := ry + rh * 0.5
		if a > 0.0:
			# 行底：第一名主题色淡底 + 左端色条；其余交替深浅；行间细分隔线
			if first:
				draw_rect(Rect2(x0, ry, w, rh), Color(th.accent, 0.13 * a))
				draw_rect(Rect2(x0, ry, 3 * p, rh), Color(th.accent, a))
			elif i % 2 == 0:
				draw_rect(Rect2(x0, ry, w, rh), Color(Color8(24, 24, 29), a))
			else:
				draw_rect(Rect2(x0, ry, w, rh), Color(Color8(19, 19, 23), a))
			var rs := "%02d" % (i + 1)
			TUI.ptext(self, c, Vector2(x0 + 26, cy), rs, 2.0 if first else 1.5, Color(th.accent if first else CU.GREY, a), 1, 1)
			var ak := 2.0 if first else 4.0 / 3.0
			_avatar(c, Vector2(x0 + cx_av, cy - AV_ART * ak * 0.5), id, ak, a)
			var nm := _op_name(id)
			var fs := 18 if first else 15
			CU.txt(self, font, Vector2(x0 + cx_nm, cy), nm, fs, Color(CU.WHITE, a))
			if id == str(I.cid):
				var tg := Rect2(x0 + cx_nm + CU.txt_w(font, nm, fs) + 8, cy - 9, 36, 18)
				CU.panel(self, c, tg, 0, Color(CU.RED, a))
				CU.txt(self, font, tg.get_center(), "队长", 12, Color(CU.WHITE, a), 1)
			var sv := int(share.get(id, -1))
			var bh := 10.0 if first else 6.0
			draw_rect(Rect2(x0 + cx_bar, cy - bh * 0.5, bar_w, bh), Color(Color8(12, 12, 15), a))
			if sv >= 0:
				draw_rect(Rect2(x0 + cx_bar, cy - bh * 0.5, bar_w * clampf(sv / base, 0.0, 1.0) * gr, bh), Color(th.accent if first else CU.GREY, a))
				TUI.ptext(self, c, Vector2(x0 + cx_pct + 46, cy), "%d%%" % int(round(sv * gr)), 2.0 if first else 1.5, Color(CU.WHITE if first else CU.GREY, a), 1, 2)
			var st: Dictionary = stat.get(id, {})
			for ci in cols.size():
				var v := int(st.get(cols[ci][0], 0))
				TUI.ptext(self, c, Vector2(x0 + cx_col + ci * col_w + col_w - 8, cy), str(int(round(v * gr))) if v > 0 else "-", 1.5, Color(CU.WHITE if v > 0 else CU.GREY2, a), 1, 2)
			var tl: Array = titles.get(id, [])
			var tx := x0 + cx_tl
			var ta := clampf((t - 1.3) / 0.15, 0.0, 1.0) * a
			for td in tl:
				var s: String = td[1]
				var bw := CU.txt_w(font, s, 13) + 14
				var br := Rect2(CU.snap(c, Vector2(tx, cy - 10)), Vector2(bw, 20))
				if td[2]:
					CU.panel(self, c, br, 1, Color(CU.RED, ta))
				else:
					CU.panel(self, c, br, 1, Color(Color8(14, 14, 17), ta), Color(th.accent, ta), 1)
				CU.txt(self, font, br.get_center(), s, 13, Color(CU.WHITE, ta), 1)
				tx += bw + 6
		y += rh
		CU.bar_h(self, c, x0, x1, y, 1, Color(Color8(34, 34, 40), a))


## dm 版左侧：第一名全身（站在地面线上）+ 名次 MVP
func _res_mvp(c: Dictionary, r: Rect2, id: String, I: Dictionary, tl: Array) -> void:
	var a := clampf((t - 1.0) / 0.3, 0.0, 1.0)
	var gy := r.end.y - 44
	var fx := r.get_center().x
	CU.bar_h(self, c, r.position.x, r.end.x, gy, 2, Color(th.accent, a))
	_stand_op(c, Vector2(fx, gy), id, 10.0 / 3.0, a)
	TUI.ptext(self, c, Vector2(r.position.x + 4, r.position.y + 14), "MVP", 2.0, Color(th.accent, a), 1, 0)
	var nm := _op_name(id)
	CU.txt(self, font, Vector2(fx, gy + 18), nm, 18, Color(CU.WHITE, a), 1)
	if id == str(I.cid):
		var tg := Rect2(fx + CU.txt_w(font, nm, 18) * 0.5 + 8, gy + 9, 36, 18)
		CU.panel(self, c, tg, 0, Color(CU.RED, a))
		CU.txt(self, font, tg.get_center(), "队长", 12, Color(CU.WHITE, a), 1)


# ---- D 手机版式（12-04 r6，协调人审片：844×390 下字认不出）：中段收成一行摘要，高度全给排行表。
# 手机上设计高度 PHONE_H 560（≈ 1.12 界面像素 / 设计像素），字号按 docs/37 手机下限：正文 ≥ 17、次要 ≥ 13、按钮 ≥ 18 界面像素，这里取正文 20+、次要 16+

const TITLE_SHORT := {"输出最高": "输出", "治疗最多": "治疗", "击倒 Boss": "Boss", "终结技击杀最多": "终结", "参与击杀最多": "击杀", "最高一击": "一击", "技能发动最多": "技能"}


func _draw_res_phone(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	if res_style == "e1":
		_phone_e1(c, vs, I)
		return
	var won: bool = I.won
	var ha := clampf(t / 0.35, 0.0, 1.0)
	# 抬头：结果大字 + 一行（行动名 · 用时 · 剩余生命）；右侧危机等级大数字 + 新纪录
	CU.bar_v(self, c, 36, 66, 138, 4, CU.RED if won else CU.PANEL3)
	CU.txt(self, font, Vector2(52, 88), _res_title(I), 38, Color(CU.WHITE, ha))
	var line := "%s #1 · 用时 %s" % [th.op, _mmss(float(res.get("t", 0.0)))]
	if won:
		line += " · 剩余生命 %d%%" % int(round(float(res.get("hp", 0.0)) * 100.0))
	CU.txt(self, font, Vector2(52, 126), line, 20, Color(CU.GREY, ha))
	CU.txt(self, font, Vector2(760, 76), "危机等级", 20, Color(CU.GREY, ha))
	var nx := _big_lv(c, 760, 120, str(I.cnt), 6.0, CU.WHITE if won else CU.GREY)
	if I.newrec:
		var sa := clampf((t - 1.3) / 0.15, 0.0, 1.0)
		var st := Rect2(nx + 14, 98, 112, 44)
		CU.panel(self, c, st, 3, Color(CU.RED, sa), Color(CU.RED_HI, sa), 1)
		CU.txt(self, font, st.get_center(), "新纪录", 22, Color(CU.WHITE, sa), 1)
	# 摘要一行：六组等级 + 已处理条数（雷达 / 合约列表折叠；完整内容看电脑版或进合约页）
	var y := 170.0
	var x := 40.0
	var sums: Array = CD.group_sums(theme_id, pick)
	var icons := _group_icons()
	for gi in CD.GROUPS.size():
		CU.icon(self, c, str(icons[gi]) if gi < icons.size() else "", Vector2(x + 10, y), 2.0 / 3.0, CU.GREY)
		CU.txt(self, font, Vector2(x + 24, y), str(CD.GROUPS[gi]), 18, CU.GREY)
		x += 24 + CU.txt_w(font, str(CD.GROUPS[gi]), 18) + 6
		TUI.ptext(self, c, Vector2(x, y), str(int(sums[gi])), 2.5, CU.WHITE, 1, 0)
		x += TUI.ptext_w(c, str(int(sums[gi])), 2.5, 1) + 26
	var n_pick := 0
	for e in CD.entries(theme_id):
		if int(pick.get(e.id, 0)) > 0:
			n_pick += 1
	CU.txt(self, font, Vector2(vs.x - 40, y), "已处理合约 %d 条" % n_pick, 18, CU.GREY, 2)
	CU.bar_h(self, c, 36, vs.x - 36, 196, 1, CU.PANEL3)
	if res_style == "e1":
		_rank_e1(c, Rect2(36, 204, vs.x - 72, vs.y - 72 - 204), I, true)
		return
	if res_style == "e2":
		_rank_e2(c, Rect2(36, 204, vs.x - 72, vs.y - 72 - 204), I, true)
		return
	# 排行表
	var share: Dictionary = I.share
	var stat: Dictionary = res.get("stat", {})
	var ids: Array = [I.cid] + (I.mates as Array)
	ids.sort_custom(func(a, b): return int(share.get(a, -1)) > int(share.get(b, -1)))
	var titles := _op_titles(ids, share, stat)
	var n := ids.size()
	var mx := 0
	for id in ids:
		mx = maxi(mx, int(share.get(id, 0)))
	var base := maxf(10.0, ceilf(mx / 10.0) * 10.0)
	var cols := []
	for cd in [["kills", "击杀"], ["casts", "技能"]]:
		for id in ids:
			if (stat.get(id, {}) as Dictionary).has(cd[0]):
				cols.append(cd)
				break
	var x0 := 36.0
	var x1 := vs.x - 36
	var cx_nm := 140.0
	var cx_bar := 330.0
	var bar_w := 250.0
	var cx_pct := cx_bar + bar_w + 82.0     # 百分比右缘
	var col_w := 92.0
	var cx_col := cx_pct + 30.0
	var cx_tl := cx_col + cols.size() * col_w + 14.0
	y = 206.0
	CU.txt(self, font, Vector2(x0 + 8, y + 12), "本局贡献", 16, CU.GREY2)
	for ci in cols.size():
		CU.txt(self, font, Vector2(cx_col + (ci + 1) * col_w - 6, y + 12), cols[ci][1], 16, CU.GREY2, 2)
	y += 26.0
	var rh0 := minf(62.0, (vs.y - 72 - y) / maxf(1.0, n + 0.2))
	for i in n:
		var id: String = ids[i]
		var first := i == 0
		var rh := rh0 * (1.2 if first else 1.0)
		var d := 0.6 + (n - 1 - i) * 0.07
		var e := clampf((t - d) / 0.22, 0.0, 1.0)
		var gr := 1.0 - pow(1.0 - clampf((t - d - 0.1) / 0.35, 0.0, 1.0), 3.0)
		var ry := y + pow(1.0 - e, 3.0) * 22.0
		var cy := ry + rh * 0.5
		if e > 0.0:
			if first:
				draw_rect(Rect2(x0, ry, x1 - x0, rh), Color(th.accent, 0.13 * e))
				draw_rect(Rect2(x0, ry, 4, rh), Color(th.accent, e))
			elif i % 2 == 0:
				draw_rect(Rect2(x0, ry, x1 - x0, rh), Color(Color8(24, 24, 29), e))
			TUI.ptext(self, c, Vector2(x0 + 30, cy), "%02d" % (i + 1), 3.0, Color(th.accent if first else CU.GREY, e), 1, 1)
			var ak := 2.0 if rh >= 50.0 else 4.0 / 3.0
			_avatar(c, Vector2(x0 + 58, cy - AV_ART * ak * 0.5), id, ak, e)
			var nm := _op_name(id)
			CU.txt(self, font, Vector2(cx_nm, cy), nm, 24 if first else 22, Color(CU.WHITE, e))
			if id == str(I.cid):   # 队长签放名字下方一点，避免长名字撞到条
				var tw := CU.txt_w(font, nm, 24 if first else 22)
				var tg := Rect2(minf(cx_nm + tw + 8, cx_bar - 52), cy - 13, 46, 26)
				CU.panel(self, c, tg, 0, Color(CU.RED, e))
				CU.txt(self, font, tg.get_center(), "队长", 17, Color(CU.WHITE, e), 1)
			var sv := int(share.get(id, -1))
			var bh := 12.0 if first else 8.0
			draw_rect(Rect2(cx_bar, cy - bh * 0.5, bar_w, bh), Color(Color8(12, 12, 15), e))
			if sv >= 0:
				draw_rect(Rect2(cx_bar, cy - bh * 0.5, bar_w * clampf(sv / base, 0.0, 1.0) * gr, bh), Color(th.accent if first else CU.GREY, e))
				TUI.ptext(self, c, Vector2(cx_pct, cy), "%d%%" % int(round(sv * gr)), 3.0, Color(CU.WHITE if first else CU.GREY, e), 1, 2)
			var st: Dictionary = stat.get(id, {})
			for ci in cols.size():
				var v := int(st.get(cols[ci][0], 0))
				TUI.ptext(self, c, Vector2(cx_col + (ci + 1) * col_w - 6, cy), str(int(round(v * gr))) if v > 0 else "-", 2.5, Color(CU.WHITE if v > 0 else CU.GREY2, e), 1, 2)
			# 称号：两字短标（放不下全名）
			var tx := cx_tl
			var ta := clampf((t - 1.3) / 0.15, 0.0, 1.0) * e
			for td in titles.get(id, []):
				var s: String = TITLE_SHORT.get(td[1], td[1])
				var bw := CU.txt_w(font, s, 18) + 14
				var br := Rect2(CU.snap(c, Vector2(tx, cy - 14)), Vector2(bw, 28))
				if td[2]:
					CU.panel(self, c, br, 1, Color(CU.RED, ta))
				else:
					CU.panel(self, c, br, 1, Color(Color8(14, 14, 17), ta), Color(th.accent, ta), 1)
				CU.txt(self, font, br.get_center(), s, 18, Color(CU.WHITE, ta), 1)
				tx += bw + 6
		y += rh
		CU.bar_h(self, c, x0, x1, y, 1, Color(Color8(34, 34, 40), e))


# ---- E 排行加设计感（12-04 用户「排行能不能做的有设计感一点」，两版样张待挑）
# 共同：不套方框；主题色只给第一名；行 / 卡依次滑入（从最后一名往前）、条从 0 长；按键跳到定格（RES_ANIM_END）

## 排名共用数据：按贡献排序的 id、称号、条的同一基准、有数据的小列
func _rank_prep(I: Dictionary) -> Dictionary:
	var share: Dictionary = I.share
	var stat: Dictionary = res.get("stat", {})
	var ids: Array = [I.cid] + (I.mates as Array)
	ids.sort_custom(func(a, b): return int(share.get(a, -1)) > int(share.get(b, -1)))
	var mx := 0
	for id in ids:
		mx = maxi(mx, int(share.get(id, 0)))
	var cols := []
	for cd in [["kills", "参与击杀", "击杀"], ["casts", "技能", "技能"]]:   # 终结技击杀列 12-07 删（只有队长放终结技）
		for id in ids:
			if (stat.get(id, {}) as Dictionary).has(cd[0]):
				cols.append(cd)
				break
	return {"ids": ids, "share": share, "stat": stat, "titles": _op_titles(ids, share, stat), "base": maxf(10.0, ceilf(mx / 10.0) * 10.0), "cols": cols}


## 第 i 名（0 起）的入场进度：从最后一名往前揭晓
func _rank_e(i: int, n: int) -> Array:
	var d := 0.6 + (n - 1 - i) * 0.08
	var e := clampf((t - d) / 0.25, 0.0, 1.0)
	var gr := 1.0 - pow(1.0 - clampf((t - d - 0.12) / 0.4, 0.0, 1.0), 3.0)
	return [e, gr]


## 高清圆头像（12-04 用户「为什么我们不用头像而是把立绘砍一半」）：同 HUD 徽记 hud_ult_v._avatar_hi——@2x 待机第 0 帧按
## art/operators/avatar_eyes.json 双眼中点对齐（眼睛在圆心上方 EYE_UP 半径、眼距 = 半径 × EYE_D）；表里没有的人退回
## hud_ult._head 的取法（待机帧并集区顶部 42% 高的正方形）。返回 [贴图, 源正方形]，按干员缓存
var _av_src := {}

func _avatar_src(cid: String) -> Array:
	if _av_src.has(cid):
		return _av_src[cid]
	var out: Array = []
	var od := _op_idle(cid)
	if od.has("tex"):
		var tx: Texture2D = od.tex
		if tx is CanvasTexture and (tx as CanvasTexture).diffuse_texture != null:
			tx = (tx as CanvasTexture).diffuse_texture
		var ey: Dictionary = HudUltV.eyes_table().get(cid, {})
		if not ey.is_empty() and float(ey.get("fh", 0.0)) > 0.0:
			var kk: float = float(tx.get_height()) / float(ey.fh)
			var side: float = float(ey.d) * kk * 2.0 / HudUltV.EYE_D
			var ctr := Vector2(float(ey.eye[0]), float(ey.eye[1])) * kk + Vector2(0.0, HudUltV.EYE_UP * side * 0.5)
			ctr.x -= float(tx.get_meta(&"_crop_dx", 0))
			out = [tx, Rect2(ctr - Vector2(side, side) * 0.5, Vector2(side, side))]
		else:
			var bb: Rect2 = UI.idle_bb(tx, int(od.frames))
			if bb.size.y > 0.0:
				var s: float = clampf(bb.size.y * 0.42, 4.0, bb.size.x if bb.size.x > 0.0 else 4.0)
				s = maxf(s, minf(bb.size.x, bb.size.y) * 0.5)
				out = [tx, Rect2(bb.position.x + bb.size.x * 0.5 - s * 0.5, bb.position.y - s * 0.04, s, s)]
	_av_src[cid] = out
	return out


## 圆形头像徽记：暗底圆 + 头像（贴图多边形圆裁）+ 细圈；first 用主题色圈。整个徽记都在 c±r 内，不出框
func _badge(ctr: Vector2, r: float, cid: String, a: float, first: bool) -> void:
	draw_circle(ctr, r + 2.0, Color(Color8(12, 12, 15), a))
	var hd := _avatar_src(cid)
	if not hd.is_empty():
		var tx: Texture2D = hd[0]
		var src: Rect2 = hd[1]
		var ts: Vector2 = tx.get_size()
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 32:
			var d := Vector2.from_angle(TAU * i / 32.0)
			pts.append(ctr + d * r)
			uvs.append((src.get_center() + d * src.size.x * 0.5) / ts)
		draw_colored_polygon(pts, Color(1, 1, 1, a), uvs, tx)
	draw_arc(ctr, r + 1.0, 0.0, TAU, 48, Color(th.accent, a) if first else Color(1, 1, 1, 0.22 * a), 2.0 if first else 1.5, true)


## 空心描边像素数字：外圈描边色、芯是底色
func _hollow(c: Dictionary, pos: Vector2, s: String, k: float, col: Color, core: Color, align := 0) -> void:
	var d := maxf(1.5, k * 0.5)
	for o in [Vector2(-d, 0), Vector2(d, 0), Vector2(0, -d), Vector2(0, d)]:
		TUI.ptext(self, c, pos + o, s, k, col, 1, align)
	TUI.ptext(self, c, pos, s, k, core, 1, align)


## 分段像素块条：n 段，亮段数 = 占比 / 基准 × n × 增长进度
func _seg_bar(r: Rect2, n: int, frac: float, on: Color, off: Color) -> void:
	var gap := 2.0
	var w := (r.size.x - gap * (n - 1)) / n
	var lit := int(round(clampf(frac, 0.0, 1.0) * n))
	for j in n:
		draw_rect(Rect2(r.position.x + j * (w + gap), r.position.y, w, r.size.y), on if j < lit else off)


## 称号小牌（手机用两字短标）；返回宽
func _title_chip(c: Dictionary, x: float, cy: float, td: Array, ph: bool, a: float, outline := false, fs_ph := 18) -> float:
	var s: String = TITLE_SHORT.get(td[1], td[1]) if ph else str(td[1])
	var fs := fs_ph if ph else 13
	var bw := CU.txt_w(font, s, fs) + 14
	var bh := (fs_ph + 10) if ph else 20
	var br := Rect2(CU.snap(c, Vector2(x, cy - bh * 0.5)), Vector2(bw, bh))
	if td[2] and not outline:
		CU.panel(self, c, br, 1, Color(CU.RED, a))
	else:
		CU.panel(self, c, br, 1, Color(Color8(14, 14, 17), a), Color(CU.GREY2, a), 1)
	CU.txt(self, font, br.get_center(), s, fs, Color(CU.WHITE, a), 1)
	return bw


## E1「方舟终端」：斜切平行四边形行、名次点阵字（第一名主题色）、高清圆头像、分段像素块条、行间斜向细缝（12-05 视觉整理）
func _rank_e1(c: Dictionary, R: Rect2, I: Dictionary, ph: bool) -> void:
	var P := _rank_prep(I)
	var ids: Array = P.ids
	var n := ids.size()
	var share: Dictionary = P.share
	var stat: Dictionary = P.stat
	var cols: Array = P.cols
	var x0 := R.position.x
	var x1 := R.end.x
	var sk := 18.0                      # 斜切量
	# 手机（12-07）：和电脑同列（占比条 + 参与击杀 + 技能），字号按 docs/37 手机下限（正文 ≥ 17、小标 ≥ 13）
	var fs_nm := 20 if ph else 17
	var fs_lab := 17 if ph else 13
	var fs_chip := 17                   # 手机称号 / 队长签字号
	var nk := 2.0 if ph else 1.5
	var c_av := x0 + (70.0 if ph else 66.0)
	var av_r := 19.0 if ph else 18.0    # 头像半径
	var av_r1 := 23.0 if ph else 25.0   # 第一名稍大
	var c_nm := c_av + av_r * 2.0 + 12.0 if ph else c_av + 46.0
	var bar_w := 180.0                  # 分段条
	var dim := Color8(200, 200, 206)    # 非第一名退一档
	var y := R.position.y
	var hh := 26.0 if ph else 22.0
	var gap := 4.0
	var rh := minf(50.0 if ph else 44.0, (R.end.y - y - hh - 6.0 - gap * (n - 1)) / (n + (0.15 if ph else 0.4)))
	var k1 := 1.15 if ph else 1.4       # 第一名行高倍数
	# 名字 + 队长签 + 称号的最右端：数据块紧跟其后（12-05 r2：电脑版名字到条之间不留大空白）
	var name_end := 0.0
	for i in n:
		var id: String = ids[i]
		var first := i == 0
		var h := rh * (k1 if first else 1.0)
		var ar := minf(av_r1 if first else av_r, h * 0.5 - 4.0)
		var nx := (c_av + (av_r1 if first else av_r) + ar + 12.0) if first else c_nm
		var ex := nx + CU.txt_w(font, _op_name(id), fs_nm + (2 if first else 0)) + 10.0
		if id == str(I.cid):
			ex += (CU.txt_w(font, "队长", fs_chip) + 14.0 if ph else 38.0) + 8.0
		for td in P.titles.get(id, []):
			var s: String = TITLE_SHORT.get(td[1], td[1]) if ph else str(td[1])
			ex += CU.txt_w(font, s, fs_chip if ph else 13) + 14.0 + 6.0
		name_end = maxf(name_end, ex)
	var c_bar := maxf(c_nm + (150.0 if ph else 200.0), name_end + (24.0 if ph else 36.0))
	var x_r := x1 - (40.0 if ph else 56.0)
	# 占比紧跟条，右侧数字列在剩余宽度里匀开（终结技列删掉后宽度自然匀给其余列）
	var c_pct := c_bar + bar_w + (70.0 if ph else 76.0)
	var col_w := (x_r - c_pct) / maxf(1.0, cols.size())
	var c_col := c_pct
	CU.txt(self, font, Vector2(x0 + sk, y + hh * 0.5), "本局贡献", fs_lab, CU.GREY2)
	CU.txt(self, font, Vector2(c_pct, y + hh * 0.5), "占比", fs_lab, CU.GREY2, 2)
	for ci in cols.size():
		CU.txt(self, font, Vector2(c_col + (ci + 1) * col_w - 6, y + hh * 0.5), cols[ci][1], fs_lab, CU.GREY2, 2)
	y += hh + 6.0
	for i in n:
		var id: String = ids[i]
		var first := i == 0
		var h := rh * (k1 if first else 1.0)
		var ea: Array = _rank_e(i, n)
		var e: float = ea[0]
		var gr: float = ea[1]
		if e > 0.0:
			var ox := (1.0 - (1.0 - pow(1.0 - e, 3.0))) * 60.0   # 从右侧斜着滑入
			var ry := y
			var a := e
			var poly := PackedVector2Array([Vector2(x0 + sk + ox, ry), Vector2(x1 + ox, ry), Vector2(x1 - sk + ox, ry + h), Vector2(x0 + ox, ry + h)])
			if first:
				draw_colored_polygon(poly, Color(th.accent, 0.16 * a))
				draw_colored_polygon(PackedVector2Array([Vector2(x0 + sk + ox, ry), Vector2(x0 + sk + 6 + ox, ry), Vector2(x0 + 6 + ox, ry + h), Vector2(x0 + ox, ry + h)]), Color(th.accent, a))
			else:
				draw_colored_polygon(poly, Color(Color8(28, 28, 34) if i % 2 == 1 else Color8(21, 21, 26), a))
			var cy := ry + h * 0.5
			# 名次：表格点阵字、普通字重，第一名只用主题色区分（12-05 去掉空心描边）
			TUI.ptext(self, c, Vector2(x0 + sk + 12 + ox, cy), "%02d" % (i + 1), nk + 0.5, Color(th.accent if first else CU.GREY2, a), 1, 0)
			# 头像：高清圆徽记（同 HUD），统一大小，第一名稍大，都收在行内
			var ar := minf(av_r1 if first else av_r, h * 0.5 - 4.0)
			var acx := c_av + (av_r1 if first else av_r)
			_badge(Vector2(acx + ox, cy), ar, id, a, first)
			var nx := (acx + ar + 12.0) if first else c_nm
			var nm := _op_name(id)
			var nfs := fs_nm + (2 if first else 0)
			CU.txt(self, font, Vector2(nx + ox, cy), nm, nfs, Color(CU.WHITE if first else dim, a))
			var tx := nx + CU.txt_w(font, nm, nfs) + 10.0 + ox
			if id == str(I.cid):
				var tw := (CU.txt_w(font, "队长", fs_chip) + 14.0) if ph else 38.0
				var th_ := float(fs_chip + 10) if ph else 20.0
				var tg := Rect2(tx, cy - th_ * 0.5, tw, th_)
				tx = tg.end.x + 8.0
				CU.panel(self, c, tg, 0, Color(Color8(14, 14, 17), a), Color(CU.GREY2, a), 1)   # 12-05：队长签改描边，红只留新纪录 / 再次作战
				CU.txt(self, font, tg.get_center(), "队长", fs_chip if ph else 13, Color(CU.GREY, a), 1)
			var sv := int(share.get(id, -1))
			if sv >= 0:
				if true:
					var bh := 12.0 if first else 8.0
					_seg_bar(Rect2(c_bar + ox, cy - bh * 0.5, bar_w, bh), 12, sv / float(P.base) * gr,
						Color(th.accent if first else Color(0.78, 0.78, 0.8), a), Color(Color8(44, 44, 52), a))
				TUI.ptext(self, c, Vector2(c_pct + ox, cy), "%d%%" % int(round(sv * gr)), nk + (0.5 if first else 0.0), Color(CU.WHITE if first else CU.GREY, a), 1, 2)
			var st: Dictionary = stat.get(id, {})
			for ci in cols.size():
				var v := int(st.get(cols[ci][0], 0))
				TUI.ptext(self, c, Vector2(c_col + (ci + 1) * col_w - 6 + ox, cy), str(int(round(v * gr))) if v > 0 else "-", nk, Color((CU.WHITE if first else CU.GREY) if v > 0 else CU.GREY2, a), 1, 2)
			var ta := clampf((t - 1.3) / 0.15, 0.0, 1.0) * a
			for td in P.titles.get(id, []):
				tx += _title_chip(c, tx, cy, td, ph, ta, true, fs_chip) + 6
		y += h + gap


## E2「战报纵列」：前三名竖向大卡并排如领奖台（第一名居中最高、立绘裁切），4 名以后收成下面一条紧凑行；数字一律等宽像素字
func _rank_e2(c: Dictionary, R: Rect2, I: Dictionary, ph: bool) -> void:
	var P := _rank_prep(I)
	var ids: Array = P.ids
	var n := ids.size()
	var share: Dictionary = P.share
	var stat: Dictionary = P.stat
	var cols: Array = P.cols
	var rest: Array = ids.slice(3)
	var strip_h := 0.0 if rest.is_empty() else (44.0 if ph else 40.0)
	var pod_b := R.end.y - (strip_h + 8.0 if strip_h > 0.0 else 0.0)
	var H := pod_b - R.position.y
	var cw := [380.0, 330.0, 330.0] if ph else [330.0, 280.0, 280.0]   # 手机字大，侧卡放宽到小列一行放得下
	var ch := [H, H * 0.84, H * 0.72]
	var gapx := 18.0
	var cx := R.get_center().x
	var cxs := [cx, cx - (cw[0] + cw[1]) * 0.5 - gapx, cx + (cw[0] + cw[2]) * 0.5 + gapx]   # 第一名居中，二左三右
	var fs_lab := 16 if ph else 13
	var nk := 2.5 if ph else 1.5
	# 头像半径：卡内名字以上的可用高度（卡高 − 顶边 10 − 底部小列 / 条 / 名字），二三名按矮的第三名卡统一
	var cons_lo := 12.0 + (22.0 if ph else 18.0) + 8.0 + 9.0 + 8.0 + (22.0 if ph else 18.0) + 6.0
	var cons_hi := 12.0 + (22.0 if ph else 18.0) + 8.0 + 12.0 + 8.0 + (26.0 if ph else 22.0) + 6.0
	var r2 := clampf((ch[mini(2, n - 1)] - 10.0 - cons_lo) * 0.5 - 4.0, 14.0, 44.0 if ph else 40.0)
	var r1 := clampf((H - 10.0 - cons_hi) * 0.5 - 4.0, r2, r2 + 14.0)
	for r in mini(3, n):
		var id: String = ids[r]
		var first := r == 0
		var ea: Array = _rank_e(r, n)
		var e: float = ea[0]
		var gr: float = ea[1]
		if e <= 0.0:
			continue
		var hh: float = ch[r] * (1.0 - pow(1.0 - e, 3.0))   # 台子从下往上升起
		var rr := Rect2(cxs[r] - cw[r] * 0.5, pod_b - hh, cw[r], hh)
		draw_rect(rr, Color(th.accent, 0.12) if first else Color8(26, 26, 31))
		draw_rect(Rect2(rr.position, Vector2(rr.size.x, 4 if first else 3)), th.accent if first else CU.PANEL3)
		if e < 1.0:
			continue
		var x0 := rr.position.x + 14
		var x1 := rr.end.x - 14
		var y := rr.position.y + 10
		# 名次
		var rk := (5.0 if first else 4.0) * (1.0 if ph else 0.9)
		var rh_t: float = TUI.cell(c, rk) / c.k * 7.0
		TUI.ptext(self, c, Vector2(x0, y + rh_t * 0.5), "%02d" % (r + 1), rk, th.accent if first else CU.GREY, 1, 0)
		var tx := x1
		var ta := clampf((t - 1.3) / 0.15, 0.0, 1.0)
		for td in P.titles.get(id, []):
			var s: String = TITLE_SHORT.get(td[1], td[1]) if ph else str(td[1])
			var bw := CU.txt_w(font, s, 18 if ph else 13) + 14
			tx -= bw
			_title_chip(c, tx, y + rh_t * 0.5, td, ph, ta)
			tx -= 6
		# 底部自下而上：小列一行 → 分段条 → 名字 + 百分比
		var by := rr.end.y - 12
		var st: Dictionary = stat.get(id, {})
		var sx := x0
		var line_h := 22.0 if ph else 18.0
		for ci in cols.size():
			var v := int(st.get(cols[ci][0], 0))
			CU.txt(self, font, Vector2(sx, by - line_h * 0.5), cols[ci][2], fs_lab, CU.GREY2)
			sx += CU.txt_w(font, cols[ci][2], fs_lab) + 6
			sx += TUI.ptext(self, c, Vector2(sx, by - line_h * 0.5), str(int(round(v * gr))) if v > 0 else "-", nk, CU.WHITE if v > 0 else CU.GREY2, 1, 0) + 16
		by -= line_h + 8
		var bh := 12.0 if first else 9.0
		var sv := int(share.get(id, -1))
		if sv >= 0:
			_seg_bar(Rect2(x0, by - bh, x1 - x0, bh), 16, sv / float(P.base) * gr, th.accent if first else Color(0.78, 0.78, 0.8), Color8(44, 44, 52))
		by -= bh + 8
		var nm := _op_name(id)
		var nfs := (26 if first else 22) if ph else (22 if first else 18)
		CU.txt(self, font, Vector2(x0, by - nfs * 0.5), nm, nfs, CU.WHITE)
		if id == str(I.cid):
			var tg := Rect2(x0 + CU.txt_w(font, nm, nfs) + 8, by - nfs * 0.5 - (13 if ph else 10), 46 if ph else 38, 26 if ph else 20)
			CU.panel(self, c, tg, 0, CU.RED)
			CU.txt(self, font, tg.get_center(), "队长", 17 if ph else 13, CU.WHITE, 1)
		if sv >= 0:
			TUI.ptext(self, c, Vector2(x1, by - nfs * 0.5), "%d%%" % int(round(sv * gr)), (3.5 if first else 3.0) * (1.0 if ph else 0.8), CU.WHITE if first else CU.GREY, 1, 2)
		by -= nfs + 6
		# 头像：高清圆徽记（同 HUD），居中放在卡顶到名字之间；二三名同大、第一名稍大
		var ar: float = r1 if first else r2
		_badge(Vector2(rr.get_center().x, (y + by) * 0.5), ar, id, 1.0, first)
	# 4 名以后：一条紧凑行
	if not rest.is_empty():
		var sy := R.end.y - strip_h
		var w := R.size.x / rest.size()
		for j in rest.size():
			var id: String = rest[j]
			var i := j + 3
			var ea: Array = _rank_e(i, n)
			var e: float = ea[0]
			if e <= 0.0:
				continue
			var gr: float = ea[1]
			var rx := R.position.x + j * w
			var cy := sy + strip_h * 0.5
			if j % 2 == 0:
				draw_rect(Rect2(rx, sy, w - 4, strip_h), Color(Color8(24, 24, 29), e))
			TUI.ptext(self, c, Vector2(rx + 10, cy), "%02d" % (i + 1), nk, Color(CU.GREY, e), 1, 0)
			var sr := strip_h * 0.5 - 5.0
			_badge(Vector2(rx + (58.0 if ph else 48.0) + sr, cy), sr, id, e, false)
			var nm := _op_name(id)
			CU.txt(self, font, Vector2(rx + (100.0 if ph else 86.0), cy), nm, 20 if ph else 15, Color(CU.WHITE, e))
			var sv := int(share.get(id, -1))
			var px := rx + w - 14
			if sv >= 0:
				px -= TUI.ptext(self, c, Vector2(px, cy), "%d%%" % int(round(sv * gr)), nk, Color(CU.GREY, e), 1, 2) + 10
			var tl: Array = P.titles.get(id, [])
			var ta := clampf((t - 1.3) / 0.15, 0.0, 1.0) * e
			for td in tl:   # 称号：紧凑行里一律两字短标，靠右排在百分比前
				var s2: String = TITLE_SHORT.get(td[1], td[1])
				var bw := CU.txt_w(font, s2, 18 if ph else 13) + 14
				px -= bw
				_title_chip(c, px, cy, [td[0], s2, td[2]], true if ph else false, ta)
				px -= 6
			if id == str(I.cid):
				var tg := Rect2(rx + (100.0 if ph else 86.0) + CU.txt_w(font, nm, 20 if ph else 15) + 6, cy - (12 if ph else 9), 42 if ph else 34, 24 if ph else 18)
				CU.panel(self, c, tg, 0, Color(CU.RED, e))
				CU.txt(self, font, tg.get_center(), "队长", 16 if ph else 12, Color(CU.WHITE, e), 1)

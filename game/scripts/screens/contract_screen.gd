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
const Loc = preload("res://scripts/core/loc.gd")   # 本地化（docs/276 §15）：CU.txt / txt_w 收中文原文、画时查表；拼好或折好的译文用 CU.line / line_w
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
	for a in Cfg.dev_args():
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


## 本屏入场动效结束时刻（在这之前有点击 / 按键就直接跳到定格）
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
	if mode == "res" and Cfg.touch_device():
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
			t = _anim_end()   # 主页 / 条目板：跳到定格，这一下照样点到按钮（命中区一直是定格位置）；结算页只跳，免得还没看就点走
			if mode == "res":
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
	if t < _anim_end():   # 入场动效可跳过（docs/62 §2.5）：返回键照常生效；确认 / 清空只跳，免得连按误触
		t = _anim_end()
		if mode == "res" or Pad.kc(e) != KEY_ESCAPE:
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
		CU.txt(self, font, r.get_center(), s, sz, CU.GREY2, 1, r.size.x - 16.0)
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


## 返回的行画的时候用 CU.line（外文已经是译文）。外文先整句查表再折：英 / 韩按词断行、日文按禁则（UI.soft），中文照旧逐字
func _wrap(s: String, w: float, sz: int) -> Array:
	if Loc.on():
		return Array(UI._wrap_lines(font, Loc.s(s), sz, w))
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


## 条目短名（条目板的行、结算的窄列）：外文先查 contract.<条目 id>.short（官方名去前缀 / 短写），没有就按原文查。返回译文，用 CU.line 画
func _short(e: Dictionary) -> String:
	return Loc.s(Loc.k("contract.%s.short" % e.id, str(e.short)))


## 六组的组名（条目板 / 雷达 / 结算共用）。「Boss」没有汉字、不会去查译表，外文用路径键（日 ボス、韩 보스）
func _groups() -> Array:
	if not Loc.on():
		return CD.GROUPS
	return CD.GROUPS.map(func(g): return Loc.k("contract.boss", g) if g == "Boss" else g)


## 拼起来的一行里的分隔点：日文用全角中点，和译表里的写法一致
func _dot() -> String:
	return "・" if Loc.ja() else " · "


## 条目板一行里的名字：中文恒是 15 号一行；外文缩到 13 号还放不下就折成两行 12 号（行高 34 够），折不成两行才缩字截断
func _row_name(pos: Vector2, s: String, w: float, col: Color) -> void:
	if Loc.on() and CU.line_w(font, s, 13) > w:
		var ls: Array = UI._wrap_lines(font, s, 12, w)
		if ls.size() == 2:
			for li in 2:
				CU.line(self, font, pos + Vector2(0, (li - 0.5) * 15.0), str(ls[li]), 12, col, 0, w)
			return
	CU.line(self, font, pos, s, 15, col, 0, w)


## 几段说明一起排进 max_h：外文行数多，从 sz 起逐号缩（最多 3 号，行距跟着收）直到放得下；中文恒用原字号原行距。返回 [字号, 行距, [每段的行]]
func _paras(texts: Array, w: float, sz: int, lh: float, gap: float, max_h: float) -> Array:
	var out := []
	for k in (4 if Loc.on() else 1):
		var z := sz - int(k)
		var l := lh - int(k) * 1.5
		var h := 0.0
		var ls := []
		for x in texts:
			var a := _wrap(str(x), w, z)
			ls.append(a)
			h += l * a.size() + gap
		out = [z, l, ls]
		if h <= max_h:
			break
	return out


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
	var perm := Loc.k("contract.permanent", "常驻")   # 译表里「常驻」是效果一直在（日 常時），常驻合约另用一个键
	if Loc.on():
		sr.size.x = maxf(sr.size.x, CU.txt_w(font, perm, 14) + 18.0)
	CU.panel(self, c, sr, 1, CU.WHITE)
	CU.txt(self, font, sr.get_center(), perm, 14, Color8(16, 16, 20), 1)   # 不做赛季轮换（12-08 用户），原「第一季」
	CU.txt(self, font, Vector2(sr.end.x + 10, sr.get_center().y), "%s全程" % th.name, 15, CU.GREY, 0, ex + 140 - sr.end.x - 10)
	CU.bar_h(self, c, ex - 140, ex + 140, 494, 1, CU.PANEL3)
	if open:
		CU.txt(self, font, Vector2(ex - 140, 516), "底板固定常规 · 条目 %d 条" % CD.entries(theme_id).size(), 14, CU.GREY2, 0, 280.0)
		CU.txt(self, font, Vector2(ex - 140, 538), "不带局外成长", 14, CU.GREY2, 0, 280.0)
	else:
		CU.txt(self, font, Vector2(ex - 140, 516), "通关常规难度一次后开放", 14, CU.RED_HI, 0, 280.0)
	# 左半 · 成绩
	var x := 398.0
	var cw := 296.0
	CU.bar_v(self, c, x, 114, 136, 3, CU.RED)
	CU.txt(self, font, Vector2(x + 14, 125), "最高合约等级", 18, CU.WHITE, 0, cw - 14.0 - (0.0 if Loc.en() else 56.0))
	if not Loc.en():   # 英文标题本身就写了 Highest，不再重复小英文
		TUI.ptext(self, c, Vector2(x + cw, 126), "BEST", 1.5, Color(CU.WHITE, 0.5), 1, 2)
	CU.bar_h(self, c, x, x + cw, 150, 1, CU.PANEL3)
	var ny := 220.0
	var shown := int(round(best * _oc(_q(0.3, 0.45))))   # 最高等级数字从 0 滚到终值
	if best > 0:
		var ix := _big_lv(c, x, ny, str(best), 12.0, CU.WHITE, str(shown)) + 18
		if Loc.on():
			_hub_best_l10n(c, ix, ny, hb)
		else:
			CU.txt(self, font, Vector2(ix, ny - 34), "队长", 13, CU.GREY2)
			CU.txt(self, font, Vector2(ix, ny - 12), _op_name(str(hb[1])) if str(hb[1]) != "" else "—", 20, CU.WHITE)
			CU.txt(self, font, Vector2(ix, ny + 16), "通关日期", 13, CU.GREY2)
			TUI.ptext(self, c, Vector2(ix, ny + 36), str(hb[2]), 1.5, CU.GREY, 1, 0)
			if float(hb[3]) >= 0.0:   # 同级比通关总用时（§14.2）
				CU.txt(self, font, Vector2(ix + 92, ny - 34), "总用时", 13, CU.GREY2)   # 和队长同一行（日期一行放不下）
				CU.txt(self, font, Vector2(ix + 92, ny - 12), _mmss(float(hb[3])), 20, CU.WHITE)
	else:
		CU.txt(self, font, Vector2(x, ny - 14), "未挑战", 44, CU.WHITE, 0, cw)
		CU.txt(self, font, Vector2(x + 2, ny + 34), "本主题还没有合约纪录", 15, CU.GREY2, 0, cw)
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
	CU.txt(self, font, Vector2(gr.position.x + 44, gr.position.y + 22), g1, 15, CU.WHITE, 0, gr.size.x - 54.0)
	CU.txt(self, font, Vector2(gr.position.x + 44, gr.position.y + 44), g2, 13, CU.GREY, 0, gr.size.x - 54.0)
	_btn(c, Rect2(x, 494, cw, 50), "进入合约" if open else "未开放", "ENTER" if open else "", true, 24, "main", open)
	_hub_board(c, Rect2(812, 80, 444, 560), best, str(hb[1]), float(hb[3]))
	_bottom(c, vs, "", "")


## 主页「最高合约等级」右侧的队长 / 日期 / 用时（外文）：干员名和标签都比中文长，从上到下单列排
func _hub_best_l10n(c: Dictionary, ix: float, ny: float, hb: Array) -> void:
	var w := HUB_SPLIT - 34.0 - ix   # 斜底右缘在这个高度约 750
	var nm := Loc.s(_op_name(str(hb[1]))) if str(hb[1]) != "" else "—"
	CU.txt(self, font, Vector2(ix, ny - 46), "队长", 13, CU.GREY2)
	var ls := []
	var nfz := 16
	while CU.line_w(font, nm, 16) > w and ls.size() != 2 and nfz > 12:   # Skadi the Corrupting Heart 这样的长名排两行
		nfz -= 1
		ls = UI._wrap_lines(font, nm, nfz, w)
	if ls.size() == 2:
		for li in 2:
			CU.line(self, font, Vector2(ix, ny - 28 + li * 18.0), str(ls[li]), nfz, CU.WHITE, 0, w)
	else:
		CU.line(self, font, Vector2(ix, ny - 24), nm, 20, CU.WHITE, 0, w, 12)
	CU.txt(self, font, Vector2(ix, ny + 11), "通关日期", 13, CU.GREY2)
	TUI.ptext(self, c, Vector2(ix, ny + 28), str(hb[2]), 1.5, CU.GREY, 1, 0)
	if float(hb[3]) >= 0.0:
		CU.txt(self, font, Vector2(ix, ny + 50), "总用时", 13, CU.GREY2)
		CU.line(self, font, Vector2(ix + CU.txt_w(font, "总用时", 13) + 10.0, ny + 50), _mmss(float(hb[3])), 16, CU.WHITE)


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
	if not Loc.en():
		TUI.ptext(self, c, Vector2(lr.position.x + (20 + CU.txt_w(font, "排行", 24) + 12 if Loc.on() else 78.0), lr.position.y + 32), "RANKING", 1.5, CU.GREY2, 1, 0)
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
	CU.line(self, font, Vector2(av2.end.x + 12, me.get_center().y - 10), Loc.s("我的最高") + ((_dot() + Loc.s("总用时") + " " + _mmss(best_t)) if best > 0 and best_t >= 0.0 else ""), 17, CU.WHITE, 0, 270.0)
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
	if not Loc.en():   # 英文标题就是 My Records，不再重复小英文
		TUI.ptext(self, c, Vector2(lr.position.x + 20 + CU.txt_w(font, "我的纪录", 24) + 12, lr.position.y + 32), "RECORDS", 1.5, CU.GREY2, 1, 0)
	CU.bar_h(self, c, lr.position.x + 14, lr.end.x - 14, lr.position.y + 56, 2, CU.PANEL3)
	CU.txt(self, font, Vector2(lr.get_center().x, lr.end.y - 26), "全服排行在 B站版", 13, CU.GREY2, 1, lr.size.x - 40.0)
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
		var nw := rr.end.x - 14 - TUI.ptext_w(c, str(int(r.lv)), [5.0, 3.0, 2.0][tier], 1) - 14 - tx   # 外文干员名长：缩到不压右侧等级
		if tier == 2:
			CU.txt(self, font, Vector2(tx, rr.get_center().y), nm, 14, CU.GREY, 0, rr.end.x - 72 - TUI.ptext_w(c, ts, 1.5, 1) - 10 - tx)
			TUI.ptext(self, c, Vector2(rr.end.x - 72, rr.get_center().y), ts, 1.5, CU.GREY2, 1, 2)
		else:
			CU.txt(self, font, Vector2(tx, rr.get_center().y - (12 if tier == 0 else 8)), nm, 20 if tier == 0 else 16, CU.WHITE, 0, nw, 12)
			var sub := Loc.s("总用时") + " " + ts + ((_dot() + str(r.date)) if str(r.date) != "" else "")
			CU.line(self, font, Vector2(tx, rr.get_center().y + (14 if tier == 0 else 11)), sub, 13 if tier == 0 else 12, CU.GREY2, 0, nw)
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
	CU.txt(self, font, Vector2(br.position.x + 12, br.get_center().y), "本主题最佳", 14, CU.GREY, 0, br.size.x - 32.0 - TUI.ptext_w(c, str(best), 2.5, 1))
	TUI.ptext(self, c, Vector2(br.end.x - 12, br.get_center().y), str(best) if best > 0 else "-", 2.5, CU.WHITE, 1, 2)
	var all := CD.entries(theme_id)
	var gn := _groups()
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
				CU.txt(self, font, Vector2(x + 16, y + 14), gn[gi], 16, CU.WHITE)
				CU.bar_h(self, c, x + 22 + CU.txt_w(font, gn[gi], 16), x + cw, y + 13, 1, CU.PANEL3)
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
	if Loc.on() and CU.txt_w(font, "危机等级", 16) > 72.0:   # 英文 Contingency Level 排成两行，后面的数字和三角条不挪
		var cl := _wrap("危机等级", 80.0, 12)
		for li in cl.size():
			CU.line(self, font, Vector2(322, vs.y - 38 + (li - (cl.size() - 1) * 0.5) * 16.0), cl[li], 12, CU.GREY)
	else:
		CU.txt(self, font, Vector2(330, vs.y - 38), "危机等级", 16, CU.GREY)
	_odometer(c, Vector2(408, vs.y - 38), _tot, 5.0, 26.0)
	var bx := 408.0 + TUI.ptext_w(c, str(maxi(total, int(ceil(_tot)))), 5.0) + 22.0
	CU.tri_bar(self, c, Vector2(bx, vs.y - 54), 30, mini(int(round(_tot)), 30), 7, 1.0)
	_scale_ticks(c, Vector2(bx, vs.y - 54), 7, 1.0)
	if total > Contract.SOFT_FROM:   # 12-17 叠加收敛（core/contract.gd _soften）：写明规则，不是难度警告
		CU.txt(self, font, Vector2(bx + 320, vs.y - 46), "超过 %d 级后" % Contract.SOFT_FROM, 13, CU.GREY, 0, vs.x - 268 - bx - 330)
		CU.txt(self, font, Vector2(bx + 320, vs.y - 27), "数值类效果按比例减弱", 13, CU.GREY, 0, vs.x - 268 - bx - 330)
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
	_row_name(Vector2(ib.end.x + 8, r.get_center().y), _short(e), _tier_rect(r, 1).position.x - ib.end.x - 12, CU.WHITE if cur > 0 else CU.GREY)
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
	var st := {"ok": "", "human": "等级待真人数据", "code": "等级暂定"}
	var ss := str(st.get(str(e.cal), ""))
	CU.txt(self, font, Vector2(r.position.x + 16, r.position.y + 26), str(e.name), 18, CU.WHITE, 0, r.size.x - 32)
	var sh := 0.0
	if Loc.on() and ss != "":   # 外文名字和状态字都长，挤一行名字会被截断：状态字挪到框底
		sh = 22.0
		CU.txt(self, font, Vector2(r.position.x + 16, r.end.y - 20), ss, 12, CU.GREY2, 0, r.size.x - 32)
	else:
		CU.txt(self, font, Vector2(r.end.x - 16, r.position.y + 26), ss, 13, CU.GREY2, 2)
	CU.bar_h(self, c, r.position.x + 16, r.end.x - 16, r.position.y + 44, 1, CU.PANEL3)
	var y := r.position.y + 66
	var fx := []
	for k in e.lv.size():
		fx.append("带 %s 级通关后解锁" % ["Ⅰ", "Ⅱ", "Ⅲ"][k - 1] if _locked(e, k + 1) else str(e.fx[k]))
	var pf := _paras(fx, r.size.x - 92, 14, 20.0, 10.0, r.end.y - y - 4.0 - sh)
	for k in e.lv.size():
		var lit: bool = int(pick.get(e.id, 0)) == k + 1
		CU.tier_glyph(self, c, Vector2(r.position.x + 16, y - 5), k + 1, CU.RED_HI if lit else CU.GREY2, 1.0)
		TUI.ptext(self, c, Vector2(r.position.x + 62, y), str(e.lv[k]), 1.5, CU.WHITE if lit else CU.GREY, 1, 2)
		var lines: Array = pf[2][k]
		for li in lines.size():
			CU.line(self, font, Vector2(r.position.x + 74, y + li * float(pf[1])), lines[li], pf[0], (CU.RED_HI if _flash.has(e.id) and _locked(e, k + 1) else CU.WHITE) if lit or _locked(e, k + 1) else CU.GREY)
		y += float(pf[1]) * lines.size() + 10


## 右栏：已选效果（▲ 分数 + 效果文字）+ 分组小计
func _selected_panel(c: Dictionary, r: Rect2, total: int) -> void:
	CU.panel(self, c, r, 5, Color8(14, 14, 16), CU.PANEL3, 2)
	CU.panel(self, c, Rect2(r.position.x + 2 * CU.P(c), r.position.y + 2 * CU.P(c), r.size.x - 4 * CU.P(c), 44), 0, CU.RED_DK, Color(0, 0, 0, 0), 0, false, false)
	CU.txt(self, font, Vector2(r.position.x + 18, r.position.y + 26), "已选合约", 18, CU.WHITE)
	CU.line(self, font, Vector2(r.end.x - 18, r.position.y + 26), Loc.k("contract.count", "%d 条") % pick.size(), 15, CU.WHITE, 2)   # 通用的「%d 条」日文是「個」，合约统一用「件」
	var y := r.position.y + 70
	var gy := r.end.y - 250   # 雷达区（12-06 常见样式放大到占满面板宽）
	if pick.is_empty():
		CU.txt(self, font, Vector2(r.get_center().x, y + 20), "不选任何条目也能出发（算一局常规）", 14, CU.GREY2, 1, r.size.x - 32.0)
	# 放不下时先收紧行距（12 → 4），仍放不下就在末尾写「另 N 条」（左侧条目卡仍可看全）
	var gap := 12
	var need := 0
	var fz := 15
	var lh := 21
	for e in CD.entries(theme_id):
		var t0 := int(pick.get(e.id, 0))
		if t0 > 0:
			need += 21 * _wrap(str(e.fx[t0 - 1]), r.size.x - 96, 15).size() + 12
	var lim := gy - 20   # 条目最低排到这里
	var tgh := 24.0      # 分数牌高
	var adv := 0.0       # 一条至少占的高（外文用）
	if y + need > lim:
		gap = 4
		if Loc.on():   # 外文一条常要两三行：行距收紧后还放不下就缩字号（15 → 12），分数牌跟着矮一点；仍放不下时给末尾「另 N 条」留一行
			tgh = 20.0
			adv = 22.0
			while true:
				var h2 := 0.0
				for e in CD.entries(theme_id):
					var t1 := int(pick.get(e.id, 0))
					if t1 > 0:
						h2 += maxf(lh * _wrap(str(e.fx[t1 - 1]), r.size.x - 96, fz).size() + gap, adv)
				if y + h2 <= lim:
					break
				if fz <= 12:
					lim -= 18
					break
				fz -= 1
				lh = fz + 5
	var shown := 0
	for e in CD.entries(theme_id):
		var tier := int(pick.get(e.id, 0))
		if tier <= 0:
			continue
		var lines := _wrap(str(e.fx[tier - 1]), r.size.x - 96, fz)
		if y + lh * lines.size() > lim:
			CU.txt(self, font, Vector2(r.position.x + 74, y), "另 %d 条（见左侧条目）" % (pick.size() - shown), 14, CU.GREY)
			break
		shown += 1
		var lv: int = e.lv[tier - 1]
		var tag := Rect2(r.position.x + 14, y - tgh * 0.5, 48, tgh)
		CU.panel(self, c, tag, 1, CU.WHITE)
		CU.ptri(self, c, Vector2(tag.position.x + 6, tag.get_center().y - 2 * CU.P(c)), 5, true, CU.RED)
		TUI.ptext(self, c, Vector2(tag.end.x - 6, tag.get_center().y), str(lv), 1.5, Color8(20, 20, 24), 1, 2)
		for li in lines.size():
			CU.line(self, font, Vector2(r.position.x + 74, y + li * lh), lines[li], fz, CU.WHITE)
		y += maxf(lh * lines.size() + gap, adv)
	# 分组得分：六维雷达（每轴按本组满选分归一）
	CU.bar_h(self, c, r.position.x + 14, r.end.x - 14, gy - 14, 2, CU.PANEL3)
	var gmx: Array = CD.group_max(theme_id)
	var gh := r.end.y - gy - 6.0
	var gn := _groups()
	var rR := CU.radar_fit(font, Vector2(r.size.x * 0.5 - 14.0, gh * 0.5), gn, gmx, 13)
	CU.radar(self, c, font, Vector2(r.get_center().x, gy + gh * 0.5), rR, CD.group_sums(theme_id, pick), gmx, gn, clampf(t / 0.5, 0.0, 1.0), 1.0, 13)


# ---------------------------------------------------------------- ③ 合约结算（一页）
# 结算只留 E1「方舟终端一条条排行」（用户 12-05 定，§12.26–12.29；12-15 用户定删掉 A / B / C / D / DM / E2 候选样式）：
# 电脑 _draw_res_e1、手机 _phone_e1（+ 已处理合约详情层 _detail_e1）。伤害占比（Contract.finish 从作战记录 telemetry.op_out 取，没有就不画）、新纪录红戳、签名日期。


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


## 失败说明：只记胜局（§14.2）
func _fail_note(_I: Dictionary) -> String:
	return Loc.s("不计入纪录")


## 纪录对照：「此前最高 31 · 10:48」（旧纪录没有用时只写等级）；新纪录且此前没有纪录时写「本主题首个纪录」
func _prev_note(I: Dictionary, was: bool) -> String:
	if I.prev <= 0:
		return Loc.s("本主题首个纪录") if was else ""
	var s := Loc.s(("此前最高 %d" if was else "本主题最高 %d") % I.prev)
	if float(I.get("prev_t", -1.0)) >= 0.0:
		s += _dot() + _mmss(float(I.prev_t))
	return s


func _draw_res(c: Dictionary, vs: Vector2) -> void:
	var I := _res_info()
	if Cfg.touch_device():
		_phone_e1(c, vs, I)
		_bottom(c, vs, "再次作战", "ENTER")
		if _res_detail:
			_detail_e1(c, vs, I)
		return
	_draw_res_e1(c, vs, I)
	_bottom(c, vs, "再次作战", "ENTER")


# ---- E1 视觉整理（12-05 用户确认 6 条）：顶部合成一条（结果 + 危机等级 + 新纪录）+ 一行总结；雷达 + 按类别分组的已处理合约合成一块；
# 红色只留「新纪录」与「再次作战」；数字只用大号展示字（等级）和表格点阵字；视觉重点只留等级与第一名一行

## 顶部一条：结果字 · 危机等级大数字 · 新纪录 · 纪录说明；右侧签名日期；下面一行总结。返回下沿 y
func _head_e1(c: Dictionary, vs: Vector2, I: Dictionary, ph: bool) -> float:
	var won: bool = I.won
	var ha := clampf(t / 0.35, 0.0, 1.0)
	var x := 40.0
	var cy := 40.0 if ph else 62.0
	var ttl := _res_title(I)
	var tfs := 24 if ph and Loc.on() else 30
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
		if Loc.on():
			st.size.x = maxf(st.size.x, CU.txt_w(font, "新纪录", 20 if ph else 18) + 22.0)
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
		CU.line(self, font, Vector2(x, cy), note, lfs, Color(CU.GREY2, sa if won else la), 0, vs.x - 40.0 - x - (0.0 if ph else 190.0))
	if ph:   # 手机：总结并进标题行（12-07：用时 / 剩余生命 / 队长）
		var segs2 := [["总用时", _mmss(float(res.get("t", 0.0)))]]
		if won:
			segs2.append(["剩余生命", "%d%%" % int(round(float(res.get("hp", 0.0)) * 100.0))])
		segs2.append(["队长", Loc.s(_op_name(I.cid))])
		if Loc.on():   # 外文一行放不下：总结另起一行（排行行高会自动让出这 24）
			cy += 34.0
			lfs = 17
		var rx := vs.x - 40.0
		for si in range(segs2.size() - 1, -1, -1):
			var sg: Array = segs2[si]
			rx -= CU.line_w(font, str(sg[1]), lfs)
			CU.line(self, font, Vector2(rx, cy), str(sg[1]), lfs, Color(Color8(206, 206, 212), ha))
			rx -= CU.txt_w(font, str(sg[0]), lfs) + 8.0
			CU.txt(self, font, Vector2(rx, cy), str(sg[0]), lfs, Color(CU.GREY2, ha))
			if si > 0:
				rx -= 28.0
				CU.txt(self, font, Vector2(rx + 14.0, cy), "·", lfs, Color(CU.GREY2, ha), 1)
		var by0 := cy + (24.0 if Loc.on() else 34.0)
		CU.bar_h(self, c, 36, vs.x - 36, by0, 1, CU.PANEL3)
		return by0
	if not ph:
		var dx := vs.x - 40.0
		dx -= TUI.ptext(self, c, Vector2(dx, cy), str(res.get("date", "")), 1.5, Color(CU.GREY2, ha), 1, 2) + 12.0
		CU.txt(self, font, Vector2(dx, cy), "博士", 15, Color(CU.GREY, ha), 2)
	# 一行总结：主题 / 用时 / 剩余生命 / 队长
	var sy := cy + (48.0 if ph else 46.0)
	var sfs := 20 if ph else 15
	var segs := [["", Loc.s(str(th.op)) + " #1"], ["总用时", _mmss(float(res.get("t", 0.0)))]]
	if won:
		segs.append(["剩余生命", "%d%%" % int(round(float(res.get("hp", 0.0)) * 100.0))])
	segs.append(["队长", Loc.s(_op_name(I.cid))])
	var sx := 40.0
	for si in segs.size():
		var sg: Array = segs[si]
		if si > 0:
			CU.txt(self, font, Vector2(sx + 12.0, sy), "·", sfs, Color(CU.GREY2, ha), 1)
			sx += 24.0
		if str(sg[0]) != "":
			CU.txt(self, font, Vector2(sx, sy), str(sg[0]), sfs, Color(CU.GREY2, ha))
			sx += CU.txt_w(font, str(sg[0]), sfs) + 6.0
		CU.line(self, font, Vector2(sx, sy), str(sg[1]), sfs, Color(Color8(206, 206, 212), ha))
		sx += CU.line_w(font, str(sg[1]), sfs)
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


## 平顶雷达能画多大：[R, 数值是否另起一行]。外文组名长，和数值排一行雷达只剩一点大时，数值放到组名下面
func _radar_fit(half: Vector2, gn: Array, maxs: Array, fz: int) -> Array:
	var r := CU.radar_fit(font, half, gn, maxs, fz, true)
	return [CU.radar_fit(font, half, gn, maxs, fz, true, true), true] if Loc.on() and r < 40.0 else [r, false]


## 每组选了几条
func _group_counts() -> Array:
	var cnt := [0, 0, 0, 0, 0, 0]
	for e in CD.entries(theme_id):
		if int(pick.get(e.id, 0)) > 0:
			cnt[int(e.group)] += 1
	return cnt


func _groups_e1(c: Dictionary, R: Rect2, won: bool, ph := false) -> void:
	var p := CU.P(c)
	var grow := 1.0 if ph else clampf((t - 0.5) / 0.5, 0.0, 1.0)
	var sums: Array = CD.group_sums(theme_id, pick)
	var maxs: Array = CD.group_max(theme_id)
	var rad_w := 330.0 if ph else 290.0
	var gn := _groups()
	var rr := _radar_fit(Vector2(rad_w * 0.5 - 8.0, R.size.y * 0.5 - 2.0), gn, maxs, 23 if ph else 13)
	CU.radar(self, c, font, Vector2(R.position.x + rad_w * 0.5 - (5.0 if ph else 15.0), R.get_center().y), rr[0], sums, maxs, gn, grow, 1.0, 23 if ph else 13, true, rr[1])
	# 电脑：六列一排；手机：3 × 2 格，字号按手机正文下限
	var ncol := 3 if ph else CD.GROUPS.size()
	var gx0 := R.position.x + rad_w
	var cw := (R.end.x - gx0) / ncol
	var ch := R.size.y / (2.0 if ph else 1.0)
	var fs_h := 23 if ph else 15
	var fs_e := 23 if ph else 14
	var pk := 3.0 if ph else 1.5
	var cnt := _group_counts()
	var row2 := ch   # 手机第二排的起点
	var step_ph := 36.0
	if ph:   # 两排按条数分高度，敌人组满 8 条时行距不至于压字；每组不超过 4 条时还是对半分、行距 36
		var m0 := maxi(1, int(cnt.slice(0, 3).max()))
		var m1 := maxi(1, int(cnt.slice(3).max()))
		step_ph = minf(36.0, (R.size.y - 140.0) / (m0 + m1 - 1))
		row2 = clampf(ch, 70.0 + (m0 - 0.5) * step_ph, R.size.y - 70.0 - (m1 - 0.5) * step_ph)
		fs_e = mini(fs_e, int(step_ph * 0.85))
	for gi in CD.GROUPS.size():
		var x := gx0 + (gi % ncol) * cw
		var y := R.position.y + (12.0 if not ph else 18.0) + (row2 if gi >= ncol else 0.0)
		var ga := 1.0 if ph else clampf((t - 0.55 - gi * 0.04) / 0.2, 0.0, 1.0)
		CU.txt(self, font, Vector2(x, y), str(gn[gi]), fs_h, Color(CU.GREY, ga))
		var vx := x + CU.txt_w(font, str(gn[gi]), fs_h) + 10.0
		vx += TUI.ptext(self, c, Vector2(vx, y), str(int(sums[gi])), pk, Color(CU.WHITE if int(sums[gi]) > 0 else CU.GREY2, ga), 1, 0)
		TUI.ptext(self, c, Vector2(vx + 2.0, y), "/%d" % int(maxs[gi]), pk, Color(CU.GREY2, ga), 1, 0)
		CU.bar_h(self, c, x, x + cw - (24.0 if ph else 16.0), y + (20.0 if ph else 14.0), 1, CU.PANEL3)
		var ey := y + (46.0 if ph else 36.0)
		var n_g := int(cnt[gi])
		var step := step_ph
		if not ph:   # 电脑版：一组超过 4 条时收紧（这一块的高度见 _draw_res_e1）。12 号只给外文长名，中文不低于 13（docs/37）
			step = 24.0 if n_g <= 4 else 17.0
			fs_e = 14 if n_g <= 4 else (12 if Loc.on() else 13)
		var any := false
		for e in CD.entries(theme_id):
			if int(e.group) != gi:
				continue
			var tier := int(pick.get(e.id, 0))
			if tier <= 0:
				continue
			any = true
			CU.icon(self, c, str(e.icon), Vector2(x + (10 if ph else 7), ey), 1.0 if ph else 2.0 / 3.0, Color(CU.GREY, ga))
			var ex := x + (28 if ph else 20)
			var nc := Color(Color8(206, 206, 212) if won else CU.GREY, ga)
			if not Loc.on():   # 中文照原来的先后画：「Boss 强化」和右边的 III 贴着，上下层换了会差几个像素
				CU.txt(self, font, Vector2(ex, ey), str(e.short), fs_e, nc)
			var rx := x + cw - (28.0 if ph else 18.0)
			rx -= TUI.ptext(self, c, Vector2(rx, ey), str(int(e.lv[tier - 1])), pk, Color(CU.WHITE, ga), 1, 2) + 4.0
			var tk := 8.0 if ph else 5.0
			if ph or not Loc.on():   # 外文条目名长，电脑版一列只有约 150 宽：省掉这个小三角，位置让给名字
				CU.ptri(self, c, Vector2(rx - tk * p, ey - (4.0 if ph else 3.0) * p), int(tk), true, Color(CU.GREY, ga))
				rx -= (tk * 2.0 + 4.0) * p
			rx -= TUI.ptext(self, c, Vector2(rx, ey), ["", "I", "II", "III"][tier], 2.0 if ph else 1.0, Color(CU.GREY2, ga), 1, 2) + 6.0
			if Loc.on():
				CU.line(self, font, Vector2(ex, ey), _short(e), fs_e, nc, 0, rx - ex)
			ey += step
		if not any:
			CU.txt(self, font, Vector2(x, ey), "—", fs_e, Color(CU.GREY2, ga))


func _draw_res_e1(c: Dictionary, vs: Vector2, I: Dictionary) -> void:
	var y := _head_e1(c, vs, I, false)
	var gh := maxf(136.0, 44.0 + 17.0 * int(_group_counts().max()))   # 一组选了 6 条以上（敌人组满 8 条）时这一块加高，不压到下面的排行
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
	var gn := _groups()
	var rr := _radar_fit(Vector2(rad_w * 0.5 - 6.0, R.size.y * 0.5 - 2.0), gn, maxs, 17)
	var grow := clampf((t - 0.5) / 0.5, 0.0, 1.0)
	CU.radar(self, c, font, Vector2(R.position.x + rad_w * 0.5, R.get_center().y), rr[0], sums, maxs, gn, grow, 1.0, 17, true, rr[1])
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
	_btn(c, Rect2(R.end.x - 150, R.position.y + 12, 130, 44), Loc.k("contract.close", "关闭"), "", false, 23, "detail_close")   # 译表里「关闭」是开关的「关」（Off），关窗口用单独的键
	CU.bar_h(self, c, R.position.x + 16, R.end.x - 16, R.position.y + 68, 1, CU.PANEL3)
	_groups_e1(c, Rect2(R.position.x + 16, R.position.y + 80, R.size.x - 32, R.size.y - 92), I.won, true)
	_hits.append([Rect2(-position / k, get_viewport_rect().size / k), "@detail_close", 0])


# ---- 排行共用：入场定格时刻、称号

const RES_ANIM_END := 1.6   # 入场动效（含名次揭晓、条增长、称号）结束的时刻；之前按键 / 点击先跳到定格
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


# 手机上设计高度 PHONE_H 560（≈ 1.12 界面像素 / 设计像素），字号按 docs/37 手机下限：正文 ≥ 17、次要 ≥ 13、按钮 ≥ 18 界面像素，这里取正文 20+、次要 16+

const TITLE_SHORT := {"输出最高": "输出", "治疗最多": "治疗", "击倒 Boss": "Boss", "终结技击杀最多": "终结", "参与击杀最多": "击杀", "最高一击": "一击", "技能发动最多": "技能"}


# ---- E1 排行（12-04 用户「排行能不能做的有设计感一点」）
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


## 分段像素块条：n 段，亮段数 = 占比 / 基准 × n × 增长进度
func _seg_bar(r: Rect2, n: int, frac: float, on: Color, off: Color) -> void:
	var gap := 2.0
	var w := (r.size.x - gap * (n - 1)) / n
	var lit := int(round(clampf(frac, 0.0, 1.0) * n))
	for j in n:
		draw_rect(Rect2(r.position.x + j * (w + gap), r.position.y, w, r.size.y), on if j < lit else off)


func _title_s(td: Array, ph: bool) -> String:
	var s: String = TITLE_SHORT.get(td[1], td[1]) if ph else str(td[1])
	return Loc.k("contract.boss", s) if s == "Boss" else s


## 称号小牌（手机用两字短标）；返回宽
func _title_chip(c: Dictionary, x: float, cy: float, td: Array, ph: bool, a: float, outline := false, fs_ph := 18) -> float:
	var s := _title_s(td, ph)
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


## 排行里名字占的宽度（外文超过 mx 时按缩过的字号量，同 CU.txt 的 max_w）
func _nm_w(cid: String, sz: int, mx: float) -> float:
	var w := CU.txt_w(font, _op_name(cid), sz)
	if not Loc.on() or w <= mx:
		return w
	var f := UI._fit_line(font, Loc.s(_op_name(cid)), sz, mx, 10)
	return CU.line_w(font, f[0], f[1])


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
	var ld_w := CU.txt_w(font, "队长", fs_chip) + 14.0 if ph else (maxf(38.0, CU.txt_w(font, "队长", 13) + 14.0) if Loc.on() else 38.0)   # 队长签宽
	var nm_max := 230.0   # 外文干员名长：缩到这么宽，给条和右侧数字列留位置（中文不限）
	# 名字 + 队长签 + 称号的最右端：数据块紧跟其后（12-05 r2：电脑版名字到条之间不留大空白）
	var name_end := 0.0
	for i in n:
		var id: String = ids[i]
		var first := i == 0
		var h := rh * (k1 if first else 1.0)
		var ar := minf(av_r1 if first else av_r, h * 0.5 - 4.0)
		var nx := (c_av + (av_r1 if first else av_r) + ar + 12.0) if first else c_nm
		var ex := nx + _nm_w(id, fs_nm + (2 if first else 0), nm_max) + 10.0
		if id == str(I.cid):
			ex += ld_w + 8.0
		for td in P.titles.get(id, []):
			ex += CU.txt_w(font, _title_s(td, ph), fs_chip if ph else 13) + 14.0 + 6.0
		name_end = maxf(name_end, ex)
	var c_bar := maxf(c_nm + (150.0 if ph else 200.0), name_end + (24.0 if ph else 36.0))
	var x_r := x1 - (40.0 if ph else 56.0)
	# 占比紧跟条，右侧数字列在剩余宽度里匀开（终结技列删掉后宽度自然匀给其余列）
	var c_pct := c_bar + bar_w + (70.0 if ph else 76.0)
	if ph and Loc.on() and x_r - c_pct < 140.0:   # 外文长名 + 两枚称号把右侧两列挤窄（16:9 手机、平板）：占比条让出宽度，最短 120
		bar_w = maxf(120.0, bar_w - (140.0 - (x_r - c_pct)))
		c_pct = c_bar + bar_w + 70.0
	var col_w := (x_r - c_pct) / maxf(1.0, cols.size())
	var c_col := c_pct
	CU.txt(self, font, Vector2(x0 + sk, y + hh * 0.5), "本局贡献", fs_lab, CU.GREY2)
	CU.txt(self, font, Vector2(c_pct, y + hh * 0.5), "占比", fs_lab, CU.GREY2, 2)
	for ci in cols.size():
		var hd: String = cols[ci][2] if ph and Loc.on() else cols[ci][1]   # 列头：外文手机用短标（Kills / 撃破 / 처치）
		CU.txt(self, font, Vector2(c_col + (ci + 1) * col_w - 6, y + hh * 0.5), hd, fs_lab, CU.GREY2, 2, col_w - 12.0)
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
			CU.txt(self, font, Vector2(nx + ox, cy), nm, nfs, Color(CU.WHITE if first else dim, a), 0, nm_max)
			var tx := nx + _nm_w(id, nfs, nm_max) + 10.0 + ox
			if id == str(I.cid):
				var tw := ld_w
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


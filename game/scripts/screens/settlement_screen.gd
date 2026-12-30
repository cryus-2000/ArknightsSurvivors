extends RefCounted
const RunReload = preload("res://scripts/core/run_reload.gd")
## Read-only run-end presentation. No combat work, RNG or input registration in draw.
const RS = preload("res://scripts/run/run_stats.gd")
const HH = preload("res://scripts/screens/hh_style.gd")
const UI = preload("res://scripts/ui.gd")
const UM = preload("res://scripts/ui_motion.gd")
const Roster = preload("res://scripts/core/roster.gd")
const SettleBase = preload("res://scripts/screens/settle/settle_base.gd")
const D = preload("res://scripts/data.gd")
var g
var model: Dictionary = {}
var wall_s := 0.0   # 本局真实时长（秒，反馈码用）
var _fb_auto := false
var rows: Array = []
var elapsed := 0.0
var scale := 1.0
var origin := Vector2.ZERO
var cells := 0
var vouchers := 0
var exchanged := 0   # 本次结算页上用生机细胞兑换的凭证张数（11-08）
## 底栏按钮反馈（10-28 用户「结算画面最下面点击按钮没有交互反馈」）：悬停高亮 + 青边、按下缩小变亮、点击音（ui_ok，悬停换按钮 ui_move）、
## 键盘 / 手柄焦点框（↓ 进入底栏、← → 换按钮、↑ 离开底栏、Enter / Ⓐ 按下）、触屏按下态；动作在按下后 PRESS_T 秒执行，按下态看得见
const PRESS_T := 0.09
var hover := ""        # 鼠标悬停的按钮 id
var focus := -1        # 键盘 / 手柄焦点在底栏第几个按钮（-1 = 没进底栏）
var press_id := ""     # 正在播按下态的按钮
var press_t := 0.0
var _pending := ""     # 按下后待执行的动作
## 战绩分享卡（10-28 用户：与结算「作战报告」同一视觉语言、配色跟随队长；卡面 screens/share_card.gd，Toy 头像 / 二维码 / 保存 screens/share_toy.gd）
const ShareCard = preload("res://scripts/screens/share_card.gd")
const ShareToy = preload("res://scripts/screens/share_toy.gd")
var share
var share_toy
var share_open := false
var share_t := 0.0
var share_data := {}
var _share_auto := false   # 11-15 用户：结算入场演完自动弹出分享卡，每局一次
var _share_wait := 0.0
var _share_auto_open := false   # 这次是自动弹出的：开头一小段不吃确认键，免得连按 Enter 误存图
const SHARE_AUTO_DELAY := 0.6     # 入场演完先停一下，让玩家看到战绩
const SHARE_K := 0.78                       # 卡 600×800 → 468×624
const SHARE_POS := Vector2(406, 40)         # 卡在 1280×720 里的左上角
var _o := Vector2.ZERO   # 当前页面原点
var _fa := 1.0           # 当前绘制组透明度（_text 乘上）
## 结算样式（10-28 用户定方向 A「作战报告」，配色跟随本局队长）
var sty = null

func _init(host) -> void:
	g = host
	sty = load("res://scripts/screens/settle/settle_report.gd").new(self)

func active() -> bool:
	return not g.trial.active and g.demo_op == "" and g.state in [g.S.WIN, g.S.DEAD]

func tick(dt: float) -> void:
	if not active():
		return
	if model.is_empty():
		RunReload.mark_stage("settled")
		preload("res://scripts/core/frame_rec.gd").mark("settle")
		set_model(RS.model(RS.snapshot(g)))
		wall_s = float(Time.get_ticks_msec() - int(g.run_wall_ms)) / 1000.0   # 反馈码的局时：开局到结算出现的真实时间
		_fb_auto = "--fbopen" in Cfg.dev_args() or "--shareopen" in Cfg.dev_args()   # 截图：结算入场演完就打开反馈浮层
		cells = int(g.meta_result.get("cells", 0))
		vouchers = int(g.roster_new.get("hunt", 0))
		exchanged = 0
		_share_auto = (Cfg.dev_args().is_empty() or "--shareauto" in Cfg.dev_args()) and not bool(model.get("quit", false))   # 测试 / 截图不自动弹，免得改动金样；放弃探索的局不自动弹（11-17 协调人定，手动点分享照常）
		_share_wait = 0.0
	if _share_auto and done():
		if _pending != "" or share_open or g.run_stats.open or g.run_log.open or g.headhunt.open:
			_share_auto = false   # 玩家已经点了别的
		else:
			_share_wait += dt
			if _share_wait >= SHARE_AUTO_DELAY:
				_share_auto = false
				_open_share(false)
	if _fb_auto and done():
		_fb_auto = false
		_run("share" if "--shareopen" in Cfg.dev_args() else "feedback")   # --shareopen：截图分享卡（docs/313 专属边框，配 --supframe）
	var safe: Rect2 = Cfg.touch_safe_rect(g.get_viewport_rect().size / Cfg.ui_k)
	scale = minf(safe.size.x / 1280.0, safe.size.y / 720.0)
	origin = safe.position + (safe.size - Vector2(1280, 720) * scale) * 0.5
	if g.state == g.S.WIN or g.state_age >= g.hud_view.DEATH_T:
		var prev := elapsed
		elapsed = _end() if UM.rm() or UM.skip_all() or g.ui_skip else minf(_end(), elapsed + dt)
		if prev < _end():
			g.hud.queue_redraw()
	if share_open:
		share_t += dt
		g.hud.queue_redraw()
	if press_t > 0.0:
		press_t = maxf(0.0, press_t - dt)
		g.hud.queue_redraw()
		if press_t <= 0.0:
			press_id = ""
			if _pending != "":
				var act := _pending
				_pending = ""
				_run(act)

func set_model(value: Dictionary) -> void:
	model = value
	rows = model.get("rows", []).filter(func(r): return str(r.key) != RS.OTHER)
	for r in rows:
		g.panel_ui.op_idle(str(r.key))   # 全队立绘开页时先读好（按干员缓存）：等淡入那一刻才读会顿一下

func _won() -> bool:
	return str(model.get("result", "")) == "win"

func _end() -> float:
	return sty.end_t()

## 出场是否完成（docs/62 §3.21b，10-28 用户「出现的太快了」）：完成前任意按键 / 点击 / 触屏只跳到终态，按钮不响应
func done() -> bool:
	return elapsed >= _end()

func skip() -> void:
	elapsed = _end()
	g.hud.queue_redraw()

## 评级（只展示，不影响奖励）。通关按档位分两级（10-22 用户）：倒地 0 次且用时 ≤ 12:30 取高档（常规 S / 高压 SS / 深潮 SSS），
## 否则低一级（A / S / SS）；失败：打到终局 Boss A、击败中期 Boss B、其余 C
const GRADE_FAST := 750.0

static func grade(m: Dictionary, preset: int) -> String:
	if str(m.get("result", "")) == "win":
		var top: bool = int(m.get("downs", 0)) == 0 and float(m.get("t", 0.0)) <= GRADE_FAST
		return (["S", "SS", "SSS"] if top else ["A", "S", "SS"])[clampi(preset, 0, 2)]
	# A requires the final boss to have appeared; B requires a defeated mid boss.
	var final_name := str(D.ENEMIES.get(D.ENDINGS.get(str(m.get("ending", "standard")), {}).get("boss", ""), {}).get("name", "")).replace('"', '')
	for boss in m.get("bosses", []):
		if final_name != "" and str(boss.name) == final_name:
			return "A"
	for boss in m.get("bosses", []):
		if float(boss.get("t1", -1)) >= 0 and not bool(boss.get("retreat", false)):
			return "B"
	return "C"

## 底栏按钮：[id, x, 宽, 文字, 主按钮, 矩形]（与画法、点击区同一张表）
func _buttons() -> Array:
	var bo: Array = sty.buttons()
	# 生机细胞够 1 张寻访凭证时多一枚「兑换凭证」（11-08 用户），排在最前：↓ 进底栏仍先落在寻访
	if Roster.exchange_ready() and sty.has_method("exchange_rect"):
		var er: Rect2 = sty.exchange_rect()
		bo.push_front(["exchange", er.position.x, er.size.x, "兑换凭证", false, er])
	return bo


func _btn_rect(b: Array) -> Rect2:
	return b[5]


func _btn_at(p: Vector2) -> String:
	for b in _buttons():
		if _btn_rect(b).grow(2.0).has_point(p):
			return str(b[0])
	return ""


## 按下：先播按下态 + 点击音，PRESS_T 秒后再执行（换场景的动作立刻执行就看不到反馈）
func _press(id: String) -> void:
	if id == "" or _pending != "" or (id == "hunt" and not Roster.can_hunt_from_settlement()):
		return
	press_id = id
	press_t = PRESS_T
	_pending = id
	Sfx.play("ui_ok", -6.0)
	g.hud.queue_redraw()


func _run(id: String) -> void:
	match id:
		"records": _records()
		"runs": g.run_log.open_log()
		"title", "meta", "hunt": _action(id)
		"exchange":
			if Roster.exchange_ticket():
				exchanged += 1
				Sfx.play("levelup", -8.0)
			else:
				Sfx.play("ui_move", -4.0, 0.6)
		"share": _open_share()
		"feedback": g.open_feedback(preload("res://scripts/core/feedback.gd").summary(model, wall_s))


func _open_share(gesture := true) -> void:
	if share == null:
		share = ShareCard.new(g)
	if share_toy == null:
		share_toy = ShareToy.new()
		share_toy.allow_ask = gesture   # 自动弹出不是玩家点按：头像昵称确认弹窗留到玩家第一次点保存再问
		g.add_child(share_toy)
		share_toy.setup(g)
	if gesture:
		share_toy.allow_ask = true
		share_toy.want_profile()   # 紧跟玩家点按：平台的头像昵称确认弹窗要用户操作触发
	_share_auto_open = not gesture
	share_toy.status = ""
	share_data = share.data(self)
	share_open = true
	share_t = 0.0
	Sfx.ensure(["ui_shutter"])   # 快门声不进开局预载，第一次分享时才读（tools/gen_shutter_sfx.py 合成）
	Sfx.play("ui_shutter", -4.0, 1.0, 0.03)
	g.hud.queue_redraw()


func _close_share() -> void:
	share_open = false
	Sfx.play("ui_move", -8.0)
	g.hud.queue_redraw()


## 分享卡打开时的输入：Esc / Ⓑ / 点卡外 关闭；Enter / S / 点「保存图片」保存
func _share_input(event: InputEvent) -> void:
	if _share_auto_open and share_t < 0.45:
		return   # 自动弹出的头一小段：连按跳过入场的键不落到「保存」上
	if event is InputEventKey and event.pressed and not event.echo:
		match Pad.kc(event):
			KEY_ESCAPE, KEY_T, KEY_V: _close_share()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_S: _save_share()
			KEY_F, KEY_LEFT, KEY_RIGHT: _cycle_frame(-1 if Pad.kc(event) == KEY_LEFT else 1)
		g.hud.queue_redraw()
		return
	var p := Vector2.INF
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		p = _point(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		p = _point(event.position)
	if p == Vector2.INF:
		return
	if _share_save().has_point(p):
		_save_share()
	elif _share_frames().size() > 1 and _share_frame_btn().has_point(p):
		_cycle_frame(1)
	elif _share_close().has_point(p) or not Rect2(SHARE_POS, Vector2(ShareCard.W, ShareCard.H) * SHARE_K).has_point(p):
		_close_share()


var _share_busy := false   # 等头像昵称中（最多 15 秒）：期间再点保存不另存一张没头像的图


func _save_share() -> void:
	if share_toy == null or share_toy.busy or _share_busy:
		return
	Sfx.play("ui_ok", -8.0)
	if not share_toy.allow_ask:   # 自动弹出后第一次点保存：此时才是玩家点按，先问头像昵称再存
		share_toy.allow_ask = true
		if share_toy.want_profile():
			share_toy.status = "正在获取头像……"
			g.hud.queue_redraw()
			_share_busy = true
			await share_toy.profile_wait()
			_share_busy = false
			if not share_open or share == null:   # 等的时候已关掉分享卡：不再弹下载 / 分享（11-17 体检）
				return
	share_toy.save(share, share_toy.fill(share_data.duplicate()))


## 可选的相框：默认卡面 + 已解锁的专属相框（toy_support.frames：关注 = 罗德岛，三连 = 深海；11-08 用户）
func _share_frames() -> Array:
	var out: Array = [""]
	for f in preload("res://scripts/core/toy_support.gd").frames():
		out.append(f)
	var cur := str(share_data.get("frame", ""))
	if not out.has(cur):
		out.append(cur)   # 截图参数 --shareframe 指定的
	return out


func _cycle_frame(step: int) -> void:
	var fs := _share_frames()
	if fs.size() < 2:
		return
	var i: int = fs.find(str(share_data.get("frame", "")))
	share_data["frame"] = fs[posmod(i + step, fs.size())]
	Sfx.play("ui_move", -8.0)
	g.hud.queue_redraw()


func _share_frame_btn() -> Rect2:
	var sv := _share_save()
	return Rect2(sv.position.x, sv.end.y + 40, sv.size.x, 42)


func _share_save() -> Rect2:
	return Rect2(SHARE_POS.x + ShareCard.W * SHARE_K + 24, SHARE_POS.y + 40, 150, 42)


func _share_close() -> Rect2:
	return Rect2(SHARE_POS.x + ShareCard.W * SHARE_K + 24, SHARE_POS.y + ShareCard.H * SHARE_K - 42, 150, 42)


## 分享卡出场像拍照（10-28 用户「分享卡出来的动效能不能跟拍照一样」）：
## 0–0.09 秒快门黑帘从上下合拢（同时「咔嚓」）→ 0.09–0.22 秒帘幕张开、白闪 → 照片从略大、略斜处落到位（0.55 秒，带一点回摆）
## → 卡面从过曝的白里显影（0.2–0.95 秒）→ 侧边按钮淡入。卡外一圈相纸白边 + 投影（只在浮层里，导出图不带）。
## 「减少动态效果」：只留背景与卡面的透明度渐变，不闪不转。
func _draw_share(ci: CanvasItem) -> void:
	var t := share_t
	var rm := UM.rm()
	var a: float = clampf(t / 0.18, 0.0, 1.0)
	ci.draw_rect(Rect2(-200, -200, 1680, 1120), Color(0.02, 0.03, 0.05, 0.78 * a))
	var base := Vector2(ShareCard.W, ShareCard.H) * SHARE_K
	var k := SHARE_K
	var rot := 0.0
	var off := Vector2.ZERO
	var dev := 0.0       # 显影：卡面上覆盖的白（1 = 全白过曝）
	var ca := a          # 卡的透明度
	if not rm:
		var e := clampf((t - 0.09) / 0.55, 0.0, 1.0)
		k = SHARE_K * lerpf(1.16, 1.0, UM.out_cubic(e))
		rot = lerpf(0.075, 0.0, UM.out_back(e, 1.8))
		off = Vector2(0, lerpf(-24.0, 0.0, UM.out_cubic(e)))
		dev = 1.0 - UM.out_cubic(clampf((t - 0.2) / 0.75, 0.0, 1.0))
		ca = 1.0 if t >= 0.09 else 0.0
	var sz := Vector2(ShareCard.W, ShareCard.H) * k
	var pos: Vector2 = SHARE_POS + (base - sz) * 0.5 + off
	if ca > 0.0:
		# 相纸：投影 + 白边（跟卡一起转）
		var c0 := pos + sz * 0.5
		ci.draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * scale, 0.0, origin) * Transform2D(rot, c0))
		ci.draw_rect(Rect2(-sz * 0.5 + Vector2(8, 12), sz).grow(7), Color(0, 0, 0, 0.45 * ca))
		if not ShareCard.FRAMES.has(str(share_data.get("frame", ""))):   # 拍立得相框自带相纸边，不再套白边
			ci.draw_rect(Rect2(-sz * 0.5, sz).grow(7), Color(HH.LIGHT, ca))
		share.draw(ci, share_toy.fill(share_data), origin + pos * scale, k * scale, rot)
		if dev > 0.0 or ca < 1.0:
			ci.draw_set_transform_matrix(share._xf)
			ci.draw_rect(Rect2(Vector2.ZERO, ShareCard.outer_size(str(share_data.get("frame", "")))), Color(1, 1, 1, 0.92 * dev) if ca >= 1.0 else Color(0.02, 0.03, 0.05, 1.0 - ca))
	ci.draw_set_transform(origin, 0, Vector2.ONE * scale)
	_fa = 1.0 if rm else clampf((t - 0.55) / 0.25, 0.0, 1.0)
	if _fa > 0.0:
		_share_side(ci)
	_fa = 1.0
	if not rm and t < 0.5:
		# 快门帘：上下两片黑帘合拢再张开（合缝处一条亮线）
		var sh := UM.out_cubic(t / 0.09) if t < 0.09 else 1.0 - UM.out_cubic(clampf((t - 0.09) / 0.13, 0.0, 1.0))
		if sh > 0.0:
			var hh := 360.0 * sh + 1.0
			ci.draw_rect(Rect2(-200, -200, 1680, 200 + hh), Color(0, 0, 0))
			ci.draw_rect(Rect2(-200, 720 - hh, 1680, 200 + hh), Color(0, 0, 0))
			ci.draw_rect(Rect2(-200, 360 - 1, 1680, 2), Color(1, 1, 1, 0.35 * sh))
		# 闪光：张开时一记白闪，0.3 秒退掉（峰值 0.7，不做全白）
		var fl := clampf((t - 0.09) / 0.3, 0.0, 1.0)
		if t >= 0.09 and fl < 1.0:
			ci.draw_rect(Rect2(-200, -200, 1680, 1120), Color(1, 1, 1, 0.7 * pow(1.0 - fl, 2.0)))
	ci.draw_set_transform(Vector2.ZERO)


## 分享浮层右侧：标题、保存、状态、关闭（_fa 控淡入）
func _share_side(ci: CanvasItem) -> void:
	var sv := _share_save()
	_text(ci, sv.position.x, SHARE_POS.y + 6, "分享战绩", 20, HH.LIGHT)
	ci.draw_rect(sv, Color(HH.CYB.lightened(0.2) if share_toy.busy else HH.CYB, _fa))
	_text_key(ci, sv.position.x + 16, sv.position.y + 10, "保存图片" if Pad.touch_ui() else "保存图片  Enter", 16, HH.INK, sv.size.x - 24.0)
	if share_toy.status != "":
		if UI.Loc.on():   # 外文：存图提示带着文件夹名，比中文长。右边到页边是空的，放宽到页边，不截断（docs/276 §16.8）
			var sf: Dictionary = UI.rows_px(g.font, share_toy.status, _fs_of(13), 1252.0 - sv.position.x)
			UI.draw_rows(ci, sf.font, Vector2(sv.position.x, sv.end.y + 25), sf, Color(HH.MUTE, HH.MUTE.a * _fa))
		else:
			_text(ci, sv.position.x, sv.end.y + 12, share_toy.status, 13, HH.MUTE, 200)
	if _share_frames().size() > 1:   # 换相框（领过关注 / 三连才有）
		var fb := _share_frame_btn()
		ci.draw_rect(fb, Color(HH.DARK2, _fa))
		ci.draw_rect(fb, Color(HH.CYB, 0.7 * _fa), false, 1.5)
		var fid := str(share_data.get("frame", ""))
		var fname: String = str(ShareCard.FRAMES[fid].name) if ShareCard.FRAMES.has(fid) else "默认"
		_text_key(ci, fb.position.x + 16, fb.position.y + 10, ("相框：%s  ›" % fname) if Pad.touch_ui() else ("相框：%s  F" % fname), 16, HH.LIGHT, fb.size.x - 24.0)
	var c := _share_close()
	ci.draw_rect(c, Color(HH.DARK2, _fa))
	_text_key(ci, c.position.x + 16, c.position.y + 10, UI.Loc.k("contract.close", "关闭") + ("" if Pad.touch_ui() else "  Esc"), 16, HH.LIGHT, c.size.x - 24.0)   # 译表里「关闭」是开关的「关」（Off），关窗口用单独的键（docs/276 §16）


func _set_hover(id: String) -> void:
	if id != hover:
		hover = id
		if id != "":
			Sfx.play("ui_move", -10.0)
		g.hud.queue_redraw()


func _point(p: Vector2) -> Vector2:
	return (p / Cfg.ui_k - origin) / scale

func input(event: InputEvent) -> bool:
	if not active() or model.is_empty():
		return false
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return true
	if share_open:
		_share_input(event)
		return true
	if _share_auto and done() and ((event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		_share_auto = false   # 等待自动弹出期间玩家有操作：不再弹
	if not done():   # 出场中：第一下只跳到终态，不落到按钮上；悬停也不响应
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			skip()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = Pad.kc(event)
		var bs: Array = _buttons()
		match key:
			KEY_DOWN, KEY_S:
				if focus < 0:
					focus = bs.size() - 1   # 进底栏：先落在主按钮（寻访）
					Sfx.play("ui_move", -10.0)
			KEY_UP, KEY_W:
				if focus >= 0:
					focus = -1
					Sfx.play("ui_move", -10.0)
			KEY_LEFT, KEY_A:
				if focus >= 0:
					focus = maxi(0, focus - 1)
					Sfx.play("ui_move", -10.0)
			KEY_RIGHT, KEY_D:
				if focus >= 0:
					focus = mini(bs.size() - 1, focus + 1)
					Sfx.play("ui_move", -10.0)
			KEY_TAB, KEY_C: _press("records")
			KEY_V: _press("share")
			KEY_X, KEY_F: _press("meta")
			KEY_ESCAPE, KEY_T: _press("title")
			KEY_R: g._do_action("restart")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if focus >= 0:
					_press(str(bs[mini(focus, bs.size() - 1)][0]))
				else:
					_press("hunt")
		g.hud.queue_redraw()
		return true
	if event is InputEventMouseMotion:
		_set_hover(_btn_at(_point(event.position)))
		if hover != "":
			focus = -1   # 鼠标接管：焦点框让给悬停
		return true
	if event is InputEventMouseButton:
		var p := _point(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer(p, event.pressed)
		return true
	if event is InputEventScreenTouch:
		_pointer(_point(event.position), event.pressed)
		return true
	return true

func _pointer(p: Vector2, pressed: bool) -> void:
	if pressed:
		var hit := _btn_at(p)
		if hit != "":
			_press(hit)   # 底栏与右侧「分享」按钮：按下态 + 点击音，PRESS_T 后执行（鼠标与触屏同一路）
			return
		if p.y >= (656 if Cfg.phone_ui() else 666):
			var id := _btn_at(p)
			if id == "" and p.x >= 28 and p.x < 200:
				id = "records"
			_press(id)   # 触屏按下也走这里：按下态 + 点击音，PRESS_T 后执行

func _records() -> void:
	g.run_stats.show_model(model)
	g.run_stats.back_label = "返回结算"

func _action(action: String) -> void:
	if action == "hunt" and not Roster.can_hunt_from_settlement():
		return
	if (action == "hunt" or action == "meta") and RunReload.wanted(g):
		RunReload.go(g, action)   # 手机网页：局后进寻访 / 认知塑造也先整页重载（叠在一局撑大的内存上会被杀页，11-09 iPhone），回来直接打开那一页
		return
	if action == "hunt":
		g.headhunt.maybe_open()
	elif action == "meta":
		g.get_tree().set_meta("settlement_open_meta", true)
		g._do_action("title")
	elif action == "title":
		g._do_action("title")

## 手机横屏（10-26 用户 iPhone 实机）：整页按 1280×720 缩到约 0.87，11–13 号的小标只剩 6–7 pt；小字一律抬到 PHONE_MIN_FS，
## 基线不动（字往上长），各标签之间的留白够
const PHONE_MIN_FS := 15


## 「标签  键名」（两个空格分隔，UI.split_key）：标签照常写，键名大写进标签后面的按键牌（docs/37：按钮牌上的键名用大写英文；
## 11-01 巡检：结算按钮以前把「Esc / Enter / Tab」小写混写进按钮文字）
## max_w > 0：标签 + 按键牌合计不超过这么宽（按译文量；外语版放不下先缩字号，最小 11，再放不下由 _text 截掉）。
## 11-17 体检：原来按中文原文量宽，英文「Share」「Back to Main UI」比中文宽，按键牌压在字上、寻访不可点的长文案出屏
func _text_key(ci: CanvasItem, x: float, y: float, text: String, size := 18, color := HH.LIGHT, max_w := -1.0) -> void:
	var sk: Array = UI.split_key(text)
	var lab: String = UI.Loc.s(str(sk[0]))
	var kw: float = 0.0 if sk[1] == "" else UI.cwidth(g.font, str(sk[1]).to_upper(), 11) + 22.0
	if UI.Loc.on() and max_w > 0.0:   # 外文：放不下先缩字、再换压缩字，写全不截（docs/276 §16.7）
		var f := UI.word_fit(g.font, lab, _fs_of(size), max_w - kw, 14 if Cfg.phone_ui() else 12)
		var by: float = y + size - (_fs_of(size) - f[1]) * 0.4
		if _fa > 0.0:
			ci.draw_string(f[0], Vector2(x, by), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, f[1], Color(color, color.a * _fa))
			if sk[1] != "":
				UI.keycap(ci, g.font, Vector2(x + f[2] + 10.0, by - f[1] * 0.45 - 7.0), str(sk[1]).to_upper(), Color(color, color.a * 0.75 * _fa), 11)
		return
	var sz := size
	if max_w > 0.0:
		while sz > 11 and g.font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_of(sz)).x + kw > max_w:
			sz -= 1
	var yy := y + (size - sz) * 0.5   # 缩了字号仍按原字号的行居中
	_text(ci, x, yy, sk[0], sz, color, (max_w - kw) if max_w > 0.0 else -1.0)
	if sk[1] == "" or _fa <= 0.0:
		return
	var tw: float = minf(g.font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_of(sz)).x, (max_w - kw) if max_w > 0.0 else INF)
	UI.keycap(ci, g.font, Vector2(x + tw + 10.0, yy + sz * 0.55 - 7.0), str(sk[1]).to_upper(), Color(color, color.a * 0.75 * _fa), 11)


func _fs_of(size: int) -> int:
	return UI.phone_body_step(maxi(size, PHONE_MIN_FS)) if Cfg.phone_ui() else size


func _text(ci: CanvasItem, x: float, y: float, text: String, size := 18, color := HH.LIGHT, width := -1.0) -> void:
	if _fa <= 0.0:
		return
	var fs := UI.phone_body_step(maxi(size, PHONE_MIN_FS)) if Cfg.phone_ui() else size
	var c := Color(color, color.a * _fa)
	ci.draw_string(g.font, Vector2(x, y + size), UI.Loc.s(text), HORIZONTAL_ALIGNMENT_LEFT, width, fs, c)

func draw(ci: CanvasItem, vs: Vector2) -> void:
	if model.is_empty():
		return
	ci.draw_rect(Rect2(Vector2.ZERO, vs), HH.DARK)
	_o = origin
	ci.draw_set_transform(_o, 0, Vector2.ONE * scale)
	_fa = 1.0
	sty.draw(ci)
	ci.draw_set_transform(Vector2.ZERO)
	if share_open and share != null:
		_draw_share(ci)

## 底栏按钮：常态 / 悬停（提亮 + 青边）/ 按下（缩到 96%、更亮）/ 焦点（青色四角括号）；作战数据、对局记录是文字按钮（悬停才出底色）
func _draw_buttons(ci: CanvasItem, fp := 1.0) -> void:
	var ph: bool = Cfg.phone_ui()   # 手机：按钮 52 高、字 20
	var bs: Array = _buttons()
	for i in bs.size():
		var b: Array = bs[i]
		var id: String = b[0]
		var r := _btn_rect(b)
		_fa = fp   # 出场：淡入
		if id == "hunt" and not Roster.can_hunt_from_settlement():
			ci.draw_rect(r, Color(HH.DARK2, _fa))
			_text_key(ci, r.position.x + 20.0, r.get_center().y - 12.0, SettleBase.hunt_blocked_text(), 20 if ph else 18, HH.MUTE, r.size.x - 28.0)   # 原因与 Roster.hunt_block 一致（11-16）
			continue
		var primary: bool = b[4]
		var text_btn: bool = (id == "records" or id == "runs") and not ph   # 11-01 docs/211 D14：手机上无底色的 16 号文字按钮太小，改成同款按钮、同字号
		var hov: bool = hover == id
		var foc: bool = focus == i
		var prs: bool = press_id == id
		if prs:
			r = Rect2(r.get_center() - r.size * 0.48, r.size * 0.96)
		var bg: Color = HH.CYB if primary else HH.DARK2
		if text_btn and not (hov or foc or prs):
			bg = Color(0, 0, 0, 0)
		elif hov or foc:
			bg = bg.lerp(HH.CYB, 0.18) if not primary else bg.lightened(0.18)
		if prs:
			bg = (HH.CYB if not primary else bg).lightened(0.3)
		bg.a *= _fa
		if bg.a > 0.0:
			ci.draw_rect(r, bg)
		if hov or prs:
			ci.draw_rect(r, HH.CYB, false, 2.0)
		elif id == "exchange":   # 兑换凭证（11-08）：压在「本局获得」暗条上，加青色细边才看得出是按钮
			ci.draw_rect(r, Color(HH.CYB, 0.7 * _fa), false, 1.5)
		if foc:
			var c := 10.0
			for corner in [[r.position, Vector2(1, 0), Vector2(0, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1)], [r.end, Vector2(-1, 0), Vector2(0, -1)]]:
				var o: Vector2 = corner[0] + (corner[1] + corner[2]) * -3.0
				ci.draw_line(o, o + corner[1] * c, HH.CYB, 3.0)
				ci.draw_line(o, o + corner[2] * c, HH.CYB, 3.0)
		var fg: Color = HH.INK if (primary or prs) else (HH.LIGHT if (hov or foc or not text_btn) else HH.MUTE)
		var fs: int = (20 if ph else 18) if not text_btn else 16
		_text_key(ci, r.position.x + (20.0 if not text_btn else 0.0) + (4.0 if text_btn and (hov or foc or prs) else 0.0), r.position.y + (r.size.y - fs) * 0.5 - 2.0, str(b[3]), fs, fg, r.size.x - (28.0 if not text_btn else 8.0))

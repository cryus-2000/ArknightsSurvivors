extends RefCounted
## 界面 · HUD 手动技能（2026-10-10 从 hud.gd 拆出，docs/55 §6）：首次就绪提示、瞄准指示（方向 / 落点）；另管右下编队区的尺寸和触屏点按。
## 编队本身画在正下方指挥台（hud_v3，docs/222 §18），这里不画。
const UI = preload("res://scripts/ui.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
const Bal = preload("res://scripts/core/balance.gd")
var g: Game
## The HUD owns its sections; the return link must not retain it after a run.
var _owner_ref: WeakRef
var h:
	get:
		return _owner_ref.get_ref() if _owner_ref != null else null
	set(value):
		_owner_ref = weakref(value) if value != null else null


func _init(hud) -> void:
	h = hud
	g = hud.g


## 右下编队区的尺寸（原来画部署卡的地方：每列一张卡，卡上方一行技能格）。现在只剩点按区 tap 和
## 触屏按键留位（touch_layout.SQUAD_TOP_UP，测试核对两边一致）在用
const SQ_COL_W := 94.0
const SQ_CARD := Vector2(84, 96)
const SQ_SK := 24.0
## 手机编队卡收起（docs/221 P1，用户 11-02 批）：触屏手机上卡片缺省收成 52 高（只留头像 + 名字），技能格行随卡下移，
## 让出右下战场；点一下编队区展开成整卡 OPEN_SECS 秒，再点或到时自动收回。ui/phone_squad_compact 0 = 照旧整卡。
## 触屏按键布局（touch_layout.SQUAD_TOP_UP）仍按整卡高度留位，展开时不会压到按键
const SQ_CARD_C := Vector2(84, 52)
const OPEN_SECS := 5.0
var _open_until := -1.0


func compact_on() -> bool:
	return Cfg.phone_ui() and g.touch.active and Bal.vi("ui/phone_squad_compact", 1) > 0


func compact() -> bool:
	return compact_on() and g.t >= _open_until


func card_size() -> Vector2:
	return SQ_CARD_C if compact() else SQ_CARD


## 触屏点在编队区（touch.gd 调，p 为界面坐标）：展开 / 收回；不是收起模式或没点中返回 false
func tap(p: Vector2) -> bool:
	if not compact_on() or g.squad.size() <= 0:
		return false
	var vs: Vector2 = g.hud.size
	var br := Vector2(vs.x - 16, vs.y - 16)
	var n: int = g.squad.size()
	var ch: float = card_size().y
	var r := Rect2(Vector2(br.x - n * SQ_COL_W, br.y - ch - SQ_SK - 18.0), Vector2(n * SQ_COL_W + 8.0, ch + SQ_SK + 34.0))
	if not r.has_point(p):
		return false
	_open_until = g.t + OPEN_SECS if compact() else -1.0
	Sfx.play("ui_move", -8.0)
	return true


## 编队区最上沿的 y（开局指引 tour.gd 的「指挥」一步按它放框）
func squad_top(vs: Vector2) -> float:
	return h.v2.squad_origin(Vector2(vs.x - 16, vs.y - 16)).y - 8.0


## 手动技能首次就绪提示：每局主控的手动技能第一次充满时，在主控头顶显示 3.5 秒「按 Q 释放「技能名」」
## （手柄写 Ⓐ，触屏写「点技能键释放」），之后只留技能格的呼吸框。位置在冲刺提示上方，两者不重叠
var manual_hinted := false
var manual_hint_t := 0.0
var manual_hint_text := ""


func draw_manual_hint() -> void:
	if g.state != Game.S.PLAY or g.demo_op != "":
		return
	if not manual_hinted:
		var ld = g.squad.leader()
		var i: int = ld.manual_index() if ld != null else -1
		if i >= 0 and manual_castable(ld, i):
			manual_hinted = true
			manual_hint_t = 3.5
			var nm: String = ld.skill_def(i).get("name", "技能")
			manual_hint_text = ("点技能键释放「%s」" % nm) if g.touch.active else ("按 %s 释放「%s」" % [PlayKeys.cur("ult"), nm])
			if not g.touch.active and not Pad.using and ld.manual_point(i):
				manual_hint_text = "左键点地面或按 %s 释放「%s」" % ["Q / E", nm]   # 选落点技能可左键点击释放（doctor.click_skill，10-26）
	if manual_hint_t <= 0.0:
		return
	manual_hint_t -= g.get_process_delta_time()
	var a: float = clampf(manual_hint_t / 0.5, 0.0, 1.0) * (0.65 + 0.35 * sin(g.t * 5.0))
	var sp: Vector2 = g.hud_ct() * (g.ppos + Vector2(0, -118))
	UI.text(g.hud, g.font, sp - Vector2(140, 0), manual_hint_text, 15, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, a), HORIZONTAL_ALIGNMENT_CENTER, 280, 4)


func manual_castable(o, k: int) -> bool:
	return o.manual_ready(k, Vector2.RIGHT if o.manual_aims(k) else Vector2.ZERO)


## 手动技能瞄准指示（契约 v2.4）：主控带方向的手动技能能放时，在预计落点画圈（半径 = 技能作用半径），从主控拉一条引导线。
## 触屏：按住技能键拖动时画拖出的方向（拖回中心 = 自动瞄准，圈落在自动目标上）；没按住不画。
## 键鼠 / 手柄：跟 g.doctor.manual_input_dir()（移动方向 / 右摇杆），站着不动时画自动目标，淡一些。
## 瞄准圈是按技能半径精确画的几何指示，不是特效，所以不走素材库（docs/37 §7）
const AIM_COL := Color(0.45, 0.95, 1.0)

func draw_manual_aim() -> void:
	if g.state != Game.S.PLAY or g.demo_op != "" or g.mode != Game.Mode.PLAY:
		return
	var ld = g.squad.leader()
	var i: int = ld.manual_index() if ld != null else -1
	if i < 0 or not ld.manual_aims(i):
		return
	if ld.manual_point(i):
		draw_point_aim(ld, i)
		return
	var dir := Vector2.ZERO
	var strong := false
	if g.touch.active:
		if g.touch.skill_id < 0:
			return
		dir = g.touch.aim_dir()
		strong = true
	else:
		dir = g.doctor.manual_input_dir()
		strong = dir != Vector2.ZERO
	var xf: Transform2D = g.hud_ct()
	var pt: Vector2 = ld.manual_aim_point(i, dir) if ld.manual_ready(i, dir) else Vector2.INF
	if pt == Vector2.INF:
		# 触屏按住没拖、自动瞄准又没目标（乌尔比安：400 内没敌人）：提示拖出方向，免得松手只飘一句「附近没有敌人」
		if g.touch.active and dir == Vector2.ZERO and manual_castable(ld, i):
			UI.text(g.hud, g.font, xf * (ld.pos + Vector2(0, -90)) - Vector2(100, 0), "附近没有敌人 · 拖动选方向", 13, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 200)
		return
	var sc: float = xf.get_scale().x
	var a: float = (0.85 if strong else 0.4) * (0.8 + 0.2 * sin(g.t * 6.0))
	var from: Vector2 = xf * ld.pos
	var to: Vector2 = xf * pt
	var rad: float = ld.base("s3_r", 140.0) * ld.stat(&"op_range") * sc
	# 引导线：虚线，到圈边为止
	# 落点可能在屏幕外（射程 400 大于屏幕半高，验收 P2）：圈心夹进屏内，真实落点方向画一个小三角
	var vsz: Vector2 = g.hud.size
	# 四边余量至少 rad + 26（验收：原来左右下只有 rad*0.5+8，圈总出屏 62 像素），上边再让开计时面板
	var mtop: float = maxf(rad + 26.0, rad * 0.5 + 96.0)
	var inner := Rect2(Vector2(rad + 26.0, mtop), vsz - Vector2(rad * 2.0 + 52.0, mtop + rad + 26.0))
	var real_to: Vector2 = to
	to = to.clamp(inner.position, inner.end)
	# 三角只在真实落点出屏时画（验收 P3：落点在屏内、只是离边近被推进来时，三角会指到落点外很远）
	if real_to.distance_to(to) > 2.0 and not Rect2(Vector2.ZERO, vsz).has_point(real_to):
		var ad: Vector2 = (real_to - to).normalized()
		var tip: Vector2 = to + ad * (rad - 4.0)   # 三角画在圈内贴边（画在圈外会跟着出屏）
		var sd: Vector2 = ad.orthogonal() * 7.0
		g.hud.draw_colored_polygon(PackedVector2Array([tip, tip - ad * 12.0 + sd, tip - ad * 12.0 - sd]), Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a))
	var seg: Vector2 = to - from
	var ln: float = seg.length()
	if ln > rad + 8.0:
		var u: Vector2 = seg / ln
		var t := 18.0
		while t < ln - rad:
			g.hud.draw_line(from + u * t, from + u * minf(t + 10.0, ln - rad), Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a * 0.7), 2.0)
			t += 18.0
	g.hud.draw_circle(to, rad, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a * 0.1))
	g.hud.draw_arc(to, rad, 0.0, TAU, 48, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a), 2.0)
	# 圈内四个刻度 + 中心点：一眼看出落点
	for q in 4:
		var d: Vector2 = Vector2.from_angle(q * PI / 2.0 + g.t * 0.8)
		g.hud.draw_line(to + d * (rad - 10.0), to + d * (rad - 2.0), Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a), 2.0)
	g.hud.draw_circle(to, 3.0, Color(1, 1, 1, a))
	if g.touch.active and dir == Vector2.ZERO:
		UI.text(g.hud, g.font, to + Vector2(-40, -rad - 8.0), "自动瞄准", 12, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a), HORIZONTAL_ALIGNMENT_CENTER, 80)


## 选落点的手动技能（契约 v2.5，JSON "aim": "point"，首个是乌尔比安 S3）：落点圈跟着取点走（鼠标光标 / 键盘蓄距离 /
## 右摇杆推量 / 触屏拖动，doctor.point_preview 已夹在射程内），圈一直实线；蓄距离或触屏拖动时淡淡画出射程圆，键盘蓄距离时圈旁一段进度弧
func draw_point_aim(ld, i: int) -> void:
	# 充满就画（手动普攻时主控几乎一直在出手，按 manual_ready 判会一闪一闪）；此刻放不了（出手中 / 锚未收回）时淡一些
	var charged: bool = ld.skill_unlocked(i) and not ld.perm[i] and ld.sp_need(i) > 0.0 and ld.sp[i] >= ld.sp_need(i) and ld.skill_active_left(i) <= 0.0
	if not charged:
		return
	var rdy: bool = ld.manual_ready(i, Vector2.RIGHT)
	var pt: Vector2 = ld.manual_aim_point(i)
	if pt == Vector2.INF:
		return
	var xf: Transform2D = g.hud_ct()
	var sc: float = xf.get_scale().x
	var from: Vector2 = xf * ld.pos
	var to: Vector2 = xf * pt
	var rad: float = ld.base("s3_r", 140.0) * ld.stat(&"op_range") * sc
	var a: float = (0.85 if rdy else 0.4) * (0.8 + 0.2 * sin(g.t * 6.0))
	var charging: bool = not g.doctor.charge.is_empty()
	var dragging: bool = g.touch.active and g.touch.skill_id >= 0
	if charging or dragging:
		var rr: float = ld.aim_range(i) * sc
		g.hud.draw_arc(from, rr, 0.0, TAU, 64, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, 0.22), 1.5)
	# 落点可能在屏幕外（射程 400 大于屏幕半高，验收 P2）：圈心夹进屏内，真实落点方向画一个小三角
	var vsz: Vector2 = g.hud.size
	# 四边余量至少 rad + 26（验收：原来左右下只有 rad*0.5+8，圈总出屏 62 像素），上边再让开计时面板
	var mtop: float = maxf(rad + 26.0, rad * 0.5 + 96.0)
	var inner := Rect2(Vector2(rad + 26.0, mtop), vsz - Vector2(rad * 2.0 + 52.0, mtop + rad + 26.0))
	var real_to: Vector2 = to
	to = to.clamp(inner.position, inner.end)
	# 三角只在真实落点出屏时画（验收 P3：落点在屏内、只是离边近被推进来时，三角会指到落点外很远）
	if real_to.distance_to(to) > 2.0 and not Rect2(Vector2.ZERO, vsz).has_point(real_to):
		var ad: Vector2 = (real_to - to).normalized()
		var tip: Vector2 = to + ad * (rad - 4.0)   # 三角画在圈内贴边（画在圈外会跟着出屏）
		var sd: Vector2 = ad.orthogonal() * 7.0
		g.hud.draw_colored_polygon(PackedVector2Array([tip, tip - ad * 12.0 + sd, tip - ad * 12.0 - sd]), Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a))
	var seg: Vector2 = to - from
	var ln: float = seg.length()
	if ln > rad + 8.0:
		var u: Vector2 = seg / ln
		var t := 18.0
		while t < ln - rad:
			g.hud.draw_line(from + u * t, from + u * minf(t + 10.0, ln - rad), Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a * 0.7), 2.0)
			t += 18.0
	g.hud.draw_circle(to, rad, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a * 0.1))
	g.hud.draw_arc(to, rad, 0.0, TAU, 48, Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a), 2.0)
	for q in 4:
		var d: Vector2 = Vector2.from_angle(q * PI / 2.0 + g.t * 0.8)
		g.hud.draw_line(to + d * (rad - 10.0), to + d * (rad - 2.0), Color(AIM_COL.r, AIM_COL.g, AIM_COL.b, a), 2.0)
	g.hud.draw_circle(to, 3.0, Color(1, 1, 1, a))
	if charging:
		# 蓄距离进度：圈右上一段弧，蓄满（manual/point_charge 秒）= 射程最远
		var ck: float = clampf(float(g.doctor.charge.get("t", 0.0)) / maxf(0.05, Game.Bal.v("manual/point_charge", 0.6)), 0.0, 1.0)
		var full: bool = ck >= 1.0
		var cc: Color = UI.GOLD.lerp(Color(1, 1, 1), 0.5 + 0.5 * sin(g.t * 14.0)) if full else Color(1, 1, 1, 0.9)
		g.hud.draw_arc(to, rad + 8.0, -PI / 2.0, -PI / 2.0 + TAU * ck, 40, cc, 4.0 if full else 3.0)   # 蓄满：金白闪

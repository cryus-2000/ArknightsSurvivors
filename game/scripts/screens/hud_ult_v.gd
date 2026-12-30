extends RefCounted
## 界面 · 终结技的就绪提醒与触屏终结技键（docs/198、docs/222 §14；能量弧画在指挥台的队长头像环上，hud_v3）：
## - 能量满：队长脚下亮一圈代表色光（_draw_ready），屏幕四边淡青光一闪（_draw_edge），满着不放时重复提醒；
## - 触屏：能量画在右下 Q 键上（_draw_touch）；最终 Boss 无敌段的封住刻度（lock_overlay，指挥台与 Q 键共用）；
## - 高清圆头像（_avatar_hi / _hi_head，按双眼中点对齐）给指挥台、属性面板、合约界面用；
## 减少动态效果（Cfg.reduce_motion）时不扫光、不转、不呼吸、不闪，只换颜色与描边。
const UI = preload("res://scripts/ui.gd")
const Tris = preload("res://scripts/screens/hud_tris.gd")
const UM = preload("res://scripts/ui_motion.gd")
var g
## The HUD owns its sections; the return link must not retain it after a run.
var _owner_ref: WeakRef
var u:
	get:
		return _owner_ref.get_ref() if _owner_ref != null else null
	set(value):
		_owner_ref = weakref(value) if value != null else null

var _was_full := false
var _full_rt := -9.0   # 能量刚满的时刻（界面时钟）：扫光 / 扩散圈 0.45 秒
var _remind_rt := -9.0   # 满了没放的重复提醒时刻（界面时钟，g.ult.remind_t 变化时记）：同一套闪光再来一遍
var _last_remind := -1.0


func _init(hud_ult) -> void:
	u = hud_ult
	g = hud_ult.g


func _rm() -> bool:
	return Cfg.reduce_motion


func _pulse() -> float:
	return 0.5 if _rm() else 0.5 + 0.5 * sin(g.t * 4.0)


func _ek() -> float:
	return clampf(g.ult.energy / 100.0, 0.0, 1.0)


## 能量色：队长代表色（亮一档，深色干员在暗底上也看得见）；升级态（能量满 + 协同满）金色
func _ecol() -> Color:
	if u._up():
		return UI.GOLD
	var ld = g.squad.leader()
	var c: Color = ld.col() if ld != null else UI.CYAN
	return c.lerp(Color.WHITE, 0.25)


func _flash_k() -> float:
	if _rm():
		return 0.0
	var t: float = UM.now() - _fx_rt()
	return clampf(1.0 - t / 0.45, 0.0, 1.0) if t >= 0.0 else 0.0


func _track_full() -> void:
	var f: bool = g.ult.full()
	if f and not _was_full:
		_full_rt = UM.now()
	_was_full = f
	if g.ult.remind_t != _last_remind:
		_last_remind = g.ult.remind_t
		if g.ult.remind_t >= 0.0 and f:
			_remind_rt = UM.now()


## 闪光 / 扩散圈 / 按键牌弹出的起点：刚满或重复提醒，取较近的一次
func _fx_rt() -> float:
	return maxf(_full_rt, _remind_rt)


# ================================================================ 入口

func draw(vs: Vector2) -> void:
	_track_full()
	if g.touch.active:
		_draw_touch(vs)   # 触屏：能量画在 Q 键上（桌面在正下方指挥台的头像环上，hud_v3）
	_draw_ready()   # 队长脚下的就绪光圈（世界里）
	_draw_edge(vs)


# ================================================================ 高清圆头像

## 高清头像（A.tex_hi 的 @2x 待机帧，图鉴 / 选人同款）：有双眼中点表按眼睛裁；没有的按不透明像素找头部（帧顶往下约 40% 高度内的横向范围），取正方形、圆形裁切；
## 每名干员只扫描一次图像并缓存。没有高清帧时退回 hud_ult._avatar（小像素头）
var _hh := {}
## 双眼中点表（10-31 用户「20 人加 Mon3tr 都要按眼睛位置对齐」，art/operators/avatar_eyes.json，人工标定）：
## 有表的人按眼睛裁——双眼中点落在圆心上方 EYE_UP 半径处，眼距统一缩放到半径 × EYE_D，脸在圈里一样大；没表的退回下面按轮廓找头
const EYES_PATH := "res://art/operators/avatar_eyes.json"
const EYE_UP := 0.02   # 10-31 用户「露出头多一点，下一点点」：原 0.09 / 0.55
const EYE_D := 0.42
static var _eyes: Dictionary = {}

static func eyes_table() -> Dictionary:
	if _eyes.is_empty():
		var f := FileAccess.open(EYES_PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_eyes = d.get("ops", {}) if d is Dictionary else {"_none": true}
	return _eyes


func _hi_head(o) -> Array:
	var oid := str(o.id)
	if _hh.has(oid):
		return _hh[oid]
	var out: Array = []
	var art: Dictionary = u._art_of(o)
	var ey: Dictionary = eyes_table().get(oid, {})
	if not art.is_empty() and not ey.is_empty():
		var k: float = float((art.tex as Texture2D).get_height()) / float(ey.get("fh", 0.0)) if float(ey.get("fh", 0.0)) > 0.0 else 1.0   # 表按 @2x 帧量，按帧高换算（1 倍帧 / 镜像副本都对）
		var side: float = float(ey.d) * k * 2.0 / EYE_D
		var c := Vector2(float(ey.eye[0]), float(ey.eye[1])) * k + Vector2(0.0, EYE_UP * side * 0.5)
		c.x -= float((art.tex as Texture2D).get_meta(&"_crop_dx", 0))   # 网页超限立绘裁了每帧左边（art.web_crop_strip）
		out = [art.tex, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))]
		_hh[oid] = out
		return out
	if not art.is_empty() and art.bb.size.y > 0.0:
		var tex: Texture2D = art.tex
		var bb: Rect2 = art.bb
		var img: Image = tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var hh: int = int(bb.size.y * 0.4)
			var x0 := int(bb.end.x)
			var x1 := int(bb.position.x)
			for yy in range(int(bb.position.y), int(bb.position.y) + hh):
				for xx in range(int(bb.position.x), int(bb.end.x)):
					if img.get_pixel(xx, yy).a > 0.5:
						x0 = mini(x0, xx)
						x1 = maxi(x1, xx)
			if x1 > x0:
				var side: float = clampf(float(x1 - x0), float(hh) * 0.8, float(hh) * 1.15)
				var cx: float = (x0 + x1) * 0.5
				out = [tex, Rect2(cx - side * 0.5, bb.position.y - side * 0.02, side, side)]
	_hh[oid] = out
	return out


func _avatar_hi(o, c: Vector2, r: float, tint := Color.WHITE) -> void:
	var hd: Array = _hi_head(o)
	if hd.is_empty():
		u._avatar(o, c, r, tint)
		return
	var t: Texture2D = hd[0]
	var src: Rect2 = hd[1]
	var ts: Vector2 = t.get_size()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 24:
		var d := Vector2.from_angle(TAU * i / 24.0)
		pts.append(c + d * r)
		uvs.append((src.get_center() + d * src.size.x * 0.5) / ts)
	g.hud.draw_colored_polygon(pts, tint, uvs, t)


# ================================================================ 触屏终结技键

## 编辑式终结技键（docs/222 §14）：暗底圆 + 发丝圈 + 外圈一道青色能量弧（从正上方顺时针）；
## 充满时整颗反白成纸白（黑字「终结技」+「ULT · READY」，同倍速 ≠ 1 的反白提醒），英文行充能中写百分比。按住拖动的小摇杆同原样
func _draw_touch(vs: Vector2) -> void:
	if not g.hud_live():
		return
	var ub: Dictionary = g.touch.ult_btn(vs)
	var c: Vector2 = ub.c
	var r: float = ub.r
	var lk: bool = lock_on()
	var full: bool = g.ult.full() and not lk   # 锁住时按「未就绪」画（不反白、不呼吸），外加封住刻度
	var held: bool = g.touch.skill_id >= 0 or g.touch.flash.get("skill", 0.0) > 0.0
	var ek: float = _ek()
	var fg := Tris.new()
	if full:
		fg.circle(c, r + 14.0, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.08 + 0.14 * _pulse()), 40)
		var fk2: float = _flash_k()
		if fk2 > 0.0:
			fg.arc(c, r + 6.0 + 18.0 * (1.0 - fk2), 0.0, TAU, 3.0, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.85 * fk2), 40)
		fg.circle(c, r, UI.PAPER, 40)
		fg.arc(c, r + 4.0, 0.0, TAU, 1.0, Color(UI.PAPER.r, UI.PAPER.g, UI.PAPER.b, 0.35 + 0.3 * _pulse()), 40)
		_burst_ring(fg, c, r, UI.CYAN)
	else:
		fg.circle(c, r, Color(0.157, 0.235, 0.25, 0.8) if held else Color(0.04, 0.047, 0.055, 0.7), 40)
		fg.arc(c, r, 0.0, TAU, 1.0, Color(1, 1, 1, 0.42), 40)
		fg.arc(c, r + 4.0, 0.0, TAU, 2.5, Color(1, 1, 1, 0.12), 40)
		if ek > 0.0:
			fg.arc(c, r + 4.0, -PI / 2.0, -PI / 2.0 + TAU * ek, 2.5, LOCK_COL if lk else UI.CYAN, 40)
	if g.touch.skill_id >= 0 and g.ult.phase == "aim" and g.ult.aim_kind != "none":
		var reach: float = r + 30.0
		fg.arc(c, reach, 0.0, TAU, 1.5, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.35), 40)
		var kn: Vector2 = g.touch.skill_aim.limit_length(reach)
		fg.circle(c + kn, 13.0, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.45), 16)
		fg.arc(c + kn, 13.0, 0.0, TAU, 2.0, Color(1, 1, 1, 0.9), 20)
	fg.flush(g.hud)
	lock_overlay(c, r + 4.0, 1.0)
	var ink := Color(0.055, 0.063, 0.07)
	var lab: String = "连携终结技" if u._up() else "终结技"
	if UI.Loc.on():
		UI.text_w(g.hud, g.font, c + Vector2(0, 3.0), lab, 13, ink if full else UI.TEXT, r * 1.9 - 4.0)
	else:
		UI.text(g.hud, g.font, c + Vector2(-50.0, 3.0), lab, 13, ink if full else UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 100.0)
	u.h.v2.cap(c + Vector2(0, 15.0), "ULT · READY" if full else "ULT  %d%%" % int(round(ek * 100.0)), 5.5, Color(0.31, 0.31, 0.31) if full else UI.SUB, 1.0, 1)


# ================================================================ 就绪提醒（用户 11-01「终结技就绪提醒做得更明显」）
## 只在充满那一刻一次：触屏终结技键爆亮（白圈 + 青圈外扩 + 光晕，0.6 秒）+ 屏幕四边淡青光一闪（0.5 秒）；
## 之后 Q 键一直呼吸发光（_draw_touch），桌面的头像环在 hud_v3。提示音 / 就绪台词在 ult.gd _ready_tick
const BURST_RDY := 0.6
const EDGE_T := 0.5


# ================================================================ 最终 Boss 无敌段「免疫」提醒（docs/435 §四.2，12-04 改「只提醒、不拦截」）
## 免疫中（能量满）：环转冷灰 + 外面一圈 8 段慢转的短刻度，手机上也看得清（环 4 像素、刻度 3 像素、外加一层淡灰底光）；
## 能量满着免疫结束：青色亮闪一次（0.3 秒，往外扩）。Q 照常能按。不出文字（spec/boss §7）。c / r = 能量环圆心与半径（界面坐标），s = 界面缩放
const LOCK_COL := Color(0.6, 0.68, 0.76)


func lock_on() -> bool:
	return g.ult != null and g.ult.locked and g.ult.full()


func lock_overlay(c: Vector2, r: float, s: float) -> void:
	if g.ult == null:
		return
	if g.ult.spent():   # 危机合约「阻抑」次数用完（docs/425 §14.9 N3）：冷灰环 + 一道斜杠，不出文字
		g.hud.draw_arc(c, r, 0.0, TAU, 56, Color(LOCK_COL.r, LOCK_COL.g, LOCK_COL.b, 0.7), 3.0 * s, true)
		var dv := Vector2(r, -r) * 0.62
		g.hud.draw_line(c - dv, c + dv, Color(LOCK_COL.r, LOCK_COL.g, LOCK_COL.b, 0.85), 3.0 * s, true)
	if lock_on():
		g.hud.draw_circle(c, r + 11.0 * s, Color(LOCK_COL.r, LOCK_COL.g, LOCK_COL.b, 0.10))
		g.hud.draw_arc(c, r, 0.0, TAU, 56, Color(LOCK_COL.r, LOCK_COL.g, LOCK_COL.b, 0.95), 4.0 * s, true)
		var rot: float = 0.0 if _rm() else g.t * 0.6
		for i in 8:
			var a: float = rot + TAU * i / 8.0
			g.hud.draw_arc(c, r + 8.0 * s, a, a + TAU / 8.0 * 0.5, 8, Color(LOCK_COL.r, LOCK_COL.g, LOCK_COL.b, 0.9), 3.0 * s, true)
	var uk: float = clampf(1.0 - (g.t - g.ult.unlock_t) / 0.3, 0.0, 1.0)
	if uk > 0.0 and not _rm():
		g.hud.draw_arc(c, r + (4.0 + 14.0 * (1.0 - uk)) * s, 0.0, TAU, 56, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.9 * uk), 3.0 * s, true)
		g.hud.draw_circle(c, r + 10.0 * s, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.18 * uk))


func _burst_ring(tb: Tris, c: Vector2, r: float, ec: Color) -> void:
	var t: float = UM.now() - _fx_rt()
	if t < 0.0 or t > BURST_RDY:
		return
	var k: float = t / BURST_RDY
	var a: float = 1.0 - k
	tb.circle(c, r + 6.0, Color(ec.r, ec.g, ec.b, 0.35 * a * a), 32)
	tb.arc(c, r, 0.0, TAU, 3.0 + 2.0 * a, Color(1, 1, 1, 0.95 * a), 40)
	if not _rm():
		var e: float = 1.0 - pow(1.0 - k, 3.0)   # 先快后慢地外扩
		tb.arc(c, r + 4.0 + 34.0 * e, 0.0, TAU, 3.0 * a + 1.0, Color(ec.r, ec.g, ec.b, 0.85 * a), 48)
		tb.arc(c, r + 2.0 + 18.0 * e, 0.0, TAU, 1.5, Color(1, 1, 1, 0.6 * a), 40)


## 屏幕四边淡青光：0.06 秒升到顶，0.5 秒内退掉；光从边往里 6% 屏高渐隐。减少动态效果时只淡淡亮一下
func _draw_edge(vs: Vector2) -> void:
	if not g.ult.full():
		return
	var t: float = UM.now() - _fx_rt()
	if t < 0.0 or t > EDGE_T:
		return
	var a: float = clampf(t / 0.06, 0.0, 1.0) * pow(1.0 - t / EDGE_T, 1.5) * (0.22 if _rm() else 0.4)
	var cy: Color = UI.CYAN
	var c0 := Color(cy.r, cy.g, cy.b, a)
	var c1 := Color(cy.r, cy.g, cy.b, 0.0)
	var d: float = vs.y * 0.06
	var o := [Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]
	var n := [Vector2(d, d), Vector2(vs.x - d, d), vs - Vector2(d, d), Vector2(d, vs.y - d)]
	for i in 4:
		var j: int = (i + 1) % 4
		g.hud.draw_polygon(PackedVector2Array([o[i], o[j], n[j], n[i]]), PackedColorArray([c0, c0, c1, c1]))


# ================================================================ 队长脚下的就绪光圈

## 能量满：队长脚下一圈代表色椭圆光（呼吸）；刚满时往外扩一圈。减少动态效果时只留静止的一圈
func _draw_ready() -> void:
	if not g.ult.full() or g.ult.phase != "" or g.ult.locked:
		return
	var ld = g.squad.leader()
	if ld == null or ld.pos == Vector2.INF:
		return
	var ct: Transform2D = g.hud_ct()
	var s: float = ct.get_scale().x
	var p: Vector2 = ct * (ld.pos + Vector2(0, 3.0))
	var ec: Color = _ecol()
	var pu: float = _pulse()
	_ellipse(p, 27.0 * s, 10.0 * s, Color(ec.r, ec.g, ec.b, 0.6 + 0.35 * pu), 3.0)
	_ellipse(p, (31.0 + 3.0 * pu) * s, (12.0 + 1.2 * pu) * s, Color(ec.r, ec.g, ec.b, 0.15 + 0.25 * pu), 2.0)
	var fk: float = _flash_k()
	if fk > 0.0:
		var k: float = 1.0 + 0.9 * (1.0 - fk)
		_ellipse(p, 27.0 * s * k, 10.0 * s * k, Color(1, 1, 1, 0.7 * fk), 2.0)


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var a: float = TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	g.hud.draw_polyline(pts, col, w, true)

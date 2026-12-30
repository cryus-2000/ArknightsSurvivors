extends RefCounted
## 界面 · 局内 HUD 编辑式（docs/222，11-02 用户定：PRTS 终端 × 莱茵生命「编辑式」，少框多留白）。
## 语言：几何粗体大字（Montserrat，UI.latin）+ 极小的字距拉开的大写标签；条一律是一根细线 + 线头一颗点；面板只留一片很淡的暗带托字。
## 本文件放共用画法（小标签 / 大字 / 细线条 / 暗带）、顶部中央、右上小牌与藏品读数，以及右下编队区的尺寸；
## 队长、队友、指令那几块在正下方指挥台（hud_v3）。
const UI = preload("res://scripts/ui.gd")
const Game = preload("res://scripts/game.gd")
const PlayClock = preload("res://scripts/run/play_clock.gd")
const D = preload("res://scripts/data.gd")
var g: Game
## The HUD owns its sections; the return link must not retain it after a run.
var _owner_ref: WeakRef
var h:
	get:
		return _owner_ref.get_ref() if _owner_ref != null else null
	set(value):
		_owner_ref = weakref(value) if value != null else null

const LINE := Color(1, 1, 1, 0.28)
const SHADOW := Color(0.0, 0.024, 0.047, 0.55)
const SEG_NAMES := ["随行", "突击", "部署", "集火"]


func _init(hud) -> void:
	h = hud
	g = hud.g


# ================================================================ 画法

## 字距拉开的大写小标签（Montserrat SemiBold）；返回宽度。align：0 左、1 中、2 右
func cap(pos: Vector2, s: String, size: float, col: Color = UI.SUB, sp := 1.6, align := 0) -> float:
	s = UI.Loc.s(s)   # 本地化（docs/276 §10）：逐字画之前整串查表
	var f: Font = UI.latin(true)
	var ks: int = int(round(size))
	var w := 0.0
	for ch in s:
		w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ks).x + sp
	w -= sp
	var x: float = pos.x - (w if align == 2 else (w / 2.0 if align == 1 else 0.0))
	for ch in s:
		g.hud.draw_string(f, Vector2(x + 1, pos.y + 1), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ks, SHADOW)
		g.hud.draw_string(f, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ks, col)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, ks).x + sp
	return w


## 几何粗体大字（数字 / 模式名），带一层柔和投影；返回宽度
func big(pos: Vector2, s: String, size: float, col: Color = UI.TEXT, align := 0) -> float:
	var f: Font = UI.latin()
	var ks: int = int(round(size))
	if UI.fk != 1.0:
		ks = UI.phone_body_step(ks)
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, ks).x
	var x: float = pos.x - (w if align == 2 else (w / 2.0 if align == 1 else 0.0))
	g.hud.draw_string(f, Vector2(x + 1, pos.y + 2), UI.Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, ks, SHADOW)
	g.hud.draw_string(f, Vector2(x, pos.y), UI.Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, ks, col)
	return w


## 中文正文（ui.ttf），带投影
func txt(pos: Vector2, s: String, size: int, col: Color = UI.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font: Font = null) -> void:
	col = UI.small_ink(col, size)
	var ks: int = UI._ks(g.hud, size)
	var f: Font = g.font if font == null else font
	g.hud.draw_string(f, pos + Vector2(1, 1), UI.Loc.s(s), align, width, ks, SHADOW)
	g.hud.draw_string(f, pos, UI.Loc.s(s), align, width, ks, col)


func twidth(s: String, size: int) -> float:
	return g.font.get_string_size(UI.Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, UI._ks(g.hud, size)).x   # 按译文量（docs/276 §12）


## 一根细线做条：暗线打底，亮线填到 frac，线头一颗点
func line_bar(x: float, y: float, w: float, frac: float, col: Color, hh := 2.0) -> void:
	var f: float = clampf(frac, 0.0, 1.0)
	g.hud.draw_rect(Rect2(x, y, w, hh), Color(1, 1, 1, 0.16))
	if f > 0.0:
		g.hud.draw_rect(Rect2(x, y, w * f, hh), col)
		g.hud.draw_circle(Vector2(x + w * f, y + hh / 2.0), hh + 0.6, col)


## 一片很淡的暗带（不是面板）：只为在亮特效上托住浮字
func shade(r: Rect2, a := 0.32) -> void:
	# 直接画，不进合批段：顶部中央这一块在 h.batch_begin 里，进了合批段要到 batch_end 才画，压在已经画好的字上面（击杀 / 计时因此一直暗 26%）
	if h.bright_ground():
		_shade_soft(r.grow_individual(20, 4, 20, 16), Color(0.03, 0.06, 0.1, minf(0.72, a * 2.1)))
	else:
		var sk = UI.sink
		UI.sink = null
		UI.fade_band(g.hud, r, Color(0.008, 0.03, 0.055, a), minf(40.0, r.size.x * 0.25))
		UI.sink = sk


## 四周渐隐的底衬（亮地面用）：左右各 60、下沿 26 像素渐到透明，看不出方块边
func _shade_soft(r: Rect2, c: Color) -> void:
	var e: float = minf(60.0, r.size.x * 0.3)
	var ym: float = r.end.y - minf(26.0, r.size.y * 0.5)
	soft_box(r.position.x, r.position.x + e, r.end.x - e, r.end.x, r.position.y, ym, r.end.y, c)


## 上边实、左右和下边渐隐的一块：x0..x1 渐入、x1..x2 实、x2..x3 渐出；y0..y1 实、y1..y2 渐隐
func soft_box(x0: float, x1: float, x2: float, x3: float, y0: float, y1: float, y2: float, c: Color) -> void:
	var z := Color(c.r, c.g, c.b, 0.0)
	for q in [[x0, x1, y0, y1, z, c, c, z], [x1, x2, y0, y1, c, c, c, c], [x2, x3, y0, y1, c, z, z, c],
			[x0, x1, y1, y2, z, c, z, z], [x1, x2, y1, y2, c, c, z, z], [x2, x3, y1, y2, c, z, z, z]]:
		if q[1] <= q[0] or q[3] <= q[2]:
			continue
		g.hud.draw_polygon(PackedVector2Array([Vector2(q[0], q[2]), Vector2(q[1], q[2]), Vector2(q[1], q[3]), Vector2(q[0], q[3])]), PackedColorArray([q[4], q[5], q[6], q[7]]))


# ================================================================ 状态行里的灯火档（指挥台和属性面板都用）

## 灯火档一句短话（原「灯火状态条」并进状态行最前面）
func lamp_item() -> Array:
	if g.lamp <= 0.0:
		return ["灯火寂灭", UI.RED, -1.0]
	if g.lamp < 30.0:
		return ["灯火暗淡", Color(1, 0.5, 0.5), -1.0]
	if g.lamp >= 70.0:
		return ["灯火通明", UI.GOLD, -1.0]
	return ["灯火摇曳", Color(1.0, 0.85, 0.6), -1.0]


# ================================================================ 顶部中央

func top_center(vs: Vector2) -> void:
	var display_time: float = maxf(0.0, g.t - g.trial.started_at) if g.trial.active else g.t
	var mm := int(display_time) / 60
	var ss := int(display_time) % 60
	var cx := vs.x / 2.0
	var ph: bool = Cfg.phone_ui()
	var bs: float = 20.0 if ph else 26.0
	var nb: float = 36.0 if ph else 40.0
	var line_s := ""   # 手机外文：下面那行「海域 · 威胁 · 难度」按译文量宽，暗带跟着放宽（docs/276 §16.7）
	if ph and UI.Loc.on():
		line_s = "Boss 演练  ·  不记录通关进度" if g.trial.active else D.THREAT[g.threat].name + "  ·  " + "威胁 %s" % ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ", "Ⅵ"][g.threat] + (("  ·  %s" % D.tier_name(g.tier)) if g.tier > 0 else "")
	var half: float = maxf(170.0, minf(250.0, twidth(line_s, 10) / 2.0 + 20.0)) if line_s != "" else 170.0
	shade(Rect2(cx - half, 4, half * 2.0, 74 if not ph else 52), 0.26)
	cap(Vector2(cx - 18, 15), "KILLS", 6.5, UI.SUB, 1.6, 2)
	big(Vector2(cx - 18, nb), str(g.kills), bs, UI.TEXT, 2)
	g.hud.draw_rect(Rect2(cx - 0.5, 8, 1, nb - 6), LINE)
	cap(Vector2(cx + 18, 15), "TIME", 6.5)
	big(Vector2(cx + 18, nb), "%02d:%02d" % [mm, ss], bs)
	var tr: Dictionary = D.THREAT[g.threat]
	var fname: String = "Boss 演练" if g.trial.active else tr.name
	var fen: String = "TRIAL" if g.trial.active else String(tr.get("en", ""))
	var thr: String = "不记录通关进度" if g.trial.active else ("威胁 %s" % ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ", "Ⅴ", "Ⅵ"][g.threat]) + (("  ·  %s" % D.tier_name(g.tier)) if g.tier > 0 else "")
	if line_s != "":
		UI.text_w(g.hud, g.font, Vector2(cx, nb + 21), line_s, 10, UI.SUB, half * 2.0 - 20.0, HORIZONTAL_ALIGNMENT_CENTER, 2)
		return
	if ph:
		txt(Vector2(cx - 150, nb + 21), fname + "  ·  " + thr, 10, UI.SUB, HORIZONTAL_ALIGNMENT_CENTER, 300)
		return
	txt(Vector2(cx - 150, 58), fname, 11, Color(0.82, 0.85, 0.87), HORIZONTAL_ALIGNMENT_CENTER, 300)
	cap(Vector2(cx, 70), fen.to_upper() + ("  ·  THREAT " + ["I", "II", "III", "IV", "V", "VI"][g.threat] if not g.trial.active else ""), 6, UI.SUB, 2.0, 1)
	var tfrac: float = 1.0
	if g.threat < D.THREAT.size() - 1:
		tfrac = clampf((g.t - tr.t) / (D.THREAT[g.threat + 1].t - tr.t), 0.0, 1.0)
	var tcol := Color(0.9, 0.45, 1.0).lerp(UI.RED, float(g.threat) / (D.THREAT.size() - 1))
	line_bar(cx - 60, 76, 120, tfrac, tcol, 1.0)
	if g.tier > 0 or g.trial.active:   # 难度档 / 演练说明：一行小字（威胁已并进上面的英文行）
		txt(Vector2(cx - 150, 88), D.tier_name(g.tier) if not g.trial.active else thr, 9, UI.SUB, HORIZONTAL_ALIGNMENT_CENTER, 300)


# ================================================================ 右上：源石锭 / 藏品 / 暂停 / 倍速（手机多一块属性）

const RT_Y := 14.0
const PLATE := Vector2(40.0, 24.0)
const PLATE_T := Vector2(54.0, 32.0)   # 触屏：11-06 用户「右上角的大小都有点小」，小牌放大约 1.35 倍（也是点击区）


func plate_size() -> Vector2:
	return PLATE_T if g.touch.active else PLATE

## 右上小牌的矩形（从右往左：倍速、暂停、手机再加属性）；点击区由 hud_relics.update_buttons / touch 用同一份
func plates(vs: Vector2) -> Dictionary:
	var out := {}
	# 触屏让开右侧刘海 / 灵动岛 / 圆角（Cfg.hud_ins，桌面为 0）；B站 App 沉浸模式右上的胶囊压在这一行时，整排落到胶囊下面
	var ins: Array = Cfg.hud_ins()
	var x: float = vs.x - 16.0 - float(ins[2])
	var y0: float = RT_Y + 12.0 + float(ins[1])
	var cap: Rect2 = Cfg.capsule_ui()
	if cap.size.x > 0.0 and cap.position.y < y0 + plate_size().y and cap.end.x > x - 3.0 * plate_size().x:
		y0 = cap.end.y + maxf(4.0, Cfg.cap_gap())   # 往左挪会挤到顶部中央的击杀 / 时间块，整排落到胶囊下面；离胶囊下沿留一指宽（docs/349）
	var L: Dictionary = g.touch.layout(vs) if g.touch.active else {}
	var ps: Vector2 = plate_size()
	for k in (["speed", "pause", "stats"] if g.touch.active else ["speed", "pause"]):
		var e = L.get(k)
		if e != null and (e.custom or e.get("placed", false)):
			# 玩家在「触屏按键布局」里挪过这个键，或 12-04 新缺省（B 阶梯两列，三键竖排左缘）：照布局位置（同一种小牌，大小跟缩放）
			var sz: Vector2 = ps * float(e.s)
			out[k] = Rect2(e.c - sz / 2.0, sz)
			continue
		x -= ps.x
		out[k] = Rect2(x, y0, ps.x, ps.y)
		x -= 4.0 if ps.x <= PLATE.x else 6.0
	out["left"] = x
	out["y"] = y0
	return out


## 外文的右上读数小标：全名（缩字 / 压缩字）进得了 66 就写全名，不行用短写。返回 [字体, 字号, 文字, 宽]
func _rt_label(zh: String) -> Array:
	var hi: int = UI._ks(g.hud, 11)
	for s in [UI.Loc.s(zh), UI.Loc.short(zh)]:
		var f := UI.word_fit(g.font, s, hi, 66.0, ceili(hi * 0.85))
		if f[2] <= 66.0:
			return [f[0], f[1], s, f[2]]
	var s2: String = UI.Loc.short(zh)
	return [g.font, hi, s2, g.font.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, hi).x]


func _rt_draw(l: Array, pos: Vector2, col: Color) -> void:
	col = UI.small_ink(col, 11)
	g.hud.draw_string(l[0], pos + Vector2(1, 1), l[2], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], SHADOW)
	g.hud.draw_string(l[0], pos, l[2], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], col)


var rt_box := Rect2()   # 藏品 + 源石锭那一行上次画到哪（屏外指示收拾时让开它；这一层有缓存，不一定每帧重画）


func right_top(vs: Vector2) -> void:
	var P: Dictionary = plates(vs)
	var RY: float = float(P.y) - 12.0   # 跟右上小牌同一行（触屏让开系统顶部边距 / 胶囊；桌面 = RT_Y）
	var right: float = P.left - 12.0
	# 藏品：最近 3 件（手机只留数字）+「RELICS」+ 粗体数
	g.tray_cells.clear()
	var n: int = g.relics.size()
	var icons: int = 0 if Cfg.phone_ui() else mini(3, n)
	var x: float = right - icons * 28.0
	var mouse := g.hud.get_local_mouse_position()
	for k in icons:
		var id: String = g.relics[n - icons + k]
		var r := Rect2(x + k * 28.0, RY + 12.0, 24.0, 24.0)
		var ic: Texture2D = g.tex.get("relic_" + id)
		if ic != null:
			g.hud.draw_texture_rect(ic, r, false)
		if r.has_point(mouse):
			g.hud.draw_rect(r.grow(1.0), UI.CYAN, false, 1.0)
		g.tray_cells.append([r, id])
	var tch: bool = g.touch.active   # 触屏（11-06 用户「右上角的属性没标出来，大小都有点小」）：数字 22 → 28，标签换中文 11 号
	var bf: int = 28 if tch else 22
	var nw: float = UI.latin().get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, bf).x
	# 桌面至少让出「RELICS」小标签的宽（约 38）：11-12 截图开局 0 件藏品时标签伸进「PAUSE」，拼成「RELICSPAUSE」
	var rx: float = x - 8.0 - maxf(nw, 26.0 if tch else 40.0)
	var l1: Array = _rt_label("藏品") if tch and UI.Loc.on() else []   # 外文标签比两个字宽：两个读数按标签的宽往左让（docs/276 §16.7）
	var l2: Array = _rt_label("源石锭") if not l1.is_empty() else []
	if not l1.is_empty():
		rx = x - 8.0 - maxf(nw, l1[3])
	shade(Rect2(rx - (70.0 if l1.is_empty() else l2[3] + 30.0), 4, vs.x - rx + (66.0 if l1.is_empty() else l2[3] + 26.0), 58 if tch else 44), 0.26)
	if not l1.is_empty():
		_rt_draw(l1, Vector2(rx, RY + 8), UI.SUB)
	elif tch:
		txt(Vector2(rx, RY + 8), UI.Loc.short("藏品"), 11, UI.SUB)
	else:
		cap(Vector2(rx, RY + 9), "RELICS", 6.5)
	big(Vector2(rx, RY + (40 if tch else 34)), str(n), bf)
	# 源石锭
	var iw: float = UI.latin().get_string_size(str(g.ingots), HORIZONTAL_ALIGNMENT_LEFT, -1, bf).x
	var ix: float = rx - 20.0 - maxf(iw, 40.0 if l2.is_empty() else l2[3])
	if not l2.is_empty():
		_rt_draw(l2, Vector2(ix, RY + 8), UI.GREEN)
	elif tch:
		txt(Vector2(ix, RY + 8), UI.Loc.short("源石锭"), 11, UI.GREEN)
	else:
		cap(Vector2(ix, RY + 9), "INGOT", 6.5, UI.GREEN)
	big(Vector2(ix, RY + (40 if tch else 34)), str(g.ingots), bf)
	rt_box = Rect2(ix - 8.0, 0.0, right - ix + 8.0, RY + (46.0 if tch else 40.0))
	# 小牌：深底细边；倍速 ≠ 1 时反白（纸白）提醒「现在是快进」
	var lab: String = PlayClock.current_label()
	var fast: bool = PlayClock.current_speed() != 1.0
	for k in P:
		if k == "left" or k == "y":
			continue
		var r: Rect2 = P[k]
		var paper: bool = k == "speed" and fast
		var lit: bool = (k == "pause" and g.state == Game.S.PAUSE) or (k == "stats" and g.state == Game.S.STATS)
		g.hud.draw_rect(r, UI.PAPER if paper else Color(0.047, 0.055, 0.063, 0.9))
		g.hud.draw_rect(r, UI.CYAN if lit else Color(1, 1, 1, 0.24), false, 1.0)
		var inkc: Color = Color(0.06, 0.07, 0.08) if paper else UI.TEXT
		if tch:   # 触屏：牌里直接写中文（属性键原来只有一个「≡」+ 5.5 号 INFO，看不出是什么）
			var cn: String = {"speed": lab, "pause": "暂停", "stats": "属性"}[k]
			var cf: Font = UI.latin() if k == "speed" else g.font
			var cs: int = int(round(15.0 * r.size.y / PLATE_T.y)) if k == "speed" else UI._ks(g.hud, int(round(13.0 * r.size.y / PLATE_T.y)))
			var cn_t: String = UI.Loc.short(cn)   # 定宽牌：译文用短版，按译文量宽居中（日文「ステータス」放不下）
			var cw: float = cf.get_string_size(cn_t, HORIZONTAL_ALIGNMENT_LEFT, -1, cs).x
			if UI.Loc.on() and k != "speed" and cw > r.size.x - 6.0:   # 短写还是放不下：缩进牌里（韩文「일시정지」）
				var pf := UI.word_fit(cf, cn_t, cs, r.size.x - 6.0, UI.fs(10))
				g.hud.draw_string(pf[0], Vector2(r.get_center().x - pf[2] / 2.0, r.get_center().y + pf[1] * 0.36), cn_t, HORIZONTAL_ALIGNMENT_LEFT, -1, pf[1], inkc)
				continue
			g.hud.draw_string(cf, Vector2(r.get_center().x - cw / 2.0, r.get_center().y + cs * 0.36), cn_t, HORIZONTAL_ALIGNMENT_LEFT, -1, cs, inkc)
			continue
		cap(Vector2(r.position.x, r.position.y - 5), {"speed": "SPEED", "pause": "PAUSE", "stats": "INFO"}[k], 5.5)
		var s: String = {"speed": lab, "pause": "II", "stats": "≡"}[k]
		var f: Font = UI.latin() if k != "stats" else g.font
		var fs: int = 12 if k == "speed" else 13
		var sw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		g.hud.draw_string(f, Vector2(r.get_center().x - sw / 2.0, r.position.y + 17), UI.Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, inkc)
	if not g.touch.active:
		cap(Vector2(vs.x - 16, RY + 46), "ESC  ·  V", 5.5, UI.SUB, 1.4, 2)
	if not g.trial.active and (g.ending != "standard" or Cfg.endings_cleared.size() > 0):
		txt(Vector2(vs.x - 236 - float(Cfg.hud_ins()[2]), RY + (72 if g.touch.active else 62)), g.endg.cur_name(), 11, g.endg.cur_col(), HORIZONTAL_ALIGNMENT_RIGHT, 220)


# ================================================================ 右下编队区的尺寸（卡现在画在指挥台上；选卡余光的终点和开局指引的框还按它算）

const CARD := Vector2(55.0, 68.0)
const NAME_H := 11.0
const GAP := 6.0
const SEG_H := 22.0

func squad_size(n: int) -> Vector2:
	return Vector2(maxf(4, n) * (CARD.x + GAP) - GAP, 12.0 + SEG_H + 8.0 + CARD.y + NAME_H)


## 编队块左上角（右下对齐 br）
func squad_origin(br: Vector2) -> Vector2:
	var s: Vector2 = squad_size(g.squad.size())
	return br - s


func card_rect(br: Vector2, i: int) -> Rect2:
	var o: Vector2 = squad_origin(br)
	var n: int = g.squad.size()
	var x0: float = br.x - n * (CARD.x + GAP) + GAP
	return Rect2(Vector2(x0 + i * (CARD.x + GAP), o.y + 12.0 + SEG_H + 8.0), CARD)


func seg_index() -> int:
	var sq = g.squad
	if sq.Tactics.on() and sq.order_kind == "point":
		return 2
	if sq.order_kind == "focus":
		return 3
	return 1 if sq.stance == sq.ROAM else 0

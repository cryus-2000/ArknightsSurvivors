extends RefCounted
## Approved survey screen. Visual time and selection are local; gameplay settings
## are committed only by title._diff_go after its existing unlock check.
const D = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")   # 按键牌（UI.btn_key，10-31 TA H7）
const Ocean = preload("res://scripts/screens/difficulty_ocean.gd")
const Settle = preload("res://scripts/screens/settlement_screen.gd")   # 评级用时线 GRADE_FAST
const COLORS := [Color("38d6f0"), Color("ffce00"), Color("ef727d")]


## 档位色（主题清单 ui.difficulty_colors 覆盖；萨米霜白 / 冷灰 / 淡坍缩紫，docs/413；水月没写 = COLORS）
static func tier_col(i: int) -> Color:
	var cs: Array = (preload("res://scripts/core/theme_pack.gd").manifest().get("ui", {}) as Dictionary).get("difficulty_colors", []) as Array
	return Color(str(cs[i])) if i < cs.size() else COLORS[clampi(i, 0, COLORS.size() - 1)]


## 左栏未选档位的小方块（水月青 347e8a；主题 ui.difficulty_mark 覆盖）
static func mark_col() -> Color:
	var m := str((preload("res://scripts/core/theme_pack.gd").manifest().get("ui", {}) as Dictionary).get("difficulty_mark", ""))
	return Color(m) if m != "" else Color("347e8a")
const BG := Color("13171e")
const INK := Color("111318")
const WHITE := Color("dfe2e6")
const MUTED := Color("969ca6")
const LINE := Color("39414e")
var ocean: RefCounted
var tier := -1
var depth := 0.0
var from_depth := 0.0
var change := 1.0
var clock := 0.0
var rules: Array = []

func tick(dt: float, selected: int, reduce: bool) -> void:
	if ocean == null:
		# 主题可换剖面画（清单 assets.difficulty_scene_script：萨米 = 冰湖剖面）；没写就是水月海域剖面
		var sp := str((preload("res://scripts/core/theme_pack.gd").manifest().get("assets", {}) as Dictionary).get("difficulty_scene_script", ""))
		ocean = (load(sp) if sp != "" and ResourceLoader.exists(sp) else Ocean).new()
	if tier != selected:
		from_depth = float(selected) if tier < 0 else depth
		tier = selected
		change = 0.0
		rules = condition_lines(selected)
	change = 1.0 if reduce else minf(1.0, change + dt / 0.38)
	depth = lerpf(from_depth, float(tier), 1.0 - pow(1.0 - change, 3.0))
	if not reduce:
		clock += dt

static func condition_lines(selected: int) -> Array:
	var mods := D.dmod_for_preset(selected)
	var lines := D.dmod_lines(mods)
	# Existing summary omits beneficial beacon modifiers and late-game caps.
	for row in [["beacon_every", "灯标刷新间隔"]]:
		if not preload("res://scripts/core/theme_pack.gd").has_mechanic("beacon"):
			continue   # 没有灯标机制的主题（萨米）不列（docs/413）
		var value := float(mods[row[0]])
		if not is_equal_approx(value, 1.0):
			lines.append("%s %+d%%" % [row[1], roundi((value - 1.0) * 100.0)])
	if float(mods.boss_fight_enemy_hp) >= 0.0:
		lines.append("终局战新增敌人生命倍率 ×%.2f" % float(mods.boss_fight_enemy_hp))
	return lines

static func geometry(vs: Vector2) -> Dictionary:
	var safe: Rect2 = Cfg.touch_safe_rect(vs)
	var k := minf(safe.size.x / 1280.0, safe.size.y / 720.0)
	return {"scale": k, "offset": safe.position + (safe.size - Vector2(1280,720) * k) * 0.5}

static func input(host: Control, event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match Pad.kc(event):
			KEY_UP, KEY_W, KEY_LEFT, KEY_A:
				host._diff_step(-1)
			KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D:
				host._diff_step(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				host._diff_go()
			KEY_ESCAPE, KEY_BACKSPACE:
				host._diff_back()
			KEY_X:
				host.transition.switch_page(host.meta_ui.open)
		return
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = host.make_input_local(event).position
	elif event is InputEventScreenTouch and event.pressed:
		pos = host.make_input_local(event).position
	else:
		return
	for key in host.diff_rects:
		if not (host.diff_rects[key] as Rect2).has_point(pos):
			continue
		if key == "go":
			host._diff_go()
		elif key == "back" or key == "top_back":
			host._diff_back()
		elif key == "growth":
			host.transition.switch_page(host.meta_ui.open)
		elif str(key).begins_with("tier"):
			host._diff_step(int(str(key).substr(4)) - host.diff_sel)
		return

## 手机横屏（10-26 用户 iPhone 实机，docs/37 最小字号）：整页按 1280×720 缩到约 0.87，10–13 号的小标只剩 6–7 pt；小字抬到 PHONE_MIN_FS
const PHONE_MIN_FS := 15

static func text(c: CanvasItem, font: Font, x: float, y: float, value: String, sz: int = 18, col: Color = WHITE, width: float = -1.0) -> void:
	var ph: bool = Cfg.phone_ui()
	var size := maxi(sz, PHONE_MIN_FS) if ph else sz
	var tv: String = UI.Loc.s(value)   # 先翻再量（11-17 体检：原来按中文原文缩字号，外语长串被 width 硬切）
	while width > 0 and size > (13 if ph else 11) and font.get_string_size(tv, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	c.draw_string(font, Vector2(x,y+size), tv, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)

## 外文长：同 text，但最多折 rows 行（先缩到 85%，只在词间断），从 y 那一行起上下居中，写全（docs/276 §16.7）
static func text_rows(c: CanvasItem, font: Font, x: float, y: float, value: String, sz: int, col: Color, width: float, rows := 2) -> void:
	var size := maxi(sz, PHONE_MIN_FS) if Cfg.phone_ui() else sz
	var f := UI.rows_px(font, value, size, width, rows, 13 if Cfg.phone_ui() else 11)
	UI.draw_rows(c, font, Vector2(x, y + size - (f.lines.size() - 1) * float(f.lh) / 2.0), f, col)


## 一栏名字用同一个字号：按最宽的那个量，返回 [字体, 字号, …]。大字先用普通字体缩（窄体在大字号下字距不匀），再不行才用 word_fit 的窄体
static func name_fit(font: Font, names: Array, sz: int, width: float) -> Array:
	var wide := ""
	for n in names:
		if font.get_string_size(UI.Loc.s(str(n)), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > font.get_string_size(UI.Loc.s(wide), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x:
			wide = str(n)
	for s in range(sz, 20, -1):
		if font.get_string_size(UI.Loc.s(wide), HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= width:
			return [font, s]
	return UI.word_fit(font, UI.Loc.s(wide), sz, width, 16)


static func rect(c: CanvasItem, r: Rect2, col: Color) -> void:
	c.draw_rect(r,col)

static func rule(c: CanvasItem, y: float, x0: float, x1: float) -> void:
	c.draw_line(Vector2(x0,y),Vector2(x1,y),LINE,1)

## 外文的行动条件：每条最多两行、写全；从 14 号往下试，整栏进得了 365 高就用（docs/276 §16.7）
func _rules_loc(host: Control, font: Font) -> void:
	var fs: Array = []
	var gap := 0.0
	for sz in ([16, 15, 14, 13] if Cfg.phone_ui() else [14, 13, 12, 11]):
		fs = rules.map(func(r): return UI.rows_px(font, str(r), sz, 310, 2, sz, true))
		var h: float = fs.reduce(func(a, f): return a + f.lines.size() * float(f.lh), 0.0)
		gap = minf(28.0 - sz * 1.3, (365.0 - h) / rules.size())
		if gap >= 2.0 and fs.all(func(f): return f.fit):
			break
	var y := 184.0
	for f in fs:
		UI.draw_rows(host, font, Vector2(936, y + f.size), f, MUTED)
		y += f.lines.size() * float(f.lh) + maxf(gap, 1.0)


func draw(host: Control, vs: Vector2) -> void:
	# draw may precede the first process tick in screenshot/input harnesses.
	if tier != host.diff_sel or ocean == null:
		tick(0.0, host.diff_sel, Cfg.reduce_motion)
	var g := geometry(vs)
	var k: float = g.scale
	var offset: Vector2 = g.offset
	var font: Font = host.font
	var col: Color = tier_col(tier)
	var preset: Dictionary = D.DIFF_PRESETS[tier]
	var locked := tier > Cfg.diff_unlocked
	host.draw_rect(Rect2(Vector2.ZERO,vs),BG)
	host.draw_set_transform(offset,0,Vector2(k,k))
	rect(host,Rect2(0,0,1280,48),INK)
	rule(host,46,28,1252)
	text(host,font,32,12,"‹   选择难度",18)
	text(host,font,212,19,"OPERATION / SURVEY",10,MUTED)
	# 11-01 docs/211 D2 / D13：「返回」只留底栏左端，顶栏右上只放档位页码
	text(host,font,1176,14,"%02d / %02d" % [tier+1, D.DIFF_PRESETS.size()],15,MUTED)
	rect(host,Rect2(0,48,267,606),WHITE)
	text(host,font,30,78,preload("res://scripts/core/theme_text.gd").t("diff.page","探索深度"),36,INK)   # 萨米：挑战自然（原作难度体系名）
	text(host,font,32,132,preload("res://scripts/core/theme_text.gd").t("diff.page_sub","DEPTH / SELECT"),12,Color("5c616a"))   # 萨米：原作挑战自然·0 原文
	text(host,font,32,185,"难度档位",13,Color("5c616a"))
	host.draw_line(Vector2(58,239),Vector2(58,559),Color("9da5ae"),2)
	for y in range(239,560,10):
		host.draw_line(Vector2(48,y),Vector2(58,y),Color("9da5ae"),2)
	var hits := {"back": Rect2(20,664,200,48), "growth":Rect2(290,664,250,48), "go":Rect2(915,666,337,46)}
	var loc: bool = UI.Loc.on()   # 外文：先译再量，名字 / 小标缩进自己的格子（docs/276 §16.7）
	var nf0: Array = [font, 29]
	var nf1: Array = [font, 27]
	var nx := 106   # 选中那条的名字从哪里起
	if loc:
		var names: Array = D.DIFF_PRESETS.map(func(p): return p.name)
		nf0 = name_fit(font, names, 29, 136.0)
		if nf0[1] < 25:   # 名字长：往左让到数字旁边，字能大一点
			nx = 92
			nf0 = name_fit(font, names, 29, 152.0)
		nf1 = name_fit(font, names, 27, 152.0)
	for i in D.DIFF_PRESETS.size():
		var y := 251 + i*135
		var active := i == tier
		var unavailable := i > Cfg.diff_unlocked
		hits["tier%d" % i] = Rect2(20,y-35,230,110)
		if active:
			rect(host,Rect2(20,y-35,230,110),INK)
			rect(host,Rect2(20,y-35,4,110),tier_col(i))
			text(host,font,38,y-17,"%02d" % (i+1),40,tier_col(i))
			text(host,nf0[0],nx,y-13 + (29 - int(nf0[1])) / 2,D.diff_name(i),nf0[1])
			text(host,font,nx + 2,y+26,D.diff_en(i),11,tier_col(i))
		else:
			rect(host,Rect2(51,y-4,14,14),Color("887177") if unavailable else mark_col())
			text(host,nf1[0],90,y-18 + (27 - int(nf1[1])) / 2,D.diff_name(i),nf1[1],Color("5c616a"))
			text(host,font,92,y+20,D.diff_en(i),10,Color("7c828b"))
		if unavailable:
			for stripe in 5:
				host.draw_line(Vector2(214+stripe*6,y-26),Vector2(202+stripe*6,y-14),Color(0.55,0.57,0.6,0.3),1)
			if loc and active:
				# 选中的一档有黑框：手机上折两行会压到英文名、伸出框底。只写一行，放不下往左借数字下面的空地，再换窄体（docs/276 §16.7）
				var ls: String = UI.Loc.s("LOCKED / 通关%s" % D.diff_name(i-1))
				var lf := UI.word_fit(font, ls, PHONE_MIN_FS if Cfg.phone_ui() else 11, 208.0, 13 if Cfg.phone_ui() else 10)
				host.draw_string(lf[0], Vector2(minf(94.0, 246.0 - lf[2]), y + 48 + lf[1]), ls, HORIZONTAL_ALIGNMENT_LEFT, -1, lf[1], MUTED)
			elif loc:
				text_rows(host,font,94,y+50,"LOCKED / 通关%s" % D.diff_name(i-1),11,Color("5c616a"),150)
			else:
				text(host,font,94,y+48,"LOCKED / 通关%s" % D.diff_name(i-1),11,MUTED if active else Color("5c616a"))
	text(host,font,32,617,Pad.hint("↑ ↓  选择档位", "十字键  选择档位", "点击档位切换"),13,Color("5c616a"))
	text(host,font,302,82,"%02d" % (tier+1),17,col)
	text(host,font,346,77,D.diff_name(tier),33)
	text(host,font,304,130,D.diff_en(tier)+" / OPERATION CONDITIONS",11,MUTED)
	text(host,font,738,66,"%02d" % (tier+1),88,Color("2b3542"))
	rule(host,169,302,865)
	var labs: Array = ocean.labels() if ocean.has_method("labels") else ["海域剖面", ["海面 / SURFACE","深水 / DEEP WATER","海渊 / ABYSS"]]
	text(host,font,305,188,labs[0],11,MUTED)
	var dx := 688.0   # 深浅标签：外文长，右端对齐剖面图右边（docs/276 §16.7）
	if loc:
		dx = minf(dx, 865.0 - font.get_string_size(UI.Loc.s(labs[1][tier]), HORIZONTAL_ALIGNMENT_LEFT, -1, PHONE_MIN_FS if Cfg.phone_ui() else 10).x)
	text(host,font,dx,188,labs[1][tier],10,MUTED)
	host.draw_set_transform(offset+Vector2(302,218)*k,0,Vector2(k*2,k*2))
	ocean.draw(host,tier,depth,0.0 if Cfg.reduce_motion else clock,change,col)
	host.draw_set_transform(offset,0,Vector2(k,k))
	var hint: String = "通关「%s」后解锁" % D.diff_name(tier-1) if locked else ["没有额外规则。","通关「%s」后解锁%s" % [D.diff_name(1), D.diff_name(2)],preload("res://scripts/core/theme_text.gd").t("diff.hint2", "Boss 在场时大群照常来袭。")][tier]
	text(host,font,305,562,hint,15,MUTED)
	if loc:
		text_rows(host,font,305,602,"结算系数",13,MUTED,98)
	else:
		text(host,font,305,602,"结算系数",13,MUTED)
	text(host,font,410,586,"×%.2f" % float(preset.factor),29,col)
	if loc:
		text_rows(host,font,628,600,"最高评级",13,MUTED,108)
	else:
		text(host,font,628,602,"最高评级",13,MUTED)
	text(host,font,743,586,["S","SS","SSS"][tier],29)
	if loc:
		text_rows(host,font,628,628,"无人倒地且 %d:%02d 内通关" % [int(Settle.GRADE_FAST) / 60, int(Settle.GRADE_FAST) % 60],11,Color("5c616a"),266,1)
	else:
		text(host,font,628,628,"无人倒地且 %d:%02d 内通关" % [int(Settle.GRADE_FAST) / 60, int(Settle.GRADE_FAST) % 60],11,Color("5c616a"))
	rect(host,Rect2(902,48,378,606),Color("1b2029"))
	rect(host,Rect2(902,48,4,107),col)
	text(host,font,935,81,"行动条件",27)
	text(host,font,937,128,"CONDITIONS / ALL",11,MUTED)
	rule(host,169,935,1244)
	if rules.is_empty():
		text(host,font,936,202,"没有额外规则。",21)
		text(host,font,936,250,"标准作战条件",14,MUTED)
	elif loc:   # 外文长：一条折两行，整栏取都排得下的最大一档
		_rules_loc(host,font)
	else:
		var gap := minf(28.0,365.0 / rules.size())
		for i in rules.size():
			text(host,font,936,184+i*gap,str(rules[i]),14 if gap >= 23 else 13,MUTED,310)
	rule(host,565,935,1244)
	text(host,font,936,590,"本档通关",16,MUTED)
	var best: Dictionary = Cfg.diff_best.get(str(tier),{})
	text(host,font,1130,576,"%d" % int(best.get("wins",0)),39)
	# 「次」紧跟数字、底边对齐（11-01 巡检二轮：原先固定在 x 1200，离数字一大截且低半格）
	text(host,font,1130 + font.get_string_size("%d" % int(best.get("wins",0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 39).x + 8,600,"次",16,MUTED)
	rect(host,Rect2(0,654,1280,66),INK)
	rule(host,654,28,1252)
	# 手机（docs/213 P12）：「返回」「认知塑造」与「确认难度」同款按钮（底板 + 细边、字居中），确认条不画「›」（15 号看着像逗号）
	var ph_ft: bool = Cfg.phone_ui()
	if ph_ft:
		for bk in [["back", "返回", MUTED], ["growth", "认知塑造", WHITE]]:
			var br: Rect2 = (hits[bk[0]] as Rect2).grow(-3)
			rect(host, br, Color("1b2029"))
			host.draw_rect(br, Color(1, 1, 1, 0.3), false, 1.0)
			var bw: float = font.get_string_size(UI.Loc.s(bk[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, PHONE_MIN_FS + 3).x
			text(host, font, br.position.x + (br.size.x - bw) / 2.0, br.get_center().y - (PHONE_MIN_FS + 3) * 0.62, bk[1], PHONE_MIN_FS + 3, bk[2])
	else:
		text(host,font,31,680,"返回",17,MUTED)   # 10-31 TA H7：键名不夹在按钮文字里
	if not ph_ft:
		text(host,font,304,678,"认知塑造",19)
	var kx := [78.0, 392.0]   # 键名牌：外文按钮字长，跟在字后面
	if loc and not ph_ft:
		kx = [maxf(78.0, 41.0 + font.get_string_size(UI.Loc.s("返回"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x), maxf(392.0, 314.0 + font.get_string_size(UI.Loc.s("认知塑造"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)]
	UI.btn_key(host,font,Rect2(kx[0],679,48,24),"" if Pad.using else "ESC", MUTED, 10, 0.0)
	UI.btn_key(host,font,Rect2(kx[1],679,40,24),"" if Pad.using else "X", MUTED, 10, 0.0)
	rect(host,hits.go,Color("39414e") if locked else tier_col(0))
	text(host,font,942,676,"未解锁" if locked else "确认难度",22,MUTED if locked else INK)
	if not ph_ft:
		text(host,font,1196,684,"›",14,MUTED if locked else INK)
	UI.btn_key(host,font,Rect2(1142,679,48,24),"" if Pad.using else "ENTER", MUTED if locked else INK, 10, 0.0)   # 10-31 TA H7：键名进按键牌
	host.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	host.diff_rects.clear()
	for key in hits:
		var r: Rect2 = hits[key]
		host.diff_rects[key] = Rect2(offset+r.position*k,r.size*k)

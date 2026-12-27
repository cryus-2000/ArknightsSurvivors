extends Node
## 外文的字体粗细和演练页选项（docs/276 §16.9），电脑和手机（--touch）各跑一遍：
##   godot --headless --path game res://tests/l10n_fonts_test.tscn -- [--touch]
##   ① 补字的粗细：手机的界面字体是 Medium，ui_fallback / ui_ja / ui_ko 是 Bold，日 / 韩文一行里共用的汉字细、假名和谚文粗。
##      译文里每个字找到画它的字体（句柄里第一个有这个字的），手机上补字的加粗量 = 主字体的加粗量 − 0.35；电脑上和原来一样。
##      普通字、压缩字（UI.cond）、窄体（UI.slim）都看；语言当场换一圈，压缩字用开头拿到的那个对象看（页面会一直拿着它）。
##      中文画面不许变：ui_fallback 补的字在中文下不调；语言行「한국어」在手机上跟着变细。
##      手机进局时清字形缓存（Cfg.slim_fonts(true)），日 / 韩文补字也要清掉，清完粗细照旧。
##   ② Boss 演练页五行，每个选项都选一遍，缩完以后放得下，不会画成「…」。手机的界面字体宽，电脑上放得下的手机上不一定。
## 全部通过打印 "L10N FONTS failures=0"。
const UI = preload("res://scripts/ui.gd")
const Loc = preload("res://scripts/core/loc.gd")
const Menu = preload("res://scripts/screens/boss_trial_menu.gd")
const THIN := -0.35
const PX := 14
var ts := TextServerManager.get_primary_interface()
var phone := false
var n := 0
var fails := 0
var font: Font
var fb: Font
var held := {}   # 开头拿到的压缩字，换语言以后还是同一个对象


func ok(cond: bool, what: String) -> void:
	n += 1
	if not cond:
		fails += 1
		printerr("FAIL: L10N FONTS " + what)


func _ready() -> void:
	run.call_deferred()


## 译表里 lang 那一列用到的字；中文没有这一列，拿补字字体里的全部字
func chars_of(lang: String) -> String:
	var has := {}
	if lang == "zh":
		for ch in (fb as FontFile).get_supported_chars():
			has[ch] = true
	else:
		for f in DirAccess.get_files_at("res://l10n"):
			if f.ends_with(".csv"):
				var csv := FileAccess.open("res://l10n/" + f, FileAccess.READ)
				var col := csv.get_csv_line().find(lang)
				while not csv.eof_reached():
					var row := csv.get_csv_line()
					if row.size() > col:
						for ch in row[col]:
							has[ch] = true
	for ch in "한국어":
		has[ch] = true
	return "".join(PackedStringArray(has.keys().filter(func(c): return c.unicode_at(0) > 32)))


## kind 的主字体加粗 main；补字该有的加粗量按上面的规则算
func weigh(tag: String, kind: String, f: Font, main: float, chars: String) -> void:
	var rids := f.get_rids()
	ok(absf(ts.font_get_embolden(rids[0]) - main) < 0.01, "%s %s：主字体加粗 %.2f，应为 %.2f" % [tag, kind, ts.font_get_embolden(rids[0]), main])
	var bad := {}
	var gap := {}
	var seen := 0
	var sp: Vector2i = UI._slim_sp(PX)
	for ch in chars:
		for i in rids.size():
			if not ts.font_has_char(rids[i], ch.unicode_at(0)):
				continue
			if i > 0:
				seen += 1
				var thin: bool = phone and (Loc.on() or not fb.has_char(ch.unicode_at(0)) or "한국어".contains(ch))
				var want := main + THIN if thin else (0.35 if kind == "窄体" else 0.0)
				var got := ts.font_get_embolden(rids[i])
				if absf(got - want) > 0.01:
					var k := "加粗 %.2f，应为 %.2f：" % [got, want]
					bad[k] = str(bad.get(k, "")) + ch
				if kind == "窄体" and ts.font_get_spacing(rids[i], TextServer.SPACING_GLYPH) != -sp.y:
					gap[ch] = ts.font_get_spacing(rids[i], TextServer.SPACING_GLYPH)
			break
	ok(seen >= 3, "%s %s：只找到 %d 个由补字字体画的字（取法失灵）" % [tag, kind, seen])
	for k in bad:
		ok(false, "%s %s：%d 个字%s%s" % [tag, kind, bad[k].length(), k, bad[k].left(16)])
	ok(gap.is_empty(), "%s %s：%d 个补字的字距不是 %d：%s" % [tag, kind, gap.size(), -sp.y, str(gap).left(60)])


func weights(step: String) -> void:
	var tag := "%s·%s（%s）" % ["手机" if phone else "电脑", Loc.lang, step]
	var chars := chars_of(Loc.lang)
	weigh(tag, "普通字", font, 0.0, chars)
	for it in held:
		weigh(tag, "压缩字" + ("（斜）" if it else ""), held[it], 0.35, chars)
		ok(UI.cond(font, it) == held[it], tag + " 压缩字换了对象，页面手里的还是旧的")
	if Loc.on():
		weigh(tag, "窄体", UI.slim(font, PX), 0.35, chars)


## 清字形缓存：先按几个字号量一遍，清完一个字号都不剩
func clear_cache(lg: String) -> void:
	var ff: FontFile = load("res://l10n/ui_%s.otf" % lg)
	var sizes := func() -> int:
		var k := 0
		for ci in ff.get_cache_count():
			k += ff.get_size_cache_list(ci).size()
		return k
	for px in [13, 22, 33]:
		font.get_string_size(chars_of(lg).left(600), HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	ok(sizes.call() >= 3, "%s：清之前只有 %d 个字号（取法失灵）" % [lg, sizes.call()])
	Cfg.slim_fonts(true)
	ok(sizes.call() == 0, "%s：清字形缓存以后 ui_%s.otf 还留着 %d 个字号" % [lg, lg, sizes.call()])


## 演练页五行：每个选项选一遍，缩完以后的字宽和选项框里能用的宽（算法同 boss_trial_menu._fit_pick）
func drill(menu) -> void:
	menu.open()
	for i in 3:
		await get_tree().process_frame
	var seen := 0
	for row in menu.picks.size():
		var p: OptionButton = menu.picks[row]
		var ar: Texture2D = p.get_theme_icon("arrow")
		var room: float = p.size.x - 26.0 - ((ar.get_width() + p.get_theme_constant("h_separation")) if ar != null else 0)
		var was := p.selected
		for k in p.item_count:
			p.select(k)
			menu._fit_pick(p)
			var s: String = p.tr(p.get_item_text(k))
			var px := p.get_theme_font_size("font_size")
			var w: float = p.get_theme_font("font").get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			seen += 1
			ok(room > 100.0 and w <= room, "%s·%s 演练页第 %d 行放不下，画成「…」：%s 号字宽 %.0f，能用 %.0f：%s" % ["手机" if phone else "电脑", Loc.lang, row + 1, px, w, room, s])
		p.select(was)
		menu._fit_pick(p)
	ok(menu.picks.size() == 5 and seen > 30, "演练页只量到 %d 行 %d 项（取法失灵）" % [menu.picks.size(), seen])


func run() -> void:
	phone = Cfg.touch_device()
	font = load("res://fonts/ui.ttf")
	fb = load("res://fonts/ui_fallback.otf").duplicate()   # 拿一份没挂别的字体的，只看它自己有哪些字
	(fb as FontFile).fallbacks = []
	(fb as FontFile).allow_system_fallback = false
	for it in [false, true]:
		held[it] = UI.cond(font, it)
	Loc.setup("zh")
	Loc._l10n_font("ko")   # 设置页在每种语言里都先挂韩文补字（语言行的「한국어」）
	weights("开着设置页")
	for lg in ["ko", "ja", "zh", "en", "ja", "ko"]:   # 设置里当场换语言
		Loc.setup(lg)
		weights("当场换过来")
	for lg in ["ja", "ko"]:
		Loc.setup(lg)
		clear_cache(lg)
		weights("清过字形缓存")
	Loc.setup("zh")
	var menu := Menu.new()
	add_child(menu)
	for lg in ["en", "ja", "ko"]:
		Loc.setup(lg)
		await drill(menu)
	menu.queue_free()
	Loc.setup("zh")
	print("L10N FONTS failures=%d checks=%d" % [fails, n])
	get_tree().quit(1 if fails else 0)

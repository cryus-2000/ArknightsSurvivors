extends Node
## 界面冒烟（docs/126 R6）：把玩家会走过的每一屏打开 → 等若干帧（真的画）→ 关闭，进出两遍：
##   godot --headless --path game res://tests/ui_smoke_test.tscn -- --regression --balance --seed=1 --op=skadi --squad=kaltsit
## 检查四件事：
##   ① 无脚本错误：本测试自己不判，由 tools/check.py 的 check_scene 扫输出里的 SCRIPT ERROR / 解析错误（和其余场景回归同口径）；
##   ② 无缺图：Art._cache 里值为 null 的键就是「请求过但没找到」的贴图（Art.tex 缺图时存 null）。每屏打开前后各取一份，新增的 null 键记为这一屏的缺图；
##      允许名单 OPTIONAL_PREFIX 里的是有程序画法回退的可选特效图（art.gd 注释写明「缺图回退」），其余新增缺图一律失败；
##   ③ 进出不留残余：第一遍之后各屏关闭后的节点数记成基线，第二遍同屏关闭后节点数不得再涨（容差 3），否则是每开一次就泄漏节点；
##   ④ 外文（--lang=en / ja / ko）的字体（docs/276 §16.9）：每屏打开后，界面脚本手里的字体不靠系统字体也有译文里的全部字。
##      电脑上缺的字由系统字体补，截图看不出来；网页版没有系统字体，缺的字画成方框。日 / 韩文的衬线标题要换成界面字体，Boss 演练五行要对齐。
## 覆盖：标题页（选人 / 难度 / 图鉴 / 寻访 / 认知塑造 / 蚀刻章 / 设置 / 操作说明 / 致谢 / Boss 演练）；局内（HUD / 暂停 / 暂停里的设置 / 属性面板 / 胜利结算 / 作战记录 / 对局记录 / 失败结算）。
## 没覆盖（明确跳过，见汇报）：标题·寻访（带任何测试参数时 Roster 名册未启用，open_browse 返回 false，运行时打印「跳过」）；标题 → 局内的真实换场景（change_scene 会杀掉本测试）；结算页上的寻访（headless 里依赖局外存档状态）；
##   手机触屏版式（有 touch_layout / cam_resize_touch / op_select 等专项）；音频（--audio-driver Dummy / 静音）。
## 全部通过打印 "UI SMOKE failures=0"。
const Art = preload("res://scripts/art.gd")
const RS = preload("res://scripts/run/run_stats.gd")
const Loc = preload("res://scripts/core/loc.gd")
## 有程序回退的可选特效图 / 占位前缀（不算缺图）
const OPTIONAL_PREFIX := ["fx_", "ui_opt_"]
## 假数据造成的缺图：RS.fake_raw() 里的假藏品 id 999（结算页按它找图标），不是真缺图
const FAKE_DATA := ["relic_999"]
const FRAMES := 8
## 不查字体的脚本：切换主题页还没有入口，也没译（docs/276 §16.9）
const FONT_SKIP := ["theme_pick_view.gd"]
## 自带字体里没有、也不会画给玩家看的字：开发用的报错里那个图标
const CHAR_SKIP := "📝"
var title: Control
var game: Node
var n := 0
var fails := 0
var base_nodes := {}
var missing_all := {}
var need := ""   # 当前外文的译文用到的全部字
var font_told := {}   # 报过的字体问题：页面都在场景树里，每屏都会再碰到


func ok(cond: bool, what: String) -> void:
	n += 1
	if not cond:
		fails += 1
		printerr("FAIL: UI SMOKE " + what)


func frames(k := FRAMES) -> void:
	for i in k:
		await get_tree().process_frame


func nulls() -> Dictionary:
	var out := {}
	for k in Art._cache:
		if Art._cache[k] == null:
			out[k] = true
	return out


func is_optional(name: String) -> bool:
	if name in FAKE_DATA:
		return true
	for p in OPTIONAL_PREFIX:
		if name.begins_with(p):
			return true
	return false


## 译表里当前语言那一列用到的全部字
func load_need() -> void:
	var has := {}
	for f in DirAccess.get_files_at("res://l10n"):
		if not f.ends_with(".csv"):
			continue
		var csv := FileAccess.open("res://l10n/" + f, FileAccess.READ)
		var col := csv.get_csv_line().find(Loc.lang)
		while not csv.eof_reached():
			var row := csv.get_csv_line()
			if row.size() > col:
				for ch in row[col]:
					has[ch] = true
	for ch in has:
		if ch.unicode_at(0) > 32 and ch != "\u3000" and not CHAR_SKIP.contains(ch):
			need += ch
	ok(need.length() > 90, "译表里只取到 %d 个字（取法失灵）" % need.length())


## 把 v 里的字体收进 out（{字体: 在哪个变量里}）：脚本变量、小字典 / 数组，还有界面脚本手里的 RefCounted 对象（选卡、结算这些）
func find_fonts(v, who: String, depth: int, out: Dictionary, seen: Dictionary) -> void:
	if typeof(v) == TYPE_OBJECT and not is_instance_valid(v):
		return
	if v is Font:
		if not out.has(v):
			out[v] = who
	elif v is Dictionary or v is Array:
		if depth < 3 and v.size() < 60:
			for x in (v.values() if v is Dictionary else v):
				find_fonts(x, who, depth + 1, out, seen)
	elif v is Object and v.get_script() != null and not seen.has(v.get_instance_id()):
		if depth > 0 and not v is RefCounted:
			return   # 节点从场景树里走，不从变量里走
		seen[v.get_instance_id()] = true
		var nm: String = str(v.get_script().resource_path).get_file()
		if nm in FONT_SKIP:
			return
		for p in v.get_script().get_script_property_list():
			if p.type in [TYPE_OBJECT, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_NIL]:
				find_fonts(v.get(p.name), nm + "." + str(p.name), depth + 1, out, seen)


func fonts_check(tag: String) -> void:
	if need == "":
		load_need()
	var fonts := {}
	var seen := {}
	var todo: Array[Node] = [get_tree().root]
	while not todo.is_empty():
		var nd: Node = todo.pop_back()
		find_fonts(nd, nd.name, 0, fonts, seen)
		if nd is Label or nd is Button or nd is LineEdit:
			find_fonts((nd as Control).get_theme_font("font"), "控件 " + nd.get_class(), 0, fonts, seen)
		todo.append_array(nd.get_children(true))
	var ui = load("res://scripts/ui.gd")
	for k in ["_heavy", "_latin", "_cond", "_cond_italic", "_slims"]:   # 静态变量不在属性表里
		find_fonts(ui.get(k), "ui.gd." + k, 0, fonts, seen)
	ok(not fonts.is_empty(), tag + "：一个字体也没找到（取法失灵）")
	var bad := []
	for f in fonts:
		var miss := ""
		for ch in need:   # has_char 只看字体自己和挂在后面的备用字体，不算系统字体
			if not f.has_char(ch.unicode_at(0)):
				miss += ch
		if miss != "":
			bad.append("%s（%s）缺 %d 字 %s" % [fonts[f], f.resource_path.get_file(), miss.length(), miss.left(12)])
		if (Loc.ja() or Loc.ko()) and f.resource_path.get_file() == "serif.ttf":
			bad.append("%s 是衬线字体，没有假名和谚文，一行标题会拼成两种字" % fonts[f])
	bad = bad.filter(func(x): return not font_told.has(x))
	for x in bad:
		font_told[x] = true
	ok(bad.is_empty(), "%s：%d 个字体不行：%s" % [tag, bad.size(), "；".join(bad)])


## 一屏：打开 → 等帧 → 检查开着 → 关闭 → 等帧 → 检查关了；pass_i = 0 记节点基线，1 比对
func screen(tag: String, pass_i: int, open_c: Callable, is_open_c: Callable, close_c: Callable) -> void:
	var m0 := nulls()
	open_c.call()
	await frames()
	ok(bool(is_open_c.call()), tag + "：打开后是开着的")
	var m1 := nulls()
	for k in m1:
		if not m0.has(k):
			missing_all[tag + " / " + k] = true
			if not is_optional(k):
				ok(false, "%s：缺图 %s（Art.tex 找不到）" % [tag, k])
	if pass_i == 0 and Loc.on():
		fonts_check(tag)
	close_c.call()
	await frames()
	ok(not bool(is_open_c.call()), tag + "：关闭后是关着的")
	var cnt: int = get_tree().get_node_count()
	if pass_i == 0:
		base_nodes[tag] = cnt
	else:
		ok(cnt <= int(base_nodes.get(tag, cnt)) + 3, "%s：第二遍关闭后节点数 %d 超过第一遍 %d（每开一次泄漏节点？）" % [tag, cnt, int(base_nodes.get(tag, cnt))])


func _ready() -> void:
	call_deferred("run")


func run() -> void:
	await title_part()
	await game_part()
	var names: Array = missing_all.keys()
	names.sort()
	if not names.is_empty():
		print("UI SMOKE 可选缺图（有回退，不算失败）/ 已计失败的缺图：", ", ".join(PackedStringArray(names)))
	print("%d checks, %d failed" % [n, fails])
	print("UI SMOKE failures=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func title_part() -> void:
	title = load("res://main.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	title.intro = title.INTRO_LEN
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	title.position = Vector2.ZERO
	title.size = Vector2(1280, 720)
	await frames(4)
	var entries: Array = [
		["标题·选人", func(): title._open_op_pick(false), func(): return title.op_pick, func(): title.op_pick = false],
		["标题·难度", func(): title.diff_pick = true, func(): return title.diff_pick, func(): title.diff_pick = false],
		["标题·图鉴", func(): title.gallery.open(), func(): return title.gallery.visible, func(): title.gallery.close()],
		["标题·认知塑造", func(): title.meta_ui.open(), func(): return title.meta_ui.visible, func(): title.meta_ui.close()],
		["标题·蚀刻章", func(): title.medals_ui.open(), func(): return title.medals_ui.visible, func(): title.medals_ui.close()],
		["标题·设置", func(): title.settings.open(), func(): return title.settings.visible, func(): title.settings.close()],
		["标题·操作说明", func(): title.guide = true, func(): return title.guide, func(): title.guide = false],
		["标题·致谢", func(): title._open_credits(), func(): return title.credits, func(): title.credits = false],
		# 危机合约三屏（docs/425 §10，screens/contract_screen.gd）：主页 / 条目板 / 结算（12-03 合成一页）
		["标题·危机合约主页", func(): title.contract_ui.open("hub"), func(): return title.contract_ui.visible, func(): title.contract_ui.close()],
		["标题·危机合约条目板", func(): title.contract_ui.open("board"), func(): return title.contract_ui.visible, func(): title.contract_ui.close()],
		["标题·危机合约结算", func(): title.contract_ui.open("res", title._cc_demo_result()), func(): return title.contract_ui.visible, func(): title.contract_ui.close()],
	]
	if preload("res://scripts/core/roster.gd").active():
		entries.append(["标题·寻访", func(): title.hunt_ui.open(), func(): return title.hunt_ui.visible, func(): title.hunt_ui.hh.open = false])
	else:
		print("UI SMOKE 跳过：标题·寻访（带测试参数时 Roster 名册未启用，open_browse 直接返回 false）")
	if Cfg.can_boss_trial():
		entries.append(["标题·Boss 演练", func(): title.boss_trial.open(), func(): return title.boss_trial.visible, func(): title.boss_trial.close()])
	else:
		print("UI SMOKE 跳过：标题·Boss 演练（Cfg.can_boss_trial() 为假，本机存档未解锁）")
	for pass_i in 2:
		for e in entries:
			await screen(e[0], pass_i, e[1], e[2], e[3])
	if Cfg.can_boss_trial():   # 五行的选项框左边要对齐：外文有的名称比中文的 96 宽
		title.boss_trial.open()
		await frames()
		var xs := {}
		for p in title.boss_trial.picks:
			xs[roundi(p.global_position.x)] = true
		ok(title.boss_trial.picks.size() == 5 and xs.size() == 1, "标题·Boss 演练：%d 行选项框的左边不在一条线上：%s" % [title.boss_trial.picks.size(), xs.keys()])
		title.boss_trial.close()
	title.queue_free()
	await frames(3)


func game_part() -> void:
	game = load("res://game.tscn").instantiate()
	add_child(game)
	await frames(3)
	var g = game
	g.headless_batch = false   # 无头批跑默认不画世界 / HUD；冒烟要真的走一遍绘制
	g.set_process(false)       # 状态手动摆，帧由本测试驱动 _process 以外的绘制
	var S = g.S
	var fake := RS.model(RS.fake_raw())
	var entries: Array = [
		["局内·HUD", func(): g.state = S.PLAY, func(): return g.state == S.PLAY, func(): g.state = S.PAUSE],
		["局内·暂停", func(): g.state = S.PAUSE, func(): return g.state == S.PAUSE, func(): g.state = S.PLAY],
		["局内·属性面板", func(): g.state = S.STATS, func(): return g.state == S.STATS, func(): g.state = S.PLAY],
		["局内·暂停里的设置", func(): g.state = S.PAUSE; g.settings.open(), func(): return g.settings.visible, func(): g.settings.close(); g.state = S.PLAY],
		["结算·胜利", func(): g.state = S.WIN; g.state_age = 3.0; g.settlement.set_model(fake), func(): return g.state == S.WIN, func(): g.state = S.PLAY],
		["结算·作战记录", func(): g.state = S.WIN; g.state_age = 3.0; g.run_stats.show_model(fake), func(): return g.run_stats.open, func(): g.run_stats.close(); g.state = S.PLAY],
		["结算·对局记录", func(): g.state = S.WIN; g.state_age = 3.0; g.run_log.open_log(), func(): return g.run_log.open, func(): g.run_log.close(); g.state = S.PLAY],
		["结算·失败", func(): g.state = S.DEAD; g.state_age = 3.0; g.settlement.set_model(fake), func(): return g.state == S.DEAD, func(): g.state = S.PLAY],
	]
	g.set_process(true)
	for pass_i in 2:
		for e in entries:
			await screen(e[0], pass_i, e[1], e[2], e[3])
	g.queue_free()
	await frames(2)

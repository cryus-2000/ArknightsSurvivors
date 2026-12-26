extends Node
## 本地化快检（docs/276 §10）：
##   ① 英文模式：原文键 / 路径键 / 模板（填过数的句子）/ 短版查得到；查不到原样返回中文，不出空串、不出裸 key；
##   ② 20 名干员 load_def 后：说明类长文本换成英文且没有残留 {$…} 占位；名字（ID）仍是中文，显示时 Loc.s 能译；
##   ③ 切回中文：load_def 与 Loc.s 都是原文，和不接本地化时一字不差；
##   ④ 危机合约（docs/276 §15）：条目、界面句子、强化个体、Boss 称号三语都有本语言的译文（漏了日 / 韩文会退成英文，也算没译），
##      数字不丢，条目名和说明框放得下；
##   ⑤ 存图（docs/276 §16.8）：提示里写的文件夹就是 share_toy.gd 建的那个，外文界面下文件夹名和文件名没有汉字；
##      单独一个「Boss」当标签时，日韩文写 ボス / 보스；
##   ⑥ 开局指南的触屏说法（docs/276 §16.9）：要换掉的键盘写法在译文里找得到。找不到就换不上，手机上照样写键盘按键；
##   ⑦ 图鉴技能说明（docs/276 §16.9）：几段译文拼起来，句尾没有连着两个句号；
##   ⑧ 对局记录和结算（docs/276 §16.9）：Boss 演练的击破 / 倒下 / 退出三种结果分得清；「击倒：某某」说的是谁打倒了我们。
## 全部通过打印 "L10N TEST failures=0"
const Loc = preload("res://scripts/core/loc.gd")
const D = preload("res://scripts/data.gd")
const Character = preload("res://scripts/characters/character.gd")
const UI_S = preload("res://scripts/ui.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const CU = preload("res://scripts/screens/contract_ui.gd")
const ContractScreen = preload("res://scripts/screens/contract_screen.gd")
const Bossbar = preload("res://scripts/screens/hud_bossbar.gd")
const ShareToy = preload("res://scripts/screens/share_toy.gd")
const Intro = preload("res://scripts/screens/intro.gd")
const Gallery = preload("res://scripts/gallery.gd")
const RunLog = preload("res://scripts/screens/run_log_screen.gd")
const SettleBase = preload("res://scripts/screens/settle/settle_base.gd")

var n := 0
var fails := 0


## 日服官方技能名与中文同形（查表结果本来就等于原文），不算「没译」：黍 S1（ja_JP skill_table skchr_shu_1「化被草木」）
const JA_SAME_AS_ZH := ["化被草木"]

func ok(cond: bool, what: String) -> void:
	n += 1
	if not cond:
		fails += 1
		printerr("FAIL: L10N " + what)


func _ready() -> void:
	call_deferred("run")


func _has_cjk(t: String) -> bool:
	for ch in t:
		var c := ch.unicode_at(0)
		if c >= 0x4e00 and c <= 0x9fff:
			return true
	return false


func _has_hangul(t: String) -> bool:
	for ch in t:
		var c := ch.unicode_at(0)
		if c >= 0xac00 and c <= 0xd7a3:
			return true
	return false


func _has_kana(t: String) -> bool:
	for ch in t:
		var c := ch.unicode_at(0)
		if c >= 0x3041 and c <= 0x30ff:
			return true
	return false


## 当前外文有没有真译出来：漏了日 / 韩文会退到英文，要看有没有本语言的字
func _own(t: String) -> bool:
	if Loc.ja():
		return _has_kana(t) or _has_cjk(t)
	return not _has_cjk(t) and (not Loc.ko() or _has_hangul(t))


## 脚本里带汉字的句子（注释、打印的行不算），占位填好。%s 填拉丁字母：填「水月」的话译出来自带本语言的字，漏译就看不出来了
func _script_lines(path: String) -> Array:
	var lit := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"|#.*$")
	var log_line := RegEx.create_from_string("^[^#]*\\b(print|prints|printerr|push_warning|push_error|assert)\\(")
	var out := []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if log_line.search(line) != null:
			continue
		for m in lit.search_all(line):
			var z := m.get_string(1).c_unescape().replace("%s", "Q").replace("%d", "37")
			if _has_cjk(z) and not out.has(z):
				out.append(z)
	return out


## 危机合约写在别的脚本里的句子（title.gd、title_jelly_menu.gd、hud_bars.gd、run_stats.gd），拼数字的照实际会出现的样子填好。
## 合约界面自己的句子从 contract_screen.gd 里现取，条目 / 组名 / 行动名从 contract_data.gd 取，都不手抄
const CC_LINES := ["危机合约在通关一次常规难度后开放", "危机合约", "最高等级", "通关常规后开放",
	"限时击破 · 剩余 2:59", "限时击破", "最终 Boss 登场后 3:00 内未击破"]
## 同一个中文在别处另有意思、或没有汉字查不了表的，用路径键（Loc.k）
const CC_KEYS := ["contract.count", "contract.close", "contract.permanent", "contract.boss", "contract.menu"]
## 日文：译文和原文同形；没有假名也没有汉字（日服就写 Dr.）
const CC_JA_SAME := ["源石残留"]
const CC_JA_LATIN := ["博"]

func _contract_check(tag: String) -> void:
	# 先看 CSV 本身有没有空格子：整列没填时 Godot 导入会跳过这门语言、留着旧的 .translation，只查译表看不出来
	var csv := FileAccess.open("res://l10n/contract.csv", FileAccess.READ)
	var col := csv.get_csv_line().find(Loc.lang)
	var blank := []
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size() > col and row[0] != "" and row[col].strip_edges() == "":
			blank.append(row[0])
	ok(col > 0 and blank.is_empty(), "%s contract.csv 有 %d 行没填：%s" % [tag, blank.size(), "、".join(blank.slice(0, 4))])
	var zhs: Array = _script_lines("res://scripts/screens/contract_screen.gd")
	ok(zhs.size() >= 60, "%s合约界面脚本里只取到 %d 句（取字规则失灵）" % [tag, zhs.size()])
	zhs.append_array(CC_LINES)
	for g in CD.GROUPS:
		if _has_cjk(g):
			zhs.append(g)
	for th in CD.THEMES:
		zhs.append_array([CD.THEMES[th].name, CD.THEMES[th].op])
		for e in CD.entries(th) + CD.SHELVED:
			zhs.append_array([e.name, e.short])
			zhs.append_array(e.fx)
	for id in D.ENEMIES:   # 图鉴、血条、结算都拿中文原文查，不走 enemy.* 路径键
		var full := str(D.ENEMIES[id].name)
		if str(id).ends_with("_adv"):
			zhs.append_array([full, str(D.ENEMIES[id].gallery)])
		var title: String = Bossbar.split_name(full)[1]
		if title != "":
			zhs.append(title)
	var num := RegEx.create_from_string("[0-9]+")
	var bad := []
	for z in zhs:
		var t := Loc.s(z)
		var own := _own(t) or (Loc.ja() and CC_JA_LATIN.has(z))
		if (t == z and not (Loc.ja() and CC_JA_SAME.has(z))) or not own or t.contains("%d") or t.contains("%s") or t.count("Q") != z.count("Q"):
			bad.append("%s → %s" % [z, t])
			continue
		var left: Array = num.search_all(t).map(func(m): return m.get_string())
		for m in num.search_all(z):
			if not left.has(m.get_string()):
				bad.append("数字 %s 丢了：%s → %s" % [m.get_string(), z, t])
			left.erase(m.get_string())
	ok(bad.is_empty(), "%s合约文字 %d 条里有 %d 条没译好：%s" % [tag, zhs.size(), bad.size(), "；".join(bad.slice(0, 4))])
	for key in CC_KEYS:
		var t := Loc.k(key, "")
		ok(t != "" and _own(t) and (key != "contract.count" or t.contains("%d")), "%s路径键 %s → %s" % [tag, key, t])
	# 条目名 82 宽：12 号一行或两行放得下；说明框 176 × 258：最多缩到 11 号
	var sc = ContractScreen.new()
	sc.font = load("res://fonts/ui.ttf")
	var wide := []
	for th in CD.THEMES:
		for e in CD.entries(th):
			var nm: String = sc._short(e)   # contract.<条目>.short 路径键优先，漏了日 / 韩文会退成英文短名
			if not _own(nm):
				wide.append("%s 的短名没译：%s" % [e.name, nm])
			if CU.line_w(sc.font, nm, 12) > 82.0:
				var ls: Array = UI_S._wrap_lines(sc.font, nm, 12, 82.0)
				if ls.size() != 2 or CU.line_w(sc.font, ls[0], 12) > 82.0 or CU.line_w(sc.font, ls[1], 12) > 82.0:
					wide.append(nm)
			var pf: Array = sc._paras(e.fx, 176.0, 14, 20.0, 10.0, 258.0)
			var h := 0.0
			for ls in pf[2]:
				h += float(pf[1]) * ls.size() + 10.0
			if h > 258.0:
				wide.append("%s 说明 %d 高" % [nm, h])
	sc.free()
	ok(wide.is_empty(), "%s合约条目短名漏译或放不下：%s" % [tag, "；".join(wide)])


## 存战绩图：玩家照着提示去找文件夹，提示里写的要就是建的那个；外文界面下名字里不带汉字
## 另查三个单列的词：寻访页的「继续」（headhunt.next）、队友回来时的「归队」（squad.returned）、标签「Boss」
func _share_check(tag: String) -> void:
	var dir: String = ShareToy.folder()
	var tip := Loc.s("已保存到 图片/方舟幸存者")
	ok(tip.contains("/" + dir) and dir.is_valid_filename() and not (Loc.on() and _has_cjk(dir)), "%s存图提示写「%s」，建的文件夹是「%s」" % [tag, tip, dir])
	for z in ["战绩_%s.png", "方舟幸存者_战绩.png"]:
		var f := Loc.s(z)
		ok(f.replace("%s", "1").is_valid_filename() and f.ends_with(".png") and f.count("%s") == z.count("%s") and _has_cjk(f) != Loc.on(), "%s存图文件名 %s → %s" % [tag, z, f])
	ok(_own(Loc.k("headhunt.next", "")) and Loc.k("headhunt.next", "") != "" if Loc.on() else Loc.k("headhunt.next", "继续") == "继续", "%s路径键 headhunt.next → %s" % [tag, Loc.k("headhunt.next", "")])
	var back := Loc.k("squad.returned", "归队")   # 画的时候还要过一遍 Loc.s，译好的字不能再被换掉
	ok((_own(back) and Loc.k("squad.returned", "") != "" if Loc.on() else back == "归队") and Loc.s(back) == back, "%s路径键 squad.returned → %s" % [tag, back])
	var boss: String = {"ja": "ボス", "ko": "보스"}.get(Loc.lang, "Boss")   # 原文没有汉字，靠 Loc.s 里单列的一条
	ok(Loc.s("Boss") == boss and Loc.s("锁定 Boss").contains(boss), "%s标签 Boss → %s，%s" % [tag, Loc.s("Boss"), Loc.s("锁定 Boss")])


## 开局指南的触屏版：intro.gd 先查整句的译文，再把 touch_subs 里那段键盘写法的译文换成触屏写法。
## 两处译文差一个词就换不上，所以每段的译文都要原样出现在用到它的那句译文里
func _touch_check(tag: String) -> void:
	var bad := []
	for p in Intro._g().touch_subs:
		var frag := Loc.s(p[0])
		var used := 0
		for pg in Intro.pages():
			for ln in Intro.page_lines(pg, true, false):
				if ln.contains(p[0]):
					used += 1
					var full: String = Loc.hit(ln) if Loc.on() else ln
					if not full.contains(frag):
						bad.append("「%s」里没有「%s」" % [full, frag])
		if used == 0:
			bad.append("没有哪句用到「%s」" % p[0])
	ok(bad.is_empty(), "%s触屏说明有 %d 处换不上：%s" % [tag, bad.size(), "；".join(bad)])


## 图鉴的技能说明是几段译文接起来的：译文自己带句号，拼的时候又补一个，句尾就成了「。。」「..」
func _rows_check(tag: String) -> void:
	var twice := RegEx.create_from_string("[。．][。．.]|(?<!\\.)\\.\\.(?!\\.)|\\.[。．]")   # 省略号「...」不算
	var gal: Control = Gallery.new()
	var bad := []
	var total := 0
	for cid in Character.list_ids():
		for r in gal._skill_rows(Character.load_def(cid)):
			for t in [Loc.s(str(r[7])), Loc.s(str(r[8]))]:
				total += 1 if t != "" else 0
				var hit := twice.search(t)
				if hit != null:
					bad.append("%s %s「…%s」" % [cid, Loc.s(str(r[1])), t.substr(maxi(0, hit.get_start() - 12), 14).replace("\n", " ")])
	gal.free()
	ok(total > 200, "%s图鉴技能说明只取到 %d 段（取法失灵）" % [tag, total])
	ok(bad.is_empty(), "%s图鉴技能说明有 %d 段连着两个句号：%s" % [tag, bad.size(), "；".join(bad.slice(0, 4))])


## 两处战斗结果的写法：
## 对局记录里 Boss 演练那一行，赢、输、退出要一眼分得清（一个词不能包着另一个，像 Defeated 和 Defeat），退出和普通对局写法一样；
## 失败页「击倒：某某」：标签不能和队长像上的「击倒」章同一个词（那是「我们打倒的」），拼好的一行画的时候还要过一遍 Loc.s，不能再被换掉
func _result_check(tag: String) -> void:
	var tail := RegEx.create_from_string("[（(]([^（()）]+)[）)]$")
	var word := {}
	for res in ["win", "dead", "quit"]:
		var line := Loc.s(RunLog.summary({"meta": {"trial": true, "result": res}, "run": {"trial": {"group": ["bishop"]}}}).end)
		var m := tail.search(line)
		word[res] = m.get_string(1) if m != null else ""
		ok(word[res] != "" and (_own(word[res]) if Loc.on() else true), "%s演练记录取不到结果或没译：%s" % [tag, line])
	for a in word:
		for b in word:
			ok(a == b or not str(word[a]).contains(word[b]), "%s演练记录的结果分不清：%s「%s」/ %s「%s」" % [tag, a, word[a], b, word[b]])
	if not Loc.on():
		ok(word == {"win": "击破", "dead": "倒下", "quit": "退出"}, "中文演练记录的结果改了：%s" % word)
		return
	ok(word.quit == Loc.s("中途退出"), "%s演练退出写「%s」，普通对局写「%s」" % [tag, word.quit, Loc.s("中途退出")])
	ok(Loc.s("击倒：").trim_suffix("：").trim_suffix(":") != Loc.s("击倒"), "%s失败页的「击倒：」和队长像上的「击倒」同一个词：%s" % [tag, Loc.s("击倒")])
	var names := [SettleBase.RunStats.killer_name({"name": "限时击破", "env": "limit"}), "未知"]
	ok(names[0] != "限时击破" and _own(names[0]), "%s合约超时的击倒者没译：%s" % [tag, names[0]])
	for id in D.ENEMIES:
		names.append(str(D.ENEMIES[id].name))
	var bad := []
	for z in names:
		var line := Loc.label("击倒：", Loc.s(z))
		if Loc.s(line) != line or not line.ends_with(Loc.s(z)):
			bad.append("%s → %s" % [line, Loc.s(line)])
	ok(bad.is_empty(), "%s失败页「击倒：某某」有 %d 行画的时候又变了：%s" % [tag, bad.size(), "；".join(bad.slice(0, 4))])


func _texts(node, field: String, out: Array) -> void:
	if node is Dictionary:
		for k in node:
			if str(k).begins_with("_"):
				continue
			var v = node[k]
			if v is String:
				if Loc.LONG.has(str(k)):
					out.append([str(k), v])
			else:
				_texts(v, str(k), out)
	elif node is Array:
		for v in node:
			if v is String:
				if Loc.LONG.has(field):
					out.append([field, v])
			else:
				_texts(v, field, out)


func run() -> void:
	var zh_defs := {}
	Loc.setup("zh")
	for cid in Character.list_ids():
		zh_defs[cid] = Character.load_def(cid)
	ok(Loc.s("骨海漂流体") == "骨海漂流体", "中文模式原样返回")
	_share_check("中文")
	_touch_check("中文")
	_rows_check("中文")
	_result_check("中文")

	# 语言锁（B站 Toy 版固定中文，docs/276 §12）：锁住时任何选项都解析成中文；不锁时手动选英文生效
	ok(Loc.resolve("en", true) == "zh" and Loc.resolve("auto", true) == "zh", "语言锁：Toy 版切不到英文")
	ok(Loc.resolve("en", false) == "en" and Loc.resolve("zh", false) == "zh", "不锁时手动选择生效")
	ok(Cfg.lang_locked() == false, "源码运行（build.json 无 lang_lock、不在 Toy 容器）不锁语言")

	Loc.setup("en")
	ok(Loc.s("骨海漂流体") == "Bone Sea Drifter","原文键：敌人名 → %s" % Loc.s("骨海漂流体"))
	ok(Loc.s("跃浪击") == "Wave Strike", "原文键：官方技能名 → %s" % Loc.s("跃浪击"))
	ok(Loc.k("enemy.bone.name", "骨海漂流体") == "Bone Sea Drifter", "路径键")
	ok(Loc.s("二重咏唱 ×3") == "Duetto ×3", "模板 %%d：%s" % Loc.s("二重咏唱 ×3"))
	ok(Loc.short("碎漩狂舞") == "Maelstrom", "短版 → %s" % Loc.short("碎漩狂舞"))
	ok(Loc.short("骨海漂流体") == "Bone Sea Drifter", "没有短版时同 s()")
	ok(Loc.s("这一句表里没有") == "这一句表里没有", "查不到原样返回中文")
	ok(Loc.k("no.such.key", "中文") == "中文", "路径键查不到返回 fallback")
	ok(Loc.s("") == "", "空串")
	ok(Loc.s("HP 120") == "HP 120", "不含中文原样返回")

	var left := 0
	var cjk_left := 0
	var total := 0
	for cid in Character.list_ids():
		var d: Dictionary = Character.load_def(cid)
		var ts: Array = []
		_texts(d, "", ts)
		for t in ts:
			total += 1
			if str(t[1]).contains("{$"):
				left += 1
				printerr("  未填占位 %s.%s：%s" % [cid, t[0], str(t[1]).left(60)])
			if _has_cjk(str(t[1])):
				cjk_left += 1
		var sk: Array = d.get("skills", [])
		if sk.size() > 0:
			var nm: String = str(sk[0].get("name", ""))
			ok(_has_cjk(nm) or nm == "", "%s：技能名是中文 ID（不在读时翻）" % cid)
			ok(not _has_cjk(Loc.s(nm)), "%s：技能名显示时译成英文（%s → %s）" % [cid, nm, Loc.s(nm)])
		ok(zh_defs.has(cid) and str(zh_defs[cid].get("name")) == str(d.get("name")), "%s：干员名 ID 不变" % cid)
	ok(left == 0, "英文说明里残留 {$…} 占位 %d 条" % left)
	print("L10N 干员长文本 %d 条，仍是中文 %d 条（未翻的模块回退中文属正常）" % [total, cjk_left])
	ok(cjk_left * 10 < total, "干员长文本英文覆盖率 ≥ 90%%（仍中文 %d / %d）" % [cjk_left, total])

	_contract_check("英文")
	_share_check("英文")
	_touch_check("英文")
	_rows_check("英文")
	_result_check("英文")

	# 日文（docs/276 §13）：官方名按日服、缺条退英文、说明换日文无残留占位、Toy 锁中文
	ok(Loc.resolve("ja", true) == "zh", "语言锁：Toy 版切不到日文")
	ok(Loc.resolve("ja", false) == "ja", "不锁时手动选日文生效")
	Loc.setup("ja")
	ok(Loc.ja() and Loc.on() and not Loc.en(), "日文模式标志")
	ok(Loc.s("骨海漂流体") == "骨海のワンダラー", "日文原文键：敌人名 → %s" % Loc.s("骨海漂流体"))
	ok(Loc.s("水月") == "ミヅキ", "日文原文键：干员名 → %s" % Loc.s("水月"))
	ok(Loc.k("enemy.bone.name", "骨海漂流体") == "骨海のワンダラー", "日文路径键")
	var duo := Loc.s("二重咏唱 ×3")
	ok(duo != "二重咏唱 ×3" and duo.contains("3"), "日文模板 %%d：%s" % duo)
	ok(Loc.s("这一句表里没有") == "这一句表里没有", "日文查不到原样返回中文")
	ok(Loc.s("中文") == "中文" and Loc.s("日本語") == "日本語", "语言选项名不翻")
	var jleft := 0
	var jkana := 0
	var jtotal := 0
	for cid in Character.list_ids():
		var dj: Dictionary = Character.load_def(cid)
		var tj: Array = []
		_texts(dj, "", tj)
		for t in tj:
			jtotal += 1
			if str(t[1]).contains("{$"):
				jleft += 1
				printerr("  日文未填占位 %s.%s：%s" % [cid, t[0], str(t[1]).left(60)])
			if _has_kana(str(t[1])):
				jkana += 1
		var skj: Array = dj.get("skills", [])
		if skj.size() > 0:
			var nmj: String = str(skj[0].get("name", ""))
			ok(Loc.s(nmj) != nmj or JA_SAME_AS_ZH.has(nmj), "%s：技能名显示时译成日文（%s → %s）" % [cid, nmj, Loc.s(nmj)])
	ok(jleft == 0, "日文说明里残留 {$…} 占位 %d 条" % jleft)
	print("L10N 日文 干员长文本 %d 条，含假名 %d 条" % [jtotal, jkana])
	ok(jkana * 10 >= jtotal * 9, "干员长文本日文覆盖率 ≥ 90%%（含假名 %d / %d）" % [jkana, jtotal])
	_contract_check("日文")
	_share_check("日文")
	_touch_check("日文")
	_rows_check("日文")
	_result_check("日文")

	# 韩文（docs/276 §14）：官方名按韩服、缺条退英文、说明换韩文无残留占位、Toy 锁中文、按词断行
	ok(Loc.resolve("ko", true) == "zh", "语言锁：Toy 版切不到韩文")
	ok(Loc.resolve("ko", false) == "ko", "不锁时手动选韩文生效")
	Loc.setup("ko")
	ok(Loc.ko() and Loc.on() and not Loc.en() and not Loc.ja(), "韩文模式标志")
	ok(Loc.s("骨海漂流体") == "앙상한 표류체", "韩文原文键：敌人名 → %s" % Loc.s("骨海漂流体"))
	ok(Loc.s("水月") == "미즈키", "韩文原文键：干员名 → %s" % Loc.s("水月"))
	ok(Loc.k("enemy.bone.name", "骨海漂流体") == "앙상한 표류체", "韩文路径键")
	var kduo := Loc.s("二重咏唱 ×3")
	ok(kduo != "二重咏唱 ×3" and kduo.contains("3") and not _has_cjk(kduo), "韩文模板 %%d：%s" % kduo)
	ok(Loc.s("这一句表里没有") == "这一句表里没有", "韩文查不到原样返回中文")
	ok(Loc.s("한국어") == "한국어" and Loc.s("AI 번역") == "AI 번역", "语言选项名不翻")
	var kleft := 0
	var khan := 0
	var ktotal := 0
	for cid in Character.list_ids():
		var dk: Dictionary = Character.load_def(cid)
		var tk: Array = []
		_texts(dk, "", tk)
		for t in tk:
			ktotal += 1
			if str(t[1]).contains("{$"):
				kleft += 1
				printerr("  韩文未填占位 %s.%s：%s" % [cid, t[0], str(t[1]).left(60)])
			if _has_hangul(str(t[1])):
				khan += 1
		var skk: Array = dk.get("skills", [])
		if skk.size() > 0:
			var nmk: String = str(skk[0].get("name", ""))
			ok(Loc.s(nmk) != nmk and not _has_cjk(Loc.s(nmk)), "%s：技能名显示时译成韩文（%s → %s）" % [cid, nmk, Loc.s(nmk)])
	ok(kleft == 0, "韩文说明里残留 {$…} 占位 %d 条" % kleft)
	print("L10N 韩文 干员长文本 %d 条，含韩文 %d 条" % [ktotal, khan])
	ok(khan * 10 >= ktotal * 9, "干员长文本韩文覆盖率 ≥ 90%%（含韩文 %d / %d）" % [khan, ktotal])
	_contract_check("韩文")
	_share_check("韩文")
	_touch_check("韩文")
	_rows_check("韩文")
	_result_check("韩文")
	# 按词断行：窄宽度折行后，每行首尾都落在空格处（原文按空格切出的词一个都不被拆开）
	var kf: Font = load("res://fonts/ui.ttf")
	var ks := Loc.s("水月") + " 공격력이 증가하고 적에게 지속적으로 피해를 입힌다"
	var kl: PackedStringArray = UI_S.wrap_lines(kf, ks, 16, 120.0)
	var words := ks.split(" ", false)
	var rebuilt: Array = []
	for ln in kl:
		for w in ln.split(" ", false):
			rebuilt.append(w)
	ok(kl.size() >= 2 and rebuilt == Array(words), "韩文按词断行（%s）" % " | ".join(kl))

	Loc.setup("zh")
	for cid in Character.list_ids():
		ok(JSON.stringify(Character.load_def(cid)) == JSON.stringify(zh_defs[cid]), "%s：切回中文后与原文一字不差" % cid)
	print("%d checks, %d failed" % [n, fails])
	print("L10N TEST failures=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

extends Node
## 本地化快检（docs/276 §10）：
##   ① 英文模式：原文键 / 路径键 / 模板（填过数的句子）/ 短版查得到；查不到原样返回中文，不出空串、不出裸 key；
##   ② 20 名干员 load_def 后：说明类长文本换成英文且没有残留 {$…} 占位；名字（ID）仍是中文，显示时 Loc.s 能译；
##   ③ 切回中文：load_def 与 Loc.s 都是原文，和不接本地化时一字不差；
##   ④ 危机合约（docs/276 §15）：条目、界面句子、强化个体三语都有译文，数字不丢，条目名和说明框放得下。
## 全部通过打印 "L10N TEST failures=0"
const Loc = preload("res://scripts/core/loc.gd")
const Character = preload("res://scripts/characters/character.gd")
const UI_S = preload("res://scripts/ui.gd")
const CD = preload("res://scripts/screens/contract_data.gd")
const CU = preload("res://scripts/screens/contract_ui.gd")
const ContractScreen = preload("res://scripts/screens/contract_screen.gd")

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


## 危机合约里代码拼数字的句子（screens/contract_screen.gd、hud_bars.gd、run_stats.gd、title.gd）：照实际会出现的样子填好
const CC_LINES := ["危机合约", "进入合约", "未开放", "最高合约等级", "合约刻度", "未挑战", "不带局外成长", "通关常规难度一次后开放", "危机合约在通关一次常规难度后开放",
	"通关常规后开放", "最高等级", "水月 · 常驻合约", "水月 · 条目板", "水月全程", "底板固定常规 · 条目 22 条", "上次合约 · 合约等级 31", "9 条条目 · 进入后可沿用或修改",
	"本主题最佳", "已选合约", "9 条", "不选任何条目也能出发（算一局常规）", "另 15 条（见左侧条目）", "超过 25 级后", "数值类效果按比例减弱", "开始行动", "清空",
	"带 Ⅱ 级通关后解锁", "合约完成", "行动失败", "新纪录", "不计入纪录", "此前最高 31", "本主题最高 31", "本主题首个纪录", "已处理合约 9 条", "点格子看详情",
	"剩余生命", "总用时", "通关日期", "本局贡献", "占比", "参与击杀", "再次作战", "我的纪录", "暂无通关纪录", "全服排行在 B站版",
	"限时击破 · 剩余 2:59", "最终 Boss 登场后 3:00 内未击破"]
## 译文和原文同形的日文
const CC_JA_SAME := ["源石残留"]

func _contract_check(tag: String) -> void:
	var zhs: Array = CC_LINES.duplicate()
	for g in CD.GROUPS:
		if _has_cjk(g):
			zhs.append(g)
	for th in CD.THEMES:
		zhs.append_array([CD.THEMES[th].name, CD.THEMES[th].op])
		for e in CD.entries(th) + CD.SHELVED:
			zhs.append_array([e.name, e.short])
			zhs.append_array(e.fx)
	var num := RegEx.create_from_string("[0-9]+")
	var bad := []
	for z in zhs:
		var t := Loc.s(z)
		if (t == z and not (Loc.ja() and CC_JA_SAME.has(z))) or (not Loc.ja() and _has_cjk(t)) or t.contains("%d") or t.contains("%s"):
			bad.append("%s → %s" % [z, t])
			continue
		var left: Array = num.search_all(t).map(func(m): return m.get_string())
		for m in num.search_all(z):
			if not left.has(m.get_string()):
				bad.append("数字 %s 丢了：%s → %s" % [m.get_string(), z, t])
			left.erase(m.get_string())
	ok(bad.is_empty(), "%s合约文字 %d 条里有 %d 条没译好：%s" % [tag, zhs.size(), bad.size(), "；".join(bad.slice(0, 4))])
	for id in ["slider", "spitter", "runner", "floater", "reaper", "founder", "tracer", "nest"]:
		for f in ["name", "gallery"]:
			var t := Loc.k("enemy.%s_adv.%s" % [id, f], "")
			ok(t != "" and (_has_kana(t) if Loc.ja() else not _has_cjk(t)), "%s强化个体 %s_adv.%s → %s" % [tag, id, f, t.left(40)])
	# 条目名 82 宽：12 号一行或两行放得下；说明框 176 × 258：最多缩到 11 号
	var sc = ContractScreen.new()
	sc.font = load("res://fonts/ui.ttf")
	var wide := []
	for th in CD.THEMES:
		for e in CD.entries(th):
			var nm: String = sc._short(e)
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
	ok(wide.is_empty(), "%s合约条目放不下：%s" % [tag, "；".join(wide)])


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

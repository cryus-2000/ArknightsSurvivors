extends RefCounted
## 本地化（docs/276 §10 / §13）：TranslationServer + game/l10n/<模块>.csv（Godot CSV 翻译表，列 keys,en,ja,ko,_zh,_source,_note,_ja_note,_ko_note；_ 开头的列导入时跳过）。
## 中文是源语言：中文模式下一律原样返回，不查表；英文模式下查不到也原样返回中文——不会出现空串或裸 key。
## 两种查法：
##   1. 路径键（op.mizuki.skills.1.desc、lore.bone.lore、enemy.izumik.intro.line）：tree() 在读 JSON 时按路径换长文本（说明 / 简介 / 档案），
##      换在填数之前，{$键} 占位照常由 operator_defs.fill_line 填。名字、伤害来源名、标签不在读时换——代码里拿它们当 ID 比（fx_pxplane 按技能名分派、
##      melee_impact.HEAVY、run_stats 伤害来源），换了逻辑会断。
##   2. 原文键（键 = 中文原文本身）：s() 在 ui.gd 的绘制 / 量宽助手里查，名字、标签、Boss 招式名、横幅都走这里；已填过数的句子
##      （终结技说明、「-12 震撼」这类飘字）按模板（{$…} / %d / %s 换成数字）匹配后把数字填进英文模板。
## 短版：short() 先查 short:<原文>（定宽格子用，docs/276 §9 第 4 条），没有就同 s()。

## 已接入的模块（game/l10n/<名>.csv）。新模块：加 CSV + .import（compress=0，要能列出全部键给模板用），名字加到这里
const MODULES := ["ops", "enemies", "ui", "relics", "events", "meta", "run", "extra", "contract"]
## 「跟随系统」解析成英文的开关：英文翻译未覆盖全部模块前保持 false——系统语言是英文的玩家先看到完整中文，
## 不会看到中英夹杂的半成品；在设置里手动选 English 不受影响。全部模块翻完、第三步验收后改 true（docs/276 §10）
const AUTO_EN_READY := true   # 11-12 用户已授权合入（不过目，标 AI 翻译）：非中文系统的「自动」选英文

## 日文（docs/276 §13，11-15）：「跟随系统」遇到日文系统选日文的开关
const AUTO_JA_READY := true
## 已支持的界面语言（设置里的顺序）。中文是源语言；ja 缺条时 TranslationServer 退到 en（工程 fallback 缺省 en），再缺就是中文原文
## 韩文（docs/276 §14，11-15）：「跟随系统」遇到韩文系统选韩文的开关；ko 缺条同样退 en 再退中文
const AUTO_KO_READY := true
const LANGS := ["zh", "en", "ja", "ko"]

static var lang := "zh"          # 当前生效语言："zh" / "en" / "ja" / "ko"
static var _ready_tr := {}       # 语言 → 翻译表已读
static var _tpl_by := {}         # 语言 → 模板桶（见 _tpl）
static var _cache := {}          # 原文 → 译文（含查不到的，存原文）；超过 4096 条整表清空
static var _tpl := {}            # 首个中文二字组 → [[RegEx, 英文模板, 占位记号表], …]
static var _cjk: RegEx
static var _ph: RegEx
static var _re_fwp: RegEx   # 全角标点（英文模式下没有汉字的串也换成英文标点）


static func en() -> bool:
	return lang == "en"


static func ja() -> bool:
	return lang == "ja"


## 韩文（docs/276 §14）：按空格分词（어절），标点同英文的半角写法
static func ko() -> bool:
	return lang == "ko"


## 是否在显示译文（非中文）。只管「查不查表」；英文专用的排版分支（按词断行、缩字号、去重复英文小字）仍用 en()
static func on() -> bool:
	return lang != "zh"


## 设置里的选项（"auto" / "zh" / "en"）→ 生效语言。B站 Toy 版固定中文（toy = true）
static func resolve(pref: String, toy := false) -> String:
	if toy:
		return "zh"
	if pref in LANGS:
		return pref
	var sys_l := OS.get_locale_language()
	if AUTO_JA_READY and sys_l.begins_with("ja") and not _test_run():
		return "ja"
	if AUTO_KO_READY and sys_l.begins_with("ko") and not _test_run():
		return "ko"
	if AUTO_EN_READY and not sys_l.begins_with("zh") and not _test_run():
		return "en"
	return "zh"


## 测试 / 无头 / 带启动参数的 debug 运行：「自动」一律中文（断言中文文案的测试不随云端机器的系统语言变）；
## 英文测试显式传 --lang=en（settings.gd 读命令行，优先于这里）。只靠系统语言判断的逻辑留给正式运行
static func _test_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if not OS.is_debug_build():
		return false
	if not (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).is_empty():
		return true
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/") or a.contains("/tests/"):
			return true
	return false


## 启动 / 设置改语言时调用。英文翻译表只在第一次切到英文时读
static func setup(new_lang: String) -> void:
	lang = new_lang if new_lang in LANGS else "zh"
	_cache.clear()
	_briefs.clear()
	if lang != "zh":
		if (lang == "ja" or lang == "ko") and not _ready_tr.get("en", false):
			_load("en")   # 日文 / 韩文缺条时退英文（TranslationServer fallback），英文模板也要有
		if not _ready_tr.get(lang, false):
			_load(lang)
		_tpl = _tpl_by.get(lang, {})
		if lang == "ja" or lang == "ko":
			_l10n_font(lang)
	_phone_fallbacks()
	TranslationServer.set_locale({"en": "en", "ja": "ja", "ko": "ko"}.get(lang, "zh_CN"))


## 日文 / 韩文字形：界面字体（Noto Sans CJK SC 子集）没有假名、日文新字体与韩文音节，挂上 l10n/ui_ja.otf（Noto Sans JP Bold 子集，make_ja_font.py）/
## l10n/ui_ko.otf（Noto Sans KR Bold 子集，make_ko_font.py）。只在切到该语言时 load；放在 l10n/ 下，Toy 包整个不带（export_web --toy）
static var _font_done := {}
static var l10n_fonts: Array[Font] = []   # 挂上的 ui_ja / ui_ko
static func _l10n_font(lg: String) -> void:
	var fpath := "res://l10n/ui_%s.otf" % lg
	if _font_done.get(lg, false) or not ResourceLoader.exists(fpath):
		return
	_font_done[lg] = true
	var ja_f = load(fpath)
	if not (ja_f is Font):
		return
	l10n_fonts.append(ja_f)
	for fp in ["res://fonts/ui.ttf", "res://fonts/serif.ttf", "res://fonts/ui_heavy.ttf", "res://fonts/ui_heavy_pick.ttf", "res://fonts/ui_fallback.otf"]:
		if not ResourceLoader.exists(fp):
			continue
		var ff = load(fp)
		if fb_thin != 0.0 and fp == UI_TTF:
			_phone_fallbacks(ja_f)
		elif ff is Font and not (ff as Font).fallbacks.has(ja_f):
			var fb: Array = (ff as Font).fallbacks.duplicate()
			fb.append(ja_f)
			(ff as Font).fallbacks = fb
	var ui_s = load("res://scripts/ui.gd")
	if ui_s != null and ui_s.get("_heavy") is Font:   # 名字粗体（FontVariation，自带 fallbacks）
		var hv: Font = ui_s.get("_heavy")
		if not hv.fallbacks.has(ja_f):
			var fb2: Array = hv.fallbacks.duplicate()
			fb2.append(ja_f)
			hv.fallbacks = fb2


## 手机上补字的粗细（docs/276 §16.9）。手机的界面字体换成了 Medium（settings.gd），补字字体 ui_fallback / ui_ja / ui_ko 还是 Bold，
## 日 / 韩文一行里共用的汉字细、假名和谚文粗。规则：补字的加粗量 = 主字体的加粗量 + fb_thin。
## 普通字：ui.ttf 后面挂的每支补字字体包一层调细的（_thins）；压缩字 UI.cond 主字体本来就 +0.35，补字用原样的（fb_raw）；窄体在 UI._slim_of 里算。
## 电脑上 fb_thin 是 0，什么都不包
const UI_TTF := "res://fonts/ui.ttf"
static var fb_thin := 0.0
static var fb_raw: Array[Font] = []
static var _thins: Array[Font] = []


## 补字字体 f 调细多少。中文下 ui_fallback 不调：中文画面不变
static func thin_of(f: Font) -> float:
	return 0.0 if lang == "zh" and f.resource_path.get_file() == "ui_fallback.otf" else fb_thin


static func _phone_fallbacks(added: Font = null) -> void:
	if fb_thin == 0.0 or (lang == "zh" and added == null and fb_raw.is_empty()):
		return   # 电脑；只有中文（Toy 版）的手机
	var ui: Font = load(UI_TTF)
	if fb_raw.is_empty():
		fb_raw.assign(ui.fallbacks)
	if added != null:
		fb_raw.append(added)
	for f in fb_raw.slice(_thins.size()):
		var v := FontVariation.new()
		v.base_font = f
		_thins.append(v)
	for v: FontVariation in _thins:   # 换语言时只改数，正在用的字体自己会重取
		v.variation_embolden = thin_of(v.base_font)
	if ui.fallbacks != _thins:
		ui.fallbacks = _thins.duplicate()
		load("res://scripts/ui.gd").cond_raw()


static func _load(lg: String) -> void:
	_ready_tr[lg] = true
	if _cjk == null:
		_cjk = RegEx.create_from_string("[\\x{4e00}-\\x{9fff}]")
		_ph = RegEx.create_from_string("\\{[^{}]*\\$[^{}]*\\}|%[-+0-9.]*[dsf]|%%")   # {$x} 与算式占位 {60*$pm:0}（11-17 体检：算式占位的说明填值后查不到译文，如支援爆破先生）
		_re_fwp = RegEx.create_from_string("[。、；（），：！？]")
	_tpl = {}
	if lg == "ja" or lg == "ko":   # 日文 / 韩文模板先放英文的一份打底（日文缺条的句子按英文模板填），日文的插在各桶前面先匹配
		var en_t: Dictionary = _tpl_by.get("en", {})
		for kb in en_t:
			_tpl[kb] = (en_t[kb] as Array).duplicate()
	_tpl_by[lg] = _tpl
	for m in MODULES:
		var p := "res://l10n/%s.%s.translation" % [m, lg]
		if not ResourceLoader.exists(p):
			push_warning("翻译表缺失：" + p)
			continue
		var t: Translation = load(p)
		if t == null:
			continue
		TranslationServer.add_translation(t)
		for k in t.get_message_list():
			var ks := str(k)
			if _ph.search(ks) != null and _cjk.search(ks) != null:
				var tv := str(t.get_message(k))
				if tv != "":
					_add_tpl(ks, tv, lg == "ja" or lg == "ko")


## 模板：把原文里的占位换成捕获组，按第一个中文二字组分桶（查找时只试同桶的模板）。front：插到桶前面（日文盖过打底的英文模板）
static func _add_tpl(zh: String, en_s: String, front := false) -> void:
	var pat := "^"
	var toks: Array = []
	var i := 0
	var first_bigram := ""
	for m in _ph.search_all(zh):
		var lit := zh.substr(i, m.get_start() - i)
		if first_bigram == "":
			first_bigram = _bigram(lit)
		pat += _esc(lit)
		var tk := m.get_string()
		if tk == "%%":
			pat += "%"
		elif tk.ends_with("s") and tk.begins_with("%"):
			pat += "(.+?)"
			toks.append(tk)
		else:
			pat += "([-+]?[0-9]+(?:\\.[0-9]+)?)"
			toks.append(tk)
		i = m.get_end()
	var tail := zh.substr(i)
	if first_bigram == "":
		first_bigram = _bigram(tail)
	pat += _esc(tail) + "$"
	if first_bigram == "":
		return
	var re := RegEx.create_from_string(pat)
	if re == null or not re.is_valid():
		return
	if not _tpl.has(first_bigram):
		_tpl[first_bigram] = []
	if front:
		_tpl[first_bigram].push_front([re, en_s, toks])
	else:
		_tpl[first_bigram].append([re, en_s, toks])


static func _bigram(s: String) -> String:
	var m := _cjk.search(s)
	if m == null:
		return ""
	var a := m.get_start()
	return s.substr(a, 2) if a + 1 < s.length() and _cjk.search(s.substr(a + 1, 1)) != null else s.substr(a, 1)


static func _esc(s: String) -> String:
	var out := ""
	for ch in s:
		if ch in "\\^$.|?*+()[]{}":
			out += "\\" + ch
		else:
			out += ch
	return out


## 路径键：查到返回英文，查不到返回 fallback（中文模式直接返回 fallback）
static func k(key: String, fallback: String) -> String:
	if lang == "zh":
		return fallback
	var t := TranslationServer.translate(key)
	if record_missing and t != key and t != "":
		_outs[String(t)] = true   # 同 hit / short：路径键的译文再送进 s() 不算缺译
	return fallback if t == key or t == "" else String(t)


## 语言选项名：永远用本语言写，不翻（设置「语言」行）
const NATIVE := {"中文": true, "日本語": true, "English": true, "AI翻訳": true, "日本語テキストは中国語原文からのAI翻訳です。": true,
	"한국어": true, "AI 번역": true, "한국어 텍스트는 중국어 원문을 AI로 번역한 것입니다.": true}


## 原文键：显示用。中文模式 / 不含中文 / 查不到都原样返回
static func s(text: String) -> String:
	if lang == "zh" or text == "" or NATIVE.has(text):
		return text
	var hit = _cache.get(text)
	if hit != null:
		return hit
	var out := text
	_depth += 1
	if _cjk != null and _cjk.search(text) != null:
		var t := String(TranslationServer.translate(text))
		if t != text and t != "":
			out = t
		else:
			out = _match_tpl(text)
			if out == text:
				out = _split_fallback(text)
	elif text == "Boss":   # 原文就是拉丁字母，单独当标签时没有汉字可查；日韩文的句子里都写 ボス / 보스（docs/276 §16.8）
		out = k("contract.boss", text)
	elif (lang == "en" or lang == "ko") and _re_fwp != null and _re_fwp.search(text) != null:   # 没有汉字但带全角标点（「PRTS Wiki；ArknightsGameData（Kengxxiao）。」）：换成英文标点
		out = _ascii_punct(text)
	_depth -= 1
	if _cache.size() >= 4096:
		_cache.clear()
	_cache[text] = out
	# 缺译记录：原样没变的；英 / 韩模式下译完仍夹着汉字的（代码拼出来、拆段兜底只换了标点的半中半英串，11-17 体检「增殖: 水月的…」）也记。
	# 日文本身用汉字，仍只记原样没变的
	if record_missing:
		if out != text:
			_outs[out] = true
		elif _depth == 0 and _outs.has(text):
			return out   # 已经是译文（日文汉字串、预先翻好的按钮字）又被送进来查一次：不是缺译
	if record_missing and _depth == 0 and _cjk != null and _cjk.search(text) != null and (out == text or (lang != "ja" and _cjk.search(out) != null)):
		if lang == "ja" and _is_kana_text(text):
			return out   # 带假名 = 已经是日文（干员说明等加载时按键名换好的译文没经过 s()）
		missing[text] = true
	return out


## 截图 / 冒烟时打开：英文模式下查完仍是中文的原文记下来（tests/l10n_shots 跑完写 missing.txt，送去补翻）
static var record_missing := false
static var _outs := {}   # record_missing 时本次产出过的译文（含 hit / short）：再送进来不算缺译
static var _depth := 0   # s() 的递归深度：拆段兜底逐段再调 s()，中间片段不记缺译，只记最外层整串
static var missing := {}


## 全角标点 → 英文标点（只用在没有汉字的串上；括号前补空格）
static func _ascii_punct(t: String) -> String:
	for pr in [["（", " ("], ["）", ")"], ["；", "; "], ["，", ", "], ["：", ": "], ["！", "!"], ["？", "?"], ["、", ", "], ["。", "."]]:
		t = t.replace(pr[0], pr[1])
	return t.replace("  (", " (").replace(" .", ".").replace(" ,", ",")


## 整串、模板都查不到时：代码拼出来的文字按常见拼法拆开逐段查（docs/276 §12）。
## 多行 → 逐行；「A · B」「A·B」「A / B」→ 逐段；「标签：内容」→「Label: 内容」；末尾计数（「扩散 1/2」「×3」「+25%」「Lv.2」）→ 只查前面。
## 一段都没变就原样返回（不产出半中半英的拆法以外的东西）
static var _re_suffix: RegEx
static var _re_br: RegEx
static func _split_fallback(text: String) -> String:
	var st := text.strip_edges()
	if st != text and st != "":   # 首尾带空白：按去空白的原文查，再把空白补回
		var se := s(st)
		if se != st:
			var a := text.find(st)
			return text.substr(0, a) + se + text.substr(a + st.length())
	else:   # 表里的键可能带首尾空格（代码字面量 "  精英一解锁"）：补两格前导空格再查一次
		var t2 := String(TranslationServer.translate("  " + text))
		if t2 != "  " + text and t2 != "":
			return t2.strip_edges()
	if text.contains("\n"):
		# 换行有两种来历：一个名字 / 一句话被排版折成几行（「S1「指令\n结构加固」」），或几段各自成句的说明叠在一起（说明 + 「影响：…」+ 「连携：…」）。
		# 依次试：去掉换行的整串表里就有（交给外文自己折行）→ 逐行译，行行译全才收 → 去掉换行再按下面的拆段规则译 → 逐行译到哪算哪。
		# 12-22 前逐行排在最后：日文只要整串有一处变了就收，叠起来的说明整段留着中文、只换了个别词（docs/449 §10）
		var joins: Array = []
		if not text.contains("\n\n") and text.count("\n") <= 2:
			for jc in ["", "：", "·"]:   # 折在冒号 / 中点处的（「指令：结构加固」排成两行、冒号被吃掉）把它补回来
				joins.append(text.replace("\n", jc))
		for j0 in joins:
			var je := hit(j0)
			if je != "" and _done(j0, je):
				return je
		var lines := text.split("\n")
		var done_n := 0
		for li in lines.size():
			var le := s(lines[li])
			if _done(lines[li], le):
				done_n += 1
			lines[li] = le
		if done_n < lines.size() and (lang != "ja" or done_n == 0):   # 日文看不出剩下的汉字是没译还是本来就这么写：有一行已经译好，就是几段各自成句的，不再粘
			var mid := String.chr(0x30fb)
			var rm0 := record_missing
			record_missing = false   # 试拼出来的串查不到不算缺译（不然 missing 里全是两行粘在一起的假条目）
			for j0 in joins:
				var je := s(j0)
				if je.replace(mid, "·") != j0.replace(mid, "·") and _done(j0, je):   # 只有中点换了写法的不算变
					record_missing = rm0
					return je
			record_missing = rm0
		return "\n".join(lines)
	# 「触发：<整句线索>」：冒号前后各自整串查得到就先这么拆（不然下面的括号 / 逗号规则会把整句线索拆碎）
	var c0 := text.find("：")
	if c0 > 0 and c0 < 12 and c0 < text.length() - 1:
		var h0 := text.substr(0, c0)
		var t0 := text.substr(c0 + 1)
		var he0 := s(h0)
		var te0 := s(t0)
		if he0 != h0 and te0 != t0 and (lang == "ja" or _cjk.search(te0) == null):
			return he0 + ("：" if lang == "ja" else ": ") + te0
	# 卡名显示时把「协同·专」排成「协同 · 专」、日文中点（U+30FB）：换回表里的写法再查一次
	for pair in [[" · ", "·"], [" " + String.chr(0x30fb) + " ", "·"], [String.chr(0x30fb), "·"]]:   # 中点用 chr 构造：字面量会被 release_slim 当成要显示的字（字体里没有）
		if text.contains(pair[0]):
			var nt := text.replace(pair[0], pair[1])
			var ne := s(nt)
			if ne != nt:
				return ne
	# 「S1「秘杖·速充模式」」：括号里的名字单独查，括号换成英文引号
	if text.contains("「") and text.contains("」"):
		if _re_br == null:
			_re_br = RegEx.create_from_string("「([^」]+)」")
		var bout := ""
		var at := 0
		var hit := false
		for bm in _re_br.search_all(text):
			var inner := bm.get_string(1)
			var ie := s(inner)
			hit = hit or ie != inner
			var head := text.substr(at, bm.get_start() - at)
			if lang == "ja":   # 日文照旧用「」
				bout += (s(head) if head.strip_edges() != "" else head) + "「" + ie + "」"
			else:
				bout += (s(head) if head.strip_edges() != "" else head) + (" " if head != "" and not head.ends_with(" ") else "") + "\"" + ie + "\""
			at = bm.get_end()
		if hit:
			return (bout + s(text.substr(at))).strip_edges()
	# 末尾计数 / 括号先剥（「协同·专  1/4」「唤醒（所需技力 7 · 0%）」「探索用时 12:22」）
	if _re_suffix == null:
		_re_suffix = RegEx.create_from_string("^(.*?\\S)(\\s*(?:[0-9]+\\s*/\\s*[0-9]+|[0-9]+:[0-9]+(?::[0-9]+)?|Lv\\.?\\s*[0-9]+|[×x]\\s*[0-9.]+|[+\\-−]?[0-9]+(?:\\.[0-9]+)?%?|（[^）]*）|\\([^)]*\\)))$")
	var m := _re_suffix.search(text)
	if m != null:
		var base := m.get_string(1)
		var be := s(base)
		if be != base:
			var suf := m.get_string(2)
			if _cjk.search(suf) != null and not suf.strip_edges().begins_with("（"):   # 半角括号后缀带中文（「名  (可升级)」）：整段后缀查表（docs/276 §14）
				var se := s(suf)
				if se != suf:
					return be + ("" if lang == "ja" else " ") + se.strip_edges()
			if suf.begins_with("（"):
				var inner_s := s(suf.substr(1, suf.length() - 2))
				suf = ("（" + inner_s + "）") if lang == "ja" else (" (" + inner_s + ")")
			return be + suf
	for sep in ["  //  ", " // ", "//", " · ", "·", " / ", "／", "  ", "　", "，"]:
		if text.contains(sep):
			var parts := text.split(sep)
			for pi2 in parts.size():
				parts[pi2] = s(parts[pi2])
			var jn: String = ({"·": "・", "，": "、"} if lang == "ja" else {"·": " · ", "　": "  ", "，": ", "}).get(sep, sep)
			return jn.join(parts)
	var ci := text.find("：")
	if ci > 0 and ci < text.length() - 1:
		return s(text.substr(0, ci)) + ("：" if lang == "ja" else ": ") + s(text.substr(ci + 1))
	# 最后一招：单个空格隔开的几个中文词（「难度 常规」「深蓝之下 未获得」）逐词查；每段都得含中文才拆
	if text.contains(" "):
		var ws := text.split(" ", false)
		var all_cjk := ws.size() >= 2 and ws.size() <= 6
		for w in ws:
			if _cjk.search(w) == null:
				all_cjk = false
		if all_cjk:
			var changed := false
			for wi in ws.size():
				var we := s(ws[wi])
				changed = changed or we != ws[wi]
				ws[wi] = we
			if changed:
				return " ".join(ws)
	return text


## 这一段算不算译全了：没有汉字就算。日文自己也用汉字，只能看有没有变，或者原本就是日文
static func _done(src: String, out: String) -> bool:
	return _cjk.search(out) == null or (lang == "ja" and (out != src or _is_kana_text(src)))


## 韩文按词断行（docs/276 §14）：直接 draw_multiline_string 的地方（开机提示）用。韩文时去掉 BREAK_GRAPHEME_BOUND（它允许任意两字间断行），
## 并在韩文音节与紧挨的非空白字符间插词连接符 U+2060（同 UI.soft）；其他语言原样返回
static func brk(flags: int) -> int:
	return flags & ~TextServer.BREAK_GRAPHEME_BOUND if lang == "ko" else flags


static func words(t: String) -> String:
	if lang != "ko":
		return t
	var out := ""
	var wj := String.chr(0x2060)
	for i in t.length():
		out += t[i]
		if i + 1 < t.length():
			var a := t.unicode_at(i)
			var b := t.unicode_at(i + 1)
			if ((a >= 0xAC00 and a <= 0xD7A3) or (b >= 0xAC00 and b <= 0xD7A3)) and not t[i].strip_edges().is_empty() and not t[i + 1].strip_edges().is_empty():
				out += wj
	return out


## 整串直接查表（不拆段、不套模板）：查到返回译文，查不到返回空串。拼接 / 替换过的句子先用它判断能不能整句译
static func hit(text: String) -> String:
	if lang == "zh" or text == "":
		return ""
	var t := String(TranslationServer.translate(text))
	if record_missing and t != text and t != "":
		_outs[t] = true
	return t if t != text and t != "" else ""


## 几个名字 / 短句拼一串：先各自译再拼。拼好的「A、B」整串查不到，套进模板会留中文（docs/276 §14）；中文与 zh.join 逐字相同
static func list(items: Array, zh := "、") -> String:
	if lang == "zh":
		return zh.join(items)
	var sep: String = ({"，": "、"} if lang == "ja" else {"、": ", ", "，": ", ", "；": "; "}).get(zh, zh)
	return sep.join(items.map(func(x): return s(str(x))))


## 「标签：内容」：标签带着冒号单独译，再接已经译好的内容；英 / 韩文冒号后补一个空格（译表里的标签不带尾空格）。
## 整行交给 s() 会先撞上「新%s」这类模板，标签只译一半（docs/449 §10）；中文就是原样相接
static func label(lab: String, body: String) -> String:
	var l := s(lab)
	return l + (" " if (lang == "en" or lang == "ko") and not l.ends_with(" ") else "") + body


## 说明末尾再接一句已经译好的话（「；攻击范围 +6%」）：外文说明自带句号的先去掉，免得「.;」「。；」连着；中文就是原样相接
static func tail(desc: String, extra: String) -> String:
	if lang != "zh" and extra != "" and extra[0] in ["；", ";", "、"]:
		desc = desc.strip_edges(false, true).trim_suffix(".").trim_suffix("。")
	return desc + extra


## 定宽格子用的短版（short:<原文>），没有短版就同 s()
static func short(text: String) -> String:
	if lang == "zh" or text == "":
		return text
	var t := String(TranslationServer.translate("short:" + text))
	if record_missing and t != "short:" + text and t != "":
		_outs[t] = true
	return t if t != "short:" + text and t != "" else s(text)


static func _match_tpl(text: String) -> String:
	var seen := {}
	var n := text.length()
	for a in n:
		var bg := text.substr(a, 2)
		for key in [bg, text.substr(a, 1)]:
			if seen.has(key) or not _tpl.has(key):
				continue
			seen[key] = true
			for tp in _tpl[key]:
				var m: RegExMatch = tp[0].search(text)
				if m == null:
					continue
				return _fill(tp[1], tp[2], m)
	return text


## 把捕获到的数字按占位记号填进英文模板：{$…} 按记号文字对应，%d / %s 按出现顺序；%s 捕到的中文再查一次
static func _fill(en_s: String, toks: Array, m: RegExMatch) -> String:
	var vals := {}
	var pos: Array = []
	for ti in toks.size():
		var v := m.get_string(ti + 1)
		if str(toks[ti]).begins_with("%"):
			pos.append(s(v) if str(toks[ti]).ends_with("s") else v)
		else:
			vals[toks[ti]] = v
	var out := ""
	var at := 0
	var pn := 0
	for mm in _ph.search_all(en_s):
		out += en_s.substr(at, mm.get_start() - at)
		var tk := mm.get_string()
		if tk == "%%":
			out += "%"
		elif tk.begins_with("%"):
			out += str(pos[pn]) if pn < pos.size() else tk
			pn += 1
		else:
			out += str(vals.get(tk, tk))
		at = mm.get_end()
	return out + en_s.substr(at)


## 读 JSON 时按路径换长文本（只换这些字段；名字、标签、伤害来源名留中文，显示时再 s()）
## hint（指挥响应短名，responses.gd 校验 ≤ 6 字）与 text（飘字 {s, col}）是短名 / 结构，不在读时换，显示时 s() 查
const LONG := {"desc": true, "brief": true, "branch_desc": true, "intro": true, "lore": true, "trigger": true,
	"banner": true, "line": true}


static func tree(node, prefix: String) -> void:
	if lang == "zh":
		return
	_tree(node, prefix, "")


static func _tree(node, path: String, field: String) -> void:
	if node is Dictionary:
		for kk in node.keys():
			var ks := str(kk)
			if ks.begins_with("_"):
				continue
			var v = node[kk]
			if v is String:
				if LONG.has(ks) and v != "":
					node[kk] = k(path + "." + ks, v)
					if ks == "desc":
						_note_brief(v, node[kk])
			elif v is Dictionary or v is Array:
				_tree(v, path + "." + ks, ks)
	elif node is Array:
		for i in node.size():
			var v = node[i]
			if v is String:
				if LONG.has(field) and v != "":
					node[i] = k(path + "." + str(i), v)
			elif v is Dictionary or v is Array:
				_tree(v, path + "." + str(i), field)


## 说明另写的短句（译表 short:<原文> 行，docs/276 §16.7）：读 JSON 时登记「译文第一句（到占位记号为止）→ 短句」。
## 卡面连第一句都放不下时用，全文照旧悬停 / 点「详情」看
static var _briefs := {}
static func _note_brief(zh: String, out: String) -> void:
	var t := String(TranslationServer.translate("short:" + zh))
	if t == "short:" + zh or t == "" or t == out:
		return
	var head := out.get_slice("{", 0).get_slice("; ", 0).get_slice("。", 0)
	if head.length() >= 12:
		_briefs[head] = t


## 说明有没有另写的短句；没有返回 ""。干员的说明读 JSON 时已经换成译文，按登记的开头找；藏品的还是中文原文（数字已填好），按原文或模板查
static func brief_of(desc: String) -> String:
	var t := s(desc).strip_edges()
	for head in _briefs:
		if t.begins_with(head):
			return _briefs[head]
	var zh := desc.get_slice("\n", 0)   # 后面几行是「（可叠加，本级 N%）」「连携：…」，不参加查找
	if _cjk == null or _cjk.search(zh) == null:
		return ""
	var q := "short:" + zh
	t = String(TranslationServer.translate(q))
	if t == q or t == "":
		t = ""
		for tp in _tpl.get(_bigram(q), []):   # 带占位的短句：只试 short: 开头的模板
			var m: RegExMatch = tp[0].search(q) if tp[0].get_pattern().begins_with("^short:") else null
			if m != null:
				t = _fill(tp[1], tp[2], m)
				break
	return "" if t == s(zh) else t


## 含平假名 / 片假名（U+3040–U+30FF，不含中点「・」U+30FB）：中文原文不会出现，用来判断「已是日文」
static func _is_kana_text(t: String) -> bool:
	for i in t.length():
		var c := t.unicode_at(i)
		if c >= 0x3040 and c <= 0x30FF and c != 0x30FB:
			return true
	return false

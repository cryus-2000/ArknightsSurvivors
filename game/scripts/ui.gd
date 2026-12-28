extends RefCounted
## 界面绘制工具（2026-09-26 改版 · 方案 A「潮汐航线」）：仿《水月与深蓝之树》局内界面——
## 炭灰半透明平面板、白色线性图标、数值上方的彩色小标签头、「英文压缩字 + 中文」节点标签条。
## 语义色：青 = 可选 / 主操作，紫 = 当前，洋红 = 危险，金 = 灯火，绿 = 源石锭。
## 旧接口（frame / panel / chip / gbar / ring / pedestal / heading …）都保留，外观统一换成 A。

const BG := Color(0.063, 0.071, 0.086, 0.86)
const BG2 := Color(0.094, 0.106, 0.125, 0.9)
const LINE := Color(1.0, 1.0, 1.0, 0.16)
const CYAN := Color(0.212, 0.886, 0.863)        # #36e2dc 可选 / 主操作
const CYAN_DIM := Color(0.36, 0.62, 0.64)
const GOLD := Color(0.957, 0.753, 0.306)        # #f4c04e 灯火
const RED := Color(1.0, 0.239, 0.545)           # #ff3d8b 危险（原作「险路恶敌」的洋红）
const PURPLE := Color(0.66, 0.52, 1.0)          # 旧淡紫：水月 S3 发动光环、干员标签等仍在用，保持不变
const VIOLET := Color(0.486, 0.42, 1.0)         # #7c6bff 当前（原作地图上「当前节点」的紫）
const GREEN := Color(0.184, 0.827, 0.627)       # #2fd3a0 源石锭
const TEXT := Color(0.949, 0.957, 0.961)
const SUB := Color(0.604, 0.639, 0.678)         # #9aa3ad
const PHONE_SUB := Color8(184, 193, 202)
const STEEL := Color(0.494, 0.596, 0.722)       # #7e98b8 普通按钮底
const TAB_HP := Color(0.09, 0.56, 0.65)         # 小标签头：生命值
const TAB_LAMP := Color(0.72, 0.53, 0.04)       # 小标签头：灯火
## 多行文字折行规则（文字要先过 soft()）：中文没有空格，soft() 在字与字之间插零宽空格当词界，这里只在词界断行；
## 一个「词」整行都放不下时才按字断（ADAPTIVE）。不能加 BREAK_GRAPHEME_BOUND：它允许在任意两个字之间断行，
## soft() 的「标点不放行首」就失效了（行首出现「、」「；」）
const BRK: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE

const CAT_COL := {"灯火": Color(1.0, 0.77, 0.42), "战斗": Color(0.33, 0.92, 0.88), "生存": Color(0.55, 0.9, 0.55), "海嗣": Color(0.66, 0.52, 1.0),
	# 藏品分类（docs/197：data/relics.json 的 lane_names，7 条流派 + 职业 / 通用 / 经济；「生存」与上面共用）
	"近战扩域": Color(1.0, 0.62, 0.4), "多弹火力": Color(0.33, 0.92, 0.88), "召唤驻场": Color(0.66, 0.52, 1.0), "控场引爆": Color(0.5, 0.75, 1.0),
	"弱点收割": Color(1.0, 0.55, 0.55), "护盾反击": Color(0.6, 0.85, 1.0), "治疗转伤": Color(1.0, 0.7, 0.9),
	"职业": Color(0.95, 0.78, 0.5), "通用": Color(0.8, 0.8, 0.85), "经济": Color(1.0, 0.85, 0.4)}
## 藏品分类的英文标签（卡片左上角节点标签条用）
const CAT_EN := {"灯火": "LIGHT", "战斗": "COMBAT", "生存": "SURVIVAL", "海嗣": "SEABORN",
	"近战扩域": "MELEE", "多弹火力": "BARRAGE", "召唤驻场": "SUMMON", "控场引爆": "CONTROL", "弱点收割": "WEAKNESS", "护盾反击": "SHIELD",
	"治疗转伤": "HEALING", "职业": "CLASS", "通用": "GENERAL", "经济": "ECONOMY"}

# 兼容旧代码的色名（外观已换成 A）
## 局内 HUD 编辑式（docs/222 §10–12，用户 11-02 定加）：纸白 = 反白名牌（队长名牌、倍速 ≠ 1 的提醒）；橙 = 只用于步骤指示与指南卡的做完条件标记，不表意（危险仍是 RED）
const PAPER := Color("#e9e7e1")
const ORANGE := Color("#f08030")
const EDGE := Color(1.0, 1.0, 1.0, 0.24)
const EDGE_DIM := Color(1.0, 1.0, 1.0, 0.12)
const GLOW := CYAN


# ---------------------------------------------------------------- 字体
## 英文压缩字：原作英文小标签是窄体粗字（Bender / Novecento 一类）。本作不额外带字体文件，
## 用 FontVariation 把 UI 字体横向压到 0.82 倍、略加粗；italic 再斜一点（节点标签条用）。
static var _cond := {}
static var _cond_italic := {}
## HUD 合批段（性能，协调人 9/30；hud.gd batch_begin / batch_end）：sink 非空时下面这些助手的色块 / 圆 / 弧 / 线写进
## 三角形批（hud.gd 的 Tris），tq 非空时文字延后（追加成 Callable，批提交后再画，保证字压在色块上）。平时都是 null，行为不变
static var sink = null
static var tq = null
## tq 也可以是 screens/hud_textq.gd（docs/50 §13 HUD 合批）：字按字体 / 字号 / 描边归组，段末同组连着画；为 Array 时照旧逐条延后
const TextQ = preload("res://scripts/screens/hud_textq.gd")
## 手机横屏正文字号放大（用户 10-13「手机版的字可以放大一点」）：局内（game.gd）在 Cfg.phone_ui() 时设为 balance.json ui/phone_font_mult，
## 离开局内恢复 1；桌面、平板、标题页恒为 1，排版逐像素不变。只放大正文类字号：< FS_CAP 的字号乘倍率、封顶 FS_CAP，
## 大标题（≥ FS_CAP）与英文小标签（en / en_width）不变。画字的助手只对 Control（HUD / 面板 / 设置 / 卡片）放大，
## 世界层（Node2D 上的头顶字）不变；量字的助手（cwidth / wrap_lines / fit / fit_line / chip_fits / strip_width）按同一倍率量，
## 调用方自己用 font.get_string_size 量、再交给这些助手画的地方要改用 fs() 换算
## 10-26 用户 iPhone 实机（Safari 横屏，1 界面像素约 0.6 pt）：放大后仍不到 FS_MIN 的小字（9–10 号的标签）一律抬到 FS_MIN
static var phone_ink := false
const Loc = preload("res://scripts/core/loc.gd")
static var fk := 1.0
const FS_CAP := 24
const FS_MIN := 13


## 手机正文在原实际字号上大一号。标题、像素字与画布分辨率各自沿用原规格。
static func phone_body_step(size: int) -> int:
	return size + 1 if size < FS_CAP else size


## 手机局内先按原倍率和下限换算，再统一给正文加一号。
static func fs(size: int) -> int:
	if fk == 1.0 or size >= FS_CAP:
		return size
	return phone_body_step(clampi(int(round(size * fk)), FS_MIN, FS_CAP))


static func _ks(ci: CanvasItem, size: int) -> int:
	return fs(size) if fk != 1.0 and ci is Control else size


## 拉丁几何粗体（docs/222 §10，用户 11-02 定加 Montserrat）：局内大数字与英文小标签。子集只含 ASCII 与 × · − – — 等符号，
## 其余字（中文）回退到 ui.ttf。semibold = 小号字距标签用的半粗
static var _latin := {}
## 原作式字重对照（docs/292，11-06 用户「做对照」）：ui/font_ark = 1 时名字 / 标题用思源黑体 Heavy（字距收 1 像素），
## 正文换 Regular（settings.gd 换 ui.ttf 的数据；手机仍用 ui_phone 的 Medium）。0 = 现状（全 Bold），name_font 原样返回
static var _heavy: Font = null
static func ark_on() -> bool:
	return load("res://scripts/core/balance.gd").vi("ui/font_ark", 0) > 0


static func name_font(def: Font) -> Font:
	if not ark_on():
		return def
	if _heavy == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://fonts/ui_heavy.ttf")
		fv.spacing_glyph = -1
		fv.fallbacks = [load("res://fonts/ui_fallback.otf")]
		_heavy = fv
	return _heavy


static func latin(semibold := false) -> Font:
	if _latin.has(semibold):
		return _latin[semibold]
	var p := "res://fonts/montserrat_semibold.ttf" if semibold else "res://fonts/montserrat_bold.ttf"
	var f: Font = load(p) if ResourceLoader.exists(p) else null
	if f == null:
		f = load("res://fonts/ui.ttf")
	else:
		var fb: Font = load("res://fonts/ui.ttf")
		if fb != null and f is FontFile:
			(f as FontFile).fallbacks = [fb]
	_latin[semibold] = f
	return f


## 衬线大标题的字体（docs/276 §16.9）：serif.ttf 里没有假名和谚文，日 / 韩文一行会拼成两种字，整行改用界面字体；英文缺的字（Æ、š 这些）从界面字体补。
## 中文原样返回，这支字体也不动（挂上备用字体，get_ascent 会变大）。画的时候再问：换语言时页面对象还在
static func title_font(serif: Font, ui: Font) -> Font:
	if Loc.ja() or Loc.ko():
		return ui
	if Loc.on() and serif != null and serif.fallbacks.is_empty():
		serif.fallbacks = [ui]
	return serif


static func cond(base: Font, italic := false) -> Font:
	var cache: Dictionary = _cond_italic if italic else _cond
	var cached = cache.get(base)
	if cached != null:
		return cached
	var fv := FontVariation.new()
	fv.base_font = base
	# 这个变换按 FreeType 矩阵解释（x' = xx·x + xy·y），所以斜体的切变量放在 x_axis.y
	fv.variation_transform = Transform2D(Vector2(0.82, 0.2 if italic else 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	fv.variation_embolden = 0.35
	if base.resource_path == Loc.UI_TTF:
		fv.fallbacks = Loc.fb_raw.duplicate()
	cache[base] = fv
	return fv


## 手机上 ui.ttf 后面挂的补字是调细的（Loc._phone_fallbacks），压缩字要用原样的。页面一直拿着这些对象，就地换
static func cond_raw() -> void:
	for cache in [_cond, _cond_italic, _tights]:
		for base in cache:
			if base.resource_path == Loc.UI_TTF:
				cache[base].fallbacks = Loc.fb_raw.duplicate()


## 外文用的窄体（docs/276 §16.7）。cond 只压字形（0.82），字距没跟着变：量出来和原字体一样宽，字还显得稀。
## 这里连字距一起收（整像素，按字号分档），词间空补回来；拉丁字省 12%–20%，假名约 15%，谚文约 10%。
## 假名、谚文、生僻字在备用字体里，备用字体也各包一层。字形变换和 cond 相同，共用一份字形缓存
const _FB_FONTS := ["ui_fallback.otf", "ui_ja.otf", "ui_ko.otf"]
static var _slims := {}
static func slim(base: Font, size: int) -> Font:
	var q := _slim_sp(size)
	var key := "%d|%d|%d|%s" % [base.get_instance_id(), q.x, q.y, Loc.lang]
	if not _slims.has(key):
		_slims[key] = _slim_of(base, q.x, q.y, 0)
	return _slims[key]


## 窄体每个字收几像素字距：x = 本字体的字，y = 备用字体的字（假名、谚文、生僻字）
static func _slim_sp(size: int) -> Vector2i:
	return Vector2i(maxi(1, roundi(size * 0.1)), maxi(1, floori(size * 0.17 + 0.35)))


static func _slim_of(base: Font, a: int, b: int, depth: int) -> Font:
	if depth > 0 and base is FontVariation:
		base = (base as FontVariation).base_font   # 手机上补字包了一层调细的：套两层时外层说了算，拆开按规则算
	var fb: bool = base.resource_path.get_file() in _FB_FONTS
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_transform = Transform2D(Vector2(0.82, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	fv.variation_embolden = 0.35 + (Loc.thin_of(base) if fb else 0.0)
	fv.spacing_glyph = -(b if fb else a)
	fv.spacing_space = a
	var src := base
	while src.fallbacks.is_empty() and src is FontVariation and (src as FontVariation).base_font != null:
		src = (src as FontVariation).base_font
	if depth < 3 and not src.fallbacks.is_empty():
		var out: Array[Font] = []
		for f in src.fallbacks:
			out.append(_slim_of(f, a, b, depth + 1))
		fv.fallbacks = out
	return fv


## 这段字（先译）按 text 画出来有多宽
static func tw(font: Font, s: String, size: int) -> float:
	return font.get_string_size(Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size)).x


## 压缩字文字（数字、英文）
static func ctext(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, italic := false) -> void:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	if tq != null:
		if tq is Array:
			tq.append(func(): ctext(ci, font, pos, s, size, col, align, width, italic))
		else:
			var cf := cond(font, italic)
			var ks := _ks(ci, size)
			tq.add(false, TextQ.key(cf, ks), func(): ci.draw_string(cf, pos, s, align, width, ks, col))
		return
	ci.draw_string(cond(font, italic), pos, s, align, width, _ks(ci, size), col)


static func cwidth(font: Font, s: String, size: int, italic := false) -> float:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	return cond(font, italic).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size)).x


## 英文小标签（压缩字 + 字距）
static func en(ci: CanvasItem, font: Font, pos: Vector2, text: String, size: int, col: Color, spacing := 2.0, italic := false) -> float:
	if tq != null:
		if tq is Array:
			tq.append(func(): en(ci, font, pos, text, size, col, spacing, italic))
		else:
			var cf := cond(font, italic)
			tq.add(false, TextQ.key(cf, size), func(): _en_draw(ci, cf, pos, text, size, col, spacing))
		return en_width(font, text, size, spacing)
	var f := cond(font, italic)
	var x := pos.x
	for ch in text:
		ci.draw_string(f, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing
	return x - pos.x


static func _en_draw(ci: CanvasItem, f: Font, pos: Vector2, text: String, size: int, col: Color, spacing: float) -> void:
	var x := pos.x
	for ch in text:
		ci.draw_string(f, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing


static func en_width(font: Font, text: String, size: int, spacing := 2.0) -> float:
	var f := cond(font)
	var w := 0.0
	for ch in text:
		w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing
	return w


## 暗色面板与指挥台的小号次级文字色；保留淡入、失效态的透明度及语义色。
static func small_ink(col: Color, size: int) -> Color:
	if phone_ink and size <= 18:
		var opaque := Color(col, 1.0)
		if opaque.is_equal_approx(SUB) or opaque.is_equal_approx(Color8(150, 156, 166)) or opaque.is_equal_approx(Color(0.588, 0.612, 0.643)):
			return Color(PHONE_SUB, col.a)
	return col


static func text(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	col = small_ink(col, size)
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	if tq != null:
		if tq is Array:
			tq.append(func(): text(ci, font, pos, s, size, col, align, width, outline))
		else:
			var ks := _ks(ci, size)
			if outline > 0:
				tq.add(true, TextQ.key(font, ks, outline), func(): ci.draw_string_outline(font, pos, s, align, width, ks, outline, Color(0, 0, 0, col.a * 0.8)))
			tq.add(false, TextQ.key(font, ks), func(): ci.draw_string(font, pos, s, align, width, ks, col))
		return
	size = _ks(ci, size)
	if outline > 0:
		ci.draw_string_outline(font, pos, s, align, width, size, outline, Color(0, 0, 0, col.a * 0.8))
	ci.draw_string(font, pos, s, align, width, size, col)


## 中文自动换行：在每个 CJK 字符后插入零宽空格（U+200B）作为换行机会，
## 避免文本服务把整段中文当成一个「词」、只在空格处换行（表现为第一行极短）。
## 不在开头标点（《「（）后、也不在结尾标点（》」，。）前插入，避免标点悬在行首。
## 弯引号（10-30 招募卡简介「……冲锋”，对她来说」把后引号甩到了行首）：后引号不放行首、前引号不留行尾
## 日文禁则（docs/276 §13）：假名也当 CJK 字逐字给断行机会；长音「ー」、小写假名、叠字符不放行首
## 韩文（docs/276 §14）：按空格分词（어절）断行。文本服务（ICU）缺省允许在两个韩文音节之间断行，会把一个词拆到两行；
## 在韩文音节与紧挨着的非空白字符之间插零宽的词连接符（U+2060，不占宽、不显示），整词放不下一行时 BREAK_ADAPTIVE 仍会按字断
static var _WJ := String.chr(0x2060)   # 用 chr 构造：字面量会被 release_slim 当成要显示的字
static func _hangul(code: int) -> bool:
	return (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F)
const _NO_BREAK_AFTER := "《「『（【〈“‘"
const _NO_BREAK_BEFORE := "》」』）】〉，。、；：！？”’…ーぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ々ゝゞヽヾ・"
static func soft(s: String) -> String:
	var out := ""
	var n := s.length()
	for i in n:
		var ch := s[i]
		out += ch
		if i + 1 >= n:
			break
		var code := ch.unicode_at(0)
		var nx := s[i + 1]
		var cjk := (code >= 0x4E00 and code <= 0x9FFF) or (code >= 0x3000 and code <= 0x30FF) or (code >= 0xFF00 and code <= 0xFFEF)
		if cjk and not _NO_BREAK_AFTER.contains(ch) and not _NO_BREAK_BEFORE.contains(nx) and nx != " ":
			out += "​"
		elif (_hangul(code) or _hangul(nx.unicode_at(0))) and not ch.strip_edges().is_empty() and not nx.strip_edges().is_empty() and code != 0x200B and nx != "​" and not "/|·".contains(nx) and not "/|·".contains(ch):
			out += _WJ
		elif ch == "/" and Loc.on() and ("秒초".contains(nx) or nx == "s" and (i + 2 >= n or not _wordch(s[i + 2]))):
			out += _WJ   # 「每秒」的 /s、/秒、/초 跟着前一个词，不单独掉到下一行
		elif Loc.lang == "ja" and ch != " " and nx != " " and (_NO_BREAK_BEFORE.contains(nx) or _NO_BREAK_AFTER.contains(ch)):
			out += _WJ   # 不插 U+200B 还不够：文本服务自己也会在「ル｜ー」之间断，长音、小写假名照样落到行首（docs/276 §16.7）
	return out


## 日文名字、标题折行时断在哪（docs/276 §16.7）。_ja_brk 返回这个位置断开有多差：0 标点、括号、间隔号；1 假名 → 汉字 / 片假名；2 汉字和片假名之间、助词后面；
## 3 「の」前面、「ザ・」后面；4 数字前后；5、6 断在词里（「腐｜蝕」「スー｜パー」）；9 不许断
static func _ja_brk(s: String, i: int) -> int:
	var a := s[i - 1]
	var b := s[i]
	if " )-/·".contains(b) or a == "(" or _NO_BREAK_BEFORE.contains(b) or _NO_BREAK_AFTER.contains(a):
		return 9
	var ka := _ja_kind(a.unicode_at(0))
	var kb := _ja_kind(b.unicode_at(0))
	if a == "・":
		return 3 if i < 3 or "「『（【 ".contains(s[i - 3]) else 0
	if "、。」』）】)！？：； ".contains(a) or a == "-" and kb != 3 or "「『（【(".contains(b):
		return 0
	if ka == 3 and kb == 3:
		return 9
	if ka == 0 and kb != 0:
		return 1
	if ka == 3 and a.is_valid_int() or kb == 3 and "0123456789ⅠⅡⅢⅣⅤ%".contains(b):
		return 4
	if (ka == 1 or ka == 2) and "人式用付者品具器号".contains(b):   # 接在词尾的字
		return 6
	if ka != kb and kb != 0 or kb == 0 and ka == 0 and "のとはがをにでもへな".contains(a):
		return 2
	if b == "の":
		return 3
	if ka == 2 and kb == 2:   # 汉字词多半两个字一组
		var n := 0
		while n < i and _ja_kind(s.unicode_at(i - 1 - n)) == 2:
			n += 1
		return 5 if n % 2 == 0 or a == "用" else 6
	return 6


## 名字里的长片假名词和几个固定词：词的前面和 | 处可以断；/ 处实在放不下才断；别处不拆
const _JA_WORDS := ["キャンディー", "チェリー", "フルーツ", "コーヒー", "ターミナル", "ミラー|アーマー", "モーガン", "リンジュウ", "ブルード", "トリートメント|セット", "セット|プラン", "ファインダー", "ジョージ", "ストーム", "サッシュ",
	"ハーネス", "ジャマー", "シューズ", "ルート|ビア", "サービス|カード", "ゲーム|ルーム", "グラン|ファーロ", "アンジェ/リーナ", "エイヤ/フィヤ/トラ", "フィア/メッタ", "グレイ/ディーア", "ラップ/ランド", "ウルピ/アヌス", "ウィシャ/デル", "アイ/リーニ",
	"ロスモン/ティス", "カジミ/エーシュ", "なぎ払い", "ほら貝", "お面", "四つ葉", "埋め込み型", "おもちゃ", "ぐるり旅", "なでなで"]
static var _ja_marks := {}   # 名字 → 每个位置断开有多差


static func _ja_brks(s: String) -> PackedByteArray:
	if _ja_marks.has(s):
		return _ja_marks[s]
	var m := PackedByteArray()
	m.resize(s.length() + 1)
	for i in range(1, s.length()):
		m[i] = _ja_brk(s, i)
	for t: String in _JA_WORDS:
		var w := t.replace("|", "").replace("/", "")
		var k := s.find(w)
		while k >= 0:
			if k > 0 and m[k] < 9:
				m[k] = mini(m[k], 2)
			for j in range(k + 1, k + w.length()):
				m[j] = maxi(m[j], 6)
			var at := k
			for c in t:
				if c == "|" or c == "/":
					m[at] = 2 if c == "|" else 5
				else:
					at += 1
			k = s.find(w, k + w.length())
	if _ja_marks.size() >= 1024:
		_ja_marks.clear()
	_ja_marks[s] = m
	return m


## 前 i 个字的宽（窄体的字宽不能一个一个加）；最后多一格：从中间起的一行比前缀之差多出来的一点
static var _ja_ws := {}
static func _ja_pre(font: Font, s: String, size: int) -> PackedFloat32Array:
	var key := "%d|%d|%s" % [font.get_instance_id(), size, s]
	if _ja_ws.has(key):
		return _ja_ws[key]
	var x := PackedFloat32Array([0.0])
	for i in s.length():
		x.append(font.get_string_size(s.substr(0, i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	x.append(maxf(0.0, x[1] + font.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x - x[2]))
	if _ja_ws.size() >= 64:
		_ja_ws.clear()
	_ja_ws[key] = x
	return x


## 折成 n 行（2 或 3）、每行不超过 max_w 的最好断法：先比最差的一处断点，再比最宽的一行。返回 [断在哪几处, 最差的一处有多差]；放不下是 [[], 9]
static func _ja_cut(font: Font, s: String, size: int, max_w: float, n: int) -> Array:
	var cnt := s.length()
	if cnt < n or font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w * n + size * 2.0:
		return [[], 9]
	var m := _ja_brks(s)
	var x := _ja_pre(font, s, size)
	var extra := x[cnt + 1]
	var best := 9
	var bw := INF
	var cut: Array = []
	for p in range(1, cnt):
		if m[p] >= 9 or m[p] > best:
			continue
		var w1 := x[_ja_end(s, 0, p)]
		if w1 > max_w:
			if x[p - 1] > max_w:
				break
			continue
		for q in (range(p + 1, cnt) if n == 3 else [cnt]):
			var bad: int = maxi(m[p], m[q]) if n == 3 else m[p]
			if bad >= 9 or bad > best:
				continue
			var w2 := x[_ja_end(s, p, q)] - x[p] + extra
			if w2 > max_w:
				if x[q - 1] - x[p] > max_w:
					break
				continue
			var w := maxf(w1, maxf(w2, x[cnt] - x[q] + extra if n == 3 else 0.0))
			if w <= max_w and (bad < best or w < bw):
				best = bad
				bw = w
				cut = [p, q, cnt] if n == 3 else [p, cnt]
	return [cut, best]


## 按 _ja_cut 的断法排成行。返回 [各行, 最差的一处有多差]；放不下是 [[], 9]
static func _ja_rows(font: Font, s: String, size: int, max_w: float, n: int) -> Array:
	var none := [PackedStringArray(), 9]
	var c := _ja_cut(font, s, size, max_w, n)
	var cnt := s.length()
	var out := PackedStringArray()
	var from := 0
	for to: int in c[0]:
		var t := s.substr(from, to - from).strip_edges()
		if t.ends_with("・") and to < cnt and font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:   # 行末的间隔号放不下就不写（换行已经隔开了）
			t = t.trim_suffix("・")
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
			return none
		out.append(t)
		from = to
	return [out, c[1]]


## 一行 s[from, to) 量宽量到哪：行末的空格和间隔号不算
static func _ja_end(s: String, from: int, to: int) -> int:
	var e := to
	while e > from + 1 and to < s.length() and (s[e - 1] == " " or s[e - 1] == "・"):
		e -= 1
	return e


## rows_px 的日文名字：字号从大到小找不拆词的折法，最多缩到 65%；再放不下才拆
## 返回 {size, lines, fit, font}，cut = 词拆开了；放不下返回空
static func _ja_px(base: Font, s: String, hi: int, mid: int, lo: int, max_w: float, rows: int, thin: bool) -> Dictionary:
	var cut := {}
	var ref := slim(base, hi) if thin else base   # 别的字号先拿 hi 号估（_as_w），断不出来的不量
	var w0: float = ref.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, hi).x
	var ww := word_w(ref, s, hi)
	for sz in range(hi, lo - 1, -1):
		if not cut.is_empty() and sz < ceili(hi * 0.65):
			break
		if sz < hi:
			var r := _as_w(hi, sz, max_w, s.length(), thin)
			var may := sz < mid and w0 <= r
			for n in range(2, mini(rows, 3) + 1):
				may = may or (ww <= r and _ja_cut(ref, s, hi, r, n)[1] < (9 if cut.is_empty() else 4))
			if not may:
				continue
		var f := slim(base, sz) if thin else base
		if sz < mid and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= max_w:
			return {"size": sz, "lines": PackedStringArray([s]), "fit": true, "font": f}
		if word_w(f, s, sz) > max_w:
			continue
		for n in range(2, mini(rows, 3) + 1):
			var j := _ja_rows(f, s, sz, max_w, n)
			if j[1] < 4:
				return {"size": sz, "lines": j[0], "fit": true, "font": f}
			if j[1] < 9 and cut.is_empty():
				cut = {"size": sz, "lines": j[0], "fit": true, "font": f, "cut": true}
	return cut


## 折出来的行有没有把一个外文词拆成两半（量词宽时不带连接符，引擎排的时候带，手机字体里连接符占一点宽，两边差一点就会漏；韩文「스크리｜밍」）。
static func _split_word(s: String, ls: PackedStringArray) -> bool:
	var p := 0
	for i in ls.size() - 1:
		var t := ls[i].replace(_WJ, "").replace("​", "").strip_edges()
		var q := s.find(t, p)
		if q < 0:
			continue
		p = q + t.length()
		if p > 0 and p < s.length() and _wordch(s[p - 1]) and _wordch(s[p]):
			return true
	return false


static func _wordch(c: String) -> bool:
	return _hangul(c.unicode_at(0)) or c.is_valid_int() or c.to_lower() != c.to_upper()


## 平假名 0、片假名（含长音）1、汉字 2、其他（字母、数字、符号）3
static func _ja_kind(c: int) -> int:
	return 0 if c >= 0x3041 and c <= 0x309F else 1 if c >= 0x30A1 and c <= 0x30FE else 2 if c >= 0x4E00 and c <= 0x9FFF or c == 0x3005 else 3


# ---------------------------------------------------------------- 面板
## 通用面板：统一走 frame。accent 给了就作为强调色并带外发光
static func panel(ci: CanvasItem, r: Rect2, fill := BG, border := LINE, cut := 10.0, accent := Color(0, 0, 0, 0), vines_seed := 0, t := 0.0) -> void:
	var main := accent if accent.a > 0.0 else Color(border.r, border.g, border.b, 1.0)
	frame(ci, r, main, {"alpha": clampf(fill.a / 0.86, 0.3, 1.0), "glow": 0.6 if accent.a > 0.0 else 0.0})


## A 风格面板：炭灰半透明平面（上略亮下略暗）+ 顶部一线高光 + 1px 细边，左上角一小段强调色。
## glow > 0（悬停 / 选中）：细边换成强调色并加外晕。旧参数 cut / bracket / vines / t 仍接受，不再画切角与藤蔓。
static func frame(ci: CanvasItem, r: Rect2, accent := CYAN, opts := {}) -> void:
	var a: float = opts.get("alpha", 1.0)
	var glow_k: float = opts.get("glow", 0.0)
	if glow_k > 0.0:
		for k in 3:
			ci.draw_rect(r.grow(2.0 + k * 3.0), Color(accent.r, accent.g, accent.b, (0.12 - k * 0.035) * glow_k * a), false, 3.0)
	var top := Color(0.118, 0.129, 0.153, 0.93 * a)
	var bot := Color(0.059, 0.067, 0.082, 0.93 * a)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.13 * a))
	var edge := Color(1, 1, 1, 0.12).lerp(Color(accent.r, accent.g, accent.b, 0.4), 0.25)
	if glow_k > 0.4:
		edge = Color(accent.r, accent.g, accent.b, 0.95)
	ci.draw_rect(r, Color(edge.r, edge.g, edge.b, edge.a * a), false, 1.0)
	# 左上角强调色短线（分类色提示）
	ci.draw_rect(Rect2(r.position, Vector2(minf(14.0, r.size.x * 0.3), 2)), Color(accent.r, accent.g, accent.b, 0.9 * a))


## 藤蔓（旧深海风装饰；A 风格不再调用，保留函数以免旧代码报错）
static func vines(_ci: CanvasItem, _r: Rect2, _seed: int, _t: float, _k := 1.0) -> void:
	pass


## 小标签头（原作「目标生命值 / 指挥等级」）：彩色底 + 白字，放在数值上方；返回宽度
static func tab(ci: CanvasItem, font: Font, pos: Vector2, s: String, bg: Color, size := 11) -> float:
	s = Loc.short(s)   # 本地化（docs/276 §10）：中文模式原样返回
	size = _ks(ci, size)
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 12.0
	if sink != null:
		sink.rect(Rect2(pos, Vector2(w, size + 6)), bg)
	else:
		ci.draw_rect(Rect2(pos, Vector2(w, size + 6)), bg)
	if tq != null:
		var tf := func(): ci.draw_string(font, pos + Vector2(6, size + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, bg.a))
		if tq is Array:
			tq.append(tf)
		else:
			tq.add(false, TextQ.key(font, size), tf)
	else:
		ci.draw_string(font, pos + Vector2(6, size + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, bg.a))
	return w


## 节点标签条（原作地图上的「COMBAT OPS. ✕ 虫群横行」）：左段彩色底 + 压缩斜体英文，右段暗底中文；返回宽度
static func strip(ci: CanvasItem, font: Font, pos: Vector2, en_s: String, cn: String, col: Color, cn_col := TEXT, size := 12, bg := Color(0.0, 0.0, 0.0, 0.6)) -> float:
	cn = Loc.s(cn)   # 本地化（docs/276 §10）：中文模式原样返回
	if Loc.en() and cn.to_upper() == en_s.to_upper():
		cn = ""   # 英文版：英文小标与译名相同时只写一次（docs/276 §2.6 第 5 条）
	size = _ks(ci, size)
	var cf := cond(font, true)
	var h := size + 8.0
	var ew := cf.get_string_size(en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, size - 1).x + 13.0 if en_s != "" else 0.0
	var cw := font.get_string_size(cn, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 15.0 if cn != "" else 0.0
	if sink != null and tq != null:
		sink.rect(Rect2(pos, Vector2(ew + cw, h)), Color(bg.r, bg.g, bg.b, bg.a * col.a))
		if en_s != "":
			sink.rect(Rect2(pos, Vector2(ew, h)), col)
		if tq is Array:
			tq.append(func(): _strip_text(ci, font, cf, pos, h, ew, en_s, cn, col, cn_col, size))
		else:
			if en_s != "":
				tq.add(false, TextQ.key(cf, size - 1), func(): _strip_text(ci, font, cf, pos, h, ew, en_s, "", col, cn_col, size))
			if cn != "":
				tq.add(false, TextQ.key(font, size), func(): _strip_text(ci, font, cf, pos, h, ew, "", cn, col, cn_col, size))
		return ew + cw
	ci.draw_rect(Rect2(pos, Vector2(ew + cw, h)), Color(bg.r, bg.g, bg.b, bg.a * col.a))
	if en_s != "":
		ci.draw_rect(Rect2(pos, Vector2(ew, h)), col)
	_strip_text(ci, font, cf, pos, h, ew, en_s, cn, col, cn_col, size)
	return ew + cw


static var _tights := {}
## 只有英文小标的标签条，缩进 max_w 里（docs/276 §16.7，外文用）。返回宽度
static func strip_en(ci: CanvasItem, font: Font, pos: Vector2, en_s: String, col: Color, size: int, max_w: float) -> float:
	size = _ks(ci, size)
	var cf := cond(font, true)
	var px := size - 1
	var pad := 6.0
	if cf.get_string_size(en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 13.0 > max_w:   # 先收字距和左右的留白，再缩字，不小于 85%
		if not _tights.has(font):
			var fv := cf.duplicate() as FontVariation
			fv.spacing_glyph = -1
			_tights[font] = fv
		cf = _tights[font]
		pad = 5.0
		while px > ceili((size - 1) * 0.85) and cf.get_string_size(en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 10.0 > max_w:
			px -= 1
	var w := cf.get_string_size(en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + (13.0 if pad > 5.0 else 10.0)
	ci.draw_rect(Rect2(pos, Vector2(w, size + 8.0)), col)
	ci.draw_string(cf, pos + Vector2(pad, size / 2.0 + 4.0 + px * 0.36), en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.04, 0.07, 0.08, col.a) if col.get_luminance() > 0.45 else Color(1, 1, 1, col.a))
	return w


static func _strip_text(ci: CanvasItem, font: Font, cf: Font, pos: Vector2, h: float, ew: float, en_s: String, cn: String, col: Color, cn_col: Color, size: int) -> void:
	if en_s != "":
		var ink := Color(0.04, 0.07, 0.08, col.a) if col.get_luminance() > 0.45 else Color(1, 1, 1, col.a)
		ci.draw_string(cf, pos + Vector2(6, h - 5), en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, size - 1, ink)
	if cn != "":
		ci.draw_string(font, pos + Vector2(ew + 7, h - 5), cn, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(cn_col.r, cn_col.g, cn_col.b, cn_col.a * col.a))


## 标签片：暗底 + 左侧色条 + 文字，返回宽度
static func chip(ci: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size := 12) -> float:
	s = Loc.short(s)   # 本地化（docs/276 §10）：中文模式原样返回
	return _chip(ci, font, pos, s, col, _ks(ci, size))


## 外文用：chip 的限宽版（docs/276 §16.7）：放不下先换压缩字、缩字，再在片里折两行，不伸出 max_w。返回宽度
static func chip_w(ci: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size: int, max_w: float) -> float:
	s = Loc.short(s)
	var hi := _ks(ci, size)
	var f := word_fit(font, s, hi, max_w - 16.0, ceili(hi * 0.85))
	if f[2] <= max_w - 16.0:
		return _chip(ci, f[0], pos, s, col, f[1])
	var rf := rows_px(font, s, ceili(hi * 0.85), max_w - 16.0, 2, ceili(hi * 0.85), true, true)
	return _chip_rows(ci, rf.font, pos, rf, col)


## 折了行的标签片：f = rows_px 的结果；pos 左上。返回宽度
static func _chip_rows(ci: CanvasItem, font: Font, pos: Vector2, f: Dictionary, col: Color) -> float:
	var wh := Vector2(f.w + 16.0, f.size + 8.0 + (f.lines.size() - 1) * float(f.lh))
	ci.draw_rect(Rect2(pos, wh), Color(0.03, 0.035, 0.045, 0.8 * col.a))
	ci.draw_rect(Rect2(pos, Vector2(3, wh.y)), col)
	draw_rows(ci, font, pos + Vector2(9, f.size + 2), f, Color(col.r, col.g, col.b, col.a).lerp(Color(TEXT.r, TEXT.g, TEXT.b, col.a), 0.3))
	return wh.x


static func _chip(ci: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size: int) -> float:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 16.0
	var r := Rect2(pos, Vector2(w, size + 8))
	ci.draw_rect(r, Color(0.03, 0.035, 0.045, 0.8 * col.a))
	ci.draw_rect(Rect2(pos, Vector2(3, size + 8)), col)
	ci.draw_string(font, pos + Vector2(9, size + 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col.r, col.g, col.b, col.a).lerp(Color(TEXT.r, TEXT.g, TEXT.b, col.a), 0.3))
	return w


## 一组标签片排成至多 rows 行、每行居中（选卡 / 商店卡片底部的作用对象）：chips = [[文字, 颜色]…]，
## bot_c 为整块的底边中点（行数变了底边不动，贴着下面的操作条）。第一行前面可带灰色小字 label；
## 放不下先去掉 label，再放不下把末尾收成「+N」，单个也放不下就截断加「…」。返回用了几行
static func chip_row(ci: CanvasItem, font: Font, bot_c: Vector2, chips: Array, max_w: float, rows := 1, label := "", size := 11, a := 1.0) -> int:
	label = Loc.short(label)   # 本地化（docs/276 §10）：行首小标签（影响 / 流派）
	if chips.is_empty():
		return 0
	size = _ks(ci, size)
	var lay := _chip_layout(font, chips, max_w, rows, label, size)
	if Loc.on():   # 外文：先换压缩字、缩字，再收「+N」；单个片比整行宽就在片里折两行（docs/276 §16.7）
		lay = _chip_layout_loc(font, chips, max_w, rows, label, size)
		font = lay.font
		size = lay.size
		if lay.has("wrap"):
			var f: Dictionary = lay.wrap
			var c0: Color = chips[0][1]
			_chip_rows(ci, font, Vector2(bot_c.x - (f.w + 16.0) / 2.0, bot_c.y - size - 8.0 - (f.lines.size() - 1) * float(f.lh)).round(), f, Color(c0.r, c0.g, c0.b, c0.a * a))
			return f.lines.size()
	var packed: Array = lay.packed
	var lw: float = lay.lw
	var h := size + 8.0
	var y0: float = bot_c.y - packed.size() * (h + 4.0) + 4.0
	for j in packed.size():
		var row: Array = packed[j]
		var w := (lw if j == 0 else 0.0) + 4.0 * (row.size() - 1)
		for it in row:
			w += it[2]
		var p := Vector2(bot_c.x - w / 2.0, y0 + j * (h + 4.0)).round()
		if j == 0 and lw > 0.0:
			ci.draw_string(font, p + Vector2(0, size + 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(SUB.r, SUB.g, SUB.b, a))
			p.x += lw
		for it in row:
			if it.size() > 3:
				# 「+N」：细边框
				ci.draw_rect(Rect2(p, Vector2(it[2], h)), Color(1, 1, 1, 0.22 * a), false, 1.0)
				ci.draw_string(font, p + Vector2(6, size + 2), it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(SUB.r, SUB.g, SUB.b, a))
			else:
				var col: Color = it[1]
				_chip(ci, font, p, it[0], Color(col.r, col.g, col.b, col.a * a), size)
			p.x += it[2] + 4.0
	return packed.size()


## chip_row 能否不收起（不出现「+N」、不截断）地放下全部标签片；放不下时调用方可以在悬停提示里列全
static func chip_fits(font: Font, chips: Array, max_w: float, rows := 1, size := 11) -> bool:
	if Loc.on() and not chips.is_empty():
		return not _chip_layout_loc(font, chips, max_w, rows, "", fs(size)).get("cut", false)
	return chips.is_empty() or not _pack_chips(_chip_items(font, chips, fs(size)), max_w, rows, 0.0).is_empty()


## 外文用：chip_row 实际占的高（一个片折成两行时比「行数 × 行高」高）；参数同 chip_fits，没有标签返回 0
static func chip_rows_h(font: Font, chips: Array, max_w: float, rows := 1, size := 11) -> float:
	if chips.is_empty():
		return 0.0
	var l := _chip_layout_loc(font, chips, max_w, rows, "", fs(size))
	if l.has("wrap"):
		return float(l.size) + 8.0 + (l.wrap.lines.size() - 1) * float(l.wrap.lh)
	return l.packed.size() * (float(l.size) + 12.0) - 4.0


static func _chip_items(font: Font, chips: Array, size: int) -> Array:
	return chips.map(func(c): return [Loc.short(str(c[0])), c[1], font.get_string_size(Loc.short(str(c[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 16.0])


## 外文的 chip_row 排版：原字号 → 窄体 → 窄体缩到 92% / 85%，哪一档能不收「+N」放下就用哪一档；都不行才收「+N」（cut）；
## 单个片比整行宽：wrap = 折两行的排版。返回 _chip_layout 的字段 + font / size（只读）。一张卡每帧要排两三遍，结果记住，超过 128 条整表清空
static var _chip_cache := {}
static func _chip_layout_loc(font: Font, chips: Array, max_w: float, rows: int, label: String, size: int) -> Dictionary:
	var key := "%d|%d|%d|%.2f|%s|%s|%s" % [font.get_instance_id(), size, rows, max_w, Loc.lang, label, chips]
	var hit = _chip_cache.get(key)
	if hit != null:
		return hit
	if _chip_cache.size() >= 128:
		_chip_cache.clear()
	var res := _chip_pack_loc(font, chips, max_w, rows, label, size)
	_chip_cache[key] = res
	return res


static func _chip_pack_loc(font: Font, chips: Array, max_w: float, rows: int, label: String, size: int) -> Dictionary:
	var sz := ceili(size * 0.85)
	var cf := slim(font, sz)
	for p in [[font, size], [slim(font, size), size], [slim(font, ceili(size * 0.92)), ceili(size * 0.92)], [cf, sz, true]]:
		if p.size() > 2 and rows > 1 and chips.size() == 1:
			var two := _chip_two(font, Loc.short(str(chips[0][0])), max_w - 16.0, size)
			if not two.is_empty():
				return {"packed": [], "lw": 0.0, "font": two.font, "size": two.size, "wrap": two}
		var items := _chip_items(p[0], chips, p[1])
		for lw in ([p[0].get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, p[1]).x + 6.0, 0.0] if label != "" else [0.0]):
			var packed := _pack_chips(items, max_w, rows, lw)
			if not packed.is_empty():
				return {"packed": packed, "lw": lw, "font": p[0], "size": p[1]}
	var it2 := _chip_items(cf, chips, sz)
	for k in range(it2.size() - 1, 0, -1):
		var more := "+%d" % (it2.size() - k)
		var packed := _pack_chips(it2.slice(0, k) + [[more, SUB, cf.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 12.0, true]], max_w, rows, 0.0)
		if not packed.is_empty():
			return {"packed": packed, "lw": 0.0, "font": cf, "size": sz, "cut": true}
	var f := rows_px(font, it2[0][0], sz, max_w - 13.0, 2, sz, true, true)   # 右边留白收 3：「No Multi-Shot Firepower / Operator in squad」折两行就够，少占一行说明
	if not f.fit:
		f = rows_px(font, it2[0][0], sz, max_w - 13.0, 3, sz, true, true)
	return {"packed": [], "lw": 0.0, "font": f.font, "size": f.size, "wrap": f, "cut": it2.size() > 1}


## 只有一枚、一行写不下的长标签：按原字号折成两行，比一行缩到 85% 好认；带箭头的（「编队无术师 → 成长三选一」）在箭头前断。
## 返回 rows_px 的字段；折了也放不下返回空
static func _chip_two(font: Font, s: String, max_w: float, size: int) -> Dictionary:
	var at := s.find(" → ")
	for px in [size, ceili(size * 0.92)]:
		for thin in [false, true]:
			if at < 0:
				var r := rows_px(font, s, px, max_w, 2, px, true, thin)
				if r.fit and not r.get("cut", false):
					return r
				continue
			var f: Font = slim(font, px) if thin else font
			var ls := PackedStringArray([s.left(at), s.substr(at + 1)])
			var w := maxf(f.get_string_size(ls[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, f.get_string_size(ls[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
			if w <= max_w:
				return {"font": f, "size": px, "lines": ls, "lh": roundf(px * 1.3), "w": w, "fit": true}
	return {}


## chip_row 的排版：{packed: 每行的标签片 [文字, 颜色, 宽度, (是「+N」)], lw: 第一行 label 占的宽度（去掉了为 0）}
static func _chip_layout(font: Font, chips: Array, max_w: float, rows: int, label: String, size: int) -> Dictionary:
	var items := _chip_items(font, chips, size)
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 6.0 if label != "" else 0.0
	var packed := _pack_chips(items, max_w, rows, lw)
	if packed.is_empty() and lw > 0.0:
		lw = 0.0
		packed = _pack_chips(items, max_w, rows, 0.0)
	var k := items.size() - 1
	while packed.is_empty() and k >= 1:
		var more := "+%d" % (items.size() - k)
		packed = _pack_chips(items.slice(0, k) + [[more, SUB, font.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 12.0, true]], max_w, rows, 0.0)
		k -= 1
	if packed.is_empty():
		var fl := _fit_line(font, items[0][0], size, max_w - 16.0, size)
		packed = [[[fl[0], items[0][1], font.get_string_size(fl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 16.0]]]
	return {"packed": packed, "lw": lw}


## chip_row 的排版：按顺序装进至多 rows 行（第一行先让出 label 的宽度）；装不下返回空数组
static func _pack_chips(items: Array, max_w: float, rows: int, lw: float) -> Array:
	var out: Array = [[]]
	var x := lw
	for it in items:
		var need: float = it[2] + (4.0 if not out[-1].is_empty() else 0.0)
		if x + need > max_w and not out[-1].is_empty():
			if out.size() >= rows:
				return []
			out.append([])
			x = 0.0
			need = it[2]
		if x + need > max_w:
			return []
		out[-1].append(it)
		x += need
	return out


## 按键牌：细边框里的按键名（SPACE / Esc / 1）；返回宽度
## 按钮上的按键牌（10-31 TA 审阅 docs/208 H7：按钮文字里不夹键名、卡面价签不写 [n]）：按钮左内侧一个小按键牌（细框 + 大写键名），
## 不和文字混写；inset = 离按钮左沿的距离（平行四边形按钮要让开斜边）。触屏不画，key 为空不画
static func btn_key(ci: CanvasItem, font: Font, r: Rect2, key: String, col := SUB, size := 10, inset := 10.0) -> void:
	if key == "" or _touch_ui():
		return
	var k := key.to_upper()
	keycap(ci, font, Vector2(r.position.x + inset, r.get_center().y - (_ks(ci, size) + 7) / 2.0), k, col, size)


## btn_key 会画的按键牌有多宽；不画（空键名 / 触屏）时 0
static func key_w(ci: CanvasItem, font: Font, key: String, size := 10) -> float:
	return 0.0 if key == "" or _touch_ui() else cond(font).get_string_size(key.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, _ks(ci, size)).x + 12.0


## btn_key 画了按键牌时，按钮字该往右让多少（11-01 巡检：10-31 加的左内侧按键牌有几处贴着居中的「返回」）；不画按键牌（空键名 / 触屏）时 0
static func key_shift(key: String, px: float) -> float:
	return px if key != "" and not _touch_ui() else 0.0


## 触屏界面（Pad.touch_ui）：ui.gd 也给不带自动加载的测试脚本用，这里按节点名找 Pad，找不到当作非触屏
static func _touch_ui() -> bool:
	var ml := Engine.get_main_loop()
	var pad: Node = (ml as SceneTree).root.get_node_or_null("Pad") if ml is SceneTree else null
	return pad != null and pad.touch_ui()


## 「标签  键名」拆成 [标签, 键名]（两个以上空格分隔；没有键名返回 [s, ""]）
static func split_key(s: String) -> Array:
	var i := s.find("  ")
	if i < 0:
		return [s, ""]
	return [s.substr(0, i).strip_edges(), s.substr(i).strip_edges()]


static func keycap(ci: CanvasItem, font: Font, pos: Vector2, key: String, col := TEXT, size := 11) -> float:
	size = _ks(ci, size)
	var w := cond(font).get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 12.0
	if sink != null and tq != null:
		sink.frame(Rect2(pos, Vector2(w, size + 7)), Color(col.r, col.g, col.b, 0.55 * col.a), 1.0)
		var kf := func(): ci.draw_string(cond(font), pos + Vector2(6, size + 2), key, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		if tq is Array:
			tq.append(kf)
		else:
			tq.add(false, TextQ.key(cond(font), size), kf)
		return w
	ci.draw_rect(Rect2(pos, Vector2(w, size + 7)), Color(col.r, col.g, col.b, 0.55 * col.a), false, 1.0)
	ci.draw_string(cond(font), pos + Vector2(6, size + 2), key, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w


## A 风格按钮：kind = "primary"（青底深字）/ "normal"（钢蓝半透明底）/ "outline"（暗底细边）/ "off"（禁用）
static func button(ci: CanvasItem, font: Font, r: Rect2, s: String, kind := "normal", hot := false, size := 15, a := 1.0) -> void:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	size = _ks(ci, size)
	var fg := Color(1, 1, 1, a)
	match kind:
		"primary":
			ci.draw_rect(r, Color(CYAN.r, CYAN.g, CYAN.b, a))
			fg = Color(0.04, 0.07, 0.09, a)
		"normal":
			ci.draw_rect(r, Color(STEEL.r, STEEL.g, STEEL.b, (0.55 if hot else 0.38) * a))
		"outline":
			ci.draw_rect(r, Color(0.03, 0.04, 0.05, 0.8 * a))
			ci.draw_rect(r, Color(1, 1, 1, (0.6 if hot else 0.3) * a), false, 1.0)
		_:
			ci.draw_rect(r, Color(0.2, 0.22, 0.25, 0.5 * a))
			fg = Color(SUB.r, SUB.g, SUB.b, 0.7 * a)
	if hot and kind != "off":
		ci.draw_rect(r.grow(2.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.35 * a), false, 1.0)
	ci.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y / 2.0 + size * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, fg)


# ---------------------------------------------------------------- 条 / 环 / 光环
## 细条：暗槽 + 实色填充 + 顶部高光
static func bar(ci: CanvasItem, r: Rect2, frac: float, col: Color, segments := 0) -> void:
	gbar(ci, r, frac, col, segments)


## 进度条：暗槽 + 实色填充 + 顶部高光 + 淡外晕；trail 为残影比例（掉血用）
static func gbar(ci: CanvasItem, r: Rect2, frac: float, col: Color, segments := 0, trail := -1.0) -> void:
	frac = clampf(frac, 0.0, 1.0)
	if sink != null:
		sink.rect(r, Color(1, 1, 1, 0.12 * col.a))
		if trail > frac:
			sink.rect(Rect2(r.position, Vector2(r.size.x * clampf(trail, 0.0, 1.0), r.size.y)), Color(1, 1, 1, 0.6 * col.a))
		var sfw := r.size.x * frac
		if sfw > 0.0:
			sink.rect(Rect2(r.position - Vector2(0, 1), Vector2(sfw, r.size.y + 2)), Color(col.r, col.g, col.b, 0.2 * col.a))
			sink.rect(Rect2(r.position, Vector2(sfw, r.size.y)), col)
			sink.rect(Rect2(r.position, Vector2(sfw, 1)), Color(col.lightened(0.45).r, col.lightened(0.45).g, col.lightened(0.45).b, col.a))
		if segments > 1:
			for i in range(1, segments):
				sink.rect(Rect2(Vector2(r.position.x + r.size.x * i / segments, r.position.y), Vector2(1, r.size.y)), Color(0, 0, 0, 0.45 * col.a))
		return
	ci.draw_rect(r, Color(1, 1, 1, 0.12 * col.a))
	if trail > frac:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(trail, 0.0, 1.0), r.size.y)), Color(1, 1, 1, 0.6 * col.a))
	var fw := r.size.x * frac
	if fw > 0.0:
		ci.draw_rect(Rect2(r.position - Vector2(0, 1), Vector2(fw, r.size.y + 2)), Color(col.r, col.g, col.b, 0.2 * col.a))
		ci.draw_rect(Rect2(r.position, Vector2(fw, r.size.y)), col)
		ci.draw_rect(Rect2(r.position, Vector2(fw, 1)), Color(col.lightened(0.45).r, col.lightened(0.45).g, col.lightened(0.45).b, col.a))
	if segments > 1:
		for i in range(1, segments):
			var x := r.position.x + r.size.x * i / segments
			ci.draw_rect(Rect2(Vector2(x, r.position.y), Vector2(1, r.size.y)), Color(0, 0, 0, 0.45 * col.a))


## 圆形进度环：暗底 + 外圈细轨 + 进度弧；active 时整环发光
static func ring(ci: CanvasItem, c: Vector2, rad: float, frac: float, col: Color, active := false, dim := false) -> void:
	if sink != null:
		sink.circle(c, rad, Color(0.04, 0.047, 0.059, 0.9), 32)
		sink.arc(c, rad, 0.0, TAU, 1.0, Color(1, 1, 1, 0.08 if dim else 0.2), 48)
		sink.arc(c, rad + 2.5, 0.0, TAU, 2.0, Color(1, 1, 1, 0.05 if dim else 0.12), 48)
		if not dim and frac > 0.0:
			sink.arc(c, rad + 2.5, -PI / 2.0, -PI / 2.0 + TAU * clampf(frac, 0.0, 1.0), 2.0, col, 48)
		if active:
			sink.arc(c, rad + 5.0, 0.0, TAU, 3.0, Color(col.r, col.g, col.b, 0.35), 48)
			sink.circle(c, rad - 2.0, Color(col.r, col.g, col.b, 0.14), 32)
		return
	ci.draw_circle(c, rad, Color(0.04, 0.047, 0.059, 0.9))
	ci.draw_arc(c, rad, 0.0, TAU, 48, Color(1, 1, 1, 0.08 if dim else 0.2), 1.0)
	ci.draw_arc(c, rad + 2.5, 0.0, TAU, 48, Color(1, 1, 1, 0.05 if dim else 0.12), 2.0)
	if not dim and frac > 0.0:
		var a0 := -PI / 2.0
		ci.draw_arc(c, rad + 2.5, a0, a0 + TAU * clampf(frac, 0.0, 1.0), 48, col, 2.0)
	if active:
		ci.draw_arc(c, rad + 5.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.35), 3.0)
		ci.draw_circle(c, rad - 2.0, Color(col.r, col.g, col.b, 0.14))


## 图标光环（原作「选择支援」卡：细圆环 + 放射细线）；hot 时线更长更亮并带强调色外晕
static func halo(ci: CanvasItem, c: Vector2, rad: float, col: Color, hot := false, a := 1.0) -> void:
	if hot:
		for k in 4:
			ci.draw_circle(c, rad * (1.55 - k * 0.14), Color(col.r, col.g, col.b, 0.045 * a))
	ci.draw_circle(c, rad, Color(1, 1, 1, 0.03 * a))
	ci.draw_arc(c, rad, 0.0, TAU, 64, Color(1, 1, 1, 0.24 * a), 1.0)
	var r0 := rad + 7.0
	var r1 := rad + (19.0 if hot else 14.0)
	var la := (0.55 if hot else 0.28) * a
	for i in 60:
		var d := Vector2.from_angle(TAU * i / 60.0)
		ci.draw_line(c + d * r0, c + d * r1, Color(1, 1, 1, la), 1.0)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0 + 0.13)
		ci.draw_line(c + d * (r1 + 3.0), c + d * (r1 + 11.0), Color(1, 1, 1, (0.6 if hot else 0.24) * a), 1.0)


## 图标底座（旧接口）：换成光环
static func pedestal(ci: CanvasItem, c: Vector2, rad: float, col: Color, _t: float, hot := false) -> void:
	halo(ci, c, rad, col, hot, col.a)


# ---------------------------------------------------------------- 装饰
static func diamond(ci: CanvasItem, c: Vector2, rad: float, fill: Color, border := Color(0, 0, 0, 0)) -> void:
	if sink != null:
		sink.diamond(c, rad, fill, border)
		return
	var p := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, 0), c + Vector2(0, rad), c + Vector2(-rad, 0)])
	ci.draw_colored_polygon(p, fill)
	if border.a > 0.0:
		p.append(p[0])
		ci.draw_polyline(p, border, 1.0)


## 横向装饰线：细线中间一个小菱形
static func rule(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var m := (a + b) / 2.0
	ci.draw_line(a, m - Vector2(7, 0), Color(col.r, col.g, col.b, col.a * 0.7), 1.0)
	ci.draw_line(m + Vector2(7, 0), b, Color(col.r, col.g, col.b, col.a * 0.7), 1.0)
	diamond(ci, m, 3.0, col)


## 渐隐细线（从 a 到 b 透明度由 a0 过渡到 a1）
static func hairline(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, a0 := 0.4, a1 := 0.0) -> void:
	ci.draw_polygon(PackedVector2Array([a - Vector2(0, 0.5), b - Vector2(0, 0.5), b + Vector2(0, 0.5), a + Vector2(0, 0.5)]),
		PackedColorArray([Color(col.r, col.g, col.b, a0), Color(col.r, col.g, col.b, a1), Color(col.r, col.g, col.b, a1), Color(col.r, col.g, col.b, a0)]))


## 两端渐隐的暗底带（顶栏计时、横幅用）：中间实色，左右 edge 像素内淡出
static func fade_band(ci: CanvasItem, r: Rect2, col: Color, edge := 50.0) -> void:
	var c0 := Color(col.r, col.g, col.b, 0.0)
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := r.position.y
	var y1 := r.end.y
	var e := minf(edge, r.size.x / 2.0)
	if sink != null:
		sink.quad4([Vector2(x0, y0), Vector2(x0 + e, y0), Vector2(x0 + e, y1), Vector2(x0, y1)], [c0, col, col, c0])
		sink.rect(Rect2(Vector2(x0 + e, y0), Vector2(r.size.x - 2.0 * e, r.size.y)), col)
		sink.quad4([Vector2(x1 - e, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x1 - e, y1)], [col, c0, c0, col])
		return
	ci.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + e, y0), Vector2(x0 + e, y1), Vector2(x0, y1)]), PackedColorArray([c0, col, col, c0]))
	ci.draw_rect(Rect2(Vector2(x0 + e, y0), Vector2(r.size.x - 2.0 * e, r.size.y)), col)
	ci.draw_polygon(PackedVector2Array([Vector2(x1 - e, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x1 - e, y1)]), PackedColorArray([col, c0, c0, col]))


## 面板标题（原作「选择支援」）：居中白字，两侧渐隐细线，靠近文字处各一小段粗白线
static func heading(ci: CanvasItem, font: Font, center: Vector2, s: String, size: int, _col: Color, half_w := 240.0) -> void:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var gap := tw / 2.0 + 24.0
	for sgn in [-1.0, 1.0]:
		var a := center + Vector2(sgn * gap, 0)
		var b := center + Vector2(sgn * half_w, 0)
		hairline(ci, a, b, Color(1, 1, 1), 0.42, 0.0)
		ci.draw_rect(Rect2(a + Vector2(0.0 if sgn > 0 else -14.0, -1.5), Vector2(14, 3)), Color(1, 1, 1, 0.95))
	ci.draw_string_outline(font, center + Vector2(-tw / 2.0, size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.6))
	ci.draw_string(font, center + Vector2(-tw / 2.0, size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, TEXT)


## 水波光带（旧深海风装饰；A 风格不画）
static func caustic(_ci: CanvasItem, _r: Rect2, _t: float, _col: Color) -> void:
	pass


## 四叶环（原作节点地图背景的四瓣环线），楼层名背后的淡徽记
static func quatrefoil(ci: CanvasItem, c: Vector2, s: float, col: Color, w := 1.5) -> void:
	var rp := s * 0.42
	var d := s * 0.5
	for k in 4:
		var th := k * PI / 2.0 - PI / 4.0
		var pc := c + Vector2.from_angle(th) * d
		if sink != null:
			sink.arc(pc, rp, th - deg_to_rad(140.0), th + deg_to_rad(140.0), w, col, 20)
		else:
			ci.draw_arc(pc, rp, th - deg_to_rad(140.0), th + deg_to_rad(140.0), 20, col, w)


## 线性图标（白色细线）：enemy / clock / box / ingot / pause / refresh / exit
static func icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	var h := s / 2.0
	if sink != null and kind in ["enemy", "clock", "pause"]:
		match kind:
			"enemy":
				sink.circle(c, h, Color(1.0, 0.54, 0.24, col.a), 20)
				sink.arc(c, h * 0.36, 0.0, TAU, 1.6, Color(0.1, 0.07, 0.03, col.a), 16)
				for k in 4:
					var d := Vector2.from_angle(k * PI / 2.0)
					sink.line(c + d * h * 0.55, c + d * h * 0.82, Color(0.1, 0.07, 0.03, col.a), 1.6)
			"clock":
				sink.arc(c, h - 1.0, 0.0, TAU, 1.5, col, 24)
				sink.line(c, c + Vector2(0, -h * 0.55), col, 1.5)
				sink.line(c, c + Vector2(h * 0.4, h * 0.2), col, 1.5)
			"pause":
				sink.rect(Rect2(c + Vector2(-h * 0.45, -h * 0.5), Vector2(h * 0.28, h)), col)
				sink.rect(Rect2(c + Vector2(h * 0.17, -h * 0.5), Vector2(h * 0.28, h)), col)
		return
	match kind:
		"enemy":
			ci.draw_circle(c, h, Color(1.0, 0.54, 0.24, col.a))
			ci.draw_arc(c, h * 0.36, 0.0, TAU, 16, Color(0.1, 0.07, 0.03, col.a), 1.6)
			for k in 4:
				var d := Vector2.from_angle(k * PI / 2.0)
				ci.draw_line(c + d * h * 0.55, c + d * h * 0.82, Color(0.1, 0.07, 0.03, col.a), 1.6)
		"clock":
			ci.draw_arc(c, h - 1.0, 0.0, TAU, 24, col, 1.5)
			ci.draw_line(c, c + Vector2(0, -h * 0.55), col, 1.5)
			ci.draw_line(c, c + Vector2(h * 0.4, h * 0.2), col, 1.5)
		"box":
			var r := Rect2(c - Vector2(h - 1, h * 0.4), Vector2(s - 2, h * 1.4 - 1))
			ci.draw_rect(r, col, false, 1.4)
			ci.draw_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), col, 1.2)
			ci.draw_line(Vector2(c.x, c.y), Vector2(c.x, c.y + h * 0.3), col, 1.2)
		"ingot":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h + 1), c + Vector2(h - 1, h - 2), c + Vector2(-h + 1, h - 2)]), col)
			ci.draw_line(c + Vector2(0, -h * 0.2), c + Vector2(0, h - 4), Color(0.02, 0.14, 0.1, col.a), 1.4)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.45, -h * 0.5), Vector2(h * 0.28, h)), col)
			ci.draw_rect(Rect2(c + Vector2(h * 0.17, -h * 0.5), Vector2(h * 0.28, h)), col)
		"refresh":
			ci.draw_arc(c, h - 2.0, -PI * 0.35, PI * 1.35, 24, col, 1.5)
			var tip := c + Vector2.from_angle(-PI * 0.35) * (h - 2.0)
			ci.draw_line(tip, tip + Vector2(-5, -1), col, 1.5)
			ci.draw_line(tip, tip + Vector2(0, 5), col, 1.5)
		"exit":
			ci.draw_polyline(PackedVector2Array([c + Vector2(h * 0.1, -h + 2), c + Vector2(-h + 2, -h + 2), c + Vector2(-h + 2, h - 2), c + Vector2(h * 0.1, h - 2)]), col, 1.4)
			ci.draw_line(c + Vector2(-h * 0.2, 0), c + Vector2(h - 1, 0), col, 1.4)
			ci.draw_line(c + Vector2(h - 1, 0), c + Vector2(h - 5, -4), col, 1.4)
			ci.draw_line(c + Vector2(h - 1, 0), c + Vector2(h - 5, 4), col, 1.4)


# ---------------------------------------------------------------- 墨痕（事件画面 · C 版式：灰阶炭笔插画 + 撕纸边）
## 撕纸边矩形：沿边每隔 step 左右取一个点，按 sides（t/b/l/r）决定哪几条边抖动 amp 像素
## 填充可能自交的随机多边形（撕纸边、墨团、笔刷）：能三角化就原样画；不能（顶点重合 / 自交，引擎会报
## 「Invalid polygon data, triangulation failed」）就先用 offset_polygon(0) 拆成干净的几块再画，拆开后不带 uv / 贴图
static func fill_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, uvs := PackedVector2Array(), tex: Texture2D = null) -> void:
	if pts.size() < 3:
		return
	if not Geometry2D.triangulate_polygon(pts).is_empty():
		ci.draw_colored_polygon(pts, col, uvs, tex)
		return
	for p in Geometry2D.offset_polygon(pts, 0.0):
		if p.size() >= 3 and not Geometry2D.triangulate_polygon(p).is_empty():
			ci.draw_colored_polygon(p, col)


## fill_poly 画不画得出来（拆不开、清理后也拆不开的什么都不画）
static func can_fill(pts: PackedVector2Array) -> bool:
	return not Geometry2D.triangulate_polygon(pts).is_empty() or Geometry2D.offset_polygon(pts, 0.0).any(func(p): return p.size() >= 3 and not Geometry2D.triangulate_polygon(p).is_empty())


static func jag_rect(r: Rect2, amp: float, step: float, rng: RandomNumberGenerator, sides := "tblr") -> PackedVector2Array:
	var pts := PackedVector2Array()
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var x := x0
	while x < x1 - step * 0.5:
		pts.append(Vector2(x, y0 + (rng.randf_range(-amp, amp) if sides.contains("t") else 0.0)))
		x += rng.randf_range(step * 0.5, step * 1.3)
	var y := y0
	while y < y1 - step * 0.5:
		pts.append(Vector2(x1 + (rng.randf_range(-amp, amp) if sides.contains("r") else 0.0), y))
		y += rng.randf_range(step * 0.5, step * 1.3)
	x = x1
	while x > x0 + step * 0.5:
		pts.append(Vector2(x, y1 + (rng.randf_range(-amp, amp) if sides.contains("b") else 0.0)))
		x -= rng.randf_range(step * 0.5, step * 1.3)
	y = y1
	while y > y0 + step * 0.5:
		pts.append(Vector2(x0 + (rng.randf_range(-amp, amp) if sides.contains("l") else 0.0), y))
		y -= rng.randf_range(step * 0.5, step * 1.3)
	return pts


## 笔刷横条：起笔细、行笔满、收笔略干；frac < 1 时只取前一段（按整条的粗细曲线截断）
static func brush_poly(pos: Vector2, w: float, h: float, rng: RandomNumberGenerator, frac := 1.0) -> PackedVector2Array:
	var phase := rng.randf_range(0.0, 6.0)
	var n := maxi(8, int(40.0 * frac))
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in n + 1:
		var tt := frac * i / n
		var prof := 1.0
		if tt < 0.1:
			prof = 0.3 + 0.7 * tt / 0.1
		elif tt > 0.86:
			prof = 1.0 - 0.5 * (tt - 0.86) / 0.14
		var th := h * prof * (0.9 + 0.1 * sin(tt * 23.0 + phase))
		var cy := pos.y + h / 2.0 + h * 0.08 * sin(tt * 5.0 + phase)
		var px := pos.x + w * tt
		top.append(Vector2(px, cy - th / 2.0 + rng.randf_range(-0.4, 0.4)))
		bot.append(Vector2(px, cy + th / 2.0 + rng.randf_range(-0.4, 0.4)))
	bot.reverse()
	top.append_array(bot)
	return top


## 墨圈：一笔画成、中间粗两头细、留一个缺口的圆环
static func enso(c: Vector2, r: float, th: float, rng: RandomNumberGenerator, gap := 0.5) -> PackedVector2Array:
	var a0 := rng.randf_range(0.0, TAU)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var n := 72
	for i in n + 1:
		var tt := float(i) / n
		var a := a0 + tt * (TAU - gap)
		var prof := pow(sin(PI * minf(1.0, tt * 1.08)), 0.55)
		var w := th * (0.2 + 0.8 * prof) * (0.85 + 0.15 * sin(tt * 17.0 + a0))
		var rr := r + 0.7 * sin(tt * 9.0 + a0)
		outer.append(c + Vector2.from_angle(a) * (rr + w / 2.0))
		inner.append(c + Vector2.from_angle(a) * (rr - w / 2.0))
	inner.reverse()
	outer.append_array(inner)
	return outer


## 不规则墨点（锯齿圆）
static func blob(c: Vector2, r: float, rng: RandomNumberGenerator, spikes := 0.4, n := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(c + Vector2.from_angle(TAU * i / n) * r * (1.0 + rng.randf_range(-spikes, spikes)))
	return pts


## 卷须放射徽记（原作事件画面左侧的蓝色徽记）：放射线末端卷曲成小旋涡；返回若干条折线
static func curly_lines(c: Vector2, r0: float, r1: float, n: int, curl: float, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.05, 0.05)
		var L := r1 if i % 2 == 0 else r0 + (r1 - r0) * 0.62
		var pts := PackedVector2Array()
		for s in 9:
			var tt := s / 8.0
			var rr := r0 + (L - r0) * tt
			var off := 1.1 * sin(tt * TAU + i) * tt
			pts.append(c + Vector2.from_angle(a) * rr + Vector2.from_angle(a + PI / 2.0) * off)
		var e := pts[pts.size() - 1]
		var cr := curl * (1.0 if i % 2 == 0 else 0.7)
		var left := i % 4 < 2
		var nrm := Vector2.from_angle(a + PI / 2.0) if left else Vector2.from_angle(a - PI / 2.0)
		var cc := e + nrm * cr
		var phi0 := (e - cc).angle()
		var sgn := 1.0 if left else -1.0
		for s in range(1, 13):
			var u := s / 12.0
			var phi := phi0 + sgn * u * deg_to_rad(290.0)
			pts.append(cc + Vector2.from_angle(phi) * cr * (1.0 - 0.62 * u))
		out.append(pts)
	return out


## 画卷须徽记：中心小圆 + 卷须；glow 时先画一层粗的淡色当外发光
static func curly_emblem(ci: CanvasItem, lines: Array, c: Vector2, r: float, col: Color, w := 1.5) -> void:
	for pl in lines:
		ci.draw_polyline(pl, Color(col.r, col.g, col.b, 0.22 * col.a), w + 3.0)
	ci.draw_arc(c, r * 0.26, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.22 * col.a), w + 3.0)
	for pl in lines:
		ci.draw_polyline(pl, col, w)
	ci.draw_arc(c, r * 0.26, 0.0, TAU, 24, col, w)


## 节点标签条的宽度（排版前量一下，放不下时可以只留英文）
static func strip_width(font: Font, en_s: String, cn: String, size := 12) -> float:
	cn = Loc.s(cn)   # 本地化（docs/276 §10）：中文模式原样返回
	if Loc.en() and cn.to_upper() == en_s.to_upper():
		cn = ""   # 英文版：英文小标与译名相同时只写一次（docs/276 §2.6 第 5 条）
	size = fs(size)
	var ew := cond(font, true).get_string_size(en_s, HORIZONTAL_ALIGNMENT_LEFT, -1, size - 1).x + 13.0 if en_s != "" else 0.0
	var cw := font.get_string_size(cn, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 15.0 if cn != "" else 0.0
	return ew + cw


# ---------------------------------------------------------------- 文字排版（按像素宽度折行，放不下时先缩字号，最后才截断加「…」）
## 按像素宽度折行（中文按字断行，遵守 soft() 的标点规则）；\n 分段。返回每一行的文字。
## 防孤字：某段末行只剩一两个字（多为「字 + 句号」）时，把这段收窄一到四个字宽重排，行数不变才采用（不会让文字变高）
static func wrap_lines(font: Font, s: String, size: int, width: float) -> PackedStringArray:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	return _wrap_lines(font, s, fs(size), width)


## 折行结果缓存（10-25 帧率审计：属性面板 / 精英化演出 / 选人技能行 / 图鉴每帧对同一段静态文字重排，fit 一次要试几个字号、每个字号新建 TextParagraph）。
## 键 = 字体 + 文字 + 字号 + 宽度；超过 512 条整表清空。PackedStringArray 按值传，调用方改不到缓存里的
static var _wrap_cache := {}

static func _wrap_lines(font: Font, s: String, size: int, width: float) -> PackedStringArray:
	var key := "%d|%d|%.3f|%s" % [font.get_instance_id(), size, width, s]
	var hit = _wrap_cache.get(key)
	if hit != null:
		return hit
	var res := _wrap_lines_raw(font, s, size, width)
	if _wrap_cache.size() >= 512:
		_wrap_cache.clear()
	_wrap_cache[key] = res
	return res


static func _wrap_lines_raw(font: Font, s: String, size: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	for para in s.split("\n"):
		var sp := soft(para)
		if sp.strip_edges() == "":
			out.append("")
			continue
		var pl := _wrap_para(font, sp, size, width)
		if pl.size() >= 2 and pl[pl.size() - 1].length() <= 2:
			for k in range(1, 5):
				var alt := _wrap_para(font, sp, size, width - k * size)
				if alt.size() == pl.size() and alt[alt.size() - 1].length() > 2 and not (Loc.on() and _split_word(para, alt)):   # 外文：宁可末行短，不为它拆词（docs/276 §16.7）
					pl = alt
					break
		out.append_array(pl)
	return out


## 外文用：译好的一段按实际像素字号折行（不再查表）；同 wrap_lines 走缓存
static func wrap_px(font: Font, s: String, px: int, width: float) -> PackedStringArray:
	return _wrap_lines(font, s, px, width)


static func _wrap_para(font: Font, sp: String, size: int, width: float, again := true) -> PackedStringArray:
	var p := TextParagraph.new()
	p.break_flags = BRK
	p.width = width
	p.add_string(sp, font, size)
	var out := PackedStringArray()
	for i in p.get_line_count():
		var rg: Vector2i = p.get_line_range(i)
		out.append(sp.substr(rg.x, rg.y - rg.x).replace("​", "").replace(_WJ, "").strip_edges())
	if again and Loc.on() and sp.contains(_WJ):   # 收窄的字体给每个连接符也减了字距，排出来的行会宽一两个像素，引擎就把末字裁掉：按多出的量再排一遍
		var w := 0.0
		for ln in out:
			w = maxf(w, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		if w > width:
			return _wrap_para(font, sp, size, width - (w - width) - 1.0, false)
	return out


## 把文字排进 width × max_h：从 sizes（由大到小）里挑最大的能整段放下的字号；
## 最小字号也放不下时截断，末行加「…」（fit = false，调用方可以另给悬停提示）。
## 返回 {size, lines, lh（行高）, h（总高）, fit}
static func fit(font: Font, s: String, width: float, max_h: float, sizes: Array = [13, 12, 11], gap := 0.0) -> Dictionary:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	if Loc.on() and sizes.size() > 0:   # 英文 / 日文都比中文长：字号表补一档
		var lo := int(sizes[-1]) - 1
		if lo >= ceili(int(sizes[0]) * 0.85):
			sizes = sizes + [lo]
	var res := {}
	for fs0 in sizes:
		var sz := fs(int(fs0))
		var lines := _wrap_lines(font, s, sz, width)
		var lh: float = font.get_height(sz) + gap
		var n := maxi(1, int(floor((max_h + gap) / lh)))
		res = {"size": sz, "lines": lines, "lh": lh, "n": n, "fit": lines.size() <= n}
		if lines.size() <= n:
			res.h = lines.size() * lh
			if Loc.on() and fs0 != sizes[-1] and _word_over(font, s, sz, width):
				continue   # 外文：最长的单词比行还宽（会从中间断开）就再缩一档
			return res
	var ls: PackedStringArray = res.lines
	var nn: int = res.n
	if ls.size() > nn:
		ls = ls.slice(0, nn)
		var last := ls[nn - 1]
		while last.length() > 0 and font.get_string_size(last + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, res.size).x > width:
			last = last.substr(0, last.length() - 1)
		if Loc.on():
			last = _whole_word(last, ls[nn - 1])
		ls[nn - 1] = last + "…"
	res.lines = ls
	res.h = ls.size() * float(res.lh)
	return res


## 这段外文在这个字号下有没有比行还宽的单词（结果缓存，fit 每帧都会调到）
static var _word_cache := {}
static func _word_over(font: Font, s: String, size: int, width: float) -> bool:
	var key := "%d|%d|%s" % [font.get_instance_id(), size, s]
	if not _word_cache.has(key):
		if _word_cache.size() >= 512:
			_word_cache.clear()
		_word_cache[key] = word_w(font, s, size)
	return float(_word_cache[key]) > width


## 画 fit() 排好的文字；pos 是第一行的顶边。align / width 同 draw_string。返回占用高度
static func draw_fit(ci: CanvasItem, font: Font, pos: Vector2, f: Dictionary, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> float:
	var y := pos.y
	var asc := font.get_ascent(f.size)
	for ln in f.lines:
		ci.draw_string(font, Vector2(pos.x, y + asc), ln, align, width, f.size, col)
		y += f.lh
	return y - pos.y


## 单行文字限宽：太宽先缩字号（最小 min_size），还放不下就截断加「…」
static func text_fit(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, max_w: float, min_size := 10) -> void:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	var fl := _fit_line(font, s, _ks(ci, size), max_w, _ks(ci, min_size))
	ci.draw_string(font, pos, fl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fl[1], col)


## text_fit 的排版部分：返回 [文字, 字号]
static func fit_line(font: Font, s: String, size: int, max_w: float, min_size := 10) -> Array:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	return _fit_line(font, s, fs(size), max_w, fs(min_size))


static func _fit_line(font: Font, s: String, size: int, max_w: float, min_size: int) -> Array:
	if Loc.on():
		min_size = mini(min_size, ceili(size * 0.85))   # 英文 / 日文版：缩字号下限放宽到原字号 85%（docs/276 §9 第 3 条）
	# 结果同「从 size 每次减 1 直到放得下」，但先按宽度比例估一个字号再上下微调：每量一个字号，字体就把这串字按该字号光栅化进一套缓存页，
	# 寻访揭示页 110 号名字逐号量到 60 多号会留下几十套大字号缓存（11-16 安卓首次十连 WASM 堆扩容，docs/349）
	var sz := size
	var w0: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if w0 > max_w and sz > min_size:
		sz = clampi(floori(size * max_w / w0), min_size, size - 1)
		while sz > min_size and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
			sz -= 1
		while sz + 1 < size and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz + 1).x <= max_w:
			sz += 1
	var t := s
	if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
		while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
			t = t.substr(0, t.length() - 1)
		if Loc.on():
			t = _whole_word(t, s)
		t += "…"
	return [t, sz]


## 外文从大到小找放得下的字号时用（docs/276 §16.7）。每量一个字号，字体就留下一套那个字号的字形缓存，不还回来（docs/349），所以肯定放不下的字号不量：
## 拿已经量过的 z0 号当样子，返回 z 号的 max_w 相当于 z0 号的多宽。z0 号都放不进这么宽的，z 号一定放不下。
## 宽和字号成比例，差在每个字取整（最多半像素）和窄体的字距分档，按 n 个字留余量（四个字以内按最坏的留，字多了取整有大有小、互相抵消）；选出来的字号和逐号量的一样
static func _as_w(z0: int, z: int, max_w: float, n: int, thin := false) -> float:
	var k := float(z) / z0
	var e := 0.5 + 0.5 * k
	if thin:
		var a := Vector2(_slim_sp(z)) - Vector2(_slim_sp(z0)) * k
		e += maxf(0.0, maxf(a.x, a.y))
	return (max_w + e * minf(n, 0.6 * n + 1.6)) / k


## 从 hi 到 lo 第一个能一行放进 max_w 的字号；都放不下返回 0。thin = 用窄体
static func _line_px(font: Font, s: String, hi: int, lo: int, max_w: float, thin := false) -> int:
	var w0 := 0.0
	for z in range(hi, lo - 1, -1):
		if z < hi and w0 > _as_w(hi, z, max_w, s.length(), thin):
			continue
		var w: float = (slim(font, z) if thin else font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
		if w <= max_w:
			return z
		if z == hi:
			w0 = w
	return 0


## 外文截断用（docs/276 §16.7）：t 是 s 的前一截。切在单词中间就退到前一个空格（要退掉一半以上就不退；日文没有空格，照旧按字切）
static func _whole_word(t: String, s: String) -> String:
	if t.length() < s.length() and s[t.length()] != " ":
		var k := t.rfind(" ")
		if k * 2 > t.length():
			t = t.substr(0, k)
	return t.rstrip(" ,、，")


## 外文卡面说明（docs/276 §16.7）：整段放得下就写整段；放不下只写前面放得下的整句，后面接「…」（one = 手机卡：只取第一句，不接「…」，卡上有「详情」键）。
## 第一句也放不下：先去掉括号里的补充，再在逗号 / 冒号处取放得下的最长前半句（原句有数字时要带数字，不能只剩条件）。
## 都不行返回 ""（调用方照旧）。ok(t) = 这段放不放得下
static func face_text(desc: String, ok: Callable, one := false) -> String:
	var s: String = Loc.s(desc).strip_edges()
	var se := _sents(s)
	var ends: Array = se[0]
	var tail: Array = se[1]
	if not one:
		if ok.call(s):
			return s
		for k in range(ends.size() - 2, -1, -1):
			var t: String = s.substr(0, ends[k]).strip_edges()
			t += str(tail[k]) + ("" if str(tail[k]) in ["。", "；"] else " " + _WJ) + "…"   # 「…」不单独占一行
			if ok.call(t):
				return t
	var first := s.substr(0, ends[0]).strip_edges().trim_suffix(".")
	if one and first != "" and ok.call(first):
		return first
	var bare := _no_paren(first)
	var more := "" if one else " " + _WJ + "…"
	if bare != "" and bare != first and ok.call(bare + more) and _has_num(bare) == _has_num(first):
		return bare + more
	for src in [first, bare]:
		var cuts: Array = []
		var dp := _depths(src)
		for i in src.length():
			var c: String = src[i]
			if dp[i] == 0 and (c == "、" or c == "：" or ((c == "," or c == ":") and src.substr(i + 1, 1) == " ")) and not _in_list(src.substr(i)):
				cuts.append(i)
		for k in range(cuts.size() - 1, -1, -1):
			var head: String = src.substr(0, cuts[k]).strip_edges()
			if (_has_num(head) or not _has_num(src)) and not cond_only_loc(head) and ok.call(head + more):
				return head + more
	return ""


## face_text 给的这段写到了第一句的句末没有（去掉括号的也算）；停在逗号 / 冒号的不算
static func face_whole(desc: String, part: String) -> bool:
	if part == "":
		return false
	var s: String = Loc.s(desc).strip_edges()
	var first: String = s.substr(0, _sents(s)[0][0]).strip_edges().trim_suffix(".")
	return part.begins_with(first) or part.begins_with(_no_paren(first))


static func _no_paren(t: String) -> String:
	var bare := RegEx.create_from_string(" ?（[^）]*）| ?\\([^)]*\\)").sub(t, "", true).strip_edges()
	return bare if bare != "" else t


## 外文说明分句：[括号 / 引号外每句结束的位置（不含句号 / 分号）, 接在这句后面的标点]
static func _sents(s: String) -> Array:
	var ends: Array = []
	var tail: Array = []
	var dp := _depths(s)
	for i in s.length():
		if dp[i] > 0:
			continue
		var c := s[i]
		var nx := s.substr(i + 1, 1)
		if c == "\n" or c == "。" or c == "；" or ((c == ";" or c == ".") and nx == " " and not s.substr(maxi(0, i - 3), 3).to_lower() in [" lv", " no", " vs", "rox"]):
			ends.append(i)
			tail.append(c if c != "\n" else "")
		elif (c == "'" or c == "\"") and i > 0 and s[i - 1] == "." and nx == " ":   # 整句在引号里：「'….' 」
			ends.append(i + 1)
			tail.append("")
	if ends.is_empty() or ends[-1] < s.length() - 1:
		ends.append(s.length())
		tail.append("")
	return [ends, tail]


## 每个字外面套着几层括号 / 引号（收尾的那个算在外面）。半角引号：前面是空格或开头才算开，后面不是拉丁字母才算收（撇号不算）；对不上就只数括号
static func _depths(s: String, quotes := true) -> PackedInt32Array:
	var out := PackedInt32Array()
	var d := 0
	var q := ""
	for i in s.length():
		var c := s[i]
		if c == "(" or c == "（" or (quotes and (c == "「" or c == "『")):
			d += 1
		elif c == ")" or c == "）" or (quotes and (c == "」" or c == "』")):
			d = maxi(0, d - 1)
		elif quotes and (c == "'" or c == "\""):
			if q == "" and (i == 0 or s[i - 1] in [" ", "(", "（", "\n"]):
				q = c
				d += 1
			elif q == c:
				var n := s.unicode_at(i + 1) if i + 1 < s.length() else 0
				if not (n > 0x40 and n < 0x250 and String.chr(n).to_upper() != String.chr(n).to_lower()):
					q = ""
					d = maxi(0, d - 1)
		out.append(d)
	return _depths(s, false) if quotes and d > 0 else out


## 切口后面还在列举：「スタン、バインド、または減速」「Stun, Bind, or Slow」
static var _re_list: RegEx
static func _in_list(rest: String) -> bool:
	if _re_list == null:
		_re_list = RegEx.create_from_string("^(、([^、。：]{1,8}、?)?(または|もしくは|および)" + "|, ([^,.:]{1,14}, )?or |, [^,.:]{1,10} (또는|및) )")   # 日、韩分两段：缺字检查按字面量收字
	return _re_list.search(rest) != null


static func _has_num(t: String) -> bool:
	for i in t.length():
		var c := t.unicode_at(i)
		if c >= 0x30 and c <= 0x39:
			return true
	return false


## 外文的前半句是不是只有条件（「When …」「…時、」「… 시」），效果还在后面
static func cond_only_loc(t: String) -> bool:
	if Loc.en():
		var lc := t.to_lower()
		if lc.contains(": "):
			lc = lc.substr(lc.rfind(": ") + 2)   # 「名字：条件」只看冒号后面
		for w in ["when ", "whenever ", "if ", "after ", "while ", "upon ", "every ", "for ", "on ", "each ", "during ", "at ", "in ", "once ", "with ", "within ", "per ", "as ", "whatever ", "though ", "although ", "despite "]:
			if lc.begins_with(w):
				return not lc.contains(", ")
		return lc.left(1).is_valid_int() and lc.get_slice(" ", 1) == "after"   # 「0.08s after …」
	for w in (["時", "後", "のみ", "と", "たび", "毎に", "ごとに", "間", "中", "場合", "れば", "たら", "につき", "まで", "ため", "し", "て", "り"] if Loc.ja() else ["시", "때", "때마다", "마다", "동안", "후", "면", "경우", "당", "고", "며", "서", "까지"]):
		if t.ends_with(w):
			return true
	return false


## 外文：从后往前去掉几个词，直到 ok（放得下）为止，后面接「…」；日文逐字去，不拆开数字和拉丁字母
static func cut_words(s: String, ok: Callable) -> String:
	if ok.call(s):
		return s
	var cuts: Array = []
	for i in range(1, s.length()):
		var a := s.unicode_at(i - 1)
		var b := s.unicode_at(i)
		if (s[i] == " ") if not Loc.ja() else not (a > 0x20 and a < 0x250 and b > 0x20 and b < 0x250):
			cuts.append(i)
	var lo := 0
	var hi := cuts.size() - 1
	var best := ""
	while lo <= hi:   # 越短越放得下：二分找最长的一段
		var m := (lo + hi) / 2
		var t := s.substr(0, cuts[m]).rstrip(" ,、，；;：:。.") + "…"
		if ok.call(t):
			best = t
			lo = m + 1
		else:
			hi = m - 1
	return best if best != "" else s


## 外文：停在最后一个放得下的逗号后面（括号里的不算），接「 …」；一个都放不下返回 ""
static func _cut_comma(s: String, ok: Callable) -> String:
	var cuts: Array = []
	var depth := 0
	for i in s.length():
		var c := s[i]
		if c == "(" or c == "（":
			depth += 1
		elif c == ")" or c == "）":
			depth = maxi(0, depth - 1)
		elif depth == 0 and (c == "、" or (c == "," and s.substr(i + 1, 1) == " ")):
			cuts.append(i)
	for k in range(cuts.size() - 1, -1, -1):
		var t := s.substr(0, cuts[k]) + " " + _WJ + "…"
		if ok.call(t):
			return t
	return ""


## 外文用（docs/276 §16.7）：一段说明放进 width × max_h。字号从大到小试，再把行距收 1–2，再换窄体；还写不全就停在整句（一句都放不下停在逗号），后面接「…」。
## 返回 fit 的字段，另有 font（量和画用的字体）、whole（写全没有）。结果记住，每帧画也不重排
static var _para_cache := {}
static func fit_para(font: Font, s: String, width: float, max_h: float, sizes: Array) -> Dictionary:
	s = Loc.s(s)
	var key := "%d|%.2f|%.0f|%.0f|%s|%s" % [font.get_instance_id(), fk, width, max_h, sizes, s]
	if _para_cache.has(key):
		return _para_cache[key]
	var thin := slim(font, fs(int(sizes[-1])))
	var f := {}
	for q in [[font, 0.0], [font, -1.0], [thin, -1.0], [thin, -2.0]]:
		f = fit(q[0], s, width, max_h, sizes, q[1])
		f.font = q[0]
		if f.fit:
			break
	f.whole = f.fit
	if not f.fit:
		var ok := func(t): return fit(thin, t, width, max_h, sizes, -2.0).fit
		var part := face_text(s, ok)
		if part == "":
			part = cut_words(s, ok)
			var c := _cut_comma(s, ok)
			if c.length() >= part.length() * 0.55:   # 太短的不用（只剩「When charged …」）
				part = c
		f = fit(thin, part, width, max_h, sizes, -2.0)
		f.font = thin
		f.whole = false
	if _para_cache.size() >= 256:
		_para_cache.clear()
	_para_cache[key] = f
	return f


## 外文用（docs/276 §16.7）：一句话放进 max_w，不截断。先按原字号排一行，放不下缩到原字号的 85%，再放不下按原字号折行（最多 rows 行，只在词间断），
## 折行也放不下才继续缩到 text_fit 的下限；全都不行时末行加「…」（fit = false）。折了行就把行宽收窄到各行差不多长。
## 返回 {size（实际字号）, lines, w（最宽一行）, lh（行高）, fit}；画用 draw_rows。中文各处照旧走 text / text_fit，不经过这里
static func fit_rows(font: Font, s: String, size: int, max_w: float, rows := 2, min_size := 10) -> Dictionary:
	return rows_px(font, s, fs(size), max_w, rows, fs(min_size))


## 同 fit_rows，字号按实际像素给（不经 fs 放大的地方用：引导演示框里的字、按窗口倍率算好的字号）；thin = 用窄体排。结果里的 font 是量和画用的字体
static var _rows_cache := {}
static func rows_px(base: Font, s: String, hi: int, max_w: float, rows := 2, min_px := 10, exact := false, thin := false) -> Dictionary:
	s = Loc.s(s)
	var font := base
	var key := "%d|%d|%.1f|%d|%d|%s|%s|%s" % [base.get_instance_id(), hi, max_w, rows, min_px, exact, thin, s]
	if _rows_cache.has(key):
		return _rows_cache[key]
	var sw := s.replace(" · ", " " + _WJ + "· ").replace(" ・ ", " " + _WJ + "・ ").replace(" - ", " " + _WJ + "- ").replace("Co-op", "Co-" + _WJ + "op")   # 折行时间隔号、连字号跟着前一个词，不落在行首；Co-op 不从连字符断开
	var mid := hi if exact else ceili(hi * 0.85)   # exact：只用 hi 这一个字号（一排卡统一字号时逐档试）
	var lo := mini(min_px, mid)
	var res := {}
	var one := 0
	var ja := Loc.lang == "ja" and rows > 1 and not s.contains("\n")
	var ja_name := ja and (s.rfind("(") if s.ends_with(")") else s.length()) <= 24 and not s.contains("。")   # 名字、标题（末尾的括号不算长度）；整句照正文的习惯，词里也断
	if not s.contains("\n"):
		one = _line_px(base, s, hi, mid if rows > 1 else lo, max_w, thin)   # 能折行的只缩到 85%，再小不如折；只许一行的一直缩到下限
	if one > 0:
		font = slim(base, one) if thin else base
		res = {"size": one, "lines": PackedStringArray([s]), "fit": true}
	else:
		if ja_name:
			res = _ja_px(base, s, hi, mid, lo, max_w, rows, thin)
			font = res.get("font", base)
		var ref := slim(base, hi) if thin else base
		var ww := word_w(ref, s, hi) if rows > 1 and res.is_empty() else 0.0
		for sz in range(hi, lo - 1, -1):
			if rows < 2 or not res.is_empty():
				break
			if sz < hi:   # 先拿 hi 号估：最长的词、折出来的行数（_as_w），肯定不行的字号不量
				var r := _as_w(hi, sz, max_w, s.length(), thin)
				if ww > r or _wrap_lines_raw(ref, sw, hi, r).size() > rows:
					continue
			font = slim(base, sz) if thin else base
			if word_w(font, s, sz) > max_w:
				continue
			var ls := _wrap_lines_raw(font, sw, sz, max_w)
			if ls.size() > rows or (sz > mid and _dot_head(ls)) or _split_word(s, ls):
				continue
			var a := maxf(max_w / ls.size(), word_w(font, s, sz))   # 收窄：行数不变的最小行宽
			var b := max_w
			var sep := _sep_rows(font, s, sz, max_w) if ls.size() == 2 else PackedStringArray()
			if not sep.is_empty():
				ls = sep
				a = b
			while b - a > 4.0:
				var m := (a + b) / 2.0
				var l2 := _wrap_lines_raw(font, sw, sz, m)
				if l2.size() <= ls.size() and not _dot_head(l2) and not _split_word(s, l2):
					b = m
					ls = l2
				else:
					a = m
			res = {"size": sz, "lines": ls, "fit": true, "cut": ja_name}
			if ja and not ja_name and ls.size() == 2:
				var two := _ja_rows(font, s, sz, max_w, 2)
				if two[1] < 4:
					res.lines = two[0]
			break
		if res.is_empty():
			font = slim(base, lo) if thin else base
			var ls := _wrap_lines_raw(font, sw, lo, max_w)
			var out := ls.slice(0, mini(rows, ls.size()))
			if ls.size() > rows:
				out[rows - 1] = _fit_line(font, out[rows - 1] + "……", lo, max_w, lo)[0].trim_suffix("……").trim_suffix("…") + "…"
			res = {"size": lo, "lines": out, "fit": ls.size() <= rows and word_w(font, s, lo) <= max_w and not _split_word(s, ls)}
	var trimmed: PackedStringArray = res.lines
	for i in range(1, trimmed.size()):   # 换行已经隔开了：行首不留间隔号
		if trimmed[i].begins_with("· "):
			trimmed[i] = trimmed[i].substr(2)
	res.lines = trimmed
	res.font = font
	res.w = 0.0
	for ln in res.lines:
		res.w = maxf(res.w, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, res.size).x)
	res.lh = roundf(res.size * 1.3)
	if _rows_cache.size() >= 512:
		_rows_cache.clear()
	_rows_cache[key] = res
	return res


## 名字里有「 - 」「 · 」时从它后面折（Stalwart Aid - ｜ Training）：两半都放得下、短的不少于长的三成；有几处就取较长一行最短的。没有返回空
static func _sep_rows(font: Font, s: String, sz: int, max_w: float) -> PackedStringArray:
	var out := PackedStringArray()
	if s.length() > 48:
		return out
	var best := max_w
	for sep in [" - ", " · "]:
		var at := s.find(sep)
		while at > 0:
			var wa: float = font.get_string_size(s.left(at + 2), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			var wb: float = font.get_string_size(s.substr(at + 3), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			if maxf(wa, wb) <= best and minf(wa, wb) >= maxf(wa, wb) * 0.3:
				best = maxf(wa, wb)
				out = PackedStringArray([s.left(at + 2), s.substr(at + 3)])
			at = s.find(sep, at + 1)
	return out


## 折出来的第二行起有没有以间隔号、连字号开头的（行太窄时引擎还是会从间隔号前面断），或者编号和前面那个词分开了（「Ending｜3」）
static func _dot_head(ls: PackedStringArray) -> bool:
	for i in range(1, ls.size()):
		if ls[i].begins_with("· ") or ls[i].begins_with("・") or ls[i].begins_with("- "):
			return true
		if ls[i].left(1).is_valid_int() and not ls[i - 1].strip_edges().contains(" "):
			return true
	return false


## 外文用：先用原字体按 rows_px 排；字号要缩到 85% 以下、还排不下或日文的词拆开了，就换窄体再排：先取排得下、不拆词的，再取字大的。返回 rows_px 的字段
static func rows_any(font: Font, s: String, hi: int, max_w: float, rows := 2, min_px := 10) -> Dictionary:
	var f := rows_px(font, s, hi, max_w, rows, min_px)
	var fc: bool = f.get("cut", false)
	if not f.fit or fc or f.size < ceili(hi * 0.85):
		var c := rows_px(font, s, hi, max_w, rows, min_px, false, true)
		var cc: bool = c.get("cut", false)
		if (c.fit and not f.fit) or (c.fit == f.fit and (fc and not cc or fc == cc and c.size > f.size)):
			f = c
	return f.duplicate()


## 外文用：整段说明。先按 fit 排；最小字号还放不下就换窄体再排一遍。返回 fit 的字段 + font（画用 draw_fit(ci, f.font, …)）
static func fit_any(font: Font, s: String, width: float, max_h: float, sizes: Array = [13, 12, 11], gap := 0.0) -> Dictionary:
	var f := fit(font, s, width, max_h, sizes, gap)
	f.font = font
	if not f.fit and Loc.on():
		for z in sizes:
			var tf := slim(font, fs(int(z)))
			f = fit(tf, s, width, max_h, [z], gap)
			f.font = tf
			if f.fit:
				break
	return f


## 最长一个词的宽度（按空格分；含汉字、假名的段可以逐字断，不算）：行宽小于它时单词会从中间折断
static func word_w(font: Font, s: String, size: int) -> float:
	var w := 0.0
	for t in s.replace("\n", " ").replace("-", "- ").split(" ", false):   # 连字符后面可以断行（choose-one-from-three）
		var cjk := false
		for i in t.length():
			var c := t.unicode_at(i)
			if (c >= 0x3040 and c <= 0x30FF) or (c >= 0x4E00 and c <= 0x9FFF):
				cjk = true
				break
		if not cjk:
			w = maxf(w, font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return w


## 画 fit_rows / rows_px 的结果：pos 是第一行的基线；align / width 同 draw_string
static func draw_rows(ci: CanvasItem, font: Font, pos: Vector2, f: Dictionary, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	for i in f.lines.size():
		var p := pos + Vector2(0, i * float(f.lh))
		if outline > 0:
			ci.draw_string_outline(font, p, f.lines[i], align, width, f.size, outline, Color(0, 0, 0, col.a * 0.8))
		ci.draw_string(font, p, f.lines[i], align, width, f.size, col)


## 外文用：折不了行的一小段字（圆键、小格子、标签、按钮）放进 max_w：先按 hi（实际像素）缩到 85%，再放不下换窄体（slim）从 hi 缩到 85%，
## 还放不下继续缩窄体到 min_px；不截断。返回 [字体, 字号, 宽]。s 传译好的
static func word_fit(font: Font, s: String, hi: int, max_w: float, min_px := 10) -> Array:
	var lo := ceili(hi * 0.85)
	var f := font
	var z := _line_px(font, s, hi, lo, max_w)
	if z == 0:
		lo = mini(min_px, lo)
		z = _line_px(font, s, hi, lo, max_w, true)
		if z == 0:
			z = lo
		f = slim(font, z)
	return [f, z, f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x]


## 外文用：同一行左右两段字（标签 + 数值）一起放进 room：先一起缩到 85%，再把标签换窄体，再两段都换，还不行继续缩到 min_px；
## 都不截断。返回 [标签字体, 数值字体, 标签字号]；数值字号 = 标签字号 + db。a、b 传译好的
static func pair_fit(font: Font, a: String, b: String, hi: int, room: float, min_px := 10, db := 0) -> Array:
	var lo := ceili(hi * 0.85)
	var z := mini(min_px, lo)
	for p in [[false, false, lo], [true, false, lo], [true, true, z]]:
		var w0 := 0.0
		for sz in range(hi, p[2] - 1, -1):
			if sz < hi and w0 > _as_w(hi, sz, room, a.length() + b.length(), p[0]):   # 肯定放不下的字号不量
				continue
			var fa_: Font = slim(font, sz) if p[0] else font
			var fb_: Font = slim(font, sz + db) if p[1] else font
			var w: float = fa_.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + fb_.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, sz + db).x
			if w <= room:
				return [fa_, fb_, sz]
			if sz == hi:
				w0 = w
	return [slim(font, z), slim(font, z + db), z]


## 外文用：text_at 的限宽版（原字号，不经 fs 放大），按 word_fit 缩进 max_w。返回实际宽
static func at_w(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, max_w: float, anchor := "la", min_px := 10) -> float:
	s = Loc.s(s)
	var f := word_fit(font, s, size, max_w, min_px)
	return text_at(ci, f[0], pos, s, f[1], col, anchor)


## 外文用：按 word_fit 放进 max_w 画一行。size 同 text（经 fs 放大）；pos 是基线上的锚点，align = 锚点在左 / 中 / 右。返回实际宽
static func text_w(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, max_w: float, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 0) -> float:
	s = Loc.s(s)
	var f := word_fit(font, s, _ks(ci, size), max_w, fs(10))
	var p := pos - Vector2(f[2] * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)), 0)
	if outline > 0:
		ci.draw_string_outline(f[0], p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, f[1], outline, Color(0, 0, 0, col.a * 0.8))
	ci.draw_string(f[0], p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, f[1], col)
	return f[2]


# ---------------------------------------------------------------- B+（干员选择，docs/58 §11；图鉴 C4' 也复用其中的斜带 / 描边英文名 / 名册卡结构）
## 水月 / 集成战略式：无切角圆角面板、紫色细边 + 顶角青菱形饰角（docs/37 §1 旁注：饰角不是像素角括）、圆角标签片、青色出击。
## 只加组件，不改上面的常量。动效参数（t 0–1）由调用方按真实时间算，这里只按进度画；不碰任何随机数。
const B_FILL := Color(0.039, 0.063, 0.11, 0.80)       # 面板底 (10,16,28,205)
const B_FILL_SEL := Color(0.086, 0.102, 0.204, 0.90)  # 选中底 (22,26,52,230)
const B_LINE := Color(0.66, 0.52, 1.0, 0.31)          # 紫色细边 (168,133,255,80)
const B_SUB := Color(0.627, 0.659, 0.745)             # B 的次要字 (160,168,190)
const B_ACC := Color(0.235, 0.784, 0.894)             # B 的点缀青 #3CC8E4（饰角菱形 / 细线 / 出击框；10-15 用户定选人页去黄，docs/37 §8）
const CLASS_GLYPH := {"先锋": "flag", "近卫": "blade", "重装": "shield", "狙击": "cross", "术师": "orb", "医疗": "plus", "辅助": "wave", "特种": "diamond"}
static var _rbox_cache := {}


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func ease_io(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 4.0 * x * x * x if x < 0.5 else 1.0 - pow(-2.0 * x + 2.0, 3.0) / 2.0


## ease-out back（名册卡选中抬起的轻微过冲）
static func ease_back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c1 := 1.70158
	return 1.0 + (c1 + 1.0) * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


static func fa(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


## 圆角矩形（StyleBoxFlat，抗锯齿）；border.a = 0 时不描边
static func rbox(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border := Color(0, 0, 0, 0), bw := 1) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var key := "%s|%s|%d|%d" % [fill.to_html(), border.to_html(), bw, int(radius)]
	var sb: StyleBoxFlat = _rbox_cache.get(key)
	if sb == null:
		if _rbox_cache.size() > 400:
			_rbox_cache.clear()
		sb = StyleBoxFlat.new()
		sb.bg_color = fill
		sb.draw_center = fill.a > 0.0
		sb.set_corner_radius_all(int(radius))
		sb.corner_detail = 6
		sb.anti_aliasing = true
		if border.a > 0.0:
			sb.border_color = border
			sb.set_border_width_all(bw)
		_rbox_cache[key] = sb
	ci.draw_style_box(sb, r)


## 文字按锚点画（移植概念图坐标用）：anchor = la（左上）/ lm（左中）/ mm（正中）/ ma（中上）/ ra（右上）/ rm（右中）；bold = 同色 1px 描边加粗
static func text_at(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, anchor := "la", bold := false) -> float:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x
	if anchor[0] == "m":
		x -= w / 2.0
	elif anchor[0] == "r":
		x -= w
	var asc := font.get_ascent(size)
	var y := pos.y + asc
	if anchor[1] == "m":
		y = pos.y + (asc - font.get_descent(size)) / 2.0
	if bold:
		ci.draw_string_outline(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2, col)
	ci.draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w


## 微型代码（`No.04 // 近卫 // 近战`、`OPERATOR DATA // SKILL`）：压缩字、不斜体、字距 2；pos 是左上角
static func code(ci: CanvasItem, font: Font, pos: Vector2, s: String, size := 9, col := B_SUB, anchor := "la") -> float:
	s = Loc.s(s)   # 本地化：等宽小标签里常拼着中文（「No.01 // 特种」「SKILL 1 // 精英一」）
	var w := en_width(font, s, size, 2.0)
	var x := pos.x - (w / 2.0 if anchor == "ma" else (w if anchor == "ra" else 0.0))
	return en(ci, font, Vector2(x, pos.y + cond(font).get_ascent(size)), s, size, col, 2.0)


## B 面板：圆角 4、紫色细边、内衬细线、顶部高光；accent（当前 / 选中）时顶角金菱形 + 两段金细线；edge = 选中时的描边色
static func bpanel(ci: CanvasItem, r: Rect2, accent := false, sel := false, a := 1.0, edge := Color(0, 0, 0, 0)) -> void:
	var border := fa(B_LINE, a)
	if sel and edge.a > 0.0:
		border = fa(Color(edge.r, edge.g, edge.b, 0.9), a)
	rbox(ci, r, 4, fa(B_FILL_SEL if sel else B_FILL, a), border)
	if r.size.x > 60.0 and r.size.y > 40.0:
		rbox(ci, r.grow(-3.0), 3, Color(0, 0, 0, 0), Color(1, 1, 1, 0.063 * a))
	ci.draw_line(Vector2(r.position.x + 6, r.position.y + 1.5), Vector2(r.end.x - 6, r.position.y + 1.5), Color(1, 1, 1, 0.12 * a), 1.0)
	if accent or sel:
		diamond(ci, r.position + Vector2(1, 1), 4.0, fa(B_ACC, a))
		diamond(ci, Vector2(r.end.x - 1, r.position.y + 1), 4.0, fa(B_ACC, a))
		if r.size.x > 120.0:
			ci.draw_line(r.position + Vector2(10, 0.5), r.position + Vector2(40, 0.5), fa(B_ACC, a), 1.0)
			ci.draw_line(Vector2(r.end.x - 40, r.position.y + 0.5), Vector2(r.end.x - 10, r.position.y + 0.5), fa(B_ACC, a), 1.0)


## B 圆角标签片：solid = 实色底深字，否则暗底 + 彩色细边；返回占位宽度（含 6 像素间距）
static func pill(ci: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size := 11, solid := false, a := 1.0) -> float:
	s = Loc.short(s)   # 本地化（docs/276 §10）：中文模式原样返回
	var h := size + 8.0
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 18.0
	rbox(ci, Rect2(pos, Vector2(w, h)), h / 2.0, fa(col, a) if solid else Color(0, 0, 0, 0.51 * a), fa(Color(col.r, col.g, col.b, 0.86), a))
	text_at(ci, font, pos + Vector2(w / 2.0, h / 2.0), s, size, Color(0.04, 0.05, 0.06, a) if solid else fa(TEXT, a), "mm")
	return w + 6.0


static func pill_width(font: Font, s: String, size := 11) -> float:
	s = Loc.short(s)   # 本地化（docs/276 §10）：中文模式原样返回
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 24.0


## 外文用：pill 的限宽版：一行放不下就在片里折行，不伸出 max_w。返回 [占宽（同 pill，含右侧 6 空）, 高]
static func pill_rows(ci: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size: int, max_w: float, rows := 3, a := 1.0) -> Vector2:
	var f := rows_px(font, Loc.short(s), size, max_w - 18.0, rows, size - 1)
	var h: float = size + 8.0 + (f.lines.size() - 1) * float(f.lh)
	rbox(ci, Rect2(pos, Vector2(f.w + 18.0, h)), (size + 8.0) / 2.0, Color(0, 0, 0, 0.51 * a), fa(Color(col.r, col.g, col.b, 0.86), a))
	for i in f.lines.size():
		text_at(ci, font, pos + Vector2(9.0, (size + 8.0) / 2.0 + i * float(f.lh)), f.lines[i], f.size, fa(TEXT, a), "lm")
	return Vector2(f.w + 24.0, h)


## 外文用：一排 pill 从 x 排到 max_x 为止：放不下整排先收片内留白，再换收窄的字、缩一号，还放不下就折成几排（排距 size + 12）。
## items = [[字, 颜色]…]。返回用了几排。ci 传 null：只算不画
static func pill_line(ci: CanvasItem, font: Font, x: float, y: float, items: Array, size: int, max_x: float) -> int:
	var ss: Array = items.map(func(it): return Loc.short(str(it[0])))
	var f := font
	var sz := size
	var pad := 18.0
	var gap := 6.0
	for p in [[font, size, 18.0, 6.0], [font, size, 14.0, 5.0], [slim(font, size), size, 14.0, 5.0], [slim(font, size - 1), size - 1, 12.0, 4.0], [slim(font, size - 1), size - 1, 9.0, 3.0]]:
		f = p[0]
		sz = p[1]
		pad = p[2]
		gap = p[3]
		var all := -gap
		for s in ss:
			all += f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + pad + gap
		if x + all <= max_x:
			break
		pad = 12.0   # 五档都放不进一排（要折行）：留白不收到最小
		gap = 4.0
	var x0 := x
	var n := 1
	for i in ss.size():
		var w: float = f.get_string_size(ss[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + pad
		if x + w > max_x and x > x0:
			x = x0
			y += size + 12.0
			n += 1
		if ci != null:
			var col: Color = items[i][1]
			rbox(ci, Rect2(x, y, w, size + 8.0), (size + 8.0) / 2.0, Color(0, 0, 0, 0.51), Color(col.r, col.g, col.b, 0.86))
			text_at(ci, f, Vector2(x + w / 2.0, y + (size + 8.0) / 2.0), ss[i], sz, TEXT, "mm")
		x += w + gap
	return n


## 外文用：一排页签各占多宽（docs/276 §16.7）。每格 = 字宽 + pad（斜边、留白、间隔）；等分放得下就等分，放不下按各自的字宽分、多出来的平分。
## 先原字号，再缩到 85%，再换窄体，最小 min_px。ss 传译好的；返回 [字体, 字号, 各格左端（n + 1 个，最后一个是右端，从 0 起）, 放得下]
static func tab_cols(font: Font, ss: Array, size: int, w: float, pad: float, min_px := 10) -> Array:
	var n := ss.size()
	var lo := ceili(size * 0.85)
	var out: Array = []
	for thin in [false, true]:
		for sz in range(size, (mini(min_px, lo) if thin else lo) - 1, -1):
			var f: Font = slim(font, sz) if thin else font
			var ws: Array = ss.map(func(s): return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + pad)
			var sum: float = ws.reduce(func(a, b): return a + b, 0.0)
			var even: bool = ws.max() <= w / n
			var xs := PackedFloat32Array([0.0])
			for i in n:
				xs.append(xs[-1] + (w / n if even else ws[i] + (w - sum) / n))
			out = [f, sz, xs, even or sum <= w]
			if out[3]:
				return out
	return out


## 外文用：一排「小标签头 + 下面的数值」按各自的宽排开（等分的格子装不下 Physical Damage Reduction 这种长标签）。
## 都放得下等分格就照旧等分；总宽超了从最宽的那格往里收（标签按 word_fit 缩）。items = [[标签, 数值, 标签底色]…]；lsz / vsz = 标签 / 数值字号
static func btab_cols(ci: CanvasItem, font: Font, x: float, y: float, w: float, items: Array, lsz: int, vsz: int, vmin: int) -> void:
	var n := items.size()
	var cw := w / n
	var ws: Array = items.map(func(it): return maxf(font.get_string_size(Loc.short(str(it[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, lsz).x + 10.0, minf(cw - 4.0, font.get_string_size(Loc.s(str(it[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, vsz).x)))
	var xs: Array = range(n).map(func(i): return 2.0 + i * cw)
	if ws.max() > cw - 4.0:
		var over: float = ws.reduce(func(a, b): return a + b) + 4.0 * (n - 1) + 2.0 - w
		if over > 0.0:
			var k: int = ws.find(ws.max())
			ws[k] = maxf(cw - 4.0, ws[k] - over)
		var gap: float = 4.0 + maxf(0.0, -over) / float(maxi(1, n - 1))
		var cx := 2.0
		for i in n:
			xs[i] = cx
			cx += ws[i] + gap
	else:
		ws = ws.map(func(_v): return cw - 4.0)
	for i in n:
		var s := Loc.short(str(items[i][0]))
		var f := word_fit(font, s, lsz, ws[i] - 10.0)
		rbox(ci, Rect2(x + xs[i], y, f[2] + 10.0, lsz + 5), 3, items[i][2])
		text_at(ci, f[0], Vector2(x + xs[i] + 5.0, y + 1), s, f[1], Color.WHITE)
		at_w(ci, font, Vector2(x + xs[i], y + 18), str(items[i][1]), vsz, TEXT, maxf(ws[i], cw - 4.0), "la", vmin)


## B 小标签头（圆角 3，彩色底白字）；pos 左上，返回宽度
static func btab(ci: CanvasItem, font: Font, pos: Vector2, s: String, col: Color, size := 9, a := 1.0) -> float:
	s = Loc.short(s)   # 本地化（docs/276 §10）：中文模式原样返回
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 10.0
	rbox(ci, Rect2(pos, Vector2(w, size + 5)), 3, fa(col, a))
	text_at(ci, font, pos + Vector2(5, 1), s, size, Color(1, 1, 1, a))
	return w


## 职业线性图标（白线几何示意，不用原作图标）：c 中心，r 半径
static func class_glyph(ci: CanvasItem, cls: String, c: Vector2, r: float, col: Color, w := 2.0) -> void:
	var x := c.x
	var y := c.y
	match CLASS_GLYPH.get(cls, "diamond"):
		"blade":
			ci.draw_line(Vector2(x - r, y + r), Vector2(x + r, y - r), col, w)
			ci.draw_line(Vector2(x - r * 0.3, y + r), Vector2(x + r, y + r * 0.3), col, w)
		"shield":
			var p := PackedVector2Array([Vector2(x - r, y - r), Vector2(x + r, y - r), Vector2(x + r, y + r * 0.2), Vector2(x, y + r), Vector2(x - r, y + r * 0.2), Vector2(x - r, y - r)])
			ci.draw_polyline(p, col, w)
		"cross":
			ci.draw_arc(c, r, 0.0, TAU, 24, col, w)
			ci.draw_line(Vector2(x - r, y), Vector2(x + r, y), col, w)
			ci.draw_line(Vector2(x, y - r), Vector2(x, y + r), col, w)
		"orb":
			ci.draw_arc(c, r * 0.7, 0.0, TAU, 20, col, w)
			ci.draw_polyline(PackedVector2Array([Vector2(x, y - r), Vector2(x + r, y + r * 0.8), Vector2(x - r, y + r * 0.8), Vector2(x, y - r)]), col, 1.0)
		"plus":
			ci.draw_rect(Rect2(x - r * 0.3, y - r, r * 0.6, r * 2.0), col)
			ci.draw_rect(Rect2(x - r, y - r * 0.3, r * 2.0, r * 0.6), col)
		"wave":
			var p := PackedVector2Array()
			for i in 9:
				p.append(Vector2(x - r + i * r / 4.0, y + (r * 0.5 if i % 2 else -r * 0.5)))
			ci.draw_polyline(p, col, w)
		"flag":
			ci.draw_line(Vector2(x - r * 0.7, y - r), Vector2(x - r * 0.7, y + r), col, w)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.7, y - r), Vector2(x + r, y - r * 0.5), Vector2(x - r * 0.7, y)]), col)
		_:
			ci.draw_polyline(PackedVector2Array([Vector2(x, y - r), Vector2(x + r, y), Vector2(x, y + r), Vector2(x - r, y), Vector2(x, y - r)]), col, w)


## 职业色斜带（选人 B+ 与图鉴 C4' 同一位置 / 倾角 / 宽度）：设计坐标 1280×720 下底边 x 560–800、顶边 770–1010（约 66°）；
## h = 画面高、ox / sc = 横向偏移与缩放（手机版式用）；t = 扫入进度（新带从左 -900 扫到位，盖住 prev 旧带）；
## alpha 0.35 + 右缘金细线 + 左缘紫细线（B 的柔带）；C4' 传 alpha 0.8、lines = false 后自己画黑细带
static func class_band(ci: CanvasItem, h: float, ox: float, sc: float, col: Color, prev: Color, t: float, alpha := 0.35, lines := true, a := 1.0) -> void:
	var e := ease_io(t)
	if e < 1.0 and prev.a > 0.0:
		_band_poly(ci, h, ox, sc, 0.0, Color(prev.r, prev.g, prev.b, alpha * a))
	var dx := -900.0 * (1.0 - e)
	_band_poly(ci, h, ox, sc, dx, Color(col.r, col.g, col.b, alpha * a))
	if lines:
		ci.draw_line(Vector2(ox + (806 + dx) * sc, h), Vector2(ox + (1016 + dx) * sc, 0), fa(Color(B_ACC.r, B_ACC.g, B_ACC.b, 0.67), a), 2.0, true)
		ci.draw_line(Vector2(ox + (548 + dx) * sc, h), Vector2(ox + (758 + dx) * sc, 0), fa(Color(PURPLE.r, PURPLE.g, PURPLE.b, 0.47), a), 1.0, true)


static func _band_poly(ci: CanvasItem, h: float, ox: float, sc: float, dx: float, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([Vector2(ox + (560 + dx) * sc, h), Vector2(ox + (800 + dx) * sc, h), Vector2(ox + (1010 + dx) * sc, 0), Vector2(ox + (770 + dx) * sc, 0)]), c)


## 巨型描边英文名（压在立绘后）：只描边不填充；frac = 打字机进度（逐字出现）；pos 是左上角
static func ghost_name(ci: CanvasItem, font: Font, pos: Vector2, s: String, frac: float, size := 150, col := Color(0.745, 0.824, 1.0, 0.18), outline := 3) -> void:
	var n := int(round(s.length() * clampf(frac, 0.0, 1.0)))
	if n <= 0:
		return
	ci.draw_string_outline(font, pos + Vector2(0, font.get_ascent(size)), s.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, col)


## 贴图区域画进 dst，但只画落在 clip 里的部分（src 按比例同步裁掉）：小像 / 名册卡的人物不出框
static func blit_clipped(ci: CanvasItem, tx: Texture2D, dst: Rect2, src: Rect2, clip: Rect2, col := Color.WHITE) -> void:
	var vis := dst.intersection(clip)
	if vis.size.x <= 0.0 or vis.size.y <= 0.0 or dst.size.x <= 0.0 or dst.size.y <= 0.0:
		return
	var sx := src.size.x / dst.size.x
	var sy := src.size.y / dst.size.y
	var s2 := Rect2(src.position + (vis.position - dst.position) * Vector2(sx, sy), vis.size * Vector2(sx, sy))
	ci.draw_texture_rect_region(tx, vis, s2, col)


## 外文用：名册卡上的名字。一行写得下就一行（窄体也算，不小于 85%），写不下折两行；日文名字要从中间拆开时，先看名牌全宽一行写不写得下；
## 两行也写不全的（手机上的 Skadi the Corrupting Heart）折三行，行距收紧。返回 rows_any 的字段
static func _roster_name(font: Font, s: String, size: int, w: float) -> Dictionary:
	var f := rows_any(font, s, size, w, 1, ceili(size * 0.85))
	if f.fit:
		return f
	f = rows_any(font, s, size, w, 2, 9)
	if not f.fit:
		f = rows_any(font, s, size - 2, w, 3, 9)
		f.lh = f.size + 2.0
	elif f.get("cut", false):
		var one := rows_any(font, s, size, w + 4.0, 1, 9)
		if one.fit:
			return one
	return f


## 名册卡（B 皮：圆角 + 紫金描边 + 青色强调条；C4' 换直角黑框 / 黄条时另写皮，结构相同）
## od：{tex, frames, bb（帧内非透明区，贴图像素）, hires, name, cls, col}；lift 0–1（选中抬 10 px）、hover 0–1（悬停抬 4 px）；
## elite = 右上精英菱形个数；frame = 待机帧序号
static func roster_card(ci: CanvasItem, font: Font, r: Rect2, od: Dictionary, lift: float, hover: float, elite: int, frame: int, a := 1.0, name_size := 12) -> void:
	r.position.y -= 10.0 * lift + 4.0 * hover
	var col: Color = od.get("col", CYAN)
	var selv := lift > 0.5
	if lift > 0.01:
		rbox(ci, r.grow(3.0), 7, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.2 * minf(lift, 1.0) * a))
	rbox(ci, r, 5, Color(0.086, 0.102, 0.204, 0.92 * a) if selv else Color(0.039, 0.078, 0.118, 0.86 * a),
		fa(VIOLET, a) if selv else Color(0.66, 0.52, 1.0, 0.31 * a), 2 if selv else 1)
	ci.draw_rect(Rect2(r.position.x + 4, r.position.y + 2, r.size.x - 8, 3), fa(col, a))
	var nr := {}   # 外文长名折行，名牌往上加高 nup，小人跟着上移（最多移到头顶离色条 2；docs/276 §16.7）
	var nup := 0.0
	if Loc.on():
		nr = _roster_name(font, str(od.get("name", "")), name_size, r.size.x - 8.0)
		nup = (nr.lines.size() - 1) * float(nr.lh)
	var tx: Texture2D = od.get("tex")
	if tx != null:
		var hi: float = od.get("hires", 1.0)
		var fw: float = tx.get_width() / float(maxi(1, int(od.get("frames", 1))))
		var bb: Rect2 = card_bb(od, tx)
		var pl := card_place(r, fw, tx.get_height(), hi, bb, 24.0, float(od.get("ds", 1.0)))
		pl.position.y -= clampf(pl.position.y - r.position.y - 7.0, 0.0, nup)
		var src := Rect2(fw * frame + bb.position.x, bb.position.y, bb.size.x, bb.size.y)
		blit_clipped(ci, tx, pl, src, r.grow(-1.0), Color(1, 1, 1, a))
	rbox(ci, Rect2(r.position.x + 2, r.end.y - 22 - nup, r.size.x - 4, 20 + nup), 4, Color(0.016, 0.031, 0.063, 0.78 * a))
	rbox(ci, Rect2(r.position.x + 4, r.position.y + 8, 16, 16), 3, Color(0, 0, 0, 0.63 * a), Color(col.r, col.g, col.b, 0.78 * a))
	class_glyph(ci, od.get("cls", ""), r.position + Vector2(12, 16), 5.0, fa(col, a), 1.6)
	if not nr.is_empty():
		for i in nr.lines.size():
			text_at(ci, nr.font, Vector2(r.get_center().x, r.end.y - 12 - nup + i * float(nr.lh)), nr.lines[i], nr.size, fa(TEXT, a), "mm")
	else:
		var fl := fit_line(font, str(od.get("name", "")), name_size, r.size.x - 8.0, 9)
		text_at(ci, font, Vector2(r.get_center().x, r.end.y - 12), fl[0], fl[1], fa(TEXT, a), "mm")
	for i in elite:
		diamond(ci, Vector2(r.end.x - 6 - elite * 9 + i * 9 + 3, r.position.y + 13), 3.0, fa(B_ACC, a))
	var hl := maxf(lift, hover * 0.6)
	if hl > 0.01:
		var w := maxf(4.0, (r.size.x - 12.0) * ease_out(minf(hl, 1.0)))
		rbox(ci, Rect2(r.position.x + 6, r.end.y + 4, w, 3), 1, fa(CYAN, a))
	if selv:
		diamond(ci, Vector2(r.get_center().x, r.position.y), 5.0, fa(B_ACC, a))


## 技能充能 SP 环：灰轨 + 彩色进度弧（12 点起顺时针），中间 SP 数，下方「SP」
static func sp_ring(ci: CanvasItem, font: Font, c: Vector2, rad: float, frac: float, col: Color, sp: String, a := 1.0, size := 11) -> void:
	ci.draw_arc(c, rad, 0.0, TAU, 40, Color(1, 1, 1, 0.12 * a), 3.0, true)
	if frac > 0.0:
		ci.draw_arc(c, rad, -PI / 2.0, -PI / 2.0 + TAU * clampf(frac, 0.0, 1.0), 40, fa(col, a), 3.0, true)
	text_at(ci, font, c, sp, size, fa(TEXT, a), "mm")
	text_at(ci, font, c + Vector2(0, rad + 4.0), "SP", 7, fa(B_SUB, a), "mm")


## 圆角量条（UI.gbar 的 B 版）：暗槽 + 紫细边 + 实色填充 + 顶部高光
static func gauge(ci: CanvasItem, r: Rect2, frac: float, col: Color, a := 1.0) -> void:
	var rad := r.size.y / 2.0
	rbox(ci, r, rad, Color(0, 0, 0, 0.59 * a), Color(0.66, 0.52, 1.0, 0.27 * a))
	var w := r.size.x * clampf(frac, 0.0, 1.0)
	if w > r.size.y:
		rbox(ci, Rect2(r.position, Vector2(w, r.size.y)), rad, fa(col, a))
		ci.draw_line(r.position + Vector2(4, 1.5), r.position + Vector2(w - 4, 1.5), Color(1, 1, 1, 0.47 * a), 1.0)


## B 页签：当前页淡紫底 + 紫下划线（pos 可为小数：滑动中）+ 金菱形；返回每个页签的矩形
static func btabs(ci: CanvasItem, font: Font, r: Rect2, names: Array, pos: float, size := 14, a := 1.0) -> Array:
	var tw := r.size.x / names.size()
	var cur := int(round(pos))
	var out: Array = []
	rbox(ci, Rect2(r.position.x + cur * tw + 2, r.position.y + 2, tw - 4, r.size.y - 2), 4, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.22 * a))
	for i in names.size():
		out.append(Rect2(r.position.x + i * tw, r.position.y, tw, r.size.y))
		text_at(ci, font, Vector2(r.position.x + i * tw + tw / 2.0, r.get_center().y), names[i], size, fa(TEXT if i == cur else B_SUB, a), "mm")
	ci.draw_line(Vector2(r.position.x, r.end.y), r.end, fa(B_LINE, a), 1.0)
	var ux := r.position.x + pos * tw
	rbox(ci, Rect2(ux + 10, r.end.y - 2, tw - 20, 2), 1, fa(VIOLET, a))
	diamond(ci, Vector2(ux + tw / 2.0, r.end.y - 1), 3.0, fa(B_ACC, a))
	return out


## B 出击按钮：青底圆角 + 金外框 + 两侧金菱形；breathe 0–1 = 外圈青光呼吸（1.6 秒一次，调用方算）；press 0–1 = 按下（下沉 3 px + 闪白）
static func deploy_button(ci: CanvasItem, font: Font, r: Rect2, s: String, sub: String, breathe: float, press := 0.0, size := 24, a := 1.0, sink_px := 3.0) -> void:
	s = Loc.s(s)   # 本地化（docs/276 §10）：中文模式原样返回
	sub = Loc.s(sub)   # 本地化（docs/276 §10）：中文模式原样返回
	if press > 0.0 and press < 1.0:
		r.position.y += roundf(sink_px * sin(PI * press))
	rbox(ci, r.grow(7.0), 12, Color(0, 0, 0, 0), Color(CYAN.r, CYAN.g, CYAN.b, (0.16 + 0.24 * breathe) * a), 2)
	rbox(ci, r.grow(4.0), 9, Color(0, 0, 0, 0), fa(B_ACC, a), 1)
	rbox(ci, r, 6, fa(CYAN, a))
	ci.draw_line(r.position + Vector2(8, 2.5), Vector2(r.end.x - 8, r.position.y + 2.5), Color(0.78, 1.0, 0.99, a), 1.0)
	diamond(ci, Vector2(r.position.x - 4, r.get_center().y), 5.0, fa(B_ACC, a))
	diamond(ci, Vector2(r.end.x + 4, r.get_center().y), 5.0, fa(B_ACC, a))
	var ink := Color(0.03, 0.08, 0.094, a)
	var cy := r.get_center().y - (7.0 if sub != "" else 0.0)
	text_at(ci, font, Vector2(r.get_center().x, cy), s, size, ink, "mm", true)
	if sub != "":
		text_at(ci, font, Vector2(r.get_center().x, cy + 22), sub, 10, ink, "mm")
	if press > 0.0 and press < 1.0:
		rbox(ci, r, 6, Color(1, 1, 1, 0.59 * sin(PI * press) * a))


## 深海浪幕（选人 → 难度的转场，docs/58 §11.2）：e = 0–1 总进度（调用方已做 ease-in-out）；前半浪从下往上漫过（填浪下方），
## 过半由调用方换页，后半继续上涌退出（填浪上方）。气泡位置由序号哈希决定，不用随机数
static func wave_wipe(ci: CanvasItem, vs: Vector2, e: float) -> void:
	var first := e < 0.5
	var k := e * 2.0 if first else (e - 0.5) * 2.0
	var base_y := vs.y + 70.0 - (vs.y + 140.0) * k
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= vs.x + 8.0:
		pts.append(Vector2(x, _wave_y(x, base_y, k)))
		x += 8.0
	var end_x: float = pts[pts.size() - 1].x
	var tail := PackedVector2Array([Vector2(end_x, vs.y + 10.0), Vector2(0, vs.y + 10.0)]) if first else PackedVector2Array([Vector2(end_x, -10.0), Vector2(0, -10.0)])
	var body := pts.duplicate()
	body.append_array(tail)
	fill_poly(ci, body, Color(0.039, 0.102, 0.173, 1.0))
	var dy := 40.0 if first else -40.0
	var p2 := PackedVector2Array()
	for p in pts:
		p2.append(p + Vector2(0, dy))
	p2.append_array(tail)
	fill_poly(ci, p2, Color(0.118, 0.063, 0.22, 0.63))
	var bucket := int(k * 1000.0) / 50
	for i in 40:
		var h1 := fposmod(sin(i * 12.9898 + bucket * 78.233) * 43758.5453, 1.0)
		var h2 := fposmod(sin(i * 39.3468 + bucket * 11.135) * 24634.6345, 1.0)
		var bx := h1 * vs.x
		var by := _wave_y(bx, base_y, k) + (10.0 + h2 * 150.0) * (1.0 if first else -1.0)
		ci.draw_arc(Vector2(bx, by), 1.0 + float(i % 3), 0.0, TAU, 10, Color(0.59, 0.92, 0.96, 0.47), 1.0)
	ci.draw_polyline(pts, Color(0.59, 0.94, 0.96, 0.9), 3.0, true)
	var p3 := PackedVector2Array()
	for p in pts:
		p3.append(p + Vector2(0, 8.0 if first else -8.0))
	ci.draw_polyline(p3, Color(CYAN.r, CYAN.g, CYAN.b, 0.43), 1.0, true)


static func _wave_y(x: float, base_y: float, k: float) -> float:
	return base_y + 22.0 * sin(x / 95.0 + k * 7.0) + 9.0 * sin(x / 37.0 - k * 11.0)


# ---------------------------------------------------------------- C 版式（干员图鉴 C4'，docs/58 §8 / §11；docs/37：浅色面板、平行四边形、警示黄只用于图鉴）
## 令牌：亮场 L（右侧终端数据面板）/ 暗场 D（左侧舞台、名册、顶栏）。只加常量，不改上面的。
const C_ACC := Color(1.0, 0.808, 0.0)                    # 警示黄 #FFCE00（只在图鉴里用）
const C_HZ := Color(0.086, 0.094, 0.11)                  # 警示条的黑段 (22,24,28)
const C_L_BG := Color(0.886, 0.894, 0.906)               # #E2E4E7
const C_L_GLASS := Color(0.886, 0.894, 0.906, 0.82)    # 图鉴右侧面板 + ARCHIVE 块：磨砂玻璃（ui_glass.gdshader，模糊后叠 0.70 浅色底）不可用时的平涂底（10-11 用户：「右边白色可以改成半透明吗」）
const C_L_PANEL := Color(0.98, 0.98, 0.98, 1.0)         # 不透明：磨砂玻璃上的「标签卡」（技能行 / 成长节点）
const C_L_SEL := Color(1.0, 0.969, 0.808)                # #FFF7CE
const C_L_INK := Color(0.086, 0.094, 0.11)               # #16181C 正文 / 线
const C_L_SUB := Color(0.361, 0.376, 0.408)              # #5C6068
const C_L_INV := Color(0.98, 0.98, 0.98)
const C_D_BG := Color(0.059, 0.063, 0.075)               # #0F1013
const C_D_PANEL := Color(0.102, 0.11, 0.129, 0.94)       # #1A1C21
const C_D_INK := Color(0.925, 0.933, 0.941)              # #ECEEF0
const C_D_SUB := Color(0.573, 0.592, 0.627)              # #9297A0
const C_D_INV := Color(0.059, 0.063, 0.075)
const C_D_CARD := Color(0.125, 0.133, 0.153)
const C_D_GHOST := Color(1.0, 1.0, 1.0, 0.133)           # 舞台上的描边英文名


## 平行四边形（右倾，原作按钮 / 页签）：r 外接矩形，skew 顶边右移量；fill / line 的 a = 0 时不画
static func para(ci: CanvasItem, r: Rect2, skew: float, fill: Color, line := Color(0, 0, 0, 0), w := 1.0) -> void:
	var p := PackedVector2Array([Vector2(r.position.x + skew, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)])
	if fill.a > 0.0:
		ci.draw_colored_polygon(p, fill)
	if line.a > 0.0:
		p.append(p[0])
		ci.draw_polyline(p, line, w, true)


## 黄黑警示条（45°，条宽 step）：phase = 滚动像素（调用方按时间算；减少动态时传 0）
static func hazard(ci: CanvasItem, r: Rect2, phase := 0.0, a := C_ACC, b := C_HZ, step := 8.0) -> void:
	ci.draw_rect(r, a)
	var h := r.size.y
	var x := -h - step * 2.0 + fposmod(phase, step * 2.0)
	while x < r.size.x + h:
		var q := _clip_poly_x(PackedVector2Array([r.position + Vector2(x, h), r.position + Vector2(x + step, h), r.position + Vector2(x + step + h, 0), r.position + Vector2(x + h, 0)]), r.position.x, r.end.x)
		if q.size() >= 3:
			ci.draw_colored_polygon(q, b)
		x += step * 2.0


## 多边形按竖直线 x0 / x1 裁切（Sutherland–Hodgman 两刀）
static func _clip_poly_x(p: PackedVector2Array, x0: float, x1: float) -> PackedVector2Array:
	for side in 2:
		var out := PackedVector2Array()
		var n := p.size()
		var xe := x0 if side == 0 else x1
		for i in n:
			var a := p[i]
			var b := p[(i + 1) % n]
			var ina := a.x >= x0 if side == 0 else a.x <= x1
			var inb := b.x >= x0 if side == 0 else b.x <= x1
			if ina:
				out.append(a)
			if ina != inb and absf(b.x - a.x) > 0.0001:
				out.append(a.lerp(b, (xe - a.x) / (b.x - a.x)))
		p = out
		if p.size() < 3:
			return p
	return p


## 职业框：图标装在方框里（卡上 16 / 名字旁 22 / 左轨 36）；on = 强调色底 + 黑图标；ink / inv = 所在场的墨色与反色
static func class_box(ci: CanvasItem, pos: Vector2, s: float, cls: String, on := false, ink := C_D_INK, inv := C_D_INV, a := 1.0) -> void:
	ci.draw_rect(Rect2(pos, Vector2(s, s)), fa(C_ACC if on else ink, a))
	class_glyph(ci, cls, pos + Vector2(s, s) / 2.0, s * 0.3, fa(C_HZ if on else inv, a), maxf(1.4, s / 12.0))


## 大数字：微型英文代码 + 小号中文标签，下方大号数值（右侧数据面板）；返回数值宽度
static func stat_big(ci: CanvasItem, font: Font, pos: Vector2, label: String, en_s: String, val: String, size := 22, ink := C_L_INK, sub := C_L_SUB, a := 1.0, max_w := 0.0) -> float:
	label = Loc.s(label)   # 本地化（docs/276 §10）：中文模式原样返回
	if Loc.en():   # 英文版：只写一个标签（英文缩写），不再并排中文名的译文（HP / HP、ATK / Mon3tr 会挤在一起）
		code(ci, font, pos, en_s if en_s != "" else label, 8, fa(sub, a))
		return text_at(ci, font, pos + Vector2(0, 12), val, size, fa(ink, a), "la", size >= 18)
	var ew := code(ci, font, pos, en_s, 8, fa(sub, a))
	if Loc.on() and max_w > 0.0:   # 日韩：中文名那格写不进列宽就缩，不压下一列（docs/276 §16.7）
		at_w(ci, font, pos + Vector2(ew + 4, -2), label, 9, fa(sub, a), max_w - ew - 4.0)
	else:
		text_at(ci, font, pos + Vector2(ew + 4, -2), label, 9, fa(sub, a))
	return text_at(ci, font, pos + Vector2(0, 12), val, size, fa(ink, a), "la", size >= 18)


## C 平行四边形页签 + 可滑动的强调下划线（pos 可为小数）；亮场配色；返回每个页签的命中矩形
static func c_tabs(ci: CanvasItem, font: Font, r: Rect2, names: Array, pos: float, skew := 8.0, size := 13, a := 1.0) -> Array:
	var tw := r.size.x / names.size()
	var cur := int(round(pos))
	var out: Array = []
	var tc: Array = tab_cols(font, names.map(func(s): return Loc.s(str(s))), size, r.size.x, skew + 13.0) if Loc.on() else []   # 外文：各页签按字宽分格（docs/276 §16.7）
	var nums := Loc.on()   # 外文：有一个页签写不下序号就都不写
	for i in (names.size() if nums else 0):
		var nw: float = font.get_string_size(Loc.s(str(names[i])), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		nums = nums and tc[2][i + 1] - tc[2][i] - 4.0 - nw >= 2.0 * (skew + 16.0)
	for i in names.size():
		var tr := Rect2(r.position.x + i * tw + 2, r.position.y, tw - 4, r.size.y - 6)
		if Loc.on():
			tr.position.x = r.position.x + tc[2][i] + 2.0
			tr.size.x = tc[2][i + 1] - tc[2][i] - 4.0
		var on := i == cur
		para(ci, tr, skew, fa(C_L_INK, a) if on else Color(0, 0, 0, 0), fa(C_L_INK, a))
		if Loc.on():
			var tn := Loc.s(str(names[i]))
			if nums:
				code(ci, font, tr.position + Vector2(skew + 4, 2), "%02d" % (i + 1), 7, fa(C_ACC if on else C_L_SUB, a))
			text_at(ci, tc[0], tr.get_center() + Vector2(0, 2), tn, tc[1], fa(C_L_INV if on else C_L_INK, a), "mm")
			out.append(Rect2(r.position.x + tc[2][i], r.position.y, tc[2][i + 1] - tc[2][i], r.size.y))
			continue
		if tr.size.x - font.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x >= 2.0 * (skew + 16.0):   # 窄页签（手机四页签）不画序号，免得压字
			code(ci, font, tr.position + Vector2(skew + 4, 2), "%02d" % (i + 1), 7, fa(C_ACC if on else C_L_SUB, a))
		text_at(ci, font, tr.get_center() + Vector2(0, 2), names[i], size, fa(C_L_INV if on else C_L_INK, a), "mm")
		out.append(Rect2(r.position.x + i * tw, r.position.y, tw, r.size.y))
	var ux := r.position.x + pos * tw
	if Loc.on():   # 下划线跟着页签的宽走
		var p0 := clampi(floori(pos), 0, names.size() - 1)
		var p1 := mini(p0 + 1, names.size() - 1)
		ux = r.position.x + lerpf(tc[2][p0], tc[2][p1], pos - p0)
		tw = r.position.x + lerpf(tc[2][p0 + 1], tc[2][p1 + 1], pos - p0) - ux
	ci.draw_rect(Rect2(ux + 6, r.end.y - 3, tw - 12, 3), fa(C_ACC, a))
	ci.draw_line(Vector2(r.position.x, r.end.y), r.end, fa(C_L_INK, a), 1.0)
	return out


## C 面板（亮场）：白底 + 1 px 墨色框；sel = 选中底 + 2 px 框 + 左侧 4 px 强调条
static func cpanel(ci: CanvasItem, r: Rect2, sel := false, a := 1.0) -> void:
	ci.draw_rect(r, fa(C_L_SEL if sel else C_L_PANEL, a))
	ci.draw_rect(r, fa(C_L_INK, a), false, 2.0 if sel else 1.0)
	if sel:
		ci.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), fa(C_ACC, a))


## C 标签片：面板底 + 左侧 UI.PURPLE 色条（PURPLE 仍只做干员标签）；dark = 画在暗场上；返回占位宽度（含 6 间距）
static func ctag(ci: CanvasItem, font: Font, pos: Vector2, s: String, size := 11, dark := true, a := 1.0) -> float:
	s = Loc.short(s)   # 本地化（docs/276 §10）：中文模式原样返回
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 16.0
	var h := size + 8.0
	var ink := C_D_INK if dark else C_L_INK
	ci.draw_rect(Rect2(pos, Vector2(w, h)), fa(C_D_PANEL if dark else C_L_PANEL, a))
	ci.draw_rect(Rect2(pos, Vector2(w, h)), fa(ink, a), false, 1.0)
	ci.draw_rect(Rect2(pos, Vector2(3, h)), fa(PURPLE, a))
	# 竖向按字形居中（11-01 巡检二轮：原先顶边 +4 按字体 ascent 排，中文字贴着框底）
	text_at(ci, font, pos + Vector2(9, h / 2.0), s, size, fa(ink, a), "lm")
	return w + 6.0


## C 斜带（图鉴 C4'）：职业色实带 + 右侧一道细带（暗场里是浅墨色）；与 class_band 同一扫入规则：新带从左扫到位盖住 prev
## b0 = 主带底边左 x，w = 带宽，run = 顶边相对底边右移，thin = (细带相对主带的偏移, 细带宽)
static func c_band(ci: CanvasItem, h: float, b0: float, w: float, run: float, col: Color, prev: Color, t: float, alpha := 0.6, thin := Vector2(258, 16), ink := C_D_INK, a := 1.0) -> void:
	var e := ease_io(t)
	if e < 1.0 and prev.a > 0.0:
		_c_band_poly(ci, h, b0, w, run, Color(prev.r, prev.g, prev.b, alpha * a))
		_c_band_poly(ci, h, b0 + thin.x, thin.y, run, Color(ink.r, ink.g, ink.b, 0.86 * a))
	var dx := -900.0 * w / 240.0 * (1.0 - e)
	_c_band_poly(ci, h, b0 + dx, w, run, Color(col.r, col.g, col.b, alpha * a))
	_c_band_poly(ci, h, b0 + thin.x + dx, thin.y, run, Color(ink.r, ink.g, ink.b, 0.86 * a))


static func _c_band_poly(ci: CanvasItem, h: float, x0: float, w: float, run: float, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, h), Vector2(x0 + w, h), Vector2(x0 + w + run, 0), Vector2(x0 + run, 0)]), c)


## 名册卡上的人物：整数倍（@2x 像素 1 / 2 / 3 倍；放不下高度时退到 0.5 = 原始像素 1:1），整身放进卡里、裁进卡框
## （与 roster_card 同一规则，图鉴 C4' 的卡用）；od：{tex, frames, bb, hires}；name_h = 底部名字条高
static func card_art(ci: CanvasItem, r: Rect2, od: Dictionary, frame: int, col := Color.WHITE, name_h := 24.0) -> void:
	var tx: Texture2D = od.get("tex")
	if tx == null:
		return
	var hi: float = od.get("hires", 1.0)
	var fw: float = tx.get_width() / float(maxi(1, int(od.get("frames", 1))))
	var bb: Rect2 = card_bb(od, tx)
	var src := Rect2(fw * frame + bb.position.x, bb.position.y, bb.size.x, bb.size.y)
	blit_clipped(ci, tx, card_place(r, fw, tx.get_height(), hi, bb, name_h, float(od.get("ds", 1.0))), src, r.grow(-1.0), col)


## 名册卡 / 图鉴格子里的小人（10-21 用户：居中、统一缩放、留在名字条之上，长武器 / 大盾不另降倍但整幅在格子内）：
## 倍数按卡的尺寸与 CARD_FIT（全员待机并集的最大宽高，@2x 像素）取 CARD_STEPS 里放得下的最大一档，同一种卡里每人同倍率、看上去一样大；
## 脚底点（画布水平中线、脚底行）对齐卡中线与名字条上方的同一条底线（脚下的阴影 / 衣摆留 8 像素）；横向超出时只平移不缩放。
## 返回贴图并集区 bb 在屏幕上的目标矩形
const CARD_REF := Vector2(100.0, 100.0)   # 10-21 实测：浊心待机举杖高 99、归溟锯盘宽 98（@2x 像素）
## 舞台立绘取倍数用 CARD_REF；格子小人用实测并集 CARD_FIT（放得下的上限，差 1 像素以内算放得下）
const CARD_FIT := Vector2(98.0, 99.0)
## 非整数档只取规律丢像素的分数（10-21 用户要放大到 0.85 左右）：0.8 = 每 5 个 @2x 像素画成 4 个（桌面图鉴 80 × 110 / 名册 82 × 112），
## 0.6 = 每 5 个画成 3 个（手机 62 × 88–90）；0.833 / 0.875 在桌面卡里放不下归溟的锯盘与浊心举杖
const CARD_STEPS := [3.0, 2.0, 1.0, 0.875, 0.8, 0.75, 0.6, 0.5]

static func card_place(r: Rect2, fw: float, fh: float, hi: float, bb: Rect2, name_h: float, ds := 1.0) -> Rect2:
	var room := Vector2(r.size.x - 2.0, r.size.y - name_h - 4.0)   # 横向到裁切框（r.grow(-1)）为止
	var kk: float = 0.5
	for st in CARD_STEPS:
		if CARD_FIT.x * st <= room.x + 1.0 and CARD_FIT.y * st <= room.y + 1.0:
			kk = st
			break
	var k: float = kk * 2.0 / hi * ds
	var base := Vector2(r.get_center().x, r.end.y - name_h - 2.0 - 8.0 * kk)
	var dst := Rect2(foot_pos(base, bb, fw, fh, hi, k), bb.size * k)
	var inner := r.grow(-1.0)
	dst.position.x += maxf(0.0, inner.position.x - dst.position.x) - maxf(0.0, dst.end.x - inner.end.x)
	dst.position.y += maxf(0.0, inner.position.y - dst.position.y)
	dst.position = dst.position.round()
	dst.size = dst.size.round()
	return dst


## 小人的待机帧并集区：有 bb（立绘已算）就用；没有就自己算一次存进 card_bb（10-21：选人名册里还没上过舞台的干员只有整帧，
## 整帧顶边越界被往下推，水月等大画布的人会沉到名字条后面）。不写 bb，免得跳过选人页 _op_art 的剪影计算
static func card_bb(od: Dictionary, tx: Texture2D) -> Rect2:
	if od.has("bb"):
		return od.bb
	if not od.has("card_bb"):
		od["card_bb"] = idle_bb(tx, int(od.get("frames", 1)))
	return od.card_bb


## 立绘按脚底点摆放（10-21 水月）：foot = 屏幕上的脚底点，返回并集区 bb 的左上角；脚底点 = 画布水平中线、foot_row 行。
## 原来按并集区底边 / 中线摆，水月伞尖在脚下 14 像素、整个人被抬高，大画布的人横向也偏
static func foot_pos(foot: Vector2, bb: Rect2, fw: float, fh: float, hi: float, k: float) -> Vector2:
	return foot - (Vector2(fw / 2.0, foot_row(fh, hi)) - bb.position) * k


## 干员整体显示倍率（sprites.draw_scale，水月 96 画布 0.9）：界面小人 / 立绘同局内一样乘上，和别人一样大
static func op_scale(def) -> float:
	return float(def.get("sprites", {}).get("draw_scale", 1.0)) if def is Dictionary else 1.0


## 帧内脚底行（贴图像素）：48 画布 46；64 口径 60，96 / 128 加边画布各加一半边宽（docs/108 §5）
static func foot_row(fh: float, hi: float) -> float:
	var c: float = fh / hi
	return (46.0 if c <= 48.0 else 60.0 + (c - 64.0) / 2.0) * hi


## 立绘适配（选人 B+ 与图鉴 C4' 同一规则）：在舞台框里（四边留 m）取 ≤ kmax 的最大整数倍（@2x 像素），使待机帧并集区整个放得下；
## w2 / h2 = 并集区按 @2x 像素的宽高；中心先放在 cx，放不下再往舞台里挪；返回 [倍数, 脚底中点]
## full2：完整并集高度（含按 fit_h 不计入降倍的角 / 武器）；给了就保证整幅仍在舞台框内（框边留 2，10-21 浊心待机举杖）
static func art_fit(w2: float, h2: float, stage: Rect2, kmax: float, cx: float, foot_y: float, m := 8.0, full2 := 0.0) -> Array:
	var k: float = maxf(1.0, floorf(kmax))
	while k > 1.0 and (w2 * k > stage.size.x - 2.0 * m or h2 * k > foot_y - stage.position.y - m or full2 * k > foot_y - stage.position.y - 2.0):
		k -= 1.0
	var half: float = w2 * k / 2.0
	cx = clampf(cx, stage.position.x + m + half, stage.end.x - m - half)
	return [k, Vector2(cx, foot_y)]


## 干员立绘判倍率用的高度（贴图像素）：旧 64 画布（48 < 帧高 / hires ≤ 64，docs/103 §5），角 / 帽 / 武器超出「身体」的部分不触发降倍——
## 按 STAND_FIT 美术像素封顶（docs/103 §3 站立高上限 36 + 1）；48 及大于 64 的原生画布使用完整并集高度。只给干员用。
const STAND_FIT := 37.0
## 干员小图标的取景窗（帧内贴图像素）：按固定框缩放的小图标（招募 / 升级卡、属性面板、开场说明）原来按整帧高缩放，
## 64 画布（docs/103 §5）会让人物缩到 3/4。64 画布起取「以脚底为准的旧 48 画布范围」：foot − (24, 46) 起 48 × 48 美术像素，
## 版式与 48 画布逐像素相同（站立高 + 头饰 ≤ 46 都在窗内）；48 画布返回整帧（结果不变）
static func op_win(fw: float, fh: float, hi: float, foot) -> Rect2:
	if fh / hi <= 48.0 or not (foot is Array) or foot.size() < 2:
		return Rect2(0, 0, fw, fh)
	var x0: float = clampf((float(foot[0]) - 24.0) * hi, 0.0, fw - 48.0 * hi)
	var y0: float = clampf((float(foot[1]) - 46.0) * hi, 0.0, fh - 48.0 * hi)
	return Rect2(x0, y0, 48.0 * hi, 48.0 * hi)
static func fit_h(bb: Rect2, fh: float, hi: float) -> float:
	# 旧 64 画布身体高度封顶不适用于完整原生 Spine 画布。
	if fh / hi <= 48.0 or fh / hi > 64.0:
		return bb.size.y
	return minf(bb.size.y, STAND_FIT * hi)


## 待机帧并集区（各帧非透明区的并集，立绘按它对齐、不抖）；读不到图（无头）就用整帧
static func idle_bb(tx: Texture2D, frames: int) -> Rect2:
	if tx == null:
		return Rect2()
	var mk := StringName("_idle_bb_%d" % frames)   # 记在贴图上：选人 / 图鉴 / 编队各页共用，只从显存读回一次（12-28）
	if tx.has_meta(mk):
		return tx.get_meta(mk)
	var fw: int = tx.get_width() / maxi(1, frames)
	var out := Rect2(0, 0, fw, tx.get_height())
	var img := tx.get_image()
	if img == null or img.is_empty():
		return out
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var u := Rect2i()
	for f in maxi(1, frames):
		var r := img.get_region(Rect2i(f * fw, 0, fw, img.get_height())).get_used_rect()
		if r.size.x > 0:
			u = r if u.size.x == 0 else u.merge(r)
	out = Rect2(u) if u.size.x > 0 else out
	tx.set_meta(mk, out)
	return out

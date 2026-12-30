extends RefCounted
## 结算样式的公共件（10-28 用户「结算页设计的不太好看，重新设计一下」，选定方向 A，见 settle_report.gd）：
## 只读 settlement_screen 的 model / rows，画在 1280×720 版面单位里（调用方已 draw_set_transform 到 s.origin + s.scale）。
## 子类实现 draw()、buttons()、end_t()；入场时间轴按胜利写，失败乘 loss_k 拉长。
const HH = preload("res://scripts/screens/hh_style.gd")
const UM = preload("res://scripts/ui_motion.gd")
const TUI = preload("res://scripts/screens/tide_ui.gd")
const D = preload("res://scripts/data.gd")
const RunStats = preload("res://scripts/run/run_stats.gd")   # 编队输出占比（pct_label）
const Roster = preload("res://scripts/core/roster.gd")
const OpFig = preload("res://scripts/screens/op_figure.gd")

const MAG := Color8(232, 64, 128)      # 失败 / 击倒（洋红，docs/37）
const UI = preload("res://scripts/ui.gd")
const PHONE_MIN_FS := 15

# The screen owns its style; the backref must not retain run artwork.
var _screen_ref: WeakRef
var s:
	get:
		return _screen_ref.get_ref() if _screen_ref != null else null
	set(value):
		_screen_ref = weakref(value) if value != null else null
var ci: CanvasItem
var won := true
var t := 0.0
var fa := 1.0  # 当前组透明度
var _pc := {}  # 像素字上下文（含页面缩放）


func _init(screen) -> void:
	s = screen


func end_win() -> float:
	return 3.2


func end_loss() -> float:
	return 3.8


func end_t() -> float:
	return end_win() if s._won() else end_loss()


## 画一帧：子类先调 begin
func begin(canvas: CanvasItem) -> void:
	ci = canvas
	won = s._won()
	t = s.elapsed
	fa = 1.0
	_base = TUI.ctx(ci).xf
	reset_xf()


var _base := Transform2D.IDENTITY


## 局部变换：绕版面点 c 旋转 rot、缩放 sv（翻牌 / 盖章用）；像素字上下文跟着换
func xf(c: Vector2, rot := 0.0, sv := Vector2.ONE, off := Vector2.ZERO) -> void:
	var L := Transform2D(0.0, Vector2.ONE * s.scale, 0.0, s._o) * Transform2D(rot, sv, 0.0, c + off) * Transform2D(0.0, -c)
	ci.draw_set_transform_matrix(L)
	var x: Transform2D = _base * L
	_pc = {"xf": x, "inv": x.affine_inverse(), "k": maxf(0.01, absf(x.get_scale().y))}


func reset_xf() -> void:
	ci.draw_set_transform(s._o, 0, Vector2.ONE * s.scale)
	var x: Transform2D = _base * Transform2D(0.0, Vector2.ONE * s.scale, 0.0, s._o)
	_pc = {"xf": x, "inv": x.affine_inverse(), "k": maxf(0.01, x.get_scale().x)}


## 时间轴进度（t0 / dur 按胜利写）
func k(t0: float, dur: float) -> float:
	var f: float = 1.0 if won else end_loss() / end_win()
	return clampf((t - t0 * f) / maxf(0.001, dur * f), 0.0, 1.0)


func ek(t0: float, dur: float) -> float:
	return UM.out_cubic(k(t0, dur))


func fs(size: int) -> int:
	return UI.phone_body_step(maxi(size, PHONE_MIN_FS)) if Cfg.phone_ui() else size


## 中文字：pos 左上；align 0 左 1 中 2 右
func txt(x: float, y: float, text: String, size := 18, col := HH.LIGHT, align := 0, width := -1.0) -> float:
	if fa <= 0.0 or text == "":
		return 0.0
	text = UI.Loc.s(text)   # 本地化（docs/276 §12）：先翻再量、再画
	var z := fs(size)
	col = UI.small_ink(col, size)
	var w: float = s.g.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	if width > 0.0 and w > width and UI.Loc.on():   # 外文长：缩进格子里写全，不硬切（docs/276 §16.7）
		var f := UI.word_fit(s.g.font, text, z, width, 14 if Cfg.phone_ui() else 10)
		var fx: float = x - (0.0 if align == 0 else (f[2] * 0.5 if align == 1 else f[2]))
		ci.draw_string(f[0], Vector2(fx, y + size - (z - f[1]) * 0.4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, f[1], Color(col, col.a * fa))
		return f[2]
	if width > 0.0:
		w = minf(w, width)
	var ox := 0.0 if align == 0 else (w * 0.5 if align == 1 else w)
	ci.draw_string(s.g.font, Vector2(x - ox, y + size), UI.Loc.s(text), HORIZONTAL_ALIGNMENT_LEFT, width, z, Color(col, col.a * fa))
	return w


func tw(text: String, size: int) -> float:
	text = UI.Loc.s(text)
	return s.g.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size)).x


## 像素字（5×7，按屏幕像素取整）；pos.y 是字的竖直中线
func px(pos: Vector2, text: String, kk: float, col: Color, align := 0, track := 1) -> float:
	if fa <= 0.0:
		return TUI.ptext_w(_pc, text, kk, track)
	return TUI.ptext(ci, _pc, pos, text, kk, Color(col, col.a * fa), track, align)


func px_w(text: String, kk: float, track := 1) -> float:
	return TUI.ptext_w(_pc, text, kk, track)


## 像素描边字（一圈 line、中间 fill）
func px_line(pos: Vector2, text: String, kk: float, line: Color, fill: Color, align := 0) -> float:
	var d := maxf(1.0, kk / 3.0)
	for o in [Vector2(-d, 0), Vector2(d, 0), Vector2(0, -d), Vector2(0, d), Vector2(-d, -d), Vector2(d, d), Vector2(-d, d), Vector2(d, -d)]:
		px(pos + o, text, kk, line, align)
	return px(pos, text, kk, fill, align)


func rect(r: Rect2, col: Color, filled := true, w := 1.0) -> void:
	if fa <= 0.0:
		return
	ci.draw_rect(r, Color(col, col.a * fa), filled, w if not filled else -1.0)


func poly(pts: PackedVector2Array, col: Color) -> void:
	if fa > 0.0:
		HH.fill(ci, pts, Color(col, col.a * fa))


## 平行四边形（左下 → 右上斜，斜率 HH.SKEW）
func para(r: Rect2, col: Color, line := Color(0, 0, 0, 0), w := 1.5) -> void:
	if fa > 0.0:
		HH.para(ci, r, Color(col, col.a * fa), Color(line, line.a * fa), w)


## 干员待机第一帧（screens/op_figure.gd：全员同一比例、脚底对齐框底、超出裁掉）。max_k = 每美术像素最多几屏幕像素。返回实际画出的矩形
func art(key: String, box: Rect2, mod := Color.WHITE, max_k := 6.0) -> Rect2:
	if fa <= 0.0:
		return Rect2()
	var idle: Dictionary = s.g.panel_ui.op_idle(key)
	return OpFig.draw(ci, idle, box, 0, Color(mod, mod.a * fa), minf(max_k, OpFig.k_for(box.size.y)))


func relic_tex(id: String) -> Texture2D:
	return s.g.run_stats._relic_tex(id)


## 逐位滚动的计数器（11-05 用户「结算页的数字加一下」，手法参考 RhineLabUI 的 Rolling Number）：kk = 0–1 线性进度（内部缓出），
## 数值从 0 涨到终值，每一位像机械计数器往上翻（个位一直转，高位在低位进位时才翻一格：旧字上移淡出、新字自下升入）；
## 数字等宽排（不抖），千分位逗号随位数出现；落定后 0.3 秒带一道青光（land = 落定时刻，时间轴秒，同 k() 的 t0 口径）。
## 减少动态 / 无头：直接终值。align 0 左 1 中 2 右（按终值宽度对齐，滚动中不跳位）
func odo(x: float, y: float, value: float, kk: float, size := 18, col := HH.LIGHT, prefix := "", suffix := "", land := -1.0, align := 0) -> void:
	if fa <= 0.0:
		return
	if UM.rm() or UM.skip_all():
		kk = 1.0
	var z := fs(size)
	var fnt: Font = s.g.font
	var n_final: int = int(round(value))
	var final_s: String = num(float(n_final))
	var dw: float = fnt.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	var cw: float = fnt.get_string_size(",", HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	var nd := 0
	for ch in final_s:
		if ch >= "0" and ch <= "9":
			nd += 1
	var total_w: float = tw(prefix, size) + nd * dw + (final_s.length() - nd) * cw + tw(suffix, size)
	var cx: float = x - (0.0 if align == 0 else (total_w * 0.5 if align == 1 else total_w))
	var by: float = y + size
	var c := Color(col, col.a * fa)
	if kk >= 1.0 and land >= 0.0:
		var lf: float = 1.0 - clampf((t - land * (1.0 if won else end_loss() / end_win())) / 0.3, 0.0, 1.0)
		if lf > 0.0:
			c = c.lerp(Color(HH.CYB, c.a), lf)
	var v: float = float(n_final) if kk >= 1.0 else value * UM.out_cubic(kk)
	var shown: int = maxi(1, str(int(floor(v))).length())
	if prefix != "":
		ci.draw_string(fnt, Vector2(cx, by), UI.Loc.s(prefix), HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
		cx += tw(prefix, size)
	var di: int = nd   # 从高位往低位：di = 这一位的位次 + 1
	for ch in final_s:
		if not (ch >= "0" and ch <= "9"):
			if di <= shown:
				ci.draw_string(fnt, Vector2(cx, by), UI.Loc.s(ch), HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
			cx += cw
			continue
		di -= 1
		if di >= shown:
			cx += dw   # 还没涨到这一位：留位不画前导零
			continue
		var p10: float = pow(10.0, di)
		var d: int = int(floor(v / p10)) % 10
		var fr := 0.0
		if kk < 1.0:
			fr = fmod(v, 1.0) if di == 0 else clampf(fmod(v, p10) - (p10 - 1.0), 0.0, 1.0)
		if fr > 0.0:
			var off: float = z * 0.8 * fr
			ci.draw_string(fnt, Vector2(cx, by - off), UI.Loc.s(str(d)), HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color(c, c.a * (1.0 - fr)))
			ci.draw_string(fnt, Vector2(cx, by + z * 0.8 - off), UI.Loc.s(str((d + 1) % 10)), HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color(c, c.a * fr))
		else:
			ci.draw_string(fnt, Vector2(cx, by), UI.Loc.s(str(d)), HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
		cx += dw
	if suffix != "":
		ci.draw_string(fnt, Vector2(cx, by), UI.Loc.s(suffix), HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)


func num(v: float) -> String:
	return s.g.run_stats.fmt_n(v)


func mmss(v: float) -> String:
	return "%02d:%02d" % [int(v) / 60, int(v) % 60]


func diff_name() -> String:
	return diff_name_of(int(s.g.preset), int(s.g.tier))


## 批跑 / --diff / --tide 局 preset = -1：写「潮位 N」，不再被夹成「常规」（11-17 协调人定）
static func diff_name_of(preset: int, tier: int) -> String:
	if preset < 0:
		return "潮位 %d" % tier
	return D.diff_name(preset)


## 本局难度的附加说明（11-17 用户「结算上面没有显示难度」）：认知塑造投入的生机细胞数，没点就不写
func diff_extra() -> String:
	return diff_extra_of(int(s.g.meta_cells))


static func diff_extra_of(cells: int) -> String:
	return ("认知塑造 %d" % cells) if cells > 0 else ""


func grade() -> String:
	return s.grade(s.model, s.g.preset)


## 队长主题色（10-28 用户：结算 / 分享卡配色跟随本局队长；col 取 data/characters/*.json，选人 / 图鉴同一张）：
## OKHSL 明度夹 0.62–0.84、饱和封顶 0.85（过暗 / 过亮的设定色在暗底上仍能作字色）；失败同色降饱和、略压暗
static func lead_theme(c: Color, win: bool) -> Color:
	var sa := minf(c.ok_hsl_s, 0.85)
	var l := clampf(c.ok_hsl_l, 0.62, 0.84)
	if not win:
		sa *= 0.3
		l = minf(l, 0.66)
	return Color.from_ok_hsl(c.ok_hsl_h, sa, l)


func m() -> Dictionary:
	return s.model


## 主控行（rows 里 leader 的那一行；没有就第一行）
func leader_row() -> Dictionary:
	for r in s.rows:
		if r.leader:
			return r
	return s.rows[0] if not s.rows.is_empty() else {}


## 失败时击倒者一行字 / 胜利时结局名
func sub_line() -> String:
	if won:
		return str(m().get("ending_name", ""))
	if bool(m().get("quit", false)):
		return "放弃探索"
	var kl: Dictionary = m().get("killer", {})
	var n := RunStats.killer_name(kl)
	# 标签带冒号单独译：整句交给 s() 会从冒号拆开、去查「击倒」（队长像上的章，另一个意思，docs/276 §16.9）
	return UI.Loc.label("击倒：", UI.Loc.s(n)) if n != "" else "探索终止"


func boss_kills() -> int:
	var n := 0
	for b in m().get("bosses", []):
		if float(b.t1) >= 0.0 and not bool(b.get("retreat", false)):
			n += 1
	return n


## 关键藏品：按稀有度排（升华 / 遭诅 / 稀有 / 其余）
func key_relics(n: int) -> Array:
	var rank := {"升华": 0, "遭诅古物": 1, "稀有": 2}
	var out: Array = (m().get("relic_list", []) as Array).duplicate()
	out.sort_custom(func(a, b): return int(rank.get(str(a.rarity), 4)) < int(rank.get(str(b.rarity), 4)))
	return out.slice(0, n)


## 按钮表：[id, x, 宽, 文字, 主按钮, Rect2]；子类给位置
func btn_text(id: String) -> String:
	var tch: bool = Pad.touch_ui()
	var pad: bool = Pad.using
	match id:
		"share": return "分享战绩" if (pad or tch) else "分享  V"
		"feedback": return "意见反馈"
		"records": return "作战数据  SELECT" if pad else ("作战数据" if tch else "作战数据  Tab")
		"runs": return "对局记录"
		"title": return "返回主界面  B" if pad else ("返回主界面" if tch else "返回主界面  Esc")
		"meta": return "认知塑造  Y" if pad else ("认知塑造" if tch else "认知塑造  X")
		"hunt":
			if not Roster.can_hunt_from_settlement():
				return hunt_blocked_text()
			return ("寻访（持有 %d）  A" if pad else ("寻访（持有 %d）" if tch else "寻访（持有 %d）  Enter")) % Roster.tickets()   # 11-01 docs/211 D14：写明持有数
	return id


func btn(id: String, r: Rect2) -> Array:
	return [id, r.position.x, r.size.x, btn_text(id), id == "hunt" and Roster.can_hunt_from_settlement(), r]


## 寻访按钮不能点时的文字（与 Roster.hunt_block 一一对应；11-16：名册已满不再写成「无可用凭证」）
static func hunt_blocked_text() -> String:
	match Roster.hunt_block():
		"名册已全开": return "寻访（名册已全开）"
		"干员已全部入职": return "寻访（干员已全部入职）"
	return "寻访（无可用凭证）"


## 底栏缺省排法：一行从 x0 排到 x1，寻访最宽在最右；y / h 由子类定
func footer(y: float, h: float, x0 := 28.0, x1 := 1252.0, with_share := true) -> Array:
	var ids: Array = ["records"]
	if Cfg.runs_log_enabled():
		ids.append("runs")
	if with_share:
		ids.append("share")
	if preload("res://scripts/core/feedback.gd").enabled():
		ids.append("feedback")   # 反馈（docs/311）：没配当前平台的反馈目标就不显示
	ids.append_array(["title", "meta", "hunt"])
	var ws := {"records": 150.0, "runs": 120.0, "share": 130.0, "feedback": 120.0, "title": 200.0, "meta": 180.0, "hunt": 260.0}
	var total := 0.0
	for id in ids:
		total += float(ws[id])
	var gap := (x1 - x0 - total) / maxf(1.0, ids.size() - 1)
	var out: Array = []
	var x := x0
	for id in ids:
		out.append(btn(id, Rect2(x, y, ws[id], h)))
		x += float(ws[id]) + gap
	return out

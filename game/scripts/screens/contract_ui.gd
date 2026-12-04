extends RefCounted
## 危机合约界面的画法（docs/425 §10，协调人 11-30 口径）：炭黑底、深灰面板、原作危机合约红；
## 面板 45° 像素阶梯切角、粗分隔条（≥ 3 屏幕像素一格）、像素三角危机等级条、像素图标与赛季徽章。
## 所有尺寸按「格」算：一格 = TUI.cell(c, 2) 个屏幕像素（1920×1080 下 3 像素），换回本地单位 = P(c)。
const TUI = preload("res://scripts/screens/tide_ui.gd")

const BG := Color8(18, 18, 20)          # 炭黑底 #121214
const PANEL := Color8(28, 28, 32)       # 深灰面板 #1c1c20
const PANEL2 := Color8(38, 38, 44)      # 面板里的二级块
const PANEL3 := Color8(52, 52, 60)      # 描边 / 未亮的三角
const RED := Color8(200, 40, 45)        # 原作危机合约红 #c8282d
const RED_DK := Color8(110, 22, 26)
const RED_HI := Color8(236, 74, 70)
const WHITE := Color8(238, 238, 240)
const GREY := Color8(160, 160, 168)
const GREY2 := Color8(104, 104, 112)
const LOCK := Color8(70, 70, 78)
const GOLD := Color8(232, 190, 80)      # 本主题最佳刻度（少量点缀）

## 11×11 像素图标（# = 亮）。条目一个图形；黑底白形，原作「方块里一个白色图形」的读法，图形自画
const ICONS := {
	"hp_up": ["..###.###..", ".#########.", "###########", "#####.#####", "####...####", ".#.......#.", "..###.###..", "...##.##...", "....#.#....", ".....#.....", "..........."],
	"atk_up": [".........##", "........###", ".......###.", "......###..", ".....###...", "#...###....", ".#.###.....", "..###......", ".###.#.....", "##....#....", "#.........."],
	"speed": ["##...##....", ".##...##...", "..##...##..", "...##...##.", "....##...##", "...##...##.", "..##...##..", ".##...##...", "##...##....", "...........", "..........."],
	"elite": ["...........", "#....#....#", "##..###..##", "###.###.###", "###########", "###########", "###########", "...........", "###########", "###########", "..........."],
	"affix": [".....#.....", "....###....", "...##.##...", "..##...##..", ".##..#..##.", "##..###..##", ".##..#..##.", "..##...##..", "...##.##...", "....###....", ".....#....."],
	"boss": ["..#######..", ".#########.", "###########", "##..###..##", "##..###..##", "###########", ".####.####.", "..#######..", "..#.#.#.#..", "..#######..", "..........."],
	"warn": [".....#.....", "....###....", "....#.#....", "...##.##...", "...#.#.#...", "..##.#.##..", "..#..#..#..", ".##.....##.", ".#...#...#.", "###########", "..........."],
	"clock": ["...#####...", "..#.....#..", ".#...#...#.", "#....#....#", "#....#....#", "#....###..#", "#.........#", "#.........#", ".#.......#.", "..#.....#..", "...#####..."],
	"swarm": ["...........", "..##...##..", ".####.####.", ".####.####.", "..##...##..", "....###....", "...#####...", "...#####...", "....###....", "#.#.#.#.#.#", "..........."],
	"heart_down": ["..###.###..", ".#########.", "###########", "###########", "##.......##", ".#########.", "..#######..", "...#####...", "....###....", ".....#.....", "..........."],
	"atk_down": ["........##.", ".......###.", "......###..", ".....###...", "...........", "...###.....", "#.###......", ".###.......", "###.#......", "##...#.....", "#.........."],
	"cooldown": ["###########", ".#.......#.", "..#.....#..", "...#####...", "....###....", ".....#.....", "....#.#....", "...#...#...", "..#.###.#..", ".#########.", "###########"],
	"ult": [".....#.....", ".....#.....", "#...###...#", ".#.#####.#.", "..#######..", "###########", "..#######..", ".#.#####.#.", "#...###...#", ".....#.....", ".....#....."],
	"frost": [".....#.....", "..#..#..#..", "...#.#.#...", "....###....", ".#..###..#.", "###########", ".#..###..#.", "....###....", "...#.#.#...", "..#..#..#..", ".....#....."],
	"squad": [".##.....##.", "####...####", "####...####", ".##.....##.", "...........", "####...####", "####...####", "####...####", "####...####", "...........", "..........."],
	"cards": ["...#######.", "...#.....#.", ".#######.#.", ".#.....#.#.", ".#.....#.#.", ".#.....#.#.", ".#.....#.#.", ".#.....###.", ".#.....#...", ".#######...", "..........."],
	"late": ["..........#", "........#.#", "......#.#.#", "....#.#.#.#", "..#.#.#.#.#", "#.#.#.#.#.#", "#.#.#.#.#.#", "#.#.#.#.#.#", "#.#.#.#.#.#", "###########", "..........."],
	"shield": ["###########", "#.........#", "#..#####..#", "#..#...#..#", "#..#.#.#..#", ".#.#...#.#.", ".#..###..#.", "..#.....#..", "...#...#...", "....#.#....", ".....#....."],
	"lamp": [".....#.....", "....###....", "....###....", ".....#.....", "...#####...", "...#####...", "...#####...", "...#####...", "...#####...", ".#########.", "###########"],
	"wave": ["...........", "...####....", "..##..##...", ".##....##.#", "##......###", "...........", "...####....", "..##..##...", ".##....##.#", "##......###", "..........."],
	"mire": ["..#####....", ".#.....#...", "#..###..#..", "#.#...#.#..", "#.#.#.#.#..", "#.#..##.#..", "#..#....#..", ".#..####...", "..#........", "...##......", ".....####.."],
	"snow": ["...........", ".....#.....", "....###....", "...#.#.#...", "..#.....#..", "..#..#..#..", ".#..###..#.", ".#.#####.#.", "#.#######.#", "###########", "..........."],
	"collapse": ["#.........#", ".#.......#.", "..#.....#..", "...#...#...", "....#.#....", ".....#.....", "....#.#....", "...#...#...", "..#.....#..", ".#.......#.", "#.........#"],
	"boot": ["...........", "..####.....", "..####.....", "..####.....", "..####.....", "..#####....", "..#######..", ".#########.", ".##########", "...........", "#.#.#.#.#.#"],
	"box": ["...........", "###########", "#....#....#", "###########", "#.........#", "#...###...#", "#...#.#...#", "#...###...#", "#.........#", "###########", "..........."],
	"lock": ["...........", "...#####...", "..##...##..", "..#.....#..", "..#.....#..", ".#########.", ".#########.", ".####.####.", ".####.####.", ".#########.", "..........."],
}

static func ctx(ci: CanvasItem) -> Dictionary:
	return TUI.ctx(ci)


## 一格的本地长度
static func P(c: Dictionary) -> float:
	return TUI.cell(c, 2.0) / c.k


static func snap(c: Dictionary, v: Vector2) -> Vector2:
	return TUI.snap(c, v)


## 45° 像素阶梯切角面板：左上与右下各切 n 格；edge > 0 时外圈 edge 格描边色
static func panel(ci: CanvasItem, c: Dictionary, r: Rect2, n: int, fill: Color, edge_col := Color(0, 0, 0, 0), edge := 0, cut_tl := true, cut_br := true) -> void:
	var p := P(c)
	var a := snap(c, r.position)
	var b := snap(c, r.end)
	r = Rect2(a, b - a)
	if edge > 0 and edge_col.a > 0.0:
		_cut_fill(ci, r, n, p, edge_col, cut_tl, cut_br)
		r = r.grow(-edge * p)
		n = maxi(0, n - edge / 2)
	_cut_fill(ci, r, n, p, fill, cut_tl, cut_br)


static func _cut_fill(ci: CanvasItem, r: Rect2, n: int, p: float, col: Color, tl: bool, br: bool) -> void:
	var nt := n if tl else 0
	var nb := n if br else 0
	var y0 := r.position.y
	var y1 := r.end.y
	ci.draw_rect(Rect2(r.position.x, y0 + nt * p, r.size.x, r.size.y - (nt + nb) * p), col)
	for i in nt:
		var x := r.position.x + (nt - i) * p
		ci.draw_rect(Rect2(x, y0 + i * p, r.end.x - x, p), col)
	for i in nb:
		ci.draw_rect(Rect2(r.position.x, y1 - (i + 1) * p, r.size.x - (nb - i) * p, p), col)


## 粗分隔条（横 / 竖）：thick 格
static func bar_h(ci: CanvasItem, c: Dictionary, x0: float, x1: float, y: float, thick: int, col: Color) -> void:
	var p := P(c)
	var a := snap(c, Vector2(x0, y))
	var b := snap(c, Vector2(x1, y))
	ci.draw_rect(Rect2(a.x, a.y, b.x - a.x, thick * p), col)


static func bar_v(ci: CanvasItem, c: Dictionary, x: float, y0: float, y1: float, thick: int, col: Color) -> void:
	var p := P(c)
	var a := snap(c, Vector2(x, y0))
	var b := snap(c, Vector2(x, y1))
	ci.draw_rect(Rect2(a.x, a.y, thick * p, b.y - a.y), col)


## 位图（字符串行）按格画；unit = 一个位图点占几格
static func bitmap(ci: CanvasItem, c: Dictionary, rows: Array, top_left: Vector2, unit: float, col: Color) -> void:
	var p := P(c) * unit
	var o := snap(c, top_left)
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			if row[x] == "#":
				var x2 := x
				while x2 < row.length() and row[x2] == "#":
					x2 += 1
				ci.draw_rect(Rect2(o.x + x * p, o.y + y * p, (x2 - x) * p, p), col)
				x = x2
			else:
				x += 1


static func bitmap_size(c: Dictionary, rows: Array, unit: float) -> Vector2:
	return Vector2(str(rows[0]).length(), rows.size()) * P(c) * unit


static func icon(ci: CanvasItem, c: Dictionary, kind: String, center: Vector2, unit: float, col: Color) -> void:
	var rows: Array = ICONS.get(kind, ICONS.affix)
	bitmap(ci, c, rows, center - bitmap_size(c, rows, unit) * 0.5, unit, col)


## 像素三角：w 格宽（奇数），高 (w+1)/2 格；up = 尖朝上
static func ptri(ci: CanvasItem, c: Dictionary, top_left: Vector2, w: int, up: bool, col: Color, unit := 1.0) -> void:
	var p := P(c) * unit
	var o := snap(c, top_left)
	var h := (w + 1) / 2
	for r in h:
		var rw := (2 * r + 1) if up else (w - 2 * r)
		var x := o.x + ((h - 1 - r) if up else r) * p
		ci.draw_rect(Rect2(x, o.y + r * p, rw * p, p), col)


## 危机等级三角条：n 个三角上下交错咬合（原作那种），前 fill 个亮红；返回宽度
static func tri_bar(ci: CanvasItem, c: Dictionary, top_left: Vector2, n: int, fill: int, w := 7, unit := 1.0, on := RED, off := PANEL3) -> float:
	var p := P(c) * unit
	var h := (w + 1) / 2 + 1   # 多错开 1 格：相邻三角之间留一道阶梯缝，不连成一条
	for i in n:
		ptri(ci, c, top_left + Vector2(i * h * p, 0), w, i % 2 == 0, on if i < fill else off, unit)
	return ((n - 1) * h + w) * p


## 三角等级记号：tier 级 = tier 个小三角（▲ / ▲▼ / ▲▼▲）
static func tier_glyph(ci: CanvasItem, c: Dictionary, top_left: Vector2, tier: int, col: Color, unit := 1.0) -> void:
	tri_bar(ci, c, top_left, tier, tier, 5, unit, col, col)


## 赛季徽章（12-03 用户嫌旧三角水母不好看，改为程序栅格化的硬朗几何徽记，三个方向待审）：
##   A 警示菱：粗菱形框 + 内细框 + 几何水母（平顶伞盖 + 下半截外折一次的直触须）+ 左右红色刻痕 + 底部红斜纹；
##   B 六角盾：粗六角框 + 内细框 + 小伞盖压三道下沉 V 形（最下一道红）+ 框下红底条；
##   C 刻印三角：实心主题色三角 + 负形水母（挖空）+ 底部红斜纹带 + 右下错位红影（套印感）。
## 形状在 W×W 格里逐格求值（u, v ∈ ±1.15），按行合并成色段后缓存；颜色序号 1 主题色 / 2 红 / 3 底色（挖空）/ 4 暗主题色。
const EMBLEM_STYLE := "A"
const EMBLEM_STYLES := {"A": "警示菱", "B": "六角盾", "C": "刻印三角"}
static var _em_cache := {}


## 12-04 起先用 D1-a L1「错位纵深」贴图（用户选 L1；三层交错版定稿后替换）（tools/imagegen/contract_emblem_v5.py 出图，docs/425 §12.18）：
## art/ui/contract/emblem_<theme.emblem_tex>_<280|88|52>.png，一个贴图像素 = 一格；280 档自带字标组合（「潮汐」行动 #1 / TIDEWATER）。
## 换方案只替换这六张图；theme 没有 emblem_tex 或指定了 style 时退回下面的程序画法。
const EMBLEM_TEX_DIR := "res://art/ui/contract/emblem_%s_%d.png"
static var _em_tex := {}


static func emblem_tex(theme: Dictionary, size: float) -> Texture2D:
	var k := str(theme.get("emblem_tex", ""))
	if k == "":
		return null
	var cls := 280 if size >= 200.0 else (88 if size >= 70.0 else 52)
	var key := "%s/%d" % [k, cls]
	if not _em_tex.has(key):
		var path := EMBLEM_TEX_DIR % [k, cls]
		_em_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _em_tex[key]


## size = 徽记外框宽（本地单位）；style 空 = 贴图优先，其次 theme.emblem 或 EMBLEM_STYLE
static func emblem(ci: CanvasItem, c: Dictionary, center: Vector2, size: float, theme: Dictionary, bg := BG, style := "", alpha := 1.0) -> void:
	var p := P(c)
	if style == "":
		var tx := emblem_tex(theme, size)
		if tx != null:
			var sz := Vector2(tx.get_width(), tx.get_height()) * p
			ci.draw_texture_rect(tx, Rect2(snap(c, center - sz * 0.5), sz), false, Color(1, 1, 1, alpha))
			return
	var W := int(round(size / p))
	if W % 2 == 0:
		W += 1
	var st := style if style != "" else str(theme.get("emblem", EMBLEM_STYLE))
	var motif := str(theme.get("motif", "jelly"))
	var key := "%s/%s/%d" % [st, motif, W]
	if not _em_cache.has(key):
		_em_cache[key] = _em_runs(st, motif, W)
	var acc: Color = theme.accent
	var cols := [Color(0, 0, 0, 0), acc, RED, bg, Color(acc.darkened(0.45), acc.a)]
	var o := snap(c, center - Vector2(W, W) * p * 0.5)
	for run in _em_cache[key]:
		ci.draw_rect(Rect2(o.x + int(run[1]) * p, o.y + int(run[0]) * p, (int(run[2]) - int(run[1])) * p, p), cols[int(run[3])])


static func _em_runs(st: String, motif: String, W: int) -> Array:
	var out := []
	for y in W:
		var v := ((y + 0.5) / W * 2.0 - 1.0) * 1.15
		var x0 := 0
		var cur := 0
		for x in W + 1:
			var col := 0
			if x < W:
				col = _em_px(st, motif, ((x + 0.5) / W * 2.0 - 1.0) * 1.15, v)
			if col != cur:
				if cur != 0:
					out.append([y, x0, x, cur])
				cur = col
				x0 = x
	return out


static func _hex_in(u: float, v: float, s: float) -> bool:
	var hx := absf(u)
	var hy := absf(v)
	return hx <= s and hy <= 0.866 * s and hy <= 1.732 * (s - hx)


static func _tri_in(u: float, v: float) -> bool:
	return v >= -0.95 and v <= 0.8 and absf(u) <= (v + 0.95) / 1.75 * 1.02


static func _em_px(st: String, motif: String, u: float, v: float) -> int:
	match st:
		"B":
			if not _hex_in(u, v, 1.0):
				return 2 if v >= 0.93 and v <= 1.03 and absf(u) <= 0.46 else 0
			if not _hex_in(u, v, 0.87):
				return 1
			if not _hex_in(u, v, 0.80):
				return 3
			if not _hex_in(u, v, 0.76):
				return 4
			var m := _motif(motif, "B", u, v)
			return m if m != 0 else 3
		"C":
			if not _tri_in(u, v):
				return 2 if _tri_in(u - 0.08, v - 0.07) else 0
			if v >= 0.56:
				return 2 if posmod(int(floor((u + v) * 7.0)), 2) == 0 else 3
			return 3 if _motif(motif, "C", u, v + 0.08) != 0 else 1
		_:
			var d := absf(u) + absf(v)
			if d > 1.0:
				return 2 if absf(v) <= 0.045 and absf(u) >= 1.05 and absf(u) <= 1.14 else 0
			if d >= 0.87:
				return 1
			if d >= 0.80:
				return 3
			if d >= 0.76:
				return 4
			if v >= 0.48 and v <= 0.6 and d <= 0.7:
				return 2 if posmod(int(floor((u - v) * 9.0)), 2) == 0 else 3
			var m := _motif(motif, "A", u, v + 0.06)
			return m if m != 0 else 3


## 母题：水母 / 雪山；返回 0 空、1 主题色、2 红
static func _motif(motif: String, st: String, u: float, v: float) -> int:
	if motif == "peak":
		var x := u / 0.5
		var y := (v + 0.05) / 0.5
		if y >= -0.9 + 1.5 * absf(x) and y <= 0.7:
			return 0 if (y >= -0.15 and y <= -0.02) else 1
		return 0
	if st == "B":
		var x := u / 0.3
		var y := (v + 0.28) / 0.3
		if y <= 0.0 and x * x + y * y <= 1.0:
			return 0 if (y >= -0.42 and y <= -0.24) else 1
		if y >= 0.0 and y <= 0.22 and absf(x) <= 1.08:
			return 1
		for k in 3:
			var yk := 0.02 + k * 0.2
			var line := yk + 0.55 * (0.34 - absf(u))
			if absf(u) <= 0.34 and v >= line and v <= line + 0.085:
				return 2 if k == 2 else 1
		return 0
	# 水月：平顶伞盖（中间一道挖空横线）+ 五根折线触须（中间最长）
	var x := u / 0.4
	var y := (v + 0.12) / 0.4
	if y <= 0.0 and x * x + y * y <= 1.0:
		return 0 if (y >= -0.4 and y <= -0.24) else 1
	if y >= 0.0 and y <= 0.16 and absf(x) <= 1.1:
		return 1
	var lens := [0.95, 1.35, 1.7, 1.35, 0.95]
	for i in 5:
		var cx := -0.76 + i * 0.38
		var zig := (0.16 if y > 0.16 + float(lens[i]) * 0.5 else 0.0) * (-1.0 if i < 2 else (1.0 if i > 2 else 0.0))   # 下半截向外折一次（硬折线）
		if y >= 0.16 and y <= 0.16 + float(lens[i]) and absf(x - cx - zig) <= 0.1:
			return 1
	return 0


## 中文字：以 (x, 中线 y) 定位；align 0 左 / 1 中 / 2 右
static func txt(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, align := 0) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := pos.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	ci.draw_string(font, Vector2(x, pos.y + size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func txt_w(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## 红底按钮（切角）+ 白字 + 键名小牌
static func button(ci: CanvasItem, c: Dictionary, font: Font, r: Rect2, s: String, key: String, primary := true, size := 22) -> void:
	panel(ci, c, r, 3, RED if primary else PANEL2, RED_HI if primary else PANEL3, 1)
	var ky := r.position.y + r.size.y * 0.5
	if key != "":
		var kw := maxf(28.0, txt_w(font, key, 12) + 12.0)
		var kr := Rect2(r.end.x - kw - 14.0, ky - 11.0, kw, 22.0)
		panel(ci, c, kr, 0, RED if primary else PANEL2, Color(1, 1, 1, 0.75), 1)
		txt(ci, font, kr.get_center(), key, 12, WHITE, 1)
		txt(ci, font, Vector2(r.position.x + 22.0, ky), s, size, WHITE, 0)
	else:
		txt(ci, font, r.get_center(), s, size, WHITE, 1)


## 分组得分（12-03 用户：不用条形 → 六维雷达；12-04 用户嫌雷达「不太好看」，出两个方案对照）：
##   1 刻度雷达：外圈粗六边形 + 内圈只在辐条上点刻度点 + 虚线辐条；得分面 = 淡红底 + 网点（外半圈大点、内半圈小点）+ 亮红描边；
##     轴端横排「组名 + 数值牌」（白底黑字数值，满分灰字跟在后面）。
##   2 分段条：六组各一行，组名 + 斜切分段块（一块 = 1 级，满选分多时一块 = 2 级）+ 右侧大号数值；
##     亮块红、未亮块描边灰，满组的数值换主题红底。
## 六轴 / 六行顺序同 GROUPS（成长 / 续航 / 构筑 / 敌人 / Boss / 主题）；每轴按 maxs（本组满选分）归一。
## grow 0–1 = 展开动画；alpha = 整体淡入。--ccradar=1|2 切换（缺省 RADAR_STYLE）。
const RADAR_STYLE := 1
static var radar_style := RADAR_STYLE


static func radar(ci: CanvasItem, c: Dictionary, font: Font, center: Vector2, R: float, vals: Array, maxs: Array, labels: Array, grow := 1.0, alpha := 1.0, lab_size := 13) -> void:
	if radar_style == 2:
		group_bars(ci, c, font, Rect2(center.x - R * 2.4, center.y - R * 1.2, R * 4.8, R * 2.4), vals, maxs, labels, grow, alpha, lab_size)
	else:
		_radar1(ci, c, font, center, R, vals, maxs, labels, grow, alpha, lab_size)


static func _radar1(ci: CanvasItem, c: Dictionary, font: Font, center: Vector2, R: float, vals: Array, maxs: Array, labels: Array, grow: float, alpha: float, lab_size: int) -> void:
	var p := P(c)
	var n := vals.size()
	var dirs := []
	for i in n:
		var a := -PI * 0.5 + TAU * i / n
		dirs.append(Vector2(cos(a), sin(a)))
	# 底板：整块暗六边形
	var hexp := PackedVector2Array()
	for i in n:
		hexp.append(center + dirs[i] * R)
	ci.draw_colored_polygon(hexp, Color(Color8(22, 22, 27), alpha))
	# 虚线辐条
	for i in n:
		var d: Vector2 = dirs[i]
		var s := 0.0
		while s < R - 2.0 * p:
			ci.draw_line(center + d * s, center + d * minf(s + 2.0 * p, R), Color(PANEL3, alpha), p)
			s += 5.0 * p
	# 内圈：只在辐条上点刻度点（四分之一一档）
	for k in [0.25, 0.5, 0.75]:
		for i in n:
			var q := snap(c, center + dirs[i] * R * k)
			var ds := 2.0 * p if k == 0.5 else p
			ci.draw_rect(Rect2(q - Vector2(ds, ds) * 0.5, Vector2(ds, ds)), Color(GREY2, alpha))
	# 外圈粗框 + 顶点小方块
	var ring := hexp.duplicate()
	ring.append(hexp[0])
	ci.draw_polyline(ring, Color(Color8(84, 84, 94), alpha), 3.0 * p)
	for i in n:
		var q := snap(c, hexp[i])
		ci.draw_rect(Rect2(q - Vector2(2, 2) * p, Vector2(4, 4) * p), Color(Color8(84, 84, 94), alpha))
	# 得分面：淡红底 + 网点 + 亮红描边
	var poly := PackedVector2Array()
	var any := false
	for i in n:
		var f := clampf(float(vals[i]) / maxf(1.0, float(maxs[i])), 0.0, 1.0) * grow
		any = any or float(vals[i]) > 0.0
		poly.append(center + dirs[i] * R * maxf(f, 0.05))
	if any:
		ci.draw_colored_polygon(poly, Color(RED, 0.3 * alpha))
		var step := 3.0 * p
		var o := snap(c, center)
		var gy := -R
		var row := 0
		while gy <= R:
			var gx := -R + (step * 0.5 if row % 2 == 1 else 0.0)
			while gx <= R:
				var q := o + Vector2(gx, gy)
				if Geometry2D.is_point_in_polygon(q, poly):
					var ds := 2.0 * p if Vector2(gx, gy).length() > R * 0.5 else p
					ci.draw_rect(Rect2(snap(c, q) - Vector2(ds, ds) * 0.5, Vector2(ds, ds)), Color(RED_HI, 0.9 * alpha))
				gx += step
			gy += step
			row += 1
		var loop := poly.duplicate()
		loop.append(poly[0])
		ci.draw_polyline(loop, Color(RED_HI, alpha), 2.0 * p)
		for i in n:
			if float(vals[i]) > 0.0:
				var q := snap(c, poly[i])
				ci.draw_rect(Rect2(q - Vector2(3, 3) * p, Vector2(6, 6) * p), Color(RED_HI, alpha))
				ci.draw_rect(Rect2(q - Vector2(1.5, 1.5) * p, Vector2(3, 3) * p), Color(WHITE, alpha))
	# 轴端：组名 + 数值牌（上下两轴横排，左右四轴竖排）
	for i in n:
		var d: Vector2 = dirs[i]
		var on := float(vals[i]) > 0.0
		var nm := str(labels[i])
		var vs := str(int(vals[i]))
		var mx := "/%d" % int(maxs[i])
		var nw := txt_w(font, nm, lab_size)
		var vw := TUI.ptext_w(c, vs, 2.0) + 14.0
		var mw := txt_w(font, mx, lab_size - 2)
		var ph := 18.0
		# 横排「组名 [数值]/满」：上下两轴居中，左右四轴贴着顶点向外
		var w := nw + 6.0 + vw + 2.0 + mw
		var y := center.y + d.y * (R + 16.0) if absf(d.x) < 0.3 else center.y + d.y * R * 0.5
		var x0 := center.x - w * 0.5
		if d.x > 0.3:
			x0 = center.x + R * 0.87 + 12.0
		elif d.x < -0.3:
			x0 = center.x - R * 0.87 - 12.0 - w
		txt(ci, font, Vector2(x0, y), nm, lab_size, Color(GREY if on else GREY2, alpha))
		var tl := Vector2(x0 + nw + 6.0, y - ph * 0.5)
		var plate := Rect2(tl, Vector2(vw, ph))
		ci.draw_rect(plate, Color(WHITE if on else PANEL3, alpha))
		ci.draw_rect(Rect2(plate.position, Vector2(p * 2.0, ph)), Color(RED if on else GREY2, alpha))
		TUI.ptext(ci, c, Vector2(plate.end.x - 4.0, plate.get_center().y), vs, 2.0, Color(Color8(16, 16, 20) if on else GREY, alpha), 1, 2)
		txt(ci, font, Vector2(plate.end.x + 2.0, plate.get_center().y + 1.0), mx, lab_size - 2, Color(GREY2, alpha))


## 方案 2：分段条（也给结算 / 条目板直接用）
static func group_bars(ci: CanvasItem, c: Dictionary, font: Font, r: Rect2, vals: Array, maxs: Array, labels: Array, grow := 1.0, alpha := 1.0, lab_size := 13) -> void:
	var p := P(c)
	var n := vals.size()
	var rh := r.size.y / n
	var lab_w := 0.0
	for s in labels:
		lab_w = maxf(lab_w, txt_w(font, str(s), lab_size))
	var bx := r.position.x + lab_w + 14.0
	var num_w := 72.0
	var bw := r.end.x - num_w - 10.0 - bx
	var bh := minf(rh - 8.0, 14.0)
	for i in n:
		var y := r.position.y + rh * (i + 0.5)
		var v := int(vals[i])
		var m := maxi(1, int(maxs[i]))
		var per := int(ceil(m / 16.0))           # 满选分多时一块代表 2 级
		var blocks := int(ceil(m / float(per)))
		var lit := int(ceil(v * grow / float(per))) if v > 0 else 0
		var full := v >= m and v > 0
		txt(ci, font, Vector2(r.position.x, y), str(labels[i]), lab_size, Color(WHITE if v > 0 else GREY2, alpha))
		var gap := p * 1.0
		var w := (bw - gap * (blocks - 1)) / blocks
		var sk := minf(bh * 0.5, w * 0.45)       # 斜切量
		for b in blocks:
			var x0 := bx + b * (w + gap)
			var pts := PackedVector2Array([Vector2(x0 + sk, y - bh * 0.5), Vector2(x0 + w, y - bh * 0.5), Vector2(x0 + w - sk, y + bh * 0.5), Vector2(x0, y + bh * 0.5)])
			if b < lit:
				ci.draw_colored_polygon(pts, Color(RED_HI if b == lit - 1 else RED, alpha))
			else:
				var lp := pts.duplicate()
				lp.append(pts[0])
				ci.draw_colored_polygon(pts, Color(Color8(24, 24, 28), alpha))
				ci.draw_polyline(lp, Color(PANEL3, alpha), p)
		# 右：大号数值（满组换红底）
		var nr := Rect2(r.end.x - num_w, y - bh * 0.5 - 4.0, num_w, bh + 8.0)
		if full:
			ci.draw_rect(nr, Color(RED, alpha))
		TUI.ptext(ci, c, Vector2(nr.end.x - 26.0, nr.get_center().y), str(v), 2.5, Color(WHITE if v > 0 else GREY2, alpha), 1, 2)
		txt(ci, font, Vector2(nr.end.x - 22.0, nr.get_center().y + 2.0), "/%d" % m, lab_size - 2, Color(WHITE if full else GREY2, alpha))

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

## 赛季徽章母题（放在三角里）
const MOTIFS := {
	"jelly": ["....#######....", "..###########..", ".#############.", "###############", "###############", "#.#.#.#.#.#.#.#",
		"..#..#...#..#..", "..#..#...#..#..", ".#...#...#...#.", ".#..#.....#..#.", "#...#.....#...#", "....#.....#....", "...#.......#..."],
	"peak": [".......#.......", "......###......", ".....#####.....", "....###.###....", "...###...###...", "..###..#..###..", ".###..###..###.",
		"###..#####..###", "##..#######..##", "#..#########..#", "###############"],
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


## 赛季徽章：粗三角外框 + 内三角细框 + 母题（主题点缀色）；size = 外三角宽（本地单位）
static func emblem(ci: CanvasItem, c: Dictionary, center: Vector2, size: float, theme: Dictionary, bg := BG) -> void:
	var p := P(c)
	var W := int(round(size / p))
	if W % 2 == 0:
		W += 1
	var H := int(round(W * 0.87))
	var acc: Color = theme.accent
	var tl := center - Vector2(W * p * 0.5, H * p * 0.55)
	_tri_fill(ci, c, tl, W, H, acc)
	_tri_fill_inset(ci, c, tl, W, H, 3, bg)
	_tri_fill_inset(ci, c, tl, W, H, 5, Color(acc, 0.85))
	_tri_fill_inset(ci, c, tl, W, H, 6, bg)
	var rows: Array = MOTIFS.get(theme.get("motif", "jelly"), MOTIFS.jelly)
	var unit := maxf(1.0, floor(W / 40.0))
	var ms := bitmap_size(c, rows, unit)
	bitmap(ci, c, rows, center + Vector2(-ms.x * 0.5, H * p * 0.16 - ms.y * 0.5), unit, acc)


static func _tri_fill(ci: CanvasItem, c: Dictionary, tl: Vector2, W: int, H: int, col: Color) -> void:
	var p := P(c)
	var o := snap(c, tl)
	for r in H:
		var rw := int(round((r + 1.0) / H * W))
		if rw % 2 != W % 2:
			rw += 1
		rw = mini(rw, W)
		ci.draw_rect(Rect2(o.x + (W - rw) * 0.5 * p, o.y + r * p, rw * p, p), col)


## 往里缩 k 格的同形三角（底边上移 k 格，两斜边各内收约 2k 格）
static func _tri_fill_inset(ci: CanvasItem, c: Dictionary, tl: Vector2, W: int, H: int, k: int, col: Color) -> void:
	var p := P(c)
	var w2 := W - 4 * k
	var h2 := H - 3 * k
	if w2 <= 2 or h2 <= 2:
		return
	_tri_fill(ci, c, tl + Vector2(2 * k * p, 2 * k * p), w2, h2, col)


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

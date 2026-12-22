extends RefCounted
## 指挥台左翼的坍缩值区（docs/397 §11，样张：ui/hud_slot = 1 才用，缺省 0）：顶掉水月的马灯、「灯火」那一行和状态行里的灯火档。
## 照 docs/397 §7.3 C8 定稿：黑八边徽章（白描烟环 8 段 = 坍缩等级 0–8，中间写等级）+「坍缩」一行 8 格（到了的格坍缩紫，正在涨的那格按进度填）+ 右边坍缩值；
## 状态行开头是坍缩范式图标：紫底白线，照原作五枚的主形用线重画（PRTS「集成战略 4 坍缩范式 2 / 3 / 4 / 6 / 9」），右侧两颗点 = 普通一亮一暗、加深两亮（原作图鉴同样写法）。
## 只画不改规则：坍缩值、等级、范式都读 mech_collapse。挂法：主题清单 ui.hud_slot → hud_v3.slot()；画的时候由 hud_v3 把自己传进来，不存引用（免得互相引用收不掉）。

const UI = preload("res://scripts/ui.gd")

const PURPLE := Color(0.435, 0.27, 0.765)      # #6f45c3，原作坍缩范式紫（docs/397 §7.1 COLLAPSE）
const PURPLE_HI := Color(0.66, 0.53, 0.94)     # 同色提亮：正在涨的那格、升级时闪一下
const NAME_T := 4.0                            # 新得到 / 加深的范式：图标旁写名字这么久

## 图标线段（单位框 0..1）：[亮线, 淡线]，两点一段。照原作的主形，小到 15 像素还认得出，细碎的放射线 / 漩涡只留一点意思
const ICONS := {
	"chaos_2": [[0.18, 0.40, 0.18, 0.64, 0.34, 0.24, 0.34, 0.80, 0.50, 0.10, 0.50, 0.90, 0.66, 0.20, 0.66, 0.74, 0.82, 0.36, 0.82, 0.60],   # 实质性坍缩：一排高低竖线
		[0.02, 0.56, 0.18, 0.46, 0.82, 0.50, 0.98, 0.42, 0.26, 0.88, 0.34, 0.94, 0.66, 0.08, 0.74, 0.12]],
	"chaos_3": [[0.04, 0.50, 0.96, 0.50, 0.30, 0.42, 0.40, 0.58, 0.40, 0.42, 0.30, 0.58, 0.45, 0.42, 0.55, 0.58, 0.55, 0.42, 0.45, 0.58, 0.60, 0.42, 0.70, 0.58, 0.70, 0.42, 0.60, 0.58],   # 非线性移动：缝住的眼睛
		[0.14, 0.50, 0.32, 0.30, 0.32, 0.30, 0.50, 0.24, 0.50, 0.24, 0.68, 0.30, 0.68, 0.30, 0.86, 0.50, 0.14, 0.50, 0.32, 0.70, 0.32, 0.70, 0.50, 0.76, 0.50, 0.76, 0.68, 0.70, 0.68, 0.70, 0.86, 0.50,
			0.50, 0.02, 0.50, 0.14, 0.20, 0.10, 0.27, 0.20, 0.80, 0.10, 0.73, 0.20, 0.50, 0.86, 0.50, 0.98, 0.20, 0.90, 0.27, 0.80, 0.80, 0.90, 0.73, 0.80]],
	"chaos_4": [[0.20, 0.24, 0.40, 0.44, 0.40, 0.24, 0.20, 0.44, 0.60, 0.24, 0.80, 0.44, 0.80, 0.24, 0.60, 0.44,   # 情绪实体：两只叉眼、一道锯齿笑
			0.20, 0.60, 0.29, 0.76, 0.29, 0.76, 0.37, 0.68, 0.37, 0.68, 0.45, 0.82, 0.45, 0.82, 0.53, 0.72, 0.53, 0.72, 0.62, 0.82, 0.62, 0.82, 0.70, 0.68, 0.70, 0.68, 0.80, 0.60],
		[0.02, 0.62, 0.02, 0.38, 0.02, 0.38, 0.14, 0.16, 0.98, 0.38, 0.98, 0.62, 0.98, 0.62, 0.86, 0.84, 0.36, 0.05, 0.60, 0.03, 0.40, 0.97, 0.64, 0.95]],
	"chaos_6": [[0.34, 0.68, 0.34, 0.34, 0.22, 0.46, 0.34, 0.33, 0.34, 0.33, 0.46, 0.46, 0.68, 0.32, 0.68, 0.66, 0.56, 0.54, 0.68, 0.67, 0.68, 0.67, 0.80, 0.54],   # 气压异常：两层锯齿之间一上一下两个箭头
		[0.04, 0.20, 0.20, 0.08, 0.20, 0.08, 0.36, 0.20, 0.36, 0.20, 0.52, 0.08, 0.52, 0.08, 0.68, 0.20, 0.68, 0.20, 0.84, 0.08, 0.84, 0.08, 0.96, 0.18,
			0.04, 0.82, 0.20, 0.94, 0.20, 0.94, 0.36, 0.82, 0.36, 0.82, 0.52, 0.94, 0.52, 0.94, 0.68, 0.82, 0.68, 0.82, 0.84, 0.94, 0.84, 0.94, 0.96, 0.84]],
	"chaos_9": [[0.36, 0.40, 0.38, 0.30, 0.38, 0.30, 0.50, 0.25, 0.50, 0.25, 0.62, 0.31, 0.62, 0.31, 0.62, 0.42, 0.62, 0.42, 0.50, 0.52, 0.50, 0.52, 0.50, 0.62, 0.50, 0.70, 0.50, 0.77],   # 目空一些：炸开的脑袋里一个问号
		[0.50, 0.00, 0.60, 0.15, 0.60, 0.15, 0.80, 0.08, 0.80, 0.08, 0.82, 0.30, 0.82, 0.30, 1.00, 0.42, 1.00, 0.42, 0.88, 0.58, 0.88, 0.58, 0.94, 0.80, 0.94, 0.80, 0.72, 0.82, 0.72, 0.82, 0.58, 1.00,
			0.58, 1.00, 0.44, 0.86, 0.44, 0.86, 0.22, 0.94, 0.22, 0.94, 0.20, 0.72, 0.20, 0.72, 0.00, 0.62, 0.00, 0.62, 0.13, 0.44, 0.13, 0.44, 0.06, 0.22, 0.06, 0.22, 0.28, 0.18, 0.28, 0.18, 0.50, 0.00]],
}

var g
var cm                       # mech_collapse
var _lv := -1                # 上一帧的等级
var _was := {}               # 上一帧的范式 id → 档
var _lv_t := -99.0           # 等级升降的时刻（徽章闪一下）
var _new_t := {}             # 范式 id → 得到 / 加深的时刻
var _new_id := ""            # 最近得到 / 加深的那条（写名字）
var _pts := {}               # "id/淡/边长" → 摆好的线段（原点在图标左上角），免得每帧重算


func _init(game) -> void:
	g = game
	cm = g.mech("collapse")


## 每帧先走一次：等级或范式变了返回 true（指挥台跟着提亮）
func tick() -> bool:
	if cm == null:
		return false
	var hit := false
	if int(cm.level) != _lv:
		if _lv >= 0:
			_lv_t = g.t
			hit = true
		_lv = int(cm.level)
	if cm.slots != _was:
		for id in cm.slots:
			if int(cm.slots[id]) > int(_was.get(id, 0)):
				_new_t[id] = g.t
				_new_id = str(id)
		_was = cm.slots.duplicate()
		hit = true
	return hit


## 坍缩一行（占灯火那一行的位置）：「坍缩」· 8 格 · 坍缩值。lrow = 这一行的中线
func draw_row(c, x0: float, gx: float, lrow: float, lab: int, lks: float, s: float) -> void:
	var v2 = c.h.v2
	var lt: float = lrow + lks * 0.36
	v2.txt(Vector2(x0, lt), "坍缩", lab, c.GREY)
	var nw: float = v2.big(Vector2(gx, lt), "%d" % int(floor(float(cm.value))), maxf(10.0 * s, lks), c.WHITE, 2)
	var bx0: float = x0 + v2.twidth("坍缩", lab) + 6.0
	var bx1: float = gx - maxf(nw, 14.0 * s) - 6.0   # 一位数和两位数时格子一样长，不跟着数字伸缩
	var th: Array = cm._thresholds()
	var n: int = th.size()
	var gp := 2.0
	var cw: float = floorf(maxf(4.0, (bx1 - bx0 - gp * (n - 1)) / n) * 4.0) / 4.0
	var bh: float = maxf(4.0, 4.0 * s)
	var y: float = lrow - bh / 2.0
	var hud: CanvasItem = g.hud
	hud.draw_rect(Rect2(bx0 - 1.0, y - 1.0, cw * n + gp * (n - 1) + 2.0, bh + 2.0), Color(0, 0, 0, 0.55))
	var lo := 0.0
	for i in n:
		var hi: float = float(th[i])
		var f: float = clampf((float(cm.value) - lo) / maxf(0.01, hi - lo), 0.0, 1.0)
		var x: float = bx0 + i * (cw + gp)
		hud.draw_rect(Rect2(x, y, cw, bh), Color(1, 1, 1, 0.16))
		if f >= 1.0:
			hud.draw_rect(Rect2(x, y, cw, bh), PURPLE)
		elif f > 0.0:
			hud.draw_rect(Rect2(x, y, cw * f, bh), PURPLE_HI)
		lo = hi


## 等级徽章（占马灯的位置）：黑八边 + 白边，里面一圈白描烟环分 8 段，中间是坍缩等级。p = 底边中点
func draw_badge(c, p: Vector2, s: float) -> void:
	var hud: CanvasItem = g.hud
	var R: float = 17.0 * s
	var o: Vector2 = p - Vector2(0, R * 0.93)
	var oc := PackedVector2Array()
	for i in 9:
		oc.append(o + Vector2.from_angle(PI / 8.0 + PI / 4.0 * i) * R)
	hud.draw_colored_polygon(oc.slice(0, 8), Color(0, 0, 0, 0.9))
	hud.draw_polyline(oc, c.WHITE, 1.6, true)
	var lit := PackedVector2Array()
	var dim := PackedVector2Array()
	var lv: int = int(cm.level)
	for i in 8:
		var a0: float = -PI / 2.0 + PI / 4.0 * i + 0.09
		for j in 3:
			var a: float = a0 + 0.2 * j
			var on: bool = i < lv
			var q := [o + Vector2.from_angle(a) * R * 0.70, o + Vector2.from_angle(a + 0.2) * R * 0.70]
			(lit if on else dim).append_array(PackedVector2Array(q))
	if not dim.is_empty():
		hud.draw_multiline(dim, Color(1, 1, 1, 0.24), 1.0)
	if not lit.is_empty():
		hud.draw_multiline(lit, c.WHITE, 2.2)
	c.h.v2.big(o + Vector2(0, 4.6 * s), str(lv), 12.5 * s, c.WHITE, 1)
	var k: float = (g.t - _lv_t) / 0.6
	if k >= 0.0 and k < 1.0 and not Cfg.reduce_motion:   # 等级变了：八边框往外扩一圈淡掉
		var ex := PackedVector2Array()
		for i in 9:
			ex.append(o + Vector2.from_angle(PI / 8.0 + PI / 4.0 * i) * R * (1.0 + 0.45 * k))
		hud.draw_polyline(ex, Color(PURPLE_HI, 1.0 - k), 2.0, true)


## 图标边长：桌面 12 号（× 1.25），手机按字号下限跟着大一点
func _tag_q(c, s: float) -> float:
	return roundf(maxf(12.0 * s, 1.15 * float(UI._ks(g.hud, int(round(8.0 * s))))))


## 图标行的高（从底线往上量），给 hud_v3 算整台上沿
func tag_h(c, s: float) -> float:
	return _tag_q(c, s) - 2.4 * s + 1.0


## 范式图标一行（状态行开头）：p = 左端、底线。返回画完以后的 x（一条范式都没有时 = p.x）
## 刚得到 / 加深一条时，名字写在一排图标后面，这几秒别的图标压暗，看得出说的是哪一条；图标的位置不跟着名字挪
func draw_tags(c, p: Vector2, s: float) -> float:
	var hud: CanvasItem = g.hud
	var q: float = _tag_q(c, s)
	var x: float = p.x
	var y: float = roundf(p.y + 2.4 * s - q)
	var nage: float = g.t - float(_new_t.get(_new_id, -99.0))
	var named: bool = cm.slots.has(_new_id) and nage < NAME_T and not Cfg.phone_ui()
	var nk: float = clampf((NAME_T - nage) / 0.5, 0.0, 1.0) if named else 0.0   # 最后半秒淡掉
	for id in cm.slots:
		var deep: bool = int(cm.slots[id]) >= 2
		var age: float = g.t - float(_new_t.get(id, -99.0))
		var r := Rect2(x, y, q, q)
		var al: float = 1.0 - 0.55 * nk if id != _new_id else 1.0
		hud.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.55 * al))
		hud.draw_rect(r, Color(PURPLE, al))
		_icon(hud, str(id), r.position, q, al)
		if age < 0.3 and not Cfg.reduce_motion:
			hud.draw_rect(r.grow(1.0 + 3.0 * age / 0.3), Color(1, 1, 1, 1.0 - age / 0.3), false, 1.4)
		x += q + 2.4 * s
		for j in 2:   # 两颗点：下亮上暗 = 普通，都亮 = 加深
			var on: bool = j == 0 or deep
			hud.draw_rect(Rect2(x, y + q - 2.4 * s - j * 4.6 * s, 2.4 * s, 2.4 * s), Color(c.WHITE, al) if on else Color(1, 1, 1, 0.28 * al))
		x += 2.4 * s + 3.0 * s
	if named:
		var fs: int = int(round(8.0 * s))
		var nm: String = str((cm.P.get(_new_id, {}) as Dictionary).get("deep" if int(cm.slots[_new_id]) >= 2 else "name", _new_id))
		c.h.v2.txt(Vector2(x, p.y), nm, fs, Color(c.WHITE, nk))
		x += c.h.v2.twidth(nm, fs) + 5.0 * s
	return x


func _icon(hud: CanvasItem, id: String, at: Vector2, q: float, al: float) -> void:
	if not ICONS.has(id):   # 没画过图标的范式（不在本作抽取池里）：写名字头一个字
		UI.text(hud, g.font, at + Vector2(0, q * 0.8), str((cm.P.get(id, {}) as Dictionary).get("name", "?")).left(1), int(q * 0.72), Color(1, 1, 1, al), HORIZONTAL_ALIGNMENT_CENTER, q)
		return
	var tf := Transform2D(0.0, at)
	hud.draw_multiline(tf * _seg(id, 1, q), Color(1, 1, 1, 0.5 * al), 1.0)
	hud.draw_multiline(tf * _seg(id, 0, q), Color(1, 1, 1, al), maxf(1.0, q / 12.0))


func _seg(id: String, i: int, q: float) -> PackedVector2Array:
	var key: String = "%s/%d/%d" % [id, i, int(q)]
	if not _pts.has(key):
		var a: Array = ICONS[id][i]
		var o := PackedVector2Array()
		for j in range(0, a.size(), 2):
			o.append(Vector2(1.5, 1.5) + Vector2(a[j], a[j + 1]) * (q - 3.0))
		_pts[key] = o
	return _pts[key]

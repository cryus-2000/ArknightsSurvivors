extends RefCounted
## 特效统一（docs/451 §1，样张旋钮 fx/unify，缺省 0 = 关）。用户 12-23：「主要是各种特效的风格是否统一？」，不统一「会很杂乱」。
## 帧条本来就是一套（2822 张：硬边、每张约 6 色、1 像素 = 1 美术像素）；杂乱来自两处：代码直接画的平涂圆片、细圆环、放射线，
## 和「不管什么招都在地上画一整个圈」。这里只改形状和数量，颜色、大小、出现时间照原样：
##   arcs    细圆环 → 断开的几段像素弧，按地面比例压扁
##   pool    精英化脚下叠三层的平涂圆片 → 左右两段像素弧 + 往里稀疏的网点，中间空给影子
##   shield  星熊挡住的敌人身上那块半透明多边形 → 脚前一枚像素小盾
##   puff    红雾的平涂圆片、爆点的白芯 → 硬边雾团（art/fx/fx_puff.png，tools/fx_puff_gen.py 生成；白图，颜色由调用方给）
##   strip   一次性招式的整圈帧条 → 切掉对角两块，剩两段弧（不出新图）。常驻的范围圈保持完整：整圈只留给「这是范围」这一个意思
##   rag     艾雅法拉的爆炸：一堆平涂圆片 → 同一张图把圆边打散成火舌和烟缕，第一张闪光拉出不齐的尖（tools/pxp_rag.py 从原图算出来，颜色、大小、张数不变）。
##           这 27 张不进提交（现有干员的图只许持平，docs/368）：先看就本地生成一份，点头以后 --apply 顶替原图，这个函数就可以删。没有本地预览时照旧画原图
##           后期人多时队友特效会变淡（render/declutter 3），原图那时看着就是一堆半透明圆片
## 不抽随机数，形状按落点或名字取哈希，开关两边局面完全一样。几何、小图都存着，画的时候只平移

const G := 2.0   # 1 美术像素 = 2 世界像素
const PUFF := "res://art/fx/fx_puff.png"
const PUFF_TAB := "res://data/fx_puff.json"

## 会被拆开的一次性贴地整圈（键的开头 → 中间留多大一块不切，占半宽的比例；0 = 同心圈，一直切到中心）。
## 不在表里的整圈都有别的意思：常驻范围、刀路的影子、水冠、焦痕、艾丽妮「判决」推进的光环、铃兰「儿时的舞乐」的光域边
const BREAK := {
	"an_echo": 0.5, "an_bandop": 0.5, "an_liftop": 0.0, "an_splash": 0.5, "an_dense_in": 0.5,
	"ex_ring": 0.5, "gl_pop": 0.0, "gl_splash": 0.0, "gl_ram": 0.0, "gl_s3close": 0.5, "gl_s3open": 0.5,
	"hsg_slam": 0.6, "hsg_s3cast": 0.5, "hsg_pulse": 0.5, "hsg_shove": 0.6, "hsg_cover": 0.5,
	"ir_tide3_gd": 0.5, "ir_gust_gd": 0.0,
	"ka_guard": 0.5, "ka_s3cast": 0.5, "ka_echo": 0.5, "ka_rebuild": 0.5, "ka_smol": 0.5, "ka_melt": 0.5,
	"lp_bark": 0.5, "lp_s3_": 0.5, "lm_burst": 0.5, "lm_cleanse": 0.5, "lm_pulse": 0.5,
	"mz_burst": 0.5, "mz_moon": 0.5, "mz_ripple": 0.5,
	"sa_suit": 0.5, "sa_shat2": 0.5, "sa_s1": 0.0, "sa_s2": 0.5, "sa_lk_ring": 0.5,
	"sg_cmd": 0.5, "sg_quake": 0.0, "sg_s3cast": 0.5, "sg_slam": 0.55, "sg_s1cast": 0.5, "sg_rift": 0.6, "sg_link": 0.5,
	"pulse_": 0.5, "swell_e": 0.5, "swell2_gd": 0.5, "combo_swell_gd": 0.5,
	"su_dollpulse": 0.0, "su_s1rune": 0.5, "su_curl": 0.5, "su_flpulse": 0.5, "su_s3wave": 0.0, "su_echo": 0.0, "su_quake": 0.6,
	"sz_pray": 0.5, "sz_hb": 0.5, "sz_att": 0.5, "sz_splash": 0.5,
	"tx_order": 0.5, "ul_echo": 0.5, "ul_small": 0.5, "ul_pin": 0.0, "ul_quake": 0.5, "ul_s3_": 0.0,
	"wd_q_": 0.55, "wd_dawng_": 0.6, "wd_lk": 0.0,
}

const RAG := "res://data/pxp_ey_rg.json"   # 本地预览的条目

static var on := false   # 这一帧开着没有：world.draw_world 每帧写。画帧条时直接看它，不绕 g.world（那条路很热；测试里的假 g 也没有 world）
static var _rg = null
static var _arc := {}
static var _pool := {}
static var _puff_tx: Texture2D = null
static var _puff_rc: Array = []
static var _puff_r: Array = []


static func _h(i: int, k: int) -> float:
	return float(hash(i * 131 + k) & 1023) / 1023.0


static func _snap(p: Vector2) -> Vector2:
	return Vector2(roundf(p.x / G), roundf(p.y / G)) * G


## 立起的爆炸帧条换成边缘参差的那张（本地有预览才换）；meta = 转平面的条目表，第一次用到时把预览的条目补进去
static func rag(k: String, meta: Dictionary) -> String:
	if not on:
		return k
	if _rg == null:
		_rg = JSON.parse_string(FileAccess.get_file_as_string(RAG)) if FileAccess.file_exists(RAG) else {}
	var e = _rg.get(k.trim_prefix("ey_") + "_rg")
	if e == null:
		return k
	meta[k + "_rg"] = e
	return k + "_rg"


# ---------------------------------------------------------------- 断开的弧

## r 是世界像素；四段长短不一，中间厚两头薄，外侧压一圈深色。wv = world（写进它的无贴图批）
static func arcs(wv, p: Vector2, r: float, col: Color, sy: float, sd: int) -> void:
	var q: int = int(r / G)
	if q < 4 or col.a <= 0.01:
		return
	var key := Vector3i(q, sd & 3, int(sy * 100.0))
	var e = _arc.get(key)
	if e == null:
		if _arc.size() > 384:
			_arc.clear()
		e = _arc_build(q, sd & 3, sy)
		_arc[key] = e
	var c: Vector2 = _snap(p)
	wv.tb_solid(e[1], c, Color(col.r * 0.28, col.g * 0.28, col.b * 0.34, col.a * 0.75))
	wv.tb_solid(e[0], c, col)


static func _arc_build(q: int, v: int, sy: float) -> Array:
	var body := {}
	var edge := {}
	var a0: float = TAU * _h(v, 1)
	for i in 4:
		var span: float = TAU / 4.0 * (0.4 + 0.36 * _h(v, 10 + i))
		var st: float = a0 + TAU / 4.0 * (float(i) + 0.3 * _h(v, 20 + i))
		var m: int = maxi(5, int(span * q * 1.7))
		for j in m + 1:
			var u: float = float(j) / float(m)
			var d := Vector2(cos(st + span * u), sin(st + span * u) * sy)
			for t in 1 + int(roundf(1.4 * sin(u * PI))):
				body[Vector2i(roundi(d.x * (q - t)), roundi(d.y * (q - t)))] = true
			edge[Vector2i(roundi(d.x * (q + 1)), roundi(d.y * (q + 1)))] = true
	for k in body:
		edge.erase(k)
	return [_runs(body), _runs(edge)]


## 一堆格子 → 按行连成长条 → 三角形
static func _runs(cells: Dictionary) -> PackedVector2Array:
	var rows := {}
	for c in cells:
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	var out := PackedVector2Array()
	for y in rows:
		var xs: Array = rows[y]
		xs.sort()
		var i := 0
		while i < xs.size():
			var j := i
			while j + 1 < xs.size() and xs[j + 1] == xs[j] + 1:
				j += 1
			var a := Vector2(xs[i], y) * G
			var b := Vector2(xs[j] + 1, y + 1) * G
			out.append_array([a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)])
			i = j + 1
	return out


# ---------------------------------------------------------------- 脚下的光圈

## r 世界像素、纵向 0.45（和影子一致）；tier 1 = 精一，2 = 精二（两侧的弧长一倍）。
## a = 整体不透明度。不画整圈：脚下的记号不是范围
static func pool(cv, p: Vector2, r: float, tier: int, col: Color, a: float) -> void:
	var q: int = roundi(r / G)
	var key: int = q * 3 + tier
	var tx = _pool.get(key)
	if tx == null:
		tx = _pool_build(q, tier)
		_pool[key] = tx
	var sz: Vector2 = tx.get_size() * G
	cv.draw_texture_rect_region(tx, Rect2(_snap(p) - (tx.get_size() / 2.0).floor() * G, sz), Rect2(Vector2.ZERO, tx.get_size()), Color(col.r, col.g, col.b, a))


static func _pool_build(q: int, tier: int) -> Texture2D:
	var ry: float = maxf(3.0, q * 0.45)
	var w: int = q * 2 + 3
	var h: int = int(ceilf(ry)) * 2 + 3
	var im := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx: float = (x - (w - 1) * 0.5) / float(q)
			var dy: float = (y - (h - 1) * 0.5) / ry
			var d: float = sqrt(dx * dx + dy * dy)
			var al := 0.0
			if d > 1.0 - 0.8 / ry and d <= 1.0 + 0.5 / ry:
				al = 0.8 if absf(dx) / maxf(d, 0.01) > (0.62 if tier == 2 else 0.88) else 0.0   # 只留左右两侧，前后空着
			elif d < 1.0 - 0.8 / ry and d > 0.5:
				if (x + y) % 2 == 0 and (d > 0.76 or x % 4 == (0 if y % 4 < 2 else 2)):   # 外半圈隔一格一点，里面再减半
					al = 0.6
			if al > 0.0:
				im.set_pixel(x, y, Color(1, 1, 1, al))
	return ImageTexture.create_from_image(im)


# ---------------------------------------------------------------- 小盾

const SHIELD := ["#########", "#+++++++#", "#++ooo++#", "#++ooo++#", "#+++++++#", "#+++++++#", ".#+++++#.", "..#+++#..", "...###..."]
static var _shield_tx: Texture2D = null


## p = 小盾上沿中点（世界坐标）；金边、暗金底，1 格一像素
static func shield(cv, p: Vector2, a: float) -> void:
	if _shield_tx == null:
		var pal := {"#": Color(1.0, 0.9, 0.5), "+": Color(0.55, 0.38, 0.12), "o": Color(1.0, 0.72, 0.26)}
		var im := Image.create_empty(9, 9, false, Image.FORMAT_RGBA8)
		for y in 9:
			for x in 9:
				var ch: String = SHIELD[y][x]
				if ch != ".":
					im.set_pixel(x, y, pal[ch])
		_shield_tx = ImageTexture.create_from_image(im)
	cv.draw_texture_rect_region(_shield_tx, Rect2(_snap(p) - Vector2(4.0, 0.0) * G, Vector2(9.0, 9.0) * G), Rect2(0.0, 0.0, 9.0, 9.0), Color(1.0, 1.0, 1.0, a))


# ---------------------------------------------------------------- 雾团

## r 世界像素；取最近一档的小图原样贴，不缩放。超过最大一档时用三团拼
static func puff(cv, p: Vector2, r: float, col: Color, sd: int) -> void:
	if _puff_tx == null:
		_puff_load()
	var q: float = r / G
	var big: float = _puff_r[_puff_r.size() - 1]
	if q > big * 1.2:
		for i in 3:
			var a: float = TAU * (float(i) + 0.5 * _h(sd, i)) / 3.0
			puff(cv, p + Vector2(cos(a), sin(a) * 0.72) * (r - big * G * 0.86), minf(big * G, r * 0.7), col, sd + i * 5)
		return
	var b := 0
	while b + 1 < _puff_r.size() and absf(_puff_r[b + 1] - q) < absf(_puff_r[b] - q):
		b += 1
	var rc: Rect2 = _puff_rc[b * 2 + (sd & 1)]
	cv.draw_texture_rect_region(_puff_tx, Rect2(_snap(p) - (rc.size / 2.0).floor() * G, rc.size * G), rc, col)


static func _puff_load() -> void:
	_puff_tx = load(PUFF)
	var tab: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PUFF_TAB))
	for r in tab.radii:
		_puff_r.append(float(r))
		for v in int(tab.vars):
			var c: Array = tab.cells["%d_%d" % [int(r), v]]
			_puff_rc.append(Rect2(float(c[0]), float(c[1]), float(c[2]), float(c[3])))


# ---------------------------------------------------------------- 整圈帧条拆成两段弧

## 这张帧条怎么拆：留下来的几块（帧内像素矩形），记在它自己的元数据里（_cut；空数组 = 不拆）。只拆一次性的贴地件，立起来的水冠、火舌、刀光不动
static func cut(k: String, m: Dictionary) -> Array:
	var c = m.get("_cut")
	if c == null:
		c = []
		if not m.get("loop", false) and (k.contains("_gd") or k.begins_with("wd_q_") or k.begins_with("wd_dawng_")):
			for s in BREAK:
				if k.begins_with(s):
					c = _cut(k, m, float(BREAK[s]))
					break
		m["_cut"] = c
	return c


## 切掉一对对角块（哪一对、切多宽按名字取哈希，不会全缺同一边），中间 inner 那么大一块照留（地裂、坑）
static func _cut(k: String, m: Dictionary, inner: float) -> Array:
	var w: float = float(m.w)
	var h: float = float(m.h)
	var cx: float = float(m.get("ox", w / 2))
	var cy: float = float(m.get("oy", h / 2))
	var ax: float = minf(cx, w - cx)
	var ay: float = minf(cy, h - cy)
	var s: int = hash(k)
	var x1: float = roundf(ax * (0.05 + 0.2 * _h(s, 1)))    # 上半缺口从中线往外多远开始
	var x2: float = roundf(ax * (0.02 + 0.2 * _h(s, 3)))
	var y1: float = roundf(cy - ay * (0.05 + 0.25 * _h(s, 2)))   # 上半缺口到哪一行为止
	var y2: float = roundf(cy + ay * (0.05 + 0.25 * _h(s, 4)))
	var ix: float = roundf(ax * inner)
	var iy: float = roundf(ay * inner)
	var rs: Array = [Rect2(0.0, y1, w, y2 - y1)]
	if s & 1:   # 缺右上、左下
		rs.append(Rect2(0.0, 0.0, cx + x1, y1))
		rs.append(Rect2(cx - x2, y2, w - cx + x2, h - y2))
		rs.append(Rect2(cx + x1, cy - iy, ix - x1, y1 - cy + iy))
		rs.append(Rect2(cx - ix, y2, ix - x2, cy + iy - y2))
	else:       # 缺左上、右下
		rs.append(Rect2(cx - x1, 0.0, w - cx + x1, y1))
		rs.append(Rect2(0.0, y2, cx + x2, h - y2))
		rs.append(Rect2(cx - ix, cy - iy, ix - x1, y1 - cy + iy))
		rs.append(Rect2(cx + x2, y2, ix - x2, cy + iy - y2))
	return rs.filter(func(r): return r.size.x > 0.0 and r.size.y > 0.0)


## 帧内一点是不是被切掉了（发光点同一口径）
static func gone(rs: Array, x: float, y: float) -> bool:
	var p := Vector2(x + 0.5, y + 0.5)
	for r in rs:
		if r.has_point(p):
			return false
	return true


## 分块贴。o = 帧左上角（画布坐标），px = 一格多大
static func strip(ci, tx: Texture2D, src: Rect2, o: Vector2, px: float, rs: Array, mod: Color) -> void:
	for r in rs:
		ci.draw_texture_rect_region(tx, Rect2(o + r.position * px, r.size * px), Rect2(src.position + r.position, r.size), mod)

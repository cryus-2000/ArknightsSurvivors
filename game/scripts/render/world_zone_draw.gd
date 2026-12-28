## 世界层缩圈 / 溟痕带绘制（world.draw_zone 一族）。docs/286 §4 第三批从 render/world.gd 原样拆出，行为不变。
## 全部是 static func，第一个参数 wv = world（render/world.gd 实例）；缓存表 _zone_tabs / _zone_btabs 仍在 world 上，经 wv. 读写。
extends RefCounted

const W = preload("res://scripts/render/world.gd")
const Bal = preload("res://scripts/core/balance.gd")
const A = preload("res://scripts/art.gd")
const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错


## part：0 = 圈外压暗 + 圈边（风雪：薄纱）、1 = 近层雪线、2 = 斜飞雪，分别画在 world 的三个慢变图层里；−1 = 一次画完
static func draw_zone(wv: W, part := -1) -> void:
	var g: Game = wv.g
	if g.zone_state == 0:
		return
	var vs := g.view_size()
	var far := vs.length() + 200.0
	var seg := 96
	var outer := g.zone_r + far + g.ppos.distance_to(g.zone_c)
	var pulse := 0.5 + 0.5 * sin(g.t * 2.5)
	if storm_on(g):
		_storm_top(wv, part)
		return
	if part > 0:
		return
	_zone_dark_fast(wv, seg, far, outer)
	wv._pk("zo_dark")
	draw_zone_band(wv, pulse)
	wv._pk("zo_band")
	_zone_next_ring(wv)


static func _zone_cells(wv: W, c: Vector2, r: float, cw: float, nb2: int, rj: Vector2i) -> Array:
	var g: Game = wv.g
	var a0: int = floori((rj.x - 1) / 4.0) * 4
	var a1: int = ceili((rj.y + 2) / 4.0) * 4
	var key: Array = [c, r, nb2, a0, a1]
	if key == wv._zc_key:
		return wv._zc_val
	var ins := {}
	for jr in range(a0, a1):
		var d3 := Vector2.from_angle(TAU * float(posmod(jr, nb2)) / nb2)
		var rr := r - 4.0
		while rr <= r + 36.0:
			var q := Vector2i(floori((c.x + d3.x * rr) / cw), floori((c.y + d3.y * rr) / cw))
			if not ins.has(q):
				var dd: float = ((Vector2(q) + Vector2(0.5, 0.5)) * cw).distance_to(c)
				if dd >= r - 4.0 and dd <= r + 36.0:
					ins[q] = true
			rr += cw * 0.5
	wv._zc_key = key
	wv._zc_val = g.map.mire_cells(ins) if not ins.is_empty() else []
	return wv._zc_val


## 下一圈预告（虚线）
static func _zone_next_ring(wv: W) -> void:
	var g: Game = wv.g
	if g.zone_state == 1:
		var n2 := 72
		for i in n2:
			if i % 2 == 0:
				continue
			var a0 := TAU * i / n2
			var a1 := TAU * (i + 1) / n2
			g.wcv.draw_line(g.zone_next_c + Vector2.from_angle(a0) * g.zone_next_r, g.zone_next_c + Vector2.from_angle(a1) * g.zone_next_r, Color(2.2, 2.2, 2.4, 0.6), 2.0)


static func draw_zone_band(wv: W, pulse: float) -> void:
	var g: Game = wv.g
	var r: float = g.zone_r
	var c: Vector2 = g.zone_c
	var vc: Vector2 = g.cam.position
	var view: float = g.view_size().length() * 0.6 + 80.0
	var n: int = clampi(int(TAU * r / W.ZB_SEG), 64, 420)
	var t: float = g.t
	var crest := PackedVector2Array()
	var crests: Array = []           # 内沿线段先收集，等溟痕贴图铺完再画在最上面
	var prev_in := Vector2.ZERO
	var prev_mid := Vector2.ZERO
	var prev_out := Vector2.ZERO
	var prev_vis := false
	# 溟痕配色（2026-09-27 用户要求：圈边要是溟痕本身的样子——深色黏液 + 青黑纹理，和地上的溟痕一致；不再用粉紫潮线）
	# 10-24 用户「直接改溟痕颜色」（docs/139 §6.4 方案 A）：带色、贴图块与地上溟痕同乘 render/mire_tint，靛紫 → 深海青蓝
	var mtn: Color = g.map.mire_tint()
	var c_in := Color(0.06, 0.03, 0.1, 0.92) * mtn
	var c_mid := Color(0.05, 0.03, 0.08, 0.8) * mtn
	var c_out := Color(0.05, 0.02, 0.08, 0.0) * mtn
	# 性能（测试与验收 9/30：黑潮每帧 2.3 毫秒）：只遍历镜头附近那段圆弧的序号（原来整圈 420 段、贴图 900 块逐个算三角函数再判可见）
	var rng_i: Vector2i = _arc_range(wv, n, c, r, vc, view)
	var run_mid := PackedVector2Array()
	var run_out := PackedVector2Array()
	if rng_i.y < rng_i.x:
		return
	var tab: Array = _zone_tab(wv, n)
	var za: PackedFloat64Array = tab[0]
	var zd: PackedVector2Array = tab[1]
	for i in range(rng_i.x, rng_i.y + 1):
		var im: int = posmod(i, n)
		var a: float = za[im]
		var d: Vector2 = zd[im]
		# 内沿潮头：两层正弦叠加并随时间流动；外沿更慢、更宽
		var rin: float = r - 6.0 + 5.0 * sin(a * 23.0 + t * 1.3) + 1.5 * sin(a * 57.0 - t * 2.1)
		var rmid: float = r + 12.0 + 4.0 * sin(a * 31.0 - t * 0.9)
		var rout: float = r + 44.0 + 10.0 * sin(a * 13.0 + t * 0.6) + 5.0 * sin(a * 41.0 - t * 1.4)
		var pin: Vector2 = c + d * rin
		var pmid: Vector2 = c + d * rmid
		var pout: Vector2 = c + d * rout
		var vis: bool = pin.distance_to(vc) < view
		if i > rng_i.x and (vis or prev_vis):
			# 连续可见的一段收集成三条边线，整段画成两个多边形（原来每小段两次 draw_polygon，一屏约 400 次）
			if crest.is_empty():
				crest.append(prev_in)
				run_mid.append(prev_mid)
				run_out.append(prev_out)
			crest.append(pin)
			run_mid.append(pmid)
			run_out.append(pout)
		elif crest.size() > 1:
			_zone_strips(wv, crest, run_mid, run_out, c_in, c_mid, c_out)
			crests.append(crest)
			crest = PackedVector2Array()
			run_mid = PackedVector2Array()
			run_out = PackedVector2Array()
		prev_in = pin
		prev_mid = pmid
		prev_out = pout
		prev_vis = vis
	if crest.size() > 1:
		_zone_strips(wv, crest, run_mid, run_out, c_in, c_mid, c_out)
		crests.append(crest)
	# 溟痕贴图沿圈边密铺：每 26 像素弧长一块（贴图约 60 像素宽，互相叠一半以上，连成一整条），两帧脉动和地上的溟痕一致；
	# 大小、左右翻转、前后位置按序号取固定的伪随机，看不出重复；只画视野内的块（后期同屏元素多，一屏约五六十块）
	# 溟痕 v2（world_spec_1024）：圈边改用同一套 1:1 平铺 + 围边——环带 [r − 4, r + 36]（世界单位）按溟痕格栅格化，只取镜头附近那段弧
	var mt: Texture2D = null if g.map.mire_v2 else g.tex.get("terrain_mire")
	if g.map.mire_v2:
		var cw: float = g.map.MIRE_CELL * Game.PX
		if not (g.opt_old & Game.OPT_CUETICK):   # 近似画法：圈在动时圈边溟痕最多落后浪线不到 4 像素
			# 圈在挪 / 在缩时每帧差零点几像素，原来每帧重算一遍格子、围边和三角形。现在离上次算的圈不到 4 像素（两个美术像素，格子边长 32）
			# 就沿用上次的圈；圈停住后用准确值再算一次，所以静止时和逐帧重算逐像素相同（docs/449）
			var mv: bool = c != wv._zq_now[0] or r != wv._zq_now[1]
			wv._zq_now = [c, r]
			if mv and c.distance_to(wv._zq_at[0]) + absf(r - float(wv._zq_at[1])) < 4.0:
				c = wv._zq_at[0]
				r = wv._zq_at[1]
			else:
				wv._zq_at = [c, r]
		var nb2: int = clampi(int(TAU * r / (cw * 0.5)), 24, 4000)
		var rj: Vector2i = _arc_range(wv, nb2, c, r, vc, view)
		if rj.y >= rj.x:
			var zc: Array = _zone_cells(wv, c, r, cw, nb2, rj)
			if not zc.is_empty():
				g.map.draw_mire_cells(zc, int(t * 2.0) % 2, Color(1, 1, 1, 0.95))
	if mt != null:
		var fw: int = mt.get_width() / 2
		var nb: int = clampi(int(TAU * r / 26.0), 24, 900)
		var rng_j: Vector2i = _arc_range(wv, nb, c, r, vc, view)
		for jr in range(rng_j.x - 1, rng_j.y + 2):
			if rng_j.y < rng_j.x:
				break
			var j: int = posmod(jr, nb)
			var d2: Vector2
			var bp: Vector2
			var bs: float
			var fl: bool
			# 每块的方向 / 径向偏移 / 大小 / 翻转只跟序号走：按块数缓存（同一算式，逐位相同），每帧只算位置
			var bt: Array = _zone_btab(wv, nb)
			d2 = bt[0][j]
			bp = c + d2 * (r + 12.0 + bt[1][j])
			if bp.distance_to(vc) > view:
				continue
			bs = bt[2][j]
			fl = bt[3][j] != 0
			var sz := Vector2(bs, bs)
			var fr: int = (int(t * 2.0) + j) % 2
			if fl:
				g.wcv.draw_set_transform(bp, 0.0, Vector2(-1, 1))
				g.wcv.draw_texture_rect_region(mt, Rect2(-sz / 2.0, sz), Rect2(fw * fr, 0, fw, mt.get_height()), Color(1, 1, 1, 0.95) * mtn)
				g.wcv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				g.wcv.draw_texture_rect_region(mt, Rect2(bp - sz / 2.0, sz), Rect2(fw * fr, 0, fw, mt.get_height()), Color(1, 1, 1, 0.95) * mtn)
	for cr in crests:
		_zone_crest(wv, cr, pulse)


static func _zone_dark_fast(wv: W, seg: int, far: float, outer: float) -> void:
	var g: Game = wv.g
	var dirs = wv._zdark_dirs.get(seg)
	if dirs == null:
		dirs = PackedVector2Array()
		for i in seg + 1:
			dirs.append(Vector2.from_angle(TAU * i / seg))
		wv._zdark_dirs[seg] = dirs
	var zc: Vector2 = g.zone_c
	var zr: float = g.zone_r
	var pp: Vector2 = g.ppos
	var P: PackedVector2Array = Transform2D(Vector2(zr, 0.0), Vector2(0.0, zr), zc) * dirs
	var Q: PackedVector2Array = Transform2D(Vector2(outer, 0.0), Vector2(0.0, outer), zc) * dirs
	var inside: bool = pp.distance_to(zc) < zr
	var lim: float = far + 400.0
	var out := PackedVector2Array()
	out.resize(seg * 6)
	var k := 0
	var far0: bool = P[0].distance_to(pp) > lim
	for i in seg:
		var far1: bool = P[i + 1].distance_to(pp) > lim
		if inside and far0 and far1:
			far0 = far1
			continue
		far0 = far1
		var p0: Vector2 = P[i]
		var q1: Vector2 = Q[i + 1]
		out[k] = p0
		out[k + 1] = P[i + 1]
		out[k + 2] = q1
		out[k + 3] = p0
		out[k + 4] = q1
		out[k + 5] = Q[i]
		k += 6
	if k == 0:
		return
	out.resize(k)
	wv.tb_flush()
	var cs := PackedColorArray()
	cs.resize(k)
	# docs/139 §6 试验旋钮 render/zone_dark_r / _g / _b：黑潮圈外压暗色（缺省原值紫 0.16, 0.03, 0.22）
	cs.fill(Color(Bal.v("render/zone_dark_r", 0.03), Bal.v("render/zone_dark_g", 0.08), Bal.v("render/zone_dark_b", 0.12), 0.55))
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), PackedInt32Array(), out, cs)


static func _zone_tab(wv: W, n: int) -> Array:
	var t = wv._zone_tabs.get(n)
	if t == null:
		var aa := PackedFloat64Array()
		var dd := PackedVector2Array()
		for i in n:
			var a: float = TAU * i / n
			aa.append(a)
			dd.append(Vector2.from_angle(a))
		t = [aa, dd]
		if wv._zone_tabs.size() > 64:
			wv._zone_tabs.clear()
		wv._zone_tabs[n] = t
	return t


static func _zone_btab(wv: W, nb: int) -> Array:
	var t = wv._zone_btabs.get(nb)
	if t == null:
		var dd := PackedVector2Array()
		var ro := PackedFloat64Array()
		var bs := PackedFloat64Array()
		var fl := PackedByteArray()
		for j in nb:
			var a2: float = TAU * (j + 0.5 * sin(j * 12.9898)) / nb
			dd.append(Vector2.from_angle(a2))
			ro.append(7.0 * sin(j * 4.1))
			bs.append(56.0 * (0.85 + 0.25 * (0.5 + 0.5 * sin(j * 7.3))))
			fl.append(1 if int(j * 2654435761) % 2 == 0 else 0)
		t = [dd, ro, bs, fl]
		if wv._zone_btabs.size() > 64:
			wv._zone_btabs.clear()
		wv._zone_btabs[nb] = t
	return t


static func _zone_strips(wv: W, pin: PackedVector2Array, pmid: PackedVector2Array, pout: PackedVector2Array, c_in: Color, c_mid: Color, c_out: Color) -> void:
	var g: Game = wv.g
	var m: int = pin.size()
	var t = wv._band_idx.get(m)
	if t == null:
		var ix := PackedInt32Array()
		ix.resize((m - 1) * 12)
		var k := 0
		for band in 2:   # 先整条内带（内沿→中线），再整条外带（中线→外沿），同原来两个多边形的先后
			var a0: int = band * m
			var b0: int = a0 + m
			for q in m - 1:
				ix[k] = a0 + q
				ix[k + 1] = a0 + q + 1
				ix[k + 2] = b0 + q + 1
				ix[k + 3] = a0 + q
				ix[k + 4] = b0 + q + 1
				ix[k + 5] = b0 + q
				k += 6
		var cs := PackedColorArray()
		cs.resize(m * 3)
		for q in m:
			cs[q] = c_in
			cs[m + q] = c_mid
			cs[2 * m + q] = c_out
		t = [ix, cs]
		if wv._band_idx.size() > 64:
			wv._band_idx.clear()
		wv._band_idx[m] = t
	var pts := PackedVector2Array(pin)
	pts.append_array(pmid)
	pts.append_array(pout)
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), t[0], pts, t[1])


## 圆周分成 n 段时，镜头 vc（半径 view）附近那段弧的序号范围 [x, y]（y 可以超过 n，调用方取模）；整圈都要画时返回 [0, n]，
## 看不到任何一段时返回 y < x
static func _arc_range(wv: W, n: int, c: Vector2, r: float, vc: Vector2, view: float) -> Vector2i:
	var dc: float = vc.distance_to(c)
	if absf(dc - r) > view + 60.0:
		return Vector2i(0, -1)
	if r < 1.0 or dc < 1.0 or view + 60.0 >= r:
		return Vector2i(0, n)
	var half: float = minf(PI, asin(clampf((view + 60.0) / r, 0.0, 1.0)) * 1.3)
	var a0: float = fposmod((vc - c).angle(), TAU)
	var i0: int = floori((a0 - half) / TAU * n) - 1
	var i1: int = ceili((a0 + half) / TAU * n) + 1
	if i1 - i0 >= n:
		return Vector2i(0, n)
	return Vector2i(i0, i1)


## 溟痕内沿：暗色描边垫底 + 溟痕裂纹的青色细线（安全区边界一眼看清，颜色取自溟痕贴图的青色裂纹）
static func _zone_crest(wv: W, pts: PackedVector2Array, pulse: float) -> void:
	var g: Game = wv.g
	g.wcv.draw_polyline(pts, Color(0.02, 0.0, 0.04, 0.75), 5.0)
	g.wcv.draw_polyline(pts, Color(0.35, 0.95, 0.95, 0.55 + 0.25 * pulse), 2.0)


# ------------------------------------------------------------------ 萨米风雪边界（美术试做，docs/396 §6–7；正式规则归 T-C3，docs/391 §7.3）
## 主题 map json 的 zone_look = {"kind": "storm", "wall": 风墙内沿色, "far": 远处白茫茫色, "shade": 墙脚冷影色, "streak": [亮雪线, 暗雪线], "crest": 内沿亮线}。
## 颜色都按「屏幕上」给：除以当前环境光，环境光关键帧变化时风墙在屏幕上不变（比雪地更亮、更白）。
## 分层：地面层（单位 / 弹幕之下）= 墙脚冷影 + 风墙（内沿硬边）+ 往外渐白的能见度衰减；
##       顶层（draw_zone）= 薄纱压住圈外的单位和弹幕（读得清）+ 横飘雪线（两种亮度、两种速度）+ 内沿亮线。

static func storm_on(g) -> bool:
	return str(g.map.theme.get("zone_look", {}).get("kind", "")) == "storm"


static func _scr(g, arr: Array, a: float) -> Color:
	var amb: float = maxf(0.05, g.map.ambient.r)
	return Color(float(arr[0]) / amb, float(arr[1]) / amb, float(arr[2]) / amb, a)


static func _outer(g) -> float:
	return g.zone_r + g.view_size().length() + 200.0 + g.ppos.distance_to(g.zone_c)


## 地面层（world.gd 在地面 / 降噪纱之后调）：墙脚冷影 → 渐白底（软边能见度衰减）→ 远山剪影（最慢）→ 远层雪雾（慢滚）
## 贴图层（docs/396 §9）：zone_look.tex = {"far": 远雾, "near": 近雪线, "sil": 远山剪影}，pixgen 出图像素化；按风向滚动，远慢近快（视差 f）
static func _stex(name: String) -> Texture2D:
	return A.tex(name) if name != "" else null   # art.gd 自带缓存


static func draw_storm_ground(wv: W) -> void:
	var g: Game = wv.g
	if g.zone_state == 0:
		return
	var zl: Dictionary = g.map.theme.zone_look
	var wall: Array = zl.get("wall", [0.8, 0.83, 0.88])
	var far: Array = zl.get("far", [0.9, 0.92, 0.95])
	var shade: Array = zl.get("shade", [0.36, 0.4, 0.48])
	var outer: float = _outer(g)
	# 墙脚冷影：缺省关（shade_a 0）。11-20 协调人：圈内到风墙之间不能有暗环，雪地直接过渡到白茫茫
	var sha: float = float(zl.get("shade_a", 0.0))
	if sha > 0.0:
		_storm_ring(wv, g.wcv, [[-40.0, _scr(g, shade, 0.0)], [-6.0, _scr(g, shade, sha)], [6.0, _scr(g, shade, 0.0)]])
	# 渐白底：没有硬线，往外越来越白（能见度衰减）
	# 11-20：圈内 120 像素起就开始泛白（雪地直接过渡到白茫茫，不出现「灰地 + 白墙」的对比环）
	# 12-03：圈内泛白起点 / 强度可由主题调（萨米：Boss 战弹幕可读性优先，圈内只留 40 像素、0.1）
	var iw0: float = float(zl.get("inner_from", -120.0))
	var iwa: float = float(zl.get("inner_a", 0.22))
	_storm_ring(wv, g.wcv, [[iw0, _scr(g, wall, 0.0)], [minf(-10.0, iw0 + 80.0), _scr(g, wall, iwa)], [26.0, _scr(g, wall, 0.72)], [110.0, _scr(g, wall, 0.9)], [320.0, _scr(g, far, 0.97)], [outer - g.zone_r, _scr(g, far, 0.97)]])


## 带视差的三张贴图（world 的 LAY_SIL / LAY_FAR / LAY_NEAR）：[贴图, 视差, 贴图坐标速度]。贴图坐标随时间正向走 = 画面上向左（略向下）横扫
static func _storm_spec(zl: Dictionary, i: int) -> Array:
	var tx: Dictionary = zl.get("tex", {})
	match i:
		W.LAY_SIL:
			return [str(tx.get("sil", "")), 0.45, Vector2(1.0, -0.12) * 6.0]
		W.LAY_FAR:
			return [str(tx.get("far", "")), 0.75, Vector2(1.0, -0.12) * float(zl.get("far_speed", 70.0))]
	return [str(tx.get("near", "")), 1.3, Vector2(1.0, -0.14) * 150.0]


## 镜头走了 dc、过了 dt 秒，这张贴图在世界里该挪多少（_storm_tex 里 q = p + off 反过来）
static func storm_shift(g: Game, i: int, dc: Vector2, dt: float) -> Vector2:
	var sp: Array = _storm_spec(g.map.theme.get("zone_look", {}), i)
	return dc * (1.0 - float(sp[1])) - (sp[2] as Vector2) * dt


static func draw_storm_layer(wv: W, i: int) -> void:
	var g: Game = wv.g
	if g.zone_state == 0:
		return
	var zl: Dictionary = g.map.theme.zone_look
	var sp: Array = _storm_spec(zl, i)
	if i == W.LAY_SIL:   # 远山剪影：只在风雪深处若隐若现（圈外 120 像素起渐显，最多 0.5）
		_storm_tex(wv, _stex(sp[0]), sp[1], sp[2], 760.0, _scr(g, zl.get("sil_col", [0.92, 0.94, 0.97]), 1.0), [[120.0, 0.0], [420.0, 0.5]])
	elif i == W.LAY_FAR:   # 远层雪雾：圈边 20 像素起渐显，越往外越实
		_storm_tex(wv, _stex(sp[0]), sp[1], sp[2], 0.0, _scr(g, zl.get("fog_col", [1.0, 1.0, 1.02]), 1.0), [[-10.0, 0.0], [50.0, 0.7], [200.0, 0.95]])
	else:   # 近层雪线
		_storm_tex(wv, _stex(sp[0]), sp[1], sp[2], 0.0, _scr(g, zl.get("fog_col", [1.0, 1.0, 1.02]), 1.0), [[-20.0, 0.0], [60.0, float(zl.get("near_a", 0.3))], [240.0, float(zl.get("near_a", 0.3))]])


## 换场外的景时顶层怎么退（萨米结局四：雪地 → 沙地，themes/sami/mech/mech_sand.gd 只在进场那 4 秒里设）：
## 横坐标比它小 420 的地方已经退完，比它大的还没动。INF = 不退（平时；画法和没有这个数时逐像素一样）
static var wipe := INF

static func _wipe(pts: PackedVector2Array, cs: PackedColorArray) -> void:
	for i in pts.size():
		cs[i].a *= 1.0 - clampf((wipe - pts[i].x) / 420.0, 0.0, 1.0)


## 顶层（单位 / 弹幕之上）：薄纱（圈外单位读得清）+ 近层雪线贴图（快滚）+ 斜飞雪线粒子（圈边由疏到密）
static func _storm_top(wv: W, part: int) -> void:
	var g: Game = wv.g
	var zl: Dictionary = g.map.theme.zone_look
	var c: Vector2 = g.zone_c
	var r: float = g.zone_r
	var t: float = g.t
	var vs: Vector2 = g.view_size()
	var vc: Vector2 = g.cam.position
	var farc: Array = zl.get("far", [0.9, 0.92, 0.95])
	var va: float = float(zl.get("veil_a", 0.4))
	if part <= 0:
		_storm_ring(wv, g.wcv, [[0.0, _scr(g, farc, 0.0)], [70.0, _scr(g, farc, va)], [_outer(g) - r, _scr(g, farc, va)]])
	if part < 0 or part == 1:
		draw_storm_layer(wv, W.LAY_NEAR)
	if part == 0 or part == 1:
		return
	# 斜飞雪：雪粒（2–4 像素方块，大小 / 快慢 / 角度各不同）+ 断续短线（亮、暗两种，暗的让白底上看得出在动）。
	# 圈内 180 像素起出现，越近墙越密、越白；圈外满密度。11-20 协调人：水平细线像扫描线，改成斜飞雪粒
	var sts: Array = zl.get("streak", [[1.0, 1.0, 1.0], [0.55, 0.6, 0.7]])
	var W2: float = vs.x + 160.0
	var H2: float = vs.y + 160.0
	var ox: float = vc.x - W2 / 2.0
	var oy: float = vc.y - H2 / 2.0
	var white: Color = _scr(g, sts[0], 1.0)
	var dark: Color = _scr(g, sts[1], 1.0)
	if not (g.opt_old & Game.OPT_STORM):
		_storm_flakes(g, c, r, t, Vector2(ox, oy), W2, H2, white, dark)
		return
	for j in 460:
		var h: int = abs(hash(j * 7919 + 13))
		var kind: int = 0 if j < 300 else (1 if j < 400 else 2)   # 0 雪粒、1 亮短线、2 暗短线
		var sp: float = 150.0 + float(h % 330) + (120.0 if kind > 0 else 0.0)
		var dir := Vector2(-1.0, 0.38 + float((h / 31) % 40) / 100.0).normalized()   # 斜向下 21°–35°，每粒不同
		var p0 := Vector2(float(h % 1009) / 1009.0 * W2, float((h / 1009) % 997) / 997.0 * H2) + dir * (t * sp)
		var p := Vector2(ox + fposmod(p0.x, W2), oy + fposmod(p0.y, H2)).round()
		var d: float = p.distance_to(c) - r
		var dens: float = clampf((d + 180.0) / 220.0, 0.0, 1.0)
		if float((h / 13) % 1000) / 1000.0 >= dens * dens:
			continue
		var a: float = clampf(0.3 + 0.7 * dens, 0.0, 1.0)
		if kind == 0:
			var sz: float = 2.0 + float((h / 97) % 3)
			g.wcv.draw_rect(Rect2(p, Vector2(sz, sz)), Color(white.r, white.g, white.b, a * 0.95))
		else:
			var ln: float = 6.0 + float((h / 7) % 11)
			var col: Color = white if kind == 1 else dark
			g.wcv.draw_line(p, p + dir * ln, Color(col.r, col.g, col.b, a * (0.85 if kind == 1 else 0.6)), 2.0)


## 斜飞雪的快写法（docs/449，OPT_STORM）：每粒的速度 / 方向 / 起点 / 出现门槛 / 大小只跟序号有关，算一次存表；视口整个在圈内 180 像素以里时不用看。
## 位置、颜色、先后同上面旧写法
static var _fk_dir := PackedVector2Array()
static var _fk_n := PackedFloat64Array()   # 每粒 5 个数：速度、起点比例 x、y、出现门槛、边长 / 线长

static func _storm_flakes(g: Game, c: Vector2, r: float, t: float, org: Vector2, W2: float, H2: float, white: Color, dark: Color) -> void:
	var far: Vector2 = (org + Vector2(W2, H2) * 0.5 - c).abs() + Vector2(W2, H2) * 0.5
	if far.length() - r < -181.0:
		return
	if _fk_dir.is_empty():
		for j in 460:
			var h: int = abs(hash(j * 7919 + 13))
			_fk_dir.append(Vector2(-1.0, 0.38 + float((h / 31) % 40) / 100.0).normalized())
			_fk_n.append_array([150.0 + float(h % 330) + (120.0 if j >= 300 else 0.0), float(h % 1009) / 1009.0, float((h / 1009) % 997) / 997.0,
				float((h / 13) % 1000) / 1000.0, 2.0 + float((h / 97) % 3) if j < 300 else 6.0 + float((h / 7) % 11)])
	var ci: CanvasItem = g.wcv
	var k := 0
	for j in 460:
		var dir: Vector2 = _fk_dir[j]
		var p0: Vector2 = Vector2(_fk_n[k + 1] * W2, _fk_n[k + 2] * H2) + dir * (t * _fk_n[k])
		var p: Vector2 = Vector2(org.x + fposmod(p0.x, W2), org.y + fposmod(p0.y, H2)).round()
		var dens: float = clampf((p.distance_to(c) - r + 180.0) / 220.0, 0.0, 1.0)
		if _fk_n[k + 3] < dens * dens:
			var a: float = clampf(0.3 + 0.7 * dens, 0.0, 1.0)
			if wipe != INF:
				a *= 1.0 - clampf((wipe - p.x) / 420.0, 0.0, 1.0)
			var sz: float = _fk_n[k + 4]
			if j < 300:
				ci.draw_rect(Rect2(p, Vector2(sz, sz)), Color(white, a * 0.95))
			elif j < 400:
				ci.draw_line(p, p + dir * sz, Color(white, a * 0.85), 2.0)
			else:
				ci.draw_line(p, p + dir * sz, Color(dark, a * 0.6), 2.0)
		k += 5


## 贴图层：在视口上铺按贴图格对齐的小网格（每格只落在一块贴图内，不靠 repeat 采样），
## 每个顶点按到圈边距离取透明度 stops = [[圈边偏移, alpha], …]（线性，两端外延）→ 软边能见度衰减。
## f = 视差（<1 比地面慢，>1 比地面快）；vel = 贴图坐标速度（世界像素 / 秒）；period_y > 贴图高 = 竖向条带间隔（剪影用），0 = 竖向也平铺。
static func _storm_tex(wv: W, tx: Texture2D, f: float, vel: Vector2, period_y: float, col: Color, stops: Array) -> void:
	if tx == null:
		return
	var g: Game = wv.g
	var c: Vector2 = g.zone_c
	var r: float = g.zone_r
	var vs: Vector2 = g.view_size()
	var vc: Vector2 = g.cam.position
	var tw: float = tx.get_width() * 2.0
	var th: float = tx.get_height() * 2.0
	var py: float = period_y if period_y > th else th
	var nx: int = maxi(1, ceili(tw / 64.0))
	var ny: int = maxi(1, ceili(th / 56.0))
	var cw: float = tw / nx
	var chh: float = th / ny
	var off: Vector2 = -vc * (1.0 - f) + vel * g.t   # 世界点 p 对应贴图坐标 q = p + off
	var x0: float = vc.x - vs.x * 0.5 - cw
	var y0: float = vc.y - vs.y * 0.5 - chh
	var x1: float = vc.x + vs.x * 0.5 + cw
	var y1: float = vc.y + vs.y * 0.5 + chh
	# 视口完全在圈内、离圈边比第一档还远：整层不画
	var dmax: float = (Vector2(maxf(absf(x0 - c.x), absf(x1 - c.x)), maxf(absf(y0 - c.y), absf(y1 - c.y)))).length() - r
	if dmax < float(stops[0][0]):
		return
	var qx0: float = floorf((x0 + off.x) / cw) * cw
	var qy0: float = floorf((y0 + off.y) / chh) * chh
	if not (g.opt_old & Game.OPT_STORM):
		_storm_tex_f(wv, tx, c, r, off, qx0, qy0, x1, y1, cw, chh, th, nx, py, col, stops)
		return
	var pts := PackedVector2Array()
	var cs := PackedColorArray()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	var qy: float = qy0
	while qy - off.y < y1:
		var ly: float = fposmod(qy, py)
		if ly < th - 0.5:
			var v0: float = ly / th
			var v1: float = minf(1.0, (ly + chh) / th)
			var qx: float = qx0
			while qx - off.x < x1:
				var u0: float = fposmod(qx, tw) / tw
				var u1: float = u0 + cw / tw
				var p0 := Vector2(qx - off.x, qy - off.y)
				var ps := [p0, p0 + Vector2(cw, 0.0), p0 + Vector2(cw, chh), p0 + Vector2(0.0, chh)]
				var al := PackedFloat32Array()
				var any := false
				for q in ps:
					var a: float = _stop_a(stops, (q as Vector2).distance_to(c) - r)
					al.append(a)
					any = any or a > 0.003
				if any:
					var b: int = pts.size()
					var uv := [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
					for i in 4:
						pts.append(ps[i])
						cs.append(Color(col.r, col.g, col.b, col.a * al[i]))
						uvs.append(uv[i])
					ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
				qx += cw
		qy += chh
	if ix.is_empty():
		return
	wv.tb_flush()
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), ix, pts, cs, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## _storm_tex 的快写法（docs/449，OPT_STORM）：格子布局同上，三处省法——
## ① 透明度按格线交点算（原来每格四角各算一遍，相邻格重复四次），且每条横线只算过渡带里的点，两侧平台段整段填；
## ② 顶点 / 贴图坐标按「一条横线」的样板整组平移，下标按排缓存（只跟列数和贴图接缝在第几列有关）；
## ③ 四角都看不见的格子（圈内）照旧不交：在每排里是连着的一段，切掉即可。stops 的透明度须从小到大（现有三层都是）。
## 坐标全程用双精度算到最后一步：贴图随时间平移到十万像素量级，中途存进 Vector2 / Rect2 会丢掉百分之一像素，贴图采样就跟着错位
static var _stx := {}   # Vector3i(列数, 相位, 每张贴图列数) → [左上角顶点序号, 各排下标]

static func _storm_tex_f(wv: W, tx: Texture2D, c: Vector2, r: float, off: Vector2, qx0: float, qy0: float, x1: float, y1: float, cw: float, chh: float, th: float, nx: int, py: float, col: Color, stops: Array) -> void:
	var g: Game = wv.g
	var ph: int = posmod(int(roundf(qx0 / cw)), nx)
	var lx := PackedVector2Array()   # 一条横线上各顶点 (x, 0)；贴图接缝处同一个 x 放两个（u = 1 与 u = 0）
	var lu := PackedVector2Array()   # (u, 0)
	var nc := 0
	var qx: float = qx0
	while qx - off.x < x1:
		var ku: int = (ph + nc) % nx
		if nc == 0 or ku == 0:
			lx.append(Vector2(qx - off.x, 0.0))
			lu.append(Vector2(float(ku) / float(nx), 0.0))
		qx += cw
		lx.append(Vector2(qx - off.x, 0.0))
		lu.append(Vector2(float(ku + 1) / float(nx), 0.0))
		nc += 1
	var m: int = lx.size()
	var key := Vector3i(nc, ph, nx)
	var tm = _stx.get(key)
	if tm == null:
		if _stx.size() > 256:
			_stx.clear()
		var lv := PackedInt32Array()
		var at := 0
		for i in nc:
			if i > 0 and (ph + i) % nx == 0:
				at += 1
			lv.append(at)
			at += 1
		tm = [lv, []]
		_stx[key] = tm
	var cl: PackedInt32Array = tm[0]
	var rix: Array = tm[1]
	var ns: int = stops.size()
	var sd := PackedFloat64Array()
	var sa := PackedFloat64Array()
	for st in stops:
		sd.append(float(st[0]) + r)
		sa.append(float(st[1]))
	var r_in: float = maxf(0.0, sd[0])       # 这以内透明度 = 第一档
	var r_out: float = maxf(0.0, sd[ns - 1])  # 这以外 = 最后一档
	var c_in := Color(col, col.a * sa[0])
	var c_out := Color(col, col.a * sa[ns - 1])
	var pts := PackedVector2Array()
	var cs := PackedColorArray()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	var prev_q := NAN                        # 上一条算过的横线（相邻两排共用）
	var prev: Array = []
	var row := 0
	var qy: float = qy0
	while qy - off.y < y1:
		var ly: float = fposmod(qy, py)
		if ly < th - 0.5:
			var yt := Vector2(0.0, qy - off.y)
			var yb: Vector2 = yt + Vector2(0.0, chh)
			var top: Array = prev if prev_q == qy else _storm_line(lx, c.x, yt.y - c.y, r_in, r_out, sd, sa, col, c_in, c_out)
			var bot: Array = _storm_line(lx, c.x, yb.y - c.y, r_in, r_out, sd, sa, col, c_in, c_out)
			prev = bot
			prev_q = qy + chh
			# 上下两条线都看不见的那一段格子不交
			var z0: int = maxi(top[1], bot[1])
			var z1: int = mini(top[2], bot[2])
			var a := nc
			var b := nc
			if z1 > z0:
				a = 0
				while a < nc and cl[a] < z0:
					a += 1
				b = a
				while b < nc and cl[b] + 1 <= z1:
					b += 1
			if a > 0 or b < nc:
				while rix.size() <= row:
					rix.append(_storm_row_idx(cl, m, rix.size()))
				var ri: PackedInt32Array = rix[row]
				if a >= b:
					ix.append_array(ri)
				else:
					ix.append_array(ri.slice(0, a * 6))
					ix.append_array(ri.slice(b * 6))
				pts.append_array(Transform2D(Vector2.RIGHT, Vector2.DOWN, yt) * lx)
				pts.append_array(Transform2D(Vector2.RIGHT, Vector2.DOWN, yb) * lx)
				uvs.append_array(Transform2D(Vector2.RIGHT, Vector2.DOWN, Vector2(0.0, ly / th)) * lu)
				uvs.append_array(Transform2D(Vector2.RIGHT, Vector2.DOWN, Vector2(0.0, minf(1.0, (ly + chh) / th))) * lu)
				cs.append_array(top[0])
				cs.append_array(bot[0])
				row += 1
		qy += chh
	if ix.is_empty():
		return
	if wipe != INF:
		_wipe(pts, cs)
	wv.tb_flush()
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), ix, pts, cs, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 第 row 排格子的下标：每排 2 × m 个顶点（上线、下线），三角形次序同旧写法 (0 1 2)(0 2 3)
static func _storm_row_idx(cl: PackedInt32Array, m: int, row: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var b0: int = row * m * 2
	for v in cl:
		var t0: int = b0 + v
		var b1: int = t0 + m
		out.append_array([t0, t0 + 1, b1 + 1, t0, b1 + 1, b1])
	return out


## 一条横线上各顶点的颜色 + 看不见（透明度 ≤ 0.003）的那一段顶点 [首, 末]（没有 = [m, −1]）。cx = 圆心 x，dy = 线相对圆心的高度
static func _storm_line(lx: PackedVector2Array, cx: float, dy: float, r_in: float, r_out: float, sd: PackedFloat64Array, sa: PackedFloat64Array, col: Color, c_in: Color, c_out: Color) -> Array:
	var m: int = lx.size()
	var cs := PackedColorArray()
	cs.resize(m)
	cs.fill(c_out)
	var dy2: float = dy * dy
	var z0: int = m
	var z1 := -1
	if dy2 < r_out * r_out:
		var hw: float = sqrt(r_out * r_out - dy2)   # 线在过渡带外沿以内的半宽
		var in2: float = r_in * r_in if r_in > 0.0 else -1.0
		var ns: int = sd.size()
		for k in m:
			var dx: float = lx[k].x - cx
			if dx <= -hw:
				continue
			if dx >= hw:
				break
			var d2: float = dx * dx + dy2
			if d2 <= in2:
				cs[k] = c_in
				if sa[0] <= 0.003:
					z0 = mini(z0, k)
					z1 = k
				continue
			var d: float = sqrt(d2)
			for i in range(1, ns):
				if d <= sd[i]:
					var al: float = lerpf(sa[i - 1], sa[i], (d - sd[i - 1]) / maxf(1.0, sd[i] - sd[i - 1]))
					cs[k] = Color(col, col.a * al)
					if al <= 0.003:
						z0 = mini(z0, k)
						z1 = k
					break
	return [cs, z0, z1]


static func _stop_a(stops: Array, d: float) -> float:
	if d <= float(stops[0][0]):
		return float(stops[0][1])
	for i in range(1, stops.size()):
		var d1: float = float(stops[i][0])
		if d <= d1:
			var d0: float = float(stops[i - 1][0])
			return lerpf(float(stops[i - 1][1]), float(stops[i][1]), (d - d0) / maxf(1.0, d1 - d0))
	return float(stops[stops.size() - 1][1])


static var _sr_dir := PackedVector2Array()
static var _sr_idx := {}   # 档数 → 下标表

## 一整圈按半径分段渐变：stops = [[相对 zone_r 的半径偏移, 颜色], …]（偏移从小到大）
static func _storm_ring(wv: W, ci: CanvasItem, stops: Array) -> void:
	var g: Game = wv.g
	var seg := 128
	var c: Vector2 = g.zone_c
	var r: float = g.zone_r
	var ns: int = stops.size()
	var pts := PackedVector2Array()
	var cs := PackedColorArray()
	var ix := PackedInt32Array()
	if not (g.opt_old & Game.OPT_STORM):   # 方向表 / 下标表只跟段数、档数有关：缓存，每档整圈一次变换 + 一次填色（docs/449；顶点、三角形次序同下）
		if _sr_dir.is_empty():
			for i in seg + 1:
				_sr_dir.append(Vector2.from_angle(TAU * i / seg))
		var m: int = seg + 1
		if not _sr_idx.has(ns):
			for i in seg:
				for k in ns - 1:
					var a0: int = k * m + i
					var b0: int = a0 + m
					ix.append_array([a0, a0 + 1, b0 + 1, a0, b0 + 1, b0])
			_sr_idx[ns] = ix
		var cb := PackedColorArray()
		cb.resize(m)
		for st in stops:
			var rr: float = maxf(0.0, r + float(st[0]))
			pts.append_array(Transform2D(Vector2(rr, 0.0), Vector2(0.0, rr), c) * _sr_dir)
			cb.fill(st[1])
			cs.append_array(cb)
		if wipe != INF:
			_wipe(pts, cs)
		wv.tb_flush()
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _sr_idx[ns], pts, cs)
		return
	for i in seg + 1:
		var d := Vector2.from_angle(TAU * i / seg)
		for st in stops:
			pts.append(c + d * maxf(0.0, r + float(st[0])))
			cs.append(st[1])
	for i in seg:
		var b0: int = i * ns
		var b1: int = (i + 1) * ns
		for k in ns - 1:
			ix.append_array([b0 + k, b1 + k, b1 + k + 1, b0 + k, b1 + k + 1, b0 + k + 1])
	wv.tb_flush()
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), ix, pts, cs)

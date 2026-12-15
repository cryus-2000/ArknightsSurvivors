## 成长节点通用提示（docs/310 §2，11-07 用户「成长节点开始修」）：转平面接管后 o.fx / o.sparks 不画，
## 节点触发时的提示改走这个事件：`_FXR.ev(o, "node_cue", {...})`。只画，不碰玩法与玩法随机数（形状散布按 t0 / 位置哈希）。
##
## 字段：p 位置（世界）· top 立起件压最上层 · c 主色（Color，缺省干员配方 main）· shape · r 半径 · r0 起始半径 · life 秒 · n 火花数 · fe 跟随的敌人（只读位置）· to 目标干员 id（mote）
##   ring   贴地扩散环：3 美术像素宽（外暗 / 中主色 / 内亮），r0 → r，外加 n 颗像素火花向外飞
##   in     贴地收缩环：r → r × 0.3（拉拢、聚拢）
##   burst  只有火花（不画环）：碎片 / 火星四散
##   mark   跟随敌人的四角准星（目标被选中 / 被标记），轻微收紧
##   mote   一颗带尾光点从 p 飞向干员 to（技力 / 回复「交给谁」）；to 为 "*" 时飞向全部其他干员、"@" 飞向队长
##   ghost  队长（to 缺省 "@"，或干员 id）在 p 处留一份当前帧的着色残影，向上飘散（德克萨斯居合刷新冲刺）
## 节拍按 15 fps 跳格（同其余转平面件），同屏至多 CAP 个，超出顶掉最旧的。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")

const CAP := 32
const SY := 0.62   # 贴地环纵向压扁（同地面椭圆）


static var _log := -1   # --cuelog（调试构建）：每次推入带 tag 的提示打一行 CUE（实机局对照挑帧用，tools/gcp/render_jobs/cue_real.sh）


static func push(r, o, d: Dictionary) -> void:
	if Bal.v("fx/node_cue", 1.0) <= 0.0:   # 0 = 关（选前 / 选后同帧对照用，docs/310）
		return
	if _log < 0:
		_log = 1 if OS.is_debug_build() and OS.get_cmdline_user_args().has("--cuelog") else 0
	if _log == 1 and d.has("tag"):
		var sp: Vector2 = r.g.get_viewport().get_canvas_transform() * Vector2(d.get("p", o.pos)) if r.g.is_inside_tree() else Vector2.ZERO
		print("CUE %.3f %s %s %d %d" % [float(r.g.t), str(o.id), str(d.tag), int(sp.x), int(sp.y)])   # 屏幕坐标（挑帧后按这里裁小块）
	if str(d.get("shape", "")) == "none":   # 只记日志的标记点（直接改绘制、没有提示事件的项）
		return
	var c: Color = d.get("c", Color(-1, 0, 0))
	if c.r < 0.0:
		var p: Dictionary = load("res://scripts/render/fx_recipe.gd").of(r.g).pal(o)
		c = p.get("main", p.get("light", Color(1, 0.85, 0.4)))
	var sh: String = str(d.get("shape", "ring"))
	var pos: Vector2 = d.get("p", o.pos)
	var base := {"t0": float(r.g.t), "c": c, "shape": sh, "p": pos, "oid": str(o.id),
		"r": float(d.get("r", 40.0)), "r0": float(d.get("r0", 8.0)), "life": float(d.get("life", {"mote": 0.55, "mark": 0.5}.get(sh, 0.35))),
		"n": int(d.get("n", 6)), "seed": int(absf(pos.x) * 7.0 + absf(pos.y) * 13.0) % 997}
	if d.has("fe") and d.fe is Dictionary:
		base["fe"] = d.fe
	if d.has("cols"):   # 可选：环身三色 [外暗, 中, 内]（缺省按主色 darkened / lightened 推）；内色 a = 0 时只画两格
		base["cols"] = d.cols
	if d.has("gap"):    # 可选：断口比例（每 5 格一段按哈希跳过），缺省 0 = 整环
		base["gap"] = float(d.gap)
	if d.has("glow"):   # 可选：进光学发光层的颜色（缺省主色）；a = 0 不进
		base["glow"] = d.glow
	if d.get("top", false):
		base["top"] = true   # 立起件压最上层（头顶处的火花，不被敌人本体盖住）
	if sh == "ghost":
		var who = _who(r, str(d.get("to", "@")))
		if who == null:
			return
		base["to"] = str(who.id)
		base["st"] = who.anim_state()   # 推入时的那一帧（残影定格，不跟着本体换帧）
		base["flip"] = float(who.face) < 0.0
	if sh == "mote":
		var to: String = str(d.get("to", "@"))
		var tos: Array = []
		if to == "*":
			for m in r.g.squad.ops:
				if m != o and m.pos != Vector2.INF:
					tos.append(str(m.id))
		else:
			tos.append(to)
		var k := 0
		for tid in tos:
			var it: Dictionary = base.duplicate()
			it["to"] = tid
			it["t0"] = float(r.g.t) + 0.04 * k   # 一颗接一颗，不叠成一团
			it["seed"] = (int(it.seed) + 131 * k) % 997
			_add(r, it)
			k += 1
		return
	_add(r, base)


static func _who(r, to: String):
	if to == "@":
		return r.g.squad.leader()
	return r._op(to)


static func _add(r, it: Dictionary) -> void:
	var cap: int = CAP
	var w = r.g.world
	if w != null and w.late_k > 0.0 and not (r.g.opt_old & r.g.OPT_CUERING):   # OPT_CUERING 置位时也关掉这条（同局轮换量合计收益）
		# 后期减量（docs/443 §3，同 docs/293 A 版口径：只减数量、不降亮度）：同屏上限 32 → render/late_fx_cue_cap（16），火花颗数 × late_fx_cue_sparks（0.5）
		cap = int(round(lerpf(float(CAP), w.late_fx_v("cue_cap", 16.0), w.late_k)))
		if it.has("n"):
			it.n = maxi(1, int(round(float(it.n) * lerpf(1.0, w.late_fx_v("cue_sparks", 0.5), w.late_k))))
	while r.cues.size() >= cap and not r.cues.is_empty():
		r.cues.pop_front()
	r.cues.append(it)


static func step(r) -> void:
	var now: float = r.g.t
	r.cues = r.cues.filter(func(it): return now - float(it.t0) < float(it.life) + 0.07)


static func _age(r, it: Dictionary) -> float:
	return maxf(0.0, floor((float(r.g.t) - float(it.t0)) * 15.0) / 15.0)


static func _pos(it: Dictionary) -> Vector2:
	if it.has("fe"):
		var e: Dictionary = it.fe
		if not e.get("dead", false):
			return e.pos
	return it.p


static func _h(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)


## 贴地层（fx_pxplane.draw_floor 开头）：ring / in 的环身
static func floor_layer(r, o) -> void:
	if r.cues.is_empty():
		return
	var cv = o.cv
	var id: String = str(o.id)
	for it in r.cues:
		if str(it.oid) != id or float(r.g.t) < float(it.t0):
			continue
		var sh: String = str(it.shape)
		if sh != "ring" and sh != "in":
			continue
		var u: float = clampf(_age(r, it) / maxf(0.05, float(it.life)), 0.0, 1.0)
		var e: float = 1.0 - (1.0 - u) * (1.0 - u)
		var rr: float = lerpf(float(it.r0), float(it.r), e) if sh == "ring" else lerpf(float(it.r), float(it.r) * 0.3, e)
		var a: float = 1.0 if u < 0.55 else clampf(1.0 - (u - 0.55) / 0.45, 0.0, 1.0)
		_ring(r, cv, _pos(it), rr, it.c, a, int(it.seed), it.get("cols", []), float(it.get("gap", 0.0)), it.get("glow", it.c))


static func _ring(r, ci, c: Vector2, rr: float, col: Color, a: float, seed: int, cols: Array = [], gap := 0.0, gcol: Color = Color(-1, 0, 0)) -> void:
	var px: float = r.g.PX
	var n: int = maxi(12, int(TAU * rr / px))
	var dk: Color = col.darkened(0.55) if cols.size() < 3 else cols[0]
	var mc: Color = col if cols.size() < 3 else cols[1]
	var lt: Color = col.lightened(0.55) if cols.size() < 3 else cols[2]
	var lt_on: bool = lt.a > 0.0
	dk.a = a * 0.9 * (1.0 if cols.size() < 3 else dk.a)
	mc.a = a * (1.0 if cols.size() < 3 else mc.a)
	lt.a = a * (1.0 if cols.size() < 3 else lt.a)
	if gcol.r < 0.0:
		gcol = col
	var gl := 0
	# 11-11 docs/332 §3：合批画布开着时，整环的像素格先拼进一个三角形数组、一次接到批尾（原来每格一次 _px → draw_rect，
	# 一个半径 160 的环约 1500 次 GDScript 调用；水月后期成长节点提示常驻十几个环）。顶点 / 次序 / 颜色与逐格 draw_rect 相同（batch_canvas._quad 点序，
	# 调色在 add_quads 里按同一 _dim 做），逐像素一致。--wdold=16 / --wdab=N:16 退回逐格
	var bat: bool = ci is RefCounted and bool(ci.get("active")) and r.g.world != null and r.g.world.wd_new(16)
	if bat and not (r.g.opt_old & r.g.OPT_CUERING):
		_ring_fast(r, ci, c, rr, n, px, dk, mc, lt, lt_on, a, seed, gap, gcol)
		return
	var pts := PackedVector2Array()
	var cls := PackedColorArray()
	var k := 0
	if bat:
		pts.resize(n * 18)
		cls.resize(n * 18)
	for i in n:
		if gap > 0.0 and _h(seed + i / 5) < gap:
			continue
		var ang: float = TAU * float(i) / float(n)
		var dv := Vector2(cos(ang), sin(ang) * SY)
		if bat:
			k = _qpx(pts, cls, k, c + dv * (rr + px), px, dk)
			k = _qpx(pts, cls, k, c + dv * rr, px, mc)
			if lt_on:
				k = _qpx(pts, cls, k, c + dv * (rr - px), px, lt)
		else:
			r._px(ci, c + dv * (rr + px), dk)
			r._px(ci, c + dv * rr, mc)
			if lt_on:
				r._px(ci, c + dv * (rr - px), lt)
		if a > 0.5 and gcol.a > 0.0 and i % 9 == seed % 9 and gl < 8:
			r._glow(c + dv * rr, gcol)
			gl += 1
	if bat and k > 0:
		pts.resize(k)
		cls.resize(k)
		ci.add_quads(pts, cls)


## 提示环快速写法（docs/443 §3，后期电脑网页最贵的一项：水月后期同屏 20 多个环、每环每步三格，逐帧上万格）：
## ① 方向 (cos, sin × SY) 按格数 n 缓存；② 每一层（外暗 / 中 / 内亮）记上一格吸附后的位置，相邻两步落在同一 2 像素格时不再重复画
##   （步长 1 美术像素 < 吸附格，又被 SY 压扁，约一半以上是重复格）。同一格叠画只在半透明时更深一点，不透明时逐像素相同；
## 火花发光点、断口、颜色、次序照旧写法。OPT_CUERING 置位走旧写法（--optab 同局量净差）
static var _dirs := {}

static func _ring_fast(r, ci, c: Vector2, rr: float, n: int, px: float, dk: Color, mc: Color, lt: Color, lt_on: bool, a: float, seed: int, gap: float, gcol: Color) -> void:
	var dirs = _dirs.get(n)
	if dirs == null:
		dirs = PackedVector2Array()
		dirs.resize(n)
		for i in n:
			var ang: float = TAU * float(i) / float(n)
			dirs[i] = Vector2(cos(ang), sin(ang) * SY)
		_dirs[n] = dirs
	var pts := PackedVector2Array()
	var cls := PackedColorArray()
	pts.resize(n * 18)
	cls.resize(n * 18)
	var k := 0
	var r0: float = rr + px
	var r2: float = rr - px
	var l0 := Vector2.INF
	var l1 := Vector2.INF
	var l2 := Vector2.INF
	var ox := Vector2(px, 0.0)
	var oy := Vector2(0.0, px)
	var oxy := Vector2(px, px)
	var gl := 0
	var glow_on: bool = a > 0.5 and gcol.a > 0.0
	var gs: int = seed % 9
	for i in n:
		if gap > 0.0 and _h(seed + i / 5) < gap:
			continue
		var dv: Vector2 = dirs[i]
		var p0: Vector2 = ((c + dv * r0) / 2.0).round() * 2.0
		if p0 != l0:
			l0 = p0
			pts[k] = p0
			pts[k + 1] = p0 + ox
			pts[k + 2] = p0 + oxy
			pts[k + 3] = p0
			pts[k + 4] = p0 + oxy
			pts[k + 5] = p0 + oy
			for j in 6:
				cls[k + j] = dk
			k += 6
		p0 = ((c + dv * rr) / 2.0).round() * 2.0
		if p0 != l1:
			l1 = p0
			pts[k] = p0
			pts[k + 1] = p0 + ox
			pts[k + 2] = p0 + oxy
			pts[k + 3] = p0
			pts[k + 4] = p0 + oxy
			pts[k + 5] = p0 + oy
			for j in 6:
				cls[k + j] = mc
			k += 6
		if lt_on:
			p0 = ((c + dv * r2) / 2.0).round() * 2.0
			if p0 != l2:
				l2 = p0
				pts[k] = p0
				pts[k + 1] = p0 + ox
				pts[k + 2] = p0 + oxy
				pts[k + 3] = p0
				pts[k + 4] = p0 + oxy
				pts[k + 5] = p0 + oy
				for j in 6:
					cls[k + j] = lt
				k += 6
		if glow_on and i % 9 == gs and gl < 8:
			r._glow(c + dv * rr, gcol)
			gl += 1
	if k > 0:
		pts.resize(k)
		cls.resize(k)
		ci.add_quads(pts, cls)


## 四角准星快速写法（docs/443 §3）：格子、次序、颜色与下面逐格 r._px 的旧写法相同（每格 = batch_canvas.draw_rect 的 _quad 点序），
## 只是直接写进一个数组、一次 add_quads（原来每个准星 160 次 _px → draw_rect → 新建小数组）
static func _mark_fast(ci, cc: Vector2, h: float, px: float, dk: Color, lt: Color, mc: Color, direct := false) -> void:
	var pts := PackedVector2Array()
	var cls := PackedColorArray()
	pts.resize(160 * 6)
	cls.resize(160 * 6)
	var k := 0
	for sx in [-1.0, 1.0]:
		for sy2 in [-1.0, 1.0]:
			var k0: Vector2 = cc + Vector2(sx * h, sy2 * h * 0.85)
			for j in 5:
				for w in 2:
					var ph: Vector2 = k0 - Vector2(sx * px * j, sy2 * px * w)
					var pv: Vector2 = k0 - Vector2(sx * px * w, sy2 * px * j)
					var cj: Color = lt if j == 0 else mc
					k = _qpx(pts, cls, k, ph + Vector2(0, sy2 * px), px, dk)
					k = _qpx(pts, cls, k, pv + Vector2(sx * px, 0), px, dk)
					k = _qpx(pts, cls, k, ph, px, cj)
					k = _qpx(pts, cls, k, pv, px, cj)
	if direct:
		_submit(ci, pts, cls)
		return
	ci.add_quads(pts, cls)


## 直接画在画布上（排序层传的是世界画布 g.wcv，不是批画布）：三角形就地一次提交，画布上的位置与逐格 draw_rect 相同（docs/444 OPT_CUEUP）
static func _submit(ci, pts: PackedVector2Array, cls: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(), pts, cls)


## 一格像素（同 fx_pxplane._px：位置吸附到 2 像素格、边长 PX）按 batch_canvas._quad 的点序写进数组，返回新的写入位置
static func _qpx(pts: PackedVector2Array, cls: PackedColorArray, k: int, p: Vector2, px: float, col: Color) -> int:
	var p0: Vector2 = (p / 2.0).round() * 2.0
	var p2: Vector2 = p0 + Vector2(px, px)
	pts[k] = p0
	pts[k + 1] = p0 + Vector2(px, 0.0)
	pts[k + 2] = p2
	pts[k + 3] = p0
	pts[k + 4] = p2
	pts[k + 5] = p0 + Vector2(0.0, px)
	for j in 6:
		cls[k + j] = col
	return k + 6


## 火花（ring / in / burst）直接画在画布上时的快速写法（docs/444 OPT_CUEUP）：每颗火花的位置、颜色、先后与下面逐颗 r._px 相同
## （_px = draw_rect(Rect2(_snap(p), (PX, PX)))，矩形三角形点序同 batch_canvas._quad），全部写进一个数组就地一次提交；_glow 照旧逐颗登记
static func _sparks_direct(r, ci, c: Vector2, n: int, R0: float, R1: float, u: float, sd: int, px: float, lt: Color, mc: Color, col: Color) -> void:
	var tail: bool = u < 0.5
	var pts := PackedVector2Array()
	var cls := PackedColorArray()
	var per: int = 12 if tail else 6
	pts.resize(n * per)
	cls.resize(n * per)
	var k := 0
	var e: float = 1.0 - (1.0 - u) * (1.0 - u)
	for q in n:
		var ang: float = TAU * (float(q) + _h(sd + q) * 0.6) / float(maxi(1, n))
		var sp: float = lerpf(R0, R1, e) * (0.8 + 0.4 * _h(sd + 31 * q))
		var dv := Vector2(cos(ang), sin(ang) * SY)
		var p: Vector2 = c + dv * sp + Vector2(0, -6.0 - 10.0 * u)
		k = _qpx(pts, cls, k, p, px, lt)
		if tail:
			k = _qpx(pts, cls, k, p - dv * px, px, mc)
			r._glow(p, col)
	_submit(ci, pts, cls)


## 立起层：火花、准星、光点（fx_pxplane.sort_items 收进来，按脚底 y 排序）
static func sort_items(r, out: Array) -> void:
	for it in r.cues:
		if float(r.g.t) < float(it.t0):
			continue
		var y: float = _pos(it).y + 1.0
		if str(it.shape) == "mote" or str(it.shape) == "mark" or it.get("top", false):
			y = 1e6   # 飞向队友的光点（跨越整屏）与准星（套在敌人身上，不能被敌人本体盖住）压在最上面
		out.append({"cue": it, "skey": y})


static func draw_up(r, ci, it: Dictionary) -> void:
	var sh: String = str(it.shape)
	var px: float = r.g.PX
	var age: float = _age(r, it)
	var u: float = clampf(age / maxf(0.05, float(it.life)), 0.0, 1.0)
	var col: Color = it.c
	var lt: Color = col.lightened(0.6)
	var a: float = 1.0 if u < 0.6 else clampf(1.0 - (u - 0.6) / 0.4, 0.0, 1.0)
	lt.a = a
	var mc: Color = col
	mc.a = a
	var c: Vector2 = _pos(it)
	var sd: int = int(it.seed)
	match sh:
		"ring", "in", "burst":
			var n: int = int(it.n)
			var R0: float = float(it.r0) if sh != "in" else float(it.r)
			var R1: float = float(it.r) * (1.35 if sh != "in" else 0.25)
			if n > 0 and ci is CanvasItem and not (r.g.opt_old & r.g.OPT_CUEUP):
				_sparks_direct(r, ci, c, n, R0, R1, u, sd, px, lt, mc, col)
				return
			for k in n:
				var ang: float = TAU * (float(k) + _h(sd + k) * 0.6) / float(maxi(1, n))
				var sp: float = lerpf(R0, R1, 1.0 - (1.0 - u) * (1.0 - u)) * (0.8 + 0.4 * _h(sd + 31 * k))
				var q: Vector2 = c + Vector2(cos(ang), sin(ang) * SY) * sp + Vector2(0, -6.0 - 10.0 * u)
				r._px(ci, q, lt)
				if u < 0.5:   # 前半程带一格尾巴
					r._px(ci, q - Vector2(cos(ang), sin(ang) * SY) * px, mc)
					r._glow(q, col)
		"mark":
			var e: Dictionary = it.get("fe", {})
			var er: float = float(e.get("r", 14.0)) if not e.is_empty() else 14.0
			var h: float = er * (1.6 - 0.45 * minf(1.0, u * 3.0)) + px * 3.0
			var cc: Vector2 = c + Vector2(0, -er * 0.55)
			var dk: Color = col.darkened(0.6)
			dk.a = a
			var md: bool = ci is CanvasItem and not (r.g.opt_old & r.g.OPT_CUEUP)   # 排序层直接画在世界画布：整组就地提交（docs/444）
			if md or ci is RefCounted and bool(ci.get("active")) and not (r.g.opt_old & r.g.OPT_CUERING):
				_mark_fast(ci, cc, h, px, dk, lt, mc, md)   # docs/443 §3：同一组格子、同一次序，整组进批
				if u < 0.5:
					r._glow(cc, col)
				return
			for sx in [-1.0, 1.0]:
				for sy2 in [-1.0, 1.0]:   # 四角 L 形：每条臂 3 美术像素、2 像素粗，外圈暗边
					var k0: Vector2 = cc + Vector2(sx * h, sy2 * h * 0.85)
					for j in 5:
						for w in 2:
							var ph: Vector2 = k0 - Vector2(sx * px * j, sy2 * px * w)
							var pv: Vector2 = k0 - Vector2(sx * px * w, sy2 * px * j)
							r._px(ci, ph + Vector2(0, sy2 * px), dk)
							r._px(ci, pv + Vector2(sx * px, 0), dk)
							r._px(ci, ph, lt if j == 0 else mc)
							r._px(ci, pv, lt if j == 0 else mc)
			if u < 0.5:
				r._glow(cc, col)
		"ghost":
			var who = r._op(str(it.get("to", "")))
			if who == null or (it.get("st", {}) as Dictionary).is_empty():
				return
			var gc: Color = col.lightened(0.5)
			gc.a = a * 0.9
			who.draw_body_at((c + Vector2(0, -px * floor(u * 4.0))).round(), bool(it.flip), gc, it.st)
			if u < 0.5:
				r._glow(c + Vector2(0, -20), col)
		"mote":
			var to = r._op(str(it.get("to", "")))
			var dst: Vector2 = r.g.ppos if str(it.get("to", "")) == "@" or to == null else to.pos
			if dst == Vector2.INF:
				return
			dst += Vector2(0, -26)
			var src: Vector2 = it.p + Vector2(0, -10)
			var mid: Vector2 = (src + dst) * 0.5 + Vector2(0, -30.0 - 20.0 * _h(sd))
			var tt: float = 1.0 - (1.0 - u) * (1.0 - u)
			for j in 3:
				var t2: float = clampf(tt - 0.07 * float(j), 0.0, 1.0)
				var q: Vector2 = src.lerp(mid, t2).lerp(mid.lerp(dst, t2), t2)
				var cj: Color = lt if j == 0 else mc
				cj.a = a * (1.0 - 0.3 * float(j))
				r._px(ci, q, cj)
				if j == 0:
					r._px(ci, q + Vector2(px, 0), mc)
					r._glow(q, col)
			if u > 0.85:   # 到手一闪
				for dv in [Vector2(px * 2, 0), Vector2(-px * 2, 0), Vector2(0, px * 2), Vector2(0, -px * 2)]:
					r._px(ci, dst + dv, lt)

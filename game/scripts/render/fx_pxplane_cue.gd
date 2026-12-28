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
const EDGE = preload("res://scripts/render/fx_edge.gd")   # 首尾过渡（render/fx_edge）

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
	elif (sh == "ring" or sh == "in") and base.r >= 120.0 and Bal.v("fx/ring_lite", 0.0) > 0.0:   # docs/450：半径 120 以上的提示环（外扩 / 往里收）一律留断口、短一点，不画完整的大椭圆
		base["gap"] = 0.35
		base["life"] = minf(base.life, 0.28)
	if (sh == "ring" or sh == "in") and not d.get("zone", false) and r.g.world != null and r.g.world.fxu:   # 特效统一（docs/451 §1）：提示环一律剩三段弧（不是一圈虚线）；缺口只有两种摆法，环身的模板才存得住。
		# zone = 每跳画一次的伤害区（凯尔希「余焰」）：那是范围，照画整圈
		base["gap"] = -1.0
		base["gs"] = int(base.seed) & 1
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
	if EDGE.on:   # 满了：最早的那件两拍里淡掉，不当帧拿走
		var n: int = 1 - cap
		for q in r.cues:
			n += 0 if q.has("_xt") else 1
		for q in r.cues:
			if n <= 0:
				break
			if not q.has("_xt"):
				q["_xt"] = r.g.t
				n -= 1
	else:
		while r.cues.size() >= cap and not r.cues.is_empty():
			r.cues.pop_front()
	r.cues.append(it)


static func step(r) -> void:
	var now: float = r.g.t
	r.cues = r.cues.filter(func(it): return now - float(it.t0) < float(it.life) + 0.07 and not r._edge().dropped(it))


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


## 这一格跳不跳：gap > 0 = 每 5 格一段按哈希跳过；gap < 0 = 只留三段长短不一的弧（合计约半圈，特效统一）
const ARCS := [[[0.02, 0.21], [0.4, 0.52], [0.66, 0.86]], [[0.1, 0.24], [0.34, 0.55], [0.8, 0.95]]]


## 贴地圈的扁度：敌方预警和溟痕的判定、大多数帧条都是 0.72，只有提示环是 0.62，同一处看着像斜了一点；特效统一开着（gap < 0）时跟它们一致
static func _sy(gap: float) -> float:
	return 0.72 if gap < 0.0 else SY


static func _off(i: int, n: int, seed: int, gap: float) -> bool:
	if gap == 0.0:
		return false
	if gap > 0.0:
		return _h(seed + i / 5) < gap
	var u: float = float(i) / float(n)
	for s in ARCS[seed & 1]:
		if u >= float(s[0]) and u < float(s[1]):
			return false
	return true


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
		var a: float = (1.0 if u < 0.55 else clampf(1.0 - (u - 0.55) / 0.45, 0.0, 1.0)) * r._edge().drop_a(it)
		_ring(r, cv, _pos(it), rr, it.c, a, int(it.get("gs", it.seed)), it.get("cols", []), float(it.get("gap", 0.0)), it.get("glow", it.c))


static func _ring(r, ci, c: Vector2, rr: float, col: Color, a: float, seed: int, cols: Array = [], gap := 0.0, gcol: Color = Color(-1, 0, 0)) -> void:
	var px: float = r.g.PX
	var sy: float = _sy(gap)
	if gap < 0.0:
		rr = maxf(px, roundf(rr / px) * px)   # 半径取整到一格：同样的模板才能反复用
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
		if not (r.g.opt_old & r.g.OPT_CUETICK):
			_ring_pat(r, ci, c, rr, n, px, [dk, mc, lt], lt_on, a, seed, gap, gcol)
		else:
			_ring_fast(r, ci, c, rr, n, px, dk, mc, lt, lt_on, a, seed, gap, gcol)
		return
	var pts := PackedVector2Array()
	var cls := PackedColorArray()
	var k := 0
	if bat:
		pts.resize(n * 18)
		cls.resize(n * 18)
	for i in n:
		if gap != 0.0 and _off(i, n, seed, gap):
			continue
		var ang: float = TAU * float(i) / float(n)
		var dv := Vector2(cos(ang), sin(ang) * sy)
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
	var dk_key: int = n if gap >= 0.0 else -n
	var dirs = _dirs.get(dk_key)
	if dirs == null:
		var sy: float = _sy(gap)
		dirs = PackedVector2Array()
		dirs.resize(n)
		for i in n:
			var ang: float = TAU * float(i) / float(n)
			dirs[i] = Vector2(cos(ang), sin(ang) * sy)
		_dirs[dk_key] = dirs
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
		if gap != 0.0 and _off(i, n, seed, gap):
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


## 环身图案缓存（docs/449，OPT_CUETICK）：圆心先对齐 2 像素格，环就成了一张只跟半径（和断口种子）有关的像素图案——
## 同一种提示反复用同几个半径，图案算一次、之后整组平移，每帧不再逐格算（网页后期一帧 80 毫秒，按拍缓存一帧也省不到，只能省掉「算」本身）。
## 与 _ring_fast 的差别：圆心吸附（逐格最多差一格，跟着敌人走的环不再闪格）；三层按外暗 → 中 → 内亮分层叠，不再按角度交错
## （原来左右半圈谁压谁不一样）。半径、颜色、透明度、断口、发光点不变
const PAT_MAX := 160
static var _pats := {}

static func _ring_pat(r, ci, c: Vector2, rr: float, n: int, px: float, cols: Array, lt_on: bool, a: float, seed: int, gap: float, gcol: Color) -> void:
	var key: Array = [rr, lt_on] if gap == 0.0 else [rr, lt_on, seed, gap]
	var pat = _pats.get(key)
	if pat == null:
		if _pats.size() >= PAT_MAX:
			_pats.erase(_pats.keys()[0])   # 字典按放入先后排：丢最早的
		pat = _ring_bake(rr, n, px, lt_on, seed, gap)
		_pats[key] = pat
	var at := Transform2D(Vector2.RIGHT, Vector2.DOWN, (c / 2.0).round() * 2.0)
	var P: Array = ci.pal(cols)
	for m in pat.size():
		ci.add_solid(at * (pat[m] as PackedVector2Array), P[m])
	if a > 0.5 and gcol.a > 0.0:
		var gl := 0
		var sy: float = _sy(gap)
		var i: int = seed % 9
		while i < n and gl < 8:
			if gap == 0.0 or not _off(i, n, seed, gap):
				var ang: float = TAU * float(i) / float(n)
				r._glow(c + Vector2(cos(ang), sin(ang) * sy) * rr, gcol)
				gl += 1
			i += 9


## 以原点为圆心的一圈：每层一个三角形表（同一行连着的格子合成横条；同层不重叠，次序无所谓）
static func _ring_bake(rr: float, n: int, px: float, lt_on: bool, seed: int, gap: float) -> Array:
	var out: Array = []
	var sy: float = _sy(gap)
	var dv := PackedVector2Array()   # 各点方向：三层共用
	for i in n:
		if gap != 0.0 and _off(i, n, seed, gap):
			continue
		var ang: float = TAU * float(i) / float(n)
		dv.append(Vector2(cos(ang), sin(ang) * sy))
	for rad in ([rr + px, rr, rr - px] if lt_on else [rr + px, rr]):
		# 格子编成一个数再排序：同一行连着、重复的挨着，原来逐格进字典一圈要 1–2 毫秒（docs/50 §54.4）
		var cells := PackedInt32Array()
		cells.resize(dv.size())
		var fr: float = float(rad)
		for i in dv.size():
			var q: Vector2 = (dv[i] * fr / px).round()
			cells[i] = (int(q.y) + 8192) * 16384 + int(q.x) + 8192
		cells.sort()
		var pts := PackedVector2Array()
		var k := 0
		var m: int = cells.size()
		while k < m:
			var c0: int = cells[k]
			var c1: int = c0
			k += 1
			while k < m and cells[k] <= c1 + 1:
				c1 = cells[k]
				k += 1
			var y: float = float(c0 / 16384 - 8192)
			var p0 := Vector2(float(c0 % 16384 - 8192), y) * px
			var p2 := Vector2(float(c1 % 16384 - 8192) + 1.0, y + 1.0) * px
			pts.append_array(PackedVector2Array([p0, Vector2(p2.x, p0.y), p2, p0, p2, Vector2(p0.x, p2.y)]))
		out.append(pts)
	return out


## 四角准星快速写法（docs/443 §3）：格子、次序、颜色与下面逐格 r._px 的旧写法相同（每格 = batch_canvas.draw_rect 的 _quad 点序），
## 只是直接写进一个数组、一次 add_quads（原来每个准星 160 次 _px → draw_rect → 新建小数组）
static func _mark_fast(ci, cc: Vector2, h: float, px: float, dk: Color, lt: Color, mc: Color) -> void:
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
	ci.add_quads(pts, cls)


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
	var a: float = (1.0 if u < 0.6 else clampf(1.0 - (u - 0.6) / 0.4, 0.0, 1.0)) * r._edge().drop_a(it)
	lt.a = a
	var mc: Color = col
	mc.a = a
	var c: Vector2 = _pos(it)
	var sd: int = int(it.seed)
	if r.g.prof_on:   # --prof：立起层提示按形状计数（cun_<形状> × 1000）
		r.g.prof["cun_" + sh] = int(r.g.prof.get("cun_" + sh, 0)) + 1000
	match sh:
		"ring", "in", "burst":
			var n: int = int(it.n)
			var R0: float = float(it.r0) if sh != "in" else float(it.r)
			var R1: float = float(it.r) * (1.35 if sh != "in" else 0.25)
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
			if ci is RefCounted and bool(ci.get("active")) and not (r.g.opt_old & r.g.OPT_CUERING):
				_mark_fast(ci, cc, h, px, dk, lt, mc)   # docs/443 §3：同一组格子、同一次序，整组进批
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

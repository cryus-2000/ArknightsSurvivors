extends RefCounted
## 「萨米的意志」画面照原作改（docs/448 §11，旋钮 boss/will_canon，缺省 0 = 现状）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作它只有四样东西：黑根亮尖、斜着砸下来的冰凌；从四面窜来缠人的冰冻枝条（自然涌动）；绕身的寒风；蓝冰里的一双星星眼。
## 本作多出来的招都从这四样里长：雪震 = 脚下一圈圈窜出枝条，冰河 = 两股冰藤拧着往南爬、一簇簇蓝冰顶着藤走，鹿角 = 藤分叉，压迫 = 那双眼睛看过来。
## 小件烘在 fx/will/canon.png（tools/sami_will_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const Fill = preload("res://themes/sami/mech/warn_fill.gd")

const PX := 2.0

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"spear_l": [0, 0, 38, 78, 3],
	"spear_m": [114, 0, 30, 58, 3],
	"spear_s": [204, 0, 22, 40, 3],
	"chip": [270, 0, 10, 10, 8],
	"lump": [270, 10, 16, 12, 8],
	"eye": [398, 0, 35, 41, 4],
	"flare": [538, 0, 76, 7, 2],
	"stake": [0, 78, 44, 56, 6],
	"hit": [264, 78, 66, 52, 4],
	"vine_o": [0, 134, 24, 24, 32],
	"vine_b": [0, 158, 24, 24, 32],
	"twig": [0, 336, 32, 32, 16],
	"tip_o": [0, 182, 28, 28, 16],
	"tip_b": [0, 210, 28, 28, 16],
	"crys": [448, 182, 38, 34, 4],
	"root": [600, 182, 56, 50, 2],
	"sprout": [0, 238, 36, 58, 14],
	"mist": [504, 238, 40, 38, 6],
	"coil": [0, 296, 52, 40, 4],
	"coil_b": [208, 296, 52, 40, 1],
	"ring": [260, 296, 62, 32, 4],
	"gaze": [508, 296, 120, 32, 1],
	"coil_w": [628, 296, 52, 40, 1],
	"wind": [0, 368, 136, 40, 5],
	"wave": [0, 408, 60, 42, 12],
	"wave_e": [0, 450, 44, 42, 6],
	"felled": [264, 450, 46, 46, 9],
	"slide_head": [0, 496, 100, 60, 4],
	"slide_body": [400, 496, 100, 64, 2],
	"slide_tail": [600, 496, 100, 64, 1],
	"gust": [0, 560, 64, 64, 10],
}

const SIZE := Vector2(768, 624)

const STEP: Array[Vector2i] = [Vector2i(11, 0), Vector2i(10, 4), Vector2i(8, 8), Vector2i(4, 10), Vector2i(0, 11), Vector2i(-4, 10), Vector2i(-8, 8), Vector2i(-10, 4),
	Vector2i(-11, 0), Vector2i(-10, -4), Vector2i(-8, -8), Vector2i(-4, -10), Vector2i(0, -11), Vector2i(4, -10), Vector2i(8, -8), Vector2i(10, -4)]

const TIP := {   # 冰凌的尖在格子里哪一点
	"spear_l": [Vector2(30, 74), Vector2(27, 73), Vector2(32, 73)],
	"spear_m": [Vector2(23, 55), Vector2(21, 54), Vector2(25, 54)],
	"spear_s": [Vector2(16, 38), Vector2(15, 36), Vector2(17, 36)],
}

const TILT := [0.2967, 0.2269, 0.3665]   # 三种冰凌从竖直往右斜多少（17° / 13° / 21°），顺着自己的轴砸下来

const FALL := 0.36                       # 看得见到砸进雪里几秒

const DROP := 320.0                      # 从多远砸下来

const GLOW := Color(1.3, 1.3, 1.3)       # 自己发亮的（星星眼、冰爆）：抵掉场地压暗

const GOLD := Color(0.957, 0.753, 0.306)

const EYES := [Vector2(-26, -86), Vector2(14, -86)]   # 星星眼离脚下多远（脸朝右）：原骨骼里那块蓝冰哪个动作都不动，不用逐帧记

const RAMP := [Color8(255, 255, 255), Color8(224, 238, 252), Color8(168, 200, 236), Color8(88, 128, 186), Color8(42, 68, 120), Color8(12, 22, 50)]   # 弹：冰白 → 冷蓝 → 深根（216°，低饱和）

const WP := 10                           # 预警配色 mech_fx.WPAL[10]：深冷蓝实底、冰白边

const WARN_K := 0.5                      # 占半个屏幕的预警，实底压淡（12-09 木裂同例）

const WAVE_N := 32                       # 雪浪最多分几段

var g

var tx: Texture2D

var hits: Array = []       # 砸中的白爆 [落点, 出生 t]

var chips: Array = []      # 冰碴 / 雪块 [起点, 初速, 出生 t, 哪一件, 图号]

var mists: Array = []      # 雾 [脚下, 出生 t, 翻不翻, 往哪扑（可以没有）]

var surges: Array = []     # 自然涌动 {op, vines, p, t0, hit, off}

var groves: Array = []     # 冰藤环生 {l: [[位置, 第几圈, 随机数]…], c, t0, hit, seen}

var beams: Array = []      # 注视落下那一下的余光 [脚下, 长, 出生 t]

var glare: Array = []      # 这一帧的目光 [脚下, 长, 多亮, 时刻]，它身前那一段晚点画

var river := {}            # 冰藤蔓行 {t0, vines, top}

var wave := {}             # 雪浪 {t0, o, a, r, end, lv, l: [[朝向, 第几段, 出生 t, 随机数]…]}

var slides: Array = []     # 正在冲的雪崩 {x, n, s, spd, t0, i, hit}

var breath := {}           # 寒息 {t0, fill}

var fells: Array = []      # 倒下来的银凇 {p, a, t0, t1, stood, hit, h}

var sheet: Texture2D       # 大块预警的实底（warn_fill.gd）

var rope: Vine             # 本体脚下连到冰藤那一根

var rope_p := Vector2.INF

var rope_t := 0.0

var look_t := -9.0         # 星星眼上一次大亮

var wind_up := false       # 本体正要出手

var acted := -9.0          # 上一次大招出手

var kick_t := -9.0

var last_t := -1.0


## 一根藤：一节一节照 16 个方向拼，每节都落在像素格上；长到哪画到哪，整根一次提交
class Vine:
	var q: Vector2i                  # 长到哪（纹素）
	var d := 0                       # 朝哪个方向（22.5° 一格）
	var n := 0                       # 几节
	var thin := 9999                 # 从第几节起换细的
	var lush := 62                   # 一百节里几节岔出小枝
	var sd := 0
	var run := 0.0                   # 边追边长的藤：攒着的节数
	var at: Array[Vector2i] = []     # 每节的接头
	var dirs := PackedInt32Array()
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var it := PackedInt32Array()     # 枝杈（压在藤后面）
	var io := PackedInt32Array()     # 描边
	var ib := PackedInt32Array()     # 藤身
	var iw := PackedInt32Array()     # 积在藤上的雪
	var nt := PackedInt32Array([0])  # 长到第几节时有几个枝杈（下标数）
	var nw := PackedInt32Array([0])
	var idx := PackedInt32Array()    # 这一刻要画的
	var shown := 0

	func _init(a: Vector2, ang: float, s: int, th := 9999) -> void:
		q = Vector2i((a / PX).floor())
		d = posmod(roundi(ang * 8.0 / PI), 16)
		sd = s
		thin = th
		at.append(q)
		_quad("tip_o", 0, q, Color.WHITE)   # 头两块留给梢头，长到哪挪到哪
		_quad("tip_b", 0, q, Color.WHITE)

	func tip() -> Vector2:
		return Vector2(q) * PX

	func _quad(cell: String, i: int, tl: Vector2i, c: Color, flip := false) -> PackedInt32Array:
		var r: Array = CELLS[cell]
		var b: int = pts.size()
		var s := Vector2(r[2], r[3])
		var u := Vector2(r[0] + r[2] * i, r[1])
		for o in [Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]:
			pts.append((Vector2(tl) + o) * PX)
			uv.append((u + (Vector2(s.x - o.x, o.y) if flip else o)) / SIZE)
			col.append(c)
		return PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3])

	## 朝 to（世界坐标）长一节，一次最多拐 turn 格
	func step(to: Vector2, turn: int, c: Color) -> void:
		var t := to / PX
		var best := INF
		var nd := d
		for k in range(-turn, turn + 1):
			var j := posmod(d + k, 16)
			var m: float = (Vector2(q + STEP[j]) - t).length_squared()
			if m < best:
				best = m
				nd = j
		d = nd
		var e: Vector2i = q + STEP[d]
		var a: Vector2i = q if d < 8 else e   # 反方向是同一格，两头对调
		var s: Vector2i = STEP[d % 8]
		var tl := a + Vector2i(floori(s.x * 0.5), floori(s.y * 0.5)) - Vector2i(12, 12)
		var h: int = absi(hash(Vector2i(sd, n)))
		var i: int = (0 if n < thin else 16) + (h % 2) * 8 + d % 8
		io.append_array(_quad("vine_o", i, tl, c))
		ib.append_array(_quad("vine_b", i, tl, c))
		if n > 0 and h / 2 % 100 < lush:   # 小枝朝前斜着岔出去，两边轮着长；往回打卷的那一种 = 左右翻
			var k: int = 2 + h / 256 % 2
			if (n + sd) % 2 == 0:
				it.append_array(_quad("twig", posmod(d - k, 16), q - Vector2i(16, 16), c))
			else:
				it.append_array(_quad("twig", posmod(8 - d - k, 16), q - Vector2i(16, 16), c, true))
		if n > 0 and h / 4096 % 100 < 11:
			iw.append_array(_quad("lump", h / 65536 % 8, q - Vector2i(8, 9), c))
		nt.append(it.size())
		nw.append(iw.size())
		q = e
		n += 1
		at.append(q)
		dirs.append(d)

	## 画到第 k 节为止
	func show(k: int) -> void:
		k = clampi(k, 0, n)
		if k == shown:
			return
		shown = k
		if k == 0:
			idx.clear()
			return
		var dd: int = dirs[mini(k, n - 1)]
		var r: Array = CELLS.tip_o
		for i in 2:
			var u := Vector2(r[2] * dd, CELLS.tip_o[1] if i == 0 else CELLS.tip_b[1])
			var o := [Vector2.ZERO, Vector2(r[2], 0), Vector2(r[2], r[3]), Vector2(0, r[3])]
			for j in 4:
				pts[i * 4 + j] = (Vector2(at[k] - Vector2i(14, 14)) + o[j]) * PX
				uv[i * 4 + j] = (u + o[j]) / SIZE
				col[i * 4 + j] = col[col.size() - 1]
		idx = it.slice(0, nt[maxi(k - 2, 0)])
		idx.append_array(PackedInt32Array([0, 1, 2, 0, 2, 3]))
		idx.append_array(io.slice(0, k * 6))
		idx.append_array(ib.slice(0, k * 6))
		idx.append_array(PackedInt32Array([4, 5, 6, 4, 6, 7]))
		idx.append_array(iw.slice(0, nw[maxi(k - 3, 0)]))


func _init(game) -> void:
	g = game


func on() -> bool:
	if Bal.v("boss/will_canon", 0.0) <= 0.0:
		return false
	if tx == null:
		tx = load("res://themes/sami/fx/will/canon.png")
	return tx != null


## ---- 小工具
## 一格画到 p（foot = 格子里哪一点对准 p，按纹素）
func _spr(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false) -> void:
	var c: Array = CELLS[cell]
	var sz := Vector2(c[2], c[3])
	FD.blit(g.wcv, tx, Rect2(Vector2(c[0] + c[2] * i, c[1]), sz), (p / PX).floor() * PX, sz * PX, foot / sz, flip, mod)


## 从雪里往上冒：只露出上头 u（0–1）那么高，底边贴着地
func _rise(cell: String, i: int, p: Vector2, foot: Vector2, u: float, mod: Color, flip := false) -> void:
	var c: Array = CELLS[cell]
	var vis: float = floorf(foot.y * clampf(u, 0.0, 1.0))
	if u >= 1.0:
		vis = c[3]
	if vis < 1.0:
		return
	var tl: Vector2 = (p / PX).floor() - Vector2(foot.x, minf(vis, foot.y))
	g.wcv.draw_texture_rect_region(tx, Rect2(tl * PX, Vector2(-c[2] if flip else c[2], vis) * PX), Rect2(c[0] + c[2] * i, c[1], c[2], vis), mod)


func _lit(p: Vector2) -> Color:
	return Look.actor_mod(g, p) * Look.enemy_k()


func _h(p: Vector2) -> int:
	return absi(hash(Vector2i(int(p.x), int(p.y))))


func _put(v: Vine) -> void:
	if v.shown > 0:
		RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), v.idx, v.pts, v.col, v.uv, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 沿一条线长：线上的点要挨得密（20 像素上下）
func _walk(v: Vine, line: PackedVector2Array) -> void:
	var i := 0
	while v.n < 140:
		while i < line.size() and line[i].distance_to(v.tip()) < 28.0:
			i += 1
		if i >= line.size():
			return
		v.step(line[i], 3, _lit(v.tip()))


## 追着 to 长一节，东拐西拐地走；到跟前返回 false
func _chase(v: Vine, to: Vector2) -> bool:
	var dv: Vector2 = to - v.tip()
	var L: float = dv.length()
	if L < 24.0 or v.n >= 140:
		return false
	var u: float = float(v.n) + float(v.sd % 23)
	v.step(v.tip() + dv * minf(1.0, 60.0 / L) + dv.orthogonal() / L * (0.8 * sin(u * 0.37) + 0.75 * sin(u * 0.93 + 1.3)) * minf(52.0, L * 0.3), 2, _lit(v.tip()))
	return true


func _bits(fx, p: Vector2, n: int, cell: String, spd: float, up := 1.0) -> void:
	for i in n:
		if chips.size() >= 170:
			return
		var a: float = fx.rng.randf() * TAU
		chips.append([p, Vector2(cos(a) * spd * fx.rng.randf_range(0.35, 1.0), sin(a) * spd * 0.35 - up * fx.rng.randf_range(130.0, 280.0)), g.t, cell, fx.rng.randi() % 8])


## 藤断成几截：隔两节崩一片冰碴，再掉几块雪
func _snap_vine(fx, v: Vine) -> void:
	for i in range(1, v.shown, 3):
		_bits(fx, Vector2(v.at[i]) * PX, 1, "lump" if i % 4 == 0 else "chip", 60.0, 0.7)


## 冰凌砸进雪里就碎：白的硬爆、冰碴、雪块，留一团雾（原作【冰凌】）
func _land(fx, p: Vector2, small: bool) -> void:
	var many: bool = hits.size() >= 10   # 叹息那样一齐落几十根：每根都炸，但少崩几块，别让头几根把数占满
	if hits.size() < 80:
		hits.append([p, g.t])
	if mists.size() < 80:
		mists.append([p + Vector2(0, 4), g.t + 0.04, _h(p) % 2 == 0])
	_bits(fx, p, 1 if many else (4 if small else 6), "chip", 150.0)
	_bits(fx, p, 1 if many else (2 if small else 3), "lump", 90.0, 0.8)
	if g.t - kick_t > 0.05:
		kick_t = g.t
		g.world.kick(Vector2(0.3, 1.0), 1, 0.07)


func _mine(t: Dictionary) -> bool:
	return t.get("owner") is Dictionary and str(t.owner.get("type", "")) == "will"


## 预警是哪一种（will.gd 出招时写 wk；冰凌本来就带 ice_lance）
func _kind(t: Dictionary) -> String:
	return "lance" if str(t.get("skin0", t.get("skin", ""))) == "ice_lance" else str(t.get("wk", ""))


## ---- 预警开始 / 到点
func _watch(fx, w, e: Dictionary, now: float) -> void:
	var eye: Rect2 = w.view_rect(120.0)
	for t in g.warns:
		if not _mine(t):
			continue
		var k: String = _kind(t)
		if not t.done:
			if k == "surge" and not t.has("wc"):
				t["wc"] = true
				_surge_new(fx, e, t, now)
			elif k == "grove":
				if not t.has("wc"):
					t["wc"] = true
					_grove_new(t, now)
				groves.back().seen = now
			elif k == "fell" and not t.has("wc"):
				t["wc"] = true
				fells.append({"p": t.pos, "a": float(t.ang), "t0": now, "t1": now + float(t.dur) - float(t.t), "stood": t.get("stood", true), "hit": -1.0, "h": _h(t.pos)})
			continue
		if k == "" or t.get("fx_burst", false):
			continue
		t["fx_burst"] = true   # 这几种到点都由这里画，mech_fx 不再另爆
		match k:
			"lance", "stake":
				if eye.has_point(t.pos):
					_land(fx, t.pos, k == "stake")
				if t.get("crater", false):
					if fx.lcraters.size() >= 40:
						fx.lcraters.pop_front()
					fx.lcraters.append([t.pos, now])
			"surge":
				for s in surges:
					if s.op == str(t.op) and s.hit < 0.0:
						s.hit = now
			"grove":
				if not groves.is_empty():
					groves.back().hit = now
				look_t = now
			"antler":
				if t.get("wv") != null:
					_snap_vine(fx, t.wv)
			"gaze":
				beams.append([t.pos, float(t.len), now])
				look_t = now
			"wave", "breath":
				look_t = now
			"fell":
				for s in fells:
					if s.p == t.pos and s.hit < 0.0:
						s.hit = now
				var d := Vector2.from_angle(float(t.ang))   # 树只有七十来长，压起来的雪往前扑到判定尽头
				for j in 4:
					if mists.size() < 28:
						mists.append([t.pos + d * (66.0 + 22.0 * float(j)) + d.orthogonal() * (9.0 if j % 2 == 0 else -9.0) + Vector2(0, 14), now + 0.03 * float(j), j % 2 == 0, d * 110.0])


## 没单独画法的招（银凇抖雪、塌落、崩落）到点：落点上同一套冰碴、雪块和雾
func burst(fx, t: Dictionary) -> void:
	var pts: Array = [t.pos]
	var d := Vector2.from_angle(float(t.ang))
	if str(t.shape) == "circle":
		if float(t.r) > 30.0:
			for i in 4:
				pts.append(t.pos + Vector2(1.0, 0.0).rotated(TAU * (float(i) + 0.3) / 4.0) * Vector2(1.0, g.combat.GROUND_Y) * float(t.r) * 0.6)
	else:
		pts.clear()
		var x := 24.0
		while x < float(t.len) and pts.size() < 8:
			pts.append(t.pos + d * x)
			x += 56.0
	for p in pts:
		_bits(fx, p, 3, "chip", 140.0)
		_bits(fx, p, 2, "lump", 90.0, 0.8)
		if mists.size() < 28:
			mists.append([p + Vector2(0, 4), g.t + 0.02 * float(_h(p) % 4), _h(p) % 2 == 0])


## 预警怎么画（mech_fx._warn_final 先问这里）；返回 true = 这里画完了
func warn(fx, w, cv, t: Dictionary, k: float, sd: int) -> bool:
	match _kind(t):
		"surge", "river":
			return true   # 追过来的藤、顺着河道爬的藤自己就是预告（都不伤人）
		"antler":
			_antler(fx, w, cv, t, k)
			return true
		"gaze":   # 目光先淡淡落下来，越来越亮；两边毛边是判定
			t["mark_rim"] = false
			_lane(fx, w, cv, t, k, sd, float(t.wid))
			glare = [t.pos, float(t.len), 0.16 + 0.44 * k * k, g.t]
			_gaze(w, {}, glare)
			look_t = maxf(look_t, g.t - 0.2)
			return true
		"wave", "breath":   # 伤害由雪浪、寒风自己算，预警登记的是 0 伤害；画面照伤人的画
			if not t.has("wf") or absf(angle_difference(t.wf.ang, float(t.ang))) > 0.02:
				t["wf"] = Fill.new()
				t.wf.cone(t.pos, float(t.ang), float(t.half), float(t.r), sd)
			w.tb_flush()
			t.wf.put(cv, sheet, minf(1.0, k * 4.0), WARN_K * (0.45 + 0.35 * k))
			_edges(fx, cv, t, k, sd, func(sg: float, f: float, u: float) -> Vector2: return t.pos + Vector2.from_angle(float(t.ang) + sg * float(t.half) * f) * lerpf(70.0, float(t.r), u))
			return true
		"fell":   # 银凇的影子先倒下去，树再砸在影子上；不描敌方那圈方框
			t["mark_rim"] = false
			fx.wpal = WP
			fx._area_warn(w, cv, t, "line", k, sd, g.t, float(t.len))
			fx.wpal = 0
			return true
		"aval":
			_lane(fx, w, cv, t, k, sd, float(t.wid) + 6.0)   # 判定是整条道（will.gd _tick_aval 看 x0–x1），预警登记时两侧各缩了 6
			return true
	return false


## 大块预警的两条边：外头一道毛边是判定，往里收的那道亮边合拢 = 到点。at(哪边 ±1, 收到几成, 走到哪) = 边上那一点；
## 只画两条长边，不画横边（12-07：连成框不好看）
func _edges(fx, cv, t: Dictionary, k: float, sd: int, at: Callable) -> void:
	fx.wpal = WP
	var fl: bool = float(t.dur) - float(t.t) < 0.15 and int(g.t * 20.0) % 2 == 0
	var n := 16
	for j in 2:
		for sg in [-1.0, 1.0]:
			var pl := PackedVector2Array()
			for i in n + 1:
				var jt := Vector2(float(absi(hash(Vector2i(sd + int(sg) + j * 7, i))) % 7) - 3.0, float(absi(hash(Vector2i(sd + int(sg) + j * 7, i + 40))) % 5) - 2.0)
				pl.append(((at.call(sg, 1.0 if j == 0 else 1.0 - 0.85 * k, float(i) / float(n)) + jt) / PX).floor() * PX)
			if j == 1:
				cv.draw_polyline(pl, fx._wsh(), 5.0)
			cv.draw_polyline(pl, fx._wout(k, fl) if j == 0 else Color(fx._wedge(k, fl), 0.75 + 0.25 * k), 3.0)
	fx.wpal = 0


## 从北往南的一条宽道（雪崩、注视）：实底从北往南铺开，hw = 半宽
func _lane(fx, w, cv, t: Dictionary, k: float, sd: int, hw: float) -> void:
	var L: float = float(t.len)
	if not t.has("wf"):
		t["wf"] = Fill.new()
		t.wf.line(t.pos, float(t.ang), L, hw, sd)
	w.tb_flush()
	t.wf.put(cv, sheet, minf(1.0, k * 4.0), WARN_K * (0.45 + 0.35 * k))
	_edges(fx, cv, t, k, sd, func(sg: float, f: float, u: float) -> Vector2: return t.pos + Vector2(sg * hw * f, L * u))


## 鹿角：枝条贴着地从根往梢长，预警走到七成长满，到点整枝碎开。地上压暗的宽窄就是判定
func _antler(fx, w, cv, t: Dictionary, k: float) -> void:
	var d := Vector2.from_angle(float(t.ang))
	var L: float = float(t.len)
	var hw: float = float(t.wid)
	t["mark_rim"] = false   # 12-03 用户：一节节矩形框连成折线方框很难看，这招不描敌方红边
	fx._ensure_blobs()
	fx.wpal = WP
	var x := 0.0
	var i := 0
	while x <= L:   # 一团压一团，大小、左右都错开，边是毛的；最宽处就是判定
		var h: int = absi(hash(Vector2i(_h(t.pos), int(x))))
		var s: float = hw * (2.0 + 1.1 * float(h % 10) / 10.0)
		var q: Vector2 = t.pos + d * x + d.orthogonal() * (hw * 1.55 - s * 0.5) * (1.0 if i % 2 == 0 else -1.0) * (0.4 + 0.6 * float(h / 10 % 7) / 7.0)
		cv.draw_texture_rect(fx._wblob(h), Rect2(((q - Vector2(s, s) * 0.5) / PX).floor() * PX, Vector2(s, s)), false, Color(1, 1, 1, 0.6 + 0.4 * k))
		x += 13.0
		i += 1
	fx.wpal = 0
	if not t.has("wv"):
		var v := Vine.new(t.pos, float(t.ang), _h(t.pos + d * 50.0), 9 if L > 200.0 else (0 if t.get("cb") is Callable else 3))
		var line := PackedVector2Array()
		var n: int = int(L / 20.0)
		for j in n + 1:
			var u: float = float(j) / float(n)
			line.append(t.pos + d * L * u + d.orthogonal() * sin(u * PI * (2.0 if L > 200.0 else 1.0)) * (9.0 if v.sd % 2 == 0 else -9.0))
		_walk(v, line)
		t["wv"] = v
	w.tb_flush()
	t.wv.show(ceili(float(t.wv.n) * minf(1.0, k / 0.7)))
	_put(t.wv)


## 目光（注视）：从两只眼睛里落下来的冷光，往下越来越宽，落到地上就是判定那么宽。q = [脚下, 长, 多亮, 时刻]；
## e 空 = 只画地上那一段（压在单位底下），不空 = 只画从眼睛到地上那一段（压在它身前）
func _gaze(w, e: Dictionary, q: Array) -> void:
	var c: Array = CELLS.gaze
	var x: float = roundf(q[0].x / PX)
	var yg: float = roundf(q[0].y / PX) + 62.0   # 到这里已经和道一样宽
	if e.is_empty():
		var ye: float = roundf((q[0].y + q[1]) / PX)
		var y: float = yg
		while y < ye:
			var hh: float = minf(float(c[3]), ye - y)
			g.wcv.draw_texture_rect_region(tx, Rect2(Vector2(x - c[2] * 0.5, y) * PX, Vector2(c[2], hh) * PX), Rect2(c[0], c[1], c[2], hh), Color(1, 1, 1, q[2]))
			y += hh
		return
	var ey: Vector2 = ((_feet(e) + w._eoff(e) + Vector2(signf(float(e.fx) + 0.01) * (EYES[0].x + EYES[1].x) * 0.5, EYES[0].y)) / PX).round()
	var n: int = int((yg - ey.y) / 2.0)
	for i in n:
		var u: float = (float(i) + 0.5) / float(n)
		var ww: float = roundf(lerpf(24.0, float(c[2]), u) * 0.5) * 2.0
		g.wcv.draw_texture_rect_region(tx, Rect2(Vector2(roundf(lerpf(ey.x, x, u)) - ww * 0.5, yg - 2.0 * float(n - i)) * PX, Vector2(ww, 2.0) * PX), Rect2(c[0], c[1] + (i % 16) * 2, c[2], 2.0), Color(1, 1, 1, q[2] * (0.85 + 0.15 * u)))


## ---- 自然涌动：藤从场外窜过来，缠住那名队友；挣开（或时候到）就断
func _surge_new(fx, e: Dictionary, t: Dictionary, now: float) -> void:
	var c: Vector2 = g.bai.boss("will").center(e)
	var m: Vector2 = t.pos - c
	var h: int = _h(t.pos)
	var vs: Array = []
	for i in 3:
		var a: float = TAU * (float(i) + float((h >> (i * 5)) % 32) / 70.0) / 3.0 + float(h % 628) / 100.0
		var d := Vector2.from_angle(a)
		var b: float = m.dot(d)
		var far: float = -b + sqrt(maxf(0.0, b * b - m.length_squared() + 720.0 * 720.0))   # 离场心 720 的地方起步，根总在画面外
		vs.append(Vine.new(t.pos + d * far, a + PI, h + i * 7, int(far / 22.0 * 0.6)))
	surges.append({"op": str(t.get("op", "")), "vines": vs, "p": t.pos, "t1": now + float(t.dur) - float(t.t), "hit": -1.0, "off": -1.0})
	for i in 7:   # 出手那一下本体脚下先窜一圈枝条
		var a2: float = TAU * (float(i) + 0.5) / 7.0
		var q: Vector2 = _feet(e) + Vector2(cos(a2) * 92.0, sin(a2) * 34.0 - 6.0)
		groves.append({"l": [[q, 0, _h(q)]], "t0": now, "hit": now + 0.03 * float(i % 3), "seen": now})
	look_t = now


func _surge(fx, e: Dictionary, now: float, dt: float) -> void:
	var keep: Array = []
	var held: Array = e.get("surge_ops", [])
	for s in surges:
		var o = g.squad.get_op(s.op)
		if o != null and o.pos != Vector2.INF:
			s.p = o.pos
		if s.off < 0.0 and (e.is_empty() or (s.hit >= 0.0 and not s.op in held and now > s.hit + 0.05) or (s.hit < 0.0 and now > s.t1 + 0.3)):
			s.off = now
			for v in s.vines:
				_snap_vine(fx, v)
			if s.hit >= 0.0:
				_bits(fx, s.p, 8, "chip", 160.0)
				_bits(fx, s.p, 4, "lump", 100.0)
		if s.off >= 0.0:
			if now < s.off + 0.3:
				keep.append(s)
			continue
		keep.append(s)
		var rem: float = maxf(0.06, s.t1 - now)
		for v in s.vines:
			var L: float = v.tip().distance_to(s.p)
			if s.hit < 0.0 or L > 60.0:   # 缠上以后人就不动了，够得着就不再长
				v.run = minf(v.run + dt * L * 1.18 / (22.0 * rem), 12.0)
				while v.run >= 1.0 and _chase(v, s.p):
					v.run -= 1.0
			v.show(v.n)
			_put(v)
	surges = keep


## 缠在腿上：back = 绕到身后的那半圈和一圈描金（要冲过去的东西都描金，docs/401 §16），front = 身前的
func _coils(fx, now: float, front: bool) -> void:
	for s in surges:
		if s.hit < 0.0:
			continue
		var p: Vector2 = s.p + Vector2(0, 8)
		var m := _lit(s.p)
		var age: float = now - s.hit
		if front and age < 0.24:
			_spr("ring", int(age / 0.06), p, Vector2(31, 17), GLOW)
		if s.off >= 0.0:
			if front and now < s.off + 0.12:
				_spr("coil", 3, p, Vector2(26, 31), m)
			continue
		var i: int = mini(int(age / 0.07), 2)
		if front:
			_spr("coil", i, p, Vector2(26, 31), m)
			continue
		if i == 2:
			var hb: float = fx._beat(now)
			for o in ([Vector2.ZERO] if hb < 0.35 else [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]):
				_spr("coil_w", 0, p + o, Vector2(26, 31), Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb)))
		_spr("coil_b", 0, p, Vector2(26, 31), m)


## ---- 冰藤环生（雪震）：预警里一圈圈冒出短梢，到点一齐窜高，再碎掉
func _grove_new(t: Dictionary, now: float) -> void:
	var gy: float = g.combat.GROUND_Y
	var sd: int = _h(t.pos)
	var r: float = float(t.r)
	var dur: float = float(t.dur) - float(t.t)
	var l: Array = []
	for j in 3:
		var n: int = [6, 10, 14][j]
		for i in n:
			var h: int = absi(hash(Vector2i(sd + j * 31, i)))
			var a: float = TAU * (float(i) + float(h % 50) / 100.0 + 0.37 * float(j)) / float(n)
			l.append([t.pos + Vector2(cos(a), sin(a) * gy) * (r * [0.32, 0.6, 0.87][j] + float(h / 50 % 21) - 10.0), now + dur * (0.12 + 0.2 * float(j)) + 0.03 * float(h % 7), h])
	l.sort_custom(func(a, b): return a[0].y < b[0].y)
	groves.append({"l": l, "hit": -1.0, "seen": now})


func _grove(fx, now: float, front: bool) -> void:
	for s in groves:
		var age: float = now - s.hit if s.hit >= 0.0 else -1.0
		for it in s.l:
			var p: Vector2 = it[0]
			if (p.y > g.ppos.y + 4.0) != front or (age < 0.0 and now < float(it[1])):
				continue
			var h: int = it[2]
			var u: float = age - 0.02 * float(h % 4)
			var f: int = 0
			if u >= 0.46:
				if u < 0.56:
					_spr("sprout", 12 + h % 2, p, Vector2(18, 53), _lit(p), h % 3 == 0)
				continue
			elif u >= 0.1:
				f = 3
			elif u >= 0.05:
				f = 2
			elif u >= 0.0:
				f = 1
			_spr("sprout", h % 3 * 4 + f, p, Vector2(18, 53), _lit(p), h % 5 < 2)
	if front:
		return
	var keep: Array = []
	for s in groves:
		var age: float = now - s.hit
		if s.hit < 0.0 and now - s.seen > 0.1 or s.hit >= 0.0 and age > 0.66:
			continue
		if s.hit >= 0.0 and age > 0.44 and not s.has("brk"):
			s["brk"] = true
			for it in s.l:
				_bits(fx, it[0], 2, "chip", 80.0, 0.8)
		keep.append(s)
	groves = keep


## ---- 冰藤蔓行（冰河）：两股藤宽松地拧着顺河道往南爬，一股从本体脚下弯过来，一股在河头破雪而出；伤人的那几段由一簇簇蓝冰顶出来，跟着走
func _river(fx, e: Dictionary, now: float) -> void:
	var rv = e.get("river")
	if not (rv is Dictionary):
		if not river.is_empty():
			for v in river.vines:
				_snap_vine(fx, v)
			river = {}
		return
	if river.get("t0", -1.0) != float(rv.t0):
		var vs: Array = []
		var from: Vector2 = _feet(e) + Vector2(0, -8)
		var top: Vector2 = rv.pts[0]
		for j in 2:
			var line := PackedVector2Array()
			var s := 0.0
			for i in rv.pts.size() - 1:
				var a: Vector2 = rv.pts[i]
				var d: Vector2 = (rv.pts[i + 1] as Vector2) - a
				for u in 3:
					line.append(a + d * float(u) / 3.0 + d.orthogonal().normalized() * lerpf(7.0, 27.0, minf(1.0, s / 220.0)) * sin(s / 62.0 + 0.6 + PI * float(j)))
					s += d.length() / 3.0
			if j == 0 and absf(from.x - top.x) > 90.0:   # 从本体脚下弯过来，汇进第四段
				var to: Vector2 = line[9]
				var c := Vector2(lerpf(from.x, to.x, 0.8), from.y + 24.0)
				var n: int = int((from.distance_to(c) + c.distance_to(to)) / 20.0)
				var arc := PackedVector2Array()
				for i in n:
					var u: float = float(i) / float(n)
					arc.append(from.lerp(c, u).lerp(c.lerp(to, u), u) + Vector2(0, 7.0 * sin(u * float(n) * 0.6)))
				arc.append_array(line.slice(9))
				line = arc
			var v := Vine.new(line[0], (line[1] - line[0]).angle(), int(top.x) + j * 13)
			v.lush = 38
			_walk(v, line)
			vs.append(v)
		river = {"t0": float(rv.t0), "vines": vs, "top": vs[1].at[0]}
		for k in 3:
			mists.append([top + Vector2(-26.0 + 26.0 * float(k), 8.0), now + 0.05 * float(k), k % 2 == 0])
	var k: float = clampf((now - (float(rv.t0) - 1.2)) / 1.1, 0.0, 1.0)
	for v in river.vines:
		v.show(ceili(float(v.n) * k))
		_put(v)
	var r: Vector2 = Vector2(river.top) * PX   # 河头：两截短梢和一堆雪，盖住藤的断口
	_spr("sprout", 8, r + Vector2(-13, 7), Vector2(18, 53), _lit(r), true)
	_spr("sprout", 4, r + Vector2(9, 11), Vector2(18, 53), _lit(r))


func _crys(e: Dictionary, front: bool) -> void:
	var rv = e.get("river")
	if not (rv is Dictionary):
		return
	var pts: Array = rv.pts
	for b in rv.blocks:
		if not b.has("pos"):
			continue
		var s: float = float(b.s) * 2.0   # 半段一簇
		for j in range(int(s) - 1, int(s) + 3):
			if j < 0 or j / 2 >= pts.size() - 1:
				continue
			var x: float = s - float(j)   # 冰头过去多远（负 = 还没到）
			var u: float = smoothstep(-1.1, -0.35, x) * (1.0 - smoothstep(0.5, 1.5, x))
			var p: Vector2 = (pts[j / 2] as Vector2).lerp(pts[j / 2 + 1], 0.5 * float(j % 2))
			var h: int = _h(p)
			p += Vector2(float(h % 13) - 6.0, 6.0)
			if u > 0.08 and (p.y > g.ppos.y + 4.0) == front:
				_rise("crys", h / 13 % 4, p, Vector2(19, 30), u, _lit(p))


## ---- 雪浪：枝条在雪底下往前拱，把雪掀成一道弧着往外推的浪。浪脚就是判定的前沿（will.gd _swave_front，按直线距离算，不压扁）
func _wave_add(i: int, born: float) -> void:
	var b: float = float(wave.a) + lerpf(-PI / 6.0, PI / 6.0, float(i) / float(WAVE_N))
	wave.l.append([Vector2.from_angle(b), i, born, absi(hash(Vector2i(int(float(wave.t0) * 60.0), i)))])


func _wave_tick(fx, e: Dictionary, now: float, dt: float) -> void:
	var sw = e.get("swave")
	if sw is Dictionary and float(sw.t0) != float(wave.get("t0", -1.0)):
		wave = {"t0": float(sw.t0), "o": sw.o, "a": float(sw.a), "r": 40.0, "end": -1.0, "lv": 1, "l": []}
		_wave_add(0, now)
		_wave_add(WAVE_N, now)
	if wave.is_empty():
		return
	if wave.end >= 0.0:
		if now > wave.end + 0.22:
			wave = {}
		return
	if not (sw is Dictionary):   # 推到头，塌下去
		wave.end = now
		for q in wave.l:
			var p: Vector2 = wave.o + q[0] * float(wave.r)
			_bits(fx, p + Vector2(0, -14), 3, "lump", 110.0, 0.7)
			if int(q[3]) % 2 == 0 and mists.size() < 28:
				mists.append([p + Vector2(0, 6), now + 0.02 * float(int(q[3]) % 5), int(q[3]) % 3 == 0])
		return
	wave.r = 40.0 + (now - float(wave.t0)) * 150.0
	var gap: float = lerpf(66.0, 36.0, absf(cos(float(wave.a))))   # 横着推的时候一段叠一段，要排得密些
	while int(wave.lv) < WAVE_N and float(wave.r) * PI / 3.0 / float(wave.lv) > gap:   # 撑得太开，两段之间再拱出一段
		var st: int = WAVE_N / int(wave.lv) / 2
		for i in range(st, WAVE_N, st * 2):
			_wave_add(i, now)
		wave.lv *= 2
		wave.l.sort_custom(func(a, b): return a[0].y < b[0].y)
	var n: int = wave.l.size()
	if fx.rng.randf() < dt * 26.0:
		_bits(fx, wave.o + wave.l[fx.rng.randi() % n][0] * (float(wave.r) + 4.0) + Vector2(0, -20), 1, "lump", 120.0, 0.6)
	if fx.rng.randf() < dt * 9.0 and mists.size() < 28:
		mists.append([wave.o + wave.l[fx.rng.randi() % n][0] * maxf(10.0, float(wave.r) - 34.0), now, fx.rng.randf() < 0.5])


func _wave(now: float, front: bool) -> void:
	if wave.is_empty():
		return
	var c: float = cos(float(wave.a))
	for q in wave.l:
		var h: int = q[3]
		var p: Vector2 = wave.o + q[0] * (float(wave.r) + 8.0) + Vector2(float(h % 9) - 4.0, float(h / 9 % 5) - 2.0)
		if (p.y > g.ppos.y + 4.0) != front:
			continue
		var u: float = 1.0 - (now - float(wave.end)) / 0.22 if wave.end >= 0.0 else clampf((now - float(q[2])) / 0.16, 0.25, 1.0)
		var f: int = (int(now * 9.0) + h) % 3
		var m := _lit(p)
		if q[1] == 0 or q[1] == WAVE_N:
			_rise("wave_e", h % 2 * 3 + f, p, Vector2(22, 36), u, m, q[0].x > c)
			continue
		if h % 3 == 0 and u >= 1.0:   # 顶着雪走的枝条，从浪背后伸出头来
			_spr("sprout", h / 3 % 3 * 4 + 1 + (int(now * 5.0) + h) % 2, p + Vector2(float(h % 37) - 18.0, -8.0), Vector2(18, 53), m, h % 2 == 0)
		_rise("wave", h % 4 * 3 + f, p, Vector2(30, 36), u, m, h / 4 % 2 == 0)


## ---- 雪崩：一整股雪顺着道冲到南边。浪头脚下 = 判定的前沿，身后拖着 380 像素的身子；地上的刨痕还是 mech_fx._aval_lane 画
func _slide_tick(fx, e: Dictionary, now: float, dt: float) -> void:
	var av = e.get("aval")
	if av is Dictionary:
		for i in av.lanes.size():
			var ln: Dictionary = av.lanes[i]
			if now >= float(ln.t0) and not ln.has("wc"):
				ln["wc"] = true
				slides.append({"x": (float(ln.x0) + float(ln.x1)) * 0.5, "n": float(av.n), "s": float(av.s), "spd": float(av.spd), "t0": float(ln.t0), "i": i, "hit": false})
				for j in 3:
					mists.append([Vector2(float(ln.x0) + 30.0 + 56.0 * float(j), float(av.n) + 26.0), now, j % 2 == 0])
	var keep: Array = []
	for q in slides:
		var fy: float = q.n + (now - q.t0) * q.spd + 14.0
		if fy - 474.0 > q.s:
			continue
		keep.append(q)
		if fy >= q.s and not q.hit:   # 冲到南边，浪头拍碎
			q.hit = true
			for j in 6:
				_bits(fx, Vector2(q.x - 70.0 + 28.0 * float(j), q.s - 16.0), 3, "lump", 130.0, 0.9)
				if j % 2 == 0 and mists.size() < 28:
					mists.append([Vector2(q.x - 56.0 + 28.0 * float(j), q.s + 6.0), now + 0.03 * float(j), j % 4 == 0])
		elif not q.hit and fx.rng.randf() < dt * 30.0:
			_bits(fx, Vector2(q.x + fx.rng.randf_range(-78.0, 78.0), fy - 20.0), 1, "lump", 150.0, 0.7)
	slides = keep


## 上下能接的一段，只露出 y0–y1 之间的
func _strip(cell: String, i: int, x: float, y: float, y0: float, y1: float, flip: bool, mod: Color) -> void:
	var c: Array = CELLS[cell]
	var a: float = maxf(y, floorf(y0 / PX) * PX)
	var b: float = minf(y + c[3] * PX, floorf(y1 / PX) * PX)
	if b > a:
		g.wcv.draw_texture_rect_region(tx, Rect2(floorf(x / PX - c[2] * 0.5) * PX, a, (-c[2] if flip else c[2]) * PX, b - a), Rect2(c[0] + c[2] * i, c[1] + (a - y) / PX, c[2], (b - a) / PX), mod)


func _slide(now: float, front: bool) -> void:
	for q in slides:
		var fy: float = floorf((q.n + (now - q.t0) * q.spd + 14.0) / PX) * PX
		var top: float = fy - 104.0   # 浪头那格的上沿
		var fl: bool = q.i % 2 == 1
		var m := _lit(Vector2(q.x, clampf(fy, q.n, q.s)))
		if (minf(fy, q.s) > g.ppos.y + 4.0) == front and not q.hit:
			_strip("slide_head", (int(now * 12.0) + q.i) % 4, q.x, top, q.n, q.s + 16.0, fl, m)
		if not front:
			_strip("slide_body", q.i % 2, q.x, top - 128.0, q.n, q.s, fl, m)
			_strip("slide_body", 1 - q.i % 2, q.x, top - 256.0, q.n, q.s, fl, m)
			_strip("slide_tail", 0, q.x, top - 384.0, q.n, q.s, fl, m)


## ---- 寒息：本体呼出来的寒风，一阵一阵贴着地往外刮，越刮越宽；地上压暗的就是正在伤人的范围
func _breath(fx, w, e: Dictionary, now: float, front: bool) -> void:
	var br = e.get("breath")
	if not (br is Dictionary) or now < float(br.t0) or now > float(br.t0) + 3.0:
		if not front:
			breath = {}
		return
	if breath.get("t0", -1.0) != float(br.t0):
		breath = {"t0": float(br.t0), "fill": Fill.new()}
		breath.fill.cone(e.pos, float(br.a), deg_to_rad(50.0), 600.0, _h(e.pos), true)
	var el: float = now - float(br.t0)
	var half: float = deg_to_rad(lerpf(30.0, 50.0, el / 3.0))
	var al: float = minf(minf(el / 0.15, 1.0), (3.0 - el) / 0.3)
	var cv = g.wcv
	if not front:   # 成团的寒气：一口一口从本体往外涌，越远越宽越淡（柔边长条雾，同暴风雪的白雾带）
		w.tb_flush()
		breath.fill.put(cv, sheet, half, 0.3 * al)
		var gt: Texture2D = fx._glow_tex()
		for i in 28:
			var h1: int = absi(hash(Vector2i(i, 131)))
			var u1: float = el * (0.7 + 0.25 * float(h1 % 10) / 10.0) + float(i) / 28.0
			var x1: float = fmod(u1, 1.0)
			if u1 < 1.0 and x1 > el * 2.6:   # 刚开始吹：风头还没到那么远
				continue
			var h2: int = absi(hash(Vector2i(i, int(u1) + 50)))
			var a1: float = float(br.a) + half * (float(h2 % 200) / 100.0 - 1.0) * 0.8
			var ln: float = lerpf(150.0, 340.0, x1)
			var hh: float = lerpf(64.0, 150.0, x1)
			cv.draw_set_transform(((e.pos + Vector2.from_angle(a1) * (50.0 + 500.0 * x1)) / PX).round() * PX, a1, Vector2.ONE)
			cv.draw_texture_rect(gt, Rect2(-ln * 0.5, -hh * 0.5, ln, hh), false, Color(0.88, 0.93, 1.0, 0.62 * al * minf(1.0, x1 * 8.0) * minf(1.0, (1.0 - x1) * 1.6)))
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 40:   # 风里的密雪；每三片有一片贴着两边吹，判定到哪看得出来
		var h0: int = absi(hash(Vector2i(i, 77)))
		var u: float = el * (1.05 + 0.4 * float(h0 % 10) / 10.0) + float(i) / 40.0
		var x: float = fmod(u, 1.0)
		if (i % 3 == 0) != front or u < 1.0 and x > el * 3.2:
			continue
		var h: int = absi(hash(Vector2i(i, int(u))))
		var s: float = float(h % 200) / 100.0 - 1.0
		if i % 3 == 1:
			s = 0.93 if h % 2 == 0 else -0.93
		var a: float = float(br.a) + half * s * 0.97
		_gust(e.pos + Vector2.from_angle(a) * (70.0 + 520.0 * x), a, h / 200 % 2, Color(1, 1, 1, al * minf(1.0, (1.0 - x) * 5.0)))


## 一阵白风：烘了五个方向，其余左右上下翻
func _gust(p: Vector2, a: float, v: int, mod: Color) -> void:
	var d := Vector2.from_angle(a)
	var c: Array = CELLS.gust
	var sz := Vector2(c[2], c[3]) * PX
	var k: int = clampi(roundi(atan2(absf(d.y), absf(d.x)) / (PI / 8.0)), 0, 4)
	g.wcv.draw_texture_rect_region(tx, Rect2(((p - sz * 0.5) / PX).floor() * PX, Vector2(sz.x if d.x >= 0.0 else -sz.x, sz.y if d.y >= 0.0 else -sz.y)), Rect2(c[0] + c[2] * (k + 5 * v), c[1], c[2], c[3]), mod)


## ---- 崩落：银凇先被压得一晃一晃地歪过去，最后 0.2 秒整棵砸下来，在雪里躺一下再碎。已经碎了的那棵先从雪里顶出来
func _fells(fx, now: float, front: bool) -> void:
	var c: Array = CELLS.felled
	for s in fells:
		if (s.p.y > g.ppos.y + 4.0) != front:
			continue
		var dx: float = cos(s.a)
		var fl: bool = dx < 0.0
		var end: int = clampi(roundi((atan2(sin(s.a), absf(dx)) + PI * 0.5) / (PI / 8.0)), 0, 8)
		var m := _lit(s.p)
		var foot: Vector2 = s.p + Vector2(0, -14)   # 树身的根（雪堆顶上）
		var rem: float = s.t1 - now
		var i := end
		if s.hit < 0.0 and rem > 0.2:
			var u: float = 1.0 if s.stood else clampf((now - s.t0) / 0.22, 0.0, 1.0)
			var k: float = clampf(1.0 - (rem - 0.2) / 0.8, 0.0, 1.0)
			var lean: float = 7.0 * k * k + (float(int(now * 24.0 + float(s.h)) % 2) if k > 0.45 else 0.0)
			for j in 7:   # 一层一层往旁边错开：越靠树尖歪得越多
				var y: float = 5.0 + 5.0 * float(j)
				if y >= 5.0 + 36.0 * (1.0 - u):
					var off: float = roundf(lean * pow(1.0 - (float(j) + 0.5) / 7.0, 1.5)) * (-1.0 if fl else 1.0)
					g.wcv.draw_texture_rect_region(tx, Rect2(((foot / PX).floor() + Vector2(off - 23.0, y - 40.0 + 36.0 * (1.0 - u))) * PX, Vector2(-c[2] if fl else c[2], 5.0) * PX), Rect2(c[0], c[1] + y, c[2], 5.0), m)
			continue
		if s.hit < 0.0:
			var u: float = clampf(1.0 - rem / 0.2, 0.0, 1.0)
			i = roundi(float(end) * u * u)
		elif now - s.hit > 0.3:
			continue
		var a: float = -PI * 0.5 + PI / 8.0 * float(i)
		_spr("felled", i, foot + Vector2(cos(a) * (-1.0 if fl else 1.0), sin(a)) * 34.0, Vector2(23, 23), m, fl)
	if front:
		return
	var keep: Array = []
	for s in fells:
		if s.hit < 0.0 and now > s.t1 + 0.2:
			continue
		if s.hit >= 0.0 and now > s.hit + 0.3:
			_break_tree(fx, s, now)
			continue
		keep.append(s)
	fells = keep


## 躺着的树碎成树块：拿现成那套碎块图里大的几块，按倒下的方向摆好，各自弹开；树身上罩一团雪
func _break_tree(fx, s: Dictionary, now: float) -> void:
	var meta: Dictionary = fx._wchunks("rime")
	var d := Vector2.from_angle(s.a)
	var nv := d.orthogonal() * (-1.0 if d.x < 0.0 else 1.0)
	for i in [0, 3, 4, 7, 10]:
		var q: Dictionary = meta.chunks[i]
		var t: Texture2D = fx._wt(str(q.file).get_basename())
		var u: float = 34.0 - float(q.y) - float(t.get_height()) * 0.5      # 离树根多高
		var v: float = float(q.x) + float(t.get_width()) * 0.5 - 12.0
		var p: Vector2 = s.p + Vector2(0, -14) + (d * u + nv * v) * PX
		fx.shards.append([t, p, d * (u - 16.0) * 6.0 + nv * signf(v + 0.1) * fx.rng.randf_range(50.0, 110.0) + Vector2(0, -fx.rng.randf_range(110.0, 190.0)), now, fx.rng.randf_range(0.26, 0.36), fx.rng.randf_range(-5.0, 5.0), p.y + fx.rng.randf_range(4.0, 14.0), 1.0])
	for j in 2:
		if mists.size() < 28:
			mists.append([s.p + Vector2(0, -2) + d * (20.0 + 34.0 * float(j)), now - 0.09 + 0.04 * float(j), j == 0])


## ---- 冰桩（冰凌林）
func _stakes(fx, e: Dictionary, now: float, front: bool) -> void:
	for o in e.get("obst", []):
		if str(o.get("kind", "")) == "pillar" or float(o.r) > 18.0 or (o.pos.y > g.ppos.y + 4.0) != front:
			continue
		if not o.has("fx_t0"):
			o["fx_t0"] = now   # 落影（mech_fx._will_lightpass）照它算
		if float(o.until) - now < 0.06:
			if not o.get("fx_shat", false):
				o["fx_shat"] = true
				_bits(fx, o.pos, 7, "chip", 130.0)
				_bits(fx, o.pos, 3, "lump", 80.0, 0.8)
				mists.append([o.pos + Vector2(0, 4), now, _h(o.pos) % 2 == 0])
			continue
		_spr("stake", _h(o.pos) % 6, o.pos + Vector2(0, 4), Vector2(22, 50), _lit(o.pos))


## ---- 本体
func _feet(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, float(e.r) * 0.8 + 6.0)


## 冰甲 = 绕身的寒风（换掉八边形冰壳）：身前的贴着雪堆绕（不横在眼睛底下），身后的只露出两边；半血后加倍、更快；银凇砸碎的破绽里没有风
func _wind(e: Dictionary, now: float, front: bool) -> void:
	if float(e.get("tree_vuln", 0.0)) > now or e.get("coma", false):
		return
	var low: bool = float(e.hp) <= float(e.maxhp) * 0.5
	var c: Array = CELLS.wind
	var sz := Vector2(c[2], c[3]) * PX
	var p: Vector2 = _feet(e)
	for i in (2 if low else 1):
		var f: int = int(now * (15.0 if low else 9.0) + float(i) * 2.7 + (0.0 if front else 1.4)) % 5
		var y: float = ([-52.0, -78.0] if front else [-126.0, -164.0])[i]   # 弧顶（两头）离脚下多高；身后的上下翻，中间拱过去
		var tl: Vector2 = ((p + Vector2(-sz.x * 0.5, y)) / PX).floor() * PX
		var fl: float = 1.0 if (i % 2 == 0) == front else -1.0
		g.wcv.draw_texture_rect_region(tx, Rect2(tl, Vector2(sz.x * fl, sz.y if front else -sz.y)), Rect2(c[0] + c[2] * f, c[1], c[2], c[3]), Color(1, 1, 1, 1.0 if front else 0.75))


## 星星眼：平时亮着、偶尔闪一下；要出手时渐渐亮起来，出手那一刻大亮，两颗之间拉一道光
func _eyes(w, e: Dictionary, now: float) -> void:
	if e.get("coma", false):
		return
	var a: float = now - look_t
	var i: int = 3 if a < 0.12 else (2 if a < 0.5 or wind_up or fmod(now, 3.1) < 0.1 else 1)
	if i > 1:
		_spr("flare", i - 2, _feet(e) + w._eoff(e) + Vector2(signf(float(e.fx) + 0.01) * (EYES[0].x + EYES[1].x) * 0.5, EYES[0].y), Vector2(38, 3), GLOW)
	for o in EYES:
		_spr("eye", i, _feet(e) + w._eoff(e) + Vector2(o.x if float(e.fx) >= 0.0 else -o.x, o.y), Vector2(17, 20), GLOW)


## 看本体这一刻在做什么动作（will.gd 点的名）：大招出手那一下眼睛大亮，身上的雪抖下来
func _acts(fx, e: Dictionary, now: float) -> void:
	wind_up = false
	var l: Array = e.get("pose_q", [])
	if e.get("sfx_pose") is Dictionary:
		l = l + [e.sfx_pose]
	for sp in l:
		var act: String = str(sp.get("act", ""))
		if act == "":
			continue
		var rel: float = float(sp.rel)
		if rel > now:
			wind_up = wind_up or rel - now < 0.6
		elif rel > acted and now - rel < 0.2:
			acted = rel
			look_t = rel
			var p: Vector2 = _feet(e)
			for k in (9 if act == "sigh" else 5):
				_bits(fx, p + Vector2((float(k) / (8.0 if act == "sigh" else 4.0) - 0.5) * 170.0, -96.0 + absf(float(k) / (8.0 if act == "sigh" else 4.0) - 0.5) * 130.0), 1, "lump", 70.0, 0.35)
			if act == "sigh":
				for q in [Vector2(-92, 2), Vector2(88, 4)]:
					mists.append([p + q, now, q.x < 0.0])


## 砸断的冰藤（破绽里可以打的那一截）：从本体脚下贴地爬过来，拱出雪面，断口朝人；描金 + 心跳 = 去打它，挨打白闪
func _rope(fx, e: Dictionary, now: float) -> void:
	var o = e.get("ice_root")
	if not (o is Dictionary) or o.dead:
		if rope != null:
			_snap_vine(fx, rope)
			_bits(fx, rope_p, 8, "chip", 150.0)
			rope = null
		return
	if rope == null or rope_p != o.root_p:
		rope_p = o.root_p
		rope_t = now
		var a: Vector2 = _feet(e)
		var d: Vector2 = rope_p + Vector2(0, -14) - a
		var line := PackedVector2Array()
		var n: int = maxi(2, int(d.length() / 20.0))
		for i in n + 1:
			var u: float = float(i) / float(n)
			line.append(a + d * u + d.orthogonal().normalized() * sin(u * TAU) * minf(34.0, d.length() * 0.12))
		rope = Vine.new(a, (line[1] - line[0]).angle(), _h(rope_p))
		_walk(rope, line)
	rope.show(ceili(float(rope.n) * clampf((now - rope_t) / 0.22, 0.0, 1.0)))
	_put(rope)


func _root(fx, e: Dictionary, now: float) -> void:
	var o = e.get("ice_root")
	if rope == null or not (o is Dictionary):
		return
	var up: float = clampf((now - rope_t - 0.18) / 0.1, 0.0, 1.0)
	if up <= 0.0:
		return
	var hb: float = fx._beat(now)
	var hurt: bool = now - float(o.get("hurt_t", -9.0)) < 0.08
	if up >= 1.0:
		var gc := Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb))
		for q in ([Vector2.ZERO] if hb < 0.35 else [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]):
			_spr("root", 1, rope_p + q, Vector2(28, 44), gc)
	_rise("root", 1 if hurt else 0, rope_p, Vector2(28, 44), up, Color.WHITE if hurt else _lit(rope_p))


## ---- 空中：砸下来的冰凌
func _spears() -> void:
	for t in g.warns:
		if t.done or not _mine(t):
			continue
		var k: String = _kind(t)
		var rem: float = float(t.dur) - float(t.t)
		if rem >= FALL or k != "lance" and k != "stake":
			continue
		var h: int = _h(t.pos)
		var cell: String = "spear_s" if h % 2 == 0 else "spear_m"
		if k == "lance" and h % 8 == 0:
			cell = "spear_l"   # 大的一行里偶尔一根
		var i: int = h / 8 % 3
		var f: float = 1.0 - rem / FALL
		_spr(cell, i, t.pos - Vector2(sin(TILT[i]), cos(TILT[i])) * DROP * (1.0 - f * f), TIP[cell][i], _lit(t.pos))


func _bursts(now: float) -> void:
	var keep: Array = []
	for m in mists:
		var age: float = now - float(m[1])
		if age >= 0.54:
			continue
		keep.append(m)
		if age >= 0.0:
			var p: Vector2 = m[0] if m.size() < 4 else m[0] + m[3] * age * (1.0 - age / 1.08)   # 往前扑的那种，到散时正好停住
			_spr("mist", int(age / 0.09), p, Vector2(20, 36), _lit(p), m[2])
	mists = keep
	keep = []
	for q in hits:
		var age: float = now - float(q[1])
		if age >= 0.2:
			continue
		keep.append(q)
		_spr("hit", int(age / 0.05), q[0], Vector2(33, 34), GLOW)
	hits = keep
	keep = []
	for q in chips:
		var age: float = now - float(q[2])
		var v: Vector2 = q[1]
		var land: float = -2.0 * v.y / 950.0   # 落回起跳那么高
		if age > land + 0.22:
			continue
		keep.append(q)
		var ta: float = minf(age, land)
		var p: Vector2 = q[0] + v * ta + Vector2(0, 475.0 * ta * ta)
		_spr(q[3], (int(q[4]) + (int(ta * 14.0) if q[3] == "chip" else 0)) % 8, p, Vector2(5, 5) if q[3] == "chip" else Vector2(8, 8), _lit(p))
	chips = keep


## 它倒下以后还有没有没画完的
func busy() -> bool:
	return not (hits.is_empty() and chips.is_empty() and mists.is_empty() and surges.is_empty() and groves.is_empty() and beams.is_empty() and river.is_empty() and wave.is_empty() and slides.is_empty() and fells.is_empty()) or rope != null


## ---- 每帧三遍，都压在敌弹下面。它倒下以后 e 是空的，还在飞的碎块照样落完
## 地上的藤：预警底下
func ground(fx, w, e: Dictionary, now: float) -> void:
	var dt: float = clampf(now - last_t, 0.0, 0.1)
	last_t = now
	if sheet == null:
		sheet = Fill.sheet(fx, fx.WPAL[WP][0])
	_watch(fx, w, e, now)
	_wave_tick(fx, e, now, dt)
	_slide_tick(fx, e, now, dt)
	w.tb_flush()
	_river(fx, e, now)
	_rope(fx, e, now)
	_surge(fx, e, now, dt)


## 立着的、在队长身后的：预警上面、单位底下
func mid(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	_breath(fx, w, e, now, false)
	_slide(now, false)
	_root(fx, e, now)
	_coils(fx, now, false)
	_crys(e, false)
	_wave(now, false)
	_fells(fx, now, false)
	_grove(fx, now, false)
	_stakes(fx, e, now, false)
	if not e.is_empty():
		_wind(e, now, false)
	var keep: Array = []
	for b in beams:
		var u: float = (now - float(b[2])) / 0.42
		if u < 1.0:
			keep.append(b)
			glare = [b[0], b[1], 1.0 if u < 0.3 else (1.0 - u) / 0.7, now]
			_gaze(w, {}, glare)
	beams = keep


## 立着的、在队长身前的，和从天上砸下来的：单位上面
func front(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	_grove(fx, now, true)
	_stakes(fx, e, now, true)
	_crys(e, true)
	_slide(now, true)
	_wave(now, true)
	_fells(fx, now, true)
	_breath(fx, w, e, now, true)
	_coils(fx, now, true)
	if not e.is_empty():
		_wind(e, now, true)
		_acts(fx, e, now)
		if not glare.is_empty() and float(glare[3]) == now:
			_gaze(w, e, glare)
		_eyes(w, e, now)
	_spears()
	_bursts(now)

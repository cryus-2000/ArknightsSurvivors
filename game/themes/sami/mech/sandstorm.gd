extends RefCounted
## 萨米结局四「时光之沙」场外的沙尘暴（docs/393 §13.6「沙暴边界」；用户 12-28：双王的沙地外面不该还是暴风雪）。
## 由 mech_sand 驱动：风走过的路程、颜色、第几幕、沙地前沿走到哪都读它的。只画，不碰模拟、不取随机数（位置按哈希 + 风程算）。
## 贴图 tools/sami_sandstorm_bake.py 预烘，1 格 = 2 世界像素，和沙地同一像素格。
## 地面层（单位之下）：沙幕（满屏翻卷的沙团，不透明）→ 沙头（同一片沙只留受光处，走得更快，两层错开就在翻）→ 沙霾（越往外越厚，远处看不清）→
## 圈边滚的沙团；
## 顶层（单位之上）：薄纱 → 横扫的沙条 → 沙粒。圈里泛沙的起点和浓淡照主题 zone_look 的 inner_from / inner_a，和雪墙一样多。
## 省法：每层是一张固定的环形网格，顶点只跟圈心、半径、档位有关；滚动只换贴图坐标（一次变换），颜色变了才重算；一层一次提交。

const Game = preload("res://scripts/game.gd")
const TILES := {                                 # 双向无缝、满屏铺的四张
	"far": "res://art/world/sami/sandstorm_far.png",
	"crest": "res://art/world/sami/sandstorm_crest.png",
	"line": "res://art/world/sami/sandstorm_line.png",
	"grain": "res://art/world/sami/sandstorm_grain.png",
}
const PUFF := "res://art/world/sami/sandstorm_puff.png"
const SEG := 64
const NP := 60                                   # 圈边的沙团最多几个（一屏能看到一半左右）
const PF := Vector2(80, 48)                      # 沙团一格（美术像素）；12 帧 × 6 种
const PO := Vector2(0.44, 0.60)                  # 沙团的底在格子里的位置
const NEAR := Color(1.12, 1.10, 1.06)            # 沙幕颜色倍率：圈边 → 远处
const FAR := Color(0.80, 0.75, 0.70)
const HAZE := Color(0.47, 0.36, 0.25)            # 远处的沙霾
const VEIL := Color(0.66, 0.51, 0.35)

var g: Game
var _dirs := PackedVector2Array()
var _idx := {}                                   # 档数 → 下标表
var _vs := {}                                    # 层名 → [键, 顶点]
var _cs := {}                                    # 层名 → [键, 颜色]
var _tx := {}                                    # 层名 → [画布贴图, 世界尺寸]
var _pt: Texture2D                               # 沙团图集
var _dt := PackedColorArray()                    # 每个方位的颜色倍率（二幕两色光）
var _fr := 0


func _init(game) -> void:
	g = game
	for i in SEG + 1:
		_dirs.append(Vector2.from_angle(TAU * i / SEG))


## 读贴图：前沿进画面以前有一秒左右，一帧读一张，免得双王登场那一帧卡一下；now = 前沿已经到了，剩下的一次读完
func warm(now: bool) -> void:
	if _pt != null:
		return
	for n in TILES:
		if _tx.has(n):
			continue
		var t: Texture2D = load(TILES[n])
		var ct := CanvasTexture.new()
		ct.diffuse_texture = t
		ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ct.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_tx[n] = [ct, t.get_size() * 2.0]
		if not now:
			return
	_pt = load(PUFF)


## 沙幕从这个半径往外完全不透明（沙地那几格不用再画）；还没完全盖住时 = INF
func solid_r(m) -> float:
	return g.zone_r + 330.0 if m.on and m.front() == INF and m.phase < 4 and g.zone_state != 0 else INF


func draw_ground(w, m) -> void:
	if g.zone_state == 0:
		return
	_fr += 1
	var zl: Dictionary = g.map.theme.get("zone_look", {})
	var i0: float = float(zl.get("inner_from", -50.0))
	var ia: float = float(zl.get("inner_a", 0.1))
	var dn: float = clampf(m.dens / 18.0, 0.0, 1.0)              # 一幕 0.33、二幕 0.67、三幕起 1；两王都倒 → 0
	var calm: float = clampf(dn * 3.0, 0.0, 1.0)
	var th: float = lerpf(110.0, 44.0, m.wall)                    # 三幕：浓的那一圈往里收
	var out: float = _outer()
	var a1: float = 0.72 + 0.28 * calm                             # 两王都倒：沙幕变薄，边界还在
	var fk: float = 1.0 - 0.12 * m.wall
	var sx: float = m.streak_x
	var offs := [i0, minf(-10.0, i0 + 80.0), 26.0, th, 320.0, 560.0, out]
	_layer(w, m, "far", offs, [0.0, ia, 0.74 * a1, 0.92 * a1, a1, a1, a1],
		[NEAR, NEAR, NEAR, NEAR.lerp(FAR, 0.12), NEAR.lerp(FAR, 0.6) * fk, FAR * fk, FAR * fk], 0.85, Vector2(sx * 1.5, 0.0))
	_layer(w, m, "crest", [-6.0, 60.0, 260.0, 560.0, out], [0.0, 0.62 * a1, 0.5 * a1, 0.34 * a1, 0.34 * a1],
		[NEAR, NEAR, NEAR.lerp(FAR, 0.45) * fk, NEAR.lerp(FAR, 0.85) * fk, NEAR.lerp(FAR, 0.85) * fk], 1.0, Vector2(sx * 2.6, sx * 0.1))
	_layer(w, m, "", [90.0, 330.0, 640.0, out], [0.0, 0.38 * a1, 0.62 * a1, 0.62 * a1], [HAZE, HAZE, HAZE * 0.92 * fk, HAZE * 0.92 * fk], 1.0, Vector2.ZERO)
	_puffs(w, m, dn, calm)


func draw_top(w, m) -> void:
	if g.zone_state == 0:
		return
	var zl: Dictionary = g.map.theme.get("zone_look", {})
	var va: float = float(zl.get("veil_a", 0.18))
	var dn: float = clampf(m.dens / 18.0, 0.0, 1.0)
	var k: float = clampf(dn * 3.0, 0.0, 1.0) * (0.62 + 0.38 * dn)
	var out: float = _outer()
	_layer(w, m, "veil", [0.0, 70.0, out], [0.0, va, va], [VEIL, VEIL, VEIL * 0.9], 1.0, Vector2.ZERO)
	if k <= 0.01 or g.world._dbg_amb:
		return
	var gx: float = m.grains_x                                     # 路加决胜：沙条、沙粒跟着场里的沙往回飘
	_layer(w, m, "line", [-24.0, 60.0, out], [0.0, 0.8 * k, 0.8 * k], [Color.WHITE, Color.WHITE, Color(0.86, 0.82, 0.78)], 1.15, Vector2(gx * 6.0, gx * 0.55))
	_layer(w, m, "grain", [-110.0, 0.0, 70.0, out], [0.0, 0.4 * k, 0.95 * k, 0.95 * k], [Color.WHITE, Color.WHITE, Color.WHITE, Color(0.9, 0.86, 0.82)], 1.3, Vector2(gx * 8.5, gx * 1.0))


func _outer() -> float:
	return ceilf((g.view_size().length() + 200.0 + g.ppos.distance_to(g.zone_c)) / 400.0) * 400.0


## 一层：offs = 各档离圈边多远，al = 各档透明度，sh = 各档颜色倍率；f = 视差（< 1 比地面慢），mv = 往右下走了多远（世界像素）
func _layer(w, m, nm: String, offs: Array, al: Array, sh: Array, f: float, mv: Vector2) -> void:
	var c: Vector2 = g.zone_c
	var r: float = g.zone_r
	var n: int = offs.size()
	var vk := [c, r, offs]
	var ve = _vs.get(nm)
	if ve == null or ve[0] != vk:
		var pts := PackedVector2Array()
		for o in offs:
			var rr: float = maxf(0.0, r + float(o))
			pts.append_array(Transform2D(Vector2(rr, 0.0), Vector2(0.0, rr), c) * _dirs)
		ve = [vk, pts]
		_vs[nm] = ve
	var front: float = m.front()
	if front != INF:
		front = floorf(front / 30.0) * 30.0   # 前沿每走 30 重算一次颜色（渐变宽 420，看不出一格一格）
	var ck := [m.tint.to_rgba32(), al, sh, int(m.split * 64.0), _fr / 8 if m.split > 0.01 else 0, front, n]
	var ce = _cs.get(nm)
	if ce == null or ce[0] != ck or (front != INF and ce[2] != ve[0]):
		ce = [ck, _colors(m, ve[1], al, sh, front), ve[0]]
		_cs[nm] = ce
	if not _idx.has(n):
		var ix := PackedInt32Array()
		for k in n - 1:
			for i in SEG:
				var a0: int = k * (SEG + 1) + i
				var b0: int = a0 + SEG + 1
				ix.append_array([a0, a0 + 1, b0 + 1, a0, b0 + 1, b0])
		_idx[n] = ix
	w.tb_flush()
	if not _tx.has(nm):   # 沙霾、薄纱：没有贴图
		RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), _idx[n], ve[1], ce[1])
		return
	var tx: Array = _tx[nm]
	var sz: Vector2 = tx[1]
	var off: Vector2 = (-g.cam.position * (1.0 - f) - mv).snapped(Vector2(2, 2)).posmodv(sz) + Vector2(0.5, 0.5)   # 偏半个世界像素：采样点落在格子里面，不压格线
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), _idx[n], ve[1], ce[1],
		Transform2D(Vector2(1.0 / sz.x, 0.0), Vector2(0.0, 1.0 / sz.y), off / sz) * (ve[1] as PackedVector2Array), PackedInt32Array(), PackedFloat32Array(), tx[0].get_rid())


## 各顶点的颜色：整体色（跟沙地同一个）× 二幕按方位分的两色 × 各档明暗；进场时再乘前沿（自西向东盖过去）
func _colors(m, pts: PackedVector2Array, al: Array, sh: Array, front: float) -> PackedColorArray:
	var tn: Color = _tint(m)
	var cs := PackedColorArray()
	var seg := PackedColorArray()
	seg.resize(SEG + 1)
	var two: bool = m.split > 0.01
	if two:
		_split(m)
	var q := 0
	for k in al.size():
		var b: Color = (sh[k] as Color) * tn
		b.a = float(al[k])
		if not two and front == INF:
			seg.fill(b)
		else:
			for i in SEG + 1:
				var v: Color = b * _dt[i] if two else b
				if front != INF:
					v.a *= clampf((front - pts[q].x) / 420.0, 0.0, 1.0)
				seg[i] = v
				q += 1
		cs.append_array(seg)
	return cs


## 沙地当前的整体色，折成相对黄昏暖色的倍率（一幕 = 只剩补暖那一点）
func _tint(m) -> Color:
	var t: Color = m.tint * m.WARM
	return Color(t.r / m.T_WARM.r, t.g / m.T_WARM.g, t.b / m.T_WARM.b, 1.0)


## 二幕：靠哈兰那边微红、靠路加那边微金（同沙地 _col）
func _split(m) -> void:
	_dt.resize(SEG + 1)
	for i in SEG + 1:
		var s: float = clampf((g.zone_c + _dirs[i] * g.zone_r - m.split_mid).dot(m.split_dir) / 260.0, -1.0, 1.0) * 0.5 + 0.5
		_dt[i] = Color.WHITE.lerp(m.K_COL.lerp(m.L_COL, s), m.split)


## 圈边滚的沙团：贴着圈外一圈一圈冒头、顺风绕着场子滚、撕散，下一个换个地方再冒。
## 进场那 4 秒，沙地前沿扫过的地方也各冒一团：原地鼓起、往东带一点、撕散，散掉以后底下就是沙
func _puffs(w, m, dn: float, calm: float) -> void:
	var vr: Rect2 = w.view_rect(90.0)
	var c: Vector2 = g.zone_c
	var r: float = g.zone_r
	var front: float = m.front()
	var tn: Color = _tint(m)
	var P := PackedVector2Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var n: float = (40.0 + 28.0 * dn) * calm                       # 排在末尾的 10 个淡一些：个数变了是慢慢淡进淡出，不跳
	for i in mini(NP, ceili(n)):
		var life: float = 1.7 + 0.7 * _h(i, 3.1)
		var q: float = m.storm_t / life + _h(i, 7.7)
		var cyc: float = floorf(q)
		var u: float = q - cyc
		var key: int = i * 37 + int(cyc) * 101
		var d: Vector2 = Vector2.from_angle(TAU * (float(i) * 0.618034 + 0.31 * _h(key, 1.3)))
		var tg := Vector2(-d.y, d.x)
		# 沙团往圈里探的那一侧先让出它自己的身子：左右 62、往上 52、往下 34
		var rr: float = r + absf(d.x) * 62.0 + (d.y * 52.0 if d.y > 0.0 else -d.y * 34.0) - 12.0 + 84.0 * _h(key, 5.9)
		var p: Vector2 = c + (d * r + tg * (tg.x * (u - 0.5) * 120.0)).normalized() * rr
		if not vr.has_point(p):
			continue
		var a: float = 0.92 * clampf((n - float(i)) / 10.0, 0.0, 1.0)
		if front != INF:
			a *= clampf((front - p.x) / 420.0, 0.0, 1.0)
		if a <= 0.02:
			continue
		var col: Color = tn
		if m.split > 0.01:
			col = col * Color.WHITE.lerp(m.K_COL.lerp(m.L_COL, clampf((p - m.split_mid).dot(m.split_dir) / 260.0, -1.0, 1.0) * 0.5 + 0.5), m.split)
		_quad(P, C, U, p, int(u * 12.0), key % 6, Color(col, a))
	if front != INF:
		for ix in range(floori((front - 620.0) / 76.0), ceili((front + 40.0) / 76.0) + 1):
			for iy in range(floori(vr.position.y / 58.0), ceili(vr.end.y / 58.0) + 1):
				var j: int = ix * 131 + iy * 17
				var at := Vector2((float(ix) + _h(j, 2.3)) * 76.0, (float(iy) + _h(j, 9.1)) * 58.0)
				var u: float = (front - 60.0 - 120.0 * _h(j, 4.7) - at.x) / 430.0
				if u <= 0.0 or u >= 1.0 or not vr.has_point(at):
					continue
				_quad(P, C, U, at + Vector2(70.0 * u, 0.0), int(u * 12.0), posmod(j, 6), Color(tn, 0.92))
	if P.is_empty():
		return
	w.tb_flush()
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), PackedInt32Array(), P, C, U, PackedInt32Array(), PackedFloat32Array(), _pt.get_rid())


func _quad(P: PackedVector2Array, C: PackedColorArray, U: PackedVector2Array, at: Vector2, f: int, v: int, col: Color) -> void:
	var a: Vector2 = (at - PF * PO * 2.0).snapped(Vector2(2, 2))
	var b: Vector2 = a + PF * 2.0
	var u0 := Vector2(float(f) / 12.0, float(v) / 6.0)
	var u1: Vector2 = u0 + Vector2(1.0 / 12.0, 1.0 / 6.0)
	P.append_array([a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)])
	U.append_array([u0, Vector2(u1.x, u0.y), u1, u0, u1, Vector2(u0.x, u1.y)])
	for i in 6:
		C.append(col)


func _h(i: int, s: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + s * 78.233) * 43758.5453, 1.0)

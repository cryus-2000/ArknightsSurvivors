extends RefCounted
## 大块预警的实底做成一张网，一次提交。撒法、大小、浓淡同 mech_fx._area_warn（26 像素一格撒墨团，靠边的缩小）；
## 那边一团一次 draw_texture_rect，四条雪道同时在就是一千多次，这里先把 4 种墨团 × 5 档浓淡烘在一张图上，整张网共用一个颜色。

const ST := 26.0

const N := 24   # 墨团贴图边长

const EDGE := 12.0   # 长条里最靠边的墨团，圆心离边多远

const LOOSE := 0.382   # 打散时每一排错开这么多格

var pts := PackedVector2Array()

var uv := PackedVector2Array()

var idx := PackedInt32Array()

var keys := PackedFloat32Array()   # 每团什么时候露出来，小的在前

var ang := INF                     # 按哪个朝向撒的（跟着人转的扇形要重撒）


## 4 种墨团 × 5 档浓淡，c = 实底颜色
static func sheet(fx, c: Color) -> Texture2D:
	var im := Image.create(N * 4, N * 5, false, Image.FORMAT_RGBA8)
	for j in 4:
		var b: Image = fx._ink_blob_bake(3301 + j * 17).get_image()
		for y in N:
			for x in N:
				var a: float = b.get_pixel(x, y).a
				if a > 0.0:
					for v in 5:
						im.set_pixel(j * N + x, v * N + y, Color(c, a * (0.75 + 0.125 * float(v))))
	return ImageTexture.create_from_image(im)


## 扇形：by_side = 按离中线多远露出来（越张越大的那种），否则从尖往外露
func cone(p: Vector2, a0: float, half: float, r: float, sd: int, by_side := false) -> void:
	ang = a0
	var l: Array = []
	var n: int = int(ceil(r / ST))
	for iy in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var h: int = absi(hash(Vector2i(sd + ix * 31, iy)))
			var off := Vector2(float(ix) * ST + float(h % 11) - 5.0, float(iy) * ST + float((h >> 4) % 11) - 5.0)
			var ln: float = off.length()
			var da: float = absf(angle_difference(off.angle(), a0)) if ln > 1.0 else 0.0
			if ln > r or da > half:
				continue
			var edge: float = r - ln if by_side else minf(r - ln, ln * sin(half - da) + 8.0)
			var sz: float = minf(ST * (2.1 + float((h >> 8) % 40) / 100.0) * (1.0 - 0.3 * ln / r), edge * 2.0 + 14.0)
			if sz >= 8.0:
				l.append([da + 14.0 / maxf(ln, 14.0) if by_side else ln / r, p + off, sz, h])
	_build(l)


## 长条：从起点往前露。cap = 两头是圆的（线形判定的样子），半径就是半宽；fade = 起头这么长一段墨团越来越稀、越来越小，不切成直角；
## loose = 顺着长条打散，大小也拉开。窄道里几排都被挤到中线上，不打散就是隔一格一坨，缩小看是一节节的履带
func line(p: Vector2, a0: float, L: float, hw: float, sd: int, cap := false, fade := 0.0, loose := false) -> void:
	ang = a0
	var d := Vector2.from_angle(a0)
	var nv := d.orthogonal()
	var l: Array = []
	var nw: int = int(ceil(hw / ST))
	var ex: float = hw if cap else 0.0
	for iu in range(int(-ex / ST), int((L + ex) / ST) + 1):
		for iv in range(-nw, nw + 1):
			var h: int = absi(hash(Vector2i(sd + iu * 31, iv)))
			var u: float = float(iu) * ST + float(h % 11) - 5.0 + (_slip(iv, h) if loose else 0.0)
			var q := Vector2(u, float(iv) * ST + float((h >> 4) % 11) - 5.0)
			var o := Vector2(clampf(u, 0.0, L), 0.0)   # 离中线最近的那一点
			if not cap:
				q.x = clampf(u, 6.0, L - 6.0)
				o.x = q.x
			var off: float = o.distance_to(q)
			if off > hw + 10.0:
				continue
			var r: float = minf(off, hw - EDGE)   # 靠边的往里收：不缩成边上一串小点
			if off > 0.0:
				q = o + (q - o) * r / off
			var f: float = 1.0 if fade <= 0.0 else clampf(u / fade, 0.0, 1.0)
			if f < float((h >> 16) % 100) / 100.0:
				continue
			l.append([(float(iu) * ST + ex) / (L + 2.0 * ex), p + d * q.x + nv * q.y, minf(ST * (2.1 + float((h >> 8) % 40) / 100.0), (hw - r) * 2.0 + 8.0) * (0.55 + 0.45 * f) * (_size(h) if loose else 1.0), h])
	_build(l)


## 打散：第 iv 排错开几成格，再各自乱一点
func _slip(iv: int, h: int) -> float:
	return ST * LOOSE * float(iv) + float((h >> 20) % 17) - 8.0


func _size(h: int) -> float:
	return 0.8 + 0.35 * float((h >> 24) % 32) / 31.0


## 顺着一条折线铺（河道）：从头往后露。loose 同 line
func path(ln: PackedVector2Array, hw: float, sd: int, loose := false) -> void:
	ang = 0.0
	var l: Array = []
	var L := 0.0
	for i in ln.size() - 1:
		L += ln[i].distance_to(ln[i + 1])
	var nw: int = int(ceil(hw / ST))
	var i := 0
	var s0 := 0.0   # 第 i 段从哪开始
	for iu in int(L / ST) + 1:
		var s: float = float(iu) * ST
		while i < ln.size() - 2 and s0 + ln[i].distance_to(ln[i + 1]) < s:
			s0 += ln[i].distance_to(ln[i + 1])
			i += 1
		var d: Vector2 = (ln[i + 1] - ln[i]).normalized()
		for iv in range(-nw, nw + 1):
			var h: int = absi(hash(Vector2i(sd + iu * 31, iv)))
			var v: float = clampf(float(iv) * ST + float((h >> 4) % 11) - 5.0, EDGE - hw, hw - EDGE)
			l.append([s / L, ln[i] + d * (s - s0 + float(h % 11) - 5.0 + (_slip(iv, h) if loose else 0.0)) + d.orthogonal() * v, minf(ST * (2.1 + float((h >> 8) % 40) / 100.0), (hw - absf(v)) * 2.0 + 8.0) * (_size(h) if loose else 1.0), h])
	_build(l)


func _build(l: Array) -> void:
	l.sort_custom(func(a, b): return a[0] < b[0])
	for a in [pts, uv, idx, keys]:
		a.clear()
	for q in l:
		var h: int = q[3]
		var tl: Vector2 = ((q[1] as Vector2 - Vector2(q[2], q[2]) * 0.5) / 2.0).round() * 2.0
		var u := Vector2(float(h % 4) / 4.0, float((h >> 12) % 5) / 5.0)
		var b: int = pts.size()
		for o in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]:
			pts.append(tl + o * float(q[2]))
			uv.append(u + o * Vector2(0.25, 0.2))
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
		keys.append(q[0])


## 从 from 露到 upto，al = 浓度，tint = 染色
func put(cv, tx: Texture2D, upto: float, al: float, from := 0.0, tint := Color.WHITE) -> void:
	var n: int = keys.bsearch(upto, false)
	var i: int = keys.bsearch(from) if from > 0.0 else 0
	if n > i and al > 0.0:
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), idx if i == 0 and n == keys.size() else idx.slice(i * 6, n * 6), pts, PackedColorArray([Color(tint, al)]), uv, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())

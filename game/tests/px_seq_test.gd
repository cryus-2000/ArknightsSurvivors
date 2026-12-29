extends Node
## 终结技里逐格画的几样改成整批交（render/px_seq.gd，docs/50 §54.31）：和原来逐个 draw_rect 的写法比每一格的位置、大小、颜色、先后，要全部相同。
## 原来的写法抄在这里当标准。快检没有显卡，比的是交出去的格子；真画面逐像素比用 tools/probes/px_ab.py ult
const PxCells = preload("res://scripts/render/px_cells.gd")
const PxSeq = preload("res://scripts/render/px_seq.gd")
const Gl = preload("res://scripts/run/ult_px_gl.gd")
const Ho = preload("res://scripts/run/ult_px_ho.gd")
const Ex = preload("res://scripts/run/ult_px_exusiai.gd")
const Sd = preload("res://scripts/run/ult_px_sd.gd")
const SQ := 0.72
var failures := 0
var got: Array = []

class FakeGame extends Node2D:
	const PX := 2.0
	const OPT_SDPF := 1 << 28   # 同 game.gd
	var t := 0.0
	var optical_on := false
	var optical = null
	var glow_next: Array = []
	var opt_old := 0

class FakeWorld extends RefCounted:
	func tb_flush() -> void:
		pass


func ok(b: bool, label: String) -> void:
	if not b:
		failures += 1
		print("FAIL: ", label)


func _tap(p: PackedVector2Array, c: PackedColorArray, sz: float) -> void:
	for i in p.size():
		got.append([p[i], sz, c[i]])


func _same(want: Array, label: String) -> void:
	if got.size() != want.size():
		ok(false, "%s：%d 格，要 %d 格" % [label, got.size(), want.size()])
		return
	for i in want.size():
		if got[i][0] != want[i][0] or got[i][1] != want[i][1] or got[i][2] != want[i][2]:
			ok(false, "%s 第 %d 格：%s，要 %s" % [label, i, got[i], want[i]])
			return


static func _hf(x: int, y: int, k: int) -> float:
	return float(((x * 73856093) ^ (y * 19349663) ^ (k * 83492791)) & 0xFFFF) / 65535.0


## 斯卡蒂 / 星熊 / 歌蕾蒂娅的喷散，原来的写法
static func _spray_old(sp: Dictionary, age: float) -> Array:
	var o: Array = []
	var col: Color = sp.col
	var cols: Array = [col.lightened(0.45), col.lightened(0.15), col, col.darkened(0.3)]
	var k: float = float(sp.k)
	var base: Vector2 = ((sp.p as Vector2) / 2.0).round() * 2.0
	var sd: int = int(sp.sd)
	for q in int(22 * k):
		var ang: float = (sp.out as Vector2).angle() + (_hf(q, sd, 71) - 0.5) * 1.8
		var spd: float = (40.0 + 90.0 * _hf(q, sd, 72)) * k
		var vh: float = 30.0 + 60.0 * _hf(q, sd, 73)
		var t_land: float = 2.0 * vh / 260.0
		var t: float = minf(age, 0.9)
		var tt: float = minf(t, t_land)
		var hgt: float = maxf(0.0, vh * tt - 130.0 * tt * tt) if t < t_land else 0.0
		var off := Vector2(cos(ang) * spd * tt, sin(ang) * spd * tt * 0.72 - hgt)
		var c: Color = cols[q % 4]
		if age < 2.0 / 15.0 and q % 3 == 0:
			c = Color.WHITE
		c.a = 1.0 if age < 0.9 else maxf(0.0, (1.3 - age) / 0.4)
		o.append([base + (off / 2.0).round() * 2.0, 2.0 * (2.0 if q % 3 != 2 else 1.0), c])
	return o


static func _hf01(k: int, sd: int, salt: int) -> float:
	return float((((k * 73856093) ^ (sd * 19349663) ^ (salt * 83492791)) & 0xFFFF) % 1000) / 1000.0


## 能天使的喷散，原来的写法
static func _spray_ex_old(s: Dictionary, ec: Color, dim: float) -> Array:
	var o: Array = []
	var age: float = s.age
	var cols: Array = [ec.lightened(0.45), ec.lightened(0.15), ec, ec.darkened(0.3)]
	for q in int(22.0 * minf(1.4, 1.6)):
		var ang: float = (s.out as Vector2).angle() + (_hf01(q, s.sd, 71) - 0.5) * 2.2
		var spd: float = (30.0 + 70.0 * _hf01(q, s.sd, 72)) * 1.6
		var vh: float = 30.0 + 60.0 * _hf01(q, s.sd, 73)
		var tl: float = 2.0 * vh / 260.0
		var t: float = minf(age, 0.9)
		var tt: float = minf(t, tl)
		var h: float = maxf(0.0, vh * tt - 0.5 * 260.0 * tt * tt) if t < tl else 0.0
		var col: Color = cols[q % 4]
		if age < 2.0 / 15.0 and q % 3 == 0:
			col = Color(1, 1, 1)
		var al: float = 1.0 if age < 0.9 else maxf(0.0, (1.3 - age) / 0.4)
		o.append([((s.c + Vector2(cos(ang) * spd * tt, sin(ang) * spd * tt * SQ - h)) / 2.0).round() * 2.0, 4.0 if q % 3 != 2 else 2.0, Color(col, al * dim)])
	return o


## 歌蕾蒂娅地面层，原来的写法
static func _gl_back_old(r, g) -> Array:
	var o: Array = []
	var C: Array = Gl.C
	var c: Vector2 = r.st.c
	var age: float = g.t - float(r.st.t0)
	var sd: float = r.st.sd
	var rr: float = r._shock_r()
	var ac: float = age - Gl.CORE_T * 0.5
	var px := func(p: Vector2, k: Color) -> void: o.append([(p / 2.0).round() * 2.0, 2.0, k])
	if ac >= 0.0 and ac < Gl.SHOCK_T + 2.0 / 15.0:
		var fade: float = clampf(1.0 - (ac - Gl.SHOCK_T) / (2.0 / 15.0), 0.0, 1.0)
		var m: int = int(ceilf(rr * TAU / 2.0))
		for j in m:
			var a: float = TAU * float(j) / float(m)
			var dv := Vector2(cos(a), sin(a) * SQ)
			var q: float = Gl._h(a * 7.3 + sd)
			for k in 5:
				var cc: Color = C[7] if k == 0 else (C[6] if k < 2 else (C[5] if k < 4 else C[4]))
				cc.a = fade * (1.0 if q > 0.12 else 0.5)
				px.call(c + dv * (rr - 2.0 * k), cc)
			if q > 0.55:
				var fl: Color = C[5]
				fl.a = 0.28 * fade
				px.call(c + dv * (rr - 14.0 - 16.0 * Gl._h(a * 3.1 + sd)), fl)
	if ac >= 0.0 and age < 1.0:
		var gone: float = clampf((age - 0.4) / 0.6, 0.0, 1.0)
		var m2: int = int(ceilf(rr * TAU / 3.0))
		for j in m2:
			var a2: float = TAU * float(j) / float(m2)
			if Gl._h(a2 * 5.1 + sd + 3.0) < 0.35 + 0.65 * gone:
				continue
			var cw: Color = C[2]
			cw.a = 0.6
			px.call(c + Vector2(cos(a2), sin(a2) * SQ) * rr * (0.82 + 0.1 * Gl._h(a2 * 9.0 + sd)), cw)
	for i in Gl.DROPS:
		var dp: Array = r._drop(i, age, rr)
		if dp.is_empty() or not dp[2]:
			continue
		var sh: Color = C[0]
		sh.a = 0.45
		px.call(dp[0], sh)
	return o


## 能天使的冲击环，原来的写法
static func _ex_ring_old(s: Dictionary, dim: float, sil) -> Array:
	var o: Array = []
	var G: Array = Ex.GOLD
	var V: Array = Ex.VERM
	var t: float = float(s.age) * 15.0
	var uu: float = minf(1.0, t / 3.5)
	var R1: float = Ex.RB / 2.0
	var R0b: float = R1 * 0.16
	var rr2: float = R0b + (R1 - R0b) * (1.0 - (1.0 - uu) * (1.0 - uu))
	var al: float = 1.0 if t <= 3.5 else maxf(0.0, 1.0 - (t - 3.5) / 2.0)
	var cols: Array = [G[6], G[6], G[5], G[5], V[5], V[4], V[3], V[2]]
	var n2: int = maxi(48, int(TAU * rr2))
	var cs3: Vector2 = Ex._snap(s.c)
	for i in n2:
		var th: float = float(i) / float(n2) * TAU
		var ct := Vector2(cos(th), sin(th) * SQ)
		for j in 8:
			var col2: Color = cols[j] if sil == null else sil
			o.append([cs3 + (ct * (rr2 - float(j))).round() * 2.0, 2.0, Color(col2, al * dim)])
		if t <= 4.0 and sil == null:
			for j2 in range(6, 15, 2):
				if (i + j2) % 3 != 0:
					continue
				o.append([cs3 + (ct * (rr2 - float(j2) - 2.0)).round() * 2.0, 2.0, Color(G[4], 0.45 * al * dim * (1.0 - float(j2 - 6) / 9.0))])
	return o


## 斯卡蒂的大图在瞄准时放到后台读：停稳才读、读完收下、中途换方向的不留、没读完就出手也拿得到图
func _skadi_sheet(g) -> void:
	Sd._pick_art()
	var a: Vector2 = Vector2.RIGHT
	var b: Vector2 = Vector2.from_angle(deg_to_rad(45.0))
	var path := func(d: Vector2) -> String:
		return Sd.ART % ("sd_d" + str(Sd.dir_key(d)[0]).replace("-", "m").replace(".", "_"))
	var pa: String = path.call(a)
	var pb: String = path.call(b)
	ok(pa != pb and ResourceLoader.exists(pa) and ResourceLoader.exists(pb), "斯卡蒂两个方向各有一张图")
	var r = Sd.new()
	r.g = g
	for i in Sd.PF_STABLE - 1:
		r._prefetch(a)
	ok(r._ask == "" and r._cache.is_empty(), "方向没停稳就开始读图")
	r._prefetch(a)
	ok(r._ask == pa or r._cache.has(pa), "方向停稳后没有读图")
	var t0: int = Time.get_ticks_msec()
	while not r._cache.has(pa) and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
		r._prefetch(a)
	ok(r._cache.get(pa) is Texture2D and r._ask == "", "后台读完的图没收下")
	# 正读着 b 又转回 a：b 读完要扔掉
	for i in Sd.PF_STABLE:
		r._prefetch(b)
	ok(r._ask == pb or r._cache.has(pb), "换方向后没有改读新的一张")
	t0 = Time.get_ticks_msec()
	while not r._cache.has(pa) and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
		r._prefetch(a)
	ok(r._cache.has(pa) and not r._cache.has(pb), "转回来以后手上不是当前方向的图")
	# 没读完就出手：当场等它读完
	for i in Sd.PF_STABLE:
		r._prefetch(b)
	r._ev(null, "start", {"d": b, "o0": Vector2.ZERO})
	ok(r.st.get("tex") is Texture2D and r.st.tex.resource_path == pb and r._ask == "", "没读完就出手，拿到的图不对")
	# 正读着就换局：释放时收掉，不报错
	var r2 = Sd.new()
	r2.g = g
	for i in Sd.PF_STABLE:
		r2._prefetch(a)
	r2 = null


func _ready() -> void:
	PxCells.tap = _tap
	var g := FakeGame.new()
	add_child(g)
	var w := FakeWorld.new()
	var rn := RandomNumberGenerator.new()
	rn.seed = 1229
	var ages: Array = [0.0, 0.004, 0.05, 2.0 / 15.0 - 0.001, 2.0 / 15.0, 0.21, 0.33, 0.47, 0.6, 0.69, 0.7, 0.8, 0.8999, 0.9, 0.95, 1.1, 1.25, 1.3]
	# 喷散：三个干员同一条式子（倍率、朝向、种子各不同），多只叠在一起，按时间往前走（存货要跟得上）
	for who in ["ho", "gl", "sd"]:
		var sprays: Array = []
		for i in 40:
			var k: float = 1.0 if who == "gl" else (rn.randf_range(1.0, 1.4) if who == "ho" else [1.0, 0.7][i % 2])
			sprays.append({"p": Vector2(rn.randf_range(-3000, 3000), rn.randf_range(-3000, 3000)), "t0": 5.0, "col": Color(rn.randf(), rn.randf(), rn.randf()),
				"out": Vector2.from_angle(rn.randf() * TAU), "k": k, "sd": rn.randi() % 9000})
		var r = {"ho": Ho, "gl": Gl, "sd": Sd}[who].new()
		r.g = g
		if who == "ho":
			r.sprays = sprays.duplicate(true)
		else:
			r.st = {"sprays": sprays.duplicate(true)}
		for a in ages:
			g.t = 5.0 + a
			var want: Array = []
			for sp in sprays:
				var ag: float = g.t - 5.0
				if ag <= 1.3 and ag >= 0.0:
					want.append_array(_spray_old(sp, ag))
			got = []
			if who == "ho":
				r.draw_front(null, w)
			else:
				r._draw_sprays()
			_same(want, "喷散 %s %.3f 秒" % [who, a])
	for i in 12:
		var s := {"c": Vector2(rn.randf_range(-3000, 3000), rn.randf_range(-3000, 3000)), "out": Vector2.from_angle(rn.randf() * TAU), "sd": rn.randi() % 9000, "age": 0.0}
		var ec := Color(rn.randf(), rn.randf(), rn.randf())
		for a in ages:
			s.age = a
			got = []
			Ex._spray(g, s, ec, 0.7 if i % 2 else 1.0)
			_same(_spray_ex_old(s, ec, 0.7 if i % 2 else 1.0), "喷散 能天使 %.3f 秒" % a)
	# 冲击环
	var gl = Gl.new()
	gl.g = g
	gl.st = {"c": Vector2(812.3, -1440.7), "R": 330.0, "t0": 5.0, "sd": 17.31}
	var cells := 0
	for i in 70:
		g.t = 5.0 + i / 60.0
		got = []
		gl.draw_back(null, w)
		_same(_gl_back_old(gl, g), "歌蕾蒂娅地面 %.3f 秒" % (i / 60.0))
		cells = maxi(cells, got.size())
	ok(cells > 4000, "歌蕾蒂娅地面最多才 %d 格，没画全" % cells)
	for i in 24:
		var s := {"px": "bring", "c": Vector2(rn.randf_range(-900, 900), rn.randf_range(-900, 900)), "age": i / 60.0}
		for sil in [null, Color(0.1, 0.2, 0.3)]:
			got = []
			Ex.draw(g, s, 0.8, sil)
			_same(_ex_ring_old(s, 0.8, sil), "能天使冲击环 %.3f 秒" % (i / 60.0))
	await _skadi_sheet(g)
	# 各要多久（只打印，不判）：40 只的喷散、铺满的环
	PxCells.tap = null
	var cost := func(f: Callable) -> float:
		var best := INF
		for _k in 12:
			var t0: int = Time.get_ticks_usec()
			f.call()
			best = minf(best, Time.get_ticks_usec() - t0)
			RenderingServer.canvas_item_clear(g.get_canvas_item())
		return best / 1000.0
	g.t = 5.0 + 0.25
	print("歌蕾蒂娅地面一帧 %.2f 毫秒（%d 格）" % [cost.call(func(): gl.draw_back(null, w)), cells])
	print("PX SEQ failures=%d" % failures)
	Sfx.set_process(false)
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)

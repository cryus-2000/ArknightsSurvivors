extends RefCounted
## 萨米雪原氛围层（11-26 雪原氛围加强，docs/396 §12）：只画面，不抽随机数、不碰模拟，只在地图 json 有 "atmos" 时由 world 建出来。
## draw_floor（地面之上、单位之下）：雪面提白 → 云影（很淡的浅冰蓝影 + 淡亮斑）→ 顺风流动的雪雾带（pixgen 雪雾贴图，带状忽浓忽淡）→
##   贴地吹雪带 + 雪粒 → 冻湖冰面反光闪点。
## draw_top（最上层）：画面边缘渐隐（缺省关）→ 近景大雪片（冷灰蓝软方块，不用白芯，别和敌弹混）。
## 自带时钟 vt：只在 PLAY 且未暂停时走（bosstest 的 g.t 冻结也照样动）；强度跟地图关键帧的 snow_k 走（风雪大的层更明显）。

const Game = preload("res://scripts/game.gd")

var g: Game
var cfg: Dictionary
var vt := 0.0
var wind := Vector2(-1.0, 0.45).normalized()
var _tex: Dictionary = {}

func _init(game: Game, c: Dictionary) -> void:
	g = game
	cfg = c
	var wv: Array = cfg.get("wind", [-1.0, 0.45])
	wind = Vector2(float(wv[0]), float(wv[1])).normalized()


func tick(dt: float) -> void:
	if g.state == Game.S.PLAY and not g.get_tree().paused:
		vt += dt


func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load("res://art/world/sami/%s.png" % name) if name != "" else null
	return _tex[name]


func _k() -> float:
	# 关键帧飘雪比例 0.2 → 0.45 映射到 0.85 → 1.2 的强度
	return clampf(0.6 + g.map.snow_k * 1.3, 0.8, 1.2)


static func _col(a: Array, al: float) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]), al)


# ---------- 噪声 ----------

static func _h2(ix: int, iy: int) -> float:
	return float(abs(hash(Vector2i(ix * 7 + 3, iy * 13 + 11))) % 10007) / 10007.0


static func _vnoise(p: Vector2) -> float:
	var ix := floori(p.x)
	var iy := floori(p.y)
	var fx: float = p.x - ix
	var fy: float = p.y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_h2(ix, iy), _h2(ix + 1, iy), fx)
	var b := lerpf(_h2(ix, iy + 1), _h2(ix + 1, iy + 1), fx)
	return lerpf(a, b, fy)


static func _fbm(q: Vector2) -> float:
	return _vnoise(q) * 0.65 + _vnoise(q * 2.3 + Vector2(17.0, 5.0)) * 0.35


# ---------- 地面层 ----------

func draw_floor(w) -> void:
	var cv: CanvasItem = g.wcv
	var k: float = _k()
	var vr: Rect2 = w.view_rect(96.0)
	# 雪面提白：只罩地面（单位 / 弹幕在上面，不受影响），把雪地抬成高调白雪（11-26 用户：和萨米标题页 / 载入页的白雪配色一致）
	if bool(cfg.get("bake", false)):
		_draw_baked(cv, vr)   # 12-01 用户：提白 + 云影 + 雾带一次烘进每块地面的覆盖贴图，运行时只画贴图
	else:
		cv.draw_rect(vr, _col(cfg.get("veil", [0.95, 0.97, 1.0]), float(cfg.get("veil_a", 0.4))))
		_draw_clouds(cv, vr, k)
		_draw_fog(cv, vr, k)
	if not _lite():
		_draw_drift(cv, vr, k)
	_draw_glints(cv, vr)


var _ctex: ImageTexture
var _cct: CanvasTexture


# ---------- 烘焙版（12-01）：每块地面（map.CHUNK = 512 世界像素）一张覆盖贴图 ----------
# 1 贴图像素 = 2 世界像素（= 1 美术像素）。内容 = 提白层 veil + 静止云影（同 _draw_clouds 的噪声与阈值，drift = 0、k = 1）+ 静止雾丝（sami_fogband 平铺）。
# 云影在全局网格上每 32 世界像素取一个样（含两圈外沿），引擎内双三次放大后裁出本块：相邻块共享边上样本，接缝处一致。
# 只在新块进视野时生成一次（GDScript 约 21×21 次噪声 + 几次 C++ 贴图运算），缓存按距离淘汰。
const BK_STEP := 32.0
var _ovl: Dictionary = {}
var _fog_img: Image = null


func _draw_baked(cv: CanvasItem, vr: Rect2) -> void:
	var ch: float = 512.0
	for kx in range(floori(vr.position.x / ch), floori(vr.end.x / ch) + 1):
		for ky in range(floori(vr.position.y / ch), floori(vr.end.y / ch) + 1):
			var key := Vector2i(kx, ky)
			var t: Texture2D = _ovl.get(key)
			if t == null:
				t = _bake_chunk(key, ch)
				_ovl[key] = t
				if _ovl.size() > (12 if _lite() else 40):
					_ovl_evict(key)
			cv.draw_texture_rect(t, Rect2(Vector2(kx, ky) * ch, Vector2(ch, ch)), false)


func _ovl_evict(keep: Vector2i) -> void:
	var far: Vector2i = keep
	var fd := -1
	for k2 in _ovl.keys():
		var d: int = absi(k2.x - keep.x) + absi(k2.y - keep.y)
		if d > fd:
			fd = d
			far = k2
	_ovl.erase(far)


func _cloud_col(v: Vector2) -> Color:
	var sc: float = float(cfg.get("cloud_scale", 520.0))
	var st: float = float(cfg.get("cloud_stretch", 1.0))
	var mx: float = float(cfg.get("cloud_mix", 0.0))
	var s2: float = float(cfg.get("cloud_scale2", 0.55))
	var ld: Array = cfg.get("light_dir", [-0.62, -0.62])
	var sdir: Vector2 = Vector2(float(ld[0]), float(ld[1])).normalized()
	var cs: Array = cfg.get("cloud_shade_th", [0.46, 0.76])
	var cl: Array = cfg.get("cloud_light_th", [0.32, 0.14])
	var q: Vector2 = v / sc
	if st != 1.0:
		q = Vector2(q.dot(sdir) / st, q.dot(Vector2(-sdir.y, sdir.x)))
	var n: float = _fbm(q)
	if mx > 0.0:
		n = lerpf(n, _fbm(v / (sc * s2) + Vector2(41.0, 23.0)), mx)
	var s: float = smoothstep(float(cs[0]), float(cs[1]), n)
	if s > 0.0:
		return _col(cfg.get("shade", [0.06, 0.09, 0.2]), s * float(cfg.get("shade_a", 0.45)))
	return _col(cfg.get("light", [1.0, 0.84, 0.6]), smoothstep(float(cl[0]), float(cl[1]), n) * float(cfg.get("light_a", 0.16)))


func _bake_chunk(key: Vector2i, ch: float) -> Texture2D:
	var px := 2.0
	var n_in: int = int(ch / BK_STEP)          # 16
	var m := 2                                   # 外沿样本圈数（双三次要两圈）
	var ns: int = n_in + 1 + 2 * m              # 21
	var o: Vector2 = Vector2(key) * ch - Vector2(m, m) * BK_STEP
	var data := PackedByteArray()
	data.resize(ns * ns * 4)
	var i := 0
	for j in ns:
		for ii in ns:
			var c: Color = _cloud_col(o + Vector2(ii, j) * BK_STEP)
			data[i] = int(c.r * 255.0); data[i + 1] = int(c.g * 255.0); data[i + 2] = int(c.b * 255.0); data[i + 3] = int(clampf(c.a, 0.0, 1.0) * 255.0)
			i += 4
	var lo := Image.create_from_data(ns, ns, false, Image.FORMAT_RGBA8, data)
	# 样本 i 在世界 o + i·STEP；放大后每样本 STEP/px 个贴图像素，样本 i 落在像素中心 (i + 0.5)·r → 本块左上角（样本 m）在 (m + 0.5)·r
	var r: int = int(BK_STEP / px)               # 16
	lo.resize(ns * r, ns * r, Image.INTERPOLATE_CUBIC)
	var sz: int = int(ch / px)                   # 256
	var off: int = int((float(m) + 0.5) * r)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(_col(cfg.get("veil", [0.95, 0.97, 1.0]), float(cfg.get("veil_a", 0.4))))
	img.blend_rect(lo, Rect2i(off, off, sz, sz), Vector2i.ZERO)
	_bake_fog(img, key, ch, px)
	if _lite():
		img.resize(sz / 2, sz / 2, Image.INTERPOLATE_BILINEAR)   # 手机网页减负档：半分辨率（显存 1/4）
	return ImageTexture.create_from_image(img)


## 静止雾丝：sami_fogband（128×64，世界里 ×fog_scale）按世界网格平铺，透明度按 fog_a 一次烘进；只在画质不降档时有
func _bake_fog(img: Image, key: Vector2i, ch: float, px: float) -> void:
	if _fog_off():
		return
	if _fog_img == null:
		var tx: Texture2D = _t(str(cfg.get("fog_tex", "sami_fogfar")))
		if tx == null:
			return
		var src: Image = tx.get_image()
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		var fs: float = float(cfg.get("fog_scale", 2.0))
		src.resize(int(src.get_width() * fs / px), int(src.get_height() * fs / px), Image.INTERPOLATE_NEAREST)
		var fc: Array = cfg.get("fog_col", [0.82, 0.88, 1.0])
		var fa: float = float(cfg.get("fog_a", 0.34)) * float(cfg.get("fog_bake_k", 0.6))
		for y in src.get_height():
			for x in src.get_width():
				var a: float = src.get_pixel(x, y).a * fa
				src.set_pixel(x, y, Color(float(fc[0]), float(fc[1]), float(fc[2]), a))
		_fog_img = src
	var fw: int = _fog_img.get_width()
	var fh: int = _fog_img.get_height()
	var ox: int = posmod(int(key.x * ch / px), fw)
	var oy: int = posmod(int(key.y * ch / px), fh)
	var sz: int = img.get_width()
	var y0: int = -oy
	while y0 < sz:
		var x0: int = -ox
		while x0 < sz:
			img.blend_rect(_fog_img, Rect2i(0, 0, fw, fh), Vector2i(x0, y0))
			x0 += fw
		y0 += fh


var _crect := Rect2()
var _cframe := -99


func _draw_clouds(cv: CanvasItem, vr: Rect2, k: float) -> void:
	var cell: float = float(cfg.get("cloud_cell", 80.0)) * (2.0 if _lite() else 1.0)
	# 云影漂得慢：小贴图每 4 帧重建一次，中间帧照旧画上次的（世界坐标锚定，镜头移动不错位）；镜头走出上次覆盖范围就立即重建（12-01 减负）
	var fr: int = Engine.get_process_frames()
	if _cct != null and fr - _cframe < 4 and _crect.encloses(vr):
		cv.draw_texture_rect(_cct, _crect, false)
		return
	_cframe = fr
	var sc: float = float(cfg.get("cloud_scale", 520.0))
	var drift: Vector2 = wind * vt * float(cfg.get("cloud_speed", 26.0))
	var sh: Array = cfg.get("shade", [0.06, 0.09, 0.2])
	var sa: float = float(cfg.get("shade_a", 0.45)) * k
	var li: Array = cfg.get("light", [1.0, 0.84, 0.6])
	var la: float = float(cfg.get("light_a", 0.16))
	var cs: Array = cfg.get("cloud_shade_th", [0.46, 0.76])   # 噪声 → 冷影区阈值
	var cl: Array = cfg.get("cloud_light_th", [0.32, 0.14])   # 噪声 → 月光亮区阈值
	var st: float = float(cfg.get("cloud_stretch", 1.0))
	var mx: float = float(cfg.get("cloud_mix", 0.0))
	var s2: float = float(cfg.get("cloud_scale2", 0.55))
	var ld: Array = cfg.get("light_dir", [-0.62, -0.62])
	var sdir: Vector2 = Vector2(float(ld[0]), float(ld[1])).normalized()
	var x0: float = floorf(vr.position.x / cell) * cell
	var y0: float = floorf(vr.position.y / cell) * cell
	var nx: int = int(ceil(vr.size.x / cell)) + 2
	var ny: int = int(ceil(vr.size.y / cell)) + 2
	# 低分辨率格写进小贴图、线性过滤铺满（11-28：逐格三角形插值在亮区边缘出多边形棱角）；每格一个像素，像素中心对齐格点
	var w: int = nx + 1
	var h: int = ny + 1
	var data := PackedByteArray()
	data.resize(w * h * 4)
	var o: int = 0
	for j in h:
		for i in w:
			var v := Vector2(x0 + i * cell, y0 + j * cell)
			var q: Vector2 = (v - drift) / sc
			if st != 1.0:
				q = Vector2(q.dot(sdir) / st, q.dot(Vector2(-sdir.y, sdir.x)))   # 沿月光方向拉长成大块（docs/396 §14）
			var n: float = _fbm(q)
			if mx > 0.0:   # 第二层不拉长、尺度不同的噪声叠上去 → 不规则大团，不成等宽平行带（11-28 协调人）
				n = lerpf(n, _fbm((v - drift * 0.6) / (sc * s2) + Vector2(41.0, 23.0)), mx)
			var s: float = smoothstep(cs[0], cs[1], n)
			var c: Color = _col(sh, s * sa) if s > 0.0 else _col(li, smoothstep(cl[0], cl[1], n) * la)
			data[o] = int(c.r * 255.0); data[o + 1] = int(c.g * 255.0); data[o + 2] = int(c.b * 255.0); data[o + 3] = int(clampf(c.a, 0.0, 1.0) * 255.0)
			o += 4
	# 双三次放大 4 倍（引擎内 C++，不走 GDScript 逐像素）：线性过滤在阈值陡处出横平竖直的直边
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.resize(w * 4, h * 4, Image.INTERPOLATE_CUBIC)
	if _ctex == null or _ctex.get_width() != w * 4 or _ctex.get_height() != h * 4:
		_ctex = ImageTexture.create_from_image(img)
		_cct = CanvasTexture.new()
		_cct.diffuse_texture = _ctex
		_cct.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		_ctex.update(img)
	_crect = Rect2(x0 - cell * 0.5, y0 - cell * 0.5, w * cell, h * cell)
	cv.draw_texture_rect(_cct, _crect, false)


## 雪雾带：雪雾贴图按格铺（每格正好一块贴图，uv 0–1，不靠 repeat），整体顺风滚动；每个顶点按顺风漂移的带状噪声取透明度 → 一条条浓淡不一的雾带流过
func _draw_fog(cv: CanvasItem, vr: Rect2, k: float) -> void:
	var tx: Texture2D = _t(str(cfg.get("fog_tex", "sami_fogfar")))
	if tx == null or _lite():
		return
	var fc: Array = cfg.get("fog_col", [0.82, 0.88, 1.0])
	var fth: Array = cfg.get("fog_th", [0.42, 0.72])
	for layer in 2:
		var spd: float = float(cfg.get("fog_speed", 46.0)) * (1.0 if layer == 0 else 1.9)
		var fa: float = float(cfg.get("fog_a", 0.34)) * (1.0 if layer == 0 else 0.6) * k
		var fs: float = float(cfg.get("fog_scale", 2.0)) * (1.0 if layer == 0 else 1.5)   # 贴图放大倍数（细雾带贴图 128 像素 ×4）
		var tw: float = tx.get_width() * fs
		var th: float = tx.get_height() * fs
		var off: Vector2 = wind * vt * spd + Vector2(0.0, 0.0 if layer == 0 else 97.0)
		var bs: float = float(cfg.get("fog_band", 620.0)) * (1.0 if layer == 0 else 0.7)
		var x0: float = floorf((vr.position.x - off.x) / tw) * tw + off.x
		var y0: float = floorf((vr.position.y - off.y) / th) * th + off.y
		var nx: int = int(ceil(vr.size.x / tw)) + 1
		var ny: int = int(ceil(vr.size.y / th)) + 1
		var al: Array = []
		al.resize((nx + 1) * (ny + 1))
		var nrm := Vector2(-wind.y, wind.x)
		for j in ny + 1:
			for i in nx + 1:
				var p := Vector2(x0 + i * tw, y0 + j * th) - off
				# 横风方向变化快、顺风方向慢 → 成带
				var q := Vector2(p.dot(wind) / (bs * 2.4), p.dot(nrm) / bs) + Vector2(layer * 31.0, 0.0)
				al[j * (nx + 1) + i] = smoothstep(fth[0], fth[1], _fbm(q)) * fa
		var pts := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		var pc := PackedColorArray([Color(), Color(), Color(), Color()])
		var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]) if layer == 0 else PackedVector2Array([Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)])
		for j in ny:
			for i in nx:
				var a0: float = al[j * (nx + 1) + i]
				var a1: float = al[j * (nx + 1) + i + 1]
				var a2: float = al[(j + 1) * (nx + 1) + i + 1]
				var a3: float = al[(j + 1) * (nx + 1) + i]
				if a0 + a1 + a2 + a3 < 0.004:
					continue
				var x: float = x0 + i * tw
				var y: float = y0 + j * th
				pts[0] = Vector2(x, y); pts[1] = Vector2(x + tw, y); pts[2] = Vector2(x + tw, y + th); pts[3] = Vector2(x, y + th)
				pc[0] = _col(fc, a0); pc[1] = _col(fc, a1); pc[2] = _col(fc, a2); pc[3] = _col(fc, a3)
				cv.draw_polygon(pts, pc, uv, tx)


## 雾带交给画质自动档（docs/396 §14）：画质「低」，或手机网页已经因掉帧自动降过档（optical.auto_mask ≠ 0）就不画。
## 不直接引用自动加载（render 脚本规矩），按节点取
func _fog_off() -> bool:
	var cf = g.get_node_or_null("/root/Cfg")
	if cf == null:
		return false
	if str(cf.quality) == "low":
		return true
	return cf.mobile_web() and g.optical != null and int(g.optical.auto_mask) != 0


## 减负档（11-28 手机网页实测氛围层 +14 ms / 节流 4 倍）：同雾带的条件，再把云影格放粗一倍、停画贴地吹雪 / 雪粒
var _lite_arg := -1


func _lite() -> bool:
	if _lite_arg < 0:
		var cf = g.get_node_or_null("/root/Cfg")
		_lite_arg = 1 if cf != null and cf.dev_args().has("--atmoslite") else 0   # 测量用：强制减负档（tools/perf_web.py 手机同局轮换）
	return _lite_arg == 1 or _fog_off()


# ---------- 贴地吹雪 ----------

func _draw_drift(cv: CanvasItem, vr: Rect2, k: float) -> void:
	var nrm := Vector2(-wind.y, wind.x)
	var dcol: Array = cfg.get("drift_col", [0.9, 0.93, 0.98])
	var da: float = float(cfg.get("drift_a", 0.4)) * k
	var CELL := 300.0
	var spd: float = float(cfg.get("drift_speed", 110.0))
	var cx0 := floori(vr.position.x / CELL)
	var cy0 := floori(vr.position.y / CELL)
	var ncx := int(ceil(vr.size.x / CELL)) + 1
	var ncy := int(ceil(vr.size.y / CELL)) + 1
	var NP := 10   # 每条吹雪 10 点（11-28 由 14 点减，批量提交）
	var seg := [PackedVector2Array(), PackedVector2Array()]   # [细, 粗] 两档线宽各一次 draw_multiline_colors
	var sc := [PackedColorArray(), PackedColorArray()]
	var nper: int = int(cfg.get("drift_n", 3))
	for cy in range(cy0, cy0 + ncy):
		for cx in range(cx0, cx0 + ncx):
			var h: int = abs(hash(Vector2i(cx * 31 + 7, cy * 17 + 3)))
			for s in nper:
				var hs: int = abs(hash(h + s * 977))
				var life := 2.6 + float(hs % 100) / 45.0
				var t0: float = vt / life + float((hs / 100) % 1000) / 1000.0
				var ph: float = fposmod(t0, 1.0)
				var hc: int = abs(hash(hs + floori(t0) * 131))
				var base := Vector2(cx * CELL + float(hc % 300), cy * CELL + float((hc / 300) % 300))
				var sl := 90.0 + float((hc / 7) % 120)
				var amp := 3.0 + float((hc / 11) % 7)
				var p0: Vector2 = base + wind * (ph * spd * life * 0.6)
				var fade: float = sin(ph * PI)
				var wid: float = 2.0 if (hc / 17) % 3 else 4.0
				if fade < 0.05:
					continue
				var wi: int = 1 if wid > 2.0 else 0
				var sa2: float = da * fade * (0.6 if wid > 2.0 else 1.0)
				var prev := Vector2.ZERO
				for q in NP:
					var u: float = float(q) / float(NP - 1)
					var p: Vector2 = p0 + wind * (u * sl) + nrm * (sin(u * 5.0 + vt * 2.2 + float(hc % 7)) * amp)
					p = Vector2(round(p.x / 2.0) * 2.0, round(p.y / 2.0) * 2.0)
					if q > 0:
						seg[wi].append(prev)
						seg[wi].append(p)
						sc[wi].append(_col(dcol, sa2 * sin((u - 0.5 / float(NP - 1)) * PI)))
					prev = p
	for wi in 2:
		if seg[wi].size() > 0:
			cv.draw_multiline_colors(seg[wi], sc[wi], 4.0 if wi == 1 else 2.0)
	# 贴地雪粒：顺风快跑的 2 像素颗粒（视口内循环）
	var gn: int = int(float(cfg.get("grains", 90)) * k)
	var W2: float = vr.size.x
	var H2: float = vr.size.y
	var ga: float = float(cfg.get("grain_a", 0.45))
	for i in gn:
		var h: int = abs(hash(i * 7919 + 5))
		var sp: float = 130.0 + float(h % 140)
		var p0 := Vector2(float(h % 1013) / 1013.0 * W2, float((h / 1013) % 991) / 991.0 * H2) + wind * (vt * sp) + Vector2(0, sin(vt * 3.0 + float(h % 11)) * 3.0)
		var p := Vector2(vr.position.x + fposmod(p0.x - vr.position.x, W2), vr.position.y + fposmod(p0.y - vr.position.y, H2))
		cv.draw_rect(Rect2(p.round(), Vector2(2, 2)), _col(dcol, ga * (0.5 + 0.5 * float((h / 7) % 2))))


## 冻湖冰面反光：带 "glint" 的贴花组（地图 json decals），每块冰面上几颗十字闪点轮流一亮
func _draw_glints(cv: CanvasItem, vr: Rect2) -> void:
	for dd in g.map._decal_list():
		if not dd.has("glint"):
			continue
		var cell: int = int(dd.get("cell", 320))
		var gr: float = float(dd.get("size", 192)) * 0.3
		var ga: float = float(dd.glint)
		for cx in range(floori((vr.position.x - gr) / cell), floori((vr.end.x + gr) / cell) + 1):
			for cy in range(floori((vr.position.y - gr) / cell), floori((vr.end.y + gr) / cell) + 1):
				var at: Array = g.map.decal_at(dd, cx, cy)
				if at.is_empty():
					continue
				var c: Vector2 = at[0]
				for s in 4:
					var h: int = abs(hash(Vector2i(cx, cy) * 3 + Vector2i(s, 7)))
					var tw: float = pow(maxf(0.0, sin(vt * (1.3 + float(h % 7) * 0.15) + float(h % 628) / 100.0)), 8.0)
					if tw < 0.03:
						continue
					var p: Vector2 = (c + Vector2(float(h % 100) / 100.0 - 0.5, float((h / 100) % 100) / 100.0 - 0.5) * gr * 1.4)
					p = Vector2(round(p.x / 2.0) * 2.0, round(p.y / 2.0) * 2.0)
					var col := Color(0.9, 0.96, 1.0, ga * tw)
					var arm: float = 2.0 + 4.0 * tw
					cv.draw_rect(Rect2(p - Vector2(arm, 1), Vector2(arm * 2.0, 2)), col)
					cv.draw_rect(Rect2(p - Vector2(1, arm), Vector2(2, arm * 2.0)), col)
					cv.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1, ga * tw))


# ---------- 最上层 ----------

func draw_top(w) -> void:
	var cv: CanvasItem = g.wcv
	var vr: Rect2 = w.view_rect(0.0)
	if float(cfg.get("edge_a", 0.0)) > 0.0:
		_draw_edges(cv, vr)
	_draw_near(cv, w.view_rect(40.0))


## 画面边缘：四边冷深蓝轻压暗渐隐（11-26 用户：雪松林剪影去掉、压暗减半）
func _draw_edges(cv: CanvasItem, vr: Rect2) -> void:
	var ec: Array = cfg.get("edge_col", [0.04, 0.06, 0.13])
	var ea: float = float(cfg.get("edge_a", 0.25))
	var eh: float = vr.size.y * float(cfg.get("edge_h", 0.26))
	var ew: float = vr.size.x * float(cfg.get("edge_w", 0.16))
	var c1: Color = _col(ec, ea)
	var c0: Color = _col(ec, 0.0)
	var x0: float = vr.position.x
	var y0: float = vr.position.y
	var x1: float = vr.end.x
	var y1: float = vr.end.y
	cv.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + eh), Vector2(x0, y0 + eh)]), PackedColorArray([c1, c1, c0, c0]))
	cv.draw_polygon(PackedVector2Array([Vector2(x0, y1 - eh), Vector2(x1, y1 - eh), Vector2(x1, y1), Vector2(x0, y1)]), PackedColorArray([c0, c0, c1, c1]))
	cv.draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + ew, y0), Vector2(x0 + ew, y1), Vector2(x0, y1)]), PackedColorArray([c1, c0, c0, c1]))
	cv.draw_polygon(PackedVector2Array([Vector2(x1 - ew, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x1 - ew, y1)]), PackedColorArray([c0, c1, c1, c0]))


func _draw_near(cv: CanvasItem, vr: Rect2) -> void:
	var k: float = _k()
	var n: int = int(float(cfg.get("near_n", 40)) * k)
	var par: float = float(cfg.get("near_parallax", 0.45))
	var nc: Array = cfg.get("near_col", [0.72, 0.78, 0.88])
	var na: float = float(cfg.get("near_a", 0.4))
	var W2: float = vr.size.x
	var H2: float = vr.size.y
	var cam: Vector2 = vr.get_center()
	for i in n:
		var h: int = abs(hash(i * 104729 + 71))
		var sp: float = 160.0 + float(h % 180)
		var dir: Vector2 = (wind + Vector2(0.0, 0.35 + float((h / 13) % 30) / 100.0)).normalized()
		var p0 := Vector2(float(h % 1009) / 1009.0 * W2, float((h / 1009) % 997) / 997.0 * H2) + dir * (vt * sp) - cam * par + Vector2(sin(vt * 1.7 + float(h % 13)) * 8.0, 0.0)
		var p := Vector2(vr.position.x + fposmod(p0.x - vr.position.x, W2), vr.position.y + fposmod(p0.y - vr.position.y, H2)).round()
		var sz: float = 4.0 + float((h / 97) % 3) * 2.0
		var a: float = na * (0.6 + 0.4 * float((h / 5) % 3) / 2.0)
		cv.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5 - Vector2(2, 2), Vector2(sz + 4, sz + 4)), _col(nc, a * 0.35))
		cv.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), _col(nc, a))

extends SceneTree
## 干员帧条 / 终结技特效帧条裁透明边的逐像素对照（12-02，docs/50 §49）。
## 每条帧条取首 / 中 / 末三帧，按游戏里的画法（draw_set_transform 翻转 + 缩放，Rect2(-fw/2, -fh + foot)）画两遍：原图一遍、CropTex 一遍，
## 另画「原图 → 原图」一遍当噪声基线；再比白剪影（A.white_of）和逐帧镜像（A.mirror_strip）。
## 用法（要有窗口才渲染）：godot --path game --audio-driver Dummy -s res://tests/op_crop_parity.gd -- [--only=前缀]
## 缩放用 1 / 2 倍整数、0.75 倍 + 小数落点、手机网页拉伸 1.87 倍（+ 0.9 体型）、旋转 0.7 弧度。
## 用法补充：--dumpdiff=<目录> 把第一批有差异的格子存图
## 已知：非整数缩放下像素中心若正好压在纹素边界（例如整数落点 × 1.5 倍每 3 像素一次），两张宽度不同的贴图浮点舍入可能各取相邻纹素，
## 这类「平局」点不算裁边造成的偏移，所以这里不用会系统性产生平局的缩放。
## 输出 OPCROP_PARITY …；real_px（不等于原图邻域任何像素的点）与 noise_px（原图对原图）必须为 0，diff_px 里其余是平局点

const A = preload("res://scripts/art.gd")
const CropTex = preload("res://scripts/render/crop_tex.gd")
const CELL := 280
const COLS := 8
const ROWS := 8

var vp: SubViewport
var painter: Node2D
var jobs: Array = []   # [tex, frames, frame, variant]
var dump_dir := ""


class Painter extends Node2D:
	var items: Array = []
	func _draw() -> void:
		for k in items.size():
			var it: Array = items[k]
			if it.is_empty():
				continue
			var tx: Texture2D = it[0]
			var hf: int = it[1]
			var fr: int = it[2]
			var v: int = it[3]
			var fw := tx.get_width() / hf
			var fh := tx.get_height()
			var cx := float(k % COLS) * CELL + CELL * 0.5
			var cy := float(k / COLS) * CELL + CELL * 0.85
			var sc := 1.0 if fh > 140 else 2.0
			var flip := false
			var pos := Vector2(cx, cy)
			if v == 1:
				flip = true
				sc *= 0.75
				pos += Vector2(0.37, 0.61)
			elif v == 2:
				sc *= 1.87   # 手机网页 2532×1170 画布的拉伸倍数（落在像素中心正好压在纹素边界的「平局」点很少）
				pos += Vector2(0.21, 0.43)
			elif v == 4:
				pass
			elif v == 3:
				sc *= 1.87 * 0.9   # 水月 draw_scale 0.9
				flip = true
				pos += Vector2(0.66, 0.18)
			draw_set_transform(pos, 0.7 if v == 4 else 0.0, Vector2(-sc if flip else sc, sc))   # v4：旋转（终结技特效帧条按角度画）
			draw_texture_rect_region(tx, Rect2(Vector2(-fw / 2.0, -fh + 4.0), Vector2(fw, fh)), Rect2(fw * fr, 0, fw, fh), Color(1, 0.95, 0.9, 0.97))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	_run.call_deferred()


func _strip_list(only: String) -> Array:
	var idx = JSON.parse_string(FileAccess.get_file_as_string("res://art/index.json"))
	var out: Array = []
	for name in idx:
		var p := str(idx[name])
		if not p.ends_with(".png"):
			continue
		if not (p.contains("/art/operators/") or str(name).begins_with("fx_ult_")):
			continue
		if only != "" and not str(name).begins_with(only):
			continue
		out.append([str(name), p])
	out.sort()
	return out


func _frames_of(name: String, t: Texture2D) -> int:
	var base := name.trim_suffix("@1x").trim_suffix("@2x")
	var f := 0
	if base.begins_with("fx_ult_"):
		f = int(A.V6_FRAMES.get(base, [0])[0])
	else:
		f = A.op_frames_of(base)
	if f <= 0:
		f = t.get_width() / t.get_height() if t.get_height() > 0 and t.get_width() % t.get_height() == 0 else 0
	return f


func _render(items: Array) -> Image:
	painter.items = items
	painter.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


## 返回 [不同的像素数, 其中「不等于原图邻域（半径 = ceil(缩放) + 1）任何一个像素」的数]：后者才算真偏移；前者里其余的是非整数缩放下
## 像素中心正好压在纹素边界、两张宽度不同的贴图浮点舍入各取相邻纹素的「平局」点
func _cell_diff2(a: Image, b: Image, k: int, r := 1) -> Array:
	var x0 := (k % COLS) * CELL
	var y0 := (k / COLS) * CELL
	var ra := a.get_region(Rect2i(x0, y0, CELL, CELL)).get_data()
	var rb := b.get_region(Rect2i(x0, y0, CELL, CELL)).get_data()
	var n := 0
	var real := 0
	for i in range(0, ra.size(), 4):
		if ra[i] != rb[i] or ra[i + 1] != rb[i + 1] or ra[i + 2] != rb[i + 2] or ra[i + 3] != rb[i + 3]:
			n += 1
			var px := (i / 4) % CELL
			var py := (i / 4) / CELL
			var ok := false
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var xx: int = px + dx
					var yy: int = py + dy
					if xx < 0 or yy < 0 or xx >= CELL or yy >= CELL:
						continue
					var j: int = (yy * CELL + xx) * 4
					if ra[j] == rb[i] and ra[j + 1] == rb[i + 1] and ra[j + 2] == rb[i + 2] and ra[j + 3] == rb[i + 3]:
						ok = true
			if not ok:
				real += 1
	return [n, real]


func _cell_diff(a: Image, b: Image, k: int) -> int:
	return int(_cell_diff2(a, b, k)[0])


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		if a.begins_with("--dumpdiff="):
			dump_dir = a.substr(11)   # 第一处有差异的那批格子存成 opcrop_a / opcrop_b.png
	vp = SubViewport.new()
	vp.size = Vector2i(COLS * CELL, ROWS * CELL)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	painter = Painter.new()
	vp.add_child(painter)
	var pairs: Array = []   # [原图, 裁后, 帧数, 名字]
	var strips := _strip_list(only)
	var skipped := 0
	for s in strips:
		var t: Texture2D = load(s[1])
		if t == null:
			continue
		var f := _frames_of(s[0], t)
		if f <= 0 or t.get_width() % f != 0:
			skipped += 1
			continue
		var img: Image = t.get_image()
		if img == null:
			continue
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var orig := ImageTexture.create_from_image(img)
		var ct: Texture2D = CropTex.make(img, f)
		if ct == null:
			skipped += 1
			continue
		pairs.append([orig, ct, f, s[0]])
		# 白剪影、逐帧镜像也比
		pairs.append([A.white_of(orig), A.white_of(ct), f, s[0] + "#white"])
		pairs.append([A.mirror_strip(orig, f, false), A.mirror_strip(ct, f, false), f, s[0] + "#mirror"])
	for p in pairs:
		var f: int = p[2]
		for fr in [0, f / 2, f - 1]:
			for v in 5:
				jobs.append([p, fr, v])
	var per := COLS * ROWS
	var diff_px := 0
	var real_px := 0
	var real_cells: Array = []
	var real_dumped := false
	var by_v := [0, 0, 0, 0, 0]
	var noise_px := 0
	var cells := 0
	var worst: Array = []
	var i := 0
	while i < jobs.size():
		var chunk := jobs.slice(i, i + per)
		var it_a: Array = []
		var it_b: Array = []
		for j in chunk:
			it_a.append([j[0][0], j[0][2], j[1], j[2]])
			it_b.append([j[0][1], j[0][2], j[1], j[2]])
		var ia: Image = await _render(it_a)
		var ia2: Image = await _render(it_a)
		var ib: Image = await _render(it_b)
		for k in chunk.size():
			# 邻域半径按这一格的屏幕缩放：相邻纹素在屏上隔 ceil(缩放) 像素
			var tx0: Texture2D = chunk[k][0][0]
			var scv: float = (1.0 if tx0.get_height() > 140 else 2.0) * [1.0, 0.75, 1.87, 1.683, 1.0][int(chunk[k][2])]
			var dd: Array = _cell_diff2(ia, ib, k, int(ceil(scv)) + 1)
			var d: int = dd[0]
			real_px += int(dd[1])
			if int(dd[1]) > 0:
				if real_cells.size() < 16:
					real_cells.append("%s f%d v%d:%d/%d" % [chunk[k][0][3], chunk[k][1], chunk[k][2], int(dd[1]), d])
				if not real_dumped and dump_dir != "":
					real_dumped = true
					ia.save_png(dump_dir + "/opcrop_ra.png")
					ib.save_png(dump_dir + "/opcrop_rb.png")
					print("OPCROP_REALDUMP cell=%d" % k)
			by_v[int(chunk[k][2])] += d
			noise_px += _cell_diff(ia, ia2, k)
			cells += 1
			if d > 0:
				if diff_px == 0 and dump_dir != "":
					ia.save_png(dump_dir + "/opcrop_a.png")
					ib.save_png(dump_dir + "/opcrop_b.png")
					print("OPCROP_DUMP cell=%d %s" % [k, dump_dir])
				diff_px += d
				if worst.size() < 12:
					worst.append("%s f%d v%d:%d" % [chunk[k][0][3], chunk[k][1], chunk[k][2], d])
		i += per
	var saved := 0.0
	for p in pairs:
		if p[1] is CropTex and not str(p[3]).contains("#"):
			saved += float(p[1].saved_bytes()) / 1048576.0
	print("OPCROP_PARITY strips=%d pairs=%d skipped=%d cells=%d diff_px=%d real_px=%d by_variant=%s noise_px=%d saved=%.1fMB worst=%s real_cells=%s" % [strips.size(), pairs.size(), skipped, cells, diff_px, real_px, by_v, noise_px, saved, worst, real_cells])
	quit(0 if real_px == 0 and noise_px == 0 else 1)

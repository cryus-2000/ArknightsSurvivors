extends Texture2D
## 裁透明边的横排帧条（12-02，docs/50 §49）：干员帧条 / 终结技特效帧条每帧都留着整副骨架或整片画布的透明空间。
## 读进来时按「各帧非透明并集」外扩 PAD 像素裁成小图（inner），对外仍是原尺寸的贴图：
## 宽高、取像素（get_image 拼回原图）、按原帧坐标画（draw_texture_rect_region 的源矩形照旧写原帧坐标）都和裁前一样，
## 画的时候把源矩形和保留区求交、目标矩形按同一比例截取，所以每个像素落点不变；调用处（脚底 foot 像素、锚点、帧宽 = 宽 / 帧数）一行不用改。
## 外扩 PAD：线性取样 / 描边着色器取邻像素时，保留区外缘仍是透明像素，和裁前一样。
## 注意：get_rid() 是空的（脚本贴图拿不到底层 RID）；按 RID 做键的地方改用 A.tkey()（取 inner 的 RID）。

const PAD := 2

var inner: Texture2D
var w0 := 0
var h0 := 0
var n := 1
var fw := 0
var box := Rect2i()   # 每帧保留区（原帧坐标）


## 按各帧非透明并集裁；省不到 8% 或读不到像素返回 null（调用处照用原图）
static func make(img: Image, frames: int) -> Texture2D:
	if img == null or img.is_empty() or frames <= 0:
		return null
	var w := img.get_width()
	var h := img.get_height()
	if w % frames != 0:
		return null
	var f := w / frames
	var u := Rect2i()
	for i in frames:
		var ur: Rect2i = img.get_region(Rect2i(i * f, 0, f, h)).get_used_rect()
		if ur.size.x > 0:
			u = ur if u.size.x == 0 else u.merge(ur)
	if u.size.x <= 0:
		return null
	u = u.grow(PAD).intersection(Rect2i(0, 0, f, h))
	if float(u.size.x * u.size.y) > 0.92 * float(f * h):
		return null
	var out := Image.create(u.size.x * frames, u.size.y, false, Image.FORMAT_RGBA8)
	for i in frames:
		out.blit_rect(img, Rect2i(i * f + u.position.x, u.position.y, u.size.x, u.size.y), Vector2i(i * u.size.x, 0))
	return wrap_strip(ImageTexture.create_from_image(out), w, h, frames, u)


static func wrap_strip(t: Texture2D, w: int, h: int, frames: int, b: Rect2i) -> Texture2D:
	var ct = (load("res://scripts/render/crop_tex.gd") as GDScript).new()
	ct.inner = t
	ct.w0 = w
	ct.h0 = h
	ct.n = frames
	ct.fw = w / frames
	ct.box = b
	return ct


## 同一裁法、换一张小图（白剪影 / 镜像副本）
func with_inner(t: Texture2D, b := Rect2i(-1, -1, 0, 0)) -> Texture2D:
	return wrap_strip(t, w0, h0, n, box if b.position.x < 0 else b)


## 逐帧水平镜像（帧序不变）：保留区跟着镜像
func mirrored() -> Texture2D:
	var img: Image = inner.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for i in n:
		var fr := img.get_region(Rect2i(i * box.size.x, 0, box.size.x, box.size.y))
		fr.flip_x()
		out.blit_rect(fr, Rect2i(Vector2i.ZERO, fr.get_size()), Vector2i(i * box.size.x, 0))
	return with_inner(ImageTexture.create_from_image(out), Rect2i(fw - box.position.x - box.size.x, box.position.y, box.size.x, box.size.y))


func saved_bytes() -> int:
	return (w0 * h0 - inner.get_width() * inner.get_height()) * 4


func _get_width() -> int:
	return w0


func _get_height() -> int:
	return h0


func _has_alpha() -> bool:
	return true


func _has_mipmaps() -> bool:
	return false


func _get_mipmap_count() -> int:
	return 0


func _get_format() -> Image.Format:
	return Image.FORMAT_RGBA8


func _is_pixel_opaque(x: int, y: int) -> bool:
	var i := x / maxi(1, fw)
	var lx := x - i * fw - box.position.x
	var ly := y - box.position.y
	if lx < 0 or ly < 0 or lx >= box.size.x or ly >= box.size.y:
		return false
	return inner.is_pixel_opaque(i * box.size.x + lx, ly) if inner.has_method("is_pixel_opaque") else true


func _get_image() -> Image:
	var src: Image = inner.get_image()
	if src == null or src.is_empty():
		return src
	src = src.duplicate()
	if src.is_compressed():
		src.decompress()
	var fmt := src.get_format()
	var full := Image.create(w0, h0, false, fmt)
	for i in n:
		full.blit_rect(src, Rect2i(i * box.size.x, 0, box.size.x, box.size.y), Vector2i(i * fw + box.position.x, box.position.y))
	return full


func _draw(ci: RID, pos: Vector2, modulate: Color, transpose: bool) -> void:
	_draw_rect_region(ci, Rect2(pos, Vector2(w0, h0)), Rect2(0, 0, w0, h0), modulate, transpose, true)


func _draw_rect(ci: RID, rect: Rect2, _tile: bool, modulate: Color, transpose: bool) -> void:
	_draw_rect_region(ci, rect, Rect2(0, 0, w0, h0), modulate, transpose, true)


func _draw_rect_region(ci: RID, rect: Rect2, src: Rect2, modulate: Color, transpose: bool, clip_uv: bool) -> void:
	if src.size.x == 0.0 or src.size.y == 0.0 or inner == null:
		return
	var rid := inner.get_rid()
	# 源矩形可能跨帧（整条预览）：逐帧求交
	var i0 := maxi(0, floori(minf(src.position.x, src.end.x) / fw))
	var i1 := mini(n - 1, floori((maxf(src.position.x, src.end.x) - 0.0001) / fw))
	var s := src.abs()
	for i in range(i0, i1 + 1):
		var keep := Rect2(i * fw + box.position.x, box.position.y, box.size.x, box.size.y)
		var c := s.intersection(keep)
		if c.size.x <= 0.0 or c.size.y <= 0.0:
			continue
		var isrc := Rect2(c.position - keep.position + Vector2(i * box.size.x, 0), c.size)
		var d0 := c.position - s.position
		var dst: Rect2
		if transpose:
			var kx := rect.size.x / s.size.y
			var ky := rect.size.y / s.size.x
			dst = Rect2(rect.position + Vector2(d0.y * kx, d0.x * ky), Vector2(c.size.y * kx, c.size.x * ky))
		else:
			var sx := rect.size.x / s.size.x
			var sy := rect.size.y / s.size.y
			dst = Rect2(rect.position + Vector2(d0.x * sx, d0.y * sy), Vector2(c.size.x * sx, c.size.y * sy))
		RenderingServer.canvas_item_add_texture_rect_region(ci, dst, rid, isrc, modulate, transpose, clip_uv)

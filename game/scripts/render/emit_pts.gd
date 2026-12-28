extends RefCounted
## 重画帧条的发光层（<帧条名>_emit，同帧索引、同原点）→ 每帧的发光点表，给 render/world.gd _emit_pts 用（docs/50 §54.19）。
## 原来在第一次画到那条帧条的当帧现读图、逐像素扫，一条 5–20 毫秒，Boss 换动作、新怪第一次出现都会顿一下。现在：
##   · 扫描改成一次取整帧的字节，只走有像素的那一块，点表逐位相同
##   · 开局后由 run/click_warm.gd 一帧一条提前算好（图在后台线程读，扫描在主线程）；没赶上的照旧当场算
##   · 发光层贴图算完点表就没人再用，不留在贴图缓存里（网页版原来就这样）
const A = preload("res://scripts/art.gd")
const D = preload("res://scripts/data.gd")

## 帧条名 → [按几帧切, 点表, 画过没有]；点表 = 每帧至多 4 个 [重心, 颜色, 帧尺寸, 像素密度]，没有发光层 = []。演示局和正局共用。
## 帧数以第一次画的那次为准（原来的缓存就是这样）：提前算的帧数对不上就按画的那次重算
static var _done := {}


## 这条帧条的点表；frames = 调用处按几帧切
static func of(name: String, frames: int) -> Array:
	var got = _done.get(name)
	if got == null or not got[2]:
		var n: int = maxi(1, frames)
		if got == null or int(got[0]) != n:
			got = [n, _read(name, n), true]
			_done[name] = got
		got[2] = true
	return got[1]


## 提前算（click_warm.gd）
static func warm(name: String, frames: int) -> void:
	if not _done.has(name):
		_done[name] = [frames, _read(name, frames), false]


static func _read(name: String, n: int) -> Array:
	var tx: Texture2D = A.tex(name + "_emit", false) if A.has_override(name + "_emit") else null
	if tx == null:
		return []
	var img: Image = tx.get_image()
	if img == null or img.is_empty():
		return []
	if img.is_compressed():
		img.decompress()
	return scan(img, n, A.hires_of(tx))


## 每帧取发光像素（不透明度过半）按 6 美术像素格归并，取像素最多的至多 4 团的重心；颜色 = 那一格里先扫到的像素
static func scan(img: Image, n: int, dens: float) -> Array:
	var out: Array = []
	var fw: int = img.get_width() / n
	var fh: int = img.get_height()
	var cell: int = int(6.0 * dens)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	for fi in n:
		var fr: Image = img.get_region(Rect2i(fw * fi, 0, fw, fh))
		var ur: Rect2i = fr.get_used_rect()
		var d: PackedByteArray = fr.get_data()
		var cl := {}
		for y in range(ur.position.y, ur.end.y):
			var o: int = (y * fw + ur.position.x) * 4 + 3
			for x in range(ur.position.x, ur.end.x):
				if d[o] >= 128:   # 128 / 255 = 0.502，同原来的 a >= 0.5
					var key := Vector2i(x / cell, y / cell)
					var a = cl.get(key)
					if a == null:
						cl[key] = [1, float(x), float(y), fr.get_pixel(x, y)]
					else:
						a[0] += 1
						a[1] += float(x)
						a[2] += float(y)
				o += 4
		var lst: Array = cl.values()
		lst.sort_custom(func(p, q): return p[0] > q[0])
		var fpts: Array = []
		for k in mini(4, lst.size()):
			fpts.append([Vector2(lst[k][1] / lst[k][0], lst[k][2] / lst[k][0]), lst[k][3], Vector2(fw, fh), dens])
		out.append(fpts)
	return out


## 本主题的敌人里有发光层、还没算过点表的帧条：[[帧条名, 帧数, 发光层图的路径]…]。没登记帧数的不列（画到时当场算）
static func todo() -> Array:
	var bases: Array = []
	for k in D.ENEMIES:
		if not bases.has(str(D.ENEMIES[k].tex)):
			bases.append(str(D.ENEMIES[k].tex))
	var out: Array = []
	A.has_override("e_")   # 贴图索引还没读过就先读
	for k in A._index:
		var s := str(k)
		if not s.begins_with("e_") or not (s.ends_with("_emit") or s.ends_with("_emit@2x")):
			continue
		var nm: String = s.trim_suffix("@2x").trim_suffix("_emit")
		var fr: int = A.enemy_frames(nm, 0)
		if fr > 0 and not _done.has(nm) and bases.any(func(b): return nm == b or nm.begins_with(b + "_")):
			out.append([nm, fr, str(A._index[k])])
	return out

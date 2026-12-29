extends RefCounted

const BossDraw = preload("res://scripts/render/boss_bullet_draw.gd")
const Bal = preload("res://scripts/core/balance.gd")

class Canvas:
	var submissions := []
	func draw_texture_rect_region(tex, rect, region, color) -> void:
		submissions.append([tex.get_instance_id(), rect, region, color])

class Run extends Canvas:
	var bosses := []
	var ebullets := []
	var draw_off := Vector2.ZERO
	var optical_on := false
	var prof_on := false   # 12-01：boss_bullet_draw 加了 --prof 细分（sami-enemy-fx fedb4e98a），桩跟上
	var t := 0.0
	var spawner: Object
	var world: Object
	var shots: Object   # render/bullet_true_r（12-23 起缺省开）按判定半径挑弹形
	var wcv: Object
	var _tbb = preload("res://scripts/render/tri_batch.gd").new()   # 掉光粒子往世界的合批里交（render/boss_spark.gd）
	func is_final_boss_type(kind: String) -> bool:
		return kind == "paranoia"
	func hit_r(b: Dictionary) -> float:
		return float(b.r)
	func size_k(b: Dictionary) -> float:   # 弹体整体倍率，同 shot_pool.size_k：烘好的图集按收小后的尺寸出，桩也得照着要
		var t: String = str(b.get("src_type", ""))
		return Bal.v("boss/bullet_size_%s" % t, Bal.v("boss/bullet_size", 1.0)) if b.get("boss", false) else 1.0
	func vis_r(b: Dictionary) -> float:
		return (float(b.r) + 3.0) * size_k(b) - 3.0
	func mobile_cap() -> bool:
		return true
	func view_rect(_margin: float) -> Rect2:
		return Rect2(-100, -100, 200, 200)
	func wd_new(_bit: int) -> bool:
		return false
	func tb_flush() -> void:
		pass
	func prof_add(_k: String, t0: int) -> int:
		return t0
	func tb_circle(_pos, _r, _color, _scale, _sides) -> void:
		pass

## 预先烘好的图集（docs/453 §7）和缺图时现画的图集，两条路都要能放掉
static func run(check: Callable) -> void:
	_run(check, true)
	_run(check, false)


static func _pixels(A: Dictionary) -> PackedByteArray:
	var im: Image = A.img if A.img != null else (A.tex as Texture2D).get_image()
	return im.get_data()


static func _run(check: Callable, baked: bool) -> void:
	var g := Run.new()
	g.spawner = g
	g.world = g
	g.shots = g
	g.wcv = g
	var top := Canvas.new()
	var d = BossDraw.new(g)
	d.use_baked = baked
	d.warm("carmen")
	d._release_idle_atlases()
	check.call(d._atlas.has("carmen"), "queued cells retain atlas")
	while not d._queue.is_empty():
		d._pump(3)
	g.bosses = [{"type": "carmen", "dead": false}]
	g.t = 5.0
	d.frame(null)
	check.call(d._atlas.has("carmen"), "live boss retains atlas")
	var b := {"src_type": "carmen", "boss": true, "r": 6.0, "pos": Vector2.ZERO, "life": 2.0}
	g.ebullets = [b]
	d.draw(g)
	var first: Array = g.submissions.duplicate()
	check.call(first.size() == 2 and first[0][0] == first[1][0], "boss projectile submits its shadow and one shell from one texture")
	check.call(d.made.is_empty() == baked, "baked atlas draws nothing at run time")
	g.bosses.clear()
	b.hidden = true
	d.world_atlases.clear()
	d._release_idle_atlases()
	check.call(d._atlas.has("carmen"), "hidden surviving bullet retains atlas")
	b.hidden = false
	g.wcv = top
	d.draw(g)
	check.call(first == top.submissions, "orphan projectile submits identical texture, geometry and modulation")
	g.wcv = g
	d.draw(g)
	g.ebullets.clear()
	d.top_atlases.clear()
	d._release_idle_atlases()
	check.call(d._atlas.has("carmen"), "unfinished world canvas retains atlas")
	g.ebullets = [b]
	g.wcv = top
	d.draw(g)
	g.ebullets.clear()
	d.world_atlases.clear()
	d._release_idle_atlases()
	check.call(d._atlas.has("carmen"), "unfinished upper canvas retains atlas")
	d.top_atlases.clear()
	var pixels: PackedByteArray = _pixels(d._atlas.carmen)
	var image_ref: WeakRef = weakref(d._atlas.carmen.img)
	var texture_ref: WeakRef = weakref(d._atlas.carmen.tex)
	d.warm("paranoia")
	while not d._queue.is_empty():
		d._pump(3)
	g.t = 10.0
	d.frame(null)
	check.call(not d._atlas.has("carmen") and not d._warmed.has("carmen"), "idle mid boss retired on mobile sweep")
	check.call(image_ref.get_ref() == null and texture_ref.get_ref() == null, "CPU image and texture released")
	check.call(d._atlas.has("paranoia"), "final boss atlas retained")
	d.warm("carmen")
	while not d._queue.is_empty():
		d._pump(3)
	check.call(pixels == _pixels(d._atlas.carmen), "rewarmed atlas pixels match")
	g.spawner = null
	g.world = null
	g.shots = null
	g.wcv = null

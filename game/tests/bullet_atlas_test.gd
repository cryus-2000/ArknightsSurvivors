extends Node
## 烘好的弹体图集（render/boss_bullet_draw.gd，docs/453 §7）：战斗里只贴图、不现算。
##   godot --headless --path game res://tests/bullet_atlas_test.tscn                逐格重画一遍比对：缺格、和代码画的不一样都算失败
##   godot --headless --path game res://tests/bullet_atlas_test.tscn -- --write     重烘（改了弹形 / 色带 / 小怪弹登记之后跑，再 --import 一次、跑 tools/asset_index.py）
## 全部通过时打印 "BULLET ATLAS failures=0"
const BB = preload("res://scripts/render/boss_bullet_draw.gd")
const MechFx = preload("res://themes/sami/mech/mech_fx.gd")
const Foes = preload("res://scripts/run/contract_foes.gd")
const DIR := "res://art/fx/bul"
const W := 512
## 实战里量到、单看出场预排推不出来的大小（tests/bullet_size_test 会报缺了谁）：类型 → [[弹形, 半径], …]
const USE := {"knight_boss": [["splint", 9.0], ["splint", 4.0], ["lump", 14.0]], "blade": [["qi", 11.0]], "wanderer": [["qi", 11.0]], "immortal": [["crescent", 8.25], ["crescent", 6.75]], "cresson": [["petal", 7.0]], "khan": [["cinder", 7.0]], "lion": [["dial", 7.3]], "lead": [["thorn", 8.0]], "vine": [["twig", 10.0]], "vine2": [["twig", 10.0]], "izumik": [["pearl", 8.0], ["roe", 8.0], ["roe", 9.0], ["roe", 13.0], ["barb", 9.0], ["barb", 13.0], ["barb", 15.0]]}
var g
var write := false
var failures := 0


func _ready() -> void:
	write = OS.get_cmdline_user_args().has("--write")
	AudioServer.set_bus_mute(0, true)
	g = load("res://game.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.set_process(false)
	var bb = BB.new(g)
	bb.use_baked = false
	bb._true_r = true
	var deep: Array = bb.TYPES.duplicate() + ["mob"]
	var out := {}
	Foes.reg_bullets(bb)
	deep.append("cc_sniper")
	for t in deep:
		_one(bb, t, out)
	MechFx.reg_bullets(bb)
	for t in bb.TYPES:
		if not deep.has(t):
			_one(bb, t, out)
	if write:
		var f := FileAccess.open(BB.BAKED, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "", true).replace('},"', '},\n"') + "\n")
		f.close()
	print("BULLET ATLAS failures=%d" % failures)
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures > 0 else 0)


## 一类弹要的格：没有最终 Boss 在场、有最终 Boss 在场（判定系数不同，弹画多大也跟着不同）各问一遍，再加实战量到的
func _groups(bb, t: String) -> Array:
	var keep: Array = g.bosses
	var gs := {}
	for bs in [[], [{"type": "izumik", "dead": false}]]:
		g.bosses = bs
		for q in bb.needs(t, USE.get(t, [])):
			gs["%s|%d" % [q[0], roundi(float(q[1]) * 10.0)]] = [q[0], float(q[1])]
	g.bosses = keep
	return gs.values()


func _one(bb, t: String, out: Dictionary) -> void:
	var gs: Array = _groups(bb, t)
	if write:
		_bake(bb, t, gs, out)
		return
	var B: Dictionary = BB.baked().get(t, {})
	var path := ProjectSettings.globalize_path("%s/bul_%s.png" % [DIR, t])
	var im: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if B.is_empty() or im == null:
		return _fail("%s：没有烘好的图集" % t)
	im.convert(Image.FORMAT_RGBA8)
	bb.use_baked = true
	var A: Dictionary = bb._new_atlas(t)
	bb.use_baked = false
	var bad := 0
	var miss := {}
	var n := 0
	for q in gs:
		var core: bool = not BB._NO_CORE.has(q[0])
		for ph in BB._phases(q[0]):
			for di in (BB.DIRS if BB._directional(q[0]) else 1):
				var k: int = bb._key(q[0], q[1], di, ph, false)
				if not A.cells.has(k):
					miss["%s %.1f" % [q[0], q[1]]] = true
					continue
				var pair: Array = bb._make(t, q[0], q[1], di, ph)
				for ci in (2 if core else 1):
					n += 1
					var rc: Rect2 = A.cells[k + ci]
					if im.get_region(Rect2i(rc)).get_data() != (pair[ci] as Image).get_data():
						bad += 1
	if not miss.is_empty():
		_fail("%s：图集里缺 %s" % [t, "、".join(PackedStringArray(miss.keys()))])
	if bad > 0:
		_fail("%s：%d / %d 格和现在的画法不一样，要重烘（-- --write）" % [t, bad, n])
	print("%s %d 格 %dx%d" % [t, n, im.get_width(), im.get_height()])


func _bake(bb, t: String, gs: Array, out: Dictionary) -> void:
	var cs := []
	var put := []      # [图, x, y]
	var x := 0
	var y := 0
	var row := 0
	gs.sort_custom(func(a, b): return float(a[1]) > float(b[1]) or (float(a[1]) == float(b[1]) and str(a[0]) < str(b[0])))
	for q in gs:
		var core: bool = not BB._NO_CORE.has(q[0])
		var dirs: int = BB.DIRS if BB._directional(q[0]) else 1
		var phs: int = BB._phases(q[0])
		var xy := []
		var w := 0
		for ph in phs:
			for di in dirs:
				var pair: Array = bb._make(t, q[0], q[1], di, ph)
				for ci in (2 if core else 1):
					w = pair[ci].get_width()
					if x + w > W:
						x = 0
						y += row
						row = 0
					put.append([pair[ci], x, y])
					xy.append_array([x, y])
					x += w
					row = maxi(row, w)
		cs.append([q[0], roundi(float(q[1]) * 10.0), w, dirs, phs, 1 if core else 0, xy])
	var h := y + row
	var im := Image.create(W, h, false, Image.FORMAT_RGBA8)
	for p in put:
		im.blit_rect(p[0], Rect2i(0, 0, p[0].get_width(), p[0].get_height()), Vector2i(p[1], p[2]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var path := ProjectSettings.globalize_path("%s/bul_%s.png" % [DIR, t])
	if im.save_png(path) != OK:
		_fail("%s 存不下" % t)
	out[t] = {"h": h, "c": cs}
	print("%s %d 格 %dx%d %.1f KB" % [t, put.size(), W, h, FileAccess.get_file_as_bytes(path).size() / 1024.0])


func _fail(s: String) -> void:
	failures += 1
	print("FAIL ", s)

extends Node
## 光感 + 粒子感体检（docs/270）：同 elite_demo_shot（图鉴演示放进 SubViewport 连拍），另外每帧量一次特效的「光 / 颗粒」账：
##   FXA <帧> <g.t> new=<材质:颗数,…> life=<新颗粒平均寿命> sz=<新颗粒平均边长> alive=<在场颗粒> L=<新灯 半径/强度/寿命;…>
##       gr=<fx_grains 在场颗粒> gnew=<fx_grains 新颗粒> sp=<新火星> gl=<fx_grains 新灯> glow=<发光点总数> emit=<px_plane emit 点数>
## 只读不改：新颗粒 / 新灯靠在条目尾部加一个标记认出（画面层数据，不进玩法、TRACE 不变）。
##   godot --path game --fixed-fps 30 res://tests/fx_audit_shot.tscn -- --shot_op=<id> --shot_stage=2 --shot_mode=3 --shot_dir=<目录>
##         [--shot_start=秒 --shot_every=帧 --shot_n=张 --shot_w=1280 --shot_h=720] [--bal=…]

var vp: SubViewport
var game: Node
var frames := 0
var saved := 0
var dir := ""
var start := 2.0
var every := 1
var n := 120
var _emit_a := 0.8


func _ready() -> void:
	var op := "skadi"
	var stage := 2
	var mode := -1
	var w := 1280
	var h := 720
	var walk := false
	var hold := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot_op="):
			op = a.substr(10)
		elif a.begins_with("--shot_stage="):
			stage = int(a.substr(13))
		elif a.begins_with("--shot_mode="):
			mode = int(a.substr(12))
		elif a.begins_with("--shot_dir="):
			dir = a.substr(11)
		elif a.begins_with("--shot_start="):
			start = float(a.substr(13))
		elif a.begins_with("--shot_every="):
			every = maxi(1, int(a.substr(13)))
		elif a.begins_with("--shot_n="):
			n = int(a.substr(9))
		elif a.begins_with("--shot_w="):
			w = int(a.substr(9))
		elif a.begins_with("--shot_h="):
			h = int(a.substr(9))
		elif a == "--shot_walk=1":
			walk = true   # 技能期间也上下来回走（同 elite_demo_shot，验收边跑边射）
		elif a.begins_with("--shot_hold="):   # 技能放出后停多久再重置（看永续技能常驻样子）
			hold = float(a.substr(12))
	DirAccess.make_dir_recursive_absolute(dir)
	vp = SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.handle_input_locally = false
	add_child(vp)
	game = load("res://game.tscn").instantiate()
	game.demo_op = op
	game.demo_nodes = -1
	game.demo_sys.configure(stage, mode)
	game.demo_sys.walk_force = walk
	if hold > 0.0:
		game.demo_sys.hold_s = hold
	vp.add_child(game)
	_emit_a = float(preload("res://scripts/core/balance.gd").v("fx/px_plane_emit", 0.8))


func _probe() -> String:
	var g = game
	var newm := {}
	var lsum := 0.0
	var ssum := 0.0
	var nn := 0
	var alive := 0
	var ls: Array = []
	if g.has_meta("fx_recipe"):
		var R = g.get_meta("fx_recipe")
		alive = R.parts.size()
		for q in R.parts:
			if q.has("_fxa"):
				continue
			q["_fxa"] = 1
			newm[q.m] = int(newm.get(q.m, 0)) + 1
			lsum += float(q.life)
			ssum += float(q.sz)
			nn += 1
		for L in R.lights:
			if L.size() > 7:
				continue
			L.append(1)
			ls.append("%d/%.2f/%.2f/%s" % [int(L[1]), float(L[5]), float(L[4]), (L[2] as Color).to_html(false)])
	var gr := 0
	var gnew := 0
	var gtn := {}
	var sp := 0
	var gl := 0
	if "optical" in g and g.optical != null and g.optical.grains != null:
		var G = g.optical.grains
		gr = G.pos.size()
		for i in G.life.size():
			if G.life[i] == G.lmax[i] and G.delay[i] <= 0.0:
				gnew += 1
				var tn: String = str(G._names[int(G.tpl[i])]) if int(G.tpl[i]) >= 0 and int(G.tpl[i]) < G._names.size() else "?"
				gtn[tn] = int(gtn.get(tn, 0)) + 1   # 新颗粒按模板名分（查来源，docs/262 §10）
		for s in G.sparks:
			if s.size() > 6:
				continue
			s.append(1)
			sp += 1
		for L in G.lights:
			if L.size() > 5:
				continue
			L.append(1)
			gl += 1
	var glow := 0
	var emit := 0
	var gc = g.glow_cur if "glow_cur" in g else []
	for q in gc:
		if q.size() == 4:   # 一张帧条的整批点（fx_pxplane._emit）
			glow += q[0].size()
			for c in q[2]:
				if absf(c.a - _emit_a) < 0.002:
					emit += 1
			continue
		glow += 1
		if absf((q[2] as Color).a - _emit_a) < 0.002:
			emit += 1
	var ns: Array = []
	for k in newm:
		ns.append("%s:%d" % [k, newm[k]])
	var gts: Array = []
	for k2 in gtn:
		gts.append("%s:%d" % [k2, gtn[k2]])
	var lz := {}   # 场上的激光件 / 颗粒化帧条（查 slash 颗粒来源，docs/262 §10）
	if "fx" in g and g.fx is Array:
		for f in g.fx:
			var fk: String = str(f.get("kind", ""))
			if fk in ["beam", "bbeam", "tracer"]:
				lz[fk] = int(lz.get(fk, 0)) + 1
			elif fk == "sprite" and str(f.get("name", "")) == "fx_slash_heavy_deep":
				lz["shd"] = int(lz.get("shd", 0)) + 1
	if "squad" in g and g.squad != null:
		for o2 in g.squad.ops:
			lz["op_" + str(o2.id) + "@" + str(o2.anim_state().get("kind", ""))] = 1   # 本体当前帧条（查技能期间换动作）
			for f2 in o2.get("pfx") if o2.get("pfx") is Array else []:
				if str(f2.get("kind", "")) == "line" and f2.get("laser", false):
					lz["lzline_" + str(o2.id)] = int(lz.get("lzline_" + str(o2.id), 0)) + 1
	for k3 in lz:
		gts.append("%s:%d" % [k3, lz[k3]])
	return "FXA %d %.3f new=%s life=%.2f sz=%.1f alive=%d L=%s gr=%d gnew=%d sp=%d gl=%d glow=%d emit=%d gt=%s" % [
		Engine.get_process_frames(), float(g.t), ",".join(ns) if ns.size() else "-", lsum / maxf(1, nn), ssum / maxf(1, nn), alive,
		";".join(ls) if ls.size() else "-", gr, gnew, sp, gl, glow, emit, ",".join(gts) if gts.size() else "-"]


func _process(_dt: float) -> void:
	frames += 1
	if game != null and game.is_inside_tree() and "t" in game:
		print(_probe())
	if frames < int(start * 30.0):
		return
	if (frames - int(start * 30.0)) % every != 0:
		return
	if dir != "":
		vp.get_texture().get_image().save_png(dir + "/f_%04d.png" % saved)
	print("FXSHOT %d %d" % [saved, Engine.get_process_frames()])
	saved += 1
	if saved >= n:
		get_tree().quit()

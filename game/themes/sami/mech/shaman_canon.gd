extends "res://scripts/render/canon/canon_moves.gd"
## 「陷落雪祀」「空洞雪祀」的画面（照原作改，docs/448 §15）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里它没有脸，是一个黑洞；手里一根枯枝长杖，杖头垂一根黑绳，绳上挂着骨珠、骨管，绳端是一只根爪——普攻就是把这根绳甩出去，在几个目标之间跳。
## 每一招都从这根绳和「没有树的部族」长出来：寒链 = 绳甩到一个个躯壳身上；无树之部 = 六根歪斜的部族木桩拉着绳往里收；枯枝结霜 = 黑枯枝顶出雪面；
## 根爪牵行 = 根爪抓地、把自己拽过去；寒灾 = 夹着黑雪的雪浪，两排木桩之间是活路；虚无道标 = 四根图腾桩的黑洞脸依次睁开；反自然馈赠 = 根爪攥着的一团光。
## 伤人的边：冰靛 → 冷白。金色只给对玩家有利的：活路、能截下来的馈赠、净树的进度、它冻僵的时候。判定没有缺口的，边不许断。
## shaman.gd 的每条预警带 sc 标记，这里按标记画。小件烘在 fx/shaman/canon.png（tools/sami_shaman_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const PATH := "res://themes/sami/fx/shaman/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"rope": [0, 0, 240, 18, 2],
	"ftree": [0, 18, 80, 100, 3],
	"roll": [240, 18, 44, 40, 4],
	"bough": [240, 58, 44, 26, 4],
	"flake": [416, 58, 10, 10, 4],
	"shell": [416, 68, 12, 12, 4],
	"gift": [240, 84, 22, 22, 4],
	"chip": [328, 84, 10, 10, 4],
	"stake": [0, 118, 30, 58, 4],
	"totem": [120, 118, 30, 66, 3],
	"fallen": [210, 118, 54, 24, 2],
	"snag": [318, 118, 42, 46, 4],
	"twig": [210, 142, 18, 24, 6],
	"rime": [210, 166, 50, 34, 4],
	"vapor": [410, 166, 20, 36, 5],
}
const FOOT := {"stake": Vector2(15, 54), "totem": Vector2(15, 62), "fallen": Vector2(24, 20), "snag": Vector2(21, 42), "twig": Vector2(9, 21), "rime": Vector2(25, 17), "vapor": Vector2(10, 33), "ftree": Vector2(40, 97), "roll": Vector2(21, 36)}

const LO := Color8(52, 58, 190)      # 伤人的边：冰靛起，越近越冷白
const HI := Color8(240, 244, 255)
const FILL := Color(0.07, 0.08, 0.26)
const ICE := [Color8(255, 255, 255), Color8(206, 220, 250), Color8(134, 152, 226), Color8(70, 78, 178), Color8(26, 28, 84)]
const BLK := [Color8(10, 8, 16), Color8(40, 40, 92), Color8(150, 162, 236)]   # 深缝：芯、边、刚裂开时的边
const VIO := [Color8(206, 140, 255), Color8(134, 62, 206), Color8(70, 28, 118)]
const GOLD := Color(0.957, 0.753, 0.306)
const SPLAT := [Color8(58, 66, 118), Color8(120, 138, 196), Color8(226, 234, 252)]   # 冻炸了甩出来的：露出来的冻土影、碎冰、雪
const GLARE := Color(0.42, 0.68, 1.2)     # 冰里透出来的冷光

var items: Array = []      # 这一帧立着的东西 [格子, 哪一格, 点, 颜色, 翻不翻, 埋着几纹素]：攒齐了按前后排好再画
var ropes: Array = []      # 这一帧压在队长前面的绳
var ices: Array = []       # 冒出来又沉下去的一丛 {c: [[点, 格子, 哪一格, 翻不翻]…], t0, life}
var frosts: Array = []     # 结了霜的一片地 {p, r, t0, life, sd}
var rimes: Array = []      # 贴着地绽开的霜花 [点, 几时, 几秒, 翻不翻]
var vapors: Array = []     # 地缝里冒上来的寒气 [点, 几时, 几秒, 翻不翻, 往哪边飘]
var drags: Array = []      # 根爪拖出来的三道抓痕 {a, b, t0, life, sd}
var snaps: Array = []      # 崩断的绳 {a, b, t0, k, h: 离地多高}
var boughs: Array = []     # 长满了的枯枝 {p, lanes, t0, k, sd}
var beams: Array = []      # 道标打下来的影子 {a, b, t0}
var gale_t := 0.0          # 寒灾：下一把雪块几时甩出来
var hit_t := -9.0          # 上一次落杖 / 出手的时刻
var kick_id := -1
var seen_e := {}           # 每只看到哪儿了
var act2 := false          # 场上有进了二幕的：天上飘黑雪


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"chip": true, "shell": true, "flake": true}
	chunk_glow = {"chip": true}
	hot = [ICE[0], ICE[2], ICE[3]]   # 裂缝里的冷光：白 → 浅靛 → 深靛，再暗成黑缝


func busy() -> bool:
	return not (ices.is_empty() and rimes.is_empty() and vapors.is_empty() and frosts.is_empty() and drags.is_empty() and snaps.is_empty() and boughs.is_empty() and beams.is_empty() and waves.is_empty()
		and chunks.is_empty() and stars.is_empty() and not hit.busy())


static func kind(e) -> int:
	return 1 if e is Dictionary and str(e.get("type", "")) == "shaman2" else 0


func wave_pal(q: Dictionary) -> Array:
	if q.get("gold", false):
		return [Color(1.3, 1.2, 0.8), Color(1.3, 1.15, 0.7), Color(1.1, 0.9, 0.42), Color(GOLD, 0.8), Color8(140, 96, 40)]
	return [Color(1.2, 1.22, 1.35), Color(1.2, 1.24, 1.35), ICE[1], ICE[2], ICE[3]]


func side(e: Dictionary) -> float:
	var a: float = float(e.get("act_fx", 0.0))
	if a != 0.0 and g.t < float(e.get("act_until", 0.0)) + 0.4:
		return a   # 这一招点名了脸朝哪边
	return 1.0 if float(e.get("fx", 1.0)) >= 0.0 else -1.0


## 杖头（绳从这里垂下来）
func tip(e: Dictionary) -> Vector2:
	return feet(e) + Vector2(side(e) * 33.0, -72.0)


## ---- 三层：ground 预警下面，mid 预警上面单位下面，front 单位上面。es = 在场的雪祀
func ground(_fx, w, es: Array, now: float) -> void:
	begin(PATH)
	vr = w.view_rect(0.0)
	own = Vector2.INF
	items.clear()
	ropes.clear()
	for t in g.warns:   # 结算了的预警这里先接住，同一帧就长出来
		if t.done and not t.has("cr_b") and t.has("sc") and float(t.t) < float(t.dur) + 0.5:
			t["cr_b"] = true
			_burst(t, now)
	act2 = false
	for e in es:
		own = feet(e)
		act2 = act2 or e.has("sc_act2")
		_watch(e, now)
	_frosts(w, now)
	w.tb_flush()
	_rimes(now)
	_drags(w, now)
	for e in es:
		_tree_ground(w, e, now)
		_gale_ground(w, e, now)
		_cage_ground(w, e, now)
		_gift_ground(w, e, now)
		_pre_chorus(w, e, now)
	w.tb_flush()


func mid(_fx, w, es: Array, now: float) -> void:
	w.tb_flush()
	fore.clear()
	stars_draw(w, now, BLK)
	_waves(w, now)
	_beams(w, now)
	_boughs(now)
	for e in es:
		_pull_rope(e, now)
		_swing(w, e, now, false)
		_trees(w, e, now)
		_cage(w, e, now)
		_beacons(e, now)
		_gale(e, now)
		_frozen(e, now)
	_ices(now)
	_vapors(now)
	_snaps(w, now, false)
	_put_all()
	clods_draw(w, now)
	_chunks(w, now)


func front(_fx, w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for r in ropes:
		_cord(r[0], r[1], r[2], r[3], r[4], r[5])
	_snaps(w, now, true)
	for e in es:
		_swing(w, e, now, true)
		_links(w, e, now)
		_gale_air(w, e, now)
		_balls(w, e, now)
	if act2:
		_black_snow(now)
	w.tb_flush()


func put(cell: String, i: int, p: Vector2, mod: Color, flip := false, up := 1.0) -> void:
	if float(CELLS[cell][3]) * up >= 6.0 and seen(p, 200.0):   # 只剩薄薄一条就不画了（雪面上一道白印，看不出是什么）
		items.append([cell, i, p, mod, flip, float(CELLS[cell][3]) * (1.0 - clampf(up, 0.0, 1.0))])


func _put_all() -> void:
	items.sort_custom(func(x, y): return (x[2] as Vector2).y < (y[2] as Vector2).y)
	for q in items:
		stand(q[0], q[1], q[2], FOOT[q[0]], q[3], q[4], q[5])
	items.clear()


## ==== 盯着它在干什么：登场、进二幕、落杖、围笼收到底、冻住 / 解冻
func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if not seen_e.has(id):
		seen_e[id] = {"act": -9.0, "drum": -9.0, "cage": {}, "ice": false, "tr": [], "tr_t": 0.0}
		if float(e.get("age", 0.0)) < 1.5:
			_arrive(feet(e), 120.0, kind(e), now, 2.0)
	var d: Dictionary = seen_e[id]
	if float(e.get("sc_act2", INF)) <= now and float(e.sc_act2) > float(d.act):
		d.act = float(e.sc_act2)
		if now - float(e.sc_act2) < 0.3:
			_arrive(feet(e), 170.0, kind(e), now, 3.0)
	var dr = e.get("drum")
	if dr is Dictionary and now >= float(dr.t) and float(d.drum) != float(dr.t):
		d.drum = float(dr.t)
		if now - float(dr.t) < 0.2:
			_thump(e, dr, now)
	var cg = e.get("cage")
	if cg is Dictionary:
		d.cage = cg
	elif not (d.cage as Dictionary).is_empty():
		if now - float(d.cage.t0) < 1.5 and now - float(d.cage.t0) > 1.1:
			_cage_snap(d.cage, kind(e), now)
		d.cage = {}
	var tr: Array = d.tr   # 冲出去 / 跳开：身后几道冰靛残影，脚下一路犁起雪
	if e.get("kb_self", false) and (e.kb as Vector2).length() > 150.0:
		if tr.is_empty() or (tr[-1] as Vector2).distance_to(e.pos) > 30.0:
			tr.append(e.pos)
			d.tr_t = now
			clod(feet(e), 3, -(e.kb as Vector2).normalized(), 170.0, 190.0)
			if tr.size() > 5:
				tr.pop_front()
	elif not tr.is_empty() and now - float(d.tr_t) > 0.04:
		tr.pop_front()
		d.tr_t = now
	if tr.is_empty():
		e.erase("sfx_trail")
	else:
		e["sfx_trail"] = range(tr.size()).map(func(i): return [tr[i], 0.14 + 0.1 * float(i), ICE[3]])
	var br: bool = float(e.get("break_t", 0.0)) > 0.0
	if br:
		var hb: float = 0.5 + 0.5 * sin(now * 9.0)
		e["sfx_rim"] = Color(1.25 + 0.3 * hb, 0.9 + 0.2 * hb, 0.3, 0.9)
	elif e.has("sfx_rim"):
		e.erase("sfx_rim")
	if br != bool(d.ice):
		d.ice = br
		_throw(feet(e) + Vector2(0, -17), 6 if br else 12, Vector2.ZERO, 190.0, 320.0, "chip")
		clod(feet(e), 8 if br else 16, Vector2.ZERO, 190.0, 260.0, ICE)
		if br:
			frosts.append({"p": feet(e), "r": 58.0, "t0": now, "life": float(e.break_t) + 0.6, "sd": id})
		else:
			hit_t = now
			kick_id = id
	body_feel(e, now, _left(e, now), now - hit_t if kick_id == id else INF)


## 离下一次出手还有几秒（起手压低用）；没有 = INF
func _left(e: Dictionary, now: float) -> float:
	var o := INF
	for t in g.warns:
		if not t.done and str(t.get("sc", "")) in ["frost", "pull", "cage"] and is_same(t.owner, e):
			o = minf(o, float(t.dur) - float(t.t))
	var dr = e.get("drum")
	if dr is Dictionary and float(dr.t) > now and not dr.get("mute", false):
		o = minf(o, float(dr.t) - now)
	return o


func _strike(e, dir: Vector2, now: float, px: float) -> void:
	hit_t = now
	kick_id = int(e.id) if e is Dictionary else -1
	if dir != Vector2.ZERO:
		kick = {"d": dir, "t0": now}
	if px > 0.0:
		shake(px)


## 登场 / 进二幕：脚下的地冻裂开，寒气从缝里翻上来，黑雪跟着扬起来
func _arrive(p: Vector2, r: float, k: int, now: float, px: float) -> void:
	var sd: int = h2(int(p.x), int(p.y)) % 997
	stars.append([p, now, sd, r * 1.15, 1.5])
	frosts.append({"p": p, "r": r, "t0": now, "life": 2.4, "sd": sd})
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 30.0, "r1": r * 1.2, "t0": now, "dur": 0.36, "sd": sd})
	clod(p, 26, Vector2.ZERO, 320.0, 330.0, SNOW)
	_throw(p, 9, Vector2.ZERO, 240.0, 460.0, "flake" if k == 1 else "chip")
	for i in 11:
		var h: int = h2(sd, i)
		vapor(gp(p, r * (0.42 + float(h % 54) / 100.0), TAU * (float(i) + float(h / 54 % 60) / 100.0) / 11.0), now + 0.02 + 0.03 * float(h % 8), 0.7 + 0.04 * float(h % 6))
	for i in 3:
		rimes.append([gp(p, r * 0.66, TAU * (float(i) + 0.1 + float(h2(sd, i + 9) % 40) / 100.0) / 3.0), now + 0.03 * float(i), 1.9, i % 2 == 0])
	hit.light(p, r * 1.7, GLARE, 0.42)
	hit.splat(p, r * 1.15, now, sd, SPLAT, 1.4, 40)
	hit.frost_bits(p, 12, r)
	shake(px)


## 落杖：杖尾往地上一顿。重拍砸得深，轻拍一小下；第 4 拍只点一下
func _thump(e: Dictionary, dr: Dictionary, now: float) -> void:
	var heavy: bool = dr.get("heavy", false)
	var sfx = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")
	if sfx != null and int(dr.k) < 3:
		sfx.ensure(["sami_drum_heavy", "sami_drum_light"])
		sfx.play_at("sami_drum_heavy" if heavy else "sami_drum_light", e.pos, -4.0 if heavy else -9.0, 1.0, 0.03)   # 原作 bighammer / blunt 击中声降调
	if dr.get("mute", false):
		return   # 手上正做着别的招：只听见响
	var p: Vector2 = feet(e) + Vector2(side(e) * 28.0, 2.0)
	var sd: int = h2(int(now * 60.0), int(e.id)) % 997
	if int(dr.k) == 3 and not dr.get("big", false):
		clod(p, 3, Vector2.ZERO, 80.0, 150.0)
		return
	var big: bool = heavy or dr.get("big", false)
	stars.append([p, now, sd, 62.0 if big else 34.0, 0.7 if big else 0.4])
	clod(p, 12 if big else 5, Vector2.ZERO, 200.0 if big else 120.0, 260.0 if big else 190.0)
	if big:
		waves.append({"p": p, "a": 0.0, "half": PI, "r0": 12.0, "r1": 84.0, "t0": now, "dur": 0.26, "sd": sd})
		_throw(p, 3, Vector2.ZERO, 130.0, 300.0, "chip")
		hit.light(p, 128.0, GLARE, 0.34)   # 重拍才亮，轻拍只掉几块雪
		hit.splat(p, 62.0, now, sd, SPLAT, 1.1, 14)
	_strike(e, Vector2.ZERO, now, 1.4 if big else 0.0)


## ==== 预警 ====
## 返回 true = 画完了
func warn(_fx, w, t: Dictionary, k: float, sd: int) -> bool:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var kd: int = kind(t.get("owner"))
	match str(t.get("sc", "")):
		"part", "cage", "exit", "gale":   # 另有整块画的：围笼、活路、寒灾看 e.cage / e.sweeps，枯枝的外形由头一条一起画
			return true
		"chain":
			var r: float = float(t.r)
			var d: PackedVector2Array = disc(p, r, sd)
			fan_fill(w, p, d, Color(FILL, 0.18 + 0.24 * k))
			for i in 6:   # 霜从外往里结
				rag(w, crack(p, TAU * (float(i) + 0.3 + float(h2(sd, i) % 30) / 100.0) / 6.0, r * 0.96, r * (0.96 - 0.8 * ease_out(k)), sd + i, 0.5), 0.0, 1.0, 4.6, sd + i, [[1.0, Color(ICE[3], 0.9)], [0.5, ICE[1]]])
			fan_fill(w, p, disc(p, 5.0 + 9.0 * k, sd + 3, 1.0), Color(BLK[0], 0.75))   # 根爪要抓的那一点
			rim(w, d, k, LO, HI)
		"frost":
			var r: float = float(t.r)
			var d: PackedVector2Array = disc(p, r, sd)
			fan_fill(w, p, d, Color(FILL, 0.2 + 0.26 * k))
			for i in 7:
				rag(w, crack(p, TAU * (float(i) + 0.4) / 7.0, 3.0, r * 0.92, sd + i), 0.0, ease_out(k * 1.1), 5.0, sd + i, [[1.0, BLK[1]], [0.5, BLK[0]]])
			rim(w, d, k, LO, HI)
			put("snag", kd * 2 + sd % 2, p, lit(p), sd % 3 == 0, 0.1 + 0.34 * k)   # 枝梢先顶出来
		"boughs":
			if not t.has("sc_o"):
				t["sc_o"] = _outline(p, 30.0, t.lanes, float(t.wid), sd)
			fan_fill(w, p, t.sc_o, Color(FILL, 0.2 + 0.26 * k))
			rim(w, t.sc_o, k, LO, HI)
			w.tb_flush()
			_bough_set(p, t.lanes, kd, sd, ease_out(0.15 + k), Color.WHITE)
			put("snag", kd * 2 + sd % 2, p, lit(p), sd % 3 == 0, 0.44 + 0.56 * ease_out(k * 3.0))
		"pull":
			var L: float = float(t.len)
			_lane(w, p, a, L, float(t.wid), k, sd, Color(FILL, 0.2 + 0.22 * k), true, LO, HI)
			for i in 3:
				var f: float = fmod(k * 1.7 + float(i) / 3.0, 1.0)
				_chevron(w, p + Vector2.from_angle(a) * (L * (0.12 + 0.76 * f)), a, float(t.wid) * 0.5, Color(HI, 0.75 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
			var land: Vector2 = p + Vector2.from_angle(a) * (L - 22.0)
			if k > 0.34:   # 根爪抓住地了，雪往外裂
				for i in 5:
					rag(w, crack(land, a + PI + (float(i) - 2.0) * 0.5, 6.0, 44.0, sd + i), 0.0, ease_out((k - 0.34) * 4.0), 4.0, sd + i, [[1.0, BLK[1]], [0.5, BLK[0]]])
		"rope":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(FILL, 0.24 + 0.26 * k), false, LO, HI)
		"edge":
			var rem: float = float(t.dur) - float(t.t)
			var kk: float = clampf(1.0 - rem / 0.9, 0.0, 1.0)   # 四条边轮着来：轮到了才亮起来
			var L: float = float(t.len)
			_lane(w, p, a, L, float(t.wid), kk, sd, Color(FILL, 0.12 + 0.34 * kk), false, LO, HI)
			if kk > 0.0:   # 黑洞脸睁开，影子朝下一根桩打过去
				rag(w, _path(p, a, L, sd), 0.0, ease_out(kk * 1.05), float(t.wid) * 0.92, sd, [[1.0, Color(BLK[1], 0.75)], [0.62, Color(BLK[0], 0.9)]])
				for i in 3:
					var f: float = fmod(kk * 1.6 + float(i) / 3.0, 1.0)
					_chevron(w, p + Vector2.from_angle(a) * L * (0.12 + 0.76 * f), a, float(t.wid) * 0.8, Color(HI, 0.8 * kk * minf(1.0, minf(f, 1.0 - f) * 6.0)))
		_:   # 没标的：只画判定的样子
			match str(t.shape):
				"line": _lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(FILL, 0.3), false, LO, HI)
				"circle":
					fan_fill(w, p, disc(p, float(t.r), sd), Color(FILL, 0.3))
					rim(w, disc(p, float(t.r), sd), k, LO, HI)
				_: return false
	w.tb_flush()
	return true


## ==== 结算 ====
func _burst(t: Dictionary, now: float) -> void:
	var ow = t.get("owner")
	if ow is Dictionary and ow.get("dead", false):
		return
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var kd: int = kind(ow)
	var sd: int = h2(int(p.x) + int(a * 50.0), int(p.y)) % 9973
	match str(t.sc):
		"chain":
			var r: float = float(t.r)
			rimes.append([p, now, 0.85, sd % 2 == 0])   # 根爪抓住的那一点绽开一朵大霜花，旁边跟着开两朵小的
			for i in 2:
				rimes.append([gp(p, r * (0.8 + 0.06 * float(h2(sd, i) % 3)), TAU * (float(i) + 0.05 + float(h2(sd, i + 5) % 60) / 100.0) / 2.0), now + 0.04 + 0.03 * float(i), 0.7, i % 2 == 0])
			for i in 3:
				vapor(gp(p, r * 0.5, TAU * (float(i) + float(h2(sd, i + 11) % 60) / 100.0) / 3.0), now + 0.05 * float(i), 0.6)
			stars.append([p, now, sd, r * 0.95, 0.8])
			frosts.append({"p": p, "r": r * 0.8, "t0": now, "life": 1.5, "sd": sd})
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 16.0, "r1": r, "t0": now, "dur": 0.26, "sd": sd})
			clod(p, 14, Vector2.ZERO, 210.0, 280.0, SNOW)
			hit.light(p, r * 2.0, GLARE, 0.4)
			hit.splat(p, r * 1.2, now, sd, SPLAT, 1.3, 32)
			hit.frost_bits(p, 12, r)
			_throw(p, 6 if t.get("last", false) else 4, Vector2.ZERO, 190.0, 380.0, "chip")
			_strike(null, Vector2.ZERO, now, 2.4 if t.get("last", false) else 1.4)
		"frost":
			stars.append([p, now, sd, 62.0, 1.0])
			frosts.append({"p": p, "r": 62.0, "t0": now, "life": 2.0, "sd": sd})
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 10.0, "r1": float(t.r) * 1.2, "t0": now, "dur": 0.22, "sd": sd})
			clod(p, 12, Vector2.ZERO, 190.0, 300.0)
			_throw(p, 4, Vector2.ZERO, 150.0, 380.0, "chip")
			hit.light(p, float(t.r) * 2.0, GLARE, 0.38)
			hit.splat(p, float(t.r) * 1.15, now, sd, SPLAT, 1.3, 20)
			hit.frost_bits(p, 8, float(t.r))
			_strike(ow, Vector2.ZERO, now, 2.2)
		"boughs":
			boughs.append({"p": p, "lanes": t.lanes, "t0": now, "k": kd, "sd": sd})
			for l in t.lanes:
				var q: Vector2 = p + Vector2.from_angle(l[0]) * float(l[1])
				_throw(q, 1, Vector2.from_angle(l[0]), 190.0, 280.0, "chip")
				clod_line(p, q, 34.0, 130.0, ICE)
			ices.append({"c": [[p, "snag", kd * 2 + sd % 2, sd % 3 == 0]], "t0": now - 0.2, "life": 0.85})
			hit.light(p, 118.0, GLARE, 0.34)
			hit.frost_bits(p, 8, 60.0)
			shake(1.8)
		"pull":
			var b: Vector2 = p + d * (float(t.len) - 22.0)
			stars.append([p, now, sd, 64.0, 0.9])
			drags.append({"a": p, "b": b, "t0": now, "life": 2.0, "sd": sd})
			clod(p, 14, -d, 260.0, 280.0)
			clod_line(p + d * 40.0, b, 56.0, 170.0)
			hit.light(b, 124.0, GLARE, 0.36)
			hit.splat(b, 70.0, now, sd, SPLAT, 1.2, 16, -d)
			_strike(ow, -d, now, 2.6)
		"rope":
			var b: Vector2 = p + d * float(t.len)
			snaps.append({"a": p, "b": b, "t0": now, "k": kd, "h": 6.0})
			clod_line(p, b, 40.0, 160.0, ICE)
			for i in 4:
				_throw(p.lerp(b, 0.2 + 0.2 * float(i)), 1, Vector2.ZERO, 170.0, 300.0, "chip")
			for i in 2:
				hit.light(p.lerp(b, 0.3 + 0.4 * float(i)), 104.0, GLARE, 0.32)
			shake(1.8)
		"edge":
			var b: Vector2 = p + d * float(t.len)
			beams.append({"a": p, "b": b, "t0": now})
			for i in 11:   # 影子打过的地方裂开一道缝，寒气一股股翻上来，黑雪从缝里扬出来
				var h: int = h2(sd, i)
				var q: Vector2 = p.lerp(b, (float(i) + 0.4 + float(h % 40) / 100.0) / 11.4) + d.orthogonal() * (float(h / 40 % 14) - 7.0)
				vapor(q, now + 0.02 + 0.012 * float(h % 7), 0.5 + 0.04 * float(h % 5))
				if i % 3 == 1:
					_throw(q, 1, Vector2.ZERO, 120.0, 330.0, "flake")
			clod_line(p, b, 46.0, 150.0, ICE)
			for i in 2:
				hit.light(p.lerp(b, 0.28 + 0.44 * float(i)), 112.0, GLARE, 0.34)
			hit.frost_bits(b, 6, 40.0)
			shake(1.6)


## 冒出来又沉下去的一丛丛
func _ices(now: float) -> void:
	ices = ices.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in ices:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var up: float = minf(ease_out(u / 0.09), 1.0) * (1.0 - pow(clampf((u - float(q.life) + 0.24) / 0.24, 0.0, 1.0), 2.0))
		var al: float = clampf((float(q.life) - u) / 0.3, 0.0, 1.0)
		for c in q.c:
			if c[1] == "fallen":   # 倒在地上的淡掉，不往地里缩
				put("fallen", c[2], c[0], Color(lit(c[0]), al), c[3])
				continue
			var hide: float = 0.87 if c[1] == "snag" else 1.0   # 长在枯枝丛中间：脚下那堆雪不露
			put(c[1], c[2], c[0], Color(1.7, 1.7, 1.8) if u < 0.06 else lit(c[0]), c[3], up * hide)


func vapor(p: Vector2, t0: float, dur: float) -> void:
	if vapors.size() > 60:
		vapors.pop_front()
	var h: int = h2(int(p.x), int(p.y))
	vapors.append([p, t0, dur, h % 2 == 0, float(h / 2 % 25) - 12.0])


## 寒气：从地缝里翻上来，越高越散，被风带着偏一点
func _vapors(now: float) -> void:
	vapors = vapors.filter(func(q): return now - float(q[1]) < float(q[2]))
	for q in vapors:
		var u: float = (now - float(q[1])) / float(q[2])
		if u >= 0.0:
			put("vapor", mini(4, int(u * 5.0)), (q[0] as Vector2) + Vector2(float(q[4]) * u, -22.0 * u * u), Color(glow, 0.94 if u < 0.7 else 0.7), q[3])


## 霜花：两下绽开，停着，最后碎成几瓣淡掉。贴着地，画在人脚下
func _rimes(now: float) -> void:
	rimes = rimes.filter(func(q): return now - float(q[1]) < float(q[2]))
	for q in rimes:
		var u: float = now - float(q[1])
		if u < 0.0 or not seen(q[0], 60.0):
			continue
		var left: float = float(q[2]) - u
		mid_at("rime", 0 if u < 0.035 else (1 if u < 0.08 else (2 if left > 0.24 else 3)), q[0], Color(1.7, 1.7, 1.8) if u < 0.08 else Color(glow.darkened(0.2 * clampf((u - 0.08) / 0.1, 0.0, 1.0)), clampf(left / 0.18, 0.0, 1.0)), q[3])   # 亮一下就压暗：上面飞的弹也是白的


## 结霜的一片：边上一根根霜针，长短不齐，几个方向伸得远、几个方向缩进去
func frost_edge(c: Vector2, r: float, sd: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 44:
		var a: float = TAU * (float(i) + float(h2(sd, i) % 60) / 100.0) / 44.0
		var lobe: float = 0.82 + 0.18 * sin(a * 3.0 + float(sd % 60) * 0.1) * cos(a * 2.0 + float(sd % 37))
		var k: float = (0.8 + float(h2(sd + 3, i) % 34) / 100.0) if i % 2 == 0 else (0.52 + float(h2(sd + 5, i) % 24) / 100.0)
		p.append(snap(gp(c, r * lobe * k, a)))
	return p


func _frosts(w, now: float) -> void:
	frosts = frosts.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in frosts:
		if not seen(q.p, float(q.r) + 10.0):
			continue
		var u: float = now - float(q.t0)
		var al: float = clampf((float(q.life) - u) / 0.6, 0.0, 1.0)
		var r: float = float(q.r) * ease_out(0.25 + u / 0.2)
		al = ceilf(al * 4.0) / 4.0
		fan_fill(w, q.p, frost_edge(q.p, r, q.sd), Color(ICE[2], 0.5 * al))
		fan_fill(w, q.p, frost_edge(q.p, r * 0.74, int(q.sd) + 1), Color(ICE[1], 0.62 * al))


func _drags(w, now: float) -> void:
	drags = drags.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in drags:
		var u: float = now - float(q.t0)
		var al: float = clampf((float(q.life) - u) / 0.6, 0.0, 1.0)
		var a: Vector2 = q.a
		var L: float = a.distance_to(q.b)
		var ang: float = ((q.b as Vector2) - a).angle()
		for i in 3:
			var o: Vector2 = Vector2.from_angle(ang).orthogonal() * (float(i) - 1.0) * 13.0
			rag(w, _path(a + o, ang, L, int(q.sd) + i * 7), 0.0, ease_out(u / 0.3), 5.0, int(q.sd) + i, [[1.0, Color(ICE[2], 0.8 * al)], [0.55, Color(BLK[1], 0.85 * al)]])


## ==== 绳 ====
## 两头都系着的一段：只取绳身，不带根爪。sag = 中间往下坠多少（负的 = 往上弹）
func _cord(a: Vector2, b: Vector2, sag: float, k: int, col: Color, hw := 18.0) -> void:
	if a.x > b.x:
		var z: Vector2 = a
		a = b
		b = z
	var L: float = a.distance_to(b)
	var n: int = maxi(3, int(L / 26.0))
	var p := PackedVector2Array()
	var us := PackedFloat32Array()
	for i in n + 1:
		var f: float = float(i) / float(n)
		p.append(a.lerp(b, f) + Vector2(0, sag * 4.0 * f * (1.0 - f)))
		us.append(0.02 + minf(0.66, L / 480.0) * f)
	strip(p, us, "rope", k, -hw, col, Vector2.ZERO, true)


## 甩出去的一段：根爪一直在最前头。pts = 中线，u = 长到几成
func _whip(pts: PackedVector2Array, L: float, u: float, k: int, col: Color, hw := 1.0, bright := true) -> void:
	_grow("rope", k, pts, L, u, col, hw, Vector2.ZERO, bright, -1.0 if pts[pts.size() - 1].x >= pts[0].x else 1.0)


## 拱起来的一道弧；越是上下走，越往侧面兜出去，不然看着是一根直棍
## out：往哪边拱（缺省朝目标那边）；从杖头出去的那一段传脸朝的方向，不横在自己脸上
func _arc(a: Vector2, b: Vector2, h: float, out := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	var n: int = maxi(8, int(a.distance_to(b) / 18.0))
	var d: Vector2 = (b - a).normalized()
	var o := Vector2((out if out != 0.0 else (1.0 if b.x >= a.x else -1.0)) * absf(d.y) * 0.9, -(0.25 + 0.75 * absf(d.x))) * h
	for i in n + 1:
		var f: float = float(i) / float(n)
		p.append(a.lerp(b, f) + o * 4.0 * f * (1.0 - f))
	return p


## 寒链 / 抽链 / 部族应和：绳从杖头甩出去
func _links(w, e: Dictionary, now: float) -> void:
	var k: int = kind(e)
	for l in e.get("links", []):
		if now > float(l.until):
			continue
		var pts: Array = l.path
		var how: String = str(l.get("k", "bolt"))
		for i in pts.size() - 1:
			var own: bool = (i == 0 and not l.get("off", false)) or how == "chorus"
			var a: Vector2 = tip(e) if own else (pts[i] as Vector2) + Vector2(0, -26)
			var out: float = side(e) if own else 0.0
			var b: Vector2 = pts[i + 1]
			var d: float = a.distance_to(b)
			if how == "bolt":   # 一节一节跳：根爪抓住那一处，绳绷紧，到点冻炸
				var ts: float = float(l.t0) + 0.3 * float(i + 1)
				var tr: float = float(l.t0) + 0.3 * float(i) + 1.05
				if now < ts or now > tr + 0.1:
					continue
				var tight: float = clampf((now - ts - 0.24) / maxf(0.05, tr - ts - 0.24), 0.0, 1.0)
				var h: float = minf(100.0, d * 0.34) * (1.0 - 0.72 * tight * tight) + (sin(now * 70.0) * 3.0 * tight)
				var gr: float = ease_out((now - ts) / 0.22)
				_shade(w, feet(e) if own else (pts[i] as Vector2), b, gr)
				_whip(_arc(a, b, h, out), d, gr, k, Color(1.8, 1.8, 1.9) if now > tr - 0.05 or now - ts < 0.05 else Color.WHITE)
				if now - ts > 0.2 and now - ts < 0.24:
					clod(b, 3, Vector2.ZERO, 90.0, 160.0)
			else:
				var u: float = now - float(l.t0) - 0.04 * float(i)
				if u < 0.0:
					continue
				if not l.has("fx%d" % i):
					l["fx%d" % i] = true
					waves.append({"p": b, "a": 0.0, "half": PI, "r0": 6.0, "r1": 40.0, "t0": now, "dur": 0.22, "sd": i * 31})
					clod(b, 4, Vector2.ZERO, 110.0, 200.0, ICE)
				var gr: float = ease_out(u / 0.1) * (1.0 - pow(clampf((u - 0.24) / 0.2, 0.0, 1.0), 2.0))
				if gr > 0.05:
					_whip(_arc(a, b, minf(70.0, d * 0.24), out), d, gr, k, Color(1.7, 1.7, 1.8) if u < 0.06 else Color.WHITE, 0.8)


func _shade(w, a: Vector2, b: Vector2, u: float) -> void:
	var q: Vector2 = a.lerp(b, u)
	var n: Vector2 = (b - a).normalized().orthogonal() * 3.0
	w.tb_quad(a + n, q + n, q - n, a - n, Color(0.05, 0.06, 0.2, 0.3))
	w.tb_flush()


## 甩绳：冰棱出手那一下，绳子从一侧抡到另一侧
func _swing(w, e: Dictionary, now: float, fwd: bool) -> void:
	var s = e.get("swing")
	if not (s is Dictionary):
		return
	var u: float = now - float(s.t0)
	if u < 0.0 or u > 0.34 or (sin(float(s.a)) > -0.3) != fwd:
		return
	var c: Vector2 = feet(e) + Vector2(0, -19)
	var f: float = ease_out(u / 0.24)
	var dir: float = float(s.dir)
	var hw: float = float(s.half) + 0.35
	var hd: float = float(s.a) + dir * lerpf(-hw, hw, f)
	var tl: float = float(s.a) + dir * lerpf(-hw, hw, ease_out((u - 0.08) / 0.24))
	var R := 112.0
	for z in 10:   # 弧光：越靠绳越亮
		var a0: float = lerpf(tl, hd, float(z) / 10.0)
		var a1: float = lerpf(tl, hd, float(z + 1) / 10.0)
		var x: float = float(z + 1) / 10.0
		w.tb_quad(c + Vector2.from_angle(a0) * R, c + Vector2.from_angle(a1) * R, c + Vector2.from_angle(a1) * R * lerpf(1.0, 0.66, x), c + Vector2.from_angle(a0) * R * lerpf(1.0, 0.66, x - 0.1), Color(ICE[1 if z > 5 else 2], 0.75 * x))
	w.tb_flush()
	var p := PackedVector2Array()
	for z in 9:
		var x: float = float(z) / 8.0
		p.append(c + Vector2.from_angle(hd - dir * 0.5 * x * x * (1.0 - f)) * R * x)
	_whip(p, R, 1.0, kind(e), Color(1.0, 1.0, 1.0, clampf((0.34 - u) / 0.08, 0.0, 1.0)), 0.8)


## 根爪牵行：绳先甩到落点抓住地，绷紧；它被拽过去的时候绳还冻在地上，最后崩断
func _pull_rope(e: Dictionary, now: float) -> void:
	for t in g.warns:
		if t.done or not is_same(t.owner, e):
			continue
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var d := Vector2.from_angle(float(t.ang))
		if str(t.get("sc", "")) == "pull":
			var b: Vector2 = (t.pos as Vector2) + d * (float(t.len) - 22.0)
			var a: Vector2 = tip(e) + Vector2(0, 34)
			var u: float = ease_out((k - 0.1) / 0.26)
			if k > 0.1:
				var h: float = 46.0 * (1.0 - clampf((k - 0.36) / 0.2, 0.0, 1.0)) + sin(now * 60.0) * 2.0 * k
				_whip(_arc(a, b, h), a.distance_to(b), u, kind(e), Color(1.7, 1.7, 1.8) if k > 0.93 else Color.WHITE)
		elif str(t.get("sc", "")) == "rope":
			var a: Vector2 = t.pos
			var b: Vector2 = a + d * float(t.len)
			_whip(_arc(a + Vector2(0, -6), b + Vector2(0, -4), sin(now * 80.0) * 2.4 * k), a.distance_to(b), 1.0, kind(e), Color.WHITE.lerp(Color(1.7, 1.7, 1.85), pow(k, 4.0)))


## 崩断：两头往回一弹，断口溅一串冰
func _snaps(w, now: float, fwd: bool) -> void:
	if not fwd:
		snaps = snaps.filter(func(q): return now - float(q.t0) < 0.3)
	for q in snaps:
		var up: Vector2 = Vector2(0, -float(q.h))
		var a: Vector2 = q.a
		var b: Vector2 = q.b
		if (maxf(a.y, b.y) > g.ppos.y + 16.0) != fwd:
			continue
		var u: float = now - float(q.t0)
		var x: float = 0.5 * (1.0 - pow(u / 0.3, 0.6))
		if u < 0.07:
			var nv: Vector2 = (b - a).normalized().orthogonal() * 7.0
			w.tb_quad(a + up + nv, b + up + nv, b + up - nv, a + up - nv, Color(1.3, 1.34, 1.5, 0.9))
			w.tb_flush()
		if x > 0.04:
			_cord(a + up, a.lerp(b, x) + up + Vector2(0, -26.0 * u / 0.3), -20.0 * u / 0.3, q.k, Color.WHITE)
			_cord(b.lerp(a, x) + up + Vector2(0, -26.0 * u / 0.3), b + up, -20.0 * u / 0.3, q.k, Color.WHITE)


## ==== 枯枝结霜 ====
func _bough_set(p: Vector2, lanes: Array, k: int, sd: int, u: float, col: Color) -> void:
	for i in lanes.size():
		var L: float = float(lanes[i][1]) + 10.0
		var q := PackedVector2Array()
		for z in 6:
			q.append(p + Vector2.from_angle(float(lanes[i][0])) * L * float(z) / 5.0)
		var s: float = 1.0 if (sd + i) % 2 == 0 else -1.0
		_grow("bough", k * 2 + (sd + i) % 2, q, L, u, Color(0, 0, 0.04, 0.34 * col.a), 1.0, Vector2(0, 7), false, s)
		_grow("bough", k * 2 + (sd + i) % 2, q, L, u, col, 1.0, Vector2.ZERO, true, s)


func _boughs(now: float) -> void:
	boughs = boughs.filter(func(q): return now - float(q.t0) < 0.55)
	for q in boughs:
		var u: float = now - float(q.t0)
		_bough_set(q.p, q.lanes, q.k, q.sd, 1.0 - pow(clampf((u - 0.3) / 0.25, 0.0, 1.0), 2.0), Color(1.8, 1.8, 1.9) if u < 0.07 else Color.WHITE)


## ==== 无树之部：六根木桩拉着绳往里收 ====
const CAGE_R1 := 120.0


func _cage_r(cg: Dictionary, now: float) -> float:
	return lerpf(220.0, CAGE_R1, clampf((now - float(cg.t0)) / 1.2, 0.0, 1.0))


func _broken(cg: Dictionary, mid_a: float) -> bool:
	for ga in cg.gaps:
		if absf(angle_difference(mid_a, float(ga))) < PI / 6.0:
			return true
	return false


## 拉着绳的几段连成的弧 [[从, 到], …]：断口把一圈切成几截
func _arcs(cg: Dictionary) -> Array:
	var o: Array = []
	var st := 0
	while st < 6 and not _broken(cg, float(cg.a0) + TAU * (float(st) + 0.5) / 6.0):
		st += 1
	for i in 6:
		var j: int = (st + i) % 6
		var a: float = float(cg.a0) + TAU * float(st + i) / 6.0
		if _broken(cg, float(cg.a0) + TAU * (float(j) + 0.5) / 6.0):
			continue
		if not o.is_empty() and absf(float(o[-1][1]) - a) < 0.01:
			o[-1][1] = a + TAU / 6.0
		else:
			o.append([a, a + TAU / 6.0])
	return o


func _ring(w, c: Vector2, a0: float, a1: float, r0: float, r1: float, fill: Color) -> PackedVector2Array:
	var n: int = maxi(4, int((a1 - a0) / 0.13))
	var p := PackedVector2Array()
	var q := PackedVector2Array()
	for i in n + 1:
		var d := Vector2.from_angle(lerpf(a0, a1, float(i) / float(n)))
		p.append(snap(c + d * r0))
		q.append(snap(c + d * r1))
	w.tb_band(p, q, fill)
	q.reverse()
	p.append_array(q)
	return p


func _cage_ground(w, e: Dictionary, now: float) -> void:
	var cg = e.get("cage")
	if not (cg is Dictionary):
		return
	var c: Vector2 = cg.c
	var pre: float = clampf(1.0 - (float(cg.t0) - now) / 0.9, 0.0, 1.0)
	var r: float = _cage_r(cg, now)
	for s in _arcs(cg):
		if now < float(cg.t0):   # 要扫过的一整块
			rim(w, _ring(w, c, s[0], s[1], 220.0 + 24.0, CAGE_R1 - 24.0, Color(FILL, 0.16 + 0.22 * pre)), pre, LO, HI)
			for i in 3:   # 往里赶的箭头
				var a: float = lerpf(s[0], s[1], (float(i) + 0.5) / 3.0)
				var f: float = fmod(pre * 1.6 + float(i) * 0.31, 1.0)
				_chevron(w, c + Vector2.from_angle(a) * lerpf(214.0, 128.0, f), a + PI, 13.0, Color(HI, 0.75 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
		else:   # 收着：绳子扫到的是这一道，里头还没扫的浅一档
			if r > CAGE_R1 + 6.0:
				_ring(w, c, s[0], s[1], r, CAGE_R1 - 24.0, Color(FILL, 0.18))
			rim(w, _ring(w, c, s[0], s[1], r + 26.0, r - 26.0, Color(FILL, 0.5)), 1.0, LO, HI)
	for ga in cg.gaps:   # 活路：木桩倒了的那两段
		var a0: float = float(ga) - PI / 6.0
		_ring(w, c, a0, a0 + PI / 3.0, CAGE_R1 - 24.0, 250.0, Color(1.0, 0.96, 0.82, 0.2))
		for s in [a0, a0 + PI / 3.0]:
			var d := Vector2.from_angle(s)
			w.tb_line(snap(c + d * (CAGE_R1 - 24.0)), snap(c + d * 250.0), Color8(70, 46, 24), 6.0)
			w.tb_line(snap(c + d * (CAGE_R1 - 24.0)), snap(c + d * 250.0), GOLD, 3.0)
		for i in 3:
			var f: float = fmod(now * 0.9 + float(i) / 3.0, 1.0)
			_chevron(w, c + Vector2.from_angle(float(ga)) * lerpf(CAGE_R1 - 16.0, 236.0, f), float(ga), lerpf(16.0, 26.0, f), Color(GOLD, minf(1.0, minf(f, 1.0 - f) * 5.0)))
	for i in 6:   # 木桩拖过来的沟
		if now > float(cg.t0):
			var a: float = float(cg.a0) + TAU * float(i) / 6.0
			rag(w, PackedVector2Array([c + Vector2.from_angle(a) * 220.0, c + Vector2.from_angle(a) * lerpf(220.0, r, 0.5), c + Vector2.from_angle(a) * r]), 0.0, 1.0, 8.0, i, [[1.0, Color(ICE[2], 0.8)], [0.6, Color(BLK[1], 0.8)]])


## 雪浪里的活路：两侧金边连着不断，箭头从两边往里指
func _way(w, p: Vector2, a: float, L: float, hw: float, now: float) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal() * hw
	var q: Vector2 = p + d * L
	w.tb_quad(p + nv, q + nv, q - nv, p - nv, Color(1.0, 0.97, 0.86, 0.26))
	for s in [1.0, -1.0]:
		w.tb_line(snap(p + nv * s), snap(q + nv * s), Color8(70, 46, 24), 6.0)
		w.tb_line(snap(p + nv * s), snap(q + nv * s), GOLD, 3.0)
	for i in int(L / 120.0):
		for s in [1.0, -1.0]:
			var f: float = fmod(now * 1.3 + float(i) * 0.2, 1.0)
			_chevron(w, p + d * (70.0 + 120.0 * float(i)) + nv * s * lerpf(1.25, 0.45, f), (nv * -s).angle(), 13.0, Color(GOLD, minf(1.0, minf(f, 1.0 - f) * 5.0)))


func _cage(_w, e: Dictionary, now: float) -> void:
	var cg = e.get("cage")
	if not (cg is Dictionary):
		return
	var c: Vector2 = cg.c
	var k: int = kind(e)
	var pre: float = now - float(cg.t0) + 0.9
	var r: float = _cage_r(cg, now)
	var pull: float = clampf((now - float(cg.t0)) / 0.2, 0.0, 1.0)
	var vs: Array = []
	for i in 6:
		vs.append(c + Vector2.from_angle(float(cg.a0) + TAU * float(i) / 6.0) * r)
	for i in 6:
		var p: Vector2 = vs[i]
		if pull > 0.0:
			p += Vector2(sin(now * 60.0 + float(i) * 2.0) * 2.0, 0)
		put("stake", (i + int(e.id)) % 4, p, Color(1.6, 1.6, 1.7) if pre < 0.05 else lit(p), p.x > c.x, ease_out((pre - 0.03 * float(i)) / 0.22))
		var m: float = float(cg.a0) + TAU * (float(i) + 0.5) / 6.0
		if _broken(cg, m):
			var q: Vector2 = c + Vector2.from_angle(m) * 262.0
			put("fallen", i % 2, q, lit(q), cos(m) < 0.0, ease_out((pre - 0.1) / 0.2))
		elif pre > 0.3:
			var u: float = ease_out((pre - 0.3 - 0.05 * float(i)) / 0.25)
			var a: Vector2 = p
			var b: Vector2 = (vs[i] as Vector2).lerp(vs[(i + 1) % 6], u)
			var sag: float = 12.0 * (1.0 - pull) - 3.0 * sin(now * 50.0 + float(i)) * pull
			for h in [40.0, 18.0]:
				var arg: Array = [a + Vector2(0, -h), b + Vector2(0, -h), sag, k, Color(1.4, 1.4, 1.5) if pull > 0.0 and pull < 1.0 else Color.WHITE, 18.0 if h > 30.0 else 14.0]
				if u < 0.06:
					continue
				if maxf(a.y, b.y) > g.ppos.y + 16.0:
					ropes.append(arg)
				else:
					_cord(arg[0], arg[1], arg[2], arg[3], arg[4], arg[5])


## 收到底：绳全崩断，木桩朝外倒
func _cage_snap(cg: Dictionary, k: int, now: float) -> void:
	var c: Vector2 = cg.c
	var f: Array = []
	for i in 6:
		var a0: float = float(cg.a0) + TAU * float(i) / 6.0
		var p: Vector2 = c + Vector2.from_angle(a0) * CAGE_R1
		f.append([p + Vector2.from_angle(a0) * 18.0, "fallen", i % 2, cos(a0) < 0.0])
		clod(p, 5, Vector2.from_angle(a0), 200.0, 240.0)
		if _broken(cg, a0 + TAU / 12.0):
			continue
		var q: Vector2 = c + Vector2.from_angle(a0 + TAU / 6.0) * CAGE_R1
		for h in [40.0, 18.0]:
			snaps.append({"a": p, "b": q, "t0": now, "k": k, "h": h})
		_throw(p.lerp(q, 0.5), 3, Vector2.from_angle(a0 + TAU / 12.0), 220.0, 340.0, "chip")
	ices.append({"c": f, "t0": now, "life": 0.9})
	frosts.append({"p": c, "r": 100.0, "t0": now, "life": 1.2, "sd": int(cg.t0 * 10.0) % 997})
	shake(2.4)


## ==== 寒灾：夹着黑雪的雪浪 ====
const GALE_L := 560.0
const GALE_G := 60.0


## 前沿走到哪了 [中点, 往前的方向, 横着的方向, 显出来几成]
func _gale_at(sw: Dictionary, now: float) -> Array:
	return [(sw.p0 as Vector2) + (sw.w as Vector2) * maxf(0.0, now - float(sw.t0)) * 200.0, sw.w, sw.n, clampf(1.0 - (float(sw.t0) - now), 0.0, 1.0)]


func _gale_ground(w, e: Dictionary, now: float) -> void:
	for sw in e.get("sweeps", []):
		var q: Array = _gale_at(sw, now)
		var c: Vector2 = q[0]
		var wv: Vector2 = q[1]
		var nn: Vector2 = q[2]
		var up: float = q[3]
		if up <= 0.0:
			continue
		var gone: float = clampf((GALE_L - (c - (sw.p0 as Vector2)).dot(wv)) / 60.0, 0.0, 1.0)   # 到头了散掉
		_way(w, (sw.p0 as Vector2) + nn * float(sw.gap) - wv * 20.0, wv.angle(), GALE_L + 40.0, GALE_G - 6.0, now)
		for s in [[-700.0, float(sw.gap) - GALE_G], [float(sw.gap) + GALE_G, 700.0]]:
			var a := PackedVector2Array()
			var b := PackedVector2Array()
			var n: int = maxi(2, int((float(s[1]) - float(s[0])) / 40.0))
			for i in n + 1:
				var x: float = lerpf(s[0], s[1], float(i) / float(n))
				var j: float = float(h2(int(sw.t0 * 10.0), int(x / 40.0)) % 9) - 4.0
				a.append(snap(c + nn * x + wv * (24.0 + j)))
				b.append(snap(c + nn * x - wv * 24.0))
			_puff(w, c - wv * 24.0, nn, -wv, float(s[0]), float(s[1]), int(sw.t0 * 10.0), now, up * gone)
			w.tb_band(a, b, Color(FILL, (0.3 + 0.35 * up) * gone))
			w.tb_lines(a, Color(BLK[1], gone), 7.0, false)
			w.tb_lines(a, Color(LO.lerp(HI, up), gone), 3.0, false)


## 雪浪身后扬起的雪粉：一鼓一鼓的圆边，远的一层淡、近的一层浓，各自一涨一落（原来是一条直折线的边，像碎玻璃）
func _puff(w, o: Vector2, nn: Vector2, bk: Vector2, x0: float, x1: float, sd: int, now: float, k: float) -> void:
	for lay in 2:
		var step: float = 58.0 if lay == 0 else 44.0
		var n: int = maxi(1, int((x1 - x0) / step))
		var a := PackedVector2Array()
		var z := PackedVector2Array()
		for i in n:
			var m: float = lerpf(x0, x1, (float(i) + 0.5) / float(n))
			if not seen(o + nn * m, 120.0):
				if a.size() > 1:
					w.tb_band(a, z, Color(ICE[1], (0.2 if lay == 0 else 0.42) * k))
				a = PackedVector2Array()
				z = PackedVector2Array()
				continue
			var h: int = h2(sd + lay * 31, i)
			var d: float = (50.0 if lay == 0 else 20.0) + float(h % 20) + 5.0 * sin(now * 5.0 + float(h % 63) * 0.1)
			var hw: float = (x1 - x0) / float(n) * 0.5
			for q in 7:
				var t: float = float(q) / 3.0 - 1.0
				a.append(o + nn * (m + hw * t))
				z.append(snap(o + nn * (m + hw * t) + bk * (d * 0.62 + d * 0.38 * sqrt(1.0 - t * t))))
		if a.size() > 1:
			w.tb_band(a, z, Color(ICE[1], (0.2 if lay == 0 else 0.42) * k))


func _gale(e: Dictionary, now: float) -> void:
	for sw in e.get("sweeps", []):
		var q: Array = _gale_at(sw, now)
		var c: Vector2 = q[0]
		var wv: Vector2 = q[1]
		var nn: Vector2 = q[2]
		var up: float = q[3]
		if up <= 0.0:
			continue
		var gone: float = clampf((GALE_L - (c - (sw.p0 as Vector2)).dot(wv)) / 60.0, 0.0, 1.0)
		for s in [[-700.0, float(sw.gap) - GALE_G], [float(sw.gap) + GALE_G, 700.0]]:
			var x: float = float(s[0]) + 20.0
			var i := 0
			while x < float(s[1]):
				var h: int = h2(int(sw.t0 * 10.0), int(x))
				var p: Vector2 = c + nn * x - wv * (6.0 + float(h % 14) + 36.0 * maxf(0.0, -wv.y))   # 往上推的时候浪头立着会挡住前沿那条线，往后挪一截让它露出来
				put("roll", (int(now * 11.0) + h) % 4, p, Color(lit(p), gone), wv.x < 0.0, ease_out(up) * (0.8 + float(h % 21) / 100.0) * (0.5 + 0.5 * gone))
				x += 44.0
				i += 1
		if now >= gale_t and gone > 0.5 and up >= 1.0:   # 浪头推着雪块往前滚，一路甩下来
			gale_t = now + 0.07
			for z in 3:
				var x1: float = g.vrng.randf_range(-420.0, 420.0) + (g.ppos - c).dot(nn)
				var p1: Vector2 = c + nn * x1 + wv * 20.0
				if absf(x1) < 700.0 and absf(x1 - float(sw.gap)) > GALE_G + 14.0 and seen(p1, 10.0):
					clod(p1, 1, wv, 250.0, 210.0, SNOW)
		for i in 4:   # 两排木桩之间是活路
			for z in [1.0, -1.0]:
				var p: Vector2 = (sw.p0 as Vector2) + wv * (30.0 + 165.0 * float(i)) + nn * (float(sw.gap) + z * (GALE_G + 4.0))
				put("stake", (i * 2 + int(z > 0.0)) % 4, p, lit(p), z > 0.0, ease_out(up * 3.0 - 0.2 * float(i)) * (0.4 + 0.6 * gone))


## 浪头上卷着的黑雪和风
func _gale_air(w, e: Dictionary, now: float) -> void:
	for sw in e.get("sweeps", []):
		var q: Array = _gale_at(sw, now)
		if float(q[3]) <= 0.0:
			continue
		var c: Vector2 = q[0]
		var wv: Vector2 = q[1]
		var nn: Vector2 = q[2]
		var sd: int = int(float(sw.t0) * 10.0)
		var gone: float = float(q[3]) * clampf((GALE_L - (c - (sw.p0 as Vector2)).dot(wv)) / 60.0, 0.0, 1.0)
		for i in 30:
			var h: int = h2(sd, i)
			var x: float = float(h % 1400) - 700.0
			if absf(x - float(sw.gap)) < GALE_G + 10.0:
				continue
			var f: float = fmod(now * (0.9 + float(h % 50) / 80.0) + float(h % 97) / 97.0, 1.0)
			var p: Vector2 = c + nn * x + wv * lerpf(-90.0, 60.0, f) + Vector2(0, -16.0 - float(h / 7 % 60) - 18.0 * sin(PI * f))
			if not seen(p, 60.0):
				continue
			if i % 3 == 0:   # 一道风
				w.tb_quad(p - wv * 46.0, p + Vector2(0, -2), p + wv * 10.0, p + Vector2(0, 2), Color(1.1, 1.12, 1.2, 0.6 * gone * sin(PI * f)))
		w.tb_flush()
		for i in 34:
			var h: int = h2(sd + 5, i)
			var x: float = float(h % 1400) - 700.0
			if absf(x - float(sw.gap)) < GALE_G + 10.0:
				continue
			var f: float = fmod(now * (0.7 + float(h % 40) / 80.0) + float(h % 89) / 89.0, 1.0)
			var p: Vector2 = c + nn * x + wv * lerpf(-70.0, 54.0, f) + Vector2(sin(f * 9.0 + float(h % 6)) * 10.0, -10.0 - float(h / 7 % 74))
			if seen(p, 20.0):
				mid_at("flake", (h + int(now * 8.0)) % 4, p, Color(1, 1, 1, gone * minf(1.0, sin(PI * f) * 3.0)))


## ==== 虚无道标 ====
func _beacons(e: Dictionary, now: float) -> void:
	var bc = e.get("beacons")
	if not (bc is Dictionary) or now > float(bc.until):
		return
	var tc: float = float(bc.until) - 3.0
	for i in (bc.pts as Array).size():
		var p: Vector2 = bc.pts[i]
		var rem: float = tc + 0.9 + 0.6 * float(i) - now   # 它那条边还有多久
		var fr: int = 2 if rem < 0.4 else (1 if rem < 0.8 else 0)
		var up: float = ease_out((now - tc - 0.3 - 0.04 * float(i)) / 0.2) * (1.0 - pow(clampf((now - float(bc.until) + 0.3) / 0.3, 0.0, 1.0), 2.0))
		if up > 0.0 and not bc.has("fx%d" % i):
			bc["fx%d" % i] = true
			stars.append([p, now, i * 37, 48.0, 1.0])
			clod(p, 9, Vector2.ZERO, 170.0, 260.0)
		put("totem", fr, p, Color(1.7, 1.7, 1.8) if rem < 0.0 and rem > -0.07 else lit(p), i % 2 == 1, up)


func _beams(w, now: float) -> void:
	beams = beams.filter(func(q): return now - float(q.t0) < 0.24)
	for q in beams:
		var u: float = (now - float(q.t0)) / 0.24
		var a: Vector2 = q.a
		var b: Vector2 = q.b
		var nv: Vector2 = (b - a).normalized().orthogonal()
		var h: float = 24.0 * (1.0 - u * u)
		w.tb_quad(a + nv * h, b + nv * h, b - nv * h, a - nv * h, Color(1.25, 1.28, 1.45, 0.9 * (1.0 - u)))
		w.tb_quad(a + nv * h * 0.66, b + nv * h * 0.66, b - nv * h * 0.66, a - nv * h * 0.66, Color(BLK[0], 0.95 * (1.0 - u * u)))
	w.tb_flush()


## ==== 族树 ====
## rot 腐化截止、chop 0–3 净树进度、fell 净过以后多久内不会再被腐化
func _tree_ground(w, e: Dictionary, now: float) -> void:
	for t in e.get("trees", []):
		var p: Vector2 = t.pos
		if not seen(p, 220.0):
			continue
		if float(t.rot) > now:   # 腐气往地里渗
			var pu: float = 0.5 + 0.5 * sin(now * 2.0)
			fan_fill(w, p, disc(p, 66.0 + 4.0 * pu, 31, 9.0), Color(VIO[2], 0.42))
			for i in 7:
				rag(w, crack(p, TAU * (float(i) + 0.2) / 7.0, 16.0, 62.0, i + 3, 0.6), 0.0, 1.0, 5.0, i, [[1.0, Color(VIO[2], 0.9)], [0.45, Color(VIO[1].lerp(VIO[0], pu), 0.95)]])
			var ck: float = clampf(float(t.get("chop", 0.0)) / 3.0, 0.0, 1.0)
			var q := PackedVector2Array()   # 站进来的圈：金色，站够了净过来
			for i in 49:
				q.append(snap(p + Vector2.from_angle(-PI * 0.5 + TAU * float(i) / 48.0) * 70.0))
			w.tb_lines(q, Color(0.24, 0.16, 0.08, 0.7), 6.0, false)
			w.tb_lines(q, Color(GOLD, 0.55), 3.0, false)
			if ck > 0.0:
				w.tb_lines(q.slice(0, 2 + int(47.0 * ck)), Color(1.25, 1.05, 0.55), 6.0, false)
		elif float(t.get("fell", 0.0)) > now:
			fan_fill(w, p, disc(p, 60.0, 31, 8.0), Color(ICE[1], 0.55 * clampf((float(t.fell) - now) / 2.0, 0.0, 1.0)))


func _trees(_w, e: Dictionary, now: float) -> void:
	for t in e.get("trees", []):
		var p: Vector2 = t.pos
		var rot: bool = float(t.rot) > now
		var ok: bool = not rot and float(t.get("fell", 0.0)) > now
		put("ftree", 1 if rot else (2 if ok else 0), p, Color(1.5, 1.4, 1.8) if rot != bool(t.get("fx_rot", rot)) else lit(p))
		if rot and not t.get("fx_rot", false):   # 腐化的那一下
			stars.append([p, now, 17, 74.0, 1.2])
			clod(p, 12, Vector2.ZERO, 180.0, 260.0, VIO)
		if ok and float(t.get("fx_fell", 0.0)) != float(t.fell):   # 净过来的那一下：黑壳全剥下来，白霜从树脚漫开
			t["fx_fell"] = float(t.fell)
			_throw(p + Vector2(0, -10), 14, Vector2.ZERO, 220.0, 460.0, "shell")
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 20.0, "r1": 130.0, "t0": now, "dur": 0.4, "sd": 5, "gold": true})
			clod(p, 18, Vector2.ZERO, 240.0, 340.0, SNOW)
			shake(2.0)
		t["fx_rot"] = rot
		if rot and float(t.get("chop", 0.0)) > 0.0 and int(now / 0.25) != int(t.get("fx_chop", -1)):   # 一片片往下剥
			t["fx_chop"] = int(now / 0.25)
			_throw(p + Vector2(0, -8), 2, Vector2.ZERO, 120.0, 330.0, "shell")


## ==== 反自然馈赠 ====
func _gift_ground(w, e: Dictionary, now: float) -> void:
	for b in e.get("balls", []):
		if b.dead:
			continue
		var path: Array = b.path
		var u: float = clampf(1.0 - (float(b.t0) - now) / 0.8, 0.0, 1.0)
		var p0: Vector2 = b.p
		for i in range(int(b.seg), path.size() - 1):
			var a: Vector2 = p0 if i == int(b.seg) else path[i]
			var c: Vector2 = path[i + 1]
			var L: float = a.distance_to(c)
			if L < 6.0:
				continue
			rag(w, _path(a, (c - a).angle(), L, 7 + i), 0.0, ease_out(u * 1.4), 7.0, 7 + i, [[1.0, Color(VIO[2], 0.6)], [0.5, Color(VIO[1], 0.8)]])
			for z in maxi(1, int(L / 46.0)):   # 往哪跳：金色 = 站上去截得下来
				var f: float = fmod(now * 1.4 + float(z) / maxf(1.0, floorf(L / 46.0)), 1.0)
				_chevron(w, a.lerp(c, f), (c - a).angle(), 9.0, Color(GOLD, u * minf(1.0, minf(f, 1.0 - f) * 6.0)))
	for m in g.enemies:   # 拿到馈赠的：脚下一团紫，身上往外冒
		if m.dead or float(m.get("gift_until", 0.0)) <= now or not seen(m.pos, 40.0):
			continue
		var p: Vector2 = feet(m)
		fan_fill(w, p, disc(p, 17.0 + 2.0 * sin(now * 8.0 + float(m.id)), int(m.id) % 97, 3.0), Color(VIO[1], 0.6))
		for i in 3:
			var f: float = fmod(now * 1.3 + float(i) / 3.0 + float(int(m.id) % 10) * 0.1, 1.0)
			var q: Vector2 = snap(p + Vector2((float(i) - 1.0) * 11.0, -8.0 - 34.0 * f))
			var s: float = 5.0 * (1.0 - f)
			w.tb_quad(q + Vector2(0, -s * 1.6), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0), VIO[0] if i == 1 else VIO[1])


func _balls(w, e: Dictionary, now: float) -> void:
	for b in e.get("balls", []):
		if b.dead and b.get("caught", false) and not b.has("fx_x"):   # 截下来了：金光炸开，反噬回去
			b["fx_x"] = true
			waves.append({"p": b.p, "a": 0.0, "half": PI, "r0": 8.0, "r1": 76.0, "t0": now, "dur": 0.3, "sd": 9, "gold": true})
			_throw(b.p, 9, Vector2.ZERO, 200.0, 360.0, "chip")
			shake(1.6)
		if b.dead or now < float(b.t0) - 0.8:
			continue
		if int(b.seg) != int(b.get("fx_seg", 0)):   # 跳到一个：紫气灌进去
			b["fx_seg"] = int(b.seg)
			clod(b.p, 7, Vector2.ZERO, 130.0, 230.0, VIO)
		var wait: bool = now < float(b.t0)
		var p: Vector2 = tip(e) if wait else (b.p as Vector2) + Vector2(0, -12.0 - 4.0 * sin(now * 7.0))   # 飞出去之前在杖头上攥着
		if not wait:
			var o: Vector2 = snap(b.p)
			w.tb_quad(o + Vector2(-14, -3), o + Vector2(14, -3), o + Vector2(10, 5), o + Vector2(-10, 5), Color(0.05, 0.03, 0.12, 0.4))
			var d: Vector2 = ((b.path[mini(int(b.seg) + 1, b.path.size() - 1)] as Vector2) - (b.p as Vector2)).normalized()
			for z in 4:
				var q: Vector2 = p - d * (12.0 + 11.0 * float(z)) + d.orthogonal() * 4.0 * sin(now * 20.0 + float(z) * 1.7)
				var s: float = 9.0 - 1.9 * float(z)
				w.tb_quad(q + Vector2(0, -s), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0), Color(VIO[1 if z > 1 else 0], 0.85 - 0.18 * float(z)))
		var r: float = 25.0 + 2.0 * sin(now * 12.0)
		var ri: PackedVector2Array = disc(p, r, 3, 0.0)
		w.tb_lines(ri, Color8(70, 46, 24), 8.0, true)
		w.tb_lines(ri, Color(1.2, 0.98, 0.42), 4.0, true)
		w.tb_flush()
		mid_at("gift", int(now * 14.0) % 4, p, glow)


## 部族应和之前：要响应的小怪先亮起来，身子发抖
func _pre_chorus(w, e: Dictionary, now: float) -> void:
	var pc = e.get("sc_pre")
	if not (pc is Dictionary) or now > float(pc.t):
		return
	var k: float = clampf(1.0 - (float(pc.t) - now) / 0.9, 0.0, 1.0)
	for m in pc.ms:
		if m.dead or not seen(m.pos, 60.0):
			continue
		var p: Vector2 = feet(m)
		fan_fill(w, p, disc(p, 12.0 + 20.0 * k, int(m.id) % 97, 3.0), Color(ICE[3], 0.3 + 0.4 * k))
		rim(w, disc(p, 34.0 - 12.0 * k, int(m.id) % 97, 1.0), k, LO, HI, true, 2.6)


## 冻僵：脚下绽着霜花，把腿脚冻在地上
func _frozen(e: Dictionary, _now: float) -> void:
	if float(e.get("break_t", 0.0)) <= 0.0:
		return
	var p: Vector2 = feet(e)
	var up: float = minf(1.0, (float(e.get("brk_len", 1.0)) - float(e.break_t)) / 0.12) * 0.82
	put("rime", 2, p + Vector2(-26, 2), glow, false, up)
	put("rime", 2, p + Vector2(28, 4), glow, true, up)
	put("rime", 2, p + Vector2(2, 12), glow, false, up)


## 二幕起天上飘黑雪（结局二剧情里的那种），只在屏幕里疏疏地飘几片
func _black_snow(now: float) -> void:
	var n: int = int(26.0 * Cfg.fx_density())
	for i in n:
		var h: int = h2(911, i)
		var sp: float = 34.0 + float(h % 40)
		var p := Vector2(fposmod(float(h % 1999) + now * sp * 0.6 + 16.0 * sin(now * 1.1 + float(h % 7)), vr.size.x + 60.0), fposmod(float(h / 7 % 1997) + now * sp, vr.size.y + 60.0))
		mid_at("flake", (h + int(now * 3.0 + float(h % 5))) % 4, vr.position + p - Vector2(30, 30), Color(1, 1, 1, 0.8))

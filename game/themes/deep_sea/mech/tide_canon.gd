extends "res://scripts/render/canon/canon_sea.gd"
## 接潮三只（主教、蔑死体、斥亡体）的画面（照原作改，docs/448 §24）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里一个意志两副身体：主教是人，另一具是螳螂虾样子的恐鱼；一具倒下只是假死，两具一起倒下才算完（PRTS）。
## 所以全场只有四样料：墨绿的潮水（两具身体之间连着的那股水、地里涌起来的水柱）、他杖头上那种白珊瑚、它们的钩爪痕、螳螂虾砸出来的空泡。
## 每一样都有来路：水从两具脚下来，珊瑚从水里长出来、再缩回去，爪痕跟着爪子，泡从砸下去的地方冒；弹是珊瑚碎枝、尾扇甩的水珠、爪子甩出来的水刃（boss_bullet_draw）。
## 认预警靠 act（_kind），认完打上 cr_own；旧画法（boss_beam、telegraph 的结算特效、world 的连线和护盾）看 BossPose.tidec 让开。
## 小件烘在 fx/tide/canon.png（tools/tide_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const BossPose = preload("res://scripts/render/boss_pose.gd")
const PATH := "res://themes/deep_sea/fx/tide/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 32, 4],
	"swell": [0, 32, 60, 30, 4],
	"foam": [240, 32, 34, 18, 5],
	"mote": [410, 32, 9, 9, 4],
	"bub": [446, 32, 14, 14, 5],
	"shell": [516, 32, 12, 11, 3],
	"shellb": [552, 32, 12, 11, 3],
	"sprig": [410, 48, 13, 13, 6],
	"spray": [0, 62, 58, 54, 4],
	"gush": [232, 62, 64, 84, 4],
	"coral": [488, 62, 38, 46, 4],
	"stream": [0, 146, 160, 20, 3],
	"scar": [480, 146, 160, 20, 1],
	"scarb": [480, 166, 160, 20, 1],
	"claw": [0, 166, 160, 34, 3],
	"clawb": [0, 200, 160, 34, 3],
	"jab": [0, 234, 120, 28, 3],
	"jabb": [0, 262, 120, 28, 3],
}
const FOOT := {"gush": Vector2(32, 78), "coral": Vector2(19, 41)}

const TIDE := [Color8(236, 252, 240), Color8(172, 226, 204), Color8(88, 182, 158), Color8(36, 132, 118), Color8(16, 88, 84), Color8(8, 56, 58), Color8(4, 32, 36)]
const CORAL := [Color8(255, 252, 240), Color8(244, 232, 206), Color8(214, 192, 156)]
const YEL := [Color8(255, 250, 178), Color8(250, 222, 34), Color8(206, 158, 12)]
const PUR := [Color8(206, 172, 230), Color8(138, 80, 168), Color8(82, 40, 112), Color8(42, 20, 62), Color8(18, 10, 32)]
const BLU := [Color8(214, 232, 255), Color8(118, 166, 252), Color8(58, 100, 214), Color8(32, 52, 136)]
const RED := [Color8(255, 132, 128), Color8(210, 38, 60), Color8(112, 18, 44)]
## 谁出的招，预警里爬的水纹就是谁的颜色
const SEAS := {
	"bishop": [Color8(236, 252, 240), Color8(172, 226, 204), Color8(88, 182, 158), Color8(36, 132, 118), Color8(16, 88, 84), Color8(8, 56, 58), Color8(4, 32, 36)],
	"archon": [Color8(255, 250, 178), Color8(250, 222, 34), Color8(206, 158, 12), Color8(138, 80, 168), Color8(82, 40, 112), Color8(42, 20, 62), Color8(18, 10, 32)],
	"immortal": [Color8(214, 232, 255), Color8(118, 166, 252), Color8(58, 100, 214), Color8(58, 100, 214), Color8(32, 52, 136), Color8(30, 26, 62), Color8(12, 12, 30)],
}
const DARK := [Color8(18, 10, 32), Color8(82, 40, 112), Color8(138, 80, 168)]
const LTIDE := Color(0.2, 0.5, 0.44)   # 压着点：水本来就浅，灯一亮就成了荧光色
const LIGHTS := {"bishop": Color(0.2, 0.5, 0.44), "archon": Color(0.6, 0.38, 0.85), "immortal": Color(0.4, 0.55, 1.0)}
const RUN := 0.3          # 换位时化成水从这头流到那头要多久

var gushes: Array = []     # 涌起来的水柱 {p, t0, f}
var corals: Array = []     # 长出来的珊瑚 {p, t0, i, f, hold}：只有潮汐柱脚下长（docs/453 §3.3：每只最多一招带尖的）
var arcs: Array = []       # 爪子扫过的弯痕 {p, a, half, r, s, t0, cell, sq}
var jabs: Array = []       # 前肢弹出去的那一下 {a, b, t0, cell}
var scars: Array = []      # 爪子划过留在地上的蚀痕 {a, b, t0, cell, w}
var bubs: Array = []       # 空泡 [点, 几时, 几秒, 横飘, 上升, 多大]
var floods: Array = []     # 连线、水线打出来的那一下 {a, b, hw, t0, sd}
var walls: Array = []      # 分潮：连线裂开，两道浪往两边倒 {a, b, t0}
var fans: Array = []      # 接潮扇浪推出去的那道浪头
var whirls: Array = []     # 涡潮：脚下打旋的水 {e, t0, s, sd}
var flows: Array = []      # 顺着连线送过去的光点 {a, b, t0, dur, n, sd}
var meets: Array = []      # 合潮：两圈水碰到一起的地方 [点, 几时]
var known := {}
var rushes := {}           # 斥亡体冲着：哪一只 → {t0, last, a, s, q}
var kicks := {}            # 哪一只 → [后坐, 几时打出去的]
var feet_now: Array = []


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"shell": true, "shellb": true, "sprig": true}
	hot = [YEL[0], YEL[1], PUR[1]]
	boomy = false
	_as("bishop")


static func on() -> bool:
	return BossPose.Bal.v("boss/tide_canon", 1.0) > 0.0


## 接下来画谁的招
func _as(type: String) -> void:
	sea = SEAS[type]
	CREEP = Color(sea[5], 0.8)


func wave_pal(q: Dictionary) -> Array:
	var s: Array = SEAS[str(q.get("who", "bishop"))]
	return [Color(1.2, 1.25, 1.2), s[0], s[1], s[3], s[5]]


func _rip(p: Vector2, r1: float, now: float, sd: int, dur: float, who := "bishop") -> void:
	_ripple(p, r1, now, sd, dur)
	waves[-1]["who"] = who


func busy() -> bool:
	return not (gushes.is_empty() and corals.is_empty() and arcs.is_empty() and jabs.is_empty() and scars.is_empty() and bubs.is_empty() and floods.is_empty() and walls.is_empty() and fans.is_empty() and whirls.is_empty() and flows.is_empty()
		and known.is_empty() and foams.is_empty() and sprays.is_empty() and swells.is_empty() and waves.is_empty() and chunks.is_empty() and stars.is_empty() and not hit.busy())


## 水是浅色的东西，近处的灯全额打上去就成了荧光蓝：只吃四成，封顶略高于白（12-25）
func lit(p: Vector2) -> Color:
	if not lit_on:
		return Color.WHITE
	var c: Color = Look.actor_mod_lut(p)
	var m: float = maxf(c.r, maxf(c.g, c.b))
	if m <= 1.0:
		return c
	var o: Color = (c / m).lerp(c, 0.4)
	var k: float = minf(1.0, 1.12 / maxf(o.r, maxf(o.g, o.b)))
	return Color(o.r * k, o.g * k, o.b * k, 1.0)


static func ft(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, float(e.r) * 0.8 + 6.0)


static func p2(e: Dictionary) -> bool:
	var m = e.get("partner")
	return int(e.get("gates_passed", 0)) >= 1 or (m is Dictionary and not m.dead and int(m.get("gates_passed", 0)) >= 1)


static func _mine(o) -> bool:
	return o is Dictionary and SEAS.has(str(o.get("type", ""))) and BossPose.tidec(o)


static func _kind(t: Dictionary) -> String:
	match str(t.get("act", "")):
		"pillar": return "pillar"
		"tide_link": return "link"
		"shot": return "line"
		"sweep", "pattern_fan": return "fan"
		"leap": return "leap"
		"breath": return "jab"
		"stab": return "stab"
		"erupt": return "erupt"
		"pattern_ring": return "ring"
	return ""


## 站在自己人身后的东西不压着它：场上有两三具，挑挡得着的那具
func stand(cell: String, i: int, p: Vector2, foot: Vector2, mod: Color, flip := false, cut := 0.0) -> void:
	for f in feet_now:
		if p.y < f.y and absf(p.x - f.x) < float(cells[cell][2]) + 60.0 and p.y > f.y - 190.0:
			own = f
			break
	super(cell, i, p, foot, mod, flip, cut)


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的它们
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()
	vr = w.view_rect(0.0)
	feet_now = es.map(func(e): return ft(e))
	own = feet_now[0] if not feet_now.is_empty() else Vector2.INF
	for e in es:
		if not known.has(int(e.id)):
			known[int(e.id)] = e
			e["cr_act"] = int(p2(e))
		_watch(e, now)
	for id in known.keys():
		var e: Dictionary = known[id]
		if e.get("dead", false) or not es.any(func(x): return is_same(x, e)):
			_gone(e, now)
			known.erase(id)
			rushes.erase(id)
			e.erase("sfx_trail")
			kicks.erase(id)
	for t in g.warns:
		if not _mine(t.get("owner")):
			continue
		if not t.has("cr_own"):
			t["cr_own"] = _kind(t)
			_sd += 1
			t["cr_sd"] = _sd * 37
		if t.done and t.cr_own != "" and not t.has("cr_b"):
			t["cr_b"] = true
			_burst(t.owner, t, now)
	taped(w, "g", false, _fast(es), now, _ground_go.bind(w, es, now))


## 有谁正冲着、跃在空中：贴着它的东西得帧帧跟上
func _fast(es: Array) -> bool:
	return not rushes.is_empty() or es.any(func(e): return float(e.get("dash_t", 0.0)) > 0.0 or float(e.get("air", 0.0)) > 0.0)


func _ground_go(w, es: Array, now: float) -> void:
	_scars(now)
	_foams(now)
	for e in es:
		_pool(w, e, now)
	_whirls(w, now)
	for e in es:
		_link(w, e, now)
	_floods(now)
	_warns(w, now)
	for e in es:
		_race(w, e, now)
	w.tb_flush()


func mid(w, es: Array, now: float) -> void:
	taped(w, "m", true, _fast(es), now, _mid_go.bind(w, es, now))


func _mid_go(w, es: Array, now: float) -> void:
	stars_draw(w, now, DARK)
	_waves(w, now)
	for e in es:
		_rush(w, e, now)
	w.tb_flush()
	_arcs(now)
	_jabs(now)
	for e in es:
		_wrap(e, now, false)
	_walls(now)
	_fans(now)
	_swells(now)
	_corals(now)
	_gushes(now)
	_sprays(now)
	_bubs(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for e in es:
		_wrap(e, now, true)
		var r = rushes.get(int(e.id))
		if r is Dictionary and r.has("tip"):
			_tipglint(w, r.tip, float(r.a), 0.5, now)
	w.tb_flush()
	_flows(now)


## ==== 小件 ====
func gush(p: Vector2, now: float) -> void:
	_sd += 1
	gushes.append({"p": p, "t0": now, "f": _sd % 2 == 0})


## 水柱：一帧拱起、一帧冲到顶，撑一会儿断开，散着落回地里
func _gushes(now: float) -> void:
	gushes = gushes.filter(func(q): return now - float(q.t0) < 0.56)
	for q in gushes:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 170.0):
			continue
		var i: int = 0 if u < 0.05 else (1 if u < 0.24 else (2 if u < 0.42 else 3))
		var p: Vector2 = q.p
		if i == 1 and u < 0.14:   # 顶过头再落回来一点
			p.y -= PX * roundf(3.0 * sin((u - 0.05) / 0.09 * PI))
		stand("gush", i, p, FOOT.gush, Color(1.15, 1.15, 1.15) if u < 0.09 else lit(p), q.f, roundf(26.0 * clampf((u - 0.32) / 0.1, 0.0, 1.0)) if i == 2 else 0.0)
		if i == 3 and not q.has("fm"):
			q["fm"] = true
			foam(p, now, 0.9)


func coral(p: Vector2, now: float, hold: float, i := -1) -> void:
	_sd += 1
	var h: int = h2(_sd, 9)
	corals.append({"p": p, "t0": now, "i": h % 4 if i < 0 else i, "f": h / 4 % 2 == 0, "hold": hold + float(h / 8 % 20) / 100.0})


## 珊瑚：带着水顶上来，站一会儿，缩回水里
func _corals(now: float) -> void:
	corals = corals.filter(func(q): return now - float(q.t0) < 0.4 + float(q.hold))
	for q in corals:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 90.0):
			continue
		if not q.has("up"):
			q["up"] = true
			clod(q.p, 3, Vector2.ZERO, 110.0, 180.0, [TIDE[1], TIDE[2], CORAL[1]])
			foam(q.p + Vector2(0, 4), now, float(q.hold) + 0.4)
		_coral_at(q.p, int(q.i), ease_out(u / 0.1) if u < 0.1 + float(q.hold) else 1.0 - pow((u - 0.1 - float(q.hold)) / 0.3, 1.6), q.f, u < 0.12)


func _coral_at(p: Vector2, i: int, up: float, fl: bool, bright := false) -> void:
	stand("coral", i, p, FOOT.coral, Color(1.15, 1.15, 1.12) if bright else lit(p), fl, roundf(40.0 * (1.0 - clampf(up, 0.0, 1.0))))


func bub(p: Vector2, now: float, n := -1, up := 46.0) -> void:
	_sd += 1
	var h: int = h2(_sd, 13)
	if bubs.size() > 70:
		bubs.pop_front()
	bubs.append([p, now, 0.34 + float(h % 34) / 100.0, float(h / 40 % 31) - 15.0, up * (0.6 + float(h / 1300 % 80) / 100.0), h / 7 % 3 if n < 0 else n])


## 空泡：从地上鼓出来，往上漂，啵地破掉
func _bubs(now: float) -> void:
	bubs = bubs.filter(func(q): return now - float(q[1]) < float(q[2]))
	for q in bubs:
		var u: float = now - float(q[1])
		if u < 0.0 or not seen(q[0], 60.0):
			continue
		var left: float = float(q[2]) - u
		var i: int = mini(int(q[5]), int(u / 0.05)) if left > 0.12 else (3 if left > 0.06 else 4)
		mid_at("bub", i, (q[0] as Vector2) + Vector2(float(q[3]) * u, -float(q[4]) * ease_out(u / float(q[2]))), glow)


## 飞出去的碎甲：前三片黄（蔑死体），后三片蓝（斥亡体）；碎枝是主教的
func bits(p: Vector2, n: int, dir: Vector2, spd: float, up: float, who: String) -> void:
	_throw(p, n, dir, spd, up, "sprig" if who == "bishop" else ("shell" if who == "archon" else "shellb"))


## 一股水沿 a→b 往前流。kind 0 平静、1 涌起来、2 溅开；两头收细，粗细一鼓一鼓的。bat_open 之后用
func _band(a: Vector2, b: Vector2, kind: int, hw: float, now: float, spd: float, col: Color, sd: int, thin := 0.35) -> void:
	var L: float = a.distance_to(b)
	if L < 8.0:
		return
	var d: Vector2 = (b - a) / L
	var nv := d.orthogonal()
	var ph: float = fposmod(-now * spd, 320.0)
	var x := 0.0
	var last: Vector2 = a
	var h0: float = hw * thin
	while x < L - 0.1:
		var s: float = ph + x
		var nx: float = x + 40.0 - fposmod(s, 40.0)
		if nx - x < 1.0:
			nx += 40.0
		nx = minf(nx, L)
		var e: float = minf(nx, L - nx)
		var h1: float = hw * clampf(e / 70.0 + thin, 0.0, 1.0) * (0.86 + 0.14 * sin(nx * 0.031 - now * spd * 0.03 + float(sd % 7)))
		var c: Vector2 = a + d * nx + nv * (sin(nx * 0.017 + float(sd % 60) * 0.1 + now * 0.9) * 5.0 * minf(1.0, e / 60.0))
		var u0: float = fposmod(s, 320.0) / 320.0
		if seen(last, 60.0) or seen(c, 60.0):
			_seg(last, c, u0, minf(1.0, u0 + (nx - x) / 320.0), "stream", kind, h0, col, h1)
		last = c
		h0 = h1
		x = nx


## ==== 两具身体 ====
## 脚下那一小滩墨绿的水，跟着走；沿边两三道慢慢转的水纹
var _pool_c := {}
func _pool(w, e: Dictionary, now: float) -> void:
	var f: Vector2 = ft(e)
	if not seen(f, 100.0) or float(e.get("air", 0.0)) > 0.0:
		return
	var id: int = int(e.id)
	var r: float = (40.0 if e.type == "bishop" else 46.0) + (6.0 if p2(e) else 0.0)
	if e.get("coma", false):
		r += 16.0
	r *= clampf(float(e.get("age", 9.0)) / 0.5, 0.0, 1.0)
	e["cr_pr"] = lerpf(float(e.get("cr_pr", r)), r, 0.12)
	r = roundf(float(e.cr_pr))
	var bt: int = int(now * 10.0)
	var c0 = _pool_c.get(id)
	if c0 == null or int(c0[0]) != bt:
		var m: int = w.tb_mark()
		fan_fill(w, f, disc(f, r, id * 7, 3.0), Color(TIDE[6], 0.5))
		fan_fill(w, f, disc(f, r * 0.72, id * 7 + 3, 3.0), Color(TIDE[5], 0.55))
		for i in 3:
			var h: int = h2(id, i)
			var a0: float = float(h % 628) / 100.0 + now * (0.7 + 0.2 * float(i)) * (1.0 if e.type == "bishop" else -1.0)
			var q := PackedVector2Array()
			for z in 7:
				q.append(gp(f, r * (0.94 - 0.2 * float(i)) + 2.0 * sin(float(z) + now * 2.0), a0 + float(z) * (0.16 + 0.05 * float(h / 700 % 3))))
			rag(w, q, 0.0, 1.0, 3.6, h, [[1.0, Color(TIDE[3], 0.8)], [0.5, Color(TIDE[1], 0.75)]])
		if _pool_c.size() > 8:
			_pool_c.clear()
		_pool_c[id] = [bt, Transform2D(0.0, -f) * w.tb_cut(m), w.tb_cut_cols(m)]   # 存成以脚下为原点的，后面几帧跟着挪
		return
	w.tb_raw(c0[1], c0[2], f)


## 连着两具的那股水。一幕平时看不见，要出连线、要送水的时候从脚下淌出来；二幕一直连着。
## 谁血少，水就往谁那边灌（同时它身上缠一圈水：这时候打它不疼）；谁躺着，另一具拿水养着它
var _lk := {}
func _link(w, e: Dictionary, now: float) -> void:
	var m = e.get("partner")
	if str(e.type) != "bishop" or not (m is Dictionary) or m.dead or not _mine(m):
		return
	var to: Dictionary = m
	var want := 13.0 if p2(e) else 0.0
	var kind := 0
	for o in [e, m]:
		if o.get("pair_shield", false) or o.get("coma", false):
			to = o
			want = 19.0
			kind = 1
	if float(e.get("cr_pulse", -9.0)) > now or float(m.get("cr_pulse", -9.0)) > now:
		want = maxf(want, 18.0)
		kind = 1
	for t in g.warns:   # 连线这一招亮着的时候由它来画
		if not t.done and str(t.get("cr_own", "")) == "link" and is_same(t.owner, e) or is_same(t.owner, m) and str(t.get("cr_own", "")) == "link" and not t.done:
			e["cr_lk"] = float(t.wid)
			return
	var c0 = _lk.get(int(e.id))
	var lv: float = move_toward(float(e.get("cr_lk", 0.0)), want, 1.6 * 60.0 * clampf(now - float(e.get("cr_lt", now)), 0.0, 0.05))
	e["cr_lk"] = lv
	e["cr_lt"] = now
	if lv < 2.0:
		return
	var bt: int = int(now * 24.0)
	if c0 == null or int(c0[0]) != bt:
		var fr: Dictionary = e if is_same(to, m) else m
		bat_open()
		_band(ft(fr), ft(to), kind, lv, now, 210.0 if kind == 1 else 70.0, Color(1, 1, 1, 0.95 if kind == 1 else 0.8), int(e.id))
		c0 = [bt, bat_shut()]
		if _lk.size() > 6:
			_lk.clear()
		_lk[int(e.id)] = c0
	w.tb_flush()
	bat_draw(c0[1])


## 血少的那具身上缠着一圈水：后半圈在身后，前半圈在身前
func _wrap(e: Dictionary, now: float, fr: bool) -> void:
	var k: float = move_toward(float(e.get("cr_sh", 0.0)), 1.0 if e.get("pair_shield", false) and not e.get("coma", false) else 0.0, 0.05 if not fr else 0.0)
	e["cr_sh"] = k
	if k < 0.05 or not seen(e.pos, 120.0):
		return
	bat_open()
	var bz: float = 0.88 if str(e.type) == "bishop" else 1.0   # 主教是人，个头比那两只小一号
	for lay in [[4.0, 46.0, 1.0], [-34.0, 38.0, -1.0]]:   # 腰上一圈、肩上一圈，反着转
		var c: Vector2 = ft(e) + Vector2(0, (-22.0 + float(lay[0])) * bz)
		var r: float = float(lay[1]) * (0.7 + 0.3 * k) * bz
		var a0: float = 0.0 if fr else PI
		var last: Vector2 = c + Vector2(cos(a0) * r, sin(a0) * r * 0.36)
		for z in 6:
			var a1: float = a0 + PI * float(z + 1) / 6.0
			var q: Vector2 = c + Vector2(cos(a1) * r, sin(a1) * r * 0.36)
			var idx: int = posmod(z + (6 if not fr else 0) + int(now * 9.0) * int(lay[2]), 8)
			_seg(last, q, float(idx) / 8.0, float(idx + 1) / 8.0, "stream", 1, 8.0 * k, Color(1, 1, 1, k))
			last = q
	bat_draw(bat_shut())


## 假死赛跑：躺着的那具周围水一点点漫满（满了就起来）；要抢着打倒的那具脚下一圈金线，跟着时间缩短
func _race(w, e: Dictionary, now: float) -> void:
	if not e.get("coma", false):
		return
	var k: float = clampf(1.0 - (float(e.count_end) - now) / maxf(0.1, float(e.count_max)), 0.0, 1.0)
	var f: Vector2 = ft(e)
	_arc_line(w, f, 70.0, -PI * 0.5, -PI * 0.5 + TAU * k, 5.0, TIDE[1])
	_arc_line(w, f, 70.0, -PI * 0.5 + TAU * k, PI * 1.5, 3.0, Color(TIDE[4], 0.8))
	var m = e.get("partner")
	if m is Dictionary and not m.dead and not m.get("coma", false):
		_arc_line(w, ft(m), 62.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 4.0, Color(GOLD, 0.95))
	if int(now * 30.0) % 6 == 0 and int(now * 30.0) != int(e.get("cr_bt", -1)):   # 快起来的时候身边的泡越冒越急
		e["cr_bt"] = int(now * 30.0)
		var h: int = h2(int(now * 30.0), int(e.id))
		if float(h % 100) / 100.0 < 0.25 + 0.75 * k:
			bub(gp(f, 18.0 + float(h / 100 % 40), float(h / 5000 % 628) / 100.0), now, -1, 34.0)


func _arc_line(w, c: Vector2, r: float, a0: float, a1: float, wd: float, col: Color) -> void:
	if a1 - a0 < 0.03 or not seen(c, r + 10.0):
		return
	var q := PackedVector2Array()
	var n: int = maxi(2, int((a1 - a0) * r / 12.0))
	for i in n + 1:
		q.append(gp(c, r, lerpf(a0, a1, float(i) / float(n))))
	w.tb_lines(q, Color(0.02, 0.02, 0.05, 0.6 * col.a), wd + 4.0, false)
	w.tb_lines(q, col, wd, false)


## 一串光点顺着水从 a 送到 b，最后往身上走
func flow(a: Dictionary, b: Dictionary, now: float, n: int, dur := 0.7) -> void:
	_sd += 1
	flows.append({"a": a, "b": b, "t0": now, "dur": dur, "n": n, "sd": _sd})


func _flows(now: float) -> void:
	flows = flows.filter(func(q): return now - float(q.t0) < float(q.dur) + 0.5)
	for q in flows:
		var pa: Vector2 = ft(q.a)
		var pb: Vector2 = ft(q.b)
		var nv: Vector2 = (pb - pa).normalized().orthogonal()
		for i in int(q.n):
			var h: int = h2(int(q.sd), i)
			var u: float = (now - float(q.t0) - float(h % 45) / 100.0) / (float(q.dur) * (0.8 + float(h / 45 % 30) / 100.0))
			if u <= 0.0 or u >= 1.0:
				continue
			var x: float = u * u * (3.0 - 2.0 * u)
			var p: Vector2 = pa.lerp(pb + Vector2(float(h / 90 % 41) - 20.0, -74.0 * maxf(0.0, u - 0.7) / 0.3), x)
			p += nv * sin(u * 8.0 + float(h % 7)) * 8.0 + Vector2(0, -(4.0 + float(h / 60 % 12)) * sin(x * PI))
			mid_at("mote", 1 + h / 7 % 3 if u < 0.85 else 0, p, glow)


## ==== 预警 ====
func _warns(w, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) == "" or not _mine(t.get("owner")):
			continue
		_as(str(t.owner.type))
		_warn(w, t.owner, t, clampf(float(t.t) / maxf(0.01, float(t.dur)), 0.0, 1.0), int(t.cr_sd), now)
	_as("bishop")
	w.tb_flush()


func _warn(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	match str(t.cr_own):
		"pillar":   # 水往中间收，鼓起来，先冒一截珊瑚尖
			var r: float = float(t.r)
			_ring_w(w, p, r, k, sd)
			if not seen(p, r):
				return
			_draw_in(w, p, r, k, sd, SEAS.bishop[1], SEAS.bishop[4], 6)
			w.tb_flush()
			_churn(p + Vector2(0, 8), k, now, sd % 2 == 0)
			if k > 0.62:
				_coral_at(p + Vector2(0, 6), sd % 4, 0.3 * ease_out((k - 0.62) / 0.3) + (0.04 if int(now * 28.0) % 2 else 0.0), sd % 2 == 0)
			_fizz(t, p, r * 0.7, k, now)
		"link":   # 两具之间那股水涨起来
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), false, HARM, COLD)
			w.tb_flush()
			held(w, sd, int(now * 30.0), _band.bind(p, p + d * float(t.len), 1 if k > 0.3 else 0, float(t.wid) * (0.55 + 0.45 * k), now, 120.0 + 300.0 * k, Color.WHITE, sd, 0.7))
			if t.get("swap", false):   # 两具化成水，顺着这股水对着流过去
				var u: float = 1.0 - (float(t.dur) - float(t.t)) / RUN
				if u > 0.0:
					var pa: Vector2 = p + Vector2(0, 14)
					var pb: Vector2 = pa + d * float(t.len)
					_run(pa, pb, u, now, sd)
					_run(pb, pa, u, now, sd + 1)
		"line":   # 贴着地冲过来的一股水；凭空那条，起头的地方水先鼓起来
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			w.tb_flush()
			held(w, sd, int(now * 30.0), _band.bind(p, p + d * float(t.len) * ease_out(k * 1.1), 0 if k < 0.5 else 1, float(t.wid) * (0.4 + 0.4 * k), now, 260.0, Color(1, 1, 1, 0.9), sd, 0.5))
			if not t.has("source"):
				_churn(p, k, now, sd % 2 == 0)
		"fan":
			_fan(w, t, k, sd)
		"leap":   # 影子越来越大
			var r: float = float(t.r)
			_ring_w(w, p, r, k, sd)
			_draw_in(w, p, r, k, sd, PUR[0], PUR[2])
			fan_fill(w, p, disc(p, r * (0.2 + 0.24 * clampf((k - 0.35) / 0.65, 0.0, 1.0)), sd + 1), Color(PUR[4], 0.25 + 0.45 * k))
			_fizz(t, p, r * 0.8, k, now)
		"jab":
			var L: float = float(t.len)
			_lane(w, p, a, L, float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, L, 14.0, k)
			for s in [1.0, -1.0]:
				_creep(w, p + d.orthogonal() * s * 9.0, a, L * 0.94, k, sd + int(s) + 3, 4.0)
		"stab":
			var L: float = float(t.len)
			_lane(w, p, a, L, float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, L, 14.0, k)
			_creep(w, p, a, L * 0.94, k, sd + 3, 4.0)
		"erupt":   # 蜷起来：水往它身上收
			_ring_w(w, p, float(t.r), k, sd)
			_draw_in(w, p, float(t.r), k, sd, BLU[0], BLU[3])
			if k > 0.55:
				_gather(w, p + Vector2(0, -14), k, sd, 70.0)
			_fizz(t, p, float(t.r) * 0.7, k, now)
		"ring":
			var r: float = float(t.r)
			var ga: float = float(t.get("gap_ang", 0.0))
			var gh: float = float(t.get("gap_half", 0.5))
			var o := PackedVector2Array([p])
			var n: int = 24
			for i in n + 1:
				o.append(gp(p, r, ga + gh + (TAU - 2.0 * gh) * float(i) / float(n)))
			for i in range(1, n + 1):
				w.tb_quad(p, o[i], o[i + 1], p, _fill(k))
			rim(w, o, k, HARM, COLD)
			w.tb_flush()
			for i in 11:   # 沿边鼓着一颗颗泡，缺口那边没有
				var h: int = h2(sd, i)
				var c: Vector2 = gp(p, r * (0.84 + float(h % 20) / 100.0), ga + gh + 0.1 + (TAU - 2.0 * gh - 0.2) * (float(i) + float(h / 20 % 60) / 100.0) / 11.0)
				var kk: float = k * 1.5 - float(h / 1200 % 50) / 100.0
				if kk > 0.0:
					mid_at("bub", mini(2, int(kk * 3.0)), c + Vector2(0, -6.0 * kk), glow)
			_gate(w, p, r - 6.0, ga, gh, k)


## 预警圈里零星冒泡，越近越急
func _fizz(t: Dictionary, p: Vector2, r: float, k: float, now: float) -> void:
	var n: int = int(k * k * 9.0)
	if n == int(t.get("cr_fz", 0)):
		return
	t["cr_fz"] = n
	var h: int = h2(int(t.cr_sd), n + 200)
	bub(gp(p, r * float(h % 100) / 100.0, float(h / 100 % 628) / 100.0), now, h / 7000 % 2, 30.0)


## 化成水的身体：一个水包顺着连线冲过去，后头拖着沫
func _run(a: Vector2, b: Vector2, u: float, now: float, sd: int) -> void:
	var L: float = a.distance_to(b)
	var d: Vector2 = (b - a) / maxf(1.0, L)
	var x: float = L * u * u * (3.0 - 2.0 * u)
	var nv := d.orthogonal() * 12.0
	for z in 4:
		var c: Vector2 = a + nv + d * maxf(0.0, x - 30.0 * float(z))
		if seen(c, 80.0) and (z == 0 or x > 30.0 * float(z)):
			stand("swell", 3 - z, c, WFOOT.swell, lit(c), d.x < 0.0, 0.0)
	var n: int = int(x / 46.0)
	if n != int(_run_n.get(sd, -1)):
		if _run_n.size() > 8:
			_run_n.clear()
		_run_n[sd] = n
		spray(a + nv + d * x, now)
		foam(a + nv + d * maxf(0.0, x - 40.0), now, 0.8)

var _run_n := {}


## ==== 结算 ====
func _strike(e: Dictionary, dir: Vector2, now: float, px: float) -> void:
	kicks[int(e.id)] = [{"d": dir, "t0": now} if dir != Vector2.ZERO else {}, now]
	if px > 0.0:
		shake(px)


func _burst(e: Dictionary, t: Dictionary, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var sd: int = int(t.cr_sd)
	var ty: String = str(e.type)
	var lt: Color = LIGHTS[ty]
	match str(t.cr_own):
		"pillar":
			_strike(e, Vector2.ZERO, now, 3.0)
			var r: float = float(t.r)
			if not seen(p, r + 60.0):
				return
			gush(p + Vector2(0, 10), now)
			for i in 4:   # 旁边跟着顶出来几丛珊瑚、几处水花，远近不一
				var h: int = h2(sd, i)
				var q: Vector2 = gp(p, r * (0.42 + float(h % 34) / 100.0), TAU * (float(i) + float(h / 34 % 60) / 100.0) / 4.0)
				if i < 3:
					coral(q, now + 0.02 * float(h % 4), 0.34)
				spray(gp(p, r * (0.7 + float(h / 5000 % 20) / 100.0), TAU * (float(i) + 0.5 + float(h / 90 % 40) / 100.0) / 4.0), now + 0.03 * float(h % 3))
			_rip(p, r * 1.06, now, sd, 0.26)
			waves[-1]["thin"] = true
			hit.splat(p, r * 0.7, now, sd, [TIDE[5], TIDE[4], TIDE[2]], 1.1, 16)
			clod(p, 6, Vector2.ZERO, 210.0, 300.0, [TIDE[0], TIDE[1], TIDE[2]])
			bits(p, 3, Vector2.ZERO, 190.0, 300.0, ty)
			hit.light(p, r * 2.4, lt, 0.36)
		"link", "line":
			_flood(p, p + d * float(t.len), float(t.wid), now, sd, str(t.cr_own) == "link")
			if str(t.cr_own) == "line" and not t.has("source"):
				gush(p, now)
				foam(p + Vector2(0, 6), now, 1.2)
			if t.get("swap", false):
				for o in [e, t.get("b_owner")]:   # 在对面立起来
					if o is Dictionary:
						var f: Vector2 = ft(o)
						_rip(f, 120.0, now, int(o.id) + sd, 0.32)
						for i in 4:
							spray(gp(f, 40.0, 0.8 + TAU * float(i) / 4.0 + float(h2(sd, i) % 60) / 100.0), now + 0.03 * float(i % 3))
						for i in 5:
							bub(f + Vector2(float(i) * 22.0 - 44.0, 6.0 * float(i % 2) - 3.0), now + 0.06 + 0.02 * float(i % 3), -1, 52.0)
						foam(f + Vector2(-34, 4), now + 0.06, 1.3)
						foam(f + Vector2(38, 0), now + 0.1, 1.3)
						hit.light(f, 240.0, LTIDE, 0.4)
						_strike(o, Vector2.ZERO, now, 0.0)
				shake(3.2)
			else:
				_strike(e, Vector2.ZERO, now, 2.2)
		"fan":
			var n: int = int(e.get("cr_sw", 0)) + 1
			e["cr_sw"] = n
			var s: float = 1.0 if n % 2 else -1.0
			if ty == "bishop":   # 他没有爪子：杖一压，一道浪贴着地推出去
				fans.append({"p": p, "a": a, "half": float(t.half), "r": float(t.r), "t0": now, "sd": sd})
				clod(p + d * 40.0, 8, d, 230.0, 220.0, _bitpal(ty))
				hit.light(p + d * 80.0, float(t.r) * 1.5, lt, 0.3)
				_strike(e, d, now, 2.4)
				return
			var cb: String = "clawb" if ty == "immortal" else "claw"
			arcs.append({"p": p, "a": a, "half": float(t.half), "r": float(t.r), "s": s, "t0": now, "cell": cb, "sq": false})
			for z in 3:   # 地上三道弯的抓痕，跟着爪子走的方向，长短不一
				var hz: int = h2(sd, z + 70)
				var c0: float = (-0.72 + 0.4 * float(z) - 0.1 * float(hz % 5) / 5.0) * float(t.half) * s
				_scar_arc(p, float(t.r) * (0.5 + 0.17 * float(z)), a + c0, a + c0 + s * float(t.half) * (0.62 + float(hz / 5 % 30) / 100.0), now + 0.04 + 0.02 * float(z), ty)
			clod(p + d * float(t.r) * 0.6, 12, d, 240.0, 230.0, _bitpal(ty))
			bits(p + d * float(t.r) * 0.6, 3, d, 210.0, 230.0, ty)
			hit.splat(p + d * float(t.r) * 0.62, float(t.r) * 0.45, now, sd, [PUR[4], PUR[3], PUR[1]] if ty == "archon" else [BLU[3], RED[2], BLU[2]], 1.2, 18, d)
			hit.light(p + d * 80.0, float(t.r) * 1.7, lt, 0.26)
			_strike(e, d, now, 2.4)
		"leap":
			var r: float = float(t.r)
			stars.append([p, now, sd, r * 1.05, 1.6])
			_rip(p, r * 1.1, now, sd, 0.24, ty)
			for s in [1.0, -1.0]:   # 双爪并着砸下来的两道
				var v := Vector2.from_angle(PI * 0.5 + s * 0.5)
				_scar(p - v * r * 0.5, p + v * r * 0.6, now, ty)
				arcs.append({"p": p + Vector2(s * r * 0.3, -r * 0.2), "a": PI * 0.5, "half": 1.2, "r": r * 0.62, "s": s, "t0": now, "cell": "claw", "sq": false})
			for i in 16:   # 砸出来的空泡：里头大，外头碎
				var h: int = h2(sd, i)
				var x: float = float(h % 100) / 100.0
				bub(gp(p, r * (0.15 + 0.8 * x), float(i) * 2.4 + float(h / 100 % 50) / 100.0), now + 0.1 * x, 2 if x < 0.45 else h % 2, 70.0)
			hit.splat(p, r * 0.85, now, sd, [PUR[4], PUR[3], PUR[1]], 1.5, 30)
			clod(p, 16, Vector2.ZERO, 260.0, 320.0, _bitpal(ty))
			bits(p, 7, Vector2.ZERO, 230.0, 310.0, ty)
			hit.light(p, r * 2.6, lt, 0.42)
			_strike(e, Vector2.ZERO, now, 3.6)
		"jab":
			var q: Vector2 = p + d * float(t.len)
			jabs.append({"a": p + d * 16.0, "b": q, "t0": now, "cell": "jab"})
			_scar(p + d * 40.0, q, now + 0.05, ty)
			clod_line(p + d * 40.0, q, 40.0, 170.0, _bitpal(ty))
			hit.splat(q, 60.0, now, sd, [PUR[4], PUR[3], PUR[1]], 1.2, 14, d)
			bits(q, 4, d, 220.0, 240.0, ty)
			for i in 4:
				bub(q + Vector2(float(h2(sd, i) % 50) - 25.0, float(h2(sd, i + 9) % 24) - 12.0), now + 0.03 * float(i), -1, 50.0)
			hit.light(q, 200.0, lt, 0.28)
			_strike(e, d, now, 2.6)
		"stab":
			var f: Vector2 = ft(e)
			var n: int = int(e.get("cr_sw", 0)) + 1
			e["cr_sw"] = n
			rushes[int(e.id)] = {"t0": now, "last": f, "a": a, "s": 1.0 if n % 2 else -1.0, "o": f, "n": 0}
			clod(f, 8, -d, 230.0, 210.0, _bitpal(ty))
			spray(f - d * 14.0, now)
			hit.light(f, 170.0, lt, 0.2)
			shake(1.6)
		"erupt":
			var r: float = float(t.r)
			for i in 5:   # 双爪往四面弹开：长短、远近不一的几道弯痕
				var h: int = h2(sd, i)
				arcs.append({"p": p, "a": TAU * (float(i) + float(h % 40) / 100.0) / 5.0, "half": 0.42 + float(h / 40 % 24) / 100.0, "r": r * (0.98 if i % 2 else 0.8), "s": 1.0 if i % 2 else -1.0,
					"t0": now + 0.015 * float(h % 3), "cell": "clawb", "sq": true})
			for i in 18:
				var h: int = h2(sd, i + 30)
				var x: float = float(h % 100) / 100.0
				bub(gp(p, r * (0.3 + 0.66 * x), float(i) * 2.4 + float(h / 100 % 50) / 100.0), now + 0.12 * x, 2 if x < 0.4 else h % 2, 60.0)
			for i in 5:
				spray(gp(p, r * 0.72, 0.4 + TAU * (float(i) + float(h2(sd, i + 60) % 50) / 100.0) / 5.0), now + 0.02 * float(i % 3))
			_rip(p, r * 1.05, now, sd, 0.26, ty)
			hit.splat(p, r * 0.7, now, sd, [BLU[3], RED[2], BLU[2]], 1.2, 22)
			clod(p, 14, Vector2.ZERO, 280.0, 280.0, _bitpal(ty))
			bits(p, 6, Vector2.ZERO, 240.0, 280.0, ty)
			hit.light(p + Vector2(0, -12), 120.0, Color(1.0, 0.25, 0.3), 0.16)   # 中间一瞬红光：爪子里头的颜色
			hit.light(p, r * 2.2, lt, 0.34)
			_strike(e, Vector2.ZERO, now, 3.0)
		"ring":   # 一圈泡一起炸开，弹从里头迸出来
			var r: float = float(t.r)
			var ga: float = float(t.get("gap_ang", 0.0))
			var gh: float = float(t.get("gap_half", 0.5))
			for i in 11:
				var h: int = h2(sd, i)
				var c: Vector2 = gp(p, r * (0.84 + float(h % 20) / 100.0), ga + gh + 0.1 + (TAU - 2.0 * gh - 0.2) * (float(i) + float(h / 20 % 60) / 100.0) / 11.0)
				bubs.append([c, now - 0.2, 0.32, 0.0, 10.0, 2])
				if i % 3 == 0:
					spray(c, now)
			clod(p, 8, Vector2.ZERO, 220.0, 220.0, _bitpal(ty))
			bits(p, 5, Vector2.ZERO, 230.0, 250.0, ty)
			hit.light(p, r * 2.4, lt, 0.26)
			_strike(e, Vector2.ZERO, now, 2.0)


static func _bitpal(ty: String) -> Array:
	return [YEL[1], PUR[1], PUR[2]] if ty == "archon" else ([BLU[1], BLU[2], RED[1]] if ty == "immortal" else [TIDE[0], TIDE[1], TIDE[2]])


func _scar(a: Vector2, b: Vector2, t0: float, ty: String) -> void:
	scars.append({"a": a, "b": b, "t0": t0, "cell": "scarb" if ty == "immortal" else "scar"})


func _scar_arc(c: Vector2, r: float, a0: float, a1: float, t0: float, ty: String) -> void:
	scars.append({"a": c + Vector2.from_angle(a0) * r, "b": c + Vector2.from_angle(a1) * r, "c": c, "r": r, "a0": a0, "a1": a1, "t0": t0, "cell": "scarb" if ty == "immortal" else "scar"})


## 地上的蚀痕：划出来，慢慢往里收干
func _scars(now: float) -> void:
	scars = scars.filter(func(q): return now - float(q.t0) < 1.15)
	if scars.is_empty():
		return
	bat_open()
	for q in scars:
		var u: float = now - float(q.t0)
		if u < 0.0 or not (seen(q.a, 60.0) or seen(q.b, 60.0)):
			continue
		var f: float = ease_out(u / 0.08)
		var out: float = clampf((u - 0.6) / 0.55, 0.0, 1.0)
		if q.has("c"):
			var h0 := 1.5
			var last: Vector2 = (q.c as Vector2) + Vector2.from_angle(lerpf(q.a0, q.a1, 0.3 * out)) * float(q.r)
			for z in range(1, 7):
				var fz: float = float(z) / 6.0
				var v: float = lerpf(0.3 * out, f - 0.3 * out, fz)
				var c1: Vector2 = (q.c as Vector2) + Vector2.from_angle(lerpf(q.a0, q.a1, v)) * float(q.r)
				var h1: float = maxf(1.5, 13.0 * sin(PI * pow(fz, 0.7)) * (1.0 - 0.8 * out))
				_seg(last, c1, fz - 1.0 / 6.0, fz, q.cell, 0, h0, Color(1, 1, 1, 0.95), h1)
				last = c1
				h0 = h1
			continue
		var a: Vector2 = (q.a as Vector2).lerp(q.b, 0.35 * out)
		var b: Vector2 = (q.a as Vector2).lerp(q.b, f - 0.25 * out)
		var hw: float = lerpf(18.0, 12.0, clampf(((q.a as Vector2).distance_to(q.b) - 160.0) / 260.0, 0.0, 1.0)) * (1.0 - 0.75 * out)   # 越长越细：长刺痕粗了像块木板
		_seg(a, a.lerp(b, 0.5), 0.0, 0.5, q.cell, 0, hw, Color(1, 1, 1, 0.95))
		_seg(a.lerp(b, 0.5), b, 0.5, 1.0, q.cell, 0, hw, Color(1, 1, 1, 0.95))
	bat_draw(bat_shut())


## 水线打出来：整条溅开，沿线一处接一处炸起水花
func _flood(a: Vector2, b: Vector2, hw: float, now: float, sd: int, big: bool) -> void:
	floods.append({"a": a, "b": b, "hw": hw, "t0": now, "sd": sd})
	var L: float = a.distance_to(b)
	var d: Vector2 = (b - a) / maxf(1.0, L)
	var nv := d.orthogonal()
	var n: int = int(L / (62.0 if big else 84.0))
	for i in n:
		var h: int = h2(sd, i)
		var s: float = 1.0 if h % 2 else -1.0
		var q: Vector2 = a + d * (L * (float(i) + 0.3 + float(h % 40) / 100.0) / float(maxi(1, n))) + nv * s * hw * 0.5
		if not seen(q, 60.0):
			continue
		spray(q, now + 0.012 * float(h / 40 % 8))
		if h % 3 == 0:
			foam(q, now + 0.2, 0.8)
		if big and h % 4 == 0:
			bits(q, 1, nv * s, 170.0, 230.0, "bishop")
	clod_line(a, b, 56.0, 190.0, [TIDE[0], TIDE[1], TIDE[2]])
	hit.light(a.lerp(b, 0.5), minf(420.0, L * 0.9), LTIDE, 0.3)


func _floods(now: float) -> void:
	floods = floods.filter(func(q): return now - float(q.t0) < 0.4)
	if floods.is_empty():
		return
	g.world.tb_flush()
	bat_open()
	for q in floods:
		var u: float = now - float(q.t0)
		var k: float = 1.0 if u < 0.1 else 1.0 - pow((u - 0.1) / 0.3, 1.5)
		_band(q.a, q.b, 2 if u < 0.24 else 1, float(q.hw) * (1.55 if u < 0.07 else 1.25) * k, now, 700.0, Color(1.15, 1.15, 1.15) if u < 0.07 else Color.WHITE, int(q.sd), 0.7)
	bat_draw(bat_shut())


## 分潮：连线那股水鼓成一道墙，裂成两半往两边倒
func _walls(now: float) -> void:
	walls = walls.filter(func(q): return now - float(q.t0) < 1.0)
	for q in walls:
		var u: float = now - float(q.t0)
		var a: Vector2 = q.a
		var b: Vector2 = q.b
		var L: float = a.distance_to(b)
		var d: Vector2 = (b - a) / maxf(1.0, L)
		var k: float = clampf(u / 0.6, 0.0, 1.0)
		var dn: float = clampf((u - 0.6) / 0.4, 0.0, 1.0)
		var off: float = 5.0 + 5.0 * k + 74.0 * ease_out(dn)
		var hw: float = 30.0 * ease_out(k) * (1.0 - dn * dn * 0.85)
		if hw < 4.0:
			continue
		for s in [1.0, -1.0]:
			var pts := PackedVector2Array()
			var n: int = maxi(3, int(L / 48.0))
			for i in n + 1:
				var f: float = float(i) / float(n)
				var wob: float = float(h2(int(q.sd), i + int(s) * 40) % 13) * dn
				pts.append(a + d * (L * lerpf(0.05, 0.95, f)) + d.orthogonal() * s * (off + wob))
			if s > 0.0:
				pts.reverse()
			_front(pts, int(now * 10.0), hw)
		if u > 0.6 and not q.has("dn"):
			q["dn"] = true
			for i in int(L / 90.0):
				var c: Vector2 = a + d * 90.0 * (float(i) + 0.5)
				if seen(c, 50.0):
					spray(c, now + 0.02 * float(i % 4))
					foam(c, now + 0.1, 0.8)
			hit.light(a.lerp(b, 0.5), minf(380.0, L), LTIDE, 0.28)
			shake(1.8)


## 接潮扇浪：浪头从他脚前往外推，推到头碎成一排水花
func _fans(now: float) -> void:
	fans = fans.filter(func(q): return now - float(q.t0) < 0.46)
	for q in fans:
		var u: float = now - float(q.t0)
		if not seen(q.p, float(q.r) + 60.0):
			continue
		var r: float = float(q.r) * lerpf(0.3, 0.98, ease_out(u / 0.32))
		var k: float = 1.0 - pow(clampf((u - 0.28) / 0.18, 0.0, 1.0), 2.0)
		var pts := PackedVector2Array()
		for z in 15:
			var f: float = float(z) / 14.0
			pts.append((q.p as Vector2) + Vector2.from_angle(float(q.a) + float(q.half) * (0.94 - 1.88 * f)) * (r + float(h2(int(q.sd), z) % 9)))
		_front(pts, int(now * 12.0), 34.0 * k * clampf(u / 0.06, 0.4, 1.0))
		if u > 0.26 and not q.has("dn"):
			q["dn"] = true
			for z in 7:
				var h: int = h2(int(q.sd), z + 20)
				var c: Vector2 = (q.p as Vector2) + Vector2.from_angle(float(q.a) + float(q.half) * (float(z) - 3.0 + float(h % 50) / 100.0) / 3.4) * float(q.r) * (0.84 + float(h / 50 % 14) / 100.0)
				if h % 3 > 0:
					spray(c, now + 0.015 * float(h % 4))
				foam(c, now + 0.1, 0.8)


## 涡潮：脚下三股水打着旋往外甩，两具转的方向相反
func _whirls(w, now: float) -> void:
	whirls = whirls.filter(func(q): return now - float(q.t0) < 2.0)
	for q in whirls:
		if q.e.get("dead", false) or q.e.get("coma", false):
			continue
		var c: Vector2 = ft(q.e)
		if not seen(c, 130.0):
			continue
		calm(w, "wh%d" % int(q.sd), hash(c), now, _whirl_in.bind(q, c))
	w.tb_flush()


func _whirl_in(w, now: float, q: Dictionary, c: Vector2) -> void:
	var u: float = now - float(q.t0)
	var al: float = clampf(minf(u / 0.25, (2.0 - u) / 0.4), 0.0, 1.0)
	for i in 5:
		var h: int = h2(int(q.sd), i)
		var a0: float = TAU * (float(i) + float(h % 40) / 100.0) / 5.0 + float(q.s) * u * 3.4
		var L: float = (78.0 + float(h / 40 % 40)) * (0.4 + 0.6 * al)
		var p := PackedVector2Array()
		for z in 9:
			var f: float = float(z) / 8.0
			p.append(gp(c, 20.0 + L * f, a0 - float(q.s) * 1.5 * f))
		rag(w, p, 0.0, 1.0, 9.0 + float(h / 1600 % 5), h, [[1.0, Color(TIDE[5], 0.9 * al)], [0.7, Color(TIDE[3], al)], [0.28, Color(TIDE[0], al)]])


## 爪子扫过去：一道贴着边，一道在里头；亮黄（蓝）的边，芯子发紫（红）
func _arcs(now: float) -> void:
	arcs = arcs.filter(func(q): return now - float(q.t0) < 0.3)
	for q in arcs:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, float(q.r) + 40.0):
			continue
		var f1: float = ease_out(u / 0.09)
		var f0: float = clampf((u - 0.11) / 0.19, 0.0, 1.0)
		var fr: int = 0 if u < 0.09 else (1 if u < 0.18 else 2)
		for lay in ([[1.0, 0.0], [0.66, 0.18]] if float(q.half) > 0.9 else [[1.0, 0.0]]):
			var g1: float = clampf(f1 - float(lay[1]) * (1.0 - f1), 0.0, 1.0)
			var g0: float = minf(f0 * f0, g1)
			if g1 - g0 < 0.04:
				continue
			var hw: float = minf(34.0, float(q.r) * float(q.half) * 0.36)
			var r: float = float(q.r) * float(lay[0]) - hw * 0.86
			var pts := PackedVector2Array()
			var us := PackedFloat32Array()
			var hs := PackedFloat32Array()
			for z in 11:
				var f: float = lerpf(g0, g1, float(z) / 10.0)
				var a: float = float(q.a) + float(q.half) * (2.0 * f - 1.0) * float(q.s)
				pts.append(gp(q.p, r, a) if q.sq else (q.p as Vector2) + Vector2.from_angle(a) * r)
				us.append(f)
				hs.append(clampf(float(z) / 6.0, 0.05, 1.0) * clampf((10.0 - float(z)) / 2.5 + 0.12, 0.0, 1.0))
			strip(pts, us, str(q.cell), fr, hw * (-1.0 if float(q.s) > 0.0 else 1.0), Color(1.15, 1.15, 1.15) if u < 0.06 else Color.WHITE, Vector2.ZERO, false, hs)


## 前肢弹出去：两帧到头，停一下，收回来
func _jabs(now: float) -> void:
	jabs = jabs.filter(func(q): return now - float(q.t0) < 0.26)
	for q in jabs:
		var u: float = now - float(q.t0)
		var a: Vector2 = q.a
		var b: Vector2 = a.lerp(q.b, 0.62 if u < 0.03 else 1.0)
		if u > 0.17:
			b = a.lerp(q.b, 1.0 - 0.7 * (u - 0.17) / 0.09)
		if not (seen(a, 60.0) or seen(b, 60.0)):
			continue
		strip(PackedVector2Array([a, a.lerp(b, 0.5), b]), PackedFloat32Array([0.0, 0.5, 1.0]), str(q.cell), 0 if u < 0.07 else (1 if u < 0.17 else 2), 30.0, Color(1.15, 1.15, 1.15) if u < 0.07 else Color.WHITE)


## ==== 斥亡体冲着 ====
## 前头两道水劈开，爪子一直顶在尖上；停下来那一刻左一下右一下地挥过去
func _rush(w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if e.get("coma", false):   # 冲到一半被打倒：残影一起收掉，不留在地上
		rushes.erase(id)
	if not rushes.has(id):
		if e.has("sfx_trail"):
			e.erase("sfx_trail")
		return
	var r: Dictionary = rushes[id]
	var f: Vector2 = ft(e)
	var a: float = float(r.a)
	var v := Vector2.from_angle(a)
	var go: bool = float(e.get("dash_t", 0.0)) > 0.0 or (e.get("kb", Vector2.ZERO) as Vector2).length() > 330.0
	if not go and now - float(r.t0) > 0.12:
		rushes.erase(id)
		e.erase("sfx_trail")
		arcs.append({"p": f + v * 6.0, "a": a, "half": 1.15, "r": 92.0, "s": float(r.s), "t0": now, "cell": "clawb", "sq": false})
		_scar(r.o, f, now, "immortal")
		clod(f + v * 40.0, 7, v, 200.0, 200.0, _bitpal("immortal"))
		bits(f + v * 40.0, 2, v, 190.0, 220.0, "immortal")
		return
	var k: float = clampf((now - float(r.t0)) / 0.06, 0.3, 1.0)
	_streaks(w, f - v * 20.0, a, 170.0 * k, 20.0, now, id, 7)
	var tip: Vector2 = f + v * (62.0 + 50.0 * maxf(0.0, -v.y)) + Vector2(0, -10)
	_prow(w, tip, a, 0.56 * k, now)
	r["tip"] = tip
	strip(PackedVector2Array([f + v * 6.0 + Vector2(0, -12), tip + v * 14.0]), PackedFloat32Array([0.35, 1.0]), "jabb", 0 if now - float(r.t0) < 0.08 else 1, 24.0, Color.WHITE)
	while f.distance_to(r.last) > 34.0:
		r.last = (r.last as Vector2).move_toward(f, 34.0) if f.distance_to(r.last) < 400.0 else f
		r.n = int(r.n) + 1
		var s: float = 1.0 if int(r.n) % 2 else -1.0
		clod((r.last as Vector2) + v.orthogonal() * s * 12.0, 2, v.orthogonal() * s, 150.0, 170.0, [TIDE[1], TIDE[2], BLU[1]])
		if int(r.n) % 3 == 1:
			spray((r.last as Vector2) + v.orthogonal() * s * 24.0, now)
	e["sfx_trail"] = [[e.pos - v * 54.0, 0.3, Color8(12, 14, 40)], [e.pos - v * 32.0, 0.42, Color8(24, 36, 100)], [e.pos - v * 14.0, 0.5, Color8(58, 100, 214)]]


## ==== 看着的那些事 ====
func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	var ty: String = str(e.type)
	var f: Vector2 = ft(e)
	for q in e.get("tide_ev", []):
		match str(q.k):
			"fan":   # 异体同心：两具一前一后做同一个动作，中间那股水闪一下
				var d := Vector2.from_angle(float(q.a))
				_sd += 1
				waves.append({"p": f + Vector2(0, -8), "a": float(q.a), "half": 0.72, "r0": 26.0, "r1": 96.0, "t0": now, "dur": 0.26, "sd": _sd, "who": ty})
				clod(f + d * 34.0, 6, d, 190.0, 190.0, _bitpal(ty))
				bits(f + d * 34.0, 2, d, 170.0, 200.0, ty)
				hit.light(f + d * 40.0, 170.0, LIGHTS[ty], 0.24)
				e["cr_pulse"] = now + 0.45
				_strike(e, d, now, 0.0)
			"twin":   # 合潮：两具各踏一脚，两圈水推出去，到中间撞起来
				_rip(f, 150.0, now, id + int(now * 10.0), 0.5)
				waves[-1]["thin"] = true
				clod(f, 5, Vector2.ZERO, 190.0, 190.0, [TIDE[0], TIDE[1], TIDE[2]])
				hit.light(f, 190.0, LIGHTS[ty], 0.26)
				_strike(e, Vector2.ZERO, now, 1.2)
				if q.has("mid"):
					meets.append([q.mid, now + float(q.after)])
			"wall":
				_sd += 1
				walls.append({"a": q.a, "b": q.b, "t0": now, "sd": _sd})
				e["cr_pulse"] = now + 0.6
			"burst_out":   # 换位：从水里冒出来，带起一圈水
				_rip(f, 130.0, now, id + int(now * 10.0), 0.34)
				for i in 4:
					spray(gp(f, 40.0, TAU * (float(i) + float(h2(id + int(now * 7.0), i) % 55) / 100.0) / 4.0), now + 0.03 * float(i % 3))
				clod(f, 8, Vector2.ZERO, 210.0, 230.0, [TIDE[0], TIDE[1], TIDE[2]])
				_strike(e, Vector2.ZERO, now, 1.4)
			"whirl":
				_sd += 1
				whirls.append({"e": e, "t0": now, "s": float(q.s), "sd": _sd})
				foam(f, now, 1.6)
			"mend":   # 归还骨血：光点顺着水送过去
				e["cr_pulse"] = now + 1.1
				flow(e, q.to, now, 22, 0.75)
				_strike(e, Vector2.ZERO, now, 0.0)
			"mended":
				var tf: Vector2 = ft(e)
				_rip(tf, 86.0, now, id, 0.36)
				hit.light(tf + Vector2(0, -24), 200.0, LTIDE, 0.45)
				for i in 6:
					bub(tf + Vector2(float(i) * 14.0 - 35.0, 5.0 * float(i % 2)), now + 0.03 * float(i % 4), -1, 58.0)
				foam(tf, now, 1.4)
			"call":   # 召潮：几处水面先翻起来，半秒后从里头爬出来
				for s in q.at:
					swell(s, now, float(q.dur))
			"called":
				_rip(f, 120.0, now, id, 0.4)
				_strike(e, Vector2.ZERO, now, 1.4)
			"shot":
				hit.light(q.p, 90.0, LTIDE, 0.16)
			"rage":   # 另一半倒下了：只剩本能
				_rip(f, 130.0, now, id, 0.3, ty)
				hit.light(f + Vector2(0, -20), 260.0, Color(1.0, 0.25, 0.3), 0.4)
				clod(f, 10, Vector2.ZERO, 220.0, 240.0, _bitpal(ty))
				_strike(e, Vector2.ZERO, now, 2.0)
	e.erase("tide_ev")
	for q in meets:
		if now >= float(q[1]) and not q[1] == INF:
			q[1] = INF
			for i in 3:
				var h: int = h2(int(now * 10.0), i)
				spray((q[0] as Vector2) + Vector2(float(h % 60) - 30.0, float(h / 60 % 40) - 20.0), now + 0.03 * float(i))
			foam(q[0], now, 0.9)
	meets = meets.filter(func(q): return q[1] != INF)
	_leaping(e, f, now)
	var a: int = int(p2(e))
	if a != int(e.get("cr_act", a)):   # 过幕：两具脚下的水一起涌上来，之后一直连着
		e["cr_act"] = a
		for i in 7:
			var h: int = h2(id + a, i)
			var q: Vector2 = gp(f, 72.0 + float(h % 50), TAU * (float(i) + float(h / 66 % 60) / 100.0) / 7.0)
			swell(q, now, 0.24 + 0.03 * float(h % 4))
			spray(q, now + 0.22 + 0.03 * float(h % 4))
			bub(q, now + 0.3, -1, 60.0)
		gush(f + Vector2(-70, -14), now)
		gush(f + Vector2(74, -6), now + 0.06)
		_rip(f, 230.0, now, id + a, 0.42)
		clod(f, 16, Vector2.ZERO, 300.0, 300.0, _bitpal(ty))
		bits(f, 6, Vector2.ZERO, 240.0, 300.0, ty)
		hit.light(f, 420.0, LTIDE, 0.6)
		_strike(e, Vector2.ZERO, now, 4.0)
	var c: bool = e.get("coma", false)
	if c != e.get("cr_coma", c):
		if c:   # 倒下去：身子拍在水里
			clod(f, 12, Vector2.ZERO, 210.0, 190.0, _bitpal(ty))
			_rip(f, 130.0, now, id, 0.36)
			for i in 3:
				spray(f + Vector2(-44.0 + 44.0 * float(i), 6.0 + 4.0 * float(i % 2)), now + 0.4 + 0.04 * float(i))
			shake(2.4)
		else:   # 起来
			_rip(f, 150.0, now, id + 3, 0.36)
			for i in 5:
				spray(gp(f, 46.0, TAU * (float(i) + float(h2(id, i) % 50) / 100.0) / 5.0), now + 0.03 * float(i % 3))
			clod(f, 12, Vector2.ZERO, 230.0, 280.0, [TIDE[0], TIDE[1], TIDE[2]])
			hit.light(f, 300.0, LTIDE, 0.45)
			_strike(e, Vector2.ZERO, now, 2.6)
	e["cr_coma"] = c
	if not e.has("cr_in"):   # 登场：水先翻起来，从里头站起来
		e["cr_in"] = true
		if float(e.get("age", 0.0)) < 1.0:
			e["sfx_sink"] = -now - 0.16
			e["rise_cut"] = true
			swell(f, now, 0.2)
			_rip(f, 150.0, now + 0.12, id, 0.36)
			for i in 5:
				spray(gp(f, 44.0, TAU * (float(i) + float(h2(id, i) % 50) / 100.0) / 5.0), now + 0.14 + 0.03 * float(i % 3))
			clod(f, 10, Vector2.ZERO, 200.0, 260.0, [TIDE[0], TIDE[1], TIDE[2]])
			if ty == "bishop":
				gush(f + Vector2(-52, -8), now + 0.2)
				gush(f + Vector2(50, -2), now + 0.26)
	var ks: Array = kicks.get(id, [{}, -9.0])
	kick = ks[0]
	body_feel(e, now, _left(e), now - float(ks[1]))


## 虾钳重击：蹲 0.4 秒，蹬地那一下
func _leaping(e: Dictionary, f: Vector2, now: float) -> void:
	var t = e.get("leap")
	if t is Dictionary and float(t.t) / maxf(0.01, float(t.dur)) >= 0.4:
		if not t.has("cr_jump"):
			t["cr_jump"] = true
			clod(f, 9, Vector2.ZERO, 200.0, 210.0, _bitpal("archon"))
			_rip(f, 90.0, now, int(e.id), 0.24, "archon")
			for i in 4:
				bub(f + Vector2(float(i) * 16.0 - 24.0, 0), now + 0.02 * float(i), -1, 40.0)
			spray(f + Vector2(-26, 2), now)
			spray(f + Vector2(28, 0), now + 0.03)


func _left(e: Dictionary) -> float:
	var left := INF
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and str(t.get("cr_own", "")) in ["fan", "jab", "stab", "erupt"]:
			left = minf(left, float(t.dur) - float(t.t))
	return left


## 倒下：连着的那股水先断，两具各自沉回自己那滩水里
func _gone(e: Dictionary, now: float) -> void:
	if not e.get("dead", false):
		return
	var ty: String = str(e.type)
	var f: Vector2 = ft(e)
	var m = e.get("partner")
	if ty == "bishop" and m is Dictionary:
		_flood(f, ft(m), 20.0, now, int(e.id), true)
	_rip(f, 200.0, now, int(e.id), 0.5, ty)
	hit.splat(f, 90.0, now, int(e.id), [TIDE[5], TIDE[4], TIDE[2]], 2.4, 24)
	clod(f + Vector2(0, -30), 18, Vector2.ZERO, 280.0, 300.0, _bitpal(ty))
	bits(f + Vector2(0, -34), 9, Vector2.ZERO, 250.0, 310.0, ty)
	hit.light(f + Vector2(0, -20), 420.0, LIGHTS[ty], 0.8)
	for q in g.fx:
		if str(q.get("name", "")) == str(e.tex) + "_death" and not q.has("sink"):
			var lie: float = float(q.max) + 0.5
			q["sink"] = [lie, 1.8, 6.0, 90.0]
			q.max = lie + 1.8
			q.life = float(q.life) + 2.3
			q.erase("shatter")
			for i in 6:
				var h: int = h2(int(e.id), i + 40)
				foam(f + Vector2((float(i) - 2.5) * 22.0, 6.0 + float(h % 12)), now + lie + 0.2 + 0.2 * float((i * 5) % 6), 1.2)
	shake(4.0)

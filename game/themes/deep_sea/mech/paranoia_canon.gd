extends "res://scripts/render/canon/canon_sea.gd"
## 偏执泡影的画面（照原作改，docs/448 §19）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里她是吃下海嗣肉的海沫，「变成最厌恶的样子」：骨头长成的笼子里两团乳黄的光，拖着鳍裙；大群的祈望堵住她的喉咙，她发不出声音，只剩泡沫（PRTS）。
## 所以全场只有四样料：泡、骨笼（连着里头的光）、海水（一阶段紫、二阶段青蓝）、海沫从前的影子（一层沫）。
## 每一样东西都有来路：骨笼从水里升起来再沉下去；影子从泡里出来、散成沫；光从她那两团光里射出来；泡先从水面鼓起来。没有一件是凭空出现、整件消失的。
## 认预警靠 act / skin（_kind），认完打上 cr_own；旧画法（paranoia_combo_draw、boss_beam、telegraph 的结算特效）看 BossPose.parac 让开。
## 小件烘在 fx/paranoia/canon.png（tools/paranoia_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const BossPose = preload("res://scripts/render/boss_pose.gd")
const PATH := "res://themes/deep_sea/fx/paranoia/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 32, 4],
	"crest_c": [0, 32, 160, 32, 4],
	"swell": [0, 64, 60, 30, 4],
	"swell_c": [240, 64, 60, 30, 4],
	"ray": [480, 64, 160, 30, 1],
	"thread": [464, 142, 80, 5, 2],
	"fake": [562, 130, 12, 12, 3],
	"spray": [0, 94, 58, 54, 4],
	"spray_c": [232, 94, 58, 54, 4],
	"foam": [464, 94, 34, 18, 5],
	"foam_c": [464, 112, 34, 18, 5],
	"mote": [464, 130, 9, 9, 4],
	"chip": [500, 130, 10, 10, 6],
	"girl": [0, 148, 64, 46, 9],
	"bubble": [0, 194, 58, 62, 8],
	"cage": [464, 194, 26, 34, 6],
	"rib": [0, 256, 46, 78, 3],
	"veil": [138, 256, 160, 30, 2],
	"orb_l": [458, 256, 46, 46, 3],
	"orb_s": [138, 286, 26, 26, 4],
	"orb_m": [242, 286, 34, 34, 4],
}
const FOOT := {"bubble": Vector2(29, 59), "cage": Vector2(13, 29)}
const GIRL_X := [32, 32, 32, 16, 36, 32, 32, 32, 32]   # 脚在格子里第几列（和 tools/paranoia_props_gen.py 一致）
const GIRL_Y := 44.0
const RIB_X := [28.0, 24.0, 23.0]

const VIO := [Color8(250, 240, 255), Color8(222, 190, 255), Color8(178, 120, 250), Color8(124, 66, 206), Color8(80, 40, 150), Color8(48, 26, 98), Color8(28, 16, 58)]
const CYA := [Color8(240, 254, 255), Color8(176, 238, 250), Color8(92, 206, 232), Color8(40, 152, 190), Color8(18, 104, 142), Color8(10, 66, 98), Color8(6, 38, 60)]
const MILK := [Color8(255, 253, 240), Color8(255, 234, 184), Color8(232, 190, 130)]
const BONES := [Color8(240, 243, 238), Color8(200, 210, 214), Color8(146, 162, 178)]
const DARK := [Color8(20, 10, 40), Color8(48, 26, 98), Color8(178, 120, 250)]
const LIGHT := Color(1.0, 0.86, 0.6)       # 她那两团光照在地上
const SEEP := 0.35        # 骨笼升起来几秒

var foams: Array = []      # 水退下去留的沫 [点, 哪种, 几时, 几秒, 翻不翻, 哪套颜色]
var cages: Array = []      # 骨笼 {p, t0, out, i, ey 开火的那只眼, w 或者跟着哪条预警, hit}
var rays: Array = []       # 射出来的光 {w, e, t0, until}
var pops: Array = []       # 破开的大泡 [点, 几时, 翻不翻, 里头有没有人]
var girls := {}            # 泡里的影子：哪一只 → {t0, hits, hit_t, p}
var runs: Array = []       # 冲过来的影子 {ln, e, sd, last, n, stop, cut}
var stains: Array = []     # 地上渗开的侵蚀 [点, 半径, 几时, 第几下, 种子]
var known := {}            # 在场的 → e
var aura := {}             # 哪一只 → 圈现在多大
var hit_t := -9.0
var kick_id := -1
var act := 0
var pool := {}             # 二阶段她脚下的水 {p, t0}
var shell := {}            # 骨肋 {id: {t0, n 还剩几根, out}}


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"chip": true}
	hot = [VIO[0], VIO[2], VIO[4]]
	boomy = false
	_pal(false)


func _pal(cyan: bool) -> void:
	red = "_c" if cyan else ""
	sea = CYA if cyan else VIO
	CREEP = Color(sea[5], 0.8)


static func on() -> bool:
	return BossPose.Bal.v("boss/paranoia_canon", 1.0) > 0.0


func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.2, 1.18, 1.25), sea[0], sea[1], sea[3], sea[5]]


func busy() -> bool:
	return not (foams.is_empty() and cages.is_empty() and rays.is_empty() and pops.is_empty() and runs.is_empty() and stains.is_empty() and known.is_empty()
		and sprays.is_empty() and swells.is_empty() and waves.is_empty() and chunks.is_empty() and stars.is_empty() and pool.is_empty() and not hit.busy())


static func ft(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, 38.0)


## 她那两团光在哪
static func eye(e: Dictionary) -> Vector2:
	return e.pos + Vector2(6.0 if e.get("fx", 1.0) >= 0.0 else -6.0, -60.0 if int(e.phase) == 2 else -76.0)


static func _mine(o) -> bool:
	return o is Dictionary and str(o.get("type", "")) == "paranoia"


## 这条预警是哪一招（空 = 不归这里画）
static func _kind(t: Dictionary) -> String:
	match str(t.get("skin", "")):
		"gaze": return "gaze"
		"howl": return "howl"
	match str(t.get("act", "")):
		"burst": return "stain"
		"pattern_ring": return "ring"
		"final_attack": return "swell" if str(t.get("motion", "")) == "swelling" else ("orb" if float(t.r) > 20.0 else "choke")
	return "drift" if str(t.get("shape", "")) == "line" else ""


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的她
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()   # 预警里立着的小件也压在队长上面：这一帧从这里开始收
	vr = w.view_rect(0.0)
	own = ft(es[0]) if not es.is_empty() else Vector2.INF
	if not es.is_empty():
		act = int(es[0].get("pc_act", 0))
		_pal(int(es[0].phase) == 2)
	for e in es:
		if not known.has(int(e.id)):
			known[int(e.id)] = e
			e["cr_act"] = int(e.get("pc_act", -1))
		_watch(e, now)
	for id in known.keys():
		var e: Dictionary = known[id]
		if e.get("dead", false) or not es.any(func(x): return is_same(x, e)):
			_gone(e, now)
			known.erase(id)
			aura.erase(id)
	_events(now)
	for t in g.warns:
		if not _mine(t.get("owner")):
			continue
		if not t.has("cr_own"):
			t["cr_own"] = _kind(t)
			_sd += 1
			t["cr_sd"] = _sd * 37
			if t.cr_own == "gaze" and t.get("no_eye", false):   # 不从她身上射出来的：起点升起一只骨笼
				cages.append({"p": t.pos, "t0": now, "out": INF, "i": _sd % 2, "w": t})
		if t.done and t.cr_own != "" and not t.has("cr_b"):
			t["cr_b"] = true
			if not (str(t.act) == "final_attack" and g.bai.finals.cancelled(t)):
				_burst(t.owner, t, now)
	for e in es:
		_pool(w, e, now)
		_aura(w, e, now)
	_ebb(w, now)
	_stains(w, now)
	_foams(now)
	_warns(w, now)
	for e in es:
		_hover(w, e, now)
		_tells(w, e, now)
	_lanes(w, now)


func mid(w, es: Array, now: float) -> void:
	w.tb_flush()
	stars_draw(w, now, DARK)
	_waves(w, now)
	_rings(w, now)
	for e in es:
		_links(w, e, now)
		_ribs(e, now, false)
	_run_water(w, now)
	w.tb_flush()
	_swells(now)
	_cages(now)
	for e in es:
		_decoys(e, now)
	_runs(now)
	_pops(now)
	_sprays(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for e in es:
		_ribs(e, now, true)
		_fakes(e)
	_rays(w, now)
	_hazards(w, now)
	for q in runs:
		if q.has("tip"):
			_tipglint(w, q.tip, (q.ln.d as Vector2).angle(), 0.8, now)
	for e in es:
		_glow(w, e, now)
	w.tb_flush()


## ==== 小件 ====
func _foams(now: float) -> void:
	foams = foams.filter(func(q): return now - float(q[2]) < float(q[3]))
	for q in foams:
		var u: float = now - float(q[2])
		if u < 0.0 or not seen(q[0], 60.0):
			continue
		var al: float = ceilf(clampf(minf(u / 0.12, (float(q[3]) - u) / 0.4), 0.0, 1.0) * 4.0) / 4.0
		mid_at("foam" + str(q[5]), q[1], q[0], Color(lit(q[0]), al * 0.85), q[4])


func foam(p: Vector2, now: float, life := 1.0) -> void:
	_sd += 1
	var h: int = h2(_sd, 5)
	foams.append([p, h % 5, now, life, h / 5 % 2 == 0, red])


## 带子的一段：u0–u1 = 取贴图的哪一截，攒进这一批（bat_open 之后用）
func _seg(a: Vector2, b: Vector2, u0: float, u1: float, cell: String, kind: int, hw: float, col: Color, hw1 := -1.0) -> void:
	var c: Array = cells[cell]
	var sz := Vector2(tx.get_size())
	var d: Vector2 = (b - a).normalized().orthogonal() * hw
	var x0: float = (float(c[0] + c[2] * kind) + 0.5 + (float(c[2]) - 1.0) * u0) / sz.x
	var x1: float = (float(c[0] + c[2] * kind) + 0.5 + (float(c[2]) - 1.0) * u1) / sz.x
	var v0: float = float(c[1]) / sz.y
	var v1: float = float(c[1] + c[3]) / sz.y
	var at: int = (_bat[0] as PackedVector2Array).size()
	var d1: Vector2 = d if hw1 < 0.0 else d * (hw1 / maxf(0.1, hw))
	_bat[0].append_array([a + d, a - d, b + d1, b - d1])
	_bat[1].append_array([Vector2(x0, v1), Vector2(x0, v0), Vector2(x1, v1), Vector2(x1, v0)])
	_bat[2].append_array([col, col, col, col])
	_bat[3].append_array([at, at + 1, at + 2, at + 1, at + 3, at + 2])


## 海沫的影子：i = 哪个动作，左右看 fl
func _girl(i: int, p: Vector2, fl: bool, al := 1.0, cut := 0.0) -> void:
	stand("girl", i, p, Vector2(GIRL_X[i], GIRL_Y), Color(glow, al), fl, cut)


## 光往一个点收
func _gather(w, c: Vector2, k: float, sd: int, r: float) -> void:
	w.tb_flush()
	for i in 7:
		var h: int = h2(sd, i + 70)
		var f: float = fmod(k * (1.5 + float(h % 60) / 60.0) + float(h / 60 % 100) / 100.0, 1.0)
		mid_at("mote", 3 - int(f * 2.9), c + Vector2.from_angle(float(h % 628) / 100.0) * r * (0.7 + float(h / 700 % 60) / 100.0) * (1.0 - f), Color(glow, minf(1.0, f * 4.0)))


## 水面上一小圈水纹往外推：声音出不来，只剩这个
func _ripple(p: Vector2, r1: float, now: float, sd: int, dur := 0.5) -> void:
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 26.0, "r1": r1, "t0": now, "dur": dur, "sd": sd})


## ==== 场地 ====
## 二阶段：海水从她脚下一点点漫出来，跟着她走得慢半拍；水面上几道断开的水纹
func _pool(w, e: Dictionary, now: float) -> void:
	if int(e.phase) != 2:
		return
	if pool.is_empty() or pool.has("off"):
		pool = {"p": ft(e), "t0": now + (0.45 if e.has("pc_fall") else 0.0)}
	var f: Vector2 = ft(e)
	pool.p = (pool.p as Vector2).lerp(f, 1.0 - exp(-3.0 * g.get_process_delta_time()))
	_pool_draw(w, pool.p, ease_out((now - float(pool.t0)) / 1.6), now)


func _ebb(w, now: float) -> void:
	if pool.is_empty() or not pool.has("off"):
		return
	var k: float = minf(1.0, 1.0 - (now - float(pool.off)) / 1.6)   # 到点以前水还在原处，不往外涨
	if k <= 0.0:
		pool = {}
		return
	_pool_draw(w, pool.p, k * k, now)


func _pool_draw(w, c: Vector2, k: float, now: float) -> void:
	if k <= 0.02:
		return
	var R: float = 210.0 * k
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var o := PackedVector2Array()
	for i in 40:
		var an: float = TAU * float(i) / 40.0
		var q: float = 1.0 + 0.07 * sin(an * 3.0 + now * 0.5) + 0.045 * sin(an * 7.0 - now * 0.4)
		o.append(gp(c, R * q * 1.9, an))
		a.append(gp(c, R * q, an))
		b.append(gp(c, R * q * 0.62, an))
	fan_fill(w, c, o, Color(CYA[6], 0.16))
	fan_fill(w, c, a, Color(CYA[6], 0.34))
	fan_fill(w, c, b, Color(CYA[5], 0.3))
	for q in 6:
		var h: int = h2(q, 91)
		var f: float = fmod(now * (0.16 + float(h % 10) / 100.0) + float(h / 10 % 100) / 100.0, 1.0)
		var a0: float = float(q) * 1.13 + float(h / 90 % 60) / 60.0
		var m := PackedVector2Array()
		for i in 7:
			m.append(gp(c, R * (0.2 + 0.78 * f) + 3.0 * sin(float(i) * 1.9 + float(q)), a0 + (0.5 + float(h % 50) / 70.0) * float(i) / 6.0))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 5.0) * 0.7
		rag(w, m, 0.0, 1.0, 4.0, h, [[1.0, Color(CYA[4], al)], [0.42, Color(CYA[2], al)]])


## 认知负担：原作的圈就是一圈水。外沿一道不断的细水线，几截浪头贴着它慢慢走；队长站进来，光屑从身上被抽向她。
## 光环被冲散：圈往外冲开，之后水线一点点重新合拢（合拢了多少 = 还剩多久）
func _aura(w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	var want: float = float(e.get("burden_r", 0.0)) if float(e.get("cocoon_t", 0.0)) <= 0.0 else 0.0
	var was: float = float(aura.get(id, 60.0))
	var r: float = move_toward(was, want, g.get_process_delta_time() * (520.0 if want > was else 2200.0))
	aura[id] = r
	var inn: bool = e.get("burden_in", false)
	var full: float = 1.0
	if want <= 0.0:
		var left: float = float(e.get("aura_off_until", 0.0)) - now
		if left <= 0.0 or int(e.phase) != 2:
			return
		full = 1.0 - left / maxf(0.1, float(e.get("aura_off_max", 5.0)))
		r = 300.0
	if r < 70.0:
		return
	var c: Vector2 = e.pos
	var n: int = 72
	var m: int = int(float(n) * full)
	var p := PackedVector2Array()
	for i in m + (0 if full >= 1.0 else 1):
		var an: float = TAU * float(i) / float(n) - PI * 0.5
		p.append(gp(c, r + 1.6 * sin(an * 9.0 + now * 1.6) + 1.2 * sin(an * 17.0 - now * 1.1), an))
	if p.size() > 2:
		var al: float = (0.9 if inn else 0.55) * (1.0 if full >= 1.0 else 0.6)
		w.tb_lines(p, Color(sea[6], 0.45 * al), 6.0, full >= 1.0)
		w.tb_lines(p, Color(sea[3], al), 2.0, full >= 1.0)   # 细水线一圈不断：站进来没有，看它
	if full < 1.0:
		return
	for q in 9:   # 水边：厚薄不一的一段段浅浪，慢慢挪
		var h: int = h2(id + q, 29)
		var a0: float = float(q) * TAU / 9.0 + now * 0.03 + 0.08 * sin(now * 0.7 + float(q) * 2.1)
		var s := PackedVector2Array()
		for i in 9:
			s.append(gp(c, r - 3.0 + 2.0 * sin(float(i) * 1.3 + float(h % 9) + now), a0 + (0.5 + float(h % 30) / 100.0) * float(i) / 8.0))
		if seen(s[4], 110.0):
			rag(w, s, 0.0, 1.0, 3.0 + 3.5 * float(h / 30 % 100) / 100.0, h, [[1.0, Color(sea[4], 0.85 if inn else 0.6)], [0.5, Color(sea[2], 0.8 if inn else 0.45)]])
	for q in 5:   # 贴着水线走的浪头：长短、快慢都不一样
		var h: int = h2(id + q, 17)
		var a0: float = now * (0.1 + float(h % 12) / 100.0) * (-1.0 if inn else 1.0) + float(q) * 1.26 + float(h / 12 % 50) / 100.0
		var s := PackedVector2Array()
		for i in 7:
			s.append(gp(c, r - 5.0, a0 + (0.22 + float(h % 40) / 160.0) * float(i) / 6.0))
		if seen(s[3], 60.0):
			rag(w, s, 0.0, 1.0, 6.0, h, [[1.0, Color(sea[3], 0.9)], [0.45, Color(sea[0] if inn else sea[1], 0.95)]])
	if inn:
		w.tb_flush()
		for i in 4:
			var h: int = h2(id, i + 40)
			var x: float = fmod(now * (0.7 + 0.08 * float(h % 4)) + float(h / 4 % 100) / 100.0, 1.0)
			mid_at("mote", 1 + h / 400 % 3, (g.ppos + Vector2(float(h / 1200 % 21) - 10.0, -18.0)).lerp(eye(e), x * x) + Vector2(0, -20.0 * sin(x * PI)), Color(glow, minf(1.0, minf(x, 1.0 - x) * 5.0) * 0.9))


## 可以冲刺穿过她的时候，脚下几截水纹发金：一阶段把她撞下来，二阶段把圈冲散（金 = 对你有利；队长冲刺好了、离得不远才亮）
func _hover(w, e: Dictionary, now: float) -> void:
	var can: bool = float(e.get("cocoon_t", 0.0)) <= 0.0 and float(e.get("break_t", 0.0)) <= 0.0 and g.dash_ready() and g.ppos.distance_squared_to(e.pos) < 78400.0
	if int(e.phase) == 2:
		can = can and float(e.get("aura_off_until", 0.0)) <= now
	else:
		can = can and float(e.get("drop_until", 0.0)) <= now and now >= float(e.get("drop_ok_at", 0.0))
	var k: float = move_toward(float(e.get("cr_hv", 0.0)), 1.0 if can else 0.0, g.get_process_delta_time() * 4.0)
	e["cr_hv"] = k
	if k <= 0.02:
		return
	for i in 3:
		var a0: float = now * 0.9 + float(i) * TAU / 3.0
		var s := PackedVector2Array()
		for z in 8:
			s.append(gp(ft(e), 62.0 + 2.0 * sin(float(z) * 1.7 + now * 3.0), a0 + (1.05 + 0.25 * float(i % 2)) * float(z) / 7.0))
		rag(w, s, 0.0, 1.0, 4.5 * k, i * 31 + 7, [[1.0, Color(sea[5], 0.8 * k)], [0.55, Color(GOLD, 0.95 * k)]])


## 侵蚀渗在地上：先铺开，再一点点干掉。一下比一下深
func _stains(w, now: float) -> void:
	stains = stains.filter(func(q): return now - float(q[2]) < 2.4)
	for q in stains:
		var u: float = now - float(q[2])
		if not seen(q[0], float(q[1]) + 20.0):
			continue
		var al: float = clampf((2.4 - u) / 1.0, 0.0, 1.0)
		var dp: float = minf(1.0, 0.45 + 0.14 * float(q[3]))
		fan_fill(w, q[0], disc(q[0], float(q[1]) * (0.8 + 0.2 * ease_out(u / 0.2)), int(q[4]), 6.0), Color(sea[6], 0.62 * dp * al))
		fan_fill(w, q[0], disc(q[0], float(q[1]) * 0.6, int(q[4]) + 3, 5.0), Color(sea[4], 0.5 * dp * al))
	w.tb_flush()


## ==== 预警 ====
func _warns(w, now: float) -> void:
	var last = null
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) == "" or not _mine(t.get("owner")):
			continue
		var ta: float = float(t.get("tell_after", 0.0))
		if float(t.t) < ta:
			continue
		var k: float = clampf((float(t.t) - ta) / maxf(0.01, float(t.dur) - ta), 0.0, 1.0)
		_warn(w, t.owner, t, k, int(t.cr_sd), now)
		if t.cr_own == "choke":   # 一圈泡之间牵着骨丝，慢慢绷紧；留着的出口没有
			if last != null and (last.pos as Vector2).distance_to(t.pos) < 160.0:
				_thread(w, last.pos, t.pos, k)
			last = t
	w.tb_flush()


func _thread(w, a: Vector2, b: Vector2, k: float) -> void:
	var c: Vector2 = (a + b) * 0.5 + Vector2(0, 14.0 * (1.0 - k))
	var p := PackedVector2Array([a])
	for i in 5:
		p.append(a.bezier_interpolate(c, c, b, float(i + 1) / 6.0))
	p.append(b)
	w.tb_lines(p, Color(sea[6], 0.4 * k), 4.0, false)
	w.tb_lines(p, Color(BONES[1], 0.75 * k), 2.6, false)


func _warn(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	match str(t.cr_own):
		"gaze":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), false, HARM, COLD)
			_arrows(w, p, a, float(t.len), 16.0, k)
			var x: float = 6.0 * k * k   # 光先透出来一丝，越来越粗
			var nv := d.orthogonal() * x
			w.tb_quad(p + d * 40.0 + nv * 0.6, p + d * float(t.len) + nv, p + d * float(t.len) - nv, p + d * 40.0 - nv * 0.6, Color(MILK[1], 0.75 * k))
			if not t.get("no_eye", false):
				_gather(w, eye(e), k, sd, 64.0)
		"stain":
			var no: float = float(t.get("seq_no", 1))
			fan_fill(w, p, disc(p, float(t.r) * ease_out(k * 1.2), sd, 4.0), Color(sea[6], minf(0.75, (0.26 + 0.1 * no) * k)))
			_ring_w(w, p, float(t.r), k, sd)
			for i in 3 + int(no):   # 从边上往脚下爬的侵蚀，一下比一下多
				var an: float = TAU * (float(i) + float(h2(sd, i) % 50) / 100.0) / (3.0 + no)
				_creep(w, gp(p, float(t.r) * 0.96, an), (p - gp(p, float(t.r), an)).angle(), float(t.r) * 0.7, k, sd + i * 7, 3.0)
			w.tb_flush()
			if k > 0.35:
				_churn(p + Vector2(0, 8), (k - 0.35) / 0.65, now, sd % 2 == 0)
		"ring":
			_ring_w(w, p, float(t.r), k, sd)
			_draw_in(w, p, float(t.r) * 1.25, k, sd)
			for ga in t.get("gaps", [t.gap_ang] if t.has("gap_ang") else []):
				_gate(w, p, float(t.r) + 6.0, float(ga), float(t.get("gap_half", 0.3)), k)
		"howl":
			_fan(w, t, k, sd)
			_gather(w, eye(e), k, sd, 60.0)
		"orb", "choke", "swell":
			var big: float = float(t.r)
			_ring_w(w, p, big, k, sd)
			if k < 0.6:
				w.tb_flush()
				if str(t.cr_own) == "swell":
					_churn(p + Vector2(0, 6), k * 1.6, now, sd % 2 == 0)
				else:
					_simmer(p, k / 0.6, sd)
			if k > 0.3:   # 从水里一点点鼓出来
				_orb(w, str(t.cr_own), p, (k - 0.3) / 0.7, now, sd, 0.0)
		"drift":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k * 0.6), true, HARM if float(t.get("dmg", 0.0)) > 0.0 else sea[4], COLD if float(t.get("dmg", 0.0)) > 0.0 else sea[2])
			_creep(w, p, a, float(t.len), k, sd, 6.0)
			_arrows(w, p, a, float(t.len), float(t.wid) * 0.6, k)
	w.tb_flush()


## 缺口：两边各一道金线，金 = 往这儿站
func _gate(w, c: Vector2, r: float, ga: float, gh: float, k: float) -> void:
	for s in [1.0, -1.0]:
		var a1: float = ga + s * gh
		w.tb_quad(gp(c, r, a1), gp(c, r, a1 - s * 0.05), gp(c, r + 36.0, a1 - s * 0.03), gp(c, r + 36.0, a1), Color(GOLD, 0.35 + 0.5 * k))
	_chevron(w, gp(c, r + 26.0 + 10.0 * fmod(k * 3.0, 1.0), ga), (gp(c, 1.0, ga) - c).angle(), 13.0, Color(GOLD, 0.3 + 0.5 * k))


## 水面咕嘟咕嘟冒小泡：一个个鼓出来、往上飘、破掉，越来越密
func _simmer(p: Vector2, k: float, sd: int) -> void:
	for i in 7:
		var h: int = h2(sd, i + 21)
		var f: float = (k - 0.1 * float(i)) / 0.4
		if f <= 0.0 or f >= 1.0:
			continue
		mid_at("fake", int(f * 2.9), p + Vector2(float(h % 41) - 20.0, 8.0 - float(h / 41 % 14) - 22.0 * f), Color(glow, minf(1.0, (1.0 - f) * 4.0)))


## 飘着的泡：贴地一片影子，泡悬在上头；up = 从水里冒出来几成
func _orb(w, kind: String, p: Vector2, up: float, now: float, sd: int, age: float) -> void:
	if not seen(p, 70.0):
		return
	up = ease_out(up)
	var cell: String = {"orb": "orb_m", "choke": "orb_s", "swell": "orb_l"}[kind]
	var c: Array = cells[cell]
	var r: float = float(c[2]) * 0.8 * up
	fan_fill(w, p + Vector2(0, 6), disc(p + Vector2(0, 6), r, 3), Color(0.02, 0.02, 0.06, 0.3 * up))
	w.tb_flush()
	var i: int = clampi(int(age / 0.7), 0, 2) if kind == "swell" else (int(now * 6.0) + sd) % 4
	var hh: float = float(c[3])
	var q: Vector2 = p + Vector2(0, (hh * 0.5) * PX - 14.0 * up + 2.0 * sin(now * 3.0 + float(sd)))
	spr(cell, i, q, Vector2(float(c[2]) * 0.5, hh), Color(1.06, 1.06, 1.06), false, false, roundf(hh * (1.0 - up)))


## 扇形的一口：边连着不断
func _fan(w, t: Dictionary, k: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var hf: float = t.half
	var n: int = maxi(6, int(hf * 2.0 * float(t.r) / 26.0))
	var o := PackedVector2Array()
	for i in n + 1:
		o.append(snap(p + Vector2.from_angle(a + hf * (2.0 * float(i) / float(n) - 1.0)) * float(t.r)))
	for i in n:
		w.tb_quad(p, o[i], o[i + 1], p, _fill(k))
	for i in 4:   # 沫从她那头漫过来
		_creep(w, p, a + hf * (float(i) - 1.5) * 0.46, float(t.r) * (0.94 - 0.08 * float(i % 2)), k, sd + i, 5.0)
	o.append(p)
	rim(w, o, k, HARM, COLD)


## 弹幕起手：瞄着人打的，一串箭头从她那儿往队长赶；往四面放的，水往她脚下收。潮涌环先在脚下涨起一圈，缺口两边立金线
func _tells(w, e: Dictionary, now: float) -> void:
	for em in e.get("pc_emit", []):
		var wind: float = float(em.get("wind", 0.55))
		var left: float = float(em.t0) - now
		if left <= 0.0 or left > wind:
			continue
		var k: float = 1.0 - left / wind
		var f: Vector2 = ft(e)
		match str(em.name):
			"群愿回响", "环流狙击", "镜影齐射":
				var to: Vector2 = g.ppos - e.pos
				_arrows(w, e.pos, to.angle(), clampf(to.length(), 80.0, 260.0), 13.0, k)
				_gather(w, eye(e), k, int(e.id), 60.0)
			"潮涌环":
				var aim: float = (g.ppos + Vector2(0, -14) - e.pos).angle()
				var r: float = lerpf(50.0, 150.0, ease_out(k))
				var keep: String = red
				_crest_arc(w, e.pos, r, aim + 0.42, aim + TAU - 0.42, 20.0, 0.4 + 0.6 * k, now)
				red = keep
				_gate(w, e.pos, r - 10.0, aim, 0.42, k)
				for q in [1, 2]:
					var ga: float = aim + 1.1 * float(q) * float(em.flip)
					_chevron(w, gp(e.pos, r + 24.0, ga), ga, 9.0, Color(GOLD, 0.5 * k / float(q)))
				_draw_in(w, f, 190.0, k, int(e.id))
			"侵蚀帘幕":
				var d := Vector2.from_angle(float(em.a0))
				var sd: Vector2 = d.orthogonal()
				var y: float = 450.0 * ease_out(k)   # 鳍裙往两边甩开，幕就从这条线上推出去
				var half: float = float(e.get("pc_gap", 70.0))
				for s in [-1.0, 1.0]:
					var a0: float = float(em.gap) + s * half
					var a1: float = s * y
					if (a1 - a0) * s > 20.0:
						_creep(w, e.pos + d * 30.0 + sd * a0, (sd * s).angle(), absf(a1 - a0), 1.0, 700 + int(s), 6.0)
					var g0: Vector2 = e.pos + d * 30.0 + sd * a0
					w.tb_quad(g0 - d * 8.0, g0 + d * 26.0, g0 + d * 26.0 + sd * 4.0, g0 - d * 8.0 + sd * 4.0, Color(GOLD, 0.35 + 0.5 * k))
			"千目注视":
				pass
			_:
				_draw_in(w, f, 150.0, k, int(e.id) + 3)
	w.tb_flush()


## ==== 结算 ====
func _strike(e: Dictionary, dir: Vector2, now: float, px: float) -> void:
	hit_t = now
	kick_id = int(e.id)
	if dir != Vector2.ZERO:
		kick = {"d": dir, "t0": now}
	shake(px)


func _burst(e: Dictionary, t: Dictionary, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var sd: int = int(t.cr_sd)
	match str(t.cr_own):
		"gaze":
			var src: Vector2 = p + Vector2(0, -24) if t.get("no_eye", false) else eye(e)
			rays.append({"w": t, "e": e, "t0": now, "until": now + float(t.get("hold", 0.0)), "sd": sd})
			hit.light(src, 240.0, LIGHT, 0.4)
			hit.light(p + d * float(t.len) * 0.5, 260.0, LIGHT, 0.5)
			clod_line(p + d * 90.0, p + d * float(t.len), 110.0, 150.0, [MILK[1], VIO[1], VIO[3]])
			for i in 5:
				foam(p + d * (120.0 + 150.0 * float(i) + float(h2(sd, i) % 60)) + d.orthogonal() * (float(h2(sd, i + 9) % 40) - 20.0), now + 0.1 * float(i % 3), 1.3)
			if t.get("no_eye", false):
				shake(1.6)
			else:
				_strike(e, d, now, 2.0)
		"stain":
			var no: int = int(t.get("seq_no", 1))
			stains.append([p, float(t.r), now, no, sd])
			spray(p + Vector2(0, 8), now)
			for i in mini(no, 4):
				spray(gp(p, float(t.r) * 0.62, float(i) * 1.7 + float(sd % 7)), now + 0.03 * float(i + 1))
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 10.0, "r1": float(t.r) * 1.25, "t0": now, "dur": 0.2, "sd": sd})
			hit.light(p, float(t.r) * 2.6, Color(0.8, 0.5, 1.0), 0.3)
			clod(p, 5 + no * 2, Vector2.ZERO, 180.0 + 20.0 * float(no), 220.0 + 25.0 * float(no), [sea[0], sea[1], sea[3]])
			shake(1.0 + 0.5 * float(mini(no, 4)))
		"ring":
			_ripple(p, 200.0, now, sd, 0.36)
			for i in 6:
				spray(gp(p, 60.0 + float(h2(sd, i) % 26), TAU * (float(i) + float(h2(sd, i + 9) % 50) / 100.0) / 6.0), now + 0.02 * float(i % 3))
			hit.light(p, 260.0, LIGHT, 0.35)
			_strike(e, Vector2.ZERO, now, 1.6)
		"howl":   # 喊不出来，只有沫一口喷出去
			var R: float = t.r
			waves.append({"p": p, "a": a, "half": float(t.half), "r0": 30.0, "r1": R, "t0": now, "dur": 0.3, "sd": sd})
			waves.append({"p": p, "a": a, "half": float(t.half) * 0.8, "r0": 14.0, "r1": R * 0.72, "t0": now + 0.09, "dur": 0.3, "sd": sd + 5})
			for q in 3:
				var r: float = R * [0.42, 0.7, 0.92][q]
				var n: int = 2 + q * 2
				for i in n:
					var h: int = h2(sd + q, i)
					var c: Vector2 = p + Vector2.from_angle(a + float(t.half) * 0.9 * (2.0 * (float(i) + float(h % 60) / 100.0 + 0.2) / float(n) - 1.0)) * (r - float(h / 60 % 18))
					spray(c + Vector2(0, 8), now + 0.05 * float(q))
					foam(c, now + 0.1 + 0.08 * float(q), 1.4)
			clod(p + d * 60.0, 18, d, 300.0, 240.0, [sea[0], sea[1], sea[3]])
			hit.light(p + d * R * 0.5, R * 1.3, Color(0.4, 0.9, 1.0), 0.35)
			_strike(e, d, now, 3.0)
		"orb", "choke", "swell":   # 脱开水面飘起来
			spray(p + Vector2(0, 8), now)
			_ripple(p, float(t.r) * 1.9, now, sd, 0.26)
			if str(t.cr_own) != "choke":
				hit.light(p, 130.0, LIGHT, 0.3)
		"drift":
			spray(ft(e), now)
			clod(ft(e), 8, -d, 220.0, 200.0, [sea[0], sea[1], sea[3]])


## ==== 骨笼 ====
func _cages(now: float) -> void:
	var keep: Array = []
	for q in cages:
		var out: float = q.out
		var lv := 0
		var back := Vector2.ZERO
		if q.has("w"):
			var t: Dictionary = q.w
			if out == INF and (now > float(t.get("hold_until", INF)) or not t.done and not g.warns.any(func(x): return is_same(x, t)) or t.done and not t.has("hold_until") and now > float(q.t0) + 6.0):
				q.out = now
			var rem: float = float(t.dur) - float(t.t)
			lv = 2 if t.done and out == INF else (1 if rem < 0.4 and not t.done else 0)
		else:
			var ey: Dictionary = q.ey
			var alive: bool = (q.e.get("pc_eyes", []) as Array).any(func(x): return is_same(x, ey))
			if out == INF and (not alive or now > float(ey.close) - 0.1):
				q.out = now
			var since: float = now - float(ey.get("fired", -9.0))
			lv = 2 if since < 0.1 else (1 if float(q.get("next", INF)) - now < 0.32 or since < 0.2 else 0)
			if since < 0.12:
				back = (q.p - g.ppos).normalized() * 6.0 * (1.0 - since / 0.12)
				if float(q.get("shot", -1.0)) != float(ey.fired):   # 吐一颗，笼子往后一坐，脚下荡一圈
					q["shot"] = float(ey.fired)
					_ripple(q.p, 46.0, now, _sd, 0.2)
					clod(q.p + Vector2(0, -20), 2, g.ppos - q.p, 130.0, 120.0, [MILK[0], VIO[1]])
		out = q.out
		var up: float = ease_out((now - float(q.t0) - 0.1) / SEEP)
		if out < INF:
			up = 1.0 - clampf((now - out) / 0.32, 0.0, 1.0)
			if not q.has("dn"):
				q["dn"] = true
				foam(q.p, now + 0.1, 1.0)
			if up <= 0.0:
				continue
		keep.append(q)
		if up <= 0.0 or not seen(q.p, 80.0):
			continue
		if up < 1.0:
			_churn(q.p + Vector2(0, 6), 0.55 * up, now, int(q.i) == 0)
		stand("cage", int(q.i) * 3 + lv, q.p + back + Vector2(0, roundf(sin(now * 2.2 + float(q.t0) * 5.0 + q.p.x)) * PX if up >= 1.0 else 0.0), FOOT.cage, lit(q.p) if lv == 0 else (Color(1.0, 0.97, 0.9) if lv == 1 else Color(1.12, 1.06, 0.94)), false, roundf(29.0 * (1.0 - up)))
	cages = keep


## 新的一圈骨笼：每只什么时候轮到它开火，提前亮
func _eye_cages(e: Dictionary, now: float) -> void:
	var eyes: Array = e.get("pc_eyes", [])
	if eyes.is_empty():
		return
	for i in eyes.size():
		var ey: Dictionary = eyes[i]
		if not ey.has("cr"):
			ey["cr"] = true
			cages.append({"p": ey.pos, "t0": now + 0.05 * float(h2(int(ey.pos.x), i) % 5), "out": INF, "i": h2(int(ey.pos.x), i) % 2, "ey": ey, "e": e})
	for em in e.get("pc_emit", []):
		if str(em.name) != "千目注视":
			continue
		for q in cages:
			if q.has("ey") and is_same(q.e, e):
				var i: int = eyes.find(q.ey)
				if i >= 0:
					var z: int = posmod(i - int(em.k), eyes.size())
					q["next"] = float(em.next) + float(em.iv) * float(z) if int(em.k) + z < int(em.n) else INF


## ==== 光 ====
## 从她那两团光（或者骨笼里）射出来，一直亮着；收的时候变细再断
func _rays(w, now: float) -> void:
	rays = rays.filter(func(q): return now < float(q.until) + 0.2)
	for q in rays:
		var t: Dictionary = q.w
		var u: float = now - float(q.t0)
		var over: float = now - float(q.until)
		var open: float = clampf(0.3 + u / 0.06, 0.3, 1.0) if over <= 0.0 else pow(1.0 - over / 0.2, 1.4)
		var p: Vector2 = t.pos
		var a: float = t.ang
		var d := Vector2.from_angle(a)
		var nv := d.orthogonal()
		var L: float = t.len
		var hw: float = float(t.wid) * open
		var src: Vector2 = p + Vector2(0, -24) if t.get("no_eye", false) else eye(q.e)
		var j: Vector2 = p + d * minf(110.0, L * 0.3)   # 从光团落到路上的那一截
		w.tb_quad(j + nv * hw * 1.2, p + d * (L + 8.0) + nv * hw * 1.2, p + d * (L + 8.0) - nv * hw * 1.2, j - nv * hw * 1.2, Color(VIO[5], 0.42 * open))
		w.tb_flush()
		bat_open()
		var hv: float = hw * 1.13
		var off: float = fmod(u * 820.0 + float(int(q.sd) % 320), 320.0)
		var col := Color(0.92, 0.86, 0.78, minf(1.0, 0.4 + open))   # 奶黄的光，骨刺的影子要看得见，不冲成一片白
		var x: float = 0.0
		var len0: float = j.distance_to(p + d * L)
		while x < len0 - 1.0:
			var u0: float = fposmod(x - off, 320.0) / 320.0
			var st: float = minf((1.0 - u0) * 320.0, len0 - x)
			if st < 1.0:
				x += 1.0
				continue
			st = minf(st, 64.0)
			var e0: float = len0 - x   # 尾巴收圆，不是齐刷刷切一刀
			if e0 < 100.0 and e0 > 40.0 and st > e0 - 40.0:
				st = e0 - 40.0
			elif e0 <= 40.0:
				st = minf(st, 14.0)
			_seg(j + d * x, j + d * (x + st), u0, u0 + st / 320.0, "ray", 0, hv * sqrt(clampf(e0 / 40.0, 0.0, 1.0)), col, hv * sqrt(clampf((e0 - st) / 40.0, 0.04, 1.0)))
			x += st
		var sp := PackedVector2Array()
		var us := PackedFloat32Array()
		var hs := PackedFloat32Array()
		for i in 5:
			var f: float = float(i) / 4.0
			sp.append(src.lerp(j, f) if f < 1.0 else j)
			us.append(0.1 + 0.3 * f)
			hs.append(0.34 + 0.66 * f)
		strip(sp, us, "ray", 0, hv, col, Vector2.ZERO, false, hs)
		bat_draw(bat_shut())
		if u < 0.07:
			w.tb_quad(j + nv * hw, p + d * L + nv * hw, p + d * L - nv * hw, j - nv * hw, Color(1.2, 1.12, 0.96, 0.8 * (1.0 - u / 0.07)))
			w.tb_flush()
		for i in 4:   # 光屑顺着光往外冲，粗细、快慢都不一样
			var h: int = h2(int(q.sd), i)
			var f: float = fmod(u * (1.5 + float(h % 70) / 60.0) + float(h / 70 % 100) / 100.0, 1.0)
			mid_at("mote", h / 7000 % 3, j + d * len0 * f + nv * (float(h / 700 % 41) - 20.0) * open, Color(glow, open))
		mid_at("mote", 0, src, Color(glow, open))
		if int(now * 14.0) != int((now - g.get_process_delta_time()) * 14.0) and over < 0.0:
			var h: int = h2(int(now * 14.0), int(q.sd))
			var c: Vector2 = p + d * L * float(h % 100) / 100.0 + nv * (float(h / 100 % 40) - 20.0)
			if seen(c, 30.0):
				foam(c, now, 0.9)


## 她身上的光：蓄着的时候往里收，力竭的时候漏出来
func _glow(w, e: Dictionary, now: float) -> void:
	var tire: float = float(e.get("pc_tire_at", 0.0)) - now
	var brk: float = float(e.get("break_t", 0.0))
	if tire > 0.0 or brk > 0.0:
		w.tb_flush()
		var c: Vector2 = eye(e) + Vector2(0, 22.0 if brk > 0.0 else 10.0)
		for i in 7:   # 笼子松开，光一粒粒漏出来往上飘
			var h: int = h2(int(e.id), i + 11)
			var f: float = fmod(now * (0.5 + float(h % 40) / 100.0) + float(h / 40 % 100) / 100.0, 1.0)
			mid_at("mote", 1 + h / 4000 % 3, c + Vector2((float(h / 400 % 61) - 30.0) * (0.5 + f), 16.0 - 74.0 * f), Color(glow, minf(1.0, minf(f, 1.0 - f) * 5.0)))


## ==== 泡里的影子 ====
## 幻影不是另一只她：是一个大泡，里头映着她从前的样子。挨一下晃一下，要出手时先抬镰刀
func _decoys(e: Dictionary, now: float) -> void:
	var live := {}
	for sl in e.get("decoys", []):
		var o = sl.get("o")
		if not o is Dictionary or o.dead:
			continue
		var id: int = int(o.id)
		live[id] = true
		if not girls.has(id):
			girls[id] = {"t0": now, "hits": 0, "hit_t": -9.0}
			foam(ft(e), now, 0.8)
		var s: Dictionary = girls[id]
		if int(o.get("hits", 0)) != int(s.hits):
			s.hits = int(o.hits)
			s.hit_t = now
			clod(o.pos + Vector2(0, -10), 3, Vector2.ZERO, 120.0, 120.0, [VIO[0], VIO[1]])
		var u: float = now - float(s.t0)
		var hu: float = now - float(s.hit_t)
		var p: Vector2 = o.pos + Vector2(0, 30.0 + 4.0 * sin(now * 1.9 + float(id)))
		if hu < 0.2:
			p.x += PX * [1.0, -1.0, 1.0, 0.0][int(hu * 20.0) % 4]
		s["p"] = p
		if not seen(p, 130.0):
			continue
		var gi := 0
		for em in e.get("pc_emit", []):
			if str(em.name) == "镜影齐射":
				var left: float = float(em.next) - now
				gi = 1 if left < 0.42 else 0
				gi = 2 if left < 0.24 else gi
				if int(em.k) > 0 and now - (float(em.next) - float(em.iv)) < 0.2:
					gi = 5
		var fl: bool = g.ppos.x < o.pos.x
		if u > 0.22:
			_girl(gi, p + Vector2(0, -14.0), fl != (gi == 5), clampf((u - 0.22) / 0.2, 0.0, 1.0) * 0.95, roundf(maxf(0.0, 14.0 * (1.0 - (u - 0.22) / 0.2))))
		var bi: int = mini(2, int(u / 0.1)) if u < 0.3 else (3 + int(now * (12.0 if hu < 0.3 else 2.0) + float(id)) % 2)
		stand("bubble", bi, p, FOOT.bubble, glow if hu < 0.08 else lit(p), id % 2 == 0)
	for id in girls.keys():
		if not live.has(id):
			girls.erase(id)


## 大泡破开：膜裂成几片，里头的影子散成沫
func _pops(now: float) -> void:
	pops = pops.filter(func(q): return now - float(q[1]) < 0.42)
	for q in pops:
		var u: float = now - float(q[1])
		if u < 0.0:
			continue
		if q[3]:
			_girl(6 + mini(2, int(u / 0.12)), q[0] + Vector2(0, -14.0 - 26.0 * u), q[2], clampf((0.42 - u) / 0.12, 0.0, 1.0))
		if u < 0.24:
			stand("bubble", 5 + int(u / 0.08), q[0], FOOT.bubble, glow if u < 0.08 else lit(q[0]), q[2])


func pop(p: Vector2, now: float, full: bool, fl: bool) -> void:
	pops.append([p, now, fl, full])
	clod(p + Vector2(0, -50), 9, Vector2.ZERO, 210.0, 190.0, [VIO[0], VIO[1], VIO[3]])
	hit.light(p, 180.0, Color(0.85, 0.65, 1.0), 0.3)
	for i in 3:
		foam(gp(p, 26.0, float(i) * 2.1 + p.x), now + 0.06 * float(i), 1.1)


## 幻影吐的空心泡
func _fakes(e: Dictionary) -> void:
	for f in e.get("pc_fakes", []):   # 空心、没有影子：看得出是假的
		if seen(f.pos, 30.0):
			mid_at("fake", (int(g.t * 7.0) + int(f.vel.x)) % 3, f.pos + Vector2(0, -16), Color(1, 1, 1, clampf(float(f.life) / 0.6, 0.0, 1.0)))


## ==== 回首：影子从泡里扑出来 ====
func _lanes(w, now: float) -> void:
	for q in runs:
		var ln: Dictionary = q.ln
		if q.has("stop") or now < float(ln.t0):
			continue
		var k: float = clampf((now - float(ln.t0)) / maxf(0.01, float(ln.t_go) - float(ln.t0)), 0.0, 1.0)
		var a: float = (ln.d as Vector2).angle()
		_lane(w, ln.a, a, 780.0, 34.0, k, int(q.sd), _fill(k), true, HARM, COLD)
		if k < 1.0:
			_creep(w, ln.a, a, 780.0, k, int(q.sd), 6.0)
			_arrows(w, ln.a, a, 780.0, 21.0, k)
	w.tb_flush()


func _new_runs(e: Dictionary) -> void:
	for ln in e.get("pc_rush", []):
		if not ln.has("cr"):
			ln["cr"] = true
			_sd += 1
			runs.append({"ln": ln, "e": e, "sd": _sd * 41, "last": ln.a, "n": 0})


func _run_water(w, now: float) -> void:
	for q in runs:
		var ln: Dictionary = q.ln
		q.erase("tip")
		if q.has("stop") or now < float(ln.t_go):
			continue
		var d: Vector2 = ln.d
		var f: Vector2 = ln.pos + Vector2(0, 10)
		var k: float = clampf((now - float(ln.t_go)) / 0.07, 0.3, 1.0)
		_streaks(w, f + Vector2(0, -24) - d * 18.0, d.angle(), 210.0 * k, 28.0, now, int(q.sd), 8)
		var tip: Vector2 = f + d * 78.0
		_prow(w, tip, d.angle(), 0.86 * k, now)
		q["tip"] = tip
		while f.distance_to(q.last) > 50.0:
			q.last = (q.last as Vector2).move_toward(f, 50.0)
			q.n = int(q.n) + 1
			var h: int = h2(int(q.sd), int(q.n))
			spray((q.last as Vector2) + d.orthogonal() * (1.0 if int(q.n) % 2 else -1.0) * (28.0 + float(h % 14)), now + 0.02 * float(h % 3))
			foam((q.last as Vector2) + Vector2(0, 4), now, 1.3)


func _runs(now: float) -> void:
	var keep: Array = []
	for q in runs:
		var ln: Dictionary = q.ln
		var d: Vector2 = ln.d
		var fl: bool = d.x < 0.0
		var f: Vector2 = ln.pos + Vector2(0, 10)
		if q.has("stop"):   # 收住脚，回头看一眼，散成沫
			var u: float = now - float(q.stop)
			if u >= 0.78:
				continue
			keep.append(q)
			var at: Vector2 = f + d * 26.0 * ease_out(u / 0.18)
			if u < 0.34:
				_girl(5, at, fl)
			else:
				_girl(6 + mini(2, int((u - 0.34) / 0.14)), at + Vector2(0, -20.0 * (u - 0.34)), fl, clampf((0.78 - u) / 0.12, 0.0, 1.0))
			continue
		keep.append(q)
		if now < float(ln.t0):
			continue
		if not (q.e.get("pc_rush", []) as Array).any(func(x): return is_same(x, ln)):   # 冲到头，或者她被打断
			q["stop"] = now
			spray(f, now)
			waves.append({"p": f, "a": d.angle(), "half": 0.9, "r0": 10.0, "r1": 90.0, "t0": now, "dur": 0.22, "sd": int(q.sd)})
			clod(f, 8, d, 240.0, 200.0, [VIO[0], VIO[1], VIO[3]])
			continue
		var left: float = float(ln.t_go) - now
		var u: float = now - float(ln.t0)
		if left > 0.0:
			if u < 0.4:
				_churn(f + Vector2(0, 4), u / 0.5, now, fl)
			if u > 0.3:
				_girl(0 if left > 0.4 else (1 if left > 0.26 else 2), f + Vector2(0, -8) - d * 10.0 * clampf(1.0 - left / 0.26, 0.0, 1.0) + Vector2(PX * float(int(now * 30.0) % 2) if left < 0.2 else 0.0, 0.0), fl, clampf((u - 0.3) / 0.2, 0.0, 1.0))
			if left > 0.24:
				if u > 0.12:
					stand("bubble", mini(2, int((u - 0.12) / 0.1)) if u < 0.42 else 3 + int(now * 5.0) % 2, f + Vector2(0, 8), FOOT.bubble, lit(f), fl)
			elif not q.has("pop"):
				q["pop"] = true
				pop(f + Vector2(0, 8), now, false, fl)
			continue
		if not q.has("go"):
			q["go"] = true
			spray(f, now)
			spray(f - d * 30.0, now + 0.03)
			clod(f, 10, -d, 260.0, 220.0, [VIO[0], VIO[1], VIO[3]])
			hit.light(f, 200.0, Color(0.85, 0.65, 1.0), 0.3)
			shake(1.6)
		var run: float = now - float(ln.t_go)
		_girl(3 if absf(run * 900.0 - 390.0) < 130.0 else 4, f, fl)   # 跑到队长那儿正好挥出去
	runs = keep


## ==== 还在飞的 ====
## 弹和弹之间：骨架刚张开时搭着的细骨丝、鳍裙拖在泡墙后面的幕。都不伤人，中间少了一颗就在那儿断开
func _links(w, e: Dictionary, now: float) -> void:
	var L: Array = e.get("pc_links", [])
	if L.is_empty():
		return
	var keep: Array = []
	bat_open()
	for q in L:
		var u: float = now - float(q.t0)
		var bone: bool = str(q.kind) == "bone"
		if u > (1.4 if bone else 2.8):
			continue
		keep.append(q)
		var al: float = clampf(minf((u - 0.1) / 0.14, (1.4 - u) / 0.4), 0.0, 1.0) if bone else clampf(minf(u / 0.3, (2.8 - u) / 0.8), 0.0, 1.0)
		var bs: Array = q.b
		var n: int = bs.size()
		if bone and al > 0.0:   # 前一圈和这一圈的节点之间也搭上：一层套一层的骨架
			for i in range(0, mini(n, (q.s as Array).size()), 3):
				var a = bs[i]
				var b = q.s[i]
				if a == null or not b is Dictionary or b.is_empty() or a.life <= 0.0 or b.life <= 0.0 or (a.pos as Vector2).distance_squared_to(b.pos) > 14400.0 or not seen(a.pos, 60.0):
					continue
				_seg(a.pos + Vector2(0, -16), b.pos + Vector2(0, -16), 0.0, minf(1.0, (a.pos as Vector2).distance_to(b.pos) / 160.0), "thread", i / 3 % 2, 7.0, Color(1.1, 1.1, 1.1, al))
		for i in n if bone else n - 1:
			var a = bs[i]
			var b = bs[(i + 1) % n]
			if a == null or b == null or a.life <= 0.0 or b.life <= 0.0:
				continue
			var p0: Vector2 = a.pos + Vector2(0, -16)
			var p1: Vector2 = b.pos + Vector2(0, -16)
			if not (seen(p0, 60.0) or seen(p1, 60.0)) or p0.distance_squared_to(p1) > 32400.0:
				continue
			if bone:
				_seg(p0, p1, 0.0, minf(1.0, p0.distance_to(p1) / 160.0), "thread", int(now * 9.0 + float(i)) % 2, 7.0, Color(1.1, 1.1, 1.1, al))
			else:   # 前沿贴着泡，薄膜拖在后头
				var bk: Vector2 = Vector2.from_angle(float(q.a)) * -32.0 * al
				var x: float = fposmod(float(q.s[i]) + 480.0, 320.0) / 320.0
				var x1: float = x + p0.distance_to(p1) / 320.0
				if (p1 - p0).orthogonal().dot(bk) < 0.0:   # 贴图上沿（亮边）朝前
					_seg(p1 + bk, p0 + bk, x, x1 if x1 <= 1.0 else 1.0, "veil", int(now * 5.0) % 2, 37.0 * al, Color(1, 1, 1, al * 0.85))
				else:
					_seg(p0 + bk, p1 + bk, x, x1 if x1 <= 1.0 else 1.0, "veil", int(now * 5.0) % 2, 37.0 * al, Color(1, 1, 1, al * 0.85))
	e["pc_links"] = keep
	w.tb_flush()
	bat_draw(bat_shut())


## 浪头沿一段弧铺过去，白沫朝外
func _crest_arc(w, c: Vector2, r: float, a0: float, a1: float, hw: float, al: float, now: float) -> void:
	w.tb_flush()
	var L: float = absf(a1 - a0) * r
	var n: int = maxi(3, int(L / 40.0))
	for s in range(0, n, 8):
		var q := PackedVector2Array()
		var us := PackedFloat32Array()
		var hs := PackedFloat32Array()
		var show := false
		for z in mini(8, n - s) + 1:
			var f: float = float(s + z)
			var p: Vector2 = gp(c, r, lerpf(a1, a0, f / float(n)))
			q.append(p)
			us.append(float(z) / 8.0)
			hs.append(clampf(minf(f, float(n) - f) / 1.6 + 0.5, 0.0, 1.0))
			show = show or seen(p, 50.0)
		if show:
			strip(q, us, "crest" + red, (int(now * 9.0) + s / 8) % 4, hw, Color(0.0, 0.03, 0.06, 0.34 * al), Vector2(0, 9), false, hs)
			strip(q, us, "crest" + red, (int(now * 9.0) + s / 8) % 4, hw, Color(1, 1, 1, al), Vector2.ZERO, true, hs)


## 潮涌环：一整圈往外推的浪头，缺口两边各一道金线
func _rings(w, now: float) -> void:
	for s in g.shocks:
		if str(s.get("src_type", "")) != "paranoia":
			continue
		var r: float = s.r
		var al: float = clampf((float(s.maxr) - r) / 60.0, 0.0, 1.0)
		var gh: float = float(s.get("gap_half", 0.0))
		if gh > 0.0:
			var ga: float = float(s.gaps[0])
			_crest_arc(w, s.pos, r - 4.0, ga + gh, ga + TAU - gh, 24.0, al, now)
			for z in [1.0, -1.0]:
				var a1: float = ga + z * gh
				w.tb_quad(gp(s.pos, r - 18.0, a1), gp(s.pos, r + 22.0, a1), gp(s.pos, r + 22.0, a1) + Vector2(4, 0), gp(s.pos, r - 18.0, a1) + Vector2(4, 0), Color(GOLD, 0.9 * al))
		else:
			_crest_arc(w, s.pos, r - 4.0, 0.0, TAU, 24.0, al, now)
		if int(r / 80.0) > int(s.get("cr_n", 0)):   # 推过去的地方留一点沫
			s["cr_n"] = int(r / 80.0)
			for i in 5:
				foam(gp(s.pos, r - 14.0, float(h2(int(s.cr_n), i) % 628) / 100.0), now, 0.9)


## 飘着追人的泡：拖着一小串沫
func _hazards(w, now: float) -> void:
	var last = null
	for h in g.bai.finals.hazards:
		if not _mine(h.owner) or str(h.get("cr_own", "")) == "" or g.bai.finals.cancelled(h):
			continue
		var k: String = str(h.cr_own)
		if k == "choke":
			if last != null and float(h.age) < 0.9 and (last.pos as Vector2).distance_to(h.pos) < 150.0:
				_thread(w, last.pos + Vector2(0, -14), h.pos + Vector2(0, -14), 1.0 - float(h.age) / 0.9)
			last = h
		_orb(w, k, h.pos, 1.0, now, int(h.cr_sd), float(h.age))
		if int(float(h.age) * 5.0) > int(h.get("cr_n", 0)):
			h["cr_n"] = int(float(h.age) * 5.0)
			if seen(h.pos, 30.0):
				foam(h.pos + Vector2(float(h2(int(h.cr_sd), int(h.cr_n)) % 17) - 8.0, 6.0), now, 0.7)


## ==== 看着的那些事 ====
func _events(now: float) -> void:
	for f in g.fx:
		if f.kind != "bubble_pop" or f.has("cr") or not f.has("cr_own"):
			continue
		f["cr"] = true
		if str(f.cr_own) == "girl":
			pop((f.pos as Vector2) + Vector2(0, 30), now, true, g.ppos.x < f.pos.x)
		else:
			var r: float = float(f.r)
			spray(f.pos + Vector2(0, 6), now)
			_ripple(f.pos, r * 2.2, now, int(f.pos.x) + _sd, 0.24)
			clod(f.pos + Vector2(0, -14), 4 + int(r / 6.0), Vector2.ZERO, 130.0 + r * 3.0, 150.0 + r * 2.0, [MILK[1], sea[0], sea[2]])
			hit.light(f.pos, r * 5.0, LIGHT, 0.25)
			foam(f.pos, now + 0.08, 1.0)
			if r > 30.0:   # 撑破的大泡：四面溅开，地上留一摊
				for i in 5:
					spray(gp(f.pos, 40.0 + float(h2(_sd, i) % 16), float(i) * 1.26 + 0.4), now + 0.03 * float(i % 3))
				stains.append([f.pos, 46.0, now, 3, _sd])
				shake(2.0)


func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	_eye_cages(e, now)
	_new_runs(e)
	if e.has("pc_fall") and not e.has("cr_fall") and now > float(e.pc_fall) + 0.42:   # 摔进水里
		e["cr_fall"] = true
		_splash(e, now, 1.0)
	var dr: float = float(e.get("drop_until", 0.0))
	if dr > now and float(e.get("cr_drop", 0.0)) != dr and now > dr - BossPose.Bal.v("boss/paranoia_drop_t", 5.0) + 0.34:   # 被撞下来
		e["cr_drop"] = dr
		_splash(e, now, 0.8)
	var ao: float = float(e.get("aura_off_until", 0.0))
	if ao > now and float(e.get("cr_ao", 0.0)) != ao:   # 圈被撞散
		e["cr_ao"] = ao
		_ripple(e.pos, 330.0, now, id + 3, 0.42)
		for i in 9:
			var h: int = h2(id + int(ao), i)
			spray(gp(e.pos, 230.0 + float(h % 60), TAU * (float(i) + float(h / 60 % 60) / 100.0) / 9.0), now + 0.02 * float(i % 4))
		clod(ft(e), 14, Vector2.ZERO, 280.0, 240.0, [sea[0], sea[1], sea[3]])
		_strike(e, (e.pos - g.ppos).normalized(), now, 3.0)
	var a: int = int(e.get("pc_act", -1))
	if a != int(e.get("cr_act", -1)):
		if int(e.get("cr_act", -1)) >= 0 and a >= 0:   # 过幕：骨笼一紧，碎骨和沫往外崩，水荡开一圈
			_throw(eye(e), 10, Vector2.ZERO, 250.0, 300.0, "chip")
			clod(eye(e), 12, Vector2.ZERO, 260.0, 260.0, [BONES[0], BONES[1], sea[2]])
			_ripple(ft(e), 190.0, now, id + a, 0.4)
			hit.light(eye(e), 320.0, LIGHT, 0.5)
			for i in 5:
				spray(gp(ft(e), 80.0 + float(h2(id + a, i) % 30), float(i) * 1.26), now + 0.03 * float(i % 3))
			_strike(e, Vector2.ZERO, now, 3.0)
		e["cr_act"] = a
	for em in e.get("pc_emit", []):   # 每放一轮：身子一顿，脚下荡一圈（她喊不出来）
		if int(em.k) != int(em.get("cr_k", 0)):
			em["cr_k"] = int(em.k)
			if str(em.name) not in ["千目注视"]:
				_ripple(ft(e), 104.0, now, id + int(em.k), 0.3)
				hit_t = now
				kick_id = id
	if float(e.get("break_t", 0.0)) > 0.0 and not e.get("cr_brk", false):
		foam(ft(e) + Vector2(-26, 2), now, 1.4)
		foam(ft(e) + Vector2(24, 4), now + 0.1, 1.4)
		_throw(eye(e), 4, Vector2.ZERO, 120.0, 160.0, "chip")
	e["cr_brk"] = float(e.get("break_t", 0.0)) > 0.0
	body_feel(e, now, _left(e, now), now - hit_t if kick_id == id else INF)


func _splash(e: Dictionary, now: float, k: float) -> void:
	var f: Vector2 = ft(e)
	var id: int = int(e.id) + int(now * 10.0)
	for i in 7:
		var h: int = h2(id, i)
		spray(gp(f, (50.0 + float(h % 44)) * k, TAU * (float(i) + float(h / 44 % 60) / 100.0) / 7.0), now + 0.02 * float(i % 3))
	_ripple(f, 190.0 * k, now, id, 0.34)
	hit.splat(f, 110.0 * k, now, id, [sea[5], sea[3], sea[1]], 1.4, 26)
	hit.light(f, 300.0, LIGHT, 0.4)
	clod(f, 18, Vector2.ZERO, 300.0, 280.0, [sea[0], sea[1], sea[3]])
	_throw(f + Vector2(0, -40), 6, Vector2.ZERO, 210.0, 260.0, "chip")
	for i in 5:
		foam(gp(f, 70.0 * k, float(i) * 1.3), now + 0.1 * float(i % 3), 1.6)
	_strike(e, Vector2.ZERO, now, 4.0 * k)


## 离出手还有几秒（压低、发抖）
func _left(e: Dictionary, _now: float) -> float:
	var left := INF
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and t.get("lock", true) and str(t.get("cr_own", "")) not in ["", "drift"]:
			left = minf(left, float(t.dur) - float(t.t))
	for em in e.get("pc_emit", []):
		if float(em.iv) > 0.4 or int(em.k) == 0:
			left = minf(left, float(em.next) - g.t)
	return left


## ==== 合笼 ====
## 骨肋一根根从水里伸出来往中间合。茧：八根合死，光缩在里头，打一截掉一根；泡膜硬化：只合两边四根，撑过去就松开
func _ribs(e: Dictionary, now: float, fwd: bool) -> void:
	var id: int = int(e.id)
	var co: bool = float(e.get("cocoon_t", 0.0)) > 0.0
	var want: bool = co or e.get("gate_hold", false) and float(e.get("break_t", 0.0)) <= 0.0
	if not shell.has(id):
		if not want:
			return
		shell[id] = {"t0": now, "n": 8, "co": co}
	var s: Dictionary = shell[id]
	if not want and not s.has("out"):
		s["out"] = now
		if s.co:   # 破开：骨肋整圈崩出去
			var f: Vector2 = ft(e)
			_throw(f + Vector2(0, -80), 22, Vector2.ZERO, 340.0, 380.0, "chip")
			clod(f + Vector2(0, -60), 22, Vector2.ZERO, 330.0, 320.0, [BONES[0], BONES[1], MILK[1]])
			_splash(e, now, 1.0)
			hit.light(f, 460.0, LIGHT, 0.7)
	elif want and s.has("out") or want and co != s.co:
		shell[id] = {"t0": now, "n": 8, "co": co}
		s = shell[id]
	var left := 8
	if co:
		left = clampi(ceili(8.0 * float(e.get("shell_hp", 0.0)) / maxf(1.0, float(e.get("shell_max", 1.0)))), 1, 8)
	if left < int(s.n) and not fwd:
		for i in range(left, int(s.n)):
			var b: Vector2 = _rib_at(e, i, s.co)
			_throw(b + Vector2(0, -90), 5, b - ft(e), 220.0, 260.0, "chip")
			clod(b + Vector2(0, -70), 8, b - ft(e), 220.0, 240.0, [BONES[0], BONES[1], BONES[2]])
			spray(b, now)
		shake(2.0)
	s.n = mini(int(s.n), left)
	var q: float = now - float(s.get("out", now))
	if s.has("out") and q > (0.12 if s.co else 0.4):
		if fwd:
			shell.erase(id)
		return
	var flash: bool = co and float(e.get("flash", 0.0)) > 0.0
	for i in 8:
		if i >= int(s.n) or not s.co and i > 3:
			continue
		var before: bool = i in [2, 3, 6] if s.co else i > 1
		if before != fwd:
			continue
		var up: float = ease_out((now - float(s.t0) - 0.11 * float(i)) / 0.3)
		if s.has("out"):
			up = (1.0 if s.co else 0.5) * (1.0 - q / 0.4)   # 到点时已经缩到一半，从那里接着往水里沉
		elif not s.co and up >= 1.0:   # 还能撑几秒，看骨肋还剩多高
			up = lerpf(0.5, 1.0, clampf(_hold_left(e), 0.0, 1.0))
		if up <= 0.0:
			continue
		var b: Vector2 = _rib_at(e, i, s.co)
		var z: int = [0, 0, 1, 1, 1, 1, 2, 2][i]
		var j: float = PX * float(int(now * 26.0) % 2) if flash or up < 1.0 else 0.0
		spr("rib", z, b + Vector2(j, 0), Vector2(RIB_X[z], 73), glow if flash else lit(b), i % 2 == 1, false, roundf(73.0 * (1.0 - up)))


func _hold_left(e: Dictionary) -> float:
	var last: bool = (e.get("gates", []) as Array).is_empty()
	var mx: float = BossPose.Bal.v("boss/last_hold_max" if last else "boss/gate_hold_max", 3.0)
	var left: float = g.combat.last_hold_left(e) if last else g.combat.gate_hold_left(e)
	return left / maxf(0.1, mx if mx > 0.0 else float(e.get("act_min", 1.0)))


static func _rib_at(e: Dictionary, i: int, co: bool) -> Vector2:
	var x: float = [-74.0, 74.0, -46.0, 46.0, -40.0, 40.0, 4.0, -2.0][i]
	var y: float = [4.0, 4.0, 26.0, 26.0, -18.0, -18.0, 32.0, -24.0][i]
	return ft(e) + Vector2(x, y) * (1.0 if co else 1.06)


## 倒下：光从笼子里散出去，影子最后露一面，散成沫；身子躺一会儿，沉进水里
func _gone(e: Dictionary, now: float) -> void:
	if not pool.is_empty() and not pool.has("off"):
		pool["off"] = now + 1.6
	shell.erase(int(e.id))
	for q in cages:
		if float(q.out) == INF:
			q.out = now
	if not e.get("dead", false):
		return
	var f: Vector2 = ft(e)
	_throw(eye(e), 14, Vector2.ZERO, 260.0, 320.0, "chip")
	clod(eye(e), 16, Vector2.ZERO, 280.0, 300.0, [MILK[0], MILK[1], BONES[1]])
	_ripple(f, 230.0, now, int(e.id), 0.5)
	hit.light(eye(e), 420.0, LIGHT, 0.8)
	for i in 6:
		spray(gp(f, 84.0 + float(h2(int(e.id), i) % 24), TAU * (float(i) + 0.3) / 6.0), now + 0.05 * float(i % 3))
	pops.append([f + Vector2(0, -70), now + 0.5, false, true])
	for q in g.fx:
		if str(q.get("name", "")).begins_with("e_paranoia") and str(q.get("name", "")).ends_with("_death") and not q.has("sink"):
			var lie: float = float(q.max) + 0.5
			q["sink"] = [lie, 1.8, 6.0, 62.0]
			q.max = lie + 1.8
			q.life = float(q.life) + 2.3
			q.erase("shatter")
			for i in 7:
				var h: int = h2(int(e.id), i + 40)
				spray(f + Vector2((float(i) - 3.0) * 28.0 + float(h % 15) - 7.0, -6.0 + float(h / 15 % 8)), now + lie + 0.1 + 0.2 * float((i * 4) % 7))
				foam(f + Vector2((float(i) - 3.0) * 24.0, 8.0 + float(h / 13 % 12)), now + lie + 0.3 + 0.2 * float((i * 5) % 7), 1.3)
	shake(4.0)

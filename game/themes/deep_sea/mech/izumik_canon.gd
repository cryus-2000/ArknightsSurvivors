extends "res://scripts/render/canon/canon_sea.gd"
## 伊祖米克的画面（照原作改，docs/448 §20）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里它是「生态泉源」：一整套生物场所，伞盖珠光、顶上一朵白花结、枝根银白像珊瑚、触须从蓝到粉；子代把学来的东西带回母体；它学到最后，连头顶的群星也学进了身子里（PRTS）。
## 所以全场只有四样料：触须和枝根、珠光的伞、群青的海水、星（一幕没有，二幕起一粒粒亮起来）。
## 每一样东西都有来路：触须从地里钻出来再缩回去；水从泉眼涌上来；子代从水里上岸，被它收回去就化成一串光流进伞里；弹从触须、伞缘、枝根、茧里出来。
## 认预警靠 act / skin / motion（_kind），认完打上 cr_own；旧画法（izumik_attack_draw、boss_beam、telegraph 的结算特效）看 BossPose.izuc 让开。
## 小件烘在 fx/izumik/canon.png（tools/izumik_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const BossPose = preload("res://scripts/render/boss_pose.gd")
const PATH := "res://themes/deep_sea/fx/izumik/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 32, 4],
	"swell": [0, 32, 60, 30, 4],
	"foam": [240, 32, 34, 18, 5],
	"mote": [410, 32, 9, 9, 4],
	"bead": [446, 32, 7, 7, 3],
	"chip": [410, 41, 10, 10, 6],
	"thread": [470, 32, 80, 5, 2],
	"spray": [0, 62, 58, 54, 4],
	"pit": [232, 62, 72, 44, 3],
	"flower": [448, 62, 48, 32, 4],
	"root": [0, 116, 46, 80, 4],
	"gush": [184, 116, 56, 96, 4],
	"cocoon": [408, 116, 36, 46, 4],
	"coral": [552, 116, 29, 34, 3],
	"margin": [0, 212, 160, 30, 2],
	"river": [320, 212, 160, 30, 2],
	"arm": [0, 242, 160, 18, 2],
}
const FOOT := {"root": Vector2(23, 75), "coral": Vector2(14, 29), "cocoon": Vector2(18, 43), "gush": Vector2(28, 90)}

const ULT := [Color8(242, 248, 255), Color8(192, 216, 255), Color8(120, 162, 250), Color8(64, 104, 222), Color8(38, 64, 162), Color8(24, 42, 112), Color8(14, 24, 66)]
const SIL := [Color8(250, 252, 255), Color8(212, 221, 238), Color8(162, 176, 206)]
const PEARL := [Color8(255, 255, 255), Color8(206, 250, 242), Color8(226, 160, 228)]
const STONE := [Color8(120, 134, 160), Color8(78, 90, 118), Color8(48, 56, 82)]
const DARK := [Color8(10, 16, 46), Color8(24, 42, 112), Color8(120, 162, 250)]
const LIGHT := Color(0.62, 0.78, 1.0)
const RIVER_T := 3.4      # 数据招式的星河弹放几秒

var roots: Array = []      # 从地里钻出来的触须 {p, t0, i, f, hold}：只有「囚徒困境」用（docs/453 §3.3：每只最多一招尖刺）
var rolls: Array = []      # 分享：贴着地卷出去的软触须 {q: 折线, L, t0, k: 粗细}
var corals: Array = []     # 长出来的枝根 {p, t0, out, i, f, own 归她身边那圈管}
var pits: Array = []       # 塌下去的洞 [点, 几时, 翻不翻]
var gushes: Array = []     # 泉眼涌起来的水 [点, 几时]
var blooms: Array = []     # 地上的花结 {p, t0, out, k 开到第几格, open 自己张开要几秒（没有就由别处推着开）}
var flows: Array = []      # 往伞里流（或者从伞里流出去）的光 {a, b, e, t0, dur, n, back}
var rims: Array = []       # 往外推 / 往里收的一整圈 {p, r0, r1, t0, dur, hw, cell}
var known := {}            # 在场的 → e
var kids := {}             # 茧里的子代 → {o, t0, p}
var hit_t := -9.0
var kick_id := -1
var pool := {}             # 脚下的水 {p, r, off}
var _stream := {}          # 数据招式的星河弹 {until, b: 一圈}
var grow_t := 0.0          # 枝根下一次几时冒


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"chip": true}
	hot = [ULT[0], ULT[2], ULT[4]]
	boomy = false
	sea = ULT
	CREEP = Color(ULT[5], 0.8)


static func on() -> bool:
	return BossPose.Bal.v("boss/izumik_canon", 1.0) > 0.0


func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.2, 1.2, 1.25), ULT[0], ULT[1], ULT[3], ULT[5]]


func busy() -> bool:
	return not (roots.is_empty() and rolls.is_empty() and corals.is_empty() and pits.is_empty() and gushes.is_empty() and blooms.is_empty() and flows.is_empty() and rims.is_empty() and known.is_empty() and foams.is_empty()
		and sprays.is_empty() and swells.is_empty() and waves.is_empty() and chunks.is_empty() and stars.is_empty() and pool.is_empty() and not hit.busy())


static func ft(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, 40.0)


## 伞盖正中
static func bell(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, -66.0)


static func act_of(e: Dictionary) -> int:
	return clampi(int(e.get("gates_passed", 0)), 0, 2) if int(e.phase) == 2 else -1


static func _mine(o) -> bool:
	return o is Dictionary and str(o.get("type", "")) == "izumik"


## 这条预警是哪一招（空 = 不归这里画）
static func _kind(t: Dictionary) -> String:
	match str(t.get("act", "")):
		"izu_wave": return "stars" if t.get("share_all", false) else "shock"
		"sweep": return "share"
		"pattern_ring": return "river"
	match str(t.get("skin", "")):
		"current": return "spring"
		"abyss": return "bell"
		"tide": return "tide"
		"tentacle": return "land" if str(t.get("name", "")) == "沉潮闪现" else "jail"
	return "hollow" if str(t.get("shape", "")) == "circle" and float(t.get("dmg", 0.0)) > 0.0 else ""


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的她
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()
	vr = w.view_rect(0.0)
	own = ft(es[0]) if not es.is_empty() else Vector2.INF
	for e in es:
		if not known.has(int(e.id)):
			known[int(e.id)] = e
			e["cr_act"] = act_of(e)
		_watch(e, now)
	for id in known.keys():
		var e: Dictionary = known[id]
		if e.get("dead", false) or not es.any(func(x): return is_same(x, e)):
			_gone(e, now)
			known.erase(id)
	for t in g.warns:
		if not _mine(t.get("owner")):
			continue
		if not t.has("cr_own"):
			t["cr_own"] = _kind(t)
			_sd += 1
			t["cr_sd"] = _sd * 37
		if t.done and t.cr_own != "" and not t.has("cr_b"):
			t["cr_b"] = true
			if not (str(t.act) == "final_attack" and g.bai.finals.cancelled(t)):
				_burst(t.owner, t, now)
	_pool(w, es, now)
	_pits(now)
	_foams(now)
	_warns(w, now)
	for e in es:
		_tells(w, e, now)
	_blooms(now)


func mid(w, es: Array, now: float) -> void:
	w.tb_flush()
	stars_draw(w, now, DARK)
	_waves(w, now)
	_rims(w, now)
	_tide(w, now)
	for e in es:
		_links(w, e, now)
	w.tb_flush()
	_rolls(now)
	_swells(now)
	_corals(now)
	_roots(now)
	_gushes(now)
	_sprays(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for e in es:
		_cocoons(w, e, now)
	_flows(now)
	for e in es:
		_glow(w, e, now)
	w.tb_flush()


## ==== 小件 ====
func root(p: Vector2, now: float, hold := 0.45, i := -1) -> void:
	_sd += 1
	var h: int = h2(_sd, 3)
	roots.append({"p": p, "t0": now, "i": h % 4 if i < 0 else i, "f": h / 4 % 2 == 0, "hold": hold + float(h / 8 % 20) / 100.0})


## 触须：猛地钻到顶（顶过头再落回来一点），撑一会儿，缩回地里
func _roots(now: float) -> void:
	roots = roots.filter(func(q): return now - float(q.t0) < 0.36 + float(q.hold))
	for q in roots:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 170.0):
			continue
		if not q.has("up"):
			q["up"] = true
			spray(q.p, now)
			clod(q.p, 4, Vector2.ZERO, 170.0, 230.0, [STONE[0], STONE[1], ULT[2]])
		var up: float = minf(1.0, u / 0.07)
		var dn: float = u - 0.07 - float(q.hold)
		if dn > 0.0:
			up = 1.0 - pow(dn / 0.29, 1.6)
		var p: Vector2 = q.p
		if u > 0.07 and u < 0.2:
			p.y -= PX * roundf(3.0 * sin((u - 0.07) / 0.13 * PI))
		stand("root", q.i, p, FOOT.root, lit(p) if u > 0.12 else Color(1.2, 1.2, 1.25), q.f, roundf(55.0 * (1.0 - up)))


func coral(p: Vector2, now: float, i := -1, mine := false) -> Dictionary:
	_sd += 1
	var h: int = h2(_sd, 7)
	var q := {"p": p, "t0": now, "out": INF, "i": h % 3 if i < 0 else i, "f": h / 3 % 2 == 0, "own": mine}
	corals.append(q)
	return q


func _corals(now: float) -> void:
	corals = corals.filter(func(q): return now < float(q.out) + 0.35)
	for q in corals:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 70.0):
			continue
		var up: float = ease_out(u / 0.4)
		if now > float(q.out):
			up *= 1.0 - pow((now - float(q.out)) / 0.35, 1.5)
		stand("coral", q.i, q.p, FOOT.coral, lit(q.p), q.f, roundf(29.0 * (1.0 - up)))


func _pits(now: float) -> void:
	pits = pits.filter(func(q): return now - float(q[1]) < 1.3)
	for q in pits:
		var u: float = now - float(q[1])
		if seen(q[0], 90.0):
			mid_at("pit", 2 if u < 0.95 else (1 if u < 1.13 else 0), q[0], Color(lit(q[0]), 1.0 if u < 1.13 else clampf((1.3 - u) / 0.1, 0.0, 1.0)), q[2])


func _gushes(now: float) -> void:
	gushes = gushes.filter(func(q): return now - float(q[1]) < 0.86)
	for q in gushes:
		var u: float = now - float(q[1])
		if u < 0.0:
			continue
		var i: int = 0 if u < 0.07 else (1 if u < 0.42 else (2 if u < 0.62 else 3))
		var p: Vector2 = q[0]
		if i == 1 and int(u * 22.0) % 2 == 0:
			p.y -= PX
		stand("gush", i, p, FOOT.gush, Color(1.15, 1.15, 1.2) if u < 0.12 else lit(p), false)


## 地上的花结：合着 → 张开；k = 已经开到几成
func _blooms(now: float) -> void:
	blooms = blooms.filter(func(q): return now < float(q.out) + 0.3)
	for q in blooms:
		if not seen(q.p, 60.0):
			continue
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		if q.has("open"):   # 自己张开的（过幕）
			q.k = ease_out(u / float(q.open))
		var i: int = clampi(int(float(q.k) * 3.99), 0, 3)
		var al: float = clampf(u / 0.12, 0.0, 1.0)
		if now > float(q.out):
			i = clampi(2 - int((now - float(q.out)) / 0.12), 0, 2)
			al = clampf((float(q.out) + 0.3 - now) / 0.1, 0.0, 1.0)
		mid_at("flower", i, q.p, Color(lit(q.p), al))


## 一串光：从 a 拱过去流进 b（back = 从她身上流出去）。大小、快慢、高低都不一样
func flow(a: Vector2, e: Dictionary, now: float, n: int, dur := 0.55, back := false, to = null) -> void:
	_sd += 1
	flows.append({"a": a, "e": e, "t0": now, "dur": dur, "n": n, "back": back, "to": to, "sd": _sd})


func _flows(now: float) -> void:
	flows = flows.filter(func(q): return now - float(q.t0) < float(q.dur) + 0.5)
	for q in flows:
		var b: Vector2 = bell(q.e)
		var a: Vector2 = q.to.pos + Vector2(0, -16) if q.to is Dictionary else q.a
		for i in int(q.n):
			var h: int = h2(int(q.sd), i)
			var u: float = (now - float(q.t0) - float(h % 45) / 100.0) / (float(q.dur) * (0.8 + float(h / 45 % 30) / 100.0))
			if u <= 0.0 or u >= 1.0:
				continue
			var x: float = 1.0 - u if q.back else u
			x = x * x * (3.0 - 2.0 * x)
			var p: Vector2 = a.lerp(b, x) + Vector2((float(h / 1400 % 41) - 20.0) * sin(x * PI), -(30.0 + float(h / 60 % 34)) * sin(x * PI))
			if h % 3 == 0 or act_of(q.e) <= 0:   # 一幕她还没学到星：全是珠光
				mid_at("bead", h / 7 % 3, p, glow)
			else:
				mid_at("mote", 1 + h / 7 % 3, p, glow)


## 一整圈：沿椭圆贴一圈带子（cell 竖着的上沿朝外）。gaps = 缺口 [角, 半宽]
func _hoop(c: Vector2, r: float, cell: String, fr: int, hw: float, al: float, roll := 0.0, gaps := []) -> void:
	var L: float = TAU * r * 0.86
	var n: int = maxi(12, int(L / 34.0))
	var span: float = float(maxi(1, roundi(L / (float(cells[cell][2]) * PX))))
	for i in n:
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		if gaps.any(func(q): return absf(angle_difference(float(q[0]), (a0 + a1) * 0.5)) < float(q[1])):
			continue
		var p0: Vector2 = gp(c, r, a0)
		var p1: Vector2 = gp(c, r, a1)
		if not seen(p0, 60.0) and not seen(p1, 60.0):
			continue
		var u0: float = fposmod(span * float(i) / float(n) + roll, 1.0)
		_seg(p1, p0, u0, minf(1.0, u0 + span / float(n)), cell, fr, hw, Color(1, 1, 1, al))


func _rims(w, now: float) -> void:
	rims = rims.filter(func(q): return now - float(q.t0) < float(q.dur))
	if rims.is_empty():
		return
	w.tb_flush()
	for q in rims:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var k: float = u / float(q.dur)
		var r: float = lerpf(float(q.r0), float(q.r1), ease_out(k) if q.get("slow", false) else k)
		var al: float = clampf((1.0 - k) * 5.0, 0.0, 1.0)
		if str(q.cell) == "crest":
			_crest_arc(w, q.p, r, 0.0, TAU, float(q.hw), al, now)
		else:
			bat_open()
			_hoop(q.p, r, q.cell, int(now * 7.0) % 2, float(q.hw), al, u * 0.3)
			bat_draw(bat_shut())
		var n: int = int(r / 70.0)
		if n != int(q.get("n", -1)) and q.get("wet", true):   # 推过去的地方溅起水、留下沫
			q["n"] = n
			for i in 7:
				var h: int = h2(int(q.t0 * 100.0) + n, i)
				var c: Vector2 = gp(q.p, r, TAU * (float(i) + float(h % 70) / 100.0) / 7.0)
				if seen(c, 60.0):
					if h % 3 > 0:
						spray(c, now + 0.01 * float(h % 5))
					foam(c, now + 0.05, 1.0)


## ==== 场地 ====
## 她脚下的水：漫出来，跟着她走得慢半拍；一圈枝根从水里长出来，她走远了，留在后面的就缩回去，新的在她身边接着长。越往后越大片
func _pool(w, es: Array, now: float) -> void:
	var dt: float = g.get_process_delta_time()
	if not es.is_empty() and not pool.has("off"):
		var e: Dictionary = es[0]
		var a: int = act_of(e)
		if pool.is_empty():
			pool = {"p": ft(e), "r": 0.0}
		pool.p = (pool.p as Vector2).lerp(ft(e), 1.0 - exp(-3.0 * dt))
		var sunk: bool = e.get("izu_blink") is Dictionary
		pool.r = move_toward(float(pool.r), 0.0 if sunk else [120.0, 140.0, 165.0, 190.0][a + 1], dt * (320.0 if sunk else 110.0))
		var want: int = [4, 5, 7, 9][a + 1]
		var n := 0
		for q in corals:
			if not q.own or float(q.out) < INF:
				continue
			if sunk or (q.p as Vector2).distance_to(ft(e)) > 175.0:
				q.out = now + float(h2(int(q.p.x), 5) % 20) / 100.0
			else:
				n += 1
		if n < want and now > grow_t and not sunk and float(pool.r) > 90.0:
			grow_t = now + 0.16
			for z in 6:   # 找个空着的地方长
				var h: int = h2(int(now * 100.0), z)
				var c: Vector2 = gp(ft(e), 74.0 + float(h % 74), float(h / 74 % 628) / 100.0)
				if not corals.any(func(x): return (x.p as Vector2).distance_to(c) < 44.0):
					coral(c, now, -1, true)
					foam(c, now, 0.8)
					break
	elif not pool.is_empty():
		pool.r = move_toward(float(pool.r), 0.0, dt * 90.0)
		if float(pool.r) <= 0.0:
			pool = {}
	if pool.is_empty() or float(pool.r) < 4.0:
		return
	var c: Vector2 = pool.p
	var R: float = pool.r
	if now - float(pool.get("wt", -9.0)) > 0.06 or now < float(pool.get("wt", -9.0)):   # 水面走得慢：每秒重算十六次，中间照上次的画
		pool["wt"] = now
		var rec := Rec.new()
		_water(rec, c, R, now)
		pool["wl"] = rec.l
	for q in pool.wl:
		if q.size() == 2:
			w.tb_star(c, q[0], q[1], true)
		else:
			w.tb_band(q[0], q[1], q[2])
	var a2: int = act_of(es[0]) if not es.is_empty() else 0
	if a2 >= 1:   # 学进来的星：水里映着，一粒粒慢慢转
		w.tb_flush()
		for i in 7 * a2:
			var h: int = h2(i, 37)
			var an: float = float(h % 628) / 100.0 + now * (0.05 + float(h / 628 % 8) / 100.0)
			var tw: float = 0.5 + 0.5 * sin(now * (1.4 + float(h % 9) / 6.0) + float(h % 50))
			mid_at("mote", 3 - int(tw * 2.9), gp(c, R * (0.25 + 0.68 * float(h / 5000 % 100) / 100.0), an), Color(glow, 0.35 + 0.5 * tw))


## 先记下来、每帧照着贴：接得住 rag / fan_fill 用到的两种画法
class Rec:
	var l: Array = []
	func tb_band(a: PackedVector2Array, b: PackedVector2Array, col: Color) -> void:
		l.append([a.duplicate(), b.duplicate(), col])
	func tb_star(_c: Vector2, p: PackedVector2Array, col: Color, _closed := true) -> void:
		l.append([p, col])


## 她脚下那摊水的两层水色和几缕水纹
func _water(w, c: Vector2, R: float, now: float) -> void:
	var o0 := PackedVector2Array()
	var o1 := PackedVector2Array()
	for i in 36:
		var an: float = TAU * float(i) / 36.0
		var q: float = 1.0 + 0.08 * sin(an * 3.0 + now * 0.5) + 0.05 * sin(an * 7.0 - now * 0.4)
		o0.append(gp(c, R * q, an))
		o1.append(gp(c, R * q * 0.64, an))
	fan_fill(w, c, o0, Color(ULT[6], 0.34))
	fan_fill(w, c, o1, Color(ULT[5], 0.3))
	for q in 6:
		var h: int = h2(q, 91)
		var f: float = fmod(now * (0.16 + float(h % 10) / 100.0) + float(h / 10 % 100) / 100.0, 1.0)
		var a0: float = float(q) * 1.13 + float(h / 90 % 60) / 60.0
		var m := PackedVector2Array()
		for i in 7:
			m.append(gp(c, R * (0.2 + 0.78 * f) + 3.0 * sin(float(i) * 1.9 + float(q)), a0 + (0.5 + float(h % 50) / 70.0) * float(i) / 6.0))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 5.0) * 0.7
		rag(w, m, 0.0, 1.0, 4.0, h, [[1.0, Color(ULT[4], al)], [0.42, Color(ULT[2], al)]])


## ==== 预警 ====
func _warns(w, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) == "" or not _mine(t.get("owner")):
			continue
		var ta: float = float(t.get("tell_after", 0.0))
		if float(t.t) < ta:
			continue
		_warn(w, t.owner, t, clampf((float(t.t) - ta) / maxf(0.01, float(t.dur) - ta), 0.0, 1.0), int(t.cr_sd), now)
	w.tb_flush()


func _warn(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	match str(t.cr_own):
		"share":
			_fan(w, t, k, sd)
			_arrows(w, p, a, float(t.r), 15.0, k)
			for i in maxi(2, int(roundf(float(t.half) * 5.0))):   # 触须在地底下往外扎
				var h: int = h2(sd, i + 40)
				_creep(w, p + Vector2.from_angle(a) * 34.0, a + float(t.half) * 0.84 * (2.0 * (float(i) + float(h % 60) / 100.0) / maxf(1.0, roundf(float(t.half) * 5.0)) - 1.0), float(t.r) * (0.66 + float(h / 60 % 26) / 100.0), k, sd + i * 7, 5.0)
			w.tb_flush()
			if k > 0.3:   # 触须先从她脚下探出一小截，蜷着，越近越抖
				bat_open()
				for c in _curls(t):
					var j: float = sin(now * 34.0 + float(c.k) * 40.0) * 2.0 if k > 0.75 else 0.0
					_lash("arm", 0, Transform2D(0.0, Vector2(0, j)) * (c.q as PackedVector2Array), float(c.L), 0.34 * ease_out((k - 0.3) / 0.5), 20.0 * float(c.k), Color.WHITE)
				bat_draw(bat_shut())
		"shock", "stars":
			_charge(w, e, t, k, sd, now)
		"jail", "land":
			var big: bool = str(t.cr_own) == "land"
			var r: float = float(t.r)
			_ring_w(w, p, r, k, sd)
			var n: int = 8 if big else 6
			for i in n:
				var h: int = h2(sd, i)
				var an: float = TAU * (float(i) + float(h % 50) / 100.0) / float(n)
				if big:   # 根从正中往外扎
					_creep(w, p, an, r * (0.8 + float(h / 50 % 15) / 100.0), k, sd + i * 7, 5.0)
				else:   # 从边上往中间收
					_creep(w, gp(p, r * 0.96, an), (p - gp(p, r, an)).angle(), r * 0.6, k, sd + i * 7, 4.0)
			w.tb_flush()
			if big:
				if k > 0.3:
					_churn(p + Vector2(0, 8), (k - 0.3) / 0.7, now, sd % 2 == 0)
			elif k > 0.5:   # 尖先冒出来，哪儿要钻看得见
				for i in 5:
					var c: Vector2 = _bar(p, r, i, sd)
					stand("root", (sd + i) % 4, c, FOOT.root, lit(c), h2(sd, i) % 2 == 0, roundf(55.0 - 12.0 * ease_out((k - 0.5) / 0.3) - (float(int(now * 28.0 + float(i)) % 2) if k > 0.8 else 0.0)))
		"spring":
			_vortex(w, p, float(t.get("pull_r", 320.0)), k, now, sd)
			_ring_w(w, p, float(t.r), k, sd)
			w.tb_flush()
			mid_at("flower", clampi(int(k * 3.99), 0, 3), p, Color(lit(p), minf(1.0, k * 8.0)))
			if k > 0.8:
				_churn(p + Vector2(0, 10), (k - 0.8) * 4.0, now, false)
		"bell":
			_shade(w, p, float(t.r), float(t.get("inner_r", 0.0)), k, now)
		"hollow":
			_ring_w(w, p, float(t.r), k, sd)
			w.tb_flush()
			if k > 0.2:
				mid_at("pit", 0 if k < 0.72 else 1, p + Vector2(PX * float(int(now * 26.0) % 2) if k > 0.6 else 0.0, 0.0), Color(lit(p), clampf((k - 0.2) / 0.15, 0.0, 1.0)), sd % 2 == 0)
		"river":
			var r: float = float(t.r)
			_ring_w(w, p, r, k, sd)
			_draw_in(w, p, r * 1.5, k, sd, PEARL[2], ULT[4])
			w.tb_flush()
			var gaps: Array = []
			var gh: float = float(t.get("gap_half", 0.3))
			for ga in t.get("gaps", [t.gap_ang] if t.has("gap_ang") else []):
				gaps.append([float(ga), gh])
			bat_open()
			_hoop(p, lerpf(r * 1.7, r + 16.0, ease_out(k)), "river", int(now * 6.0) % 2, 30.0, k, now * 0.4, gaps)
			bat_draw(bat_shut())
			for q in gaps:
				_gate(w, p, r + 6.0, float(q[0]), gh, k)
		"tide":
			var d := Vector2.from_angle(a)
			var L: float = float(t.len)
			var go: Vector2 = _tide_dir(t)
			_lane(w, p, a, L, maxf(14.0, float(t.wid)), k, sd, _fill(k), false, HARM, COLD)
			for i in 5:
				var f: float = fmod(k * 1.8 + float(h2(sd, i) % 100) / 100.0, 1.0)
				_chevron(w, p + d * L * (0.12 + 0.19 * float(i)) + go * (30.0 + 80.0 * f), go.angle(), 14.0, Color(COLD, 0.7 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
			w.tb_flush()
			for i in int(L / 74.0):
				var h: int = h2(sd, i + 9)
				var c: Vector2 = p + d * (74.0 * (float(i) + 0.2 + float(h % 60) / 100.0))
				_churn(c, clampf(k * 1.3 - float(h / 60 % 40) / 100.0, 0.0, 1.0), now, h % 2 == 0)


## 分享：几条软触须贴着地从她脚下卷出去，扇面里一条挨一条，梢上打个弯。预警和出手取同一组，记在这条预警上
func _curls(t: Dictionary) -> Array:
	if t.has("cr_cu"):
		return t.cr_cu
	var out: Array = []
	var hf: float = float(t.half)
	var r: float = float(t.r)
	var n: int = maxi(3, int(roundf(hf * 6.0)))
	for i in n:
		var h: int = h2(int(t.cr_sd), i + 200)
		var a0: float = float(t.ang) + hf * 0.8 * (2.0 * (float(i) + 0.5) / float(n) - 1.0) + float(h % 20 - 10) / 160.0
		var s: float = 1.0 if h / 20 % 2 == 0 else -1.0
		var L: float = r * (0.9 if i % 2 == 0 else 0.72) - float(h / 40 % 20)
		var q := PackedVector2Array()
		var len := 0.0
		for z in 15:
			var x: float = float(z) / 14.0
			var p: Vector2 = (t.pos as Vector2) + Vector2.from_angle(a0 + s * (0.1 * sin(x * 6.0) + 0.3 * x * x * x)) * (24.0 + (L - 24.0) * (x - 0.1 * x * x * x))
			if z > 0:
				len += q[z - 1].distance_to(p)
			q.append(p)
		out.append({"q": q, "L": len, "k": 1.25 if i % 2 == 0 else 0.95})
	t["cr_cu"] = out
	return out


## 卷出去的触须：一下甩到头，梢上再往前送一截，然后顺着原路抽回她脚下
func _rolls(now: float) -> void:
	rolls = rolls.filter(func(q): return now - float(q.t0) < 0.78)
	if rolls.is_empty():
		return
	bat_open()
	for q in rolls:
		var u: float = now - float(q.t0)
		var x: float = 0.3 + 0.7 * ease_out(u / 0.08) if u < 0.36 else 1.0 - pow((u - 0.36) / 0.42, 1.7)
		if x > 0.08:
			_lash("arm", 0, q.q, float(q.L), x, 20.0 * float(q.k) * (1.0 + 0.16 * sin(clampf(u / 0.3, 0.0, 1.0) * PI)), Color(1.25, 1.25, 1.3) if u < 0.08 else Color.WHITE)
	bat_draw(bat_shut())


## 囚笼的五根触须站在哪：贴着圈里侧，南边那根矮、靠前
static func _bar(p: Vector2, r: float, i: int, sd: int) -> Vector2:
	var an: float = TAU * (float(i) + float(h2(sd, i + 30) % 40) / 100.0) / 5.0 + 0.5
	return p + Vector2(cos(an), sin(an) * 0.72) * r * (0.62 + float(h2(sd, i + 60) % 16) / 100.0)


static func _tide_dir(t: Dictionary) -> Vector2:
	var v = t.get("velocity", t.get("vel"))
	return (v as Vector2).normalized() if v is Vector2 and v != Vector2.ZERO else Vector2.from_angle(float(t.get("ang", 0.0)) + PI * 0.5)


## 震撼 / 分享·全场蓄着：全场的水朝她脚下收，一圈圈越收越急；亮着的灯柱圈发金（站进去就没事）
func _charge(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var f0: Vector2 = ft(e)
	var star: bool = str(t.cr_own) == "stars"
	for i in 3:
		var f: float = fmod(k * k * 3.2 + k * 0.8 + float(i) / 3.0, 1.0)
		var r: float = lerpf(620.0, 96.0, ease_out(f))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 5.0) * (0.35 + 0.65 * k)
		for s in 7:
			var h: int = h2(sd + i, s)
			var a0: float = TAU * float(s) / 7.0 + float(h % 60) / 80.0 + 0.7 * f
			var m := PackedVector2Array()
			for z in 7:
				m.append(gp(f0, r * (1.0 + float(h / 60 % 14) / 100.0), a0 + (0.34 + float(h / 900 % 40) / 100.0) * float(z) / 6.0))
			if seen(m[3], 120.0):
				rag(w, m, 0.0, 1.0, 5.0 + 5.0 * f, h, [[1.0, Color(ULT[4], 0.85 * al)], [0.45, Color(PEARL[2] if star and h % 3 == 0 else ULT[1], al)]])
	_draw_in(w, f0, 330.0, k, sd)
	for l in e.get("lamps", []):
		if l.get("lit", false) and not l.get("out", false):
			var lr: float = float(e.get("lamp_r", 120.0))
			w.tb_lines(disc(l.pos, lr, 5), Color(GOLD, 0.35 + 0.5 * k), 3.0, true)
			for i in 4:
				var an: float = TAU * float(i) / 4.0 + 0.4
				_chevron(w, gp(l.pos, lr + 30.0 - 16.0 * fmod(k * 5.0, 1.0), an), (l.pos - gp(l.pos, lr, an)).angle(), 10.0, Color(GOLD, 0.3 + 0.5 * k))
	w.tb_flush()
	_gather(w, bell(e), k, sd, 110.0)
	if star:   # 三幕：星从四面流进伞里
		_gather(w, bell(e) + Vector2(0, 10), fmod(k + 0.37, 1.0), sd + 5, 210.0)


## 海流：一池水打着旋往花结那儿收。越靠里越快越亮；外沿一圈断续的水线 = 从这儿开始拖人
func _vortex(w, p: Vector2, R: float, k: float, now: float, sd: int) -> void:
	var on: float = clampf(k * 5.0, 0.0, 1.0)
	fan_fill(w, p, disc(p, R * on, sd, 6.0), Color(ULT[6], 0.24 * on))
	fan_fill(w, p, disc(p, R * 0.62 * on, sd + 3, 5.0), Color(ULT[5], 0.24 * on))
	for i in 14:
		var h: int = h2(sd, i)
		var sp: float = 0.42 + float(h % 40) / 100.0
		var f: float = fmod(now * sp + float(h / 40 % 100) / 100.0, 1.0)
		var a0: float = TAU * float(i) * 0.382 + float(h / 4000 % 60) / 90.0
		var q := PackedVector2Array()
		for z in 7:
			var x: float = clampf(f + float(z) * 0.06 - 0.16, 0.0, 1.0)
			q.append(gp(p, R * on * lerpf(0.98, 0.2, x), a0 + 3.4 * x * x + 1.2 * x))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 6.0) * on
		rag(w, q, 0.0, 1.0, 5.0 + float(h % 7), h, [[1.0, Color(ULT[4], 0.85 * al)], [0.45, Color(ULT[1] if f > 0.5 else ULT[2], al)]])
	for i in 11:
		var h: int = h2(sd, i + 50)
		var a0: float = TAU * float(i) / 11.0 + now * 0.35
		var q := PackedVector2Array()
		for z in 5:
			q.append(gp(p, R * on, a0 + (0.26 + float(h % 20) / 100.0) * float(z) / 4.0))
		rag(w, q, 0.0, 1.0, 4.0, h, [[1.0, Color(ULT[3], 0.7 * on)], [0.4, Color(ULT[1], 0.8 * on)]])


## 伞盖收拢：一圈伞影罩下来，伞缘从外沿往里收。没有缺口，两条边都连着
func _shade(w, p: Vector2, r: float, r2: float, k: float, now: float) -> void:
	var a := disc(p, r, 11)
	var b := PackedVector2Array()
	for i in a.size():
		b.append(p + (a[i] - p) * (r2 / r))
	a.append(a[0])
	b.append(b[0])
	w.tb_band(a, b, Color(0.03, 0.05, 0.16, 0.24 + 0.3 * k))
	rim(w, disc(p, r2, 11), k, HARM, COLD)
	rim(w, disc(p, r, 11), k, HARM, COLD)
	w.tb_flush()
	bat_open()
	_hoop(p, r + 70.0 * (1.0 - ease_out(k * 1.1)) - 14.0, "margin", int(now * 5.0) % 2, 30.0, clampf(k * 4.0, 0.0, 1.0) * 0.9, now * 0.05)
	bat_draw(bat_shut())
	for i in 9:   # 伞影底下的管子往里收
		var h: int = h2(int(r), i)
		var an: float = TAU * (float(i) + float(h % 50) / 100.0) / 9.0
		var f: float = fmod(k * 2.0 + float(h / 50 % 100) / 100.0, 1.0)
		var q0: Vector2 = gp(p, lerpf(r - 10.0, r2 + 30.0, f), an)
		w.tb_quad(q0, q0 + (gp(p, 1.0, an) - p) * 30.0, q0 + (gp(p, 1.0, an + 0.02) - p) * 30.0 + Vector2(3, 0), q0 + Vector2(3, 0), Color(PEARL[1], 0.7 * minf(1.0, minf(f, 1.0 - f) * 5.0)))


## 弹幕起手：她还没放之前，看得出要从哪儿放、往哪儿放
func _tells(w, e: Dictionary, now: float) -> void:
	for key in ["izu_emit_bg", "izu_emit"]:
		var em: Dictionary = e.get(key, {})
		if em.is_empty():
			continue
		var n: int = int(em.n)
		var left: float = float(em.next) - now
		if n != int(em.get("cr_n", 0)):
			em["cr_n"] = n
			_shed(e, em, now)
		if n > 0 or left <= 0.0:
			continue
		var k: float = clampf(1.0 - left / maxf(0.05, float(em.next) - float(em.t0)), 0.0, 1.0)
		match str(em.kind):
			"子代共鸣":
				if not em.has("cr_f"):   # 它一招呼，子代跟着亮
					em["cr_f"] = true
					for s in em.sources:
						if not is_same(s, e):
							flow(Vector2.ZERO, e, now, 7, 0.5, true, s)
				for s in em.sources:
					var c: Vector2 = s.pos + Vector2(0, 12) if not is_same(s, e) else ft(e)
					_draw_in(w, c, 54.0 if not is_same(s, e) else 130.0, k, int(s.id))
					_arrows(w, c, (g.ppos - c).angle(), 120.0, 11.0, k)
			"信息回传":
				if not em.has("cr_f"):
					em["cr_f"] = true
					for p in em.sources:
						flow(p + Vector2(0, -20), e, now, 9, 0.5)
						if not kids.values().any(func(q): return (q.o.pos as Vector2).distance_to(p) < 20.0):
							blooms.append({"p": p, "t0": now, "out": float(em.until) + 0.2, "k": 0.0, "em": em})
				for p in em.sources:
					_draw_in(w, p, 70.0, k, int(p.x))
					_arrows(w, p, (g.ppos - p).angle(), 130.0, 11.0, k)
			"习得路径":
				if not em.has("cr_f"):   # 你走过的地方冒出枝根，弹就结在枝头上
					em["cr_f"] = true
					for p in em.trail:
						var c := coral(p + Vector2(0, 8), now + float(h2(int(p.x), 3) % 14) / 100.0)
						c.out = float(em.next) + 0.95
						foam(p, now, 0.7)
				for p in em.trail:
					w.tb_lines(disc(p, 8.0 + 14.0 * (1.0 - k), int(p.x)), Color(HARM.lerp(COLD, k), 0.8), 2.0, true)
	var bq: Dictionary = e.get("izu_brood_q", {})   # 子代化生：她往外伸，几处水面拱起花结，子代从里头上岸
	if not bq.is_empty():
		var bk: float = clampf(1.0 - (float(bq.t) - now) / maxf(0.05, float(bq.t) - float(bq.t0)), 0.0, 1.0)
		if not bq.has("cr_f"):
			bq["cr_f"] = true
			for p in bq.p:
				blooms.append({"p": p, "t0": now, "out": float(bq.t) + 0.35, "k": 0.0, "em": {"t0": now}})
				flow(p, e, now, 6, 0.45, true)
		for p in bq.p:
			_draw_in(w, p, 74.0, bk, int(p.x))
			if bk > 0.45:
				_churn(p + Vector2(0, 8), (bk - 0.45) * 1.8, now, int(p.x) % 2 == 0)
	for q in blooms:
		if q.has("em"):
			q.k = clampf((now - float(q.em.t0)) / 0.7, 0.0, 1.0)
	var u: float = now - float(e.get("izu_rise_t", -9.0))   # 一组连招开头：水朝她脚下收，枝根跟着亮
	if u < 0.45 and int(e.phase) == 2:
		_draw_in(w, ft(e), 210.0, u / 0.45, int(e.id) + 9)
	w.tb_flush()


## 每放一轮：从哪儿放出来，哪儿有动静
func _shed(e: Dictionary, em: Dictionary, now: float) -> void:
	var f: Vector2 = ft(e)
	match str(em.kind):
		"子代共鸣":
			for s in em.sources:
				if not s.dead:
					_ripple(s.pos + Vector2(0, 12), 54.0, now, int(s.id), 0.26)
					spray(s.pos + Vector2(0, 14), now)
		"信息回传":
			for p in em.sources:
				_ripple(p, 80.0, now, int(p.x), 0.3)
				spray(p + Vector2(0, 8), now)
				hit.light(p, 130.0, LIGHT, 0.25)
		"习得路径":
			for p in em.trail:
				spray(p + Vector2(0, 8), now)
		"潮汐相位流", "螺旋弹臂":
			if int(em.n) % 4 == 1:
				_ripple(f, 96.0, now, int(em.n), 0.34)
		_:
			_ripple(f, 150.0, now, int(e.id) + int(em.n), 0.34)
			for i in 5:
				spray(gp(f, 62.0 + float(h2(int(em.n), i) % 26), TAU * (float(i) + float(h2(int(em.n), i + 9) % 60) / 100.0) / 5.0), now + 0.02 * float(i % 3))
			hit.light(bell(e), 240.0, LIGHT, 0.3)
			hit_t = now
			kick_id = int(e.id)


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
	var r: float = float(t.get("r", 0.0))
	match str(t.cr_own):
		"share":   # 触须贴着地一起卷出去，水跟着扑出去
			var hf: float = float(t.half)
			waves.append({"p": p, "a": a, "half": hf, "r0": 30.0, "r1": r, "t0": now, "dur": 0.3, "sd": sd})
			for c in _curls(t):
				rolls.append({"q": c.q, "L": c.L, "k": c.k, "t0": now})
				var tip: Vector2 = (c.q as PackedVector2Array)[-1]
				if float(c.k) > 1.0:   # 长的那几条拍到头，溅一下
					spray(tip + Vector2(0, 6), now + 0.07)
				foam((c.q as PackedVector2Array)[8], now + 0.08, 1.1)
			clod(p + d * 50.0, 14, d, 300.0, 240.0, [ULT[0], ULT[1], ULT[3]])
			hit.light(p + d * r * 0.5, r * 1.3, LIGHT, 0.35)
			_strike(e, d, now, 2.0 if r < 250.0 else 3.0)
		"shock":
			rims.append({"p": p, "r0": 60.0, "r1": 1350.0, "t0": now, "dur": 0.8, "hw": 40.0, "cell": "crest"})
			rims.append({"p": p, "r0": 40.0, "r1": 760.0, "t0": now + 0.12, "dur": 0.62, "hw": 28.0, "cell": "crest", "wet": false})
			rims.append({"p": p, "r0": 150.0, "r1": 34.0, "t0": now - 0.02, "dur": 0.16, "hw": 26.0, "cell": "margin", "wet": false})   # 伞盖往里一收，再整个张开
			rims.append({"p": p, "r0": 34.0, "r1": 330.0, "t0": now + 0.12, "dur": 0.5, "hw": 34.0, "cell": "margin", "slow": true})
			for i in 7:
				var h: int = h2(sd, i)
				spray(gp(ft(e), 96.0 + float(h % 50), TAU * (float(i) + float(h / 60 % 60) / 100.0) / 7.0), now + 0.1 + 0.02 * float(h % 4))
			stars.append([ft(e), now, sd, 260.0, 1.8])
			clod(ft(e), 26, Vector2.ZERO, 420.0, 340.0, [ULT[0], ULT[1], ULT[3]])
			hit.light(ft(e), 640.0, LIGHT, 0.7)
			_strike(e, Vector2.ZERO, now, 4.0)
		"stars":   # 三幕：推出去的是一圈星河
			rims.append({"p": p, "r0": 60.0, "r1": 1350.0, "t0": now, "dur": 0.85, "hw": 46.0, "cell": "river"})
			rims.append({"p": p, "r0": 40.0, "r1": 1000.0, "t0": now + 0.1, "dur": 0.75, "hw": 30.0, "cell": "crest", "wet": false})
			for i in 26:
				var h: int = h2(sd, i)
				hit.clod(bell(e) + Vector2(float(h % 63) - 31.0, float(h / 81 % 31)), 1, Vector2.from_angle(float(h / 90 % 628) / 100.0), 380.0, 260.0, [PEARL[0], PEARL[1], PEARL[2]])
			hit.light(bell(e), 640.0, Color(0.78, 0.72, 1.0), 0.8)
			_strike(e, Vector2.ZERO, now, 4.0)
		"jail":
			for i in 5:
				root(_bar(p, r, i, sd), now + 0.012 * float(h2(sd, i) % 4), 0.4, (sd + i) % 4)
				roots[-1].f = h2(sd, i) % 2 == 0
			root(p + Vector2(0, 6), now + 0.03, 0.34)
			_ripple(p, r * 1.25, now, sd, 0.24)
			hit.splat(p, r * 0.8, now, sd, [ULT[5], ULT[3], ULT[1]], 1.1, 18)
			hit.light(p, r * 2.2, LIGHT, 0.32)
			shake(2.0 if not t.get("izu_last", false) else 3.0)
		"land":
			_splash(e, p, now, 1.0)
			gushes.append([p + Vector2(-58, -4), now + 0.05])   # 整个砸进水里：两边各顶起一根水柱，四周翻一圈
			gushes.append([p + Vector2(62, 6), now + 0.09])
			for i in 5:
				var h: int = h2(sd, i)
				spray(gp(p, r * (0.66 + float(h % 22) / 100.0), TAU * (float(i) + float(h / 22 % 60) / 100.0) / 5.0), now + 0.06 + 0.015 * float(h % 4))
			_strike(e, Vector2.ZERO, now, 4.0)
		"spring":
			gushes.append([p + Vector2(0, 8), now])
			_ripple(p, 190.0, now, sd, 0.36)
			for i in 7:
				var h: int = h2(sd, i)
				spray(gp(p, r * (0.6 + float(h % 34) / 100.0), TAU * (float(i) + float(h / 34 % 60) / 100.0) / 7.0), now + 0.02 * float(h % 5))
				foam(gp(p, r * 1.3, float(i) * 0.93), now + 0.15 + 0.05 * float(i % 3), 1.4)
			hit.splat(p, r * 1.5, now, sd, [ULT[5], ULT[3], ULT[1]], 1.4, 24)
			clod(p + Vector2(0, -90), 18, Vector2.ZERO, 230.0, 300.0, [ULT[0], ULT[1], ULT[2]])
			hit.light(p, 330.0, LIGHT, 0.5)
			shake(3.0)
		"bell":
			var r2: float = float(t.get("inner_r", 0.0))
			rims.append({"p": p, "r0": r, "r1": r2 + 24.0, "t0": now, "dur": 0.2, "hw": 32.0, "cell": "margin"})
			rims.append({"p": p, "r0": r, "r1": r2 + 10.0, "t0": now + 0.04, "dur": 0.24, "hw": 24.0, "cell": "crest", "wet": false})
			for i in 11:
				var h: int = h2(sd, i)
				spray(gp(p, lerpf(r2 + 26.0, r - 16.0, float(h % 100) / 100.0), TAU * (float(i) + float(h / 100 % 60) / 100.0) / 11.0), now + 0.02 * float(h % 8))
			hit.light(p, r * 2.0, LIGHT, 0.35)
			shake(2.6)
		"hollow":   # 脚下一空，水从洞里冲上来
			pits.append([p, now, sd % 2 == 0])
			spray(p + Vector2(0, 8), now + 0.03)
			clod(p, 9, Vector2.ZERO, 190.0, 250.0, [STONE[0], STONE[1], STONE[2]])
			_throw(p, 2, Vector2.ZERO, 120.0, 220.0, "chip")
			hit.light(p, r * 2.4, LIGHT, 0.24)
			shake(1.2)
		"river":
			_stream = {"until": now + RIVER_T, "e": e, "got": []}
			_ripple(p, 190.0, now, sd, 0.36)
			hit.light(bell(e), 330.0, Color(0.78, 0.72, 1.0), 0.45)
			_strike(e, Vector2.ZERO, now, 2.0)
		"tide":
			var L: float = float(t.len)
			for i in int(L / 90.0):
				spray(p + d * (90.0 * float(i) + float(h2(sd, i) % 60)), now + 0.02 * float(i % 4))
			_strike(e, _tide_dir(t), now, 2.6)


func _splash(e: Dictionary, f: Vector2, now: float, k: float) -> void:
	var id: int = int(e.id) + int(now * 10.0)
	for i in 7:
		var h: int = h2(id, i)
		spray(gp(f, (50.0 + float(h % 44)) * k, TAU * (float(i) + float(h / 44 % 60) / 100.0) / 7.0), now + 0.02 * float(i % 3))
	_ripple(f, 210.0 * k, now, id, 0.34)
	hit.splat(f, 120.0 * k, now, id, [ULT[5], ULT[3], ULT[1]], 1.4, 26)
	hit.light(f, 320.0, LIGHT, 0.45)
	clod(f, 18, Vector2.ZERO, 310.0, 290.0, [ULT[0], ULT[1], ULT[3]])
	for i in 5:
		foam(gp(f, 76.0 * k, float(i) * 1.3), now + 0.1 * float(i % 3), 1.6)


## ==== 还在飞的 ====
## 连着弹的那条带子：触须（一幕的水流）、伞缘（一幕的环）、星河（二幕的旋臂、解读旋涡）、族群的牵丝（三幕的回流）。都不伤人；中间哪颗没了，就在那儿断开
const LINK := {"arm": [23.0, 0.95], "river": [34.0, 0.95], "margin": [34.0, 0.94], "thread": [6.0, 0.85]}

func _links(w, e: Dictionary, now: float) -> void:
	_collect(e, now)
	var L: Array = e.get("izu_links", [])
	if L.is_empty():
		return
	var keep: Array = []
	bat_open()
	for q in L:
		var bs: Array = q.b
		var n: int = bs.size()
		var any := false
		var cell: String = q.cell
		var hw: float = LINK[cell][0]
		var top: float = LINK[cell][1]
		var fr: int = int(now * 6.0 + float(int(q.key))) % 2
		var ring: bool = q.ring
		if not ring and float(q.last) > now - 0.4 and n > 0 and bs[n - 1] is Dictionary and bs[n - 1].life > 0.0:   # 还在往外长：根还连着她
			var p1: Vector2 = bs[n - 1].pos + Vector2(0, -16)
			var p0: Vector2 = ft(e) + (p1 - ft(e)).limit_length(26.0) + Vector2(0, -10)
			_strand(cell, fr, p0, p1, q, n, n - 1, hw, top, now)
		for i in n if ring else n - 1:
			var a = bs[i]
			var b = bs[(i + 1) % n]
			if not a is Dictionary or not b is Dictionary or a.life <= 0.0 or b.life <= 0.0:
				continue
			any = true
			var p0: Vector2 = a.pos + Vector2(0, -16)
			var p1: Vector2 = b.pos + Vector2(0, -16)
			if not (seen(p0, 60.0) or seen(p1, 60.0)):
				continue
			var far: float = p0.distance_to(p1)
			if far > (170.0 if ring else 120.0):
				continue
			var al: float = top * clampf(minf(minf(float(a.life), float(b.life)) / 0.3, (now - float(q.t0) - (0.0 if ring else 0.03)) / 0.16), 0.0, 1.0) * clampf(((170.0 if ring else 120.0) - far) / 40.0, 0.0, 1.0)
			if al <= 0.02:
				continue
			if ring:
				var u0: float = fposmod(float(i) * 0.31 + (now * 0.5 if cell == "river" else 0.0), 1.0)
				var out: Vector2 = (p0 + p1) * 0.5 - q.c
				var o: Vector2 = out.normalized() * (-hw * 0.72 if cell == "margin" else 0.0)   # 伞缘：粉边压在弹上、朝外，膜拖在里头
				if cell == "thread":   # 牵丝：不是直线，松松地往里坠着，一荡一荡
					var pm: Vector2 = (p0 + p1) * 0.5 - out.normalized() * (far * 0.13 + 4.0 * sin(now * 3.4 + float(i) * 1.7))
					_seg(p0, pm, 0.0, 0.5, cell, fr, hw, Color(1, 1, 1, al))
					_seg(pm, p1, 0.5, 1.0, cell, fr, hw, Color(1, 1, 1, al))
				elif (p1 - p0).orthogonal().dot(out) < 0.0:
					_seg(p0 + o, p1 + o, u0, minf(1.0, u0 + far / 320.0), cell, fr, hw, Color(1, 1, 1, al))
				else:
					_seg(p1 + o, p0 + o, u0, minf(1.0, u0 + far / 320.0), cell, fr, hw, Color(1, 1, 1, al))
			else:
				_strand(cell, fr, p1, p0, q, i + 1, i, hw, al, now)
		if any or float(q.last) > now - 0.4:
			keep.append(q)
	e["izu_links"] = keep
	w.tb_flush()
	bat_draw(bat_shut())


## 触须 / 旋臂的一截：j = 从梢头数第几颗。根粗梢细
func _strand(cell: String, fr: int, p0: Vector2, p1: Vector2, q: Dictionary, j0: int, j1: int, hw: float, al: float, now: float) -> void:
	var m: float = float(q.total)
	var k0: float = clampf(1.0 - float(j0) / m, 0.0, 1.0)
	var k1: float = clampf(1.0 - float(j1) / m, 0.0, 1.0)
	var t0: float = lerpf(1.0, 0.3, k0 * k0)
	var t1: float = lerpf(1.0, 0.3, k1 * k1)
	if cell == "river":   # 旋臂：星顺着往外流，两头收
		var u: float = fposmod(k0 * m * 0.13 - now * 0.35, 1.0)
		_seg(p0, p1, u, minf(1.0, u + p0.distance_to(p1) / 320.0), cell, fr, hw * minf(1.0, minf(float(j0) + 0.6, m - float(j0) + 0.6) / 3.0), Color(1, 1, 1, al), hw * minf(1.0, minf(float(j1) + 0.6, m - float(j1) + 0.6) / 3.0))
	else:
		_seg(p0, p1, k0, k1, cell, fr, hw * t0, Color(1, 1, 1, al), hw * t1)


## 解读旋涡的弹是数据招式放的，没有登记：每一圈刚出来的几颗按角度排好，连成一圈星河
func _collect(e: Dictionary, now: float) -> void:
	if _stream.is_empty() or not is_same(_stream.e, e):
		return
	if now > float(_stream.until):
		_stream = {}
		return
	var got: Array = []
	for i in range(g.ebullets.size() - 1, maxi(-1, g.ebullets.size() - 80), -1):
		var b: Dictionary = g.ebullets[i]
		if b.has("cr_l") or int(b.get("source_id", -1)) != int(e.id) or str(b.get("izu", "")) != "" or b.life <= 0.0:
			continue
		b["cr_l"] = true
		got.append(b)
	if got.size() < 8:
		return
	got.sort_custom(func(a, b): return (a.vel as Vector2).angle() < (b.vel as Vector2).angle())
	var st: float = TAU / float(got.size())
	var ring: Array = []
	for i in got.size():
		ring.append(got[i])
		var nx: float = fposmod((got[(i + 1) % got.size()].vel as Vector2).angle() - (got[i].vel as Vector2).angle(), TAU)
		if nx > st * 1.6:
			ring.append(null)
	link(e, {"key": int(now * 60.0), "cell": "river", "ring": true, "c": e.pos + Vector2(0, -16), "b": ring, "t0": now, "last": now, "total": ring.size()})
	_ripple(ft(e), 170.0, now, int(now * 50.0), 0.32)


static func link(e: Dictionary, q: Dictionary) -> void:
	if not e.has("izu_links"):
		e["izu_links"] = []
	e.izu_links.append(q)


## 迁徙潮：一整道浪横着推过去，触须的尖在浪里一起一伏
func _tide(w, now: float) -> void:
	for h in g.bai.finals.hazards:
		if not _mine(h.owner) or str(h.get("skin", "")) != "tide" or g.bai.finals.cancelled(h):
			continue
		w.tb_flush()
		var d := Vector2.from_angle(float(h.ang))
		var L: float = float(h.len)
		var go: Vector2 = _tide_dir(h)
		var age: float = float(h.age)
		var up: float = clampf(age / 0.16, 0.2, 1.0)
		var pts := PackedVector2Array()
		var n: int = maxi(4, int(L / 60.0))
		for i in n + 1:
			var x: float = L * float(i) / float(n)
			pts.append((h.pos as Vector2) + d * x + go * (7.0 * sin(x * 0.021 + now * 2.6)))
		if (pts[1] - pts[0]).orthogonal().dot(go) > 0.0:   # 浪头朝着推的方向
			pts.reverse()
		_front(pts, int(now * 10.0), 40.0 * up)
		var sd: int = int(h.get("cr_sd", 7))
		for i in int(L / 120.0):
			var hh: int = h2(sd, i)
			var c: Vector2 = (h.pos as Vector2) + d * (120.0 * (float(i) + 0.2 + float(hh % 60) / 100.0)) - go * (26.0 + float(hh / 60 % 20))
			var bob: float = 0.5 + 0.5 * sin(now * (4.0 + float(hh % 5) * 0.5) + float(hh % 60))
			if seen(c, 120.0):
				stand("root", hh % 4, c, FOOT.root, lit(c), go.x < 0.0, roundf(55.0 - (14.0 + 19.0 * bob) * up))
		if int(age * 9.0) > int(h.get("cr_n", -1)):
			h["cr_n"] = int(age * 9.0)
			for i in int(L / 150.0):
				var hh: int = h2(int(h.cr_n) * 31 + sd, i)
				var c: Vector2 = (h.pos as Vector2) + d * (150.0 * (float(i) + float(hh % 100) / 100.0))
				if seen(c, 60.0):
					if hh % 3 == 0:
						spray(c + go * 10.0, now)
					foam(c - go * 30.0, now, 1.2)


## ==== 她身上、子代身上 ====
## 茧：一层珠光从脚下裹上来，里头的光一粒粒流回母体。快收完的时候一鼓一收
func _cocoons(w, e: Dictionary, now: float) -> void:
	var live := {}
	for o in e.get("batch", []):
		if o.dead or not o.get("izu_cocoon", false):
			continue
		var id: int = int(o.id)
		live[id] = true
		if not kids.has(id):
			kids[id] = {"o": o, "t0": now, "fl": 0.0}
			foam(o.pos + Vector2(0, 14), now, 1.2)
			spray(o.pos + Vector2(0, 14), now)
		var q: Dictionary = kids[id]
		var p: Vector2 = o.pos + Vector2(0, 18.0)
		var u: float = now - float(q.t0)
		var left: float = float(o.cocoon_until) - now
		var hurt: bool = float(o.get("flash", 0.0)) > 0.0
		var i: int = 0 if u < 0.12 else (1 if u < 0.26 else 2 + int(now * (3.0 if left > 1.2 else 8.0) + float(id)) % 2)
		if hurt:
			p.x += PX * float(int(now * 30.0) % 2)
		var full: float = BossPose.Bal.v("boss/izumik_cocoon_t", 4.0)
		var arc := PackedVector2Array()   # 脚下一圈光慢慢合拢：合上就被收回去了
		var m: int = maxi(2, int(26.0 * clampf(1.0 - left / full, 0.05, 1.0)))
		for z in m + 1:
			arc.append(gp(p, 36.0, -PI * 0.5 + TAU * float(z) / 26.0))
		w.tb_lines(arc, Color(0.02, 0.03, 0.1, 0.5), 7.0, false)
		w.tb_lines(arc, Color(PEARL[1] if left > 1.2 else HARM.lerp(COLD, 0.5 + 0.5 * sin(now * 14.0)), 0.95), 3.0, false)
		w.tb_flush()
		spr("cocoon", i, p, FOOT.cocoon, Color(1.25, 1.25, 1.25) if hurt else Color(1.04, 1.04, 1.04), id % 2 == 0)
		if now > float(q.fl):
			q.fl = now + 0.7
			flow(p + Vector2(0, -28), e, now, 3, 0.6)
	for id in kids.keys():
		if live.has(id):
			continue
		var o: Dictionary = kids[id].o
		kids.erase(id)
		if float(o.get("hp", 0.0)) <= 0.0:   # 被打破：膜裂开
			clod(o.pos + Vector2(0, -20), 12, Vector2.ZERO, 230.0, 220.0, [PEARL[0], PEARL[1], PEARL[2]])
			_throw(o.pos, 3, Vector2.ZERO, 150.0, 200.0, "chip")
			spray(o.pos + Vector2(0, 14), now)
			hit.light(o.pos, 150.0, LIGHT, 0.3)


## 伞里的星：二幕起一粒粒亮起来，每强化一层再多几粒；收到子代带回来的东西，亮一下
func _glow(w, e: Dictionary, now: float) -> void:
	if e.get("izu_blink") is Dictionary or e.get("dead", false):
		return
	var a: int = maxi(0, act_of(e))
	var n: int = a * 5 + int(e.get("izu_stacks", 0)) * 3 + (int(e.get("izu_layers", 0)) * 2 if int(e.phase) == 1 else 0)
	var c: Vector2 = bell(e)
	w.tb_flush()
	var hot_k: float = clampf(1.0 - (now - float(e.get("cr_sip", -9.0))) / 0.5, 0.0, 1.0)
	for i in mini(n + int(hot_k * 6.0), 26):
		var h: int = h2(i, 53)
		var an: float = float(h % 628) / 100.0
		var tw: float = 0.5 + 0.5 * sin(now * (1.6 + float(h % 11) / 6.0) + float(h % 40))
		tw = maxf(tw, hot_k)
		mid_at("mote" if a > 0 else "bead", 3 - int(tw * 2.9) if a > 0 else 2 - int(tw * 1.9), c + Vector2(cos(an) * 45.0, sin(an) * 23.0) * sqrt(float(h / 700 % 100) / 100.0), Color(glow, 0.3 + 0.7 * tw))
	if float(e.get("break_t", 0.0)) > 0.0:   # 垂下来：光往下滴
		for i in 5:
			var h: int = h2(int(e.id), i + 11)
			var f: float = fmod(now * (0.5 + float(h % 40) / 100.0) + float(h / 40 % 100) / 100.0, 1.0)
			mid_at("bead", h / 90 % 3, c + Vector2(float(h / 400 % 71) - 35.0, 16.0 + 67.0 * f * f), Color(glow, minf(1.0, (1.0 - f) * 4.0)))


## ==== 看着的那些事 ====
func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	for p in e.get("izu_sips", []):   # 子代回到母体：化成一串光
		flow(p, e, now, 10, 0.42)
		spray(p + Vector2(0, 14), now)
		foam(p + Vector2(0, 10), now, 1.0)
		e["cr_sip"] = now + 0.42
	e.erase("izu_sips")
	for p in e.get("izu_pops", []):   # 大卵胀破
		_ripple(p, 90.0, now, int(p.x), 0.26)
		spray(p + Vector2(0, 8), now)
		clod(p + Vector2(0, -14), 10, Vector2.ZERO, 210.0, 200.0, [PEARL[0], ULT[1], PEARL[2]])
		hit.light(p, 170.0, LIGHT, 0.3)
	e.erase("izu_pops")
	var a: int = act_of(e)
	if a != int(e.get("cr_act", a)):
		e["cr_act"] = a
		var f: Vector2 = ft(e)
		for i in 5 + a:   # 过幕：花结在四周的水面上一朵接一朵张开，光从里头流进她头顶那一朵
			var h: int = h2(id + a, i)
			var q: Vector2 = gp(f, 100.0 + float(h % 56), TAU * (float(i) + float(h / 56 % 60) / 100.0) / float(5 + a))
			blooms.append({"p": q, "t0": now + 0.03 * float(h % 5), "out": now + 1.1 + 0.05 * float(h % 6), "k": 0.0, "open": 0.42})
			spray(q + Vector2(0, 6), now + 0.03 * float(h % 5))
			flow(q, e, now + 0.45, 8, 0.6)
		stars.append([f, now, id + a, 210.0, 1.6])
		_ripple(f, 260.0, now, id + a, 0.44)
		clod(f, 20, Vector2.ZERO, 340.0, 300.0, [ULT[0], ULT[1], ULT[3]])
		hit.light(f, 460.0, LIGHT, 0.6)
		_strike(e, Vector2.ZERO, now, 4.0)
	if float(e.get("break_t", 0.0)) > 0.0 and not e.get("cr_brk", false):
		for i in 4:
			foam(ft(e) + Vector2(float(i) * 26.0 - 40.0, 4.0 * float(i % 2)), now + 0.06 * float(i), 1.4)
	e["cr_brk"] = float(e.get("break_t", 0.0)) > 0.0
	var bl = e.get("izu_blink")
	if bl is Dictionary and not e.get("cr_dive", false):   # 移根：拔起来，沉进水里
		_splash(e, ft(e), now, 0.9)
		_throw(ft(e), 6, Vector2.ZERO, 200.0, 260.0, "chip")
	e["cr_dive"] = bl is Dictionary
	body_feel(e, now, _left(e), now - hit_t if kick_id == id else INF)


## 离出手还有几秒（压低、发抖）
func _left(e: Dictionary) -> float:
	var left := INF
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and str(t.get("cr_own", "")) in ["share", "shock", "stars", "river", "tide", "bell"]:
			left = minf(left, float(t.dur) - float(t.t))
	return left


## 倒下：学来的星从伞里散出去，枝根一根根缩回水里；身子躺一会儿，沉下去，最后水面上留一朵花结
func _gone(e: Dictionary, now: float) -> void:
	for q in corals:
		q.out = minf(float(q.out), now + 0.8 + float(h2(int(q.p.x), 9) % 100) / 100.0)
	kids.clear()
	if not pool.is_empty():
		pool["off"] = true
	if not e.get("dead", false):
		return
	var f: Vector2 = ft(e)
	_splash(e, f, now, 1.0)
	_throw(f + Vector2(0, -47), 14, Vector2.ZERO, 280.0, 330.0, "chip")
	for i in 22:
		var h: int = h2(int(e.id), i)
		clod(bell(e) + Vector2(float(h % 71) - 35.0, float(h / 91 % 39) - 16.0), 1, Vector2.from_angle(float(h / 90 % 628) / 100.0), 320.0, 330.0, [PEARL[0], PEARL[1], PEARL[2]])
	hit.light(bell(e), 520.0, LIGHT, 0.9)
	for q in g.fx:
		if str(q.get("name", "")) == "e_izu_death" and not q.has("sink"):
			var lie: float = float(q.max) + 0.6
			q["sink"] = [lie, 2.5, 6.0, 120.0]   # 整只连伞冠一起沉完，不留半个伞突然没了
			q.max = lie + 2.5
			q.life = float(q.life) + 3.1
			q.erase("shatter")
			for i in 8:
				var h: int = h2(int(e.id), i + 40)
				spray(f + Vector2((float(i) - 3.5) * 30.0 + float(h % 15) - 7.0, -6.0 + float(h / 15 % 8)), now + lie + 0.1 + 0.2 * float((i * 3) % 8))
				foam(f + Vector2((float(i) - 3.5) * 26.0, 8.0 + float(h / 13 % 12)), now + lie + 0.3 + 0.2 * float((i * 5) % 8), 1.3)
			blooms.append({"p": f + Vector2(0, -4), "t0": now + lie + 2.1, "out": now + lie + 4.8, "k": 0.7})
	shake(4.0)

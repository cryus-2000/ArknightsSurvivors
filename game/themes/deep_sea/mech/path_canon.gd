extends "res://scripts/render/canon/canon_sea.gd"
## 塑路者的画面（照原作改，docs/448 §23）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里它替大群探路：把自己的影子（分形）撒到每条岔路上，走错的那些死掉，走通的那条就成了路；头上一丛白骨刺，身子是黑蓝色的须根，关节和须梢发蓝光（PRTS）。
## 所以全场只有四样料：黑蓝的须根、头上那种白骨刺、它自己的黑影、蓝光。
## 每一样都有来路：生路是它背上的须根扎进地里往外长；骨刺只有「震地」用，从裂开的地里顶上来再缩回去（docs/453 §3.3：每只最多一招尖刺）；分形从裂缝里爬出来，走回来就散成一串黑屑和蓝光流回去；弹是分形的头，从根节里、裂缝里钻出来。
## 认预警靠 act（_kind），认完打上 cr_own；旧画法（boss_beam 的生路线、telegraph 的结算特效、world 的护盾圈）看 BossPose.pathc 让开。
## 小件烘在 fx/path/canon.png（tools/path_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const BossPose = preload("res://scripts/render/boss_pose.gd")
const PATH := "res://themes/deep_sea/fx/path/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 32, 4],
	"swell": [0, 32, 60, 30, 4],
	"foam": [240, 32, 34, 18, 5],
	"mote": [410, 32, 9, 9, 4],
	"chip": [410, 41, 10, 10, 6],
	"slab": [470, 32, 18, 14, 6],
	"spray": [0, 62, 58, 54, 4],
	"knot": [232, 62, 48, 46, 4],
	"furrow": [0, 116, 160, 24, 2],
	"vine": [320, 116, 160, 24, 2],
	"arm": [0, 140, 160, 16, 2],
	"limb": [0, 156, 80, 9, 4],
	"briar": [320, 140, 160, 34, 2],
	"spike": [0, 174, 46, 66, 6],
}
const FOOT := {"spike": Vector2(23, 59), "knot": Vector2(24, 35)}

const INK := Color8(7, 9, 20)
const SEA7 := [Color8(232, 242, 255), Color8(176, 202, 246), Color8(112, 150, 222), Color8(62, 92, 166), Color8(38, 58, 116), Color8(22, 34, 76), Color8(12, 18, 46)]
const BONE := [Color8(255, 250, 244), Color8(241, 226, 216), Color8(205, 184, 176), Color8(150, 128, 130), Color8(92, 78, 94)]
const NAVY := [Color8(98, 118, 170), Color8(62, 76, 118), Color8(40, 50, 82), Color8(24, 30, 52)]
const BLUE := [Color8(206, 224, 255), Color8(124, 166, 255), Color8(74, 116, 230), Color8(44, 72, 168)]
const ROCK := [Color8(118, 130, 146), Color8(78, 90, 108), Color8(50, 58, 78), Color8(28, 32, 48)]
const DARK := [Color8(9, 13, 32), Color8(24, 36, 84), Color8(74, 116, 230)]
const LIGHT := Color(0.42, 0.58, 1.0)
const LAY := 0.55         # 一条路长出来要多久（同旧画法）
const WITHER := 1.15      # 撤掉的路：先灰掉，再一截截缩回去
const VHW := 24.0         # 须根那格的半宽（世界像素）
const REACH := 130.0      # 岔路最多看得见这么长
const LIMB := 0.9         # 走过的岔路留多久

var spikes: Array = []     # 从地里顶出来的骨刺 {p, t0, i, f, hold, s}
var cracks: Array = []     # 弹钻出来的那道小裂口 {p, a, t0, dur, sd}
var furrows: Array = []    # 冲过去犁开的沟 {q: 折线, t0, sd}
var outs: Array = []       # 正在缩回去的路 {pts, cut, i, inward, t0, len}
var rings: Array = []      # 订正的刃环打出来那一下 {p, r, ga, gh, t0, sd}
var shades: Array = []     # 留下的黑影 [点, 几时, 哪一帧, 翻不翻, 几秒]
var crawls: Array = []     # 过幕时从裂缝里爬出来的分形 {p, t0, i, f, e}：爬上来、站一下，散成黑屑和蓝光流回它身上
var whips: Array = []      # 订正合拢时从那一圈往里抽的断根 {q: 折线, L, t0}
var flows: Array = []      # 流回它身上的黑屑和蓝光 {a, e, t0, dur, n, sd}
var limbs := {}            # 弹编号 → {o, p, b, sd}：错误路线、分形塑路身后那条岔路
var dead_limbs: Array = [] # 断掉的岔路 {o, p, t1, sd}
var known := {}
var rushes := {}           # 哪一只 → {t0, last, n, q}
var hit_t := -9.0
var kick_id := -1


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"chip": true}
	hot = [BLUE[0], BLUE[1], BLUE[2]]
	boomy = false
	sea = SEA7
	CREEP = Color(SEA7[5], 0.8)


static func on() -> bool:
	return BossPose.Bal.v("boss/path_canon", 1.0) > 0.0


func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.2, 1.2, 1.25), SEA7[0], SEA7[1], SEA7[3], SEA7[5]]


func busy() -> bool:
	return not (spikes.is_empty() and crawls.is_empty() and whips.is_empty() and cracks.is_empty() and furrows.is_empty() and outs.is_empty() and rings.is_empty() and shades.is_empty() and flows.is_empty() and limbs.is_empty() and dead_limbs.is_empty()
		and known.is_empty() and foams.is_empty() and sprays.is_empty() and swells.is_empty() and waves.is_empty() and chunks.is_empty() and stars.is_empty() and not hit.busy())


static func ft(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, 30.0)


## 头上那丛骨刺
static func brow(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, -65.0)


static func p2(e: Dictionary) -> bool:
	return int(e.get("gates_passed", 0)) >= 1


static func _mine(o) -> bool:
	return o is Dictionary and str(o.get("type", "")) == "path" and BossPose.pathc(o)


static func _kind(t: Dictionary) -> String:
	match str(t.get("act", "")):
		"dash": return "dash"
		"slam": return "slam"
		"spin_ring": return "ring"
	return ""


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的它
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()
	vr = w.view_rect(0.0)
	own = ft(es[0]) if not es.is_empty() else Vector2.INF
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
	_eggs(now)
	_furrows(w, now)
	_foams(now)
	for e in es:
		_pool(w, e, now)
	_ways(w, es, now)
	for e in es:
		_exits(w, e, now)
	_cracks(w, now)
	_warns(w, now)


func mid(w, es: Array, now: float) -> void:
	w.tb_flush()
	stars_draw(w, now, DARK)
	_waves(w, now)
	_branches(w, now)
	for e in es:
		_rush(w, e, now)
	w.tb_flush()
	_shades(now)
	_crawls(now)
	_swells(now)
	for e in es:
		_knots(w, e, now)
	_out_knots(now)
	_rings(w, now)
	_whips(now)
	_spikes(now)
	_sprays(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for e in es:
		var r = rushes.get(int(e.id))
		if r is Dictionary and r.has("tip"):
			_tipglint(w, r.tip, float(r.a), 0.72, now)
	w.tb_flush()
	_flows(now)
	for e in es:
		_glow(w, e, now)
	w.tb_flush()


## ==== 小件 ====
func spike(p: Vector2, now: float, hold := 0.36, i := -1, fl := -1) -> void:
	_sd += 1
	var h: int = h2(_sd, 3)
	spikes.append({"p": p, "t0": now, "i": h % 4 if i < 0 else i, "f": h / 4 % 2 == 0 if fl < 0 else fl == 1, "hold": hold + float(h / 8 % 18) / 100.0})


## 骨刺：两帧顶到头（顶过头再落回来一点），撑一会儿，缩回地里
func _spikes(now: float) -> void:
	spikes = spikes.filter(func(q): return now - float(q.t0) < 0.32 + float(q.hold))
	for q in spikes:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 150.0):
			continue
		if not q.has("up"):
			q["up"] = true
			clod(q.p, 3, Vector2.ZERO, 150.0, 210.0, [ROCK[0], ROCK[1], ROCK[2]])
			if h2(int(q.p.x), 3) % 3 == 0:
				_throw(q.p, 1, Vector2.ZERO, 120.0, 210.0, "slab")
		var H: float = 45.0
		var up: float = minf(1.0, u / 0.05)
		var dn: float = u - 0.05 - float(q.hold)
		if dn > 0.0:
			up = 1.0 - pow(dn / 0.27, 1.7)
		var p: Vector2 = q.p
		if u > 0.05 and u < 0.16:
			p.y -= PX * roundf(2.6 * sin((u - 0.05) / 0.11 * PI))
		stand("spike", q.i, p, FOOT.spike, Color(1.2, 1.2, 1.2) if u < 0.1 else lit(p), q.f, roundf(H * (1.0 - up)))


## 黑影：它冲过去、折角、分形散掉时在原地留下的那一个，往下沉着淡掉
func _shades(now: float) -> void:
	shades = shades.filter(func(q): return now - float(q[1]) < float(q[4]))
	if shades.is_empty():
		return
	var tn: Texture2D = g.world._lazy_tex("e_syboy_charge")
	if tn == null:
		return
	var n: int = 10
	for q in shades:
		var u: float = (now - float(q[1])) / float(q[4])
		var fw: float = float(tn.get_width()) / float(n)
		var fh: float = float(tn.get_height())
		var c: float = floorf(fh * 0.7 * u * u)   # 从脚往下沉
		var dst := Rect2(snap((q[0] as Vector2) + Vector2(-fw, -fh * PX + 14.0 + c * PX)), Vector2(fw, fh - c) * PX)
		if q[3]:
			dst.size.x = -dst.size.x
		g.wcv.draw_texture_rect_region(tn, dst, Rect2(fw * float(q[2]), 0, fw, fh - c), Color(0.24, 0.3, 0.62, 0.85 * (1.0 - u * u)))


## 过幕：四面的地裂开，分形从缝里爬出来，站一下，再散成一串光流回它身上
const CRAWL := 0.34
const CRAWL_T := 0.95

func _crawls(now: float) -> void:
	crawls = crawls.filter(func(q): return now - float(q.t0) < CRAWL_T)
	if crawls.is_empty():
		return
	var tn: Texture2D = g.world._lazy_tex("e_syboy_charge")
	if tn == null:
		return
	var fw: float = float(tn.get_width()) / 10.0
	var fh: float = float(tn.get_height())
	for q in crawls:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 110.0):
			continue
		var up: float = ease_out(u / CRAWL)
		if not q.has("up"):
			q["up"] = true
			clod(q.p, 5, Vector2.ZERO, 150.0, 220.0, [ROCK[0], ROCK[1], ROCK[2]])
			_throw(q.p, 2, Vector2.ZERO, 130.0, 220.0, "slab")
		if u > CRAWL_T - 0.34 and not q.has("go"):
			q["go"] = true
			flow(q.p, q.e, now, 9, 0.42)
		var out: float = clampf((u - CRAWL_T + 0.3) / 0.3, 0.0, 1.0)
		var c: float = floorf(fh * (0.72 * (1.0 - up) + 0.7 * out * out))
		var j: float = PX * float(int(now * 30.0 + (q.p as Vector2).x) % 2) if u < CRAWL else 0.0
		var dst := Rect2(snap((q.p as Vector2) + Vector2(-fw + j, -fh * PX + 14.0 + c * PX)), Vector2(fw, fh - c) * PX)
		if q.f:
			dst.size.x = -dst.size.x
		g.wcv.draw_texture_rect_region(tn, dst, Rect2(fw * float(q.i), 0, fw, fh - c), Color(0.34, 0.42, 0.86, 1.0 - 0.8 * out))


## 断根往里抽：一帧甩到头，绷一下，顺着原路抽回圈上
func _whips(now: float) -> void:
	whips = whips.filter(func(q): return now - float(q.t0) < 0.42)
	for q in whips:
		var u: float = now - float(q.t0)
		if u >= 0.0:
			_lash("arm", 0, q.q, float(q.L), ease_out(u / 0.06) if u < 0.16 else 1.0 - pow((u - 0.16) / 0.26, 1.5), 13.0, Color(1.35, 1.35, 1.35) if u < 0.07 else Color.WHITE)


## 一串黑屑和蓝光：从 a 贴着地流回它脚下，再顺着身子往上走
func flow(a: Vector2, e: Dictionary, now: float, n: int, dur := 0.5) -> void:
	_sd += 1
	flows.append({"a": a, "e": e, "t0": now, "dur": dur, "n": n, "sd": _sd})


func _flows(now: float) -> void:
	flows = flows.filter(func(q): return now - float(q.t0) < float(q.dur) + 0.45)
	for q in flows:
		var b: Vector2 = ft(q.e)
		for i in int(q.n):
			var h: int = h2(int(q.sd), i)
			var u: float = (now - float(q.t0) - float(h % 40) / 100.0) / (float(q.dur) * (0.8 + float(h / 40 % 30) / 100.0))
			if u <= 0.0 or u >= 1.0:
				continue
			var x: float = u * u * (3.0 - 2.0 * u)
			var p: Vector2 = (q.a as Vector2).lerp(b + Vector2(float(h / 90 % 41) - 20.0, -70.0 * maxf(0.0, u - 0.7) / 0.3), x)
			p += Vector2(sin(u * 9.0 + float(h % 7)) * 7.0, -(8.0 + float(h / 60 % 16)) * sin(x * PI))
			if h % 5 < 3:
				var s: float = PX * float(1 + h / 7 % 3)
				p = snap(p)
				g.wcv.draw_rect(Rect2(p - Vector2(PX, PX), Vector2(s + PX * 2.0, s + PX * 2.0)), INK)
				g.wcv.draw_rect(Rect2(p, Vector2(s, s)), NAVY[h / 11 % 3])
			else:
				mid_at("mote", 1 + h / 7 % 3, p, glow)


## 弹要从哪儿钻出来：地上先裂开一道小口，里头透蓝光，钻出来就合上
func egg(p: Vector2, a: float, now: float, dur: float) -> void:
	_sd += 1
	cracks.append({"p": p, "a": a, "t0": now, "dur": dur, "sd": _sd})


func _cracks(w, now: float) -> void:
	cracks = cracks.filter(func(q): return now - float(q.t0) < float(q.dur) + 0.35)
	if not cracks.is_empty():
		calm(w, "cracks", cracks.size(), now, _cracks_in)
	w.tb_flush()


func _cracks_in(w, now: float) -> void:
	for q in cracks:
		var u: float = now - float(q.t0)
		if not seen(q.p, 40.0):
			continue
		var k: float = clampf(u / maxf(0.05, float(q.dur)), 0.0, 1.0)
		var al: float = clampf((float(q.dur) + 0.35 - u) / 0.3, 0.0, 1.0)
		var h: int = h2(int(q.sd), 1)
		for i in 3:
			var h1: int = h2(int(q.sd), i + 4)
			var a: float = float(q.a) + PI * 0.5 + [0.0, PI, 1.2][i] + float(h1 % 50) / 100.0 - 0.25
			var L: float = (13.0 + float(h1 / 50 % 12)) * ease_out(k) * (1.0 if i < 2 else 0.6)
			var d := Vector2(cos(a), sin(a) * g.combat.GROUND_Y)
			var nv := Vector2(0, 1) * (3.0 + float(h % 2))
			var c: Vector2 = q.p
			w.tb_quad(c - nv, c + d * L * 0.5 - nv * 0.8 + Vector2(0, 2), c + d * L, c + nv, Color(INK, 0.9 * al))
			w.tb_quad(c - nv * 0.4, c + d * L * 0.5 - nv * 0.2 + Vector2(0, 2), c + d * L * 0.8, c + nv * 0.4, Color(BLUE[1] if k > 0.6 else BLUE[2], al))


## 冲过去犁开的沟：头半秒沟底还亮着，之后灭掉，从尾巴起合上
func _furrows(w, now: float) -> void:
	furrows = furrows.filter(func(q): return now - float(q.t1) < 1.7)
	if furrows.is_empty():
		return
	w.tb_flush()
	var sig: Array = [int(now * 30.0), furrows.size(), (furrows[-1].q as PackedVector2Array).size()]
	if sig == _fw_sig:   # 每秒重算 30 次
		bat_draw(_fw_b)
		return
	_fw_sig = sig
	bat_open()
	for q in furrows:
		var u: float = now - float(q.t1)
		var p: PackedVector2Array = q.q
		if p.size() < 2:
			continue
		var n: int = p.size()
		var f0: int = int(clampf((u - 1.0) / 0.7, 0.0, 1.0) * float(n - 1))
		for i in range(f0, n - 1):
			if not seen(p[i], 60.0):
				continue
			var e0: float = clampf(minf(float(i - f0) + 0.5, float(n - 1 - i)) / 2.0, 0.25, 1.0)
			var e1: float = clampf(minf(float(i + 1 - f0) + 0.5, float(n - 2 - i)) / 2.0, 0.25, 1.0)
			var x0: float = fposmod(float(i) * 26.0 / 320.0, 1.0)
			_seg(p[i], p[i + 1], x0, minf(1.0, x0 + 26.0 / 320.0), "furrow", 0 if u < 0.3 + 0.05 * float(i % 4) else 1, 22.0 * e0, Color(1, 1, 1, 0.95), 22.0 * e1)
	_fw_b = bat_shut()
	bat_draw(_fw_b)


var _fw_sig: Array = []
var _fw_b: Array = []


## ==== 生路 ====
## 一条路的中线：折线拐角磨圆，带一点弯，路标原地不动。[点, 每点走了多远, 路标在第几点]
func _line(pts: Array, sd: int) -> Array:
	var q := PackedVector2Array()
	var run := PackedFloat32Array()
	var at := []
	var L := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var a0: Vector2 = pts[maxi(0, i - 1)]
		var b1: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		var n: int = maxi(3, roundi(a.distance_to(b) / 18.0))
		at.append(q.size())
		var nv: Vector2 = (b - a).normalized().orthogonal()
		var h: int = h2(sd, i)
		for z in n:
			var f: float = float(z) / float(n)
			var m: Vector2 = a.lerp(b, f)
			var c: Vector2 = a.cubic_interpolate(b, a0, b1, f)
			m = m.lerp(c, 0.7) + nv * sin(f * PI) * (9.0 if h % 2 else -9.0) + nv * sin(f * TAU * 1.5 + float(h % 6)) * 4.0 * sin(f * PI)
			if not q.is_empty():
				L += q[-1].distance_to(m)
			q.append(m)
			run.append(L)
	at.append(q.size())
	L += q[-1].distance_to(pts[-1])
	q.append(pts[-1])
	run.append(L)
	var hid := {}   # 贴着场边铺的路，几个节会挤在一起：离上一个不到 46 就不画（照样踩得断）
	var kp: Vector2 = pts[0]
	for j in range(1, pts.size()):
		if (pts[j] as Vector2).distance_to(kp) < 46.0 and j > 1:
			hid[j] = true
		else:
			kp = pts[j]
	return [q, run, at, L, hid]


func _of(p: Dictionary) -> Array:
	var k = p.get("cr_l")
	if k == null or not is_same(p.pts, p.cr_p):
		_sd += 1
		for z in ["cr_k", "cr_gn", "cr_op", "cr_ct", "cr_hot"]:   # 改道重铺：从头再长一遍
			p.erase(z)
		p["cr_p"] = p.pts
		p["cr_l"] = _line(p.pts, _sd * 13)
	return p.cr_l


## 贴一截须根：x0–x1 = 露出来的那一段（像素，从它那头量）；kind 0 活着、1 断了。每 320 像素换一格贴图，一条攒成一批
func _vine(L: Array, x0: float, x1: float, kind: int, k: float, al: float, tip0 := false) -> void:
	var q: PackedVector2Array = L[0]
	var run: PackedFloat32Array = L[1]
	var n: int = q.size()
	for i in n - 1:
		var a: float = run[i]
		var b: float = run[i + 1]
		if b <= x0 or a >= x1 or not (_keep or seen(q[i], 60.0) or seen(q[i + 1], 60.0)):
			continue
		var f0: float = clampf((x0 - a) / maxf(0.1, b - a), 0.0, 1.0)
		var f1: float = clampf((x1 - a) / maxf(0.1, b - a), 0.0, 1.0)
		var r0: float = lerpf(a, b, f0)
		var r1: float = lerpf(a, b, f1)
		var hw0: float = VHW * k * lerpf(1.0, 0.72, r0 / float(L[3])) * clampf((x1 - r0) / 46.0 + 0.12, 0.0, 1.0)
		var hw1: float = VHW * k * lerpf(1.0, 0.72, r1 / float(L[3])) * clampf((x1 - r1) / 46.0 + 0.12, 0.0, 1.0)
		if tip0:
			hw0 *= clampf((r0 - x0) / 46.0 + 0.12, 0.0, 1.0)
			hw1 *= clampf((r1 - x0) / 46.0 + 0.12, 0.0, 1.0)
		var u0: float = fposmod(r0, 320.0) / 320.0
		_seg(q[i].lerp(q[i + 1], f0), q[i].lerp(q[i + 1], f1), u0, minf(1.0, u0 + (r1 - r0) / 320.0), "vine", kind, hw0, Color(1, 1, 1, al), hw1)


static func _at(L: Array, x: float) -> Vector2:
	var q: PackedVector2Array = L[0]
	var run: PackedFloat32Array = L[1]
	var i: int = run.bsearch(x)
	if i <= 0:
		return q[0]
	if i >= q.size():
		return q[-1]
	return q[i - 1].lerp(q[i], (x - run[i - 1]) / maxf(0.1, run[i] - run[i - 1]))


## 所有的路：活着的往外长、亮着；断了的灰掉；撤掉的一截截缩回它脚下
func _ways(w, es: Array, now: float) -> void:
	for e in es:
		for q in e.get("paths_out", []):
			if not q.has("cr_o"):
				q["cr_o"] = true
				var o: Dictionary = q.p
				var L: Array = _line(o.pts, 1)
				for z in known_lines:
					if z[0][0] == o.pts[0] and z[0][-1] == o.pts[-1] and z[0].size() == o.pts.size():
						L = z[1]
				outs.append({"l": L, "cut": o.cut, "i": o.cut_i, "t0": now})
	outs = outs.filter(func(q): return now - float(q.t0) < WITHER)
	known_lines.clear()
	var still: bool = outs.is_empty()   # 全都长定了、没有在缩的：网格算一次，之后原样再交
	var sig: Array = []
	for e in es:
		for p in e.get("paths", []):
			still = still and now - float(p.get("born", -9.0)) >= LAY
			sig.append([_of(p)[0][-1], p.pts.size(), p.cut])
	if not still:   # 正在长、正在缩：每秒重算 30 次
		sig.append([int(now * 30.0), outs.size()])
	var same: bool = not _way_b.is_empty() and sig == _way_sig
	_keep = still
	if not same:
		bat_open()
	var pulse: Array = []
	for q in outs:
		var u: float = now - float(q.t0)
		var x1: float = float(q.l[3]) * (1.0 - pow(clampf((u - 0.35) / (WITHER - 0.35), 0.0, 1.0), 1.4))
		if x1 > 6.0 and not same:
			_vine(q.l, 0.0, x1, 1 if q.cut or u > 0.12 else 0, 1.0, 1.0)
	for e in es:
		for p in e.get("paths", []):
			var L: Array = _of(p)
			known_lines.append([p.pts, L])
			var k: float = clampf((now - float(p.get("born", -9.0))) / LAY, 0.0, 1.0)
			var x1: float = float(L[3]) * ease_out(k)
			if k < 1.0:
				_grow_fx(p, L, x1, now)
			if not same:
				_vine(L, 0.0, x1, 1 if p.cut else 0, 1.0, 1.0)
			if not p.cut:
				pulse.append([L, x1, p.inward, p])
	if not same:
		_way_b = bat_shut()
		_way_sig = sig
	bat_draw(_way_b)
	for q in pulse:   # 蓝光顺着根走：一幕往外探，二幕往回送
		var L: Array = q[0]
		var T: float = float(L[3])
		for i in int(T / 88.0):
			var h: int = h2(i, 71)
			var x: float = fposmod((now * (150.0 + float(h % 30)) + float(i) * 88.0 + float(h % 40)) * (-1.0 if q[2] else 1.0), T)
			if x > q[1]:
				continue
			var c: Vector2 = _at(L, x) + Vector2(0, -3)
			if seen(c, 20.0):
				mid_at("mote", 1 + h / 40 % 2, c, glow)
				mid_at("mote", 3, _at(L, clampf(x + (14.0 if q[2] else -14.0), 0.0, T)) + Vector2(0, -3), Color(glow, 0.7))
		if q[3].get("cr_hot", -9.0) > now - 0.5:   # 它在用这条路：一道亮的从它脚下冲出去
			var x: float = T * (now - float(q[3].cr_hot)) / 0.35
			for z in 5:
				if x - 11.0 * z > 0.0 and x - 11.0 * z < T:
					mid_at("mote", mini(3, z), _at(L, x - 11.0 * z) + Vector2(0, -4), glow)

var known_lines: Array = []
var _keep := false
var _way_b: Array = []
var _way_sig: Array = []


## 根往外钻的那一头：顶着石块往前拱
func _grow_fx(p: Dictionary, L: Array, x: float, now: float) -> void:
	var n: int = int(x / 34.0)
	if n == int(p.get("cr_gn", -1)):
		return
	p["cr_gn"] = n
	var c: Vector2 = _at(L, x)
	var d: Vector2 = (c - _at(L, x - 20.0)).normalized()
	clod(c, 3, d, 110.0, 170.0, [ROCK[0], ROCK[1], ROCK[2]])
	if n % 2 == 0:
		_throw(c, 1, d, 90.0, 180.0, "slab" if n % 4 == 0 else "chip")
	hit.light(c, 60.0, LIGHT, 0.16)


## 路标 = 根上长出来的节。金圈 = 从这儿踩过去就断
var _node_t: Array = []
func _knots(w, e: Dictionary, now: float) -> void:
	for p in e.get("paths", []):
		if p.cut:
			continue
		for k in p.get("cr_k", {}):
			var u: float = clampf((now - float(p.cr_k[k]) - 0.2) / 0.25, 0.0, 1.0)
			var c: Vector2 = p.pts[k]
			if u > 0.0 and seen(c, 60.0):   # 踩进这一圈，路就断
				var a: float = 0.5 + 0.5 * sin(now * 4.0 + c.x * 0.02)
				if u >= 1.0 and _node_t.size() == 2:   # 长定了的圈都一样大：外形算一次，挪过去
					w.tb_solid(_node_t[0], c, Color(0.02, 0.02, 0.05, 0.5))
					w.tb_solid(_node_t[1], c, Color(GOLD, 0.6 + 0.35 * a))
					continue
				var q: PackedVector2Array = disc(c + Vector2(0, 2), (BossPose.Bal.v("boss/path_node_r", 24.0) + 6.0) * ease_out(u), 5)
				var m: int = w.tb_mark()
				w.tb_lines(q, Color(0.02, 0.02, 0.05, 0.5), 7.0, true)
				var m1: int = w.tb_mark()
				w.tb_lines(q, Color(GOLD, 0.6 + 0.35 * a), 3.0, true)
				if u >= 1.0:
					var all: PackedVector2Array = Transform2D(0.0, -c) * w.tb_cut(m)
					_node_t = [all.slice(0, m1 - m), all.slice(m1 - m)]
	w.tb_flush()
	for p in e.get("paths", []):
		var L: Array = _of(p)
		var x1: float = float(L[3]) * ease_out(clampf((now - float(p.get("born", -9.0))) / LAY, 0.0, 1.0))
		for k in range(1, p.pts.size()):
			var c: Vector2 = p.pts[k]
			if L[1][L[2][k]] > x1 + 1.0 or L[4].has(k) or not seen(c, 80.0):
				continue
			var ks: Dictionary = p.get("cr_k", {})
			if not ks.has(k):
				ks[k] = now
				p["cr_k"] = ks
				clod(c, 5, Vector2.ZERO, 130.0, 200.0, [ROCK[0], ROCK[1], ROCK[2]])
			var u: float = now - float(ks[k])
			var i: int = 0 if u < 0.16 else 1
			var brk: bool = p.cut and k == int(p.get("cut_i", -1))
			if p.cut:
				i = 3
			elif float(p.get("cr_op", {}).get(k, -9.0)) > now:   # 张开：弹要从这儿出来
				i = 2
			var pop: float = roundf(30.0 * (1.0 - ease_out(u / 0.2)))
			var q: Vector2 = c + Vector2(0, 6)
			if brk and now - float(p.get("cr_ct", -9.0)) < 0.12:
				q.x += PX * float(int(now * 60.0) % 2)
			stand("knot", i, q, FOOT.knot, lit(c), k % 2 == 0, pop)


func _out_knots(now: float) -> void:
	for q in outs:
		var u: float = now - float(q.t0)
		var x1: float = float(q.l[3]) * (1.0 - pow(clampf((u - 0.35) / (WITHER - 0.35), 0.0, 1.0), 1.4))
		var at: Array = q.l[2]
		for k in range(1, at.size()):
			var x: float = q.l[1][at[k]]
			var dn: float = clampf((x - x1) / 60.0, 0.0, 1.0)
			if dn >= 1.0:
				continue
			var c: Vector2 = q.l[0][at[k]]
			if seen(c, 80.0) and not q.l[4].has(k):
				stand("knot", 3 if q.cut else 0, c + Vector2(0, 6), FOOT.knot, lit(c), k % 2 == 0, roundf(36.0 * dn))


## ==== 岔路：错误路线、分形塑路的弹身后那条蓝线 ====
func _eggs(now: float) -> void:
	if int(now * 30.0) == _egg_t and g.ebullets.size() == _egg_n:   # 每秒认 30 次；弹数变了马上认
		return
	_egg_t = int(now * 30.0)
	_egg_n = g.ebullets.size()
	var live := {}
	for b in g.ebullets:
		if b.life <= 0.0 or b.get("src_type", "") != "path" or not b.get("mc", false):
			continue
		if not b.has("cr_id"):
			b["cr_id"] = _nid()
		var id: int = b.cr_id
		if not b.has("cr_o"):
			b["cr_o"] = b.pos
			if float(b.get("hold", 0.0)) > 0.0:
				egg(b.pos, (b.v0 as Vector2).angle(), now, float(b.hold))
		if str(b.get("tag", "")) == "limb":
			live[id] = true
			if not limbs.has(id):
				limbs[id] = {"o": b.cr_o, "b": b, "sd": id}
	for id in limbs.keys():
		if not live.has(id):
			var q: Dictionary = limbs[id]
			var sp = q.b.get("split")
			dead_limbs.append({"o": q.o, "p": q.b.pos, "t1": now, "sd": id, "x": not (sp is Dictionary and float(q.b.age) >= float(sp.t) - 0.05)})
			limbs.erase(id)
	dead_limbs = dead_limbs.filter(func(q): return now - float(q.t1) < LIMB)

var _egg_t := -1
var _egg_n := -1
var _ids := 0
func _nid() -> int:
	_ids += 1
	return _ids


func _branches(w, now: float) -> void:
	if limbs.is_empty() and dead_limbs.is_empty():
		return
	var tk: int = int(now * 30.0) * 256 + limbs.size() * 7 + dead_limbs.size()
	if tk != _lb_t:   # 每秒重算 30 次，中间的帧照上一次的再交一遍
		_lb_t = tk
		_lb_p = PackedVector2Array()
		_lb_u = PackedVector2Array()
		_lb_c = PackedColorArray()
		for id in limbs:
			var q: Dictionary = limbs[id]
			_limb(q.o, q.b.pos, int(q.sd), 1.0)
		for q in dead_limbs:
			_limb(q.o, q.p, int(q.sd), 1.0 - (now - float(q.t1)) / LIMB)
	var n: int = _lb_p.size() / (LSEG * 2 + 2)
	if n > 0:   # 所有岔路一次交上去；三角形的编号只和条数有关，不重算
		while _lb_i.size() < n * LSEG * 6:
			var at: int = _lb_i.size() / (LSEG * 6) * (LSEG * 2 + 2)
			for z in LSEG:
				_lb_i.append_array([at + z * 2, at + z * 2 + 1, at + z * 2 + 2, at + z * 2 + 1, at + z * 2 + 3, at + z * 2 + 2])
		RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), _lb_i.slice(0, n * LSEG * 6), _lb_p, _lb_c, _lb_u, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())
	for q in dead_limbs:
		if q.x and seen(q.p, 20.0):   # 没再分出去 = 死路：打个小叉，跟着灭
			var c: Vector2 = snap(q.p)
			var al: float = clampf((LIMB - now + float(q.t1)) / 0.35, 0.0, 1.0)
			for s in [1.0, -1.0]:
				w.tb_quad(c + Vector2(-7, -5 * s - 1), c + Vector2(-5, -5 * s - 2), c + Vector2(7, 5 * s + 1), c + Vector2(5, 5 * s + 2), Color(BLUE[1], al))


const LSEG := 4   # 一条岔路分几节
var _lb_t := -1
var _lb_p := PackedVector2Array()
var _lb_u := PackedVector2Array()
var _lb_c := PackedColorArray()
var _lb_i := PackedInt32Array()

## 一条岔路：细的暗根，里头一线蓝光（贴图 limb）；走错的（弹没了）从尾巴往头上灭
func _limb(a: Vector2, b: Vector2, sd: int, k: float) -> void:
	var L: float = a.distance_to(b)
	if L < 14.0 or not (seen(a, 80.0) or seen(b, 80.0)):
		return
	var d: Vector2 = (b - a) / L
	var nv := d.orthogonal()
	var x0: float = maxf(0.0, L - REACH)   # 只留弹身后这一截，尾巴越来越细：拖得太长就成激光了
	x0 = lerpf(L, x0, k)
	var c: Array = CELLS["limb"]
	var tw: float = tx.get_width()
	var th: float = tx.get_height()
	var u0: float = float(c[0]) + float(c[2]) * float(sd % 3 if k > 0.7 else 3) + 0.5
	var v0: float = float(c[1]) / th
	var v1: float = float(c[1] + c[3]) / th
	var ph: float = float(sd % 63) * 0.1
	var hw: Vector2 = nv * float(c[3])
	var col := Color(1, 1, 1, minf(1.0, k * 2.5))
	for i in LSEG + 1:
		var f: float = float(i) / float(LSEG)
		var x: float = lerpf(x0, L, f)   # 弯在地上，不跟着弹走
		var m: Vector2 = a + d * x + nv * (sin(x * 0.062 + ph) * 5.0 * minf(1.0, minf(x, L - x) / 30.0))
		_lb_p.append(m + hw)
		_lb_p.append(m - hw)
		var u: float = (u0 + (float(c[2]) - 1.0) * f) / tw
		_lb_u.append(Vector2(u, v1))
		_lb_u.append(Vector2(u, v0))
		_lb_c.append(col)
		_lb_c.append(col)


## 回流：四面八方的分形往回收，只有活着的路上没有。顺着每条活路打一排金箭头
func _exits(w, e: Dictionary, now: float) -> void:
	var q: Dictionary = e.get("path_gate", {})
	if q.is_empty():
		return
	var u: float = now - float(q.t0)
	if u > 2.6:
		e.erase("path_gate")
		return
	var al: float = clampf(u / 0.2, 0.0, 1.0) * clampf((2.6 - u) / 0.5, 0.0, 1.0)
	var live: Array = e.get("paths", []).filter(func(p): return not p.cut)
	for p in live:
		var L: Array = _of(p)
		for i in int(float(L[3]) / 74.0):
			var x: float = fposmod(74.0 * float(i) + now * 90.0, float(L[3]))
			_chevron(w, _at(L, x) + Vector2(0, -3), (_at(L, x + 8.0) - _at(L, x - 8.0)).angle(), 11.0, Color(GOLD, 0.75 * al * clampf(minf(x, float(L[3]) - x) / 40.0, 0.0, 1.0)))
	if live.is_empty():
		for ga in q.gaps:
			for i in 3:
				var x: float = 130.0 + fposmod(74.0 * float(i) + now * 90.0, 222.0)
				_chevron(w, e.pos + Vector2.from_angle(float(ga)) * x, float(ga), 13.0, Color(GOLD, 0.75 * al * clampf(minf(x - 130.0, 352.0 - x) / 40.0, 0.0, 1.0)))
	w.tb_flush()


## ==== 它脚下 ====
## 一圈须根趴在地上往外伸，跟着它走；二幕更多、更长
var _pool_b := {}
func _pool(w, e: Dictionary, now: float) -> void:
	var f: Vector2 = ft(e)
	if not seen(f, 160.0):
		return
	var n: int = 9 if p2(e) else 6
	var up: float = clampf(float(e.get("age", 9.0)) / 0.6, 0.0, 1.0)
	w.tb_flush()
	var bt: int = int(now * 20.0) * 100 + n
	var c0: Array = _pool_b.get(int(e.id), [])
	if not c0.is_empty() and int(c0[0]) == bt:   # 慢慢扭的：一秒算 20 次，别的帧整块挪过去
		var b: Array = c0[1]
		bat_draw([Transform2D(0.0, f - (c0[2] as Vector2)) * (b[0] as PackedVector2Array), b[1], b[2], b[3]])
		return
	bat_open()
	for i in n:
		var h: int = h2(int(e.id) + 5, i)
		var a: float = TAU * (float(i) + float(h % 60) / 100.0) / float(n) + 0.1 * sin(now * 0.9 + float(h % 9))
		var L: float = (52.0 + float(h / 60 % 34) + (22.0 if p2(e) else 0.0)) * up
		var p0: Vector2 = gp(f, 14.0, a)
		var m: Vector2 = gp(f, L * 0.6, a + 0.18 * sin(now * 1.4 + float(h % 7)))
		var p1: Vector2 = gp(f, L, a + 0.3 * sin(now * 1.1 + float(h % 5)))
		_seg(p0, m, 0.35, 0.68, "arm", h % 2, 11.0, Color(1, 1, 1, 0.95), 9.0)
		_seg(m, p1, 0.68, 1.0, "arm", h % 2, 9.0, Color(1, 1, 1, 0.95), 4.0)
	var bn: Array = bat_shut()
	if _pool_b.size() > 6:
		_pool_b.clear()
	_pool_b[int(e.id)] = [bt, bn, f]
	bat_draw(bn)


## ==== 预警 ====
func _warns(w, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) == "" or not _mine(t.get("owner")):
			continue
		_warn(w, t.owner, t, clampf(float(t.t) / maxf(0.01, float(t.dur)), 0.0, 1.0), int(t.cr_sd), now)
	w.tb_flush()


func _warn(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	match str(t.cr_own):
		"dash":
			var L: float = float(t.len)
			_lane(w, p, a, L, float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, L, 15.0, k)
			var nv := Vector2.from_angle(a).orthogonal()
			for s in [1.0, -1.0]:   # 两条须根先探过去
				_creep(w, p + nv * s * 12.0, a, L * 0.92, k, sd + int(s) + 3, 4.0)
		"slam":
			var r: float = float(t.r)
			_ring_w(w, p, r, k, sd)
			var n: int = 5 + int(r / 45.0)
			for i in n:   # 地从正中往外裂
				var h: int = h2(sd, i)
				_creep(w, p, TAU * (float(i) + float(h % 60) / 100.0) / float(n), r * (0.7 + float(h / 60 % 24) / 100.0), k, sd + i * 7, 5.0)
			w.tb_flush()
			if k > 0.5:   # 骨刺的尖先冒出来：待会儿从哪儿顶上来看得见
				if not t.has("cr_bed"):
					t["cr_bed"] = _bed(t)
				for q in t.cr_bed:
					stand("spike", q[1], q[0], FOOT.spike, lit(q[0]), q[2], roundf(45.0 - 11.0 * ease_out((k - 0.5) / 0.3) - (float(int(now * 28.0 + q[0].x) % 2) if k > 0.78 else 0.0)))
		"ring":
			var r: float = float(t.r)
			var ga: float = float(t.get("gap_ang", 0.0))
			var gh: float = float(t.get("gap_half", 0.7))
			var o := PackedVector2Array([p])
			var n: int = 30
			for i in n + 1:
				o.append(gp(p, r, ga + gh + (TAU - 2.0 * gh) * float(i) / float(n)))
			for i in range(1, n + 1):
				w.tb_quad(p, o[i], o[i + 1], p, _fill(k))
			rim(w, o, k, HARM, COLD)
			w.tb_flush()
			_coil(p, r, ga, gh, ease_out(k * 1.2), 0, 1.0)
			_gate(w, p, r - 6.0, ga, gh, k)


## 断掉的根绕着断口盘上去：从缺口两边往背后合。kind 0 松着、1 勒紧
func _coil(p: Vector2, r: float, ga: float, gh: float, k: float, kind: int, al: float) -> void:
	bat_open()
	var span: float = PI - gh
	var n: int = 11
	for s in [1.0, -1.0]:
		for i in n:
			var f0: float = float(i) / float(n)
			if f0 >= k:
				break
			var f1: float = minf(k, float(i + 1) / float(n))
			var a0: float = ga + s * (gh + span * f0)
			var a1: float = ga + s * (gh + span * f1)
			var h0: float = 30.0 * clampf(f0 * 5.0 + 0.35, 0.0, 1.0)
			var h1: float = 30.0 * clampf(f1 * 5.0 + 0.35, 0.0, 1.0) * (0.4 if f1 >= k and k < 1.0 else 1.0)
			var u0: float = fposmod(f0 * 0.6 + (0.4 if s < 0.0 else 0.0), 1.0)
			var u1: float = minf(1.0, u0 + (f1 - f0) * 0.6)
			var q0: Vector2 = gp(p, r, a0)
			var q1: Vector2 = gp(p, r, a1)
			if s > 0.0:   # 根茬朝里
				_seg(q0, q1, u0, u1, "briar", kind, h0, Color(1, 1, 1, al), h1)
			else:
				_seg(q1, q0, u1, u0, "briar", kind, h1, Color(1, 1, 1, al), h0)
	bat_draw(bat_shut())


## 震地那片骨刺站在哪 [点, 哪一根, 翻不翻]：里头几根大的，外圈一排小的，不排成整齐的圈
static func _bed(t: Dictionary) -> Array:
	var out: Array = []
	var r: float = float(t.r)
	var sd: int = int(t.cr_sd)
	var p: Vector2 = t.pos
	var a: int = 3 if r < 120.0 else 5
	for i in a:
		var h: int = h2(sd, i + 80)
		var an: float = TAU * (float(i) + float(h % 70) / 100.0) / float(a)
		out.append([p + Vector2(cos(an), sin(an) * 0.8) * r * (0.26 + float(h / 70 % 18) / 100.0), h / 7 % 4, h % 2 == 0])
	var b: int = 5 if r < 120.0 else 8
	for i in b:
		var h: int = h2(sd, i + 120)
		var an: float = TAU * (float(i) + float(h % 80) / 100.0) / float(b)
		out.append([p + Vector2(cos(an), sin(an) * 0.8) * r * (0.62 + float(h / 80 % 24) / 100.0), 4 + h / 7 % 2 if h % 3 > 0 else h / 7 % 4, h % 2 == 0])
	out.sort_custom(func(m, n): return m[0].y < n[0].y)
	return out


func _rings(w, now: float) -> void:
	rings = rings.filter(func(q): return now - float(q.t0) < 0.55)
	for q in rings:
		var u: float = now - float(q.t0)
		var r: float = float(q.r) - (10.0 * ease_out(u / 0.08) if u < 0.3 else 10.0 * (1.0 - (u - 0.3) / 0.25))   # 往里一勒
		_coil(q.p, r, q.ga, q.gh, 1.0 if u < 0.34 else 1.0 - (u - 0.34) / 0.21, 1 if u < 0.4 else 0, 1.0)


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
		"dash":
			var f: Vector2 = ft(e)
			rushes[int(e.id)] = {"t0": now, "last": f, "n": 0, "a": a, "q": PackedVector2Array([f])}
			furrows.append({"q": rushes[int(e.id)].q, "t1": now, "id": int(e.id)})
			rushes[int(e.id)]["fw"] = furrows[-1]
			shades.append([f, now, 3, d.x < 0.0, 0.55])   # 起步那儿留一个黑影：分形替它停在那儿
			clod(f, 12, -d, 260.0, 230.0, [ROCK[0], ROCK[1], ROCK[2]])
			_throw(f, 4, -d, 190.0, 230.0, "slab")
			hit.light(f, 200.0, LIGHT, 0.24)
			shake(2.0)
		"slam":
			var r: float = float(t.r)
			for q in _bed(t):
				var x: float = (q[0] as Vector2).distance_to(p) / r
				spike(q[0], now + 0.05 * x, 0.34, q[1], int(q[2]))
			stars.append([p, now, sd, r * 1.05, 1.7])
			_ripple(p, r * 1.2, now, sd, 0.26)
			hit.splat(p, r * 0.8, now, sd, [ROCK[3], ROCK[2], SEA7[4]], 1.4, int(r / 6.0))
			clod(p, 18, Vector2.ZERO, 260.0, 320.0, [ROCK[0], ROCK[1], ROCK[2]])
			_throw(p, 7, Vector2.ZERO, 210.0, 300.0, "slab")
			_throw(p, 4, Vector2.ZERO, 240.0, 280.0, "chip")
			hit.light(p, r * 2.6, LIGHT, 0.42)
			_strike(e, Vector2.ZERO, now, 3.6 if r > 120.0 else 2.8)
		"ring":
			rings.append({"p": p, "r": float(t.r), "ga": float(t.get("gap_ang", 0.0)), "gh": float(t.get("gap_half", 0.7)), "t0": now, "sd": sd})
			for i in 6:   # 圈上的断根一起往里抽：抽到当中，长短、弯向各不一样
				var h: int = h2(sd, i)
				var an: float = float(t.get("gap_ang", 0.0)) + PI + (float(i) - 2.5) * 0.74 + float(h % 30 - 15) / 100.0
				var o: Vector2 = gp(p, float(t.r) - 8.0, an)
				var z1: Vector2 = gp(p, float(t.r) * (0.1 + float(h / 30 % 26) / 100.0), an + (0.5 if h % 2 else -0.5))
				var bow: Vector2 = (z1 - o).orthogonal() * (0.26 if h % 2 else -0.26)
				var q := PackedVector2Array()
				for z in 9:
					var f: float = float(z) / 8.0
					q.append(o.lerp(z1, f) + bow * sin(f * PI))
				whips.append({"q": q, "L": o.distance_to(z1) * 1.12, "t0": now + 0.01 * float(h % 4)})
				clod(z1, 2, (z1 - o).normalized(), 170.0, 190.0, [ROCK[0], ROCK[1], NAVY[0]])
			clod(p, 9, Vector2.ZERO, 200.0, 240.0, [ROCK[0], ROCK[1], NAVY[0]])
			hit.light(p, float(t.r) * 2.2, LIGHT, 0.26)
			shake(1.8)


## ==== 冲着 ====
## 它低着头往前拱：前面两道翻起来的浪劈开，身后拖着水光和黑影，地上犁出一条沟
func _rush(w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if not rushes.has(id):
		return
	var r: Dictionary = rushes[id]
	var f: Vector2 = ft(e)
	var go: bool = float(e.get("dash_t", 0.0)) > 0.0 or (e.get("kb", Vector2.ZERO) as Vector2).length() > 170.0
	if not go and now - float(r.t0) > 0.12:
		rushes.erase(id)
		r.fw.t1 = now
		e.erase("sfx_trail")
		return
	var a: float = float(r.a)
	var v := Vector2.from_angle(a)
	var k: float = clampf((now - float(r.t0)) / 0.08, 0.3, 1.0)
	_streaks(w, f - v * 24.0, a, 180.0 * k, 27.0, now, id, 8)
	var tip: Vector2 = f + v * (74.0 + 64.0 * maxf(0.0, -v.y)) + Vector2(0, -8)   # 往上冲的时候顶到它头前面去，不被身子挡住
	_prow(w, tip, a, 0.78 * k, now)
	r["tip"] = tip
	r.fw.t1 = now
	var q: PackedVector2Array = r.q
	while f.distance_to(r.last) > 26.0:
		r.last = (r.last as Vector2).move_toward(f, 26.0) if f.distance_to(r.last) < 400.0 else f
		q.append(r.last)
		r.n = int(r.n) + 1
		var h: int = h2(id, int(r.n))
		var s: float = 1.0 if int(r.n) % 2 else -1.0
		clod((r.last as Vector2) + v.orthogonal() * s * 16.0, 2, v.orthogonal() * s, 170.0, 190.0, [ROCK[0], ROCK[1], ROCK[2]])
		if h % 3 == 0:
			_throw(r.last, 1, v.orthogonal() * s, 150.0, 210.0, "slab")
		if h % 3 == 1:
			spray((r.last as Vector2) + v.orthogonal() * s * 30.0, now)
		if int(r.n) % 4 == 0:   # 一路留下几个影子
			shades.append([r.last, now, 6, v.x < 0.0, 0.4])
	r.q = q
	r.fw.q = q
	e["sfx_trail"] = [[e.pos - v * 60.0, 0.3, Color8(16, 22, 56)], [e.pos - v * 36.0, 0.45, Color8(24, 36, 84)], [e.pos - v * 16.0, 0.55, Color8(44, 72, 168)]]


## ==== 它身上 ====
func _glow(_w, e: Dictionary, now: float) -> void:
	var n: int = int(e.get("path_stack", 0)) * 3 + (4 if p2(e) else 0)   # 探到几条生路，身上就多几粒光
	for i in mini(n, 13):
		var h: int = h2(i, 53)
		var tw: float = 0.5 + 0.5 * sin(now * (1.8 + float(h % 11) / 6.0) + float(h % 40))
		mid_at("mote", 3 - int(tw * 2.9), e.pos + Vector2(float(h % 63) - 35.0, -9.0 - float(h / 71 % 49) - 4.0 * tw), Color(glow, 0.35 + 0.65 * tw))


## ==== 看着的那些事 ====
func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	for q in e.get("path_ev", []):
		var p: Vector2 = q.p
		match str(q.k):
			"seed":   # 根节张开，光先冲过来
				var pt: Dictionary = q.path
				if not pt.has("cr_op"):
					pt["cr_op"] = {}
				pt.cr_op[q.i] = now + 0.6
				pt["cr_hot"] = now - 0.1
			"cut":   # 踩断：根瘤崩开，断口两头弹起来
				q.path["cr_ct"] = now
				clod(p, 14, Vector2.ZERO, 260.0, 260.0, [NAVY[0], NAVY[1], BLUE[1]])
				_throw(p, 6, Vector2.ZERO, 220.0, 260.0, "slab")
				hit.light(p, 170.0, Color(1.0, 0.82, 0.4), 0.3)
				_ripple(p, 74.0, now, int(p.x), 0.22)
				shake(1.6)
			"back":   # 分形走回来：散成黑屑和蓝光流回它身上
				flow(p, e, now, 16, 0.45)
				spray(p + Vector2(0, 10), now)
				e["cr_sip"] = now + 0.4
			"stack":   # 探到生路：走到头的分形把路交回来，光顺着整条根跑回去
				flow(p, e, now, 18, 0.7)
				_ripple(p, 110.0, now, int(p.x), 0.34)
				clod(p, 8, Vector2.ZERO, 170.0, 240.0, [BLUE[0], BLUE[1], ROCK[1]])
				hit.light(p, 220.0, LIGHT, 0.4)
				hit.light(e.pos, 260.0, LIGHT, 0.5)
				e["cr_sip"] = now + 0.6
			"dive":   # 回流的分形扎回地里
				egg(p, float(q.a), now, 0.12)
				clod(p, 2, Vector2.from_angle(float(q.a)), 90.0, 130.0, [ROCK[0], ROCK[1], BLUE[2]])
			"fall":   # 20 秒到了：分形塌回地里
				clod(p, 8, Vector2.ZERO, 150.0, 170.0, [NAVY[1], NAVY[2], BLUE[2]])
			"fan":   # 从头上、背上分出去
				_ripple(ft(e), 120.0, now, id + int(now * 10.0), 0.3)
				hit.light(brow(e), 220.0, LIGHT, 0.3)
				hit_t = now
				kick_id = id
	e.erase("path_ev")
	var a: int = int(p2(e))
	if a != int(e.get("cr_act", a)):   # 过幕：四面的地一起裂开，分形从缝里爬出来，散成光流回它身上
		e["cr_act"] = a
		var f: Vector2 = ft(e)
		for i in 4:
			var h: int = h2(id + a, i)
			var an: float = TAU * (float(i) + 0.5 + float(h / 66 % 40 - 20) / 100.0) / 4.0
			var q: Vector2 = gp(f, 150.0 + float(h % 40), an)
			for z in 3:   # 裂口横着排开，够它钻出来
				egg(q + Vector2(26.0 * float(z - 1), 3.0 * float(z % 2)), an, now + 0.03 * float(z), 0.5)
			crawls.append({"p": q, "t0": now + 0.16 + 0.05 * float(h % 5), "i": [6, 3, 7, 4][i], "f": q.x > f.x, "e": e})
		stars.append([f, now, id + a, 200.0, 1.8])
		_ripple(f, 250.0, now, id + a, 0.42)
		clod(f, 22, Vector2.ZERO, 320.0, 320.0, [ROCK[0], ROCK[1], ROCK[2]])
		_throw(f, 9, Vector2.ZERO, 260.0, 320.0, "slab")
		hit.light(f, 440.0, LIGHT, 0.6)
		_strike(e, Vector2.ZERO, now, 4.0)
	if e.get("lost", false) and not e.get("cr_lost", false):   # 所有的路都断了：扑倒
		var f: Vector2 = ft(e)
		clod(f, 14, Vector2.ZERO, 200.0, 170.0, [ROCK[0], ROCK[1], NAVY[1]])
		_ripple(f, 130.0, now, id, 0.3)
		shake(2.6)
	e["cr_lost"] = e.get("lost", false)
	if not e.has("cr_in"):   # 登场：地先裂开，它从里头爬出来
		e["cr_in"] = true
		if float(e.get("age", 0.0)) < 1.0:
			var f: Vector2 = ft(e)
			e["sfx_sink"] = -now - 0.12
			stars.append([f, now, id, 130.0, 1.6])
			clod(f, 14, Vector2.ZERO, 240.0, 300.0, [ROCK[0], ROCK[1], ROCK[2]])
			_throw(f, 6, Vector2.ZERO, 200.0, 280.0, "slab")
			_ripple(f, 150.0, now, id, 0.34)
	body_feel(e, now, _left(e), now - hit_t if kick_id == id else INF)


func _left(e: Dictionary) -> float:
	var left := INF
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and str(t.get("cr_own", "")) in ["dash", "slam"]:
			left = minf(left, float(t.dur) - float(t.t))
	return left


## 倒下：没走完的路一条条缩回来，影子全散了；身子趴一会儿，沉进自己裂开的地里
func _gone(e: Dictionary, now: float) -> void:
	for p in e.get("paths", []):
		outs.append({"l": _of(p), "cut": true, "i": -1, "t0": now + 0.1})
	if not e.get("dead", false):
		return
	var f: Vector2 = ft(e)
	stars.append([f, now, int(e.id), 150.0, 3.0])
	_throw(f + Vector2(0, -44), 12, Vector2.ZERO, 260.0, 320.0, "chip")
	clod(brow(e), 20, Vector2.ZERO, 280.0, 300.0, [BONE[0], BONE[1], BLUE[1]])
	hit.light(brow(e), 460.0, LIGHT, 0.8)
	for q in g.fx:
		if str(q.get("name", "")) == "e_syboy_death" and not q.has("sink"):
			var lie: float = float(q.max) + 0.5
			q["sink"] = [lie, 1.8, 6.0, 90.0]
			q.max = lie + 1.8
			q.life = float(q.life) + 2.3
			q.erase("shatter")
			for i in 6:
				var h: int = h2(int(e.id), i + 40)
				foam(f + Vector2((float(i) - 2.5) * 24.0, 6.0 + float(h % 12)), now + lie + 0.2 + 0.2 * float((i * 5) % 6), 1.2)
	shake(4.0)

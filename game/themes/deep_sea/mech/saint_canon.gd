extends "res://scripts/render/canon/canon_sea.gd"
## 圣徒卡门 / 圣徒伊比利亚的画面（照原作改，docs/448 §21）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里两位是同一个老人：宗教裁判所最后的圣徒，右手一门手炮、左手一把细剑、腰间一盏提灯；卡门弹药 3 发，伊比利亚 1 发，打空了拔剑近身。
## 所以全场只有四样料：火药的火光、硝烟、铁弹和剑、审判庭的火铳手（宽檐帽、长大衣、腰上一盏灯）。
## 每一样东西都有来路：弹从枪口出来，火铳手先亮灯、再从烟里走出来，打完退回烟里；地上的火是一炮打过去烧起来的。
## 认预警靠 act / skin（_kind），认完打上 cr_own；旧画法（saint_draw、boss_beam、telegraph 的结算特效）看 BossPose.saintc 让开。
## 小件烘在 fx/saint/canon.png（tools/saint_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const BossPose = preload("res://scripts/render/boss_pose.gd")
const PATH := "res://themes/deep_sea/fx/saint/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"muzzle": [0, 0, 64, 48, 4],
	"tracer": [256, 0, 160, 16, 2],
	"stab": [256, 16, 120, 24, 3],
	"smoke": [0, 48, 160, 30, 4],
	"blade": [0, 78, 160, 34, 3],
	"flame": [480, 78, 18, 28, 8],
	"puff": [0, 112, 44, 40, 12],
	"shell": [528, 112, 13, 13, 4],
	"pot": [580, 112, 13, 17, 4],
	"casing": [528, 130, 8, 7, 4],
	"mote": [562, 130, 6, 6, 3],
	"blast": [0, 152, 88, 72, 6],
	"scorch": [528, 152, 64, 36, 1],
	"squad": [0, 224, 48, 48, 6],
	"scorch2": [528, 188, 64, 36, 1],
	"pop": [288, 224, 28, 18, 3],
}
const FOOT := {"flame": Vector2(9, 27), "squad": Vector2(23, 46), "blast": Vector2(44, 58), "puff": Vector2(22, 34)}

const FIRE := [Color8(255, 250, 228), Color8(255, 222, 134), Color8(255, 164, 62), Color8(222, 90, 30), Color8(132, 44, 30), Color8(62, 24, 30), Color8(28, 14, 20)]
const DUST := [Color8(228, 224, 216), Color8(184, 178, 172), Color8(136, 131, 134), Color8(90, 87, 98)]
const STEEL := [Color8(252, 254, 255), Color8(210, 220, 236), Color8(144, 156, 184)]
const DARK := [Color8(18, 13, 18), Color8(52, 32, 30), Color8(255, 164, 62)]
const LIGHT := Color(1.0, 0.72, 0.4)
const PITCH := [-1.15, -0.55, 0.0, 0.5, 1.0]      # squad 第 1–5 格的枪朝哪边
const FLY := 0.09          # 铁弹从枪口打到头几秒

var shots: Array = []      # 一炮 {path 弹道, L, t0, a, p 枪口, s 烟留几秒}
var puffs: Array = []      # 烟团 [p, t0, 哪种, 翻不翻, 几秒, 往哪飘]
var blasts: Array = []     # 炸开 [p, t0, 翻不翻]
var flashes: Array = []    # 枪口火 [p, a, t0, 火铳的?]
var burns: Array = []      # 地上零散的火 {p, t0, out, v, cut, f}
var marks: Array = []      # 焦痕 [p, t0, 几秒, 哪种, 翻不翻]
var arcs: Array = []       # 剑光 {p, a, half, r, t0, s 从哪头扫}
var stabs: Array = []      # 突刺 [p, a, t0]
var sparks: Array = []     # 飘着的火星 [p, v, t0, 几秒]
var known := {}            # 在场的 → e
var rest: Array = []       # 他倒下以后还没散完的 [e, 到几时]：地上的火慢慢熄，火铳手退回烟里


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"casing": true, "mote": true}
	chunk_glow = {"mote": true}
	hot = [FIRE[0], FIRE[2], FIRE[3]]
	boomy = false
	sea = FIRE
	CREEP = Color(FIRE[5], 0.8)


static func on() -> bool:
	return BossPose.Bal.v("boss/saint_canon", 1.0) > 0.0


func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.1, 1.08, 1.0), DUST[0], DUST[1], DUST[2], DUST[3]]


func _fill(k: float) -> Color:
	return Color(0.09, 0.035, 0.02, 0.2 + 0.24 * k)


func busy() -> bool:
	return not (shots.is_empty() and puffs.is_empty() and blasts.is_empty() and flashes.is_empty() and burns.is_empty() and marks.is_empty() and arcs.is_empty() and stabs.is_empty() and sparks.is_empty()
		and known.is_empty() and rest.is_empty() and waves.is_empty() and chunks.is_empty() and stars.is_empty() and not hit.busy())


static func ib(e: Dictionary) -> bool:
	return str(e.type) == "iberia"


## 腰间的灯在哪（身体朝右画，朝左就翻过来）
func lantern(e: Dictionary) -> Vector2:
	return feet(e) + Vector2(-8.0 * side(e), -37.0)


func side(e: Dictionary) -> float:
	return -1.0 if g.ppos.x < float(e.pos.x) else 1.0


## 平端着的枪口
func gun(e: Dictionary, a: float) -> Vector2:
	return feet(e) + Vector2((-1.0 if cos(a) < 0.0 else 1.0) * 54.0, -73.0)


static func _mine(o) -> bool:
	return o is Dictionary and str(o.get("type", "")) in ["carmen", "iberia"]


## 这条预警是哪一招（空 = 不归这里画）
static func _kind(t: Dictionary) -> String:
	match str(t.get("act", "")):
		"shot": return "gun"
		"lob": return "pot" if float(t.r) < 60.0 else "lob"
		"bite": return "sword"
		"smash": return "lunge"
		"pattern_ring": return "clear" if str(t.pattern.name) == "清膛" else "ring"
		"pattern_fan": return "scatter"
		"saint_volley": return "aim"
	return ""


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的他
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()
	vr = w.view_rect(0.0)
	own = feet(es[0]) if not es.is_empty() else Vector2.INF
	for e in es:
		if not known.has(int(e.id)):
			known[int(e.id)] = e
			if float(e.get("age", 0.0)) < 0.5:
				_arrive(e, now)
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
			_burst(t.owner, t, now)
	rest = rest.filter(func(q): return now < float(q[1]) and now > float(q[1]) - 3.0)
	_marks(now)
	for e in es:
		_fires(w, e, now)
	for q in rest:
		_fires(w, q[0], now)
	_warns(w, now)


func mid(w, es: Array, now: float) -> void:
	w.tb_flush()
	stars_draw(w, now, DARK)
	_waves(w, now)
	w.tb_flush()
	for e in es:
		_squads(w, e, now)
	for q in rest:
		_squads(w, q[0], now)
	_burning(now)
	_smokes(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	_blasts(now)
	_puffs(now)
	_arcs(now)
	_shots(now)
	_flashes(now)
	_sparks(now)
	for e in es:
		_glow(w, e, now)
	w.tb_flush()


## ==== 小件 ====
## 一团硝烟。带火的（刚从炮口喷出来那团）用 hot
func puff(p: Vector2, now: float, dur := 0.6, go := Vector2(0, -16), hot_ := false) -> void:
	_sd += 1
	var h: int = h2(_sd, 11)
	puffs.append([p, now, h % 2, h / 2 % 2 == 0, dur * (0.85 + float(h / 4 % 30) / 100.0), go, 0 if hot_ else 1])


func _puffs(now: float) -> void:
	puffs = puffs.filter(func(q): return now - float(q[1]) < float(q[4]))
	for q in puffs:
		var u: float = (now - float(q[1])) / float(q[4])
		if u < 0.0 or not seen(q[0], 90.0):
			continue
		var i: int = mini(5, int(q[6]) + int(pow(u, 0.75) * (6.0 - float(q[6]))))
		var p: Vector2 = q[0] + (q[5] as Vector2) * ease_out(u)
		spr("puff", int(q[2]) * 6 + i, p, FOOT.puff, glow if i == 0 else Color(lit(p), 1.0 if u < 0.7 else ceilf((1.0 - u) / 0.1) / 3.0), q[3])


func blast(p: Vector2, now: float) -> void:
	_sd += 1
	blasts.append([p, now, _sd % 2 == 0])


func _blasts(now: float) -> void:
	blasts = blasts.filter(func(q): return now - float(q[1]) < 0.72)
	for q in blasts:
		var u: float = now - float(q[1])
		if u < 0.0 or not seen(q[0], 150.0):
			continue
		var i: int = 0 if u < 0.05 else (1 if u < 0.13 else (2 if u < 0.24 else (3 if u < 0.38 else (4 if u < 0.55 else 5))))
		stand("blast", i, q[0] + Vector2(0, -6.0 * maxf(0.0, u - 0.24) / 0.5 * 4.0), FOOT.blast, glow if i < 3 else lit(q[0]), q[2])


## 转着贴的一件：左头中点对准 p，朝 a；上沿在屏幕上始终朝上
func _ray(cell: String, i: int, p: Vector2, a: float, mod: Color, k := 1.0) -> void:
	var c: Array = cells[cell]
	var d := Vector2.from_angle(a)
	strip(PackedVector2Array([p, p + d * float(c[2]) * PX * k]), PackedFloat32Array([0.0, k]), cell, i, float(c[3]) * PX * 0.5 * (-1.0 if d.x >= 0.0 else 1.0), mod)


func flash(p: Vector2, a: float, now: float, small := false) -> void:
	flashes.append([p, a, now, small])


func _flashes(now: float) -> void:
	flashes = flashes.filter(func(q): return now - float(q[2]) < 0.2)
	for q in flashes:
		var u: float = now - float(q[2])
		if u < 0.0:
			continue
		if q[3]:
			if u < 0.12:
				_ray("pop", int(u / 0.04), q[0], q[1], glow)
		else:
			_ray("muzzle", 0 if u < 0.035 else (1 if u < 0.085 else (2 if u < 0.14 else 3)), q[0], q[1], glow)


func spark(p: Vector2, v: Vector2, now: float, life := 0.6) -> void:
	if sparks.size() < 90:
		sparks.append([p, v, now, life])


func _sparks(now: float) -> void:
	sparks = sparks.filter(func(q): return now - float(q[2]) < float(q[3]))
	for q in sparks:
		var u: float = now - float(q[2])
		if u < 0.0 or not seen(q[0], 60.0):
			continue
		var p: Vector2 = q[0] + (q[1] as Vector2) * u + Vector2(0, 60.0 * u * u if (q[1] as Vector2).y < -60.0 else 0.0)
		mid_at("mote", mini(2, int(u / float(q[3]) * 3.0)), p, glow)


func burn(p: Vector2, now: float, life: float) -> void:
	_sd += 1
	var h: int = h2(_sd, 13)
	burns.append({"p": p, "t0": now, "out": now + life * (0.6 + float(h % 40) / 100.0), "v": h / 40 % 2, "cut": h / 80 % 11, "f": h / 900 % 2 == 0})


func _burning(now: float) -> void:
	burns = burns.filter(func(q): return now < float(q.out))
	for q in burns:
		if now < float(q.t0) or not seen(q.p, 40.0):
			continue
		var k: float = minf(1.0, minf((now - float(q.t0)) / 0.1, (float(q.out) - now) / 0.3))   # 蹿起来，再一截截矮下去
		stand("flame", int(q.v) * 4 + (int(now * 11.0) + int(q.cut)) % 4, q.p, FOOT.flame, glow, q.f, roundf(lerpf(24.0, float(q.cut), k)))


func scorch(p: Vector2, now: float, life: float) -> void:
	_sd += 1
	marks.append([p, now, life, _sd % 2, _sd / 2 % 2 == 0])


func _marks(now: float) -> void:
	marks = marks.filter(func(q): return now - float(q[1]) < float(q[2]))
	for q in marks:
		var u: float = now - float(q[1])
		if u >= 0.0 and seen(q[0], 70.0):
			mid_at("scorch2" if int(q[3]) else "scorch", 0, q[0], Color(lit(q[0]), 0.85 * ceilf(clampf((float(q[2]) - u) / 0.6, 0.0, 1.0) * 4.0) / 4.0), q[4])


## ---- 一炮
## 弹道：从枪口出来，顺顺地压到判定那条线上，一直打到头
func fire(m: Vector2, p: Vector2, a: float, L: float, now: float, keep := 0.8) -> void:
	var d := Vector2.from_angle(a)
	var up := Vector2(0, -16)
	var b: Vector2 = p + d * maxf(230.0, (m - p).dot(d) + 210.0) + up
	var q := PackedVector2Array([m])
	if m.distance_to(p + up) < 4.0:
		b = m
	else:
		var hd: float = m.distance_to(b) * 0.4
		for z in 7:
			q.append(m.bezier_interpolate(m + d * hd, b - d * hd, b, float(z + 1) / 7.0))
	var s: float = (b - up - p).dot(d)
	while s < L:
		s = minf(L, s + 40.0)
		q.append(p + d * s + up)
	shots.append({"path": q, "t0": now, "s": keep, "fly": FLY})
	flash(m, a, now)
	for i in 3:
		puff(m + d * (14.0 + 26.0 * float(i)) + Vector2(0, 24.0 + 5.0 * float(i % 2)), now + 0.05 + 0.03 * float(i), 0.75, d * (30.0 - 8.0 * float(i)) + Vector2(0, -20.0 - 7.0 * float(i)), i == 0)
	hit.light(m, 150.0, LIGHT, 0.22)
	hit.sparks(m + d * 26.0 + Vector2(0, 70), 14, Color(FIRE[2]) * 1.3, 40.0)
	for i in 6:
		var h: int = h2(int(now * 100.0), i)
		spark(m + d * 30.0, d.rotated(float(h % 100) / 100.0 - 0.5) * (150.0 + float(h / 100 % 160)) + Vector2(0, -30), now, 0.25 + float(h / 9 % 20) / 100.0)
	kick = {"d": Vector2(-signf(d.x), 0.0) if absf(d.x) > 0.2 else -d, "t0": now}


## 沿弹道贴一条带子：x0–x1 = 画哪几段
func _band(q: PackedVector2Array, x0: int, x1: int, cell: String, fr: int, hw: float, col: Color, off: Vector2) -> void:
	var s: float = -1.0 if q[q.size() - 1].x >= q[0].x else 1.0
	for z in range(x0 / 8 * 8, x1, 8):
		var pts := PackedVector2Array()
		var us := PackedFloat32Array()
		var hs := PackedFloat32Array()
		var show := false
		for i in range(maxi(x0, z), mini(x1, z + 8) + 1):
			pts.append(q[i])
			us.append(float(i - z) / 8.0)
			hs.append(clampf(minf(float(i), float(q.size() - 1 - i)) / 1.6 + 0.35, 0.0, 1.0))
			show = show or seen(q[i], 60.0)
		if show and pts.size() > 1:
			strip(pts, us, cell, fr, hw * s, col, off, true, hs)


## 硝烟：弹走过的地方紧紧一股，慢慢胖、慢慢破，剩几丝
func _smokes(now: float) -> void:
	shots = shots.filter(func(q): return now - float(q.t0) < float(q.fly) + float(q.s))
	for q in shots:
		var u: float = now - float(q.t0)
		var path: PackedVector2Array = q.path
		var n: int = path.size() - 1
		var x1: int = mini(n, int(ceilf(clampf(u / float(q.fly), 0.0, 1.0) * float(n))))
		var k: float = clampf((u - 0.04) / (float(q.s) + float(q.fly) * 0.6), 0.0, 1.0)
		var fr: int = 0 if k < 0.14 else (1 if k < 0.38 else (2 if k < 0.68 else 3))
		_band(path, 0, x1, "smoke", fr, 30.0, Color(1, 1, 1, 1.0 if k < 0.75 else ceilf((1.0 - k) / 0.25 * 3.0) / 3.0), Vector2(0, -10.0 * k))


## 铁弹拖着白炽的尾巴打过去，压在最上面
func _shots(now: float) -> void:
	for q in shots:
		var u: float = now - float(q.t0)
		if u > FLY + 0.07 or q.has("lob"):
			continue
		var path: PackedVector2Array = q.path
		var n: float = float(path.size() - 1)
		var x: float = u / FLY * n
		var hd: float = minf(x, n)
		var tl: float = maxf(0.0, x - 11.0)
		if hd - tl < 0.3:
			continue
		var pts := PackedVector2Array()
		var us := PackedFloat32Array()
		for z in 9:
			var y: float = lerpf(tl, hd, float(z) / 8.0)
			var i: int = mini(int(y), int(n) - 1)
			pts.append(path[i].lerp(path[i + 1], y - float(i)))
			us.append(1.0 - (x - y) / 11.0)
		strip(pts, us, "tracer", int(now * 40.0) % 2, 16.0, glow)


## ---- 剑
func _arcs(now: float) -> void:
	arcs = arcs.filter(func(q): return now - float(q.t0) < 0.3)
	for q in arcs:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var f1: float = ease_out(u / 0.09)
		var f0: float = clampf((u - 0.11) / 0.19, 0.0, 1.0)
		if u < 0.15:   # 剑光扫过去的那一片：整块亮一下，跟着剑走
			var last: Vector2 = Vector2.INF
			for z in 11:
				var f: float = lerpf(clampf((u - 0.05) / 0.1, 0.0, 1.0) * 0.8, f1, float(z) / 10.0)
				var o: Vector2 = snap((q.p as Vector2) + Vector2.from_angle(float(q.a) + float(q.half) * (2.0 * f - 1.0) * float(q.s)) * float(q.r) * 0.97)
				if last != Vector2.INF:
					g.world.tb_quad(q.p, last, o, q.p, Color(STEEL[2], (0.04 + 0.24 * float(z) / 10.0) * (1.0 - u / 0.2)))
				last = o
			g.world.tb_flush()
		var fr: int = 0 if u < 0.1 else (1 if u < 0.18 else 2)
		for lay in [[0.98, 0.0], [0.7, 0.16]]:   # 两道：一道贴着边，一道在里头，刚好盖满整个扇面
			var g1: float = clampf(f1 - float(lay[1]) * (1.0 - f1), 0.0, 1.0)
			var g0: float = minf(f0 * f0, g1)
			if g1 - g0 < 0.04:
				continue
			var r: float = float(q.r) * float(lay[0]) - 30.0
			var pts := PackedVector2Array()
			var us := PackedFloat32Array()
			var hs := PackedFloat32Array()
			for z in 13:
				var f: float = lerpf(g0, g1, float(z) / 12.0)
				var a: float = float(q.a) + float(q.half) * (2.0 * f - 1.0) * float(q.s)
				pts.append((q.p as Vector2) + Vector2.from_angle(a) * r)
				us.append(clampf(f, 0.0, 1.0))
				hs.append(clampf(float(z) / 7.0, 0.05, 1.0) * clampf((12.0 - float(z)) / 3.0 + 0.12, 0.0, 1.0))
			strip(pts, us, "blade", fr, 34.0 * (-1.0 if float(q.s) > 0.0 else 1.0), Color(1.12, 1.12, 1.15) if u < 0.06 else Color.WHITE, Vector2.ZERO, u >= 0.06, hs)
	stabs = stabs.filter(func(q): return now - float(q[2]) < 0.24)
	for q in stabs:
		var u: float = now - float(q[2])
		if u >= 0.0:
			_ray("stab", 0 if u < 0.08 else (1 if u < 0.16 else 2), q[0], q[1], Color(1.12, 1.12, 1.15) if u < 0.08 else Color.WHITE)


## ==== 地上烧着的 ====
## 火线：判定是一整条（缺口除外），所以两条边连着不断；火苗高矮、疏密不一。伊比利亚的燃命是一摊
func _fires(w, e: Dictionary, now: float) -> void:
	for fl in e.get("fire_lines", []):
		_fireline(w, e, fl, now)
	for x in e.get("embers", []):
		_patch(w, e, x, now)


func _fireline(w, e: Dictionary, fl: Dictionary, now: float) -> void:
	var a: Vector2 = fl.a
	var ab: Vector2 = fl.b - fl.a
	var L: float = ab.length()
	if L < 1.0:
		return
	if not fl.has("cr_sd"):
		_sd += 1
		fl["cr_sd"] = _sd * 53
		fl["cr_p"] = a
	var d: Vector2 = ab / L
	var nv: Vector2 = d.orthogonal()
	var born: float = float(fl.born)
	var run: float = L * clampf((now - born) / 0.16, 0.0, 1.0)      # 跟着那一炮烧过去
	var die: float = clampf((float(fl.until) - now) / 0.6, 0.0, 1.0)
	var g0: float = float(fl.gap_t) * L - float(fl.gap_len) * 0.5
	var g1: float = g0 + float(fl.gap_len)
	var al: float = ceilf(die * 4.0) / 4.0
	for sp in [[0.0, minf(g0, run)], [g1, run]]:
		if float(sp[1]) - float(sp[0]) < 12.0:
			continue
		var p0: Vector2 = snap(a + d * float(sp[0]))
		var p1: Vector2 = snap(a + d * float(sp[1]))
		w.tb_quad(p0 + nv * 13.0, p1 + nv * 13.0, p1 - nv * 13.0, p0 - nv * 13.0, Color(FIRE[6], 0.55 * al))
		w.tb_quad(p0 + nv * 5.0, p1 + nv * 5.0, p1 - nv * 5.0, p0 - nv * 5.0, Color(FIRE[4], 0.55 * al))
		for s in [13.0, -13.0]:
			w.tb_line(p0 + nv * s, p1 + nv * s, Color(FIRE[6], 0.8 * al), 7.0)
			w.tb_line(p0 + nv * s, p1 + nv * s, Color(FIRE[3], al), 3.0)
	if run > g1:   # 缺口两头：金边 = 从这儿过
		for q in [[g0, -1.0], [g1, 1.0]]:
			var c: Vector2 = snap(a + d * float(q[0]))
			w.tb_quad(c + nv * 24.0, c + nv * 24.0 + d * 4.0 * float(q[1]), c - nv * 24.0 + d * 4.0 * float(q[1]), c - nv * 24.0, Color(GOLD, 0.8 * al))
	# 火苗一秒换十次，中间的帧整包平移
	var beat: int = int(now * 10.0)
	if int(fl.get("cr_n", -1)) != beat or run < L:
		fl["cr_n"] = beat
		fl["cr_o"] = snap(a)
		bat_open()
		for i in int(L / 25.0):
			var h: int = h2(int(fl.cr_sd), i)
			var s: float = (float(i) + 0.2 + float(h % 60) / 100.0) * 25.0
			if s > run or (s > g0 - 10.0 and s < g1 + 10.0) or float(h / 60 % 100) / 100.0 > die * 1.4 or h / 7 % 9 == 0:
				continue
			var c: Vector2 = a + d * s + nv * float(h / 600 % 13 - 6)
			if seen(c, 110.0):
				_bspr("flame", (h / 11 % 2) * 4 + (beat + h) % 4, c + Vector2(0, 8), FOOT.flame, h / 5 % 2 == 0, float(h / 13 % 15) + 10.0 * clampf(1.0 - die * 2.0, 0.0, 1.0), glow)
		fl["cr_bat"] = bat_shut()
	w.tb_flush()
	var off: Vector2 = snap(a) - (fl.cr_o as Vector2)
	if off != Vector2.ZERO:
		g.wcv.draw_set_transform(off)
	bat_draw(fl.cr_bat)
	if off != Vector2.ZERO:
		g.wcv.draw_set_transform(Vector2.ZERO)
	# 烧过去的地方留下焦痕，火星往上飘
	var go: float = a.distance_to(fl.cr_p)
	if go > 46.0:
		fl["cr_p"] = a
		for i in 3:
			var h: int = h2(int(fl.cr_sd) + beat, i + 40)
			var c: Vector2 = a + d * (L * float(h % 100) / 100.0)
			if seen(c, 40.0):
				scorch(c - (fl.get("push", nv) as Vector2) * 24.0, now, 1.6)
	if beat % 2 == 0 and int(fl.get("cr_m", -1)) != beat:
		fl["cr_m"] = beat
		for i in 3:
			var h: int = h2(int(fl.cr_sd) + beat, i + 90)
			var s: float = L * float(h % 1000) / 1000.0
			var c: Vector2 = a + d * s
			if s < run and (s < g0 or s > g1) and seen(c, 20.0):
				spark(c + Vector2(0, -26), Vector2(float(h / 1000 % 40) - 20.0, -50.0 - float(h / 90 % 40)), now, 0.7)


## 立着的小件攒进这一批（bat_open 之后用）
func _bspr(cell: String, i: int, p: Vector2, foot: Vector2, flip: bool, cut: float, col: Color) -> void:
	var c: Array = cells[cell]
	var sz := Vector2(tx.get_size())
	var hh: float = float(c[3]) - floorf(cut)
	if hh <= 0.0:
		return
	var tl: Vector2 = ((p / PX).floor() - Vector2(float(c[2]) - foot.x if flip else foot.x, foot.y - floorf(cut)).floor()) * PX
	var br: Vector2 = tl + Vector2(float(c[2]), hh) * PX
	var u0: float = float(c[0] + c[2] * i) / sz.x
	var u1: float = float(c[0] + c[2] * (i + 1)) / sz.x
	var v0: float = float(c[1]) / sz.y
	var v1: float = (float(c[1]) + hh) / sz.y
	if flip:
		var t: float = u0
		u0 = u1
		u1 = t
	var at: int = (_bat[0] as PackedVector2Array).size()
	_bat[0].append_array([tl, Vector2(br.x, tl.y), br, Vector2(tl.x, br.y)])
	_bat[1].append_array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
	_bat[2].append_array([col, col, col, col])
	_bat[3].append_array([at, at + 1, at + 2, at, at + 2, at + 3])


## 伊比利亚「燃命」：从腰间那盏灯里泼出来的一团火，落地烧成一摊。判定是正圆，边也按正圆画
func _patch(w, e: Dictionary, x: Dictionary, now: float) -> void:
	if not x.has("cr_sd"):
		_sd += 1
		x["cr_sd"] = _sd * 59
		x["cr_l"] = lantern(e)
		hit.light(x.cr_l, 70.0, LIGHT, 0.3)
	var r: float = float(x.r)
	var sd: int = int(x.cr_sd)
	if not x.has("cr_d"):
		var q := PackedVector2Array()
		for i in 26:
			q.append(snap((x.pos as Vector2) + Vector2.from_angle(TAU * float(i) / 26.0) * (r + float(h2(sd, i) % 5) - 2.0)))
		x["cr_d"] = q
	if now < float(x.arm):
		var k: float = clampf((now - float(x.born)) / maxf(0.01, float(x.arm) - float(x.born)), 0.0, 1.0)
		fan_fill(w, x.pos, x.cr_d, _fill(k))
		rim(w, x.cr_d, k, HARM, COLD)
		return
	if not x.has("cr_b"):
		x["cr_b"] = true
		puff(x.pos + Vector2(0, 10), now, 0.5)
		hit.light(x.pos, 90.0, LIGHT, 0.3)
		for i in 9:
			var h: int = h2(sd, i + 30)
			burn((x.pos as Vector2) + Vector2.from_angle(TAU * float(i) * 0.382) * r * sqrt(float(h % 90) / 100.0) * 0.86 + Vector2(0, 8), now + float(h / 90 % 12) / 100.0, INF)
			burns[-1].out = float(x.until) - float(h / 1000 % 30) / 100.0
			burns[-1]["x"] = x
		scorch(x.pos, now, float(x.until) - now + 0.8)
	var die: float = clampf((float(x.until) - now) / 0.5, 0.0, 1.0)
	for q in burns:   # 他停下来装填，火提前灭
		if is_same(q.get("x"), x):
			q.out = minf(float(q.out), float(x.until))
	var al: float = ceilf(die * 4.0) / 4.0
	fan_fill(w, x.pos, x.cr_d, Color(FIRE[5], 0.55 * al))
	w.tb_lines(x.cr_d, Color(FIRE[6], 0.8 * al), 7.0, true)
	w.tb_lines(x.cr_d, Color(FIRE[3], al), 3.0, true)
	if int(now * 8.0) != int(x.get("cr_m", -1)):
		x["cr_m"] = int(now * 8.0)
		var h: int = h2(sd + int(x.cr_m), 5)
		spark((x.pos as Vector2) + Vector2(float(h % 60) - 30.0, -10.0), Vector2(float(h / 60 % 30) - 15.0, -55.0), now, 0.6)


## 飞在半空的那几件：曲射的铁弹、火药罐、灯里泼出来的火。压在单位上面
func _flying(w, e: Dictionary, now: float) -> void:
	for x in e.get("embers", []):
		if now < float(x.arm) and x.has("cr_l"):
			var k: float = clampf((now - float(x.born)) / maxf(0.01, float(x.arm) - float(x.born)), 0.0, 1.0)
			var p: Vector2 = (x.cr_l as Vector2).lerp(x.pos, k) + Vector2(0, -150.0 * 4.0 * k * (1.0 - k) * 0.6)
			spr("flame", (int(now * 14.0) % 4), p + Vector2(0, 14), FOOT.flame, glow, int(x.cr_sd) % 2 == 0, false, 8.0)
			if int(now * 24.0) != int(x.get("cr_t", -1)):
				x["cr_t"] = int(now * 24.0)
				spark(p, Vector2(float(h2(int(x.cr_t), 3) % 40) - 20.0, -10.0), now, 0.35)
	for t in g.warns:
		if t.done or not is_same(t.owner, e) or not str(t.get("cr_own", "")) in ["lob", "pot"]:
			continue
		var k: float = clampf(float(t.t) / maxf(0.05, float(t.dur)), 0.0, 1.0)
		var big: bool = str(t.cr_own) == "lob"
		var go: float = 0.3 if big else 0.42 - 0.08 * float(int(t.cr_sd) / 37 % 3)      # 先举炮，这时候才出膛 / 出手
		if k < go:
			continue
		var m: Vector2 = t.cr_m if t.has("cr_m") else (feet(e) + (Vector2(side(e) * 42.0, -119.0) if big else Vector2(side(e) * 18.0, -62.0)))
		if not t.has("cr_m"):
			t["cr_m"] = m
			var q := PackedVector2Array()
			for z in 17:
				var y: float = float(z) / 16.0
				q.append(m.lerp(t.pos, y) + Vector2(0, -(300.0 if big else 90.0) * 4.0 * y * (1.0 - y)))
			if big:
				shots.append({"path": q, "t0": now, "s": 0.45, "fly": float(t.dur) - float(t.t), "lob": true})
				flash(m, -PI * 0.5 + side(e) * 0.5, now)
				puff(m + Vector2(0, 26), now + 0.04, 0.8, Vector2(side(e) * 14.0, -34), true)
				puff(m + Vector2(side(e) * 14.0, 40), now + 0.08, 0.7, Vector2(side(e) * -10.0, -20))
				hit.light(m, 150.0, LIGHT, 0.22)
				kick = {"d": Vector2(-side(e), 0.0), "t0": now}
				shake(2.0)
		var u: float = (k - go) / (1.0 - go)
		var hh: float = 300.0 if big else 90.0
		var p: Vector2 = m.lerp(t.pos, u) + Vector2(0, -hh * 4.0 * u * (1.0 - u))
		# 落点上的影子：弹越近影子越实
		var sh: Vector2 = Vector2(m.x, feet(e).y).lerp(t.pos, u)
		var s: float = (7.0 + 11.0 * u) if big else 8.0
		w.tb_quad(sh + Vector2(-s, 0), sh + Vector2(0, -s * 0.5), sh + Vector2(s, 0), sh + Vector2(0, s * 0.5), Color(0.03, 0.02, 0.03, 0.3 + 0.35 * u))
		w.tb_flush()
		if int(now * 30.0) != int(t.get("cr_t", -1)):
			t["cr_t"] = int(now * 30.0)
			spark(p, Vector2(float(h2(int(t.cr_t), 7) % 40) - 20.0, 20.0), now, 0.3)
		mid_at("shell" if big else "pot", int(now * 16.0) % 4, p, Color(1.1, 1.1, 1.1))


## ==== 审判庭的火铳手 ====
## saint.gd 每排一列弹就在 e.sc_squad 里登记一个人：p 枪口在哪、a 朝哪打、t0 几时出来、at 哪几刻开火、out 几时走
func _squads(w, e: Dictionary, now: float) -> void:
	var sq: Array = e.get("sc_squad", [])
	if sq.is_empty():
		return
	sq = sq.filter(func(q): return now < float(q.out) + 0.45)
	e["sc_squad"] = sq
	for q in sq:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var a: float = q.a
		if q.get("me", false):   # 这一列是他自己打的
			if now >= float((q.at as Array)[0]) and not q.has("k"):
				q["k"] = now
				q["out"] = now
				flash(gun(e, a), a, now)
				puff(gun(e, a) + Vector2.from_angle(a) * 24.0 + Vector2(0, 26), now + 0.04, 0.7, Vector2.from_angle(a) * 24.0 + Vector2(0, -16))
				hit.light(gun(e, a), 140.0, LIGHT, 0.2)
				kick = {"d": Vector2(-side(e), 0.0), "t0": now}
				shake(2.0)
			continue
		var fl: bool = cos(a) < -0.02
		var pt: float = asin(clampf(sin(a), -1.0, 1.0))
		if not q.has("i"):
			var best := 0
			for z in 5:
				if absf(PITCH[z] - pt) < absf(PITCH[best] - pt):
					best = z
			q["i"] = best + 1
			var o: Vector2 = (Vector2(24.5 + 21.0 * cos(PITCH[best]), 20.5 + 21.0 * sin(PITCH[best])) - FOOT.squad) * 0.85   # 人画小了一号（tools/saint_props_gen.py 的 ZOOM）
			q["f"] = (q.p as Vector2) - Vector2(-o.x if fl else o.x, o.y) * PX
			q["n"] = 0
		var f: Vector2 = q.f
		if not seen(f, 120.0):
			continue
		if not q.has("in"):   # 烟先起来，灯从烟里亮出来，人再走出来
			q["in"] = true
			puff(f + Vector2(-12, 8), now, 0.6, Vector2(-14, -8))
			puff(f + Vector2(14, 12), now + 0.03, 0.55, Vector2(15, -10))
		if now > float(q.out) and not q.has("bye"):
			q["bye"] = true
			puff(f + Vector2(0, 6), now, 0.7, Vector2(8, -16))
			puff(f + Vector2(-10, -24), now + 0.04, 0.6, Vector2(-7, -18))
		var at: Array = q.at
		while int(q.n) < at.size() and now >= float(at[int(q.n)]):
			flash(q.p, a, now, true)
			if int(q.n) % 2 == 0:
				puff((q.p as Vector2) + Vector2.from_angle(a) * 16.0 + Vector2(0, 26), now + 0.03, 0.45, Vector2.from_angle(a) * 20.0 + Vector2(0, -12))
			q.n = int(q.n) + 1
			q["k"] = now
		var al: float = ceilf(clampf(minf((u - 0.05) / 0.16, (float(q.out) + 0.32 - now) / 0.24), 0.0, 1.0) * 4.0) / 4.0
		var i: int = int(q.i) if now > float(at[0]) - 0.3 and now < float(at[-1]) + 0.22 else 0
		var p: Vector2 = f
		if now - float(q.get("k", -9.0)) < 0.07:
			p -= snap(Vector2.from_angle(a) * 4.0)
		if al > 0.0:
			stand("squad", i, p, FOOT.squad, Color(lit(f), al), fl)
		if u < 0.3:
			spr("mote", 0, f + Vector2((15.0 if fl else -15.0), -25.0), Vector2(3, 3), glow, false, true)
		if int(q.n) == 0 and q.get("aim", true) and u > 0.24:   # 准星线：越近越亮
			var k: float = clampf((u - 0.24) / maxf(0.1, float(at[0]) - float(q.t0) - 0.24), 0.0, 1.0)
			for z in q.get("arms", [0.0]):
				_sight(w, q.p, a + float(z), 460.0 if q.has("arms") else 260.0, k)


## 一条细细的瞄准线，往前越来越淡
func _sight(w, p: Vector2, a: float, L: float, k: float) -> void:
	var d := Vector2.from_angle(a)
	var nv: Vector2 = d.orthogonal() * 1.5
	for i in 4:
		var p0: Vector2 = p + d * L * float(i) / 4.0
		var p1: Vector2 = p + d * L * float(i + 1) / 4.0
		w.tb_quad(p0 + nv, p1 + nv, p1 - nv, p0 - nv, Color(FIRE[2 if k < 0.85 else 1], (0.25 + 0.5 * k) * (1.0 - 0.25 * float(i))))


## ==== 预警 ====
func _warns(w, now: float) -> void:
	for t in g.warns:
		if t.done or not _mine(t.get("owner")) or str(t.get("cr_own", "")) == "":
			continue
		var k: float = clampf(float(t.t) / maxf(0.05, float(t.dur)), 0.0, 1.0)
		var e: Dictionary = t.owner
		var sd: int = t.cr_sd
		match str(t.cr_own):
			"gun":
				if t.get("sc_sq", false):   # 二幕横着穿过来的那一枪：线一定死，火铳手就从那头的烟里走出来
					if not t.has("sc_from") and float(t.t) >= float(t.track):
						t["sc_from"] = (t.pos as Vector2) + Vector2(0, -16)
						var go: float = now + float(t.dur) - float(t.t)
						var L: Array = e.get("sc_squad", [])
						L.append({"p": t.sc_from, "a": float(t.ang), "t0": now, "at": [go], "out": go + 0.5, "aim": false})
						e["sc_squad"] = L
				var left: float = float(t.dur) - float(t.t)
				if left > 1.3:   # 连着几炮：后头那几条临到跟前才亮
					continue
				k = maxf(k, 0.0) if float(t.dur) <= 1.3 else clampf(1.0 - left / 1.3, 0.0, 1.0)
				_lane(w, t.pos, t.ang, float(t.len), float(t.wid), k, sd, _fill(k), false, HARM, COLD)
				# 准星从两边往中间合：合上就开火
				var d := Vector2.from_angle(float(t.ang))
				var nv: Vector2 = d.orthogonal()
				var o: float = float(t.wid) * (1.0 - ease_out(k)) * 0.86
				for s in [1.0, -1.0]:
					w.tb_line(t.pos + nv * o * s, t.pos + nv * o * s + d * float(t.len), Color(FIRE[2 if k < 0.8 else 1], 0.25 + 0.6 * k), 2.0)
			"sword":
				_cone(w, t, k, sd)
			"scatter":
				if float(t.dur) - float(t.t) < 0.75 or int(t.wave) == 0:
					_cone(w, t, k, sd)
			"lob", "pot":
				_ring_w(w, t.pos, float(t.r), k, sd)
				_cross(w, t.pos, float(t.r), k)
			"lunge":
				_ring_w(w, t.pos, float(t.r), k, sd)
				var f: Vector2 = e.pos
				_arrows(w, f, (t.pos - f).angle(), f.distance_to(t.pos), 13.0, k)
			"ring", "clear":
				if float(t.dur) - float(t.t) < 0.7 or int(t.wave) == 0:
					_hole(w, t, k, sd)
			"aim":
				pass


## 落点的十字准星：四根短线往中间收
func _cross(w, c: Vector2, r: float, k: float) -> void:
	for i in 4:
		var a: float = TAU * float(i) / 4.0
		var r0: float = r * lerpf(0.86, 0.24, ease_out(k))
		var p0: Vector2 = gp(c, r0, a)
		var p1: Vector2 = gp(c, r0 + r * 0.2, a)
		w.tb_line(p0, p1, Color(FIRE[2 if k < 0.8 else 0], 0.5 + 0.5 * k), 3.0)


## 扇形：边连着不断；里头一道剑光（或枪口）往要扫的方向走
func _cone(w, t: Dictionary, k: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var hf: float = t.half
	var r: float = t.r
	var n: int = maxi(6, int(hf * 2.0 * r / 26.0))
	var o := PackedVector2Array()
	for i in n + 1:
		o.append(snap(p + Vector2.from_angle(a + hf * (2.0 * float(i) / float(n) - 1.0)) * (r + float(h2(sd, i) % 3) - 1.0)))
	for i in n:
		w.tb_quad(p, o[i], o[i + 1], p, _fill(k))
	var s: float = -1.0 if cos(a) < 0.0 else 1.0
	if str(t.cr_own) == "sword":
		for i in 3:   # 三道细弧往下扫，越来越快
			var f: float = fmod(k * k * 1.6 + float(i) / 3.0, 1.0)
			var q := PackedVector2Array()
			for z in 6:
				q.append(p + Vector2.from_angle(a + hf * s * (2.0 * clampf(f - 0.05 * float(z), 0.0, 1.0) - 1.0)) * r * (0.84 - 0.2 * float(i)))
			w.tb_lines(q, Color(STEEL[1], 0.55 * minf(1.0, minf(f, 1.0 - f) * 7.0)), 3.0, false)
	else:
		for i in 5:
			var b: float = a + hf * (float(i) - 2.0) * 0.42
			w.tb_line(p + Vector2.from_angle(b) * 30.0, p + Vector2.from_angle(b) * r * lerpf(0.3, 0.94, k), Color(FIRE[2], 0.22 + 0.4 * k), 2.0)
	o.append(p)
	rim(w, o, k, HARM, COLD)


## 出弹的那一圈和它的缺口：缺口两边金线
func _hole(w, t: Dictionary, k: float, sd: int) -> void:
	var c: Vector2 = t.pos
	var r: float = t.r
	fan_fill(w, c, disc(c, r, sd), _fill(k * 0.6))
	var gaps: Array = t.get("gaps", [t.gap_ang])
	var gh: float = t.gap_half
	var n: int = 48
	var run := PackedVector2Array()
	for i in n + 1:
		var a: float = TAU * float(i) / float(n)
		if gaps.any(func(q): return absf(angle_difference(float(q), a)) < gh):
			if run.size() > 1:
				rim(w, run, k, HARM, COLD, false)
			run = PackedVector2Array()
		else:
			run.append(snap(gp(c, r, a)))
	if run.size() > 1:
		rim(w, run, k, HARM, COLD, false)
	for q in gaps:
		_gate(w, c, r - 12.0, float(q), gh, k)


## ==== 打出来的那一下 ====
func _burst(e: Dictionary, t: Dictionary, now: float) -> void:
	var p: Vector2 = t.pos
	var sd: int = t.cr_sd
	match str(t.cr_own):
		"gun":
			var a: float = t.ang
			var d := Vector2.from_angle(a)
			var m: Vector2 = feet(e) + Vector2(46.0 * (-1.0 if d.x < 0.0 else 1.0), -86.0)   # 打响那一刻炮口已经往上跳了
			if t.has("sc_from"):   # 不是他自己开的：火铳手那边打过来
				m = t.sc_from
			fire(m, p, a, float(t.len), now, 0.95 if ib(e) else 0.75)
			shake(3.0 if ib(e) else 2.0)
			for i in 9:   # 弹道两边的地给气浪掀起一溜土
				var s: float = 150.0 + 90.0 * float(i) + float(h2(sd, i) % 40)
				var c: Vector2 = p + d * s
				if s < float(t.len) and seen(c, 30.0):
					clod(c, 2, d.orthogonal() * (1.0 if i % 2 else -1.0), 120.0, 150.0, DUST.slice(1))
			if t.get("sc_graze", false):
				for i in 4:
					var c: Vector2 = p + d * (170.0 + 140.0 * float(i))
					if seen(c, 40.0):
						stars.append([c, now + FLY * 0.5, sd + i, 34.0, 0.9])
						puff(c + Vector2(0, 14), now + 0.06, 0.5)
		"lob":
			blast(p, now)
			scorch(p, now, 2.6)
			stars.append([p, now, sd, float(t.r) * 0.95, 1.6])
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 24.0, "r1": float(t.r), "t0": now, "dur": 0.34, "sd": sd})
			hit.light(p, 170.0, LIGHT, 0.3)
			hit.sparks(p, 22, Color(FIRE[2]) * 1.3, float(t.r) * 0.6)
			clod(p, 12, Vector2.ZERO, 250.0, 330.0, [DUST[2], DUST[3], DARK[1]])
			for i in 5:
				var h: int = h2(sd, i)
				burn(gp(p, float(t.r) * (0.25 + float(h % 50) / 100.0), TAU * (float(i) + float(h / 50 % 60) / 100.0) / 5.0) + Vector2(0, 6), now + 0.12 + 0.02 * float(i), 1.5)
			shake(4.0)
		"pot":
			puff(p + Vector2(0, 14), now, 0.6, Vector2(0, -26))
			puff(p + Vector2(-16, 6), now + 0.03, 0.55, Vector2(-16, -14))
			puff(p + Vector2(15, 10), now + 0.05, 0.6, Vector2(18, -18))
			hit.boom(p + Vector2(0, -4), float(t.r) * 1.15, now, sd, [FIRE[0], FIRE[1], FIRE[3]])
			scorch(p, now, 1.6)
			hit.light(p, 90.0, LIGHT, 0.25)
			clod(p, 5, Vector2.ZERO, 170.0, 220.0, [DUST[2], DARK[1]])
			shake(2.0)
		"sword":
			arcs.append({"p": p + Vector2(0, -6), "a": t.ang, "half": float(t.half), "r": float(t.r), "t0": now, "s": -1.0 if cos(float(t.ang)) < 0.0 else 1.0})
			var d := Vector2.from_angle(float(t.ang))
			clod_line(p + d.rotated(-float(t.half) * 0.7) * float(t.r) * 0.86, p + d.rotated(float(t.half) * 0.7) * float(t.r) * 0.86, 40.0, 110.0, DUST.slice(1))
			hit.sparks(p + d * float(t.r) * 0.7, 6, STEEL[0], 30.0)
			kick = {"d": d * 0.8, "t0": now}
			if ib(e):   # 他这一剑是从头顶劈到地上的
				stars.append([p + d * float(t.r) * 0.62, now, sd, 56.0, 0.9])
				shake(3.0)
			else:
				shake(2.0)
		"lunge":
			var d: Vector2 = (p - e.pos).normalized() if p.distance_to(e.pos) > 2.0 else Vector2(side(e), 0.0)
			stabs.append([p + Vector2(0, -26) - d * (float(t.r) + 6.0), d.angle(), now])   # 剑光正好穿过那一圈：画到哪就打到哪
			stars.append([p, now + 0.02, sd, float(t.r) * 0.8, 1.0])
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 14.0, "r1": float(t.r), "t0": now, "dur": 0.3, "sd": sd})
			hit.sparks(p, 10, STEEL[0], 30.0)
			hit.light(p, 80.0, Color(0.86, 0.92, 1.0), 0.18)
			clod(p, 9, d, 220.0, 240.0, DUST.slice(1))
			shake(3.0)
		"ring":
			var gs: Array = t.get("gaps", [t.gap_ang])
			for i in gs.size():   # 三个缺口中间各打出去一炮：身子转着，一波换一个方向先响
				var a: float = float(gs[i]) + TAU / float(gs.size()) * 0.5
				var m: Vector2 = p + Vector2(cos(a) * 38.0, sin(a) * 28.0 - 30.0)
				flash(m, a, now + 0.03 * float((i + int(t.wave)) % 3))
				for z in 3:
					puff(m + Vector2.from_angle(a) * (20.0 + 30.0 * float(z)) + Vector2(0, 26), now + 0.04 * float(z) + 0.02, 0.6, Vector2.from_angle(a) * 34.0 + Vector2(0, -14))
			hit.light(p, 170.0, LIGHT, 0.2)
			kick = {"d": Vector2(1.0 if int(t.wave) % 2 else -1.0, 0.0), "t0": now}
			shake(2.0)
		"clear":
			for i in 12:   # 一圈火药烟往外冲，缺口里没有
				var a: float = TAU * (float(i) + float(h2(sd, i) % 60) / 100.0) / 12.0
				if absf(angle_difference(float(t.gap_ang), a)) > float(t.gap_half) + 0.12:
					puff(gp(p, float(t.r) * 0.7, a) + Vector2(0, 12), now + 0.01 * float(i % 4), 0.6, gp(Vector2.ZERO, 70.0, a) + Vector2(0, -8))
			flash(gun(e, 0.0 if side(e) > 0.0 else PI), 0.0 if side(e) > 0.0 else PI, now)
			hit.light(p, 150.0, LIGHT, 0.2)
			shake(2.0)
		"scatter":
			var a: float = t.ang
			var m: Vector2 = feet(e) + Vector2(46.0 * (-1.0 if cos(a) < 0.0 else 1.0), -86.0)
			for z in 3:
				flash(m, a + (float(z) - 1.0) * 0.42, now + 0.012 * float(z))
				puff(m + Vector2.from_angle(a + (float(z) - 1.0) * 0.5) * 40.0 + Vector2(0, 26), now + 0.05, 0.7, Vector2.from_angle(a + (float(z) - 1.0) * 0.5) * 50.0 + Vector2(0, -14))
			for z in 12:
				spark(m, Vector2.from_angle(a + float(h2(sd, z) % 200) / 100.0 - 1.0) * (220.0 + float(h2(sd, z + 20) % 160)), now, 0.3)
			hit.light(m, 160.0, LIGHT, 0.2)
			kick = {"d": Vector2(-side(e), 0.0), "t0": now}
			shake(3.0)
		"aim":
			if ib(e):
				var m: Vector2 = gun(e, float(t.ang))
				flash(m, float(t.ang), now)
				for z in 3:
					puff(m + Vector2.from_angle(float(t.ang)) * (16.0 + 26.0 * float(z)) + Vector2(0, 26), now + 0.04, 0.7, Vector2(0, -22))
				hit.light(m, 150.0, LIGHT, 0.2)
				kick = {"d": Vector2(-side(e), 0.0), "t0": now}
				shake(3.0)


## ==== 他本人 ====
func _watch(e: Dictionary, now: float) -> void:
	for p in e.get("sc_pop", []):   # 弹着点炸开
		puff(p + Vector2(0, 6), now, 0.45)
		hit.sparks(p, 6, Color(FIRE[2]) * 1.3, 14.0)
		for i in 3:
			burn(p + Vector2(float(h2(int(p.x), i) % 26) - 13.0, float(h2(int(p.y), i) % 12) - 2.0), now + 0.03 * float(i), 0.7)
	for p in e.get("sc_spit", []):   # 火里崩出一粒铁砂
		spark(p + Vector2(0, -14), Vector2(float(h2(int(p.x), 3) % 60) - 30.0, -90.0), now, 0.45)
		flash(p + Vector2(0, -12), -PI * 0.5 + float(h2(int(p.y), 5) % 80 - 40) / 60.0, now, true)
	e.erase("sc_pop")
	e.erase("sc_spit")
	var left: float = INF
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and str(t.act) != "saint_volley" and t.get("lock", true):
			left = minf(left, float(t.dur) - float(t.t))
	body_feel(e, now, left, INF)
	var f: Vector2 = feet(e)
	if float(e.get("sc_hop", -9.0)) > float(e.get("cr_hop", -9.0)):   # 朝脚前开一炮，把自己推出去
		e["cr_hop"] = e.sc_hop
		e["cr_hopd"] = -(e.get("kb", Vector2.LEFT) as Vector2).normalized()
		var d: Vector2 = e.cr_hopd
		var m: Vector2 = f + Vector2(signf(d.x) * 42.0, -45.0)
		flash(m, atan2(0.9, signf(d.x)), now)
		for i in 4:
			puff(f + d * (40.0 + 22.0 * float(i)) + Vector2(0, 14.0 - 8.0 * float(i % 2)), now + 0.02 * float(i), 0.7, d * 26.0 + Vector2(0, -20))
		scorch(f + d * 56.0, now, 1.8)
		clod(f + d * 50.0, 8, d, 180.0, 220.0, DUST.slice(1))
		hit.light(m, 130.0, LIGHT, 0.22)
		shake(2.0)
	var v: float = (e.get("kb", Vector2.ZERO) as Vector2).length()
	if v > 90.0 and now > float(e.get("cr_ft", 0.0)):   # 靴子蹭着地滑：一路带起土
		e["cr_ft"] = now + 0.055
		puff(f + Vector2(0, 10) - (e.kb as Vector2).normalized() * 12.0, now, 0.45, Vector2(0, -8))
		clod(f, 2, -(e.kb as Vector2).normalized(), 90.0, 110.0, DUST.slice(1))
	var ch: bool = float(e.get("channel", 0.0)) > 0.0
	if ch:
		var n: int = maxi(1, int(e.get("rl_n", 1)))
		var x: float = (float(e.count_max) - float(e.channel) - 0.32) / maxf(0.1, float(e.count_max) - 0.72) * float(n)
		if int(floorf(x)) != int(e.get("cr_ld", -1)) and x >= 0.0 and x < float(n):   # 每塞一发，退出来一个空壳
			e["cr_ld"] = int(floorf(x))
			_throw(f + Vector2(side(e) * 27.0, -7.0), 1, Vector2(-side(e), 0.0), 90.0, 330.0, "casing")
			chunks[-1][0] = f + Vector2(side(e) * 27.0, 4.0)
	else:
		e.erase("cr_ld")
	if float(e.get("break_t", 0.0)) > 0.0:
		if not e.has("cr_brk"):   # 装到一半给撞开：弹撒了一地
			e["cr_brk"] = true
			_throw(f + Vector2(side(e) * 30.0, 0.0), 5, Vector2.ZERO, 170.0, 300.0, "casing")
			puff(f + Vector2(-18, 10), now, 0.5)
			puff(f + Vector2(20, 14), now + 0.04, 0.55)
			hit.boom(f + Vector2(0, -42), 50.0, now, _sd, [Color(1.2, 1.2, 1.2), STEEL[1], GOLD])
	else:
		e.erase("cr_brk")
	if int(e.get("gates_passed", 0)) != int(e.get("cr_gp", 0)):   # 过幕：竖剑行礼，灯焰猛地一涨
		e["cr_gp"] = int(e.get("gates_passed", 0))
		for i in 9:
			var a: float = TAU * (float(i) + float(h2(77, i) % 60) / 100.0) / 9.0
			puff(gp(f, 40.0, a) + Vector2(0, 12), now + 0.012 * float(i % 4), 0.8, gp(Vector2.ZERO, 56.0, a) + Vector2(0, -14))
		waves.append({"p": f, "a": 0.0, "half": PI, "r0": 20.0, "r1": 130.0, "t0": now, "dur": 0.4, "sd": 77})
		hit.light(lantern(e), 200.0, LIGHT, 0.5)
		for i in 14:
			var h: int = h2(78, i)
			spark(lantern(e), Vector2(float(h % 160) - 80.0, -60.0 - float(h / 160 % 120)), now, 0.5 + float(h / 9 % 40) / 100.0)
		shake(3.0)


## 出场：地上先涌起一片硝烟，一盏灯在烟里亮着往前走，人才从烟里出来
func _arrive(e: Dictionary, now: float) -> void:
	e["sfx_sink"] = -now - 0.42
	e["cr_in"] = now
	var f: Vector2 = feet(e)
	for i in 20:   # 从地上一层层涌上去，盖过帽顶
		var h: int = h2(21, i)
		var c: Vector2 = f + Vector2((float(i % 3) * 46.0 - 46.0) * (1.0 - 0.1 * float(i / 3)) + float(h % 30) - 15.0, 20.0 - 22.0 * float(i / 3) + float(h / 20 % 22))
		puff(c, now + 0.03 * float(i / 3) + 0.01 * float(h / 300 % 5), 1.0 + 0.06 * float(h / 70 % 4), Vector2(float(h / 40 % 60) - 30.0, -8.0 - float(h / 90 % 12)))
	for i in 6:
		var h: int = h2(22, i)
		puff(f + Vector2(float(i) * 34.0 - 85.0 + float(h % 14), 22.0 - 14.0 * float(i % 2)), now + 0.4 + 0.03 * float(i), 0.8, Vector2(float(h / 14 % 50) - 25.0, -10.0))
	hit.light(f + Vector2(0, -36), 120.0, LIGHT, 0.8)


func _gone(e: Dictionary, now: float) -> void:
	e.erase("sfx_off")
	e.erase("sfx_sq")
	for t in e.get("sc_squad", []):   # 他倒下，火铳手跟着退进烟里
		t.out = minf(float(t.out), now)
	if not e.get("dead", false):
		return
	for k in ["fire_lines", "embers"]:
		for x in e.get(k, []):
			x.until = minf(float(x.until), now + 0.7)
	rest.append([e, now + 1.6])
	var f: Vector2 = feet(e)
	for i in 7:
		var h: int = h2(31, i)
		puff(f + Vector2(float(i) * 26.0 - 78.0 + float(h % 12), 14.0 - 12.0 * float(i % 2)), now + 0.9 + 0.05 * float(i), 1.0, Vector2(float(h / 12 % 40) - 20.0, -22.0))
	for i in 16:
		var h: int = h2(32, i)
		spark(f + Vector2(float(h % 60) - 30.0, -20.0 - float(h / 60 % 62)), Vector2(float(h / 7 % 40) - 20.0, -36.0 - float(h / 90 % 40)), now + 1.0 + 0.05 * float(i), 1.0)


## 压在他身上的：灯、枪口的火星、头顶装了几发
func _glow(w, e: Dictionary, now: float) -> void:
	_flying(w, e, now)
	var u: float = now - float(e.get("cr_in", -9.0))
	if u < 0.75:   # 烟里先看见的那盏灯
		var l: Vector2 = lantern(e) + Vector2(side(e) * -26.0 * (1.0 - ease_out(u / 0.7)), 0.0)
		mid_at("mote", 0, l, glow)
		mid_at("mote", 1, l + Vector2(0, -8), glow)
	if ib(e) and int(e.get("gates_passed", 0)) >= 1 and int(now * 9.0) != int(e.get("cr_lm", -1)):   # 二幕：灯里的火压不住了
		e["cr_lm"] = int(now * 9.0)
		var h: int = h2(int(e.cr_lm), 17)
		spark(lantern(e) + Vector2(float(h % 9) - 4.0, 0.0), Vector2(float(h / 9 % 24) - 12.0, -40.0 - float(h / 300 % 30)), now, 0.55)
	for t in g.warns:   # 火绳：火星往枪口收，越近越亮
		if t.done or not is_same(t.owner, e) or not str(t.get("cr_own", "")) in ["gun", "scatter", "aim"] or t.has("sc_from") or (str(t.cr_own) == "aim" and not ib(e)):
			continue
		var left: float = float(t.dur) - float(t.t)
		if left > 0.55:
			continue
		var k: float = 1.0 - left / 0.55
		var m: Vector2 = gun(e, float(t.ang))
		for i in 5:
			var h: int = h2(int(t.cr_sd), i)
			var f: float = fmod(k * 1.6 + float(h % 100) / 100.0, 1.0)
			mid_at("mote", 2 - int(f * 2.9), m + Vector2.from_angle(float(h % 628) / 100.0) * 38.0 * (1.0 - f), glow)
		if k > 0.4:
			mid_at("mote", 0, m, glow)
		break
	var n: int = maxi(1, int(e.get("rl_n", 1)))
	var done: float = -1.0
	if float(e.get("channel", 0.0)) > 0.0:
		done = clampf((float(e.count_max) - float(e.channel) - 0.32) / maxf(0.1, float(e.count_max) - 0.72), 0.0, 1.0) * float(n)
		e["cr_ok"] = now
	elif now - float(e.get("cr_ok", -9.0)) < 0.4 and int(e.get("ammo", 0)) > 0:
		done = float(n)
	if done >= 0.0:   # 头顶一排弹位：装进去一发亮一发
		var c: Vector2 = feet(e) + Vector2(-float(n - 1) * 11.0, -148.0)
		for i in n:
			var q: Vector2 = snap(c + Vector2(22.0 * float(i), 0.0))
			var lit_up: bool = done >= float(i) + 0.55
			w.tb_quad(q + Vector2(-7, -13), q + Vector2(7, -13), q + Vector2(7, 11), q + Vector2(-7, 11), Color(0.05, 0.04, 0.07, 0.85))
			var body: Color = Color(1.2, 0.86, 0.4) if lit_up else Color(0.3, 0.27, 0.3)
			w.tb_quad(q + Vector2(-4, -3), q + Vector2(4, -3), q + Vector2(4, 8), q + Vector2(-4, 8), body)
			w.tb_quad(q + Vector2(-4, -5), q + Vector2(-2, -10), q + Vector2(2, -10), q + Vector2(4, -5), Color(1.2, 1.2, 1.25) if lit_up else Color(0.42, 0.4, 0.44))

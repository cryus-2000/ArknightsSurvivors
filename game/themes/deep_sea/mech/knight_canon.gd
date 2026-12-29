extends "res://scripts/render/canon/canon_sea.gd"
## 最后的骑士的画面（照原作改，docs/448 §17）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里他是徒步的银盔骑士，骑枪冲向波涛、跟巨浪搏斗；谁伤他谁受寒；倒下重生后才召来马身鱼尾的罗辛南特（PRTS、萌娘百科引《愚人号》）。
## 所以全场只有四样料：海水掀起来那一刻冻住的浪、他手里那支银枪、碎冰碎霜、罗辛南特的蓝紫鱼尾。
## 每一样东西都有来路：浪先是水面翻涌，再顶起来冻住，最后裂开碎掉；掷出去的是手里那支枪；掷完手是空的。没有一件是凭空出现、整件消失的。
## 认预警靠 act / skin（_kind），认完打上 cr_own，旧画法（boss_attack_draw、telegraph_draw、boss_beam）见了就让开。
## 小件烘在 fx/knight/canon.png（tools/knight_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const Mat = preload("res://scripts/render/final_boss_materials.gd")
const Bal = preload("res://scripts/core/balance.gd")
const PATH := "res://themes/deep_sea/fx/knight/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 32, 4],
	"wave": [0, 32, 52, 56, 5],
	"stone": [0, 192, 40, 58, 6],
	"spike": [380, 32, 28, 46, 3],
	"lance": [464, 34, 88, 14, 2],
	"chip": [464, 50, 12, 11, 6],
	"frost": [464, 62, 34, 18, 5],
	"swell": [0, 90, 60, 30, 4],
	"spray": [240, 90, 58, 54, 4],
	"tail": [472, 90, 84, 28, 2],
	"flame": [432, 146, 34, 44, 6],
	"mist": [0, 146, 72, 46, 6],
}
const FOOT := {"wave": Vector2(22, 51), "stone": Vector2(20, 53), "spike": Vector2(14, 42), "swell": Vector2(30, 25), "spray": Vector2(29, 49), "mist": Vector2(36, 40), "flame": Vector2(17, 42)}
const ROLL_H := 40.0       # 往前推的那道浪立多高（世界像素；队长约 80）
const LANCE := 172.0      # 银枪那一格多长（枪在格子里靠枪尖画，本身 73 格）

const SEA := [Color8(246, 253, 255), Color8(208, 234, 244), Color8(146, 198, 218), Color8(86, 152, 182), Color8(48, 104, 136), Color8(28, 70, 98), Color8(15, 42, 62)]
const VIO := [Color8(214, 216, 255), Color8(152, 158, 255), Color8(90, 98, 216), Color8(57, 66, 158), Color8(32, 36, 96)]
const BITS := [Color8(246, 253, 255), Color8(208, 234, 244), Color8(146, 198, 218), Color8(48, 104, 136)]   # 崩起来的碎冰
const WET := [Color8(28, 70, 98), Color8(86, 152, 182), Color8(208, 234, 244)]                              # 溅在地上的水
const DARK := [Color8(8, 22, 34), Color8(28, 70, 98), Color8(146, 198, 218)]                                # 裂缝：芯、边、刚裂开时的边
const GLARE := Color(0.5, 0.95, 1.25)     # 打中时照在地上的冷光

var crests: Array = []     # 立着的浪 / 冰棱 {c: 格子, i, p, f: 翻不翻, t0, stay, sd, h: 跟着哪条判定（没了就碎）}
var rimes: Array = []      # 贴地的霜花 [点, 哪种, 几时, 几秒, 翻不翻]
var flights: Array = []    # 飞着的银枪 {a: 起点, b: 落点, t0, dur, up: 抛多高, stick: 扎住几秒, ang}
var falls: Array = []      # 推到头的浪正往下塌 {q: 那条线, t0, sd}
var rushes := {}           # 哪一只 → {t0, last: 上次起浪的点, n}
var steps := {}            # 哪一只 → 几时换了地方：散在雾里、再从雾里走出来
var stones := {}           # 冰柱 → [点, 几时立起来的]
var known := {}            # 在场的 → e
var hz: Array = []         # 在场的判定（上一帧）
var cold := {}             # 地上的霜格 → 深浅 0–1
var sheets := {}           # 冰面 → [几个点, 细分后的线]
var spins: Array = []      # 鱼尾扫过去的一片 {e, p, a, s, t0}
var mists: Array = []      # 海雾 [点, 几时, 几秒, 往哪飘, 翻不翻, 停在哪格之前]
var circ: Array = []       # 绕着他转的那圈浪里，压在他身前的几道（front 画）
var rising: Array = []     # 从浪里爬上来的小怪 [谁, 几时]
var hit_t := -9.0
var kick_id := -1


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"chip": true}
	hot = [SEA[0], SEA[2], SEA[4]]   # 裂开的地：白 → 冰蓝 → 深水


static func on() -> bool:
	return Bal.v("boss/knight_canon", 1.0) > 0.0


## 归这里画的敌人：终局的他，和同伴倒下后骑着马回来的那只精英（12-28：原来精英还是旧图旧特效）
static func mine(o) -> bool:
	return o is Dictionary and str(o.get("type", "")) in ["knight_boss", "knight"]


static func rider(e: Dictionary) -> bool:
	return str(e.type) == "knight"


## 个头不同，掀起来的水也跟着小
static func size_of(e: Dictionary) -> float:
	return 0.72 if rider(e) else float(e.get("cr_k", 1.0))


func wave_pal(_q: Dictionary) -> Array:
	return [Color(1.15, 1.22, 1.28), SEA[0], SEA[1], SEA[3], SEA[5]]


func busy() -> bool:
	return not (crests.is_empty() and falls.is_empty() and sprays.is_empty() and mists.is_empty() and swells.is_empty() and rimes.is_empty() and flights.is_empty() and waves.is_empty() and chunks.is_empty()
		and stars.is_empty() and stones.is_empty() and spins.is_empty() and cold.is_empty() and known.is_empty() and not hit.busy())


## 这条预警 / 判定是哪一招（空 = 不归这里画）
static func _kind(t: Dictionary) -> String:
	match str(t.get("act", "")):
		"dash": return "dash"
		"knight_drive": return "drive"
		"frost_track": return "track"
		"shot": return "lance"
		"knight_seed": return "seed"
		"knight_prism": return "prism"
		"knight_leap": return "leap"
		"knight_lap": return "lap"
		"": return "stake" if str(t.get("shape", "")) == "circle" and float(t.get("dmg", 0.0)) <= 0.0 else ""
		"final_attack":
			match str(t.get("skin", "")):
				"ice_thrust": return "thrust"
				"ice_field": return "sea" if str(t.shape) == "cone" else ("crush" if float(t.dmg) > 0.0 else "storm")
				"ice_lance": return "cleft" if str(t.shape) == "line" else "ring"
				"ice_wall": return "wall"
				"ice_wave": return "sweep"
				"crescent": return "breaker"
				"step": return "step"
				"spear": return "mist"
				"ice_javelin": return "javelin"
	return ""


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的骑士
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()
	vr = w.view_rect(0.0)
	own = feet(es[0]) if not es.is_empty() else Vector2.INF
	for t in g.warns:
		var o = t.get("owner")
		if not mine(o):
			continue
		if not t.has("cr_own"):
			t["cr_own"] = _kind(t)
			_sd += 1
			t["cr_sd"] = _sd * 37
		if t.done and t.cr_own != "" and not t.has("cr_b"):
			t["cr_b"] = true
			if not (str(t.act) == "final_attack" and g.bai.finals.cancelled(t)):
				_burst(o, t, now)
	for f in g.fx:
		if f.has("cr_own"):
			continue
		if f.kind == "knight_crash":
			f["cr_own"] = "crash"
			_crash(f.pos, float(f.get("r", 110.0)), now)
		elif f.kind == "final_impact" and f.get("owner") is Dictionary and str(f.owner.get("type", "")) == "knight_boss":
			f["cr_own"] = str(f.get("skin", ""))
	for e in es:
		if not known.has(int(e.id)):
			known[int(e.id)] = e
			if float(e.get("age", 9.0)) < 0.5:
				_arrive(e, now)
		_watch(e, now)
	for id in known.keys():
		var e: Dictionary = known[id]
		if e.get("dead", false) or not es.any(func(x): return is_same(x, e)):
			_down(e, now)
			known.erase(id)
			rushes.erase(id)
			if steps.erase(id):
				e.erase("sfx_sink")
	while not rising.is_empty() and now - float(rising[0][1]) > 0.45:
		(rising.pop_front()[0] as Dictionary).erase("dcs")
	_mate_see(now)
	_sheets(w, now)
	_cold(w, es, now)
	_rimes(now)
	_warns(w, now)


func mid(w, es: Array, now: float) -> void:
	w.tb_flush()
	# 前面压着队长的那些在 ground 开头清过了
	for e in es:
		if not rider(e):
			_aura(e, now)
	stars_draw(w, now, DARK)
	_waves(w, now)
	_spins(w, now)
	for e in es:
		if not rider(e):
			_storm(w, e, now)
		_rush(w, e, now)
	if not mate.is_empty():
		_rush(w, mate, now)
	_hazards(w, now)
	_falls(now)
	w.tb_flush()
	_swells(now)
	for e in es:
		if not rider(e):
			_stones(w, e, now)
	_crests(now)
	_sprays(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for q in circ:
		stand(q[0], q[1], q[2], FOOT.wave, lit(q[2]), q[3], q[4])
	circ.clear()
	_mists(now)
	w.tb_flush()
	for e in es:
		_edge(w, e, now)
	if not mate.is_empty():
		_edge(w, mate, now)
	_lances(w, now)
	w.tb_flush()


## 手里的枪从哪出去
static func hand(e: Dictionary, d: Vector2) -> Vector2:
	return e.pos + Vector2(signf(d.x) * 14.0 if absf(d.x) > 1.0 else 0.0, -4.0)


## ==== 小件 ====
## 起一道浪：way = 往哪边卷，big = 0 小 / 1 中 / 2 大；t0 可以是以后
func surge(p: Vector2, way: Vector2, big: int, t0: float, stay: float, h = null) -> void:
	if not seen(p, 200.0):
		return
	_sd += 1
	var hh: int = h2(_sd, int(p.x) + int(p.y) * 3)
	var i: int = [[4, 4, 2], [2, 1, 4], [0, 3, 1]][big][hh % 3]
	var fl: bool = way.x < 0.0 if absf(way.x) > 0.25 else hh / 3 % 2 == 0
	if crests.size() >= 150:
		_shatter(crests.pop_front(), t0)
	crests.append({"c": "wave", "i": i, "p": p, "f": fl, "t0": t0, "stay": stay + float(hh / 7 % 20) / 100.0, "sd": hh, "h": h, "big": big})
	if t0 > g.t + 0.1:
		return
	if big == 2 or hh / 5 % 4 == 0:
		rimes.append([p + Vector2(0, 3), hh / 11 % 5, t0, stay + 0.7, fl])


func spike(p: Vector2, t0: float, stay: float) -> void:
	_sd += 1
	var hh: int = h2(_sd, int(p.x))
	crests.append({"c": "spike", "i": hh % 3, "p": p, "f": hh / 3 % 2 == 0, "t0": t0, "stay": stay, "sd": hh, "h": null, "big": 1})


## 碎掉：掉一把碎冰，地上留一片霜
func _shatter(q: Dictionary, now: float) -> void:
	var p: Vector2 = q.p
	if not seen(p, 60.0):
		return
	var way := Vector2(-1.0 if q.f else 1.0, 0.2)
	var b: int = int(q.big)
	clod(p + Vector2(0, -6), 1 + b * 2, Vector2.ZERO, 120.0, 150.0 + 60.0 * float(b), BITS)
	if b > 0 or int(q.sd) % 3 == 0:
		_throw(p, 1 + b, way, 110.0, 190.0 + 50.0 * float(b), "chip")
	if int(q.sd) % 3 == 0:
		rimes.append([p + Vector2(0, 2), int(q.sd) / 5 % 5, now, 0.9, q.f])


func _crests(now: float) -> void:
	var keep: Array = []
	for q in crests:
		var u: float = now - float(q.t0)
		var gone: bool = q.h is Dictionary and not hz.any(func(x): return is_same(x, q.h))
		if u > 0.0 and (u >= float(q.stay) or gone):
			_shatter(q, now)
		else:
			keep.append(q)
	crests = keep
	crests.sort_custom(func(x, y): return x.p.y < y.p.y)
	for q in crests:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 120.0):
			continue
		var ft: Vector2 = FOOT[q.c]
		var p: Vector2 = q.p
		if float(q.stay) - u < 0.09:   # 要碎之前先绷一下
			p.x += PX if int(now * 40.0) % 2 == 0 else -PX
		stand(q.c, q.i, p, ft, lit(p), q.f, roundf((ft.y * (0.86 if q.c != "spike" else 1.0) + 2.0) * (1.0 - ease_out(u / 0.1))))


## 海雾：聚 → 满 → 撕开 → 剩几缕
func mist(p: Vector2, now: float, dur := 0.7, v := Vector2.ZERO) -> void:
	_sd += 1
	if seen(p, 120.0):
		mists.append([p, now, dur, v, _sd % 2 == 0])


func _mists(now: float) -> void:
	mists = mists.filter(func(q): return now - float(q[1]) < float(q[2]))
	for q in mists:
		var u: float = (now - float(q[1])) / float(q[2])
		if u < 0.0:
			continue
		var p: Vector2 = (q[0] as Vector2) + (q[3] as Vector2) * (now - float(q[1]))
		stand("mist", clampi(int(u * 6.4), 0, 5), p, FOOT.mist, Color(lit(p), [0.45, 0.62, 0.72, 0.66, 0.55, 0.4][clampi(int(u * 6.4), 0, 5)]), q[4])


func _rimes(now: float) -> void:
	rimes = rimes.filter(func(q): return now - float(q[2]) < float(q[3]))
	for q in rimes:
		var u: float = now - float(q[2])
		if u < 0.0:
			continue
		var al: float = ceilf(clampf(minf(u / 0.12, (float(q[3]) - u) / 0.35), 0.0, 1.0) * 4.0) / 4.0
		mid_at("frost", q[1], q[0], Color(lit(q[0]), al * 0.8), q[4])


## 立着往前推的一整道浪，从头到尾连着不断（用户 12-26：原来隔一段插一朵卷头浪，像一圈触手）。
## pts 从左到右（面朝推的方向时，从右手到左手），k = 立起来多少。判定线就在浪脚。
## 平色一层层铺，不贴花纹（现成的浪花格子是一颗颗等大的圆瓣，连起来像麻绳）：前沿厚薄不一的白沫 → 沫底一道影 → 透得见地面的身子 → 往上吸的水线 → 脚下推着的一线沫。
## 朝镜头推的那半圈看见迎面，背着镜头推的那半圈看见浪背；身子是透的，两面不叠着画
const BANDS := 8           # 每个点铺几层，一层两个顶点
var _rough := PackedFloat32Array()      # 一串起伏不大的随机数 0–1，边沿的厚薄都从这里取
var _ix := PackedInt32Array()           # 三角形的编号，每一段都一样，只算一次
var _lx := PackedInt32Array()

func _comber(pts: PackedVector2Array, now: float, sd: int, k := 1.0) -> void:
	var L := 0.0
	for i in pts.size() - 1:
		L += pts[i].distance_to(pts[i + 1])
	if L < 24.0 or k <= 0.02:
		return
	if _rough.is_empty():
		for i in 128:
			_rough.append((float(h2(i & 127, 5) % 100) * 0.72 + float(h2((i + 1) & 127, 5) % 100) * 0.28) / 100.0)
	var n: int = maxi(2, roundi(L / 20.0))
	while _ix.size() < n * BANDS * 6:
		var a: int = _ix.size() / (BANDS * 6) * BANDS * 2
		for q in BANDS:
			_ix.append_array([a, a + 1, a + BANDS * 2, a + 1, a + BANDS * 2 + 1, a + BANDS * 2])
			a += 2
	var o := PackedVector2Array()
	o.resize(n + 1)
	var at := 0
	var run := 0.0
	var sg: float = maxf(0.001, pts[0].distance_to(pts[1]))
	for i in n + 1:
		var want: float = L * float(i) / float(n)
		while run + sg < want and at < pts.size() - 2:
			run += sg
			at += 1
			sg = maxf(0.001, pts[at].distance_to(pts[at + 1]))
		o[i] = pts[at].lerp(pts[at + 1], clampf((want - run) / sg, 0.0, 1.0))
	var p := PackedVector2Array()
	p.resize((n + 1) * BANDS * 2)
	var cs := PackedColorArray()
	var lp := PackedVector2Array()
	var lc := PackedColorArray()
	var ph: float = float(sd % 63) * 0.1 - now * 2.0
	var row: Array = []
	var line := Color.WHITE
	var v := 0
	for i in n + 1:
		var c: Vector2 = o[i]
		if i % 4 == 0:   # 光照四个点取一次
			var m: Color = lit(c)
			var sh := Color(0.0, 0.03, 0.06, 0.30)
			var bk := Color(SEA[4] * m, 0.46)
			var up := Color(SEA[3] * m, 0.52)
			var lo := Color(SEA[4] * m, 0.42)
			var um := Color(SEA[6] * m, 0.62)
			var w1 := Color(SEA[1] * m, 0.96)
			var w0 := Color(SEA[0] * m, 1.0)
			row = [sh, sh, bk, Color(SEA[5] * m, 0.10), up, up, lo, lo, um, um, w1, w1, w0, w0, w1, w1]
			line = Color(SEA[1] * m, 0.72)
		cs.append_array(row)
		var fw: Vector2 = -(o[mini(n, i + 1)] - o[maxi(0, i - 1)]).normalized().orthogonal()
		var e: float = ease_out(clampf(float(mini(i, n - i)) * 0.22 + 0.10, 0.0, 1.0)) * k      # 两头收细
		var j: int = i + sd
		var r1: float = _rough[j & 127]
		var top: Vector2 = c + fw * 5.0 * e - Vector2(0, (ROLL_H + 8.0 * sin(float(i) * 0.47 + ph) + 5.0 * sin(float(i) * 1.17 + now * 3.0)) * e)
		var near: float = clampf(fw.y * 3.5 + 0.7, 0.0, 1.0)
		var foot: Vector2 = top.lerp(c + fw * 10.0 * e + Vector2(0, 2), near)
		var tail: Vector2 = top.lerp(c - fw * 20.0 * e, clampf(0.9 - fw.y * 3.5, 0.0, 1.0))
		var lip: float = (5.0 + 15.0 * r1 * r1) * e      # 白沫一处厚一处薄，厚的地方往下挂
		var mid: Vector2 = top.lerp(foot, 0.52 + 0.22 * _rough[(j * 3 + 7) & 127])
		p[v] = c - fw * 14.0 * e + Vector2(0, 8)
		p[v + 1] = c + fw * 10.0 * e + Vector2(0, 8)
		p[v + 2] = top
		p[v + 3] = tail
		p[v + 4] = top
		p[v + 5] = mid
		p[v + 6] = mid
		p[v + 7] = foot
		var hx := Vector2(fw.x * 3.0 * (1.0 - absf(fw.y)) * e, 0)      # 两侧那几段边沿快竖直了，横着也给点厚度，不然亮边断成虚线
		p[v + 8] = top + Vector2(0, lip) - hx
		p[v + 9] = p[v + 8] + Vector2(0, 4.0 * e) - hx * 0.6
		p[v + 10] = top + Vector2(0, lip * 0.55)
		p[v + 11] = p[v + 8]
		p[v + 12] = top + hx
		p[v + 13] = p[v + 10]
		p[v + 14] = foot - Vector2(0, (1.0 + 8.0 * _rough[(j + 40) & 127]) * e * near) - hx * near
		p[v + 15] = foot + Vector2(0, 2.0 * near) + hx * near
		v += BANDS * 2
		var bot: Vector2 = foot if near > 0.5 else tail
		var z: float = _rough[(j * 5 + 3) & 127]
		if j % 5 != 2:   # 水线：从浪脚往上吸到浪头，长短、快慢不一
			var y0: float = fposmod(z * 3.0 + now * (0.9 + 0.5 * z), 1.0) * 0.62
			if near < 0.5:   # 浪背下半截快透没了，水线只留在上半截，也淡一些
				y0 = 0.34 + y0 * 0.6
			var a0: Vector2 = bot.lerp(top, y0) + Vector2(-9.0 * (1.0 - y0), 0)
			var y1: float = minf(0.84, y0 + 0.22 + 0.30 * z)
			var a1: Vector2 = bot.lerp(top, y1) + Vector2(-9.0 * (1.0 - y1) + 5.0, 0)
			lp.append_array([a0, a0 + Vector2(4, 0), a1, a1 + Vector2(3, 0)])
			var lk: Color = line if near >= 0.5 else Color(line, line.a * 0.45)
			lc.append_array([lk, lk, lk, lk])
		elif e > 0.7:   # 浪顶甩出去的飞沫
			var y2: float = fposmod(z * 5.0 + now * 1.8, 1.0)
			var a2: Vector2 = top + fw * 14.0 * y2 - Vector2(0, 5.0 + 34.0 * y2 * (1.0 - y2))
			lp.append_array([a2, a2 + Vector2(4, 0), a2 + Vector2(0, 4), a2 + Vector2(4, 4)])
			lc.append_array([line, line, line, line])
	var dot: Vector2 = Vector2(float(cells.stone[0]) + 24.5, float(cells.stone[1]) + 14.5) / Vector2(tx.get_size())      # 冰柱雪顶上的一点纯白，平色都取它
	var uv := PackedVector2Array()
	uv.resize(p.size())
	uv.fill(dot)
	_tris(p, uv, cs, _ix.slice(0, n * BANDS * 6))
	if lp.is_empty():
		return
	while _lx.size() < lp.size() / 4 * 6:
		var a: int = _lx.size() / 6 * 4
		_lx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	uv.resize(lp.size())
	uv.fill(dot)
	_tris(lp, uv, lc, _lx.slice(0, lp.size() / 4 * 6))


func _tris(p: PackedVector2Array, uv: PackedVector2Array, cs: PackedColorArray, idx: PackedInt32Array) -> void:
	if not _bat.is_empty():
		_bat_add(p, uv, cs, idx)
		return
	if _rec != null:
		_rec.append([2, idx, p, cs, uv])
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), idx, p, cs, uv, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


## 推到头：整道浪往前倾着塌下去
func _falls(now: float) -> void:
	falls = falls.filter(func(x): return now - float(x.t0) < 0.28)
	for x in falls:
		var u: float = (now - float(x.t0)) / 0.28
		_comber(x.q, now, int(x.sd), 1.0 - u * u)


## 一支平飞的银枪：tip = 枪尖，icy = 裹着霜
func _lance_at(tip: Vector2, a: float, icy: bool, col := Color.WHITE, u0 := 0.0) -> void:
	var d := Vector2.from_angle(a)
	var hw: float = -14.0 if d.x >= 0.0 else 14.0
	strip(PackedVector2Array([tip - d * LANCE * (1.0 - u0), tip]), PackedFloat32Array([u0, 1.0]), "lance", 1 if icy else 0, hw, col, Vector2.ZERO, col == Color.WHITE)


## ==== 预警 ====
func rise(o: Dictionary, now: float) -> void:
	o["dcs"] = true      # 走整只画的路，才认得「往上升」
	o["sfx_sink"] = -now
	rising.append([o, now])
	swell(feet(o) + Vector2(0, 4), now, 0.42)
	spray(feet(o) + Vector2(0, 6), now + 0.1)


func _warns(w, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) == "":
			continue
		var o = t.owner
		if not mine(o):
			continue
		var ta: float = float(t.get("tell_after", 0.0))
		if float(t.t) < ta:
			continue
		_warn(w, o, t, clampf((float(t.t) - ta) / maxf(0.01, float(t.dur) - ta), 0.0, 1.0), int(t.cr_sd), now)
	w.tb_flush()




func _warn(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var rem: float = float(t.dur) - float(t.t)
	var kd: String = t.cr_own
	match kd:
		"dash", "drive":
			var hw: float = float(t.wid)
			_lane(w, p, a, float(t.len), hw, k, sd, _fill(k), true, HARM, COLD)
			_creep(w, p, a, float(t.len), k, sd, 4.0 + 2.0 * k)
			_arrows(w, p, a, float(t.len), hw * 0.62, k)
		"track":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_creep(w, p, a, float(t.len), k, sd, 4.0 + 3.0 * k)
			if rem <= 0.1 and not t.has("cr_pre"):   # 浪从枪尖底下一路窜到头，正好是结算那一下
				t["cr_pre"] = true
				_row(p, a, float(t.len), 30.0, 6.0, now + rem - 0.1, 0.1, 0.85, 0, sd)
		"cleft":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_creep(w, p, a, float(t.len), k, sd, 5.0 + 3.0 * k)
			if rem <= 0.08 and not t.has("cr_pre"):
				t["cr_pre"] = true
				_row(p, a, float(t.len), 40.0, 12.0, now + rem - 0.08, 0.08, 0.5, 1, sd)
		"thrust", "javelin":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, float(t.len), float(t.wid) * 0.7, k)
		"lance":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, float(t.len), 14.0, k)
			if rem <= 0.1 and not t.has("cr_pre"):   # 枪这时候已经出手，结算那一下正好扎到头
				t["cr_pre"] = true
				var d := Vector2.from_angle(a)
				flights.append({"a": hand(e, d) + d * 30.0, "b": p + d * float(t.len), "t0": now + rem - 0.1, "dur": 0.1, "up": 0.0, "stick": 0.45, "ang": a})
		"mist":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, float(t.len), float(t.wid) * 0.7, k)
			_creep(w, p, a, float(t.len), k, sd, 4.0)
		"step":   # 不伤人：海雾先流到要去的那边
			var b: Vector2 = t.destination
			var ft := Vector2(0, float(e.r) + 6.0)
			var n: int = int(t.get("cr_n", 0))
			while n < 7 and k > 0.1 + 0.11 * float(n):   # 先在脚边漫起来，再一团团贴着地淌过去，越靠那头越厚
				var h: int = h2(sd, n)
				var c: Vector2 = p + ft + Vector2(float(h % 60) - 30.0, float(h / 60 % 12) - 6.0) if n % 3 == 0 else (p + ft).lerp(b + ft, float(n) / 7.0) + Vector2(float(h % 30) - 15.0, 0)
				mist(c, now, 0.75 + float(h / 900 % 30) / 100.0, (b - p) * 0.25)
				n += 1
				t["cr_n"] = n
			if rem <= 0.2:   # 人散进去
				e["sfx_sink"] = clampf(1.0 - rem / 0.2, 0.01, 0.97)
				if not t.has("cr_pre"):
					t["cr_pre"] = true
					for i in 3:
						mist(p + ft + Vector2(float(i - 1) * 30.0, 4.0 - 8.0 * float(i % 2)), now + 0.03 * float(i), 0.6)
		"sea":
			_sector(w, t, k, sd)
		"crush":
			_ring_w(w, p, float(t.r), k, sd)
			_draw_in(w, p, float(t.r), k, sd)
			if rem <= 0.12 and not t.has("cr_pre"):   # 一圈浪从外头卷起来，往中间合
				t["cr_pre"] = true
				for i in 7:
					var a1: float = TAU * (float(i) + float(h2(sd, i) % 40) / 100.0) / 7.0
					var q: Vector2 = gp(p, float(t.r) * 0.86, a1)
					surge(q, p - q, 1 if i % 3 else 2, now + rem - 0.12 + 0.01 * float(i), 0.3)
		"storm":   # 不伤人：他脚下的水先转起来
			_draw_in(w, p, float(t.r), k, sd)
		"ring":
			_ring_w(w, p, float(t.r), k, sd)
			for i in 9:
				var a1: float = TAU * (float(i) + float(h2(sd, i) % 50) / 100.0) / 9.0
				_creep(w, gp(p, 14.0, a1), Vector2(cos(a1), sin(a1) * 0.8).angle(), float(t.r) * (0.5 + float(h2(sd, i + 9) % 30) / 100.0), k, sd + i, 4.0)
			w.tb_flush()
			for i in 5:
				var a1: float = TAU * (float(i) + float(h2(sd, i + 30) % 50) / 100.0) / 5.0
				if k > 0.35:
					_churn(gp(p, float(t.r) * 0.82, a1), (k - 0.35) / 0.65 * 0.8, now, i % 2 == 0)
		"wall":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), false, HARM, COLD)
			var vd: Vector2 = (t.velocity as Vector2).normalized()
			for i in 5:   # 箭头朝推过去的方向
				var f: float = fmod(k * 1.7 + float(i) * 0.37, 1.0)
				_chevron(w, p + Vector2.from_angle(a) * float(t.len) * (0.1 + 0.2 * float(i)) + vd * (40.0 + 120.0 * f), vd.angle(), 20.0, Color(COLD, 0.6 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
			w.tb_flush()
			for i in 13:   # 水沿着这条线一处处涌起来
				var h: int = h2(sd, i)
				var on_at: float = float(h % 45) / 100.0
				if k > on_at:
					_churn(p + Vector2.from_angle(a) * float(t.len) * (float(i) + 0.3 + float(h / 45 % 40) / 100.0) / 13.0 + vd.orthogonal() * float(h / 90 % 12), minf(1.0, (k - on_at) / (0.95 - on_at)), now, h % 2 == 0)
		"sweep":
			_annulus(w, t, k)
			if int(e.get("phase", 1)) == 2:
				_draw_in(w, p, 170.0, k, sd, VIO[1], VIO[3])
			else:
				_draw_in(w, p, 130.0, k, sd)
			if rem <= 0.12 and not t.has("cr_pre"):
				t["cr_pre"] = true
				spins.append({"e": e, "p": p, "a": float(t.get("gap_ang", a)), "s": 1.0 if cos(a) >= 0.0 else -1.0, "t0": now + rem - 0.12, "vio": int(e.get("phase", 1)) == 2, "sd": sd})
		"breaker":
			_arc_w(w, t, k, sd, now)
		"prism":   # 不伤人：枪扎过的地方长冰棱，长满就炸
			_churn(p + Vector2(0, 4), 0.25, now, sd % 2 == 0)
			var u: float = clampf(k * 1.25, 0.0, 1.0)
			var sh := Vector2(PX if rem < 0.15 and int(now * 40.0) % 2 == 0 else 0.0, 0)
			stand("spike", sd / 37 % 3, p + Vector2(0, 6) + sh, FOOT.spike, lit(p), sd / 37 % 2 == 0, roundf(44.0 * (1.0 - ease_out(u))))
		"seed", "leap", "lap":   # 不伤人：他要落在哪 / 枪要插在哪
			if kd == "seed" and str(t.get("strip", "")) == "throw" and rem <= 0.04 and not t.has("cr_pre"):   # 手里那支出去了，这一帧起就在天上
				t["cr_pre"] = true
				var d: Vector2 = p - e.pos
				flights.append({"a": hand(e, d) + d.normalized() * 72.0, "b": p, "t0": now, "dur": 0.55 + rem, "up": 52.0, "stick": 0.6, "ang": d.angle(), "land": sd})
			if kd != "seed" or str(t.get("strip", "")) != "chop":
				rim(w, disc(p, float(t.r), sd), 0.25 * k, SEA[3], SEA[1], true, 2.0)
			w.tb_flush()
			_churn(p + Vector2(0, 8), k * 0.85, now, sd % 2 == 0)
			if kd == "lap":
				for i in 3:
					_churn(gp(p, 44.0, TAU * (float(i) + 0.4) / 3.0), k * 0.5, now, i % 2 == 0)
		"stake":   # 碎石要顶上来的地方：水一涌一涌
			_churn(p + Vector2(0, 8), k, now, sd / 37 % 2 == 0)
	w.tb_flush()


## 沿一条路立起一排浪：gap = 隔多远，off = 往两边错开多少，run = 几秒窜到头
func _row(p: Vector2, a: float, L: float, gap: float, off: float, t0: float, run: float, stay: float, big: int, sd: int) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var n: int = maxi(2, int(L / gap))
	for i in n:
		var h: int = h2(sd, i + 15)
		var f: float = (float(i) + 0.35 + float(h % 40) / 100.0) / float(n)
		var s: float = 1.0 if i % 2 else -1.0
		surge(p + d * L * f + nv * s * off * (0.5 + float(h / 40 % 60) / 100.0) + Vector2(0, 5), d + nv * s * 0.6, big if h / 100 % 3 else maxi(0, big - 1), t0 + run * f, stay + 0.12 * f)


## 冻海的一瓣：里圈到场边，边连着不断；霜缝从里往外长
func _sector(w, t: Dictionary, k: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var hf: float = t.half
	var r0: float = float(t.get("inner_r", 0.0))
	if not t.has("cr_poly"):
		var o := PackedVector2Array()
		var q := PackedVector2Array()
		for i in 7:
			var a1: float = a + hf * (float(i) / 3.0 - 1.0)
			q.append(snap(p + Vector2.from_angle(a1) * Mat.field_radius(t, a1)))
			o.append(snap(p + Vector2.from_angle(a1) * r0))
		var ed: PackedVector2Array = q.duplicate()
		var bk: PackedVector2Array = o.duplicate()
		bk.reverse()
		ed.append_array(bk)
		var m: int = w.tb_mark()   # 外形不动：填色、暗边、亮边三块各抄一份，以后整块提交
		w.tb_band(o, q, Color(0, 0, 0, 0))
		var tri: Array = [w.tb_cut(m)]
		m = w.tb_mark()
		w.tb_lines(ed, Color(0, 0, 0, 0), 7.0, true)
		tri.append(w.tb_cut(m))
		m = w.tb_mark()
		w.tb_lines(ed, Color(0, 0, 0, 0), 3.0, true)
		tri.append(w.tb_cut(m))
		tri.append(Mat.field_radius(t, a))
		t["cr_poly"] = tri
	w.tb_solid(t.cr_poly[0], Vector2.ZERO, _fill(k))
	w.tb_solid(t.cr_poly[1], Vector2.ZERO, Color(0.02, 0.02, 0.05, 0.42 + 0.3 * k))
	w.tb_solid(t.cr_poly[2], Vector2.ZERO, Color(1.2, 1.2, 1.2) if k > 0.92 else HARM.lerp(COLD, clampf(k * 1.15, 0.0, 1.0)))
	var R: float = t.cr_poly[3]
	_creep(w, p + Vector2.from_angle(a) * r0, a, (R - r0) * 0.97, k, sd, 4.0 + 3.0 * k)
	for i in 2 if k > 0.35 else 0:
		var h: int = h2(sd, i)
		var a2: float = a + hf * (0.5 if i else -0.5)
		var x0: float = r0 + (R - r0) * (0.3 + 0.2 * float(h % 10) / 10.0)
		_creep(w, p + Vector2.from_angle(a2) * x0, a2, (R - x0) * 0.8, clampf((k - 0.35) / 0.65, 0.0, 1.0), h, 3.0)


## 往外推的那一圈要扫到哪：里圈、外圈连成一条，身后的缺口留着
func _annulus(w, t: Dictionary, k: float) -> void:
	var p: Vector2 = t.pos
	var gh: float = float(t.get("gap_half", 0.0))
	var a0: float = float(t.get("gap_ang", 0.0)) + gh
	var sp: float = TAU - 2.0 * gh
	var o := PackedVector2Array()
	var q := PackedVector2Array()
	var n := 48
	for i in n + 1:
		var a1: float = a0 + sp * float(i) / float(n)
		o.append(snap(gp(p, float(t.r), a1)))
		q.append(snap(gp(p, float(t.get("inner_r", 0.0)), a1)))
	for i in n:
		w.tb_quad(q[i], o[i], o[i + 1], q[i + 1], _fill(k * 0.6))
	q.reverse()
	o.append_array(q)
	rim(w, o, k, HARM, COLD)
	for i in 6:   # 往外赶的箭头
		var a1: float = a0 + sp * (float(i) + 0.5) / 6.0
		var f: float = fmod(k * 1.6 + float(i) * 0.29, 1.0)
		_chevron(w, gp(p, lerpf(float(t.get("inner_r", 0.0)), float(t.r), f), a1), Vector2(cos(a1), sin(a1) * g.combat.GROUND_Y).angle(), 20.0, Color(COLD, 0.6 * minf(1.0, minf(f, 1.0 - f) * 6.0)))


## 破浪：弧形的浪要从哪推到哪
func _arc(t: Dictionary, r: float, n: int) -> PackedVector2Array:   # 从 +half 到 −half：这样贴图的上沿朝外
	var c: Vector2 = t.pos - Vector2.from_angle(t.ang) * float(t.get("arc_back", 0.0))
	var o := PackedVector2Array()
	for i in n + 1:
		o.append(c + Vector2.from_angle(float(t.ang) + float(t.half) * (1.0 - 2.0 * float(i) / float(n))) * r)
	return o


func _arc_w(w, t: Dictionary, k: float, sd: int, now: float) -> void:
	var trav: float = g.bai.finals._accelerated_distance(t, float(t.life)) if t.has("accel") else float(t.get("speed", 0.0)) * float(t.get("life", 0.0))
	var d := Vector2.from_angle(t.ang)
	var a: PackedVector2Array = _arc(t, float(t.r) - float(t.wid), 14)
	var b: PackedVector2Array = _arc(t, float(t.r) + float(t.wid), 14)
	for i in b.size():
		b[i] = snap(b[i] + d * trav)
		a[i] = snap(a[i])
	for i in a.size() - 1:
		w.tb_quad(a[i], b[i], b[i + 1], a[i + 1], _fill(k * 0.75))
	var ed: PackedVector2Array = b.duplicate()
	a.reverse()
	ed.append_array(a)
	rim(w, ed, k, HARM, COLD)
	for i in 3:
		var f: float = fmod(k * k * 1.3 + k * 0.7 + float(i) / 3.0, 1.0)
		var m: PackedVector2Array = _arc(t, float(t.r), 4)
		for z in [1, 2, 3]:
			_chevron(w, m[z] + d * trav * (0.05 + 0.8 * f), t.ang, 26.0 if z == 2 else 18.0, Color(COLD, 0.6 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
	w.tb_flush()
	var m: PackedVector2Array = _arc(t, float(t.r), 7)   # 起浪的那条线上，水先涌起来
	for i in 7:
		var h: int = h2(sd, i)
		_churn(m[i].lerp(m[i + 1], float(h % 70) / 100.0), clampf(k * 1.1 - float(h / 70 % 20) / 100.0, 0.0, 1.0) * 0.9, now, h % 2 == 0)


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
		"dash", "drive":
			rushes[int(e.id)] = {"t0": now, "last": p, "n": 0, "a": a}
			spray(feet(e) - d * 22.0, now)
			clod(feet(e), 9, -d, 220.0, 220.0, BITS)
			hit.light(p, 150.0, GLARE, 0.25)
			shake(2.0)
		"track":
			_strike(e, d * 0.6, now, 2.0)
			hit.light(p + d * float(t.len) * 0.5, float(t.len) * 0.5, GLARE, 0.3)
			_row_end(p + d * float(t.len), d, now, sd, 40.0)
		"cleft":
			hit.light(p + d * float(t.len) * 0.5, 170.0, GLARE, 0.25)
			_row_end(p + d * float(t.len), d, now, sd, 50.0)
			shake(2.0)
		"thrust":
			_strike(e, d, now, 2.0)
			spray(p + d * 40.0 + Vector2(0, 8), now)
		"lance":
			var q: Vector2 = p + d * float(t.len)
			_strike(e, -d * 0.5, now, 2.0)
			spray(q + Vector2(0, 6), now)
			stars.append([q, now, sd, 56.0, 1.0])
			clod(q, 12, d, 240.0, 260.0, BITS)
			hit.light(q, 130.0, GLARE, 0.3)
			rimes.append([q, sd / 37 % 5, now, 1.2, false])
		"mist":
			_strike(e, d, now, 3.0)
			_row(p + d * 40.0, a, float(t.len) - 40.0, 52.0, 16.0, now, 0.05, 0.42, 1, sd)
			_row_end(p + d * float(t.len), d, now, sd, 56.0)
			hit.light(p + d * float(t.len) * 0.5, 240.0, GLARE, 0.25)
		"step":
			steps[int(e.id)] = now
			var b: Vector2 = (t.destination as Vector2) + Vector2(0, float(e.r) + 6.0)
			for i in 4:   # 那头的雾涌起来，他从里头走出来
				mist(b + Vector2(float(i) * 26.0 - 39.0, 5.0 - 9.0 * float(i % 2)), now - 0.1 + 0.02 * float(i), 0.62 + 0.05 * float(i % 3), Vector2(float(i) * 24.0 - 36.0, 0))
			clod(p + Vector2(0, float(e.r)), 6, Vector2.ZERO, 110.0, 150.0, BITS)
			hit.splat(p + Vector2(0, float(e.r)), 46.0, now, sd, WET, 0.9, 10)   # 原地留一滩水
		"sea":
			_sea(t, now, sd)
			if not t.has("cr_hit"):
				for o in g.warns:   # 八瓣一起结算：只震一次
					if o.done and str(o.get("cr_own", "")) == "sea":
						o["cr_hit"] = true
				_strike(e, Vector2.ZERO, now, 3.5)
				waves.append({"p": feet(e), "a": 0.0, "half": PI, "r0": 16.0, "r1": 120.0, "t0": now, "dur": 0.24, "sd": sd})
				hit.light(feet(e), 380.0, GLARE, 0.4)
		"crush":
			_strike(e, Vector2.ZERO, now, 3.0)
			spray(p + Vector2(0, 8), now)
			spray(p + Vector2(-26, 0), now + 0.03)
			spray(p + Vector2(24, 2), now + 0.05)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 10.0, "r1": float(t.r) * 1.05, "t0": now, "dur": 0.22, "sd": sd})
			stars.append([p, now, sd, float(t.r) * 0.95, 1.1])
			hit.splat(p, float(t.r) * 1.1, now, sd, WET, 1.1, 24)
			hit.light(p, 190.0, GLARE, 0.35)
			clod(p, 18, Vector2.ZERO, 260.0, 300.0, BITS)
		"storm":
			_strike(e, Vector2.ZERO, now, 2.5)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 20.0, "r1": 130.0, "t0": now, "dur": 0.28, "sd": sd})
			for i in 4:
				spray(gp(p, 58.0, TAU * (float(i) + 0.3) / 4.0), now + 0.04 * float(i))
		"ring":
			_strike(e, Vector2.ZERO, now, 2.5)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 20.0, "r1": float(t.r), "t0": now, "dur": 0.2, "sd": sd})
			hit.light(p, 230.0, GLARE, 0.35)
			var h = _haz_of(t)
			for i in 13:   # 一圈浪立住，从里往外卷；到时候一道一道裂开
				var h1: int = h2(sd, i)
				var a1: float = TAU * (float(i) + float(h1 % 50) / 100.0) / 13.0
				var q: Vector2 = gp(p, float(t.r) * (0.86 + float(h1 / 50 % 10) / 100.0), a1)
				surge(q + Vector2(0, 5), q - p, [2, 1, 1, 0][h1 / 7 % 4], now + 0.012 * float(h1 % 6), float(t.life) - 0.3 + 0.02 * float(i), h)
			for i in 9:
				var h1: int = h2(sd, i + 40)
				rimes.append([gp(p, float(t.r) * 0.72 * sqrt(float(h1 % 100) / 100.0), TAU * float(i) * 0.382), h1 / 100 % 5, now + 0.02 * float(i), float(t.life) + 0.1 * float(i % 4), i % 2 == 0])
		"wall":
			hit.light(p + d * float(t.len) * 0.5, 320.0, GLARE, 0.3)
			for i in 6:
				spray(p + d * float(t.len) * (float(i) + 0.5) / 6.0 + Vector2(0, 6), now + 0.02 * float(h2(sd, i) % 4))
			shake(2.5)
		"sweep":
			_strike(e, Vector2.ZERO, now, 3.5)
			stars.append([feet(e), now, sd, 84.0, 1.2])
			hit.light(p, 300.0, GLARE, 0.4)
			clod(feet(e), 16, Vector2.ZERO, 300.0, 260.0, BITS)
		"breaker":
			_strike(e, d, now, 3.0)
			var m: PackedVector2Array = _arc(t, float(t.r), 5)
			for i in 5:
				spray(m[i].lerp(m[i + 1], 0.5) + Vector2(0, 6), now + 0.015 * float(i % 3))
			hit.light(m[2], 260.0, GLARE, 0.3)
		"prism":
			spray(p + Vector2(0, 6), now)
			_throw(p, 3, Vector2.ZERO, 170.0, 230.0, "chip")
			clod(p, 6, Vector2.ZERO, 170.0, 200.0, BITS)
		"seed":
			if str(t.get("strip", "")) == "throw":
				_strike(e, Vector2.from_angle((p - (e.pos as Vector2)).angle()) * 0.5, now, 0.0)   # 落地那一下见 _lances
			else:
				spray(p + Vector2(0, 6), now)
				_strike(e, Vector2.ZERO, now, 2.0)
				_plant(p, now, sd)
		"lap":
			rushes[int(e.id)] = {"t0": now, "last": e.pos, "n": 0, "a": 0.0}
			spray(feet(e), now)
			clod(feet(e), 9, Vector2.ZERO, 220.0, 220.0, BITS)


## 枪尾 / 枪尖顿在地上：裂一圈，水往外推
func _plant(p: Vector2, now: float, sd: int) -> void:
	stars.append([p, now, sd, 70.0, 1.3])
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 12.0, "r1": 92.0, "t0": now, "dur": 0.22, "sd": sd})
	hit.light(p, 170.0, GLARE, 0.35)
	clod(p, 10, Vector2.ZERO, 220.0, 240.0, BITS)


## 一条路的尽头：那一下的爆
func _row_end(q: Vector2, d: Vector2, now: float, sd: int, r: float) -> void:
	spray(q + Vector2(0, 6), now)
	hit.boom(q, r, now, sd, [Color(1.15, 1.22, 1.28), SEA[1], SEA[3]])
	clod(q, 10, d, 240.0, 240.0, BITS)
	hit.frost_bits(q, 6, r * 0.5)


## 冻海：一瓣里从里往外一排排顶起来，越往外越大，然后先后裂掉
func _sea(t: Dictionary, now: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var R: float = Mat.field_radius(t, a)
	var x: float = float(t.get("inner_r", 0.0)) + 26.0
	var i := 0
	while x < R - 14.0:
		var h: int = h2(sd, i)
		var wide: float = x * tan(float(t.half))
		var a1: float = a + float(t.half) * (float(h % 100) / 50.0 - 1.0) * 0.62
		var q: Vector2 = p + Vector2.from_angle(a1) * x
		surge(q + Vector2(0, 4), Vector2.from_angle(a), 0 if x < 130.0 else (1 if x < 260.0 or h / 100 % 2 else 2), now + 0.1 * x / R, 0.36 + 0.24 * x / R)
		if wide > 46.0:
			var a2: float = a - (a1 - a) * 0.9 + 0.02
			surge(p + Vector2.from_angle(a2) * (x + 24.0), Vector2.from_angle(a), h / 200 % 2, now + 0.1 * x / R + 0.03, 0.34 + 0.24 * x / R)
		x += 46.0 + float(h / 10 % 34)
		i += 1


## 撞碎：冰柱、场边、落地都是这一下，r = 多大
func _crash(p: Vector2, r: float, now: float) -> void:
	_sd += 1
	var sd: int = _sd * 41
	if r < 40.0:   # 冰棱自己炸开（_burst 里已经溅过水）
		hit.boom(p, r * 1.4, now, sd, [Color(1.15, 1.22, 1.28), SEA[1], SEA[3]])
		return
	stars.append([p, now, sd, r * 0.9, 1.5])
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 14.0, "r1": r * 1.25, "t0": now, "dur": 0.26, "sd": sd})
	hit.splat(p, r * 1.3, now, sd, WET, 1.3, 30)
	hit.light(p, r * 2.2, GLARE, 0.45)
	clod(p, int(r * 0.22), Vector2.ZERO, 320.0, 330.0, BITS)
	_throw(p, int(r * 0.07), Vector2.ZERO, 240.0, 320.0, "chip")
	spray(p + Vector2(0, 8), now)
	for i in 6:
		var h: int = h2(sd, i)
		var a: float = TAU * (float(i) + float(h % 60) / 100.0) / 6.0
		var q: Vector2 = gp(p, r * (0.6 + float(h / 60 % 30) / 100.0), a)
		surge(q, q - p, 1 if r > 90.0 and i % 2 else 0, now + 0.03 + 0.01 * float(i), 0.36)
		if i % 2:
			spray(gp(p, r * 0.42, a), now + 0.03 * float(i % 3))
	shake(3.5 if r > 90.0 else 2.5)


## ==== 判定还在走的那些 ====
func _haz_of(t: Dictionary):
	for h in g.bai.finals.hazards:
		if int(h.get("cr_sd", -1)) == int(t.cr_sd):
			return h
	return null


## 刚顶出来的浪立起来多少（0.16 秒长满）
func _grown(h: Dictionary, now: float) -> float:
	if not h.has("cr_t0"):
		h["cr_t0"] = now
	return ease_out(clampf((now - float(h.cr_t0)) / 0.16, 0.12, 1.0))


func _hazards(w, now: float) -> void:
	var live: Array = []
	for h in g.bai.finals.hazards:
		if h.get("owner") is Dictionary and str(h.owner.get("type", "")) == "knight_boss":
			if not h.has("cr_own"):   # 同一帧里刚生成、预警还没来得及认
				h["cr_own"] = _kind(h)
				h["cr_sd"] = int(h.get("cr_sd", 0))
			live.append(h)
	for h in hz:
		if not live.any(func(x): return is_same(x, h)):
			_gone(h, now)
	hz = live
	for h in hz:
		var d := Vector2.from_angle(h.ang)
		match str(h.cr_own):
			"thrust":
				var tip: Vector2 = h.pos + d * float(h.len)
				if not seen(tip, 260.0):
					continue
				_prow(w, tip, h.ang, 0.62, now)
				_streaks(w, tip - d * 40.0, h.ang, 130.0, 20.0, now, int(h.cr_sd), 5)
				if (tip as Vector2).distance_to(h.get("cr_l", h.pos)) > 44.0:
					h["cr_l"] = tip
					h["cr_n"] = int(h.get("cr_n", 0)) + 1
					var s: float = 1.0 if int(h.cr_n) % 2 else -1.0
					surge(tip - d * 34.0 + d.orthogonal() * s * 24.0 + Vector2(0, 5), d.orthogonal() * s + d * 0.4, 0, now, 0.26)
			"javelin":
				if seen(h.pos, 300.0):
					var tip: Vector2 = h.pos + d * (float(h.len) + 8.0)
					w.tb_quad(tip + Vector2(0, 3), h.pos + d.orthogonal() * 5.0, h.pos - d * 50.0, h.pos - d.orthogonal() * 5.0, Color(0.0, 0.03, 0.06, 0.35))
					_streaks(w, h.pos + Vector2(0, -14), h.ang, 150.0, 9.0, now, int(h.cr_sd), 4)
			"wall":
				var vd: Vector2 = (h.velocity as Vector2).normalized()
				var p0: Vector2 = h.pos
				var p1: Vector2 = h.pos + d * float(h.len)
				if (p1 - p0).normalized().dot(vd.orthogonal()) < 0.0:   # 贴图上沿要朝着推的方向
					var z: Vector2 = p0
					p0 = p1
					p1 = z
				var q := PackedVector2Array()
				for i in 13:   # 浪不是一条直线：几处冲得靠前一点（判定还是那条线）
					var x: float = float(i) / 12.0
					q.append(p0.lerp(p1, x) + vd * (4.0 * sin(x * 17.0 + float(h.cr_sd)) + 3.0 * sin(x * 41.0 + now * 5.0)))
				w.tb_flush()
				_comber(q, now, int(h.cr_sd), _grown(h, now))
			"breaker":
				var q: PackedVector2Array = _arc(h, float(h.r), 16)
				w.tb_flush()
				_comber(q, now, int(h.cr_sd), _grown(h, now))
			"sweep":
				var gh: float = float(h.get("gap_half", 0.0))
				var a0: float = float(h.get("gap_ang", 0.0)) - gh
				var sp: float = TAU - 2.0 * gh
				var r: float = maxf(30.0, float(h.r) - 20.0)
				var n: int = clampi(int(r / 12.0), 14, 44)
				var q := PackedVector2Array()
				for i in n + 1:   # 从大角到小角：上沿朝外
					q.append(gp(h.pos, r, a0 - sp * float(i) / float(n)))
				w.tb_flush()
				_comber(q, now, int(h.cr_sd), _grown(h, now) * clampf(r / 110.0, 0.45, 1.0))
			"ring":
				var u: float = float(h.age)
				var dd: PackedVector2Array = disc(h.pos, float(h.r), int(h.cr_sd))
				fan_fill(w, h.pos, dd, Color(SEA[5], 0.34 * minf(1.0, u / 0.12)))
				rim(w, dd, 0.8, HARM, COLD, true, 2.0)


## 走到头 / 撞上了 / 被打断：碎
func _gone(h: Dictionary, now: float) -> void:
	var d := Vector2.from_angle(h.ang)
	var sd: int = int(h.get("cr_sd", 0))
	match str(h.cr_own):
		"thrust":
			_row_end(h.pos + d * float(h.len), d, now, sd, 44.0)
			_throw(h.pos + d * float(h.len), 3, d, 200.0, 200.0, "chip")
		"javelin":
			var q: Vector2 = h.pos + d * float(h.len)
			_row_end(q, d, now, sd, 36.0)
			_throw(q, 4, d, 220.0, 220.0, "chip")
		"wall", "breaker", "sweep":
			var q: PackedVector2Array
			if h.cr_own == "wall":
				q = PackedVector2Array([h.pos, h.pos + d * float(h.len)])
			elif h.cr_own == "breaker":
				q = _arc(h, float(h.r), 12)
			else:
				q = PackedVector2Array()
				var gh: float = float(h.get("gap_half", 0.0))
				for i in 25:
					q.append(gp(h.pos, float(h.r) - 20.0, float(h.get("gap_ang", 0.0)) + gh + (TAU - 2.0 * gh) * float(i) / 24.0))
			var fw: Vector2 = (h.velocity as Vector2).normalized() if h.cr_own != "sweep" else Vector2.ZERO
			if h.cr_own == "wall" and d.dot(fw.orthogonal()) < 0.0:   # 和 _hazards 里同一个走向
				q.reverse()
			elif h.cr_own == "sweep":
				q.reverse()
			falls.append({"q": q, "t0": now, "sd": sd})   # 整道往前塌下去，碎沫飞完就没；不立水柱（立一排像手指）
			var pt: PackedVector2Array = along(q, 34.0)
			for i in pt.size():
				if not seen(pt[i], 80.0):
					continue
				var h1: int = h2(sd, i)
				var o: Vector2 = fw if fw != Vector2.ZERO else (pt[i] - (h.pos as Vector2)).normalized()
				clod(pt[i], 2 + h1 % 2, o, 190.0, 190.0, BITS)
				if h1 % 3 == 0:   # 地上留几片霜，慢慢化
					rimes.append([pt[i] + Vector2(0, 3), h1 / 11 % 5, now, 0.8, h1 / 7 % 2 == 0])
			hit.light(pt[pt.size() / 2], 260.0, GLARE, 0.25)


## ==== 人 ====
## 走到哪了：冲着、绕着场跑着
func _dashing(e: Dictionary) -> bool:
	if rider(e) and float(e.get("dash_t", 0.0)) > 0.0:
		return true
	return bool(e.get("kb_self", false)) and (e.kb as Vector2).length() > 60.0 or e.has("kn_lap") and str(e.kn_lap.stage) != "wind" or e.has("kn_drive") and g.t >= float(e.kn_drive.go)


func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if not _dashing(e):
		rushes.erase(id)
	elif not rushes.has(id):
		rushes[id] = {"t0": now, "last": e.pos, "n": 0, "a": 0.0}
	if e.has("kn_leap"):
		var lp: Dictionary = e.kn_leap
		if not lp.has("cr_a"):
			lp["cr_a"] = true
			swell(feet(e), now, maxf(0.05, float(lp.t0) - now))
		elif now >= float(lp.t0) and not lp.has("cr_b"):   # 蹬地起跳
			lp["cr_b"] = true
			var f: Vector2 = feet(e)
			spray(f, now)
			clod(f, 12, (lp.a as Vector2) - (lp.b as Vector2), 240.0, 240.0, BITS)
			waves.append({"p": f, "a": 0.0, "half": PI, "r0": 10.0, "r1": 70.0, "t0": now, "dur": 0.2, "sd": id})
			shake(2.0)
	if float(e.get("kn_gate_t", -9.0)) > float(e.get("cr_gate", -9.0)):   # 过幕：枪举起来，四面的浪跟着立起来
		e["cr_gate"] = float(e.kn_gate_t)
		var f: Vector2 = feet(e)
		for i in 6:
			swell(gp(f, 92.0, TAU * (float(i) + float(h2(id, i) % 50) / 100.0) / 6.0), now, 0.3)
		for i in 9:
			var a: float = TAU * (float(i) + float(h2(id, i + 20) % 50) / 100.0) / 9.0
			var c: Vector2 = gp(f, 84.0 + float(h2(id, i + 40) % 40), a)
			surge(c, c - f, 2 if i % 3 == 0 else 1, now + 0.28 + 0.015 * float(i % 4), 0.6)
			if i % 2:
				spray(c, now + 0.28)
		waves.append({"p": f, "a": 0.0, "half": PI, "r0": 20.0, "r1": 170.0, "t0": now + 0.28, "dur": 0.28, "sd": id + 7})
	_reborn(e, now)
	# 本体：压低发抖、后坐、侧身那一下补成一道
	body_feel(e, now, _left(e, now), now - hit_t if kick_id == id else INF)
	if steps.has(id):
		var u: float = (now - float(steps[id]) - 0.05) / 0.16
		if u >= 1.0:
			steps.erase(id)
			e.erase("sfx_sink")
		else:
			e["sfx_sink"] = clampf(1.0 - u, 0.01, 0.97)
	elif rushes.has(id):
		var v: Vector2 = _going(e)
		e["sfx_trail"] = [[e.pos - v * 53.0, 0.26, SEA[3]], [e.pos - v * 31.0, 0.4, SEA[2]], [e.pos - v * 14.0, 0.55, SEA[1]]]
	elif e.has("sfx_trail"):
		e.erase("sfx_trail")


## 现在往哪边冲
func _going(e: Dictionary) -> Vector2:
	if rider(e) and float(e.get("dash_t", 0.0)) > 0.0:
		return e.dash_dir
	if e.has("kn_lap"):
		var q: Vector2 = e.pos - rushes.get(int(e.id), {}).get("was", e.pos)
		if q.length() > 0.5:
			rushes[int(e.id)]["dir"] = q.normalized()
		if rushes.has(int(e.id)):
			rushes[int(e.id)]["was"] = e.pos
			return rushes[int(e.id)].get("dir", Vector2(float(e.fx), 0))
	var v: Vector2 = e.get("kb", Vector2.ZERO)
	return v.normalized() if v.length() > 1.0 else Vector2(float(e.fx), 0)


func _left(e: Dictionary, now: float) -> float:
	var o := INF
	if now - hit_t < 0.3 and kick_id == int(e.id):
		return o
	if rider(e) and float(e.get("dash_w", 0.0)) > 0.0:
		return float(e.dash_w)
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and str(t.get("cr_own", "")) in ["dash", "drive", "track", "thrust", "lance", "mist", "sea", "crush", "sweep", "breaker", "wall"]:
			o = minf(o, float(t.dur) - float(t.t))
	return o


## 冲锋：枪尖劈开海面，两边翻起来的浪当场冻住，过去之后一道一道裂掉
func _rush(w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if not rushes.has(id):
		return
	var r: Dictionary = rushes[id]
	var v: Vector2 = _going(e)
	var a: float = v.angle()
	var f: Vector2 = feet(e)
	var z: float = size_of(e)
	var tip: Vector2 = f + v * (70.0 if str(e.tex) in ["e_donq_ride", "e_donqe"] else 56.0) * z + Vector2(0, -6)
	var k: float = clampf((now - float(r.t0)) / 0.08, 0.3, 1.0)   # 头几帧长出来
	_streaks(w, f - v * 23.0 * z, a, 162.0 * k * z, 26.0 * z, now, id, 9 if z >= 1.0 else 6)
	_prow(w, tip, a, 0.73 * k * z, now)
	r["tip"] = tip
	r["z"] = z
	var nv: Vector2 = v.orthogonal()
	while f.distance_to(r.last) > 40.0:
		r.last = (r.last as Vector2).move_toward(f, 40.0) if f.distance_to(r.last) < 400.0 else f
		r.n = int(r.n) + 1
		var h: int = h2(id, int(r.n))
		if z < 0.7:   # 跟着走的那位：立着的浪比他还高，只留地上的霜和崩起来的碎冰
			if int(r.n) % 2:
				rimes.append([(r.last as Vector2) + nv * (float(h % 21) - 10.0), h / 21 % 5, now, 0.7, h / 105 % 2 == 0])
			clod(r.last, 2, -v, 150.0, 140.0, BITS)
			continue
		for s in [1.0, -1.0]:
			if z < 1.0 and (h / 5 + (1 if s > 0.0 else 0)) % 2:
				continue
			if (h / (3 if s > 0.0 else 7)) % 5 == 0:
				continue
			surge((r.last as Vector2) + nv * s * (34.0 + float(h % 12)) + Vector2(0, 5), nv * s + v * 0.35, [1, 0, 1, 2][h / (11 if s > 0.0 else 13) % 4] if z >= 1.0 else 0, now, 0.4)
		if int(r.n) % 2:
			clod(r.last, 2, -v, 160.0, 170.0, BITS)


## 冲着的时候压在最上面的：枪尖那道亮口子
func _edge(w, e: Dictionary, now: float) -> void:
	var r = rushes.get(int(e.id))
	if r is Dictionary and r.has("tip"):
		_tipglint(w, r.tip, _going(e).angle(), 0.8 * float(r.get("z", 1.0)), now)


## ==== 跟着走的他（猎潮的骑士，mod/knight.gd）====
## 身子由那边画，这里只画水、雾、碎冰：和终局同一套料，小一圈，不带伤人的红。判定在 mod/knight.gd，这里只看它记下来的 cues
const MATE := -77
var mate := {}       # 冲着的时候当成一只在场的骑士喂给 _rush / _edge
var mate_st := ""

func _mate_see(now: float) -> void:
	var k = g.knight
	var s: String = k.state if k.alive else ""
	if s != mate_st:
		mate_st = s
		var f0: Vector2 = k.foot()
		match s:
			"wind":
				_ripple(f0, 40.0, now, MATE, k.CHARGE_WIND)
			"charge":
				clod(f0, 8, -k.dash_dir, 190.0, 180.0, BITS)
				rushes[MATE] = {"t0": now, "last": f0, "n": 0, "a": 0.0}
	if s == "charge":
		mate = {"id": MATE, "type": "mate", "tex": "e_donqm", "pos": k.pos, "r": k.R, "kb": k.dash_dir * 100.0, "fx": k.face, "cr_k": 0.56}
	elif not mate.is_empty():
		mate = {}
		rushes.erase(MATE)
	for q in k.cues:
		if now - float(q[3]) > 0.2 or not seen(q[1], 120.0):
			continue
		var p: Vector2 = q[1]
		var d: Vector2 = q[2]
		_sd += 1
		match str(q[0]):
			"hit":   # 冲过去撞到的
				clod(p, 3, d, 210.0, 190.0, BITS)
				if _sd % 2:
					rimes.append([p + Vector2(0, 4), _sd / 2 % 5, now, 0.7, d.x < 0.0])
			"stab":   # 刺出去那一下：扇面就是打得到的范围
				waves.append({"p": p, "a": d.angle(), "half": 0.9, "r0": 24.0, "r1": 92.0, "t0": now, "dur": 0.2, "sd": _sd * 41})
				clod(p + d * 60.0, 5, d, 200.0, 190.0, BITS)
				hit.light(p + d * 50.0, 100.0, GLARE, 0.22)
			"sink", "fall", "leave":   # 没进水里 / 倒下 / 走进雾里
				var slow: float = {"sink": 0.9, "fall": 0.35, "leave": 0.4}[q[0]]
				swell(p, now, slow)
				for i in 3:
					var h: int = h2(_sd, i)
					mist(p + Vector2(float(i) * 30.0 - 30.0 + float(h % 12), 8.0 - 14.0 * float(i % 2)), now + slow * 0.3 * float(i), 0.8, Vector2(float(h / 12 % 24) - 12.0, -14.0))
				if str(q[0]) != "leave":
					spray(p + Vector2(0, 6), now + slow * 0.8)
					_ripple(p, 80.0, now + slow * 0.5, _sd, 0.6)
	k.cues.clear()


## 骑着马倒下：马先跪下去，停半秒，再沉进脚下的水里（docs/448 §17）
func _down(e: Dictionary, now: float) -> void:
	if not e.get("dead", false):
		return
	var f: Vector2 = feet(e)
	for q in g.fx:
		if str(q.get("name", "")) == "e_donq_ride_death" and not q.has("sink"):
			var lie: float = float(q.max) + 0.5
			q["sink"] = [lie, 1.6, 6.0, 58.0]
			q.max = lie + 1.6
			q.life = float(q.life) + 2.1
			q.erase("shatter")
			swell(f, now + lie - 0.2, 0.5)
			for i in 3:
				var h: int = h2(int(e.id), i + 40)
				mist(f + Vector2(float(i) * 34.0 - 34.0 + float(h % 12), 8.0 - 14.0 * float(i % 2)), now + lie + 0.4 * float(i), 0.9, Vector2(float(h / 12 % 24) - 12.0, -14.0))
			spray(f + Vector2(0, 6), now + lie + 1.2)


## 登场：水面涌起来，他从浪里站出来
func _arrive(e: Dictionary, now: float) -> void:
	var f: Vector2 = feet(e)
	if rider(e):   # 同伴沉下去的那片水里，他骑着马冲出来
		e["sfx_sink"] = -now - 0.3
		swell(f, now, 0.3)
		for i in 3:
			var c: Vector2 = gp(f, 40.0, TAU * float(i) / 3.0 + 0.6)
			surge(c, c - f, 0, now + 0.28 + 0.03 * float(i), 0.5)
		spray(f + Vector2(0, 6), now + 0.28)
		clod(f, 10, Vector2.ZERO, 200.0, 260.0, BITS)
		return
	e["sfx_sink"] = -now - 0.3   # 先涌水、起雾，再从水里站起来
	for i in 5:
		var a: float = TAU * (float(i) + float(h2(17, i) % 50) / 100.0) / 5.0
		var c: Vector2 = gp(f, 44.0 + float(h2(19, i) % 30), a)
		swell(c, now + 0.03 * float(i), 0.3 - 0.03 * float(i))
		surge(c, c - f, 1 if i % 2 else 0, now + 0.3 + 0.02 * float(i), 0.55)
		var h: int = h2(43, i)
		mist(f + Vector2(float(i) * 30.0 - 60.0 + float(h % 14), 14.0 - 22.0 * float(i % 2)), now + 0.1 + 0.03 * float(i), 0.8, Vector2(float(h / 20 % 30) - 15.0, -20.0))
	spray(f + Vector2(0, 6), now + 0.3)
	spray(f + Vector2(-34, 2), now + 0.34)
	spray(f + Vector2(30, 4), now + 0.37)


## 重生：跪下 → 站起来举枪 → 四面的水往他脚下聚 → 一道大浪炸开，罗辛南特驮着他跃出来
func _reborn(e: Dictionary, now: float) -> void:
	var q = e.get("kn_re")
	if not q is Dictionary:
		return
	var u: float = now - float(q.t0)
	var f: Vector2 = feet(e)
	var n: int = int(q.get("cr_n", 0))
	while n < 9 and u >= 0.12 + 0.085 * float(n):   # 一处处涌起来，越来越近
		var a: float = TAU * float(n) * 0.382 + 0.5
		swell(gp(f, 128.0 - 11.0 * float(n), a), now, 0.95 - minf(0.9, 0.12 + 0.085 * float(n)) + 0.06)
		n += 1
		q["cr_n"] = n
	if u >= 0.7 and not q.has("cr_a"):   # 雾和水先合上来，把站着的他吞下去
		q["cr_a"] = true
		for i in 7:
			var h: int = h2(41, i)
			mist(f + Vector2(float(i % 4) * 44.0 - 66.0 + float(h % 18), 16.0 - 34.0 * float(i / 4) + float(h / 18 % 12)), now + 0.02 * float(i), 0.75, Vector2(float(h / 200 % 40) - 20.0, -26.0))
		for i in 5:
			spray(f + Vector2(float(i) * 34.0 - 68.0, 14.0 - 12.0 * float(i % 2)), now + 0.12 + 0.025 * float(i))
	if not q.has("cr_b"):
		if u >= 0.76:
			e["sfx_sink"] = clampf((u - 0.76) / 0.17, 0.01, 0.97)
	elif not q.has("cr_up"):
		q["cr_up"] = true
		e["sfx_sink"] = -now   # 换成骑马的他：从浪里往上跃出来
	if u >= 0.95 and not q.has("cr_b"):
		q["cr_b"] = true
		for i in 9:
			var a: float = TAU * (float(i) + float(h2(7, i) % 40) / 100.0) / 9.0
			var c: Vector2 = gp(f, 66.0 + float(h2(9, i) % 34), a)
			surge(c, c - f, 2 if i % 3 else 1, now + 0.01 * float(i % 4), 0.5)
			spray(gp(f, 40.0 + float(h2(3, i) % 40), a + 0.3), now + 0.02 * float(i % 4))
		spray(f + Vector2(0, 10), now)
		stars.append([f, now, 97, 150.0, 1.8])
		waves.append({"p": f, "a": 0.0, "half": PI, "r0": 20.0, "r1": 210.0, "t0": now, "dur": 0.34, "sd": 97})
		spins.append({"e": e, "p": e.pos, "a": PI * 0.5, "s": 1.0, "t0": now, "vio": true, "sd": 31})
		hit.splat(f, 170.0, now, 97, WET, 1.4, 40)
		hit.light(f, 420.0, Color(0.62, 0.8, 1.5), 0.6)
		clod(f, 30, Vector2.ZERO, 360.0, 420.0, BITS)
		_throw(f, 10, Vector2.ZERO, 280.0, 380.0, "chip")
		shake(4.0)
	if u >= 1.45 and not q.has("cr_c"):   # 落地
		q["cr_c"] = true
		_crash(f, 84.0, now)


## 半血以下身后烧起蓝火（原作半血以后身上那圈火焰一样的光）。从地里窜上来，不是一帧就有；沉进水里、散进雾里时跟着灭
func _aura(e: Dictionary, now: float) -> void:
	var low: bool = float(e.hp) <= float(e.maxhp) * 0.5 and not e.get("dead", false) and float(e.get("sfx_sink", 0.0)) == 0.0
	var k: float = move_toward(float(e.get("cr_au", 0.0)), 1.0 if low else 0.0, clampf(now - float(e.get("cr_au_t", now)), 0.0, 0.1) * (2.2 if low else 5.0))
	e["cr_au"] = k
	e["cr_au_t"] = now
	if k <= 0.0:
		return
	var f: Vector2 = feet(e)
	var ride: bool = str(e.tex) == "e_donq_ride"
	var n: int = 9 if ride else 5
	var wide: float = 59.0 if ride else 26.0
	for i in n:
		var h: int = h2(int(e.id) + 71, i)
		var x: float = (float(i) + 0.2 + float(h % 60) / 100.0) / float(n) * 2.0 - 1.0
		var p: Vector2 = f + Vector2(x * wide, -5.0 - (40.0 if ride else 22.0) * (1.0 - x * x) - float(h / 60 % 9))   # 中间的藏在身子后面、从背上冒头；放低了他一跃起来，脚下就露出一排火
		stand("flame", (int(now * 11.0) + h) % 6, p, FOOT.flame, Color(1.0, 1.05, 1.15, 0.78), h % 2 == 0, roundf(42.0 * clampf(1.0 - k * 1.3 + float(h / 600 % 30) / 100.0, 0.0, 1.0)))


## 海天风暴：他插住枪顶着，水绕着他转
func _storm(w, e: Dictionary, now: float) -> void:
	if not e.has("kn_roll_end") or now < float(e.kn_roll_end) - Bal.v("boss/knight_roll_t", 4.0):
		return
	var left: float = float(e.kn_roll_end) - now
	var k: float = clampf(minf((Bal.v("boss/knight_roll_t", 4.0) - left) / 0.3, left / 0.3), 0.0, 1.0)
	var c: Vector2 = e.pos + Vector2(0, 10)
	w.tb_flush()
	for i in 3:
		var a0: float = now * 2.6 + TAU * float(i) / 3.0
		var r: float = 88.0 + 7.0 * sin(now * 3.0 + float(i) * 2.0)
		var q := PackedVector2Array()
		for z in 9:   # 从大角到小角：白沫在外沿
			q.append(gp(c, r - 3.0 * float(z), a0 + 1.35 * k * (1.0 - float(z) / 8.0)))
		_front(q, int(now * 10.0) + i, 24.0 * k)
	for i in 7:
		var h: int = h2(int(e.id), i)
		var a0: float = now * (1.7 + float(h % 20) / 14.0) + TAU * float(i) * 0.382
		var q := PackedVector2Array()
		for z in 8:
			q.append(gp(c, (52.0 + float(h / 20 % 90)) + 4.0 * float(z), a0 - 0.11 * float(z)))
		rag(w, q, 0.0, 1.0, (3.0 + float(h / 7 % 4)) * k, h, [[1.0, Color(SEA[4], 0.8)], [0.5, SEA[1]]])
	w.tb_flush()
	for i in 8:   # 一圈立起来的浪追着往前扑，绕着他转：大小、远近、快慢都不同
		var h: int = h2(int(e.id) + 3, i)
		var a0: float = now * 2.2 + TAU * (float(i) + float(h % 45) / 100.0) / 8.0
		var p: Vector2 = gp(c, 92.0 + float(h / 45 % 5) * 7.0 + 5.0 * sin(now * 4.0 + float(i) * 1.7), a0)
		var up: float = clampf(k * 1.6 - float(i % 4) * 0.2, 0.0, 1.0)
		circ.append(["wave", [0, 2, 3, 4, 1, 2, 3, 4][i], p, sin(a0) > 0.0, roundf(44.0 * (1.0 - up))])
	circ.sort_custom(func(x, y): return x[2].y < y[2].y)
	for q in circ:
		if q[2].y < feet(e).y:   # 在他身后的先画，身前的压在他上面
			stand(q[0], q[1], q[2], FOOT.wave, lit(q[2]), q[3], q[4])
	circ = circ.filter(func(q): return q[2].y >= feet(e).y)
	if int(now * 5.0) != int((now - g.get_process_delta_time()) * 5.0):
		var a: float = float(h2(int(now * 5.0), 5) % 628) / 100.0
		spray(gp(c, 96.0, a), now)


## 尾巴 / 枪杆扫一圈：蓝紫的水幕贴着他甩出去（徒步时是枪带起来的水）
func _spins(w, now: float) -> void:
	spins = spins.filter(func(q): return now - float(q.t0) < 0.42)
	for q in spins:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var k: float = ease_out(u / 0.3)
		var c: Vector2 = q.p + Vector2(0, 8)
		var head: float = float(q.a) + float(q.s) * (0.5 + TAU * 0.92 * k)
		var ln: float = 2.7 * minf(1.0, u / 0.1) * clampf((0.42 - u) / 0.16, 0.0, 1.0)
		w.tb_flush()
		for lay in 2:
			var p := PackedVector2Array()
			var us := PackedFloat32Array()
			var hs := PackedFloat32Array()
			var r: float = (74.0 + 70.0 * k) * (1.0 if lay == 0 else 0.66)
			for z in 13:
				var x: float = float(z) / 12.0
				p.append(gp(c, r * (1.0 - 0.1 * x), head - float(q.s) * ln * x))
				us.append(fmod(x * 0.98, 1.0))
				hs.append(clampf(x * 5.0, 0.0, 1.0) * pow(1.0 - x, 0.6))
			if float(q.s) < 0.0:   # 上沿朝外：点要从大角走到小角
				p.reverse()
				us.reverse()
				hs.reverse()
			strip(p, us, "tail" if q.vio else "crest", lay, 30.0 if lay == 0 else 22.0, Color.WHITE, Vector2.ZERO, true, hs)


## ==== 银枪 ====
func _lances(w, now: float) -> void:
	for t in g.warns:   # 绕场掷的那几支：水雾在他手边先结成一支，再飞出去
		if t.done or str(t.get("cr_own", "")) != "javelin":
			continue
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var d := Vector2.from_angle(t.ang)
		var tip: Vector2 = t.pos + d * (70.0 - 26.0 * k * k) + Vector2(0, -40.0 + 26.0 * k * k)
		_lance_at(tip, t.ang, true, Color.WHITE, 1.0 - ease_out(k * 1.6))
		if k < 0.6:
			for i in 5:
				var h: int = h2(int(t.cr_sd), i)
				var f: float = fmod(k * 2.6 + float(i) * 0.2, 1.0)
				var c: Vector2 = snap(tip - d * LANCE * float(h % 100) / 100.0 * minf(1.0, k * 1.6) + Vector2.from_angle(float(h % 628) / 100.0) * 46.0 * (1.0 - f))
				w.tb_quad(c, c + Vector2(4, 0), c + Vector2(4, 4), c + Vector2(0, 4), SEA[h % 3])
			w.tb_flush()
	for h in hz:
		if str(h.cr_own) == "javelin" and seen(h.pos, 300.0):
			_lance_at(h.pos + Vector2.from_angle(h.ang) * (float(h.len) + 10.0) + Vector2(0, -14), h.ang, true)
	var keep: Array = []
	for q in flights:
		var u: float = now - float(q.t0)
		if u >= float(q.dur) + float(q.stick):
			_throw(q.b, 5, Vector2.ZERO, 130.0, 200.0, "chip")
			clod(q.b + Vector2(0, -10), 8, Vector2.ZERO, 130.0, 190.0, BITS)
			continue
		keep.append(q)
		if u < 0.0:
			continue
		var f: float = clampf(u / float(q.dur), 0.0, 1.0)
		var pos: Vector2 = (q.a as Vector2).lerp(q.b, f) + Vector2(0, -float(q.up) * 4.0 * f * (1.0 - f))
		if f < 1.0:
			var f2: float = minf(1.0, f + 0.05)
			var nx: Vector2 = (q.a as Vector2).lerp(q.b, f2) + Vector2(0, -float(q.up) * 4.0 * f2 * (1.0 - f2))
			var a: float = (nx - pos).angle() if float(q.up) > 0.0 and f < 0.98 else float(q.ang)
			_streaks(w, pos - Vector2.from_angle(a) * 60.0, a, 150.0, 7.0, now, 5, 4)
			w.tb_flush()
			_lance_at(pos, a, true)
		else:   # 扎在地上，颤两下
			if q.has("land"):
				spray((q.b as Vector2) + Vector2(0, 6), now)
				_plant(q.b, now, int(q.land))
				shake(2.5)
				q.erase("land")
			var j: float = 0.05 * sin((u - float(q.dur)) * 70.0) * maxf(0.0, 1.0 - (u - float(q.dur)) / 0.25)
			var down: Vector2 = Vector2(signf(cos(q.ang)) * 0.62 if absf(cos(q.ang)) > 0.1 else 0.3, 0.95).normalized()
			_lance_at((q.b as Vector2) + down * 14.0, down.angle() + j, false, Color.WHITE)
	flights = keep


## ==== 冰柱 ====
## 他要撞上哪一块（和 knight_boss 撞柱同一套距离）：那块先发抖、裂开，脚下一圈金边 = 引他撞上去对你有利
func _aimed(e: Dictionary) -> Vector2:
	for t in g.warns:
		if t.done or not is_same(t.owner, e) or str(t.get("cr_own", "")) != "dash":
			continue
		var a: Vector2 = t.pos
		var d := Vector2.from_angle(float(t.ang))
		var best := INF
		var o := Vector2.INF
		for s in e.get("stakes", []):
			if float(s.until) <= g.t or g.t < float(s.born):
				continue
			var c: Vector2 = Geometry2D.get_closest_point_to_segment(s.pos, a, a + d * float(t.len))
			if c.distance_to(s.pos) < float(e.r) + 22.0 and (c - a).dot(d) < best:
				best = (c - a).dot(d)
				o = s.pos
		return o
	return Vector2.INF


func _stones(w, e: Dictionary, now: float) -> void:
	var here := {}
	var aim: Vector2 = _aimed(e)
	for s in e.get("stakes", []):
		if float(s.until) <= 0.0:
			continue
		var key := Vector2i(s.pos)
		here[key] = true
		if now < float(s.born):
			continue
		if not stones.has(key):
			stones[key] = [s.pos, now]
			spray(s.pos + Vector2(0, 8), now)
			clod(s.pos, 9, Vector2.ZERO, 170.0, 260.0, BITS)
			rimes.append([s.pos + Vector2(0, 8), absi(key.x) % 5, now, 2.0, false])
			hit.light(s.pos, 110.0, GLARE, 0.25)
		var p: Vector2 = s.pos + Vector2(0, 10)
		var u: float = now - float(stones[key][1])
		var am: bool = aim == s.pos
		if am:
			w.tb_flush()
			rim(w, disc(p, 34.0 + 3.0 * sin(now * 10.0), 5), 0.0, GOLD, GOLD, true, 4.0)
			w.tb_flush()
			p.x += PX if int(now * 30.0) % 2 == 0 else 0.0
		stand("stone", (1 if am else 0) + absi(key.x) % 2 * 3, p, FOOT.stone, lit(p), false, roundf(47.0 * (1.0 - ease_out(u / 0.26))))
	for key in stones.keys():
		if not here.has(key):   # 被撞碎 / 重生时一起裂开
			var p: Vector2 = stones[key][0]
			stones.erase(key)
			_crash(p, 60.0, now)
			_throw(p, 7, Vector2.ZERO, 260.0, 340.0, "chip")
			crests.append({"c": "stone", "i": 2 + absi(key.x) % 2 * 3, "p": p + Vector2(0, 10), "f": false, "t0": now - 1.0, "stay": 1.9, "sd": absi(key.x), "h": null, "big": 1})


## ==== 冷 ====
## 他脚边的寒气：走到哪，地上的霜花长到哪，离开了慢慢化。圈的边是一条淡淡的线
const CELL := 52.0
func _cold(w, es: Array, now: float) -> void:
	var sig := 0
	for e in es:
		if float(e.get("kcold_r", 0.0)) > 0.0 and float(e.get("break_t", 0.0)) <= 0.0 and not e.get("invuln", false):
			sig = hash([sig, Vector3i(int(e.pos.x / 5.0), int(e.pos.y / 5.0), int(float(e.kcold_r) / 5.0))])
	var again: bool = sig != _cold_sig   # 他没挪窝就不用重数脚边有哪些格子
	_cold_sig = sig
	if again:
		_cold_want = {}
	var want: Dictionary = _cold_want
	for e in es:
		var r: float = float(e.get("kcold_r", 0.0))
		if r <= 0.0 or float(e.get("break_t", 0.0)) > 0.0 or e.get("invuln", false):
			continue
		var c: Vector2 = e.pos
		var gy: float = g.combat.GROUND_Y
		for x in range(int(floorf((c.x - r) / CELL)), int(ceilf((c.x + r) / CELL)) + 1) if again else []:
			for y in range(int(floorf((c.y - r * gy) / (CELL * 0.7))), int(ceilf((c.y + r * gy) / (CELL * 0.7))) + 1):
				var q: Vector2 = _cold_at(Vector2i(x, y))
				var o := Vector2(q.x - c.x, (q.y - c.y) / gy)
				if o.length() < r - 14.0:
					want[Vector2i(x, y)] = true
		var ck := Vector2(r, w._tbb.cell)
		if _cold_rim.is_empty() or _cold_rim[0] != ck:   # 圈的样子只跟半径有关，跟着他平移就行
			var m: int = w.tb_mark()
			var one: PackedVector2Array = disc(Vector2.ZERO, r, int(e.id), 3.0)
			w.tb_lines(one, Color(0, 0, 0, 0), 6.0, true)
			_cold_rim = [ck, w.tb_cut(m)]
			m = w.tb_mark()
			w.tb_lines(one, Color(0, 0, 0, 0), 2.0, true)
			_cold_rim.append(w.tb_cut(m))
		w.tb_solid(_cold_rim[1], snap(c), Color(0.02, 0.02, 0.05, 0.42))
		w.tb_solid(_cold_rim[2], snap(c), Color(SEA[2], 0.5))
	w.tb_flush()
	var dt: float = clampf(now - _cold_t, 0.0, 0.1)
	_cold_t = now
	if again:
		for key in want:
			if not cold.has(key):
				var h: int = h2(key.x, key.y)
				if h % 4 != 0:   # 空着四分之一，不铺满。[长到几成, 在哪, 贴哪一格, 多淡]
					cold[key] = [0.0, _cold_at(key), spot("frost", h / 4 % 5, _cold_at(key), h / 9 % 2 == 0), 0.34 + 0.05 * float(h / 20 % 5)]
	var gone: Array = []
	for key in cold:
		var c: Array = cold[key]
		var v: float = minf(float(c[0]) + (dt * 3.2 if want.has(key) else -dt * 0.9), 1.0)
		c[0] = v
		if v <= 0.0:
			gone.append(key)
			continue
		var q: Vector2 = c[1]
		if seen(q, 40.0):
			g.wcv.draw_texture_rect_region(tx, c[2][0], c[2][1], Color(lit(q), ceilf(v * 4.0) / 4.0 * float(c[3])))
	for key in gone:
		cold.erase(key)


var _cold_t := 0.0
var _cold_sig := 0
var _cold_rim: Array = []
var _cold_want := {}


static func _cold_at(k: Vector2i) -> Vector2:
	var h: int = h2(k.x + 911, k.y)
	return Vector2((float(k.x) + 0.2 + float(h % 60) / 100.0) * CELL, (float(k.y) + 0.2 + float(h / 60 % 60) / 100.0) * CELL * 0.7)


## 冰面上不动的零碎，冻出来那一下算好：[[在路上几成, 四个角, 颜色]…], [[在路上几成, 在哪, 贴哪一格, 多淡]…]
func _sheet_bits(q: PackedVector2Array, id: int) -> Array:
	var qs: Array = []
	var fr: Array = []
	for z in range(1, q.size() - 1):
		var x: float = float(z) / float(q.size() - 1)
		var d: Vector2 = (q[z + 1] - q[z - 1]).normalized()
		var n: Vector2 = d.orthogonal()
		for s in [1.0, -1.0]:   # 边上冻起来的一溜白边：断断续续，不是一条线
			var h: int = h2(id + 21, z * 2 + int(s))
			if h % 5 < 2:
				continue
			var c: Vector2 = q[z] + n * s * (22.0 + float(h / 5 % 7))
			qs.append([x, snap(c - d * 9.0), snap(c - n * s * (2.0 + float(h / 40 % 4))), snap(c + d * 9.0), snap(c + n * s * 2.0), Color(SEA[1 + h / 200 % 2], 0.85)])
		if z % 3 == 1:   # 冰里的裂纹
			var h: int = h2(id, z)
			var c: Vector2 = q[z] + n * (float(h % 36) - 18.0)
			var o: Vector2 = d.rotated(float(h / 36 % 100) / 60.0 - 0.8) * (10.0 + float(h / 90 % 16))
			qs.append([x, snap(c - o), snap(c) - Vector2(0, 1), snap(c + o), snap(c) + Vector2(0, 2), Color(SEA[1], 0.85)])
		if z % 3 == 2:
			var h: int = h2(id + 5, z)
			var c: Vector2 = q[z] + Vector2(float(h / 5 % 30) - 15.0, float(h / 150 % 20) - 10.0)
			fr.append([x, c, spot("frost", h % 5, c, h / 3 % 2 == 0), 0.45 + 0.1 * float(h / 7 % 4)])
	return [qs, fr]


## 冲过的路冻成冰面：从起点一路冻过去，到时候从起点开始化
func _sheets(w, now: float) -> void:
	var live := {}
	for f in g.fx:
		if f.kind != "ice_sheet" or not f.get("enemy", false):
			continue
		if not f.has("cr_own"):
			f["cr_own"] = "sheet"
			f["cr_t"] = now
			_sd += 1
			f["cr_sd"] = _sd * 53
		var id: int = int(f.cr_sd)
		live[id] = true
		var pts: Array = f.pts
		if pts.size() < 2:
			continue
		if not sheets.has(id) or int(sheets[id][0]) != pts.size():
			var line: PackedVector2Array = along(PackedVector2Array(pts), 12.0)
			sheets[id] = [pts.size(), line, _sheet_bits(line, id)]
		var q: PackedVector2Array = sheets[id][1]
		var u: float = now - float(f.cr_t)
		var f1: float = 1.0 if pts.size() > 2 else clampf(u / 0.32, 0.0, 1.0)
		var f0: float = clampf(1.0 - float(f.life) / 0.5, 0.0, 1.0)
		if f1 - f0 < 0.01:
			continue
		rag(w, q, f0, f1, 30.0, id, [[1.0, Color(SEA[6], 0.38)], [0.84, Color(SEA[5], 0.32)]])   # 一层薄冰，透得见底下的地
		var bits: Array = sheets[id][2]
		for z in bits[0]:
			if float(z[0]) > f0 + 0.025 and float(z[0]) < f1 - 0.025:
				w.tb_quad(z[1], z[2], z[3], z[4], z[5])
		w.tb_flush()
		for z in bits[1]:
			if float(z[0]) > f0 + 0.03 and float(z[0]) < f1 - 0.03 and seen(z[1], 40.0):
				g.wcv.draw_texture_rect_region(tx, z[2][0], z[2][1], Color(lit(z[1]), z[3]))
	for id in sheets.keys():
		if not live.has(id):
			sheets.erase(id)

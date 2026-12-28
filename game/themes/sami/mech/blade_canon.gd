extends "res://scripts/render/canon/canon_moves.gd"
## 「邪魔的利刃」和游荡者的画面（照原作改，docs/448 §16）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里它们是失控的内卫：防毒面具、插管风衣、一把长刀；走到哪黑雾铺到哪（【国度】），出手慢、远、每一下很重。
## 冬夜展览馆写它用黑色长枪、盔甲碎了自己拼回来、黑色的河流像活物一样立起来、身边绕着漆黑的亡魂；实机是暗红漩涡之后一道细红斩光，命中一颗红色四角星。
## 所以全场只有四样料：国度的黑雾、贴地推的黑潮（本来的弧刃 / 冲击波）、黑色长枪、红斩光。黑雾一律是往上舔的雾舌，不是棉花团；红只给刃口、浪头和伤人的边。
## 每一样东西都有来路：人从雾里拼起来，浪从雾丘里涌出来，枪从国度里凝出来，召出来的先拱起雾丘再爬出来；走的时候也散成雾舌，不整件消失。
## blade.gd 的每条预警带 vc 标记、别的画面事件记在 e.bv 里，这里按标记画。小件烘在 fx/blade/canon.png（tools/sami_blade_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const PATH := "res://themes/sami/fx/blade/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 26, 4],
	"spear": [0, 26, 150, 16, 1],
	"chip": [150, 28, 12, 10, 4],
	"orb": [200, 26, 22, 22, 3],
	"star": [270, 26, 46, 40, 3],
	"frost": [410, 26, 34, 22, 4],
	"wall": [0, 228, 160, 56, 2],
	"wisp": [0, 196, 24, 32, 16],
	"mound": [104, 98, 56, 30, 4],
	"pillar": [330, 66, 68, 84, 4],
	"ghost": [0, 150, 52, 45, 6],
	"beast": [312, 150, 36, 31, 5],
}
const CREST_MID := 9.0   # 黑潮那格里判定中线在第几行

const HARM := Color8(158, 34, 38)         # 伤人的边：暗红起，越近越冷白（几只中期 Boss 同一套）
const COLD := Color8(232, 242, 250)
const INK := Color8(7, 6, 10)
const FOG := [Color8(92, 86, 108), Color8(54, 49, 66), Color8(30, 26, 38), Color8(15, 13, 20)]
const RED := [Color8(255, 226, 206), Color8(240, 74, 56), Color8(168, 26, 36), Color8(92, 14, 26)]
const DARK := [Color8(9, 8, 12), Color8(44, 40, 54), Color8(120, 112, 134)]   # 深缝：芯、边、刚裂开时的边
const SOOT := [Color8(54, 49, 66), Color8(30, 26, 38), Color8(15, 13, 20), Color8(196, 214, 234)]   # 崩起来的：黑雾渣带一点雪
const SPLAT := [Color8(15, 13, 20), Color8(30, 26, 38), Color8(54, 49, 66)]
const GLARE := Color(1.15, 0.2, 0.14)     # 打中时照在地上的红光
const HIDE_T := 0.12                      # 人塌进雾里 / 拼回来各要几秒
const FOOT := {"wisp": Vector2(12, 30), "mound": Vector2(28, 25), "pillar": Vector2(34, 79), "ghost": Vector2(25, 37), "beast": Vector2(16, 27), "frost": Vector2(17, 19)}

var cuts: Array = []       # 斩光 {p, a, L, hw, t0, run: 几秒跑到头, life, sd, dark: 黑雾窜过去的}
var fans: Array = []       # 披风扫过去的一片 {p, a, half, r, s: 往哪边扫, t0}
var spears: Array = []     # 掷出去的黑枪 {p, a, L, t0}
var puffs: Array = []      # 一簇雾舌 [点, 几时, 几秒, 哪种, 翻不翻, 漂]
var mounds: Array = []     # 雾丘 {p, t0, dur, i}：拱起来 dur 秒，然后从里面涌出去
var surges: Array = []     # 立起来的黑潮墙 {q: [[底下的点, 往哪边扑, 多高, 扑出去多远], …], t0, fall: 几秒后扑倒, sd}。带尖的只有掷出去的那杆黑枪（docs/453 §3.3：每只最多一招尖刺）
var pillars: Array = []    # 裹着人的雾柱 [e, 几时, 是不是塌下去]
var orbs: Array = []       # 手上凝着的黑球 {e, t0, dur}
var fades: Array = []      # 散掉的亡魂 {p, bst: 角兽, fl: 翻不翻, t: 几时开始散, sw: 几时砸的}
var veils := {}            # 哪一只 → {on: 塌着没有, t: 几时变的}
var trails := {}           # 哪一只 → 塌着的时候走过的地方 [[点, 几时]…]
var kds := {}              # 国度 → [中心, 半径, 裂到几成, 看见它的那一帧]
var known := {}            # 在场的 → e（倒下时要散一次）
var lips: Array = []       # 这一帧各道黑潮的前沿，front 里画 [点, 取哪一段, 哪格, 半宽, 各点粗细]
var hit_t := -9.0
var kick_id := -1


func _init(game) -> void:
	super(game)
	cells = CELLS.merged({"lip": [0, 0, 160, 6, 4]})   # lip = 黑潮前沿那几行：浪身在单位下面，前沿再压一道在上面
	chunk_spin = {"chip": true}
	chunk_glow = {"chip": true}
	hot = [RED[1], RED[2], RED[3]]   # 裂开的地：红 → 暗红 → 黑缝


func wave_pal(q: Dictionary) -> Array:
	if float(q.half) < 3.0:   # 横扫：披风卷出去的黑雾，前沿一线暗红
		return [RED[0], RED[1], FOG[0], FOG[2], INK]
	return [Color(1.25, 1.14, 1.06), RED[1], RED[2], FOG[2], INK]   # 砸开的一圈：白 → 红 → 黑


func busy() -> bool:
	return not (cuts.is_empty() and fans.is_empty() and spears.is_empty() and puffs.is_empty() and mounds.is_empty() and surges.is_empty() and pillars.is_empty()
		and fades.is_empty() and waves.is_empty() and chunks.is_empty() and stars.is_empty() and known.is_empty() and not hit.busy())


static func side(e: Dictionary, to: Vector2) -> float:
	return 1.0 if to.x >= (e.pos as Vector2).x else -1.0


## ---- 三层：ground 预警下面，mid 预警上面单位下面，front 单位上面。es = 在场的利刃 / 游荡者
func ground(_fx, w, es: Array, now: float) -> void:
	begin(PATH)
	vr = w.view_rect(0.0)
	own = feet(es[0]) if not es.is_empty() else Vector2.INF
	for t in g.warns:   # 结算了的预警先在这里接住，同一帧就画（mech_fx 要到最上层才处理）
		if t.done and not t.has("cr_b") and t.has("vc") and float(t.t) < float(t.dur) + 0.5:
			t["cr_b"] = true
			_burst(t, now)
	for e in es:
		known[int(e.id)] = e
		_watch(e, now)
	for id in known.keys():
		var e: Dictionary = known[id]
		if e.get("dead", false):
			known.erase(id)
			_vanish(e, now)
		elif not es.any(func(x): return is_same(x, e)):
			known.erase(id)
	_kingdoms(now)


func mid(_fx, w, es: Array, now: float) -> void:
	w.tb_flush()
	fore.clear()
	_cuts(w, now)
	stars_draw(w, now, DARK)
	_waves(w, now)
	_fans(w, now)
	for e in es:
		_comet(w, e, now)
		_spreading(e, now)
		_collapse(w, e, now)
	w.tb_flush()
	_tides(now)
	_mounds(now)
	_surges(now, false)
	for e in es:
		_ghosts(e, now)
	_followers(now)
	_fades(now)
	_puffs(now)
	clods_draw(w, now)
	_chunks(w, now)


func front(_fx, w, es: Array, now: float) -> void:
	w.tb_flush()
	for q in lips:
		if q[0] is Dictionary:
			_mdraw(q[0], q[1], q[2], WHITE1)
		else:
			strip(q[0], q[1], "lip", q[2], q[3], Color.WHITE, Vector2.ZERO, false, q[4])
	_pillars(now)
	_surges(now, true)
	flush_fore()
	_blades(w, now)
	for e in es:
		_swirls(w, e, now)
		_core(w, e, now)
	_spears(now)
	_orbs(w, es, now)
	w.tb_flush()


## ==== 人：塌进雾里、从雾里拼回来 ====
## 0 = 站着，1 = 全在雾里。mech_fx.blade_draw 每帧问一次，写给 world 画本体
func veil(e: Dictionary, now: float) -> float:
	var id: int = int(e.id)
	if not veils.has(id):
		veils[id] = {"on": true, "t": now - HIDE_T} if now < float(e.get("vc_in", -9.0)) + 0.45 else {"on": false, "t": -9.0}
	var v: Dictionary = veils[id]
	var want: bool = float(e.get("sunk_until", 0.0)) > now or float(e.get("fog_until", 0.0)) > now or e.has("leap") or now < float(e.get("vc_in", -9.0)) + 0.45
	if want != bool(v.on):
		v.on = want
		v.t = now
		pillars.append([e, now, want])
		var f: Vector2 = feet(e)
		if want:
			trails[id] = []
		clod(f, 5, Vector2.ZERO, 110.0, 150.0, SOOT)
		for i in 3:
			puff(f + Vector2(float(i - 1) * 26.0 + float(h2(id, i) % 10), 4.0 - 3.0 * float(i % 2)), now + 0.03 * float(i), 0.42, Vector2(float(i - 1) * 40.0, 0.0))
	var u: float = now - float(v.t)
	return clampf(u / HIDE_T, 0.0, 1.0) if v.on else 1.0 - clampf((u - 0.02) / 0.09, 0.0, 1.0)


## 起手压低发抖、打出去后坐：给 mech_fx._blade_gait 合进步伐里
func feel(e: Dictionary, now: float) -> Vector2:
	body_feel(e, now, _left(e, now), now - hit_t if kick_id == int(e.id) else INF)
	return e.get("sfx_sq", Vector2.ONE)


func _left(e: Dictionary, now: float) -> float:
	var o := INF
	if now - hit_t < 0.3 and kick_id == int(e.id):
		return o
	for t in g.warns:
		if not t.done and str(t.get("vc", "")) in ["exec", "sweep", "collapse", "shift", "spear"] and is_same(t.owner, e):
			o = minf(o, float(t.dur) - float(t.t))
	return o


func _pillars(now: float) -> void:
	pillars = pillars.filter(func(q): return now - float(q[1]) < 0.34)
	for q in pillars:
		var u: float = now - float(q[1])
		var i: int
		if q[2]:   # 塌下去：由高到矮
			i = 2 if u < 0.06 else (1 if u < 0.13 else 0)
			if u > 0.2:
				continue
		else:
			i = 1 if u < 0.04 else (2 if u < 0.13 else 3)
		var f: Vector2 = feet(q[0]) + Vector2(0, 8)
		if u > 0.24:
			f.y -= 80.0 * (u - 0.24)
		spr("pillar", i, f, FOOT.pillar, Color(lit(f), 1.0 if u < 0.27 else 0.55), h2(int(q[0].id), int(float(q[1]) * 10.0)) % 2 == 0, true)


## 塌着的时候：一团黑雾贴着地走，后面拖一条，快的时候拉成一道带红口子的黑流
func _comet(w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	var v = veils.get(id)
	if v == null:
		return
	var f: Vector2 = feet(e)
	var tr: Array = trails.get(id, [])
	if v.on:
		if tr.is_empty() or (tr[tr.size() - 1][0] as Vector2).distance_to(f) > 10.0:
			tr.append([f, now])
	while not tr.is_empty() and now - float(tr[0][1]) > 0.5:
		tr.pop_front()
	trails[id] = tr
	if tr.size() >= 2:
		var pts := PackedVector2Array()
		for q in tr:
			pts.append(q[0])
		if v.on:
			pts.append(f)
		var L := 0.0
		for i in pts.size() - 1:
			L += pts[i].distance_to(pts[i + 1])
		if L > 40.0:
			var q: PackedVector2Array = along(pts, 18.0)
			rag(w, q, 0.0, 1.0, 26.0, id, [[1.0, Color(INK, 0.8)], [0.74, FOG[2]], [0.42, FOG[3]]])
			rag(w, q, 0.25, 1.0, 6.0, id + 3, [[1.0, RED[3]], [0.5, RED[1] if v.on else RED[2]]])
			w.tb_flush()
			if v.on and fmod(now, 0.05) < 0.02:
				var h: int = h2(int(now * 60.0), id)
				var z: Vector2 = q[h % q.size()]
				puff(z + Vector2(float(h % 40) - 20.0, float(h / 40 % 16) - 8.0), now, 0.4, (z - f).normalized() * 30.0)
	if v.on and now - float(v.t) > 0.06:
		spr("mound", int(now * 11.0) % 4, f + Vector2(0, 6), FOOT.mound, lit(f), id % 2 == 0, true)   # 压在它自己的影子上面


## 每帧看一眼：登场、进二幕、记在 e.bv 里的事
func _watch(e: Dictionary, now: float) -> void:
	if not e.has("cr_in"):
		e["cr_in"] = true
		if now - float(e.get("vc_in", -9.0)) < 0.4:   # 登场：脚下黑雾先鼓起来，再立成一柱，人从里面拼出来
			var f: Vector2 = feet(e)
			mounds.append({"p": f + Vector2(0, 6), "t0": now, "dur": 0.42, "i": 0})
			for i in 9:   # 远近、早晚、朝哪边都不一样，往脚下收
				var h: int = h2(int(e.id), i)
				var a: float = TAU * float(i) * 0.382 + float(h % 90) / 70.0
				puff(gp(f, 26.0 + float(h % 78), a), now + 0.035 * float(h / 78 % 11), 0.4 + 0.03 * float(h % 9), Vector2(-cos(a) * 40.0, 0.0))
	if e.has("vc_act2") and not e.get("cr_act2", false) and now >= float(e.vc_act2):   # 进二幕：披风一掀，黑色河流在四周立起来
		e["cr_act2"] = true
		if now - float(e.vc_act2) < 0.4:
			_rear_up(feet(e), now)
	if e.has("charge"):
		e["cr_ch"] = true
	elif e.get("cr_ch", false):   # 非线性移动到头：从雾里拼起来，刀钉进地里
		e["cr_ch"] = false
		_plunge(feet(e), now, 92.0, 2.6)
		kick_id = int(e.id)
		hit_t = now
	for m in e.get("bv", []):
		match str(m.k):
			"rise": mounds.append({"p": m.p + Vector2(0, 14), "t0": m.t0, "dur": m.dur, "i": 1})
			"swell": mounds.append({"p": m.p + Vector2.from_angle(m.a) * 34.0 + Vector2(0, 4), "t0": m.t0, "dur": m.dur, "i": 2, "a": m.a})
			"well":   # 铺场：国度里的黑潮鼓起来、立起来，朝人扑下去，弧刃就从里头涌出来
				var d1 := Vector2.from_angle(m.a)
				var arc: Array = []
				for i in 13:   # 一段朝着人的弧，两头矮下去
					var f1: float = float(i) / 12.0
					var o1: Vector2 = d1.rotated(lerpf(-0.95, 0.95, f1))
					var h1: float = 74.0 * pow(sin(PI * lerpf(0.09, 0.91, f1)), 0.6)
					arc.append([(m.p as Vector2) - d1 * 34.0 + o1 * Vector2(1.0, 0.75) * 72.0, o1 * Vector2(1.0, 0.75), h1, h1])
				surges.append({"q": arc, "t0": m.t0, "fall": m.dur, "sd": h2(int(m.p.x), int(m.p.y))})
				for s1 in [-1.0, 1.0]:
					mounds.append({"p": m.p + d1.orthogonal() * 48.0 * s1 - d1 * 6.0, "t0": float(m.t0) + 0.02 * (1.0 + s1), "dur": float(m.dur), "i": 2, "a": m.a})
			"orb": orbs.append({"e": e, "t0": m.t0, "dur": m.dur})
	if e.has("bv"):
		e.erase("bv")


## 刀钉下去的那一下（不伤人的落地）
func _plunge(f: Vector2, now: float, r: float, px: float) -> void:
	var sd: int = h2(int(f.x), int(f.y)) % 997
	stars.append([f, now, sd, r * 0.9, 1.1])
	hit.light(f, r * 1.8, GLARE, 0.34)
	hit.splat(f, r, now, sd, SPLAT, 1.2, 22)
	clod(f, 14, Vector2.ZERO, 240.0, 270.0, SOOT)
	_ring_smoke(f, r * 0.7, now, sd, 5)
	shake(px)


func _rear_up(f: Vector2, now: float) -> void:
	var sd: int = h2(int(f.x), int(f.y)) % 997
	stars.append([f, now, sd, 130.0, 1.3])
	hit.light(f, 250.0, GLARE, 0.42)
	hit.splat(f, 150.0, now, sd, SPLAT, 1.4, 34)
	clod(f, 22, Vector2.ZERO, 300.0, 330.0, SOOT)
	var ring: Array = []
	for i in 49:   # 四周的黑潮连成一整道墙立起来，停一下，再一起往外扑倒。他身前那半圈矮一些，不挡着他
		var an: float = TAU * float(i % 48) / 48.0
		var o := Vector2(cos(an), sin(an))
		ring.append([gp(f, 124.0 + 5.0 * sin(an * 3.0 + float(sd)) + 3.0 * sin(an * 7.0), an), Vector2(o.x, o.y * 0.72), lerpf(104.0, 58.0, smoothstep(-0.25, 0.5, o.y)) + 6.0 * sin(an * 5.0 + float(sd)), 78.0])
	surges.append({"q": ring, "t0": now, "fall": 0.62, "sd": sd})
	shake(3.0)


## 倒下：盔甲再也拼不回来，黑雾从身上散干净；跟着它的亡魂一起散
func _vanish(e: Dictionary, now: float) -> void:
	var f: Vector2 = feet(e)
	veils.erase(int(e.id))
	trails.erase(int(e.id))
	hit.light(f, 200.0, GLARE, 0.4)
	clod(f, 16, Vector2.ZERO, 200.0, 280.0, SOOT)
	for i in 14:
		var h: int = h2(int(e.id) + 7, i)
		puff(gp(f, 12.0 + float(h % 86), TAU * float(i) * 0.382), now + 0.09 * float(i) + 0.02 * float(h % 5), 0.7, Vector2(float(h % 30) - 15.0, -12.0))
	for i in (e.get("shades", []) as Array).size():
		var s: Dictionary = e.shades[i]
		fades.append({"p": s.pos, "bst": i % 3 == 2, "fl": (g.ppos as Vector2).x < (s.pos as Vector2).x, "t": now + 0.1 * float(i), "sw": -9.0})
	shake(2.6)


func _strike(e, dir: Vector2, now: float, px: float) -> void:
	hit_t = now
	kick_id = int(e.id) if e is Dictionary else -1
	if dir != Vector2.ZERO:
		kick = {"d": dir, "t0": now}
	shake(px)


## ==== 预警 ====
## 返回 true = 画完了
func warn(_fx, w, t: Dictionary, k: float, sd: int) -> bool:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var rem: float = float(t.dur) - float(t.t)
	var now: float = g.t
	var fl := Color(0.035, 0.03, 0.05, 0.2 + 0.24 * k)
	match str(t.get("vc", "")):
		"exec", "spear":
			var L: float = float(t.len)
			var hw: float = float(t.wid)
			_lane(w, p, a, L, hw, k, sd, fl, true, HARM, COLD)
			rag(w, _zig(p, a, L, sd, 9.0), 0.0, ease_out(k * 1.1), 4.0 + 2.0 * k, sd, [[1.0, INK], [0.42, RED[3].lerp(RED[1], k * k)]])   # 地上先裂过去一道透红的细口子
			_arrows(w, p, a, L, hw * 0.62, k)
			if rem <= 0.09 and not t.has("cr_pre"):   # 斩光比结算早一点点出手，跑到头正好是结算那一下
				t["cr_pre"] = true
				if str(t.vc) == "exec":
					cuts.append({"p": p, "a": a, "L": L, "hw": hw, "t0": now + rem - 0.09, "run": 0.09, "life": 1.05, "sd": sd})
				else:
					spears.append({"p": p, "a": a, "L": L, "t0": now + rem - 0.09})
		"sweep":
			_cone(w, t, k, fl)
			var s: float = 1.0 if cos(a) >= 0.0 else -1.0   # 从上往下扫
			for i in 3:
				var f: float = fmod(k * 1.8 + float(i) / 3.0, 1.0)
				var a1: float = a + s * float(t.half) * lerpf(-0.84, 0.84, f)
				_chevron(w, p + Vector2.from_angle(a1) * float(t.r) * 0.72, a1 + s * PI * 0.5, 24.0, Color(COLD, 0.7 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
			for i in 5:   # 国度从它脚下往外渗
				var h: int = h2(sd, i)
				rag(w, crack(p, a + float(t.half) * (float(i) / 2.0 - 1.0) * 0.8, 20.0, float(t.r) * (0.62 + float(h % 32) / 100.0), h, 0.3), 0.0, ease_out(k), 9.0, h, [[1.0, Color(FOG[2], 0.8)], [0.5, INK]])
			if rem <= 0.1 and not t.has("cr_pre"):
				t["cr_pre"] = true
				fans.append({"p": p, "a": a, "half": float(t.half), "r": float(t.r), "s": s, "t0": now + rem - 0.1, "sd": sd})
		"ghost":
			_cone(w, t, k, fl)
			_arrows(w, p, a, float(t.r), 22.0, k)
			if rem <= 0.07 and not t.has("cr_pre"):
				t["cr_pre"] = true
				cuts.append({"p": p + Vector2.from_angle(a) * 20.0, "a": a, "L": float(t.r) - 20.0, "hw": 40.0, "t0": now + rem - 0.07, "run": 0.07, "life": 0.6, "sd": sd, "taper": true})
		"form", "collapse":
			var r: float = float(t.r)
			var d: PackedVector2Array = disc(p, r, sd)
			fan_fill(w, p, d, fl)
			_draw_in(w, p, r, k, sd, 0.9 if str(t.vc) == "collapse" else 0.35)
			rim(w, d, k, HARM, COLD)
		"drop":
			var r: float = float(t.r)
			var d: PackedVector2Array = disc(p, r, sd)
			fan_fill(w, p, d, fl)
			fan_fill(w, p, disc(p, 12.0 + 40.0 * k, sd + 1, 1.0), Color(0.02, 0.02, 0.03, 0.42))   # 头顶那团黑球的影子
			for i in 6:
				rag(w, crack(p, TAU * (float(i) + float(h2(sd, i) % 50) / 100.0) / 6.0, 10.0, r * (0.6 + float(h2(sd, i + 9) % 34) / 100.0), sd + i), 0.0, ease_out(k * 1.1), 5.0, sd + i, [[1.0, INK], [0.4, RED[3].lerp(RED[1], k * k)]])
			rim(w, d, k, HARM, COLD)
		"shift":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, fl, true, HARM, COLD)
			_flow(w, p, a, float(t.len), k, sd)   # 黑雾先流过去铺路
			_arrows(w, p, a, float(t.len), 44.0, k)
			if rem <= 0.08 and not t.has("cr_pre"):
				t["cr_pre"] = true
				cuts.append({"p": p, "a": a, "L": float(t.len), "hw": float(t.wid), "t0": now + rem - 0.08, "run": 0.12, "life": 1.3, "sd": sd, "dark": true})
		"hunt":
			_hunt_w(w, t, k, sd)
			if rem <= 0.0:
				return true
		"pounce":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, fl, true, HARM, COLD)
			_arrows(w, p, a, float(t.len), 26.0, k)
		"spread":   # 不伤人：国度要往外长，边上的雾舌一根根立起来、往外倒
			var kd: float = float(t.r)
			rim(w, disc(p, kd, sd), 0.4 * k, FOG[1], FOG[0], true, 3.0)
			_lap(t, p, kd, now)
		_:   # 没标的：只画判定的样子
			match str(t.shape):
				"line": _lane(w, p, a, float(t.len), float(t.wid), k, sd, fl, false, HARM, COLD)
				"cone": _cone(w, t, k, fl)
				"circle":
					fan_fill(w, p, disc(p, float(t.r), sd), fl)
					rim(w, disc(p, float(t.r), sd), k, HARM, COLD)
				_: return false
	w.tb_flush()
	return true


func _cone(w, t: Dictionary, k: float, fill: Color) -> void:
	var p: Vector2 = t.pos
	var n: int = clampi(int(float(t.half) * 2.0 * float(t.r) / 18.0), 8, 40)
	var q := PackedVector2Array([p])
	for i in n + 1:
		q.append(snap(p + Vector2.from_angle(float(t.ang) + float(t.half) * lerpf(-1.0, 1.0, float(i) / float(n))) * float(t.r)))
	fan_fill(w, p, q, fill)
	rim(w, q, k, HARM, COLD)


## 一道拐来拐去的裂口：每一节长短、拐多少都不同（直着画就成激光了）
func _zig(p: Vector2, a: float, L: float, sd: int, amp: float) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var o := PackedVector2Array([p])
	var x := 0.0
	var i := 0
	while x < L - 16.0:
		var h: int = h2(sd, i + 200)
		x = minf(L, x + 12.0 + float(h % 19))
		o.append(p + d * x + nv * (float(h / 19 % 100) / 50.0 - 1.0) * amp * minf(1.0, x / 40.0))
		i += 1
	o.append(p + d * L)
	return o


## 黑雾贴地往前流：一片淡的底，上面几缕快慢不一的，正中一道透红的裂口
func _flow(w, p: Vector2, a: float, L: float, k: float, sd: int) -> void:
	if k <= 0.0:
		return
	var nv := Vector2.from_angle(a).orthogonal()
	rag(w, _path(p, a, L, sd), 0.0, ease_out(k * 1.05), 38.0, sd, [[1.0, Color(FOG[3], 0.34)], [0.6, Color(INK, 0.34)]])
	for i in 5:
		var h: int = h2(sd, i + 90)
		var f1: float = clampf(k * (1.1 + float(h % 50) / 60.0) - 0.05 * float(i), 0.0, 1.0)
		var f0: float = maxf(0.0, f1 - 0.22 - float(h / 50 % 30) / 100.0)
		if f1 - f0 > 0.03:
			rag(w, _path(p + nv * (float(i) - 2.0) * 15.0, a, L, h % 900), f0, f1, 5.0 + float(h % 6), h, [[1.0, Color(FOG[2], 0.9)], [0.5, INK]])
	rag(w, _zig(p, a, L, sd, 10.0), 0.0, ease_out(k * 1.05), 5.0, sd, [[1.0, INK], [0.4, RED[3].lerp(RED[1], k)]])


## 往前赶的箭头：越近越快
func _arrows(w, p: Vector2, a: float, L: float, s: float, k: float) -> void:
	for i in 3:
		var f: float = fmod(k * k * 1.4 + k * 0.6 + float(i) / 3.0, 1.0)
		_chevron(w, p + Vector2.from_angle(a) * (L * (0.1 + 0.78 * f)), a, s * 0.8, Color(COLD, 0.6 * minf(1.0, minf(f, 1.0 - f) * 6.0)))


## 黑雾打着旋往中间收：每一缕长短、快慢、粗细都不同
func _draw_in(w, c: Vector2, r: float, k: float, sd: int, turn: float) -> void:
	for i in 9:
		var h: int = h2(sd, i)
		var f: float = fmod(k * (1.5 + float(h % 50) / 60.0) + float(h / 50 % 97) / 97.0, 1.0)
		var a0: float = TAU * float(i) * 0.382 + float(h % 30) / 40.0
		var q := PackedVector2Array()
		for z in 6:
			var x: float = clampf(f + float(z) * 0.07 - 0.2, 0.0, 1.0)
			q.append(gp(c, lerpf(r * 0.96, r * 0.12, x), a0 + turn * 2.4 * x))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 7.0) * (0.4 + 0.6 * k)
		rag(w, q, 0.0, 1.0, 5.0 + float(h % 8), h, [[1.0, Color(INK, 0.85 * al)], [0.45, Color(FOG[1] if h % 3 else RED[3], al)]])


## 非线性行动：四段连成一条路画，外沿一圈不断；轮到哪一段，黑雾先沿哪一段流过去
func _hunt_w(w, t: Dictionary, k: float, sd: int) -> void:
	var hg: Dictionary = t.hg
	var seg: int = int(t.seg)
	if int(hg.get("i", -1)) < seg and not hg.has("d%d" % seg):   # 前一段走完了：剩下的几段重新连一次外形
		var first := true
		for o in g.warns:
			if not o.done and o.has("hg") and is_same(o.hg, hg) and int(o.seg) < seg:
				first = false
		if first:
			hg["d%d" % seg] = true
			hg["i"] = seg
			var ps := PackedVector2Array((hg.pts as Array).slice(seg))
			var best := PackedVector2Array()
			for q in Geometry2D.offset_polyline(ps, float(t.wid), Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
				if best.is_empty() or q.size() > best.size():
					best = q
			for i in best.size():
				best[i] = snap(best[i])
			hg["o"] = best
			var tri := PackedVector2Array()
			for i in Geometry2D.triangulate_polygon(best):
				tri.append(best[i])
			hg["tri"] = tri
	var p: Vector2 = t.pos
	var a: float = float(t.ang)
	if int(hg.get("i", -1)) == seg:
		if not (hg.tri as PackedVector2Array).is_empty():
			w.tb_solid(hg.tri, Vector2.ZERO, Color(0.035, 0.03, 0.05, 0.3))
		rim(w, hg.o, k, HARM, COLD)
		if not t.has("cr_pre") and float(t.dur) - float(t.t) <= 0.1:
			t["cr_pre"] = true
	var lead: float = clampf((float(t.t) - float(t.dur) + 0.95) / 0.95, 0.0, 1.0)   # 快轮到的最后 0.95 秒才流过去
	_flow(w, p, a, float(t.len), lead, sd)
	if lead > 0.0:
		_arrows(w, p, a, float(t.len), 44.0, lead)


## ==== 结算 ====
func _burst(t: Dictionary, now: float) -> void:
	var ow = t.get("owner")
	if ow is Dictionary and ow.get("dead", false):
		return
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var sd: int = h2(int(p.x) + int(a * 50.0), int(p.y)) % 9973
	match str(t.vc):
		"exec":
			_end(p + d * float(t.len), d, now, sd, 86.0, 1.0)
			_side_smoke(p, d, float(t.len), 34.0, now, sd, 9)
			_strike(ow, -d, now, 3.0)
		"spear":
			_end(p + d * float(t.len), d, now, sd, 70.0, 0.8)
			_strike(ow, -d, now, 2.4)
		"sweep":
			var r: float = float(t.r)
			waves.append({"p": p, "a": a, "half": float(t.half), "r0": r * 0.45, "r1": r + 8.0, "t0": now, "dur": 0.24, "sd": sd})
			hit.light(p + d * r * 0.55, 190.0, GLARE, 0.36)
			hit.splat(p + d * r * 0.4, r * 0.7, now, sd, SPLAT, 1.2, 26, d)
			clod(p + d * r * 0.6, 14, d, 300.0, 230.0, SOOT)
			for i in 6:
				var h: int = h2(sd, i)
				puff(p + Vector2.from_angle(a + float(t.half) * (float(i) / 2.5 - 1.0) * 0.94) * r * (0.55 + float(h % 40) / 100.0), now + 0.02 * float(i % 3), 0.5, d * 40.0)
			_strike(ow, -d, now, 2.6)
		"ghost":
			var q: Vector2 = p + d * float(t.r) * 0.86
			star(q + Vector2(0, -14), now)
			hit.light(q, 90.0, GLARE, 0.26)
			clod(q, 6, d, 190.0, 200.0, SOOT)
			shake(1.6)
		"form":
			var r: float = float(t.r)
			stars.append([p, now, sd, r * 1.0, 1.4])
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 18.0, "r1": r, "t0": now, "dur": 0.28, "sd": sd})
			hit.light(p, r * 1.7, GLARE, 0.42)
			hit.splat(p, r * 1.05, now, sd, SPLAT, 1.4, 36)
			hit.sparks(p, 10, RED[1], r * 0.5)
			clod(p, 20, Vector2.ZERO, 280.0, 320.0, SOOT)
			_ring_smoke(p, r * 0.72, now, sd, 7)
			_strike(ow, Vector2.ZERO, now, 3.4)
		"collapse":
			var r: float = float(t.r)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 14.0, "r1": r, "t0": now, "dur": 0.3, "sd": sd})
			stars.append([p, now, sd, r * 0.8, 1.2])
			hit.light(p, r * 1.9, GLARE, 0.44)
			hit.splat(p, r * 1.1, now, sd, SPLAT, 1.4, 40)
			hit.sparks(p, 12, RED[1], r * 0.6)
			clod(p, 18, Vector2.ZERO, 330.0, 260.0, SOOT)
			_ring_smoke(p, r * 0.8, now, sd, 9)
			_strike(ow, Vector2.ZERO, now, 3.2)
		"shift":
			clod(p, 12, -d, 260.0, 220.0, SOOT)
			hit.light(p + d * 60.0, 150.0, GLARE, 0.3)
			_side_smoke(p, d, float(t.len), 60.0, now, sd, 14)
			_strike(null, Vector2.ZERO, now, 2.6)   # 到了那一头拼回来、刀钉下去：_watch 看 charge 结束那一刻
		"hunt":
			var q: Vector2 = p + d * float(t.len)
			stars.append([q, now, sd, 84.0, 1.1])
			waves.append({"p": q, "a": 0.0, "half": PI, "r0": 14.0, "r1": 92.0, "t0": now, "dur": 0.22, "sd": sd})
			hit.light(q, 170.0, GLARE, 0.36)
			hit.splat(q, 96.0, now, sd, SPLAT, 1.2, 22, d)
			clod(q, 12, d, 260.0, 250.0, SOOT)
			_side_smoke(p, d, float(t.len), 50.0, now, sd, 4)
			_strike(ow, d, now, 2.6)
		"drop":
			var r: float = float(t.r)
			stars.append([p, now, sd, r * 0.95, 1.3])
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 16.0, "r1": r, "t0": now, "dur": 0.28, "sd": sd})
			hit.light(p, r * 1.8, GLARE, 0.42)
			hit.splat(p, r * 1.1, now, sd, SPLAT, 1.4, 34)
			hit.sparks(p, 8, RED[1], r * 0.5)
			clod(p, 18, Vector2.ZERO, 260.0, 330.0, SOOT)
			_ring_smoke(p, r * 0.66, now, sd, 8)
			_strike(null, Vector2.ZERO, now, 3.0)
		"pounce":
			clod(p, 7, -d, 190.0, 180.0, SNOW)
			puff(p, now, 0.35, -d * 40.0)


## 斩光跑到头：红色四角星，白 → 红 → 黑炸开一圈
func _end(q: Vector2, d: Vector2, now: float, sd: int, r: float, big: float) -> void:
	star(q + Vector2(0, -14), now)
	stars.append([q, now, sd, r * 0.9, 1.2])
	waves.append({"p": q, "a": 0.0, "half": PI, "r0": 12.0, "r1": r, "t0": now, "dur": 0.24, "sd": sd})
	hit.light(q, r * 2.2, GLARE, 0.4)
	hit.splat(q, r * 1.15, now, sd, SPLAT, 1.3, int(28.0 * big), d)
	hit.sparks(q, 10, RED[1], r * 0.4)
	clod(q, int(14.0 * big), d, 300.0, 280.0, SOOT)
	for i in 3:
		puff(q + Vector2(float(i - 1) * 34.0, float(h2(sd, i) % 24) - 12.0), now + 0.03 * float(i), 0.5, d * 30.0)


## 沿一条路两边冒起来的雾舌：斩光过去一处冒一处，离得远近、早晚不齐
func _side_smoke(p: Vector2, d: Vector2, L: float, off: float, now: float, sd: int, n: int) -> void:
	for i in n:
		var h: int = h2(sd, i + 40)
		var f: float = (float(i) + 0.3 + float(h % 60) / 100.0) / float(n)
		puff(p + d * L * f + d.orthogonal() * off * (1.0 if h % 2 else -1.0) * (0.5 + float(h / 60 % 60) / 100.0), now + 0.06 * f + 0.01 * float(h % 5), 0.42 + 0.03 * float(h % 7), d * 24.0)


func _ring_smoke(p: Vector2, r: float, now: float, sd: int, n: int) -> void:
	for i in n:
		var h: int = h2(sd, i + 60)
		var a: float = TAU * float(i) * 0.382 + float(h % 40) / 50.0
		puff(gp(p, r * (0.45 + float(h % 62) / 100.0), a), now + 0.012 * float(h % 9), 0.45 + 0.03 * float(h % 8), Vector2(cos(a), 0.0) * 46.0)


## ==== 斩光、披风 ====
var stars4: Array = []     # 四角星 [星心, 几时]


## p = 星心
func star(p: Vector2, now: float) -> void:
	stars4.append([p, now])


## 处刑的斩光正在落（命中顿帧要长一点）
func cutting(now: float) -> bool:
	return cuts.any(func(q): return not q.get("dark", false) and not q.has("taper") and absf(now - float(q.t0)) < 0.2)


## 一道往前赶的月牙：前沿鼓，两头收尖，最厚处偏一边；背面撕开（tear），不是一片平口的瓜皮。c = 正中，hw = 半宽
func _crescent(w, c: Vector2, d: Vector2, hw: float, bow: float, lays: Array, sd := 0, tear := 0.0) -> void:
	var nv := d.orthogonal()
	var n: int = maxi(8, int(hw / 5.0))
	for l in lays:   # [前沿缩回多少, 多厚, 颜色]
		var a := PackedVector2Array()
		var b := PackedVector2Array()
		for i in n + 1:
			var s: float = float(i) / float(n) * 2.0 - 1.0
			var z: float = s * (1.0 if sd % 2 == 0 else -1.0)
			var tp: float = pow(maxf(0.0, 1.0 - s * s), 0.75) * (1.0 + 0.4 * z)
			var q: Vector2 = c + nv * s * hw - d * bow * s * s
			a.append(q - d * float(l[0]) * tp)
			var rip: float = tear * float(h2(sd, i) % 100) / 100.0 * (1.0 if i % 2 else 0.15) * minf(1.0, float(l[1]) / 20.0)
			b.append(q - d * ((float(l[0]) + float(l[1])) * tp + rip * tp))
		w.tb_band(a, b, l[2])


func _cuts(w, now: float) -> void:
	cuts = cuts.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in cuts:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var d := Vector2.from_angle(q.a)
		var L: float = q.L
		if not q.has("pt"):
			q["pt"] = _zig(q.p, q.a, L, q.sd, 9.0 if not q.get("dark", false) else 14.0)
		var f: float = clampf(u / float(q.run), 0.0, 1.0)
		var f0: float = pow(clampf((u - float(q.life) + 0.45) / 0.45, 0.0, 1.0), 1.4)
		var dk: bool = q.get("dark", false)
		if dk:   # 黑雾窜过去：地上熏黑一片，慢慢收
			var al: float = ceilf(clampf((float(q.life) - u) / 0.5, 0.0, 1.0) * 4.0) / 4.0
			rag(w, _path(q.p, q.a, L, q.sd), f0, f, float(q.hw) * 0.62, int(q.sd) + 5, [[1.0, Color(FOG[3], 0.42 * al)], [0.62, Color(INK, 0.4 * al)]])
		var wd: float = 7.0 * (0.7 if q.has("taper") else 1.0)
		rag(w, q.pt, f0, f, wd, q.sd, [[1.0, FOG[2] if u > 0.5 else INK], [0.6, INK]])
		var h0: float = maxf(f0, clampf(f - 0.42 + u * 1.5, 0.0, 1.0)) if u < 0.5 else 1.0   # 只有刀口刚过去的那一截是烫的，往尽头收：不拉成一条红线
		if f - h0 > 0.02:
			rag(w, q.pt, h0, f, wd * 0.8, q.sd, [[1.0, RED[2]], [0.55, RED[1]], [0.22, RED[0]]] if u < 0.16 else [[0.8, RED[3]], [0.45, RED[2]]])
	w.tb_flush()


## 正在跑的那道斩光：压在单位上面，不连着 Boss，后面只拖几条长短不一的余光
func _blades(w, now: float) -> void:
	for q in cuts:
		var u: float = now - float(q.t0)
		var run: float = q.run
		if u < 0.0 or u > run + 0.05:
			continue
		var d := Vector2.from_angle(q.a)
		var nv := d.orthogonal()
		var L: float = q.L
		var f: float = clampf(u / run, 0.06, 1.0)
		var hw: float = float(q.hw) * (minf(1.0, 0.45 + f * 0.6) if q.has("taper") else minf(1.0, 0.55 + f * 1.6))
		var c: Vector2 = (q.p as Vector2) + d * L * f + Vector2(0, -12)
		var dk: bool = q.get("dark", false)
		var fat: float = 1.0 if u <= run else 0.45   # 到头那一下收薄，下一格就碎成星
		for i in 5:
			var h: int = h2(q.sd, i + 70)
			var s: float = (float(h % 180) / 100.0 - 0.9) * hw
			var x: float = minf(L * f - 10.0, 46.0 + float(h / 180 % 150))
			if x < 12.0:
				continue
			var o: Vector2 = c + nv * s - d * (hw * 0.95 * pow(s / hw, 2.0) + 8.0)
			var th: float = 2.0 + float(h % 3)
			w.tb_quad(o + nv * th, o - d * x, o - nv * th, o + d * 4.0, FOG[3] if dk or h % 5 == 0 else RED[1 + h % 2])
		if dk:
			_crescent(w, c, d, hw, hw * 0.95, [[-4.0, 34.0 * fat, INK], [0.0, 27.0 * fat, FOG[2]], [9.0, 13.0 * fat, FOG[3]], [0.0, 5.0, RED[2]], [0.0, 2.0, RED[1]]], int(q.sd), 58.0 * fat)
		else:
			_crescent(w, c, d, hw * 1.1, hw * 1.0, [[-3.0, 22.0 * fat, INK], [0.0, 17.0 * fat, RED[2]], [0.0, 11.0 * fat, RED[1]], [1.0, 5.0 * fat, Color(1.25, 1.12, 1.04)]], int(q.sd), 26.0 * fat)
	w.tb_flush()
	stars4 = stars4.filter(func(q): return now - float(q[1]) < 0.24)
	for q in stars4:
		var u: float = now - float(q[1])
		spr("star", 0 if u < 0.035 else (1 if u < 0.15 else 2), q[0], Vector2(23, 20), glow)


## 横扫：披风连着黑雾抡过去。前沿一道红，后面是抡开的黑雾，扫完从后往前散
func _fans(w, now: float) -> void:
	fans = fans.filter(func(q): return now - float(q.t0) < 0.42)
	for q in fans:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var s: float = q.s
		var half: float = q.half
		var f1: float = ease_out(u / 0.13)
		var r: float = q.r
		var p: Vector2 = (q.p as Vector2) + Vector2(0, -8)
		for i in 8:   # 八缕黑雾，半径、长短、快慢各不相同：像甩开的披风下摆，不是一整块
			var h: int = h2(q.sd, i)
			var x1: float = f1 - float(h % 14) / 100.0
			var x0: float = maxf(maxf(0.0, x1 - 0.42 - float(h / 14 % 45) / 100.0), pow(clampf((u - 0.07 - 0.02 * float(h % 4)) / 0.27, 0.0, 1.0), 1.3))
			if x1 - x0 > 0.04:
				var rr: float = r * (0.26 + 0.098 * float(i) + float(h / 630 % 5) / 100.0)
				rag(w, _bow(p, rr, float(q.a), s * half, x0, x1), 0.0, 1.0, 9.0 + 1.3 * float(i) + float(h % 5), h, [[1.0, INK], [0.72, FOG[2]], [0.36, FOG[0] if i % 3 == 1 else FOG[3]]])
		if u < 0.2:   # 刀口走在最前面：外圈一道月牙
			var x0: float = maxf(0.0, f1 - 0.55 * minf(1.0, u / 0.06) + maxf(0.0, u - 0.1) * 4.0)
			if f1 - x0 > 0.03:
				rag(w, _bow(p, r * 0.9, float(q.a), s * half, x0, f1), 0.0, 1.0, 11.0, q.sd, [[1.0, INK], [0.78, RED[2]], [0.5, RED[1]], [0.22, Color(1.25, 1.12, 1.04)]])
	w.tb_flush()


## 扇面上的一段弧：x0–x1 = 从起手那条边到收手那条边走到几成
func _bow(p: Vector2, r: float, a: float, half: float, x0: float, x1: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in 11:
		o.append(p + Vector2.from_angle(a + half * (2.0 * lerpf(x0, x1, float(i) / 10.0) - 1.0)) * r)
	return o


## ==== 黑潮 ====
## 一整道（blade.gd _arc 排的那串弹）：贴地推过去的黑雾浪，前沿一线暗红。画多宽多厚照 mech_fx.wave_outline（判定带）走。
## 从地里涌起来，散的时候碎成一簇簇雾舌
func _tides(now: float) -> void:
	lips.clear()
	var fr: int = Engine.get_process_frames()
	for b in g.ebullets:
		if not b.has("wv") or float(b.life) <= 0.0 or int(b.wv.get("tf", -1)) == fr:
			continue
		b.wv["tf"] = fr
		var dir := Vector2.from_angle(b.wv.a)
		_tide(b, b.pos - dir.orthogonal() * float(b.wv_s) - dir * float(b.wv_f) + Vector2(0, -16), g.shots.hit_r(b), now)


const SHADOW := [Color(0.0, 0.0, 0.02, 0.28)]
const WHITE1 := [Color(1.0, 1.0, 1.0)]


## 一条贴图带子的网格，四格的贴图坐标都备好
func _mesh(p: PackedVector2Array, us: PackedFloat32Array, cell: String, hw: float, off: Vector2, hws: PackedFloat32Array) -> Dictionary:
	var c: Array = cells[cell]
	var sz := Vector2(tx.get_size())
	var n: int = p.size()
	var o := PackedVector2Array()
	var idx := PackedInt32Array()
	var uv: Array = []
	for i in n:
		var d: Vector2 = (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * hw * hws[i]
		o.append(p[i] + d + off)
		o.append(p[i] - d + off)
		if i < n - 1:
			for z in [0, 1, 2, 1, 3, 2]:
				idx.append(i * 2 + z)
	for f in 4:
		var u := PackedVector2Array()
		for i in n:
			var x: float = (float(c[0] + c[2] * f) + 0.5 + (float(c[2]) - 1.0) * us[i]) / sz.x
			u.append(Vector2(x, float(c[1] + c[3]) / sz.y))
			u.append(Vector2(x, float(c[1]) / sz.y))
		uv.append(u)
	return {"i": idx, "p": o, "u": uv}


func _mdraw(m: Dictionary, at: Vector2, f: int, col: Array) -> void:
	var ci: RID = g.wcv.get_canvas_item()
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0.0, at))
	RenderingServer.canvas_item_add_triangle_array(ci, m.i, m.p, PackedColorArray(col), m.u[f], PackedInt32Array(), PackedFloat32Array(), tx.get_rid())
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)


func _tide(b: Dictionary, c: Vector2, R: float, now: float) -> void:
	var q: Dictionary = b.wv
	var age: float = float(b.get("age", 0.0))
	var life: float = float(b.life)
	var dir := Vector2.from_angle(q.a)
	var nv := dir.orthogonal()
	var L: float = q.L
	var bow: float = q.bow
	var sd: int = int(q.get("sd", 0))
	if not seen(c, L):
		return
	var still: bool = age > 0.16 and life > 0.32   # 长满以后外形不变：三张网格算一次存着，每帧只挪位置、换格
	if still and q.has("cr_m"):
		var ms: Array = q.cr_m
		var f: int = (int(now * 9.0) + sd) % 4
		_mdraw(ms[0], c + Vector2(0, 14), 0, SHADOW)
		_mdraw(ms[1], c, f, WHITE1)
		lips.append([ms[2], c, f])
		return
	var at: Vector2 = c
	if still:
		c = Vector2.ZERO
	var up: float = 0.35 + 0.65 * ease_out(age / 0.14)
	var out: float = clampf(life / 0.3, 0.0, 1.0)   # 剩 0.3 秒开始散
	var ext: float = R * 2.3                      # 两头收尖的那一截，沿切线出去
	var n: int = maxi(6, int(L / 22.0))
	var pts := PackedVector2Array()
	var us := PackedFloat32Array()
	var hws := PackedFloat32Array()
	var u0: float = 0.5 + (float(sd % 100) / 100.0 - 0.5) * maxf(0.0, 1.0 - (L + ext * 2.0) / 320.0)
	var pos := PackedFloat32Array([-L * 0.5 - ext, -L * 0.5 - ext * 0.5])
	for i in n + 1:
		pos.append(L * (float(i) / float(n) - 0.5))
	pos.append(L * 0.5 + ext * 0.5)
	pos.append(L * 0.5 + ext)
	for i in pos.size():
		var s: float = pos[i]
		var x: float = clampf(s / (L * 0.5), -1.0, 1.0)
		var over: float = absf(s) - L * 0.5
		var z: Vector2 = c + nv * s + dir * bow * (1.0 - x * x)
		if over > 0.0:
			z -= dir * over * 4.0 * bow / L
		pts.append(z)
		us.append(clampf(u0 + s / 320.0, 0.0, 1.0))
		var h: int = h2(sd, i)
		var k: float = clampf(1.0 - over / ext, 0.1, 1.0) if over > 0.0 else 1.0
		if out < 1.0:   # 一截一截地矮下去
			k *= clampf(out * 1.5 - float(h % 50) / 100.0 + 0.2, 0.3, 1.0)
		hws.append(k * up)
	var hw: float = 26.0 * R / 13.0
	var lp := PackedVector2Array(pts)
	var off: Vector2 = -dir * (13.0 - CREST_MID) * hw / 13.0
	for i in lp.size():
		lp[i] += dir * R / 13.0 * (20.0 * hws[i] - 2.0 * (13.0 - CREST_MID))
	if still:
		q["cr_m"] = [_mesh(pts, us, "crest", hw, off, hws), _mesh(pts, us, "crest", hw, off, hws), _mesh(lp, us, "lip", 6.0 * R / 13.0, Vector2.ZERO, hws)]
		_tide(b, at, R, now)
		return
	var sh := PackedVector2Array(pts)   # 贴地的影子
	for i in sh.size():
		sh[i] += Vector2(0, 14)
	strip(sh, us, "crest", 0, hw, Color(0.0, 0.0, 0.02, 0.28 * up), off, false, hws)
	strip(pts, us, "crest", (int(now * 9.0) + sd) % 4, hw, Color(1.12, 1.12, 1.12) if age < 0.06 else Color.WHITE, off, false, hws)
	lips.append([lp, us, (int(now * 9.0) + sd) % 4, 6.0 * R / 13.0, hws])
	if not q.has("cr_up") and age > 0.02:   # 涌起来那一下
		q["cr_up"] = true
		for i in clampi(int(L / 70.0), 1, 4):
			var h: int = h2(sd, i + 30)
			puff(c + nv * L * (float(h % 90) / 100.0 - 0.45) + Vector2(0, 16) - dir * 8.0, now + 0.02 * float(i), 0.36, dir * 50.0)
	if not q.has("cr_dn") and life < 0.16:
		q["cr_dn"] = true
		var m: int = clampi(int(L / 44.0), 2, 6)
		for i in m:
			var h: int = h2(sd, i + 50)
			puff(c + nv * L * ((float(i) + 0.2 + float(h % 60) / 100.0) / float(m) - 0.5) + dir * bow * 0.6 + Vector2(0, 16), now + 0.02 * float(h % 6), 0.38 + 0.03 * float(h % 6), dir * 36.0)


## ==== 雾舌、雾丘 ====
func puff(p: Vector2, t0: float, life: float, drift: Vector2) -> void:
	if puffs.size() >= 90:
		puffs.pop_front()
	var h: int = h2(int(p.x * 3.0), int(p.y * 5.0))
	puffs.append([p, t0, life, [1, 0, 2, 1, 3, 0, 1, 3][h % 8], h / 8 % 2 == 0, drift])   # 四种大小混着来


func _puffs(now: float) -> void:
	puffs = puffs.filter(func(q): return now - float(q[1]) < float(q[2]))
	for q in puffs:
		var u: float = now - float(q[1])
		if u < 0.0:
			continue
		var k: float = u / float(q[2])
		var p: Vector2 = (q[0] as Vector2) + (q[5] as Vector2) * u * (1.0 - 0.4 * k)
		if not seen(p, 70.0):
			continue
		var cut: float = 32.0 * (1.0 - ease_out(u / 0.1))
		if k > 0.55:   # 从根上断开，往上飘着变短
			p.y -= 26.0 * (k - 0.55)
			cut = maxf(cut, 28.0 * pow((k - 0.55) / 0.45, 1.6))
		stand("wisp", int(q[3]) * 4 + int(u * 12.0 + float(int(q[0].x) % 4)) % 4, p, FOOT.wisp if k <= 0.55 else FOOT.wisp - Vector2(0, cut), Color(lit(p), 1.0 if k < 0.8 else 0.6), q[4], cut)


## 雾丘：拱起来，到点从里面涌出去。i = 0 登场，1 要爬出来的东西，2 黑潮的源头
func _mounds(now: float) -> void:
	for q in mounds:
		var u: float = now - float(q.t0)
		var dur: float = q.dur
		var p: Vector2 = q.p
		if u >= dur and not q.has("b"):
			q["b"] = true
			var d: Vector2 = Vector2.from_angle(q.a) if q.has("a") else Vector2.ZERO
			clod(p, 5 if int(q.i) == 2 else 9, d, 170.0, 200.0, SOOT)
			for i in 2 if int(q.i) == 2 else 4:
				var h: int = h2(int(p.x), i)
				puff(p + Vector2(float(h % 70) - 35.0, float(h / 70 % 14) - 7.0), now + 0.02 * float(i), 0.4 + 0.03 * float(h % 6), Vector2(float(h % 70) - 35.0, 0.0) + d * 60.0)
		var up: float = ease_out(u / maxf(0.05, dur)) if u < dur else 1.0 - clampf((u - dur) / 0.24, 0.0, 1.0)
		if up <= 0.02 or not seen(p, 80.0):
			continue
		var j: float = [-PX, PX][int(now * 26.0) % 2] if u < dur and u > dur * 0.55 else 0.0
		var i: int = (int(now * 10.0) + int(p.x)) % 4
		if int(q.i) == 0:
			spr("mound", i, p + Vector2(j, 0), FOOT.mound, lit(p), int(p.y) % 2 == 0, true, 26.0 * (1.0 - up))
		else:
			stand("mound", i, p + Vector2(j, 0), FOOT.mound, lit(p), int(p.y) % 2 == 0, 26.0 * (1.0 - up))
	mounds = mounds.filter(func(q): return now - float(q.t0) < float(q.dur) + 0.24)


## 黑潮墙：一口气立起来，绕着流一会儿、浪头起伏着，顶上先往外倾，整道拍下去，摊开往外淌一截，渗回地里。连着的一整片，中间不断。
## near = 画在单位上面的那半（它身前立着的）；拍倒以后都贴着地
func _surges(now: float, near: bool) -> void:
	if not near:
		surges = surges.filter(func(q): return now - float(q.t0) < float(q.fall) + 0.36)
	if surges.is_empty():
		return
	bat_open()
	for s in surges:
		var u: float = now - float(s.t0)
		var fall: float = s.fall
		var q: Array = s.q
		if u < 0.0 or (near and u >= fall) or not seen(q[q.size() / 2][0], 420.0):
			continue
		var rise: float = ease_out(u / minf(0.17, fall * 0.55))
		var tip: float = pow(clampf((u - fall + 0.17) / 0.17, 0.0, 1.0), 2.0) * PI * 0.5   # 往外倒了多少
		var k: float = clampf((u - fall) / 0.36, 0.0, 1.0)
		if not near and not s.has("a0"):
			s["a0"] = true
			for i in range(0, q.size(), 4):
				clod(q[i][0], 2, Vector2.ZERO, 120.0, 230.0, SOOT)
		if not near and u >= fall and not s.has("b"):   # 拍在地上那一下
			s["b"] = true
			for i in range(0, q.size(), 3):
				var o: Vector2 = q[i][1]
				clod((q[i][0] as Vector2) + o * float(q[i][3]) * 0.8, 2, o.normalized(), 190.0, 170.0, SOOT)
		_wall_mesh(s, near, u >= fall, rise, tip, k, int(now * 9.0) % 2)
	bat_draw(bat_shut())


func _wall_mesh(s: Dictionary, near: bool, flat: bool, rise: float, tip: float, k: float, fr: int) -> void:
	var c: Array = CELLS.wall
	var sz := Vector2(tx.get_size())
	var x0: float = float(c[0] + c[2] * fr)
	var q: Array = s.q
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var live: float = minf(g.t - float(s.t0), s.fall)
	var run: float = float(int(s.sd) % 160) + floorf(live * 52.0)   # 走到贴图的哪一列（纹素）；立着的时候一直在流
	var up: float = cos(tip)
	var over: float = sin(tip)
	for i in q.size() - 1:
		var a: Vector2 = q[i][0]
		var b: Vector2 = q[i + 1][0]
		var L: float = a.distance_to(b) / PX
		if not flat and near != ((a.y + b.y) * 0.5 > own.y):
			run += L
			continue
		var f0: float = 0.0
		while f0 < 1.0:   # 跨过贴图接缝的那一节拆成两块
			var u0: float = fmod(run, 160.0)
			var f1: float = minf(1.0, f0 + (160.0 - u0) / L)
			var u1: float = u0 + (f1 - f0) * L
			var n: int = pts.size()
			for z in 2:
				var f: float = f0 if z == 0 else f1
				var o: Vector2 = (q[i][1] as Vector2).lerp(q[i + 1][1], f)
				var H: float = lerpf(q[i][2], q[i + 1][2], f) * (1.0 + 0.08 * sin((float(i) + f) * 0.785 - live * 15.0))   # 浪头绕着走，8 节一个来回，48 节正好接上
				var W: float = lerpf(q[i][3], q[i + 1][3], f)
				var p: Vector2 = a.lerp(b, f) + o * W * 0.75 * ease_out(k * 1.3)
				var t: Vector2 = p + Vector2(0, -H * rise * up) + o * W * over * (1.0 - 0.75 * k * k)
				var tu: float = (x0 + clampf(u0 if z == 0 else u1, 0.5, 159.5)) / sz.x
				var m: Color = lit(p)
				m.a = 1.0 - smoothstep(0.55, 1.0, k)
				pts.append(snap(p))
				pts.append(snap(t))
				uvs.append(Vector2(tu, (float(c[1]) + lerpf(20.0, float(c[3]) - 0.5, rise)) / sz.y))
				uvs.append(Vector2(tu, (float(c[1]) + 0.5) / sz.y))
				cols.append(m)
				cols.append(m)
			for z in [0, 1, 2, 1, 3, 2]:
				idx.append(n + z)
			run += (f1 - f0) * L
			f0 = f1 if f1 > f0 + 0.0001 else 1.0
	if not idx.is_empty():
		_bat_add(pts, uvs, cols, idx)


## ==== 亡魂 ====
## 倒在它刀下、跟着它走的：木裂战士和角兽。举（刀 / 角）0.35 秒，砸下去那一下黑潮推出去
func _ghosts(e: Dictionary, now: float) -> void:
	var ss: Array = e.get("shades", [])
	for i in ss.size():
		var s: Dictionary = ss[i]
		var p: Vector2 = s.pos
		if not s.has("cr_t"):
			s["cr_t"] = float(s.get("rise", now))
		if not seen(p, 90.0):
			continue
		var up: float = ease_out((now - float(s.cr_t) - 0.15) / 0.5)
		var u: float = now - float(s.get("swing", -9.0))   # < 0 = 正举着
		var fl: bool = g.ppos.x < p.x
		var i0: int = int(now * 2.6 + float(i) * 0.7) % 2
		_ghost(p + Vector2(0, 18.0 + 2.0 * roundf(sin(now * 2.2 + float(i) * 1.7))), i % 3 == 2, _pose(i % 3 == 2, u, i0), fl, up, now)
		if u >= 0.0 and u < 0.1 and float(s.get("cr_s", -9.0)) != float(s.swing):
			s["cr_s"] = float(s.swing)
			var d := Vector2.from_angle(s.get("aim", 0.0))
			clod(p + d * 40.0 + Vector2(0, 16), 5, d, 170.0, 170.0, SOOT)


static func _pose(beast: bool, u: float, idle: int) -> int:
	if u < -0.35 or u > 0.42:
		return idle
	if beast:
		return 2 if u < 0.0 else (3 if u < 0.18 else 4)
	return 2 if u < -0.13 else (3 if u < 0.0 else (4 if u < 0.2 else 5))


func _ghost(p: Vector2, beast: bool, i: int, fl: bool, up: float, now: float, al := 1.0) -> void:
	if up <= 0.02:
		return
	var c: String = "beast" if beast else "ghost"
	var m: Color = Color(lit(p), al)
	stand(c, i, p, FOOT[c], m, fl, float(CELLS[c][3]) * (1.0 - up))
	if up < 1.0 or int(now * 3.0 + p.x) % 5 == 0:   # 下半身一直是雾
		stand("wisp", 12 + (int(now * 11.0) + int(p.x)) % 4, p + Vector2(0, 4), FOOT.wisp, m, not fl)


## 收尾小斩：亡魂从它影子里站起来，把刚才那一刀再砍一遍
func _followers(now: float) -> void:
	for t in g.warns:
		if str(t.get("vc", "")) != "ghost" or float(t.t) > float(t.dur) + 0.4:
			continue
		var u: float = float(t.t) - float(t.dur)
		if t.done:
			u = maxf(0.0, now - float(t.get("cr_dt", now)))
			if not t.has("cr_dt"):
				t["cr_dt"] = now
		var d := Vector2.from_angle(t.ang)
		_ghost((t.pos as Vector2) + d * 26.0 + Vector2(0, 20), false, _pose(false, u, 0), d.x < 0.0, ease_out((float(t.t)) / 0.28), now)
		t["cr_gp"] = (t.pos as Vector2) + d * 26.0
	for t in g.warns:
		if t.done and t.has("cr_gp") and not t.has("cr_gf"):   # 预警一结算就从表里走了：剩下的动作接到散掉的那张表里
			t["cr_gf"] = true
			fades.append({"p": t.cr_gp, "bst": false, "fl": cos(float(t.ang)) < 0.0, "t": now + 0.2, "sw": now})


## 散掉：先定一下，再从头往下化成雾舌
func _fades(now: float) -> void:
	for q in fades:
		var u: float = now - float(q.t)
		if u >= 0.0 and not q.has("b"):
			q["b"] = true
			for i in 3:
				puff((q.p as Vector2) + Vector2(float(i - 1) * 16.0, 14.0), now + 0.05 * float(i), 0.5, Vector2(0, -20))
		_ghost((q.p as Vector2) + Vector2(0, 20), q.bst, _pose(q.bst, now - float(q.sw), 0), q.fl, 1.0 - pow(clampf(u / 0.28, 0.0, 1.0), 1.5), now, 1.0 if u < 0.14 else 0.6)
	fades = fades.filter(func(q): return now - float(q.t) < 0.28)


## ==== 手上的东西 ====
## 处刑：刀往后引，刀尖上先聚起一团暗红漩涡，越转越紧，斩光从里面甩出去
func _swirls(w, e: Dictionary, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("vc", "")) != "exec" or not is_same(t.owner, e):
			continue
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var c: Vector2 = feet(e) + Vector2(-71.0 * side(e, g.ppos), -22)
		var r: float = 26.0 * minf(1.0, k * 4.0) * (1.0 - 0.45 * k)
		for i in 4:
			var h: int = h2(int(t.pos.x), i)
			var q := PackedVector2Array()
			for z in 7:
				var x: float = float(z) / 6.0
				var a: float = TAU * float(i) / 4.0 + now * (7.0 + 9.0 * k) + x * 2.5
				q.append(c + Vector2(cos(a), sin(a) * 0.86) * r * (1.0 - x * 0.9) * (0.8 + float(h % 40) / 100.0))
			rag(w, q, 0.0, 1.0, 9.0, h, [[1.0, INK], [0.62, RED[3]], [0.36, RED[2] if i % 2 else RED[1]]])
		var s: float = 4.0 + 6.0 * k + 2.0 * float(int(now * 20.0) % 2)
		w.tb_quad(c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0), RED[1].lerp(Color(1.25, 1.14, 1.06), k * k))
	w.tb_flush()


## 漆黑长枪：在它身边凝出来，掷出去，斜插在尽头抖两下，化成雾
func _spears(now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("vc", "")) != "spear" or t.has("cr_pre"):
			continue
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var d := Vector2.from_angle(t.ang)
		var j: float = [-PX, PX][int(now * 28.0) % 2] if k > 0.6 else 0.0
		var c: Vector2 = (t.pos as Vector2) + Vector2(0, -52.0 + j) - d * (18.0 + 34.0 * ease_out((k - 0.5) * 2.0))   # 出手前往后引
		_spear(c - d * 150.0, c + d * 150.0, 0.0, ease_out(k * 1.8), Color(1.25, 1.2, 1.2) if k > 0.9 else glow)
		if fmod(now, 0.09) < 0.02 and k < 0.75:
			puff(c + d * (260.0 * ease_out(k * 1.8) - 130.0) + Vector2(0, 26), now, 0.34, Vector2(0, -30))
	spears = spears.filter(func(q): return now - float(q.t0) < 0.95)
	for q in spears:
		var u: float = now - float(q.t0)
		var d := Vector2.from_angle(q.a)
		var end: Vector2 = (q.p as Vector2) + d * float(q.L)
		if u < 0.09:
			var tip: Vector2 = ((q.p as Vector2) + Vector2(0, -45)).lerp(end, pow(clampf(u / 0.09, 0.0, 1.0), 1.3)) + d * 60.0 * (1.0 - u / 0.09)
			_spear(tip - (end - q.p).normalized() * 300.0, tip, 0.0, 1.0, Color(1.25, 1.2, 1.2))
			continue
		var v: float = u - 0.09
		var sw: float = sin(v * 62.0) * 9.0 * maxf(0.0, 1.0 - v / 0.3)
		var bk: Vector2 = (-d * 170.0 + Vector2(0, -92.0)).normalized()
		var gone: float = pow(clampf((v - 0.5) / 0.34, 0.0, 1.0), 1.3)
		if gone < 0.95:
			_spear(end + bk * 232.0 + bk.orthogonal() * sw, end - bk * 14.0, gone, 1.0, lit(end))
		if v > 0.5 and not q.has("b"):
			q["b"] = true
			for i in 5:
				puff(end + bk * (40.0 + 44.0 * float(i)), now + 0.06 * float(4 - i), 0.4, Vector2(0, -26))


## 从 a（枪尾）到 b（枪尖）贴一把枪，只露 u0–u1 那一段
func _spear(a: Vector2, b: Vector2, u0: float, u1: float, col: Color) -> void:
	var p := PackedVector2Array()
	var us := PackedFloat32Array()
	for i in 3:
		var f: float = lerpf(u0, u1, float(i) / 2.0)
		p.append(a.lerp(b, f))
		us.append(f)
	strip(p, us, "spear", 0, -16.0 if b.x < a.x else 16.0, col)


## 降下国度：攥着的拳头上凝出黑球，抛上去，悬在头顶胀大，砸下来
func _orbs(w, es: Array, now: float) -> void:
	orbs = orbs.filter(func(q): return now - float(q.t0) < float(q.dur) + 0.05 and not q.e.get("dead", false))
	for q in orbs:
		var u: float = (now - float(q.t0)) / float(q.dur)
		if u < 1.0:
			_orb(w, fist(q.e), 0.4 * u, now)
	for t in g.warns:
		if t.done or str(t.get("vc", "")) != "drop":
			continue
		if not t.has("cr_fr"):
			t["cr_fr"] = fist(t.owner)
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var to: Vector2 = t.pos
		var top: Vector2 = to + Vector2(0, -190.0)
		var c: Vector2
		if k < 0.5:
			var f: float = ease_out(k / 0.5)
			c = (t.cr_fr as Vector2).lerp(top, f) + Vector2(0, -70.0 * sin(f * PI))
		elif k < 0.88:
			c = top + Vector2([-PX, PX][int(now * 24.0) % 2] if k > 0.7 else 0.0, -10.0 * sin((k - 0.5) / 0.38 * PI * 0.5))   # 悬着，越攒越抖
		else:
			c = (top + Vector2(0, -10)).lerp(to + Vector2(0, -8), pow((k - 0.88) / 0.12, 2.0))
			if fmod(now, 0.034) < 0.018:
				puff(c + Vector2(0, 20), now, 0.26, Vector2.ZERO)
		_orb(w, c, 0.4 + 0.6 * minf(1.0, k / 0.8), now)
	if es.is_empty():
		orbs.clear()


func fist(e: Dictionary) -> Vector2:
	return feet(e) + Vector2(19.0 * side(e, g.ppos), -89.0)


func _orb(w, c: Vector2, k: float, now: float) -> void:
	var r: float = 6.0 + 24.0 * k
	for i in 5:   # 外面绕着往里卷的黑雾
		var h: int = h2(i, 77)
		var q := PackedVector2Array()
		for z in 6:
			var x: float = float(z) / 5.0
			var a: float = now * 6.0 + TAU * float(i) * 0.382 + x * 2.1
			q.append(c + Vector2(cos(a), sin(a) * 0.86) * lerpf(r * (1.7 + float(h % 40) / 100.0), r * 0.7, x))
		rag(w, q, 0.0, 1.0, 2.0 + 5.0 * k, h, [[1.0, INK], [0.5, FOG[1] if i % 2 else RED[3]]])
	_ball(w, c, r + 3.0, now, 4, INK)
	_ball(w, c, r, now, 8, FOG[3])
	w.tb_flush()
	if k > 0.35:
		mid_at("orb", int(now * 14.0) % 3, c, glow)


## 坍缩恐惧：四面的雾往面具里吸，身前鼓起一团黑壳红芯，越胀越大
func _collapse(w, e: Dictionary, now: float) -> void:
	for t in g.warns:
		if not t.done and str(t.get("vc", "")) == "collapse" and is_same(t.owner, e) and fmod(now, 0.1) < 0.02:
			var h: int = h2(int(now * 60.0), 5)
			puff(gp(t.pos, float(t.r) * (0.5 + float(h % 45) / 100.0), float(h % 628) / 100.0), now, 0.45, (Vector2.from_angle(float(h % 628) / 100.0) * -90.0))
	w.tb_flush()


func _core(w, e: Dictionary, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("vc", "")) != "collapse" or not is_same(t.owner, e):
			continue
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var c: Vector2 = (e.pos as Vector2) + Vector2(0, -22)
		var left: float = float(t.dur) - float(t.t)
		var r: float = lerpf(8.0, 44.0, pow(k, 1.4)) + 2.5 * sin(now * (10.0 + 16.0 * k))
		if left < 0.12:   # 炸开前先往里一缩
			r *= lerpf(0.42, 1.0, left / 0.12)
		for i in 7:   # 吸进去的雾，外粗里细
			var q := PackedVector2Array()
			var h: int = h2(int(e.id), i + 11)
			var f: float = fmod(now * (0.9 + float(h % 50) / 100.0) + float(h % 97) / 97.0, 1.0)
			for z in 6:
				var x: float = clampf(f + float(z) * 0.08 - 0.2, 0.0, 1.0)
				var a: float = TAU * float(i) * 0.382 + x * 2.6
				q.append(c + Vector2(cos(a), sin(a) * 0.8) * lerpf(r + 62.0, r * 0.7, x))
			rag(w, q, 0.0, 1.0, 6.0, h, [[1.0, Color(INK, 0.9 * k + 0.1)], [0.5, FOG[1] if i % 3 else RED[3]]])
		_ball(w, c, r + 4.0, now, 3, INK)
		_ball(w, c, r, now, 5, FOG[2])
		_ball(w, c + Vector2(-r * 0.1, -r * 0.1), r * 0.8, now, 7, FOG[3])
		_ball(w, c, r * (0.3 + 0.12 * sin(now * 18.0)), now, 9, RED[2])
		_ball(w, c, r * 0.18, now, 11, RED[1] if k < 0.8 else RED[0])
	w.tb_flush()


## 不圆的一团：边上几个角慢慢转
func _ball(w, c: Vector2, r: float, now: float, sd: int, col: Color) -> void:
	var q := PackedVector2Array()
	for i in 18:
		var a: float = TAU * float(i) / 18.0
		q.append(snap(c + Vector2.from_angle(a) * r * (1.0 + 0.1 * sin(a * 3.0 + now * 6.0 + float(sd)) + 0.06 * sin(a * 7.0 - now * 9.0 + float(sd) * 2.0))))
	w.tb_star(c, q, col, true)


## ==== 国度 ====
## 国度往外长：雾舌从边上随便哪儿往外舔一下，半秒就散（不摆成一圈，摆成圈就成石头了）。o = 记着上一拍的字典。
## 落在别的国度里面的不画，只有整片黑雾最外面在动
func _lap(o: Dictionary, p: Vector2, r: float, now: float) -> void:
	var b: int = int(now / 0.06)
	if int(o.get("cr_lap", -1)) == b:
		return
	o["cr_lap"] = b
	var all: Array = _fields()
	for i in clampi(int(r / 80.0), 1, 4):
		var h: int = h2(int(p.x) + i * 97, int(p.y) + b)
		var a: float = TAU * float(h % 1000) / 1000.0
		var q: Vector2 = gp(p, r * (0.93 + float(h / 1000 % 8) / 100.0), a)
		if seen(q, 60.0) and not all.any(func(k): return k[0] != p and ((q - k[0]) * Vector2(1.0, 1.0 / g.combat.GROUND_Y)).length() < float(k[1]) * 0.97):
			puff(q + Vector2(0, 8), now, 0.42 + 0.03 * float(h / 8000 % 8), gp(Vector2.ZERO, 62.0, a))


## 场上所有的国度 [心, 半径]
func _fields() -> Array:
	var km = g.mech("kingdom")
	return [] if km == null else (km.list as Array).filter(func(k): return k.kind == "boss" or k.kind == "chaos").map(func(k): return [k.pos, float(k.r)])


## 国度蔓延：长的时候边上一直往外舔，看得见它在往外走
func _spreading(e: Dictionary, now: float) -> void:
	var sp = e.get("spread")
	if not (sp is Dictionary) or now < float(sp.t0):
		return
	for it in sp.ks:
		_lap(it, it.k.pos, float(it.k.r), now)


## 在国度里杀敌：冰从边上往里长，前沿一线亮，立着几簇冰晶；长满了整片冻住、碎掉（原来是一圈进度弧）
func _kingdoms(now: float) -> void:
	var km = g.mech("kingdom")
	if km == null:
		return
	var fr: int = Engine.get_process_frames()
	for k in km.list:
		var c: float = float(k.get("crack", 0.0))
		if c <= 0.0 or not (k.kind == "boss" or k.kind == "chaos"):
			continue
		var key := Vector2i((k.pos as Vector2).round())
		var o: Array = kds.get(key, [k.pos, 0.0, 0.0, 0, -9.0, 0.0])
		if c > float(o[2]) + 0.001:
			o[5] = o[2]
			o[4] = now
		o[1] = float(k.r)
		o[2] = c
		o[3] = fr
		kds[key] = o
		if seen(k.pos, float(k.r) + 40.0):
			_ice(k.pos, float(k.r), c, float(o[5]), now - float(o[4]), o)
	for key in kds.keys():
		var o: Array = kds[key]
		if fr - int(o[3]) > 1:
			kds.erase(key)
			if float(o[2]) > 0.75 and seen(o[0], float(o[1])):
				_shatter(o[0], float(o[1]), now)


## o = 这片国度在 kds 里那一条；[6] 记着上一次画的冰面：[心, 半径, 长了多少, 三角形, 颜色, 前沿那圈点]。
## 冰窜完以后到下一次击杀之前一点不变，直接把上次的三角形交上去（docs/50 §54.20）
func _ice(p: Vector2, r: float, c: float, c0: float, since: float, o: Array) -> void:
	var w = g.world
	var sd: int = h2(int(p.x), int(p.y)) % 9973
	var on: float = lerpf(c0, c, ease_out(since / 0.22))   # 每杀一只往里窜一截
	var had: Array = o[6] if o.size() > 6 else []
	if had.is_empty() or had[0] != p or had[1] != r or had[2] != on:
		had = _ice_face(w, p, r, on, sd)
		o.resize(7)
		o[6] = had
	else:
		w.tb_raw(had[3], had[4])
	if since < 0.16:   # 往里窜的那一下前沿才亮
		w.tb_lines(had[5], Color(1.3, 1.3, 1.3), 3.0, true)
	w.tb_flush()
	var m: int = clampi(int(r * r / 1500.0), 7, 24)   # 冰晶：先到的留在后面，新长的立在前沿
	for i in m:
		var need: float = (float(i) + 0.5) / float(m)
		if need > on:
			break
		var h: int = h2(sd, i + 31)
		var q: Vector2 = gp(p, r * 0.92 * sqrt(1.0 - 0.94 * need), TAU * float(i) * 0.38197 + float(h % 40) / 80.0)
		if seen(q, 40.0):
			var fresh: bool = need > c0 and since < 0.12
			stand("frost", h % 4, q, FOOT.frost, Color(1.35, 1.35, 1.35) if fresh else lit(q), h % 2 == 0, 20.0 * (1.0 - ease_out(since / 0.14)) if need > c0 else 0.0)


func _ice_face(w, p: Vector2, r: float, on: float, sd: int) -> Array:
	var mk: int = w.tb_mark()
	var ri: float = r * 0.95 * sqrt(maxf(0.0, 1.0 - 0.97 * on))
	var out := PackedVector2Array()
	var mid0 := PackedVector2Array()
	var inn := PackedVector2Array()
	var n: int = clampi(int(r / 4.0), 24, 64)
	for i in n + 1:
		var a: float = TAU * float(i) / float(n)
		var h: int = h2(sd, i % n)
		var jag: float = (float(h % 100) / 100.0) * (0.3 if i % 2 == 0 else 0.08)
		out.append(gp(p, r * (0.95 + 0.03 * float(h / 100 % 10) / 9.0), a))
		inn.append(gp(p, maxf(2.0, ri * (1.0 - jag)), a))
		mid0.append(gp(p, lerpf(ri, r * 0.95, 0.34) * (1.0 + 0.04 * float(h / 1000 % 10) / 9.0), a))
	w.tb_band(out, inn, Color(0.62, 0.74, 0.88, 0.42))
	w.tb_band(mid0, inn, Color(0.82, 0.90, 0.98, 0.42))
	for i in 9:   # 冰面上的裂纹：从边上往里，长短不一
		var h: int = h2(sd, i + 300)
		var a: float = TAU * (float(i) + float(h % 80) / 100.0) / 9.0
		var x1: float = lerpf(r * 0.95, ri, 0.45 + float(h / 80 % 50) / 100.0)
		var q := PackedVector2Array()
		for z in 5:
			q.append(gp(p, lerpf(r * 0.95, x1, float(z) / 4.0), a + (float(h2(h, z) % 40) - 20.0) / 160.0))
		rag(w, q, 0.0, 1.0, 2.6, h, [[1.0, Color(0.90, 0.96, 1.0, 0.75)]])
	return [p, r, on, w.tb_cut(mk), w.tb_cut_cols(mk), inn]


func _shatter(p: Vector2, r: float, now: float) -> void:
	var sd: int = h2(int(p.x), int(p.y)) % 9973
	hit.light(p, r * 1.8, Color(0.62, 0.86, 1.2), 0.42)
	hit.boom(p, r, now, sd, [Color(1.3, 1.3, 1.3), SNOW[0], SNOW[2]])
	hit.frost_bits(p, 14, r * 0.8)
	hit.splat(p, r * 1.1, now, sd, [SNOW[2], SNOW[1], SNOW[0]], 1.2, 34)
	clod(p, 20, Vector2.ZERO, 260.0, 330.0, SNOW)
	_throw(p, 9, Vector2.ZERO, 230.0, 420.0, "chip")
	for i in 5:
		var h: int = h2(sd, i)
		puff(gp(p, r * float(h % 80) / 100.0, TAU * float(i) * 0.382), now + 0.03 * float(i), 0.55, Vector2(0, -24))
	shake(2.4)

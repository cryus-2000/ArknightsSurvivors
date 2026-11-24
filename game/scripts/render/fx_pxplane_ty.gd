## 提丰转平面（docs/404，fx/px_plane = 1）：fx_pxplane.gd 按 id 转来的一节。全部运行时逐美术像素画（2 世界像素格、15 fps 统一节拍），不烤帧条。
## 照原作 typhon.ab（tools/ref_fx/rebuild_prefab.py 回放，关键帧在主仓库 Claude outputs/typhon_ref/）：紫色系——
##   普攻：弓口白色四芒星一闪（attack_01_start）→ 箭身暗、箭头紫白、身后一缕紫色细尾（attack_01_trail）→ 命中暗紫爆星 + 两三点白火星（attack_01_hit）；
##   S1：身边紫色小三角上飘（skill_01_buff）；S2：箭头更白、两侧白色弯须（skill_02_trail），命中多两枚紫色叉星（skill_02_hit）；
##   S3：弓口紫白星芒蓄满（start_02 / 05）→ 标记 = 目标身上紫芯 + 四枚白色透镜准星（mark_01 / 02）→ 白箭从天斜落（start_04）、竖插入地带白须（hit_01）、
##       落点暗紫裂星 + 黑碎片（hit_02）。
## 本作补：天赋停顿 = 脚下一圈泥色下沉纹；精一满层 = 箭身转黑、两侧黑影；精二钉影 = 插地黑箭 + 不规整的空间涟漪（断弧、半径抖动、爆亮后冷却，不画规整同心圈）。
## 只画：读玩法状态（o.ext.bul / o.ext.ty）与事件，不写玩法状态、不取玩法随机数（画面散布用哈希 / g.vrng）。
extends RefCounted

const Pxp = preload("res://scripts/render/fx_pxplane.gd")
const Bal = preload("res://scripts/core/balance.gd")

const VD := Color("#1e1030")
const V1 := Color("#3b1d5e")
const V2 := Color("#6b3fb3")
const V3 := Color("#a57cf0")
const V4 := Color("#d9c6ff")
const WH := Color("#f6f0ff")
const BK := Color("#0b0810")
const SH := Color("#3a2e45")      # 箭杆
const FL := Color("#cfc6dc")      # 箭羽
const MUD := [Color("#1a1217"), Color("#2e2030"), Color("#4b3358")]
const BLUE := Color("#6f7cff")    # S1 冷蓝辉光（原作 skill_01_buff 的蓝晕，只给照地光）

const HIT_CAP := 4      # 每拍至多几处命中爆星
const RAIN_CAP := 6     # 一轮箭雨至多画几支
const FX_MAX := 96

var _parent: WeakRef
var r:
	get:
		return _parent.get_ref()
var g
var _fx: Array = []     # 一次性件：{k, oid, t0, …}
var _beat := {}


func _init(px) -> void:
	_parent = weakref(px)
	g = px.g


static func _h(x: float) -> float:
	var v: float = sin(x * 12.9898) * 43758.5453
	return v - floor(v)


func _beat_n(o, k: String) -> int:
	var b: int = int(floor(g.t * 15.0))
	var key: String = str(o.id) + k
	var e = _beat.get(key)
	if e == null or int(e[0]) != b:
		_beat[key] = [b, 1]
		return 1
	e[1] = int(e[1]) + 1
	return int(e[1])


func _add(o, it: Dictionary) -> void:
	it["oid"] = str(o.id)
	if not it.has("t0"):
		it["t0"] = g.t
	it["sd"] = float(it.get("sd", _h(g.t * 7.3 + float(_fx.size()))))
	_fx.append(it)
	if _fx.size() > FX_MAX:
		_fx.pop_front()


func _fr(it: Dictionary) -> int:
	return r.frame_of(float(it.t0))


func _ty(o) -> Dictionary:
	var e = o.get("ext")
	if e is Dictionary and e.has("ty"):
		return e.ty
	return {}


func _fang_full(o) -> bool:
	var ty := _ty(o)
	return not ty.is_empty() and int(ty.get("fang", 0)) >= 5


func _s2_on(o) -> bool:
	return o.s_t[1] > 0.0 or o.perm_on[1]


func _s3_on(o) -> bool:
	var ty := _ty(o)
	var ex = o.get("ext")
	if ty.is_empty() or not (ex is Dictionary):
		return false
	var am = ex.get("ammo")
	return am is Array and int(am[2]) > 0 and not (ty.get("hunt", {}) as Dictionary).is_empty()


# ================================================================ 事件

func ev(o, kind: String, d: Dictionary, t: int, R, p: Dictionary) -> void:
	if _D() > 0 and _ev2(o, kind, d, t, R):
		return
	match kind:
		"ty_fire":
			var mz: Vector2 = d.get("mz", o.pos + Vector2(0, -24))
			_add(o, {"k": "flash", "p": mz, "big": d.get("heavy", false), "dir": d.get("d", Vector2.RIGHT)})
			R._light(o, mz, 70.0 if not d.get("heavy", false) else 110.0, 0.3, 0.1, V3)
		"exu_hit":
			if _beat_n(o, "hit") > HIT_CAP:
				return
			var e = d.get("e")
			var at: Vector2 = d.get("at", e.pos if e != null else o.pos)
			var dark: bool = _fang_full(o) and t >= 1
			_add(o, {"k": "hit", "p": at, "gy": (e.pos.y if e != null else at.y) + 1.0, "dark": dark, "s2": _s2_on(o) and t >= 1, "big": dark})
			if _beat_n(o, "tw") <= 1:   # 每拍只给一处撒白色小星（多处同时命中时不糊成一片白屑）
				R._grains(o, at, (e.pos.y if e != null else at.y) + 2.0, "twinkle", 1 + (1 if dark else 0), {"c0": WH, "c1": V4})
			if _beat_n(o, "hl") <= 1:   # 每拍至多一盏，多处同时命中不叠成一片白光
				R._light(o, at, 45.0, 0.18, 0.08, V3)
		"ty_mire":
			var e2 = d.get("e")
			if e2 == null or _beat_n(o, "mire") > 3:
				return
			_add(o, {"k": "mire", "e": e2, "p": e2.pos, "rr": float(e2.r)})
			R._grains(o, e2.pos + Vector2(0, -4), float(e2.pos.y) + 2.0, "drop", 3, {"c0": V1, "c1": MUD[1]})
		"ty_pin":
			var e3 = d.get("e")
			if e3 == null:
				return
			_add(o, {"k": "rip", "p": e3.pos, "R": 40.0, "hot": true})
			R._grains(o, e3.pos + Vector2(0, -6), float(e3.pos.y) + 2.0, "tri", 2, {"c0": BK, "c1": V1, "grain_sz": [4, 6]})
			R._light(o, e3.pos, 50.0, 0.25, 0.1, V3)
		"ty_echo":
			if _beat_n(o, "echo") > 2:
				return
			_add(o, {"k": "rip", "p": d.get("at", o.pos), "R": float(d.get("r", 90.0))})
		"ty_ripple":
			if _beat_n(o, "ripn") > 2:
				return
			_add(o, {"k": "rip", "p": d.get("at", o.pos), "R": float(d.get("r", 60.0)), "thin": true})
		"ty_trap":
			_add(o, {"k": "trapin", "p": d.get("at", o.pos)})
		"ty_mark":
			var e4 = d.get("e")
			if e4 != null:
				_add(o, {"k": "markin", "e": e4})
		"ty_rain":
			var pts: Array = d.get("pts", [])
			for i in mini(RAIN_CAP, pts.size()):
				var q: Vector2 = pts[i]
				_add(o, {"k": "fall", "p": q, "t0": g.t + 0.025 * i, "sd": _h(q.x * 0.13 + q.y * 0.07 + g.t)})
			if not pts.is_empty():
				R._light(o, pts[0], 70.0, 0.2, 0.1, V3)
		"skill":
			var i: int = int(d.get("i", 0))
			var bow: Vector2 = o.pos + Vector2(14.0 * float(o.face), -26)
			match i:
				0:
					R._grains(o, o.pos + Vector2(0, -20), float(o.pos.y) + 2.0, "rise", 6, {"c0": V3, "c1": V4})
					R._light(o, o.pos + Vector2(0, -16), 70.0, 0.25, 0.25, BLUE)
					_add(o, {"k": "flash", "p": bow, "big": false, "dir": Vector2(o.face, 0)})
				1:
					_add(o, {"k": "flash", "p": bow, "big": true, "dir": Vector2(o.face, 0)})
					_add(o, {"k": "xspk", "p": o.pos + Vector2(0, -22)})
					R._light(o, bow, 60.0, 0.25, 0.15, V3)
				2:
					_add(o, {"k": "charge", "p": bow, "life": 0.5})
					_add(o, {"k": "fog", "p": o.pos, "R": 34.0, "life": 0.5})
					_add(o, {"k": "upshot", "p": bow, "t0": g.t + 0.3})
					R._light(o, bow, 70.0, 0.3, 0.3, V3)
		"ty_ult_draw":
			var org: Vector2 = d.org
			_add(o, {"k": "charge", "p": org + (d.d as Vector2) * 10.0, "life": 0.45, "big": true})
			_add(o, {"k": "fog", "p": o.pos, "R": 46.0, "life": 0.6})
			_add(o, {"k": "swoosh", "p": org, "d": d.d, "life": 0.45})
			R._light(o, org, 90.0, 0.35, 0.4, V3)
		"ty_ult_shot":
			_add(o, {"k": "ushot", "a": d.a, "b": d.b, "d": d.d})
			for e5 in d.get("es", []):
				_add(o, {"k": "upin", "p": e5.pos, "life": 1.5, "sd": _h(float(e5.id) * 0.71)})
			R._light(o, (d.a as Vector2).lerp(d.b, 0.3), 120.0, 0.4, 0.2, V4)
		"ty_ult_rip":
			var c: Vector2 = d.c
			_add(o, {"k": "crack", "p": c, "R": float(d.get("r", 90.0)), "sd": _h(c.x * 0.31 + float(d.get("i", 0)))})
			_add(o, {"k": "rip", "p": c, "R": float(d.get("r", 90.0)), "hot": true})
			R._light(o, c, 80.0, 0.35, 0.1, V4)
			R._grains(o, c + Vector2(0, -4), c.y + 2.0, "tri", 2, {"c0": BK, "c1": V1, "grain_sz": [4, 6]})
		"ty_link":
			_add(o, {"k": "lshot", "a": d.fp, "b": d.tp})
			var e6 = d.get("e")
			if e6 != null:
				_add(o, {"k": "hit", "p": d.tp, "gy": float(e6.pos.y) + 1.0, "dark": true, "big": true, "t0": g.t + 0.08})
				_add(o, {"k": "upin", "p": e6.pos, "life": 1.0, "sd": _h(float(e6.id) * 0.53), "t0": g.t + 0.08})
				_add(o, {"k": "rip", "p": e6.pos, "R": 46.0, "hot": true, "t0": g.t + 0.08})
			R._light(o, d.tp, 80.0, 0.3, 0.12, V3)


# ================================================================ 生命周期

const LIFE := {"flash": 0.14, "hit": 0.2, "mire": 0.34, "rip": 0.28, "trapin": 0.3, "markin": 0.27, "fall": 0.42, "xspk": 0.27,
	"upshot": 0.2, "ushot": 0.55, "upin": 1.5, "crack": 0.34, "lshot": 0.3, "mzs1": 0.26, "mzs2": 0.24, "halo": 0.42, "warc": 0.4, "suck": 0.25, "acrack": 0.8, "gshard": 0.85, "pshock": 0.6, "slip": 0.4, "uwarp": 0.5, "ushade": 1.45, "ustake": 1.25, "hit2": 0.36, "icecl": 0.45, "ushot2": 0.9, "shadow": 1.4, "upshot2": 0.24, "rring": 0.7, "lcrack": 1.1, "garr": 0.07, "mzs3": 0.24, "pcol": 0.3}


func _alive(it: Dictionary) -> bool:
	var life: float = float(it.get("life", LIFE.get(str(it.k), 0.3)))
	return g.t - float(it.t0) < life + 0.02


func _gc() -> void:
	_fx = _fx.filter(func(it): return _alive(it))


# ================================================================ 地面层

func draw_floor(o) -> void:
	_gc()
	var cv = o.cv
	var id: String = str(o.id)
	var ty := _ty(o)
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"mire":
				_mire(cv, it)
			"rip":
				_rip(cv, it)
			"fog":
				_fog(cv, it)
			"crack":
				_crack(cv, it)
			"shadow":
				_shadow(cv, it)
			"lcrack":
				_lcrack(cv, it)
			"ushade":
				_ushade(cv, it)
			"warc":
				_warc(cv, it)
			"ustake":
				_stake_shadow(cv, it.p)
			"rring":
				var mk0 = ty.get("mark") if not ty.is_empty() else null
				if mk0 != null and not mk0.dead:
					_rring(cv, mk0.pos, it)
	if _D() == 1 and not ty.is_empty() and ty.get("mark") != null and not (ty.get("hunt", {}) as Dictionary).is_empty() and not ty.mark.dead:
		_rring(cv, ty.mark.pos, {})   # S3 箭雨范围圈（11-23 用户：画一个圆作为范围）
	if not ty.is_empty():
		for s in ty.get("stakes", []):
			_stake_shadow(cv, s.p)
		for tr in ty.get("traps", []):
			_trap(cv, tr)


func draw_over(o) -> void:
	var cv = o.cv
	var id: String = str(o.id)
	var ty := _ty(o)
	if o.pos != Vector2.INF and o.s_t[0] > 0.0:
		if _D() > 0:
			_s1_aura(cv, o)
		else:
			_s1_shards(cv, o)
	if o.pos != Vector2.INF and _D() == 1 and _s2_on(o):
		_s2_aura(cv, o)
	if o.pos != Vector2.INF and _D() == 1 and _s3_on(o):
		_s3_aura(cv, o)
	if _D() == 1:
		_arm(str(o.id), 0.35)
		_post_tick(o)
	if not ty.is_empty() and ty.get("mark") != null and not (ty.get("hunt", {}) as Dictionary).is_empty():
		var mk = ty.mark
		if not mk.dead:
			_mark(cv, mk, false)
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"markin":
				if it.e != null and not it.e.dead:
					_mark(cv, it.e, true, _fr(it))
			"charge":
				_charge(cv, it)
			"swoosh":
				_swoosh(cv, it)
			"ushot":
				_ushot(cv, it)
			"ushot2":
				_ushot2(cv, it)
			"mzs3":
				_mzs3(cv, it)
			"pcol":
				_pcol(cv, it)
			"upshot2":
				_upshot2(cv, it)
			"gather":
				_gather(cv, it)
			"s1burst":
				_s1burst(cv, it)
			"s2burst":
				_s2burst(cv, it)
			"mzs1":
				_mzs1(cv, it)
			"uwarp":
				_uwarp(cv, it)
			"acrack":
				_acrack(cv, it)
			"mzs2":
				_mzs2(cv, it)
			"lshot":
				_lshot(cv, it)
			"upshot":
				_upshot(cv, it)


## 立起层：箭、命中爆星、插地黑箭、落箭
func sort_items(o, out: Array) -> void:
	var st = o.get("ext")
	if st is Dictionary and st.has("bul"):
		var bs: Array = st.bul
		for i in range(maxi(0, bs.size() - 16), bs.size()):
			var bu: Dictionary = bs[i]
			out.append({"tyrt": "arrow", "b": bu, "o": o, "gy": (bu.p as Vector2).y + 24.0})
	var vg = o.get("vg")
	if vg is Dictionary and not vg.is_empty():
		for xb in vg.get("bul", []):
			out.append({"tyrt": "xarrow", "b": xb, "o": o, "gy": (xb.p as Vector2).y + 1.0})
	var ty := _ty(o)
	if not ty.is_empty():
		for s in ty.get("stakes", []):
			out.append({"tyrt": "stake", "s": s, "gy": (s.p as Vector2).y + 10.0})   # 排在周围敌人之上（密集怪群里也看得到插地黑箭）
	var id: String = str(o.id)
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"flash", "hit", "fall", "xspk", "upin", "hit2", "rain2", "icecl", "halo", "ustake", "garr":
				out.append({"tyrt": str(it.k), "it": it, "o": o, "gy": float(it.get("gy", (it.p as Vector2).y + 1.0)) + (6.0 if str(it.k) == "hit" else 0.0)})


func draw_rt(ci, it: Dictionary) -> void:
	match str(it.tyrt):
		"arrow":
			var bu: Dictionary = it.b
			var tyd: Dictionary = bu.get("ty", {})
			var o = it.o
			var t: int = r.tier(o)
			if _D() > 0:
				_arrow2(ci, bu.p, bu.v, o, {"dark": int(tyd.get("fang", 0)) >= 5 and t >= 1, "s2": tyd.get("s2", false), "heavy": tyd.has("root"), "pin": tyd.get("pin", false), "t": t, "p0": tyd.get("p0", bu.p)})
				return
			_arrow(ci, bu.p, bu.v, {"dark": int(tyd.get("fang", 0)) >= 5 and t >= 1, "s2": tyd.get("s2", false), "heavy": tyd.has("root"), "pin": tyd.get("pin", false), "t": t})
		"garr":
			var gi: Dictionary = it.it
			var gd: Dictionary = gi.tyd
			_arrow2(ci, gi.p, gi.v, it.o, {"dark": int(gd.get("fang", 0)) >= 5 and r.tier(it.o) >= 1, "s2": gd.get("s2", false), "heavy": gd.has("root"), "pin": gd.get("pin", false), "t": r.tier(it.o), "p0": gd.get("p0", gi.p)})
		"xarrow":
			var xb: Dictionary = it.b
			_arrow(ci, (xb.p as Vector2) + Vector2(0, -18.0), xb.v, {"small": true, "t": 0})
		"stake":
			_stake(ci, it.s)
		"flash":
			_flash(ci, it.it)
		"hit":
			_hit(ci, it.it)
		"fall":
			_fall(ci, it.it)
		"xspk":
			_xspk(ci, it.it)
		"upin":
			_upin(ci, it.it)
		"hit2":
			_hit2(ci, it.it)
		"halo":
			_halo(ci, it.it)
		"ustake":
			_ustake(ci, it.it)
		"rain2":
			_rain2(ci, it.it)
		"icecl":
			var ic: Dictionary = it.it
			_icecl(ci, Pxp._snap(ic.p), _fr(ic), int(ic.get("lvl", 2)), float(ic.sd) * 17.0)


# ================================================================ 画法

var _hfc = null   # 冲击帧剪影色（draw_hf 期间所有像素画成这一色）


func _P(ci, p: Vector2, c: Color) -> void:
	if _hfc != null:   # 冲击帧：world 是 RefCounted，走它的批量四边形
		var q: Vector2 = Pxp._snap(p)
		var e: float = g.PX
		ci.tb_quad(q, q + Vector2(e, 0), q + Vector2(e, e), q + Vector2(0, e), _hfc)
		return
	r._px(ci, p, c)


## 箭：箭头紫白、箭杆暗、箭羽浅，身后一缕紫色细尾（隔格断续 = 原作的细丝尾）；满层（精一）箭身转黑 + 两侧黑影；S2 箭头更白、两侧白色弯须；
## 钉影那一箭（精二）黑箭粗一号；重矢（节点 5A）更长
func _arrow(ci, pos: Vector2, vel: Vector2, st: Dictionary) -> void:
	var px: float = g.PX
	var ai: int = posmod(int(round(vel.angle() / TAU * 32.0)), 32)
	var d: Vector2 = Vector2.from_angle(float(ai) * TAU / 32.0)
	var n := Vector2(-d.y, d.x)
	var head: Vector2 = Pxp._snap(pos)
	var dark: bool = st.get("dark", false) or st.get("pin", false)
	var small: bool = st.get("small", false)
	if small:   # 后期额外弹（散射）：小一号暗箭，箭头紫、不进发光层（不和主箭抢眼）
		for i in 7:
			_P(ci, head - d * float(i) * px, V3 if i == 0 else (V2 if i < 2 else SH))
		return
	var L: int = 8 if small else (15 if st.get("heavy", false) else (12 if st.get("pin", false) else 11))
	var shaft: Color = BK if dark else SH
	for i in L:
		var q: Vector2 = head - d * float(i) * px
		var c: Color = shaft
		if i == 0:
			c = WH if not dark else V4
		elif i <= 2:
			c = V3 if not dark else V2
		elif i >= L - 2:
			c = FL
		_P(ci, q, c)
		if i == 2 and not small:
			_P(ci, q + n * px, V2 if not dark else V1)
			_P(ci, q - n * px, V2 if not dark else V1)
		if i >= L - 2 and not small:
			_P(ci, q + n * px * (1.0 + float(i - (L - 2))), FL)
			_P(ci, q - n * px * (1.0 + float(i - (L - 2))), FL)
		if dark and i > 2 and i < L - 2:
			_P(ci, q + n * px, V2 if st.get("pin", false) else V1)
	r._glow(head, V4 if not dark else V3)
	if small:
		return
	var T: int = 6 + (2 if st.get("s2", false) else 0) + (4 if dark else 0) + (2 if int(st.get("t", 0)) >= 2 else 0)
	var sd: float = float(ai) * 0.37 + floor(g.t * 15.0) * 0.11
	for j in T:
		var u: float = float(j) / float(T)
		if _h(sd + float(j)) < u * 0.55:
			continue
		var q2: Vector2 = head - d * float(L + j) * px
		var c2: Color = V3 if u < 0.3 else (V2 if u < 0.62 else V1)
		_P(ci, q2, c2)
		if dark and u < 0.7:   # 黑影两侧各一格紫边：黑箭在暗地面上也看得出（11-22 自查）
			_P(ci, q2 + n * px, V2 if j % 2 == 0 else V1)
			_P(ci, q2 - n * px, V1 if j % 2 == 0 else V2)
	if st.get("s2", false):   # 两侧各两格浅紫弯须（原作 skill_02_trail 的白色细弧，压暗成浅紫，不成白块）
		_P(ci, head - d * 3.0 * px + n * px * 2.0, V4)
		_P(ci, head - d * 5.0 * px + n * px * 3.0, V3)
		_P(ci, head - d * 4.0 * px - n * px * 2.0, V4)
		_P(ci, head - d * 6.0 * px - n * px * 3.0, V3)


## 弓口一闪：白色四芒星（臂长 4 / 精二重矢与技能起手 6），第二拍收成紫色短臂
func _flash(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 1:
		return
	var p: Vector2 = it.p
	var arm: int = (6 if it.get("big", false) else 4) - f * 2
	_P(ci, p, WH)
	for k in range(1, arm + 1):
		var c: Color = WH if k < arm - 1 and f == 0 else (V4 if f == 0 else V3)
		for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			if (dv.x != 0.0) or k <= arm - 1:
				_P(ci, p + dv * float(k) * g.PX, c)
	if f == 0:
		r._glow(p, V4)


## 命中暗紫爆星：5–6 根长短不一的尖刺（角度、长度按哈希错开，不放射规整）+ 白芯；第 0 拍亮紫，第 1 拍暗紫，第 2 拍只剩短刺；
## 满层 / 精二大号：芯转黑、刺更长、外沿一格紫边；S2 另加两枚紫色叉星
func _hit(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 2:
		return
	var p: Vector2 = it.p
	var dark: bool = it.get("dark", false)
	var sd: float = float(it.sd) * 31.0
	var nsp: int = 5 + (1 if it.get("big", false) else 0)
	var k0: float = 1.3 if it.get("big", false) else 1.0
	for s in nsp:
		var ang: float = TAU * (float(s) + 0.6 * _h(sd + float(s))) / float(nsp)
		var dv := Vector2(cos(ang), sin(ang) * 0.8)
		var nv := Vector2(-dv.y, dv.x)
		var ln: int = int((4.0 + 5.0 * _h(sd + 7.0 + float(s))) * k0)
		if f == 2:
			ln = maxi(2, ln / 2)
		for k in range(1, ln + 1):
			var c: Color
			if dark:
				c = BK if k < ln else V2
			else:
				c = [V1, VD, VD][f] if k < ln else ([V4, V3, V2][f])
			var q: Vector2 = p + dv * float(k) * g.PX
			_P(ci, q, c)
			if k <= ln / 2 and f < 2:   # 刺根两格宽、往外收尖
				_P(ci, q + nv * g.PX, c)
	if f < 2:
		_P(ci, p, WH if (f == 0 and not dark) else (V3 if not dark else V2))
		_P(ci, p + Vector2(g.PX, 0), V4 if f == 0 else V2)
		if f == 0:
			r._glow(p, V4)
	if it.get("s2", false) and f < 2:
		for q in [Vector2(10, -8), Vector2(-9, 6)]:
			_x(ci, p + q, V3 if f == 0 else V2)


func _x(ci, p: Vector2, c: Color) -> void:
	var px: float = g.PX
	for k in [-1, 0, 1]:
		_P(ci, p + Vector2(k, k) * px, c)
		_P(ci, p + Vector2(k, -k) * px, c)


func _xspk(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 3:
		return
	var p: Vector2 = it.p
	var c: Color = [V4, V3, V2, V1][f]
	for q in [Vector2(-14, -6), Vector2(13, -10), Vector2(-6, 10), Vector2(10, 8)]:
		_x(ci, p + q * (1.0 + 0.15 * f), c)


## 天赋「重如沼泥」：敌人脚下一圈泥色下沉纹（不规整的扁圈，逐拍收小下沉、颜色变暗）
func _mire(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 4:
		return
	var e = it.e
	var c: Vector2 = (e.pos if (e != null and not e.dead) else it.p) + Vector2(0, 2.0 + f)
	var rx: float = (float(it.rr) + 8.0) * (1.0 - 0.12 * f)
	var sd: float = float(it.sd) * 17.0
	var n: int = 14
	for k in n:
		if _h(sd + float(k)) < 0.2:
			continue
		var a: float = TAU * float(k) / float(n)
		var rr: float = rx * (0.85 + 0.3 * _h(sd + 3.0 + float(k)))
		var q: Vector2 = c + Vector2(cos(a) * rr, sin(a) * rr * 0.42)
		_P(cv, q, MUD[clampi(2 - f / 2, 0, 2)])
		if f <= 1 and _h(sd + 9.0 + float(k)) < 0.5:
			_P(cv, q + Vector2(0, g.PX), MUD[0])


## 空间涟漪（钉影转发 / 节点 1 / 终结技）：一圈断弧（缺口、半径抖动），第 0 拍白亮 → 紫 → 暗紫冷却；不画规整同心圈
func _rip(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 3:
		return
	var c: Vector2 = it.p
	var R: float = float(it.R) * (0.38 + 0.22 * f)
	var sd: float = float(it.sd) * 23.0
	var n: int = clampi(int(R / 3.0), 10, 36)
	var thin: bool = it.get("thin", false)
	var cols: Array = [WH, V3, V2, V1] if it.get("hot", false) else [V4, V3, V2, V1]
	for k in n:
		var gap: float = _h(sd + float(k) * 1.7)
		if gap < (0.3 if not thin else 0.45) + 0.08 * f:
			continue
		var a: float = TAU * (float(k) + 0.4 * _h(sd + float(k))) / float(n)
		var rr: float = R + (_h(sd + 5.0 + float(k)) - 0.5) * (5.0 + 2.0 * f)
		var q: Vector2 = c + Vector2(cos(a) * rr, sin(a) * rr * 0.5)
		_P(cv, q, cols[f])
		if not thin and f == 0 and _h(sd + 11.0 + float(k)) < 0.4:
			_P(cv, q + Vector2(cos(a), sin(a) * 0.5).normalized() * g.PX, V3)
	if f == 0:
		r._glow(c, V4)


## 插地黑箭的影子与地裂两格
func _stake_shadow(cv, p: Vector2) -> void:
	var px: float = g.PX
	for k in range(-2, 3):
		_P(cv, p + Vector2(float(k) * px, 2.0), VD)
	_P(cv, p + Vector2(-px * 3.0, 4.0), V1)
	_P(cv, p + Vector2(px * 3.0, 2.0), V1)


## 精二「钉影」：影子里插着一支黑箭（略斜），箭羽浅、尾端一格紫光按拍明暗
func _stake(ci, s: Dictionary) -> void:
	if _D() == 1:
		_stakeA(ci, s)
		return
	var px: float = g.PX
	var base: Vector2 = Pxp._snap(s.p)
	var up := Vector2(sin(float(s.ang)), -cos(float(s.ang)))
	for i in 12:
		var q: Vector2 = base + up * float(i) * px
		_P(ci, q, BK if i < 10 else FL)
		if i < 10:   # 紫边（一侧），暗地面上也看得出一支黑箭
			_P(ci, q + Vector2(px, 0), V2 if i % 3 != 2 else V1)
		if i >= 10:
			_P(ci, q + Vector2(px, 0), FL)
			_P(ci, q - Vector2(px, 0), FL)
	var lit: bool = int(floor(g.t * 15.0)) % 4 == 0 or g.t - float(s.get("pulse", -9.0)) < 0.2
	_P(ci, base + up * 9.0 * px, V4 if lit else V3)
	if lit:
		r._glow(base + up * 9.0 * px, V3)


## 影子陷阱（节点 5B）：地上一圈稀疏暗影点 + 中心一支小黑箭
func _trap(cv, tr: Dictionary) -> void:
	var c: Vector2 = tr.p
	var px: float = g.PX
	var rr: float = 56.0
	var n: int = 18
	for k in n:
		if (k + int(floor(g.t * 5.0))) % 3 == 0:
			continue
		var a: float = TAU * float(k) / float(n)
		_P(cv, c + Vector2(cos(a) * rr, sin(a) * rr * 0.45), VD if k % 2 == 0 else V1)
	for i in 6:
		_P(cv, c + Vector2(0, -float(i) * px), BK if i < 5 else FL)


## S3 起手 / 终结技拉弓：身边一圈稀疏暗紫雾点（抖动，不铺半透明盘）
func _fog(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.5))
	if u > 1.0:
		return
	var c: Vector2 = it.p
	var R: float = float(it.R) * (0.7 + 0.5 * u)
	var sd: float = float(it.sd) * 13.0 + floor(g.t * 15.0)
	for k in 26:
		if _h(sd + float(k)) < 0.45 + 0.4 * u:
			continue
		var a: float = TAU * _h(sd + 2.0 + float(k))
		var rr: float = R * sqrt(_h(sd + 4.0 + float(k)))
		_P(cv, c + Vector2(cos(a) * rr, sin(a) * rr * 0.45), VD if k % 3 else V1)


## 终结技涟漪的地裂：中心白热一点 + 5–6 道不规整分叉裂纹（每道两三折、有的分叉），第 0 拍白亮 → 紫 → 暗紫冷却（裂地 v3 手法）
func _crack(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 4:
		return
	var c: Vector2 = it.p
	var sd: float = float(it.sd) * 41.0
	var R: float = float(it.R) * 0.75
	var col: Color = [WH, V4, V3, V2, V1][f]
	var nb: int = 5 + int(_h(sd) * 2.0)
	for b in nb:
		var a: float = TAU * (float(b) + 0.7 * _h(sd + float(b))) / float(nb)
		var q: Vector2 = c
		var seg: int = 3
		for s in seg:
			a += (_h(sd + 10.0 + float(b * 3 + s)) - 0.5) * 0.9
			var ln: float = R / float(seg) * (0.7 + 0.6 * _h(sd + 20.0 + float(b * 3 + s)))
			var q1: Vector2 = q + Vector2(cos(a) * ln, sin(a) * ln * 0.5)
			var m: int = maxi(2, int(ln / g.PX))
			for k in m:
				_P(cv, q.lerp(q1, float(k) / float(m)), col)
			if s == 1 and _h(sd + 30.0 + float(b)) < 0.5:   # 分叉
				var a2: float = a + (0.6 if _h(sd + 31.0 + float(b)) < 0.5 else -0.6)
				var q2: Vector2 = q1 + Vector2(cos(a2), sin(a2) * 0.5) * ln * 0.6
				var m2: int = maxi(2, int(ln * 0.6 / g.PX))
				for k in m2:
					_P(cv, q1.lerp(q2, float(k) / float(m2)), col.darkened(0.25))
			q = q1
	if f <= 1:
		for q3 in [Vector2.ZERO, Vector2(g.PX, 0), Vector2(0, g.PX), Vector2(g.PX, g.PX)]:
			_P(cv, c + q3, WH)
		r._glow(c, WH)


## S1：身边紫色小三角错拍上飘（原作 skill_01_buff），同屏三枚
func _s1_shards(cv, o) -> void:
	var px: float = g.PX
	for k in 3:
		var ph: float = fmod(g.t * 0.7 + float(k) / 3.0, 1.0)
		if ph > 0.85:
			continue
		var side: float = -1.0 if k == 0 else (1.0 if k == 1 else (-1.0 if int(g.t * 0.7) % 2 == 0 else 1.0))
		var x: float = side * (22.0 + 6.0 * sin(float(k) * 2.3 + g.t * 1.3))   # 两侧，不压在她身上（紫发上看不出紫三角）
		var p: Vector2 = Pxp._snap(o.pos + Vector2(x, -8.0 - ph * 46.0))
		var c: Color = V3 if ph < 0.6 else V2
		_P(cv, p, V4)
		for q in [Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)]:
			_P(cv, p + q * px, c)
		for q in [Vector2(-2, 2), Vector2(-1, 2), Vector2(0, 2), Vector2(1, 2), Vector2(2, 2)]:
			_P(cv, p + q * px, V2 if ph < 0.6 else V1)
		if ph < 0.3:
			r._glow(p, V4)


## S3「“永恒狩猎”」期间：全身裹一团紫焰（原作实机：半跪时身上紫色火舌往上窜 + 碎光）；火舌偏两侧，不糊住脸
func _s3_aura(cv, o) -> void:
	var px: float = g.PX
	var base: Vector2 = o.pos + Vector2(0, -2)
	for k in 9:
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var x: float = side * (9.0 + 3.0 * float(k / 2) + 2.0 * sin(g.t * 3.1 + float(k) * 1.7))
		var fl: float = floor(g.t * 15.0)
		var h: int = 6 + int(_h(fl * 0.37 + float(k) * 2.9) * 9.0) + (6 if absf(x) < 14.0 else 0)
		var sway: float = sin(g.t * 5.0 + float(k)) * 1.2
		for i in h:
			var u: float = float(i) / float(h)
			var q: Vector2 = Pxp._snap(base + Vector2(x + sway * u * 2.0, -float(i) * px - 6.0))
			var c: Color = V1 if u < 0.2 else (V2 if u < 0.5 else (V3 if u < 0.8 else V4))
			_P(cv, q, c)
			if u < 0.45:
				_P(cv, q + Vector2(side * px, 0), V2 if u < 0.25 else V1)
	for k in 4:   # 碎光往上飘
		var ph: float = fmod(g.t * 0.9 + float(k) / 4.0, 1.0)
		var q2: Vector2 = Pxp._snap(o.pos + Vector2((float(k) - 1.5) * 12.0 + sin(g.t * 2.3 + float(k)) * 3.0, -14.0 - ph * 60.0))
		_P(cv, q2, WH if ph < 0.4 else V4)
		if ph < 0.5:
			for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				_P(cv, q2 + dv * px, V3)
	r._glow(Pxp._snap(o.pos + Vector2(0, -22)), V3)


## S3 每轮放箭：弓口紫色大十字星（四臂长、斜向四短臂；两拍内收掉）
func _mzs3(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 3:
		return
	var px: float = g.PX
	var c: Vector2 = Pxp._snap(it.p)
	var L: int = [16, 12, 7, 3][f]
	for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for i in L:
			var u: float = float(i) / float(L)
			_P(cv, c + dv * float(i) * px, WH if u < 0.3 else (V4 if u < 0.6 else (V3 if u < 0.85 else V2)))
			if u < 0.25 and f <= 1:
				var nv := Vector2(-dv.y, dv.x)
				_P(cv, c + dv * float(i) * px + nv * px, V4)
				_P(cv, c + dv * float(i) * px - nv * px, V4)
	var Ld: int = maxi(1, L / 3)
	for dv2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		for i in Ld:
			_P(cv, c + dv2 * float(i + 1) * px, V3)
	if f <= 1:
		r._glow(c, WH)
		r._glow(c, V3)


## S3 落点：一道竖直紫光柱（白芯、紫边，上端碎开）+ 目标身上白十字星；收尾重箭更粗更高
func _pcol(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	var big: bool = it.get("big", false)
	if f > (4 if big else 3):
		return
	var px: float = g.PX
	var c: Vector2 = Pxp._snap(it.p)
	var H: int = (44 if big else 32) - f * 6
	var hw: int = (2 if big else 1) - (1 if f >= 2 else 0)
	for i in H:
		var u: float = float(i) / float(H)
		if u > 0.7 and _h(float(i) * 0.7 + float(f) * 3.1 + c.x) < (u - 0.7) * 2.5:
			continue
		var q: Vector2 = c + Vector2(0, -float(i) * px)
		for k in range(-hw - 1, hw + 2):
			var ak: int = absi(k)
			_P(cv, q + Vector2(float(k) * px, 0), (WH if f == 0 else V4) if ak <= hw - 1 or (hw == 0 and ak == 0) else (V3 if ak <= hw else V2))
	var sc: Vector2 = c + Vector2(0, -12)
	var sL: int = ([7, 5, 3, 2, 1] as Array)[f] + (3 if big else 0)
	for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for i in sL:
			_P(cv, sc + dv * float(i) * px, WH if i < sL - 1 else V4)
	if f <= 1:
		r._glow(sc, WH)
		r._glow(c + Vector2(0, -float(H) * 0.4 * px), V3)


## S3 标记：目标身上紫色菱形芯 + 四枚白色透镜准星（上 / 左 / 右 / 下）；刚标上那 4 拍准星从外往里收
func _mark(cv, e, fresh: bool, f := 0) -> void:
	var px: float = g.PX
	var c: Vector2 = Pxp._snap(e.pos + Vector2(0, -float(e.r) * 0.6))
	var rr: float = float(e.r) + 12.0 + (float(3 - mini(f, 3)) * 6.0 if fresh else 0.0)
	for q in [Vector2(0, -2), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-2, 0), Vector2(-1, 0), Vector2(1, 0), Vector2(2, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2(0, 2)]:
		_P(cv, c + q * px, V2)
	_P(cv, c, V4)
	var lens := func(p: Vector2, horiz: bool) -> void:
		for k in range(-2, 3):
			var q2: Vector2 = Vector2(float(k), 0) if horiz else Vector2(0, float(k))
			_P(cv, p + q2 * px, WH if absi(k) < 2 else V4)
	lens.call(c + Vector2(0, -rr * 0.7), true)
	lens.call(c + Vector2(0, rr * 0.7), true)
	lens.call(c + Vector2(-rr, 0), false)
	lens.call(c + Vector2(rr, 0), false)
	if fresh and f == 0:
		r._glow(c, V4)


## 箭雨：白箭从左上方斜落（2 拍）→ 竖插入地、两侧白须（4 拍，白 → 紫冷却）+ 落点暗紫裂星
func _fall(ci, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / 0.14
	var to: Vector2 = Pxp._snap(it.p)
	var px: float = g.PX
	if u < 1.0:
		var from: Vector2 = to + Vector2(-40, -120)
		var head: Vector2 = from.lerp(to, minf(1.0, u + 0.35))
		var d: Vector2 = (to - from).normalized()
		for i in 10:
			_P(ci, Pxp._snap(head - d * float(i) * px), WH if i < 2 else (V4 if i < 6 else V3))
		for j in 6:
			if j % 2 == 0:
				_P(ci, Pxp._snap(head - d * float(10 + j * 2) * px), V2)
		r._glow(head, V4)
		return
	var f: int = int((g.t - float(it.t0) - 0.14) * 15.0)
	if f > 3:
		return
	var col: Color = [WH, V4, V3, V2][f]
	for i in 8:
		_P(ci, to + Vector2(0, -float(i + 1) * px), col if i < 6 else FL)
	for k in range(2, 6):
		var off: float = 1.0 + float(k - 2) * 0.6
		_P(ci, to + Vector2(off * px + px, -float(k + 1) * px), col if k % 2 == 0 else V3)
		_P(ci, to + Vector2(-off * px - px, -float(k + 2) * px), col if k % 2 == 1 else V3)
	if f <= 1:
		var sd: float = float(it.sd) * 29.0
		for s in 4:
			var a: float = TAU * (float(s) + 0.6 * _h(sd + float(s))) / 4.0
			var ln: int = 2 + int(3.0 * _h(sd + 5.0 + float(s)))
			for k in range(1, ln + 1):
				_P(ci, to + Vector2(cos(a), sin(a) * 0.5) * float(k) * px, BK if k < ln else V2)


## 精二全队 / 终结技 / 连携的插地黑箭（只画，不读玩法）：同 _stake，带 life 淡出（最后 4 拍只剩影子）
func _upin(ci, it: Dictionary) -> void:
	var left: float = float(it.get("life", 1.5)) - (g.t - float(it.t0))
	var px: float = g.PX
	var base: Vector2 = Pxp._snap(it.p)
	var ang: float = (float(it.sd) - 0.5) * 0.6
	var up := Vector2(sin(ang), -cos(ang))
	var n: int = 9 if left > 0.27 else 4
	for i in n:
		_P(ci, base + up * float(i) * px, BK if i < 7 else FL)
	for k in range(-2, 3):
		_P(ci, base + Vector2(float(k) * px, 2.0), VD)


## S3 / 终结技蓄力：弓口紫白星芒，臂长随时间长到 5 / 9，芯白、臂紫；最后两拍闪白
func _charge(ci, it: Dictionary) -> void:
	var life: float = float(it.get("life", 0.5))
	var u: float = (g.t - float(it.t0)) / life
	if u > 1.0:
		return
	var p: Vector2 = Pxp._snap(it.p)
	var mx: int = 14 if it.get("big", false) else 7
	var arm: int = 1 + int(float(mx) * minf(1.0, u * 1.3))
	var hot: bool = u > 0.8
	_P(ci, p, WH)
	for k in range(1, arm + 1):
		var c: Color = WH if (k <= 1 or hot) else (V4 if k < arm - 1 else V3)
		for dv in [Vector2.RIGHT, Vector2.LEFT]:
			_P(ci, p + dv * float(k) * g.PX, c)
		if k <= arm * 2 / 3:
			for dv2 in [Vector2.UP, Vector2.DOWN]:
				_P(ci, p + dv2 * float(k) * g.PX, c)
	for q in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_P(ci, p + q * g.PX, V4)
	r._glow(p, WH if hot else V4)


## 终结技拉弓：弓弦两道白色弯弧（原作 skill_03_start_01 的白色弯笔）从弓口往后收
func _swoosh(ci, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.45))
	if u > 1.0:
		return
	var d: Vector2 = it.d
	var n := Vector2(-d.y, d.x)
	var org: Vector2 = it.p
	for s in [-1.0, 1.0]:
		for k in 9:
			var v: float = float(k) / 8.0
			var q: Vector2 = org - d * (4.0 + v * 22.0 * (0.4 + 0.6 * u)) + n * s * (6.0 + sin(v * PI) * 9.0)
			_P(ci, Pxp._snap(q), WH if v < 0.5 else V4)


## 终结技巨箭：黑色箭身（5 格宽、外沿紫）+ 白色箭头（9 格宽三角），0.15 秒贯穿；身后留一道黑 → 紫的箭痕，0.4 秒冷却淡掉
func _ushot(ci, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var a: Vector2 = it.a
	var b: Vector2 = it.b
	var d: Vector2 = it.d
	var n := Vector2(-d.y, d.x)
	var L: float = a.distance_to(b)
	var px: float = g.PX
	var head_u: float = clampf(el / 0.15, 0.0, 1.0)
	var head: Vector2 = a.lerp(b, head_u)
	var fade: float = clampf((el - 0.15) / 0.4, 0.0, 1.0)
	var steps: int = int(head_u * L / px)
	var hot: bool = el < 0.1   # 第一拍：箭芯白热（爆亮），之后冷却成黑 → 紫
	for s in steps:
		if fade > 0.65 and s % 2 == 1:
			continue
		var q: Vector2 = a + d * float(s) * px
		var w: int = 2 if fade < 0.35 else (1 if fade < 0.7 else 0)
		for k in range(-w, w + 1):
			var c: Color = BK
			if hot and k == 0:
				c = WH
			elif fade >= 0.35:
				c = V1 if absi(k) < w or w == 0 else VD
			_P(ci, q + n * float(k) * px, c)
		if fade < 0.5 and (s + int(it.get("sd", 0.0) * 7.0)) % 3 != 0:
			_P(ci, q + n * float(w + 1) * px, V2)
			_P(ci, q - n * float(w + 1) * px, V2)
	if el < 0.3:
		for i in 14:
			var hw: int = maxi(0, 6 - i / 2)
			var q2: Vector2 = head - d * float(i) * px
			for k in range(-hw, hw + 1):
				_P(ci, q2 + n * float(k) * px, WH if (absi(k) < hw - 1 or i < 3) else (V4 if absi(k) < hw else V3))
		r._glow(head, WH)


## 连携：一支加粗重箭 0.1 秒飞到目标（黑身紫边 + 白头），之后箭痕 0.2 秒淡掉
func _lshot(ci, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var a: Vector2 = it.a
	var b: Vector2 = it.b
	var u: float = clampf(el / 0.1, 0.0, 1.0)
	var head: Vector2 = a.lerp(b, u)
	var d: Vector2 = (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var px: float = g.PX
	var fade: bool = el > 0.18
	var m: int = int(a.distance_to(head) / px)
	for s in m:
		if fade and s % 2 == 1:
			continue
		var q: Vector2 = a + d * float(s) * px
		_P(ci, q, V1 if fade else BK)
		if not fade and s % 3 != 0:
			_P(ci, q + n * px, V2)
	if u < 1.0:
		for i in 4:
			_P(ci, head - d * float(i) * px, WH if i < 2 else V4)
			if i == 2:
				_P(ci, head - d * float(i) * px + n * px, V3)
				_P(ci, head - d * float(i) * px - n * px, V3)
		r._glow(head, WH)


## S3 起手：一支白箭从弓口朝天射出（0.2 秒，越飞越淡）
func _upshot(ci, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	if el < 0.0 or el > 0.2:
		return
	var p: Vector2 = Pxp._snap(it.p)
	var px: float = g.PX
	var y0: float = -el * 900.0
	for i in 8:
		_P(ci, p + Vector2(i * 0.25 * px, y0 + float(i) * px), WH if i < 2 else (V4 if i < 5 else V3))
	r._glow(p + Vector2(0, y0), V4)


# ================================================================ 11-23 重做样张：三个方向（fx/ty_dir：1 = A 白羽紫晕 / 2 = B 黑矢影猎 / 3 = C 冰原寒星；0 = 被否的第一版）
# 用户 11-23：各技能之间区别不大；二技能换动作（seg_typhon.ty_anim_state）；三技能射出一阵剑雨。docs/404 §8。
# 每招主形不同：A 普攻白箭白拖尾 / S1 蓝紫火苗 + 冷蓝拖尾 / S2 锯齿头 + 两道白弓弧 / S3 一片白箭斜落、沿途甩黑箭头 / 终结技白色巨箭 + 纤维拖尾 + 黑箭头；
#              B 普攻黑箭 + 紫色残影 / S1 黑羽上飘 + 残影加长 / S2 箭头两侧黑翼 / S3 黑箭垂直落下插成一片箭林 / 终结技黑色巨箭 + 地上长影 + 沿线箭林；
#              C 普攻冰棱箭 + 下坠霜点 / S1 雪点上飘 + 霜尾加长 / S2 三叉冰棱、命中地面冒冰刺 / S3 天上先亮星、星化流矢坠落 + 冰刺 / 终结技冰白巨箭 + 沿线冰刺隆起。

const BL0 := Color("#b9c4ff")
const BL1 := Color("#7f86f5")
const BL2 := Color("#4b3fc4")
const BL3 := Color("#2a1f78")
const IC0 := Color("#f4fbff")
const IC1 := Color("#c4e6ff")
const IC2 := Color("#86b8ee")
const IC3 := Color("#4a74b8")
const IC4 := Color("#22325e")
const SHW := Color("#e4dfee")   # A 白箭杆（略灰，箭头纯白更亮）

var _dfr := -1
var _dv := 0
var _R = null


func _D() -> int:
	var fr: int = Engine.get_process_frames()
	if fr != _dfr:
		_dfr = fr
		_dv = int(Bal.v("fx/ty_dir", 1.0))
	return _dv


func _ev2(o, kind: String, d: Dictionary, t: int, R) -> bool:
	_R = R
	var D: int = _D()
	match kind:
		"ty_fire":
			var mz: Vector2 = d.get("mz", o.pos + Vector2(0, -24))
			var dv0: Vector2 = d.get("d", Vector2.RIGHT)
			if D == 1 and _s2_on(o):   # S2：弓口白色大十字星 + 两缕白羽往后甩
				_add(o, {"k": "mzs2", "p": mz, "d": dv0, "life": 0.24})
				R._light(o, mz, 90.0, 0.35, 0.12, V4)
			elif D == 1 and o.s_t[0] > 0.0:   # S1：弓口喷一团蓝紫火舌
				_add(o, {"k": "mzs1", "p": mz, "d": dv0, "life": 0.26})
				R._light(o, mz, 70.0, 0.3, 0.12, BLUE)
			else:
				_add(o, {"k": "flash", "p": mz, "big": d.get("heavy", false), "dir": dv0})
				R._light(o, mz, 60.0, 0.25, 0.1, IC1 if D == 3 else V3)
		"exu_hit":
			if _beat_n(o, "hit") > HIT_CAP:
				return true
			var e = d.get("e")
			var at: Vector2 = d.get("at", e.pos if e != null else o.pos)
			var gy: float = (e.pos.y if e != null else at.y) + 2.0
			var s: int = 2 if (_s2_on(o) and t >= 1) else (1 if o.s_t[0] > 0.0 else 0)
			_add(o, {"k": "hit2", "p": at, "gy": gy, "s": s, "dark": _fang_full(o) and t >= 1, "life": 0.36})
			var tyd: Dictionary = d.get("tyd", {})
			if D == 1 and tyd.has("p0") and at.distance_to(tyd.p0) < 70.0:   # 贴脸命中：箭出弓当帧就打中、一帧都没画过（11-24 用户「空挥」）→ 在命中点补画两拍箭身
				_add(o, {"k": "garr", "p": at, "v": d.get("v", Vector2.RIGHT), "tyd": tyd, "gy": gy + 22.0, "life": 0.07})
			if D == 1 and s == 2 and _beat_n(o, "halo") <= 2:
				_add(o, {"k": "halo", "p": at, "gy": gy, "life": 0.42})
				R._light(o, at, 75.0, 0.3, 0.3, V3)
			if _beat_n(o, "tw") <= 1:
				match D:
					1: R._grains(o, at, gy, "twinkle", 2, {"c0": WH, "c1": BL0 if s == 1 else V4})
					2: R._grains(o, at, gy, "tri", 1 + (1 if s == 2 else 0), {"c0": BK, "c1": V1, "grain_sz": [4, 4, 6]})
					_: R._grains(o, at, gy, "shard", 2 + (1 if s == 2 else 0), {"c0": IC0, "c1": IC2})
			if _beat_n(o, "hl") <= 1:
				R._light(o, at, 45.0, 0.18, 0.08, IC1 if D == 3 else (BL1 if s == 1 and D == 1 else V3))
		"ty_rain_hit":   # 箭雨每支落地（11-24 用户嫌三技能打击感弱）：地面碎裂 + 冰屑往上崩；每轮最后一支是收尾重箭（大白星 + 大裂 + 轻震）
			if D != 1:
				return false
			var e8 = d.get("e")
			var at8: Vector2 = e8.pos if e8 != null and not e8.dead else d.get("at", o.pos)
			var big: bool = d.get("last", false)
			_add(o, {"k": "pcol", "p": at8, "big": big, "life": 0.3 if big else 0.22})   # 原作：落点一道竖直紫光柱 + 白十字星
			_add(o, {"k": "crack", "p": at8, "R": 84.0 if big else 44.0, "sd": _h(at8.x * 0.29 + at8.y * 0.13 + g.t)})
			R._grains(o, at8 + Vector2(0, -4), at8.y + 2.0, "shard", 9 if big else 3, {"c0": WH, "c1": V4, "grain_sz": [4, 6] if big else [2, 4]})
			if big:
				_add(o, {"k": "hit2", "p": at8 + Vector2(0, -8), "gy": at8.y + 2.0, "s": 2, "life": 0.36})
				R._grains(o, at8 + Vector2(0, -4), at8.y + 2.0, "streak", 4, {"c0": BK, "c1": V3, "grain_sz": [4, 6]})
				R._light(o, at8, 120.0, 0.4, 0.18, V4)
				g.shake = maxf(g.shake, 3.0)   # 轻震（同星熊重斩量级，用户 10-31 同意）
			else:
				R._light(o, at8, 55.0, 0.25, 0.08, V4)
		"ty_rain":
			var pts: Array = d.get("pts", [])
			if pts.is_empty():
				return true
			var cen := Vector2.ZERO
			for q in pts:
				cen += q
			cen /= float(pts.size())
			var pre: float = float(d.get("pre", 0.06))   # 与结算同一套时刻（seg_typhon TY_RAIN_*）：落地那一帧 = 伤害那一帧
			var fall: float = float(d.get("fall", 0.1))
			var gap: float = float(d.get("gap", 0.015))
			var ees: Array = d.get("es", [])
			var stay: float = [0.0, 0.95, 0.95, 0.5][D]   # A：落地后黑箭竖插着留一会儿（原作）
			var bw: Vector2 = o.pos + Vector2(12.0 * float(o.face), -24)
			_add(o, {"k": "upshot2", "p": bw, "f": float(o.face), "life": 0.16})
			if D == 1:   # 原作三技能：每轮放箭弓口爆一个紫色大十字星（11-24 对照实机录像）
				_add(o, {"k": "mzs3", "p": bw + Vector2(0, -6), "life": 0.24})
				R._light(o, bw, 130.0, 0.45, 0.16, V3)
			else:
				_add(o, {"k": "flash", "p": bw, "big": true, "dir": Vector2(o.face, -1)})
			_add(o, {"k": "rring", "life": 0.5, "t0": g.t + pre + fall})
			for i in mini(RAIN_CAP, pts.size()):
				var q2: Vector2 = pts[i]
				_add(o, {"k": "rain2", "p": q2, "e": ees[i] if i < ees.size() else null, "real": true, "t0": g.t + gap * i, "pre": pre, "ft": fall, "life": pre + fall + stay, "sd": _h(q2.x * 0.13 + q2.y * 0.07 + g.t)})
			for j in 9:   # 剑雨：标记周围再落一片（纯画面，真伤害仍是上面 5 支）
				var a: float = TAU * _h(g.t * 3.7 + float(j) * 1.9)
				var rr: float = 26.0 + 92.0 * _h(g.t * 5.1 + float(j) * 2.3)
				var q3: Vector2 = cen + Vector2(cos(a) * rr, sin(a) * rr * 0.55)
				_add(o, {"k": "rain2", "p": q3, "real": false, "t0": g.t + 0.008 + 0.012 * j, "pre": pre, "ft": fall, "life": pre + fall + stay * 0.8, "sd": _h(q3.x * 0.17 + float(j))})
			R._light(o, cen, 90.0, 0.25, 0.25, IC1 if D == 3 else V4)
		"skill":
			var i: int = int(d.get("i", 0))
			var bow: Vector2 = o.pos + Vector2(14.0 * float(o.face), -26)
			match i:
				0:
					if D == 1:
						_add(o, {"k": "s1burst", "p": o.pos, "life": 0.4})
					match D:
						1: R._grains(o, o.pos + Vector2(0, -14), float(o.pos.y) + 2.0, "rise", 14, {"c0": BL0, "c1": BL1})
						2: R._grains(o, o.pos + Vector2(0, -14), float(o.pos.y) + 2.0, "rise", 8, {"c0": BK, "c1": V1, "grain_sz": [2, 4]})
						_: R._grains(o, o.pos + Vector2(0, -14), float(o.pos.y) + 2.0, "rise", 12, {"c0": IC0, "c1": IC1})
					R._light(o, o.pos + Vector2(0, -16), 70.0, 0.3, 0.3, IC1 if D == 3 else BLUE)
					_add(o, {"k": "flash", "p": bow, "big": true, "dir": Vector2(o.face, 0)})
				1:
					_add(o, {"k": "flash", "p": bow, "big": true, "dir": Vector2(o.face, 0)})
					match D:
						1:
							_add(o, {"k": "s2burst", "p": o.pos, "life": 0.45})
							R._grains(o, o.pos + Vector2(0, -20), float(o.pos.y) + 2.0, "twinkle", 6, {"c0": WH, "c1": V4})
						2: R._grains(o, bow, float(o.pos.y) + 2.0, "tri", 4, {"c0": BK, "c1": V1, "grain_sz": [4, 6]})
						_: _add(o, {"k": "icecl", "p": o.pos + Vector2(10.0 * float(o.face), 2), "gy": o.pos.y + 2.0, "lvl": 2, "life": 0.45})
					R._light(o, bow, 70.0, 0.3, 0.2, IC1 if D == 3 else V3)
				2:
					_add(o, {"k": "charge", "p": bow, "life": 0.5})
					if D == 1:
						_add(o, {"k": "fog", "p": o.pos, "R": 34.0, "life": 0.5})
					_add(o, {"k": "upshot", "p": bow, "t0": g.t + 0.3})
					R._light(o, bow, 70.0, 0.3, 0.3, IC1 if D == 3 else V3)
		"ty_ult_draw":
			var org: Vector2 = d.org
			_add(o, {"k": "charge", "p": org + (d.d as Vector2) * 10.0, "life": 0.45, "big": true})
			if D == 1:
				_add(o, {"k": "uwarp", "p": org + (d.d as Vector2) * 6.0, "life": 0.5})
				_add(o, {"k": "ushade", "a": org + Vector2(0, 24), "d": d.d, "L": float(d.get("L", 900.0)), "life": 2.4})
			_add(o, {"k": "swoosh", "p": org, "d": d.d, "life": 0.45})
			R._light(o, org, 90.0, 0.35, 0.4, IC1 if D == 3 else V3)
		"ty_ult_shot":
			var a2: Vector2 = d.a
			var b2: Vector2 = d.b
			var dd: Vector2 = d.d
			_add(o, {"k": "ushot2", "a": a2, "b": b2, "d": dd, "life": 1.5})
			var L: float = a2.distance_to(b2)
			match D:
				1:
					var ang: float = 0.32 * (1.0 if dd.x >= 0.0 else -1.0)   # 黑矢顺着射向斜插
					for e6 in d.get("es", []):
						var al: float = clampf((e6.pos - a2).dot(dd), 0.0, L)
						_add(o, {"k": "ustake", "p": e6.pos, "e": e6, "al": al, "ang": ang, "t0": g.t + 0.15 * al / maxf(1.0, L), "life": 1.75 - 0.15 * al / maxf(1.0, L), "gy": e6.pos.y + 10.0})
				2:
					_add(o, {"k": "shadow", "a": a2 + Vector2(0, 24), "b": b2 + Vector2(0, 24), "life": 1.4})
					var m: int = int(L / 64.0)
					for k in m:
						var q4: Vector2 = a2 + dd * (64.0 * float(k + 1) + 20.0 * (_h(float(k) * 2.7) - 0.5)) + Vector2(0, 22.0 + 10.0 * (_h(float(k) * 1.3) - 0.5))
						_add(o, {"k": "upin", "p": q4, "life": 1.4, "sd": _h(float(k) * 0.71), "t0": g.t + 0.15 * float(k + 1) * 64.0 / L})
					for e5 in d.get("es", []):
						_add(o, {"k": "upin", "p": e5.pos, "life": 1.5, "sd": _h(float(e5.id) * 0.71)})
				3:
					var m2: int = int(L / 42.0)
					for k in m2:
						var q5: Vector2 = a2 + dd * (42.0 * float(k + 1)) + Vector2(0, 22.0 + 14.0 * (_h(float(k) * 1.7) - 0.5))
						_add(o, {"k": "icecl", "p": q5, "gy": q5.y, "lvl": 2 + (1 if k % 3 == 1 else 0), "life": 0.6, "t0": g.t + 0.15 * float(k + 1) * 42.0 / L, "sd": _h(float(k) * 0.93)})
			R._light(o, a2.lerp(b2, 0.3), 120.0, 0.4, 0.2, IC0 if D == 3 else V4)
		"ty_ult_peak":
			if D != 1:
				return true
			var oid2: String = str(o.id)
			var nst := 0
			for st3 in _fx:   # 冲击帧那一刻：每支黑矢矢根一起爆亮（白星 + 一盏小灯），之后冷却
				if str(st3.k) != "ustake" or str(st3.oid) != oid2:
					continue
				st3["pulse"] = g.t
				nst += 1
				if nst <= 10:
					_add(o, {"k": "hit2", "p": (st3.p as Vector2) + Vector2(0, -2), "gy": (st3.p as Vector2).y + 3.0, "s": 2, "dark": true, "life": 0.36})
				if nst <= 6:   # 每支黑矢根往上裂开一片空气
					_add(o, {"k": "acrack", "p": (st3.p as Vector2) + Vector2(0, -4), "life": 0.5, "sd": _h(float(nst) * 3.7 + g.t), "arm": true, "t0": g.t + 99.0, "ct": g.t})
			var cc: Vector2 = d.c + Vector2(0, -20)
			var sdv: float = _h(cc.x * 0.07 + g.t)
			# 冲击点：空气像玻璃一样往四周裂开（11-23 加强：更大更粗、白芯多停一拍）；这几件「上膛」，冲击帧第一拍才起算（draw_hf / _arm）
			_add(o, {"k": "pshock", "p": cc, "R": 820.0, "amp": 0.055, "life": 0.7, "arm": true, "t0": g.t + 99.0, "ct": g.t})
		"ty_ult_crack":
			if D != 1:
				return true
			var ccr: Vector2 = (d.c as Vector2) + Vector2(0, -20)
			# 冲击点一片画面先裂（白缝、碎片不动），冲击帧第一拍才炸开（后期层 shard；_arm 起算）
			var lead: float = float(d.get("lead", 0.17))
			_add(o, {"k": "gshard", "p": ccr, "R": 220.0, "life": 3.0, "sd": _h(ccr.x * 0.07 + g.t), "arm": true, "ct": g.t, "grow": lead})   # 裂纹在 lead 秒内从中心长到边
			_add(o, {"k": "suck", "p": ccr, "R": 700.0, "amp": 0.03, "life": lead + 0.05})   # 预备动作：一圈波从外往冲击点收（空间往里吸）
			R._light(o, ccr, 120.0, 0.35, 0.25, V4)
		"ty_ult_rip":
			var c: Vector2 = d.c
			if D == 1:
				_add(o, {"k": "warc", "p": c, "R": float(d.get("r", 360.0)), "amp": 0.034, "life": 0.4, "sd": _h(c.x * 0.31 + float(d.get("i", 0)) * 1.7)})
				var oid: String = str(o.id)
				for st2 in _fx:   # 涟漪滚到哪支黑矢，那支矢根就荡开一圈（只认这名干员的、还没荡过的）
					if str(st2.k) != "ustake" or str(st2.oid) != oid or st2.get("rp", false) or g.t < float(st2.t0):
						continue
					if (st2.p as Vector2).distance_to(c) <= float(d.get("r", 90.0)):
						st2["rp"] = true
						st2["pulse"] = g.t
						_add(o, {"k": "halo", "p": (st2.p as Vector2) + Vector2(0, -2), "gy": (st2.p as Vector2).y + 3.0, "R": 34.0, "life": 0.42})
				R._grains(o, c + Vector2(0, -10), c.y, "twinkle", 2, {"c0": V4, "c1": V3})
				R._light(o, c, 80.0, 0.35, 0.1, V3)
				return true
			_add(o, {"k": "hit2", "p": c + Vector2(0, -14), "gy": c.y, "s": 3, "life": 0.4, "sd": _h(c.x * 0.31 + float(d.get("i", 0)))})
			match D:
				2: R._grains(o, c + Vector2(0, -10), c.y, "tri", 3, {"c0": BK, "c1": V1, "grain_sz": [4, 6]})
				_: R._grains(o, c + Vector2(0, -10), c.y, "shard", 5, {"c0": IC0, "c1": IC2})
			R._light(o, c, 80.0, 0.35, 0.1, IC1 if D == 3 else V4)
		"ty_pin":
			if D != 1:
				return false
			var e3 = d.get("e")
			if e3 == null:
				return true
			_add(o, {"k": "hit2", "p": e3.pos + Vector2(0, -6), "gy": e3.pos.y + 2.0, "s": 2, "dark": true, "life": 0.36})
			R._grains(o, e3.pos + Vector2(0, -6), float(e3.pos.y) + 2.0, "streak", 2, {"c0": BK, "c1": V1})
			R._light(o, e3.pos, 50.0, 0.25, 0.1, V3)
		"ty_echo", "ty_ripple":
			if D != 1:
				return false
			if _beat_n(o, "echo") > 2:
				return true
			var at2: Vector2 = d.get("at", o.pos)
			_add(o, {"k": "hit2", "p": at2 + Vector2(0, -8), "gy": at2.y, "s": 0, "small": true, "life": 0.3})
		_:
			return false
	return true


# ---------------------------------------------------------------- 箭

func _arrow2(ci, pos: Vector2, vel: Vector2, o, st: Dictionary) -> void:
	var ai: int = posmod(int(round(vel.angle() / TAU * 32.0)), 32)
	var d: Vector2 = Vector2.from_angle(float(ai) * TAU / 32.0)
	var n := Vector2(-d.y, d.x)
	var head: Vector2 = Pxp._snap(pos)
	var s1: bool = o != null and o.s_t[0] > 0.0
	var sd: float = float(ai) * 0.37 + floor(g.t * 15.0) * 0.11
	match _D():
		1: _arrA(ci, head, d, n, s1, st, sd)
		2: _arrB(ci, head, d, n, s1, st, sd)
		_: _arrC(ci, head, d, n, s1, st, sd)


## A：白色长箭（黑羽）+ 前半段一侧紫白光罩 + 白色拖尾带（S1 冷蓝）；S2 锯齿头 + 两道白色弓弧
## 精一「锐如兽牙」1–4 层：箭头后面亮起 1–4 枚紫色倒刺；满层：黑杆白边、拖尾转紫黑、更长；精二钉影那一箭：更粗更长、两侧白边、尾部黑紫双带
func _arrA(ci, head: Vector2, d: Vector2, n: Vector2, s1: bool, st: Dictionary, sd: float) -> void:
	var px: float = g.PX
	var s2: bool = st.get("s2", false)
	var pin: bool = st.get("pin", false)
	var dark: bool = st.get("dark", false) or pin
	var L: int = 23 if st.get("heavy", false) else (24 if pin else (22 if dark else 20))
	var stk: int = int(st.get("fang", 0)) if int(st.get("t", 0)) >= 1 else 0
	if stk > 0 and stk < 5:
		for k in stk:
			_P(ci, head - d * float(7 + 2 * k) * px + n * 2.0 * px, V3 if k < stk - 1 else V4)
			_P(ci, head - d * float(7 + 2 * k) * px - n * 2.0 * px, V3 if k < stk - 1 else V4)
	if pin:
		for i in range(4, L - 2):
			_P(ci, head - d * float(i) * px - n * px, BK)
			if i % 2 == 0:
				_P(ci, head - d * float(i) * px - n * 2.0 * px, WH if i < 12 else V4)
	_P(ci, head + d * px, WH)
	for i in 6:
		var q: Vector2 = head - d * float(i) * px
		var hw: int = [0, 1, 1, 2, 2, 3][i]
		for k in range(-hw, hw + 1):
			var c: Color = WH if (absi(k) < hw or i < 2) else (BL0 if s1 else V4)
			if s2 and absi(k) == hw and i >= 2:
				c = V3
			_P(ci, q + n * float(k) * px, c)
	if s2:
		for zz in [7.0, 9.0]:
			_P(ci, head - d * zz * px + n * 3.0 * px, V4)
			_P(ci, head - d * zz * px - n * 3.0 * px, V4)
	for i in range(6, L):
		var q2: Vector2 = head - d * float(i) * px
		var tail: bool = i >= L - 3
		_P(ci, q2, (BK if not tail else V2) if dark else (SHW if not tail else BK))
		if tail:
			var tw: float = float(i - (L - 4))
			_P(ci, q2 + n * tw * px, BK)
			_P(ci, q2 - n * tw * px, BK)
		elif dark:
			_P(ci, q2 + n * px, V4 if i % 2 == 0 else V3)
		else:
			_P(ci, q2 + n * px, (BL1 if s1 else V3) if i < 12 else SHW.darkened(0.25))
	r._glow(head, WH)
	if s1 and not s2:   # S1：箭头裹一团往后舔的蓝紫火舌（逐拍换形）
		for k in 6:
			var side: float = 1.0 if k % 2 == 0 else -1.0
			var b0: float = 2.0 + float(k) * 1.6
			var fl: int = 2 + int(_h(sd * 3.0 + float(k)) * 3.0)
			for i in fl:
				var w: float = side * (1.0 + float(i) * 0.6 + _h(sd + float(k * 7 + i)) * 1.2)
				_P(ci, Pxp._snap(head - d * (b0 + float(i) * 1.3) * px + n * w * px), [WH, BL0, BL1, BL2, BL3][mini(4, i + int(k / 3))])
		r._glow(head - d * 4.0 * px, BL0)
	var room: int = int((head - (st.get("p0", head) as Vector2)).length() / px) - L   # 拖尾不越过弓口
	var T: int = mini(maxi(0, room), 26 + (8 if s1 else 0) + (18 if s2 else 0) + (8 if dark else 0))
	var cols: Array = [BL0, BL1, BL2, BL3] if s1 else ([V4, V3, V1, BK] if dark else [WH, V4, V3, V2])
	if s2 and not dark:
		cols = [WH, WH, V4, V3]
	for j in T:
		var u: float = float(j) / float(T)
		if j > 3 and _h(sd + float(j)) < u * 0.7:
			continue
		var q3: Vector2 = head - d * float(L + j) * px
		if s2 and u < 0.55:   # S2：更宽更亮的白羽拖尾（两侧各一格，尾段错落）
			_P(ci, q3 + n * 2.0 * px, V4 if u < 0.3 else V3)
			if j % 3 != 1:
				_P(ci, q3 - n * 2.0 * px, V4 if u < 0.3 else V3)
		if s1 and j % 3 == 0 and u > 0.15:   # S1：火星往上飘
			_P(ci, Pxp._snap(q3 + Vector2(0, -float(j) * 0.22 * px) + n * (_h(sd + float(j) * 2.3) - 0.5) * 3.0 * px), BL1 if u < 0.5 else BL2)
		_P(ci, q3, cols[mini(3, int(u * 4.0))])
		if u < 0.6:
			_P(ci, q3 - n * px, cols[mini(3, int(u * 4.0) + 1)])
		if u < 0.3:
			_P(ci, q3 + n * px, cols[mini(3, int(u * 4.0) + 1)])
	if s2:
		for side in [-1.0, 1.0]:
			for k in 15:
				var v: float = float(k) / 14.0
				var q4: Vector2 = head - d * (4.0 + v * 20.0) * px + n * side * (2.0 + sqrt(v) * 6.0) * px   # 往后张开、不闭合（闭合成圈像准星）
				_P(ci, Pxp._snap(q4), WH if v < 0.35 else (V4 if v < 0.7 else V3))


## B：黑箭（白热箭尖、一侧紫边、两格宽）+ 身后几道错位的紫色残影（S1 更多）；S2 箭头两侧一对黑翼
func _arrB(ci, head: Vector2, d: Vector2, n: Vector2, s1: bool, st: Dictionary, sd: float) -> void:
	var px: float = g.PX
	var s2: bool = st.get("s2", false)
	var dark: bool = st.get("dark", false) or st.get("pin", false)
	var L: int = 21 if st.get("heavy", false) else 18
	_P(ci, head + d * px, WH)
	_P(ci, head, WH)
	_P(ci, head - d * px, WH)
	_P(ci, head - d * 2.0 * px, V4)
	for k in [-1.0, 1.0]:
		_P(ci, head - d * px + n * k * px, BK)
		_P(ci, head - d * 2.0 * px + n * k * px, BK)
		_P(ci, head - d * 3.0 * px + n * k * px, BK)
		_P(ci, head - d * 3.0 * px + n * k * 2.0 * px, BK)
		_P(ci, head - d * 4.0 * px + n * k * 3.0 * px, V3 if k > 0.0 else BK)
	for i in range(3, L):
		var q: Vector2 = head - d * float(i) * px
		if i >= L - 3:
			_P(ci, q, V1)
			var w: float = float(i - (L - 4))
			_P(ci, q + n * w * px, V2)
			_P(ci, q - n * w * px, V2)
			continue
		_P(ci, q, BK)
		_P(ci, q + n * px, WH if (dark and i % 2 == 0) else V3)
		_P(ci, q - n * px, BK)
	r._glow(head, WH)
	var na: int = 5 if s1 else 3
	var ac: Array = [V3, V2, V1, VD, VD]
	for k in range(1, na + 1):
		var off: float = float(L + (k - 1) * 7)
		for i in 10:
			if k >= 2 and (i + k) % 2 == 1:
				continue
			_P(ci, head - d * (off + float(i)) * px + n * float(k % 2) * px, ac[k - 1])
	if s2:
		for side in [-1.0, 1.0]:
			for k in 10:
				var q2: Vector2 = Pxp._snap(head - d * float(4 + k) * px + n * side * (3.0 + float(k) * 0.9) * px)
				_P(ci, q2, BK)
				if k % 2 == 0:
					_P(ci, q2 + n * side * px, V3)


## C：冰棱箭（菱形白头、浅冰蓝杆、背光一侧深蓝）+ 下坠的霜点拖尾（S1 更长）；S2 两侧各一枚小冰棱并飞（三叉）
func _arrC(ci, head: Vector2, d: Vector2, n: Vector2, s1: bool, st: Dictionary, sd: float) -> void:
	var px: float = g.PX
	var s2: bool = st.get("s2", false)
	var dark: bool = st.get("dark", false) or st.get("pin", false)
	var L: int = 21 if st.get("heavy", false) else 18
	var hw: Array = [0, 1, 2, 2, 3, 2, 1]
	for i in 7:
		var q: Vector2 = head - d * float(i) * px
		for k in range(-int(hw[i]), int(hw[i]) + 1):
			var c: Color = IC0 if absi(k) == 0 else (IC1 if absi(k) == 1 else IC2)
			if k < 0 and absi(k) == int(hw[i]) and i > 0:
				c = IC3
			_P(ci, q + n * float(k) * px, c)
	for i in range(7, L):
		var q2: Vector2 = head - d * float(i) * px
		if i >= L - 2:
			_P(ci, q2, IC2)
			_P(ci, q2 + n * px, IC2)
			_P(ci, q2 - n * px, IC3)
			continue
		_P(ci, q2, V3 if dark else IC1)
		_P(ci, q2 - n * px, V2 if dark else IC3)
		if i < 12:
			_P(ci, q2 + n * px, IC0)
	r._glow(head, IC0)
	var T: int = 16 + (9 if s1 else 0)
	for j in T:
		var u: float = float(j) / float(T)
		if _h(sd + float(j) * 1.3) < 0.15 + u * 0.4:
			continue
		var q3: Vector2 = head - d * (float(L) + float(j) * 1.6) * px + Vector2(0, float(j * j) * 0.05 * px)
		_P(ci, q3, [IC0, IC1, IC2, IC3][mini(3, int(u * 4.0))])
	if s2:
		for side in [-1.0, 1.0]:
			var p: Vector2 = Pxp._snap(head - d * 4.0 * px + n * side * 5.0 * px)
			_P(ci, p, IC0)
			_P(ci, p - d * px, IC1)
			_P(ci, p - d * px + n * side * px, IC2)
			_P(ci, p - d * 2.0 * px, IC2)
			for j in 4:
				if j % 2 == 0:
					_P(ci, p - d * float(4 + j) * px, IC3)


# ---------------------------------------------------------------- 命中

func _hit2(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	var p: Vector2 = Pxp._snap(it.p)
	var s: int = int(it.get("s", 0))
	var sd: float = float(it.sd) * 31.0
	match _D():
		1:
			if it.get("small", false):
				_hitA(ci, p, f + 1, 0, sd, false)
			else:
				_hitA(ci, p, f, s, sd, it.get("dark", false))
		2: _hitB(ci, p, f, s, sd)
		_:
			_hitC(ci, p, f, s, sd)
			if s >= 2:
				_icecl(ci, Vector2(p.x, float(it.get("gy", p.y + 10.0))), f, s, sd)


## A：白色锐角爆星压在暗紫底刺上（亮的先没、暗的多留一拍）+ 原作 typhon_spike 白紫刺片往外飞；S2 叠一层小星，终结技 / 箭雨更大更多
func _hitA(ci, p: Vector2, f: int, s: int, sd: float, dark: bool) -> void:
	if f > 3:
		return
	var px: float = g.PX
	var k0: float = 1.4 + 0.3 * float(mini(s, 3)) + (0.8 if s >= 4 else 0.0) + (0.5 if s == 2 else 0.0)
	var nsp: int = 4 + mini(s, 2) + (1 if dark else 0) + (2 if s >= 4 else 0)
	var tip: Color = BL0 if s == 1 else V4
	for sp in nsp:
		var ang: float = TAU * (float(sp) + 0.55 * _h(sd + float(sp))) / float(nsp)
		var dv := Vector2(cos(ang), sin(ang) * 0.75)
		var nv := Vector2(-dv.y, dv.x)
		var ln: int = int((4.0 + 5.0 * _h(sd + 7.0 + float(sp))) * k0)
		if f <= 2:
			for k in range(2, ln + 3 - f):
				_P(ci, p + dv * float(k) * px + nv * px, VD)
		if f <= 1:
			var lw: int = ln if f == 0 else maxi(2, ln * 2 / 3)
			for k in range(1, lw + 1):
				var c: Color = (BK if dark and k > 1 and k < lw - 1 else WH) if k < lw - 1 else tip
				if f == 1:
					c = tip if k < lw - 1 else V3
				_P(ci, p + dv * float(k) * px, c)
				if k <= lw / 2 and f == 0:
					_P(ci, p + dv * float(k) * px + nv * px, WH if not dark else V4)
		elif f == 2:
			for k in range(1, maxi(2, ln / 3) + 1):
				_P(ci, p + dv * float(k) * px, V3)
	if f == 0:
		for q in [Vector2.ZERO, Vector2(px, 0), Vector2(0, px), Vector2(px, px)]:
			_P(ci, p + q, BK if dark else WH)
		if dark:
			for q in [Vector2(-px, 0), Vector2(2.0 * px, 0), Vector2(0, -px), Vector2(px, 2.0 * px)]:
				_P(ci, p + q, WH)
		r._glow(p, WH)
	elif f == 1:
		_P(ci, p, BK if dark else V4)
	var ns: int = 3 + (1 if s >= 2 else 0) + (3 if s >= 3 else 0) + (3 if s >= 4 else 0)
	for j in ns:
		var a2: float = TAU * _h(sd + 40.0 + float(j) * 1.7)
		var dv2 := Vector2(cos(a2), sin(a2) * 0.75)
		var c0: Vector2 = p + dv2 * (4.0 + float(f) * 4.5) * k0 * px
		_P(ci, c0, WH if f < 2 else V3)
		_P(ci, c0 - dv2 * px, tip if f < 2 else V2)
		if f < 2:
			_P(ci, c0 - dv2 * 2.0 * px, V3)
	if s >= 2 and f <= 1:
		for q2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			for k in range(2, 4 + s):
				_P(ci, p + q2 * float(k) * px * 0.75, V4 if f == 0 else V3)


## B：墨刺爆裂——黑色尖刺（刺根两格宽、刺尖紫），第 0 拍白芯十字一闪；S2 / 箭雨 / 终结技刺更多更长
func _hitB(ci, p: Vector2, f: int, s: int, sd: float) -> void:
	if f > 3:
		return
	var px: float = g.PX
	var k0: float = 1.4 + 0.3 * float(mini(s, 3))
	var nsp: int = 5 + mini(s, 3)
	for sp in nsp:
		var ang: float = TAU * (float(sp) + 0.6 * _h(sd + float(sp))) / float(nsp)
		var dv := Vector2(cos(ang), sin(ang) * 0.78)
		var nv := Vector2(-dv.y, dv.x)
		var ln: int = int((4.0 + 6.0 * _h(sd + 7.0 + float(sp))) * k0)
		if f == 2:
			ln = maxi(2, ln / 2)
		elif f == 3:
			ln = maxi(1, ln / 3)
		for k in range(1, ln + 1):
			var c: Color = BK if k < ln else (V4 if f == 0 else V3)
			if f == 3:
				c = VD
			_P(ci, p + dv * float(k) * px, c)
			if k <= ln / 2 and f < 2:
				_P(ci, p + dv * float(k) * px + nv * px, BK)
	if f == 0:
		for q in [Vector2.ZERO, Vector2(px, 0), Vector2(0, px), Vector2(px, px), Vector2(-px, 0), Vector2(2.0 * px, 0), Vector2(0, -px), Vector2(px, 2.0 * px)]:
			_P(ci, p + q, WH)
		r._glow(p, WH)
	elif f == 1:
		_P(ci, p, V3)
		_P(ci, p + Vector2(px, px), V3)
	if s >= 2 and f >= 1 and f <= 2:
		for sp2 in nsp:
			var a2: float = TAU * (float(sp2) + 0.5 + 0.3 * _h(sd + 50.0 + float(sp2))) / float(nsp)
			var dv2 := Vector2(cos(a2), sin(a2) * 0.78)
			for k in range(2, 4 + s):
				_P(ci, p + dv2 * float(k) * px, V1)


## C：冰晶碎裂——白芯十字 + 几片菱形冰片往外飞，逐拍冷却（白 → 冰蓝 → 深蓝）
func _hitC(ci, p: Vector2, f: int, s: int, sd: float) -> void:
	if f > 4:
		return
	var px: float = g.PX
	var nf: int = 4 + mini(s, 3)
	var k0: float = 1.4 + 0.25 * float(mini(s, 3))
	for j in nf:
		var a: float = TAU * (float(j) + 0.6 * _h(sd + float(j))) / float(nf)
		var dv := Vector2(cos(a), sin(a) * 0.75)
		var nv := Vector2(-dv.y, dv.x)
		var c: Vector2 = Pxp._snap(p + dv * (2.0 + float(f) * 3.0) * k0 * px + Vector2(0, float(f * f) * 0.5 * px))
		var col: Color = [IC0, IC1, IC2, IC3, IC3][f]
		_P(ci, c, col)
		_P(ci, c - dv * px, IC2 if f < 3 else IC4)
		if f <= 1:
			_P(ci, c + dv * px, IC1)
			_P(ci, c + nv * px, IC2)
	if f == 0:
		for q in [Vector2.ZERO, Vector2(px, 0), Vector2(-px, 0), Vector2(0, px), Vector2(0, -px), Vector2(2.0 * px, 0), Vector2(-2.0 * px, 0)]:
			_P(ci, p + q, IC0)
		r._glow(p, IC0)
	elif f == 1:
		_P(ci, p, IC1)


## C 的地面冰刺簇：几根不规整的冰刺从地里顶出（第 0 拍长到 2/3），亮 → 冷却 → 缩短碎掉
func _icecl(ci, base: Vector2, f: int, lvl: int, sd: float) -> void:
	if f > 5:
		return
	var px: float = g.PX
	var ns: int = 2 + lvl
	for i in ns:
		var x: float = (_h(sd + float(i) * 1.7) - 0.5) * (10.0 + 7.0 * float(lvl))
		var hc: int = int((3.0 + 5.0 * _h(sd + float(i) * 2.9)) * (0.8 + 0.25 * float(lvl)))
		if f == 0:
			hc = maxi(2, hc * 2 / 3)
		elif f >= 4:
			hc = maxi(1, hc / 2)
		var tilt: float = (_h(sd + float(i) * 4.1) - 0.5) * 0.6
		for k in hc:
			var u: float = float(k) / float(maxi(1, hc))
			var q: Vector2 = Pxp._snap(base + Vector2(x + tilt * float(k) * px, -float(k) * px))
			var c: Color
			if f <= 1:
				c = IC0 if u > 0.65 else IC1
			elif f <= 3:
				c = IC1 if u > 0.65 else IC2
			else:
				c = IC3
			_P(ci, q, c)
			if u < 0.45:
				_P(ci, q + Vector2(px, 0), IC3 if f < 4 else IC4)
		if f <= 1 and i == 0:
			r._glow(base + Vector2(x, -float(hc) * px), IC0)


# ---------------------------------------------------------------- S1 常驻

func _s1_aura(cv, o) -> void:
	var px: float = g.PX
	var b: int = int(floor(g.t * 15.0))
	match _D():
		1:   # 蓝紫火苗（_s1A）
			_s1A(cv, o)
		2:   # 黑羽：身体两侧三片黑色羽毛错拍上飘、左右摆
			for k in 3:
				var ph: float = fmod(g.t * 0.6 + float(k) / 3.0, 1.0)
				if ph > 0.88:
					continue
				var side: float = -1.0 if k != 1 else 1.0
				if k == 2:
					side = 1.0 if int(g.t * 0.6) % 2 == 0 else -1.0
				var tl: float = sin(g.t * 3.0 + float(k) * 2.0) * 0.5
				var v := Vector2(sin(tl), -cos(tl))
				var pn := Vector2(-v.y, v.x)
				var p: Vector2 = o.pos + Vector2(side * (20.0 + 5.0 * sin(float(k) + g.t)), -6.0 - ph * 46.0)
				for i in 6:
					var q: Vector2 = Pxp._snap(p + v * float(i) * px)
					_P(cv, q, BK if i < 5 else V3)
					if i >= 1 and i <= 4:
						_P(cv, Pxp._snap(q + pn * px - v * px * 0.5), V3 if (i + k) % 2 == 0 else V1)
						_P(cv, Pxp._snap(q - pn * px - v * px * 0.5), BK)
		_:   # 雪点：身边一圈白色 / 冰蓝雪点慢慢上飘，偶尔闪一下
			for k in 9:
				var ph2: float = fmod(g.t * 0.55 + float(k) / 9.0, 1.0)
				if ph2 > 0.9:
					continue
				var x: float = (_h(float(k) * 3.3) - 0.5) * 44.0 + sin(g.t * 2.0 + float(k)) * 3.0
				var q2: Vector2 = Pxp._snap(o.pos + Vector2(x, -4.0 - ph2 * 58.0))
				_P(cv, q2, IC0 if k % 3 == 0 else IC1)
				if (b + k) % 6 == 0:
					for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
						_P(cv, q2 + dv * px, IC1)
					r._glow(q2, IC0)


# ---------------------------------------------------------------- S3 剑雨

func _rain2(ci, it: Dictionary) -> void:
	var D: int = _D()
	var el: float = g.t - float(it.t0) - float(it.get("pre", 0.0))
	var ee = it.get("e")
	if ee != null and not ee.dead and el < float(it.get("ft", 0.16)):   # 真箭落向它挑中的敌人（落地前跟着走；落地后钉在原地）
		it.p = ee.pos
	var to: Vector2 = Pxp._snap(it.p)
	var real: bool = it.get("real", false)
	var px: float = g.PX
	var sd: float = float(it.sd) * 29.0
	var FT: float = float(it.get("ft", 0.16))
	var from: Vector2 = to + ([Vector2.ZERO, Vector2(0, -250), Vector2(0, -260), Vector2(-50, -230)][D] as Vector2)   # A：原作是正上方笔直落下
	if el < 0.0:   # C：天上先亮一颗星
		var lit: bool = int(floor(g.t * 15.0 + sd)) % 3 != 0
		_P(ci, from, IC0)
		if lit:
			for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				_P(ci, from + dv * px, IC1)
			r._glow(from, IC1)
		return
	if D == 1 and real and el < FT:   # 落点预兆：脚下一小撮白点，箭越近越亮越开（落下 → 砸中有个拍子）
		var w0: int = 1 + int(maxf(0.0, el) / FT * 3.0)
		var cg: Color = V3 if el < FT * 0.5 else WH
		for k in range(-w0, w0 + 1):
			if k != 0 and absi(k) % 2 == 0:
				continue
			_P(ci, to + Vector2(float(k) * px, 0.0), cg)
	if el < 0.0:
		return
	var d: Vector2 = (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	if el < FT:
		var u: float = el / FT
		var hp: Vector2 = Pxp._snap(from.lerp(to, u))
		match D:
			1:
				_rarrow(ci, hp, d, n, 0, 0.0, 0, sd)
				for j in 8:   # 短拖尾：只交代下落方向
					if j % 2 == 1 and j > 3:
						continue
					_P(ci, hp - d * float(30 + j) * px, V4 if j < 3 else (V3 if j < 6 else V2))
				r._glow(hp, WH)
			2:
				for i in 16:
					var q2: Vector2 = hp - d * float(i) * px
					_P(ci, q2, WH if i < 2 else BK)
					if i >= 2:
						_P(ci, q2 + n * px, V3)
						_P(ci, q2 - n * px, BK)
				for j in 18:
					if j % 2 == 1:
						continue
					_P(ci, hp - d * float(18 + j) * px, V2 if j < 8 else V1)
				r._glow(hp, WH)
			_:
				for j in 20:
					var v2: float = float(j) / 20.0
					if j > 3 and _h(sd + float(j)) < v2 * 0.5:
						continue
					var q3: Vector2 = hp - d * float(j) * px
					_P(ci, q3, [IC0, IC1, IC2, IC3][mini(3, int(v2 * 4.0))])
					if v2 < 0.35:
						_P(ci, q3 + n * px, IC1 if j > 0 else IC0)
				_P(ci, hp + Vector2(px, 0), IC0)
				_P(ci, hp + Vector2(0, px), IC0)
				r._glow(hp, IC0)
		return
	var f: int = int((el - FT) * 15.0)
	if not it.has("gr") and _R != null and real:
		it["gr"] = 1
		var o = _owner(it)
		if o != null:
			match D:
				1:
					_R._grains(o, to + Vector2(0, -6), to.y + 2.0, "streak", 2, {"c0": BK, "c1": VD})
					_R._grains(o, to + Vector2(0, -6), to.y + 2.0, "twinkle", 1, {"c0": V4, "c1": V3})
				2: _R._grains(o, to + Vector2(0, -6), to.y + 2.0, "tri", 1, {"c0": BK, "c1": V1, "grain_sz": [4, 6]})
				_: _R._grains(o, to + Vector2(0, -6), to.y + 2.0, "shard", 2, {"c0": IC0, "c1": IC2})
	match D:
		1:
			if f <= 1:   # 插地那两拍：白热箭头埋进地里 3 格
				_rarrow(ci, to + d * 3.0 * px, d, n, 3, 0.0, f, sd)
			elif f <= 13:   # 之后变成竖插在地上的黑箭（原作：落下的箭黑杆竖插在目标周围），最后三拍逐格散掉
				var fade: float = 0.0 if f < 11 else 0.34 * float(f - 10)
				for i in 15:
					if fade > 0.0 and _h(sd + float(i) * 0.83) < fade:
						continue
					var q5: Vector2 = to + Vector2(0, -float(i) * px)
					if i < 12:
						_P(ci, q5, BK)
						_P(ci, q5 + Vector2(px, 0), V2 if i % 3 != 1 else V1)
					else:
						for k in range(-1, 2):
							_P(ci, q5 + Vector2(float(k) * px, 0), V3 if k == 0 else V2)
				for k in range(-2, 3):
					_P(ci, to + Vector2(float(k) * px, px), VD)
			if real:
				_hitA(ci, to + Vector2(0, -4), f, 2, sd, false)
			elif f <= 1:
				_hitA(ci, to + Vector2(0, -2), f + 1, 0, sd, false)
		2:
			var life: float = float(it.get("life", 1.0)) - float(it.get("pre", 0.0)) - FT
			var left: float = life - (el - FT)
			var drop: float = clampf(1.0 - left / 0.3, 0.0, 1.0)
			var tl: float = (_h(sd + 3.0) - 0.5) * 0.3
			var up := Vector2(sin(tl), -cos(tl))
			for i in 14:
				if drop > 0.0 and _h(sd + float(i) * 1.9) < drop:
					continue
				var q4: Vector2 = Pxp._snap(to + up * float(i) * px)
				_P(ci, q4, (BK if i < 12 else V2) if drop < 0.5 else V2)
				if i < 12 and drop < 0.5:
					_P(ci, q4 + Vector2(px, 0), V3 if i % 3 != 2 else V1)
			for k in range(-1, 2):
				_P(ci, to + Vector2(float(k) * px, px), VD)
			if real:
				_hitB(ci, to + Vector2(0, -4), f, 2, sd)
			elif f == 0:
				_P(ci, to + Vector2(0, -2), WH)
		_:
			_icecl(ci, to, f, 2 if real else 1, sd)
			if real:
				_hitC(ci, to + Vector2(0, -6), f, 1, sd)


func _owner(it: Dictionary):
	if g.squad == null:
		return null
	for o in g.squad.ops:
		if str(o.id) == str(it.oid):
			return o
	return null


# ---------------------------------------------------------------- 终结技

func _ushot2(ci, it: Dictionary) -> void:
	var D: int = _D()
	var el: float = g.t - float(it.t0)
	var a: Vector2 = it.a
	var b: Vector2 = it.b
	var d: Vector2 = it.d
	var n := Vector2(-d.y, d.x)
	var L: float = a.distance_to(b)
	var px: float = g.PX
	var hu: float = clampf(el / 0.15, 0.0, 1.0)
	var head: Vector2 = a.lerp(b, hu)
	var fade: float = clampf((el - 0.15) / 0.45, 0.0, 1.0)
	var steps: int = int(hu * L / px)
	var sd: float = float(it.sd) * 13.0
	var hot: bool = el < 0.12
	match D:
		1:
			# 箭道：不再铺整条白带（11-23 协调人：像进度条）——只留一根断续细芯 + 沿途碎羽，巨箭本体单独画
			var nf: int = int(L * hu / 14.0)
			for k in range(1, nf + 1):   # 碎羽：巨箭飞过时从羽尾掉下的白紫羽片，斜着往两侧飘、慢慢变暗
				var age: float = el - 0.15 * float(k) * 14.0 / L
				if age < 0.0 or age > 0.75:
					continue
				var side: float = 1.0 if _h(sd + float(k) * 3.1) < 0.5 else -1.0
				var c0: Vector2 = Pxp._snap(a + d * (14.0 * float(k) - age * 26.0) + n * side * (6.0 + 46.0 * age + 10.0 * _h(sd + float(k))) + Vector2(0, age * 14.0))
				var fd: Vector2 = (-d + n * side * 0.8).normalized()
				var col: Color = WH if age < 0.15 else (V4 if age < 0.35 else (V3 if age < 0.55 else V2))
				for i in 3:
					_P(ci, Pxp._snap(c0 + fd * float(i) * px), col if i < 2 else V3)
				if age < 0.3:
					_P(ci, Pxp._snap(c0 + fd * px + n * side * px), V3)
			var mm: int = int(L * hu / 22.0)
			for k in range(1, mm + 1):   # 沿途甩出的黑色小箭头：留 0.7 秒、往两侧飞散
				var age2: float = el - 0.15 * float(k) * 22.0 / L
				if age2 < 0.0 or age2 > 0.7:
					continue
				var side2: float = 1.0 if k % 2 == 0 else -1.0
				var c1: Vector2 = Pxp._snap(a + d * (22.0 * float(k) - age2 * 30.0) + n * side2 * (12.0 + 60.0 * age2 + 14.0 * _h(sd + float(k))))
				_P(ci, c1, BK)
				if age2 < 0.4:
					_P(ci, c1 - d * px + n * px, BK)
					_P(ci, c1 - d * px - n * px, BK)
					_P(ci, c1 - d * 2.0 * px + n * 2.0 * px, BK)
					_P(ci, c1 - d * 2.0 * px - n * 2.0 * px, BK)
					_P(ci, c1 + d * px, V2)
			if el < 0.42:
				_bigarrow(ci, head, d, n, int(hu * L / px), clampf((el - 0.28) / 0.14, 0.0, 1.0), sd)
		2:
			for s in steps:
				if fade > 0.6 and s % 2 == 1:
					continue
				var q3: Vector2 = a + d * float(s) * px
				var w2: int = 3 if fade < 0.35 else (1 if fade < 0.7 else 0)
				for k in range(-w2, w2 + 1):
					var c: Color = BK
					if hot and absi(k) <= 1:
						c = WH
					elif fade >= 0.35:
						c = V1
					_P(ci, q3 + n * float(k) * px, c)
				if fade < 0.5 and (s + int(sd)) % 3 != 0:
					_P(ci, q3 + n * float(w2 + 1) * px, V3)
					_P(ci, q3 - n * float(w2 + 1) * px, V2)
			if el < 0.35:
				for i in 16:
					var hw2: int = maxi(0, 7 - i / 2)
					var q4: Vector2 = head - d * float(i) * px
					for k in range(-hw2, hw2 + 1):
						_P(ci, q4 + n * float(k) * px, WH if i < 2 else (V4 if absi(k) == hw2 else BK))
				r._glow(head, WH)
		_:
			for s in steps:
				if fade > 0.0 and _h(sd + float(s) * 0.41) < fade * 0.8:
					continue
				var q5: Vector2 = a + d * float(s) * px
				var w3: int = 1 if fade < 0.4 else 0
				for k in range(-w3, w3 + 1):
					_P(ci, q5 + n * float(k) * px, (IC0 if k == 0 else IC1) if fade < 0.3 else (IC2 if k == 0 else IC3))
				if fade < 0.6 and s % 5 == 0:
					_P(ci, q5 + Vector2(0, (2.0 + 6.0 * fade) * px), IC1)
			if el < 0.35:
				for i in 16:
					var hw3: int = i if i < 5 else maxi(0, 9 - (i - 5) / 2)
					var q6: Vector2 = head - d * float(i) * px
					for k in range(-hw3, hw3 + 1):
						_P(ci, q6 + n * float(k) * px, IC0 if absi(k) < hw3 - 1 else (IC1 if absi(k) < hw3 else IC2))
				r._glow(head, IC0)


## B：巨箭在地上留下的一道长影（按段淡掉，不铺实心带）
func _shadow(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 1.4))
	if u > 1.0:
		return
	var a: Vector2 = it.a
	var b: Vector2 = it.b
	var px: float = g.PX
	var m: int = int(a.distance_to(b) / px)
	var d: Vector2 = (b - a).normalized()
	var sd: float = float(it.sd) * 7.0
	for s in mini(m, int(m * minf(1.0, (g.t - float(it.t0)) / 0.15))):
		if _h(sd + float(s) * 0.23) < u * 1.1:
			continue
		var q: Vector2 = a + d * float(s) * px
		_P(cv, q, BK if u < 0.4 else VD)
		if (s % 3) != 0 and u < 0.6:
			_P(cv, q + Vector2(0, px), VD)


# ---------------------------------------------------------------- 11-23 用户定 A 后的补强（S1 / S2 看得见、S3 放箭对上动作 + 范围圈、终结技力量感）

## A 的 S1：身体两侧六簇蓝紫火苗（原作 skill_01_buff 的 fire_01），两格宽火根、逐拍跳动，火尖偶尔白；肩上几点蓝火星上飘
func _s1A(cv, o) -> void:
	var px: float = g.PX
	var b: int = int(floor(g.t * 15.0))
	var spots: Array = [Vector2(-30, 3), Vector2(-23, 5), Vector2(-17, 6), Vector2(17, 6), Vector2(23, 5), Vector2(30, 3)]   # 脚边两侧从地上窜起（贴身画会和衣服混在一起）
	for k in spots.size():
		var tall: float = 1.0 if (k == 1 or k == 4) else 0.7
		var hh: int = int((9.0 + _h(float(b) * 0.7 + float(k) * 3.1) * 12.0) * tall)
		var p0: Vector2 = Pxp._snap(o.pos + spots[k])
		for i in hh:
			var u: float = float(i) / float(hh)
			var sw: float = round(sin(g.t * 9.0 + float(k) * 1.7 + float(i) * 0.8) * 0.7)
			var c: Color = BL3 if u < 0.2 else (BL2 if u < 0.45 else (BL1 if u < 0.75 else BL0))
			_P(cv, p0 + Vector2(sw * px, -float(i) * px), c)
			if u < 0.5:
				_P(cv, p0 + Vector2((sw + 1.0) * px, -float(i) * px), BL2 if u < 0.25 else BL1)
		if hh >= 12:
			_P(cv, p0 + Vector2(0, -float(hh) * px), WH)
			r._glow(p0 + Vector2(0, -float(hh) * px), BL0)
	for k in 4:
		var ph: float = fmod(g.t * 1.3 + float(k) * 0.25, 1.0)
		var x: float = (-1.0 if k % 2 == 0 else 1.0) * (6.0 + 8.0 * _h(float(k) * 2.1))
		var q: Vector2 = Pxp._snap(o.pos + Vector2(x + sin(g.t * 4.0 + float(k)) * 2.0, -44.0 - ph * 26.0))
		_P(cv, q, BL0 if ph < 0.5 else BL1)


## A 的 S2 常驻（原作 skill_02_buff：罩在身上的流光 + 白星上飘）：身前身后两道白色弓弧（不闭合、慢慢呼吸）+ 三颗白色小星错拍上飘
func _s2_aura(cv, o) -> void:
	var px: float = g.PX
	var c: Vector2 = o.pos + Vector2(0, -26)
	var br: float = 1.0 + 0.08 * sin(g.t * 3.0)
	for side in [-1.0, 1.0]:
		var a0: float = (PI if side < 0.0 else 0.0) + 0.25 * sin(g.t * 1.3) * side
		var n: int = 15
		for k in n:
			var v: float = float(k) / float(n - 1) - 0.5
			var a: float = a0 + v * 1.2
			var rr: float = 30.0 * br + 4.0 * cos(v * PI)
			var q: Vector2 = Pxp._snap(c + Vector2(cos(a) * rr, sin(a) * rr * 1.15))
			var col: Color = WH if absf(v) < 0.18 else (V4 if absf(v) < 0.34 else V3)
			if absf(v) > 0.42 and k % 2 == 1:
				continue
			_P(cv, q, col)
			if absf(v) < 0.3:
				_P(cv, q + Vector2(cos(a), sin(a)).normalized() * px, V4 if absf(v) < 0.15 else V3)
		r._glow(Pxp._snap(c + Vector2(cos(a0) * 30.0 * br, sin(a0) * 34.0 * br)), V4)
	for k in 3:
		var ph: float = fmod(g.t * 0.8 + float(k) / 3.0, 1.0)
		if ph > 0.85:
			continue
		var x: float = (float(k) - 1.0) * 14.0 + sin(g.t * 2.0 + float(k)) * 3.0
		var q2: Vector2 = Pxp._snap(o.pos + Vector2(x, -10.0 - ph * 56.0))
		var cc: Color = WH if ph < 0.5 else V4
		_P(cv, q2, cc)
		if ph < 0.6:
			for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				_P(cv, q2 + dv * px, V4 if ph < 0.3 else V3)


## S1 起手：脚下一圈蓝紫火苗猛地窜高再落（0.4 秒）
func _s1burst(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.4))
	if u > 1.0:
		return
	var px: float = g.PX
	var p: Vector2 = it.p
	for k in 9:
		var x: float = (float(k) - 4.0) * 5.0 + (_h(float(it.sd) * 9.0 + float(k)) - 0.5) * 4.0
		var hh: int = int((6.0 + 10.0 * _h(float(it.sd) * 5.0 + float(k))) * sin(minf(1.0, u * 1.6) * PI * 0.5 + u * 1.2) * (1.0 - u * 0.6))
		var p0: Vector2 = Pxp._snap(p + Vector2(x, 2.0))
		for i in maxi(0, hh):
			var v: float = float(i) / float(maxi(1, hh))
			_P(cv, p0 + Vector2(0, -float(i) * px), BL3 if v < 0.2 else (BL2 if v < 0.5 else (BL1 if v < 0.8 else BL0)))
		if hh > 8 and u < 0.5:
			_P(cv, p0 + Vector2(0, -float(hh) * px), WH)
			r._glow(p0 + Vector2(0, -float(hh) * px), BL0)


## S2 起手：两道白色弓弧从身上往外张开、变淡（0.45 秒）
func _s2burst(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.45))
	if u > 1.0:
		return
	var c: Vector2 = (it.p as Vector2) + Vector2(0, -26)
	var rr: float = 14.0 + 46.0 * sqrt(u)
	for side in [-1.0, 1.0]:
		var a0: float = PI if side < 0.0 else 0.0
		for k in 21:
			var v: float = float(k) / 20.0 - 0.5
			if u > 0.5 and k % 2 == 1:
				continue
			var a: float = a0 + v * 2.0
			var q: Vector2 = Pxp._snap(c + Vector2(cos(a) * rr, sin(a) * rr * 1.1))
			_P(cv, q, (WH if absf(v) < 0.25 else V4) if u < 0.4 else (V3 if u < 0.7 else V2))
	if u < 0.3:
		r._glow(c, WH)


## S3 每轮：一支白箭从弓口斜上射出（对上 s3loop 的放箭帧），身后白色纤维拖尾
func _upshot2(cv, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var life: float = float(it.get("life", 0.24))
	if el > life:
		return
	var px: float = g.PX
	var d: Vector2 = Vector2(0.45 * float(it.get("f", 1.0)), -1.0).normalized()
	var n := Vector2(-d.y, d.x)
	var head: Vector2 = Pxp._snap((it.p as Vector2) + d * (el / life) * 300.0)
	for i in 16:
		var q: Vector2 = head - d * float(i) * px
		_P(cv, q, WH if i < 13 else BK)
		if i >= 1 and i <= 3:
			_P(cv, q + n * px, WH)
			_P(cv, q - n * px, V4)
	for fb in [-1.0, 1.0]:
		for j in 14:
			if (j + int(fb)) % 2 == 1:
				continue
			var v: float = float(j) / 14.0
			_P(cv, head - d * float(16 + j) * px + n * fb * px, V4 if v < 0.4 else (V3 if v < 0.75 else V2))
	r._glow(head, WH)


## 终结技拉弓：四周的白点往弓口吸（短径向笔触，不是同心圈）
func _gather(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.45))
	if u > 1.0:
		return
	var px: float = g.PX
	var c: Vector2 = it.p
	var sd: float = float(it.sd) * 23.0
	for k in 16:
		var a: float = TAU * _h(sd + float(k) * 1.37)
		var ph: float = fmod(u * 1.6 + _h(sd + 3.0 + float(k)), 1.0)
		var rr: float = (90.0 + 40.0 * _h(sd + 7.0 + float(k))) * (1.0 - ph) + 6.0
		var dv := Vector2(cos(a), sin(a) * 0.7)
		var q: Vector2 = Pxp._snap(c + dv * rr)
		_P(cv, q, WH if ph > 0.6 else V4)
		_P(cv, Pxp._snap(q + dv * px), V3)
		if ph < 0.5:
			_P(cv, Pxp._snap(q + dv * 2.0 * px), V2)


## 终结技：沿箭道的地裂（一条不规整的主裂 + 隔段分叉），0.15 秒沿线裂开，白热 → 紫 → 暗紫冷却（裂地 v3 手法）
func _lcrack(cv, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var life: float = float(it.get("life", 1.1))
	if el > life:
		return
	var px: float = g.PX
	var a: Vector2 = it.a
	var b: Vector2 = it.b
	var d: Vector2 = (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var L: float = a.distance_to(b)
	var sd: float = float(it.sd) * 19.0
	var reach: float = L * clampf(el / 0.15, 0.0, 1.0)
	var u: float = el / life
	var col: Color = WH if u < 0.12 else (V4 if u < 0.3 else (V3 if u < 0.55 else (V2 if u < 0.8 else V1)))
	var seg: float = 14.0
	var m: int = int(reach / seg)
	var prev: Vector2 = a
	for k in range(1, m + 1):
		var off: float = (_h(sd + float(k) * 1.3) - 0.5) * 14.0
		var q: Vector2 = a + d * (seg * float(k)) + n * off * 0.5
		var steps: int = maxi(2, int(prev.distance_to(q) / px))
		for s in steps:
			var p2: Vector2 = prev.lerp(q, float(s) / float(steps))
			_P(cv, p2, col)
			if u < 0.3:
				_P(cv, p2 + Vector2(0, px), col.darkened(0.3))
		if k % 3 == 0 and _h(sd + 40.0 + float(k)) < 0.75:   # 分叉：两三折往一侧斜出
			var side: float = 1.0 if _h(sd + 50.0 + float(k)) < 0.5 else -1.0
			var bq: Vector2 = q
			var ang: float = d.angle() + side * (0.7 + 0.5 * _h(sd + 60.0 + float(k)))
			for t2 in 3:
				ang += (_h(sd + 70.0 + float(k * 3 + t2)) - 0.5) * 0.8
				var ln: float = 8.0 + 10.0 * _h(sd + 80.0 + float(k * 3 + t2))
				var bq2: Vector2 = bq + Vector2(cos(ang), sin(ang) * 0.5) * ln
				var st2: int = maxi(2, int(ln / px))
				for s in st2:
					_P(cv, bq.lerp(bq2, float(s) / float(st2)), col.darkened(0.2 + 0.15 * float(t2)))
				bq = bq2
		prev = q
	if el < 0.15:
		r._glow(a + d * reach, WH)


## S3 箭雨范围圈（11-23 用户要求）：标记周围 s3_r（100）的一圈虚线，慢慢转；每轮箭雨落下时亮一下（白 → 紫）
func _rring(cv, c: Vector2, it: Dictionary) -> void:
	var px: float = g.PX
	var hot: float = 0.0
	if not it.is_empty():
		var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.5))
		if u > 1.0 or u < 0.0:
			return
		hot = 1.0 - u
	var R: float = 100.0
	var n: int = 64
	var rot: int = int(floor(g.t * 8.0))
	for k in n:
		if (k + rot) % 4 == 3:
			continue
		var a: float = TAU * float(k) / float(n)
		var q: Vector2 = Pxp._snap(c + Vector2(cos(a) * R, sin(a) * R * 0.5))
		var col: Color = V4 if hot <= 0.0 else WH
		if hot <= 0.0 and (k + rot) % 4 == 0:
			col = V3
		_P(cv, q, col)
		_P(cv, q + Vector2(0, px), V2 if hot <= 0.0 else V4)
	for k in 4:   # 四个刻度（白），比虚线亮一档
		var a2: float = TAU * float(k) / 4.0 + g.t * 0.5
		var q2: Vector2 = Pxp._snap(c + Vector2(cos(a2) * R, sin(a2) * R * 0.5))
		_P(cv, q2, WH)
		_P(cv, Pxp._snap(q2 - Vector2(cos(a2), sin(a2) * 0.5) * px), V4)


## A 的精二「钉影」：影子里斜插一支大黑箭（两格宽、一侧白边、顶上白羽三格宽），箭根紫光按拍明暗；被钉的敌人每次挨打时箭根爆一下（ty_echo → 小白星）
func _stakeA(ci, s: Dictionary) -> void:
	var px: float = g.PX
	var base: Vector2 = Pxp._snap(s.p)
	var up := Vector2(sin(float(s.ang)) * 1.4, -cos(float(s.ang))).normalized()
	var rt := Vector2(-up.y, up.x)
	for i in 17:
		var q: Vector2 = Pxp._snap(base + up * float(i) * px)
		if i < 14:
			_P(ci, q, BK)
			_P(ci, q + rt * px, BK if i % 3 != 1 else V1)
			_P(ci, q - rt * px, WH if i > 2 and i % 2 == 0 else V4)
		else:
			for k in range(-2, 3):
				_P(ci, q + rt * float(k) * px, WH if absi(k) < 2 else V4)
	var lit: bool = int(floor(g.t * 15.0)) % 4 == 0 or g.t - float(s.get("pulse", -9.0)) < 0.2
	for k in range(-2, 3):
		_P(ci, base + Vector2(float(k) * px, px), V3 if lit else V2)
	if lit:
		r._glow(base, V4)


## S1 每发普攻：弓口喷一团蓝紫火舌（顺着射向往前窜、两拍后收成几点火星）
func _mzs1(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 3:
		return
	var px: float = g.PX
	var d: Vector2 = (it.d as Vector2).normalized()
	var n := Vector2(-d.y, d.x)
	var p: Vector2 = it.p
	var sd: float = float(it.sd) * 23.0
	var sc: float = [1.0, 1.25, 0.8, 0.4][f]
	for k in 7:
		var a: float = (float(k) - 3.0) * 0.22 + (_h(sd + float(k)) - 0.5) * 0.2
		var dv: Vector2 = d.rotated(a)
		var ln: int = int((5.0 + 6.0 * _h(sd + 9.0 + float(k)) * (1.0 - absf(float(k) - 3.0) / 4.0)) * sc)
		for i in ln:
			var u: float = float(i) / float(maxi(1, ln))
			var c: Color
			if f == 0:
				c = WH if u < 0.25 else (BL0 if u < 0.5 else (BL1 if u < 0.8 else BL2))
			else:
				c = BL0 if u < 0.3 else (BL1 if u < 0.6 else (BL2 if u < 0.85 else BL3))
			var wob: float = round(sin(float(i) * 1.1 + sd + float(f) * 2.0) * 0.6)
			_P(cv, Pxp._snap(p + dv * float(i + f) * px + n * wob * px), c)
	if f <= 1:
		r._glow(p + d * 4.0 * px, BL0)


## S2 每发普攻：弓口白色大十字星（顺射向的一臂最长）+ 两缕白羽往后甩
func _mzs2(cv, it: Dictionary) -> void:
	var f: int = _fr(it)
	if f > 3:
		return
	var px: float = g.PX
	var d: Vector2 = (it.d as Vector2).normalized()
	var n := Vector2(-d.y, d.x)
	var p: Vector2 = Pxp._snap(it.p)
	if f <= 1:
		var arms: Array = [[d, 14], [-d, 6], [n, 7], [-n, 7]]
		for am in arms:
			var av: Vector2 = am[0]
			var an := Vector2(-av.y, av.x)
			var ln: int = int(am[1]) - f * int(int(am[1]) / 2)
			for k in range(1, ln + 1):
				var c: Color = WH if (k < ln - 2 and f == 0) else (V4 if f == 0 else V3)
				_P(cv, p + av * float(k) * px, c)
				if k < 3 and f == 0:
					_P(cv, p + av * float(k) * px + an * px, WH)
		for dg in [d + n, d - n]:
			for k in range(1, 4 - f):
				_P(cv, Pxp._snap(p + (dg as Vector2).normalized() * float(k) * 1.4 * px), V4)
		_P(cv, p, WH)
		r._glow(p, WH)
		r._glow(p + d * 6.0 * px, V4)
	for side in [-1.0, 1.0]:
		for k in 9:
			if f >= 2 and k % 2 == 0:
				continue
			var v: float = float(k) / 8.0
			var q: Vector2 = p - d * (2.0 + v * 12.0 + float(f) * 2.0) * px + n * side * (2.0 + v * v * 7.0 + float(f)) * px
			_P(cv, Pxp._snap(q), WH if v < 0.4 and f < 2 else (V4 if v < 0.75 else V3))


## S2 命中紫晕余波：一圈断续、半径抖动的紫色碎点往外散（不画整圈；亮紫 → 暗紫）
func _halo(ci, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.42))
	if u < 0.0 or u > 1.0:
		return
	var px: float = g.PX
	var p: Vector2 = it.p
	var sd: float = float(it.sd) * 41.0
	var R0: float = float(it.get("R", 40.0))
	var rr: float = 10.0 + (R0 - 10.0) * sqrt(u)
	var c: Color = V4 if u < 0.3 else (V3 if u < 0.65 else V2)
	var big: bool = R0 > 45.0
	var nk: int = 22 if not big else 56
	if big:   # 大圈（终结技空间涟漪）：后面再跟一圈暗紫的、半径抖得更厉害
		var r2: float = rr * 0.72
		for k3 in 36:
			if _h(sd + 70.0 + float(k3) * 1.13) < 0.45 + u * 0.3:
				continue
			var a3: float = TAU * (float(k3) + 0.5 * _h(sd + 80.0 + float(k3))) / 36.0
			var q5: Vector2 = Pxp._snap(p + Vector2(cos(a3), sin(a3) * 0.62) * (r2 + (_h(sd + 90.0 + float(k3)) - 0.5) * 10.0))
			_P(ci, q5, V2 if u < 0.5 else V1)
	for k in nk:
		if _h(sd + float(k) * 1.37) < (0.38 if not big else 0.22) + u * 0.3:
			continue
		var a: float = TAU * (float(k) + 0.6 * _h(sd + 5.0 + float(k))) / float(nk)
		var r0: float = rr + (_h(sd + 11.0 + float(k)) - 0.5) * 7.0
		var dv := Vector2(cos(a), sin(a) * 0.62)
		var q: Vector2 = Pxp._snap(p + dv * r0)
		_P(ci, q, c)
		if u < 0.5 or big:
			_P(ci, Pxp._snap(q - dv * px * 1.2), V3 if u < 0.25 else V2)
		if big and u < 0.35:
			_P(ci, Pxp._snap(q + dv * px * 1.2), WH)


## 终结技巨箭（A）：倒钩箭头（白芯、紫边、黑描）→ 渐细箭杆（白芯紫边）→ 三对斜张白羽（紫边、黑羽尖）；
## room = 已飞过的格数（箭身不画到弓后面），dis = 收尾时逐格散掉的比例
func _bigarrow(ci, head: Vector2, d: Vector2, n: Vector2, room: int, dis: float, sd: float) -> void:
	var px: float = g.PX
	var HEAD: int = 16
	var SHAFT: int = 46
	var FL: int = 18
	var tot: int = mini(room, HEAD + SHAFT + FL)
	for i in tot:
		var q: Vector2 = head - d * float(i) * px
		if dis > 0.0 and _h(sd + float(i) * 0.53) < dis:
			continue
		if i < HEAD:
			# 箭头：0–11 格张开（白色刃线 + 紫腹 + 黑描），12–15 格两枚倒钩往后拖、中间镂空只留箭杆
			if i < 12:
				var hw: int = 0 if i == 0 else 1 + int(float(i - 1) * 0.72)
				for k in range(-hw, hw + 1):
					var ak: int = absi(k)
					var c: Color = WH if (ak <= 1 or ak == hw) else (V4 if ak < hw - 2 else V3)
					_P(ci, q + n * float(k) * px, c)
				_P(ci, q + n * float(hw + 1) * px, BK)
				_P(ci, q - n * float(hw + 1) * px, BK)
			else:
				var bw: int = 8
				for k in [-bw, -bw + 1, -2, -1, 0, 1, 2, bw - 1, bw]:
					var ak2: int = absi(k)
					var c3: Color = WH if ak2 <= 1 else (V4 if ak2 == 2 else (WH if ak2 == bw and i < 14 else V3))
					_P(ci, q + n * float(k) * px, c3)
				_P(ci, q + n * float(bw + 1) * px, BK)
				_P(ci, q - n * float(bw + 1) * px, BK)
		elif i < HEAD + SHAFT:
			var u: float = float(i - HEAD) / float(SHAFT)
			var w: int = 3 if u < 0.3 else (2 if u < 0.7 else 1)
			for k in range(-w, w + 1):
				var ak2: int = absi(k)
				_P(ci, q + n * float(k) * px, WH if ak2 < w - 1 or (w == 1 and k == 0) else (V4 if ak2 < w else V3))
			_P(ci, q + n * float(w + 1) * px, V2 if (i % 4) < 2 else V1)
			_P(ci, q - n * float(w + 1) * px, V1)
		else:
			# 羽尾：三对白羽往后斜张（每对 6 格），羽根白、羽尖紫转黑
			var j: int = i - HEAD - SHAFT
			_P(ci, q, V4)
			var seg: int = j % 6
			var sp: float = 2.0 + float(seg) * 1.1
			for side in [-1.0, 1.0]:
				for t2 in int(sp) + 1:
					var c2: Color = WH if t2 < 2 else (V4 if t2 < 4 else (V3 if t2 < 6 else BK))
					if seg == 5:
						c2 = V2 if t2 < 4 else BK
					_P(ci, Pxp._snap(q + n * side * float(t2 + 1) * px - d * float(t2) * 0.45 * px), c2)
	if dis < 0.5:   # 终结技压暗时白芯会发灰：沿箭身挂几盏光
		for z in [2.0, 7.0, 13.0, 22.0, 34.0, 48.0]:
			if int(z) < tot:
				r._glow(head - d * z * px, WH if z < 14.0 else V4)


## S3 箭雨的箭（A，11-23 统一）：5 支真箭和 9 支画面箭同一种箭形，约普攻箭 1.5 倍——
## 锯齿白箭头（原作 typhon_arrowhead01 的紫白锯齿头）→ 白杆紫边 → 白羽尾（羽尖黑）；sink = 插进地里的格数（落地后箭头埋进去），dis = 收尾逐格散掉
func _rarrow(ci, hp: Vector2, d: Vector2, n: Vector2, sink: int, dis: float, cool: int, sd: float) -> void:
	var px: float = g.PX
	var HW: Array = [0, 1, 2, 3, 2, 3, 4, 2, 1]   # 锯齿：张开 → 收一格 → 再张开（两道齿）→ 收到杆
	var cw: Array = [WH, V4, V3, V2]
	var hot: Color = cw[mini(3, cool)]
	for i in 30:
		if i < sink:
			continue
		if dis > 0.0 and _h(sd + float(i) * 0.61) < dis:
			continue
		var q: Vector2 = hp - d * float(i) * px
		if i < HW.size():
			var hw: int = HW[i]
			for k in range(-hw, hw + 1):
				var ak: int = absi(k)
				_P(ci, q + n * float(k) * px, hot if ak <= 1 else (V4 if ak < hw else V3))
			if hw >= 3:
				_P(ci, q + n * float(hw + 1) * px, BK)
				_P(ci, q - n * float(hw + 1) * px, BK)
		elif i < 23:
			_P(ci, q, hot)
			_P(ci, q + n * px, V3 if i % 2 == 0 else V2)
		else:
			var j: int = i - 23
			_P(ci, q, V4)
			var sp: int = 1 + int(float(j) * 0.5)
			for side in [-1.0, 1.0]:
				for t2 in range(1, sp + 1):
					_P(ci, Pxp._snap(q + n * side * float(t2) * px - d * float(t2) * 0.5 * px), BK if (j >= 5 and t2 == sp) else (WH if t2 == 1 and cool < 2 else V4))


# ---------------------------------------------------------------- 终结技「冰原的影子」：影子陷阱版（11-23 用户定，docs/404 §8.3）
# 拉弓：黑弓的污染外溢（弓身周围黑丝剥落 + 空间抖动的断弧）+ 她的影子沿箭道先窜出去铺到底 →
# 白巨箭飞过，沿线被打中的敌人影子上各钉一支黑长矢 → 涟漪沿箭道滚过，滚到哪支黑矢，那支矢根就荡开一圈断续的紫色空间涟漪。

## 拉弓 0.45 秒：弓身往外剥黑丝（邪魔「覆写」的黑色往外渗），身边一两段空间抖动的断弧
func _uwarp(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.5))
	if u < 0.0 or u > 1.0:
		return
	var px: float = g.PX
	var p: Vector2 = it.p
	var b: int = int(floor(g.t * 15.0))
	var sd: float = float(it.sd) * 19.0
	var n0: int = 7 + int(u * 8.0)
	for k in n0:   # 黑丝：从弓身往外、往上飘，越往外越淡（黑 → 暗紫）
		var a: float = TAU * _h(sd + float(k) * 1.7)
		var ph: float = fmod(u * 1.6 + _h(sd + float(k) * 3.1), 1.0)
		var dv := Vector2(cos(a), sin(a) * 0.7 - 0.35).normalized()
		var q0: Vector2 = p + dv * (8.0 + ph * 30.0)
		var nn := Vector2(-dv.y, dv.x)
		for i in 6:
			var q: Vector2 = Pxp._snap(q0 - dv * float(i) * px + Vector2(sin(float(b) * 0.9 + float(k)) * px * 0.6, 0))
			_P(cv, q, BK if (i < 3 and ph < 0.7) else VD)
			if i < 4:
				_P(cv, Pxp._snap(q + nn * px), V2 if ph < 0.5 else V1)
	for s in 2:   # 空间抖动：两段断弧，每拍换半径和位置（不闭合、不规整）
		var a0: float = TAU * _h(sd + float(b) * 0.37 + float(s) * 5.0)
		var rr: float = 22.0 + 10.0 * _h(sd + float(b) * 0.71 + float(s)) + u * 8.0
		for k2 in 9:
			if k2 % 3 == 2:
				continue
			var a1: float = a0 + float(k2) * 0.09
			var q2: Vector2 = Pxp._snap(p + Vector2(cos(a1) * rr, sin(a1) * rr * 0.8))
			_P(cv, q2, V3 if u < 0.7 else V4)
			_P(cv, Pxp._snap(q2 + Vector2(cos(a1), sin(a1)) * px), V2)
			_P(cv, Pxp._snap(q2 + Vector2(cos(a1), sin(a1)) * px * 2.0), BK)


## 她的影子沿箭道窜出去：拉弓 0.4 秒内从脚下铺到箭道尽头（地面一条参差的黑带 + 箭形的影子尖），放完再按段散掉
func _ushade(cv, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var life: float = float(it.get("life", 1.45))
	if el < 0.0 or el > life:
		return
	var px: float = g.PX
	var a: Vector2 = it.a
	var d: Vector2 = it.d
	var n := Vector2(-d.y, d.x)
	var L: float = float(it.L)
	var gr: float = clampf(el / 0.4, 0.0, 1.0)
	gr = 1.0 - (1.0 - gr) * (1.0 - gr)
	var fade: float = clampf((el - (life - 0.45)) / 0.45, 0.0, 1.0)
	var sd: float = float(it.sd) * 37.0
	var steps: int = int(gr * L / px)
	for s in steps:
		if fade > 0.0 and _h(sd + float(s) * 0.29) < fade:
			continue
		var q: Vector2 = a + d * float(s) * px
		var w: float = 2.0 + 2.5 * _h(sd + float(int(s / 3)) * 0.53) + 1.5 * sin(float(s) * 0.11 + sd)
		var wi: int = maxi(1, int(w))
		for k in range(-wi, wi + 1):
			_P(cv, q + n * float(k) * px * 0.75, BK if absi(k) < wi - 1 else (VD if absi(k) < wi else V1))
		if s % 5 == 2:   # 两侧往外伸的影丝
			var sg: float = 1.0 if s % 2 == 0 else -1.0
			for j in 3:
				_P(cv, q + n * sg * (float(wi) + 1.0 + float(j)) * px * 0.75 - d * float(j) * px, VD if j < 2 else V1)
	if gr < 1.0 or el < 0.5:   # 影子尖：一枚箭形的黑尖跑在最前面
		var h: Vector2 = a + d * float(steps) * px
		for i in 10:
			var hw: int = [0, 1, 2, 2, 3, 4, 5, 4, 3, 3][i]
			for k2 in range(-hw, hw + 1):
				_P(cv, h - d * float(i) * px + n * float(k2) * px * 0.75, BK if absi(k2) < hw else V2)


## 钉影：敌人的影子上斜插一支黑长矢（同精二钉影的黑箭），插入那一拍矢根一闪白
func _ustake(ci, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var life: float = float(it.get("life", 1.2))
	if el < 0.0 or el > life:
		return
	var e = it.get("e")
	if e != null and not e.dead:
		it.p = e.pos
	var fade: float = clampf((el - (life - 0.3)) / 0.3, 0.0, 1.0)
	if fade > 0.0 and _h(float(it.sd) * 7.0 + floor(g.t * 15.0)) < fade:
		return
	var base: Vector2 = (it.p as Vector2) + Vector2(0, 2)
	_stakeA(ci, {"p": base, "ang": float(it.ang), "pulse": float(it.get("pulse", -9.0))})
	if el < 0.14:
		var px: float = g.PX
		var bp: Vector2 = Pxp._snap(base)
		for dv in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
			for k in range(1, 4):
				_P(ci, bp + dv * float(k) * px, WH if k < 3 else V4)
		r._glow(bp, WH)


## 终结技空间涟漪（每处判定一处）：三段不规整的断弧从中心往外扩到判定半径附近（白尖 → 紫 → 暗紫），段长 / 角度 / 半径按哈希错开，
## 两段之间留大缺口，七处叠起来是一片抖动的空间波纹，不是一串同心圈（用户否过规整同心圈）
func _warc(cv, it: Dictionary) -> void:
	var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.55))
	if u < 0.0 or u > 1.0:
		return
	var px: float = g.PX
	var c: Vector2 = it.p
	var R: float = float(it.get("R", 360.0))
	var sd: float = float(it.sd) * 53.0
	for k in 3:
		var a0: float = TAU * _h(sd + float(k) * 2.9)
		var span: float = 0.5 + 0.7 * _h(sd + float(k) * 4.3)
		var rk: float = R * (0.35 + 0.55 * _h(sd + float(k) * 6.1)) * (0.45 + 0.55 * sqrt(u))
		var n: int = int(span * rk / (px * 1.2))
		for j in n:
			if _h(sd + float(k) * 9.0 + float(j) * 0.71) < 0.15 + u * 0.45:
				continue
			var v: float = float(j) / float(maxi(1, n - 1))
			var a: float = a0 + span * v
			var wob: float = (_h(sd + float(j) * 0.37 + floor(g.t * 15.0)) - 0.5) * 3.0
			var dv := Vector2(cos(a), sin(a))
			var q: Vector2 = Pxp._snap(c + dv * (rk + wob))
			var edge: bool = v < 0.12 or v > 0.88
			var col: Color = (WH if u < 0.2 and not edge else V4) if u < 0.35 else (V3 if u < 0.7 else V2)
			_P(cv, q, col)
			if u < 0.6 and not edge:
				_P(cv, Pxp._snap(q - dv * px), V2 if u < 0.3 else V1)


## 冲击帧剪影（ult_draw._draw_hit_frame 调）：巨箭 + 地上的影子 + 沿线黑矢，全部画成剪影色
func draw_hf(uv, w, fg: Color) -> void:
	if uv.caster == null:
		return
	var id: String = str(uv.caster.id)
	_arm(id, 0.0)
	_hfc = Color(fg, 1.0)
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"ushade":
				_ushade(w, it)
			"ushot2":   # 巨箭这时已飞出屏外：剪影里把它钉在箭道看得见的那一段（离出手点 ≤ 560）
				var dd: Vector2 = it.d
				var L2: float = (it.a as Vector2).distance_to(it.b)
				_bigarrow(w, Pxp._snap((it.a as Vector2) + dd * minf(L2, 560.0)), dd, Vector2(-dd.y, dd.x), 999, 0.0, float(it.sd) * 13.0)
			"ustake":
				_ustake(w, it)
			"acrack":
				_acrack(w, it)
	_hfc = null


# ---------------------------------------------------------------- 终结技「空间碎裂」（11-23 用户：参考白胡子的震震果实，docs/404 §8.6）
# 巨箭钉穿那一刻空气像玻璃一样裂开（acrack：从冲击点往四周、从每支黑矢根往上），画面沿几条主裂纹错开几像素再弹回（slip，后期层），
# 沿线每处涟漪是一圈透明的冲击波把背景往外推（shock，后期层；warc 的断弧只描波峰）。后期层关着（低画质 / 网页图鉴）时只剩裂纹与断弧

## 空中裂纹：主枝按哈希定方向、段长、折角，隔段分叉；前 0.08 秒长出来，白 → 紫冷却 → 散掉
func _acrack(cv, it: Dictionary) -> void:
	var el: float = g.t - float(it.t0)
	var life: float = float(it.get("life", 0.75))
	if el < 0.0 or el > life:
		return
	var px: float = g.PX
	var base: Vector2 = it.p
	var big: bool = it.get("big", false)
	var sd: float = float(it.sd) * 61.0
	var grow: float = clampf(el / 0.08, 0.0, 1.0)
	var u: float = el / life
	var col: Color = WH if el < 0.22 else (V4 if el < 0.4 else (V3 if el < 0.65 else V2))
	var dis: float = clampf((u - 0.6) / 0.4, 0.0, 1.0)
	var nb: int = 6 if big else 2
	for k in nb:
		var a: float
		if big:
			a = TAU * (float(k) + 0.6 * _h(sd + float(k) * 1.3)) / float(nb)
		else:
			a = -PI * 0.5 + (_h(sd + float(k) * 2.1) - 0.5) * 1.9
		var m: int = (6 + int(_h(sd + float(k) * 3.7) * 3.0)) if big else (3 + int(_h(sd + float(k) * 3.7) * 2.0))   # 箭根：三四折短硬裂口（11-24：原来五到八折还分叉，像树枝 / 闪电）
		var p: Vector2 = base
		var shown: int = int(ceil(grow * float(m)))
		for j in shown:
			a += (_h(sd + float(k) * 7.0 + float(j) * 1.9) - 0.5) * (0.9 if big else 0.6)
			var ln: float = (18.0 + 14.0 * _h(sd + float(k) * 5.0 + float(j))) if big else (9.0 + 7.0 * _h(sd + float(k) * 5.0 + float(j)))
			var q: Vector2 = p + Vector2(cos(a), sin(a) * 0.85) * ln
			_cline(cv, p, q, col, (3 if j < 3 else (2 if j < 7 else 1)) if big else (2 if j < 2 else 1), dis, sd + float(k * 31 + j))
			p = q
	if el < 0.1:
		r._glow(base, WH)


func _cline(cv, a: Vector2, b: Vector2, col: Color, thick: int, dis: float, sd: float) -> void:
	var px: float = g.PX
	var L: float = a.distance_to(b)
	var n: int = maxi(1, int(L / px))
	var dv: Vector2 = (b - a) / float(n)
	var nn := Vector2(-dv.y, dv.x).normalized()
	for i in n + 1:
		if dis > 0.0 and _h(sd + float(i) * 0.71) < dis:
			continue
		var q: Vector2 = a + dv * float(i)
		_P(cv, q, col)
		if thick > 1:
			_P(cv, q + nn * px, col if col != WH else V4)
		if thick > 2:
			_P(cv, q - nn * px, V3 if col == WH else col)


## 每帧把这名提丰的冲击波 / 错位写进后期层（g.post.shock / slip，post.gdshader）；减少动态效果开着不写
func _post_tick(o) -> void:
	if g.post == null or not ("shock" in g.post):
		return
	var cfg = g.get_node_or_null("/root/Cfg") if g.is_inside_tree() else null
	if cfg != null and cfg.reduce_motion:
		return
	if Bal.v("fx/ty_shock", 1.0) <= 0.0:
		return
	var id: String = str(o.id)
	var ct: Transform2D = g.hud_ct()
	var vs: Vector2 = g.get_viewport().get_visible_rect().size
	var sk: float = ct.get_scale().x / maxf(1.0, vs.y)
	var sh := PackedVector4Array()
	var sl := PackedVector4Array()
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		var u: float = (g.t - float(it.t0)) / float(it.get("life", 0.5))
		if u < 0.0 or u > 1.0:
			continue
		match str(it.k):
			"warc", "pshock", "suck":
				if sh.size() >= 8:
					continue
				var sp: Vector2 = ct * (it.p as Vector2)
				var rr: float = float(it.get("R", 360.0)) * (0.12 + 0.88 * sqrt(u))
				if str(it.k) == "suck":
					rr = float(it.R) * (1.0 - u * u)   # 从外往里收，越收越快
				var amp: float = float(it.get("amp", 0.022)) * pow(1.0 - u, 1.5)
				sh.append(Vector4(sp.x / maxf(1.0, vs.x), sp.y / maxf(1.0, vs.y), rr * sk, amp))
			"slip":
				var f: int = _fr(it)
				var amt: float = [14.0, 14.0, 11.0, 8.0, 5.0, 3.0, 1.0][mini(6, f)] * float(it.get("k2", 1.0))
				for ln in it.lines:
					if sl.size() >= 6:
						break
					var sp2: Vector2 = ct * (ln[0] as Vector2)
					var sg: float = 1.0 if (f % 2 == 0 or f > 2) else -0.6   # 头两拍来回抖一下再定住
					sl.append(Vector4(sp2.x / maxf(1.0, vs.x), sp2.y / maxf(1.0, vs.y), float(ln[1]), amt * sg))
	var gsh := Vector4(0.5, 0.5, 0.0, -1.0)
	var gseed := 0.0
	for it in _fx:
		if str(it.k) != "gshard" or str(it.oid) != id or g.t < float(it.t0):
			continue
		var ug: float = 0.099 * clampf((g.t - float(it.get("ct", g.t))) / maxf(0.01, float(it.get("grow", 0.17))), 0.02, 1.0)   # 上膛期间：只裂、白缝从中心往外长，不动
		if not it.get("arm", false):   # 冲击帧第一拍起：碎片炸开飞散，按真实时间走（顿帧 / 慢放期间也在飞）
			var rp: float = (_rt() - float(it.get("rt0", 0.0))) / 0.85
			if rp > 1.0:
				continue
			ug = 0.1 + 0.9 * rp
		var sp3: Vector2 = ct * (it.p as Vector2)
		gsh = Vector4(sp3.x / maxf(1.0, vs.x), sp3.y / maxf(1.0, vs.y), float(it.R) * sk, ug)
		gseed = float(it.sd) * 9.7
	if sh.is_empty() and sl.is_empty() and gsh.w < 0.0:
		return
	g.post.shock = sh
	g.post.slip = sl
	g.post.shard = gsh
	g.post.shard_seed = gseed
	var o0: Vector2 = ct * Vector2.ZERO
	g.post.shard_grid = Vector3(o0.x, o0.y, g.PX * ct.get_scale().x)
	g.post.shock_ttl = 0.12


## 「上膛」的高潮件（空中裂纹 / 大冲击波 / 错位）起算：wait = 0 立刻（冲击帧第一拍，裂纹当拍就已长满），否则只放过创建后超过 wait 秒的（保底）
func _arm(id: String, wait: float) -> void:
	for it in _fx:
		if not it.get("arm", false) or str(it.oid) != id:
			continue
		if wait > 0.0 and g.t - float(it.get("ct", g.t)) < wait + (0.3 if str(it.k) == "gshard" else 0.0):   # 碎片比炸开提前 0.22 秒就裂了，保底多等一点
			continue
		it["arm"] = false
		if str(it.k) == "gshard":
			it["rt0"] = _rt()   # 碎片：冲击帧这一拍炸开（真实时间起算）
			var ow = _owner(it)
			if ow != null and _R != null:   # 崩开那一拍：一蓬玻璃碎粒带重力喷出去 + 黑紫碎屑
				var gp: Vector2 = it.p
				_R._grains(ow, gp, gp.y + 60.0, "shard", 32, {"c0": WH, "c1": V4, "grain_sz": [4, 6]})
				_R._grains(ow, gp, gp.y + 60.0, "streak", 14, {"c0": BK, "c1": V3, "grain_sz": [4, 6]})
				_R._light(ow, gp, 260.0, 0.6, 0.12, V4)
			continue
		it["t0"] = g.t - (0.09 if str(it.k) == "acrack" else 0.0)


## 真实时间（ui_motion 的时钟：录像 --fixed-fps 时按帧走，和冲击帧同一个钟）；运行时 load，render 里不直接引用（-s 契约测试会编译失败）
var _umo = null


func _rt() -> float:
	if _umo == null:
		_umo = load("res://scripts/ui_motion.gd")
	return float(_umo.now())

## 圣聆初雪转平面（docs/403 §9，fx/px_plane = 1）：fx_pxplane.gd 按 id 转来的一节。全部运行时逐美术像素画（2 世界像素格、15 fps 统一节拍），不烤帧条。
## 照原作 sbell2.ab（tools/ref_fx/rebuild_prefab.py 回放，关键帧在主仓库 Claude outputs/sbell2_ref/）：
##   开阵命中 buff_01_hit_01：白色羽刺一闪 → 多面冰晶 + 四芒白星 → 碎成扁冰片飘散；
##   S1 skill_01_start_01：「∩」其实是正弦风带贴图 trail_180 → 蛇行风带 + 横飞雪雾；S2 skill_02_start_01：一片星空夜色 → 星夜降临；
##   S3 skill_03_start_01：一圈谢拉格菱形吊饰垂下 + 金色菱片往里卷；冻结 frozen：按 AnimationClip 0.333 秒自下而上、带冰泡空洞长满，
##   之后到 0.667 秒内部加深（慢慢结冰，docs/403 §9.7）；免死 revive：冰晶柱包住本体 + 暗铜小十字 + 扁冰片飞散；
##   终结技取模组「千分之一的心」故事：祈愿的暖光 → 化成大雪落下（不用碎裂 / 碎片放射）。
## 配色取 PRTS 立绘：发银白（亮芯）、斗篷浅蓝 / 宝蓝、内衬深海军蓝（冷却色）、铃铛暗铜（点缀）。
## 只画：读玩法状态（o.gn.sb）与事件，不写玩法状态、不取玩法随机数（画面散布用哈希）。
extends RefCounted

const Pxp = preload("res://scripts/render/fx_pxplane.gd")
const Bal = preload("res://scripts/core/balance.gd")

const WH := Color("#dcecff")      # 银白亮芯（亮度封顶 0.9 以内）
const IC := Color("#9fd8ff")      # 斗篷浅蓝
const SA := Color("#3a78d8")      # 斗篷宝蓝
const CY := Color("#7fd4f2")      # 冰封块冰体（原作 bingkuai 青蓝，半透明）
const NV := Color("#16234a")      # 内衬海军蓝（冷却 / 暗边）
const BE := Color("#a07a4a")      # 铃铛暗铜（点缀）
const BE2 := Color("#d2a964")     # 铃铛高光（一拍）
const LT := Color("#f2d48e")      # 终结技祈愿暖光芯（亮度 < 0.9）

const HIT_CAP := 8      # 一次开阵至多画几处冰晶爆
const ICE_CAP := 24     # 同屏至多几个冰封块
const FX_MAX := 160

var _parent: WeakRef
var r:
	get:
		return _parent.get_ref()
var g
var _fx: Array = []       # 一次性件：{k, oid, t0, …}
var _ice: Dictionary = {}  # 敌人 id → {e, t0, t1, sd}（冰封块）
var _beat := {}
var _ult := {}            # 终结技：oid → {c, R, t0, lights, ts, fly}
var _s3 := {}             # S3 吊饰：oid → 开始时刻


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
	it["sd"] = float(it.get("sd", _h(g.t * 7.3 + float(_fx.size()) * 1.37)))
	_fx.append(it)
	if _fx.size() > FX_MAX:
		_fx.pop_front()


func _fr(it: Dictionary) -> int:
	return r.frame_of(float(it.t0))


func _sb(o) -> Dictionary:
	var gn = o.get("gn")
	if gn is Dictionary and gn.has("sb"):
		return gn.sb
	return {}


func _s2_on(o) -> bool:
	return o.s_t[1] > 0.0 or o.perm_on[1]


# ================================================================ 事件

func ev(o, kind: String, d: Dictionary, t: int, R, _p: Dictionary) -> void:
	match kind:
		"shape":   # 开阵（普攻）：每个被打中的敌人身上一个冰晶爆；手上铃铛一闪
			if str(d.get("src", "")) != "开阵":
				return
			var es: Array = d.get("es", [])
			var n := 0
			for e in es:
				if e == null or n >= HIT_CAP:
					break
				n += 1
				_add(o, {"k": "xb", "p": e.pos + Vector2(0, -float(e.r) * 0.4), "gy": float(e.pos.y) + 2.0, "t": t, "s3": o.s_t[2] > 0.0, "sd": _h(float(e.id) * 0.71 + g.t)})
			var bp: Vector2 = o.pos + Vector2(10.0 * (1.0 if float(o.face) >= 0.0 else -1.0), -30)
			_add(o, {"k": "ring_b", "p": bp, "gy": float(o.pos.y) + 1.0, "t": t})
			if o.s_t[2] > 0.0:   # S3：一圈锯齿冰爪绕着她旋转、往外扫开到攻击范围（原作技能演示 69–70 秒）
				_add(o, {"k": "whirl", "p": o.pos, "r": float(o.base("open_r", 140.0)) * o.stat(&"op_range") * (1.0 + float(o.base("s3_range", 0.45))), "dir": 1.0 if _h(g.t * 3.7) < 0.5 else -1.0})
			R._light(o, o.pos, 120.0 if t < 2 else 150.0, 0.32, 0.18, IC)
			if t >= 2:
				R._grains(o, bp, float(o.pos.y) + 2.0, "twinkle", 2, {"c0": WH, "c1": IC})
		"sb_bell":   # 精一铃落：暗铜小铃落到敌人脚下
			var ps: Array = d.get("ps", [])
			for i in mini(ps.size(), 6):
				_add(o, {"k": "bell", "p": ps[i], "gy": float((ps[i] as Vector2).y) + 1.0, "t0": g.t + 0.06 * i})
		"sb_step":   # 踏雪：2 粒冰屑
			var e2 = d.get("e")
			if e2 == null or _beat_n(o, "step") > 3:
				return
			R._grains(o, e2.pos + Vector2(0, -2), float(e2.pos.y) + 2.0, "shard", 2, {"c0": IC, "c1": WH})
		"sb_break":   # 一格雪被踏碎：冰屑落地
			if _beat_n(o, "brk") > 2:
				return
			var c: Vector2 = d.get("c", o.pos)
			R._grains(o, c, c.y + 6.0, "shard", 2 + int(d.get("n", 1)) / 2, {"c0": WH, "c1": SA})
		"sb_blast":   # S1 铃音吹雪：一下（第二下另一个事件）
			_add(o, {"k": "gust", "p": d.p, "ang": float(d.ang), "r": float(d.r), "half": float(d.half), "t": t})
			R._light(o, d.p + Vector2.from_angle(float(d.ang)) * float(d.r) * 0.4, 160.0, 0.35, 0.25, IC)
			var n2 := 0
			for e3 in d.get("es", []):
				if e3 == null or n2 >= 6:
					break
				n2 += 1
				_add(o, {"k": "xb", "p": e3.pos + Vector2(0, -float(e3.r) * 0.4), "gy": float(e3.pos.y) + 2.0, "t": mini(t, 1), "small": true, "t0": g.t + 0.05 + 0.02 * n2, "sd": _h(float(e3.id) * 0.37 + g.t)})
		"skill":
			var i: int = int(d.get("i", -1))
			if i == 1:
				_add(o, {"k": "s2go", "p": o.pos, "gy": float(o.pos.y) + 1.0, "t": t, "r": float(o.base("open_r", 140.0)) * o.stat(&"op_range")})
				R._light(o, o.pos, 150.0, 0.3, 0.6, SA)
			elif i == 2:
				_add(o, {"k": "curl", "p": o.pos, "r": float(o.base("s3_pull_r", 280.0)) * o.stat(&"op_range"), "t": t})
				_s3[str(o.id)] = g.t   # 吊饰从这一刻起垂下，S3 期间常驻
				R._light(o, o.pos, 200.0, 0.3, 0.6, BE2)
		"sb_wave":   # 精二霜涛：只记一下时刻，浪峰在地面层按雪格画
			R._light(o, o.pos, 110.0, 0.25, 0.3, IC)
		"sb_freeze":
			var e4 = d.get("e")
			if e4 == null or e4.dead:
				return
			var id: int = int(e4.id)
			var secs: float = float(d.get("s", 1.0))
			e4["sb_ice"] = maxf(float(e4.get("sb_ice", -1.0)), g.t + secs)   # 只画：world.gd 据此给本体叠结霜
			if _ice.has(id):
				_ice[id].t1 = maxf(float(_ice[id].t1), g.t + secs)
				return
			e4["sb_ice0"] = g.t
			if _ice.size() >= ICE_CAP:
				return
			_ice[id] = {"e": e4, "t0": g.t, "t1": g.t + secs, "sd": _h(float(id) * 0.913), "oid": str(o.id), "k": float(d.get("k", 1.0))}
		"sb_cold":   # 寒冷：本体糊一层雪（原作 S1 命中后敌人变白），最长 1.5 秒
			var e5 = d.get("e")
			if e5 != null and not e5.dead and not e5.boss:
				e5["sb_coat"] = maxf(float(e5.get("sb_coat", -1.0)), g.t + minf(float(d.get("s", 1.0)), 1.5))
		"sb_bless":   # 天赋免死：冰壳包住队长 bless_self 秒，到点碎开
			var dur: float = float(d.get("dur", 2.0))
			_add(o, {"k": "shell", "life": dur + 0.6, "dur": dur})
			R._light(o, g.ppos, 180.0, 0.5, dur, IC)
		"sb_shatter":   # 凝冰之阵（节点 5A）：S2 结束时满地碎裂（借冰晶爆）
			pass
		"sb_ult_go":
			_ult_go(o, d)
		"sb_ult_shatter":
			var u: Dictionary = _ult.get(str(o.id), {})
			if not u.is_empty():
				u["ts"] = g.t
				R._light(o, u.c + Vector2(0, -40), 80.0, 0.35, 0.3, BE2)   # 只在胸前一小团暖光照地（不铺大圆盘，docs/407 F18）


# ================================================================ 生命周期

const LIFE := {"whirl": 0.75, "xb": 0.55, "ring_b": 0.27, "bell": 0.45, "gust": 0.7, "s2go": 1.1, "curl": 0.9, "shell": 2.6, "ishard": 0.4}


func _alive(it: Dictionary) -> bool:
	var life: float = float(it.get("life", LIFE.get(str(it.k), 0.3)))
	return g.t - float(it.t0) < life + 0.02


func _gc() -> void:
	_fx = _fx.filter(func(it): return _alive(it))
	var gone: Array = []
	for id in _ice:
		var ic: Dictionary = _ice[id]
		var e = ic.e
		if e == null or e.dead or g.t >= float(ic.t1):
			gone.append(id)
			if e != null:   # 冰封结束 / 敌人倒下：碎成扁冰片
				_fx.append({"k": "ishard", "oid": ic.oid, "t0": g.t, "p": e.pos + Vector2(0, -float(e.r) * 0.5), "gy": float(e.pos.y) + 2.0, "w": float(e.r) * 1.2, "sd": float(ic.sd)})
	for id in gone:
		_ice.erase(id)
	for k in _ult.keys():
		if g.t - float(_ult[k].t0) > 3.5:
			_ult.erase(k)


# ================================================================ 地面层

func draw_floor(o) -> void:
	_gc()
	var cv = o.cv
	var id: String = str(o.id)
	var st := _sb(o)
	if not st.is_empty() and not (st.get("wave", {}) as Dictionary).is_empty():
		_crest(cv, o, st)
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"curl":
				_curl(cv, it)
			"whirl":   # S3 地面结纹（原作 skill_03_range 的深蓝结纹地砖）
				_whirl_floor(cv, it)
			"s2go":   # 夜空铺在地面层（不压暗敌人和她）
				_s2go(cv, it)
	var u: Dictionary = _ult.get(id, {})
	if not u.is_empty():
		_ult_floor(cv, u)


func draw_over(o) -> void:
	var cv = o.cv
	var id: String = str(o.id)
	if o.pos != Vector2.INF and _s2_on(o):
		_s2_motes(cv, o)
	if _s3.has(id):
		if o.pos == Vector2.INF or o.s_t[2] <= 0.0 and g.t - float(_s3[id]) > 1.0:
			_s3.erase(id)
		else:
			_pendants(cv, o, float(_s3[id]))
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"gust":
				_gust(cv, it)
			"whirl":
				_whirl(cv, it)
			"shell":
				_shell(cv, it)
	var u: Dictionary = _ult.get(id, {})
	if not u.is_empty():
		_ult_over(cv, u)


## 立起层：冰晶爆、铃、冰封块、碎冰片
func sort_items(o, out: Array) -> void:
	var id: String = str(o.id)
	for it in _fx:
		if str(it.oid) != id or g.t < float(it.t0):
			continue
		match str(it.k):
			"xb", "ring_b", "bell", "ishard":
				out.append({"sbrt": str(it.k), "it": it, "o": o, "gy": float(it.get("gy", (it.p as Vector2).y + 1.0)) + 16.0})
	for eid in _ice:
		var ic: Dictionary = _ice[eid]
		if str(ic.oid) != id or ic.e == null or ic.e.dead:
			continue
		out.append({"sbrt": "ice", "it": ic, "o": o, "gy": float(ic.e.pos.y) + 3.0})


func draw_rt(ci, it: Dictionary) -> void:
	match str(it.sbrt):
		"xb":
			_xb(ci, it.it)
		"ring_b":
			_bellflash(ci, it.it)
		"bell":
			_bell(ci, it.it)
		"ice":
			_iceblock(ci, it.it)
		"ishard":
			_ishard(ci, it.it)


# ================================================================ 画法基础

var _hfc = null   # 冲击帧剪影色（draw_hf 期间所有像素画成这一色）


func _P(ci, p: Vector2, c: Color) -> void:
	if _hfc != null:
		var q: Vector2 = Pxp._snap(p)
		var e: float = g.PX
		ci.tb_quad(q, q + Vector2(e, 0), q + Vector2(e, e), q + Vector2(0, e), _hfc)
		return
	r._px(ci, p, c)


## 像素线：按 2 格步进逐格画（th = 1 / 2 格粗）
func _L(ci, a: Vector2, b: Vector2, c: Color, th := 1) -> void:
	var px: float = g.PX
	var n: int = maxi(1, int(ceil(a.distance_to(b) / px)))
	var nrm: Vector2 = (b - a).orthogonal().normalized() * px if th > 1 else Vector2.ZERO
	for i in n + 1:
		var q: Vector2 = a.lerp(b, float(i) / float(n))
		_P(ci, q, c)
		if th > 1:
			_P(ci, q + nrm, c)


## 实心多边形（顶点对齐像素格）
func _poly(ci, pts: PackedVector2Array, c: Color) -> void:
	var s := PackedVector2Array()
	for p in pts:
		s.append(Pxp._snap(p))
	if _hfc != null:
		ci.tb_polygon(s, _hfc)
		return
	if s.size() >= 3 and c.a > 0.0:
		ci.draw_colored_polygon(s, c)


## 多边形描边
func _outline(ci, pts: PackedVector2Array, c: Color, th := 1) -> void:
	for i in pts.size():
		_L(ci, pts[i], pts[(i + 1) % pts.size()], c, th)


## 四芒星：中心 2×2 亮芯 + 四条臂（臂长 len 格，越外越暗）
func _star4(ci, p: Vector2, ln: int, c0: Color, c1: Color) -> void:
	var px: float = g.PX
	_P(ci, p, c0)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		for i in range(1, ln + 1):
			_P(ci, p + d * px * i, c0 if i <= ln / 2 else c1)


static func _fade(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * clampf(a, 0.0, 1.0))


## 不规则多面冰晶轮廓：n 个顶点，半径按哈希 0.7–1.0 抖、角度错开；竖向拉长 sy
func _crystal_pts(p: Vector2, rad: float, n: int, sd: float, sy := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a: float = TAU * (float(i) + 0.35 * (_h(sd * 9.1 + i) - 0.5)) / float(n) - PI * 0.5
		var rr: float = rad * (0.7 + 0.3 * _h(sd * 5.3 + i * 1.9))
		out.append(p + Vector2(cos(a) * rr, sin(a) * rr * sy))
	return out


# ================================================================ 开阵 · 冰晶爆（原作 buff_01_hit_01）

## 第 0 拍：白羽刺（精二换三道弯爪痕）→ 1–3 拍：多面冰晶 + 四芒星 → 4–7 拍：裂成 3 片扁冰片往外飘、冷却成海军蓝
func _xb(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	var t: int = int(it.get("t", 1))
	var sd: float = float(it.sd)
	var p: Vector2 = it.p
	var s: float = (20.0 if t < 2 else 28.0) * (0.75 if it.get("small", false) else 1.0) * (1.2 if it.get("s3", false) else 1.0)
	var px: float = g.PX
	if it.get("s3", false) and not it.get("small", false) and f <= 3:   # S3：敌人身上盖一枚大号白色互扣结纹（原作 skill_03_hit，68.6–68.8 秒）
		var ks: float = s * (1.15 if f == 0 else 1.0)
		_knot(ci, p + Vector2(0, -2), ks, [WH, WH, CY, _fade(CY, 0.5)][f])
		if f == 0:
			_star4(ci, p + Vector2(0, -2), 4, WH, IC)
		return
	if f <= 0:
		if t >= 2 and not it.get("small", false):   # 精二：三道弯冰爪（原作 hit 首帧的白色弯刺）
			for k in 3:
				var a0: float = -0.9 + 0.45 * k + 0.2 * (_h(sd * 3.0 + k) - 0.5)
				var c0: Vector2 = p + Vector2(-s * 0.3, s * 0.2)
				var prev := Vector2.INF
				for j in 7:
					var u: float = float(j) / 6.0
					var q: Vector2 = c0 + Vector2.from_angle(a0 + (u - 0.5) * 1.3) * (s * 0.95) + Vector2(u * s * 0.5, -u * s * 0.4)
					if prev != Vector2.INF:
						_L(ci, prev, q, _fade(WH if j < 5 else CY, 1.0 - 0.3 * f), 3 if (it.get("s3", false) and j > 1 and j < 5) else (2 if j > 1 and j < 5 else 1))
					prev = q
		else:   # 白色羽刺 4 根（角度、长度按哈希错开，不放射规整）
			for k in 4:
				var a: float = TAU * (float(k) + 0.6 * (_h(sd * 7.7 + k) - 0.5)) / 4.0 + sd * 3.0
				var ln: float = s * (0.6 + 0.5 * _h(sd * 2.3 + k))
				_L(ci, p, p + Vector2.from_angle(a) * ln * 0.55, WH, 2)
				_L(ci, p + Vector2.from_angle(a) * ln * 0.55, p + Vector2.from_angle(a) * ln, IC, 1)
		return
	if f <= 1:   # 白色星芒闪（不规则 6–7 根，长短不一，原作命中那一下白爆）
		for k in 7:
			var a: float = TAU * (float(k) + 0.6 * (_h(sd * 7.7 + k) - 0.5)) / 7.0 + sd * 5.0
			var ln: float = s * (0.35 + 0.5 * _h(sd * 2.3 + k)) * (1.0 if f == 0 else 0.6)
			_L(ci, p, p + Vector2.from_angle(a) * ln, WH if f == 0 else _fade(IC, 0.8), 2 if k % 2 == 0 else 1)
		_P(ci, p, WH)
		return
	if f <= 5:   # 雪粉：一小团白雪点往外散开、往下落、变淡
		var k3: float = float(f - 1) / 4.0
		for j2 in 9:
			var a2: float = TAU * _h(sd * 4.4 + j2)
			var d2: float = s * (0.15 + 0.55 * k3) * (0.5 + 0.5 * _h(sd * 6.1 + j2))
			_P(ci, p + Vector2.from_angle(a2) * d2 + Vector2(0, 6.0 * k3 * k3), _fade(WH if j2 % 3 else IC, 1.0 - k3 * 0.8))


## 互扣结纹（原作 sbell2_005：两个直角三角互扣成菱形结），2 格线
func _knot(ci, c: Vector2, s: float, col: Color) -> void:
	var N := c + Vector2(0, -s)
	var E := c + Vector2(s, 0)
	var S2 := c + Vector2(0, s)
	var Wp := c + Vector2(-s, 0)
	var t1 := PackedVector2Array([N, E, c + Vector2(-s * 0.5, s * 0.5)])
	var t2 := PackedVector2Array([S2, Wp, c + Vector2(s * 0.5, -s * 0.5)])
	_outline(ci, t1, col, 2)
	_outline(ci, t2, col, 2)


## 手上铃铛一闪：暗铜铃身 + 一拍高光 + 小四芒星
func _bellflash(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	var p: Vector2 = it.p
	_bell_icon(ci, p, BE2 if f <= 1 else BE)
	if f <= 1:
		_star4(ci, p + Vector2(0, -6), 3 if int(it.t) < 2 else 4, WH, IC)


## 5 × 5 小铃（2 格一像素）
func _bell_icon(ci, p: Vector2, c: Color) -> void:
	var px: float = g.PX
	for q in [Vector2i(0, -2), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(-2, 1), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2)]:
		_P(ci, p + Vector2(q) * px, c)


## 精一铃落：小铃从上方落下（3 拍）→ 落地一闪（白 2 拍）
func _bell(ci, it: Dictionary) -> void:
	var f: int = _fr(it)
	var p: Vector2 = it.p
	if f <= 2:
		_bell_icon(ci, p + Vector2(0, -16.0 + 6.0 * f), BE)
		return
	if f <= 4:
		_bell_icon(ci, p + Vector2(0, -2), BE2 if f == 3 else BE)
		_P(ci, p + Vector2(-6, 0), WH)
		_P(ci, p + Vector2(6, 0), WH)
		if f == 3:
			_star4(ci, p + Vector2(0, -4), 2, WH, IC)


# ================================================================ 冰封块（原作 frozen：宝蓝多面冰块）

const ICE_GROW := 0.333   # 原作 frozen：溶解 1 → 0 用 0.333 秒（自下而上、带冰泡空洞）
const ICE_DEEP := 0.333   # 之后内部再加深 0.333 秒


## 冰泡遮罩（原作 mask_122_2 的读法）：自下而上的渐变 + 几个圆形冰泡（泡里晚长）。u：-1..1 横向，v：0 底 → 1 顶
func _imask(u: float, v: float, sd: float) -> float:
	var m: float = 1.0 - v
	for k in 7:
		var bx: float = (_h(sd * 3.1 + k) - 0.5) * 1.8
		var by: float = _h(sd * 5.3 + k * 1.7)
		var br: float = 0.22 + 0.12 * _h(sd * 7.7 + k)
		var d: float = Vector2(u - bx, (v - by) * 1.4).length()
		if d < br:
			m -= 0.45 * (1.0 - d / br)
	return m


## 多边形与水平线 y 的交点区间（x 最小 / 最大），没交到返回空
static func _row_span(pts: PackedVector2Array, y: float) -> Vector2:
	var lo := INF
	var hi := -INF
	var n: int = pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		if (a.y <= y and b.y >= y) or (b.y <= y and a.y >= y):
			var x: float = a.x if absf(b.y - a.y) < 0.001 else lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
			lo = minf(lo, x)
			hi = maxf(hi, x)
	return Vector2(lo, hi) if lo <= hi else Vector2(INF, INF)


## 冻结（照原作技能演示）：本体结霜由 world.gd 叠色；这里画身上往外、往上支出的一圈锯齿冰棱（冰爪），
## 两侧先长、顶上后长，0.333 秒长满（原作 frozen 的节奏）；脚下一圈薄冰 0.53 秒漫开；长满后偶尔一颗青白小星
func _iceblock(ci, ic: Dictionary) -> void:
	var e = ic.e
	var er: float = float(e.r)
	var sd: float = float(ic.sd)
	var k: float = float(ic.get("k", 1.0))
	var age: float = g.t - float(ic.t0)
	var grow: float = clampf(age / ICE_GROW, 0.0, 1.0)
	var px: float = g.PX
	# 脚下薄冰：从脚边往外漫开（不规则，抖点）
	var gk: float = clampf(age / 0.533, 0.0, 1.0)
	var gr: float = er * 1.3 * k * gk
	if gr > 2.0:
		for q in 18:
			var a0: float = TAU * float(q) / 18.0
			var rr: float = gr * (0.75 + 0.3 * _h(sd * 9.0 + q))
			_P(ci, e.pos + Vector2(cos(a0) * rr, er * 0.35 + sin(a0) * rr * 0.4), _fade(CY if q % 3 else WH, 0.7))
	var ctr: Vector2 = e.pos + Vector2(0, -er * 0.35)
	var n: int = 7
	for i in n:
		var u: float = (float(i) + 0.5) / float(n)   # 0 左 → 1 右
		var a: float = PI + PI * u + 0.22 * (_h(sd * 3.0 + i) - 0.5)
		var root: Vector2 = ctr + Vector2(cos(a) * er * 0.75, sin(a) * er * 0.6)
		var side: float = absf(u - 0.5) * 2.0   # 1 两侧 → 0 顶上
		var gi: float = clampf((grow - (1.0 - side) * 0.45) / 0.55, 0.0, 1.0)
		if gi <= 0.0:
			continue
		var ln: float = (9.0 + 10.0 * _h(sd * 5.0 + i)) * (0.7 + 0.5 * (1.0 - side)) * k * (gi * (2.0 - gi))
		var dir: Vector2 = Vector2(cos(a) * 0.9, sin(a) - 0.5).normalized()
		var tip: Vector2 = root + dir * ln
		var wv: Vector2 = dir.orthogonal() * (2.5 + 2.0 * _h(sd * 7.0 + i)) * k
		_poly(ci, PackedVector2Array([root - wv, tip, root + wv]), Color(CY.r, CY.g, CY.b, 0.7))
		_L(ci, root - wv, tip, WH)                          # 受光边
		_L(ci, tip, root + wv, _fade(SA, 0.85))             # 背光边
		if gi < 1.0:
			_P(ci, tip, WH)                                 # 正在长的尖
	var left: float = float(ic.t1) - g.t
	if grow >= 1.0 and fmod(g.t * 1.7 + sd * 5.0, 1.0) < 0.15:
		_star4(ci, ctr + Vector2(er * 0.3, -er * 0.9), 2, WH, CY)
	if left < 0.25 and int(floor(g.t * 15.0)) % 2 == 0:   # 快碎：冰棱一闪
		_P(ci, ctr + Vector2(0, -er), WH)


## 冰封碎：3–4 片扁冰片往外落
func _ishard(ci, it: Dictionary) -> void:
	var k: float = clampf((g.t - float(it.t0)) / 0.4, 0.0, 1.0)
	var p: Vector2 = it.p
	var w: float = float(it.w)
	var sd: float = float(it.sd)
	for j in 4:
		var a: float = -PI * 0.5 + (float(j) - 1.5) * 0.9 + 0.4 * (_h(sd * 6.0 + j) - 0.5)
		var q: Vector2 = p + Vector2.from_angle(a) * w * (0.3 + 1.1 * k) + Vector2(0, 40.0 * k * k)
		var s: float = maxf(3.0, w * 0.3 * (1.0 - 0.5 * k))
		_poly(ci, PackedVector2Array([q + Vector2(-s, 0), q + Vector2(0, -s * 0.6), q + Vector2(s, 0), q + Vector2(0, s * 0.6)]), _fade(IC.lerp(NV, k), 1.0 - k * 0.5))


# ================================================================ 精二霜涛：沿雪格的冰浪峰（没雪处断开）

func _crest(cv, o, st: Dictionary) -> void:
	var w: Dictionary = st.wave
	var b: Dictionary = st.get("b", {})
	var T: float = float(b.get("wave_t", 0.6))
	var R: float = float(b.get("wave_r", 240.0)) * o.stat(&"op_range")
	var k: float = clampf(float(w.t) / T, 0.0, 1.0)
	var wr: float = R * k
	if wr < 16.0:
		return
	var cs: float = float(b.get("cell", 42.0))
	var c: Vector2 = w.c
	var cells: Dictionary = st.cells
	var px: float = g.PX
	var fade: float = 1.0 - maxf(0.0, k - 0.75) * 3.0
	for key in cells:
		var cc: Vector2 = Vector2((float(key.x) + 0.5) * cs, (float(key.y) + 0.5) * cs)
		var dd: float = cc.distance_to(c)
		if absf(dd - wr) > cs * 0.75:
			continue
		var hh: float = _h(float(key.x) * 1.3 + float(key.y) * 7.1)
		if hh < 0.35:
			continue   # 雪铺满时也断开（不连成整圈，docs/407 F14）
		var a0: float = (cc - c).angle()
		var span: float = cs * 0.62 / maxf(wr, 1.0) * (0.6 + 0.5 * _h(hh * 13.0))
		var rr: float = wr + (hh - 0.5) * 16.0
		var n: int = maxi(3, int(span * rr / px))
		for i in n + 1:
			var a: float = a0 - span + 2.0 * span * float(i) / float(n)
			var q: Vector2 = c + Vector2.from_angle(a) * rr
			var jit: float = 2.0 * sin(float(i) * 1.7 + hh * 9.0)
			_P(cv, q + Vector2(0, -jit), _fade(WH, fade))
			_P(cv, q + Vector2.from_angle(a) * -px + Vector2(0, -jit), _fade(IC, fade))
			if i % 2 == 0:
				_P(cv, q + Vector2.from_angle(a) * -px * 2.0 + Vector2(0, -jit), _fade(SA, fade * 0.8))


# ================================================================ S1 铃音吹雪（原作 skill_01_start_01：「∩」是正弦风带 trail_180 露出的一段 → 蛇行风带 + 横飞雪雾）

## 一整片雪雾带从铃口往前横扫（扇形里一团团雪雾，前沿最浓、尾部散开），里面横向拖长的风痕 + 雪花；两道淡风带（原作 ∩）在雾里蛇行；
## 精零窄、精二宽且雪雾更密、雾头带冰晶闪
func _gust(cv, it: Dictionary) -> void:
	var age: float = g.t - float(it.t0)
	var t: int = int(it.t)
	var R: float = float(it.r)
	var half: float = float(it.half)
	var ang: float = float(it.ang)
	var sd: float = float(it.sd)
	var p: Vector2 = it.p + Vector2(0, -14)
	var dir: Vector2 = Vector2.from_angle(ang)
	var nrm: Vector2 = dir.orthogonal()
	var px: float = g.PX
	var kh: float = clampf(age / 0.45, 0.0, 1.0)
	var keh: float = 1.0 - (1.0 - kh) * (1.0 - kh)
	var fade: float = 1.0 - clampf((age - 0.4) / 0.3, 0.0, 1.0)
	if fade <= 0.0:
		return
	var head: float = R * (0.1 + 0.95 * keh)
	var spread: float = tan(minf(half, 1.2)) * (0.3 + 0.08 * t)
	# 雪雾团：沿前沿一带撒开的一团团抖点，越靠前沿越浓
	var nc: int = 18 + 6 * t
	for c in nc:
		var hc: float = _h(sd * 3.1 + float(c) * 1.7)
		var dd: float = head * (0.3 + 0.7 * (float(c) + 0.5 * _h(sd * 5.3 + c)) / float(nc))   # 沿推进方向连成一条，不散成块
		var lat: float = (hc * 2.0 - 1.0) * dd * spread
		var cc: Vector2 = p + dir * dd + nrm * lat
		var rad: float = (7.0 + 5.0 * _h(sd * 7.7 + c)) * (1.0 + 0.3 * t) * (0.6 + 0.6 * keh)
		var dens: float = (0.3 + 0.4 * (dd / maxf(1.0, head))) * fade
		var my: int = maxi(1, int(rad * 0.6 / px))
		var mx: int = maxi(1, int(rad * 1.3 / px))   # 横向拉长的雾团，逐格画（不留空隙出条纹）
		for yy in range(-my, my + 1):
			for xx in range(-mx, mx + 1):
				var rq: float = Vector2(float(xx) / float(mx), float(yy) / float(my)).length()
				if rq > 1.0:
					continue
				if _h(_h(float(xx) * 0.371 + float(c) * 1.93 + sd) * 91.3 + float(yy) * 7.31 + floor(g.t * 15.0) * 0.53) > dens * (1.0 - 0.7 * rq):
					continue
				_P(cv, cc + dir * float(xx) * px + nrm * float(yy) * px, _fade(WH if (xx + yy + c) % 3 else IC, 0.75 * fade))
	# 横向拖长的风痕：雾里一道道短白线，越往前越长
	for k in 12 + 5 * t:
		var hk: float = _h(sd * 11.0 + k)
		var d0: float = head * (0.25 + 0.75 * _h(sd * 13.0 + k))
		var q0: Vector2 = p + dir * d0 + nrm * (hk * 2.0 - 1.0) * d0 * spread
		_L(cv, q0, q0 - dir * (8.0 + 14.0 * keh * _h(sd * 17.0 + k)), _fade(WH if k % 2 == 0 else IC, 0.85 * fade), 1)
	# 两道淡风带（原作 ∩ 的正弦风带）在雾里蛇行
	for i in 2:
		var ph: float = float(i) * 2.6 + sd * 6.0 - age * 9.0
		var off: float = (float(i) - 0.5) * 0.6
		var s0: float = maxf(0.0, head - R * 0.6)
		var sv: float = s0
		while sv <= head:
			var q: Vector2 = p + dir * sv + nrm * (off * sv * spread + sin(sv * 0.06 + ph) * 8.0)
			_P(cv, q, _fade(WH, 0.55 * fade * (sv - s0) / maxf(1.0, head - s0)))
			sv += px
	if t >= 2 and kh < 1.0:   # 精二：雾头两颗冰晶闪
		for j in 2:
			_star4(cv, p + dir * head + nrm * (float(j) - 0.5) * head * spread, 2, _fade(WH, fade), _fade(IC, fade))


# ================================================================ S2 霜涛覆岭（原作 skill_02_buff_01：斜向冰风；常驻：斜飘雪点）

## 星夜降临（原作 skill_02_start_01 的星空）：头顶先亮几颗星 → 一片夜空从她身边张开到开阵半径（边缘不规则、雪沿边缘卷进来）→ 0.6 秒起褪掉
## 只在起手 1 秒内压暗（夜色不提亮，docs/407 F19），常驻部分交给 _s2_motes 的星点
func _s2go(cv, it: Dictionary) -> void:
	var age: float = g.t - float(it.t0)
	var p: Vector2 = it.p
	var sd: float = float(it.sd)
	var R: float = float(it.get("r", 140.0))
	var px: float = g.PX
	var big: bool = int(it.t) >= 2
	if age < 0.2:   # 头顶先亮 3 颗星
		for j in 3:
			var q: Vector2 = p + Vector2((_h(sd * 3.0 + j) - 0.5) * 40.0, -70.0 - 18.0 * _h(sd * 5.0 + j))
			if age > 0.05 * j:
				_star4(cv, q, 2 + j % 2, WH, IC)
	var ko: float = clampf((age - 0.1) / 0.45, 0.0, 1.0)
	var keo: float = 1.0 - (1.0 - ko) * (1.0 - ko)
	var fade: float = 1.0 - clampf((age - 0.6) / 0.5, 0.0, 1.0)
	if ko <= 0.0 or fade <= 0.0:
		return
	var rr: float = maxf(14.0, R * keo)
	var edge := PackedVector2Array()
	var nv: int = 56
	for i in nv:
		var a: float = TAU * float(i) / float(nv)
		var jit: float = 0.9 + 0.08 * sin(a * 5.0 + sd * 20.0) + 0.06 * _h(sd * 9.0 + i)   # 边缘起伏圆润（不出直边折角）
		edge.append(p + Vector2(cos(a) * rr * jit, sin(a) * rr * jit * 0.62))
	_poly(cv, edge, Color(NV.r, NV.g, NV.b, 0.4 * fade))
	for i in edge.size():   # 边缘：一圈抖动雪粒（断续、不画线）
		if _h(sd * 4.0 + i) < 0.35:
			continue
		var q0: Vector2 = edge[i]
		_P(cv, q0, _fade(IC, 0.85 * fade))
		if _h(sd * 6.0 + i) < 0.5:
			_P(cv, q0 + (q0 - p).normalized() * px, _fade(WH, 0.7 * fade))
	var ns: int = 18 if not big else 26   # 夜空里的星：四芒 / 单点，闪
	for j in ns:
		var a2: float = TAU * _h(sd * 7.0 + j * 1.3)
		var d2: float = sqrt(_h(sd * 11.0 + j)) * rr * 0.9
		var q2: Vector2 = p + Vector2(cos(a2) * d2, sin(a2) * d2 * 0.62)
		var tw: float = 0.5 + 0.5 * sin(g.t * 9.0 + j * 2.3)
		if j % 4 == 0:
			_star4(cv, q2, 2, _fade(WH, fade * tw), _fade(IC, fade * tw))
		else:
			_P(cv, q2, _fade(WH if j % 2 == 0 else IC, fade * (0.5 + 0.5 * tw)))
	for k in 3:   # 雪沿边缘往里卷的三股
		var a0: float = TAU * _h(sd * 13.0 + k) + age * 2.2
		for m in 26:
			var a3: float = a0 + float(m) * 0.045
			var d3: float = rr * (1.0 - 0.006 * float(m)) + (_h(sd * 17.0 + m + k * 31.0) - 0.5) * 6.0
			if _h(sd + m * 0.7 + k) < 0.75:
				_P(cv, p + Vector2(cos(a3) * d3, sin(a3) * d3 * 0.62), _fade(WH, fade))


## 永续期间：身边雪点斜飘上升（原作 skill_02_buff 余段），精二夹两颗四芒小星
func _s2_motes(cv, o) -> void:
	var t: int = r.tier(o)
	var p: Vector2 = o.pos
	var n: int = 5 if t < 2 else 7
	for i in n:
		var ph: float = fmod(g.t * 0.6 + _h(float(i) * 3.7), 1.0)
		var x0: float = (_h(float(i) * 5.1) - 0.5) * 50.0
		var q: Vector2 = p + Vector2(x0 + ph * 22.0, -6.0 - ph * 52.0)
		var al: float = sin(ph * PI)
		if t >= 2 and i >= 5:
			if ph > 0.2 and ph < 0.6:
				_star4(cv, q, 2, _fade(WH, al), _fade(IC, al))
			continue
		_P(cv, q, _fade(WH if i % 2 == 0 else IC, al))


## S3 起手：金色双菱片（原作 sbell2_008）从拉拢半径往里卷到她身边
func _curl(cv, it: Dictionary) -> void:
	var k: float = clampf((g.t - float(it.t0)) / 0.8, 0.0, 1.0)
	var ke: float = k * k * (3.0 - 2.0 * k)
	var p: Vector2 = it.p + Vector2(0, -12)
	var R: float = float(it.r)
	var sd: float = float(it.sd)
	var px: float = g.PX
	var al: float = 1.0 - maxf(0.0, k - 0.75) * 4.0
	for i in 10:
		var a: float = TAU * (float(i) + 0.5 * (_h(sd * 2.0 + i) - 0.5)) / 10.0 + ke * 2.4
		var d: float = lerpf(R * (0.8 + 0.25 * _h(sd * 3.0 + i)), 34.0, ke)
		var q: Vector2 = p + Vector2(cos(a) * d, sin(a) * d * 0.6)
		var c: Color = _fade(BE2, al)
		for o2 in [Vector2(0, -3), Vector2(1, -2), Vector2(2, -1), Vector2(3, 0), Vector2(2, 1), Vector2(1, 2), Vector2(0, 3), Vector2(-1, 2), Vector2(-2, 1), Vector2(-3, 0), Vector2(-2, -1), Vector2(-1, -2), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
			_P(cv, q + o2 * px, c)
		_P(cv, q + Vector2(-px, -px), _fade(WH, al))   # 一点高光
		_P(cv, q + Vector2(5, 0) * px, _fade(BE, al * 0.8))   # 双菱的小尾菱
		_P(cv, q + Vector2(4, 0) * px, _fade(BE, al * 0.8))


## S3 期间：她身上的冰爪霜焰（原作 skill_03_buff_01）：脚下一团冷光霜焰，往上翘起三道带钩的冰爪（左、中、右），一直轻轻摆动、往上冒雪粒
func _frost_claws(cv, o, t0: float) -> void:
	var p: Vector2 = o.pos
	var px: float = g.PX
	var k: float = clampf((g.t - t0) / 0.3, 0.0, 1.0)
	if o.s_t[2] <= 0.0:
		return
	for j in 3:
		var side: float = float(j - 1)
		var root: Vector2 = p + Vector2(side * 12.0, -6.0)
		var ln: float = (52.0 + 14.0 * (1.0 - absf(side))) * k
		var sway: float = sin(g.t * 3.0 + j * 1.9) * 3.0
		var n: int = maxi(4, int(ln / px))
		for i in n:
			var u: float = float(i) / float(n)
			var bend: float = side * 10.0 * u + sway * u * u + side * 14.0 * pow(u, 3.0)   # 往外翘、顶端带钩
			var q: Vector2 = root + Vector2(bend, -ln * u)
			var hk: float = maxf(0.0, (u - 0.75) / 0.25)
			q += Vector2(-side * 8.0 * hk * hk if side != 0.0 else sway * hk, hk * 4.0)
			var wdt: int = 2 if u < 0.6 else 1
			var al: float = 0.9 - 0.5 * u
			for z in range(-wdt, wdt + 1):
				_P(cv, q + Vector2(float(z) * px, 0), _fade(WH if absf(z) < wdt else CY, al))
		var tip: Vector2 = root + Vector2(side * 24.0 + sway, -ln)
		if fmod(g.t * 2.0 + j * 0.37, 1.0) < 0.3:
			_P(cv, tip + Vector2(0, -px * 2.0), _fade(WH, 0.9))
	for m in 6:   # 霜焰里往上冒的雪粒
		var ph: float = fmod(g.t * 0.9 + _h(float(m) * 3.3), 1.0)
		var q2: Vector2 = p + Vector2((_h(float(m) * 7.1) - 0.5) * 34.0, -4.0 - ph * 70.0)
		_P(cv, q2, _fade(WH if m % 2 == 0 else CY, sin(ph * PI)))


## S3 攻击（原作技能演示 68.2–68.5 秒）：她身边卷起一个白色雪旋涡（5 条往外螺旋的宽雪带，抖点羽化），带着金色菱片一起转，
## 0.5 秒内从身边扩到攻击范围，雪带外沿一排锯齿冰刺，扩到头后散成雪粉淡掉
func _whirl(cv, it: Dictionary) -> void:
	var age: float = g.t - float(it.t0)
	var k: float = clampf(age / 0.5, 0.0, 1.0)
	var ke: float = 1.0 - (1.0 - k) * (1.0 - k)
	var p: Vector2 = it.p + Vector2(0, -10)
	var R: float = float(it.r)
	var sd: float = float(it.sd)
	var dirs: float = float(it.dir)
	var px: float = g.PX
	var al: float = 1.0 - maxf(0.0, k - 0.55) / 0.45
	if al <= 0.0:
		return
	var rmax: float = lerpf(40.0, R, ke)
	var rot: float = dirs * (1.2 + 2.6 * ke)   # 旋涡越扩越转
	var fr: float = floor(g.t * 15.0)
	for c in 5:
		var hc: float = _h(sd * 2.7 + float(c) * 1.31)
		var a0: float = TAU * (float(c) + 0.3 * (hc - 0.5)) / 5.0 + sd * 6.0 + rot
		var n: int = int(rmax / px)
		for i in n:
			var u: float = float(i) / float(n)   # 0 里 → 1 外
			var r: float = rmax * (0.18 + 0.82 * u)
			var a: float = a0 + dirs * u * 2.2   # 螺旋：越往外转得越多
			var q: Vector2 = p + Vector2(cos(a) * r, sin(a) * r * 0.62)
			var nrm: Vector2 = Vector2(cos(a), sin(a) * 0.62).normalized()
			var w: int = int((5.0 + 20.0 * sin(u * PI) * (0.7 + 0.6 * hc)) / px)   # 雪带中段最宽（原作是一片片宽雪幕）
			for z in range(-w, w + 1):
				var e: float = absf(float(z)) / float(maxi(1, w))
				if _h(float(i) * 0.37 + float(z) * 1.91 + float(c) * 7.3 + fr * 0.13) > (1.0 - e * 0.85):
					continue   # 羽化：越靠两边越稀
				_P(cv, q + nrm * float(z) * px, _fade(WH if e < 0.5 else CY, al * (0.55 + 0.45 * u)))
			if u > 0.5 and _h(sd * 5.0 + float(i) * 0.7 + float(c) * 13.0) < 0.08:   # 外沿零星锯齿冰刺（稀、长短不一，不排成梳齿）
				var tl: float = (8.0 + 12.0 * _h(sd * 9.0 + i + c * 31.0)) * u
				var b0: Vector2 = q + nrm * float(w) * px
				var tg: Vector2 = Vector2(-nrm.y, nrm.x) * dirs
				_poly(cv, PackedVector2Array([b0 - tg * 3.0, b0 + nrm * tl + tg * tl * 0.4, b0 + tg * 3.0]), _fade(WH, al))
		# 金色菱片：每条雪带上一片，跟着转
		var gq_r: float = rmax * (0.55 + 0.3 * hc)
		var ga: float = a0 + dirs * 1.3
		var gq: Vector2 = p + Vector2(cos(ga) * gq_r, sin(ga) * gq_r * 0.62)
		_poly(cv, PackedVector2Array([gq + Vector2(0, -9), gq + Vector2(6, 0), gq + Vector2(0, 9), gq + Vector2(-6, 0)]), _fade(BE2, al))   # 金菱片（大一号）
		_poly(cv, PackedVector2Array([gq + Vector2(0, -4), gq + Vector2(3, 0), gq + Vector2(0, 4), gq + Vector2(-3, 0)]), _fade(LT, al))


## S3 攻击时地面：攻击范围里浮出一片深蓝互扣结纹（原作 skill_03_range），0.15 秒浮出、0.6 秒起淡掉；按格错开不排成整齐网格
func _whirl_floor(cv, it: Dictionary) -> void:
	var age: float = g.t - float(it.t0)
	var al: float = clampf(age / 0.15, 0.0, 1.0) * (1.0 - clampf((age - 0.35) / 0.35, 0.0, 1.0))
	if al <= 0.0:
		return
	var p: Vector2 = it.p
	var R: float = float(it.r)
	var sd: float = float(it.sd)
	for j in 12:
		var a: float = TAU * _h(sd * 31.0 + j * 1.7)
		var d: float = sqrt(_h(sd * 37.0 + j * 2.3)) * R * 0.9
		var c: Vector2 = p + Vector2(cos(a) * d, sin(a) * d * 0.62)
		var ks: float = 16.0 + 8.0 * _h(sd * 41.0 + j)
		_knot(cv, c, ks, _fade(NV.lerp(SA, 0.35), al * 0.55))


## S3 期间：一圈谢拉格菱形吊饰（原作 skill_03_start_01）挂在她身边，逐个从上方垂下、落定后轻晃
func _pendants(cv, o, t0: float) -> void:
	var p: Vector2 = o.pos
	var px: float = g.PX
	var n := 8
	for i in n:
		var a: float = TAU * (float(i) + 0.3) / float(n) + 0.25
		var foot: Vector2 = p + Vector2(cos(a) * 112.0, sin(a) * 54.0)
		var dt: float = g.t - t0 - 0.05 * float(i)
		if dt < 0.0:
			continue
		var k: float = clampf(dt / 0.35, 0.0, 1.0)
		var drop: float = (1.0 - k) * (1.0 - k) * 90.0 - (sin(k * PI) * 3.0 if k > 0.7 else 0.0)
		var sway: float = sin(g.t * 1.6 + float(i) * 1.3) * 2.0 * k
		var q: Vector2 = foot + Vector2(sway, -58.0 - drop)
		var al: float = clampf(dt / 0.12, 0.0, 1.0)
		if o.s_t[2] <= 0.0:
			al *= clampf(1.0 - (g.t - t0 - 1.0), 0.0, 1.0)
		# 吊线：往上 20 格渐淡
		for j in 10:
			_P(cv, q + Vector2(-sway * 0.1 * j, -16.0 - float(j) * px), _fade(IC, al * (0.5 - 0.045 * j)))
		var top: Vector2 = q + Vector2(0, -14)
		var rt: Vector2 = q + Vector2(8, 0)
		var bt: Vector2 = q + Vector2(0, 14)
		var lf: Vector2 = q + Vector2(-8, 0)
		_L(cv, top, rt, _fade(WH, al), 2)
		_L(cv, rt, bt, _fade(SA, al), 2)
		_L(cv, bt, lf, _fade(IC, al), 2)
		_L(cv, lf, top, _fade(WH, al), 2)
		_L(cv, q + Vector2(0, -7), q + Vector2(4, 0), _fade(BE2, al))   # 内菱：金
		_L(cv, q + Vector2(4, 0), q + Vector2(0, 7), _fade(BE, al))
		_L(cv, q + Vector2(0, 7), q + Vector2(-4, 0), _fade(BE, al))
		_L(cv, q + Vector2(-4, 0), q + Vector2(0, -7), _fade(BE2, al))
		_P(cv, bt + Vector2(0, px), _fade(BE2, al))   # 坠尖


# ================================================================ 天赋免死「圣山的祝福」（原作 revive：冰晶柱包住本体 → 冰片飞散）

func _shell(cv, it: Dictionary) -> void:
	var age: float = g.t - float(it.t0)
	var dur: float = float(it.dur)
	var p: Vector2 = g.ppos
	var sd: float = float(it.sd)
	var px: float = g.PX
	var W := 26.0
	var H := 74.0
	var pts := PackedVector2Array([p + Vector2(-W, 4), p + Vector2(-W - 4, -H * 0.55), p + Vector2(-W * 0.4, -H), p + Vector2(W * 0.5, -H - 6),
		p + Vector2(W + 3, -H * 0.5), p + Vector2(W, 4)])
	if age < dur:
		var grow: float = clampf(age / ICE_GROW, 0.0, 1.0)
		if grow < 1.0:   # 冰从脚下往上包
			for i in pts.size():
				pts[i] = Vector2(pts[i].x, p.y + (pts[i].y - p.y) * grow)
		# 内部只抖动低透明（≤ 0.25），亮度靠边与照地光
		var y0: float = minf(pts[2].y, pts[3].y)
		var yy: float = p.y - px
		while yy > y0:
			var xx: float = p.x - W
			while xx < p.x + W:
				var ix: int = int(xx / px)
				var iy: int = int(yy / px)
				if (ix + iy) % 3 == 0:
					_P(cv, Vector2(xx, yy), Color(IC.r, IC.g, IC.b, 0.22))
				xx += px
			yy -= px * 2.0
		_outline(cv, pts, WH, 2)
		_L(cv, pts[2], p + Vector2(-4, -H * 0.35), IC)   # 两道棱
		_L(cv, pts[3], p + Vector2(6, -H * 0.3), IC)
		_L(cv, p + Vector2(-4, -H * 0.35), p + Vector2(6, -H * 0.3), SA)
		for j in 3:   # 零星暗铜小十字（原作 revive 的暗金点）
			var ph: float = fmod(g.t * 1.3 + _h(sd * 3.0 + j), 1.0)
			var q: Vector2 = p + Vector2((_h(sd * 5.0 + j) - 0.5) * W * 1.4, -12.0 - H * 0.8 * _h(sd * 7.0 + j))
			if ph < 0.5:
				_P(cv, q, BE2)
				_P(cv, q + Vector2(px, 0), BE)
				_P(cv, q - Vector2(px, 0), BE)
				_P(cv, q + Vector2(0, px), BE)
				_P(cv, q - Vector2(0, px), BE)
		if dur - age < 0.3 and int(floor(g.t * 15.0)) % 2 == 0:   # 快碎：裂缝一闪
			_L(cv, p + Vector2(-W * 0.6, -H * 0.2), p + Vector2(4, -H * 0.55), WH, 1)
			_L(cv, p + Vector2(4, -H * 0.55), p + Vector2(W * 0.5, -H * 0.8), WH, 1)
		return
	# 碎开：8 片扁冰片往外炸（缓出 + 少量重力）
	var k: float = clampf((age - dur) / 0.6, 0.0, 1.0)
	var ke: float = 1.0 - (1.0 - k) * (1.0 - k)
	for j in 8:
		var a: float = TAU * (float(j) + 0.5 * (_h(sd * 9.0 + j) - 0.5)) / 8.0
		var q2: Vector2 = p + Vector2(0, -H * 0.45) + Vector2.from_angle(a) * (10.0 + 90.0 * ke) + Vector2(0, 30.0 * k * k)
		var s: float = (7.0 + 5.0 * _h(sd + j)) * (1.0 - 0.3 * k)
		var rot: float = a + k * 4.0 * (_h(sd * 2.0 + j) - 0.5)
		var d1: Vector2 = Vector2.from_angle(rot) * s
		var d2: Vector2 = Vector2.from_angle(rot + PI * 0.5) * s * 0.45
		_poly(cv, PackedVector2Array([q2 - d1, q2 - d2, q2 + d1, q2 + d2]), _fade(IC.lerp(NV, k), 1.0 - k * 0.7))
		_L(cv, q2 - d1, q2 - d2, _fade(WH, 1.0 - k), 1)


# ================================================================ 终结技「千分之一的心」（run/ult_sb.gd 发事件；docs/403 §9.7 方向 A「祈愿化雪」）
## 取模组故事：众人为她祈祷、雪水落在她鼻尖。摇铃 → 范围里由内向外升起点点暖光（祈愿）→ 暖光慢慢飘到她胸前、聚成一团 →
## 冲击帧（剪影 = 满天大雪静止）→ 暖光化成大雪落回各自升起的地方，落地一团雪 → 敌人慢慢结冰（ult_sb 1.5 秒发冻结）。不用碎裂 / 碎片放射。

const ULT_PRAY0 := 0.3
const ULT_PRAY1 := 1.1
const ULT_CLIMAX := 1.2
const ULT_FALL := 0.45   # 雪从冲击帧起落多久


func _ult_go(o, d: Dictionary) -> void:
	var c: Vector2 = d.c
	var R: float = float(d.R)
	var sd: float = _h(g.t * 3.1 + c.x * 0.013)
	var lights: Array = []
	for i in 64:
		var u: float = sqrt(_h(sd * 17.0 + float(i) * 1.618))
		var a: float = TAU * _h(sd * 29.0 + float(i) * 2.399)
		var at: Vector2 = c + Vector2(cos(a) * R * 0.95 * u, sin(a) * R * 0.95 * u * 0.62)
		lights.append({"p": at, "u": u, "w": _h(sd * 37.0 + i), "s": 3 + int(3.0 * _h(sd * 43.0 + i)), "fa": TAU * _h(sd * 47.0 + i)})
	_ult[str(o.id)] = {"c": c, "R": R, "t0": g.t, "lights": lights, "ts": -1.0, "sd": sd}


func _ult_t(u: Dictionary) -> float:
	return g.t - float(u.t0)


## 落雪的时钟：从冲击帧第一拍（draw_hf 记下）起算；冲击帧没画（减少动态 / 关冲击帧）时按 1.2 秒事件后 0.1 游戏秒起
func _fly_age(u: Dictionary) -> float:
	var f0: float = float(u.get("fly", -1.0))
	if f0 < 0.0:
		var ts: float = float(u.get("ts", -1.0))
		if ts < 0.0 or g.t - ts < 0.1:
			return 0.0
		f0 = ts + 0.1
		u["fly"] = f0
	return maxf(0.0, g.t - f0)


## 喷泉最高点：往这片雪要落的方向走一半、再抬高（雪片朝四面八方喷开，不挤在头顶）
func _fountain_top(u: Dictionary, L: Dictionary) -> Vector2:
	var ch: Vector2 = _chest(u)
	return ch.lerp(L.p as Vector2, 0.55) + Vector2(0, -110.0 - 60.0 * float(L.w))


func _chest(u: Dictionary) -> Vector2:
	return u.c + Vector2(0, -40)


## 一颗暖光此刻的位置：升起（按离中心远近错开出现，往上飘 10 格）→ 慢慢飘向胸前（带一点绕转，不走直线）
func _light_pos(u: Dictionary, L: Dictionary, t: float) -> Vector2:
	var t_on: float = ULT_PRAY0 + (ULT_PRAY1 - ULT_PRAY0) * 0.55 * float(L.u)
	var rise: float = clampf((t - t_on) / 0.3, 0.0, 1.0)
	var at: Vector2 = (L.p as Vector2) + Vector2(0, -10.0 * rise - 4.0 * sin(t * 3.0 + float(L.w) * 9.0))
	var g0: float = t_on + 0.35
	if t < g0:
		return at
	var k: float = clampf((t - g0) / maxf(0.1, ULT_CLIMAX - 0.05 - g0), 0.0, 1.0)
	var ke: float = k * k * (3.0 - 2.0 * k)
	var ch: Vector2 = _chest(u)
	var sw: Vector2 = (at - ch).orthogonal().normalized() * 26.0 * sin(ke * PI) * (float(L.w) - 0.5)
	return at.lerp(ch, ke) + sw


func _ult_floor(cv, u: Dictionary) -> void:
	var t: float = _ult_t(u)
	var fa: float = _fly_age(u)
	if t < ULT_CLIMAX or fa <= 0.0:
		return
	var px: float = g.PX
	for L in u.lights:   # 雪落地：一团白雪点，慢慢淡成积雪（积雪本体由玩法 1.5 秒铺满）
		var land: float = fa - ULT_FALL * (0.6 + 0.4 * float(L.w))
		if land < 0.0 or land > 0.7:
			continue
		var al: float = 1.0 - land / 0.7
		var q: Vector2 = L.p
		for j in 5:
			var o2 := Vector2((_h(float(L.w) * 9.0 + j) - 0.5) * 8.0, (_h(float(L.w) * 13.0 + j) - 0.5) * 4.0)
			_P(cv, q + o2, _fade(WH, al))
		_P(cv, q + Vector2(-px, 0), _fade(IC, al))


func _ult_over(cv, u: Dictionary) -> void:
	var t: float = _ult_t(u)
	var px: float = g.PX
	if t < 0.35:   # 摇铃
		var p: Vector2 = u.c + Vector2(0, -74)
		_bell_icon(cv, p, BE2 if int(floor(g.t * 15.0)) % 2 == 0 else BE)
		_star4(cv, p + Vector2(0, -8), 4 if t < 0.15 else 3, WH, IC)
	if t < ULT_CLIMAX + 0.02:   # 祈愿的暖光
		for L in u.lights:
			var t_on: float = ULT_PRAY0 + (ULT_PRAY1 - ULT_PRAY0) * 0.55 * float(L.u)
			if t < t_on:
				continue
			var q: Vector2 = _light_pos(u, L, t)
			var q1: Vector2 = _light_pos(u, L, t - 0.05)
			var q2: Vector2 = _light_pos(u, L, t - 0.1)
			var al: float = clampf((t - t_on) / 0.15, 0.0, 1.0)
			_P(cv, q2, _fade(BE, al * 0.4))   # 身后两粒余光
			_P(cv, q1, _fade(BE2, al * 0.7))
			var rise_k: float = clampf((t - t_on) / 0.3, 0.0, 1.0)
			if rise_k < 1.0:   # 升起时拖一截短光柱
				for z in range(1, 6):
					_P(cv, q + Vector2(0, float(z) * px * 1.5 * (1.0 - rise_k) + float(z) * px * 0.3), _fade(BE2, al * (0.6 - 0.1 * z)))
			for o3 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, -1), Vector2(1, -1)]:   # 暖芯 + 一圈暗铜光晕（雪地上也看得见）
				_P(cv, q + o3 * px, _fade(LT, al))
			for o4 in [Vector2(-1, 0), Vector2(2, 0), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(2, 1), Vector2(0, 2), Vector2(1, 2)]:
				_P(cv, q + o4 * px, _fade(BE2, al * 0.75))
		var gk: float = clampf((t - 0.7) / (ULT_CLIMAX - 0.7), 0.0, 1.0)   # 胸前聚成一团暖光（越聚越大，最后一拍抖）
		if gk > 0.0:
			var ch: Vector2 = _chest(u) + (Vector2(px * (1 if int(g.t * 30.0) % 2 == 0 else -1), 0) if gk > 0.85 else Vector2.ZERO)
			var rr: int = 1 + int(6.0 * gk)
			for yy in range(-rr, rr + 1):
				for xx in range(-rr, rr + 1):
					if xx * xx + yy * yy <= rr * rr:
						_P(cv, ch + Vector2(xx, yy) * px, BE2 if xx * xx + yy * yy < (rr - 1) * (rr - 1) else BE)
			_P(cv, ch, LT)
		return
	var fa: float = _fly_age(u)
	var ch2: Vector2 = _chest(u)
	for L in u.lights:   # 胸前那团光往上喷出雪片（喷泉，0.25 秒），再化成大雪落回各自升起的地方
		var up: float = 0.25
		var dur: float = up + ULT_FALL * (0.7 + 0.5 * float(L.w))
		if fa >= dur:
			continue
		var q: Vector2
		if fa < up:
			var ku: float = fa / up
			var kue: float = 1.0 - (1.0 - ku) * (1.0 - ku)
			q = ch2.lerp(_fountain_top(u, L), kue)
		else:
			var kd: float = (fa - up) / (dur - up)
			var top: Vector2 = _fountain_top(u, L)
			var land: Vector2 = L.p
			q = top.lerp(land, kd * kd) + Vector2(sin(fa * 6.0 + float(L.w) * 7.0) * 4.0, -40.0 * sin(kd * PI) * (1.0 - kd))
		_flake(cv, q, int(L.s), float(L.w), 1.0)
	if fa < 0.9:   # 暴雪：整片大颗雪斜着砸下来（0.9 秒），越往后越稀
		for j in 90:
			var hx: float = _h(float(u.sd) * 61.0 + j)
			var ph2: float = fmod(fa * 1.6 + _h(float(u.sd) * 67.0 + j), 1.0)
			var q4: Vector2 = u.c + Vector2((hx - 0.5) * 2.2 * float(u.R) - ph2 * 60.0, -float(u.R) * 0.7 + ph2 * float(u.R) * 1.2)
			var al4: float = minf(1.0, 1.4 * (1.0 - fa / 0.9) * sin(ph2 * PI))
			_P(cv, q4, _fade(WH, al4))
			_P(cv, q4 + Vector2(px, -px), _fade(CY, al4 * 0.7))
			if j % 5 == 0:
				_P(cv, q4 + Vector2(-px, px), _fade(WH, al4 * 0.8))
	if fa < 1.2:   # 整片细雪：从上往下飘
		for j in 36:
			var hx: float = _h(float(u.sd) * 51.0 + j)
			var ph: float = fmod(fa * 0.8 + _h(float(u.sd) * 57.0 + j), 1.0)
			var q3: Vector2 = u.c + Vector2((hx - 0.5) * 2.0 * float(u.R), -float(u.R) * 0.5 + ph * float(u.R) * 0.9)
			_P(cv, q3, _fade(WH if j % 3 else IC, (1.0 - fa / 1.2) * sin(ph * PI)))


## 一片大雪：不规则的一小团（2–4 格），白芯 + 浅蓝边，不画规整六角星
func _flake(cv, q: Vector2, s: int, w: float, al: float) -> void:
	var px: float = g.PX
	for yy in range(-s / 2, s / 2 + 1):
		for xx in range(-s / 2, s / 2 + 1):
			if absf(xx) + absf(yy) > s / 2 + int(_h(w * 7.0 + xx * 3 + yy) * 1.5):
				continue
			var edge: bool = absf(xx) + absf(yy) >= s / 2
			_P(cv, q + Vector2(xx, yy) * px, _fade(IC if edge else WH, al))


## 冲击帧（ult_draw._draw_hit_frame 转来）：剪影 = 满天大雪静止（每片雪在半空的位置）+ 胸前那团光
func draw_hf(_uv, w, col: Color) -> void:
	for oid in _ult:
		var u: Dictionary = _ult[oid]
		if float(u.get("fly", -1.0)) < 0.0:
			u["fly"] = g.t   # 雪从冲击帧这一拍起开始落
		_hfc = col
		var ch: Vector2 = _chest(u)
		for L in u.lights:   # 剪影：雪片刚从胸前喷出、悬在半空的那一瞬
			var q: Vector2 = ch.lerp(_fountain_top(u, L), 0.3 + 0.25 * float(L.w))
			_flake(w, q, int(L.s) + 1, float(L.w), 1.0)
		for yy in range(-6, 7):
			for xx in range(-6, 7):
				if xx * xx + yy * yy <= 36:
					_P(w, ch + Vector2(xx, yy) * g.PX, col)
		_hfc = null

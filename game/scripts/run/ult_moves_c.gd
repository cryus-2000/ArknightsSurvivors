## 终结技 第三组（塞雷娅 / 铃兰 / 逻各斯 / 星熊 / 推进之王 / 艾丽妮 / 拉普兰德 / 流明）（docs/198 §4.13–4.20，用户 10-29「20 个干员的都做好、先用粒子特效」）。接口同 run/ult_moves.gd：
## handles(id) 本文件管哪些人；aim_kind / aim_r 瞄准；start(u, o, aim, dir) 返回动作字典（ult_moves 会写入 a.k / a.o / a.t）；step(u, a, dt) true = 结束。
## 约定同 ult_moves：伤害一律走 u.hit（按目标生命定的预算，frac = 这段占预算的比例，各段合计 ≈ 1）；每段各记一张已命中表（e.id），同一敌人同一段只打一次；
## 带 cap 的动作（连携终结技通用版包进来时）每名敌人合计不超过 cap。冲击帧落在主打击那一下：之前的铺垫段标 pre。
## 外缘衰减带：圆形按面积口径取外圈 15%（核心半径 = R × ult/c_core 0.92 ≈ √0.85），带形 / 矩形按宽度取两侧各 15%（核心半宽 × ult/c_band_core 0.85）。
## 10-30 对齐 §3.4：以自身为圆心的（星熊 / 流明；塞雷娅、拉普兰德后来改成朝前打）R = 502（罩住 500 处的精英），核心系数各自 ult/<前缀>_core 0.872（核心 ≈ 438）：
## 均匀场景小怪 47.5%、聚怪 76.7%；核心再大均匀场景到 50.8% 但聚怪 80% 以上，核心 ≤ 436 聚怪 75% 但均匀只剩 44.2%（测试台网格的台阶，两头不能同时满足）。
## 画面：各人写在 run/ult_op/<id>.gd（pixfx 大贴图 + 程序图形）；不画通用圆（动作字典都带 no_ring，冲击环各自画）。不抽随机数，散布按序号 / 坐标哈希算。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const PF = preload("res://scripts/run/ult_pixfx.gd")   # pixfx 大贴图画法（docs/199 §7.8）
const FC = preload("res://scripts/run/ult_fx_c.gd")   # 斩痕画法（铃兰用）
const IDS: Array = ["saria", "suzuran", "logos", "hoshiguma", "siege", "irene", "lappland", "lumen"]
const DIR_OPS: Array = ["saria", "suzuran", "logos", "lappland"]   # 用户 10-30 / 10-31：塞雷娅改朝前打、拉普兰德改往前乱砍；艾丽妮「宣判」绕身一圈，不瞄
const POINT_OPS: Array = ["siege"]

const COL_AMBER := Color(1.0, 0.72, 0.3)
## 流明的配色（11-05 用户「流明能不能只是在原本的改个颜色？」）：形状、画法（含棋盘格半透明）、节奏、体量、音效不动，原来的暖黄 / 金换成普攻 / 技能定稿的钢蓝白（house.js OP.lumen），
## 两张帧条用 tools/ult_lumen_recolor.py 出的 *_lm 版（灯芯一点灯火橙）
const LU_S_MAIN := Color("#7fb2d6")   # 外层 / 光芒
const LU_S_HI := Color("#c4e0f2")     # 内芯 / 光圈
const LU_S_DEEP := Color("#4285ad")   # 余辉铺底
const COL_ROCK := Color(0.62, 0.48, 0.3)


static func handles(id: String) -> bool:
	return id in IDS


static func aim_kind(id: String) -> String:
	if id in DIR_OPS:
		return "dir"
	if id in POINT_OPS:
		return "point"
	return "none"


static func aim_r(id: String) -> float:
	match id:
		"saria":
			return Bal.v("ult/sa_r", 502.0) * Bal.v("ult/sa_len_k", 1.70)
		"siege":
			return Bal.v("ult/sg_r", 540.0)
		"irene":
			return Bal.v("ult/ir_verdict_r", 550.0)
		"lappland":
			return Bal.v("ult/la_fr", 860.0)
	return 460.0


static func start(u, o, aim: Vector2, dir: Vector2) -> Dictionary:
	if o == null or o.pos == Vector2.INF:
		return {}
	var d: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	var a: Dictionary = {}
	var id := str(o.id)
	match id:
		"saria":
			a = _OP("saria")._sa_start(u, o, d)
		"suzuran":
			a = _OP("suzuran")._su_start(u, o, d)
		"logos":
			a = _OP("logos")._lo_start(u, o, d)
		"hoshiguma":
			a = _OP("hoshiguma")._ho_start(u, o)
		"siege":
			a = _OP("siege")._sg_start(u, o, aim, d)
		"irene":
			a = _OP("irene")._irv_start(u, o)
		"lappland":
			a = _OP("lappland")._la_start(u, o, d)
		"lumen":
			a = _OP("lumen")._lu_start(u, o)
	if a.is_empty():
		return {}
	a["id"] = id
	a["no_ring"] = true   # 冲击环各人自己画（框架那道 520 的通用圈不要）
	return a


static func step(u, a: Dictionary, dt: float) -> bool:
	if a.is_empty() or not a.has("id"):
		return true
	var o = a.o
	match str(a.id):
		"saria":
			return _OP("saria")._sa_step(u, a, o)
		"suzuran":
			return _OP("suzuran")._su_step(u, a, o)
		"logos":
			return _OP("logos")._lo_step(u, a, o)
		"hoshiguma":
			return _OP("hoshiguma")._ho_step(u, a, o)
		"siege":
			return _OP("siege")._sg_step(u, a, o)
		"irene":
			return _OP("irene")._irv_step(u, a, o)
		"lappland":
			return _OP("lappland")._la_step(u, a, o)
		"lumen":
			return _OP("lumen")._lu_step(u, a, o, dt)
	return true


# ================================================================ 公用


## 一段伤害：带 cap 的动作（连携终结技）每名敌人合计不超过 cap（同 ult_moves._hit）
static func _hit(u, a: Dictionary, o, e: Dictionary, frac: float, opt: Dictionary = {}) -> float:
	if a.has("cap"):
		var k: int = int(e.id)
		var done: float = float(a.fr.get(k, 0.0))
		frac = minf(frac, float(a.cap) - done)
		if frac <= 0.0001:
			return 0.0
		a.fr[k] = done + frac
	return u.hit(o, e, frac, opt)


## 同一段只打一次：seg 已命中表
static func _once(u, a: Dictionary, o, seg: Dictionary, e: Dictionary, frac: float, opt: Dictionary) -> bool:
	if seg.has(int(e.id)):
		return false
	seg[int(e.id)] = true
	_hit(u, a, o, e, frac, opt)
	return true


static func _core() -> float:
	return Bal.v("ult/c_core", 0.92)


static func _band_core() -> float:
	return Bal.v("ult/c_band_core", 0.85)


static func _route(o) -> String:
	var r = o.get("route")
	return str(r) if r != null else ""


## 击退距离 → 冲量（敌人 kb 每秒衰减 900）
static func _kb_v(dist: float) -> float:
	return sqrt(1800.0 * maxf(0.0, dist))


static func _minion(e: Dictionary) -> bool:
	return not (e.elite or e.boss or e.get("part", false))


## 局部坐标（x = 沿 d 向前，y = 侧向）
static func _loc(p: Vector2, org: Vector2, d: Vector2) -> Vector2:
	var r: Vector2 = p - org
	return Vector2(r.dot(d), r.dot(d.orthogonal()))


static func _w(org: Vector2, d: Vector2, x: float, y: float) -> Vector2:
	return org + d * x + d.orthogonal() * y


## 带 / 矩形：沿 d 从 x0 到 x1、两侧半宽 hw 内（敌人半径算一半）
static func _in_rect(u, org: Vector2, d: Vector2, x0: float, x1: float, hw: float) -> Array:
	var out: Array = []
	for e in u.g.enemies:
		if e.dead or e.get("friendly", false):
			continue
		var l: Vector2 = _loc(e.pos, org, d)
		var er: float = float(e.get("r", 10.0)) * 0.5
		if l.x >= x0 - er and l.x <= x1 + er and absf(l.y) <= hw + er:
			out.append(e)
	return out


## 扇形：朝 ang、半角 half、半径 r
static func _in_sector(u, c: Vector2, r: float, ang: float, half: float) -> Array:
	var out: Array = []
	for e in u.in_circle(c, r):
		var dv: Vector2 = e.pos - c
		if dv.length() < 30.0 or absf(angle_difference(ang, dv.angle())) <= half:
			out.append(e)
	return out


## 队长本人位移（期间无敌，同乌尔比安冲锋）
static func _lead_move(u, o, p: Vector2) -> void:
	var g = u.g
	g.ppos = p
	o.pos = p
	g.invuln = maxf(g.invuln, 0.15)
	g.invuln_move_until = g.t + 0.15


static func _lead_land(u, o) -> void:
	var g = u.g
	if g.get("map") != null and g.map.has_method("push_out"):
		g.ppos = g.map.push_out(g.ppos, 12.0)
		o.pos = g.ppos


static func _ring(u, c: Vector2, r: float, r1: float, col: Color, life: float, w := 6.0, delay := 0.0) -> void:
	u.shape({"kind": "ring", "c": c, "r": r, "r1": r1, "w": w, "col": col, "life": life, "delay": delay})


## 浮空高度推进：air = [{e, t0, dur, h}]（画面抬高；落地清零）
static func _air_tick(u, a: Dictionary) -> void:
	var t: float = a.t
	for ar in a.air:
		var e: Dictionary = ar.e
		if e.dead or ar.get("down", false):
			continue
		var k: float = (t - float(ar.t0)) / maxf(0.01, float(ar.dur))
		if k >= 1.0:
			ar["down"] = true
			u.g.enemies_sys.set_air(e, 0.0)
		else:
			u.g.enemies_sys.set_air(e, sin(clampf(k, 0.0, 1.0) * PI) * float(ar.h), true)


static func _air_end(u, a: Dictionary) -> void:
	for ar in a.get("air", []):
		if not ar.e.dead and not ar.get("down", false):
			u.g.enemies_sys.set_air(ar.e, 0.0)
			ar["down"] = true


static func _launch(u, a: Dictionary, e: Dictionary, dur: float, h: float) -> void:
	if e.dead or e.boss:
		return
	var du: float = dur * (0.5 if e.elite else 1.0)
	u.g.enemies_sys.add_cc(e, du, -INF, "airborne")
	a.air.append({"e": e, "t0": float(a.t), "dur": du, "h": h})


const A = preload("res://scripts/art.gd")


const IR_SLASH := ["fx_ir_slash1", "fx_ir_slash2", "fx_ir_slash3"]   # 灰冷白长弧斩光（拉普兰德的剑气用）


# ================================================================ docs/415 第 5 步：各人招式按编队运行时读
## 各人文件 run/ult_op/<id>.gd（extends 本文件）。载入页 / 招募卡预读 / 入队经 fx_pxplane.px_warm → ult_ops.warm 先读，这里兜底同步读；跨局经 px_release → ult_ops.release 放掉编队外的
const UltOp = preload("res://scripts/run/ult_ops.gd")
static func _OP(id: String) -> GDScript:
	return UltOp.get_op(id)

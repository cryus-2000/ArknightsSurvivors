## 终结技 第二组（斯卡蒂 / 歌蕾蒂娅 / 安洁莉娜 / 艾雅法拉 / 维什戴尔 / 归溟幽灵鲨 / 水月）（docs/198 §4，用户 10-29「20 个干员的都做好、先用粒子特效」）。接口同 run/ult_moves.gd：
## handles(id) 本文件管哪些人；aim_kind / aim_r 瞄准；start(u, o, aim, dir) 返回动作字典（ult_moves 会写入 a.k / a.o / a.t）；step(u, a, dt) true = 结束。
## 形态（用户 10-29 定）：斯卡蒂 海浪带 / 歌蕾蒂娅 海渊漩涡 / 安洁莉娜 重力奇点（吸起再砸下）/ 艾雅法拉 火柱 + 熔岩落满 / 维什戴尔 地毯式炮击带 /
## 归溟幽灵鲨 环绕巨锯 3 秒（跟着队长走）/ 水月 巨型触手横扫半圆。
## 伤害一律走 u.hit（按目标生命定的预算，§3.3）；每段一张已命中表（e.id），同一敌人同一段只打一次；外缘 15% 宽的衰减带传 edge。
## 铺垫段（漩涡旋转、奇点吸起、熔岩弹预热）标 pre，冲击帧落在主打击那一下。
## 画面：程序占位图形（u.shape）+ 现有帧条（u.strip，game/art/fx）；持续跟着动的图形放 a.fx，每帧改位置、把 age 拨回 0 保持不透明，收尾时统一淡出。
## 范围（§3.2 草案）在实测后略放大了几处（对齐表口径：屏内小怪倒下 40–55%，外缘带打不死普通小怪，见各人注释）。不抽随机数，散布按序号算。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const PF = preload("res://scripts/run/ult_pixfx.gd")
const A = preload("res://scripts/art.gd")   # pixfx 大贴图画法（docs/199 §7.8）
const FC = preload("res://scripts/run/ult_fx_c.gd")   # pixfx 第三组：归溟幽灵鲨 / 水月钻洞与小触手（docs/199 §7.9）
const SDP = preload("res://scripts/run/ult_px_sd.gd")   # 斯卡蒂「斩浪」转平面画面（docs/246 §16，ult/px_plane；只画）
const GLP = preload("res://scripts/run/ult_px_gl.gd")   # 歌蕾蒂娅终结技转平面叠加层（docs/263 §9：配色对齐 + 爆开那一下加强；只画）
const MZP = preload("res://scripts/run/ult_px_mz.gd")   # 水月水母群转平面画面（docs/261 §8；只画）
const ANF = preload("res://scripts/run/ult_an_fine.gd")   # 安洁莉娜终结技精细版（ult/an_fine）
const WDP = preload("res://scripts/run/ult_wd_proto.gd")   # 维什戴尔终结技更华丽（ult/wd_proto，缺省 3 = A + B；docs/353）
const IDS: Array = ["skadi", "gladiia", "angelina", "eyjafjalla", "wisadel", "specter_unchained", "mizuki"]
const DIR_OPS: Array = ["skadi", "wisadel", "mizuki"]
const POINT_OPS: Array = ["gladiia", "angelina", "eyjafjalla"]

const GA := 2.39996   # 黄金角：按序号散布




static func handles(id: String) -> bool:
	return id in IDS


static func aim_kind(id: String) -> String:
	if id in DIR_OPS:
		return "dir"
	if id in POINT_OPS:
		return "point"
	return "none"


## 瞄准指示的半径（选落点：落点圆；不瞄：以自身为中心的圈）
static func aim_r(id: String) -> float:
	match id:
		"gladiia":
			return Bal.v("ult/gl_r", 470.0)
		"angelina":
			return Bal.v("ult/an_r", 520.0)   # 10-30 对齐表 470 → 520（屏内小怪 43.8% → 约 50%，朝上瞄时 350 处精英也罩得到）
		"eyjafjalla":
			return Bal.v("ult/ey_r", 590.0)   # 10-30 对齐表 520 → 590（外缘带打不死普通小怪，屏内小怪 40.4% → 约 50%）
		"specter_unchained":
			return Bal.v("ult/su_r", 505.0)   # 10-30 对齐表 340 → 505（罩住 500 处精英与 420 处 Boss，吸力同时关掉；屏内小怪 44%：再大聚怪档就过 75% 上限）
	return 460.0


static func start(u, o, aim: Vector2, dir: Vector2) -> Dictionary:
	var d: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	var c: Vector2 = aim if aim != Vector2.INF else o.pos + d * 260.0
	var a: Dictionary
	match str(o.id):
		"skadi":
			a = _OP("skadi")._sd_start(u, o, d)
		"gladiia":
			a = _OP("gladiia")._gl_start(u, o, c)
		"angelina":
			a = _OP("angelina")._an_start(u, o, c)
		"eyjafjalla":
			a = _OP("eyjafjalla")._ey_start(u, o, c)
		"wisadel":
			a = _OP("wisadel")._wd_start(u, o, d)
		"specter_unchained":
			a = _OP("specter_unchained")._su_start(u, o)
		"mizuki":
			a = _OP("mizuki")._mz_start(u, o, d)
		_:
			return {}
	a["id"] = str(o.id)
	if not a.has("fx"):
		a["fx"] = []
	return a


static func step(u, a: Dictionary, dt: float) -> bool:
	if a.is_empty():
		return true
	var o = a.o
	var done := true
	match str(a.get("id", "")):
		"skadi":
			done = _OP("skadi")._sd_step(u, a, o)
		"gladiia":
			done = _OP("gladiia")._gl_step(u, a, o, dt)
		"angelina":
			done = _OP("angelina")._an_step(u, a, o)
		"eyjafjalla":
			done = _OP("eyjafjalla")._ey_step(u, a, o)
		"wisadel":
			done = _OP("wisadel")._wd_step(u, a, o)
		"specter_unchained":
			done = _OP("specter_unchained")._su_step(u, a, o, dt)
		"mizuki":
			done = _OP("mizuki")._mz_step(u, a, o)
	if done:
		_fade(u, a, 0.25)
	return done


# ================================================================ 公用


## 一段伤害：连携终结技里（ult_moves._cult_generic_start 给队长动作挂了 cap / fr）每名敌人合计不超过 cap 份预算，同 ult_moves._hit
static func _hit(u, a: Dictionary, o, e: Dictionary, frac: float, opt: Dictionary = {}) -> float:
	if a.has("cap"):
		var k: int = int(e.id)
		var done: float = float(a.fr.get(k, 0.0))
		frac = minf(frac, float(a.cap) - done)
		if frac <= 0.0001:
			return 0.0
		a.fr[k] = done + frac
	return u.hit(o, e, frac, opt)


static func _edge_w() -> float:
	return Bal.v("ult/edge_w", 0.15)


static func _route(o) -> String:
	var r = o.get("route")
	return str(r) if r != null else ""


## 击退距离 → 冲量（敌人 kb 每秒衰减 900）
static func _kb_v(dist: float) -> float:
	return sqrt(1800.0 * maxf(0.0, dist))


## 精英 u.hit 会把冲量减半：要精英也退 dist，就按目标预先翻倍
static func _kb_for(e: Dictionary, dir: Vector2, d_minion: float, d_elite: float) -> Vector2:
	if e.elite or e.get("part", false):
		return dir * _kb_v(d_elite) * 2.0
	return dir * _kb_v(d_minion)


## 持续图形：挂进 a.fx，step 里每帧改位置并 _hold（age 拨回 0，保持不透明）；结束 / 中途被清时统一收
static func _keep(u, a: Dictionary, s: Dictionary) -> Dictionary:
	if not a.has("fx"):
		a["fx"] = []
	u.shape(s)
	a.fx.append(s)
	return s


static func _hold(s: Dictionary) -> void:
	if str(s.kind) != "strip":
		s.age = 0.0


## 收尾：程序图形 t 秒内淡出，帧条直接收
static func _fade(u, a: Dictionary, t: float) -> void:
	if not (a.get("fx") is Array):
		return
	for s in a.fx:
		if str(s.kind) == "strip":
			u.shapes.erase(s)
		else:
			s.age = 0.0
			s.max = t
	a.fx.clear()


static func _ring(u, c: Vector2, r: float, r1: float, col: Color, life: float, w := 6.0, delay := 0.0) -> void:
	u.shape({"kind": "ring", "c": c, "r": r, "r1": r1, "w": w, "col": col, "life": life, "delay": delay})


## 向外飞散的碎点（n 簇，每簇一个 dots 图形带速度）
static func _spray(u, c: Vector2, n: int, r0: float, spd: float, col: Color, life: float, a0 := 0.0, delay := 0.0) -> void:
	for i in n:
		var ang: float = a0 + TAU * float(i) / float(n)
		var dv: Vector2 = Vector2.from_angle(ang)
		u.shape({"kind": "dots", "c": c + dv * r0, "r": 26.0, "n": 6, "col": col, "life": life, "delay": delay, "v": dv * spd})


static var _an_vl: Array = []


const EY_ROCK := "fx_ey_rock"


# ================================================================ docs/415 第 5 步：各人招式按编队运行时读
## 各人文件 run/ult_op/<id>.gd（extends 本文件）。载入页 / 招募卡预读 / 入队经 fx_pxplane.px_warm → ult_ops.warm 先读，这里兜底同步读；跨局经 px_release → ult_ops.release 放掉编队外的
const UltOp = preload("res://scripts/run/ult_ops.gd")
static func _OP(id: String) -> GDScript:
	return UltOp.get_op(id)

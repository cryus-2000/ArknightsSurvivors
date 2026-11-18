## 令转平面（docs/370 v2 水墨版，fx/px_plane = 1）：fx_pxplane.gd 按 id 转来的一节，单独成文件。
## v2（11-18 用户「我想要水墨」）：主形改成原作贴图像素化的水墨件（ln_ 帧条，tools/pxplane_ling_art.py）——浓墨墨团、飞白笔触、弯钩笔势、青色水洗、金色笔圈；
## 实色分层（浓墨 / 中墨 / 淡墨 + 一格青边），不做半透明铺底；程序画的颌弧 / 剑弧 / 弦线也改成墨色为体、青色为边。
## 主形全部运行时程序画（不烤帧条，特效包体 0）：灯火弹、墨溅、头顶小灯、龙出场墨池 + 三种标记、扑咬颌痕、逍遥弦光、鸣瑟弦线与束缚弦环、
## 弦惊剑弧 / 剑气剑影环 / 合龙流光与剑影爆环、龙散去（death 帧条残影 + 回魂光点 + 提灯一闪）、脚下酒意盏、醉卧暖环、连携墨溅。
## 配方与预算见 docs/370 §2（每招元素 ≤ 3：主形 + 质感 + 至多一种点缀）。
## 只画：读玩法状态（o.shots、o.gn.drink、召唤物字典的位置 / 朝向），不往玩法字典里写画面键，不取玩法随机数（变化用 Pxp.Fxr_h 位置哈希）。
## 层：gd 贴地（墨溅、墨池、尾扫、暖环、酒意盏）/ up 立起按脚底 y 排进单位层（颌痕、标记、剑影、小灯、束缚环、残影）/ over 盖在单位上（灯火弹、弦线、光点、流光）。
extends RefCounted

const Pxp = preload("res://scripts/render/fx_pxplane.gd")
const Bal = preload("res://scripts/core/balance.gd")
const VisGrowth = preload("res://scripts/characters/blocks/vis_growth.gd")
const ArtS = preload("res://scripts/art.gd")

# 配色（docs/367 §8）：龙青 + 墨黑蓝 + 提灯暖橙；不用红
const K0 := Color("#0b0e14")    # 浓墨
const K1 := Color("#1c242e")    # 中墨
const K2 := Color("#34414d")    # 淡墨
const GOLD := Color("#ffcf6a")  # 提灯金（原作 S1 / S3 金星）
const INK0 := Color("#0e1620")
const INK1 := Color("#1c2a3a")
const INK2 := Color("#2c4a60")
const TEAL0 := Color("#2a7f99")
const TEAL := Color("#6bdcf2")
const TEAL_HI := Color("#c8f4ff")
const WHITE := Color("#ffffff")
const LAMP := Color("#ffb85c")
const LAMP_HI := Color("#ffe2a8")
const LAMP_DK := Color("#b8642a")

const RT_MAX := 180        # 运行时件总数上限（满了丢最早的）
const LAMP_MAX := 12       # 同屏头顶小灯至多 12 盏
const BIND_MAX := 12       # 同屏束缚弦环至多 12 个
const BITE_BEAT := 4       # 同一拍（1/15 秒）至多 4 处颌痕
const DEATH_STRIP := {"qp": "op_ling_soul1_death", "mo": "op_ling_soul1_death", "dy": "op_ling_soul1_death", "xy": "op_ling_soul2_death", "xy2": "op_ling_soul2_death",
	"xj": "op_ling_soul3_death", "xj2": "op_ling_soul3_death_02"}

var _parent: WeakRef
var r:
	get:
		return _parent.get_ref()
var g
var _rt: Array = []
var _lamps := {}           # 敌人 id → {e, t1}
var _binds := {}           # 敌人 id → {e, t0, t1}
var _flash := {}           # 干员 id → 提灯一闪的时刻
var _beat := {}
var _step_fr := -1


func _init(px) -> void:
	_parent = weakref(px)
	g = px.g


# ================================================================ 小工具

func _sn(p: Vector2) -> Vector2:
	return Pxp._snap(p)


func _px(ci, p: Vector2, c: Color) -> void:
	ci.draw_rect(Rect2(_sn(p), Vector2(g.PX, g.PX)), c)


## w × h 美术像素的实心块（左上角 p）
func _blk(ci, p: Vector2, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(_sn(p), Vector2(w * g.PX, h * g.PX)), c)


func _line(ci, pts: PackedVector2Array, c: Color, w: float) -> void:
	var q := PackedVector2Array()
	for p in pts:
		q.append(_sn(p))
	ci.draw_polyline(q, c, w * g.PX)


## 椭圆弧上的点（y 压扁 0.5，贴地透视）
static func _arc_pts(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


func _glow(p: Vector2, c: Color) -> void:
	if g.optical_on and r._emit_n < Pxp.EMIT_CAP:
		r._emit_n += 1
		g.glow_next.append([_sn(p), g.PX, Color(c, (Bal.v("fx/px_plane_emit", 0.8) * float(g.world.lf_emit_k)))])


func _bt(it: Dictionary) -> int:
	return int(floor((g.t - float(it.t0)) * 15.0))


func _h(p: Vector2, k: int) -> float:
	return Pxp.Fxr_h(int(p.x * 7.0 + p.y * 13.0) + k * 31)


func _beat_n(key: String) -> int:
	var tk: int = int(floor(g.t * 15.0))
	var b: Array = _beat.get(key, [-1, 0])
	if int(b[0]) != tk:
		b = [tk, 0]
	b[1] = int(b[1]) + 1
	_beat[key] = b
	return int(b[1])


func _add(it: Dictionary) -> void:
	if not it.has("t0"):
		it["t0"] = g.t
	if _rt.size() >= RT_MAX:
		_rt.pop_front()
	_rt.append(it)


## 一件水墨帧条（ln_<key>，6 帧）：fps 越低墨留得越久；ly = gd 贴地 / up 立起（按 gy 排）/ over 盖在上面
func _ink(key: String, gp: Vector2, ly: String, fps := 12.0, extra := {}) -> void:
	var it := {"k": "ink", "key": "ln_" + key, "gp": _sn(gp), "ly": ly, "fps": fps, "life": 6.0 / fps, "flip": false}
	it.merge(extra, true)
	_add(it)


func _draw_ink(ci, it: Dictionary) -> void:
	var fi: int = int(floor((g.t - float(it.t0)) * float(it.fps)))
	r._draw_strip(ci, str(it.key), fi, it.gp, bool(it.flip), true)


## 墨团：四种形 + 两种小的，按位置哈希挑（不取随机数）
func _blot_key(p: Vector2, small: bool) -> String:
	return ("blot_s%d" % (int(_h(p, 3) * 2.0) % 2)) if small else ("blot_v%d" % (int(_h(p, 4) * 4.0) % 4))


func _step() -> void:
	var fr: int = Engine.get_process_frames()
	if fr == _step_fr:
		return
	_step_fr = fr
	var now: float = g.t
	_rt = _rt.filter(func(it): return now - float(it.t0) < float(it.life) + 0.02)
	for k in _lamps.keys():
		var L: Dictionary = _lamps[k]
		if now > float(L.t1) or L.e.get("dead", false):
			_lamps.erase(k)
	for k2 in _binds.keys():
		var B: Dictionary = _binds[k2]
		if now > float(B.t1) or B.e.get("dead", false):
			_binds.erase(k2)


## 令的提灯（手里那盏灯）位置
static func _lantern(o) -> Vector2:
	return o.pos + Vector2(float(o.face) * 14.0, -34.0)


func _op(oid: String):
	for o in g.squad.ops:
		if str(o.id) == oid:
			return o
	return null


# ================================================================ 事件

func ev(o, kind: String, d: Dictionary, t: int, R, p: Dictionary) -> void:
	match kind:
		"ang_land":   # 灯影落点（point_aoe 落地，seg_angelina.point_aoe_land 转来）
			var c: Vector2 = d.get("c", o.pos)
			var rr: float = float(d.get("r", 34.0))
			_splash(o, c, rr, t, false)
			R._grains(o, c + Vector2(0, -10), c.y + 2.0, "ink", 2 + t, {"tier": t})
			R._light(o, c + Vector2(0, -8), 70.0 + 20.0 * t, 0.45, 0.12, GOLD)
		"lg_ink":   # 泼墨：同时落在几名敌人身上（各一小团墨溅 + 一道细墨线）
			var c2: Vector2 = d.c
			_splash(o, c2, float(d.get("r", 30.0)), t, true)
			_add({"k": "inkline", "ly": "over", "a": _lantern(o), "b": c2 + Vector2(0, -12), "life": 0.16})
		"lg_lit":   # 精一点灯：敌人头顶挂一盏小灯
			var e: Dictionary = d.e
			if _lamps.size() >= LAMP_MAX and not _lamps.has(int(e.id)):
				return
			_lamps[int(e.id)] = {"e": e, "t1": g.t + float(d.get("dur", 3.0)), "t0": g.t}
		"lg_spawn":
			_spawn(o, d.s, str(d.s.kind), R, p)
		"lg_strike":
			_strike(o, d, t, R, p)
		"lg_end":
			_end(o, d, R, p)
		"lg_drink":   # 酒意 +1：提灯暖橙一闪（光点飞到时才闪，见 _end 的 mote 到达；这里只记账）
			pass
		"lg_ming":   # 鸣瑟：一根弦线 + 被打中的那只身上缠束缚弦环
			var e2: Dictionary = d.e
			var sa: Vector2 = d.a + Vector2(0, float(int(e2.get("id", 0)) % 3 - 1) * 6.0)   # 起点按目标上下错开一格多
			_add({"k": "string", "ly": "over", "a": sa, "e": e2, "b": (e2.pos as Vector2) + Vector2(0, -float(e2.r)), "life": 0.36, "chain": d.get("chain", false)})
			if not e2.get("dead", false) and float(d.get("bind", 0.0)) > 0.0 and not e2.get("boss", false):
				if _binds.size() < BIND_MAX or _binds.has(int(e2.id)):
					_binds[int(e2.id)] = {"e": e2, "t0": g.t, "t1": g.t + minf(1.6, float(d.bind) * (0.5 if e2.get("elite", false) else 1.0))}
			if _beat_n("ming") <= 4:   # 原作 S2 命中：弦打中处炸开浓墨墨团（每拍至多 4 团）
				_ink(_blot_key(e2.pos, bool(d.get("chain", false))), (e2.pos as Vector2) + Vector2(0, -float(e2.r) * 0.8), "over", 8.0, {"flip": _h(e2.pos, 10) > 0.5})
		"lg_merge":   # 宁作吾：每条龙化作一道青光流向弦惊；合成后剑影爆环（第二形态浮现结束时）
			var c3: Vector2 = d.c
			var n: int = 0
			for fp in d.get("from", []):
				_add({"k": "streak", "ly": "over", "a": (fp as Vector2) + Vector2(0, -16), "b": c3 + Vector2(0, -24), "life": 0.42, "t0": g.t + 0.04 * n})
				n += 1
			var big: bool = n >= 1
			_add({"k": "swordring", "ly": "up", "c": c3, "big": big, "life": 0.5, "t0": g.t + (0.62 if big else 0.25)})
			_ink("ring", c3 + Vector2(0, 2), "gd", 9.0)   # 原作 S3 起手：金色笔势圈绕一圈写出，金褪成墨
			_ink(_blot_key(c3, false), c3 + Vector2(-20, -4), "gd", 7.0, {"t0": g.t + 0.3})
			_ink(_blot_key(c3 + Vector2(3, 3), true), c3 + Vector2(22, 0), "gd", 7.0, {"t0": g.t + 0.36, "flip": true})
			R._light(o, c3 + Vector2(0, -20), 200.0 if big else 120.0, 0.7, 0.3, TEAL)
		"lg_burst":   # 浮白「醉卧」：龙散去处一圈暖橙爆环 + 酒坛碎片
			var c4: Vector2 = d.c
			_add({"k": "warm", "ly": "gd", "c": c4, "rr": float(d.get("r", 140.0)), "life": 0.42})
			R._grains(o, c4 + Vector2(0, -18), c4.y + 2.0, "shard", 6, {"tier": 2, "c0": LAMP, "c1": LAMP_DK})
			R._light(o, c4 + Vector2(0, -16), 180.0, 0.7, 0.18, LAMP)
		"lg_link":   # 连携「对影」：技能落点附近一片墨溅，清平从中扑出（召唤本身走 lg_spawn）
			var c5: Vector2 = d.c
			_splash(o, c5, 56.0, 2, false)
			_ink("wash", c5 + Vector2(0, 4), "gd", 9.0)
			for j in 3:
				var a5: float = TAU * float(j) / 3.0 + 0.5
				_ink(_blot_key(c5 + Vector2(j, 0), false), c5 + Vector2(cos(a5) * 30.0, sin(a5) * 14.0 - 8.0), "over", 8.0, {"flip": j == 1, "t0": g.t + 0.04 * j})
			R._grains(o, c5 + Vector2(0, -14), c5.y + 2.0, "ink", 6, {"tier": 2}, Vector2.UP)
			R._light(o, c5 + Vector2(0, -10), 150.0, 0.6, 0.18, TEAL)
		"shape":
			var src: String = str(d.get("src", ""))
			var cc: Vector2 = d.get("c", o.pos)
			var rr2: float = float(d.get("r", 90.0))
			match src:
				"弦惊·剑气":   # 周身剑气：一圈竖立的细剑影，按角度错拍立起再落下
					_add({"k": "aura", "ly": "up", "c": cc, "rr": rr2, "life": 0.36, "rot": fmod(g.t * 1.7, TAU)})
				"清平·摆尾":   # 清平调：贴地青色月牙尾扫一圈
					_add({"k": "tail", "ly": "gd", "c": cc, "rr": rr2, "life": 0.34, "a0": fmod(g.t * 2.3, TAU)})
					R._grains(o, cc + Vector2(0, -8), cc.y + 2.0, "ink", 2, {"tier": t})
		"skill":
			match int(d.get("i", -1)):
				0, 1:   # 提灯一挥唤龙：提灯处一点暖光；S2 另在身前甩出两道弯钩笔势（原作 S2 起手）
					_flash[str(o.id)] = g.t
					R._light(o, _lantern(o), 110.0, 0.55, 0.2, LAMP)
					if int(d.get("i", -1)) == 1:
						var fs: float = float(o.face)
						_ink("swoosh_v0", o.pos + Vector2(fs * 26.0, -34.0), "over", 12.0, {"flip": fs < 0.0})
						_ink("swoosh_v1", o.pos + Vector2(fs * 34.0, -18.0), "over", 10.0, {"flip": fs < 0.0, "t0": g.t + 0.07})
				2:
					_flash[str(o.id)] = g.t
					R._light(o, _lantern(o), 150.0, 0.6, 0.25, TEAL)


## 墨溅（灯影 / 泼墨 / 连携）：中心一闪（青白十字 + 一点暖橙）→ 不规整墨点外溅（深墨块带一格青光高光）→ 一圈断续青色硬边细环；
## E1 墨点更多、环更粗；E2 墨点再多一成半、环端点暖橙点缀
## 灯影落点（原作 S1 / S2 命中：一道横向飞白笔触 + 浓墨墨团 + 金星）：地上一道飞白横笔，身上墨团（精零小团、精一大团、精二大团 + 侧旁小团），
## 落点金星一闪（精二多四粒青光点）
func _splash(o, c: Vector2, rr: float, t: int, small: bool) -> void:
	_ink("stroke_v%d" % (int(_h(c, 1) * 2.0) % 2), c + Vector2(0, 2), "gd", 12.0, {"flip": _h(c, 2) > 0.5})
	var body: Vector2 = c + Vector2(0, -10)
	_ink(_blot_key(c, small or t == 0), body, "over", 9.0, {"flip": _h(c, 5) > 0.5})   # 墨团糊在敌人身上（盖在单位上，原作墨溅也是溅在人身上）
	if t >= 2 and not small:
		_ink(_blot_key(c + Vector2(9, 3), true), body + Vector2((_h(c, 6) - 0.5) * 36.0, -6.0 + _h(c, 7) * 10.0), "over", 8.0)
	_add({"k": "splash", "ly": "over", "c": c, "rr": rr, "t": t, "n": 0, "life": 0.2})


## 龙出场：地面墨池一闪 + 每种龙一种标记（清平盾形青环 / 逍遥两道琴弦光 / 弦惊剑光竖线）；墨龙 = 墨点翻起
func _spawn(o, s: Dictionary, kind: String, R, _p: Dictionary) -> void:
	var c: Vector2 = s.pos
	var big: bool = kind == "xj2"
	if kind != "xj2":   # 出场：脚下一道青色水洗 + 两团小墨点（第二形态由 lg_merge 画金色笔圈）
		_ink("wash", c + Vector2(0, 2), "gd", 10.0, {"flip": _h(c, 8) > 0.5})
		_ink(_blot_key(c, true), c + Vector2(-12, -2), "gd", 9.0)
		_ink(_blot_key(c + Vector2(5, 0), true), c + Vector2(13, 1), "gd", 8.0, {"flip": true})
	match kind:
		"qp", "dy":
			_add({"k": "shield", "ly": "up", "s": s, "c": c, "life": 0.7, "t0": g.t + 0.2})
		"xy", "xy2":
			_add({"k": "harp", "ly": "up", "s": s, "c": c, "life": 0.6, "t0": g.t + 0.15})
		"xj":
			_add({"k": "sword", "ly": "up", "s": s, "c": c, "life": 0.5, "t0": g.t + 0.15})
		"mo":
			R._grains(o, c + Vector2(0, -6), c.y + 2.0, "ink", 4, {"tier": 2}, Vector2.UP)
	if not big:
		R._light(o, c + Vector2(0, -12), 90.0, 0.45, 0.2, TEAL)


## 龙出手：扑咬（清平 / 墨龙 / 对影）= 上下两道颌弧合拢；逍遥 = 一道弦光 + 落点菱形；逍遥游 = 一线鸣弦；弦惊 = 剑弧（第二形态宽、厚、带拖影）
func _strike(o, d: Dictionary, t: int, R, p: Dictionary) -> void:
	var s: Dictionary = d.s
	var kind: String = str(s.kind)
	var es: Array = d.get("es", [])
	var ang: float = float(d.get("ang", 0.0))
	var sp: Vector2 = s.pos
	match kind:
		"qp", "mo", "dy":
			if _beat_n("bite") > BITE_BEAT:
				return
			var at: Vector2 = sp + Vector2(cos(ang), sin(ang) * 0.72) * float(d.get("r", 60.0)) * 0.55
			var e0 = null
			for e in es:
				if not e.get("dead", false):
					e0 = e
					break
			if e0 != null:
				at = (e0.pos as Vector2)
			_add({"k": "bite", "ly": "up", "c": at + Vector2(0, -float(e0.r) * 0.6 if e0 != null else -10.0), "gy": at.y + 1.0, "ink": kind == "mo", "fl": cos(ang) < 0.0, "life": 0.34,
				"big": kind == "dy"})
			if e0 != null and _beat_n("bite_g") <= 2:
				R._grains(o, at + Vector2(0, -8), at.y + 2.0, "ink", 1, {"tier": t})
		"xy":
			var c: Vector2 = d.get("c", sp)
			_add({"k": "bolt", "ly": "over", "a": sp + Vector2(0, -18), "b": c + Vector2(0, -8), "life": 0.3})
		"xy2":
			var L: float = float(d.get("len", 130.0))
			var dv := Vector2.from_angle(ang)
			_add({"k": "lstring", "ly": "over", "a": sp + Vector2(0, -14), "b": sp + Vector2(0, -14) + Vector2(dv.x, dv.y * 0.72) * L, "life": 0.3})
		"xj", "xj2":
			var big: bool = kind == "xj2"
			_add({"k": "arc", "ly": "up", "c": sp + Vector2(0, -14), "gy": sp.y + 2.0, "ang": ang, "rr": float(d.get("r", 70.0)) * (0.92 if big else 0.85),
				"half": float(d.get("half", 1.0)), "big": big, "life": 0.38 if big else 0.3})
			if big:
				var mid: Vector2 = sp + Vector2(cos(ang), sin(ang) * 0.72) * float(d.get("r", 110.0)) * 0.8
				R._grains(o, mid + Vector2(0, -10), mid.y + 2.0, "ink", 3, {"tier": 2}, Vector2.from_angle(ang))
				R._light(o, mid + Vector2(0, -12), 150.0, 0.6, 0.14, TEAL)


## 龙散去：death 帧条残影（原地播完）→ 3–5 粒青色光点弧线飞回令身上 → 提灯暖橙一闪（酒意 +1）；墨龙只散成墨点、不回魂（不触发天赋）；
## 被弦惊吞下（merge）的由 lg_merge 画流光；离队（leave）不画
func _end(o, d: Dictionary, R, _p: Dictionary) -> void:
	var s: Dictionary = d.s
	var why: String = str(d.get("why", ""))
	var kind: String = str(s.kind)
	if why == "leave" or why == "merge":
		return
	_add({"k": "ghost", "ly": "up", "pos": s.pos, "face": float(s.face), "kind": kind, "life": 0.6})
	_ink(_blot_key(s.pos, false), (s.pos as Vector2) + Vector2(0, -6), "gd", 8.0, {"flip": _h(s.pos, 9) > 0.5})   # 龙化墨：散去处一团墨慢慢干掉
	if kind == "mo":
		R._grains(o, (s.pos as Vector2) + Vector2(0, -8), float(s.pos.y) + 2.0, "ink", 3, {"tier": 2})
		return
	if int(o.elite) < 1 or o.pos == Vector2.INF:   # 天赋精一起：精零龙散去只播残影
		return
	var n: int = 4
	for i in n:
		_add({"k": "mote", "ly": "over", "a": (s.pos as Vector2) + Vector2(0, -14), "oid": str(o.id), "i": i, "life": 0.5, "t0": g.t + 0.18 + 0.05 * i,
			"bow": (_h(s.pos, i) - 0.5) * 90.0})
	_flash[str(o.id)] = g.t + 0.62   # 光点到达那一下（_draw_flash 读）


# ================================================================ 绘制：地面层

func draw_floor(o) -> void:
	_step()
	var cv = o.cv
	var id: String = str(o.id)
	for it in _rt:
		if str(it.ly) != "gd" or g.t < float(it.t0):
			continue
		match str(it.k):
			"ink":
				_draw_ink(cv, it)
			"pool":
				_draw_pool(cv, it)
			"tail":
				_draw_tail(cv, it)
			"warm":
				_draw_warm(cv, it)
	if o.pos != Vector2.INF and id == "ling":
		_draw_cups(cv, o)


func _draw_splash(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	if b > 1:
		return
	var c: Vector2 = (it.c as Vector2) + Vector2(0, -10)
	var t: int = int(it.t)
	var L: int = (4 + t) if b == 0 else 2
	for k in range(-L, L + 1):   # 金星：横长竖短（原作提灯金星是横向长芒）
		var cc: Color = LAMP_HI if absi(k) < 2 else GOLD
		_px(cv, c + Vector2(k * g.PX, 0), cc)
		if absi(k) <= L / 2:
			_px(cv, c + Vector2(0, k * g.PX), cc)
	if t >= 2 and b == 0:
		for q in [Vector2(-6, -5), Vector2(6, -4), Vector2(-5, 5), Vector2(7, 4)]:
			_px(cv, c + q * g.PX * 0.5, TEAL_HI)
	if b == 0:
		_glow(c, LAMP_HI)


func _draw_pool(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	var c: Vector2 = it.c
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 1.0)
	var rr: float = float(it.rr) * (0.55 + 0.45 * minf(1.0, float(b + 1) / 3.0)) * (1.0 - 0.35 * maxf(0.0, u - 0.6) / 0.4)
	var al: float = 0.85 if u < 0.6 else 0.85 * (1.0 - (u - 0.6) / 0.4)
	al = ceilf(al * 4.0) / 4.0   # 按四档跳着淡（硬边，不做平滑渐隐）
	var pts := _arc_pts(c, rr, rr * 0.5, 0.0, TAU, 18)
	var q := PackedVector2Array()
	for i in pts.size() - 1:
		var j: float = 1.0 + (_h(c, i) - 0.5) * 0.18   # 墨池边缘不规整
		q.append(_sn(c + (pts[i] - c) * j))
	cv.draw_colored_polygon(q, Color(INK0, al))
	if b <= 6:
		q.append(q[0])
		cv.draw_polyline(q, Color(TEAL if b < 4 else TEAL0, al), g.PX)


func _draw_tail(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	var c: Vector2 = it.c
	var rr: float = float(it.rr) * 0.85
	var a0: float = float(it.a0)
	var sweep: float = clampf(float(b + 1) / 3.0, 0.0, 1.0) * TAU * 0.85
	var al: float = 1.0 if b < 3 else clampf(1.0 - float(b - 3) / 3.0, 0.0, 1.0)
	_line(cv, _arc_pts(c, rr, rr * 0.5, a0, a0 + sweep, 20), Color(K0, al), 4.0)   # 墨色尾扫 + 外沿青边
	_line(cv, _arc_pts(c, rr + 3.0, rr * 0.5 + 1.5, a0 + sweep * 0.4, a0 + sweep, 10), Color(TEAL, al), 1.0)


func _draw_warm(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	var c: Vector2 = it.c
	var rr: float = float(it.rr) * lerpf(0.35, 1.0, clampf(float(b + 1) / 4.0, 0.0, 1.0))
	var al: float = 1.0 if b < 3 else clampf(1.0 - float(b - 3) / 3.0, 0.0, 1.0)
	for k in 7:   # 不规整断续暖环
		var a0: float = TAU * float(k) / 7.0 + _h(c, k) * 0.4
		var rk: float = rr * (0.9 + 0.2 * _h(c, k + 9))
		_line(cv, _arc_pts(c, rk, rk * 0.5, a0, a0 + TAU / 7.0 * 0.7, 4), Color(LAMP if b < 2 else LAMP_DK, al), 3.0)


## 脚下酒意盏：1–5 个小酒盏在她身后排成一道弧（暖橙，盏口一格亮）；15 秒内不续就清空（读 o.gn.drink）
func _draw_cups(cv, o) -> void:
	var n: int = int(o.gn.get("drink", 0)) if o.get("gn") is Dictionary else 0
	if n <= 0:
		return
	var base: Vector2 = o.pos + Vector2(0, 8)
	for i in n:
		var x: float = (float(i) - float(n - 1) * 0.5) * 8.0
		var q: Vector2 = base + Vector2(x, absf(x) * 0.12)
		_blk(cv, q + Vector2(-2, 0), 3.0, 1.0, LAMP_HI)
		_blk(cv, q + Vector2(-2, g.PX), 3.0, 1.0, LAMP)
		_px(cv, q + Vector2(0, g.PX * 2.0), LAMP_DK)


# ================================================================ 绘制：立起层（按脚底 y 排进单位层）

func sort_items(o, out: Array) -> void:
	if str(o.id) != "ling":
		return
	_step()
	for it in _rt:
		if str(it.ly) != "up" or g.t < float(it.t0):
			continue
		var y: float
		if it.has("s"):
			y = float(it.s.pos.y) + 2.0
		elif it.has("gy"):
			y = float(it.gy)
		elif it.has("pos"):
			y = float(it.pos.y) + 3.0
		else:
			y = float((it.c as Vector2).y) + 2.0
		out.append({"lgn": it, "skey": y})
	for k in _lamps:
		var L: Dictionary = _lamps[k]
		out.append({"lgn": {"k": "lamp", "L": L}, "skey": float(L.e.pos.y) + 1.0})
	for k2 in _binds:
		var B: Dictionary = _binds[k2]
		out.append({"lgn": {"k": "bind", "B": B}, "skey": float(B.e.pos.y) + 1.0})


func draw_rt(ci, wrap: Dictionary) -> void:
	var it: Dictionary = wrap.lgn
	match str(it.k):
		"ink":
			_draw_ink(ci, it)
		"bite":
			_draw_bite(ci, it)
		"arc":
			_draw_arc(ci, it)
		"aura":
			_draw_aura(ci, it)
		"swordring":
			_draw_swordring(ci, it)
		"shield":
			_draw_shield(ci, it)
		"harp":
			_draw_harp(ci, it)
		"sword":
			_draw_sword_sign(ci, it)
		"ghost":
			_draw_ghost(ci, it)
		"lamp":
			_draw_lamp(ci, it.L)
		"bind":
			_draw_bind(ci, it.B)


## 扑咬：上下两道颌弧（各 7 美术像素半径、140°）三拍合拢，合上那拍白芯一闪，之后退成墨色淡掉；墨龙用墨色
func _draw_bite(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	if b > 5:
		return
	var c: Vector2 = it.c
	var ink: bool = it.get("ink", false)
	var sc: float = 1.35 if it.get("big", false) else 1.0
	var rr: float = 14.0 * sc
	var gap: float = [10.0, 5.0, 0.0, 0.0, 0.0, 0.0][b] * sc
	var edge: Color = K0 if b < 4 else K1   # 墨色颌弧（浓墨为体）
	var core: Color = (TEAL0 if ink else TEAL) if b != 2 else TEAL_HI   # 内沿一格青边，合上那拍亮青
	var al: float = 1.0 if b < 4 else 0.55
	var fl: float = -1.0 if it.get("fl", false) else 1.0
	for side in [-1.0, 1.0]:
		var cc: Vector2 = c + Vector2(0, side * (gap + rr * 0.35))
		var a0: float = (PI * 0.5 if side < 0.0 else -PI * 0.5) - 1.2
		var pts := _arc_pts(cc, rr, rr * 0.55, a0, a0 + 2.4, 7)
		if fl < 0.0:
			for i in pts.size():
				pts[i] = Vector2(2.0 * c.x - pts[i].x, pts[i].y)
		_line(ci, pts, Color(edge, al), 3.0)
		if b <= 3:
			_line(ci, pts.slice(2, 6), Color(core, al), 1.0)
	if b == 2:
		_glow(c, TEAL_HI)


## 弦惊剑弧：以弦惊为圆心、沿出手方向 ±half 的一道月牙（外青 3 格 + 白芯 1 格）；第二形态更宽、两道拖影弧晚一拍、末端几点墨
func _draw_arc(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	var c: Vector2 = it.c
	var rr: float = float(it.rr)
	var ang: float = float(it.ang)
	var half: float = clampf(float(it.half), 0.5, 1.5)
	var big: bool = it.get("big", false)
	var n_b: int = 5 if big else 4
	if b >= n_b:
		return
	var sweep: float = clampf(float(b + 1) / 2.0, 0.0, 1.0)   # 头两拍从一端扫到另一端
	var a0: float = ang - half
	var a1: float = ang - half + 2.0 * half * sweep
	var w0: float = (4.0 if big else 3.0) if b < 2 else (2.0 if b < n_b - 1 else 1.0)
	var al: float = 1.0 if b < n_b - 1 else 0.6
	# 剑弧 = 一笔浓墨（头粗尾细、尾段断开成飞白）+ 外沿一格青锋
	var pts := _arc_pts(c, rr, rr * 0.72, a0, a1, 14)
	_line(ci, pts.slice(0, 10), Color(K0 if b < n_b - 1 else K1, al), w0 + 1.0)
	_line(ci, pts.slice(10, 15), Color(K1, al), maxf(1.0, w0 - 1.0))
	if b < n_b - 1:
		_line(ci, _arc_pts(c, rr + g.PX, (rr + g.PX) * 0.72, a0 + (a1 - a0) * 0.2, a1, 10), Color(TEAL_HI if b < 2 else TEAL, al), 1.0)
	if big and b >= 1:   # 拖影：第二笔淡墨
		var rr2: float = rr * 0.78
		_line(ci, _arc_pts(c, rr2, rr2 * 0.72, a0 + 0.2, a1 - 0.1, 10), Color(K2, 0.9 if b < 3 else 0.5), 2.0)
	if b == 0:
		_glow(c + Vector2(cos(ang), sin(ang) * 0.72) * rr, WHITE)


## 一把竖立的小剑影（1 格宽刃 + 白尖 + 3 格护手），h = 刃长（美术像素）
func _mini_sword(ci, foot: Vector2, h: float, al: float, big: bool) -> void:
	var top: Vector2 = foot + Vector2(0, -h * g.PX)
	_blk(ci, top, 1.0, h, Color(TEAL_HI, al))
	_blk(ci, top + Vector2(g.PX, g.PX), 1.0, h - 1.0, Color(TEAL0, al))
	_px(ci, top + Vector2(0, -g.PX), Color(WHITE, al))
	_blk(ci, foot + Vector2(-g.PX, -2.0 * g.PX), 3.0, 1.0, Color(TEAL if not big else LAMP, al))


## 周身剑气：8 把竖立细剑影按角度错拍立起（2 拍）再下沉淡掉
func _draw_aura(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	var c: Vector2 = it.c
	var rr: float = float(it.rr) * 0.72
	var n := 8
	for i in n:
		var a: float = float(it.rot) + TAU * float(i) / float(n)
		var bi: int = b - (i % 2)
		if bi < 0 or bi > 4:
			continue
		var foot: Vector2 = c + Vector2(cos(a) * rr, sin(a) * rr * 0.5) + Vector2(0, float(maxi(0, bi - 2)) * g.PX)
		var al: float = 1.0 if bi < 3 else 0.5
		_mini_sword(ci, foot, 6.0 if bi > 0 else 4.0, al, false)


## 合龙剑影爆环：一圈竖立的大剑影从半径 0.35 → 1 往外爆开（第二形态 10 把 / 基础形态 6 把），白芯一闪
func _draw_swordring(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	if b > 7:
		return
	var c: Vector2 = it.c
	var big: bool = it.get("big", false)
	var R0: float = 110.0 if big else 70.0
	var rr: float = R0 * lerpf(0.35, 1.0, clampf(float(b) / 3.0, 0.0, 1.0))
	var n: int = 10 if big else 6
	var al: float = 1.0 if b < 5 else 0.5
	for i in n:
		var a: float = TAU * float(i) / float(n) + 0.3
		var foot: Vector2 = c + Vector2(cos(a) * rr, sin(a) * rr * 0.5)
		_mini_sword(ci, foot, (11.0 if big else 8.0) - float(maxi(0, b - 3)), al, big)
	if b == 0:
		for k in range(-5, 6):
			_px(ci, c + Vector2(k * g.PX, -24.0), WHITE if absi(k) < 3 else TEAL_HI)
		_glow(c + Vector2(0, -24.0), WHITE)


## 清平出场标记：头顶前方一枚盾形青环（9 × 11 美术像素尖底盾轮廓）三拍亮起再淡
func _draw_shield(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	var s: Dictionary = it.s
	var c: Vector2 = (s.pos as Vector2) + Vector2(float(s.face) * 10.0, -30.0) if not s.get("gone", false) else (it.c as Vector2) + Vector2(0, -30)
	var al: float = 1.0 if b < 6 else clampf(1.0 - float(b - 6) / 4.0, 0.0, 1.0)
	var u: float = g.PX
	var pts := PackedVector2Array([c + Vector2(-4.5 * u, -5 * u), c + Vector2(4.5 * u, -5 * u), c + Vector2(4.5 * u, 0), c + Vector2(0, 6 * u), c + Vector2(-4.5 * u, 0), c + Vector2(-4.5 * u, -5 * u)])
	var k: float = clampf(float(b + 1) / 3.0, 0.0, 1.0)
	for i in pts.size():
		pts[i] = c + (pts[i] - c) * lerpf(0.6, 1.0, k)
	_line(ci, pts, Color(TEAL, al), 2.0 if b < 3 else 1.0)
	if b < 3:
		_px(ci, c + Vector2(0, -u), Color(WHITE, al))


## 逍遥出场标记：身侧两道竖琴弦光（各 14 美术像素），每拍左右颤一格，三拍后变细淡去
func _draw_harp(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	var s: Dictionary = it.s
	var c: Vector2 = s.pos if not s.get("gone", false) else it.c
	var al: float = 1.0 if b < 5 else clampf(1.0 - float(b - 5) / 4.0, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		var x: float = side * 12.0 + (g.PX if (b % 2 == 0) == (side > 0.0) else -g.PX) * (1.0 if b < 5 else 0.0)
		var top: Vector2 = c + Vector2(x, -34.0)
		_blk(ci, top, 1.0, 14.0, Color(TEAL_HI if b < 4 else TEAL, al))
		if b < 3:
			_px(ci, top + Vector2(0, -g.PX), Color(WHITE, al))


## 弦惊（基础形态）出场标记：一道剑光竖线自上而下收短
func _draw_sword_sign(ci, it: Dictionary) -> void:
	var b: int = _bt(it)
	var s: Dictionary = it.s
	var c: Vector2 = s.pos if not s.get("gone", false) else it.c
	var L: float = maxf(2.0, 22.0 - float(b) * 3.0)
	var al: float = 1.0 if b < 5 else 0.5
	var top: Vector2 = c + Vector2(0, -12.0 - L * g.PX)
	_blk(ci, top, 1.0, L, Color(WHITE if b < 2 else TEAL_HI, al))
	_blk(ci, top + Vector2(g.PX, g.PX), 1.0, L - 1.0, Color(TEAL, al))


## 散去残影：death 帧条原地播完（8 帧 0.6 秒，同召唤物本体的比例与朝向）
func _draw_ghost(ci, it: Dictionary) -> void:
	var name: String = str(DEATH_STRIP.get(str(it.kind), ""))
	var tx: Texture2D = g.tex.get(name) if name != "" and g.tex.has(name) else null
	if tx == null:
		return
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 0.999)
	var fr: int = int(u * 8.0)
	var h: float = ArtS.hires_of(tx)
	var fw: int = tx.get_width() / 8
	var fh: int = tx.get_height()
	var an := Vector2(48.0, 76.0) * h
	var sc: float = g.PX * 0.5 * VisGrowth.summon_scale(g)
	var fl: float = -1.0 if float(it.face) < 0.0 else 1.0
	var tint := Color(0.42, 0.55, 0.68) if str(it.kind) == "mo" else Color.WHITE
	ci.draw_set_transform(it.pos, 0.0, Vector2(fl * sc / h, sc / h))
	ci.draw_texture_rect_region(tx, Rect2(-an, Vector2(fw, fh)), Rect2(fw * fr, 0, fw, fh), tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 头顶小灯（3 × 4 美术像素：暗橙顶盖、暖橙灯身、亮芯）挂一根一格的细绳，2 Hz 上下浮一格；最后 0.5 秒隔拍闪
func _draw_lamp(ci, L: Dictionary) -> void:
	var e: Dictionary = L.e
	if e.get("dead", false):
		return
	var left: float = float(L.t1) - g.t
	if left < 0.5 and int(floor(g.t * 7.5)) % 2 == 1:
		return
	var bob: float = g.PX if int(floor(g.t * 4.0)) % 2 == 0 else 0.0
	var top: Vector2 = (e.pos as Vector2) + Vector2(-1.5 * g.PX, -float(e.r) * 2.0 - 14.0 + bob)
	_px(ci, top + Vector2(g.PX, -g.PX), LAMP_DK)
	_blk(ci, top, 3.0, 1.0, LAMP_DK)
	_blk(ci, top + Vector2(0, g.PX), 3.0, 2.0, LAMP)
	_px(ci, top + Vector2(g.PX, g.PX), LAMP_HI)
	_blk(ci, top + Vector2(0, 3.0 * g.PX), 3.0, 1.0, LAMP_DK)
	if g.t - float(L.t0) < 0.15:
		_glow(top + Vector2(g.PX, g.PX), LAMP_HI)


## 束缚弦环：三道斜的细椭圆弦绕在被鸣瑟打中的敌人身上（脚到头），相位慢转；最后 0.3 秒变暗
func _draw_bind(ci, B: Dictionary) -> void:
	var e: Dictionary = B.e
	if e.get("dead", false):
		return
	var er: float = float(e.r)
	var left: float = float(B.t1) - g.t
	var col: Color = K0 if left > 0.3 else K1
	var ph: float = (g.t - float(B.t0)) * 2.4
	var k: float = clampf((g.t - float(B.t0)) / 0.12, 0.3, 1.0)
	for i in 3:
		var cy: float = float(e.pos.y) - er * (0.35 + 0.55 * float(i))
		var rx: float = (er + 5.0) * k
		var tilt: float = 0.35 * sin(ph + float(i) * 2.1)
		var pts := PackedVector2Array()
		for j in 13:
			var a: float = TAU * float(j) / 12.0
			pts.append(Vector2(float(e.pos.x) + cos(a) * rx, cy + sin(a) * rx * 0.3 + cos(a) * rx * tilt))
		_line(ci, pts, col, 2.0)
		_line(ci, pts.slice(1, 6), TEAL if left > 0.3 else TEAL0, 1.0)


# ================================================================ 绘制：上层（盖在单位上）

func draw_over(o) -> void:
	_step()
	var cv = o.cv
	if str(o.id) != "ling":
		return
	_draw_shots(cv, o)
	for it in _rt:
		if str(it.ly) != "over" or g.t < float(it.t0):
			continue
		match str(it.k):
			"ink":
				_draw_ink(cv, it)
			"splash":
				_draw_splash(cv, it)
			"string":
				_draw_string(cv, it)
			"inkline":
				_line(cv, PackedVector2Array([it.a, it.b]), Color(TEAL0, 0.9), 1.0)
			"bolt":
				_draw_bolt(cv, it)
			"lstring":
				_draw_lstring(cv, it)
			"streak":
				_draw_streak(cv, it)
			"mote":
				_draw_mote(cv, it, o)
	_draw_flash(cv, o)


## 灯火弹：暖橙灯芯（2 × 2 美术像素 + 十字一格亮边）沿抛弧飞，身后 4 格青→墨的尾迹；精二尾迹多 2 格
func _draw_shots(cv, o) -> void:
	var shots: Array = o.get("shots") if o.get("shots") is Array else []
	var t: int = r.tier(o)
	for s in shots:
		var k: float = clampf(float(s.t) / maxf(0.01, float(s.dur)), 0.0, 1.0)
		var p: Vector2 = (s.p0 as Vector2).lerp(s.p1, k) + Vector2(0, -sin(k * PI) * 26.0)
		var n_tail: int = 6 + (3 if t >= 2 else 0)
		for i in range(n_tail, 0, -1):
			var kk: float = maxf(0.0, k - 0.035 * float(i))
			var q: Vector2 = (s.p0 as Vector2).lerp(s.p1, kk) + Vector2(0, -sin(kk * PI) * 26.0)
			var c: Color = K0 if i <= 4 else (K1 if i <= 6 else K2)   # 原作普攻弹道：金灯芯拖一串浓墨点
			if i == 1:
				c = TEAL
			var sz: float = 2.0 if i <= 4 else 1.0
			_blk(cv, q + Vector2(-g.PX * 0.5, -g.PX * 0.5) * (sz - 1.0), sz, sz, c)
		_blk(cv, p + Vector2(-g.PX, -g.PX), 3.0, 3.0, LAMP)   # 灯芯 3 × 3 暖橙 + 1 格亮芯 + 十字亮边
		_px(cv, p, LAMP_HI)
		for dv in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			_px(cv, p + dv * g.PX, Color(LAMP_HI if t >= 1 else LAMP, 0.9))
		if float(s.t) < 0.1:   # 出手那一下提灯处一闪
			_flash[str(o.id)] = maxf(float(_flash.get(str(o.id), -9.0)), g.t - 0.07)
		_glow(p, LAMP_HI)


## 鸣瑟弦线：从令 / 逍遥拉到目标头顶的一根弦（外圈 3 格暗青、内芯 1 格亮青），中段左右颤（每拍反向、幅度衰减）；鸣瑟·连那一折更细
func _draw_string(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	if b > 5:
		return
	var a: Vector2 = it.a
	var bb: Vector2 = it.b
	var e: Dictionary = it.e
	if not e.get("dead", false):
		bb = (e.pos as Vector2) + Vector2(0, -float(e.r))
	var nv: Vector2 = (bb - a).normalized().orthogonal()
	var sgn: float = 1.0 if int(e.get("id", 0)) % 2 == 0 else -1.0   # 相邻几根弦往两边颤，不叠成一根粗线
	var amp: float = [14.0, -10.0, 6.0, -3.0, 1.0, 0.0][b] * sgn
	var m1: Vector2 = a.lerp(bb, 0.33) + nv * amp
	var m2: Vector2 = a.lerp(bb, 0.66) - nv * amp * 0.6
	var pts := PackedVector2Array([a, m1, m2, bb])
	var thin: bool = it.get("chain", false)
	var al: float = 1.0 if b < 4 else 0.5
	if not thin:
		_line(cv, pts, Color(K0, al), 3.0)   # 弦 = 一笔浓墨细线 + 亮青芯
	_line(cv, pts, Color(TEAL_HI if b < 3 else TEAL, al), 1.0)
	if b == 0:
		_glow(bb, TEAL_HI)


## 逍遥远射：一道三段短弦光从逍遥飞到落点（2 拍），落点一枚菱形小环弹开（3 拍）
func _draw_bolt(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	var a: Vector2 = it.a
	var bb: Vector2 = it.b
	if b <= 1:   # 一道连续弦光（尾暗头亮），两拍从逍遥扫到落点
		var k1: float = 0.55 + 0.45 * float(b)
		var k0: float = maxf(0.0, k1 - 0.6)
		_line(cv, PackedVector2Array([a.lerp(bb, k0), a.lerp(bb, k1)]), Color(TEAL, 0.85), 2.0)
		_line(cv, PackedVector2Array([a.lerp(bb, lerpf(k0, k1, 0.5)), a.lerp(bb, k1)]), WHITE, 1.0)
		_blk(cv, a.lerp(bb, k1) + Vector2(-g.PX * 0.5, -g.PX * 0.5), 2.0, 2.0, TEAL_HI)
	if b >= 1 and b <= 4:
		var rr: float = [0.0, 4.0, 7.0, 9.0, 10.0][b]
		var al: float = 1.0 if b < 4 else 0.5
		_line(cv, PackedVector2Array([bb + Vector2(-rr, 0), bb + Vector2(0, -rr * 0.6), bb + Vector2(rr, 0), bb + Vector2(0, rr * 0.6), bb + Vector2(-rr, 0)]), Color(TEAL, al), 1.0)
		if b == 1:
			_glow(bb, TEAL_HI)


## 逍遥游：穿透一线的鸣弦直线光（白芯青边），颤两拍后变细
func _draw_lstring(cv, it: Dictionary) -> void:
	var b: int = _bt(it)
	if b > 4:
		return
	var a: Vector2 = it.a
	var bb: Vector2 = it.b
	var nv: Vector2 = (bb - a).normalized().orthogonal() * ([3.0, -2.0, 1.0, 0.0, 0.0][b])
	var pts := PackedVector2Array([a, a.lerp(bb, 0.5) + nv, bb])
	if b < 3:
		_line(cv, pts, Color(TEAL, 0.9), 3.0)
	_line(cv, pts, WHITE if b < 2 else TEAL_HI, 1.0)


## 合龙流光：亮青头（2 × 2）+ 青→墨尾，从龙的位置先上扬再落向弦惊（缓入）
func _draw_streak(cv, it: Dictionary) -> void:
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 1.0)
	var a: Vector2 = it.a
	var bb: Vector2 = it.b
	var ctrl: Vector2 = a.lerp(bb, 0.5) + Vector2(0, -50.0)
	var pts := PackedVector2Array()
	for j in 6:
		var k: float = maxf(0.0, u * u - 0.06 * float(j))
		pts.append(_bez(a, ctrl, bb, k))
	_line(cv, pts.slice(0, 3), K0, 3.0)   # 墨流：浓墨头、淡墨尾，头上一格亮青
	_line(cv, pts.slice(2, 6), K2, 2.0)
	var hd: Vector2 = pts[0]
	_blk(cv, hd + Vector2(-g.PX * 0.5, -g.PX * 0.5), 2.0, 2.0, TEAL_HI)
	_glow(hd, TEAL_HI)


static func _bez(a: Vector2, c: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(c, k).lerp(c.lerp(b, k), k)


## 回魂光点：从龙散去处弧线飞回令的提灯（0.5 秒，缓入），头一格亮青、身后一格暗青
func _draw_mote(cv, it: Dictionary, o) -> void:
	if o.pos == Vector2.INF:
		return
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 1.0)
	var a: Vector2 = it.a
	var bb: Vector2 = _lantern(o)
	var ctrl: Vector2 = a.lerp(bb, 0.5) + (bb - a).normalized().orthogonal() * float(it.bow) + Vector2(0, -40.0)
	var k: float = u * u * (3.0 - 2.0 * u)
	var p: Vector2 = _bez(a, ctrl, bb, k)
	var p2: Vector2 = _bez(a, ctrl, bb, maxf(0.0, k - 0.08))
	_px(cv, p2, TEAL0)
	_blk(cv, p + Vector2(-g.PX * 0.5, -g.PX * 0.5), 2.0, 2.0, TEAL_HI)
	_glow(p, TEAL_HI)


## 提灯一闪（技能起手 / 回魂光点到达）：提灯处 3 拍暖橙十字（中心亮芯）
func _draw_flash(cv, o) -> void:
	var t0: float = float(_flash.get(str(o.id), -9.0))
	var b: int = int(floor((g.t - t0) * 15.0))
	if b < 0 or b > 2 or o.pos == Vector2.INF:
		return
	var c: Vector2 = _lantern(o)
	var L: int = [3, 2, 1][b]
	for k in range(-L, L + 1):
		var col: Color = LAMP_HI if absi(k) < 1 else LAMP
		_px(cv, c + Vector2(k * g.PX, 0), col)
		_px(cv, c + Vector2(0, k * g.PX), col)
	if b == 0:
		_glow(c, LAMP_HI)

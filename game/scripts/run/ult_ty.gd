## 提丰终结技「冰原的影子」（docs/402 §2.7、docs/404 §3）：方向类。拉弓 0.45 秒 → 一支黑色巨箭沿箭道贯穿（全段最大的一下，冲击帧）→
## 沿线每隔 RIP_GAP 依次荡开空间涟漪。接口同 ult_moves_c（handles / aim_kind / aim_r / start / step），ult_moves 按 id 转来。
## 伤害一律走 u.hit；画面全部发 Fxr 事件给 render/fx_pxplane_ty.gd（只画），本文件不画、不抽随机数。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const Fxr = preload("res://scripts/render/fx_recipe.gd")

const DRAW_T := 0.45       # 拉弓
const SHOT_T := 0.15       # 巨箭飞完全程
const RIP_T0 := 0.9        # 第一圈涟漪
const RIP_DT := 0.06       # 相邻两圈间隔
const END_T := 1.45


static func handles(id: String) -> bool:
	return id == "typhon"


static func aim_kind(_id: String) -> String:
	return "dir"


static func aim_r(_id: String) -> float:
	return Bal.v("ult/ty_len", 900.0)


static func start(u, o, _aim: Vector2, dir: Vector2) -> Dictionary:
	if o == null or o.pos == Vector2.INF:
		return {}
	var d: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2(1.0 if float(o.face) >= 0.0 else -1.0, 0.0)
	o.face_to(d.angle())
	var L: float = Bal.v("ult/ty_len", 900.0)
	var org: Vector2 = o.pos + Vector2(0, -22)
	var gap: float = Bal.v("ult/ty_rip_gap", 120.0)
	var n: int = maxi(1, int(L / gap))
	o.play_vis_anim("skill")
	Fxr.ev(o, "ty_ult_draw", {"org": org, "d": d, "L": L})
	return {"id": "typhon", "k": "ty", "no_ring": true, "org": org, "d": d, "L": L, "w": Bal.v("ult/ty_w", 70.0), "n": n, "gap": gap,
		"shot": false, "rip": 0, "seg": {}, "rseg": {}, "no_debris": Bal.v("fx/ty_dir", 0.0) > 0.0}   # 重做样张：不要共用灰褐碎石（11-22 嫌脏），炸点由转平面自己画


static func step(u, a: Dictionary, _dt: float) -> bool:
	var o = a.o
	var t: float = a.t
	var org: Vector2 = a.org
	var d: Vector2 = a.d
	var L: float = a.L
	if not a.shot and t >= DRAW_T:
		a.shot = true
		var b: Vector2 = org + d * L
		var es: Array = u.in_band(org, b, float(a.w) * 0.5)
		var root: float = Bal.v("ult/ty_root", 1.5)
		var pinned: Array = []
		for e in es:
			if u.hit(o, e, Bal.v("ult/ty_shot_frac", 0.55), {"src": "冰原的影子"}) >= 0.0 and not e.dead:
				if e.boss:
					o.add_cc(e, -INF, 2.0)   # Boss 不定身，减速
				else:
					o.add_cc(e, root * (0.5 if e.elite else 1.0))
				if pinned.size() < 16:
					pinned.append(e)
		u.impact(org + d * minf(L, 260.0))
		u.shake(3.0, 0.12)
		Fxr.ev(o, "ty_ult_shot", {"a": org, "b": b, "d": d, "es": pinned})
	var want: int = 0
	if t >= RIP_T0:
		want = mini(int(a.n), int((t - RIP_T0) / RIP_DT) + 1)
	while int(a.rip) < want:
		var i: int = int(a.rip)
		var c: Vector2 = org + d * (float(a.gap) * (i + 1)) + Vector2(0, 22)
		var r: float = Bal.v("ult/ty_rip_r", 90.0)
		for e in u.in_circle(c, r):
			var k: int = int(e.id)
			if a.rseg.has(k):
				continue
			a.rseg[k] = true
			u.hit(o, e, Bal.v("ult/ty_rip_frac", 0.45), {"src": "冰原的影子·涟漪", "edge": e.pos.distance_to(c) > r * 0.85})
		Fxr.ev(o, "ty_ult_rip", {"c": c, "i": i, "r": r})
		a.rip = i + 1
	return t >= END_T

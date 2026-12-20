## 提丰终结技「冰原的影子」（docs/402 §2.7、docs/404 §3、§8.8）：方向类。拉弓 0.45 秒 → 白巨箭沿箭道贯穿、沿线敌人影子被钉 →
## 沿线每隔 RIP_GAP 依次荡开空间涟漪 → 冲击点空间先裂、再随冲击帧炸碎（全段最大的一下，11-23 用户「先涟漪再炸开」）。接口同 ult_moves_c（handles / aim_kind / aim_r / start / step），ult_moves 按 id 经 _OP("typhon") 转来（docs/415 第 5 步：按编队读，原 run/ult_ty.gd）。
## 伤害一律走 u.hit；画面全部发 Fxr 事件给 render/fx_pxplane_ty.gd（只画），本文件不画、不抽随机数。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const Fxr = preload("res://scripts/render/fx_recipe.gd")

const DRAW_T := 0.45       # 拉弓
const SHOT_T := 0.15       # 巨箭飞完全程
const RIP_T0 := 0.62       # 第一圈涟漪（11-23 由 0.9 提前：先涟漪、后炸开）
const RIP_DT := 0.06       # 相邻两圈间隔
const RIP_LIFE := 0.4     # 每圈涟漪画面多久散完（fx_pxplane_ty warc）
const STILL_T := 0.15      # 涟漪全散完后静一下再炸（蓄力 → 停顿 → 释放）
const CRACK_LEAD := 0.17   # 炸开前多久：静止里冲击点裂纹从中心长出 + 空间往里吸
const END_T := 1.45        # 至少演到这；炸开后再留 POST_T
const POST_T := 0.4


static func handles(id: String) -> bool:
	return id == "typhon"


static func aim_kind(_id: String) -> String:
	return "dir"


static func aim_r(_id: String) -> float:
	return Bal.v("ult/ty_len", 1100.0)


static func start(u, o, _aim: Vector2, dir: Vector2) -> Dictionary:
	if o == null or o.pos == Vector2.INF:
		return {}
	var d: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2(1.0 if float(o.face) >= 0.0 else -1.0, 0.0)
	o.face_to(d.angle())
	var L: float = Bal.v("ult/ty_len", 1100.0)
	var org: Vector2 = o.pos + Vector2(0, -22)
	var gap: float = Bal.v("ult/ty_rip_gap", 150.0)
	var n: int = maxi(1, int(L / gap))
	o.play_vis_anim("skill")
	Fxr.ev(o, "ty_ult_draw", {"org": org, "d": d, "L": L})
	return {"id": "typhon", "k": "ty", "no_ring": true, "org": org, "d": d, "L": L, "w": Bal.v("ult/ty_w", 160.0), "n": n, "gap": gap,
		"shot": false, "rip": 0, "seg": {}, "rseg": {}, "no_debris": Bal.v("fx/ty_dir", 1.0) > 0.0,
		"peak": false}   # 重做样张：不要共用灰褐碎石（11-22 嫌脏），炸点由转平面自己画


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
			if u.hit(o, e, Bal.v("ult/ty_shot_frac", 0.55), {"src": "冰原的影子", "pre": true}) >= 0.0 and not e.dead:   # pre：冲击帧不落在这一下，等巨箭飞完
				if e.boss:
					o.add_cc(e, -INF, 2.0)   # Boss 不定身，减速
				else:
					o.add_cc(e, root * (0.5 if e.elite else 1.0))
				if pinned.size() < 16:
					pinned.append(e)
		Fxr.ev(o, "ty_ult_shot", {"a": org, "b": b, "d": d, "es": pinned})
		var al := 0.0   # 炸点落在被钉敌人中间（11-24：原来固定在箭道 45% 处，敌群近时高潮炸在空地上）
		for e in pinned:
			al += (e.pos - org).dot(d)
		al = al / float(pinned.size()) if not pinned.is_empty() else L * 0.45
		a["pc"] = org + d * clampf(al, 140.0, minf(L * 0.45, 520.0))
	var pk: float = RIP_T0 + RIP_DT * float(int(a.n) - 1) + RIP_LIFE + STILL_T   # 最后一圈涟漪散完 + 静一下 = 炸开
	if a.shot and not a.get("crk", false) and t >= pk - CRACK_LEAD:
		a["crk"] = true   # 涟漪滚到一半，冲击点的空间先裂开（画面：只裂、白缝）
		Fxr.ev(o, "ty_ult_crack", {"c": (a.get("pc", org + d * minf(L * 0.45, 520.0)) as Vector2), "lead": CRACK_LEAD})
	if a.shot and not a.peak and t >= pk:
		a.peak = true   # 最大的那一下（docs/280 §6.1）：巨箭钉穿整条箭道 → 吸气 → 冲击帧两拍 → 顿帧 / 慢放 / 轰鸣（ult.gd 收尾加强）
		a["hf"] = true   # 冲击帧（docs/199 §7.10）：到这一刻才标（起手就标会被 ult_draw 当成「高潮全是 pre」立刻补 impact）；剪影 = 巨箭 + 影子 + 黑矢（fx_pxplane_ty.draw_hf）
		u.act["hf"] = true
		u.impact((a.get("pc", org + d * minf(L * 0.45, 520.0)) as Vector2))
		u.shake(3.0, 0.12)
		Fxr.ev(o, "ty_ult_peak", {"c": (a.get("pc", org + d * minf(L * 0.45, 520.0)) as Vector2)})
	var want: int = 0
	if t >= RIP_T0:
		want = mini(int(a.n), int((t - RIP_T0) / RIP_DT) + 1)
	while int(a.rip) < want:
		var i: int = int(a.rip)
		var c: Vector2 = org + d * (float(a.gap) * (i + 1)) + Vector2(0, 22)
		var r: float = Bal.v("ult/ty_rip_r", 360.0)
		for e in u.in_circle(c, r):
			var k: int = int(e.id)
			if a.rseg.has(k):
				continue
			a.rseg[k] = true
			u.hit(o, e, Bal.v("ult/ty_rip_frac", 0.45), {"src": "冰原的影子·涟漪", "edge": e.pos.distance_to(c) > r * 0.85, "pre": true})   # pre：冲击帧留给最后炸开那一下
		Fxr.ev(o, "ty_ult_rip", {"c": c, "i": i, "r": r})
		a.rip = i + 1
	return t >= maxf(END_T, pk + POST_T)

## 圣聆初雪终结技「千分之一的心」（docs/403 §2.7、§9.7 方向 A「祈愿化雪」：取模组故事「众人为她祈祷、雪水落在鼻尖」）：以队长为心（aim none）。
## 摇铃 0–0.3 秒 → 范围里由内向外升起点点暖光（祈愿，0.3–1.1 秒，经过的敌人各受一下小伤）→ 暖光慢慢聚到她胸前 →
## 1.2 秒全段唯一一下冲击帧（剪影 = 满天大雪静止）+ 主伤害 → 暖光化成大雪落回原处，1.5 秒雪落定：范围内满层积雪、敌人慢慢结冰（Boss 不冻）。
## 不用碎裂 / 碎片放射（11-24 用户：上一版「一看就是照抄提丰的」）。
## 接口同 ult_moves_c（handles / aim_kind / aim_r / start / step），ult_moves 按 id 经 _OP("sbell2") 转来（docs/415 第 5 步：按编队读，原 run/ult_sb.gd）。伤害一律走 u.hit；祈愿段标 pre，冲击帧只落在 1.2 秒。
## 画面全部发 Fxr 事件给 render/fx_pxplane_sb.gd（只画），本文件不画、不抽随机数。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const Fxr = preload("res://scripts/render/fx_recipe.gd")
const PF = preload("res://scripts/run/ult_pixfx.gd")
const _OBC = preload("res://scripts/characters/blocks/ob_core.gd")   # docs/415：段经 _OBC._S(&"seg_sbell2") 按需读（原 static var SB，招式文件不留静态变量）

const PRAY0 := 0.3
const PRAY1 := 1.1
const CLIMAX := 1.2
const LAND := 1.5
const END_T := 2.2


static func handles(id: String) -> bool:
	return id == "sbell2"


static func aim_kind(_id: String) -> String:
	return "none"


static func aim_r(_id: String) -> float:
	return Bal.v("ult/sb_r", 420.0)


static func start(u, o, _aim: Vector2, _dir: Vector2) -> Dictionary:
	if o == null or o.pos == Vector2.INF:
		return {}
	var c: Vector2 = o.pos
	var R: float = Bal.v("ult/sb_r", 420.0)
	o.play_vis_anim("skill")
	Fxr.ev(o, "sb_ult_go", {"c": c, "R": R})
	return {"id": "sbell2", "k": "sb", "no_ring": true, "no_debris": true, "no_light": true, "c": c, "R": R, "pr": {}, "hit": false, "land": false}


static func step(u, a: Dictionary, _dt: float) -> bool:
	var o = a.o
	var t: float = a.t
	var c: Vector2 = a.c
	var R: float = a.R
	if t >= PRAY0 and t < CLIMAX:   # 祈愿：暖光由内向外升起，经过的敌人各受一下小伤
		var rf: float = R * clampf((t - PRAY0) / (PRAY1 - PRAY0), 0.0, 1.0)
		for e in u.in_circle(c, rf):
			var k: int = int(e.id)
			if a.pr.has(k):
				continue
			a.pr[k] = true
			u.hit(o, e, Bal.v("ult/sb_freeze_frac", 0.15), {"src": "祈愿", "pre": true})
	if not a.hit and t >= CLIMAX:
		a.hit = true
		PF.hf_on(u, a)
		u.impact(c)   # 冲击帧钉在她身上（全段唯一一下）
		Fxr.ev(o, "sb_ult_shatter", {"c": c})   # 画面：暖光化雪开始落
		for e in u.in_circle(c, R):
			u.hit(o, e, Bal.v("ult/sb_shatter_frac", 0.85), {"src": "落雪", "edge": e.pos.distance_to(c) > R * 0.85})
	if not a.land and t >= LAND:   # 雪落定：满层积雪 + 敌人慢慢结冰（Boss 不冻也不减速）
		a.land = true
		var SB = _OBC._S(&"seg_sbell2")
		if o.gn.has("sb"):
			var mx: int = int(SB.sb_st(o).b.get("max", 5))
			for kk in SB.sb_keys_in(o, c, R * Bal.v("ult/sb_snow_k", 0.8)):
				SB.sb_add(o, kk, mx)
		for e in u.in_circle(c, R):
			if not e.dead and not e.boss:
				SB.sb_freeze(o, e, Bal.v("ult/sb_freeze", 1.8))
	return t >= END_T

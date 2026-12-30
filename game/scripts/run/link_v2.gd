## 连携（docs/209 §2）：全自动、只由队长放技能触发（全队共用间隔 link/v2_gap；11-01 用户「终结技后不用连携，因为敌人都没了」，终结技不触发），
## 按当前姿态挑一名队友接一招互补的（每人一招，接法见 skill_link 的 SAMPLE / KIND4）；每次连携 +1 协同格（喂连携终结技）。
## 不抽随机数：同类按「最久没接过」轮换，区域取最密一团（ult._densest）。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const Link = preload("res://scripts/run/skill_link.gd")
const Bond = preload("res://scripts/run/link_bond.gd")   # 羁绊连携（link/bond，docs/217）

## 姿态 → 接法类别的优先顺序（随行护队长、突击追着打、部署把怪拖进阻挡线）
const PREF := {
	"guard": ["掩护", "附加", "冲阵", "追击", "聚拢"],
	"roam": ["追击", "冲阵", "附加", "聚拢", "掩护"],
	"deploy": ["聚拢", "附加", "追击", "冲阵", "掩护"],
}


## 当前姿态：随行（含归队）/ 突击 / 部署（突击里下了移动或肃清指令）
static func stance_key(g) -> String:
	var sq = g.squad
	if sq == null or sq.stance != sq.ROAM:
		return "guard"
	return "deploy" if str(sq.order_kind) in ["point", "clear"] else "roam"


## 队长放技能（character.spend_sp → ult.on_skill）：只认队长；全队共用间隔
static func on_skill(u, o, _i: int) -> void:
	if not o.is_leader or u.g.t < float(u.get_meta("link_next", -INF)):
		return
	var key: String = stance_key(u.g)
	var prev: float = float(u.get_meta("link_next", -INF))
	if lit(u, key, Vector2.INF, prev):   # 区域里没有敌人时不亮、不占间隔
		u.set_meta("link_next", u.g.t + Bal.v("link/v2_gap", 60.0))


## 排进队到出手之间区域被清空（ult._fire_head）：退还间隔
static func refund(u, info: Dictionary) -> void:
	u.set_meta("link_next", float(info.get("gap0", -INF)))
	u.stats["v2_refund"] = int(u.stats.get("v2_refund", 0)) + 1


static func area_r() -> float:
	return Bal.v("ult/link_area_r", 150.0) * Bal.v("link/v2_area", 1.3)


## 挑人 + 定区域 + 排进队首（出手由 ult._tick_combo 做）；返回是否有人接
static func lit(u, key: String, at: Vector2, gap0 := -INF) -> bool:
	var g = u.g
	var ld = g.squad.leader()
	if ld == null or ld.pos == Vector2.INF:
		return false
	var pref: Array = PREF.get(key, PREF.guard)
	var cands: Array = []
	for p in g.squad.ops:
		var kind: String = str(Link.SAMPLE.get(str(p.id), ""))
		if kind == "" or p.is_leader or p.pos == Vector2.INF or p.cmd_down > 0.0 or u._queued(p) or u._busy(p):
			continue
		if g.squad.has_method("retreating") and g.squad.retreating(p):
			continue   # 残血撤回中的不接（docs/209 §1.1）
		var rank: int = pref.find(str(Link.KIND4.get(str(p.id), "")))
		cands.append([p, rank if rank >= 0 else 99, float(u.get_meta("lv2_" + str(p.id), -INF))])
	if cands.is_empty():
		return false
	cands.sort_custom(func(a, b): return a[1] < b[1] or (a[1] == b[1] and (a[2] < b[2] or (a[2] == b[2] and int(a[0].slot) < int(b[0].slot)))))
	var ar: float = area_r()
	if Bond.on():   # 羁绊：和队长有原作关系的队友优先接，换专属合击（区域照同一套规则取）
		var bd: Dictionary = Bond.pick(u, ld, cands)
		if not bd.is_empty():
			var bp = bd.p
			var bpos: Vector2 = _area(u, key, bp, ld, at, ar)
			if bpos != Vector2.INF:
				var binfo: Dictionary = Bond.info(u, bd.bond, ld, bpos, ar, bd.mates)
				binfo["gap0"] = gap0
				u.queue.push_front({"o": bp, "info": binfo})
				for m in bd.mates:
					u.set_meta("lv2_" + str(m.id), g.t)
				u.stats.lit += 1
				u.stats["v2_" + key] = int(u.stats.get("v2_" + key, 0)) + 1
				return true
	for c in cands:
		var p = c[0]
		var pos: Vector2 = _area(u, key, p, ld, at, ar)
		if pos == Vector2.INF:
			continue
		u.queue.push_front({"o": p, "info": {"link": str(Link.SAMPLE[str(p.id)]), "from": ld, "pos": pos, "r": ar, "gap0": gap0}})
		u.set_meta("lv2_" + str(p.id), g.t)
		u.stats.lit += 1
		u.stats["v2_" + key] = int(u.stats.get("v2_" + key, 0)) + 1
		return true
	return false


## 区域：随行 = 队长身边 260 内最密（聚拢类把拉拢中心推到离队长 ≥ 220 的外侧，不把怪拖到队长脚下）；
## 突击 = 接手队友自己身边 300 内最密；部署 = 部署点 260 内最密；附近没有敌人返回 INF（不亮）
static func _area(u, key: String, p, ld, at: Vector2, ar: float) -> Vector2:
	var g = u.g
	match key:
		"roam":
			return u._densest(p.pos, 300.0, ar)
		"deploy":
			var op: Vector2 = g.squad.order_pos if g.squad.order_pos != Vector2.INF else p.pos
			return u._densest(op, 260.0, ar)
	var c: Vector2 = u._densest(ld.pos, 260.0, ar)
	if c != Vector2.INF and str(Link.KIND4.get(str(p.id), "")) == "聚拢":
		var off: Vector2 = c - ld.pos
		var out_d: float = Bal.v("link/v2_gather_out", 220.0)
		if off.length() < out_d:
			c = ld.pos + (off.normalized() if off.length() > 1.0 else Vector2(float(g.facing), 0.0)) * out_d
	return c

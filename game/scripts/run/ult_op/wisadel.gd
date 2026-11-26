## docs/415 第 5 步：wisadel 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const WDP = preload("res://scripts/run/ult_wd_proto.gd")   # 维什戴尔终结技更华丽（ult/wd_proto，缺省 3 = A + B；docs/353）   # docs/415：只有她用，跟着这个文件读


# ================================================================ 维什戴尔（§4.10）：架炮后仰，向指定方向一排排地毯式炮击（6 排 × 3 发），每处 0.35 秒后余震


## 排间隔 / 余震延迟：草案 0.12 / 0.45 秒；瞬发型时长上限 1.2 秒，缩到 0.1 / 0.35。带宽 840、第一排落在她脚边稍后（与斯卡蒂同理放大一点）
static func _wd_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var n: Vector2 = d.orthogonal()
	var rows: int = int(Bal.v("ult/wd_rows", 6.0))
	var rr: float = Bal.v("ult/wd_shell_r", 175.0)
	var hw: float = Bal.v("ult/wd_w", 840.0) * 0.5
	var shells: Array = []   # 每排 3 发：{p, t}
	var t0: float = Bal.v("ult/wd_t0", 0.15) + (WDP.CHARGE if WDP.a_on() else 0.0)
	var gap: float = Bal.v("ult/wd_gap", 0.1)
	for k in rows:
		var row: Array = []
		var along: float = -40.0 + 170.0 * float(k)
		for j in 3:
			var lat: float = (float(j) - 1.0) * (hw - rr * 0.82) + (18.0 if k % 2 == 1 else -18.0)
			row.append(o.pos + d * along + n * lat)
		shells.append({"ps": row, "t": WDP.row_t(k, t0, gap), "done": false, "after": false})
	o.face_to(d.angle())
	o.play_vis_anim("attack")
	var col: Color = WD_RED if _wdc() else u._col(o)
	WDP.warm(u)
	if WDP.a_on():   # 原型 A：聚能 + 锁定 + 开炮 + 粗弹道，取代细红环 / 细拖线 / 起手炮口
		WDP.charge_lock(u, o, d, shells, t0 - 0.1)
	# 落点预兆：每发一圈细红环 + 天上落下的炮弹拖线
	for k in (0 if WDP.a_on() else shells.size()):
		var sh: Dictionary = shells[k]
		for p in sh.ps:
			_ring(u, p, rr * 0.5, rr * 0.5, col, float(sh.t) + 0.05, 2.0)
			u.shape({"kind": "line", "a": p + Vector2(-90, -520), "b": p + Vector2(-60, -350), "w": 6.0, "col": WD_HOT if _wdc() else Color(1.0, 0.85, 0.6), "life": 0.1,
				"delay": float(sh.t) - 0.1, "v": Vector2(60, 350) / 0.1})
	# 炮口：她身前一团火光
	u.strip("fx_cannon_burst_br" if _wdc() and u.fx_ready("fx_cannon_burst_br") else "fx_cannon_burst", o.pos + d * 40.0 + Vector2(0, -20), {"sc": 2.0, "delay": t0 - 0.1 if WDP.a_on() else 0.0})
	return {"fire_t": t0 - 0.1 if WDP.a_on() else -1.0, "vs": PF.vseed(u, o.pos), "d": d, "n": n, "o0": o.pos, "hw": hw, "rr": rr, "shells": shells, "mseg": {}, "aseg": {}, "delay": Bal.v("ult/wd_after_t", 0.35),
		"ember": rt == "ash", "main": 0.6 if rt == "mark" else Bal.v("ult/wd_main", 0.7), "no_ring": true}


static func _wd_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var d: Vector2 = a.d
	var n: Vector2 = a.n
	var o0: Vector2 = a.o0
	var hw: float = a.hw
	var rr: float = a.rr
	var col: Color = WD_RED if _wdc() else u._col(o)
	var dl: float = a.delay
	var all_done := true
	if WDP.a_on():
		WDP.fire_tick(u, a, t)
	var fin_k: int = a.shells.size() - 1 if WDP.b_on() else -1   # 原型 B：末排落地时补终爆，冲击帧挪到这一下
	for k in a.shells.size():
		var sh: Dictionary = a.shells[k]
		var ts: float = sh.t
		if not sh.done and t >= ts:
			sh.done = true   # 主爆 70%（每人一次）
			if k == fin_k and _wd_v2(u):
				a["hf"] = true
				u.act["hf"] = true
				WDP.finale(u, a, a.shells, rr, float(a.vs))
			if k == 0 and fin_k < 0 and _wd_v2(u) and _wd_v3():   # 冲击帧：第一排落地那一下（后面几排不再闪），三团爆炸进剪影
				a["hf"] = true
				u.act["hf"] = true
			for p in sh.ps:
				if _wd_v2(u):   # v2：原版尖晶爆裂随机化 + 弹坑（fx_ws_crater 4 种）留在地上 + 少量红色粒子
					var hp2: float = PF.h(p.x * 0.013 + p.y * 0.029 + float(k))
					# 用户 10-30「弹坑的分布和大小可以没那么规则」：画面位置按哈希偏 ≤ 0.4 rr、大小 0.65–1.45 倍（判定仍在 p）
					var rk: float = 0.65 + 0.8 * PF.h(hp2 * 31.0)
					var pv: Vector2 = p + Vector2.from_angle(PF.h(hp2 * 17.0) * TAU) * rr * 0.4 * PF.h(hp2 * 23.0)
					var bdl: float = 0.14 * PF.h(hp2 * 41.0)   # 画面起爆错开一点（判定不变），预审报网格齐爆重复
					# 用户 10-30「跟原本的特效风格不一致、缺少高光」：主体回到她自己的红色尖晶爆裂帧条，只加随机大小 / 转角 / 镜像 / 偏移 / 起爆错开；
					# 「蓝环可以去掉」→ fx_wd_cannon = fx_wisadel_cannon 去掉蓝色像素
					u.strip("fx_wd_cannon_br" if _wdc() and u.fx_ready("fx_wd_cannon_br") else ("fx_wd_cannon" if u.fx_ready("fx_wd_cannon") else "fx_wisadel_cannon"), pv, {"sc": 1.9 * rk, "ang": (hp2 - 0.5) * 1.2, "sx": -1.0 if PF.h(hp2 * 7.0) < 0.5 else 1.0,
						"delay": 0.0 if k == 0 else bdl, "hf": k == 0 and fin_k < 0})
					if WDP.b_on():
						WDP.ember(u, pv, rk, bdl, hp2)
					if _wd_v3() and PF.h(hp2 * 59.0) < 0.6:   # 逐帧烟尘（焦灰带一点红），约六成炮弹，往远离她的方向飘
						PF.dust(u, pv + Vector2.from_angle(hp2 * TAU) * rr * 0.3, 190.0 * rk, bdl + 0.06, hp2 * 70.0, (pv - o0).normalized() * 50.0, WD_DUST if _wdc() else Color(1.0, 0.82, 0.78))
					u.strip("fx_ws_crater", pv, {"layer": "back", "f": int(hp2 * 97.0) % 4, "sc": rr * 1.1 * rk / 120.0, "ang": hp2 * 5.0, "life": dl + (3.4 if WDP.b_on() else 1.6), "fade": 0.6 if not WDP.b_on() else 1.2,
						"col": Color(1.0, 0.75, 0.72), "col1": Color(0.6, 0.55, 0.55), "cold": 0.6})   # 弹坑是焦黑地面，只带一点红余烬（整片染红会糊满屏）
					if hp2 < 0.35:   # 粒子圆团每发都放会排成一格格（预审报重复），只给约三分之一的炮弹、缩小
						PF.particles(u, pv, WD_PARTS if _wdc() else 60, "ult_burst_s", [WD_SPARK if _wdc() else Color(0.95, 0.1, 0.1)], bdl, hp2 * 50.0, rr * 0.7 * rk)
				else:
					u.strip("fx_wisadel_cannon", p, {"sc": 1.9})
					u.shape({"kind": "circle", "c": p, "r": rr, "col": Color(1.0, 0.55, 0.3), "fill": 0.35, "life": 0.22})
					_ring(u, p, rr, 30.0, Color(1.0, 0.75, 0.55), 0.28, 9.0)
				_spray(u, p, 6, 30.0, 520.0, WD_SPARK if _wdc() else Color(1.0, 0.6, 0.3), 0.3, 0.5 * float(k))
				for e in u.in_circle(p, rr):
					if a.mseg.has(int(e.id)):
						continue
					a.mseg[int(e.id)] = true
					var lat: float = absf((e.pos - o0).dot(n))
					_hit(u, a, o, e, float(a.main), {"src": "炮击", "edge": lat > hw * (1.0 - _edge_w()), "kb": _kb_for(e, (e.pos - p).normalized(), 60.0, 30.0)})
				# 地面焦痕
				u.shape({"kind": "circle", "c": p, "r": rr * 0.7, "col": Color(0.2, 0.04, 0.04), "fill": 0.4, "life": dl + 0.6})
			o.screen_shake(0.35 + 0.05 * float(k))
		if sh.done and not sh.after and t >= ts + dl:
			sh.after = true   # 余震 30%，眩晕 0.8（精英 0.4）；余烬未冷：余震 3 圈、眩晕 1 秒
			var rings: int = 3 if a.ember else 1
			for p in sh.ps:
				if _wd_v2(u):   # 余震：一下震 + 弹坑周围碎石掀起 + 尘，不画余震圆环
					u.shake(3.0, 0.12)
					PF.heave(u, p, rr * 0.9, p.x * 0.01 + float(k), 0.0, Color.WHITE, 70.0)
				else:
					u.strip("fx_missile_explode", p, {"sc": 2.4})
					for ri in rings:
						_ring(u, p, rr * (1.0 + 0.12 * float(ri)), 40.0, col.lerp(Color(0.3, 0.0, 0.0), 0.3), 0.3, 6.0, 0.08 * float(ri))
				for e in u.in_circle(p, rr + 40.0):   # 主爆的小击退（小怪 60 / 精英 30）会把圈边的人推出圈：主爆打过的放宽 40 再判
					if a.aseg.has(int(e.id)) or (e.pos.distance_to(p) > rr and not a.mseg.has(int(e.id))):
						continue
					a.aseg[int(e.id)] = true
					var el: bool = e.elite or e.get("part", false)
					var st: float = (1.0 if a.ember else 0.8) * (0.5 if el else 1.0)
					var lat2: float = absf((e.pos - o0).dot(n))
					_hit(u, a, o, e, 1.0 - float(a.main), {"src": "余震", "edge": lat2 > hw * (1.0 - _edge_w()), "stun": st})
		if not sh.after:
			all_done = false
	return all_done


## 维什戴尔 v2（ult/wd_fx_v2，缺省 1；pixfx，docs/199 §7.9）：每发炮弹 = 她原有的红色尖晶爆裂帧条（fx_wisadel_cannon，随机大小 / 转角 / 镜像 / 偏移 / 起爆错开；Codex 爆炸关键帧缺高光、用户说风格不一致，已撤）
## + 弹坑（fx_ws_crater 4 种按落点哈希挑）留地上 + 红色粒子帧条（用户 10-30：红色是她的主题色，爆炸着红）；余震 = 一下震 + 碎石掀起。判定 / 时序不动
static func _wd_v3() -> bool:   # 打击感（10-31，pixfx §6.6）：第一排冲击帧 + 逐帧烟尘；0 = 10-30 版
	return Bal.v("ult/wd_fx_v3", 1.0) > 0.0


static func _wd_v2(u) -> bool:
	return Bal.v("ult/wd_fx_v2", 1.0) > 0.0 and u.fx_ready("fx_ws_crater")


## 只改颜色（docs/274 §8，11-06 用户「更喜欢原版」）：开关 ult/px_plane_wisadel（缺省 0）。画面、节奏、体量、音效全部同原版，
## 只把颜色对齐到普攻 / 技能定稿的黑红（偏橙血红 + 亮橙红热芯 + 带红的近黑，紫色去掉）：爆裂 / 炮口帧条换 tools/ult_wd_recolor.py 重配色的 _br 版，
## 预兆环、天降拖线、尘、火星、粒子改同一套色；防闪眼：每发粒子团 60 → WD_PARTS。纯画面，不碰判定 / 时序 / 随机数
const WD_RED := Color("#c41e18")


const WD_HOT := Color("#ffa868")


const WD_SPARK := Color("#f04a24")


const WD_DUST := Color(0.95, 0.72, 0.68)


const WD_PARTS := 36


static func _wdc() -> bool:
	return Bal.v("ult/px_plane_wisadel", 0.0) > 0.0

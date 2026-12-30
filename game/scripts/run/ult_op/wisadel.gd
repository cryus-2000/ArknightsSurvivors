## docs/415 第 5 步：wisadel 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const WDP = preload("res://scripts/run/ult_wd_proto.gd")   # 「更华丽」那几样画面：蓄力锁定 + 终爆（docs/353）；只有她用，跟着这个文件读


# ================================================================ 维什戴尔（§4.10）：架炮后仰，向指定方向一排排地毯式炮击（6 排 × 3 发），每处 0.35 秒后余震
## 每发炮弹（docs/199 §7.9）= 她原有的红色尖晶爆裂帧条（随机大小 / 转角 / 镜像 / 偏移 / 起爆错开；Codex 爆炸关键帧缺高光、用户说风格不一致，已撤）
## + 弹坑（fx_ws_crater 4 种按落点哈希挑）留地上 + 红色粒子帧条（用户 10-30：红色是她的主题色，爆炸着红）；余震 = 一下震 + 碎石掀起。
## 配色对齐普攻 / 技能定稿的黑红（docs/274 §8：偏橙血红 + 亮橙红热芯 + 带红的近黑；11-06 用户「更喜欢原版」→ 只改颜色，画面、节奏、体量、音效同原版）：
## 爆裂 / 炮口帧条用 tools/ult_wd_recolor.py 重配色的 _br 版


## 排间隔 / 余震延迟：草案 0.12 / 0.45 秒；瞬发型时长上限 1.2 秒，缩到 0.1 / 0.35。带宽 840、第一排落在她脚边稍后（与斯卡蒂同理放大一点）
static func _wd_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var n: Vector2 = d.orthogonal()
	var rows: int = int(Bal.v("ult/wd_rows", 6.0))
	var rr: float = Bal.v("ult/wd_shell_r", 175.0)
	var hw: float = Bal.v("ult/wd_w", 840.0) * 0.5
	var shells: Array = []   # 每排 3 发：{p, t}
	var t0: float = Bal.v("ult/wd_t0", 0.15) + WDP.CHARGE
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
	WDP.warm(u)
	# 聚能 + 锁定 + 开炮 + 粗弹道
	WDP.charge_lock(u, o, d, shells, t0 - 0.1)
	# 炮口：她身前一团火光
	u.strip("fx_cannon_burst_br", o.pos + d * 40.0 + Vector2(0, -20), {"sc": 2.0, "delay": t0 - 0.1})
	return {"fire_t": t0 - 0.1, "vs": PF.vseed(u, o.pos), "d": d, "n": n, "o0": o.pos, "hw": hw, "rr": rr, "shells": shells, "mseg": {}, "aseg": {}, "delay": Bal.v("ult/wd_after_t", 0.35),
		"ember": rt == "ash", "main": 0.6 if rt == "mark" else Bal.v("ult/wd_main", 0.7), "no_ring": true}


static func _wd_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var n: Vector2 = a.n
	var o0: Vector2 = a.o0
	var hw: float = a.hw
	var rr: float = a.rr
	var dl: float = a.delay
	var all_done := true
	WDP.fire_tick(u, a, t)
	var fin_k: int = a.shells.size() - 1   # 末排落地时补终爆，冲击帧挪到这一下
	for k in a.shells.size():
		var sh: Dictionary = a.shells[k]
		var ts: float = sh.t
		if not sh.done and t >= ts:
			sh.done = true   # 主爆 70%（每人一次）
			if k == fin_k:
				a["hf"] = true
				u.act["hf"] = true
				WDP.finale(u, a, a.shells, rr, float(a.vs))
			for p in sh.ps:
				var hp2: float = PF.h(p.x * 0.013 + p.y * 0.029 + float(k))
				# 用户 10-30「弹坑的分布和大小可以没那么规则」：画面位置按哈希偏 ≤ 0.4 rr、大小 0.65–1.45 倍（判定仍在 p）
				var rk: float = 0.65 + 0.8 * PF.h(hp2 * 31.0)
				var pv: Vector2 = p + Vector2.from_angle(PF.h(hp2 * 17.0) * TAU) * rr * 0.4 * PF.h(hp2 * 23.0)
				var bdl: float = 0.14 * PF.h(hp2 * 41.0)   # 画面起爆错开一点（判定不变），预审报网格齐爆重复
				# 用户 10-30「跟原本的特效风格不一致、缺少高光」：主体回到她自己的红色尖晶爆裂帧条，只加随机大小 / 转角 / 镜像 / 偏移 / 起爆错开；
				# 「蓝环可以去掉」→ fx_wd_cannon = fx_wisadel_cannon 去掉蓝色像素
				u.strip("fx_wd_cannon_br", pv, {"sc": 1.9 * rk, "ang": (hp2 - 0.5) * 1.2, "sx": -1.0 if PF.h(hp2 * 7.0) < 0.5 else 1.0,
					"delay": 0.0 if k == 0 else bdl})
				if PF.h(hp2 * 59.0) < 0.6:   # 逐帧烟尘（焦灰带一点红），约六成炮弹，往远离她的方向飘
					PF.dust(u, pv + Vector2.from_angle(hp2 * TAU) * rr * 0.3, 190.0 * rk, bdl + 0.06, hp2 * 70.0, (pv - o0).normalized() * 50.0, WD_DUST)
				u.strip("fx_ws_crater", pv, {"layer": "back", "f": int(hp2 * 97.0) % 4, "sc": rr * 1.1 * rk / 120.0, "ang": hp2 * 5.0, "life": dl + 3.4, "fade": 1.2,
					"col": Color(1.0, 0.75, 0.72), "col1": Color(0.6, 0.55, 0.55), "cold": 0.6})   # 弹坑是焦黑地面，只带一点红余烬（整片染红会糊满屏）
				if hp2 < 0.35:   # 粒子圆团每发都放会排成一格格（预审报重复），只给约三分之一的炮弹、缩小
					PF.particles(u, pv, WD_PARTS, "ult_burst_s", [WD_SPARK], bdl, hp2 * 50.0, rr * 0.7 * rk)
				# docs/429 第 5 项：每发的碎点（_spray）删了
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
			for p in sh.ps:
				# 余震：一下震 + 弹坑周围碎石掀起 + 尘，不画余震圆环
				u.shake(3.0, 0.12)
				PF.heave(u, p, rr * 0.9, p.x * 0.01 + float(k), 0.0, Color.WHITE, 70.0)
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


const WD_SPARK := Color("#f04a24")


const WD_DUST := Color(0.95, 0.72, 0.68)


const WD_PARTS := 36

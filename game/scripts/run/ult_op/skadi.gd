## docs/415 第 5 步：skadi 的终结技招式（由 ult_moves_b.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_b.gd"

const SDP = preload("res://scripts/run/ult_px_sd.gd")   # 斯卡蒂「斩浪」转平面画面（docs/246 §16；只画）；只有她用，跟着这个文件读


# ================================================================ 斯卡蒂「斩浪」（§4.6；用户 10-31 选分镜 A，docs/199 §7.16；转平面 docs/246 §16）
## 劈下顿一下 → 身前立起一堵卷浪压着往前滚（0.8 秒推过屏幕）→ 浪头到 ult/sd_crash_x（520，屏内）时一剑把浪从中间劈开、炸成水爆（用户 10-31「再来个劈开巨浪爆炸收尾」）：
## 顿帧 + 冲击帧。整招画面由 run/ult_px_sd.gd 按这里报的时刻（SDP.ev）贴，这个文件只留玩法、顿帧、震屏和冲击帧；浪头判定照旧推到 L


## 带宽 920，从身后 200 起推到屏外（§3.2 草案 820 / 60；10-30 对齐表：判定改成与画面一致的矩形后放宽，
## 屏内小怪 / 朝上瞄时 500 处精英都罩得到，见 docs/199 §7）
static func _sd_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var hw: float = Bal.v("ult/sd_w", 920.0) * 0.5
	var waves: Array = [[Bal.v("ult/sd_t0", 0.15), 1.0]]
	if rt == "wave":   # 跃浪：浪分两道（第二道 0.3 秒后、各 55%），宽为缺省的 380 / 410（原 760 对 820）
		hw *= 380.0 / 410.0
		waves = [[0.15, 0.55], [0.45, 0.55]]
	o.face_to(d.angle())
	o.play_vis_anim("attack")
	SDP.ev(u, "start", {"o0": o.pos, "d": d})
	var ws: Array = []
	for w in waves:
		ws.append({"t0": float(w[0]), "frac": float(w[1]), "seg": {}, "done": false})
	return {"o0": o.pos, "d": d, "n": d.orthogonal(), "hw": hw, "back": Bal.v("ult/sd_back", 200.0), "L": Bal.v("ult/sd_len", 1500.0),
		"T": Bal.v("ult/sd_push", 0.8) * (0.8 if waves.size() > 1 else 1.0), "slash": false, "sseg": {}, "waves": ws,
		"surge": rt == "surge", "surged": false, "no_ring": true}


static func _sd_step(u, a: Dictionary, o) -> bool:
	var t: float = a.t
	var o0: Vector2 = a.o0
	var d: Vector2 = a.d
	var n: Vector2 = a.n
	var hw: float = a.hw
	var back: float = a.back
	var L: float = a.L
	var T: float = a.T
	if not a.slash and t >= 0.12:
		a.slash = true   # 下劈：前方 200 内 30%（劈中的人浪头只再吃 70%）
		var sc: Vector2 = o0 + d * 110.0
		for e in u.in_circle(sc, 210.0):
			a.sseg[int(e.id)] = true
			_hit(u, a, o, e, Bal.v("ult/sd_slash", 0.3), {"src": "下劈", "edge": e.pos.distance_to(sc) > 210.0 * (1.0 - _edge_w())})
			SDP.ev(u, "hit", {"e": e})   # 转平面：记下被打中的怪，冲击环扫到时补崩解（只画）
		u.g.vfx.stop(Bal.v("ult/sd_cut_stop", 0.06), "ult", true)   # 劈下那一下顿住
		SDP.ev(u, "cleave", {})
		o.screen_shake(0.6)
	var all_done := true
	for w in a.waves:
		if bool(w.done):
			continue
		all_done = false
		var t0: float = w.t0
		if t < t0:
			continue
		var k: float = clampf((t - t0) / T, 0.0, 1.0)
		var F: float = -back + (L + back) * k * (1.35 - 0.35 * k)   # 先快后略缓
		var fp: Vector2 = o0 + d * F
		if not a.get("rolled", false):
			a["rolled"] = true   # 用户 10-31「只有一道巨浪」：跃浪路线第二道不画、也不劈
			w["pxroll"] = true
		if w.get("pxroll", false) and not w.get("crashed", false) and F >= minf(L, Bal.v("ult/sd_crash_x", 520.0)):
			w["crashed"] = true   # 劈浪：画面（预备 → 爆点 → 冲击环 → 落水水爆）由 ult_px_sd 贴
			u.g.vfx.stop(Bal.v("ult/sd_crash_stop", 0.08), "ult", true)
			if Bal.v("ult/sd_crash_hf", 1.0) > 0.0:   # 11-01 细调：劈浪那一下是全招最该爆的一拍 → 冲击帧
				PF.hf_on(u, a)
			SDP.ev(u, "crash", {})
		# 浪头：前沿扫过的敌人各吃一次（下劈打过的只吃 70%，其余吃满这一道）；小怪推 400、精英 240
		# 判定按画面的矩形水体（身后 back 到浪头前沿 +20）：in_band 两端是半圆，原来身后多罩一个半径 hw 的半圆、浪头前方 hw 内也提前挨打
		var full: float = float(w.frac)
		for e in u.in_band(o0 - d * back, fp, hw):
			if w.seg.has(int(e.id)):
				continue
			var rel: Vector2 = e.pos - o0
			var al: float = rel.dot(d)
			if al < -back - 1.0 or al > F + 20.0:
				continue
			w.seg[int(e.id)] = true
			var fr: float = full - (Bal.v("ult/sd_slash", 0.3) if a.sseg.has(int(e.id)) and a.waves.size() == 1 else 0.0)
			_hit(u, a, o, e, fr, {"src": "浪头", "edge": absf(rel.dot(n)) > hw * (1.0 - _edge_w()), "kb": _kb_for(e, d, 400.0, 240.0)})
			SDP.ev(u, "hit", {"e": e})
		if k >= 1.0:
			w.done = true
	if a.surge and not a.surged and all_done:
		a.surged = true   # 涌潮：浪推到终点（屏边）卷成水环再炸一次（打所有浪打过的人里在水环内的，额外 25%）
		var ec: Vector2 = o0 + d * minf(L, 640.0)
		for e in u.in_circle(ec, 200.0):
			_hit(u, a, o, e, 0.25, {"src": "涌潮", "edge": e.pos.distance_to(ec) > 170.0})
		SDP.ev(u, "surge", {"c": ec})
	return all_done and (not a.surge or a.surged)

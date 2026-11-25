## docs/415 第 5 步：suzuran 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


# ================================================================ 铃兰（§4.14）：忍冬在她身旁现身 → 化白光瞬身斩出 → 停半拍 → 斩痕爆裂


static func _su_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var hw: float = Bal.v("ult/su_w", 1000.0) * 0.5
	var L: float = Bal.v("ult/su_len", 900.0)
	var bk: float = Bal.v("ult/su_back", 160.0)   # 斩痕带从队长身后 bk 起（10-30 对齐 §3.4：原 60）
	var side: Vector2 = o.pos + d.orthogonal() * -48.0 + d * -10.0
	var tp: float = Bal.v("ult/su_appear", 0.3)
	var col: Color = u._col(o)
	var fe: float = 0.68 if rt == "hearth" else 0.8
	var a := {"org": o.pos, "side": side, "d": d, "hw": hw, "L": L, "bk": bk, "tp": tp, "stall": Bal.v("ult/su_stall", 0.3),
		"pf": 1.0 - fe - (0.12 if rt == "hearth" else 0.0), "ef": fe, "pseg": {}, "eseg": {}, "dashed": false, "boom": false,
		"seal": rt == "seal", "hearth": rt == "hearth", "ht": 0, "hseg": [{}, {}, {}]}
	o.face_to(d.angle())
	if FC.sz_v2(u):   # 斩痕 v2：忍冬本体走路进场 + 拔刀（缺帧条时白光人形）+ 连续冷色斩痕（ult/sz_fx_v2）
		a["v2"] = true
		if FC.sz_body(u):   # 本体版：现身 → 停半拍 → 化光闪出，时序同原来（ult/su_appear 0.3，用户 10-31 去掉走路）
			a.tp = FC.sz_tp()
		FC.sz_start(u, a, side, float(a.tp))
		return a
	# 忍冬：程序剪影（白光人形 + 狐耳 + 刀 + 三条尾巴），淡入
	var gold: Color = col.lerp(Color.WHITE, 0.2)
	u.shape({"kind": "circle", "c": side + Vector2(0, -36), "r": 54.0, "col": COL_LIGHT, "fill": 0.22, "life": tp + 0.05})
	_ring(u, side + Vector2(0, -36), 60.0, 20.0, gold, tp, 3.0)
	for k in 3:
		var ta: float = PI * 0.5 + (k - 1) * 0.5
		u.shape({"kind": "sector", "c": side + Vector2(0, -14), "r": 34.0, "a": ta + PI * 0.15, "half": 0.16, "col": gold, "fill": 0.55, "life": tp + 0.05})
	u.shape({"kind": "blade", "a": side + Vector2(0, -2), "b": side + Vector2(0, -60), "w": 15.0, "col": COL_LIGHT, "glow": gold, "life": tp + 0.05, "grow": 0.12})
	u.shape({"kind": "circle", "c": side + Vector2(0, -68), "r": 9.0, "col": COL_LIGHT, "fill": 0.95, "life": tp + 0.05})
	u.shape({"kind": "blade", "a": side + Vector2(-5, -73), "b": side + Vector2(-11, -88), "w": 5.0, "col": COL_LIGHT, "glow": gold, "life": tp + 0.05})
	u.shape({"kind": "blade", "a": side + Vector2(5, -73), "b": side + Vector2(11, -88), "w": 5.0, "col": COL_LIGHT, "glow": gold, "life": tp + 0.05})
	u.shape({"kind": "line", "a": side + Vector2(6, -40) + d * 4.0, "b": side + Vector2(0, -40) + d * 46.0, "w": 2.5, "col": COL_LIGHT, "life": tp + 0.05})
	u.shape({"kind": "dots", "c": side + Vector2(0, -36), "r": 70.0, "n": 10, "col": gold, "life": tp})
	return a


static func _su_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var org: Vector2 = a.org
	var d: Vector2 = a.d
	var hw: float = a.hw
	var L: float = a.L
	var tp: float = a.tp
	var bk: float = a.bk
	var col: Color = u._col(o)
	var gold: Color = col.lerp(Color.WHITE, 0.2)
	var hc: float = hw * _band_core()
	var tb: float = tp + float(a.stall)
	var v2: bool = a.has("v2")
	if v2:
		FC.sz_appear(u, a, t, tp)   # 本体版整段都要逐帧（拔刀 / 收刀跨过瞬身时刻）
	if t < tp:
		return false
	if not a.dashed and v2:
		a.dashed = true
		FC.sz_dash(u, a, a.side, org + d * L, float(a.stall))
		for e in _in_rect(u, org, d, -bk, L, hw):
			_once(u, a, o, a.pseg, e, float(a.pf), {"src": "瞬身", "stun": 0.3, "pre": true, "edge": absf(_loc(e.pos, org, d).y) > hc})
	if not a.dashed:
		a.dashed = true
		var side: Vector2 = a.side
		var tip: Vector2 = org + d * L
		# 瞬身：一道白光贯穿，留下细长斩痕（停到炸开）
		u.shape({"kind": "blade", "a": side, "b": tip, "w": 26.0, "col": COL_LIGHT, "glow": gold, "grow": 0.04, "life": 0.14})
		u.shape({"kind": "line", "a": side, "b": tip, "w": 3.0, "col": COL_LIGHT, "life": float(a.stall) + 0.1})
		for j in 2:
			var lat: float = 14.0 * (1 if j == 0 else -1)
			u.shape({"kind": "line", "a": side + d.orthogonal() * lat, "b": tip + d.orthogonal() * lat, "w": 1.5, "col": gold, "life": float(a.stall) + 0.05})
		for k in 12:
			var p: Vector2 = side.lerp(tip, (k + 0.5) / 12.0)
			u.shape({"kind": "dots", "c": p, "r": 26.0, "n": 4, "col": COL_LIGHT, "life": 0.25, "delay": 0.01 * k})
		for e in _in_rect(u, org, d, -bk, L, hw):
			_once(u, a, o, a.pseg, e, float(a.pf), {"src": "瞬身", "stun": 0.3, "pre": true, "edge": absf(_loc(e.pos, org, d).y) > hc})
	if not a.boom and t >= tb:
		a.boom = true
		o.play_vis_anim("attack")
		o.screen_shake(0.7)
		# 斩痕爆裂：沿斩痕一串白光爆点 + 横贯带宽的交叉斩
		var n: int = 0 if v2 else 10
		if v2:
			a["hf"] = true   # 冲击帧：斩痕爆裂那一下（这一刀进剪影）
			u.act["hf"] = true
			FC.sz_boom(u, a, org, d, bk, L, hw)
		else:
			u.shape({"kind": "band", "a": org - d * bk, "b": org + d * L, "w": hw * 2.0, "col": COL_LIGHT, "fill": 0.2, "life": 0.3})
		for k in n:
			var x: float = lerpf(30.0 - bk, L - 30.0, (k + 0.5) / n)
			var p: Vector2 = _w(org, d, x, 0.0)
			var dl: float = 0.012 * k
			u.shape({"kind": "circle", "c": p, "r": 90.0, "col": COL_LIGHT, "fill": 0.55, "life": 0.22, "delay": dl})
			_ring(u, p, 150.0, 30.0, gold, 0.3, 6.0, dl)
			var sg: float = 1.0 if k % 2 == 0 else -1.0
			var cd: Vector2 = d.orthogonal().rotated(0.45 * sg)
			u.shape({"kind": "blade", "a": p - cd * hw * 1.02, "b": p + cd * hw * 1.02, "w": 9.0, "col": COL_LIGHT, "glow": gold, "grow": 0.04, "life": 0.24, "delay": dl})
		if not v2:
			u.shape({"kind": "line", "a": org + d * L, "b": org - d * bk, "w": 6.0, "col": gold, "life": 0.2, "delay": 0.15})   # 白光收回
		var st: float = Bal.v("ult/su_seal", 1.0) if a.seal else 0.0
		for e in _in_rect(u, org, d, -bk, L, hw):
			var opt := {"src": "斩痕", "edge": absf(_loc(e.pos, org, d).y) > hc}
			if st > 0.0:
				opt["stun"] = st * (0.5 if e.elite else 1.0)
			if _once(u, a, o, a.eseg, e, float(a.ef), opt) and not e.dead:
				g.enemies_sys.lite_slow(e, Bal.v("ult/su_slow", 0.4), Bal.v("ult/su_slow_t", 4.0))
	if a.hearth:   # 围炉：斩痕留 3 秒狐火（每秒 4%）
		while int(a.ht) < 3 and t >= tb + 1.0 * (int(a.ht) + 1):
			var i: int = int(a.ht)
			a.ht = i + 1
			for k in 8:
				var p: Vector2 = _w(org, d, lerpf(60.0 - bk, L - 60.0, (k + 0.5) / 8.0), hw * 0.4 * (1.0 if (k + i) % 2 == 0 else -1.0))
				u.shape({"kind": "dots", "c": p, "r": 60.0, "n": 7, "col": COL_AMBER, "life": 0.8})
			for e in _in_rect(u, org, d, -bk, L, hw):
				_once(u, a, o, a.hseg[i], e, 0.04, {"src": "狐火", "edge": absf(_loc(e.pos, org, d).y) > hc})
		return int(a.ht) >= 3
	return t >= tb + 0.25

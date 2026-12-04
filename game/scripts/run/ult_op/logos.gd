## docs/415 第 5 步：logos 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


const COL_INK := Color(0.3, 0.32, 0.85)


# ================================================================ 逻各斯（§4.15）：面前长方形咒域 → 区域内敌人头顶咒文标记 → 一词念出、标记同时爆裂（处决 / 清矩形内弹幕）


## 用户 10-31「方形面积和边缘那一圈咒文都很奇怪」（开关 ult/lo_circ 缺省 1；0 = 原长方形咒域）：
## 判定与画面改成她面前一个圆（圆心在瞄准方向 ult/lo_off 处、半径 ult/lo_cr，按 ult_bench --area 定到标准面积 950 千平方像素 ±15%，docs/199 §5.10）；
## 不画边框 / 咒文带 / 分隔线；圆里一层淡墨、边缘几团墨渍；「删去」的墨线改成横贯圆的弦。处决 / 安魂 / 清弹 / 转喻 / 墓志铭照旧，只是改按圆判
static func _lo_circ() -> bool:
	return Bal.v("ult/lo_circ", 1.0) > 0.0


static func _lo_in(a: Dictionary, p: Vector2) -> bool:
	if a.get("circ", false):
		return p.distance_to(Vector2(a.cc)) <= float(a.cr)
	var l: Vector2 = _loc(p, a.org, a.d)
	return l.x >= -float(a.bk) and l.x <= float(a.L) and absf(l.y) <= float(a.hw)


static func _lo_targets(u, a: Dictionary) -> Array:
	if a.get("circ", false):
		return u.in_circle(Vector2(a.cc), float(a.cr))
	return _in_rect(u, a.org, a.d, -float(a.bk), float(a.L), float(a.hw))


static func _lo_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var hw: float = Bal.v("ult/lo_w", 920.0) * 0.5
	var L: float = Bal.v("ult/lo_len", 900.0)
	var bk: float = Bal.v("ult/lo_back", 160.0)   # 咒域从队长身后 bk 起（10-30 对齐 §3.4：原 60）
	var org: Vector2 = o.pos
	var tm: float = Bal.v("ult/lo_mark", 0.5)
	var v4: bool = _lo_circ() and Bal.v("ult/lo_fx_v4", 1.0) > 0.0 and u.fx_ready(LO_GLYPH[0])   # 用户 10-31「咒文慢慢出现 → 一起真空压缩爆炸」
	if v4:
		tm = Bal.v("ult/lo_mark_v4", 1.2)   # 咒文慢慢浮现：结算推迟到 1.2 秒（份额不变）
		u.world_hush(tm + 0.5)   # 时停：配乐低通压成寂静、别的音效一起压低（用户 11-01「JoJo『世界』时停」，docs/205 §4.10），爆开时弹回
		u.invert_wave(o.pos)   # 以她为中心扩散的反色 / 去色波（ult/lg_invert_wave）
	var col: Color = u._col(o)
	var p0: Vector2 = _w(org, d, -bk, -hw)
	var p1: Vector2 = _w(org, d, L, -hw)
	var p2: Vector2 = _w(org, d, L, hw)
	var p3: Vector2 = _w(org, d, -bk, hw)
	var v2: bool = _lo_v2(u)
	var v3: bool = v2 and Bal.v("ult/lo_fx_v3", 1.0) > 0.0   # 「删去」粗稿（§7.11）
	var vs: float = PF.vseed(u, org)
	var circ: bool = _lo_circ()
	var cc: Vector2 = org + d * Bal.v("ult/lo_off", 330.0)
	var cr: float = Bal.v("ult/lo_cr", 550.0)
	var a0 := {"circ": circ, "cc": cc, "cr": cr, "org": org, "d": d, "bk": bk, "L": L, "hw": hw}
	if circ and not v4:
		_lo_ink_area(u, cc, cr, tm, vs)
	if v4:
		u.shape({"kind": "nop", "c": org, "desat": 0.55, "din": 0.4, "dout": 0.6, "life": tm + 0.7})   # 慢慢褪色 = 时间停住
	# 咒域：矩形描边 + 底色 + 两条长边的咒文条（fx_logos_script 拼接）+ 横向分隔线
	if not circ:
		u.shape({"kind": "band", "a": org - d * bk, "b": org + d * L, "w": hw * 2.0, "col": COL_INK, "fill": 0.16, "life": tm + 0.1})
	if circ:
		pass
	elif v2:
		_lo_field_v2(u, [p0, p1, p2, p3], tm, vs)
	for pr in ([] if v2 or circ else [[p0, p1], [p1, p2], [p2, p3], [p3, p0]]):
		u.shape({"kind": "line", "a": pr[0], "b": pr[1], "w": 3.0, "col": col.lerp(Color.WHITE, 0.3), "life": tm + 0.1})
	if not v2 and not circ:
		u.tiles_line("fx_logos_script", p0 + d.orthogonal() * 14.0, p1 + d.orthogonal() * 14.0, {"loop": true, "life": tm + 0.1})
		u.tiles_line("fx_logos_script", p3 - d.orthogonal() * 14.0, p2 - d.orthogonal() * 14.0, {"loop": true, "life": tm + 0.1})
	for k in (0 if v3 or circ else 4):
		var x: float = lerpf(-bk, L, (k + 1) / 5.0)
		u.shape({"kind": "line", "a": _w(org, d, x, -hw), "b": _w(org, d, x, hw), "w": 1.5, "col": Color(col, 0.6), "life": tm, "delay": 0.05 * k})
	if v3 and not v4:
		_lo_erase_v3(u, org, d, hw, L, bk, tm, vs, a0)
	# 标记（头顶咒文，fx_logos_glyph 画入 0–3；同屏至多 ult/lo_mark_fx 个，伤害照打每一个）
	var marks: Array = []
	var cap: int = int(Bal.v("ult/lo_mark_fx", 40.0))
	for e in _lo_targets(u, a0):
		if marks.size() >= cap:
			break
		var mp: Vector2 = e.pos + Vector2(0, -float(e.get("r", 10.0)) - 20.0)
		if v4:   # 每只头顶一枚萨卡兹咒印，按离她远近错开 0–0.4 秒依次浮现、在 tm 内慢慢长到位
			var dl: float = 0.4 * clampf(e.pos.distance_to(org) / (cr * 2.0), 0.0, 1.0)
			marks.append({"e": e, "s": _lo_glyph(u, mp + Vector2(0, -10), 62.0, tm - dl, vs + marks.size() * 1.3, {"sc1d": (tm - dl) * 0.8, "fade": 0.05, "delay": dl, "col": _lo_c(Color(1.3, 1.2, 1.45, 1.0), "mark")})})
			continue
		marks.append({"e": e, "s": {"c": mp} if v3 else _lo_glyph(u, mp, 48.0, tm, vs + marks.size() * 1.3) if v2 else u.strip("fx_logos_glyph", mp, {"seg": [0, 3], "fps": 9.0, "life": tm, "sc": 1.2})})
	o.face_to(d.angle())
	return {"org": org, "d": d, "hw": hw, "L": L, "bk": bk, "tm": tm, "marks": marks, "seg": {}, "boom": false, "v2": v2, "v3": v3, "v4": v4, "vs": vs, "circ": circ, "cc": cc, "cr": cr,
		"mf": 0.9 if rt == "epitaph" else 1.0, "meto": rt == "metonymy", "epi": rt == "epitaph", "big": [], "bseg": {}, "mseg": {}}


static func _lo_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var org: Vector2 = a.org
	var d: Vector2 = a.d
	var hw: float = a.hw
	var L: float = a.L
	var bk: float = a.bk
	var col: Color = u._col(o)
	var hc: float = hw * _band_core()
	for mk in a.marks:
		if not mk.e.dead:
			mk.s.c = mk.e.pos + Vector2(0, -float(mk.e.get("r", 10.0)) - 20.0)
	if not a.boom and t >= float(a.tm):
		a.boom = true
		o.play_vis_anim("attack")
		o.screen_shake(0.6)
		if a.v4:
			_lo_implode_v4(u, a)
		elif a.circ:   # 句点：整片抹白一下（不爆）
			u.shape({"kind": "circle", "c": a.cc, "r": float(a.cr), "col": Color(0.8, 0.79, 0.76), "fill": 0.16, "life": 0.15})   # 预审：抹白别发白
		elif a.v3:
			u.shape({"kind": "band", "a": org - d * bk, "b": org + d * L, "w": hw * 2.0, "col": Color(0.96, 0.95, 0.9), "fill": 0.32, "life": 0.2})
		else:
			u.shape({"kind": "band", "a": org - d * bk, "b": org + d * L, "w": hw * 2.0, "col": col.lerp(Color.WHITE, 0.5), "fill": 0.22 if a.v2 else 0.35, "life": 0.25})
		if a.v2 and not a.v3 and not a.circ:
			_lo_boom_v2(u, a, org, d, hw, L, bk)
		for k in (0 if a.v2 or a.circ else 6):   # 一词念出：咒文从队长往矩形尽头横扫
			var x: float = lerpf(-bk, L, (k + 0.5) / 6.0)
			u.shape({"kind": "line", "a": _w(org, d, x, -hw), "b": _w(org, d, x, hw), "w": 5.0, "col": Color.WHITE, "life": 0.18, "delay": 0.02 * k})
		for mk in ([] if a.v2 else a.marks):
			var p: Vector2 = mk.s.c
			u.strip("fx_logos_glyph", p, {"seg": [3, 5], "fps": 14.0, "sc": 1.5})
		var thr: float = u.ref_hp() * Bal.v("ult/lo_exec", 2.0)
		var nexe := 0
		var nmeto := 0
		var ninks := 0
		for e in _lo_targets(u, a):
			var edge: bool = e.pos.distance_to(Vector2(a.cc)) > float(a.cr) * _core() if a.circ else absf(_loc(e.pos, org, d).y) > hc
			var frac: float = a.mf
			var exe: bool = _minion(e) and float(e.hp) < thr   # 处决按生命阈值，外缘也算（§3.3：和小怪档同一档）
			if exe:   # 处决：按她的生命直接补满（照亮的 1.25 折扣也补回）
				frac = maxf(frac, float(e.hp) / maxf(1.0, u.budget(e, edge) * u.build_mult(o)) * 1.3)
			var pos: Vector2 = e.pos
			_once(u, a, o, a.seg, e, frac, {"src": "处决" if exe else "咒文", "edge": edge})
			if e.dead and a.v3 and not a.v4 and ninks < 18:   # 被划掉的化墨迹散开
				ninks += 1
				PF.particles(u, pos, 60, "ult_burst_s", [Color(0.08, 0.08, 0.1), Color(0.2, 0.19, 0.22)], 0.0, float(a.vs) + ninks * 2.7, 55.0)
			if e.dead:
				if exe:
					nexe += 1
					if not a.v3:
						u.shape({"kind": "dots", "c": pos, "r": 22.0, "n": 6, "col": Color(0.25, 0.25, 0.3), "life": 0.5})   # 化灰
						u.shape({"kind": "line", "a": pos + Vector2(0, 8), "b": pos + Vector2(0, -46), "w": 3.0, "col": col.lerp(Color.WHITE, 0.6), "life": 0.16})
					if a.meto and nmeto < 10:   # 转喻：溢出伤害转给矩形外最近一名敌人
						var tg = _lo_outside(u, a, pos)
						if tg != null:
							nmeto += 1
							u.shape({"kind": "line", "a": pos, "b": tg.pos, "w": 2.0, "col": COL_INK.lerp(Color.WHITE, 0.4), "life": 0.15})
							_hit(u, a, o, tg, 0.25, {"src": "转喻", "edge": true})
					if a.epi and nexe % 5 == 0:   # 墓志铭：每处决 5 名留一枚大咒文，1 秒后爆开
						a.big.append({"p": pos, "t": t + 1.0})
						if a.v2:
							_lo_glyph(u, pos + Vector2(0, -10), 70.0, 1.0, float(a.vs) + nexe, {"sc1d": 1.0})
						else:
							u.strip("fx_logos_glyph", pos + Vector2(0, -10), {"seg": [0, 3], "fps": 4.0, "sc": 2.6, "life": 1.0})
			elif not e.boss:
				e["requiem"] = Bal.v("ult/lo_requiem", 8.0)   # 安魂（受到的法术伤害 +15%）
		for bl in g.ebullets:   # 只清矩形内的敌方弹幕
			if float(bl.get("life", 0.0)) <= 0.0:
				continue
			if _lo_in(a, bl.pos):
				bl.life = 0.0
	for b in a.big:
		if not b.get("done", false) and t >= float(b.t):
			b["done"] = true
			_ring(u, b.p, 100.0, 20.0, col.lerp(Color.WHITE, 0.4), 0.3, 6.0)
			u.shape({"kind": "circle", "c": b.p, "r": 100.0, "col": COL_INK, "fill": 0.4, "life": 0.2})
			for e in u.in_circle(b.p, 100.0):
				_once(u, a, o, a.bseg, e, 0.1, {"src": "墓志铭"})
	var tend: float = float(a.tm) + 0.15
	for b in a.big:
		tend = maxf(tend, float(b.t) + 0.05)
	return a.boom and t >= tend


## ---- 逻各斯 pixfx（docs/199 §7.10，开关 ult/lo_fx_v2 缺省 1；0 = 细线描边 + 咒文拼接 + 旧标记版）
## 审阅 10-30「连续边框加萨卡兹字样的符文带，不要火柴人」：边框 = fx_lo_rune（三条符文带横向拼成一张、按周长接着截）沿矩形四边连续铺一整圈，
## 从队长身后一角起依次显现（像被写出来）；四角各一枚大咒印 fx_lo_glyph1–4 慢转；敌人头顶标记 = 萨卡兹字咒印（同一组，按序号挑字）从小长到位；
## 一词念出 = 一道横跨咒域的符文带从队长扫到尽头 + 各标记扫到时放大闪亮、碎成紫色像素粒子。判定 / 时序 / u.hit / 清弹不动
const LO_RUNE := "fx_lo_rune"


const LO_GLYPH := ["fx_lo_glyph1", "fx_lo_glyph2", "fx_lo_glyph3", "fx_lo_glyph4"]


const LO_VIO := Color(0.72, 0.62, 1.0)


## ult/px_plane_logos（docs/258 §9，11-06 用户批准后缺省 1）：只换配色——原版紫换成本次定稿的逻各斯配色（同 fx_pxplane LG_C：#28355f #495694 #6a78ca #8c99ff #b4bdff #dce0ff #ffffff，点缀紫 #a487ff）。
## 画面 / 节奏 / 体量 / 音效 / 判定一概不动；原版默认路径（圆形咒域 + 真空压缩爆炸）里没有笔直的符文条（矩形咒域的符文带只在 ult/lo_circ = 0 时出现），不用改
const LOPX := {"vio": Color("#8c99ff"), "pale": Color("#dce0ff"), "ring_in": Color("#b4bdff"), "ring": Color("#8c99ff"), "ring_dk": Color("#6a78ca"), "ring_cool": Color("#495694"),
	"ember": Color("#495694"), "dust": Color(0.3, 0.34, 0.5), "acc": Color("#a487ff"), "mark": Color(1.1, 1.6, 1.55, 1.0), "seal": Color(0.9, 1.25, 1.2, 0.95)}


static func _lo_px() -> bool:
	return Bal.v("ult/px_plane_logos", 0.0) > 0.0


## 原版色 → 新配色（开关关着时原样返回）
static func _lo_c(orig: Color, key: String) -> Color:
	return LOPX[key] if _lo_px() else orig


static func _lo_v2(u) -> bool:
	return Bal.v("ult/lo_fx_v2", 1.0) > 0.0 and u.fx_ready(LO_RUNE) and u.fx_ready(LO_GLYPH[0])


## 一枚咒印：w = 世界宽；从 0.5 倍在 opt.sc1d 秒内长到位；opt.spin 时画在地面层慢转
static func _lo_glyph(u, p: Vector2, w: float, life: float, sd: float, opt := {}) -> Dictionary:
	var name := PF.pick(u, LO_GLYPH, sd * 0.43)
	var sc: float = w / PF.tex_w(u, name) * (0.8 + 0.4 * PF.h(sd + 6.0))   # 11-01 预审「咒文等距同形」：每只大小 / 转角错开
	var s := {"ang": (PF.h(sd + 3.0) - 0.5) * 0.6, "sc": sc * 0.5, "sc1": sc, "scd": float(opt.get("sc1d", 0.12)), "life": life, "fade": float(opt.get("fade", 0.08)),
		"sx": -1.0 if PF.h(sd + 1.0) < 0.3 else 1.0, "col": opt.get("col", _lo_c(Color(1, 1, 1, 0.95), "seal")), "delay": float(opt.get("delay", 0.0))}
	if opt.has("spin"):
		s["spin"] = opt.spin
		s["layer"] = "back"
	return u.strip(name, p, s)


## 符文带一段：从 p 沿 dir 铺 len（截 fx_lo_rune 的一段，ux 起点 ux0）
static func _lo_band(u, p: Vector2, dir: Vector2, len: float, ux0: float, opt: Dictionary) -> Dictionary:
	var t: Texture2D = u._strip_tex(LO_RUNE)
	var kk: float = PF.tex_w(u, LO_RUNE) / t.get_width()
	var sc: float = float(opt.get("sc", 1.0))
	var uw: float = minf(t.get_width() - 1.0, len / (kk * sc))
	var s := {"layer": str(opt.get("layer", "back")), "ang": dir.angle(), "sc": sc, "o": Vector2(0.0, t.get_height() * 0.5),
		"ux": fposmod(ux0, maxf(1.0, t.get_width() - uw)), "uw": uw, "life": float(opt.life), "fade": float(opt.get("fade", 0.1)),
		"col": opt.get("col", Color.WHITE), "delay": float(opt.get("delay", 0.0))}
	for k in ["rev", "rev0", "v"]:
		if opt.has(k):
			s[k] = opt[k]
	return u.strip(LO_RUNE, p, s)


## 咒域边框：四边连续符文带（每段接着上一段的截取位置），从 p0（身后一角）起按周长依次写出；四角大咒印慢转
static func _lo_field_v2(u, ps: Array, tm: float, vs: float) -> void:
	var t: Texture2D = u._strip_tex(LO_RUNE)
	var kk: float = PF.tex_w(u, LO_RUNE) / t.get_width()
	var per: float = 0.0
	for i in 4:
		per += (ps[i] as Vector2).distance_to(ps[(i + 1) % 4])
	var ux: float = floorf(PF.h(vs) * t.get_width())
	var acc := 0.0
	var wt: float = minf(0.3, tm * 0.6)   # 写满一圈的时间
	for i in 4:
		var a0: Vector2 = ps[i]
		var b0: Vector2 = ps[(i + 1) % 4]
		var ln: float = a0.distance_to(b0)
		var dv: Vector2 = (b0 - a0) / ln
		var n: int = maxi(1, ceili(ln / 300.0))   # 每段 ≤ 300（贴图截段不超宽）
		for q in n:
			var l0: float = ln * q / n
			var l1: float = ln * (q + 1) / n
			_lo_band(u, a0 + dv * l0, dv, l1 - l0, ux, {"sc": 0.75, "life": tm + 0.12, "fade": 0.12, "rev": wt * (l1 - l0) / per, "delay": wt * (acc + l0) / per,
				"col": Color(1.0, 1.0, 1.0, 0.92)})
			ux += (l1 - l0) / (kk * 0.75)
		acc += ln
	for i in 4:
		_lo_glyph(u, ps[i], 64.0, tm + 0.12, vs + i * 2.9, {"spin": 1.2 * (1.0 if i % 2 == 0 else -1.0), "sc1d": 0.2, "delay": wt * 0.25 * i, "col": Color(1, 1, 1, 0.9)})


## 一词念出：一道横跨咒域的符文带从身后扫到尽头（0.16 秒）+ 各标记扫到时放大闪亮、碎成紫色像素粒子 + 冷紫短灯
static func _lo_boom_v2(u, a: Dictionary, org: Vector2, d: Vector2, hw: float, L: float, bk: float) -> void:
	var n: Vector2 = d.orthogonal()
	var sw: float = 0.16
	var spd: float = (L + bk) / sw
	for l in 2:
		_lo_band(u, org - d * (bk - 20.0 * l) - n * hw, n, hw * 2.0, PF.h(float(a.vs) + l) * 900.0,
			{"layer": "front", "sc": 1.0 - 0.25 * l, "life": sw, "fade": 0.05, "v": d * spd, "col": Color(1.1, 1.1, 1.15, 1.0 - 0.4 * l), "delay": 0.02 * l})
	u.light(org + d * (L * 0.5), maxf(L, hw) * 0.8, LO_VIO, 0.25)
	var i := 0
	for mk in a.marks:
		var p: Vector2 = mk.s.c
		var dl: float = clampf(_loc(p, org, d).x + bk, 0.0, L + bk) / spd   # 符文带扫到才炸
		_lo_glyph(u, p, 56.0, 0.18, float(a.vs) + i * 1.3, {"sc1d": 0.08, "fade": 0.12, "delay": dl, "col": Color(1.2, 1.15, 1.25)})
		if i % 2 == 0 and i < 20:   # 碎成紫色粒子：隔一个放、至多 10 团，聚怪处不堆成一片
			PF.particles(u, p, 60, "ult_burst_s", [LO_VIO, Color(0.5, 0.42, 0.9)], dl + 0.05, float(a.vs) + i * 3.0, 50.0)
		u.shapes.erase(mk.s)
		i += 1


## ---- 逻各斯「删去」粗稿（docs/199 §7.11，开关 ult/lo_fx_v3 缺省 1；0 = §7.10 符文咒域版）。用户 10-30：「做个大概的给我看看」
## 画面褪成墨色（全屏去色 0.85，ult.gd desat 图形）像一页手稿 → 空中一行萨卡兹字逐字写出（截 fx_lo_rune 单字，每字 0.07 秒）→
## 每写完一字，咒域里对应一段被一笔墨线横向划掉（fx_ir_slash 染墨黑）→ 0.5 秒（原结算时刻）落「句点」：整片抹白一下、被划掉的敌人化墨迹散开、
## 颜色 0.8 秒内慢慢回来。安静克制、不爆。时序沿用原判定（0.5 秒一次结算），逐字逐段结算要改判定，列给协调人
const LO_INK := Color(0.07, 0.07, 0.09)


static func _lo_erase_v3(u, org: Vector2, d: Vector2, hw: float, L: float, bk: float, tm: float, vs: float, ar := {}) -> void:
	var circ: bool = ar.get("circ", false)
	u.shape({"kind": "nop", "c": org, "desat": 0.85, "din": 0.12, "dout": 0.8, "life": tm + 0.95})
	var n := 6
	var t: Texture2D = u._strip_tex(LO_RUNE)
	var lw: float = t.get_width() / 66.0   # fx_lo_rune 三条 × 22 字，一字宽
	var sc := 0.85
	var kk: float = PF.tex_w(u, LO_RUNE) / t.get_width() * sc
	var w0: Vector2 = org + d * 160.0 + Vector2(-lw * kk * n * 0.5, -240.0)   # 一行字：她前上方（避开本体），屏幕横排
	for k in n:
		var tk: float = 0.04 + 0.07 * k
		var li: int = int(PF.h(vs * 0.3 + k * 7.1) * 66.0) % 66
		u.strip(LO_RUNE, w0 + Vector2(lw * kk * k, 0.0), {"sc": sc, "o": Vector2(0.0, t.get_height() * 0.5), "ux": li * lw, "uw": lw,
			"rev": 0.06, "rev0": 0.0, "delay": tk, "life": tm + 0.35 - tk, "fade": 0.3, "col": Color(1.2, 1.15, 1.25)})
		# 写完这一字：咒域第 k 段被一笔墨线划掉（横跨整个宽度，略斜、按哈希错开）
		var x: float = lerpf(-bk, L, (k + 0.5) / n) + (PF.h(vs + k * 3.3) - 0.5) * 60.0
		var j: float = (PF.h(vs + k * 5.9) - 0.5) * 120.0
		var a0: Vector2 = _w(org, d, x + j, -hw * 0.96)
		var a1: Vector2 = _w(org, d, x - j, hw * 0.96)
		if circ:   # 圆：沿瞄准方向排 6 道横贯圆的弦（长短跟着圆、略斜）
			var cr: float = ar.cr
			var y: float = lerpf(-cr * 0.85, cr * 0.85, (k + 0.5) / n) + (PF.h(vs + k * 3.3) - 0.5) * 40.0
			var hl: float = sqrt(maxf(0.0, cr * cr - y * y)) * 0.92
			var cc: Vector2 = ar.cc
			a0 = cc + d * y + d.orthogonal() * (-hl) + d * j * 0.4
			a1 = cc + d * y + d.orthogonal() * hl - d * j * 0.4
		var nm := PF.pick(u, IR_SLASH, vs * 0.2 + k * 1.9)
		var st: Texture2D = u._strip_tex(nm)
		var sx: float = a0.distance_to(a1) / PF.tex_w(u, nm)
		u.strip(nm, a0, {"ang": (a1 - a0).angle(), "o": Vector2(0.0, st.get_height() * 0.5), "sx": sx, "sy": 0.9 * (1.0 if k % 2 == 0 else -1.0),
			"rev": 0.08, "rev0": 0.0, "delay": tk + 0.06, "life": tm + 0.3 - tk, "fade": 0.25, "col": LO_INK})
	# 句点：一行字末尾一个墨点，0.5 秒落下
	u.shape({"kind": "circle", "c": w0 + Vector2(lw * kk * (n + 0.4), 10.0), "r": 9.0, "col": Color(0.95, 0.93, 0.88), "fill": 0.95, "delay": tm - 0.02, "life": 0.4})


## 圆形咒域的底：一层淡墨（地面层）+ 边缘 7 团大小不一的墨渍（粒子帧条着墨色），不画边线
static func _lo_ink_area(u, cc: Vector2, cr: float, tm: float, vs: float) -> void:
	u.shape({"kind": "circle", "c": cc, "r": cr, "col": Color(0.04, 0.04, 0.06), "fill": 0.22, "life": tm + 0.6, "layer": "back"})
	for q in 7:
		var hh: float = PF.h(vs + q * 3.7)
		var pq: Vector2 = cc + Vector2.from_angle(TAU * (q + hh) / 7.0) * cr * (0.85 + 0.12 * hh)
		PF.particles(u, pq, 60, "ult_burst_s", [Color(0.06, 0.06, 0.08), Color(0.16, 0.15, 0.18)], 0.03 * q, vs + q * 5.0, 50.0 + 50.0 * hh)


## 真空压缩爆炸：所有咒印同时往里一缩（0.1 秒缩到一个亮点，四周光尘往里吸）→ 再同时炸开（紫白像素粒子 + 冷紫小灯 + 一圈暗紫碎环）；不整屏白闪
static func _lo_implode_v4(u, a: Dictionary) -> void:
	var i := 0
	for mk in a.marks:
		var s: Dictionary = mk.s
		var p: Vector2 = s.c
		if not s.is_empty():
			s["hf"] = true   # 11-01 细调：咒印一起被压缩那一拍进冲击帧剪影（主体只给咒印，不给粒子）
			s.age = 0.0
			s.max = 0.1
			s["sc"] = float(s.get("sc1", s.get("sc", 1.0)))
			s["sc1"] = float(s.sc) * 0.12
			s["scd"] = 0.1
			s.erase("delay")
		if i < 30:
			u.grain("mote_in", p, Vector2.ZERO, _lo_c(LO_VIO, "vio"), 3)
			PF.particles(u, p, 60, "ult_burst_s", [_lo_c(LO_VIO, "vio"), _lo_c(Color(0.85, 0.8, 1.0), "pale")], 0.1, float(a.vs) + i * 3.0, 55.0)
			u.shape({"kind": "ring", "c": p, "r": 46.0, "r1": 6.0, "w": 3.0, "col": _lo_c(Color(0.5, 0.42, 0.85), "ring_dk"), "life": 0.3, "delay": 0.1})
			if i % 3 == 0:   # 余韵：慢慢飘落的暗紫余烬
				PF.particles(u, p, 40, "ult_ember", [_lo_c(Color(0.42, 0.36, 0.7), "ember")], 0.25, float(a.vs) + i * 5.0, 45.0)
		i += 1
	# 用户 10-31「logos 缺一个爆发的感觉」：咒印缩完那一下整片同时爆——冲击帧（顿帧 + 慢放）+ 圆心一团大紫白爆 + 一圈暗紫冲击环推到圆边 +
	# 每只咒印处一团大号紫粒子（不只是小撮）+ 去色在爆的瞬间收回（颜色一下回来 = 时间重新流动）
	PF.hf_on(u, a)
	u.impact(Vector2(a.cc))
	# 11-01 细调（「高级感」）：去掉推进之王那圈粗块尘浪环（录像里是一圈紫色块状甜甜圈）和满屏近白粒子 →
	# 真空压缩：一道细环从圆边猛收到圆心（0.1 秒）→ 爆开一道碎裂细冲击波推回圆边、冷成暗紫；粒子减半、去掉近白
	var cc: Vector2 = Vector2(a.cc)
	var cr: float = float(a.cr)
	u.shape({"kind": "ring", "c": cc, "r": 10.0, "r1": cr, "w": 3.0, "col": _lo_c(Color(0.78, 0.7, 1.0), "ring_in"), "life": 0.1, "solid": true})
	u.shape({"kind": "ring", "c": cc, "r": cr * 1.02, "r1": 30.0, "w": 10.0, "col": _lo_c(Color(0.74, 0.62, 1.0), "ring"), "life": 0.5, "delay": 0.1})
	u.shape({"kind": "ring", "c": cc, "r": cr * 0.75, "r1": 20.0, "w": 4.0, "col": _lo_c(Color(0.45, 0.36, 0.78), "ring_cool"), "life": 0.6, "delay": 0.17})
	PF.particles(u, cc, 260, "ult_burst", [_lo_c(LO_VIO, "vio"), _lo_c(LO_VIO, "vio").darkened(0.35)], 0.1, float(a.vs) + 50.0, cr * 0.8)
	var j := 0
	for mk in a.marks:
		if j < 24:
			PF.particles(u, mk.s.c, 50, "ult_burst_s", [_lo_c(LO_VIO, "vio"), _lo_c(LO_VIO, "acc").darkened(0.3)], 0.1, float(a.vs) + j * 4.0, 70.0)
		j += 1
	for s in u.shapes:   # 去色在爆的瞬间收回
		if s.has("desat"):
			s.max = minf(float(s.max), float(s.age) + 0.25)
			s["dout"] = 0.25
	u.hush_until = preload("res://scripts/ui_motion.gd").now() + 0.05   # 寂静随爆炸收回，配乐回来
	u.light(Vector2(a.cc), float(a.cr), _lo_c(LO_VIO, "vio"), 0.4)
	for q in 6:   # 11-01 预审「爆开后缺冷却、没分量」：圆内几团暗紫烟往外漫开（逐帧烟尘，错开时刻 / 大小）
		var hq: float = PF.h(float(a.vs) + q * 2.7)
		var dq := Vector2.from_angle(TAU * (q + hq * 0.7) / 6.0)
		PF.dust(u, cc + dq * cr * (0.25 + 0.4 * hq), 180.0 + 90.0 * hq, 0.14 + 0.04 * q, float(a.vs) + q, dq * (50.0 + 40.0 * hq), _lo_c(Color(0.42, 0.36, 0.58), "dust"))
	var sfx: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() else null
	if sfx != null:
		sfx.play("boom", 0.0, 0.75)


static func _lo_outside(u, a: Dictionary, p: Vector2):
	var best = null
	var bd := 400.0 * 400.0
	for e in u.in_circle(p, 400.0):
		if _lo_in(a, e.pos):
			continue
		var d2: float = e.pos.distance_squared_to(p)
		if d2 < bd:
			bd = d2
			best = e
	return best

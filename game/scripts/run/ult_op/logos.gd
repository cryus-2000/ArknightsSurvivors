## docs/415 第 5 步：logos 的终结技招式（由 ult_moves_c.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves_c.gd"


const COL_INK := Color(0.3, 0.32, 0.85)


# ================================================================ 逻各斯（§4.15）：面前圆形咒域 → 区域内敌人头顶咒文标记 → 一词念出、标记同时爆裂（处决 / 清圆内弹幕）
## 用户 10-31「方形面积和边缘那一圈咒文都很奇怪」：判定与画面都是她面前一个圆（圆心在瞄准方向 ult/lo_off 处、半径 ult/lo_cr，按 ult_bench --area 定到
## 标准面积 950 千平方像素 ±15%，docs/199 §5.10），不画边框 / 咒文带 / 分隔线；处决 / 安魂 / 清弹 / 转喻 / 墓志铭都按圆判


static func _lo_in(a: Dictionary, p: Vector2) -> bool:
	return p.distance_to(Vector2(a.cc)) <= float(a.cr)


static func _lo_targets(u, a: Dictionary) -> Array:
	return u.in_circle(Vector2(a.cc), float(a.cr))


static func _lo_start(u, o, d: Vector2) -> Dictionary:
	var rt := _route(o)
	var org: Vector2 = o.pos
	var tm: float = Bal.v("ult/lo_mark_v4", 1.2)   # 咒文慢慢浮现：1.2 秒结算
	u.world_hush(tm + 0.5)   # 时停：配乐低通压成寂静、别的音效一起压低（用户 11-01「JoJo『世界』时停」，docs/205 §4.10），爆开时弹回
	u.invert_wave(o.pos)   # 以她为中心扩散的反色 / 去色波（ult/lg_invert_wave）
	var vs: float = PF.vseed(u, org)
	var cc: Vector2 = org + d * Bal.v("ult/lo_off", 330.0)
	var cr: float = Bal.v("ult/lo_cr", 550.0)
	u.shape({"kind": "nop", "c": org, "desat": 0.55, "din": 0.4, "dout": 0.6, "life": tm + 0.7})   # 慢慢褪色 = 时间停住
	# 标记（头顶咒文，fx_logos_glyph 画入 0–3；同屏至多 ult/lo_mark_fx 个，伤害照打每一个）
	var marks: Array = []
	var cap: int = int(Bal.v("ult/lo_mark_fx", 40.0))
	for e in u.in_circle(cc, cr):
		if marks.size() >= cap:
			break
		var mp: Vector2 = e.pos + Vector2(0, -float(e.get("r", 10.0)) - 20.0)
		# 每只头顶一枚萨卡兹咒印，按离她远近错开 0–0.4 秒依次浮现、在 tm 内慢慢长到位
		var dl: float = 0.4 * clampf(e.pos.distance_to(org) / (cr * 2.0), 0.0, 1.0)
		marks.append({"e": e, "s": _lo_glyph(u, mp + Vector2(0, -10), 62.0, tm - dl, vs + marks.size() * 1.3, {"sc1d": (tm - dl) * 0.8, "fade": 0.05, "delay": dl, "col": _lo_c("mark")})})
	o.face_to(d.angle())
	return {"tm": tm, "marks": marks, "seg": {}, "boom": false, "vs": vs, "cc": cc, "cr": cr,
		"mf": 0.9 if rt == "epitaph" else 1.0, "meto": rt == "metonymy", "epi": rt == "epitaph", "big": [], "bseg": {}}


static func _lo_step(u, a: Dictionary, o) -> bool:
	var g = u.g
	var t: float = a.t
	var col: Color = u._col(o)
	for mk in a.marks:
		if not mk.e.dead:
			mk.s.c = mk.e.pos + Vector2(0, -float(mk.e.get("r", 10.0)) - 20.0)
	if not a.boom and t >= float(a.tm):
		a.boom = true
		o.play_vis_anim("attack")
		o.screen_shake(0.6)
		_lo_implode_v4(u, a)
		var thr: float = u.ref_hp() * Bal.v("ult/lo_exec", 2.0)
		var nexe := 0
		var nmeto := 0
		for e in _lo_targets(u, a):
			var edge: bool = e.pos.distance_to(Vector2(a.cc)) > float(a.cr) * _core()
			var frac: float = a.mf
			var exe: bool = _minion(e) and float(e.hp) < thr   # 处决按生命阈值，外缘也算（§3.3：和小怪档同一档）
			if exe:   # 处决：按她的生命直接补满（照亮的 1.25 折扣也补回）
				frac = maxf(frac, float(e.hp) / maxf(1.0, u.budget(e, edge) * u.build_mult(o)) * 1.3)
			var pos: Vector2 = e.pos
			_once(u, a, o, a.seg, e, frac, {"src": "处决" if exe else "咒文", "edge": edge})
			if e.dead:
				if exe:
					nexe += 1
					if a.meto and nmeto < 10:   # 转喻：溢出伤害转给圆外最近一名敌人
						var tg = _lo_outside(u, a, pos)
						if tg != null:
							nmeto += 1
							u.shape({"kind": "line", "a": pos, "b": tg.pos, "w": 2.0, "col": COL_INK.lerp(Color.WHITE, 0.4), "life": 0.15})
							_hit(u, a, o, tg, 0.25, {"src": "转喻", "edge": true})
					if a.epi and nexe % 5 == 0:   # 墓志铭：每处决 5 名留一枚大咒文，1 秒后爆开
						a.big.append({"p": pos, "t": t + 1.0})
						_lo_glyph(u, pos + Vector2(0, -10), 70.0, 1.0, float(a.vs) + nexe, {"sc1d": 1.0})
			elif not e.boss:
				e["requiem"] = Bal.v("ult/lo_requiem", 8.0)   # 安魂（受到的法术伤害 +15%）
		for bl in g.ebullets:   # 只清圆内的敌方弹幕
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


const LO_GLYPH := ["fx_lo_glyph1", "fx_lo_glyph2", "fx_lo_glyph3", "fx_lo_glyph4"]


## 配色（docs/258 §9，11-06 用户批）：原版紫换成定稿的逻各斯配色（同 fx_pxplane LG_C：#28355f #495694 #6a78ca #8c99ff #b4bdff #dce0ff #ffffff，点缀紫 #a487ff），
## 画面 / 节奏 / 体量 / 音效 / 判定同原版
const LOPX := {"vio": Color("#8c99ff"), "pale": Color("#dce0ff"), "ring_in": Color("#b4bdff"), "ring": Color("#8c99ff"), "ring_dk": Color("#6a78ca"), "ring_cool": Color("#495694"),
	"dust": Color(0.3, 0.34, 0.5), "acc": Color("#a487ff"), "mark": Color(1.1, 1.6, 1.55, 1.0), "seal": Color(0.9, 1.25, 1.2, 0.95)}


static func _lo_c(key: String) -> Color:
	return LOPX[key]


## 一枚咒印：w = 世界宽；从 0.5 倍在 opt.sc1d 秒内长到位；opt.spin 时画在地面层慢转
static func _lo_glyph(u, p: Vector2, w: float, life: float, sd: float, opt := {}) -> Dictionary:
	var name := PF.pick(u, LO_GLYPH, sd * 0.43)
	var sc: float = w / PF.tex_w(u, name) * (0.8 + 0.4 * PF.h(sd + 6.0))   # 11-01 预审「咒文等距同形」：每只大小 / 转角错开
	var s := {"ang": (PF.h(sd + 3.0) - 0.5) * 0.6, "sc": sc * 0.5, "sc1": sc, "scd": float(opt.get("sc1d", 0.12)), "life": life, "fade": float(opt.get("fade", 0.08)),
		"sx": -1.0 if PF.h(sd + 1.0) < 0.3 else 1.0, "col": opt.get("col", _lo_c("seal")), "delay": float(opt.get("delay", 0.0))}
	if opt.has("spin"):
		s["spin"] = opt.spin
		s["layer"] = "back"
	return u.strip(name, p, s)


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
		if i < 30:   # docs/429 第 5 项：咒印处吸入的细光点（grain mote_in）和飘落的暗紫余烬（ult_ember）删了
			PF.particles(u, p, 60, "ult_burst_s", [_lo_c("vio"), _lo_c("pale")], 0.1, float(a.vs) + i * 3.0, 55.0)
			u.shape({"kind": "ring", "c": p, "r": 46.0, "r1": 6.0, "w": 3.0, "col": _lo_c("ring_dk"), "life": 0.3, "delay": 0.1})
		i += 1
	# 用户 10-31「logos 缺一个爆发的感觉」：咒印缩完那一下整片同时爆——冲击帧（顿帧 + 慢放）+ 圆心一团大紫白爆 + 一圈暗紫冲击环推到圆边 +
	# 每只咒印处一团大号紫粒子（不只是小撮）+ 去色在爆的瞬间收回（颜色一下回来 = 时间重新流动）
	PF.hf_on(u, a)
	u.impact(Vector2(a.cc))
	# 11-01 细调（「高级感」）：去掉推进之王那圈粗块尘浪环（录像里是一圈紫色块状甜甜圈）和满屏近白粒子 →
	# 真空压缩：一道细环从圆边猛收到圆心（0.1 秒）→ 爆开一道碎裂细冲击波推回圆边、冷成暗紫；粒子减半、去掉近白
	var cc: Vector2 = Vector2(a.cc)
	var cr: float = float(a.cr)
	u.shape({"kind": "ring", "c": cc, "r": 10.0, "r1": cr, "w": 3.0, "col": _lo_c("ring_in"), "life": 0.1, "solid": true})
	u.shape({"kind": "ring", "c": cc, "r": cr * 1.02, "r1": 30.0, "w": 10.0, "col": _lo_c("ring"), "life": 0.5, "delay": 0.1})
	u.shape({"kind": "ring", "c": cc, "r": cr * 0.75, "r1": 20.0, "w": 4.0, "col": _lo_c("ring_cool"), "life": 0.6, "delay": 0.17})
	PF.particles(u, cc, 260, "ult_burst", [_lo_c("vio"), _lo_c("vio").darkened(0.35)], 0.1, float(a.vs) + 50.0, cr * 0.8)
	var j := 0
	for mk in a.marks:
		if j < 24:
			PF.particles(u, mk.s.c, 50, "ult_burst_s", [_lo_c("vio"), _lo_c("acc").darkened(0.3)], 0.1, float(a.vs) + j * 4.0, 70.0)
		j += 1
	for s in u.shapes:   # 去色在爆的瞬间收回
		if s.has("desat"):
			s.max = minf(float(s.max), float(s.age) + 0.25)
			s["dout"] = 0.25
	u.hush_until = preload("res://scripts/ui_motion.gd").now() + 0.05   # 寂静随爆炸收回，配乐回来
	u.light(Vector2(a.cc), float(a.cr), _lo_c("vio"), 0.4)
	for q in 6:   # 11-01 预审「爆开后缺冷却、没分量」：圆内几团暗紫烟往外漫开（逐帧烟尘，错开时刻 / 大小）
		var hq: float = PF.h(float(a.vs) + q * 2.7)
		var dq := Vector2.from_angle(TAU * (q + hq * 0.7) / 6.0)
		PF.dust(u, cc + dq * cr * (0.25 + 0.4 * hq), 180.0 + 90.0 * hq, 0.14 + 0.04 * q, float(a.vs) + q, dq * (50.0 + 40.0 * hq), _lo_c("dust"))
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

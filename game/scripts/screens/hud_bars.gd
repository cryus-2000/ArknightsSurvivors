extends RefCounted
## 界面 · HUD 顶部与小地图（2026-10-10 从 hud.gd 拆出，docs/55 §6）：经验通栏细条、顶部中央（击杀 / 时间 / 楼层 / 威胁）、
## Boss 大血条、声呐小地图；人物状态的内容也在这里收集（status_items，画在指挥台 hud_v3）。队长生命 / 灯火在指挥台上。
const D = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const Bal = preload("res://scripts/core/balance.gd")
const Wall = preload("res://scripts/core/wall.gd")   # 画面用真实时钟（逐像素对照时按帧数走）
const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
const Tris = preload("res://scripts/screens/hud_tris.gd")
const TriBatch = preload("res://scripts/render/tri_batch.gd")
const PlayClock = preload("res://scripts/run/play_clock.gd")
const TT = preload("res://scripts/core/theme_text.gd")   # 主题文案覆盖（docs/412）
var g: Game
## The HUD owns its sections; the return link must not retain it after a run.
var _owner_ref: WeakRef
var h:
	get:
		return _owner_ref.get_ref() if _owner_ref != null else null
	set(value):
		_owner_ref = weakref(value) if value != null else null


func _init(hud) -> void:
	h = hud
	g = hud.g


## 经验通栏细条（10-28 用户「学习别的肉鸽，把升级进度条放在最上面，一个细条来记录进度」）：屏幕最上沿全宽 5 像素，
## 触屏避开安全区（左右刘海、顶部胶囊）。柠檬黄（10-28 用户「经验换成黄色」；比灯火的琥珀金 UI.GOLD 更亮更偏绿，与队长生命青、队友绿 / 金 / 红区分）；
## 吃到经验（g.xp_flash）时条头亮、一道流光扫过已填部分；升级（g.hud_lv_flash，pickups 置 1）时先满条白闪约 0.3 秒再清零回到新进度。
## 等级数字在指挥台队长头像上（不重复）。每帧画在 hud 的 front 块
const XP_H := 5.0
var _xp_t := -9.0

func draw_xp_top(vs: Vector2) -> void:
	if g.state == Game.S.OPENING or g.state == Game.S.SHOW or g.xp_need <= 0.0:
		return
	# 11-13 iPhone 17 B站 App：原来按 safe_insets（把右上胶囊下沿 46 当成整行的顶部边距）放，整条悬在顶栏下面。
	# 现在贴屏幕顶边（只让系统顶部边距），左右让开刘海 / 灵动岛 / 圆角，右端停在胶囊左边
	var ins: Array = Cfg.hud_ins()
	var x1: float = vs.x - float(ins[2])
	var cap: Rect2 = Cfg.capsule_ui()
	if cap.size.x > 0.0 and cap.position.y <= float(ins[1]) + XP_H:
		x1 = minf(x1, cap.position.x - 8.0)
	var r := Rect2(Vector2(float(ins[0]), float(ins[1])), Vector2(maxf(1.0, x1 - float(ins[0])), XP_H))
	var lf: float = g.hud_lv_flash
	var full: bool = lf > 0.7   # 升级瞬间：满条白闪，之后回到新等级的进度
	var k: float = 1.0 if full else clampf(g.xp / g.xp_need, 0.0, 1.0)
	g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y + 1.0)), Color(0.02, 0.025, 0.04, 0.75))
	var fw: float = r.size.x * k
	var c := Color(0.55, 1.0, 0.78)   # #8cffc7 淡青绿（10-29 用户定；当时和经验结晶同色，结晶后来改成按经验值分四档）
	if fw > 0.0:
		g.hud.draw_rect(Rect2(r.position, Vector2(fw, r.size.y)), c)
		g.hud.draw_rect(Rect2(r.position, Vector2(fw, 1.0)), Color(0.88, 1.0, 0.94, 0.85))   # 顶部高光
	if g.xp_flash > 0.2 and g.t - _xp_t > 0.15:
		_xp_t = g.t   # 新吃到经验（xp_flash 每次置 0.3、0.1 秒衰完）：起一道 0.5 秒的流光，连续拾取时不每帧重开
	var ph: float = clampf((g.t - _xp_t) / 0.5, 0.0, 1.0)
	var xf: float = 1.0 - ph
	if xf > 0.0 and fw > 2.0 and not full:
		var sx: float = r.position.x + fw * ph   # 流光从左往右扫到条头
		g.hud.draw_rect(Rect2(Vector2(maxf(r.position.x, sx - 40.0), r.position.y), Vector2(minf(40.0, sx - r.position.x), r.size.y)), Color(1, 1, 1, 0.35 * xf))
		g.hud.draw_rect(Rect2(Vector2(r.position.x + fw - 3.0, r.position.y), Vector2(3.0, r.size.y + 2.0)), Color(1, 1, 1, 0.9 * xf))
	if full:
		g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y + 2.0)), Color(1, 1, 1, clampf((lf - 0.7) / 0.3, 0.0, 1.0) * 0.85))


## 顶部块（顶部中央 + 右上暂停 / 倍速键 + 结局走向，hud 的 top 缓存块）的签名：两段读到的全部状态；威胁进度条按 1/8 像素量化
func top_sig(vs: Vector2) -> Array:
	var display_time: float = maxf(0.0, g.t - g.trial.started_at) if g.trial.active else g.t
	var tfrac: float = 1.0
	if g.threat < D.THREAT.size() - 1:
		tfrac = clampf((g.t - D.THREAT[g.threat].t) / (D.THREAT[g.threat + 1].t - D.THREAT[g.threat].t), 0.0, 1.0)
	return [vs, h.panel_over_top(), int(display_time), g.kills, g.threat, h.qpx(140.0 * tfrac), g.trial.active, g.tier, g.touch.active, g.state,
		h.relics.top_hover(vs), PlayClock.current_label(), g.ending, Cfg.endings_cleared.size(), g.endg.cur, g.relics.size(),
		g.ingots, g.relics.slice(-3)]


## 顶部中央：击杀 / 时间 / 楼层 / 威胁进度（原 _draw_body「顶部中央」段）。
## 注意：这里开的合批段（h.batch_begin）由紧随其后的 hud_relics.draw_right_top 收（h.batch_end），两块在 hud._draw_body 里必须相邻
func draw_top_center(vs: Vector2) -> void:
	# 顶部中央（方案 A · 明日方舟战斗顶栏）：[敌人] 击杀 | [时钟] 时间；
	# 下面一行「◆ 楼层 + 英文」（背后淡金四叶环，原作地图顶部楼层名的样子）、威胁进度细线、威胁 / 难度
	h.batch_begin()   # 顶部中央 + 右上暂停键：色块一批、字最后（性能 9/30）
	if h.panel_over_top():
		return   # 触屏选卡时面板标题占这里；合批段照常由 draw_right_top 收
	h.v2.top_center(vs)


## Boss 血条块的实际底部（没有血条时 0）；横幅（hud_banners.banner_y）与 Boss 登场名片从这里往下让
var boss_bottom := 0.0


## 招式名在副标题行停留的秒数（boss_ai 出招时写 e.move_name / e.move_t）
const MOVE_NAME_T := 1.6


## 顶部 Boss 血条的对象（2026-09-27 用户报 bug：碎片 / 之泪这类召唤物进了 g.bosses，屏幕中间叠了 6 条）：
## 只算活着、且 enemies.json 里 role == "boss" 的；上限按行算（双体 Boss 合成一行），最多 2 行
const BOSS_BARS_MAX := 2


## Boss 血条（10-27 用户 iPhone 实机：双 Boss 两条宽厚血条叠在屏幕中上部挡战场，重做，手机优先、电脑统一）：
## 顶栏下贴顶一条细条，宽 ≤ 屏宽一半、居中；一行小字（名字 + 形态点 / 吸收层 + 右侧状态）+ 细血条（单体 5 px）。
## 双体 Boss（pair）合成一个框：上下两根 3 px 细条并排，左侧一枚连环小标表示「同时击倒」（说明只在出场横幅提示一次，spawner）；
## 一体进入假死时那一根闪。掉血：受击白闪 + 延迟白条（BT_HOLD 秒后追上）；阶段刻度、阶段护盾、破绽、无敌、韧性都在细条内表现。
## 最多 BOSS_BARS_MAX 行（双体算一行），多出来的写一行「另有 N 个 Boss」
const BB_Y := 94.0          # 名字行顶边（顶部中央计时器、海域名、威胁行之下）
const BB_W_MAX := 560.0
const BB_ROW := 30.0        # 一行（名字行 + 细条）的高度
const BT_HOLD := 0.45       # 延迟白条停多久再追
const BT_RATE := 0.6        # 追的速度（每秒满条的比例）
var _bt := {}               # Boss id -> {trail, last, hold, flash}


## 本帧要画的行：[[Boss] 或 [Boss, 搭档]]（双体合一行）
func _boss_rows(bars: Array) -> Array:
	var rows: Array = []
	var used := {}
	for e in bars:
		if used.has(e.id):
			continue
		used[e.id] = true
		var p = e.get("partner")
		if p is Dictionary and not p.dead and bars.has(p) and not used.has(p.id):
			used[p.id] = true
			rows.append([e, p])
		else:
			rows.append([e])
	return rows


## 延迟白条 / 受击闪烁：按真实时间推进（暂停时 HUD 照画，白条照追）
func _bt_step(e: Dictionary, r: float) -> Dictionary:
	var now := Wall.ms() / 1000.0
	var s: Dictionary = _bt.get(e.id, {})
	if s.is_empty():
		s = {"trail": r, "last": r, "hold": 0.0, "flash": -9.0, "t": now}
		_bt[e.id] = s
	var dt: float = clampf(now - float(s.t), 0.0, 0.1)
	s.t = now
	if r < float(s.last) - 0.0005:
		s.flash = now
		s.hold = BT_HOLD
	elif r > float(s.trail):
		s.trail = r   # 回血：白条直接跟上
	s.last = r
	if float(s.hold) > 0.0:
		s.hold = float(s.hold) - dt
	else:
		s.trail = maxf(r, float(s.trail) - BT_RATE * dt)
	return s


## 一根细条：底 → 延迟白条 → 血量（颜色按状态）→ 受击白闪 → 阶段刻度
func _boss_strip(e: Dictionary, r: Rect2, bcol: Color) -> void:
	var ratio: float = clampf(e.hp / maxf(1.0, e.maxhp), 0.0, 1.0)
	var s := _bt_step(e, ratio)
	g.hud.draw_rect(r.grow(1.0), Color(0.02, 0.02, 0.03, 0.85))
	g.hud.draw_rect(r, Color(1, 1, 1, 0.08))
	g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * float(s.trail), r.size.y)), Color(1, 1, 1, 0.55))
	g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)), bcol)
	var fl: float = 1.0 - (Wall.ms() / 1000.0 - float(s.flash)) / 0.12
	if fl > 0.0:
		g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)), Color(1, 1, 1, 0.6 * fl))
	var gl: Array = e.get("gates", [])
	var hold: bool = e.get("gate_hold", false)
	for gi in gl.size():
		var gx: float = r.position.x + r.size.x * float(gl[gi])
		var lit: bool = hold and gi == 0
		if lit:
			g.hud.draw_rect(Rect2(gx - 2, r.position.y - 3, 4, r.size.y + 6), Color(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, 0.35 + 0.25 * sin(g.t * 10.0)))
		g.hud.draw_rect(Rect2(gx - 0.5, r.position.y - 2, 1, r.size.y + 4), UI.GOLD if lit else Color(1, 1, 1, 0.85))
	var tn: float = e.get("tough_need", 0.0)
	if tn > 0.0 and e.get("tough", 0.0) > 0.0 and e.get("break_t", 0.0) <= 0.0:
		g.hud.draw_rect(Rect2(r.position.x, r.end.y + 1, r.size.x * clampf(e.tough / tn, 0.0, 1.0), 1), Color(0.95, 0.85, 0.55))


## 状态色：破绽中金色；阶段护盾时金色闪；无敌灰蓝；假死时洋红闪；平时洋红
func _boss_col(e: Dictionary) -> Color:
	if e.get("break_t", 0.0) > 0.0:
		return UI.GOLD
	if e.get("gate_hold", false):
		return UI.RED.lerp(UI.GOLD, 0.5 + 0.5 * sin(g.t * 10.0))
	if e.get("invuln", false):
		return Color(0.45, 0.6, 0.7)
	if e.get("coma", false):
		return UI.RED.lerp(Color.WHITE, 0.35 + 0.35 * sin(g.t * 12.0))
	return UI.RED


## 破绽期比平时多受多少伤，百分数（docs/449 §5）：boss/break_mult 再乘 Boss 脚本自己的倍率（和 combat 同一口径），除以「此刻没有破绽」时的倍率。
## 最后的骑士平时只吃 0.4 倍、破绽 2.0 倍，双王被借刀砸晕是平时的 15 倍，原来一律写 +40%。平时打不动（倍率约 0）或没有变多的返回 -1，只写剩几秒
const BREAK_KEYS := ["break_t", "vuln_until", "drop_until", "helm_until", "tree_vuln", "aura_off_until"]   # 各 Boss 脚本里表示「正在破绽」的字段（最后一个：偏执泡影二阶段光环散开）

func _break_pct(e: Dictionary) -> int:
	var k: float = Game.Bal.v("boss/break_mult", 1.4)
	var bh = g.bai.boss(e.type)
	if bh != null:
		var c: Dictionary = e.duplicate()   # 在副本上问：有的 taken_mult 会顺手写字段（_pair_shield），界面不能碰局面
		k *= bh.taken_mult(c)
		for n in BREAK_KEYS:
			if c.has(n):
				c[n] = 0.0
		var rest: float = bh.taken_mult(c)
		if rest <= 0.05:
			return -1
		k /= rest
	var pct: int = roundi((k - 1.0) * 100.0)
	return pct if pct > 0 else -1


## 右侧一行状态小字（只取最要紧的一条）
func _boss_sub(e: Dictionary) -> Array:
	var brk: float = e.get("break_t", 0.0)
	var mv_name: String = e.get("move_name", "")
	if brk > 0.0:
		var pct: int = _break_pct(e)
		return ["破绽 %.1f 秒 · 受伤 +%d%%" % [brk, pct] if pct >= 0 else "破绽 %.1f" % brk, UI.GOLD]
	if e.get("gate_hold", false):
		if (e.get("gates", []) as Array).is_empty():
			# 最后一幕护盾（combat.last_hold_*）：只挡一小段，读秒到 0 碎掉、血还卡在 3% 就直接倒下
			var left: int = ceili(g.combat.last_hold_left(e))
			if e.type == "paranoia":
				return ["泡膜硬化 · %d 秒后破裂" % left, Color(0.85, 0.72, 1.0)]
			return ["阶段护盾 · %d 秒后破碎" % left, UI.GOLD]
		return ["阶段护盾 · %d 秒后破碎" % ceili(g.combat.gate_hold_left(e)), UI.GOLD]
	if e.get("coma", false):
		return ["假死中 —— 趁现在击倒另一体", Color(1, 0.82, 0.88)]
	if mv_name != "" and g.t - float(e.get("move_t", -99.0)) < MOVE_NAME_T:
		return [D.move_label(e), Color(1, 0.82, 0.88)]
	if e.type == "izumik":
		return ["学习阶段 · 无敌（击杀子代阻止它成长）" if e.phase == 1 else "阐释阶段", UI.SUB]
	if e.type == "ishar":
		if e.phase == 1 and e.get("ishar_p1", false):   # 人形可受伤（10-28）：充能与提前转化的血线都写明
			var pc: int = roundi(100.0 * clampf(float(e.get("ally_charge", 0.0)) / maxf(0.01, float(e.get("ally_charge_need", 30.0))), 0.0, 1.0))
			return ["阻止转化 · 充能 %d%%" % pc, UI.SUB]   # 10-31 用户定的人形阶段目标主行（副行在开场横幅，ishar_encounter）
		return ["转化中" if e.phase == 1 else "已完成转化 · 敌对", UI.SUB]
	if e.has("ammo"):
		return ["装填中 —— 攻击以打断！" if e.channel > 0.0 else ("弹药 %d / 3" % e.ammo if e.ammo > 0 else "近战中"), UI.SUB]
	if e.type == "paranoia":
		return [("悬浮形态（打到 1/3 血坠落）" if Game.Bal.v("boss/paranoia_p2_at_gate", 1.0) > 0.0 else "悬浮形态（结茧后坠落）") if e.phase == 1 else "第二形态", UI.SUB]
	return ["", UI.SUB]


## Boss 血条（10-28 用户「boss的血条的UI是不是也可以更有设计感一点」，选定 B「刻纹槽」）：缺省由 hud_bossbar 画；--bbstyle=0（开发版）回下面的旧细条作对照，--bbdemo 画演示
var _bb = null


## 外文：Boss 刚倒下时「… 已击败」下面第一个空字行（基线）；没有这种行或是中文时 0（docs/276 §16.7）
func out_low() -> float:
	return _bb.out_low if _bb != null and UI.Loc.on() else 0.0
var _bbs := -1
var _bbd := false

func _bb_style() -> int:
	if _bbs < 0:
		_bbs = 2   # 10-28 用户选 B「刻纹槽」（hud_bossbar）
		for a in Cfg.dev_args():
			if a.begins_with("--bbstyle="):
				_bbs = clampi(int(a.substr(10)), 0, 2)   # 0 = 旧细条（对照用）
			if a == "--bbdemo":
				_bbd = true
	return _bbs


func draw_boss_bars(vs: Vector2) -> void:
	var bby := 0.0
	if h.panel_over_top():
		return   # 触屏选卡：面板标题占顶部中央（boss_bottom 保持上一帧的值，关面板后横幅位置不跳）
	if _bb_style() > 0:
		if _bb == null:
			_bb = preload("res://scripts/screens/hud_bossbar.gd").new(h)
		if _bbd:
			_bb.draw_demo(vs)
			boss_bottom = 98.0 + 5.0 * 44.0 + 8.0
			return
		var bw2: float = minf(BB_W_MAX, vs.x * 0.5)
		var bx2: float = round(vs.x / 2.0 - bw2 / 2.0)
		var vrows: Array = []
		var y2: float = BB_Y
		var allrows: Array = _boss_rows(boss_bars())
		for ri in mini(allrows.size(), BOSS_BARS_MAX):
			var row: Array = allrows[ri]
			if row.size() == 1 and row[0].type == "ishar" and row[0].get("friendly", false):
				draw_ishar_human(row[0], bx2, bw2, y2)   # 伊莎玛拉人形（友方充能条）照旧，排在最前
				y2 += BB_ROW
				continue
			var vv: Array = []
			for e in row:
				var v: Dictionary = _bb.view_of(e)
				v["sub"] = _boss_sub(e)
				vv.append(v)
			vrows.append(vv if vv.size() == 2 else vv[0])
		var used: float = _bb.draw_views(vrows, bx2, y2, bw2) + (y2 - BB_Y)
		if allrows.size() > BOSS_BARS_MAX:
			var oy: float = maxf(BB_Y + used + 10.0, out_low())
			UI.text(g.hud, g.font, Vector2(bx2, oy), "另有 %d 个 Boss" % (allrows.size() - BOSS_BARS_MAX), 12, Color(1, 0.82, 0.88), HORIZONTAL_ALIGNMENT_CENTER, bw2, 2)
			used += 16.0 + (oy - (BB_Y + used + 10.0))
		boss_bottom = BB_Y + used + 4.0 if used > 0.0 else 0.0
		return
	var bars: Array = boss_bars()
	var rows := _boss_rows(bars)
	var bw: float = minf(BB_W_MAX, vs.x * 0.5)
	var bx: float = round(vs.x / 2.0 - bw / 2.0)
	for ri in mini(rows.size(), BOSS_BARS_MAX):
		var row: Array = rows[ri]
		var y0: float = BB_Y + bby
		var e: Dictionary = row[0]
		if row.size() == 1 and e.type == "ishar" and e.get("friendly", false):
			draw_ishar_human(e, bx, bw, y0)
			bby += BB_ROW
			continue
		var pair: bool = row.size() == 2
		# 名字行：左边名字（双体用「 · 」连），形态点 / 吸收层跟在后面；右边状态小字（双体取更要紧的那体）
		var nm: String = str(e.name) if not pair else "%s · %s" % [row[0].name, row[1].name]
		var nx: float = bx + (14.0 if pair else 0.0)
		var nw: float = g.font.get_string_size(UI.Loc.s(nm), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13)).x
		UI.text(g.hud, g.font, Vector2(nx, y0 + 12.0), nm, 13, Color(1, 0.86, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
		var tx: float = nx + nw + 8.0
		if not pair:
			var gl: Array = e.get("gates", [])
			var acts: int = gl.size() + int(e.get("gates_passed", 0)) + 1
			if acts > 1:
				for q in acts:
					var dc := Vector2(tx + q * 8.0, y0 + 7.0)
					if q >= int(e.get("gates_passed", 0)):
						g.hud.draw_circle(dc, 2.5, UI.RED)
					else:
						g.hud.draw_arc(dc, 2.5, 0.0, TAU, 10, Color(1, 1, 1, 0.3), 1.0)
				tx += acts * 8.0 + 6.0
			if e.has("izu_layers"):
				for q in 5:
					var lit_l: bool = q < int(e.izu_layers)
					UI.diamond(g.hud, Vector2(tx + q * 8.0, y0 + 7.0), 3.0, Color(0.55, 1.0, 0.95) if lit_l else Color(1, 1, 1, 0.08), Color(0.6, 1.0, 1.0, 0.8 if lit_l else 0.3))
		var sub: Array = _boss_sub(e)
		if pair and str(sub[0]) == "":
			sub = _boss_sub(row[1])
		if str(sub[0]) != "":
			UI.text(g.hud, g.font, Vector2(bx + bw - 320.0, y0 + 12.0), str(sub[0]), 12, sub[1], HORIZONTAL_ALIGNMENT_RIGHT, 320, 2)
		if pair:
			# 两根 3 px 细条并在一个框里；左侧连环小标 = 两体需同时击倒
			_boss_strip(row[0], Rect2(bx + 14.0, y0 + 18.0, bw - 14.0, 3.0), _boss_col(row[0]))
			_boss_strip(row[1], Rect2(bx + 14.0, y0 + 23.0, bw - 14.0, 3.0), _boss_col(row[1]))
			# 连体标：两根细条左端各一个小方块，竖线连起来（两体同生共死）
			var lc := Color(1, 0.86, 0.9, 0.95)
			g.hud.draw_rect(Rect2(bx + 3.0, y0 + 17.5, 4.0, 4.0), lc)
			g.hud.draw_rect(Rect2(bx + 3.0, y0 + 22.5, 4.0, 4.0), lc)
			g.hud.draw_rect(Rect2(bx + 4.5, y0 + 19.0, 1.0, 6.0), lc)
			g.hud.draw_rect(Rect2(bx + 7.0, y0 + 19.0, 7.0, 1.0), Color(lc, 0.5))
			g.hud.draw_rect(Rect2(bx + 7.0, y0 + 24.0, 7.0, 1.0), Color(lc, 0.5))
		else:
			_boss_strip(e, Rect2(bx, y0 + 19.0, bw, 5.0), _boss_col(e))
		bby += BB_ROW
	if rows.size() > BOSS_BARS_MAX:
		var ot := "另有 %d 个 Boss" % (rows.size() - BOSS_BARS_MAX)
		UI.text(g.hud, g.font, Vector2(bx, BB_Y + bby + 10.0), ot, 12, Color(1, 0.82, 0.88), HORIZONTAL_ALIGNMENT_CENTER, bw, 2)
		bby += 16.0
	boss_bottom = BB_Y + bby + 4.0 if bby > 0.0 else 0.0


## 危机合约「限时击破」倒计时（docs/425 §12.5 / §10）：最终 Boss 在场时画在 Boss 血条下方居中；最后 30 秒变红
func draw_final_limit(vs: Vector2) -> void:
	var lim: float = Bal.v("contract/final_limit", 0.0)
	if lim <= 0.0 or g.final_boss == null or g.final_boss.dead or g.final_t0 < 0.0 or h.panel_over_top():
		return
	var left: int = maxi(0, ceili(lim - (g.t - g.final_t0)))
	var col: Color = UI.RED if left <= 30 else Color(1, 0.86, 0.9)
	var y: float = maxf(maxf(boss_bottom, BB_Y) + 14.0, out_low())
	UI.text(g.hud, g.font, Vector2(0.0, y), "限时击破 · 剩余 %d:%02d" % [left / 60, left % 60], 13, col, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 2)
	boss_bottom = y + 6.0


func draw_ishar_human(e: Dictionary, bx: float, bw: float, y0 := BB_Y) -> void:
	var progress: float = clampf(float(e.get("ally_charge", 0.0)) / maxf(0.01, float(e.get("ally_charge_need", 30.0))), 0.0, 1.0)
	UI.text(g.hud, g.font, Vector2(bx, y0 + 12.0), str(e.name), 13, UI.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 2)
	UI.text(g.hud, g.font, Vector2(bx + bw - 320.0, y0 + 12.0), "阻止转化 · 充能 %d%%" % roundi(progress * 100.0), 12, UI.CYAN, HORIZONTAL_ALIGNMENT_RIGHT, 320, 2)
	var r := Rect2(bx, y0 + 19.0, bw, 5.0)
	g.hud.draw_rect(r.grow(1.0), Color(0.02, 0.02, 0.03, 0.85))
	g.hud.draw_rect(r, Color(1, 1, 1, 0.08))
	g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * progress, r.size.y)), UI.CYAN)


func hostile_boss_bars() -> Array:
	return boss_bars().filter(func(e): return not e.get("friendly", false))


func boss_bars() -> Array:
	var out: Array = []
	for b in g.bosses:
		if not b.dead and D.ENEMIES.get(b.type, {}).get("role", "") == "boss":
			out.append(b)
	return out


## 状态条的标签片：[文字, 颜色, 进度 0..1 或 -1]；开场 / 介绍 / 演出时为空
func status_items() -> Array:
	if g.state == Game.S.OPENING or g.state == Game.S.INTRO or g.state == Game.S.SHOW:
		return []
	var items: Array = []   # [文字, 颜色, 进度 0..1 或 -1]
	for it in g.ch.status_items():
		items.append(it if it.size() >= 3 else [it[0], it[1], -1.0])
	if g.shield > 0:
		items.append(["护盾 ×%d" % g.shield, Color(0.6, 0.9, 1.0), -1.0])
	if g.endg != null:
		items.append_array(g.endg.status_items())   # 事件改版：委托倒计时、暂离队友（docs/173）
	var rush_t: String = g.squad.rush_text() if g.squad != null else ""
	if rush_t != "":
		items.append(["突击 · 队友" + rush_t, Color(1.0, 0.82, 0.3), g.squad.stamina if g.squad.stamina_on() else -1.0])
	for x in g.rfx.temps:
		if x.stat == "dmg":
			items.append(["增伤 +%d%%" % int(x.value * 100.0), Color(1.0, 0.75, 0.4), clampf((x.until - g.t) / 6.0, 0.0, 1.0)])
		elif x.stat == "op_aspd":
			items.append(["攻速 +%d%%" % int(x.value * 100.0), Color(1.0, 0.9, 0.5), clampf((x.until - g.t) / 10.0, 0.0, 1.0)])
		elif x.stat == "dmg_taken":
			items.append(["减伤 %d%%" % int(-x.value * 100.0), Color(0.6, 0.9, 1.0), clampf((x.until - g.t) / 5.0, 0.0, 1.0)])
	if g.rfx.rule("black_tulip") > 0 and g.rfx.tulip_t > 1.0:
		var tb: float = g.rfx.tulip_bonus()
		items.append(["郁金香 +%d%%" % int(100.0 * tb) if tb > 0.0 else "郁金香 暂停", Color(1.0, 0.6, 0.7), g.rfx.tulip_t / 60.0])
	if g.rfx.perm_dmg > 0.0:
		items.append(["刻勋 +%.1f%%" % (g.rfx.perm_dmg * 100.0), Color(1.0, 0.85, 0.5), -1.0])
	if g.rfx.king_low() and (g.rfx.rule("king_crown") + g.rfx.rule("king_gun") + g.rfx.rule("king_cake") + g.rfx.rule("king_branch")) > 0:
		items.append(["国王之势", Color(1.0, 0.8, 0.3), -1.0])
	if g.corrode_pool > 0.5:
		items.append(["侵蚀 %d" % int(g.corrode_pool), Color(0.8, 0.5, 1.0), -1.0])
	# 神经损伤（Boss与怪物 419c84d：0–nerve_max，站在溟痕 / 巢涌者光环里上涨；满格后 nerve_lock 秒锁定）
	var nlock: float = float(g.get("nerve_lock")) if g.get("nerve_lock") != null else 0.0
	var nmax: float = g.combat.nerve_max()
	if nlock > 0.0:
		items.append(["神经 · 锁定 %.1f" % nlock, Color(0.62, 0.6, 0.66), clampf(nlock / 5.0, 0.0, 1.0)])
	elif g.nerve > 1.0:
		items.append(["神经损伤 %d" % int(g.nerve / nmax * 100.0), Color(1.0, 0.5, 0.9), clampf(g.nerve / nmax, 0.0, 1.0)])
	if g.atk_slow > 0.0:
		items.append(["攻速减缓", Color(0.6, 0.7, 0.9), clampf(g.atk_slow / 3.0, 0.0, 1.0)])
	if g.pstun > 0.0:
		items.append(["定身", UI.RED, -1.0])
	# 小怪控制（combat.gd「小怪控制」段）
	if g.cold > 0:
		items.append(["寒霜 ×%d" % g.cold, Color(0.6, 0.88, 1.0), clampf(g.cold_t / maxf(0.1, Game.Bal.v("enemy/frost_dur", 3.0)), 0.0, 1.0)])
	if g.root_t > 0.0:
		items.append(["%s · 冲刺挣脱" % g.world.root_label(), Color(0.6, 0.88, 1.0) if g.world.leader_frozen() else Color(0.8, 0.5, 1.0), clampf(g.root_t / maxf(0.05, g.world.root_max), 0.0, 1.0)])
	for bb in g.bosses:
		if not bb.dead and bb.get("burden_in", false):
			# 二阶段光环更强（docs/95 §1.2：paranoia_aura_aspd2 0.15，合计上限 −15%）
			var ak: float = minf(0.15, Game.Bal.v("boss/paranoia_aura_aspd2", 0.15) if bb.get("phase", 1) == 2 else Game.Bal.v("boss/paranoia_aura_aspd", 0.10))
			items.append(["认知负担 · 攻速 −%d%%" % roundi(ak * 100.0), Color(0.85, 0.55, 1.0), -1.0])
			break
	var apop_t: float = float(g.get("apop_t")) if g.get("apop_t") != null else 0.0
	var apop: float = float(g.get("apop")) if g.get("apop") != null else 0.0
	if apop_t > 0.0:
		items.append(["技力暂停 %.1f" % apop_t, Color(0.7, 0.85, 0.65), clampf(apop_t / 4.0, 0.0, 1.0)])
	elif apop > 1.0:
		items.append(["凋亡 %d" % int(apop), Color(0.62, 0.72, 0.6), apop / 100.0])
	if g.wound > 0:
		items.append(["创口 ×%d" % g.wound, Color(1.0, 0.35, 0.6), clampf(g.wound_t / maxf(0.1, Game.Bal.v("enemy/wound_dur", 6.0)), 0.0, 1.0)])
	if g.in_mire > 0.5:
		items.append(["溟痕 · 减速", Color(0.85, 0.45, 1.0), -1.0])
	if g.zone_state != 0 and g.ppos.distance_to(g.zone_c) > g.zone_r:
		items.append([TT.t("zone.status", "黑潮"), Color(0.9, 0.4, 1.0), -1.0])   # 萨米：风雪（docs/412 B14）
	if g.lamp < 30.0:
		items.append(["灯火暗淡", Color(1.0, 0.55, 0.45), -1.0])
	var mi: Array = []
	for m in g.mechs:
		mi.append_array(m.status_items())   # 主题机制状态（萨米国度 C4 样片：站在国度里），缺省空；排最前，免得有 Boss 血条时被收成「+N」
	return mi + items if not mi.is_empty() else items


## 小地图（左下）：以水月为中心，显示约 1100 范围内的敌人、精英、Boss、宝箱、道具与商人
## 声呐中心：左下，触屏让开左侧刘海 / 灵动岛与底部横条（Cfg.hud_ins，桌面为 0）；hud_banners._obstacles 同一个
func minimap_center(vs: Vector2, rad: float) -> Vector2:
	var ins: Array = Cfg.hud_ins()
	if g.touch.active and preload("res://scripts/touch_layout.gd").base_of(Cfg.touch_layout) != "old":
		return Vector2(16 + rad + 8 + float(ins[0]), rad + 30 + float(ins[1]))   # 12-04 触屏缺省 B：声呐在左上（上方只放信息），左下留给摇杆；旧存档布局仍在左下
	return Vector2(16 + rad + 8 + float(ins[0]), vs.y - rad - 24 - float(ins[3]) * 0.6)


func minimap_bg_sig(vs: Vector2) -> Array:
	return [vs, Cfg.phone_ui(), minimap_center(vs, 78.0), g.state]


## 小地图不动的那部分：圆底、两道环、虚线十字、SONAR 标签
func draw_minimap_bg(vs: Vector2) -> void:
	var rad := 58.0 if Cfg.phone_ui() else 78.0   # 手机：缩小（左下是摇杆区，10-26 实机挤）
	var c: Vector2 = minimap_center(vs, rad)
	var slr := Rect2(Vector2(c.x - rad + 2, c.y - rad - 8), Vector2(UI.en_width(g.font, "SONAR", 9, 2.0) + 10.0, 14))
	# 合批（docs/50 §13）：UI.porthole（圆底 + 两道环 + 虚线十字）与标签底同一批，引擎同款几何
	var pb := TriBatch.new()
	pb.circle(c, rad, Color(0.03, 0.035, 0.045, 0.62))
	pb.arc(c, rad, 0.0, TAU, 72, Color(1, 1, 1, 0.34), 1.0)
	pb.arc(c, rad * 0.64, 0.0, TAU, 56, Color(1, 1, 1, 0.1), 1.0)
	for kk in 4:
		var dd := Vector2.from_angle(kk * PI / 2.0)
		var ss := 0.0
		while ss < rad - 4.0:
			pb.line(c + dd * ss, c + dd * minf(ss + 3.0, rad - 4.0), Color(1, 1, 1, 0.1), 1.0)
			ss += 7.0
	pb.rect(slr, Color(1, 1, 1, 0.14))
	pb.flush(g.hud)
	UI.en(g.hud, g.font, slr.position + Vector2(5, 11), "SONAR", 9, Color(0.81, 0.84, 0.86), 2.0)


func draw_minimap(vs: Vector2) -> void:
	var rad := 58.0 if Cfg.phone_ui() else 78.0
	var c: Vector2 = minimap_center(vs, rad)
	var world := 1100.0
	var k := (rad - 8.0) / world
	var lim := rad - 6.0
	# 扫描线、视野框、各色点、安全区圈都进一个无贴图批，末尾一次提交（原来约 30 次绘制调用）
	var tb := Tris.new()
	# 声呐扫描线
	var sweep := fmod(g.t * 0.9, TAU)
	tb.line(c, c + Vector2.from_angle(sweep) * lim, Color(UI.GLOW.r, UI.GLOW.g, UI.GLOW.b, 0.35), 1.0)
	for q in 6:
		var a := sweep - q * 0.06
		tb.line(c, c + Vector2.from_angle(a) * lim, Color(UI.GLOW.r, UI.GLOW.g, UI.GLOW.b, 0.06 * (6 - q) / 6.0), 3.0)
	tb.arc(c, lim * 0.5, 0.0, TAU, 1.0, Color(UI.GLOW.r, UI.GLOW.g, UI.GLOW.b, 0.12), 40)
	# 视野框
	var view: Vector2 = g.view_size()   # 战斗画面缩放：视野框按实际看得到的世界范围（拉远时比视口大）
	tb.frame(Rect2(c - view * 0.5 * k, view * k), Color(1, 1, 1, 0.2), 1.0)
	# 普通敌人的 2×2 红点收集起来一次 draw_multiline 画完（性能，协调人 9/30：后期 300 个敌人逐个 draw_rect）
	var dots := PackedVector2Array()
	for e in g.enemies:
		if e.dead:
			continue
		var p: Vector2 = (e.pos - g.ppos) * k
		if p.length() > lim:
			if e.boss or e.type == "duck":
				p = p.limit_length(lim)
			else:
				continue
		if e.type == "duck":
			var dp := 0.5 + 0.5 * sin(g.t * 8.0)   # 鸭爵（docs/216 §11）：金白色闪点，出了声呐范围贴边
			tb.circle(c + p, 3.5 + 1.5 * dp, Color(1.0, 0.9, 0.55).lerp(Color.WHITE, dp * 0.5), 12)
		elif e.get("friendly", false):
			tb.diamond(c + p, 5.0, UI.CYAN)
		elif e.boss:
			var bp := 0.5 + 0.5 * sin(g.t * 6.0)
			tb.circle(c + p, 5.0 + bp, Color(0.8, 0.3, 1.0), 14)
		elif e.chest:
			tb.rect(Rect2(c + p - Vector2(2, 2), Vector2(4, 4)), Color(0.55, 0.8, 1.0) if e.get("event", "") != "" else UI.GOLD)
		elif e.elite:
			tb.rect(Rect2(c + p - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.6, 0.25))
		else:
			dots.append(c + p - Vector2(1, 0))
			dots.append(c + p + Vector2(1, 0))
	if not dots.is_empty():
		g.hud.draw_multiline(dots, Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.85), 2.0)
	for g_item in g.gems:
		if g_item.dead or not g_item.special:   # special = 磁铁 / 回复药剂 / 宝箱（pickups.drop），一次读字段代替三次比较（满地掉落时逐帧遍历）
			continue
		var p: Vector2 = ((g_item.pos - g.ppos) * k).limit_length(lim)
		tb.circle(c + p, 3.0, g.pickups.item_col(g_item.kind), 8)
	if not g.merchant.is_empty():
		var mp: Vector2 = ((g.merchant.pos - g.ppos) * k)
		var clipped := mp.length() > lim
		mp = mp.limit_length(lim)
		tb.diamond(c + mp, 5.0 + (1.5 * sin(g.t * 6.0) if clipped else 0.0), UI.GOLD)
	for o in g.squad.ops:
		if o.pos != Vector2.INF:
			tb.circle(c + (o.pos - g.ppos) * k, 2.0, Color(0.5, 0.9, 1.0), 6)
	if g.zone_state != 0:
		mini_circle(tb, c + (g.zone_c - g.ppos) * k, g.zone_r * k, lim, Color(0.85, 0.4, 1.0, 0.9), c)
		if g.zone_state == 1:
			mini_circle(tb, c + (g.zone_next_c - g.ppos) * k, g.zone_next_r * k, lim, Color(1, 1, 1, 0.6), c)
	tb.diamond(c, 4.0, Color(1, 1, 1))
	tb.flush(g.hud)


func mini_circle(tb: Tris, cc: Vector2, r: float, lim: float, col: Color, c: Vector2) -> void:
	var n := 48
	for i in n:
		var p0 := cc + Vector2.from_angle(TAU * i / n) * r
		var p1 := cc + Vector2.from_angle(TAU * (i + 1) / n) * r
		if (p0 - c).length() > lim or (p1 - c).length() > lim:
			continue
		tb.line(p0, p1, col, 1.5)

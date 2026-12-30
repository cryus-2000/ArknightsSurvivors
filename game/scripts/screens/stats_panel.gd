extends RefCounted
## 界面 · 属性面板（Tab，state STATS）：主控属性、编队干员、伤害构成与藏品。
## 界面层约定（docs/39 §3）。2026-09-26 从 game.gd 拆出。

const D = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const LinkBond = preload("res://scripts/run/link_bond.gd")   # 「羁绊」一节（docs/221 B1）
const UM = preload("res://scripts/ui_motion.gd")

const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
var g: Game


func _init(game: Game) -> void:
	g = game


## 本局造成伤害的构成（按来源前三，占比），Tab 面板与结算用
## 生命回复一行：实际每秒回复（combat.regen_per_sec，与回血逻辑同一个式子）；有入队加成时括号里写出其中多少来自入队（docs/83）
func regen_text() -> String:
	var Sq = preload("res://scripts/characters/squad.gd")
	var sq: float = Sq.regen_bonus(Sq.member_steps(g.squad.size())) * g.heal_mult
	var s := "%.1f / 秒" % g.combat.regen_per_sec()
	return s + ("（入队 +%.1f）" % sq if sq > 0.0 else "")


## 物理减伤一行：固定减伤（armor）；有「硬化」时再写受到的物理伤害比例（docs/83），斜杠后是法抗
func armor_text() -> String:
	var s := "%.1f" % g.armor
	if g.phys_taken_mult < 0.999:
		s += "，物理伤害 -%d%%" % int(round((1.0 - g.phys_taken_mult) * 100.0))
	return s + " / %d%%" % int(round(g.arts_res * 100.0))


## 突击爆发窗口的队友加成（来源 command，squad._tick_rush_buff）：突击中才有这一行
func rush_rows() -> Array:
	var t: String = g.squad.rush_text()
	return [] if t == "" else [["突击加成（队友）", t]]


func dmg_mix_text() -> String:
	var total := 0.0
	for k in g.dmg_out:
		total += g.dmg_out[k]
	if total <= 0.0:
		return "—"
	var ks: Array = g.dmg_out.keys()
	ks.sort_custom(func(a, b): return g.dmg_out[a] > g.dmg_out[b])
	var parts: Array = []
	for i in mini(3, ks.size()):
		parts.append("%s %d%%" % [ks[i], int(round(g.dmg_out[ks[i]] / total * 100.0))])
	return " · ".join(parts)


## 属性面板（Tab / C 打开，游戏暂停）：电脑三栏（draw_v3），触屏五页（draw_phone_v3）
func draw(vs: Vector2) -> void:
	_sc_rect.clear()   # 可滚区域每帧重登记（换页后旧页的区域不再接滚轮 / 拖动）
	_sc_more.clear()
	if Cfg.touch_device():
		draw_phone_v3(vs)
	else:
		draw_v3(vs)


## 悬停提示（藏品 / 成长 / 技能行）
func _draw_footer_tips(vs: Vector2) -> void:
	var mouse2 := g.hud.get_local_mouse_position()
	for cellinfo in g.stats_cells:
		var cr2: Rect2 = cellinfo[0]
		if not cr2.has_point(mouse2):
			continue
		if cellinfo[1] == "tab" or cellinfo[1] == "prog":
			continue
		if cellinfo[1] == "skill":
			var srow: Array = cellinfo[2]
			g.hud_view.draw_tooltip(vs, cr2, srow[1], "天赋" if srow[0] == "赋" else ("普攻" if srow[0] == "攻" else "技能 %s" % srow[0]), srow[2], "", g.ch.col())
		elif cellinfo[1] == "relic":
			var rd2: Dictionary = g.RL[cellinfo[2]]
			g.hud_view.draw_tooltip(vs, cr2, rd2.name + ((" Lv.%d/%d" % [g.rfx.lv.get(cellinfo[2], 1), g.rfx.max_lv(cellinfo[2])]) if g.rfx.max_lv(cellinfo[2]) > 1 else ""), "%s · %s" % [rd2.lane_name, rd2.rarity], rd2.desc, "relic_" + cellinfo[2], UI.CAT_COL.get(rd2.lane_name, UI.GOLD))
		else:
			var gd: Dictionary = g.progression.growth_def(cellinfo[2])
			g.hud_view.draw_tooltip(vs, cr2, "%s  ×%d" % [gd.name, g.growth[cellinfo[2]]], "成长 · 上限 %d" % gd.max, g.doctor.passive_desc(cellinfo[2]), "growth_" + cellinfo[2], UI.GLOW)
		break


## Tab 面板攻击栏下半：开局干员的三个技能（招募 / 精一 / 精二解锁）+ 天赋 + 已获得的普攻形态
func skill_rows_data() -> Array:
	var rows: Array = []
	for i in 3:
		var sd: Dictionary = g.ch.skill_def(i)
		var on: bool = g.ch.skill_unlocked(i)
		var need: float = g.ch.sp_need(i)
		var extra: String = ""
		if on and g.ch.perm[i]:
			extra = "（已永久生效）"
		elif on and need > 0.0:
			extra = "（所需技力 %d · %d%%）" % [int(need), int(100.0 * g.ch.sp[i] / need)]
		elif not on:
			extra = "（%s解锁）" % ["招募", "精英一", "精英二"][i]
		rows.append(["%d" % (i + 1), sd.get("name", "技能 %d" % (i + 1)) + extra, sd.get("desc", ""), on, g.ch.rej.has(i), sd.get("icon", "")])
	var td: Dictionary = g.ch.talent_def()
	if not td.is_empty():
		rows.append(["赋", td.get("name", "天赋") + ("" if g.ch.elite >= 1 else "（精英一解锁）"), td.get("desc", ""), g.ch.elite >= 1, false, ""])
	# 普攻形态（docs/91 §0.5）：已达成的精英化节点写了 attack {name, desc} 的，接在天赋后面（除精英化演出外，局内只有这里看得到）
	for n in g.ch.progression():
		if n is Dictionary and n.get("type", "") == "elite" and n.get("attack", null) is Dictionary and g.ch.elite >= int(n.get("level", 0)):
			rows.append(["攻", "%s（精英%s）" % [str(n.attack.get("name", "普攻")), ["", "一", "二"][clampi(int(n.get("level", 1)), 0, 2)]], str(n.attack.get("desc", "")), true, false, ""])
	return rows


# ================================================================ 电脑三栏：按指挥台统一（docs/222 §19，11-05 用户认可示意图 Claude outputs/stats_panel_1105）
## 不画框、不用彩色标签片，只留一对直角刻度；三栏顺序同指挥台（左 生存 / 中 攻击与技能 / 右 编队、指令、羁绊、成长、藏品）；
## 共用指挥台部件（头像刻度环、马灯、细线、方头像、指令牌）；常态黑白灰，青 = 当前 / 可操作，金 = 灯火 / 羁绊，洋红 = 危险。
## 编队每行的成长进度点：鼠标移上去弹出这名干员的成长节点（已选 / 下一步 / 未选）。只管桌面，手机是五页版（draw_phone_v3）。
const V3_WHITE := Color(0.925, 0.933, 0.941)
const V3_GREY := Color(0.588, 0.612, 0.643)
var _hv   # screens/hud.gd

## 入场 / 退场动效（用户 11-05「属性图出来的时候可以增加动效」）：整套 ≤ 0.5 秒，打开当帧就能操作（格子照常登记）；
## 减少动态效果时直接终态。三栏依次入场（错开 0.06 秒，暗幕从栏上退去 + 上移 10 像素）；头像刻度环一格格亮、生命 / 灯火细线
## 从 0 长到当前值、数字从 0 滚上来；编队成长进度点逐个点亮。关闭：一层暗幕 0.15 秒淡出
const ANIM_GAP := 0.06
const ANIM_DUR := 0.3
const CLOSE_T := 0.15
var _last_frame := -10
var _tips: Array = []   # 本帧要画的编队技能提示：[干员, 中心 x, 底边 y]
var _open_rt := 0.0
var _close_rt := -9.0
var _at := 9.0   # 本帧距打开的真实秒数


func _anim_tick() -> void:
	var f: int = Engine.get_process_frames()
	if f - _last_frame > 2:
		_open_rt = UM.now()
	_last_frame = f
	_at = UM.now() - _open_rt


## 第 delay 秒起、dur 秒内 0 → 1（缓出）；减少动态效果时恒为 1
func _ak(delay: float, dur := ANIM_DUR) -> float:
	if UM.rm():
		return 1.0
	return UM.out_cubic(clampf((_at - delay) / dur, 0.0, 1.0))


## 标签后面那个值离标签左边多远：中文用原来的数 zh，外文按标签译文的宽让开（docs/276 §16.7）
func _lab_dx(lab: String, size: int, zh: float, gap: float) -> float:
	return maxf(zh, _hv.v2.twidth(lab, size) + gap) if UI.Loc.on() else zh


## 一栏的入场：画完后在栏上盖一层随时间退去的暗幕
func _curtain(r: Rect2, k: float) -> void:
	if k < 1.0:
		g.hud.draw_rect(r, Color(0.008, 0.012, 0.018, 0.97 * (1.0 - k)))


## 关闭后的淡出（hud 每帧调）：上一帧还画着属性栏、这一帧不在 STATS 了，就盖一层 0.15 秒退去的暗幕
func draw_close_fade(vs: Vector2) -> void:
	var f: int = Engine.get_process_frames()
	if g.state != Game.S.STATS and f - _last_frame == 1 and not Cfg.touch_device():
		_close_rt = UM.now()
	if UM.rm():
		return
	var k: float = (UM.now() - _close_rt) / CLOSE_T
	if k >= 0.0 and k < 1.0 and g.state != Game.S.STATS:
		g.hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.008, 0.012, 0.018, 0.9 * (1.0 - k)))


func _v3_head(x: float, y: float, w: float, cn: String, en: String) -> void:
	_hv.v2.txt(Vector2(x, y), cn, 16, V3_WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UI.name_font(g.font))
	var cw: float = _hv.v2.twidth(cn, 16)
	_hv.v2.cap(Vector2(x + cw + 8, y - 1), en, 6.0, V3_GREY, 1.6)
	g.hud.draw_rect(Rect2(x, y + 8, w, 1), Color(1, 1, 1, 0.2))
	g.hud.draw_rect(Rect2(x, y + 7.5, 18, 2), V3_WHITE)


func _v3_row(x: float, y: float, w: float, lab: String, val: String, fs := 14) -> void:
	if UI.Loc.on():   # 外文标签长：标签和数值一起缩进这一行，不叠在一起（docs/276 §16.7）
		var a := UI.Loc.s(lab)
		var b := UI.Loc.s(val)
		var pf := UI.pair_fit(g.font, a, b, UI._ks(g.hud, fs), w - 12.0, UI.fs(10))
		_px_txt(pf[0], Vector2(x, y), a, pf[2], UI.small_ink(V3_GREY, fs))
		g.hud.draw_string(pf[1], Vector2(x + w - pf[1].get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, pf[2]).x, y), b, HORIZONTAL_ALIGNMENT_LEFT, -1, pf[2], V3_WHITE)
		g.hud.draw_rect(Rect2(x, y + 7, w, 1), Color(1, 1, 1, 0.07))
		return
	_hv.v2.txt(Vector2(x, y), lab, fs, V3_GREY)
	var vw: float = minf(_hv.v2.twidth(val, fs), w * 0.62)
	UI.text_fit(g.hud, g.font, Vector2(x + w - vw, y), val, fs, V3_WHITE, w * 0.62, 10)
	g.hud.draw_rect(Rect2(x, y + 7, w, 1), Color(1, 1, 1, 0.07))


func _v3_hair(x: float, y: float, w: float, frac: float, col: Color, ticks: Array = []) -> void:
	g.hud.draw_rect(Rect2(x, y, w, 1.6), Color(1, 1, 1, 0.16))
	g.hud.draw_rect(Rect2(x, y - 0.8, w * clampf(frac, 0.0, 1.0), 3.2), col)
	for t in ticks:
		g.hud.draw_rect(Rect2(x + w * float(t) - 0.5, y - 3, 1, 7.6), Color(1, 1, 1, 0.45))


func draw_v3(vs: Vector2) -> void:
	_hv = g.hud_view
	_anim_tick()
	g.hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.008, 0.012, 0.018, 0.95))
	g.stats_cells.clear()
	var L := 50.0
	var T := 40.0
	var R: float = vs.x - 50.0
	var B: float = vs.y - 40.0
	var tc := Color(1, 1, 1, 0.45)
	g.hud.draw_polyline(PackedVector2Array([Vector2(L, T + 12), Vector2(L, T), Vector2(L + 12, T)]), tc, 1.0)
	g.hud.draw_polyline(PackedVector2Array([Vector2(R, B - 12), Vector2(R, B), Vector2(R - 12, B)]), tc, 1.0)
	_v3_header(L, T, R)
	_curtain(Rect2(L, T - 20.0, R - L, 118.0), _ak(0.0, 0.2))
	var top: float = T + 118.0
	var gap := 34.0
	var cw: float = (R - L - 2.0 * gap) / 3.0
	var xs: Array = [L, L + cw + gap, L + 2.0 * (cw + gap)]
	for i in [1, 2]:
		g.hud.draw_rect(Rect2(float(xs[i]) - gap / 2.0, top - 4, 1, B - top - 24), Color(1, 1, 1, 0.08))
	for i in 3:
		var k: float = _ak(ANIM_GAP * (i + 1))
		var dy: float = 10.0 * (1.0 - k)
		g.hud.draw_set_transform(Vector2(0, dy))
		match i:
			0:
				_v3_survival(float(xs[0]), top, cw)
			1:
				_v3_offense(float(xs[1]), top, cw, B - 28.0)
			_:
				_v3_squad(float(xs[2]), top, cw, B - 28.0)
		g.hud.draw_set_transform(Vector2.ZERO)
		_curtain(Rect2(float(xs[i]) - 6.0, top - 8.0, cw + 12.0, B - top), k)
	var back: String = Pad.hint("%s / ESC 返回" % PlayKeys.both("stats", false), "SELECT / Ⓑ 返回", "点空白处返回")
	_hv.v2.txt(Vector2(R - _hv.v2.twidth(back, 11) - (9.0 if UI.Loc.on() else 0.0), B - 8), back, 11, V3_GREY)   # 外文：末字让开右下角的角标
	_v3_tips(vs)
	for t in _tips:   # 编队栏技能提示（docs/290）：压在三栏与其余提示之上
		_hv.v3.skill_tip(t[0], t[1], t[2], vs, 1.25)


func _v3_header(L: float, T: float, R: float) -> void:
	var ld = g.squad.leader() if g.squad.leader() != null else g.ch
	var c := Vector2(L + 46, T + 50)
	var r := 32.0
	var RR := r + 5.0
	g.hud.draw_circle(c, r + 1, Color(0, 0, 0, 0.6))
	if _hv.ult != null and _hv.ult.v != null:
		_hv.ult.v._avatar_hi(ld, c, r)
	if g.ult != null:
		var full: bool = g.ult.full()
		var ek: float = clampf(g.ult.energy / 100.0, 0.0, 1.0) * _ak(0.05, 0.4)   # 入场：刻度一格格亮到当前充能
		for i in 40:
			var a: float = -PI / 2.0 + TAU * i / 40.0
			var lit: bool = i < int(round(40 * ek))
			g.hud.draw_line(c + Vector2.from_angle(a) * (RR + 2.6), c + Vector2.from_angle(a) * (RR + (6.0 if i % 10 == 0 else 4.4)), (UI.CYAN if full else V3_WHITE) if lit else Color(1, 1, 1, 0.16), 1.0)
		g.hud.draw_arc(c, RR, 0.0, TAU, 56, Color(1, 1, 1, 0.2), 3.0, true)
		if ek > 0.0:
			g.hud.draw_arc(c, RR, -PI / 2.0, -PI / 2.0 + TAU * ek, 56, UI.CYAN if full else V3_WHITE, 3.0, true)
	var lvs: String = "LV %d" % g.level
	var lw: float = UI.cwidth(g.font, lvs, 10) + 12.0
	var lr := Rect2(c.x - lw / 2.0, c.y - RR - 13.0, lw, 15.0)
	g.hud.draw_rect(lr, Color(0.02, 0.03, 0.05, 0.92))
	g.hud.draw_rect(lr, Color(1, 1, 1, 0.35), false, 1.0)
	UI.ctext(g.hud, g.font, Vector2(lr.position.x, lr.end.y - 3.0), lvs, 10, V3_WHITE, HORIZONTAL_ALIGNMENT_CENTER, lw)
	var nx: float = L + 100.0
	var ln: String = ld.display_name()
	_hv.v2.txt(Vector2(nx, T + 46), ln, 28, V3_WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UI.name_font(g.font))
	_hv.v2.cap(Vector2(nx + _hv.v2.twidth(ln, 28) + 14, T + 44), str(ld.def.get("en", str(ld.id).to_upper())).to_upper() + "  ·  LEADER", 6.5, V3_GREY, 2.0)
	var meta: String = "%s  /  编队 %d/%d  /  %s  /  %s" % [str(ld.cls), g.squad.size(), g.squad.cap(), D.tier_name(g.tier), g.endg.cur_name()]
	_hv.v2.txt(Vector2(nx, T + 70), meta, 12, V3_GREY)
	var tags: Array = g.ch.display_tags()
	if not tags.is_empty():
		_hv.v2.txt(Vector2(nx, T + 90), "特性  " + " · ".join(tags), 12, Color(V3_GREY.r, V3_GREY.g, V3_GREY.b, 0.85))
	# 右：本局读数
	var dt: float = maxf(0.0, g.t - g.trial.started_at) if g.trial.active else g.t
	var rx: float = R - 4.0
	for it in [["源石锭", str(g.ingots)], ["藏品", str(g.relics.size())], ["击杀", str(g.kills)], ["时间", "%02d:%02d" % [int(dt) / 60, int(dt) % 60]]]:
		var vw: float = _hv.v2.big(Vector2(rx, T + 50), it[1], 22, V3_WHITE, 2)
		var lb: String = _count_label(it[0], 11, maxf(vw, 40.0) + 22.0)
		_hv.v2.txt(Vector2(rx - _hv.v2.twidth(lb, 11), T + 68), lb, 11, V3_GREY)
		rx -= maxf(vw, 40.0) + 32.0


## 右上读数的小标：全名放得下就写全名，放不下用短写（英文 Originium Ingots → Ingots），不压到身后 HUD 的按钮；中文两种写法一样
func _count_label(zh: String, size: int, room: float) -> String:
	return zh if _hv.v2.twidth(zh, size) <= room else UI.Loc.short(zh)


func _v3_survival(x: float, top: float, w: float) -> void:
	_v3_head(x, top + 10, w, "生存", "SURVIVAL")
	var y: float = top + 44
	_hv.v3._lantern(Vector2(x + 13, y + 46), 1.0)
	var gx: float = x + 40
	var bw: float = x + w - gx
	_hv.v2.txt(Vector2(gx, y + 6), "生命", 13, V3_GREY)
	for q in g.shield_max:
		UI.diamond(g.hud, Vector2(gx + 36 + q * 10, y + 1), 3.5, Color(0.5, 0.85, 1.0) if q < g.shield else Color(1, 1, 1, 0.14), Color(0.6, 0.9, 1.0, 0.8))
	var low: bool = g.hp / g.max_hp < 0.3
	var sw: float = _hv.v2.big(Vector2(x + w, y + 8), "/ %d" % int(g.max_hp), 10, V3_GREY, 2)
	var kv: float = _ak(ANIM_GAP, 0.4)   # 入场：数字从 0 滚到当前数、细线从 0 长到当前值
	_hv.v2.big(Vector2(x + w - sw - 4, y + 8), "%d" % int(round(g.hp * kv)), 24, UI.RED if low else V3_WHITE, 2)
	_v3_hair(gx, y + 16, bw, g.hp / g.max_hp * kv, UI.RED if low else V3_WHITE)
	if g.has_lamp:   # 无灯火主题不画灯火条（docs/412 B38 / B39）
		var li: Array = _hv.v2.lamp_item()
		var lc: Color = UI.GOLD if g.lamp >= 30.0 else UI.RED
		_hv.v2.txt(Vector2(gx, y + 42), "灯火", 13, V3_GREY)
		_hv.v2.txt(Vector2(gx + _lab_dx("灯火", 13, 36.0, 6.0), y + 42), str(li[0]).replace("灯火", ""), 13, lc)
		_hv.v2.big(Vector2(x + w, y + 44), "%d" % int(round(g.lamp * kv)), 18, lc, 2)
		_v3_hair(gx, y + 52, bw, g.lamp / 100.0 * kv, lc, [0.3, 0.7])
	y += 86
	var rows0 := [
		["生命回复", regen_text()], ["物理减伤 / 法抗", armor_text()], ["闪避 物 / 法", "%d%% / %d%%" % [int(minf(g.dodge + g.dodge_phys, 0.6) * 100.0), int(minf(g.dodge + g.dodge_arts, 0.6) * 100.0)]],
		["移动速度", "%d" % int(g.speed)], ["拾取范围", "%d" % int(g.pickup)], ["受击灯火损失", "×%.2f" % g.lamp_decay],
		["照亮范围", "%d" % int(g.lamp_r())],
		["护盾", ("%d / %d · 每 %.1f 秒" % [g.shield, g.shield_max, g.shield_every]) if g.shield_max > 0 else "无"],
	]
	if not g.has_lamp:
		rows0 = rows0.filter(func(r): return r[0] != "受击灯火损失" and r[0] != "照亮范围")
	for row in rows0:
		_v3_row(x, y, w, row[0], row[1])
		y += 30


## 挨着的两条短数值并成一行（标签加数值写得进半栏的才算短）；长的自己占一行
const PAIR_GAP := 24.0
func _pair_rows(rows: Array, half: float) -> Array:
	var out: Array = []
	var open := false   # 最后一行还能再放一条
	for r in rows:
		var short: bool = _hv.v2.twidth(r[0], 14) + _hv.v2.twidth(r[1], 14) + 12.0 <= half
		if short and open:
			out.back().append(r)
		else:
			out.append([r])
		open = short and not open
	return out


func _v3_offense(x: float, top: float, w: float, bottom: float) -> void:
	_v3_head(x, top + 10, w, "攻击", "OFFENSE")
	var y: float = top + 44
	var rows1: Array = g.ch.stats_rows()
	rows1.append_array([["近战 / 远程", "×%.2f / ×%.2f" % [g.melee_mult, g.ranged_mult]], ["物理 / 法术", "×%.2f / ×%.2f" % [g.phys_mult, g.arts_mult]]])
	rows1.append_array(rush_rows())
	var step := 28.0
	if UI.Loc.on():   # 外文说明行数多，界面大小 110% 时下面的技能块只剩一行：数值行收紧一点（最少 21），让最长的一条技能写得全（docs/276 §16.7）
		var need := 6.0
		for rw in skill_rows_data():
			need = maxf(need, 6.0 + g.result_screen.skill_row_full_h(Rect2(x - 14, y, w + 28, 100.0), rw, 11))
		var left: float = bottom - (y + rows1.size() * step + 12.0 + (34.0 if not g.dmg_out.is_empty() else 26.0) + 20.0)
		step = clampf(step - (need - left) / maxf(1.0, rows1.size()), 21.0, step)
	var lines: Array = rows1.map(func(r): return [r])   # 每行画哪几条
	var half: float = (w - PAIR_GAP) / 2.0
	if g.panel_ui.squeezed():   # 中文界面放大时这一栏矮了，数值行多的队长（水月）下面写不下两条技能：短的数值两条并一行，再不够才收行距（最少 21）；其余照旧滚轮（docs/276 §16.7）
		var need2 := 6.0
		for rw in skill_rows_data().slice(0, 2):
			need2 += g.result_screen.skill_row_full_h(Rect2(x - 14, y, w + 28, 100.0), rw, 11)
		var fit: float = bottom - need2 - (y + 12.0 + (34.0 if not g.dmg_out.is_empty() else 26.0) + 20.0)   # 数值行最多能占多高
		if rows1.size() * step > fit:
			lines = _pair_rows(rows1, half)
			step = clampf(fit / lines.size(), 21.0, step)
	for ln in lines:
		for k in ln.size():
			_v3_row(x + k * (half + PAIR_GAP), y, w if ln.size() == 1 else half, ln[k][0], ln[k][1])
		y += step
	# 本局伤害构成：一根分段细条 + 前三名图例
	_hv.v2.txt(Vector2(x, y), "本局伤害构成", 14, V3_GREY)
	y += 12
	var total := 0.0
	for kk in g.dmg_out:
		total += g.dmg_out[kk]
	if total > 0.0:
		var ks: Array = g.dmg_out.keys()
		ks.sort_custom(func(a, b): return g.dmg_out[a] > g.dmg_out[b])
		var cols := [V3_WHITE, Color(0.75, 0.77, 0.8), Color(0.5, 0.54, 0.58)]
		var xx := x
		var lx := x
		for i in ks.size():
			var f: float = g.dmg_out[ks[i]] / total
			var col: Color = cols[i] if i < 3 else Color(0.28, 0.3, 0.33)
			g.hud.draw_rect(Rect2(xx, y, maxf(0.0, w * f - 1.0), 3), col)
			xx += w * f
			if i < 3:
				g.hud.draw_rect(Rect2(lx, y + 11, 6, 6), col)
				var lab: String = "%s %d%%" % [preload("res://scripts/run/run_stats.gd").src_text(str(ks[i])), int(round(f * 100.0))]
				_hv.v2.txt(Vector2(lx + 10, y + 18), lab, 11, Color(V3_WHITE.r, V3_WHITE.g, V3_WHITE.b, 0.85))
				lx += _hv.v2.twidth(lab, 11) + 24.0
		y += 34
	else:
		_hv.v2.txt(Vector2(x, y + 10), "—", 12, V3_GREY)
		y += 26
	_v3_head(x, y + 4, w, "技能", "SKILLS")
	y += 20
	# 放不下就滚轮（docs/290，用户 11-06「技能那一栏放不下，可以改成滚轮」）：每行按说明全文算高、不截断，
	# 从偏移那行往下放得下几行画几行；原来是把说明压成一行「…」，天赋行还是会掉出面板
	_skill_list("skills", Rect2(x - 14, y, w + 28, bottom - y), 11, 14, true)


## 按实际像素字号画一行带投影的字（外文排法用，字号由 UI.word_fit / pair_fit 算好）。s 传译好的；right = pos.x 是右端
func _px_txt(font: Font, pos: Vector2, s: String, px: int, col: Color, right := false) -> void:
	if right:
		pos.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	g.hud.draw_string(font, pos + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _hv.v2.SHADOW)
	g.hud.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## 外文的编队一人两行（桌面 / 手机共用，docs/276 §16.7）：名字让开右边的成长点（dots_x = 点的左端），LEADER 小标跟不下就不画（头一位就是队长）；
## 第二行「职业 · 精英化」和「下一步 …」一起缩进 tx–rx，放不下时「下一步」折到第三行。返回这一人比中文多占的高
func _squad_text_loc(o, tx: float, rx: float, dots_x: float, y1: float, y2: float, ns: int, cs: int, cap_s: float, nxt: String, nxt_col: Color) -> float:
	var nf: Font = UI.name_font(g.font)
	var nm: String = UI.Loc.s(o.display_name())
	var room: float = dots_x - 8.0 - tx
	var f := UI.word_fit(nf, nm, UI._ks(g.hud, ns), room, UI.fs(10))
	_px_txt(f[0], Vector2(tx, y1), nm, f[1], V3_WHITE)
	if o.is_leader and f[2] + 6.0 + UI.en_width(UI.latin(true), "LEADER", int(round(cap_s)), 1.4) <= room:
		_hv.v2.cap(Vector2(tx + 6.0 + f[2], y1 - 1.0), "LEADER", cap_s, UI.CYAN, 1.4)
	var a: String = UI.Loc.s("%s · %s" % [o.cls, ["精零", "精一", "精二"][clampi(o.elite, 0, 2)]])
	var b: String = UI.Loc.s(nxt)
	var hi: int = UI._ks(g.hud, cs)
	var pf := UI.pair_fit(g.font, a, b, hi, rx - tx - 12.0, UI.fs(10))
	var gap: float = rx - tx - pf[0].get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, pf[2]).x - pf[1].get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, pf[2]).x
	if gap >= 8.0:
		_px_txt(pf[0], Vector2(tx, y2), a, pf[2], UI.small_ink(V3_GREY, cs))
		_px_txt(pf[1], Vector2(rx, y2), b, pf[2], nxt_col, true)
		return 0.0
	_px_txt(g.font, Vector2(tx, y2), a, hi, UI.small_ink(V3_GREY, cs))
	var bf := UI.word_fit(g.font, b, hi, rx - tx, UI.fs(10))
	var lh: float = roundf(hi * 1.25)
	_px_txt(bf[0], Vector2(tx, y2 + lh), b, bf[1], nxt_col)
	return lh


func _v3_squad(x: float, top: float, w: float, bottom: float) -> void:
	_tips = []
	_v3_head(x, top + 10, w, "编队", "SQUAD  %d / %d" % [g.squad.size(), g.squad.cap()])
	var y: float = top + 34
	var sq := 30.0
	var mouse2 := g.hud.get_local_mouse_position()
	for o in g.squad.ops:
		var hd: Array = _hv.ult.v._hi_head(o) if _hv.ult != null and _hv.ult.v != null else []
		g.hud.draw_rect(Rect2(x, y, sq, sq), Color(0, 0, 0, 0.5))
		if not hd.is_empty():
			g.hud.draw_texture_rect_region(hd[0], Rect2(x, y, sq, sq), hd[1])
		g.hud.draw_rect(Rect2(x, y, sq, sq), Color(1, 1, 1, 0.2), false, 1.0)
		var nm: String = o.display_name()
		if not UI.Loc.on():
			_hv.v2.txt(Vector2(x + 40, y + 13), nm, 14, V3_WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UI.name_font(g.font))
			if o.is_leader:
				_hv.v2.cap(Vector2(x + 46 + _hv.v2.twidth(nm, 14), y + 12), "LEADER", 5.5, UI.CYAN, 1.4)
			_hv.v2.txt(Vector2(x + 40, y + 29), "%s · %s" % [o.cls, ["精零", "精一", "精二"][clampi(o.elite, 0, 2)]], 11, V3_GREY)
		# 技能细格（docs/290，同指挥台头像下那行）：头像正下方；鼠标移上去弹出三招名字与状态
		var skr := Rect2(x, y + sq + 3.0, sq, 3.0)
		_hv.v3._skill_segs(o, skr.position.x, skr.position.y, skr.size.x, skr.size.y, 1.0)
		if Rect2(x, y, sq, sq + 8.0).has_point(mouse2):
			_tips.append([o, x + sq / 2.0, y - 4.0])
		# 成长进度：普通节点圆点、精英化菱形；选过的亮。整块是悬停区（弹出节点表）
		var pg: Array = o.prog_view()
		var dx0: float = x + w - pg.size() * 12.0 - 2.0
		var kd: float = _ak(ANIM_GAP * 3.0 + 0.04 * float(g.squad.ops.find(o)), 0.3)   # 入场：已选的点按顺序逐个亮
		for k in pg.size():
			var dc := Vector2(dx0 + k * 12.0 + 4.0, y + 9)
			var done: bool = k < o.prog and float(k) < kd * float(maxi(1, o.prog))
			var cc: Color = V3_WHITE if done else Color(1, 1, 1, 0.25)
			if str(pg[k].get("type", "")) == "elite":
				UI.diamond(g.hud, dc, 4.0, cc if done else Color(0, 0, 0, 0), cc)
			else:
				g.hud.draw_circle(dc, 2.6, cc)
		var pr := Rect2(dx0 - 4.0, y, pg.size() * 12.0 + 8.0, 18.0)
		g.stats_cells.append([pr, "prog", o])
		if pr.has_point(mouse2):
			g.hud.draw_rect(pr, Color(1, 1, 1, 0.5), false, 1.0)
		var nn: Dictionary = o.next_node()
		var nxt: String = ("下一步 " + str(nn.get("name", ""))) if not nn.is_empty() else "已满"
		var nc: Color = Color(V3_WHITE.r, V3_WHITE.g, V3_WHITE.b, 0.7) if not nn.is_empty() else UI.GOLD
		if UI.Loc.on():
			y += _squad_text_loc(o, x + 40, x + w, dx0, y + 13, y + 29, 14, 11, 5.5, nxt, nc)
		else:
			_hv.v2.txt(Vector2(x + w - _hv.v2.twidth(nxt, 11), y + 29), nxt, 11, nc)
		y += sq + 12.0
	g.hud.draw_rect(Rect2(x, y, w, 1), Color(1, 1, 1, 0.1))
	y += 12
	# 小队指令牌（同指挥台）
	var tile := 32.0
	_hv.v3._cmd_block(x, y + tile + 2.0, tile, _hv.v3._rush_text(), _hv.v2.seg_index(), 1.3)
	y += tile + 34.0
	if not g.weapons.is_empty():
		_hv.v2.txt(Vector2(x, y), "支援", 13, V3_GREY)
		var ax: float = x + _lab_dx("支援", 13, 48.0, 10.0)
		for wid in g.weapons:
			var ws: String = "%s Lv.%d" % [D.WEAPONS[wid].name, g.weapons[wid]]
			_hv.v2.txt(Vector2(ax, y), ws, 12, V3_WHITE)
			ax += _hv.v2.twidth(ws, 12) + 18
		y += 24
	var fm: Array = LinkBond.formed_now(g)
	if not fm.is_empty():
		_hv.v2.txt(Vector2(x, y), "羁绊", 13, V3_GREY)
		for b in fm:
			UI.diamond(g.hud, Vector2(x + 50, y - 4), 3.5, UI.GOLD)
			if UI.Loc.on():   # 外文：放不下折两行，不截羁绊名（docs/276 §16.7）
				var bf := UI.rows_any(g.font, LinkBond.row_text(b), 12, w - 60.0, 2)
				UI.draw_rows(g.hud, bf.font, Vector2(x + 60, y), bf, Color(V3_WHITE.r, V3_WHITE.g, V3_WHITE.b, 0.85))
				y += (bf.lines.size() - 1) * float(bf.lh)
			else:
				UI.text_fit(g.hud, g.font, Vector2(x + 60, y), LinkBond.row_text(b), 12, Color(V3_WHITE.r, V3_WHITE.g, V3_WHITE.b, 0.85), w - 60, 10)
			y += 20
		y += 6
	# 成长 + 藏品：图标格（悬停看效果）。放不下就滚轮（docs/290，用户 11-06「放不下的全部加上滚轮」）：
	# 两块按「行」排成一列（小标题一行、每排图标一行），鼠标在这块上滚动；不再把前面的藏品收成「+N」
	var cs := 30.0
	var pitch := 35.0
	var per: int = maxi(1, int(w / pitch))
	var lines: Array = []   # [种类, 数据, 行高]
	if not g.growth.is_empty():
		lines.append(["ghead", null, 18.0])
		var gids: Array = g.growth.keys()
		for k in range(0, gids.size(), per):
			lines.append(["grow", gids.slice(k, k + per), pitch])
	lines.append(["rhead", null, 18.0])
	for k in range(0, g.relics.size(), per):
		lines.append(["rel", range(k, mini(k + per, g.relics.size())), pitch])
	var area := Rect2(x, y, w, bottom - y)
	var off: int = _scroll("squad_items", area, lines.map(func(l): return float(l[2])))
	var ly: float = y
	for li in range(off, lines.size()):
		var ln: Array = lines[li]
		if ly + float(ln[2]) > bottom + 0.5:
			break
		match str(ln[0]):
			"ghead":
				_hv.v2.txt(Vector2(x, ly + 12), "成长", 13, V3_GREY)
			"rhead":
				_hv.v2.txt(Vector2(x, ly + 12), "藏品", 13, V3_GREY)
				var nx: float = maxf(34.0, _hv.v2.twidth("藏品", 13) + 8.0) if UI.Loc.on() else 34.0   # 外文标题长，件数跟着往右让
				_hv.v2.big(Vector2(x + nx, ly + 13), str(g.relics.size()), 13, V3_WHITE)
				var hint: String = "点图标查看效果" if Pad.touch_ui() else ("悬停看效果 · 滚轮翻看" if lines.size() > 0 and _sc_more.get("squad_items", false) else "悬停看效果")
				_hv.v2.txt(Vector2(x + w - _hv.v2.twidth(hint, 11), ly + 12), hint, 11, V3_GREY)
			"grow":
				var gc := Vector2(x, ly)
				for gid in ln[1]:
					g.hud.draw_rect(Rect2(gc, Vector2(cs, cs)), Color(0, 0, 0, 0.4))
					g.hud.draw_rect(Rect2(gc, Vector2(cs, cs)), Color(1, 1, 1, 0.16), false, 1.0)
					var gt: Texture2D = g.tex.get("growth_" + gid)
					if gt != null:
						g.hud.draw_texture_rect(gt, Rect2(gc + Vector2(3, 3), Vector2(cs - 6, cs - 6)), false)
					UI.text(g.hud, g.font, gc + Vector2(cs - 18, cs - 1), "×%d" % g.growth[gid], 10, V3_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 18, 2)
					g.stats_cells.append([Rect2(gc, Vector2(cs, cs)), "growth", gid])
					gc.x += pitch
			_:
				var rc := Vector2(x, ly)
				for ri in ln[1]:
					var rd: Dictionary = g.RL[g.relics[ri]]
					var cr := Rect2(rc, Vector2(cs, cs))
					var hov: bool = cr.has_point(mouse2)
					g.hud.draw_rect(cr, Color(0, 0, 0, 0.4) if not hov else Color(1, 1, 1, 0.12))
					g.hud.draw_rect(cr, Color(1, 1, 1, 0.16) if not hov else V3_WHITE, false, 1.0)
					var rt: Texture2D = g.tex.get("relic_" + g.relics[ri])
					if rt != null:
						g.hud.draw_texture_rect(rt, Rect2(rc + Vector2(3, 3), Vector2(cs - 6, cs - 6)), false)
					else:
						UI.text(g.hud, g.font, rc + Vector2(0, cs * 0.68), UI.Loc.s(str(rd.name)).substr(0, 1), int(cs * 0.42), V3_WHITE, HORIZONTAL_ALIGNMENT_CENTER, cs)
					var rl: int = g.rfx.lv.get(g.relics[ri], 1)
					if rl > 1:
						UI.text(g.hud, g.font, rc + Vector2(cs - 18, cs - 1), "L%d" % rl, 10, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 18, 2)
					g.stats_cells.append([cr, "relic", g.relics[ri]])
					rc.x += pitch
		ly += float(ln[2])


## 外文：一条太长的说明写得下哪几整句（_skill_list 每帧都问，按原文、宽、高、字号、语言记住；docs/276 §16.7）
var _sk_face := {}
func _skill_face(desc: String, sr: Rect2, room: float, dfs: int, pad: float) -> String:
	var key := "%.1f|%.1f|%d|%.1f|%s|%s" % [sr.size.x, room, UI.fs(dfs), pad, UI.Loc.lang, desc]
	if not _sk_face.has(key):
		if _sk_face.size() >= 64:
			_sk_face.clear()
		_sk_face[key] = UI.face_text(desc, func(t: String) -> bool: return g.result_screen.skill_row_full_h(sr, ["", "", t], dfs, pad) <= room)
	return _sk_face[key]


## 技能列表（桌面技能栏 / 手机技能页共用）：每行按说明全文算高、不截断，从偏移那行往下放得下几行画几行
func _skill_list(key: String, sr: Rect2, dfs: int, nfs: int, mono: bool, pad := 0.0) -> void:
	var rows: Array = skill_rows_data()
	var hs: Array = rows.map(func(rw): return g.result_screen.skill_row_full_h(sr, rw, dfs, pad))
	if UI.Loc.on():   # 外文：一行说明比整块还高的，只写放得下的整句（接在行末第 7 项），悬停看全文；不然滚到底是空的（docs/276 §16.7）
		var room := sr.size.y - 6.0
		for k in rows.size():
			if float(hs[k]) > room:
				rows[k].append(_skill_face(str(rows[k][2]), sr, room, dfs, pad))
				hs[k] = minf(room, g.result_screen.skill_row_full_h(sr, rows[k], dfs, pad))
	var off: int = _scroll(key, Rect2(sr.position, sr.size - Vector2(14, 6)), hs)
	var take: Array = []
	var used := 0.0
	for k in range(off, rows.size()):
		if not take.is_empty() and used + float(hs[k]) > sr.size.y - 6.0 + 0.5:
			break
		take.append(rows[k])
		used += float(hs[k])
	g.result_screen.draw_generic_skill_rows(sr, sr.position.y, take, dfs, nfs, mono, pad)


# ================================================================ 放不下就滚轮（docs/290，用户 11-06）
## 面板里一块列表放不下时：按「行」滚动（行高可以不一样），鼠标在哪块上就滚哪块；右沿一道细滚动条。
## 每帧画的时候登记区域并把偏移夹进范围，所以滚过头也没事。打开面板时回到顶上（game.gd 进 STATS 时调 reset_scroll）
var _sc := {}        # 区域名 → 行偏移
var _sc_rect := {}   # 区域名 → 本帧可滚区域
var _sc_more := {}   # 区域名 → 本帧是否放不下（要滚）


## 返回这块区域本帧的起始行。hs = 每行高度；最后一屏刚好把最后一行放进来
func _scroll(key: String, r: Rect2, hs: Array) -> int:
	var max_off := 0
	var acc := 0.0
	for k in range(hs.size() - 1, -1, -1):
		acc += float(hs[k])
		if acc > r.size.y + 0.5:
			max_off = k + 1
			break
	var off: int = clampi(int(_sc.get(key, 0)), 0, max_off)
	_sc[key] = off
	_sc_rect[key] = r
	_sc_more[key] = max_off > 0
	if max_off > 0:
		var tr := Rect2(r.end.x + 8.0, r.position.y + 2.0, 2.0, r.size.y - 4.0)
		g.hud.draw_rect(tr, Color(1, 1, 1, 0.1))
		var tot := 0.0
		var before := 0.0
		for k in hs.size():
			tot += float(hs[k])
			if k < off:
				before += float(hs[k])
		var th: float = maxf(14.0, tr.size.y * minf(1.0, r.size.y / maxf(1.0, tot)))
		var ty: float = tr.position.y + (tr.size.y - th) * (float(off) / float(max_off))
		g.hud.draw_rect(Rect2(tr.position.x, ty, tr.size.x, th), V3_WHITE)
	return off


## 滚轮（game.gd 在 STATS 里转来）：鼠标所在那块滚一行；没落在可滚区域上返回 false
func wheel(dy: int, at := Vector2(-1.0, -1.0)) -> bool:
	var mp: Vector2 = at if at.x >= 0.0 else g.hud.get_local_mouse_position()
	for key in _sc_rect:
		if (_sc_rect[key] as Rect2).has_point(mp) and _sc_more.get(key, false):
			_sc[key] = maxi(0, int(_sc.get(key, 0)) + dy)
			Sfx.play("ui_move", -10.0)
			return true
	return false


func reset_scroll() -> void:
	_sc.clear()


## 触屏：p 落在一块放不下（能滚）的区域上（touch.gd 按下时问，是的话这根手指拖动就滚这块）
func scroll_hit(p: Vector2) -> bool:
	for key in _sc_rect:
		if (_sc_rect[key] as Rect2).has_point(p) and _sc_more.get(key, false):
			return true
	return false

## 悬停提示：藏品 / 成长 / 技能沿用原来的提示框；成长进度点弹出节点表
func _v3_tips(vs: Vector2) -> void:
	var mouse2 := g.hud.get_local_mouse_position()
	for cellinfo in g.stats_cells:
		var cr2: Rect2 = cellinfo[0]
		if cellinfo[1] == "prog" and cr2.has_point(mouse2):
			_v3_prog_pop(vs, cr2, cellinfo[2])
			return
	_draw_footer_tips(vs)


func _v3_prog_pop(vs: Vector2, at: Rect2, o) -> void:
	var pg: Array = o.prog_view()
	var w := 230.0
	if UI.Loc.on():   # 外文节点名长：弹窗按最宽的一行放宽（docs/276 §16.7）
		w = _hv.v2.twidth("%s · 成长" % o.display_name(), 13) + 24.0 + 56.0
		for k in pg.size():
			var sw: float = _hv.v2.twidth("已选" if k < o.prog else ("下一步" if k == o.prog else ""), 11)
			w = maxf(w, 40.0 + _hv.v2.twidth(str(pg[k].get("name", "")), 12) + (sw + 14.0 if sw > 0.0 else 0.0))
		w = clampf(w, 230.0, 420.0)
	var h: float = 40.0 + pg.size() * 20.0
	var p := Vector2(clampf(at.end.x - w, 8.0, vs.x - w - 8.0), at.end.y + 8.0)
	if p.y + h > vs.y - 8.0:
		p.y = at.position.y - h - 8.0
	g.hud.draw_rect(Rect2(p, Vector2(w, h)), Color(0.03, 0.04, 0.05, 0.97))
	g.hud.draw_rect(Rect2(p, Vector2(w, h)), Color(1, 1, 1, 0.35), false, 1.0)
	_hv.v2.txt(p + Vector2(12, 20), "%s · 成长" % o.display_name(), 13, V3_WHITE)
	_hv.v2.cap(p + Vector2(w - 12, 19), "%d / %d" % [mini(o.prog, pg.size()), pg.size()], 6.0, V3_GREY, 1.4, 2)
	for k in pg.size():
		var n: Dictionary = pg[k]
		var yy: float = p.y + 42.0 + k * 20.0
		var done: bool = k < o.prog
		var cc: Color = V3_WHITE if done else Color(1, 1, 1, 0.35)
		var dc := Vector2(p.x + 16, yy - 5)
		if str(n.get("type", "")) == "elite":
			UI.diamond(g.hud, dc, 4.0, cc if done else Color(0, 0, 0, 0), cc)
		else:
			g.hud.draw_circle(dc, 2.6, cc)
		_hv.v2.txt(Vector2(p.x + 28, yy), str(n.get("name", "")), 12, V3_WHITE if done else Color(1, 1, 1, 0.6))
		var st: String = "已选" if done else ("下一步" if k == o.prog else "")
		if st != "":
			_hv.v2.txt(Vector2(p.x + w - 12 - _hv.v2.twidth(st, 11), yy), st, 11, UI.CYAN if st == "下一步" else V3_GREY)


# ================================================================ 手机五页版：按指挥台统一（docs/290，用户 11-06「重做」）
## 五页「属性 / 攻击 / 技能 / 编队 / 藏品」轮流占整个面板（手机字号有下限，三栏放不下），造型同桌面：不画框、不用彩色标签片和藤蔓，
## 只留一对直角刻度；常态黑白灰，青 = 当前页 / 可操作，金 = 灯火 / 羁绊，洋红 = 危险。顶上一行是桌面头部的缩小版
## （头像刻度环 + 名字 + 英文小标签 + 灰字一行 + 右侧本局读数），页签只留字和下划线。放不下的列表手指拖动翻（docs/290）
func draw_phone_v3(vs: Vector2) -> void:
	_hv = g.hud_view
	_anim_tick()
	g.hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.008, 0.012, 0.018, 0.95))
	g.stats_cells.clear()
	_tips = []
	# 触屏安全区（11-13）：左右让开灵动岛 / 圆角、底边让开横条；右上的时间 / 击杀等读数再让到 B站胶囊左边（桌面不走这里）
	var ins: Array = Cfg.hud_ins()
	var L := 28.0 + float(ins[0])
	var T := 14.0 + float(ins[1])
	var R: float = vs.x - 28.0 - float(ins[2])
	var B: float = vs.y - 12.0 - float(ins[3]) * 0.6
	var tc := Color(1, 1, 1, 0.45)
	g.hud.draw_polyline(PackedVector2Array([Vector2(L, T + 12), Vector2(L, T), Vector2(L + 12, T)]), tc, 1.0)
	g.hud.draw_polyline(PackedVector2Array([Vector2(R, B - 12), Vector2(R, B), Vector2(R - 12, B)]), tc, 1.0)
	_phone_header(L + 8.0, T, minf(R, vs.x - Cfg.edge_r(vs, T, T + 64.0) - 8.0) - 8.0)
	# 页签：字 + 下划线（当前页白字、青线）
	var page: int = clampi(g.stats_page, 0, 4)
	var tabs := ["属性", "攻击", "技能", "编队", "藏品"]
	var tabs_en := ["STATS", "OFFENSE", "SKILLS", "SQUAD", "RELICS"]
	var ty: float = T + 74.0
	var tw: float = (R - L - 16.0) / float(tabs.size())
	g.hud.draw_rect(Rect2(L + 8.0, ty + 40.0, R - L - 16.0, 1), Color(1, 1, 1, 0.14))
	for i in tabs.size():
		var tr := Rect2(L + 8.0 + i * tw, ty, tw, 42)
		var on: bool = i == page
		_hv.v2.txt(Vector2(tr.position.x + 10, tr.position.y + 26), tabs[i], 18, V3_WHITE if on else V3_GREY)
		_hv.v2.cap(Vector2(tr.position.x + 18 + _hv.v2.twidth(tabs[i], 18), tr.position.y + 25), tabs_en[i], 7.5, UI.CYAN if on else Color(V3_GREY.r, V3_GREY.g, V3_GREY.b, 0.6), 1.6)
		if on:
			g.hud.draw_rect(Rect2(tr.position.x, ty + 39.0, tr.size.x - 12.0, 3), UI.CYAN)
		g.stats_cells.append([tr, "tab", i])
	var b := Rect2(L + 8.0, ty + 54.0, R - L - 16.0, B - 26.0 - (ty + 54.0))
	var k: float = _ak(ANIM_GAP)
	g.hud.draw_set_transform(Vector2(0, 8.0 * (1.0 - k)))
	match page:
		0:
			_phone_v3_survival(b)
		1:
			_phone_v3_offense(b)
		2:
			_skill_list("p_skills", b, 17, 20, true, 8.0)   # 手机：名字与说明、行与行之间各多空 8，图标 40
		3:
			_phone_v3_squad(b)
		4:
			_phone_v3_relics(b)
	g.hud.draw_set_transform(Vector2.ZERO)
	_curtain(Rect2(b.position - Vector2(6, 6), b.size + Vector2(12, 12)), k)
	var back: String = "点空白处返回" + ("  ·  上下拖动翻看" if _sc_more.values().has(true) else "")
	_hv.v2.txt(Vector2(R - 8.0 - _hv.v2.twidth(back, 13), B - 6), back, 13, V3_GREY)
	_draw_footer_tips(vs)
	for t in _tips:
		_hv.v3.skill_tip(t[0], t[1], t[2], vs, 1.25)


## 手机头部：头像刻度环（终结技充能）+ 等级牌 + 名字 / 英文小标签 + 灰字一行；右侧本局读数
func _phone_header(L: float, T: float, R: float) -> void:
	var ld = g.squad.leader() if g.squad.leader() != null else g.ch
	var c := Vector2(L + 28, T + 40)
	var r := 22.0
	var RR := r + 4.0
	g.hud.draw_circle(c, r + 1, Color(0, 0, 0, 0.6))
	if _hv.ult != null and _hv.ult.v != null:
		_hv.ult.v._avatar_hi(ld, c, r)
	if g.ult != null:
		var full: bool = g.ult.full()
		var ek: float = clampf(g.ult.energy / 100.0, 0.0, 1.0) * _ak(0.05, 0.4)
		g.hud.draw_arc(c, RR, 0.0, TAU, 48, Color(1, 1, 1, 0.2), 2.5, true)
		if ek > 0.0:
			g.hud.draw_arc(c, RR, -PI / 2.0, -PI / 2.0 + TAU * ek, 48, UI.CYAN if full else V3_WHITE, 2.5, true)
	var lvs: String = "LV %d" % g.level
	var lw: float = UI.cwidth(g.font, lvs, 9) + 10.0
	var lr := Rect2(c.x - lw / 2.0, c.y + RR - 4.0, lw, 14.0)
	g.hud.draw_rect(lr, Color(0.02, 0.03, 0.05, 0.92))
	g.hud.draw_rect(lr, Color(1, 1, 1, 0.35), false, 1.0)
	UI.ctext(g.hud, g.font, Vector2(lr.position.x, lr.end.y - 3.0), lvs, 9, V3_WHITE, HORIZONTAL_ALIGNMENT_CENTER, lw)
	var nx: float = L + 66.0
	var ln: String = ld.display_name()
	_hv.v2.txt(Vector2(nx, T + 36), ln, 24, V3_WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UI.name_font(g.font))
	_hv.v2.cap(Vector2(nx + _hv.v2.twidth(ln, 24) + 12, T + 34), str(ld.def.get("en", str(ld.id).to_upper())).to_upper() + "  ·  LEADER", 7.5, V3_GREY, 1.8)
	_hv.v2.txt(Vector2(nx, T + 60), "%s  /  编队 %d/%d" % [str(ld.cls), g.squad.size(), g.squad.cap()], 14, V3_GREY)   # 难度与结局在属性页
	var dt: float = maxf(0.0, g.t - g.trial.started_at) if g.trial.active else g.t
	var rx: float = R
	for it in [["源石锭", str(g.ingots)], ["藏品", str(g.relics.size())], ["击杀", str(g.kills)], ["时间", "%02d:%02d" % [int(dt) / 60, int(dt) % 60]]]:
		var vw: float = _hv.v2.big(Vector2(rx, T + 36), it[1], 20, V3_WHITE, 2)
		var lb: String = _count_label(it[0], 13, 90.0)
		_hv.v2.txt(Vector2(rx - _hv.v2.twidth(lb, 13), T + 58), lb, 13, V3_GREY)
		rx -= maxf(vw, _hv.v2.twidth(lb, 13)) + 26.0


## 手机两栏细线行（左右各一半）；行距按剩余高度 30–40
func _phone_v3_rows(b: Rect2, y: float, rows: Array, wide: Array = []) -> void:
	var per: int = maxi(1, int(ceil(rows.size() / 2.0)))
	var half: float = (b.size.x - 48.0) / 2.0
	var row_h: float = clampf((b.end.y - 4.0 - y) / float(per + wide.size()), 30.0, 44.0)
	for i in rows.size():
		var x: float = b.position.x + (i / per) * (half + 48.0)
		_v3_row(x, y + 20.0 + (i % per) * row_h, half, rows[i][0], rows[i][1], 17)
	for i in wide.size():   # 值很长的行（本局构成）占整行，不挤在半栏里
		_v3_row(b.position.x, y + 20.0 + (per + i) * row_h, b.size.x, wide[i][0], wide[i][1], 17)


func _phone_v3_survival(b: Rect2) -> void:
	var x: float = b.position.x
	var w: float = b.size.x
	var y: float = b.position.y + 6.0
	_hv.v3._lantern(Vector2(x + 14, y + 52), 1.0)
	var gx: float = x + 44
	var bw: float = x + w - gx
	var kv: float = _ak(ANIM_GAP, 0.4)
	var low: bool = g.hp / g.max_hp < 0.3
	_hv.v2.txt(Vector2(gx, y + 10), "生命", 16, V3_GREY)
	for q in g.shield_max:
		UI.diamond(g.hud, Vector2(gx + 44 + q * 11, y + 4), 4.0, Color(0.5, 0.85, 1.0) if q < g.shield else Color(1, 1, 1, 0.14), Color(0.6, 0.9, 1.0, 0.8))
	var sw: float = _hv.v2.big(Vector2(x + w, y + 12), "/ %d" % int(g.max_hp), 12, V3_GREY, 2)
	_hv.v2.big(Vector2(x + w - sw - 4, y + 12), "%d" % int(round(g.hp * kv)), 26, UI.RED if low else V3_WHITE, 2)
	_v3_hair(gx, y + 22, bw, g.hp / g.max_hp * kv, UI.RED if low else V3_WHITE)
	if g.has_lamp:   # 无灯火主题不画灯火条（docs/412 B38 / B39）
		var li: Array = _hv.v2.lamp_item()
		var lc: Color = UI.GOLD if g.lamp >= 30.0 else UI.RED
		_hv.v2.txt(Vector2(gx, y + 50), "灯火", 16, V3_GREY)
		_hv.v2.txt(Vector2(gx + _lab_dx("灯火", 16, 44.0, 7.0), y + 50), str(li[0]).replace("灯火", ""), 16, lc)
		_hv.v2.big(Vector2(x + w, y + 52), "%d" % int(round(g.lamp * kv)), 20, lc, 2)
		_v3_hair(gx, y + 62, bw, g.lamp / 100.0 * kv, lc, [0.3, 0.7])
	var rows0 := [
		["生命回复", regen_text()], ["物理减伤 / 法抗", armor_text()], ["闪避 物 / 法", "%d%% / %d%%" % [int(minf(g.dodge + g.dodge_phys, 0.6) * 100.0), int(minf(g.dodge + g.dodge_arts, 0.6) * 100.0)]],
		["移动速度", "%d" % int(g.speed)], ["拾取范围", "%d" % int(g.pickup)], ["受击灯火损失", "×%.2f" % g.lamp_decay],
		["照亮范围", "%d" % int(g.lamp_r())],
		["护盾", ("%d / %d · 每 %.1f 秒" % [g.shield, g.shield_max, g.shield_every]) if g.shield_max > 0 else "无"],
	]
	if not g.has_lamp:
		rows0 = rows0.filter(func(r): return r[0] != "受击灯火损失" and r[0] != "照亮范围")
	_phone_v3_rows(b, y + 76.0, rows0, [["难度 / 结局", "%s  ·  %s" % [D.tier_name(g.tier), g.endg.cur_name()]]])   # 顶上灰字只留职业 / 编队，这两项挪到这里


func _phone_v3_offense(b: Rect2) -> void:
	var rows1: Array = g.ch.stats_rows()
	rows1.append_array([
		["近战 / 远程", "×%.2f / ×%.2f" % [g.melee_mult, g.ranged_mult]], ["物理 / 法术", "×%.2f / ×%.2f" % [g.phys_mult, g.arts_mult]],
	])
	rows1.append_array(rush_rows())
	_phone_v3_rows(b, b.position.y, rows1, [["本局构成", dmg_mix_text()]])


## 手机编队页：每人一行（方头像 + 技能细格 · 名字 / LEADER · 职业 · 精英化 · 成长点 · 下一步），下面小队指令牌、支援、羁绊
func _phone_v3_squad(b: Rect2) -> void:
	var x: float = b.position.x
	var w: float = b.size.x
	var y: float = b.position.y + 4.0
	var n: int = maxi(1, g.squad.ops.size())
	var rh: float = clampf((b.size.y - 84.0) / float(n), 52.0, 70.0)
	var sq: float = minf(52.0, rh - 14.0)   # 头像 + 下方 5 像素技能细格
	var mouse2 := g.hud.get_local_mouse_position()
	for o in g.squad.ops:
		var hd: Array = _hv.ult.v._hi_head(o) if _hv.ult != null and _hv.ult.v != null else []
		g.hud.draw_rect(Rect2(x, y, sq, sq), Color(0, 0, 0, 0.5))
		if not hd.is_empty():
			g.hud.draw_texture_rect_region(hd[0], Rect2(x, y, sq, sq), hd[1])
		g.hud.draw_rect(Rect2(x, y, sq, sq), Color(1, 1, 1, 0.2), false, 1.0)
		_hv.v3._skill_segs(o, x, y + sq + 4.0, sq, 5.0, 1.0)
		if Rect2(x, y, sq, sq + 10.0).has_point(mouse2):
			_tips.append([o, x + sq / 2.0, y - 4.0])
		var nm: String = o.display_name()
		var tx: float = x + sq + 16.0
		if not UI.Loc.on():
			_hv.v2.txt(Vector2(tx, y + sq * 0.42), nm, 20, V3_WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UI.name_font(g.font))
			if o.is_leader:
				_hv.v2.cap(Vector2(tx + 8 + _hv.v2.twidth(nm, 20), y + sq * 0.42 - 2), "LEADER", 7.5, UI.CYAN, 1.4)
			_hv.v2.txt(Vector2(tx, y + sq * 0.42 + 26), "%s · %s" % [o.cls, ["精零", "精一", "精二"][clampi(o.elite, 0, 2)]], 15, V3_GREY)
		# 成长点与下一步靠右（整行宽度用上，左右不再一边挤一边空）
		var pg: Array = o.prog_view()
		var dx0: float = x + w - pg.size() * 16.0 + 4.0
		for kk in pg.size():
			var dc := Vector2(dx0 + kk * 16.0, y + sq * 0.42 - 6)
			var done: bool = kk < o.prog
			var cc: Color = V3_WHITE if done else Color(1, 1, 1, 0.25)
			if str(pg[kk].get("type", "")) == "elite":
				UI.diamond(g.hud, dc, 5.0, cc if done else Color(0, 0, 0, 0), cc)
			else:
				g.hud.draw_circle(dc, 3.2, cc)
		var nn: Dictionary = o.next_node()
		if not nn.is_empty():
			var rq: String = o.node_requires_text(nn)
			var ok_rq: bool = o.node_available(nn)
			var nt: String = ("下一步 %s" % nn.get("name", "")) + (("（需%s）" % rq) if rq != "" and not ok_rq else "")
			var ntc: Color = Color(V3_WHITE.r, V3_WHITE.g, V3_WHITE.b, 0.7) if ok_rq else V3_GREY
			if UI.Loc.on():
				_squad_text_loc(o, tx, x + w, dx0, y + sq * 0.42, y + sq * 0.42 + 26, 20, 15, 7.5, nt, ntc)
			else:
				var ntw: float = minf(_hv.v2.twidth(nt, 15), w * 0.45)
				UI.text_fit(g.hud, g.font, Vector2(x + w - ntw, y + sq * 0.42 + 26), nt, 15, ntc, w * 0.45, 12)
		elif UI.Loc.on():
			_squad_text_loc(o, tx, x + w, dx0, y + sq * 0.42, y + sq * 0.42 + 26, 20, 15, 7.5, "已满", UI.GOLD)
		else:
			_hv.v2.txt(Vector2(x + w - _hv.v2.twidth("已满", 15), y + sq * 0.42 + 26), "已满", 15, UI.GOLD)
		y += rh
	g.hud.draw_rect(Rect2(x, y - 4, w, 1), Color(1, 1, 1, 0.1))
	y += 6
	var tile := 34.0
	_hv.v3._cmd_block(x, y + tile + 2.0, tile, _hv.v3._rush_text(), _hv.v2.seg_index(), 1.3)
	var ax: float = x + w * 0.5
	var yy: float = y + 16
	if not g.weapons.is_empty():
		_hv.v2.txt(Vector2(ax, yy), "支援", 16, V3_GREY)
		var wx: float = ax + _lab_dx("支援", 16, 50.0, 10.0)
		for wid in g.weapons:
			var ws: String = "%s Lv.%d" % [D.WEAPONS[wid].name, g.weapons[wid]]
			_hv.v2.txt(Vector2(wx, yy), ws, 15, V3_WHITE)
			wx += _hv.v2.twidth(ws, 15) + 18
		yy += 28
	for bd in LinkBond.formed_now(g):
		UI.diamond(g.hud, Vector2(ax + 6, yy - 5), 4.0, UI.GOLD)
		UI.text_fit(g.hud, g.font, Vector2(ax + 18, yy), LinkBond.row_text(bd), 15, Color(V3_WHITE.r, V3_WHITE.g, V3_WHITE.b, 0.85), x + w - ax - 18, 12)
		yy += 26


## 手机藏品页：成长 + 藏品图标格（格子 62 → 最小 46，再放不下按排拖动滚，docs/290），v3 暗格白边、不用彩色角标
func _phone_v3_relics(b2: Rect2) -> void:
	var x: float = b2.position.x
	var ng: int = g.growth.size()
	var nr: int = g.relics.size()
	var room: float = b2.size.y - 70.0
	var pitch := 62.0
	var per := 1
	for pc in [62.0, 54.0]:   # 最小 54（11-06 用户嫌挤）；再放不下按排拖动滚
		pitch = pc
		per = maxi(1, int(b2.size.x / pitch))
		if (maxi(1, int(ceil(ng / float(per)))) + maxi(1, int(ceil(nr / float(per))))) * pitch <= room:
			break
	var cs := pitch - 6.0
	var isz := cs - 6.0
	var mouse2 := g.hud.get_local_mouse_position()
	var lines: Array = []
	if ng > 0:
		lines.append(["ghead", null, 30.0])
		var gids: Array = g.growth.keys()
		for k in range(0, ng, per):
			lines.append(["grow", gids.slice(k, k + per), pitch])
	lines.append(["rhead", null, 30.0])
	for k in range(0, nr, per):
		lines.append(["rel", range(k, mini(k + per, nr)), pitch])
	var area := Rect2(x, b2.position.y, b2.size.x - 14.0, b2.size.y + (pitch - cs))
	var off: int = _scroll("p_relics", area, lines.map(func(l): return float(l[2])))
	var ly: float = b2.position.y
	for li in range(off, lines.size()):
		var ln: Array = lines[li]
		if ly + float(ln[2]) > b2.end.y + (pitch - cs) + 0.5:
			break
		match str(ln[0]):
			"ghead":
				_hv.v2.txt(Vector2(x, ly + 20), "成长", 16, V3_GREY)
			"rhead":
				_hv.v2.txt(Vector2(x, ly + 20), "藏品", 16, V3_GREY)
				var nx: float = maxf(42.0, _hv.v2.twidth("藏品", 16) + 10.0) if UI.Loc.on() else 42.0   # 外文标题长，件数和提示跟着往右让
				_hv.v2.big(Vector2(x + nx, ly + 21), str(nr), 16, V3_WHITE)
				_hv.v2.txt(Vector2(x + nx + 48, ly + 20), "点图标查看效果", 14, V3_GREY)
			"grow":
				var gc := Vector2(x, ly)
				for gid in ln[1]:
					g.hud.draw_rect(Rect2(gc, Vector2(cs, cs)), Color(0, 0, 0, 0.4))
					g.hud.draw_rect(Rect2(gc, Vector2(cs, cs)), Color(1, 1, 1, 0.16), false, 1.0)
					var gt: Texture2D = g.tex.get("growth_" + gid)
					if gt != null:
						g.hud.draw_texture_rect(gt, Rect2(gc + Vector2(3, 3), Vector2(isz, isz)), false)
					UI.text(g.hud, g.font, gc + Vector2(cs - 26, cs - 1), "×%d" % g.growth[gid], 13, V3_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 26, 2)
					g.stats_cells.append([Rect2(gc, Vector2(cs, cs)), "growth", gid])
					gc.x += pitch
			_:
				var rc := Vector2(x, ly)
				for ri in ln[1]:
					var rd: Dictionary = g.RL[g.relics[ri]]
					var cr := Rect2(rc, Vector2(cs, cs))
					var hov: bool = cr.has_point(mouse2)
					g.hud.draw_rect(cr, Color(0, 0, 0, 0.4) if not hov else Color(1, 1, 1, 0.12))
					g.hud.draw_rect(cr, Color(1, 1, 1, 0.16) if not hov else V3_WHITE, false, 1.0)
					var rt: Texture2D = g.tex.get("relic_" + g.relics[ri])
					if rt != null:
						g.hud.draw_texture_rect(rt, Rect2(rc + Vector2(3, 3), Vector2(isz, isz)), false)
					else:
						UI.text(g.hud, g.font, rc + Vector2(0, cs * 0.68), UI.Loc.s(str(rd.name)).substr(0, 1), int(cs * 0.42), V3_WHITE, HORIZONTAL_ALIGNMENT_CENTER, cs)
					var rl: int = g.rfx.lv.get(g.relics[ri], 1)
					if rl > 1:
						UI.text(g.hud, g.font, rc + Vector2(cs - 26, cs - 1), "L%d" % rl, 13, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 26, 2)
					g.stats_cells.append([cr, "relic", g.relics[ri]])
					rc.x += pitch
		ly += float(ln[2])

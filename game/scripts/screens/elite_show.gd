extends RefCounted
## 界面 · 精英化 / 解锁演出（state SHOW）：精英化后的技能解锁展示，内嵌一段实机演示（run/demo.gd）与技能卡。
## 界面层约定（docs/39 §3）。2026-09-26 从 game.gd 拆出。

const UI = preload("res://scripts/ui.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const A = preload("res://scripts/art.gd")

const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
var g: Game
var seen_shows_run: Array = []  # 本局已完整播放过的解锁演出
var show_cur: Dictionary = {}
var show_vp: SubViewport = null  # 精英化演出里的实机演示画面
var show_game: Node = null


func _init(game: Game) -> void:
	g = game


## 解锁演出的技能卡：干员 op 的第 i 个技能
func skill_item(op, i: int) -> Dictionary:
	var sk: Dictionary = op.skill_def(i)
	var description: String = str(sk.get("desc", ""))
	if sk.get("mode", "auto") == "manual" and op.g.ult == null:   # 终结技开着时手动技能按自动放（character.is_manual），不写「按 Q」
		description = ((("队长技力满后点技能键释放。" if Pad.touch_ui() else "队长技力满后按 %s 释放。" % PlayKeys.cur("ult")) if op.is_leader else "作为队友技力满后自动释放。")) + "\n" + description
	return {"tag": "技能", "tag_en": "SKILL %d" % (i + 1), "glyph": sk.get("name", "技").substr(0, 1), "icon": sk.get("icon", ""), "name": sk.get("name", ""), "desc": description, "col": op.col()}


func open(sc: Dictionary) -> void:
	# 解锁演出只在第一次出现时完整播放，之后改为横幅提示
	var key: String = sc.get("head", "")
	if seen_shows_run.has(key) and not Cfg.dev_args().has("--fastlevel"):
		var names: Array = []
		for it in sc["items"]:
			names.append(it.name)
		g.vfx.show_banner("%s：%s" % [key, UI.Loc.list(names)])
		g.fx.append({"kind": "rays", "pos": g.ppos, "life": 0.6, "max": 0.6, "col": sc.col})
		Sfx.play("relic", -4.0, 0.9, 0.0)
		g._check_pending.call_deferred()
		return
	seen_shows_run.append(key)
	g.show_shot = false
	show_cur = sc
	g.show_t = 0.0
	g.state = Game.S.SHOW
	# 精英化演出：左侧放一个实机演示（demo 模式的 game.tscn），干员已在新阶段并循环施放新解锁的技能
	demo_stop()
	if sc.has("op") and int(sc.get("elite", 0)) > 0 and g.mode != g.Mode.BALANCE and DisplayServer.get_name() != "headless":   # 11-09 手机也放实机演示（左侧缩小，见 _phone）
		g.get_tree().process_frame.connect(_demo_build.bind(sc), CONNECT_ONE_SHOT)   # 错开一帧：切整屏画面和搭演示局不挤在同一帧（docs/50 §53.4）
	Sfx.play("relic", 0.0, 0.8, 0.0)
	Sfx.play("levelup", -4.0, 0.7, 0.0)


func _demo_build(sc: Dictionary) -> void:
	if g.state != Game.S.SHOW or not is_same(sc, show_cur) or show_vp != null:   # 这一帧里已经关掉或换了一场
		return
	show_vp = SubViewport.new()
	show_vp.size = Vector2i(432, 240) if _phone() else Vector2i(540, 300)   # 手机画面缩小，渲染开销也小
	show_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED   # 搭好的下一帧才开始跑和画（同上，别挤在一帧）
	show_vp.handle_input_locally = false
	g.add_child(show_vp)
	show_game = load("res://game.tscn").instantiate()
	show_game.demo_op = sc.op.id
	show_game.demo_elite = int(sc.elite)
	show_game.demo_sys.demo_skill = int(sc.elite)   # 精一 → S2（序号 1），精二 → S3（序号 2）；demo_skill 在 run/demo.gd
	show_game.process_mode = Node.PROCESS_MODE_DISABLED
	show_vp.add_child(show_game)
	g.get_tree().process_frame.connect(_demo_go.bind(show_vp, show_game), CONNECT_ONE_SHOT)


func _demo_go(vp: SubViewport, sg: Node) -> void:
	if vp != show_vp or not is_instance_valid(sg):   # 这一帧里已经关掉
		return
	sg.process_mode = Node.PROCESS_MODE_INHERIT
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func demo_stop() -> void:
	if show_vp != null:
		# 先停跑停画，隔几帧再拆：拆一局（近两百个节点、10 MB 贴图）不和回到战斗的那一帧挤在一起（docs/50 §54.19）
		show_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if is_instance_valid(show_game):
			show_game.process_mode = Node.PROCESS_MODE_DISABLED
		g.get_tree().create_timer(0.06, true, false, true).timeout.connect(show_vp.queue_free)
	show_vp = null
	show_game = null


func close() -> void:
	if g.state != Game.S.SHOW or g.show_t < 1.0:
		return
	demo_stop()
	show_cur = {}
	g.state = Game.S.PLAY
	Sfx.play("ui_ok", -4.0)
	g.check_pending()


## 版面按 1280×720 设计（演示框 60–600、说明卡 620–1200、每张卡占 190 高）。界面逻辑尺寸放不下时整块等比缩小居中
## （用户 10-13 手机实测「获得新干员 / 精英化时超出屏幕」：手机横屏界面逻辑约 1181×544，说明卡右边与第二张卡底边出框、「点击继续」压在卡上）。
## 放得下（电脑 1280×720、两张卡）时缩放 1、不平移，版面与原来逐像素一致
const DESIGN_W := 1240.0
const PH_GAP := 140.0   # 手机版式：卡距 / 卡高
const PH_CH := 128.0
const PH_DEMO := Rect2(40, 170, 360, 200)   # 手机演示框（设计坐标；比电脑 540×300 小，给说明卡留宽）
const PH_CX := 430.0                         # 手机说明卡左边 / 宽（说明区宽约 600，同电脑版说明卡）
const PH_CW := 770.0


## 手机横屏（Cfg.phone_ui）：11-01 巡检——整页按 1240 设计宽缩到 0.6–0.7，说明字只剩 7–8 像素（docs/37 手机说明字 ≥ 14）→ 改单列不放演示。
## 11-09 用户要手机也像电脑一样有实机演示：左侧演示框（PH_DEMO）+ 右侧说明卡（压矮、窄一半），整页按安全区（灵动岛 / B站胶囊）等比缩小；
## 说明字小一号、加粗（同商店手机版的处理）
func _phone() -> bool:
	return Cfg.phone_ui()


func fit_xf(vs: Vector2, n: int) -> Array:
	var geo: Dictionary = _geo_loc(show_cur.get("items", [])) if UI.Loc.on() else {}
	if _phone():
		var ins: Array = Cfg.safe_insets()
		var sr := Rect2(float(ins[0]), float(ins[1]), vs.x - float(ins[0]) - float(ins[2]), vs.y - float(ins[1]) - float(ins[3]))
		var dp := Vector2(DESIGN_W, maxf(150.0 + n * PH_GAP, PH_DEMO.end.y) + 40.0)
		if not geo.is_empty():
			dp.y = maxf(dp.y, geo.end + 52.0)
		var kp: float = minf(1.0, minf(sr.size.x / dp.x, sr.size.y / dp.y))
		return [kp, (sr.position + (sr.size - dp * kp) / 2.0).round(), dp]
	var dh: float = maxf(620.0, 190.0 + n * 190.0 + 20.0)
	if not geo.is_empty():
		dh = maxf(dh, geo.end + 72.0)
	var k: float = minf(1.0, minf(vs.x / DESIGN_W, vs.y / dh))
	if k >= 1.0:
		return [1.0, Vector2.ZERO, vs]
	var d := Vector2(DESIGN_W, dh)
	return [k, ((vs - d * k) / 2.0).round(), d]


## 外文的说明卡（docs/276 §16.7）：说明比中文长，按整段要几行把卡加高，写全不截断。从大到小试字号，整组排到 lim 以内就用；
## 最小一档还超出时整页跟着缩（fit_xf 按 end 算）。返回 {sz, ys（每张卡顶边）, hs（卡高）, end（最后一张卡底边）}
func _geo_loc(items: Array) -> Dictionary:
	var ph := _phone()
	var n: int = items.size()
	var ch: float = PH_CH if ph else (146.0 if n >= 3 else 168.0)
	var gp: float = (PH_GAP if ph else (162.0 if n >= 3 else 190.0)) - ch
	var dy: float = 66.0 if ph else 96.0
	var f: Font = UI.name_font(g.font) if ph else g.font
	var lim: float = 570.0 if ph else 640.0
	var out := {}
	for sz in [15, 14, 13, 12]:
		var hs: Array = items.map(func(it): return maxf(ch, dy + UI.fit(f, str(it.desc), (PH_CW if ph else 580.0) - 172.0, 1e6, [sz]).h + 12.0))
		var total: float = hs.reduce(func(a, b): return a + b, 0.0) + gp * (n - 1)
		var y: float = 150.0 if n >= 3 or ph or 190.0 + total > lim else 190.0
		var ys: Array = []
		for h in hs:
			ys.append(y)
			y += h + gp
		out = {"sz": sz, "ys": ys, "hs": hs, "end": y - gp}
		if out.end <= lim:
			break
	return out


## 解锁演出：暗场 -> 标题横幅 -> 水月演示 -> 说明卡依次滑入
func draw(vs: Vector2) -> void:
	var sc := show_cur
	var st := g.show_t
	var col: Color = sc.col
	var fade := clampf(st / 0.3, 0.0, 1.0)
	g.hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.02, 0.04, 0.86 * fade))
	var xf: Array = fit_xf(vs, (sc["items"] as Array).size())
	var k: float = xf[0]
	var o: Vector2 = xf[1]
	# 扫光带（横跨整屏；高度随版面缩放）
	var sweep := clampf((st - 0.1) / 0.5, 0.0, 1.0)
	g.hud.draw_rect(Rect2(0, o.y + 70 * k, vs.x * sweep, 64 * k), Color(col.r, col.g, col.b, 0.14))
	g.hud.draw_rect(Rect2(0, o.y + 70 * k, vs.x * sweep, 2), col)
	g.hud.draw_rect(Rect2(0, o.y + 132 * k, vs.x * sweep, 2), Color(col.r, col.g, col.b, 0.5))
	if k < 1.0 or o != Vector2.ZERO:
		g.hud.draw_set_transform(o, 0.0, Vector2(k, k))
		vs = xf[2]
	_draw_body(sc, st, col, vs)
	g.hud.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_body(sc: Dictionary, st: float, col: Color, vs: Vector2) -> void:
	var ha := clampf((st - 0.25) / 0.3, 0.0, 1.0)
	var hx := lerpf(-60.0, 0.0, ha)
	UI.en(g.hud, g.font, Vector2(90 + hx, 94), sc.en, 13, Color(col.r, col.g, col.b, ha), 5.0)
	UI.text(g.hud, g.font, Vector2(88 + hx, 126), sc.head + "  ·  新能力解锁", 28, Color(1, 1, 1, ha))
	# 左侧：干员演示。有实机演示画面就画它（新阶段的干员在假人堆里循环放新技能），否则退回静态挥击示意
	var cx := Vector2(330, vs.y * 0.58)
	var da := clampf((st - 0.35) / 0.35, 0.0, 1.0)
	if _phone():
		if show_vp != null:
			g.hud.draw_texture_rect(show_vp.get_texture(), PH_DEMO, false, Color(1, 1, 1, da))
			g.hud.draw_rect(PH_DEMO, Color(col.r, col.g, col.b, 0.6 * da), false, 2.0)
			var sopp = sc.get("op", g.ch)
			var skp: String = sopp.skill_def(int(sc.get("elite", 0))).get("name", "") if sopp.has_method("skill_def") else ""
			if skp != "" and UI.Loc.on():
				UI.chip_w(g.hud, g.font, PH_DEMO.position + Vector2(14, 14), "实机演示 · %s" % skp, Color(col.r, col.g, col.b, da), 14, PH_DEMO.size.x - 28.0)
			elif skp != "":
				UI.chip(g.hud, g.font, PH_DEMO.position + Vector2(14, 14), "实机演示 · %s" % skp, Color(col.r, col.g, col.b, da), 14)
		draw_cards(sc["items"], st)
		if st > 1.0:
			UI.text(g.hud, g.font, Vector2(0, vs.y - 22), "点击继续", 16, Color(0.75, 0.88, 0.92, 0.75 + 0.25 * sin(st * 4.0)), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		return
	if show_vp != null:
		var dr := Rect2(Vector2(60, 180), Vector2(540, 300))
		g.hud.draw_texture_rect(show_vp.get_texture(), dr, false, Color(1, 1, 1, da))
		g.hud.draw_rect(dr, Color(col.r, col.g, col.b, 0.6 * da), false, 2.0)
		var sop0 = sc.get("op", g.ch)
		var skn: String = sop0.skill_def(int(sc.get("elite", 0))).get("name", "") if sop0.has_method("skill_def") else ""
		if skn != "":
			UI.chip(g.hud, g.font, dr.position + Vector2(14, 14), "实机演示 · %s" % skn, Color(col.r, col.g, col.b, da), 11)
		var items0: Array = sc["items"]
		draw_cards(items0, st)
		if st > 1.0:
			var ba0 := 0.5 + 0.5 * sin(st * 4.0)
			UI.text(g.hud, g.font, Vector2(0, vs.y - 40), "点击继续" if Pad.touch_ui() else "点击或按任意键继续", 15, Color(0.75, 0.88, 0.92, 0.5 + 0.5 * ba0), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		return
	for k in 3:
		var rp := fmod(st * 0.8 + k / 3.0, 1.0)
		g.hud.draw_arc(cx + Vector2(0, -10), 60.0 + rp * 130.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, (1.0 - rp) * 0.5 * da), 3.0)
	g.hud.draw_circle(cx + Vector2(0, 58), 70.0, Color(col.r, col.g, col.b, 0.08 * da))
	g.hud.draw_set_transform(cx + Vector2(0, 58), 0.0, Vector2(1.0, 0.3))
	g.hud.draw_circle(Vector2.ZERO, 60.0, Color(0, 0, 0, 0.5 * da))
	g.hud.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sop = sc.get("op", g.ch)
	var at: Texture2D = sop.anim_tex("attack")
	if at != null:
		var n := at.get_width() / at.get_height()
		var fh := at.get_height()
		var spd := 9.0
		var fr := int(st * spd) % n
		var S5: float = 5.0 / A.hires_of(at)
		var size := Vector2(fh, fh) * S5
		var dst := Rect2(cx - Vector2(size.x / 2.0, size.y - 60.0 + 2.0 * S5), size)
		g.hud.draw_texture_rect_region(at, dst, Rect2(fh * fr, 0, fh, fh), Color(1, 1, 1, da))
		# 技能特效示意
		var sl: Texture2D = g.tex.get("slash")
		if sl != null and fr >= 1:
			var sfw := sl.get_width() / 4
			var sfr := clampi(fr - 1, 0, 3)
			var ssz := Vector2(sfw, sl.get_height()) * 5.0
			g.hud.draw_texture_rect_region(sl, Rect2(cx + Vector2(-ssz.x / 2.0 + 60.0, -ssz.y / 2.0 - 70.0), ssz), Rect2(sfw * sfr, 0, sfw, sl.get_height()), Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, 0.9 * da))
	# 右侧：说明卡
	draw_cards(sc["items"], st)
	if st > 1.0:
		var ba := 0.5 + 0.5 * sin(st * 4.0)
		UI.text(g.hud, g.font, Vector2(0, vs.y - 40), "点击继续" if Pad.touch_ui() else "点击或按任意键继续", 15, Color(0.75, 0.88, 0.92, 0.5 + 0.5 * ba), HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func draw_cards(items: Array, st: float) -> void:
	# 三张卡（精一：技能 + 天赋 + 普攻形态，docs/91 §0.5）时整列上移、卡片压矮，不压到底部的「点击继续」
	var three: bool = items.size() >= 3
	var ph := _phone()
	var y0: float = 150.0 if three or ph else 190.0
	var gap: float = PH_GAP if ph else (162.0 if three else 190.0)
	var ch: float = PH_CH if ph else (146.0 if three else 168.0)
	var cx0: float = PH_CX if ph else 620.0
	var cw: float = PH_CW if ph else 580.0
	var dy: float = 66.0 if ph else 96.0    # 说明区顶部离卡顶（手机：名字与说明上移）
	# 10-31 TA 审阅 docs/208 H8「同一组卡字号不一」：原来逐卡 UI.fit，放不下的那张单独缩小。改成整组取都放得下的最大字号
	var dsz: int = 12
	var dfont: Font = UI.name_font(g.font) if ph else g.font   # 手机说明加粗（11-09，同商店手机版：小一号、实一点）
	for sz in ([15, 14, 13, 12] if ph else [15, 14, 13, 12]):   # 手机 11-06：原 20 起，放大后同名字（24）一样大；11-09 卡窄一半，再小一号起
		if items.all(func(it2): return UI.fit(dfont, str(it2.desc), cw - 172.0, ch - dy, [sz]).fit):
			dsz = sz
			break
	var geo: Dictionary = _geo_loc(items) if UI.Loc.on() else {}
	for i in items.size():
		var it: Dictionary = items[i]
		var ia := clampf((st - 0.55 - i * 0.25) / 0.3, 0.0, 1.0)
		if ia <= 0.0:
			continue
		var e := 1.0 - pow(1.0 - ia, 3)
		if not geo.is_empty():
			ch = geo.hs[i]
			y0 = geo.ys[i] - i * gap
			dsz = geo.sz
		var r := Rect2(Vector2(cx0 + (1.0 - e) * 120.0, y0 + i * gap), Vector2(cw, ch))
		var ic: Color = it.col
		UI.frame(g.hud, r, Color(ic.r, ic.g, ic.b, e), {"t": g.t, "vines": true, "seed": 50 + i, "vine_k": 0.6, "cut": 12.0, "bracket": 12.0, "alpha": e, "glow": 0.6 * e})
		var gc := r.position + Vector2(70, ch * 0.5)
		UI.pedestal(g.hud, gc, 40.0, Color(ic.r, ic.g, ic.b, e), g.t, true)
		var itex: Texture2D = g.tex.get(it.get("icon", "")) if it.has("icon") else null
		if itex != null:
			g.hud.draw_texture_rect(itex, Rect2(gc - Vector2(32, 32), Vector2(64, 64)), false, Color(1, 1, 1, e))
		else:
			UI.text(g.hud, g.font, gc + Vector2(-40, 12), it.glyph, 30, Color(ic.r, ic.g, ic.b, e), HORIZONTAL_ALIGNMENT_CENTER, 80)
		if UI.Loc.on():   # 外文：名字按译文量，给小签让位、不伸出卡片（docs/276 §16.7）
			var tagw: float = g.font.get_string_size(UI.Loc.short("新%s" % it.tag), HORIZONTAL_ALIGNMENT_LEFT, -1, UI._ks(g.hud, 14)).x + 32.0
			var nmw: float = UI.text_w(g.hud, g.font, r.position + Vector2(150, 44 if ph else 76), str(it.name), 24 if ph else 26, Color(1, 1, 1, e), cw - 172.0 - (tagw if ph else 0.0), HORIZONTAL_ALIGNMENT_LEFT)
			if ph:
				UI.chip(g.hud, g.font, r.position + Vector2(166 + nmw, 22), "新%s" % it.tag, Color(ic.r, ic.g, ic.b, e), 14)
			else:
				UI.chip(g.hud, g.font, r.position + Vector2(140, 22), "新%s  ·  NEW %s" % [it.tag, it.tag_en], Color(ic.r, ic.g, ic.b, e), 11)
		elif ph:   # 手机：分类小签和名字同一行，下面两行说明
			var nw: float = g.font.get_string_size(it.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			UI.text(g.hud, g.font, r.position + Vector2(150, 44), it.name, 24, Color(1, 1, 1, e))
			UI.chip(g.hud, g.font, r.position + Vector2(166 + nw, 22), "新%s" % it.tag, Color(ic.r, ic.g, ic.b, e), 14)
		else:
			UI.chip(g.hud, g.font, r.position + Vector2(140, 22), "新%s  ·  NEW %s" % [it.tag, it.tag_en], Color(ic.r, ic.g, ic.b, e), 11)
			UI.text(g.hud, g.font, r.position + Vector2(150, 76), it.name, 26, Color(1, 1, 1, e))
		UI.draw_fit(g.hud, dfont, r.position + Vector2(150, dy - 5.0), UI.fit(dfont, it.desc, r.size.x - 172, ch - dy, [dsz]), Color(0.86, 0.92, 0.95, e) if ph else Color(0.78, 0.88, 0.9, e))

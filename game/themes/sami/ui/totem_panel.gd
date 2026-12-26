extends Control
## 萨米密文宣告面板（docs/397 §8 方向 A「原作分栏」· 精修 v2，用户 11-25 认可；12-26 升级 docs/459 §2）。
## 左栏：分组头「布局 / 艾塔布局」「本因 / 法玛谋篇」（撕边墨条 + 半实心菱形 + 萨米文字 KVAMA / AESTAR，官方字体）+ 族色钢板行，行头是原作板面（像素化）；
## 右侧：时机图 = 这一局的前路（途中 / 路口 / 中期 Boss / 最终 Boss，按先后排，标出现在走到哪）+ 不定时的三种（立刻 / 精英 / 敌群）；
##   布局指到哪几处就点亮哪几处，自选的点节点定，随机的虚线框，落空的划掉并写原因；下面是进行中的宣告；
## 底栏：拼合槽（布局上 / 本因下，两块菱形咬合）+ 合成效果（协语红字）+「✓开始宣告」。宣告后放一段演出，点击可跳过。
## 只是界面：规则全在 mech_totem.gd（why_now / synergy / preview / route / collapse_cost / declare）。
## 暂停沿用选卡状态（g.state = CHOICE），g.choices 只放一项 "auto" 给机器人（autotest / 自动模式按 choice_bot → choice_pick 走自动宣告）；
## 玩家的键鼠 / 手柄 / 触屏输入都在这里吃掉，不落到选卡的数字键 / 确认键上。

const UI = preload("res://scripts/ui.gd")
const Runes = preload("res://themes/sami/ui/runes.gd")
const ICONS := preload("res://themes/sami/ui/board_icons.png")   # tools/sami_board_icons.py，9 列
const NODES := preload("res://themes/sami/ui/totem_nodes.png")   # 同上，时机图节点记号
const IC := 44
const NC := 13
const ICON_AT := ["R_L1", "R_L2", "R_L3", "R_L4", "R_L5", "R_L6", "G_L1", "G_L2", "G_L3",
	"G_L4", "G_L5", "G_L6", "B_L1", "B_L2", "B_L3", "B_L4", "B_L5", "B_L6",
	"A_L1", "A_L2", "boss2_a", "R_E1", "R_E2", "R_E3", "R_E4", "R_E5", "R_E6",
	"R_E7", "G_E1", "G_E2", "G_E3", "G_E4", "G_E5", "G_E6", "G_E7", "B_E1",
	"B_E2", "B_E3", "B_E4", "B_E5", "B_E6", "B_E7", "boss2_b"]
const NODE_AT := ["cross", "mid", "final", "elite", "horde", "now"]

const DW := 1280.0
const DH := 720.0
const TOP := 44.0          # 顶栏高
const BOT := 84.0          # 底栏高
const COLW := 424.0        # 左栏宽
const ROW := 68.0          # 一行（含间隔）
const INK := Color(0.88, 0.9, 0.9)
const SUBC := Color(0.56, 0.59, 0.61)
const SYN := Color(0.88, 0.35, 0.31)
const BAR := Color(0.03, 0.04, 0.05)
const COLLAPSE := Color(0.435, 0.27, 0.765)   # #6f45c3（docs/397 §7.1）
const FAM := {"RED": Color("#9f2c2c"), "GREEN": Color("#1f6458"), "BLUE": Color("#214d6e"), "NONE": Color("#464646"), "ALL": Color("#6e6d6e")}
const RAR := {"NORMAL": 1, "RARE": 2, "SUPER_RARE": 3}
const DECL_LEN := 1.7
const JOIN := 0.32         # 演出：两块板合上的时刻

var m                      # mech_totem
var g
var sel_l := ""
var sel_e := ""
var picks: Array = []      # 每一处自选时机选了哪项（与 m.pick_specs(sel_l) 对齐；"" = 还没选）
var focus := {}            # 键盘 / 手柄焦点（动作本身；行滚动、重排都跟着它走）
var hover := {}
var scroll := 0.0
var _targets: Array = []   # 本帧的可点区域 [Rect2（设计坐标）, 动作, 在左栏里（滚出去的不可点）]
var _k := 1.0
var _o := Vector2.ZERO
var _full := Rect2()       # 整个画面（设计坐标）：比 16:9 宽 / 高时，几条底板铺到边
var _st := 1.0             # 窗口缩放（设计坐标 × _k × _st = 物理像素）
var decl_t := -1.0         # 宣告演出计时；< 0 = 没在演出
var decl := {}             # 演出内容 {l, e, syn, txt, at}
var _press := {}           # 按下还没松手：{p 屏幕坐标, y0 当时的 scroll, drag, act}
var _dirty := true         # 手牌 / 选择变了：重算下面这些
var _L: Array = []
var _E: Array = []
var _route: Array = []
var _marks := {}           # 节点 → {on, slot, opt, sel, rnd, n, lab, why}
var _whys: Array = []      # 落空的原因（去重）


static func icon_src(bid: String, n := IC) -> Rect2:
	var i: int = 0
	for k in ICON_AT.size():
		if bid.ends_with(ICON_AT[k]):
			i = k
			break
	return Rect2((i % 9) * n, (i / 9) * n, n, n)


func _init(mech) -> void:
	m = mech
	g = mech.g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	sel_l = ""
	sel_e = ""
	picks = []
	focus = {}
	hover = {}
	_press = {}
	scroll = 0.0
	decl_t = -1.0
	_dirty = true
	_refresh()
	# 能配的布局里第一块先选上（原作打开后要自己点；这里少点一下，仍可改）
	for it in _L:
		if it[2] == "":
			_pick_layout(str(it[0]))
			break
	# 演示录像（--totemdemo，调试）：把本因与自选时机也先选上，截图看得到完整的拼合状态
	if Array(Cfg.dev_args()).any(func(x): return str(x).begins_with("--totemdemo")) and sel_l != "":
		_refresh()
		for it in _E:
			if it[2] == "" and (sel_e == "" or m.synergy(sel_l, str(it[0]))):
				sel_e = str(it[0])
		for i in picks.size():
			var of: Array = m.pick_specs(sel_l)[i]
			for op in of:
				if sel_e == "" or m.opt_why(sel_e, str(op)) == "":
					picks[i] = str(op)
		_dirty = true
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	m._end_panel()


# ---------------- 数据 ----------------

## 左栏两组 [[bid, n, 不能配的原因（"" = 能配）], …]、前路、每个节点的状态；只在手牌或选择变了时算
func _refresh() -> void:
	if not _dirty:
		return
	_dirty = false
	_L = _items(m.layouts(), func(lid): return _best_why(lid, m.effects(), false))
	_E = _items(m.effects(), func(eid): return m.why_now(sel_l, eid) if sel_l != "" else _best_why(eid, m.layouts(), true))
	_route = m.route()
	_marks = {}
	_whys = []
	if sel_l == "":
		return
	for q in m.preview(sel_l, sel_e, picks):
		var why: String = str(q.why)
		var keys: Array = _keys_of(q.w)
		if why != "" and not _whys.has(why) and int(q.rnd) == 0:
			_whys.append(why)
		for key in keys:
			var e: Dictionary = _marks.get(key, {"on": false, "slot": -1, "opt": "", "sel": false, "rnd": 0, "n": 0, "lab": "", "why": why})
			if why == "":
				e.why = ""
			if int(q.slot) >= 0:
				e.slot = int(q.slot)
				e.opt = str(q.opt)
				e.sel = bool(q.on)
			elif int(q.rnd) > 0:
				e.rnd = int(q.rnd)
			else:
				e.on = true
				e.n = int(e.n) + 1
			e.lab = _lab(q.w, int(e.n))
			_marks[key] = e


func _items(ids: Array, why_fn: Callable) -> Array:
	var why := {}
	for bid in ids:
		if not why.has(bid):
			why[bid] = why_fn.call(bid)
	return m._grouped(ids, func(b): return str(why[b]) == "").map(func(it): return [str(it[0]), int(it[1]), str(why[it[0]])])


## 和手里另一类板配：有一块能宣告就是 ""，都不行写最后一个原因；另一类一块都没有写缺什么
func _best_why(bid: String, others: Array, bid_is_effect: bool) -> String:
	var why: String = "手里没有本因"
	for o in others:
		why = m.why_now(o, bid) if bid_is_effect else m.why_now(bid, o)
		if why == "":
			return ""
	return "手里没有能配的布局" if bid_is_effect else why


## 时机 → 前路上的节点（"r3" = 第 3 个节点）或不定时的那三个
func _keys_of(w: Dictionary) -> Array:
	match str(w.t):
		"now", "elite", "horde":
			return [str(w.t)]
		"stage":
			return ["now"] + _nth(["mid", "final"], 0)
		"boss":
			return _nth(["mid", "final"], 0)
		"mid":
			return _nth(["mid"], 0)
		"cross":
			return _nth(["cross"], int(w.get("skip", 0)))
		"cross_all":
			var out: Array = []
			for i in _route.size():
				if _route[i].k == "cross" and not _route[i].past:
					out.append("r%d" % i)
			return out
	return []


func _nth(kinds: Array, n: int) -> Array:
	for i in _route.size():
		if kinds.has(_route[i].k) and not _route[i].past:
			if n == 0:
				return ["r%d" % i]
			n -= 1
	return []


func _lab(w: Dictionary, n: int) -> String:
	if sel_e != "" and not str(w.t).begins_with("cross") and bool(m.boards[sel_e].get("normal", {}).get("reveal", false)):
		return "只降坍缩值"   # 巡视：没有卡可翻的时机，只有坍缩值那部分起作用
	match str(w.t):
		"now":
			return "%d 秒" % int(w.get("dur", 45))
		"elite":
			return "接下来 %d 场" % n if n > 1 else "下一场"
		"horde":
			return "接下来 %d 次" % n if n > 1 else "下一次"
		"stage":
			return "到本阶段结束"
		"cross", "cross_all":
			return {"first": "第 1 张卡", "pick_noncombat": "1 张非战斗卡", "random_noncombat": "1 张非战斗卡", "all": "全部卡", "all_noncombat": "全部非战斗卡", "encounter": "不期而遇卡"}.get(str(w.get("cards", "")), "1 张卡")
	return "这一场"


func _pick_layout(lid: String) -> void:
	sel_l = lid
	picks = []
	for _s in m.pick_specs(lid):
		picks.append("")
	if sel_e != "" and m.why_now(sel_l, sel_e) != "":
		sel_e = ""
	_fix_picks()


## 换了本因 / 布局：选在落空处的自选作废；只剩一处有用的替玩家选好
func _fix_picks() -> void:
	_dirty = true
	var specs: Array = m.pick_specs(sel_l) if sel_l != "" else []
	for i in picks.size():
		var ok: Array = (specs[i] as Array).filter(func(x): return sel_e == "" or m.opt_why(sel_e, str(x)) == "")
		if not ok.has(picks[i]):
			picks[i] = str(ok[0]) if ok.size() == 1 and sel_e != "" else ""


func _ready_to_declare() -> bool:
	return sel_l != "" and sel_e != "" and not picks.has("") and m.why_now(sel_l, sel_e, picks) == ""


func _declare() -> void:
	if not _ready_to_declare():
		Sfx.play("ui_move", -6.0, 0.7)
		return
	var syn: bool = m.synergy(sel_l, sel_e)
	var d := {"l": sel_l, "e": sel_e, "syn": syn, "txt": m.effect_text(sel_e, syn), "at": []}
	_dirty = true
	_refresh()
	var rt: Array = _route.duplicate(true)
	if not m.declare(sel_l, sel_e, picks.duplicate(), true):
		Sfx.play("ui_move", -6.0, 0.7)
		return
	Sfx.play("ui_ok", -6.0)
	# 演出底下写落在哪几处（随机的这时才知道）
	var seen := {}
	for w in m.wins:
		if int(w.get("did", -1)) == m._did:
			for key in _keys_of(w):
				if seen.has(key):
					seen[key].n += 1
				else:
					seen[key] = {"k": key if not key.begins_with("r") else str(rt[int(key.substr(1))].k), "name": _node_name(key, rt), "w": w, "n": 1}
	for key in seen:
		d.at.append([seen[key].k, "%s · %s" % [seen[key].name, _lab(seen[key].w, int(seen[key].n))]])
	decl = d
	_dirty = true
	decl_t = 0.0
	queue_redraw()


func _node_name(key: String, rt: Array) -> String:
	return str({"now": "立刻", "elite": "精英", "horde": "敌群来袭"}.get(key, "")) if not key.begins_with("r") else str(rt[int(key.substr(1))].name)


# ---------------- 输入 ----------------

func _to_design(p: Vector2) -> Vector2:
	return (p - _o) / _k


func _hit(p: Vector2) -> Dictionary:
	var d := _to_design(p)
	for t in _targets:
		if t[2] and (d.y < TOP or d.y > DH - BOT):
			continue
		if (t[0] as Rect2).has_point(d):
			return t[1]
	return {}


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		if not _press.is_empty():
			var dy: float = (event.position.y - float(_press.p.y)) / _k
			if not _press.drag and absf(dy) > 9.0 and _press.left:
				_press.drag = true
			if _press.drag:
				scroll = float(_press.y0) - dy   # 手指 / 鼠标拖着左栏走
		var h := _hit(event.position)
		if h != hover:
			hover = h
			queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if decl_t >= 0.0:
					_end_decl()
				else:
					_press = {"p": event.position, "y0": scroll, "drag": false, "left": _to_design(event.position).x < COLW, "act": _hit(event.position)}
			elif not _press.is_empty():
				var was: Dictionary = _press
				_press = {}
				var h2 := _hit(event.position)
				if not was.drag and not h2.is_empty() and h2 == was.act:   # 松手时还在同一处才算点中
					focus = h2
					_act(h2)
		elif event.pressed and decl_t >= 0.0:
			_end_decl()
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll += 40.0
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll -= 40.0
	accept_event()


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = Pad.kc(event)
	get_viewport().set_input_as_handled()
	if decl_t >= 0.0:
		_end_decl()
		return
	if k == KEY_ESCAPE or k == KEY_T or k == KEY_BACKSPACE:
		_cancel()
	elif k == KEY_DOWN or k == KEY_S:
		_nav(Vector2.DOWN)
	elif k == KEY_UP or k == KEY_W:
		_nav(Vector2.UP)
	elif k == KEY_RIGHT or k == KEY_D:
		_nav(Vector2.RIGHT)
	elif k == KEY_LEFT or k == KEY_A:
		_nav(Vector2.LEFT)
	elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
		if not focus.is_empty():
			_act(focus)
	queue_redraw()


## 焦点往一个方向走：挑那边最近的一处；左栏里滚出去的行会带着列表滚过来
func _nav(dir: Vector2) -> void:
	Sfx.play("ui_move", -6.0)
	var cur := Rect2(COLW / 2.0, TOP, 0, 0)
	var have := false
	for t in _targets:
		if t[1] == focus:
			cur = t[0]
			have = true
	var best := INF
	var to: Array = []
	for t in _targets:
		if t[1] == focus:
			continue
		var d: Vector2 = (t[0] as Rect2).get_center() - cur.get_center()
		var along: float = d.dot(dir)
		if have and along < 6.0:
			continue
		var c: float = along + 2.4 * absf(d.dot(Vector2(dir.y, dir.x)))
		if c < best:
			best = c
			to = t
	if to.is_empty():
		return
	focus = to[1]
	if to[2]:
		var r: Rect2 = to[0]
		if r.position.y < TOP + 52.0:
			scroll -= TOP + 52.0 - r.position.y
		elif r.end.y > DH - BOT - 8.0:
			scroll += r.end.y - (DH - BOT - 8.0)


func _cancel() -> void:
	Sfx.play("ui_move", -6.0)
	close()


func _act(a: Dictionary) -> void:
	match str(a.get("kind", "")):
		"layout":
			if not a.get("ok", true):
				Sfx.play("ui_move", -6.0, 0.7)
				return
			Sfx.play("ui_ok", -8.0)
			_pick_layout(str(a.id))
		"cause":
			if not a.get("ok", true):
				Sfx.play("ui_move", -6.0, 0.7)
				return
			Sfx.play("ui_ok", -8.0)
			sel_e = str(a.id)
			_fix_picks()
		"timing":
			Sfx.play("ui_ok", -8.0)
			picks[int(a.slot)] = str(a.opt)
			_dirty = true
		"declare":
			_declare()
		"back":
			_cancel()
	queue_redraw()


func _end_decl() -> void:
	decl_t = -1.0
	close()


func _process(delta: float) -> void:
	if not visible:
		return
	if decl_t >= 0.0:
		decl_t += delta
		if decl_t >= DECL_LEN:
			_end_decl()
			return
	queue_redraw()


# ---------------- 画 ----------------

func _draw() -> void:
	var lk: float = maxf(0.01, g.ui_layer.scale.x) if g.ui_layer != null else 1.0   # 触屏时界面层整体放大，可用的画面就小了这么多（原来没除，手机上底栏和「开始宣告」在屏幕外）
	var vs := get_viewport_rect().size / lk
	_k = minf(vs.x / DW, vs.y / DH)
	_o = ((vs - Vector2(DW, DH) * _k) / 2.0).round()
	_st = maxf(0.01, get_viewport().get_final_transform().get_scale().x * lk)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.016, 0.02, 0.82 if decl_t < 0.0 else 0.9))
	draw_set_transform(_o, 0.0, Vector2(_k, _k))
	_full = Rect2(-_o / _k, vs / _k)
	_targets = []
	if decl_t >= 0.0:
		_draw_decl()
	else:
		_refresh()
		_draw_left()
		_draw_map()
		_draw_top()      # 顶栏、底栏后画、不透明：列表滚到它们底下就看不见
		_draw_bottom()
		if Pad.using or g.kb_nav:
			for t in _targets:
				if t[1] == focus and not (t[2] and ((t[0] as Rect2).position.y < TOP or (t[0] as Rect2).end.y > DH - BOT)):
					draw_rect((t[0] as Rect2).grow(3.0), Color(1, 1, 1, 0.6), false, 1.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## 按宽度截断（超出加「…」）
func _clip(s: String, sz: int, w: float) -> String:
	if _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x <= w:
		return s
	var t := s
	while t.length() > 1 and _font().get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"


## 右对齐（UI.text 不给宽度时对齐无效）：量宽后左移
func _rtext(pos: Vector2, s: String, sz: int, col: Color) -> void:
	var w := _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x
	UI.text(self, _font(), pos - Vector2(w, 0), s, sz, col)


func _font() -> Font:
	return g.font


func _plate(r: Rect2, col: Color, a: float) -> void:
	# 钢板：上浅下深 + 一道顶部高光
	var c0 := Color(0.12, 0.15, 0.17, a)
	var c1 := Color(0.04, 0.055, 0.067, a)
	draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([c0, c0, c1, c1]))
	if col.a > 0.0:
		# 族色斜纹带：左浓右淡
		var w := minf(200.0, r.size.x)
		var f0 := Color(col, 0.92 * a)
		var f1 := Color(col, 0.0)
		draw_polygon(PackedVector2Array([r.position, r.position + Vector2(w, 0), r.position + Vector2(w, r.size.y), r.position + Vector2(0, r.size.y)]), PackedColorArray([f0, f1, f1, f0]))
		var x := r.position.x - r.size.y
		while x < r.position.x + w:
			var p0 := Vector2(maxf(r.position.x, x), r.end.y - maxf(0.0, r.position.x - x))
			var p1 := Vector2(minf(r.position.x + w, x + r.size.y), r.position.y + maxf(0.0, (x + r.size.y) - (r.position.x + w)))
			draw_line(p0, p1, Color(0, 0, 0, 0.12 * a * (1.0 - (x - r.position.x) / w)), 2.0)
			x += 7.0
	draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(1, 1, 1, 0.22 * a), 1.0)
	draw_line(r.position + Vector2(0, r.size.y), r.end, Color(0, 0, 0, 0.7 * a), 1.0)


func _chamfer(r: Rect2, col: Color, w := 1.5, c := 12.0) -> void:
	var p := PackedVector2Array([r.position, r.position + Vector2(r.size.x - c, 0), r.position + Vector2(r.size.x, c), r.end, r.position + Vector2(c / 2.0, r.size.y), r.position + Vector2(0, r.size.y - c / 2.0), r.position])
	draw_polyline(p, col, w)


func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])


## 像素贴图按物理像素的整数倍画（1080p 上一格 = 2 个像素，和战斗画面一样方正）；want = 想要的大小（设计单位），返回实际大小
func _px(n: int, want: float) -> float:
	var ps: float = _k * _st
	var z: float = maxf(1.0, roundf(want * ps / n))
	return n * z / ps if want * ps >= n * 0.8 else want


func _px_tex(tx: Texture2D, src: Rect2, c: Vector2, d: float, col: Color) -> void:
	var ps: float = _k * _st
	var p: Vector2 = ((_o + (c - Vector2(d, d) / 2.0) * _k) * _st).round() / _st
	draw_texture_rect_region(tx, Rect2((p - _o) / _k, Vector2(d, d)), src, col)


## 板图标：原作板面（像素化）；want = 大小，返回实际大小
func _board_icon(bid: String, c: Vector2, want: float, a := 1.0, dim := 1.0) -> float:
	var d := _px(IC, want)
	_px_tex(ICONS, icon_src(bid), c, d, Color(dim, dim, dim, a))
	return d


func _glyph(k: String, c: Vector2, want: float, col: Color) -> void:
	_px_tex(NODES, Rect2(NODE_AT.find(k) * NC, 0, NC, NC), c, _px(NC, want), col)


func _ring(c: Vector2, r: float, col: Color, w := 1.2) -> void:
	var p := _diamond(c, r)
	p.append(p[0])
	draw_polyline(p, col, w)


func _tw(s: String, sz: int) -> float:
	return _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(sz)).x


func _ctext(c: Vector2, s: String, sz: int, col: Color) -> void:
	UI.text(self, _font(), c - Vector2(_tw(s, sz) / 2.0, 0), s, sz, col)


func _half_diamond(c: Vector2, r: float, top: bool) -> void:
	var p := _diamond(c, r)
	p.append(p[0])
	draw_polyline(p, INK, 1.2)
	if top:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, -r), c + Vector2(r, 0)]), INK)
	else:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r, 0), c + Vector2(0, r), c + Vector2(r, 0)]), INK)


func _torn(r: Rect2, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var n := 20
	for i in n + 1:
		pts.append(r.position + Vector2(r.size.x * i / float(n), rng.randf_range(0.0, 3.0)))
	for i in range(n, -1, -1):
		pts.append(r.position + Vector2(r.size.x * i / float(n), r.size.y - rng.randf_range(0.0, 3.0)))
	pts[0].x -= rng.randf_range(4.0, 10.0)
	UI.fill_poly(self, pts, Color(0.11, 0.135, 0.16, 0.88))
	for i in 14:
		draw_circle(r.position + Vector2(rng.randf_range(10, r.size.x - 6), rng.randf_range(0, r.size.y)), rng.randf_range(0.5, 1.2), Color(0.9, 0.93, 0.95, rng.randf_range(0.2, 0.5)))


func _draw_top() -> void:
	draw_rect(Rect2(_full.position, Vector2(_full.size.x, TOP - _full.position.y)), BAR)
	draw_line(Vector2(_full.position.x, TOP), Vector2(_full.end.x, TOP), Color(1, 1, 1, 0.12), 1.0)
	var back := {"kind": "back"}
	draw_colored_polygon(PackedVector2Array([Vector2(14, 22), Vector2(24, 12), Vector2(24, 32)]), Color.WHITE if hover == back else INK)
	_targets.append([Rect2(0, 0, 38, TOP), back, false])
	UI.text(self, _font(), Vector2(38, 29), "密文宣告", 18, INK)
	var ex := 38.0 + _tw("密文宣告", 18) + 14.0
	UI.en(self, _font(), Vector2(ex, 22), "TOTEM", 10, Color(1, 1, 1, 0.8), 2.0)
	UI.en(self, _font(), Vector2(ex, 35), "DECLARATION", 7, SUBC, 1.5)
	# 坍缩值：等级菱格（8 格），右侧数值（选满时写宣告以后的数）
	var cm = g.mech("collapse")
	if cm != null:
		var x := DW - 330.0
		UI.text(self, _font(), Vector2(x, 24), "坍缩值", 13, INK)
		UI.en(self, _font(), Vector2(x, 37), "COLLAPSE", 7, SUBC, 1.5)
		for i in 8:
			var c := Vector2(x + 70 + i * 17, 22)
			if i < int(cm.level):
				draw_colored_polygon(_diamond(c, 7), COLLAPSE)
			else:
				_ring(c, 7, Color(1, 1, 1, 0.25), 1.0)
		var v := int(floor(float(cm.value)))
		UI.text(self, _font(), Vector2(x + 220, 28), ("%d → %d" % [v, maxi(0, v + _cost())]) if _ready_to_declare() else str(v), 14, INK)


func _cost() -> int:
	return m.collapse_cost(sel_e, m.synergy(sel_l, sel_e))


func _group_head(x: float, y: float, w: float, cn: String, sub: String, en: String, top: bool, rune: String, seed: int) -> void:
	_torn(Rect2(x - 12, y, w * 0.62, 32), seed)
	_half_diamond(Vector2(x + 12, y + 16), 9, top)
	UI.text(self, _font(), Vector2(x + 30, y + 23), cn, 19, INK)
	var sx: float = x + 30 + _font().get_string_size(cn, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(19)).x + 10.0
	UI.text(self, _font(), Vector2(sx, y + 15), sub, 11, SUBC)
	UI.en(self, _font(), Vector2(sx, y + 28), en, 8, SUBC, 1.5)
	Runes.draw(self, Vector2(x + 196, y + 24), rune, 17, Color(0.88, 0.9, 0.91, 0.78))
	draw_line(Vector2(x, y + 36), Vector2(x + w, y + 36), Color(1, 1, 1, 0.3), 1.0)
	draw_line(Vector2(x, y + 36), Vector2(x + 60, y + 36), Color(1, 1, 1, 0.9), 2.0)


func _row(x: float, y: float, w: float, idx: int, bid: String, n: int, why: String, sel: bool, kind: String) -> void:
	var h := ROW - 4.0
	var r := Rect2(x, y, w, h)
	var ok := why == ""
	var act := {"kind": kind, "id": bid, "ok": ok}
	_targets.append([r, act, true])
	if r.end.y < TOP or r.position.y > DH - BOT:
		return   # 滚出去了：只登记（键盘 / 手柄走得到）
	var b: Dictionary = m.boards.get(bid, {})
	var a := 1.0 if ok else 0.42
	_plate(r, FAM.get(str(b.get("color", "NONE")), FAM.NONE), a * (1.08 if sel else 1.0))
	if sel:
		_chamfer(r, Color(1, 1, 1, 0.92), 1.5)
	elif hover == act and ok:
		_chamfer(r, Color(1, 1, 1, 0.4), 1.0)
	_board_icon(bid, Vector2(x + 38, y + h / 2.0), 50.0, 1.0, 1.0 if ok else 0.5)
	var tx := x + 78.0
	UI.en(self, _font(), Vector2(tx, y + 17), "%02d" % idx, 10, Color(1, 1, 1, 0.55 * a), 1.0)
	for i in int(RAR.get(str(b.get("rarity", "")), 1)):   # 稀有度：普通 1 格、稀有 2 格、超稀有 3 格
		draw_colored_polygon(_diamond(Vector2(tx + 24 + i * 10, y + 13), 4.0), Color(INK, 0.85 * a))
	var nm: String = str(b.get("name", bid))
	UI.text(self, _font(), Vector2(tx, y + 43), nm, 16, Color(INK, a))
	if n > 1:
		UI.text(self, _font(), Vector2(tx + _tw(nm, 16) + 6.0, y + 43), "×%d" % n, 12, Color(INK, 0.8 * a))
	var syn: bool = kind == "cause" and ok and sel_l != "" and m.synergy(sel_l, bid)
	var desc: String = m.timing_text(bid) if kind == "layout" else m.effect_text(bid, false)
	var ex := x + 170.0
	var dw := w - 182.0
	if syn or not ok:   # 第二行：协语效果 / 现在不能用的原因
		UI.text(self, _font(), Vector2(ex, y + 28), _clip(desc, 12, dw), 12, Color(INK, a))
		UI.text(self, _font(), Vector2(ex, y + 48), _clip(("协语：" + str(m.effect_text(bid, true))) if syn else why, 11, dw), 11, SYN if syn else SUBC)
	else:
		var fd: Dictionary = UI.fit(_font(), desc, dw, 40.0, [12, 11])
		UI.draw_fit(self, _font(), Vector2(ex, y + (24.0 if (fd.lines as Array).size() < 2 else 15.0)), fd, Color(INK, a))


func _draw_left() -> void:
	draw_rect(Rect2(_full.position.x, TOP, COLW - _full.position.x, DH - TOP - BOT), Color(BAR, 0.72))
	var need: float = 44.0 + maxi(1, _L.size()) * ROW + 10.0 + 44.0 + maxi(1, _E.size()) * ROW
	var room: float = DH - BOT - TOP - 10.0
	scroll = clampf(scroll, 0.0, maxf(0.0, need - room))
	var y: float = TOP + 10.0 - scroll
	var x := 10.0
	var w := COLW - 26.0
	_group_head(x, y, w, "布局", "艾塔布局", "LAYOUT", true, Runes.HEAD.layout, 71)
	y += 44.0
	if _L.is_empty():
		UI.text(self, _font(), Vector2(x + 12, y + 30), "还没有布局密文板", 13, SUBC)
		y += ROW
	for i in _L.size():
		_row(x, y, w, i + 1, _L[i][0], _L[i][1], _L[i][2], _L[i][0] == sel_l, "layout")
		y += ROW
	y += 10.0
	_group_head(x, y, w, "本因", "法玛谋篇", "CAUSE", false, Runes.HEAD.cause, 72)
	y += 44.0
	if _E.is_empty():
		UI.text(self, _font(), Vector2(x + 12, y + 30), "收集密文以窥探萨米的意志", 13, SUBC)   # 原作本因栏为空时的提示（17173 截图）
	for i in _E.size():
		_row(x, y, w, i + 1, _E[i][0], _E[i][1], _E[i][2], _E[i][0] == sel_e, "cause")
		y += ROW
	draw_line(Vector2(COLW, TOP), Vector2(COLW, DH - BOT), Color(1, 1, 1, 0.22), 1.0)
	if need > room:   # 还有没露出来的：右边一道细滚动条
		var bh: float = (DH - TOP - BOT - 8.0) * room / need
		var by: float = TOP + 4.0 + (DH - TOP - BOT - 8.0 - bh) * scroll / (need - room)
		draw_rect(Rect2(COLW - 7, TOP + 4, 3, DH - TOP - BOT - 8), Color(1, 1, 1, 0.08))
		draw_rect(Rect2(COLW - 7, by, 3, bh), Color(1, 1, 1, 0.55))


# ---------- 时机图 ----------

const MX0 := 476.0
const MX1 := 1236.0
const RAIL_Y := 172.0
const FREE_Y := 316.0
const LIST_Y := 420.0


## 虚线菱形（随机候选）
func _dash_ring(c: Vector2, r: float, col: Color) -> void:
	var p := _diamond(c, r)
	for i in 4:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % 4]
		for k in 5:
			draw_line(a.lerp(b, (k + 0.18) / 5.0), a.lerp(b, (k + 0.72) / 5.0), col, 1.5)


## 一个节点：暗 = 布局没指到；族色实底 = 会生效；白框 = 自选里可以点的；虚线 = 随机候选；划掉 = 落空
func _node(key: String, kind: String, c: Vector2, past := false, live := false) -> Dictionary:
	var e: Dictionary = _marks.get(key, {})
	var R := 25.0
	var fam: Color = FAM.get(str(m.boards.get(sel_l, {}).get("color", "NONE")), FAM.NONE) if sel_l != "" else FAM.NONE
	var bad: bool = not e.is_empty() and str(e.why) != ""
	var pickable: bool = not e.is_empty() and int(e.slot) >= 0 and not bad
	var lit: bool = not e.is_empty() and not bad and (bool(e.on) or bool(e.sel))
	var act := {"kind": "timing", "slot": int(e.slot), "opt": str(e.opt)} if pickable else {}
	draw_colored_polygon(_diamond(c, R + 2.0), Color(BAR, 0.95))
	if lit:
		draw_colored_polygon(_diamond(c, R), fam.lightened(0.12))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-R, 0), c + Vector2(R, 0), c + Vector2(0, R)]), fam)
		_ring(c, R, Color(1, 1, 1, 0.95), 2.0)
		_ring(c, R + 6.0, Color(1, 1, 1, 0.35), 1.0)
	elif pickable:
		draw_colored_polygon(_diamond(c, R), Color(fam, 0.55 if hover == act else 0.28))
		_ring(c, R, Color(1, 1, 1, 0.95 if hover == act else 0.7), 1.5)
	else:
		_ring(c, R, Color(1, 1, 1, 0.1 if past else 0.24), 1.2)
	if not e.is_empty() and int(e.rnd) > 0 and not bad and not past:
		_dash_ring(c, R + 6.0, Color(fam.lightened(0.45), 0.95))
	var gc := Color(1, 1, 1, 0.95) if lit or pickable or (not e.is_empty() and int(e.rnd) > 0 and not bad) else Color(INK, 0.22 if past else 0.5)
	_glyph(kind, c, 26.0, gc)
	if live:
		_ring(c, R + 11.0, Color(1, 1, 1, 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.005)), 1.0)
	if bad:
		draw_line(c + Vector2(-R, -R) * 0.62, c + Vector2(R, R) * 0.62, BAR, 6.0)
		draw_line(c + Vector2(-R, -R) * 0.62, c + Vector2(R, R) * 0.62, SYN, 2.0)
	if pickable:
		_targets.append([Rect2(c - Vector2(R + 14, R + 6), Vector2(R + 14, R + 6) * 2.0), act, false])
	return {"bad": bad, "lit": lit, "pick": pickable, "rnd": not e.is_empty() and int(e.rnd) > 0 and not bad, "lab": str(e.get("lab", ""))}


func _head(y: float, cn: String, en: String) -> void:
	UI.text(self, _font(), Vector2(MX0 - 24, y), cn, 14, INK)
	UI.en(self, _font(), Vector2(MX0 - 24 + _tw(cn, 14) + 10.0, y - 1), en, 9, SUBC, 2.0)
	draw_line(Vector2(MX0 - 24, y + 10), Vector2(MX1 + 20, y + 10), Color(1, 1, 1, 0.15), 1.0)
	draw_line(Vector2(MX0 - 24, y + 10), Vector2(MX0 + 20, y + 10), Color(1, 1, 1, 0.8), 2.0)


func _draw_map() -> void:
	draw_rect(Rect2(COLW, TOP, _full.end.x - COLW, DH - TOP - BOT), Color(BAR, 0.72))   # 压住后面的战场和横幅，字不跟它们叠在一起
	_head(TOP + 32.0, "前路", "ROUTE")
	var need_pick := picks.has("")
	if sel_l != "":
		var t: String = "「%s」%s" % [m.boards[sel_l].get("name", ""), m.timing_text(sel_l)]
		if need_pick:
			t = "「%s」要定一处时机，在亮着的节点里点一个" % m.boards[sel_l].get("name", "")
		elif picks.size() == 1 and m.boards[sel_l].get("normal", {}).get("timing", "") == "pick":
			t = "「%s」%s" % [m.boards[sel_l].get("name", ""), m.TIMING_CN.get(picks[0], picks[0])]
		_rtext(Vector2(MX1 + 20, TOP + 32.0), _clip(t, 13, 560.0), 13, INK if need_pick else SUBC)
	# 轨道：节点按先后等距排，走过的压暗；「现在」按时间落在两个节点之间
	var n := _route.size()
	var xs: Array = []
	for i in n:
		xs.append(MX0 + 12.0 + (MX1 - MX0 - 24.0) * (i / float(maxi(1, n - 1))))
	var now_x: float = MX0 - 24.0
	for i in n:
		var t1: float = float(_route[i].t)
		if _route[i].live:
			now_x = xs[i]
			break
		if g.t < t1 and not _route[i].past:
			var t0: float = float(_route[i - 1].t) if i > 0 else 0.0
			var x0: float = xs[i - 1] if i > 0 else MX0 - 24.0
			now_x = lerpf(x0, xs[i], clampf((g.t - t0) / maxf(1.0, t1 - t0), 0.34 if i > 0 else 0.1, 0.66))
			break
		now_x = lerpf(xs[i], xs[mini(i + 1, n - 1)], 0.5)
	draw_line(Vector2(MX0 - 24, RAIL_Y), Vector2(now_x, RAIL_Y), Color(1, 1, 1, 0.14), 2.0)
	draw_line(Vector2(now_x, RAIL_Y), Vector2(MX1 + 20, RAIL_Y), Color(1, 1, 1, 0.42), 2.0)
	var stage: bool = sel_l != "" and str(m.boards[sel_l].get("normal", {}).get("timing", "")) == "stage_rest"
	if stage and not _nth(["mid", "final"], 0).is_empty():   # 英雄：从现在一直亮到本阶段的 Boss
		draw_line(Vector2(now_x, RAIL_Y), Vector2(xs[int(str(_nth(["mid", "final"], 0)[0]).substr(1))], RAIL_Y), FAM.RED.lightened(0.25), 5.0)
	for i in n:
		var nd: Dictionary = _route[i]
		var c := Vector2(xs[i], RAIL_Y)
		var st := _node("r%d" % i, str(nd.k), c, bool(nd.past), bool(nd.live))
		var hot: bool = st.lit or st.pick or st.rnd
		_ctext(c + Vector2(0, 48), str(nd.name), 12, Color(INK, 0.35) if nd.past else (INK if hot else SUBC))
		if hot or st.bad:
			_ctext(c + Vector2(0, 66), "不生效" if st.bad else ("可能" if st.rnd and not st.lit and not st.pick else st.lab), 11, SYN if st.bad else INK)
		else:
			_ctext(c + Vector2(0, 66), "已过" if nd.past else ("进行中" if nd.live else str(nd.sub)), 11, Color(SUBC, 0.55 if nd.past else 1.0))
	# 「现在」记号：轨道上方一枚小三角 + 时刻
	draw_line(Vector2(now_x, RAIL_Y - 44), Vector2(now_x, RAIL_Y - 32), Color(1, 1, 1, 0.8), 1.5)
	draw_colored_polygon(PackedVector2Array([Vector2(now_x - 5, RAIL_Y - 34), Vector2(now_x + 5, RAIL_Y - 34), Vector2(now_x, RAIL_Y - 27)]), INK)
	_ctext(Vector2(maxf(now_x, MX0 + 6.0), RAIL_Y - 50), "现在 %s" % m._mmss(g.t), 11, INK)
	# 不定时的三种
	var fx := MX0 + 12.0
	for it in [["now", "立刻", "宣告后马上开始"], ["elite", "精英", "下一只精英出场时"], ["horde", "敌群来袭", "下一次敌群来袭时"]]:
		var c2 := Vector2(fx, FREE_Y)
		var s2 := _node(it[0], it[0], c2)
		var hot2: bool = s2.lit or s2.pick or s2.rnd
		UI.text(self, _font(), c2 + Vector2(44, -4), it[1], 14, INK if hot2 else SUBC)
		var lab: String = "不生效" if s2.bad else (("可能 · " + s2.lab) if s2.rnd and not s2.lit and not s2.pick else (s2.lab if hot2 else str(it[2])))
		UI.text(self, _font(), c2 + Vector2(44, 15), lab, 11, SYN if s2.bad else (INK if hot2 else Color(SUBC, 0.8)))
		fx += 262.0
	# 说明：随机几处 / 落空的原因
	var notes: Array = []
	for key in _marks:
		if int(_marks[key].rnd) > 0:
			notes.append(["虚线框里随机落 %d 处" % int(_marks[key].rnd), INK])
			break
	for y in _whys:
		notes.append([y, SYN])
	var nx := MX0 - 24.0
	for nt in notes.slice(0, 3):
		UI.text(self, _font(), Vector2(nx, FREE_Y + 56.0), str(nt[0]), 12, nt[1])
		nx += _tw(str(nt[0]), 12) + 28.0
	_draw_running()


## 进行中 / 等待中的宣告
func _draw_running() -> void:
	_head(LIST_Y, "进行中", "ACTIVE")
	var ws: Array = m.wins.filter(func(w): return w.st != "done")
	if ws.is_empty():
		UI.text(self, _font(), Vector2(MX0 - 24, LIST_Y + 38), "还没有进行中的宣告", 12, SUBC)
		return
	ws.sort_custom(func(a, b): return int(a.st == "on") > int(b.st == "on") or (a.st == b.st and int(a.id) < int(b.id)))
	var more := {}   # 同一次宣告里等着的几处同样的时机并成一行
	ws = ws.filter(func(w):
		if w.st == "on" or str(w.t).begins_with("cross"):
			return true
		var k: String = "%d %s" % [int(w.get("did", 0)), w.t]
		more[k] = int(more.get(k, 0)) + 1
		return int(more[k]) == 1)
	var y := LIST_Y + 24.0
	var room: int = 6
	for i in mini(ws.size(), room):
		if i == room - 1 and ws.size() > room:
			UI.text(self, _font(), Vector2(MX0 - 24, y + 17), "还有 %d 处" % (ws.size() - i), 12, SUBC)
			break
		var w: Dictionary = ws[i]
		var on: bool = w.st == "on"
		var col: Color = FAM.get(str(m.boards.get(str(w.e), {}).get("color", "NONE")), FAM.NONE)
		var c := Vector2(MX0 - 14, y + 12)
		draw_colored_polygon(_diamond(c, 8), col.lightened(0.15) if on else Color(col, 0.4))
		_ring(c, 8, Color(1, 1, 1, 0.9 if on else 0.4), 1.2)
		UI.text(self, _font(), Vector2(MX0 + 4, y + 17), str(w.name) + (" · 协语" if w.get("syn", false) else ""), 13, INK if on else SUBC)
		var tx := MX0 + 210.0
		var fin: bool = on and float(w.get("end", INF)) < 1.0e8 and not str(w.t).begins_with("cross")
		if fin:
			var left: float = maxf(0.0, float(w.end) - g.t)
			var u: float = clampf(left / maxf(1.0, float(w.end) - float(w.t_open)), 0.0, 1.0)
			draw_rect(Rect2(tx, y + 10, 300, 5), Color(1, 1, 1, 0.1))
			draw_rect(Rect2(tx, y + 10, roundf(300 * u), 5), col.lightened(0.3))
			UI.text(self, _font(), Vector2(tx + 314, y + 17), "还剩 %d 秒" % int(ceil(left)), 12, INK)
		else:
			UI.text(self, _font(), Vector2(tx, y + 17), _wait_text(w, int(more.get("%d %s" % [int(w.get("did", 0)), w.t], 1))), 12, INK if on else SUBC)
		y += 32.0


func _wait_text(w: Dictionary, n: int) -> String:
	var on: bool = w.st == "on"
	match str(w.t):
		"elite":
			return "等下一只精英" if n <= 1 else "等接下来 %d 只精英" % n
		"boss":
			return "这场 Boss 战里一直生效" if on else "等下一个 Boss"
		"mid":
			return "这场 Boss 战里一直生效" if on else "等下一个中期 Boss"
		"horde":
			return "等下一次敌群来袭" if n <= 1 else "等接下来 %d 次敌群来袭" % n
		"stage":
			return "到本阶段结束"
		"cross":
			return "等下一个路口" if int(w.get("skip", 0)) == 0 else "等后面第 %d 个路口" % (int(w.skip) + 1)
		"cross_all":
			return "后面每个路口"
	return ""


# ---------- 底栏 ----------

func _draw_bottom() -> void:
	var y := DH - BOT
	draw_rect(Rect2(_full.position.x, y, _full.size.x, _full.end.y - y), BAR)
	draw_line(Vector2(_full.position.x, y), Vector2(_full.end.x, y), Color(1, 1, 1, 0.35), 1.0)
	# 拼合槽：布局在左上、本因在右下，两块菱形斜着咬合
	var d := _px(IC, 46.0)
	var up: float = minf(d * 0.26, (BOT - 8.0 - d) / 2.0)
	var c0 := Vector2(14.0 + d / 2.0, y + BOT / 2.0 - up)
	var c1 := c0 + Vector2(minf(d * 1.25 - up * 2.0, d), up * 2.0) * 0.96
	for it in [[sel_e, c1], [sel_l, c0]]:
		if str(it[0]) != "":
			_board_icon(str(it[0]), it[1], d)
		else:
			_ring(it[1], d * 0.5, Color(1, 1, 1, 0.3), 1.2)
	var tx := c1.x + d / 2.0 + 18.0
	var ready := _ready_to_declare()
	if sel_l != "" and sel_e != "":
		var nm := "%s · %s" % [m.boards[sel_l].get("name", ""), m.boards[sel_e].get("name", "")]
		UI.text(self, _font(), Vector2(tx, y + 32), nm, 17, INK)
		var syn: bool = m.synergy(sel_l, sel_e)
		if syn:
			UI.text(self, _font(), Vector2(tx + _tw(nm, 17) + 14.0, y + 32), "柯瓦狄协语", 13, SYN)
		UI.text(self, _font(), Vector2(tx, y + 60), _clip(m.effect_text(sel_e, syn), 14, DW - 260.0 - tx - 30.0), 14, INK)
	else:
		UI.text(self, _font(), Vector2(tx, y + 48), "密文宣告可降低坍缩值。使用同色密文组合可以触发协语，使效果增强", 13, SUBC)   # 原作底栏提示（17173 截图）
	# 按钮（原作：未选满灰「拼合本因和布局」→ 选满「✓开始宣告」，无底板）
	var br := Rect2(DW - 260, y + 8, 244, BOT - 16)
	var act := {"kind": "declare"}
	var c := Vector2(br.position.x + 32, br.get_center().y)
	if ready:
		var hot: bool = hover == act
		draw_colored_polygon(_diamond(c, 26.0 if hot else 24.0), Color(0.95, 0.96, 0.97) if hot else Color(0.88, 0.9, 0.92))
		draw_polyline(PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-2, 7), c + Vector2(10, -7)]), Color(0.02, 0.03, 0.04), 3.5)
		UI.text(self, _font(), Vector2(br.position.x + 68, c.y + 4), "开始宣告", 24, INK)
		UI.text(self, _font(), Vector2(br.position.x + 70, c.y + 24), "坍缩值 −%d" % -_cost(), 11, SUBC)
	else:
		_ring(c, 24.0, Color(0.45, 0.48, 0.5), 1.5)
		UI.text(self, _font(), Vector2(br.position.x + 68, c.y + 6), "定下时机" if sel_l != "" and sel_e != "" and picks.has("") else "拼合本因和布局", 17, SUBC)
	_targets.append([br, act, false])


# ---------- 宣告演出 ----------

## 两块板从上下滑进来，尖角碰上（JOIN）→ 大菱形上半亮布局的族色、下半亮本因的族色，粉笔屑从合缝往两边散 → 名字、效果、落在哪几处
func _draw_decl() -> void:
	var t := decl_t
	var fade := clampf((DECL_LEN - t) / 0.25, 0.0, 1.0)
	var inn := clampf(t / JOIN, 0.0, 1.0)
	inn = inn * inn * (3.0 - 2.0 * inn)
	var aft := clampf((t - JOIN) / 0.22, 0.0, 1.0)
	var out := 1.0 - pow(1.0 - aft, 3.0)
	var c := Vector2(DW / 2.0, 268.0)
	var lc: Color = FAM.get(str(m.boards.get(decl.l, {}).get("color", "NONE")), FAM.NONE)
	var ec: Color = FAM.get(str(m.boards.get(decl.e, {}).get("color", "NONE")), FAM.NONE)
	# 交叉线束：合上以后从中间往外划出去
	for k in range(-3, 4):
		var o2 := k * 7.0
		var la: float = (0.26 if k == 0 else 0.12) * out * fade
		for sg in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p0: Vector2 = c + Vector2(sg.x * 96.0 + o2, sg.y * 104.0)
			draw_line(p0, p0 + Vector2(sg.x * 196.0, sg.y * 212.0) * out, Color(0.8, 0.82, 0.84, la), 1.5)
	var R := lerpf(116.0, 150.0, out)
	draw_colored_polygon(_diamond(c, R + 4.0), Color(0.03, 0.04, 0.05, 0.94 * minf(1.0, t / 0.15) * fade))
	# 族色三层台阶（板面底纹那种同心菱形），合上时从里往外亮起来
	for i in 3:
		var lv := clampf(aft * 3.0 - i, 0.0, 1.0)
		if lv > 0.0:
			var ri: float = [62.0, 98.0, 134.0][i]
			var al: float = [0.95, 0.55, 0.28][i] * lv * fade
			draw_colored_polygon(PackedVector2Array([c + Vector2(-ri, 0), c + Vector2(0, -ri), c + Vector2(ri, 0)]), Color(lc.lightened(0.1), al))
			draw_colored_polygon(PackedVector2Array([c + Vector2(ri, 0), c + Vector2(0, ri), c + Vector2(-ri, 0)]), Color(ec.lightened(0.1), al))
	_ring(c, R, Color(1, 1, 1, (0.35 + 0.6 * out) * minf(1.0, t / 0.15) * fade), 2.0)
	_ring(c, R + 9.0, Color(1, 1, 1, 0.35 * out * fade), 1.0)
	_ring(c, R + 21.0, Color(1, 1, 1, 0.2 * out * fade), 1.0)
	# 两块板
	var d := _px(IC, 96.0)
	var dy: float = d * 0.5 + 150.0 * (1.0 - inn)
	var ba := minf(1.0, t / 0.12) * fade
	_board_icon(str(decl.e), c + Vector2(0, dy), 96.0, ba)
	_board_icon(str(decl.l), c - Vector2(0, dy), 96.0, ba)
	# 粉笔屑：从合缝往两边散，越远越稀
	var pt := t - JOIN
	if pt > 0.0 and pt < 0.5:
		var u := pt / 0.5
		for i in 34:
			var h1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
			var h2 := fposmod(sin(i * 78.233) * 12543.123, 1.0)
			var sx: float = -1.0 if i % 2 == 0 else 1.0
			var q: Vector2 = c + Vector2(sx * (10.0 + (60.0 + 190.0 * h1) * (1.0 - pow(1.0 - u, 2.5))), (h2 - 0.5) * 46.0 * u + 26.0 * u * u)
			var ps: float = 4.0 if h2 > 0.6 else 2.0
			if u < 0.55 + 0.45 * h1:
				draw_rect(Rect2((q / 2.0).round() * 2.0, Vector2(ps, ps)), Color((INK if i % 3 else (lc if sx < 0.0 else ec).lightened(0.35)), 0.9 * fade))
	# 名字 / 效果 / 落在哪几处
	var ta := aft * fade
	if ta <= 0.0:
		return
	_ctext(Vector2(c.x, 478), "%s · %s" % [m.boards.get(decl.l, {}).get("name", ""), m.boards.get(decl.e, {}).get("name", "")], 26, Color(INK, ta))
	if bool(decl.get("syn", false)):
		_ctext(Vector2(c.x, 502), "触发了「%s」之柯瓦狄协语" % str(m.boards.get(decl.e, {}).get("name", "")), 13, Color(SYN, ta))
	_ctext(Vector2(c.x, 530), str(decl.get("txt", "")), 15, Color(INK, ta))
	var ats: Array = decl.get("at", [])
	var tw := 0.0
	for it in ats:
		tw += 34.0 + _tw(str(it[1]), 13) + 26.0
	var x := c.x - (tw - 26.0) / 2.0
	for it in ats:
		_glyph(str(it[0]), Vector2(x + 13.0, 562), 26.0, Color(INK, ta))
		UI.text(self, _font(), Vector2(x + 34.0, 567), str(it[1]), 13, Color(INK, ta))
		x += 34.0 + _tw(str(it[1]), 13) + 26.0

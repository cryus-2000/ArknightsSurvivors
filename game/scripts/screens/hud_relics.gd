extends RefCounted
## 界面 · HUD 右上（2026-10-10 从 hud.gd 拆出，docs/55 §6）：暂停键 / 倍速键的点击区域、藏品悬停说明；画面在 hud_v2.right_top。
const UI = preload("res://scripts/ui.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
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


## 暂停 / 倍速键的点击区域（g.pause_btn / g.speed_btn）：hud 登记时每帧算，与 draw_right_top / draw_speed_button 画的位置相同
## （顶部块缓存时不重画，点击区域不能靠绘制时写）
func update_buttons(vs: Vector2) -> void:
	var P: Dictionary = h.v2.plates(vs)
	g.pause_btn = P.pause if not g.touch.active and g.state == Game.S.PLAY else Rect2()
	g.speed_btn = P.speed if g.state == Game.S.PLAY and not g.touch.active else Rect2()


## 顶部块签名用：鼠标悬停在暂停键 / 倍速键上（只在 PLAY、非触屏时有悬停效果）
func top_hover(vs: Vector2) -> Array:
	if g.touch.active or g.state != Game.S.PLAY:
		return [false, false]
	var mp := g.hud.get_local_mouse_position()
	var P: Dictionary = h.v2.plates(vs)
	return [(P.pause as Rect2).has_point(mp), (P.speed as Rect2).has_point(mp), g.tray_cells.any(func(c): return (c[0] as Rect2).has_point(mp))]


## 右上：藏品 + 源石锭 + 暂停 / 倍速 + 结局走向（原 _draw_body「右上」段）。
## 注意：hud_bars.draw_top_center 开的合批段（h.batch_begin）由本函数收（h.batch_end），两块在 hud._draw_body 里必须相邻
func draw_right_top(vs: Vector2) -> void:
	h.batch_end()
	h.v2.right_top(vs)
	update_buttons(vs)


## 藏品栏排布（藏品不设上限后，10-12）：≤ 16 件 38 像素格、一行 8 个；更多时紧凑格 22 像素、一行 14 个，最多 3 行（42 格）。
## 超过 42 件：只画最近获得的 41 件，第一格写「+N」（较早的 N 件，悬停提示去 Tab 面板看全部）。高度封顶 96 + 30，60 件也不再往下长。
const TRAY_MAX_ROWS := 3


func tray_layout(n: int) -> Dictionary:
	var ph: bool = Cfg.phone_ui()
	var compact: bool = n > 16 and not ph
	var per_row := 14 if compact else (6 if ph else 8)
	var cell := 22.0 if compact else (32.0 if ph else 38.0)
	# 手机（10-26 实机挤满）：只留一行 6 格，多的收成「+N」（全部藏品在属性面板里看）
	var cap_cells: int = per_row * (1 if ph else TRAY_MAX_ROWS)
	var more: int = 0 if n <= cap_cells else n - (cap_cells - 1)
	var shown: int = mini(n, cap_cells)
	var rows: int = maxi(1, int(ceil(shown / float(per_row))))
	var w: float = maxf(mini(shown, per_row) * cell + 12.0, 132.0)
	return {"compact": compact, "per_row": per_row, "cell": cell, "icon": 16.0 if compact else (26.0 if ph else 32.0), "rows": rows,
		"w": w, "h": rows * cell + 30.0, "more": more, "first": n - shown + (1 if more > 0 else 0)}


## 藏品栏悬停提示（游戏中 / 暂停）
func draw_relic_tooltip(vs: Vector2) -> void:
	if g.state != Game.S.PLAY and g.state != Game.S.PAUSE:
		return
	var mouse := g.hud.get_local_mouse_position()
	for cellinfo in g.tray_cells:
		var cr: Rect2 = cellinfo[0]
		if not cr.has_point(mouse):
			continue
		var id: String = cellinfo[1]
		if id == "":
			var more: int = tray_layout(g.relics.size()).more
			h.draw_tooltip(vs, cr, "另有 %d 件藏品" % more, "较早获得", "藏品栏只显示最近获得的 %d 件。%s" % [g.relics.size() - more, Pad.hint("按 %s 查看全部。" % PlayKeys.primary("stats", false), "按 %s 查看全部。" % PlayKeys.cur("stats"), "点「属性」查看全部。")], "", UI.CYAN)
			return
		var rd: Dictionary = g.RL[id]
		var mx: int = g.rfx.max_lv(id)
		h.draw_tooltip(vs, cr, rd.name + ((" Lv.%d/%d" % [g.rfx.lv.get(id, 1), mx]) if mx > 1 else ""), "%s · %s" % [rd.lane_name, rd.rarity], rd.desc, "relic_" + id, UI.CAT_COL.get(rd.lane_name, UI.GOLD))
		return

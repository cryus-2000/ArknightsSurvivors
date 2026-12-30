extends RefCounted
## 界面 · 队友生命的共用件（docs/114 §19、§21；最初是几种血条原型，现在队友生命画在正下方指挥台 hud_v3）：
## 残血 / 倒地 / 复活的判定与颜色、头顶小条的填充（banners._draw_op_hp 与 Mon3tr 共用）、屏外头像外圈的血量弧、Mon3tr 头顶条、开局指引要框的位置。
const UI = preload("res://scripts/ui.gd")
const Bal = preload("res://scripts/core/balance.gd")
const Game = preload("res://scripts/game.gd")
const A = preload("res://scripts/art.gd")
const M3 = preload("res://scripts/characters/blocks/m3_hp.gd")   # Mon3tr 血条（10-29 起；10-31 改头顶条 draw_m3_overhead）：不依赖指挥模式
var g: Game
## The HUD owns its sections; the return link must not retain it after a run.
var _owner_ref: WeakRef
var h:
	get:
		return _owner_ref.get_ref() if _owner_ref != null else null
	set(value):
		_owner_ref = weakref(value) if value != null else null

const LOW := 0.3            # 低于它算低血（红色呼吸）
const DOWN_COL := Color(0.55, 0.57, 0.6)


func _init(hud) -> void:
	h = hud
	g = hud.g


func _mates() -> Array:
	return g.squad.ops.filter(func(o): return not o.is_leader and o.pos != Vector2.INF)


static func hp_col(hp: float) -> Color:
	return UI.GREEN if hp > 0.5 else (UI.GOLD if hp > LOW else UI.RED)


## 残血慢闪（10-31 用户：约 1.2 秒一次，docs/114 §21）
const LOW_PERIOD := 1.2

func pulse() -> float:
	return 0.5 + 0.5 * sin(g.t * TAU / LOW_PERIOD)


## 残血提醒中（squad._tick_low 维护，进 30% 出 40%）
static func low(o) -> bool:
	return o.cmd_low and o.cmd_down <= 0.0


## 倒地时队长在 revive_near 内（复活 × revive_near_k）
func boosted(o) -> bool:
	return o.cmd_down > 0.0 and o.pos.distance_to(g.ppos) <= Bal.v("command/revive_near", 64.0)


func revive_k(o) -> float:
	return 1.0 - clampf(o.cmd_down / maxf(0.1, Bal.v("command/revive_secs", 25.0)), 0.0, 1.0)


# ---------------------------------------------------------------- 开局指引要框的位置

## 左上队长生命条正下方、每名队友一行的旧位置（那几行 11-05 起已并进指挥台，框还没跟着挪）
const UL_X := 80.0
const UL_Y := 74.0
const UL_ROW := 15.0
const UL_W := 150.0

## 「队友血条」所在的矩形（tour.gd 框选用；没有队友时空矩形）
func guide_rect() -> Rect2:
	var ms: Array = _mates()
	if ms.is_empty():
		return Rect2()
	return Rect2(Vector2(UL_X - 8.0, UL_Y - 4.0), Vector2(UL_W + 52.0, ms.size() * UL_ROW + 6.0))


# ---------------------------------------------------------------- Mon3tr 头顶条

## Mon3tr 头顶血条（10-31 用户「Mon3tr 的血条移到它的头顶上方，样式和队友头顶血条一致」，docs/114 §21）：
## 同 banners._draw_op_hp（32×4、绿 / 金 / 红，倒地灰条 = 复活进度）；在场常显，收起或离场时移除。
## 残血提醒同队友：跌破 command/low_hp 进、回到 command/low_hp_off 以上出，红框 + 整条提亮 1.2 秒一次慢闪（不说话）
const M3_HEAD := 70.0     # 还没画过本体时的退路
var _m3_low := {}   # 召唤物 id → 残血提醒中
var _top_rows := {}  # 贴图 → 第 0 帧第一行不透明像素（帧条像素）


## Mon3tr 头顶在脚底上方多高（世界单位）：按本帧贴图第 0 帧的不透明上沿算（ob_summon 画本体时记下帧条和姿态），每张贴图只扫一次
func _m3_head(s: Dictionary) -> float:
	var tx: Texture2D = s.get("draw_top_texture")
	if tx == null:
		return M3_HEAD
	var pose: Vector4 = s.draw_top_pose
	var hf: int = maxi(1, int(pose.x))
	var texture_id := tx.get_instance_id()
	if not _top_rows.has(texture_id):
		var top := 0
		var im: Image = tx.get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			var fw: int = im.get_width() / hf
			var found := false
			for y in im.get_height():
				for x in fw:
					if im.get_pixel(x, y).a > 0.5:
						found = true
						break
				if found:
					top = y
					break
		_top_rows[texture_id] = top
	var pk: float = Game.PX / A.hires_of(tx) * pose.z
	return (float(tx.get_height()) - pose.y - float(_top_rows[texture_id])) * pk - pose.w


func draw_m3_overhead(vs: Vector2, ct: Transform2D) -> void:
	var o = g.squad.get_op("kaltsit")
	var s = M3.present(o)
	if s == null or s.has("uh"):
		return
	var lo: float = Bal.v("command/low_hp", 0.3)
	var hi: float = Bal.v("command/low_hp_off", 0.4)
	var sid: int = int(s.id)
	var down: bool = M3.is_down(s)
	var f: float = clampf(float(s.hp) / maxf(1.0, float(s.max_hp)), 0.0, 1.0)
	var lw: bool = bool(_m3_low.get(sid, false))
	if down:
		lw = false
	elif lw:
		lw = f < hi
	else:
		lw = f < lo
	_m3_low[sid] = lw
	var c: Vector2 = ct * (s.pos + Vector2(0, -_m3_head(s) - 6.0))   # 头顶上方 6 世界单位（10-31 用户「m3 的血条不在头顶」）
	if not Rect2(Vector2(-20, -20), vs + Vector2(40, 40)).has_point(c):
		return
	var r := Rect2(c - Vector2(16, 0), Vector2(32, 4))
	g.hud.draw_rect(r.grow(1.0), Color(0.02, 0.03, 0.04, 0.85))
	if down:
		var total: float = maxf(0.1, M3.k(o, "m3_revive_secs", 18.0))
		g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(1.0 - float(s.down) / total, 0.0, 1.0), r.size.y)), DOWN_COL)
		return
	draw_living_overhead(r, f, lw)


## 队友和 Mon3tr 共用填充、低血色与脉冲。
func draw_living_overhead(r: Rect2, f: float, lw: bool) -> void:
	var hc: Color = UI.RED if lw else (UI.GREEN if f > 0.5 else (UI.GOLD if f > 0.25 else UI.RED))
	g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), hc)
	if lw:
		var p := pulse()
		g.hud.draw_rect(r.grow(2.5), Color(UI.RED.r, UI.RED.g, UI.RED.b, 0.35 + 0.6 * p), false, 1.5)
		g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color(1, 0.6, 0.6, 0.45 * p))


# ---------------------------------------------------------------- 屏外边缘头像（banners.draw_command 调）

## 外圈血量弧 / 倒地复活弧 + 读秒；低血外圈红色呼吸
func edge_ring(o, edge: Vector2) -> void:
	if o.cmd_down > 0.0:
		g.hud.draw_arc(edge, 26.0, -PI / 2.0, -PI / 2.0 + TAU * revive_k(o), 32, UI.GOLD if boosted(o) else Color(0.85, 0.87, 0.9), 3.0)
		UI.text(g.hud, g.font, edge + Vector2(-20, 7), str(int(ceil(o.cmd_down))), 15, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 40, 3)
		return
	g.hud.draw_arc(edge, 26.0, 0.0, TAU, 32, Color(0.02, 0.03, 0.04, 0.85), 4.0)
	var hc: Color = hp_col(o.cmd_hp)
	if low(o):
		hc = hc.lerp(Color.WHITE, 0.35 * pulse())
	if o.cmd_hp > 0.0:
		g.hud.draw_arc(edge, 26.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(o.cmd_hp, 0.0, 1.0), 32, hc, 3.0)

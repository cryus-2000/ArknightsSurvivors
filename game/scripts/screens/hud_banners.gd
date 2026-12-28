extends RefCounted
const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")
const UI = preload("res://scripts/ui.gd")
const TT = preload("res://scripts/core/theme_text.gd")   # 主题文案覆盖（docs/412）
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const UM = preload("res://scripts/ui_motion.gd")
const A = preload("res://scripts/art.gd")
const Character = preload("res://scripts/characters/character.gd")   # CLASS_COL（指挥模式屏外标记）
const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
const MagnetDraw = preload("res://scripts/render/magnet_draw.gd")   # 磁铁屏外指示用同一张贴图与配色（docs/284 §2）
var g: Game
var _b_serial := -1   # 横幅动效：正在画的是哪一条（vfx.banner_serial）、第一次真正画出来的界面时刻
var _b_t0 := 0.0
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


## 主控身边：僵直字样、冻结 / 束缚「冲刺挣脱」提示
func draw_leader_hints(ct: Transform2D) -> void:
	var wide: float = 2.5 if UI.Loc.on() else 1.0   # 外文长：两行提示的框照中心放宽（四周是空地）
	if g.pstun > 0.0:
		UI.text(g.hud, g.font, ct * g.ppos + Vector2(-40.0 * wide, -110), "僵直", 16, Color(1.0, 0.5, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 80.0 * wide, 3)
	if g.root_t > 0.0 and g.state == Game.S.PLAY:
		# 冻结 / 束缚：脚下提示「冲刺挣脱」（键位随输入设备），跳动吸引注意
		var fz: bool = g.world.leader_frozen()
		var bp: float = absf(sin(g.t * 8.0)) * 4.0
		var rcol: Color = Color(0.7, 0.92, 1.0) if fz else Color(0.85, 0.6, 1.0)
		if g.touch.active:
			UI.text(g.hud, g.font, ct * g.ppos + Vector2(-90.0 * wide, 58 + bp), "%s！按冲刺键挣脱" % g.world.root_label(), 15, rcol, HORIZONTAL_ALIGNMENT_CENTER, 180.0 * wide, 4)
		else:
			_key_hint(ct * g.ppos + Vector2(0, 58 + bp), "%s！按" % g.world.root_label(), PlayKeys.cur("dash", "冲刺键"), "冲刺挣脱", 15, rcol)


## 「按 [键] 做某事」一行：键名走按键牌（跟底栏「SPACE 冲刺」同写法，11-01 docs/211 D6），牌居中在 c.x，前后文字左右排开；c.y = 文字基线
func _key_hint(c: Vector2, pre: String, key: String, post: String, size: int, col: Color) -> void:
	var kw: float = UI.cwidth(g.font, key, 12) + 12.0
	var kx: float = c.x - kw / 2.0
	UI.text(g.hud, g.font, Vector2(kx - 6.0 - 300.0, c.y), pre, size, col, HORIZONTAL_ALIGNMENT_RIGHT, 300, 4)
	g.hud.draw_rect(Rect2(kx, c.y - 16.0, kw, 19.0), Color(0.02, 0.03, 0.04, 0.72 * col.a))
	UI.keycap(g.hud, g.font, Vector2(kx, c.y - 16.0), key, col, 12)
	UI.text(g.hud, g.font, Vector2(kx + kw + 6.0, c.y), post, size, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)


## 商人方向指示：屏外时边缘圆圈 + 头像 + 箭头 + 距离；屏内时头顶跳动箭头
## 屏外指针落在屏幕边缘的位置：沿「中心 → 目标」方向，与内缩 m 的屏幕框求交；指挥台开着时底边再让出整台高度（docs/222 §20）
func _edge(vs: Vector2, sp: Vector2, m: float) -> Vector2:
	var ins: Array = Cfg.hud_ins()   # 触屏让开刘海 / 灵动岛 / 圆角（桌面为 0）
	var r := Rect2(m + float(ins[0]), m + float(ins[1]), vs.x - 2.0 * m - float(ins[0]) - float(ins[2]), vs.y - 2.0 * m - _ptr_lift(vs) - float(ins[1]) - float(ins[3]))
	var c: Vector2 = r.get_center()
	var d: Vector2 = (sp - c).normalized()
	return c + d * minf(absf((r.size.x / 2.0) / maxf(absf(d.x), 0.01)), absf((r.size.y / 2.0) / maxf(absf(d.y), 0.01)))


## 屏外指示让开的东西（11-09 截图：手机鸭爵指示的「鸭爵 29m」压在「指挥」键上、宝箱指示压在左下声呐上）：触屏按键（摇杆除外）与声呐小地图
func _obstacles(vs: Vector2) -> Array:
	if _pass_on:
		return _pass_obs   # 只读：调用方要往里加东西的先复制
	var out: Array = []
	var mrad: float = 58.0 if Cfg.phone_ui() else 78.0   # 同 hud_bars.draw_minimap
	var mc: Vector2 = h.bars.minimap_center(vs, mrad)
	out.append(Rect2(mc - Vector2(mrad, mrad + 14), Vector2(mrad * 2.0, mrad * 2.0 + 14)))
	# 顶部中央击杀 / 时间 / 威胁块（hud_v2.top_center：底板 340 宽，桌面到威胁进度条约 y 80、手机一行小字约 y 62）。
	# 11-12 截图：8:00 接潮双体 + 卡门三个 Boss 指示圈都落在上沿，压住「深渊 / ABYSS · THREAT」字样
	out.append(Rect2(vs.x / 2.0 - 170.0, 0.0, 340.0, 64.0 if Cfg.phone_ui() else 82.0))
	if g.touch != null and g.touch.active:
		for b in g.touch.btn_rects:   # 上一帧实际画出的按键矩形（touch.draw_hud 填；指示层先画、按键层后画，读到的是上一帧的）
			if b[0] is Rect2:
				out.append((b[0] as Rect2).grow(4.0))
		if UI.Loc.on():   # 外文名字宽，圆会被推到瞄准键 / 终结技键上：这两个键不在 btn_rects 里，单独算（docs/276 §16.7）
			for r in [g.touch.atk_rect, g.touch.ult_rect]:
				if r.has_area():
					out.append(r.grow(4.0))
	return out


## 指示（含名字一行）的占位：圆半径 rad，名字在圆上方或下方；ex = 名字折成两行时多出的高度（只有外文会有）
func _ptr_box(vs: Vector2, edge: Vector2, rad: float, ex := 0.0) -> Rect2:
	var up: bool = edge.y > vs.y / 2
	return Rect2(edge.x - maxf(rad, 80.0), edge.y - rad - (30.0 + ex if up else 0.0), maxf(rad, 80.0) * 2.0, rad * 2.0 + 30.0 + ex)


## 外文的 Boss 名字 + 距离：136 宽里至多三行，手机上才摆得进声呐和顶部计时之间，电脑上才不碰右上角的源石锭（docs/276 §16.7）
func _ptr_rows(label: String) -> Dictionary:
	return UI.fit_rows(g.font, label, 13, 136.0, 3)


## 外文的 Boss 名字 + 距离折行后多占多高；中文一行，恒为 0
func _ptr_ex(label: String) -> float:
	if not UI.Loc.on():
		return 0.0
	return _ptr_lab(label).y


## 外文的 Boss 名字 + 距离折好以后：x = 多宽（按 8 取整，距离换个数字时不左右跳），y = 折行多占的高
func _ptr_lab(label: String) -> Vector2:
	var f: Dictionary = _ptr_rows(label)
	return Vector2(minf(ceilf(float(f.w) / 8.0) * 8.0 + 4.0, 160.0), (f.lines.size() - 1) * float(f.lh))


## 名字一行放哪：先按老规矩（圆在上半屏放下方、下半屏放上方），压到按键 / 小地图就换另一侧，再不行放在圆朝屏幕中间的那一侧。
## 返回 UI.text 的位置（宽 w、居中对齐）；ex 同 _ptr_box
func _label_at(vs: Vector2, edge: Vector2, rad: float, w: float, ex := 0.0, obs0: Array = [], soft0: Array = []) -> Vector2:
	var obs: Array = obs0 if not obs0.is_empty() else _obstacles(vs) + _ptr_took
	var below := Vector2(edge.x - w / 2.0, edge.y + rad + 34.0)
	var above := Vector2(edge.x - w / 2.0, edge.y - rad - 18.0 - ex)
	var side := Vector2((edge.x - rad - 12.0 - w) if edge.x > vs.x / 2.0 else (edge.x + rad + 12.0), edge.y + 6.0 - ex / 2.0)
	var cands: Array = [above, below] if edge.y > vs.y / 2 else [below, above]
	cands.append(side)
	if UI.Loc.on():   # 外文：再试圆朝屏幕边的那一侧；几处都不压按键时，挑压 Boss 血条、右上读数最浅的（docs/276 §16.7）
		cands.append(Vector2((edge.x + rad + 12.0) if edge.x > vs.x / 2.0 else (edge.x - rad - 12.0 - w), side.y))
		if edge.x < 80.0 or edge.x > vs.x - 80.0:   # 贴着左右边：名字先放旁边，两只上下排才不互相压
			cands.push_front(side)
		cands.append_array([side + Vector2(0, 8), cands[-1] + Vector2(0, 8)])   # 上沿：低 8 就从源石锭的数字下面过
		var soft: Array = soft0 if not obs0.is_empty() else _ptr_soft(vs)
		var best: Vector2 = cands[0]
		var least := INF
		for p in cands:
			var r2 := Rect2(p + Vector2(0, -16), Vector2(w, 22.0 + ex))
			if not _ptr_room.encloses(r2) or _ptr_hit([r2], obs):
				continue
			var deep := _ptr_deep(r2, soft)
			if deep < least:
				least = deep
				best = p
			if deep <= 0.0:
				break
		return best
	for p in cands:
		var r := Rect2(p + Vector2(0, -16), Vector2(w, 22.0 + ex))
		if Rect2(Vector2.ZERO, vs).encloses(r) and not obs.any(func(o): return o.intersects(r)):
			return p
	return cands[0]


## 外文：Boss 在屏幕外时名字折两行，手机右侧又几乎全是按键，按固定步长常常一个空位都试不到；两只（接潮双体）时圆和名字还会叠在一起。
## 这里把前两只一起摆：沿屏幕边每 16 试一处，圆和名字都不压按键、计时块，彼此也不压，挑挪得最少的一对；压到血条、右上读数的，压得越深越不选
## （docs/276 §16.7）。原位都不压东西时不找，照原位画；要找时，原位没挪过 24 就半秒找一次，上一次的位置便宜 50，不来回换边。
## es = 各自的原位，labs = 各自名字的宽和折行多占的高（_ptr_lab）；返回和 es 同序的位置，摆不下返回空
var _ptr_took: Array = []   # 外文：这一帧画过的 Boss / 鸭爵指示占的圆和名字，后画的让开
var _ptr_room := Rect2()    # 外文：名字只写在指挥台以上，ptr_begin 每帧算一次
var _spread_t := -9.0
var _spread_es: Array = []
var _spread_out: Array = []

func _ptr_spread(vs: Vector2, es: Array, labs: Array) -> Array:
	if es.is_empty():
		return []
	var obs: Array = _obstacles(vs)
	var soft: Array = _ptr_soft(vs)
	var home: Array = es.map(func(p): return (p as Vector2).clamp(Vector2(72, 72), vs - Vector2(72, 72 + _ptr_lift(vs))))
	var hr: Array = range(es.size()).map(func(i): return _ptr_rects(vs, home[i], labs[i], obs, soft))
	if range(es.size()).all(func(i): return not _ptr_hit(hr[i], obs + soft) and range(i).all(func(j): return not _ptr_hit(hr[i], hr[j]))):
		return home
	if es.size() == _spread_es.size() and absf(g.t - _spread_t) < 0.5 and range(es.size()).all(func(i): return (es[i] as Vector2).distance_to(_spread_es[i]) < 24.0):
		return _spread_out
	var old: Array = _spread_out if _spread_out.size() == es.size() else []
	_spread_t = g.t
	_spread_es = es.duplicate()
	_spread_out = []
	var pick: Array = []
	var bs: Array = _ptr_spots(vs, es[1], labs[1], obs, soft, 24, old[1] if not old.is_empty() else Vector2.INF) if es.size() > 1 else []
	var best := INF
	for a in _ptr_spots(vs, es[0], labs[0], obs, soft, 24, old[0] if not old.is_empty() else Vector2.INF, es.size() == 1):
		if es.size() == 1 and a[2] < best:
			best = a[2]
			pick = [a]
		for b in bs:
			if a[2] + b[2] < best and not _ptr_hit(a[1], b[1]):
				best = a[2] + b[2]
				pick = [a, b]
	if pick.is_empty():
		return []
	for i in range(2, es.size()):
		var more: Array = _ptr_spots(vs, es[i], labs[i], obs + pick.reduce(func(acc, q): return acc + q[1], []), soft, 12, old[i] if not old.is_empty() else Vector2.INF)
		if more.is_empty():
			return []
		pick.append(more.reduce(func(m, q): return q if q[2] < m[2] else m))
	_spread_out = pick.map(func(q): return q[0])
	return _spread_out


func _ptr_hit(a: Array, b: Array) -> bool:
	for r in a:
		for o in b:
			if (o as Rect2).intersects(r):
				return true
	return false


## r 压进 obs 里多深（每块取宽、高里小的那个，相加）
func _ptr_deep(r: Rect2, obs: Array) -> float:
	var sum := 0.0
	for o in obs:
		var v: Vector2 = (o as Rect2).intersection(r).size
		sum += minf(v.x, v.y)
	return sum


## 外文：能让就让的东西：Boss 血条（上一帧排到哪）、右上角那行读数、队长（三行的名字在圆上面会盖住脚）
var _ptr_me := Vector2.INF   # 队长的脚在屏幕上哪里，draw_boss_pointers 每帧记

func _ptr_soft(vs: Vector2) -> Array:
	var out: Array = []
	if _ptr_me.is_finite():
		out.append(Rect2(_ptr_me - Vector2(20, 58), Vector2(40, 58)))
	if h.bars.boss_bottom > 0.0:
		var bw: float = minf(h.bars.BB_W_MAX, vs.x * 0.5) + 8.0
		out.append(Rect2((vs.x - bw) / 2.0, h.bars.BB_Y - 4.0, bw, h.bars.boss_bottom - h.bars.BB_Y + 4.0))
	if h.v2.rt_box.has_area():
		out.append(h.v2.rt_box)
	return out


## 外文：屏幕边上圆和名字都不压 obs 的位置，离原位近的在前，最多 most 处。每处 [位置, [圆, 名字], 挪了多远 + 压到 soft 的深度 × 4]。
## 上沿除了原来那一排，再高 18 也试（圆和旁边的名字正好在 Boss 血条上面）；挡路的东西左右两侧各试一处；和目标反方向的那半边不去。old = 上一次的位置；
## one = 只要最便宜的一处，再远的不可能更便宜就停
func _ptr_spots(vs: Vector2, e0: Vector2, lab: Vector2, obs: Array, soft: Array, most := 24, old := Vector2.INF, one := false) -> Array:
	var lo := Vector2(72, 72)
	var hi := vs - Vector2(72, 72 + _ptr_lift(vs))
	var c := (lo + hi) / 2.0
	var ps := PackedVector2Array([e0.clamp(lo, hi)])
	for y in range(int(lo.y), int(hi.y) + 1, 16):
		ps.append(Vector2(lo.x, y))
		ps.append(Vector2(hi.x, y))
	var xs := PackedFloat32Array(range(int(lo.x) + 16, int(hi.x), 16))
	for o in obs:
		xs.append(floorf(o.position.x) - 42.0)
		xs.append(ceilf(o.end.x) + 42.0)
	for x in xs:
		if x > lo.x and x < hi.x:
			ps.append(Vector2(x, lo.y - 18.0))
			ps.append(Vector2(x, lo.y))
			ps.append(Vector2(x, hi.y))
	var at: Array = []   # Vector3(离原位多远, x, y)：直接排序，不走回调
	for p in ps:
		if (p - c).dot(e0 - c) > 0.0:
			at.append(Vector3(p.distance_to(e0), p.x, p.y))
	at.sort()
	var out: Array = []
	var least := INF
	for q in at:
		if one and q.x - 50.0 >= least:
			break
		var p := Vector2(q.y, q.z)
		var ring := Rect2(p - Vector2(41, 41), Vector2(82, 82))
		var busy := false
		for o in obs:   # 圆已经压住了，名字不用算
			if (o as Rect2).intersects(ring):
				busy = true
				break
		if busy:
			continue
		var rs: Array = _ptr_rects(vs, p, lab, obs, soft)
		if _ptr_hit(rs, obs):
			continue
		var cost: float = q.x - (50.0 if p.distance_to(old) < 40.0 else 0.0)
		cost += 4.0 * (_ptr_deep(ring.grow(-7.0), soft) + _ptr_deep(rs[1], soft))   # 圆外面 7 宽的淡光晕不算压
		out.append([p, rs, cost])
		least = minf(least, cost)
		if out.size() >= most:
			break
	return out


func _ptr_rects(vs: Vector2, p: Vector2, lab: Vector2, obs: Array = [], soft: Array = []) -> Array:
	return [Rect2(p - Vector2(41, 41), Vector2(82, 82)), Rect2(_label_at(vs, p, 28.0, lab.x, lab.y, obs, soft) + Vector2(0, -16), Vector2(lab.x, 22.0 + lab.y))]


## 压到按键 / 小地图时沿所在的屏幕边挪开（先往屏幕中段方向，最多挪 8 步）
func _dodge(vs: Vector2, edge: Vector2, rad: float, m: float, ex := 0.0) -> Vector2:
	var obs: Array = _obstacles(vs)
	var hit := func(p: Vector2) -> bool:
		var bx: Rect2 = _ptr_box(vs, p, rad, ex)
		return obs.any(func(o): return o.intersects(bx))
	if not hit.call(edge):
		return edge
	var side_lr: bool = absf(edge.x - vs.x / 2.0) / vs.x > absf(edge.y - vs.y / 2.0) / vs.y
	var tn: Vector2 = Vector2(0, 1) if side_lr else Vector2(1, 0)
	var lo := Vector2(m, m)
	var hi := vs - Vector2(m, m + _ptr_lift(vs))
	for step in range(1, 9):
		for sgn in ([1.0, -1.0] if (edge.dot(tn) < (vs / 2.0).dot(tn)) else [-1.0, 1.0]):
			var p: Vector2 = (edge + tn * sgn * 40.0 * step).clamp(lo, hi)
			if not hit.call(p):
				return p
	return edge


## 屏外指示收拾（docs/451 §2.4，ui/hud_tidy，缺省 0 = 关；1 / 2 开）：后期磁铁一颗一个圈、互不避让，常常三四个叠在顶部计时上，宝箱指示又压在磁铁上。
## 开着时：同一方向的磁铁 / 宝箱各并成一个、写「×N」；后画的沿屏幕边让开先画的和界面（计时块、Boss 血条、右上源石锭与按钮、声呐、触屏按键）。
## 商人 / Boss / 鸭爵照旧自己找位置，只把占的地方记下来；然后依次排灯标、宝箱、磁铁
var _tidy := false
var _placed: Array = []            # 这一帧已经占了的矩形
var _tidy_at := {}                 # 目标的世界坐标 → [上一帧定的位置, 上一帧画在哪]
var _tidy_now := {}
var _bcn_at := {}                  # 灯标的世界坐标 → 这一帧它的指示放哪

## 一趟指示（ptr_begin 到 ptr_end）里不会变的几样只算一次：底边让多高、要让开的按键和小地图、在场的 Boss。
## 趟外照旧现算（测试会单独调这些函数，还会在同一帧里改状态）
var _pass_on := false
var _pass_lift := 0.0
var _pass_obs: Array = []
var _pass_boss: Array = []

func ptr_end() -> void:
	_pass_on = false
	_pass_boss = []


func _bosses() -> Array:
	return _pass_boss if _pass_on else h.bars.hostile_boss_bars()


func ptr_begin(vs: Vector2) -> void:
	_pass_on = false
	_placed.clear()
	_ptr_took.clear()
	_tidy = Bal.vi("ui/hud_tidy", 0) in [1, 2] and not (g.opt_old & 72057594037927936)   # OPT_ART451
	_pass_lift = _ptr_lift(vs)
	_pass_obs = _obstacles(vs)
	_pass_boss = h.bars.hostile_boss_bars()
	_pass_on = true
	if UI.Loc.on():
		_ptr_room = Rect2(0, 0, vs.x, vs.y - _ptr_lift(vs))
	if not _tidy:
		return
	_tidy_at = _tidy_now
	_tidy_now = {}
	_bcn_at.clear()
	_placed = _pass_obs.duplicate()
	var P: Dictionary = h.v2.plates(vs)   # 右上：倍速 / 暂停 / 属性三块小牌 + 左边那行藏品和源石锭
	for k in P:
		if P[k] is Rect2:
			_placed.append((P[k] as Rect2).grow(4.0))
	if h.bars.boss_bottom > 0.0:   # Boss 血条（上一帧排到哪）：不算进去的话，计时块把宝箱、灯标往下挤，正好压在血条上
		var bw: float = minf(h.bars.BB_W_MAX, vs.x * 0.5) + 8.0
		_placed.append(Rect2((vs.x - bw) / 2.0, h.bars.BB_Y - 4.0, bw, h.bars.boss_bottom - h.bars.BB_Y + 4.0))
	if g.banner_t > 0.0 or g.horde_warn > 0.0 or g.horde_hit > 0.0:   # 横幅 / 「敌群合围」那行字在场时，下方的圈往旁边让
		_placed.append(Rect2(vs.x / 2.0 - 190.0, banner_y(vs) - 32.0, 380.0, 50.0))
	if g.zone_state != 0 and not g.spawner.boss_alive():   # 「黑潮将至 / 安全区收缩中」那行字：磁铁圈常正好压在上面（12-29）
		_placed.append(Rect2(vs.x / 2.0 - 66.0, _zone_y() - 16.0, 132.0, 22.0))
	_placed.append(h.v2.rt_box if h.v2.rt_box.has_area() else Rect2(float(P.left) - 200.0, 0.0, 200.0, float(P.y) + 40.0))


func _taken(bx: Rect2) -> bool:
	for o in _placed:
		if (o as Rect2).intersects(bx):
			return true
	return false


## 离原位最近、又不压别人的位置，记下来。half = 占位半宽，up / down = 圆心上下各占多少；keys = 这一组目标的世界坐标。
## 候选：上一帧的位置、原位、挡路矩形朝屏幕里的那一侧，以及这几条线上每个挡路矩形的左右（上下）两侧。不按固定步长试：电脑上计时块和右上那行之间
## 只比一个宝箱宽十几像素，按步长试会时有时无。上一帧的位置便宜 TIDY_STICK 像素，换位置时滑过去，不来回闪。
## 一个都放不下：往屏幕里一排一排挪，不弹回原位（弹回去就压在别人身上，下一帧又放得下，看着就是闪）
const TIDY_STICK := 70.0


func _tidy_place(vs: Vector2, keys: Array, e0: Vector2, m: float, half: float, up: float, down: float) -> Vector2:
	var side: bool = absf(e0.x - vs.x / 2.0) / vs.x > absf(e0.y - vs.y / 2.0) / vs.y   # 落在左右边：上下挪
	var was: Array = []   # [上一帧定的位置, 上一帧画在哪]；一组里最近的那个会换人，认得组里任何一个就算同一组
	for k in keys:
		if _tidy_at.has(k):
			was = _tidy_at[k]
			break
	var out := e0
	if _taken(Rect2(e0.x - half, e0.y - up, half * 2.0, up + down)):
		var ins: Array = Cfg.hud_ins()
		var lo := Vector2(m + float(ins[0]) - 1.0, m + float(ins[1]) - 1.0)
		var hi := Vector2(vs.x - m - float(ins[2]) + 1.0, vs.y - m - float(ins[3]) - _ptr_lift(vs) + 1.0)
		var lines: Array = [e0]
		for o in _placed:
			var r: Rect2 = o
			if side and r.position.y < e0.y + down and r.end.y > e0.y - up:
				lines.append(Vector2((r.end.x + half + 1.0) if e0.x < vs.x / 2.0 else (r.position.x - half - 1.0), e0.y))
			elif not side and r.position.x < e0.x + half and r.end.x > e0.x - half:
				lines.append(Vector2(e0.x, (r.end.y + up + 1.0) if e0.y < vs.y / 2.0 else (r.position.y - down - 1.0)))
		if lines.size() > 1:
			lines.sort_custom(func(a, b): return (a as Vector2).distance_squared_to(e0) < (b as Vector2).distance_squared_to(e0))
		var best := INF
		var has_was: bool = not was.is_empty()
		var was0: Vector2 = was[0] if has_was else Vector2.ZERO
		if not was.is_empty():
			var w: Vector2 = was[0]
			if w.x >= lo.x and w.x <= hi.x and w.y >= lo.y and w.y <= hi.y and not _taken(Rect2(w.x - half, w.y - up, half * 2.0, up + down)):
				best = w.distance_to(e0) - TIDY_STICK
				out = w
		for b in lines:
			if best < (b as Vector2).distance_to(e0) - TIDY_STICK:
				break
			var c: Vector2 = b   # 先试这条线本身，再依次试每个挡路矩形的两侧
			for i in range(-1, _placed.size() * 2):
				if i >= 0:
					var r: Rect2 = _placed[i >> 1]
					if side:
						if r.position.x >= b.x + half or r.end.x <= b.x - half:
							continue
						c = Vector2(b.x, r.position.y - down - 1.0 if i & 1 == 0 else r.end.y + up + 1.0)
					else:
						if r.position.y >= b.y + down or r.end.y <= b.y - up:
							continue
						c = Vector2(r.position.x - half - 1.0 if i & 1 == 0 else r.end.x + half + 1.0, b.y)
				var cost: float = c.distance_to(e0)
				if has_was and was0.distance_to(c) < 60.0:
					cost -= TIDY_STICK
				if cost < best and c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y and not _taken(Rect2(c.x - half, c.y - up, half * 2.0, up + down)):
					best = cost
					out = c
		if best == INF:
			var inw := (Vector2(signf(vs.x / 2.0 - e0.x), 0) if side else Vector2(0, signf(vs.y / 2.0 - e0.y))) * ((half * 2.0 if side else up + down) + 6.0)
			out = was[0] if not was.is_empty() else e0 + inw
			for row in range(1, 5):
				var c: Vector2 = e0 + inw * row
				if not _taken(Rect2(c.x - half, c.y - up, half * 2.0, up + down)):
					out = c
					break
	_placed.append(Rect2(out.x - half, out.y - up, half * 2.0, up + down))
	var at := out
	if not was.is_empty():
		at = (was[1] as Vector2).lerp(out, 1.0 - exp(-14.0 * g.get_process_delta_time()))
		if at.distance_to(out) < 1.0:
			at = out
	for k in keys:
		_tidy_now[k] = [out, at]
	return at


## 屏外 Boss 的大圈：宁可沿屏幕边挪远，也不往战场里推（往里一格按四格算）。Boss 血条横在上沿时，_tidy_place 会把它推到血条下面、
## 正好盖住队伍（12-29）。沿边一处都放不下才交给 _tidy_place
func _along_place(vs: Vector2, key: String, e0: Vector2, m: float, half: float, up: float, down: float) -> Vector2:
	var was: Array = _tidy_at.get(key, [])
	if _taken(Rect2(e0.x - half, e0.y - up, half * 2.0, up + down)) or not was.is_empty():
		var side: bool = absf(e0.x - vs.x / 2.0) / vs.x > absf(e0.y - vs.y / 2.0) / vs.y
		var ins: Array = Cfg.hud_ins()
		var lo := Vector2(m + float(ins[0]), m + float(ins[1]))
		var hi := Vector2(vs.x - m - float(ins[2]), vs.y - m - float(ins[3]) - _ptr_lift(vs))
		var along: Array = [e0.y if side else e0.x]
		var deep: Array = [e0.x if side else e0.y]
		var inw: float = signf((vs.x / 2.0 - e0.x) if side else (vs.y / 2.0 - e0.y))
		for o in _placed:
			var r: Rect2 = o
			if side:
				along.append_array([r.position.y - down - 1.0, r.end.y + up + 1.0])
				deep.append((r.end.x + half + 1.0) if inw > 0.0 else (r.position.x - half - 1.0))
			else:
				along.append_array([r.position.x - half - 1.0, r.end.x + half + 1.0])
				deep.append((r.end.y + up + 1.0) if inw > 0.0 else (r.position.y - down - 1.0))
		var cand: Array = [] if was.is_empty() else [was[0]]
		for v in deep:
			if (float(v) - float(deep[0])) * inw >= 0.0 and absf(float(v) - float(deep[0])) <= 60.0:
				for a in along:
					cand.append(Vector2(v, a) if side else Vector2(a, v))
		var best := INF
		var out := Vector2.INF
		for q in cand:
			var p: Vector2 = q
			var gone: Vector2 = (p - e0).abs()
			var cost: float = (gone.y + gone.x * 4.0) if side else (gone.x + gone.y * 4.0)
			if not was.is_empty() and p.distance_to(was[0]) < 60.0:
				cost -= TIDY_STICK
			if cost < best and p.x >= lo.x - 1.0 and p.x <= hi.x + 1.0 and p.y >= lo.y - 1.0 and p.y <= hi.y + 1.0 and not _taken(Rect2(p.x - half, p.y - up, half * 2.0, up + down)):
				best = cost
				out = p
		if out == Vector2.INF:
			return _tidy_place(vs, [key], e0, m, half, up, down)
		var at: Vector2 = out if was.is_empty() else (was[1] as Vector2).lerp(out, 1.0 - exp(-14.0 * g.get_process_delta_time()))
		if at.distance_to(out) < 1.0:
			at = out
		_placed.append(Rect2(out.x - half, out.y - up, half * 2.0, up + down))
		_tidy_now[key] = [out, at]
		return at
	return _tidy_place(vs, [key], e0, m, half, up, down)


## 同一方向（屏幕边上相距 merge 以内）的并成一组：[[边上的位置, 最近那个的世界坐标, 这一组的世界坐标], …]，按离队长近的先
func _tidy_groups(vs: Vector2, ct: Transform2D, pts: Array, m: float, merge: float) -> Array:
	if pts.size() > 1:
		pts.sort_custom(func(a, b): return (a as Vector2).distance_squared_to(g.ppos) < (b as Vector2).distance_squared_to(g.ppos))
	var out: Array = []
	for p in pts:
		var e: Vector2 = _edge(vs, ct * (p as Vector2), m)
		var hit := false
		for q in out:
			if (q[0] as Vector2).distance_to(e) < merge:
				q[2].append(p)
				hit = true
				break
		if not hit:
			out.append([e, p, [p]])
	return out


func draw_merchant_pointer(vs: Vector2, ct: Transform2D) -> void:
	# 商人方向指示
	if not g.merchant.is_empty():
		var sp: Vector2 = ct * g.merchant.pos
		var bounce := absf(sin(g.t * 5.0)) * 8.0
		var mf := int(g.t * 2.0) % 2
		# 即将离开（最后 15 秒，横幅已取消）：指示金红快闪，屏边圈外再走一圈剩余时间的红弧（同祭坛「即将沉没」）
		var leaving: bool = float(g.merchant.life) <= 15.0
		var lk: float = absf(sin(g.t * 9.0)) if leaving else 0.0
		var mcol: Color = UI.GOLD.lerp(Color(1.0, 0.4, 0.3), lk)
		if not Rect2(Vector2(60, 60), vs - Vector2(120, 120)).has_point(sp):
			var c := vs / 2.0
			var d := (sp - c).normalized()
			var edge: Vector2 = _edge(vs, sp, 64.0)
			if _tidy:   # 让开计时块、源石锭、按钮（12-29：商人在上方时圈一直压着源石锭和计时）
				edge = _tidy_place(vs, ["merchant"], edge, 64.0, 42.0, 42.0, 42.0)
			d = (sp - edge).normalized()
			var pulse := 0.5 + 0.5 * sin(g.t * 6.0)
			g.hud.draw_circle(edge, 30.0 + 4.0 * pulse + 6.0 * lk, Color(1.0, 0.7, 0.3, 0.12) if not leaving else Color(1.0, 0.4, 0.3, 0.25 * lk))
			g.hud.draw_circle(edge, 24.0, Color(0.06, 0.05, 0.03, 0.85))
			g.hud.draw_arc(edge, 24.0, 0.0, TAU, 28, mcol, 2.0)
			if leaving:
				g.hud.draw_arc(edge, 29.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(float(g.merchant.life) / 15.0, 0.0, 1.0), 32, Color(1.0, 0.4, 0.3, 0.9), 3.0)
			var mt: Texture2D = g.tex.merchant
			var fw := mt.get_width() / 2
			# 头像整体缩放到直径 40 的圆圈里居中（高清 48px 图缩到 0.8，像素 20px 图放大 2 倍）
			var msc: float = minf(40.0 / float(fw), 40.0 / float(mt.get_height()))
			msc = floorf(msc) if msc >= 1.0 else msc
			var msz := Vector2(fw, mt.get_height()) * msc
			g.hud.draw_texture_rect_region(mt, Rect2((edge - msz * 0.5).round(), msz), Rect2(fw * mf, 0, fw, mt.get_height()))
			# 指向商人的箭头
			var tip: Vector2 = edge + d * (40.0 + 5.0 * pulse)
			var base: Vector2 = edge + d * 28.0
			var sd := d.orthogonal() * 10.0
			g.hud.draw_colored_polygon(PackedVector2Array([tip, base + sd, base - sd]), mcol)
			# 10-22b 用户：屏边只留头像圈 + 箭头，不写「商人 Nm · Ns」；首商人货架预告行保留（docs/119 §4.5，是功能不是提示）
			_preview_line(edge + Vector2(0, -40.0 if edge.y > vs.y / 2 else 46.0), vs, edge.y <= vs.y / 2)
		else:
			# 在画面内：头顶跳动的箭头
			var big_m: bool = g.tex.merchant != null and g.tex.merchant.get_height() >= 40
			var head: float = (84.0 if big_m else 36.0) * ct.get_scale().y
			var hp2 := sp + Vector2(0, -head - 12.0 - bounce)
			g.hud.draw_colored_polygon(PackedVector2Array([hp2 + Vector2(0, 12), hp2 + Vector2(-10, -2), hp2 + Vector2(10, -2)]), mcol)
			_preview_line(hp2 + Vector2(0, -24), vs)


## 第一位商人预告（docs/119 §4.5）：指示下方 / 上方再写一行联动商品与差额，余额变了随帧更新；手机字号过 UI.fs。宽 240、夹在画面内
## down：外文折两行时第二行往下长（指示在上沿），否则往上长
func _preview_line(at: Vector2, vs: Vector2, down := false) -> void:
	var pv: String = g.shop_sys.preview_text()
	if pv == "" or g.panel.visible:   # 11-01 巡检二轮：选卡 / 商店面板开着时这行亮在压暗层上面（同 docs/211 D10）
		return
	if UI.Loc.on():   # 外文（docs/276 §16.7）：放不下折两行；压到触屏按键、左侧小牌就往里挪
		var f: Dictionary = UI.fit_rows(g.font, pv, 13, 320.0, 2)
		var ex: float = (f.lines.size() - 1) * float(f.lh)
		var fx: float = clampf(at.x - float(f.w) / 2.0, 8.0, vs.x - float(f.w) - 8.0)
		var fy: float = clampf(at.y - (0.0 if down else ex), 24.0, vs.y - 8.0 - _console_lift(vs) - ex)
		var pl: Dictionary = h.v2.plates(vs)
		for o in _obstacles(vs) + pl.values().filter(func(q): return q is Rect2):
			if (o as Rect2).intersects(Rect2(fx - 4.0, fy - 16.0, float(f.w) + 8.0, 20.0 + ex)):
				fx = o.end.x + 8.0 if o.get_center().x < vs.x / 2.0 else o.position.x - 8.0 - float(f.w)
		if _tidy:
			_placed.append(Rect2(fx, fy - 16.0, f.w, 20.0 + ex))
		UI.draw_rows(g.hud, g.font, Vector2(fx, fy), f, Color(1.0, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, f.w, 3)
		return
	var w := 320.0
	var x: float = clampf(at.x - w / 2.0, 8.0, vs.x - w - 8.0)
	var y: float = clampf(at.y, 24.0, vs.y - 8.0 - _console_lift(vs))
	var tw: float = g.font.get_string_size(pv, HORIZONTAL_ALIGNMENT_LEFT, -1, UI._ks(g.hud, 13)).x + 16.0   # 占位照字的实际宽度算，不照 320 的排字宽
	if _tidy:
		var tr := Rect2(x + (w - tw) / 2.0, y - 16.0, tw, 22.0)
		for o in _obstacles(vs) + h.v2.plates(vs).values().filter(func(q): return q is Rect2) + [h.v2.rt_box]:
			if (o as Rect2).intersects(tr):
				tr.position.x = o.end.x + 6.0 if tr.get_center().x > o.get_center().x and o.end.x + 6.0 + tw < vs.x else o.position.x - 6.0 - tw
		x = tr.get_center().x - w / 2.0
		_placed.append(tr)
	UI.fade_band(g.hud, Rect2(x + (w - tw) / 2.0 - 10.0, y - 15.0, tw + 20.0, 21.0), Color(0.03, 0.035, 0.045, 0.5), 26.0)
	UI.text(g.hud, g.font, Vector2(x, y), pv, 13, Color(1.0, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, w, 3)


## 鸭爵屏外指示（docs/216 §11；11-09 用户「只有一个小箭头，太不显眼」）：同中期 Boss 屏外指示（_big_pointer）——边缘双圈脉动 + 鸭爵头像 + 外侧箭头 +「鸭爵 Nm」；
## 颜色用金色和 Boss 的洋红区分。仍不弹横幅（11-03 口径），出现时有音效；画面内不画
const DUCK_PTR_COL := Color(1.0, 0.86, 0.4)


func draw_duck_pointer(vs: Vector2, ct: Transform2D) -> void:
	if g.state != Game.S.PLAY:
		return
	var e: Dictionary = g.duck.alive() if g.duck != null else {}
	if e.is_empty():
		return
	var sp: Vector2 = ct * e.pos
	if Rect2(Vector2(40, 40), vs - Vector2(80, 80)).has_point(sp):
		return
	var edge: Vector2 = _edge(vs, sp, 72.0)
	for b in _bosses():   # 和 Boss 指示同一方向时沿屏幕边挪开
		var bs: Vector2 = _edge(vs, ct * b.pos, 72.0)
		if bs.distance_to(edge) < 76.0:
			var tn: Vector2 = Vector2(0, 1) if absf(edge.x - vs.x / 2.0) > absf(edge.y - vs.y / 2.0) * vs.x / vs.y else Vector2(1, 0)
			edge = (edge + tn * 80.0).clamp(Vector2(72, 72), vs - Vector2(72, 72 + _ptr_lift(vs)))
	var label: String = "%s  %dm" % [D.ENEMIES.get("duck", {}).get("name", "鸭爵"), int((e.pos as Vector2).distance_to(g.ppos) / 32.0)]
	edge = _dodge(vs, edge, 40.0, 72.0, _ptr_ex(label))
	if not _ptr_took.is_empty() and _ptr_hit(_ptr_rects(vs, edge, _ptr_lab(label)), _ptr_took):   # 外文：压到 Boss 指示的圆或名字，换最近的空位
		var spots: Array = _ptr_spots(vs, edge, _ptr_lab(label), _obstacles(vs) + _ptr_took, _ptr_soft(vs), 1)
		if not spots.is_empty():
			edge = spots[0][0]
	_big_pointer(vs, edge, (sp - edge).normalized(), str(e.get("tex", "e_duck")), label, DUCK_PTR_COL)


## 宝箱屏外指示（11-09 用户「精英宝箱提示要更明显，手机上也要一眼看到」）：宝箱在画面外时屏幕边缘一枚金圈（脉动）+ 宝箱小图 + 外侧箭头 +「宝箱 Nm」；
## 画面内不画（地上有金色地圈与光柱，render/world._pq_item）
const CHEST_PTR_COL := Color(1.0, 0.8, 0.35)


func draw_chest_pointers(vs: Vector2, ct: Transform2D) -> void:
	if g.state != Game.S.PLAY:
		return
	var tx: Texture2D = g.tex.get("chest")
	var pulse := 0.5 + 0.5 * sin(g.t * 6.0)
	if _tidy:
		_beacons_tidy(vs, ct)   # 灯标最要紧，先占位置；画还在 draw_beacon_pointers
		var cps: Array = []
		for it in g.gems:
			if not it.dead and it.kind == "chest" and not Rect2(Vector2(24, 24), vs - Vector2(48, 48)).has_point(ct * (it.pos as Vector2)):
				cps.append(it.pos)
		for q in _tidy_groups(vs, ct, cps, 52.0, 130.0):
			var up: bool = (q[0] as Vector2).y > vs.y / 2
			var ed: Vector2 = _tidy_place(vs, q[2], q[0], 52.0, 62.0, 62.0 if up else 40.0, 40.0 if up else 62.0)
			_chest_ptr(ed, ct * (q[1] as Vector2), tx, pulse)
			var ctx: String = "宝箱  %dm" % int((q[1] as Vector2).distance_to(g.ppos) / 32.0) + ("  ×%d" % q[2].size() if q[2].size() > 1 else "")
			if UI.Loc.on():   # 外文比 120 长：贴着屏幕边时往里收
				var ch: float = g.font.get_string_size(UI.Loc.s(ctx), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13)).x / 2.0 + 6.0
				UI.text_w(g.hud, g.font, Vector2(clampf(ed.x, ch, vs.x - ch), ed.y + (-44.0 if up else 56.0)), ctx, 13, CHEST_PTR_COL, 200.0, HORIZONTAL_ALIGNMENT_CENTER, 3)
			else:
				UI.text(g.hud, g.font, ed + Vector2(-60.0, -44.0 if up else 56.0), ctx, 13, CHEST_PTR_COL, HORIZONTAL_ALIGNMENT_CENTER, 120, 3)
		_magnets_tidy(vs, ct, pulse)
		return
	var n := 0
	for it in g.gems:
		if it.dead or it.kind != "chest":
			continue
		var sp: Vector2 = ct * (it.pos as Vector2)
		if Rect2(Vector2(24, 24), vs - Vector2(48, 48)).has_point(sp):
			continue
		n += 1
		if n > 3:
			break
		var edge: Vector2 = _dodge(vs, _edge(vs, sp, 52.0), 30.0, 52.0)
		_chest_ptr(edge, sp, tx, pulse)
		UI.text(g.hud, g.font, _label_at(vs, edge, 22.0, 120.0), "宝箱  %dm" % int((it.pos as Vector2).distance_to(g.ppos) / 32.0), 13, CHEST_PTR_COL, HORIZONTAL_ALIGNMENT_CENTER, 120, 3)


func _chest_ptr(edge: Vector2, sp: Vector2, tx: Texture2D, pulse: float) -> void:
	var d: Vector2 = (sp - edge).normalized()
	g.hud.draw_circle(edge, 28.0 + 4.0 * pulse, Color(CHEST_PTR_COL.r, CHEST_PTR_COL.g, CHEST_PTR_COL.b, 0.16))
	g.hud.draw_circle(edge, 22.0, Color(0.06, 0.05, 0.03, 0.88))
	g.hud.draw_arc(edge, 22.0, 0.0, TAU, 28, CHEST_PTR_COL, 2.0)
	if tx != null:
		var k: float = floorf(30.0 / float(tx.get_width()))
		var sz := Vector2(tx.get_width(), tx.get_height()) * maxf(1.0, k)
		g.hud.draw_texture_rect(tx, Rect2((edge - sz * 0.5).round(), sz), false)
	var tip: Vector2 = edge + d * (36.0 + 5.0 * pulse)
	var base: Vector2 = edge + d * 26.0
	var sd := d.orthogonal() * 10.0
	g.hud.draw_colored_polygon(PackedVector2Array([tip, base + sd, base - sd]), CHEST_PTR_COL)


## 磁铁屏外指示（docs/284 §2 A，11-06 用户「磁铁在地图上要能看见」）：磁铁在画面外时屏幕边缘一枚深色小圈，里面是磁铁贴图，
## 外侧一枚红 / 蓝双色箭头指向它；画面内不画。render/magnet_v2 关时不画（旧画法没有屏外提示）
func draw_magnet_pointers(vs: Vector2, ct: Transform2D) -> void:
	if g.state != Game.S.PLAY or not MagnetDraw.on() or g.pickups.magnets.is_empty():
		return
	var mags: Array = g.pickups.magnets
	for i in range(mags.size() - 1, -1, -1):
		if mags[i].dead:
			mags.remove_at(i)
	if _tidy:
		return   # 收拾版在宝箱之后画（draw_chest_pointers → _magnets_tidy）：带字的宝箱先占位置
	var tx: Texture2D = MagnetDraw.tex()
	var pulse := 0.5 + 0.5 * sin(g.t * 6.0)
	for m in mags:
		var sp: Vector2 = ct * (m.pos as Vector2)
		if Rect2(Vector2(24, 24), vs - Vector2(48, 48)).has_point(sp):
			continue
		_magnet_ptr(_edge(vs, sp, 44.0), sp, tx, pulse)


func _magnets_tidy(vs: Vector2, ct: Transform2D, pulse: float) -> void:
	if not MagnetDraw.on():
		return
	var ps: Array = []
	for m in g.pickups.magnets:
		if not m.dead and not Rect2(Vector2(24, 24), vs - Vector2(48, 48)).has_point(ct * (m.pos as Vector2)):
			ps.append(m.pos)
	# 只指最近的那一处（12-29）：后期地上常留着三四块，每块一个圈，和灯标、商人的圈挤满屏幕下沿；捡掉一块自然指下一块
	for q in _tidy_groups(vs, ct, ps, 44.0, 130.0).slice(0, 1):
		var ed: Vector2 = _tidy_place(vs, q[2], q[0], 44.0, 34.0, 34.0, 34.0)
		_magnet_ptr(ed, ct * (q[1] as Vector2), MagnetDraw.tex(), pulse)
		if q[2].size() > 1:
			UI.text(g.hud, g.font, ed + Vector2(8, 24), "×%d" % q[2].size(), 13, Color(0.95, 0.95, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)


func _magnet_ptr(edge: Vector2, sp: Vector2, tx: Texture2D, pulse: float) -> void:
	var d: Vector2 = (sp - edge).normalized()
	g.hud.draw_circle(edge, 22.0 + 3.0 * pulse, Color(0.95, 0.4, 0.45, 0.10))
	g.hud.draw_circle(edge, 18.0, Color(0.04, 0.04, 0.06, 0.85))
	g.hud.draw_arc(edge, 18.0, PI / 2.0, PI * 1.5, 16, MagnetDraw.RED, 2.0)
	g.hud.draw_arc(edge, 18.0, -PI / 2.0, PI / 2.0, 16, MagnetDraw.BLUE, 2.0)
	g.hud.draw_texture_rect(tx, Rect2((edge - Vector2(10, 10)).round(), Vector2(20, 20)), false)
	var tip: Vector2 = edge + d * (30.0 + 4.0 * pulse)
	var base: Vector2 = edge + d * 21.0
	var sd := d.orthogonal() * 8.0
	g.hud.draw_colored_polygon(PackedVector2Array([tip, base + sd, base]), MagnetDraw.RED)
	g.hud.draw_colored_polygon(PackedVector2Array([tip, base, base - sd]), MagnetDraw.BLUE)


## Boss 屏外指示（docs/48 P1：Boss 在屏幕外登场，商人有指示，Boss 没有）：
## 屏幕边缘一个洋红红圈（比商人 / 祭坛大一号、双圈、脉动），里面是 Boss 常态帧头像，外侧箭头指向 Boss，旁边写名字和距离
const BOSS_PTR_COL := Color(1.0, 0.28, 0.42)

## 屏外近处敌人的边缘提示（战斗画面缩放 > 100% 时，用户 10-13）：镜头拉近后屏幕边外的敌人更多、走进画面的预警时间更短。
## 屏幕四边各分 8 段，统计画面外 OFF_BAND（界面像素）以内的敌人（精英 / Boss ×3），在对应段画一道由外向内渐隐的红边，越多越亮。
## 只读位置、只画界面，不影响玩法；镜头 100%（电脑缺省）时不画，画面与原来一致
const OFF_BAND := 240.0
const OFF_SEGS := 8


func draw_offscreen_edges(vs: Vector2, ct: Transform2D) -> void:
	if g.cam == null or g.cam.zoom.x <= 1.001 or g.state != Game.S.PLAY:
		return
	var bins := PackedFloat32Array()
	bins.resize(4 * OFF_SEGS)
	var scr := Rect2(Vector2.ZERO, vs)
	for e in g.enemies:
		if e.dead or e.get("friendly", false):
			continue
		var sp: Vector2 = ct * e.pos
		if scr.has_point(sp):
			continue
		var q := Vector2(clampf(sp.x, 0.0, vs.x), clampf(sp.y, 0.0, vs.y))
		if sp.distance_to(q) > OFF_BAND:
			continue
		var side: int
		var f: float
		if q.x <= 0.0:
			side = 0
			f = q.y / vs.y
		elif q.x >= vs.x:
			side = 1
			f = q.y / vs.y
		elif q.y <= 0.0:
			side = 2
			f = q.x / vs.x
		else:
			side = 3
			f = q.x / vs.x
		bins[side * OFF_SEGS + clampi(int(f * OFF_SEGS), 0, OFF_SEGS - 1)] += 3.0 if (e.boss or e.elite) else 1.0
	var col := UI.RED
	for i in bins.size():
		var w: float = bins[i]
		if w <= 0.0:
			continue
		var a: float = clampf(0.18 + w * 0.06, 0.18, 0.6)
		var side: int = i / OFF_SEGS
		var k: int = i % OFF_SEGS
		for layer in 3:
			var th := 4.0 + layer * 5.0
			var la: float = a * (1.0 - layer * 0.33)
			var r: Rect2
			match side:
				0:
					r = Rect2(0, vs.y * k / OFF_SEGS + 2.0, th, vs.y / OFF_SEGS - 4.0)
				1:
					r = Rect2(vs.x - th, vs.y * k / OFF_SEGS + 2.0, th, vs.y / OFF_SEGS - 4.0)
				2:
					r = Rect2(vs.x * k / OFF_SEGS + 2.0, 0, vs.x / OFF_SEGS - 4.0, th)
				_:
					r = Rect2(vs.x * k / OFF_SEGS + 2.0, vs.y - th, vs.x / OFF_SEGS - 4.0, th)
			g.hud.draw_rect(r, Color(col.r, col.g, col.b, la * 0.5))

func draw_boss_pointers(vs: Vector2, ct: Transform2D) -> void:
	if g.state != Game.S.PLAY:
		return
	var placed: Array = []   # 同一方向的两只 Boss（接潮双体）：后画的沿屏幕边挪开，不叠在一起
	var far: Array = []      # 外文：先找空位再画，两只以上一起摆（_ptr_spread）
	if UI.Loc.on():
		_ptr_me = ct * g.ppos
		var off: Array = _bosses().filter(func(q): return not Rect2(Vector2(40, 40), vs - Vector2(80, 80)).has_point(ct * q.pos))
		far = _ptr_spread(vs, off.map(func(q): return _edge(vs, ct * q.pos, 72.0)), off.map(func(q): return _ptr_lab(_boss_label(q)))).duplicate()
	for b in _bosses():
		var sp: Vector2 = ct * b.pos
		if Rect2(Vector2(40, 40), vs - Vector2(80, 80)).has_point(sp):
			continue
		var c := vs / 2.0
		var d := (sp - c).normalized()
		var e0: Vector2 = _edge(vs, sp, 72.0)
		# 沿所在屏幕边找第一个既不和已放的指示重叠（< 76）、又不压按键 / 小地图 / 顶部计时块的位置（0, +1, −1, +2 … 格）；
		# 11-12：原来先防重叠再 _dodge，三只 Boss 都在上沿时被避让挪到同一点叠成一团
		var tn: Vector2 = Vector2(0, 1) if absf(e0.x - vs.x / 2.0) > absf(e0.y - vs.y / 2.0) * vs.x / vs.y else Vector2(1, 0)
		var obs: Array = _obstacles(vs)
		var label: String = _boss_label(b)
		var ex: float = _ptr_ex(label)
		# 上 / 下沿并排时名字一行（宽 160）也不能叠，间距按 164；左 / 右沿上下排，圆 + 名字约 86
		var gap: float = 164.0 if tn.x > 0.5 else 86.0 + ex
		var edge: Vector2 = Vector2.INF
		for st in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
			var p: Vector2 = (e0 + tn * gap * st).clamp(Vector2(72, 72), vs - Vector2(72, 72 + _ptr_lift(vs)))
			var bx: Rect2 = _ptr_box(vs, p, 40.0, ex)
			if not placed.any(func(q): return absf((q - p).dot(tn)) < gap - 1.0 and absf((q - p).dot(tn.orthogonal())) < 60.0) and not obs.any(func(o): return o.intersects(bx)):
				edge = p
				break
		if edge == Vector2.INF:
			edge = _dodge(vs, e0, 40.0, 72.0, ex)
		if not far.is_empty():
			edge = far.pop_front()
		elif _tidy:   # 同其他指示圈一起排：连箭头、名字和 Boss 血条都算占位（12-29：红圈正好盖住源石锭的数字）
			edge = _along_place(vs, "boss%d" % placed.size(), e0, 72.0, 82.0, 54.0, 62.0)
		d = (sp - edge).normalized()
		placed.append(edge)
		_big_pointer(vs, edge, d, b.tex, label, BOSS_PTR_COL)


func _boss_label(b) -> String:
	return "%s  %dm" % [D.ENEMIES.get(b.type, {}).get("name", "Boss"), int(b.pos.distance_to(g.ppos) / 32.0)]


## Boss / 鸭爵共用的屏外大指示：双圈脉动 + 常态帧头像（≤ 44）+ 外侧箭头 + 名字与距离
func _big_pointer(vs: Vector2, edge: Vector2, d: Vector2, tex_name: String, label: String, col: Color) -> void:
	var ex: float = _ptr_ex(label)
	_placed.append(_ptr_box(vs, edge, 44.0, ex))
	var pulse := 0.5 + 0.5 * sin(g.t * 7.0)
	g.hud.draw_circle(edge, 36.0 + 5.0 * pulse, Color(col.r, col.g, col.b, 0.14))
	g.hud.draw_circle(edge, 28.0, Color(0.07, 0.02, 0.04, 0.88))
	g.hud.draw_arc(edge, 28.0, 0.0, TAU, 32, col, 2.0)
	g.hud.draw_arc(edge, 32.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.35 + 0.4 * pulse), 1.0)
	var bt: Texture2D = g.tex.get(tex_name)
	if bt != null:
		# 第 0 帧：帧数按 enemy_redraw 登记（Boss 常态条多是 6 帧；原来写死 2 帧，卡门 / 伊比利亚 / 塑路者等一框里画出 3 个小人，11-11 用户报）；没登记的 2 帧，鸭爵 e_duck 单帧
		var fw: int = bt.get_width() / maxi(1, A.enemy_frames(tex_name, 2 if bt.get_width() >= bt.get_height() * 2 else 1))
		var k: float = minf(44.0 / float(fw), 44.0 / float(bt.get_height()))
		k = floorf(k) if k >= 1.0 else k
		var sz := Vector2(fw, bt.get_height()) * k
		g.hud.draw_texture_rect_region(bt, Rect2((edge - sz * 0.5).round(), sz), Rect2(0, 0, fw, bt.get_height()))
	var tip: Vector2 = edge + d * (46.0 + 6.0 * pulse)
	var base: Vector2 = edge + d * 33.0
	var sd := d.orthogonal() * 12.0
	g.hud.draw_colored_polygon(PackedVector2Array([tip, base + sd, base - sd]), col)
	if UI.Loc.on():   # 外文名字长：缩字，再不行折两行
		var lab: Vector2 = _ptr_lab(label)
		var rs: Array = _ptr_rects(vs, edge, lab)
		UI.draw_rows(g.hud, g.font, (rs[1] as Rect2).position + Vector2(0, 16), _ptr_rows(label), col, HORIZONTAL_ALIGNMENT_CENTER, lab.x, 3)
		_ptr_took.append_array(rs)
		_placed.append_array(rs)
	else:
		UI.text(g.hud, g.font, _label_at(vs, edge, 28.0, 160.0), label, 13, col, HORIZONTAL_ALIGNMENT_CENTER, 160, 3)


## 伊祖米克全场地波（act izu_wave，r 2400 圈在屏幕外看不到）：屏幕边缘白 / 洋红光脉动收紧 + 中央提示和倒计时 + 冲刺图标
func draw_field_wave(vs: Vector2) -> void:
	if g.state != Game.S.PLAY:
		return
	for w in g.warns:
		if w.done or w.get("act", "") != "izu_wave":
			continue
		var k: float = clampf(w.t / w.dur, 0.0, 1.0)
		var pk: float = 0.5 + 0.5 * sin(g.t * (8.0 + 10.0 * k))
		if str(w.owner.get("tex", "")) == "e_izu":   # 照原作改（docs/448 §20）：只留屏幕边一圈越收越紧的水光，不出字
			h.edge_glow(vs, Color(0.36, 0.55, 1.0, 0.3 + 0.45 * k * pk), 80.0 + 90.0 * k)
			break
		h.edge_glow(vs, Color(1.0, 0.35, 0.75, 0.35 + 0.45 * k * pk), 90.0 + 90.0 * k)
		var left: float = maxf(0.0, w.dur - w.t)
		var y: float = vs.y * 0.3
		UI.text(g.hud, g.font, Vector2(0, y), "震撼  %.1f" % left, 22, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 5)   # 原作技能名（docs/95 §14 第 1 条，用户 10-14 定）
		UI.text(g.hud, g.font, Vector2(0, y + 26), "躲进点亮的灯柱光圈，或者冲刺", 15, Color(1.0, 0.85, 0.55), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 4)
		var ic := Vector2(vs.x / 2.0, y - 34)
		for q in 3:
			var ox: float = -9.0 + q * 7.0
			g.hud.draw_line(ic + Vector2(ox, 6), ic + Vector2(ox + 6, -6), Color(0, 0, 0, 0.7), 5.0)
			g.hud.draw_line(ic + Vector2(ox, 6), ic + Vector2(ox + 6, -6), Color(1, 1, 1, 0.95), 2.5)
		break


func _beacons_tidy(vs: Vector2, ct: Transform2D) -> void:
	var bs = g.get("beacons")
	if not (bs is Array):
		return
	for b in bs:
		var bp: Vector2 = b.get("pos", Vector2.ZERO)
		if b.get("lit", false) or Rect2(Vector2(40, 40), vs - Vector2(80, 80)).has_point(ct * bp):
			continue
		var e0: Vector2 = _edge(vs, ct * bp, 64.0)
		var up: bool = e0.y > vs.y / 2
		_bcn_at[bp] = _tidy_place(vs, [bp], e0, 64.0, 44.0, 48.0 if up else 38.0, 38.0 if up else 48.0)


## 未点燃的灯标在屏幕外：边缘暖金小圈 + 箭头 +「灯标 Nm」（同商人 / 祭坛指示）；
## 在画面内（10-28 用户「灯塔还没被激活时加提醒」）：灯标头顶一个小琥珀箭头上下轻跳，主控进了光圈或点燃后不画
func draw_beacon_pointers(vs: Vector2, ct: Transform2D) -> void:
	var bs = g.get("beacons")
	if g.state != Game.S.PLAY or not (bs is Array):
		return
	h.batch_begin()   # 圆底 / 圈 / 箭头一批 → 灯标小图 → 字（性能 9/30：原来每个指示 6 次绘制调用）
	var mid: Array = []
	for b in bs:
		if b.get("lit", false):
			continue
		var sp: Vector2 = ct * b.get("pos", Vector2.ZERO)
		if Rect2(Vector2(40, 40), vs - Vector2(80, 80)).has_point(sp):
			if (b.get("pos", Vector2.ZERO) as Vector2).distance_to(g.ppos) > float(b.get("r", 70.0)):
				var bob: float = absf(sin(g.t * 3.2)) * 6.0
				var top: Vector2 = sp + Vector2(0, -(41.0 + 12.0) * 2.0 * ct.get_scale().y - 10.0 - bob)
				var ac := Color(1.0, 0.72, 0.36, 0.9)
				h._hb.poly(PackedVector2Array([top + Vector2(0, 9), top + Vector2(-8, -2), top + Vector2(8, -2)]), Color(0.06, 0.05, 0.03, 0.8))
				h._hb.poly(PackedVector2Array([top + Vector2(0, 6), top + Vector2(-5, -1), top + Vector2(5, -1)]), ac)
			continue
		var c := vs / 2.0
		var d := (sp - c).normalized()
		var edge: Vector2 = _edge(vs, sp, 64.0)
		if _tidy:
			edge = _bcn_at.get(b.get("pos", Vector2.ZERO), edge)
		d = (sp - edge).normalized()
		var col := Color(1.0, 0.78, 0.42)
		h._hb.circle(edge, 20.0, Color(0.06, 0.05, 0.03, 0.85), 24)
		h._hb.arc(edge, 20.0, 0.0, TAU, 2.0, col, 24)
		var tx: Texture2D = g.tex.get("prop_beacon")
		if tx != null:
			var fw: int = tx.get_width() / 2
			var k: float = 32.0 / float(tx.get_height())
			var dst := Rect2(edge - Vector2(fw, tx.get_height()) * k / 2.0, Vector2(fw, tx.get_height()) * k)
			mid.append(func(): g.hud.draw_texture_rect_region(tx, dst, Rect2(0, 0, fw, tx.get_height())))
		var tip: Vector2 = edge + d * 34.0
		var base: Vector2 = edge + d * 24.0
		var sd := d.orthogonal() * 8.0
		h._hb.poly(PackedVector2Array([tip, base + sd, base - sd]), col)
		UI.text(g.hud, g.font, edge + Vector2(-60, -30.0 if edge.y > vs.y / 2 else 42.0), "灯标 %dm" % int(b.get("pos", Vector2.ZERO).distance_to(g.ppos) / 32.0), 13, col, HORIZONTAL_ALIGNMENT_CENTER, 120, 3)
	h.batch_end(mid)


## 圈内时那行缩圈提示的基线
func _zone_y() -> float:
	return maxf(maxf(116.0, h.bars.boss_bottom + 22.0), h.bars.out_low() + 6.0)


## 黑潮：圈外警告大字 + 紫色边缘光（生命垂危的红暗角优先）；圈内时顶栏下方倒计时 / 收缩提示
func draw_zone_warning(vs: Vector2) -> void:
	# 黑潮：圈外警告 + 指向安全区
	if g.zone_state != 0 and g.state == Game.S.PLAY:
		var out := g.ppos.distance_to(g.zone_c) - g.zone_r
		if out > 0.0:
			var pz := 0.5 + 0.5 * sin(g.t * 8.0)
			if not (g.hp < g.max_hp * 0.3 and g.hp > 0.0):   # 生命垂危的红暗角优先
				h.edge_glow(vs, Color(0.55, 0.1, 0.8, 0.4 + 0.3 * pz), 140.0)
			# 指向安全区的箭头与掉血倒计时见 draw_zone_hint
			UI.text(g.hud, g.font, Vector2(0, vs.y * 0.5 - 130), TT.t("zone.out", "身处黑潮！返回安全区"), 20, Color(1.0, 0.7, 1.0, 0.7 + 0.3 * pz), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 5)
		elif not g.spawner.boss_alive():   # Boss 在场时缩圈停着（_zone_schedule 的 paused），不能还写「收缩中」（12-29）
			# 顶栏楼层条下方；有 Boss 血条时再往下让出位置
			var zy: float = _zone_y()
			if g.zone_state == 1 and TT.t("zone.soon", "黑潮将至  %d") != "":   # 萨米：空串 = 不画（mech_cold 自己出「风雪将至」横幅，docs/412 B16）
				var zs: String = TT.t("zone.soon", "黑潮将至  %d") % int(ceil(20.0 - g.zone_t))
				_hint_band(vs, g.font.get_string_size(zs, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, Rect2(0, zy - 18.0, 0, 25.0), 0.7)
				UI.text(g.hud, g.font, Vector2(0, zy), zs, 15, Color(0.9, 0.6, 1.0), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
			elif g.zone_state == 2:
				_hint_band(vs, g.font.get_string_size("安全区收缩中", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, Rect2(0, zy - 18.0, 0, 25.0), 0.7)   # 紫字落在雪地和深海底上都看不清（12-29）
				UI.text(g.hud, g.font, Vector2(0, zy), "安全区收缩中", 15, Color(0.9, 0.6, 1.0, 0.85 + 0.15 * sin(g.t * 6.0)), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)


## 横幅通知（Boss 登场名片 / 大群横幅在场时让位或下移）
func draw_banner(vs: Vector2) -> void:
	# 横幅通知
	var horde_band: bool = g.vfx.horde_band_on() and not g.panel.visible
	# 暂停 / 指南 / 胜利结算时不画（横幅压在面板顶上，10-11）；暂停期间计时也停（game.gd），继续游戏后接着显示
	if g.banner_t > 0.0 and not g.panel.visible and g.state != Game.S.SHOW and g.state != Game.S.DEAD and g.state != Game.S.PAUSE and g.state != Game.S.INTRO and g.state != Game.S.WIN and (not horde_band or g.vfx.banner_prio >= 3) and not g.boss_intro.active() and not (g.ult != null and g.ult.cutin_holds_banner()) and not (g.elite_moment != null and g.elite_moment.on(g) and g.elite_moment.banner_busy()):   # 精英化演出的遮罩只有 86%，横幅会透出来；Boss 登场名片在场时横幅让位（只是不画，计时照走）
		var a: float = clamp(g.banner_t, 0.0, 1.0)
		var by := banner_y(vs) if not horde_band else vs.y * 0.3 + 70.0   # 大群横幅在场时 Boss 横幅让到它下面
		# 入场动效（docs/62 §3.10）：从这一条第一次真正画出来起算（面板挡住期间横幅计时暂停，关掉后才「到达」）
		if g.vfx.banner_serial != _b_serial:
			_b_serial = g.vfx.banner_serial
			_b_t0 = UM.now()
		var et: float = 99.0 if UM.skip_all() else UM.now() - _b_t0
		if UI.Loc.on():
			_banner_loc(vs, by, a, et, horde_band)
		elif g.vfx.banner_small:
			# 同一句第二次起（反复放的技能名）：窄暗带 + 小字，不压满屏宽（EA 1.1 后期降噪）；只做 T1 淡入，不收字距
			a *= clampf(et / UM.T1, 0.0, 1.0)
			UI.fade_band(g.hud, Rect2(vs.x * 0.36, by - 22, vs.x * 0.28, 30), Color(0.03, 0.035, 0.045, 0.7 * a), 60.0)
			UI.text(g.hud, g.font, Vector2(0, by - 2), g.banner, 15, Color(1, 1, 1, 0.85 * a), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
		else:
			# 两端渐隐的暗带 + 上下从中间向两边淡出的细线（原作提示横幅）。
			# 字距收拢：暗带与细线从中线向两侧展开（T2）；文字以宽字距、半透明出现，字距收拢到正常并变实（T3）；退场只淡出
			var kb := 1.0
			var kt := 1.0
			if UM.rm():
				a *= clampf(et / UM.T1, 0.0, 1.0)
			else:
				kb = UM.out_cubic(et / UM.T2)
				kt = UM.out_cubic(et / UM.T3)
			var bw: float = vs.x * (0.46 if _console_lift(vs) > 0.0 else 0.76) * kb   # 指挥台：暗带收窄到 46%，不再横跨整屏
			if bw >= 4.0:
				UI.fade_band(g.hud, Rect2(vs.x / 2.0 - bw / 2.0, by - 30, bw, 46), Color(0.03, 0.035, 0.045, (0.6 if _console_lift(vs) > 0.0 else 0.84) * a), minf(160.0, bw / 2.0))
			for yy in ([by - 30.0, by + 16.0] if bw >= 4.0 else []):
				var hw: float = vs.x * (0.2 if _console_lift(vs) > 0.0 else 0.34) * kb
				UI.hairline(g.hud, Vector2(vs.x / 2.0, yy), Vector2(vs.x / 2.0 - hw, yy), Color(1, 1, 1), 0.4 * a, 0.0)
				UI.hairline(g.hud, Vector2(vs.x / 2.0, yy), Vector2(vs.x / 2.0 + hw, yy), Color(1, 1, 1), 0.4 * a, 0.0)
			if kt >= 1.0:
				UI.text(g.hud, g.font, Vector2(0, by), g.banner, 21, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
			else:
				_spaced_text(vs, by, g.banner, 21, Color(1, 1, 1, a * lerpf(0.35, 1.0, kt)), 1.0 - kt)


## 外文横幅（docs/276 §16.7）：译文常比中文长一倍，暗带照译文宽放宽；还放不下先缩一点字，再折成两行往上长（上面有大群横幅时往下长）。
## 动效、暗带和细线同上面的中文画法
func _banner_loc(vs: Vector2, by: float, a: float, et: float, horde_band: bool) -> void:
	var small: bool = g.vfx.banner_small
	var room: float = _free_w(vs, by - 58.0, by + 16.0)
	var f: Dictionary = UI.fit_rows(g.font, g.banner, 15 if small else 21, room, 2)
	var dy: float = (f.lines.size() - 1) * float(f.lh)
	var y0: float = by if horde_band else by - dy
	if small:
		a *= clampf(et / UM.T1, 0.0, 1.0)
		var sw: float = maxf(vs.x * 0.28, f.w + 132.0)
		UI.fade_band(g.hud, Rect2(vs.x / 2.0 - sw / 2.0, y0 - 22, sw, 30 + dy), Color(0.03, 0.035, 0.045, 0.7 * a), 60.0)
		UI.draw_rows(g.hud, g.font, Vector2(0, y0 - 2), f, Color(1, 1, 1, 0.85 * a), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
		return
	var kb := 1.0
	var kt := 1.0
	if UM.rm():
		a *= clampf(et / UM.T1, 0.0, 1.0)
	else:
		kb = UM.out_cubic(et / UM.T2)
		kt = UM.out_cubic(et / UM.T3)
	var lift: bool = _console_lift(vs) > 0.0
	var bw: float = maxf(vs.x * (0.46 if lift else 0.76), f.w + 120.0) * kb
	if bw >= 4.0:
		UI.fade_band(g.hud, Rect2(vs.x / 2.0 - bw / 2.0, y0 - 30, bw, 46 + dy), Color(0.03, 0.035, 0.045, (0.6 if lift else 0.84) * a), minf(clampf((bw - f.w * kb) / 2.0 - 6.0, 50.0, 160.0), bw / 2.0))
		for yy in [y0 - 30.0, y0 + 16.0 + dy]:
			var hw: float = maxf(vs.x * (0.2 if lift else 0.34), f.w / 2.0) * kb
			UI.hairline(g.hud, Vector2(vs.x / 2.0, yy), Vector2(vs.x / 2.0 - hw, yy), Color(1, 1, 1), 0.4 * a, 0.0)
			UI.hairline(g.hud, Vector2(vs.x / 2.0, yy), Vector2(vs.x / 2.0 + hw, yy), Color(1, 1, 1), 0.4 * a, 0.0)
	if kt >= 1.0:
		UI.draw_rows(g.hud, g.font, Vector2(0, y0), f, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
		return
	for i in f.lines.size():   # 入场：字距收拢（同 _spaced_text，最宽不超过两边按键之间的空地）
		var ln: String = f.lines[i]
		var w0: float = g.font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size).x
		var gap: float = 0.0 if ln.length() < 2 else minf(float(f.size), maxf(0.0, (room - w0) / (ln.length() - 1))) * (1.0 - kt)
		var x: float = vs.x / 2.0 - (w0 + gap * (ln.length() - 1)) / 2.0
		for ch in ln:
			var p := Vector2(roundf(x), y0 + i * float(f.lh))
			var col := Color(1, 1, 1, a * lerpf(0.35, 1.0, kt))
			g.hud.draw_string_outline(g.font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, 3, Color(0, 0, 0, col.a * 0.8))
			g.hud.draw_string(g.font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, col)
			x += g.font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size).x + gap


## 屏幕正中、y0–y1 这一段能用多宽（外文横幅、开局提示用）：桌面 70% 屏宽；触屏两边让开落在这个高度的按键（玩家挪过的也算）
func _free_w(vs: Vector2, y0: float, y1: float) -> float:
	var half: float = vs.x * 0.35
	if g.touch.active:
		var cx: float = vs.x / 2.0
		for r in g.touch.btn_rects.map(func(q): return q[0]) + [g.touch.atk_rect, g.touch.ult_rect]:
			if r.has_area() and r.end.y > y0 and r.position.y < y1 and not (r.position.x < cx and r.end.x > cx):
				half = minf(half, maxf(r.position.x - cx, cx - r.end.x) - 10.0)
	return maxf(half, 180.0) * 2.0


## 横幅文字按字距展开画（k = 1 时每个字间多出约一个字宽，最宽不超过屏宽 90%），居中
func _spaced_text(vs: Vector2, y: float, s: String, size: int, col: Color, k: float) -> void:
	s = UI.Loc.s(s)   # 本地化（docs/276 §10）：逐字画之前整串查表
	var ws: Array = []
	var w0 := 0.0
	for ch in s:
		var cw: float = g.font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(size)).x
		ws.append(cw)
		w0 += cw
	var n := s.length()
	var gap: float = 0.0 if n < 2 else minf(float(size) * 1.1, maxf(0.0, (vs.x * 0.9 - w0) / (n - 1))) * k
	var x: float = roundf(vs.x / 2.0 - (w0 + gap * (n - 1)) / 2.0)
	for i in n:
		UI.text(g.hud, g.font, Vector2(roundf(x), y), s[i], size, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		x += float(ws[i]) + gap


## Boss 战期间的次要横幅改成左侧小字通知（vfx.notices）：横幅暗带下方、左对齐一行一条，4 秒淡出
func draw_notices(vs: Vector2) -> void:
	if g.state != Game.S.PLAY or g.vfx.notices.is_empty():
		return
	var y: float = lane_y(vs) + 14.0   # 横幅暗带下方，不和它叠
	if g.ult != null and h.ult.link_tag_on():
		y += LINK_TAG_H   # 连携 / 羁绊提示占着事件槽：小字排在它下面
	var nx: float = float(Cfg.hud_ins()[0])   # 触屏让开左侧刘海 / 灵动岛（11-13 iPhone 17 横屏「维什戴尔 晋升至精英二」开头被岛挡住）
	var x0: float = 16.0 + nx   # 外文这一列的左缘和条宽上限
	var room: float = vs.x * 0.4
	if UI.Loc.on() and g.touch.active:   # 触屏左缘竖排着倍速 / 暂停 / 属性三块牌：外文小字折行后往下长，会叠在牌上的字上，整列让到牌的右边（docs/276 §16.7）
		for q in h.v2.plates(vs).values():
			if q is Rect2 and q.position.x < vs.x * 0.3 and q.end.y > y - 15.0:
				x0 = maxf(x0, q.end.x + 6.0)
				room = minf(vs.x * 0.4, vs.x * 0.45 - x0)
	for n in g.vfx.notices:
		var a: float = clampf(n.t / 0.6, 0.0, 1.0) * clampf((g.vfx.NOTICE_LIFE - n.t) / 0.2, 0.0, 1.0)
		if UI.Loc.on():   # 外文：条宽照译文量，超过 40% 屏宽先缩一点字、再折行（docs/276 §16.7）
			var f: Dictionary = UI.fit_rows(g.font, n.text, 13, room - 22.0, 3)
			var h1: float = 22.0 + (f.lines.size() - 1) * float(f.lh)
			g.hud.draw_rect(Rect2(x0, y - 15, f.w + 22.0, h1), Color(0.03, 0.035, 0.045, 0.7 * a))
			g.hud.draw_rect(Rect2(x0, y - 15, 3, h1), Color(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, a))
			UI.draw_rows(g.hud, g.font, Vector2(x0 + 10.0, y + 1), f, Color(1, 1, 1, 0.9 * a))
			y += h1 + 4.0
			continue
		var tw: float = minf(g.font.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13)).x + 22.0, vs.x * 0.4)
		g.hud.draw_rect(Rect2(16 + nx, y - 15, tw, 22), Color(0.03, 0.035, 0.045, 0.7 * a))
		g.hud.draw_rect(Rect2(16 + nx, y - 15, 3, 22), Color(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, a))
		UI.text_fit(g.hud, g.font, Vector2(26 + nx, y + 1), n.text, 13, Color(1, 1, 1, 0.9 * a), tw - 14.0)
		y += 26.0


## 左侧事件槽（docs/221 H3）：连携 / 羁绊提示与左侧小字通知共用的一列，从状态标签（最多 2 行）和横幅暗带的下面排起，
## 不再叠到标签上。返回槽顶 y
const LINK_TAG_H := 66.0   # 连携提示占的高度（头像 26 半径 + 上下边）
func lane_y(vs: Vector2) -> float:
	return maxf(banner_y_top(vs) + 30.0, h.bars.status_bottom + 12.0)


## 横幅高度：默认屏幕 24% 处；有 Boss 血条时从血条块底部往下让（docs/38：横幅高度从 Boss 块实际底部 +16 起算）
func banner_y(vs: Vector2) -> float:
	if _console_lift(vs) > 0.0:
		return vs.y - _console_lift(vs) - 120.0   # 指挥台（docs/222 §20）：横幅在台子上方，玩家视线所在；让开开局提示（台子上方 60–100）
	return banner_y_top(vs)


## 原来的横幅高度（屏幕 24% / Boss 血条下）：左侧通知槽按它排
func banner_y_top(vs: Vector2) -> float:
	return maxf(vs.y * 0.24, h.bars.boss_bottom + 16.0 + 30.0) if h.bars.boss_bottom > 0.0 else vs.y * 0.24


## 指挥台（docs/222 §18）占着底部中央时，开局提示往上让出整台高度
func _console_lift(vs: Vector2) -> float:
	return h.v3.lift(vs) if h.v3 != null and h.v3.on() else 0.0


## 屏外指示的底边让出多高。收拾开着时从队长头像上的等级牌算起：它比指挥台的上沿还高出一截，箭头和「×N」会压在「LV」上
func _ptr_lift(vs: Vector2) -> float:
	if _pass_on:
		return _pass_lift
	var l: float = _console_lift(vs)
	if _tidy and l > 0.0 and not h.v3._hov.is_empty():
		l = maxf(l, vs.y - (h.v3._hov[0][0] as Rect2).position.y + 3.0)
	return l


## 开局操作提示的底：同横幅的渐隐暗带。雪地上浅色字没有底就看不清（12-29）
func _hint_band(vs: Vector2, tw: float, r: Rect2, a: float) -> void:
	var bw: float = tw + 120.0
	UI.fade_band(g.hud, Rect2((vs.x - bw) / 2.0, r.position.y, bw, r.size.y), Color(0.03, 0.035, 0.045, 0.62 * a), 60.0)


## 开局提示：先移动，再提醒 Tab 属性面板；首次升级后再提醒一次
func draw_open_hints(vs: Vector2) -> void:
	# 开局提示：先移动，再提醒 Tab 属性面板；首次升级后再提醒一次
	if g.quality_note_t > 0.0 and g.state == Game.S.PLAY:   # 画质自动降档提示（game._quality_probe）
		UI.text(g.hud, g.font, Vector2(0, 104), g.quality_note, 15, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, clampf(g.quality_note_t / 0.5, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
	# 指挥圆盘 / 终结技瞄准 v2 开着时底部是它们自己的说明板，开局提示让开（10-24 / 11-01 叠字）
	var quiet: bool = g.wheel.is_open or (g.ult != null and g.ult.phase == "aim" and g.ult.aim_v2)
	if g.state == Game.S.PLAY and not quiet:
		if g.t < 6.0:
			# 普攻永远自动；按住瞄准改方向（10-31 取消手动普攻）
			var ohint: String = "拖动摇杆移动 · 攻击自动 · 拖动瞄准键改方向" if (g.touch.active and Cfg.stick_fixed) else ("按住右半屏拖动移动 · 攻击自动 · 拖动瞄准键改方向" if preload("res://scripts/touch_layout.gd").cluster_left(Cfg.touch_layout) else "按住左半屏拖动移动 · 攻击自动 · 拖动瞄准键改方向") if g.touch.active else Pad.hint("%s 移动 · 攻击自动 · 按住%s朝光标瞄准" % [PlayKeys.move_text(), PlayKeys.primary("aim", false, true)], "左摇杆移动 · 攻击自动 · 右摇杆瞄准")
			var oa: float = clampf((6.0 - g.t) / 0.4, 0.0, 1.0)   # 收尾淡出，不突然消失
			if UI.Loc.on():   # 外文：两边让开按键，放不下折两行往上长
				var oy: float = vs.y - 60 - _console_lift(vs)
				var of: Dictionary = UI.fit_rows(g.font, ohint, 16, _free_w(vs, oy - 40.0, oy + 6.0), 2)
				var oh: float = (of.lines.size() - 1) * float(of.lh)
				_hint_band(vs, float(of.w), Rect2(0, oy - oh - 21.0, 0, 30.0 + oh), oa)
				UI.draw_rows(g.hud, g.font, Vector2(0, oy - oh), of, Color(0.88, 0.95, 0.97, 0.95 * oa), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
			else:
				var hy: float = vs.y - 60 - _console_lift(vs)
				_hint_band(vs, g.font.get_string_size(ohint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, Rect2(0, hy - 21.0, 0, 30.0), oa)
				UI.text(g.hud, g.font, Vector2(0, hy), ohint, 16, Color(0.88, 0.95, 0.97, 0.95 * oa), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 3)
		elif (g.t < 16.0 and not g.tab_used) or g.tab_hint > 0.0:
			var ha := clampf(minf(g.t - 6.0, 16.0 - g.t) / 0.5, 0.0, 1.0) if g.tab_hint <= 0.0 else clampf(g.tab_hint / 0.5, 0.0, 1.0)
			var pulse := 0.5 + 0.5 * sin(g.t * 5.0)
			var cx := vs.x / 2.0
			var y := vs.y - 78.0 - _console_lift(vs)
			var hw := 150.0   # 半宽；外文按译文加宽
			# 触屏没有 Tab：写成点右侧「属性」按钮（按钮本身也跟着呼吸，见 touch.draw_hud）
			var tkey: String = UI.Loc.s("点「属性」") if g.touch.active else PlayKeys.cur("stats")   # keycap 不查译文
			if UI.Loc.on():
				hw = maxf(hw, (UI.cwidth(g.font, tkey, 12) + g.font.get_string_size(UI.Loc.s("查看队长与编队的属性"), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(15)).x + 56.0) / 2.0)
			var box := Rect2(cx - hw, y - 22, hw * 2.0, 40)
			g.hud.draw_rect(box, Color(0.03, 0.035, 0.045, 0.82 * ha))
			g.hud.draw_rect(box, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, (0.3 + 0.5 * pulse) * ha), false, 1.0)
			var tkw: float = UI.keycap(g.hud, g.font, Vector2(cx - hw + 16.0, y - 12), tkey, Color(1, 1, 1, ha), 12)
			UI.text(g.hud, g.font, Vector2(cx - hw + 16.0 + tkw + 12.0, y + 4), "查看队长与编队的属性", 15, Color(0.85, 0.95, 0.95, ha))


func draw_dash_hint(vs: Vector2) -> void:
	if g.state != Game.S.PLAY or g.touch.active or Pad.touch_ui() or g.demo_op != "":   # 触屏有自己的冲刺 / 瞄准键（touch.gd），不画键盘按键牌（docs/216 D5）
		return
	var ready: bool = g.dash_ready()
	h.batch_begin()   # 色块一批、字最后（性能 9/30）
	# 暗底 + 按键牌 + 「冲刺」，底边一道青色冷却条（满 = 可冲）
	# 冲刺牌左边一枚瞄准牌：普攻自动，按住改朝指向（键鼠 按住左键，手柄 右摇杆）
	var acap: String = PlayKeys.cur("aim", "瞄准键")
	var akw := UI.cwidth(g.font, acap, 11) + 12.0
	var aw := 8.0 + akw + 8.0 + 28.0 + 12.0
	var ar := Rect2(Vector2(vs.x / 2.0 - aw - 70.0 - 8.0, vs.y - 44), Vector2(aw, 28))
	h._hb.rect(ar, Color(0.03, 0.035, 0.045, 0.74))
	UI.keycap(g.hud, g.font, ar.position + Vector2(8, 5), acap, Color(1.0, 0.75, 0.45), 11)
	UI.text(g.hud, g.font, ar.position + Vector2(16 + akw, 19), "瞄准", 13, UI.TEXT)
	var cap_s: String = PlayKeys.cur("dash", "冲刺键")
	var kw := UI.cwidth(g.font, cap_s, 11) + 12.0
	var w := 8.0 + kw + 8.0 + 28.0 + 12.0
	var r := Rect2(Vector2(vs.x / 2.0 - w / 2.0, vs.y - 44), Vector2(w, 28))
	h._hb.rect(r, Color(0.03, 0.035, 0.045, 0.74))
	var k: float = g.dash_frac()
	UI.keycap(g.hud, g.font, r.position + Vector2(8, 5), cap_s, UI.CYAN if ready else UI.SUB, 11)
	UI.text(g.hud, g.font, r.position + Vector2(16 + kw, 19), "冲刺" if g.dash_max() <= 1 else "冲刺×%d" % g.dash_left(), 13, UI.TEXT if ready else UI.SUB)
	h._hb.rect(Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(r.size.x * k, 2)), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.95 if ready else 0.5))
	h.batch_end()
	if not g.dash_used and g.t < 25.0:
		var a: float = 0.6 + 0.4 * sin(g.t * 4.0)
		var sp: Vector2 = g.hud_ct() * (g.ppos + Vector2(0, -92))
		_key_hint(sp - Vector2(36, 0), "按", PlayKeys.cur("dash", "冲刺键"), "冲刺（无敌）", 15, Color(0.85, 1.0, 1.0, a))


## 缩圈：主控在安全区外时的方向提示（EA 1.1，玩法系统的缩圈改动配套；「身处黑潮」大字和紫色边缘光在状态栏那段）。
## 主控身边朝安全区圆心方向画三道逐个亮起的人字纹 + 大箭头，主控脚下写掉血倒计时。
## 前 ZONE_GRACE 秒不掉血（琥珀色，倒计时「x.x 秒后开始掉血」），之后洋红色「安全区外 · 持续掉血」。
## 数据：黑潮缩圈机制（mech_tide_zone，docs/364）的 zone_out_t（本次出圈秒数，圈内 / 庇护所为 0）、ZONE_GRACE 与 zone_dir()（指向安全区圆心），玩法系统 d941889

func draw_zone_hint(vs: Vector2) -> void:
	var mz = g.mech("tide_zone")
	if g.state != Game.S.PLAY or g.demo_op != "" or g.zone_state == 0 or mz == null:
		return
	var out_t: float = mz.zone_out_t
	if out_t <= 0.0:
		return
	var dir: Vector2 = g.combat.zone_dir()
	if dir == Vector2.ZERO:
		return
	var hurting: bool = out_t >= mz.ZONE_GRACE
	var col: Color = UI.RED if hurting else UI.GOLD
	var pulse: float = 0.5 + 0.5 * sin(g.t * (9.0 if hurting else 5.0))
	var ct := g.hud_ct()
	var sp: Vector2 = ct * (g.ppos + Vector2(0, -24))
	# 人字纹：从主控往外三道，依次点亮
	var side: Vector2 = dir.orthogonal()
	for q in 3:
		var d0: float = 58.0 + q * 18.0
		var lit: float = clampf(1.0 - absf(fmod(g.t * 3.0, 3.0) - q), 0.25, 1.0)
		var tip: Vector2 = sp + dir * (d0 + 8.0)
		var c2 := Color(col.r, col.g, col.b, 0.9 * lit)
		g.hud.draw_polyline(PackedVector2Array([tip - dir * 9.0 + side * 9.0, tip, tip - dir * 9.0 - side * 9.0]), Color(0, 0, 0, 0.6 * lit), 5.0)
		g.hud.draw_polyline(PackedVector2Array([tip - dir * 9.0 + side * 9.0, tip, tip - dir * 9.0 - side * 9.0]), c2, 3.0)
	# 大箭头
	var ap: Vector2 = sp + dir * (120.0 + 6.0 * pulse)
	var head := PackedVector2Array([ap + dir * 28.0, ap - dir * 4.0 + side * 20.0, ap - dir * 4.0 - side * 20.0])
	g.hud.draw_colored_polygon(PackedVector2Array([ap + dir * 32.0, ap - dir * 7.0 + side * 24.0, ap - dir * 7.0 - side * 24.0]), Color(0, 0, 0, 0.6))
	g.hud.draw_colored_polygon(head, Color(col.r, col.g, col.b, 0.75 + 0.25 * pulse))
	g.hud.draw_line(ap - dir * 4.0, ap - dir * 26.0, Color(col.r, col.g, col.b, 0.8), 7.0)
	# 文字：主控下方（不跟箭头转，免得倒着读）
	var tp: Vector2 = ct * (g.ppos + Vector2(0, 30))
	var line2: String = ("%.1f 秒后开始掉血" % maxf(0.0, mz.ZONE_GRACE - out_t)) if not hurting else "安全区外 · 持续掉血"
	var zw: float = 420.0 if UI.Loc.on() else 240.0   # 外文长：照中心放宽
	UI.text(g.hud, g.font, tp - Vector2(zw / 2.0, 0), line2, 15, Color(col.r, col.g, col.b, 0.95), HORIZONTAL_ALIGNMENT_CENTER, zw, 4)


## 指挥模式（docs/114）：屏幕外的队友在屏幕边缘画方向标记（小头像 + 职业色外圈 + 方向箭头）；非触屏时右下编队区上方显示当前模式与按键
const CMD_COLS := [UI.CYAN, UI.GOLD, UI.GREEN]   # 随行 / 突击 / 归队

func draw_command(vs: Vector2, ct: Transform2D) -> void:
	if not g.hud_live() or not g.squad.cmd_on():
		return
	var st: int = g.squad.stance
	var col: Color = CMD_COLS[st]
	var hs: int = h.allyhp.style()   # 队友血条原型（docs/114 §19）：1–3 时屏外头像外圈画血量 / 复活弧，挤在一起的标记错开
	# 标记框：避开顶栏（生命 / 击杀 / 藏品）与底部提示，标记沿「屏幕中心 → 队友」的射线贴到框边
	# 指挥台开着时底边让到台子以上（12-29：队友在下方时头像圈正压着队长头像和血量）
	var box := Rect2(Vector2(56, 128), vs - Vector2(112, 128 + maxf(64.0, _ptr_lift(vs) + 44.0 if _tidy else 0.0)))
	var c: Vector2 = box.get_center()
	var offs: Array = []
	var edges: Array = []
	for o in g.squad.ops:
		if o.is_leader or o.pos == Vector2.INF:
			continue
		var sp: Vector2 = ct * (o.pos + Vector2(0, -24))
		if Rect2(Vector2(8, 8), vs - Vector2(16, 16)).has_point(sp):
			if hs == 2:
				h.allyhp.overhead(o, ct)
			else:
				_draw_op_hp(o, ct, st)
			continue
		var d := (sp - c).normalized()
		offs.append([o, d])
		edges.append(c + d * minf(absf(box.size.x / 2.0 / maxf(absf(d.x), 0.01)), absf(box.size.y / 2.0 / maxf(absf(d.y), 0.01))))
	if _tidy:
		for k in edges.size():
			edges[k] = _tidy_place(vs, [offs[k][0].id], edges[k], 56.0, 30.0, 34.0, 34.0)
	elif hs >= 1:
		edges = h.allyhp.spread(edges, box)
	for k in offs.size():
		var o = offs[k][0]
		var d: Vector2 = offs[k][1]
		var edge: Vector2 = edges[k]
		var oc: Color = Character.CLASS_COL.get(o.cls, UI.CYAN)   # 外圈 / 箭头 = 职业色（同图鉴、选人）
		if o.cmd_down > 0.0:
			oc = Color(0.5, 0.52, 0.55)   # 倒地：灰圈（docs/114 §7）
		elif h.allyhp.low(o):
			oc = oc.lerp(UI.RED, 0.55 + 0.45 * h.allyhp.pulse())   # 残血：外圈 / 箭头红色慢闪（docs/114 §21）
		g.hud.draw_circle(edge, 20.0, Color(0.03, 0.05, 0.07, 0.9))
		var pt: Dictionary = o.portrait()   # 编队卡同一份头像帧条（待机帧），裁出头部
		var tx: Texture2D = g.tex.get(pt.tex)
		if tx != null:
			var src: Rect2 = _head_src(pt.tex, tx, int(pt.frames))
			g.hud.draw_texture_rect_region(tx, Rect2(edge - Vector2(15, 15), Vector2(30, 30)), src)
		else:
			UI.text(g.hud, g.font, edge + Vector2(-20, 6), o.cls.left(1), 15, oc, HORIZONTAL_ALIGNMENT_CENTER, 40)
		g.hud.draw_arc(edge, 20.0, 0.0, TAU, 28, oc, 3.0)
		var ao: float = 6.0 if hs >= 1 else 0.0   # 原型：外圈换成血量弧，箭头往外挪
		if hs < 1:
			g.hud.draw_arc(edge, 23.5, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.5), 1.0)
		var tip: Vector2 = edge + d * (33.0 + ao)
		var base: Vector2 = edge + d * (24.0 + ao)
		var sd := d.orthogonal() * 7.0
		g.hud.draw_colored_polygon(PackedVector2Array([tip, base + sd, base - sd]), oc)
		if hs >= 1 and g.squad.hp_on():
			h.allyhp.edge_ring(o, edge)
	if g.touch.active or h.v2.on():
		return   # 触屏：模式写在「指挥」键上（touch.gd）；编辑式：写在编队块的四格里（hud_v2.squad）
	var y: float = h.squad.squad_top(vs) - 38.0
	var key: String = PlayKeys.cur("command")
	var x: float = vs.x - 16.0
	var kw: float = g.font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	UI.keycap(g.hud, g.font, Vector2(x - kw, y), key, UI.SUB, 11)
	var v2: bool = g.squad.Tactics.on()   # 指挥 v2：「移动」升级为「部署」，部署时不再写「突击」（docs/209 §1.6）
	var lab: String = ("指挥 · 部署" if v2 and g.squad.order_kind == "point" else "指挥 · " + g.squad.STANCE_NAMES[st] + ({"point": " · 移动", "clear": " · 肃清", "focus": " · 集火"}.get(g.squad.order_kind, ""))) + ((" · " + g.squad.PRIO_SHORT[g.squad.priority]) if g.squad.priority != g.squad.default_priority() else "")   # 优先级非缺省时跟在后面（圆盘选的，docs/114 §13 / §15）
	UI.text(g.hud, g.font, Vector2(x - kw - 228.0, y + 14.0), lab, 14, col, HORIZONTAL_ALIGNMENT_RIGHT, 220)
	# 突击耐力条（全队共用）：标签下方右对齐；突击中金色、耗尽冷却灰色，细刻度 = 可再次突击的线（command/min_start）
	draw_stamina_bar(Rect2(Vector2(x - 180.0, y + 21.0), Vector2(180.0, 7.0)))


## 队友小血条（docs/114 §7，command/hp 开时）：突击中、受伤后 3 秒、倒地时显示在头顶；倒地时灰条 = 复活倒计时
func _draw_op_hp(o, ct: Transform2D, st: int) -> void:
	var lw: bool = h.allyhp.low(o)
	if not g.squad.hp_on() or not (st == 1 or o.cmd_show > 0.0 or o.cmd_down > 0.0 or lw):
		return
	var c: Vector2 = ct * (o.pos + Vector2(0, -62))
	var r := Rect2(c - Vector2(16, 0), Vector2(32, 4))
	g.hud.draw_rect(r.grow(1.0), Color(0.02, 0.03, 0.04, 0.85))
	if o.cmd_down > 0.0:
		var k: float = 1.0 - clampf(o.cmd_down / maxf(0.1, Bal.v("command/revive_secs", 25.0)), 0.0, 1.0)
		g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Color(0.55, 0.57, 0.6))
		return
	h.allyhp.draw_living_overhead(r, clampf(o.cmd_hp, 0.0, 1.0), lw)


func draw_stamina_bar(r: Rect2) -> void:
	var sq = g.squad
	if not sq.stamina_on():
		return
	var fc: Color = UI.GOLD if sq.stance == sq.ROAM else (Color(0.5, 0.52, 0.55) if sq.exhausted else UI.CYAN)
	g.hud.draw_rect(r.grow(1.0), Color(0.02, 0.03, 0.04, 0.8))
	g.hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(sq.stamina, 0.0, 1.0), r.size.y)), fc)
	var mx: float = r.position.x + r.size.x * Bal.v("command/min_start", 0.3)
	g.hud.draw_line(Vector2(mx, r.position.y - 2.0), Vector2(mx, r.end.y + 2.0), Color(1, 1, 1, 0.55), 1.0)
	UI.text(g.hud, g.font, Vector2(r.position.x - 72.0, r.end.y + 2.0), "作战时限", 10, UI.SUB, HORIZONTAL_ALIGNMENT_RIGHT, 66)   # 玩家可见名（10-22 定，内部仍叫耐力 stamina）



## 头像帧条第 0 帧里头部的方框（帧条像素）：第一行不透明像素往下取约 26 美术像素见方，横向按这几行的不透明范围居中。
## 按贴图名缓存，每名干员只扫一次
var _head_cache := {}

func _head_src(tn: String, tx: Texture2D, frames: int) -> Rect2:
	if _head_cache.has(tn):
		return _head_cache[tn]
	var fw: int = int(tx.get_width() / maxi(1, frames))
	var fh: int = tx.get_height()
	var side: float = minf(minf(float(fw), float(fh)), 26.0 * A.hires_of(tx))
	var r := Rect2((fw - side) / 2.0, 0.0, side, side)
	var img: Image = tx.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var y0 := -1
		for y in fh:
			for x in fw:
				if img.get_pixel(x, y).a > 0.5:
					y0 = y
					break
			if y0 >= 0:
				break
		if y0 >= 0:
			var x0 := fw
			var x1 := -1
			for y in range(y0, mini(fh, y0 + int(side))):
				for x in fw:
					if img.get_pixel(x, y).a > 0.5:
						x0 = mini(x0, x)
						x1 = maxi(x1, x)
			var cx: float = (x0 + x1) / 2.0 if x1 >= x0 else fw / 2.0
			r = Rect2(clampf(cx - side / 2.0, 0.0, fw - side), clampf(y0 - A.hires_of(tx), 0.0, fh - side), side, side)
	_head_cache[tn] = r
	return r

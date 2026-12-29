extends "res://scripts/core/theme_mechanic.gd"
## 萨米主题 · 结局四「时光之沙」双王场地的地面层（docs/393 §13.6；地面贴图 11-25 用户认可 B2 方向，tools/sami_sand_bake.py 烘出）。
## 黄沙幻境（结局四的特殊战斗，docs/410 §2.3，mech_lines）也借这套：沙子盖过来 4 秒、停在一幕的样子，打完再往西退 4 秒；风向跟着它换。
## 只画画面、不改模拟、不取随机数（时钟用本地帧时间，不读 g.t：Boss 测试台里 g.t 是冻结的）。
## 哈兰 / 路加任一在场就生效：
##   进场：沙地自西向东 4 秒盖过原来的雪地（风沙前沿带一层更密的沙条），环境色冷灰蓝 → 暖米黄；
##   一幕：黄昏暖色，风 1 档（风沙条 6 条 / 屏，慢）；
##   二幕：两色光——按两王连线把地面分成两半，哈兰那半微红、路加那半微金（随两王移动慢慢转）；风 2 档 12 条 / 屏，约 7 秒一阵横扫；
##   三幕：地面压暗到 85%，场外的沙尘暴往圈边收、更暗更密；风 3 档 18 条 / 屏；
##   一王倒下：风停、沙粒悬停 1.2 秒，地面褪掉倒下那位的颜色；
##   决胜：只剩胜者的颜色（哈兰 → 红褐，路加 → 金，沙粒逆着风向往回飘 −0.4）；
##   两王都倒：回到进场的米黄，风停、沙粒慢慢落下。
## 可读性红线（§13.6）：只压地面层（弹、预警、单位不受影响），地面亮度变化 ≤15%；风沙画在地面层、全在弹幕之下。
## --sanddemo=khan|lion（调试，录像 / 截图用）：不看两王真实状态，按本地时钟走一遍 进场 → 一幕 10 秒 → 二幕 18 秒 → 三幕 26 秒 → 倒下 + 决胜 36 秒 → 两王都倒（胜者 = 参数）。
## 地面贴图画在 draw_floor（地砖之后、终结技地面层 / 干员地面特效 / 溟痕之前），风沙条与沙粒同层画在贴图之上。
## 场外（用户 12-28：沙漠外面不该还是暴风雪）：沙尘暴归 mech/sandstorm.gd，盖住雪墙、飘雪和雪原氛围（云影、提白、贴地吹雪、近景雪片）。
## 队长在沙尘暴里身上积的沙归 mech/sand_bind.gd（规则仍是 mech_cold 的寒冷 / 冻结）。
## 进场那 4 秒跟着同一道前沿换：雪照旧画在底下，沙地按前沿再盖一遍，沙尘暴压在上面；单位之上的雪按前沿往东退。

const Game = preload("res://scripts/game.gd")
const TT = preload("res://scripts/core/theme_text.gd")
const ZoneDraw = preload("res://scripts/render/world_zone_draw.gd")
const Storm = preload("res://themes/sami/mech/sandstorm.gd")
const Bind = preload("res://themes/sami/mech/sand_bind.gd")
const TEX := "res://art/world/sami/sand_arena.png"
const TILE := "res://art/world/sami/sand_tile.png"   # 黄沙幻境铺满整张图：四边无缝、没有道具（tools/sami_sand_tile.py）；单幅镜像接会左右对称
const KINGS := ["khan", "lion"]
const ARENA_R := 520.0
const CELL := 160.0                       # 顶点网格（世界像素）：贴图 2080 × 1280 = 13 × 8 格，镜像缝对齐格线
const INTRO := 4.0
const CLEAR_R := 1700.0                   # 清大景物的半径：场地 520 + 队长在场边时的半屏视野
const STREAKS := [6, 12, 18]              # 风沙条 / 屏（一幕 / 二幕 / 三幕）
const GRAINS := [40, 70, 110]
const WIND := [36.0, 58.0, 84.0]          # 世界像素 / 秒，自西向东
const K_COL := Color(1.0, 0.86, 0.82)     # 哈兰那半（微红）
const L_COL := Color(1.0, 0.96, 0.80)     # 路加那半（微金）
const T_IN := Color(0.84, 0.9, 1.0)       # 进场起点：冷灰蓝（接雪地）
const T_WARM := Color(1.0, 0.97, 0.92)    # 黄昏暖色（贴图本身已是沙色，这里只轻压一点蓝）
const T_DARK := Color(0.90, 0.86, 0.80)    # 三幕：亮度压到 85%；往暖里偏一点，不然过了冷调色表发灰（12-28）
const T_KHAN := Color(0.97, 0.82, 0.76)   # 决胜 · 哈兰：暗红天、红褐风沙
const T_LION := Color(1.0, 0.93, 0.74)    # 决胜 · 路加：金色天
const STREAK_COL := Color(0.30, 0.22, 0.15)
const DIM_ADD := Color(0.044, 0.064, 0.129)   # 压暗矩形的底色 (0.04, 0.05, 0.08) ÷ 沙地平均色
const WARM := Color(1.08, 1.0, 0.86)      # 萨米整屏的调色表偏冷，沙子过一遍就发灰：先往暖里拉，亮度不变（12-28 场外换沙尘暴时一起补）

var g: Game
var _tex: Texture2D
var _tile: Texture2D
var on := false
var c := Vector2.ZERO                     # 场地中心（贴到 2 世界像素格）
var vt := 0.0                             # 本地时钟（只在局内推进）
var t0 := 0.0                             # 进场那一刻
var done := false                         # 前沿已经扫出画面（或满 4 秒）：以后整片当沙地画，雪那一套不再画
var seen := {}                            # 见过的王：type → id
var phase := 0                            # 0 一幕 / 1 二幕 / 2 三幕 / 3 决胜 / 4 两王都倒
var winner := ""
var fall_t := -99.0                       # 一王倒下那一刻（定格 1.2 秒）
var end_t := -99.0                        # 两王都倒那一刻
var tint := T_IN                          # 当前整体色（平滑跟到目标）
var split := 0.0                          # 二幕两色光强度 0–1
var split_dir := Vector2.RIGHT            # 哈兰 → 路加
var split_mid := Vector2.ZERO
var wind := 0.0                           # 当前风速（平滑）
var drift := 1.0                          # 沙粒速度倍率（定格 0、路加决胜 −0.4）
var dens := 0.0                           # 风沙条 / 沙粒数量（平滑，浮点）
var wall := 0.0                           # 三幕沙暴墙强度
var grains_x := 0.0                       # 沙粒累计位移（逆飘时往回走）
var streak_x := 0.0                       # 风沙条累计位移（风速变了不跳位）
var storm_t := 0.0                        # 沙尘暴里沙团翻卷的时钟：风越大翻得越快，风停就停
var storm: Storm = null                   # 场外的沙尘暴（只画）
var mir := false                          # 这一次是黄沙幻境借用（没有王）
var back_t := -1.0                        # 幻境打完、沙子开始往回退的时刻；-1 = 没在退
var fc := Vector2.ZERO                    # 前沿按哪儿算（进场 = 场地中心；退的时候 = 队长当时的位置）
var wdir := Vector2.RIGHT                 # 风往哪吹（双王场地固定向东）
var bind: Bind = null                     # 队长身上的沙（只画）
var near := false                         # 沙尘暴吹到队长身边了：场外的提示字改口，场外积的寒冷算沙（mech_cold.sandy）
var demo := "?"                           # --sanddemo 的胜者；"" = 不演示


func _init(game) -> void:
	g = game
	id = "sand"
	TT.alias = {}   # 上一局打到过双王的话，场外那两句还是沙尘暴的说法：新一局从风雪说起


## 模拟挂钩：两王一出场就清掉场地附近的大景物（雪地的树 / 冰岩不该立在沙漠里；画面与阻挡一起去掉，无头局一致）。
## 场地冻结后按场地中心再清一次（冻结前先按队长位置清）
var _cleared := Vector2.INF


func on_world_tick(_dt: float) -> void:
	if _cleared != Vector2.INF and not g.zone_frozen:
		return
	var c0: Vector2 = g.zone_next_c if g.zone_frozen else g.ppos
	if c0 == _cleared:
		return
	for e in g.bosses:
		if e != null and not e.dead and KINGS.has(str(e.type)):
			_cleared = c0
			g.map.clear_big_props(c0, CLEAR_R)
			return


func _kings() -> Array:
	var a: Array = []
	for e in g.bosses:
		if e != null and not e.dead and KINGS.has(str(e.type)):
			a.append(e)
	return a


func _lines():
	return g.mech("lines")


## 沙子退干净了：回到没有沙地的样子，以后双王登场照常重新盖过来
func _reset() -> void:
	on = false
	done = false
	mir = false
	near = false
	back_t = -1.0
	wdir = Vector2.RIGHT
	TT.alias = {}


## 每帧在画之前更新一次状态（画面专用，不碰模拟）
func _update(dt: float) -> void:
	var ks := _kings()
	for e in ks:
		seen[str(e.type)] = int(e.id)
	var ln = _lines()
	var mg: bool = ln != null and ln.mirage_on()
	if mir and not ks.is_empty():
		_reset()   # 退沙的时候双王来了：按双王登场重来
	if not on:
		if ks.is_empty() and not mg:
			return
		on = true
		mir = ks.is_empty()
		t0 = vt
		c = (g.zone_next_c if g.zone_frozen else (g.ppos if mir else ks[0].pos)).snapped(Vector2(2, 2))
		fc = c
		wind = WIND[0]
	if mir:
		if mg:
			wdir = ln.wind_dir()
		elif back_t < 0.0:
			back_t = vt
			done = false
			fc = g.ppos.snapped(Vector2(2, 2))
		if back_t >= 0.0 and vt - back_t >= INTRO:
			_reset()
			return
	if g.zone_frozen:
		c = g.zone_next_c.snapped(Vector2(2, 2))
	# 阶段
	var prev := phase
	if demo == "?":
		demo = ""
		for a in _dev_args():
			if a.begins_with("--sanddemo="):
				demo = a.substr(11)
	if demo != "":
		var dt0: float = vt - t0
		phase = 0 if dt0 < 10.0 else (1 if dt0 < 18.0 else (2 if dt0 < 26.0 else (3 if dt0 < 36.0 else 4)))
		if phase == 3 and prev != 3:
			winner = demo
			fall_t = vt
	elif seen.size() >= 2 and ks.size() == 1 and phase < 3:
		phase = 3
		winner = str(ks[0].type)
		fall_t = vt
	elif seen.size() >= 1 and ks.is_empty():
		phase = 4
	elif ks.size() == 2:
		phase = _act(ks)
	if phase != prev and phase == 4:
		end_t = vt
	# 目标
	var intro_k: float = clampf((vt - t0) / INTRO, 0.0, 1.0)
	if not done and back_t < 0.0:
		done = intro_k >= 1.0 or front() - 420.0 > g.world.view_rect(40.0).end.x
	if back_t >= 0.0:
		if near and front() - g.ppos.x < 210.0:   # 幻境退沙退过队长身边：说法改回风雪，身上剩的沙照样是沙，退完为止
			near = false
			TT.alias = {}
	elif not near and front() - g.ppos.x > 210.0:
		near = true
		var cm = g.mech("cold")
		if cm != null:
			cm.ice = cm.cold > 0.0   # 身上已经有冰的先化完，不半路变成沙
		TT.alias = {"zone.out": "zone.out.sand", "zone.status": "zone.status.sand", "tip.cold.title": "cold.word.sand", "tip.cold.text": "tip.cold.text.sand"}
	var tgt: Color = T_WARM
	var w_tgt: float = WIND[mini(phase, 2)]
	var d_tgt := 1.0
	var n_tgt: float = float(STREAKS[mini(phase, 2)])
	var wall_tgt := 0.0
	var split_tgt := 0.0
	var frozen: bool = phase >= 3 and vt - fall_t < 1.2
	match phase:
		1:
			split_tgt = 1.0
			if fposmod(vt - t0, 7.0) < 1.4:
				w_tgt *= 2.2   # 一阵横扫
		2:
			tgt = T_WARM * T_DARK
			wall_tgt = 1.0
		3:
			tgt = (T_KHAN if winner == "khan" else T_LION) * 0.92
			n_tgt = float(STREAKS[2])
			wall_tgt = 0.6
			if winner == "lion":
				d_tgt = -0.4
		4:
			w_tgt = 0.0
			n_tgt = 0.0
	if frozen:
		w_tgt = 0.0
		d_tgt = 0.0
	if intro_k < 1.0:
		tgt = T_IN.lerp(tgt, intro_k)
	tint = tint.lerp(tgt, clampf(dt * 1.2, 0.0, 1.0))
	split = lerpf(split, split_tgt, clampf(dt * 0.8, 0.0, 1.0))
	wall = lerpf(wall, wall_tgt, clampf(dt * 0.6, 0.0, 1.0))
	dens = lerpf(dens, n_tgt, clampf(dt * 0.8, 0.0, 1.0))
	wind = 0.0 if frozen else lerpf(wind, w_tgt, clampf(dt * 1.5, 0.0, 1.0))
	drift = d_tgt if frozen else lerpf(drift, d_tgt, clampf(dt * 1.0, 0.0, 1.0))
	if ks.size() == 2:
		var kh: Dictionary = ks[0] if ks[0].type == "khan" else ks[1]
		var li: Dictionary = ks[1] if ks[0].type == "khan" else ks[0]
		var d: Vector2 = li.pos - kh.pos
		if d.length() > 1.0:
			split_dir = split_dir.slerp(d.normalized(), clampf(dt * 0.7, 0.0, 1.0))
		split_mid = split_mid.lerp((kh.pos + li.pos) * 0.5, clampf(dt * 0.7, 0.0, 1.0)) if split > 0.01 else (kh.pos + li.pos) * 0.5
	grains_x += wind * drift * dt
	var over: bool = phase == 4   # 两王都倒：风停了，场外的沙还慢慢淌、没散完的沙团翻完散掉（不定在半空）
	streak_x += maxf(wind, 5.0 if over else 0.0) * dt
	storm_t += dt * maxf((0.35 + 0.012 * wind) * clampf(wind / 8.0, 0.0, 1.0), 0.35 if over else 0.0)


## 第几幕：双王没有血线（gates 是空的，gates_passed 一直是 0），按两王合计血量分，记在 twin_ctl 里（twin._phase）。只读。
## 12-28 以前读的是 gates_passed，正式局里二幕两色光、三幕压暗和沙暴墙从来没出现过
func _act(ks: Array) -> int:
	var tc = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
	if tc is Dictionary:
		for e in ks:
			if int(tc.get("key", -1)) == int(e.id):
				return clampi(int(tc.get("phase", 0)), 0, 2)
	return 0


## 沙地前沿走到哪（世界横坐标）：比它小 420 的地方已经整片是沙；画面里换完 = INF
func front() -> float:
	if back_t >= 0.0:
		return lerpf(fc.x + 1800.0, fc.x - 1800.0, clampf((vt - back_t) / INTRO, 0.0, 1.0))
	return INF if done else lerpf(c.x - 1800.0, c.x + 1800.0, clampf((vt - t0) / INTRO, 0.0, 1.0))


## 画面里换了几成（前沿从左边进来是 0，整个扫过去是 1）
func floor_cover() -> float:
	if not on or _tex == null:
		return 0.0
	if done:
		return 1.0
	var vr: Rect2 = g.world.view_rect(0.0)
	return clampf((front() - vr.position.x) / (vr.size.x + 420.0), 0.001, 0.999)


## 场外的景（render/world 在压暗之后、单位之下调一次 top = false，单位之上再调一次 top = true）
func draw_storm(w, top: bool) -> void:
	if storm == null:
		storm = Storm.new(g)
	var fr: float = front()
	var here: bool = fr > w.view_rect(0.0).position.x   # 前沿进画面了没有
	if not top:
		if bind == null and storm._pt != null:   # 贴图也是一帧读一张，排在沙尘暴那几张后面
			bind = Bind.new(g)
			g.squad.body_over = _over
		storm.warm(here)
		if fr != INF:   # 正在换：雪地、雪墙已经画在底下，沙地盖在上面；压暗那几层矩形在这之前就画完了，自己乘上（DIM_ADD = 矩形自带的底色，折到沙色上）
			var gd: float = float(g.map.theme.get("zone_look", {}).get("ground_dim", 0.0))
			var k: float = 1.0 - gd
			if here:
				_floor(w, fr, Color(k + DIM_ADD.r * gd, k + DIM_ADD.g * gd, k + DIM_ADD.b * gd) * Color(w.env_dim, w.env_dim, w.env_dim))
			_draw_wind(g.wcv, w.view_rect(CELL), fr)
		if here:
			storm.draw_ground(w, self)
		return
	if fr != INF:
		var left: float = 1.0 - floor_cover()
		ZoneDraw.wipe = fr
		ZoneDraw.draw_zone(w)
		ZoneDraw.wipe = INF
		var sk: float = g.map.snow_k
		g.map.snow_k = sk * left
		g.map.draw_snow()
		g.map.snow_k = sk
		if w.atmos != null and not g.map.look_off:
			w.atmos.near_k = left
			w.atmos.draw_top(w)
			w.atmos.near_k = 1.0
	if here:
		storm.draw_top(w, self)


## 队长身上的沙：身后和脚边的在单位之下，身前的紧跟着队长本体画（squad.body_over）
func draw_ground(w) -> void:
	if bind != null:
		bind.draw(w, self, false)


func _over() -> void:
	bind.draw(g.world, self, true)


## 地面贴图：场地中心一张，四周镜像平铺；逐顶点乘环境色（进场前沿 alpha、二幕两色、场边压暗）
func draw_floor(w) -> void:
	var dt: float = g.get_process_delta_time()
	if g.state == g.S.PLAY and not g.get_tree().paused:
		vt += dt
	_update(dt)
	if not on:
		return
	if _tex == null:
		_tex = load(TEX)
		if _tex == null:
			return
	if mir and _tile == null:
		_tile = load(TILE)
	if g.lamp_light != null:
		g.lamp_light.energy = 0.0   # 沙地不要灯火圈：中间一大圈白晕会把沙地冲淡（萨米雪原同理，docs/396 §7）
	var fr: float = front()
	if not g.map.sort_props.is_empty():
		var fx0: float = fr - 200.0
		g.map.sort_props = g.map.sort_props.filter(func(sp): return float(sp[1].x) > fx0 or str(sp[0]) == "prop_sami_windbreak")   # 雪地小景物（冰晶花 / 灌丛）随沙地前沿一起没掉；只是画面，没有阻挡
	if fr == INF:   # 进场那 4 秒归 draw_storm：要压在雪墙上面
		_floor(w, fr, Color.WHITE)
		_draw_wind(g.wcv, w.view_rect(CELL), fr)


## 沙地贴图按格铺满视野；dim = 另外乘的压暗（进场时盖在雪上的那一遍用）。一屏七八十格一次交出去（docs/50 §54.24；原来一格一个多边形，
## 每个格角被相邻四格各算一遍颜色，引擎也一格建一份缓冲）：格角位置、贴图坐标、切法只跟视野落在哪几格有关，存着；颜色每个格角算一次
var _fk: Array = []                       # 存的是哪几格 [原点, 起止格, 贴图]
var _fp := PackedVector2Array()           # 每格四个角（一格四点，格与格不共用：镜像缝两边贴图坐标不同）
var _fu := PackedVector2Array()
var _fi := PackedInt32Array()             # 每格两个三角形


func _floor(w, front: float, dim: Color) -> void:
	var cv = g.wcv
	var vr: Rect2 = w.view_rect(CELL)
	var hide: float = storm.solid_r(self) if storm != null else INF
	var tile: bool = mir and _tile != null
	var tx: Texture2D = _tile if tile else _tex
	var tw: float = tx.get_width() * 2.0
	var th: float = tx.get_height() * 2.0
	var org: Vector2 = c - Vector2(tw, th) * 0.5
	var ix0: int = floori((vr.position.x - org.x) / CELL)
	var ix1: int = ceili((vr.end.x - org.x) / CELL)
	var iy0: int = floori((vr.position.y - org.y) / CELL)
	var iy1: int = ceili((vr.end.y - org.y) / CELL)
	var key: Array = [org, ix0, ix1, iy0, iy1, tx]
	if key != _fk:
		_fk = key
		_floor_cells(org, ix0, ix1, iy0, iy1, int(roundf(tw / CELL)), int(roundf(th / CELL)), tile)
	var gc: PackedColorArray = _corner_cols(org, ix0, ix1, iy0, iy1, front, dim)
	var row: int = ix1 - ix0 + 1
	var cols := PackedColorArray()
	cols.resize(_fp.size())
	var idx := PackedInt32Array()
	var n := 0
	for iy in range(iy0, iy1):
		var j: int = (iy - iy0) * row
		for ix in range(ix0, ix1):
			var c0: Color = gc[j]
			var c1: Color = gc[j + 1]
			var c2: Color = gc[j + row + 1]
			var c3: Color = gc[j + row]
			cols[n] = c0
			cols[n + 1] = c1
			cols[n + 2] = c2
			cols[n + 3] = c3
			var draw: bool = org.x + ix * CELL < front and c0.a + c1.a + c2.a + c3.a > 0.0   # 前沿还没到的不画
			if draw and hide != INF:   # 沙尘暴已经盖实的格子不画
				var q: Vector2 = org + Vector2(ix, iy) * CELL
				draw = c.distance_to(c.clamp(q, q + Vector2(CELL, CELL))) <= hide
			if draw:
				idx.append_array(_fi.slice(n / 4 * 6, n / 4 * 6 + 6))
			n += 4
			j += 1
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), idx, _fp, cols, _fu, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())


func _floor_cells(org: Vector2, ix0: int, ix1: int, iy0: int, iy1: int, nx: int, ny: int, tile: bool) -> void:
	_fp = PackedVector2Array()
	_fu = PackedVector2Array()
	_fi = PackedInt32Array()
	var corner := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	for iy in range(iy0, iy1):
		for ix in range(ix0, ix1):
			var pts := PackedVector2Array()
			for k in 4:
				var gx: int = ix + corner[k].x
				var gy: int = iy + corner[k].y
				pts.append(org + Vector2(gx, gy) * CELL)
				_fu.append(Vector2(_wrap(gx, ix, nx), _wrap(gy, iy, ny)) if tile else Vector2(_mirror(gx, ix, nx), _mirror(gy, iy, ny)))
			for i in Geometry2D.triangulate_polygon(pts):   # 和 draw_polygon 里同一种切法
				_fi.append(_fp.size() + i)
			_fp.append_array(pts)


## 照样平铺（四边无缝的贴图用）
func _wrap(gv: int, cell_i: int, n: int) -> float:
	return float(gv - floori(float(cell_i) / n) * n) / n


## 镜像平铺：第 i 块（奇数块翻转）里，格线 gx 对应的贴图 u
func _mirror(gv: int, cell_i: int, n: int) -> float:
	var tile: int = floori(float(cell_i) / n)
	var local: float = float(gv - tile * n) / n
	return 1.0 - local if posmod(tile, 2) == 1 else local


## 视野里每个格角的颜色（一行 ix1 - ix0 + 1 个）
func _corner_cols(org: Vector2, ix0: int, ix1: int, iy0: int, iy1: int, front: float, dim: Color) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize((ix1 - ix0 + 1) * (iy1 - iy0 + 1))
	var i := 0
	for gy in range(iy0, iy1 + 1):
		for gx in range(ix0, ix1 + 1):
			var p: Vector2 = org + Vector2(gx, gy) * CELL
			var col: Color = tint
			if split > 0.01:
				var s: float = clampf((p - split_mid).dot(split_dir) / 260.0, -1.0, 1.0) * 0.5 + 0.5
				col = col * Color(1, 1, 1).lerp(K_COL.lerp(L_COL, s), split)
			var r: float = p.distance_to(c)
			var edge: float = clampf((r - ARENA_R - 20.0) / 220.0, 0.0, 1.0)
			col = col * WARM * (1.0 - 0.14 * edge)                            # 场地边外：沙丘脊压暗一档
			if wall > 0.01:
				col = col * (1.0 - 0.12 * wall * clampf((r - 560.0) / 160.0, 0.0, 1.0))
			col.a = 1.0 if front == INF else clampf((front - p.x) / 420.0, 0.0, 1.0)
			out[i] = col * dim
			i += 1
	return out


## 风沙条（深色细长、顺风缓慢流动）与沙粒；按世界坐标锚定、只在视野内绕回
func _draw_wind(cv, vr: Rect2, front: float) -> void:
	if wdir == Vector2.RIGHT or front != INF:
		_draw_wind_e(cv, vr, front)
		return
	var m := Transform2D(wdir, wdir.orthogonal(), Vector2.ZERO)   # 换方向：整套按风向转 90° 的倍数，像素格不变
	cv.draw_set_transform_matrix(m)
	_draw_wind_e(cv, m.affine_inverse() * vr, front)
	cv.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_wind_e(cv, vr: Rect2, front: float) -> void:
	var span := vr.size + Vector2(600, 0)
	var n: int = int(roundf(dens))
	var intro: bool = front != INF
	var fin: float = clampf((vt - t0) / 0.6, 0.0, 1.0)   # 进场头 0.6 秒慢慢显出来
	if intro:
		n = maxi(n, 14)   # 进场：风沙前沿更密
	var pl := PackedVector2Array()
	pl.resize(10)
	var pc := PackedColorArray()
	pc.resize(10)
	for i in n:
		var h1: float = _h(i, 1.7)
		var h2: float = _h(i, 5.3)
		var sk: float = 0.8 + 0.5 * h2
		var ln: float = 150.0 + 140.0 * h1
		var x: float = vr.position.x - 300.0 + fposmod(h1 * 7919.0 + streak_x * sk - vr.position.x, span.x)
		var y: float = vr.position.y + fposmod(h2 * 6007.0 - vr.position.y, span.y)
		var a: float = 0.10 + 0.06 * h2
		if intro:
			a *= clampf(1.0 - absf(x - front + 200.0) / 700.0, 0.25, 1.0) * 1.6 * fin
		var amp: float = 3.0 + 5.0 * h2
		for k in 10:
			var u: float = float(k) / 9.0
			var px: float = x + u * ln
			pl[k] = Vector2(px, y + sin(u * 3.0 + h1 * 9.0 + vt * 0.4) * amp).snapped(Vector2(2, 2))
			var fade: float = sin(u * PI)
			pc[k] = Color(STREAK_COL.r, STREAK_COL.g, STREAK_COL.b, a * fade)
		cv.draw_polyline_colors(pl, pc, 2.0)
	# 沙粒：1 美术像素（2 × 2），浅 / 深两色
	var ng: int = int(roundf(dens / float(STREAKS[2]) * GRAINS[2]))
	if intro:
		ng = maxi(ng, 50)
	var gspan := vr.size
	var fall: float = (vt - end_t) if phase == 4 else 0.0
	for i in ng:
		var h1: float = _h(i, 11.1)
		var h2: float = _h(i, 13.7)
		var x: float = vr.position.x + fposmod(h1 * 9973.0 + grains_x * (1.2 + 1.6 * h2) - vr.position.x, gspan.x)
		var y: float = vr.position.y + fposmod(h2 * 8111.0 + sin(vt * 0.9 + h1 * 20.0) * 4.0 * absf(drift) + fall * 18.0 - vr.position.y, gspan.y)
		var al: float = (0.35 + 0.25 * h1) * fin
		if phase == 4:
			al *= clampf(1.0 - fall / 4.0, 0.0, 1.0)
		var gc: Color = Color(0.98, 0.9, 0.74, al) if i % 3 != 0 else Color(0.36, 0.26, 0.18, al * 0.8)
		cv.draw_rect(Rect2(Vector2(x, y).snapped(Vector2(2, 2)), Vector2(2, 2)), gc)


func _dev_args() -> PackedStringArray:
	var cfg = g.get_node_or_null("/root/Cfg")
	return cfg.dev_args() if cfg != null else PackedStringArray()


func _h(i: int, s: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + s * 78.233) * 43758.5453, 1.0)

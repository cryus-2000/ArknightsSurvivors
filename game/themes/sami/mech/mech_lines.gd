extends "res://scripts/core/theme_mechanic.gd"
## 萨米结局线的规则（docs/410）：通用的部分在 endings.gd（必出卡、解锁顺序、9:00 命运所指），这里只放萨米自己的：
##   路网（3228）        普通怪和精英生命 / 伤害加成；Boss、黄沙幻境不吃（on_spawn，mech_foes 出生口转来）
##   重构完成            9:00 以后坍缩值不再涨（mech_collapse.add 问 calm()）
##   黄沙幻境            结局四的特殊战斗（start / _tick_mirage）：沙地盖过来（mech_sand 借双王那一套画），原来的怪随沙子没掉，
##                       限时内击败 22 名敌人得「维度流质」。沙尘暴每 15 秒换一个方向，我方伤害 −30%、敌人移速 −40%、每 2 秒掉 2% 最大生命（留 15%）；
##                       站在风沙掩体背风的一侧不受影响（原作「土石结构」）。
##   就在局内打，不停主局的钟（很多冷却按 g.t 记，倒拨会错）：打的时候普通刷怪停、大群 / 精英挂起（spawner.side_fight），
##   限时最晚收在最终 Boss 登场前 final_gap 秒，9:00 的「重构」等它打完再弹（endg.hold）。
## 随机只用自己的 rng，不碰 g.rng / g.rng_spawn。数值读 mechanics.json 的 lines。

const D = preload("res://scripts/data.gd")
const MJ := "res://themes/sami/data/mechanics.json"
const DIRS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const NET := "3228"
const FLUID := "3238"
const COVER_TEX := "prop_sami_windbreak"
const SRC := "event:mirage"
const LEE_L := 150.0        # 背风区长
const LEE_W := 48.0         # 背风区半宽（掩体脚下），到尾巴收到六成
const LEE_CAP := 34.0       # 尾端收圆的那一段长
const LEE_TEX := "res://art/world/sami/fx_sami_lee.png"   # tools/sami_windbreak_gen.py 按同一条外形烘的
const SAND_COL := Color(0.93, 0.79, 0.56)

var g
var C: Dictionary = {}
var rng := RandomNumberGenerator.new()
var _seeded := false
var mir: Dictionary = {}    # 黄沙幻境：{t0, end, lim, c, n, foes, wave, wind, wind_t, tick, cov, lee, over, win}；空 = 没打过
var _spawning := false      # 正在刷幻境的敌人（不吃路网）
var _demo_t := -2.0
var _demo_win := INF
var _lee_tex: Texture2D
var _want := false          # 已经出示邀约，等中期 Boss 倒下再起沙


func _init(game) -> void:
	g = game
	var f := FileAccess.open(MJ, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			C = d.get("lines", {})


func _rng() -> RandomNumberGenerator:
	if not _seeded:
		_seeded = true
		rng.seed = hash(str(g.rng.seed) + "sami_lines")
	return rng


# ---------- 路网 / 重构 ----------

## mech_foes.on_enemy_spawned 转来（Boss、箱子已经排除）
func on_spawn(e: Dictionary) -> void:
	if _spawning or not g.relics.has(NET):
		return
	var N: Dictionary = C.get("net", {})
	e.hp *= 1.0 + float(N.get("hp", 0.25))
	e.maxhp = e.hp
	e.dmg *= 1.0 + float(N.get("dmg", 0.15))


func calm() -> bool:
	return g.endg != null and g.endg.flag("sami_rebuilt")


# ---------- 黄沙幻境 ----------

func event_op(d: Dictionary) -> void:
	if d.has("mirage"):
		_want = true


func mirage_on() -> bool:
	return not mir.is_empty() and not mir.has("over")


func _m() -> Dictionary:
	return C.get("mirage", {})


func start() -> void:
	if not mir.is_empty():
		return
	var M := _m()
	var lim: float = clampf(float(D.BOSS_TIMES[-1]) - float(M.get("final_gap", 15.0)) - g.t, float(M.get("t_min", 30.0)), float(M.get("t", 90.0)))
	var n := 0
	for w in M.get("waves", []):
		for q in w.foes:
			n += int(q[1])
	mir = {"t0": g.t, "end": g.t + lim, "lim": lim, "c": g.ppos, "n": n, "foes": [], "wave": 0, "wind": 0, "wind_t": g.t + float(M.get("wind_every", 15.0)),
		"short": lim / float(M.get("t", 90.0)), "tick": g.t + float(M.get("intro", 4.0)), "cov": [], "lee": false, "storm": false}
	g.spawner.side_fight = true
	g.endg.hold = true
	_plan_covers()
	g.stats.add(&"enemy_speed", "mult", float(M.get("enemy_speed", 0.6)), SRC, "")
	g.sync_stats()
	g.vfx.show_banner("黄沙幻境 —— %d 秒内击败 %d 名敌人" % [int(round(lim)), n])
	Sfx.play("roar", -4.0, 0.55, 0.0)


func on_world_tick(_dt: float) -> void:
	if _demo_t < -1.0:
		_demo_t = -1.0
		for a in Cfg.dev_args():   # --mirage=秒[,打完秒]（调试，录像用）：到点直接开打；第二个数 = 开打后几秒算打赢
			if a.begins_with("--mirage="):
				var q: PackedStringArray = a.trim_prefix("--mirage=").split(",")
				_demo_t = q[0].to_float()
				_demo_win = q[1].to_float() if q.size() > 1 else INF
	if _demo_t >= 0.0 and g.t >= _demo_t:
		_demo_t = -1.0
		_want = true
	if _want and g.state == g.S.PLAY and (not g.spawner.mid_boss_up() or g.t >= float(_m().get("t_latest", 500.0))):
		_want = false
		start()
	if mir.is_empty():
		return
	if mirage_on():
		_tick_mirage()
	else:
		_tick_after()


func _tick_mirage() -> void:
	var M := _m()
	var intro: float = float(M.get("intro", 4.0))
	var age: float = g.t - float(mir.t0)
	if g.final_boss != null:
		_finish(false)
		return
	if age < intro + 0.5:
		_sweep(age / intro, true)
	if not mir.has("set"):
		_props_in(_front(age / intro, true), age >= intro)
	# 敌人分批从画面外过来
	var waves: Array = M.get("waves", [])
	while int(mir.wave) < waves.size() and age >= float(waves[int(mir.wave)].t) * float(mir.short):
		_spawn_wave(waves[int(mir.wave)])
		mir.wave = int(mir.wave) + 1
	var alive := 0
	for e in mir.foes:
		if not e.dead:
			alive += 1
	mir["left"] = int(mir.n) - (mir.foes as Array).size() + alive
	if int(mir.left) <= 0 or age >= _demo_win:
		_finish(true)
		return
	if g.t >= float(mir.end):
		_finish(false)
		return
	# 沙尘暴
	if g.t >= float(mir.wind_t):
		mir.wind_t = g.t + float(M.get("wind_every", 15.0))
		mir["wind0"] = mir.wind
		mir.wind = (int(mir.wind) + 1 + _rng().randi() % 3) % 4   # 换一个不同的方向
	var lee: bool = age < intro or sheltered(g.ppos)
	if lee == bool(mir.storm):
		mir.storm = not lee
		if lee:
			g.stats.remove_source(SRC + ":atk")
		else:
			g.stats.add(&"dmg", "mult", float(M.get("our_dmg", 0.7)), SRC + ":atk", "")
		g.sync_stats()
	mir.lee = lee and age >= intro
	if g.t >= float(mir.tick):
		mir.tick = g.t + float(M.get("tick", 2.0))
		if not lee:
			var lo: float = g.max_hp * float(M.get("floor", 0.15))
			var h0: float = g.hp
			g.hp = maxf(minf(g.hp, lo), g.hp - g.max_hp * float(M.get("tick_pct", 0.02)))
			if h0 - g.hp >= 1.0:
				g.vfx.add_text(g.ppos + Vector2(0, -64), "-%d" % int(round(h0 - g.hp)), SAND_COL, 13)


func _spawn_wave(w: Dictionary) -> void:
	var M := _m()
	_spawning = true
	g.spawner._norm = true
	var base: float = _rng().randf() * TAU
	for q in w.foes:
		for k in int(q[1]):
			var p: Vector2 = g.ppos + Vector2.from_angle(base + _rng().randf_range(-0.9, 0.9)) * _rng().randf_range(700.0, 820.0)
			var e: Dictionary = g.spawner.spawn_enemy(str(q[0]), p)
			e["mirage"] = true
			e["squad"] = true      # 头顶红 ▼ + 屏外箭头：要全部找到（同紧急作战的小队）
			e.cross_elite = true
			e.dormant = false
			e.hp *= float(q[2]) * float(M.get("hp", 1.0)) * float(mir.short)   # 开得晚、时间短：出怪更快、血也按比例减
			e.maxhp = e.hp
			e.dmg *= float(M.get("dmg", 1.0))
			e["rush"] = float(M.get("rush", 3.0))
			mir.foes.append(e)
	g.spawner._norm = false
	_spawning = false


## 沙地前沿的横坐标（和 mech_sand.front 同一条，往里收 200：那里已经全是沙）。k 0–1
func _front(k: float, coming: bool) -> float:
	var cx: float = float(mir.c.x) if coming else float(mir.c2.x)
	return lerpf(cx - 1800.0, cx + 1800.0, clampf(k if coming else 1.0 - k, 0.0, 1.0)) - 200.0


## 沙子盖过来 / 退回去时，前沿扫过的地方把另一边的怪带走（不算击杀、不掉东西）。k 0–1
func _sweep(k: float, coming: bool) -> void:
	var fx: float = _front(k, coming)
	for e in g.enemies:
		if e.dead or e.boss or e.get("chest", false) or e.get("friendly", false) or bool(e.get("mirage", false)) == coming:
			continue
		if (e.pos.x < fx) if coming else (e.pos.x > fx):
			e["retreated"] = true
			e.dead = true
			g.fx.append({"kind": "ring", "pos": e.pos, "r": e.r * 1.6, "life": 0.35, "max": 0.35, "col": SAND_COL})


func _finish(win: bool) -> void:
	mir["over"] = g.t
	mir["win"] = win
	mir["c2"] = g.ppos
	mir.lee = false
	if mir.has("set"):
		_plan_snow()
	g.spawner.side_fight = false
	g.endg.hold = false
	g.stats.remove_source(SRC)
	g.stats.remove_source(SRC + ":atk")
	g.sync_stats()
	if win:
		g.progression.gain_relic(FLUID, "event")
		g.vfx.show_banner("黄沙散去 —— 得到「维度流质」")
	else:
		g.vfx.show_banner("黄沙散去 —— 没能通过考验")
	Sfx.play("relic" if win else "roar", -4.0, 0.8, 0.0)


## 打完以后 4 秒：沙子退到哪，没打完的敌人和掩体没到哪，雪地的大景物露到哪
func _tick_after() -> void:
	if mir.has("done"):
		return
	if g.final_boss != null:
		mir["done"] = true   # 最终 Boss 场地自己清景物
		return
	var k: float = (g.t - float(mir.over)) / float(_m().get("intro", 4.0))
	_sweep(k, false)
	if mir.has("set"):
		_props_out(_front(k, false), k >= 1.0)
	if k >= 1.0:
		mir["done"] = true


# ---------- 风沙掩体 ----------

## 借地图的大景物格子放：挡路、挡直线弹、按纵深排序都和石头一样。围着离队长最近的格角，四格各一块；
## 雪地原来的大景物先记下来，沙地前沿扫到哪换到哪（_props_in），退沙时反着来（_plan_snow / _props_out）
func _plan_covers() -> void:
	var path := "res://art/world/sami/%s.png" % COVER_TEX
	if g.map.tex.get(COVER_TEX) == null and ResourceLoader.exists(path):
		g.map.tex[COVER_TEX] = load(path)
	g.map.own_col[COVER_TEX] = true
	if _lee_tex == null and ResourceLoader.exists(LEE_TEX):
		_lee_tex = load(LEE_TEX)
	var cell: float = _cell()
	var o: Vector2 = (g.ppos / cell).round()
	var W: float = 46.0
	if g.map._po_rx > 0.0:
		W = minf(W, g.map._po_rx)   # 推出的粗筛按这张地图最大的景物底座算，不能比它还大
	mir["snow"] = _snow_props(g.ppos)
	mir["wait"] = []
	for q in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var key := Vector2i(int(o.x) + q.x, int(o.y) + q.y)
		var off := Vector2(_rng().randf_range(110.0, 210.0), _rng().randf_range(110.0, 190.0))
		var p: Vector2 = o * cell + Vector2(off.x if q.x == 0 else -off.x, off.y if q.y == 0 else -off.y)
		mir.wait.append({"p": p, "key": key, "it": [COVER_TEX, p, absi(hash(key)) | 1, W, W * 0.42]})


func _cell() -> float:
	return float(g.map.theme.get("big_props", {}).get("cell", 560))


## 队长四周的雪地大景物：格子 → 景物
func _snow_props(at: Vector2) -> Dictionary:
	var out := {}
	var o := Vector2i((at / _cell()).floor())
	for x in range(o.x - 6, o.x + 7):
		for y in range(o.y - 5, o.y + 6):
			var it: Array = g.map._big_prop(x, y)
			if not it.is_empty():
				out[Vector2i(x, y)] = it
	return out


func _props_in(fx: float, last: bool) -> void:
	for key in mir.snow.keys():
		if float(mir.snow[key][1].x) < fx:
			g.map.big_cache[key] = []
			mir.snow.erase(key)
	for w in (mir.wait as Array).duplicate():
		if not last and float(w.p.x) >= fx:
			continue
		if g.ppos.distance_to(w.p) < 70.0:   # 正好站在上面：往外挪一点
			w.it[1] = w.p + (w.p - g.ppos).normalized() * 70.0 if w.p != g.ppos else w.p + Vector2(0, -70)
			w.p = w.it[1]
		mir.wait.erase(w)
		mir.snow.erase(w.key)
		g.map.big_cache[w.key] = w.it
		mir.cov.append(w)
	if last:
		mir["set"] = true
		g.map.clear_big_props(g.ppos, 1.0e9)   # 沙地里哪儿都没有树
		for c in mir.cov:
			g.map.big_cache[c.key] = c.it


func _plan_snow() -> void:
	g.map.clear_big_props(Vector2.ZERO, 0.0)
	mir["snow"] = _snow_props(g.ppos)
	for key in mir.snow:
		g.map.big_cache[key] = []
	for c in mir.cov:
		g.map.big_cache[c.key] = c.it


func _props_out(fx: float, last: bool) -> void:
	for c in (mir.cov as Array).duplicate():
		if last or float(c.p.x) > fx:
			g.map.big_cache[c.key] = []
			mir.cov.erase(c)
	for key in mir.snow.keys():
		var it: Array = mir.snow[key]
		if not last and float(it[1].x) <= fx or g.map.big_cache.get(key, []) != []:
			continue
		mir.snow.erase(key)
		if g.ppos.distance_to(it[1]) > 90.0:   # 别长在队长身上
			g.map.big_cache[key] = it


func wind_dir() -> Vector2:
	return DIRS[int(mir.get("wind", 0))]


## 离掩体 al 处的背风半宽
static func lee_half(al: float) -> float:
	if al < 0.0 or al >= LEE_L:
		return 0.0
	var w: float = LEE_W * (1.0 - 0.4 * al / LEE_L)
	if al < 20.0:
		w *= sqrt(maxf(0.0, 1.0 - pow((20.0 - al) / 20.0, 2.0)))   # 石头脚下那头也收圆
	if al > LEE_L - LEE_CAP:
		w *= sqrt(maxf(0.0, 1.0 - pow((al - LEE_L + LEE_CAP) / LEE_CAP, 2.0)))
	return w


## 站在掩体背风的一侧
func sheltered(p: Vector2) -> bool:
	var w := wind_dir()
	for c in mir.cov:
		var d: Vector2 = p - c.p
		if absf(d.dot(w.orthogonal())) < lee_half(d.dot(w)):
			return true
	return false


## 背风区的沙尾：换风向时旧的淡出、新的从石头脚下伸出来（0.5 秒）
func draw_ground(_w) -> void:
	if not mirage_on() or (mir.cov as Array).is_empty() or _lee_tex == null:
		return
	var age: float = g.t - float(mir.t0) - float(_m().get("intro", 4.0)) * 0.5
	var since: float = g.t - (float(mir.wind_t) - float(_m().get("wind_every", 15.0)))
	var k: float = clampf(since / 0.5, 0.0, 1.0)
	var cv = g.wcv
	var sz: Vector2 = _lee_tex.get_size()
	for c in mir.cov:
		var dirs: Array = [[wind_dir(), k]]
		if k < 1.0 and mir.has("wind0"):
			dirs.push_front([DIRS[int(mir.wind0)], -(1.0 - k)])
		for q in dirs:
			var w: Vector2 = q[0]
			var u: float = 1.0 if q[1] < 0.0 else ceilf(float(q[1]) * 8.0) / 8.0   # 分八档伸出来，不抖
			var a: float = clampf(age, 0.0, 1.0) * (absf(q[1]) if q[1] < 0.0 else 1.0)
			if g.ppos.distance_to(c.p) < LEE_L + 20.0 and q[1] >= 0.0 and mir.lee:
				a *= 1.0
			else:
				a *= 0.8
			cv.draw_set_transform_matrix(Transform2D(w * 2.0, w.orthogonal() * 2.0, (c.p as Vector2).snapped(Vector2(2, 2))))
			cv.draw_texture_rect_region(_lee_tex, Rect2(0, -sz.y * 0.5, sz.x * u, sz.y), Rect2(0, 0, sz.x * u, sz.y), Color(1, 1, 1, a))
	cv.draw_set_transform_matrix(Transform2D.IDENTITY)


func status_items() -> Array:
	var n: int = g.endg.line_foes()
	if n > 0:   # 凛视画出的路线：10:00 之前要清完
		var s: float = g.endg.line_left()
		return [["凛视画出的路线 · 精英 %d · %d 秒" % [n, int(ceil(s))], g.endg.ending_col("abyss"), clampf(s / maxf(1.0, float(D.BOSS_TIMES[-1]) - float(g.endg.line_t[0])), 0.0, 1.0)]]
	if not mirage_on():
		return _NO_SORT
	var left: float = maxf(0.0, float(mir.end) - g.t)
	return [["黄沙幻境 · 敌人 %d · %d 秒" % [int(mir.get("left", mir.n)), int(ceil(left))], SAND_COL, clampf(left / float(mir.lim), 0.0, 1.0)]]


func report() -> Dictionary:
	if mir.is_empty():
		return {} if g.endg.line_t.is_empty() else {"squad": g.endg.line_t.map(func(v): return snappedf(v, 0.1))}
	return {"mirage": [snappedf(float(mir.t0), 0.1), snappedf(float(mir.get("over", g.t)) - float(mir.t0), 0.1), bool(mir.get("win", false)), int(mir.get("left", mir.n))]}

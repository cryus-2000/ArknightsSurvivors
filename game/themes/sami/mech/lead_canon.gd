extends "res://scripts/render/canon/canon_kit.gd"
## 「木裂」埃克提尔尼尔的画面（照原作改，docs/448 §13）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里他有四样东西：一柄方头战锤、从锤子指的方向长出去的荆棘、从自己身体里迸出来的寒气、和他一起冻在最后行进里的战士。每一招都从这四样里长：
## 重锤 = 砸出坑，三道裂缝窜出去、冰板沿缝一块块掀起来；荆棘所指 = 一根连着的主藤带四根岔枝；冬夜 = 荆棘拧成一整圈往里收；英雄之誓 = 青色的战士影子把荆棘汇到他锤上；
## 追迹 = 拖痕、脚印，脚印里炸开霜；荆棘只留给荆棘所指、冬夜、英雄之誓（docs/453 §3.3）；黑痕 = 砸裂的冰里渗出黑血；碑林 = 覆雪的战士立像；自我泯灭 = 黑烟、灰白残影、锤子拖出来的路；剥离本我 = 黑水里伸出来的手；
## 停驻点 = 他留下的盔，搁在盖雪的箱子上。lead.gd 的每条预警带 lc 标记，这里按标记画。
## 小件烘在 fx/lead/canon.png（tools/sami_lead_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const PATH := "res://themes/sami/fx/lead/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"thorn": [0, 0, 320, 40, 2],
	"twig": [640, 0, 150, 30, 2],
	"war": [0, 40, 56, 52, 3],
	"ghost": [168, 40, 56, 52, 3],
	"hand": [336, 40, 34, 52, 4],
	"helm": [472, 40, 36, 38, 2],
	"fl_l": [544, 40, 43, 43, 2],
	"fl_m": [630, 40, 25, 25, 2],
	"fl_s": [680, 40, 13, 13, 2],
	"smoke": [706, 40, 24, 28, 5],
	"foot": [630, 68, 11, 8, 2],
	"ice": [630, 77, 20, 18, 4],
	"bare": [0, 96, 56, 52, 3],
	"rim": [168, 96, 60, 56, 3],
	"plate": [348, 96, 44, 38, 4],
	"puff": [524, 96, 48, 42, 4],
}

const RED := Color8(158, 34, 38)          # 伤人的边：暗红起，越近越冷白
const COLD := Color8(232, 242, 250)
const TEAL := [Color8(206, 255, 244), Color8(120, 226, 208), Color8(40, 124, 120)]
const DARK := [Color8(12, 12, 20), Color8(44, 46, 62), Color8(120, 128, 150)]   # 深缝：芯、边、刚裂开时的边
const BLOOD := [Color8(26, 6, 14), Color8(74, 14, 26)]
const ICE := [Color8(196, 224, 238), Color8(150, 188, 212), Color8(96, 134, 168)]
const NIGHT := Color(0.05, 0.07, 0.17)
const GOLD := Color(0.957, 0.753, 0.306)
const GLARE := Color(0.42, 0.68, 1.2)     # 砸在冻雪上：冷光（和雪祀同一盏）
const GLARE_T := Color(0.36, 1.2, 1.0)    # 从他身体里迸出来的寒气
const GLARE_R := Color(1.2, 0.3, 0.32)    # 黑痕：冰底下渗着血
const SPLAT := [Color8(44, 48, 66), Color8(92, 108, 152), Color8(214, 226, 242)]   # 溅开的：露出来的冻土、压实的雪、碎雪
const BLACK_SNOW := [Color8(18, 18, 26), Color8(44, 46, 60), Color8(214, 226, 238)]
const FOOT := Vector2(23, 49)             # 战士那一格里，脚在哪

var vines: Array = []      # 冒出来的荆棘 {cell, v, p: 中线点, L, t0, t1: 开始枯的时刻}
var novas: Array = []      # 迸出来的寒气 {p, r, t0, dark}
var drags: Array = []      # 锤子拖过的地 {p: 折线点, t0, ang}
var tufts: Array = []      # 脚印里炸开的霜 {p, t0, sd}
var plates: Array = []     # 重锤震开的裂缝和沿缝掀起来的冰板 {p: 折线, o: 起点, a, L, t0, life, sd}
var tufts_wind: Array = []     # 拂雪的风 {p, d, t0}
var ghosts: Array = []     # 举完誓的战士影子 {p, t0, flip}
var smokes: Array = []     # 头顶的黑烟 [起点, 几时, 种子]
var flakes: Array = []     # 飘着的黑雪 [起点, 速度, 几时, 几秒, 哪种]
var hist: Array = []       # 他刚走过的位置 [位置, 几时]：残影
var night := {}            # 冬夜的圈：结束以后留一下，让它枯掉 {c, r, t0, t1}
var pits: Array = []       # 砸出来的坑 {p, r, t0, life, sd}
var swipes: Array = []     # 抡锤的弧光 {c, f: 朝哪边, t0, low: 贴着地扫, a}
var chunks: Array = []     # 飞起来的大冰块 [地上的点, 横着的速度, 往上的速度, 几时, 哪一块, 翻不翻]
var hit_t := -9.0          # 上一次砸下来 / 迸开的时刻
var smoke_t := 0.0
var cracks := {}           # 身上的裂痕在每一帧的哪几格（data/lead_cracks.json，tools/spine_px_crack.py 出）
var crk := 0.0             # 裂痕亮到几成
var crk_t := 0.0
var was := [Vector2.INF, 0.0]   # 上一帧他在哪、几时
var vel := Vector2.ZERO    # 他这一刻冲多快（冲刺时身前的雪犁）


func _init(game) -> void:
	super(game)
	cells = CELLS


## 还有没散完的（他倒下以后照样画完）
func busy() -> bool:
	return not (vines.is_empty() and plates.is_empty() and novas.is_empty() and drags.is_empty() and not hit.busy() and pits.is_empty() and waves.is_empty() and tufts.is_empty() and flakes.is_empty() and night.is_empty() and tufts_wind.is_empty())


static func raging(e: Dictionary, now: float) -> bool:
	return float(e.get("annihil_t", 0.0)) > now or float(e.get("cross_t", 0.0)) > now


## ---- 三层：ground 预警下面，mid 预警上面单位下面，front 单位上面
func ground(_fx, w, e: Dictionary, now: float) -> void:
	begin(PATH)
	own = Vector2.INF
	for t in g.warns:   # 结算了的预警：mech_fx 要到最上层才处理，那时下面两层已经画完，会空一帧；这里先接住，同一帧就长出来
		if t.done and not t.has("cr_b") and t.has("lc") and float(t.t) < float(t.dur) + 0.5:
			t["cr_b"] = true
			_burst(t, now)
	if not e.is_empty():
		own = feet(e)
		_watch(e, now)
		body_feel(e, now, _left(e), now - hit_t)
	_night_ground(w, e, now)
	_drags(w, now)
	w.tb_flush()


func mid(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	fore.clear()
	_scars(w, e, now)
	_pits(w, now)
	stars_draw(w, now, DARK)
	_waves(w, now)
	_pools(w, e, now)
	_plates(w, now)
	_vines(w, now)
	_tufts(w, now)
	_night(w, now)
	if not e.is_empty():
		_helms(fx, w, e, now)
		_steles(e, now)
		_ghosts(e, now)
	_nova_rings(w, now)
	clods_draw(w, now)
	_chunks(w, now)
	if not e.is_empty() and vel.y < -vel.length() * 0.3:
		_plough(w, e, now)


func front(fx, w, e: Dictionary, now: float) -> void:
	w.tb_flush()
	flush_fore()
	if not e.is_empty():
		_cracks(w, e, now)
	_swipes(w, now)
	_winds(w, now)
	if not e.is_empty() and vel.y >= -vel.length() * 0.3:   # 往上冲时雪犁在他身后那一层画（见 mid）
		_plough(w, e, now)
	_nova_flakes(w, now)
	_smokes(now)
	_flakes(now)
	if not e.is_empty() and float(e.get("helm_until", 0.0)) > now and float(e.get("break_t", 0.0)) <= 0.0:   # 破绽收了，受伤加倍还没完：金圈接着走
		fx.break_ring(e, 1.0)
	w.tb_flush()


## 每帧看一眼他在干什么：狂奔时头顶冒黑烟、身后拖灰白残影，身上抖落黑雪
func _watch(e: Dictionary, now: float) -> void:
	hist = hist.filter(func(q): return now - float(q[1]) < 0.3)
	if hist.is_empty() or (hist.back()[0] as Vector2).distance_to(e.pos) > 6.0:
		hist.append([e.pos, now])
	for p in e.get("rises", []):   # 战士从这儿顶开雪站起来：雪往上掀，一圈雪浪推开，留一个坑
		clod(p, 22, Vector2.ZERO, 230.0, 340.0)
		pits.append({"p": p, "r": 26.0, "t0": now, "life": 1.6, "sd": int(p.x) % 97})
		waves.append({"p": p, "a": 0.0, "half": PI, "r0": 12.0, "r1": 64.0, "t0": now, "dur": 0.32, "sd": int(p.y) % 97})
		hit.light(p, 96.0, GLARE, 0.32)
		hit.splat(p, 52.0, now, int(p.x) % 97, SPLAT, 1.1, 10)
		shake(2.0)
	e.erase("rises")
	var dt: float = now - float(was[1])
	if dt > 0.0:
		vel = ((e.pos as Vector2) - (was[0] as Vector2)) / dt if (was[0] as Vector2) != Vector2.INF and dt < 0.1 else Vector2.ZERO
		was = [e.pos, now]
	if raging(e, now) or vel.length() > 380.0:
		var tr: Array = []
		for q in hist:
			var d: float = (q[0] as Vector2).distance_to(e.pos)
			if d > 26.0 and (tr.is_empty() or (tr.back()[0] as Vector2).distance_to(q[0]) > 34.0):
				tr.append([q[0], 0.42 * (1.0 - (now - float(q[1])) / 0.3) + 0.08, Color(0.72, 0.77, 0.84)])
		e["sfx_trail"] = tr
		if raging(e, now) and now - smoke_t > 0.07:
			smoke_t = now
			var fx: float = signf(float(e.get("fx", 1.0)))
			smokes.append([(e.pos as Vector2) + Vector2(fx * 8.0 + g.vrng.randf_range(-12.0, 12.0), -104.0 + g.vrng.randf_range(-8.0, 8.0)), now, g.vrng.randi() % 97])
			_shed((e.pos as Vector2) + Vector2(g.vrng.randf_range(-26.0, 26.0), g.vrng.randf_range(-90.0, -20.0)), 1)
	else:
		e.erase("sfx_trail")
	if float(e.get("helm_until", 0.0)) > now:
		e["sfx_rim"] = Color(GOLD.r * 1.5, GOLD.g * 1.5, GOLD.b * 1.5, 0.9)
	elif e.has("sfx_rim"):
		e.erase("sfx_rim")


## 离下一次砸下来 / 甩出去还有几秒（起手压低用）；没有 = INF
func _left(e: Dictionary) -> float:
	var o := INF
	for t in g.warns:
		if not t.done and str(t.get("lc", "")) in ["slam", "trunk", "scar", "sweep", "pool", "rush", "step", "night"] and is_same(t.owner, e):
			o = minf(o, float(t.dur) - float(t.t))
	return o


func _shed(p: Vector2, n: int) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in n:
		if flakes.size() >= 90:
			flakes.pop_front()
		flakes.append([p, Vector2(rng.randf_range(-46.0, 46.0), rng.randf_range(20.0, 74.0)), g.t, rng.randf_range(0.7, 1.2), rng.randi() % 2])


func _flakes(now: float) -> void:   # 黑雪：六角雪花染黑，慢慢飘落，最后四分之一秒淡掉
	flakes = flakes.filter(func(q): return now - float(q[2]) < float(q[3]))
	for q in flakes:
		var u: float = now - float(q[2])
		var p: Vector2 = (q[0] as Vector2) + (q[1] as Vector2) * u + Vector2(sin(u * 5.0 + float(q[3]) * 40.0) * 6.0, 0)
		mid_at("fl_s", int(q[4]), p, Color(0.1, 0.1, 0.16, clampf((float(q[3]) - u) / 0.25, 0.0, 1.0)))


func _smokes(now: float) -> void:
	smokes = smokes.filter(func(q): return now - float(q[1]) < 0.6)
	for q in smokes:
		var u: float = (now - float(q[1])) / 0.6
		mid_at("smoke", mini(4, int(u * 5.0)), (q[0] as Vector2) + Vector2(0, -44.0 * u), Color(1, 1, 1, 0.9 if u < 0.7 else 0.6), int(q[2]) % 2 == 0)


## ==== 预警 ====
## 每条都有连着不断的一圈边（暗红 → 冷白），里头画的是要出来的东西正在底下动。返回 true = 画完了
func warn(_fx, w, t: Dictionary, k: float, sd: int) -> bool:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	match str(t.get("lc", "")):
		"slam":
			_cone_w(w, t, k, Color(0.08, 0.08, 0.13, 0.2 + 0.2 * k))
			for s in [-0.6, 0.0, 0.6]:   # 根在底下往外拱
				rag(w, crack(p, a + s, 30.0, 196.0, sd + int(s * 10.0), 0.22), 0.0, ease_out(k), 8.0, sd + 3, [[1.0, Color(DARK[1], 0.7)], [0.55, DARK[0]]])
		"sweep":
			_cone_w(w, t, k, Color(0.9, 0.95, 1.0, 0.12 + 0.14 * k))
			for i in 4:   # 一道道雪浪从近到远翻起来
				var r: float = lerpf(70.0, float(t.r) - 20.0, float(i) / 3.0)
				var u: float = clampf(k * 1.5 - float(i) * 0.16, 0.0, 1.0)
				if u > 0.0:
					var q := PackedVector2Array()
					for z in 13:
						q.append(p + Vector2.from_angle(a + float(t.half) * 0.94 * lerpf(-1.0, 1.0, float(z) / 12.0)) * r)
					rag(w, q, 0.5 - 0.5 * u, 0.5 + 0.5 * u, 7.0 + 2.0 * float(i), sd + i, [[1.0, Color(SNOW[2], 0.7)], [0.6, SNOW[0]]])
		"root":   # 重锤震出去的裂缝：先窜过去一道，两边的冰板跟着往上拱
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.07, 0.07, 0.12, 0.22 + 0.24 * k), false)
			rag(w, _path(p, a, float(t.len), sd), 0.0, ease_out(k * 1.1), 9.0 + 3.0 * k, sd, [[1.0, Color(DARK[2], 0.8)], [0.7, DARK[1]], [0.4, DARK[0]]])
			w.tb_flush()
			if k > 0.35:
				var up: float = ease_out((k - 0.35) / 0.5)
				for q in _plate_at(p, a, float(t.len), sd):
					var jt: float = PX * float(int(g.t * 34.0 + (q[0] as Vector2).x) % 2) if k > 0.65 else 0.0
					stand("plate", 0, (q[0] as Vector2) + Vector2(jt, 0), Vector2(22, 34), lit(q[0]), q[2], roundf(20.0 * (1.0 - 0.6 * up)))
		"trunk", "twig", "aim", "oath":
			var big: bool = str(t.lc) != "twig"
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.07, 0.07, 0.12, 0.22 + 0.24 * k), false)
			var u: float = ease_out(k * 1.05)
			_thorn("thorn" if big else "twig", sd % 2, _path(p, a, float(t.len), sd), float(t.len), u, Color(0.06, 0.06, 0.14, 0.4 + 0.3 * k), 0.8)   # 荆棘的影子在冰底下往前钻
		"rush", "step":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.05, 0.05, 0.1, 0.3 + 0.26 * k) if str(t.lc) == "rush" else Color(0.1, 0.12, 0.2, 0.2 + 0.2 * k), true)
			var q := PackedVector2Array()   # 锤子要拖过去的那一道
			for z in 15:
				q.append(p + Vector2.from_angle(a) * float(t.len) * float(z) / 14.0)
			rag(w, q, 0.0, ease_out(k * 1.2), 11.0, sd, [[1.0, Color(DARK[1], 0.8)], [0.6, DARK[0]]])
			for i in 3:   # 往前赶的箭头
				var f: float = fmod(k * 1.6 + float(i) / 3.0, 1.0)
				_chevron(w, p + Vector2.from_angle(a) * (float(t.len) * (0.12 + 0.76 * f)), a, float(t.wid) * 0.62, Color(COLD, 0.75 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
		"breath", "pulse":
			_frost_w(w, p, float(t.r), k, sd, str(t.lc) == "pulse")
		"night":   # 不伤人：他身边不冷的那一圈
			var d: PackedVector2Array = disc(p, float(t.r), sd)
			fan_fill(w, p, d, Color(0.92, 0.97, 1.0, 0.16 * k))
			rim(w, d, k * 0.7, TEAL[2], TEAL[1])
		"scar":
			_scar(w, p, float(t.r), k, sd, 1.0)
			rim(w, disc(p, float(t.r), sd), k, RED, COLD)
		"stele":
			var d: PackedVector2Array = disc(p, float(t.r), sd)
			fan_fill(w, p, d, Color(0.09, 0.1, 0.16, 0.2 + 0.16 * k))
			fan_fill(w, p, disc(p, float(t.r) * 0.72 * ease_out(k), sd + 1, 4.0), Color(SNOW[1], 0.75))   # 雪地底下有东西往上顶
			fan_fill(w, p + Vector2(0, -10.0 * k), disc(p + Vector2(0, -8.0 * k), float(t.r) * 0.5 * ease_out(k), sd + 2, 4.0), SNOW[0])
			for i in 5:
				rag(w, crack(p, TAU * (float(i) + 0.3) / 5.0, 18.0, float(t.r) * 0.94, sd + i), 0.0, ease_out(k * 1.2), 5.0, sd + i, [[1.0, DARK[1]]])
			rim(w, d, k, RED, COLD)
			if k > 0.7:
				w.tb_flush()
				spr("war", int(t.get("lc_k", 0)) % 3, p + Vector2(0, 2), Vector2(FOOT.x, FOOT.y), lit(p), h2(int(p.x), 3) % 2 == 0, false, 52.0 - 16.0 * (k - 0.7) / 0.3)
		"print":
			var d: PackedVector2Array = disc(p, float(t.r), sd)
			fan_fill(w, p, d, Color(0.07, 0.07, 0.12, 0.24 + 0.24 * k))
			for i in 4:
				rag(w, crack(p, TAU * (float(i) + 0.2) / 4.0, 4.0, float(t.r) * 0.95, sd + i), 0.0, ease_out(k * 1.2), 5.0, sd + i, [[1.0, DARK[1]], [0.5, DARK[0]]])
			rim(w, d, k, RED, COLD)
			w.tb_flush()
			mid_at("fl_l", sd % 2, p, Color(1, 1, 1, 0.25 + 0.5 * k))   # 脚印里先结出一朵霜花，到点炸开
			if k > 0.6:
				stand("puff", 0, p + Vector2(PX * float(int(g.t * 34.0) % 2), 6), Vector2(24, 35), lit(p), sd % 2 == 0, roundf(16.0 * (1.0 - 0.7 * (k - 0.6) / 0.4)))
		"pool":
			fan_fill(w, p, disc(p, float(t.r) * (0.25 + 0.75 * ease_out(k)), sd, 3.0), Color(0.03, 0.03, 0.06, 0.85))
			rim(w, disc(p, float(t.r), sd), k, RED, COLD)
		_:   # 没标是哪一段的：只画判定的样子
			match str(t.shape):
				"line": _lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.07, 0.07, 0.12, 0.3), false)
				"cone": _cone_w(w, t, k, Color(0.07, 0.07, 0.12, 0.3))
				"circle":
					fan_fill(w, p, disc(p, float(t.r), sd), Color(0.07, 0.07, 0.12, 0.3))
					rim(w, disc(p, float(t.r), sd), k, RED, COLD)
				_: return false
	w.tb_flush()
	return true


func _cone_w(w, t: Dictionary, k: float, fill: Color) -> void:
	var p: Vector2 = t.pos
	var n: int = clampi(int(float(t.half) * 2.0 * float(t.r) / 18.0), 10, 40)
	var q := PackedVector2Array([p])
	for i in n + 1:
		q.append(snap(p + Vector2.from_angle(float(t.ang) + float(t.half) * lerpf(-1.0, 1.0, float(i) / float(n))) * float(t.r)))
	fan_fill(w, p, q, fill)
	rim(w, q, k, RED, COLD)


## 一条路：两条长边直着走，头上收成尖（要冲过来的）或圆头（荆棘），边连着不断
func _lane(w, p: Vector2, a: float, L: float, hw: float, k: float, sd: int, fill: Color, head: bool) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var bl: float = L - hw * (0.9 if head else 0.2)   # 直的那一段到哪；再往前是箭头
	var n: int = maxi(2, int(bl / 26.0))
	var up := PackedVector2Array([p - d * hw * 0.5 + nv * hw * 0.5])
	var dn := PackedVector2Array([p - d * hw * 0.5 - nv * hw * 0.5])
	for i in n + 1:
		var x: float = bl * float(i) / float(n)
		up.append(snap(p + d * x + nv * (hw + float(h2(sd, i) % 3) - 1.0)))
		dn.append(snap(p + d * x - nv * (hw + float(h2(sd + 5, i) % 3) - 1.0)))
	if head:
		up.append(p + d * (L + hw * 0.7))
		dn.append(p + d * (L + hw * 0.7))
	else:
		up.append(p + d * (L + hw * 0.7) + nv * hw * 0.45)
		dn.append(p + d * (L + hw * 0.7) - nv * hw * 0.45)
	for i in up.size() - 1:
		w.tb_quad(up[i], up[i + 1], dn[i + 1], dn[i], fill)
	dn.reverse()
	up.append_array(dn)
	rim(w, up, k, RED, COLD)


func _chevron(w, p: Vector2, a: float, s: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	for q in [1.0, -1.0]:
		w.tb_quad(p + d * s * 0.6, p + d * s * 0.28, p + nv * s * q - d * s * 0.42, p + nv * s * q - d * s * 0.1, col)


## 霜从他脚下顺着地面爬到圈边；dark = 自我泯灭的那种，底下多几道黑裂痕
func _frost_w(w, p: Vector2, r: float, k: float, sd: int, dark: bool) -> void:
	var rf: float = r * lerpf(0.18, 1.0, ease_out(k))
	if dark:
		fan_fill(w, p, disc(p, r, sd), Color(0.06, 0.07, 0.13, 0.12 + 0.2 * k))
	for lay in 2:
		var q := PackedVector2Array()
		var rr: float = rf * (1.0 if lay == 0 else 0.62)
		for i in 52:   # 冰针一长一短
			q.append(snap(gp(p, rr * ((1.0 if i % 2 == 0 else 0.84) - float(h2(sd + lay, i) % 10) / 100.0), TAU * float(i) / 52.0)))
		fan_fill(w, p, q, Color(0.84, 0.95, 1.0, 0.2 + 0.1 * k))
	for i in 13:
		var a: float = TAU * (float(i) + float(h2(sd, i + 70) % 60) / 100.0) / 13.0
		w.tb_line(snap(gp(p, rf * 0.34, a)), snap(gp(p, rf * 0.92, a)), Color(TEAL[0], 0.55), 2.0)
	if dark:
		for i in 7:
			rag(w, crack(p, TAU * (float(i) + 0.4) / 7.0, 14.0, r * 0.9, sd + i), 0.0, ease_out(k), 7.0, sd + i, [[1.0, DARK[1]], [0.55, DARK[0]]])
	rim(w, disc(p, r, sd), k, RED if dark else TEAL[2], COLD)


## 裂开的冰面：碎成十几块大小不一的冰板，各自错开、有的翘起来，板缝和正中露出底下渗上来的黑血。k = 裂开多少（板子越缩越开）
func _scar(w, p: Vector2, r: float, k: float, sd: int, al: float) -> void:
	var u: float = ease_out(k)
	var rr: float = r * lerpf(0.72, 1.0, u)
	fan_fill(w, p, disc(p, rr * 0.95, sd, 5.0), Color(BLOOD[1].lerp(BLOOD[0], 0.6), al))
	var cs: Array = _shards(sd % 6)
	for i in cs.size():
		var h: int = h2(sd, i)
		var c: Vector2 = cs[i][0]
		if c.length() < 0.2 and k > 0.5:
			continue   # 正中那块沉下去了：一汪黑血
		var sc: float = lerpf(0.98, 0.86 - 0.05 * float(h % 4), u)
		var up := Vector2(0, -float(h / 7 % 4) * 2.0 * u)
		var tilt: float = float(h % 5 - 2) * 0.07 * u
		var top := PackedVector2Array()
		var side := PackedVector2Array()
		for q in cs[i][1]:
			var z: Vector2 = c * (1.0 + 0.05 * u) + ((q as Vector2) - c).rotated(tilt) * sc
			var o: Vector2 = snap(p + Vector2(z.x, z.y * g.combat.GROUND_Y) * rr + up)
			top.append(o)
			side.append(o + Vector2(0, 4 + 2 * (h / 7 % 2)))
		w.tb_poly(side, Color(ICE[2].darkened(0.3), al))
		w.tb_poly(top, Color([ICE[0], ICE[1], ICE[0], SNOW[0], ICE[1]][h % 5], al))
	fan_fill(w, p, disc(p + Vector2(0, 2), rr * 0.2 * u, sd + 8, 5.0), Color(BLOOD[0], al))
	w.tb_line(snap(p + Vector2(-rr * 0.1, 0)), snap(p + Vector2(rr * 0.06, -3)), Color(0.7, 0.24, 0.34, al * u), 3.0)


## 单位圆碎成的冰板 [[重心, 外形], …]：撒 14 个点，各占离自己最近的那一片；六种碎法，算一次留着
var _shard_sets := {}
func _shards(v: int) -> Array:
	if _shard_sets.has(v):
		return _shard_sets[v]
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + v
	var pts: Array = [Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))]
	for t in 400:
		var q := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.95
		if pts.size() < 14 and pts.all(func(o): return (o as Vector2).distance_to(q) > 0.34):
			pts.append(q)
	var out: Array = []
	for a in pts:
		var poly := PackedVector2Array()
		for i in 18:
			poly.append(Vector2.from_angle(TAU * float(i) / 18.0) * (0.93 + 0.07 * float(i * 7 % 5) / 4.0))
		for b in pts:
			if a == b or poly.is_empty():
				continue
			var m: Vector2 = (a + b) * 0.5
			var nv: Vector2 = b - a
			var o := PackedVector2Array()   # 切掉离 b 更近的那半边
			for i in poly.size():
				var p0: Vector2 = poly[i]
				var p1: Vector2 = poly[(i + 1) % poly.size()]
				var d0: float = (p0 - m).dot(nv)
				var d1: float = (p1 - m).dot(nv)
				if d0 <= 0.0:
					o.append(p0)
				if (d0 < 0.0) != (d1 < 0.0) and d0 != d1:
					o.append(p0.lerp(p1, d0 / (d0 - d1)))
			poly = o
		if poly.size() >= 3:
			var c := Vector2.ZERO
			for q in poly:
				c += q / float(poly.size())
			out.append([c, poly])
	out.sort_custom(func(x, y): return x[0].y < y[0].y)
	_shard_sets[v] = out
	return out


## ==== 结算 ====
func _burst(t: Dictionary, now: float) -> void:
	if t.get("owner") is Dictionary and t.owner.get("dead", false):
		return
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var sd: int = h2(int(p.x) + int(a * 50.0), int(p.y))
	match str(t.lc):
		"slam":
			var c: Vector2 = p + Vector2(d.x * 62.0, d.y * 44.0 + 6.0)
			stars.append([c, now, sd, 150.0, 1.5])
			clod(c, 26, Vector2.ZERO, 340.0, 330.0)
			for i in 9:   # 扇面里的雪整片掀起来
				var a1: float = a + lerpf(-0.95, 0.95, float(i) / 8.0)
				clod(p + Vector2.from_angle(a1) * 150.0, 2, Vector2.from_angle(a1), 200.0)
			pits.append({"p": c, "r": 42.0, "t0": now, "life": 1.6, "sd": sd})
			waves.append({"p": p, "a": a, "half": float(t.half), "r0": 60.0, "r1": float(t.r), "t0": now, "dur": 0.3, "sd": sd})
			swipes.append({"c": p + Vector2(0, -54), "f": signf(d.x) if d.x != 0.0 else 1.0, "t0": now, "low": false, "a": a})
			_throw(c, 9, d, 230.0, 460.0)
			hit.boom(c, 132.0, now, sd, [Color(1.2, 1.2, 1.2), SNOW[0], SNOW[3]])
			hit.light(c, 250.0, GLARE, 0.42)
			hit.splat(c, 150.0, now, sd, SPLAT, 1.4, 40)
			hit.frost_bits(c, 12, 110.0)
			_strike(-d, now, 3.0)
		"root":   # 裂缝炸开，冰板由近到远一块接一块往两边掀翻（和崩出去的弹同一个先后）
			var L: float = float(t.len)
			plates.append({"p": _path(p, a, L, sd), "o": p, "a": a, "L": L, "t0": now, "life": float(t.get("lc_len", 1.1)), "sd": sd})
			clod_line(p + d * 40.0, p + d * L, 70.0, 150.0)
			hit.light(p + d * L * 0.45, minf(130.0, L * 0.42), GLARE, 0.32)
		"aim", "oath", "trunk", "twig":
			var L: float = float(t.len)
			var big: bool = str(t.lc) != "twig"
			vines.append({"cell": "thorn" if big else "twig", "v": sd % 2, "p": _path(p, a, L, sd), "L": L, "t0": now, "t1": float(t.get("lc_end", now + float(t.get("lc_len", 1.1))))})
			clod_line(p + d * 40.0, p + d * L, 56.0, 150.0)
			if big:   # 岔枝是跟着主藤来的，不再单独亮
				hit.light(p + d * L * 0.45, minf(130.0, L * 0.42), GLARE, 0.32)
			if str(t.lc) == "trunk":
				hit.splat(p + d * 60.0, 80.0, now, sd, SPLAT, 1.2, 14, d)
				pits.append({"p": p + d * 40.0, "r": 26.0, "t0": now, "life": float(t.get("lc_end", now + 1.0)) - now + 0.3, "sd": sd})
				_throw(p + d * 60.0, 5, d, 260.0, 380.0)
				_strike(-d, now, 2.0)
			elif str(t.lc) == "oath":
				ghosts.append({"p": p, "t0": now, "flip": d.x < 0.0})
				if now - hit_t > 0.05:
					_strike(Vector2.ZERO, now, 2.5)
		"breath", "pulse":
			novas.append({"p": p, "r": float(t.r), "t0": now, "dark": str(t.lc) == "pulse"})
			_shed(p + Vector2(0, -50), 8 if str(t.lc) == "pulse" else 3)
			hit.light(p, minf(280.0, float(t.r) * 1.3), GLARE_T, 0.4)
			hit_t = now
			shake(1.5)
		"night":
			stars.append([p, now, sd, 110.0, 1.2])
			clod(p, 16, Vector2.ZERO, 260.0, 280.0)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 30.0, "r1": 150.0, "t0": now, "dur": 0.32, "sd": sd})
			hit.light(p, 240.0, GLARE, 0.4)
			hit.splat(p, 120.0, now, sd, SPLAT, 1.3, 26)
			_strike(Vector2.ZERO, now, 2.5)
		"scar":
			clod(p, 14, Vector2.ZERO, 220.0, 280.0, [ICE[0], ICE[1], BLOOD[0], SNOW[0]])
			hit.light(p, 150.0, GLARE_R, 0.36)
			hit.splat(p, 74.0, now, sd, [BLOOD[0], BLOOD[1], ICE[1]], 1.3, 18)
			_throw(p, 5, Vector2.ZERO, 150.0, 400.0)
			stars.append([p, now, sd, 70.0, 0.7])
			_strike(Vector2.ZERO, now, 2.0)
		"stele":
			clod(p, 13, Vector2.ZERO, 190.0, 300.0)
			hit.light(p, 112.0, GLARE, 0.32)
			if int(t.get("lc_k", 0)) == 0:
				hit.splat(p, 60.0, now, sd, SPLAT, 1.1, 12)
			shake(2.5 if int(t.get("lc_k", 0)) == 0 else 1.2)
		"sweep":
			for i in 11:
				var a1: float = a + float(t.half) * lerpf(-1.0, 1.0, float(i) / 10.0)
				clod(p + Vector2.from_angle(a1) * 80.0, 3, Vector2.from_angle(a1), 420.0, 230.0)
			waves.append({"p": p, "a": a, "half": float(t.half), "r0": 70.0, "r1": float(t.r), "t0": now, "dur": 0.42, "sd": sd})
			swipes.append({"c": p + Vector2(0, -16), "f": signf(d.x) if d.x != 0.0 else 1.0, "t0": now, "low": true, "a": a})
			_throw(p + d * 80.0, 4, d, 420.0, 300.0)
			hit.light(p + d * minf(170.0, float(t.r) * 0.55), minf(180.0, float(t.r) * 0.95), GLARE, 0.36)
			for i in 3:   # 扫开的雪顺着扇面往外甩三绺
				var a2: float = a + float(t.half) * 0.62 * float(i - 1)
				hit.splat(p + Vector2.from_angle(a2) * float(t.r) * 0.7, 64.0, now, sd + i, SPLAT, 1.2, 10, Vector2.from_angle(a2))
			_strike(-d, now, 2.0)
		"rush", "step":
			var q := PackedVector2Array()
			for z in 21:
				q.append(p + d * float(t.len) * float(z) / 20.0)
			drags.append({"p": q, "t0": now, "ang": a, "sd": sd, "L": float(t.len)})
			clod(p, 12, -d, 260.0, 240.0)
			clod_line(p, p + d * float(t.len), 48.0, 190.0, SNOW if str(t.lc) == "step" else BLACK_SNOW)
			hit.light(p + d * float(t.len) * 0.9, 128.0, GLARE, 0.34)
			hit.splat(p + d * float(t.len) * 0.92, 66.0, now, sd, SPLAT, 1.2, 14, d)
			hit_t = now
			shake(2.0 if str(t.lc) == "rush" else 1.5)
		"print":
			tufts.append({"p": p, "t0": now, "sd": sd})
			clod(p, 7, Vector2.ZERO, 150.0, 260.0)
			hit.frost_bits(p, 5, 34.0)
		"pool":
			clod(p, 12, Vector2.ZERO, 200.0, 260.0, BLACK_SNOW)
			hit.splat(p, 56.0, now, sd, BLACK_SNOW, 1.2, 14)
			shake(1.5)


## 掀起几块大冰
func _throw(p: Vector2, n: int, dir: Vector2, spd: float, up: float) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in n:
		if chunks.size() >= 40:
			chunks.pop_front()
		var a: float = rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randf_range(-1.0, 1.0)
		chunks.append([p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-10, 10)), Vector2(cos(a), sin(a) * 0.7) * spd * rng.randf_range(0.4, 1.0), up * rng.randf_range(0.6, 1.0), g.t, rng.randi() % 4, rng.randi() % 2 == 0])


func _chunks(w, now: float) -> void:
	chunks = chunks.filter(func(q): return now - float(q[3]) < 2.0 * float(q[2]) / 1200.0 + 0.45)
	for q in chunks:   # 影子先画：冰块离地多高看得出来
		var u: float = minf(now - float(q[3]), 2.0 * float(q[2]) / 1200.0)
		var o: Vector2 = snap((q[0] as Vector2) + (q[1] as Vector2) * u)
		w.tb_quad(o + Vector2(-10, -2), o + Vector2(10, -2), o + Vector2(8, 4), o + Vector2(-8, 4), Color(0.05, 0.08, 0.16, 0.35))
	w.tb_flush()
	for q in chunks:
		var ft: float = 2.0 * float(q[2]) / 1200.0
		var u: float = now - float(q[3])
		var p: Vector2 = (q[0] as Vector2) + (q[1] as Vector2) * minf(u, ft)
		var z: float = maxf(0.0, float(q[2]) * u - 600.0 * u * u)
		mid_at("ice", (int(q[4]) + int(minf(u, ft) * 14.0)) % 4, p + Vector2(0, -10.0 - z), Color(1, 1, 1, clampf((ft + 0.45 - u) / 0.2, 0.0, 1.0)), q[5])


## 身上的黑裂痕：平时是几道暗痕，过一次卡点深一档；霜息起手和自我泯灭时从胸口往外亮成青白，一明一暗地跳
func _cracks(w, e: Dictionary, now: float) -> void:
	e["fr_see"] = true
	var fr = e.get("fr")
	if not (fr is Array) or now - float(fr[5]) > 0.1:
		return
	if cracks.is_empty():
		cracks = JSON.parse_string(FileAccess.get_file_as_string("res://themes/sami/data/lead_cracks.json"))
	var fs: Array = cracks.get(str(fr[0]), [])
	if fs.is_empty():
		return
	var want: float = 1.0 if raging(e, now) else 0.0
	for t in g.warns:
		if not t.done and str(t.get("lc", "")) == "breath":
			want = maxf(want, float(t.t) / float(t.dur))
	var dt: float = clampf(now - crk_t, 0.0, 0.1)
	crk_t = now
	crk = move_toward(crk, want, dt * (5.0 if want > crk else 1.8))
	var lv: int = clampi(int(e.get("gates_passed", 0)), 0, 3)
	var dim: float = [0.0, 0.45, 0.65, 0.85][lv]
	if crk < 0.02 and dim <= 0.0:
		return
	var o: Vector2 = fr[2]
	var sx: Vector2 = Vector2(-2.0 if fr[3] else 2.0, 2.0) * (fr[4] as Vector2)
	var runs: Array = fs[clampi(int(fr[1]), 0, fs.size() - 1)]
	for lay in (2 if crk > 0.02 else 1):
		for r in runs:
			var a: Vector2 = o + Vector2(float(r[0]), float(r[1])) * sx
			var b: Vector2 = o + Vector2(float(r[0]) + float(r[2]), float(r[1]) + 1.0) * sx
			var far: float = Vector2(float(r[0]), float(r[1]) + 40.0).length()
			var k: float = clampf((crk * 62.0 - far) / 10.0, 0.0, 1.0)
			if lay == 0:   # 底下：暗痕，亮的时候外面晕一圈青
				if k > 0.0:
					w.tb_quad(a - sx * 0.8, Vector2(b.x + sx.x * 0.8, a.y - sx.y * 0.8), b + sx * 0.8, Vector2(a.x - sx.x * 0.8, b.y + sx.y * 0.8), Color(TEAL[1], 0.34 * k))
				elif dim > 0.0:
					w.tb_quad(a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), Color(0.03, 0.04, 0.07, dim))
			elif k > 0.0:
				var p: float = 0.75 + 0.25 * sin(now * 9.0 - far * 0.18)
				var c: Color = (TEAL[1] as Color).lerp(TEAL[0], p) * (0.9 + 0.35 * p)
				c.a = k
				w.tb_quad(a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), c)
	w.tb_flush()


## 冲刺：身前推起一道人字形的雪犁，两翼往后甩，身后拖几道风线
func _plough(w, e: Dictionary, now: float) -> void:
	var v: float = vel.length()
	if v < 320.0:
		return
	var k: float = clampf((v - 320.0) / 500.0, 0.25, 1.0)
	var d: Vector2 = vel / v
	var nv := d.orthogonal()
	var f: Vector2 = feet(e)
	var tip: Vector2 = f + d * (48.0 + 10.0 * k) + Vector2(0, -8)
	var tick: int = int(now * 30.0)
	for y in 4:   # 一堆往前拱的雪：前沿又厚又亮，越往后越薄越淡，下沿一道蓝影（先画两翼的影子再画雪，不然一节压一节全是条纹）
		var s: float = [1.0, -1.0][y % 2]
		var o0 := tip - d * 10.0
		var i0 := o0
		for z in range(1, 9):
			var x: float = float(z) / 8.0
			var h: int = h2(tick + int(s), z)
			var o1: Vector2 = tip - d * (88.0 * x * x * k) + nv * s * (48.0 * sqrt(x) + float(h % 5)) + Vector2(0, -7.0 * sin(PI * x))
			var i1: Vector2 = tip - d * (88.0 * x * x * k + 26.0 * (1.0 - x) + 8.0) + nv * s * 48.0 * sqrt(x) * lerpf(0.35, 0.86, x) + Vector2(0, -7.0 * sin(PI * x))
			var al: float = 1.0 - 0.55 * x
			var dn := Vector2(0, 5)
			if y < 2:
				w.tb_quad(o0 + dn, o1 + dn, i1 + dn, i0 + dn, Color(SNOW[2], 0.9))
				o0 = o1
				i0 = i1
				continue
			w.tb_quad(o0, o1, i1, i0, SNOW[1])
			w.tb_quad(o0, o1, o1.lerp(i1, 0.42), o0.lerp(i0, 0.42), SNOW[0])   # 迎光的前沿亮一档
			var out: Vector2 = (nv * s * 0.75 - d * 0.45 + Vector2(0, -0.4)).normalized()   # 甩出去的雪尖
			w.tb_quad(o1 - d * 5.0, o1 + out * (9.0 + float(h % 22)) * k, o1 + d * 5.0, o1, Color(SNOW[0], al))
			o0 = o1
			i0 = i1
	for z in 5:   # 顶上翻起来的雪团
		var h: int = h2(tick, z + 50)
		var c: Vector2 = tip - d * (6.0 + float(h % 26)) + nv * (float(h / 7 % 56) - 28.0) + Vector2(0, -8.0 - float(h % 12))
		var r: float = 4.0 + float(h % 4)
		w.tb_quad(c + Vector2(-r, 0), c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r * 0.7), SNOW[z % 2])
	for z in 14:   # 翻滚着往两翼让开的雪块：大小不一，明暗两三档
		var h: int = h2(tick / 2, z + 90)
		var x: float = fmod(float(h % 100) / 100.0 + now * 2.2, 1.0)
		var c: Vector2 = snap(tip - d * (88.0 * x * x * k + 6.0) + nv * (1.0 if z % 2 else -1.0) * (42.0 * sqrt(x) + float(h / 9 % 12) - 4.0) + Vector2(0, -7.0 * sin(PI * x) - float(h / 11 % 9)))
		var s1: float = PX * (2.0 + float(h / 13 % 4) * (1.0 - 0.5 * x))
		w.tb_quad(c, c + Vector2(s1 + PX, 0), c + Vector2(s1 + PX, s1), c + Vector2(0, s1), SNOW[h / 17 % 3])
	for i in 6:
		var h: int = h2(tick / 2, i)
		var c: Vector2 = f + nv * (float(h % 80) - 40.0) - d * (40.0 + float(h % 37)) + Vector2(0, -float(h % 70))
		w.tb_quad(c, c + nv * 1.5, c - d * (60.0 + 70.0 * k), c - nv * 1.5, Color(1.0, 1.05, 1.1, 0.55 * k))
	w.tb_flush()


## 砸出来的坑：翻起的雪沿、黑底，沿上竖着几块顶起来的冰板；最后 0.4 秒被雪填上
func _pits(w, now: float) -> void:
	pits = pits.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in pits:
		var u: float = now - float(q.t0)
		var al: float = clampf((float(q.life) - u) / 0.4, 0.0, 1.0)
		var r: float = float(q.r) * (0.7 + 0.3 * ease_out(u / 0.08)) * (0.6 + 0.4 * al)
		fan_fill(w, q.p, disc(q.p, r * 1.2, q.sd, 5.0), Color(SNOW[1], al))
		fan_fill(w, q.p, disc(q.p + Vector2(0, 2), r, int(q.sd) + 1, 5.0), Color(0.15, 0.18, 0.28, al))
		fan_fill(w, q.p, disc(q.p + Vector2(0, 5), r * 0.62, int(q.sd) + 2, 4.0), Color(DARK[0], al))
		w.tb_flush()
		var n: int = 9 if float(q.r) > 30.0 else 6
		for i in n:   # 从后往前叠
			var a: float = -PI * 0.5 + PI * [0.0, 0.2, -0.24, 0.42, -0.46, 0.64, -0.68, 0.84, -0.9][i]
			mid_at("ice", h2(int(q.sd), i) % 4, gp(q.p, r * 1.1, a) + Vector2(0, -8), Color(1.7, 1.7, 1.8, al) if u < 0.06 else Color(1, 1, 1, al), i % 2 == 0)
	w.tb_flush()


## 抡锤的弧光：从头顶后面抡到身前（或贴着地扫过去），越靠锤头越宽，尾巴很快追上来
func _swipes(w, now: float) -> void:
	swipes = swipes.filter(func(q): return now - float(q.t0) < 0.16)
	for q in swipes:
		var u: float = (now - float(q.t0)) / 0.16
		var pa := Vector2.ZERO
		var pb := Vector2.ZERO
		var pm := Vector2.ZERO
		for z in 15:
			var f: float = lerpf(u * 0.75, 1.0, float(z) / 14.0)
			var a: float = lerpf(-2.3, 0.62, f)
			var o := Vector2(cos(a) * float(q.f), sin(a))
			var rr := 78.0
			if q.low:
				a = float(q.a) + float(q.f) * lerpf(-1.7, 1.1, f)
				o = Vector2(cos(a), sin(a) * 0.72)
				rr = 96.0
			var th: float = 30.0 * pow(f, 1.4) * (1.0 - 0.5 * u)
			var p0: Vector2 = (q.c as Vector2) + o * rr
			var p1: Vector2 = (q.c as Vector2) + o * (rr - th)
			var p2: Vector2 = (q.c as Vector2) + o * (rr - th * 0.45)
			if z > 0:
				w.tb_quad(pa, p0, p1, pb, Color(0.3, 0.34, 0.46, 0.75 * (1.0 - u)))
				w.tb_quad(pa, p0, p2, pm, Color(SNOW[1], 1.0 - 0.6 * u))
				w.tb_quad(pa, p0, p0.lerp(p2, 0.4), pa.lerp(pm, 0.4), Color(1.12, 1.16, 1.2, 1.0 - 0.4 * u))   # 只有刃口一线最亮
			pa = p0
			pb = p1
			pm = p2
	w.tb_flush()


## 命中：本体后坐（dir = 往哪边坐，ZERO = 只压扁一下）+ 轻震
func _strike(dir: Vector2, now: float, px: float) -> void:
	hit_t = now
	if dir != Vector2.ZERO:
		kick = {"d": dir, "t0": now}
	shake(px)


## ==== 荆棘 ====
## 从 p 朝 a 长 L：中线轻轻弯，离直线不超过 6 像素（判定是直线）
func _path(p: Vector2, a: float, L: float, sd: int) -> PackedVector2Array:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var n: int = maxi(4, int(L / 20.0))
	var o := PackedVector2Array()
	var ph: float = float(sd % 628) / 100.0
	for i in n + 1:
		var x: float = L * float(i) / float(n)
		o.append(p + d * x + nv * (sin(x * 0.021 + ph) * 4.0 + sin(x * 0.047 + ph * 2.0) * 2.0) * minf(1.0, x / 50.0))
	return o


## u = 长出来多少（0–1）：梢头一直是尖的，从根上往外推
func _thorn(cell: String, v: int, p: PackedVector2Array, L: float, u: float, col: Color, k := 1.0, off := Vector2.ZERO, bright := false) -> void:
	var c: Array = CELLS[cell]
	var tl: float = maxf(float(c[2]) * PX, L)
	var m: float = clampf(u, 0.0, 1.0) * float(p.size() - 1)
	var n: int = int(m)
	if m < 1.0:
		return
	var q := PackedVector2Array(p.slice(0, n + 1))
	if m - float(n) > 0.02:
		q.append(p[n].lerp(p[n + 1], m - float(n)))
	var us := PackedFloat32Array()
	for i in q.size():
		us.append(clampf(1.0 - (L * (m - minf(float(i), m)) / float(p.size() - 1)) / tl, 0.0, 1.0))
	strip(q, us, cell, v, float(c[3]) * PX * 0.5 * k, col, off, bright)


func _vines(w, now: float) -> void:
	vines = vines.filter(func(q): return now < float(q.t1) + 0.4)
	for q in vines:
		var u: float = now - float(q.t0)
		var dead: float = clampf((now - float(q.t1)) / 0.4, 0.0, 1.0)
		rag(w, q.p, 0.0, clampf(u / 0.1, 0.0, 1.0), 13.0, int(q.v) + 3, [[1.0, Color(0.1, 0.13, 0.22, 0.6 * (1.0 - dead))]])   # 拱开的地
	w.tb_flush()
	for pass_i in 2:
		for q in vines:
			var u: float = now - float(q.t0)
			var dead: float = clampf((now - float(q.t1)) / 0.4, 0.0, 1.0)
			var gr: float = ease_out(0.3 + u / 0.17) * (1.0 - 0.3 * dead)
			if pass_i == 0:
				_thorn(q.cell, q.v, q.p, q.L, gr, Color(0.0, 0.0, 0.05, 0.34 * (1.0 - dead)), 1.0 - 0.3 * dead, Vector2(0, 8))
			else:   # 冒头那两帧发白，枯的时候褪成灰
				var c: Color = Color(1.9, 1.9, 2.0) if u < 0.07 else Color.WHITE.lerp(Color(0.62, 0.66, 0.74, 0.0), dead)
				_thorn(q.cell, q.v, q.p, q.L, gr, c, 1.0 - 0.3 * dead, Vector2.ZERO, true)


## 重锤那三道裂缝上，冰板掀在哪 [点, 第几处, 翻不翻]：五处，左右交错，和 lead.gd 里崩弹的五处对上（110 起，隔 75）
func _plate_at(p: Vector2, a: float, L: float, sd: int) -> Array:
	var o: Array = []
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	for i in 5:
		var h: int = h2(sd, i + 70)
		var s1: float = 1.0 if (i + sd) % 2 == 0 else -1.0
		var q: Vector2 = p + d * minf(L - 14.0, 110.0 + 75.0 * float(i) + float(h % 16) - 8.0) + nv * s1 * (15.0 + float(h / 16 % 7))
		o.append([q, i, nv.x * s1 < 0.0 if absf(nv.x) > 0.25 else h % 2 == 0])
	return o


## 冰板：翘起来 → 掀到最高 → 往外倒 → 摔碎，碎块过一会儿陷回雪里
func _plates(w, now: float) -> void:
	plates = plates.filter(func(q): return now - float(q.t0) < float(q.life) + 0.35)
	for q in plates:
		var u: float = now - float(q.t0)
		var shut: float = clampf((u - float(q.life)) / 0.35, 0.0, 1.0)
		rag(w, q.p, 0.5 * shut, 1.0 - 0.48 * shut, (12.0 + 5.0 * ease_out(u / 0.07)) * (1.0 - 0.5 * shut), int(q.sd), [[1.0, SNOW[0]], [0.76, DARK[2]], [0.56, DARK[1]], [0.34, DARK[0]]])
	w.tb_flush()
	for q in plates:
		var u0: float = now - float(q.t0)
		for c in _plate_at(q.o, q.a, q.L, q.sd):
			var u: float = u0 - 0.055 * float(c[1])
			if u < 0.0:
				continue
			var key: String = "c%d" % int(c[1])
			if not q.has(key):
				q[key] = true
				clod(c[0], 4, Vector2.ZERO, 140.0, 240.0)
			if u > 0.3 and not q.has(key + "b"):   # 摔在地上那一下
				q[key + "b"] = true
				clod(c[0], 4, Vector2.ZERO, 170.0, 130.0, ICE)
			var gone: float = clampf((u0 - float(q.life) + 0.1) / 0.35, 0.0, 1.0)
			var i: int = 0 if u < 0.04 else (1 if u < 0.17 else (2 if u < 0.3 else 3))
			var hop: float = PX * roundf(5.0 * sin(clampf(u / 0.3, 0.0, 1.0) * PI))
			stand("plate", i, (c[0] as Vector2) - Vector2(0, hop), Vector2(22, 34), Color(1.6, 1.6, 1.7) if u < 0.06 else lit(c[0]), c[2], roundf(24.0 * gone * gone))


## 脚印里炸开的霜：一团雪粉鼓开、散掉，地上留一朵霜花慢慢淡
func _tufts(_w, now: float) -> void:
	tufts = tufts.filter(func(q): return now - float(q.t0) < 0.95)
	for q in tufts:
		var u: float = now - float(q.t0)
		mid_at("fl_l", int(q.sd) % 2, q.p, Color(1.8, 1.8, 1.9) if u < 0.06 else Color(1, 1, 1, clampf((0.95 - u) / 0.35, 0.0, 1.0)))
		if u < 0.46:
			stand("puff", 0 if u < 0.035 else (1 if u < 0.16 else (2 if u < 0.3 else 3)), (q.p as Vector2) + Vector2(0, 6), Vector2(24, 35), Color(1.5, 1.5, 1.6) if u < 0.06 else lit(q.p), int(q.sd) % 2 == 0)


## ==== 冬夜：荆棘拧成一整圈往里收，圈外压暗、飘黑雪 ====
func _night_ground(w, e: Dictionary, now: float) -> void:
	var wi = e.get("winter2")
	if wi is Dictionary and now >= float(wi.t0) - 0.3:
		night = {"c": e.pos, "r": float(wi.r), "t0": float(wi.t0) - 0.3, "t1": INF}
	elif not night.is_empty() and float(night.t1) == INF:
		night.t1 = now
	if night.is_empty():
		return
	if now - float(night.t1) > 0.5:
		night = {}
		return
	var fa: float = _night_a(now)
	var c: Vector2 = night.c
	var n := 48
	for i in n:   # 圈外整片压暗，边就藏在荆棘底下（分深浅会多出一圈假边界；要铺得比屏幕远，他在场边时人还在另一头）
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var r: float = night.r
		w.tb_quad(gp(c, r, a0), gp(c, r, a1), gp(c, r + 3000.0, a1), gp(c, r + 3000.0, a0), Color(NIGHT, 0.48 * fa))
	if float(night.t1) == INF and g.vrng.randf() < 0.8:
		_shed(gp(c, float(night.r) + g.vrng.randf_range(20.0, 340.0), g.vrng.randf() * TAU) + Vector2(0, -60), 1)


func _night_a(now: float) -> float:
	return clampf((now - float(night.t0)) / 0.3, 0.0, 1.0) * clampf(1.0 - (now - float(night.t1)) / 0.45, 0.0, 1.0)


func _night(_w, now: float) -> void:
	if night.is_empty():
		return
	var fa: float = _night_a(now)
	for i in 2:   # 两股对着绕，各绕一圈多一点，接头压在另一股上：哪里都不断
		for sh in [true, false]:
			_wreath(night.c, float(night.r), i, Color(0.0, 0.0, 0.05, 0.36 * fa) if sh else Color(1, 1, 1, fa), Vector2(0, 9) if sh else Vector2.ZERO, now, not sh)


func _wreath(c: Vector2, r: float, i: int, col: Color, off: Vector2, now: float, bright: bool) -> void:
	var circ: float = TAU * r * 0.87
	var n: int = maxi(40, int(circ * 1.14 / 22.0))
	var p := PackedVector2Array()
	var us := PackedFloat32Array()
	var hs := PackedFloat32Array()
	var s: float = 1.0 if i == 0 else -1.0
	var turn: float = now * 0.22 * s   # 慢慢绞紧
	for z in n + 1:
		var f: float = float(z) / float(n)
		var a: float = [PI * 0.5, -PI * 0.5][i] + turn + s * TAU * 1.14 * (f - 0.5)
		p.append(gp(c, r + 9.0 * sin(a * 7.0 + float(i) * PI) + 3.0 * sin(a * 17.0 + float(i)), a))
		var x: float = circ * 1.14 * f
		var tail: float = minf(x, circ * 1.14 - x)
		us.append(1.0 - 0.6 * tail / 180.0 if tail < 180.0 else 0.06 + 0.34 * absf(fmod((tail - 180.0) / 400.0 + 1.0, 2.0) - 1.0))
		hs.append(1.0)
	strip(p, us, "thorn", i, 40.0, col, off, bright, hs)


## ==== 拖痕和脚印 ====
func _drags(w, now: float) -> void:
	drags = drags.filter(func(q): return now - float(q.t0) < 1.7)
	for q in drags:
		var u: float = now - float(q.t0)
		var al: float = clampf((1.7 - u) / 0.5, 0.0, 1.0)
		var go: float = clampf(u / 0.32, 0.0, 1.0)
		var nv: Vector2 = Vector2.from_angle(q.ang).orthogonal() * 12.0
		var side := PackedVector2Array()
		for z in q.p:
			side.append(z + nv)
		rag(w, side, 0.0, go, 9.0, q.sd, [[1.0, Color(SNOW[0], 0.7 * al)], [0.7, Color(0.24, 0.3, 0.44, 0.9 * al)], [0.36, Color(0.1, 0.12, 0.2, 0.9 * al)]])
	w.tb_flush()
	for q in drags:
		var u: float = now - float(q.t0)
		var al: float = clampf((1.7 - u) / 0.5, 0.0, 1.0)
		var d := Vector2.from_angle(q.ang)
		var m: int = int(float(q.L) * clampf(u / 0.32, 0.0, 1.0) / 40.0)
		for z in m:
			mid_at("foot", z % 2, (q.p[0] as Vector2) + d * (24.0 + 40.0 * float(z)) + d.orthogonal() * (-10.0 if z % 2 else -24.0), Color(1, 1, 1, 0.85 * al), d.x < 0.0)


## ==== 黑痕留下的冰面 ====
func _scars(w, e: Dictionary, now: float) -> void:
	for x in e.get("ice", []):
		var al: float = clampf((float(x.until) - now) / 0.4, 0.0, 1.0)
		_scar(w, x.pos, float(x.r), clampf(0.7 + (now - float(x.get("t0", now - 1.0))) * 3.0, 0.0, 1.0), h2(int(x.pos.x), int(x.pos.y)) % 997, al)
	w.tb_flush()


## ==== 剥离本我：黑水和手 ====
func _pools(w, e: Dictionary, now: float) -> void:
	var pl = e.get("pull")
	if not (pl is Dictionary):
		return
	var t0: float = float(pl.t0) + 1.0
	var out: float = clampf((float(pl.t1) - now) / 0.3, 0.0, 1.0)
	if now < t0:
		return
	var best: Vector2 = pl.pts[0]
	for p in pl.pts:
		if p.distance_to(g.ppos) < best.distance_to(g.ppos):
			best = p
		var sd: int = h2(int(p.x), int(p.y)) % 997
		var r: float = 66.0 * (0.4 + 0.6 * out)
		for i in 8:
			rag(w, crack(p, TAU * (float(i) + 0.4) / 8.0, r * 0.7, r * 1.5, sd + i), 0.0, 1.0, 7.0, sd + i, [[1.0, Color(DARK[1], out)], [0.55, Color(DARK[0], out)]])
		fan_fill(w, p + Vector2(0, -3), disc(p + Vector2(0, -3), r + 5.0, sd, 4.0), Color(SNOW[1], 0.9 * out))   # 翻起来的冰沿
		fan_fill(w, p, disc(p, r, sd + 1, 4.0), Color(0.02, 0.02, 0.05, out))
		for i in 2:   # 水面上两道慢慢荡开的冷光
			var f: float = fmod(now * 0.5 + float(i) * 0.5, 1.0)
			var q := PackedVector2Array()
			for z in 13:
				q.append(gp(p, r * (0.2 + 0.7 * f), PI * 1.05 + PI * 0.9 * float(z) / 12.0))
			for z in 12:
				w.tb_line(q[z], q[z + 1], Color(0.42, 0.52, 0.64, 0.7 * (1.0 - f) * out), 2.0)
	var to: Vector2 = best - g.ppos
	if to.length() > 74.0:   # 往哪边拽：黑水顺着地面够到队长脚下，箭头往那边流
		var q := PackedVector2Array()
		var L: float = to.length()
		var nv: Vector2 = to.normalized().orthogonal()
		for z in 17:
			var f: float = float(z) / 16.0
			q.append(best.lerp(g.ppos + Vector2(0, 8), f) + nv * sin(f * 9.0 - now * 5.0) * 9.0 * sin(PI * f))
		rag(w, q, 0.0, clampf((now - t0) / 0.35, 0.0, 1.0) * out, 13.0, 5, [[1.0, Color(DARK[1], 0.85)], [0.72, Color(0.02, 0.02, 0.05)]])
		for i in 3:
			var x: float = fmod(now * 1.4 + float(i) / 3.0, 1.0)
			_chevron(w, g.ppos + Vector2(0, 8) + to / L * (22.0 + 74.0 * x), to.angle(), 13.0, Color(COLD, 0.95 * minf(1.0, minf(x, 1.0 - x) * 5.0) * out))
	w.tb_flush()
	for p in pl.pts:
		var s: float = 1.0 if g.ppos.x >= p.x else -1.0
		for i in 4:
			var u: float = ease_out((now - t0 - 0.07 * float(i)) / 0.28) * out
			if u <= 0.02:
				continue
			var h: int = h2(int(p.x) + i, 7)
			var fr: int = (i + int(now * 3.2 + float(h % 10) * 0.3)) % 4   # 抓一下、松一下
			var b: Vector2 = p + Vector2([-34.0, 30.0, -8.0, 14.0][i] + s * 6.0, [-10.0, -6.0, 6.0, 20.0][i])
			stand("hand", fr, b + Vector2(roundf(sin(now * 4.0 + float(h % 60)) * 2.0) * PX, 0), Vector2(17, 50), Color.WHITE, s < 0.0, 52.0 * (1.0 - u))


## ==== 他留下的盔（停驻点）====
func _helms(fx, w, e: Dictionary, now: float) -> void:
	for st in e.get("stops", []):
		if st.gone:
			if not st.has("lc_gone"):
				st["lc_gone"] = true
				clod(st.pos, 14, Vector2.ZERO, 200.0, 260.0)
			continue
		var p: Vector2 = st.pos
		var on: bool = now >= float(st.next) and float(st.lit) > now
		var used: bool = float(e.get("helm_until", 0.0)) > now and (e.get("helm_p", Vector2.INF) as Vector2).distance_to(p) < 1.0
		var occ: float = clampf(float(st.get("occ", 0.0)) / 1.5, 0.0, 1.0)
		if on or used:
			fx._gold_beat(w, PackedVector2Array([p + Vector2(-34, 6), p + Vector2(34, 6), p + Vector2(34, -18), p + Vector2(32, -30), p + Vector2(18, -54), p + Vector2(4, -66), p + Vector2(-12, -64), p + Vector2(-26, -46), p + Vector2(-32, -18)]), p + Vector2(0, -26), now)
		if not used and now >= float(st.next) and not (st.get("guard") is Dictionary):   # 站进这一圈里点亮；进度从顶上顺时针长满
			var q: PackedVector2Array = disc(p, 40.0, 1, 0.0)
			for i in q.size():
				w.tb_line(q[i], q[(i + 1) % q.size()], Color(0.16, 0.1, 0.02, 0.5), 7.0)
			for i in q.size():
				w.tb_line(q[i], q[(i + 1) % q.size()], Color(GOLD, 1.0 if on else 0.85), 3.0)
			var m: int = int(32.0 * occ)
			for i in m:
				var a0: float = -PI * 0.5 + TAU * float(i) / 32.0
				w.tb_line(gp(p, 40.0, a0), gp(p, 40.0, a0 + TAU / 32.0), Color(GOLD.r * 1.3, GOLD.g * 1.3, GOLD.b * 1.2), 5.0)
		w.tb_flush()
		var dim: Color = lit(p) * (Color(0.78, 0.82, 0.9) if now < float(st.next) and not used else Color.WHITE)
		stand("helm", 1 if on or used or occ > 0.5 else 0, p + Vector2(0, 4), Vector2(18, 36), glow if on or used else dim)


## ==== 战士碑林 ====
func _steles(e: Dictionary, now: float) -> void:
	for o in e.get("obst", []):
		if not o.has("lc_v"):
			continue
		if not o.has("lc_t0"):
			o["lc_t0"] = now
		var p: Vector2 = o.pos
		var up: float = now - float(o.lc_t0)
		var left: float = float(o.until) - now
		var off: float = now - float(o.get("off", now + 1.0))   # 队长冲过去带起的风把雪拂掉了多久（负 = 没拂）
		if off >= 0.0:
			_brushed(o, p, now, off, left)
			continue
		if left < 0.05 and not o.has("lc_x"):   # 碎成黑雪
			o["lc_x"] = true
			clod(p + Vector2(0, -30), 12, Vector2.ZERO, 170.0, 220.0, BLACK_SNOW)
			for i in 6:
				_shed(p + Vector2(0, -16.0 * float(i)), 1)
		var flip: bool = h2(int(p.x), 3) % 2 == 0
		var q: Vector2 = p + Vector2(roundf(sin(now * 60.0)) * PX if left < 0.35 else 0.0, 4.0)
		var cut: float = 52.0 * (1.0 - ease_out(up / 0.12)) if up < 0.12 else 0.0
		var raise: float = now - float(o.get("lc_up", -9.0))
		var i: int = int(o.lc_v)
		var arm: bool = raise >= 0.0 and raise < 1.35   # 和他一起举起武器：换成立锤的姿势，青影从雪里透出来
		if arm:
			flip = own.x < p.x
			i = 0 if raise < 1.0 else 2
		if up > 0.12 and left > 0.35 and g.dash_ready() and p.distance_to(g.ppos) < g.dash_dist() + 40.0:   # 够得着、冲刺也好了：套一圈金边（和点亮的盔同一种金，都是对你有利的）
			var hb: float = 0.5 + 0.5 * sin(now * 9.0)
			stand("rim", i, q, FOOT + Vector2(2, 2), Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb)), flip, cut)
		stand("war", i, q, FOOT, Color(1.8, 1.8, 1.9) if up < 0.07 else lit(p), flip, cut)
		if arm:
			stand("ghost", i, q, FOOT, Color(1, 1, 1, 0.85 if raise < 1.0 else 0.6), flip, cut)


## 拂去积雪（RO3-END-2：寒檀走过碑林，用风拂去断角上的雪）：雪和黑雪顺着冲刺的方向吹走，露出底下的盔和披风，不再响应他；到时候新雪又把它盖回去
func _brushed(o: Dictionary, p: Vector2, now: float, off: float, left: float) -> void:
	var d: Vector2 = o.get("off_d", Vector2.RIGHT)
	if not o.has("lc_off"):
		o["lc_off"] = true
		for k in 4:   # 从盔顶到脚一层层吹掉
			clod(p + Vector2(0, -6), 6, d, 300.0, 200.0 + 70.0 * float(k))
		clod(p + Vector2(0, -6), 8, d, 340.0, 320.0, BLACK_SNOW)
		tufts_wind.append({"p": p, "d": d, "t0": now})
	if left < 0.3 and not o.has("lc_x"):
		o["lc_x"] = true
		clod(p, 10, Vector2.ZERO, 120.0, 160.0)
	var i: int = int(o.lc_v)
	stand("bare", i, p + Vector2(0, 4), FOOT, Color(1.7, 1.7, 1.8) if off < 0.07 else lit(p), h2(int(p.x), 3) % 2 == 0, 52.0 * ease_out(1.0 - left / 0.3) if left < 0.3 else 0.0)


## 冲刺掠过带起的风：三圈风贴着碑身从下往上绕过去，再顺着冲刺的方向散
func _winds(w, now: float) -> void:
	tufts_wind = tufts_wind.filter(func(q): return now - float(q.t0) < 0.45)
	for q in tufts_wind:
		for i in 3:
			var u: float = clampf((now - float(q.t0) - 0.04 * float(i)) / 0.37, 0.0, 1.0)
			if u <= 0.0 or u >= 1.0:
				continue
			var d: Vector2 = q.d
			var turn: float = 1.0 if d.x >= 0.0 else -1.0
			var head: float = (-PI * 1.1 if turn > 0.0 else PI * 0.1) + turn * TAU * 0.95 * ease_out(u)
			var tail: float = turn * lerpf(0.5, 2.5, sin(u * PI))
			var c: Vector2 = (q.p as Vector2) + Vector2(0, -8.0 - 28.0 * float(i)) + d * 34.0 * u * u
			var rx: float = 54.0 - 8.0 * float(i) + 14.0 * u
			var pts := PackedVector2Array()
			for k in 15:
				var a: float = head - tail * (1.0 - float(k) / 14.0)
				pts.append(snap(c + Vector2(cos(a) * rx, sin(a) * rx * 0.34)))
			var al: float = 1.0 - u * u * u
			for k in 14:   # 雪地本来就白：底下衬一道深蓝，风才看得见；尾细头粗
				w.tb_line(pts[k], pts[k + 1], Color(0.1, 0.2, 0.34, 0.6 * al * minf(1.0, float(k + 2) / 6.0)), 5.0 if k < 7 else 8.0)
			for k in 14:
				w.tb_line(pts[k], pts[k + 1], Color(1.2, 1.25, 1.3, al * minf(1.0, float(k + 2) / 5.0)), 2.0 if k < 7 else 4.0)
	w.tb_flush()


## 停驻点站起来的战士影子：举着武器等，荆棘冒头那一下甩出去，然后散掉
func _ghosts(e: Dictionary, now: float) -> void:
	for t in g.warns:
		if not t.done and str(t.get("lc", "")) == "oath" and is_same(t.owner, e) and not _on_stele(e, t.pos):
			var u: float = clampf(float(t.t) / 0.25, 0.0, 1.0)
			stand("ghost", 0, (t.pos as Vector2) + Vector2(0, -8), FOOT, Color(1.1, 1.1, 1.1, 0.92 * u), own.x < t.pos.x, 52.0 * (1.0 - ease_out(u)))
	ghosts = ghosts.filter(func(q): return now - float(q.t0) < 0.6)
	for q in ghosts:
		if not _on_stele(e, q.p):
			stand("ghost", 2, (q.p as Vector2) + Vector2(0, -8), FOOT, Color(1.1, 1.1, 1.1, 0.92 * clampf((0.6 - (now - float(q.t0))) / 0.3, 0.0, 1.0)), q.flip)


func _on_stele(e: Dictionary, p: Vector2) -> bool:
	return e.get("obst", []).any(func(o): return o.has("lc_v") and (o.pos as Vector2).distance_to(p) < 6.0)


## ==== 霜息：雪花从身上炸开，一圈青环推到边 ====
func _nova_rings(w, now: float) -> void:
	novas = novas.filter(func(q): return now - float(q.t0) < 0.75)
	for q in novas:
		var u: float = now - float(q.t0)
		var k: float = ease_out(u / 0.3)
		var al: float = clampf((0.62 - u) / 0.32, 0.0, 1.0)
		if al <= 0.0:
			continue
		if u < 0.1:   # 炸开那一下
			fan_fill(w, q.p, disc(q.p, float(q.r) * 0.55, 7, 9.0), Color(1.25, 1.3, 1.3, 0.75))
		var r: float = float(q.r) * lerpf(0.25, 1.0, k)
		var gy: float = g.combat.GROUND_Y
		if q.dark:
			w.tb_arc(q.p, r - 9.0, 0.0, TAU, 14.0 * al, Color(0.03, 0.03, 0.07, 0.8 * al), 56, gy)
		w.tb_arc(q.p, r - 4.0, 0.0, TAU, 12.0 * al + 2.0, Color(TEAL[2], 0.75 * al), 56, gy)
		w.tb_arc(q.p, r, 0.0, TAU, 6.0, Color(TEAL[1].r * 1.15, TEAL[1].g * 1.15, TEAL[1].b * 1.15, al), 56, gy)
		w.tb_arc(q.p, r + 2.0, 0.0, TAU, 2.0, Color(1.2, 1.25, 1.25, al), 56, gy)
	w.tb_flush()


func _nova_flakes(_w, now: float) -> void:
	for q in novas:
		var u: float = now - float(q.t0)
		var k: float = ease_out(u / 0.5)
		var c: Vector2 = (q.p as Vector2) + Vector2(0, -34.0 * (1.0 - k))
		for i in 18:   # 从身子四周往外飞，不盖住他
			var h: int = h2(int(float(q.t0) * 60.0), i)
			var f: float = (0.45 + 0.55 * float(h % 100) / 100.0) if i > 4 else 0.62
			var a: float = TAU * (float(i) * 0.382 + float(h / 100 % 40) / 200.0)
			var p: Vector2 = gp(c, float(q.r) * 0.92 * lerpf(0.36, f, k), a)
			var big: int = (2 if i < 5 else (1 if i < 12 else 0)) - int(u / 0.24)   # 越飞越小
			if big < 0 or (u > 0.62 and i % 2 == 0):
				continue
			var al: float = clampf((0.75 - u) / 0.25, 0.0, 1.0)
			mid_at(["fl_s", "fl_m", "fl_l"][big], (h + int(u * 9.0)) % 2, p, Color(0.16, 0.17, 0.24, al) if q.dark and i % 3 == 0 else Color(glow, al))

extends "res://themes/sami/mech/canon_kit.gd"
## 「纠缠藤蔓」「古老藤蔓」的画面（照原作改，docs/448 §14）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里它是一团灰褐的毛，长在一截盘起来的粗根上：没有刺，靠一条带钩爪的藤臂打人——普攻把藤臂直着刺出去，技能把藤臂抡过头顶砸在地上、按着不放。
## 每一招都从「藤臂」和「地底下的根」长出来：直刺 / 横抽 = 藤臂伸长；致幻缠绕 / 纠缠 / 盘根 / 自然之怒 = 砸完地，根从别处顶破冻土；
## 纠缠怕火：热泵口的熔岩、着火的藤痕；古老怕源石：地上的活性源石，踩上去身上也长。
## 伤人的边：根和藤臂一律暗红 → 冷白；火一律暗橙 → 亮黄白。判定没有缺口的，边不许断。
## vine.gd 的每条预警带 vc 标记，这里按标记画。小件烘在 fx/vine/canon.png（tools/sami_vine_props_gen.py，1 纹素 = 2 世界像素），格子表和那边核对，两边要一起改。
## mech_fx 每次当参数传进来，不存在自己身上：两边互相存着会成环，退出时漏资源。

const PATH := "res://themes/sami/fx/vine/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]；分两色的前一半纠缠（青绿）、后一半古老（酒红）
	"arm": [0, 0, 320, 40, 2],
	"root": [0, 40, 320, 28, 2],
	"burst": [0, 68, 52, 60, 6],
	"slab": [312, 68, 46, 30, 4],
	"ori": [496, 68, 30, 38, 4],
	"sprout": [312, 98, 22, 26, 6],
	"lump": [444, 106, 22, 20, 3],
	"lava": [510, 106, 14, 14, 4],
	"shard": [566, 106, 12, 12, 4],
	"tend": [0, 128, 22, 26, 8],
	"leg": [176, 128, 34, 22, 8],
	"flame": [448, 128, 14, 22, 4],
	"bark": [504, 128, 14, 12, 3],
}

const RED := Color8(158, 34, 38)          # 伤人的边：暗红起，越近越冷白
const COLD := Color8(232, 242, 250)
const EMB := Color8(196, 62, 16)          # 火的边：暗橙起，越近越亮黄白
const HOT := Color8(255, 240, 180)
const SOIL := [Color8(196, 156, 114), Color8(150, 106, 68), Color8(100, 68, 44), Color8(58, 40, 30)]
const SOIL_S := [Color8(238, 246, 252), Color8(158, 114, 74), Color8(108, 74, 48), Color8(66, 46, 34)]   # 崩起来的：带一点雪
const DARK := [Color8(20, 14, 14), Color8(66, 48, 40), Color8(150, 122, 98)]   # 深缝：芯、边、刚裂开时的边
const TB = preload("res://scripts/render/tri_batch.gd")
const CRUST := Color8(74, 38, 30)   # 熔岩面上结的壳
const FIRE := [Color8(255, 250, 214), Color8(255, 196, 78), Color8(246, 116, 30), Color8(176, 46, 18), Color8(58, 16, 12)]
const BARK := [Color8(150, 132, 118), Color8(92, 76, 68), Color8(46, 38, 38)]
const TIP := [[Color8(120, 236, 186), Color8(30, 158, 112)], [Color8(240, 112, 152), Color8(168, 36, 84)]]
const GOLD := Color(0.957, 0.753, 0.306)

var arms: Array = []       # 刺出去的藤臂 {p, a, L, t0, k: 哪一只}
var sweeps: Array = []     # 横扫的藤臂 {p, a, half, r, t0, k}
var roots: Array = []      # 钻出来的长根 {p: 中线点, L, t0, grow: 几秒长完, t1: 开始缩的时刻, k}
var arches: Array = []     # 拱出地面又扎回去的根 {a, b, t0, k}
var bursts: Array = []     # 顶破冻土的根丛 {c: [[点, 哪一件, 翻不翻]…], t0, life, k, big}
var pits: Array = []       # 翻开的坑 {p, r, t0, life, sd}
var waves: Array = []      # 往外推的一圈土浪 {p, a, half, r0, r1, t0, dur, sd}
var chunks: Array = []     # 飞起来的大块 [地上的点, 横着的速度, 往上的速度, 几时, 哪种, 哪一块, 翻不翻]
var jets: Array = []       # 喷起来的熔岩 {p, r, h: 多高, t0, sd}
var vr := Rect2(-1e6, -1e6, 2e6, 2e6)   # 屏幕范围，每帧开头取一次
var ori_tri := {}          # 源石地切好的三角形
var pools: Array = []      # 溅在地上的熔岩 {p, r, t0, life, sd}
var burns: Array = []      # 沿裂缝烧过去的火 {a, b, t0, sd}
var fires: Array = []      # 地上一簇火 {p, t0, sd, ori: 是不是源石}
var hit_t := -9.0          # 上一次砸下来的时刻
var kick_id := -1          # 后坐的是哪一只
var seen_v := {}           # 熔岩口几时裂开的
var in_done := {}          # 登场 / 进二幕 / 钻地画过没有


func _init(game) -> void:
	super(game)
	cells = CELLS


## 还有没散完的（它倒下以后照样画完）
## 在不在屏幕里（r = 这件东西有多大）
func seen(p: Vector2, r: float) -> bool:
	return p.x > vr.position.x - r and p.x < vr.end.x + r and p.y > vr.position.y - r and p.y < vr.end.y + r


func busy() -> bool:
	return not (arms.is_empty() and sweeps.is_empty() and roots.is_empty() and arches.is_empty() and bursts.is_empty() and pits.is_empty() and waves.is_empty()
		and chunks.is_empty() and jets.is_empty() and pools.is_empty() and burns.is_empty() and fires.is_empty() and clods.is_empty() and stars.is_empty())


static func kind(e) -> int:
	return 1 if e is Dictionary and str(e.get("type", "")) == "vine2" else 0


## ---- 三层：ground 预警下面，mid 预警上面单位下面，front 单位上面。es = 在场的藤蔓（一般一只）
func ground(_fx, w, es: Array, now: float) -> void:
	begin(PATH)
	vr = w.view_rect(0.0)
	own = Vector2.INF
	for t in g.warns:   # 结算了的预警这里先接住，同一帧就长出来（mech_fx 要到最上层才处理）
		if t.done and not t.has("cr_b") and t.has("vc") and float(t.t) < float(t.dur) + 0.5:
			t["cr_b"] = true
			_burst(t, now)
	_pools(w, now, true)   # 喷口周围摊开的熔岩垫在口子底下：喷完口子还张着
	for e in es:
		if not e.get("under", false):
			own = feet(e)
		_watch(w, e, now)
		_ori_ground(w, e, now)
		_trail(w, e, now)
		_vents(w, e, now)
		_field_ground(w, e, now)
	w.tb_flush()
	for e in es:
		_ori_stones(e, now)


func mid(_fx, w, es: Array, now: float) -> void:
	w.tb_flush()
	fore.clear()
	_pools(w, now, false)
	_burns(w, now)
	_pits(w, now)
	stars_draw(w, now, DARK)
	_waves(w, now)
	for e in es:
		_mounds(w, e, now)
		_field(e, now)
		_flames(e, now)
	_roots(w, now)
	_arches(now)
	_sweeps(w, now, false)
	_arms(w, now, false)
	_bursts(now)
	_fires(now)
	_jets(w, now, false)
	clods_draw(w, now)
	_chunks(w, now)


func front(_fx, w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	_jets(w, now, true)
	_sweeps(w, now, true)
	_arms(w, now, true)
	for e in es:
		_stones_on(e, now)
	_lobs(w, now)
	_legs(es, now)
	w.tb_flush()


## 每帧看一眼它在干什么：登场、进二幕、钻地、中了致幻以后的重影
func _watch(_w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	var k: int = kind(e)
	if not in_done.has(id):
		in_done[id] = {"in": -9.0, "act": -9.0, "bur": -9.0}
	var d: Dictionary = in_done[id]
	if float(e.get("vc_in", -9.0)) > float(d["in"]):
		d["in"] = float(e.vc_in)
		if now - float(e.vc_in) < 0.3:
			_erupt_body(feet(e), 110.0, k, now, 2.0)
	if float(e.get("vc_act2", -9.0)) > float(d.act):
		d.act = float(e.vc_act2)
		if now - float(e.vc_act2) < 0.3:
			_erupt_body(feet(e), 150.0, k, now, 3.0)
	var b = e.get("bur")
	if b is Dictionary and float(b.t0) > float(d.bur):   # 沉进土里的那一下
		d.bur = float(b.t0)
		if now - float(b.t0) < 0.3:
			var f: Vector2 = (b.a as Vector2) + (feet(e) - e.pos)
			clod(f, 18, Vector2.ZERO, 170.0, 260.0, SOIL_S)
			pits.append({"p": f, "r": 40.0, "t0": now, "life": 1.3, "sd": id})
			shake(1.5)
	if now - float(e.get("rooted_at", -9.0)) < 1.0:   # 致幻：看见它左右晃着两重影
		var u: float = now - float(e.rooted_at)
		var al: float = 0.55 * minf(1.0, minf(u / 0.12, (1.0 - u) / 0.3))
		var sw: float = 46.0 + 14.0 * sin(now * 7.0)
		e["sfx_trail"] = [[(e.pos as Vector2) + Vector2(-sw, 4.0 * sin(now * 5.0)), al, TIP[k][1]], [(e.pos as Vector2) + Vector2(sw, -4.0 * sin(now * 5.0)), al, TIP[k][1]]]
	else:
		e.erase("sfx_trail")
	if e.get("under", false):
		e.erase("sfx_off")
		e.erase("sfx_sq")
	else:
		body_feel(e, now, _left(e), now - hit_t if kick_id == id else INF)
	if e.get("ori_on", false):
		var hb: float = 0.5 + 0.5 * sin(now * 9.0)
		e["sfx_rim"] = Color(1.3 + 0.3 * hb, 0.62 + 0.2 * hb, 0.14, 0.9)
	elif e.has("sfx_rim"):
		e.erase("sfx_rim")


## 离下一次出手还有几秒（起手压低用）；没有 = INF
func _left(e: Dictionary) -> float:
	var o := INF
	for t in g.warns:
		if not t.done and str(t.get("vc", "")) in ["thrust", "lash", "quake"] and is_same(t.owner, e):
			o = minf(o, float(t.dur) - float(t.t))
	return o


func _strike(e, dir: Vector2, now: float, px: float) -> void:
	hit_t = now
	kick_id = int(e.id) if e is Dictionary else -1
	if dir != Vector2.ZERO:
		kick = {"d": dir, "t0": now}
	shake(px)


## 它整个从地里拱出来：坑、裂缝、一圈土浪、身子四周顶起来的根
func _erupt_body(p: Vector2, r: float, k: int, now: float, px: float) -> void:
	var sd: int = h2(int(p.x), int(p.y)) % 997
	stars.append([p, now, sd, r * 1.1, 1.4])
	pits.append({"p": p, "r": 50.0, "t0": now, "life": 1.6, "sd": sd})
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 34.0, "r1": r, "t0": now, "dur": 0.34, "sd": sd})
	clod(p, 26, Vector2.ZERO, 320.0, 330.0, SOIL_S)
	_throw(p, 7, Vector2.ZERO, 230.0, 460.0, "slab" if k == 1 else "lump")
	var c: Array = []
	for i in 5:
		c.append([gp(p, r * (0.62 + 0.12 * float(h2(sd, i) % 3)), TAU * (float(i) + 0.2 + float(h2(sd, i + 9) % 40) / 100.0) / 5.0), i % 3, i % 2 == 0])
	bursts.append({"c": c, "t0": now, "life": 0.95, "k": k, "big": true})
	shake(px)


## ==== 预警 ====
## 返回 true = 画完了
func warn(_fx, w, t: Dictionary, k: float, sd: int) -> bool:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var kd: int = kind(t.get("owner"))
	match str(t.get("vc", "")):
		"part":   # 同一招的另外几条：整招的外形由头一条一起画
			return true
		"thrust":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.09, 0.06, 0.06, 0.24 + 0.22 * k), true, RED, COLD)
			_grow("arm", kd, _path(p, a, float(t.len), sd), float(t.len), ease_out(k * 1.05), Color(0.04, 0.02, 0.04, 0.3 + 0.3 * k), 0.8, Vector2.ZERO, false, -signf(cos(a)))   # 藤臂的影子先够出去
			for i in 3:
				var f: float = fmod(k * 1.7 + float(i) / 3.0, 1.0)
				_chevron(w, p + Vector2.from_angle(a) * (float(t.len) * (0.12 + 0.76 * f)), a, float(t.wid) * 0.6, Color(COLD, 0.7 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
		"lash":
			_cone_w(w, t, k, Color(0.09, 0.06, 0.06, 0.2 + 0.2 * k))
			var s: float = -1.0 if cos(a) >= 0.0 else 1.0   # 从上往下扫
			for i in 3:   # 往扫的方向赶的箭头
				var f: float = fmod(k * 1.6 + float(i) / 3.0, 1.0)
				var a1: float = a + s * float(t.half) * lerpf(0.86, -0.86, f)
				_chevron(w, p + Vector2.from_angle(a1) * float(t.r) * 0.74, a1 - s * PI * 0.5, 24.0, Color(COLD, 0.75 * minf(1.0, minf(f, 1.0 - f) * 6.0)))
			for i in 7:   # 细须在底下拱
				var h: int = h2(sd, i)
				var a2: float = a + float(t.half) * (float(i) / 3.0 - 1.0) * 0.86
				rag(w, crack(p, a2, 40.0, float(t.r) * (0.6 + float(h % 34) / 100.0), h, 0.3), 0.0, ease_out(k), 5.0, h, [[1.0, Color(DARK[1], 0.75)], [0.5, DARK[0]]])
		"root", "burrow", "chain", "surge":
			var r: float = float(t.r)
			var vc: String = str(t.vc)
			var d: PackedVector2Array = disc(p, r, sd)
			fan_fill(w, p, d, Color(0.09, 0.06, 0.06, 0.2 + 0.22 * k))
			var n: int = {"root": 6, "burrow": 9, "chain": 5, "surge": 3}[vc]
			for i in n:
				rag(w, crack(p, TAU * (float(i) + 0.3 + float(h2(sd, i) % 30) / 100.0) / float(n), r * 0.12, r * 0.95, sd + i), 0.0, ease_out(k * 1.15), 4.0 + r / 30.0, sd + i, [[1.0, DARK[1]], [0.5, DARK[0]]])
			_bulge(w, p, r * (0.62 if vc != "surge" else 0.5), k, sd)
			rim(w, d, k, RED, COLD, true, 3.0 if vc != "surge" else 2.6)
		"coil":
			_coil_w(w, t, k, sd)
		"mound":
			_bulge(w, p, 30.0, k, sd)
		"quake", "echo":
			var big: bool = str(t.vc) == "quake"
			var R: float = float(t.r) if big else 0.0
			if not t.has("vc_o"):
				t["vc_o"] = _outline(p, R, t.lanes, 44.0, sd)
			var o: PackedVector2Array = t.vc_o
			fan_fill(w, p, o, Color(0.09, 0.06, 0.06, 0.2 + 0.24 * k))
			for i in (t.lanes as Array).size():
				var l: Array = t.lanes[i]
				rag(w, _path(p, l[0], l[1], sd + i), 0.0, ease_out(k * 1.1), 15.0, sd + i, [[1.0, Color(SOIL[2], 0.85)], [0.7, Color(SOIL[1], 0.8)], [0.34, DARK[0]]])
				for z in 4:   # 地上的碎土跟着抖
					var h: int = h2(sd + i * 7, z)
					var q: Vector2 = p + Vector2.from_angle(l[0]) * float(l[1]) * (0.3 + 0.2 * float(z)) + Vector2(float(h % 50) - 25.0, float(h / 50 % 40) - 20.0)
					var up: float = absf(sin(g.t * (16.0 + float(h % 9)) + float(h % 7))) * 9.0 * k
					q = snap(q)
					w.tb_quad(q, q + Vector2(6, 0), q + Vector2(6, 2), q + Vector2(0, 2), Color(0.05, 0.03, 0.03, 0.4))
					w.tb_quad(q + Vector2(0, -up - 5), q + Vector2(6, -up - 5), q + Vector2(6, -up), q + Vector2(0, -up), SOIL[h % 3])
			if big:
				for i in 8:
					rag(w, crack(p, TAU * (float(i) + 0.4) / 8.0, 24.0, R * 0.92, sd + i), 0.0, ease_out(k), 8.0, sd + i, [[1.0, DARK[1]], [0.5, DARK[0]]])
			rim(w, o, k, RED, COLD)
		"ember":
			var d: PackedVector2Array = disc(p, float(t.r), sd)
			fan_fill(w, p, d, Color(0.3, 0.08, 0.03, 0.22 + 0.2 * k))
			_frim(w, d, k, 2.6)
			w.tb_flush()
			var f0: Vector2 = (t.get("from", p) as Vector2) + Vector2(0, -56)   # 从它身上抖下来，翻着个儿掉到这儿
			var u: float = clampf((k - 0.12) / 0.88, 0.0, 1.0)
			if u > 0.0:
				mid_at("shard" if kd == 1 else "bark", (sd + int(k * 14.0)) % (4 if kd == 1 else 3), f0.lerp(p, u) + Vector2(0, -190.0 * u * (1.0 - u) - 6.0), glow, sd % 2 == 0)
		"vent":
			_vent_w(w, p, float(t.r), k, sd)
		"slime":
			var d: PackedVector2Array = disc(p, float(t.r), sd)
			fan_fill(w, p, d, Color(0.34, 0.12, 0.03, 0.2 + 0.24 * k))
			for i in 6:
				rag(w, crack(p, TAU * (float(i) + 0.3) / 6.0, 8.0, float(t.r) * 0.92, sd + i), 0.0, ease_out(k * 1.1), 5.0, sd + i, [[1.0, FIRE[3]], [0.5, FIRE[2].lerp(FIRE[0], k)]])
			_frim(w, d, k)
		"fissure":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.3, 0.08, 0.03, 0.2 + 0.18 * k), false, _fcol(k), _fcol(k))
			rag(w, _path(p, a, float(t.len), sd), 0.0, ease_out(k * 1.15), 11.0, sd, [[1.0, FIRE[4]], [0.62, FIRE[2]], [0.28, FIRE[1].lerp(FIRE[0], k)]])
		"lob":
			var d: PackedVector2Array = disc(p, float(t.r), sd, 1.0)
			fan_fill(w, p, d, Color(0.28, 0.08, 0.03, 0.16 + 0.2 * k))
			fan_fill(w, p, disc(p, 7.0 + 17.0 * k, sd + 1, 1.0), Color(0.05, 0.02, 0.02, 0.5))   # 往下掉的影子
			_frim(w, d, k, 2.6)
		_:   # 没标的：只画判定的样子
			match str(t.shape):
				"line": _lane(w, p, a, float(t.len), float(t.wid), k, sd, Color(0.09, 0.06, 0.06, 0.3), false, RED, COLD)
				"cone": _cone_w(w, t, k, Color(0.09, 0.06, 0.06, 0.3))
				"circle":
					fan_fill(w, p, disc(p, float(t.r), sd), Color(0.09, 0.06, 0.06, 0.3))
					rim(w, disc(p, float(t.r), sd), k, RED, COLD)
				_: return false
	w.tb_flush()
	return true


## 火的边：暗红 → 橙 → 亮黄白。直接从头混到尾，中段会发米色
static func _fcol(k: float) -> Color:
	return EMB.lerp(FIRE[2], k * 2.2) if k < 0.45 else FIRE[2].lerp(HOT, clampf((k - 0.45) / 0.45, 0.0, 1.0))


func _frim(w, d: PackedVector2Array, k: float, wd := 3.0) -> void:
	rim(w, d, k, _fcol(k), _fcol(k), true, wd)


func _cone_w(w, t: Dictionary, k: float, fill: Color) -> void:
	var p: Vector2 = t.pos
	var n: int = clampi(int(float(t.half) * 2.0 * float(t.r) / 18.0), 10, 40)
	var q := PackedVector2Array([p])
	for i in n + 1:
		q.append(snap(p + Vector2.from_angle(float(t.ang) + float(t.half) * lerpf(-1.0, 1.0, float(i) / float(n))) * float(t.r)))
	fan_fill(w, p, q, fill)
	rim(w, q, k, RED, COLD)


## 一条路：两条长边直着走，头上收成尖（藤臂刺过来）或圆头；边连着不断
func _lane(w, p: Vector2, a: float, L: float, hw: float, k: float, sd: int, fill: Color, head: bool, lo: Color, hi: Color) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var bl: float = L - hw * (0.9 if head else 0.2)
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
	rim(w, up, k, lo, hi)


func _chevron(w, p: Vector2, a: float, s: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	for q in [1.0, -1.0]:
		w.tb_quad(p + d * s * 0.6, p + d * s * 0.28, p + nv * s * q - d * s * 0.42, p + nv * s * q - d * s * 0.1, col)


## 地底下有东西往上顶：冻土一层层鼓起来，顶上的雪裂开
func _bulge(w, p: Vector2, r: float, k: float, sd: int) -> void:
	var u: float = ease_out(k)
	var j: float = sin(g.t * 34.0 + float(sd)) * 1.6 * k
	fan_fill(w, p, disc(p + Vector2(0, 2), r * (0.4 + 0.6 * u), sd + 1, 4.0), Color(SOIL[3], 0.9))
	fan_fill(w, p, disc(p + Vector2(j, -4.0 * u), r * (0.32 + 0.54 * u), sd + 2, 4.0), SOIL[2])
	fan_fill(w, p, disc(p + Vector2(j, -9.0 * u), r * (0.22 + 0.42 * u), sd + 3, 4.0), SOIL[1])
	for i in 3:   # 顶上没掉的雪
		var h: int = h2(sd, i + 40)
		var q: Vector2 = gp(p + Vector2(j, -10.0 * u), r * 0.34 * u, TAU * (float(i) + float(h % 50) / 100.0) / 3.0)
		fan_fill(w, q, disc(q, maxf(3.0, r * 0.13), h, 2.0), SNOW[0] if i != 1 else SNOW[1])
	for i in 4:
		rag(w, crack(p + Vector2(j, -8.0 * u), TAU * (float(i) + 0.15) / 4.0, 1.0, r * 0.66 * u + 2.0, sd + i + 20), 0.0, u, 3.4, sd + i, [[1.0, DARK[0]]])


## 整招的外形：中间的圆 + 从中心放出去的几条路，合成一圈连着的边。每个方向上取伸得最远的
func _outline(c: Vector2, R: float, lanes: Array, hw: float, sd: int) -> PackedVector2Array:
	var gy: float = g.combat.GROUND_Y
	var an: Array = []
	for i in 72:
		an.append(TAU * float(i) / 72.0)
	for l in lanes:
		var L: float = float(l[1]) + 14.0
		for x in [atan2(hw, L - 10.0), atan2(hw * 0.62, L), 0.0, atan2(hw, L * 0.75), atan2(hw, L * 0.5), atan2(hw, L * 0.3)] + ([asin(minf(1.0, hw / (R * 0.8)))] if R > 0.0 else [0.7, 1.1, 1.35]):
			for s in [1.0, -1.0]:
				an.append(fposmod(float(l[0]) + s * x, TAU))
	an.sort()
	var p := PackedVector2Array()
	var last := -1.0
	for a in an:
		if a - last < 0.012:
			continue
		last = a
		var r: float = R / sqrt(pow(cos(a), 2.0) + pow(sin(a) / gy, 2.0)) if R > 0.0 else hw * 0.55
		for l in lanes:
			var d: float = angle_difference(float(l[0]), a)
			if absf(d) > 1.45:
				continue
			var L: float = float(l[1]) + 14.0
			r = maxf(r, minf(minf(hw / maxf(0.0001, absf(sin(d))), L / cos(d)), (hw + L - 10.0) / (absf(sin(d)) + cos(d))))
		p.append(snap(c + Vector2.from_angle(a) * (r + float(h2(sd, p.size()) % 3) - 1.0)))
	return p


## 折线磨圆（每节 6 点，经过原来的点）
func _smooth(v: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	var n: int = v.size()
	for i in n - 1:
		for z in 6:
			o.append(v[i].cubic_interpolate(v[i + 1], v[maxi(0, i - 1)], v[mini(n - 1, i + 2)], float(z) / 6.0))
	o.append(v[n - 1])
	return o


## 纠缠 / 古根合围：一整条弯根分四节结算，边从头到尾连成一条，只画还没结算的那几节
func _coil_w(w, t: Dictionary, k: float, sd: int) -> void:
	var v: PackedVector2Array = _smooth(t.vp)
	var i0: int = int(t.vk) * 6
	var last: bool = int(t.vk) == (t.vp as PackedVector2Array).size() - 2
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	for i in range(i0, i0 + 7):
		var d: Vector2 = (v[mini(i + 1, v.size() - 1)] - v[maxi(i - 1, 0)]).normalized()
		var nv: Vector2 = d.orthogonal() * float(t.wid)
		if i == 0:   # 根头圆一点
			up.append(snap(v[i] - d * 14.0 + nv * 0.55))
			dn.append(snap(v[i] - d * 14.0 - nv * 0.55))
		up.append(snap(v[i] + nv))
		dn.append(snap(v[i] - nv))
		if last and i == i0 + 6:
			up.append(snap(v[i] + d * 24.0 + nv * 0.5))
			dn.append(snap(v[i] + d * 24.0 - nv * 0.5))
	for i in up.size() - 1:
		w.tb_quad(up[i], up[i + 1], dn[i + 1], dn[i], Color(0.09, 0.06, 0.06, 0.2 + 0.22 * k))
	rag(w, v.slice(i0, i0 + 7), 0.0, clampf(ease_out(k) * 4.4 - float(t.vk), 0.0, 1.0), 13.0, sd, [[1.0, Color(SOIL[2], 0.85)], [0.66, Color(SOIL[1], 0.85)], [0.32, DARK[0]]])
	if int(t.vk) == 0:
		var q: PackedVector2Array = up.duplicate()
		q.reverse()
		q.append_array(dn)
		rim(w, q, k, RED, COLD, false)
	elif last:
		var q: PackedVector2Array = dn.duplicate()
		q.reverse()
		var z: PackedVector2Array = up.duplicate()
		z.append_array(q)
		rim(w, z, k, RED, COLD, false)
	else:
		rim(w, up, k, RED, COLD, false)
		rim(w, dn, k, RED, COLD, false)


## ==== 结算 ====
func _burst(t: Dictionary, now: float) -> void:
	var ow = t.get("owner")
	if ow is Dictionary and ow.get("dead", false):
		return
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var kd: int = kind(ow)
	var sd: int = h2(int(p.x) + int(a * 50.0), int(p.y)) % 9973
	match str(t.vc):
		"thrust":
			var L: float = float(t.len)
			arms.append({"p": p, "a": a, "L": L, "t0": now, "k": kd})
			var tip: Vector2 = p + d * L
			clod_line(p + d * 50.0, tip, 62.0, 130.0, SOIL_S)
			clod(tip, 14, d, 240.0, 300.0, SOIL_S)
			pits.append({"p": tip, "r": 26.0, "t0": now, "life": 1.0, "sd": sd})
			stars.append([tip, now, sd, 74.0, 0.9])
			_throw(tip, 3, d, 200.0, 360.0, "lump")
			_strike(ow, d, now, 2.5)
		"lash":
			sweeps.append({"p": p, "a": a, "half": float(t.half), "r": float(t.r), "t0": now, "k": kd})
			waves.append({"p": p, "a": a, "half": float(t.half), "r0": 80.0, "r1": float(t.r), "t0": now, "dur": 0.34, "sd": sd})
			for i in 11:
				var a1: float = a + float(t.half) * lerpf(-1.0, 1.0, float(i) / 10.0)
				clod(p + Vector2.from_angle(a1) * 150.0, 2, Vector2.from_angle(a1), 260.0, 260.0, SOIL_S)
			_throw(p + d * 130.0, 4, d, 280.0, 340.0, "lump")
			_strike(ow, d, now, 3.0)
		"root":
			_root_up(p, float(t.r), kd, now, sd, 2.0)
		"chain":
			arches.append({"a": t.get("from", p), "b": p, "t0": now, "k": kd})
			bursts.append({"c": [[p, sd % 3, sd % 2 == 0]], "t0": now, "life": 0.6, "k": kd, "big": true})
			pits.append({"p": p, "r": 28.0, "t0": now, "life": 0.9, "sd": sd})
			clod(p, 9, Vector2.ZERO, 190.0, 280.0, SOIL_S)
			_throw(p, 2, Vector2.ZERO, 120.0, 340.0, "lump")
			shake(1.6)
		"burrow":
			_erupt_body(p + (feet(ow) - (ow.pos as Vector2) if ow is Dictionary else Vector2.ZERO), float(t.r), kd, now, 0.0)
			_strike(ow, Vector2.ZERO, now, 3.5)
		"surge":
			var c: Array = []
			for i in 2:
				c.append([gp(p, 15.0, TAU * (float(sd % 60) / 60.0 + 0.5 * float(i))), (sd + i) % 3, (sd + i) % 2 == 0])
			bursts.append({"c": c, "t0": now, "life": 0.5, "k": kd, "big": false})
			pits.append({"p": p, "r": 17.0, "t0": now, "life": 0.6, "sd": sd})
			clod(p, 5, Vector2.ZERO, 130.0, 230.0, SOIL_S)
		"coil":
			var vp: PackedVector2Array = t.vp
			if int(t.vk) == 0:
				var v: PackedVector2Array = _smooth(vp)
				var L := 0.0
				for i in v.size() - 1:
					L += v[i].distance_to(v[i + 1])
				roots.append({"p": v, "L": L, "t0": now, "grow": 0.5, "t1": now + 1.05, "k": kd})
				pits.append({"p": p, "r": 26.0, "t0": now, "life": 1.3, "sd": sd})
				clod(p, 8, d, 160.0, 280.0, SOIL_S)
			clod_line(p, vp[int(t.vk) + 1], 44.0, 150.0, SOIL_S)
			shake(1.2)
		"quake", "echo":
			var big: bool = str(t.vc) == "quake"
			for i in (t.lanes as Array).size():
				var l: Array = t.lanes[i]
				var q: PackedVector2Array = _path(p, l[0], l[1], sd + i)
				roots.append({"p": q, "L": float(l[1]), "t0": now, "grow": 0.16, "t1": now + (0.95 if big else 0.7), "k": kd})
				var e1: Vector2 = Vector2.from_angle(l[0])
				clod_line(p + e1 * 60.0, p + e1 * float(l[1]), 50.0, 190.0, SOIL_S)
				bursts.append({"c": [[p + e1 * float(l[1]) * 0.94, (sd + i) % 3, i % 2 == 0], [p + e1 * float(l[1]) * 0.55 + e1.orthogonal() * 22.0, (sd + i + 1) % 3, i % 2 == 1]], "t0": now + 0.07, "life": 0.8, "k": kd, "big": false})
				_throw(p + e1 * float(l[1]) * 0.6, 3 if big else 2, e1, 170.0, 430.0, "slab" if kd == 1 else "lump")
			if big:
				_erupt_body(p + (feet(ow) - (ow.pos as Vector2)) if ow is Dictionary else p, float(t.r), kd, now, 0.0)
				_strike(ow, Vector2.ZERO, now, 4.0)
			else:
				shake(2.5)
		"ember":
			fires.append({"p": p, "t0": now, "sd": sd, "ori": kd == 1})
			clod(p, 5, Vector2.ZERO, 130.0, 220.0, [FIRE[1], FIRE[2], FIRE[3], FIRE[4]])
		"vent":
			jets.append({"p": p, "r": float(t.r), "h": 176.0, "t0": now, "sd": sd})
			for i in 7:   # 圈里别处也往外冒：伤人的是整个圈，不只中间那根
				var h: int = h2(sd, i)
				jets.append({"p": gp(p, float(t.r) * (0.5 + float(h % 34) / 100.0), TAU * (float(i) + float(h / 40 % 50) / 100.0) / 7.0), "r": 34.0, "h": 50.0 + float(h % 34), "t0": now + 0.03 + 0.02 * float(i % 3), "sd": h % 997})
			pools.append({"p": p, "r": float(t.r) * 0.8, "t0": now, "life": 1.2, "sd": sd, "mouth": true})
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 30.0, "r1": float(t.r), "t0": now, "dur": 0.3, "sd": sd, "fire": true})
			clod(p, 20, Vector2.ZERO, 260.0, 420.0, [FIRE[0], FIRE[1], FIRE[2], FIRE[3], FIRE[4]])
			shake(2.5)
		"fissure":
			burns.append({"a": p, "b": p + d * float(t.len), "t0": now, "sd": sd})
			clod_line(p, p + d * float(t.len), 40.0, 120.0, [FIRE[1], FIRE[2], FIRE[3]])
			shake(1.5)
		"lob":
			pools.append({"p": p, "r": float(t.r) * 0.8, "t0": now, "life": 0.75, "sd": sd})
			clod(p, 6, Vector2.ZERO, 150.0, 240.0, [FIRE[0], FIRE[1], FIRE[2], FIRE[3]])
		"slime":   # 肚子里的源石炸开
			pools.append({"p": p, "r": float(t.r) * 0.75, "t0": now, "life": 0.9, "sd": sd})
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 14.0, "r1": float(t.r), "t0": now, "dur": 0.24, "sd": sd, "fire": true})
			_throw(p, 9, Vector2.ZERO, 210.0, 380.0, "shard")
			clod(p, 10, Vector2.ZERO, 220.0, 300.0, [FIRE[1], FIRE[2], Color8(34, 30, 34), Color8(62, 54, 54)])
			shake(2.0)


## 致幻缠绕破土：一大丛根顶起来，边上再冒两丛小的
func _root_up(p: Vector2, r: float, kd: int, now: float, sd: int, px: float) -> void:
	bursts.append({"c": [[p, sd % 3, sd % 2 == 0]], "t0": now, "life": 0.95, "k": kd, "big": true})
	var c: Array = []
	for i in 3:
		c.append([gp(p, r * 0.62, TAU * (float(i) + 0.15 + float(h2(sd, i) % 30) / 100.0) / 3.0), (sd + i) % 3, i % 2 == 0])
	bursts.append({"c": c, "t0": now + 0.03, "life": 0.85, "k": kd, "big": false})
	pits.append({"p": p, "r": 34.0, "t0": now, "life": 1.2, "sd": sd})
	stars.append([p, now, sd, r * 1.1, 1.0])
	waves.append({"p": p, "a": 0.0, "half": PI, "r0": 20.0, "r1": r, "t0": now, "dur": 0.26, "sd": sd})
	clod(p, 14, Vector2.ZERO, 210.0, 320.0, SOIL_S)
	_throw(p, 4, Vector2.ZERO, 150.0, 420.0, "slab" if kd == 1 else "lump")
	shake(px)


## 掀起几块大的：冻土疙瘩、古老掀起来的大块冻土、源石碎片
func _throw(p: Vector2, n: int, dir: Vector2, spd: float, up: float, cell: String) -> void:
	var rng: RandomNumberGenerator = g.vrng
	for i in n:
		if chunks.size() >= 44:
			chunks.pop_front()
		var a: float = rng.randf() * TAU if dir == Vector2.ZERO else dir.angle() + rng.randf_range(-1.0, 1.0)
		var c: String = "lump" if cell == "slab" and i % 2 == 1 else cell
		chunks.append([p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-10, 10)), Vector2(cos(a), sin(a) * 0.7) * spd * rng.randf_range(0.4, 1.0), up * rng.randf_range(0.6, 1.0), g.t, c, rng.randi() % int(CELLS[c][4]), rng.randi() % 2 == 0])


func _chunks(w, now: float) -> void:
	chunks = chunks.filter(func(q): return now - float(q[3]) < 2.0 * float(q[2]) / 1200.0 + 0.45)
	for q in chunks:
		var u: float = minf(now - float(q[3]), 2.0 * float(q[2]) / 1200.0)
		var o: Vector2 = snap((q[0] as Vector2) + (q[1] as Vector2) * u)
		var s: float = 8.0 if q[4] == "shard" else 16.0
		w.tb_quad(o + Vector2(-s, -2), o + Vector2(s, -2), o + Vector2(s - 4, 4), o + Vector2(-s + 4, 4), Color(0.05, 0.04, 0.05, 0.36))
	w.tb_flush()
	for q in chunks:
		var ft: float = 2.0 * float(q[2]) / 1200.0
		var u: float = now - float(q[3])
		var p: Vector2 = (q[0] as Vector2) + (q[1] as Vector2) * minf(u, ft)
		var z: float = maxf(0.0, float(q[2]) * u - 600.0 * u * u)
		mid_at(q[4], (int(q[5]) + (int(minf(u, ft) * 14.0) if q[4] == "shard" else 0)) % int(CELLS[q[4]][4]), p + Vector2(0, -10.0 - z), (glow if q[4] == "shard" else lit(p)) * Color(1, 1, 1, clampf((ft + 0.45 - u) / 0.2, 0.0, 1.0)), q[6])


## 翻开的坑：一圈翻出来的土、黑底；最后 0.4 秒被土填上
func _pits(w, now: float) -> void:
	pits = pits.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in pits:
		if not seen(q.p, float(q.r) * 1.3 + 8.0):
			continue
		var u: float = now - float(q.t0)
		var al: float = clampf((float(q.life) - u) / 0.4, 0.0, 1.0)
		var r: float = float(q.r) * (0.7 + 0.3 * ease_out(u / 0.08)) * (0.6 + 0.4 * al)
		fan_fill(w, q.p, disc(q.p, r * 1.3, q.sd, 5.0), Color(SOIL[2], al))
		fan_fill(w, q.p, disc(q.p + Vector2(0, -2), r * 1.14, int(q.sd) + 3, 5.0), Color(SOIL[1], al))
		fan_fill(w, q.p, disc(q.p + Vector2(0, 2), r * 0.92, int(q.sd) + 1, 4.0), Color(SOIL[3], al))
		fan_fill(w, q.p, disc(q.p + Vector2(0, 4), r * 0.64, int(q.sd) + 2, 4.0), Color(DARK[0], al))
	w.tb_flush()


## 往外推的一圈土浪（或火浪）：头两帧发白，浪头推到边，顶上溅着一排土尖
func _waves(w, now: float) -> void:
	waves = waves.filter(func(q): return now - float(q.t0) < float(q.dur))
	for q in waves:
		var u: float = now - float(q.t0)
		var k: float = u / float(q.dur)
		var al: float = 1.0 - k * k * k
		var fire: bool = q.get("fire", false)
		var n: int = clampi(int(float(q.half) * 14.0), 12, 40)
		var full: bool = float(q.half) > 3.0
		var at := func(r: float, f: float) -> Vector2:
			var a1: float = float(q.a) + float(q.half) * lerpf(-1.0, 1.0, f)
			return gp(q.p, r, a1) if full else (q.p as Vector2) + Vector2.from_angle(a1) * r
		var hi: Color = Color(FIRE[1].r * 1.2, FIRE[1].g * 1.2, FIRE[1].b * 1.2) if fire else (Color(1.12, 1.16, 1.2) if u < 0.07 else SOIL[0])
		if u < 0.07:
			var f := PackedVector2Array([q.p] if not full else [])
			for z in n + 1:
				f.append(at.call(float(q.r1), float(z) / float(n)))
			fan_fill(w, q.p, f, Color(1.25, 0.95, 0.55, 0.55) if fire else Color(1.2, 1.2, 1.2, 0.36))
		var r: float = lerpf(float(q.r0), float(q.r1) - 12.0, ease_out(k))
		var arc := PackedVector2Array()
		for z in n + 1:
			arc.append(at.call(r, float(z) / float(n)))
			if z > 0:
				w.tb_quad(at.call(r, float(z - 1) / float(n)), at.call(r, float(z) / float(n)), at.call(r * 0.7, float(z) / float(n)), at.call(r * 0.7, float(z - 1) / float(n)), Color(FIRE[2] if fire else SOIL[1], 0.36 * al))
		for z in n * 2:   # 浪头上溅起的土尖
			var h: int = h2(int(q.sd) + int(now * 30.0), z)
			var c: Vector2 = at.call(r, (float(z) + 0.5) / float(n * 2))
			var o: Vector2 = (c - (q.p as Vector2)).normalized()
			var wd: Vector2 = o.orthogonal() * (4.0 + float(h % 4))
			w.tb_quad(c + wd, c + o * (8.0 + float(h % 18)) * al, c - wd, c - o * 4.0, Color(hi, al))
		rag(w, arc, 0.0, 1.0, 12.0 * (0.5 + 0.5 * al), int(q.sd), [[1.0, Color(FIRE[3] if fire else SOIL[3], 0.9 * al)], [0.6, Color(hi, al)]])
	w.tb_flush()


## ==== 藤臂和根 ====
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


## 长条件沿中线长出来 u（0–1）：梢头 / 钩爪一直是整的，从根上往外推。side = -1 上下翻过来（朝右画的时候铃铛才挂在下面）
func _grow(cell: String, v: int, p: PackedVector2Array, L: float, u: float, col: Color, k := 1.0, off := Vector2.ZERO, bright := false, side := 1.0) -> void:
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
	strip(q, us, cell, v, float(c[3]) * PX * 0.5 * k * (side if side != 0.0 else 1.0), col, off, bright)


func _roots(w, now: float) -> void:
	roots = roots.filter(func(q): return now < float(q.t1) + 0.35)
	for q in roots:
		var u: float = now - float(q.t0)
		var back: float = clampf((now - float(q.t1)) / 0.35, 0.0, 1.0)
		rag(w, q.p, 0.0, clampf(ease_out(u / float(q.grow)), 0.0, 1.0) * (1.0 - back * back), 30.0 * (1.0 - 0.6 * back), int(float(q.L)), [[1.0, Color(SOIL[3], 0.7 * (1.0 - back))], [0.72, Color(SOIL[2], 0.8 * (1.0 - back))]])   # 拱开的土，跟着根一起收
	w.tb_flush()
	for pass_i in 2:
		for q in roots:
			var u: float = now - float(q.t0)
			var back: float = clampf((now - float(q.t1)) / 0.35, 0.0, 1.0)
			var gr: float = ease_out(0.12 + u / float(q.grow)) * (1.0 - back * back)   # 完事了缩回地里，不是淡掉
			if pass_i == 0:
				_grow("root", q.k, q.p, q.L, gr, Color(0.0, 0.0, 0.02, 0.36), 1.0, Vector2(0, 8))
			else:
				_grow("root", q.k, q.p, q.L, gr, Color(1.8, 1.8, 1.8) if u < 0.07 else Color.WHITE, 1.0, Vector2(0, -4), true)


## 盘根：从上一处扎下去、在这一处顶出来的一截根，拱在地面上
func _arches(now: float) -> void:
	arches = arches.filter(func(q): return now - float(q.t0) < 0.6)
	for q in arches:
		var u: float = now - float(q.t0)
		var up: float = ease_out(u / 0.08) * (1.0 - pow(clampf((u - 0.3) / 0.3, 0.0, 1.0), 2.0))
		var a: Vector2 = q.a
		var b: Vector2 = q.b
		var p := PackedVector2Array()
		var us := PackedFloat32Array()
		var sh := PackedVector2Array()
		for z in 11:
			var f: float = float(z) / 10.0
			p.append(a.lerp(b, f) + Vector2(0, -52.0 * sin(PI * f) * up + 4.0))
			sh.append(a.lerp(b, f) + Vector2(0, 6.0))
			us.append(0.18 + 0.34 * f)
		strip(sh, us, "root", q.k, 16.0, Color(0, 0, 0.02, 0.34 * up))
		if up > 0.06:
			strip(p, us, "root", q.k, 28.0, Color(1.8, 1.8, 1.8) if u < 0.06 else Color.WHITE, Vector2.ZERO, true)


## 藤臂直刺：0.05 秒刺到头，钩爪扎住抖一下，再抽回来。朝上刺的画在它身后，朝下的压在身前
func _arms(w, now: float, fwd: bool) -> void:
	arms = arms.filter(func(q): return now - float(q.t0) < 0.42)
	for q in arms:
		var d := Vector2.from_angle(q.a)
		if (d.y > -0.25) != fwd:
			continue
		var u: float = now - float(q.t0)
		var ex: float = 0.35 + 0.65 * ease_out(u / 0.05) if u < 0.2 else 1.0 - pow((u - 0.2) / 0.22, 2.0)
		var L: float = q.L
		var o: Vector2 = (q.p as Vector2) + Vector2(d.x * 20.0, -12.0)
		var tip: Vector2 = (q.p as Vector2) + d * L
		var p := PackedVector2Array()
		var sh := PackedVector2Array()
		var n: int = maxi(6, int(L / 26.0))
		var wob: float = 7.0 * (1.0 - clampf(u / 0.2, 0.0, 1.0)) * sin(now * 90.0)
		for z in n + 1:
			var f: float = float(z) / float(n)
			p.append(o.lerp(tip, f) + d.orthogonal() * wob * sin(PI * f))
			sh.append((q.p as Vector2).lerp(tip, f) + Vector2(0, 10))
		var s: float = -1.0 if d.x >= 0.0 else 1.0
		_grow("arm", q.k, sh, L, ex, Color(0, 0, 0.02, 0.34), 0.8, Vector2.ZERO, false, s)
		if u < 0.12:   # 刺出去带起的风：两道白线顺着路拉长
			w.tb_flush()
			var al: float = 1.0 - u / 0.12
			for z in 6:
				var h: int = h2(int(q.t0 * 60.0), z)
				var c: Vector2 = (q.p as Vector2) + d * L * (0.18 + 0.13 * float(z)) + d.orthogonal() * (float(h % 60) - 30.0) + Vector2(0, -8)
				w.tb_quad(c + d.orthogonal() * 2.0, c + d * (90.0 + float(h % 50)), c - d.orthogonal() * 2.0, c - d * 20.0, Color(1.2, 1.2, 1.2, 0.8 * al))
			w.tb_flush()
			_grow("arm", q.k, p, L, ex, Color(1.6, 1.6, 1.6, 0.5 * al), 1.35, Vector2.ZERO, false, s)
		_grow("arm", q.k, p, L, ex, Color(1.7, 1.7, 1.7) if u < 0.05 else Color.WHITE, 1.0, Vector2.ZERO, true, s)


## 藤臂横抽：从上往下贴着地扫过整个扇面，后头拖着一片弧光和掀起来的土；扫到头再收回去
func _sweeps(w, now: float, fwd: bool) -> void:
	sweeps = sweeps.filter(func(q): return now - float(q.t0) < 0.4)
	for q in sweeps:
		if (sin(q.a) > -0.35) != fwd:
			continue
		var u: float = now - float(q.t0)
		var s: float = -1.0 if cos(q.a) >= 0.0 else 1.0
		var f: float = ease_out(u / 0.15)
		var hd: float = float(q.a) + s * float(q.half) * lerpf(1.0, -1.0, f)
		var c: Vector2 = q.p
		if u < 0.24:   # 弧光：越靠藤臂越亮，尾巴追上来
			w.tb_flush()
			var tl: float = float(q.a) + s * float(q.half) * lerpf(1.0, -1.0, ease_out((u - 0.09) / 0.15))
			for z in 14:
				var a0: float = lerpf(tl, hd, float(z) / 14.0)
				var a1: float = lerpf(tl, hd, float(z + 1) / 14.0)
				var x: float = float(z + 1) / 14.0
				for lay in 2:
					var r0: float = float(q.r) * [1.0, 0.99][lay]
					var r1: float = float(q.r) * [0.5, 0.86][lay]
					w.tb_quad(c + Vector2.from_angle(a0) * r0, c + Vector2.from_angle(a1) * r0, c + Vector2.from_angle(a1) * lerpf(r0, r1, x), c + Vector2.from_angle(a0) * lerpf(r0, r1, float(z) / 14.0),
						Color(SOIL[3], 0.5 * x) if lay == 0 else Color(1.2, 1.2, 1.15, 0.85 * x))
			w.tb_flush()
		var ex: float = 1.0 if u < 0.2 else 1.0 - pow((u - 0.2) / 0.2, 2.0)
		var L: float = float(q.r) + 4.0
		var p := PackedVector2Array()
		for z in 11:   # 藤臂被甩弯了：梢头落在后面
			var x: float = float(z) / 10.0
			var a: float = hd + s * 0.34 * x * x * (1.0 - clampf(u / 0.22, 0.0, 1.0))
			p.append(c + Vector2.from_angle(a) * L * x + Vector2(0, -10.0 * (1.0 - x)))
		var fl: float = -1.0 if cos(hd) >= 0.0 else 1.0
		_grow("arm", q.k, p, L, ex, Color(0, 0, 0.02, 0.34), 0.9, Vector2(0, 10), false, fl)
		_grow("arm", q.k, p, L, ex, Color(1.7, 1.7, 1.7) if u < 0.05 else Color.WHITE, 1.0, Vector2.ZERO, true, fl)


## 顶破冻土的根丛：一下冒出来过一点头，晃着，到时候缩回去
func _bursts(now: float) -> void:
	bursts = bursts.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in bursts:
		var u: float = now - float(q.t0)
		if u < 0.0:
			continue
		var cell: String = "burst" if q.big else "sprout"
		var hh: float = float(CELLS[cell][3])
		var gone: float = clampf((u - float(q.life) + 0.22) / 0.22, 0.0, 1.0)
		var cut: float = hh * maxf(1.0 - ease_out(u / 0.08), gone * gone)
		for c in q.c:
			var h: int = h2(int(c[0].x), int(c[0].y))
			var sw := Vector2(PX if int(now * 7.0 + float(h % 10)) % 3 == 0 and u > 0.2 else 0.0, 0.0)
			var up := Vector2(0, -6.0) if u < 0.06 else Vector2.ZERO
			stand(cell, int(q.k) * 3 + int(c[1]), (c[0] as Vector2) + sw + up, Vector2(26, 51) if q.big else Vector2(11, 21), Color(1.8, 1.8, 1.8) if u < 0.06 else lit(c[0]), c[2], cut)


## 地底下的根一路拱过来：一道土脊，头上鼓着一个包，后面慢慢塌平
func _mounds(w, e: Dictionary, now: float) -> void:
	var by := {}
	for m in e.get("mounds", []):
		if not by.has(m.get("id", 0)):
			by[m.get("id", 0)] = []
		by[m.get("id", 0)].append(m)
	for id in by:
		var ms: Array = by[id]
		if ms.size() < 2:
			continue
		var pts := PackedVector2Array()
		var ages: Array = []
		for m in ms:
			pts.append(m.pos)
			ages.append(1.8 - (float(m.until) - now))
		_ridge(w, _smooth(pts), clampf(1.0 - (float(ages[0]) - 0.9) / 0.9, 0.0, 1.0), int(id) * 31 + int(e.id), float(ages.back()) < 0.75, now)
	var b = e.get("bur")   # 破土：它自己在底下拱过去，土脊比根的粗一圈
	if b is Dictionary and now >= float(b.t0) and now < float(b.t1) + 0.5:
		var k: float = clampf((now - float(b.t0)) / (float(b.t1) - float(b.t0)), 0.0, 1.0)
		var off: Vector2 = feet(e) - (e.pos as Vector2)
		var a: Vector2 = (b.a as Vector2) + off
		var z: Vector2 = (b.b as Vector2) + off
		var nv: Vector2 = (z - a).orthogonal().normalized()
		var v := PackedVector2Array()
		var n: int = maxi(2, int(18.0 * k) + 1)
		for i in n + 1:
			var f: float = k * float(i) / float(n)
			v.append(a.lerp(z, f) + nv * sin(f * 11.0) * 15.0 * sin(PI * f))
		_ridge(w, v, clampf(1.0 - (now - float(b.t1)) / 0.5, 0.0, 1.0), int(e.id) * 7, k < 1.0, now, 1.7)


func _ridge(w, v: PackedVector2Array, al: float, sd: int, live: bool, now: float, sz := 1.0) -> void:
	if al <= 0.0 or v.size() < 2:
		return
	var up := PackedVector2Array()
	for q in v:
		up.append(q + Vector2(0, -5.0 * sz * al))
	rag(w, v, 0.0, 1.0, 17.0 * sz, sd, [[1.0, Color(SOIL[3], 0.85 * al)]])
	rag(w, up, 0.0, 1.0, 13.0 * sz, sd + 1, [[1.0, Color(SOIL[2], al)], [0.62, Color(SOIL[1], al)], [0.2, Color(DARK[0], al)]])
	for i in range(1, v.size(), 3):   # 顶到两边的雪块
		var h: int = h2(sd, i)
		var q: Vector2 = snap(v[i] + Vector2(float(h % 34) - 17.0, float(h / 34 % 22) - 13.0) * sz)
		w.tb_quad(q, q + Vector2(6, 0), q + Vector2(6, 4), q + Vector2(0, 4), Color(SNOW[h % 2], al))
	if live:
		var q: Vector2 = v[v.size() - 1]
		_bulge(w, q, 23.0 * sz, 1.0, sd % 97)
		if g.vrng.randf() < 0.5:
			clod(q, 1, Vector2.ZERO, 90.0, 190.0, SOIL_S)


## ==== 横抽扫过的地：细须乱挥两秒 ====
func _field_ground(w, e: Dictionary, now: float) -> void:
	for t in e.get("thorns", []):
		var al: float = minf(1.0, minf((now - float(t.get("t0", now - 1.0))) / 0.12, (float(t.until) - now) / 0.07))   # 伤人伤到最后一刻，边也亮到最后一刻，然后利落收掉
		if al <= 0.0:
			continue
		var p: Vector2 = t.pos
		var n := 20
		var q := PackedVector2Array([p])
		for i in n + 1:
			q.append(snap(p + Vector2.from_angle(float(t.ang) + deg_to_rad(50.0) * lerpf(-1.0, 1.0, float(i) / float(n))) * 200.0))
		fan_fill(w, p, q, Color(SOIL[3], 0.34 * al))
		rim(w, q, 0.0, Color(RED, al), Color(RED, al), true, 2.6)   # 站在里面一直掉血：边一直在


func _field(e: Dictionary, now: float) -> void:
	for t in e.get("thorns", []):
		var u: float = now - float(t.get("t0", now - 1.0))
		var left: float = float(t.until) - now
		var ls: Array = []
		for i in 26:
			var h: int = h2(int(float(t.t0) * 50.0) if t.has("t0") else 3, i)
			var a: float = float(t.ang) + deg_to_rad(47.0) * (float(h % 1000) / 500.0 - 1.0)
			ls.append([(t.pos as Vector2) + Vector2.from_angle(a) * (46.0 + 146.0 * sqrt(float(h / 1000 % 100) / 100.0)), h])
		ls.sort_custom(func(x, y): return x[0].y < y[0].y)
		for q in ls:
			var h: int = q[1]
			var gr: float = clampf(minf((u - 0.04 - float(h % 12) / 100.0) / 0.12, left / 0.2), 0.0, 1.0)
			if gr > 0.0:
				stand("tend", kind(e) * 4 + (int(now * 9.0) + h) % 4, q[0], Vector2(11, 23), lit(q[0]), h % 2 == 0, 26.0 * (1.0 - ease_out(gr)))


## ==== 藤痕：它走过的地方翻着土、留着一截会缠人的细藤；连着喷口的那段烧起来 ====
func _trail(w, e: Dictionary, now: float) -> void:
	var tr: Array = e.get("vtrail", [])
	var i := 0
	while i < tr.size():
		var j: int = i
		while j + 1 < tr.size() and (tr[j + 1].pos as Vector2).distance_to(tr[j].pos) < 60.0:
			j += 1
		var v := PackedVector2Array()
		var al := 0.0
		for z in range(i, j + 1):
			v.append(tr[z].pos)
			al = maxf(al, clampf((float(tr[z].until) - now) / 0.8, 0.0, 1.0))
		if v.size() < 2:
			v.append(v[0] + Vector2(10, 0))
		var q: PackedVector2Array = along(v, 12.0)
		var f0: float = clampf(1.0 - (float(tr[i].until) - now) / 0.9, 0.0, 1.0) * 0.12 if v.size() > 4 else 0.0
		rag(w, q, f0, 1.0, 22.0, int(e.id) + 3, [[1.0, Color(SOIL[3], 0.42 * al)]])
		var c := PackedVector2Array()
		for z in q.size():
			c.append(q[z] + (q[mini(z + 1, q.size() - 1)] - q[maxi(z - 1, 0)]).normalized().orthogonal() * sin(q[z].x * 0.07 + q[z].y * 0.05) * 9.0)
		rag(w, c, f0, 1.0, 7.0, int(e.id) + 5, [[1.0, Color(BARK[2], al)], [0.6, Color(BARK[1], al)]])
		for z in range(2, c.size() - 1, 4):   # 支出来的小叶芽，染着它的颜色
			var h: int = h2(int(c[z].x), int(c[z].y))
			var o: Vector2 = snap(c[z] + Vector2([-8.0, 6.0][h % 2], -4.0))
			w.tb_quad(o, o + Vector2(4, -4), o + Vector2(6, -2), o + Vector2(2, 2), Color(TIP[kind(e)][h % 2], al))
		i = j + 1


func _flames(e: Dictionary, now: float) -> void:
	for p in e.get("vtrail", []):
		var left: float = float(p.fire) - now
		if left <= 0.0:
			continue
		for i in 2:
			var h: int = h2(int(p.pos.x) + i, int(p.pos.y))
			var q: Vector2 = (p.pos as Vector2) + Vector2(float(h % 30) - 15.0, float(h / 30 % 16) - 8.0)
			stand("flame", (int(now * 11.0) + h) % 4, q, Vector2(7, 20), glow, h % 2 == 0, 22.0 * (1.0 - minf(1.0, left / 0.25)))


## ==== 熔岩口：地上一个裂开的口子，里头的熔岩一涨一落；要喷了越来越亮 ====
func _vents(w, e: Dictionary, now: float) -> void:
	for v in e.get("vents", []):
		var key := Vector2i(int(v.x), int(v.y))
		if not seen_v.has(key):
			seen_v[key] = now
			if seen_v.size() > 40:
				seen_v.erase(seen_v.keys()[0])
			clod(v, 9, Vector2.ZERO, 140.0, 260.0, SOIL_S)
		if not seen(v, 90.0):
			continue
		var sd: int = h2(key.x, key.y) % 997
		var born: float = ease_out((now - float(seen_v[key])) / 0.5)
		var hot := 0.0
		for t in g.warns:
			if not t.done and str(t.get("vc", "")) == "vent" and (t.pos as Vector2).distance_to(v) < 4.0:
				hot = maxf(hot, float(t.t) / float(t.dur))
		var r: float = 27.0 * born * (1.0 + 0.12 * hot)
		for i in 5:   # 口子四周的裂缝：缝里透着红
			rag(w, crack(v, TAU * (float(i) + float(h2(sd, i) % 60) / 100.0) / 5.0, r * 0.7, r * (1.7 + float(h2(sd, i + 5) % 60) / 100.0), sd + i), 0.0, born, 5.0, sd + i, [[1.0, FIRE[4]], [0.5, FIRE[3].lerp(FIRE[1], hot)]])
		fan_fill(w, v, disc(v + Vector2(0, 1), r * 1.3, sd, 4.0), SOIL[3])
		fan_fill(w, v, disc(v + Vector2(0, -2), r * 1.16, sd + 1, 4.0), SOIL[2])
		fan_fill(w, v, disc(v + Vector2(0, 1), r * 0.94, sd + 2, 3.0), FIRE[4])
		var br: float = 0.5 + 0.5 * sin(now * (2.6 + 9.0 * hot) + float(sd))
		fan_fill(w, v, disc(v + Vector2(0, 2), r * (0.72 + 0.06 * br), sd + 3, 3.0), FIRE[3].lerp(FIRE[2], 0.3 + 0.7 * hot))
		fan_fill(w, v, disc(v + Vector2(-2, 3), r * (0.42 + 0.1 * br + 0.14 * hot), sd + 4, 3.0), FIRE[2].lerp(FIRE[0], hot))


func _vent_w(w, p: Vector2, r: float, k: float, sd: int) -> void:
	var d: PackedVector2Array = disc(p, r, sd)
	fan_fill(w, p, d, Color(0.3, 0.08, 0.03, 0.16 + 0.24 * k))
	fan_fill(w, p, disc(p, r * ease_out(k) * 0.96, sd + 1, 5.0), Color(0.62, 0.18, 0.04, 0.1 + 0.18 * k))
	for i in 9:   # 裂缝从口子往外爬到边，缝里越来越亮
		rag(w, crack(p, TAU * (float(i) + float(h2(sd, i) % 50) / 100.0) / 9.0, 26.0, r * 0.96, sd + i), 0.0, ease_out(k * 1.1), 7.0, sd + i, [[1.0, FIRE[4]], [0.55, FIRE[3].lerp(FIRE[1], k)], [0.24, Color(FIRE[1].lerp(FIRE[0], k), k)]])
	_frim(w, d, k)


## 喷起来的熔岩：0.08 秒冲到顶，停一会儿，从下往上断、塌下来
func _jets(w, now: float, fwd: bool) -> void:
	if not fwd:
		jets = jets.filter(func(q): return now - float(q.t0) < 0.72)
	for q in jets:
		var u: float = now - float(q.t0)
		var p: Vector2 = q.p
		if u < 0.0 or (p.y > g.ppos.y + 6.0) != fwd:
			continue
		var up: float = ease_out(u / 0.09)
		var dn: float = clampf((u - 0.34) / 0.36, 0.0, 1.0)
		var H: float = float(q.h) * up * (1.0 - 0.5 * dn * dn)
		var bot: float = float(q.h) * 0.5 * dn * dn
		if H - bot < 6.0:
			continue
		var hw: float = float(q.r) * (0.19 if float(q.r) > 60.0 else 0.26) * (1.0 - 0.45 * dn)
		var near: float = 1.0 if not fwd or absf(p.x - g.ppos.x) > hw + 26.0 else 0.55
		for lay in 3:
			var kx: float = [1.0, 0.7, 0.36][lay]
			var col: Color = [FIRE[3], FIRE[2], Color(FIRE[0].r * 1.15, FIRE[0].g * 1.15, FIRE[0].b * 1.1)][lay]
			col.a = near
			var pa := Vector2.ZERO
			var pb := Vector2.ZERO
			for z in 9:
				var f: float = float(z) / 8.0
				var y: float = -lerpf(bot, H - 8.0 * float(lay), f)
				var wx: float = 3.0 * sin(now * 34.0 + float(z) * 1.9 + float(q.sd))
				var hh: float = hw * kx * (1.12 - 0.5 * f + 0.22 * maxf(0.0, f - 0.7) / 0.3) * (0.35 if z == 8 else 1.0) + absf(wx) * 0.4
				var a: Vector2 = snap(p + Vector2(wx - hh, y))
				var b: Vector2 = snap(p + Vector2(wx + hh, y))
				if z > 0:
					w.tb_quad(pa, a, b, pb, col)
				pa = a
				pb = b
	w.tb_flush()


## 溅在地上的熔岩：摊开，从边上往里结壳，壳裂开、缝里还红着，最后缩掉
func _pools(w, now: float, mouth: bool) -> void:
	if not mouth:
		pools = pools.filter(func(q): return now - float(q.t0) < float(q.life))
	for q in pools:
		if bool(q.get("mouth", false)) != mouth or not seen(q.p, float(q.r) + 8.0):
			continue
		var u: float = clampf((now - float(q.t0)) / float(q.life), 0.0, 1.0)
		var p: Vector2 = q.p
		var sd: int = q.sd
		var r: float = float(q.r) * ease_out((now - float(q.t0)) / 0.12) * (1.0 - 0.75 * pow(u, 3.0))
		var cool: float = clampf((u - 0.12) / 0.6, 0.0, 1.0)
		var al: float = clampf((1.0 - u) / 0.25, 0.0, 1.0)
		fan_fill(w, p, disc(p, r, sd, 7.0), Color(FIRE[4], al))
		fan_fill(w, p, disc(p, r * 0.9, sd + 1, 7.0), Color(FIRE[2].lerp(CRUST, cool), al))
		if cool < 0.9:   # 壳从外往里结：中间最后凉
			fan_fill(w, p, disc(p, r * 0.8 * (1.0 - cool), sd + 2, 5.0), Color(FIRE[1].lerp(FIRE[2], cool), al))
		if cool > 0.15 and r > 12.0:
			var n: int = 3 if r < 34.0 else 9
			var hot: Color = FIRE[1].lerp(FIRE[3], clampf((u - 0.3) / 0.55, 0.0, 1.0))
			for i in n:
				rag(w, crack(p, TAU * (float(i) + float(h2(sd, i) % 60) / 100.0) / float(n), r * 0.12, r * (0.62 + float(h2(sd, i + 9) % 26) / 100.0), sd + i, 0.5), 0.0, 1.0, 3.0 if r < 34.0 else 5.0, sd + i, [[1.0, Color(FIRE[3].lerp(FIRE[4], 0.3), al)], [0.55, Color(hot, al)]])
	w.tb_flush()


## 顺着裂缝烧过去的火：一排火墙从这头窜到那头
func _burns(w, now: float) -> void:
	burns = burns.filter(func(q): return now - float(q.t0) < 0.6)
	for q in burns:
		var u: float = now - float(q.t0)
		var a: Vector2 = q.a
		var b: Vector2 = q.b
		var v: PackedVector2Array = along(PackedVector2Array([a, b]), 22.0)
		var al: float = clampf((0.6 - u) / 0.3, 0.0, 1.0)
		rag(w, v, 0.0, clampf(u / 0.1, 0.0, 1.0), 44.0 * (0.55 + 0.45 * al), q.sd, [[1.0, Color(FIRE[4], 0.8 * al)], [0.74, Color(FIRE[3], al)], [0.4, Color(FIRE[1], al)]])
	w.tb_flush()
	for q in burns:
		var u: float = now - float(q.t0)
		var a: Vector2 = q.a
		var b: Vector2 = q.b
		var L: float = a.distance_to(b)
		var nv: Vector2 = (b - a).normalized().orthogonal()
		for i in int(L / 20.0):
			var f: float = (float(i) + 0.5) * 20.0 / L
			var v0: float = u - f * 0.1
			if v0 < 0.0:
				continue
			var h: int = h2(int(q.sd), i)
			var hgt: float = minf(1.0, v0 / 0.06) * clampf((0.56 - u) / 0.2, 0.0, 1.0)
			stand("flame", (int(now * 13.0) + h) % 4, a.lerp(b, f) + nv * (float(h % 66) - 33.0), Vector2(7, 20), glow, h % 2 == 0, 22.0 * (1.0 - hgt))


## 抖落余烬 / 源石剥落落地的那一簇
func _fires(now: float) -> void:
	fires = fires.filter(func(q): return now - float(q.t0) < 0.7)
	for q in fires:
		var u: float = now - float(q.t0)
		var hgt: float = minf(1.0, u / 0.06) * clampf((0.7 - u) / 0.2, 0.0, 1.0)
		for i in 3:
			var c: Vector2 = (q.p as Vector2) + Vector2([-15.0, 14.0, 0.0][i], [-5.0, -2.0, 8.0][i])
			if q.ori:
				stand("shard", (int(q.sd) + i) % 4, c, Vector2(6, 11), glow, i == 1, 12.0 * (1.0 - hgt))
			else:
				stand("flame", (int(now * 12.0) + i + int(q.sd)) % 4, c, Vector2(7, 20), glow, i == 1, 22.0 * (1.0 - hgt))


## 抛过来的熔岩团：翻着滚、拖一条火尾，影子画在预警里
func _lobs(w, now: float) -> void:
	var ls: Array = g.warns.filter(func(t): return not t.done and str(t.get("vc", "")) == "lob")
	for t in ls:
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var a: Vector2 = t.get("src", t.pos)
		var at := func(f: float) -> Vector2:
			return a.lerp(t.pos, f) + Vector2(0, -(150.0 + a.distance_to(t.pos) * 0.35) * 4.0 * f * (1.0 - f) * 0.7 - 6.0)
		for z in 5:
			var f: float = k - 0.028 * float(5 - z)
			if f > 0.0:
				var q: Vector2 = snap(at.call(f))
				var s: float = 2.0 + float(z) * 1.6
				w.tb_quad(q + Vector2(-s, -s), q + Vector2(s, -s), q + Vector2(s, s), q + Vector2(-s, s), Color(FIRE[3].lerp(FIRE[1], float(z) / 4.0), 0.35 + 0.13 * float(z)))
	w.tb_flush()
	for t in ls:
		var k: float = clampf(float(t.t) / float(t.dur), 0.0, 1.0)
		var a: Vector2 = t.get("src", t.pos)
		mid_at("lava", (int(now * 14.0) + int(t.pos.x)) % 4, a.lerp(t.pos, k) + Vector2(0, -(150.0 + a.distance_to(t.pos) * 0.35) * 4.0 * k * (1.0 - k) * 0.7 - 6.0), glow)


## ==== 活性源石：一片发黑的地，边上立着三四簇橙黄的源石。队长踩上换输出，藤蔓踩上变脆 ====
func _ori_ground(w, e: Dictionary, now: float) -> void:
	for v in e.get("ori", []):
		var p: Vector2 = v
		if not seen(p, 80.0):
			continue
		var sd: int = h2(int(p.x), int(p.y)) % 997
		var hot: bool = p.distance_to(e.pos) < 70.0 + float(e.r) * 0.5 and not e.get("under", false)
		var me: bool = p.distance_to(g.ppos) < 70.0
		var hb: float = 0.5 + 0.5 * sin(now * (9.0 if hot else 3.0) + float(sd))
		var c: Color = Color(GOLD.r * (1.0 + 0.35 * hb), GOLD.g * (1.0 + 0.35 * hb), GOLD.b * (1.0 + 0.2 * hb)) if hot or me else Color(GOLD.r * 0.86, GOLD.g * 0.8, GOLD.b * 0.7)
		var cs := [Color(0.13, 0.09, 0.08, 0.62), Color(0.09, 0.06, 0.06, 0.7), FIRE[4], FIRE[3].lerp(FIRE[1], (0.35 + 0.65 * hb) if hot or me else 0.2 + 0.2 * hb), Color(0.12, 0.07, 0.02, 0.5), c]
		var ls: Array = _ori_shape(w, p, sd)
		for i in 6:
			w.tb_solid(ls[i], Vector2.ZERO, cs[i])


class Cut:   # 让 rag 往单独一批里切，不进这一帧的画面
	var tb

	func tb_band(a: PackedVector2Array, b: PackedVector2Array, col: Color) -> void:
		tb.band(a, b, col)


## 一块源石地的形状从头到尾不变，切一次留着：地、芯子、裂缝两层、圈两层，每帧只换颜色
func _ori_shape(w, p: Vector2, sd: int) -> Array:
	var key := Vector2i(int(p.x), int(p.y))
	if ori_tri.has(key):
		return ori_tri[key]
	if ori_tri.size() > 40:
		ori_tri.clear()
	var tb = TB.new()
	tb.cell = w._tbb.cell
	tb.min_w = w._tbb.min_w
	tb.grid_lines = w._tbb.grid_lines
	var shim := Cut.new()
	shim.tb = tb
	var out: Array = []
	var cut := func() -> void:
		out.append(tb.pts)
		tb.pts = PackedVector2Array()
	var d := PackedVector2Array()
	for i in 40:
		d.append(snap(p + Vector2.from_angle(TAU * float(i) / 40.0) * (70.0 + float(h2(sd, i) % 5) - 2.0)))   # 站没站上去按直线距离算，圈不压扁
	tb.star(p, d, Color.WHITE)
	cut.call()
	tb.star(p, disc(p, 46.0, sd + 1, 6.0), Color.WHITE)
	cut.call()
	for k in [1.0, 0.55]:
		for i in 7:
			rag(shim, crack(p, TAU * (float(i) + 0.3) / 7.0, 8.0, 64.0, sd + i), 0.0, 1.0, 4.0, sd + i, [[k, Color.WHITE]])
		cut.call()
	for wd in [7.0, 3.0]:
		tb.lines_q(d, Color.WHITE, wd)
		cut.call()
	ori_tri[key] = out
	return out


func _ori_stones(e: Dictionary, now: float) -> void:
	for v in e.get("ori", []):
		var p: Vector2 = v
		if not seen(p, 110.0):
			continue
		var sd: int = h2(int(p.x), int(p.y)) % 997
		var hot: bool = (p.distance_to(e.pos) < 70.0 + float(e.r) * 0.5 and not e.get("under", false)) or p.distance_to(g.ppos) < 70.0
		var hb: float = 0.5 + 0.5 * sin(now * 8.0 + float(sd))
		var ls: Array = []
		for i in 4:
			ls.append([p + Vector2.from_angle(TAU * (float(i) + 0.12 + float(h2(sd, i) % 40) / 100.0) / 4.0) * Vector2(58.0, 50.0), (sd + i) % 4])
		ls.sort_custom(func(x, y): return x[0].y < y[0].y)
		for q in ls:
			spr("ori", q[1], q[0], Vector2(15, 33), Color(1.2 + 0.35 * hb, 1.15 + 0.3 * hb, 1.1 + 0.1 * hb) if hot else lit(q[0]), int(q[1]) % 2 == 0)
		if hot and g.vrng.randf() < 0.25:
			clod(p + Vector2(g.vrng.randf_range(-50, 50), g.vrng.randf_range(-30, 30)), 1, Vector2.ZERO, 20.0, 260.0, [FIRE[1], FIRE[2]])


## 踩着源石：身上也长出几簇（原作怕的就是它）
func _stones_on(e: Dictionary, now: float) -> void:
	var on: bool = e.get("ori_on", false) and not e.get("under", false)
	var k: float = clampf(float(e.get("vc_ori", 0.0)) + (0.05 if on else -0.05), 0.0, 1.0)
	e["vc_ori"] = k
	if k <= 0.0:
		return
	var fl: float = signf(float(e.get("fx", 1.0)))
	for i in 6:   # 长在背上、肩上和根上，脸（眉心宝石、金冠）留着看得见
		var o: Vector2 = [Vector2(-40, -58), Vector2(40, -40), Vector2(-52, -6), Vector2(44, 2), Vector2(-26, -86), Vector2(24, 8)][i]
		var u: float = clampf(k * 1.6 - float(i) * 0.1, 0.0, 1.0)
		if u > 0.0:
			var hb: float = 0.5 + 0.5 * sin(now * 8.0 + float(i))
			spr("ori" if i < 2 else "shard", i % 4, (e.pos as Vector2) + Vector2(o.x * fl, o.y + 20.0), Vector2(15, 30) if i < 2 else Vector2(6, 10), Color(1.15 + 0.3 * hb, 1.1 + 0.25 * hb, 1.05), o.x < 0.0, false, (38.0 if i < 2 else 12.0) * (1.0 - (0.5 if i < 2 else 1.0) * u))


## ==== 缠腿：两三道须绕着队长脚边收紧；到时候 / 冲开的时候断成几截 ====
func _legs(es: Array, now: float) -> void:
	for e in es:
		var at: float = float(e.get("rooted_at", -9.0))
		var age: float = now - at
		if age > 2.0:
			continue
		var d: Dictionary = in_done.get(int(e.id), {})
		var kd: int = kind(e)
		if g.combat.slows.has("entangle") and age < 1.4:
			d["leg"] = at
			var f: int = mini(3, int(age / 0.05))
			if f == 3 and int(now * 9.0) % 3 == 0:
				f = 2
			spr("leg", kd * 4 + f, g.ppos + Vector2(0, 20), Vector2(17, 20), Color(1.7, 1.7, 1.7) if age < 0.06 else lit(g.ppos))
		elif d.get("leg", -1.0) == at:
			d["leg"] = -1.0
			clod(g.ppos + Vector2(0, 10), 10, Vector2.ZERO, 190.0, 230.0, [BARK[1], BARK[2], TIP[kd][0], TIP[kd][1]])

extends "res://scripts/render/canon/canon_sea.gd"
## 伊莎玛拉的画面（照原作改，docs/448 §18）。只画，不动判定、预警时长、伤害，也不抽 g.rng。
## 原作里她先是抱着杖、为大群唱歌的人；变身以后白鳞金棘，「她不再歌唱，它为大群发声」；抗争之泪是白金色的星芒；第三结局的海水是鲜红的，之后是大静谧（PRTS）。
## 所以全场只有四样料：金棘（从水里刺出来）、白鳞、星泪、海水（前两幕青绿，末幕鲜红）。声音画成一道道弧。
## 每一样东西都有来路：棘从地里顶出来、缩回去；水先涌再退；泪从天上落下来；鳞从水里立起来、碎成一把。没有一件是凭空出现、整件消失的。
## 认预警靠 act / cr（_kind），认完打上 cr_own；旧画法（ishar_tell_draw、boss_beam、telegraph 的结算特效）见 on() 就让开。
## 小件烘在 fx/ishar/canon.png（tools/ishar_props_gen.py，1 纹素 = 2 世界像素），格子表和脚本里的 CELLS 一致。

const Bal = preload("res://scripts/core/balance.gd")
const A = preload("res://scripts/art.gd")
const PATH := "res://themes/deep_sea/fx/ishar/canon.png"

const CELLS := {   # 名字: [左, 上, 格宽, 格高, 格数]
	"crest": [0, 0, 160, 32, 4],
	"crest_r": [0, 32, 160, 32, 4],
	"swell": [0, 64, 60, 30, 4],
	"swell_r": [240, 64, 60, 30, 4],
	"voice": [480, 64, 160, 15, 1],
	"vein": [480, 80, 80, 7, 2],
	"spray": [0, 94, 58, 54, 4],
	"spray_r": [232, 94, 58, 54, 4],
	"back": [464, 94, 56, 48, 3],
	"foam": [0, 148, 34, 18, 5],
	"foam_r": [170, 148, 34, 18, 5],
	"scale": [340, 148, 12, 11, 6],
	"mote": [412, 148, 9, 9, 4],
	"star": [448, 148, 30, 30, 2],
	"thorn": [508, 148, 22, 40, 4],
	"bloom": [0, 178, 60, 50, 4],
	"plate": [240, 188, 26, 34, 3],
}
const FOOT := {"back": Vector2(28, 42), "thorn": Vector2(11, 35), "plate": Vector2(13, 30), "bloom": Vector2(30, 37)}
const TALL := {"back": [18.0, 37.0, 22.0], "thorn": [33.0, 28.0, 25.0, 16.0], "plate": [30.0, 30.0, 30.0]}   # 每一格画了多高（纹素）

const TEAL := [Color8(240, 255, 250), Color8(178, 240, 226), Color8(98, 206, 196), Color8(44, 156, 156), Color8(20, 106, 116), Color8(10, 68, 82), Color8(5, 38, 50)]
const CRIM := [Color8(255, 230, 222), Color8(248, 168, 158), Color8(222, 90, 90), Color8(178, 42, 56), Color8(126, 20, 40), Color8(80, 10, 30), Color8(44, 5, 20)]
const HORN := [Color8(255, 250, 222), Color8(250, 224, 140), Color8(222, 172, 66), Color8(108, 66, 26)]     # 金屑：好的那颗泪碎开
const SCALES := [Color8(255, 255, 250), Color8(226, 236, 232), Color8(116, 140, 150), Color8(222, 172, 66)]
const DARK := [Color8(4, 24, 32), Color8(10, 68, 82), Color8(98, 206, 196)]                                  # 裂缝：芯、边、刚裂开时的边
const GLARE := Color(0.45, 1.05, 1.0)     # 打中时照在地上的光
const VOICE := Color(0.72, 1.12, 1.06)    # 声：嘴里那道青光
const RISE := 0.07        # 棘顶出来几秒
const SINK := 0.26        # 缩回去几秒

var stands: Array = []     # 海嗣从地里刺出来的骨刺 {c, i, p, f, t0, stay, sd}
var backs: Array = []      # 她的身子砸回水里 {p, t0, f}
var rips: Array = []       # 爪子撕开的水 {p, a, hf, R, s: 往哪边扫, t0, sd}
var blooms: Array = []     # 泪落地绽开 [点, 几时, 翻不翻]
var beams: Array = []      # 声 {p, a, L, wid, t0, dur, sd}：打出来的一道，亮一下再收细
var pools: Array = []      # 潮涌以后留着的水 {p, r, t0, until, sd, w: 那条预警}
var rushes := {}           # 哪一只 → {t0, last, n, hurt}
var plates := {}           # 哪一只 → {海嗣编号: {a, t0, v}}
var veins := {}            # 海嗣编号 → {a, b, t0, cut}
var sweeps := {}           # 正在扫的声：键 → 上一帧的 {p, a, L, wid}
var known := {}            # 在场的 → e
var ghosts: Array = []     # 变身那一刻人形沉进水里 {p, t0}
var wash: Array = []       # 倒下以后沉下去，翻在身前的水花和沫 [点, 几时, 翻不翻, 沫是哪种（-1 = 水花）]
var hit_t := -9.0
var kick_id := -1
var act := 0
var tide := {}             # 大静谧那圈水 {c, R, off 几时开始退, dead 她倒了}


func _init(game) -> void:
	super(game)
	cells = CELLS
	chunk_spin = {"scale": true}
	hot = [TEAL[0], TEAL[2], TEAL[4]]
	sea = TEAL
	boomy = false
	CREEP = Color(TEAL[5], 0.8)


static func on() -> bool:
	return Bal.v("boss/ishar_canon", 1.0) > 0.0


func wave_pal(q: Dictionary) -> Array:
	var c: Array = CRIM if q.get("red", false) else TEAL
	return [Color(1.15, 1.25, 1.22), c[0], c[1], c[3], c[5]]


func busy() -> bool:
	return not (stands.is_empty() and backs.is_empty() and rips.is_empty() and sprays.is_empty() and swells.is_empty() and foams.is_empty() and blooms.is_empty() and beams.is_empty() and pools.is_empty() and waves.is_empty()
		and chunks.is_empty() and stars.is_empty() and known.is_empty() and veins.is_empty() and ghosts.is_empty() and wash.is_empty() and tide.is_empty() and not hit.busy())


## 脚底：她的贴图脚底锚在这里（world.gd 给她固定按判定半径 31 算）
static func ft(e: Dictionary) -> Vector2:
	return e.pos + Vector2(0, 31.0)


## 这条预警是哪一招（空 = 不归这里画）
static func _kind(t: Dictionary) -> String:
	if t.has("cr"):
		return str(t.cr)
	match str(t.get("act", "")):
		"ishar_line": return "ray"
		"ishar_echo": return "charge"
		"ishar_sweep": return "beam"
		"ishar_dash", "dash": return "rush"
		"bite", "sweep": return "bite"
		"song_ring": return "ring"
		"ishar_strike": return "tide" if float(t.r) > 90.0 else ("spines" if float(t.r) > 65.0 else ("echo" if float(t.r) > 55.0 else "fall"))
		"final_attack": return "thorns" if str(t.shape) == "line" else "call"
	return {"line": "thorns", "circle": "call"}.get(str(t.get("shape", "")), "")


## ---- 三层：ground 地面，mid 单位下面，front 单位上面。es = 在场的她
func ground(w, es: Array, now: float) -> void:
	begin(PATH)
	fore.clear()   # 预警里立着的小件（棘尖、翻涌）也压在队长上面：这一帧从这里开始收
	vr = w.view_rect(0.0)
	own = ft(es[0]) if not es.is_empty() else Vector2.INF
	if not es.is_empty():
		act = clampi(int(es[0].get("gates_passed", 0)), 0, 2) if int(es[0].phase) == 2 else 0
		red = "_r" if act == 2 else ""
		sea = CRIM if act == 2 else TEAL
	for e in es:
		if not known.has(int(e.id)):
			known[int(e.id)] = e
		_watch(e, now)
	for id in known.keys():
		var e: Dictionary = known[id]
		if e.get("dead", false) or not es.any(func(x): return is_same(x, e)):
			_gone(e, now)
			known.erase(id)
			rushes.erase(id)
			plates.erase(id)
	for f in g.fx:   # 星泪碎开、海嗣那头散开的声
		if f.kind == "skad_pop" and not f.has("cr"):
			f["cr"] = true
			_sd += 1
			blooms.append([f.pos, now, _sd % 2 == 0])
			clod(f.pos, 4, Vector2.ZERO, 150.0, 170.0, [STARC[0], TEAL[1]] if not f.get("good", false) else [HORN[0], HORN[1]])
	for t in g.warns:
		var o = t.get("owner")
		if not o is Dictionary or str(o.get("type", "")) != "ishar":
			continue
		if not t.has("cr_own"):
			t["cr_own"] = _kind(t)
			_sd += 1
			t["cr_sd"] = _sd * 37
		if t.done and t.cr_own != "" and not t.has("cr_b"):
			t["cr_b"] = true
			if not (str(t.act) == "final_attack" and g.bai.finals.cancelled(t)):
				_burst(o, t, now)
	for e in es:
		_arena(w, e, now)
		_tide(w, e, now)
	_ebb(w, now)
	_pools(w, now)
	_foams(now)
	_veins(es, now)
	_warns(w, now)


func mid(w, es: Array, now: float) -> void:
	w.tb_flush()
	for e in es:
		_tears(e, now)
	stars_draw(w, now, DARK)
	_waves(w, now)
	_rings(w, now)
	for e in es:
		_rush(w, e, now)
		_plates(w, e, now, false)
	w.tb_flush()
	_swells(now)
	_backs(now)
	_stands(now)
	_sprays(now)
	_rips(w, now)
	clods_draw(w, now)
	_chunks(w, now)


func front(w, es: Array, now: float) -> void:
	w.tb_flush()
	flush_fore()
	for e in es:
		_plates(w, e, now, true)
		_edge(w, e, now)
	_spirits(es, now)
	_wash(now)
	_falling(w, now)
	_blooms(now)
	for e in es:
		_sweeps(w, e, now)
		_mouth(w, e, now)
	_beams(w, now)
	_flow(w, es, now)
	w.tb_flush()


## ==== 小件 ====
## 海嗣的骨刺从 p 顶出来：t0 可以是以后；stay 秒以后缩回去。她这一场只有「海嗣齐刺」用尖刺（docs/453 §3.3）
func horn(p: Vector2, i: int, t0: float, stay: float, cell := "thorn", fl := false) -> void:
	if not seen(p, 160.0):
		return
	if stands.size() > 150:
		stands.pop_front()
	_sd += 1
	stands.append({"c": cell, "i": i, "p": p, "f": fl, "t0": t0, "stay": stay, "sd": _sd})


func _stands(now: float) -> void:
	stands = stands.filter(func(q): return now - float(q.t0) < float(q.stay) + SINK)
	stands.sort_custom(func(x, y): return x.p.y < y.p.y)
	for q in stands:
		var u: float = now - float(q.t0)
		if u < 0.0 or not seen(q.p, 120.0):
			continue
		var tall: float = TALL[q.c][q.i]
		var up: float = ease_out(u / RISE)
		if u > float(q.stay):
			var s: float = clampf((u - float(q.stay)) / SINK, 0.0, 1.0)
			up = 1.0 - s * s
			if not q.has("dn"):   # 缩回去的地方翻一点沫
				q["dn"] = true
				if int(q.sd) % 2 == 0:
					foams.append([q.p, int(q.sd) % 5, now, 0.8, q.f, red])
		var p: Vector2 = q.p
		if u < 0.12:
			p.y -= PX * roundf(2.0 * sin(u / 0.12 * PI))   # 顶过头再落回来
		stand(q.c, q.i, p, FOOT[q.c], lit(p), q.f, roundf(tall * (1.0 - up)))


## 三重齐击：她的身子从水里拱起来（预警里就在往上拱），到点整个砸回去：一帧压扁，两头的水炸开，再沉下去
func _backs(now: float) -> void:
	backs = backs.filter(func(q): return now - float(q.t0) < 0.62)
	for q in backs:
		var u: float = now - float(q.t0)
		if not seen(q.p, 140.0):
			continue
		var p: Vector2 = q.p
		var dn: float = clampf((u - 0.36) / 0.26, 0.0, 1.0)
		if u > 0.05 and u < 0.17:   # 砸到底弹一下
			p.y -= PX * roundf(2.0 * sin((u - 0.05) / 0.12 * PI))
		if dn > 0.0 and not q.has("dn"):
			q["dn"] = true
			for s in [-34.0, 2.0, 36.0]:
				foam(p + Vector2(s, 2.0), now, 1.1)
		stand("back", 1 if u < 0.04 else 2, p, FOOT.back, Color(1.18, 1.18, 1.18) if u < 0.08 else lit(p), q.f, 14.0 if u < 0.04 else roundf(TALL.back[2] * dn * dn))


func _back_up(p: Vector2, k: float, rem: float, now: float, fl: bool) -> void:
	if k < 0.14 or not seen(p, 140.0):
		return
	var q: Vector2 = p + Vector2(PX * float(int(now * 40.0) % 2) if rem < 0.2 else 0.0, 0.0)
	if k < 0.42:   # 先冒出一道脊
		stand("back", 0, q, FOOT.back, lit(p), fl, roundf(TALL.back[0] * (1.0 - ease_out((k - 0.14) / 0.26))))
	else:   # 再整个拱起来，停在最高的地方
		stand("back", 1, q, FOOT.back, lit(p), fl, roundf(20.0 * (1.0 - ease_out((k - 0.42) / 0.4))))


## 撕咬：三道爪痕从一头划到另一头，水被撕开，露出底下的黑；过一会儿从划起的那头合上
func _rips(w, now: float) -> void:
	rips = rips.filter(func(q): return now - float(q.t0) < 0.95)
	for q in rips:
		var u: float = now - float(q.t0)
		for z in 3:
			var h: int = h2(int(q.sd), z + 90)
			var x: float = clampf((u - 0.018 * float(z)) / 0.09, 0.0, 1.0)
			if x <= 0.0:
				continue
			var hf: float = float(q.hf) * (0.94 - 0.05 * float(h % 3))
			var r: float = float(q.R) * ([0.46, 0.7, 0.92][z] + 0.01 * float(h % 4))
			var n: int = maxi(8, int(hf * 2.0 * r / 20.0))
			var pts := PackedVector2Array()
			for i in n + 1:
				var f: float = float(i) / float(n)
				pts.append((q.p as Vector2) + Vector2.from_angle(float(q.a) + float(q.s) * hf * (2.0 * f - 1.0)) * (r - 9.0 * sin(f * PI) + 5.0 * sin(f * 9.0 + float(z))))
			var shut: float = pow(clampf((u - 0.4 - 0.05 * float(z)) / 0.45, 0.0, 1.0), 1.6)
			var hw: float = [14.0, 19.0, 16.0][z] * (1.0 - 0.6 * shut)
			var lays: Array = [[1.0, sea[1]], [0.8, sea[3]], [0.62, sea[5]], [0.42, DARK[0]]]
			if u < 0.13:   # 划过去那一下整道是亮的
				lays = [[1.0, sea[2]], [0.7, sea[0]]]
			rag(w, pts, shut * 0.96, x, hw, int(q.sd) + z, lays)
	w.tb_flush()


func _blooms(now: float) -> void:
	blooms = blooms.filter(func(q): return now - float(q[1]) < 0.36)
	for q in blooms:
		var u: float = now - float(q[1])
		if u >= 0.0:
			spr("bloom", mini(3, int(u / 0.05) if u < 0.1 else 1 + int((u - 0.05) / 0.1)), q[0], FOOT.bloom, glow, q[2])


## 声的一段弧：外沿亮、往里散，贴图一格 320 像素，长了就接
func _arc_strip(c: Vector2, r: float, a0: float, a1: float, hw: float, al: float, now: float) -> void:
	var L: float = absf(a1 - a0) * r
	var n: int = maxi(2, int(L / 36.0))
	var seg: int = 8
	for s in range(0, n, seg):
		var q := PackedVector2Array()
		var us := PackedFloat32Array()
		var ex: int = mini(seg, n - s)
		var show := false
		for z in ex + 1:
			# 从大角到小角：贴图上沿朝外
			var p: Vector2 = gp(c, r, lerpf(a1, a0, float(s + z) / float(n)))
			q.append(p)
			us.append(float(z) / float(seg))
			show = show or seen(p, 40.0)
		if show:
			strip(q, us, "voice", 0, hw, Color(VOICE, al))


## ==== 场地 ====
## 末幕：海水变成鲜红，从地里慢慢泛上来
func _arena(w, e: Dictionary, now: float) -> void:
	if act != 2:
		return
	if not e.has("is_rot_t"):
		e["is_rot_t"] = now
	_tint(w, e.pos, clampf((now - float(e.is_rot_t)) / 1.6, 0.0, 1.0))


func _tint(w, at: Vector2, up: float) -> void:
	var c: Vector2 = g.zone_c if g.zone_frozen else at
	var R: float = g.zone_r if g.zone_frozen else 650.0
	var p := PackedVector2Array()
	for i in 72:
		p.append(c + Vector2.from_angle(TAU * float(i) / 72.0) * R)   # 场地是正圆，不跟着地面压扁
	fan_fill(w, c, p, Color(0.42, 0.04, 0.12, 0.2 * up))


## 大静谧：鲜红的海水从场边漫进来。水面压着一层暗红，最前头是一道不断的白沫，后面跟着几道浪
func _tide(w, e: Dictionary, now: float) -> void:
	var f: Dictionary = e.get("ishar_fence", {})
	if f.is_empty():
		if not tide.is_empty() and not tide.has("off"):   # 收招了：不是一下没了，往场边退下去
			tide["off"] = now
		return
	var R: float = g.bai.boss("ishar").cards()._fence_r(e)
	tide = {"c": f.c, "R": R}
	var k: float = clampf((now - float(f.t0)) / 0.95, 0.0, 1.0)   # 头一秒从场边一路漫到位，漫到了才开始伤人（next = t0 + 1）
	_sea_at(w, f.c, R, 1.0 - (1.0 - k) * (1.0 - k), now)


## 退潮：她倒下、收招以后，红水一秒多退回场边，地上的红也跟着淡掉
func _ebb(w, now: float) -> void:
	if tide.is_empty() or not tide.has("off"):
		return
	var u: float = (now - float(tide.off)) / 1.3
	if u >= 1.0:
		tide = {}
		return
	if tide.has("dead"):
		_tint(w, tide.c, 1.0 - u)
	if float(tide.R) < 5000.0:
		_sea_at(w, tide.c, tide.R, 1.0 - u * u * (3.0 - 2.0 * u), now)


## 漫到位以后只是前后轻轻动：一秒重算 12 次就够（docs/448 §18.5）；还在涨、在退的时候每帧都算
func _sea_at(w, c: Vector2, R: float, k: float, now: float) -> void:
	var beat: int = int(now * (12.0 if k >= 1.0 else 60.0))
	held(w, "sea", beat, _sea_draw.bind(w, c, R, k, now))
	held(w, "sea_edge", beat, _sea_edge.bind(w, clampf(k * 3.0, 0.0, 1.0)))   # 白边压在浪头上面
	w.tb_flush()


var edge := PackedVector2Array()

func _sea_edge(w, al: float) -> void:
	w.tb_lines(edge, Color(1.1, 0.96, 0.94, al), 3.0, true)


func _sea_draw(w, c: Vector2, R: float, k: float, now: float) -> void:
	var al: float = clampf(k * 3.0, 0.0, 1.0)
	var zc: Vector2 = g.zone_c if g.zone_frozen else c
	var zr: float = (g.zone_r if g.zone_frozen else 650.0) + 40.0
	var Ro: float = maxf(R + 40.0, zr + 20.0)
	var n := 72
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in n + 1:
		var an: float = TAU * float(i) / float(n)
		var wob: float = 3.0 * sin(an * 7.0 + now * 1.3) + 2.0 * sin(an * 17.0 - now * 0.9)   # 沫线前后动，不出判定 5 像素
		var far: Vector2 = zc + Vector2.from_angle(an) * zr   # 外头一直铺到场边（场地是正圆），中间不留一圈空地
		var at: Vector2 = gp(c, R + wob, an)
		a.append(snap(far.lerp(at, k)))
		b.append(far + (far - zc) * 0.02)
	w.tb_band(a, b, Color(0.30, 0.02, 0.08, 0.58 * al))
	for q in 3:   # 后面跟着的浪：断开的几截，慢慢往里走
		var r: float = R + 46.0 + fmod(float(q) * 74.0 - now * 16.0, 222.0) + (222.0 if fmod(float(q) * 74.0 - now * 16.0, 222.0) < 0.0 else 0.0)
		if r > Ro - 10.0 or k < 1.0:
			continue
		for z in 5:
			var h: int = h2(q * 7, z)
			var a0: float = TAU * (float(z) + float(h % 40) / 100.0) / 5.0
			var m := PackedVector2Array()
			for i in 6:
				m.append(gp(c, r + 5.0 * sin(float(i) + float(h)), a0 + (0.5 + float(h / 40 % 30) / 100.0) * float(i) / 5.0))
			if m[0].distance_squared_to(m[5]) > 400.0 and (seen(m[0], 100.0) or seen(m[3], 100.0) or seen(m[5], 100.0)):
				rag(w, m, 0.0, 1.0, 9.0, h, [[1.0, Color(CRIM[5], 0.75 * al)], [0.5, Color(CRIM[3], 0.8 * al)], [0.18, Color(CRIM[1], 0.8 * al)]])
	w.tb_lines(a, Color(0.12, 0.0, 0.03, 0.7 * al), 7.0, true)
	var seg := 9
	for s in range(0, n, seg):   # 最前头的浪头：上沿（白沫）朝里
		var q := PackedVector2Array()
		var us := PackedFloat32Array()
		var show := false
		for z in seg + 1:
			var i: int = s + z
			var c2: Vector2 = a[i] + (a[i] - c).normalized() * 14.0
			q.append(c2)
			us.append(float(z) / float(seg))
			show = show or seen(c2, 90.0)
		if show:
			strip(q, us, "crest_r", (int(now * 7.0) + s / seg) % 4, 30.0, Color(1, 1, 1, al), Vector2.ZERO, true)
	edge = a


## 潮涌以后留着的水：先铺开，水面一圈圈往外推，最后潮枯，往中间收干
func _pools(w, now: float) -> void:
	if pools.is_empty():
		return
	var keep: Array = []
	for z in pools:
		var o: Dictionary = z.e
		if now < float(z.until) and (o.get("dead", false) or not (o.get("ishar_zones", []) as Array).any(func(x): return is_same(x.get("w"), z.w))):
			z.until = now   # 提前收了（她倒下、转幕）
		var u: float = now - float(z.t0)
		var over: float = now - float(z.until)
		if over < 0.55:
			keep.append(z)
		else:
			if not o.get("dead", false):
				spray(z.p, now)
			for i in 4:
				var h: int = h2(int(z.sd), i)
				foams.append([gp(z.p, float(z.r) * 0.6 * float(h % 100) / 100.0, float(i) * 2.4), h % 5, now, 1.0, h % 2 == 0, z.red])
			continue
		var k: float = ease_out(u / 0.22) if over < 0.0 else 1.0 - pow(clampf(over / 0.55, 0.0, 1.0), 1.4)
		if k < 0.06 or not seen(z.p, float(z.r) + 20.0):
			continue
		held(w, z.sd, int(now * (12.0 if u > 0.25 and over < 0.0 else 60.0) + float(int(z.sd) % 5) * 0.2), _pool_draw.bind(w, z, u, k))
	pools = keep
	if keep.is_empty():
		for key in _held.keys():
			if key is int:
				_held.erase(key)
	w.tb_flush()


func _pool_draw(w, z: Dictionary, u: float, k: float) -> void:
	var c: Array = CRIM if z.red != "" else TEAL
	var d: PackedVector2Array = disc(z.p, float(z.r) * k, int(z.sd))
	fan_fill(w, z.p, d, Color(c[5], 0.62))
	fan_fill(w, z.p, disc(z.p, float(z.r) * k * 0.72, int(z.sd) + 3, 5.0), Color(c[4], 0.4))
	for q in 5:   # 水面上断断续续的沫线，往外推
		var h: int = h2(int(z.sd), q)
		var f: float = fmod(u * (0.34 + float(h % 20) / 100.0) + float(h / 20 % 100) / 100.0, 1.0)
		var a0: float = float(q) * 1.31 + float(h / 90 % 60) / 100.0
		var m := PackedVector2Array()
		for i in 7:
			m.append(gp(z.p, float(z.r) * k * (0.14 + 0.78 * f) + 3.0 * sin(float(i) * 1.9 + float(q)), a0 + (0.9 + float(h % 50) / 80.0) * float(i) / 6.0))
		var al: float = minf(1.0, minf(f, 1.0 - f) * 6.0)
		rag(w, m, 0.0, 1.0, 5.0, h, [[1.0, Color(c[3], 0.9 * al)], [0.42, Color(c[1], al)]])
	w.tb_lines(d, Color(0.02, 0.05, 0.08, 0.75), 7.0, true)
	w.tb_lines(d, c[1], 3.0, true)


## 海嗣连到她身上的水脉：从它脚下流到她那儿；断了就从断口往她那边缩回去
func _veins(es: Array, now: float) -> void:
	var live := {}
	bat_open()
	for e in es:
		if int(e.phase) != 2 or now < float(e.get("transform_until", 0.0)):
			continue
		var src: Array = []
		for sl in e.get("web", []):
			if sl.get("o") is Dictionary and not sl.o.dead:
				src.append(sl.o)
		src.append_array(e.get("eyes", []).filter(func(o): return not o.dead))
		for o in src:
			var id: int = int(o.id)
			live[id] = true
			if not veins.has(id):
				veins[id] = {"t0": now, "cut": INF}
			veins[id].merge({"a": o.pos + Vector2(0, 10), "b": ft(e) + (o.pos - ft(e)).normalized() * 46.0, "cut": INF}, true)
	for id in veins.keys():
		var v: Dictionary = veins[id]
		if not live.has(id) and v.cut == INF:
			v.cut = now
		var f0 := 0.0
		if v.cut < INF:
			f0 = (now - float(v.cut)) / 0.3
			if f0 >= 1.0:
				veins.erase(id)
				continue
		var f1: float = clampf((now - float(v.t0)) / 0.4, 0.0, 1.0)
		var a: Vector2 = (v.a as Vector2).lerp(v.b, f0)
		var b: Vector2 = (v.a as Vector2).lerp(v.b, maxf(f1, f0))
		var L: float = a.distance_to(b)
		if L < 12.0 or not (seen(a, 80.0) or seen(b, 80.0) or seen((a + b) * 0.5, 80.0)):
			continue
		var n: int = maxi(1, roundi(L / 170.0))
		var lc: Color = Color(1, 1, 1, 0.85) * lit((a + b) * 0.5)
		for i in n:
			ribbon(a.lerp(b, float(i) / float(n)), a.lerp(b, float(i + 1) / float(n)), minf(1.0, L / float(n) / 160.0), "vein", (int(now * 7.0) + int(id)) % 2, 7.0, lc)
	bat_draw(bat_shut())


## 立在她四周的长鳞，尖都往她那边弯，合起来像一圈瓣：一只连着的海嗣一片，朝着它的方向；挨打先裂，再碎；海嗣还在就从水里重新立起来
func _plates(w, e: Dictionary, now: float, fwd: bool) -> void:
	var id: int = int(e.id)
	if int(e.phase) != 2:
		return
	if not plates.has(id):
		plates[id] = {}
	var P: Dictionary = plates[id]
	if not fwd:
		var per: float = float(e.maxhp) * Bal.v("boss/ishar_web_layer", 0.01)
		var seen_ids := {}
		for L in e.get("web_layers", []):
			var o = L.o
			if not o is Dictionary or o.dead:
				continue
			var k: int = int(o.id)
			if float(L.hp) <= 0.0:
				continue
			seen_ids[k] = true
			var a: float = (o.pos - e.pos).angle()
			if not P.has(k):
				P[k] = {"a": a, "t0": now, "v": 0}
			P[k].a = lerp_angle(float(P[k].a), a, 0.08)
			P[k].v = 2 if float(L.hp) < per * 0.55 else 0
		for k in P.keys():
			if not seen_ids.has(k):
				var p: Vector2 = _plate_at(e, float(P[k].a))
				P.erase(k)
				_throw(p + Vector2(0, -20), 6, p - ft(e), 190.0, 250.0, "scale")
				clod(p + Vector2(0, -24), 7, p - ft(e), 190.0, 220.0, SCALES)
				spray(p, now)
	var order: Array = P.values()
	order.sort_custom(func(x, y): return sin(float(x.a)) < sin(float(y.a)))
	for q in order:
		var p: Vector2 = _plate_at(e, float(q.a))
		var before: bool = sin(float(q.a)) > 0.1 and not (g.ppos.y > p.y - 4.0 and absf(g.ppos.x - p.x) < 60.0)   # 身前的压在她身上；队长站在它前头就不压队长
		if before != fwd:
			continue
		var side: bool = absf(cos(float(q.a))) > 0.72
		var up: float = ease_out((now - float(q.t0)) / 0.3)
		spr("plate", 2 if int(q.v) == 2 else (1 if side else 0), p + Vector2(0, PX * float(int(now * 1.6 + float(q.a) * 3.0) % 2)), FOOT.plate, lit(p), cos(float(q.a)) >= 0.0, false, roundf(30.0 * (1.0 - up)))
	if fwd and P.is_empty():
		plates.erase(id)


static func _plate_at(e: Dictionary, a: float) -> Vector2:
	return ft(e) + Vector2(cos(a) * 132.0, sin(a) * 62.0 + 4.0)


## ==== 预警 ====
func _warns(w, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) == "" or not t.owner is Dictionary or str(t.owner.get("type", "")) != "ishar":
			continue
		var ta: float = float(t.get("tell_after", 0.0))
		if float(t.t) < ta:
			continue
		_warn(w, t.owner, t, clampf((float(t.t) - ta) / maxf(0.01, float(t.dur) - ta), 0.0, 1.0), int(t.cr_sd), now)
	w.tb_flush()


func _warn(w, e: Dictionary, t: Dictionary, k: float, sd: int, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var rem: float = float(t.dur) - float(t.t)
	match str(t.cr_own):
		"spines":   # 她的长身子从这一处水里拱起来，停在头顶上，等着砸下来
			_ring_w(w, p, float(t.r), k, sd)
			w.tb_flush()
			_back_up(p + Vector2(0, 14), k, rem, now, sd % 2 == 0)
		"tide":   # 水先在中间涌起来
			_ring_w(w, p, float(t.r), k, sd)
			for i in 3:
				var f: float = fmod(k * 1.8 + float(i) / 3.0, 1.0)
				var m := PackedVector2Array()
				for z in 8:
					m.append(gp(p, float(t.r) * (0.15 + 0.75 * f), float(i) * 2.1 + 1.5 * float(z) / 7.0))
				rag(w, m, 0.0, 1.0, 4.0, sd + i, [[1.0, Color(sea[4], 0.8 * minf(1.0, (1.0 - f) * 4.0))], [0.4, Color(sea[1], minf(1.0, (1.0 - f) * 4.0))]])
			w.tb_flush()
			_churn(p + Vector2(0, 8), k, now, sd % 2 == 0)
			if k > 0.4:
				for i in 3:
					_churn(gp(p, float(t.r) * 0.55, float(i) * 2.1 + 0.6), (k - 0.4) * 1.1, now, i % 2 == 0)
		"fall":
			_ring_w(w, p, float(t.r), k, sd)
			_draw_in(w, p, float(t.r), k, sd, STARC[0], STARC[1])
		"echo", "call":
			_ring_w(w, p, float(t.r), k, sd)
			_draw_in(w, p, float(t.r), k, sd)
			if str(t.cr_own) == "call" and t.has("ang"):
				_arrows(w, p, a, 90.0, 18.0, k)
		"ray":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_arrows(w, p, a, float(t.len), 16.0, k)
			_gather(w, p + Vector2.from_angle(a) * 30.0, k, sd, 34.0)
		"beam":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			for i in 5:   # 沿路一道道弧往嘴里收
				var f: float = 1.0 - fmod(k * 2.2 + float(i) * 0.2, 1.0)
				_bow(w, p + Vector2.from_angle(a) * (60.0 + 560.0 * f), a, float(t.wid) * 0.8, Color(sea[2], 0.5 * k * minf(1.0, minf(f, 1.0 - f) * 5.0)), 4.0)
			_gather(w, p + Vector2.from_angle(a) * 40.0, k, sd, 60.0)
		"charge":   # 泪里的光一粒粒流过来，越流越急
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), false, HARM, COLD)
			w.tb_flush()
			for i in 7:
				var f: float = fmod(k * k * 1.6 + k * 0.5 + float(i) / 7.0, 1.0)
				mid_at("mote", [1, 2, 0, 2, 1, 3, 2][i], p + Vector2.from_angle(a) * float(t.len) * f + Vector2.from_angle(a).orthogonal() * 5.0 * sin(f * 9.0 + float(i) * 2.0), Color(glow, minf(1.0, minf(f, 1.0 - f) * 8.0)))
		"rush":
			var hurt: bool = float(t.get("dmg", 0.0)) > 0.0
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k if hurt else k * 0.5), true, HARM if hurt else sea[4], COLD if hurt else sea[2])
			_creep(w, p, a, float(t.len), k, sd, 6.0)
			_arrows(w, p, a, float(t.len), float(t.wid) * 0.62, k)
			w.tb_flush()
			_churn(ft(e) + Vector2(0, 6), k, now, sd % 2 == 0)
		"bite":
			_fan(w, t, k, sd)
		"ring":
			_ring_w(w, p, float(t.r), k, sd)
			_draw_in(w, p, float(t.r), k, sd)
			for ga in t.get("gaps", []):   # 缺口朝哪：金 = 往这儿站
				for s in [1.0, -1.0]:
					var a1: float = float(ga) + s * float(t.get("gap_half", 0.2)) * 1.0
					w.tb_quad(gp(p, float(t.r) + 8.0, a1), gp(p, float(t.r) + 8.0, a1 - s * 0.05), gp(p, float(t.r) + 44.0, a1 - s * 0.03), gp(p, float(t.r) + 44.0, a1), Color(GOLD, 0.35 + 0.5 * k))
		"thorns":
			_lane(w, p, a, float(t.len), float(t.wid), k, sd, _fill(k), true, HARM, COLD)
			_creep(w, p, a, float(t.len), k, sd, 5.0)
			var src = t.get("source")
			w.tb_flush()
			_churn((src.pos if src is Dictionary else p) + Vector2(0, 14), k, now, sd % 2 == 0)
			if rem <= 0.1 and not t.has("cr_pre"):   # 骨刺从它脚下一路顶过去，正好结算那一下到头
				t["cr_pre"] = true
				_row(p, a, float(t.len), "thorn", 30.0, now + rem - 0.1, 0.1, 0.5, sd)
	w.tb_flush()


const STARC := [Color8(255, 248, 214), Color8(150, 200, 190)]


## 沿一条路顶出一排
func _row(p: Vector2, a: float, L: float, cell: String, gap: float, t0: float, run: float, stay: float, sd: int) -> void:
	var d := Vector2.from_angle(a)
	var n: int = maxi(2, int(L / gap))
	for i in n:
		var h: int = h2(sd, i + 15)
		var f: float = (float(i) + 0.35 + float(h % 40) / 100.0) / float(n)
		horn(p + d * L * f + d.orthogonal() * (1.0 if i % 2 else -1.0) * (2.0 + float(h / 40 % 6)) + Vector2(0, 6), h % 4, t0 + run * f, stay + 0.1 * f, cell, h / 5 % 2 == 0)


## 光往一个点收
func _gather(w, c: Vector2, k: float, sd: int, r: float) -> void:
	w.tb_flush()
	for i in 6:
		var h: int = h2(sd, i + 70)
		var f: float = fmod(k * (1.6 + float(h % 60) / 60.0) + float(i) / 6.0, 1.0)
		mid_at("mote", 3 - int(f * 2.9), c + Vector2.from_angle(float(h % 628) / 100.0) * r * (1.0 - f), Color(glow, minf(1.0, f * 4.0)))
	if k > 0.45:
		mid_at("mote", 0 if k > 0.75 else 1, c, glow)


## 一道往前拱的弧（声）
func _bow(w, c: Vector2, a: float, hw: float, col: Color, th: float) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var last := Vector2.ZERO
	for z in 7:
		var x: float = float(z) / 3.0 - 1.0
		var p: Vector2 = c + nv * hw * x - d * hw * 0.55 * x * x
		if z > 0:
			var tk: float = th * (1.0 - 0.6 * x * x)
			w.tb_quad(last + d * tk, p + d * tk, p - d * tk * 0.5, last - d * tk * 0.5, col)
		last = p


## 扇形的一口：边连着不断
func _fan(w, t: Dictionary, k: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var hf: float = t.half
	var n: int = maxi(6, int(hf * 2.0 * float(t.r) / 26.0))
	var o := PackedVector2Array()
	for i in n + 1:
		o.append(snap(p + Vector2.from_angle(a + hf * (2.0 * float(i) / float(n) - 1.0)) * float(t.r)))
	for i in n:
		w.tb_quad(p, o[i], o[i + 1], p, _fill(k))
	for i in 3:   # 三道爪痕从她那头划过来
		_creep(w, p, a + hf * (float(i) - 1.0) * 0.55, float(t.r) * 0.94, k, sd + i, 5.0)
	o.append(p)
	rim(w, o, k, HARM, COLD)


## ==== 结算 ====
func _strike(e: Dictionary, dir: Vector2, now: float, px: float) -> void:
	hit_t = now
	kick_id = int(e.id)
	if dir != Vector2.ZERO:
		kick = {"d": dir, "t0": now}
	shake(px)


func _burst(e: Dictionary, t: Dictionary, now: float) -> void:
	var p: Vector2 = t.pos
	var a: float = float(t.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var sd: int = int(t.cr_sd)
	match str(t.cr_own):
		"spines":   # 整个身子砸回水里：两头各炸起一股水，一圈浪推到圈边
			backs.append({"p": p + Vector2(0, 14), "t0": now, "f": sd % 2 == 0})
			for q in [[-46.0, 8.0, 0.0], [48.0, 12.0, 0.03]]:
				spray(p + Vector2(q[0], q[1]), now + float(q[2]))
			for i in 2:
				foam(gp(p, float(t.r) * 0.7, TAU * (float(i) + float(h2(sd, i) % 60) / 100.0) / 2.0), now + 0.05 + 0.02 * float(i), 1.1)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 14.0, "r1": float(t.r) * 1.15, "t0": now, "dur": 0.22, "sd": sd, "red": act == 2, "boom": true})   # 砸下来那一下炸开一团
			hit.light(p, float(t.r) * 2.4, GLARE, 0.35)
			hit.splat(p, float(t.r) * 0.8, now, sd, [sea[5], sea[3], sea[1]], 1.1, 18)
			clod(p, 10, Vector2.ZERO, 250.0, 280.0, SCALES)
			_throw(p + Vector2(0, -14), 4, Vector2.ZERO, 190.0, 260.0, "scale")
			_strike(e, Vector2.ZERO, now, 2.5)
		"tide":
			pools.append({"p": p, "r": float(t.r), "t0": now, "until": now + Bal.v("boss/ishar_zone_linger", 6.0), "sd": sd, "w": t, "e": e, "red": red})
			spray(p + Vector2(0, 8), now)
			for i in 5:
				spray(gp(p, float(t.r) * (0.55 + 0.08 * float(i % 3)), float(i) * 1.26 + 0.4), now + 0.03 * float(i % 3))
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 20.0, "r1": float(t.r), "t0": now, "dur": 0.24, "sd": sd, "red": act == 2})
			hit.light(p, float(t.r) * 2.0, GLARE, 0.3)
			shake(2.0)
		"fall":
			blooms.append([p, now, sd % 2 == 0])
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 8.0, "r1": float(t.r), "t0": now, "dur": 0.18, "sd": sd, "red": act == 2})
			hit.light(p, float(t.r) * 2.6, Color(1.0, 1.0, 0.86), 0.3)
			hit.splat(p, float(t.r) * 1.1, now, sd, [sea[5], sea[3], sea[1]], 1.0, 16)
			clod(p, 5, Vector2.ZERO, 190.0, 220.0, [STARC[0], sea[1]])
			shake(1.2)
		"echo":
			spray(p + Vector2(0, 6), now)
			waves.append({"p": p, "a": 0.0, "half": PI, "r0": 10.0, "r1": float(t.r) * 1.1, "t0": now, "dur": 0.2, "sd": sd, "red": act == 2})
			hit.light(p, float(t.r) * 2.0, GLARE, 0.25)
			clod(p, 6, Vector2.ZERO, 190.0, 200.0, SCALES)
		"ray":
			beams.append({"p": p, "a": a, "L": float(t.len), "wid": float(t.wid), "t0": now, "dur": 0.34, "sd": sd})
			hit.light(p + d * 60.0, 170.0, GLARE, 0.2)
			_strike(e, d, now, 1.6)
		"charge":
			beams.append({"p": p, "a": a, "L": float(t.len), "wid": float(t.wid), "t0": now, "dur": 0.26, "sd": sd})
			spray(p + Vector2(0, 10), now)
			shake(1.2)
		"rush":
			rushes[int(e.id)] = {"t0": now, "last": ft(e), "n": 0, "hurt": float(t.get("dmg", 0.0)) > 0.0, "to": p + d * float(t.len)}
			spray(ft(e), now)
			spray(ft(e) - d * 60.0, now + 0.04)
			clod(ft(e), 12, -d, 260.0, 240.0, [sea[0], sea[1], sea[3]])
			shake(2.0)
		"bite":
			_claw(e, t, now, sd)
		"ring":
			hit.light(p, 260.0, GLARE, 0.35)
			clod(ft(e), 10, Vector2.ZERO, 260.0, 220.0, [sea[0], sea[1], sea[3]])
			_strike(e, Vector2.ZERO, now, 2.0)
		"thorns":
			var L: float = float(t.len)
			for i in int(L / 150.0):
				spray(p + d * (90.0 + 150.0 * float(i)) + Vector2(0, 6), now)
			clod_line(p, p + d * L, 70.0, 130.0, [sea[0], sea[1], sea[3]])
			hit.light(p + d * minf(L, 220.0), 200.0, GLARE, 0.2)
			shake(1.6)


## 一口下去：只留三道爪痕和被撕开的水
func _claw(e: Dictionary, t: Dictionary, now: float, sd: int) -> void:
	var p: Vector2 = t.pos
	var a: float = t.ang
	var hf: float = t.half
	var R: float = t.r
	var s: float = 1.0 if sd % 2 == 0 else -1.0
	rips.append({"p": p, "a": a, "hf": hf, "R": R, "s": s, "t0": now, "sd": sd})
	for i in 2:   # 爪子收势的那一头，水被带得甩出去；三道爪痕本身不拿水花盖住
		spray(p + Vector2.from_angle(a + s * hf * (0.98 + 0.1 * float(i))) * R * (0.62 + 0.3 * float(i)) + Vector2(0, 8), now + 0.08 + 0.03 * float(i))
	waves.append({"p": p, "a": a, "half": hf, "r0": R * 0.25, "r1": R, "t0": now, "dur": 0.2, "sd": sd, "red": act == 2})
	var tip: Vector2 = p + Vector2.from_angle(a) * R * 0.8
	hit.light(p + Vector2.from_angle(a) * R * 0.5, R * 1.3, GLARE, 0.35)
	clod(tip, 14, Vector2.from_angle(a), 270.0, 250.0, [sea[0], sea[1], sea[3]])
	_strike(e, Vector2.from_angle(a), now, 3.0)


## ==== 还在走的那些 ====
## 大群发的声：一圈圈往外推的弧，缺口两边各一道金线
func _rings(w, now: float) -> void:
	for s in g.shocks:
		if str(s.get("src_type", "")) != "ishar":
			continue
		var r: float = s.r
		var al: float = clampf((float(s.maxr) - r) / 60.0, 0.25, 1.0)
		var gh: float = float(s.get("gap_half", 0.0))
		var gaps: Array = (s.gaps as Array).duplicate() if gh > 0.0 else []
		gaps.sort_custom(func(x, y): return fposmod(float(x), TAU) < fposmod(float(y), TAU))
		var segs: Array = []
		for i in gaps.size():
			var a0: float = fposmod(float(gaps[i]), TAU) + gh
			var a1: float = fposmod(float(gaps[(i + 1) % gaps.size()]), TAU) - gh
			while a1 <= a0:
				a1 += TAU
			segs.append([a0, a1])
		if gaps.is_empty():
			segs.append([0.0, TAU])
		w.tb_flush()
		for q in segs:
			_arc_strip(s.pos, r - 34.0, q[0] + 0.03, q[1] - 0.03, 9.0, al * 0.45, now) if r > 80.0 else null
			_arc_strip(s.pos, r + 6.0, q[0], q[1], 17.0, al, now)
			for z in 2:
				var a1: float = float(q[z])
				w.tb_quad(gp(s.pos, r - 18.0, a1), gp(s.pos, r + 22.0, a1), gp(s.pos, r + 22.0, a1) + Vector2(4, 0), gp(s.pos, r - 18.0, a1) + Vector2(4, 0), Color(GOLD, 0.9 * al))
		if not s.has("cr_n"):
			s["cr_n"] = 0
		if int(r / 90.0) > int(s.cr_n):   # 推过去的地方留一点沫
			s.cr_n = int(r / 90.0)
			for i in 4:
				var h: int = h2(int(s.cr_n), i)
				foams.append([gp(s.pos, r - 12.0, float(h % 628) / 100.0), h % 5, now, 0.9, h % 2 == 0, red])


func _dashing(e: Dictionary) -> bool:
	return float(e.get("dash_t", 0.0)) > 0.0 or not (e.get("ishar_dash", {}) as Dictionary).is_empty()


func _going(e: Dictionary) -> Vector2:
	var s: Dictionary = e.get("ishar_dash", {})
	if not s.is_empty() and (s.a as Vector2).distance_to(s.b) > 4.0:
		return (s.b - s.a).normalized()
	var r: Dictionary = rushes.get(int(e.id), {})
	if r.has("to") and (r.to as Vector2).distance_to(e.pos) > 20.0:
		r["v"] = ((r.to as Vector2) - (e.pos as Vector2)).normalized()
	return r.get("v", Vector2.RIGHT)


func _watch(e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if int(e.phase) == 2 and not e.has("cr_born"):   # 变身：人沉下去，水从四面涌过来，它从里头立起来
		e["cr_born"] = float(e.get("transform_started", now))
		var f: Vector2 = ft(e)
		ghosts.append({"p": f, "t0": now, "sink": true})
		swell(f + Vector2(0, 8), now, 0.55)
		for i in 7:
			var a: float = TAU * (float(i) + float(h2(id, i) % 50) / 100.0) / 7.0
			swell(gp(f, 96.0, a), now, 0.3 + 0.03 * float(i % 4))
			spray(gp(f, 74.0 + float(h2(id, i + 9) % 40), a), now + 0.24 + 0.05 * float(i % 4))
		spray(f + Vector2(-30, 12), now + 0.04)
		spray(f + Vector2(34, 10), now + 0.1)
		waves.append({"p": f, "a": 0.0, "half": PI, "r0": 30.0, "r1": 190.0, "t0": now + 0.42, "dur": 0.3, "sd": id})
		hit.light(f, 380.0, GLARE, 0.6)
	if e.has("cr_born") and not e.has("cr_roar") and now > float(e.cr_born) + 0.42:
		e["cr_roar"] = true
		swell(ft(e) + Vector2(0, 14), now, 0.3)
		for i in 6:
			spray(gp(ft(e), 118.0 + float(h2(id, i + 30) % 30), TAU * (float(i) + float(h2(id, i + 20) % 60) / 100.0) / 6.0), now + 0.02 * float(i % 3))
		clod(ft(e), 22, Vector2.ZERO, 330.0, 320.0, [sea[0], sea[1], sea[3]])
		shake(4.0)
	if int(e.get("gates_passed", 0)) != int(e.get("cr_gate", e.get("gates_passed", 0))):   # 过幕：鳞掉一层，四周的水先鼓起来，再一起翻开
		for i in 7:
			var h: int = h2(id, i)
			var q: Vector2 = gp(ft(e), 104.0 + float(h / 50 % 34), TAU * (float(i) + float(h % 50) / 100.0) / 7.0)
			swell(q, now, 0.26 + 0.02 * float(i % 4))
			spray(q, now + 0.24 + 0.02 * float(i % 4))
		_throw(ft(e) + Vector2(0, -51), 20, Vector2.ZERO, 280.0, 360.0, "scale")
		waves.append({"p": ft(e), "a": 0.0, "half": PI, "r0": 20.0, "r1": 200.0, "t0": now, "dur": 0.28, "sd": id + 7, "red": act == 2})
		shake(3.0)
	e["cr_gate"] = int(e.get("gates_passed", 0))
	if not _dashing(e):
		if rushes.has(id) and now - float(rushes[id].t0) > 0.05:
			_land(e, rushes[id], now)
			rushes.erase(id)
	elif not rushes.has(id):
		rushes[id] = {"t0": now, "last": ft(e), "n": 0, "hurt": false}
	body_feel(e, now, _left(e, now), now - hit_t if kick_id == id else INF)
	if rushes.has(id):
		var v: Vector2 = _going(e)
		e["sfx_trail"] = [[e.pos - v * 84.0, 0.2, sea[3]], [e.pos - v * 50.0, 0.34, sea[2]], [e.pos - v * 22.0, 0.48, sea[1]]]
	elif e.has("sfx_trail"):
		e.erase("sfx_trail")


## 离出手还有几秒（压低、发抖）
func _left(e: Dictionary, now: float) -> float:
	var left := INF
	for t in g.warns:
		if not t.done and is_same(t.owner, e) and t.get("lock", true) and str(t.get("cr_own", "")) in ["spines", "tide", "bite", "rush", "ring", "beam", "ray"]:
			left = minf(left, float(t.dur) - float(t.t))
	return left


## 冲到了：砸进水里，浪往四周推开，身上震掉一层鳞
func _land(e: Dictionary, r: Dictionary, now: float) -> void:
	var f: Vector2 = ft(e)
	var id: int = int(e.id) + int(now * 10.0)
	spray(f + Vector2(0, 10), now)
	spray(f + Vector2(-44, 4), now + 0.03)
	spray(f + Vector2(42, 6), now + 0.05)
	waves.append({"p": f, "a": 0.0, "half": PI, "r0": 20.0, "r1": 130.0, "t0": now, "dur": 0.24, "sd": id, "red": act == 2})
	hit.light(f, 260.0, GLARE, 0.35)
	clod(f, 14, _going(e), 260.0, 260.0, [sea[0], sea[1], sea[3]])
	if r.get("hurt", false):
		stars.append([f, now, id, 90.0, 1.2])
		for i in 5:
			var h: int = h2(id, i)
			spray(gp(f, 84.0 + float(h % 34), TAU * (float(i) + float(h / 34 % 50) / 100.0) / 5.0), now + 0.05 + 0.015 * float(i % 4))
		_throw(f + Vector2(0, -36), 9, Vector2.ZERO, 240.0, 300.0, "scale")
	_strike(e, _going(e), now, 3.0 if r.get("hurt", false) else 2.0)


func _rush(w, e: Dictionary, now: float) -> void:
	var id: int = int(e.id)
	if not rushes.has(id):
		return
	var r: Dictionary = rushes[id]
	var v: Vector2 = _going(e)
	var a: float = v.angle()
	var f: Vector2 = ft(e)
	var tip: Vector2 = f + v * 108.0 + Vector2(0, -9)
	var k: float = clampf((now - float(r.t0)) / 0.08, 0.3, 1.0)
	_streaks(w, f - v * 34.0, a, 235.0 * k, 44.0, now, id, 11)
	_prow(w, tip, a, 1.14 * k, now)
	r["tip"] = tip
	var nv: Vector2 = v.orthogonal()
	while f.distance_to(r.last) > 52.0:
		r.last = (r.last as Vector2).move_toward(f, 52.0) if f.distance_to(r.last) < 500.0 else f
		r.n = int(r.n) + 1
		var h: int = h2(id, int(r.n))
		for s in [1.0, -1.0]:
			spray((r.last as Vector2) + nv * s * (39.0 + float((h / (3 if s > 0.0 else 7)) % 19)) + Vector2(0, 5), now + 0.02 * float(h % 3))
		foams.append([(r.last as Vector2) + Vector2(0, 6), h % 5, now, 1.4, h % 2 == 0, red])
		foams.append([(r.last as Vector2) + nv * 30.0, h / 5 % 5, now + 0.05, 1.1, h % 3 == 0, red])


func _edge(w, e: Dictionary, now: float) -> void:
	var r = rushes.get(int(e.id))
	if r is Dictionary and r.has("tip"):
		_tipglint(w, r.tip, _going(e).angle(), 1.0, now)


## ==== 声 ====
## 一道声：外头一层暗青压底，两边是往前赶的弧，中间一条亮芯，一道道弧从嘴里推出去。open = 张开几成
func _voice(w, p: Vector2, a: float, L: float, wid: float, open: float, now: float, sd: int, flash := 0.0) -> void:
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var hw: float = maxf(2.0, wid * open)
	var s0: Vector2 = p + d * 34.0
	var s1: Vector2 = p + d * L
	w.tb_quad(s0 + nv * hw * 0.5, s1 + nv * hw, s1 - nv * hw, s0 - nv * hw * 0.5, Color(TEAL[5], 0.5))
	var j: float = 1.0 + 0.08 * float(int(now * 30.0) % 2)
	w.tb_quad(s0 + nv * hw * 0.34, s1 + nv * hw * 0.58 * j, s1 - nv * hw * 0.58 * j, s0 - nv * hw * 0.34, Color(TEAL[3], 0.72))
	w.tb_quad(s0 + nv * hw * 0.2, s1 + nv * hw * 0.3 * j, s1 - nv * hw * 0.3 * j, s0 - nv * hw * 0.2, Color(TEAL[1] * VOICE, 0.95))
	w.tb_quad(s0 + nv * hw * 0.09, s1 + nv * hw * 0.13, s1 - nv * hw * 0.13, s0 - nv * hw * 0.09, Color(1.2, 1.25, 1.22))
	var gap: float = 58.0 + wid * 0.8
	var n: int = int(L / gap)
	for i in n:
		var x: float = fmod(float(i) * gap + now * 900.0 + float(h2(sd, i) % 24), float(n) * gap) + 40.0
		if x > L - 8.0:
			continue
		var c: Vector2 = p + d * x
		if not seen(c, 60.0):
			continue
		var kk: float = clampf(x / 160.0, 0.45, 1.0)
		_bow(w, c, a, hw * kk * 1.02, Color(TEAL[1] * VOICE, 0.9), 3.0 + wid * 0.07)
		_bow(w, c - d * 12.0, a, hw * kk * 0.9, Color(TEAL[2], 0.6), 3.0)
	if flash > 0.0:
		w.tb_quad(s0 + nv * hw * 0.5, s1 + nv * hw * 0.8, s1 - nv * hw * 0.8, s0 - nv * hw * 0.5, Color(1.2, 1.25, 1.22, 0.75 * flash))
	w.tb_flush()
	mid_at("star", int(now * 12.0) % 2, s0, Color(glow, minf(1.0, open * 1.4)))


func _beams(w, now: float) -> void:
	beams = beams.filter(func(q): return now - float(q.t0) < float(q.dur))
	for q in beams:
		var u: float = now - float(q.t0)
		var hold: float = float(q.dur) - 0.2
		var open: float = clampf(0.35 + u / 0.05, 0.35, 1.0) if u < hold else pow(1.0 - (u - hold) / 0.2, 1.3)
		_voice(w, q.p, q.a, q.L, q.wid, open, now, q.sd, clampf(1.0 - u / 0.07, 0.0, 1.0))


## 追着扫的那道：她嘴里一直出声；收的时候变细再断
func _sweeps(w, e: Dictionary, now: float) -> void:
	for key in ["ishar_sweep", "ishar_sweep2"]:
		var s: Dictionary = e.get(key, {})
		var id: String = key + str(e.id)
		if s.is_empty():
			if sweeps.has(id):
				var o: Dictionary = sweeps[id]
				beams.append({"p": o.p, "a": o.a, "L": o.L, "wid": o.wid, "t0": now - 0.01, "dur": 0.21, "sd": 3})
				sweeps.erase(id)
			continue
		var u: float = now - float(s.t0)
		if not sweeps.has(id):   # 开口那一下
			hit.light(s.pos + Vector2.from_angle(float(s.ang)) * 90.0, 260.0, GLARE, 0.3)
			_strike(e, Vector2.from_angle(float(s.ang)), now, 2.5)
		sweeps[id] = {"p": s.pos, "a": float(s.ang), "L": float(s.len), "wid": float(s.wid)}
		_voice(w, s.pos, float(s.ang), float(s.len), float(s.wid), clampf(0.3 + u / 0.08, 0.3, 1.0) * (1.0 + 0.04 * sin(now * 31.0)), now, 7, clampf(1.0 - u / 0.1, 0.0, 1.0))
		if int(now * 16.0) != int((now - g.get_process_delta_time()) * 16.0):   # 扫过的地上溅水
			var h: int = h2(int(now * 16.0), 9)
			var q: Vector2 = s.pos + Vector2.from_angle(float(s.ang)) * (90.0 + float(h % 420))
			if seen(q, 20.0):
				spray(q + Vector2(0, 6), now)
				foams.append([q, h % 5, now, 0.9, h % 2 == 0, red])


## 唱着的时候：海嗣的光顺着水脉流进她嘴里
func _mouth(w, e: Dictionary, now: float) -> void:
	if (e.get("ishar_sweep", {}) as Dictionary).is_empty() and now > float(e.get("skad_call", -1.0)):
		return
	w.tb_flush()
	var n := 0
	for sl in e.get("web", []):
		var o = sl.get("o")
		if not o is Dictionary or o.dead or n >= 6:
			continue
		n += 1
		for i in 3:
			var f: float = fmod(now * 1.5 + float(i) / 3.0 + float(int(o.id) % 7) / 7.0, 1.0)
			mid_at("mote", 1 + i % 3, (o.pos as Vector2).lerp(e.pos + Vector2(0, -29), f) + Vector2(0, -26.0 * sin(f * PI)), Color(glow, minf(1.0, minf(f, 1.0 - f) * 6.0)))


## ==== 光 ====
## 正在落下来的泪
func _falling(w, now: float) -> void:
	for t in g.warns:
		if t.done or str(t.get("cr_own", "")) != "fall":
			continue
		var rem: float = float(t.dur) - float(t.t)
		if rem > 0.42 or not seen(t.pos, 500.0):
			continue
		var f: float = rem / 0.42
		var s: float = 1.0 if int(t.cr_sd) % 2 else -1.0
		var p: Vector2 = t.pos + Vector2(s * 110.0 * f, -520.0 * f)
		var d: Vector2 = Vector2(-s * 110.0, 520.0).normalized()
		var nv := d.orthogonal()
		w.tb_quad(p + nv * 6.0, p - nv * 6.0, p - d * 60.0 - nv * 2.0, p - d * 60.0 + nv * 2.0, Color(STARC[0] * 1.1, 0.8))
		w.tb_quad(p - d * 60.0 + nv * 2.0, p - d * 60.0 - nv * 2.0, p - d * 150.0, p - d * 150.0, Color(TEAL[2], 0.6))
		w.tb_flush()
		mid_at("star", int(now * 14.0) % 2, p, Color(glow, minf(1.0, (0.42 - rem) * 12.0)))


## 抚愈、充能：一串光从一头流到另一头（g.fx 的 skad_link，脚本写）
func _flow(w, es: Array, now: float) -> void:
	w.tb_flush()
	for f in g.fx:
		if f.kind != "skad_link" or f.life <= 0.0:
			continue
		var u: float = 1.0 - f.life / f.max
		var a: Vector2 = f.a
		var b: Vector2 = f.b
		var up: float = float(f.get("up", 40.0))
		var nv: Vector2 = (b - a).normalized().orthogonal()
		for i in 9:   # 间隔、偏多少、大小都不一样，前头大后头碎，不是一串等距的珠子
			var h: int = h2(int(a.x) + int(b.y), i)
			var x: float = clampf(u * 1.5 - 0.5 * pow(float(i) / 9.0, 1.4) - float(h % 20) * 0.002, 0.0, 1.0)
			if x <= 0.0 or x >= 1.0:
				continue
			mid_at("mote", 0 if i == 0 else 1 + h / 20 % 3, a.lerp(b, x) + nv * (float(h / 60 % 15) - 7.0) * minf(1.0, float(i)) + Vector2(0, -up * 4.0 * x * (1.0 - x)), Color(glow, 1.0 - float(i) * 0.08) * (f.get("tint", Color.WHITE) as Color))
	for e in es:
		if int(e.phase) != 1:
			continue
		for o in g.ishar.tears(e):   # 没净化的泪一直往她那儿送光
			if o.dead or o.get("purified", false):
				continue
			for i in 5:
				var h: int = h2(int(o.id), i)
				var x: float = fmod(now * (0.36 + 0.05 * float(h % 4)) + float(h / 4 % 100) / 100.0, 1.0)
				mid_at("mote", 1 + h / 400 % 3, (o.pos + Vector2(0, -26)).lerp(e.pos + Vector2(0, -34), x) + Vector2(float(h / 1200 % 17) - 8.0, -40.0 * x * (1.0 - x)), Color(glow, minf(1.0, minf(x, 1.0 - x) * 6.0)))


## 她还是人的时候的影子：变身时沉进水里；抚愈和重生的时候在它身上唱
## 人形那段：抗争之泪是白金的星芒，悬在它那圈金边上头，一沉一浮；还没唤醒时暗着，队长站进去才亮起来
func _tears(e: Dictionary, now: float) -> void:
	if int(e.phase) == 2:
		return
	for o in g.enemies:
		if str(o.type) != "tear" or o.dead or not is_same(o.get("owner"), e) or not seen(o.pos, 60.0):
			continue
		var h: int = h2(int(o.id), 3)
		var want: float = 1.0 if o.get("purified", false) or g.ishar.tear_blocked(o) else 0.0
		var lit: float = move_toward(float(o.get("cr_lit", 0.0)), want, g.get_process_delta_time() * 3.0)
		o["cr_lit"] = lit
		var up: float = smoothstep(0.0, 1.0, clampf((now - float(o.get("cr_t0", now))) / 0.5, 0.0, 1.0))
		if not o.has("cr_t0"):
			o["cr_t0"] = now
		var p: Vector2 = o.pos + Vector2(0, -8.0 - 20.0 * up - 3.0 * sin(now * 1.7 + float(h % 60) / 10.0))
		mid_at("star", (int(now * 3.0) + h) % 2, p, Color(0.62, 0.7, 0.76).lerp(Color(1.12, 1.1, 1.02), lit))
		for i in 3:   # 绕着它飘的光屑
			var t: float = fposmod(now * (0.35 + 0.1 * float(i)) + float(h2(h, i) % 100) / 100.0, 1.0)
			mid_at("mote", 1 + i, p + Vector2((float(h2(h, i + 5) % 44) - 22.0), 16.0 - 46.0 * t), Color(1, 1, 1, sin(t * PI) * (0.45 + 0.55 * lit)))


func _wash(now: float) -> void:
	wash = wash.filter(func(q): return now - float(q[1]) < (0.3 if int(q[3]) < 0 else 1.2))
	for q in wash:
		var u: float = now - float(q[1])
		if u < 0.0 or not seen(q[0], 80.0):
			continue
		if int(q[3]) < 0:
			spr("spray" + red, mini(3, int(u / 0.07)), q[0], WFOOT.spray, lit(q[0]), q[2])
		else:
			mid_at("foam" + red, q[3], q[0], Color(lit(q[0]), ceilf(clampf(minf(u / 0.12, (1.2 - u) / 0.4), 0.0, 1.0) * 4.0) / 4.0), q[2])


func _spirits(es: Array, now: float) -> void:
	ghosts = ghosts.filter(func(q): return now - float(q.t0) < 0.34)
	for q in ghosts:
		var k: float = clampf((now - float(q.t0)) / 0.34, 0.0, 1.0)
		_maid(q.p, 0.95, k * k, now, Color.WHITE)
	for e in es:
		var s = e.get("skad_ghost")
		if not s is Array:
			continue
		var u: float = now - float(s[0])
		var left: float = float(s[1]) - now
		if left <= -0.35 or u < 0.0 or e.get("dead", false):
			e.erase("skad_ghost")
			continue
		var al: float = clampf(minf(u / 0.45, (left + 0.35) / 0.35), 0.0, 1.0)
		_maid(ft(e) + Vector2(0, -82.0 - 24.0 * ease_out(u / 0.7) + 3.0 * sin(now * 1.7)), 0.62 * al, 0.0, now, Color(0.75, 1.15, 1.12))


func _maid(p: Vector2, al: float, cut: float, now: float, col: Color) -> void:
	var t: Texture2D = g.tex.get("e_skad")
	if t == null:
		return
	var n: int = A.enemy_frames("e_skad", 10)
	var fw: float = float(t.get_width()) / float(n)
	var fh: float = t.get_height()
	var hh: float = floorf(fh * (1.0 - cut) * 0.5) * 2.0
	var sc: float = PX / A.hires_of(t)
	var fr: int = int(now * A.enemy_loop_fps("e_skad", 5.0)) % n
	g.wcv.draw_texture_rect_region(t, Rect2(snap(p - Vector2(fw * 0.5, hh) * sc), Vector2(fw, hh) * sc), Rect2(fw * float(fr), 0, fw, hh), Color(col, al))


## 倒下：四面的水一起塌下去，鳞散一地
func _gone(e: Dictionary, now: float) -> void:
	if not e.get("dead", false) or int(e.get("phase", 1)) != 2:
		return
	if not tide.is_empty() and not tide.has("off"):
		tide["off"] = now
	if act == 2 and tide.is_empty():
		tide = {"c": e.pos, "R": 9999.0, "off": now}
	if act == 2:
		tide["dead"] = true
	var f: Vector2 = ft(e)
	_throw(f + Vector2(0, -59), 18, Vector2.ZERO, 280.0, 360.0, "scale")
	clod(f + Vector2(0, -40), 20, Vector2.ZERO, 300.0, 320.0, SCALES)
	for i in 6:
		spray(gp(f, 90.0, TAU * (float(i) + 0.3) / 6.0), now + 0.05 * float(i % 3))
	waves.append({"p": f, "a": 0.0, "half": PI, "r0": 20.0, "r1": 220.0, "t0": now, "dur": 0.4, "sd": int(e.id), "red": act == 2})
	for q in g.fx:   # 倒下的帧条播完躺一下，再慢慢沉进水里，不碎也不当场消失
		if str(q.get("name", "")) == "e_skad_t_death" and not q.has("sink"):
			var lie: float = float(q.max) + 0.5
			q["sink"] = [lie, 2.0, 11.0, 74.0]
			q.max = lie + 2.0
			q.life = float(q.life) + 2.5
			q.erase("shatter")
			for i in 9:   # 沉的时候沿着水面一处一处冒水，左右不一样早；身前的压在它身上，身后的从它背后翻起来
				var h: int = h2(int(e.id), i + 40)
				var at: Vector2 = f + Vector2((float(i) - 4.0) * 34.0 + float(h % 17) - 8.0, 14.0 + float(h / 17 % 7))
				if i % 3 == 1:
					spray(at + Vector2(0, -34), now + lie + 0.15 + 0.17 * float((i * 4) % 9))
				else:
					wash.append([at, now + lie + 0.05 + 0.2 * float((i * 4) % 9), h % 2 == 0, -1])
				wash.append([at + Vector2(float(h / 200 % 21) - 10.0, 2.0), now + lie + 0.1 + 0.19 * float((i * 5) % 9), h / 5 % 2 == 0, h % 5])
				foams.append([f + Vector2((float(i) - 4.0) * 25.0 + float(h / 200 % 11), 6.0 + float(h / 13 % 17)), h % 5, now + lie + 0.3 + 0.2 * float((i * 5) % 9), 1.3, h % 2 == 0, red])
	shake(4.0)

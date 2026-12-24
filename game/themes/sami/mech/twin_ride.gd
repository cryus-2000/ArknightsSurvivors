extends RefCounted
## 双王决胜换形态里没人骑着的那几下（docs/448 §10.10，旋钮 boss/twin_form，缺省 0）：一位倒下，剩下那位举兵器把坐骑叫来——
## 哈兰的黑鳞甲红毛马从一溜黑烟里跑出来，路加的狮子从扬起的沙里跑出来，跑到跟前主人翻身上去；主人倒下以后它自己跑开，散进烟 / 沙里。
## 依据是两位的官方图：可汗骑马冲锋，路加骑狮。帧条由 tools/sami_mount_gen.py 出（<本体>_ride_steed）；骑着的整套是本体帧条，由 twin.gd 换。
## 骑上去以后冲出去那一下身边带起来的也在这里（12-23 用户「冲锋的那种冲刺感要做出来」）：哈兰身前一道破风、蹄后一溜沙、身后留影，到头前蹄推起一堆沙、轻震一下；
## 狮子扑出去：判定一结算位置就到落点了，画面上再用 FLY 秒飞过去，沿路留两道影子，落地扬沙、轻震。
## 只画，不碰判定，也不抽随机数。twin_canon（烟、沙都借它的）每次当参数传进来，不存：两边互相存着会成环，退出时漏资源。

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")

const Art = preload("res://scripts/art.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const PX := 2.0
const RUN := 620.0         # 从多远外跑来
const IN_T := 0.95         # 跑多久到跟前
const EASE := 1.35         # 先快后慢
const OFF_T := 0.95        # 主人倒下后跑多久散掉
const OFF_V := 620.0       # 跑开的全速
const OFF_UP := 0.3        # 多久跑到全速
const STEP := {"khan": 42.0, "lion": 32.0}     # 帧条一格迈多远：按跑过的路换格，不滑步
const PUFF := 74.0         # 每跑多远扬一团
const SHADOW := 5.4        # 坐骑的影子有几个干员大：四条腿跨 120，本体那团影子只有 58 宽
const WG_FR := Vector2(146, 114)      # 可汗的破风（fx/twin/khan_wedge.png，tools/sami_cavalry_gen.py 的 bow）：一格多大
const WG_O := [Vector2(73, 137), Vector2(70, 126), Vector2(67, 109), Vector2(51, 98), Vector2(50, 102), Vector2(47, 107), Vector2(67, 93), Vector2(66, 76), Vector2(70, 62)]   # 每个朝向的原点（脚下）在格里哪儿
const STAMP := 170.0       # 哈兰每冲这么远身后留一道影子（身长三百，再密就叠成一团）
const STAMP_T := 0.17      # 影子留多久：前一半深、后一半浅
const DUST_STEP := 40.0    # 每冲这么远蹄后起一绺沙
const REIN_IN := [[52.0, 15.0, 34.0, 0.03], [72.0, -9.0, 66.0, 0.06], [100.0, 10.0, 48.0, 0.09], [128.0, -2.0, 30.0, 0.13]]   # 刹住：前蹄推起来往前滚的沙，从停下的地方量 [离脚下多远（顺着冲的方向）, 偏多少, 滚多远, 晚多久]
const LAND := [[74.0, -9.0, 58.0, 0.0], [48.0, 13.0, 42.0, 0.03], [-54.0, 6.0, -34.0, 0.05]]                               # 狮子落地
const FLY := 0.12          # 狮子扑过去在画面上飞多久
const HOP := [0.1, 0.52]   # 飞到几成时留一道影子
const DARK := Color(0.09, 0.08, 0.1)
const GREY := Color(0.34, 0.33, 0.36)
const PALE := Color(0.48, 0.48, 0.51)

var g
var coming := {}           # {who, foot 停在哪（脚下）, s 朝哪边跑（1 右 / −1 左）, t1 哪一刻到, n 已经扬了几团}
var going := {}            # {who, foot, s, t0, n}
var rush := {}             # 哈兰这一冲 {e, p 起点脚下, off 脚下离本体, a 方向, v 全速, run 不减速冲多远, br 刹多远, t0, n 留了几道影, stop 刹了没有}
var stamps: Array = []     # 留在身后的影子 [脚下, 出生 t, 灭的 t, 帧条, 第几帧, 朝左]
var land := {}             # 狮子这一扑 {e, t 几时落地, d 从起点到落点}
var kicks: Array = []      # 蹬出去、身后炸开的一蓬沙 [从哪儿, 朝哪边冲, 出生 t, 炸多远（1 = 一百来像素）]
var wedge: Texture2D


func _init(game) -> void:
	g = game


func busy() -> bool:
	return not going.is_empty()


static func strip(who: String) -> String:
	return "e_sami_%s_ride_steed" % who


## 把坐骑叫来：t1 那一刻跑到 foot
func call_in(who: String, foot: Vector2, s: float, t1: float) -> void:
	coming = {"who": who, "foot": foot, "s": s, "t1": t1, "n": 0}


## 主人倒下：坐骑带着空鞍往前跑开
func bolt(who: String, foot: Vector2, s: float) -> void:
	coming = {}
	going = {"who": who, "foot": foot, "s": s, "t0": g.t, "n": 0}


## 哈兰骑着冲出去（结算那一刻）：全速 v 冲 run 远，再用 br 远刹住
func charge(canon, e: Dictionary, foot: Vector2, a: float, v: float, run: float, br: float) -> void:
	rush = {"e": e, "p": foot, "off": foot - (e.pos as Vector2), "a": a, "v": v, "run": run, "br": br, "t0": g.t, "n": 0, "stop": false}
	var d := Vector2.from_angle(a)
	kicks.append([foot - d * lerpf(10.0, 60.0, absf(d.x)), d, g.t, 1.0])


## 狮子扑出去：脚下从 a 到 b，本体已经在 b 了。画面上从 a 飞过来，借的是「后坐」那套只挪画面的偏移（data.enemy_offset，rc_*；Boss 挨打不用它）
func leap(canon, e: Dictionary, a: Vector2, b: Vector2) -> void:
	var d: Vector2 = b - a
	if d.length() < 60.0 or g.world.rc_px <= 0.0:
		return
	e.erase("rc_e")
	e["rc_dir"] = -d.normalized()
	e["rc_at"] = g.t
	e["rc_t"] = FLY
	e["rc_k"] = d.length() / g.world.rc_px
	for h in HOP:
		var t0: float = g.t + FLY * float(h)
		stamps.append([a + d * float(h), t0, t0 + STAMP_T, str(e.tex) + "_blink_in", 0, d.x < 0.0])
	kicks.append([a - d.normalized() * lerpf(6.0, 34.0, absf(d.normalized().x)), d.normalized(), g.t, 0.5])
	_throw(canon, LAND, b, d.normalized(), "sand", FLY)
	land = {"e": e, "t": g.t + FLY, "d": d}
	e["no_shadow"] = true   # 公共那片小影子已经在落点了，飞着的时候先不画（world._draw_shadows）
	g.set_meta("no_shadow_on", true)


## 一堆烟沙，顺着 d 摆开、滚出去。竖着冲时前后缩短（身子是侧面，四只蹄子横着排开）
func _throw(canon, at: Array, p: Vector2, d: Vector2, cell: String, wait := 0.0) -> void:
	var k: float = lerpf(0.4, 1.0, absf(d.x))
	for z in at:
		canon.roll(cell, p + d * float(z[0]) * k + d.orthogonal() * float(z[1]) * lerpf(3.0, 1.0, absf(d.x)), d * float(z[2]) * signf(float(z[0])), float(z[3]) + wait)


## 单位下面那一遍。canon = twin_canon（借它滚烟沙），fx = mech_fx（借它的沙尘）
func ground(canon, fx, w, now: float) -> void:
	for b in g.bosses:   # 骑着的那位：四条腿底下再铺一片影子
		if not b.dead and str(b.get("tex", "")).ends_with("_ride"):
			var at: Vector2 = b.pos + Vector2(0, float(b.r) * 0.8)
			if not land.is_empty() and is_same(land.e, b):   # 扑在半路：影子跟着身子走
				at -= (land.d as Vector2) * clampf((float(land.t) - now) / FLY, 0.0, 1.0)
			g.vfx.shadow(at, SHADOW)
	if fx.cav_tx == null and not (rush.is_empty() and kicks.is_empty()):
		fx.cav_tx = load(fx.FX_DIR + "twin/cavalry.png")
	if not kicks.is_empty():
		_kick(fx, now)
	if not rush.is_empty():
		_rush(canon, fx, now)
	if not stamps.is_empty():
		_stamps(w, now)
	settle(now)
	if not coming.is_empty():
		var q := coming
		var left: float = float(q.t1) - now
		if left <= 0.0 or left > IN_T + 3.0:
			if left <= 0.0:   # 到跟前收住：前蹄推起一堆
				for z in [[34.0, -5.0, 40.0, 0.0], [20.0, 9.0, 26.0, 0.04], [-30.0, 2.0, -18.0, 0.08]]:
					_puff(canon, q, q.foot + Vector2(float(z[0]) * float(q.s), float(z[1])), float(z[2]), float(z[3]))
			coming = {}
		elif left < IN_T:
			var u: float = 1.0 - left / IN_T
			var d: float = RUN * (1.0 - pow(1.0 - u, EASE))
			_steed(canon, w, q, d - RUN, d, IN_T - left)
	if not going.is_empty():
		var t: float = now - float(going.t0)
		if t >= OFF_T or t < 0.0:
			going = {}
		else:
			var d2: float = OFF_V * (t * t / (2.0 * OFF_UP) if t < OFF_UP else t - OFF_UP * 0.5)
			_steed(canon, w, going, d2, d2, INF, OFF_T - t)


## 狮子落地那一刻：轻震一下，脚下的影子还给公共画法
func settle(now: float) -> void:
	if land.is_empty() or (now < float(land.t) and now > float(land.t) - 1.0):   # 重开一局时间倒回去了，也当落完
		return
	if absf(now - float(land.t)) < 0.1:
		g.world.kick(land.d, 3, 0.12)
	land.e.erase("no_shadow")
	land = {}


## 冲到 s 远是冲出去后多久（前面匀速，最后 br 远匀减速）
func _rush_at(s: float) -> float:
	var x: float = maxf(0.0, s - float(rush.run)) / float(rush.br)
	return (minf(s, float(rush.run)) + 2.0 * float(rush.br) * (1.0 - sqrt(maxf(0.0, 1.0 - x)))) / float(rush.v)


func _rush(canon, fx, now: float) -> void:
	var q := rush
	var e: Dictionary = q.e
	var t: float = now - float(q.t0)
	var v: float = q.v
	var ln: float = float(q.run) + float(q.br)
	var t1: float = float(q.run) / v             # 开始刹
	var t2: float = _rush_at(ln)                 # 停住
	if t < 0.0 or t > t2 + float(fx.CAV_DUST[3]) or e.dead or not str(e.tex).ends_with("_ride"):
		rush = {}
		return
	if wedge == null:
		wedge = load(fx.FX_DIR + "twin/khan_wedge.png")
	var d := Vector2.from_angle(float(q.a))
	var o: Vector2 = d.orthogonal()
	var side: float = absf(d.x)                  # 1 横着冲，0 竖着冲（身子始终是侧面：竖着冲时四只蹄子横着排开）
	# 影子：冲过的地方留在原地，身子跑开以后才露出来
	while float(q.n) * STAMP <= float(q.run) and _rush_at(float(q.n) * STAMP) <= t:
		var s: float = float(q.n) * STAMP
		var t0: float = float(q.t0) + _rush_at(s)
		stamps.append([(q.p as Vector2) + d * s, t0, t0 + STAMP_T, str(e.tex) + "_charge_end", 2 + int(s / v / 0.05) % 8, d.x < 0.0])
		q.n = int(q.n) + 1
	# 蹄后的沙：按路程一绺一绺起，左右错开，留在原地慢慢往后飘
	for n in range(maxi(0, ceili(v * (t - float(fx.CAV_DUST[3])) / DUST_STEP)), floori(ln / DUST_STEP) + 1):
		var s: float = DUST_STEP * float(n)
		var age: float = t - _rush_at(s)
		if age < 0.0:
			break
		var h: int = absi(hash(Vector2i(n, int(q.p.x))))
		var lane: float = (1.0 if n % 2 == 0 else -1.0) * lerpf(52.0, 7.0, side) + float(h % 7) - 3.0
		fx._cav_puff(g.wcv, (q.p as Vector2) + d * (s - lerpf(14.0, 82.0, side) - 80.0 * age + float((h >> 5) % 17) - 8.0) + o * lane - Vector2(0, 3.0 + 40.0 * age), d, age, fx.cav_mix(n + 7))
	if t >= t1 and not q.stop:
		q.stop = true
		_throw(canon, REIN_IN, (q.p as Vector2) + d * ln, d, "sand")
		g.world.kick(d, 3, 0.12)
	# 破风：刚成形一帧，冲着时三帧轮换，一刹就收回刚成形那一帧再没
	if t < t1 + 0.02:
		var rw: Vector2i = fx._cav_row(float(q.a))
		var wf: int = 0 if t < 0.035 or t >= t1 else 1 + int(now * 24.0) % 3
		FD.blit(g.wcv, wedge, Rect2(WG_FR * Vector2(wf, rw.x), WG_FR), fx._snap((e.pos as Vector2) + q.off), WG_FR * PX, (WG_O[rw.x] as Vector2) / WG_FR, rw.y == 1, Color.WHITE)


## 蹬出去那一下，身后炸开一蓬
func _kick(fx, now: float) -> void:
	var keep: Array = []
	for k in kicks:
		var t: float = now - float(k[2])
		if t < 0.0 or t >= float(fx.CAV_DUST[3]):
			continue
		keep.append(k)
		for n in 5:
			var b: Vector2 = (-(k[1] as Vector2)).rotated((float(n) - 2.0) * 0.34 + 0.09 * float(n % 2))
			fx._cav_puff(g.wcv, (k[0] as Vector2) + b * float(k[3]) * (16.0 + (80.0 + 13.0 * float(n * 2 % 5)) * (1.0 - exp(-t * 11.0))), b, maxf(0.0, t - 0.014 * float(n % 3)), n + 5)
	kicks = keep


func _stamps(w, now: float) -> void:
	var keep: Array = []
	for q in stamps:
		var u: float = (now - float(q[1])) / (float(q[2]) - float(q[1]))
		if u >= 1.0 or float(q[1]) > now + 1.0:   # 后半句：重开一局，上一局留下的
			continue
		keep.append(q)
		if u < 0.0:
			continue
		var nm: String = q[3]
		if w._lazy_tex(nm) == null or g.tex.get(nm + "_white") == null:
			continue
		var m: Color = (GREY if u < 0.5 else PALE) * Look.actor_mod(g, q[0]) * Look.enemy_k()
		g.vfx.spr(nm + "_white", Art.enemy_frames(nm, 8), int(q[4]), q[0], PX / Art.hires_of(g.tex[nm]) * Art.enemy_pixel_scale(nm), q[5], m, Art.enemy_pixel_anchor(nm, Vector2(0.5, 1.0)))
	stamps = keep


## 一匹：x = 离 foot 多远（顺着跑的方向），d = 跑过多少路（换格），age = 出来多久，rest = 还有多久散掉
func _steed(canon, w, q: Dictionary, x: float, d: float, age: float, rest := INF) -> void:
	var nm: String = strip(q.who)
	if w._lazy_tex(nm) == null:
		return
	var p: Vector2 = q.foot + Vector2(x * float(q.s), 0.0)
	while float(q.n) * PUFF <= d and q.n < 24:   # 蹄子后面一团接一团，有大有小、左右错开
		var i: int = q.n
		q.n = i + 1
		if i % 4 == 3:
			continue   # 隔几步空一下，不连成一条
		_puff(canon, q, p + Vector2(-(28.0 + 9.0 * float(i % 3)) * float(q.s), [-4.0, 7.0, 2.0][i % 3]), -(20.0 + 13.0 * float(i * 2 % 3)), 0.0)
	var m: Color = Look.actor_mod(g, p) * Look.enemy_k()
	var flat := Color.TRANSPARENT
	if age < 0.14:       # 先是烟里的一道影子
		flat = GREY if age < 0.06 else DARK
	elif rest < 0.2:     # 散回去
		flat = DARK if rest > 0.1 else GREY
	g.vfx.shadow(p + Vector2(0, -6.0), SHADOW, 1.0 if flat.a <= 0.0 else 0.5)
	var solid: bool = flat.a > 0.0 and g.tex.get(nm + "_white") != null
	var fr: int = Art.enemy_frames(nm, 8)
	g.vfx.spr(nm + "_white" if solid else nm, fr, int(d / float(STEP[q.who])) % fr, p, PX / Art.hires_of(g.tex[nm]) * Art.enemy_pixel_scale(nm), float(q.s) < 0.0,
		flat * m if solid else w._rimc(m), Art.enemy_pixel_anchor(nm, Vector2(0.5, 1.0)))


func _puff(canon, q: Dictionary, p: Vector2, vx: float, delay: float) -> void:
	canon.roll("smoke" if q.who == "khan" else "sand", p, Vector2(vx * float(q.s), 0.0), delay)

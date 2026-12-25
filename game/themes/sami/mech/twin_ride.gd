extends RefCounted
## 双王决胜换形态里没人骑着的那几下（docs/448 §10.10，旋钮 boss/twin_form，缺省 0）：一位倒下，剩下那位举兵器把坐骑叫来——
## 哈兰的黑鳞甲红毛马从一溜黑烟里跑出来，路加的狮子从扬起的沙里跑出来，跑到跟前主人翻身上去；主人倒下以后它自己跑开，散进烟 / 沙里。
## 依据是两位的官方图：可汗骑马冲锋，路加骑狮。帧条由 tools/sami_mount_gen.py 出（<本体>_ride_steed）；骑着的整套是本体帧条，由 twin.gd 换。
## 骑上去以后冲出去那一下身边带起来的也在这里（12-23 用户「冲锋的那种冲刺感要做出来」）：哈兰身前一道破风、蹄后一溜沙、身后留影，到头前蹄推起一堆沙、轻震一下；
## 狮子扑出去：判定一结算位置就到落点了，画面上再用 FLY 秒飞过去，沿路留两道影子，落地扬沙、轻震。
## 走着时也一样：对决就位、步行的瞬身位置是一下子跳过去的，对决相撞是结算以后才跳到场心的，画面上都把这一段跑出来（walks，跟旋钮 boss/twin_canon 走）。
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
const SHADOW := 5.4        # 坐骑的影子有几个干员大：四条腿跨 120，本体那团影子只有 58 宽
const WG_FR := Vector2(146, 114)      # 可汗的破风（fx/twin/khan_wedge.png，tools/sami_cavalry_gen.py 的 bow）：一格多大
const WG_O := [Vector2(73, 137), Vector2(70, 126), Vector2(67, 109), Vector2(51, 98), Vector2(50, 102), Vector2(47, 107), Vector2(67, 93), Vector2(66, 76), Vector2(70, 62)]   # 每个朝向的原点（脚下）在格里哪儿
const STAMP := 170.0       # 哈兰每冲这么远身后留一道影子（身长三百，再密就叠成一团）
const STAMP_T := 0.17      # 影子留多久：前一半深、后一半浅
const DUST_STEP := 58.0    # 每冲这么远蹄后起一绺沙
const REIN_IN := [[52.0, 15.0, 34.0, 0.03], [72.0, -9.0, 66.0, 0.06], [100.0, 10.0, 48.0, 0.09], [128.0, -2.0, 30.0, 0.13]]   # 刹住：前蹄推起来往前滚的沙，从停下的地方量 [离脚下多远（顺着冲的方向）, 偏多少, 滚多远, 晚多久]
const LAND := [[74.0, -9.0, 58.0, 0.0], [48.0, 13.0, 42.0, 0.03], [-54.0, 6.0, -34.0, 0.05]]                               # 狮子落地
const FLY := 0.12          # 狮子扑过去在画面上飞多久
const HOP := [0.1, 0.52]   # 飞到几成时留一道影子
const GO_V := 2400.0       # 对决就位画面上跑多快；再近再远也夹在 GO_T 里
const GO_T := [0.14, 0.22]
const GO_GAP := 120.0      # 跑动时每隔这么远留一道影子（身宽约 110）
const GO_ROLL := [[0.0, -9.0, -46.0], [0.05, 11.0, -26.0], [0.45, -7.0, 34.0]]   # 就位沿路的烟沙：[走到几成, 偏左右, 顺着走的方向滚多远]
const STOP := [[30.0, -4.0, 36.0, 0.0], [16.0, 10.0, 24.0, 0.04]]                # 站定时脚前推起来的（同 LAND 的写法）
const MEET_T := 0.26       # 对冲：预警还剩这么久起跑，结算那一刻正好撞上
const COIL_T := 0.07       # 其中先往后坐多久
const COIL := 14.0         # 往后坐多远
const MEET_UP := 1.9       # 越冲越快
const APART := 18.0        # 撞上时离交汇点多远：兵器交在当中
const BACK_T := 0.14       # 撞完弹回去（真实位置各退 30）；预警被撤掉时退回原地也用它
const MEET_ROLL := [[0.02, -6.0, -58.0], [0.06, 13.0, -40.0], [0.3, -13.0, -34.0], [0.56, 9.0, -46.0], [0.6, -10.0, -26.0], [0.82, 4.0, -30.0]]   # 对冲沿路往后甩的烟沙
const DARK := Color(0.09, 0.08, 0.1)
const GREY := Color(0.34, 0.33, 0.36)
const PALE := Color(0.48, 0.48, 0.51)

var g
var coming := {}           # {who, foot 停在哪（脚下）, s 朝哪边跑（1 右 / −1 左）, t1 哪一刻到, n 已经扬了几绺}
var going := {}            # {who, foot, s, t0, n}
var rush := {}             # 哈兰这一冲 {e, p 起点脚下, off 脚下离本体, a 方向, v 全速, run 不减速冲多远, br 刹多远, t0, n 留了几道影, stop 刹了没有}
var stamps: Array = []     # 留在身后的影子 [脚下, 出生 t, 灭的 t, 帧条, 第几帧, 朝左]
var land := {}             # 狮子这一扑 {e, t 几时落地, d 从起点到落点}
var hoofs: Array = []      # 空鞍的坐骑跑过时蹄后起的沙 [从哪儿, 朝哪边跑（1 右 / −1 左）, 出生 t, 样子, 谁的]
var kicks: Array = []      # 蹬出去、身后炸开的一蓬沙 [从哪儿, 朝哪边冲, 出生 t, 炸多远（1 = 一百来像素）]
var walks: Array = []      # 走着时补跑的 {e, a 从哪, b 到哪（都是脚下）, t0, t 跑多久, 见 meet 的那几样, z 收尾 [从哪, 几时起]}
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


## 路加（骑着是狮子）扑出去：脚下从 a 到 b，本体已经在 b 了。画面上从 a 飞过来，借的是「后坐」那套只挪画面的偏移（data.enemy_offset，rc_*；Boss 挨打不用它）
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
	kicks.append([a - d.normalized() * lerpf(6.0, 34.0, absf(d.normalized().x)), d.normalized(), g.t, 0.5, canon.land.DRAG_C])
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
	for i in range(walks.size() - 1, -1, -1):
		if not _walk(canon, fx, walks[i], now):
			_show(walks[i].e, null)
			walks.remove_at(i)
	for b in g.bosses:   # 骑着的那位：四条腿底下再铺一片影子
		b["fr_see"] = true   # 让 world 记下画的是哪一格，跑动时身后的影子照着留
		var fly: bool = not land.is_empty() and is_same(land.e, b)
		if not b.dead and (fly or str(b.get("tex", "")).ends_with("_ride")):
			var at: Vector2 = b.pos + Vector2(0, float(b.r) * 0.8)
			if fly:   # 扑在半路：影子跟着身子走
				at -= (land.d as Vector2) * clampf((float(land.t) - now) / FLY, 0.0, 1.0)
			g.vfx.shadow(at, SHADOW if str(b.tex).ends_with("_ride") else float(b.r) * 0.1)
	if not kicks.is_empty():
		_kick(canon, fx, now)
	if not rush.is_empty():
		_rush(canon, fx, now)
	if not stamps.is_empty():
		_stamps(w, now)
	if not hoofs.is_empty():
		hoofs = hoofs.filter(func(h): return now >= float(h[2]) and now - float(h[2]) < fx.CAV_DRAG)
		for h in hoofs:
			var col: Array = canon.land.DRAG_C if h[4] == "lion" else fx.CAV_SAND
			canon.drag(h[0], Vector2(h[1], 0.0), 1.0 if int(h[3]) % 2 == 0 else -1.0, now - float(h[2]), fx.CAV_DRAG, int(h[3]) >> 2, col[(int(h[3]) >> 14) % col.size()], 40.0, 1.15)
		canon.ink_flush(g.wcv)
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
			_steed(fx, w, q, d - RUN, d, IN_T - left)
	if not going.is_empty():
		var t: float = now - float(going.t0)
		if t >= OFF_T or t < 0.0:
			going = {}
		else:
			var d2: float = OFF_V * (t * t / (2.0 * OFF_UP) if t < OFF_UP else t - OFF_UP * 0.5)
			_steed(fx, w, going, d2, d2, INF, OFF_T - t)


## 狮子落地那一刻：轻震一下，脚下的影子还给公共画法
func settle(now: float) -> void:
	if land.is_empty() or (now < float(land.t) and now > float(land.t) - 1.0):   # 重开一局时间倒回去了，也当落完
		return
	if absf(now - float(land.t)) < 0.1:
		g.world.kick(land.d, 3, 0.12)
	land.e.erase("no_shadow")
	land = {}


## ---- 走着的时候
static func soles(e: Dictionary) -> Vector2:   # 同 twin.gd _soles
	return (e.pos as Vector2) + Vector2(0.0, 0.8 * float(e.r) + 6.0)


## 这一帧把 e 画在脚下 = p 的地方，影子跟着走，身子离地 up；p = null 就还给公共画法
func _show(e: Dictionary, p, up := 0.0) -> void:
	var o: Vector2 = p - Vector2(0.0, up) - soles(e) if p != null else Vector2.ZERO
	if g.world.rc_px <= 0.0 or (p == null and not e.has("walk_off")):
		return
	e.erase("rc_e")
	e["rc_dir"] = o.normalized()
	e["rc_k"] = o.length() / g.world.rc_px
	e["rc_at"] = g.t
	e["rc_t"] = 1.0
	if p == null:
		e.erase("walk_off")
		e.erase("no_shadow")
		return
	e["walk_off"] = o   # 头上的火苗跟着走（twin_canon.fervor）
	e["no_shadow"] = true
	g.set_meta("no_shadow_on", true)
	g.vfx.shadow(p - Vector2(0.0, 6.0), float(e.r) * 0.1)


## 跑过去：本体位置马上要跳到 to（调的时候还没跳）。画面上先快后慢，身后留影，起步和站定各扬一堆
func go(e: Dictionary, to: Vector2) -> void:
	walks = walks.filter(func(q): return not is_same(q.e, e))
	var a: Vector2 = soles(e)
	var b: Vector2 = a + to - (e.pos as Vector2)
	walks.append({"e": e, "a": a, "b": b, "t0": g.t, "t": clampf(a.distance_to(b) / GO_V, GO_T[0], GO_T[1]) if a.distance_to(b) > 24.0 else 0.0, "s": 0.0, "n": 0, "m": 0})


## 对冲：go 之后接着用。跟着预警 wr 走，结算那一刻正好冲到交汇点 x（两位的本体随后才跳到 x 两侧）；lead = 相撞的星和碎石由这一位放
func meet(e: Dictionary, wr: Dictionary, x: Vector2, lead: bool) -> void:
	for q in walks:
		if is_same(q.e, e):
			q.merge({"w": wr, "x": x, "lead": lead, "k": -1.0, "at": g.t, "hit": INF})


## 沿路：走到 s 远（全长 L）时该留的影子、该扬的烟沙都放出来
func _trail(canon, q: Dictionary, a: Vector2, b: Vector2, s: float, at: Array, k := 1.0) -> void:
	var d: Vector2 = b - a
	var L: float = d.length()
	var dn: Vector2 = d / maxf(L, 1.0)
	while int(q.m) < at.size() and s >= L * float(at[q.m][0]) and L > 0.0:
		var z: Array = at[q.m]
		canon.roll("smoke" if str(q.e.type) == "khan" else "sand", a + d * float(z[0]) + dn.orthogonal() * float(z[1]), dn * float(z[2]) * k)
		q.m = int(q.m) + 1
	var fr = q.e.get("fr")
	while float(q.n) * GO_GAP < minf(s, L - 70.0):   # 到头那一道不留：站定的身子就在那儿
		if fr is Array:
			stamps.append([a + dn * GO_GAP * float(q.n), g.t, g.t + STAMP_T, str(fr[0]), int(fr[1]), bool(fr[3])])
		q.n = int(q.n) + 1


## 一位这一帧画在哪。返回 false = 演完了
func _walk(canon, fx, q: Dictionary, now: float) -> bool:
	var e: Dictionary = q.e
	var t: float = now - float(q.t0)
	if e.dead or t < 0.0:
		return false
	if q.has("z"):   # 收尾：弹回去 / 退回去
		var u: float = (now - float(q.z[1])) / BACK_T
		if u < 1.0:
			_show(e, (q.z[0] as Vector2).lerp(soles(e), 1.0 - (1.0 - u) * (1.0 - u)))
		return u < 1.0
	if t < float(q.t):
		var u: float = 1.0 - pow(1.0 - t / float(q.t), 2.0)
		_trail(canon, q, q.a, q.b, u * (q.a as Vector2).distance_to(q.b), GO_ROLL)
		_show(e, (q.a as Vector2).lerp(q.b, u))
		return true
	if not q.has("in"):
		q["in"] = true
		if float(q.t) > 0.0:
			_throw(canon, STOP, q.b, (q.b - q.a).normalized(), "smoke" if str(e.type) == "khan" else "sand")
		_show(e, null)
		q.n = 0
		q.m = 0
	if not q.has("w"):
		return false
	var wr: Dictionary = q.w
	var d: Vector2 = (q.x as Vector2) - (wr.pos as Vector2)
	var L: float = d.length() - APART
	d = d.normalized()
	if q.hit != INF:   # 撞上了，停在那儿等本体跳过来
		var p: Vector2 = q.b + d * L
		if soles(e).distance_to(q.b) > 1.0 or now - float(q.hit) > 0.15:
			q["z"] = [p, now]
		_show(e, p)
		return true
	if wr.done:
		q.hit = now
		_trail(canon, q, q.b, q.b + d * L, L, MEET_ROLL)
		if q.lead:
			canon.clash(fx, q.x)
		_show(e, q.b + d * L)
		return true
	if float(wr.t) > float(q.k):
		q.k = float(wr.t)
		q.at = now
	elif now - float(q.at) > 0.1:   # 预警被撤掉：从走到的地方退回来
		q["z"] = [q.b + d * float(q.s), now]
		return true
	var u: float = MEET_T - (float(wr.dur) - float(q.k))
	if u <= 0.0:
		return true
	if u < COIL_T:
		q.s = -COIL * sin(u / COIL_T * PI * 0.5)
	else:
		q.s = lerpf(-COIL, L, pow(clampf((u - COIL_T) / (MEET_T - COIL_T), 0.0, 1.0), MEET_UP))
		if not q.has("off"):   # 蹬出去
			q["off"] = true
			kicks.append([q.b - d * lerpf(6.0, 34.0, absf(d.x)), d, now, 0.6])
		_trail(canon, q, q.b, q.b + d * L, maxf(float(q.s), 0.0), MEET_ROLL)
	_show(e, q.b + d * float(q.s))
	return true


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
	if t < 0.0 or t > t2 + fx.CAV_DRAG or e.dead or not str(e.tex).ends_with("_ride"):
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
	# 蹄后的沙：一绺绺顺着冲的方向拖在后头（canon.drag），左右错开
	for n in range(maxi(0, ceili(v * (t - fx.CAV_DRAG) / DUST_STEP)), floori(ln / DUST_STEP) + 1):
		var s: float = DUST_STEP * float(n)
		var age: float = t - _rush_at(s)
		if age < 0.0:
			break
		var h: int = absi(hash(Vector2i(n, int(q.p.x))))
		var sg: float = 1.0 if n % 2 == 0 else -1.0
		canon.drag((q.p as Vector2) + d * (s - lerpf(20.0, 88.0, side) + float((h >> 5) % 29)) + o * (sg * lerpf(46.0, 6.0, side) + float(h % 7) - 3.0), d, sg, age, fx.CAV_DRAG, h >> 2, fx.CAV_SAND[(h >> 14) % 4], 46.0, 1.3)
	canon.ink_flush(g.wcv)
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
func _kick(canon, fx, now: float) -> void:
	var keep: Array = []
	for k in kicks:
		var t: float = now - float(k[2])
		if t < 0.0 or t >= 0.4:
			continue
		keep.append(k)
		var col: Array = k[4] if k.size() > 4 else fx.CAV_SAND
		for n in 6:
			var h: int = absi(hash(Vector2i(n + 11, int(k[0].x))))
			canon.drag(k[0], (-(k[1] as Vector2)).rotated((float(n) - 2.5) * 0.3 + 0.02 * float(h % 9) - 0.08), 0.0, t - 0.014 * float(n % 3), 0.36, h >> 2, col[(h >> 14) % col.size()], (60.0 + 6.0 * float((h >> 6) % 9)) * float(k[3]))
	canon.ink_flush(g.wcv)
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
func _steed(fx, w, q: Dictionary, x: float, d: float, age: float, rest := INF) -> void:
	var nm: String = strip(q.who)
	if w._lazy_tex(nm) == null:
		return
	var p: Vector2 = q.foot + Vector2(x * float(q.s), 0.0)
	while float(q.n) * DUST_STEP <= d and q.n < 40:   # 蹄后的沙和骑着冲时一样：一绺一绺、左右错开，留在原地往后飘（原来是一团团小圆烟排成一列）
		var i: int = q.n
		q.n = i + 1
		var h: int = absi(hash(Vector2i(i, int(q.foot.x))))
		hoofs.append([p + Vector2(-(66.0 + float((h >> 5) % 17)) * float(q.s), (7.0 if i % 2 == 0 else -7.0) + float(h % 7) - 6.0), float(q.s), g.t, h, q.who])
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

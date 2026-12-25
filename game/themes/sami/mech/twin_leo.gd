extends RefCounted
## 王令：王者友伴从沙里拱出来，伏低蓄一下，蹬地扑到队长跟前，按住咬一口，再沉回沙里
## （用户 12-25「狮子召唤出来现在没有前扑之类的动作」；旋钮跟 boss/canon_runners，缺省 0 = 结算以后一道影子平着滑过去）。
## 帧条 fx/twin/pounce.png（tools/sami_pounce_gen.py 用原作骨骼摆姿势烘的，和杂兵王者友伴同一只、同一个大小）：上一行 13 帧，下一行同样姿势的平涂剪影；朝右，往左扑就镜像。
## 只画：跟着预警走，结算那一刻前爪正好落地。判定、时长、伤害不动，也不抽随机数。mech_fx 每次当参数传进来，不存（两边互相存着会成环）。

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")

const FD = preload("res://scripts/render/frame_dst.gd")

const PX := 2.0
const FR := Vector2(68, 46)      # 一格（美术像素）
const ORG := Vector2(33, 38)     # 格里脚下的原点
const PAW := 30.0                # 前爪落在脚下原点前面多远（px）
const LEAP := 0.3                # 结算前多久蹬地（秒）；路加的剑同一刻指出去（twin.gd _edict）
const PUSH := 0.05               # 其中扬身蹬地多久，之后离地
const BACK := 12.0               # 蓄着的时候往后收多远
const SLIDE := 34.0              # 落地以后带着劲至少往前滑多远；照原作那版一路犁到道的尽头（docs/448 §10.11：判定是一整条道，扑到队长跟前就停，后半条什么都没有）
const SLIDE_T := [0.15, 0.26]    # 滑多久：最近、最远
const ASIDE := 46.0              # 蹲的地方比预警起点再离路加远这么多：起点离他只有 60，狮子身长 110，会缩在他身后
const AIR := [0.2, 0.44, 0.7, 0.88]     # 腾空五帧（4–8）各到哪一段：伸展 → 低头亮爪
const LAND := [[0.05, 9], [0.12, 10], [0.2, 11], [0.27, 10], [0.34, 12]]   # 落地以后各帧到几秒：按下 → 咬 → 甩头 → 收
const RISE := 0.2                # 从沙里拱出来多久
const GONE := [0.3, 0.48]        # 沉回沙里：从几秒到几秒
const OFF := 0.16                # 预警被撤掉：就地沉下去多久
const GREY := [Color(0.34, 0.33, 0.36), Color(0.48, 0.48, 0.51)]
const CLAW := [Color(0.4, 0.31, 0.21), Color(0.53, 0.44, 0.33), Color(0.85, 0.77, 0.62)]   # 爪子犁开的沙：背光的沟壁、沟底、翻出来的

var g
var tx: Texture2D
var sh: Array = []       # 脚下的影子：贴地、半高、最高各一张
var leos: Array = []     # {w 跟着的预警, k 它上次走到哪, at 那时的 t, hit 结算的 t, p 起点, a 方向, ln 线长, d 扑多远（起跳时定，−1 = 还没跳）, off 预警被撤掉的 t}
var claws: Array = []    # 爪痕 [起点, 方向, 多长, 几时]
var top: Array = []      # 这一帧画在单位之上的


func _init(game) -> void:
	g = game


func busy() -> bool:
	return not (leos.is_empty() and claws.is_empty())


## 派一只跟着预警 wr 扑（wr.pos 要先定好）。旋钮关着返回 false，调用方照旧在结算时出影子
func go(wr: Dictionary) -> bool:
	if Bal.v("boss/canon_runners", 0.0) <= 0.0:
		return false
	if tx == null:
		tx = load("res://themes/sami/fx/twin/pounce.png")
	if tx == null:
		return false
	var o: Vector2 = ((wr.pos as Vector2) - (wr.owner.pos as Vector2)).normalized() * ASIDE
	leos.append({"w": wr, "k": -1.0, "at": g.t, "hit": INF, "p": wr.pos, "s": wr.pos + o, "a": float(wr.ang), "ln": float(wr.len), "d": -1.0, "off": INF})
	return true


static func snap(p: Vector2) -> Vector2:
	return (p / PX).round() * PX


## up < 1 = 只露出地面以上的几成
func _spr(w, p: Vector2, fr: int, left: bool, flat := Color.TRANSPARENT, up := 1.0) -> void:
	var m: Color = Look.actor_mod(g, p) * Look.enemy_k()
	var solid: bool = flat.a > 0.0
	var sz := FR
	var an: Vector2 = ORG
	if up < 1.0:
		sz.y = floorf((ORG.y + 3.0) * maxf(up, 0.0))
		an.y = sz.y - 3.0
		if sz.y < 2.0:
			return
	FD.blit(g.wcv, tx, Rect2(FR * Vector2(fr, 1 if solid else 0), sz), snap(p), sz * PX, an / sz, left, flat * m if solid else w._rimc(m))


## 拱出来 / 沉下去那一下翻起来的沙：一团垫在身后，两团盖在脚前
func _churn(fx, p: Vector2, left: bool) -> void:
	if fx.canon.on():
		var s: float = -1.0 if left else 1.0
		fx.canon.roll("sand", p + Vector2(-6.0 * s, -6), Vector2(-20.0 * s, -4))
		fx.canon.veil("sand", p + Vector2(22.0 * s, 7), Vector2(30.0 * s, 3))
		fx.canon.veil("sand", p + Vector2(-20.0 * s, 9), Vector2(-28.0 * s, 4), 0.03)


func _shadow(cv, p: Vector2, h: float) -> void:
	if sh.is_empty():
		var sd: Dictionary = (g.map.theme.get("shadow", {}) as Dictionary).duplicate()
		for i in 3:
			sd["rx"] = [21.0, 16.0, 12.0][i]
			sd["ry"] = [5.0, 4.0, 3.0][i]
			sh.append(ImageTexture.create_from_image(g.map._make_shadow(sd)))
	var s: Texture2D = sh[0 if h < 6.0 else (1 if h < 36.0 else 2)]
	cv.draw_texture_rect(s, Rect2(snap(p) - s.get_size() * PX * 0.5, s.get_size() * PX), false)


## 地面层（预警之上、单位之下）：推进各只，画爪痕、影子和站在别人身后的；其余的交给 front
func ground(fx, w, cv, now: float) -> void:
	w.tb_flush()
	_claws(w, now)
	top.clear()
	var under: Array = []
	var keep: Array = []
	for q in leos:
		var wr: Dictionary = q.w
		if q.hit == INF and q.off == INF:
			if wr.done:
				if wr.owner.dead:
					q.off = now
				else:
					q.hit = now
			elif float(wr.t) > float(q.k):
				q.k = float(wr.t)
				q.at = now
				if q.d < 0.0:
					q.a = float(wr.ang)
			elif now - float(q.at) > 0.1:   # 预警被撤掉：就地沉回沙里
				q.off = now
		var r: float = now - float(q.hit) if q.hit != INF else float(q.k) - float(wr.dur)
		if r - float(q.get("st", SLIDE_T[0])) + float(SLIDE_T[0]) >= float(GONE[1]) or (q.off != INF and now - float(q.off) > OFF):
			continue
		if q.off != INF and not (q.get("row", {}) as Dictionary).is_empty() and not q.row.has("cut"):
			q.row["cut"] = now   # 半路被撤掉：前头的沙不再掀
		keep.append(q)
		_one(fx, w, cv, q, r, now, under)
	leos = keep
	under.sort_custom(func(x, y): return x[0].y < y[0].y)
	for it in under:
		_spr(w, it[0], it[1], it[2], Color.TRANSPARENT, it[3])


## 一只：r = 离结算多久（负 = 还没到）
func _one(fx, w, cv, q: Dictionary, r: float, now: float, under: Array) -> void:
	var d := Vector2.from_angle(float(q.a))
	var left: bool = d.x < 0.0
	var s0: Vector2 = q.s                                                                    # 蹲在哪
	var s1: Vector2 = q.p + d * (float(q.d) if q.d >= 0.0 else 200.0)                       # 扑到哪
	var dv: Vector2 = (s1 - s0).normalized()
	var gp := s0      # 这一刻脚下在哪
	var h := 0.0      # 离地多高
	var fr := 0
	var up := 1.0     # 露出沙面几成
	if r < -LEAP:
		var c: float = float(q.k)
		if not q.has("in"):
			q["in"] = true
			_churn(fx, s0, left)
		up = 1.0 - pow(1.0 - clampf((c - 0.05) / RISE, 0.0, 1.0), 2.0)   # 沙先翻起来，身子再拱出来
		fr = 0 if c < 0.24 else (1 if c < 0.34 else 2)
		gp = s0 - dv * BACK * smoothstep(0.14, 0.42, c)
		if r > -LEAP - 0.12 and int(now * 30.0) % 2 == 0:   # 收足了劲，微微发颤
			gp.x += 2.0
	else:
		if q.d < 0.0:   # 起跳这一刻定下扑到哪：前爪落在队长跟前，最近最远夹在线里
			q.d = clampf((g.ppos - q.p).dot(d) - PAW, 120.0, maxf(120.0, float(q.ln) - PAW - SLIDE))
			q.w["fx_at"] = q.p + d * (float(q.d) + PAW)   # 结算那一下的沙尘出在爪子底下（mech_fx._warn_burst）
			q["sl"] = maxf(SLIDE, float(q.ln) - PAW - float(q.d)) if fx.canon.on() else SLIDE
			q["st"] = lerpf(SLIDE_T[0], SLIDE_T[1], clampf((float(q.sl) - SLIDE) / 240.0, 0.0, 1.0))
			s1 = q.p + d * float(q.d)
			dv = (s1 - s0).normalized()
			if fx.canon.on():
				q["row"] = fx.canon.land.plough(q.p, float(q.a), float(q.ln), float(q.w.wid), float(q.d) + PAW, LEAP, float(q.st))   # 身子底下的沙一路掀起来，跟着它到头
				for i in 3:
					fx.canon.roll("sand", s0 + dv * -26.0 + dv.orthogonal() * (float(i) - 1.0) * 13.0, dv.rotated((float(i) - 1.0) * 0.45) * -(30.0 + 12.0 * float(i % 2)), 0.02 * float(i))
		if r < PUSH - LEAP:
			fr = 3
			gp = s0 - dv * BACK * (1.0 - (r + LEAP) / PUSH)
		elif r < 0.0:
			var u: float = (r + LEAP - PUSH) / (LEAP - PUSH)
			fr = 8
			for i in 4:
				if u < float(AIR[i]):
					fr = 4 + i
					break
			gp = s0.lerp(s1, u)
			h = (34.0 + 0.08 * float(q.d)) * 4.0 * u * (1.0 - u)
			if u < 0.3:   # 蹬地留下的一道影子
				_spr(w, s0, 3, left, GREY[0 if u < 0.14 else 1])
		else:
			var s: float = clampf(r / float(q.st), 0.0, 1.0)
			gp = s1 + d * float(q.sl) * (1.0 - (1.0 - s) * (1.0 - s))
			var r1: float = r - float(q.st) + float(SLIDE_T[0])   # 滑得远的，咬和沉下去都往后挪
			fr = 12
			for l in LAND:
				if r1 < float(l[0]):
					fr = int(l[1])
					break
			if not q.has("landed"):
				q["landed"] = true
				claws.append([q.p + d * (float(q.d) + PAW), float(q.a), float(q.sl) + (12.0 if float(q.sl) <= SLIDE else -8.0), now, float(q.st)])
				if fx.canon.on():
					var paw: Vector2 = q.p + d * (float(q.d) + PAW)
					fx.canon.mark("lion", paw, 64.0, 12, d)
					for i in 2:
						fx.canon.roll("sand", paw + d.orthogonal() * (16.0 if i == 0 else -16.0), d.rotated(0.9 if i == 0 else -0.9) * 46.0, 0.02 * float(i))
			if r1 >= float(GONE[0]) - 0.04 and not q.has("out"):
				q["out"] = true
				_churn(fx, gp, left)
			up = 1.0 - pow(clampf((r1 - float(GONE[0])) / (float(GONE[1]) - float(GONE[0])), 0.0, 1.0), 1.5)
	if q.off != INF:
		if not q.has("out"):
			q["out"] = true
			_churn(fx, gp, left)
		up = minf(up, 1.0 - (now - float(q.off)) / OFF)
	_shadow(cv, gp, maxf(h, 40.0 * (1.0 - up)))
	var it: Array = [gp - Vector2(0, h), fr, left, up]
	if h < 8.0 and fx._cav_hidden(gp):
		under.append(it)
	else:
		top.append(it)


func front(w) -> void:
	if top.is_empty():
		return
	w.tb_flush()
	top.sort_custom(func(x, y): return x[0].y < y[0].y)
	for it in top:
		_spr(w, it[0], it[1], it[2], Color.TRANSPARENT, it[3])
	top.clear()


## 落地往前滑时爪子犁出来的三道沟：跟着滑出去，从后往前一截截填回去。
## 三道长短、深浅不一，走得不直，时断时续，颜色压在沙色里：原来是三根等宽的近黑直线，盖在上面的沙一落下去就露出来，像一截铁轨
func _claws(w, now: float) -> void:
	if claws.is_empty():
		return
	claws = claws.filter(func(c): return now - float(c[3]) < 1.1)
	for c in claws:
		var u: float = now - float(c[3])
		var d := Vector2.from_angle(float(c[1]))
		var n := Vector2(-d.y, d.x)
		var ln: float = c[2]
		var s: float = minf(1.0, u / float(c[4]))
		var b: float = ln * (1.0 - (1.0 - s) * (1.0 - s))   # 跟着爪子走
		var a: float = ln * clampf((u - 0.6) / 0.5, 0.0, 1.0)
		var sd: int = int(c[0].x) * 7 + int(c[0].y) * 13
		var low: Vector2 = n if n.y > 0.0 else -n   # 光从上面来：沟的上沿背光，下沿翻起来的沙亮
		for i in 3:
			var h: int = absi(hash(Vector2i(sd, i)))
			var x0: float = ln * (0.0 if i == 1 else 0.05 + 0.13 * float(h % 11) / 10.0)
			var x1: float = ln * (1.0 if i == 1 else 0.66 + 0.24 * float((h >> 5) % 11) / 10.0)
			var ph: float = float((h >> 10) % 63) * 0.1
			var k := 0
			var x: float = x0
			var q := Vector2.ZERO    # 上一截收在哪、多宽
			var wq := 0.0
			while x < x1:
				var f: float = (x - x0) / (x1 - x0)
				var hk: int = absi(hash(Vector2i(h, k)))
				var p: Vector2 = c[0] + d * x + n * ((float(i) - 1.0) * (9.0 + 3.0 * f) + 2.6 * sin(x * 0.05 + ph) + 1.2 * sin(x * 0.17 + ph))
				var wd: float = (1.2 + 3.6 * minf(1.0, f * 7.0 + 0.2) * pow(1.0 - f, 0.7)) * (0.8 + 0.4 * float(hk % 9) / 8.0)
				if k > 0 and x > a and x <= b and (hk >> 4) % 7 != 0:   # 爪子跳一下，断一截
					w.tb_quad(snap(q - n * wq), snap(p - n * wd), snap(p + n * wd), snap(q + n * wq), CLAW[1])
					if wd > 2.0:
						w.tb_quad(snap(q - low * wq), snap(p - low * wd), snap(p - low * wd * 0.1), snap(q - low * wq * 0.1), CLAW[0])
					if (hk >> 8) % 3 == 0:   # 沟边翻起来的一小撮
						var z: Vector2 = snap(p + low * (wd + 2.0))
						var sz := Vector2(4 + 2 * ((hk >> 12) % 3), 2 + 2 * ((hk >> 14) % 2))
						w.tb_quad(z, z + Vector2(sz.x, 0), z + sz, z + Vector2(0, sz.y), CLAW[2])
				q = p
				wq = wd
				x += 9.0
				k += 1
	w.tb_flush()

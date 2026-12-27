extends RefCounted
## 双王对冲（对决、开场对撞）的画面（docs/448 §10.12，旋钮 boss/twin_form）。用户 12-25：「双王对战的时候也不要直挺挺的冲过去，像是立绘碰撞。要做成那种起手式的感觉」。
## 往后一跃拉开 → 压低身子、兵器收在身后等着，脚边的沙一股股往后漏，兵器上寒光一闪 → 往后一坐 → 蹬出去拖着兵器跨步冲，身后拉出自己颜色的拖影
## → 两把兵器交上，咬住 STOP 秒 → 各自被震得往后犁着地滑出去，杵着兵器喘。
## 身子的动作是帧条（tools/sami_duel_gen.py 出，下面几个秒数要和它的格子对得上），由 twin.gd 点名；这里只管画在哪、脚下扬什么：不碰位置和判定，也不抽随机数。
## twin_canon（烟、沙、星都借它的）每次当参数传进来，不存（同 twin_ride.gd）。

const Look = preload("res://scripts/render/look.gd")

const Art = preload("res://scripts/art.gd")

const PX := 2.0
const BACK_V := 2300.0     # 往后跃多快；再近再远也夹在 BACK_T 里
const BACK_T := [0.14, 0.24]
const HOP := 25.0          # 跃起来多高
const SIT := 0.12          # 蹬出去之前往后坐（clash_end 前两格）
const SIT_D := 20.0        # 坐回去多远
const RUN := 0.215         # 蹬出去到兵器交上（clash_end 第 2–6 格）
const RUN_F := 0.045       # 跨步一格多久
const STOP := 0.1          # 兵器咬住（clash_end 第 7 格）
const SLIDE := 0.34        # 被震退，在地上滑多久
const TIP := {"khan": Vector2(-34, -134), "lion": Vector2(-78, -104)}   # 压低等着时兵器尖离脚下多远（脸朝右）
const LIT := Color(1.3, 1.3, 1.3)   # 刀光自己发亮：抵掉场地压暗（同 twin_canon.GLOW）
const CROSS := 57.0        # 两把兵器交在地上多高的地方
const SHADE := {"khan": [Color(0.36, 0.1, 0.1), Color(0.21, 0.08, 0.09)], "lion": [Color(0.32, 0.21, 0.11), Color(0.19, 0.14, 0.1)]}   # 冲的时候紧贴在身后的两道：本体自己的暗色
const CREEP := [[0.27, 20.0, -6.0, 26.0], [0.4, 32.0, 8.0, 34.0], [0.55, 17.0, 5.0, 30.0], [0.67, 37.0, -9.0, 46.0], [0.77, 24.0, 2.0, 56.0]]   # 蓄着时脚边往后漏的沙：[起手后多久, 在身后多远, 偏多少, 往后滚多远]，越来越急
const WAKE := [[0.03, -8.0, -70.0], [0.13, 12.0, -44.0], [0.56, -10.0, -58.0]]   # 冲的沿路往后甩的几团：[走到几成, 偏多少, 顺着冲的方向滚多远]；别的地方只有贴地的沙绺，不然一溜烟团排成珠串
const SKID := [[0.0, -7.0, 18.0], [0.2, 6.0, 42.0]]   # 被震退时脚后跟推起来的：[滑了多久, 偏多少, 往外滚多远]
const EASE := 1.2          # 冲：越来越快
const DRAG := 2.4          # 震退：越来越慢
const SLASH := [-0.035, 0.0, 0.1, 0.15]   # 刀光三格各从什么时候起、到什么时候没（从交上那一刻量）：起挥、交上、弹开

var g
var duels: Array = []


func _init(game) -> void:
	g = game


## 一位对冲，几个点都是脚下：a 现在在哪、b 站位（开场就是营地）、x 兵器交上的地方正下方、c 交上时站哪、z 震退到哪；
## hit 几时交上，until 画到几时（真实位置跟上来了），m 和谁对冲（开场传 null：那时谁也倒不了），lead = 交上那一下由这一位放
func stand(e: Dictionary, a: Vector2, b: Vector2, x: Vector2, c: Vector2, z: Vector2, hit: float, until: float, m, lead: bool) -> void:
	duels = duels.filter(func(q): return not is_same(q.e, e))
	var far: float = a.distance_to(b)
	duels.append({"e": e, "who": str(e.type), "a": a, "b": b, "x": x, "c": c, "z": z, "f": 1.0 if c.x < x.x else -1.0, "t0": g.t, "tb": g.t + (clampf(far / BACK_V, BACK_T[0], BACK_T[1]) if far > 40.0 else 0.0),
		"hit": hit, "until": until, "m": m, "lead": lead, "n": {}, "p": a})


func ground(canon, fx, w, now: float) -> void:
	for i in range(duels.size() - 1, -1, -1):
		if not _step(canon, fx, w, duels[i], now):
			canon.ride._show(duels[i].e, null)
			duels.remove_at(i)


## 这一样东西到点放一次
func _due(q: Dictionary, key: String, yes: bool) -> bool:
	if yes and not q.n.has(key):
		q.n[key] = true
		return true
	return false


## 一位这一帧画在哪、脚下扬什么。返回 false = 演完了
func _step(canon, fx, w, q: Dictionary, now: float) -> bool:
	var e: Dictionary = q.e
	if e.dead or now < float(q.t0) or now > float(q.until):   # 前半句：倒下了；中间：重开一局，时间倒回去了
		return false
	var h: float = now - float(q.hit)
	var cell: String = "smoke" if q.who == "khan" else "sand"
	if q.m != null and q.m.dead and not q.has("quit") and canon.ride.soles(e).distance_to(q.z) > 2.0:   # 兵器还没交上，另一位就倒下了：这一冲作废，真实位置还在站位上，从走到的地方退回来
		q["quit"] = [q.p, now]
	if q.has("quit"):
		var u: float = (now - float(q.quit[1])) / 0.14
		if u < 1.0:
			canon.ride._show(e, (q.quit[0] as Vector2).lerp(canon.ride.soles(e), 1.0 - (1.0 - u) * (1.0 - u)))
		return u < 1.0
	var d: Vector2 = q.c - q.b
	var L: float = d.length()
	d /= maxf(L, 1.0)
	var o: Vector2 = d.orthogonal()
	var p: Vector2 = q.b
	var up := 0.0
	if now < float(q.tb):   # 往后一跃
		var u: float = (now - float(q.t0)) / (float(q.tb) - float(q.t0))
		p = (q.a as Vector2).lerp(q.b, 1.0 - pow(1.0 - u, 1.8))
		up = HOP * 4.0 * u * (1.0 - u)
		if _due(q, "hop", true):
			var dn: Vector2 = (q.b - q.a).normalized()
			for z in [[-6.0, -30.0], [8.0, -46.0]]:
				canon.roll(cell, q.a + dn.orthogonal() * float(z[0]), dn * float(z[1]))
	elif h < -RUN:
		if float(q.tb) > float(q.t0) and _due(q, "land", true):   # 落地刹住，脚后跟推起来一堆
			var dn: Vector2 = (q.b - q.a).normalized()
			for z in [[22.0, -6.0, 40.0, 0.0], [10.0, 9.0, 26.0, 0.04]]:
				canon.roll(cell, q.b + dn * float(z[0]) + dn.orthogonal() * float(z[1]), dn * float(z[2]), float(z[3]))
		for i in CREEP.size():
			var z: Array = CREEP[i]
			if _due(q, "c%d" % i, h > float(z[0]) - 1.2 and h < -RUN - 0.05):
				canon.roll(cell, q.b - d * float(z[1]) + o * float(z[2]), -d * float(z[3]))
		if _due(q, "glint", h >= -(SIT + RUN + 0.1)):
			canon.star(q.b + Vector2(TIP[q.who].x * float(q.f), TIP[q.who].y))
		if h >= -(SIT + RUN):
			p -= d * SIT_D * sin((h + SIT + RUN) / SIT * PI * 0.5)
	elif h < 0.0:   # 蹬出去
		var u: float = (h + RUN) / RUN
		var s: float = lerpf(-SIT_D, L, pow(u, EASE))
		p += d * s
		if _due(q, "kick", true):
			canon.ride.kicks.append([q.b - d * lerpf(7.0, 34.0, absf(d.x)), d, now, 1.0, canon.land.DRAG_C if q.who == "lion" else fx.CAV_SAND])
		for i in WAKE.size():
			var z: Array = WAKE[i]
			if _due(q, "w%d" % i, s >= L * float(z[0])):
				canon.roll(cell, q.b + d * L * float(z[0]) + o * float(z[1]), d * float(z[2]))
		_streak(w, q, p, d, clampi(int((h + RUN) / RUN_F), 0, 3), s + SIT_D)
	else:
		p = q.c
		if _due(q, "hit", true) and q.lead:
			canon.clash(fx, q.x, CROSS, float(q.f) if q.who == "khan" else -float(q.f))
		if _due(q, "grind", h >= 0.045) and q.lead:   # 咬住的时候再磨出一把火星
			canon.hit.sparks(q.x + Vector2(0, -CROSS + 17.0), 12, Color(1.3, 1.0, 0.55), 44.0)
		if h >= STOP:
			var u: float = minf((h - STOP) / SLIDE, 1.0)
			var out: Vector2 = q.z - q.c
			p = (q.c as Vector2).lerp(q.z, 1.0 - pow(1.0 - u, DRAG))
			up = 10.0 * sin(PI * minf(u / 0.3, 1.0))   # 先被弹离地面一点
			for i in SKID.size():
				var z: Array = SKID[i]
				if _due(q, "s%d" % i, h - STOP >= float(z[0])):
					canon.roll(cell, p + out.normalized() * 12.0 + out.normalized().orthogonal() * float(z[1]), out.normalized() * float(z[2]))
	if h > -RUN:   # 脚下贴地扬起来的沙，顺着走的方向拖出去：冲过去一路，滑出去又一路
		var al: float = clampf((float(q.until) - now) / 0.12, 0.0, 1.0)
		var col: Array = canon.land.DRAG_C if q.who == "lion" else fx.CAV_SAND
		_strew(canon, fx, col, q.b, d, L, 48.0, al, func(s): return h + RUN * (1.0 - pow((s + SIT_D) / (L + SIT_D), 1.0 / EASE)))
		var out: Vector2 = q.z - q.c
		var D: float = out.length()
		if h > STOP and D > 1.0:
			_strew(canon, fx, col, q.c, out / D, D, 28.0, al, func(s): return h - STOP - SLIDE * (1.0 - pow(1.0 - s / D, 1.0 / DRAG)))
		canon.ink_flush(g.wcv)
	q.p = p
	canon.ride._show(e, p, up)
	return true


## 从 a 往 d 走 L 远，每 step 起一绺沙（canon.drag）；age_at(s) = 走过 s 那一处之后过了多久
func _strew(canon, fx, col: Array, a: Vector2, d: Vector2, L: float, step: float, al: float, age_at: Callable) -> void:
	for n in ceili(L / step - 0.35):
		var s: float = step * (float(n) + 0.35)
		var age: float = age_at.call(s)
		if age < 0.0:
			break
		var r: int = absi(hash(Vector2i(n, int(a.x))))
		var sd: float = 1.0 if n % 2 == 0 else -1.0
		var c: Color = col[(r >> 14) % col.size()]
		canon.drag(a + d * (s - 29.0 + float((r >> 5) % 25)) + d.orthogonal() * sd * (lerpf(17.0, 5.0, absf(d.x)) + float(r % 7) - 3.0), d, sd, age, fx.CAV_DRAG, r >> 2, Color(c, c.a * al), 40.0, 1.15)


## 单位上面那一遍：刀光（<本体>_arc 三格：起挥、交上、弹开后断成几截），不跟身子一起压暗
func front(w, now: float) -> void:
	for q in duels:
		var h: float = now - float(q.hit)
		var sl: String = str(q.e.tex) + "_arc"
		if q.has("quit") or q.e.dead or h < SLASH[0] or h >= SLASH[3] or w._lazy_tex(sl) == null:
			continue
		var i: int = 0 if h < SLASH[1] else (1 if h < SLASH[2] else 2)
		g.vfx.spr(sl, Art.enemy_frames(sl, 3), i, q.p, PX / Art.hires_of(g.tex[sl]) * Art.enemy_pixel_scale(sl), float(q.f) < 0.0, LIT, Art.enemy_pixel_anchor(sl, Vector2(0.5, 1.0)))


## 冲的时候身后那一道：紧贴着的两层是同一格的暗影，再往后是拉长的横丝（<本体>_smear）；偏竖着冲时横丝方向不对，只留暗影。run = 已经蹬出去多远，刚起步时短
func _streak(w, q: Dictionary, p: Vector2, d: Vector2, i: int, run: float) -> void:
	var nm: String = str(q.e.tex) + "_clash_end"
	var sm: String = str(q.e.tex) + "_smear"
	if w._lazy_tex(nm) == null or g.tex.get(nm + "_white") == null:
		return
	var m: Color = Look.actor_mod(g, p) * Look.enemy_k()
	var fl: bool = float(q.f) < 0.0
	var sc: float = PX / Art.hires_of(g.tex[nm]) * Art.enemy_pixel_scale(nm)
	for k in [1, 0]:
		var back: float = minf(20.0 + 27.0 * float(k), run)
		g.vfx.spr(nm + "_white", Art.enemy_frames(nm, 9), 2 + i, p - d * back, sc, fl, SHADE[q.who][k] * m, Art.enemy_pixel_anchor(nm, Vector2(0.5, 1.0)))
	if absf(d.x) > 0.5 and w._lazy_tex(sm) != null:
		g.vfx.spr(sm, Art.enemy_frames(sm, 4), i, p - d * minf(39.0, run), PX / Art.hires_of(g.tex[sm]) * Art.enemy_pixel_scale(sm), fl, m, Art.enemy_pixel_anchor(sm, Vector2(0.5, 1.0)))

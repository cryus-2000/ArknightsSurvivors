## Boss 弹沿途掉的光粒、火星、碎屑（只画面；旋钮 render/bb_spark，1 = 这里，0 = boss_bullet_draw 里逐粒小字典的旧写法；docs/50 §54.29）。
## 一粒一行，存在按下标读的定长数组里；推进和写顶点一次做完。粒数多时分给几个核心（core/jobs.gd）：画弹体之前派出去，画完弹体再收回来，按原来的次序交。
## 分出去的那份只读这一帧的表、只写自己的数组；闪不闪用的随机数由主核心照原来的次序取。网页没有线程，走同一份代码、顺着算，画面和旧写法逐像素相同。
extends RefCounted

const Jobs = preload("res://scripts/core/jobs.gd")
const PX := 2.0
const GRAV := 320.0
# 种类序号 = boss_bullet_draw.KINDS 的下标
const K_GLINT := 3
const K_BIOLUM := 4
const K_EMBER := 5
const K_BUBBLE := 6
const K_DRIP := 7
const K_SPARK := 8
const K_DEBRIS := 9
const PER := 64   # 一份活至少几粒；不够两份就在主核心顺着算，派活不划算

class Job extends RefCounted:
	var a := 0
	var b := 0
	var P := PackedVector2Array()
	var C := PackedColorArray()
	var fl := PackedInt32Array()   # 会闪的那几格从第几个顶点起
	var pos := PackedVector2Array()
	var vel := PackedVector2Array()
	var z := PackedFloat64Array()
	var vz := PackedFloat64Array()
	var age := PackedFloat64Array()
	var life := PackedFloat64Array()
	var ph := PackedFloat64Array()
	var kr := PackedInt32Array()

var rng: RandomNumberGenerator   # boss_bullet_draw 那份。不存 boss_bullet_draw 本身：互相抓着收不掉（docs/50 §55）
var RAMP: Dictionary             # 弹种 → 色带
var FLICK: Array                 # 哪几种会闪
var _drag := PackedFloat64Array()
var _row := {}                   # 弹种 → 色带第几行
var ramps: Array[PackedColorArray] = []

var pos := PackedVector2Array()  # 地面位置
var vel := PackedVector2Array()
var z := PackedFloat64Array()    # 离地高度
var vz := PackedFloat64Array()
var age := PackedFloat64Array()
var life := PackedFloat64Array()
var ph := PackedFloat64Array()   # 各粒自己的相位
var kr := PackedInt32Array()     # 种类 + 10 × 色带行

var jobs: Array[Job] = []
var nj := 0
var gid := -1
var ready := false               # 派出去了、还没收
var _s_dt := 0.0
var _s_vr := Rect2()
var _s_f := PackedFloat64Array()


func _init(owner) -> void:
	RAMP = owner.RAMP
	rng = owner.rng
	FLICK = owner._FLICK
	for k in owner.KINDS:
		_drag.append(float(owner.DRAG[k]))


## 主人（boss_bullet_draw）被放掉时叫一声：派出去的先等做完。
## 不能写成这里自己的 PREDELETE：干活的线程手里可能拿着这份最后一个引用，放掉就发生在那个线程上，等于自己等自己，整个游戏停住
func close() -> void:
	Jobs.join(gid)
	gid = -1


func count() -> int:
	if ready:
		_take()   # 派出去的还没收：到寿的那几粒要先扣掉，满没满才和旧写法一样
	return pos.size()


func emit(p: Vector2, z0: float, v: Vector2, vz0: float, l: float, kind: int, h: float, t: String) -> void:
	if ready:
		_take()   # 正派出去算着：先收回来再添，算的那边在读这几张表
	var r = _row.get(t)
	if r == null:
		r = ramps.size()
		_row[t] = r
		ramps.append(PackedColorArray(RAMP[t]))
	pos.append(p)
	vel.append(v)
	z.append(z0)
	vz.append(vz0)
	age.append(0.0)
	life.append(l)
	ph.append(h)
	kr.append(kind + 10 * r)


## 这一帧的推进 + 写顶点：派出去（粒少或没有线程就当场做完），结果在 draw 里收
func step(dt: float, vr: Rect2) -> void:
	if ready:
		_take()   # 上一次派的没等到 draw（这一帧没画）：先收进来，这一步才接得上
	var n: int = pos.size()
	if n == 0:
		return
	_s_dt = dt
	_s_vr = vr
	_s_f.resize(_drag.size())
	for i in _drag.size():
		_s_f[i] = exp(-_drag[i] * dt)
	nj = Jobs.parts(n, PER)
	for i in nj:
		if i >= jobs.size():
			jobs.append(Job.new())
		var s: Vector2i = Jobs.span(n, nj, i)
		jobs[i].a = s.x
		jobs[i].b = s.y
	ready = true
	if nj > 1:
		gid = Jobs.start(nj, _work)
	else:
		_work(0)


## 收回来，按份号次序交进合批 tb（vr = 视野，定格那一帧没有 step 时用）
func draw(tb, vr: Rect2) -> void:
	if not ready:
		if pos.is_empty():
			return
		step(0.0, vr)   # 定格：不推进，原地再画一遍
	Jobs.join(gid)
	gid = -1
	for i in nj:
		var j: Job = jobs[i]
		var P: PackedVector2Array = j.P
		j.P = PackedVector2Array()   # 只剩这一份引用，改的时候不用整份复制
		for s in j.fl:
			if rng.randf() < 0.18:   # 闪烁：这一格收成一个点，等于不画
				var q: Vector2 = P[s]
				P[s + 1] = q
				P[s + 2] = q
				P[s + 3] = q
				P[s + 4] = q
				P[s + 5] = q
		tb.tris(P, j.C)
	_take()


func _take() -> void:
	Jobs.join(gid)
	gid = -1
	ready = false
	var j0: Job = jobs[0]
	pos = j0.pos
	vel = j0.vel
	z = j0.z
	vz = j0.vz
	age = j0.age
	life = j0.life
	ph = j0.ph
	kr = j0.kr
	j0.pos = PackedVector2Array()
	j0.vel = PackedVector2Array()
	j0.z = PackedFloat64Array()
	j0.vz = PackedFloat64Array()
	j0.age = PackedFloat64Array()
	j0.life = PackedFloat64Array()
	j0.ph = PackedFloat64Array()
	j0.kr = PackedInt32Array()
	for i in range(1, nj):
		var j: Job = jobs[i]
		pos.append_array(j.pos)
		vel.append_array(j.vel)
		z.append_array(j.z)
		vz.append_array(j.vz)
		age.append_array(j.age)
		life.append_array(j.life)
		ph.append_array(j.ph)
		kr.append_array(j.kr)


## 第 i 份：推进（同 boss_bullet_draw._step_parts_fast）+ 写顶点（同 _draw_parts_pk）。在工作线程里跑：只读上面这些表，只写 jobs[i]
func _work(i: int) -> void:
	var j: Job = jobs[i]
	var a: int = j.a
	var b: int = j.b
	var dt: float = _s_dt
	var npos: PackedVector2Array
	var nvel: PackedVector2Array
	var nz: PackedFloat64Array
	var nvz: PackedFloat64Array
	var nage: PackedFloat64Array
	var nlife: PackedFloat64Array
	var nph: PackedFloat64Array
	var nkr: PackedInt32Array
	var m := 0
	if dt <= 0.0:
		npos = pos.slice(a, b)
		nvel = vel.slice(a, b)
		nz = z.slice(a, b)
		nvz = vz.slice(a, b)
		nage = age.slice(a, b)
		nlife = life.slice(a, b)
		nph = ph.slice(a, b)
		nkr = kr.slice(a, b)
		m = b - a
	else:
		var opos: PackedVector2Array = pos
		var ovel: PackedVector2Array = vel
		var oz: PackedFloat64Array = z
		var ovz: PackedFloat64Array = vz
		var oage: PackedFloat64Array = age
		var olife: PackedFloat64Array = life
		var oph: PackedFloat64Array = ph
		var okr: PackedInt32Array = kr
		var fk: PackedFloat64Array = _s_f
		var cap: int = (b - a) * 2   # 水滴落地一粒变两粒
		npos.resize(cap)
		nvel.resize(cap)
		nz.resize(cap)
		nvz.resize(cap)
		nage.resize(cap)
		nlife.resize(cap)
		nph.resize(cap)
		nkr.resize(cap)
		for q in range(a, b):
			var ag: float = oage[q] + dt
			var lf: float = olife[q]
			if ag >= lf:
				continue
			var k: int = okr[q]
			var ki: int = k % 10
			var v: Vector2 = ovel[q] * fk[ki]
			var gr := 0.0
			if ki == K_SPARK or ki == K_DEBRIS:
				gr = GRAV
			elif ki == K_DRIP:
				gr = GRAV * 0.9
			elif ki == K_EMBER:
				gr = -20.0
			elif ki == K_BUBBLE:
				gr = -8.0
				v.x = 10.0 * sin(ag * 9.0 + oph[q])
			var vzz: float = ovz[q] - gr * dt
			var p: Vector2 = opos[q] + v * dt
			var zz: float = oz[q] + vzz * dt
			if zz <= 0.0 and ki >= K_DRIP:
				zz = 0.0
				vzz = 0.0
				v = v * 0.2   # 落地停住，在地上熄灭
				if ki == K_DRIP and ag < lf - 0.15:
					for s in 2:
						var sg: float = -1.0 if s == 0 else 1.0
						npos[m] = p + Vector2(sg * 2.0, 0)
						nz[m] = 0.5
						nvel[m] = Vector2(sg * 25.0, 0)
						nvz[m] = 30.0
						nage[m] = 0.0
						nlife[m] = 0.18
						nph[m] = 0.0
						nkr[m] = k - K_DRIP + K_SPARK
						m += 1
					continue
			npos[m] = p
			nz[m] = zz
			nvel[m] = v
			nvz[m] = vzz
			nage[m] = ag
			nlife[m] = lf
			nph[m] = oph[q]
			nkr[m] = k
			m += 1
		npos.resize(m)
		nvel.resize(m)
		nz.resize(m)
		nvz.resize(m)
		nage.resize(m)
		nlife.resize(m)
		nph.resize(m)
		nkr.resize(m)
	var vr: Rect2 = _s_vr
	var P := PackedVector2Array()
	var C := PackedColorArray()
	var fl := PackedInt32Array()
	P.resize(m * 6 + 30)
	C.resize(P.size())
	var n := 0
	var dx := Vector2(PX, 0)
	var dy := Vector2(0, PX)
	var dxy := Vector2(PX, PX)
	var arms := PackedVector2Array([dx, -dx, dy, -dy])
	for q in m:
		var p: Vector2 = npos[q] + Vector2(0, -nz[q])
		if not vr.has_point(p):
			continue
		if n + 30 > P.size():
			P.resize(P.size() * 2 + 60)
			C.resize(P.size())
		var k: int = nkr[q]
		var ki: int = k % 10
		var ka: float = nage[q] / nlife[q]
		if FLICK[ki]:
			fl.append(n)
		var ramp: PackedColorArray = ramps[k / 10]
		var c: Color
		var hdr := 1.0
		if ki == K_BIOLUM:
			var al := 0.5 + 0.5 * sin(nage[q] * 7.0 + nph[q])
			c = ramp[1] if al > 0.6 else ramp[2]
			c.a = (0.4 + 0.6 * al) * (1.0 - ka)
			hdr = 1.3
		elif ki == K_EMBER:
			c = ramp[mini(4, int(clampf(0.25 + ka * 0.75, 0.0, 0.999) * 5.0))]
			c.a = clampf(1.2 - ka, 0.0, 1.0)
			hdr = 2.0
		elif ki == K_BUBBLE:
			c = ramp[1]
			c.a = 0.8 * (1.0 - ka)
		elif ki == K_GLINT:
			c = ramp[0] if ka < 0.4 else ramp[2]
			c.a = clampf(1.1 - ka, 0.0, 1.0)
			hdr = 2.2
		else:
			c = ramp[mini(4, int(clampf(ka, 0.0, 0.999) * 5.0))]
			c.a = clampf(1.15 - 0.6 * ka, 0.0, 1.0)
			hdr = 2.0
		c = Color(c.r * hdr, c.g * hdr, c.b * hdr, c.a)
		var bub: bool = ki == K_BUBBLE and ka < 0.7
		if not bub:
			var a0: Vector2 = (p / PX).floor() * PX
			P[n] = a0
			P[n + 1] = a0 + dx
			P[n + 2] = a0 + dxy
			P[n + 3] = a0
			P[n + 4] = a0 + dxy
			P[n + 5] = a0 + dy
			C[n] = c
			C[n + 1] = c
			C[n + 2] = c
			C[n + 3] = c
			C[n + 4] = c
			C[n + 5] = c
			n += 6
			if ki != K_GLINT or ka >= 0.35:
				continue
		var cb := Color(c.r, c.g, c.b, c.a * (0.7 if bub else 0.55))
		for d in arms:
			var a2: Vector2 = ((p + d) / PX).floor() * PX
			P[n] = a2
			P[n + 1] = a2 + dx
			P[n + 2] = a2 + dxy
			P[n + 3] = a2
			P[n + 4] = a2 + dxy
			P[n + 5] = a2 + dy
			C[n] = cb
			C[n + 1] = cb
			C[n + 2] = cb
			C[n + 3] = cb
			C[n + 4] = cb
			C[n + 5] = cb
			n += 6
	P.resize(n)
	C.resize(n)
	j.P = P
	j.C = C
	j.fl = fl
	j.pos = npos
	j.vel = nvel
	j.z = nz
	j.vz = nvz
	j.age = nage
	j.life = nlife
	j.ph = nph
	j.kr = nkr

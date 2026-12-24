## 小怪死亡碎块（docs/453 §8，用户 12-25「三条都做」）：倒地动作播完，身体裂成几大块，顺着受击方向抛出去、落地弹一下、陷进地里。
## 块是离线切好的（tools/gen_death_bits.py → art/fx/bits/bits_<主题>.png + data/death_bits.json），这里只贴图：
## 出手那一刻把落地时间算好，之后每帧按 g.t 直接求位置，不逐帧推进、不建节点；同一张图集连着画，一批交完。
## 只画：大小、方向按编号取哈希，不抽随机数。Boss 有自己的倒下演出，不走这里（data 里没有它们的条目）。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const A = preload("res://scripts/art.gd")
const DATA := "res://data/death_bits.json"
const CAP := 120         # 同屏块数上限：满了从最早的开始丢
const GRAV := 900.0      # 世界像素 / 秒²
const REST := 0.05       # 落定后停多久
const SINK := 0.12       # 陷进地里用多久
const TURN := 0.07       # 空中每翻 90° 的间隔

var g
var on := false
var _bits := {}
var _tex := {}           # 主题 → 图集
var _names := {}
var _q: Array = []       # [出手时刻, 图集, 图集里的格子, 起点 x, 落点 y, 起手高, 横速, 竖速, 落地用时, 弹起竖速, 停住用时, 每格大小, 翻面]
var _body := {}          # 怪编号 → 还在播的倒地帧条（终结技要它立刻碎时用）


func setup(game) -> void:
	g = game
	if Bal.v("fx/death_bits", 1.0) <= 0.0 or not FileAccess.file_exists(DATA):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not j is Dictionary:
		return
	_bits = j.bits
	_names = j.tex
	on = true
	var have = g.get("tex")
	for n in (_bits if have is Dictionary else {}):   # 本局主题的图集开局就读，第一只怪倒下时不卡
		if have.get(n) != null:
			_atlas(_bits[n].t)
			break


func has(name: String) -> bool:
	return on and _bits.has(name)


func _atlas(t: String) -> Texture2D:
	if not _tex.has(t):
		var tx: Texture2D = load("res://art/fx/bits/%s.png" % _names[t])
		for n in _bits:   # 本体进场时调过色的主题，碎块跟着调，和倒地的身体同一个颜色
			if _bits[n].t == t and A.pop_wanted(n):
				tx = A._pop_tex(tx)
				break
		_tex[t] = tx
	return _tex[t]


## 倒地帧条播到哪一帧碎（末尾几帧自己已经散没了的，提前碎）
func last_frame(name: String) -> int:
	return int(_bits[name].f)


func watch(e: Dictionary, f: Dictionary) -> void:
	if _body.size() > 160:
		for k in _body.keys():
			if float(_body[k].life) <= 0.0:
				_body.erase(k)
	_body[e.id] = f


## 终结技打死的：倒地动作不等播完，马上碎，抛得更远。已经碎过或没有倒地动作的，补三块
func hurry(e: Dictionary) -> void:
	var f = _body.get(e.id)
	if f != null and f.has("shatter"):
		f.life = minf(f.life, 0.02)
		f.shatter["hard"] = true
		return
	var n: String = str(e.tex) + "_death"
	if has(n):
		var sc: float = preload("res://scripts/data.gd").enemy_scale(e, g.t, g.PX) * A.enemy_pixel_scale(n)
		burst(e, n, (e.pos as Vector2) + Vector2(0, e.r * 0.8), sc, float(e.get("fx", 1.0)) < 0.0, true, 3)


func burst(e: Dictionary, name: String, origin: Vector2, sc: float, flip: bool, hard := false, most := 99) -> void:
	_body.erase(e.id)
	var b: Dictionary = _bits[name]
	var tx := _atlas(b.t)
	var ts: float = g.vfx.int_scale(sc) / float(b.d)   # 和倒地帧条同一口径：一格一样大
	var kb: Vector2 = e.get("kb", Vector2.ZERO)
	var push: float = clampf(kb.x * 0.35, -90.0, 90.0) * (1.4 if hard else 1.0)
	var base: float = e.pos.y + float(e.r) * 0.8 + 3.0
	var i := 0
	for c in b.c:
		if i >= most:
			break
		var h: int = hash(int(e.id) * 131 + i * 7 + (977 if most < 99 else 0))
		var u1: float = float(h & 255) / 255.0
		var u2: float = float((h >> 8) & 255) / 255.0
		var u3: float = float((h >> 16) & 255) / 255.0
		var ox: float = (-c[4] if flip else c[4]) * ts
		var gy: float = base + (u3 - 0.4) * 12.0
		var hgt: float = maxf(0.0, gy - float(c[3]) * ts * 0.5 - (origin.y + float(c[5]) * ts))
		var vx: float = push + ox * (4.5 if hard else 3.0) + (u1 - 0.5) * 70.0
		var vz: float = (110.0 if hard else 70.0) + 80.0 * u2
		var t1: float = (vz + sqrt(vz * vz + 2.0 * GRAV * hgt)) / GRAV
		var vz2: float = minf(95.0, sqrt(vz * vz + 2.0 * GRAV * hgt) * 0.36)
		_q.append([g.t, tx, Rect2(c[0], c[1], c[2], c[3]), origin.x + ox, gy, hgt, vx, vz, t1, vz2, t1 + 2.0 * vz2 / GRAV, ts, flip])
		i += 1
	if _q.size() > CAP:
		_q = _q.slice(_q.size() - CAP)


## 影子之后、人物之前（world 每帧调一次）：不盖人、不盖弹
func draw() -> void:
	if _q.is_empty():
		return
	var now: float = g.t
	var cv = g.wcv
	var off: Vector2 = g.draw_off
	var live: Array = []
	for b in _q:
		var t: float = now - b[0]
		var t2: float = b[10]
		if t < 0.0 or t >= t2 + REST + SINK:
			continue
		live.append(b)
		var x: float = b[3]
		var z := 0.0
		var turn := 0
		var dim := 1.0
		var src: Rect2 = b[2]
		var ts: float = b[11]
		var w: float = src.size.x * ts
		var h: float = src.size.y * ts
		var t1: float = b[8]
		if t < t1:
			x += b[6] * t
			z = b[5] + b[7] * t - 0.5 * GRAV * t * t
			turn = int(ceilf((t1 - t) / TURN)) & 3   # 倒着数：落地时正好转回正面
		else:
			x += b[6] * t1
			dim = 0.86
			if t < t2:
				var s: float = t - t1
				x += b[6] * 0.35 * s
				z = b[9] * s - 0.5 * GRAV * s * s
			else:
				x += b[6] * 0.35 * (t2 - t1)
				var k: float = (t - t2 - REST) / SINK
				if k > 0.0:   # 从底边往下陷：只少画底下几行，不缩、不透明
					src.size.y = ceilf(src.size.y * (1.0 - k))
					h = src.size.y * ts
					dim = 0.74
		var hw: float = h if (turn & 1) else w
		var hh: float = w if (turn & 1) else h
		var p := Vector2(x - hw * 0.5, b[4] - z - hh) + off
		p = (p / ts).round() * ts
		var fx: bool = b[12] != (turn == 2 or turn == 1)
		var fy: bool = turn == 2 or turn == 3
		cv.draw_texture_rect_region(b[1], Rect2(p, Vector2(-w if fx else w, -h if fy else h)), src, Color(dim, dim, dim), (turn & 1) == 1)
	_q = live


func clear() -> void:
	_q.clear()
	_body.clear()

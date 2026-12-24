extends RefCounted
## 场上的东西不许凭空出现、凭空没掉（用户 12-25「不要突然出现这种」，docs/spec/boss.md §9.1）。
## 冒出来：地面先拱起一汪水（萨米是雪）→ 0.3 秒里从里面站起来 → 水花落回去、合上。
## 没被打死就要拿走的：原地沉下去，同一汪水合上。
## 只管画面：位置、判定、几时能被打都不变。本体的升降走 world 认的 e.sfx_sink（负 = −几时开始冒）。
## 一般不用自己调：spawner.spawn_enemy 在镜头里刷的自动走 born，enemies.sweep_dead 收走的（不是打死的）自动走 swept。

const PRE := 0.1        # 水先拱起来多久，本体才冒头
const DOWN := 0.34      # 沉下去多久
const LIFE := 0.8
const GHOSTS := 14      # 同时最多几只在往下沉（清场时）
const SEA := [Color8(9, 24, 38), Color8(38, 84, 110), Color8(204, 236, 246)]      # 水窝、水边、沫子
const SNOW := [Color8(66, 82, 122), Color8(146, 168, 204), Color8(242, 249, 255)]
## 自己有出场画面的，不叠
const OWN := {"mimic": true, "vinebox": true, "chest": true, "knight": true}


static func _pal() -> Array:
	return SNOW if str(Cfg.theme_cur) == "sami" else SEA


static func _seen(g, p: Vector2) -> bool:
	return g.world != null and g.is_inside_tree() and g.world.view_rect(24.0).has_point(p)


## 从地里冒出来；delay = 再等几秒（前面还有别的画面时用）
static func up(g, o, delay := 0.0, big := 1.0) -> void:
	if not (o is Dictionary) or o.get("dead", false):
		return
	o["sfx_sink"] = -(g.t + PRE + delay)
	o["rise_cut"] = true
	well(g, o.pos, float(o.r) * big, delay, int(o.get("id", 0)))


## 不要自动的那一下（调用处自己有出场画面）
static func none(g, o: Dictionary) -> void:
	if not o.has("sfx_sink"):
		return
	o.erase("sfx_sink")
	o.erase("rise_cut")
	for i in range(g.fx.size() - 1, maxi(-1, g.fx.size() - 24), -1):
		if str(g.fx[i].kind) == "foe_well" and int(g.fx[i].sd) == int(o.get("id", 0)):
			g.fx.remove_at(i)
			return


## 沉下去：留一个影子似的本体在原地往下沉（真的那只已经不在了）
static func gone(g, o: Dictionary, big := 1.0) -> void:
	if o.has("gone_fx"):
		return
	o["gone_fx"] = true
	var b: Dictionary = o.duplicate()
	for k in ["partner", "owner", "decoy_of", "batch", "web", "eyes", "dc"]:
		b.erase(k)
	b["dcs"] = true
	b["rise_cut"] = true
	b["part"] = false
	b["flash"] = 0.0
	b["affix"] = ""
	b["weak"] = ""
	well(g, o.pos, float(o.r) * big, 0.0, int(o.get("id", 0)))
	g.fx[-1]["body"] = b


static func well(g, p: Vector2, r: float, delay := 0.0, sd := 0) -> void:
	var L: float = LIFE + delay
	g.fx.append({"kind": "foe_well", "pos": p + Vector2(0, r * 0.8), "r": clampf(r * 1.3, 15.0, 74.0), "life": L, "max": L,
		"delay": delay, "sd": sd, "col": Color.WHITE, "enemy": true})


static func born(g, o: Dictionary) -> void:
	if o.boss or o.chest or OWN.has(str(o.type)) or not _seen(g, o.pos):
		return
	up(g, o)


static func swept(g, o: Dictionary) -> void:
	if o.has("killed") or o.has("gone_fx") or o.get("chest", false) or o.has("root_p") or OWN.has(str(o.type)) or not o.has("tex") or not _seen(g, o.pos):
		return
	var n := 0
	for f in g.fx:
		if str(f.kind) == "foe_well" and f.has("body"):
			n += 1
	if n < GHOSTS or o.boss:
		gone(g, o)


static func _h(a: int, b: int) -> int:
	return absi((a * 73856093) ^ (b * 19349663) ^ 0x2f1b) % 1009


static func _ease(k: float) -> float:
	return 1.0 - (1.0 - k) * (1.0 - k)


## 地面那一汪（单位之下）
static func ground(w, f: Dictionary) -> void:
	var u: float = float(f.max) - float(f.life) - float(f.delay)
	if u < 0.0:
		return
	var pal: Array = _pal()
	var open: float = _ease(clampf(u / 0.13, 0.0, 1.0)) * (1.0 - _ease(clampf((u - 0.46) / (LIFE - 0.46), 0.0, 1.0)))
	var R: float = float(f.r)
	var c: Vector2 = (f.pos as Vector2).snapped(Vector2(2, 2))
	var sd: int = int(f.sd)
	var st: float = 2.0 if R < 34.0 else 4.0
	if open > 0.05:
		var ry: float = R * 0.46 * open
		var rows: int = int(ry / st)
		for i in range(-rows, rows + 1):
			var y: float = float(i) * st
			var k: float = sqrt(maxf(0.0, 1.0 - pow(y / maxf(1.0, ry + st * 0.5), 2.0)))
			var j: float = float(_h(sd, i) % 5) - 2.0
			var x0: float = snappedf(-R * open * k + j, 2.0)
			var x1: float = snappedf(R * open * k + float(_h(sd + 7, i) % 5) - 2.0, 2.0)
			_row(w, c, x0, x1, y, st, Color(pal[0], 0.82))
			var e: float = 4.0 if absi(i) < rows else (x1 - x0) * 0.5
			_row(w, c, x0 - 2.0, x0 + e, y, st, Color(pal[1], 0.95))
			_row(w, c, x1 - e, x1 + 2.0, y, st, Color(pal[1], 0.95))
	# 沫子：贴着水边推出去，前面（下边）多、后面少，长短不一，越推越碎
	var push: float = _ease(clampf((u - 0.04) / 0.5, 0.0, 1.0))
	var fa: float = 1.0 - clampf((u - 0.34) / 0.4, 0.0, 1.0)
	if fa <= 0.0:
		return
	for i in 15:
		var h: int = _h(sd + 31, i)
		var a: float = (0.12 + 0.76 * float(h % 97) / 97.0) * PI if i < 10 else (1.1 + 0.8 * float(h % 97) / 97.0) * PI
		if float(h / 97) / 11.0 > fa + 0.25:
			continue
		var rr: float = R * (0.55 + 0.6 * push + 0.16 * float(h / 13 % 7) / 7.0)
		var p: Vector2 = c + Vector2(cos(a) * rr, sin(a) * rr * 0.48).snapped(Vector2(2, 2))
		var L: float = 2.0 * float(1 + h / 7 % (4 if i % 3 else 2))
		_row(w, p, -L, L, 0.0, 2.0, Color(pal[2], (0.95 if i % 4 else 0.6) * minf(1.0, fa * 1.6)))


static func _row(w, c: Vector2, x0: float, x1: float, y: float, s: float, col: Color) -> void:
	w.tb_quad(c + Vector2(x0, y), c + Vector2(x1, y), c + Vector2(x1, y + s), c + Vector2(x0, y + s), col)


## 单位之上：往下沉的本体、溅起来的水点
static func top(w, f: Dictionary) -> void:
	var u: float = float(f.max) - float(f.life) - float(f.delay)
	if u < 0.0:
		return
	var b = f.get("body")
	if b is Dictionary and u < DOWN:
		b["sfx_sink"] = clampf(pow(u / DOWN, 1.4), 0.01, 0.97)
		w.draw_enemy(b)
	var t0: float = PRE if b == null else 0.12
	if u < t0 or u > t0 + 0.6:
		return
	var pal: Array = _pal()
	var R: float = float(f.r)
	var sd: int = int(f.sd)
	var n: int = 7 + int(R / 8.0)
	for i in n:
		var h: int = _h(sd + 101, i)
		var t: float = u - t0 - 0.012 * float(h % 6)
		if t < 0.0:
			continue
		var up_v: float = (90.0 + 1.5 * R) + float(h % 90)
		var z: float = up_v * t - 330.0 * t * t
		if z < 0.0:
			continue
		var a: float = TAU * float(h % 211) / 211.0
		var d: float = R * (0.35 + 0.35 * float(h / 5 % 9) / 9.0) + t * (26.0 + float(h / 3 % 46))
		var p: Vector2 = ((f.pos as Vector2) + Vector2(cos(a) * d, sin(a) * d * 0.5 - z)).snapped(Vector2(2, 2))
		var s: float = 4.0 if h % 5 == 0 else 2.0
		_row(w, p, -s * 0.5, s * 0.5, 0.0, s + (2.0 if h % 3 == 0 else 0.0), pal[2] if h % 4 else pal[1])

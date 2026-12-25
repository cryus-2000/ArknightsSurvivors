extends RefCounted
## 双王倒下以后的收场（docs/448 §10.10，跟旋钮 boss/twin_canon 走；缺省 0 = 现状：倒下帧条末尾是空格，人一帧没掉）。
## 公共的倒下帧条（combat.kill 放的那条）演到最后一个实格就收住，接着这里演：哈兰从头和背后烧成黑灰，路加塌成一堆沙；手里的兵器同时落下来，
## 转到尖朝下插进地里，一直插着（原来是人没了一阵子，兵器从半空冒出来砸下）。
## 贴图 fx/twin/fall.png 由 tools/sami_twin_fall_gen.py 从最后那个实格烘出来，下面几个常量和那边核对，两边要一起改。
## 只画，不碰判定，也不抽随机数。twin_canon 每次当参数传进来，不存：两边互相存着会成环，退出时漏资源。

const FD = preload("res://scripts/render/frame_dst.gd")

const PX := 2.0
const FR := Vector2(132, 112)     # 散掉的一格（美术像素）
const ORG := Vector2(94, 104)     # 格里脚下的原点
const N := 10
const DT := 0.06
const SP := 78.0                  # 兵器转着的一格，原点在正中
const DROP := 0.3                 # 兵器从离手到插住（秒）
const OF := {                     # cut 倒下帧条前几格是实的，row 散掉的第几行，x / n 兵器那几格从哪起、几格，c 离手时兵器中心离脚下多远，pin 插住以后中心多高，hop 离手先往上颠多快
	"khan": {"nm": "e_sami_khan_death", "cut": 7.0, "row": 0, "x": 0.0, "n": 5, "c": Vector2(74.5, -132.0), "pin": -52.0, "hop": 170.0},
	"lion": {"nm": "e_sami_lion_death", "cut": 6.0, "row": 1, "x": 390.0, "n": 4, "c": Vector2(-19.0, -109.5), "pin": -45.0, "hop": 190.0},
}

var g
var tx: Texture2D
var downs: Array = []    # {who, p 脚下, fl 朝左, f 还在演的倒下帧条（演完 = null）, t0 几时开始散（−INF = 早就插着了）, to 兵器插在哪, hit 插住那一下放过没有}
var alive := 0
var look := -1.0         # 刚倒下一位：找他的倒下帧条找到几时


func _init(game) -> void:
	g = game


## 倒下那位的兵器插住没有，插在哪；还没插住返回 null
func pinned(who: String):
	for d in downs:
		if d.who == who and d.f == null and g.t >= float(d.t0) + DROP:
			return d.to
	return null


## 每帧先走一遍：有人刚倒下就把他那条倒下帧条接过来
func watch(canon, now: float) -> void:
	if not downs.is_empty() and downs.any(func(d): return d.t0 != -INF and d.t0 != INF and now < float(d.t0)):   # 重开一局，上一局留下的
		downs.clear()
	var n := 0
	for b in g.bosses:
		if not b.dead and OF.has(str(b.type)):
			n += 1
	if n == 2:
		downs.clear()
	if n < alive:
		look = now + 0.3
	alive = n
	if now <= look and look - now <= 0.3:
		for f in g.fx:
			if str(f.get("kind", "")) != "sprite" or f.has("twin_fall"):
				continue
			for who in OF:
				var o: Dictionary = OF[who]
				if str(f.name) == o.nm:
					f["twin_fall"] = true
					f.erase("shatter")   # 末格是空的，公共碎屑只撒得出几粒点
					var over: float = float(f.max) - float(o.cut) / float(f.get("fps", g.V6_FRAMES[o.nm][1]))
					f.max = float(f.max) - over
					f.life = float(f.life) - over
					downs.append({"who": who, "p": f.pos, "fl": bool(f.get("flip", false)), "f": f, "t0": INF, "to": _spot(canon, f.pos), "hit": false})
	var fd: Dictionary = canon.fallen()
	if not fd.is_empty() and now - float(fd.t0) > 2.8 and not downs.any(func(d): return d.who == fd.who):   # 没赶上看他倒下（没在画）：直接插着
		downs.append({"who": fd.who, "p": canon.foot(fd), "fl": false, "f": null, "t0": -INF, "to": canon.foot(fd), "hit": true})


## 兵器插在哪：脚下；两位倒在一处就错开
func _spot(canon, p: Vector2) -> Vector2:
	var q: Vector2 = canon.clear_of_camp(p)
	for d in downs:
		var v: Vector2 = q - (d.to as Vector2)
		if absf(v.x) < 46.0 and absf(v.y) < 50.0:
			q.x = float(d.to.x) + (46.0 if v.x >= 0.0 else -46.0)
	return q


## front = 单位上面那一遍（散着的身子、落着的兵器、挡住队长时的插地兵器）；up = 插着的还露出几成（最后沉回去）
func draw(canon, front: bool, now: float, up: float) -> void:
	if downs.is_empty():
		return
	if tx == null:
		tx = load("res://themes/sami/fx/twin/fall.png")
	for d in downs:
		var gold: bool = d.who == "lion"
		if d.f != null:
			if float(d.f.life) > 0.0:
				continue
			d.f = null
			d.t0 = now
			var s: float = -1.0 if d.fl else 1.0
			if gold:   # 沙落地摊开那一刻再扬
				canon.roll("sand", d.p + Vector2(-22, -2), Vector2(-34, -3), 0.34)
				canon.roll("sand", d.p + Vector2(20, 2), Vector2(30, 2), 0.38)
			else:
				canon.roll("smoke", d.p + Vector2(-16 * s, -2), Vector2(-44 * s, -4), 0.1)
				canon.roll("smoke", d.p + Vector2(8 * s, 3), Vector2(-26 * s, 2), 0.2)
				canon.roll("smoke", d.p + Vector2(-30 * s, 1), Vector2(-52 * s, 0), 0.32)
		var o: Dictionary = OF[d.who]
		var u: float = now - float(d.t0)
		var m: Color = canon._lit(d.p)
		if front and u < float(N) * DT:
			FD.blit(g.wcv, tx, Rect2(FR * Vector2(int(u / DT), o.row), FR), d.p, FR * PX, ORG / FR, d.fl, m)
		if u < DROP:
			var k: float = u / DROP
			if not front:
				g.vfx.shadow(d.to, 0.6 + 0.6 * k, 0.4 + 0.6 * k)
				continue
			var a: Vector2 = d.p + Vector2(o.c.x * (-1.0 if d.fl else 1.0), o.c.y)
			var b: Vector2 = d.to + Vector2(0.0, o.pin)
			var grav: float = 2.0 * (b.y - a.y + float(o.hop) * DROP) / (DROP * DROP)
			var q := Vector2(lerpf(a.x, b.x, k), a.y - float(o.hop) * u + 0.5 * grav * u * u)
			FD.blit(g.wcv, tx, Rect2(float(o.x) + SP * float(int(k * float(o.n))), FR.y * 2.0, SP, SP), (q / PX).round() * PX, Vector2(SP, SP) * PX, Vector2(0.5, 0.5), d.fl, m)
			continue
		if not d.hit and not front:   # 插进去那一下
			d.hit = true
			canon.roll("sand", d.to + Vector2(12.0 if d.fl == gold else -12.0, 2), Vector2(26.0 if d.fl == gold else -26.0, 3))   # 只往一边溅，另一边是散着的身子
			g.world.kick(Vector2.DOWN, 2, 0.08)
			if gold:
				canon.star(d.to + Vector2(0, -92))
		if canon._behind(d.to, 34.0) != front:
			continue
		if front:
			m.a = 0.6
		var w: float = 2.0 if u > DROP + 0.03 and u < DROP + 0.18 and int((u - DROP) / 0.04) % 2 == 1 else 0.0   # 颤两下
		canon._spr("arms", 1 if gold else 0, d.to + Vector2(w, 0.0), Vector2(20, 72), m, false, up)

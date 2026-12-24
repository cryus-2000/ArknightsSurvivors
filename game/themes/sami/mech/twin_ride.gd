extends RefCounted
## 双王决胜换形态里没人骑着的那几下（docs/448 §10.10，旋钮 boss/twin_form，缺省 0）：一位倒下，剩下那位举兵器把坐骑叫来——
## 哈兰的黑鳞甲红毛马从一溜黑烟里跑出来，路加的狮子从扬起的沙里跑出来，跑到跟前主人翻身上去；主人倒下以后它自己跑开，散进烟 / 沙里。
## 依据是两位的官方图：可汗骑马冲锋，路加骑狮。帧条由 tools/sami_mount_gen.py 出（<本体>_ride_steed）；骑着的整套是本体帧条，由 twin.gd 换。
## 只画，不碰判定，也不抽随机数。twin_canon（烟、沙都借它的）每次当参数传进来，不存：两边互相存着会成环，退出时漏资源。

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")

const Art = preload("res://scripts/art.gd")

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
const DARK := Color(0.09, 0.08, 0.1)
const GREY := Color(0.34, 0.33, 0.36)

var g
var coming := {}           # {who, foot 停在哪（脚下）, s 朝哪边跑（1 右 / −1 左）, t1 哪一刻到, n 已经扬了几团}
var going := {}            # {who, foot, s, t0, n}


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


## 单位下面那一遍。canon = twin_canon（借它滚烟沙）
func ground(canon, w, now: float) -> void:
	for b in g.bosses:   # 骑着的那位：四条腿底下再铺一片影子
		if not b.dead and str(b.get("tex", "")).ends_with("_ride"):
			g.vfx.shadow(b.pos + Vector2(0, float(b.r) * 0.8), SHADOW)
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

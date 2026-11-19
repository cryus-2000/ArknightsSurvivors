## 令转平面（docs/370 v3「笔下生龙」，fx/px_plane = 1）：fx_pxplane.gd 按 id 转来的一节，单独成文件。
## v3（11-18 用户：v2「突然出现的线好奇怪」「照原作的样子用我们自己的想法重构」；普攻「法术飞弹的感觉、抛物线、大一点」）：
## 主形全部是运行时一笔一笔写出来的像素毛笔（render/ling_brush.gd）：起笔顿、行笔、收笔出锋 / 回锋、断毛飞白，逐拍长出来；墨团从里往外晕开；
## 浓墨 / 中墨 / 淡墨三档实色，上沿一格青、下沿一格墨边；金只给提灯与金星。原作（ling.ab）只作形和节奏的蓝本：
##   普攻 = 墨团裹金灯芯的法术飞弹（青色水洗外晕，抛物线，拖墨点、往下滴墨）→ 落点书法「点」+ 墨珠 + 金星；
##   龙出场 = 一大滴墨晕开、龙从墨里升起；散去 = 化墨、干成飞白、青光回灯；S1 扑咬 = 一撇一捺交叉；S2 起手 = 一笔钩（三种字形轮换），
##   鸣瑟 = 头顶三短横「弦纹」+ 墨团 + 脚下一笔绕身墨圈；S3 = 龙化墨贴地淌向弦惊（路径错开）+ 金色笔圈 + 一圈「点」，剑痕 = 一笔弧 + 一笔折；
##   周身剑气 = 一圈小「点」；浮白 = 一笔金色暖圈；连携 = 一个大「点」落下、清平从墨里扑出。
## v4（11-18 用户确认：v3 太细看不清、没有墨的感觉；参考原皮实机 Claude outputs/ling_canon_fx_ref_default_1118.png，皮肤版参考作废）：开关 fx/ling_v4（缺省 1，0 = v3 对照）——
##   粗笔大块（主笔宽 8–16 世界像素）、墨下往下垫 1–2 格纸色晕、墨迹停 0.6–1.2 秒再分档淡；
##   普攻：逍遥调墨弹 = 一道青色小光弹（原皮），落点地上墨溅；墨击 / 剑痕 = 粗笔；龙出手时龙身边地上留炭黑墨溅；
##   S3 弦惊出手 = 招牌月牙墨弧（外浓墨 → 内青，跨 2–3 格，两处同挥、几道叠成圆，LB.crescent）。
## 只画：读玩法状态（o.shots、o.gn.drink、召唤物位置 / 朝向），不往玩法字典里写画面键，不取玩法随机数。
## v5（11-18 用户「墨太拼接、浮在表面」→ 通过后「继续补上」，docs/370 §11）：开关 fx/ling_v5（缺省 1）——
##   贴地的墨全部改成洇进地面（LB.seep 墨团 / LB.seep_path 墨路：半透明压暗、逐拍洇开、宽窄随机、两侧毛细），画在地面贴花层（draw_ground：单位、影子、掉落之下，地砖之上）；
##   空中的笔画改半透明「甩墨」（pal inkair）；墨色按光照偏（LB.light_at / lit_cols：暗处更沉、提灯 / 灯标照到的地方染上光色）；同处 0.5 秒内不叠第二团洇墨。
## v6（11-19 用户「现在的墨你不觉得又看不见了吗」，开关 fx/ling_v6 缺省 1，0 = v5 对照；先改普攻落点、龙出手、S3 墨弧三处）：
##   墨芯实（0.9，接近纯墨）、只有洇开的外缘半透；朝光一侧沿轮廓断续 1 格亮青湿光（LB._seep_finish ldir）；令脚下一片暖光（提灯照地，墨落在亮地上）；
##   刚落墨那 0.2 秒几粒亮青溅点（spk），之后只剩墨。
## v7（11-19 用户在 v6 后定「全用墨弧画法」，开关 fx/ling_v7 缺省 1，0 = v6 对照；先改普攻落点、墨击、龙出手三处）：
##   主形都照 S3 月牙墨弧（LB.crescent v7：深墨大块 + 不规则亮青笔边、起笔顿收笔出锋、后半段飞白，外缘随机不成圈），明显放大；
##   普攻落点 = 三瓣墨弧围成的墨花（中心往敌群外侧挪）；墨击 = 横扫的墨弧（沿扫过的轨迹）；龙出手 = 龙尾甩出的一道墨弧；地上洇墨降为小一号的余痕。
## v7 三调签名（11-19 用户「不同技能之间的区别看着不明显」，docs/370 §14；配色不变，靠形状和节奏拉开）：
##   清平调（守、近身）= 短重的「顿笔」点印（_stamp，三下顿 - 顿 - 顿）+ 清平龙身前一道贴地墨弧护盾；
##   逍遥调（远程、鸣瑟）= 细长上挑的「提」（_ti）+ 一道颤三下的弦线（_string，振幅 1 → −0.55 → 0.25 逐拍换）；
##   弦惊调（剑）= 大月牙墨弧 + 剑痕直线。三条龙：清平盖印 + 护盾弧、逍遥弦线、弦惊月牙 + 直线。
## 三调两极（11-19 用户「清平和逍遥的区别是不是不太明显」→ 靠剪影和轻重分，眯眼也分得出：一堆黑块 vs 一堆青线）：
##   清平 = 重、近、低、块：实心毛边墨印（LB.seal 方 / 圆，青只一角 1–2 格），贴地、离令近、密集成片，落印那一拍放大 1.25 倍再回缩（pop）；护盾弧宽而矮贴地；
##   逍遥 = 轻、远、高、线：青为主的细长线（slash teal），弦线贴着弹道在空中飘、颤三下，上挑的提笔，几乎没有墨团（不洇墨）。
## 层：gd 贴地 / up 立起（按 gy 排进单位层）/ over 盖在单位上。
extends RefCounted

const Pxp = preload("res://scripts/render/fx_pxplane.gd")
const Bal = preload("res://scripts/core/balance.gd")
const VisGrowth = preload("res://scripts/characters/blocks/vis_growth.gd")
const ArtS = preload("res://scripts/art.gd")
const LB = preload("res://scripts/render/ling_brush.gd")
const BatchCanvas = preload("res://scripts/characters/batch_canvas.gd")

const TEAL0 := Color("#2a7f99")
const TEAL := Color("#6bdcf2")
const TEAL_HI := Color("#c8f4ff")
const LAMP := Color("#ffb85c")
const LAMP_HI := Color("#ffe2a8")
const LAMP_DK := Color("#b8642a")
const GOLD := Color("#ffcf6a")

const RT_MAX := 220        # 运行时件总数上限（满了丢最早的）
const LAMP_MAX := 12       # 同屏头顶小灯至多 12 盏
const BIND_MAX := 10       # 同屏束缚墨圈至多 10 个
const BITE_BEAT := 3       # 同一拍（1/15 秒）至多 3 处咬痕
const MING_BEAT := 4       # 同一拍至多 4 处弦纹
const DEATH_STRIP := {"qp": "op_ling_soul1_death", "mo_qp": "op_ling_soul1_death", "xy": "op_ling_soul2_death", "xy2": "op_ling_soul2_death", "mo_xy": "op_ling_soul2_death",
	"xj": "op_ling_soul3_death", "xj2": "op_ling_soul3_death_02", "mo_xj": "op_ling_soul3_death"}

var _parent: WeakRef
var r:
	get:
		return _parent.get_ref()
var g
var R   # fx_recipe（颗粒 / 照地光）
var _rt: Array = []
var _lamps := {}           # 敌人 id → {e, t0, t1}
var _binds := 0
var _flash := {}           # 干员 id → 提灯一闪的时刻
var _beat := {}
var _step_fr := -1
var _hook_i := 0           # S2 起手的钩：三种字形轮换
var _head := {}            # 法术飞弹弹头模板（按档）：{halo, core}；dab 尾迹墨点三档；drop 逍遥墨珠
var _drop_tk := -1
var _s3_t0 := -99.0       # v4：宁作吾开启时刻（水面光圈逐拍写出）
var _halo := {}           # v4：水面光圈笔画（以原点为中心，画时平移到令脚下）
var _spiral := {}         # v4：龙头上的祥云旋纹
var _v5on := false         # v5 开着（每帧 _step 更新）：贴地墨画在地面贴花层
var _v6on := false         # v6 开着：芯实边透 + 湿光 + 提灯暖光池
var _v7on := false         # v7 开着：主形全用墨弧
var _pool := {}            # v6 提灯暖光池（以原点为中心的格子，画时平移到令脚下）
var _lo: WeakRef = null    # 令（光照取她的提灯）


func _init(px) -> void:
	_parent = weakref(px)
	g = px.g
	R = load("res://scripts/render/fx_recipe.gd").of(g)
	for t in 3:   # 弹头：青色水洗外晕（实色分层）+ 浓墨墨团 + 金灯芯（画时补）
		var hr: float = [16.0, 18.0, 21.0][t]
		_head[t] = {"halo": LB.blot(Vector2.ZERO, hr, {"flat": 0.9, "sats": 0, "seed": 7 + t, "pal": "wash", "rim": false}),   # 11-18 用户：普攻不要外圈描边
			"core": LB.blot(Vector2.ZERO, hr * 0.62, {"flat": 0.95, "sats": 2, "seed": 17 + t, "rim": false})}
	_head["dab"] = [LB.blot(Vector2.ZERO, 8.0, {"flat": 0.8, "sats": 0, "seed": 31}), LB.blot(Vector2.ZERO, 6.0, {"flat": 0.8, "sats": 0, "seed": 32}),
		LB.blot(Vector2.ZERO, 4.0, {"flat": 0.8, "sats": 0, "seed": 33})]
	_head["drop"] = LB.blot(Vector2.ZERO, 7.0, {"flat": 1.0, "sats": 0, "seed": 41})
	for t2 in 3:   # v4 墨弹：大墨团（垫纸色底晕）+ 金芯；尾迹是炭黑墨烟（大墨点 + 底晕）
		_head["v4_%d" % t2] = LB.blot(Vector2.ZERO, [12.0, 14.0, 16.0][t2], {"flat": 0.9, "sats": 3, "seed": 51 + t2, "rim": false})   # 弹头不描边、不垫底（用户 11-18）
	_head["v4_dab"] = [LB.blot(Vector2.ZERO, 11.0, {"flat": 0.8, "sats": 1, "seed": 61, "rim": false}),
		LB.blot(Vector2.ZERO, 8.0, {"flat": 0.8, "sats": 1, "seed": 62, "rim": false}), LB.blot(Vector2.ZERO, 5.0, {"flat": 0.8, "sats": 0, "seed": 63, "rim": false})]


# ================================================================ 小工具

func _sn(p: Vector2) -> Vector2:
	return Pxp._snap(p)


func _px(ci, p: Vector2, c: Color) -> void:
	ci.draw_rect(Rect2(_sn(p), Vector2(g.PX, g.PX)), c)


func _blk(ci, p: Vector2, w: float, h: float, c: Color) -> void:
	ci.draw_rect(Rect2(_sn(p), Vector2(w * g.PX, h * g.PX)), c)


func _glow(p: Vector2, c: Color) -> void:
	if g.optical_on and r._emit_n < Pxp.EMIT_CAP:
		r._emit_n += 1
		g.glow_next.append([_sn(p), g.PX, Color(c, (Bal.v("fx/px_plane_emit", 0.8) * float(g.world.lf_emit_k)))])


func _h(p: Vector2, k: int) -> float:
	return Pxp.Fxr_h(int(p.x * 7.0 + p.y * 13.0) + k * 31)


func _seed(p: Vector2, k: int) -> int:
	return int(p.x * 7.0) * 92821 + int(p.y * 13.0) * 31 + k * 7919 + int(g.t * 15.0)


func _beat_n(key: String) -> int:
	var tk: int = int(floor(g.t * 15.0))
	var b: Array = _beat.get(key, [-1, 0])
	if int(b[0]) != tk:
		b = [tk, 0]
	b[1] = int(b[1]) + 1
	_beat[key] = b
	return int(b[1])


func _add(it: Dictionary) -> void:
	if not it.has("t0"):
		it["t0"] = g.t
	if not it.has("cc") and it.has("br"):   # 光照取样点：笔画中段
		var q: PackedVector2Array = it.br.q
		it["cc"] = q[(q.size() / 12) * 6] if q.size() >= 6 else Vector2.ZERO
	if _rt.size() >= RT_MAX:
		var old: Dictionary = _rt.pop_front()
		if old.get("bind", false):
			_binds -= 1
	_rt.append(it)


## v5 开关（缺省开；--bal=fx/ling_v5=0 出 v4 对照）：墨洇进地面（半透明压暗、逐拍洇开、无规则水痕圈）、墨从龙身甩出、墨弧半透明
func _v5() -> bool:
	var on: bool = _v4() and Bal.v("fx/ling_v5", 1.0) > 0.0
	LB.halo_on = not on
	_v5on = on
	_v6on = on and Bal.v("fx/ling_v6", 1.0) > 0.0
	_v7on = _v6on and Bal.v("fx/ling_v7", 1.0) > 0.0
	return on


## v7 墨弧件（立起层，按 gy 排进单位层）：c 圆心、ang 朝向、r 半径、thick 最厚、span 张角；半径 < 60 用 2 像素格（细一点）
func _arc(c: Vector2, ang: float, r: float, thick: float, span: float, sd: int, gy: float, flip: bool, hold := 0.3, t0 := -1.0, ex := {}) -> void:
	if _beat_n("v7arc") > 8 and not ex.get("must", false):
		return
	var it := {"k": "br", "br": LB.crescent(c, ang, r, thick, span, {"seed": sd, "flip": flip, "v5": true, "v6": true, "v7": true, "sy": float(ex.get("sy", 0.72)),
		"cell": 2.0 if r < 60.0 else 4.0}), "grow": float(ex.get("grow", 0.13)), "hold": hold, "dry": 0.35, "ly": str(ex.get("ly", "up")), "gy": gy,
		"life": float(ex.get("grow", 0.13)) + hold + 0.45, "cc": c, "nolit": true}   # 主形是纯墨 + 青边，不按光照染（染暖了读不出墨）
	if t0 >= 0.0:
		it["t0"] = t0
	if ex.get("bind", false):
		it["bind"] = true
	_add(it)


## 清平「顿笔」点印：沿 ang 一笔短而重的点（起笔顿、出锋短），青边在一侧；size = 长（世界像素）
func _stamp(c: Vector2, ang: float, size: float, sd: int, gy: float, t0 := -1.0) -> void:
	var it := {"k": "br", "br": LB.seal(c, size, {"seed": sd, "shape": "sq" if sd % 3 != 0 else "round", "rot": (_h(c, 3) - 0.5) * 0.5}), "grow": 0.001, "hold": 0.45, "dry": 0.4,
		"ly": "gd", "gy": gy, "life": 0.9, "cc": c, "nolit": true, "pop": 1.25}   # 实心墨印贴地（地面层，在单位之下）
	if t0 >= 0.0:
		it["t0"] = t0
	_add(it)


## 逍遥「提」：从 a 往 b 细长上挑的一笔（略带弧），2 拍写完
func _ti(a: Vector2, b: Vector2, w: float, sd: int, gy: float, t0 := -1.0) -> void:
	var nv: Vector2 = (b - a).orthogonal().normalized() * a.distance_to(b) * 0.12
	var it := {"k": "br", "br": LB.slash([a, a.lerp(b, 0.5) + nv, b], w, {"seed": sd, "side": -1.0 if b.x < a.x else 1.0, "poly": false, "teal": true, "cell": 2.0}),
		"grow": 0.13, "hold": 0.25, "dry": 0.35, "ly": "over", "gy": gy, "life": 0.8, "nolit": true}   # 逍遥青线飘在空中（盖在单位上）
	if t0 >= 0.0:
		it["t0"] = t0
	_add(it)


## 逍遥「弦」：a → b 一道细弦线，颤三下（振幅 amp → −0.55 amp → 0.25 amp，每拍换一次），最后一下留一会儿再干
func _string(a: Vector2, b: Vector2, amp: float, w: float, sd: int, gy: float, t0: float) -> void:
	var nv: Vector2 = (b - a).orthogonal().normalized()
	for k in 3:
		var A: float = amp * [1.0, -0.55, 0.25][k]
		var pts: Array = []
		for i in 15:
			var u: float = float(i) / 14.0
			pts.append(a.lerp(b, u) + nv * A * sin(u * PI) * (1.0 + 0.35 * sin(u * TAU * 1.5 + float(k))))
		var last: bool = k == 2
		_add({"k": "br", "br": LB.slash(pts, w, {"seed": sd + k, "side": 1.0, "teal": true, "poly": true, "cell": 2.0}), "grow": 0.07 if k == 0 else 0.001,
			"hold": 0.25 if last else 0.05, "dry": 0.3 if last else 0.02, "ly": "over", "gy": gy, "life": (0.6 if last else 0.13), "t0": t0 + 0.067 * float(k), "nolit": true})


## 逍遥弦线沿任意折线（弹道后半段）：每点按法线方向颤三下（振幅 amp → −0.55 → 0.25），中段最大、两头收住
func _string_path(base: Array, amp: float, w: float, sd: int, gy: float, t0: float) -> void:
	var n: int = base.size()
	for k in 3:
		var A: float = amp * [1.0, -0.55, 0.25][k]
		var pts: Array = []
		for i in n:
			var u: float = float(i) / float(n - 1)
			var tg: Vector2 = ((base[mini(n - 1, i + 1)] as Vector2) - (base[maxi(0, i - 1)] as Vector2)).normalized()
			pts.append((base[i] as Vector2) + tg.orthogonal() * A * sin(u * PI))
		var last: bool = k == 2
		_add({"k": "br", "br": LB.slash(pts, w, {"seed": sd + k, "side": 1.0, "teal": true, "poly": true, "cell": 2.0}), "grow": 0.07 if k == 0 else 0.001,
			"hold": 0.25 if last else 0.05, "dry": 0.3 if last else 0.02, "ly": "over", "gy": gy, "life": (0.6 if last else 0.13), "t0": t0 + 0.067 * float(k), "nolit": true})


## v7 墨弧笔触线件（LB.slash）：剑痕、逍遥长横、S2 起手钩、合龙墨流；ly 缺省 up（gy 排序），poly = 折线
func _sl(pts: Array, w: float, sd: int, ly: String, gy: float, side: float, grow := 0.13, hold := 0.3, t0 := -1.0, poly := true) -> void:
	var it := {"k": "br", "br": LB.slash(pts, w, {"seed": sd, "side": side, "poly": poly, "v5": true, "v6": true, "cell": 2.0 if w < 30.0 else 4.0}),
		"grow": grow, "hold": hold, "dry": 0.35, "ly": ly, "gy": gy, "life": grow + hold + 0.45, "nolit": true}
	if t0 >= 0.0:
		it["t0"] = t0
	_add(it)


## 朝光方向（屏幕坐标，从 c 指向最近的光源）：令的提灯（260 内）、队长提灯光池、点燃的灯标；都不在附近 = 缺省左上
func _ldir(c: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := INF
	var o = _lo.get_ref() if _lo != null else null
	if o != null and o.pos != Vector2.INF:
		var lp: Vector2 = _lantern(o) + Vector2(0, 30)
		if lp.distance_to(c) < 260.0:
			best = lp
			bd = lp.distance_to(c) / 260.0
	var Lm = g.get("lamp_light")
	if Lm != null and Lm.visible and Lm.enabled:
		var rr: float = 64.0 * Lm.texture_scale * 0.84
		var dd: float = Lm.global_position.distance_to(c) / maxf(1.0, rr)
		if dd < 1.0 and dd < bd:
			best = Lm.global_position + Vector2(0, 20)
			bd = dd
	var bs = g.get("beacons")
	if bs is Array:
		for b in bs:
			if b.get("lit", false) and not b.get("dead", false):
				var bp: Vector2 = b.get("pos", Vector2.ZERO)
				var d2: float = bp.distance_to(c) / (float(b.get("r", 70.0)) * 2.9)
				if d2 < 1.0 and d2 < bd:
					best = bp
					bd = d2
	if best == Vector2.INF or best.distance_to(c) < 6.0:
		return Vector2(-0.7, -0.7)
	return (best - c).normalized()


## 洇墨件（贴地层）：落点先一个浓点，4 拍洇开，停 hold 再分档淡；靠近令的提灯墨色微暖
func _seep(_o, c: Vector2, rr: float, seed: int, hold: float, extra := {}, v6 := false) -> void:
	for it0 in _rt:   # 命中墨团不叠（vreview / 用户）：0.5 秒内同一处已有洇墨就不再洇第二团（半透明叠起来会变成一块死黑）
		var r0: float = float(it0.get("sr", 0.0))
		if r0 > 0.0 and g.t - float(it0.t0) < 0.5 and (it0.cc as Vector2).distance_to(c) < maxf(rr, r0) * 0.55:
			return
	if _beat_n("seep") > 6:
		return
	var sopt := {"seed": seed}
	if v6 and _v6on:   # v6：芯实边透 + 朝光一侧湿光；刚落下 0.2 秒几粒亮青溅点
		sopt["v6"] = true
		sopt["ldir"] = _ldir(c)
		_add({"k": "spk", "ly": "over", "c": c, "r": rr * 0.7, "sd": seed, "life": 0.2, "t0": float(extra.get("t0", g.t))})
	var it := {"k": "br", "br": LB.seep(c, rr, sopt), "grow": 0.3, "hold": hold, "dry": 0.6, "ly": "gd", "life": 0.3 + hold + 0.7, "cc": c, "sr": rr}
	it.merge(extra, true)
	_add(it)


## v4 开关（缺省开；--bal=fx/ling_v4=0 出 v3 对照）
func _v4() -> bool:
	var on: bool = Bal.v("fx/ling_v4", 1.0) > 0.0
	LB.wash_on = on   # v4c 墨晕（11-18 用户「太实了，没有墨的感觉」）
	return on


## v4：粗笔 + 纸色底晕 + 停留更久（hold 至少 lo 秒、干 0.45 秒分三档）
func _thick(opt: Dictionary) -> Dictionary:
	if _v4():
		opt["base"] = true
	return opt


## 一笔毛笔件：pts 贝塞尔控制点（opt.poly = 折线）；grow 写完用时、hold 停、dry 干；ly 层；extra 并进件里（gy / t0 …）
func _stroke(pts: Array, w0: float, w1: float, opt: Dictionary, grow: float, hold: float, dry: float, ly: String, extra := {}) -> void:
	if _v5() and str(opt.get("pal", "ink")) == "ink":
		if ly == "gd":   # v5：贴地的笔画 → 洇进地面的墨路（地面贴花层）
			var sp := {"seed": int(opt.get("seed", 1)), "poly": bool(opt.get("poly", false))}
			var hd: float = maxf(hold, 0.6)
			var dr: float = maxf(dry, 0.5)
			var gw: float = maxf(0.2, grow)
			var it := {"k": "br", "br": LB.seep_path(pts, maxf(6.0, maxf(w0, w1) * 1.3), sp), "grow": gw, "hold": hd, "dry": dr, "ly": "gd", "life": gw + hd + dr + 0.1}
			it.merge(extra, true)
			_add(it)
			return
		opt["pal"] = "inkair"   # 空中的笔画：半透明甩墨
	if _v4() and not opt.has("base"):   # v4 推到全部招式：没专门调过的笔画统一加粗 1.6 倍、至少停 0.45 秒、干 0.4 秒（墨击 / 剑痕 / 落点已单独调过，带 base 标记，不再放大）
		w0 = maxf(6.0, w0 * 1.6)
		w1 = maxf(4.0, w1 * 1.6)
		hold = maxf(hold, 0.45)
		dry = maxf(dry, 0.4)
	var it := {"k": "br", "br": LB.stroke(pts, w0, w1, opt), "grow": grow, "hold": hold, "dry": dry, "ly": ly, "life": grow + hold + dry + 0.1}
	it.merge(extra, true)
	_add(it)


func _blot(c: Vector2, rr: float, opt: Dictionary, grow: float, hold: float, dry: float, ly: String, extra := {}) -> void:
	if _v5() and str(opt.get("pal", "ink")) == "ink":
		if ly == "gd":   # v5：贴地墨团 → 洇墨
			var ex: Dictionary = extra.duplicate()
			_seep(null, c, rr * 1.6, int(opt.get("seed", 1)), maxf(hold, 0.6), ex)
			return
		opt["pal"] = "inkair"
	if _v4() and not opt.has("base"):   # v4：墨团大一成半、停留更久
		rr *= 1.5
		hold = maxf(hold, 0.5)
		dry = maxf(dry, 0.4)
	var it := {"k": "br", "br": LB.blot(c, rr, opt), "grow": grow, "hold": hold, "dry": dry, "ly": ly, "life": grow + hold + dry + 0.1}
	it.merge(extra, true)
	_add(it)


## 书法「点」：侧锋按下、往一边顿再提起（水滴形）；size = 长（世界像素），ang = 落笔方向
func _dot(c: Vector2, size: float, ang: float, seed: int, grow: float, hold: float, dry: float, ly: String, extra := {}) -> void:
	var d := Vector2.from_angle(ang)
	var nv := Vector2(-d.y, d.x)
	var opt := {"start": 0.5, "hairs": 8, "dry": 0.15, "tip": "round", "seed": seed}
	if extra.get("base", false):
		opt["base"] = true
		extra.erase("base")
	_stroke([c - d * size * 0.5, c + d * size * 0.1 + nv * size * 0.25, c + d * size * 0.5], size * 0.45, size * 0.75, opt, grow, hold, dry, ly, extra)


func _step() -> void:
	var fr: int = Engine.get_process_frames()
	if fr == _step_fr:
		return
	_step_fr = fr
	_v5()
	var now: float = g.t
	var keep: Array = []
	for it in _rt:
		if now - float(it.t0) < float(it.life) + 0.02:
			keep.append(it)
		elif it.get("bind", false):
			_binds -= 1
	_rt = keep
	for k in _lamps.keys():
		var L: Dictionary = _lamps[k]
		if now > float(L.t1) or L.e.get("dead", false):
			_lamps.erase(k)


## 令的提灯（手里那盏灯）位置
static func _lantern(o) -> Vector2:
	return o.pos + Vector2(float(o.face) * 14.0, -34.0)


static func _bez(a: Vector2, c: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(c, k).lerp(c.lerp(b, k), k)


## 椭圆弧上的折线点（贴地透视 y × sy）
static func _ell(c: Vector2, rx: float, a0: float, a1: float, n: int, sy := 0.5) -> Array:
	var out: Array = []
	for i in n + 1:
		var a: float = lerpf(a0, a1, float(i) / float(n))
		out.append(c + Vector2(cos(a) * rx, sin(a) * rx * sy))
	return out


# ================================================================ 事件

func ev(o, kind: String, d: Dictionary, t: int, R2, _p: Dictionary) -> void:
	_v5()   # 每个事件先定墨晕开关（LB.wash_on 是笔画生成时读的）
	# 改版 A（docs/367 §9）：seg_ling._lg_fx 的事件都带 tune；出场 / 合龙由 ob_summon / 本节自己的事件画，这两种重复的忽略；
	# 每次出手（lg_atk）、换龙（lg_swap，散去 + 出场另有事件）、天赋账（lg_drink）、拆分（lg_split）、墨弹落地（lg_bolt_land，ang_land 画）不另画
	if d.has("tune") and kind in ["lg_spawn", "lg_atk", "lg_swap", "lg_drink", "lg_split", "lg_bolt_land", "lg_ev"]:
		return
	if kind == "lg_merge" and not d.has("from"):
		return
	match kind:
		"ang_land":   # 灯影落点（point_aoe 落地）
			var c: Vector2 = d.get("c", o.pos)
			_splash(o, c, t, false)
			R2._grains(o, c + Vector2(0, -10), c.y + 2.0, "ink", 2 + t, {"tier": t})
			R2._light(o, c + Vector2(0, -8), 80.0 + 20.0 * t, 0.5, 0.12, GOLD)
		"lg_ink":   # 泼墨：同时落在几名敌人身上（各一个小「点」）
			_splash(o, d.c, t, true)
		"lg_lit":   # 精一点灯：敌人头顶挂一盏小灯
			var e: Dictionary = d.e
			if _lamps.size() >= LAMP_MAX and not _lamps.has(int(e.id)):
				return
			_lamps[int(e.id)] = {"e": e, "t1": g.t + float(d.get("dur", 3.0)), "t0": g.t}
		"lg_spawn":
			_spawn(o, d.s, str(d.s.kind), R2)
		"lg_strike":
			_strike(o, d, t, R2)
		"lg_end":
			_end(o, d, R2)
		"lg_tune":   # 换调：脚下一笔小圆印 + 头顶调字记号 0.6 秒（清平 = 一个「点」、逍遥 = 三短横、弦惊 = 一笔「竖」）+ 提灯一闪
			_tune(o, str(d.get("tune", "qp")))
		"lg_ming":   # 鸣瑟：头顶三短横弦纹逐拍写出 → 墨团炸开 → 脚下一笔绕身墨圈（束缚）
			_ming(o, d.e, float(d.get("bind", 0.0)), bool(d.get("chain", false)))
		"lg_merge":   # 宁作吾：龙化墨贴地淌向弦惊 → 金色笔圈 → 一圈「点」
			var c3: Vector2 = d.c
			var n: int = 0
			for fp in d.get("from", []):
				var a: Vector2 = fp
				var mid: Vector2 = a.lerp(c3, 0.5)
				var perp: Vector2 = (c3 - a).normalized().orthogonal() if a.distance_to(c3) > 1.0 else Vector2.UP
				var bow: float = (1.0 if n % 2 == 0 else -1.0) * (26.0 + 14.0 * float(n))   # 每条弧度、方向不同，不叠在一起
				if _v7on:   # v7：龙化墨贴地淌向弦惊 = 墨弧笔触线
					_sl([a, mid + perp * bow, c3], 16.0, _seed(a, n), "gd", 0.0, 1.0 if n % 2 == 0 else -1.0, 0.3, 0.35, g.t + 0.06 * float(n), false)
				else:
					_stroke([a, mid + perp * bow, c3], 9.0, 7.0, {"start": 1.3, "dry": 0.3, "tip": "round", "seed": _seed(a, n)}, 0.3, 0.35, 0.3, "gd", {"t0": g.t + 0.06 * float(n)})
				n += 1
			var big: bool = n >= 1
			r._push({"k": "ln_ring", "t0": g.t + 0.1, "gp": _sn(c3 + Vector2(0, 2)), "flip": false, "ly": "gd", "oid": str(o.id), "life": 0.75})   # 金色笔圈（一笔绕成、金褪成墨）
			_blot(c3 + Vector2(0, 2), 20.0 if big else 14.0, {"sats": 6, "seed": _seed(c3, 9)}, 0.2, 0.4, 0.35, "gd", {"t0": g.t + 0.35})
			var nd: int = 8 if big else 6
			var rr: float = 74.0 if big else 50.0
			for i in nd:   # 合体完成：一圈「点」往外落（第二形态浮现结束那一拍）
				var a2: float = TAU * float(i) / float(nd) + 0.2
				var pc: Vector2 = c3 + Vector2(cos(a2) * rr, sin(a2) * rr * 0.5)
				if _v7on:   # v7：一圈往外甩的短墨弧
					if i % 2 == 0:
						_arc(pc + Vector2(0, -8), a2, 26.0 if big else 20.0, 9.0, deg_to_rad(130.0), _seed(pc, i), pc.y + 2.0, i % 4 == 0, 0.15, g.t + (0.62 if big else 0.25) + 0.02 * float(i % 3), {"must": true})
				else:
					_dot(pc, 22.0 if big else 16.0, a2, _seed(pc, i), 0.13, 0.15, 0.3, "over", {"t0": g.t + (0.62 if big else 0.25) + 0.02 * float(i % 3)})
			R2._light(o, c3 + Vector2(0, -20), 200.0 if big else 120.0, 0.7, 0.3, TEAL)
		"lg_burst":   # 浮白「醉卧」：一笔金色暖圈 + 酒坛碎片
			var c4: Vector2 = d.c
			var rr4: float = float(d.get("r", 140.0)) * 0.8
			_stroke(_ell(c4, rr4, -2.4, -2.4 + deg_to_rad(300.0), 14), 14.0, 5.0, {"poly": true, "pal": "gold", "dry": 0.5, "seed": _seed(c4, 3), "cell": 3.0}, 0.2, 0.1, 0.3, "gd")
			R2._grains(o, c4 + Vector2(0, -18), c4.y + 2.0, "shard", 6, {"tier": 2, "c0": LAMP, "c1": LAMP_DK})
			R2._light(o, c4 + Vector2(0, -16), 180.0, 0.7, 0.18, LAMP)
		"lg_link":   # 连携「对影」：一个大「点」落下、墨溅开，清平从墨里扑出（召唤本身走 lg_spawn）
			var c5: Vector2 = d.c
			if _v5():   # v5：大「点」落地处一大团墨洇开（连携清平从墨里扑出）
				_seep(o, c5 + Vector2(0, 8), 50.0 * (0.7 if _v7on else 1.0), _seed(c5, 7), 1.0)
			if _v7on:   # v7：三笔大墨弧围成的墨花，清平从墨花里扑出
				for k5 in 3:
					var ak5: float = -PI * 0.5 + TAU * float(k5) / 3.0 + (_h(c5, k5) - 0.5) * 0.5
					_arc(c5 + Vector2(0, -8), ak5, 64.0 + 10.0 * _h(c5, k5 + 3), 24.0, deg_to_rad(185.0 + 30.0 * _h(c5, k5 + 6)), _seed(c5, 11 + k5), c5.y + 10.0, k5 % 2 == 1, 0.4,
						g.t + 0.04 * float(k5), {"must": true})
			else:
				_dot(c5 + Vector2(0, 4), 40.0, 0.45, _seed(c5, 1), 0.13, 0.35, 0.4, "up", {"gy": c5.y + 10.0})
			_blot(c5 + Vector2(-14, 0), 14.0, {"sats": 6, "seed": _seed(c5, 2)}, 0.13, 0.3, 0.4, "gd", {"t0": g.t + 0.07})
			_add({"k": "star", "ly": "over", "c": c5, "t": 2, "life": 0.2})
			R2._grains(o, c5 + Vector2(0, -14), c5.y + 2.0, "ink", 6, {"tier": 2}, Vector2.UP)
			R2._light(o, c5 + Vector2(0, -10), 150.0, 0.6, 0.18, GOLD)
		"shape":
			var src: String = str(d.get("src", ""))
			var cc: Vector2 = d.get("c", o.pos)
			var rr2: float = float(d.get("r", 90.0))
			if d.get("line", false) and src == "剑痕":   # 弦惊调「剑痕」：一笔「横」贴地往前写（2 拍写完、尾段飞白），被穿的敌人各一个小「点」
				_edge(o, d, t, R2)
				return
			if src == "墨击":   # 清平调「墨击」：一笔横撇扫过扇形（起笔一侧顿下、另一侧出锋）+ 出锋处墨珠
				_sweep(o, d, t, R2)
				return
			match src:
				"弦惊·剑气":   # 周身剑气：一圈小「点」，按圈切线方向落笔，每圈起始角转一点
					var rot: float = fmod(g.t * 1.7, TAU)
					for i in 6:
						var a3: float = rot + TAU * float(i) / 6.0
						var pc2: Vector2 = cc + Vector2(cos(a3), sin(a3) * 0.5) * rr2 * 0.7
						if _v7on:   # v7：一圈短墨弧（切线方向）
							if i % 2 == 0:
								_arc(pc2 + Vector2(0, -10), a3, 20.0, 8.0, deg_to_rad(110.0), _seed(pc2, i), pc2.y + 2.0, false, 0.1, g.t + 0.02 * float(i % 3))
						else:
							_dot(pc2, 14.0, a3 + PI * 0.5, _seed(pc2, i), 0.07, 0.07, 0.2, "up", {"gy": pc2.y + 2.0, "t0": g.t + 0.02 * float(i % 2)})
				"清平·摆尾":   # 清平调：贴地一笔墨色尾扫（弧 270°）
					var a0: float = fmod(g.t * 2.3, TAU)
					if _v7on:   # v7：贴地一笔墨弧尾扫（270°）
						_arc(cc, a0 + deg_to_rad(135.0), rr2 * 0.9, 14.0, deg_to_rad(270.0), _seed(cc, 4), cc.y, false, 0.2, -1.0, {"sy": 0.5, "ly": "gd", "grow": 0.2})
					else:
						_stroke(_ell(cc, rr2 * 0.85, a0, a0 + deg_to_rad(270.0), 14), 10.0, 3.0, {"poly": true, "dry": 0.55, "seed": _seed(cc, 4)}, 0.2, 0.05, 0.25, "gd")
					R2._grains(o, cc + Vector2(0, -8), cc.y + 2.0, "ink", 2, {"tier": t})
		"skill":
			match int(d.get("i", -1)):
				0:   # 提灯一挥唤龙：提灯处一点暖光
					_flash[str(o.id)] = g.t
					R2._light(o, _lantern(o), 110.0, 0.55, 0.2, LAMP)
				1:   # S2 起手：身前写一笔钩（三种字形轮换：竖弯钩 / 横折钩 / 斜钩）
					_flash[str(o.id)] = g.t
					R2._light(o, _lantern(o), 110.0, 0.55, 0.2, LAMP)
					var fs: float = float(o.face)
					var b: Vector2 = o.pos + Vector2(fs * 30.0, -24.0)
					var shapes := [[Vector2(0, -26), Vector2(2, 2), Vector2(8, 16), Vector2(38, 14)], [Vector2(-16, -24), Vector2(22, -28), Vector2(22, 2), Vector2(10, 14)],
						[Vector2(-14, -28), Vector2(6, -6), Vector2(26, 14), Vector2(32, 4)]]
					var sh: Array = shapes[_hook_i % 3]
					_hook_i += 1
					var pts: Array = []
					for v in sh:
						pts.append(b + Vector2((v as Vector2).x * fs, (v as Vector2).y))
					if _v7on:   # v7：一笔墨弧笔触钩
						_sl(pts, 16.0, _seed(b, _hook_i), "over", 0.0, fs, 0.2, 0.25, -1.0, false)
					else:
						_stroke(pts, 11.0, 4.0, {"start": 1.7, "dry": 0.45, "seed": _seed(b, _hook_i)}, 0.2, 0.15, 0.3, "over")
				2:
					_flash[str(o.id)] = g.t
					_s3_t0 = g.t
					R2._light(o, _lantern(o), 150.0, 0.6, 0.25, TEAL)


## 清平调「墨击」：一笔横撇沿 0.8R 弧扫过扇形（3 拍写完），精一加宽、精二多一笔晚一拍的淡墨回扫；出锋处甩 2–3 颗墨珠（同拍至多 2 笔）
func _sweep(o, d: Dictionary, t: int, R2) -> void:
	if _beat_n("sweep") > 2 or o.pos == Vector2.INF:
		return
	var ang: float = float(d.get("ang", 0.0))
	var half: float = clampf(float(d.get("half", 1.0)), 0.4, 1.4)
	var rr: float = float(d.get("r", 110.0)) * 0.8
	var c: Vector2 = o.pos + Vector2(0, -12)
	var sgn: float = 1.0 if int(g.t * 15.0) % 2 == 0 else -1.0   # 左右轮换着扫
	var arc: Array = _ell(c, rr, ang - half * sgn, ang + half * sgn, 10, 0.72)
	var sd: int = _seed(c, 21)
	var w0: float = [12.0, 15.0, 16.0][clampi(t, 0, 2)]
	if _v5() and _v7on:   # v7：横扫的墨弧——沿扫过的轨迹一道大墨弧（外深墨、内不规则亮青笔边，起笔顿收笔出锋），比扇形略大
		var ns7: int = 6 + t
		for j7 in ns7:   # 清平签名：令身前一片实心墨印（贴地、离令近、密集成片，落在令和敌群之间不被怪盖住），一下一顿（每下晚一拍）
			var fj: float = (float(j7) + 0.5) / float(ns7)
			var pj: Vector2 = c + ((arc[clampi(int(fj * 10.0), 0, 10)] as Vector2) - c) * (0.3 + 0.35 * _h(c, j7)) + Vector2(0, 16.0)
			_stamp(pj, 0.0, [40.0, 46.0, 52.0][clampi(t, 0, 2)] * (0.8 + 0.4 * _h(c, j7 + 4)), sd + 60 + j7, pj.y, g.t + 0.067 * float(j7 / 2))
	elif _v4():   # v4：粗笔（22–28 起笔、尾 10）+ 纸色底晕，停 0.7 秒
		_stroke(arc, w0 * 1.75, 10.0, {"poly": true, "start": 1.6, "dry": 0.45, "seed": sd, "base": true}, 0.2, 0.7, 0.45, "up", {"gy": o.pos.y + 4.0})
	else:
		_stroke(arc, w0, 4.0, {"poly": true, "start": 1.8, "dry": 0.5, "seed": sd}, 0.2, 0.05, 0.25, "up", {"gy": o.pos.y + 4.0})
	if t >= 2 and not _v7on:
		var arc2: Array = _ell(c, rr * 0.82, ang + half * sgn * 0.8, ang - half * sgn * 0.6, 8, 0.72)
		_stroke(arc2, 8.0, 3.0, {"poly": true, "start": 1.4, "dry": 0.6, "seed": sd + 1, "pal": "ink"}, 0.13, 0.05, 0.25, "up", {"gy": o.pos.y + 3.0, "t0": g.t + 0.07})
	if _v5():   # v5：墨击扫过的地上洇开两三处墨（扫出去的墨甩到地上）
		for j in (2 if _v7on else 3):   # v7：余痕，落在扫过的轨迹外缘
			var gq: Vector2 = (arc[2 + j * 3] as Vector2) + Vector2(0, 12.0 + 6.0 * _h(c, j))
			if _v7on:
				gq = c + ((arc[3 + j * 4] as Vector2) - c) * 1.45 + Vector2(0, 14.0)
			_seep(o, gq, (16.0 + 6.0 * _h(gq, j) + 3.0 * t) * (1.35 if _v6on else 1.0) * (0.75 if _v7on else 1.0), sd + 40 + j, 0.7, {"t0": g.t + 0.07 * float(j)}, true)
	var tip: Vector2 = arc[arc.size() - 1]
	for i in (0 if _v7on else 3):
		var pc: Vector2 = tip + Vector2.from_angle(ang + half * sgn + (float(i) - 1.0) * 0.5) * (10.0 + 8.0 * float(i))
		_blot(pc, 3.0 + float(i % 2) * 2.0, {"sats": 0, "seed": sd + 5 + i}, 0.07, 0.15, 0.25, "up", {"gy": pc.y + 14.0, "t0": g.t + 0.13})
	if not (d.get("es", []) as Array).is_empty():
		R2._grains(o, tip, o.pos.y + 4.0, "ink", 1 + t, {"tier": t})


## 弦惊调「剑痕」：一笔「横」从令身前往出手方向写出去（2 拍写完，过 0.6 长后断毛 = 飞白）；被穿的敌人身上各一个小「点」（每拍至多 3）
func _edge(o, d: Dictionary, t: int, R2) -> void:
	if o.pos == Vector2.INF:
		return
	var ang: float = float(d.get("ang", 0.0))
	var L: float = float(d.get("len", 260.0))
	var wd: float = float(d.get("w", 30.0)) * (1.2 if t >= 2 else 1.0)
	var dv := Vector2(cos(ang), sin(ang))
	var a: Vector2 = o.pos + Vector2(0, -8) + dv * 14.0
	var b: Vector2 = o.pos + Vector2(0, -8) + dv * L
	var sd: int = _seed(a, 23)
	if _v7on:   # v7：剑痕 = 一道带断续亮青边的墨线（深墨一侧、青边在出手方向的右手侧），往前写 2 拍；地上细一号洇墨路作余痕
		_sl([a, a.lerp(b, 0.5) + Vector2(0, -4), b], wd * 0.75, sd, "up", o.pos.y + 6.0, 1.0, 0.13, 0.45)
		_stroke([a + Vector2(0, 10), a.lerp(b, 0.5) + Vector2(0, 7), b + Vector2(0, 10)], wd * 0.25, wd * 0.18, {"seed": sd + 3}, 0.13, 0.5, 0.4, "gd")
	elif _v5():   # v5：剑痕 = 一道墨沿出手方向洇进地面（2 拍写完，宽窄随机、两侧毛细），停 0.8 秒；空中再一笔短促的半透明甩墨
		var gd0: Vector2 = Vector2(0, 10)
		_stroke([a + gd0, a.lerp(b, 0.5) + gd0 + Vector2(0, -3), b + gd0], wd * 0.45, wd * 0.3, {"seed": sd}, 0.13, 0.8, 0.45, "gd")
		_stroke([a, a.lerp(b, 0.35) + Vector2(0, -4), a.lerp(b, 0.7)], wd * 0.5, wd * 0.2, {"start": 1.5, "dry": 0.6, "seed": sd + 1, "base": true}, 0.13, 0.05, 0.25, "up", {"gy": o.pos.y + 6.0})
	elif _v4():   # v4：粗横（起笔 24、尾 12）+ 纸色底晕，停 0.8 秒
		_stroke([a, a.lerp(b, 0.5) + Vector2(0, -3), b], wd * 0.8, wd * 0.4, {"start": 1.5, "dry": 0.4, "seed": sd, "base": true}, 0.13, 0.8, 0.45, "up", {"gy": o.pos.y + 6.0})
	else:
		_stroke([a, a.lerp(b, 0.5) + Vector2(0, -3), b], wd * 0.55, wd * 0.3, {"start": 1.6, "dry": 0.4, "seed": sd}, 0.13, 0.08, 0.3, "up", {"gy": o.pos.y + 6.0})
	var n: int = 0
	for e in (d.get("es", []) if not _v7on else []):
		if e.get("dead", false) or n >= 3 or _beat_n("edge_dot") > 3:
			continue
		var pc: Vector2 = (e.pos as Vector2) + Vector2(0, -float(e.r) * 0.6)
		_dot(pc, 16.0, ang + 0.6, _seed(pc, n), 0.07, 0.15, 0.25, "over", {"t0": g.t + 0.07})
		n += 1
	if n > 0:
		R2._light(o, a.lerp(b, 0.5), 140.0, 0.5, 0.12, TEAL)


## 换调：脚下一笔小圆印（0.2 秒写完）+ 头顶调字记号（0.6 秒）+ 提灯一闪
func _tune(o, tune: String) -> void:
	if o.pos == Vector2.INF:
		return
	_flash[str(o.id)] = g.t
	var c: Vector2 = o.pos + Vector2(0, 4)
	var sd: int = _seed(c, 31)
	if _v7on:   # v7：脚下一笔墨弧圈（贴地透视 0.5，绕 300°，起笔顿收笔飞白）
		_arc(c, -2.4 + deg_to_rad(150.0), 36.0, 11.0, deg_to_rad(300.0), sd, c.y, false, 0.3, -1.0, {"sy": 0.5, "ly": "gd", "grow": 0.2, "must": true})
	else:
		_stroke(_ell(c, 30.0, -2.4, -2.4 + deg_to_rad(320.0), 12), 9.0, 3.0, {"poly": true, "start": 1.6, "dry": 0.5, "seed": sd}, 0.2, 0.25, 0.3, "gd")
	var h: Vector2 = o.pos + Vector2(0, -78)
	match tune:
		"qp":
			_dot(h, 20.0, 0.6, sd + 1, 0.13, 0.4, 0.2, "over")
		"xy":
			for k in 3:
				var y: float = float(k) * 7.0 - 7.0
				_stroke([h + Vector2(-12, y), h + Vector2(0, y - 1.5 + 1.5 * float(k % 2)), h + Vector2(12, y)], 6.0, 2.5, {"start": 1.5, "dry": 0.35, "seed": sd + 2 + k},
					0.13, 0.4 - 0.07 * float(k), 0.2, "over", {"t0": g.t + 0.07 * float(k)})
		"xj":
			_stroke([h + Vector2(0, -16), h + Vector2(1, 0), h + Vector2(0, 16)], 9.0, 4.0, {"start": 1.7, "dry": 0.3, "seed": sd + 5}, 0.13, 0.4, 0.2, "over")


## 灯影落点：书法「点」落在敌人脚下（精零 / 精一一点，精二「两点一提」）+ 3–5 颗墨珠 + 金星从墨里一闪
func _splash(_o, c: Vector2, t: int, small: bool) -> void:
	var size: float = 26.0 if small else [34.0, 40.0, 44.0][clampi(t, 0, 2)]
	var foot: Vector2 = c + Vector2(0, 4)
	var sd: int = _seed(c, 1)
	if _v5() and _v7on:   # v7：墨花——三瓣墨弧（深墨 + 亮青笔边）围着落点往外开，中心往敌群外侧挪；地上一小团洇墨作余痕
		var o7 = _o if _o != null else (_lo.get_ref() if _lo != null else null)
		var out: Vector2 = (c - o7.pos).normalized() if o7 != null and o7.pos != Vector2.INF and o7.pos.distance_to(c) > 1.0 else Vector2.RIGHT
		var fc: Vector2 = foot + Vector2(out.x, out.y * 0.55) * 24.0
		var rr7: float = [52.0, 58.0, 66.0][clampi(t, 0, 2)] * (0.75 if small else 1.0)
		# 逍遥签名：两笔细长上挑的「提」往敌群外侧甩出去 + 横过落点一道颤三下的弦线
		var up := Vector2(0, -1)
		_ti(fc - out * 8.0, fc + (out.rotated(-0.45) * rr7 * 1.8 + up * rr7 * 0.6), 18.0 + 2.0 * float(t), sd + 50, fc.y + 6.0, g.t)
		_ti(fc + out * 4.0, fc + (out.rotated(0.55) * rr7 * 1.3 + up * rr7 * 0.3), 14.0 + float(t), sd + 51, fc.y + 6.0, g.t + 0.05)
		if o7 != null and o7.pos != Vector2.INF:   # 弦线贴着弹道后半段在空中飘（同 _draw_shots 的抛物线），颤三下
			var p0: Vector2 = _lantern(o7)
			var tr: Array = []
			for i8 in 9:
				var kk: float = lerpf(0.5, 1.0, float(i8) / 8.0)
				tr.append(p0.lerp(c, kk) + Vector2(0, -sin(kk * PI) * 40.0 - 10.0))
			_string_path(tr, 9.0 + 1.5 * float(t), 7.0, sd + 52, c.y + 6.0, g.t)
		_add({"k": "star", "ly": "over", "c": c, "t": t, "life": 0.2})
		R._grains(_o, c + Vector2(0, -10), c.y + 2.0, "shard", 2 + t, {"tier": t, "c0": Color("#bff2fa"), "c1": TEAL0})
		return
	if _v5():   # v5：光弹落地 → 墨洇进地面（浓点 → 4 拍洇开 → 停 0.9 秒 → 分档淡），只压暗地面不盖色；墨珠也是小洇点
		_seep(_o, foot, [42.0, 48.0, 56.0][clampi(t, 0, 2)] * (0.75 if small else 1.0), sd + 30, 0.9, {}, true)
		for i in (2 if small else 2 + t):
			var a5: float = TAU * float(i) / float(2 + t) + _h(c, i) * 0.8
			var pc5: Vector2 = foot + Vector2(cos(a5), sin(a5) * 0.55) * size * (1.0 + 0.4 * _h(c, i + 9))
			_seep(_o, pc5, 9.0 + 4.0 * _h(c, i + 3), sd + 10 + i, 0.7, {"t0": g.t + 0.07 * float(1 + i % 2)}, true)
		_add({"k": "star", "ly": "over", "c": c, "t": t, "life": 0.2})
		R._grains(_o, c + Vector2(0, -10), c.y + 2.0, "shard", 2 + t, {"tier": t, "c0": Color("#bff2fa"), "c1": TEAL0})
		return
	if _v4():   # v4：光弹落地 → 地上一团炭黑墨溅（垫纸晕）+ 粗「点」，停 0.8 秒再分档淡；墨珠更大
		_blot(foot + Vector2(0, -2), [16.0, 18.0, 21.0][clampi(t, 0, 2)] * (0.75 if small else 1.0), {"sats": 6, "seed": sd + 30, "base": true, "flat": 0.6}, 0.13, 0.8, 0.45, "gd")
		_dot(foot + Vector2(4, -6), size * 1.1, 0.5, sd, 0.13, 0.8, 0.45, "gd", {"base": true})
		for i in (3 if small else 3 + t):
			var a: float = TAU * float(i) / float(3 + t) + _h(c, i) * 0.8
			var pc: Vector2 = foot + Vector2(cos(a), sin(a) * 0.55) * size * (0.9 + 0.35 * _h(c, i + 9))
			_blot(pc, 5.0 + 3.0 * _h(c, i + 3), {"sats": 0, "seed": sd + 10 + i, "base": true}, 0.07, 0.7, 0.4, "up", {"gy": c.y + 9.0, "t0": g.t + 0.07})
		_add({"k": "star", "ly": "over", "c": c, "t": t, "life": 0.2})
		R._grains(_o, c + Vector2(0, -10), c.y + 2.0, "shard", 3 + t, {"tier": t, "c0": Color("#bff2fa"), "c1": TEAL0})   # 华丽一点：青光碎片
		return
	_dot(foot, size, 0.5, sd, 0.13, 0.2, 0.3, "up", {"gy": c.y + 10.0})
	if t >= 2 and not small:   # 两点一提
		_dot(foot + Vector2(-26, -10), size * 0.6, 0.7, sd + 1, 0.13, 0.2, 0.3, "up", {"gy": c.y + 10.0, "t0": g.t + 0.07})
		_stroke([foot + Vector2(-30, 12), foot + Vector2(-10, 6), foot + Vector2(18, -10)], 8.0, 3.0, {"start": 1.4, "dry": 0.5, "seed": sd + 2}, 0.13, 0.15, 0.3, "up", {"gy": c.y + 10.0, "t0": g.t + 0.13})
	var np: int = 3 if small else 3 + t
	for i in np:   # 墨珠
		var a: float = TAU * float(i) / float(np) + _h(c, i) * 0.8
		var pc: Vector2 = foot + Vector2(cos(a), sin(a) * 0.55) * size * (0.75 + 0.35 * _h(c, i + 9))
		_blot(pc, 3.0 + 2.0 * _h(c, i + 3), {"sats": 0, "seed": sd + 10 + i}, 0.07, 0.25, 0.3, "up", {"gy": c.y + 9.0, "t0": g.t + 0.07})
	_add({"k": "star", "ly": "over", "c": c, "t": t, "life": 0.2})


## 龙出场：一大滴墨贴地晕开（龙的 appear 帧条从墨里升起）；墨龙小一号
func _spawn(o, s: Dictionary, kind: String, R2) -> void:
	var c: Vector2 = s.pos
	if kind == "xj2":   # 第二形态由 lg_merge 画
		return
	var mo: bool = kind.begins_with("mo")
	var rr: float = 16.0 if mo else 24.0
	_blot(c + Vector2(0, 2), rr, {"sats": 6, "seed": _seed(c, 5), "flat": 0.55}, 0.2, 0.45, 0.35, "gd")
	if mo:
		R2._grains(o, c + Vector2(0, -6), c.y + 2.0, "ink", 4, {"tier": 2}, Vector2.UP)
	R2._light(o, c + Vector2(0, -12), 90.0, 0.45, 0.2, TEAL)


## 龙出手
func _strike(o, d: Dictionary, t: int, R2) -> void:
	var s: Dictionary = d.s
	var kind: String = str(s.kind)
	var es: Array = d.get("es", [])
	var ang: float = float(d.get("ang", 0.0))
	var sp: Vector2 = s.pos
	if Bal.v("fx/ling_face_dbg", 0.0) > 0.0:   # 朝向排查（docs/370 §14，--bal=fx/ling_face_dbg=1）：出手那帧的龙种类、目标在左 / 右、屏幕坐标
		var scr: Vector2 = g.get_viewport().get_canvas_transform() * sp
		print("LGFACE %d %s %d %d %d" % [Engine.get_process_frames(), kind, 1 if cos(ang) >= 0.0 else -1, int(scr.x), int(scr.y)])
	if _v5() and _beat_n("v5_fling") <= 3:   # v5：墨从龙尾 / 龙爪甩出来——一笔半透明墨线从龙身后上方甩出（2 拍长出），落地处洇开
		var back: Vector2 = sp + Vector2(-float(s.face) * 14.0, -34.0)   # 龙尾在身后上方
		var land: Vector2 = sp + Vector2(cos(ang), sin(ang) * 0.5) * (26.0 + 10.0 * _h(sp, 2)) + Vector2(0, 6)
		var mid: Vector2 = back.lerp(land, 0.5) + Vector2(0, -26.0)
		var sdf: int = _seed(sp, 51)
		var xjk: bool = kind == "xj" or kind == "xj2"
		if _v7on and not xjk:
			var mo7: bool = kind.begins_with("mo")
			var dv7 := Vector2(cos(ang), sin(ang) * 0.5)
			if kind == "qp" or kind == "mo_qp":   # 清平龙：咬处一记「顿笔」点印 + 身前一道贴地墨弧护盾
				_stamp(sp + dv7 * 28.0 + Vector2(0, 6), 0.0, 24.0 if mo7 else 32.0, sdf, sp.y + 8.0)
				_arc(sp + dv7 * 14.0 + Vector2(0, 6), ang, 34.0 if mo7 else 48.0, 10.0, deg_to_rad(165.0), sdf + 2, sp.y, float(s.face) < 0.0, 0.35, -1.0, {"sy": 0.32, "ly": "gd"})   # 护盾弧：又宽又矮贴地
			elif kind == "xy" or kind == "mo_xy":   # 逍遥龙：龙口到落点一道颤动弦线 + 落点一笔小「提」
				var cx: Vector2 = d.get("c", sp + dv7 * 80.0)
				_string(sp + Vector2(0, -18), cx + Vector2(0, -8), 10.0, 9.0, sdf, maxf(sp.y, cx.y) + 4.0, g.t)
				var ox: Vector2 = (cx - sp).normalized() if cx.distance_to(sp) > 1.0 else Vector2.RIGHT
				_ti(cx, cx + ox.rotated(-0.5) * 52.0 + Vector2(0, -22), 13.0, sdf + 4, cx.y + 6.0, g.t + 0.2)
			if not (kind == "xy" or kind == "mo_xy"):   # 逍遥几乎没有墨团
				_seep(o, land + dv7 * 16.0, (26.0 + 8.0 * _h(land, 1)) * 0.6, sdf + 1, 0.8, {"t0": g.t + 0.13}, true)
		elif not xjk or not _v7on:
			_add({"k": "br", "br": LB.stroke([back, mid, land], 9.0, 3.0, {"start": 1.4, "dry": 0.6, "seed": sdf, "pal": "inkair"}), "grow": 0.13, "hold": 0.1, "dry": 0.3, "ly": "up",
				"gy": sp.y + 3.0, "life": 0.6})
			_seep(o, land, 26.0 + 8.0 * _h(land, 1), sdf + 1, 1.0, {"t0": g.t + 0.13}, true)
		if not es.is_empty():
			R2._grains(o, land + Vector2(0, -10), land.y, "ink", 2, {"tier": t})
	if _v4() and not _v5():
		if _beat_n("v4_splat") <= 3:   # 原皮：龙身边地上留炭黑墨溅（停 1 秒）+ 几粒青光碎片
			var gp: Vector2 = sp + Vector2(cos(ang), sin(ang) * 0.5) * 22.0 + Vector2(0, 4)
			_blot(gp, 11.0 + 5.0 * _h(gp, 1), {"sats": 6, "seed": _seed(gp, 41), "base": true, "flat": 0.5}, 0.13, 1.0, 0.45, "gd")
			if not es.is_empty():
				R2._grains(o, gp + Vector2(0, -14), gp.y, "shard", 2, {"tier": t, "c0": Color("#bff2fa"), "c1": TEAL0})
	if _v4():
		if kind == "xj2" or kind == "xj":   # 原皮 S3 招牌：月牙墨弧，外浓墨内青；第二形态两处同挥（第二道反方向晚一拍），几道叠起来成圆
			var big: bool = kind == "xj2"
			var rr: float = float(d.get("r", 110.0)) * (1.25 if big else 1.0)
			var c2: Vector2 = sp + Vector2(0, -16)
			var sd: int = _seed(c2, 43)
			var span: float = deg_to_rad(200.0 if big else 150.0)
			var v5: bool = _v5()
			_add({"k": "br", "br": LB.crescent(c2, ang, rr, rr * 0.34, span, {"seed": sd, "flip": int(g.t * 15.0) % 2 == 0, "v5": v5, "v6": _v6on, "v7": _v7on}), "grow": 0.13, "hold": 0.3, "dry": 0.35, "ly": "up", "gy": sp.y + 4.0, "life": 0.9})
			if _v7on:   # 弦惊签名：月牙之后一拍，一道剑痕直线劈过月牙（重而锐）
				var dl := Vector2(cos(ang), sin(ang) * 0.72)
				_sl([c2 - dl * rr * 0.2, c2 + dl * rr * 1.15], 18.0 if big else 13.0, sd + 9, "up", sp.y + 5.0, 1.0 if cos(ang) >= 0.0 else -1.0, 0.07, 0.3, g.t + 0.07)
			if v5:   # v5：墨弧扫过的地上洇开两三处墨（墨弧甩下来的）
				for j in 3:
					var aj: float = ang + (float(j) - 1.0) * span * 0.32
					var gp2: Vector2 = sp + Vector2(cos(aj), sin(aj) * 0.5) * rr * (0.75 + 0.2 * _h(sp, j))
					_seep(o, gp2, 16.0 + 6.0 * _h(gp2, j), sd + 20 + j, 0.9, {"t0": g.t + 0.07 + 0.04 * float(j)}, true)
			if big:
				_add({"k": "br", "br": LB.crescent(c2, ang + PI * 0.85, rr * 0.9, rr * 0.3, span * 0.9, {"seed": sd + 1, "flip": int(g.t * 15.0) % 2 == 1, "v5": v5, "v6": _v6on, "v7": _v7on}), "grow": 0.13, "hold": 0.3, "dry": 0.35, "ly": "up",
					"gy": sp.y + 3.0, "life": 0.9, "t0": g.t + 0.07})
				R2._light(o, c2 + Vector2(cos(ang), sin(ang) * 0.72) * rr * 0.6, 160.0, 0.6, 0.14, TEAL)
			return
	match kind:
		"qp", "mo_qp":   # 扑咬：一撇一捺交叉成牙痕，各 3 拍写完、收笔飞白
			if _beat_n("bite") > BITE_BEAT:
				return
			var at: Vector2 = sp + Vector2(cos(ang), sin(ang) * 0.72) * float(d.get("r", 60.0)) * 0.55
			var gy: float = at.y + 2.0
			for e in es:
				if not e.get("dead", false):
					at = (e.pos as Vector2) + Vector2(0, -float(e.r) * 0.6)
					gy = float(e.pos.y) + 2.0
					break
			var sc: float = 0.75 if kind.begins_with("mo") else 1.0
			var fl: float = -1.0 if cos(ang) < 0.0 else 1.0
			var sd: int = _seed(at, 2)
			if _v7on:   # v7：扑咬由龙尾墨弧表达，不再画一撇一捺；被咬处地上小洇墨余痕
				if not es.is_empty() and _beat_n("bite_g") <= 2:
					_seep(o, Vector2(at.x, gy + 2.0), 14.0 * sc, sd + 9, 0.6, {"t0": g.t + 0.13})
				return
			_stroke([at + Vector2(-12 * fl, -14) * sc, at + Vector2(-1 * fl, -2) * sc, at + Vector2(11 * fl, 12) * sc], 9.0 * sc, 3.0 * sc, {"start": 1.8, "dry": 0.5, "seed": sd}, 0.2, 0.05, 0.25, "over")
			_stroke([at + Vector2(12 * fl, -14) * sc, at + Vector2(1 * fl, -1) * sc, at + Vector2(-11 * fl, 13) * sc], 9.0 * sc, 3.0 * sc, {"start": 1.8, "dry": 0.5, "seed": sd + 1}, 0.2, 0.05, 0.25, "over", {"t0": g.t + 0.07})
			if not es.is_empty() and _beat_n("bite_g") <= 2:
				R2._grains(o, at, gy, "ink", 1, {"tier": t})
				if _v5():
					_seep(o, Vector2(at.x, gy + 2.0), 14.0 * sc, sd + 9, 0.6, {"t0": g.t + 0.13})
		"xy", "mo_xy":   # 逍遥远射：水滴形墨珠飞到落点，落地溅一小团
			var c: Vector2 = d.get("c", sp)
			_add({"k": "drop", "ly": "over", "a": sp + Vector2(0, -18), "b": c + Vector2(0, -8), "life": 0.2})
			if _v7on:   # v7：逍遥龙的弦线 / 提已在上面画；不洇墨
				pass
			elif _v5():   # v5：墨珠落地洇开
				_seep(o, c + Vector2(0, 4), 16.0, _seed(c, 6), 0.6, {"t0": g.t + 0.2})
			else:
				_blot(c + Vector2(0, -4), 8.0, {"sats": 3, "seed": _seed(c, 6)}, 0.07, 0.15, 0.25, "over", {"t0": g.t + 0.2})
		"xy2":   # 逍遥游：穿透一线的鸣弦 = 一笔长横，2 拍写完、收笔出锋
			var L: float = float(d.get("len", 130.0))
			var dv := Vector2.from_angle(ang)
			var a: Vector2 = sp + Vector2(0, -14)
			var b: Vector2 = a + Vector2(dv.x, dv.y * 0.72) * L
			if _v7on:   # v7 逍遥签名：鸣弦 = 一道颤三下的弦线
				_string(a, b, 14.0, 11.0, _seed(a, 7), sp.y + 4.0, g.t)
			else:
				_stroke([a, a.lerp(b, 0.5) + Vector2(0, -4), b], 8.0, 3.0, {"start": 1.5, "dry": 0.4, "seed": _seed(a, 7)}, 0.13, 0.05, 0.2, "over")
		"xj", "xj2", "mo_xj":   # 弦惊剑痕：一笔弧（起笔顿、收笔断毛），第二形态再接一笔「折」
			var big: bool = kind == "xj2"
			var c2: Vector2 = sp + Vector2(0, -14)
			var rr: float = float(d.get("r", 70.0)) * (0.92 if big else 0.85)
			var half: float = clampf(float(d.get("half", 1.0)), 0.5, 1.5)
			var arc: Array = _ell(c2, rr, ang - half, ang + half, 12, 0.72)
			var sd2: int = _seed(c2, 8)
			_stroke(arc, 16.0 if big else 10.0, 5.0 if big else 3.0, {"poly": true, "start": 1.7, "dry": 0.45, "seed": sd2}, 0.13, 0.05, 0.25, "up", {"gy": sp.y + 2.0})
			if big:
				var e1: Vector2 = arc[arc.size() - 1]
				var hook: Vector2 = e1.lerp(c2, 0.45) + Vector2(0, 16)
				_stroke([e1, e1.lerp(hook, 0.5) + Vector2(0, 6), hook], 12.0, 3.0, {"start": 1.6, "dry": 0.55, "seed": sd2 + 1}, 0.13, 0.05, 0.25, "up", {"gy": sp.y + 3.0, "t0": g.t + 0.07})
				var mid: Vector2 = arc[arc.size() / 2]
				R2._grains(o, mid, sp.y + 2.0, "ink", 3, {"tier": 2}, Vector2.from_angle(ang))
				R2._light(o, mid, 150.0, 0.6, 0.14, TEAL)


## 鸣瑟（每拍至多 4 处）：头顶三短横逐拍写出（弦纹）→ 身上一团墨炸开 → 脚下一笔绕身墨圈（束缚时长内留着，最后干掉）
func _ming(_o, e: Dictionary, bind: float, chain: bool) -> void:
	if e.get("dead", false) or _beat_n("ming") > MING_BEAT:
		return
	var er: float = float(e.r)
	var head: Vector2 = (e.pos as Vector2) + Vector2(0, -er * 2.0 - 10.0)
	var sd: int = _seed(e.pos, 3)
	for k in (2 if chain else 3):
		var y: float = -float(k) * 7.0
		_stroke([head + Vector2(-13, y), head + Vector2(0, y - 1.5 + 1.5 * float(k % 2)), head + Vector2(13, y)], 6.0, 2.5,
			{"start": 1.5, "dry": 0.35, "seed": sd + k}, 0.13, 0.25, 0.2, "over", {"t0": g.t + 0.07 * float(k)})
	_blot((e.pos as Vector2) + Vector2(0, -er * 0.8), 9.0 if not chain else 6.0, {"sats": 4, "seed": sd + 5}, 0.13, 0.25, 0.35, "over", {"t0": g.t + 0.2})
	if bind > 0.0 and not e.get("boss", false) and _binds < BIND_MAX:
		var hold: float = minf(1.6, bind * (0.5 if e.get("elite", false) else 1.0))
		if _v7on:   # v7：束缚 = 敌人脚下一笔墨弧圈
			_arc((e.pos as Vector2) + Vector2(0, 2), -2.6 + deg_to_rad(155.0), er + 12.0, 8.0, deg_to_rad(310.0), sd + 7, float(e.pos.y), false, maxf(0.1, hold - 0.2), g.t + 0.2,
				{"sy": 0.5, "ly": "gd", "grow": 0.2, "must": true, "bind": true})
		else:
			_stroke(_ell((e.pos as Vector2) + Vector2(0, 2), er + 10.0, -2.6, -2.6 + deg_to_rad(310.0), 12), 7.0, 2.5, {"poly": true, "start": 1.4, "dry": 0.5, "seed": sd + 7},
				0.2, maxf(0.1, hold - 0.2), 0.25, "gd", {"t0": g.t + 0.2, "bind": true})
		_binds += 1


## 龙散去：death 帧条残影 + 原地一团墨慢慢干成飞白 → 4 粒青光弧线飞回提灯 → 提灯一闪（酒意 +1）；墨龙只散成墨；被吞（merge）由 lg_merge 画
func _end(o, d: Dictionary, R2) -> void:
	var s: Dictionary = d.s
	var why: String = str(d.get("why", ""))
	var kind: String = str(s.kind)
	if why == "leave" or why == "merge":
		return
	var bsc: float = float(o.B.get("summons", {}).get(kind, {}).get("body", {}).get("scale", 0.5))
	_add({"k": "ghost", "ly": "up", "pos": s.pos, "face": float(s.face), "kind": kind, "life": 0.6, "sc": bsc})
	var mo: bool = kind.begins_with("mo")
	_blot((s.pos as Vector2) + Vector2(0, -4), 16.0 if not mo else 11.0, {"sats": 3, "seed": _seed(s.pos, 9)}, 0.13, 0.15, 0.5, "gd")
	if mo:
		R2._grains(o, (s.pos as Vector2) + Vector2(0, -8), float(s.pos.y) + 2.0, "ink", 3, {"tier": 2})
		return
	if int(o.elite) < 1 or o.pos == Vector2.INF:
		return
	for i in 4:
		_add({"k": "mote", "ly": "over", "a": (s.pos as Vector2) + Vector2(0, -14), "i": i, "life": 0.5, "t0": g.t + 0.18 + 0.05 * i,
			"bow": (_h(s.pos, i) - 0.5) * 90.0})
	_flash[str(o.id)] = g.t + 0.62


# ================================================================ 绘制

func _draw_br(ci, it: Dictionary) -> void:
	var ph: Array = LB.phase(g.t - float(it.t0), float(it.grow), float(it.hold), float(it.dry))
	if float(ph[0]) <= 0.0:
		return
	var st: int = int(ph[1])
	if it.has("pop") and g.t - float(it.t0) < 1.0 / 15.0:   # 清平落印：第一拍放大再回缩（不震屏，只靠这一拍）
		var sc: float = float(it.pop)
		var pc: Vector2 = it.cc
		ci.draw_set_transform(pc * (1.0 - sc), 0.0, Vector2(sc, sc))
		LB.draw(ci, it.br, 1.0, st)
		ci.draw_set_transform(Vector2.ZERO)
		return
	if not _v5on or it.get("nolit", false):
		LB.draw(ci, it.br, float(ph[0]), st)
		return
	# v5 光照：墨落下那一刻取一次这处的光（墨只活 1–2 秒），干的阶段变了才重染（性能：逐格重染是 GDScript 循环，不能每帧 / 每 0.2 秒做）
	if int(it.get("lst", -1)) != st:
		if not it.has("lq"):
			it["lq"] = LB.light_at(g, it.get("cc", Vector2.ZERO), _lights())
		it["lst"] = st
		it["lcol"] = LB.lit_cols(it.br.c[clampi(st, 0, 2)], it.lq)
	LB.draw(ci, it.br, float(ph[0]), st, Vector2.ZERO, it.get("lcol", PackedColorArray()))


## 光照的额外光源：令自己的提灯（暖橙，半径 110）
func _lights() -> Array:
	var o = _lo.get_ref() if _lo != null else null
	if o == null or o.pos == Vector2.INF:
		return []
	return [[_lantern(o) + Vector2(0, 34), 110.0, LAMP, 0.8]]


## 地面贴花层（data_operator.draw_ground_fx → fx_recipe.draw_ground → fx_pxplane.draw_ground 转来）：v5 的洇墨在单位、影子、掉落之下，地砖之上
func draw_ground(o) -> void:
	_step()
	if str(o.id) != "ling" or not _v5on:
		return
	_lo = weakref(o)
	var cv = o.cv
	# 性能：队长 / 队友特效的提亮、去饱和（BatchCanvas.set_mod）会让合批逐顶点重算颜色；洇墨是贴地的暗色，不需要，画这一层时临时关掉
	var keep: Array = [cv.amul, cv.dsat, cv.boost, cv.tint] if cv is BatchCanvas else []
	if not keep.is_empty():
		cv.set_mod(1.0, 0.0, 1.0, 0.0)
	if _v6on and o.pos != Vector2.INF:
		_draw_pool(cv, o)
	for it in _rt:
		if str(it.ly) != "gd" or g.t < float(it.t0) or str(it.k) != "br":
			continue
		_draw_br(cv, it)
	if not keep.is_empty():
		cv.set_mod(keep[0], keep[1], keep[2], keep[3])


func draw_floor(o) -> void:
	_step()
	var cv = o.cv
	if str(o.id) != "ling":
		return
	for it in r.items_for(str(o.id)):   # 金色笔圈帧条（ln_ring）
		if str(it.ly) == "gd" and g.t >= float(it.t0):
			r._draw_strip(cv, str(it.k), int(floor((g.t - float(it.t0)) * 9.0)), it.gp, false, true)
	_lo = weakref(o)
	for it in _rt:
		if _v5on or str(it.ly) != "gd" or g.t < float(it.t0):   # v5：贴地墨改在 draw_ground 画
			continue
		if str(it.k) == "br":
			_draw_br(cv, it)
	if o.pos != Vector2.INF:
		_draw_cups(cv, o)



## v6 提灯暖光池：令脚下一片暖色亮地（椭圆 rx 60 / ry 26，三档 0.2 / 0.13 / 0.07、外缘有序抖点），墨落在这片光里对比自然出来；
## 画在地面贴花层、墨之下；覆盖按 docs/368（常驻，约占屏 0.3%）
func _draw_pool(cv, o) -> void:
	if _pool.is_empty():
		var q := PackedVector2Array()
		var cs := PackedColorArray()
		var W := Color("#ffc98a")
		for yy in range(-14, 14):
			for xx in range(-31, 31):
				var p := Vector2(xx * 2.0, yy * 2.0)
				var d: float = Vector2(p.x / 60.0, p.y / 26.0).length()
				if d >= 1.0:
					continue
				var th: float = LB.BAYER[(xx & 3) + (yy & 3) * 4]
				var al: float = 0.2 if d < 0.45 else (0.13 if d < 0.75 else (0.07 if th < 0.5 else 0.0))
				if al <= 0.0:
					continue
				q.append_array(PackedVector2Array([p, p + Vector2(2, 0), p + Vector2(2, 2), p, p + Vector2(2, 2), p + Vector2(0, 2)]))
				for i in 6:
					cs.append(Color(W, al))
		_pool = {"q": q, "c": [cs, cs, cs], "n": q.size() / 6}
	LB.draw(cv, _pool, 1.0, 0, _sn(o.pos + Vector2(float(o.face) * 8.0, 6.0)))


## v6 刚落墨的亮青溅点：0.2 秒（3 拍）几粒 1 格亮青，第一拍最亮、往外散一点
func _draw_spk(cv, it: Dictionary) -> void:
	var b: int = int(floor((g.t - float(it.t0)) * 15.0))
	if b < 0 or b > 2:
		return
	var col: Color = [TEAL_HI, TEAL, TEAL0][b]
	var c: Vector2 = it.c
	var rr: float = float(it.r) * (0.7 + 0.25 * float(b))
	for i in 7:
		var a: float = TAU * float(i) / 7.0 + Pxp.Fxr_h(int(it.sd) + i) * 0.9
		var d: float = rr * (0.5 + 0.5 * Pxp.Fxr_h(int(it.sd) + i * 7 + 3))
		_px(cv, c + Vector2(cos(a) * d, sin(a) * d * 0.55 - 2.0 * float(b)), col)
	if b == 0:
		_glow(c, TEAL_HI)


## 脚下酒意盏：1–5 个小酒盏在她身后排成一道弧（读 o.gn.drink）
func _draw_cups(cv, o) -> void:
	var n: int = int(o.gn.get("drink", 0)) if o.get("gn") is Dictionary else 0
	if n <= 0:
		return
	var base: Vector2 = o.pos + Vector2(0, 8)
	for i in n:
		var x: float = (float(i) - float(n - 1) * 0.5) * 8.0
		var q: Vector2 = base + Vector2(x, absf(x) * 0.12)
		_blk(cv, q + Vector2(-2, 0), 3.0, 1.0, LAMP_HI)
		_blk(cv, q + Vector2(-2, g.PX), 3.0, 1.0, LAMP)
		_px(cv, q + Vector2(0, g.PX * 2.0), LAMP_DK)


func sort_items(o, out: Array) -> void:
	if str(o.id) != "ling":
		return
	_step()
	for it in _rt:
		if str(it.ly) != "up" or g.t < float(it.t0):
			continue
		var y: float = float(it.get("gy", float((it.get("pos", Vector2.ZERO) as Vector2).y) + 3.0))
		out.append({"lgn": it, "skey": y})
	for k in _lamps:
		var L: Dictionary = _lamps[k]
		out.append({"lgn": {"k": "lamp", "L": L}, "skey": float(L.e.pos.y) + 1.0})
	if false and _v4() and not o.sm.is_empty():   # 皮肤版参考里的金柄剑（11-18 改按原皮，停用）
		for s in o.sm.list:
			if s.gone or str(s.kind) != "xj2":
				continue
			for i in 4:
				var side: float = -1.0 if i % 2 == 0 else 1.0
				var back: bool = i >= 2
				var sp: Vector2 = (s.pos as Vector2) + Vector2(side * (34.0 if back else 48.0), (-6.0 if back else 8.0))
				out.append({"lgn": {"k": "sword", "p": sp, "i": i, "back": back}, "skey": sp.y})


func draw_rt(ci, wrap: Dictionary) -> void:
	var it: Dictionary = wrap.lgn
	match str(it.k):
		"br":
			_draw_br(ci, it)
		"ghost":
			_draw_ghost(ci, it)
		"lamp":
			_draw_lamp(ci, it.L)
		"sword":
			_draw_sword(ci, it)


## v4 金柄长剑：剑身 3 格宽 22 格长（中间一格淡青白刃、两侧浓墨与淡墨边）+ 尖 + 金色护手 7×2 + 剑柄 2×5，剑尖朝下、慢慢上下浮
func _draw_sword(ci, it: Dictionary) -> void:
	var bob: float = g.PX * float((int(g.t * 4.0) + int(it.i)) % 2)
	var p: Vector2 = _sn((it.p as Vector2) + Vector2(0, -34.0 + bob))
	var blade := Color("#dcecec") if not it.back else Color("#a9c4c8")
	_blk(ci, p + Vector2(-g.PX, 0), 1.0, 22.0, Color("#34414d"))
	_blk(ci, p, 1.0, 22.0, blade)
	_blk(ci, p + Vector2(g.PX, 0), 1.0, 21.0, Color("#1c242e"))
	_px(ci, p + Vector2(0, 22.0 * g.PX), blade)
	_px(ci, p + Vector2(0, 23.0 * g.PX), Color("#34414d"))
	_blk(ci, p + Vector2(-3.0 * g.PX, -2.0 * g.PX), 7.0, 1.0, GOLD)
	_blk(ci, p + Vector2(-3.0 * g.PX, -g.PX), 7.0, 1.0, LAMP_DK)
	_blk(ci, p + Vector2(0, -7.0 * g.PX), 1.0, 5.0, LAMP_DK)
	_blk(ci, p + Vector2(g.PX, -7.0 * g.PX), 1.0, 5.0, GOLD)
	_px(ci, p + Vector2(0, -8.0 * g.PX), GOLD)


func draw_over(o) -> void:
	_step()
	var cv = o.cv
	if str(o.id) != "ling":
		return
	_lo = weakref(o)
	_draw_shots(cv, o)
	for it in _rt:
		if str(it.ly) != "over" or g.t < float(it.t0):
			continue
		match str(it.k):
			"br":
				_draw_br(cv, it)
			"star":
				_draw_star(cv, it)
			"drop":
				_draw_drop(cv, it)
			"mote":
				_draw_mote(cv, it, o)
			"spk":
				_draw_spk(cv, it)
	_draw_flash(cv, o)


## v4 宁作吾：令脚下青色水面光圈（一笔圆，水洗色组，开启 0.2 秒写完、持续期间常驻）+ 4 朵白莲沿圈慢慢漂
func _draw_s3_water(cv, o) -> void:
	if _halo.is_empty():
		var ring: Array = _ell(Vector2.ZERO, 64.0, -2.4, -2.4 + TAU * 0.98, 24, 0.42)
		_halo = LB.stroke(ring, 12.0, 8.0, {"poly": true, "start": 1.3, "dry": 0.2, "seed": 77, "pal": "wash", "rim": false})
		var inner: Array = _ell(Vector2.ZERO, 42.0, 0.6, 0.6 + TAU * 0.7, 16, 0.42)
		_halo["inner"] = LB.stroke(inner, 6.0, 3.0, {"poly": true, "start": 1.2, "dry": 0.4, "seed": 78, "pal": "wash", "rim": false})
	var age: float = g.t - _s3_t0
	var k: float = clampf((floor(age * 15.0) + 1.0) / 3.0, 0.0, 1.0)
	var off: Vector2 = _sn(o.pos + Vector2(0, 4))
	LB.draw(cv, _halo, k, 0, off)
	LB.draw(cv, _halo.inner, k, 0, off)
	if age < 0.2:
		return
	for i in 4:   # 白莲：5 瓣（中瓣高）白 + 淡青影 + 金蕊，沿圈慢漂（相位 15 fps 跳）
		var a: float = float(int(g.t * 15.0)) / 15.0 * 0.35 + TAU * float(i) / 4.0
		var lp: Vector2 = o.pos + Vector2(cos(a) * 58.0, sin(a) * 58.0 * 0.42 + 4.0)
		_lotus(cv, _sn(lp))


func _lotus(cv, p: Vector2) -> void:
	var W := Color("#f2f7f2")
	var S := Color("#9fc9cf")
	for c in [[-3, 0, S], [-2, -1, W], [-2, 0, W], [-1, -2, W], [-1, -1, W], [-1, 0, W], [0, -3, W], [0, -2, W], [0, -1, W], [0, 0, S], [1, -2, W], [1, -1, W], [1, 0, W],
			[2, -1, W], [2, 0, W], [3, 0, S], [-1, 1, S], [0, 1, S], [1, 1, S]]:
		_blk(cv, p + Vector2(float(c[0]), float(c[1])) * g.PX * 2.0, 2.0, 2.0, c[2])   # 2 倍格：白莲读得出
	_blk(cv, p + Vector2(0, -2) * g.PX, 2.0, 2.0, GOLD)


## v4：龙头上方白色祥云旋纹（原作）：1 格白线的一圈半螺旋，随龙走；墨龙不画
func _draw_spirals(cv, o) -> void:
	if o.sm.is_empty():
		return
	if _spiral.is_empty():
		var cells: Array = []
		for i in 26:
			var a: float = float(i) / 25.0 * TAU * 1.5
			var rr: float = 1.0 + float(i) / 25.0 * 5.0
			var c := Vector2i(int(round(cos(a) * rr)), int(round(sin(a) * rr * 0.6)))
			if not cells.has(c):
				cells.append(c)
		_spiral = {"cells": cells}
	for s in o.sm.list:
		var kind: String = str(s.kind)
		if s.gone or kind.begins_with("mo") or float(s.t) < 0.5:
			continue
		var bs: float = float(o.B.get("summons", {}).get(kind, {}).get("body", {}).get("scale", 0.5))
		var hgt: float = 150.0 * bs + 8.0   # 帧条 192 画布、脚底 76：头顶约在 0.75 × 192 × scale 之上
		var c0: Vector2 = _sn((s.pos as Vector2) + Vector2(float(s.face) * 6.0, -hgt))
		for c in _spiral.cells:
			_px(cv, c0 + Vector2(c.x, c.y) * g.PX, Color("#eef6f4"))


## 法术飞弹（灯影）：青色水洗外晕（实色分层）裹一团浓墨，墨里一点金灯芯（3×3 + 亮芯 + 十字），抛物线飞；
## 身后一串由大到小的墨点（中间断开两处 = 飞白），每 0.13 秒往下滴一滴墨（Noita 墨滴落地成墨点）
func _draw_shots(cv, o) -> void:
	var shots: Array = o.get("shots") if o.get("shots") is Array else []
	if shots.is_empty():
		return
	var t: int = r.tier(o)
	var H: Dictionary = _head[t]
	var dabs: Array = _head.dab
	var tk: int = int(floor(g.t / 0.13))
	var drop: bool = tk != _drop_tk
	_drop_tk = tk
	if _v4():
		_draw_shots_v4(cv, o, shots, t, drop)
		return
	for s in shots:
		var k: float = clampf(float(s.t) / maxf(0.01, float(s.dur)), 0.0, 1.0)
		var arc: float = 40.0
		var p: Vector2 = (s.p0 as Vector2).lerp(s.p1, k) + Vector2(0, -sin(k * PI) * arc)
		var n_tail: int = 6 if t < 2 else 8
		for i in range(n_tail, 0, -1):
			if i == 3 or i == 6:
				continue
			var kk: float = maxf(0.0, k - 0.04 * float(i))
			var q: Vector2 = (s.p0 as Vector2).lerp(s.p1, kk) + Vector2(0, -sin(kk * PI) * arc)
			LB.draw(cv, dabs[mini(2, (i - 1) / 2)], 1.0, 0 if i < 5 else 1, _sn(q))
		LB.draw(cv, H.halo, 1.0, 0, _sn(p))
		LB.draw(cv, H.core, 1.0, 0, _sn(p))
		# 金芯：墨里透出的一点暗金（2×2 暗金 + 1 格暖橙芯），不加十字亮边，免得和青晕 / 墨团抢（11-18 用户「和中间黄色很冲突」）
		_blk(cv, p + Vector2(-g.PX * 0.5, -g.PX * 0.5), 2.0, 2.0, LAMP_DK)
		_px(cv, p, LAMP)
		_glow(p, LAMP)
		if drop and k > 0.1 and k < 0.9:
			R._grains(o, p + Vector2(0, 8), (s.p0 as Vector2).lerp(s.p1, k).y + 2.0, "ink", 1, {"tier": t})
		if float(s.t) < 0.1:   # 出手那一下提灯处一闪
			_flash[str(o.id)] = maxf(float(_flash.get(str(o.id), -9.0)), g.t - 0.07)


## v4 墨弹：大墨团（纸色底晕）裹金芯（2×2 暗金 + 1 格暖橙），身后一道炭黑墨烟（10 个由大到小的墨点，越后越淡、断开两处 = 飞白）
func _draw_shots_v4(cv, o, shots: Array, t: int, drop: bool) -> void:
	var dabs: Array = _head.v4_dab
	for s in shots:
		var k: float = clampf(float(s.t) / maxf(0.01, float(s.dur)), 0.0, 1.0)
		var arc: float = 40.0
		var p: Vector2 = (s.p0 as Vector2).lerp(s.p1, k) + Vector2(0, -sin(k * PI) * arc)
		# 原皮普攻：一道青色小光弹——青色实心弹头（4×3 美术像素，亮青芯一格）拖 6 格青→暗青的短尾，尾后两三粒墨点
		for i in range(8, 0, -1):
			var kk: float = maxf(0.0, k - 0.03 * float(i))
			var q: Vector2 = (s.p0 as Vector2).lerp(s.p1, kk) + Vector2(0, -sin(kk * PI) * arc)
			if i <= 5:
				var col: Color = TEAL if i <= 2 else TEAL0
				_blk(cv, q + Vector2(-g.PX, -g.PX * 0.5), 2.0 if i <= 3 else 1.0, 2.0 if i <= 3 else 1.0, col)
			elif i % 2 == 0:
				LB.draw(cv, dabs[2], 1.0, 0, _sn(q + Vector2(0, 3)))
		_blk(cv, p + Vector2(-2.0 * g.PX, -g.PX), 4.0, 3.0, TEAL)
		_blk(cv, p + Vector2(-g.PX, -g.PX), 2.0, 1.0, TEAL_HI)
		_px(cv, p, TEAL_HI)
		_glow(p, TEAL_HI)
		if drop and k > 0.1 and k < 0.9:
			R._grains(o, p + Vector2(0, 10), (s.p0 as Vector2).lerp(s.p1, k).y + 2.0, "ink", 2, {"tier": t})
		if float(s.t) < 0.1:
			_flash[str(o.id)] = maxf(float(_flash.get(str(o.id), -9.0)), g.t - 0.07)


## 金星：横长竖短（原作提灯金星），2 拍；精二多四粒青光
func _draw_star(cv, it: Dictionary) -> void:
	var b: int = int(floor((g.t - float(it.t0)) * 15.0))
	if b > 1:
		return
	var c: Vector2 = (it.c as Vector2) + Vector2(0, -10)
	var t: int = int(it.t)
	var L: int = (6 + t) if b == 0 else 3
	for k in range(-L, L + 1):
		var cc: Color = LAMP_HI if absi(k) < 2 else GOLD
		_px(cv, c + Vector2(k * g.PX, 0), cc)
		if absi(k) <= L / 2:
			_px(cv, c + Vector2(0, k * g.PX), cc)
	if t >= 2 and b == 0:
		for q in [Vector2(-6, -5), Vector2(6, -4), Vector2(-5, 5), Vector2(7, 4)]:
			_px(cv, c + q * g.PX * 0.5, TEAL_HI)
	if b == 0:
		_glow(c, LAMP_HI)


## 逍遥的墨珠：水滴形，头上一格亮青，身后两粒小墨点
func _draw_drop(cv, it: Dictionary) -> void:
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 1.0)
	var a: Vector2 = it.a
	var b: Vector2 = it.b
	var p: Vector2 = a.lerp(b, u) + Vector2(0, -sin(u * PI) * 14.0)
	for i in 2:
		var uu: float = maxf(0.0, u - 0.12 * float(i + 1))
		LB.draw(cv, _head.dab[2], 1.0, 0, _sn(a.lerp(b, uu) + Vector2(0, -sin(uu * PI) * 14.0)))
	LB.draw(cv, _head.drop, 1.0, 0, _sn(p))
	_px(cv, p + Vector2(-g.PX, -g.PX * 2.0), TEAL_HI)


func _draw_ghost(ci, it: Dictionary) -> void:
	var name: String = str(DEATH_STRIP.get(str(it.kind), ""))
	var tx: Texture2D = g.tex.get(name) if name != "" and g.tex.has(name) else null
	if tx == null:
		return
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 0.999)
	var fr: int = int(u * 8.0)
	var h: float = ArtS.hires_of(tx)
	var fw: int = tx.get_width() / 8
	var fh: int = tx.get_height()
	var an := Vector2(48.0, 76.0) * h
	var sc: float = g.PX * float(it.get("sc", 0.5)) * VisGrowth.summon_scale(g)
	var fl: float = -1.0 if float(it.face) < 0.0 else 1.0
	var tint := Color(0.42, 0.55, 0.68) if str(it.kind).begins_with("mo") else Color.WHITE
	ci.draw_set_transform(it.pos, 0.0, Vector2(fl * sc / h, sc / h))
	ci.draw_texture_rect_region(tx, Rect2(-an, Vector2(fw, fh)), Rect2(fw * fr, 0, fw, fh), tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 头顶小灯（3 × 4 美术像素）挂一格细绳，2 Hz 浮一格；最后 0.5 秒隔拍闪
func _draw_lamp(ci, L: Dictionary) -> void:
	var e: Dictionary = L.e
	if e.get("dead", false):
		return
	var left: float = float(L.t1) - g.t
	if left < 0.5 and int(floor(g.t * 7.5)) % 2 == 1:
		return
	var bob: float = g.PX if int(floor(g.t * 4.0)) % 2 == 0 else 0.0
	var top: Vector2 = (e.pos as Vector2) + Vector2(-1.5 * g.PX, -float(e.r) * 2.0 - 14.0 + bob)
	_px(ci, top + Vector2(g.PX, -g.PX), LAMP_DK)
	_blk(ci, top, 3.0, 1.0, LAMP_DK)
	_blk(ci, top + Vector2(0, g.PX), 3.0, 2.0, LAMP)
	_px(ci, top + Vector2(g.PX, g.PX), LAMP_HI)
	_blk(ci, top + Vector2(0, 3.0 * g.PX), 3.0, 1.0, LAMP_DK)
	if g.t - float(L.t0) < 0.15:
		_glow(top + Vector2(g.PX, g.PX), LAMP_HI)


## 回魂光点：从龙散去处弧线飞回提灯（0.5 秒，缓入）
func _draw_mote(cv, it: Dictionary, o) -> void:
	if o.pos == Vector2.INF:
		return
	var u: float = clampf((g.t - float(it.t0)) / float(it.life), 0.0, 1.0)
	var a: Vector2 = it.a
	var bb: Vector2 = _lantern(o)
	var ctrl: Vector2 = a.lerp(bb, 0.5) + (bb - a).normalized().orthogonal() * float(it.bow) + Vector2(0, -40.0)
	var k: float = u * u * (3.0 - 2.0 * u)
	var p: Vector2 = _bez(a, ctrl, bb, k)
	var p2: Vector2 = _bez(a, ctrl, bb, maxf(0.0, k - 0.08))
	_px(cv, p2, TEAL0)
	_blk(cv, p + Vector2(-g.PX * 0.5, -g.PX * 0.5), 2.0, 2.0, TEAL_HI)
	_glow(p, TEAL_HI)


## 提灯一闪（技能起手 / 回魂光点到达 / 普攻出手）：提灯处 3 拍暖橙十字
func _draw_flash(cv, o) -> void:
	var t0: float = float(_flash.get(str(o.id), -9.0))
	var b: int = int(floor((g.t - t0) * 15.0))
	if b < 0 or b > 2 or o.pos == Vector2.INF:
		return
	var c: Vector2 = _lantern(o)
	var L: int = [3, 2, 1][b]
	for k in range(-L, L + 1):
		var col: Color = LAMP_HI if absi(k) < 1 else LAMP
		_px(cv, c + Vector2(k * g.PX, 0), col)
		_px(cv, c + Vector2(0, k * g.PX), col)
	if b == 0:
		_glow(c, LAMP_HI)

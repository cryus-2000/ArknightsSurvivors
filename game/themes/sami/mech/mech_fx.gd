extends "res://scripts/core/theme_mechanic.gd"

## 萨米主题 · 敌人攻击特效（docs/401）。只画、不改玩法状态、不抽 g.rng（颗粒随机走自己的 rng）。
## 主形：pixelfx 烘焙帧条 themes/sami/fx/sfx_<键>.png（tools/sami_fx_bake.py，1 纹素 = 2 世界像素）；
## 质感：运行时像素颗粒（2×2 世界像素对齐的方块：火花、碎屑、余烬；暗烟用半透明圆）——Noita 式，颗粒位置按出生时刻解析计算，不逐帧积分。
## 配色照原作 enemy_sm* 预制体（F:/sami_enemy_fx_ref/prefabs/summary.txt）：坍缩系 白 → 钢蓝灰 → 黑；施法者黑针 + 冰蓝；冰爆虫青蓝；利刃黑 + 深红。
## 入口：
##   play(键, 位置, 角度, 缩放)     一次性帧条（其他模块 / Boss 脚本调，g.mech("fx") 判空）
##   sparks / smoke / embers         颗粒
##   on_player_hit                   命中件（躯壳爪击、法术弹迸散、利刃刃片迸散）
##   draw_front(w)                   敌弹之上：帧条 + 颗粒 + 专属弹体（施法者黑针、利刃刃片；设 own_draw 让通用弹体不画）
##   rush(e)                         染污躯壳受击暴冲开始（mech_foes 调）：暴冲期间身后留暗影拖烟 + 上升细线

const Art = preload("res://scripts/art.gd")   # 同行者帧条帧数（enemy_redraw）

const Game = preload("res://scripts/game.gd")

const D = preload("res://scripts/data.gd")

const Bal = preload("res://scripts/core/balance.gd")

const Look = preload("res://scripts/render/look.gd")   # 随从帧条和敌人本体同一套受光封顶

const FD = preload("res://scripts/render/frame_dst.gd")   # 取帧、落点、翻转的统一写法

const Rings = preload("res://themes/sami/mech/warn_ring.gd")

const FX_DIR := "res://themes/sami/fx/"

const PX := 2.0

const P_MAX := 420           # 同屏颗粒上限（网页预算，docs/401 §5）

const S_MAX := 48            # 同屏帧条上限

# 原作色
# 浅色雪地（昧明冻土）上颗粒取原作曲线里的中深段：白 / 淡色会混进雪里（docs/401 §9）
const STEEL := [Color(0.02, 0.024, 0.03), Color(0.06, 0.08, 0.1), Color(0.2, 0.25, 0.31), Color(0.34, 0.4, 0.48)]

const ICE := [Color(0.0, 0.05, 0.16), Color(0.0, 0.14, 0.43), Color(0.12, 0.36, 0.7), Color(0.32, 0.58, 0.83)]

const FROST := [Color(0.0, 0.13, 0.42), Color(0.0, 0.2, 0.55), Color(0.0, 0.38, 0.8), Color(0.1, 0.55, 0.95)]

const ICEL := [Color(0.97, 0.99, 1.0), Color(0.78, 0.93, 1.0), Color(0.58, 0.82, 0.96), Color(0.35, 0.6, 0.85)]   # 冰爆火花：白 → 浅青 → 一点蓝（用户 11-25：别读成蓝色碎块）

const BLOOD := [Color(0.04, 0.0, 0.0), Color(0.62, 0.0, 0.0), Color(1.0, 0.17, 0.11), Color(1.0, 0.58, 0.26)]

var g: Game

var canon   # 双王画面照原作改（themes/sami/mech/twin_canon.gd，docs/448 §10.8，旋钮 boss/twin_canon 缺省 0）

var twarn   # 双王的预警怎么长出来、落下怎么扫掉（themes/sami/mech/twin_warn.gd，docs/448 §10.10，跟旋钮 boss/twin_canon 走）

var leo     # 王令的王者友伴：伏低、扑出、按住咬（themes/sami/mech/twin_leo.gd，docs/448 §10.9，旋钮 boss/canon_runners 缺省 0）

var ccanon   # 克雷松的画面（themes/sami/mech/cresson_canon.gd，docs/448 §12）

var lcanon   # 木裂的画面（themes/sami/mech/lead_canon.gd，docs/448 §13）

var scanon   # 雪祀两只的画面（themes/sami/mech/shaman_canon.gd，docs/448 §15）
var vcanon   # 藤蔓两只的画面（themes/sami/mech/vine_canon.gd，docs/448 §14）
var bcanon   # 利刃、游荡者的画面（themes/sami/mech/blade_canon.gd，docs/448 §16）

var wcanon   # 「萨米的意志」的画面（themes/sami/mech/will_canon.gd，docs/448 §11）

var bul = preload("res://themes/sami/mech/sami_bul.gd").new()   # 萨米 Boss 弹体贴图（样板 v3，docs/401 §19）

var tex := {}

var meta := {}

var strips: Array = []       # [键, 位置, 角度, 出生 t, 缩放]

var parts: Array = []        # [p0, v, 出生 t, 寿命, 颜色, 尺寸, 种类(0 方块 1 暗烟 2 拉伸火花), 重力]

var rushers: Array = []

var rng := RandomNumberGenerator.new()

var hits := {}               # 遥测 / 演示：命中件按来源计数

var marks: Array = []        # 地面受击痕 [位置, 角度, 出生 t, 种类(0 爪痕 1 压痕)]

var own_hurt := true         # combat.hurt 读：本主题不画通用细红受击环

const M_MAX := 12

# 邪魔的利刃 / 游荡者（docs/393 §11.2 新招，docs/401 §11）：黑刃 + 深红刃口 + 白芯；黑雾 = 实心暗紫黑像素块（不做半透明烟团）
const BK := Color(0.05, 0.03, 0.05)

const OLC := Color(0.02, 0.02, 0.04)

const FOG := [Color(0.05, 0.035, 0.06), Color(0.11, 0.07, 0.11), Color(0.2, 0.13, 0.18)]

var blade_list := {}         # id → [e, 最近一次 blade_draw 的 t]（blade.gd.draw 每帧登记，地面 / 顶层两处画）

var bevents: Array = []      # [种类, 位置, a, 触发 t, 已触发]

var bscars: Array = []       # 地上斩痕 [起点, 终点, 出生 t, 宽, 种子]

# 黑雾：程序噪声烤出的柔边雾贴图（alpha 分 5 级台阶保持像素感，1 纹素 = 2 世界像素），不用实心方块
var fog_puff: Array = []     # 4 张 32×32 径向雾团

var fog_band: Texture2D      # 128×32 横向可平铺的雾带（上下边柔）

var puffs: Array = []        # 顶层雾团 [p0, v, 出生 t, 寿命, 尺寸 0, 尺寸 1, 图号, 不透明度]

var gpuffs: Array = []       # 地面雾团（黑毯 / 呼吸 / 预警渗雾，压在单位之下）

var dust_puff: Array = []    # 沙尘贴图（可汗冲阵马后，旋钮 boss/khan_dust）：前 4 张蓬的、后 4 张碎开的；用到才烘

const PUFF_MAX := 160

const FOG_CAP := 12          # 同屏黑雾团上限（11-30 协调人）

var ice_puff: Array = []     # 冰雾团（冰爆 B）

var ice_ev: Array = []       # 冰爆 [位置, r, 出生 t, 冰块表, 霜点表]

# 结局 Boss（docs/401 §14）
const KHAN := [Color(0.16, 0.02, 0.02), Color(0.45, 0.05, 0.04), Color(0.72, 0.1, 0.06), Color(0.95, 0.32, 0.2)]   # 哈兰暗红 4°

const LUKA := Color(0.95, 1.0, 0.3)          # 路加弹环 / 日晷：金黄 64°（docs/393 §11.11）

const LUKA_D := Color(0.3, 0.2, 0.08)        # 路加暗边：深褐

const LUKA_O := Color(1.0, 0.62, 0.15)       # 路加本体 / 出手火光：金橙

const TEALC := [Color(0.03, 0.03, 0.04), Color(0.13, 0.13, 0.16), Color(0.32, 0.33, 0.38), Color(0.52, 0.1, 0.1), Color(0.88, 0.93, 0.98)]   # 11-30 协调人：木裂 = 灰黑 + 冷白 + 暗红（原深青读成绿色根线，不在木裂配色里）；[黑, 深灰, 中灰, 暗红, 冷白]

const LIL := [Color(0.3, 0.16, 0.45), Color(0.54, 0.28, 0.8), Color(0.7, 0.46, 0.95), Color(0.85, 0.7, 1.0), Color(1.0, 0.96, 1.0)]   # 克雷松淡紫 270°

const WILLC := [Color(0.3, 0.22, 0.45), Color(0.62, 0.62, 0.8), Color(0.86, 0.86, 0.98), Color(1.0, 1.0, 1.0)]   # 意志冰白低饱和 + 暗紫边

var lil_puff: Array = []

var lil_band: Texture2D

var sand_floor := false      # 演示夹具开：结局四 Boss 场地「时光之沙」地图还没做，临时铺程序沙地

var sand_tex: Texture2D

const GOUGE := [Color(0.1, 0.13, 0.2), Color(0.26, 0.32, 0.42), Color(0.93, 0.96, 1.0)]   # 爪痕：深槽 / 槽壁 / 翻起的雪唇

const OWN := {"caster": "needle", "blade": "blade", "wanderer": "blade", "khan": "kbul", "lion": "lbul", "will": "wbul", "lead": "tbul", "cresson": "pbul"}


func _init(game: Game) -> void:
	g = game
	canon = preload("res://themes/sami/mech/twin_canon.gd").new(game)
	leo = preload("res://themes/sami/mech/twin_leo.gd").new(game)
	twarn = preload("res://themes/sami/mech/twin_warn.gd").new(game)
	wcanon = preload("res://themes/sami/mech/will_canon.gd").new(game)
	ccanon = preload("res://themes/sami/mech/cresson_canon.gd").new(game)
	lcanon = preload("res://themes/sami/mech/lead_canon.gd").new(game)
	vcanon = preload("res://themes/sami/mech/vine_canon.gd").new(game)
	scanon = preload("res://themes/sami/mech/shaman_canon.gd").new(game)
	bcanon = preload("res://themes/sami/mech/blade_canon.gd").new(game)
	rng.seed = 40121
	var f := FileAccess.open(FX_DIR + "sami_fx.json", FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			meta = j
	for k in meta:
		if k.begins_with("_"):
			continue
		var t = load(FX_DIR + "sfx_%s.png" % k)
		if t != null:
			tex[k] = t
	for i in 4:
		fog_puff.append(_smoke_tex(32, 911 + i))   # 11-30 协调人：模糊黑斑像屏幕污渍 → 硬边像素烟团
	fog_band = _fog_tex(128, 32, 977, false)
	for i in 3:
		ice_puff.append(_fog_tex(32, 32, 1301 + i, true, Color(0.78, 0.92, 0.98), Color(1.0, 1.0, 1.0)))   # 浓处白、稀处浅青   # 亮雪地上要读得出：浓处纯白（比雪亮）、稀处冰蓝
	for i in 3:
		lil_puff.append(_fog_tex(32, 32, 1701 + i, true, Color(0.54, 0.28, 0.8), Color(0.85, 0.7, 1.0)))
	lil_band = _fog_tex(128, 32, 1801, false, Color(0.54, 0.28, 0.8), Color(0.78, 0.6, 1.0))


## 雾贴图：分形噪声 × 边缘衰减（径向 / 上下），颜色在两档暗紫黑之间，alpha 量化 5 级
func _fog_tex(w: int, h: int, seed: int, radial: bool, c_lo := Color(0.2, 0.13, 0.18), c_hi := Color(0.05, 0.035, 0.06)) -> Texture2D:
	var key := "%d|%d|%d|%s|%s|%s" % [w, h, seed, radial, c_lo.to_html(), c_hi.to_html()]
	if not _px_memo.has(key):
		_px_memo[key] = _fog_tex_new(w, h, seed, radial, c_lo, c_hi)
	return _px_memo[key]


## 雾团 / 烟团只算一次：精英化演出、图鉴每搭一局演示都要新建本机制，原来每次重算十几张、约 10 毫秒（docs/50 §54.19）。算好只读，全部加起来不到 0.1 MB
static var _px_memo := {}


func _fog_tex_new(w: int, h: int, seed: int, radial: bool, c_lo: Color, c_hi: Color) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.11 if radial else 0.05
	n.fractal_octaves = 3
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var v: float
			var f: float
			if radial:
				v = n.get_noise_2d(x, y) * 0.5 + 0.5
				var dd: float = Vector2(x - w * 0.5 + 0.5, y - h * 0.5 + 0.5).length() / (w * 0.5)
				f = clampf(1.0 - dd, 0.0, 1.0)
			else:
				var ang: float = TAU * float(x) / float(w)   # 沿长度方向绕圆柱取样 → 首尾无缝
				v = n.get_noise_3d(cos(ang) * 20.0, sin(ang) * 20.0, float(y) * 1.4) * 0.5 + 0.5
				f = clampf(1.0 - absf(y - h * 0.5 + 0.5) / (h * 0.5), 0.0, 1.0)
			f = f * f * (3.0 - 2.0 * f)
			var a: float = clampf((v * 1.5 - 0.2) * f * 1.5, 0.0, 1.0)
			a = floorf(a * 5.0) / 5.0
			var c: Color = c_lo.lerp(c_hi, clampf(v * 1.3 - 0.1, 0.0, 1.0))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return ImageTexture.create_from_image(img)


## 像素烟团（11-30）：噪声扰动的圆团，硬边、不透明，3 档色（上沿受光 FOG[2] / 身 FOG[1] / 下沿暗 FOG[0]）+ 1 格深描边；1 纹素 = 2 世界像素
func _smoke_tex(sz: int, seed: int) -> Texture2D:
	var key := "s%d|%d" % [sz, seed]
	if not _px_memo.has(key):
		_px_memo[key] = _smoke_tex_new(sz, seed)
	return _px_memo[key]


func _smoke_tex_new(sz: int, seed: int) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.16
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var m := PackedByteArray()
	m.resize(sz * sz)
	var c: float = float(sz) * 0.5
	for y in sz:
		for x in sz:
			var d: float = Vector2(float(x) - c + 0.5, (float(y) - c + 0.5) * 1.15).length() / (c - 2.0)
			if d + n.get_noise_2d(x, y) * 0.45 < 0.82:
				m[y * sz + x] = 1
	for y in sz:
		for x in sz:
			if m[y * sz + x] == 0:
				continue
			var up: bool = y > 0 and m[(y - 1) * sz + x] == 0
			var up2: bool = y > 1 and m[(y - 2) * sz + x] == 0
			var dn: bool = y < sz - 1 and m[(y + 1) * sz + x] == 0
			var dn2: bool = y < sz - 2 and m[(y + 2) * sz + x] == 0
			var col: Color = FOG[1]
			if up or (up2 and (x + y) % 2 == 0):
				col = FOG[2]
			elif dn or dn2:
				col = FOG[0]
			img.set_pixel(x, y, col)
	for y in sz:
		for x in sz:
			if m[y * sz + x] == 1:
				continue
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + dd.x
				var yy: int = y + dd.y
				if xx >= 0 and yy >= 0 and xx < sz and yy < sz and m[yy * sz + xx] == 1:
					img.set_pixel(x, y, Color(0.02, 0.01, 0.03))
					break
	return ImageTexture.create_from_image(img)


## 沙尘贴图 24 × 14（1 纹素 = 2 世界像素）：扁椭圆加噪声，硬边、不透明，三档沙色；没有描边，几团叠着才连得成一片。loose = 碎开的
func _dust_tex(seed: int, loose: bool) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.24
	var img := Image.create(24, 14, false, Image.FORMAT_RGBA8)
	for y in 14:
		for x in 24:
			var v: float = n.get_noise_2d(x, y)
			var h: float = (float(y) - 6.5) / 6.5
			if Vector2((float(x) - 11.5) / 11.5, h).length() + v * (1.6 if loose else 0.9) < (0.6 if loose else 0.95):
				h += v * 0.7
				img.set_pixel(x, y, DUSTC[2 if h < -0.35 else (0 if h > 0.35 else 1)])
	return ImageTexture.create_from_image(img)


## ---- 入口
func play(key: String, pos: Vector2, ang := 0.0, k := 1.0) -> void:
	if not tex.has(key):
		return
	if strips.size() >= S_MAX:
		strips.pop_front()
	strips.append([key, pos, ang, g.t, k])


func _add(p0: Vector2, v: Vector2, life: float, col: Color, sz: float, kind := 0, grav := 0.0, delay := 0.0) -> void:
	if parts.size() >= P_MAX:
		parts.pop_front()
	parts.append([p0, v, g.t + delay, life, col, sz, kind, grav])


## 火花：pal 4 阶色（暗 → 亮），stretch = 拉伸成短线（原作 Sparks / suduxian 拉伸粒子）
func sparks(pos: Vector2, ang: float, spread: float, n: int, spd: float, pal: Array, stretch := true, life := 0.3) -> void:
	for i in n:
		var a: float = ang + rng.randf_range(-spread, spread)
		var s: float = spd * rng.randf_range(0.45, 1.0)
		_add(pos, Vector2.from_angle(a) * s, life * rng.randf_range(0.5, 1.0), pal[rng.randi_range(1, 3)], 4.0, 2 if stretch else 0, 0.0)


## 暗烟：原作 smoke（黑 / 深钢蓝，alpha 0.24–0.5，慢慢上浮变大）
func smoke(pos: Vector2, n: int, col: Color, r: float, rise := 18.0, life := 0.9) -> void:
	for i in n:
		var o := Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r) * 0.6)
		_add(pos + o, Vector2(o.x * 0.4, -rise * rng.randf_range(0.6, 1.2)), life * rng.randf_range(0.7, 1.1), col, r * rng.randf_range(0.5, 0.9), 1, 0.0, rng.randf_range(0.0, 0.08))


## 余烬 / 碎屑：2 像素方块，抛起后落下（grav > 0）
func embers(pos: Vector2, n: int, col: Color, spd: float, grav := 120.0, life := 0.7, sz := 2.0) -> void:
	for i in n:
		var a: float = rng.randf_range(-PI, 0.0)
		_add(pos, Vector2.from_angle(a) * spd * rng.randf_range(0.3, 1.0), life * rng.randf_range(0.6, 1.0), col, sz, 0, grav)


## ---- 事件
func on_player_hit(dmg: float, src: Dictionary) -> void:
	if dmg <= 0.0:
		return
	var t: String = str(src.get("src_type", src.get("type", "")))
	var sp: Vector2 = src.get("pos", g.ppos)
	var ang: float = (g.ppos - sp).angle() if sp.distance_to(g.ppos) > 1.0 else -PI * 0.5
	var hp: Vector2 = g.ppos + Vector2(0, -14)
	hits[t] = int(hits.get(t, 0)) + 1
	_tl("player_hit", "%s dmg=%.1f warn=%d" % [t, dmg, 1 if src.get("warn", false) else 0])
	_mark(g.ppos + Vector2(0, 8) - Vector2.from_angle(ang) * 26.0, ang, 0 if t == "husk" else 1)   # 落在队长和来袭方之间，别被队长身子挡住
	match t:
		"husk":
			play("husk_hit", hp - Vector2.from_angle(ang) * 14.0, ang, 1.8)
			sparks(hp, ang, 0.8, 8, 300.0, STEEL)
		"caster":
			play("caster_pop", hp, ang, 1.7)
			sparks(hp, ang, 0.7, 10, 260.0, ICE)
			embers(hp, 6, Color(0.85, 0.93, 1.0), 170.0, 260.0, 0.5, 4.0)
		"blade", "wanderer":
			bcanon.star(hp, g.t)   # 12-01 原作：命中处红色四角星
			var big := false   # 处刑命中（预警结算、斩光刚出手）：顿帧 0.1
			if src.get("warn", false):
				big = bcanon.cutting(g.t)
			var hs_ok: bool = g.vfx.stop(0.1 if big else 0.07, "boss_hit", true)  # 11-30 打击感：命中顿帧（must：干员打怪的顿帧 0.5 秒间隔规则会把这一下吞掉，实录 21 次命中都没停）
			_tl("hitstop", "ok=%d hs=%.2f" % [1 if hs_ok else 0, float(g.hitstop)])
			g.world.kick(Vector2.from_angle(ang), 3, 0.12)        # 轻震 3 px 0.12 秒（用户批过同量级）
			for j in 10:
				var aj: float = ang + rng.randf_range(-0.9, 0.9)
				_add(hp, Vector2.from_angle(aj) * rng.randf_range(160, 320), 0.18, Color(1.6, 1.6, 1.6), 4.0, 3, 0.0)   # 白闪：一圈白像素迸开
			sparks(hp, ang, 0.6, 9, 320.0, BLOOD)
			smoke(hp, 3, Color(0.0, 0.0, 0.0, 0.4), 9.0, 14.0, 0.6)


## 冰爆源石虫（mech_foes._blast 调，替掉占位圈）：白闪 → 冰蓝冲击环（主形）+ 雪块碎屑 + 青色火花 + 灰白烟
## 冰爆源石虫死亡冰爆（用户 11-25 选方向 B 并要深化）：白闪 → 本体炸成三层碎冰（大块带白顶面 / 中块 / 细碎冰闪）抛射、
## 落地弹一次再滑、滑过留霜点；贴地寒雾往外滚着翻卷（冰白雾团两层）；地上留一片霜（冰白点阵，3 秒后按像素蚀掉）。本体不播粉红死亡帧条（mech_foes 标 no_body）
func icebug_blast(pos: Vector2, r: float) -> void:
	var ch: Array = []
	for i in 18:
		var tier: int = 0 if i < 6 else (1 if i < 12 else 2)
		var a: float = TAU * float(i) / 6.0 + rng.randf_range(-0.35, 0.35) + float(tier) * 0.5
		var sp: float = rng.randf_range(0.7, 1.0) * r * [1.15, 1.45, 1.8][tier]
		var vz: float = rng.randf_range(110.0, 170.0) * [0.85, 1.0, 1.15][tier]
		var sz: float = [rng.randf_range(7.0, 9.5), rng.randf_range(4.0, 5.5), 2.0][tier]
		ch.append([a, sp, vz, sz, tier, rng.randf_range(-6.0, 6.0)])
	var fr: Array = []
	for i in 110:
		var aa: float = rng.randf() * TAU
		var rr: float = sqrt(rng.randf()) * r * 0.85
		fr.append([Vector2(cos(aa), sin(aa) * 0.62) * rr, rng.randf(), rng.randi() % 3])
	ice_ev.append([pos, r, g.t, ch, fr])
	if ice_ev.size() > 10:
		ice_ev.pop_front()
	# 寒雾：两层冰白雾团贴地往外滚（外层快、内层慢），带切向分量 → 翻卷
	for i in 14:
		var a2: float = TAU * float(i) / 14.0 + rng.randf_range(-0.2, 0.2)
		var dv := Vector2(cos(a2), sin(a2) * 0.62)
		var tg := Vector2(-dv.y, dv.x) * rng.randf_range(-25.0, 25.0)
		_icefog(pos + dv * 8.0, dv * r * 1.25 + tg, 1.2, rng.randf_range(30.0, 40.0), 1.0)
		_icefog(pos + dv * 4.0, dv * r * 0.6 - tg, 1.6, rng.randf_range(36.0, 48.0), 0.9)
	sparks(pos + Vector2(0, -6), 0.0, PI, 12, 240.0, ICEL, true, 0.3)


func _ice_chunk(w, x: Vector2, y: float, s: float, rot: float, al := 1.0) -> void:
	var pts := PackedVector2Array()
	var top := PackedVector2Array()
	for k in 5:
		var aa: float = rot + float(k) * 1.257 + (0.25 if k % 2 == 0 else -0.15)
		var rr: float = s * (1.0 if k % 2 == 0 else 0.75)
		pts.append(Vector2(x.x + cos(aa) * rr, y + sin(aa) * rr * 0.8))
	var c := Vector2(x.x, y)
	var big: PackedVector2Array = PackedVector2Array()
	for q in pts:
		big.append(c + (q - c) * (1.0 + 2.5 / maxf(s, 1.0)))
	w.tb_poly(big, Color(0.14, 0.24, 0.4, al))                       # 暗边：深蓝灰（不用纯黑）
	w.tb_poly(pts, Color(0.62, 0.86, 0.97, al))                     # 本体：浅青
	w.tb_poly(PackedVector2Array([c, pts[2], pts[3]]), Color(0.3, 0.55, 0.85, al))   # 暗面：只留一小块深一点的蓝
	top.append(c + (pts[0] - c) * 0.9)
	top.append(c + (pts[1] - c) * 0.9)
	top.append(c + (pts[2] - c) * 0.5)
	top.append(c)
	w.tb_poly(top, Color(0.97, 0.99, 1.0, al))
	if s >= 6.0:
		w.tb_poly(PackedVector2Array([c + (pts[0] - c) * 0.75, c + (pts[1] - c) * 0.7, c + (pts[0] - c) * 0.2]), Color(0.95, 0.99, 1.0, al))


func _ice_pos(c: Array, t: float, pos: Vector2) -> Array:
	var a: float = c[0]
	var sp: float = c[1]
	var vz: float = c[2]
	var gg := 520.0
	var t1: float = 2.0 * vz / gg
	var z := 0.0
	var dist := 0.0
	var landed := false
	if t < t1:
		z = vz * t - 0.5 * gg * t * t
		dist = sp * t / t1 * 0.75
	else:
		landed = true
		var tb: float = t - t1
		var vz2: float = vz * 0.32
		var t2: float = 2.0 * vz2 / gg
		if tb < t2:
			z = vz2 * tb - 0.5 * gg * tb * tb
			dist = sp * 0.75 + sp * 0.15 * tb / t2
		else:
			dist = sp * 0.9 + sp * 0.1 * (1.0 - exp(-(tb - t2) * 5.0))
	var dv := Vector2(cos(a), sin(a) * 0.62)
	return [pos + dv * dist, z, landed]


func _draw_ice_ground(w, now: float) -> void:
	var keep: Array = []
	for ev in ice_ev:
		var age: float = now - float(ev[2])
		if age > 4.0:
			continue
		keep.append(ev)
		var pos: Vector2 = ev[0]
		var r: float = ev[1]
		# 地上留霜：先从中心铺开（0.2 秒），3 秒后按像素蚀掉
		var grow: float = clampf(age / 0.2, 0.0, 1.0)
		var er: float = clampf((age - 2.6) / 1.4, 0.0, 1.0)
		# 铺开以后、开始蚀掉之前一点不变：记下三角形接着用（docs/50 §54.20）
		var hold: bool = grow >= 1.0 and er <= 0.0
		if hold and ev.size() > 5:
			w.tb_raw(ev[5][0], ev[5][1])
		var mk: int = w.tb_mark()
		for f in ([] if hold and ev.size() > 5 else ev[4]):
			var q: Vector2 = f[0]
			if q.length() > r * 0.85 * grow or float(f[1]) < er:
				continue
			var pp: Vector2 = _snap(pos + q + Vector2(0, 2))
			var cc: Color = [Color(0.97, 0.99, 1.0), Color(0.75, 0.9, 0.98), Color(0.6, 0.82, 0.95)][int(f[2])]
			var sz: float = 4.0 if int(f[2]) == 0 else 2.0
			if int(f[2]) == 0:
				w.tb_quad(pp + Vector2(0, 2), pp + Vector2(sz, 2), pp + Vector2(sz, 4), pp + Vector2(0, 4), Color(0.55, 0.72, 0.88))   # 白霜下沿一道冰蓝影，亮雪地上读得出
			w.tb_quad(pp, pp + Vector2(sz, 0), pp + Vector2(sz, 2), pp + Vector2(0, 2), cc)
		if hold and ev.size() == 5:
			ev.append([w.tb_cut(mk), w.tb_cut_cols(mk)])
		# 冰块滑过的霜点 + 落地的冰块阴影
		for c in ev[3]:
			if int(c[4]) == 2:
				continue
			for k in 5:
				var tk: float = age - 0.02 - float(k) * 0.06
				if tk <= 0.0:
					continue
				var st: Array = _ice_pos(c, tk, pos)
				if st[2] and age < 2.6 + float(k) * 0.2:
					var pp2: Vector2 = _snap(st[0])
					w.tb_quad(pp2, pp2 + Vector2(2, 0), pp2 + Vector2(2, 2), pp2 + Vector2(0, 2), Color(0.9, 0.96, 1.0))
	ice_ev = keep


func _draw_ice_front(w, now: float) -> void:
	for ev in ice_ev:
		var age: float = now - float(ev[2])
		var pos: Vector2 = ev[0]
		if age < 0.12:
			# 白闪：实心不规则核
			var u: float = age / 0.12
			var rr: float = 12.0 + 10.0 * u
			var pts := PackedVector2Array()
			for k in 8:
				var aa: float = float(k) * 0.785 + 0.3
				pts.append(pos + Vector2(0, -8) + Vector2(cos(aa) * rr * (1.0 if k % 2 else 0.6), sin(aa) * rr * (0.75 if k % 2 else 0.45)))
			w.tb_poly(pts, Color(0.72, 0.93, 1.0) if u > 0.6 else Color(0.97, 0.99, 1.0))
		for c in ev[3]:
			var tt: float = age - 0.02
			if tt <= 0.0 or tt > 1.9:
				continue
			var st: Array = _ice_pos(c, tt, pos + Vector2(0, -4))
			var p: Vector2 = st[0]
			var z: float = st[1]
			var melt: float = clampf((1.9 - tt) / 0.4, 0.0, 1.0)
			if int(c[4]) == 2:
				# 细碎冰闪：白 / 冰青两色 2 像素，空中闪
				if int(tt * 20.0) % 3 != 0:
					var pp: Vector2 = _snap(p - Vector2(0, z))
					w.tb_quad(pp, pp + Vector2(2, 0), pp + Vector2(2, 2), pp + Vector2(0, 2), Color(0.97, 0.99, 1.0) if int(c[5] * 10.0) % 2 == 0 else Color(0.75, 0.92, 1.0))
				continue
			if z > 1.0:
				var sh: Vector2 = _snap(p)
				w.tb_quad(sh - Vector2(3, 0), sh + Vector2(3, 0), sh + Vector2(3, 2), sh - Vector2(3, 2), Color(0.42, 0.48, 0.6, 0.7))
			var spin: float = float(c[5]) * minf(tt, 0.45) if not st[2] else float(c[5]) * 0.45
			_ice_chunk(w, p, p.y - z, float(c[3]) * (0.5 + 0.5 * melt), spin)
	w.tb_flush()


## 染污躯壳受击暴冲（mech_foes.enemy_spd 调）
func rush(e: Dictionary) -> void:
	if not rushers.has(e):
		rushers.append(e)
	smoke(e.pos, 2, Color(0.86, 0.92, 0.97, 0.35), 7.0, 20.0, 0.35)   # 12-03：原作 smsbr_buff 暗烟一群叠成大团灰墨 → 浅冰雾、快散


## 受击地面痕：爪痕（躯壳）= 三道斜划深槽 + 翻起的雪唇；其他 = 一圈被踩碎的雪块压痕（不画细环，docs/401 §10）
func _mark(pos: Vector2, ang: float, kind: int) -> void:
	if marks.size() >= M_MAX:
		marks.pop_front()
	marks.append([pos, ang, g.t, kind])
	# 踢起的雪块：暗面 + 亮面两色，亮雪地上靠暗面读出来
	embers(pos, 5, GOUGE[1], 130.0, 300.0, 0.45, 4.0)
	embers(pos, 4, GOUGE[2], 110.0, 300.0, 0.45, 4.0)


## 紧贴地砖（云影 / 贴地吹雪 / 薄纱之下）：雪崩 v4 与冰凌列落砸坑直接重画地面（12-09）
## 地砖层只重画位移 + 增益（之上还有云影 / 贴地吹雪 / 圈内压暗，会把对比压平）；浪顶发白、前坡暗影、刨痕、坑沿翻雪在 draw_ground 再画一遍（雾之上、单位之下）
func draw_floor(w) -> void:
	_crater_ground(w, g.wcv, g.t, false)
	w.tb_flush()


func draw_ground(w) -> void:
	if sand_floor:
		_draw_sand_floor(w)
	var pf: bool = g.prof_on
	var t0: int = Time.get_ticks_usec() if pf else 0
	_draw_ice_ground(w, g.t)
	_crater_ground(w, g.wcv, g.t, true)
	if canon.on():
		_land_bursts(true)
	_final_ground(w, g.t)
	_fin_ground(w, g.wcv, g.t)
	if pf: t0 = g.prof_add("fx_final_ground", t0)
	_blade_ground(w, g.t)
	if canon.on():
		twarn.leave(self, w, g.wcv, g.t)
	if not cavs.is_empty():
		_cav_ground(w, g.wcv, g.t)   # 压在马道预警之上、单位之下
	if leo.busy():
		leo.ground(self, w, g.wcv, g.t)
	if canon.on():
		_twin_low(w)
	_will_canon(w, g.t, 1)
	_cres_canon(w, g.t, 1)
	_lead_canon(w, g.t, 1)
	_vine_canon(w, g.t, 1)
	_sham_canon(w, g.t, 1)
	_bld_canon(w, g.t, 1)
	if pf: t0 = g.prof_add("fx_blade_ground", t0)
	if marks.is_empty():
		return
	var now: float = g.t
	var keep: Array = []
	for m in marks:
		var age: float = now - float(m[2])
		if age >= 1.4 or age < 0.0:
			continue
		keep.append(m)
		var fade: float = 1.0 - clampf((age - 0.7) / 0.7, 0.0, 1.0)
		var grow: float = clampf(age / 0.09, 0.0, 1.0)   # 划开的过程：前 0.09 秒从起点拉到全长
		var p0: Vector2 = m[0]
		if int(m[3]) == 0:
			var d := Vector2.from_angle(float(m[1]) + 1.05)
			var n := d.orthogonal()
			for i in 3:
				var off: float = (float(i) - 1.0) * 13.0
				var L: float = (58.0 - absf(off) * 0.9) * grow
				var a: Vector2 = p0 + n * off - d * 29.0 + d * 4.0 * float(i)
				var b: Vector2 = a + d * L
				var mid: Vector2 = (a + b) * 0.5
				var wd: float = 6.0 - absf(off) * 0.12
				_gouge(w, a, b, mid + n * wd, mid - n * wd, fade, n)
		else:
			var rr: float = 14.0 + 6.0 * grow
			for i in 7:
				var aa: float = float(i) * TAU / 7.0 + float(m[1])
				var q: Vector2 = p0 + Vector2(cos(aa), sin(aa) * 0.55) * rr
				var s := 4.0 + float(i % 3) * 2.0
				var c1 := GOUGE[0]
				c1.a = 0.85 * fade
				var c2 := GOUGE[2]
				c2.a = fade
				w.tb_quad(_snap(q), _snap(q) + Vector2(s, 0), _snap(q) + Vector2(s, s * 0.6), _snap(q) + Vector2(0, s * 0.6), c1)
				w.tb_quad(_snap(q) + Vector2(0, -2), _snap(q) + Vector2(s, -2), _snap(q) + Vector2(s, 0), _snap(q), c2)
	marks = keep
	w.tb_flush()


func _gouge(w, a: Vector2, b: Vector2, l: Vector2, r: Vector2, fade: float, n: Vector2) -> void:
	var lip := GOUGE[2]
	lip.a = fade
	var wall := GOUGE[1]
	wall.a = 0.9 * fade
	var deep := GOUGE[0]
	deep.a = 0.95 * fade
	w.tb_poly(PackedVector2Array([a, l + n * 2.0, b, r - n * 2.0]), lip)    # 翻起的雪唇（亮，压在槽外沿）
	w.tb_poly(PackedVector2Array([a, l, b, r]), wall)
	w.tb_poly(PackedVector2Array([a.lerp(b, 0.08), l.lerp(r, 0.25), b.lerp(a, 0.1), r.lerp(l, 0.25)]), deep)


## ---- 绘制
func draw_front(w) -> void:
	var cv = g.wcv
	var now: float = g.t
	_ab_tick()
	var pf: bool = g.prof_on   # --prof 细分（docs/50 §37）：只在测量时打点
	var t0: int = Time.get_ticks_usec() if pf else 0
	_tick_rush(now)
	bul.tick()
	_own_bullets(cv, now)
	if pf: t0 = g.prof_add(_pk("fx_own_bul"), t0)
	puffs = _draw_puffs(cv, puffs, now)
	if pf: t0 = g.prof_add("fx_puffs", t0)
	_blade_front(w, now)
	if pf: t0 = g.prof_add("fx_blade_front", t0)
	_draw_ice_front(w, now)
	_final_front(w, cv, now)
	_fin_front(w, cv, now)
	_will_weather(w, cv, now)
	_twin_turn(w, cv, now)
	if pf: t0 = g.prof_add("fx_final_front", t0)
	# 帧条（旋转要换画布变换，画完复位，后面的合批三角形要求单位矩阵）
	var keep: Array = []
	for s in strips:
		var m: Dictionary = meta[s[0]]
		var fi: int = int((now - float(s[3])) * float(m.fps))
		if fi >= int(m.frames) or fi < 0:
			continue
		keep.append(s)
		var sz := Vector2(float(m.size[0]), float(m.size[1]))
		var org := Vector2(float(m.origin[0]), float(m.origin[1]))
		var k: float = float(s[4]) * PX
		cv.draw_set_transform(s[1], float(s[2]), Vector2(k, k))
		cv.draw_texture_rect_region(tex[s[0]], Rect2(-org, sz), Rect2(Vector2(sz.x * fi, 0), sz))
	strips = keep
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 颗粒
	var live: Array = []
	for p in parts:
		var age: float = now - float(p[2])
		var life: float = p[3]
		if age >= life:
			continue
		live.append(p)
		if age < 0.0:
			continue
		var u: float = age / life
		var pos: Vector2 = p[0] + p[1] * age + Vector2(0, 0.5 * float(p[7]) * age * age)
		var col: Color = p[4]
		match int(p[6]):
			1:
				var c := Color(col.r, col.g, col.b, col.a * (1.0 - u) * minf(1.0, age * 8.0))
				w.tb_circle(pos, float(p[5]) * (0.7 + 0.6 * u), c, 0.8, 10)
			2:
				var v: Vector2 = p[1] * (1.0 - u * 0.6)
				var tail: Vector2 = pos - v * 0.05
				var c2 := col.lerp(Color(col.r * 0.3, col.g * 0.3, col.b * 0.35), u)
				c2.a = 1.0 - u * u
				w.tb_line(_snap(tail), _snap(pos), c2, float(p[5]) * 0.75)
			3:
				var q3 := _snap(pos)
				var s3: float = maxf(PX, floorf(float(p[5]) * (1.0 - u * 0.75) / PX) * PX)
				w.tb_quad(q3, q3 + Vector2(s3, 0), q3 + Vector2(s3, s3), q3 + Vector2(0, s3), col)
			4:   # 火苗（哈兰的战意，twin_canon.fervor）：边升边收，亮红 → 暗红 → 黑
				var s4: float = maxf(PX, floorf(float(p[5]) * (1.0 - u * 0.7) / PX) * PX)
				var q4 := _snap(pos - Vector2(s4, s4) * 0.5)
				w.tb_quad(q4, q4 + Vector2(s4, 0), q4 + Vector2(s4, s4), q4 + Vector2(0, s4), KHAN[3] if u < 0.24 else (KHAN[2] if u < 0.5 else (KHAN[1] if u < 0.7 else Color(0.09, 0.06, 0.08))))
			_:
				var c3 := col
				c3.a = 1.0 - u * u
				var q := _snap(pos)
				var sz: float = maxf(PX, floorf(float(p[5]) / PX) * PX)
				w.tb_quad(q, q + Vector2(sz, 0), q + Vector2(sz, sz), q + Vector2(0, sz), c3)
	parts = live
	w.tb_flush()
	if pf: g.prof_add("fx_parts", t0)


func _snap(p: Vector2) -> Vector2:
	return (p / PX).floor() * PX


## 暴冲中的躯壳：每 0.07 秒在身后留一团暗烟 + 偶尔一根上升细线（原作 smsbr_buff_01：Line01 上升线 + smoke 暗烟 0.02,0.05,0.08）
func _tick_rush(now: float) -> void:
	if rushers.is_empty():
		return
	var keep: Array = []
	for e in rushers:
		if e.dead or now >= float(e.get("hr_until", 0.0)):
			continue
		keep.append(e)
		if now - float(e.get("sfx_rt", -9.0)) >= 0.12:
			e["sfx_rt"] = now
			var back: Vector2 = e.pos + Vector2(rng.randf_range(-5, 5), rng.randf_range(-4, 4) + float(e.r) * 0.6)
			_add(back, Vector2(0, -14), 0.3, Color(0.86, 0.92, 0.97, 0.4), 5.0, 1)   # 12-03：贴地踢起的浅冰雾（原暗烟 0.07 秒一团、留 0.5 秒）
			if rng.randf() < 0.5:
				_add(e.pos + Vector2(rng.randf_range(-10, 10), -rng.randf_range(4, 24)), Vector2(0, -60), 0.35, Color(0.75, 0.8, 0.86), 2.0, 2)
	rushers = keep

## 专属弹体：施法者黑针（原作 smwiz bullet：黑菱形 0.02 + 冰蓝白淡晕 0.87,0.91,0.99 α0.22 + 身后白 → 钢蓝 → 黑火花）；
## 利刃刃片（原作 smgrd bullet01 黑 + bullet02 红 1,0.1,0.1：黑刃身、红刃口、白芯线，沿飞行方向）
## 萨米 Boss 弹并入水月现行弹（docs/spec/bullets.md §1，三档半径 4.5 / 6 / 9 美术格、本色柔光 + 白芯）：首次用到时向 render/boss_bullet_draw.gd 登记
## 色带（白 → 淡 → 亮 → 主 → 深 + 暗边）/ [小弹, 中大弹弹形] / 环境粒子。利刃 / 游荡者：暗红柔光 + 白芯 + 深描边（12-01 协调人：
## 墨黑无彩版在雪地上读成黑方珠，没有本色柔光；和处刑斩线 / 刑道同一色系），小弹尖刃（菱）、中大弹米粒（泪滴），沿途掉暗红余烬
## 12-03 协调人返工（用户：冰柱弹不明显、双王弹丑、为什么又改回去）：十只 Boss + 施法者全部并回水月现行弹（docs/spec/bullets.md §1），
## sami_bul 立体贴图 / _press_px 小件 / 冰锥 / 刻度 / 星屑 / 圆盘弹作废。色带按 docs/393 §11 专属色；低饱和的意志 / 木裂靠深暗边 + 中间调本体在雪地上读
const BB_RAMP := {
	# 12-01 用户定 B：暗红柔光 + 白芯刃光
	"blade": [Color8(255, 246, 240), Color8(236, 120, 110), Color8(200, 44, 44), Color8(150, 14, 26), Color8(84, 4, 12), Color8(30, 2, 6)],
	"shaman": [Color8(244, 245, 255), Color8(196, 202, 252), Color8(150, 160, 246), Color8(84, 92, 230), Color8(40, 44, 150), Color8(12, 12, 54)],     # 冰靛 235°
	"shaman2": [Color8(244, 245, 255), Color8(186, 188, 246), Color8(130, 132, 232), Color8(66, 66, 199), Color8(34, 32, 128), Color8(10, 10, 46)],    # 深靛 238°
	"vine": [Color8(255, 244, 226), Color8(230, 200, 160), Color8(200, 152, 98), Color8(158, 104, 54), Color8(96, 60, 28), Color8(34, 20, 10)],      # 12-07 协调人：藤绿和经验 / 源石标记撞色 → 土褐 30°（原藤绿 104°）
	"vine2": [Color8(246, 246, 224), Color8(208, 210, 166), Color8(168, 170, 110), Color8(122, 126, 68), Color8(72, 76, 36), Color8(30, 26, 12)],     # 12-07 协调人：苔绿 130° 撞色 → 低饱和苔褐 62°
	"will": [Color8(255, 255, 255), Color8(240, 245, 255), Color8(214, 224, 240), Color8(178, 189, 214), Color8(62, 80, 118), Color8(18, 24, 46)],     # 芯白、身子冰白低饱和三档、深蓝边（docs/448 §11.2）
	"lead": [Color8(255, 236, 226), Color8(232, 176, 160), Color8(190, 96, 78), Color8(140, 44, 36), Color8(84, 30, 22), Color8(30, 12, 8)],   # 12-03 协调人：浅白圆弹在雪地上又淡又碎 → 木裂专属深木褐 / 暗红     # 霜白 → 暗霜，暗边暗红（木裂拖尾色）
	"cresson": [Color8(255, 245, 255), Color8(236, 216, 255), Color8(217, 179, 255), Color8(179, 117, 242), Color8(124, 64, 196), Color8(40, 16, 64)],  # 淡紫 270°
	"khan": [Color8(255, 240, 230), Color8(246, 170, 160), Color8(230, 89, 77), Color8(199, 56, 46), Color8(140, 24, 20), Color8(46, 6, 6)],           # 暗红 4°
	"lion": [Color8(255, 246, 226), Color8(232, 210, 164), Color8(206, 172, 108), Color8(166, 128, 62), Color8(108, 80, 34), Color8(50, 32, 12)],      # 12-07 协调人：亮黄绿刺眼 → 压暗低饱和的暗金 40°（同 WPAL[8] 深铜 / 金橙），暗边深褐
	"caster": [Color8(255, 255, 255), Color8(206, 236, 252), Color8(150, 212, 246), Color8(60, 170, 230), Color8(24, 96, 150), Color8(8, 24, 48)],     # 小怪冰蓝 194°（主题小怪色，Boss 不用）
}

## [小弹, 中大弹] 弹形（只用小圆弹 orb / 米粒 drop / 尖刃 diamond）+ 环境粒子；双王同场：哈兰米粒、路加圆弹，形状也分开
const BB_SHAPE := {
	"shaman": [["orb", "drop"], ["glint", 0.1, 0.15, 0.35]], "shaman2": [["orb", "drop"], ["glint", 0.1, 0.15, 0.35]],
	"vine": [["orb", "orb"], ["debris", 0.3, 0.4, 0.8]], "vine2": [["orb", "orb"], ["debris", 0.3, 0.4, 0.8]],   # 土块、断枝边飞边掉渣，落地停住
	"will": [["orb", "drop"], ["glint", 0.08, 0.15, 0.35]], "lead": [["orb", "orb"], ["glint", 0.08, 0.15, 0.35]],
	"cresson": [["orb", "drop"], ["mote", 0.15, 0.3, 0.7]], "khan": [["orb", "drop"], ["ember", 0.15, 0.3, 0.7]],
	"lion": [["orb", "orb"], ["glint", 0.15, 0.2, 0.45]], "caster": [["drop", "drop"], ["glint", 0.05, 0.15, 0.3]],
}

## 12-22 第三步补充 B23：Boss 脚本用 bshape 指定的弹形 [弹形, 半径]（boss_bullet_draw._kind 按 r 推不出来），出场时一起预生成。
## 雪祀冰棱 _ice（小 / 中档冰碴子 7、大档 8.5）；藤蔓冻土块 6 / 8.5 / 4.5、断枝 7、熔岩滴 6 / 4.5；
## 意志冰凌 6 / 7 / 8（深根亮尖，照头顶砸下来那一根缩的）、雪团 6 / 4.5；木裂棘刺 7、黑雪 6.5 / 9、雪球 6 / 4.5
const BB_XSHAPE := {
	"shaman": [["splint", 7.0], ["splint", 8.5], ["snow", 6.0]], "shaman2": [["splint", 7.0], ["splint", 8.5], ["snow", 6.0], ["flake", 6.5]],   # 雪团 6 = 余波的雪
	"vine": [["lump", 6.0], ["lump", 8.5], ["twig", 7.0], ["lava", 6.0], ["lava", 4.5]], "vine2": [["lump", 6.0], ["lump", 8.5], ["lump", 4.5], ["twig", 7.0]],
	"will": [["icicle", 6.0], ["icicle", 7.0], ["icicle", 8.0], ["snow", 6.0], ["snow", 4.5]], "lead": [["thorn", 7.0], ["flake", 6.5], ["flake", 9.0], ["snow", 6.0], ["snow", 4.5]],
}

## 小怪各打什么弹（原作特效解包 docs/401 §4）：雪怪术师组长 = 冰弹；寒霜 = 冰屑；着铠术师 = 黑紫的法术团。歪曲施法者的黑针单独登记在上面
const MOB_SHAPE := {"snmage": "splint", "frostd": "splint", "uamord": "umbra"}

var _bb_reg := false


## 往弹体类里登记本主题的弹（烘图集的 tests/bullet_atlas_test 也走这里）
static func reg_bullets(bb, canon_on := true) -> void:
	for t in ["blade", "wanderer"]:
		bb.register(t, BB_RAMP.blade, ["qi", "qi"], ["ember", 0.15, 0.3, 0.7], true, 11.0)   # 12-01 合并减数：重弹（tier 3 r12）美术半径 11，比大弹 9 大一档   # 显形期也画成刃光（不出方块点环）   # 12-01 用户：三档都是弧形刃光；余烬 0.15（泡影 0.1）   # 12-01 用户：三档都是刃片
	for t in BB_SHAPE:
		bb.register(t, BB_RAMP[t], BB_SHAPE[t][0], BB_SHAPE[t][1], true, 0.0, t == "caster", true)   # 12-03 协调人：雪地上加粗暗边 + 亮芯 + 浅光晕   # 显形期也由水月弹画（由小长大）；施法者是小怪弹
		if BB_XSHAPE.has(t) and bb.has_method("add_shapes"):
			bb.add_shapes(t, BB_XSHAPE[t])   # 12-22 第三步补充 B23：脚本 bshape 弹形一起预生成
	if canon_on:
		bb.add_shapes("khan", [["cinder", 4.0], ["cinder", 3.5]])   # twin.gd shot()：双王的弹都收到这几档
		bb.add_shapes("lion", [["sand_o", 4.5], ["sand_o", 3.5], ["dial", 4.9]])
	bb.add_shapes("cresson", [["star4", 7.0]])
	bb.register("mob_s", bb.MOB_RAMP, ["bead", "bead"], ["drip", 0.0, 0.5, 0.9], false, 0.0, false, true)   # 小怪弹：雪地上加粗暗边
	bb.mob_shapes("mob_s", MOB_SHAPE)


func _bb_on() -> bool:
	var w = g.get("world")
	if w == null or w.get("bbv2") == null:
		return false
	if not _bb_reg:
		_bb_reg = true
		reg_bullets(w.bbv2, canon.on())
	return w.bbv2.on()


func _own_bullets(cv, now: float) -> void:
	var bb_on: bool = _bb_on()   # 12-01 减负：每帧查一次（原每颗弹查一次）
	for b in g.ebullets:
		if b.life <= 0.0:
			continue
		var st: String = str(b.get("src_type", ""))
		if bb_on and (b.get("boss", false) or st == "caster") and (BB_RAMP.has(st) or st == "wanderer") and not b.has("wv"):   # 12-03 弧形刃 / 冲击波（wv 组）一律走 _long_wave 画成一整道
			continue   # 12-01 / 12-03 用户定（docs/spec/bullets.md §1）：萨米全部 Boss 弹 + 施法者弹改用水月现行弹（render/boss_bullet_draw.gd），这里不画
		if b.has("wv") and (st == "blade" or st == "wanderer"):
			# 12-03：弧形刃 / 冲击波一律整道画（不论 mc 标记）；之前没走到这里的组被水月弹逐颗画成一串红色小月牙
			b["sfx_seen"] = true
			b["own_draw"] = true
			b["sfx_own"] = true
			var vw: Vector2 = b.vel if (b.vel as Vector2).length_squared() >= 1.0 else b.get("v0", Vector2.RIGHT)
			_long_wave(cv, b, vw)
			continue
		if b.get("mc", false) and bul.has_type(st):
			_sami_bullet(cv, b, st)
			continue
		var kind: String = OWN.get(st, "")
		if kind == "":
			continue
		if kind == "blade" and not b.get("mc", false):
			continue
		if not b.get("sfx_seen", false):
			b["sfx_seen"] = true
			b["own_draw"] = true
			b["sfx_own"] = true   # 光学拖尾 / 照地光 / Boss 弹拖尾也跳过（optical_particles、optical、bullet_fx）
			if kind == "needle":
				play("caster_star", b.pos + Vector2(0, -16), 0.0, 1.7)
		var v: Vector2 = b.vel
		var a: float = v.angle() if v.length_squared() > 1.0 else float(b.get("ang", 0.0))
		var d := Vector2.from_angle(a)
		var nrm := d.orthogonal()
		var bp: Vector2 = b.pos + Vector2(0, -16)
		if kind == "wbul" or kind == "tbul" or kind == "pbul":
			_fin_bullet(cv, b, kind, now)
			continue
		if kind == "kbul":
			# 哈兰弹（协调人 11-25：按水月最终 Boss 同档放大）：白芯 + 暗红环 + 暗边，半径 11（判定不变），身后暗红锥尾
			var R := 14.0
			cv.draw_polygon(PackedVector2Array([bp + nrm * R * 0.8, bp - d * 44.0, bp - nrm * R * 0.8]),
				PackedColorArray([Color(KHAN[2], 0.8), Color(KHAN[1], 0.0), Color(KHAN[2], 0.8)]))
			cv.draw_circle(bp, R + 3.5, Color(0.1, 0.01, 0.01))
			cv.draw_circle(bp, R, KHAN[2])
			cv.draw_circle(bp, R * 0.78, KHAN[3])
			cv.draw_circle(bp, R * 0.5, Color(1.0, 0.96, 0.92))
			continue
		if kind == "lbul":
			# 路加弹（协调人 11-25：别是一圈小点）：同哈兰弹档，白芯 + 金黄 64° 环 + 深褐暗边 + 金黄锥尾，可见半径 12（判定不变）
			var RL := 12.0
			cv.draw_polygon(PackedVector2Array([bp + nrm * RL * 0.8, bp - d * 38.0, bp - nrm * RL * 0.8]),
				PackedColorArray([Color(LUKA, 0.75), Color(LUKA_O, 0.0), Color(LUKA, 0.75)]))
			cv.draw_circle(bp, RL + 3.0, LUKA_D)
			cv.draw_circle(bp, RL, LUKA_O)
			cv.draw_circle(bp, RL * 0.8, LUKA)
			cv.draw_circle(bp, RL * 0.48, Color(1.0, 1.0, 0.94))
			continue
		if kind == "needle":
			# 敌弹规格（docs/392 §6）：白芯 + 冰蓝色环 + 黑靛暗边（原作黑针收成暗边），沿飞行方向拉长的米粒；
			# 身后一条由冰蓝到透明的锥形拖尾 + 白芯短尾 + 碎冰颗粒。1 倍全景（镜头缩小）在亮雪地上也要一眼看到（11-25 协调人退回）
			var L := 22.0
			var W := 9.0
			var TL := 64.0
			var ice := Color(0.3, 0.6, 1.0)
			cv.draw_polygon(PackedVector2Array([bp + nrm * W * 0.85, bp - d * TL, bp - nrm * W * 0.85]),
				PackedColorArray([Color(ice, 0.8), Color(ice, 0.0), Color(ice, 0.8)]))
			cv.draw_polygon(PackedVector2Array([bp + nrm * 3.0, bp - d * TL * 0.55, bp - nrm * 3.0]),
				PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.9)]))
			var dk := Color(0.03, 0.04, 0.12)
			cv.draw_colored_polygon(PackedVector2Array([bp + d * (L + 3.0), bp + nrm * (W + 2.5), bp - d * (L * 0.75 + 3.0), bp - nrm * (W + 2.5)]), dk)
			cv.draw_colored_polygon(PackedVector2Array([bp + d * L, bp + nrm * W, bp - d * L * 0.75, bp - nrm * W]), Color(0.36, 0.66, 1.0))
			cv.draw_colored_polygon(PackedVector2Array([bp + d * L * 0.7, bp + nrm * W * 0.45, bp - d * L * 0.45, bp - nrm * W * 0.45]), Color(1, 1, 1))
			if now - float(b.get("sfx_tt", -9.0)) > 0.04:
				b["sfx_tt"] = now
				_add(bp - d * 14.0 + nrm * rng.randf_range(-6, 6), -v * 0.12 + nrm * rng.randf_range(-25, 25), 0.4, [Color(1, 1, 1), Color(0.2, 0.45, 0.9), dk][rng.randi() % 3], 4.0, 0)
		else:
			# 碎刃（用户 11-25：旋转红月牙「太幽默」）：贴地滑行的竖刃，刃身朝前微倾，身后犁出黑雾 + 火星；显形期从雾里竖起。
			# 尺寸照水月中期 Boss 弹同档：高 = r × 3.4（中 24 / 大 34），宽 = r × 1.2
			var r0: float = float(b.get("r", 7.0))
			var hold_t: float = float(b.get("hold", 0.0))
			var ag: float = float(b.get("age", 1.0))
			var up: float = clampf(ag / maxf(0.12, hold_t), 0.0, 1.0) if hold_t > 0.0 else clampf(ag / 0.1, 0.0, 1.0)
			up = 1.0 - (1.0 - up) * (1.0 - up)
			var base: Vector2 = b.pos
			_stand_blade(cv, base, maxf(r0 * 3.4, 32.0) * up, maxf(r0 * 1.2, 13.0), d, 0.25)
			if now - float(b.get("sfx_tt", -9.0)) > 0.05:
				b["sfx_tt"] = now
				_fog(base - d * 10.0, 1, 0.45, 0.0, true, 0.55, -v * 0.15)
				if rng.randf() < 0.5:
					_add(base, -v * 0.2 + nrm * rng.randf_range(-30, 30), 0.25, BLOOD[rng.randi_range(2, 3)], 2.0, 2)


## 萨米 Boss 弹（用户 11-26 通过样板 v3）：白芯 + 原作意象形状 + 霜气贴图，按飞行方向取 16 向之一；
## 尺寸：主力 24 / 米弹叶形 24×13 / 月牙 22；成片铺满的招（b.sfx_small，sami_boss.shot 的 small）和 tier 0 用 19；显形期（hold）淡入 + 由小变大
func _sami_bullet(cv, b: Dictionary, st: String) -> void:
	if not b.get("sfx_seen", false):
		b["sfx_seen"] = true
		b["own_draw"] = true
		b["sfx_own"] = true
		bul.warm(st)
	var v: Vector2 = b.vel
	if v.length_squared() < 1.0:
		v = b.get("v0", Vector2.RIGHT)
	var a: float = v.angle()
	var crescent: bool = st == "blade" or st == "wanderer"
	if crescent:
		if b.has("wv"):
			_long_wave(cv, b, v)
		else:
			_wave_bullet(cv, b, v)
		return
	if st in PRESS_ST and (b.get("sfx_small", false) or (st == "cresson" and b.has("turn"))):
		_press_bullet(cv, b, st, v)   # 11-30 结局压力层：小而统一、和主招明暗 / 形状分开
		return
	var sz: int = 22 if crescent else (19 if (b.get("sfx_small", false) or int(b.get("tier", 1)) == 0) else 24)
	var tx: ImageTexture = bul.tex(st, sz, a)
	var k: float = 1.0
	var al: float = 1.0
	var hold: float = float(b.get("hold", 0.0))
	if hold > 0.0 and float(b.get("age", 0.0)) < hold:
		var u: float = clampf(float(b.age) / hold, 0.0, 1.0)
		k = 0.6 + 0.4 * u
		al = 0.35 + 0.65 * u
	var sz2: Vector2 = Vector2(tx.get_width(), tx.get_height()) * PX * k
	var bp: Vector2 = b.pos + Vector2(0, -16)
	cv.draw_texture_rect(tx, Rect2(_snap(bp - sz2 * 0.5), sz2), false, Color(1, 1, 1, al))


## 刃波（剑气月牙，11-30 协调人：像素多帧、同一套 7 色、硬边、有拖影和碎散）：帧条 wave.png（tools/sami_wavepix_gen.py）9 帧，
## 1 美术格 = 2 世界像素、凸面朝飞行方向；hold 期 0 细缝 → 1 长到 3/4 → 2 满形白热；飞行 3 / 4 交替 + 身后两道拖影（7 实 / 8 棋盘虚）
## + 暗红像素火星；剩 0.12 秒寿命换 5 / 6 碎散
func _wave_bullet(cv, b: Dictionary, v: Vector2) -> void:
	# 11-30 协调人（利刃 v2）：单发刃片（碎屑 / 投刃切口碎刃 / 冲斩两侧）原 wave.png 小月牙读成「等距一圈红色转刃」→
	# 和长斩波同一套硬边 7 色（_long_wave_shape），按弹的种子大小错开（长 26–46、厚 6–10、弯 6–12），hold 期从细缝长出并白热，末段断开
	var sd: int = absi(hash(Vector2i(int(b.get("source_id", 0)), int(float(b.v0.x) * 13.0 + float(b.v0.y) * 7.0))))
	var a: float = v.angle()
	var dir := Vector2.from_angle(a)
	var nv: Vector2 = dir.orthogonal()
	var L: float = 26.0 + float(sd % 21)
	var th: float = 6.0 + float((sd / 21) % 5)
	var bow: float = 6.0 + float((sd / 105) % 7)
	var age: float = float(b.get("age", 0.0))
	var hold: float = float(b.get("hold", 0.0))
	var lk: float = 1.0
	var hot := false
	if hold > 0.0 and age < hold:
		var u: float = age / hold
		lk = 0.3 + 0.7 * u
		hot = u > 0.6
	elif age < hold + 0.05:
		hot = true
	var brk: float = clampf((0.12 - float(b.life)) / 0.12, 0.0, 1.0)
	var c: Vector2 = b.pos + Vector2(0, -16)
	if not hot and brk <= 0.0 and rng.randf() < 0.2:
		_add(c - dir * 8.0 + nv * rng.randf_range(-L, L) * 0.3, -dir * 40.0 + Vector2(0, -14), 0.25, BLOOD[rng.randi_range(1, 2)], 2.0, 0)
	_long_wave_shape(cv, c, dir, nv, L * lk, bow * lk, th, brk, false, hot, sd)


## 画即判（用户 12-22 定，docs/448 §4 第 10 条：刀光判定比画面每侧宽 6–7 px，改画面、不动判定）：整道刀光的外形 = 判定带。
## 判定是沿中线排的一串弹（blade.gd _arc），每颗按 shot_pool.hit_r 画圆；外形取中线两侧各 R，两端从最外一颗的圆切线收成刀尖（尖长 WAVE_TIP × R），
## 所以画面外一定不中；画得到、判不到的只有刀尖末段（≤ (WAVE_TIP − 1) × R）。纯几何、不读运行时状态：快检 sami_boss_load 拿它对 _arc 真放出的弹
const WAVE_TIP := 2.6


static func wave_outline(c: Vector2, dir: Vector2, L: float, bow: float, R: float) -> PackedVector2Array:
	var nv: Vector2 = dir.orthogonal()
	var n: int = maxi(8, int(L / 20.0))
	var out := PackedVector2Array()
	var back := PackedVector2Array()
	for i in n + 1:
		var f: float = float(i) / float(n) * 2.0 - 1.0
		var q: Vector2 = c + nv * (f * L * 0.5) + dir * bow * (1.0 - f * f)
		var m: Vector2 = (dir * L * 0.5 + nv * 2.0 * bow * f).normalized()   # 中线法线（朝飞行方向一侧）
		out.append(q + m * R)
		back.append(q - m * R)
	out.append_array(_wave_tip(c + nv * L * 0.5, (nv * L * 0.5 - dir * 2.0 * bow).normalized(), (dir * L * 0.5 + nv * 2.0 * bow).normalized(), R))
	for i in range(n, -1, -1):
		out.append(back[i])
	out.append_array(_wave_tip(c - nv * L * 0.5, (-nv * L * 0.5 - dir * 2.0 * bow).normalized(), (-dir * L * 0.5 + nv * 2.0 * bow).normalized(), R))
	return out


## 刀尖：E 最外一颗弹、t 朝外的切线、m 先走到的那侧法线。沿判定圆走到切点，再直线收到尖
static func _wave_tip(E: Vector2, t: Vector2, m: Vector2, R: float) -> PackedVector2Array:
	var ph: float = acos(1.0 / WAVE_TIP)
	var md: float = (PI * 0.5 + ph) * 0.5
	return PackedVector2Array([E + (t * cos(md) + m * sin(md)) * R, E + (t * cos(ph) + m * sin(ph)) * R, E + t * WAVE_TIP * R,
		E + (t * cos(ph) - m * sin(ph)) * R, E + (t * cos(md) - m * sin(md)) * R])


func _wave_poly(cv, pts: PackedVector2Array, c: Color) -> void:
	for i in pts.size():
		pts[i] = (pts[i] / PX).round() * PX   # 四舍五入吸附（±1 px），不用 _snap 的向下取整，免得一侧少画 2 px
	if Geometry2D.triangulate_polygon(pts).size() > 0:
		cv.draw_colored_polygon(pts, c)


func _long_wave(cv, b: Dictionary, v: Vector2) -> void:
	var gp: Dictionary = b.wv
	var fr: int = Engine.get_process_frames()
	if int(gp.get("f", -1)) == fr:
		return
	gp["f"] = fr
	var a: float = float(gp.a)
	var dir := Vector2.from_angle(a)
	var nv: Vector2 = dir.orthogonal()
	var L: float = float(gp.L)
	var bow: float = float(gp.bow)
	var th: float = float(gp.th)
	var c: Vector2 = b.pos - nv * float(b.wv_s) - dir * float(b.wv_f) + Vector2(0, -16)
	var age: float = float(b.get("age", 0.0))
	var hold: float = float(gp.get("hold", 0.25))
	var hot := false
	var lk: float = 1.0
	if age < hold:
		var u: float = age / hold
		lk = 0.25 + 0.75 * u
		hot = u > 0.6
	elif age < hold + 0.05:
		hot = true
	var life: float = float(b.life)
	var brk: float = clampf((0.16 - life) / 0.16, 0.0, 1.0)   # 末段断开
	var R: float = g.shots.hit_r(b)   # 判定半径（三档 15、二档 13）
	if bcanon.tx != null:   # 12-25 黑潮（docs/448 §16）贴地，在单位下面画（blade_canon._tides）；下面是旧的墨棕 / 红刀光
		return
	var seed0: int = int(gp.get("sd", 0))
	var ink: bool = gp.get("big", false) or float(gp.L) <= 150.0   # 12-03：同行者短弧刃（弧长 90）也走墨棕——一排红色短弧读成「红色小月牙」
	if age >= hold + 0.05 and brk <= 0.0:
		_long_wave_shape(cv, c - dir * (R + 7.0), dir, nv, L * 0.45, bow * 0.45, th * 0.45, 0.0, true, false, seed0, ink)   # 拖影：只在中段一小截（整道拖影会和斩波叠成一排梳子）
		if rng.randf() < (0.6 if ink else 0.35):
			var sq: float = rng.randf_range(-0.45, 0.45) * L
			_add(c + nv * sq - dir * 6.0 + (Vector2(0, 16) if ink else Vector2.ZERO), -dir * 50.0 + Vector2(0, -16), 0.3, (SNOW_DUST if rng.randf() < 0.6 else Color(0.41, 0.3, 0.21)) if ink else BLOOD[rng.randi_range(1, 2)], 2.0 if not ink else 3.0, 0)
	# 刀身（深色 + 1 格暗边）= 判定带：弹从出现到消失一直在判，所以显形期、飞行、末 0.16 秒都整条画满，只在头 0.1 秒由淡变实、末段略淡
	var show: float = minf(minf(1.0, 0.55 + 4.5 * age), 1.0 - 0.4 * brk)
	_wave_poly(cv, wave_outline(c, dir, L, bow, R), Color(0.25, 0.18, 0.13, show) if ink else Color(0.36, 0.05, 0.07, show))
	_wave_poly(cv, wave_outline(c, dir, L, bow, R - PX), Color(0.03, 0.025, 0.02, show) if ink else Color(0.02, 0.01, 0.03, show))
	_long_wave_shape(cv, c, dir, nv, L, bow, (R - 3.0) * 2.5, brk, false, hot, seed0, ink, lk * (1.0 + (WAVE_TIP - 1.0) * R * 1.5 / L))   # 刀口亮层：随刀身加粗、伸进两端刀尖，显形期从正中往两端亮开
	if ink and not gp.get("fx_lift", false) and age >= hold:
		gp["fx_lift"] = true   # 12-03 冲击波出手：整道弧下翻起一排雪尘 + 墨棕碎块（往前冲）
		for j in 12:
			var sq2: float = (float(j) / 11.0 - 0.5) * L
			var q2: Vector2 = c + nv * sq2 + dir * bow * (1.0 - pow(sq2 / (L * 0.5), 2.0)) + Vector2(0, 16)
			_add(q2, dir * rng.randf_range(80.0, 160.0) + Vector2(0, -rng.randf_range(30.0, 80.0)), rng.randf_range(0.35, 0.55), [SNOW_DUST, Color(0.41, 0.3, 0.21), SNOW_DUST][j % 3], 3.0, 3, 420.0)


## span > 0 = 画在刀身（wave_outline）上面的亮层：不画最外的深色层，沿整条中线只画正中 span 比例的一段；0 = 自带深色外沿的单片（拖影 / 单发刃片）
func _long_wave_shape(cv, c: Vector2, dir: Vector2, nv: Vector2, L: float, bow: float, th: float, brk: float, ghost: bool, hot: bool, sd: int, ink := false, span := 0.0) -> void:
	var N: int = maxi(8, int(L / 10.0))
	var sk: float = span if span > 0.0 else 1.0
	# 层：[后沿系数, 前沿系数, 颜色]（以中线为 0，前 = +dir；乘本处厚度的一半）
	var layers: Array
	if ink:   # 12-03 利刃大斩冲击波（grp.big）：墨棕 / 雪灰，不要红色激光感；外沿深墨边、刃口雪白一线
		if ghost:
			layers = [[-1.0, 1.0, Color(0.12, 0.09, 0.07, 0.8)], [0.2, 1.0, Color(0.41, 0.3, 0.21, 0.8)]]
		elif hot:
			layers = [[-1.0, 1.0, Color(0.03, 0.025, 0.02)], [-0.7, 0.85, Color(0.82, 0.84, 0.88)], [0.1, 0.85, Color(0.96, 0.97, 1.0)]]
		else:
			layers = [[-1.0, 1.0, Color(0.03, 0.025, 0.02)], [-0.7, 0.8, Color(0.16, 0.11, 0.08)], [-0.15, 0.8, Color(0.41, 0.3, 0.21)], [0.3, 0.8, Color(0.64, 0.62, 0.6)], [0.58, 0.8, Color(0.94, 0.95, 0.98)]]
	elif ghost:
		layers = [[-1.0, 1.0, Color(0.15, 0.055, 0.08)], [0.2, 1.0, BLOOD[1]]]
	elif hot:
		layers = [[-1.0, 1.0, Color(0.02, 0.01, 0.03)], [-0.7, 0.85, Color(1.0, 0.77, 0.59)], [0.1, 0.85, Color(1, 0.96, 0.91)]]
	else:
		layers = [[-1.0, 1.0, Color(0.02, 0.01, 0.03)], [-0.7, 0.8, Color(0.06, 0.035, 0.06)], [-0.15, 0.8, Color(0.59, 0.07, 0.09)], [0.3, 0.8, Color(0.91, 0.2, 0.15)], [0.58, 0.8, Color(1, 0.96, 0.91)]]
	for ly in layers:
		if span > 0.0 and ly == layers[0]:
			continue
		var fwd := PackedVector2Array()
		var bwd := PackedVector2Array()
		var lo: float = float(ly[0])
		var hi: float = float(ly[1])
		for i in N + 1:
			var f: float = float(i) / float(N) * 2.0 - 1.0
			var taper: float = pow(maxf(0.0, 1.0 - f * f), 0.7 if span <= 0.0 else 0.5)
			var hw: float = th * 0.5 * taper + (1.5 if ly == layers[0] else 0.0)
			var q: Vector2 = c + nv * (f * sk * L * 0.5) + dir * bow * (1.0 - f * f * sk * sk)
			fwd.append(_snap(q + dir * hw * hi))
			bwd.append(_snap(q + dir * hw * lo))
		if brk > 0.0:
			# 断开：每 2 段一块，按种子留一部分、往后飘
			for i in range(0, N, 2):
				if float(absi(hash(Vector2i(sd, i))) % 100) / 100.0 < brk * 0.8:
					continue
				var j: int = mini(i + 2, N)
				var off: Vector2 = -dir * brk * float(6 + absi(hash(Vector2i(sd + 3, i))) % 10)
				var pts := PackedVector2Array([fwd[i] + off, fwd[j] + off, bwd[j] + off, bwd[i] + off])
				if Geometry2D.triangulate_polygon(pts).size() > 0:
					cv.draw_colored_polygon(pts, ly[2])
			continue
		var poly := PackedVector2Array(fwd)
		for i in range(N, -1, -1):
			poly.append(bwd[i])
		if Geometry2D.triangulate_polygon(poly).size() > 0:
			cv.draw_colored_polygon(poly, ly[2])


## 月牙片：前凸后凹，d 朝前、nrm 朝凸面
func _crescent(c: Vector2, d: Vector2, nrm: Vector2, L: float, W: float) -> PackedVector2Array:
	return PackedVector2Array([c + d * L, c + nrm * W * 0.7 + d * L * 0.45, c + nrm * W, c + nrm * W * 0.6 - d * L * 0.6, c - d * L,
		c + nrm * W * 0.15 - d * L * 0.3, c + nrm * W * 0.25 + d * L * 0.2])


## ---- 邪魔的利刃 / 游荡者
func blade_draw(e: Dictionary) -> void:
	blade_list[int(e.id)] = [e, g.t]
	# 塌进黑雾 / 拼回来：e.sfx_sink 0–1 给 world.gd 画本体时往下沉、变淡（纯画面），雾柱在 blade_canon 画（docs/448 §16）
	var now: float = g.t
	e["sfx_sink"] = bcanon.veil(e, now)
	_blade_gait(e, now)

## ---- 本体重量感（12-02 用户：利刃漂浮感太强，没有战士的沉重感）。只写画面字段 e.sfx_sq（压扁，锚点脚底）/ e.sfx_dy（world.gd 读），
## 判定、位置、移速一律不动。走路帧条是原地披风飘动、腿不迈步，所以步伐靠代码：按走过的距离（不按时间）每 STRIDE 落一步，
## 落脚 0.22 秒压一下（先快后缓回）+ 脚下雪尘 / 墨尘；起步第一步提前落，停步多补一步重的（溅得多）；
## 出招预警期间重心逐渐压低（越接近出手越低），出手瞬间拔起，之后 0.35 秒收势慢慢回正（硬直感）；
## 钻出 = 重落地（_land）；击退把本体往上抬的那段（data.enemy_offset 按 kb 抬起，最多 14 px）抵消掉，免得被打飘起来
const STRIDE := 36.0   # 12-03 重盔甲：步频更慢（Boss 侧 mech_foes.GAIT_L 同步 36）

const SNOW_DUST := Color(0.82, 0.87, 0.93)


func _blade_gait(e: Dictionary, now: float) -> void:
	var lp: Vector2 = e.get("fx_gp", e.pos)
	var dt: float = clampf(now - float(e.get("fx_gt", now)), 0.0, 0.1)
	e["fx_gt"] = now
	e["fx_gp"] = e.pos
	var step: Vector2 = e.pos - lp
	var sp: float = step.length() / dt if dt > 0.0 else 0.0
	var hidden: bool = float(e.get("sfx_sink", 0.0)) > 0.0 or float(e.get("sunk_until", 0.0)) > now   # 12-02：皇帝的猎杀走 glide 但不沉，照样算突进
	var airb: bool = e.has("leap") or float(e.get("air", 0.0)) > 0.0
	if airb:
		e["fx_air"] = true
		hidden = true   # 空中：不落脚、不踢尘、不犁地
	elif e.get("fx_air", false):
		e["fx_air"] = false
	var walking: bool = not hidden and sp > 6.0 and sp < 180.0
	var dashing: bool = not hidden and sp >= 180.0 and sp < 3000.0
	# 12-02 走路帧条换成迈步（8 帧，spine_px_enemy BLADE_WALK：上半身原作 Move + 腿按步态表；第 0 / 4 帧左右脚各着地一次）：
	# 帧号按走过的距离推（步相 ph，过整数 = 落脚 = 第 0 / 4 帧），不按时间播——脚不打滑，落脚尘 / 压一下和画面着地同一帧。
	# Boss 侧有步伐速度曲线（mech_foes.enemy_spd 写 e.gait_ph）就直接用它；没有按 STRIDE 自己推。突进按 64 px 一步推
	if dashing or walking:
		e["fx_wd"] = step.normalized()
		var ph: float
		if walking and e.has("gait_ph"):
			ph = float(e.gait_ph) + 0.5   # Boss 侧速度在步相整数处最快（cos 峰）：落脚放在最慢处（半步后），着地是「踩实了再蹬出去」，不是落脚时往前冲
		else:
			if not e.get("fx_walk", false) and not e.get("fx_dash", false):
				e["fx_ph"] = floor(float(e.get("fx_ph", 0.0))) + 0.65   # 起步：第一步很快落下（读成「迈出去」，不是滑出去）
			ph = float(e.get("fx_ph", 0.0)) + step.length() / (64.0 if dashing else STRIDE)
			e["fx_ph"] = ph
		var gi: int = int(floor(ph))
		if gi != int(e.get("fx_gi", gi)) and not (walking and now < float(e.get("fx_quiet", -9.0))):
			_footfall(e, now, 0.8 if dashing else 1.0)
		e["fx_gi"] = gi
		e["sfx_mf"] = int(floor(fposmod(ph, 2.0) * 4.0)) % 8
	else:
		e.erase("sfx_mf")
	if dashing:   # 突进（追猎等 700–900 px/秒）：大步蹬地（尘往身后踢），冲完补一步重的刹地
		var dv0: Vector2 = step.normalized()
		if not e.get("fx_dash", false):
			e["fx_d0"] = now
			e["fx_tr"] = []
			e["fx_trt"] = -9.0
			dfurrows.append([lp, e.pos, -1.0, absi(hash(Vector2i(int(lp.x), int(lp.y)))) % 9973, e])
			_dash_dust(e, -dv0, 8, 1.2)
		else:
			for fr0 in dfurrows:
				if is_same(fr0[4], e) and float(fr0[2]) < 0.0:
					fr0[1] = e.pos
		_dash_dust(e, -dv0, 2, 1.0)   # 每帧往身后扇形踢雪尘 / 墨尘
		if now - float(e.get("fx_trt", -9.0)) >= 0.1:   # 12-03 重盔甲：残影只留 2 个、间隔 3 帧、更实（去轻快感）
			e["fx_trt"] = now
			var tr: Array = e.get("fx_tr", [])
			tr.append([e.pos, now])
			if tr.size() > 2:
				tr.pop_front()
			e["fx_tr"] = tr
		e["fx_dash"] = true
	elif e.get("fx_dash", false):
		e["fx_dash"] = false
		for fr1 in dfurrows:
			if is_same(fr1[4], e) and float(fr1[2]) < 0.0:
				fr1[1] = e.pos
				fr1[2] = now
		if not hidden:
			_footfall(e, now, 2.0)
			e["fx_brake"] = now
			e["fx_rest"] = now   # 刹住后喘一下（收招硬直，_blade_gait 画）
			_dash_dust(e, e.get("fx_wd", Vector2.RIGHT), 26, 2.0)   # 12-03 重盔甲：刹地往前喷一大片尘浪
			_brake_wall(e)
			g.world.kick(e.get("fx_wd", Vector2.RIGHT), 3, 0.12)
		e["fx_quiet"] = now + 0.35   # 刹地那一步之后 0.35 秒内减速段不再补走路的起步 / 收脚步
		e["fx_walk"] = false
	if walking and now < float(e.get("fx_quiet", -9.0)):
		walking = false
		e["fx_walk"] = false
	if walking:
		e["fx_still"] = 0.0
		e["fx_walk"] = true
	elif e.get("fx_walk", false) and dt > 0.0:
		e["fx_still"] = float(e.get("fx_still", 0.0)) + dt
		if float(e.fx_still) > 0.08 or hidden:   # 停稳了（不是某一帧没动）：补一步重的收脚；沉下去就不补
			e["fx_walk"] = false
			e["fx_still"] = 0.0
			if not hidden:
				_footfall(e, now, 1.5)
				e["fx_quiet"] = now + 0.25   # 收脚步之后马上又起步：0.25 秒内不再落一步（免得两步叠在一起）
	var sq := Vector2.ONE
	var fa: float = now - float(e.get("fx_ff", -9.0))
	var dip := 0.0
	if fa < 0.32:   # 12-03 重盔甲：每步下沉更多、回得更慢（踩实）
		var u: float = fa / 0.32
		var env: float = (u / 0.15) if u < 0.15 else pow(1.0 - (u - 0.15) / 0.85, 2.0)
		var hk: float = minf(float(e.get("fx_ffk", 1.0)), 1.6) * env
		sq *= Vector2(1.0 + 0.04 * hk, 1.0 - 0.06 * hk)
		dip = 2.0 * hk
	var spz = e.get("sfx_pose")
	if spz is Dictionary:
		var rel: float = float(spz.rel)
		var t0: float = float(spz.t0)
		if now < rel:   # 出手前压重心
			var k: float = clampf((now - t0) / maxf(0.05, rel - t0), 0.0, 1.0)
			k = k * k
			sq *= Vector2(1.0 + 0.04 * k, 1.0 - 0.06 * k)
		elif now < rel + 0.4:   # 出手拔起 0.05 秒 → 收势压着慢慢回正
			var u2: float = (now - rel) / 0.4
			if u2 < 0.125:
				sq *= Vector2(0.97, 1.04)
			else:
				var r2: float = 1.0 - (u2 - 0.125) / 0.875
				sq *= Vector2(1.0 + 0.04 * r2, 1.0 - 0.05 * r2)
	var pl = e.get("fx_plant")
	if pl is Array and now < float(pl[1]):
		var kp: float = clampf((now - float(pl[0])) / maxf(0.05, float(pl[1]) - float(pl[0])), 0.0, 1.0)
		kp = kp * kp
		var shv: float = 0.012 * kp * (1.0 if int(now * 30.0) % 2 == 0 else -1.0) if kp > 0.4 else 0.0   # 盔甲收紧：越到后面越抖（1 帧一换）
		sq *= Vector2(1.0 + 0.04 * kp + shv, 1.0 - 0.09 * kp)
		if now - float(e.get("fx_plt", -9.0)) > 0.22:   # 脚下被压得冒雪沫
			e["fx_plt"] = now
			_dash_dust(e, Vector2.from_angle(rng.randf() * TAU), 2, 0.5 + kp)
	var tko: float = now - float(e.get("fx_tko", -9.0))
	if tko < 0.12:   # 起跳：往上拉长
		sq *= Vector2(0.9, 1.14)
	elif airb:   # 空中：收成一团（盔甲重，不舒展）
		sq *= Vector2(1.03, 0.97)
	var wd0: Vector2 = e.get("fx_wd", Vector2.RIGHT)
	var wnd: float = float(e.get("fx_wind", -9.0))
	if now < wnd:   # 起冲前蓄力：重心猛压低（0.15 秒内压到底）
		var kw: float = clampf(1.0 - (wnd - now) / 0.15, 0.0, 1.0)
		sq *= Vector2(1.0 + 0.1 * kw, 1.0 - 0.15 * kw)
	if e.get("fx_dash", false):
		var dd: float = now - float(e.get("fx_d0", -9.0))
		if dd < 0.067:   # 起冲头 2 帧沿方向拉长约 15%
			sq *= Vector2(1.0 + 0.15 * absf(wd0.x) - 0.06 * absf(wd0.y), 1.0 + 0.15 * absf(wd0.y) - 0.06 * absf(wd0.x))
		else:   # 冲刺中压低前冲
			sq *= Vector2(1.05, 0.95)
	var lb: float = now - float(e.get("fx_brake", -9.0))
	if lb < 0.3:   # 刹地：身体往前一冲后顿住——压扁 3 帧不动再缓回（12-03 重盔甲）
		var envb: float = 1.0 if lb < 0.1 else pow(1.0 - (lb - 0.1) / 0.2, 2.0)
		sq *= Vector2(1.0 + 0.1 * envb, 1.0 - 0.13 * envb)
	var rcu: float = float(e.get("recover_until", float(e.get("fx_rest", -9.0)) + 0.9))
	var rs: float = now - maxf(float(e.get("fx_rest", -9.0)), float(e.get("recover_t0", -9.0)))
	if now < rcu and rs >= 0.0 and not walking and not e.get("fx_dash", false) and not hidden:
		var fade: float = clampf((rcu - now) / 0.25, 0.0, 1.0)
		var br: float = 0.5 - 0.5 * cos(TAU * rs / 0.45)   # 喘气：一次约 0.45 秒（吸 → 呼）
		sq *= Vector2(1.0 + (0.03 + 0.02 * br) * fade, 1.0 - (0.05 + 0.035 * br) * fade)
		if int(e.get("fx_brn", -1)) != int(rs / 0.45):   # 每次呼气，口鼻处冒一小团白气
			e["fx_brn"] = int(rs / 0.45)
			var fd: Vector2 = e.get("fx_wd", Vector2.RIGHT)
			_add(e.pos + Vector2(signf(fd.x) * 8.0, -float(e.r) * 1.1), Vector2(signf(fd.x) * 18.0, -14.0), 0.5, Color(SNOW_DUST, 0.6), 3.0, 3, -10.0)
	var trs: Array = []
	for it in e.get("fx_tr", []):
		var ta: float = now - float(it[1])
		if ta < 0.3:
			trs.append([it[0], 0.8 * (1.0 - ta / 0.3)])
	if trs.is_empty():
		e.erase("sfx_trail")
	else:
		e["sfx_trail"] = trs
	var la: float = now - float(e.get("fx_land", -9.0))
	if la < 0.24:   # 落地：头 2 帧（0.067 秒）压到底不动（顿），再缓回
		var env3: float = 1.0 if la < 0.067 else pow(1.0 - (la - 0.067) / 0.173, 2.0)
		sq *= Vector2(1.0 + 0.1 * env3, 1.0 - 0.13 * env3)
	e["sfx_sq"] = sq * bcanon.feel(e, now)   # 压低发抖、后坐（canon_kit.body_feel，同时写 sfx_off）
	var kb = e.get("kb")
	e["sfx_dy"] = (minf((kb as Vector2).length() * 0.03, 14.0) if kb is Vector2 else 0.0) + dip   # 抵消击退上抬 + 落脚往下坐
	if fx_tl and _fxbpos:
		var sc: Vector2 = g.get_viewport().get_canvas_transform() * (e.pos as Vector2)
		print("FXBP %.3f %.1f %.1f %.1f" % [float(Engine.get_process_frames()) / 30.0, sc.x, sc.y, (kb as Vector2).length() if kb is Vector2 else 0.0])


## 冲刺踢尘：脚下往 dir 方向成扇形踢起雪尘（多）/ 墨尘（少），k 放大速度与数量感
func _dash_dust(e: Dictionary, dir: Vector2, n: int, k: float) -> void:
	var foot: Vector2 = e.pos + Vector2(0, float(e.r) * 0.8)
	for i in n:
		var aa: float = dir.angle() + rng.randf_range(-0.7, 0.7)
		var v: Vector2 = Vector2.from_angle(aa) * rng.randf_range(70.0, 170.0) * k + Vector2(0, -rng.randf_range(40.0, 110.0) * k)
		_add(foot + Vector2(rng.randf_range(-6, 6), rng.randf_range(-2, 2)), v, rng.randf_range(0.25, 0.45), SNOW_DUST if i % 4 != 3 else FOG[1], 2.0 if i % 2 == 0 else 3.0, 3, 420.0)

## 犁地墨痕：[起点, 终点, 冲完时刻（-1 = 还在冲）, 种子, 本体]；沿路径一串软边墨团（大小 / 间距按哈希起伏，不成等宽光带），冲完 0.5 秒散掉
var dfurrows: Array = []


func _draw_furrows(cv, now: float) -> void:
	_ensure_blobs()
	if dfurrows.is_empty():
		return
	var keep: Array = []
	for fr in dfurrows:
		var te: float = float(fr[2])
		var al: float = 1.0 if te < 0.0 else 1.0 - (now - te) / 0.5   # 12-03 协调人：冲完 0.5 秒散
		if al <= 0.0:
			continue
		keep.append(fr)
		var a: Vector2 = fr[0]
		var b: Vector2 = fr[1]
		var L: float = a.distance_to(b)
		if L < 4.0:
			continue
		var d: Vector2 = (b - a) / L
		var nv: Vector2 = d.orthogonal()
		var x0: float = L * 0.4   # 只留最后约 60%（靠近本体那段），前面的已经被雪盖回去
		var x := x0
		var i := 0
		while x < L:
			var hs: int = absi(hash(Vector2i(int(fr[3]), i)))
			if hs % 5 == 0:   # 断续：约 1/5 的节空着
				x += 12.0
				i += 1
				continue
			var sz: float = (14.0 + float(hs % 14)) * (0.7 + 0.6 * float((hs >> 10) % 10) / 9.0)   # 宽窄起伏
			var q: Vector2 = a + d * x + nv * (float((hs >> 4) % 5) - 2.0) + Vector2(0, 14.0)
			var tail: float = clampf((x - x0) / maxf(1.0, L - x0) * 1.6, 0.25, 1.0)   # 起点淡、越靠本体越浓
			for sdv in [-1.0, 1.0]:   # 沟两侧被犁起的雪块（亮面 + 暗面两色，大小不一）
				var lq: Vector2 = q + nv * sdv * (sz * 0.45 + float((hs >> 5) % 4))
				var bw: float = 5.0 + float((hs >> 3) % 5)
				cv.draw_rect(Rect2(_snap(lq - Vector2(bw * 0.5, 1)), Vector2(bw, 3)), Color(GOUGE[1], 0.8 * al * tail))
				cv.draw_rect(Rect2(_snap(lq - Vector2(bw * 0.5, 3)), Vector2(bw, 2)), Color(GOUGE[2], 0.9 * al * tail))
			cv.draw_texture_rect(_furrow_blob(hs), Rect2(_snap(q - Vector2(sz, sz * 0.45) * 0.5), Vector2(sz, sz * 0.45)), false, Color(1, 1, 1, 0.9 * al * tail))
			x += 8.0 + float((hs >> 8) % 5)
			i += 1
	dfurrows = keep

## 犁沟软团：墨团形状染墨褐 / 雪灰两种（不带红；12-03 协调人）
var furrow_blob: Array = []


func _furrow_blob(i: int) -> Texture2D:
	if furrow_blob.is_empty():
		for j in 4:
			var img: Image = _ink_blob_img(3301 + j * 17)
			var col: Color = Color(0.27, 0.23, 0.21) if j % 2 == 0 else Color(0.42, 0.45, 0.5)
			for y in img.get_height():
				for x in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.0:
						img.set_pixel(x, y, Color(col, c.a))
			furrow_blob.append(ImageTexture.create_from_image(img))
	return furrow_blob[i % furrow_blob.size()]


## 落一步：本体压一下（fx_ff / fx_ffk）、脚下溅雪尘 + 一小团墨尘（左右脚交替，偏在前进方向前面一点）
func _footfall(e: Dictionary, now: float, k: float) -> void:
	e["fx_ff"] = now
	e["fx_ffk"] = k
	_tl("step", "k=%.1f gp=%s mf=%d" % [k, "%.2f" % float(e.gait_ph) if e.has("gait_ph") else "-", int(e.get("sfx_mf", -1))])
	var side: float = 1.0 if int(e.get("fx_fn", 0)) % 2 == 0 else -1.0
	e["fx_fn"] = int(e.get("fx_fn", 0)) + 1
	var sx = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")   # 自动加载按名取（-s 契约测试不带自动加载）
	if sx != null:   # 12-03 重盔甲：落脚甲片碰撞（原作 heavyshield / loxmetal 击中声降调截短）
		sx.ensure(["sami_armor_step_a", "sami_armor_step_b"])
		sx.play_at("sami_armor_step_a" if side > 0.0 else "sami_armor_step_b", e.pos, -15.0 + 3.0 * minf(k - 1.0, 1.0), 0.95, 0.06)
	var d: Vector2 = e.get("fx_wd", Vector2.RIGHT)
	var foot: Vector2 = e.pos + Vector2(0, float(e.r) * 0.8) + d * 6.0 + d.orthogonal() * side * 5.0
	var n: int = 3 if k <= 1.0 else 6
	for i in n:
		var aa: float = rng.randf_range(-PI, 0.0)
		_add(foot + Vector2(rng.randf_range(-4, 4), 0), Vector2(cos(aa) * rng.randf_range(25.0, 70.0), sin(aa) * rng.randf_range(20.0, 50.0)) - d * 15.0, rng.randf_range(0.25, 0.4), SNOW_DUST if i % 3 != 2 else FOG[1], 2.0 if i % 2 == 0 else 3.0, 3, 260.0)
	_fog(foot, 1, 0.45 if k <= 1.0 else 0.6, 0.0, true, 0.45 * k, -d * 10.0 + Vector2(0, -6))


## 重落地（雾下钻出）：本体压扁顿 2 帧（fx_land，_blade_gait 画）+ 脚下一圈不规整的雪尘 / 墨尘环往外推 + 2 px 轻震
func _land(e: Dictionary, now: float) -> void:
	e["fx_land"] = now
	e["fx_rest"] = now
	_tl("land", "")
	craters.append([e.pos + Vector2(0, float(e.r) * 0.8), now, absi(hash(Vector2i(int(e.pos.x), int(e.pos.y)))) % 9973, float(e.r)])
	var gy0: float = g.combat.GROUND_Y
	for i in 14:   # 翻起的雪块 / 墨块（大颗、受重力落回）
		var a3: float = rng.randf() * TAU
		var o3 := Vector2(cos(a3), sin(a3) * gy0)
		_add(e.pos + Vector2(0, float(e.r) * 0.8) + o3 * rng.randf_range(10.0, 26.0), o3 * rng.randf_range(90.0, 190.0) + Vector2(0, -rng.randf_range(120.0, 220.0)), rng.randf_range(0.45, 0.7), [SNOW_DUST, BK, SNOW_DUST, FOG[1]][i % 4], rng.randf_range(4.0, 6.0), 3, 600.0)
	var gy: float = g.combat.GROUND_Y
	var foot: Vector2 = e.pos + Vector2(0, float(e.r) * 0.8)
	var sd: int = absi(hash(Vector2i(int(foot.x), int(foot.y))))
	for i in 9:
		var hs: int = absi(hash(Vector2i(sd, i)))
		if hs % 5 == 0:
			continue   # 环上留缺口，不成规整圈
		var aa: float = TAU * (float(i) + float(hs % 60) / 100.0) / 9.0
		var out := Vector2(cos(aa), sin(aa) * gy)
		_fog(foot + out * (10.0 + float((hs >> 5) % 12)), 1, 0.5 + float((hs >> 9) % 20) / 100.0, 0.0, true, 0.5 + float((hs >> 3) % 30) / 100.0, out * (70.0 + float((hs >> 11) % 60)))
	for i in 10:
		var aa2: float = rng.randf() * TAU
		_add(foot + Vector2(cos(aa2), sin(aa2) * gy) * 8.0, Vector2(cos(aa2), sin(aa2) * gy) * rng.randf_range(60.0, 130.0) + Vector2(0, -rng.randf_range(30.0, 80.0)), rng.randf_range(0.3, 0.5), SNOW_DUST if i % 3 != 0 else FOG[1], 2.0 if i % 2 == 0 else 3.0, 3, 380.0)
	g.world.kick(Vector2(0, 1), 3, 0.12)


## 起跳（跃起重砸钻出即起跳）：脚下往下蹬出一圈雪沫 + 墨尘（不留坑），本体拉长 0.12 秒
func _takeoff(e: Dictionary, now: float) -> void:
	e["fx_tko"] = now
	_tl("takeoff", "")
	var foot: Vector2 = e.pos + Vector2(0, float(e.r) * 0.8)
	for i in 10:
		_dash_dust(e, Vector2.from_angle(TAU * float(i) / 10.0), 1, 1.1)
	_fog(foot, 3, 0.5, 0.0, true, 0.7)


## 重砸落地冲击：判定半径 r 上一圈不规整尘环往外推（有缺口、远近起伏）+ 雪块墨块翻起；凹坑 / 震屏由 _land 出（落地时步态先触发）
func _slam_ring(c: Vector2, r: float) -> void:
	var gy: float = g.combat.GROUND_Y
	var sd: int = absi(hash(Vector2i(int(c.x), int(c.y)))) % 9973
	var n := 16
	for i in n:
		var hs: int = absi(hash(Vector2i(sd, i)))
		if hs % 6 == 0:
			continue   # 缺口
		var aa: float = TAU * (float(i) + float(hs % 70) / 100.0) / float(n)
		var o := Vector2(cos(aa), sin(aa) * gy)
		var rr: float = r * (0.45 + float((hs >> 4) % 35) / 100.0)
		_fog(c + o * rr, 1, 0.55 + float((hs >> 9) % 25) / 100.0, 0.0, true, 0.6 + float((hs >> 3) % 40) / 100.0, o * (120.0 + float((hs >> 11) % 90)))
	for i in 18:
		var a2: float = rng.randf() * TAU
		var o2 := Vector2(cos(a2), sin(a2) * gy)
		_add(c + o2 * rng.randf_range(0.2, 0.7) * r, o2 * rng.randf_range(60.0, 160.0) + Vector2(0, -rng.randf_range(100.0, 200.0)), rng.randf_range(0.4, 0.65), [SNOW_DUST, BK, SNOW_DUST, FOG[1]][i % 4], rng.randf_range(3.0, 6.0), 3, 560.0)


## 刹地尘墙：前方一道不规整的雪尘墙往前推（几团大雾 + 碎雪），配深沟
func _brake_wall(e: Dictionary) -> void:
	var d: Vector2 = e.get("fx_wd", Vector2.RIGHT)
	var foot: Vector2 = e.pos + Vector2(0, float(e.r) * 0.8) + d * 10.0
	for i in 5:
		var off: float = (float(i) - 2.0) * 9.0 + rng.randf_range(-4, 4)
		_fog(foot + d.orthogonal() * off, 1, 0.55 + rng.randf() * 0.2, 0.02 * float(i), true, 0.7, d * rng.randf_range(80.0, 130.0) + Vector2(0, -20))

## 凹坑：[中心, 时刻, 种子, 本体半径]；砸下处一圈不规整的深色压痕 + 外沿翻起的雪唇，1 秒淡掉
var craters: Array = []


func _draw_craters(cv, now: float) -> void:
	_ensure_blobs()
	if craters.is_empty():
		return
	var keep: Array = []
	var gy: float = g.combat.GROUND_Y
	for cr in craters:
		var u: float = (now - float(cr[1])) / 1.0
		if u >= 1.0:
			continue
		keep.append(cr)
		var al: float = 1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.4
		var c: Vector2 = cr[0]
		var R: float = 22.0 + float(cr[3]) * 0.6
		var sd: int = int(cr[2])
		for i in 7:   # 坑底：几团墨压出不规整的凹
			var hs: int = absi(hash(Vector2i(sd, i)))
			var aa: float = TAU * float(i) / 7.0 + float(hs % 50) / 100.0
			var q: Vector2 = c + Vector2(cos(aa), sin(aa) * gy) * R * (0.2 + float((hs >> 6) % 40) / 100.0)
			var sz: float = R * (0.8 + float((hs >> 3) % 30) / 100.0)
			cv.draw_texture_rect(ink_blob[hs % ink_blob.size()], Rect2(_snap(q - Vector2(sz, sz * gy) * 0.5), Vector2(sz, sz * gy)), false, Color(1, 1, 1, 0.9 * al))
		for i in 11:   # 外沿雪唇：不连续的浅色小块
			var hs2: int = absi(hash(Vector2i(sd + 5, i)))
			if hs2 % 4 == 0:
				continue
			var a2: float = TAU * (float(i) + float(hs2 % 40) / 100.0) / 11.0
			var q2: Vector2 = c + Vector2(cos(a2), sin(a2) * gy) * R * (1.0 + float((hs2 >> 5) % 20) / 100.0)
			cv.draw_rect(Rect2(_snap(q2 - Vector2(4, 2)), Vector2(6 + (hs2 >> 9) % 5, 3)), Color(SNOW_DUST, 0.75 * al))
	craters = keep


func blade_event(kind: String, p: Vector2, a := 0.0, b := 0.0, lead := -1.0) -> void:
	match kind:
		"slash":
			# 斩击·横扫挥刃（§11.2 A，r170）：大月牙刀光 + 扇区腾起黑雾 + 深红火花；b = 半径（缺省 170）
			var sr: float = b if b > 0.0 else 170.0
			# 11-30：预警剩 lead 秒时提前起扫（扫 0.12 秒，扫完正好落在结算）；结算时实体再触发一次就跳过（同处 0.3 秒内已有刀光）
			if lead < 0.0:
				for ev0 in bevents:
					if ev0[0] == "slash" and (ev0[1] as Vector2).distance_to(p) < 40.0 and absf(g.t - float(ev0[3])) < 0.3:
						return
			bevents.append(["slash", p, a, g.t + maxf(0.0, lead) - 0.12, false, sr, false])
			for i in 30:
				var q: Vector2 = p + Vector2.from_angle(a + rng.randf_range(-PI / 3.0, PI / 3.0)) * rng.randf_range(40.0, sr)
				_fog(q, 1, 0.5, 0.15 * float(i % 5) / 5.0)
			sparks(p + Vector2.from_angle(a) * sr * 0.6, a, 1.0, 16, 360.0, SLASH_SPK)   # 12-03 协调人：墨棕 / 雪灰，不要红
		"fslash":
			# 12-03 收尾小斩（blade.gd _follow，半角 18° r150）：短促、窄，比大斩快一倍（扫 0.06 秒），读得出是第二刀
			for ev0 in bevents:
				if ev0[0] == "fslash" and (ev0[1] as Vector2).distance_to(p) < 40.0 and absf(g.t - float(ev0[3])) < 0.3:
					return
			bevents.append(["fslash", p, a, g.t + maxf(0.0, lead) - 0.06, false, b if b > 0.0 else 150.0])
		"spin", "dash":
			bevents.append([kind, p, a, g.t, false, b])
		"beat":
			# 11-30 原作设定重写（docs/393 §15.9）：b = 0 = 「处刑」起手（画面在红漩 / 刑道预警 / 斩光里，这里不画）；
			# b = 1 = 游荡者「黑毯之刃」：国度里竖起 3 把刃，0.3 秒后斩向队长（刃波同时飞出）
			if b > 0.5:
				bevents.append(["kblade", p, a, g.t, false])
				_fog(p, 3, 0.8, 0.0, true, 1.4)
				embers(p, 3, FOG[2], 110.0, 200.0, 0.45, 4.0)
		"rise":
			# 同行者从国度里升起：脚下黑雾翻开、往上冲，暗红火星往上飘（剪影本身在 _draw_shades 里先头后脚地冒出来）
			_fog(p, 4, 0.9, 0.0, true, 1.5)
			for j in 5:
				_fog(p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-6, 6)), 1, 0.8, 0.06 * float(j), false, 1.0, Vector2(rng.randf_range(-20, 20), -rng.randf_range(60, 110)))
			embers(p, 5, BLOOD[1], 80.0, -30.0, 0.8, 4.0)
		"erupt", "rain":
			bevents.append([kind, p, a, g.t + b, false])
		"flake", "lash", "snap":   # snap = 骑着马连抽两下的第一下：抽直就收，不落地弯成 S 形
			bevents.append([kind, p, a, g.t, false, b])
			if canon.on() and kind != "flake":   # 抽过的那条道、往回抽的那道 S 形，一路炸起来（docs/448 §10.11）
				canon.land.lash(p, a, b, 20.0, LASH_HIT)
				if kind == "lash":
					canon.land.reel(p, a, b, 22.0, LASH_HIT + 0.55)
		"whip", "shade":
			# 鞭长按扇形半径：鞭扫 120°/r260、鞭影 90°/r200、战意鞭笞 50°/r220；shade = 片影跟着抽（暗一档 + 片影身形）
			var wl: float = 260.0 if absf(b) > 0.9 else (200.0 if absf(b) > 0.6 else 220.0)   # b < 0 = 反手，从另一头扫过来
			bevents.append(["whip", p, a, g.t, false, b, wl, kind == "shade"])
		"rider":
			runners.append(["rider", p, a, b, g.t, b / 1600.0])   # 可汗片影冲过（1600 px/秒）
		"beast":
			runners.append(["beast", p, a, b, g.t, 0.35])          # 王者友伴扑击
		"rewind":
			sparks(p + Vector2(0, -16), 0.0, PI, 5, 160.0, [Color(1, 1, 0.9), LUKA, LUKA_O, LUKA_D], true, 0.25)
		"dial":
			bevents.append([kind, p, a, g.t, false, b, -1])
		"flash":
			# 路加出手火光（王令 / 历法环 / 逆历 / 瞬身）：手边一团金橙火花往外溅 + 金黄余烬
			sparks(p + Vector2(0, -34), a, b if b > 0.0 else PI, 14, 280.0, [Color(1, 1, 0.92), LUKA, LUKA_O, LUKA_D], true, 0.35)   # docs/429 第 5 项：金黄余烬删掉
			if canon.on():
				canon.star(p + Vector2(0, -34))
		"clash":
			if canon.on():
				canon.clash(self, p)
		"answer":
			canon.answer(self)


## 雾团：柔边雾贴图往外翻卷、慢慢胀大淡出（ground = 压在单位之下）
func _fog(p: Vector2, n: int, life := 0.7, delay := 0.0, ground := false, sz := 1.0, v := Vector2.INF) -> void:
	if not ground:   # 12-01 原作对照：本体轮廓始终清楚——落在利刃 / 游荡者身上的雾压到地面层（本体之下）
		for id in blade_list:
			if (blade_list[id][0].pos as Vector2).distance_to(p) < 70.0:
				ground = true
				break
	var arr: Array = gpuffs if ground else puffs
	n = n / 2 + (1 if n % 2 == 1 and rng.randf() < 0.5 else 0)   # 11-30 协调人：黑雾数量减半
	# 11-30 利刃 v1 意见：越打越多铺满黑棉花团 → 同屏黑雾团上限 12（顶层 + 地面合计，未到期的才算）、寿命 ≤ 1.2 秒
	var now: float = g.t
	var live := 0
	for q in puffs:
		if int(q[8]) == 0 and now - float(q[2]) < float(q[3]):
			live += 1
	for q in gpuffs:
		if int(q[8]) == 0 and now - float(q[2]) < float(q[3]):
			live += 1
	n = mini(n, FOG_CAP - live)
	life = minf(life, 1.0)
	for i in n:
		if arr.size() >= PUFF_MAX:
			arr.pop_front()
		var vv: Vector2 = v if v != Vector2.INF else Vector2(rng.randf_range(-22, 22), -rng.randf_range(6, 22))
		vv += Vector2(rng.randf_range(-8, 8), rng.randf_range(-6, 6))
		var s0: float = rng.randf_range(22.0, 34.0) * sz
		arr.append([p + Vector2(rng.randf_range(-6, 6), rng.randf_range(-4, 4)), vv, g.t + delay, life * rng.randf_range(0.8, 1.2), s0, s0 * rng.randf_range(1.6, 2.2), rng.randi() % 4, rng.randf_range(0.75, 0.95), 0])


## 冰雾团：同雾团，换冰白贴图（第 9 项 = 1）；画在顶层——地面层有受光封顶，比雪亮的白雾会被压平
func _icefog(p: Vector2, v: Vector2, life: float, sz: float, al := 0.85) -> void:
	if puffs.size() >= PUFF_MAX:
		puffs.pop_front()
	puffs.append([p, v, g.t, life, sz, sz * rng.randf_range(1.7, 2.3), rng.randi() % 3, al, 1])


func _draw_puffs(cv, arr: Array, now: float) -> Array:
	var live: Array = []
	for q in arr:
		var age: float = now - float(q[2])
		if age >= float(q[3]):
			continue
		live.append(q)
		if age < 0.0:
			continue
		var u: float = age / float(q[3])
		if int(q[8]) == 3:
			_dust_puff(cv, q, age, u)
			continue
		var pos: Vector2 = q[0] + q[1] * age * (1.0 - 0.45 * u)
		var sz: float = lerpf(float(q[4]), float(q[5]), 1.0 - (1.0 - u) * (1.0 - u))
		var al: float = float(q[7]) * pow(1.0 - u, 1.4) * minf(1.0, age * 12.0)
		if int(q[8]) == 0:
			al = 1.0   # 11-30：黑雾烟团不透明（半透明会读成模糊污渍），收尾按体积缩小散掉
			sz *= clampf((1.0 - u) / 0.4, 0.0, 1.0) * minf(1.0, 0.4 + age * 6.0)
			if sz < 6.0:
				continue
		var r := Rect2(((pos - Vector2(sz, sz) * 0.5) / PX).floor() * PX, Vector2(sz, sz * 0.8))
		var tx: Texture2D = ice_puff[int(q[6]) % 3] if int(q[8]) == 1 else (lil_puff[int(q[6]) % 3] if int(q[8]) == 2 else fog_puff[int(q[6])])
		cv.draw_texture_rect(tx, r, false, Color(1, 1, 1, al))
		if int(q[8]) == 1:
			cv.draw_texture_rect(ice_puff[(int(q[6]) + 1) % 3], r.grow(-sz * 0.12), false, Color(1, 1, 1, al))   # 冰雾叠一层更浓
	return live


## 沙尘团（gpuffs 第 3 类，q[7] = 最多带多远）：顺着跑的方向压扁，一路收小，后半段换成碎开的贴图
func _dust_puff(cv, q: Array, age: float, u: float) -> void:
	var sz: float = lerpf(float(q[4]), float(q[5]), u) * clampf((1.0 - u) / 0.25, 0.0, 1.0)
	if sz < 6.0:
		return
	if dust_puff.is_empty():
		for i in 8:
			dust_puff.append(_dust_tex(911 + i, i >= 4))
	var an: float = (q[1] as Vector2).angle()
	if absf(an) > PI * 0.5:
		an += PI   # 亮面一直朝上
	var ss := Vector2(sz * 1.5, sz * 0.875)
	cv.draw_set_transform(_snap(q[0] + (q[1] * age * (1.0 - 0.23 * u)).limit_length(float(q[7]))), an, Vector2.ONE)
	cv.draw_texture_rect(dust_puff[int(q[6]) + (4 if u > 0.5 else 0)], Rect2(-ss * 0.5, ss), false)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 雾带：沿 a→b 铺平铺雾贴图（宽 2·hw，上下边柔），al 控浓淡
func _band(cv, a: Vector2, b: Vector2, hw: float, al: float) -> void:
	var L: float = a.distance_to(b)
	if L < 2.0:
		return
	cv.draw_set_transform(a, (b - a).angle(), Vector2.ONE)
	var H: float = hw * 2.6
	var x := 0.0
	var seg: float = 256.0
	while x < L:
		var ln: float = minf(seg, L - x)
		cv.draw_texture_rect_region(fog_band, Rect2(x, -H * 0.5, ln, H), Rect2(0, 0, 128.0 * ln / seg, 32), Color(1, 1, 1, al))
		x += seg
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 竖刃：底 base，高 h；lean 0 = 直立，1 = 朝 ld 倒伏；暗描边 → 黑刃身 → 一侧深红刃口 → 白芯线；脚下一道裂缝
func _rise_blade(w, base: Vector2, h: float, ld: Vector2, lean: float, wd := 11.0) -> void:
	if h < 2.0:
		return
	var up: Vector2 = Vector2(0, -1).lerp(ld * 0.8, lean)
	up = up.normalized()
	var n := up.orthogonal()
	var hw: float = wd * 0.5
	var m: float = 0.55
	w.tb_quad(_snap(base - n * (hw + 5.0) + Vector2(0, -1)), _snap(base + n * (hw + 5.0) + Vector2(0, -1)), _snap(base + n * (hw + 3.0) + Vector2(0, 3)), _snap(base - n * (hw + 3.0) + Vector2(0, 3)), FOG[0])
	w.tb_poly(PackedVector2Array([base - n * (hw + 2.0), base + up * h * m - n * (hw + 2.0), base + up * (h + 4.0), base + up * h * m + n * (hw + 2.0), base + n * (hw + 2.0)]), OLC)
	w.tb_poly(PackedVector2Array([base - n * hw, base + up * h * m - n * hw, base + up * h, base + up * h * m + n * hw, base + n * hw]), BK)
	w.tb_poly(PackedVector2Array([base + n * (hw - 3.0), base + up * h * m + n * (hw - 3.0), base + up * h, base + up * h * m + n * hw, base + n * hw]), BLOOD[2])
	w.tb_line(_snap(base + up * 4.0), _snap(base + up * (h - 6.0)), Color(1.0, 0.95, 0.92), 2.0)


## 刃林大刃的数量 / 位置 / 倒向（预警和结算共用，按国度圆心哈希定形，两边对得上）
func _kb_n(r: float) -> int:
	return clampi(int(r / 22.0), 3, 5)


func _kb_pos(c: Vector2, r: float, j: int, n: int, sd: int, gy: float) -> Vector2:
	if n >= 4 and j == 0:
		return c + Vector2(0, 4)
	var m: int = n - 1 if n >= 4 else n
	var jj: int = j - 1 if n >= 4 else j
	var a: float = float(sd % 628) / 100.0 + TAU * float(jj) / float(m)
	return c + Vector2(cos(a), sin(a) * gy) * r * 0.55


func _kb_dir(c: Vector2, q: Vector2, sd: int) -> Vector2:
	var d: Vector2 = q - c
	if d.length() < 8.0:
		return Vector2.from_angle(float(sd % 628) / 100.0 + PI / 5.0)
	return d.normalized()


## 大刃（刃林）：底 base、高 h、宽 wd；lean 0 直立 → 1 朝 ld 倒地。刃身两面明暗（背光面黑钢、受光面钢灰）、
## 一侧深红刃口、中脊白高光、暗描边；脚下落影 + 黑烟环（刃从烟里长出来）
func _big_blade(w, base: Vector2, h: float, wd: float, ld: Vector2, lean: float) -> void:
	if h < 2.0:
		return
	var gd := Vector2(ld.x, ld.y * 0.55).normalized()
	var up: Vector2 = Vector2(0, -1).lerp(gd, lean).normalized()
	var n := up.orthogonal()
	var hw: float = wd * 0.5
	var sl: float = h * (0.3 + 0.7 * lean)
	var gn := gd.orthogonal()
	w.tb_poly(PackedVector2Array([base - gn * (hw + 4.0), base + gd * sl - gn * 3.0, base + gd * (sl + 4.0), base + gd * sl + gn * 3.0, base + gn * (hw + 4.0)]), Color(0.05, 0.03, 0.06, 0.5))
	var sh: float = h * 0.62
	var tip: Vector2 = base + up * h
	var L0: Vector2 = base - n * hw
	var R0: Vector2 = base + n * hw
	var L1: Vector2 = base + up * sh - n * hw
	var R1: Vector2 = base + up * sh + n * hw * 0.9
	var o: float = 2.5
	w.tb_poly(PackedVector2Array([L0 - n * o + up * -1.0, L1 - n * o, tip + up * (o + 1.5), R1 + n * o, R0 + n * o + up * -1.0]), OLC)
	w.tb_poly(PackedVector2Array([L0, L1, tip, base + up * sh * 0.95, base]), BK)
	w.tb_poly(PackedVector2Array([base, base + up * sh * 0.95, tip, R1, R0]), STEEL[2])
	w.tb_poly(PackedVector2Array([R0 - n * 3.0, R1 - n * 3.0, tip, R1, R0]), BLOOD[2])
	w.tb_line(_snap(base + up * 6.0), _snap(base + up * (h - 8.0)), Color(1.0, 0.95, 0.92), 2.0)
	w.tb_quad(_snap(base - n * (hw + 7.0) + Vector2(0, -2)), _snap(base + n * (hw + 7.0) + Vector2(0, -2)), _snap(base + n * (hw + 5.0) + Vector2(0, 4)), _snap(base - n * (hw + 5.0) + Vector2(0, 4)), FOG[0])


## 刃尖冒头：地上一点黑刃尖（高 h），预警进度越后越高
func _tip(w, base: Vector2, h: float) -> void:
	if h < 1.5:
		return
	w.tb_poly(PackedVector2Array([base + Vector2(-6, 2), base + Vector2(0, -h - 3), base + Vector2(6, 2)]), OLC)
	w.tb_poly(PackedVector2Array([base + Vector2(-4, 0), base + Vector2(0, -h), base + Vector2(4, 0)]), BK)
	w.tb_poly(PackedVector2Array([base + Vector2(0, -h), base + Vector2(4, 0), base + Vector2(1, 0)]), BLOOD[2])


## 地面裂缝：从 a 往 ang 方向长 L 的折线（种子 sd 定形状），k 控长出多少；暗槽 + 深红芯
func _crack(w, a: Vector2, ang: float, L: float, k: float, sd: int, wd := 3.0) -> void:
	var n: int = maxi(2, int(L / 14.0))
	var prev: Vector2 = a
	var d := Vector2.from_angle(ang)
	var nv := d.orthogonal()
	var lim: float = L * k
	for i in range(1, n + 1):
		var x: float = L * float(i) / float(n)
		if x > lim + 0.01:
			x = lim
		var j: float = float(absi(hash(Vector2i(sd, i))) % 100 - 50) / 50.0 * 6.0
		var q: Vector2 = a + d * x + nv * j
		w.tb_line(_snap(prev), _snap(q), OLC, wd + 1.0)
		w.tb_line(_snap(prev), _snap(q), BLOOD[1], 1.0)
		prev = q
		if x >= lim:
			break


func _blade_ground(w, now: float) -> void:
	var cv = g.wcv
	for id in blade_list:   # 重冲锋站定：脚下 5 道暗红细裂纹随起手往外长（站定结束后 0.5 秒淡掉）
		var be: Dictionary = blade_list[id][0]
		var pl = be.get("fx_plant")
		if not (pl is Array) or be.dead or now > float(pl[1]) + 0.5:
			continue
		var kc: float = clampf((now - float(pl[0])) / maxf(0.05, float(pl[1]) - float(pl[0])), 0.0, 1.0)
		var alc: float = 1.0 if now <= float(pl[1]) else 1.0 - (now - float(pl[1])) / 0.5
		var foot: Vector2 = (pl[3] if pl.size() > 3 else be.pos) + Vector2(0, float(be.r) * 0.8)
		if pl.size() < 4:
			pl.append(be.pos)
		for i in 5:
			var hs: int = absi(hash(Vector2i(int(pl[2]), i)))
			var aa: float = TAU * (float(i) + float(hs % 60) / 100.0) / 5.0
			var dv := Vector2(cos(aa), sin(aa) * g.combat.GROUND_Y)
			_icrack(w, foot + dv * 6.0, dv.angle(), (10.0 + 38.0 * kc) * dv.length() * (0.7 + float((hs >> 6) % 30) / 100.0), int(pl[2]) + i * 13, 0.9 * alc, clampf((kc - 0.7) / 0.3, 0.0, 1.0), 0)
	var pf: bool = g.prof_on
	var t0: int = Time.get_ticks_usec() if pf else 0
	gpuffs = _draw_puffs(cv, gpuffs, now)
	if pf: t0 = g.prof_add(_pk("fxg_puffs"), t0)
	_draw_bscars(w, cv, now)
	_draw_furrows(cv, now)
	_draw_craters(cv, now)
	_draw_fimps(w, now)
	_draw_barcs(w, now)
	if pf: t0 = g.prof_add(_pk("fxg_scars"), t0)
	# 预警（通用画法已关：blade.gd 给这些预警挂 skin sami_blade，telegraph_draw.quiet 跳过）：裂缝 + 黑雾先渗出 + 刃尖先冒头，不画描边圈 / 半透明填充
	if pf:
		for t in g.warns:   # --prof：同屏萨米预警按形状 / 名字计数（找预警段耗时来源）
			if not t.done and str(t.get("skin", "")) == "sami_blade":
				var wk: String = "fxw_" + str(t.shape) + ("_exec" if str(t.get("name", "")) == "处刑" else ("_carpet" if str(t.get("name", "")) == "黑毯" else ""))
				g.prof[wk] = int(g.prof.get(wk, 0)) + 1000
	for t in g.warns:
		if t.done or str(t.get("skin", "")) != "sami_blade":
			continue
		var k: float = clampf(float(t.t) / maxf(0.01, float(t.dur)), 0.0, 1.0)
		var sd: int = absi(hash(Vector2i(int(t.pos.x), int(t.pos.y)))) % 9973
		var ot: String = str(t.owner.get("type", "")) if t.get("owner") is Dictionary else ""
		if fx_tl and ot != "" and not t.get("fx_tl", false):
			t["fx_tl"] = true
			_tl("warn", "%s %s %s dur=%.2f dmg=%d" % [ot, str(t.get("name", "")) if str(t.get("name", "")) != "" else "-", str(t.shape), float(t.dur), 1 if float(t.get("dmg", 0.0)) > 0.0 else 0])
		if (ot == "blade" or ot == "wanderer") and bcanon.warn(self, w, t, k, sd):
			continue
		if (ot == "blade" or ot == "wanderer") and str(t.get("fx", "")) == "charge" and not t.get("fx_plant", false):
			t["fx_plant"] = true   # 12-03 重冲锋起手：站定、压低、脚下雪地被压出裂纹（画在 _blade_ground）
			t.owner["fx_plant"] = [now - float(t.t), now + float(t.dur) - float(t.t), absi(hash(Vector2i(int(t.pos.x), int(t.pos.y)))) % 9973]
			t.owner["fx_wd"] = Vector2.from_angle(float(t.ang))
		if (ot == "blade" or ot == "wanderer") and str(t.get("act", "")) == "stab" and not t.get("fx_wind", false) and float(t.dur) - float(t.t) <= 0.15:
			t["fx_wind"] = true   # 12-02 冲刺力量感：起冲前 0.15 秒蓄力（压低 + 脚下溅雪尘），算在预警时间里
			t.owner["fx_wind"] = now + float(t.dur) - float(t.t)
			var wdv: Vector2 = Vector2.from_angle(float(t.ang))
			t.owner["fx_wd"] = wdv
			_dash_dust(t.owner, -wdv, 6, 0.8)
		if (ot == "blade" or ot == "wanderer") and not t.get("fx_posed", false) and float(t.get("dmg", 0.0)) > 0.0 and float(t.dur) - float(t.t) > 0.25:
			t["fx_posed"] = true
			_tl("pose", "%s rel=%.2f" % [ot, float(t.dur) - float(t.t)])
			t.owner["sfx_pose"] = {"t0": now, "rel": now + float(t.dur) - float(t.t)}   # 11-30：本体出招动作对齐结算（刀挥到哪刀光到哪）
		# 11-30 顿帧：命中顿帧期间世界画布不重画，冻住的是结算前一帧——扇形斩的刀光提前起扫，扫完（满弧爆亮）正好落在结算，冻住的画面就是整条刀弧
		if (ot == "blade" or ot == "wanderer") and str(t.shape) == "cone" and float(t.get("dmg", 0.0)) > 0.0 and not t.get("fx_pre", false) and float(t.dur) - float(t.t) <= (0.06 if str(t.get("fx", "")) == "follow" else 0.12):
			t["fx_pre"] = true
			blade_event("fslash" if str(t.get("fx", "")) == "follow" else "slash", t.pos, float(t.ang), float(t.r), float(t.dur) - float(t.t))
		# 处刑（11-30 原作设定重写）：斩光比结算早 0.08 秒出手（0.06 秒伸满），命中顿帧冻住的是整道斩光
		# 12-02 用户截图（猎斩没预警、没落点爆炸、红线射出屏外）：漆黑长枪同一套刑道缝 / 斩线 / 落点冲击，只是不竖两侧小黑刃（处刑专属仪式感）
		var hunt: bool = _is_hunt(t)
		if (ot == "blade" or ot == "wanderer") and (str(t.get("name", "")) == "处刑" or hunt) and not t.get("fx_pre", false) and float(t.dur) - float(t.t) <= 0.1:
			t["fx_pre"] = true
			# 12-02 原作：红线从刃尖连到落点就停；判定长度 t.len 已由 Boss 侧算成「刃尖到队长投影 + 40」（eed13152f），画面直接用同一个数
			bevents.append(["exec", t.pos, float(t.ang), now + float(t.dur) - float(t.t) - 0.08, false, _hunt_len(t) if hunt else float(t.len), sd, float(t.wid), _hunt_len(t) if hunt else float(t.len), 0.0 if hunt else float(t.len)])
		# 12-03 结局 Boss 本体出招动作：判定侧没有每招都点名动作的那几只（意志、木裂每招自己点名，不在此列），大多数招本体站着不动、节拍读不出 →
		# 伤人预警一开就给本体挂原作攻击条（出手帧对齐结算，world.gd._sfx_pose）；正在播的（含出手后举着的那几秒）不打断
		if ot in ["cresson", "khan", "lion"] and float(t.get("dmg", 0.0)) > 0.0 and not t.get("fx_posed", false) and float(t.dur) - float(t.t) > 0.25:
			t["fx_posed"] = true
			var sp0 = t.owner.get("sfx_pose")
			if not (sp0 is Dictionary) or now > float(sp0.rel) + maxf(0.3, float(sp0.get("hold", 0.0))):
				t.owner["sfx_pose"] = {"t0": now, "rel": now + float(t.dur) - float(t.t)}
		if t.has("whip"):
			_whip_early(t)
		if ot != "" and ot != "blade" and ot != "wanderer":
			rings_hold = ot == "will"
			_warn_final(w, cv, t, k, sd, ot)
			rings_hold = false
			continue
		match t.shape:
			"cone":
				# 斩击预警（协调人 11-30：细红弧 + 细波浪裂纹读成乱涂细线）：扇形范围内地面整体压暗（两档台阶），
				# 粗像素裂缝网（主裂 6 道 + 分叉，宽 ≥3 美术格）从脚下往外裂到判定边、后段缝里透暗红；刀刃上起一道白光（读「要挥了」）
				var r3: float = float(t.r)
				var a0: float = float(t.ang) - float(t.half)
				var a1: float = float(t.ang) + float(t.half)
				# 12-02 用户「加预警」：三档压暗色带 + 裂缝 → 和定点引爆同一套（软边墨色实底 + 暗红收缩边 + 墨色判定边 + 最后 0.15 秒闪）
				_area_warn(w, cv, t, "cone", k, sd, now)
				if k > 0.55 and t.get("owner") is Dictionary:
					var oe: Dictionary = t.owner
					var fxs: float = -1.0 if cos(float(t.ang)) < 0.0 else 1.0
					var gk: float = clampf((k - 0.55) / 0.45, 0.0, 1.0)
					var bb: Vector2 = oe.pos + Vector2(fxs * 10.0, -34.0)
					var be: Vector2 = bb + Vector2(fxs * 64.0 * gk, 6.0)
					w.tb_line(_snap(bb), _snap(be), Color(1, 0.97, 0.94), 4.0)   # 刀刃白光：沿刀身从护手往刀尖走一道白
					w.tb_line(_snap(bb + Vector2(0, -2)), _snap(be + Vector2(0, -2)), Color(1, 0.6, 0.5, 0.8), 2.0)
					var gl: Vector2 = be
					var gs: float = 6.0 + 10.0 * gk
					w.tb_poly(PackedVector2Array([gl + Vector2(0, -gs), gl + Vector2(3, 0), gl + Vector2(0, gs), gl + Vector2(-3, 0)]), Color(1, 0.97, 0.94))   # 刃尖十字闪
					w.tb_poly(PackedVector2Array([gl + Vector2(-gs, 0), gl + Vector2(0, -3), gl + Vector2(gs, 0), gl + Vector2(0, 3)]), Color(1, 0.97, 0.94))
				if rng.randf() < 0.5 + k:
					var aa: float = rng.randf_range(a0, a1)
					_fog(t.pos + Vector2.from_angle(aa) * rng.randf_range(20.0, r3 * maxf(0.3, k)), 1, 0.7, 0.0, true, 0.8, Vector2.from_angle(aa) * 30.0)
			"line":
				var d := Vector2.from_angle(float(t.ang))
				var L: float = float(t.len)
				var hw: float = float(t.wid)
				if str(t.get("name", "")) == "处刑" or _is_hunt(t):
					_area_warn(w, cv, t, "line", k, sd, now, _hunt_len(t) if _is_hunt(t) else L, true)   # 12-02：判定是半宽 52 的整条带——软边墨色带（用户：长条加亮边像激光）
					_exec_warn(w, t, k, sd, now, not _is_hunt(t))
					continue
				if str(t.get("name", "")) == "黑毯" or (t.get("fx_carpet", false)):
					# 黑毯预警（11-30 协调人：细雾带拼成的大黑十字太突兀）：从本体往外裂开的粗像素裂地（主缝 + 一侧副缝错开，宽窄不一），
					# 裂口前端崩起碎块
					var sdc: int = absi(hash(Vector2i(int(t.pos.x) + int(float(t.ang) * 100.0), int(t.pos.y))))
					# 裂口底下一条地面压暗带（宽窄起伏，跟大横斩同一套深蓝灰），裂缝压在上面
					_pcrack(w, t.pos, float(t.ang), L, k, sdc)   # 12-01：去掉底下的压暗带（读成粗黑锯齿条），只留裂缝
					_pcrack(w, t.pos + d.orthogonal() * (6.0 + float(sdc % 7)), float(t.ang) + 0.04 * (1.0 if sdc % 2 == 0 else -1.0), L * 0.7, k * 0.9, sdc + 31)
					if rng.randf() < 0.35 and k < 0.95:
						var tip: Vector2 = t.pos + d * L * clampf(k * 1.25, 0.0, 1.0)
						_add(tip + Vector2(rng.randf_range(-8, 8), -4), Vector2(rng.randf_range(-60, 60), -rng.randf_range(80, 160)), rng.randf_range(0.35, 0.55), [BK, FOG[1], Color(0.33, 0.45, 0.54)][rng.randi() % 3], rng.randf_range(4.0, 6.0), 3, 520.0)
					continue
				# 追猎·折返（每段 w_stab，半宽 = wid）/ 皇帝的猎杀（折线每段一条）/ 其它直线：12-02 用户「加预警」→ 和定点引爆同一套实底长条
				_area_warn(w, cv, t, "line", k, sd, now, L)
			"circle":
				var r: float = float(t.r)
				if str(t.get("fx", "")) == "spread":
					# 12-03 游荡者国度蔓延起手（不伤人的 tell，r = 国度当下半径）：不画圈——国度边上的黑雾往外翻涌、越来越密（读「要长大了」）
					var gy3: float = g.combat.GROUND_Y
					for j in (1 if k < 0.5 else 2):
						var aq: float = rng.randf() * TAU
						var ov := Vector2(cos(aq), sin(aq) * gy3)
						_fog(t.pos + ov * r * rng.randf_range(0.9, 1.05), 1, 0.8, 0.0, true, 0.9 + 0.4 * k, ov * rng.randf_range(40.0, 90.0))
					continue
				if r <= 30.0:
					# 刃雨小圈：落点星形裂缝 + 一点渗雾（刃从天上落，见顶层）
					for i in 5:
						_crack(w, t.pos, TAU * float(i) / 5.0 + float(sd % 7), r, k, sd + i, 2.0)
					continue
				if t.get("blast", false):
					_blast_warn(w, cv, t, k, sd, now)
					continue
				# 雾中突袭 r130（游荡者 r150）/ 黑毯·回旋 r150（本体圈）/ 其它大圈：12-02 用户「雾中突袭只有几缕烟」→ 和定点引爆同一套实底圈 + 收缩边
				_blast_warn(w, cv, t, k, sd, now)
				var ow = t.get("owner")
				if k > 0.6 and ow is Dictionary and float(ow.get("sunk_until", 0.0)) > now:
					_tip(w, t.pos + Vector2(4, 2), 16.0 * (k - 0.6) / 0.4)
	rings.flush(w, cv)
	w.tb_flush()
	if pf: t0 = g.prof_add(_pk("fxg_warns"), t0)
	for id in blade_list.keys():
		var it: Array = blade_list[id]
		var e: Dictionary = it[0]
		if e.dead or absf(now - float(it[1])) > 0.2:
			blade_list.erase(id)
			continue
		var snk: float = float(e.get("sfx_sink", 0.0))
		if snk < 0.95:   # 12-02 用户「漂浮感」：接地阴影要实、要贴脚（通用影子偏淡偏大，且被击退时缩小）
			var ssq: Vector2 = e.get("sfx_sq", Vector2.ONE)
			var cr: float = float(e.r) * 0.75 * ssq.x
			w.tb_flush()
			cv.draw_set_transform(e.pos + Vector2(0, float(e.r) * 0.8), 0.0, Vector2(1.0, 0.36))
			cv.draw_circle(Vector2.ZERO, cr, Color(0.03, 0.04, 0.08, 0.32 * (1.0 - snk)))
			cv.draw_circle(Vector2.ZERO, cr * 0.62, Color(0.02, 0.02, 0.05, 0.38 * (1.0 - snk)))
			cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if snk > 0.05 and bcanon.tx == null:
			# 雾下黑影（§11.2 画面要求：黑影是实心椭圆 + 露出雾面的刃尖，穿过非国度地面也看得见）
			var rr: float = float(e.r) * 0.8   # 12-02：雾下黑影缩小（v6 读成地上一大团黑斑）
			var sp: Vector2 = e.pos
			w.tb_flush()
			cv.draw_set_transform(sp, 0.0, Vector2(1.0, 0.42))
			cv.draw_circle(Vector2.ZERO, rr + 6.0, Color(0.03, 0.02, 0.04, 0.45 * snk))
			cv.draw_circle(Vector2.ZERO, rr, Color(0.02, 0.01, 0.03, 0.6 * snk))
			cv.draw_circle(Vector2(-rr * 0.25, -rr * 0.2), rr * 0.45, Color(0.16, 0.04, 0.05, 0.6 * snk))
			cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# 12-02 协调人：沉在雾下滑行时站在自己的墨烟里看不见 → 外圈一道暗红断续边（3 px，带缺口、轻微起伏），在雪地和墨烟上都读得出
			var gy3: float = 0.42
			var prev3 := Vector2.INF
			for i in 21:
				var a3: float = TAU * float(i) / 20.0
				var hs4: int = absi(hash(Vector2i(int(id), i % 20)))
				var q3: Vector2 = _snap(sp + Vector2(cos(a3), sin(a3) * gy3) * (rr + 9.0 + 2.0 * sin(now * 6.0 + float(i))))
				if prev3 != Vector2.INF and hs4 % 6 != 0:
					w.tb_line(prev3, q3, Color(BLOOD[1].lerp(BLOOD[2], 0.5 + 0.5 * sin(now * 8.0)), 0.85 * snk), 3.0)
				prev3 = q3
			if rng.randf() < 0.5:
				var gl = e.get("glide")
				var mvv: Vector2 = Vector2.ZERO
				if gl is Dictionary and not (gl.pts as Array).is_empty():
					mvv = ((gl.pts[0] as Vector2) - sp).normalized()
				_fog(sp - mvv * rr + Vector2(rng.randf_range(-rr, rr) * 0.6, 0), 1, 0.7, 0.0, true, 0.9, -mvv * 60.0 + Vector2(0, -8))
		# 黑毯（铺开中；铺完由国度占位接手）：连续雾带（柔边贴图），毯头往前、往两侧翻卷雾团，偶尔崩出碎屑
		for c in e.get("cps", []):
			if float(c.front) <= 0.0 or c.get("k") != null:
				continue
			var dv: Vector2 = c.dir
			var nv2 := dv.orthogonal()
			var hw2: float = float(c.hw)
			var hd: Vector2 = c.a + dv * float(c.front)
			# 11-30 协调人：软边雾带拼的大黑十字突兀 → 硬边：外圈深蓝灰压暗带（宽窄起伏）+ 中间一条更窄的黑雾芯带，毯头翻硬边烟团
			var sdp: int = absi(hash(Vector2i(int(c.a.x), int(c.a.y)))) % 9973
			pass   # 12-01：铺开的毯身改由国度墨烟格画（_kd_grid），这里只留毯头翻烟
			for sg in [-1.0, 1.0]:
				if rng.randf() < 0.55:
					_fog(hd - dv * rng.randf_range(0.0, 30.0) + nv2 * hw2 * 0.7 * sg, 1, 0.7, 0.0, true, 0.9, nv2 * sg * 45.0 + dv * 20.0)
			if rng.randf() < 0.7:
				_fog(hd + nv2 * rng.randf_range(-hw2, hw2) * 0.5, 1, 0.55, 0.0, true, 1.1, dv * 70.0)
			if rng.randf() < 0.15:
				embers(hd, 1, FOG[0], 140.0, 260.0, 0.4, 4.0)


func _blade_front(w, now: float) -> void:
	for id in ([] if bcanon.tx != null else blade_list.keys()):   # 12-25 全部改由 blade_canon 画
		var e: Dictionary = blade_list[id][0]
		if e.dead:
			continue
		_draw_shades(w, e, now)
		if float(e.get("sfx_sink", 0.0)) > 0.6:
			_tip(w, e.pos + Vector2(6, 0), 22.0 + 3.0 * sin(now * 9.0))   # 露出雾面的一截刃尖
		for x in e.get("ents", []):
			var t: float = float(x.t)
			var hold: float = float(x.hold)
			var life: float = float(x.life)
			var first: bool = not x.get("fx_seen", false)
			x["fx_seen"] = true
			var u: float = clampf((t - hold) / maxf(0.05, life), 0.0, 1.0)
			match str(x.k):
				"rise":
					if first:
						_fog(x.pos, 5, 0.6)
					var tot: float = hold + life
					var hk: float = clampf((t - 0.06) / 0.12, 0.0, 1.0)
					hk = 1.0 - (1.0 - hk) * (1.0 - hk)
					var sink: float = clampf((tot - t) / 0.12, 0.0, 1.0)
					var lean: float = clampf((t - hold) / 0.12, 0.0, 1.0) * 0.85 if hold > 0.0 else 0.0
					var ld: Vector2 = Vector2.from_angle(float(x.get("ang", 0.0))) if x.has("ang") else Vector2.RIGHT
					_rise_blade(w, x.pos, 38.0 * hk * sink, ld, lean)
				"slash":
					if first:
						blade_event("fslash" if x.get("small", false) else "slash", x.pos, float(x.ang), float(x.r))   # 大横斩刀带（11-28 新判定 r300 / 收尾斩 r180）：刀带本身就是读法，不再另画暗红斩痕
				"burst":
					if first:
						# 从国度黑雾里冲出（大横斩第 1.8 秒）：脚下黑雾整团往冲出方向翻涌 + 暗红火星，地上压一圈黑雾
						var bd := Vector2.from_angle(float(x.get("ang", 0.0)))
						for j in 14:
							_fog(x.pos + Vector2(rng.randf_range(-30, 30), rng.randf_range(-16, 16)), 1, 0.9, 0.02 * float(j % 4), false, 2.0, bd * rng.randf_range(80.0, 200.0) + Vector2(0, -rng.randf_range(10, 50)))
						_fog(x.pos, 8, 1.2, 0.0, true, 1.8)
						sparks(x.pos + Vector2(0, -20), float(x.get("ang", 0.0)), 0.8, 12, 320.0, BLOOD, true, 0.35)
				"slam":
					if first:
						_slam_ring(x.pos, float(x.get("r", 130.0)))
				"brake":
					if first:
						var bd2 := Vector2.from_angle(float(x.get("ang", 0.0)))
						for j in 6:
							_fog(x.pos + bd2 * 24.0 + bd2.orthogonal() * (float(j) - 2.5) * 10.0, 1, 0.6, 0.02 * float(j), true, 0.8, bd2 * rng.randf_range(90.0, 150.0) + Vector2(0, -16))
				"upslash":
					_upslash(w, x, u, first)
				"orb":
					_orb(w, x, t, life, e)
				"blast":
					_blast_fx(w, x, t, life, first)
				"spin":
					if first:
						var gy2: float = g.combat.GROUND_Y
						var Rs: float = maxf(60.0, float(x.r))
						for i in 16:
							var aa: float = TAU * float(i) / 16.0
							_fog(x.pos + Vector2(cos(aa), sin(aa) * gy2) * Rs * 0.85, 1, 0.8, 0.0, true, 1.5, Vector2(cos(aa), sin(aa) * gy2) * 110.0)   # 一圈翻起的黑雾
						sparks(x.pos + Vector2(0, -10), 0.0, PI, 14, 320.0, BLOOD, true, 0.3)
						blade_event("spin", x.pos, (g.ppos - (x.pos as Vector2)).angle(), Rs)   # 旋身斩 = 一整圈刀带
				"vortex":
					_vortex(w, x, t, life, first, e)
				"redslash":
					if first:
						for ev0 in bevents:
							if ev0[0] == "exec" and (ev0[1] as Vector2).distance_to(x.pos) < 40.0 and absf(now - float(ev0[3])) < 0.4:
								x["fx_skip"] = true   # 处刑：斩光已由 exec 画
					if not x.get("fx_skip", false):
						_redslash2(w, x, u, first)   # 漆黑长枪：贴地飞行的窄斩波（11-28）
				_:
					pass   # 12-02：投刃·切雾已删（Boss 19f726d5c），未知实体不再兜底画成投刃刃片
		# 呼吸：它的国度往外胀时，边上一圈雾块往外涌（不画细环）
		if false and float(e.get("br_until", 0.0)) > now:   # 12-02 原作：国度不呼吸，边上不再往外涌雾
			var km = g.mech("kingdom")
			if km != null:
				var sw: float = (35.0 if e.type == "wanderer" else 20.0) * sin(PI * (1.0 - (float(e.br_until) - now) / 0.6))
				for k in km.list:
					if int(k.owner_id) == int(e.id) and k.kind == "boss":
						for j in 3:
							var aa: float = rng.randf() * TAU
							var q: Vector2 = k.pos + Vector2(cos(aa), sin(aa) * 0.8) * (float(k.r) + sw * 0.6)
							_fog(q, 1, 0.6, 0.0, true, 1.0, Vector2.from_angle(aa) * 45.0)
						if rng.randf() < 0.2:
							var ab: float = rng.randf() * TAU
							embers(k.pos + Vector2.from_angle(ab) * float(k.r), 1, FOG[0], 90.0, 200.0, 0.4, 4.0)
	# 刃林喷发（国度爆发 / 皇帝的猎杀）、刃雨
	var keep: Array = []
	for ev in bevents:
		var tf: float = ev[3]
		var age: float = now - tf
		var p: Vector2 = ev[1]
		if ev[0] == "flake":
			if age > 1.4:
				continue
			keep.append(ev)
			_draw_flake(w, p, age, float(ev[5]))
			continue
		if ev[0] == "whip":
			if age > 0.5:
				continue
			keep.append(ev)
			_draw_whip(w, ev, age)
			continue
		if ev[0] == "snap":
			if age <= 0.5:
				keep.append(ev)
				_draw_lash(w, ev, age)
			continue
		if ev[0] == "lash":
			if age > (LASH_HIT + 1.0 if canon.on() else 0.5):
				continue
			keep.append(ev)
			if canon.on():
				_draw_reel(w, ev, age - LASH_HIT, false)
			else:
				_draw_lash(w, ev, age)
			continue
		if ev[0] == "dial":
			if age > float(ev[5]) + 0.12 * 20.0 + 0.5:
				continue
			keep.append(ev)
			_draw_dial(w, ev, age)
			continue
		if ev[0] == "star":
			if age > 0.25:
				continue
			keep.append(ev)
			var sk: float = 1.0 - age / 0.25
			var ss: float = 30.0 * (0.6 + 0.4 * sk)
			for dd in [Vector2(1, 0), Vector2(0, 1)]:
				var vv: Vector2 = dd * ss
				var tt: Vector2 = Vector2(-dd.y, dd.x) * 4.0
				w.tb_poly(PackedVector2Array([p - vv, p + tt, p + vv, p - tt]), BLOOD[2])
				w.tb_poly(PackedVector2Array([p - vv * 0.6, p + tt * 0.5, p + vv * 0.6, p - tt * 0.5]), Color(1, 0.9, 0.85))
			continue
		if ev[0] == "imp":   # 12-02 国度斩击落点冲击（裂地 v3 做法）：裂纹 + 墨烟尘墙 + 0.2 秒余震
			if age > 0.9:
				continue
			keep.append(ev)
			if age >= 0.0:
				_impact(w, ev, age)
			continue
		if ev[0] == "exec":
			if age > 0.62:
				continue
			keep.append(ev)
			if age >= -0.12 and age < 0.0:
				_exec_charge(w, ev, age)
			if age >= 0.0:
				_exec_slash(w, ev, age)
			continue
		if ev[0] == "kblade":
			if age > 0.62:
				continue
			keep.append(ev)
			_kblade(w, ev, age)
			continue
		if ev[0] == "beat":
			# 同行者挥刀（30° 刃波的出处）：r70 小刀光，压力层 = 小而统一
			if age > 0.6:
				continue
			keep.append(ev)
			if age >= 0.0:
				if not ev[4]:
					ev[4] = true
					sparks(p + Vector2.from_angle(float(ev[2])) * 30.0, float(ev[2]), 0.6, 5, 260.0, BLOOD, true, 0.22)
				_big_slash2(w, g.wcv, p, float(ev[2]), 70.0, age, PI * 15.0 / 180.0, 0.1, true)   # 12-03：同行者挥刀小刀光改墨棕（红色小月牙读成碎斩击）
			continue
		if ev[0] == "slash" or ev[0] == "spin":
			# 国度 + 横斩（fm_b1）：刀带扫过后残留 0.35 秒再碎散，地上留弧形斩痕；spin = 旋身斩一整圈
			var spin: bool = ev[0] == "spin"
			if age > 0.25:   # 12-01：刀光只留 0.25 秒
				continue
			keep.append(ev)
			var sr: float = float(ev[5]) if ev.size() > 5 else 170.0
			var hf: float = PI if spin else (PI / 3.0 if sr >= 240.0 else PI / 4.0)   # 11-30：横斩 / 接斩 / 收尾斩统一 90°
			if not ev[4]:
				ev[4] = true   # 12-01：不再留地上弧形斩痕（和细红斩线叠在一起太满）
			var swp: float = 0.2 if spin else 0.12
			if not spin and ev.size() > 6 and not ev[6] and age >= swp:
				ev[6] = true   # 12-03 大斩落地冲击：刀弧中段一圈不规整尘环 + 墨棕 / 雪块翻起 + 裂纹 + 轻震
				_fin_impact(p + Vector2.from_angle(float(ev[2])) * sr * 0.7, sr * 0.38, 9)
			_big_slash2(w, g.wcv, p, float(ev[2]), sr, age, hf, swp, true)
			continue
		if ev[0] == "fslash":
			if age > 0.22:
				continue
			keep.append(ev)
			if age >= 0.0:
				if not ev[4]:
					ev[4] = true
					sparks(p + Vector2.from_angle(float(ev[2])) * float(ev[5]) * 0.75, float(ev[2]), 0.4, 6, 300.0, SLASH_SPK, true, 0.2)
				_small_slash(w, p, float(ev[2]), float(ev[5]), age)
			continue
		if ev[0] == "dash":
			continue   # 12-03 协调人：全程暗红斩痕读成激光（用户否过）；冲刺画面全由 _blade_gait 出（残影 2 个 + 犁沟 + 尘浪）
		if ev[0] == "erupt":
			# 刃林（用户 11-25 第二次退回：成片、有体积、少而大）：预警后段已冒头的 3–5 把大刃，结算时 0.14 秒从黑烟里竖到全高，
			# 停一拍，0.3–0.46 秒一起朝外倒下砸地（落地扬黑烟 + 火星），之后沉进烟里
			if age > 0.85:
				continue
			keep.append(ev)
			if age < 0.0:
				continue
			var kr: float = ev[2]
			var gy2: float = g.combat.GROUND_Y
			var sdk2: int = absi(hash(Vector2i(int(p.x), int(p.y)))) % 997
			var nb: int = _kb_n(kr)
			if not ev[4]:
				ev[4] = true
				for i in 12:
					_fog(p + Vector2.from_angle(TAU * i / 12.0) * kr * rng.randf_range(0.3, 0.95), 1, 0.8, 0.0, false, 1.2)
				for j in nb:
					var bq: Vector2 = _kb_pos(p, kr, j, nb, sdk2, gy2)
					_fog(bq, 3, 0.7, 0.0, false, 1.1, Vector2(0, -30))
					sparks(bq + Vector2(0, -20), -PI * 0.5, 0.7, 6, 300.0, BLOOD, true, 0.35)
			var landed: bool = ev.size() > 5
			for j in nb:
				var bq2: Vector2 = _kb_pos(p, kr, j, nb, sdk2, gy2)
				var od2: Vector2 = _kb_dir(p, bq2, sdk2)
				var H: float = 78.0 + 12.0 * float(j % 2)
				var hk: float = clampf(age / 0.14, 0.0, 1.0)
				hk = 1.0 - (1.0 - hk) * (1.0 - hk)
				var hh: float = lerpf(30.0, H, hk)
				var fall: float = clampf((age - 0.3) / 0.16, 0.0, 1.0)
				fall = fall * fall
				var sink: float = clampf((0.85 - age) / 0.3, 0.0, 1.0)
				var trem: float = sin(age * 90.0 + float(j)) * 1.5 if age > 0.14 and age < 0.3 else 0.0
				_big_blade(w, bq2 + Vector2(trem, 0), hh * (0.35 + 0.65 * sink), 22.0 + 4.0 * float(j % 2), od2, fall * 0.92)
				if fall >= 1.0 and not landed:
					var gd2 := Vector2(od2.x, od2.y * 0.55).normalized()
					for s in 4:
						_fog(bq2 + gd2 * H * (0.2 + 0.25 * float(s)), 1, 0.7, 0.0, true, 1.0, gd2.orthogonal() * (40.0 if s % 2 == 0 else -40.0))
					sparks(bq2 + gd2 * H * 0.9, od2.angle(), 1.2, 8, 260.0, BLOOD, true, 0.3)
					embers(bq2 + gd2 * H * 0.5, 5, FOG[2], 120.0, 260.0, 0.45, 4.0)
			if age >= 0.46 and not landed:
				ev.append(true)
		else:
			if age > 0.5:
				continue
			keep.append(ev)
			if age < -0.28:
				continue
			if age < 0.0:
				# 从天上落下的刃：刃尖朝下，两层残影
				var k2: float = (age + 0.28) / 0.28
				for gh in 3:
					var kk: float = clampf(k2 - float(gh) * 0.12, 0.0, 1.0)
					var y: float = -170.0 * (1.0 - kk * kk)
					var tipp: Vector2 = p + Vector2(0, y)
					var col2: Color = BK if gh == 0 else FOG[1 + mini(gh, 1)]
					if gh == 0:
						w.tb_poly(PackedVector2Array([tipp + Vector2(0, 3), tipp + Vector2(-8, -18), tipp + Vector2(0, -44), tipp + Vector2(8, -18)]), OLC)
					w.tb_poly(PackedVector2Array([tipp, tipp + Vector2(-6, -18), tipp + Vector2(0, -40), tipp + Vector2(6, -18)]), col2)
					if gh == 0:
						w.tb_poly(PackedVector2Array([tipp + Vector2(1, -2), tipp + Vector2(6, -18), tipp + Vector2(0, -40), tipp + Vector2(3, -18)]), BLOOD[2])
						w.tb_line(_snap(tipp + Vector2(0, -6)), _snap(tipp + Vector2(0, -34)), Color(1.0, 0.95, 0.92), 2.0)
				continue
			if not ev[4]:
				ev[4] = true
				sparks(p + Vector2(0, -6), -PI * 0.5, 1.3, 10, 260.0, BLOOD, true, 0.3)
				_fog(p, 4, 0.6)
				embers(p, 5, FOG[2], 120.0, 280.0, 0.45, 4.0)
			# 插在地上，0.35 秒后沉下去
			_rise_blade(w, p, 30.0 * clampf((0.5 - age) / 0.15, 0.0, 1.0), Vector2.RIGHT, 0.0, 9.0)
	bevents = keep
	w.tb_flush()


## ---- 利刃 / 游荡者 11-26 新招画面（docs/393 §11.2：伤人的都是本体或它手里的刃）
## 预警外弧：一道连续的暗红斩痕弧（暗边 + 深红芯，中间厚两头尖），k 0→1 从中间往两头长
func _scar_arc(w, c: Vector2, r: float, a0: float, a1: float, k: float) -> void:
	var m: float = (a0 + a1) * 0.5
	var h: float = (a1 - a0) * 0.5 * clampf(k * 1.3, 0.0, 1.0)
	if h < 0.02:
		return
	var n := 16
	for pass_i in 2:
		for j in n:
			var f0: float = float(j) / float(n)
			var f1: float = float(j + 1) / float(n)
			var b0: float = lerpf(m - h, m + h, f0)
			var b1: float = lerpf(m - h, m + h, f1)
			var t0: float = 2.0 + 6.0 * sin(PI * f0) + (2.0 if pass_i == 0 else 0.0)
			var t1: float = 2.0 + 6.0 * sin(PI * f1) + (2.0 if pass_i == 0 else 0.0)
			w.tb_quad(c + Vector2.from_angle(b0) * (r + t0), c + Vector2.from_angle(b1) * (r + t1), c + Vector2.from_angle(b1) * (r - t1), c + Vector2.from_angle(b0) * (r - t0), OLC if pass_i == 0 else BLOOD[1])


## 斩痕：扇形外沿一道暗红月牙（地上），u 0→1 淡掉
func _slash_scar(w, c: Vector2, ang: float, r: float, u: float) -> void:
	var a0: float = ang - PI / 3.0
	var a1: float = ang + PI / 3.0
	var n := 16
	var al: float = 1.0 - u
	for j in n:
		var f0: float = float(j) / float(n)
		var f1: float = float(j + 1) / float(n)
		var th0: float = 10.0 * sin(PI * f0) + 2.0
		var th1: float = 10.0 * sin(PI * f1) + 2.0
		var b0: float = lerpf(a0, a1, f0)
		var b1: float = lerpf(a0, a1, f1)
		var ro: float = r * 0.9
		w.tb_quad(c + Vector2.from_angle(b0) * (ro + 2.0), c + Vector2.from_angle(b1) * (ro + 2.0), c + Vector2.from_angle(b1) * (ro - th1 - 2.0), c + Vector2.from_angle(b0) * (ro - th0 - 2.0), Color(OLC, 0.8 * al))
		w.tb_quad(c + Vector2.from_angle(b0) * ro, c + Vector2.from_angle(b1) * ro, c + Vector2.from_angle(b1) * (ro - th1), c + Vector2.from_angle(b0) * (ro - th0), Color(BLOOD[1], al))


## 大横斩：刀带 0.12 秒从扇形一边扫到另一边，尾巴 0.12–0.45 秒追上收掉；刀头厚 70、尾细；外沿白热刃口 + 暗红带 + 黑刀身 + 深色描边；
## 扫过时刀背后翻出黑雾（从国度里冲出来的读法）、刃尖甩白橙火星；照地红光只在刀头下一小团（红光不铺满屏）
func _big_slash(w, cv, p: Vector2, ca: float, SR: float, age: float) -> void:
	var e0: float = ca - PI / 3.0 - 0.12
	var e1: float = ca + PI / 3.0 + 0.12
	var hd: float = lerpf(e0, e1, 1.0 - pow(1.0 - clampf(age / 0.12, 0.0, 1.0), 2.0))
	var tl: float = maxf(e0, maxf(hd - 1.7, lerpf(e0, e1, clampf((age - 0.12) / 0.33, 0.0, 1.0))))
	if hd - tl < 0.03:
		return
	var R: float = SR
	var fade: float = clampf((age - 0.3) / 0.2, 0.0, 1.0)
	var hp: Vector2 = p + Vector2.from_angle(hd) * (R - 20.0)
	var gt: Texture2D = _glow_tex()
	cv.draw_texture_rect(gt, Rect2(((hp - Vector2(80, 46)) / PX).floor() * PX, Vector2(160, 92)), false, Color(1.0, 0.32, 0.26, 0.24 * (1.0 - fade)))
	var ns := 26
	for pass_i in 4:
		for j in ns:
			var f0: float = float(j) / float(ns)
			var f1: float = float(j + 1) / float(ns)
			var b0: float = lerpf(tl, hd, f0)
			var b1: float = lerpf(tl, hd, f1)
			var tm: float = 0.42 * R / 0.47   # 最厚 ≈ 0.42R（静态对照 r300 过审）
			var t0: float = (4.0 + tm * pow(f0, 1.2) * pow(1.0 - f0, 0.3)) * (1.0 - 0.6 * fade)   # 两头尖的月牙：最厚处在刀头后一点
			var t1: float = (4.0 + tm * pow(f1, 1.2) * pow(1.0 - f1, 0.3)) * (1.0 - 0.6 * fade)
			var ro: float = R
			var r0i: float = R - t0
			var r1i: float = R - t1
			var cc: Color
			match pass_i:
				0:
					ro = R + 3.0
					r0i -= 3.0
					r1i -= 3.0
					cc = OLC
				1:
					cc = BK
				2:
					r0i = R - t0 * 0.3   # 暗红带收到刀身 30%，黑刀身为主
					r1i = R - t1 * 0.3
					cc = BLOOD[1].lerp(BLOOD[2], f0)
				_:
					r0i = R - 4.0 - 5.0 * f0
					r1i = R - 4.0 - 5.0 * f1
					cc = Color(1.0, 1.0, 0.97) if f0 > 0.3 else BLOOD[3]
			if fade > 0.0:
				cc.a = 1.0 - fade
			w.tb_quad(p + Vector2.from_angle(b0) * ro, p + Vector2.from_angle(b1) * ro, p + Vector2.from_angle(b1) * r1i, p + Vector2.from_angle(b0) * r0i, cc)
	if age < 0.3:
		for i in 3:
			var bq: float = lerpf(tl, hd, rng.randf() * 0.8)
			var q: Vector2 = p + Vector2.from_angle(bq) * (R - 30.0)
			_fog(q, 1, 0.8, 0.0, false, 2.2, Vector2.from_angle(bq) * 60.0 + Vector2.from_angle(bq - PI * 0.5) * 40.0)
		sparks(hp, hd + PI * 0.5, 0.6, 3, 320.0, [Color(1, 0.96, 0.9), Color(1.0, 0.62, 0.3), BLOOD[3], BLOOD[2]], true, 0.3)


## 地上斩痕（漆黑长枪，fm_b2）：锯齿黑痕 + 暗红芯，1.4 秒淡掉，芯里零星火星；只一条窄带，不铺红光
func _draw_bscars(w, cv, now: float) -> void:
	if bscars.is_empty():
		return
	var keep: Array = []
	for sc in bscars:
		var age: float = now - float(sc[2])
		if age > 1.4:
			continue
		keep.append(sc)
		var a: Vector2 = sc[0]
		var b: Vector2 = sc[1]
		var d: Vector2 = (b - a)
		var L: float = d.length()
		if L < 2.0:
			continue
		d /= L
		var nv := d.orthogonal()
		var al: float = clampf((1.4 - age) / 0.5, 0.0, 1.0)
		var grow: float = clampf(age / 0.08, 0.0, 1.0)
		var Wd: float = float(sc[3])
		var sd: int = int(sc[4])
		var n: int = maxi(4, int(L / 22.0))
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		var core_t := PackedVector2Array()
		var core_b := PackedVector2Array()
		for i in n + 1:
			var f: float = float(i) / float(n)
			var q: Vector2 = a + d * L * f * grow
			var taper: float = sin(PI * clampf(f, 0.02, 0.98))
			var jg: float = (float(absi(hash(Vector2i(sd, i))) % 100) / 100.0) * 0.6 + 0.4
			top.append(_snap(q + nv * Wd * 0.5 * taper * jg))
			bot.append(_snap(q - nv * Wd * 0.5 * taper * (1.4 - jg)))
			core_t.append(_snap(q + nv * Wd * 0.14 * taper))
			core_b.append(_snap(q - nv * Wd * 0.14 * taper))
		var poly := PackedVector2Array(top)
		var cpoly := PackedVector2Array(core_t)
		for i in range(n, -1, -1):
			poly.append(bot[i])
			cpoly.append(core_b[i])
		w.tb_polygon(poly, Color(BK, 0.9 * al))
		w.tb_polygon(cpoly, Color(BLOOD[2], al * (0.6 + 0.4 * sin(now * 18.0 + float(sd)))))
		if rng.randf() < 0.3 * al:
			embers(a + d * L * rng.randf(), 1, BLOOD[3], 60.0, 120.0, 0.5, 3.0)
	bscars = keep
	w.tb_flush()


## 刀光带：以 c 为心、从 tl 到 hd 角的一段月牙（白头 + 深红身 + 黑尾，暗描边），sy = 纵向压扁，th = 头部最大厚度
func _arc_band(w, c: Vector2, R: float, tl: float, hd: float, sy: float, th: float) -> void:
	if absf(hd - tl) < 0.03:
		return
	var ns := 18
	for pass_i in 2:
		for j in ns:
			var f0: float = float(j) / float(ns)
			var f1: float = float(j + 1) / float(ns)
			var b0: float = lerpf(tl, hd, f0)
			var b1: float = lerpf(tl, hd, f1)
			var o: float = 3.0 if pass_i == 0 else 0.0
			var cc: Color = OLC
			if pass_i == 1:
				cc = Color(1.0, 0.95, 0.92) if f0 > 0.86 else (BLOOD[2] if f0 > 0.5 else (BLOOD[1] if f0 > 0.2 else BK))
			var t0: float = 5.0 + th * f0 + o
			var t1: float = 5.0 + th * f1 + o
			w.tb_quad(c + Vector2(cos(b0), sin(b0) * sy) * (R + o), c + Vector2(cos(b1), sin(b1) * sy) * (R + o),
				c + Vector2(cos(b1), sin(b1) * sy) * (R - t1), c + Vector2(cos(b0), sin(b0) * sy) * (R - t0), cc)


## 上撩（雾中突袭钻出）：本体从地下钻出、刃往上撩——一道竖起的大月牙刀光从地面往上划，
## 脚下星形裂缝 + 黑雾往四周翻 + 碎石
func _upslash(w, x: Dictionary, u: float, first: bool) -> void:
	var p: Vector2 = x.pos
	var R: float = float(x.r)
	if first:   # 12-02 v6 退回（钻出那帧盖满队长）：雾不排整圈、火星减半、刀光弧压到一半
		for i in 4:
			var aa: float = rng.randf() * TAU
			_fog(p + Vector2(cos(aa), sin(aa) * 0.6) * R * rng.randf_range(0.2, 0.5), 2, 0.55, 0.0, true, rng.randf_range(0.6, 1.0), Vector2(cos(aa), sin(aa) * 0.6) * 90.0 + Vector2(0, -30))
		sparks(p + Vector2(0, -30), -PI * 0.5, 0.5, 7, 380.0, BLOOD, true, 0.3)
		embers(p, 4, FOG[2], 170.0, 320.0, 0.5, 4.0)
	for i in 5:
		_icrack(w, p, TAU * float(i) / 5.0 + 0.4 + float(i % 2) * 0.3, R * (0.5 + 0.1 * float(i % 3)) * minf(1.0, u * 4.0), 77 + i * 5, 1.0 - u, 1.0 - u, 0)
	# 刀光：以腰为心、从右下往左上划过约 140°，前 35% 划完，之后尾巴追上收掉
	var hd: float = lerpf(0.5, -2.0, 1.0 - pow(1.0 - clampf(u / 0.35, 0.0, 1.0), 2.0))
	var tl: float = lerpf(0.5, hd, clampf((u - 0.3) / 0.7, 0.0, 1.0))
	tl = maxf(tl, hd)
	_arc_band(w, p + Vector2(0, -30), R * 0.45, tl, hd, 1.15, 12.0)


## 旋斩（黑毯·回旋 / 雾行钻出 / 皇帝的猎杀途经）：刃贴地旋一整圈——斩环带头扫过 360°，扬起一圈黑雾
func _spin(w, x: Dictionary, u: float, first: bool) -> void:
	var p: Vector2 = x.pos
	var R: float = maxf(60.0, float(x.r))
	var gy: float = g.combat.GROUND_Y
	if first:
		for i in 12:
			var aa: float = TAU * float(i) / 12.0
			_fog(p + Vector2(cos(aa), sin(aa) * gy) * R * 0.8, 1, 0.55, 0.0, true, 0.9, Vector2(cos(aa), sin(aa) * gy) * 90.0)
		sparks(p + Vector2(0, -10), 0.0, PI, 14, 320.0, BLOOD, true, 0.3)
	var hd: float = TAU * clampf(u / 0.55, 0.0, 1.0)
	var tl: float = minf(hd, maxf(0.0, hd - 2.4) + TAU * clampf((u - 0.55) / 0.45, 0.0, 1.0))
	_arc_band(w, p, R, tl, hd, gy, 18.0)


## 红漩（漆黑长枪起手，原作 BV1ru41157cJ 166.6–166.9 秒：本体身边聚起一团暗红漩涡，变成黑红的洞）：
## 刃尖高度四条旋臂往里卷、越卷越紧，中心黑洞越来越大，暗红颗粒被吸进去
func _vortex(w, x: Dictionary, t: float, life: float, first: bool, e := {}) -> void:
	# 11-30：聚在刃尖（本体朝队长那侧、刀举起的位置），处刑（0.9 秒）大一号
	var bp: Vector2 = e.pos if not e.is_empty() and (e.pos as Vector2).distance_to(x.pos) < 80.0 else x.pos
	var fs: float = 1.0 if g.ppos.x >= bp.x else -1.0
	var c: Vector2 = bp + Vector2(TIP_X * fs, TIP_Y)
	var big: float = 1.35 if life >= 0.85 else 1.0
	if life >= 0.85:   # 12-01 原作：漩涡约 0.4 秒转起来再斩（处刑预警 0.9 秒，前 0.5 秒不出漩涡）
		if t < life - 0.4:
			return
		t -= life - 0.4
		life = 0.4
	var k: float = clampf(t / maxf(0.05, life), 0.0, 1.0)
	var R: float = (14.0 + 22.0 * k) * big
	for arm in 4:
		var prev := Vector2.INF
		for i in 12:
			var f: float = float(i) / 11.0
			var aa: float = float(arm) * TAU / 4.0 + t * 11.0 + f * 3.2
			var q: Vector2 = c + Vector2(cos(aa), sin(aa) * 0.8) * R * (1.0 - f * 0.8)
			if prev != Vector2.INF:
				w.tb_line(_snap(prev), _snap(q), OLC, 7.0)
				w.tb_line(_snap(prev), _snap(q), BLOOD[1] if f < 0.6 else BLOOD[2], 4.0)
			prev = q
	w.tb_circle(c, 6.0 + 9.0 * k, Color(0.02, 0.0, 0.01), 1.0, 14)
	w.tb_circle(c, 2.0 + 4.0 * k, Color(0.3, 0.0, 0.02), 1.0, 10)
	if rng.randf() < 0.8:
		var aq: float = rng.randf() * TAU
		_add(c + Vector2.from_angle(aq) * (R + 26.0), -Vector2.from_angle(aq) * (R + 26.0) / 0.25, 0.25, BLOOD[rng.randi_range(1, 3)], 2.0, 2)


## 红色斩光（漆黑长枪，原作 167.2 秒）：一道细长的红色刀光沿线劈出（白芯 + 红身 + 暗边，前粗后尖），
## 0.25 秒内变细淡掉；沿线溅深红火花，起点一团红十字闪光
func _redslash(w, x: Dictionary, u: float, first: bool) -> void:
	var p: Vector2 = x.pos + Vector2(0, -24)
	var d := Vector2.from_angle(float(x.ang))
	var nv := d.orthogonal()
	var L: float = float(x.r)
	if first:
		for i in 8:
			sparks(p + d * L * float(i) / 8.0, float(x.ang) + PI * 0.5 * (1.0 if i % 2 == 0 else -1.0), 0.6, 2, 220.0, BLOOD, true, 0.3)
		sparks(p, float(x.ang), 0.5, 10, 380.0, [Color(1, 0.95, 0.92), BLOOD[3], BLOOD[2], BLOOD[1]], true, 0.3)
	if first:
		bscars.append([x.pos + d * 10.0, x.pos + d * L, g.t, 26.0, rng.randi() % 997])   # 斩光过后地上留一道锯齿斩痕（fm_b2）
	var a: float = 1.0 - u
	var W: float = 26.0 * (1.0 - 0.6 * u)
	w.tb_poly(PackedVector2Array([p - nv * (W + 3.0), p + d * L * 0.35 - nv * (W * 0.7 + 3.0), p + d * (L + 6.0), p + d * L * 0.35 + nv * (W * 0.7 + 3.0), p + nv * (W + 3.0)]), Color(OLC, a))
	w.tb_poly(PackedVector2Array([p - nv * W, p + d * L * 0.35 - nv * W * 0.7, p + d * L, p + d * L * 0.35 + nv * W * 0.7, p + nv * W]), Color(BLOOD[2], a))
	w.tb_poly(PackedVector2Array([p - nv * W * 0.35, p + d * L * 0.4 - nv * W * 0.2, p + d * (L - 10.0), p + d * L * 0.4 + nv * W * 0.2, p + nv * W * 0.35]), Color(1.0, 0.95, 0.92, a))
	if u < 0.4:
		var cs: float = 26.0 * (1.0 - u / 0.4)
		w.tb_poly(PackedVector2Array([p + Vector2(0, -cs), p + Vector2(4, 0), p + Vector2(0, cs), p + Vector2(-4, 0)]), BLOOD[3])
		w.tb_poly(PackedVector2Array([p + Vector2(-cs, 0), p + Vector2(0, -4), p + Vector2(cs, 0), p + Vector2(0, 4)]), BLOOD[3])


## 立着的刃（画布直接画，碎刃弹用）：底 base、高 h、宽 wd；lean 朝 d 前倾比例
func _stand_blade(cv, base: Vector2, h: float, wd: float, d: Vector2, lean: float) -> void:
	if h < 2.0:
		return
	var up := Vector2(0, -1).lerp(Vector2(d.x, d.y * 0.5).normalized(), lean).normalized()
	var n := up.orthogonal()
	var hw: float = wd * 0.5
	cv.draw_colored_polygon(PackedVector2Array([base - n * (hw + 4.0) + Vector2(0, 2), base + n * (hw + 4.0) + Vector2(0, 2), base + n * (hw + 2.0) + Vector2(0, -1), base - n * (hw + 2.0) + Vector2(0, -1)]), FOG[0])
	cv.draw_colored_polygon(PackedVector2Array([base - n * (hw + 2.0), base + up * h * 0.55 - n * (hw + 2.0), base + up * (h + 4.0), base + up * h * 0.55 + n * (hw + 2.0), base + n * (hw + 2.0)]), OLC)
	cv.draw_colored_polygon(PackedVector2Array([base - n * hw, base + up * h * 0.55 - n * hw, base + up * h, base + up * h * 0.55 + n * hw, base + n * hw]), BK)
	cv.draw_colored_polygon(PackedVector2Array([base + n * (hw - 2.5), base + up * h * 0.55 + n * (hw - 2.5), base + up * h, base + up * h * 0.55 + n * hw, base + n * hw]), BLOOD[2])
	cv.draw_line(base + up * 3.0, base + up * (h - 5.0), Color(1.0, 0.95, 0.92), 2.0)


## ---- 国度（萨米利刃 / 游荡者 / 范式等的国度场地；判定在 mech_kingdom，这里只画）
## 12-06 用户定稿 C4（原第 7 号样张开关，合入后固化为唯一画法；旧黑烟圈 / 按格墨烟 / 墨帘 / 吞地 / C2 / C3 方向删掉，见 docs/393 §15.15、§17）：
## 原作对照 B 站 BV1ru41157cJ 118–167 秒、BV1nu4y1U7Qt 119 秒：国度按地格铺，格里往上飘黑烟。
## 雾场：国度格（32×24）并成 2×2 粗格（64×48，≥2 个细格在才算在），粗格按到国度外的距离算深度（边 1 → 中心 4 封顶，外圈 0 / -1 两圈漫出），
## 粗格角取四邻深度平均 → 顶点透明度，三角形逐顶点插值 = 双线性放大，看不出网格；暗度从中心往外渐变，边缘漫出约一格半渐隐。
## 地面层（本函数）：贴地暗层（近黑实色，中心 0.42）+ 远雾团（噪声帧条往左慢飘）+ 1/3 的格冒原作往上飘的黑烟。
## 空中层（draw_air，world 单位排序层之后）：空中雾 A（大团往右）+ B（中团往左上，交叉成翻滚）+ 高处雾缕（更快、随镜头 ×0.06 视差 ±16 px），黑灰不加紫蓝；
##   队长周围半径 105 柔边空洞（中心剩 12%），精英 / Boss 半径 56（Boss ×1.4）浅空洞（剩 55%）。敌弹 / 预警在 foe_top、红弧刃在 draw_front，都在雾上；拾取物在雾下。
## 受影响标记：队员站在国度里脚下暗红内沿黑烟环 + 2 缕上飘黑烟，HUD 状态行「国度 · 攻速 −50%」。
## 格集合变了才重建网格（≤0.15 秒一次）；每帧地面 2 次 + 空中 3 次 canvas_item_add_triangle_array + 标记 1 次。
func kingdom_draw(km) -> void:
	var pf: bool = g.prof_on
	var t0: int = Time.get_ticks_usec() if pf else 0
	_kd_grid(g.wcv, km, g.t)
	for k in km.list:
		if fx_tl and not k.get("fx_tl", false):
			k["fx_tl"] = true
			_tl("layer", "%s %s r=%d" % [str(k.get("owner_type", "")), str(k.kind), int(float(k.r))])
		if k.kind == "nursery":
			if k.has("b"):
				ccanon.strip(self, g.world, k, g.t)   # 苗圃带（12-22 docs/448 C2：克雷松裂隙裂过的地方留 3 秒）
			else:
				ccanon.nursery(self, g.wcv, g.world, k, g.t, g.combat.GROUND_Y)   # 苗圃吞地（11-28，fm_c3）
	if pf: g.prof_add(_pk("fx_kingdom"), t0)

const KC_W := 32.0          # 国度格（判定无关，只是铺设单位）

const KC_H := 24.0

const KD_INK := Color(0.047, 0.047, 0.07)

const FOG_FR := 64          # 雾帧条帧数（一帧平移 1 个贴图像素）

const F3_CW := 64.0         # 雾场粗格

const F3_CH := 48.0

const F3_DMAX := 4

const F4_GROUND := 0.42     # 贴地暗层中心不透明度

var f3_sig := -1

var f3_built := -99.0

var f3_pts := PackedVector2Array()

var f3_cg := PackedColorArray()

var f3_cm := PackedColorArray()

var f3_uv1 := PackedVector2Array()

var f3_uv2 := PackedVector2Array()

var f3_idx := PackedInt32Array()

var f3_cen := Vector2.ZERO

var f3_frame := -1

var f3_far: Array = []      # 远雾团帧条


func _kd_put(cells: Dictionary, key: Vector2i, al: float, edge: float) -> void:
	var o = cells.get(key)
	if o == null:
		cells[key] = [al, edge]
	elif al > float(o[0]) or edge < float(o[1]):
		cells[key] = [maxf(float(o[0]), al), minf(float(o[1]), edge)]   # 换新的一份，不改原来那份：打头那几片的格表几帧共用（_kd_head）


## 一段条带（黑毯 / 连接带）里的格子：t0 = 铺开起点时刻，spd = 每秒铺多远（<0 = 一次铺满）
func _kd_seg(cells: Dictionary, a: Vector2, b: Vector2, hw: float, age: float, fade: float, spd: float) -> void:
	var lo: Vector2 = Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(hw, hw)
	var hi: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(hw, hw)
	for iy in range(int(floorf(lo.y / KC_H)), int(floorf(hi.y / KC_H)) + 1):
		for ix in range(int(floorf(lo.x / KC_W)), int(floorf(hi.x / KC_W)) + 1):
			var c := Vector2((float(ix) + 0.5) * KC_W, (float(iy) + 0.5) * KC_H)
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(c, a, b)
			# 12-02 v10 退回（整齐长条臂读成十字黑线）：沿路径的墨团带——中线随距离摆动、宽窄起伏、边缘按格哈希破碎、末端 30% 渐细渐散
			var sl: float = q.distance_to(a)
			var u: float = sl / maxf(1.0, a.distance_to(b))
			var sdg: float = float(absi(hash(Vector2i(int(a.x), int(a.y)))) % 628) / 100.0
			var nv := (b - a).normalized().orthogonal() if a.distance_to(b) > 1.0 else Vector2.ZERO
			var off: float = sin(sl * 0.021 + sdg) * hw * 0.35 + sin(sl * 0.057 + sdg * 2.0) * hw * 0.15
			var hwl: float = hw * (0.7 + 0.3 * sin(sl * 0.035 + sdg * 3.0)) * (1.0 - 0.75 * clampf((u - 0.7) / 0.3, 0.0, 1.0))
			var d: float = (q + nv * off).distance_to(c)
			if d >= hwl or (d > hwl * 0.6 and absi(hash(Vector2i(ix, iy))) % 3 == 0):
				continue
			var rev: float = 1.0 if spd < 0.0 else clampf((age - sl / spd) / 0.35, 0.0, 1.0)
			_kd_put(cells, Vector2i(ix, iy), rev * fade * (1.0 - 0.5 * clampf((u - 0.75) / 0.25, 0.0, 1.0)), d / maxf(1.0, hwl))

## 软边墨团：噪声边缘的圆团，中心浓、往外按 4 档变淡（像素画的「软」：分档 + 边缘噪声，不用平滑渐变）
## 统一预警配色（12-03 协调人：雪祀等 Boss 沿用利刃那套「实底 + 收缩边 + 判定边 + 结算前闪」，但换自己的专属色）：
## wpal 0 = 利刃墨黑暗红（缺省）；1 = 雪祀冰靛。调用方画前设、画完复位 0
var wpal := 0

var rings = Rings.new()    # 小圆预警存着用（docs/449 §13）

var rings_on := true       # 关掉 = 逐点算（warn_ring_test 拿来对照）

var rings_hold := false    # 「萨米的意志」一次几十个圈：连着的圈攒成一批提交，碰到别的招先交，次序不变；别家的圈上面还要盖东西，当场提交

## 结局 Boss 落点冲击（12-03）：[位置, r, 出生 t, 种子, 配色 id]。结算瞬间：一圈不规整的尘团往外推（有缺口、远近起伏）+ 碎块翻起
## （专属色实底 / 雪两色）+ 轻震（r ≥ 90 2 px，否则 1 px，同一帧多处只震一次）；地上 5–7 道专属色裂纹 0.08 秒长满、0.5 秒淡掉
var fimps: Array = []

var fimp_kick_t := -9.0


func _fin_impact(p: Vector2, r: float, pid: int, crack := true, dust := SNOW_DUST) -> void:
	var gy: float = g.combat.GROUND_Y
	var sd: int = absi(hash(Vector2i(int(p.x), int(p.y)))) % 9973
	var pal: Array = WPAL[pid]
	var rr: float = clampf(r, 24.0, 220.0)
	for i in 14:
		var hs: int = absi(hash(Vector2i(sd, i)))
		if hs % 5 == 0:
			continue   # 缺口
		var aa: float = TAU * (float(i) + float(hs % 70) / 100.0) / 14.0
		var o := Vector2(cos(aa), sin(aa) * gy)
		var q: Vector2 = p + o * rr * (0.3 + float((hs >> 4) % 40) / 100.0)
		for j in 2:
			_add(q, o * (90.0 + float((hs >> 9) % 80)) * (0.6 + 0.4 * float(j)) + Vector2(0, -rng.randf_range(20.0, 60.0)), rng.randf_range(0.3, 0.5), dust if (i + j) % 3 != 0 else (pal[0] as Color), 3.0 if j == 0 else 2.0, 3, 260.0)
	for i in clampi(int(rr / 8.0), 6, 16):
		var a2: float = rng.randf() * TAU
		var o2 := Vector2(cos(a2), sin(a2) * gy)
		_add(p + o2 * rr * rng.randf_range(0.1, 0.5), o2 * rng.randf_range(60.0, 150.0) + Vector2(0, -rng.randf_range(90.0, 180.0)), rng.randf_range(0.4, 0.6), [pal[0], dust, pal[1]][i % 3], rng.randf_range(3.0, 5.0), 3, 560.0)
	if g.t - fimp_kick_t > 0.05:
		fimp_kick_t = g.t
		g.world.kick(Vector2.from_angle(rng.randf() * TAU), 2 if rr >= 90.0 else 1, 0.08)
	if crack:
		fimps.append([p, rr, g.t, sd, pid])


func _draw_fimps(w, now: float) -> void:
	if fimps.is_empty():
		return
	var keep: Array = []
	var gy: float = g.combat.GROUND_Y
	for f in fimps:
		var age: float = now - float(f[2])
		if age > 0.5:
			continue
		keep.append(f)
		var al: float = 1.0 - clampf((age - 0.2) / 0.3, 0.0, 1.0)
		var gr: float = clampf(age / 0.08, 0.0, 1.0)
		var pal: Array = WPAL[int(f[4])]
		var sd: int = int(f[3])
		var nc: int = 5 + sd % 3
		for i in nc:
			var hs: int = absi(hash(Vector2i(sd + 7, i)))
			var aa: float = TAU * (float(i) + float(hs % 60) / 100.0) / float(nc)
			var dv := Vector2(cos(aa), sin(aa) * gy)
			var L: float = float(f[1]) * dv.length() * (0.5 + float((hs >> 5) % 50) / 100.0)
			_crack_col(w, f[0], dv.angle(), L, gr, sd + i * 13, Color(pal[2], al), Color(pal[4], 0.8 * al), 3.0)
	fimps = keep


## 软边墨团（统一预警实底 / 刑道带芯 / 各色 wblob 的底稿）；12-06 国度改 C4 后只剩预警在用
var ink_blob: Array = []

## 墨团 / 烟丝贴图按需烤（12-03：原来只在国度网格里烤，没有国度的场次——结局 Boss——统一预警的实底整片不画）
func _ensure_blobs() -> void:
	if ink_blob.is_empty():
		for i in 4:
			ink_blob.append(_ink_blob_bake(3301 + i * 17))

## 各 Boss 的预警配色表（id → [实底, 收缩边起, 收缩边止, 结算前闪, 判定边, 收缩边衬线]）；0 = 利刃（走墨团 + 原配色，不进表）。
## 实底一律取深、满不透明：雪面罩层会把浅色洗白（12-03 雪祀 v3 冰靛实底看不见）
const WPAL := {
	1: [Color(0.1, 0.12, 0.48), Color(0.28, 0.32, 0.87), Color(0.67, 0.71, 1.0), Color(0.93, 0.95, 1.0), Color(0.094, 0.11, 0.44), Color(0.03, 0.04, 0.2, 0.65)],   # 雪祀冰靛
	2: [Color(0.2, 0.12, 0.06), Color(0.35, 0.62, 0.22), Color(0.45, 0.85, 0.35), Color(0.96, 1.0, 0.92), Color(0.13, 0.085, 0.06), Color(0.06, 0.04, 0.02, 0.7)],   # 纠缠藤蔓：土褐 + 焦绿 → 藤绿
	3: [Color(0.2, 0.12, 0.06), Color(0.25, 0.5, 0.3), Color(0.38, 0.7, 0.42), Color(0.96, 1.0, 0.92), Color(0.13, 0.085, 0.06), Color(0.06, 0.04, 0.02, 0.7)],   # 古老藤蔓：苔绿
	4: [Color(0.1, 0.16, 0.29), Color(0.42, 0.6, 0.84), Color(0.82, 0.93, 1.0), Color(1.0, 1.0, 1.0), Color(0.07, 0.13, 0.27), Color(0.02, 0.05, 0.12, 0.7)],   # 意志：深冷蓝实底 + 冰白边（原作冰凌的黑根亮尖、蓝冰，没有紫）
	5: [Color(0.13, 0.13, 0.16), Color(0.52, 0.1, 0.1), Color(0.88, 0.93, 0.98), Color(1.0, 1.0, 1.0), Color(0.03, 0.03, 0.04), Color(0.02, 0.02, 0.03, 0.7)],   # 木裂：灰黑实底 + 暗红 → 冷白边
	6: [Color(0.26, 0.12, 0.4), Color(0.54, 0.28, 0.8), Color(0.85, 0.7, 1.0), Color(1.0, 0.96, 1.0), Color(0.3, 0.16, 0.45), Color(0.12, 0.05, 0.2, 0.7)],   # 克雷松淡紫 270°
	7: [Color(0.3, 0.05, 0.04), Color(0.72, 0.1, 0.06), Color(0.95, 0.32, 0.2), Color(1.0, 0.94, 0.9), Color(0.16, 0.02, 0.02), Color(0.08, 0.0, 0.0, 0.7)],   # 哈兰杜汗暗红 4°
	8: [Color(0.34, 0.23, 0.08), Color(0.85, 0.62, 0.15), Color(0.95, 1.0, 0.3), Color(1.0, 1.0, 0.9), Color(0.3, 0.2, 0.08), Color(0.14, 0.08, 0.02, 0.7)],
	9: [Color(0.41, 0.3, 0.21), Color(0.24, 0.17, 0.12), Color(0.2, 0.14, 0.1), Color(0.82, 0.84, 0.88), Color(0.62, 0.6, 0.58), Color(0.06, 0.04, 0.03, 0.7)],   # 12-03 利刃大斩落地：墨棕碎块 / 深棕裂纹 / 雪灰裂边   # 路加萨尔古斯：深铜实底 + 金橙 → 金黄 64°
	10: [Color(0.8, 0.54, 0.1), Color(0.85, 0.62, 0.15), Color(0.95, 1.0, 0.3), Color(1.0, 1.0, 0.9), Color(0.3, 0.2, 0.08), Color(0.14, 0.08, 0.02, 0.7)],   # 路加，旋钮 boss/twin_canon 开着时：实底换成金沙（8 号的深铜铺在白沙上发灰发脏）
}

const WPAL_EXTRA := 9   # 9 = 利刃大斩落地冲击（墨棕实底 / 雪灰裂纹），见 WPAL[9]

const WPAL_OF := {"shaman": 1, "shaman2": 1, "vine": 2, "vine2": 3, "will": 4, "lead": 5, "cresson": 6, "khan": 7, "lion": 8}

var wblobs := {}


func _wblob(i: int) -> Texture2D:
	if wpal == 0:
		return ink_blob[i % ink_blob.size()]
	if not wblobs.has(wpal):
		var arr: Array = []
		var fc: Color = WPAL[wpal][0]
		for j in 4:
			var img: Image = _ink_blob_img(3301 + j * 17)
			for y in img.get_height():
				for x in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.0:
						img.set_pixel(x, y, Color(fc, c.a))
			arr.append(ImageTexture.create_from_image(img))
		wblobs[wpal] = arr
	return wblobs[wpal][i % 4]


func _wsh() -> Color:   # 收缩边底下的深色衬线
	return Color(0.05, 0.0, 0.02, 0.6) if wpal == 0 else WPAL[wpal][5]


func _wedge(k: float, fl: bool) -> Color:   # 收缩边（越接近结算越亮；最后 0.15 秒闪）
	if wpal == 0:
		return Color(1.0, 0.55, 0.45) if fl else BLOOD[1].lerp(BLOOD[2], clampf(k * 1.2, 0.0, 1.0))
	var p: Array = WPAL[wpal]
	return p[3] if fl else (p[1] as Color).lerp(p[2], clampf(k * 1.2, 0.0, 1.0))


func _wout(k: float, fl: bool) -> Color:   # 判定边（外沿）
	if wpal == 0:
		return Color(BLOOD[2], 0.9) if fl else Color(0.08, 0.02, 0.05, 0.55 + 0.3 * k)
	var p: Array = WPAL[wpal]
	return Color(p[3], 0.95) if fl else Color(p[4], 0.6 + 0.3 * k)

## 暗红软墨团（刑道带芯用）：同墨团的形状与透明度台阶，颜色换成暗红（墨团本色近黑，调制色压不出红）
var blood_blob: Array = []


func _blood_blob(i: int) -> Texture2D:
	if blood_blob.is_empty():
		for j in 4:
			var img: Image = _ink_blob_img(3301 + j * 17)
			for y in img.get_height():
				for x in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.0:
						img.set_pixel(x, y, Color(0.5, 0.06, 0.08, c.a))
			blood_blob.append(ImageTexture.create_from_image(img))
	return blood_blob[i % blood_blob.size()]


func _ink_blob_bake(seed: int) -> Texture2D:
	return ImageTexture.create_from_image(_ink_blob_img(seed))


## 墨团底图：每张只算一次（墨色 / 犁沟 / 刑道 / 各家预警都用同样四张换色），给的是副本
static var _ink_memo := {}

static func _ink_blob_img(seed: int) -> Image:
	if _ink_memo.has(seed):
		return (_ink_memo[seed] as Image).duplicate()
	var sz := 24
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.18
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = float(sz) * 0.5
	for y in sz:
		for x in sz:
			var d: float = Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
			var v: float = 1.0 - d + n.get_noise_2d(float(x), float(y)) * 0.35
			if v <= 0.05:
				continue
			var a: float = floorf(clampf(v * 1.6, 0.0, 1.0) * 4.0) / 4.0 * 0.55
			if a <= 0.0:
				continue
			img.set_pixel(x, y, Color(KD_INK.r, KD_INK.g, KD_INK.b, a))
	_ink_memo[seed] = img
	return img.duplicate()

var soft_wisp: Array = []



func _soft_wisp_bake(seed: int, var_i: int) -> Texture2D:
	var w := 24
	var h := 48
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.12
	n.fractal_octaves = 3
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bend: float = [-5.0, 3.5, 6.0, -2.5][var_i % 4]
	var wig: float = [1.2, 2.2, 1.6, 2.8][var_i % 4]
	for y in h:
		for x in w:
			var fy: float = float(h - 1 - y) / float(h - 1)   # 0 底 → 1 顶
			var cx: float = float(w) * 0.5 + bend * pow(fy, 1.6) + sin(fy * 5.5 + float(var_i)) * wig * fy
			var hw: float = float(w) * 0.44 * (1.0 - 0.4 * fy) * (0.85 + 0.3 * (n.get_noise_2d(3.0, float(y) * 0.5) * 0.5 + 0.5))
			var f: float = clampf(1.0 - absf(float(x) + 0.5 - cx) / maxf(0.8, hw), 0.0, 1.0)
			f = f * f * (3.0 - 2.0 * f)
			var nv: float = n.get_noise_2d(float(x) * 1.1, float(y) * 0.45) * 0.5 + 0.5
			var a: float = sqrt(f) * pow(1.0 - fy, 0.7) * (0.35 + 0.75 * nv) * clampf(fy * 6.0 + 0.35, 0.0, 1.0)
			a = floorf(clampf(a * 0.9, 0.0, 1.0) * 6.0) / 6.0
			var c: Color = Color(0.1, 0.098, 0.115).lerp(Color(0.27, 0.26, 0.3), fy)   # 12-06 底黑地压到 0.88 后烟要比地面亮一档才读得出
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return ImageTexture.create_from_image(img)


## 铺满的国度每帧都盖同样那些格（docs/50 §54.20）：一片地块盖哪些格按 [心, 半径] / [起, 止, 半宽] 记着；
## 场上全是铺满的、和上一帧一样，就连拼好的格表一起接着用，只重画黑烟。渗出 / 淡出 / 往里收 / 往前铺的照旧现算
var _kd_memo := {}         # 地块 → [[格, 浓, 深]…]；第一次见到只记 0，第二次还在原地才留（跟着主人走的不留）
var _kd_sig: Array = []    # 留着的格表由哪几片拼成
var _kd_cells := {}
var _kd_n := 0             # 雾格数、校验和（_fog3_build 要不要重建看它们）
var _kd_s := 0
var _kd_smk: Array = []    # 会冒烟的格（_kd_smoke3）
## 有一片在铺、在散、在跟着主人走的时候：排在它前面、和上一帧一样的那几片，拼好的格表也接着用，只往上加后面的
## （先后不变：烟的次序跟着格的先后走；docs/50 §54.25）
var _kd_prev: Array = []   # 上一次拼的时候有哪几片
var _kd_head: Array = []   # 打头不变的这几片
var _kd_hc := {}           # 它们的格表
var _kd_hn: Array = [0, 0, []]   # 对应的 [雾格数, 校验和, 会冒烟的格]


func _kd_circle(cells: Dictionary, p: Vector2, r: float, age: float, fade: float) -> void:
	for iy in range(int(floorf((p.y - r) / KC_H)), int(floorf((p.y + r) / KC_H)) + 1):
		for ix in range(int(floorf((p.x - r) / KC_W)), int(floorf((p.x + r) / KC_W)) + 1):
			var c := Vector2((float(ix) + 0.5) * KC_W, (float(iy) + 0.5) * KC_H)
			var d: float = c.distance_to(p)
			if d >= r:
				continue
			var rev: float = clampf((age - (1.0 - d / r) * 0.25) / 0.4, 0.0, 1.0)   # 12-01：0.4 秒从地面渗出，边缘先出
			_kd_put(cells, Vector2i(ix, iy), rev * fade, d / r)


## 铺满的一片并进格表；key = [心, 半径] 或 [起, 止, 半宽]
func _kd_still(cells: Dictionary, key: Array) -> void:
	var m = _kd_memo.get(key)
	if m is Array:
		for q in m:
			_kd_put(cells, q[0], q[1], q[2])
		return
	if m == null:
		if _kd_memo.size() > 64:
			_kd_memo.clear()
		_kd_memo[key] = 0
	var own: Dictionary = cells if m == null else {}
	if key.size() == 2:
		_kd_circle(own, key[0], key[1], 9.0, 1.0)
	else:
		_kd_seg(own, key[0], key[1], key[2], 9.0, 1.0, -1.0)
	if m != null:
		var l: Array = []
		for c in own:
			l.append([c, own[c][0], own[c][1]])
			_kd_put(cells, c, own[c][0], own[c][1])
		_kd_memo[key] = l


## 从第 from 个格起，浓到一半以上的记数、记校验和、挑出会冒烟的
func _kd_tally(cells: Dictionary, from: int) -> void:
	var ks: Array = cells.keys()
	for i in range(from, ks.size()):
		var key: Vector2i = ks[i]
		if float(cells[key][0]) < 0.5:
			continue
		_kd_n += 1
		_kd_s += (key.x * 73856093) ^ (key.y * 19349663)
		var hs: int = absi(hash(key))
		if (hs >> 3) % 3 == 0:
			_kd_smk.append(_kd_smoke3(Vector2(float(key.x) * KC_W, float(key.y) * KC_H), hs))


func _kd_grid(cv, km, now: float) -> void:
	while not _wisp_step():
		pass
	if not km.gone.is_empty():
		km.gone = km.gone.filter(func(o): return now - float(o.t) < 0.8 and now >= float(o.t))
	# 先看这一帧有哪几片、是不是全都铺满了
	var own: Array = []
	var still: bool = km.gone.is_empty()
	for k in km.list:
		if k.kind == "nursery":
			continue
		var fade: float = 1.0
		if float(k.life) > 0.0:
			fade = clampf((float(k.born) + float(k.life) - now) / 0.6, 0.0, 1.0)
		if fade <= 0.0:
			continue
		var age: float = now - float(k.born)
		var seg: bool = k.has("b")
		if fade >= 1.0 and age > ((k.pos as Vector2).distance_to(k.b) / 900.0 + 0.36 if seg else 0.66):
			own.append([k.pos, k.b, float(k.r)] if seg else [k.pos, float(k.r)])
		else:
			own.append([k, age, fade])
			still = false
	var lks: Array = []
	for l in km.links:
		lks.append([l[0].pos, l[1].pos, float(l[2])])
	var fronts: Array = []
	for id in blade_list:   # 黑毯铺开中（毯头往前推）：同一套格沿路铺出
		for c in blade_list[id][0].get("cps", []):
			if float(c.front) > 0.0 and c.get("k") == null:
				fronts.append(c)
				still = false
	var sig: Array = own + [0] + lks if still else []
	var cells: Dictionary
	if still and sig == _kd_sig:
		cells = _kd_cells
	else:
		var m := 0
		while m < own.size() and m < _kd_prev.size() and not own[m][0] is Dictionary and not _kd_prev[m][0] is Dictionary and own[m] == _kd_prev[m]:
			m += 1
		_kd_prev = own
		if m < _kd_head.size():
			_kd_head = []
			_kd_hc = {}
			_kd_hn = [0, 0, []]
		_kd_n = _kd_hn[0]
		_kd_s = _kd_hn[1]
		if m > _kd_head.size():
			_kd_smk = _kd_hn[2]
			var had: int = _kd_hc.size()
			for i in range(_kd_head.size(), m):
				_kd_still(_kd_hc, own[i])
			_kd_tally(_kd_hc, had)
			_kd_head = own.slice(0, m)
			_kd_hn = [_kd_n, _kd_s, _kd_smk]
		cells = _kd_hc.duplicate()
		for i in range(m, own.size()):
			var q: Array = own[i]
			if not q[0] is Dictionary:
				_kd_still(cells, q)
			elif q[0].has("b"):
				_kd_seg(cells, q[0].pos, q[0].b, float(q[0].r), q[1], q[2], 900.0)
			else:
				_kd_circle(cells, q[0].pos, float(q[0].r), q[1], q[2])
		for o in km.gone:   # 散掉的国度：从边上往里收，0.8 秒收干
			var left: float = 1.0 - (now - float(o.t)) / 0.8
			if o.has("b"):
				_kd_seg(cells, o.pos, o.b, float(o.r) * left, 9.0, 1.0, -1.0)
				continue
			var r: float = float(o.r) * left
			for iy in range(int(floorf((o.pos.y - r) / KC_H)), int(floorf((o.pos.y + r) / KC_H)) + 1):
				for ix in range(int(floorf((o.pos.x - r) / KC_W)), int(floorf((o.pos.x + r) / KC_W)) + 1):
					var d: float = Vector2((float(ix) + 0.5) * KC_W, (float(iy) + 0.5) * KC_H).distance_to(o.pos)
					if d < r * (0.8 + 0.2 * float(absi(hash(Vector2i(ix, iy))) % 10) / 9.0):
						_kd_put(cells, Vector2i(ix, iy), 1.0, d / r)
		for q in lks:
			_kd_still(cells, q)
		for c in fronts:
			_kd_seg(cells, c.a, (c.a as Vector2) + (c.dir as Vector2) * float(c.front), float(c.hw), 9.0, 1.0, -1.0)
		_kd_sig = sig
		_kd_cells = cells
		_kd_smk = _kd_hn[2].duplicate()
		_kd_tally(cells, _kd_hc.size())   # 铺满的片每一格都不淡于一半，打头那些已经全算过；后面加的接着算
	if cells.is_empty():
		f3_idx.clear()
		f3_sig = -1
		return
	var sig3: int = _kd_s * 31 + _kd_n
	if sig3 != f3_sig and (now - f3_built >= 0.15 or now < f3_built):
		_fog3_build(cells, km)
		f3_sig = sig3
		f3_built = now
	_fog3_draw(cv, now, km)

func _f3_ss(a: float, b: float, x: float) -> float:
	var t: float = clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## 自己拼无缝噪声（四角错位加权混合；get_seamless_image 实测贴图接缝处有亮度跳变，铺开后每 128 像素一道竖缝）
func _f3_noise(seed: int, freq: float, w: int, h: int, sx: float, sy: float) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 3
	var out := PackedFloat32Array()
	out.resize(w * h)
	var lo := 9.0
	var hi := -9.0
	for y in h:
		for x in w:
			var u: float = float(x) / float(w)
			var v: float = float(y) / float(h)
			var fx: float = float(x) * sx
			var fy: float = float(y) * sy
			var ww: float = float(w) * sx
			var hh: float = float(h) * sy
			var val: float = n.get_noise_2d(fx, fy) * (1.0 - u) * (1.0 - v) + n.get_noise_2d(fx - ww, fy) * u * (1.0 - v) 				+ n.get_noise_2d(fx, fy - hh) * (1.0 - u) * v + n.get_noise_2d(fx - ww, fy - hh) * u * v
			out[y * w + x] = val
			lo = minf(lo, val)
			hi = maxf(hi, val)
	for k in out.size():
		out[k] = (out[k] - lo) / maxf(0.0001, hi - lo)
	return out


func _f3_frames(base: Image, dx: int, dy: int) -> Array:
	var w: int = base.get_width()
	var h: int = base.get_height()
	var arr: Array = []
	for f in FOG_FR:
		var sx: int = posmod(f * dx, w)
		var sy: int = posmod((f * dy) / 4, h)
		var im := Image.create(w, h, false, Image.FORMAT_RGBA8)
		im.blit_rect(base, Rect2i(sx, sy, w - sx, h - sy), Vector2i(0, 0))
		if sx > 0:
			im.blit_rect(base, Rect2i(0, sy, sx, h - sy), Vector2i(w - sx, 0))
		if sy > 0:
			im.blit_rect(base, Rect2i(sx, 0, w - sx, sy), Vector2i(0, h - sy))
		if sx > 0 and sy > 0:
			im.blit_rect(base, Rect2i(0, 0, sx, sy), Vector2i(w - sx, h - sy))
		arr.append(ImageTexture.create_from_image(im))
	return arr


func _fog3_bake() -> void:
	var w := 64
	var h := 48
	var nv: PackedFloat32Array = _f3_noise(7138, 0.04, w, h, 1.0, 1.0)
	var base := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var v: float = nv[y * w + x]
			var a: float = _f3_ss(0.3, 0.85, v)
			a = floorf(a * 5.0 + 0.5) / 5.0 * 0.5
			var c: Color = Color(0.2, 0.19, 0.24).lerp(Color(0.34, 0.33, 0.38), _f3_ss(0.55, 0.95, v))
			base.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	f3_far = _f3_frames(base, -1, 1)


func _fog3_build(cells: Dictionary, km) -> void:
	var cnt := {}
	var cut: bool = not km.cuts.is_empty()
	for key in cells:
		if float(cells[key][0]) < 0.5:
			continue
		if cut and km._in_cut(Vector2((float(key.x) + 0.5) * KC_W, (float(key.y) + 0.5) * KC_H)):
			continue
		var ck := Vector2i(floori(float(key.x) * 0.5), floori(float(key.y) * 0.5))
		cnt[ck] = int(cnt.get(ck, 0)) + 1
	var on := {}
	var cs := Vector2.ZERO
	for ck in cnt:
		if int(cnt[ck]) >= 2:
			on[ck] = true
			cs += Vector2(ck)
	if on.is_empty():
		f3_idx.clear()
		return
	f3_cen = (cs / float(on.size()) + Vector2(0.5, 0.5)) * Vector2(F3_CW, F3_CH)
	# 粗格放进一张平铺的表（外面多留 3 格），邻居按下标找；ord = 各格排进来的先后，网格照这个次序出（docs/50 §54.20）
	var mn := Vector2i(1 << 30, 1 << 30)
	var mx := Vector2i(-(1 << 30), -(1 << 30))
	for ck in on:
		mn = mn.min(ck)
		mx = mx.max(ck)
	mn -= Vector2i(3, 3)
	var gw: int = mx.x - mn.x + 4
	var gn: int = gw * (mx.y - mn.y + 4)
	var og := PackedByteArray()
	og.resize(gn)
	var dep := PackedInt32Array()   # 深度；-2 = 没有
	dep.resize(gn)
	dep.fill(-2)
	var onl := PackedInt32Array()
	for ck in on:
		var gi: int = (ck.y - mn.y) * gw + ck.x - mn.x
		og[gi] = 1
		onl.append(gi)
	var n8 := PackedInt32Array([1, -1, gw, -gw, 1 + gw, -1 + gw, 1 - gw, -1 - gw])   # 前四个是上下左右
	var ord := PackedInt32Array()
	var fr := PackedInt32Array()
	for gi in onl:
		if og[gi + 1] == 0 or og[gi - 1] == 0 or og[gi + gw] == 0 or og[gi - gw] == 0:
			dep[gi] = 1
			fr.append(gi)
	ord.append_array(fr)
	var dd := 1
	while not fr.is_empty() and dd < F3_DMAX:
		var nx := PackedInt32Array()
		for gi in fr:
			for k in 4:
				var c2: int = gi + n8[k]
				if og[c2] == 1 and dep[c2] == -2:
					dep[c2] = dd + 1
					nx.append(c2)
		fr = nx
		ord.append_array(fr)
		dd += 1
	var ring := PackedInt32Array()
	for gi in onl:
		if dep[gi] == -2:
			dep[gi] = F3_DMAX
			ord.append(gi)
		elif dep[gi] == 1:
			for d in n8:
				var c2: int = gi + d
				if og[c2] == 0 and dep[c2] == -2:
					dep[c2] = 0
					ring.append(c2)
					ord.append(c2)
	for gi in ring:
		for d in n8:
			if dep[gi + d] == -2:
				dep[gi + d] = -1
				ord.append(gi + d)
	if f3_tab.is_empty():
		_f3_tables()
	var tg: PackedColorArray = f3_tab[0]
	var tm: PackedColorArray = f3_tab[1]
	var ta: PackedColorArray = f3_tab[2]
	var nq: int = ord.size()
	f3_pts.resize(nq * 4)
	f3_cg.resize(nq * 4)
	f3_cm.resize(nq * 4)
	f4_ca.resize(nq * 4)
	f3_uv1.clear()
	f3_uv2.clear()
	while f3_ix.size() < nq * 6:
		var v0: int = f3_ix.size() / 6 * 4
		f3_ix.append_array(PackedInt32Array([v0, v0 + 1, v0 + 2, v0, v0 + 2, v0 + 3]))
	f3_idx = f3_ix.slice(0, nq * 6)
	f4_gv.resize(gn)
	f4_gv.fill(-1)
	f4_g0 = mn
	f4_gw = gw
	f4_touch.clear()
	var vi := 0
	for gi in ord:
		var qx: int = gi % gw + mn.x
		var qy: int = gi / gw + mn.y
		var x0: float = float(qx) * F3_CW
		var y0: float = float(qy) * F3_CH
		f3_pts[vi] = Vector2(x0, y0)
		f3_pts[vi + 1] = Vector2(x0 + F3_CW, y0)
		f3_pts[vi + 2] = Vector2(x0 + F3_CW, y0 + F3_CH)
		f3_pts[vi + 3] = Vector2(x0, y0 + F3_CH)
		# 四角各取四邻深度之和（-8…16）查表：平均 → 透明度
		var up: int = dep[gi] + dep[gi - gw] + 8
		var dn: int = dep[gi] + dep[gi + gw] + 8
		var lf: int = dep[gi - 1]
		var rt: int = dep[gi + 1]
		var c0: int = up + lf + dep[gi - gw - 1]
		var c1: int = up + rt + dep[gi - gw + 1]
		var c2: int = dn + rt + dep[gi + gw + 1]
		var c3: int = dn + lf + dep[gi + gw - 1]
		f3_cg[vi] = tg[c0]
		f3_cg[vi + 1] = tg[c1]
		f3_cg[vi + 2] = tg[c2]
		f3_cg[vi + 3] = tg[c3]
		f3_cm[vi] = tm[c0]
		f3_cm[vi + 1] = tm[c1]
		f3_cm[vi + 2] = tm[c2]
		f3_cm[vi + 3] = tm[c3]
		f4_ca[vi] = ta[c0]
		f4_ca[vi + 1] = ta[c1]
		f4_ca[vi + 2] = ta[c2]
		f4_ca[vi + 3] = ta[c3]
		f3_uv1.append_array(f3_tab[3][posmod(qy, 2) * 2 + posmod(qx, 2)])
		f3_uv2.append_array(f3_tab[4][posmod(qy, 4) * 4 + posmod(qx, 4)])
		f4_gv[gi] = vi
		vi += 4
	f4_base = f4_ca.duplicate()


var f3_ix := PackedInt32Array()    # 三角形下标：只跟格数有关，越用越长
var f3_tab: Array = []             # [贴地暗层色, 远雾色, 空中雾色（下标 = 四邻深度之和 + 8）, 贴图坐标 2×2, 贴图坐标 4×4]


func _f3_tables() -> void:
	var tg := PackedColorArray()
	var tm := PackedColorArray()
	var ta := PackedColorArray()
	for i in 25:
		var dc: float = float(i - 8) * 0.25
		tg.append(Color(KD_INK.r, KD_INK.g, KD_INK.b, F4_GROUND * _f3_ss(-0.6, 3.2, dc)))
		tm.append(Color(1, 1, 1, _f3_ss(-1.4, 2.2, dc)))
		ta.append(Color(1, 1, 1, _f3_ss(-1.2, 1.8, dc)))
	f3_tab = [tg, tm, ta]
	for n in [2, 4]:
		var st: float = 1.0 / float(n)
		var l: Array = []
		for y in n:
			for x in n:
				var a: float = float(x) * st
				var b: float = float(y) * st
				l.append(PackedVector2Array([Vector2(a, b), Vector2(a + st, b), Vector2(a + st, b + st), Vector2(a, b + st)]))
		f3_tab.append(l)


func _fog3_draw(cv, now: float, km) -> void:
	f3_frame = Engine.get_process_frames()
	if f3_idx.is_empty():
		return
	if f3_far.is_empty():
		_fog3_bake()
	var ci: RID = cv.get_canvas_item()
	RenderingServer.canvas_item_add_triangle_array(ci, f3_idx, f3_pts, f3_cg)   # 贴地暗层（实色）
	var fr2: int = int(floorf(maxf(now, 0.0) * 1.5)) % FOG_FR
	RenderingServer.canvas_item_add_triangle_array(ci, f3_idx, f3_pts, f3_cm, f3_uv2, PackedInt32Array(), PackedFloat32Array(), (f3_far[fr2] as Texture2D).get_rid())   # 远雾团
	var vr: Rect2 = Rect2(g.cam.position - get_viewport_half() - Vector2(80, 120), get_viewport_half() * 2.0 + Vector2(160, 200))
	var cut: bool = not km.cuts.is_empty()
	for q in _kd_smk:   # 冒烟：烟柱边升边摆
		var o: Vector2 = q[0]
		if not vr.has_point(o) or (cut and km._in_cut(o + Vector2(KC_W, KC_H) * 0.5)):   # 投刃切开的口子：不冒烟
			continue
		var ph: float = fmod(now * 0.18 + q[5], 1.0)
		var sh: float = 0.22 * sin(now * 0.55 + q[6]) + 0.08 * sin(now * 1.3 + q[7])
		cv.draw_set_transform_matrix(Transform2D(Vector2(q[8], 0.0), Vector2(sh, 1.0), (Vector2(q[3], q[4] - ph * 6.0) / PX).floor() * PX))
		cv.draw_texture_rect(q[1], q[2], false, Color(1, 1, 1, 0.7 * (0.5 + 0.5 * sin(ph * PI))))
	cv.draw_set_transform_matrix(Transform2D.IDENTITY)


## 一格黑烟里不随时间变的部分：[格左上角, 贴图, 矩形, 根部 x, 根部 y, 相位, 摆动相位 1, 摆动相位 2, 左右翻]
func _kd_smoke3(o: Vector2, hs: int) -> Array:
	var hj: int = (hs >> 6) & 1023
	var hm: float = 0.85 + 1.55 * float(hj % 23) / 22.0
	var sz := Vector2(46.0 * (0.85 + 0.35 * float(hj % 5) / 4.0), 48.0 * hm)
	return [o, soft_wisp[hj % 4], Rect2(Vector2(-sz.x * 0.5, -sz.y), sz), o.x + KC_W * 0.5 + float(hj % 11) - 5.0, o.y + KC_H - 3.0,
		float(hj) / 1023.0, float(hj) * 0.7, float(hj), -1.0 if hj % 3 == 0 else 1.0]


## 空中层（雾罩在单位身上）
const F4_HOLE_R := 105.0

const F4_EHOLE_R := 56.0

var f4_ca := PackedColorArray()

var f4_base := PackedColorArray()

var f4_gv := PackedInt32Array()   # 粗格平铺表 → 首个顶点下标，-1 = 没有
var f4_g0 := Vector2i.ZERO
var f4_gw := 1

var f4_touch := PackedInt32Array()

var f4_tex: Array = [[], [], []]


func _fog4_bake() -> void:
	while not _fog4_step():
		pass


## 一步烘一层；三层都有了返回 true
func _fog4_step() -> bool:
	var specs: Array = [[7601, 0.045, 1.0, 1.0, 0.24, 0.8, 0.4, 1, 0], [7655, 0.06, 1.0, 1.0, 0.3, 0.85, 0.34, -1, -2], [7701, 0.05, 0.4, 1.4, 0.55, 0.9, 0.32, 1, 0]]
	for li in 3:
		if not f4_tex[li].is_empty():
			continue
		var sp: Array = specs[li]
		var w := 64
		var h := 48
		var nv: PackedFloat32Array = _f3_noise(int(sp[0]), float(sp[1]), w, h, float(sp[2]), float(sp[3]))
		var base := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var v: float = nv[y * w + x]
				var a: float = _f3_ss(float(sp[4]), float(sp[5]), v)
				a = floorf(a * 5.0 + 0.5) / 5.0 * float(sp[6])
				var c: Color = Color(0.13, 0.13, 0.15).lerp(Color(0.3, 0.3, 0.32), _f3_ss(0.55, 0.95, v)) if li < 2 else Color(0.28, 0.28, 0.3).lerp(Color(0.42, 0.42, 0.44), _f3_ss(0.7, 0.95, v))
				base.set_pixel(x, y, Color(c.r, c.g, c.b, a))
		f4_tex[li] = _f3_frames(base, int(sp[7]), int(sp[8]))
		return li == 2
	return true


func _fog4_holes(w) -> void:
	for vi in f4_touch:
		f4_ca[vi] = f4_base[vi]
	f4_touch.clear()
	var cs: Array = []
	var ld = g.squad.leader() if g.squad != null else null
	if ld != null and ld.pos != Vector2.INF:
		cs.append([ld.pos + Vector2(0, -14), F4_HOLE_R, 0.12])
	var ne := 0
	for e in (w._vis_ent if w._vis_on else g.enemies):
		if ne >= 6:
			break
		if e.boss or e.elite:
			cs.append([e.pos + Vector2(0, -e.r), F4_EHOLE_R * (1.4 if e.boss else 1.0), 0.55])
			ne += 1
	for c in cs:
		var p: Vector2 = c[0]
		var r: float = c[1]
		var k0: Vector2i = (Vector2i(floori((p.x - r) / F3_CW) - 1, floori((p.y - r) / F3_CH) - 1) - f4_g0).max(Vector2i.ZERO)
		var k1: Vector2i = (Vector2i(floori((p.x + r) / F3_CW), floori((p.y + r) / F3_CH)) - f4_g0).min(Vector2i(f4_gw - 1, f4_gv.size() / f4_gw - 1))
		for qy in range(k0.y, k1.y + 1):
			for qx in range(k0.x, k1.x + 1):
				var vi: int = f4_gv[qy * f4_gw + qx]
				if vi < 0:
					continue
				for vk in range(vi, vi + 4):
					var d: float = f3_pts[vk].distance_to(p)
					if d >= r:
						continue
					var col: Color = f4_ca[vk]
					col.a *= lerpf(float(c[2]), 1.0, _f3_ss(r * 0.3, r, d))
					f4_ca[vk] = col
					f4_touch.append(vk)

## C4 国度标记（12-06 用户：站在国度里受影响时身上要有标志；协调人退回第一版「墨团堆在身上像脏斑、看不出是圈」后改）：
## 受影响的队员（队长 + 出击队友，判定同 mech_kingdom._tick_aspd：inside(位置)）脚下一个清楚的扁椭圆烟环（地面透视 ×0.72）：
##   环体 = 19 团墨烟连成连续轮廓，只留 2 个缺口（一大一小），慢转；环内沿一道暗红线（同 HUD「国度」条 / 利刃暗红系）+ 暗红晕，黑雾里靠它跳出来；
##   环后半段压在身体前的部分自动淡到 0.3（不糊身体）。+ 2 缕细黑烟绕身体往上盘旋飘散（最高 30 像素，不到脸 / 头顶血条）。
## 进入 0.15 秒内浮现，离开后保持 0.15 秒再 0.4 秒淡出（边缘进进出出不闪）。画在空中雾之后 → 队长空洞里看得清。
## 性能：环按 64 个旋转角度预烘进一张图集（首次用到时烘），每人每帧 1 个环四边形 + 10 个烟团四边形，全队合成一次 canvas_item_add_triangle_array。
const MK_HOLD := 0.15

const MK_RW := 80

const MK_RH := 60

const MK_FR := 64

const MK_RX := 30.0

const MK_RY := 21.6           # 30 × 0.72 地面透视

const MK_NP := 22             # 环上 22 个位置，缺 3 个（0、1 连缺 + 对面 11）

const MK_RED := Color(0.62, 0.12, 0.14)   # 同 status_items 的 HUD 暗红

const MK_SPIN := 0.45         # 弧度 / 秒

var f4_mk := {}

var mk_tex: Texture2D = null

var mk_pts := PackedVector2Array()

var mk_cols := PackedColorArray()

var mk_uvs := PackedVector2Array()

var mk_idx := PackedInt32Array()


## 标记用墨团（sz 像素见方）：实心墨芯 + 一圈暗灰外沿（0.2）、噪声边、4 档透明度；lv = 整体透明度倍数
func _mk_puff_img(seed: int, sz: int, lv: float) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.22 * 16.0 / float(sz)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = float(sz) * 0.5
	for y in sz:
		for x in sz:
			var d: float = Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
			var v: float = 1.0 - d + n.get_noise_2d(float(x) * 16.0 / float(sz), float(y) * 16.0 / float(sz)) * 0.3
			if v <= 0.08:
				continue
			var a: float = floorf(clampf(v * 2.2, 0.0, 1.0) * 4.0) / 4.0 * 0.94 * lv
			var col: Color = Color(0.02, 0.02, 0.025) if v > 0.36 else Color(0.2, 0.2, 0.22)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return img


## 环在第 i 个位置是不是缺口（大缺口 0–1、小缺口 11）；按「环上位置」算，红线与墨团同一缺口
func _mk_gap(u: float) -> bool:
	var q: float = fposmod(u, float(MK_NP))
	return q < 1.55 or q > float(MK_NP) - 0.45 or absf(q - 11.0) < 0.42


## 透明度档：前半 1、后半 0.7、后半且横向落在身体宽度内 0.3（不糊身体）
func _mk_lv(x: float, y: float) -> int:
	if y >= 0.0:
		return 0
	return 2 if absf(x) < 14.0 else 1


var _mk_job: Array = []   # 烘到一半：[墨团, 图集, 下一个角度]


func _mk_bake() -> void:
	while not _mk_step():
		pass


## 一步先出墨团、再每步烘 8 个角度；整张好了返回 true
func _mk_step() -> bool:
	if mk_tex != null:
		return true
	var lvs: Array = [1.0, 0.7, 0.3]
	if _mk_job.is_empty():
		var pl: Array = []
		for i in 4:
			var row: Array = []
			for l in lvs:
				row.append(_mk_puff_img(4101 + i * 23, 12, float(l)))
			pl.append(row)
		_mk_job = [pl, Image.create(MK_RW * 8, MK_RH * 8 + 16, false, Image.FORMAT_RGBA8), 0]
		return false
	var puffs: Array = _mk_job[0]
	var img: Image = _mk_job[1]
	var f0: int = _mk_job[2]
	var glow := Color(0.4, 0.05, 0.07)
	var nst := 120
	for f in range(f0, mini(f0 + 8, MK_FR)):
		var rot: float = float(f) / float(MK_FR) * TAU
		var cx: float = float((f % 8) * MK_RW) + float(MK_RW) * 0.5
		var cy: float = float((f / 8) * MK_RH) + float(MK_RH) * 0.5
		var rr: float = MK_RX - 7.0
		var ry2: float = MK_RY - 7.0 * 0.72
		# 1 暗红晕（覆盖写，不累加；随后墨团压掉外半 → 读起来是环的内沿在发暗红）
		for k in nst:
			var u: float = float(k) / float(nst) * float(MK_NP)
			if _mk_gap(u):
				continue
			var ang: float = u / float(MK_NP) * TAU + rot
			var x: float = cos(ang) * rr
			var y: float = sin(ang) * ry2
			var l: int = _mk_lv(x, y)
			img.fill_rect(Rect2i(roundi(cx + x) - 2, roundi(cy + y) - 2, 4, 4), Color(glow.r, glow.g, glow.b, 0.42 * float(lvs[l])))
		# 2 墨团环（后面的先画）
		var order: Array = []
		for i in MK_NP:
			if _mk_gap(float(i)):
				continue
			var ang2: float = float(i) / float(MK_NP) * TAU + rot
			order.append([sin(ang2), ang2, i])
		order.sort_custom(func(p1, p2): return float(p1[0]) < float(p2[0]))
		for it in order:
			var x2: float = cos(float(it[1])) * MK_RX
			var y2: float = sin(float(it[1])) * MK_RY
			img.blend_rect(puffs[int(it[2]) % 4][_mk_lv(x2, y2)], Rect2i(0, 0, 12, 12), Vector2i(roundi(cx + x2) - 6, roundi(cy + y2) - 6))
		# 3 暗红内沿实线（2 像素）
		for k in nst:
			var u3: float = float(k) / float(nst) * float(MK_NP)
			if _mk_gap(u3):
				continue
			var ang3: float = u3 / float(MK_NP) * TAU + rot
			var x3: float = cos(ang3) * (rr + 1.0)
			var y3: float = sin(ang3) * (ry2 + 0.72)
			var l3: int = _mk_lv(x3, y3)
			img.fill_rect(Rect2i(roundi(cx + x3) - 1, roundi(cy + y3) - 1, 2, 2), Color(MK_RED.r, MK_RED.g, MK_RED.b, float(lvs[l3])))
	_mk_job[2] = f0 + 8
	if f0 + 8 < MK_FR:
		return false
	# 烟缕用的小墨团：底行 4 个 16×16
	for i in 4:
		img.blit_rect(_mk_puff_img(4301 + i * 31, 16, 1.0), Rect2i(0, 0, 16, 16), Vector2i(i * 16, MK_RH * 8))
	mk_tex = ImageTexture.create_from_image(img)
	_mk_job.clear()
	return true


func _mk_tick(km) -> void:
	var dt: float = g.get_process_delta_time()
	for o in g.squad.ops:
		var p: Vector2 = g.ppos if o.is_leader or o.pos == Vector2.INF else o.pos
		var id: String = str(o.id)
		var st: Array = f4_mk.get(id, [0.0, 0.0])
		var deployed: bool = o.is_leader or o.pos != Vector2.INF
		if deployed and km != null and km.inside(p):
			st[1] = MK_HOLD
		else:
			st[1] = float(st[1]) - dt
		var want: float = 1.0 if float(st[1]) > 0.0 else 0.0
		st[0] = move_toward(float(st[0]), want, dt / (0.15 if want > 0.5 else 0.4))
		f4_mk[id] = st


func _mk_quad(n: int, r: Rect2, uv: Rect2, col: Color) -> int:
	var vi: int = n * 4
	mk_pts[vi] = r.position
	mk_pts[vi + 1] = Vector2(r.end.x, r.position.y)
	mk_pts[vi + 2] = r.end
	mk_pts[vi + 3] = Vector2(r.position.x, r.end.y)
	mk_uvs[vi] = uv.position
	mk_uvs[vi + 1] = Vector2(uv.end.x, uv.position.y)
	mk_uvs[vi + 2] = uv.end
	mk_uvs[vi + 3] = Vector2(uv.position.x, uv.end.y)
	mk_cols[vi] = col
	mk_cols[vi + 1] = col
	mk_cols[vi + 2] = col
	mk_cols[vi + 3] = col
	var ii: int = n * 6
	mk_idx[ii] = vi
	mk_idx[ii + 1] = vi + 1
	mk_idx[ii + 2] = vi + 2
	mk_idx[ii + 3] = vi
	mk_idx[ii + 4] = vi + 2
	mk_idx[ii + 5] = vi + 3
	return n + 1


## 全队标记合成一次提交：每人 1 个环（图集里按旋转角度取帧）+ 2 缕 × 5 团烟
func _mk_draw_all(now: float) -> void:
	var list: Array = []
	for o in g.squad.ops:
		var st = f4_mk.get(str(o.id))
		if st == null or float(st[0]) <= 0.01:
			continue
		var p: Vector2 = g.ppos if o.is_leader or o.pos == Vector2.INF else o.pos
		list.append([p, float(st[0]), absi(hash(str(o.id)))])
	if list.is_empty():
		return
	if mk_tex == null:
		_mk_bake()   # 第一次有人站进国度时才烘
	var nq: int = list.size() * 11
	mk_pts.resize(nq * 4)
	mk_cols.resize(nq * 4)
	mk_uvs.resize(nq * 4)
	mk_idx.resize(nq * 6)
	var aw: float = float(MK_RW * 8)
	var ah: float = float(MK_RH * 8 + 16)
	var n := 0
	for it in list:
		var p: Vector2 = it[0]
		var a: float = it[1]
		var seed: int = it[2]
		var f: int = (int(floorf(now * MK_SPIN / TAU * float(MK_FR))) + seed) % MK_FR
		var r := Rect2((p + Vector2(-MK_RW * 0.5, -MK_RH * 0.5 + 1.0)).round(), Vector2(MK_RW, MK_RH))
		var uv := Rect2(float((f % 8) * MK_RW) / aw, float((f / 8) * MK_RH) / ah, float(MK_RW) / aw, float(MK_RH) / ah)
		n = _mk_quad(n, r, uv, Color(1, 1, 1, a))
		for k in 2:
			for j in 5:
				var u: float = fmod(now / 2.2 + float(k) * 0.5 + float(seed % 7) * 0.13 - float(j) * 0.03 + 10.0, 1.0)
				var ang: float = float(k) * PI + u * TAU * 1.05 + now * 0.7
				var rad: float = 21.0 * (1.0 - 0.15 * u)
				var sv: float = sin(ang)
				var c: Vector2 = p + Vector2(cos(ang) * rad, sv * rad * 0.4 - 3.0 - u * 30.0)
				var s2: float = (9.0 - float(j)) * (1.0 - 0.45 * u) + 2.0
				var al: float = a * 0.8 * (1.0 - u) * (1.0 - float(j) * 0.15) * clampf(u * 8.0, 0.0, 1.0) * (1.0 if sv > 0.0 else 0.35)
				var pi2: int = (k * 2 + j) % 4
				n = _mk_quad(n, Rect2((c - Vector2(s2, s2) * 0.5).round(), Vector2(s2, s2)), Rect2(float(pi2 * 16) / aw, float(MK_RH * 8) / ah, 16.0 / aw, 16.0 / ah), Color(1, 1, 1, al))
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), mk_idx, mk_pts, mk_cols, mk_uvs, PackedInt32Array(), PackedFloat32Array(), mk_tex.get_rid())


func status_items() -> Array:
	var out: Array = []
	var en = g.combat.slows.get("entangle")   # 古老藤蔓缠腿减速（vine.gd ROOT_T 1.2 秒；原来走 g.root_t，状态签写「束缚 · 冲刺挣脱」）
	if en != null:
		out.append(["缠绕 · 冲刺挣脱", Color(0.86, 0.66, 0.42), clampf(float(en[0]) / 1.2, 0.0, 1.0)])
	var ld = g.squad.leader() if g.squad != null else null
	if ld != null and float(f4_mk.get(str(ld.id), [0.0])[0]) >= 0.5:
		out.append(["国度 · 攻速 −50%", MK_RED, -1.0])
	return out if not out.is_empty() else _NO_SORT


## 第一次画到才烘的贴图提前一步一步烘好（docs/50 §54.19）：run/click_warm.gd 开局后每帧叫一次，都好了返回 true。一步 1–4 毫秒，不碰随机数和对局状态
var _warm_l: Array = []
var _warm_on := false


func warm_step() -> bool:
	if not _warm_on:
		_warm_on = true
		_warm_l = [_wisp_step, _fog3_step, _fog4_step, _mk_step, _blob_step]   # 只放方法，不放匿名函数：匿名函数会抓着自己，中途退出就放不掉
	if not _warm_l.is_empty() and _warm_l[0].call():
		_warm_l.pop_front()
	return _warm_l.is_empty()


func _wisp_step() -> bool:
	if soft_wisp.size() < 4:
		soft_wisp.append(_soft_wisp_bake(2501 + soft_wisp.size() * 29, soft_wisp.size()))
	return soft_wisp.size() >= 4


func _fog3_step() -> bool:
	if f3_far.is_empty():
		_fog3_bake()
	return true


## 小贴图一步一张：墨团底图四张、犁沟团、刑道团、照地冷光、像素光
func _blob_step() -> bool:
	for j in 4:
		if not _ink_memo.has(3301 + j * 17):
			_ink_blob_img(3301 + j * 17)
			return false
	if furrow_blob.is_empty():
		_furrow_blob(0)
		return false
	if blood_blob.is_empty():
		_blood_blob(0)
		return false
	if ice_band == null:
		_fin_tex()
		return false
	_glow_tex()
	_glow_px_tex()
	return true


## 某种 Boss 登场前 10 秒要备的（run/boss_ready.gd）：一样一样叫到返回 true 为止
func warm_boss(type: String) -> Array:
	if OWN.get(type) != "blade":
		return []
	return [_shade_step, _slash_ink_step.bind("slash_r70"), _slash_ink_step.bind("slash_r180"), _slash_ink_step.bind("slash_r300")]


func draw_air(w) -> void:
	_draw_air_fog(w)   # 先雾后标记：标记压在雾上
	_mk_tick(g.mech("kingdom"))
	_mk_draw_all(maxf(g.t, 0.0))
	_twin_canon(w, g.t, true)
	_will_canon(w, g.t, 2)
	_cres_canon(w, g.t, 2)
	_lead_canon(w, g.t, 2)
	_vine_canon(w, g.t, 2)
	_sham_canon(w, g.t, 2)
	_bld_canon(w, g.t, 2)


func _draw_air_fog(w) -> void:
	if f3_idx.is_empty() or f3_frame != Engine.get_process_frames() or f4_base.size() != f4_ca.size():
		return
	if f4_tex[2].is_empty():
		_fog4_bake()
	_fog4_holes(w)
	var cv = g.wcv
	var ci: RID = cv.get_canvas_item()
	var e := PackedInt32Array()
	var ef := PackedFloat32Array()
	var t: float = maxf(g.t, 0.0)
	RenderingServer.canvas_item_add_triangle_array(ci, f3_idx, f3_pts, f4_ca, f3_uv2, e, ef, (f4_tex[0][int(floorf(t * 1.5)) % FOG_FR] as Texture2D).get_rid())   # 空中雾 A
	RenderingServer.canvas_item_add_triangle_array(ci, f3_idx, f3_pts, f4_ca, f3_uv1, e, ef, (f4_tex[1][int(floorf(t * 2.5)) % FOG_FR] as Texture2D).get_rid())   # 空中雾 B
	var par: Vector2 = ((f3_cen - g.cam.position) * 0.06).clamp(Vector2(-16, -16), Vector2(16, 16)).round()
	cv.draw_set_transform(par)
	RenderingServer.canvas_item_add_triangle_array(ci, f3_idx, f3_pts, f4_ca, f3_uv1, e, ef, (f4_tex[2][int(floorf(t * 6.0)) % FOG_FR] as Texture2D).get_rid())   # 高处雾缕
	cv.draw_set_transform_matrix(Transform2D.IDENTITY)


func get_viewport_half() -> Vector2:
	return g.get_viewport_rect().size * 0.5 / g.cam.zoom


func _band_tex(cv, tx: Texture2D, a: Vector2, b: Vector2, hw: float, al: float) -> void:
	var L: float = a.distance_to(b)
	if L < 2.0:
		return
	cv.draw_set_transform(a, (b - a).angle(), Vector2.ONE)
	var H: float = hw * 2.6
	var x := 0.0
	while x < L:
		var ln: float = minf(256.0, L - x)
		cv.draw_texture_rect_region(tx, Rect2(x, -H * 0.5, ln, H), Rect2(0, 0, 128.0 * ln / 256.0, 32), Color(1, 1, 1, al))
		x += 256.0
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## ==== 结局 Boss 招牌招（用户 11-25 定方向，docs/401 §14）

## 意志【风雪环】：弹排好的 0.9 秒里，脚下一枚雪花印六臂长出（冰晶菱块 + 侧枝，冰白 + 暗紫边），到点迸散成冰屑
func _draw_flake(w, c: Vector2, age: float, hold: float) -> void:
	var grow: float = clampf(age / (hold * 0.6), 0.0, 1.0)
	grow = 1.0 - (1.0 - grow) * (1.0 - grow)
	var fade: float = clampf((1.4 - age) / 0.45, 0.0, 1.0)
	if age >= hold and age - 1.0 / 30.0 < hold:
		for k in 6:
			sparks(c + Vector2.from_angle(TAU * k / 6.0) * 60.0, TAU * k / 6.0, 0.5, 4, 220.0, [WILLC[3], WILLC[2], WILLC[1], WILLC[0]], true, 0.35)
	var L: float = 140.0 * grow   # 臂要伸出意志本体（本体约 70 宽）才看得见
	for k in 6:
		var a: float = TAU * float(k) / 6.0 + PI / 6.0
		var d := Vector2(cos(a), sin(a) * 0.62)
		var nv := Vector2(-d.y, d.x).normalized()
		var x := 10.0
		var i := 0
		while x < L:
			var q: Vector2 = c + d * x
			var s: float = (7.0 - x / 22.0) * fade
			if s > 1.0:
				var dia := PackedVector2Array([q + d * (s + 2.0), q + nv * (s * 0.6 + 2.0), q - d * (s + 2.0), q - nv * (s * 0.6 + 2.0)])
				w.tb_poly(dia, WILLC[0])
				w.tb_poly(PackedVector2Array([q + d * s, q + nv * s * 0.6, q - d * s, q - nv * s * 0.6]), WILLC[2])
				w.tb_poly(PackedVector2Array([q + d * s, q + nv * s * 0.6, q]), WILLC[3])
				if i % 2 == 1 and x > 24.0:
					for sg in [-1.0, 1.0]:
						var br: Vector2 = (d * 0.5 + nv * sg * 0.85).normalized()
						var bl: float = 14.0 * fade * grow
						w.tb_line(_snap(q), _snap(q + br * bl), WILLC[0], 4.0)
						w.tb_line(_snap(q), _snap(q + br * bl), WILLC[2], 2.0)
			x += 14.0
			i += 1


## 哈兰【鞭扫 / 鞭影】：鞭从手里甩出扫过扇形（0.16 秒），鞭身各段按离手远近滞后 → 弯出挥鞭弧；身后留两道变暗的残影，
## 扫到头鞭梢炸响（火星 + 沙尘），再往回收；粗 7 → 2 像素，暗红 + 亮脊 + 暗描边
func _whip_pts(hand: Vector2, a0: float, a1: float, age: float, L: float) -> PackedVector2Array:
	var pts := PackedVector2Array([hand])
	var gnd: bool = canon.on()   # 照原作那版：上下不压扁、梢上落到地面，正好扫在判定的外弧上
	var n := 16
	var q: Vector2 = hand
	for i in range(1, n + 1):
		var tt: float = age - float(i) * 0.011
		var u: float = clampf(tt / 0.16, 0.0, 1.0)
		u = 1.0 - pow(1.0 - u, 2.2)
		var over: float = 0.18 * sin(clampf((tt - 0.16) / 0.2, 0.0, 1.0) * PI) if tt > 0.16 else 0.0
		var a: float = lerpf(a0, a1, u) + over * signf(a1 - a0)
		q += Vector2(cos(a), sin(a) * (1.0 if gnd else 0.8)) * (L / float(n)) + Vector2(0, 26.0 / float(n) if gnd else 0.0)
		pts.append(q)
	return pts


func _draw_whip_line(w, pts: PackedVector2Array, k: float, cols: Array) -> void:
	var n: int = pts.size() - 1
	for i in n:
		var f: float = float(i) / float(n)
		var wd: float = lerpf(24.0, 7.0, f) * k
		if wd < 1.0:
			continue
		w.tb_line(_snap(pts[i]), _snap(pts[i + 1]), cols[0], wd + 4.0)
	for i in n:
		var f2: float = float(i) / float(n)
		var wd2: float = lerpf(24.0, 7.0, f2) * k
		if wd2 < 1.0:
			continue
		w.tb_line(_snap(pts[i]), _snap(pts[i + 1]), cols[1], wd2)
		if wd2 >= 5.0:
			w.tb_line(_snap(pts[i] + Vector2(0, -wd2 * 0.22)), _snap(pts[i + 1] + Vector2(0, -wd2 * 0.22)), cols[2], maxf(2.0, wd2 * 0.3))


## 刀节鞭（docs/448 §10.7）：鞭身换成哈兰手里那两把刀的样子，一节节钢灰刀刃串在暗红的绳上，梢上是黑弯钩。旋钮 boss/khan_whip，缺省 0 = 上面那根红带子。
## 只换画面：轨迹、判定、时长和鞭梢的爆星都不动；挥扫的拖影一直铺到鞭身，不再叠两条红带子残影。贴图 fx/twin/whip.png 由 tools/sami_whip_gen.py 烘焙：列 = 朝向，行 = 刀节从粗到细，最后一行弯钩
const WB_CELL := 36      # 一格见方（美术像素），原点在正中
const WB_DIRS := 32
const WB_SIZES := 6
const WB_LENS := [40.0, 36.0, 32.0, 28.0, 25.0, 22.0]   # 每档刀节多长（px），靠手的 → 靠梢的：取鞭子上这一段的两头定位置和朝向
const WB_LEN := 24.0     # 鞭梢的弯钩多长（px）
const WB_CUTS := [[15.5, 0.42, 1.0, 2], [14.0, 0.7, 0.8, 1], [13.9, 0.16, 0.62, 3], [11.7, 0.2, 0.9, 2], [10.2, 0.55, 0.6, 1], [7.7, 0.14, 0.72, 2], [6.3, 0.34, 0.42, 1]]   # 挥扫的刀光：[在鞭子第几节（共 16 节）, 半宽几节, 尾巴多长（几成）, KHAN 第几色]
var wb_tx: Texture2D


func _wb_on() -> bool:
	if Bal.v("boss/khan_whip", 0.0) <= 0.0:
		return false
	if wb_tx == null:
		wb_tx = load(FX_DIR + "twin/whip.png")
	return wb_tx != null


## 沿鞭子 pts（根 → 梢）从梢往根一节节摆，里面一节压住外面一节的绳头。gap = 节距是节长的几倍：梢上按它的 1.6 倍拉开，靠手的几乎合着。
## L = 整条鞭子伸直多长（定每节多粗）
func _draw_blades(w, pts: PackedVector2Array, L: float, gap: float, al := 1.0) -> void:
	var cu := Curve2D.new()
	for q in pts:
		cu.add_point(q)
	var ln: float = cu.get_baked_length()
	w.tb_flush()
	var s := 0.0
	while true:
		var row: int = WB_SIZES if s == 0.0 else clampi(WB_SIZES - 1 - int(s / L * float(WB_SIZES)), 0, WB_SIZES - 1)
		var seg: float = WB_LEN if row == WB_SIZES else float(WB_LENS[row])
		while s + seg > ln and row < WB_SIZES - 1:   # 靠手的最后一截放不下就换短一档的，免得手边空着一截
			row += 1
			seg = float(WB_LENS[row])
		if s + seg > ln:
			break
		var a: Vector2 = cu.sample_baked(ln - s)
		var b: Vector2 = cu.sample_baked(ln - s - seg)
		var p: Vector2 = (a + b) * 0.5
		s += seg * (1.0 + (gap - 1.0) * lerpf(1.6, 0.2, minf(s / L, 1.0)))
		if ((p - pts[0] + Vector2(0, 19)) / Vector2(29, 41)).length_squared() < 1.0:
			continue   # 身子挡着的那一段不画，鞭子从身侧出来，不盖住他的脸；椭圆贴着头冠，再大鞭子朝上时根部会悬空
		var m: Color = Look.actor_mod(g, p) * Look.enemy_k()
		m.a = al
		var cs := Vector2(WB_CELL, WB_CELL)
		FD.blit(g.wcv, wb_tx, Rect2(cs * Vector2(posmod(roundi((a - b).angle() / TAU * float(WB_DIRS)), WB_DIRS), row), cs), _snap(p), cs * PX, Vector2(0.5, 0.5), false, m)


## 握鞭的手离 c（起手时哈兰的 pos）多远：决胜骑在马上时高出一截
func _whip_hand(c: Vector2) -> Vector2:
	for id in fin_list:
		var e: Dictionary = fin_list[id][0]
		if str(e.type) == "khan" and not e.dead and str(e.tex).ends_with("_ride") and (e.pos as Vector2).distance_to(c) < 160.0:
			return Vector2(0, -45)
	return Vector2(0, -17)


## 一条鞭子，根再抬高 up（0 = 站着）：抬高的那截越往梢越没
func _whip_from(hand: Vector2, up: float, a0: float, a1: float, t: float, L: float) -> PackedVector2Array:
	var pts := _whip_pts(hand, a0, a1, t, L)
	if up != 0.0:
		for i in pts.size():
			var f: float = 1.0 - float(i) / float(pts.size() - 1)
			pts[i].y += up * f * f
	return pts


func _draw_whip(w, ev: Array, age: float) -> void:
	var c: Vector2 = ev[1]
	var ca: float = ev[2]
	var half: float = absf(ev[5])
	var sw: float = -1.0 if float(ev[5]) < 0.0 else 1.0
	var shade: bool = ev.size() > 7 and ev[7]
	var hand: Vector2 = c + Vector2(0, -26)
	var up: float = 0.0 if shade else _whip_hand(c).y + 26.0   # 手比 26 高（骑着马）还是低（站着）；梢还是扫在地上那道弧上。片影骑手的手就在 26 高
	var L: float = float(ev[6]) if ev.size() > 6 else 150.0
	if shade and age < 0.45:
		_runner_pose(w, "rider", c, Vector2.from_angle(ca), age, 0.85 * clampf((0.45 - age) / 0.15, 0.0, 1.0), _runner_fr("whip", age, 0.0))
	var a0: float = ca - sw * (half + 0.25)
	var a1: float = ca + sw * (half + 0.1)
	var fade: float = clampf((0.5 - age) / 0.2, 0.0, 1.0)
	var bl: bool = _wb_on()
	# 挥动弧：鞭身扫过的区域一层层暗红拖影（相邻时刻鞭身之间填成带子，越旧越暗越淡）
	var prev := _whip_from(hand, up, a0, a1, maxf(0.0, age - 0.1), L)
	if bl:
		_whip_cuts(w, hand, up, a0, a1, age, L, fade)
	for gh in [] if bl else [3, 2, 1]:   # 刀节鞭不叠红带子残影，刀光一直铺到鞭身
		var ta: float = age - 0.03 * float(gh)
		if ta <= 0.0:
			continue
		var cur := _whip_from(hand, up, a0, a1, ta, L)
		var cc: Color = Color(KHAN[1 if gh > 1 else 2], (0.75 - 0.18 * float(maxi(gh, 1))) * fade)
		for i in range(2, cur.size() - 1):
			w.tb_quad(_snap(prev[i]), _snap(prev[i + 1]), _snap(cur[i + 1]), _snap(cur[i]), cc)
		prev = cur
	for gh in [] if bl else [2, 1]:
		var ta2: float = age - 0.035 * float(gh)
		if ta2 > 0.0:
			_draw_whip_line(w, _whip_from(hand, up, a0, a1, ta2, L), (0.6 - 0.15 * float(gh)) * fade, [KHAN[0], KHAN[1], KHAN[2]])
	var pts := _whip_from(hand, up, a0, a1, age, L)
	if bl:
		_draw_blades(w, pts, L, 1.125, fade)
	else:
		_draw_whip_line(w, pts, fade, [OLC, KHAN[2], KHAN[3]])
	var tip: Vector2 = pts[pts.size() - 1]
	var at: float = 0.3 if canon.on() else 0.16   # 梢上 0.34 秒扫到头；原来 0.16 秒梢还没动就炸了
	if age >= at and age < at + 0.1:
		_crack_star(w, tip, 1.0 - (age - at) / 0.1)
	if not ev[4] and age >= at:
		ev[4] = true   # docs/429 第 5 项：鞭梢火花 / 碎块 / 沙尘删掉，只留 鞭身 + 挥动拖影 + 爆星
		if canon.on() and not shade:
			canon.mark("khan", tip, 70.0, 12, (tip - c).orthogonal() * -sw)   # 顺着扫过去的方向溅；地上的焦痕归 twin_warn（结算那一刻起，追着鞭梢长）


## 刀节鞭挥扫的刀光：几道弧，有宽有窄、有长有短，跟在鞭子后面，尾巴收成尖。原来每节后面都拖两道一样的细线，像一把梳子
func _whip_cuts(w, hand: Vector2, up: float, a0: float, a1: float, age: float, L: float, fade: float) -> void:
	var at: Array = []   # 0.11 秒里这条鞭子的九个样子，从现在往回
	for i in 9:
		at.append(_whip_from(hand, up, a0, a1, maxf(0.0, age - 0.01375 * float(i)), L))
	for z in WB_CUTS:
		var i0: int = int(float(z[0]) - 0.001)
		var f: float = float(z[0]) - float(i0)
		var tail: float = 8.0 * float(z[2])
		var e: int = ceili(tail)
		var k: float = clampf(((at[0][i0] as Vector2).distance_to(at[e][i0]) - 24.0) / 70.0, 0.0, 1.0)   # 鞭子快停了，刀光跟着收掉
		if k <= 0.0:
			continue
		var pa := Vector2.ZERO
		var pb := Vector2.ZERO
		for i in e + 1:
			var u: float = minf(float(i) / tail, 1.0)
			var hw: float = float(z[1]) * k * pow(1.0 - u, 0.7)
			var a: Vector2 = at[i][i0]
			var d: Vector2 = (at[i][mini(i0 + 1, 16)] as Vector2) - a if i0 < 16 else a - (at[i][15] as Vector2)
			var qa: Vector2 = _snap(a + d * (f - hw))
			var qb: Vector2 = _snap(a + d * (f + hw))
			if i > 0:
				w.tb_quad(pa, pb, qb, qa, Color(KHAN[z[3]], (0.9 - 0.45 * u) * fade))
			pa = qa
			pb = qb


## 鞭梢炸响：0.1 秒的八角爆星（白芯 + 暗红外圈 + 暗边），k 1 → 0 收掉
func _crack_star(w, p: Vector2, k: float, sz := 30.0) -> void:
	var R: float = sz * (0.6 + 0.4 * k)
	for layer in 3:
		var rr: float = R * [1.15, 1.0, 0.55][layer]
		var cc: Color = [OLC, KHAN[3], Color(1.0, 0.96, 0.9)][layer]
		var pts := PackedVector2Array()
		for i in 16:
			var a: float = TAU * float(i) / 16.0 + 0.2
			pts.append(p + Vector2(cos(a), sin(a) * 0.8) * (rr if i % 2 == 0 else rr * 0.42))
		w.tb_poly(pts, cc)


## 哈兰【鞭链】：鞭沿直线抽出去（0.18 秒），鞭身有往前推的波，抽到头鞭梢炸响，再收回
func _draw_lash(w, ev: Array, age: float) -> void:
	var c: Vector2 = ev[1]
	var d := Vector2.from_angle(float(ev[2]))
	var nv := d.orthogonal()
	var L: float = ev[5]
	var ext: float = clampf(age / 0.18, 0.0, 1.0)
	ext = 1.0 - pow(1.0 - ext, 2.0)
	if age > 0.3:
		ext *= clampf(1.0 - (age - 0.3) / 0.2, 0.0, 1.0)
	var hand: Vector2 = _whip_hand(c)
	var n := 22
	var pts := PackedVector2Array()
	for i in n + 1:
		var f: float = float(i) / float(n)
		var amp: float = 14.0 * f * (1.0 - ext * 0.8)
		pts.append(c + hand * ((1.0 - f) * (1.0 - f) if canon.on() else 1.0) + d * L * ext * f + nv * sin(f * 9.0 - age * 40.0) * amp)   # 照原作那版从手里垂到预警线上，梢打在地上
	if _wb_on():
		_draw_blades(w, pts, L, 1.0 + 0.25 * ext)   # 抽得越长节缝拉得越开，收回来又合上
	else:
		_draw_whip_line(w, pts, 1.0, [OLC, KHAN[2], KHAN[3]])
	if age >= 0.18 and age < 0.28:
		_crack_star(w, c + d * L, 1.0 - (age - 0.18) / 0.1)
	if not ev[4] and age >= 0.18:
		ev[4] = true   # docs/429 第 5 项：鞭梢火花 / 碎块 / 沙尘删掉，只留 鞭身 + 爆星（回甩点小地刺另算）
		if canon.on():
			canon.mark("khan", c + d * L, 60.0, 8, d)


## 照原作那版双王贴地的几样，画在预警之上、单位之下：鞭梢抽到头以后落在地上的那一段、沙漏的两个三角、沿着窄道和扇形炸起来的
func _twin_low(w) -> void:
	for ev in bevents:
		if ev[0] == "lash":
			_draw_reel(w, ev, g.t - float(ev[3]) - LASH_HIT, true)
	for id in fin_list:
		var hg = fin_list[id][0].get("hourglass")
		if hg is Dictionary:
			_hourglass(w, hg, g.t)
	canon.land.lanes(canon, g.t)


## 照原作那版（旋钮 boss/twin_canon）鞭子提前抽出来：扇形的结算那一刻梢正好扫到正中，直线的正好抽到头。
## 原来结算以后才起手，队长掉血 0.2 秒后鞭子才到。twin.gd _whip_on 在预警上记 whip = 哪种画法
const WHIP_HIT := 0.22    # 起手到梢扫到扇形正中（_whip_pts）
const LASH_HIT := 0.18    # 起手到抽到头


func _whip_early(t: Dictionary) -> void:
	var lash: bool = str(t.whip) in ["lash", "snap"]
	if float(t.dur) - float(t.t) > (LASH_HIT if lash else WHIP_HIT):
		return
	blade_event(str(t.whip), t.pos, float(t.ang), float(t.len) if lash else float(t.half) * float(t.get("whip_s", 1.0)))
	t.erase("whip")


## 鞭梢照原作那版，t = 抽到头以后多久：抽直（t < 0）→ 落在地上弯成 S 形 → 从梢上往回抽，抽到哪儿哪儿炸起来（twin_land.lash / reel）。
## 落点照 twin.gd _whip_tip：0.6 秒第一个响，之后每 0.05 秒一个共 8 个，第 k 个在线上 (k + 1) / 9 处、左右摆 90。
## low = 地面那一遍，只画躺在地上的那一段；根一直连着哈兰的手，他走开了也跟着
func _draw_reel(w, ev: Array, t: float, low: bool) -> void:
	if low != (t >= 0.08 and t < 0.52) or t < -LASH_HIT:
		return
	var c: Vector2 = ev[1]
	var d := Vector2.from_angle(float(ev[2]))
	var nv := d.orthogonal()
	var L: float = ev[5]
	var off := Vector2.ZERO
	for id in fin_list:
		var e: Dictionary = fin_list[id][0]
		if str(e.type) == "khan" and not e.dead and (e.pos as Vector2).distance_to(c) < 160.0:
			off = e.pos - c
	var ext: float = 1.0 - pow(1.0 - clampf(1.0 + t / LASH_HIT, 0.0, 1.0), 2.0)
	var hand: Vector2 = off + _whip_hand(c)
	var bend: float = 90.0 * smoothstep(0.06, 0.5, t)
	var u0: float = clampf((t - 0.55) / 0.45, 0.0, 1.0)
	var lift: float = lerpf(2.0, 7.0, smoothstep(0.0, 0.25, t))   # 抽出去时从手里一路垂到线上；落了地只有靠手那一小段还提着，其余躺在带子正中，他走开了也不拖歪
	var pts := PackedVector2Array()
	for i in range(26, -1, -1):
		var u: float = lerpf(u0, 1.0, float(i) / 26.0)   # 1 = 根（手里），0 = 梢
		pts.append(c + d * L * ext * (1.0 - u) + nv * (sin(u * TAU) * bend + sin((1.0 - u) * 9.0 - t * 40.0) * 14.0 * (1.0 - u) * (1.0 - ext)) + hand * pow(u, lift))
	if _wb_on():
		_draw_blades(w, pts, L, 1.0 + 0.25 * ext)
	else:
		_draw_whip_line(w, pts, 1.0, [OLC, KHAN[2], KHAN[3]])
	if low:
		return
	if t >= 0.0 and t < 0.1:
		_crack_star(w, c + d * L, 1.0 - t / 0.1)
	if not ev[4] and t >= 0.0:
		ev[4] = true
		canon.mark("khan", c + d * L, 60.0, 8, d)


## 路加【日晷】：地上 20 道金黄刻度依次长出（每 5 道一道长的），中间一根晷针投下暗影、按刻度顺时针扫；
## 扫到哪道刻度，那道刻度闪金橙、弹从那里射出（弹本身走 mid_cards，弹环金黄 64°）
func _draw_dial(w, ev: Array, age: float) -> void:
	var c: Vector2 = ev[1]
	var R: float = ev[2]
	var delay: float = ev[5]
	var gy := 0.62
	var fade: float = clampf((delay + 0.12 * 20.0 + 0.5 - age) / 0.4, 0.0, 1.0)
	var cur: int = int(floor((age - delay) / 0.12)) if age >= delay else -1
	for i in 20:
		var a: float = TAU * float(i) / 20.0 - PI * 0.5
		var d := Vector2(cos(a), sin(a) * gy)
		var grow: float = clampf((age - float(i) * 0.02) / 0.25, 0.0, 1.0) * fade
		if grow <= 0.0:
			continue
		var long: bool = i % 5 == 0
		var ln: float = (32.0 if long else 20.0) * grow
		var wd: float = 9.0 if long else 6.0
		var q0: Vector2 = c + d * (R - ln * 0.5)
		var q1: Vector2 = c + d * (R + ln * 0.5)
		var lit: bool = i <= cur and cur - i < 3
		w.tb_line(_snap(q0), _snap(q1), LUKA_D, wd + 2.0)
		w.tb_line(_snap(q0), _snap(q1), LUKA_O if lit else LUKA, wd)
		if lit and cur == i:
			w.tb_line(_snap(q0), _snap(q1), Color(1.0, 1.0, 0.9), maxf(2.0, wd - 3.0))
		if i == cur and int(ev[6]) != i:
			ev[6] = i
			sparks(c + d * R, a, 0.8, 6, 200.0, [Color(1.0, 1.0, 0.9), LUKA, LUKA_O, LUKA_D], true, 0.28)
	# 晷针影：暗褐三角，从圆心指向当前刻度（出弹前指向第 0 道、慢慢立起）
	var ga: float = TAU * float(maxi(cur, 0)) / 20.0 - PI * 0.5
	if cur >= 0:
		ga += TAU / 20.0 * clampf((age - delay - 0.12 * float(cur)) / 0.12, 0.0, 1.0)
	var gl: float = R * 0.85 * clampf(age / 0.5, 0.0, 1.0) * fade
	if gl > 2.0:
		var gd := Vector2(cos(ga), sin(ga) * gy)
		var gn := Vector2(-gd.y, gd.x).normalized()
		w.tb_poly(PackedVector2Array([c + gn * 7.0, c + gd * gl, c - gn * 7.0]), Color(0.18, 0.12, 0.05, 0.85))
		w.tb_poly(PackedVector2Array([c + gn * 4.0, c + gd * gl * 0.92, c]), LUKA_D)
	# 晷心：金橙小柱
	w.tb_poly(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(0, -22) * fade, c + Vector2(5, 0)]), LUKA_D)
	w.tb_poly(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(0, -19) * fade, c + Vector2(1, 0)]), LUKA_O)


## 克雷松【稳定场】：设施是金属塔（cresson_canon._devs / _pillars），这里留光柱和场地纹理；
## 场开着时圈边 6 根光柱，柱间一层淡紫光带（不画细环）
var cres_list := {}


func cresson_draw(e: Dictionary) -> void:
	cres_list[int(e.id)] = [e, g.t]


func _pillar(cv, base: Vector2, h: float, wd: float, al: float) -> void:
	if h < 2.0 or al <= 0.0:
		return
	var hw: float = wd * 0.5
	var top: Vector2 = base + Vector2(0, -h)
	cv.draw_polygon(PackedVector2Array([base + Vector2(-hw - 4, 0), base + Vector2(hw + 4, 0), top + Vector2(hw + 2, 0), top + Vector2(-hw - 2, 0)]),
		PackedColorArray([Color(LIL[1], 0.55 * al), Color(LIL[1], 0.55 * al), Color(LIL[1], 0.0), Color(LIL[1], 0.0)]))
	cv.draw_polygon(PackedVector2Array([base + Vector2(-hw, 0), base + Vector2(hw, 0), top + Vector2(hw * 0.6, 0), top + Vector2(-hw * 0.6, 0)]),
		PackedColorArray([Color(LIL[3], 0.95 * al), Color(LIL[3], 0.95 * al), Color(LIL[3], 0.0), Color(LIL[3], 0.0)]))
	cv.draw_polygon(PackedVector2Array([base + Vector2(-1.5, 0), base + Vector2(1.5, 0), top + Vector2(1, h * 0.25), top + Vector2(-1, h * 0.25)]),
		PackedColorArray([Color(LIL[4], al), Color(LIL[4], al), Color(LIL[4], 0.0), Color(LIL[4], 0.0)]))


func _cres_ring(c: Vector2, k: int, gy: float) -> Vector2:
	var aa: float = TAU * float(k) / 6.0 + 0.3
	return c + Vector2(cos(aa), sin(aa) * gy) * 170.0


## 克雷松稳定场开着时的地面（142b §1 第 2 条「低亮度纹理 = 场地」）：圈内铺满淡紫雾纹（低亮度、低对比），
## 中心到 6 根锚桩、锚桩之间连淡紫光带，读成「一片场」；压在单位 / 弹 / 预警之下
func _cres_field(cv, now: float) -> void:
	var gy: float = g.combat.GROUND_Y
	for id in cres_list.keys():
		var e: Dictionary = cres_list[id][0]
		if e.dead:
			continue
		for d in e.get("devs", []):
			if float(d.field) <= now:
				continue
			var al: float = clampf((float(d.field) - now) / 0.5, 0.0, 1.0)
			var t0: float = float(d.get("fx_t0", now))
			var sp: float = clampf((now - t0) / 0.5, 0.0, 1.0)
			var c: Vector2 = d.pos
			var R: float = 170.0 * sp
			for i in 7:
				var an: float = float(i) * 2.399 + now * 0.12
				var q: Vector2 = c if i == 0 else c + Vector2(cos(an), sin(an) * gy) * R * 0.6
				var sz: float = R * (1.3 if i == 0 else 0.9)
				cv.draw_texture_rect(lil_puff[i % 3], Rect2(((q - Vector2(sz, sz * gy) * 0.5) / PX).floor() * PX, Vector2(sz, sz * gy)), false, Color(1, 1, 1, 0.42 * al))
			for k in 6:
				var a: Vector2 = c + (_cres_ring(c, k, gy) - c) * sp
				var b: Vector2 = c + (_cres_ring(c, (k + 1) % 6, gy) - c) * sp
				_band_tex(cv, lil_band, c, a, 26.0, 0.28 * al)   # 宽而淡，读成场地纹理不读成细线（协调人 11-26：淡紫细弧线）
				_band_tex(cv, lil_band, a, b, 28.0, 0.32 * al)
			var pulse: float = fmod(now - t0, 1.2) / 1.2
			for k in 6:
				var a2: Vector2 = c + (_cres_ring(c, k, gy) - c) * pulse * sp
				cv.draw_texture_rect(lil_puff[k % 3], Rect2(((a2 - Vector2(18, 14)) / PX).floor() * PX, Vector2(36, 28)), false, Color(1, 1, 1, 0.55 * al * (1.0 - pulse)))


func _final_ground(w, now: float) -> void:
	var cv = g.wcv
	_cres_field(cv, now)
	_fin_tex()


func _final_front(w, cv, now: float) -> void:
	w.tb_flush()
	for id in cres_list.keys():   # 设施画成金属塔（cresson_canon._devs / _pillars），这里只清掉走了的
		var it: Array = cres_list[id]
		if it[0].dead or absf(now - float(it[1])) > 0.2:
			cres_list.erase(id)

## ==== 结局 Boss 有体积的预警（协调人 11-25 退回：和利刃同一套——裂缝 / 渗雾 / 实物先冒头，各按自己的元素）
const SANDC := [Color(0.24, 0.16, 0.08), Color(0.45, 0.33, 0.2), Color(0.66, 0.53, 0.37), Color(0.82, 0.7, 0.52)]

const DUSTC := [Color8(197, 172, 147), Color8(216, 193, 165), Color8(233, 211, 183)]   # 沙尘：双王场地地砖 sand_arena.png 的暗 / 中 / 亮三档沙色，各往灰里带三成（实机地面偏灰，原色会发橙）


func _gpoly_ring(c: Vector2, r: float, gy: float, a: float) -> Vector2:
	return c + Vector2(cos(a) * r, sin(a) * r * gy)


func _crack_col(w, a: Vector2, ang: float, L: float, k: float, sd: int, core: Color, edge: Color, wd := 3.0) -> void:
	var n: int = maxi(2, int(L / 14.0))
	var prev: Vector2 = a
	var d := Vector2.from_angle(ang)
	var nv := d.orthogonal()
	var lim: float = L * k
	for i in range(1, n + 1):
		var x: float = minf(L * float(i) / float(n), lim)
		var j: float = float(absi(hash(Vector2i(sd, i))) % 100 - 50) / 50.0 * 6.0
		var q: Vector2 = a + d * x + nv * j
		w.tb_line(_snap(prev), _snap(q), edge, wd + 2.0)
		w.tb_line(_snap(prev), _snap(q), core, maxf(1.0, wd - 1.0))
		prev = q
		if x >= lim:
			break


## 冰晶菱块（意志）
func _crystal(w, q: Vector2, s: float) -> void:
	if s < 1.0:
		return
	w.tb_poly(PackedVector2Array([q + Vector2(0, -s * 1.6 - 2), q + Vector2(s + 2, 0), q + Vector2(0, s * 0.6 + 2), q + Vector2(-s - 2, 0)]), WILLC[0])
	w.tb_poly(PackedVector2Array([q + Vector2(0, -s * 1.6), q + Vector2(s, 0), q + Vector2(0, s * 0.6), q + Vector2(-s, 0)]), WILLC[2])
	w.tb_poly(PackedVector2Array([q + Vector2(0, -s * 1.6), q + Vector2(s, 0), q]), WILLC[3])


## 暗花瓣（克雷松场地花纹）：贴地压扁、暗紫半透（低亮度纹理，不平涂高亮），中间一道稍亮的叶脉
func _petal_dim(w, q: Vector2, ang: float, L: float, gy: float, al: float) -> void:
	if L < 4.0:
		return
	var d := Vector2(cos(ang), sin(ang) * gy)
	var n := Vector2(-sin(ang), cos(ang) * gy)
	var wd: float = L * 0.3
	w.tb_poly(PackedVector2Array([q, q + d * L * 0.45 + n * wd, q + d * L, q + d * L * 0.45 - n * wd]), Color(0.22, 0.12, 0.32, al))
	w.tb_poly(PackedVector2Array([q + d * L * 0.1, q + d * L * 0.45 + n * wd * 0.55, q + d * L * 0.9, q + d * L * 0.45 - n * wd * 0.55]), Color(0.36, 0.22, 0.5, al))
	w.tb_line(q + d * L * 0.12, q + d * L * 0.85, Color(0.55, 0.4, 0.72, al), 3.0)   # 叶脉：两端别吸附，也别用 2：斜着的两条长边会吸到一处，一个像素都不剩


## 沙丘 / 沙陷（哈兰）：一团沙丘（暗底 + 亮顶）
func _dune(w, q: Vector2, s: float) -> void:
	if s < 1.0:
		return
	w.tb_poly(PackedVector2Array([q + Vector2(-s * 1.6, 1), q + Vector2(-s * 0.6, -s * 0.7), q + Vector2(s * 0.7, -s * 0.6), q + Vector2(s * 1.6, 1)]), SANDC[0])
	w.tb_poly(PackedVector2Array([q + Vector2(-s * 1.2, 0), q + Vector2(-s * 0.4, -s * 0.55), q + Vector2(s * 0.5, -s * 0.45), q + Vector2(s * 1.2, 0)]), SANDC[2])
	w.tb_poly(PackedVector2Array([q + Vector2(-s * 0.4, -s * 0.55), q + Vector2(s * 0.5, -s * 0.45), q + Vector2(0, -s * 0.2)]), SANDC[3])


## 刻度（路加）：一道金黄刻线（暗褐边），沿 d 方向长 L
func _tick(w, q: Vector2, d: Vector2, L: float, wd: float) -> void:
	if L < 1.0:
		return
	w.tb_line(_snap(q - d * L * 0.5), _snap(q + d * L * 0.5), LUKA_D, wd + 2.0)
	w.tb_line(_snap(q - d * L * 0.5), _snap(q + d * L * 0.5), LUKA, wd)


func _warn_final(w, cv, t: Dictionary, k: float, sd: int, ot: String) -> void:
	if ot == "will" and wcanon.warn(self, w, cv, t, k, sd):
		return
	if ot == "lead" and lcanon.warn(self, w, t, k, sd):
		return
	if ot.begins_with("vine") and vcanon.warn(self, w, t, k, sd):
		return
	if ot.begins_with("shaman") and scanon.warn(self, w, t, k, sd):
		return
	if canon.on() and str(t.get("mv", "")) == "流沙":
		return   # 沙自己漫过来，twin_river 画
	if (ot == "khan" or ot == "lion") and canon.on() and twarn.warn(self, w, cv, t, k, ot):
		return
	if rings_hold and not (str(t.shape) == "circle" and float(t.r) <= Rings.R_MAX and float(t.get("dmg", 0.0)) > 0.0):
		rings.flush(w, cv)   # 这一条不进攒着的那批：先出的圈先落下去，后出的招照旧盖在上面
	if str(t.get("fx", "")) == "echo_core":
		_safe_patch(w, cv, t, k, sd)   # 12-03 协调人：回荡安全点不画同心双圈 → 亮的不规则雪斑
		return
	if ot == "cresson" and ccanon.rift(self, w, t, k):
		return   # 裂隙：几段折线连成一条画，不一段一个框
	# 12-03 协调人：意志 / 木裂 / 克雷松 / 双王按利刃那套统一预警打底（各自专属色，WPAL），原元素画面（冰带 / 刻痕 / 裂隙 / 沙雾）盖在上面
	if float(t.get("dmg", 0.0)) > 0.0 and WPAL_OF.has(ot):
		wpal = 10 if ot == "lion" and canon.on() else int(WPAL_OF[ot])
		match str(t.shape):
			"circle":
				_blast_warn(w, cv, t, k, sd, g.t)
			"line":
				_area_warn(w, cv, t, "line", k, sd, g.t, float(t.len))
			"cone":
				_area_warn(w, cv, t, "cone", k, sd, g.t)
		wpal = 0
	if ot == "cresson" and ccanon.warn(self, w, t, k, sd):
		return
	var gy: float = g.combat.GROUND_Y
	var c: Vector2 = t.pos
	match t.shape:
		"circle":
			var r: float = float(t.r)
			match ot:
				"will":
					return   # 伤人的圈只留统一预警；别的圈 will_canon.warn 自己画
				"cresson":
					# 11-28 苗圃吞地：播种类落点 = 地面先发裂、往下塌（洞的张开过程就是预警，不立光柱 / 花瓣 / 眼纹）；
					# 闪现落地 r250 = 圈边几道暗裂缝往落点收 + 落点一小团地面下陷（不铺平涂圆盘）
					var nc2: int = 6 if r < 120.0 else 10
					for i in nc2:
						var ac: float = TAU * float(i) / float(nc2) + float(sd % 7) * 0.3
						var dv2 := Vector2(cos(ac), sin(ac) * gy)
						if r < 120.0:
							_crack_col(w, c, dv2.angle(), r * dv2.length() * (0.8 + 0.25 * float(i % 2)), clampf(k * 1.3, 0.0, 1.0), sd + i * 7, Color(0.3, 0.22, 0.42), A1_SH, 4.0)
						else:
							var q0: Vector2 = c + dv2 * r
							_crack_col(w, q0, (c - q0).angle(), r * dv2.length() * 0.55, k, sd + i * 7, Color(0.3, 0.22, 0.42), A1_SH, 4.0)
					if r >= 120.0:
						return   # 12-03：大圈（闪现落击 r250）只要圈边 + 裂缝，圆心不再压一小团下陷（读成同心圈）
					var sg: float = r * (0.5 + 0.5 * k)
					var sag := PackedVector2Array()
					for i in 12:
						var aa2: float = TAU * float(i) / 12.0
						sag.append(_snap(c + Vector2(cos(aa2), sin(aa2) * gy) * sg * (0.85 + 0.15 * float(absi(hash(Vector2i(sd, i))) % 10) / 10.0)))
					w.tb_polygon(sag, Color(A1_BACK, 0.25 + 0.35 * k))
					if rng.randf() < 0.3 + 0.5 * k:
						_add(c + Vector2(rng.randf_range(-sg, sg), rng.randf_range(-sg, sg) * gy) * 0.7, Vector2(0, rng.randf_range(10, 30)), 0.4, A1_LIT, 4.0, 3, 0.0)
					return
				"khan", "lion":
					# 沙雾从外往里收（协调人 11-26：敕令粉圆盘 / 路加刻度短划圈退回）：圈边一道连续沙带（路加金沙），
					# 一圈沙雾墙从圈边往圆心收拢，墙外到圈边铺满沙雾；圆心三道地裂往外爬，沙粒往里流
					if not (canon.on() and r < 40.0 and float(t.get("dmg", 0.0)) > 0.0):   # 鞭梢甩回来的 8 个小落点（r 22）只留统一预警：黑烟一团 80 px，八团排下来读成一串黑球
						_sand_close(w, cv, c, r, k, sd, ot == "lion")
		"line":
			# 沿线一条连续元素纹理带（宽 = 判定宽）往前铺到 k + 中线裂缝；两侧不再每 22 摆一个物件（读成虚线，协调人清单）
			var L: float = float(t.len)
			var hw: float = float(t.wid)
			_fin_tex()
			var btx: Texture2D = {"will": ice_band, "cresson": lil_band, "khan": _kband(), "lion": gold_band}.get(ot, fog_band)
			var d0 := Vector2.from_angle(float(t.ang))
			var harm: bool = float(t.get("dmg", 0.0)) > 0.0
			if not harm:   # 12-03：伤人的线由统一预警实底承担，元素纹理带（沙 / 冰 / 金）盖在上面会把专属色实底洗成灰白 → 只留给不伤人的出口线
				_band_tex(cv, btx, c, c + d0 * L * k, hw * 0.8, 0.3)
			if not harm:
				return   # 不伤人的出口 / 标记线：只铺一条淡纹理带，不画裂缝
			var cc: Color = {"cresson": LIL[2], "khan": KHAN[2], "lion": LUKA}.get(ot, BLOOD[1])
			var ce: Color = {"cresson": LIL[0], "khan": SANDC[0], "lion": LUKA_D}.get(ot, OLC)
			if ot == "cresson":
				_rift_warn(w, t, k, sd)   # 11-28：双击 / 裂隙 = 空间被切开（暗缝撕开、品红亮边）
				return
			elif t.get("mark_rim", true) != false:
				_crack_col(w, c, float(t.ang), L, k, sd, cc, ce, 5.0)
		"cone":
			var r3: float = float(t.r)
			var a0: float = float(t.ang) - float(t.half)
			var a1: float = float(t.ang) + float(t.half)
			var cc2: Color = {"cresson": LIL[2], "khan": KHAN[2], "lion": LUKA}.get(ot, BLOOD[1])
			var ce2: Color = {"cresson": LIL[0], "khan": SANDC[0], "lion": LUKA_D}.get(ot, OLC)
			if r3 > 300.0 and (ot == "lion" or ot == "khan"):
				_fin_tex()
				_band_tex(cv, gold_band if ot == "lion" else _kband(), c, c + Vector2.from_angle(float(t.ang)) * (r3 - 8.0) * k, 14.0, 0.75)
			if ot == "cresson":
				# 不伤人的扇区（花圃蔓生的起手）：地面从中心往外发裂。无之花伤人，画在 cresson_canon.warn
				for i in 3:
					_crack_col(w, c, lerpf(a0 + 0.05, a1 - 0.05, float(i) / 2.0), r3 * 0.95, clampf(k * 1.2, 0.0, 1.0), sd + i * 11, Color(0.5, 0.38, 0.7), A1_SH, 4.0)
				return
			var ncr: int = 0 if r3 > 300.0 and (ot == "lion" or ot == "khan") else (1 if r3 > 300.0 else 5)
			for i in ncr:
				var ai: float = float(t.ang) if ncr == 1 else lerpf(a0 + 0.08, a1 - 0.08, float(i) / 4.0)
				_crack_col(w, c, ai, r3 - 8.0, k, sd + i * 13, cc2, ce2, 5.0 if ncr == 1 else 4.0)
			# 外弧一道连续元素纹理弧带（从中间往两头长），不再一排物件（读成虚线）
			_fin_tex()
			var btx2: Texture2D = {"cresson": lil_band, "khan": _kband(), "lion": gold_band}.get(ot, fog_band)
			var na: int = maxi(3, int((a1 - a0) * r3 / 50.0))
			var hk: float = (a1 - a0) * 0.5 * clampf(k * 1.3, 0.0, 1.0)
			var am: float = (a0 + a1) * 0.5
			for i in na:
				var q0: Vector2 = c + Vector2.from_angle(lerpf(am - hk, am + hk, float(i) / float(na))) * (r3 - 12.0)
				var q1: Vector2 = c + Vector2.from_angle(lerpf(am - hk, am + hk, float(i + 1) / float(na))) * (r3 - 12.0)
				_band_tex(cv, btx2, q0, q1, 16.0, 0.5 + 0.4 * k)
	if rng.randf() < 0.35 and ot != "lion" and ot != "khan":
		var seep: Vector2 = c + (Vector2.from_angle(float(t.get("ang", 0.0))) * float(t.get("len", 0.0)) * k * rng.randf() if t.shape == "line" else Vector2.ZERO)
		if ot == "cresson":
			if gpuffs.size() < PUFF_MAX:
				gpuffs.append([seep, Vector2(rng.randf_range(-20, 20), -8), g.t, 0.7, 22.0, 40.0, rng.randi() % 3, 0.6, 2])
		else:
			_fog(seep, 1, 0.7, 0.0, true, 0.7)


## 哈兰预警的带子：旋钮 boss/twin_canon 开着换黑烟（原作他没有沙），关着还是沙带
func _kband() -> Texture2D:
	return canon.band(self) if canon.on() else sand_band


func _sand_close(w, cv, c: Vector2, r: float, k: float, sd: int, gold: bool) -> void:
	_fin_tex()
	var gy: float = g.combat.GROUND_Y
	var blk: bool = not gold and canon.on()   # 哈兰：黑烟往里收，白 / 黑 / 红火星被吸进去（原作 smkght_skill_end_01 lizi_in）
	var band: Texture2D = gold_band if gold else _kband()
	var puff: Texture2D = gold_puff if gold else sand_puff
	var ns: int = clampi(int(TAU * r / 40.0), 12, 48)
	for i in ns:
		var q0: Vector2 = _gpoly_ring(c, r - 6.0, gy, TAU * float(i) / float(ns))
		var q1: Vector2 = _gpoly_ring(c, r - 6.0, gy, TAU * float(i + 1) / float(ns))
		_band_tex(cv, band, q0, q1, 12.0, 0.55 + 0.4 * k)
	var rw: float = r * (1.0 - 0.85 * k)   # 沙雾墙半径
	if canon.on():
		canon.gust_ring(self, cv, c, r, rw, k, sd, gold)
	else:
		var nf: int = clampi(int(TAU * r / 36.0), 10, 40)
		for i in nf:
			var hj: int = absi(hash(Vector2i(sd, i)))
			var a: float = TAU * (float(i) + float(hj % 10) / 10.0) / float(nf)
			var rr: float = lerpf(rw, r, float((hj >> 4) % 100) / 100.0)
			var sz: float = 44.0 + float((hj >> 8) % 30)
			cv.draw_texture_rect(puff, Rect2(_snap(_gpoly_ring(c, rr, gy, a) - Vector2(sz, sz * 0.7) * 0.5), Vector2(sz, sz * 0.7)), false, Color(1, 1, 1, 0.3 + 0.3 * k))
			var sw: float = 56.0 + float((hj >> 12) % 20)
			cv.draw_texture_rect(puff, Rect2(_snap(_gpoly_ring(c, rw, gy, a) - Vector2(sw, sw * 0.7) * 0.5), Vector2(sw, sw * 0.7)), false, Color(1, 1, 1, 0.7))
	var cc: Color = LUKA if gold else KHAN[2]
	var ce: Color = LUKA_D if gold else (KHAN[0] if blk else SANDC[0])
	for i in 3:
		_crack_col(w, c, TAU * float(i) / 3.0 + 1.0 + float(sd % 5), r * 0.7 * k, 1.0, sd + i, cc, ce, 5.0)
	if rng.randf() < 0.8:
		var a6: float = rng.randf() * TAU
		var q6: Vector2 = _gpoly_ring(c, r, gy, a6)
		var gc: Color = [Color(1, 0.95, 0.9), Color(0.1, 0.06, 0.08), KHAN[3]][rng.randi() % 3] if blk else (SANDC[rng.randi_range(1, 3)] if not gold else [LUKA, LUKA_O, SANDC[2]][rng.randi() % 3])
		_add(q6, (c - q6) * 1.2, 0.6, gc, 4.0 if blk else 3.0, 0)


## 破绽（render/break_ring 调，萨米结局 Boss）：脚下一圈连续金沙带慢呼吸 + 剩余时间那段加粗加亮（不画细描边环）。
## south = 亮的那段两头一起往正南收（圈画在身子底下的，收在背后看不见），缺省从正北逆时针一段段暗下去
func break_ring(e: Dictionary, frac: float, south := false) -> void:
	if not south and str(e.get("type", "")) in ["khan", "lion"] and canon.on():
		return   # 双王这圈铺在脚底下（twin_canon._open_ring）
	_fin_tex()
	if float(e.get("helm_until", 0.0)) > g.t:
		frac = (float(e.helm_until) - g.t) / 5.0   # 木裂跪在盔前：站起来以后受伤加倍还没完，金圈走满 5 秒
	var cv = g.wcv
	var gy: float = g.combat.GROUND_Y
	var r: float = float(e.r) * 1.5 + 3.0 * sin(g.t * 3.0)
	var n := 24
	for i in n:
		var a0: float = -PI * 0.5 + TAU * float(i) / float(n)
		var a1: float = -PI * 0.5 + TAU * float(i + 1) / float(n)
		var lit: bool = absf(angle_difference(PI * 0.5, (a0 + a1) * 0.5)) < PI * frac if south else float(i) / float(n) < frac
		_band_tex(cv, gold_band, _gpoly_ring(e.pos, r, gy, a0), _gpoly_ring(e.pos, r, gy, a1), 9.0 if lit else 6.0, 0.95 if lit else 0.35)


## 演示用沙地：米黄沙底 + 斜向黑色风沙条（原作时光之沙，实机 BV1Ds421A7E3 3615 s），128² 程序贴图按 2 倍平铺
func _draw_sand_floor(w) -> void:
	if sand_tex == null:
		var n := FastNoiseLite.new()
		n.seed = 77
		n.frequency = 0.06
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var a: float = TAU * float(x) / 128.0
				var b: float = TAU * float(y) / 128.0
				var v: float = n.get_noise_4d(cos(a) * 12.0, sin(a) * 12.0, cos(b) * 12.0, sin(b) * 12.0) if n.has_method("get_noise_4d") else n.get_noise_3d(cos(a) * 12.0, sin(a) * 12.0, float(y) * 0.5)
				var cc: Color = Color(0.78, 0.67, 0.52).lerp(Color(0.66, 0.55, 0.4), clampf(v * 0.8 + 0.5, 0.0, 1.0))
				var streak: float = fmod(float(x) * 0.18 + float(y), 32.0)
				var hs: int = absi(hash(Vector2i(int(x / 7), int((float(y) + float(x) * 0.18) / 32.0))))
				if streak < 1.5 and hs % 5 < 2:   # 风沙条断断续续、长短不一
					cc = Color(0.36, 0.27, 0.18)
				img.set_pixel(x, y, cc)
		sand_tex = ImageTexture.create_from_image(img)
	var vr: Rect2 = w.view_rect(16.0)
	var x0: float = floorf(vr.position.x / 256.0) * 256.0
	var y0: float = floorf(vr.position.y / 256.0) * 256.0
	var y := y0
	while y < vr.end.y:
		var x := x0
		while x < vr.end.x:
			g.wcv.draw_texture_rect(sand_tex, Rect2(x, y, 256.0, 256.0), false)
			x += 256.0
		y += 256.0

## ==== 要去碰的东西（docs/142b §1 第 2 条「金色描边 + 心跳」）：木裂留下的盔（lead_canon._helms）、银凇
const GOLD := Color(0.957, 0.753, 0.306)


## 心跳：每 1.1 秒「咚咚」两下（第二下弱），描边随之加粗变亮
func _beat(now: float) -> float:
	var ph: float = fmod(now, 1.1)
	return maxf(exp(-pow(ph / 0.06, 2.0)), 0.6 * exp(-pow((ph - 0.2) / 0.06, 2.0)))


func _gold_beat(w, poly: PackedVector2Array, c: Vector2, now: float) -> void:
	var hb: float = _beat(now)
	var grow: float = 3.0 + 3.0 * hb
	var big := PackedVector2Array()
	for q in poly:
		var d: Vector2 = q - c
		big.append(c + d + d.normalized() * grow)
	w.tb_poly(big, Color(GOLD.r * (1.0 + 0.4 * hb), GOLD.g * (1.0 + 0.4 * hb), GOLD.b * (1.0 + 0.3 * hb)))


func _will_lightpass(w, cv, now: float) -> void:
	if sfx_flat:
		return
	for id in fin_list.keys():
		var e: Dictionary = fin_list[id][0]
		if e.dead or str(e.type) != "will":
			continue
		for t in e.get("trees", []):
			if float(t.dead_t) <= 0.0:
				_ground_shadow(t.pos + Vector2(4, 2), 22.0)
		for o in e.get("obst", []):
			if float(o.r) <= 18.0 and o.has("fx_t0"):
				_ground_shadow(o.pos + Vector2(5, 3), 11.0 * clampf((now - float(o.fx_t0)) / 0.15, 0.0, 1.0))
	_bullet_glows(cv)


## ---- 意志的像素贴图（themes/sami/fx/will/，pixgen 出图 + 像素化，docs/401 §21）：银凇、冰凌，各带 Voronoi 碎块
var wtex := {}


var wchunks := {}


## 打光（用户 11-27：新东西没有打光和阴影，和画面割裂）：贴图用重打光版 *_lit（左上主光、深冷色描边、背光面冷暗），
## 立在地上的东西画接地影子（同干员 / 怪物的 shadow 贴图与比例），子弹在雪地上投一小团冷色柔光。--sfx_flat = 旧画法（对照用）
var sfx_flat: bool = (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--sfx_flat")

## --fxtl（只开发版）：逐帧时间轴日志 FXTL <t> <事件> …（预警出现 / 结算 / 命中 / 压力层出现），tools/sami_fx_timeline.py 画时间轴图
var fx_tl: bool = (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--fxtl")

var _fxbpos: bool = (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--fxbpos")   # 录像跟拍：每帧打印利刃屏幕坐标（FXBP）


func _tl(ev: String, info: String) -> void:
	if fx_tl:
		print("FXTL %.3f %s %s" % [float(Engine.get_process_frames()) / 30.0, ev, info])   # 按渲染帧计时（--fixed-fps 30 下 = 录像秒数；顿帧时 g.t 停但录像照走）


func _wt(nm: String) -> Texture2D:
	var key: String = nm if sfx_flat else nm + "_lit"
	if not wtex.has(key):
		wtex[key] = load("res://themes/sami/fx/will/%s.png" % key)
	return wtex[key]


## 接地影子：同 world._draw_shadows（shadow 贴图，缩放 = PX × 半宽 / 10）
func _ground_shadow(p: Vector2, half_w: float, al := 1.0) -> void:
	if sfx_flat:
		return
	if g.map.shadow_fine_now():   # docs/451 §2.1：按大小取一档，不把小图拉大两三倍
		g.map.shadow_blit(g.wcv, p, half_w, al)
		return
	var stx: Texture2D = g.tex.get("shadow")
	if stx == null:
		return
	var sz: Vector2 = stx.get_size() * PX * half_w / 10.0
	g.wcv.draw_texture_rect(stx, Rect2((p - sz * 0.5).round(), sz), false, Color(1, 1, 1, al))

## 子弹照地冷光：一团柔边径向光（无硬边、无环），低亮度，只照弹下一小圈
var cold_glow: Texture2D


func _glow_tex() -> Texture2D:
	if cold_glow == null:
		var n := 32
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for j in n:
			for i in n:
				var d: float = Vector2(float(i) + 0.5 - n * 0.5, float(j) + 0.5 - n * 0.5).length() / (n * 0.5)
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(i, j, Color(1, 1, 1, a))
		cold_glow = ImageTexture.create_from_image(img)
	return cold_glow


func _bullet_glows(cv) -> void:
	if sfx_flat:
		return
	var tx: Texture2D = _glow_tex()
	if _bb_on():
		return   # 12-03：意志弹并回水月弹，地面光由 boss_bullet_draw 画
	for b in g.ebullets:
		if b.life <= 0.0 or str(b.get("src_type", "")) != "will" or not b.get("mc", false):
			continue
		var sz := Vector2(60, 36)
		cv.draw_texture_rect(tx, Rect2((b.pos + Vector2(0, 2) - sz * 0.5).round(), sz), false, Color(0.7, 0.88, 1.0, 0.22))


func _wchunks(nm: String) -> Dictionary:
	if not wchunks.has(nm):
		var f := FileAccess.open("res://themes/sami/fx/will/%s_chunks.json" % nm, FileAccess.READ)
		wchunks[nm] = JSON.parse_string(f.get_as_text()) if f != null else {"tree": [1, 1], "chunks": []}
	return wchunks[nm]


## 贴图以「脚底中心」对齐 base 画（PX 倍 × s）；flip = 上下翻（冰桩尖朝上）
func _wdraw(nm: String, base: Vector2, s := 1.0, col := Color.WHITE) -> void:
	var tx: Texture2D = _wt(nm)
	var sz := Vector2(tx.get_width(), tx.get_height()) * PX * s
	g.wcv.draw_texture_rect(tx, Rect2(_snap(base - Vector2(sz.x * 0.5, sz.y - 2.0 * s)), sz), false, col)

## 银凇「可以躲」的提示（11-30 用户：金色描边像贴纸，和 A1 场景不融）：去掉金边，改成树脚一圈受光积雪——
## 不规则雪堆（左上受光冷白、右下背光冷蓝），随心跳亮一档（11-30 用户在两方向里选定这一个）
const SNOW_LIT := Color(0.902, 0.949, 0.973)    # #E6F2F8 受光雪（docs/396 §14.1）

const SNOW_MID := Color(0.655, 0.804, 0.867)    # #A7CDDD

const SNOW_BACK := Color(0.369, 0.525, 0.635)   # #5E86A2 背光冷面


## 树脚积雪：像素块拼的不规则雪堆（左宽右窄、上缘起伏），三层色按 A1 光向分受光 / 中间 / 背光
func _snow_skirt(tp: Vector2, hb: float) -> void:
	var cv = g.wcv
	var k: float = 1.0 + 0.07 * hb
	var lit := Color(minf(1.0, SNOW_LIT.r * k), minf(1.0, SNOW_LIT.g * k), minf(1.0, SNOW_LIT.b * k))
	var seed: int = int(absf(tp.x) * 7.0 + absf(tp.y) * 13.0)
	for row in 8:   # 每行 2 世界像素（1 美术像素），自上而下变宽
		var y: float = -8.0 + float(row) * 2.0
		var hw: float = 14.0 + float(row) * 5.0 + float((seed >> row) % 3) * 2.0
		var x0: float = -hw - 2.0
		var x1: float = hw - 4.0 + float((seed >> (row + 2)) % 2) * 2.0
		var p0: Vector2 = _snap(tp + Vector2(x0, y))
		var wdt: float = x1 - x0
		cv.draw_rect(Rect2(p0, Vector2(wdt, 2)), SNOW_MID)
		var lw: float = wdt * (0.55 - float(row) * 0.04)
		cv.draw_rect(Rect2(p0, Vector2(round(lw / 2.0) * 2.0, 2)), lit if row < 6 else SNOW_MID)
		var bw: float = round(wdt * (0.18 + float(row) * 0.04) / 2.0) * 2.0
		cv.draw_rect(Rect2(p0 + Vector2(wdt - bw, 0), Vector2(bw, 2)), SNOW_BACK if row > 2 else SNOW_MID)


## 落地短促光照：一团冰白柔光 0.15 秒（Noita 式照地，不是圆盘：柔边贴图、很快淡）
var glows: Array = []


func _draw_glows(now: float) -> void:
	var keep: Array = []
	for gl in glows:
		var age: float = now - float(gl[1])
		if age > 0.18:
			continue
		keep.append(gl)
		var k: float = 1.0 - age / 0.18
		var sz: float = float(gl[2]) * (0.8 + 0.4 * (1.0 - k))
		g.wcv.draw_texture_rect(ice_puff[0], Rect2(_snap(gl[0] - Vector2(sz, sz * 0.6) * 0.5), Vector2(sz, sz * 0.6)), false, Color(1, 1, 1, 0.75 * k))
	glows = keep


## ==== 结局四 Boss 11-26 新招（docs/393 §11.5–11.8 / §13，ee004b14c）：场上物件、专属弹体、结算爆点（docs/401 §18）
## 各 Boss 的 draw() 调 final_draw(e) 登记；地面层画场地 / 冰面 / 河道，顶层画物件 / 骑影 / 爆点。判定都不动
var fin_list := {}

var spikes: Array = []       # 结算爆点 [位置, 出生 t, 高, 宽, 色组(暗边, 本体, 亮面), 倾角]

var runners: Array = []      # 骑影 / 兽亲冲过 [种类, 起点, 方向角, 长, 出生 t, 时长]

const SP_MAX := 320

var ice_band: Texture2D

var sand_band: Texture2D

var sand_puff: Texture2D

var snow_puff: Texture2D

var gold_band: Texture2D

var gold_puff: Texture2D

const PAL := {
	"will": [Color(0.12, 0.16, 0.28), Color(0.6, 0.74, 0.92), Color(1.0, 1.0, 1.0)],
	"lead": [Color(0.05, 0.05, 0.07), Color(0.44, 0.47, 0.54), Color(0.88, 0.92, 0.97)],   # 11-30：木裂灰黑 + 冷白（原深青读成亮绿小锥）
	"cresson": [Color(0.3, 0.16, 0.45), Color(0.7, 0.46, 0.95), Color(0.95, 0.88, 1.0)],
	"khan": [Color(0.24, 0.16, 0.08), Color(0.66, 0.53, 0.37), Color(0.9, 0.8, 0.62)],
	"lion": [Color(0.3, 0.2, 0.08), Color(1.0, 0.62, 0.15), Color(1.0, 1.0, 0.75)],
	"shaman": [Color(0.094, 0.11, 0.44), Color(0.28, 0.32, 0.87), Color(0.82, 0.85, 1.0)],
	"shaman2": [Color(0.094, 0.11, 0.44), Color(0.28, 0.32, 0.87), Color(0.82, 0.85, 1.0)],
	"vine": [Color(0.13, 0.085, 0.06), Color(0.3, 0.2, 0.13), Color(0.45, 0.31, 0.2)],
	"vine2": [Color(0.13, 0.085, 0.06), Color(0.3, 0.2, 0.13), Color(0.45, 0.31, 0.2)],
}


func final_draw(e: Dictionary) -> void:
	if not fin_list.has(int(e.id)) and not (_bb_on() and BB_RAMP.has(str(e.type))):   # 弹由 boss_bullet_draw.gd 画的不用再备这套老图：三十几张现算，登场头半秒每帧卡 40–70 毫秒
		bul.warm(str(e.type))
	fin_list[int(e.id)] = [e, g.t]


func _fin_tex() -> void:
	if ice_band == null:
		ice_band = _fog_tex(128, 32, 1901, false, Color(0.55, 0.72, 0.88), Color(0.86, 0.95, 1.0))
		sand_band = _fog_tex(128, 32, 1951, false, Color(0.5, 0.38, 0.22), Color(0.8, 0.68, 0.5))
		sand_puff = _fog_tex(32, 32, 1971, true, Color(0.42, 0.3, 0.16), Color(0.22, 0.14, 0.07))
		snow_puff = _fog_tex(32, 32, 1981, true, Color(0.62, 0.66, 0.8), Color(0.97, 0.98, 1.0))
		gold_band = _fog_tex(128, 32, 1991, false, Color(0.62, 0.42, 0.12), Color(1.0, 0.85, 0.35))
		gold_puff = _fog_tex(32, 32, 1993, true, Color(0.7, 0.5, 0.18), Color(0.98, 0.82, 0.4))


## 爆点：从地上猛地顶出一根元素尖刺（0.08 秒顶到全高，停 0.15，0.25 秒缩回），暗边 + 本体 + 受光面
func _spike(p: Vector2, h: float, wd: float, ot: String, lean := 0.0) -> void:
	if spikes.size() >= SP_MAX:
		spikes.pop_front()
	spikes.append([p, g.t, h, wd, PAL.get(ot, PAL.will), lean])


func _draw_spikes(w, now: float) -> void:
	var keep: Array = []
	for s in spikes:
		var age: float = now - float(s[1])
		if age > 0.48 or age < 0.0:
			continue
		keep.append(s)
		var k: float = clampf(age / 0.08, 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)
		if age > 0.23:
			k *= clampf(1.0 - (age - 0.23) / 0.25, 0.0, 1.0)
		var h: float = float(s[2]) * k
		if h < 2.0:
			continue
		var p: Vector2 = s[0]
		var hw: float = float(s[3]) * 0.5
		var pal: Array = s[4]
		var tip: Vector2 = p + Vector2(float(s[5]) * h, -h)
		w.tb_poly(PackedVector2Array([p + Vector2(-hw - 2.5, 1.5), tip + Vector2(0, -3), p + Vector2(hw + 2.5, 1.5)]), pal[0])
		w.tb_poly(PackedVector2Array([p + Vector2(-hw, 0), tip, p + Vector2(hw, 0)]), pal[1])
		w.tb_poly(PackedVector2Array([p + Vector2(hw * 0.1, 0), tip, p + Vector2(hw, 0)]), pal[2])
	spikes = keep


## 预警结算爆点（各 Boss 通用，按元素）：圈 = 圈里一圈 + 中心尖刺；线 = 沿线每 34 一根；扇 = 沿外弧 + 中间一排
func _warn_burst(t: Dictionary, ot: String) -> void:
	if ot == "lead" or ot.begins_with("vine"):
		return   # lead_canon._burst / vine_canon._burst
	if canon.on() and str(t.get("mv", "")) == "流沙" or t.has("reel"):   # 鞭梢回抽那道带子：跟着鞭子一路炸回来，不一处一处爆
		return
	var c: Vector2 = t.pos
	# 12-03 协调人：结局 Boss 落点冲击按利刃那套补（不规整尘环 + 专属色裂纹 + 轻震），各自原有的元素爆点照旧叠在上面
	var tk: bool = (ot == "khan" or ot == "lion") and canon.on()   # 双王照原作改（docs/448 §10.8）
	if ot in ["will", "cresson", "khan", "lion"] and float(t.get("dmg", 0.0)) > 0.0:
		var du: Color = (Color(0.27, 0.22, 0.26) if ot == "khan" else SANDC[3]) if tk else SNOW_DUST   # 时光之沙没有雪：哈兰扬黑烟，路加扬沙
		match str(t.shape):
			"circle":
				_fin_impact(c, float(t.r), int(WPAL_OF[ot]), ot != "will" and not tk, du)   # 双王不出从中心往外爬的裂纹：几道一样长，读成米字、叉（docs/448 §10.9）
				if tk and float(t.r) >= 100.0:
					if ot == "khan":
						canon.khan_land(self, c, float(t.r))
					else:
						canon.lion_land(c, float(t.r))
			"line":
				_fin_impact(t.get("fx_at", c + Vector2.from_angle(float(t.ang)) * float(t.len)), maxf(30.0, float(t.wid) * 1.6), int(WPAL_OF[ot]), ot != "will" and not tk, du)
			"cone":
				_fin_impact(c + Vector2.from_angle(float(t.ang)) * float(t.r) * 0.6, float(t.r) * 0.35, int(WPAL_OF[ot]), ot != "will" and not tk, du)
				if tk and ot == "lion":   # 过去与未来：沙从他脚下一路炸到外弧（docs/448 §10.11）。哈兰的扇是鞭子扫的，等鞭梢炸响再亮（_draw_whip）
					canon.land.fan("cone", c, float(t.ang), float(t.r), float(t.half))
					return
	if ot == "cresson" and t.shape == "circle" and (absf(float(t.r) - 250.0) < 1.0 or t.get("cres_land", false)):   # 三重闪现落点圈 r265 带 cres_land（12-22 docs/448 C2）
		cres_implode(c, float(t.r))   # 克雷松闪现落地内爆（11-28，fm_c4）
		return
	if ot.begins_with("shaman"):
		return   # 整个由 shaman_canon 画
	if ot == "cresson" and t.shape == "line":
		cres_rift(t, not t.get("cr_b", false))   # 双击 / 裂隙：空间被切开
		return
	if ot == "cresson" and t.shape == "cone":
		cres_petal_void(c, float(t.ang), float(t.half), float(t.r))   # 无之花：扇区被吃成洞
		return
	var gy: float = g.combat.GROUND_Y
	var pal: Array = PAL.get(ot, PAL.will)
	# 12-03 协调人：落地后冒出的一簇簇元素尖刺（双王沙刺、木裂 / 克雷松同款）是装饰、读成地上的东西 → 有落点冲击（_fin_impact）的伤人预警不再出尖刺
	var fin_imp: bool = ot in ["cresson", "khan", "lion"] and float(t.get("dmg", 0.0)) > 0.0
	if ot == "will":
		wcanon.burst(self, t)
		return
	# docs/429 第 5 项（同招元素 ≤3）：结算只留 尘 + 碎块，火花一律删；尖刺只在它就是该招主形时保留——
	# 木裂（冻土 / 长冬 / 坍缩落点除外；木裂只留尖刺、尘也删）、可汗 / 路加的圆（征服 / 敕令 / 鞭梢回甩点，尖刺 + 沙块）。
	# 克雷松小圈（播种系）洞张开就是结算；木裂 r45–60 落点由冰面 / 冰柱 / 坍缩洞自己读出；
	# 可汗 / 路加的线由鞭身 / 骑影 / 兽影 / 沙痕读出、可汗的扇由鞭身读出，都不另爆
	if ot == "cresson":
		return
	if (ot == "khan" or ot == "lion") and (t.shape == "line" or (t.shape == "cone" and ot == "khan")):
		return
	match t.shape:
		"circle":
			var r: float = float(t.r)
			var n: int = clampi(int(r / 12.0), 4, 18)
			for i in n:
				var a: float = TAU * float(i) / float(n) + float(i % 3) * 0.2
				var rr: float = r * (0.45 + 0.4 * float((i * 7) % 5) / 4.0)
				if not fin_imp: _spike(c + Vector2(cos(a), sin(a) * gy) * rr, clampf(r * 0.5, 34.0, 60.0) * (0.7 + 0.3 * float(i % 3) / 2.0), clampf(r * 0.16, 14.0, 20.0), ot, cos(a) * 0.25)
			if not fin_imp: _spike(c, clampf(r * 0.75, 44.0, 76.0), clampf(r * 0.24, 18.0, 26.0), ot)
		"line":
			var d := Vector2.from_angle(float(t.ang))
			var L: float = float(t.len)
			var hw: float = float(t.wid)
			var x := 20.0
			var i := 0
			while x < L:
				var off: float = (float((i * 5) % 3) - 1.0) * hw * 0.4
				if not fin_imp: _spike(c + d * x + d.orthogonal() * off, clampf(hw * 1.6, 22.0, 52.0), clampf(hw * 0.7, 10.0, 22.0), ot, d.x * 0.3)
				x += 34.0
				i += 1
		"cone":
			var r3: float = float(t.r)
			var a0: float = float(t.ang) - float(t.half)
			var a1: float = float(t.ang) + float(t.half)
			var inner: float = float(t.get("inner_r", 0.0))
			var n3: int = 2 if (ot == "khan" or ot == "lion") else clampi(int((a1 - a0) * r3 / 30.0), 3, 16)
			if ot == "khan" or ot == "lion":
				for i in 9:
					var as0: float = lerpf(a0, a1, float(i) / 8.0)
					if gpuffs.size() < PUFF_MAX:
						gpuffs.append([c + Vector2.from_angle(as0) * r3 * 0.9, Vector2.from_angle(as0) * 60.0 + Vector2(0, -10), g.t, 0.7, 40.0, 70.0, rng.randi() % 4, 0.55, 0])
					embers(c + Vector2.from_angle(as0) * r3 * 0.9, 2, SANDC[2], 120.0, 260.0, 0.5, 4.0)
				return   # 万历：只留外弧沙尘 + 沙块（docs/429 第 5 项），不爆尖刺 / 火花
			for i in n3 + 1:
				var aa: float = lerpf(a0, a1, float(i) / float(n3))
				if not fin_imp: _spike(c + Vector2.from_angle(aa) * r3 * 0.92, 34.0, 14.0, ot, cos(aa) * 0.3)
				if inner <= 0.0 and i % 2 == 0:
					if not fin_imp: _spike(c + Vector2.from_angle(aa) * r3 * 0.55, 26.0, 12.0, ot, cos(aa) * 0.3)
	match ot:
		"cresson":
			if gpuffs.size() < PUFF_MAX:
				gpuffs.append([c, Vector2(0, -10), g.t, 0.7, 30.0, 60.0, rng.randi() % 3, 0.7, 2])
		"khan", "lion":
			if float(t.get("r", 99.0)) > 30.0 and not tk:   # 鞭梢回甩小圈只留小地刺（鞭身 + 爆星 + 地刺 = 3）
				embers(c, 6, SANDC[2], 140.0, 280.0, 0.5, 4.0)
		# 木裂：尖刺就是主形，尘删掉（泯灭冲 = 尖刺 + 冲刺地痕 + 冰屑弹 才压得到 3；docs/429 第 5 项）


## 随从换原作帧条（12-22 用户「遵守原著，不要自己乱改」，先出样张）：旋钮 boss/canon_runners，缺省 0 = 下面 _runner_pose 的平涂多边形。
## 王者友伴 = e_sami_hound（鬃毛狮子），可汗片影 = e_sami_shadow（持枪步行的黑影，原作没有马）。返回这一刻用 [哪条帧条, 第几帧]，空 = 旋钮关着
## run = 已经跑了多远（鞭影 = 抽鞭多久，秒）；left = 离到头还有多久（秒，负 = 到头以后）；d = 往哪边冲
const RUN_STEP := 52.5      # 狮子每跑这么远换一帧（4 帧一个步子 = 210 px，王令一扑 420 = 两步）：按路程走，脚不打滑
const SHADE_STEP := 160.0   # 片影走路帧每冲这么远换一帧（1600 px/秒 = 0.1 秒一帧）

func _runner_fr(kind: String, run: float, left: float, d := Vector2.RIGHT) -> Array:
	if Bal.v("boss/canon_runners", 0.0) <= 0.0:
		return []
	if kind == "whip":
		return ["_attack", 1 if run < 0.08 else (3 if run < 0.3 else 4)]   # 跟着哈兰抽鞭：收枪 → 前刺 → 收枪
	if kind == "beast" and left > 0.0:
		return ["_move", int(run / RUN_STEP) % 4]
	if kind == "rider" and absf(d.y) > absf(d.x) * 1.2:
		return ["_move", int(run / SHADE_STEP) % 4]   # 片影偏竖着冲（离水平线 50° 以上）：举枪直立；横刺的姿势配往下掉的身子会像横漂
	return ["_attack", 3 if left > -0.12 else 4]   # 狮子到头按爪咬下、再收势；片影横着冲走路帧会滑步，一路平举长枪前刺，到头收枪


## 照这两种敌人平时的尺寸、锚点（脚底落在 p）、受光画一帧；左右按冲的方向翻。帧条缺了返回 false，退回多边形
func _runner_strip(w, kind: String, p: Vector2, flip: bool, al: float, fr: Array) -> bool:
	var base: String = "e_sami_shadow" if kind == "rider" else "e_sami_hound"
	var nm: String = base + str(fr[0])
	if g.tex.get(nm) == null:
		g.ensure_enemy_tex(base)   # 网页版推迟加载：还没刷过这种怪时补读
	var tx: Texture2D = g.tex.get(nm)
	if tx == null:
		return false
	w.tb_flush()   # 先交掉排着的三角形，保住先后次序
	var m: Color = Look.actor_mod(g, p) * Look.enemy_k()
	g.vfx.spr(nm, Art.enemy_frames(nm, 4), int(fr[1]), p, PX / Art.hires_of(tx) * Art.enemy_pixel_scale(nm), flip, w._rimc(Color(m.r, m.g, m.b, al)), Art.enemy_pixel_anchor(nm, Vector2(0.5, 1.0)))
	return true


## 骑影 / 兽亲：可汗片影 = 暗红骑影（马身 + 骑者 + 长鬃旗，拖沙尘）；王者友伴 = 金橙兽影（伏身扑击）。fr 非空 = 改画原作帧条
func _runner_pose(w, kind: String, p: Vector2, d: Vector2, k: float, al: float, fr: Array = []) -> void:
	var fx: float = signf(d.x) if absf(d.x) > 0.1 else 1.0
	if not fr.is_empty() and _runner_strip(w, kind, p, fx < 0.0, al, fr):
		return
	var bob: float = sin(k * 40.0) * 2.0
	if kind == "rider":
		var c: Vector2 = p + Vector2(0, -22 + bob)
		var o := PackedVector2Array([c + Vector2(-30 * fx, 4), c + Vector2(-22 * fx, -10), c + Vector2(10 * fx, -12), c + Vector2(26 * fx, -24), c + Vector2(34 * fx, -18), c + Vector2(28 * fx, -6),
			c + Vector2(18 * fx, 2), c + Vector2(20 * fx, 22), c + Vector2(12 * fx, 22), c + Vector2(6 * fx, 6), c + Vector2(-14 * fx, 6), c + Vector2(-18 * fx, 22), c + Vector2(-26 * fx, 22)])
		var big := PackedVector2Array()
		for q in o:
			big.append(c + (q - c) * 1.1)
		w.tb_poly(big, Color(0.06, 0.0, 0.0, al))
		w.tb_poly(o, Color(KHAN[1], al))
		w.tb_poly(PackedVector2Array([c + Vector2(-10 * fx, -10), c + Vector2(-4 * fx, -40), c + Vector2(6 * fx, -40), c + Vector2(8 * fx, -12)]), Color(KHAN[0], al))   # 骑者
		w.tb_poly(PackedVector2Array([c + Vector2(-2 * fx, -40), c + Vector2(-26 * fx, -54 + bob), c + Vector2(-30 * fx, -44 + bob)]), Color(KHAN[2], al))   # 长鬃旗
		w.tb_line(_snap(c + Vector2(-20 * fx, -8)), _snap(c + Vector2(24 * fx, -18)), Color(KHAN[3], al), 2.0)
	else:
		var c2: Vector2 = p + Vector2(0, -16 + bob * 0.5)
		var o2 := PackedVector2Array([c2 + Vector2(-26 * fx, 2), c2 + Vector2(-18 * fx, -10), c2 + Vector2(8 * fx, -12), c2 + Vector2(18 * fx, -22), c2 + Vector2(30 * fx, -14), c2 + Vector2(26 * fx, -2),
			c2 + Vector2(16 * fx, 14), c2 + Vector2(6 * fx, 6), c2 + Vector2(-12 * fx, 8), c2 + Vector2(-24 * fx, 14)])
		var big2 := PackedVector2Array()
		for q in o2:
			big2.append(c2 + (q - c2) * 1.12)
		w.tb_poly(big2, Color(LUKA_D, al))
		w.tb_poly(o2, Color(LUKA_O, al))
		w.tb_poly(PackedVector2Array([c2 + Vector2(10 * fx, -12), c2 + Vector2(18 * fx, -22), c2 + Vector2(30 * fx, -14), c2 + Vector2(20 * fx, -8)]), Color(LUKA, al))   # 鬃
		w.tb_line(_snap(c2 + Vector2(-26 * fx, 2)), _snap(c2 + Vector2(-38 * fx, -6)), Color(LUKA_O, al), 4.0)   # 尾


## 可汗冲阵马后的沙尘（旋钮 boss/khan_dust = 1）：贴着马蹄一路出，每秒 21 团，和 0 档 60 帧时一样多，帧率低也不变稀。
## 团先跟着马往前带、再慢慢落下：骑影 1600 px/秒，不带着走的话 0.32 秒就拉开 512 px，团和团连不上；带着走，近处叠成一溜，约 200 px 内散完。
## 大小、上下错开按序号推，不抽随机数，两档的随机数对得上
func _ride_dust(r: Array, age: float, d: Vector2) -> void:
	if r.size() < 7:
		r.append(0)   # 下一团的序号
	var sp: float = float(r[3]) / float(r[5])
	var lane: int = absi(hash(Vector2i(int(r[1].x), int(r[1].y)))) % 9973
	while gpuffs.size() < PUFF_MAX:
		var at: float = (float(r[6]) + float(lane % 8) / 8.0) / 21.0   # 各条马道错开节拍
		if at > age:
			break
		var h: int = absi(hash(Vector2i(lane, int(r[6]))))
		var off: Vector2 = d.orthogonal() * (float(h % 7) - 3.0)
		var s: float = 0.8 + 0.05 * float((h >> 4) % 8)
		var v: float = 1290.0 + 32.0 * (float((h >> 12) % 9) - 4.0)
		var far: float = maxf(0.0, float(r[3]) - sp * at - float((h >> 16) % 40))   # 骑影到头就停，尘不冲过它
		gpuffs.append([r[1] + d * (sp * at - 10.0) + off + Vector2(0, 8), d * v + off * 20.0 + Vector2(0, -6), float(r[4]) + at, 0.32, 36.0 * s, 16.0 * s, (h >> 8) % 4, far, 3])
		r[6] = int(r[6]) + 1


## ---- 可汗骑兵（12-23 用户「可汗那个冲锋我觉得可以做成骑兵的样子」「要充分参考原作的样式」「冲锋的那种冲刺感要做出来，以及前面的那个三角形」，先出样张）
## 旋钮 boss/khan_cavalry，缺省 0 = 现状；只换画面，判定、预警、时长不动。依据和画法见 docs/448 §9.2。
## 帧条 fx/twin/cavalry.png（tools/sami_cavalry_gen.py 烘焙，分块见那边）：坐骑照官方插图里可汗骑的那匹，骑手照可汗片影，按冲的方向挑行，朝左镜像。
## 一骑 = 骑兵 + 枪尖前的破风尖锥 + 蹄后拉长的沙尘。起跑前从身后一团黑烟里跑到起跑线（马头先露、马尾后露），蹲住往后收一下，再一下子蹿出去，原地留一两道灰影；
## 到头一头扎进前面腾起来的黑烟里，也是马头先没、马尾后没
const CAV_FR := Vector2(112, 90)     # 一格（美术像素）
const CAV_ORG := Vector2(46, 66)     # 格里马脚下的原点
const CAV_WO := [Vector2(53, 84), Vector2(55, 86), Vector2(42, 78), Vector2(30, 66), Vector2(26, 67), Vector2(30, 65), Vector2(46, 55), Vector2(56, 49), Vector2(53, 49)]   # 尖锥每行的原点
const CAV_DU := Vector2(44, 40)      # 沙尘一格，原点在正中
const CAV_V := 2200.0                # 冲阵的全速（px/秒）
const CAV_UP := 0.1                  # 从蹲住到全速（秒）
const CAV_STEP := 42.0               # 每跑这么远换一帧：8 帧一大步 = 336 px，约三个马身，蹄子不打滑
const CAV_IN := 0.28                 # 从烟里跑到起跑线多久（秒）
const CAV_SMOKE := 0.12              # 烟比马早起多久
const CAV_NOSE := 118.0              # 枪尖在马前多远：出烟从枪尖刚露头演起
const CAV_TAIL := 92.0               # 马尾在身后多远：过了烟这么远才算全没进去
const CAV_JAG := [0.0, -8.0, 6.0, -12.0, 4.0, 10.0, -6.0, 8.0, -10.0]   # 烟边上露出多少参差不齐（px），不是一刀切
const CAV_FAR := [130.0, 64.0]       # 烟在起跑线后多远：冲阵；天途（两翼就在可汗身边）
const CAV_WAIT := 0.24               # 到了起跑线蹲住蓄势多久（秒）
const CAV_HIT := 590.0               # 冲阵结算那一刻跑到马道的哪里：队长站在 640 那儿，枪尖在马前一百多
const CAV_LATE := [0.04, 0.0, 0.016, 0.06]                               # 四骑各晚几秒：领头的冲在前面，后头的错开（冲阵全速时差 88 / 0 / 35 / 132 px），不排成一条线
const CAV_INK := [Color(0.25, 0.21, 0.28, 0.86), Color(0.60, 0.15, 0.13, 0.86)]   # 散回影子里：同一种绺子染黑，马身那几绺带红
const CAV_GREY := [Color(0.34, 0.33, 0.36), Color(0.48, 0.48, 0.51)]    # 起步留下的灰影：深、浅
const CAV_DUST := [0.045, 0.12, 0.21, 0.31]                             # 一绺黑烟四段各到什么时候（秒）
const CAV_DRAG := 0.38                                                  # 马后头拖着的一绺沙留多久
const CAV_DROP := 46.0                                                  # 每跑这么远拖一绺
const CAV_SAND := [Color(0.2, 0.16, 0.21, 0.95), Color(0.96, 0.84, 0.6, 0.95), Color(0.2, 0.16, 0.21, 0.95), Color(0.78, 0.61, 0.4, 0.95)]   # 影子骑兵带起来的黑烟，夹着地上的沙：只有浅沙的那版和场地一个颜色，看不见
var cavs: Array = []         # [起点, 方向角, 长, 起跑 t, 第几骑, 跟着的预警（撤掉后 = null）, 预警上次走到哪, 那时的 t, 结算前多久起跑, 全速, 从多远的烟里来, 烟放过几次]
var cav_tx: Texture2D
var cav_sh: Array = []       # 脚下的影子，按冲的方向离水平线 0 / 22.5 / 45 / 67.5 / 90° 各一张
var cav_top: Array = []      # 这一帧画在单位之上的几骑
var cav_ink: Array = []      # 骑影散开拖出来的黑绺：[起点, 往哪冲, 几时, 往前拖多远, 样子, 哪种颜色]


func _cav_on() -> bool:
	if Bal.v("boss/khan_cavalry", 0.0) <= 0.0:
		return false
	if cav_tx == null:
		cav_tx = load(FX_DIR + "twin/cavalry.png")
	return cav_tx != null


## 领头那骑比结算早多少秒起跑（哈兰挥刀发令对齐这一刻，twin.gd）
func cav_lead(hit := CAV_HIT, v := CAV_V) -> float:
	return _cav_time(hit, v)


## 派一骑跟着预警 wr 走：结算那一刻正好跑出 hit 远（冲阵 = 冲到队长跟前；0 = 结算时才起跑，之前蹲在原地），v = 全速。
## 结算照旧由预警算，这里只管画。i = 从左数第几骑（0–3）。旋钮关着返回 false，调用方照旧在结算时出骑影
func cav_go(wr: Dictionary, i: int, hit := CAV_HIT, v := CAV_V) -> bool:
	if not _cav_on():
		return false
	cavs.append([wr.pos, float(wr.ang), float(wr.len), INF, i, wr, -1.0, g.t, _cav_time(hit, v) - float(CAV_LATE[i]), v, CAV_FAR[0 if hit > 0.0 else 1], 0])
	return true


## 起跑 t 秒后跑了多远；反过来，跑到 s 要多久。v = 全速
func _cav_run(t: float, v: float) -> float:
	return 0.0 if t <= 0.0 else (v * t * t / (2.0 * CAV_UP) if t < CAV_UP else v * (t - CAV_UP * 0.5))


func _cav_time(s: float, v: float) -> float:
	return sqrt(2.0 * CAV_UP * maxf(0.0, s) / v) if s < v * CAV_UP * 0.5 else s / v + CAV_UP * 0.5


## 往 a 冲用哪一行：x = 第几行（0 正上，4 正右，8 正下），y = 1 朝左，要镜像。i = 第几骑：正上正下跑的，隔一骑照一下镜子，并排的四骑不是同一张图
func _cav_row(a: float, i := 0) -> Vector2i:
	var left: bool = cos(a) < -0.001
	var row: int = clampi(roundi(wrapf(PI - a if left else a, -PI, PI) / (PI / 8.0)) + 4, 0, 8)
	return Vector2i(row, int(left != (row % 8 == 0 and i % 2 == 1)))


## 画一骑：p = 马脚下，fr = 第几帧（0 = 收拢蹲住）；flat 不透明 = 按这个颜色画平涂剪影（只有前 4 帧）；wf ≥ 0 = 先在身后垫上破风尖锥的第几帧；i = 第几骑
func _cav_spr(w, p: Vector2, a: float, fr: int, flat := Color.TRANSPARENT, wf := -1, i := 0) -> void:
	var rw: Vector2i = _cav_row(a, i)
	var m: Color = Look.actor_mod(g, p) * Look.enemy_k()
	p = _snap(p)
	if wf >= 0:
		FD.blit(g.wcv, cav_tx, Rect2(CAV_FR * Vector2(4 + wf, rw.x + 9), CAV_FR), p, CAV_FR * PX, (CAV_WO[rw.x] as Vector2) / CAV_FR, rw.y == 1, Color.WHITE)
	if flat.a > 0.0:
		FD.blit(g.wcv, cav_tx, Rect2(CAV_FR * Vector2(posmod(fr, 4), rw.x + 9), CAV_FR), p, CAV_FR * PX, CAV_ORG / CAV_FR, rw.y == 1, flat * m)
	else:
		FD.blit(g.wcv, cav_tx, Rect2(CAV_FR * Vector2(posmod(fr, 8), rw.x), CAV_FR), p, CAV_FR * PX, CAV_ORG / CAV_FR, rw.y == 1, w._rimc(m))


## 只露一截的骑兵：沿着冲的方向，从脚下往前 lo 到 hi 之间（px）。分几条画，边上参差
func _cav_cut(w, p: Vector2, a: float, fr: int, lo: float, hi: float, i := 0) -> void:
	var rw: Vector2i = _cav_row(a, i)
	var d := Vector2.from_angle(a)
	var m: Color = w._rimc(Look.actor_mod(g, p) * Look.enemy_k())
	var hz: bool = absf(d.x) >= 0.5   # 横着冲按列切，竖着冲按行切
	var s: float = absf(d.x) if hz else d.y
	p = _snap(p)
	for b in 9 if hz else 8:
		var o: float = CAV_ORG.x if hz else CAV_ORG.y
		var n: float = CAV_FR.x if hz else CAV_FR.y
		var u0: float = clampf(o + floorf((maxf(lo, -400.0) + CAV_JAG[b]) * s / PX), 0.0, n)
		var u1: float = clampf(o + floorf((minf(hi, 400.0) + CAV_JAG[b]) * s / PX), 0.0, n)
		if absf(u1 - u0) < 1.0:
			continue
		var r := Rect2(minf(u0, u1), 10.0 * float(b), absf(u1 - u0), 10.0) if hz else Rect2(14.0 * float(b), minf(u0, u1), 14.0, absf(u1 - u0))
		FD.blit(g.wcv, cav_tx, Rect2(CAV_FR * Vector2(posmod(fr, 8), rw.x) + r.position, r.size), p, r.size * PX, (CAV_ORG - r.position) / r.size, rw.y == 1, m)


## 一绺黑烟（骑影散开用）：d = 顺着哪边拉长，age = 起了多久，h = 挑样子
func _cav_puff(cv, p: Vector2, d: Vector2, age: float, h: int, m := Color.WHITE) -> void:
	for st in 4:
		if age < float(CAV_DUST[st]):
			var row: int = clampi(roundi(atan2(absf(d.y), absf(d.x)) / (PI / 8.0)), 0, 4)
			FD.blit(cv, cav_tx, Rect2(Vector2(CAV_DU.x * float(st + 4 * posmod(h, 3)), CAV_FR.y * 18.0 + CAV_DU.y * float(row)), CAV_DU), _snap(p), CAV_DU * PX, Vector2(0.5, 0.5), d.x * d.y < 0.0, m)
			return


## 每帧先走这里（地面层）：推进各骑，画沙尘、影子、起步留下的灰影，和站在别人身后的几骑；其余的交给 _cav_front
func _cav_ground(w, cv, now: float) -> void:
	w.tb_flush()
	cav_top.clear()
	var keep: Array = []
	var under: Array = []
	for c in cavs:
		var wr = c[5]
		var v: float = c[9]
		if wr != null and (not wr.done or c[3] == INF):
			var off: bool = wr.owner.dead   # 可汗倒了，这一下不会结算
			if float(wr.t) > float(c[6]) and not off:
				c[6] = float(wr.t)
				c[7] = now
				c[3] = now + float(wr.dur) - float(wr.t) - float(c[8])
			elif off or now - float(c[7]) > 0.1:   # 预警被撤掉也一样：没起跑的不出来，跑起来的就地散回影子里
				if now < float(c[3]):
					continue
				c[5] = null
				c[2] = minf(float(c[2]), _cav_run(now - float(c[3]), v) + 140.0)
		var t: float = now - float(c[3])
		var ln: float = c[2]
		if t > _cav_time(ln, v) + CAV_DRAG:
			continue
		keep.append(c)
		if t < -CAV_WAIT - CAV_IN - CAV_SMOKE:
			continue
		var d := Vector2.from_angle(float(c[1]))
		var p0: Vector2 = c[0]
		var i: int = c[4]
		if int(c[11]) == 0:
			c[11] = 1
			_cav_smoke(p0 - d * float(c[10]), d, i, 0.0, float(c[10]) < 100.0)
		if t < -CAV_WAIT - CAV_IN:
			continue
		# 沙尘：一绺绺顺着跑的方向拖在马后头（canon.drag），夹几绺黑的；起步那一下往后蹬出一蓬
		if t > 0.0:
			for n in range(maxi(0, ceili(_cav_run(t - CAV_DRAG, v) / CAV_DROP)), floori(minf(_cav_run(t, v), ln) / CAV_DROP) + 1):
				var h: int = absi(hash(Vector2i(n + 71 * i, int(p0.x))))
				var sd: float = 1.0 if h % 2 == 0 else -1.0
				canon.drag(p0 + d * (CAV_DROP * float(n) - 34.0 + float((h >> 5) % 37)) + d.orthogonal() * sd * float((h >> 9) % 9), d, sd, t - _cav_time(CAV_DROP * float(n), v), CAV_DRAG, h >> 2, CAV_SAND[(h >> 14) % 4], 46.0, 1.3)
			for n in 5 if t < 0.36 else 0:
				var h: int = absi(hash(Vector2i(n + 5 * i, int(p0.y))))
				canon.drag(p0, (-d).rotated((float(n) - 2.0) * 0.34 + 0.02 * float(h % 9)), 0.0, t - 0.014 * float(n % 3), 0.34, h, CAV_SAND[(h >> 14) % 4], 70.0 + 5.0 * float((h >> 6) % 9))
			for n in 2 if v >= CAV_V else 1:   # 起步的灰影：留在原地一道、前面一个马身一道；天途四骑从一处散开，各留一道，不然堆成一团
				var ag: float = t - _cav_time(120.0 * float(n), v) - 0.03
				if ag >= 0.0 and ag < 0.13:
					_cav_spr(w, p0 + d * 120.0 * float(n), c[1], 2 * n, CAV_GREY[0 if ag < 0.06 else 1], -1, i)
		var run: float = _cav_run(t, v)
		if int(c[11]) == 1 and run > ln - v * 0.17:
			c[11] = 2
			_cav_fade(p0 + d * ln, d, i, float(c[3]) + _cav_time(ln, v), v)
		if run >= ln + CAV_TAIL:
			continue
		var lo := -INF     # 从马脚下往前量，露出来的是哪一段（px）：出烟时后面那截还在烟里，到头时前面那截已经没进去
		var hi: float = ln - run
		var fr: int = int(run / CAV_STEP + 3.0 * float(i) * minf(run / 336.0, 1.0))   # 起步都是收拢的一帧，跑开以后相邻的步子错开 3 帧
		if t < 0.0:
			var k: float = 1.0 + t / CAV_WAIT
			if k < 0.0:   # 从烟里跑到起跑线，越跑越慢
				var u: float = 1.0 + (t + CAV_WAIT) / CAV_IN
				run = -(float(c[10]) + CAV_NOSE) * pow(1.0 - u, 1.6)
				fr = int((float(c[10]) + CAV_NOSE + run) / CAV_STEP) + 2 + i
				lo = -float(c[10]) - run
			else:
				run = -14.0 * smoothstep(0.0, 0.9, k) + (2.0 if k > 0.45 and int(now * 30.0) % 2 == 0 else 0.0)   # 往后收着劲，微微发颤
		var q: Vector2 = p0 + d * run
		var wf := -1
		if t > CAV_UP * 0.6 and ln - run >= 130.0:
			wf = 0 if t < CAV_UP * 0.6 + 0.035 else 1 + posmod(int(now * 24.0) + i, 3)
		var it: Array = [q, c[1], fr, wf, lo, hi, i]
		if _cav_hidden(q):
			under.append(it)
		else:
			cav_top.append(it)
		if lo < 20.0 and hi > -20.0:
			var tx: Texture2D = _cav_shadow(c[1])
			cv.draw_texture_rect(tx, Rect2(_snap(q) - tx.get_size() * PX * 0.5, tx.get_size() * PX), false)
	cavs = keep
	canon.ink_flush(cv)
	_cav_list(w, under)


## 骑兵出来、没进去的那团烟：一团垫在身后，几团盖在身前，往 d 那边滚 v 这么远。few = 天途：四骑挤在可汗身边，各只盖一团，别把他埋了
func _cav_smoke(p: Vector2, d: Vector2, i: int, v: float, few := false) -> void:
	if canon.on():
		var o: Vector2 = d.orthogonal() * (7.0 if i % 2 == 0 else -7.0)
		canon.roll("smoke", p - d * 20.0 + o + Vector2(0, -6), d * (v - 14.0))
		if _cav_hidden(p):   # 在他们身后：烟也在身后，举刀那一下不能糊掉
			canon.roll("smoke", p - o + Vector2(0, 8), d * (v + 6.0) - o, 0.02)
			return
		canon.veil("smoke1", p - o + Vector2(0, 8), d * (v + 6.0) - o, 0.01 * float(i % 3))
		if not few:
			canon.veil("smoke2", p + o * 3.0 + Vector2(0, 12), d * (v - 8.0) + o * 2.0, 0.03)


## 跑到头：影子从枪尖起一截截散开，顺着冲的方向拖成十来绺黑烟，越拖越慢、越淡。p = 道的尽头，t = 马身几时到那儿。
## 原来是一骑一团烟盖上去，四五团一样大的摆在那儿像一排灌木
func _cav_fade(p: Vector2, d: Vector2, i: int, t: float, v: float) -> void:
	var up: Vector2 = d.rotated(-PI * 0.5 if d.x >= 0.0 else PI * 0.5)   # 图是跟着跑的方向转的，马背在这一边
	for n in 12:
		var h: int = absi(hash(Vector2i(int(p.x) + n * 13, int(p.y) + i)))
		var x: float = 96.0 - 13.0 * float(n) + float(h % 11) - 5.0          # 这一绺是身上哪儿散出来的：枪尖在前、马尾在后
		var y: float = 4.0 + 62.0 * float((n * 5 + (h >> 4) % 3) % 12) / 11.0   # 离地多高
		if absf(x) > 60.0:
			y = clampf(y, 22.0, 52.0)
		cav_ink.append([p + up * y - d * (10.0 + float((h >> 7) % 17)), d, t - x / v, 70.0 + 14.0 * float((h >> 11) % 8), h >> 3, 1 if absf(x) < 48.0 and y < 40.0 and n % 2 == 0 else 0])


func _cav_ink_draw(w, now: float) -> void:
	if cav_ink.is_empty():
		return
	cav_ink = cav_ink.filter(func(q): return now - float(q[2]) < 0.44 and now - float(q[2]) > -1.0)
	w.tb_flush()
	for q in cav_ink:
		var age: float = now - float(q[2])
		if age >= 0.0:
			var p: Vector2 = q[0] + (q[1] as Vector2) * float(q[3]) * (1.0 - exp(-age * 8.0)) - Vector2(0, 26.0 * age)
			_cav_puff(g.wcv, p, q[1], age * 0.7, q[4], CAV_INK[int(q[5])])


func _cav_list(w, a: Array) -> void:
	a.sort_custom(func(x, y): return x[0].y < y[0].y)
	for it in a:
		if float(it[4]) > -CAV_TAIL or float(it[5]) < 132.0:
			_cav_cut(w, it[0], it[1], it[2], it[4], it[5], it[6])
		else:
			_cav_spr(w, it[0], it[1], it[2], Color.TRANSPARENT, it[3], it[6])


func _cav_front(w) -> void:
	w.tb_flush()   # 先交掉排着的三角形，保住先后次序
	_cav_list(w, cav_top)
	cav_top.clear()


## 从两位王或队长身后跑过（脚下比他们靠上、身形叠得到）：画在单位层之下
func _cav_hidden(q: Vector2) -> bool:
	for id in fin_list:
		var e: Dictionary = fin_list[id][0]
		if not e.dead and q.y < e.pos.y and q.y > e.pos.y - 130.0 and absf(q.x - e.pos.x) < 130.0:
			return true
	return q.y < g.ppos.y and q.y > g.ppos.y - 80.0 and absf(q.x - g.ppos.x) < 90.0


## 脚下的影子：颜色、偏移照本图单位的影子，长短按冲的方向
func _cav_shadow(a: float) -> Texture2D:
	if cav_sh.is_empty():
		var sd: Dictionary = (g.map.theme.get("shadow", {}) as Dictionary).duplicate()
		for i in 5:
			var s: float = sin(PI / 8.0 * float(i))
			sd["rx"] = lerpf(26.0, 15.0, s)
			sd["ry"] = lerpf(5.0, 8.0, s)
			cav_sh.append(ImageTexture.create_from_image(g.map._make_shadow(sd)))
	return cav_sh[absi(_cav_row(a).x - 4)]


func _draw_runners(w, now: float) -> void:
	var dust: bool = Bal.v("boss/khan_dust", 0.0) > 0.0   # 12-22 样张，缺省 0：0 = 黑团（11-30 黑雾改不透明时一起变黑的），1 = 沙尘
	var keep: Array = []
	for r in runners:
		var age: float = now - float(r[4])
		var dur: float = float(r[5])
		if age > dur + 0.25:
			continue
		keep.append(r)
		if age < 0.0:
			continue
		var k: float = clampf(age / dur, 0.0, 1.0)
		var d := Vector2.from_angle(float(r[2]))
		var p: Vector2 = (r[1] as Vector2) + d * float(r[3]) * k
		var al: float = clampf(age / 0.08, 0.0, 1.0) * clampf((dur + 0.25 - age) / 0.25, 0.0, 1.0)
		var fr: Array = _runner_fr(str(r[0]), float(r[3]) * k, dur - age, d)
		for gh in [2, 1]:
			_runner_pose(w, str(r[0]), p - d * 26.0 * float(gh), d, k, al * (0.35 - 0.1 * float(gh)), fr)
		_runner_pose(w, str(r[0]), p, d, k, al, fr)
		if rng.randf() < 0.7:
			# docs/429 第 5 项：跑动碎块删掉；骑影 + 残影 + 沙尘 = 3，兽影（王令）不拖沙尘 = 兽影 + 残影 + 出手火花
			if str(r[0]) == "rider" and gpuffs.size() < PUFF_MAX and rng.randf() < 0.5:
				var tx: int = rng.randi() % 4   # 两档都抽，后面的随机数才对得上
				if not dust:
					gpuffs.append([p - d * 20.0, -d * 40.0 + Vector2(0, -6), now, 0.6, 24.0, 44.0, tx, 0.45, 0])
		if dust and str(r[0]) == "rider":
			_ride_dust(r, minf(age, dur), d)
	runners = keep


## 结局 Boss 专属弹体（意志 雪晶 / 木裂 冰屑 / 克雷松 花瓣）：可见直径 ≥24，暗边 + 本体 + 亮芯，在亮雪地、沙地上都读得出
func _fin_bullet(cv, b: Dictionary, kind: String, now: float) -> void:
	var v: Vector2 = b.vel
	var a: float = v.angle() if v.length_squared() > 1.0 else float(b.get("ang", 0.0))
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	var bp: Vector2 = b.pos + Vector2(0, -16)
	match kind:
		"wbul":
			# 雪晶：六角冰晶星（冰白 + 暗紫边 + 白芯），慢转
			# 雪晶（协调人 11-26 退回：亮雪地上看不见）：深蓝灰描边 + 白芯圆 + 冰蓝六芒线，可见直径 ≥28
			var R: float = 12.0
			var rot: float = now * 1.6 + float(int(b.get("id", 0)) % 7)
			cv.draw_circle(bp, R + 3.0, Color(0.12, 0.16, 0.28))
			cv.draw_circle(bp, R, Color(1, 1, 1))
			for i in 3:
				var dv: Vector2 = Vector2.from_angle(rot + PI * float(i) / 3.0) * (R - 2.0)
				cv.draw_line(bp - dv, bp + dv, Color(0.45, 0.62, 0.9), 2.0)
		"tbul":
			# 冰屑：沿飞行方向的深青冰片（暗边 + 深青 + 冰白高光），身后一截冰雾尾
			var L: float = 17.0
			var W: float = 10.0
			cv.draw_polygon(PackedVector2Array([bp + n * W * 0.7, bp - d * 34.0, bp - n * W * 0.7]), PackedColorArray([Color(TEALC[3], 0.6), Color(TEALC[3], 0.0), Color(TEALC[3], 0.6)]))
			cv.draw_colored_polygon(PackedVector2Array([bp + d * (L + 3.0), bp + n * (W + 3.0), bp - d * (L * 0.7 + 3.0), bp - n * (W + 3.0)]), OLC)
			cv.draw_colored_polygon(PackedVector2Array([bp + d * L, bp + n * W, bp - d * L * 0.7, bp - n * W]), TEALC[3])
			cv.draw_colored_polygon(PackedVector2Array([bp + d * L, bp + n * W, bp + d * L * 0.1]), TEALC[4])
			cv.draw_line(bp - d * L * 0.3, bp + d * (L - 4.0), Color(0.9, 1.0, 0.96), 2.0)
		"pbul":
			# 花瓣：一片淡紫花瓣边飞边翻（宽度随翻转缩放），暗紫边 + 淡紫 + 白尖
			var rot2: float = now * 7.0 + float(int(b.get("id", 0)) % 9)
			var pd: Vector2 = Vector2.from_angle(a + 0.6 * sin(rot2 * 0.5))
			var pn: Vector2 = pd.orthogonal() * maxf(0.35, absf(cos(rot2)))
			var Lp: float = 15.0
			var Wp: float = 9.0
			var body := PackedVector2Array([bp + pd * Lp, bp + pn * Wp + pd * 2.0, bp - pd * Lp, bp - pn * Wp + pd * 2.0])
			var ed := PackedVector2Array()
			for q in body:
				ed.append(bp + (q - bp) * 1.25)
			cv.draw_colored_polygon(ed, LIL[0])
			cv.draw_colored_polygon(body, LIL[2])
			cv.draw_colored_polygon(PackedVector2Array([bp + pd * Lp, bp + pn * Wp * 0.5 + pd * 4.0, bp + pd * 2.0]), LIL[4])
			if now - float(b.get("sfx_tt", -9.0)) > 0.08:
				b["sfx_tt"] = now
				_add(bp, -v * 0.1 + Vector2(rng.randf_range(-15, 15), rng.randf_range(-15, 15)), 0.35, LIL[3], 2.0, 0)

## ==== 结局 Boss 压力层弹（11-30，docs/393 §15.13；协调人：最终 Boss 同屏 100+，压力层的弹要小而统一、主招要大而醒目，两层明暗和形状分开）
## 主招弹 = 24 号贴图（白芯、亮）；压力层 = 美术像素直接画的小件（可见 8–14 px，中间调、无白芯、深描边），一眼就是「底色」：
## 意志「风雪」雪片 = 浅冰蓝小十字；木裂「冰屑环」= 深青小菱片；路加「刻度」= 金色短刻线（沿径向，历盘刻度）；克雷松「星屑」= 淡紫四角小星（从苗圃边冒出）
const PRESS_ST := ["will", "lead", "lion", "cresson"]


func _press_px(cv, c: Vector2, cells: Array, col: Color, ol: Color) -> void:
	# cells：美术格坐标（以 c 为原点、1 格 = 2 px）；先画一圈描边再画本体
	for q in cells:
		cv.draw_rect(Rect2(c + (q as Vector2) * PX - Vector2(PX, PX), Vector2(PX * 3.0, PX * 3.0)), ol)
	for q in cells:
		cv.draw_rect(Rect2(c + (q as Vector2) * PX, Vector2(PX, PX)), col)


## 沿方向 d 的一根尖棱（prof = 从尾到尖每格的宽度，单位美术格）：先描边、再本体、受光一列在法线正侧
func _press_icicle(cv, c: Vector2, d: Vector2, prof: Array, body: Color, lit: Color, ol: Color) -> void:
	var nv := d.orthogonal()
	var n: int = prof.size()
	var cells: Array = []
	var lits: Array = []
	for i in n:
		var wd: int = int(prof[i])
		for j in wd:
			var q: Vector2 = (d * (float(i) - float(n) * 0.5) + nv * (float(j) - float(wd - 1) * 0.5)).round()
			cells.append(q)
			if j == wd - 1 and wd > 1:
				lits.append(q)
	_press_px(cv, c, cells, body, ol)
	for q in lits:
		cv.draw_rect(Rect2(c + (q as Vector2) * PX, Vector2(PX, PX)), lit)

## 下落冰锥（意志「风雪」）：尾钝（3 格）→ 尖（1 格），共 10 格 = 20 px；颜色从尾深蓝渐到身冰蓝、尖端两格亮冰白；
## 描边只在背光一侧（法线负侧）和尾端；尾后 2 格淡冰蓝短拖尾（读「在往下落」）
const ICI_PROF := [4, 4, 3, 3, 3, 2, 2, 1, 1, 1]

const ICI_COL := [Color(0.34, 0.5, 0.76), Color(0.46, 0.64, 0.88), Color(0.66, 0.82, 0.97), Color(0.93, 0.98, 1.0)]

const LEAD_ICI := [Color(0.6, 0.66, 0.76), Color(0.72, 0.78, 0.87), Color(0.84, 0.89, 0.95), Color(0.98, 0.99, 1.0)]   # 木裂冰棱（11-30 v2 意见：深色大头读成蝌蚪 → 浅灰蓝 → 冷白尖为主）


func _fall_icicle(cv, c: Vector2, d: Vector2, pal: Array = ICI_COL, trail := true) -> void:
	var nv := d.orthogonal()
	var n: int = ICI_PROF.size()
	for t in (2 if trail else 0):   # 拖尾
		var q0: Vector2 = (d * (-float(n) * 0.5 - 1.0 - float(t))).round()
		cv.draw_rect(Rect2(c + q0 * PX, Vector2(PX, PX)), Color(0.7, 0.82, 0.95, 0.55 - 0.25 * float(t)))
	for i in n:
		var wd: int = int(ICI_PROF[i])
		for j in wd:
			var q: Vector2 = (d * (float(i) - float(n) * 0.5) + nv * (float(j) - float(wd - 1) * 0.5)).round()
			if j == 0:
				cv.draw_rect(Rect2(c + (q - nv.round()) * PX, Vector2(PX, PX)), Color(0.12, 0.18, 0.3))
			if i == 0 and trail:
				cv.draw_rect(Rect2(c + (q - d.round()) * PX, Vector2(PX, PX)), Color(0.12, 0.18, 0.3))
			if i == n - 1:
				cv.draw_rect(Rect2(c + (q + d.round()) * PX, Vector2(PX, PX)), Color(0.12, 0.18, 0.3))   # 尖端前一格描边：亮尖在雪地上也有轮廓
	for i in n:
		var wd2: int = int(ICI_PROF[i])
		var col: Color = pal[3] if i >= n - 2 else (pal[0] if i < 2 else (pal[1] if i < 6 else pal[2]))
		for j in wd2:
			var q2: Vector2 = (d * (float(i) - float(n) * 0.5) + nv * (float(j) - float(wd2 - 1) * 0.5)).round()
			cv.draw_rect(Rect2(c + q2 * PX, Vector2(PX, PX)), pal[3] if (j == wd2 - 1 and wd2 > 1 and i >= 3) else col)


func _press_bullet(cv, b: Dictionary, st: String, v: Vector2) -> void:
	var c: Vector2 = _snap(b.pos + Vector2(0, -16))
	var age: float = float(b.get("age", 0.0))
	var hold: float = float(b.get("hold", 0.0))
	var grow: float = clampf(age / maxf(0.1, hold), 0.0, 1.0) if hold > 0.0 else clampf(age / 0.08, 0.0, 1.0)
	var a: float = v.angle()
	match st:
		"will":
			# 雪片：十字 + 中心（5 格），浅冰蓝 / 深蓝灰描边；随落下慢慢转 45°（两种朝向交替）
			# 11-30 协调人：小点 1× 下看不见 → 下落的冰锥（长 9 格 = 18 px、宽 3 格，尖朝下落方向），中间调冰蓝 + 一列受光 + 深蓝灰描边，无白芯
			_fall_icicle(cv, c, Vector2.from_angle(a), ICI_COL, false)   # 11-30 意志 v2 意见：胶囊 → 一头钝一头尖的冰锥；docs/429 第 5 项：去掉 2 格拖尾
		"lead":
			# 冰屑：沿飞行方向 4 格长的小菱片，深青 / 暗描边，头一格亮青
			var d := Vector2.from_angle(a)
			# 11-30 协调人：小黑点看不见 → 小冰棱（8 格 = 16 px，尾宽尖细），灰身 + 冷白受光列 + 尖端冷白，深描边全包
			# 11-30 v2 意见：订书钉 → 尖锥（同意志下落冰锥做法，灰蓝身、冷白尖、深描边），每颗角度 / 位置按种子抖一点，不排成完美同心圆
			var jh: int = absi(hash(Vector2i(int(float(b.v0.x) * 10.0), int(float(b.v0.y) * 10.0))))
			var dj: Vector2 = Vector2.from_angle(a + float(jh % 9 - 4) * 0.05)
			_fall_icicle(cv, c + Vector2(float(jh % 5 - 2), float((jh / 5) % 5 - 2)) * PX, dj, LEAD_ICI, false)   # 不拖尾、尾端不描边：只剩背光侧一条深描边 + 尖端
		"lion":
			# 刻度：沿径向的短刻线（4 格长、2 格宽），金黄 / 深褐描边——历盘的刻度，不是圆弹
			var d2 := Vector2.from_angle(a)
			var n2 := d2.orthogonal()
			var cells3: Array = []
			for i in 4:
				for j in 2:
					cells3.append((d2 * (float(i) - 1.5) + n2 * (float(j) - 0.5)).round())
			_press_px(cv, c, cells3, LUKA_O, LUKA_D)
			cv.draw_rect(Rect2(c + (d2 * 1.5).round() * PX, Vector2(PX, PX)), LUKA)
		"cresson":
			# 星屑：四角小星（中心 + 四个尖，尖随闪烁伸缩 1 格），淡紫 / 暗紫描边；显形期从苗圃边由点长成星（不是凭空出现）
			var tw: int = 1 + int(age * 6.0 + float(int(float(b.v0.y)) % 5)) % 2
			var k: int = int(round(float(tw) * grow))
			var cells4: Array = [Vector2(0, 0)]
			for i in range(1, k + 1):
				cells4.append_array([Vector2(i, 0), Vector2(-i, 0), Vector2(0, i), Vector2(0, -i)])
			_press_px(cv, c, cells4, LIL[2], LIL[0])
			cv.draw_rect(Rect2(c, Vector2(PX, PX)), LIL[4] if grow >= 1.0 else LIL[3])
			# docs/429 第 5 项：星屑冒出时苗圃边溅的紫粒删掉（花圃蔓生 = 苗圃洞 + 落雪块 + 星屑弹）

## 意志呼吸（docs/393 §15.7）：风暴段 = 天色压暗（屏幕冷灰蓝叠一层，0.6 秒渐入）+ 横扫的风向线（白色短线成排斜掠）+ 大雪点；
## 平静段只零星飘雪。读 e.br_storm / e.br_end（will.gd）
var storm_k := 0.0

var storm_last := 0.0


func _will_weather(w, cv, now: float) -> void:
	var e = null
	for b in g.bosses:
		if not b.dead and str(b.type) == "will":
			e = b
			break
	var want: float = 1.0 if (e != null and bool(e.get("br_storm", false))) else 0.0
	storm_k = move_toward(storm_k, want, clampf(now - storm_last, 0.0, 0.1) / 0.6)
	storm_last = now
	if e == null and storm_k <= 0.0:
		return
	var half: Vector2 = get_viewport_half()
	var tl: Vector2 = g.cam.position - half
	if storm_k > 0.0:
		w.tb_flush()
		cv.draw_rect(Rect2(tl, half * 2.0), Color(0.18, 0.24, 0.36, 0.22 * storm_k))
		# 风向线：西北风往东南斜掠，成排、长短不一，硬边 2 px
		var n: int = int(26.0 * storm_k)
		for i in n:
			var hs: int = absi(hash(Vector2i(i, 77)))
			var sp: float = 900.0 + float(hs % 400)
			var ph: float = fmod(now * sp / 1600.0 + float(hs % 1000) / 1000.0, 1.0)
			var y0: float = float((hs / 1000) % 1000) / 1000.0 * (half.y * 2.0 + 200.0) - 200.0
			var p0: Vector2 = tl + Vector2(-200.0 + ph * (half.x * 2.0 + 400.0), y0 + ph * 160.0)
			var L: float = 24.0 + float(hs % 40)
			cv.draw_line(_snap(p0), _snap(p0 + Vector2(L, L * 0.18)), Color(0.92, 0.96, 1.0, 0.55 * storm_k), 2.0)
	# 雪点：平静段 6 粒、风暴段 40 粒，往东南飘（2 / 4 px 白点）
	var ns: int = int(lerpf(6.0, 40.0, storm_k))
	for i in ns:
		var hs2: int = absi(hash(Vector2i(i, 131)))
		var spd: float = lerpf(40.0, 260.0, storm_k) * (0.7 + 0.6 * float(hs2 % 10) / 10.0)
		var ph2: float = fmod(now * spd / 800.0 + float(hs2 % 997) / 997.0, 1.0)
		var x0: float = float((hs2 / 997) % 1000) / 1000.0 * (half.x * 2.0 + 300.0) - 150.0
		var q: Vector2 = tl + Vector2(x0 + ph2 * 300.0 * storm_k, -40.0 + ph2 * (half.y * 2.0 + 80.0))
		var sz: float = 4.0 if hs2 % 3 == 0 else 2.0
		cv.draw_rect(Rect2(_snap(q), Vector2(sz, sz)), Color(0.95, 0.98, 1.0, 0.85))

## 双王问答（docs/393 §15.8）：轮到谁出招，谁的武器光亮着——身边一圈本色硬边火星慢慢往上飘 + 脚下一圈本色地光；
## 换手瞬间：交出话头的一方光暗下去（火星停），接手的一方「亮起」（一下火星迸开）。读 g.meta twin_ctl.turn
var twin_turn := ""


func _twin_turn(w, cv, now: float) -> void:
	if not g.has_meta("twin_ctl"):
		return
	var c = g.get_meta("twin_ctl")
	if not (c is Dictionary) or int(c.get("phase", 0)) < 1:
		return
	var who: String = str(c.get("turn", "khan"))
	var act = null
	for b in g.bosses:
		if not b.dead and str(b.type) == who:
			act = b
	if act == null:
		return
	var col: Color = KHAN[3] if who == "khan" else LUKA
	var dk: Color = KHAN[1] if who == "khan" else LUKA_D
	if who != twin_turn:
		twin_turn = who
		sparks(act.pos + Vector2(0, -29), -PI * 0.5, PI, 14, 260.0, [Color(1, 1, 0.92), Color(1, 1, 0.92), col, dk], true, 0.35)   # 12-07：补成 4 色（sparks 取 pal[1..3]，3 色越界报错）
	if rng.randf() < 0.35:
		_add(act.pos + Vector2(rng.randf_range(-18, 18), -rng.randf_range(4, 46)), Vector2(rng.randf_range(-10, 10), -rng.randf_range(30, 60)), 0.5, col if rng.randf() < 0.6 else dk, 2.0, 0)
	w.tb_flush()
	cv.draw_set_transform(act.pos, 0.0, Vector2(1.0, g.combat.GROUND_Y))
	if canon.on():   # 整圈细线断成三段粗的，慢慢转
		for i in 3:
			var a3: float = now * 0.9 + TAU * float(i) / 3.0
			cv.draw_arc(Vector2.ZERO, 29.0, a3, a3 + 1.1, 7, Color(col, 0.7 + 0.2 * sin(now * 6.0)), 4.0)
	else:
		cv.draw_arc(Vector2.ZERO, 29.0, 0.0, TAU, 24, Color(col, 0.55 + 0.2 * sin(now * 6.0)), 2.0)
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 地面层：冰面 / 冻原 / 河道 / 沙河 / 沙痕 / 苗圃标记 / 花墓 / 场地标记
func _fin_ground(w, cv, now: float) -> void:
	_fin_tex()
	_will_lightpass(w, cv, now)
	_cimp_ground(cv, w, now)
	for it in cres_list.values():
		if not it[0].dead:
			ccanon.rings(self, w, it[0], now)   # 回荡的石环
	_cvoids_draw(w, cv, now, g.combat.GROUND_Y)
	_crifts_draw(w, cv, now)
	_vtrench_draw(w, cv, now)
	var gy: float = g.combat.GROUND_Y
	for id in fin_list.keys():
		var it: Array = fin_list[id]
		var e: Dictionary = it[0]
		if e.dead or absf(now - float(it[1])) > 0.2:
			continue
		match str(e.type):
			"will":
				var bz0 = e.get("blizz")
				if bz0 is Dictionary and now >= float(bz0.t0):
					_will_storm_ground(w, cv, e, bz0, now)   # 暴风雪（12-18 v9）：风雪区压暗 + 白化雾带
				_will_curtain_ground(w, cv, e, now)   # 三幕北侧雪幕
				for t in e.get("trees", []):
					if float(t.dead_t) > 0.0:
						# 银凇原址：地上一团冰白微光（叹息段安全列就是这些遗址）
						var q: Vector2 = t.orig
						cv.draw_texture_rect(ice_puff[0], Rect2(_snap(q - Vector2(30, 18)), Vector2(60, 36)), false, Color(1, 1, 1, 0.55 + 0.2 * sin(now * 3.0)))
			"cresson":
				# 检查点：地上一枚淡紫四瓣符印（低亮度）
				for p in e.get("cps", []):
					for k in 4:
						var ap: float = PI * 0.5 * float(k) + PI * 0.25
						var q3: Vector2 = p + Vector2(cos(ap), sin(ap) * gy) * 10.0
						w.tb_poly(PackedVector2Array([p, q3 + Vector2(cos(ap - 0.6), sin(ap - 0.6) * gy) * 8.0, p + Vector2(cos(ap), sin(ap) * gy) * 22.0, q3 + Vector2(cos(ap + 0.6), sin(ap + 0.6) * gy) * 8.0]), Color(LIL[1], 0.35))
				# 花印（招式余波的回声，docs/448 §8.2）：要开花的地方先留几片低亮花瓣，0.25 秒长出来，开花后 0.25 秒淡掉
				for mk in e.get("spill_marks", []):
					var mu: float = clampf((now - float(mk.t0)) / 0.25, 0.0, 1.0)
					var mf: float = clampf((float(mk.t1) + 0.25 - now) / 0.25, 0.0, 1.0)
					for q4 in mk.pts:
						for k in 3:
							_petal_dim(w, (q4[0] as Vector2) + Vector2(cos(float(q4[1]) + 2.1 * k), sin(float(q4[1]) + 2.1 * k) * gy) * 5.0, float(q4[1]) + 2.1 * float(k), (26.0 if k == 0 else 18.0) * mu, gy, 0.75 * mf)
			"khan":
				var cc = g.get_meta("twin_ctl") if g.has_meta("twin_ctl") else null
				var rv2 = cc.get("river", {}) if cc is Dictionary else {}
				if rv2 is Dictionary and not rv2.is_empty() and now <= float(rv2.until) + 0.5:
					# 流沙河：两王之间一条弯曲沙河（流动的沙纹贴图 + 往下游走的沙粒）
					var al3: float = clampf((now - (float(rv2.t0) - 1.0)) / 0.6, 0.0, 1.0) * clampf((float(rv2.until) + 0.5 - now) / 0.5, 0.0, 1.0)
					var pts3: Array = rv2.pts
					if not canon.on():   # 照原作那版在 twin_canon.ground 里画：哈兰倒下了也得把它画完
						for i in pts3.size() - 1:
							_band_tex(cv, sand_band, pts3[i], pts3[i + 1], 50.0, 0.8 * al3)
					if rng.randf() < 0.9 * al3:
						var si: int = rng.randi() % (pts3.size() - 1)
						var dd: Vector2 = ((pts3[si + 1] as Vector2) - (pts3[si] as Vector2))
						_add((pts3[si] as Vector2).lerp(pts3[si + 1], rng.randf()) + dd.orthogonal().normalized() * rng.randf_range(-40, 40), dd.normalized() * 120.0, 0.8, SANDC[rng.randi_range(0, 2)], 2.0, 0)
		for trk in ["trail0", "trail"]:
			var tr = e.get(trk)
			if not (tr is Dictionary):
				continue
			# 瞬身沙痕：下陷的暗沙带 + 两侧翻起的沙唇
			if canon.on():
				canon.land.track(tr)   # 和友伴犁出来的沟一样，twin_land.lanes 画
				continue
			var al4: float = clampf((float(tr.until) - now) / 0.4, 0.0, 1.0)
			_band_tex(cv, sand_band, tr.a, tr.b, 26.0, 0.9 * al4)
			var dv: Vector2 = ((tr.b as Vector2) - (tr.a as Vector2))
			var L4: float = dv.length()
			if L4 > 1.0:
				var nv: Vector2 = dv.orthogonal() / L4
				var x := 12.0
				while x < L4:
					for sg in [-1.0, 1.0]:
						_dune(w, (tr.a as Vector2) + dv / L4 * x + nv * 30.0 * sg, 6.0 * al4)
					x += 26.0
	_twin_canon(w, now, false)
	_will_canon(w, now, 0)
	_cres_canon(w, now, 0)
	_lead_canon(w, now, 0)
	_vine_canon(w, now, 0)
	_sham_canon(w, now, 0)
	_bld_canon(w, now, 0)


## 克雷松的眼、金带、竖缝、无根花、设施（themes/sami/mech/cresson_canon.gd），三层同下
func _cres_canon(w, now: float, layer: int) -> void:
	var e := {}
	for id in fin_list:
		var x: Dictionary = fin_list[id][0]
		if str(x.type) == "cresson" and not x.dead and absf(now - float(fin_list[id][1])) <= 0.2:
			e = x
	if e.is_empty() and not ccanon.busy():
		return
	match layer:
		0: ccanon.ground(self, w, e, now)
		1: ccanon.mid(self, w, e, now)
		_: ccanon.front(self, w, e, now)


## 木裂的荆棘、霜息、碑林、盔、黑水（themes/sami/mech/lead_canon.gd），三层同上
func _lead_canon(w, now: float, layer: int) -> void:
	var e := {}
	for id in fin_list:
		var x: Dictionary = fin_list[id][0]
		if str(x.type) == "lead" and not x.dead and absf(now - float(fin_list[id][1])) <= 0.2:
			e = x
	if e.is_empty() and not lcanon.busy():
		return
	match layer:
		0: lcanon.ground(self, w, e, now)
		1: lcanon.mid(self, w, e, now)
		_: lcanon.front(self, w, e, now)


## 雪祀的绳、枯枝、木桩、道标、雪浪、族树（themes/sami/mech/shaman_canon.gd），三层同上
func _sham_canon(w, now: float, layer: int) -> void:
	var es: Array = []
	for id in sham_list.keys():
		var it: Array = sham_list[id]
		if it[0].dead or absf(now - float(it[1])) > 0.2:
			sham_list.erase(id)
		else:
			es.append(it[0])
	if es.is_empty() and not scanon.busy():
		return
	match layer:
		0: scanon.ground(self, w, es, now)
		1: scanon.mid(self, w, es, now)
		_: scanon.front(self, w, es, now)


## 利刃、游荡者的黑潮、黑枪、斩光、亡魂、封冻的国度（themes/sami/mech/blade_canon.gd），三层同上
func _bld_canon(w, now: float, layer: int) -> void:
	var es: Array = []
	for id in blade_list.keys():
		var it: Array = blade_list[id]
		if it[0].dead or absf(now - float(it[1])) > 0.2:
			blade_list.erase(id)
		else:
			es.append(it[0])
	if es.is_empty() and not bcanon.busy() and g.mech("kingdom") == null:
		return
	match layer:
		0: bcanon.ground(self, w, es, now)
		1: bcanon.mid(self, w, es, now)
		_: bcanon.front(self, w, es, now)


## 藤蔓的藤臂、根、熔岩口、活性源石（themes/sami/mech/vine_canon.gd），三层同上；两只可能同场，一起交过去
func _vine_canon(w, now: float, layer: int) -> void:
	var es: Array = []
	for id in vine_list.keys():
		var it: Array = vine_list[id]
		if it[0].dead or absf(now - float(it[1])) > 0.2:
			vine_list.erase(id)
		else:
			es.append(it[0])
	if es.is_empty() and not vcanon.busy():
		return
	match layer:
		0: vcanon.ground(self, w, es, now)
		1: vcanon.mid(self, w, es, now)
		_: vcanon.front(self, w, es, now)


## 「萨米的意志」的冰凌、冰藤、寒风、星星眼（themes/sami/mech/will_canon.gd）：layer 0 = 预警下面，1 = 预警上面单位下面，2 = 单位上面。
## 它倒下以后还在飞的碎块、断开的藤照样画完
func _will_canon(w, now: float, layer: int) -> void:
	var e := {}
	for id in fin_list:
		var x: Dictionary = fin_list[id][0]
		if str(x.type) == "will" and not x.dead and absf(now - float(fin_list[id][1])) <= 0.2:
			e = x
	if e.is_empty() and not wcanon.busy():
		return
	match layer:
		0: wcanon.ground(self, w, e, now)
		1: wcanon.mid(self, w, e, now)
		_: wcanon.front(self, w, e, now)


## 双王照原作改的营旗、插地的兵器、雷、光柱、星、黑石、黑烟（themes/sami/mech/twin_canon.gd）。两位活着哪一位都由这里画一遍
func _twin_canon(w, now: float, top: bool) -> void:
	for id in fin_list:
		var e: Dictionary = fin_list[id][0]
		if e.dead or not str(e.type) in ["khan", "lion"] or absf(now - float(fin_list[id][1])) > 0.2:
			continue
		if canon.on():
			var c: Vector2 = g.bai.boss(e.type).center(e)
			if top:
				canon.front(self, w, c, now)
			else:
				canon.seen(c, now)
				canon.ground(self, w, c, now)
				if twarn.todo > 0:
					twarn.prep(self)   # 开打头一秒把各种预警的形状先算好
		return
	if canon.lingers(now) and canon.on():   # 两位都倒下了：营旗、插地的兵器、跑开的坐骑和没散完的烟照画完
		if top:
			canon.front(self, w, canon.last_center(), now)
		else:
			canon.ground(self, w, canon.last_center(), now)
	elif not top and canon.on():
		canon.get_ready(self)


## 预警结算爆点（ice_lance 冰凌另有坠冰；不伤人的出口 / 标记线不爆）。twin = 只放双王的：照原作那版在地面那一遍就放，
## 光柱、雷在 draw_air 里画，排在 _fin_front 前面，等到这里再放就晚一帧
func _land_bursts(twin := false) -> void:
	for t in g.warns:
		if not t.done or t.get("fx_burst", false) or str(t.get("skin", "")) != "sami_blade":
			continue
		var ow = t.get("owner")
		if twin and not (ow is Dictionary and str(ow.get("type", "")) in ["khan", "lion"]):
			continue
		t["fx_burst"] = true
		if not (ow is Dictionary):
			continue
		var ot: String = str(ow.get("type", ""))
		_tl("hit_t", "%s %s %s" % [ot, str(t.get("name", "")) if str(t.get("name", "")) != "" else "-", str(t.shape)])
		if not PAL.has(ot) or str(t.get("skin0", "")) in ["ice_lance", "will_pillar"] or float(t.get("dmg", 0.0)) <= 0.0:
			continue
		_warn_burst(t, ot)


## 顶层：物件 / 前沿 / 骑影 / 爆点
func _fin_front(w, cv, now: float) -> void:
	var gy: float = g.combat.GROUND_Y
	_land_bursts()
	for id in fin_list.keys():
		var it: Array = fin_list[id]
		var e: Dictionary = it[0]
		if e.dead or absf(now - float(it[1])) > 0.2:
			fin_list.erase(id)
			continue
		# 障碍：长冬冰柱（木裂）——从地里顶出 0.15 秒、到期碎掉
		for o in e.get("obst", []):
			if str(e.type) in ["will", "lead"]:
				continue   # will_canon._stakes / lead_canon._steles
			if not o.has("fx_t0"):
				o["fx_t0"] = now
				for i in 3:
					_icefog(o.pos + Vector2(rng.randf_range(-12, 12), 0), Vector2(rng.randf_range(-30, 30), -10), 0.6, 26.0, 0.7)
				# docs/429 第 5 项：出土火花删掉（长冬 = 冰柱 + 冰雾 + 碎块）
			var up: float = clampf((now - float(o.fx_t0)) / 0.15, 0.0, 1.0)
			var left: float = float(o.until) - now
			if left < 0.12 and not o.get("fx_brk", false):
				o["fx_brk"] = true
				embers(o.pos + Vector2(0, -20), 8, ICEL[1], 150.0, 300.0, 0.5, 5.0)
				embers(o.pos + Vector2(0, -20), 4, ICEL[3], 120.0, 300.0, 0.5, 5.0)
			var r: float = float(o.r)
			_ice_pillar(w, o.pos, 86.0 * up, r * 1.6)
		match str(e.type):
			"will":
				for t in e.get("trees", []):   # 银凇被砸碎；崩落是整棵倒下去再碎（will_canon._fells）
					if float(t.dead_t) > 0.0 and float(t.get("fx_dead", -1.0)) != float(t.dead_t):
						t["fx_dead"] = float(t.dead_t)
						if float(t.get("felled", -1.0)) != float(t.dead_t):
							wcanon.shatter(self, t.pos)
				var bz = e.get("blizz")
				if bz is Dictionary and now >= float(bz.t0):
					_blizzard(w, cv, e, bz, now)
			"khan":
				# 西营马鬃旗（哈兰）与东营刻度石（路加）：双王营地的标志物
				var sc0 = g.bai.boss(e.type)
				if sc0 != null and sc0.has_method("center"):
					var cp: Vector2 = sc0.center(e)
					if canon.on():
						canon.fervor(self, e, now)
					else:
						_standard(w, cp + Vector2(-380.0, 0.0), now)
						_scale_stone(w, cp + Vector2(380.0, 0.0))
			"lion":
				var sd = e.get("sundial")
				if sd is Dictionary and sd.has("a"):
					_sundial(w, cv, sd, now)
				var hg = e.get("hourglass")
				if hg is Dictionary and not canon.on():   # 照原作那版画在单位底下（_twin_low）
					_hourglass(w, hg, now)
		var ar2 = e.get("armies")
		if ar2 is Dictionary and now < float(ar2.t1) + 0.3:
			var k2: float = clampf((now - float(ar2.t0)) / 1.0, 0.0, 1.0)
			var cp2: Vector2 = e.get("fx_c", e.pos)
			if g.bai.boss(e.type) != null and g.bai.boss(e.type).has_method("center"):
				cp2 = g.bai.boss(e.type).center(e)
			for i in 6:
				var yy: float = cp2.y - 300.0 + 120.0 * float(i)
				var rp := Vector2(lerpf(cp2.x - 600.0, float(ar2.x) - 20.0, k2), yy)
				if _cav_on():
					w.tb_flush()
					_cav_spr(w, rp, 0.0, int(600.0 * k2 / CAV_STEP) + 3 * i)
				else:
					_runner_pose(w, "rider", rp, Vector2.RIGHT, now, 1.0, _runner_fr("rider", 0.0, float(ar2.t1) - now))
				_runner_pose(w, "beast", Vector2(lerpf(cp2.x + 600.0, float(ar2.x) + 20.0, k2), yy + 10.0), Vector2.LEFT, now, 1.0, _runner_fr("beast", 600.0 * k2, float(ar2.t1) - now))
	_draw_runners(w, now)
	if not cav_top.is_empty():
		_cav_front(w)
	leo.front(w)
	_cav_ink_draw(w, now)
	canon.veils_draw(w, now)
	_draw_spikes(w, now)
	_cimp_front(w, now)
	_vroots_draw(w, now)
	_draw_glows(now)
	_frozen_front(w)
	w.tb_flush()

## A1 雪地的几档颜色（docs/396 §14.1）
const A1_SH := Color(0.118, 0.204, 0.275)     # 接地影 / 裂缝深槽 #1E3446

const A1_LIT := Color(0.902, 0.949, 0.973)    # 积雪受光 #E6F2F8

const A1_MID := Color(0.569, 0.702, 0.761)    # 雪面中间调 #91B3C2

const A1_BACK := Color(0.369, 0.525, 0.635)   # 背光冷面 #5E86A2

var ptex := {}


## 冰屑：浅冰色方块（白 / 浅青 / 中蓝），往上往外飞、带重力落地（碎块贴图在 A1 雪上缩小后读成暗点，不用）
func _ice_bits(p: Vector2, n: int, power: float) -> void:
	var cols := [Color.WHITE, Color(0.84, 0.93, 0.98), Color(0.59, 0.84, 0.95), Color(0.25, 0.59, 0.81)]
	for i in n:
		var a: float = rng.randf_range(-PI, 0.0)
		var sp: float = rng.randf_range(120.0, 340.0) * power
		_add(p + Vector2(rng.randf_range(-20, 20), rng.randf_range(-30, 10)), Vector2(cos(a) * sp, sin(a) * sp * 0.8 - 80.0 * power), rng.randf_range(0.5, 0.8), cols[i % 4], rng.randf_range(6.0, 12.0), 3, 1000.0)


func _ptex2(v: int, li: int) -> Texture2D:
	var nm: String = "pillar2_%d_%d" % [v, li]
	if not ptex.has(nm):
		ptex[nm] = load("res://themes/sami/fx/will/%s.png" % nm)
	return ptex[nm]


func _pvar(p: Vector2) -> int:
	return absi(hash(Vector2i(int(p.x), int(p.y)))) % 2


## 冰柱簇 v2（静态对照 11-28 过审）：一大簇 + 小晶、三档明暗 + 白热棱、顶上压雪、根部翻土碎冰；2 种高度 × 5 档斜度，
## 按裂纹走向挑斜度（ang = 这一节裂纹的方向），ps = 支干小一档；贴图从地里往上顶：只露出上段 vis（底边贴地，贴图底下 8 格在地面以下）
func _pillar_draw(p: Vector2, ang: float, ps: float, vis_k: float, ys := 1.0, jit := 0.0, col := Color.WHITE) -> void:
	var li: int = clampi(int(roundf((cos(ang) * 0.3 + 0.3) / 0.15)), 0, 4)
	var tx: Texture2D = _ptex2(_pvar(p), li)
	var TW: float = float(tx.get_width())
	var TH: float = float(tx.get_height())
	var vis: float = floorf(clampf(vis_k, 0.0, 1.0) * TH)
	if vis < 1.0:
		return
	var hh: int = absi(hash(Vector2i(int(p.x) * 3, int(p.y) * 7)))
	var sc: float = ps * (0.66 + float(hh % 17) / 100.0)   # 节距 60–90，贴图原尺寸会挤成一堵墙；缩到 0.66–0.82
	var hgt: float = vis * PX * ys * sc
	var wd: float = roundf(TW * sc) * PX
	var dst := Rect2(_snap(Vector2(p.x - wd * 0.5 + jit, p.y + 8.0 * PX * sc - hgt)), Vector2(wd, roundf(hgt / PX) * PX))
	g.wcv.draw_texture_rect_region(tx, dst, Rect2(0, 0, TW, vis), col)


## ==== 克雷松「苗圃吞地」（11-28 用户：每只 Boss 一种主表现，概念图 fm_c3 / fm_c4）：苗圃 = 地面一块块被「无」吃掉，
## 露出淡紫星空；稳定设施周围一圈地面保持完好（洞边绕开设施）。判定照旧（国度 nursery）。画在 cresson_canon.gd，这里只留外形
const VOID_RIM := Color(0.86, 0.62, 1.0)     # 洞边淡紫光

const DEV_SAFE := 120.0                      # 设施周围保持完好的半径

## 洞的画面半径 = 判定 × 1.2，判定不动
const VIS_K := 1.2

var cvoids: Array = []   # 无之花被吃掉的扇区 [花心, 朝向, 半角, 长, 出生 t, 种子]


func _void_shape(k: Dictionary) -> void:
	var sd: int = absi(hash(Vector2i(int(k.pos.x), int(k.pos.y)))) % 9973
	k["fx_rs"] = _organic_rs(sd, 48)
	k["fx_sd"] = sd


## 有机外形：两三条低频正弦叠出大弧线，再加一点高频小锯齿（相邻点交替 + 哈希）
func _organic_rs(sd: int, n: int) -> Array:
	var p1: float = float(sd % 628) / 100.0
	var p2: float = float((sd / 7) % 628) / 100.0
	var p3: float = float((sd / 49) % 628) / 100.0
	var rs: Array = []
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var big: float = 0.13 * sin(2.0 * a + p1) + 0.09 * sin(3.0 * a + p2) + 0.05 * sin(5.0 * a + p3)
		var jag: float = (float(absi(hash(Vector2i(sd, i))) % 100) / 100.0 - 0.5) * 0.09 + (0.025 if i % 2 == 0 else -0.025)
		rs.append(0.92 + big + jag)
	return rs


func _void_pts(k: Dictionary, open: float, gy: float, devs: Array, scale := 1.0) -> PackedVector2Array:
	var rs: Array = k.fx_rs
	var n: int = rs.size()
	var c: Vector2 = k.pos
	var r: float = float(k.r) * open * scale
	var pts := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var q: Vector2 = c + Vector2(cos(a), sin(a) * gy) * r * float(rs[i])
		for d in devs:
			var dp: Vector2 = d.pos
			if c.distance_to(dp) < DEV_SAFE * 0.9:
				continue
			var s2 := 1.0
			while s2 > 0.1 and c.lerp(q, s2).distance_to(dp) < DEV_SAFE:
				s2 -= 0.1
			q = c.lerp(q, s2)
		pts.append(q)
	return pts


func _shift(pts: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q in pts:
		o.append(q + d)
	return o


func _shrink(pts: PackedVector2Array, c: Vector2, k: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q in pts:
		o.append(c + (q - c) * k)
	return o


## 条带的一条长边：a→b 沿线每 16 px 一个点，往 side（+1 / −1）一侧偏 hw × 0.82–1.18（按 sd 哈希起伏，内外层同一套起伏）
func _strip_edge(a: Vector2, d: Vector2, L: float, hw: float, sd: int, side: float) -> PackedVector2Array:
	var nv: Vector2 = d.orthogonal() * side
	var n: int = maxi(4, int(L / 16.0))
	var o := PackedVector2Array()
	for i in n + 1:
		var j: float = 0.82 + float(absi(hash(Vector2i(sd + (0 if side > 0.0 else 9), i))) % 36) / 100.0
		o.append(a + d * L * float(i) / float(n) + nv * hw * j)
	return o


## 条带外形：上沿 a→b、b 端半圆、下沿 b→a、a 端半圆
func _strip_poly(a: Vector2, d: Vector2, L: float, hw: float, sd: int) -> PackedVector2Array:
	var nv: Vector2 = d.orthogonal()
	var poly: PackedVector2Array = _strip_edge(a, d, L, hw, sd, 1.0)
	var b: Vector2 = a + d * L
	for i in range(1, 6):
		var t: float = PI * 0.5 - PI * float(i) / 6.0
		poly.append(b + (d * cos(t) + nv * sin(t)) * hw)
	var bot: PackedVector2Array = _strip_edge(a, d, L, hw, sd, -1.0)
	for i in range(bot.size() - 1, -1, -1):
		poly.append(bot[i])
	for i in range(1, 6):
		var t: float = -PI * 0.5 - PI * float(i) / 6.0
		poly.append(a + (d * cos(t) + nv * sin(t)) * hw)
	return poly


## 安全点（回荡落点 r60，12-03）：一块亮的不规则雪斑（受光冷白 + 中间调雪，边缘噪声起伏），接地一圈断续亮边 + 外侧淡冷影，
## 按 k 从中心长满（0.2 秒）后轻轻呼吸——读「站这里」，不是圈
func _safe_patch(w, cv, t: Dictionary, k: float, sd: int) -> void:
	var gy: float = g.combat.GROUND_Y
	var p: Vector2 = t.pos
	var r: float = float(t.r) * clampf(k * 5.0, 0.2, 1.0) * (1.0 + 0.03 * sin(g.t * 5.0))
	var N := 20
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var rim: Array = []
	for i in N:
		var a: float = TAU * float(i) / float(N)
		var hs: int = absi(hash(Vector2i(sd + 41, i)))
		var rr: float = r * (0.82 + 0.3 * float(hs % 100) / 100.0)
		var q: Vector2 = p + Vector2(cos(a), sin(a) * gy) * rr
		rim.append(q)
		outer.append(_snap(p + Vector2(cos(a), sin(a) * gy) * (rr + 8.0)))
		inner.append(_snap(p + Vector2(cos(a), sin(a) * gy) * rr * 0.6 + Vector2(-4, -2)))
	w.tb_polygon(outer, Color(0.3, 0.36, 0.5, 0.35))
	var body := PackedVector2Array()
	for q in rim:
		body.append(_snap(q))
	w.tb_polygon(body, Color(0.82, 0.87, 0.95, 0.92))
	w.tb_polygon(inner, Color(0.97, 0.99, 1.0, 0.95))
	for i in N:
		if absi(hash(Vector2i(sd + 43, i))) % 5 == 0:
			continue
		w.tb_line(_snap(rim[i]), _snap(rim[(i + 1) % N]), Color(1, 1, 1, 0.95), 2.0)
	w.tb_flush()


## 无之花：结算后扇区被吃成花瓣形的洞，0.9 秒再合上（cresson_canon.petal_hole）
func cres_petal_void(c: Vector2, ang: float, half: float, r: float) -> void:
	cvoids.append([c, ang, half, r, g.t, absi(hash(Vector2i(int(c.x * 3.0 + ang * 100.0), int(c.y)))) % 9973])


func _cvoids_draw(w, cv, now: float, gy: float) -> void:
	var keep: Array = []
	for v in cvoids:
		var age: float = now - float(v[4])
		if age > 1.1:
			continue
		keep.append(v)
		var open: float = clampf(age / 0.18, 0.0, 1.0) * clampf((1.1 - age) / 0.4, 0.0, 1.0)
		if open <= 0.02:
			continue
		ccanon.petal_hole(self, w, v, open, now)
	cvoids = keep

## 双击 / 回荡·双击 / 裂隙：「空间被切开」（参照 bs_c1）。预警 = 一道暗色缝沿线撕开（品红细亮边，越来越宽）；
## 结算 = 整条裂口张开（黑紫裂口 + 品红亮边 + 里面星点），0.45 秒后合上；张开时两侧崩出碎屑
var crifts: Array = []   # [起点, 方向角, 长, 半宽, 出生 t, 种子]

const RIFT_EDGE := Color(1.0, 0.42, 0.86)

const RIFT_IN := Color(0.12, 0.05, 0.2)


func _rift_pts(a: Vector2, d: Vector2, L: float, hw: float, sd: int) -> PackedVector2Array:
	var nv := d.orthogonal()
	var n: int = maxi(6, int(L / 26.0))
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in n + 1:
		var f: float = float(i) / float(n)
		var tp: float = pow(sin(PI * clampf(f, 0.0, 1.0)), 0.6)
		var j1: float = 0.6 + float(absi(hash(Vector2i(sd, i))) % 60) / 100.0
		var j2: float = 0.6 + float(absi(hash(Vector2i(sd + 9, i))) % 60) / 100.0
		var zig: float = (float(absi(hash(Vector2i(sd + 3, i))) % 100) / 100.0 - 0.5) * hw * 0.8
		var q: Vector2 = a + d * L * f + nv * zig
		top.append(q + nv * hw * tp * j1)
		bot.append(q - nv * hw * tp * j2)
	var poly := PackedVector2Array(top)
	for i in range(n, -1, -1):
		poly.append(bot[i])
	return poly


func _rift_warn(w, t: Dictionary, k: float, sd: int) -> void:
	var a: Vector2 = t.pos
	var d := Vector2.from_angle(float(t.ang))
	var L: float = float(t.len) * clampf(k * 1.4, 0.0, 1.0)
	if L < 4.0:
		return
	var hw: float = float(t.wid) * (0.12 + 0.3 * k)
	var poly: PackedVector2Array = _rift_pts(a, d, L, hw, sd)
	w.tb_polygon(poly, RIFT_EDGE.lerp(Color.WHITE, 0.2))
	w.tb_polygon(_rift_pts(a, d, L, hw * 0.55, sd), RIFT_IN)
	w.tb_flush()
	if rng.randf() < 0.5:
		_add(a + d * L, Vector2(rng.randf_range(-40, 40), rng.randf_range(-60, -10)), 0.3, RIFT_EDGE, 4.0, 3, 0.0)


func cres_rift(t: Dictionary, cut := true) -> void:   # cut = false：裂口由 cresson_canon 连成一条画，这里只崩碎屑
	if cut:
		crifts.append([t.pos, float(t.ang), float(t.len), float(t.wid), g.t, absi(hash(Vector2i(int(t.pos.x), int(t.pos.y)))) % 9973])
	var d := Vector2.from_angle(float(t.ang))
	for i in 10:
		var q: Vector2 = (t.pos as Vector2) + d * float(t.len) * rng.randf()
		_add(q, d.orthogonal() * rng.randf_range(-160, 160) + Vector2(0, -rng.randf_range(40, 120)), rng.randf_range(0.4, 0.6), [A1_LIT, RIFT_EDGE, Color(0.3, 0.22, 0.42)][i % 3], rng.randf_range(5.0, 9.0), 3, 700.0)


func _crifts_draw(w, cv, now: float) -> void:
	var keep: Array = []
	for r in crifts:
		var age: float = now - float(r[4])
		if age > 0.6:
			continue
		keep.append(r)
		var open: float = clampf(age / 0.06, 0.0, 1.0) * clampf((0.6 - age) / 0.25, 0.0, 1.0)
		var a: Vector2 = r[0]
		var d := Vector2.from_angle(float(r[1]))
		var L: float = r[2]
		var hw: float = float(r[3]) * (0.4 + 0.9 * open)
		var sd: int = r[5]
		var outer: PackedVector2Array = _rift_pts(a, d, L, hw, sd)
		var inner: PackedVector2Array = _rift_pts(a, d, L, hw * 0.72, sd)
		var gt: Texture2D = _glow_tex()
		var m: Vector2 = a + d * L * 0.5
		w.tb_polygon(outer, RIFT_EDGE)
		w.tb_polygon(inner, RIFT_IN)
		w.tb_flush()
		var ns: int = int(L / 14.0)
		for i in ns:
			var hs: int = absi(hash(Vector2i(sd + 41, i)))
			var q: Vector2 = a + d * L * (float(hs % 1000) / 1000.0) + d.orthogonal() * (float((hs / 1000) % 100) / 100.0 - 0.5) * hw * 0.8
			if Geometry2D.is_point_in_polygon(q, inner):
				var tw: float = 0.5 + 0.5 * sin(now * 9.0 + float(hs % 31))
				cv.draw_rect(Rect2(_snap(q), Vector2(2, 2) * (2.0 if hs % 5 == 0 else 1.0)), Color(1, 0.95, 1, 0.5 + 0.5 * tw))
	crifts = keep


## 设施脚下一座没被吃掉的雪岛：不规则雪面 + 北侧受光雪唇 + 洞边淡紫亮线（设施画在它上面）
func _void_island(w, p: Vector2, open: float, gy: float, rr: float) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a: float = TAU * float(i) / 16.0
		var j: float = 0.88 + float(absi(hash(Vector2i(int(p.x) + i, int(p.y)))) % 24) / 100.0
		pts.append(_snap(p + Vector2(cos(a), sin(a) * gy) * rr * j))
	var sh := PackedVector2Array()
	for q in pts:
		sh.append(q + Vector2(0, 8))
	w.tb_polygon(sh, A1_SH)   # 雪岛侧壁（往下露一截）
	w.tb_polygon(pts, Color(0.76, 0.85, 0.9))
	for i in pts.size():
		var a0: Vector2 = pts[i]
		var a1: Vector2 = pts[(i + 1) % pts.size()]
		w.tb_line(a0 + Vector2(0, 8), a1 + Vector2(0, 8), Color(VOID_RIM, 0.8 * open), 4.0)
		if a0.y < p.y:
			w.tb_line(a0, a1, A1_LIT, 4.0)
	w.tb_flush()

## ---- 闪现落地内爆（fm_c4）：0.16 秒后落点抛出雪 / 岩块，地上一层淡紫放射光只画在地面层（压在队伍之下，不遮人）。
## 原作落地是缝里撑开一只球（cresson_canon._lands）：不立晶刺，刺会把睁眼挡住
var cimps: Array = []   # [位置, 出生 t, r]，抛过雪块以后多一格


func cres_implode(c: Vector2, r: float) -> void:
	cimps.append([c, g.t, r])


func _cimp_ground(cv, w, now: float) -> void:
	var gt: Texture2D = _glow_tex()
	var gy: float = g.combat.GROUND_Y
	for ci in cimps:
		var age: float = now - float(ci[1]) - 0.16
		if age < 0.0 or age > 0.6:
			continue
		var c: Vector2 = ci[0]
		var k: float = 1.0 - age / 0.6
		var L: float = float(ci[2]) * (0.5 + 0.5 * clampf(age / 0.12, 0.0, 1.0))
		var gsz := Vector2(L * 1.6, L * 1.6 * gy)
		cv.draw_texture_rect(gt, Rect2(((c - gsz * 0.5) / PX).floor() * PX, gsz), false, Color(0.86, 0.75, 1.0, 0.32 * k))   # 照地光（不计）
		# docs/429 第 5 项：地面放射光三角删掉
	w.tb_flush()


func _cimp_front(w, now: float) -> void:
	var keep: Array = []
	for ci in cimps:
		var age: float = now - float(ci[1])
		if age > 0.95:
			continue
		keep.append(ci)
		var c: Vector2 = ci[0]
		if age < 0.16:
			continue
		var u: float = age - 0.16
		if ci.size() < 4:
			ci.append(true)
			for i in 16:
				var a: float = rng.randf_range(-PI, 0.0)
				var sp: float = rng.randf_range(160.0, 360.0)
				_add(c + Vector2(rng.randf_range(-20, 20), -10), Vector2(cos(a) * sp, sin(a) * sp * 0.7 - 120.0), rng.randf_range(0.5, 0.8), [A1_LIT, A1_MID, Color(0.24, 0.2, 0.3), Color(0.36, 0.3, 0.42)][i % 4], rng.randf_range(7.0, 13.0), 3, 1000.0)
			glows.append([c + Vector2(0, -20), now, 120.0])
	cimps = keep
	w.tb_flush()

## ==== 雪祀两只：画面整个在 themes/sami/mech/shaman_canon.gd（docs/448 §15），这里只记在场的是哪几只
var sham_list := {}


func shaman_draw(e: Dictionary) -> void:
	sham_list[int(e.id)] = [e, g.t]


## ==== 藤蔓「根须钻地」（11-28 用户：每只 Boss 一种主表现，概念图 fm_v1）：致幻缠绕的 S 形路线 = 雪下一道隆起的拱痕
## 从藤蔓脚下往队长追过去（拱顶受光雪 + 背光冷面 + 顶上裂开露出土和熔红缝），结算时整条拱痕破土：根须一根根顶出来，
## 土块 / 冰块 / 木屑往外飞，地上留一道翻开的土沟（边上熔红余烬），最前端那一下最大。判定照旧（6 段直线，一条只挨一下）
const SOIL := [Color(0.13, 0.085, 0.06), Color(0.3, 0.2, 0.13), Color(0.45, 0.31, 0.2)]

const ROOT := [Color(0.1, 0.065, 0.05), Color(0.33, 0.22, 0.15), Color(0.52, 0.37, 0.24)]

const EMBER := Color(1.0, 0.5, 0.18)

var vroots: Array = []    # [位置, 出生 t, 高, 弯, 粗]

var vtrench: Array = []   # [a, b, 出生 t, 宽]


func _vtrench_draw(w, cv, now: float) -> void:
	if vtrench.is_empty():
		return
	var gt: Texture2D = _glow_tex()
	var keep: Array = []
	for tr in vtrench:
		var age: float = now - float(tr[2])
		if age > 1.6:
			continue
		keep.append(tr)
		var al: float = clampf((1.6 - age) / 0.6, 0.0, 1.0)
		var a: Vector2 = tr[0]
		var b: Vector2 = tr[1]
		var nv: Vector2 = (b - a).orthogonal().normalized()
		var hw: float = float(tr[3]) * 0.5
		w.tb_poly(PackedVector2Array([_snap(a + nv * (hw + 4.0)), _snap(b + nv * (hw + 4.0)), _snap(b - nv * (hw + 4.0)), _snap(a - nv * (hw + 4.0))]), Color(A1_LIT, 0.8 * al))   # 翻起的雪唇
		w.tb_poly(PackedVector2Array([_snap(a + nv * hw), _snap(b + nv * hw), _snap(b - nv * hw), _snap(a - nv * hw)]), Color(SOIL[1], al))
		w.tb_poly(PackedVector2Array([_snap(a + nv * hw * 0.4), _snap(b + nv * hw * 0.4), _snap(b - nv * hw * 0.4), _snap(a - nv * hw * 0.4)]), Color(SOIL[0], al))
		w.tb_line(_snap(a), _snap(b), Color(EMBER, al * (0.5 + 0.5 * sin(now * 14.0 + a.x))), 2.0)   # 土沟底熔红缝
		if age < 0.5:
			var m: Vector2 = (a + b) * 0.5
			cv.draw_texture_rect(gt, Rect2(((m - Vector2(50, 28)) / PX).floor() * PX, Vector2(100, 56)), false, Color(1.0, 0.55, 0.3, 0.22 * (1.0 - age / 0.5)))
	vtrench = keep
	w.tb_flush()


## 根须：0.1 秒从土里顶出（弯着往上长），停 0.35 秒，0.4 秒缩回土里；深色描边 + 木身 + 受光面（左上）+ 熔红节
func _vroots_draw(w, now: float) -> void:
	var keep: Array = []
	for r in vroots:
		var age: float = now - float(r[1])
		if age > 0.9:
			continue
		keep.append(r)
		if age < 0.0:
			continue
		var up: float = clampf(age / 0.1, 0.0, 1.0)
		up = 1.0 - (1.0 - up) * (1.0 - up)
		if age > 0.45:
			up *= clampf(1.0 - (age - 0.45) / 0.4, 0.0, 1.0)
		var H: float = float(r[2]) * up
		if H < 3.0:
			continue
		var p: Vector2 = r[0]
		var bend: float = float(r[3])
		var W: float = float(r[4])
		var n := 6
		var lp := PackedVector2Array()
		var rp := PackedVector2Array()
		for i in n + 1:
			var f: float = float(i) / float(n)
			var c: Vector2 = p + Vector2(bend * H * f * f, -H * f)
			var hw: float = W * 0.5 * (1.0 - f * 0.85)
			lp.append(c + Vector2(-hw, 0))
			rp.append(c + Vector2(hw, 0))
		var outl := PackedVector2Array()
		var body := PackedVector2Array()
		var lit := PackedVector2Array()
		for i in n + 1:
			outl.append(lp[i] + Vector2(-3, 0))
			body.append(lp[i])
			lit.append(lp[i])
		for i in range(n, -1, -1):
			outl.append(rp[i] + Vector2(3, 0))
			body.append(rp[i])
			lit.append(lp[i].lerp(rp[i], 0.4))
		w.tb_polygon(outl, ROOT[0])
		w.tb_polygon(body, ROOT[1])
		w.tb_polygon(lit, ROOT[2])
		for i in [2, 4]:
			w.tb_line(_snap(lp[i].lerp(rp[i], 0.3)), _snap(lp[i].lerp(rp[i], 0.7)), EMBER, 2.0)
		w.tb_quad(_snap(p + Vector2(-W, -2)), _snap(p + Vector2(W, -2)), _snap(p + Vector2(W * 0.8, 4)), _snap(p + Vector2(-W * 0.8, 4)), SOIL[0])   # 根脚翻开的土
	vroots = keep
	w.tb_flush()


## ==== 藤蔓两只：画面整个在 themes/sami/mech/vine_canon.gd（docs/448 §14），这里只记在场的是哪几只
var vine_list := {}


func vine_draw(e: Dictionary) -> void:
	vine_list[int(e.id)] = [e, g.t]


## ==== 意志新判定三项（11-28 协调人，fm_w3 / fm_w4）：雪浪 = 整块往前滚的积雪墙；暴风雪 = 横向狂风雪带（压暗 + 飞雪条纹 + 冰屑，半场边界一眼看清）；
## 三幕北侧雪幕 = 持续雪墙 / 白雾，边界清楚。银凇阴影里断开（安全）
func _will_arena(e: Dictionary) -> Dictionary:
	var sc = g.bai.boss("will")
	return {"n": float(sc._north(e)), "s": float(sc._south(e)), "c": sc.center(e) as Vector2, "ar": float(sc._ar(e))}


func _tree_shade(e: Dictionary, x: float, y: float) -> bool:
	for t2 in e.get("trees", []):
		if float(t2.dead_t) <= 0.0 and absf(x - (t2.pos as Vector2).x) < 46.0 and y > (t2.pos as Vector2).y:
			return true
	return false


## 暴风雪地面层（12-18 v9，用户：要像暴风雪、有范围感）：风雪区里铺冷暗雾团（压暗）+ 顺风快漂的长条白雾带（白化），
## 前沿一带渐淡成软边；只画在风雪区（起点 → 前沿）里。元素：压暗 / 飞雪 / 前沿雪墙（后两者在顶层 _blizzard）
func _will_storm_ground(w, cv, e: Dictionary, bz: Dictionary, now: float) -> void:
	var st: Array = g.bai.boss("will").bz_state(bz, now)
	var fr: float = float(st[0])
	var al: float = float(st[1])
	if fr < 4.0 or al <= 0.0:
		return
	var sd: float = float(bz.dir)
	var x0: float = float(bz.x0)
	var yn: float = float(bz.yn)
	var ys: float = float(bz.ys)
	var gt: Texture2D = _glow_tex()
	var vr: Rect2 = w.view_rect(40.0)
	var sp := 140.0
	var base: float = now * 70.0
	var iy := 0
	var yy: float = yn
	while yy < ys:
		var bi: float = base + float(iy) * 53.0
		var k0: int = floori(-bi / sp) - 2
		for k in range(k0, k0 + int((fr + sp * 3.0) / sp) + 1):
			var hs: int = absi(hash(Vector2i(k, iy)))
			var pu: float = float(k) * sp + bi + float(hs % 50) - 25.0
			if pu < -sp or pu > fr + 60.0:
				continue
			var py: float = yy + float((hs / 60) % 40) - 20.0 + sin(now * 0.9 + float(hs % 7)) * 8.0
			var edge: float = clampf((fr + 40.0 - pu) / 150.0, 0.0, 1.0) * clampf((pu + 90.0) / 90.0, 0.0, 1.0)
			var sz: float = 280.0 + float(hs % 120)
			var px: float = x0 + sd * pu
			var rc := Rect2(_snap(Vector2(px - sz * 0.5, py - sz * 0.32)), Vector2(sz, sz * 0.64))
			if vr.intersects(rc):
				cv.draw_texture_rect(gt, rc, false, Color(0.09, 0.13, 0.25, 0.5 * edge * al))
		yy += sp * 0.55
		iy += 1
	# 白化：顺风快漂的长条白雾带
	var H: float = ys - yn
	for i in 40:
		var hm: int = absi(hash(Vector2i(i, 6131)))
		var lm: float = 220.0 + float(hm % 200)
		var per: float = float(bz.len) + lm
		var pu2: float = fposmod(float(hm % 1000) / 1000.0 * per + now * (300.0 + float((hm >> 4) % 160)), per) - lm * 0.5
		var k2: float = clampf((fr - pu2 - lm * 0.5) / 80.0, 0.0, 1.0) * clampf((pu2 + lm * 0.5) / 80.0, 0.0, 1.0)   # 整条雾带都在风雪区里才画（不探出前沿）
		if k2 <= 0.0:
			continue
		var py2: float = yn + float((hm >> 10) % 1000) / 1000.0 * H
		var px2: float = x0 + sd * pu2
		var rc2 := Rect2(_snap(Vector2(px2 - lm * 0.5, py2 - 14.0)), Vector2(lm, 30.0))
		if vr.intersects(rc2):
			cv.draw_texture_rect(gt, rc2, false, Color(0.88, 0.93, 1.0, 0.24 * al * k2))


## 雪幕 v2：北 1/3 一堵白雾雪墙——雾从边界往北越来越浓（几排柔边白雾团，越北越浓），雾里斜飘雪；边界一排翻滚大雪团 + 宽冷影
var _cs_tab: Array = []   # 雪幕里斜飘雪每一片不变的部分：[横向位置, 横向快慢, 竖向位置, 竖向快慢]


func _will_curtain_ground(w, cv, e: Dictionary, now: float) -> void:
	if int(e.get("gates_passed", 0)) < 2:
		return
	var ar_d: Dictionary = _will_arena(e)
	var cy: float = float(ar_d.n) + (float(ar_d.s) - float(ar_d.n)) / 3.0
	var cx: float = (ar_d.c as Vector2).x
	var x0: float = cx - float(ar_d.ar) * 3.0
	var x1: float = cx + float(ar_d.ar) * 3.0
	var gt: Texture2D = _glow_tex()
	var vr: Rect2 = w.view_rect(160.0)   # 雪幕铺满整个场地：屏幕外的不算也不画（docs/50 §54.20）
	var vx0: float = vr.position.x
	var vy0: float = vr.position.y
	var vx1: float = vr.end.x
	var vy1: float = vr.end.y
	# 边界下沿宽冷影（柔边，贴着雾墙脚）
	var xs: float = x0
	while xs < x1:
		if xs > vx0 and xs < vx1 and cy > vy0 and cy < vy1 and not _tree_shade(e, xs, cy):
			cv.draw_texture_rect(gt, Rect2(_snap(Vector2(xs - 90.0, cy - 14.0)), Vector2(180, 44)), false, Color(0.2, 0.3, 0.42, 0.35))
		xs += 70.0
	for row in 6:
		var ry: float = cy - 30.0 - float(row) * 70.0
		var al: float = 0.16 + 0.07 * float(row)   # 12-16 协调人：三幕雾太白、画面发灰看不清 → 雾墙压一档（原 0.3 + 0.12·排，最北 0.9）
		var xx: float = x0 + fposmod(now * (20.0 + 6.0 * float(row)) + float(row) * 41.0, 120.0)
		while xx < x1:
			var hs: int = absi(hash(Vector2i(int(xx / 120.0), row)))
			var px: float = xx + float(hs % 40) - 20.0
			var py: float = ry + float((hs / 40) % 30) - 15.0
			var s: float = 260.0 + float(hs % 100)
			if px + s * 0.5 < vx0 or px - s * 0.5 > vx1 or py + s * 0.3 < vy0 or py - s * 0.3 > vy1:
				xx += 120.0
				continue
			var tk: float = 0.35 if _tree_shade(e, px, cy - 1.0) and row < 2 else 1.0
			cv.draw_texture_rect(gt, Rect2(_snap(Vector2(px - s * 0.5, py - s * 0.3)), Vector2(s, s * 0.6)), false, Color(0.84, 0.9, 0.98, al * tk))
			xx += 120.0
	# 雾里斜飘雪
	var top: float = cy - 460.0
	if _cs_tab.is_empty():
		var b0 := PackedFloat64Array()
		var b1 := PackedFloat64Array()
		var b2 := PackedFloat64Array()
		var b3 := PackedFloat64Array()
		for i in 300:
			var hs2: int = absi(hash(Vector2i(i, 6113)))
			b0.append(float(hs2 % 2000) / 2000.0)
			b1.append(140.0 + float(hs2 % 80))
			b2.append(float((hs2 / 2000) % 1000) / 1000.0)
			b3.append(70.0 + float(hs2 % 40))
		_cs_tab = [b0, b1, b2, b3]
	var su: PackedFloat64Array = _cs_tab[0]
	var sx: PackedFloat64Array = _cs_tab[1]
	var sv: PackedFloat64Array = _cs_tab[2]
	var sy: PackedFloat64Array = _cs_tab[3]
	for i in 300:
		var px2: float = x0 + fposmod(su[i] * (x1 - x0) + now * sx[i], x1 - x0)
		if px2 < vx0 or px2 > vx1:
			continue
		var py2: float = top + fposmod(sv[i] * (cy - top) + now * sy[i], cy - top)
		if py2 < vy0 or py2 > vy1 or _tree_shade(e, px2, py2):
			continue
		w.tb_line(_snap(Vector2(px2, py2)), _snap(Vector2(px2 + 12.0, py2 + 7.0)), Color(1, 1, 1, 0.6), 2.0)
	w.tb_flush()


func _will_curtain_front(w, cv, e: Dictionary, now: float) -> void:
	if int(e.get("gates_passed", 0)) < 2:
		return
	_fin_tex()
	if e.get("aval") is Dictionary:
		_av_last = e.aval
	var ar_d: Dictionary = _will_arena(e)
	var cy: float = float(ar_d.n) + (float(ar_d.s) - float(ar_d.n)) / 3.0
	var x: float = (ar_d.c as Vector2).x - float(ar_d.ar) * 3.0
	var x1: float = (ar_d.c as Vector2).x + float(ar_d.ar) * 3.0
	var col := 0
	var vr: Rect2 = w.view_rect(220.0)
	while x <= x1:
		var hj: int = absi(hash(Vector2i(col, 733)))
		if x < vr.position.x or x > vr.end.x:
			x += 60.0 + float(hj % 20)
			col += 1
			continue
		var roll: float = sin(now * 2.0 + float(col) * 0.7)
		var yy: float = cy + 8.0 * sin(x * 0.03 + now * 1.4)
		if not _tree_shade(e, x, yy - 1.0) and not _aval_gap(x, yy):   # 12-16 协调人：雪崩冲过雪幕边界处断开（雪团在地面层，雪幕边界在顶层会盖住它）
			for rr in 2:
				var sz: float = (130.0 + float(hj % 50)) * (1.0 - 0.25 * float(rr)) * (1.0 + 0.08 * roll)
				var oy: float = -sz * (0.55 + 0.35 * float(rr)) - 6.0 * roll
				cv.draw_texture_rect(snow_puff, Rect2(_snap(Vector2(x - sz * 0.5 + 20.0 * float(rr), yy + oy)), Vector2(sz, sz * 0.75)), false, Color(0.9, 0.94, 1.0, 0.75))
		x += 60.0 + float(hj % 20)
		col += 1

## ==== 利刃 v3（协调人 11-28）：大横斩刀带扫过后残留 0.35 秒再碎散、地上留弧形斩痕 1.5 秒；旋身斩 = 一整圈刀带；三段突进留黑色残影 + 斩痕；
## 猎斩 = 贴地飞行的窄斩波；国度 = 成团墨状黑雾（大团缓慢翻涌、边缘烟丝），不再格子短线
var barcs: Array = []   # 地上弧形斩痕 [圆心, a0, a1, R, 出生 t]

## 刀带（大横斩 / 收尾斩 / 旋身斩共用）：half = 半张角（旋身斩 PI = 一整圈），sweep = 扫过用时
var slash_px := {}   # 帧条名 → Texture2D（fx/blade/*.png，7 帧横排）

var glow_px: Texture2D


## 像素照地光：三档台阶 + 棋盘抖动边（不用大面积平滑渐变），16×16，按 4 世界像素一格画
func _glow_px_tex() -> Texture2D:
	if glow_px == null:
		var n := 16
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for j in n:
			for i in n:
				var d: float = Vector2(float(i) + 0.5 - n * 0.5, float(j) + 0.5 - n * 0.5).length() / (n * 0.5)
				var a := 0.0
				if d < 0.4:
					a = 0.9
				elif d < 0.62:
					a = 0.55 if (i + j) % 2 == 0 or d < 0.5 else 0.9
				elif d < 0.85:
					a = 0.3 if (i + j) % 2 == 0 else 0.0
				elif d < 1.0:
					a = 0.3 if (i + j) % 4 == 0 else 0.0
				img.set_pixel(i, j, Color(1, 1, 1, a))
		glow_px = ImageTexture.create_from_image(img)
	return glow_px


func _slash_tex(nm: String) -> Texture2D:
	if not slash_px.has(nm):
		slash_px[nm] = load("res://themes/sami/fx/blade/%s.png" % nm)
	return slash_px[nm]

## 12-03 协调人（利刃大斩 + 小斩）：同一套斩击帧条换成墨棕 / 雪灰（不要红色激光感）。帧条只有 7 种颜色，按色逐一换：
## 近黑 → 墨黑、暗紫黑 → 墨、暗红褐 → 深棕、血红 → 墨棕、亮红 → 雪灰、橙白 → 浅雪、白 → 雪白
var SLASH_INK := {
	Color8(6, 3, 8): Color8(8, 6, 5), Color8(16, 9, 15): Color8(24, 18, 13), Color8(38, 14, 20): Color8(56, 40, 28),
	Color8(150, 18, 24): Color8(104, 76, 54), Color8(232, 52, 38): Color8(160, 158, 156), Color8(255, 196, 150): Color8(208, 210, 214),
	Color8(255, 246, 232): Color8(238, 241, 245),
}


func _slash_tex_ink(nm: String) -> Texture2D:
	while not _slash_ink_step(nm):
		pass
	return slash_px.get(nm + "#ink")


var _ink_job := {}   # 换色换到一半：帧条名 → [像素, 下一个, 宽, 高, 颜色 → 换成哪个]
const INK_STEP := 60000   # 一步换多少个像素（约 2 毫秒）


## 一步换一段像素；整张好了（或没有这张图）返回 true
func _slash_ink_step(nm: String) -> bool:
	var key: String = nm + "#ink"
	if slash_px.has(key):
		return true
	if not _ink_job.has(nm):
		var src: Texture2D = _slash_tex(nm)
		if src == null:
			return true
		var img: Image = src.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_ink_job[nm] = [img.get_data().to_int32_array(), 0, img.get_width(), img.get_height(), {}]
		return false
	var job: Array = _ink_job[nm]
	var px: PackedInt32Array = job[0]
	var memo: Dictionary = job[4]   # 整张只有 7 种颜色，每种只比一次
	var i1: int = mini(int(job[1]) + INK_STEP, px.size())
	for i in range(int(job[1]), i1):
		var v: int = px[i]
		if v != 0:
			if not memo.has(v):
				memo[v] = _ink_of(v)
			px[i] = memo[v]
	job[0] = px
	job[1] = i1
	if i1 < px.size():
		return false
	slash_px[key] = ImageTexture.create_from_image(Image.create_from_data(job[2], job[3], false, Image.FORMAT_RGBA8, px.to_byte_array()))
	_ink_job.erase(nm)
	return true


## 一个像素（RGBA8 按小端存成的整数）换成 SLASH_INK 里最接近的那种颜色，透明度不动
func _ink_of(v: int) -> int:
	var al: int = (v >> 24) & 255
	if al == 0:
		return v
	var c := Color8(v & 255, (v >> 8) & 255, (v >> 16) & 255)
	var best: Color = c
	var bd := 9.0
	for k in SLASH_INK:
		var d: float = absf(c.r - k.r) + absf(c.g - k.g) + absf(c.b - k.b)
		if d < bd:
			bd = d
			best = SLASH_INK[k]
	return best.r8 | (best.g8 << 8) | (best.b8 << 16) | (al << 24)


## 刀带（大横斩 r300 / 收尾斩 r180 / 旋身斩一整圈 r200）：像素手绘 7 帧斩击帧条（tools: slashpix_gen.py），1 美术格 = 2 世界像素；
## 帧时：起光 → 扫 45% → 扫 85% →（扫完）满弧爆亮 0.08 秒 → 残留到 sweep+0.35 → 碎散 → 余烬；粒子（黑雾 / 火星 / 碎片）和像素照地光另加
func _big_slash2(w, cv, p: Vector2, ca: float, SR: float, age: float, half: float, sweep: float, ink := false) -> void:
	var full: bool = half >= 3.0
	# 11-30 新节奏表：扇形 r300（游荡者 120°）/ r180（90°，r150 共用）/ r70（挥刃空挥）；整圈 r200 / r130 / r90 / r50，按半径挑最近一套（缩放不出 ±25%）
	var nm: String
	if full:
		nm = "spin_r200" if SR >= 165.0 else ("spin_r130" if SR >= 110.0 else ("spin_r90" if SR >= 70.0 else "spin_r50"))
	else:
		nm = "slash_r300" if SR >= 240.0 else ("slash_r180" if SR >= 110.0 else "slash_r70")
	var tx: Texture2D = _slash_tex_ink(nm) if ink else _slash_tex(nm)
	if tx == null:
		return
	var hold_end: float = sweep + 0.15   # 协调人 11-30：挥完的残光短一点，不要整弧停太久挡视线
	var fi: int
	if age < sweep * 0.4:
		fi = 0 if age < sweep * 0.15 else 1
	elif age < sweep:
		fi = 2
	elif age < sweep + 0.08:
		fi = 3
	elif age < hold_end:
		fi = 4
	elif age < hold_end + 0.1:
		fi = 5
	elif age < hold_end + 0.2:
		fi = 6
	else:
		return
	var FW: float = float(tx.get_width()) / 7.0
	var FH: float = float(tx.get_height())
	var piv := Vector2(FW * 0.5, FH * 0.5) if full else Vector2(6.0, floorf(FH * 0.5))
	var scl: float = SR / ((FW - 12.0) * 0.5 if full else (FW - 12.0))   # 帧条半径（美术格）→ 判定半径（世界像素），r300 / r180 / r200 都是 2 = PX
	w.tb_flush()
	# 照地光：刀头（扫动中）/ 整条弧中点（爆亮那一拍）下面一团暗红像素光
	var gt: Texture2D = _glow_px_tex()
	var e0: float = ca - half - 0.12
	var e1: float = ca + half + 0.12
	var hd: float = lerpf(e0, e1, clampf(age / sweep, 0.0, 1.0))
	var gp: Vector2 = p + Vector2.from_angle(hd if age < sweep else ca) * SR * 0.8
	var gs: float = 64.0 if age < sweep else 112.0
	if age < hold_end:
		cv.draw_texture_rect(gt, Rect2(_snap(gp - Vector2(gs, gs * 0.55) * 0.5), Vector2(gs, gs * 0.55)), false, (Color(0.82, 0.84, 0.88, 0.22 if fi != 3 else 0.36) if ink else Color(1.0, 0.36, 0.28, 0.32 if fi != 3 else 0.5)))
	# 11-30 协调人：命中那两帧（满弧 / 残留）刀光是一大块红黑腰子把队长盖住 → 降到 60% 不透明，看得见自己
	var fa: float = 0.6 if (fi >= 2 and fi <= 4) else 1.0   # 第 2 帧（扫到 85%）就是命中顿帧冻住的那一帧
	if ink and fi >= 1 and fi <= 4:
		# 12-03 大斩拖尾：前一帧往回转 9° / 18° 两层，35% / 18%，读成一刀抡过去的余势（墨棕，不是红光）
		for tj in 2:
			cv.draw_set_transform(p, ca - 0.16 * float(tj + 1), Vector2(scl, scl))
			cv.draw_texture_rect_region(tx, Rect2(-piv, Vector2(FW, FH)), Rect2(FW * float(maxi(0, fi - 1 - tj)), 0, FW, FH), Color(1, 1, 1, 0.35 if tj == 0 else 0.18))
	cv.draw_set_transform(p, ca, Vector2(scl, scl))
	cv.draw_texture_rect_region(tx, Rect2(-piv, Vector2(FW, FH)), Rect2(FW * float(fi), 0, FW, FH), Color(1, 1, 1, fa))
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if fi == 3 and not full:
		cv.draw_set_transform(p, ca, Vector2(scl, scl))
		cv.draw_texture_rect_region(tx, Rect2(-piv, Vector2(FW, FH)), Rect2(FW * 3.0, 0, FW, FH), Color(1.6, 1.5, 1.4, 0.2))   # 爆亮一拍：同一帧叠一层提亮（硬边，不加柔光）
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var R: float = SR
	var hp: Vector2 = p + Vector2.from_angle(hd) * (R - 20.0)
	if age < sweep + 0.1:
		if rng.randf() < 0.35:   # 12-02 v8 退回：每帧 3 团 ×2 大小的雾堆在刀头同一处，叠成贴着队长的一大块黑方块 → 每帧至多 1 团、正常大小、沿已扫过的弧散开
			var bq: float = lerpf(e0, hd, rng.randf())
			_fog(p + Vector2.from_angle(bq) * (R - rng.randf_range(20.0, 60.0)), 1, 0.6, 0.0, false, rng.randf_range(0.7, 1.1), Vector2.from_angle(bq) * 60.0 + Vector2.from_angle(bq - PI * 0.5) * 40.0)
		sparks(hp, hd + PI * 0.5, 0.6, 3, 320.0, ([Color(0.95, 0.96, 0.98), SNOW_DUST, Color(0.62, 0.6, 0.58), Color(0.41, 0.3, 0.21)] if ink else [Color(1, 0.96, 0.9), Color(1.0, 0.62, 0.3), BLOOD[3], BLOOD[2]]), true, 0.3)
	elif age > hold_end and age < hold_end + 0.25:
		for i in 4:
			var bq2: float = lerpf(e0, e1, rng.randf())
			var q: Vector2 = p + Vector2.from_angle(bq2) * (R - rng.randf_range(4.0, R * 0.15))
			_add(q, Vector2.from_angle(bq2) * rng.randf_range(40, 140) + Vector2(0, -rng.randf_range(20, 80)), rng.randf_range(0.4, 0.7), ([BK, Color(0.41, 0.3, 0.21), SNOW_DUST, BK] if ink else [BK, BK, BLOOD[1], BLOOD[2]])[i], rng.randf_range(4.0, 8.0), 3, 500.0)


## 收尾小斩（12-03）：从本体往外一道窄月牙（半角 18°，r × 0.45 → r），0.06 秒扫过、0.06 秒满弧、0.1 秒碎散；
## 墨棕刀身 + 雪白刃口一线，像素格按 PX 落格；只有一层、没有照地光，和大斩的厚重拉开
const SLASH_SPK := [Color(0.95, 0.96, 0.98), Color(0.82, 0.87, 0.93), Color(0.62, 0.6, 0.58), Color(0.41, 0.3, 0.21)]


func _small_slash(w, p: Vector2, ca: float, R: float, age: float) -> void:
	var half := 0.314 + 0.06
	var sw := 0.06
	var u: float = clampf(age / sw, 0.0, 1.0)
	var fade: float = 1.0 - clampf((age - sw - 0.06) / 0.1, 0.0, 1.0)
	if fade <= 0.0:
		return
	var a0: float = ca - half
	var a1: float = lerpf(ca - half, ca + half, u)
	var n := 10
	var prev_o := Vector2.INF
	var prev_i := Vector2.INF
	for i in n + 1:
		var f: float = float(i) / float(n)
		var aa: float = lerpf(a0, a1, f)
		var th: float = sin(f * PI) * 13.0 * (0.6 + 0.4 * u)   # 中间厚、两头尖
		var po: Vector2 = _snap(p + Vector2.from_angle(aa) * R)
		var pi_: Vector2 = _snap(p + Vector2.from_angle(aa) * (R - th - 2.0))
		if prev_o != Vector2.INF:
			w.tb_quad(prev_o, po, pi_, prev_i, Color(0.16, 0.11, 0.08, 0.92 * fade))
			w.tb_line(prev_o, po, Color(0.93, 0.95, 0.98, fade), 2.0)
		prev_o = po
		prev_i = pi_
	if age >= sw and age < sw + 0.05:
		var hp: Vector2 = p + Vector2.from_angle(ca + half) * R
		w.tb_line(_snap(hp), _snap(hp + Vector2.from_angle(ca + half + PI * 0.5) * 10.0), Color(1, 1, 1, 0.9), 2.0)
	w.tb_flush()


## 硬边地面压暗带：沿 d 从 p 铺到 lim（每 16 一段，半宽在 hw × 0.22–0.62 之间起伏；taper = 越远越窄）
func _dark_strip(w, p: Vector2, d: Vector2, L: float, lim: float, hw: float, sd: int, col: Color, taper: bool) -> void:
	var nvc: Vector2 = d.orthogonal()
	var x0 := 0.0
	var wprev: float = hw * 0.25
	while x0 < lim:
		var x1: float = minf(lim, x0 + 16.0)
		var wn: float = hw * (0.22 + 0.4 * float(absi(hash(Vector2i(sd, int(x1)))) % 100) / 100.0) * ((1.0 - 0.5 * x1 / maxf(1.0, L)) if taper else 1.0)
		var pa: Vector2 = p + d * x0
		var pb: Vector2 = p + d * x1
		w.tb_quad(_snap(pa + nvc * wprev), _snap(pb + nvc * wn), _snap(pb - nvc * wn), _snap(pa - nvc * wprev), col)
		wprev = wn
		x0 = x1

## 色带压暗（雪地色约 (0.57,0.73,0.80) 乘深蓝灰）：外 40% / 中 50% / 内 60%
const BAND_COL := [Color(0.33, 0.45, 0.54), Color(0.27, 0.38, 0.48), Color(0.21, 0.3, 0.4)]

## 交界抖动：白色 50% 棋盘纹理（1 美术格 = 2 世界像素），按世界坐标贴、乘色带颜色
var dither_tex: ImageTexture = null

const DITHER_W := 1024.0   # 纹理覆盖的世界像素（512 美术格）


## 扇形（pts[0] = 扇心，其余沿弧）按扇形三角化提交：同 draw_colored_polygon 的像素，不跑 Geometry2D 三角化（12-01 减负）
func _fan_idx(n: int) -> PackedInt32Array:
	var idx := PackedInt32Array()
	for q in range(1, n - 1):
		idx.append_array([0, q, q + 1])
	return idx


func _fan_fill(cv, pts: PackedVector2Array, col: Color) -> void:
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), _fan_idx(pts.size()), pts, cols)


func _dither_fan(cv, pts: PackedVector2Array, col: Color) -> void:
	if dither_tex == null:
		_dither_poly(cv, pts, col)   # 首次生成棋盘贴图
		return
	var org: Vector2 = ((pts[0] - Vector2(DITHER_W, DITHER_W) * 0.5) * 0.5).floor() * 2.0
	var uv := PackedVector2Array()
	for q in pts:
		uv.append((q - org) / DITHER_W)
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), _fan_idx(pts.size()), pts, cols, uv, PackedInt32Array(), PackedFloat32Array(), dither_tex.get_rid())


func _dither_poly(cv, pts: PackedVector2Array, col: Color) -> void:
	if dither_tex == null:
		var n := 512
		var px := PackedInt32Array([-1, 0])   # 白、透明相间一行，下一行错一格，翻倍铺满（逐个 set_pixel 要 9 毫秒）
		while px.size() < n:
			px.append_array(px)
		px.append_array(px.slice(1) + PackedInt32Array([-1]))
		while px.size() < n * n:
			px.append_array(px)
		dither_tex = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, px.to_byte_array()))
	var org: Vector2 = ((pts[0] - Vector2(DITHER_W, DITHER_W) * 0.5) * 0.5).floor() * 2.0   # 扇心居中（UV 不出 0–1，纹理不重复会夹边拉成竖条），对齐 2 像素美术格
	var uv := PackedVector2Array()
	for q in pts:
		uv.append((q - org) / DITHER_W)
	cv.draw_colored_polygon(pts, col, uv, dither_tex)

## 粗像素裂缝（宽 ≥3 美术格）：锯齿折线（点按 2 世界像素取整）+ 每 40 一根分叉；暗槽 6–8 + 受光唇 + 后段缝里透暗红
const HOLE := 46.0   # 扇形预警在本体周围留空的半径


func _pcrack(w, a: Vector2, ang: float, L: float, k: float, sd: int, wk := 1.0) -> void:
	var lim: float = L * clampf(k * 1.25, 0.0, 1.0)
	if lim < 4.0:
		return
	var d := Vector2.from_angle(ang)
	var nv := d.orthogonal()
	var prev: Vector2 = a
	var x := 0.0
	var i := 0
	while x < lim:
		x = minf(lim, x + 18.0 + float(absi(hash(Vector2i(sd, i))) % 10))
		var j: float = (float(absi(hash(Vector2i(sd + 5, i))) % 100) / 50.0 - 1.0) * 9.0
		var q: Vector2 = _snap(a + d * x + nv * j)
		var wd: float = (8.0 - 3.0 * x / L) * wk
		w.tb_line(prev, q, Color(0.08, 0.04, 0.07, 0.95), wd)
		w.tb_line(prev + Vector2(1, wd * 0.5), q + Vector2(1, wd * 0.5), Color(A1_LIT, 0.7), 2.0)
		if k > 0.5 and x < lim - 20.0:
			w.tb_line(prev, q, Color(BLOOD[1].lerp(BLOOD[2], (k - 0.5) * 2.0), 0.9), 2.0)
		if i % 2 == 1 and x > 30.0:
			var sg: float = 1.0 if absi(hash(Vector2i(sd + 9, i))) % 2 == 0 else -1.0
			var bl: float = (24.0 + float(absi(hash(Vector2i(sd + 11, i))) % 30)) * clampf((lim - x) / 40.0 + 0.3, 0.0, 1.0)
			var bq: Vector2 = _snap(q + Vector2.from_angle(ang + sg * 0.75) * bl)
			w.tb_line(q, bq, Color(0.08, 0.04, 0.07, 0.9), 6.0)
		prev = q
		i += 1


## 地上弧形斩痕：黑底 + 暗红芯，锯齿边，1.5 秒淡掉
func _draw_barcs(w, now: float) -> void:
	if barcs.is_empty():
		return
	var keep: Array = []
	for b in barcs:
		var age: float = now - float(b[4])
		if age > 1.5:
			continue
		keep.append(b)
		var al: float = clampf((1.5 - age) / 0.6, 0.0, 1.0)
		var c: Vector2 = b[0]
		var a0: float = b[1]
		var a1: float = b[2]
		var R: float = float(b[3]) * 0.9
		var ns: int = clampi(int((a1 - a0) * R / 18.0), 8, 90)
		for j in ns:
			var f0: float = float(j) / float(ns)
			var f1: float = float(j + 1) / float(ns)
			var b0: float = lerpf(a0, a1, f0)
			var b1: float = lerpf(a0, a1, f1)
			var th0: float = (6.0 + 12.0 * sin(PI * f0)) * (0.7 + 0.3 * float(absi(hash(Vector2i(j, int(c.x)))) % 10) / 10.0)
			var th1: float = (6.0 + 12.0 * sin(PI * f1)) * (0.7 + 0.3 * float(absi(hash(Vector2i(j + 1, int(c.x)))) % 10) / 10.0)
			if a1 - a0 > 5.0:
				th0 = 12.0
				th1 = 12.0
			w.tb_quad(c + Vector2.from_angle(b0) * (R + th0 * 0.5), c + Vector2.from_angle(b1) * (R + th1 * 0.5), c + Vector2.from_angle(b1) * (R - th1 * 0.5), c + Vector2.from_angle(b0) * (R - th0 * 0.5), Color(BK, 0.9 * al))
			w.tb_quad(c + Vector2.from_angle(b0) * (R + th0 * 0.12), c + Vector2.from_angle(b1) * (R + th1 * 0.12), c + Vector2.from_angle(b1) * (R - th1 * 0.12), c + Vector2.from_angle(b0) * (R - th0 * 0.12), Color(BLOOD[2], al * (0.6 + 0.4 * sin(now * 16.0 + float(j)))))
	barcs = keep
	w.tb_flush()


## 三段突进的残影：沿冲刺路线一条从后往前变宽的黑影（像刀身拖过去），0.5 秒淡掉，路上翻黑雾
func _dash_ghost(w, ev: Array, age: float) -> void:
	var a: Vector2 = ev[1]
	var d := Vector2.from_angle(float(ev[2]))
	var L: float = float(ev[5])
	var nv := d.orthogonal()
	var al: float = clampf(1.0 - age / 0.5, 0.0, 1.0)
	for k in 3:
		var sh: float = float(k) * 0.33
		var b: Vector2 = a + d * L * (0.35 + 0.65 * (1.0 - sh))
		var a2: Vector2 = a + d * L * (0.05 + 0.2 * sh)
		var wd: float = 26.0 * (1.0 - sh * 0.4)
		w.tb_poly(PackedVector2Array([a2 + Vector2(0, -28), b + nv * wd + Vector2(0, -30), b + d * 18.0 + Vector2(0, -34), b - nv * wd + Vector2(0, -30)]), Color(BK, (0.45 - 0.12 * float(k)) * al))
	w.tb_line(_snap(a + Vector2(0, -30)), _snap(a + d * L + Vector2(0, -32)), Color(BLOOD[2], 0.7 * al), 3.0)


## 猎斩斩波：贴地飞的一道窄月牙（黑刃 + 暗红芯 + 白刃口朝前），后面拖一条渐淡黑痕
func _redslash2(w, x: Dictionary, u: float, first: bool) -> void:
	var p: Vector2 = x.pos
	var d := Vector2.from_angle(float(x.ang))
	var nv := d.orthogonal()
	var L: float = float(x.r)
	if first:
		sparks(p, float(x.ang), 0.5, 10, 380.0, [Color(1, 0.95, 0.92), BLOOD[3], BLOOD[2], BLOOD[1]], true, 0.3)
		var pj: float = clampf((g.ppos - p).dot(d), 40.0, L)   # 12-02：刃头扫过队长投影处时落点冲击（判定不动）
		bevents.append(["imp", p + d * pj, float(x.ang), g.t + float(x.get("life", 0.25)) * pj / (1.15 * L), 0, absi(hash(p)) % 9973])
	var hu: float = clampf(u * 1.15, 0.0, 1.0)
	var h: Vector2 = p + d * L * hu
	var tail: Vector2 = p + d * L * maxf(0.0, hu - 0.35)
	var al: float = clampf((1.0 - u) / 0.3, 0.0, 1.0)
	w.tb_poly(PackedVector2Array([tail, h + nv * 10.0, h - nv * 10.0]), Color(BK, 0.6 * al))
	var W := 38.0
	var back: float = 16.0
	var pts_o := PackedVector2Array([h + nv * (W + 3.0) - d * (back + 3.0), h + d * 6.0, h - nv * (W + 3.0) - d * (back + 3.0), h - d * 4.0])
	var pts := PackedVector2Array([h + nv * W - d * back, h + d * 3.0, h - nv * W - d * back, h - d * 1.0])
	w.tb_poly(pts_o, Color(OLC, al))
	w.tb_poly(pts, Color(BK, al))
	var hot: bool = u * float(x.get("life", 0.25)) < 0.034   # 12-02：出手第一帧刃口白热
	w.tb_poly(PackedVector2Array([h + nv * W * 0.6 - d * back * 0.6, h + d * 2.0, h - nv * W * 0.6 - d * back * 0.6, h]), Color(1.0, 0.97, 0.92, al) if hot else Color(BLOOD[2], al))
	w.tb_line(_snap(h + nv * W * 0.8 - d * back * 0.55), _snap(h + d * 3.0), Color(1, 1, 0.97, al), 2.0)
	w.tb_line(_snap(h - nv * W * 0.8 - d * back * 0.55), _snap(h + d * 3.0), Color(1, 1, 0.97, al), 2.0)

## ---- 「处刑」（11-30 原作设定：远程、出手慢、每一下很重，docs/393 §15.9 / §15.13）
const TIP_X := 40.0    # 刃尖相对脚底（朝队长一侧）：红漩聚在这里

const TIP_Y := -40.0


## 刑道两侧竖刃的位置（预警和出手碎刃共用，按哈希错开位置 / 高矮 / 倾角，偶尔缺一把）：[底, 高, 侧, 朝向]
func _exec_blades(p: Vector2, d: Vector2, L: float, hw: float, sd: int) -> Array:
	var nv := d.orthogonal()
	var out: Array = []
	if L < 140.0:
		return out   # 12-02：贴脸处刑（判定很短）不排竖刃
	var n: int = maxi(3, int(L / 130.0))
	for i in n:
		for sg in [-1.0, 1.0]:
			var hs: int = absi(hash(Vector2i(sd + int(sg * 3.0), i)))
			if hs % 7 == 0:
				continue
			var x: float = 70.0 + (L - 110.0) * (float(i) + (0.5 if sg > 0.0 else 0.0) + float(hs % 40 - 20) / 100.0) / float(n)
			var base: Vector2 = p + d * x + nv * sg * (hw * 0.75 + 8.0 + float((hs / 40) % 14))
			out.append([base, 16.0 + float((hs / 7) % 16), sg, -nv * sg + d * float((hs / 3) % 5 - 2) * 0.15, 0.15 + 0.1 * float((hs / 11) % 4), 6.0 + 2.0 * float((hs / 13) % 3), float(i) / float(n)])
	return out


## 漆黑长枪（blade.gd _f_hunt）：只有第 1 块预警带名字「漆黑长枪」，第 2、3 块名字空、mv（测试台对账：最近一次有名字的招）= 漆黑长枪
func _is_hunt(t: Dictionary) -> bool:
	if str(t.get("shape", "")) != "line":
		return false
	return str(t.get("fx", "")) == "hunt" or str(t.get("name", "")) == "漆黑长枪" or (str(t.get("name", "")) == "" and str(t.get("mv", "")) == "漆黑长枪")


## 猎斩画面长度：Boss 侧带 aim_len 后 t.len 已是「刃尖到队长投影 + 40」；旧版 900 判定时画面自己截到队长投影 + 40（不拉到屏外）
func _hunt_len(t: Dictionary) -> float:
	var L: float = float(t.len)
	if t.has("aim_len"):
		return L
	var d := Vector2.from_angle(float(t.ang))
	return clampf((g.ppos - (t.pos as Vector2)).dot(d) + 40.0, 60.0, L)


## 处刑预警「刑道」：前一半时间从本体往队长铺开一条深色压暗带（外宽内窄两层，宽窄起伏），中线一道暗红缝跟着往前裂；
## 锁定后（后 0.46 秒）两侧从近到远依次竖起一排小黑刃（仪式感，和黑毯 / 猎斩分开）；最后 0.15 秒中缝闪亮红
func _exec_warn(w, t: Dictionary, k: float, sd: int, now: float, blades := true) -> void:
	var d := Vector2.from_angle(float(t.ang))
	var nv := d.orthogonal()
	var L: float = float(t.len)
	var hw: float = float(t.wid)
	var rem: float = float(t.dur) - float(t.t)
	# 12-02：刑道缝 / 竖刃按判定长度铺（t.len = 刃尖到队长投影 + 40，锁定后冻结，Boss 侧 eed13152f），不拉到屏外
	var Lw: float = L if blades else _hunt_len(t)
	var p: Vector2 = t.pos
	# 12-02 用户「像激光」：中缝细红线删掉（刑道只剩软边墨色带 + 处刑两侧竖刃）
	if rem <= 0.46 and blades and false:   # 12-03 协调人 / Boss 会话核对：刑道两侧那一排红刃口小竖刃读成「一串红色小月牙」→ 不再竖
		var u: float = clampf((0.46 - rem) / 0.32, 0.0, 1.0)
		for bl in _exec_blades(p, d, Lw, hw, sd):
			var hk: float = clampf((u - float(bl[6]) * 0.85) / 0.15, 0.0, 1.0)
			if hk <= 0.0:
				continue
			hk = 1.0 - (1.0 - hk) * (1.0 - hk)
			_rise_blade(w, bl[0], float(bl[1]) * hk, bl[3], float(bl[4]), float(bl[5]))


## 处刑出手（协调人 11-30 v1 意见：粗纺锤读成激光柱 → 读成「一刀」）：一根很细很锐的斩线（白芯 4–6 px + 暗红边 + 暗描边，两端尖），
## 0.05 秒沿刑道一闪而过、满长停 0.08 秒、0.1 秒收细消失；紧接着刑道中缝裂开（暗槽 + 槽里透红，0.1 秒张开、停到 0.7 秒再合拢），
## 两侧竖刃一齐碎飞（黑刃碎片 + 红刃口碎片往外崩），地上留长斩痕。重量感靠顿帧、裂地、碎刃和轻震，不靠把光画粗
func _exec_slash(w, ev: Array, age: float) -> void:
	var p: Vector2 = ev[1]
	var a: float = float(ev[2])
	var d := Vector2.from_angle(a)
	var nv := d.orthogonal()
	var L: float = float(ev[5])
	var sd: int = int(ev[6]) if ev.size() > 6 else 0
	var hw: float = float(ev[7]) if ev.size() > 7 else 52.0
	var o: Vector2 = p + Vector2(0, -12)
	if not ev[4]:
		ev[4] = true
		sparks(o, a, 0.3, 10, 480.0, [Color(1, 0.95, 0.92), BLOOD[3], BLOOD[2], BLOOD[1]], true, 0.3)
		g.world.kick(d, 2, 0.1)
		_tl("exec", "release")
		# 12-03 协调人：两侧竖刃出手时一齐碎飞（一串红色小碎刃）读成「又散又碎的小斩击」→ 删掉，竖刃随预警结束直接收掉
	# 12-02 用户拍板（处刑仍像激光）：Boss 和队长之间不再有任何连线——落点处凭空劈出一道月牙斩痕：弦长 140、弦沿刑道方向，
	# 0.05 秒从一端劈到另一端，白热一帧（≤ 1/30 秒）后冷却成亮红、再沉成暗红，0.3 秒淡掉；冲击（v7 裂纹 / 墨烟 / 余震）在落点同时起
	var Lh: float = float(ev[8]) if ev.size() > 8 else L
	var tip: Vector2 = p + d * Lh
	if ev.size() <= 10:
		ev.append(true)
		bevents.append(["imp", tip, a, g.t, 0, sd])
	if age < 0.3:
		var ext: float = clampf(age / 0.05, 0.0, 1.0)
		ext = 1.0 - (1.0 - ext) * (1.0 - ext)
		var al: float = 1.0 - clampf((age - 0.08) / 0.22, 0.0, 1.0)
		var lc: Color = Color(1.0, 0.97, 0.92) if age < 0.034 else (Color(1.0, 0.97, 0.92).lerp(BLOOD[2], clampf((age - 0.034) / 0.07, 0.0, 1.0)) if age < 0.104 else BLOOD[2].lerp(BLOOD[1], clampf((age - 0.104) / 0.15, 0.0, 1.0)))
		var bs: float = 1.0 if sd % 2 == 0 else -1.0
		var c0: Vector2 = tip + Vector2(0, -10)
		var half: float = 70.0
		var bow: float = 20.0
		var n := 14
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var dk_o := PackedVector2Array()
		var dk_i := PackedVector2Array()
		for i in n + 1:
			var sp: float = -1.0 + 2.0 * float(i) / float(n) * ext
			var base: Vector2 = c0 + d * sp * half + nv * bs * bow * (1.0 - sp * sp)
			var th: float = 6.0 * (1.0 - sp * sp) + 0.5
			outer.append(_snap(base + nv * bs * th))
			inner.append(_snap(base - nv * bs * th * 0.4))
			dk_o.append(_snap(base + nv * bs * (th + 2.0)))
			dk_i.append(_snap(base - nv * bs * (th * 0.4 + 2.0)))
		var dk := dk_o.duplicate()
		var bd := outer.duplicate()
		for i in range(n, -1, -1):
			dk.append(dk_i[i])
			bd.append(inner[i])
		w.tb_poly(dk, Color(0.05, 0.0, 0.02, 0.7 * al))
		w.tb_poly(bd, Color(lc, al))
	# 刃尖出手点：一个小的红白十字闪（0.1 秒）
	if age < 0.1:
		var cs: float = 22.0 * (1.0 - age / 0.1)
		for dd in [d, nv]:
			var v: Vector2 = dd * cs
			var t2: Vector2 = Vector2(-dd.y, dd.x) * 3.0
			w.tb_poly(PackedVector2Array([o - v, o + t2, o + v, o - t2]), Color(1.0, 0.95, 0.9))


## 处刑蓄力（出手前 0.12 秒）：刃尖处几粒暗红 / 白点从不规整的远处往里吸、越收越亮（不画圈）
func _exec_charge(w, ev: Array, age: float) -> void:
	var o: Vector2 = (ev[1] as Vector2) + Vector2(0, -12) + Vector2.from_angle(float(ev[2])) * 18.0
	var u: float = clampf(1.0 + age / 0.12, 0.0, 1.0)   # 0 → 1
	var sd: int = int(ev[6]) if ev.size() > 6 else 0
	for i in 7:
		var hs: int = absi(hash(Vector2i(sd + 77, i)))
		var aa: float = float(hs % 628) / 100.0
		var rr: float = (14.0 + float((hs >> 8) % 18)) * (1.0 - u)
		var q: Vector2 = _snap(o + Vector2(cos(aa), sin(aa) * 0.8) * rr)
		_trect(w, Rect2(q - Vector2(2, 2), Vector2(4, 4)) if i % 3 == 0 else Rect2(q - Vector2(1, 1), Vector2(2, 2)), BLOOD[2] if u < 0.7 else Color(1.0, 0.9, 0.85))
	var cs: float = 2.0 + 3.0 * u
	_trect(w, Rect2(_snap(o) - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), Color(1.0, 0.95, 0.9, 0.5 + 0.5 * u))


## 落点冲击（裂地 v3 做法，压成细线风格；12-02 v6 退回后重写）：贴地细裂纹从命中点往外长（多分叉、缝里先亮红再沉暗红，
## 不画纯黑粗腿、中心不留黑斑）；墨烟尘偏斩击方向扇形扬起（数量 / 距离 / 大小都不等，烟贴图有浓淡、往上飘）；
## 0.2 秒余震裂纹再长一截 + 补两三缕烟 + 1 px 小震。没有放射线 / 同心圈
func _impact(w, ev: Array, age: float) -> void:
	var p: Vector2 = ev[1]
	var a0: float = float(ev[2])
	var sd: int = int(ev[5])
	var fl: int = int(ev[4])
	if fl & 1 == 0:
		ev[4] = fl | 1
		fl = ev[4]
		var nd: int = 0 if ev.size() > 6 and bool(ev[6]) else 5 + sd % 4   # 全向（引爆）的烟由 _blast_fx 出
		for i in nd:
			var hs: int = absi(hash(Vector2i(sd + 3, i)))
			var aa: float = a0 + (float(hs % 100) / 100.0 - 0.5) * 1.9   # 斩击方向 ±55°
			var rr: float = 6.0 + float((hs >> 6) % 30)
			var out := Vector2(cos(aa), sin(aa) * 0.7)
			_fog(p + out * rr, 2, 0.55 + float((hs >> 3) % 30) / 100.0, 0.015 * float(i % 3), false, 0.5 + float((hs >> 11) % 70) / 100.0, out * (50.0 + float((hs >> 9) % 90)) + Vector2(0, -40.0 - float((hs >> 13) % 60)))
		sparks(p, a0, 0.7, 5, 260.0, BLOOD, true, 0.22)
	if age >= 0.2 and fl & 2 == 0:
		ev[4] = fl | 2
		for i in 3:
			var aa2: float = a0 + rng.randf_range(-0.9, 0.9)
			_fog(p + Vector2.from_angle(aa2) * rng.randf_range(10.0, 30.0), 2, 0.5, 0.0, false, rng.randf_range(0.4, 0.8), Vector2.from_angle(aa2) * 40.0 + Vector2(0, -50))
		g.world.kick(Vector2.from_angle(a0), 1, 0.06)
	var al: float = 1.0 - clampf((age - 0.5) / 0.4, 0.0, 1.0)
	var grow: float = 1.0 - pow(1.0 - clampf(age / 0.08, 0.0, 1.0), 2.0)
	if age >= 0.2:
		grow += 0.35 * clampf((age - 0.2) / 0.06, 0.0, 1.0)   # 余震：再裂长一截
	var hot: float = clampf(1.0 - age / 0.4, 0.0, 1.0)
	var omni: bool = ev.size() > 6 and bool(ev[6])
	var nc: int = (4 + sd % 3) if omni else (5 + sd % 3)
	for i in nc:
		var hs: int = absi(hash(Vector2i(sd + 41, i)))
		var aa: float = a0 + (float(hs % 1000) / 1000.0 - 0.5) * 2.6 if i < nc - 1 else a0 + PI + float(hs % 80 - 40) / 100.0
		if omni:   # 不均匀：随机角、长短差一倍多（不读成放射线 / 蛛网）
			aa = float(hs % 628) / 100.0
		var L: float = (18.0 + float((hs >> 7) % 40)) * grow * ((0.8 + float((hs >> 13) % 100) / 100.0) if omni else 1.0)
		_icrack(w, p + Vector2.from_angle(aa) * 3.0, aa, L, sd + i * 13, al, hot, 0)


## 贴地细裂纹：主缝 2 px 暗红褐（不是纯黑）+ 1 px 亮红芯（hot 0–1，新裂时亮、之后沉暗），折线随机偏折，
## 每隔一两节分出一根更细的叉（叉上还能再叉一次）
func _icrack(w, a: Vector2, ang: float, L: float, sd: int, al: float, hot: float, depth: int) -> void:
	if L < 3.0 or al <= 0.0:
		return
	var nv := Vector2.from_angle(ang).orthogonal()
	var prev: Vector2 = _snap(a)
	var x := 0.0
	var i := 0
	var ca := ang
	var base := Color(0.24, 0.05, 0.07, 0.85 * al) if depth == 0 else Color(0.24, 0.05, 0.07, 0.65 * al)
	while x < L:
		var st: float = 5.0 + float(absi(hash(Vector2i(sd, i))) % 6)
		x = minf(L, x + st)
		ca += (float(absi(hash(Vector2i(sd + 5, i))) % 100) / 100.0 - 0.5) * 0.7
		ca = ang + clampf(angle_difference(ang, ca), -0.5, 0.5)
		var q: Vector2 = _snap(prev + Vector2.from_angle(ca) * st)
		var wd: float = (2.0 if x < L * 0.7 else 1.0) if depth == 0 else 1.0
		w.tb_line(prev, q, base, wd)
		if hot > 0.0 and depth == 0:
			w.tb_line(prev, q, Color(BLOOD[2].lerp(BLOOD[1], 1.0 - hot), al * (0.35 + 0.65 * hot)), 1.0)
		if depth < 2 and i % 2 == 1 and x < L - 6.0:
			var hb: int = absi(hash(Vector2i(sd + 9, i)))
			var sg: float = 1.0 if hb % 2 == 0 else -1.0
			_icrack(w, q, ca + sg * (0.5 + float(hb % 50) / 100.0), (L - x) * (0.45 + float((hb >> 5) % 25) / 100.0), sd * 7 + i, al, 0.0, depth + 1)
		prev = q
		i += 1


## ---- 定点引爆（12-02，docs/393 §15.18）
## 抬手光团：跟着本体举刀的手（刃尖位置），前 0.3 秒四周墨点 / 暗红点从不规整的远处吸进来、团子由小到大凝成；
## 凝成后墨黑外壳 + 暗红芯 + 一点白热，轻微起伏（不画圈）；最后 0.1 秒（引爆）散掉
func _orb(w, x: Dictionary, t: float, life: float, e: Dictionary) -> void:
	var bp: Vector2 = e.pos if not e.is_empty() else x.pos
	var fs: float = 1.0 if g.ppos.x >= bp.x else -1.0
	var c: Vector2 = bp + Vector2(TIP_X * 0.7 * fs, TIP_Y - 14.0)
	var R: float = float(x.get("r", 18.0))
	var gk: float = clampf(t / 0.3, 0.0, 1.0)
	gk = 1.0 - (1.0 - gk) * (1.0 - gk)
	var fade: float = clampf((life - t) / 0.1, 0.0, 1.0)
	if fade <= 0.0:
		return
	var sd: int = int(x.get("_sd", 0))
	if sd == 0:
		sd = 1 + rng.randi() % 9973
		x["_sd"] = sd
	if t < 0.35:   # 吸聚
		for i in 9:
			var hs: int = absi(hash(Vector2i(sd, i)))
			var aa: float = float(hs % 628) / 100.0
			var rr: float = (R * 1.4 + float((hs >> 7) % 30)) * (1.0 - clampf(t / 0.35, 0.0, 1.0))
			var q: Vector2 = _snap(c + Vector2(cos(aa), sin(aa) * 0.85) * rr)
			_trect(w, Rect2(q - Vector2(2, 2), Vector2(4, 4)) if i % 3 == 0 else Rect2(q - Vector2(1, 1), Vector2(2, 2)), BK if i % 2 == 0 else BLOOD[1])
	var br: float = 1.0 + 0.06 * sin(t * 13.0)
	var rr0: float = R * gk * br * fade
	if rr0 < 2.0:
		return
	# 墨黑外壳（像素格、边缘按哈希缺口，不是正圆）→ 暗红芯 → 白热点
	var n := 14
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var jj: float = 0.82 + 0.22 * float(absi(hash(Vector2i(sd + int(t * 12.0), i))) % 100) / 100.0
		outer.append(_snap(c + Vector2(cos(a), sin(a)) * rr0 * jj))
		inner.append(_snap(c + Vector2(cos(a), sin(a)) * rr0 * 0.55 * jj))
	w.tb_poly(outer, Color(0.04, 0.02, 0.04, 0.92))
	w.tb_poly(inner, Color(BLOOD[1].lerp(BLOOD[2], 0.4 + 0.3 * sin(t * 17.0)), 0.95))
	var cs: float = maxf(2.0, rr0 * 0.22)
	_trect(w, Rect2(_snap(c) - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), Color(1.0, 0.9, 0.85, 0.8))
	if rng.randf() < 0.25 * gk:
		embers(c, 1, BLOOD[1], 30.0, 60.0, 0.4, 3.0)


## ---- 伤害预警统一读法（12-02 用户「加预警」，协调人：和定点引爆同一套）：软边墨色半透明实底（浓度随倒计时 0.45 → 0.8）+
## 暗红收缩边（3 px，从判定边往里收到 0.15 倍，越接近结算越亮）+ 墨色判定边（外沿，告诉玩家范围多大）+ 最后 0.15 秒整圈闪亮红。
## 时长 / 范围一律读判定字段（k = t.t / t.dur，t.r / t.half / t.len / t.wid），不另算。形状：
##   cone = 扇形（圆心 t.pos、半径 t.r、半角 t.half，不压扁，同 telegraph 扇形判定）；收缩边 = 两条半径 + 弧一起往圆心收
##   line = 长条（t.pos 沿 t.ang 长 L、半宽 t.wid，同判定胶囊）；收缩边 = 两条长边往中线收（长度不变，读成「越压越窄」）
## 圆形走 _blast_warn（椭圆，同 telegraph 地面距离判定）
## soft（处刑 / 漆黑长枪的刑道，12-02 用户「像激光」）：只画墨色带——中间实、两端各 30% 渐隐、不画收缩边 / 判定边；
## 倒计时靠墨色加深，最后 0.15 秒带里冒几粒暗红余烬（不闪亮边）
func _area_warn(w, cv, t: Dictionary, kind: String, k: float, sd: int, now: float, L := 0.0, soft := false) -> void:
	if soft:
		L = maxf(L, 80.0)   # 12-02 协调人：队长贴近时刑道最短也要有约 80 px 看得见
	var p: Vector2 = t.pos
	var a0: float = float(t.ang)
	var d := Vector2.from_angle(a0)
	var nv := d.orthogonal()
	var rem: float = float(t.dur) - float(t.t)
	var fl: bool = rem < 0.15 and int(now * 20.0) % 2 == 0
	var rev: float = clampf(k * 4.0, 0.0, 1.0)
	var al: float = 0.45 + 0.35 * k
	if wpal == 5:
		al *= 0.4   # 12-09 协调人审木裂：大扇形 / 矩形灰黑实底压暗半屏 → 对齐水月 Boss 预警填充（约 0.2–0.3），边 + 裂纹不变
	# 实底：26 px 格撒墨团，按到边的距离缩小（不溢出判定边太多）
	_ensure_blobs()
	if not ink_blob.is_empty():
		var st := 26.0
		if kind == "cone":
			var cc: Array = _cone_blobs(t, sd, float(t.r), float(t.half), a0, st)
			var c_hs: PackedInt64Array = cc[1]
			var c_off: PackedVector2Array = cc[2]
			var c_sz: PackedFloat64Array = cc[3]
			var c_f: PackedFloat64Array = cc[4]
			for i in c_hs.size():
				if c_f[i] > rev:
					continue
				var hs: int = c_hs[i]
				var sz: float = c_sz[i]
				cv.draw_texture_rect(_wblob(hs), Rect2(_snap(p + c_off[i] - Vector2(sz, sz) * 0.5), Vector2(sz, sz)), false, Color(1, 1, 1, al * (0.75 + 0.5 * float((hs >> 12) % 5) / 4.0)))
		else:
			var hw: float = float(t.wid)
			var nu: int = int(ceil(L / st))
			var nw: int = int(ceil(hw / st))
			for iu in range(0, nu + 1):
				var u: float = float(iu) * st
				if u > L or u / maxf(1.0, L) > rev:
					continue
				for iv in range(-nw, nw + 1):
					var hs2: int = absi(hash(Vector2i(sd + iu * 31, iv)))
					var uu: float = clampf(u + float(hs2 % 11) - 5.0, 0.0, L)
					var vv: float = clampf(float(iv) * st + float((hs2 >> 4) % 11) - 5.0, -hw, hw)
					var edge2: float = minf(hw - absf(vv), minf(uu, L - uu) + 10.0)
					var sz2: float = minf(st * (2.1 + float((hs2 >> 8) % 40) / 100.0), edge2 * 2.0 + 14.0)
					if sz2 < 8.0:
						continue
					var ea: float = 1.0
					if soft:   # 两端渐隐（各 30%，最多 20 px）；横向越靠边越淡（没有硬边）
						ea = clampf(minf(uu, L - uu) / maxf(1.0, minf(L * 0.3, 20.0)), 0.0, 1.0) * (1.0 - 0.55 * absf(vv) / maxf(1.0, hw))
					cv.draw_texture_rect(_wblob(hs2), Rect2(_snap(p + d * uu + nv * vv - Vector2(sz2, sz2) * 0.5), Vector2(sz2, sz2)), false, Color(1, 1, 1, al * ea * (0.75 + 0.5 * float((hs2 >> 12) % 5) / 4.0)))
	if soft:
		# 暗红带芯（12-02：刑道落在国度墨烟上墨叠墨看不见）：中线每 16 px 一团暗红软墨团（宽约半宽的 0.9 倍），两端同样渐隐，不画边线
		var cw: float = float(t.wid) * 0.9
		var uc := 8.0
		while uc < L - 4.0:
			var hc: int = absi(hash(Vector2i(sd + 91, int(uc))))
			var ec2: float = clampf(minf(uc, L - uc) / minf(L * 0.3, 20.0), 0.0, 1.0)
			var bz := Vector2(cw * (0.9 + 0.3 * float(hc % 7) / 6.0), cw * 0.8)
			cv.draw_texture_rect(_blood_blob(hc), Rect2(_snap(p + d * uc + nv * (float(hc % 9) - 4.0) - bz * 0.5), bz), false, Color(1, 1, 1, (0.45 + 0.45 * k) * ec2))
			uc += 16.0
		if rem < 0.15 and rng.randf() < 0.6:
			var uq: float = rng.randf_range(0.2, 0.8) * L
			_add(p + d * uq + nv * rng.randf_range(-0.5, 0.5) * float(t.wid), Vector2(rng.randf_range(-15, 15), -rng.randf_range(40, 90)), rng.randf_range(0.3, 0.5), BLOOD[rng.randi_range(1, 2)], 3.0, 3, 0.0)
		return
	# 收缩边 + 判定边（边缘按哈希起伏、偶尔缺一段，不是规整几何线）
	var ec: Color = _wedge(k, fl)
	var sh: float = 1.0 - 0.85 * k
	var tw: bool = wpal in [7, 10] and canon.on()   # 双王这版：判定边加宽（两端都吸格的 2 px 斜线会断成一粒粒的）；扇形内圈只画往里收的弧，两条直边和判定边压在一处会花成珠子
	for pass_i in 2:
		var outer: bool = pass_i == 0
		var f: float = 1.0 if outer else sh
		var pts := PackedVector2Array()
		if kind == "cone":
			var r2: float = float(t.r) * f
			var hf2: float = float(t.half)
			var ns: int = clampi(int(hf2 * 2.0 * r2 / 18.0), 6, 40)
			pts.append(p)
			for i in ns + 1:
				var aa: float = a0 - hf2 + 2.0 * hf2 * float(i) / float(ns)
				var jj: float = float(absi(hash(Vector2i(sd + pass_i * 7, i))) % 5) - 2.0
				pts.append(p + Vector2.from_angle(aa) * (r2 + jj))
			pts.append(p)
		else:
			# 12-07 协调人审片（游荡者长条读成直角线框）：两条长边各走各的、不画两端横边；两端按半宽收成尖（梭形），没有直角
			var hw2: float = float(t.wid) * f
			var ns2: int = clampi(int(L / 22.0), 2, 60)
			var tl: float = maxf(1.0, minf(L * 0.3, float(t.wid) * 1.4))
			for i in ns2 + 1:
				var u2: float = L * float(i) / float(ns2)
				var tp: float = clampf(minf(u2, L - u2) / tl, 0.15, 1.0)
				var jj2: float = float(absi(hash(Vector2i(sd + pass_i * 7, i))) % 5) - 2.0
				pts.append(p + d * u2 + nv * (hw2 * tp + jj2))
			for i in range(ns2, -1, -1):
				var u3: float = L * float(i) / float(ns2)
				var tp3: float = clampf(minf(u3, L - u3) / tl, 0.15, 1.0)
				var jj3: float = float(absi(hash(Vector2i(sd + pass_i * 7 + 3, i))) % 5) - 2.0
				pts.append(p + d * u3 - nv * (hw2 * tp3 + jj3))
		for i in range(1, pts.size()):
			var hs3: int = absi(hash(Vector2i(sd + 5 + pass_i, i)))
			if hs3 % (7 if outer else 11) == 0:
				continue
			if kind != "cone" and i == (pts.size() >> 1):
				continue   # 长条：远端两条长边之间不连（尖头已收拢，免得出横边）
			if tw and not outer and kind == "cone" and (i == 1 or i == pts.size() - 1):
				continue
			var q0: Vector2 = _snap(pts[i - 1])
			var q1: Vector2 = _snap(pts[i])
			if outer:
				w.tb_line(q0, q1, _wout(k, fl), 3.0 if tw else 2.0)
			else:
				w.tb_line(q0, q1, _wsh(), 5.0)
				w.tb_line(q0, q1, Color(ec, 0.75 + 0.25 * k), 3.0)


## 扇形实底那些墨团的位置和大小：只跟种子、半径、半角、朝向有关，算一次记在预警上，转向追踪时朝向变了才重算，重算也只扫扇形的外框（12-25）。
## 原来每帧把 (2n + 1)² 格全扫一遍，大半落在扇形外面：双王「过去与未来」几个大扇形一起亮时每帧 3 毫秒多。返回 [键, 哈希, 偏移, 边长, 离圆心几成]
func _cone_blobs(t: Dictionary, sd: int, r: float, hf: float, a0: float, st: float) -> Array:
	var key: Array = [sd, r, hf, a0]
	var c = t.get("cone_c")
	if c is Array and c[0] == key:
		return c
	var hss := PackedInt64Array()
	var offs := PackedVector2Array()
	var szs := PackedFloat64Array()
	var fs := PackedFloat64Array()
	var box := Rect2()   # 外框 = 圆心、弧的两头、弧上最左 / 最右 / 最上 / 最下的点；墨团会从格子上挪开最多 5 px
	for a in [a0 - hf, a0 + hf, 0.0, PI * 0.5, PI, -PI * 0.5]:
		if absf(angle_difference(a, a0)) <= hf + 0.0001:
			box = box.expand(Vector2.from_angle(a) * r)
	var c0 := Vector2i(((box.position - Vector2(5, 5)) / st).floor())
	var c1 := Vector2i(((box.end + Vector2(5, 5)) / st).ceil())
	for iy in range(c0.y, c1.y + 1):
		for ix in range(c0.x, c1.x + 1):
			var hs: int = absi(hash(Vector2i(sd + ix * 31, iy)))
			var off := Vector2(float(ix) * st + float(hs % 11) - 5.0, float(iy) * st + float((hs >> 4) % 11) - 5.0)
			var ln: float = off.length()
			if ln > r:
				continue
			var da: float = absf(angle_difference(off.angle(), a0)) if ln > 1.0 else 0.0
			if da > hf:
				continue
			var edge: float = minf(r - ln, ln * sin(hf - da) + 8.0)
			var sz: float = minf(st * (2.1 + float((hs >> 8) % 40) / 100.0) * (1.0 - 0.3 * ln / r), edge * 2.0 + 14.0)
			if sz < 8.0:
				continue
			hss.append(hs)
			offs.append(off)
			szs.append(sz)
			fs.append(ln / r)
	c = [key, hss, offs, szs, fs]
	t["cone_c"] = c
	return c


## 软边墨团铺满一个椭圆盘（地面透视 gy）：按 26 px 格撒墨团贴图（位置 / 大小按哈希错开），叠起来浓淡不一、边缘不规整；
## k 0–1 = 铺到多大（从中心往外），al = 每团浓度
func _ink_disc(cv, p: Vector2, r: float, k: float, al: float, sd: int) -> void:
	_ensure_blobs()
	if k <= 0.0 or al <= 0.0:
		return
	var gy: float = g.combat.GROUND_Y
	var st := 26.0
	var n: int = int(ceil(r / st))
	for iy in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var hs: int = absi(hash(Vector2i(sd + ix * 31, iy)))
			var off := Vector2(float(ix) * st + float(hs % 11) - 5.0, float(iy) * st + float((hs >> 4) % 11) - 5.0)
			var d: float = off.length() / r
			if d > 1.0 or d > k:
				continue
			var sz: float = st * (2.1 + float((hs >> 8) % 40) / 100.0) * (1.0 - 0.35 * d)
			var q: Vector2 = p + Vector2(off.x, off.y * gy)
			var edge_a: float = clampf((k - d) / 0.25, 0.0, 1.0)
			cv.draw_texture_rect(_wblob(hs), Rect2(_snap(q - Vector2(sz, sz * gy) * 0.5), Vector2(sz, sz * gy)), false, Color(1, 1, 1, al * edge_a * (0.75 + 0.5 * float((hs >> 12) % 5) / 4.0)))


## 预警（12-02 v8 退回：太淡看不见）：软边墨色半透明实心盘铺满 r（浓度随倒计时 0.45 → 0.8）+ 一道醒目的暗红收缩边
## （3 px、从 r 收到 0.15 r，越接近引爆越深越亮）+ 外沿墨色判定边；最后 0.15 秒整圈闪亮红两下。边缘按哈希起伏，不是规整同心圈
func _blast_warn(w, cv, t: Dictionary, k: float, sd: int, now: float) -> void:
	var r: float = float(t.r)
	var gy: float = g.combat.GROUND_Y
	var p: Vector2 = t.pos
	var rem: float = float(t.dur) - float(t.t)
	var fl: bool = rem < 0.15 and int(now * 20.0) % 2 == 0
	if rings_on and r <= Rings.R_MAX and wpal != 5:   # 小圈：存着的那份挪过来用（docs/449 §13）
		rings.add(self, w, cv, p, r, k, sd, fl, gy)
		if not rings_hold:
			rings.flush(w, cv)
		return
	if r >= 250.0 or wpal == 5:
		_big_rim_warn(w, cv, t, k, sd, now, fl, 0.15 if r >= 250.0 else 0.55)   # 12-03 协调人：r250 以上的大预警不铺实底（docs/spec/bullets.md §3）；木裂圈不画收缩内圈线
		return
	_ink_disc(cv, p, r, clampf(k * 4.0, 0.0, 1.0), 0.45 + 0.35 * k, sd + 3)
	var n := 32
	var rr: float = r * (1.0 - float(t.get("shrink", 0.85)) * k)
	var ec: Color = _wedge(k, fl)
	var prev := Vector2.INF
	for i in n + 1:
		var a: float = TAU * float(i) / float(n)
		var hs2: int = absi(hash(Vector2i(sd + 5, i % n)))
		var q: Vector2 = _snap(p + Vector2(cos(a), sin(a) * gy) * (rr + float(hs2 % 5) - 2.0))
		if prev != Vector2.INF and hs2 % 11 != 0:
			w.tb_line(prev, q, _wsh(), 5.0)
			w.tb_line(prev, q, Color(ec, 0.75 + 0.25 * k), 3.0)
		prev = q
	prev = Vector2.INF
	for i in n + 1:
		var a2: float = TAU * float(i) / float(n)
		var hs3: int = absi(hash(Vector2i(sd + 9, i % n)))
		var q2: Vector2 = _snap(p + Vector2(cos(a2), sin(a2) * gy) * (r + float(hs3 % 5) - 2.0))
		if prev != Vector2.INF and hs3 % 7 != 0:
			w.tb_line(prev, q2, _wout(k, fl), 2.0)
		prev = q2


## 大预警（r ≥ 250，12-03 协调人审克雷松闪现落击）：只画不规则圈边（半径按噪声起伏 ±10%、有几处断续，专属色判定边 + 深衬线），
## 6–9 道裂缝从圈边往圆心爬（进度 = k，宽窄不一、带分叉），内部只留很淡的暗化（≤ 0.15，按 k 从 0.05 升到 0.15）；最后 0.15 秒圈边闪
func _big_rim_warn(w, cv, t: Dictionary, k: float, sd: int, now: float, fl: bool, fill_max := 0.15) -> void:
	var r: float = float(t.r)
	var gy: float = g.combat.GROUND_Y
	var p: Vector2 = t.pos
	var N := 48
	var wav: float = 0.25 if wpal in [7, 10] and canon.on() else 1.0   # 双王的大圈另有一道准的判定线，起伏一大两条就对不上（决胜大招 r440 差出 40 多）
	var pts: Array = []
	for i in N:
		var a: float = TAU * float(i) / float(N)
		var nz: float = 0.06 * sin(a * 3.0 + float(sd % 11)) + 0.03 * sin(a * 7.0 + float(sd % 5)) + float(absi(hash(Vector2i(sd, i))) % 5 - 2) / 100.0
		pts.append(p + Vector2(cos(a), sin(a) * gy) * r * (1.0 + nz * wav))
	var poly := PackedVector2Array()
	for q in pts:
		poly.append(_snap(q))
	var fc: Color = Color(0.03, 0.02, 0.05) if fill_max <= 0.15 or wpal == 0 else (WPAL[wpal][0] as Color)
	w.tb_polygon(poly, Color(fc, fill_max * (0.35 + 0.65 * k)))
	for i in N:
		var hs: int = absi(hash(Vector2i(sd + 3, i)))
		if hs % 9 == 0:
			continue
		var q0: Vector2 = _snap(pts[i])
		var q1: Vector2 = _snap(pts[(i + 1) % N])
		w.tb_line(q0, q1, _wsh(), 6.0)
		w.tb_line(q0, q1, _wout(k, fl) if not fl else _wedge(k, fl), 3.0)
	var nc: int = 6 + sd % 4
	for i in nc:
		var hs2: int = absi(hash(Vector2i(sd + 17, i)))
		var j: int = int(float(N) * (float(i) + float(hs2 % 60) / 100.0) / float(nc)) % N
		var q: Vector2 = pts[j]
		var L: float = (q - p).length() * (0.55 + 0.3 * float((hs2 >> 6) % 10) / 10.0)
		_crack_col(w, q, (p - q).angle(), L, k, sd + i * 7, Color(_wedge(k, fl), 0.85), _wsh(), 4.0)
	w.tb_flush()


## 引爆（12-02 v8 退回：只冒一小团）：白热一帧（圈心不规整的亮块）→ 墨团 0.25 秒从圈心炸满整个 r → 墨烟四面扇起上扬 →
## 细红裂纹从圈心往外（_impact 全向）；2 px 轻震。墨盘淡出时国度格接着从中心往外铺（_kd_grid blast 分支）
func _blast_fx(w, x: Dictionary, t: float, life: float, first: bool) -> void:
	var p: Vector2 = x.pos
	var r: float = float(x.r)
	var gy: float = g.combat.GROUND_Y
	if first:
		bevents.append(["imp", p, rng.randf() * TAU, g.t, 0, 1 + rng.randi() % 9973, true])
		for i in 7:
			var hs: int = absi(hash(Vector2i(int(p.x), i)))
			var aa: float = float(hs % 628) / 100.0
			var out := Vector2(cos(aa), sin(aa) * gy)
			_fog(p + out * r * (0.05 + float((hs >> 7) % 60) / 100.0), 2, 0.6 + float((hs >> 3) % 30) / 100.0, 0.02 * float(i % 3), false, 0.7 + float((hs >> 11) % 60) / 100.0, out * (80.0 + float((hs >> 9) % 100)) + Vector2(0, -50.0 - float((hs >> 13) % 60)))
		sparks(p + Vector2(0, -8), -PI * 0.5, PI, 10, 320.0, BLOOD, true, 0.3)
		g.world.kick(Vector2.from_angle(rng.randf() * TAU), 2, 0.1)
	var u: float = clampf(t / maxf(0.05, life), 0.0, 1.0)
	if t < 0.034:   # 白热一帧：圈心不规整亮块（约 0.4 r）
		var pts := PackedVector2Array()
		for i in 10:
			var a: float = TAU * float(i) / 10.0
			var jj: float = 0.6 + 0.4 * float(absi(hash(Vector2i(int(p.y), i))) % 100) / 100.0
			pts.append(_snap(p + Vector2(cos(a), sin(a) * gy) * r * 0.4 * jj))
		w.tb_poly(pts, Color(1.0, 0.96, 0.9, 0.95))
	elif t < 0.1:
		var pts2 := PackedVector2Array()
		for i in 10:
			var a2: float = TAU * float(i) / 10.0
			var jj2: float = 0.6 + 0.4 * float(absi(hash(Vector2i(int(p.y), i))) % 100) / 100.0
			pts2.append(_snap(p + Vector2(cos(a2), sin(a2) * gy) * r * 0.45 * jj2))
		w.tb_poly(pts2, Color(BLOOD[2], 0.8 * (1.0 - (t - 0.034) / 0.066)))
	var gr: float = 1.0 - pow(1.0 - clampf(t / 0.25, 0.0, 1.0), 2.0)
	_ink_disc(g.wcv, p, r * 1.05, gr, 0.95 * (1.0 - clampf((u - 0.7) / 0.3, 0.0, 1.0)), int(p.x) * 7 + int(p.y))


## 游荡者「黑毯之刃」：国度黑雾里一前两后竖起 3 把黑刃（0–0.2 秒冒头），0.3 秒时一起朝队长倒下斩出（r70 小刀光，同刃波 40°），之后沉回雾里
func _kblade(w, ev: Array, age: float) -> void:
	var p: Vector2 = ev[1]
	var ka: float = float(ev[2])
	var kd := Vector2.from_angle(ka)
	var kn := kd.orthogonal()
	var sink: float = clampf((0.62 - age) / 0.2, 0.0, 1.0)
	var lean: float = clampf((age - 0.3) / 0.08, 0.0, 1.0) * 0.9
	for j in 3:
		var hk: float = clampf((age - 0.05 * float(j)) / 0.15, 0.0, 1.0)
		hk = 1.0 - (1.0 - hk) * (1.0 - hk)
		var base: Vector2 = p + kn * (float(j) - 1.0) * 20.0 - kd * absf(float(j) - 1.0) * 8.0
		_rise_blade(w, base, (30.0 + 6.0 * float((j + 1) % 2)) * hk * sink, kd, lean, 9.0)
	if age >= 0.3:
		if not ev[4]:
			ev[4] = true
			sparks(p + kd * 40.0, ka, 0.7, 8, 300.0, BLOOD, true, 0.25)
			_fog(p, 3, 0.6, 0.0, false, 1.3, kd * 140.0 + Vector2(0, -30))
		_big_slash2(w, g.wcv, p, ka, 70.0, age - 0.3, PI * 20.0 / 180.0, 0.1)

## ---- 同行者（docs/393 §15.9：「它为死亡铺就了黑色的地毯，杀不死它的，都将与它同行」）：倒在它刀下的亡者残影。
## 利刃本体走路帧缩小一号（0.8）、压成 3 档暗色剪影（刃口红、眼睛换红），下摆按像素散成黑雾；半透明。
## 从黑毯里先头后脚地升起（0.8 秒，脚下黑雾翻涌）；走着时脚下拖黑雾；举刀 0.35 秒：描边换暗红；挥刀出一道 30° 小刀光
## 同行者帧条：取利刃待机条（披风飘、不迈步——亡魂本来就是飘着的；12-02 走路条换成 8 帧迈步后，这里还按 6 帧切走路条，
## 每帧切到两帧交界、人形跟着时钟滑动，读成「随从不断循环播放」）。帧数 / 时长从 enemy_redraw 读，不写死
const SHADE_SRC := "e_sami_blade"

var SHADE_N := 6

var shade_dt := 0.333

const SHADE_C := [Color(0.06, 0.05, 0.1), Color(0.2, 0.19, 0.28), Color(0.42, 0.42, 0.52)]   # 暗 / 中 / 亮三档拉开（v1 三档太近读成一团黑）

const SHADE_RIM := Color(0.86, 0.9, 0.97)   # 左上冷色边光：亡魂的轮廓

var shade_tex: Array = []    # 0..5 平常、6..11 举刀（暗红描边）

var shade_ok := true


var _shade_img: Image = null   # 烘到一半：原帧条


func _shade_bake() -> void:
	while not _shade_step():
		pass


## 一步烘一帧（平常、举刀各 SHADE_N 帧）；都有了或没法烘返回 true
func _shade_step() -> bool:
	if not shade_ok or shade_tex.size() >= SHADE_N * 2:
		return true
	if _shade_img == null:
		shade_ok = false
		var src = load("res://art/enemies/sami/%s.png" % SHADE_SRC)
		if src == null:
			return true
		var img: Image = (src as Texture2D).get_image()
		if img == null:
			return true
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var rd: Dictionary = Art.enemy_redraw(SHADE_SRC)
		var nfr: int = int(rd.get("frames", 6))
		if nfr < 1 or img.get_width() % nfr != 0:
			push_error("同行者帧条 %s 宽 %d 不能按 %d 帧整除（帧条换过帧数？）" % [SHADE_SRC, img.get_width(), nfr])
			return true
		SHADE_N = nfr
		shade_dt = float(rd.get("duration", 2.0)) / float(nfr)
		shade_ok = true
		_shade_img = img
		return false
	var img: Image = _shade_img
	var hot: int = shade_tex.size() / SHADE_N
	var f: int = shade_tex.size() % SHADE_N
	var fw: int = img.get_width() / SHADE_N
	var fh: int = img.get_height()
	var nw: int = int(round(float(fw) * 0.8))
	var nh: int = int(round(float(fh) * 0.8))
	var fr: Image = img.get_region(Rect2i(f * fw, 0, fw, fh))
	fr.resize(nw, nh, Image.INTERPOLATE_NEAREST)
	var out := Image.create(nw, nh, false, Image.FORMAT_RGBA8)
	var m := PackedByteArray()
	m.resize(nw * nh)
	for y in nh:
		var fade: float = clampf((float(y) / float(nh) - 0.6) / 0.32, 0.0, 1.0)
		for x in nw:
			var c: Color = fr.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if float(absi(hash(Vector2i(x * 7 + f, y))) % 100) / 100.0 < fade:
				continue
			m[y * nw + x] = 1
			var col: Color
			if c.r > 0.3 and c.r > c.g * 1.8:
				col = BLOOD[1]
			elif c.b > 0.45 and c.g > 0.45 and c.r < 0.4:
				col = BLOOD[2]
			else:
				var lum: float = 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
				col = SHADE_C[2] if lum > 0.5 else (SHADE_C[1] if lum > 0.22 else SHADE_C[0])
			out.set_pixel(x, y, col)
	for y in nh:
		for x in nw:
			if m[y * nw + x] == 1 and ((y > 0 and m[(y - 1) * nw + x] == 0) or (x > 0 and m[y * nw + x - 1] == 0)) and y < int(float(nh) * 0.6):
				out.set_pixel(x, y, SHADE_RIM)
	var oc: Color = BLOOD[2] if hot == 1 else OLC
	for y in nh:
		for x in nw:
			if m[y * nw + x] == 1:
				continue
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + dd.x
				var yy: int = y + dd.y
				if xx >= 0 and yy >= 0 and xx < nw and yy < nh and m[yy * nw + xx] == 1:
					out.set_pixel(x, y, oc)
					break
	shade_tex.append(ImageTexture.create_from_image(out))
	if shade_tex.size() >= SHADE_N * 2:
		_shade_img = null
		return true
	return false


func _draw_shades(w, e: Dictionary, now: float) -> void:
	var shs: Array = e.get("shades", [])
	if shs.is_empty():
		return
	if shade_tex.size() < SHADE_N * 2:
		if not shade_ok:
			return
		_shade_bake()
		if shade_tex.size() < SHADE_N * 2:
			return
	w.tb_flush()
	var cv = g.wcv
	for i in shs.size():
		var sh: Dictionary = shs[i]
		var sp: Vector2 = sh.pos
		if not sh.has("fx_r0"):
			sh["fx_r0"] = float(sh.get("rise", now))
		var hk: float = clampf((now - float(sh.fx_r0)) / 0.8, 0.0, 1.0)
		hk = 1.0 - pow(1.0 - hk, 3.0)
		if hk < 1.0 and rng.randf() < 0.5:
			_fog(sp + Vector2(rng.randf_range(-14, 14), rng.randf_range(-4, 4)), 1, 0.6, 0.0, true, 0.9, Vector2(0, -10))
		elif rng.randf() < 0.1:
			_fog(sp + Vector2(rng.randf_range(-10, 10), 2), 1, 0.6, 0.0, true, 0.6, Vector2(0, -6))   # 脚下拖黑雾
		var hot: bool = float(sh.get("swing", 0.0)) > now
		if sh.has("swing") and now >= float(sh.swing) and float(sh.get("fx_sw", -1.0)) != float(sh.swing):
			sh["fx_sw"] = float(sh.swing)
			bevents.append(["beat", sp, (g.ppos - sp).angle(), now, false, 0.0])
		var fr: int = int((now + float(i) * 0.37) / shade_dt) % SHADE_N
		var tx: Texture2D = shade_tex[fr + (SHADE_N if hot else 0)]
		var W: float = float(tx.get_width())
		var H: float = float(tx.get_height())
		var vis: float = floorf(H * hk)
		if vis < 1.0:
			continue
		var ax: float = floorf(W * 0.535)
		var ay: float = floorf(H * 0.9245)
		var bob: float = 2.0 * roundf(sin(now * 2.4 + float(i) * 1.7))
		var feet: Vector2 = _snap(sp + Vector2(0, bob))
		var fx: float = SHADE_FLIP * (1.0 if g.ppos.x >= sp.x else -1.0)
		cv.draw_set_transform(feet, 0.0, Vector2(PX * fx, PX))
		var mod: Color = Color(1, 1, 1, 0.9)
		if hot and float(sh.swing) - now > 0.2:
			mod = Color(1.9, 1.6, 1.6, 0.95)   # 举刀那一下整体亮一下
		cv.draw_texture_rect_region(tx, Rect2(-ax, -vis + (H - ay) * hk, W, vis), Rect2(0, 0, W, vis), mod)
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if hk < 0.95:
			continue
		# 一截刃（读「同僚 / 内卫」）：平时刀尖朝前下垂；举刀时举过头、刃口亮红；红眼一点
		var f2: float = 1.0 if g.ppos.x >= sp.x else -1.0
		var hand: Vector2 = feet + Vector2(f2 * 12.0, -34.0)
		var bd: Vector2 = Vector2(f2 * 0.85, 0.55).normalized() if not hot else Vector2(f2 * 0.35, -0.95).normalized()
		var tip: Vector2 = hand + bd * 34.0
		var bn: Vector2 = bd.orthogonal()
		w.tb_poly(PackedVector2Array([_snap(hand - bn * 5.0), _snap(tip), _snap(hand + bn * 5.0)]), OLC)
		w.tb_poly(PackedVector2Array([_snap(hand - bn * 3.0), _snap(tip - bd * 2.0), _snap(hand + bn * 3.0)]), SHADE_C[2] if not hot else BLOOD[1])
		w.tb_line(_snap(hand + bn * 2.0), _snap(tip - bd * 4.0), BLOOD[2] if hot else Color(0.85, 0.88, 0.95), 2.0)
		var eye: Vector2 = feet + Vector2(f2 * 6.0, -64.0)
		_trect(w, Rect2(_snap(eye) - Vector2(2, 2), Vector2(8, 6)), OLC)
		_trect(w, Rect2(_snap(eye), Vector2(4, 2)), Color(1.0, 0.25, 0.15) if not hot else Color(1, 0.95, 0.85))
	w.tb_flush()
	cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const SHADE_FLIP := 1.0   # 精灵缺省朝向（1 = 原图朝右）


func _trect(w, r: Rect2, col: Color) -> void:
	w.tb_quad(r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y), col)

## 国度（11-30 利刃 v1 意见：黑烟团铺地读成满地黑棉花、淹没同行者）：地面压暗——外圈 / 内圈两档色带（和刑道 / 斩击预警同一套深蓝灰，
## 但只压一半，比预警浅，招式预警在上面仍然更深），边缘宽窄起伏；里面几缕黑烟丝（2 px 竖丝，底浓顶淡、轻轻摆）。黑毯 / 连片 = 同色压暗带
## 减负同局对照（--sfxab=N：每 N 帧在新 / 旧写法间轮换，--prof 分段名后缀 _a 新 / _b 旧；不碰 g.perf_alt，那个会连带切别的系统）
var _ab_n := -1

var _ab_alt := false


func _alt() -> bool:
	return _ab_alt


func _ab_tick() -> void:
	if _ab_n < 0:
		_ab_n = 0
		var ml = Engine.get_main_loop()
		var cfg = ml.root.get_node_or_null("Cfg") if ml is SceneTree else null   # 别直接引用自动加载（-s 契约测试编译不过）
		for a in (cfg.dev_args() if cfg != null else []):
			if a.begins_with("--sfxab="):
				_ab_n = int(a.substr(8))
	if _ab_n > 0:
		_ab_alt = (Engine.get_process_frames() / _ab_n) % 2 == 1


func _pk(k: String) -> String:
	return k + ("_b" if _ab_alt else "_a") if _ab_n > 0 else k

var _kd_cache := {}   # 国度压暗扇形顶点缓存 Vector3i(种子, 档, 半径) → [圆心, 顶点]

const KD_COL := [Color(0.45, 0.59, 0.67), Color(0.39, 0.52, 0.61)]   # 雪地色与 BAND_COL[0 / 1] 各取一半


func _kd_ink(cv, km, now: float) -> void:
	var w = g.world
	var gy: float = g.combat.GROUND_Y
	var vr: Rect2 = Rect2(g.cam.position - get_viewport_half() - Vector2(200, 200), get_viewport_half() * 2.0 + Vector2(400, 400))
	for k in km.list:
		if k.kind == "nursery":
			continue
		var age: float = now - float(k.born)
		var fade: float = 1.0
		if float(k.life) > 0.0:
			fade = clampf((float(k.born) + float(k.life) - now) / 0.6, 0.0, 1.0)
		if fade <= 0.0:
			continue
		var rev: float = clampf(age / 0.6, 0.0, 1.0) * fade
		var r: float = float(k.r)
		var sd: int = absi(hash(Vector2i(int(k.pos.x), int(k.pos.y)))) % 9973
		if k.has("b"):
			var L: float = (k.pos as Vector2).distance_to(k.b)
			if L < 4.0:
				continue
			var dd: Vector2 = ((k.b as Vector2) - (k.pos as Vector2)) / L
			_dark_strip(w, k.pos, dd, L, L, r * 1.2 * rev, sd, KD_COL[0], false)   # 黑毯连片：压暗减半、宽度收窄 1/3
			continue
		if not vr.grow(r).has_point(k.pos):
			continue
		for band in 2:
			var rr: float = r * (1.0 if band == 0 else 0.62) * rev
			if rr < 6.0 or km._in_cut(k.pos):
				continue
			if _alt():   # --sfxab 同局对照：旧写法（每帧重算顶点 + 任意多边形三角化）
				var nseg0: int = clampi(int(TAU * rr / 18.0), 10, 48)
				var pts0 := PackedVector2Array()
				for i in nseg0:
					var aa0: float = TAU * float(i) / float(nseg0)
					var jit0: float = 1.0 + 0.09 * float(absi(hash(Vector2i(sd + band * 31, i))) % 5 - 2) / 2.0
					pts0.append(_snap((k.pos as Vector2) + Vector2(cos(aa0), sin(aa0) * gy) * rr * jit0))
				w.tb_polygon(pts0, KD_COL[band])
				continue
			# 12-01 减负：近圆星形（抖动 ±9%），从中心扇形填充（不三角化）；顶点按（国度, 档, 半径）缓存，铺开 / 消散时半径在变才重算
			var ck := Vector3i(sd, band, int(rr))
			var fan = _kd_cache.get(ck)
			if fan == null or (fan[0] as Vector2) != (k.pos as Vector2):
				var nseg: int = clampi(int(TAU * rr / 18.0), 10, 48)
				var pts := PackedVector2Array([_snap(k.pos)])
				for i in nseg + 1:
					var aa: float = TAU * float(i % nseg) / float(nseg)
					var jit: float = 1.0 + 0.09 * float(absi(hash(Vector2i(sd + band * 31, i % nseg))) % 5 - 2) / 2.0
					pts.append(_snap((k.pos as Vector2) + Vector2(cos(aa), sin(aa) * gy) * rr * jit))
				fan = [k.pos, pts]
				if _kd_cache.size() > 256:
					_kd_cache.clear()
				_kd_cache[ck] = fan
			w.tb_poly(fan[1], KD_COL[band])
		# 烟丝：几缕 2 px 黑丝从地面往上飘（底浓顶淡用两段色）
		var m: int = clampi(int(r / 30.0), 2, 5)
		for i in m:
			var hs: int = absi(hash(Vector2i(sd + 9, i)))
			var aa2: float = float(hs % 628) / 100.0
			var q: Vector2 = (k.pos as Vector2) + Vector2(cos(aa2), sin(aa2) * gy) * r * 0.7 * sqrt(float((hs / 628) % 100) / 100.0) * rev
			if km._in_cut(q):
				continue
			var ph: float = fmod(now * 0.6 + float(hs % 100) / 100.0, 1.0)
			var hh: float = (14.0 + float(hs % 10)) * rev
			var sw: float = 3.0 * sin(now * 2.0 + float(i))
			w.tb_line(_snap(q), _snap(q + Vector2(sw * 0.5, -hh * 0.5)), FOG[0], 2.0)
			w.tb_line(_snap(q + Vector2(sw * 0.5, -hh * 0.5)), _snap(q + Vector2(sw, -hh * (0.8 + 0.3 * ph))), FOG[1], 2.0)
	for l in km.links:
		var a3: Vector2 = l[0].pos
		var b3: Vector2 = l[1].pos
		var L3: float = a3.distance_to(b3)
		if L3 > 4.0:
			_dark_strip(w, a3, (b3 - a3) / L3, L3, L3, float(l[2]) * 1.2, absi(hash(Vector2i(int(a3.x), int(b3.y)))) % 997, KD_COL[0], false)
	w.tb_flush()


## 长冬冰柱（木裂）：深青冰柱（六棱，两面明暗 + 冰白棱线），顶上积雪
func _ice_pillar(w, p: Vector2, h: float, wd: float, indigo := false) -> void:
	if h < 2.0:
		return
	var hw: float = wd * 0.5
	var sd: int = absi(hash(Vector2i(int(p.x), int(p.y)))) % 97
	# 落影 + 底部碎冰
	w.tb_quad(_snap(p + Vector2(-hw - 10, -2)), _snap(p + Vector2(hw + 14, -2)), _snap(p + Vector2(hw + 10, 5)), _snap(p + Vector2(-hw - 6, 5)), Color(0.1, 0.16, 0.2, 0.45))
	# 暗描边（略收的上端 + 不齐的冰凌顶）
	var top := [Vector2(-hw, -h + 2), Vector2(-hw * 0.5, -h - 8), Vector2(0, -h - 2), Vector2(hw * 0.45, -h - 12), Vector2(hw, -h)]
	var outl := PackedVector2Array([p + Vector2(-hw - 4, 3)])
	for q in top:
		outl.append(p + q * Vector2(1.12, 1.0) + Vector2(0, -3))
	outl.append(p + Vector2(hw + 4, 3))
	w.tb_poly(outl, OLC)
	# 木芯暗面（左）/ 冰壳亮面（右）
	w.tb_poly(PackedVector2Array([p + Vector2(-hw, 0), p + Vector2(-hw, -h + 2), p + Vector2(-hw * 0.5, -h - 8), p + Vector2(-hw * 0.05, -h - 3), p + Vector2(-hw * 0.05, 0)]), Color(0.16, 0.18, 0.46) if indigo else Color(0.16, 0.2, 0.2))
	w.tb_poly(PackedVector2Array([p + Vector2(-hw * 0.05, 0), p + Vector2(-hw * 0.05, -h - 3), p + Vector2(hw * 0.45, -h - 12), p + Vector2(hw, -h), p + Vector2(hw, 0)]), Color(0.4, 0.46, 0.92) if indigo else TEALC[2])   # 12-03：木裂冰柱亮面暗红 → 中灰（暗红 + 薄荷绿亮面读成红绿条码）
	w.tb_poly(PackedVector2Array([p + Vector2(hw * 0.45, -2), p + Vector2(hw * 0.45, -h - 10), p + Vector2(hw, -h), p + Vector2(hw, -2)]), Color(0.74, 0.78, 1.0) if indigo else Color(0.8, 0.84, 0.92))
	# 木纹竖线（暗面；雪祀靛冰柱不画）
	for i in (0 if indigo else 2):
		var xx: float = -hw * (0.75 - 0.35 * float(i))
		w.tb_line(_snap(p + Vector2(xx, -4)), _snap(p + Vector2(xx + 1.0, -h + 6)), Color(0.08, 0.1, 0.1), 2.0)
	# 横向冰裂（按种子错开高度）
	for i in 3:
		var yy: float = -h * (0.25 + 0.22 * float(i)) - float((sd + i * 13) % 7)
		var x0: float = -hw * 0.05
		_crack_col(w, p + Vector2(x0, yy), -0.15 + 0.3 * float((sd + i) % 2), hw * 0.95, 1.0, sd + i * 5, Color(0.9, 1.0, 0.98), OLC, 2.0)
	# 顶上积雪 + 冰凌
	w.tb_poly(PackedVector2Array([p + Vector2(-hw * 1.05, -h + 3), p + Vector2(-hw * 0.5, -h - 9), p + Vector2(0, -h - 4), p + Vector2(hw * 0.45, -h - 13), p + Vector2(hw * 1.05, -h + 1), p + Vector2(0, -h + 4)]), ICEL[0])
	for i in 3:
		var ix: float = -hw * 0.6 + hw * 0.6 * float(i)
		w.tb_poly(PackedVector2Array([p + Vector2(ix - 3, -h + 3), p + Vector2(ix + 3, -h + 3), p + Vector2(ix, -h + 12 + float((sd + i) % 3) * 3.0)]), ICEL[1])
	# 底部一圈碎冰块
	for i in 3:
		_ice_chunk(w, p + Vector2(-hw - 4 + (hw + 4) * float(i), 2), p.y + 2.0, 5.0, float(sd + i), 1.0)


## 寒冷条 / 冻结（themes/sami/mech/mech_cold.draw_ground 调，协调人 11-26：脚下细弧 / 冻结细圈读成白细圆）：
## 寒冷值 = 脚下一段连续霜带弧（冰带贴图，宽 6）；冻结 = 队长身上罩一块冰壳（冰晶块 + 霜点，不画圈）
func cold_draw(cold: float, frozen: float) -> void:
	_fin_tex()
	var cv = g.wcv
	var gy: float = g.combat.GROUND_Y
	var p: Vector2 = g.ppos + Vector2(0, 6)
	var k: float = clampf(cold / 100.0, 0.0, 1.0)
	var n: int = int(24.0 * k)
	for i in n:
		var a0: float = -PI * 0.5 + TAU * float(i) / 24.0
		var a1: float = -PI * 0.5 + TAU * float(i + 1) / 24.0
		_band_tex(cv, ice_band, _gpoly_ring(p, 26.0, gy, a0), _gpoly_ring(p, 26.0, gy, a1), 6.0, 0.95)
	if frozen > 0.0:
		frozen_shell = frozen

var frozen_shell := 0.0


func _frozen_front(w) -> void:
	if frozen_shell <= 0.0 or g.frozen_t <= 0.0:
		frozen_shell = 0.0
		return
	var p: Vector2 = g.ppos
	for q in [[Vector2(-14, -6), 13.0, 0.3], [Vector2(12, -12), 15.0, 1.4], [Vector2(-4, -34), 14.0, 2.2], [Vector2(10, -42), 10.0, 0.9], [Vector2(-12, -52), 9.0, 2.8]]:
		_ice_chunk(w, p + q[0], p.y + q[0].y, float(q[1]), float(q[2]), 0.85)
	if rng.randf() < 0.3:
		_icefog(p + Vector2(rng.randf_range(-16, 16), -10), Vector2(0, -12), 0.6, 24.0, 0.6)


## 暴风雪顶层（12-18 v9）：密集横飞的硬像素雪粒（长拖尾、略往南斜，顺风高速）铺满风雪区，越靠前沿越密；
## 前沿一道翻滚的碎雪墙（硬像素块参差堆叠、10 Hz 重排）标出风雪区边界。位置全按哈希 + 时间算
var _bz_tab: Array = []   # 飞雪每一片不变的部分：[横向位置, 竖向位置, 快慢, 颜色 + 大小]
var _bz_wall: Array = []  # 前沿碎雪墙这一拍的排法：[拍, 北界, 南界, 方向, 浓淡, …_bz_bits]


func _blizzard(w, cv, e: Dictionary, bz: Dictionary, now: float) -> void:
	var st: Array = g.bai.boss("will").bz_state(bz, now)
	var fr: float = float(st[0])
	var al: float = float(st[1])
	if fr < 4.0 or al <= 0.0:
		return
	var sd: float = float(bz.dir)
	var x0: float = float(bz.x0)
	var yn: float = float(bz.yn)
	var ys: float = float(bz.ys)
	var H: float = ys - yn
	var per: float = float(bz.len) + 80.0
	var wy := 0.16   # 风略往南斜
	# 拖尾两端都对齐到格子、只有一格宽，在低分辨率世界层里收成零面积，一直没画出来过；用户 12-18 批的画面就是没有拖尾的，所以这一层开着时不画
	#（docs/449 §7：补出来是一千六百多条，会盖花子弹和队长）。画质「低」没有这一层，拖尾原来就看得见，照旧
	var tails: bool = not g.optical_lo or w._tbb.grid_lines
	# 飞雪：铺满整区的 + 前沿 140 px 加密的一批
	if _bz_tab.is_empty():
		var b0 := PackedFloat64Array()
		var b1 := PackedFloat64Array()
		var b2 := PackedFloat64Array()
		var b3 := PackedByteArray()
		for gi in 1700:
			var hg: int = absi(hash(Vector2i(gi, 9203)))
			b0.append(float(hg % 1000) / 1000.0)
			b1.append(float((hg >> 10) % 1000) / 1000.0)
			b2.append(620.0 + float((hg >> 20) % 520))
			b3.append((0 if (hg >> 6) % 4 != 0 else 1) + (0 if (hg >> 8) % 3 != 0 else 2))
		_bz_tab = [b0, b1, b2, b3]
	var tu: PackedFloat64Array = _bz_tab[0]
	var tv: PackedFloat64Array = _bz_tab[1]
	var ts: PackedFloat64Array = _bz_tab[2]
	var tb: PackedByteArray = _bz_tab[3]
	var vr: Rect2 = w.view_rect(110.0)
	var vx0: float = vr.position.x
	var vy0: float = vr.position.y
	var vx1: float = vr.end.x
	var vy1: float = vr.end.y
	# 一千多片：先各写进定长数组，最后一次并进三角形批（逐片走 tb_quad 一帧要 7 毫秒多，docs/50 §54.20）
	var fs: Array = [Color(ICEL[0], 0.55 * al), Color(ICEL[1], 0.55 * al)]   # 离前沿 300 像素以外：一个浓淡
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.resize(1700 * 6)
	cols.resize(1700 * 6)
	var n := 0
	var fa: float = fr - 140.0
	var last: int = 1700 if maxf(x0 + sd * fa, x0 + sd * fr) >= vx0 and minf(x0 + sd * fa, x0 + sd * fr) <= vx1 else 1200   # 前沿不在屏幕里：加密的那批整批不算
	for gi in last:
		var spd: float = ts[gi]
		var pu: float = fposmod(tu[gi] * per + now * spd, per) - 40.0 if gi < 1200 else fa + fposmod(tu[gi] * 140.0 + now * spd, 140.0)
		if pu > fr or pu < -40.0:
			continue
		var px: float = x0 + sd * pu
		if px < vx0 or px > vx1:
			continue
		var py: float = yn + fposmod(tv[gi] * H + now * spd * wy, H)
		if py < vy0 or py > vy1:
			continue
		var k: int = tb[gi]
		var q: Vector2 = (Vector2(px, py) / PX).floor() * PX
		var c: Color = fs[k & 1]
		if fr - pu < 300.0:
			c = Color(ICEL[k & 1], (0.55 + 0.4 * clampf(1.0 - (fr - pu) / 300.0, 0.0, 1.0)) * al)
		var gs: float = 4.0 if k & 2 else 2.0
		var q2: Vector2 = q + Vector2(gs, gs)
		if tails:   # 画质「低」：一片一条尾巴，挨着画
			var ga: float = (0.55 + 0.4 * clampf(1.0 - (fr - pu) / 300.0, 0.0, 1.0)) * al
			w.tb_line(_snap(Vector2(px, py) - Vector2(sd, wy).normalized() * (spd * 0.07)), q, Color(c, 0.5 * ga), 2.0)
			w.tb_quad(q, q + Vector2(gs, 0), q2, q + Vector2(0, gs), c)
			continue
		pts[n] = q
		pts[n + 1] = q + Vector2(gs, 0)
		pts[n + 2] = q2
		pts[n + 3] = q
		pts[n + 4] = q2
		pts[n + 5] = q + Vector2(0, gs)
		cols[n] = c
		cols[n + 1] = c
		cols[n + 2] = c
		cols[n + 3] = c
		cols[n + 4] = c
		cols[n + 5] = c
		n += 6
	# 前沿碎雪墙：每秒重排 10 次，两次之间只跟着前沿平移
	var fx: float = x0 + sd * fr
	var tk: int = int(now * 10.0)
	if last == 1700:
		if _bz_wall.is_empty() or _bz_wall[0] != tk or _bz_wall[1] != yn or _bz_wall[2] != ys or _bz_wall[3] != sd or _bz_wall[4] != al:
			_bz_wall = [tk, yn, ys, sd, al] + _bz_bits(yn, ys, sd, tk, al)
		var wx: PackedFloat64Array = _bz_wall[5]
		var wv: PackedFloat64Array = _bz_wall[6]
		var ws: PackedFloat64Array = _bz_wall[7]
		var wc: PackedColorArray = _bz_wall[8]
		pts.resize(n + wx.size() * 6)
		cols.resize(n + wx.size() * 6)
		for i in wx.size():
			if wv[i] < vy0 or wv[i] > vy1:
				continue
			var q: Vector2 = (Vector2(fx + wx[i], wv[i]) / PX).floor() * PX
			var bs: float = ws[i]
			var q2: Vector2 = q + Vector2(bs, bs)
			var c: Color = wc[i]
			pts[n] = q
			pts[n + 1] = q + Vector2(bs, 0)
			pts[n + 2] = q2
			pts[n + 3] = q
			pts[n + 4] = q2
			pts[n + 5] = q + Vector2(0, bs)
			cols[n] = c
			cols[n + 1] = c
			cols[n + 2] = c
			cols[n + 3] = c
			cols[n + 4] = c
			cols[n + 5] = c
			n += 6
	pts.resize(n)
	cols.resize(n)
	w.tb_raw(pts, cols)
	w.tb_flush()
	if al > 0.5 and rng.randf() < 0.7:
		_add(Vector2(fx, rng.randf_range(yn, ys)), Vector2(sd * rng.randf_range(160, 260), rng.randf_range(20, 60)), 0.35, ICEL[0], 2.0, 0)


## 碎雪墙这 0.1 秒里的每一块：[离前沿多远, 高低, 边长, 颜色]
func _bz_bits(yn: float, ys: float, sd: float, tk: int, al: float) -> Array:
	var ox := PackedFloat64Array()
	var oy := PackedFloat64Array()
	var os := PackedFloat64Array()
	var oc := PackedColorArray()
	var yy: float = yn
	var row := 0
	while yy < ys:
		var hb: int = absi(hash(Vector2i(row, tk)))
		for j in 3 + hb % 4:
			var hj: int = absi(hash(Vector2i(row * 13 + j, tk + 7)))
			ox.append(sd * (-float(hj % 44) + 10.0))   # 往风雪区里堆，少量探出前沿
			oy.append(yy + (float((hj >> 6) % 12) - 6.0))
			os.append([2.0, 4.0, 6.0][hj % 3])
			oc.append(Color(ICEL[(hj >> 3) % 3], (0.6 + 0.35 * float(hj % 2)) * al))
		yy += 10.0
		row += 1
	return [ox, oy, os, oc]


## ---- 雪崩 v4 / 冰凌列落砸坑（12-09 用户定）。雪崩 = 雾层之上、单位之下按前沿铺一层翻涌的雪团 + 投影 + 身后刨痕（_aval_lane）；
## 砸坑 = 按小块重画地砖（_gblit）。不读屏（iOS / WebKit 网页中途拷屏会丢画面，settings.screen_copy_ok）；判定不变（will.gd _tick_aval / _lance_at）
var _av_last := {}         # 最近一次雪崩：e.aval 到期被删以后，雪幕边界那几个缺口再留一会儿
var lcraters: Array = []   # 冰凌列落落点 [pos, t0]


## 把世界坐标 src 那块地面（地砖区块 + 光学噪点层）重画到 src + off，颜色乘 mod（>1 提亮）
func _gblit(cv, src: Rect2, off: Vector2, mod: Color) -> void:
	var mp = g.map
	var C: float = mp.CHUNK
	var gr: Color = mp.grade
	var col := Color(gr.r * mod.r, gr.g * mod.g, gr.b * mod.b, 1.0)
	_gblit_tex(cv, src, off, col, C, true)
	if g.optical_on:
		_gblit_tex(cv, src, off, Color(col.r, col.g, col.b, 0.55), float(mp.NOISE_N) * float(mp.px), false)


func _gblit_tex(cv, src: Rect2, off: Vector2, col: Color, per: float, chunk: bool) -> void:
	var mp = g.map
	var y: float = src.position.y
	while y < src.end.y - 0.01:
		var ky: int = floori(y / per)
		var y2: float = minf(src.end.y, float(ky + 1) * per)
		var x: float = src.position.x
		while x < src.end.x - 0.01:
			var kx: int = floori(x / per)
			var x2: float = minf(src.end.x, float(kx + 1) * per)
			var tex = mp._ground_chunk(Vector2i(kx, ky))[0] if chunk else mp._ground_noise()
			if tex != null:
				var sc: float = float(tex.get_width()) / per
				var sz := Vector2(x2 - x, y2 - y)
				cv.draw_texture_rect_region(tex, Rect2(Vector2(x, y) + off, sz), Rect2((Vector2(x, y) - Vector2(float(kx), float(ky)) * per) * sc, sz * sc), col)
			x = x2
		y = y2


## 雪幕边界在顶层、雪崩在地面层：前沿已冲过 y 的雪道里（到收尾前）雪幕边界那排雪团不画 = 雪崩把雪墙冲开
func _aval_gap(x: float, y: float) -> bool:
	if _av_last.is_empty():
		return false
	var av: Dictionary = _av_last
	var yn: float = float(av.n)
	var run: float = (float(av.s) - yn) / float(av.spd)
	for ln in av.lanes:
		var el: float = g.t - float(ln.t0)
		if el <= 0.0 or el > run + 1.2 or x < float(ln.x0) + 10.0 or x > float(ln.x1) - 10.0:
			continue
		if yn + el * float(av.spd) >= y - 60.0:
			return true
	return false


## 雪崩贴图集（一次生成）：第 0 行 AV_NV 种雪团（40 × 28 纹素，1 纹素 = 2 世界像素）：几个高斯鼓包 + 噪点的高度场，
## 边缘按噪点抖成不规整硬边，法线受光（光从西北上方）分 5 档取样张 SNOW 色阶，下沿 1 纹素描暗边；
## 第 1 行（y 64 起）两种刨痕带（48 × 64，上下可平铺）：顺流短雪痕，带中密、两侧稀到 0

## 冰凌列落砸坑（地面层重画，不贴图）：坑沿按角度不规整地顶起（西北受光亮、东南背光暗，约 1/4 处断开），坑心压暗，
## 坑沿内容往外推几像素；约 0.8 秒衰减平复
func _crater_ground(w, cv, now: float, top: bool) -> void:
	if lcraters.is_empty():
		return
	w.tb_flush()
	var gy: float = g.combat.GROUND_Y
	var keep: Array = []
	for cr in lcraters:
		var age: float = now - float(cr[1])
		if age > 2.6 or age < 0.0:
			continue
		keep.append(cr)
		var k: float = exp(-maxf(0.0, age - 0.8) / 0.7) * clampf(age / 0.06, 0.0, 1.0)   # 砸下 0.8 秒保持，之后约 1.5 秒平复
		if k < 0.06:
			continue
		var p: Vector2 = cr[0]
		var sd: int = absi(hash(Vector2i(int(p.x), int(p.y))))
		if top:
			var pts := PackedVector2Array()   # 坑心：半径按哈希起伏的扁椭圆暗面
			for j in 10:
				var aj: float = TAU * float(j) / 10.0
				var rj: float = 15.0 + float(absi(hash(Vector2i(sd, 50 + j))) % 7) - 3.0
				pts.append(_snap(p + Vector2(cos(aj), sin(aj) * gy) * rj))
			w.tb_poly(pts, Color(0.08, 0.1, 0.2, 0.42 * k))
		for i in 12:
			var hs: int = absi(hash(Vector2i(sd, i)))
			if hs % 4 == 0:
				continue
			var an: float = (float(i) + float(hs % 60) / 100.0) * TAU / 12.0
			var dv := Vector2(cos(an), sin(an) * gy)
			var rr: float = 30.0 + float((hs >> 3) % 10)
			var push: float = snappedf(5.0 * k + 2.0, PX)
			var lit: float = dv.normalized().dot(Vector2(-0.6, -0.8))
			var gn: float = snappedf(1.0 + (0.45 if lit > 0.0 else 0.3) * lit * k + 0.1 * k, 0.06)
			var c0: Vector2 = _snap(p + dv * rr - Vector2(8, 5))
			if not top:
				_gblit(cv, Rect2(c0 - _snap(dv * push), Vector2(16, 10)), _snap(dv * push), Color(gn, gn, gn))
			elif lit > 0.1 or lit < -0.3:
				# 坑沿一段弧：迎光翻起的雪（亮）/ 背光的影（暗），内外两圈半径各自起伏
				var a1: float = an + TAU / 12.0 * (0.7 + float((hs >> 7) % 4) * 0.1)
				var ro: float = rr * (1.0 + push / 40.0)
				var ri: float = ro - 6.0 - float((hs >> 11) % 3) * 2.0
				var q0: Vector2 = _snap(p + Vector2(cos(an), sin(an) * gy) * ri)
				var q1: Vector2 = _snap(p + Vector2(cos(an), sin(an) * gy) * ro)
				var q2: Vector2 = _snap(p + Vector2(cos(a1), sin(a1) * gy) * ro)
				var q3: Vector2 = _snap(p + Vector2(cos(a1), sin(a1) * gy) * ri)
				w.tb_quad(q0, q1, q2, q3, Color(0.93, 0.96, 1.0, 0.95 * k) if lit > 0.1 else Color(0.16, 0.18, 0.3, 0.6 * k))
	if not top:
		lcraters = keep


## 日晷：场中一根金橙晷针（光柱从针顶往上淡出），针影 = 暗褐楔形贴地转动，针脚一圈金黄刻度
func _sundial(w, cv, sd: Dictionary, now: float) -> void:
	var pin: Vector2 = sd.pin
	var a: float = float(sd.a)
	var gy: float = g.combat.GROUND_Y
	for i in 24:
		var aa: float = TAU * float(i) / 24.0
		var dd := Vector2(cos(aa), sin(aa) * gy)
		_tick(w, pin + dd * 46.0, dd.normalized(), 12.0 if i % 6 == 0 else 7.0, 5.0 if i % 6 == 0 else 3.0)
	var d := Vector2.from_angle(a)
	var n := d.orthogonal()
	w.tb_poly(PackedVector2Array([pin - n * 22.0, pin + d * 400.0 - n * 6.0, pin + d * 410.0, pin + d * 400.0 + n * 6.0, pin + n * 22.0]), Color(0.2, 0.12, 0.05, 0.72))
	w.tb_poly(PackedVector2Array([pin - n * 12.0, pin + d * 380.0, pin + n * 12.0]), Color(0.12, 0.07, 0.02, 0.8))
	w.tb_poly(PackedVector2Array([pin + Vector2(-8, 2), pin + Vector2(-5, -70), pin + Vector2(0, -78), pin + Vector2(5, -70), pin + Vector2(8, 2)]), LUKA_D)
	w.tb_poly(PackedVector2Array([pin + Vector2(-5, 0), pin + Vector2(-3, -68), pin + Vector2(0, -74), pin + Vector2(0, 0)]), LUKA_O)
	w.tb_poly(PackedVector2Array([pin, pin + Vector2(0, -74), pin + Vector2(3, -68), pin + Vector2(5, 0)]), LUKA)
	w.tb_flush()
	# docs/429 第 5 项：针顶光柱、上升金粒删掉，只留 影楔 + 晷针（针脚刻度算晷针的一部分）


## 沙漏：上下两个三角的边沿一圈沙丘（不平涂），先上半落沙（沙流从高处往下坠），再流到下半
func _hourglass(w, hg: Dictionary, now: float) -> void:
	for i in 2:
		if canon.on() and not hg.get("fx%d" % i, false) and (hg.done[i] or now >= float(hg.t[i]) - 0.02):
			hg["fx%d" % i] = true
			canon.glass_fall(self, hg.tris[i])
		if hg.done[i] and not canon.on():
			continue
		var tri: PackedVector2Array = hg.tris[i]
		var k: float = clampf(1.0 - (float(hg.t[i]) - now) / (1.2 if i == 0 else 2.2), 0.0, 1.0)
		if canon.on():
			var rem: float = float(hg.t[i]) - now
			canon.glass(self, w, hg, i, minf(rem, -0.001) if hg.get("fx%d" % i, false) else rem)   # 星一亮，沙同一帧落
			continue
		for e2 in 3:
			var a: Vector2 = tri[e2]
			var b: Vector2 = tri[(e2 + 1) % 3]
			_fin_tex()
			_band_tex(g.wcv, sand_band, a, b, 10.0 + 6.0 * k, (0.55 + 0.4 * k) if i == 0 or k > 0.3 else 0.35)
		if rng.randf() < 0.9 * (1.0 if i == 0 else k):
			var u: float = rng.randf()
			var v: float = rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var q: Vector2 = tri[0] + (tri[1] - tri[0]) * u + (tri[2] - tri[0]) * v
			_add(q + Vector2(0, -60), Vector2(rng.randf_range(-10, 10), 160), 0.38, SANDC[rng.randi_range(1, 3)], 3.0, 0)
		if not hg.get("fx%d" % i, false) and now >= float(hg.t[i]) - 0.02:
			hg["fx%d" % i] = true
			var cc: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
			for j in 8:
				_spike(tri[0].lerp(cc, 0.3 + 0.1 * float(j % 4)) + (tri[1] - tri[2]) * (float(j) / 8.0 - 0.45) * 0.6, 34.0, 18.0, "lion")   # 路加的招用金色（docs/429b）


## 马鬃旗：木杆 + 顶上一束暗红长鬃（随风摆）
func _standard(w, p: Vector2, now: float) -> void:
	w.tb_line(_snap(p), _snap(p + Vector2(0, -96)), OLC, 6.0)
	w.tb_line(_snap(p), _snap(p + Vector2(0, -94)), Color(0.36, 0.24, 0.14), 3.0)
	var top: Vector2 = p + Vector2(0, -94)
	for k in 3:
		var sw: float = sin(now * 3.0 + float(k)) * 8.0
		var tail := PackedVector2Array([top + Vector2(-3, 0), top + Vector2(-14 - 8 * k + sw, 26 + 8 * k), top + Vector2(-6 - 6 * k + sw, 34 + 10 * k), top + Vector2(3, 4)])
		w.tb_poly(tail, KHAN[0] if k == 0 else (KHAN[1] if k == 1 else KHAN[2]))
	w.tb_poly(PackedVector2Array([top + Vector2(-5, 0), top + Vector2(0, -10), top + Vector2(5, 0)]), LUKA_D)


## 刻度石：暗石碑 + 金黄刻线
func _scale_stone(w, p: Vector2) -> void:
	w.tb_poly(PackedVector2Array([p + Vector2(-18, 3), p + Vector2(-16, -44), p + Vector2(-6, -54), p + Vector2(12, -50), p + Vector2(18, -40), p + Vector2(18, 3)]), OLC)
	w.tb_poly(PackedVector2Array([p + Vector2(-15, 0), p + Vector2(-13, -42), p + Vector2(-5, -50), p + Vector2(0, -48), p + Vector2(0, 0)]), Color(0.36, 0.3, 0.24))
	w.tb_poly(PackedVector2Array([p, p + Vector2(0, -48), p + Vector2(10, -47), p + Vector2(15, -38), p + Vector2(15, 0)]), Color(0.22, 0.18, 0.14))
	for i in 5:
		_tick(w, p + Vector2(-6, -10 - 7.0 * float(i)), Vector2.RIGHT, 10.0 if i % 2 == 0 else 6.0, 3.0)



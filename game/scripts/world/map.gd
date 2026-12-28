## 地图（从 game.gd 拆出）：读 data/maps/<id>.json 主题，负责铺地、道具、大型景物、碰撞、氛围层与溟痕参数。
## 状态全在本模块；绘制通过 g（Game 节点）的 draw_* 进行。新地图 = 新增一份主题 JSON（+ 贴图）。
extends RefCounted

const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 主题数据路径门面（docs/359 §2）
const A = preload("res://scripts/art.gd")
const Look = preload("res://scripts/render/look.gd")
const Dc = preload("res://scripts/render/declutter.gd")   # 后期降噪预设（render/declutter）
const Bal = preload("res://scripts/core/balance.gd")
const FD = preload("res://scripts/render/frame_dst.gd")   # 精灵取帧 + 落点（docs/101 B4 ②）
const FxU = preload("res://scripts/render/fx_unify.gd")   # 特效统一（docs/451 §1，fx/unify）

var g                              # Game (Node2D)
var id := ""
var theme := {}
var tex := {}                      # 主题用到的贴图
var _props_by_name := {}           # 同名条目取主题里第一条，与生成时的遍历顺序一致
const _NO_PROP: Dictionary = {}    # 只在 big_props 里的大景物使用单帧缺省值
var own_col: Dictionary = {}       # 不乘地图统一色调的景物（贴图名 → true）：主题机制临时放进来的，颜色按自己的地面画好了（萨米黄沙幻境的掩体）
var big_skin: Dictionary = {}      # 大景物换皮：原贴图名 → 几张同尺寸的新图（只换画面）
var sort_props: Array = []         # 2.5D：需要与人物前后遮挡的道具 [tex_name, pos, hash]
var big_cache := {}
var big_clear_c := Vector2.ZERO    # 清空大景物的圆（主题机制换场地时设，例：萨米结局四时光之沙；big_clear_r = 0 = 不清）
var big_clear_r := 0.0
var fg_tex: Array = []             # 前景虚化剪影
var fg_px: Array = []              # 前景像素剪影（光学观感下用，docs/130 A3）：原图第一帧的硬边剪影，整数倍放大、最近邻
var snow: Array = []
var ambient := Color(0.16, 0.22, 0.32)
var tile_size := 32.0
var px := 2.0
## 地面区块缓存（性能，协调人 9/30：地面每帧逐格 draw 约 2000 次 + 逐格 hash，约 2 毫秒）：
## 按 CHUNK 世界像素一块，把地砖 + 地形区域块（patches）在贴图原分辨率上合成一张 Image 缓存成贴图，每帧只画可见的几块；
## 道具列表也按块缓存，逐格结果与原来逐格画完全一致（同一 hash、同一变体 / 翻转 / 叠放顺序）
const CHUNK := 512.0
var ground_cache := {}             # Vector2i -> [Texture2D, props]
var _tile_img: Image = null
var _patch_img: Image = null
## 主题软影（萨米 A1 均匀月光，docs/396 §14）：地图 json "shadow" 有就生成一张冷色两档软影（往右下偏的位置直接画在贴图里），
## 替换 g.tex.shadow——干员 / 敌人 / 博士 / 骑士 / 商人画影子的地方都不改；景物影子用同一张图烘进地面区块。没有 "shadow" 的主题用原图
static var _shadow0: Texture2D = null
var shadow_img: Image = null       # 生成的软影（RGBA8），烘景物影子用
var _shadow_tex: Texture2D = null
var _shadow_sc: Dictionary = {}    # 景物影子：目标宽（贴图像素）→ 缩放好的 Image
var look_off := false              # --samiab：同局轮换「雪原氛围层 + 软影」开 / 关（只测帧时用）
## 地面小景物第二版（docs/451 §2.2，render/ground_v2，缺省 0 = 关）：地图 json 的 "v2" 块盖掉同名键（小景物清单成簇、景物影子、预生成），其余键照旧。
## 只换画面：小景物没有碰撞，位置只用哈希、不抽随机数；有碰撞的大景物不在 v2 里。空 = 没开；开着时存 [第二版主题, 原主题] 和各自的区块缓存，
## 让 --optab（OPT_ART451）能同局轮换
var _gv: Array = []
var _gv_cur := 0
var _raw := {}                     # 地图 json 原样（没盖第二版、没盖加选项）：清单里没有的名字照它查帧数
## 影子按实际大小生成（docs/451 §2.1，render/shadow_fine，缺省 0 = 关）：原来所有单位共用一张 16×6 的小图按体型拉大，一格被拉成两三格、
## 偏移也跟着拉大，影子成了阶梯状的一块、离开脚底。开着时一张图里排好十几档大小（一格 = 一个美术像素），画的时候按体型取一档
var shadow_atlas: Texture2D = null
var shadow_cells: Array = []       # 每档 [贴图里的矩形, 世界像素尺寸]，按半径从小到大
var _shadow_ix := PackedByteArray()   # 半径（美术像素，0–63）→ 用哪一档
var _shadow_fine_tex: Texture2D = null   # 开着时替换 g.tex.shadow 的那张（干员等 1:1 画的，只改偏移）
var _shadow_was := false


func _init(game, theme_id := "deep_sea") -> void:
	g = game
	px = g.PX
	load_theme(theme_id)


## 本主题实际用的地图 id：want（设置里的 map_id）在本主题地图目录里有就用它，否则用主题清单 maps.default（萨米等新主题，docs/396）
static func resolve_id(want: String) -> String:
	if FileAccess.file_exists(ThemePack.map_path(want)):
		return want
	return str(ThemePack.manifest().get("maps", {}).get("default", want))


static func list_ids() -> Array:
	var out: Array = []
	var d := DirAccess.open(ThemePack.maps_dir())
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			out.append(f.get_basename())
	return out


## 太亮的小景物换成压暗的那张（地图 json 的 dim 表：贴图名 → 贴图名；docs/396 §15，render/props_dim，缺省 0 = 不换）。
## 只换贴图：摆放按格子哈希、不看贴图名，尺寸也一样，所以位置和影子不变
func _dim_props() -> void:
	if not theme.has("dim") or Bal.v("render/props_dim", 0.0) <= 0.0:
		return
	for pr in theme.get("props", []):
		pr.tex = theme.dim.get(pr.tex, pr.tex)


static var _file_memo: Array = []   # [地图 json 的路径, 解析结果]：精英化演出每次都新建一局，不重复解析（给出去的是整份拷贝；网页不留底）


func load_theme(theme_id: String) -> void:
	id = theme_id
	var path := ThemePack.map_path(theme_id)
	if _file_memo.is_empty() or _file_memo[0] != path:
		var f := FileAccess.open(path, FileAccess.READ)
		_file_memo = [path, JSON.parse_string(f.get_as_text()) if f != null else {}]
	theme = _file_memo[1].duplicate(true)
	if OS.has_feature("web"):
		_file_memo = []
	_dim_props()
	if theme.is_empty():
		push_error("map theme missing: " + path)
		theme = {"tiles": {"tex": "tiles", "size": 32, "variants": 4, "src_px": 16}, "props": [], "big_props": {"list": []}}
	_gv = []
	_gv_cur = 0
	_raw = theme
	if theme.has("v2") and Bal.v("render/ground_v2", 0.0) > 0.0:
		var th2: Dictionary = theme.duplicate()
		th2.merge(theme.v2, true)
		_gv = [[th2, {}], [theme, {}]]
		theme = th2
	_merge_opt()
	tile_size = float(theme.tiles.get("size", 32))
	ground_cache = {}
	ground_tone = Color(0, 0, 0, 0)
	_tile_img = null
	_patch_img = null
	_decal_imgs.clear()
	var amb: Array = theme.get("ambient", [0.16, 0.22, 0.32])
	ambient = _amb_of(amb)
	# 环境光时间关键帧（docs/359 §7、docs/396 §4）：[{"t": 秒, "amb": [r,g,b], "snow": 飘雪可见比例}, …]，按局内时间线性插值；没有就是常量
	amb_keys = theme.get("ambient_keys", [])
	grade = _grade_of(theme.get("grade", [1.0, 1.0, 1.0]))
	snow_k = 1.0
	_env_t = -1.0
	var sn0: Dictionary = theme.get("snow", {})
	var fall: Array = sn0.get("fall", [0.0, -1.0])
	snow_fall = Vector2(float(fall[0]), float(fall[1]))
	tex.clear()
	_load(theme.tiles.tex)
	if theme.has("patches"):
		_load(theme.patches.tex)
	for dd in _decal_list():
		_load(dd.tex)
	if theme.has("relief"):
		_load(theme.relief.tex)
	for n in theme.get("beds", []):
		_load(n)
	_skin_load()
	_index_props()
	for n in theme.get("big_props", {}).get("list", []):
		_load(n)
	if theme.has("mire"):
		_load(theme.mire.tex)
	_mire_v2_load()
	fg_tex.clear()
	fg_px.clear()
	for n in theme.get("foreground", {}).get("tex", []):
		_load(n)
		if tex[n] != null:
			var sil := _silhouettes(tex[n], _frames_of(n))
			fg_tex.append(sil[0])
			fg_px.append(sil[1])
	snow.clear()
	var sn: Dictionary = theme.get("snow", {})
	for i in int(sn.get("count", 0)):
		snow.append({"p": Vector2(g.rng.randf_range(-700, 700), g.rng.randf_range(-400, 400)), "v": g.rng.randf_range(4, 14), "s": g.rng.randf_range(0.0, TAU)})
	var sv: Array = sn.get("speed", [])   # 主题可放大飘雪速度（萨米斜飘雪），只改已抽好的 v，不多抽随机数（同种子玩法不变）
	if sv.size() == 1:
		for s in snow:
			s.v *= float(sv[0])
	big_cache.clear()
	_po_reach = -1.0
	_shadow_sc.clear()
	shadow_img = _make_shadow(theme.get("shadow", {}))
	_shadow_tex = ImageTexture.create_from_image(shadow_img) if shadow_img != null else null
	shadow_atlas = null
	_shadow_fine_tex = null
	if shadow_img != null and Bal.v("render/shadow_fine", 0.0) > 0.0:
		if _shadow_memo.get("def") != theme.shadow:
			_build_shadow_atlas(theme.shadow)
			_shadow_memo = {"def": theme.shadow, "atlas": shadow_atlas, "fine": _shadow_fine_tex, "cells": shadow_cells, "ix": _shadow_ix}
		shadow_atlas = _shadow_memo.atlas
		_shadow_fine_tex = _shadow_memo.fine
		shadow_cells = _shadow_memo.cells
		_shadow_ix = _shadow_memo.ix
	apply_shadow()


## 地图加选项（docs/458）：地图 json 的 "opt" 是一串 {"knob", "set"}，render/<knob> > 0 的依次盖掉同名键（12-26 起缺省全开）；改回 0 就是升级前的样子。
## 只换画面：不加碰撞、只用哈希、不抽随机数。开着时 _gv 存 [加了的, 没加的]，--optab 能同局轮换量代价
func _merge_opt() -> void:
	var th3: Dictionary = {}
	for o in theme.get("opt", []):
		if Bal.v("render/" + str(o.knob), 0.0) > 0.0:
			if th3.is_empty():
				th3 = theme.duplicate()
			th3.merge(o["set"], true)
			for n in o.get("merge", {}):                      # 只改大项里的几个键（氛围层 atmos）
				th3[n] = (th3.get(n, {}) as Dictionary).merged(o["merge"][n], true)
			for n in o.get("drop", []):                       # 整项不要的（方印章、旧起伏）
				th3.erase(n)
			if o.has("props_every"):                          # 小景物种类不变，只是稀一些
				var pl: Array = []
				for pr in th3.get("props", []):
					var p2: Dictionary = pr.duplicate()
					p2.every = maxi(1, roundi(float(pr.every) * float(o.props_every)))
					pl.append(p2)
				th3.props = pl
			if o.has("decals_drop") or o.has("decals_add"):   # 贴花按贴图名删、加，几条选项一起开时互不盖掉
				th3.decals = _decals_of(th3).filter(func(d): return not (d.tex in o.get("decals_drop", []))) + o.get("decals_add", [])
	if th3.is_empty():
		return
	_gv = [[th3, {}], [theme, {}]]
	theme = th3


## 大景物换皮（地图 json 的 big_skin：原贴图名 → 几张新图，docs/458）。只换画面：摆放、底座和挡路范围仍按 big_props 里的原名、原图宽算；
## 图不齐或尺寸和原图不一样就不换，免得看到的和挡路的对不上
func _skin_load() -> void:
	big_skin = {}
	var sk: Dictionary = theme.get("big_skin", {})
	for n in sk:
		var ok := A.has_override(n)
		for m in sk[n]:
			ok = ok and A.has_override(m)
			if ok:
				_load(m)
				ok = tex[m] != null and tex[m].get_size() == A.tex(n).get_size()
		if ok:
			big_skin[n] = sk[n]


## 小景物按贴图名建表 + 读贴图
func _index_props() -> void:
	_props_by_name.clear()
	for pr in theme.get("props", []):
		if not _props_by_name.has(pr.tex):
			_props_by_name[pr.tex] = pr
		_load(pr.tex)
	if not _gv.is_empty():   # 第二版清单里没有、别处还在用的名字（前景剪影的海草）照原主题的条目查帧数
		for pr in _raw.get("props", []):
			if not _props_by_name.has(pr.tex):
				_props_by_name[pr.tex] = pr


## --optab 同局轮换（OPT_ART451）：换上另一套小景物和它自己的区块缓存
func _ground_ver() -> void:
	var w: int = 1 if g.opt_old & 72057594037927936 else 0   # OPT_ART451
	if w == _gv_cur:
		return
	_gv[_gv_cur][1] = ground_cache
	_gv_cur = w
	theme = _gv[w][0]
	ground_cache = _gv[w][1]
	_gc_job = {}
	_index_props()


## 换上 / 换回影子贴图（look_off = 轮换测帧时的「关」）
func apply_shadow() -> void:
	if g.tex == null:
		return
	if _shadow0 == null:
		_shadow0 = g.tex.get("shadow")
		if _shadow0 == null:
			return   # 基础贴图还没读（地图比 BASE_TEX 先建）：game 读完基础贴图后再调一次
	g.tex["shadow"] = _shadow_tex if _shadow_tex != null and not look_off else _shadow0
	_shadow_was = _shadow_fine_tex != null and not look_off and not (g.opt_old & 72057594037927936)   # OPT_ART451
	if _shadow_was:
		g.tex["shadow"] = _shadow_fine_tex


## 这一帧用不用按大小生成的影子（render/world 画影子前调）；--optab 轮换时顺手换 g.tex.shadow
func shadow_fine_now() -> bool:
	if shadow_atlas == null:
		return false
	if _shadow_was != (not look_off and not (g.opt_old & 72057594037927936)):   # OPT_ART451
		apply_shadow()
	return _shadow_was


static var _shadow_memo := {}   # 上一次生成的那套，参数没变就接着用（精英化演出每次都新建一局，docs/50 §54.19）

## 十几档大小的影子排进一张图。偏移按半径走、封顶 3 格：一侧露出一点当投影，脚底始终踩在影子里
const SHADOW_RX := [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 18, 20, 22, 25, 28, 32, 36, 42]

func _build_shadow_atlas(sd: Dictionary) -> void:
	shadow_cells = []
	_shadow_ix.resize(64)
	var ims: Array = []
	var w := 0
	var h := 0
	for rx in SHADOW_RX:
		var im: Image = _make_shadow(shadow_def(sd, float(rx)))
		ims.append(im)
		w = maxi(w, im.get_width())
		h += im.get_height() + 1
	var at := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var y := 0
	for im in ims:
		at.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(0, y))
		shadow_cells.append([Rect2(0, y, im.get_width(), im.get_height()), Vector2(im.get_width(), im.get_height()) * px])
		y += im.get_height() + 1
	shadow_atlas = ImageTexture.create_from_image(at)
	for r in 64:
		var best := 0
		for i in SHADOW_RX.size():
			if absf(SHADOW_RX[i] - r) < absf(SHADOW_RX[best] - r):
				best = i
		_shadow_ix[r] = best
	_shadow_fine_tex = ImageTexture.create_from_image(_make_shadow(shadow_def(sd, float(sd.get("rx", 8.0)))))


## 半径 rx（美术像素）那一档的影子参数：颜色 / 浓淡 / 偏向照主题，高 = 主题的高宽比，偏移 = 半径的四分之一、最多 3 格
static func shadow_def(sd: Dictionary, rx: float) -> Dictionary:
	var d: Dictionary = sd.duplicate()
	var off: Array = sd.get("off", [4, 1])
	d.rx = rx
	d.ry = maxf(2.0, roundf(rx * float(sd.get("ry", 3.0)) / maxf(1.0, float(sd.get("rx", 8.0)))))
	d.off = [signi(int(off[0])) * clampi(roundi(rx * 0.25), 1, 3), signi(int(off[1]))]
	return d


## 半径 r（世界像素，单位的判定半径）对应的那一档
func shadow_cell(r: float) -> Array:
	return shadow_cells[_shadow_ix[clampi(roundi(r * 0.8), 0, 63)]]


## 画一片影子，中心在 p；half_w 同 shadow_cell 的口径（干员 10，巨大的冰柱 30）
func shadow_blit(cv, p: Vector2, half_w: float, al := 1.0) -> void:
	if half_w < 2.0:
		return   # 刚从零长起来的（冰柱、障碍）：还没有最小一档那么大
	var sc: Array = shadow_cell(half_w)
	var sz: Vector2 = sc[1]
	cv.draw_texture_rect_region(shadow_atlas, Rect2((p - sz * 0.5).round(), sz), sc[0], Color(1, 1, 1, al))


## 软影：外圈椭圆（半轴 rx × ry，α a1）+ 内核（半轴 × core，α a0），整体往 off（像素）偏；画布按偏移对称加边，
## 这样各处「贴图中心对准脚底」的画法不用改就自动往右下偏。两档硬边，保持像素感
static func _make_shadow(sd: Dictionary) -> Image:
	if sd.is_empty():
		return null
	var rx: float = float(sd.get("rx", 8.0))
	var ry: float = float(sd.get("ry", 3.0))
	var off: Array = sd.get("off", [4, 1])
	var ox: int = int(off[0])
	var oy: int = int(off[1])
	var w: int = 2 * (absi(ox) + int(ceil(rx)))   # 偏移可为负（水月光从右上来，影子往左下，docs/429 第 1 项）
	var h: int = 2 * (absi(oy) + int(ceil(ry)))
	var cc: Array = sd.get("col", [0.12, 0.2, 0.27])
	var a0: float = float(sd.get("a_core", 0.55))
	var a1: float = float(sd.get("a_rim", 0.28))
	var ck: float = float(sd.get("core", 0.68))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx: float = w / 2.0 + ox
	var cy: float = h / 2.0 + oy
	for y in h:
		for x in w:
			var dx: float = (x + 0.5 - cx) / rx
			var dy: float = (y + 0.5 - cy) / ry
			var d: float = dx * dx + dy * dy
			var a := 0.0
			if d <= ck * ck:
				a = a0
			elif d <= 1.0:
				a = a1
			if a > 0.0:
				img.set_pixel(x, y, Color(float(cc[0]), float(cc[1]), float(cc[2]), a))
	return img


## 主题环境光原值 → 实际用的环境光（倍率 + 去色）
func _amb_of(amb: Array) -> Color:
	# render/ambient_mult：灯火圈外的环境光（CanvasModulate）整体倍率，角色受光同一份（Look 读 map.ambient）；1 = 主题原值（用户 10-21 定亮度 B：缺省 1.3，见 balance render/_bright_b_doc）
	var am: float = Bal.v("render/ambient_mult", 1.9)
	var c := Color(amb[0] * am, amb[1] * am, amb[2] * am)
	# 不用蓝色环境光（docs/139 §6.6，用户 10-24）：环境光换成同亮度的中性灰，暗部不再一片高饱和青蓝（旧旋钮 render/ambient_desat 10-29 已删，固定全去色）
	var lu: float = c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
	return Color(lu, lu, lu)


static func _grade_of(gr: Array) -> Color:
	return Color(float(gr[0]), float(gr[1]), float(gr[2]))


## 环境光 / 飘雪按局内时间走关键帧（每帧由 world 调；没有 ambient_keys 的主题什么都不做）。cm = 场景的 CanvasModulate（game 建好后挂上）
var amb_keys: Array = []
var snow_k := 1.0                  # 飘雪可见比例（关键帧给）
var grade := Color.WHITE           # 地面调色（只乘地图贴图：地砖区块 / 小景物 / 大型景物；干员、怪物、特效不受影响，docs/396 §6）
var snow_fall := Vector2(0.0, -1.0)  # 飘雪方向（主题 snow.fall；缺省向上漂 = 水月海中颗粒）
var cm: CanvasModulate = null
var _env_t := -1.0

func update_env(t: float) -> void:
	if amb_keys.is_empty() or absf(t - _env_t) < 0.25:
		return
	_env_t = t
	var a: Dictionary = amb_keys[0]
	var b: Dictionary = amb_keys[0]
	for k in amb_keys:
		if float(k.t) <= t:
			a = k
			b = k
		else:
			b = k
			break
	var f: float = 0.0 if float(b.t) <= float(a.t) else clampf((t - float(a.t)) / (float(b.t) - float(a.t)), 0.0, 1.0)
	f = smoothstep(0.0, 1.0, f)
	var ca: Color = _amb_of(a.amb)
	var cb: Color = _amb_of(b.amb)
	ambient = ca.lerp(cb, f)
	snow_k = lerpf(float(a.get("snow", 1.0)), float(b.get("snow", 1.0)), f)
	grade = _grade_of(a.get("grade", [1.0, 1.0, 1.0])).lerp(_grade_of(b.get("grade", [1.0, 1.0, 1.0])), f)
	if cm != null:
		cm.color = ambient


## 去色后的地图贴图，几局共用一份（精英化演出、图鉴演示和正局是同一张地图，各算一遍要 15 毫秒，12-28）；只记弱引用，没人用就放掉
static var _desat := {}

func _load(n: String) -> void:
	if not tex.has(n):
		# docs/139 §6.6 试验旋钮 render/env_sat / render/env_bright（缺省 1 / 1）：只给地图贴图（地砖 / 斑块 / 道具 / 大道具）降饱和，干员 / 怪物 / 特效颜色不变
		# 地图 json env_sat / env_bright 覆盖（每主题明暗层次，docs/429 第 3 项）
		var es := float(theme.get("env_sat", Bal.v("render/env_sat", 0.55)))
		var eb := float(theme.get("env_bright", Bal.v("render/env_bright", 1.15)))
		var src: Texture2D = A.tex(n)
		var key := "%s|%.3f|%.3f|%d" % [n, es, eb, src.get_rid().get_id() if src != null else 0]
		var old = _desat[key].get_ref() if _desat.has(key) else null
		if old == null:
			old = A.desat_of(src, es, eb)
			if old != null:
				_desat[key] = weakref(old)
		tex[n] = old


func _frames_of(n: String) -> int:
	return int(_prop_def(n).get("frames", 1))


func _prop_def(n: String) -> Dictionary:
	return _props_by_name.get(n, _NO_PROP)


# ------------------------------------------------------------------ 地面

## 地砖 + 地纹 + 小道具；需要 2.5D 排序的道具进 sort_props，其余直接画在地上
func draw_ground(vs: Vector2) -> void:
	if not _gv.is_empty():
		_ground_ver()
	var T := tile_size
	var ppos: Vector2 = g.cam_center()   # 镜头看着的位置（图鉴演示里镜头不跟博士；镜头一瞥时跟着镜头铺满）
	var x0 := floori((ppos.x - vs.x / 2.0) / T) - 1
	var y0 := floori((ppos.y - vs.y / 2.0) / T) - 1
	var nx := int(vs.x / T) + 3
	var ny := int(vs.y / T) + 3
	var tpc: int = int(CHUNK / T)   # 每块的格数
	var props: Array = []
	var made0: int = _chunks_made
	var k0 := Vector2i(floori(float(x0) / tpc), floori(float(y0) / tpc))
	var k1 := Vector2i(floori(float(x0 + nx - 1) / tpc), floori(float(y0 + ny - 1) / tpc))
	_vis = Rect2i(k0, k1 - k0 + Vector2i.ONE)
	for kx in range(k0.x, k1.x + 1):
		for ky in range(k0.y, k1.y + 1):
			var ch: Array = _ground_chunk(Vector2i(kx, ky))
			if ch[0] != null:
				g.wcv.draw_texture_rect(ch[0], Rect2(Vector2(kx, ky) * CHUNK, Vector2(CHUNK, CHUNK)), false, grade)
			for pr in ch[1]:
				# 只收原来逐格范围内的道具（和原来画出的集合一样）
				if pr[3] >= x0 and pr[3] < x0 + nx and pr[4] >= y0 and pr[4] < y0 + ny:
					props.append(pr)
	if _chunks_made == made0 and bool(theme.get("chunk_prefetch", false)):
		_prefetch_chunk()   # 这帧没生成新块：预生成视野外一圈里最近的一块（12-01：新块进视野那帧生成开销中位 5 ms、最长 18 ms）
	# 地形区域块已合成进区块贴图；区块贴图缺失（没有地砖图）时退回逐块画
	if tex.get(theme.tiles.tex) == null:
		_draw_patches(vs)
	if g.optical_on and Bal.v("render/optical_ground", 1.0) > 0.0 and float(theme.get("noise_k", 1.0)) > 0.0:
		_draw_ground_noise(vs, ppos)
	sort_props.clear()
	collect_big_props(vs)
	# 平铺在地上的小道具互不遮挡：按贴图（再按翻转）排序后连续画，同贴图才能合批（性能 9/30：原来按格子顺序画，贴图几乎每次都换）
	props.sort_custom(func(x, y): return x[0] < y[0] if x[0] != y[0] else (x[2] % 2) < (y[2] % 2))
	for pr in props:
		var d := _prop_def(pr[0])
		if d.get("sort", false):
			sort_props.append([pr[0], pr[1], pr[2]])
		else:
			# prop_frames（地图加选项里带）：多帧的小景物只画第一帧；原来把两帧并排画了出来（萨米的小冰晶成对出现）
			_spr(pr[0], int(d.get("frames", 1)) if theme.has("prop_frames") else 1, 0, pr[1], pr[2] % 2 == 0)


## 光学观感原型 ⑨ 地面程序噪点材质：可平铺的值噪声（两层八度）按 4×4 Bayer 抖动量化到 4 档深海色（围绕地面原平均色），
## 每 1 美术像素 = 2 世界像素，盖在地砖区块上（半透明，地形块与道具的形状仍看得见）。开局后第一次用到时生成一次
const NOISE_N := 128
var _noise_tex: ImageTexture = null

func _ground_noise() -> ImageTexture:
	if _noise_tex != null:
		return _noise_tex
	var m: Color = ground_mean()
	# 4 档围绕地面原平均色上下浮动（10-23 用户：画面不要变暗），平均下来和原地面一样亮；暗处由光照本身压
	var pal := [m.darkened(0.3), m.darkened(0.1), m.lightened(0.08), m.lightened(0.2).lerp(Color(0.3, 0.6, 0.65), 0.2)]
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var img := Image.create(NOISE_N, NOISE_N, false, Image.FORMAT_RGBA8)
	var lat := {}
	for oc in [8, 32]:
		for y in range(0, NOISE_N, oc):
			for x in range(0, NOISE_N, oc):
				lat[Vector3i(x, y, oc)] = float(abs(hash(Vector3i(x, y, oc * 7))) % 1000) / 1000.0   # 固定散列，不碰随机数
	for y in NOISE_N:
		for x in NOISE_N:
			var v := 0.0
			var wsum := 0.0
			for oc in [8, 32]:
				var x0: int = (x / oc) * oc
				var y0: int = (y / oc) * oc
				var x1: int = (x0 + oc) % NOISE_N
				var y1: int = (y0 + oc) % NOISE_N
				var fx: float = smoothstep(0.0, 1.0, float(x - x0) / oc)
				var fy: float = smoothstep(0.0, 1.0, float(y - y0) / oc)
				var a: float = lerpf(lat[Vector3i(x0, y0, oc)], lat[Vector3i(x1, y0, oc)], fx)
				var b: float = lerpf(lat[Vector3i(x0, y1, oc)], lat[Vector3i(x1, y1, oc)], fx)
				var w: float = 1.0 if oc == 32 else 0.5
				v += lerpf(a, b, fy) * w
				wsum += w
			v /= wsum
			var th: float = (bayer[(y % 4) * 4 + (x % 4)] + 0.5) / 16.0
			var lv: int = clampi(int(v * 3.0 + th - 0.5), 0, 3)
			var c: Color = pal[lv]
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	_noise_tex = ImageTexture.create_from_image(img)
	return _noise_tex


func _draw_ground_noise(vs: Vector2, cp: Vector2) -> void:
	var nt := _ground_noise()
	var S: float = NOISE_N * px
	var a: float = Bal.v("render/optical_ground", 1.0) * 0.55 * float(theme.get("noise_k", 1.0))
	var x0 := floori((cp.x - vs.x / 2.0) / S) - 1
	var y0 := floori((cp.y - vs.y / 2.0) / S) - 1
	for ix in range(x0, x0 + int(vs.x / S) + 3):
		for iy in range(y0, y0 + int(vs.y / S) + 3):
			g.wcv.draw_texture_rect(nt, Rect2(Vector2(ix, iy) * S, Vector2(S, S)), false, Color(grade.r, grade.g, grade.b, a))


## 地面的平均色（后期降噪 render/declutter ground_veil 用：拥挤时在地面上盖一层同色薄纱，压地砖 / 小道具的纹理对比，不改明暗）。
## 取第一块地面缓存贴图缩到 1×1；没有贴图时用深灰蓝
var _gmean := Color(-1, 0, 0)

func ground_mean() -> Color:
	if _gmean.r >= 0.0:
		return _gmean
	_gmean = Color(0.14, 0.16, 0.19)
	for k in ground_cache:
		var tx = ground_cache[k][0]
		if tx is Texture2D:
			var img: Image = tx.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
				_gmean = img.get_pixel(0, 0)
				_gmean.a = 1.0
		break
	return _gmean


## 地面平均色（docs/451：砸地碎块 / 裂缝的颜色、界面判断是不是亮地面）：第一块区块做完时在 CPU 上取 12×12 格的平均，不回读显存；还没有时 a = 0
var ground_tone := Color(0, 0, 0, 0)

static func _tone_of(img: Image) -> Color:
	var s := Vector3.ZERO
	for i in 144:
		var c: Color = img.get_pixel((i % 12 * 2 + 1) * img.get_width() / 24, (i / 12 * 2 + 1) * img.get_height() / 24)
		s += Vector3(c.r, c.g, c.b)
	s /= 144.0
	return Color(s.x, s.y, s.z)


var _vis := Rect2i()   # 这一帧看得见的区块范围


## 区块缓存上限。手机网页少留（docs/50 §30：走得越远区块越多，一块按地砖原分辨率合成，九分钟能攒几十到上百 MB）；
## 开着预生成时（萨米、第二版海床）「看得见的 + 外面一圈」就有三十块上下，20 块装不下，会一直边丢边重做，给 32（一块 256 KB，多约 3 MB）
func _ground_cap() -> int:
	if not Cfg.mobile_web():
		return 96
	return 32 if bool(theme.get("chunk_prefetch", false)) else 20


## 区块缓存满了：丢掉离 k 最远的一半（原来整表清空，下一帧可见的几块要一起重新合成，卡一下）；看得见的不丢
func _ground_evict(k: Vector2i, cap: int) -> void:
	_ground_drop(k, _vis, maxi(1, ground_cache.size() - cap / 2))


## 从离 k 最远的开始丢 n 块，keep 范围里的不动；返回丢了几块
func _ground_drop(k: Vector2i, keep: Rect2i, n: int) -> int:
	var keys: Array = ground_cache.keys().filter(func(q): return not keep.has_point(q))
	keys.sort_custom(func(a, b): return (a - k).length_squared() > (b - k).length_squared())
	n = mini(n, keys.size())
	for i in n:
		ground_cache.erase(keys[i])
	return n


## 生成 / 取一块地面缓存：[贴图, 道具列表 [tex, pos, hash, cx, cy]]
## 12-01 起分阶段（_gc_new / _gc_step）：视野里缺块时同步一次做完；预生成（_prefetch_chunk）每帧只推进一段，免得新块那一帧卡几毫秒到十几毫秒
func _ground_chunk(k: Vector2i) -> Array:
	if ground_cache.has(k):
		return ground_cache[k]
	var job: Dictionary = _gc_job if (not _gc_job.is_empty() and _gc_job.k == k) else _gc_new(k)
	while not _gc_step(job, 9999):
		pass
	if job == _gc_job:
		_gc_job = {}
	return ground_cache[k]


var _gc_job: Dictionary = {}


func _gc_new(k: Vector2i) -> Dictionary:
	var tt: Dictionary = theme.tiles
	var src: int = int(tt.get("src_px", 16))
	var sc: float = float(src) / tile_size            # 世界像素 → 贴图像素
	var img: Image = null
	var tx: Texture2D = tex.get(tt.tex)
	if tx != null:
		if _tile_img == null:
			_tile_img = _rgba(tx)
		img = Image.create(int(CHUNK * sc), int(CHUNK * sc), false, Image.FORMAT_RGBA8)
	return {"k": k, "img": img, "sc": sc, "props": [], "baked": [], "ix": 0, "stage": 0}


## 推进一段；做完（贴图进缓存）返回 true。cols = 这一步最多铺几列地砖
func _gc_step(job: Dictionary, cols: int) -> bool:
	var k: Vector2i = job.k
	var img: Image = job.img
	var sc: float = job.sc
	match int(job.stage):
		0:
			var T := tile_size
			var tt: Dictionary = theme.tiles
			var src: int = int(tt.get("src_px", 16))
			var nvar: int = int(tt.get("variants", 4))
			var tpc: int = int(CHUNK / T)
			var defs: Array = theme.get("props", [])
			var props: Array = job.props
			var baked: Array = job.baked
			var ix_end: int = mini(tpc, int(job.ix) + cols)
			for ix in range(int(job.ix), ix_end):
				for iy in tpc:
					var cx: int = k.x * tpc + ix
					var cy: int = k.y * tpc + iy
					var h: int = abs(hash(Vector2i(cx, cy)))
					var v := h % nvar
					if img != null:
						img.blit_rect(_tile_img, Rect2i(v * src, 0, src, src), Vector2i(ix * src, iy * src))
					var hh := h / 7
					for pr in defs:
						var cl: Dictionary = pr.get("cluster", {})
						var hit: bool
						if cl.is_empty():
							hit = hh % int(pr.every) == 0
						else:
							# 成簇（docs/396 §14.5，11-30 用户：小景物均匀撒像贴纸）：低频噪声定一片地的疏密，簇里密、簇外稀；整体按 boost 调总量
							# 先按最大概率（f = 1）用哈希筛：绝大多数格到这里就落选，不算噪声（12-01：逐格逐种算噪声让区块生成慢到每帧几毫秒）
							var r: float = float(hh % 10007) / 10007.0
							var pmax: float = float(cl.get("boost", 3.0)) / float(pr.every)
							hit = r < pmax and r < pmax * smoothstep(float(cl.th[0]), float(cl.th[1]), _cl_noise(cx, cy, float(cl.get("cell", 12)), int(cl.get("salt", 0))))
						if hit:
							var off: Array = pr.get("offset", [16, 20])
							var pos := Vector2(cx * T, cy * T) + Vector2(off[0], off[1])
							if not cl.is_empty():
								var jit: float = float(cl.get("jitter", 12))
								pos += Vector2(float((h / 31) % 1000) / 1000.0 - 0.5, float((h / 997) % 1000) / 1000.0 - 0.5) * 2.0 * jit
								pos = pos.round()
							if theme.has("edge_in"):   # 离区块边留一点，烘进地面的图和影子不会被区块边切掉（v2）
								var ei: Array = theme.edge_in   # [左右, 上, 下]
								pos = pos.clamp(Vector2(k) * CHUNK + Vector2(ei[0], ei[1]), Vector2(k) * CHUNK + Vector2(CHUNK - float(ei[0]), CHUNK - float(ei[2])))
							if float(pr.get("bake", 0.0)) * 100.0 > float((h / 13) % 100):
								baked.append([pr.tex, pos, h, cx, cy, pr])   # 带上条目本身：同一张图可以有两种摆法（簇里 / 零星），压色不同。烘进地面块：颜色往地面压、在影子之上，不进逐帧小道具
							else:
								props.append([pr.tex, pos, h, cx, cy])
							break
			job.ix = ix_end
			if ix_end >= tpc:
				job.stage = 1
		1:
			if img != null and theme.has("beds"):
				job.stage = 9
				return false
			if img != null and theme.has("patches"):
				_bake_patches(img, k, sc)
			job.stage = 2
		9:
			if _lay_bed(job):
				job.stage = 2
		2:
			if img != null and (theme.has("decals") or theme.has("relief")):
				_bake_decals(img, k, sc)
			job.stage = 3
		3:
			if img != null and shadow_img != null and theme.has("prop_shadow"):
				_bake_prop_shadows(img, k, sc, job.props)   # 烘进地面的草 / 雪丛 / 小灌丛是平贴的，不另烘影子
				for bp in job.baked:                          # 例外：小景物自己写了 bake_shadow（石头这类立着的）
					if bp[5].get("bake_shadow", false):
						_bake_one_shadow(img, Vector2(k) * CHUNK, sc, bp[0], bp[1], theme.prop_shadow)
			if img != null and not (job.baked as Array).is_empty():
				_bake_small_props(img, k, sc, job.baked)
			job.stage = 4
		4:
			var cap: int = _ground_cap()
			if ground_cache.size() >= cap:
				_ground_evict(k, cap)
			var t2: Texture2D = ImageTexture.create_from_image(img) if img != null else null
			ground_cache[k] = [t2, job.props]
			if img != null and ground_tone.a == 0.0:
				ground_tone = _tone_of(img)
			_chunks_made += 1
			return true
	return false


var _chunks_made := 0


## 预生成看得见的范围外面一圈，由近到远一块块来
func _prefetch_chunk() -> void:
	if not _gc_job.is_empty():
		var t0 := Time.get_ticks_usec()
		while true:
			if _gc_step(_gc_job, 4):   # 每帧推进一段（地砖每段 4 列）
				_gc_job = {}
				break
			if not theme.has("beds") or Time.get_ticks_usec() - t0 > 150:   # 铺整张海床 / 雪地的多几段：碰上没活干的空段就接着做下一段，跑动时才跟得上
				break
		return
	var ring: Rect2i = _vis.grow(1)
	var k0: Vector2i = ring.position
	var k1: Vector2i = ring.end - Vector2i.ONE
	var c := Vector2(ring.position) + Vector2(ring.size) * 0.5
	if ground_cache.size() >= _ground_cap() - 2 and _ground_drop(Vector2i(c), ring, 4) == 0:
		return   # 快满了：先丢这一圈以外最远的几块再接着做；全在圈里就停手（免得预生成 → 淘汰 → 再生成来回抖）
	var best := Vector2i.ZERO
	var bd := INF
	for kx in range(k0.x, k1.x + 1):
		for ky in range(k0.y, k1.y + 1):
			var k := Vector2i(kx, ky)
			if not ground_cache.has(k):
				var d: float = (Vector2(k) + Vector2(0.5, 0.5)).distance_squared_to(c)
				if d < bd:
					bd = d
					best = k
	if bd < INF:
		_gc_job = _gc_new(best)


## 成簇噪声：每 cell 格一个哈希值，双线性 + smoothstep 插值（0–1），只用哈希、同一位置永远一样
func _cl_noise(cx: int, cy: int, cell: float, salt: int) -> float:
	var fx: float = float(cx) / cell
	var fy: float = float(cy) / cell
	var ix: int = floori(fx)
	var iy: int = floori(fy)
	var tx: float = fx - ix
	var ty: float = fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = lerpf(_ch(ix, iy, salt), _ch(ix + 1, iy, salt), tx)
	var b: float = lerpf(_ch(ix, iy + 1, salt), _ch(ix + 1, iy + 1, salt), tx)
	return lerpf(a, b, ty)


func _ch(ix: int, iy: int, salt: int) -> float:
	return float(abs(hash(Vector2i(ix * 5 + 977 + salt, iy * 11 + 131))) % 10007) / 10007.0


## 烘进地面块的小景物（成簇的草 / 雪丛）：贴图颜色按 bake_mix 往地砖平均色压（降对比、贴近雪地），1 贴图像素 = 区块 px·sc 像素；随机镜像
var _bake_imgs: Dictionary = {}
var _tile_mean := Color(-1, 0, 0)


func _bake_small_props(img: Image, k: Vector2i, sc: float, baked: Array) -> void:
	if _tile_mean.r < 0.0:
		var ti: Image = _tile_img.duplicate()
		ti.resize(1, 1, Image.INTERPOLATE_BILINEAR)
		_tile_mean = ti.get_pixel(0, 0)
	var origin := Vector2(k.x, k.y) * CHUNK
	for b in baked:
		var flip: bool = int(b[2]) % 2 == 0
		var bd: Dictionary = b[5]
		var mix: float = float(bd.get("bake_mix", 0.35))
		var key: String = "%s:%d:%d" % [b[0], int(flip), roundi(mix * 100.0)]
		var pi: Image = _bake_imgs.get(key)
		if pi == null:
			var t: Texture2D = tex.get(b[0])
			if t == null:
				continue
			pi = _rgba(t).duplicate()
			var fr: int = int(bd.get("frames", 1))
			if fr > 1:
				pi = pi.get_region(Rect2i(0, 0, pi.get_width() / fr, pi.get_height()))   # 会动的景物烘第一帧
			for y in pi.get_height():
				for x in pi.get_width():
					var c: Color = pi.get_pixel(x, y)
					if c.a > 0.0:
						pi.set_pixel(x, y, Color(lerpf(c.r, _tile_mean.r, mix), lerpf(c.g, _tile_mean.g, mix), lerpf(c.b, _tile_mean.b, mix), c.a))
			var s2: float = px * sc
			if absf(s2 - 1.0) > 0.01:
				pi.resize(maxi(1, roundi(pi.get_width() * s2)), maxi(1, roundi(pi.get_height() * s2)), Image.INTERPOLATE_NEAREST)
			if flip:
				pi.flip_x()
			_bake_imgs[key] = pi
		var c0: Vector2 = (b[1] - origin) * sc - Vector2(pi.get_width() * 0.5, pi.get_height())   # 脚底锚点，同 _spr
		img.blend_rect(pi, Rect2i(0, 0, pi.get_width(), pi.get_height()), Vector2i(roundi(c0.x), roundi(c0.y)))


## 地面细节（萨米雪原，docs/396 §12）：只用哈希不抽随机数，烘进区块（在小景物之下）。
## relief = {"tex", "src_px"}：周期贴图（风吹雪堆起伏）在贴图分辨率上平铺 alpha 叠进区块。
## decals = [{"tex", "size"（世界像素）, "src_px", "kinds", "cell"（世界像素）, "chance"（0–100）, "salt"}, …]：按世界格哈希挑格、挑种类、随机镜像（风蚀雪纹 / 冻湖冰面）。
var _decal_imgs: Dictionary = {}

func _decal_list() -> Array:
	return _decals_of(theme)


func _decals_of(th: Dictionary) -> Array:
	var d = th.get("decals", [])
	return d if d is Array else [d]


func _dimg(name: String) -> Image:
	if not _decal_imgs.has(name):
		var t: Texture2D = tex.get(name)
		_decal_imgs[name] = _rgba(t) if t != null else null
	return _decal_imgs[name]


## 格 (cx, cy) 上这一组贴花的中心与种类；没有就返回 []（反光闪点也按它找冰面）
func decal_at(dd: Dictionary, cx: int, cy: int) -> Array:
	var cell: int = int(dd.get("cell", 320))
	var h: int = abs(hash(Vector2i(cx, cy) + Vector2i(311 + int(dd.get("salt", 0)), 47)))
	if h % 100 >= int(dd.get("chance", 50)):
		return []
	return [Vector2(cx * cell + float((h / 100) % cell), cy * cell + float((h / 7919) % cell)), (h / 13) % int(dd.get("kinds", 1)), (h / 3) % 2 == 0]


func _bake_decals(img: Image, k: Vector2i, sc: float) -> void:
	var rl: Dictionary = theme.get("relief", {})
	if not rl.is_empty():
		var ri: Image = _dimg(str(rl.tex))
		if ri != null:
			var rs: int = int(rl.get("src_px", 256))
			var csz: int = img.get_width()
			var ox: int = posmod(int(k.x * CHUNK * sc), rs)
			var oy: int = posmod(int(k.y * CHUNK * sc), rs)
			for y in range(-oy, csz, rs):
				for x in range(-ox, csz, rs):
					img.blend_rect(ri, Rect2i(0, 0, rs, rs), Vector2i(x, y))
	for dd in _decal_list():
		var di: Image = _dimg(str(dd.tex))
		if di == null:
			continue
		var src: int = int(dd.get("src_px", 96))
		var cell: int = int(dd.get("cell", 320))
		var size_w: float = float(dd.get("size", 192))
		# 贴花中心落在格内任意处，可能跨区块：把和本区块相交的格都试一遍
		var c0 := Vector2i(floori((k.x * CHUNK - size_w) / cell), floori((k.y * CHUNK - size_w) / cell))
		var c1 := Vector2i(floori(((k.x + 1) * CHUNK + size_w) / cell), floori(((k.y + 1) * CHUNK + size_w) / cell))
		for cx in range(c0.x, c1.x + 1):
			for cy in range(c0.y, c1.y + 1):
				var at: Array = decal_at(dd, cx, cy)
				if at.is_empty():
					continue
				var wp: Vector2 = at[0]
				var rk: String = "%s:%d:%d" % [dd.tex, int(at[1]), int(at[2])]   # 切好、镜像好的图存着（冻湖一张 288×288，每次现切要一两毫秒）
				var reg: Image = _decal_imgs.get(rk)
				if reg == null:
					reg = di.get_region(Rect2i(int(at[1]) * src, 0, src, src))
					if at[2]:
						reg.flip_x()
					_decal_imgs[rk] = reg
				var dst := Vector2i(roundi((wp.x - size_w / 2.0 - k.x * CHUNK) * sc), roundi((wp.y - size_w / 2.0 - k.y * CHUNK) * sc))
				img.blend_rect(reg, Rect2i(0, 0, src, src), dst)


## 地形区域块合成进区块：规则同 _draw_patches（聚簇、跳簇、密度、种类、随机镜像），在贴图分辨率上 alpha 叠放
func _bake_patches(img: Image, k: Vector2i, sc: float) -> void:
	var pd: Dictionary = theme.patches
	var pt: Texture2D = tex.get(pd.tex)
	if pt == null:
		return
	if _patch_img == null:
		_patch_img = _rgba(pt)
	var PATCH: float = float(pd.get("size", 256))
	var src: int = int(pd.get("src_px", 128))
	var kinds: int = int(pd.get("kinds", 4))
	var cl_n: float = float(pd.get("cluster", 3))
	var skip_mod: int = int(pd.get("skip_cluster_mod", 3))
	var density: int = int(pd.get("density", 78))
	var ppc: int = int(CHUNK / PATCH)
	for ix in ppc:
		for iy in ppc:
			var cx: int = k.x * ppc + ix
			var cy: int = k.y * ppc + iy
			var cl: int = abs(hash(Vector2i(floori(cx / cl_n), floori(cy / cl_n)) + Vector2i(77, 13)))
			if cl % skip_mod == skip_mod - 1:
				continue
			var h: int = abs(hash(Vector2i(cx, cy) + Vector2i(5, 91)))
			if h % 100 > density:
				continue
			var kind: int = (cl / 3) % kinds
			var reg: Image = _patch_img.get_region(Rect2i(kind * src, 0, src, src))
			if h % 2 == 0:
				reg.flip_x()
			if (h / 2) % 2 == 0:
				reg.flip_y()
			img.blend_rect(reg, Rect2i(0, 0, src, src), Vector2i(int(ix * PATCH * sc), int(iy * PATCH * sc)))


## 整张的海床 / 雪地（docs/458，地图 json 的 "beds"，图由 tools/ds_seabed_gen.py、sami_snow_gen.py 生成）：几张四边能接上的大图，按区块取一格叠上去，每步叠一张；
## 第一张不透明，直接盖掉地砖（有它就不再盖 patches 方印章）。几张大小不同，叠起来要走很远才重复。做完返回 true
func _lay_bed(job: Dictionary) -> bool:
	var i: int = int(job.get("bed", 0))
	var im: Image = _dimg(str(theme.beds[i]))
	if im != null:
		var n: int = job.img.get_width()
		var rc := Rect2i(Vector2i(posmod(job.k.x, im.get_width() / n), posmod(job.k.y, im.get_height() / n)) * n, Vector2i(n, n))
		if i == 0:
			job.img.blit_rect(im, rc, Vector2i.ZERO)
		else:
			job.img.blend_rect(im, rc, Vector2i.ZERO)
	job.bed = i + 1
	return i + 1 >= (theme.beds as Array).size()


func _rgba(t: Texture2D) -> Image:
	var im: Image = t.get_image()
	if im.is_compressed():
		im.decompress()
	if im.get_format() != Image.FORMAT_RGBA8:
		im.convert(Image.FORMAT_RGBA8)
	return im


## 地形区域块：聚簇的同类区域，随机镜像
func _draw_patches(vs: Vector2) -> void:
	if not theme.has("patches"):
		return
	var pd: Dictionary = theme.patches
	var pt: Texture2D = tex.get(pd.tex)
	if pt == null:
		return
	var PATCH: float = float(pd.get("size", 256))
	var src: float = float(pd.get("src_px", 128))
	var kinds: int = int(pd.get("kinds", 4))
	var cl_n: float = float(pd.get("cluster", 3))
	var skip_mod: int = int(pd.get("skip_cluster_mod", 3))
	var density: int = int(pd.get("density", 78))
	var ppos: Vector2 = g.cam_center()   # 镜头看着的位置（图鉴演示里镜头不跟博士；镜头一瞥时跟着镜头铺满）
	var x0 := floori((ppos.x - vs.x / 2.0) / PATCH) - 1
	var y0 := floori((ppos.y - vs.y / 2.0) / PATCH) - 1
	for cx in range(x0, x0 + int(vs.x / PATCH) + 3):
		for cy in range(y0, y0 + int(vs.y / PATCH) + 3):
			var cl: int = abs(hash(Vector2i(floori(cx / cl_n), floori(cy / cl_n)) + Vector2i(77, 13)))
			if cl % skip_mod == skip_mod - 1:
				continue
			var h: int = abs(hash(Vector2i(cx, cy) + Vector2i(5, 91)))
			if h % 100 > density:
				continue
			var kind: int = (cl / 3) % kinds
			var p := Vector2(cx * PATCH, cy * PATCH)
			var fx_: float = -1.0 if h % 2 == 0 else 1.0
			var fy_: float = -1.0 if (h / 2) % 2 == 0 else 1.0
			g.wcv.draw_set_transform(p + Vector2(PATCH, PATCH) / 2.0, 0.0, Vector2(fx_, fy_))
			g.wcv.draw_texture_rect_region(pt, Rect2(Vector2(-PATCH, -PATCH) / 2.0, Vector2(PATCH, PATCH)), Rect2(kind * src, 0, src, src))
			g.wcv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 2.5D 排序后绘制一个道具（由 game.gd 的深度排序循环调用）
func draw_sort_prop(pr: Array) -> void:
	var d := _prop_def(pr[0])
	var frames: int = int(d.get("frames", 1))
	if frames > 1:
		_spr(pr[0], frames, int(g.t * float(d.get("fps", 2)) + pr[2]) % frames, pr[1], false, true)
	elif big_skin.has(pr[0]):   # 换了皮的大景物（docs/458）：同尺寸的几张按位置哈希挑一张；光画死在图里，不左右翻
		var sk: Array = big_skin[pr[0]]
		_spr(sk[(int(pr[2]) / 7) % sk.size()], 1, 0, pr[1], false, true)
	else:
		_spr(pr[0], 1, 0, pr[1], pr[2] % 2 == 0, true)


## 景物接地阴影（萨米，地图 json prop_shadow，docs/396 §14）：参与排序的景物（小景物 + 大型景物）脚下烘一块软影进地面区块
## （区块生成时一次，每帧不再画）。宽 = 景物底宽 × k，中心从脚底往上提 lift × 影高；往右下的偏移在软影贴图里。skip 里的不烘
func _bake_prop_shadows(img: Image, k: Vector2i, sc: float, props: Array) -> void:
	var ps: Dictionary = theme.prop_shadow
	var skip: Array = ps.get("skip", [])
	var origin := Vector2(k.x, k.y) * CHUNK
	for pr in props:
		if not skip.has(pr[0]) and _prop_def(pr[0]).get("sort", false):
			_bake_one_shadow(img, origin, sc, pr[0], pr[1], ps)
	var bd := _big()
	if bd.get("list", []).is_empty():
		return
	var cell: float = float(bd.get("cell", 560))
	var reach := 260.0   # 大景物影子最宽约 2 × 128 世界像素
	for cx in range(floori((origin.x - reach) / cell), floori((origin.x + CHUNK + reach) / cell) + 1):
		for cy in range(floori((origin.y - reach) / cell), floori((origin.y + CHUNK + reach) / cell) + 1):
			var bp := _big_prop(cx, cy)
			if not bp.is_empty() and not skip.has(bp[0]):
				_bake_one_shadow(img, origin, sc, bp[0], bp[1], ps)


func _bake_one_shadow(img: Image, origin: Vector2, sc: float, nm: String, pos: Vector2, ps: Dictionary) -> void:
	var tx: Texture2D = tex.get(nm)
	if tx == null:
		return
	var fr: int = int(_prop_def(nm).get("frames", 1))
	var w_world: float = float(tx.get_width()) / maxf(1.0, float(fr)) * px * float(ps.get("k", 0.8))
	var tw: int = maxi(4, roundi(w_world * sc * shadow_img.get_width() / (2.0 * float(theme.get("shadow", {}).get("rx", 8.0)))))
	var fine: bool = bool(ps.get("fine", false)) or shadow_atlas != null
	var lift: float = float(ps.get("lift", 0.3))
	if fine:
		if ps.has("big_k") and not _props_by_name.has(nm):   # 大型景物：脚底比整张图窄，影子收一点、往上提，大半压在景物下面
			w_world *= float(ps.big_k)
			lift = float(ps.get("big_lift", lift))
		tw = -maxi(3, roundi(w_world * sc * 0.5))   # 负数 = 按半径生成的那种，和按宽度拉伸的分开存
	var si: Image = _shadow_sc.get(tw)
	if si == null:
		if fine:
			# 大景物的投影偏得多一些（东西越高影子越长），小件最多 3 格
			var sd: Dictionary = shadow_def(theme.shadow, float(-tw))
			if tw < -14:
				sd.off = [int(sd.off[0]) * 2, int(sd.off[1]) * 2]
			si = _make_shadow(sd)
		else:
			si = shadow_img.duplicate()
			si.resize(tw, maxi(2, roundi(float(tw) * shadow_img.get_height() / shadow_img.get_width())), Image.INTERPOLATE_NEAREST)
		# 烘进地面后还要被雪面提白层（atmos.veil）罩一遍，对比度会掉一半：烘的时候按 bake_a 加浓，叠完与单位影子接近
		var ba: float = float(ps.get("bake_a", 1.0))
		if ba != 1.0:
			for y in si.get_height():
				for x in si.get_width():
					var c0: Color = si.get_pixel(x, y)
					if c0.a > 0.0:
						c0.a = minf(1.0, c0.a * ba)
						si.set_pixel(x, y, c0)
		_shadow_sc[tw] = si
	var c: Vector2 = (pos - origin) * sc - Vector2(0.0, si.get_height() * lift * 0.5)
	img.blend_rect(si, Rect2i(Vector2i.ZERO, si.get_size()), Vector2i(roundi(c.x - si.get_width() / 2.0), roundi(c.y - si.get_height() / 2.0)))


func _spr(name: String, frames: int, frame: int, pos: Vector2, flip: bool, fade_in_front := false) -> void:
	var tx: Texture2D = tex.get(name)
	if tx == null:
		return
	var width := tx.get_width()
	var fh: int = tx.get_height()
	var fw: int = width / frames
	var col: Color = Color.WHITE if own_col.has(name) else grade
	if fade_in_front:
		var ppos: Vector2 = g.ppos
		var pw := width / float(frames) * px * 0.5
		if pos.y > ppos.y and absf(pos.x - ppos.x) < pw + 10.0 and pos.y - ppos.y < fh * px:
			col.a = 0.4
	FD.blit(g.wcv, tx, FD.src(fw, fh, frames, frame), pos + g.draw_off, Vector2(fw, fh) * px, Vector2(0.5, 1.0), flip, col)   # 脚底锚点


# ------------------------------------------------------------------ 大型景物与碰撞

func _big() -> Dictionary:
	return theme.get("big_props", {})


func _big_prop(cx: int, cy: int) -> Array:
	var key := Vector2i(cx, cy)
	if big_cache.has(key):
		return big_cache[key]
	var out: Array = []
	var bd := _big()
	var lst: Array = bd.get("list", [])
	if not lst.is_empty():
		var cell: float = float(bd.get("cell", 560))
		var h: int = abs(hash(key + Vector2i(313, 7)))
		if h % 100 <= int(bd.get("chance", 55)):
			var name: String = lst[(h / 100) % lst.size()]
			var tx: Texture2D = tex.get(name)
			if tx != null:
				var p := Vector2(cx * cell + float((h / 7) % 380) + 90.0, cy * cell + float((h / 3001) % 380) + 90.0)
				if p.length() > float(bd.get("clear_radius", 420)) and (big_clear_r <= 0.0 or p.distance_to(big_clear_c) > big_clear_r):
					var rxk: Dictionary = bd.get("base_rx", {"default": 0.3, "terrain": 0.36})
					var rx: float = tx.get_width() * px * float(rxk.get(name, rxk.get("terrain", 0.36) if name.begins_with("terrain") else rxk.get("default", 0.3)))   # 可按贴图名单独定（docs/396 §8）
					out = [name, p, h, rx, rx * float(bd.get("base_ry", 0.38))]
	big_cache[key] = out
	return out


## 清掉圆内的大景物（画面与阻挡一起去掉）：换场地时由主题机制在模拟挂钩里调，无头 / 有界面一致
func clear_big_props(c: Vector2, r: float) -> void:
	big_clear_c = c
	big_clear_r = r
	big_cache.clear()


func collect_big_props(vs: Vector2) -> void:
	var bd := _big()
	if bd.get("list", []).is_empty():
		return
	var cell: float = float(bd.get("cell", 560))
	var ppos: Vector2 = g.cam_center()   # 镜头看着的位置（图鉴演示里镜头不跟博士；镜头一瞥时跟着镜头铺满）
	var x0 := floori((ppos.x - vs.x / 2.0 - 260.0) / cell)
	var y0 := floori((ppos.y - vs.y / 2.0 - 60.0) / cell)
	for cx in range(x0, x0 + int(vs.x / cell) + 3):
		for cy in range(y0, y0 + int(vs.y / cell) + 3):
			var bp := _big_prop(cx, cy)
			if not bp.is_empty():
				sort_props.append([bp[0], bp[1], bp[2]])


## push_out 的粗筛（docs/50 §9.11 ③）：景物中心落在本格 [90, 469] 像素内（_big_prop），最大底座半宽 _po_rx；
## 某个邻格的景物再大也够不着当前位置，就不查这一格（不建 Vector2i、不查字典）。结果与逐格全查相同
var _po_reach := -1.0       # < 0 = 未算；开局 / 换主题时重算
var _po_cell := 560.0
var _po_rx := 0.0           # 底座椭圆最大横半径
var _po_ry := 0.0           # 最大纵半径
## 地形阻挡（10-13 用户批准）：直线子弹撞景物底座即消失、冲刺撞底座即停、直线弹干员优先选视线内目标。旋钮 balance terrain/*
var tb_bul := true          # 我方直线弹
var tb_ebul := true         # 敌方直线弹（非 Boss）
var tb_boss := false        # Boss 直线弹（缺省不挡：Boss 弹幕按预警设计）
var tb_aim := true          # 自动瞄准优先视线内目标
var tb_dash := true         # 冲刺撞停
var tb_dash_px := 3.0       # 冲刺这一帧被推出超过此像素算撞上
var tb_log := {"bul": 0, "ebul": 0, "dash": 0}   # 遥测（只记录）：本局挡下的我方 / 敌方直线弹、撞停的冲刺次数（telemetry.record 的 terrain）


func _po_setup() -> void:
	var bd := _big()
	var lst: Array = bd.get("list", [])
	_po_cell = float(bd.get("cell", 560))
	var rxk: Dictionary = bd.get("base_rx", {"default": 0.3, "terrain": 0.36})
	_po_rx = 0.0
	for name in lst:
		var tx: Texture2D = tex.get(name)
		if tx != null:
			_po_rx = maxf(_po_rx, tx.get_width() * px * float(rxk.get(name, rxk.get("terrain", 0.36) if String(name).begins_with("terrain") else rxk.get("default", 0.3))))
	_po_ry = _po_rx * float(bd.get("base_ry", 0.38))
	_po_reach = 0.0 if lst.is_empty() or _po_rx <= 0.0 else 1.0
	# 地形阻挡旋钮（balance terrain/*，开局 / 换主题时读一次；逐弹逐帧不查 Bal）
	tb_bul = Bal.v("terrain/block_bullets", 1.0) > 0.0
	tb_ebul = Bal.v("terrain/block_enemy_bullets", 1.0) > 0.0
	tb_boss = Bal.v("terrain/block_boss_bullets", 0.0) > 0.0
	tb_aim = Bal.v("terrain/aim_los", 1.0) > 0.0
	tb_dash = Bal.v("terrain/dash_stop", 1.0) > 0.0
	tb_dash_px = Bal.v("terrain/dash_stop_px", 3.0)


## 原生核心（docs/101 §4.7）要的景物推出参数：[有没有会挡的景物, 格子边长, 最大半轴 rx, ry]
func push_params() -> Array:
	if _po_reach < 0.0:
		_po_setup()
	return [_po_reach != 0.0, _po_cell, _po_rx, _po_ry]


## 原生核心要的景物底座表：格子范围 [x0..x1] × [y0..y1] 里有景物的格。
## 返回 [格子坐标 PackedInt32Array（cx, cy 交替）, 中心 PackedVector2Array（= bp[1] + Vector2(0, -bp[4] * 0.6)，与 push_out 同一算式）, 半轴 PackedFloat64Array（rx, ry 交替）]
func push_table(x0: int, x1: int, y0: int, y1: int) -> Array:
	var cells := PackedInt32Array()
	var cs := PackedVector2Array()
	var rs := PackedFloat64Array()
	for cx in range(x0, x1 + 1):
		for cy in range(y0, y1 + 1):
			var bp := _big_prop(cx, cy)
			if bp.is_empty():
				continue
			cells.append(cx)
			cells.append(cy)
			cs.append(bp[1] + Vector2(0, -bp[4] * 0.6))
			rs.append(bp[3])
			rs.append(bp[4])
	return [cells, cs, rs]


## 把圆形实体推出景物底座（椭圆）
func push_out(pos: Vector2, r: float) -> Vector2:
	if _po_reach < 0.0:
		_po_setup()
	if _po_reach == 0.0:
		return pos
	var cell: float = _po_cell
	var cx := floori(pos.x / cell)
	var cy := floori(pos.y / cell)
	var mx: float = _po_rx + r + 1.0
	var my: float = _po_ry + r * 0.6 + _po_ry * 0.6 + 1.0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			# 邻格景物中心 x ∈ [(cx+dx)·cell + 90, + 469]，y 再上移至多 0.6·ry；推挤会改 pos，所以每格用当前 pos 判
			if dx == -1 and pos.x - ((cx - 1) * cell + 469.0) >= mx:
				continue
			if dx == 1 and ((cx + 1) * cell + 90.0) - pos.x >= mx:
				continue
			if dy == -1 and pos.y - ((cy - 1) * cell + 469.0) >= my:
				continue
			if dy == 1 and ((cy + 1) * cell + 90.0) - pos.y >= my:
				continue
			var bp := _big_prop(cx + dx, cy + dy)
			if bp.is_empty():
				continue
			var c: Vector2 = bp[1] + Vector2(0, -bp[4] * 0.6)
			var rx: float = bp[3] + r
			var ry: float = bp[4] + r * 0.6
			var d := pos - c
			var q := Vector2(d.x / rx, d.y / ry)
			var ql := q.length()
			if ql < 1.0:
				if ql < 0.001:
					q = Vector2.RIGHT
					ql = 1.0
				var qn := q / ql
				pos = c + Vector2(qn.x * rx, qn.y * ry)
	return pos


## 本局有没有会挡东西的景物（无景物主题 = false）。量帧开关 g.perf_alt 不再关阻挡：测量工具只许影响绘制，不改玩法（docs/101 S4，10-15）
func blocks() -> bool:
	if _po_reach < 0.0:
		_po_setup()
	return _po_reach > 0.0


## 邻格粗筛：景物中心 x ∈ [cx·cell + 90, + 469]，底座中心再上移 0.6·ry；[x0, x1] × [y0, y1] 够得着的格子范围
func _cells(x0: float, y0: float, x1: float, y1: float) -> Rect2i:
	var cell: float = _po_cell
	var ax := ceili((x0 - _po_rx - 469.0) / cell)
	var bx := floori((x1 + _po_rx - 90.0) / cell)
	var ay := ceili((y0 - _po_ry - 469.0) / cell)
	var by := floori((y1 + _po_ry * 1.6 - 90.0) / cell)
	return Rect2i(ax, ay, bx - ax, by - ay)


## 点是否在任一景物底座椭圆内（与 push_out 同一椭圆，r = 0）
func point_blocked(p: Vector2) -> bool:
	if not blocks():
		return false
	var rc := _cells(p.x, p.y, p.x, p.y)
	for cx in range(rc.position.x, rc.end.x + 1):
		for cy in range(rc.position.y, rc.end.y + 1):
			var bp := _big_prop(cx, cy)
			if bp.is_empty():
				continue
			var d: Vector2 = p - (bp[1] + Vector2(0, -bp[4] * 0.6))
			var qx: float = d.x / bp[3]
			var qy: float = d.y / bp[4]
			if qx * qx + qy * qy < 1.0:
				return true
	return false


## 线段 a→b 是否穿过任一景物底座椭圆（自动瞄准的视线判定）
func segment_blocked(a: Vector2, b: Vector2) -> bool:
	if not blocks():
		return false
	var rc := _cells(minf(a.x, b.x), minf(a.y, b.y), maxf(a.x, b.x), maxf(a.y, b.y))
	for cx in range(rc.position.x, rc.end.x + 1):
		for cy in range(rc.position.y, rc.end.y + 1):
			var bp := _big_prop(cx, cy)
			if bp.is_empty():
				continue
			# 缩放到单位圆：椭圆 → 圆，线段到圆心最近距离 < 1 即穿过
			var c: Vector2 = bp[1] + Vector2(0, -bp[4] * 0.6)
			var sc := Vector2(1.0 / bp[3], 1.0 / bp[4])
			var pa: Vector2 = (a - c) * sc
			var ab: Vector2 = (b - a) * sc
			var l2: float = ab.length_squared()
			var k: float = 0.0 if l2 < 0.0001 else clampf(-pa.dot(ab) / l2, 0.0, 1.0)
			if (pa + ab * k).length_squared() < 1.0:
				return true
	return false


## 直线弹撞岩：p = 弹体的地面判定点。只在「先在底座外、后进底座」时算撞上
##（出手点落在底座里的，例如站在岩石正下方抬手出手，先放行到它飞出底座）。撞上时播碎屑
func bullet_blocked(b: Dictionary, p: Vector2, enemy := false) -> bool:
	if not point_blocked(p):
		if not b.has("tbo"):
			b["tbo"] = true
		return false
	if not b.has("tbo"):
		return false
	g.vfx.rock_chip(p, b.get("vel", b.get("v", Vector2.ZERO)))
	tb_log["ebul" if enemy else "bul"] += 1
	return true


# ------------------------------------------------------------------ 氛围层

## 海中浮游颗粒：跟随视口循环
func update_snow(dt: float, vs: Vector2) -> void:
	var ppos: Vector2 = g.ppos
	var fv: Vector2 = snow_fall
	for s in snow:
		s.p += fv * s.v * dt
		s.s += dt
		var rel: Vector2 = s.p - ppos
		if rel.y < -vs.y * 0.6:
			s.p.y += vs.y * 1.2
		elif rel.y > vs.y * 0.6:
			s.p.y -= vs.y * 1.2
		if rel.x < -vs.x * 0.6:
			s.p.x += vs.x * 1.2
		elif rel.x > vs.x * 0.6:
			s.p.x -= vs.x * 1.2


func draw_snow() -> void:
	var sc: Array = theme.get("snow", {}).get("color", [0.8, 0.9, 1.0])
	# 后期降噪（render/declutter snow_k，缺省 1 = 不变）：拥挤时浮游颗粒变淡；--clutterdbg=noamb 量测时不显示
	var sk: float = 0.0 if g.world._dbg_amb else Dc.at("snow_k", g.world.dcrowd) * g.world.env_dim   # env_dim：docs/251 V10 环境颗粒压暗
	var nvis: int = int(round(snow.size() * snow_k))
	for i in nvis:
		var s: Dictionary = snow[i]
		var c := Color(sc[0], sc[1], sc[2], (0.25 + 0.15 * sin(s.s * 2.0)) * sk)
		g.wcv.draw_rect(Rect2((s.p + Vector2(sin(s.s) * 6.0, 0)).round(), Vector2(2, 2)), c)


## 2.5D 远景光束（画在加法层 ci 上）
func draw_god_rays(ci: CanvasItem, vs: Vector2, cp: Vector2) -> void:
	var gr: Dictionary = theme.get("god_rays", {})
	if gr.is_empty():
		return
	var span: float = float(gr.get("span", 1900))
	var col: Array = gr.get("color", [1.8, 2.4, 2.8])
	var a0: float = float(gr.get("alpha", 0.05))
	var gk: float = Look.p("god") * Dc.at("god_k", g.world.dcrowd)   # 观感预设 render/look ≥ 3 减淡远景光束（加法层叠出的乳白雾感）；后期降噪 render/declutter god_k
	if g.optical_on and g.optical.fx1:
		return   # 光学观感 · 防油腻 ④（10-23）：环境雾只压暗不加白，加法远景光束（乳白雾）不画
	var t: float = g.t
	for k in int(gr.get("count", 6)):
		var base := fposmod(k * 331.0 - cp.x * 0.5 + t * 6.0, span) - span / 2.0
		var x := cp.x + base
		var w := 50.0 + 40.0 * float(k % 3)
		var top := cp.y - vs.y / 2.0 - 40.0
		var bot := cp.y + vs.y / 2.0 + 40.0
		var sl := 260.0
		var a := (a0 + 0.03 * sin(t * 0.4 + k * 1.7)) * gk
		var c0 := Color(col[0], col[1], col[2], a)
		var c1 := Color(col[0], col[1], col[2], 0.0)
		ci.draw_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + w, top), Vector2(x + w - sl, bot), Vector2(x - sl, bot)]),
			PackedColorArray([c0, c0, c1, c1]))


## 2.5D 前景：镜头前的虚化剪影，靠近画面中央时变淡
func draw_foreground(ci: CanvasItem, vs: Vector2, cp: Vector2) -> void:
	var fd: Dictionary = theme.get("foreground", {})
	if fd.is_empty() or fg_tex.is_empty():
		return
	# 光学观感下的前景（render/optical_fg_px，docs/130 A3）：1 = 像素剪影、0 = 不画（缺省，用户 10-24「看不出来区别」）、-1 = 原虚化剪影；光学关（低档）照旧虚化
	var fg_mode: float = Bal.v("render/optical_fg_px", 0.0)
	if g.optical_on and fg_mode == 0.0:
		return
	var par: float = float(fd.get("parallax", 1.35))
	var cell: float = float(fd.get("cell", 520))
	var col: Array = fd.get("color", [0.10, 0.30, 0.34])
	var fc := cp * par
	var x0 := floori((fc.x - vs.x) / cell)
	var y0 := floori((fc.y - vs.y) / cell)
	for cx in range(x0, x0 + int(vs.x * 2.0 / cell) + 2):
		for cy in range(y0, y0 + int(vs.y * 2.0 / cell) + 2):
			var h: int = abs(hash(Vector2i(cx, cy) * 7 + Vector2i(3, 11)))
			if h % 5 > 1:
				continue
			var fp := Vector2(cx * cell + float(h % 300), cy * cell + float((h / 300) % 300))
			var wp := fp - fc + cp
			var sp := wp - cp
			var dc := Vector2(sp.x / (vs.x * 0.5), sp.y / (vs.y * 0.5)).length()
			var a := clampf((dc - 0.45) / 0.5, 0.0, 1.0) * 0.8
			if a <= 0.01:
				continue
			var big := 0.8 + 0.25 * float(h % 3)
			var sway := sin(g.t * 0.7 + float(h % 10)) * 0.06
			if g.optical_on and not fg_px.is_empty() and fg_mode > 0.0:
				# 像素风（docs/130 A3，用户 10-24）：硬边剪影、整数倍放大（每个原图像素 = PX_FG 档里最近的偶数世界像素，落在低分辨率层 2 px 格上），
				# 不旋转（转了像素会歪），摆动改成按 2 px 步进的横向平移；大小档与虚化版同一套（约 0.8 / 1.05 / 1.3 倍）
				var pt: Texture2D = fg_px[(0 if h % 3 != 0 else 1) % fg_px.size()]
				var k: float = 2.0 * roundf(4.0 * big)
				var ps := Vector2(pt.get_width(), pt.get_height()) * k
				var sx: float = 2.0 * roundf(sway * ps.y * 0.25)
				var o := (wp + Vector2(sx - ps.x / 2.0, -ps.y)).snapped(Vector2(2.0, 2.0))
				if h % 2 == 0:
					ci.draw_set_transform(o + Vector2(ps.x, 0.0), 0.0, Vector2(-1.0, 1.0))
					ci.draw_texture_rect(pt, Rect2(Vector2.ZERO, ps), false, Color(col[0], col[1], col[2], a))
					ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					ci.draw_texture_rect(pt, Rect2(o, ps), false, Color(col[0], col[1], col[2], a))
				continue
			var tx: Texture2D = fg_tex[(0 if h % 3 != 0 else 1) % fg_tex.size()]
			var size := Vector2(tx.get_width(), tx.get_height()) * big
			ci.draw_set_transform(wp, sway, Vector2(-1.0 if h % 2 == 0 else 1.0, 1.0))
			ci.draw_texture_rect(tx, Rect2(Vector2(-size.x / 2.0, -size.y), size), false, Color(col[0], col[1], col[2], a))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 前景两种剪影 [虚化, 像素]：同一张原图只算一次（精英化演出每次都新建一局，原来次次重算 5 毫秒，docs/50 §54.19）；网页不留底
static var _sil_memo := {}   # 原图 → [帧数, 虚化, 像素]

static func _silhouettes(src: Texture2D, frames: int) -> Array:
	var m = _sil_memo.get(src)
	if m == null or int(m[0]) != frames:
		m = [frames, _blur_silhouette(src, frames), _px_silhouette(src, frames)]
		if not OS.has_feature("web"):
			_sil_memo[src] = m
	return [m[1], m[2]]


## 像素剪影（光学观感用）：取第一帧，alpha > 0.5 的像素填白、其余透明，原尺寸（放大交给绘制时整数倍 + 最近邻）
static func _px_silhouette(src: Texture2D, frames: int) -> Texture2D:
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var fw := img.get_width() / frames
	var fh := img.get_height()
	var out := Image.create(fw, fh, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in fh:
		for x in fw:
			if img.get_pixel(x, y).a > 0.5:
				out.set_pixel(x, y, Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(out)


## 把像素图变成柔和的剪影（取第一帧 -> 放大 -> 缩小再放大模拟高斯模糊）
static func _blur_silhouette(src: Texture2D, frames: int) -> Texture2D:
	var img := src.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var fw := img.get_width() / frames
	var fh := img.get_height()
	var pad := 4
	var out := Image.create(fw + pad * 2, fh + pad * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in fh:
		for x in fw:
			var a := img.get_pixel(x, y).a
			if a > 0.0:
				out.set_pixel(x + pad, y + pad, Color(1, 1, 1, a))
	var w := out.get_width()
	var h := out.get_height()
	out.resize(w * 8, h * 8, Image.INTERPOLATE_BILINEAR)
	out.resize(w * 3, h * 3, Image.INTERPOLATE_BILINEAR)
	out.resize(w * 8, h * 8, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(out)


# ------------------------------------------------------------------ 溟痕（地形危害）：参数来自主题，生成 / 结算仍在 game.gd

func mire_cfg() -> Dictionary:
	return theme.get("mire", {})


## 下一次自然生成溟痕的间隔（秒）
func mire_next_interval(t: float) -> float:
	var m := mire_cfg()
	var iv: Array = m.get("interval", [16, 24])
	return maxf(float(m.get("interval_min", 5)), g.rng.randf_range(float(iv[0]), float(iv[1])) - t / 30.0)


## 一块新的自然溟痕
func mire_new(pos: Vector2, t: float, endless: bool) -> Dictionary:
	var m := mire_cfg()
	var rr: Array = m.get("radius", [70, 110])
	# 新溟痕的半径随时间放大，封顶 enemy/mire_grow_cap（用户 10-29「溟痕不能无限扩张」；0 = 不封顶，同改动前）
	var gc: float = Bal.v("enemy/mire_grow_cap", 1.3)
	var grow := 1.0 + t / 600.0
	if gc > 0.0:
		grow = minf(grow, gc)
	var d := {"pos": pos, "r": 16.0, "maxr": g.rng.randf_range(float(rr[0]), float(rr[1])) * grow,
		"life": (float(m.get("life_base", 45)) + t / 20.0) if not endless else 9999.0, "seed": g.rng.randf() * 100.0}
	# 点燃的引航灯标周围禁刷期内不生成自然溟痕（run/beacon.gd）：随机数照常消耗，只把寿命置 0，下一帧被滤掉
	if g.beacon_sys != null and g.beacon_sys.blocks(pos):
		d.life = 0.0
	return d


## 场上自然溟痕（不含怪物留痕 / Boss 溟痕 / 淡出中的）按上限半径算的总面积 Σ π·maxr² 是否已到 enemy/mire_area_cap
## （用户 10-29「溟痕不能无限扩张」）：到了就不再刷新新的自然溟痕、逼近也不再长大。0 = 不设总面积上限，同改动前
func mire_area_full() -> bool:
	var cap: float = Bal.v("enemy/mire_area_cap", 610000.0)
	if cap <= 0.0:
		return false
	var a := 0.0
	for x in g.mires:
		if x.has("src") or x.get("boss", false) or x.life <= 0.0 or x.has("fade"):
			continue
		var mr: float = float(x.get("maxr", x.r))
		a += PI * mr * mr
	return a >= cap


## ---- 溟痕 v2（Codex art/archive/incoming_1028/world_spec_1024，用户 10-24 验收；tools/install_world_spec.py 装成两张图集）：
## 底图 mire_tile_ab（A / B 变体 × 2 帧，各 64×64 美术像素）按全局美术像素格 1:1 平铺，不再按 r × 2.3 拉伸；
## 判定圆按 MIRE_CELL（16 美术像素 = 32 世界单位）一格栅格化（格心在圆内 = 内区），圈外紧邻的格按邻接画 12 片围边
## （mire_edge_atlas：边片遮罩 × 同相位底图，任意格位与内区脉络连续）；每 64 格块按坐标哈希取 A / B。
## _emit 层排进光学发光层（g.glow_tex_next，光学观感开时）。纯画面；栅格按半径 4 单位一档缓存在溟痕字典的 _mc 里
const MIRE_CELL := 16
var mire_v2 := false
var _mire_ab: Texture2D
var _mire_ab_e: Texture2D
var _mire_edge: Texture2D
var _mire_edge_e: Texture2D


func _mire_v2_load() -> void:
	_cc_uv = [{}, {}]
	calm = theme.get("mire_calm", {})
	if not calm.is_empty():
		for n in ["mire2_web", "mire2_web_emit", "mire2_edge"]:
			tex[n] = A.tex(n) if A.has_override(n) else null   # 不走 _load：溟痕是危险区，不跟着地面一起降饱和
			if tex[n] == null:
				calm = {}
				break
	mire_v2 = A.has_override("mire_tile_ab") and A.has_override("mire_edge_atlas")
	if mire_v2:
		_mire_ab = A.tex("mire_tile_ab")
		_mire_edge = A.tex("mire_edge_atlas")
		_mire_ab_e = A.tex("mire_tile_ab_emit") if A.has_override("mire_tile_ab_emit") else null
		_mire_edge_e = A.tex("mire_edge_atlas_emit") if A.has_override("mire_edge_atlas_emit") else null


## 一组内区格（Dictionary Vector2i → true）补洞后求围边：[内区格 Array, 围边 Array[Vector3i(格 x, 格 y, 片号)]]。
## 补洞：圈外格四邻有对边一对或三面以上在内区的并进内区（否则没有对应边片）。片号同 HANDOFF：0 N 1 E 2 S 3 W、4–7 外角 NW NE SE SW、8–11 内角 NW NE SE SW
## 查邻格走按包围盒铺开的字节格（1 = 内区，2 = 这一趟要补的洞，3 = 围边看过了），不逐个查字典；结果和次序与逐格查字典时相同（docs/50 §54.10）
func mire_cells(ins: Dictionary) -> Array:
	if ins.is_empty():
		return [[], []]
	var keys: Array = ins.keys()
	var k0: Vector2i = keys[0]
	var x0: int = k0.x
	var x1: int = x0
	var y0: int = k0.y
	var y1: int = y0
	for c: Vector2i in keys:
		x0 = mini(x0, c.x)
		x1 = maxi(x1, c.x)
		y0 = mini(y0, c.y)
		y1 = maxi(y1, c.y)
	# 补洞只会补在包围盒里（要有对边一对），围边在盒外一格、它的邻格在盒外两格
	x0 -= 2
	y0 -= 2
	var w: int = x1 - x0 + 3
	var gr := PackedByteArray()
	gr.resize(w * (y1 - y0 + 3))
	var ids := PackedInt32Array()
	for c: Vector2i in keys:
		var i: int = (c.y - y0) * w + c.x - x0
		gr[i] = 1
		ids.append(i)
	for _pass in 3:
		var add := PackedInt32Array()
		for i in ids:
			# 格 i 自己就在内区：它的邻格 q 要补，只差 q 的另一头，或者 q 两侧都在
			var q: int = i - w
			if gr[q] == 0 and (gr[q - w] == 1 or (gr[q - 1] == 1 and gr[q + 1] == 1)):
				gr[q] = 2
				add.append(q)
			q = i + 1
			if gr[q] == 0 and (gr[q + 1] == 1 or (gr[q - w] == 1 and gr[q + w] == 1)):
				gr[q] = 2
				add.append(q)
			q = i + w
			if gr[q] == 0 and (gr[q + w] == 1 or (gr[q - 1] == 1 and gr[q + 1] == 1)):
				gr[q] = 2
				add.append(q)
			q = i - 1
			if gr[q] == 0 and (gr[q - 1] == 1 or (gr[q - w] == 1 and gr[q + w] == 1)):
				gr[q] = 2
				add.append(q)
		if add.is_empty():
			break
		for q in add:
			gr[q] = 1
			var v := Vector2i(q % w + x0, q / w + y0)
			ins[v] = true
			keys.append(v)
		ids.append_array(add)
	var border: Array = []
	var around := PackedInt32Array([-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1])
	for i in ids:
		for d in around:
			var q: int = i + d
			if gr[q] != 0:
				continue
			gr[q] = 3
			var n: bool = gr[q - w] == 1
			var s: bool = gr[q + w] == 1
			var e: bool = gr[q + 1] == 1
			var o: bool = gr[q - 1] == 1
			var qx: int = q % w + x0
			var qy: int = q / w + y0
			var t := -1
			if s and e:
				t = 8
			elif s and o:
				t = 9
			elif n and o:
				t = 10
			elif n and e:
				t = 11
			elif s:
				t = 0
			elif o:
				t = 1
			elif n:
				t = 2
			elif e:
				t = 3
			if t >= 0:
				border.append(Vector3i(qx, qy, t))
				continue
			if gr[q + w + 1] == 1:
				border.append(Vector3i(qx, qy, 4))
			if gr[q + w - 1] == 1:
				border.append(Vector3i(qx, qy, 5))
			if gr[q - w - 1] == 1:
				border.append(Vector3i(qx, qy, 6))
			if gr[q - w + 1] == 1:
				border.append(Vector3i(qx, qy, 7))
	return [keys, border]


## 按格画一组溟痕（内区先画、围边后画，各自同一张图集连续合批）；col 的 alpha = 淡入淡出
func draw_mire_cells(cells: Array, f: int, col: Color) -> void:
	if not calm.is_empty():
		_calm_band(cells, col)
		return
	# docs/139 §6 试验旋钮：render/mire_anim（1 = 两帧每 0.5 秒交替，缺省；0 = 定格第 1 帧）、render/mire_alpha（溟痕本体不透明度倍率，缺省 1）
	_mire_knobs()
	if _mk_anim <= 0.0:
		f = 0
	col.a *= _mk_alpha
	col *= _mk_tint
	var cw: float = MIRE_CELL * g.PX
	var glow: bool = g.optical_on and _mire_ab_e != null
	var gc := Color(col.r, col.g, col.b, col.a * _mk_emit)   # 发光层强度（全亮会盖掉紫色底）
	if g.world.wd_new(4):
		_mire_cells_tri(cells, f, col, glow, gc)
		return
	for c in cells[0]:
		var gx: int = c.x * MIRE_CELL
		var gy: int = c.y * MIRE_CELL
		var src := Rect2((_mire_var(gx, gy) * 2 + f) * 64 + posmod(gx, 64), posmod(gy, 64), MIRE_CELL, MIRE_CELL)
		var dst := Rect2(Vector2(c) * cw, Vector2(cw, cw))
		g.wcv.draw_texture_rect_region(_mire_ab, dst, src, col)
		if glow:
			g.glow_tex_next.append([_mire_ab_e, dst, src, gc])
	for b in cells[1]:
		var gx: int = b.x * MIRE_CELL
		var gy: int = b.y * MIRE_CELL
		var ph: int = (posmod(gx, 64) / MIRE_CELL) * 4 + posmod(gy, 64) / MIRE_CELL
		var src := Rect2(ph * MIRE_CELL, ((_mire_var(gx, gy) * 12 + b.z) * 2 + f) * MIRE_CELL, MIRE_CELL, MIRE_CELL)
		var dst := Rect2(Vector2(b.x, b.y) * cw, Vector2(cw, cw))
		g.wcv.draw_texture_rect_region(_mire_edge, dst, src, col)
		if glow and _mire_edge_e != null:
			g.glow_tex_next.append([_mire_edge_e, dst, src, gc])


## 溟痕格的快速写法（docs/319 §22 ③）：一片溟痕的内区格 / 围边格各自拼成一个贴图三角形数组（每格两个三角形，
## 顶点 = 原来的目标矩形四角，UV = 原来的源矩形按贴图尺寸归一，算法同引擎画贴图矩形），一片两次提交，取代逐格 draw_texture_rect_region。
## 同贴图、同次序（内区 → 围边）、同颜色，格与格不重叠；几何按格表缓存在 cells[2]（格表本身已按溟痕位置 / 半径缓存），每帧只按帧号取 UV。
## 光学发光层同样排一条三角形（g.glow_tex_next 里 5 项的条目，optical._draw_glow 认）。--wdold=4 走逐格旧写法对照
func _mire_cells_tri(cells: Array, f: int, col: Color, glow: bool, gc: Color) -> void:
	if cells.size() < 3:
		cells.append(_mire_geo(cells))
	var geo: Array = cells[2]
	if _mg_on:
		_mire_group_add(geo, f, col, glow, gc)
		return
	var ci: RID = g.wcv.get_canvas_item()
	var cs := PackedColorArray([col])
	var pb: PackedVector2Array = geo[0]
	if not pb.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), pb, cs, geo[1 + f], PackedInt32Array(), PackedFloat32Array(), _mire_ab.get_rid())
		if glow:
			g.glow_tex_next.append([_mire_ab_e, pb, geo[1 + f], gc, true])
	var pe: PackedVector2Array = geo[3]
	if not pe.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), pe, cs, geo[4 + f], PackedInt32Array(), PackedFloat32Array(), _mire_edge.get_rid())
		if glow and _mire_edge_e != null:
			g.glow_tex_next.append([_mire_edge_e, pe, geo[4 + f], gc, true])


## 溟痕格合并提交（docs/444，OPT_MIREMERGE）：原来每片溟痕两次 canvas_item_add_triangle_array（内区 → 围边），网页上每次都要新建一组顶点数组 / 缓冲。
## world._draw_mires 期间开组：一片溟痕的包围盒和组里已有的任何一片都不相交时并进组（内区、围边各自接在组尾，顶点色逐顶点填同一颜色），
## 相交就先把组提交掉再开新组。组内各片互不重叠，所以「各片内区全部 → 各片围边全部」与「逐片内区 → 围边」画出来逐像素相同；
## 跨组的先后与原来相同。光学发光层的条目照旧逐片排（optical 另画一遍，顺序不变）
var _mg_on := false
var _mg_boxes: Array = []
var _mg_b := [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedColorArray()]   # [顶点, UV, 本体色, 发光色]
var _mg_e := [PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedColorArray()]
var _mg_glow := false


func mire_group_begin() -> void:
	_cm_clear()
	_cm_kept = []
	_mg_on = mire_v2 and g.world != null and g.world.wd_new(4) and not (g.opt_old & g.OPT_MIREMERGE)


func mire_group_end() -> void:
	_calm_flush()
	_mire_group_flush()
	_mg_on = false


func _mire_group_add(geo: Array, f: int, col: Color, glow: bool, gc: Color) -> void:
	if geo.size() < 7:
		var bb := Rect2()
		var first := true
		for arr in [geo[0], geo[3]]:
			for p in arr:
				if first:
					bb = Rect2(p, Vector2.ZERO)
					first = false
				else:
					bb = bb.expand(p)
		geo.append(bb)
	var box: Rect2 = geo[6]
	for b in _mg_boxes:
		if (b as Rect2).intersects(box, true):
			_mire_group_flush()
			break
	_mg_boxes.append(box)
	_mg_glow = glow   # 同一帧各片相同（optical_on 与发光贴图都是整帧的）
	for spec in [[_mg_b, 0, _mire_ab_e], [_mg_e, 3, _mire_edge_e]]:
		var grp: Array = spec[0]
		var i0: int = spec[1]
		var pp: PackedVector2Array = geo[i0]
		if pp.is_empty():
			continue
		var uv: PackedVector2Array = geo[i0 + 1 + f]
		grp[0].append_array(pp)
		grp[1].append_array(uv)
		var cs := PackedColorArray()
		cs.resize(pp.size())
		cs.fill(col)
		grp[2].append_array(cs)
		if glow and spec[2] != null:
			cs.fill(gc)
			grp[3].append_array(cs)   # 发光层同组合并（optical 认 5 项条目的第 4 项为逐顶点色数组）


func _mire_group_flush() -> void:
	_mg_boxes.clear()
	var ci: RID = g.wcv.get_canvas_item()
	for spec in [[_mg_b, _mire_ab, _mire_ab_e], [_mg_e, _mire_edge, _mire_edge_e]]:
		var grp: Array = spec[0]
		if (grp[0] as PackedVector2Array).is_empty():
			continue
		RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), grp[0], grp[2], grp[1], PackedInt32Array(), PackedFloat32Array(), (spec[1] as Texture2D).get_rid())
		if _mg_glow and spec[2] != null and not (grp[3] as PackedColorArray).is_empty():
			g.glow_tex_next.append([spec[2], grp[0], grp[1], grp[3], true])
		grp[0] = PackedVector2Array()
		grp[1] = PackedVector2Array()
		grp[2] = PackedColorArray()
		grp[3] = PackedColorArray()


## [内区顶点, 内区 UV（帧 0）, 内区 UV（帧 1）, 围边顶点, 围边 UV（帧 0）, 围边 UV（帧 1）]；源 / 目标矩形与 draw_mire_cells 逐格写法同一算式
func _mire_geo(cells: Array) -> Array:
	var cw: float = MIRE_CELL * g.PX
	var pb := PackedVector2Array()
	var ub0 := PackedVector2Array()
	var ub1 := PackedVector2Array()
	var tps := Vector2(1.0 / _mire_ab.get_width(), 1.0 / _mire_ab.get_height())
	for c in cells[0]:
		var gx: int = c.x * MIRE_CELL
		var gy: int = c.y * MIRE_CELL
		_quad_pts(pb, Rect2(Vector2(c) * cw, Vector2(cw, cw)))
		for f in 2:
			_quad_uv(ub0 if f == 0 else ub1, Rect2((_mire_var(gx, gy) * 2 + f) * 64 + posmod(gx, 64), posmod(gy, 64), MIRE_CELL, MIRE_CELL), tps)
	var pe := PackedVector2Array()
	var ue0 := PackedVector2Array()
	var ue1 := PackedVector2Array()
	var tpe := Vector2(1.0 / _mire_edge.get_width(), 1.0 / _mire_edge.get_height())
	for b in cells[1]:
		var gx: int = b.x * MIRE_CELL
		var gy: int = b.y * MIRE_CELL
		var ph: int = (posmod(gx, 64) / MIRE_CELL) * 4 + posmod(gy, 64) / MIRE_CELL
		_quad_pts(pe, Rect2(Vector2(b.x, b.y) * cw, Vector2(cw, cw)))
		for f in 2:
			_quad_uv(ue0 if f == 0 else ue1, Rect2(ph * MIRE_CELL, ((_mire_var(gx, gy) * 12 + b.z) * 2 + f) * MIRE_CELL, MIRE_CELL, MIRE_CELL), tpe)
	return [pb, ub0, ub1, pe, ue0, ue1]


## 矩形 → 两个三角形（左上、右上、右下 / 左上、右下、左下）
static func _quad_pts(out: PackedVector2Array, r: Rect2) -> void:
	var a: Vector2 = r.position
	var b: Vector2 = r.position + r.size
	out.append_array([a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)])


## 源矩形（像素）→ 同顺序的六个 UV：引擎画贴图矩形时先把源矩形的位置、大小各乘 1 / 贴图尺寸，四角 = 位置 + 大小 × (0 / 1)
static func _quad_uv(out: PackedVector2Array, src: Rect2, tps: Vector2) -> void:
	var p: Vector2 = src.position * tps
	var z: Vector2 = src.size * tps
	var b: Vector2 = p + z
	out.append_array([p, Vector2(b.x, p.y), b, p, b, Vector2(p.x, b.y)])


## docs/139 §6 试验旋钮 render/mire_tint_r / _g / _b（缺省 1, 1, 1）：溟痕本体与判定圈乘色，靛紫往深海青灰移（保留蓝调）
func mire_tint() -> Color:
	_mire_knobs()
	return _mk_tint


## 溟痕旋钮每帧读一次（每片溟痕、每格都要用；docs/50 §26：Bal.v 每次拆路径约 1.4 µs）
var _mk_frame := -1
var _mk_tint := Color.WHITE
var _mk_anim := 1.0
var _mk_alpha := 1.0
var _mk_emit := 0.35
func _mire_knobs() -> void:
	var fr: int = Engine.get_process_frames()
	if fr == _mk_frame:
		return
	_mk_frame = fr
	_mk_tint = Color(Bal.v("render/mire_tint_r", 0.5), Bal.v("render/mire_tint_g", 0.95), Bal.v("render/mire_tint_b", 0.8), 1.0)
	_mk_anim = Bal.v("render/mire_anim", 1.0)
	_mk_alpha = Bal.v("render/mire_alpha", 0.8)
	_mk_emit = Bal.v("render/optical_mire_emit", 0.35)


## 64 格块取 A / B 变体（约三分之一 B，减轻 64 像素周期感）
func _mire_var(gx: int, gy: int) -> int:
	return 1 if posmod(hash(Vector2i(floori(gx / 64.0), floori(gy / 64.0))), 3) == 0 else 0


## ---- 照原作的溟痕（docs/458，地图 json 的 "mire_calm"，旋钮 render/mire_calm，图由 tools/ds_mire_gen.py 生成）----
## 一张带洞的薄膜按世界坐标铺在地上（周期 128 美术像素），一滩溟痕 = 从膜上取出判定用的那个椭圆，两像素一行。溟痕长大只是露出更多，
## 几滩挨着时膜自然接上。从外到里套几圈，各取暗一档的膜，越往外越暗；画出来的就是伤人的范围，不再另画判定圈。
## 不抽随机数、不改任何对局状态。一滩的顶点存在它自己身上，半径或位置动了一格才重算，
## 一帧最多重算一滩，别的先用上一格的；一帧提交两次：本体、发光
const CALM_N := 128
const CALM_BIG := [[4, 0.0], [2, 1.6], [1, 4.0], [0, 8.0]]     # [第几层, 往里收几格]
const CALM_SMALL := [[3, 0.0]]     # 小滩：缩小一半的同一张膜，不描边，怪物拖出来的一串才连成一片
var calm: Dictionary = {}
var _cm: Array = []        # 本体 / 发光 / 边，各 [顶点, UV, 顶点色]。边排在所有本体前面：挨着的几滩，边被膜盖住，融成一片
var _cm_f := -1            # 哪一帧已经重算过一滩
var _cm_rc: Dictionary = {}     # 正在被灯标清掉的几滩：位置 → 存着的顶点


func _cm_clear() -> void:
	_cm = []
	for i in 3:
		_cm.append([PackedVector2Array(), PackedVector2Array(), PackedColorArray()])


## 一滩的顶点：c 中心、rx 横半径（美术像素）→ [本体顶点, 本体 UV, 发光顶点, 发光 UV, 边顶点, 边 UV]
func _calm_spans(c: Vector2i, rx: int, sd: float) -> Array:
	var out := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	var tz: Vector2 = Vector2.ONE / tex["mire2_web"].get_size()
	var te: Vector2 = Vector2.ONE / tex["mire2_web_emit"].get_size()
	var ry: float = rx * 0.72
	var am: float = minf(2.0, rx * 0.04)                         # 边上缓缓地弯两三格
	var lays: Array = CALM_BIG if rx >= 22 else CALM_SMALL
	for y in range(floori((c.y - ry) * 0.5) * 2, c.y + ceili(ry) + 1, 2):
		var wl: float = am * (0.8 * sin(y * 0.13 + sd) + sin(y * 0.06 + sd * 2.3))
		var wr: float = am * (0.8 * sin(y * 0.12 + sd * 3.1) + sin(y * 0.07 + sd * 1.7))
		var sp: Array = []                                    # 从外到里每圈在这一行的左右端
		for q in lays:
			var t: float = (y + 1 - c.y) / maxf(0.5, ry - q[1] * 0.85)
			if absf(t) >= 1.0 or rx <= q[1]:
				break
			var h: float = (rx - q[1]) * sqrt(1.0 - t * t)
			var x0: int = roundi(c.x - h - wl)
			var x1: int = roundi(c.x + h + wr)
			if not sp.is_empty():
				x0 = maxi(x0, sp[-1][0])
				x1 = mini(x1, sp[-1][1])
			if x1 <= x0:
				break
			sp.append([x0, x1, q[0]])
		for i in sp.size():
			var a: Array = sp[i]
			if i + 1 < sp.size():
				_calm_row(out, y, a[0], sp[i + 1][0], a[2], tz, te)
				_calm_row(out, y, sp[i + 1][1], a[1], a[2], tz, te)
			else:
				_calm_row(out, y, a[0], a[1], a[2], tz, te)
	return out


func _calm_row(out: Array, y: int, x0: int, x1: int, li: int, tz: Vector2, te: Vector2) -> void:
	while x0 < x1:
		var w: int = mini(x1 - x0, CALM_N)
		var dst := Rect2(Vector2(x0, y) * g.PX, Vector2(w, 2) * g.PX)
		var src := Rect2(posmod(x0, CALM_N), li * CALM_N + posmod(y, CALM_N), w, 2)
		var o: int = 4 if li == 4 else 0
		_quad_pts(out[o], dst)
		_quad_uv(out[o + 1], src, tz)
		if li < 2:
			_quad_pts(out[2], dst)
			_quad_uv(out[3], src, te)
		x0 += w


## 取一滩存着的顶点 [键, 顶点组]；半径或位置变了一格就重算，但一帧只重算一滩（头一回一定算）
func _calm_geo(box: Dictionary, k, pos: Vector2, r: float, sd: float) -> Array:
	var key := Vector3i(roundi(pos.x / g.PX), roundi(pos.y / g.PX), roundi(r / g.PX))
	var q: Array = box.get(k, [])
	if q.is_empty() or (q[0] != key and _cm_f != Engine.get_process_frames()):
		if not q.is_empty():
			_cm_f = Engine.get_process_frames()
		q = [key, _calm_spans(Vector2i(key.x, key.y), key.z, sd)]
		box[k] = q
	return q


func _calm_add(m: Dictionary, a: float, ek: float) -> void:
	var q: Array = _calm_geo(m, "_cq", m.pos, m.r, float(m.get("seed", 0.0)))
	var br: float = 0.5 + 0.5 * sin(g.t * TAU / 6.0 + float(m.get("seed", 0.0)))      # 亮光六秒一个来回
	for k in 3:
		var pts: PackedVector2Array = q[1][k * 2]
		if pts.is_empty() or (k == 1 and not g.optical_on):
			continue
		var cs := PackedColorArray()
		cs.resize(pts.size())
		cs.fill(Color(ek, ek, ek, a) if k != 1 else Color(1, 1, 1, a * (0.35 + 0.3 * br)))
		_cm[k][0].append_array(pts)
		_cm[k][1].append_array(q[1][k * 2 + 1])
		_cm[k][2].append_array(cs)


func _calm_flush() -> void:
	if calm.is_empty() or _cm.is_empty() or (_cm[0][0] as PackedVector2Array).is_empty():
		return
	var b: Array = _cm[2]
	for i in 3:
		b[i].append_array(_cm[0][i])
	_cm_kept = [b, null if (_cm[1][0] as PackedVector2Array).is_empty() else [tex["mire2_web_emit"], _cm[1][0], _cm[1][1], _cm[1][2], true]]
	calm_again()
	_cm_clear()


## 把上一次那两批（膜、发光）原样交出去：隔帧重画时中间那帧只调它（world._draw_mires）
var _cm_kept: Array = []

func calm_again() -> void:
	if _cm_kept.is_empty():
		return
	var b: Array = _cm_kept[0]
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), PackedInt32Array(), b[0], b[2], b[1], PackedInt32Array(), PackedFloat32Array(), tex["mire2_web"].get_rid())
	if _cm_kept[1] != null:
		g.glow_tex_next.append(_cm_kept[1])


## 原样再交的那一帧也照常重算一滩正在长大 / 挪动的（一帧一滩，见 _calm_geo），不然几滩一起长时边缘会慢一倍
func calm_step(vr: Rect2) -> void:
	for m in g.mires:
		var mr: float = float(m.r) * 1.2
		if vr.intersects(Rect2(m.pos - Vector2(mr, mr), Vector2(mr, mr) * 2.0)):
			_calm_geo(m, "_cq", m.pos, m.r, float(m.get("seed", 0.0)))
			if _cm_f == Engine.get_process_frames():
				return


## 灯标清掉一滩（world_fx_draw 的 mire_recoil）：膜从外往里收、同时变淡。lp = 0–1
func calm_recoil(pos: Vector2, r: float, lp: float) -> void:
	if _cm_rc.size() > 12:
		_cm_rc.clear()
	var q: Array = _calm_geo(_cm_rc, pos, pos, r * (1.0 - lp * lp * 0.75), pos.x)[1]
	if lp > 0.97:
		_cm_rc.erase(pos)
	for k in [4, 0]:
		if (q[k] as PackedVector2Array).is_empty():
			continue
		RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), PackedInt32Array(), q[k], PackedColorArray([Color(1, 1, 1, 1.0 - lp)]), q[k + 1], PackedInt32Array(), PackedFloat32Array(), tex["mire2_web"].get_rid())


## 黑潮圈边那条长带：同一张膜按世界格平铺，格子和围边算法照旧（mire_cells），不分帧、不发光
func _calm_band(cells: Array, col: Color) -> void:
	if cells.size() < 3:
		var cw: float = MIRE_CELL * g.PX
		var geo := []
		var q := PackedVector2Array([Vector2.ZERO, Vector2(cw, 0.0), Vector2(cw, cw), Vector2.ZERO, Vector2(cw, cw), Vector2(0.0, cw)])
		for i in 2:
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for c in cells[1 - i]:
				pts.append_array(Transform2D(0.0, Vector2(c.x * cw, c.y * cw)) * q)
				uvs.append_array(_calm_cell_uv(i, posmod(c.x, 8), posmod(c.y, 8), c.z if i == 0 else 0))
			geo.append(pts)
			geo.append(uvs)
		cells.append(geo)
	var ci: RID = g.wcv.get_canvas_item()
	for i in 2:
		var pts: PackedVector2Array = cells[2][i * 2]
		if not pts.is_empty():
			RenderingServer.canvas_item_add_triangle_array(ci, PackedInt32Array(), pts, PackedColorArray([col]), cells[2][i * 2 + 1], PackedInt32Array(), PackedFloat32Array(), (tex["mire2_edge"] if i == 0 else tex["mire2_web"]).get_rid())


## 圈边一格的六个 UV：只有 8×8 个相位（围边再乘 12 片），算过的留着
var _cc_uv := [{}, {}]
func _calm_cell_uv(i: int, px: int, py: int, z: int) -> PackedVector2Array:
	var k: int = (px * 8 + py) * 12 + z
	var uv = _cc_uv[i].get(k)
	if uv == null:
		uv = PackedVector2Array()
		var at: Vector2i = Vector2i(px * 8 + py, z) if i == 0 else Vector2i(px, py)
		_quad_uv(uv, Rect2(Vector2(at) * MIRE_CELL, Vector2(MIRE_CELL, MIRE_CELL)), Vector2.ONE / (tex["mire2_edge"] if i == 0 else tex["mire2_web"]).get_size())
		_cc_uv[i][k] = uv
	return uv


func _mire_disc(m: Dictionary) -> Array:
	var key := Vector3i(int(m.r * 0.25), floori(m.pos.x * 0.125), floori(m.pos.y * 0.125))   # 位置也进键：灯火低时溟痕会挪（docs/147）
	var c = m.get("_mc")
	if c != null and c[0] == key:
		return c[1]
	var cw: float = MIRE_CELL * g.PX
	var r: float = m.r
	var ins := {}
	for cy in range(floori((m.pos.y - r) / cw), floori((m.pos.y + r) / cw) + 1):
		for cx in range(floori((m.pos.x - r) / cw), floori((m.pos.x + r) / cw) + 1):
			if (Vector2(cx + 0.5, cy + 0.5) * cw).distance_to(m.pos) <= r:
				ins[Vector2i(cx, cy)] = true
	var cells := mire_cells(ins)
	m["_mc"] = [key, cells]
	return cells


func draw_mire(m: Dictionary) -> void:
	var a: float = clamp(m.life / 3.0, 0.0, 1.0) if m.get("boss", false) else (1.0 if m.life > 0.0 else 0.0)   # 常驻溟痕不淡出；Boss 溟痕到期前 3 秒淡出
	if m.has("fade"):
		a *= clampf(float(m.fade) / maxf(0.01, float(m.get("fade_len", Bal.v("enemy/mire_fade", 1.5)))), 0.0, 1.0)   # 被挤掉的溟痕慢慢淡出（docs/155）；灯标驱散用 fade_len（扫到前满不透明、到点 0.25 秒碎散）
	var t: float = g.t
	var ek: float = g.world.env_dim   # docs/251 V10（render/crowd_env_dim）：怪群密集时溟痕本体压暗（判定圈不压）；关时恒 1
	if not calm.is_empty():
		_calm_add(m, a, ek)
		return
	if mire_v2:
		draw_mire_cells(_mire_disc(m), int(t * 2.0 + m.seed) % 2, Color(ek, ek, ek, a))
		var rc: Color = Color(0.7, 0.4, 1.2, 0.35 * a) * mire_tint()
		if g.world.fxu:   # 特效统一（docs/451 §1）：和灯标同款的虚线，压成判定用的椭圆（combat.ground_d）；段间空一半，深一点才看得清
			FxU.dash(g.world, m.pos, m.r, Color(rc.r, rc.g, rc.b, rc.a * 1.6), g.world.ground_y())
		else:
			g.world.tb_ring(m.pos, m.r, 1.5, rc, 36)
		return
	var mt: Texture2D = tex.get(mire_cfg().get("tex", "terrain_mire"))
	if mt != null:
		# 溟痕贴图（2 帧脉动）：按判定半径缩放，外圈画判定提示
		var fw := mt.get_width() / 2
		var sz := Vector2(m.r * 2.3, m.r * 2.3)
		g.wcv.draw_texture_rect_region(mt, Rect2(m.pos - sz / 2.0, sz), Rect2(fw * (int(t * 2.0 + m.seed) % 2), 0, fw, mt.get_height()), Color(ek, ek, ek, a) * mire_tint())
		g.world.tb_ring(m.pos, m.r, 1.5, Color(0.7, 0.4, 1.2, 0.35 * a) * mire_tint(), 36)   # 判定圈进 world 的无贴图合批，调用方画完所有溟痕后一次提交（性能 9/30）
		return
	for k in 7:
		var off: Vector2 = Vector2.from_angle(k * 0.9 + m.seed) * m.r * 0.45
		g.wcv.draw_circle(m.pos + off, m.r * (0.55 + 0.1 * sin(t + k)), Color(0.08, 0.03, 0.12, 0.55 * a))
	g.wcv.draw_circle(m.pos, m.r * 0.7, Color(0.12, 0.04, 0.16, 0.6 * a))
	for k in 10:
		var p: Vector2 = m.pos + Vector2.from_angle(k * 2.39 + m.seed) * m.r * (0.3 + 0.07 * k)
		var gl := 0.5 + 0.5 * sin(t * 2.0 + k)
		g.wcv.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(0.5, 0.9, 0.9, 0.6 * gl * a))

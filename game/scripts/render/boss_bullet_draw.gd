## Boss 弹幕东方化第二版（docs/306 §6–§8；用户 11-07：东方感圆弹、pixelfx + Noita 粒子感；骑士不改）。
## 只画面：判定半径 / 速度 / 弹数不动，不读写模拟状态，不用玩法随机数（自带 RandomNumberGenerator），同 seed TRACE 不变。
## 开关 render/danmaku_v2（缺省 1；0 = 旧画法）。
##
## 弹体：运行时用代码逐格生成（tools/danmaku_v2.py 同一套解析形状，2×2 超采样落回美术像素格，5 阶色带 + 交界抖动、暗边、柔光晕、高光），
##   每个 Boss 一张图集贴图（按需生成、每帧限量），弹体一律 draw_texture_rect_region 同一贴图 → 一批画完；包体 0。
##   有方向的弹形（菱晶 / 泪滴 / 炮弹 / 月牙）按 16 向各一格，不旋转贴图；圆形弹两帧脉动（pixelfx 逐格感）。
## 粒子（Noita 式，1 美术像素 = 2×2 世界像素方块，走 world.tb_quad 合批，HDR 色给光学辉光）：
##   沿途掉光、各 Boss 环境粒子（AMB）、发射火星 / 消弹碎屑（重力、落地停住再熄）、弹脚下地面光（tb_circle 椭圆）。
##   粒子上限 PART_CAP（手机网页减半），超了不发新粒子。
## 发射 / 消弹 / 命中瞬间：bullet_fx 的出现 / 消失钩子（set_spawn_hook / set_hook）接管这几个 Boss 的弹，画本模块的逐格闪光帧 + 粒子。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const D = preload("res://scripts/data.gd")
const Spark = preload("res://scripts/render/boss_spark.gd")   # 沿途掉的光粒
const Edge = preload("res://scripts/render/fx_edge.gd")   # 首尾过渡（render/fx_edge）

const PX := 2.0
const LIFT := Vector2(0, -16)     # 弹飞行高度（world._ebp）
const PART_CAP := 700
const DIRS := 16
const GRAV := 320.0

## 用这套画法的 Boss（最后的骑士 12-25 并进来，docs/448 §17；接潮蔑死体没有弹幕）
var TYPES := ["path", "bishop", "archon", "immortal", "iberia", "carmen", "izumik", "ishar", "paranoia", "paranoia2", "knight_boss"]   # 主题 Boss 走 register() 登记（萨米：themes/sami/mech/mech_fx._bb_on）

## 色带：白 → 淡 → 亮 → 主 → 深 + 暗边（tools/danmaku_v2.py STYLE）
var RAMP := {
	"path": [Color8(255, 255, 255), Color8(222, 230, 246), Color8(194, 208, 238), Color8(150, 178, 230), Color8(76, 95, 143), Color8(27, 36, 51)],
	"bishop": [Color8(255, 255, 255), Color8(214, 244, 230), Color8(150, 220, 196), Color8(62, 166, 144), Color8(18, 94, 88), Color8(4, 34, 38)],   # 他自己的墨绿（docs/448 §24）
	"archon": [Color8(255, 250, 178), Color8(250, 222, 34), Color8(206, 158, 12), Color8(138, 80, 168), Color8(82, 40, 112), Color8(18, 10, 32)],   # 亮黄边、紫白头胸
	"immortal": [Color8(214, 232, 255), Color8(118, 166, 252), Color8(88, 132, 236), Color8(58, 100, 214), Color8(32, 52, 136), Color8(10, 10, 30)],   # 蓝边
	"iberia": [Color8(255, 246, 214), Color8(255, 214, 140), Color8(250, 160, 80), Color8(226, 110, 48), Color8(168, 58, 24), Color8(64, 18, 8)],
	"carmen": [Color8(255, 255, 250), Color8(255, 250, 232), Color8(250, 236, 200), Color8(232, 208, 158), Color8(190, 152, 96), Color8(87, 62, 30)],
	"izumik": [Color8(255, 255, 255), Color8(222, 242, 255), Color8(172, 220, 255), Color8(112, 178, 250), Color8(52, 104, 200), Color8(14, 32, 78)],
	"ishar": [Color8(255, 255, 255), Color8(199, 251, 227), Color8(140, 246, 197), Color8(64, 240, 160), Color8(8, 148, 94), Color8(4, 52, 33)],
	"knight_boss": [Color8(255, 255, 255), Color8(222, 240, 250), Color8(166, 212, 232), Color8(98, 160, 196), Color8(40, 86, 122), Color8(10, 30, 48)],   # 冻住的海水
	"mob": MOB_RAMP,
	"paranoia": [Color8(255, 255, 255), Color8(212, 186, 255), Color8(156, 100, 255), Color8(114, 54, 230), Color8(66, 26, 146), Color8(32, 12, 58)],   # 12-25 压深一档：场地的灯一照原来那套就发白，看不出是紫的（用户 10-27「换成紫色泡泡」「颜色明显一点」）
	"paranoia2": [Color8(255, 255, 255), Color8(206, 248, 255), Color8(130, 230, 246), Color8(56, 188, 222), Color8(14, 104, 142), Color8(4, 40, 60)],   # 偏执泡影二阶段（用户 10-28「换主色和弹体」）：海水的青蓝
}
## [小弹弹形, 中大弹弹形]
var SHAPE := {"path": ["diamond", "diamond"], "bishop": ["orb", "orb"], "archon": ["orb", "orb"], "immortal": ["orb", "crescent"], "iberia": ["shell", "shell"],
	"carmen": ["shell", "shell"], "izumik": ["orb", "orb"], "ishar": ["orb", "drop"], "paranoia": ["bubble", "bubble"], "paranoia2": ["drop", "drop"], "knight_boss": ["splint", "lump"], "mob": ["bead", "bead"]}
## 弹形换成它自己的材料（docs/453 §3.1，用户 12-25「照这套铺开」）：上面按大小挑出来的圆珠 / 米粒 / 炮弹，再按这张表换掉。
## 克雷松 = 花瓣；哈兰 = 火炭；路加 = 时砂；伊祖米克见 IZU；伊莎玛拉的小弹 = 水珠；接潮三只（docs/448 §24）：主教 = 白珊瑚碎枝，蔑死体 = 尾扇甩出来的水珠，斥亡体 = 爪子甩出来的水刃；圣徒两位 = 带铜带的炮弹；歪曲施法者 = 黑针。旋钮 render/bullet_mat（0 = 换之前的弹形）
const MAT := {"cresson": {"orb": "petal", "drop": "petal"}, "khan": {"orb": "cinder", "drop": "cinder"}, "lion": {"orb": "sand"}, 
	"ishar": {"orb": "bead"}, "bishop": {"orb": "coral"}, "archon": {"orb": "husk", "crescent": "husk"}, "immortal": {"crescent": "talon"}, "iberia": {"shell": "slug"}, "carmen": {"shell": "slug"}, "path": {"diamond": "maw"}, "caster": {"drop": "needle"}}
## 普通怪、精英的弹（旋钮 render/mob_bullet；0 = 旧画法 render/world_ebullet_draw）：同一套弹体，全部共用一张图集。颜色仍是杂兵弹的海嗣蓝（docs/432），
## 分得出谁打的靠弹形：酸 = 一坨酸沫，神经弹 = 带倒刺的长针，漂移体 = 滚着的墨团，子代的新星 = 孢子，其余按 mob_shapes 登记，没登记的是水珠
## 伊祖米克（docs/448 §20）：三幕三种弹形、同一套群青（用户 10-28）。一幕珍珠（伞盖上的珠光），二幕弯刺（她头上那三根黑刺），三幕鱼卵（膜里裹着一条幼嗣）
const IZU := {"nerve": "barb", "nova": "roe"}
const MOB := {"acid": "glob", "nerve": "nerve", "nova": "spore"}
const MOB_SRC := {"skimmer": "ink"}   # 按怪认的（原来自带贴图的也归这里画）
const MOB_RAMP := [Color8(255, 255, 255), Color8(168, 236, 255), Color8(51, 206, 255), Color8(10, 134, 184), Color8(6, 66, 94), Color8(4, 43, 56)]
var _mob_t := "mob"      # 这一局的小怪弹用哪张图集（萨米雪地要加粗暗边，另登记一张 mob_s）
var _mob_sh := {}        # 小怪类型 → 弹形（主题登记）
var _mob_on := true
var _mat_on := true
## 圆弹（用户 12-26「大部分人对弹幕的认知都是圆形的」「按这个方向改」，docs/453 §3.2）：成片打的弹一律画成圆珠、白芯正对判定，材料只留在身上的纹路、颜色和碎开的样子。
## 旋钮 render/bullet_round，缺省 1；0 = 换之前的不规则弹形（没有预先烘好，会当场现算）。[小弹中弹, 大弹]：大弹一次没几颗，可以留一点形状
const ROUND := {"bishop": ["coral_o", "coral_h"], "archon": ["husk_o", "husk_h"], "immortal": ["talon_o", "talon_h"], "path": ["maw_o", "maw_o"]}
const ROUND_SH := {"twig": ["twig_o", 6.0 / 7.0], "flake": ["flake_o", 0.85]}   # 脚本用 bshape 指定的：[换成谁, 半径乘多少]
var _round := true
const _WHITE := {"coral_o": true, "coral_h": true, "husk_o": true, "husk_h": true, "talon_o": true, "talon_h": true, "maw_o": true, "twig_o": true, "flake_o": true, "sand_o": true}   # 自带白芯（sand_o = 路加的时砂，只在 boss/twin_canon 开着时用）：光学层别再往上盖彩色的点


## 主题登记小怪弹：用哪张图集（已经 register 过的）、哪种怪打哪种弹形
func mob_shapes(t: String, shapes: Dictionary) -> void:
	_mob_t = t
	_mob_sh = shapes


## 这颗弹用哪张图集：Boss 和单独登记过的小怪按类型，其余小怪共用一张
func _ty(b: Dictionary) -> String:
	if b.has("bty"):   # 同一只 Boss 换了形态换一张图集（偏执泡影二阶段）
		return b.bty
	var t: String = str(b.get("src_type", ""))
	return t if b.get("boss", false) or _any_src.has(t) else _mob_t


## 环境粒子：[种类, 每颗弹每帧发射率, 寿命下限, 寿命上限]
var AMB := {"path": ["glint", 0.08, 0.15, 0.35], "bishop": ["foam", 0.16, 0.3, 0.6], "archon": ["drip", 0.12, 0.3, 0.6], "immortal": ["drip", 0.1, 0.3, 0.6], "iberia": ["ember", 0.7, 0.4, 0.9],
	"carmen": ["glint", 0.25, 0.2, 0.45], "izumik": ["biolum", 0.2, 0.6, 1.2], "ishar": ["drip", 0.25, 0.5, 0.9], "paranoia": ["bubble", 0.1, 0.5, 1.0], "paranoia2": ["drip", 0.2, 0.5, 0.9], "knight_boss": ["glint", 0.08, 0.15, 0.35], "mob": ["drip", 0.0, 0.5, 0.9]}
const DRAG := {"trail": 2.5, "foam": 4.0, "mote": 1.5, "glint": 6.0, "biolum": 0.6, "ember": 1.2, "bubble": 0.8, "drip": 0.3, "spark": 1.6, "debris": 1.2}
const BAYER := [[0.0, 0.5], [0.75, 0.25]]

var g
var rng := RandomNumberGenerator.new()
var _atlas := {}      # type -> {img: Image, tex: ImageTexture, x, y, row_h, cells: {key: Rect2}, dirty}
var _queue := []      # 待生成 [type, key]
var made := {}        # 现算过的格（烘好的图集齐全时应当一直是空的，bullet_size_test 看它）
var _load_q := []     # 开局分帧读进来的图集，一帧一张
var _gone := [[], []] # 刚换掉的图集贴图 [这一帧, 上一帧]：同一帧前面已经拿它画过影子，当场放掉那几笔会变成白方块
# 两张画布各自上一次提交的图集，在该画布进入下一次绘制回调时清空。
var world_atlases := {}
var top_atlases := {}
var _next_atlas_sweep := 0.0
var spk = null        # 掉光粒子（render/boss_spark.gd，docs/50 §54.29）；render/bb_spark = 0 时为 null，用下面的 parts
var _spk_read := false
var parts := []       # [pos(地面) Vector2, z, vel Vector2, vz, age, life, kind(int), ph, type]
var flashes := []     # [type, kind, pos(屏上，已含高度), frame 计时]
var shards := []      # 碎开的弹 [type, 弹形, 半径, pos(地面), vel, age, 种子, 朝向]
var ghosts := []      # 消失余影（12-01 用户：弹别瞬间没掉）[type, 弹体格键, 芯格键（-1 无）, pos(地面), vel, age, dur, 缩放终值]；纯画面，判定早已随弹删掉
const GROW_T := 0.12  # 出现：从出手点 0.12 秒展开（0.35 → 1.12 → 1）
const GHOST_CAP := 160
const SHARD_CAP := 90
const SHARD_T := 0.36   # 碎开到最后一块没掉
var _last_t := -1.0
var _dt := 0.0
var _hooked := false
var _flash_n := 0
var _on := true
var _hrn := false      # shot_pool 的判定半径旋钮这一帧读过了，用 hit_rn
var _true_r := false   # render/bullet_true_r：弹体画出来不小于判定（见 _cover）
var _mobile := false
const KINDS := ["trail", "foam", "mote", "glint", "biolum", "ember", "bubble", "drip", "spark", "debris"]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and spk != null:
		spk.close()   # 换局、退出：派出去算的光粒先等做完


func _init(game) -> void:
	g = game
	rng.seed = 20261107


func on() -> bool:
	return _on


## 主题登记（docs/spec/bullets.md §1：萨米也用这一套弹，按各 Boss 专属色）：src_type → 色带 6 色（白 → 淡 → 亮 → 主 → 深 + 暗边）、
## [小弹弹形, 中大弹弹形]、环境粒子 [种类, 发射率, 寿命下限, 上限]。只登记一次；登记后下一帧重挂出现 / 消失钩子
var _hold_own := {}   # 显形期也由本模块画的类型（萨米利刃：显形期不走 mid_card 的方块点环，12-01 协调人）


var _heavy_r := {}   # 重弹（mc tier 3，判定 r12）单独一档美术半径；水月未登记 = 和大弹同档（原样）


var _any_src := {}   # 非 Boss 也归本模块画的类型（萨米施法者小怪弹，12-03）
var _bold := {}   # 12-03 萨米：雪地上对比弱 → 暗边 2 格、芯亮一档、外圈浅色光晕（水月不登记 = 原样）
var _extra := {"paranoia2": [["bubble", 9.0]], "knight_boss": [["splint", 7.0], ["icicle", 6.5], ["snow", 4.5], ["lump", 12.0]], "ishar": [["star", 5.0], ["star", 6.0], ["star", 9.0], ["star", 10.0], ["scale", 5.0]]}   # 12-22 萨米第三步补充 B23：脚本用 bshape 指定、_kind 按 r 推不出来的弹形 [[弹形, 半径], …]，warm 时一起预排


## 12-22 萨米第三步补充 B23：登记脚本会用到的 bshape 弹形（register 之后调）。不登记的话第一次出现时在绘制当帧同步建格
## （菱形 16 方向，每格 1–3 毫秒：开场头几条寒链、第一次部族应和各卡一帧）
func add_shapes(t: String, shapes: Array) -> void:
	_extra[t] = shapes
	_warmed.erase(t)   # 已经 warm 过（先出场后登记，少见）就再排一次；已建好的格 _pump 会跳过


func register(t: String, ramp: Array, shape: Array, amb: Array, hold_own := false, heavy_r := 0.0, any_src := false, bold := false) -> void:
	if RAMP.has(t):
		return
	if any_src:
		_any_src[t] = true
	if bold:
		_bold[t] = true
	RAMP[t] = ramp
	SHAPE[t] = shape
	AMB[t] = amb
	TYPES.append(t)
	if hold_own:
		_hold_own[t] = true
	if heavy_r > 0.0:
		_heavy_r[t] = heavy_r
	_hooked = false


## 每帧一次（world.draw_world 开头，bullet_fx.frame 之前）：推进时钟、注册钩子
func frame(bulfx) -> void:
	_gone = [[], _gone[0]]
	_on = Bal.v("render/danmaku_v2", 1.0) > 0.0
	_true_r = Bal.vi("render/bullet_true_r", 0) > 0
	_hrn = _true_r and g.shots != null and g.shots.has_method("hr_read")
	if _hrn:
		g.shots.hr_read()   # 判定半径的旋钮一帧读一次（docs/50 §54.4）
	_mat_on = Bal.v("render/bullet_mat", 1.0) > 0.0
	_round = Bal.v("render/bullet_round", 1.0) > 0.0
	if Bal.v("boss/path_canon", 1.0) > 0.0:
		_hold_own["path"] = true   # 塑路者：分形的头从地里裂口往外钻（themes/deep_sea/mech/path_canon.gd），不走点环
	if Bal.v("boss/tide_canon", 1.0) > 0.0:   # 接潮三只：弹就在浪头、爪子边上长出来，不走点环（docs/448 §24）
		for t2 in ["bishop", "archon", "immortal"]:
			_hold_own[t2] = true
	_mob_on = Bal.v("render/mob_bullet", 1.0) > 0.0
	if g.has_meta("danmaku_ab"):   # --danmakuab=N（仅测试，autotest 写 meta）：每 N 帧轮换新 / 旧画法，同局量帧时
		var nab: int = int(g.get_meta("danmaku_ab"))
		_on = (int(g.at_frames) / nab) % 2 == 0
	if not _hooked and bulfx != null:
		_hooked = true
		_load_q = TYPES.filter(func(x): return baked().has(x) and (D.ENEMIES.has(x) or x == _mob_t or x == "paranoia2" and D.ENEMIES.has("paranoia")))
		for t in TYPES:
			bulfx.set_spawn_hook(t, func(b, p): return _on_spawn(b, p))
			bulfx.set_hook(t, func(b, reason, p): return _on_die(b, reason, p))
		for t in D.ENEMIES:
			if not RAMP.has(t) and not (D.ENEMIES[t].get("boss", false) or str(D.ENEMIES[t].get("role", "")) == "boss"):   # Boss 没登记色带的走旧的通用出现 / 消失
				bulfx.set_spawn_hook(t, func(b, p): return _on_spawn(b, p))
				bulfx.set_hook(t, func(b, reason, p): return _on_die(b, reason, p))
	_mobile = g.mobile_cap()
	if not _spk_read:
		_spk_read = true
		if Bal.vi("render/bb_spark", 1) > 0:
			spk = Spark.new(self)
	var t: float = float(g.t)
	_dt = clampf(t - _last_t, 0.0, 0.1) if _last_t >= 0.0 else 0.0
	_last_t = t
	_flash_n = 0
	if not shards.is_empty():
		for q in shards:
			q[5] = float(q[5]) + _dt
		shards = shards.filter(func(q): return float(q[5]) < SHARD_T)
	if not ghosts.is_empty():
		var gk := 0
		for gh in ghosts:
			gh[5] = float(gh[5]) + _dt
			if float(gh[5]) < float(gh[6]):
				gh[3] = (gh[3] as Vector2) + (gh[4] as Vector2) * _dt
				gh[4] = (gh[4] as Vector2) * maxf(0.0, 1.0 - 8.0 * _dt)
				ghosts[gk] = gh
				gk += 1
		ghosts.resize(gk)
	if _on:
		if _mob_on:
			warm(_mob_t)
		if not _load_q.is_empty():
			var lt: String = _load_q.pop_back()
			if not _mobile and not _atlas.has(lt):   # 手机上闲着的图集会放掉，等 Boss 出场再读
				_atlas[lt] = _new_atlas(lt)
		for e in g.bosses:
			if not e.dead:
				warm(str(e.type))
				if e.type == "paranoia":
					warm("paranoia2")
		_pump(1 if _mobile else 3)
	if _mobile and not _atlas.is_empty() and t >= _next_atlas_sweep:
		_next_atlas_sweep = t + 5.0
		_release_idle_atlases()


func _release_idle_atlases() -> void:
	var keep := world_atlases.duplicate()
	keep.merge(top_atlases)
	keep[_mob_t] = true
	for boss in g.bosses:
		if not boss.dead:
			keep[boss.type] = true
			if boss.type == "paranoia":
				keep["paranoia2"] = true
	for b in g.ebullets:
		if b.life > 0.0:
			keep[b.get("bty", b.get("src_type", ""))] = true   # 包括屏外、隐藏和仍在预警期的遗弹
	for job in _queue:
		keep[job[0]] = true
	for t in _atlas.keys():
		if not keep.has(t) and not g.spawner.is_final_boss_type(t):
			_atlas.erase(t)
			_warmed.erase(t)


## 这颗弹归本模块画吗（world 各遍据此跳过旧画法）
func mine(b: Dictionary) -> bool:
	if not _on or b.get("own_draw", false) or b.get("hidden", false):
		return false
	if not b.get("boss", false) and not _any_src.has(str(b.get("src_type", ""))):
		return _mob_mine(b)
	if not RAMP.has(str(b.get("src_type", ""))):
		return false
	if b.get("mc", false) and float(b.get("hold", 0.0)) > 0.0 and float(b.get("age", 0.0)) < float(b.get("hold", 0.0)) and not _hold_own.has(str(b.get("src_type", ""))):
		return false   # 中期 Boss 显形期（点环收缩 = 预警）仍走 mid_card_draw
	return true


## 自己有材料的弹形：光学层不再往弹心补一个亮方点（黑针、黑雪的黑身子会被戳个洞）
func own_core(b: Dictionary) -> bool:
	var kr = b.get("_bv2k")
	return kr != null and (_NO_CORE.has(kr[0]) or _WHITE.has(kr[0]))


## 小怪弹归不归这里画：自己带贴图的（漂移体的侵蚀弹）、别的模块接手的不管
func _mob_mine(b: Dictionary) -> bool:
	if not _mob_on or b.get("sfx_own", false) or b.get("mc", false) or b.get("ghost", false) or str(b.get("kind", "")) == "boss_blade":
		return false
	var tn: String = str(b.get("tex", ""))
	return tn == "" or MOB_SRC.has(str(b.get("src_type", ""))) or g.tex.get(tn) == null


## 弹体不小于判定（render/bullet_true_r，docs/452 §1，12-23）：下面 _kind_base 的大档不管判定多大都封在 R 7.5 / 9，判定半径 24 的重弹只画 17 —— 没碰到画面就掉血
## （伊祖米克、伊莎玛拉的重弹，docs/418 本来写的就是「可见约 24」）。开着时：画出来的半宽盖不住判定才往上抬，盖得住的一格不动；圆弹的重弹（判定 ≥ 23）统一一档 R 12。
## 画出来的半宽（世界像素，含描边）= 2 × 整格半径 + 3；菱形是半径 × 0.62。月牙 / 刃片 / 剑气按弧长读，不套这条
const _COVER := {"orb": 1.0, "bubble": 1.0, "bubble_ring": 1.0, "shell": 1.0, "drop": 1.0, "diamond": 0.62, "icicle": 0.67, "splint": 0.6, "snow": 0.94, "flake": 0.9, "thorn": 0.5, "lump": 0.88, "twig": 0.4, "lava": 0.94,
	"petal": 0.8, "needle": 0.6, "umbra": 0.9, "cinder": 1.0, "sand": 0.8, "sand_o": 1.0, "spore": 0.76, "bead": 0.9, "glob": 0.8, "nerve": 0.5, "slug": 0.74, "ink": 0.72, "scale": 0.78, "star": 0.72, "pearl": 1.0, "roe": 1.0, "barb": 0.64, "maw": 0.7, "coral": 0.72, "husk": 0.82, "talon": 0.74,
	"coral_o": 1.0, "husk_o": 1.0, "talon_o": 1.0, "maw_o": 1.0, "twig_o": 1.0, "flake_o": 1.0, "coral_h": 0.92, "husk_h": 0.82, "talon_h": 0.86}
const HEAVY_R := 12.0
const _MIN_R := {"diamond": 4.5, "thorn": 5.5, "icicle": 4.5, "splint": 5.0, "needle": 5.0, "barb": 5.5, "maw": 5.0, "coral": 5.0, "husk": 4.0, "talon": 5.0, "twig": 7.0, "star": 4.0, "scale": 4.0, "petal": 4.0, "star4": 5.0, "slug": 4.0}   # 再小就看不出是什么了（美术像素；没列的 3.5）
## 跟判定同一个倍率收小（shot_pool.size_k，docs/448 §22）
static func _sized(kr: Array, k: float) -> Array:
	return kr if k >= 1.0 else [kr[0], maxf(minf(float(kr[1]), float(_MIN_R.get(kr[0], 3.5))), roundf(float(kr[1]) * k * 2.0) * 0.5)]


## 一圈一样大的小圆弹像一串珠子：三颗里有一颗画大一号（只大画面，判定不变；看编号，出生就定）
const _MIXED := {"bubble": true, "roe": true, "pearl": true, "snow": true, "lump": true, "bead": true}
func _kind(t: String, b: Dictionary) -> Array:
	var kr: Array = _kind_fit(t, b)
	if float(kr[1]) <= 4.0 and _MIXED.has(kr[0]) and b.get("boss", false) and absi(hash(int(b.get("_bid", 1)) * 11 + 5)) % 3 == 0:
		return [kr[0], float(kr[1]) + 1.0]
	return kr


func _kind_fit(t: String, b: Dictionary) -> Array:
	var sk: float = g.shots.size_k(b)
	var kr: Array = _sized(_kind_base(t, b), sk)
	if not _true_r or not _COVER.has(kr[0]):
		return kr
	var hit: float = g.shots.hit_rn(b) if _hrn else g.shots.hit_r(b)
	if t == "izumik" and not b.has("izu_rk"):
		hit += float(b.r) * (Bal.v("boss/izumik_r_k", 1.0) - 1.0) * sk   # 他的弹出膛后第一步才乘 izumik_r_k（bosses/izumik.gd _bullet_step），这里先按乘过的算：弹形只挑一次
	var k: float = _COVER[kr[0]]
	var need: float = ceilf((hit - 3.0) * 0.5 - (0.01 if sk >= 1.0 else 0.06))   # 收小以后判定不再是整数，差 0.1 像素不值得抬一档
	if floorf(float(kr[1]) * k + 0.01) >= need:
		return kr
	if need >= 10.0 * sk and kr[0] != "drop" and (sk >= 1.0 or k >= 0.9):
		need = maxf(need, roundf(HEAVY_R * sk))
	return [kr[0], ceilf(need / k - 0.01)]


## ---- 弹形映射（tools/danmaku_v2.py kind_for）：返回 [弹形, 半径（美术像素）]
func _kind_base(t: String, b: Dictionary) -> Array:
	if t == _mob_t and not b.get("boss", false):
		var st: String = str(b.get("src_type", ""))
		return [MOB_SRC.get(st, MOB.get(str(b.get("kind", "orb")), _mob_sh.get(st, "bead"))), (4.5 if float(b.get("r", 5.0)) <= 6.0 else 6.0) * float(b.get("vis_k", 1.0))]
	var kr: Array = _kind_raw(t, b)
	if _mat_on and MAT.has(t):
		kr[0] = MAT[t].get(kr[0], kr[0])
	if t == "izumik" and kr[0] == "orb":
		kr[0] = IZU.get(str(b.get("kind", "")), "pearl")
	return kr


## 脚本指定的弹形换成圆的（ROUND_SH）
func _rounded(kr: Array) -> Array:
	return [ROUND_SH[kr[0]][0], float(kr[1]) * float(ROUND_SH[kr[0]][1])] if _round and ROUND_SH.has(kr[0]) else kr


func _kind_raw(t: String, b: Dictionary) -> Array:
	var r: float = float(b.get("r", 6.0))
	if _true_r and t == "izumik" and b.has("izu_rk"):
		r /= maxf(0.01, Bal.v("boss/izumik_r_k", 1.0))   # 按放大前的半径分档（和现在同一档），盖不住判定的再由 _kind 抬
	if b.has("bshape"):
		return _rounded([str(b.bshape), float(b.get("bR", 6.0))])   # 12-16 萨米意志：同一 Boss 按元素分弹形（冰锥 = 菱形长弹，雪 = 圆珠）
	var sh: Array = SHAPE[t]
	if b.get("mc", false):
		if int(b.get("tier", 0)) >= 3 and _heavy_r.has(t):
			return [sh[1], float(_heavy_r[t])]
		r = [6.0, 7.0, 11.0][clampi(int(b.get("tier", 0)), 0, 2)]
	if _round and ROUND.has(t):
		return [ROUND[t][1 if r >= 10.0 else 0], 4.5 if r <= 6.0 else (6.0 if r < 10.0 else 9.0)]
	if t == "immortal" or str(b.get("kind", "")) == "boss_blade":
		return ["crescent", 9.0 * maxf(0.75, r / 12.0)]
	if r <= 6.0 or b.get("sfx_small", false):   # sfx_small = 萨米结局压力层（成片铺的小弹）：一律小档
		return [sh[0], 5.0 if sh[0] == "diamond" else 4.5]
	var big := Vector2(6.0, 9.0)
	if sh[1] == "drop":
		big = Vector2(5.0, 7.0)
	elif sh[1] == "shell":
		big = Vector2(6.5, 9.0)
	if t == "izumik":
		big = Vector2(6.5, 7.5)
	return [sh[1], big.x if r < 10.0 else big.y]


## 白芯不再最后统一补一遍的弹形：冰凌、雪团整个身子都是白的，再补一遍会盖掉旁边那颗的黑边，几颗叠着就糊成一块
const _NO_CORE := {"shell": true, "crescent": true, "icicle": true, "splint": true, "snow": true, "flake": true, "thorn": true, "lump": true, "twig": true, "lava": true,
	"petal": true, "needle": true, "umbra": true, "cinder": true, "sand": true, "spore": true, "glob": true, "nerve": true, "slug": true, "bubble": true, "bubble_ring": true, "ink": true, "splash": true, "pop": true, "foot": true, "scale": true, "star": true, "pearl": true, "roe": true, "barb": true, "maw": true, "coral": true, "husk": true, "talon": true}
const _TOSS := {"lump": true, "snow": true}
## 不是弹，是弹没了那一下的帧：[几帧, 一帧几秒]
const _FRAMES := {"splash": [4, 0.07], "pop": [3, 0.05]}
## 实心东西的弹：没了的时候碎成三小块、掉地、一块块没掉，不是缩小变淡（docs/453）
const _BREAK := {"snow": true, "lump": true, "splint": true, "icicle": true, "flake": true, "thorn": true, "twig": true, "needle": true, "sand": true, "spore": true,
	"cinder": true, "lava": true, "petal": true, "slug": true, "crescent": true, "nerve": true, "scale": true, "star": true, "barb": true, "maw": true, "coral": true, "coral_o": true, "coral_h": true, "maw_o": true, "twig_o": true, "flake_o": true, "sand_o": true}
const _INTO := {"slug": "cinder", "coral_o": "coral", "coral_h": "coral", "maw_o": "maw", "twig_o": "twig", "flake_o": "flake", "sand_o": "sand"}     # 碎成别的样子：实弹撞碎是几粒烫的弹渣，不是三颗小子弹
const _HOT := {"cinder": true, "lava": true}     # 烧着的：碎了就一路冷下去，发黑
## 水做的弹：没了就溅开；泡：破掉（都是 _FRAMES 里那几帧，一颗一次贴图）
const _WET := {"pearl": "splash", "roe": "splash", "drop": "splash", "bead": "splash", "glob": "splash", "ink": "splash", "bubble": "pop", "bubble_ring": "pop", "husk": "splash", "talon": "splash", "husk_o": "splash", "husk_h": "splash", "talon_o": "splash", "talon_h": "splash"}
## 飞着时两格交替的弹形（一秒几格）：花瓣翻面、水珠晃、酸沫一鼓一缩、神经刺上一粒光往前走
const _PH2 := {"petal": 5.0, "bead": 6.0, "glob": 6.0, "nerve": 6.0, "star": 4.0, "pearl": 4.0}
## 边飞边滚、一圈 8 格的弹形
const _ROLL := {"snow": true, "lump": true, "lava": true, "umbra": true, "cinder": true, "sand": true, "spore": true, "ink": true, "roe": true, "sand_o": true}


## 边飞边滚：往右飞顺着滚，往左飞倒着滚。熔岩滴一圈 8 格；雪团、冻土块是两种块头各滚 4 格（docs/453）——
## 一圈里哪颗是哪种、滚多快都看编号，整圈甩出去也不会齐刷刷像一朵花
func _roll(sh: String, vel: Vector2, bid: int) -> int:
	var way: int = 1 if vel.x >= 0.0 else -1
	if sh == "lava" or sh == "umbra":
		return posmod(int(g.t * 12.0) * way + bid * 3, 8)
	var h: int = absi(hash(bid * 7 + 3))
	return (h % 2) * 4 + posmod(int(g.t * (4.0 + float(h / 2 % 5))) * way + h / 16, 4)


## 这颗弹此刻是第几格。返回 -1 = 圆弹的脉动（两帧交替大 0.4）
func _phase(sh: String, b: Dictionary) -> int:
	var bid: int = int(b.get("_bid", 0))
	if sh == "crescent":
		return int(g.t * 6.0 + bid) % 3
	if _PH2.has(sh):
		return (int(g.t * float(_PH2[sh])) + bid) % 2
	if _directional(sh):
		return 0
	if _ROLL.has(sh):
		return _roll(sh, b.get("vel", Vector2.ZERO), bid)
	if sh == "flake":
		return (int(g.t * 3.0) + bid) % 2
	return -1 if (int(g.t * 10.0) + bid) % 4 < 2 else 0


## 一种弹形一共几格（预先生成用）
static func _phases(sh: String) -> int:
	if sh == "crescent":
		return 3
	if _FRAMES.has(sh):
		return int(_FRAMES[sh][0])
	return 8 if _ROLL.has(sh) else (2 if sh == "flake" or _PH2.has(sh) else 1)


## 土块、雪团刚崩出来是抛起来的：头 0.45 秒里弹两下落到平常的高度，高矮看编号。只抬画面，影子和判定一直在原处
func _toss(b: Dictionary, sh: String) -> Vector2:
	var u: float = float(g.t) - float(b.get("_bv2t", -9.0)) - float(b.get("hold", 0.0))
	if u >= 0.45 or u < 0.0 or not (sh == "lump" or sh == "snow"):
		return LIFT
	var hh: float = float(absi(hash(int(b.get("_bid", 0)) * 13 + 1)) % 100) / 100.0
	hh = (8.0 + 26.0 * hh) if sh == "lump" else (4.0 + 10.0 * hh)
	var k: float = 4.0 * (u / 0.3) * (1.0 - u / 0.3) if u < 0.3 else 1.4 * ((u - 0.3) / 0.15) * (1.0 - (u - 0.3) / 0.15)
	return LIFT + Vector2(0, -roundf(hh * k / PX) * PX)


const _DIRECTIONAL := {"diamond": true, "drop": true, "shell": true, "crescent": true, "edge": true, "qi": true, "icicle": true, "splint": true, "thorn": true, "twig": true, "petal": true, "needle": true, "glob": true, "nerve": true, "slug": true, "scale": true, "barb": true, "maw": true, "coral": true, "husk": true, "talon": true, "husk_h": true, "talon_h": true}
static func _directional(sh: String) -> bool:
	return _DIRECTIONAL.has(sh)


## 雪团由哪几坨捏成 [横, 竖, 多大]（÷ R）
const _CLUMP_A := [Vector3(0.05, 0.08, 0.76), Vector3(0.5, -0.36, 0.42), Vector3(-0.56, 0.3, 0.44), Vector3(-0.3, -0.52, 0.42)]
## 神经刺的倒刺：[根在哪（沿飞行方向）, 往哪边长多高, 往后掠多长]（÷ R）
const _BARB := [Vector3(0.36, -0.66, 0.66), Vector3(-0.12, 0.66, 0.66), Vector3(-0.72, -0.5, 0.5)]
## 墨弹的墨角：[朝哪边（弧度）, 伸出去多长（÷ R）, 半宽（弧度）]，两种样子
const _INK_A := [Vector3(0.25, 0.5, 0.42), Vector3(1.2, 0.26, 0.4), Vector3(2.5, 0.44, 0.42), Vector3(3.7, 0.24, 0.36), Vector3(4.75, 0.5, 0.42)]
const _INK_B := [Vector3(0.8, 0.46, 0.42), Vector3(2.05, 0.28, 0.4), Vector3(3.3, 0.5, 0.42), Vector3(4.95, 0.36, 0.4)]
## 时砂是哪几粒：[横, 竖, 多大]（÷ R）
const _SAND_A := [Vector3(-0.14, 0.12, 0.6), Vector3(0.5, -0.38, 0.4), Vector3(0.5, 0.52, 0.28)]
const _SAND_G := [Vector3(-0.62, -0.3, 0.4), Vector3(0.66, 0.2, 0.34), Vector3(-0.05, 0.76, 0.26)]   # 圆珠身上嵌的亮砂
const _SAND_B := [Vector3(0.12, -0.16, 0.56), Vector3(-0.52, 0.34, 0.42), Vector3(0.46, 0.5, 0.3)]
const _CLUMP_B := [Vector3(-0.2, 0.0, 0.7), Vector3(0.44, 0.16, 0.58), Vector3(-0.42, -0.5, 0.36), Vector3(0.1, 0.62, 0.36)]


## 星泪的八道芒：[朝哪边（弧度）, 多长（÷ R）]，角度不匀、长短差一倍；第二格转过去一点，长的变短、短的变长，一闪一闪
const _RAYS := [[Vector2(-1.57, 1.62), Vector2(-0.72, 1.1), Vector2(0.06, 1.5), Vector2(0.88, 1.04), Vector2(1.6, 1.56), Vector2(2.38, 1.12), Vector2(3.1, 1.6), Vector2(3.96, 1.02)],
	[Vector2(-1.44, 1.34), Vector2(-0.6, 1.3), Vector2(0.2, 1.28), Vector2(0.98, 1.22), Vector2(1.72, 1.3), Vector2(2.5, 1.32), Vector2(3.24, 1.36), Vector2(4.06, 1.2)]]


## 珊瑚碎枝是哪几段：[从, 到, 粗, 细]（÷ R，朝前飞）；小的那种少长两根，不然糊成一团
const _CORAL := [[Vector2(-0.95, 0.2), Vector2(-0.2, 0.0), 0.27, 0.23], [Vector2(-0.2, 0.0), Vector2(0.6, 0.1), 0.23, 0.19], [Vector2(0.6, 0.1), Vector2(1.4, -0.16), 0.18, 0.15], [Vector2(0.55, 0.1), Vector2(1.0, 0.56), 0.15, 0.14],
	[Vector2(-0.55, 0.06), Vector2(0.02, -0.66), 0.17, 0.14], [Vector2(0.02, -0.66), Vector2(0.62, -0.8), 0.13, 0.15], [Vector2(-0.12, 0.06), Vector2(0.3, 0.78), 0.16, 0.14]]
const _CORAL_S := [[Vector2(-0.95, 0.2), Vector2(-0.2, 0.0), 0.25, 0.22], [Vector2(-0.2, 0.0), Vector2(1.4, -0.1), 0.2, 0.15], [Vector2(0.1, 0.0), Vector2(0.75, 0.72), 0.15, 0.15], [Vector2(-0.5, 0.05), Vector2(0.1, -0.78), 0.16, 0.14]]


## 一格一个固定的深浅（0–1）：土块、雪团表面的粗粒和边上掉的渣
static func _grit(q: Vector2, k: int) -> float:
	return float(absi(hash(Vector3i(roundi(q.x), roundi(q.y), k))) % 1000) / 1000.0


## 一根往尖里收的角：离它多远（负 = 在里头）
static func _horn(q: Vector2, a: Vector2, b: Vector2, r0: float, r1: float) -> float:
	var h := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	return q.distance_to(a.lerp(b, h)) - lerpf(r0, r1, h)


## ---- 形状（解析 SDF，与 tools/danmaku_v2.py 一致）：返回 [sdf, e, spec, alpha]
static func _shape(sh: String, u: float, v: float, R: float, x: float, y: float, ph: int) -> Array:
	match sh:
		"orb":
			var r := sqrt(u * u + v * v)
			var e := 1.0 - pow(minf(1.0, r / maxf(1.0, R - 1.0)), 1.5)
			var sp := 1.0 if R >= 5.0 and Vector2(x + R * 0.36, y + R * 0.36).length() < maxf(0.7, R * 0.16) else 0.0
			return [r - R, e, sp, 1.0]
		"dial":
			# 历法刻度（萨米路加，boss/twin_canon）：一枚小日盘，亮心，外圈八道亮刻度隔着深铜色
			var r := sqrt(u * u + v * v)
			var e := 1.0
			if r > R * 0.36:
				e = 0.95 if absf(fposmod(atan2(v, u) + PI / 8.0, PI / 4.0) - PI / 8.0) * r < 0.62 and r > R * 0.5 else -0.4
			return [r - R, e, 0.0, 1.0]
		"star4":
			# 四芒星（萨米克雷松的星屑）：四个尖朝上下左右，不转
			var q := pow(pow(absf(x) / R, 0.62) + pow(absf(y) / R, 0.62), 1.0 / 0.62)
			return [(q - 1.0) * R * 0.45, 1.0 - 1.5 * sqrt(x * x + y * y) / R, 0.0, 1.0]
		"flake":
			# 黑雪（木裂）：六角雪花，黑身子、冷白的边；六根枝，每根上一对短杈。飘下来的雪没有一片是齐整的：两根枝断了、一根短一截。两个朝向（ph）交替，慢慢地转
			var q := Vector2(x, y).rotated(-PI / 6.0 * ph)
			var sq := fposmod(q.angle() + PI / 6.0, TAU)
			var ln: float = [1.0, 0.94, 0.6, 1.02, 0.84, 0.56][mini(5, int(sq / (PI / 3.0)))] * R
			var a6 := fposmod(sq, PI / 3.0) - PI / 6.0
			var r := q.length()
			var al := r * cos(a6)
			var ac := absf(r * sin(a6))
			var d := maxf(ac - (0.06 * R + 0.45 if R >= 8.0 else 0.62), al - ln)
			if ln > (0.7 if R >= 8.0 else 0.95) * R:   # 小号的只有两根枝带杈，再多就糊成一团
				d = minf(d, maxf(absf(ac - (al - 0.44 * R) * 0.8) * 0.78 - (0.05 * R + 0.32 if R >= 8.0 else 0.5), maxf(0.44 * R - al, ac - (0.42 if a6 > 0.0 or ln > 0.98 * R else 0.24) * R)))
			d = minf(d, r - (0.24 if R >= 8.0 else 0.2) * R)
			return [d, 0.0 if d < -0.9 else 0.25, 0.0, 1.0]
		"thorn":
			# 棘刺（木裂）：一根弯的玫瑰刺，粗根发黑在后、亮尖朝前。不长倒钩：两边一长就成了机翼，看着像小飞机
			var vc := 0.46 * (0.5 * u * u / (R * R) - 0.25) * R
			var t := clampf((u + 1.15 * R) / (2.55 * R), 0.0, 1.0)
			var d := maxf(maxf((absf(v - vc) - 0.42 * R * (1.0 - pow(t, 1.25))) * 0.92, u - 1.4 * R), -1.15 * R - u)
			return [d, (1.0 if t > 0.72 else (0.7 if t > 0.45 else 0.35)) if v < vc else (0.7 if t > 0.8 else (0.35 if t > 0.5 else 0.0)), 0.0, 1.0]
		"lump":
			# 冻土块（藤蔓）：崩下来的一坨土，棱角不齐、边上掉渣，面是平的，一面一档明暗；夹着石子。前 4 格带雪皮的方坨，后 4 格没雪的长条，各自一格转四分之一圈
			var q := Vector2(x, y).rotated(-TAU * (ph % 4) / 4.0)
			var nz := _grit(q * 0.5, ph / 4)   # 两格一块：边上掉的是渣，不是毛刺
			var qa := q.angle()
			var fa := TAU / 6.0
			var fi := floorf(fposmod(qa, TAU) / fa)
			var fc: float = (fi + 0.5) * fa + [0.16, -0.12, 0.1, -0.2, 0.05, 0.14][int(fi)]
			var ap: float = ([0.92, 0.74, 0.96, 0.8, 0.98, 0.72] if ph < 4 else [1.08, 0.72, 0.7, 1.1, 0.76, 0.66])[int(fi)] * R
			var d := q.length() * cos(qa - fc) - ap + (nz - 0.5) * 1.7
			var lit := cos(fc + TAU * (ph % 4) / 4.0 + 2.3)   # 这一面转到哪了：光从左上来
			var e := 0.75 if lit > 0.35 else (0.5 if lit > -0.45 else 0.25)   # 四分之一一档：正好一面一个实色，不落网点
			if q.length() < 0.34 * R:
				e = 0.5
			if maxf(absf(q.x - 0.36 * R), absf(q.y - 0.3 * R)) < 0.14 * R or maxf(absf(q.x + 0.42 * R), absf(q.y - 0.12 * R) * 1.6) < 0.16 * R:
				e = 0.0 if e > 0.3 else 0.5   # 夹着两块石子，整块的；不撒单格的碎点（规格卡「不碎不脏」）
			return [d, e, 1.0 if ph < 4 and q.y < (-0.34 + 0.13 * sin(q.x * 3.4 / R + 0.8)) * R else 0.0, 1.0]   # 一头还冻着雪：和招式崩起来的冻土块是一种东西
		"twig":
			# 断枝（藤蔓）：一小截弯的枝条，梢头染着它的颜色朝前，断口在后，侧面支着半截小杈。前后粗细差不多，不像刺
			var vc := 0.2 * R * sin(u / R * 1.5)
			var t := clampf((u + 1.3 * R) / (2.7 * R), 0.0, 1.0)
			var d := maxf(maxf(absf(v - vc) - R * (0.34 - 0.2 * t * t), u - 1.4 * R), -1.3 * R - u)
			var bu := u + 0.15 * R   # 小杈：从中段往前上方支出去
			var bv := -(v - vc)
			d = minf(d, maxf(absf(bv - bu * 0.95) * 0.72 - 0.15 * R, maxf(bu - 0.66 * R, -bu)))
			var top := v < vc
			return [d, (1.0 if top else 0.75) if t > 0.68 else ((0.5 if top else 0.25) if t > 0.08 else 0.0), 0.0, 1.0]
		"lava":
			# 熔岩滴（纠缠藤蔓的热泵）：亮芯，外头结着两三块还没连上的黑壳，跟着 ph 滚
			var q := Vector2(x, y).rotated(-TAU * ph / 8.0) / R
			var r := q.length()
			var e := 1.0 - 0.62 * r * r
			if Vector2(q.x - 0.62, q.y - 0.2).length() < 0.34 or Vector2(q.x + 0.5, q.y - 0.52).length() < 0.3 or Vector2(q.x + 0.1, q.y + 0.74).length() < 0.26:
				e = 0.1
			return [(r - 0.96 + 0.07 * cos(3.0 * q.angle() + 0.6)) * R, e, 0.0, 1.0]
		"petal":
			# 花瓣（克雷松）：瓣根窄、瓣尖宽，尖上有个豁口，中间一道脉，瓣边薄、透着光；ph 1 = 翻过来只剩窄窄一条，两格交替就是在翻飞
			var th := 1.0 if ph == 0 else 0.5
			var t := clampf((u + 1.25 * R) / (2.35 * R), 0.0, 1.0)
			var vc := (0.3 * sin(t * PI) - 0.1) * R * (1.0 if ph == 0 else 1.5)
			var w := v - vc
			var hw := R * 0.9 * th * pow(sin(PI * pow(t, 1.35)), 0.75)
			var d := maxf(absf(w) - hw, absf(u + 0.075 * R) - 1.175 * R)
			if ph == 0:
				d = maxf(d, (u - 0.6 * R - absf(w - 0.08 * R) * 1.7) * 0.6)   # 豁口
			var e := 0.5
			if t < 0.24:
				e = 0.0
			elif t < 0.4:
				e = 0.25
			elif absf(w) < 0.55 and t < 0.72:
				e = 0.25
			elif d > -1.2 and w < 0.0:
				e = 1.0
			elif w < -0.1 * R or d > -1.2:
				e = 0.75
			if ph == 1:
				e = minf(e, 0.5) if w < 0.0 else minf(e, 0.25)
			return [d, e, 0.0, 1.0]
		"needle":
			# 黑针（歪曲施法者）：黑的长菱形，一侧刃口发亮，针尖是白的；后头断掉一小截
			var a := 1.75 * R if u > 0.0 else 1.25 * R
			var d := (absf(u) / a + absf(v) / (0.66 * R) - 1.0) * 0.58 * R
			d = maxf(d, -u - (1.0 + 0.2 * signf(v)) * R)
			var e := 0.0
			if u > 0.95 * R:
				e = 1.0
			elif d > -1.15:
				e = (0.75 if u > -0.2 * R else 0.5) if v < 0.0 else 0.25
			return [d, e, 0.0, 1.0]
		"umbra":
			# 黑紫的法术团（着铠术师）：一团往里收的黑，边上高低不平，只有一侧拖着一道由粗到细的亮弧，边飞边转
			var q := Vector2(x, y).rotated(-TAU * ph / 8.0) / R
			var r := q.length()
			var a := q.angle()
			var rr := 0.96 + 0.1 * cos(a * 3.0 + 0.8) + 0.05 * cos(a * 5.0)
			var t := clampf((a + 2.7) / 3.4, 0.0, 1.0)   # 亮弧从细到粗
			var e := 0.0
			if a > -2.7 and a < 0.7 and r > rr - 0.1 - 0.34 * t:
				e = 1.0 if t > 0.78 and r > rr - 0.28 else (0.75 if t > 0.5 else 0.5)
			elif r < 0.62 and q.x - q.y < 0.1 and r > 0.3:
				e = 0.25
			return [(r - rr) * R, e, 0.0, 1.0]
		"cinder":
			# 火炭（哈兰）：一块烧着的炭，棱角不齐的黑壳，裂开的口子里是红亮的；滚着飞
			var q := Vector2(x, y).rotated(-TAU * (ph % 4) / 4.0) / R
			var fa := TAU / 5.0
			var fi := floorf(fposmod(q.angle(), TAU) / fa)
			var fc: float = (fi + 0.5) * fa + [0.14, -0.16, 0.08, -0.1, 0.18][int(fi)]
			var ap: float = ([0.96, 0.8, 0.9, 0.78, 0.94] if ph < 4 else [0.8, 0.98, 0.76, 0.94, 0.8])[int(fi)]
			var d := q.length() * cos(q.angle() - fc) - ap
			var k := q.y - 0.55 * q.x + (0.1 if q.x > 0.12 else -0.1)
			var e := 0.0 if q.x * 0.6 + q.y < 0.1 else 0.25
			if absf(k) < 0.24 or (q.x > 0.1 and absf(q.x + q.y * 0.7 - 0.42) < 0.17 and q.y < 0.1):
				e = 1.0 if absf(k) < 0.13 and absf(q.x) < 0.5 else 0.75
			elif absf(k) < 0.42:
				e = 0.5
			return [d * R, e, 0.0, 1.0]
		"sand":
			# 时砂（路加）：几粒带棱的金砂挤成一小撮，大的拖着小的，粒与粒之间留着缝
			var q := Vector2(x, y).rotated(-TAU * (ph % 4) / 4.0) / R
			var d := INF
			var c := Vector2.ZERO
			var z := 1.0
			var gap := INF
			for o in (_SAND_A if ph < 4 else _SAND_B):
				var w: Vector2 = q - Vector2(o.x, o.y)
				var dd: float = (absf(w.x) + absf(w.y)) * 0.8 - float(o.z)
				if dd < d:
					gap = d
					d = dd
					c = w
					z = o.z
				else:
					gap = minf(gap, dd)
			c = c.rotated(TAU * (ph % 4) / 4.0) / z
			var e := 1.0 if c.x < 0.0 and c.y < 0.0 else (0.75 if c.y < 0.0 else (0.5 if c.x < 0.0 else 0.25))
			if gap - d < 0.13:
				e = 0.0
			return [d * R, e, 0.0, 1.0]
		"sand_o":
			# 时砂的圆珠（路加成片的弹）：金砂团成的一颗，白芯正对判定，身上嵌着几块亮砂、背光一牙暗，滚着飞
			var q := Vector2(x, y) / R
			var r := q.length()
			var w := q.rotated(-TAU * (float(ph % 4) / 4.0 + (0.125 if ph >= 4 else 0.0)))
			var e := 0.0 if r > 0.9 or q.x + q.y > 0.62 else 0.25
			for o in _SAND_G:
				if absf(w.x - o.x) + absf(w.y - o.y) < o.z:
					e = 0.5
			return [(r - 1.0) * R, 1.0 if r < 0.44 else e, 0.0, 1.0]
		"spore":
			# 孢子（伊祖米克和它的子代）：一颗带刺突的囊，刺有长有短；膜是亮的，里头裹着偏在一边的深色的核
			var q := Vector2(x, y).rotated(-TAU * (ph % 4) / 4.0 - (0.4 if ph >= 4 else 0.0)) / R
			var r := q.length()
			var n6 := 6.0 if ph < 4 else 5.0
			var fi := floorf(fposmod(q.angle(), TAU) / (TAU / n6))
			var da := fposmod(q.angle(), TAU / n6) - TAU / n6 * 0.5
			var ln: float = [1.12, 0.9, 1.2, 0.94, 1.06, 0.86][int(fi)]
			var d := minf(r - 0.76, maxf(absf(r * sin(da)) - maxf(0.12, 0.42 * (ln + 0.08 - r)), r - ln))
			var w := Vector2(x, y) / R   # 光不跟着转
			var e := 0.75 if w.x + w.y < -0.1 else 0.5
			if r > 0.8:
				e = 1.0 if ln > 1.0 else 0.75
			var nu := (q - Vector2(0.16, 0.12)).length()
			if nu < 0.36:
				e = 0.0 if nu < 0.24 else 0.25
			if (w - Vector2(-0.34, -0.36)).length() < 0.2:
				e = 1.0
			return [d * R, e, 0.0, 1.0]
		"pearl":
			# 珍珠（伊祖米克一幕，docs/448 §20）：她伞盖上那层珠光团成的一粒。左上一点高光，一道粉的晕斜着绕过去（ph 两格慢慢转），右下一牙深的
			var q := Vector2(x, y) / R
			var r := q.length()
			var e := 0.5
			if (q + Vector2(0.3, 0.34)).length() > 1.0:
				e = 0.25
			if (q + Vector2(0.16, 0.2)).length() > 1.12:
				e = 0.0
			if absf(q.y * 0.86 + q.x * 0.5 - (0.2 if ph == 0 else 0.3) + 0.14 * sin(q.x * 4.0 + float(ph))) < 0.14 and r < 0.88:
				e = 0.75
			if (q - Vector2(-0.34, -0.36)).length() < 0.27:
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"roe":
			# 鱼卵（伊祖米克三幕）：一层亮膜裹着深蓝的水，里头一条蜷着的白幼嗣，尾梢发粉，边飞边慢慢翻；两种样子（头朝哪边蜷）。光不跟着转
			var w := Vector2(x, y) / R
			var q := w.rotated(-TAU * (ph % 4) / 4.0)
			if ph >= 4:
				q.y = -q.y
			var r := w.length()
			var e := 0.25 if (w + Vector2(0.2, 0.24)).length() < 0.82 else 0.0
			if r > 0.8:
				e = 0.5 if w.x + w.y > -0.5 else 1.0
			var a := fposmod(q.angle(), TAU)
			var k := a / 4.3
			if k < 1.0 and absf(q.length() - 0.42 + 0.06 * k) < lerpf(0.06, 0.25, pow(k, 0.7)):
				e = 0.75 if k < 0.38 else 1.0
			if (q - Vector2.from_angle(4.0) * 0.4).length() < 0.27:
				e = 1.0
			if (q - Vector2.from_angle(4.15) * 0.43).length() < 0.1:
				e = 0.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"barb":
			# 弯刺（伊祖米克二幕）：她头上那三根黑刺的样子——细长、往一边弯，根上收圆，中间一道亮脊，背光的半边深，尖上发粉
			var t := clampf((u + 1.1 * R) / (2.4 * R), 0.0, 1.0)
			var w := v - 0.5 * R * (1.0 - t) * (1.0 - t)
			var hw := R * 0.68 * (sqrt(t / 0.2) if t < 0.2 else pow((1.0 - t) / 0.8, 0.72))
			var d := maxf((absf(w) - hw) * 0.92, maxf(-u - 1.1 * R, u - 1.3 * R))
			var e := 0.5 if w < 0.0 else 0.25
			if absf(w + 0.1 * R) < maxf(0.55, 0.13 * R) and t > 0.1:
				e = 1.0
			if t > 0.74:
				e = 0.75 if w > 0.2 else 1.0
			return [d, e, 0.0, 1.0]
		"maw":
			# 分形的头（塑路者，docs/448 §23）：侧影，长吻朝前微微下弯，后脑两根往后掠的骨刺；朝左飞时上下翻过来，骨刺总在上面
			var s := 1.0 if u * x + v * y >= -0.01 * (u * u + v * v) else -1.0
			var q := Vector2(u, -v * s) / R   # y 朝上
			var skull := (Vector2((q.x + 0.1) / 0.62, q.y / 0.56).length() - 1.0) * 0.56
			var body := minf(skull, _horn(q, Vector2.ZERO, Vector2(1.6, -0.34), 0.46, 0.13))
			var bone := minf(_horn(q, Vector2(0.12, 0.4), Vector2(-1.3, 0.98), 0.17, 0.06), _horn(q, Vector2(-0.3, 0.12), Vector2(-1.42, 0.2), 0.2, 0.06))
			if bone < 0.0:
				return [minf(body, bone) * R, 1.0, 0.0, 1.0]
			var ax := q.y + 0.21 * maxf(0.0, q.x)   # 离吻的中线多高
			var e := 0.25 if ax > -0.1 else 0.0
			if body > -0.2 - 0.3 / R and ax > 0.0 and q.x > 0.25:
				e = 0.75
			elif q.x > 1.25:
				e = 0.5
			if (q - Vector2(0.22, -0.06)).length() < 0.13 + 0.35 / R:   # 眼
				e = 0.75
			return [minf(body, bone) * R, e, 0.0, 1.0]
		"coral":
			# 珊瑚碎枝（接潮主教，docs/448 §24）：他杖头上那种，根上折断的茬口在后、枝子往前长，枝头圆，一节一节的金线
			var q := Vector2(u, v) / R
			var fat := 0.2 / R
			var d := 9.0
			for k in (_CORAL if R >= 6.0 else _CORAL_S):
				d = minf(d, _horn(q, k[0], k[1], float(k[2]) + fat, float(k[3]) + fat))
			d = maxf(d, -(q.x + 0.98 + 0.5 * (q.y - 0.2)))
			var e := 1.0 if q.y < 0.12 else 0.75
			if absf(fposmod(q.x * 1.9 + q.y * 0.6 + 0.3, 1.0) - 0.5) > 0.4:
				e = 0.5
			elif d > -0.1 and q.y > 0.0:
				e = 0.75
			return [d * R, e, 0.0, 1.0]
		"coral_o":
			# 珊瑚珠（接潮主教）：米白身、白亮芯、一圈墨绿的边；右下压一牙褐的，中弹上有一道分岔的纹
			var q := Vector2(x, y) / R
			var r := q.length()
			var e := 0.5
			if r > 0.8:
				e = 0.25
			elif q.x + q.y > 0.78 or (R >= 4.4 and minf(absf(angle_difference(q.angle(), -0.6)), absf(angle_difference(q.angle(), 2.5))) < 0.2):
				e = 0.0
			if r < 0.45:
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"coral_h":
			# 大珊瑚珠：还是一颗圆的，米白身上盘着三丛分岔的珊瑚纹，外头一圈墨绿的边。不许往外拖枝子，一拖就像水母
			var q := Vector2(x, y) / R
			var r := q.length()
			var br := 9.0
			for k in [-1.9, 0.15, 2.35]:
				var w := q.rotated(-k)
				br = minf(br, minf(_horn(w, Vector2(0.42, 0.0), Vector2(0.6, 0.0), 0.09, 0.08), minf(_horn(w, Vector2(0.6, 0.0), Vector2(0.72, 0.34), 0.08, 0.07), _horn(w, Vector2(0.6, 0.0), Vector2(0.78, -0.24), 0.08, 0.07))))
			var e := 0.25 if r > 0.84 else (0.0 if br < 0.0 or q.x + q.y > 0.98 else 0.5)
			if r < 0.38:
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"maw_o":
			# 塑路者的圆弹：它的黑影团成的一颗，蓝亮边，顶上一牙骨白（它头上那副骨冠）
			var q := Vector2(x, y) / R
			var r := q.length()
			var e := 0.25 if r > 0.74 else 0.0
			if r > 0.62 and absf(angle_difference(q.angle(), -1.9)) < 0.62:
				e = 0.5
			if r < (0.45 if R < 6.0 else 0.38):
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"twig_o":
			# 藤蔓两只的圆弹：一颗木结，外头是树皮，芯里一团纠缠的青绿（古老的是酒红），皮上一两道裂
			var q := Vector2(x, y) / R
			var r := q.length()
			var e := 0.25 if q.x + q.y < 0.5 else 0.0
			if q.x + q.y < -0.62 or absf(r - 0.78 + 0.1 * sin(q.angle() * 2.0)) < 0.08 and q.y < 0.3:
				e = 0.5
			if r < 0.62:
				e = 0.75
			if r < 0.36:
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"flake_o":
			# 黑雪珠（木裂、空洞雪祀）：黑身、冷白的边，芯外六道短短的冰芒
			var q := Vector2(x, y) / R
			var r := q.length()
			var a6 := absf(fposmod(q.angle() + PI / 6.0, PI / 3.0) - PI / 6.0) * r * R
			var e := 0.5 if a6 < 0.6 and r < 0.82 else (0.25 if q.x + q.y < 0.0 else 0.0)
			if r < (0.45 if R < 5.6 else 0.36):
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"husk_o":
			# 蔑死体的圆弹：紫身、亮芯，迎光那边一牙亮黄的壳边（他尾扇的颜色）
			var q := Vector2(x, y) / R
			var r := q.length()
			var e := 0.25 if r < 0.8 else 0.0
			if (q + Vector2(-0.2, -0.26)).length() > 0.84:
				e = 0.5
			if r < 0.45:
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"husk_h":
			# 大的还是头圆尾尖的水珠，亮芯在头当中（正对判定），黄边只留外圈
			var q := Vector2(u, v) / R
			var r := q.length()
			var d := minf(r - 0.86, _horn(q, Vector2(-0.1, 0.02), Vector2(-1.45, 0.36), 0.74, 0.07))
			var e := 0.25 if r < 0.62 else 0.0
			if d > -0.18 - 0.3 / R:
				e = 0.5
			if r < 0.38:
				e = 1.0
			return [d * R, e, 0.0, 1.0]
		"talon_o":
			# 斥亡体的圆弹：蓝身、亮芯，肚子下面一道红（他爪刃内侧那线红）
			var q := Vector2(x, y) / R
			var r := q.length()
			var e := 0.25 if r < 0.84 or q.x + q.y < 0.0 else 0.0
			if r > 0.6 and r < 0.88 and absf(angle_difference(q.angle(), 1.0)) < 0.85:
				e = 0.5
			if r < 0.45:
				e = 1.0
			return [(r - 1.0) * R, e, 0.0, 1.0]
		"talon_h":
			# 大的是一颗珠子，背上弯着一道爪刃：根在后、越往前越尖，尖伸到前头；珠子正对判定
			var q := Vector2(u, v) / R
			var r := q.length()
			var a := clampf((q.angle() + 2.9) / 2.75, 0.0, 1.0)   # 0 = 后头，1 = 前头
			var hw := lerpf(0.26, 0.05, a)
			var mid := 0.96 + 0.42 * a * a
			var hk := absf(r - mid) - hw if q.angle() > -2.95 and q.angle() < -0.12 else 9.0
			var e := 0.25 if r < 0.62 else 0.0
			if hk < 0.0:
				e = 0.5 if r < mid - hw * 0.2 else 0.25
				if a > 0.8:
					e = 0.25
			if r < 0.38:
				e = 1.0
			return [minf(r - 0.78, hk) * R, e, 0.0, 1.0]
		"husk":
			# 尾扇甩出来的水珠（接潮蔑死体）：头圆尾尖，尾巴往一边甩；外圈亮黄，里头紫黑，当中一道浅紫的光
			var q := Vector2(u, v) / R
			var d := minf((q - Vector2(0.2, 0.0)).length() - 0.8, _horn(q, Vector2(0.05, 0.02), Vector2(-1.45, 0.42), 0.7, 0.07))
			var e := 0.0
			if d > -0.2 - 0.32 / R:
				e = 0.75 if q.x * 0.5 + q.y < 0.3 else 0.25
				if q.x > 0.1 and Vector2(x, y).y < 0.0:
					e = 1.0
			elif absf((q - Vector2(-0.35, 0.35)).length() - 0.74) < 0.1 + 0.2 / R and q.x > -0.1:
				e = 0.5
			return [d * R, e, 0.0, 1.0]
		"talon":
			# 爪形的水刃（接潮斥亡体）：根粗尖细、往下勾；背上一道亮蓝的刃，肚子里一线红，当中深蓝
			var t := clampf((u + 1.05 * R) / (2.4 * R), 0.0, 1.0)
			var w := v + 0.62 * R - 1.05 * R * t * t
			var hw := R * 0.58 * (pow(t / 0.14, 0.6) if t < 0.14 else pow((1.0 - t) / 0.86, 0.62))
			var d := maxf((absf(w) - hw) * 0.82, maxf(-u - 1.05 * R, u - 1.35 * R))
			var spur := _horn(Vector2(u, v) / R, Vector2(-0.5, -0.1), Vector2(-0.35, 0.72), 0.24, 0.07) * R   # 爪根上那根小刺
			var e := 0.25 if w < 0.12 * R else 0.0
			if w < -hw + maxf(1.15, 0.3 * R) or t > 0.86:
				e = 1.0 if t > 0.2 else 0.75
			elif w > hw - maxf(1.1, 0.26 * R) and t > 0.16:
				e = 0.5
			elif w < -hw + maxf(2.1, 0.52 * R):
				e = 0.75
			return [minf(d, spur), e if d < 0.0 else 0.25, 0.0, 1.0]
		"bead":
			# 水珠：不是正圆，飞着一扁一长地晃（ph）；左上一道弯的高光，右下一牙深的，底边反一点亮
			var q := Vector2(x, y) / R
			var sx := 1.06 if ph == 0 else 0.9
			var w := Vector2(q.x / sx, q.y * sx + 0.08 * q.x)
			var r := w.length()
			var a := w.angle()
			var e := 0.25 if (w + Vector2(0.24, 0.3)).length() > 0.92 else 0.5
			if r > 0.36 and r < 0.8 and a > -2.75 and a < -1.5:
				e = 1.0
			elif r > 0.74 and a > 0.6 and a < 1.5:
				e = 0.75
			return [(r - 0.98) * R, e, 0.0, 1.0]
		"scale":
			# 鳞（伊莎玛拉，docs/448 §18）：她身上那种大鳞崩下来的一枚，尖头朝前、根上缺一口；中间一道亮脊，迎光的半边亮、背光的半边深，边上一圈亮
			var t := clampf((u + 1.05 * R) / (2.4 * R), 0.0, 1.0)
			var hw := R * 0.92 * (pow(t / 0.36, 0.55) if t < 0.36 else pow(maxf(0.0, 1.0 - (t - 0.36) / 0.64), 0.72))
			var back := -u - (1.05 - 0.4 * maxf(0.0, 1.0 - absf(v) / (0.42 * R))) * R
			var d := maxf((absf(v) - hw) * 0.9, maxf(back, u - 1.35 * R))
			var e := 0.5 if v < 0.0 else 0.25
			if absf(v) < 0.13 * R + 0.35 and t > 0.2:
				e = 1.0
			elif hw - absf(v) < 1.3 and v < 0.0 and t > 0.12:
				e = 0.75
			elif absf(fposmod((u + absf(v) * 0.7) / R, 0.78) - 0.39) < 0.11 and t < 0.8:
				e -= 0.25
			return [d, e, 0.0, 1.0]
		"star":
			# 星泪（抗争之泪是白金的星芒；打人的这种还是她的青）：中间一团亮，八道长短不一的芒
			var r := sqrt(x * x + y * y)
			var d := r - 0.74 * R
			for q in _RAYS[ph % 2]:
				var c := cos(q.x)
				var s := sin(q.x)
				var a := x * c + y * s
				if a > 0.0:
					d = minf(d, maxf(absf(-x * s + y * c) - 0.42 * R * pow(maxf(0.0, 1.0 - a / (q.y * R)), 0.9), a - q.y * R))
			var e := 1.0 if r < 0.5 * R else (0.75 if r < 0.76 * R else (0.5 if r < 1.08 * R else 0.25))
			return [d, e, 0.0, 1.0]
		"glob":
			# 酸沫：一坨黏的，前头鼓、后头拽着一截快断的，再后面掉着一小滴；ph 两格一鼓一缩
			var w := 0.12 if ph == 0 else -0.08
			var d := Vector2((u - 0.2 * R) / (1.0 - w), v / (1.0 + w)).length() - 0.86 * R
			d = minf(d, (Vector2(u + 0.62 * R, v - 0.3 * R)).length() - 0.46 * R)
			d = minf(d, Vector2(u + (1.62 if ph == 0 else 1.78) * R, v - 0.12 * R).length() - 0.32 * R)
			var n := Vector2(x, y).rotated(0.0) / R
			var e := 0.5 if n.x * 0.5 + n.y < 0.1 else 0.25
			if Vector2(u - 0.2 * R, v).length() < 0.62 * R and n.x * 0.4 + n.y < -0.14:
				e = 0.75
			if (Vector2(x, y) - Vector2(u * 0.0, 0.0) - Vector2(-0.12, -0.42) * R).length() < 0.24 * R:
				e = 1.0
			return [d, e, 0.0, 1.0]
		"nerve":
			# 神经刺（浮海飘航者、巢涌者）：一根带倒刺的长针，前头是尖的，后头收细、略弯，两侧的倒刺一前一后错开、都往后掠；ph 两格 = 一粒亮光顺着针往前走。
			# 依据：飘航者是物理远程，本体就是一根长刺；巢涌者的命中特效是一把白 → 亮青 → 深蓝的尖刺。不画伞头、不画须子（用户 12-25「太像水母」）
			var t := clampf((u + 1.85 * R) / (3.6 * R), 0.0, 1.0)
			var w := v - 0.3 * R * (1.0 - t) * (1.0 - t)   # 针尾略弯
			var bw := R * maxf(0.12, 0.38 * (pow(t / 0.64, 0.8) if t < 0.64 else pow((1.0 - t) / 0.36, 0.8)))
			var hw := bw
			for o in _BARB:   # 倒刺贴着针身长：从根上往后越来越宽，到头齐齐收回去，中间不留缝（留了缝就像须子）
				var q: float = (o.x - u / R) / o.z
				if q >= 0.0 and q <= 1.0 and w * o.y > 0.0:
					hw += absf(o.y) * R * q
			var d := maxf((absf(w) - hw) * 0.92, maxf(-u - 1.85 * R, u - 1.75 * R))
			# 明暗跟着针身走：中间一道亮脊，朝光（左上）的一面亮青、背光的一面深蓝；按画面上下分的话竖着飞像一朵火苗
			var lit: bool = w * (0.5 * (u * y - v * x) - 0.85 * (u * x + v * y)) > 0.0
			var e := 0.5 if lit else 0.0
			if absf(w) < maxf(0.6, 0.16 * R):
				e = 0.75 if t > 0.3 else 0.5
				if absf(t - (0.34 if ph == 0 else 0.54)) < 0.09:
					e = 1.0
			elif absf(w) > bw + 0.3 and not lit:
				e = 0.25
			if t > 0.74:
				e = 1.0
			return [d, e, 0.0, 1.0]
		"ink":
			# 墨弹（掠海漂移体）：一团泼出去的墨，边飞边滚；四周几个长短不一、往一边卷的短墨角，墨身近黑，外沿一圈边：朝光亮青、背光蓝。两种样子各滚 4 格。
			# 依据：漂移体出手时蓝点往身上聚，弹尾洒由蓝变黑的点，命中是墨迹泼开。不画头加尾（连着断开都像蝌蚪，用户 12-25）
			var q := Vector2(x, y).rotated(-TAU * (ph % 4) / 4.0) / R
			var r := q.length()
			var rim := 0.74
			for o in (_INK_A if ph < 4 else _INK_B):
				var da: float = absf(wrapf(q.angle() - o.x - 0.7 * (r - 0.74), -PI, PI))
				rim = maxf(rim, 0.74 + o.y * (1.0 - da / o.z))
			var d := (r - rim) * 0.85
			var n := Vector2(x, y) / R   # 光不跟着转
			var lit := (-0.5 * n.x - 0.86 * n.y) / maxf(0.2, r)
			var e := 0.0   # 墨身近黑，一圈边：朝光亮青、背光蓝
			if d > -0.24:
				e = 0.75 if lit > 0.45 else (0.5 if lit > -0.25 else 0.25)
			elif lit > 0.55 and d > -0.46:
				e = 0.25
			if (n - Vector2(-0.24, -0.3)).length() < 0.17:
				e = 1.0
			return [d * R, e, 0.0, 1.0]
		"slug":
			# 炮弹（圣徒两位）：平底、圆柱身、尖头，身上箍着一道铜带；上中下三条明暗是金属面，弹底熏黑
			var hw := 0.74 * R
			var d := absf(v) - (hw if u < 0.2 * R else hw * sqrt(maxf(0.0, 1.0 - pow((u - 0.2 * R) / (1.3 * R), 2.0))))
			d = maxf(d, maxf(-1.05 * R - u, u - 1.5 * R))
			var k := v / hw
			var e := 1.0 if k < -0.25 and k > -0.75 else (0.5 if k < 0.35 else 0.25)
			if u > 0.9 * R:
				e = minf(1.0, e + 0.25)
			if u < -0.72 * R:
				e = 0.25 if k < -0.1 else 0.0
			elif u < -0.25 * R and u > -0.25 * R - maxf(1.0, 0.24 * R):
				e = 0.75 if k < 0.2 else 0.0
			return [d, e, 0.0, 1.0]
		"icicle":
			# 冰凌（萨米的意志）：深色的断口在后、亮尖朝前，两面冰棱一明一暗，和头顶砸下来那根同一个样子；暗边见 _make 的 slim
			var c0 := -0.78 * R
			var hw := R * 0.66
			var sdf: float
			if u < c0:   # 根上是从大冰上崩断的茬口：犬牙交错，一边还缺了一块
				var jag := absf(fposmod(v / R * 1.35 + 0.3, 1.0) * 2.0 - 1.0)
				sdf = maxf(absf(v) - hw * (0.98 if v < 0.0 else 0.8), -u - (1.5 - 0.55 * jag) * R)
			else:
				sdf = maxf((absf(v) - hw * (1.0 - pow(minf(1.0, (u - c0) / (2.18 * R)), 1.5))) * 0.9, u - 1.4 * R)
			var s := (u + 1.44 * R) / (2.84 * R) + (0.05 if v < 0.0 else -0.05)
			var e := 0.0
			if s >= 0.66:
				e = 1.0 if v < 0.0 else 0.75
			elif s >= 0.38:
				e = 1.0 if v < 0.0 else 0.5
			elif s >= 0.2:
				e = 0.5 if v < 0.0 else 0.25
			return [sdf, e, 0.0, 1.0]
		"splint":
			# 冰碴子（雪祀，docs/453）：从一整块冻透的地里崩下来的一条，后头是犬牙交错的断口，尖头朝前；两边不对称，棱线偏在一侧，中间横着一道裂
			var nz := _grit(Vector2(x, y), 21)
			var t := clampf((u + 1.15 * R) / (2.55 * R), 0.0, 1.0)
			var hu := lerpf(0.42, 0.72, t / 0.3) if t < 0.3 else 0.72 * pow((1.0 - t) / 0.7, 0.8)
			var hd := lerpf(0.66, 0.5, t / 0.52) if t < 0.52 else 0.5 * (1.0 - t) / 0.48
			var jag := absf(fposmod(v / R * 1.5 + 0.2, 1.0) * 2.0 - 1.0)
			var d := maxf((absf(v) - (hu if v < 0.0 else hd) * R) * 0.9, maxf(u - 1.4 * R, -u - (1.15 - 0.42 * jag) * R))
			if t < 0.62:
				d += (nz - 0.5) * 1.1
			var up := v < (0.16 - 0.2 * t) * R   # 棱线上面朝光
			var e := (1.0 if t > 0.46 else 0.75) if up else (0.5 if t > 0.6 else 0.25)
			if absf(u - 0.1 * R + v * 0.8) < 0.55:
				e = 0.5 if up else 0.75
			if t < 0.2 and nz < 0.55:
				e = 0.0
			return [d, e, 0.0, 1.0]
		"snow":
			# 雪团：几坨雪胡乱捏在一起，边上往下掉渣，不是一颗圆球；光从左上来，背光的一侧发蓝。两种块头，各自一格转四分之一圈。暗边见 _make 的 soft
			var q := Vector2(x, y).rotated(-TAU * (ph % 4) / 4.0)
			var nz := _grit(q, 7 + ph / 4)
			var d := INF
			var n := Vector2.ZERO
			for o in (_CLUMP_A if ph < 4 else _CLUMP_B):
				var c: Vector2 = q - Vector2(o.x, o.y) * R
				if c.length() - o.z * R < d:
					d = c.length() - o.z * R
					n = c / (o.z * R)
			n = n.rotated(TAU * (ph % 4) / 4.0)
			var lit := -0.5 * n.x - 0.6 * n.y + 0.5 * sqrt(maxf(0.0, 1.0 - n.length_squared())) - 0.3 * (x + y) / R + (nz - 0.5) * 0.5
			return [d + (nz - 0.5) * 1.3, 1.0 if lit > 0.5 else (0.5 if lit > 0.1 else (0.25 if lit > -0.45 else 0.0)), 0.0, 1.0]
		"bubble":
			# 泡（偏执泡影）：一层亮膜，里头几乎是空的，看得见后面；膜一边厚一边薄，左上一道高光，右下反一点光
			var r := sqrt(u * u + v * v)
			var t := (R - 1.0) - r
			var ang := atan2(y, x)
			var th := 1.3 + 0.9 * (0.5 + 0.5 * cos(ang - 0.7))   # 右下那边的膜厚一些
			var e := 0.5
			var a := 1.0
			if t < th:
				e = 0.75 if ang > -2.9 and ang < -0.4 else 0.5
			else:   # 用户 10-27「泡泡颜色明显一点，太透明」：里头也有色，贴着膜深、中间淡
				e = 0.25 if t < th + 0.16 * R else 0.5
				a = 0.72 if t < th + 0.16 * R else 0.5
			if r > 0.5 * R and r < 0.76 * R and ang > -2.75 and ang < -1.75:
				e = 1.0
				a = 1.0
			if R >= 6.0 and Vector2(x - R * 0.36, y - R * 0.36).length() < maxf(1.0, 0.13 * R):
				e = 0.75
				a = 1.0
			return [r - R, e, 0.0, a]
		"bubble_ring":
			# 泡环（接潮主教）：一圈鼓鼓囊囊的泡沫，一边厚一边薄，里头的洞是圆的
			var ang := atan2(y, x)
			var r := sqrt(x * x + y * y)
			var o := 1.0 if R >= 8.0 else 0.0
			var inner := Vector2(x + o, y + o).length()
			var lob := absf(sin(ang * 2.5 + 0.5))
			var d := maxf(r - R * (0.88 + 0.13 * lob), (0.5 * R + 0.2 if R >= 8.0 else 0.585 * R) - inner)
			var e := 0.5
			if lob < 0.3 and r > 0.7 * R:
				e = 0.25
			elif ang > -2.9 and ang < -0.9:
				e = 1.0 if r > 0.76 * R else 0.75
			elif ang > 0.0 and ang < 2.2 and r > 0.82 * R:
				e = 0.25
			return [d, e, 0.0, 1.0]
		"splash":
			# 溅开的水（不是弹，是水弹没了那一下）：ph 0–3 四帧，贴地一圈往外推、断开，三四滴水蹦起来再落回去
			var q := Vector2(x, y) / R
			var k: float = [0.8, 1.2, 1.5, 1.7][ph]
			var el := Vector2(q.x / k, (q.y - 0.42) / (0.4 * k))
			var g0 := absf(fposmod(el.angle() * 5.0 / TAU + 0.15, 1.0) - 0.5) * 2.0
			var d: float = maxf((absf(el.length() - 0.86) - [0.3, 0.19, 0.14, 0.12][ph]) * R * 0.5, (g0 - [1.1, 0.78, 0.55, 0.34][ph]) * R)
			var e := 0.5
			for i in 4:
				var c: Vector2 = [Vector2(-0.95, 1.5), Vector2(-0.2, 2.5), Vector2(0.45, 2.0), Vector2(1.15, 1.2)][i]
				var tt: float = [0.16, 0.42, 0.68, 0.94][ph]
				var o := Vector2(c.x * (0.5 + tt), 0.3 - c.y * 4.0 * tt * (1.0 - tt) * 0.75)
				var dd: float = (q - o).length() - [0.34, 0.27, 0.22, 0.0][ph] * (1.0 if i % 2 == 1 else 0.8)
				if dd * R < d:
					d = dd * R
					e = 1.0 if q.y < o.y else 0.75
			return [d, e, 0.0, 1.0]
		"pop":
			# 破掉的泡（同上）：ph 0–2 三帧，膜裂成几截弧，往外弹开、越来越短
			var r := sqrt(x * x + y * y)
			var g0 := absf(fposmod(atan2(y, x) * 5.0 / TAU + 0.1 * sin(atan2(y, x) * 2.0) + 0.2, 1.0) - 0.5) * 2.0
			var d: float = maxf(absf(r - [1.02, 1.24, 1.42][ph] * R) - [0.95, 0.8, 0.7][ph], (g0 - [0.72, 0.46, 0.2][ph]) * R)
			return [d, 0.75 if y < x else 1.0, 0.0, 1.0]
		"drop":
			var tip := -2.1 * R
			var sdf := 0.0
			if u >= 0.0:
				sdf = sqrt(u * u + v * v) - R
			else:
				var k := (u - tip) / (0.0 - tip)
				if k > 0.0:
					sdf = maxf(absf(v) - R * pow(k, 1.15), tip - u)
				else:
					sdf = Vector2(u - tip, v).length()
				sdf = minf(sdf, sqrt(u * u + v * v) - R)
			var e := 1.0 - pow(minf(1.0, Vector2(u - R * 0.1, v).length() / (R * 1.1)), 1.3)
			if u < 0.0:
				e = minf(e, maxf(0.0, 0.5 * (u - tip) / (0.0 - tip)))
			var sp := 1.0 if Vector2(x + R * 0.3, y + R * 0.3).length() < maxf(0.75, R * 0.15) else 0.0
			return [sdf, e, sp, 1.0]
		"qi":
			# 刃光 / 剑气（12-01 用户：要读成「一道刃」）：月牙形锋口，凸面朝飞行方向，两头收尖；白芯沿弧中线拉成一道弧形刃光，
			# 锋口（外弧）一侧亮一档、内弧一侧压一档
			var Rc := 1.35 * R
			var cx := Rc - 0.55 * R                       # 弧心在后方：弧顶落在 u ≈ +0.55R
			var ru := u + cx
			var rr := sqrt(ru * ru + v * v)
			var th := atan2(v, ru)
			var tm := 1.05                                 # 半张角（弧长约 2.8R）
			var tk := clampf(1.0 - absf(th) / tm, 0.0, 1.0)
			var hw := R * 0.55 * pow(tk, 0.7)
			var dr := rr - Rc
			var sdf := absf(dr) - hw
			if absf(th) > tm or ru < 0.0:
				sdf = maxf(sdf, 1.0 + (absf(th) - tm) * Rc)
			var ad := absf(dr) / maxf(0.6, hw)
			var e := 0.3 - 0.22 * minf(1.0, ad)            # 刃身：主色 → 深色（白芯外才亮）
			if dr > 0.0:
				e += 0.06                                    # 锋口一侧略亮
			if absf(dr) < maxf(0.55, hw * 0.22) and tk > 0.18:
				e = 1.0                                      # 白芯刃光
			return [sdf, e, 0.0, 1.0]
		"edge":
			# 刃片（12-01 用户：利刃弹三档都做成断刃 / 飞刀）：细长、尖端朝飞行方向、尾端斜切钝口、中线略带弧；
			# 白芯沿中线拉成一道刃光（尾 1/4 不亮），刃背一侧压一档
			var L := 1.6 * R
			var xk := u / R
			var hw := 0.0
			if xk < -0.6:
				hw = R * lerpf(0.3, 0.5, (xk + 1.6) / 1.0)
			else:
				hw = R * 0.5 * maxf(0.0, (1.6 - xk) / 2.2)
			var v0 := R * 0.22 * (1.0 - pow(xk / 1.6, 2.0))
			var dv := v - v0
			var sdf := maxf(absf(dv) - hw, maxf(-L - u, u - L))
			var e := 0.62 - 0.4 * minf(1.0, absf(dv) / maxf(0.6, hw))
			if dv < 0.0:
				e += 0.12
			if absf(dv) < 0.62 and xk > -1.1 and xk < 1.35:
				e = 1.0
			return [sdf, e, 0.0, 1.0]
		"diamond":
			var a := R
			var bb := R * 0.62
			var sdf := (absf(u) / a + absf(v) / bb - 1.0) * minf(a, bb) * 0.8
			var e := 0.22
			if u >= 0.0 and v < 0.0:
				e = 0.8
			elif u < 0.0 and v < 0.0:
				e = 0.6
			elif u >= 0.0:
				e = 0.42
			if absf(v) < 0.55 and u > -a * 0.2:
				e = 1.0
			return [sdf, e, 0.0, 1.0]
		"shell":
			var r := sqrt(u * u + v * v)
			var sdf := r - R
			if sdf >= 0.0 and u < 0.0:
				var L := R * 2.2
				if u > -R - L and u < -R + 1.0 and absf(v) <= 0.5:
					var t := (-u - R) / L
					if t < 1.0:
						return [-0.5, 0.9 - 0.35 * t, 0.0, maxf(0.05, 0.8 - 0.8 * t)]
			var e := 1.0 - pow(minf(1.0, Vector2(u - R * 0.28, v).length() / (R * 1.05)), 1.35)
			var sp := 1.0 if R >= 5.0 and Vector2(x + R * 0.34, y + R * 0.34).length() < maxf(0.7, R * 0.14) else 0.0
			return [sdf, e, sp, 1.0]
		"crescent":
			var ro := sqrt(u * u + v * v)
			var ri := Vector2(u + R * 0.42, v + R * 0.1).length()   # 一头厚一头薄，刃口崩了一个小口：是块打磨过的甲壳，不是标准月牙
			var sdf := maxf(ro - R, R * 0.93 - ri)
			var nt := Vector2(u, v).rotated(-0.5)
			sdf = maxf(sdf, (nt.x - 0.76 * R) * 0.75 - absf(nt.y))
			var t := R - ro
			var e := 1.0 - 0.6 * minf(1.0, t / (R * 0.32))
			return [sdf, e, 0.0, 1.0]
	var r0 := sqrt(u * u + v * v)
	return [r0 - R, 1.0 - r0 / R, 0.0, 1.0]


## 比半径长的新弹形：画布要多大（÷ R）
const _EXT := {"petal": 1.3, "needle": 1.8, "glob": 2.15, "nerve": 1.95, "slug": 2.0, "spore": 1.25, "sand": 1.1, "cinder": 1.15, "bead": 1.1, "bubble_ring": 1.15, "splash": 1.95, "pop": 1.5, "ink": 1.3, "scale": 1.4, "star": 1.65, "barb": 1.6, "maw": 1.85, "coral": 1.7, "husk": 1.7, "talon": 1.75, "coral_h": 1.2, "husk_h": 1.7, "talon_h": 1.6, "pearl": 1.05, "roe": 1.05}
const _BOX := {"orb": [1.0, 1.0, 1.0], "snow": [1.0, 1.0, 1.0], "flake": [1.0, 1.0, 1.0], "bubble": [1.0, 1.0, 1.0], "bubble_ring": [1.0, 1.0, 1.0], "drop": [2.1, 1.0, 1.0], "diamond": [1.0, 1.0, 0.62], "shell": [3.2, 1.0, 1.0],
	"crescent": [1.5, 1.0, 1.0], "icicle": [1.44, 1.4, 0.66], "splint": [1.2, 1.4, 0.76], "thorn": [1.15, 1.4, 0.8], "lump": [1.0, 1.0, 1.0], "lava": [1.05, 1.05, 1.05], "twig": [1.3, 1.4, 0.85], "scale": [1.1, 1.4, 0.95], "barb": [1.2, 1.4, 1.25], "maw": [1.3, 1.7, 1.0], "coral": [1.1, 1.65, 1.1], "husk": [1.55, 1.05, 0.95], "talon": [1.2, 1.45, 1.1]}   # [往后, 往前, 半宽] ÷ R；刃片 / 剑气不列（照旧逐格算）
const STAR := [Color8(255, 236, 232), Color8(255, 168, 160), Color8(244, 74, 84), Color8(206, 28, 58), Color8(206, 162, 255), Color8(34, 14, 58)]
## 有几种弹形不跟着这只 Boss 的色带走：黑雪黑身白边；木裂的雪球是白的（他的色带是棘刺的木褐暗红）
const FLAKE := [Color8(235, 242, 250), Color8(200, 212, 228), Color8(92, 98, 120), Color8(48, 50, 66), Color8(20, 20, 30), Color8(226, 236, 246)]
const SNOW_W := [Color8(255, 255, 255), Color8(240, 245, 255), Color8(214, 224, 240), Color8(178, 189, 214), Color8(62, 80, 118), Color8(18, 24, 46)]
## 藤蔓两只：冻土块、断枝（梢头纠缠青绿、古老酒红）、熔岩滴，各是各的颜色
const SOIL := [Color8(238, 244, 250), Color8(148, 110, 78), Color8(108, 77, 54), Color8(76, 53, 40), Color8(48, 34, 29), Color8(20, 13, 12)]
const LAVA := [Color8(255, 250, 214), Color8(255, 214, 104), Color8(255, 146, 44), Color8(214, 66, 22), Color8(96, 24, 16), Color8(34, 8, 8)]
const TWIG := {"vine": [Color8(150, 255, 206), Color8(38, 188, 132), Color8(158, 134, 112), Color8(112, 92, 78), Color8(66, 52, 46), Color8(22, 16, 16)],
	"vine2": [Color8(255, 170, 200), Color8(204, 48, 100), Color8(150, 134, 130), Color8(106, 92, 92), Color8(62, 52, 54), Color8(22, 16, 18)]}
## 也不跟色带走的新弹形（docs/453 §3.1）：黑针黑身冰蓝刃；火炭黑壳红芯；时砂四档金；神经刺白 → 亮青 → 深蓝（原作巢涌者命中那把尖刺的色带）；墨弹白边、蓝身、往后发黑（原作漂移体弹尾和命中的色带）
const NEEDLE := [Color8(255, 255, 255), Color8(206, 238, 255), Color8(116, 206, 250), Color8(46, 74, 106), Color8(14, 20, 34), Color8(6, 12, 24)]
const CINDER := [Color8(255, 240, 196), Color8(255, 168, 92), Color8(226, 66, 44), Color8(112, 32, 28), Color8(52, 22, 24), Color8(20, 6, 8)]
const SAND := [Color8(255, 246, 208), Color8(244, 208, 122), Color8(206, 156, 66), Color8(140, 96, 38), Color8(72, 46, 20), Color8(34, 20, 8)]
const SAND_O := [Color8(255, 255, 255), Color8(246, 212, 130), Color8(244, 208, 122), Color8(206, 156, 66), Color8(140, 96, 38), Color8(34, 20, 8)]   # 圆珠：头一档只给白芯，第二档是外头的光晕，后三档是身子
const NERVE := [Color8(255, 255, 255), Color8(178, 240, 255), Color8(62, 212, 255), Color8(26, 112, 232), Color8(14, 44, 128), Color8(5, 14, 46)]
const INK := [Color8(255, 255, 255), Color8(150, 228, 255), Color8(51, 186, 255), Color8(22, 86, 196), Color8(8, 18, 62), Color8(3, 6, 28)]
## 伊祖米克的三种：群青底，第二档是伞缘的粉（弹整体还是群青，用户 10-28「弹幕颜色统一」）
const IZU_R := [Color8(236, 244, 255), Color8(226, 142, 220), Color8(92, 144, 238), Color8(48, 84, 206), Color8(24, 42, 126), Color8(8, 13, 48)]
## 塑路者：它自己的黑影，骨白的冠、蓝亮边
const MAW := [Color8(255, 246, 238), Color8(150, 188, 255), Color8(82, 126, 240), Color8(40, 60, 132), Color8(18, 24, 58), Color8(6, 8, 24)]
## 接潮三只（docs/448 §24）：白珊瑚带金节；蔑死体黄边紫黑芯；斥亡体亮蓝刃、深蓝身、内侧一线红
const CORAL := [Color8(255, 252, 240), Color8(244, 230, 200), Color8(200, 170, 124), Color8(70, 172, 150), Color8(14, 78, 76), Color8(3, 24, 28)]
const HUSK := [Color8(255, 250, 178), Color8(250, 222, 34), Color8(196, 146, 214), Color8(116, 62, 150), Color8(48, 22, 72), Color8(16, 8, 28)]
const TALON := [Color8(226, 240, 255), Color8(118, 166, 252), Color8(232, 56, 74), Color8(50, 84, 194), Color8(22, 28, 84), Color8(8, 8, 26)]
## 圆弹的色带：头两档只给亮芯（叠弹时芯补在最上层），后三档是身子
const CORAL_O := [Color8(255, 255, 255), Color8(255, 250, 232), Color8(222, 196, 152), Color8(70, 172, 150), Color8(150, 112, 78), Color8(3, 24, 28)]
const MAW_O := [Color8(255, 255, 255), Color8(222, 234, 255), Color8(222, 210, 204), Color8(78, 120, 236), Color8(24, 32, 82), Color8(6, 8, 24)]
const FLAKE_O := [Color8(255, 255, 255), Color8(214, 226, 242), Color8(122, 130, 156), Color8(46, 48, 66), Color8(18, 18, 28), Color8(226, 236, 246)]
const TWIG_O := {"vine": [Color8(240, 255, 248), Color8(70, 214, 158), Color8(158, 134, 112), Color8(112, 92, 78), Color8(62, 48, 42), Color8(22, 16, 16)],
	"vine2": [Color8(255, 240, 246), Color8(226, 70, 120), Color8(150, 134, 130), Color8(106, 92, 92), Color8(58, 48, 50), Color8(22, 16, 18)]}
const HUSK_O := [Color8(255, 255, 255), Color8(255, 246, 190), Color8(250, 214, 34), Color8(132, 74, 170), Color8(62, 28, 92), Color8(16, 8, 28)]
const TALON_O := [Color8(255, 255, 255), Color8(206, 226, 255), Color8(236, 60, 78), Color8(62, 104, 226), Color8(26, 36, 110), Color8(8, 8, 26)]
const UMBRA := [Color8(255, 255, 255), Color8(168, 236, 255), Color8(51, 206, 255), Color8(60, 52, 128), Color8(24, 18, 48), Color8(8, 8, 24)]
func _ramp(t: String, sh: String) -> Array:
	match sh:
		"star4": return STAR
		"flake": return FLAKE
		"snow": return RAMP[t] if t == "will" else SNOW_W
		"lump": return RAMP[t] if t == "knight_boss" else SOIL   # 骑士推出来的浪石：冻住的海水，不是土
		"lava": return LAVA
		"twig": return TWIG.get(t, RAMP[t])
		"needle": return NEEDLE
		"cinder": return CINDER
		"sand": return SAND
		"sand_o": return SAND_O
		"nerve": return NERVE
		"ink": return INK
		"umbra": return UMBRA
		"pearl", "roe", "barb": return IZU_R
		"maw": return MAW
		"coral": return CORAL
		"coral_o", "coral_h": return CORAL_O
		"husk_o", "husk_h": return HUSK_O
		"talon_o", "talon_h": return TALON_O
		"maw_o": return MAW_O
		"twig_o": return TWIG_O.get(t, TWIG_O.vine)
		"flake_o": return FLAKE_O
		"husk": return HUSK
		"talon": return TALON
	return RAMP[t]


## 自己分好了明暗的新弹形：不再描内暗边、不提亮芯（同雪团、冰凌）
const _SELF := {"petal": true, "needle": true, "bead": true, "glob": true, "nerve": true, "slug": true, "bubble": true, "bubble_ring": true, "scale": true, "star": true, "pearl": true, "roe": true, "barb": true, "maw": true, "coral": true, "husk": true, "talon": true, "coral_o": true, "coral_h": true, "husk_o": true, "husk_h": true, "talon_o": true, "talon_h": true, "maw_o": true, "twig_o": true, "flake_o": true}
## 生成一颗弹的像素图（body：弹体 + 柔光晕；core：只有白 / 淡色像素，叠弹时补在最上层）
func _make(t: String, sh: String, R: float, di: int, ph: int) -> Array:
	if sh == "foot":
		return _make_foot(t, R)
	var star: bool = sh == "star4"   # 红身、淡紫一圈、最外面还是深色一圈
	var flake: bool = sh == "flake" or sh == "flake_o"
	var ramp: Array = _ramp(t, sh)
	var ang := TAU * di / DIRS
	var ca := cos(ang)
	var sa := sin(ang)
	var bold: bool = _bold.has(t)
	var slim: bool = sh == "icicle" or sh == "splint" or sh == "thorn" or sh == "twig"   # 冰凌细，里头再描两格暗边就只剩一条芯：只在根上那半截描一格，尖头一直亮到头
	var soft: bool = slim or star or flake or _ROLL.has(sh) or _SELF.has(sh)   # 自己分好了明暗的（冰凌、雪团）：芯不再提亮，光晕收一收；雪团里头不描边，两格暗边一围就成了纽扣
	var dead: bool = _FRAMES.has(sh)   # 溅开的水、破掉的泡：已经不伤人，不描深色外边、不带光晕
	var glow := 0 if dead else (2 if R >= 5.0 else 1) + (1 if bold else 0)
	var mark: bool = not dead and Bal.v("render/enemy_mark", 1.0) > 0.0   # 敌方标记（docs/430）：弹体外一圈 1 美术像素深色外描边，内缘暗边改深主色（不叠成 2 格黑）
	var ext := R * (3.7 if sh == "shell" else (2.3 if sh == "drop" else (1.7 if sh == "crescent" or sh == "edge" else (2.0 if sh == "qi" else (1.5 if slim else float(_EXT.get(sh, 1.0))))))) + glow + 1.5 + (1.0 if mark else 0.0)
	var n := int(ceil(ext)) * 2 + 1
	var c := (n - 1) * 0.5
	var inside := PackedByteArray()
	inside.resize(n * n)
	var info := []
	info.resize(n * n)
	# 弹形外接框（弹体自己的坐标，留 2.1 格边）：框外一定是空的，不用算（长条弹转 16 个方向，方图里大半是空格；逐像素相同）
	var bx: Array = _BOX.get(sh, [])
	var u0 := -INF
	var u1 := INF
	var v1 := INF
	if not bx.is_empty():
		u0 = -float(bx[0]) * R - 2.1
		u1 = float(bx[1]) * R + 2.1
		v1 = float(bx[2]) * R + 2.1
	for py in n:
		for px in n:
			var x := px - c
			var y := py - c
			var u := x * ca + y * sa
			var v := -x * sa + y * ca
			if u < u0 or u > u1 or v > v1 or v < -v1:
				continue
			var s: Array = _shape(sh, u, v, R, x, y, ph)
			info[py * n + px] = s
			var sd: float = s[0]
			var cov := 0.0
			if sd < -1.0:
				cov = 1.0
			elif sd < 1.0:
				for o in [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]:
					var xx: float = x + o.x
					var yy: float = y + o.y
					if float(_shape(sh, xx * ca + yy * sa, -xx * sa + yy * ca, R, xx, yy, ph)[0]) < 0.0:
						cov += 0.25
			inside[py * n + px] = 1 if cov >= 0.5 else 0
	var body := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var core := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var solid := PackedByteArray()
	solid.resize(n * n)
	for py in n:
		for px in n:
			var i := py * n + px
			if inside[i] == 0:
				continue
			var s: Array = info[i]
			var a: float = s[3]
			var edge := false
			if a >= 0.999:
				for d in ([Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)] if bold and not soft else [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]):
					var qx: int = px + d.x
					var qy: int = py + d.y
					if qx < 0 or qy < 0 or qx >= n or qy >= n or inside[qy * n + qx] == 0:
						edge = true
						break
			var col: Color
			var is_core := false
			if edge and dead:
				edge = false
			if edge and (((px - c) * ca + (py - c) * sa) > -0.3 * R if slim else (soft and mark)):
				edge = false
			if edge and sh == "crescent":
				var x := px - c
				var y := py - c
				col = ramp[0] if Vector2(x * ca + y * sa, -x * sa + y * ca).length() > R - 1.3 else ramp[4]
			elif edge:
				col = ramp[4] if mark else ramp[5]
			else:
				var f := (1.0 - clampf(float(s[1]), 0.0, 1.0)) * 4.0
				var idx := mini(4, int(floor(f + 0.32 + 0.36 * BAYER[py % 2][px % 2])))
				if bold and not soft:
					idx = maxi(0, idx - 1)   # 芯亮一档（近白）
				col = ramp[idx]
				if float(s[2]) > 0.8:
					col = ramp[0]
				elif float(s[2]) > 0.3:
					col = ramp[1]
				is_core = col == ramp[0] or col == ramp[1]
			col.a = a
			body.set_pixel(px, py, col)
			if is_core and a >= 0.999:
				core.set_pixel(px, py, col)
			if a >= 0.999 and float(s[0]) != -0.5:
				solid[i] = 1
	# 柔光晕：从实心弹体往外 glow 格，3 档透明度（曳光尾 / 碎光不长光晕）
	var cur := solid
	if mark:
		# 敌方标记：实心弹体外一圈深色（只占弹体外的空格；半透明拖尾格不压），光晕从描边外再长
		var ring := cur.duplicate()
		var dk: Color = ramp[5].lerp(Color(0.02, 0.01, 0.05), 0.6)
		dk.a = 0.95
		if star:
			dk = ramp[4]
		elif flake:
			dk = ramp[5]   # 白边：雪地上黑身子一圈亮边，和飘着的黑雪一眼分开
		for py in n:
			for px in n:
				var i := py * n + px
				if cur[i] == 1 or inside[i] == 1:
					continue
				if (px > 0 and cur[i - 1] == 1) or (px < n - 1 and cur[i + 1] == 1) or (py > 0 and cur[i - n] == 1) or (py < n - 1 and cur[i + n] == 1):
					ring[i] = 1
					body.set_pixel(px, py, dk)
		cur = ring
	var lv := [0.22, 0.1, 0.05] if mark else [0.5, 0.26, 0.12]   # 敌方标记开着时光晕压淡，最外缘读成深色描边
	var main: Color = ramp[3]
	if bold:
		lv = [0.45, 0.22, 0.1] if soft else [0.75, 0.45, 0.2]   # 冰凌、雪团自己就是白的，光晕收一收，挤在一起不糊成一片
		main = ramp[1]   # 浅色光晕：蓝灰雪地上把弹托出来
	for gi in glow:
		var grow := cur.duplicate()
		for py in n:
			for px in n:
				if cur[py * n + px] == 1:
					continue
				if (px > 0 and cur[py * n + px - 1] == 1) or (px < n - 1 and cur[py * n + px + 1] == 1) or (py > 0 and cur[(py - 1) * n + px] == 1) or (py < n - 1 and cur[(py + 1) * n + px] == 1):
					grow[py * n + px] = 1
					if inside[py * n + px] == 0:
						body.set_pixel(px, py, Color(main.r, main.g, main.b, lv[gi]) if not star or gi > 0 else Color(ramp[5], 0.95))
		cur = grow
	return [body, core]


## ---- 图集（每个 Boss 一张；行式装箱，满了翻倍）
const SHAPES := ["orb", "bubble", "bubble_ring", "drop", "diamond", "shell", "crescent", "edge", "qi", "dial", "icicle", "snow", "star4", "flake", "thorn", "lump", "twig", "lava", "splint", "petal", "needle", "umbra", "cinder", "sand", "spore", "bead", "glob", "nerve", "slug", "splash", "pop", "ink", "foot", "scale", "star", "pearl", "roe", "barb", "maw", "coral", "husk", "talon", "coral_o", "coral_h", "husk_o", "husk_h", "talon_o", "talon_h", "maw_o", "twig_o", "flake_o", "sand_o"]
func _key(sh: String, R: float, di: int, ph: int, core: bool) -> int:
	return ((((SHAPES.find(sh) * 1000 + int(round(R * 10.0))) * 32 + di) * 8 + ph) * 2) + (1 if core else 0)   # 整数键（每帧每颗都要查，字符串格式化太慢）


## 预先烘好的图集（用户 12-25「注意这些不要造成额外的性能损耗，如果能预烘焙也可以」）：art/fx/bul/bul_<类型>.png + data/bullet_atlas.json。
## 由 tests/bullet_atlas_test.tscn -- --write 生成（同一套 _make）；改了弹形、色带要重烘，快检 bullet_atlas 逐格比对，过期就报。
## 战斗里只贴图；json 里没有的格才现算补进来（多出来的那几格在图集下面接着排）
const BAKED := "res://data/bullet_atlas.json"
static var _baked = null
var use_baked := true
static func baked() -> Dictionary:
	if _baked == null:
		var j = JSON.parse_string(FileAccess.get_file_as_string(BAKED)) if FileAccess.file_exists(BAKED) else null
		_baked = j if j is Dictionary else {}
	return _baked


func _new_atlas(t: String) -> Dictionary:
	var A := {"img": null, "tex": null, "x": 0, "y": 0, "row": 0, "cells": {}, "dirty": false}
	var B: Dictionary = baked().get(t, {}) if use_baked and Bal.v("render/enemy_mark", 1.0) > 0.0 else {}
	var path := "res://art/fx/bul/bul_%s.png" % t
	if not B.is_empty() and ResourceLoader.exists(path):
		A.tex = load(path)
	if A.tex == null:
		A.img = Image.create(512, 512, false, Image.FORMAT_RGBA8)
		return A
	A.y = int(B.h)
	for c in B.c:   # [弹形, 半径×10, 边长, 方向数, 帧数, 芯有没有, [x, y, …]]（先按帧、再按方向；芯紧跟在弹体后面）
		var xy: Array = c[6]
		var w: float = c[2]
		var i := 0
		for ph in int(c[4]):
			for di in int(c[3]):
				var k: int = _key(c[0], float(c[1]) * 0.1, di, ph, false)
				A.cells[k] = Rect2(xy[i], xy[i + 1], w, w)
				i += 2
				if int(c[5]) > 0:
					A.cells[k + 1] = Rect2(xy[i], xy[i + 1], w, w)
					i += 2
	return A


func _cell(t: String, sh: String, R: float, di: int, ph: int, core: bool, now: bool) -> Rect2:
	var A: Dictionary = _atlas.get(t, {})
	if A.is_empty():
		A = _new_atlas(t)
		_atlas[t] = A
	var k: int = _key(sh, R, di, ph, core)
	if A.cells.has(k):
		return A.cells[k]
	if not now:
		_queue.append([t, sh, R, di, ph])
		return Rect2()
	_build(t, sh, R, di, ph)
	return A.cells.get(k, Rect2())


func _has(t: String, k: int) -> bool:
	var A: Dictionary = _atlas.get(t, {})
	return not A.is_empty() and A.cells.has(k)


func _build(t: String, sh: String, R: float, di: int, ph: int) -> void:
	var A: Dictionary = _atlas[t]
	if A.cells.has(_key(sh, R, di, ph, false)):
		return
	made["%s %s %.1f" % [t, sh, R]] = true
	if A.img == null:   # 烘好的图里缺这一格：取回来接着排
		A.img = (A.tex as Texture2D).get_image()
		if A.img.is_compressed():
			A.img.decompress()
		A.img.convert(Image.FORMAT_RGBA8)
		_drop_tex(A)
	var pair: Array = _make(t, sh, R, di, ph)
	for ci in (1 if _NO_CORE.has(sh) else 2):
		var im: Image = pair[ci]
		var w := im.get_width()
		if int(A.x) + w > A.img.get_width():
			A.x = 0
			A.y = int(A.y) + int(A.row)
			A.row = 0
		while int(A.y) + w > A.img.get_height():
			var big := Image.create(A.img.get_width(), A.img.get_height() * 2, false, Image.FORMAT_RGBA8)
			big.blit_rect(A.img, Rect2i(0, 0, A.img.get_width(), A.img.get_height()), Vector2i.ZERO)
			A.img = big
			_drop_tex(A)
		A.img.blit_rect(im, Rect2i(0, 0, w, w), Vector2i(int(A.x), int(A.y)))
		A.cells[_key(sh, R, di, ph, ci == 1)] = Rect2(int(A.x), int(A.y), w, w)
		A.x = int(A.x) + w
		A.row = maxi(int(A.row), w)
	A.dirty = true


## 每帧最多生成 n 格（Boss 一出场就开始预生成，第一轮弹前基本就绪）
func _drop_tex(A: Dictionary) -> void:
	if A.tex != null:
		_gone[0].append(A.tex)
		A.tex = null


func _pump(n: int) -> void:
	var made := 0
	while made < n and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		var A: Dictionary = _atlas.get(q[0], {})
		if not A.is_empty() and A.cells.has(_key(q[1], q[2], q[3], q[4], false)):
			continue
		_build(q[0], q[1], q[2], q[3], q[4])
		made += 1


## 开着 render/bullet_true_r 时按真实弹半径预排（tests/bullet_size_test --table 量出来的；伊祖米克写放大前的）；没列的 Boss 照旧
const _TRUE_WARM := {"izumik": [6.0, 7.0, 8.0, 9.0, 14.0, 15.0], "ishar": [6.0], "paranoia": [6.0, 7.0, 9.0, 12.0, 21.0], "paranoia2": [6.0, 7.0, 9.0, 12.0, 21.0], "path": [6.0, 7.0, 10.0, 12.0]}
## Boss 出场时预排这只 Boss 会用到的全部格（world 每帧对场上 Boss 调一次，已排过就跳过）
var _warmed := {}
func warm(t: String) -> void:
	if _warmed.has(t) or not RAMP.has(t):
		return
	_warmed[t] = true
	if not _atlas.has(t):
		_atlas[t] = _new_atlas(t)
	for q in needs(t):
		_queue.append([t, q[0], q[1], q[2], q[3]])


## 这一类会用到的全部格 [弹形, 半径, 方向, 第几格]
func needs(t: String, more := []) -> Array:
	var sizes := []
	for r in (_TRUE_WARM.get(t, [6.0, 7.0, 11.0, 13.0]) if _true_r else [6.0, 7.0, 11.0, 13.0]):
		sizes.append(_kind(t, {"r": r, "boss": true, "src_type": t}))
		if t == "izumik":   # 三幕三种弹形
			for kd in IZU:
				sizes.append(_kind(t, {"r": r, "boss": true, "src_type": t, "kind": kd}))
	if t == "immortal":
		sizes = [6.0, 7.0, 11.0, 12.0].map(func(r): return _kind(t, {"r": r, "boss": true, "src_type": t}))
	if t == _mob_t:
		sizes = _mob_sizes()
	for q in _extra.get(t, []):
		sizes.append(_sized(_rounded(q), g.shots.size_k({"boss": not t.begins_with("mob"), "src_type": t})))
	sizes.append_array(more)
	for s in sizes.duplicate():
		if _MIXED.has(s[0]) and float(s[1]) <= 4.0 and not t.begins_with("mob"):
			sizes.append([s[0], float(s[1]) + 1.0])
	for s in sizes.duplicate():   # 没了的时候：碎开的小块、溅开 / 破掉的帧
		if _BREAK.has(s[0]):
			for r in _bits(s[1]):
				sizes.append([_INTO.get(s[0], s[0]), r])
		elif _WET.has(s[0]):
			sizes.append([_WET[s[0]], _fr_r(s[1])])
	var seen := {}
	var out := []
	for s in sizes:
		var sh: String = s[0]
		var R: float = s[1]
		var dirs: int = DIRS if _directional(sh) else 1
		var phs: int = _phases(sh)
		var Rs := [R] if phs > 1 or _directional(sh) else [R, R + 0.4]
		for RR in Rs:
			for di in dirs:
				for ph in phs:
					var k: int = _key(sh, RR, di, ph, false)
					if not seen.has(k):
						seen[k] = true
						out.append([sh, RR, di, ph])
	for f in FOOT:
		out.append(["foot", f, 0, 0])
	return out


## 小怪弹会用到的 [弹形, 半径]
func _mob_sizes() -> Array:
	var o := []
	for kd in MOB:
		o.append(_kind(_mob_t, {"r": 5.0, "kind": kd}))
	o.append(_kind(_mob_t, {"r": 5.0, "kind": "nerve", "vis_k": 1.35}))   # 进阶飘航者
	o.append(_kind(_mob_t, {"r": 5.0}))
	for st in _mob_sh.keys() + MOB_SRC.keys():
		o.append(_kind(_mob_t, {"r": 5.0, "src_type": st}))
	return o


func _tex(t: String) -> Texture2D:
	var A: Dictionary = _atlas.get(t, {})
	if A.is_empty():
		return null
	if A.tex == null:
		A.tex = ImageTexture.create_from_image(A.img)
		A.dirty = false
	elif A.dirty:
		A.tex.update(A.img)
		A.dirty = false
	return A.tex


## ---- 绘制（world._draw_ebullets_lobs_shocks 开头调用）
## pre：调用方已按 `life > 0 and mine(b)` 挑好的弹（world_ebullet_draw 的单遍整理，docs/50 §45）；null = 自己扫 g.ebullets
func draw(w, pre = null) -> void:
	if not _on:
		return
	# 光学观感下世界层受光照 / 暗角压暗：弹体按 HDR 提亮（旧画法的弹也是过曝色），弹在暗处照样亮（Noita 的自发光）
	var hk: float = Bal.v("render/danmaku_v2_hdr", 1.2) if g.optical_on else 1.0
	_mod = Color(hk, hk, hk, 1.0)
	var list: Array = pre if pre != null else []
	var pf: bool = g.prof_on   # --prof 细分（docs/50 §37）
	var t0: int = Time.get_ticks_usec() if pf else 0
	if pre == null:
		for b in g.ebullets:
			if b.life > 0.0 and mine(b):
				list.append(b)
	_step_parts(list)
	if pf: t0 = g.prof_add("bb_parts_step", t0)
	var vr: Rect2 = w.view_rect(48.0)
	w.tb_flush()
	# 先按 Boss 分组：同一组的脚下、弹体都取同一张图集，连着提交就合成一批
	var by_t := {}
	for b in list:
		if not vr.has_point(b.pos):
			continue
		var t0y: String = _ty(b)
		if by_t.has(t0y):
			by_t[t0y].append(b)
		else:
			by_t[t0y] = [b]
	# ① 影子 + 地面光（弹脚下，椭圆；弹幕越密地面越亮）：烘成一格，一颗弹贴一次（原来现画三个椭圆，docs/453 §7）
	var keep_mod: Color = _mod
	var wcv = g.wcv
	var doff: Vector2 = g.draw_off
	_mod = Color.WHITE
	for t in by_t:
		var held: bool = _hold_own.has(t)
		var bs0: Array = by_t[t]
		var ftx: Texture2D = null
		var fc := {}   # 半径 → [格, 画多大, 一半]：同一种弹就那么几种大小，一帧各查一次（docs/50 §54.21）
		var skt: float = g.shots.size_k({"boss": true, "src_type": t})
		for b in bs0:
			if held and float(b.get("hold", 0.0)) > 0.0:
				continue   # 12-02：显形期不画影子 / 地面光（整圈刃波显形时一圈小黑团读成同心圈）
			var fr: float = (float(b.r) + 3.0) * skt - 3.0 if str(b.get("src_type", "")) == t and b.get("boss", false) and not b.has("wv") else g.shots.vis_r(b)   # = shots.vis_r
			var fq = fc.get(fr)
			var at: Vector2 = b.pos
			if fq == null:   # 贴图先取、格后取：格是现补的话，这一颗照旧用补之前的贴图
				ftx = _tex_of(t)
				var frc: Rect2 = _foot(t, fr)
				var fsz: Vector2 = frc.size * PX
				fq = [frc, fsz, fsz * 0.5]
				fc[fr] = fq
				wcv.draw_texture_rect_region(ftx, Rect2(((at - fsz * 0.5) / PX).floor() * PX + doff, fsz), frc, _mod)
				ftx = _tex_of(t)
				continue
			wcv.draw_texture_rect_region(ftx, Rect2(((at - fq[2]) / PX).floor() * PX + doff, fq[1]), fq[0], _mod)
	_mod = keep_mod
	# ② 弹体
	for t in by_t:
		var bs: Array = by_t[t]
		var A: Dictionary = _atlas.get(t, {})
		if A.is_empty():
			A = _new_atlas(t)
			_atlas[t] = A
		var cells: Dictionary = A.cells
		# 先取格（缺格当帧补生成，烘好的图集齐全时没有这回事），再一次性取贴图提交
		var rcs := []
		var cores := []
		var krs := []
		for b in bs:
			var kr = b.get("_bv2k")
			if kr == null or kr.size() < 11:
				kr = _prep(t, b, kr)
			var k: int = kr[5]
			var ph := 0
			match int(kr[3]):
				_M_PULSE:
					if (int(g.t * 10.0) + int(b.get("_bid", 0))) % 4 < 2:
						k = kr[6]   # 芯脉动（两帧交替，pixelfx 逐格感）
				_M_TWO:
					ph = (int(g.t * float(kr[4])) + int(b.get("_bid", 0))) % 2
				_M_MORE:
					ph = _phase(kr[0], b)
			if kr[2]:
				var vel: Vector2 = b.get("vel", Vector2.ZERO)
				var va: float = vel.angle() if vel.length_squared() > 1.0 else float(b.get("_bv2a", (b.get("v0", Vector2.RIGHT) as Vector2).angle()))   # 显形期 vel = 0：朝出发方向
				b["_bv2a"] = va
				ph += posmod(int(round(va / (TAU / DIRS))), DIRS) * 8
			k += ph * 2
			if not cells.has(k):
				_cell(t, kr[0], float(kr[1]) + (0.4 if k == int(kr[6]) and int(kr[3]) == _M_PULSE else 0.0), ph / 8, ph % 8, false, true)
			krs.append(kr)
			rcs.append(cells[k])
			if kr[7]:
				cores.append(cells[k + 1])
			else:
				cores.append(null)
		var tex := _tex(t)
		if tex == null:
			continue
		var submitted: Dictionary = world_atlases if g.wcv == g else top_atlases
		submitted[t] = tex
		var nowt: float = float(g.t)
		var held: bool = _hold_own.has(t)
		var over := []   # 白芯最后统一补一遍（叠弹时不被旁边那颗的暗边盖掉）
		for i in bs.size():
			var b: Dictionary = bs[i]
			var gs: float = _grow(b, nowt) if b.has("_bv2t") else -1.0
			var hold: bool = held and float(b.get("hold", 0.0)) > 0.0
			var dim := false   # calm 的弹显形期整段压暗
			if hold and float(b.get("age", 0.0)) < float(b.hold):
				dim = b.get("calm", false)
				gs = (gs if gs >= 0.0 else 1.0) * (1.0 if dim else 0.75)   # 12-02：显形期（原地排出图案）画小一号、半透明，出发后才是实弹大小；calm 的弹本来就小，再缩花纹就糊了，只画半透明
			var sh: String = krs[i][0]
			var at: Vector2 = (b.pos as Vector2) + (_toss(b, sh) if _TOSS.has(sh) else LIFT)
			if gs < 0.0:   # = _blit
				var rc: Rect2 = rcs[i]
				var sz: Vector2 = rc.size * PX
				wcv.draw_texture_rect_region(tex, Rect2(((at - sz * 0.5) / PX).floor() * PX + doff, sz), rc, _mod)
			else:
				_blit_k(tex, at, rcs[i], gs, lerpf(0.45, 1.0, minf(1.0, gs)) * (0.55 if dim or (gs <= 0.76 and float(b.get("hold", 0.0)) > 0.0) else 1.0))   # 不压的话，长大时冲到 1.12 倍那一帧会亮一下
			if cores[i] != null:
				over.append([b.pos + LIFT, cores[i], gs])
		if over.size() > 1:
			for q in over:
				if q[2] < 0.0:   # = _blit
					var rc: Rect2 = q[1]
					var sz: Vector2 = rc.size * PX
					wcv.draw_texture_rect_region(tex, Rect2(((q[0] - sz * 0.5) / PX).floor() * PX + doff, sz), rc, _mod)
				else:
					_blit_k(tex, q[0], q[1], float(q[2]), lerpf(0.45, 1.0, minf(1.0, float(q[2]))))
	_draw_shards(vr)
	_draw_ghosts(vr)
	if pf: t0 = g.prof_add("bb_bodies", t0)
	# ③ 粒子 + 瞬间闪光帧（tb 合批）
	_draw_parts(w, vr)
	w.tb_flush()
	if pf: g.prof_add("bb_parts_draw", t0)


## 一颗弹第一次画的时候定下来、之后每帧只读：[弹形, 半径, 有没有方向, 怎么换格, 每秒几格, 图集键, 脉动那一格的键, 有没有白芯]
const _M_PULSE := 1
const _M_TWO := 2
const _M_MORE := 3
func _prep(t: String, b: Dictionary, kr) -> Array:
	if kr == null:
		kr = _kind(t, b)   # 弹形 / 半径只看 r、tier、kind，出生后不变：缓存在弹上（纯画面字段）
	kr = [kr[0], kr[1]]
	var sh: String = kr[0]
	var R: float = kr[1]
	var md := 0
	if _PH2.has(sh):
		md = _M_TWO
	elif sh == "crescent" or sh == "flake" or _ROLL.has(sh):
		md = _M_MORE
	elif not _directional(sh):
		md = _M_PULSE
	kr.append_array([_directional(sh), md, float(_PH2.get(sh, 0.0)), _key(sh, R, 0, 0, false), _key(sh, R + 0.4, 0, 0, false), not _NO_CORE.has(sh)])
	# [8] 曳光从弹心往后退多少（世界像素）、[9] 出不出曳光、[10] 照不照亮地面 —— 有自己材料的弹：曳光从弹尾起（不盖在弹身上），圆的
	# 石砂雪团不出曳光（烫的除外）；雪地上不发光的材料不点灯（白地上 44 像素的点光显成一圈浅色圆盘，docs/453 §3）
	var own: bool = _NO_CORE.has(sh) or _WHITE.has(sh)
	var hot: bool = _HOT.has(sh)
	var bk := 0.0
	if own:
		bk = R * float(_BOX[sh][0] if _BOX.has(sh) else 1.0) * PX * 0.9
	elif _true_r and R >= 10.0 and _BOX.has(sh):
		bk = R * float(_BOX[sh][0]) * PX * 0.9
	kr.append_array([bk, bk <= 0.0 or hot or _directional(sh) or _WHITE.has(sh), not (own and not hot and _bold.has(t)) and not b.get("calm", false)])
	b["_bv2k"] = kr
	return kr


## 脚下那一格只备几种大小（世界像素，取不小于判定半径的最近一档）
const FOOT := [4.0, 5.0, 6.0, 7.0, 9.0, 12.0, 16.0, 22.0]
func _foot(t: String, r: float) -> Rect2:
	var q: float = FOOT[-1]
	for f in FOOT:
		if r <= f + 0.01:
			q = f
			break
	return _cell(t, "foot", q, 0, 0, false, true)


func _tex_of(t: String) -> Texture2D:
	var A: Dictionary = _atlas.get(t, {})
	return A.tex if not A.is_empty() and A.tex != null and not A.dirty else _tex(t)


## 影子和地面光：黑椭圆（往下挪一格）上头两层弹色的光；小怪弹只有影子
func _make_foot(t: String, r: float) -> Array:
	var m: Color = RAMP[t][3]
	var mob: bool = t.begins_with("mob")
	var rx: float = r * (1.0 if mob else 2.4) / PX + 2.0
	var n := int(ceil(rx)) * 2 + 1
	var c := (n - 1) * 0.5
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x - c, y - c) * PX
			var o := Color(0, 0, 0, 0)
			if Vector2(p.x, (p.y - 2.0) / 0.45).length() <= r + 1.0:
				o = Color(0, 0, 0, 0.35)
			if not mob:
				if Vector2(p.x, p.y / 0.5).length() <= r * 2.4:
					o = o.blend(Color(m, 0.07))
				if Vector2(p.x, p.y / 0.5).length() <= r * 1.3:
					o = o.blend(Color(minf(1.0, m.r * 1.2), minf(1.0, m.g * 1.2), minf(1.0, m.b * 1.2), 0.1))
			im.set_pixel(x, y, o)
	return [im, im]


## 出现展开缩放：出生 GROW_T 秒内 0.35 → 1.12（前 70%）→ 1；之后返回 -1（照常画）。
## 弹上写了 grow = 用这么多秒长大（整圈弹从 Boss 身子里同一点荡出来时，免得头几帧叠成一朵花）
func _grow(b: Dictionary, nowt: float) -> float:
	var t0 = b.get("_bv2t")
	if t0 == null:
		return -1.0
	var gt: float = b.get("grow", GROW_T)
	var u: float = (nowt - float(t0)) / gt
	if u >= 1.0 or u < 0.0:
		b.erase("_bv2t")
		return -1.0
	return lerpf(0.35 if gt <= GROW_T else 0.12, 1.12, u / 0.7) if u < 0.7 else lerpf(1.12, 1.0, (u - 0.7) / 0.3)


## 按缩放 / 透明度画一格（缩放后仍吸附 2 像素格、最近邻）
func _blit_k(tex: Texture2D, center: Vector2, rc: Rect2, k: float, a: float) -> void:
	var sz: Vector2 = (rc.size * PX * k / PX).round() * PX
	if sz.x < PX or sz.y < PX:
		return
	var tl: Vector2 = ((center - sz * 0.5) / PX).floor() * PX
	g.wcv.draw_texture_rect_region(tex, Rect2(tl + g.draw_off, sz), rc, Color(_mod.r, _mod.g, _mod.b, a))


## 碎开的弹 → 三块小一号的同一种碎块，就地掉下去、弹一下、一块块没掉。
## 比活着的弹暗一截、散得很近：一眼看得出已经不伤人
static func _bits(R: float) -> Array:
	return [clampf(roundf(R) * 0.5, 2.5, 4.0), clampf(roundf(R * 0.8) * 0.5, 2.0, 3.0)]


## 溅开 / 破掉的帧只备三种大小
static func _fr_r(R: float) -> float:
	return 4.5 if R < 5.6 else (7.0 if R < 10.0 else 12.0)


func _draw_shards(vr: Rect2) -> void:
	var keep: Color = _mod
	for q in shards:
		if not vr.has_point(q[3]):
			continue
		var sh: String = q[1]
		var u: float = q[5]
		if _FRAMES.has(sh):
			var fr: int = int(u / float(_FRAMES[sh][1]))
			if fr < int(_FRAMES[sh][0]):
				var rf: Rect2 = _cell(q[0], sh, q[2], 0, fr, false, true)
				_mod = Color(keep.r * 0.9, keep.g * 0.9, keep.b * 0.9)
				_blit(_tex(q[0]), (q[3] as Vector2) + (q[4] as Vector2) * u, rf)
			continue
		var bits: Array = _bits(q[2])
		var cool: float = 1.0 - 0.75 * minf(1.0, u / (SHARD_T * 0.7)) if _HOT.has(sh) else 1.0
		_mod = Color(keep.r * 0.74 * cool, keep.g * 0.74 * cool, keep.b * 0.78 * lerpf(1.0, cool, 0.7))
		if sh == "petal":   # 花瓣不是碎，是散成两小片，轻飘飘地打着旋落
			for i in 2:
				var hp: int = absi(hash(int(q[6]) * 4 + i))
				var fall: float = maxf(0.0, 18.0 - 60.0 * u * (0.7 + 0.5 * i))
				var sw := Vector2((12.0 + float(hp % 16)) * (1.0 if i == 0 else -1.0) * (0.4 + u * 2.0) + 4.0 * sin(u * 14.0 + i), float(hp / 5 % 9) - 4.0)
				var rp: Rect2 = _cell(q[0], sh, bits[i], (int(q[7]) + hp % 7 + int(u * 16.0)) % 16, int(u * 12.0 + i) % 2, false, true)
				_blit(_tex(q[0]), (q[3] as Vector2) + (q[4] as Vector2) * u + sw - Vector2(0, fall), rp)
			continue
		for i in 3:
			var h: int = absi(hash(int(q[6]) * 4 + i))
			if u > SHARD_T * [1.0, 0.7, 0.85][i]:
				continue
			var a: float = TAU * (float(i) / 3.0 + float(h % 100) / 500.0) + float(int(q[6]) % 7)
			var vz: float = 40.0 + float(h % 60)
			var tl: float = (vz + sqrt(vz * vz + 2.0 * 900.0 * 16.0)) / 900.0   # 落地
			var z: float = 16.0 + vz * u - 450.0 * u * u if u < tl else maxf(0.0, 56.0 * (u - tl) - 450.0 * (u - tl) * (u - tl))
			var go: float = minf(u, tl) + 0.35 * clampf(u - tl, 0.0, 0.12)
			var rc: Rect2 = _cell(q[0], sh, bits[0 if i == 0 else 1], (int(q[7]) + h % 5 - 2 + 16) % 16 if _directional(sh) else 0, 0 if _directional(sh) else (h / 3 + int(minf(u, tl) * 14.0)) % _phases(sh), false, true)
			var tex := _tex(q[0])
			if tex == null:
				continue
			var off := Vector2(cos(a), sin(a) * 0.72) * (float(q[2]) * 0.9 + (34.0 + float(h / 7 % 40)) * go)
			_blit(tex, (q[3] as Vector2) + (q[4] as Vector2) * go + off - Vector2(0, z), rc)
	_mod = keep


## 消失余影：弹体原样按自己的方向继续滑一点、缩小 / 放大并淡出（GHOST 0.1–0.15 秒）
func _draw_ghosts(vr: Rect2) -> void:
	var keep: Color = _mod
	var edge: bool = Edge.on
	if edge:   # 退场的一律只缩不放、压暗、不带白芯，透明度分四级：一眼看得出已经不伤人
		_mod = Color(keep.r * 0.74, keep.g * 0.74, keep.b * 0.78)
	for gh in ghosts:
		var t: String = gh[0]
		var A: Dictionary = _atlas.get(t, {})
		if A.is_empty() or not A.cells.has(int(gh[1])):
			continue
		var p: Vector2 = (gh[3] as Vector2) + LIFT
		if not vr.has_point(p):
			continue
		var tex := _tex(t)
		if tex == null:
			continue
		var u: float = clampf(float(gh[5]) / float(gh[6]), 0.0, 1.0)
		var k: float = lerpf(1.0, float(gh[7]), u)
		var a: float = (1.0 - u) * (1.0 - u * 0.4)
		if edge:
			_blit_k(tex, p, A.cells[int(gh[1])], lerpf(1.0, minf(float(gh[7]), 0.7), u), Edge.step_of(Edge.OUT_A, u))
			continue
		_blit_k(tex, p, A.cells[int(gh[1])], k, a)
		if int(gh[2]) >= 0 and A.cells.has(int(gh[2])) and u < 0.5:
			_blit_k(tex, p, A.cells[int(gh[2])], k, a * (1.0 - u * 2.0))
	_mod = keep


func _add_ghost(b: Dictionary, reason: String) -> void:
	var kr = b.get("_bv2k")
	if kr == null or kr.size() < 11 or ghosts.size() >= GHOST_CAP:
		return   # 没被本模块画过（显形期走 mid_card 等）：不留余影
	var t: String = _ty(b)
	var sh: String = kr[0]
	var di := 0
	if _directional(sh):
		di = posmod(int(round(float(b.get("_bv2a", 0.0)) / (TAU / DIRS))), DIRS)
	var ph: int = maxi(0, _phase(sh, b))
	var kb: int = _key(sh, float(kr[1]), di, ph, false)
	if not _has(t, kb):
		return
	var kc: int = kb + 1 if not _NO_CORE.has(sh) and _has(t, kb + 1) else -1
	var vel: Vector2 = b.get("vel", Vector2.ZERO)
	if _WET.has(sh):
		if shards.size() < SHARD_CAP:   # 打在身上就在半空溅开，到时限的落到地上才溅
			shards.append([t, _WET[sh], _fr_r(float(kr[1])), b.pos + (LIFT * 0.6 if reason != "expire" or sh.begins_with("bubble") else Vector2.ZERO), vel * 0.1, 0.0, int(b.get("_bid", 0)), 0])
			return
	if _BREAK.has(sh):
		if shards.size() < SHARD_CAP:
			shards.append([t, _INTO.get(sh, sh), float(kr[1]), b.pos, vel * (0.45 if reason == "expire" else 0.15), 0.0, int(b.get("_bid", 0)), di])
			return
	match reason:
		"hit":
			ghosts.append([t, kb, kc, b.pos, vel * 0.15, 0.0, 0.10, 1.35])
		"expire":
			ghosts.append([t, kb, kc, b.pos, vel * 0.6, 0.0, 0.15, 0.55])
		_:
			ghosts.append([t, kb, kc, b.pos, vel * 0.3, 0.0, 0.12, 0.6])


var _mod := Color.WHITE
func _blit(tex: Texture2D, center: Vector2, rc: Rect2) -> void:
	var sz: Vector2 = rc.size * PX
	var tl: Vector2 = ((center - sz * 0.5) / PX).floor() * PX   # 吸附 2 世界像素格：1 特效像素 = 1 美术像素
	g.wcv.draw_texture_rect_region(tex, Rect2(tl + g.draw_off, sz), rc, _mod)


## ---- 粒子
func _emit(t: String, p: Vector2, z: float, v: Vector2, vz: float, life: float, kind: int) -> void:
	if spk != null:
		if spk.count() < (PART_CAP / 2 if _mobile else PART_CAP):
			spk.emit(p, z, v, vz, life, kind, rng.randf() * TAU, t)
		return
	if parts.size() >= (PART_CAP / 2 if _mobile else PART_CAP):
		return
	parts.append([p, z, v, vz, 0.0, life, kind, rng.randf() * TAU, t])


## 曳光从弹心往后退多少（见 _prep）；还没画过第一帧的返回 0
func tail_of(b: Dictionary) -> float:
	var kr = b.get("_bv2k")
	return float(kr[8]) if kr != null and kr.size() > 10 else 0.0


## 出不出曳光。只在 tail_of > 0 时问。圆珠停在原地还没起飞时不出：从弹心冒，堆着会盖住白芯
func pointed(b: Dictionary) -> bool:
	var kr: Array = b["_bv2k"]
	return kr[9] and not (_WHITE.has(kr[0]) and (b.get("vel", Vector2.ZERO) as Vector2).length_squared() < 4.0)


## 照不照亮周围（optical 的点光）
func lit(b: Dictionary) -> bool:
	var kr = b.get("_bv2k")
	return kr == null or kr.size() < 11 or bool(kr[10])


func _step_parts(list: Array) -> void:
	var dt := _dt
	if dt <= 0.0:
		return
	for b in list:
		var t: String = _ty(b)
		if t == _mob_t:
			continue   # 小怪弹不撒粒子（数量多；身后的曳光由 optical_particles 统一出）
		var vel: Vector2 = b.get("vel", Vector2.ZERO)
		var sp := vel.length()
		if sp < 2.0 and b.get("_bv2k") != null and _WHITE.has(b["_bv2k"][0]):
			continue   # 同 pointed：停着的圆珠不撒碎光点
		var u: Vector2 = vel / sp if sp > 1.0 else Vector2.ZERO
		var fk := dt / 0.05   # 发射率按 20 帧 / 秒标定
		var rate: float = (0.6 if float(b.r) <= 6.0 else (1.2 if float(b.r) < 10.0 else 2.0)) * fk * (0.5 if _mobile else 1.0)
		var n := int(rate) + (1 if rng.randf() < rate - int(rate) else 0)
		# 拖尾小点从弹尾边缘出（重弹走得慢，从弹心附近出的话一路盖在弹体上，看着像一根钟表指针）
		var r := 0.0   # 弹的可见半径，要撒的时候才算（大多数帧一颗也不撒）
		var back := 0.0
		if n > 0:
			r = g.shots.vis_r(b)
			back = maxf(r * 0.6, tail_of(b))
		for i in n:
			var j := rng.randfn(0.0, r * 0.35)
			_emit(t, b.pos - u * back + u.orthogonal() * j, 16.0, -vel * 0.12 + Vector2(rng.randfn(0, 14), rng.randfn(0, 14)), rng.randfn(0, 6), rng.randf_range(0.18, 0.45), 0)
		var am: Array = AMB[t]
		if rng.randf() < float(am[1]) * fk * (1.6 if float(b.r) >= 10.0 else 1.0) * (0.5 if _mobile else 1.0):
			if n == 0:
				r = g.shots.vis_r(b)
			var L := rng.randf_range(am[2], am[3])
			var kd: int = KINDS.find(am[0])
			var jp := Vector2(rng.randfn(0, r * 0.5), rng.randfn(0, r * 0.5))
			match str(am[0]):
				"ember":
					_emit(t, b.pos + jp, 16.0, -vel * 0.2 + Vector2(rng.randfn(0, 10), 0), rng.randf_range(25, 55), L, kd)
				"drip":
					_emit(t, b.pos + jp * 0.5, 14.0, vel * 0.1, rng.randf_range(-10, 10), L, kd)
				"bubble":
					_emit(t, b.pos + jp, 16.0, Vector2(rng.randfn(0, 6), 0), rng.randf_range(14, 30), L, kd)
				"foam":
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					_emit(t, b.pos, 16.0, -vel * 0.15 + u.orthogonal() * side * rng.randf_range(40, 80), rng.randf_range(0, 20), L, kd)
				"biolum":
					_emit(t, b.pos + jp * 1.2, 16.0, Vector2(rng.randfn(0, 8), rng.randfn(0, 8)), rng.randf_range(4, 12), L, kd)
				_:
					_emit(t, b.pos + jp * 1.4, 16.0, -vel * (0.05 if am[0] == "glint" else 0.25), 0.0, L, kd)
	if spk != null:
		spk.step(dt, g.world.view_rect(48.0))
		_step_flashes(dt)
		return
	if g.world.wd_new(1):
		_step_parts_fast(dt)
		return
	var keep := []
	for q in parts:
		q[4] = float(q[4]) + dt
		if float(q[4]) >= float(q[5]):
			continue
		var kd: String = KINDS[int(q[6])]
		var f := exp(-float(DRAG[kd]) * dt)
		var v: Vector2 = q[2] * f
		var gr := 0.0
		match kd:
			"spark", "debris":
				gr = GRAV
			"drip":
				gr = GRAV * 0.9
			"ember":
				gr = -20.0
			"bubble":
				gr = -8.0
				v.x = 10.0 * sin(float(q[4]) * 9.0 + float(q[7]))
		q[3] = float(q[3]) - gr * dt
		q[0] = (q[0] as Vector2) + v * dt
		q[1] = float(q[1]) + float(q[3]) * dt
		q[2] = v
		if float(q[1]) <= 0.0 and kd in ["spark", "debris", "drip"]:
			q[1] = 0.0
			q[3] = 0.0
			q[2] = v * 0.2   # 落地停住，在地上熄灭
			if kd == "drip" and float(q[4]) < float(q[5]) - 0.15:
				for s in [-1.0, 1.0]:
					keep.append([(q[0] as Vector2) + Vector2(s * 2.0, 0), 0.5, Vector2(s * 25.0, 0), 30.0, 0.0, 0.18, KINDS.find("spark"), 0.0, q[8]])
				continue
		keep.append(q)
	parts = keep
	var fk := []
	for fl in flashes:
		fl[3] = float(fl[3]) + dt
		if float(fl[3]) < 0.25:
			fk.append(fl)
	flashes = fk


## 粒子推进的快速写法（docs/319 §22 ①）：同 _step_parts 后半段逐项同一算式、同一顺序（不抽随机数），
## 只是按种类序号查表（阻力衰减每帧每种算一次 exp，同一表达式），不再每粒查字符串字典、建临时数组
const _K_EMBER := 5
const _K_BUBBLE := 6
const _K_DRIP := 7
const _K_SPARK := 8
const _K_DEBRIS := 9
func _step_parts_fast(dt: float) -> void:
	var fk_kind := PackedFloat64Array()
	fk_kind.resize(KINDS.size())
	for i in KINDS.size():
		fk_kind[i] = exp(-float(DRAG[KINDS[i]]) * dt)
	var keep := []
	for q in parts:
		var age: float = float(q[4]) + dt
		q[4] = age
		if age >= float(q[5]):
			continue
		var ki: int = int(q[6])
		var v: Vector2 = q[2] * fk_kind[ki]
		var gr := 0.0
		if ki == _K_SPARK or ki == _K_DEBRIS:
			gr = GRAV
		elif ki == _K_DRIP:
			gr = GRAV * 0.9
		elif ki == _K_EMBER:
			gr = -20.0
		elif ki == _K_BUBBLE:
			gr = -8.0
			v.x = 10.0 * sin(age * 9.0 + float(q[7]))
		q[3] = float(q[3]) - gr * dt
		q[0] = (q[0] as Vector2) + v * dt
		q[1] = float(q[1]) + float(q[3]) * dt
		q[2] = v
		if float(q[1]) <= 0.0 and (ki == _K_SPARK or ki == _K_DEBRIS or ki == _K_DRIP):
			q[1] = 0.0
			q[3] = 0.0
			q[2] = v * 0.2   # 落地停住，在地上熄灭
			if ki == _K_DRIP and age < float(q[5]) - 0.15:
				for s in [-1.0, 1.0]:
					keep.append([(q[0] as Vector2) + Vector2(s * 2.0, 0), 0.5, Vector2(s * 25.0, 0), 30.0, 0.0, 0.18, _K_SPARK, 0.0, q[8]])
				continue
		keep.append(q)
	parts = keep
	_step_flashes(dt)


func _step_flashes(dt: float) -> void:
	var fk := []
	for fl in flashes:
		fl[3] = float(fl[3]) + dt
		if float(fl[3]) < 0.25:
			fk.append(fl)
	flashes = fk


func _rc(t: String, k: float) -> Color:
	var ramp: Array = RAMP[t]
	return ramp[mini(4, int(clampf(k, 0.0, 0.999) * 5.0))]


func _px(w, p: Vector2, c: Color) -> void:
	var a := (p / PX).floor() * PX
	w.tb_quad(a, a + Vector2(PX, 0), a + Vector2(PX, PX), a + Vector2(0, PX), c)


func _draw_parts(w, vr: Rect2) -> void:
	if spk != null:
		spk.draw(w._tbb, vr)
	elif g.world.wd_new(1):
		if g.opt_old & 274877906944:   # OPT_BBPART（仅 --optab 对照）
			_draw_parts_fast(w, vr)
		else:
			_draw_parts_pk(w, vr)
	else:
		_draw_parts_old(w, vr)
	_draw_flashes(w, vr)


## 粒子绘制的快速写法（docs/319 §22 ①）：同 _draw_parts_old 逐粒同一判定、同一颜色算式、同一闪烁抽样次序（只有 trail / spark / debris / mote 抽 rng），
## 方块直接进 world 的三角形批（同 tb_quad 的顶点与次序），按种类序号分支，不再每粒建临时数组、查字符串
const _FLICK := [true, false, true, false, false, false, false, false, true, true]   # KINDS 序号：trail / mote / spark / debris 闪烁
const _K_GLINT := 3
const _K_BIOLUM := 4
func _draw_parts_fast(w, vr: Rect2) -> void:
	var tb = w._tbb
	var dx := Vector2(PX, 0)
	var dy := Vector2(0, PX)
	var dxy := Vector2(PX, PX)
	for q in parts:
		var p: Vector2 = (q[0] as Vector2) + Vector2(0, -float(q[1]))
		if not vr.has_point(p):
			continue
		var ki: int = int(q[6])
		var ka: float = float(q[4]) / float(q[5])
		if _FLICK[ki] and rng.randf() < 0.18:
			continue   # 闪烁
		var ramp: Array = RAMP[q[8]]
		var c: Color
		var hdr := 1.0
		if ki == _K_BIOLUM:
			var a := 0.5 + 0.5 * sin(float(q[4]) * 7.0 + float(q[7]))
			c = ramp[1] if a > 0.6 else ramp[2]
			c.a = (0.4 + 0.6 * a) * (1.0 - ka)
			hdr = 1.3
		elif ki == _K_EMBER:
			c = ramp[mini(4, int(clampf(0.25 + ka * 0.75, 0.0, 0.999) * 5.0))]
			c.a = clampf(1.2 - ka, 0.0, 1.0)
			hdr = 2.0
		elif ki == _K_BUBBLE:
			c = ramp[1]
			c.a = 0.8 * (1.0 - ka)
		elif ki == _K_GLINT:
			c = ramp[0] if ka < 0.4 else ramp[2]
			c.a = clampf(1.1 - ka, 0.0, 1.0)
			hdr = 2.2
		else:
			c = ramp[mini(4, int(clampf(ka, 0.0, 0.999) * 5.0))]
			c.a = clampf(1.15 - 0.6 * ka, 0.0, 1.0)
			hdr = 2.0
		c = Color(c.r * hdr, c.g * hdr, c.b * hdr, c.a)
		if ki == _K_BUBBLE and ka < 0.7:
			var cb := Color(c.r, c.g, c.b, c.a * 0.7)
			for d in [dx, -dx, dy, -dy]:
				var a2: Vector2 = ((p + d) / PX).floor() * PX
				tb.quad(a2, a2 + dx, a2 + dxy, a2 + dy, cb)
			continue
		var a0: Vector2 = (p / PX).floor() * PX
		tb.quad(a0, a0 + dx, a0 + dxy, a0 + dy, c)
		if ki == _K_GLINT and ka < 0.35:
			var cg := Color(c.r, c.g, c.b, c.a * 0.55)
			for d in [dx, -dx, dy, -dy]:
				var a3: Vector2 = ((p + d) / PX).floor() * PX
				tb.quad(a3, a3 + dx, a3 + dxy, a3 + dy, cg)


## 直写顶点版（docs/50 §45，12-01；萨米利刃 / 游荡者弹的余烬尾焰走这里）：同 _draw_parts_fast 逐粒同一判定 / 颜色 / 抽样次序，
## 方块顶点与颜色按下标直接写进本地 Packed 数组（不再每个方块建临时数组、查填色缓存），整段一次追加进 world 批，顶点与次序同 tb.quad。
## OPT_BBPART 置位（仅 --optab 对照）走 _draw_parts_fast
func _draw_parts_pk(w, vr: Rect2) -> void:
	var tb = w._tbb
	var P := PackedVector2Array()
	var C := PackedColorArray()
	P.resize(parts.size() * 6 + 30)
	C.resize(P.size())
	var n := 0
	var dx := Vector2(PX, 0)
	var dy := Vector2(0, PX)
	var dxy := Vector2(PX, PX)
	for q in parts:
		var p: Vector2 = (q[0] as Vector2) + Vector2(0, -float(q[1]))
		if not vr.has_point(p):
			continue
		if n + 30 > P.size():
			P.resize(P.size() * 2 + 60)
			C.resize(P.size())
		var ki: int = int(q[6])
		var ka: float = float(q[4]) / float(q[5])
		if _FLICK[ki] and rng.randf() < 0.18:
			continue   # 闪烁
		var ramp: Array = RAMP[q[8]]
		var c: Color
		var hdr := 1.0
		if ki == _K_BIOLUM:
			var a := 0.5 + 0.5 * sin(float(q[4]) * 7.0 + float(q[7]))
			c = ramp[1] if a > 0.6 else ramp[2]
			c.a = (0.4 + 0.6 * a) * (1.0 - ka)
			hdr = 1.3
		elif ki == _K_EMBER:
			c = ramp[mini(4, int(clampf(0.25 + ka * 0.75, 0.0, 0.999) * 5.0))]
			c.a = clampf(1.2 - ka, 0.0, 1.0)
			hdr = 2.0
		elif ki == _K_BUBBLE:
			c = ramp[1]
			c.a = 0.8 * (1.0 - ka)
		elif ki == _K_GLINT:
			c = ramp[0] if ka < 0.4 else ramp[2]
			c.a = clampf(1.1 - ka, 0.0, 1.0)
			hdr = 2.2
		else:
			c = ramp[mini(4, int(clampf(ka, 0.0, 0.999) * 5.0))]
			c.a = clampf(1.15 - 0.6 * ka, 0.0, 1.0)
			hdr = 2.0
		c = Color(c.r * hdr, c.g * hdr, c.b * hdr, c.a)
		if ki == _K_BUBBLE and ka < 0.7:
			var cb := Color(c.r, c.g, c.b, c.a * 0.7)
			for d in [dx, -dx, dy, -dy]:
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
			continue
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
		if ki == _K_GLINT and ka < 0.35:
			var cg := Color(c.r, c.g, c.b, c.a * 0.55)
			for d in [dx, -dx, dy, -dy]:
				var a3: Vector2 = ((p + d) / PX).floor() * PX
				P[n] = a3
				P[n + 1] = a3 + dx
				P[n + 2] = a3 + dxy
				P[n + 3] = a3
				P[n + 4] = a3 + dxy
				P[n + 5] = a3 + dy
				C[n] = cg
				C[n + 1] = cg
				C[n + 2] = cg
				C[n + 3] = cg
				C[n + 4] = cg
				C[n + 5] = cg
				n += 6
	P.resize(n)
	C.resize(n)
	tb.tris(P, C)


func _draw_parts_old(w, vr: Rect2) -> void:
	for q in parts:
		var p: Vector2 = (q[0] as Vector2) + Vector2(0, -float(q[1]))
		if not vr.has_point(p):
			continue
		var kd: String = KINDS[int(q[6])]
		var ka: float = float(q[4]) / float(q[5])
		if kd in ["trail", "spark", "debris", "mote"] and rng.randf() < 0.18:
			continue   # 闪烁
		var t: String = q[8]
		var ramp: Array = RAMP[t]
		var c: Color
		var hdr := 1.0
		match kd:
			"biolum":
				var a := 0.5 + 0.5 * sin(float(q[4]) * 7.0 + float(q[7]))
				c = ramp[1] if a > 0.6 else ramp[2]
				c.a = (0.4 + 0.6 * a) * (1.0 - ka)
				hdr = 1.3
			"ember":
				c = _rc(t, 0.25 + ka * 0.75)
				c.a = clampf(1.2 - ka, 0.0, 1.0)
				hdr = 2.0
			"bubble":
				c = ramp[1]
				c.a = 0.8 * (1.0 - ka)
			"glint":
				c = ramp[0] if ka < 0.4 else ramp[2]
				c.a = clampf(1.1 - ka, 0.0, 1.0)
				hdr = 2.2
			_:
				c = _rc(t, ka)
				c.a = clampf(1.15 - 0.6 * ka, 0.0, 1.0)
				hdr = 2.0
		c = Color(c.r * hdr, c.g * hdr, c.b * hdr, c.a)
		if kd == "bubble" and ka < 0.7:
			for d in [Vector2(PX, 0), Vector2(-PX, 0), Vector2(0, PX), Vector2(0, -PX)]:
				_px(w, p + d, Color(c.r, c.g, c.b, c.a * 0.7))
			continue
		_px(w, p, c)
		if kd == "glint" and ka < 0.35:
			for d in [Vector2(PX, 0), Vector2(-PX, 0), Vector2(0, PX), Vector2(0, -PX)]:
				_px(w, p + d, Color(c.r, c.g, c.b, c.a * 0.55))



## 瞬间闪光帧（逐格，5 帧 0.25 秒）：发射四芒星 / 消弹六片碎光 / 命中破环
func _draw_flashes(w, vr: Rect2) -> void:
	for fl in flashes:
		var t: String = fl[0]
		var ramp: Array = RAMP[t]
		var fr: int = mini(4, int(float(fl[3]) / 0.05))
		var c0: Vector2 = fl[2]
		if not vr.has_point(c0):
			continue
		var kk := fr / 4.0
		match str(fl[1]):
			"fire":
				# 12-25 改：原来是个四芒十字，一排弹同时出来就是一排星星。现在是一小团亮，顺着飞的方向崩出几粒
				var fa: float = fl[4]
				if fr < 2:
					var br: float = 2.6 - fr * 1.2
					for yy in range(-3, 4):
						for xx in range(-3, 4):
							var dd := Vector2(xx, yy).rotated(-fa) / Vector2(1.5, 0.85)
							if dd.length() <= br:
								var tone: Color = ramp[0] if dd.length() < br * 0.6 else ramp[2]
								_px(w, c0 + Vector2(xx, yy) * PX, Color(tone.r * 1.4, tone.g * 1.4, tone.b * 1.4))
				if fr < 4:
					for j in 5:
						var h: int = absi(hash(Vector3i(int(c0.x), int(c0.y), j)))
						var a: float = fa + float(h % 100) / 50.0 - 1.0
						_px(w, c0 + Vector2(cos(a), sin(a) * 0.8) * (2.0 + float(fr) * (1.4 + float(h / 100 % 100) / 60.0)) * PX, ramp[1] if fr < 2 else ramp[3])
			"cancel":
				if fr == 0:
					for yy in range(-3, 4):
						for xx in range(-3, 4):
							if xx * xx + yy * yy <= 9:
								_px(w, c0 + Vector2(xx, yy) * PX, ramp[0] if xx * xx + yy * yy <= 4 else ramp[2])
				for j in 6:
					var a := j * TAU / 6.0 + fr * 0.35
					var pp := c0 + Vector2(cos(a), sin(a)) * (2.0 + fr * 2.4) * PX
					if fr < 4:
						_px(w, pp, Color(ramp[0].r * 1.4, ramp[0].g * 1.4, ramp[0].b * 1.4) if fr < 2 else ramp[1])
						_px(w, pp + Vector2(cos(a + 1.57), sin(a + 1.57)) * PX, ramp[2])
			"hit":
				var rr := 2.0 + fr * 2.2
				var segs := 16
				for j in segs:
					var a := j * TAU / segs
					if fr == 0:
						_px(w, c0 + Vector2(cos(a), sin(a) * 0.8) * 2.0 * PX, ramp[0])
					elif fr < 4:
						_px(w, c0 + Vector2(cos(a), sin(a) * 0.8) * rr * PX, ramp[2] if fr < 2 else ramp[3])


## ---- bullet_fx 钩子：这几个 Boss 的弹出现 / 消失由本模块画（返回 true = 旧的通用出现 / 消失画面不画）
func _on_spawn(b: Dictionary, p: Vector2) -> bool:
	if b.has("wv"):
		return true   # 12-03：萨米弧形刃组（wv）由主题整道画，出现闪光 / 消失余影不逐颗出（否则一串小月牙）；true = 通用画法也不出
	if not _on:
		return false
	var t: String = _ty(b)
	if t == _mob_t and not mine(b):
		return false
	warm(t)
	b["_bv2t"] = float(g.t)   # 出现展开（draw 里 _grow）
	var vel: Vector2 = b.get("vel", b.get("v0", Vector2.ZERO))
	if b.get("mc", false) and float(b.get("hold", 0.0)) > 0.0:
		vel = b.get("v0", vel)
		if t == "path" and _hold_own.has(t):
			return true   # 还在地里没钻出来，裂口由 path_canon 画
	var a := vel.angle()
	# 闪光帧：同一处 0.1 秒内只放一个（整圈齐射不叠成白团）；calm 的弹成簇落在地上慢慢长出来（hold > 0），不放：一颗一个十字，排开就是一张网格
	var near: bool = b.get("calm", false) and float(b.get("hold", 0.0)) > 0.0
	for fl in flashes:
		if float(fl[3]) < 0.1 and (fl[2] as Vector2).distance_squared_to(p) < 24.0 * 24.0:
			near = true
			break
	if not near and _flash_n < (2 if t == _mob_t else 4):
		_flash_n += 1
		flashes.append([t, "fire", p, 0.0, a])
	if t == _mob_t:
		return true
	for i in (1 if near else 3):
		var aa := a + rng.randfn(0.0, 0.5)
		var v := rng.randf_range(90.0, 200.0)
		_emit(t, b.pos, 16.0, Vector2(cos(aa), sin(aa) * 0.7) * v, rng.randf_range(20.0, 90.0), rng.randf_range(0.35, 0.7), KINDS.find("spark"))
	return true


func _on_die(b: Dictionary, reason: String, p: Vector2) -> bool:
	if b.has("wv"):
		return true
	if not _on:
		return false
	var t: String = _ty(b)
	if t == _mob_t:
		if not mine(b):
			return false
		if reason == "hit" and b.get("afx_hit", false) and g.eai != null:
			g.eai.afx.bullet_hit(b, p)
		if reason == "hit" and str(b.get("hit_fx", "")) != "" and g.tex.get(str(b.hit_fx)) != null:
			return true   # 自己有命中帧条
		if str(b.get("kind", "")) == "acid" and (reason == "hit" or reason == "expire"):
			return true   # 酸沫落地已经有溅开的帧条（shot_pool 放 fx_acid_splash）
		_add_ghost(b, reason)
		return true
	_add_ghost(b, reason)
	var brk: bool = b.get("_bv2k") != null and _BREAK.has(b["_bv2k"][0])   # 碎开的掉渣，不是冒火星
	var wet: bool = b.get("_bv2k") != null and _WET.has(b["_bv2k"][0])
	if reason == "expire":   # 到时限：余影淡出 + 两三点火星顺着飞行方向散开（判定已随弹删掉）
		var fv: Vector2 = (b.get("vel", Vector2.ZERO) as Vector2) * 0.35
		for i in 2 + rng.randi() % 2:
			_emit(t, b.pos, 16.0, fv + Vector2(rng.randfn(0, 35), rng.randfn(0, 35)), rng.randf_range(10.0, 40.0), rng.randf_range(0.3, 0.5), KINDS.find("debris" if brk else ("drip" if wet else "ember")))
		return true
	if _flash_n < 8:
		_flash_n += 1
		flashes.append([t, "hit" if reason == "hit" else "cancel", p, 0.0])
	var n := 6 if float(b.get("r", 6.0)) <= 6.0 else 10
	for i in n:
		var a := rng.randf() * TAU
		var v := rng.randf_range(40.0, 150.0)
		_emit(t, b.pos, 16.0, Vector2(cos(a), sin(a) * 0.7) * v, rng.randf_range(30.0, 120.0), rng.randf_range(0.4, 0.9), KINDS.find("debris"))
	return true

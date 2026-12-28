extends RefCounted
## 美术资源加载：优先读取项目外的 art/incoming/（美术新交付的图），没有再用游戏内置的占位图。
## 这样新图放进文件夹后，重新打开游戏就能看到，不需要重新导出。

const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 主题数据路径门面（docs/359 §2）
const CropTex = preload("res://scripts/render/crop_tex.gd")   # 裁透明边的帧条（docs/50 §49）
static var _cache := {}
## 局外读进缓存的贴图（11-08 iPhone 真机：首次进游戏走新手引导开了图鉴，全员动作帧条 / 敌人 / 名册立绘留在缓存里带进对局，开局贴图 442 MB，
## 第二局起没开图鉴 343 MB）。标题页打开时 outrun_track = true，期间 tex / tex_hi 新缓存的名字记进 _outrun；
## 手机网页进局（game._ready → drop_outrun）把不在本局固定名单里的拿掉，贴图在没人引用后释放，局内再要时 tex() 重新读
static var outrun_track := false
## 崩溃前快照（core/crash_box.gd）：进缓存的贴图累计张数与最近几张名字
static var load_n := 0
static var recent_loads := PackedStringArray()
## 上传记账（11-11 docs/332 §4，闪退报告用）：新读入 / 新建贴图按「宽 × 高 × 4」累计字节（白剪影网页按 2 字节），crash_box 每次采样取差；
## up_max 本局最大单张（crash_box.begin 清零；原来整页累计，标题 / 图鉴 / 上一局读过的大图也算进来，11-11 iPhone 报告因此把浊心斯卡蒂、艾丽妮的图记到别的编队头上）；
## up_owner 本局干员专属特效（fx_owner）按干员累计字节，报告里核对有没有读编队外的；big_ev 是 ≥ BIG_EV_B 的读入 / 释放，crash_box 采样时取走写进事件日志。只做整数累加，不读像素
const BIG_EV_B := 524288
static var up_bytes := 0
static var up_max := {}
static var up_owner := {}
static var big_ev: Array = []


static func note_up(name: String, t: Texture2D, bpp := 4) -> void:
	if t == null:
		return
	if t is CropTex:
		t = t.inner
	var w := t.get_width()
	var h := t.get_height()
	var b := w * h * bpp
	up_bytes += b
	if b > int(up_max.get("b", 0)):
		up_max = {"n": name, "w": w, "h": h, "b": b}
	var ow := fx_owner(name)
	if ow != "":
		up_owner[ow] = int(up_owner.get(ow, 0)) + b
	if b >= BIG_EV_B:
		big_ev.append([name, w, h, b, true])
		if big_ev.size() > 40:
			big_ev.pop_front()
		if _upbig < 0:
			_upbig = 1 if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--upbig") else 0
		if _upbig == 1:   # 测试：大图读入时打一行（当时的场景 / 阶段），查编队外特效是谁读的（docs/332 §4）
			var ml := Engine.get_main_loop()
			var sc = (ml as SceneTree).current_scene if ml is SceneTree else null
			print("PF UPBIG %s %dx%d scene=%s phase=%s" % [name, w, h, str(sc.name) if sc != null else "?", str(JavaScriptBridge.eval("window.__syPhase||''", true)) if OS.has_feature("web") else ""])


static var _upbig := -1


static func note_drop(name: String, t, bpp := 4) -> void:
	if not (t is Texture2D):
		return
	var b: int = (t as Texture2D).get_width() * (t as Texture2D).get_height() * bpp
	if b >= BIG_EV_B:
		big_ev.append([name, (t as Texture2D).get_width(), (t as Texture2D).get_height(), b, false])
		if big_ev.size() > 40:
			big_ev.pop_front()
static var _ml := -1          # --memlive（网页测量）：每读一张贴图量一次堆里在用的 MB 与容量，涨了就打印（docs/319 §15）
static var _ml_live := 0
static var _ml_cap := 0
static var _ml_peak := 0
static var _outrun := {}
static var enemy_pixels: Dictionary = {}
static var _enemy_pixels_loaded := false
static var _enemy_pixel_tops: Dictionary = {}

static func enemy_pixel_spec(name: String) -> Dictionary:
	if not _enemy_pixels_loaded:
		_enemy_pixels_loaded = true
		var path := ThemePack.path("enemy_pixels")
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				enemy_pixels = parsed
	return _by_file(enemy_pixels, name)

## 10-23 怪物重画（tools/install_enemy_redraw.py 生成 data/enemy_redraw.json）：帧条真实帧数、攻击出手帧 event_frames、循环时长。
## 没登记的帧条（图鉴旧图、特效）返回 {}，调用方按旧口径
static var _redraw: Dictionary = {}
static var _redraw_loaded := false

static func enemy_redraw(name: String) -> Dictionary:
	if not _redraw_loaded:
		_redraw_loaded = true
		var path := ThemePack.path("enemy_redraw")
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				_redraw = parsed
	return _by_file(_redraw, name)


## 按贴图名查重画表；名字是别名（ALIAS，例如 e_paranoia2 → 文件 e_paranoia_phase2）时按文件名查。
## 10-24 修（docs/137 §7）：原来别名查不到，偏执泡影二阶段 6 帧条按缺省 2 帧切，一「帧」里并排画出 3 只泡影（挨打时的「重影」）
static func _by_file(table: Dictionary, name: String) -> Dictionary:
	var k := name.trim_suffix("_white")
	if table.has(k):
		return table[k]
	return table.get(ALIAS.get(k, ""), {})

## 帧条真实帧数（重画帧条读 enemy_redraw.json，其余用 fallback）
static func enemy_frames(name: String, fallback: int) -> int:
	return int(enemy_redraw(name).get("frames", fallback))

## 循环帧条的每秒帧数 = 帧数 / 原作动画时长；没登记用 fallback
static func enemy_loop_fps(name: String, fallback: float) -> float:
	var r := enemy_redraw(name)
	var d: float = float(r.get("duration", 0.0))
	return float(r.get("frames", 0)) / d if d > 0.0 and int(r.get("frames", 0)) > 0 else fallback

## 走路帧条放一遍该走过多远（世界像素，docs/451 §3 第 8 项，data/enemy_step.json）；没登记 = 0，照原作动画的时长放
static var _step: Dictionary = {}
static var _step_loaded := false

static func enemy_step(name: String) -> float:
	if not _step_loaded:
		_step_loaded = true
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemy_step.json"))
		if parsed is Dictionary:
			_step = parsed
	return float(_step.get(name, 0.0))

## 旧口径（攻击帧条 4 帧：0、1 = 蓄力，2、3 = 出手后）→ 重画帧条（N 帧，出手帧 event_frames[0]）：蓄力段摊到 0..ev-1，出手后摊到 ev..N-1；
## 非攻击类按比例。旧帧数 = 新帧数时原样返回（骑士冲锋 / 突刺等本来就同帧数的不动）
static func enemy_remap_frame(name: String, legacy: int, f: int) -> int:
	var r := enemy_redraw(name)
	var n := int(r.get("frames", 0))
	if n <= 0 or n == legacy or legacy <= 0:
		return f
	var ev := -1
	var evs: Array = r.get("event_frames", [])
	if not evs.is_empty():
		ev = int(evs[0])
	elif r.get("release_frame") != null:
		ev = int(r.release_frame)
	if ev > 0 and legacy >= 2:
		var w: int = maxi(1, legacy / 2)
		if f < w:
			return clampi(int(float(f) * ev / w), 0, ev - 1)
		return clampi(ev + int(float(f - w) * (n - ev) / maxf(1.0, float(legacy - w))), ev, n - 1)
	return clampi(int(float(f) * n / legacy), 0, n - 1)

static func enemy_pixel_anchor(name: String, fallback: Vector2) -> Vector2:
	if not _crop_anc.is_empty():
		var ca = _crop_anc.get(name.trim_suffix("_white"))
		if ca != null:
			return ca
	var spec := enemy_pixel_spec(name)
	var a = spec.get("anchor")
	return Vector2(float(a[0]), float(a[1])) if a is Array and a.size() == 2 else fallback

static func enemy_pixel_scale(name: String) -> float:
	return float(enemy_pixel_spec(name).get("scale", 1.0))

## Native strips retain transparent skeleton space; labels belong above visible pixels.
static func enemy_pixel_top(name: String, texture: Texture2D) -> float:
	var key := str(texture.get_rid())
	if not _enemy_pixel_tops.has(key):
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		_enemy_pixel_tops[key] = image.get_used_rect().position.y
	return texture.get_height() * enemy_pixel_anchor(name, Vector2(0.5, 1.0)).y - float(_enemy_pixel_tops[key])

static var late_log := false   # --perf：开局后才读的贴图逐张打印 TEXLATE（docs/50 §10）

## 载入计时（--loadprof）：标题页离开 / game.gd _ready 各阶段 / 首帧画完打点，首帧后打印 LOADPROF（docs/36 §5）。
## 这里不能用 Cfg：核心契约测试与 --script 工具不带自动加载
static var marks: Array = []
static func mark(n: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__syPhase='建局·%s'" % n, true)   # WASM 堆增长记录的阶段（core/crash_box.gd phase，docs/319 §13）
		memlive("mark:" + n, true)
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--loadprof"):
		marks.append([n, Time.get_ticks_msec()])
	if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--memlog"):
		print("PF MEMSTAGE %s tex=%.1fMB vid=%.1fMB static=%.1fMB" % [n, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, OS.get_static_memory_usage() / 1048576.0])   # docs/50 §30：建局各段的贴图增量；static 只有调试版模板有数（§50）
		if n == "ready_begin":   # 跨局累积（docs/50 §52）：每局开头的对象 / 资源 / 节点 / 孤儿节点数
			print("PF MEMOBJ objs=%d res=%d nodes=%d orphans=%d" % [Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
			if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--leakprobe"):
				load("res://scripts/core/heap_probe.gd").leak_report()

## --memlive（网页测量，docs/319 §15）：堆里实际在用的 MB（engine_patch §7 __syLiveMB）与容量；比上次涨了 ≥ 1 MB（或 always）就打印一行。
## 读贴图之间的其他分配（JSON / 脚本 / 字形）会算在下一次量到的名字上，看「阶段」行分开
static func memlive(what: String, always := false) -> void:
	if _ml < 0:
		_ml = 1 if OS.has_feature("web") and (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--memlive") else 0   # 这个三元写法测量副本会改成直接读（perf_web.py ARGS_RE）
		if _ml == 1:
			JavaScriptBridge.eval("window.__syGrowStack=1", true)   # 扩容时记调用栈（engine_patch §3，docs/50 §51）
	if _ml == 0:
		return
	var r = JavaScriptBridge.eval("(function(){var l=window.__syLiveMB?window.__syLiveMB():-1;return l+','+(window.__syWasm?window.__syWasm.buffer.byteLength>>>20:0)})()", true)
	var p := str(r).split(",")
	if p.size() < 2:
		return
	var live := int(p[0])
	var cap := int(p[1])
	var stv := OS.get_static_memory_usage()   # 调试版模板才有（引擎记账），发布版 0 不打
	var pkv := OS.get_static_memory_peak_usage()
	if always or live >= _ml_live + 1 or cap != _ml_cap or pkv >= _ml_peak + 1048576:   # 记账峰值涨了也打（找编译临时峰值，docs/50 §51）
		_ml_peak = pkv
		print("PF MEMLIVE %s live=%d (%+d) cap=%d%s%s" % [what, live, live - _ml_live, cap, (" static=%.1f peak=%.1f" % [stv / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0]) if stv > 0 else "", "  ← 容量涨" if cap != _ml_cap and _ml_cap > 0 else ""])
		_ml_live = live   # 只在打印时换基准：一张一张的小涨累计到 1 MB 也会报
	_ml_cap = cap


## 美术交付用旧文件名时的对应关系（新名 -> incoming 里的文件名）
const ALIAS := {
	"e_bone": "drifter", "e_slider": "dart", "e_stone": "crawler", "e_pocket": "shell",
	"e_paranoia2": "e_paranoia_phase2", "e_paranoia2_move": "e_paranoia_phase2_move",
	# 藏品图标按原作编号命名（docs/11）；代码里仍用旧 id 的护盾藏品先做对照
	"relic_sh_base": "relic_118", "relic_sh_count": "relic_199", "relic_sh_fast": "relic_15",
	"relic_sh_burst": "relic_100", "relic_sh_plate": "relic_200", "relic_sh_ring": "relic_202",
	"e_sami_lion_ride_attack": "e_sami_lion_ride_cast",   # 路加骑着狮子没有单独的攻击条：没点名动作的招就握一下拳
}


## 别名对应的文件名，带 @1x / @2x 后缀也认（10-24：被 @2x 遮蔽的 1x 基础条删掉后，e_paranoia2 只剩 e_paranoia_phase2@2x，
## 原来只按基础名查别名，tex 先试的 e_paranoia2@2x 落空 → 泡影二阶段整只画不出、加密包校验 alias 失败）
static func _alias_file(name: String) -> String:
	if ALIAS.has(name):
		return ALIAS[name]
	for suf in ["@2x", "@1x"]:
		if name.ends_with(suf) and ALIAS.has(name.trim_suffix(suf)):
			return ALIAS[name.trim_suffix(suf)] + suf
	return ""


## 运行时贴图索引（docs/189 §6.1）：game/art/index.json 由 tools/asset_index.py 生成，贴图名（含 @1x / @2x、
## "portraits/" / "optical_fx/" 前缀）→ res:// 路径。运行时贴图全在 game/art 里、由 Godot 导入，按索引读导入后的贴图；
## 10-28 迁移完成后不再读项目外的 art/incoming（那里只是收货区）
const INDEX_PATH := "res://art/index.json"
static var _index = null


static func _indexed(name: String) -> String:
	if _index == null:
		_index = {}
		var f := FileAccess.open(INDEX_PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_index = d
	var p: String = _index.get(name, "")
	if p == "":
		var al := _alias_file(name)
		if al != "":
			p = _index.get(al, "")
	return p


## 名字（含别名）→ 索引里的导入贴图路径；没有返回 ""。包里只有 .import 与导入后的贴图、没有原始 PNG，
## 一律用 ResourceLoader 读（2026-09-26 网页版查到：Image.load_from_file 读不到包内原图）
static func _packed_path(name: String) -> String:
	var ix := _indexed(name)
	return ix if ix != "" and ResourceLoader.exists(ix) else ""


## 编辑器里直接跑（tools/godot_runner、快检）时导入贴图的源 PNG 还在磁盘上：法线预热线程读它（线程里不碰 RenderingServer），
## 法线缓存键按它的大小 + 修改时间算（改了图就失效）。导出包里没有源 PNG，返回 ""
static func _disk_source(path: String) -> String:
	if not path.begins_with("res://") or not OS.has_feature("editor"):
		return ""
	var g := ProjectSettings.globalize_path(path)
	return g if FileAccess.file_exists(g) else ""


## 有没有交付的图（基础名或 @2x，game/art 索引里）。10-24 起被 @2x 遮蔽的 1x 基础帧条已删（docs/131 §1.3），
## 只查基础名会让敌人白闪 / _emit 发光层 / 落脚锚点误判为「没有新图」
static func has_override(name: String) -> bool:
	for n in [name, name + "@2x"]:
		if _packed_path(n) != "":
			return true
	return false


## 是否为贴图生成法线图（2D 法线光照）；由 game.gd 按 Cfg.normal_maps 在加载前设置
static var normal_maps := false
## 高清贴图：art/incoming/<name>@2x.png 存在时优先使用，像素密度 2 倍（96px 画 48px 的内容），
## 绘制时倍率减半，锚点 / 判定 / 帧数都不变。_hires 按名字记倍数，_hires_rid 按贴图记倍数。
## 是否启用 @2x 高清贴图。人物以 96px 为标准（art/incoming/squad_2x_handoff.md）：
## 水月、博士与具名编队全员都有 @2x；没有 @2x 的贴图（旧预备干员、敌人）继续用原图。
const USE_HIRES := true
static var _hires := {}
static var _hires_rid := {}
## 干员 1 倍帧条（10-23 用户定「1 倍，整套替换」，docs/128）：art/incoming/<name>@1x.png 存在且 render/op_1x 开着时优先于 @2x，
## 像素密度 1（1 美术像素 = 1 贴图像素，与怪物同密度），锚点 / 帧数 / 判定与 @2x 版相同。由 tools/op_1x/make_op_1x.py 生成：
## 待机 / 跑步 / 普攻 / 移动攻击从原作 Spine 逐部件 1 倍像素化，其余帧条由 @2x 2×2 合并 + 本人调色板
static var _op1x := -1
## 界面立绘读 @2x 精细版（10-23 用户「选人和图鉴放之前的精细版，演示用粗糙版」）：选人 / 图鉴立绘 / 招募卡等界面位
## 用 tex_hi / hi_of 取同名 @2x（op_1x 关或没有 @2x 时同 tex）；局内战斗与图鉴动作演示照旧走 tex（1 倍）
static var _name_rid := {}
static func tex_hi(name: String, keep_cached := true) -> Texture2D:
	var key := "#hi:" + name
	if _cache.has(key) and (keep_cached or _cache[key] != null):
		return _cache[key]
	var t: Texture2D = null
	if op_1x_on() and _packed_path(name + "@1x") != "":
		var q2 := _packed_path(name + "@2x")
		if q2 != "":
			t = load(q2)
		if t != null:
			# 临时立绘随界面释放，倍率跟着贴图，免得反复进出留下旧 RID。
			var dens := 2.0
			# 界面立绘不走 CropTex（12-02 协调人，docs/50 §49）：静止立绘按固定非整数倍放大，个别列会取到相邻纹素，违反像素一致
			var cr: Texture2D = web_crop_strip(t)   # 超限的界面立绘先对称裁掉每帧左右透明边（保住 @2x 和全部帧），裁完仍超限才减半
			if cr != null:
				t = cr
			else:
				var fit: Array = web_fit(t, dens)
				t = fit[0]
				dens = fit[1]
			t.set_meta(&"_ui_density", dens)
	if t == null:
		t = tex(name, keep_cached)
		if t == null and not keep_cached and not op_1x_on() and _packed_path(name + "@1x") != "":
			t = tex(name + "@1x", keep_cached)   # 仅有一倍条的界面图也能显示
	if keep_cached:
		_cache[key] = t
		if outrun_track:
			_outrun[key] = true
	return t


## tex_hi 会去读的那个文件（查找顺序同 tex_hi）
static func hi_path(name: String) -> String:
	var q2: String = _packed_path(name + "@2x") if op_1x_on() and _packed_path(name + "@1x") != "" else ""
	return q2 if q2 != "" else first_path(name)


## 已载入贴图（tex 取到的）换成同名的界面精细版；不认识的原样返回
static func hi_of(t: Texture2D) -> Texture2D:
	if t == null:
		return null
	var n: String = _name_rid.get(tkey(t), "")
	return tex_hi(n) if n != "" else t


static func op_1x_on() -> bool:
	if _op1x < 0:
		var Bal = load("res://scripts/core/balance.gd")
		_op1x = 1 if Bal == null or Bal.v("render/op_1x", 1.0) > 0.0 else 0
	return _op1x == 1
## 不做法线的贴图前缀（地面 / 特效 / UI 图标：做了反而奇怪）
const NO_NORMAL_PREFIX := ["tiles", "terrain_", "fx_", "proj_", "relic_", "growth_", "skill_", "evo_", "weapon_", "light", "shadow", "slash", "title_", "ebullet", "drone_bullet", "drone_laser", "portraits/"]

# ------------------------------------------------------------------ 普通 / 精英怪「祛雾」（用户 10-14「别的几个怪物可以祛雾拉高一点，不要显得雾蒙蒙的」）
## 量过（build/enemy_pop/，tools 口径同 art_lint tone）：Codex 重画的 18 种普通 / 精英怪色板最暗一阶都在 luma 46–59/255（描边除外），
## 近黑 0%、HSL 饱和 0.13–0.49，没有暗部锚点，在暗地面 / 图鉴暗卡上整体发闷；图鉴格子只是原图直贴再乘后期亮度 ×1.05，不是渲染层压暗。
## 所以在**载入贴图时**把漫反射像素烘一遍：黑位下压 black（减掉再拉伸）→ 以中灰 0.5 为轴拉对比 contrast → 饱和度增量 sat，
## 等价于 Image.adjust_bcs(B, C, S)：B = 1/(1+black)，C = contrast×(1+black)/(1−black)，S = 1+sat（原生循环，18 种约 70 条帧条几毫秒）。
## 图鉴格子 / 展示台 / 实机演示 / 局内（图集与原路径）拿到的是同一份像素，逐帧零开销，不进画法缓存签名（docs/50 §9.9）；
## 受击白闪（白剪影只看 alpha）、法线图（只看 alpha）、描边 #080E18（近黑，黑位下压后仍近黑）、精英暖橙标识（高饱和，只更饱和）不受影响。
## 名单 = D.ENEMIES 里非 Boss、非骑士（e_donqe）的帧条本体（同 world.build_enemy_atlas 的入集规则），后缀同图集 + Game.ENEMY_SUFFIXES；
## 干员 / 召唤物 / Boss / 特效 / 弹道不在名单。旋钮（balance.json，--bal= 可覆盖）：
##   常开（总开关 render/enemy_pop 10-29 已删；要关就把下面三个旋钮设成 0 / 1 / 0）
##   render/enemy_pop_black  黑位（缺省 0.10）     render/enemy_pop_contrast  对比（缺省 1.35）     render/enemy_pop_sat  饱和度增量（缺省 0.3）
##   档位对照（build/enemy_pop/levels_*.png）：轻 0.06/1.2/0.2 差别太轻；中 0.10/1.35/0.30（缺省）明显去雾、最暗一阶 luma≈12 仍与描边分得开；
##   强 0.14/1.5/0.4 最暗一阶压到 luma≈2 和描边合成一团（塑路者分形 / 奠基者成黑块）
const POP_SUFFIXES := ["", "_feign", "_dormant", "_awaken", "_enraged", "_swell", "_move", "_attack", "_charge", "_death", "_slash", "_reload", "_rooting", "_melee"]
static var _pop_ready := false
static var _pop_names: Dictionary = {}
static var _pop_bcs := Vector3.ZERO   # adjust_bcs 的 (brightness, contrast, saturation)；ZERO = 关
static var pop_ms := 0.0              # 本进程烘像素累计毫秒（--atlasinfo / --loadprof 打印）
static var pop_n := 0


static func _pop_setup() -> void:
	_pop_ready = true
	var Bal = load("res://scripts/core/balance.gd")
	if Bal == null:
		return
	var b: float = clampf(Bal.v("render/enemy_pop_black", 0.08), 0.0, 0.5)
	var k: float = maxf(Bal.v("render/enemy_pop_contrast", 1.28), 0.0)
	var s: float = maxf(Bal.v("render/enemy_pop_sat", 0.25), -1.0)
	if b == 0.0 and k == 1.0 and s == 0.0:
		return
	var D = load("res://scripts/data.gd")
	if D == null:
		return
	for key in D.ENEMIES:
		var d: Dictionary = D.ENEMIES[key]
		if str(d.get("role", "")) == "boss" or d.get("boss", false) or str(d.get("tex", "")) in ["", "e_donqe"]:
			continue
		for sfx in POP_SUFFIXES:
			_pop_names[str(d.tex) + sfx] = true
	if _pop_names.is_empty():
		return
	_pop_bcs = Vector3(1.0 / (1.0 + b), k * (1.0 + b) / (1.0 - b), 1.0 + s)


static func pop_wanted(name: String) -> bool:
	if enemy_pixel_spec(name).get("preserve_palette", false):
		return false
	if not _pop_ready:
		_pop_setup()
	return _pop_bcs != Vector3.ZERO and _pop_names.has(name)


## 就地烘：img 会被改（调用方保证是自己的副本）
static func pop_image(img: Image) -> void:
	if img == null or img.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	img.adjust_bcs(_pop_bcs.x, _pop_bcs.y, _pop_bcs.z)
	pop_ms += (Time.get_ticks_usec() - t0) / 1000.0
	pop_n += 1


## 包内 / 内置贴图（读回像素再烘）；读不到像素（无头空驱动）原样返回
static func _pop_tex(t: Texture2D) -> Texture2D:
	var img: Image = t.get_image() if t != null else null
	if img == null or img.is_empty():
		return t
	img = img.duplicate()
	pop_image(img)
	return ImageTexture.create_from_image(img)


## 手机网页敌人帧条减半读（10-26，docs/50 §30.8）：e_* 的 @2x 几乎全是 1 倍图整 2 倍放大（401 条里 398 条逐 2×2 块同色，占 208 / 210 MB），
## 读进来缩回 1 倍、密度记 1，屏幕上的大小 / 锚点 / 帧数不变（绘制处都按 hires_of 除），帧条与由它派生的白剪影 / 轮廓显存约省四分之三。
## 缩回再放大和原图对不上的（卡门 / 伊比利亚几条真 2 倍细节）照旧用 @2x。--halfenemy 桌面试；--bal=web/mobile_half_enemy=0 退回
static var _half_e := -1
static var half_n := 0      # 减半读了几条 / 对不上保留 @2x 几条（--memlog 打印）
static var half_keep := 0

## 手机网页读特效的半分辨率版（<名>@h，只在网页包里有；docs/319 §16）。--bal=web/mobile_fx_half=0 退回 @2x
static var _half_fx := -1
static func fx_half_on() -> bool:
	if _half_fx < 0:
		var ml = Engine.get_main_loop()
		var cfg = ml.root.get_node_or_null("/root/Cfg") if ml is SceneTree else null
		if cfg == null:
			return false
		var on: bool = OS.has_feature("web") and cfg.mobile_web() and cfg.mobile_knob("mobile_fx_half", 1.0)
		if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--fxhalf"):
			on = true
		_half_fx = 1 if on else 0
	return _half_fx == 1


static func half_enemy_on() -> bool:
	if _half_e < 0:
		var ml = Engine.get_main_loop()
		var cfg = ml.root.get_node_or_null("/root/Cfg") if ml is SceneTree else null
		if cfg == null:
			return false   # 自动加载还没起（更早的自动加载里取贴图）：先不记结果，等 Cfg 在了再判
		var on: bool = cfg.mobile_web() and cfg.mobile_knob("mobile_half_enemy", 1.0)
		if not cfg.mobile_web() and load("res://scripts/core/balance.gd").v("fx/half_enemy_desktop", 1.0) > 0.0:
			on = true   # 桌面也减半读（docs/287 §3 ⑩）：1 倍图整 2 倍放大的帧条读回 1 倍，绘制按密度换算，屏幕上一样大；真有 2 倍细节的照旧
		if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--halfenemy"):
			on = true
		_half_e = 1 if on else 0
	return _half_e == 1


## 手机网页敌人帧条裁透明边（12-01，docs/50 §46）：帧条每帧都留着整副骨架的透明空间（敌人本体帧条按各帧紧框只占 40% 面积）。
## 读进来时按「各帧非透明并集」（连同同名 _emit 发光层）统一裁掉四周透明边，帧数不变、每帧变小；锚点按裁掉的量换算成新的帧内比例
## （enemy_pixel_anchor 先查 _crop_anc），所以绘制处「位置 − 锚点 × 帧尺寸 × 缩放」得到的每个像素落点和裁前一样（取整处至多差 1 个设备像素）。
## 白剪影 / 轮廓 / 碎屑取色都从裁后的帧条派生，跟着变小。只裁 enemy_pixels.json 有锚点、帧宽能整除的；_emit 用本体的裁法（尺寸不同就两边都不裁）。
## --bal=web/mobile_enemy_crop=0 退回；桌面 --enemycrop 试
static var _crop_e := -1
static var _crop_anc := {}    # 帧条名 → 裁后锚点（帧内比例）
static var _crop_rect := {}   # 本体名 → [原图宽, 原图高, 帧数, 左, 上, 帧宽, 帧高]（_emit 按它裁）
static var _crop_block := {}  # _emit 先于本体读、没裁：本体也不裁
static var crop_saved := 0.0  # 裁掉的像素（MB，按 RGBA8；--memlog 打印）

## 帧条裁边前的高（像素）：没裁过就是贴图本身的高
static func uncropped_height(t: Texture2D) -> int:
	return int(t.get_meta(&"_crop_h0", t.get_height())) if t != null else 0


static func enemy_crop_on() -> bool:
	if _crop_e < 0:
		var ml = Engine.get_main_loop()
		var cfg = ml.root.get_node_or_null("/root/Cfg") if ml is SceneTree else null
		if cfg == null:
			return false
		var on: bool = cfg.mobile_web() and cfg.mobile_knob("mobile_enemy_crop", 1.0)
		if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--enemycrop"):
			on = true
		_crop_e = 1 if on else 0
	return _crop_e == 1


static func _rgba_of(t: Texture2D) -> Image:
	var img: Image = t.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


## 手机网页干员帧条 / 终结技特效帧条裁透明边（12-02，docs/50 §49）：读进来时按各帧非透明并集外扩 2 像素裁成小图，
## 包成 CropTex（对外宽高、取像素、按原帧坐标画都和裁前一样，调用处的脚底像素 / 锚点 / 帧宽不用改）。
## 帧数：干员按 data/characters/*.json 与博士 json 里 sprites / extra_sprites 写的 frames，没写的按方帧（宽 / 高）；终结技特效按 V6_FRAMES。
## --bal=web/mobile_op_crop=0 退回；桌面 --opcrop 试
static var _crop_o := -1
static var _op_frames := {}
static var op_crop_saved := 0.0   # 裁掉的像素（MB，按 RGBA8；--memlog 打印）
static var op_crop_n := 0


static func op_crop_on() -> bool:
	if _crop_o < 0:
		var ml = Engine.get_main_loop()
		var cfg = ml.root.get_node_or_null("/root/Cfg") if ml is SceneTree else null
		if cfg == null:
			return false
		var on: bool = cfg.mobile_web() and cfg.mobile_knob("mobile_op_crop", 1.0)
		if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--opcrop"):
			on = true
		_crop_o = 1 if on else 0
	return _crop_o == 1


static func _collect_frames(v, out: Dictionary) -> void:
	if v is Dictionary:
		if v.get("tex") is String and v.has("frames") and (v.frames is float or v.frames is int):
			out[str(v.tex)] = int(v.frames)
		for k in v:
			_collect_frames(v[k], out)
	elif v is Array:
		for x in v:
			_collect_frames(x, out)


static func op_frames_of(name: String) -> int:
	if _op_frames.is_empty():
		_op_frames["#"] = 0
		var files: Array = []
		var d := DirAccess.open("res://data/characters")
		if d != null:
			for f in d.get_files():
				if f.ends_with(".json"):
					files.append("res://data/characters/" + f)
		files.append("res://data/doctor.json")
		files.append(ThemePack.path("doctor"))
		for fp in files:
			if FileAccess.file_exists(fp):
				_collect_frames(JSON.parse_string(FileAccess.get_file_as_string(fp)), _op_frames)
	return int(_op_frames.get(name.trim_suffix("@1x").trim_suffix("@2x"), 0))


static func _crop_op(name: String, t: Texture2D) -> Texture2D:
	if t == null or t is CropTex or t is CanvasTexture:
		return t
	var w := t.get_width()
	var h := t.get_height()
	var frames := 0
	if name.begins_with("fx_ult_"):
		frames = int(V6_FRAMES.get(name, [0])[0])
	else:
		frames = op_frames_of(name)
	if frames <= 0:
		frames = w / h if h > 0 and w % h == 0 else 0
	if frames <= 0 or w % frames != 0:
		return t
	var img := _rgba_of(t)
	if img == null:
		return t
	var ct: Texture2D = CropTex.make(img, frames)
	if ct == null:
		return t
	for m in t.get_meta_list():
		ct.set_meta(m, t.get_meta(m))
	op_crop_saved += float(ct.saved_bytes()) / 1048576.0
	op_crop_n += 1
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--opcrop"):
		print("PF OPCROP %s %dx%d f=%d -> %dx%d" % [name, w, h, frames, ct.inner.get_width(), ct.inner.get_height()])
	return ct


static func _crop_enemy(name: String, t: Texture2D) -> Texture2D:
	if t == null or not name.begins_with("e_") or name.ends_with("_white"):
		return t
	var emit := name.ends_with("_emit")
	var base := name.trim_suffix("_emit")
	if emit:
		var r = _crop_rect.get(base)
		if r == null:
			_crop_block[base] = true
			return t
		if t.get_width() != int(r[0]) or t.get_height() != int(r[1]):
			return t   # 本体已裁、发光层尺寸对不上：发光点表按它自己的帧尺寸算，锚点却是本体换算过的——这种情况不该出现（199 条全同尺寸，12-01 离线核过）
		var ei := _rgba_of(t)
		if ei == null:
			return t
		var out_e := Image.create(int(r[5]) * int(r[2]), int(r[6]), false, Image.FORMAT_RGBA8)
		var fw_e: int = int(r[0]) / int(r[2])
		for i in int(r[2]):
			out_e.blit_rect(ei, Rect2i(i * fw_e + int(r[3]), int(r[4]), int(r[5]), int(r[6])), Vector2i(i * int(r[5]), 0))
		return ImageTexture.create_from_image(out_e)
	if _crop_block.has(base):
		return t
	var spec := enemy_pixel_spec(base)
	var a = spec.get("anchor")
	if not (a is Array and a.size() == 2):
		return t
	var frames: int = enemy_frames(base, int(spec.get("frames", 0)))
	var w := t.get_width()
	var h := t.get_height()
	if frames <= 0 or w % frames != 0:
		return t
	var fw: int = w / frames
	var img := _rgba_of(t)
	if img == null:
		return t
	var ei2: Image = null
	var ep := _packed_path(base + "_emit")
	if ep == "" and USE_HIRES:
		ep = _packed_path(base + "_emit@2x")
	if ep != "":
		var et = load(ep)
		if et is Texture2D:
			ei2 = _rgba_of(et)
			if ei2 != null and ei2.get_width() == w * 2 and ei2.get_height() == h * 2:
				ei2 = _halve(ei2)   # 本体是 @2x 减半读的：发光层读进来时也会同样减半（tex 对 e_ 一视同仁），按减半后的比
			if ei2 == null or ei2.get_width() != w or ei2.get_height() != h:
				# 发光层与本体对不上（减不了半等）：不裁，免得两边对不上
				_crop_block[base] = true
				return t
	var u := Rect2i()
	for i in frames:
		for src in [img, ei2]:
			if src == null:
				continue
			var ur: Rect2i = src.get_region(Rect2i(i * fw, 0, fw, h)).get_used_rect()
			if ur.size.x > 0:
				u = ur if u.size.x == 0 else u.merge(ur)
	if u.size.x <= 0 or (u.size.x == fw and u.size.y == h):
		return t
	if float(u.size.x * u.size.y) > 0.92 * float(fw * h):
		return t   # 省不到多少，不动
	var out := Image.create(u.size.x * frames, u.size.y, false, Image.FORMAT_RGBA8)
	for i in frames:
		out.blit_rect(img, Rect2i(i * fw + u.position.x, u.position.y, u.size.x, u.size.y), Vector2i(i * u.size.x, 0))
	var ct := ImageTexture.create_from_image(out)
	ct.set_meta(&"_crop_h0", h)   # 原帧高：按贴图高度做判断的地方（game._wants_foot 的「≥ 32 美术像素」）用它，不受裁边影响
	var ax := float(a[0]) * fw
	var ay := float(a[1]) * h
	_crop_anc[base] = Vector2((ax - u.position.x) / float(u.size.x), (ay - u.position.y) / float(u.size.y))
	_crop_rect[base] = [w, h, frames, u.position.x, u.position.y, u.size.x, u.size.y]
	crop_saved += float(w * h - out.get_width() * out.get_height()) * 4.0 / 1048576.0
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--enemycrop"):
		print("PF CROP %s %dx%d -> %dx%d" % [name, w, h, out.get_width(), out.get_height()])
	return ct


## 整 2 倍放大的图缩回 1 倍（img 会被转成 RGBA8）；不是整 2 倍放大返回 null
static func _halve(img: Image) -> Image:
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	if w % 2 != 0 or h % 2 != 0:
		return null
	var half: Image = img.duplicate()
	half.resize(w / 2, h / 2, Image.INTERPOLATE_NEAREST)
	var back: Image = half.duplicate()
	back.resize(w, h, Image.INTERPOLATE_NEAREST)
	if back.get_data() != img.get_data():
		# 包内贴图导入时 fix_alpha_border 会改全透明像素的 RGB（往外渗邻色），逐字节比会全部落空：预乘后再比（全透明像素归零，只比看得见的）
		var pa: Image = img.duplicate()
		pa.premultiply_alpha()
		back.premultiply_alpha()
		if back.get_data() != pa.get_data():
			half_keep += 1
			return null
	half_n += 1
	return half


## 网页贴图边长上限（手机 WebGL 常见 MAX_TEXTURE_SIZE = 4096）；big_n = 因超限减半读了几张
const WEB_MAX_TEX := 4096
static var big_n := 0


## 11-14 用户转报：手机网页寻访结果里水月（@2x 帧条宽 6912）/ 浊心斯卡蒂（4608）画成黑块——超过手机 WebGL 4096 贴图上限。
## 网页上超限的图逐次减半到上限内，返回 [贴图, 新密度]；屏幕大小 / 锚点 / 帧数不变（绘制处都按 hires_of 除）。没超限原样返回。
## tex（特效帧条除外）/ tex_hi 读进来都过这一道（--webmaxtex 桌面模拟）
static func web_fit(t: Texture2D, density: float) -> Array:
	if t == null or maxi(t.get_width(), t.get_height()) <= WEB_MAX_TEX:
		return [t, density]
	if t is CropTex and maxi(t.inner.get_width(), t.inner.get_height()) <= WEB_MAX_TEX:
		return [t, density]
	if not (OS.has_feature("web") or (OS.is_debug_build() and OS.get_cmdline_user_args().has("--webmaxtex"))):
		return [t, density]
	var big: Image = t.get_image()
	if big == null or big.is_empty():
		return [t, density]
	big = big.duplicate()
	if big.is_compressed():
		big.decompress()
	while maxi(big.get_width(), big.get_height()) > WEB_MAX_TEX and big.get_width() % 2 == 0 and big.get_height() % 2 == 0:
		big.resize(big.get_width() / 2, big.get_height() / 2, Image.INTERPOLATE_NEAREST)
		density *= 0.5
	big_n += 1
	return [ImageTexture.create_from_image(big), density]


## 11-14 用户：减半后水月 / 浊心斯卡蒂寻访立绘比别人粗。界面立绘（tex_hi，方帧横排帧条）超限时改为对称裁掉每帧左右的透明边：
## 各帧非透明区并集按帧中线取左右较宽一侧，帧宽变窄、帧数 / 密度 / 帧中线不变（界面都按帧中线或并集区摆）；
## 裁掉的左边宽记 meta _crop_dx（帧内横坐标表要减它，如 hud_ult_v 眼睛表）。不是方帧、读不到像素或裁完仍超限返回 null
static func web_crop_strip(t: Texture2D) -> Texture2D:
	if t == null or t.get_width() <= WEB_MAX_TEX or t.get_height() > WEB_MAX_TEX:
		return null
	if not (OS.has_feature("web") or (OS.is_debug_build() and OS.get_cmdline_user_args().has("--webmaxtex"))):
		return null
	var h := t.get_height()
	if h <= 0 or t.get_width() % h != 0:
		return null
	var n := t.get_width() / h
	var img: Image = t.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var half := 0
	for i in n:
		var u := img.get_region(Rect2i(i * h, 0, h, h)).get_used_rect()
		if u.size.x > 0:
			half = maxi(half, maxi(h / 2 - u.position.x, u.end.x - h / 2))
	var fw2 := mini(h, half * 2)
	if fw2 <= 0 or fw2 * n > WEB_MAX_TEX:
		return null
	var dx := h / 2 - fw2 / 2
	var out := Image.create(fw2 * n, h, false, Image.FORMAT_RGBA8)
	for i in n:
		out.blit_rect(img, Rect2i(i * h + dx, 0, fw2, h), Vector2i(i * fw2, 0))
	big_n += 1
	var ct := ImageTexture.create_from_image(out)
	ct.set_meta(&"_crop_dx", dx)
	return ct


## 取贴图；找不到返回 null
static func tex(name: String, keep_cached := true) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	if late_log:
		var lt0 := Time.get_ticks_usec()
		late_log = false
		var lt: Texture2D = tex(name, keep_cached)
		late_log = true
		print("TEXLATE %s %.1fms" % [name, (Time.get_ticks_usec() - lt0) / 1000.0])
		return lt
	var t: Texture2D = null
	var density := 1.0
	var src_path := ""   # 法线缓存键用：包内资源路径
	var pop := pop_wanted(name)   # 普通 / 精英怪祛雾：贴图读回像素再烘（法线仍按原图 alpha 算）
	if op_1x_on():
		var q1 := _packed_path(name + "@1x")
		if q1 != "":
			t = load(q1)
			if t != null:
				src_path = q1
	var halve := half_enemy_on() and name.begins_with("e_") and not normal_maps
	if t == null and fx_half_on():
		var qh := _packed_path(name + "@h")   # 网页包里有真 2 倍细节的特效另出的半分辨率版（tools/web_half.py，docs/319 §16）：手机网页读它
		if qh != "":
			t = load(qh)
			if t != null:
				src_path = qh
				if pop:
					t = _pop_tex(t)
	if USE_HIRES and t == null:
		var q2 := _packed_path(name + "@2x")
		if q2 != "":
			t = load(q2)
			if t != null:
				density = 2.0
				var hi: Image = t.get_image() if halve else null
				var h2: Image = _halve(hi.duplicate()) if hi != null and not hi.is_empty() else null
				if h2 != null:
					if pop:
						pop_image(h2)
					t = ImageTexture.create_from_image(h2)
					density = 1.0
				elif pop:
					t = _pop_tex(t)
				src_path = q2
	if t == null:
		var q := _packed_path(name)
		if q != "":
			t = load(q)
			if t != null and pop:
				t = _pop_tex(t)
			src_path = q
	if t == null and ResourceLoader.exists("res://art/px/%s.png" % name):
		src_path = "res://art/px/%s.png" % name
		t = load(src_path)
		if t != null and pop:
			t = _pop_tex(t)
	if t == null:
		var ph := _placeholder(name, keep_cached)
		if not ph.is_empty():
			t = ph[0]
			density = ph[1]
	if t != null and name.begins_with("e_") and enemy_crop_on() and not normal_maps:
		t = _crop_enemy(name, t)   # 密度不变（只裁透明边，像素没缩放）
	if t != null and op_crop_on() and not normal_maps and (src_path.contains("/art/operators/") or name.begins_with("fx_ult_")):
		t = _crop_op(name, t)
	if t != null and not name.begins_with("fx_"):   # 特效帧条不缩：调用处的锚点 / 截取写死在原图像素上，手机网页本来就读半分辨率 @h（都在 4096 内）；寻访光层只取 CPU 像素切帧
		var fit: Array = web_fit(t, density)
		t = fit[0]
		density = fit[1]
	if t != null and normal_maps and _wants_normal(name) and src_path != "":
		t = _with_normal(t, name, src_path)
	if keep_cached:
		if t != null:
			_hires[name] = density
			_hires_rid[tkey(t)] = density
			_name_rid[tkey(t)] = name
		_cache[name] = t
		note_up(name, t)
		load_n += 1
		if _ml != 0:
			memlive(name)
		recent_loads.append(name)
		if recent_loads.size() > 8:
			recent_loads.remove_at(0)
		if outrun_track:
			_outrun[name] = true
	elif t != null:
		t.set_meta(&"_ui_density", density)
		note_up(name, t)
	return t


## 占位美术（明确标注，等正式帧条交付后删条目）：名字以 key 开头、又找不到正式文件的贴图，取 from 前缀的同名帧条，
## 按 ramp 色阶重新上色（按亮度映射，保留明暗）。只在载入时做一次。
## 目前没有条目（留空备用）。写法：{"op_<id>_": {"from": "op_<借谁>_", "ramp": [[亮度, Color], …]}}；
## 浊心斯卡蒂曾借斯卡蒂帧条改「浊心红」，Codex 正式帧条交付后删掉（docs/64 §5.1）
const PLACEHOLDER := {}


static func _placeholder(name: String, keep_cached: bool) -> Array:
	for pre in PLACEHOLDER:
		if not name.begins_with(pre):
			continue
		var spec: Dictionary = PLACEHOLDER[pre]
		var src: String = spec.from + name.substr(pre.length())
		var st: Texture2D = tex(src, keep_cached)
		if st == null:
			return []
		var img: Image = st.get_image()
		if img == null or img.is_empty():
			return []
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var lut := PackedByteArray()
		lut.resize(256 * 3)
		var ramp: Array = spec.ramp
		for i in 256:
			var l: float = i / 255.0
			var c: Color = ramp[-1][1]
			for k in range(1, ramp.size()):
				if l <= ramp[k][0]:
					c = ramp[k - 1][1].lerp(ramp[k][1], (l - ramp[k - 1][0]) / (ramp[k][0] - ramp[k - 1][0]))
					break
			lut[i * 3] = int(c.r * 255.0)
			lut[i * 3 + 1] = int(c.g * 255.0)
			lut[i * 3 + 2] = int(c.b * 255.0)
		var data: PackedByteArray = img.get_data()
		for i in range(0, data.size(), 4):
			if data[i + 3] == 0:
				continue
			var li: int = (data[i] * 77 + data[i + 1] * 150 + data[i + 2] * 29) >> 8
			data[i] = lut[li * 3]
			data[i + 1] = lut[li * 3 + 1]
			data[i + 2] = lut[li * 3 + 2]
		var out := Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, data)
		return [ImageTexture.create_from_image(out), hires(src) if keep_cached else hires_of(st)]
	return []


## 贴图的像素密度（1 = 普通，2 = @2x 高清），绘制倍率应除以它
static func hires(name: String) -> float:
	return float(_hires.get(name, 1.0))


## 特效旋转角吸附（docs/429 第 4 项）：旋转贴图在 1 美术像素格上最近邻重采样，角度连续变化时整片锯齿逐帧爬行；
## 吸到 render/fx_rot_step 度（缺省 22.5 = 16 向，0 = 不吸）的整数倍，朝向分档变化、同一档内不再闪。vfx.spr_rot / ob_fx.fx_frame / 刀光 / 干员技能帧条共用
static var _rot_step := -1.0

static func qang(a: float) -> float:
	if _rot_step < 0.0:
		_rot_step = deg_to_rad(float(preload("res://scripts/core/balance.gd").v("render/fx_rot_step", 22.5)))
	if _rot_step <= 0.0 or a == 0.0:
		return a
	return roundf(a / _rot_step) * _rot_step


## 贴图做字典键用的 RID：裁过边的帧条（CropTex，脚本贴图没有底层 RID）取里面小图的
static func tkey(t: Texture2D) -> RID:
	if t is CropTex:
		return t.inner.get_rid()
	return t.get_rid() if t != null else RID()


static func hires_of(t: Texture2D) -> float:
	if t == null:
		return 1.0
	var density: float = _hires_rid.get(tkey(t), 0.0)
	return density if density > 0.0 else float(t.get_meta(&"_ui_density", 1.0))


static func _wants_normal(name: String) -> bool:
	for pre in NO_NORMAL_PREFIX:
		if name.begins_with(pre):
			return false
	return true


# ------------------------------------------------------------------ 法线图
## 2026-10-06 之前每局开始都在 GDScript 里逐像素生成 173 张法线图（get_pixel / set_pixel，约 10 秒），
## 这就是选完干员后那段黑屏。现在：
## 1. 生成改走 PackedByteArray（normal_image），快 5 倍以上；
## 2. 生成结果存到 user://normal_cache/<名>_<尺寸>_<原图大小>_<改动时间>.png，下次启动直接读；
## 3. 标题页一打开就起后台线程把本局要用的法线图算好 / 读好（prewarm_start，名单见 game.gd preload_tex_names），
##    玩家还在选干员时就已完成；没完成就在标题页画「载入中…」等它（title.gd），不再黑屏。
## 法线图纯画面，不碰 g.rng；同 seed 的结果不受影响。
const NORMAL_CACHE_DIR := "user://normal_cache"
const NORMAL_MAX_PX := 400000

static var _nm_mutex := Mutex.new()
static var _nm_ready := {}          # name -> Image（预热算好 / 读好，等主线程做成贴图；null = 这张不做法线）
static var _nm_queue: Array = []    # 待预热的名字（线程共享）
static var _nm_total := 0
static var _nm_done := 0
static var _nm_threads: Array = []
static var _nm_started := false
static var _nm_t0 := 0
static var _nm_stats := {"thread": 0, "disk": 0, "sync": 0}   # --loadprof：法线图各来自哪里
static var _nm_sync_names: Array = []                           # --loadprof：当场同步算的（预热名单漏掉的）


## 预热：把 names 里需要法线的贴图在后台线程算好（有缓存就读缓存）。幂等；无界面 / 不开法线 / 已开始都直接返回。
## 网页版没有线程支持（export_presets variant/thread_support=false）：退回主线程逐帧算（prewarm_step 由标题页每帧调一次）
static func prewarm_start(names: Array) -> void:
	if _nm_started or not normal_maps or DisplayServer.get_name() == "headless":
		return
	_nm_started = true
	_nm_queue.clear()
	var seen := {}
	for n in names:
		if n is String and n != "" and not seen.has(n) and _wants_normal(n) and not _cache.has(n):
			seen[n] = true
			_nm_queue.append(n)
	_nm_total = _nm_queue.size()
	_nm_done = 0
	_nm_t0 = Time.get_ticks_msec()
	if _nm_total == 0:
		return
	if not OS.has_feature("threads"):
		return
	var workers := clampi(OS.get_processor_count() - 2, 1, 4)
	for i in mini(workers, _nm_total):
		var th := Thread.new()
		th.start(_prewarm_worker)
		_nm_threads.append(th)


static func _prewarm_worker() -> void:
	while prewarm_step():
		pass


## 处理队列里的一个名字；队列空了返回 false。线程与主线程都可调用（主线程模式一帧一张）
static func prewarm_step() -> bool:
	_nm_mutex.lock()
	if _nm_queue.is_empty():
		_nm_mutex.unlock()
		return false
	var name: String = _nm_queue.pop_front()
	_nm_mutex.unlock()
	var path := _normal_source(name)
	var disk := _disk_source(path)
	if disk != "":
		path = disk   # 编辑器里：读源 PNG，键与主线程 _with_normal 算的一致（_normal_key 同样换成源 PNG）
	var packed := path.begins_with("res://")
	if path == "" or (packed and OS.has_feature("threads")):
		# 没图，或包内 / 占位贴图（线程里不碰 RenderingServer）：留给主线程 tex() 自己处理
		_nm_mutex.lock()
		_nm_done += 1
		_nm_mutex.unlock()
		return true
	var img: Image = null
	var key := ""
	if packed:
		var t: Texture2D = load(path)
		img = t.get_image() if t != null else null
		if img != null:
			key = _normal_key(path, img.get_width(), img.get_height())
	else:
		key = _normal_key(path, 0, 0)
	var nimg: Image = _normal_cache_load(name, key) if key != "" else null
	if nimg == null and key != "":
		if img == null:
			img = Image.load_from_file(path)
		if img != null and not img.is_empty():
			nimg = normal_image(img)
			if nimg != null:
				_normal_cache_save(name, key, nimg)
	_nm_mutex.lock()
	if key != "":
		_nm_ready[name] = nimg   # null 也记：这张超尺寸不做法线，主线程不用再算
	_nm_done += 1
	_nm_mutex.unlock()
	return true


## 网页版（无线程）：标题页每帧调一次，主线程算一张
static func prewarm_tick() -> void:
	if _nm_started and _nm_threads.is_empty():
		prewarm_step()


## 预热还没做完（标题页据此画「载入中…」并等待）。做完时顺便回收线程
static func prewarm_busy() -> bool:
	if not _nm_started:
		return false
	_nm_mutex.lock()
	var left := _nm_queue.size()
	_nm_mutex.unlock()
	if left > 0:
		return true
	if not _nm_threads.is_empty():
		for th in _nm_threads:
			if th.is_alive():
				return true
		prewarm_join()
		if OS.is_debug_build() and OS.get_cmdline_user_args().has("--loadprof"):
			print("PRELOAD normals=%d ms=%d" % [_nm_total, Time.get_ticks_msec() - _nm_t0])
	return false


static func prewarm_progress() -> Vector2i:
	_nm_mutex.lock()
	var v := Vector2i(_nm_done, _nm_total)
	_nm_mutex.unlock()
	return v


## 等全部线程结束（退出游戏前 / 预热完成后回收）
static func prewarm_join() -> void:
	for th in _nm_threads:
		th.wait_to_finish()
	_nm_threads.clear()


## 法线图的原图路径：与 tex() 选图的顺序一致（@1x > @2x > 基础名 > 占位）
static func _normal_source(name: String) -> String:
	var path := ""
	if op_1x_on():
		path = _packed_path(name + "@1x")
	if USE_HIRES and path == "":
		path = _packed_path(name + "@2x")
	if path == "":
		path = _packed_path(name)
	if path == "" and ResourceLoader.exists("res://art/px/%s.png" % name):
		path = "res://art/px/%s.png" % name
	return path


## 缓存键：有源 PNG（编辑器里）按 文件大小_改动时间（图换了就失效）；导出包按尺寸（包是整体替换的）
static func _normal_key(path: String, w: int, h: int) -> String:
	if path == "":
		return ""
	if _disk_source(path) != "":
		path = _disk_source(path)
	if path.begins_with("res://"):
		return "pck%dx%d" % [w, h]
	var f := FileAccess.open(path, FileAccess.READ)
	var ln: int = f.get_length() if f != null else 0
	return "%d_%d" % [ln, FileAccess.get_modified_time(path)]


static func _normal_cache_path(name: String, key: String) -> String:
	return NORMAL_CACHE_DIR.path_join("%s_%s.png" % [name, key])


static func _normal_cache_load(name: String, key: String) -> Image:
	var path := _normal_cache_path(name, key)
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var img := Image.new()
	if img.load_png_from_buffer(f.get_buffer(f.get_length())) != OK:
		return null
	return img


static func _normal_cache_save(name: String, key: String, nimg: Image) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NORMAL_CACHE_DIR))
	var dir := DirAccess.open(NORMAL_CACHE_DIR)
	if dir == null:
		return
	# 同一张图的旧缓存（原图改过）删掉，别越攒越多；只匹配「名字_数字_数字.png / 名字_pck宽x高.png」，不误删同前缀的别的贴图
	var re := RegEx.create_from_string("^%s_(\\d+_\\d+|pck\\d+x\\d+)\\.png$" % name)
	for f in dir.get_files():
		if re.search(f) != null:
			dir.remove(f)
	var f := FileAccess.open(_normal_cache_path(name, key), FileAccess.WRITE)
	if f != null:
		f.store_buffer(nimg.save_png_to_buffer())


## 用 alpha 轮廓生成粗糙的法线图（边缘向外倾斜、中间朝向镜头），再打包成 CanvasTexture 供 Light2D 使用。
## 先用预热结果，再查磁盘缓存，最后当场算
static func _with_normal(src: Texture2D, name: String, src_path: String) -> Texture2D:
	var w := src.get_width()
	var h := src.get_height()
	if w * h > NORMAL_MAX_PX:
		return src
	var nimg: Image = null
	_nm_mutex.lock()
	var pre: bool = _nm_ready.has(name)
	if pre:
		nimg = _nm_ready[name]
		_nm_ready.erase(name)
	_nm_mutex.unlock()
	if pre:
		_nm_stats.thread += 1
		if nimg == null:
			return src
	else:
		var key := _normal_key(src_path, w, h)
		nimg = _normal_cache_load(name, key)
		if nimg != null:
			_nm_stats.disk += 1
		else:
			var img := src.get_image()
			if img == null:
				return src
			nimg = normal_image(img)
			if nimg == null:
				return src
			_nm_stats.sync += 1
			_nm_sync_names.append(name)
			_normal_cache_save(name, key, nimg)
	var ct := CanvasTexture.new()
	ct.diffuse_texture = src
	ct.normal_texture = ImageTexture.create_from_image(nimg)
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return ct


## 由 alpha 轮廓算法线图（纯函数，可在线程里跑）：高度场 = alpha > 0.5 的 3×3 均值再取两次（圆润的「充气」高度），
## 法线取中心差分。超过 NORMAL_MAX_PX 返回 null。算法与 2026-10-06 前逐像素版相同，只是改成了分离卷积 + 整数和 +
## 直接写字节（对照过 6 张图逐字节相同或仅边缘个别像素差 1/255）
static func normal_image(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	if w * h > NORMAL_MAX_PX:
		return null
	var data := img.get_data()
	var n := w * h
	var hg := PackedInt32Array()
	hg.resize(n)
	for i in n:
		hg[i] = 1 if data[i * 4 + 3] > 127 else 0
	# 两遍 3×3 盒式均值，用分离卷积（横向 3 点和 → 纵向 3 点和），边缘夹紧；最后再除 81
	var tmp := PackedInt32Array()
	tmp.resize(n)
	for _pass in 2:
		for y in h:
			var row := y * w
			for x in w:
				var l := row + maxi(x - 1, 0)
				var r := row + mini(x + 1, w - 1)
				tmp[row + x] = hg[l] + hg[row + x] + hg[r]
		for y in h:
			var row := y * w
			var up := maxi(y - 1, 0) * w
			var dn := mini(y + 1, h - 1) * w
			for x in w:
				hg[row + x] = tmp[up + x] + tmp[row + x] + tmp[dn + x]
	# hg 现在是 81 倍的高度；法线 = normalize((l - r) * 2, (d - u) * 2, 1)
	var out := PackedByteArray()
	out.resize(n * 4)
	out.fill(0)
	for y in h:
		var row := y * w
		var up := maxi(y - 1, 0) * w
		var dn := mini(y + 1, h - 1) * w
		for x in w:
			var i := row + x
			var dx: int = hg[row + maxi(x - 1, 0)] - hg[row + mini(x + 1, w - 1)]
			var dy: int = hg[dn + x] - hg[up + x]
			var o := i * 4
			# 与旧版 set_pixel(Color) 一致：Image 把 0–1 转成字节是截断不是四舍五入（平坦处 0.5 → 127）
			if dx == 0 and dy == 0:
				out[o] = 127
				out[o + 1] = 127
				out[o + 2] = 255
			else:
				var v := Vector3(dx * 2.0 / 81.0, dy * 2.0 / 81.0, 1.0).normalized()
				out[o] = clampi(int((v.x * 0.5 + 0.5) * 255.0), 0, 255)
				out[o + 1] = clampi(int((v.y * 0.5 + 0.5) * 255.0), 0, 255)
				out[o + 2] = clampi(int((v.z * 0.5 + 0.5) * 255.0), 0, 255)
			out[o + 3] = 255
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)


## --loadprof 用：法线图来源统计与预热名单漏掉的名字
static func normal_stats() -> String:
	return "normals=%s sync_names=%s" % [str(_nm_stats), str(_nm_sync_names)]


## 由任意贴图生成白色剪影（受击闪白用）
## 降饱和副本（docs/139 §6.6 只给环境去色：地面 / 场景道具；干员、怪物、特效不走这里）：Image.adjust_bcs 原生实现，
## CanvasTexture（带法线）只换漫反射、法线照用；bright = 亮度倍率（去色后补亮）；s = 1 且 bright = 1 时原样返回
static func desat_of(src: Texture2D, s: float, bright := 1.0) -> Texture2D:
	if src == null or (s >= 0.999 and absf(bright - 1.0) < 0.001):
		return src
	var base: Texture2D = src.diffuse_texture if src is CanvasTexture else src
	if base == null:
		return src
	var img := base.get_image()
	if img == null:
		return src
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.adjust_bcs(bright, 1.0, clampf(s, 0.0, 1.0))
	var t := ImageTexture.create_from_image(img)
	_hires_rid[t.get_rid()] = hires_of(base)
	if src is CanvasTexture:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = t
		ct.normal_texture = (src as CanvasTexture).normal_texture
		ct.texture_filter = (src as CanvasTexture).texture_filter
		_hires_rid[ct.get_rid()] = hires_of(src)
		return ct
	return t


## 换色相副本（docs/139 §6.7 敌弹改蓝）：色相落在 [lo, hi]（度，可跨 360）且饱和 > 0.15 的像素改成 hue（度），饱和 / 明度不变，
## 深色描边（色相不在区间）原样；CanvasTexture 只换漫反射
static func hue_to(src: Texture2D, hue: float, lo: float, hi: float) -> Texture2D:
	if src == null:
		return src
	var base: Texture2D = src.diffuse_texture if src is CanvasTexture else src
	var img := base.get_image() if base != null else null
	if img == null:
		return src
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0 or c.s <= 0.15:
				continue
			var h := c.h * 360.0
			var inside := (h >= lo and h <= hi) if lo <= hi else (h >= lo or h <= hi)
			if inside:
				img.set_pixel(x, y, Color.from_hsv(hue / 360.0, c.s, c.v, c.a))
	var t := ImageTexture.create_from_image(img)
	_hires_rid[t.get_rid()] = hires_of(base)
	if src is CanvasTexture:
		var ct := CanvasTexture.new()
		ct.diffuse_texture = t
		ct.normal_texture = (src as CanvasTexture).normal_texture
		ct.texture_filter = (src as CanvasTexture).texture_filter
		_hires_rid[ct.get_rid()] = hires_of(src)
		return ct
	return t


static var _white_cache := {}   # 原贴图 instance id → 白色剪影（10-21：每建一局都从显存读回重算，图鉴演示每点一次卡 1–2 秒）


## 这张图现在在不在缓存里（只问，不读盘）
static func is_cached(name: String) -> bool:
	return _cache.get(name) is Texture2D


## 帧条释放（手机网页 game._enemy_evict）：从缓存里拿掉，贴图在没人引用后释放；再要时 tex() 重新读
static func uncache(name: String) -> void:
	var t = _cache.get(name)
	if t is Texture2D:
		var wt = _white_cache.get(t.get_instance_id())
		if wt != null:
			note_drop("白:" + name, wt, 2 if OS.has_feature("web") else 4)
		_white_cache.erase(t.get_instance_id())
		note_drop(name, t)
	_cache.erase(name)


## 进局：拿掉局外读进来、本局固定名单 keep 里没有的贴图（见 _outrun）；返回拿掉的张数
static func drop_outrun(keep: Dictionary) -> int:
	outrun_track = false
	var n := 0
	for k in _outrun:
		if _cache.has(k) and not keep.has(k):
			uncache(k)   # _hires_rid / _name_rid 不动：还有人拿着这张图时倍率照旧查得到
			n += 1
	_outrun.clear()
	return n


## 连开两局（docs/319 §7，11-08 iPhone：第一局死 → 回标题 → 开第二局页面被系统杀）：第一次进标题时记下启动期的缓存键（boot_keys），
## 手机网页离开一局（game._exit_tree）时把之后进缓存的全部拿掉——上一局的干员 / 招募 / 光学派生图 / 敌人帧条不带进下一局，
## 下一局在载入页按新编队重读（载入慢几秒）
static var boot_keys := {}

static func mark_boot() -> void:
	if boot_keys.is_empty():
		boot_keys = cache_keys()
		boot_keys["__marked"] = true


static func drop_run() -> int:
	if boot_keys.is_empty():
		return 0
	return drop_new(boot_keys)


## 当前缓存的键（图鉴打开时记一份，关时 drop_new 拿掉新增的）
static func cache_keys() -> Dictionary:
	var d := {}
	for k in _cache:
		d[k] = true
	return d


## 拿掉 pre 之后新进缓存的贴图；返回张数
static func drop_new(pre: Dictionary) -> int:
	var ks: Array = []
	for k in _cache:
		if not pre.has(k):
			ks.append(k)
	for k in ks:
		uncache(k)
	return ks.size()


## 白剪影释放（game._white_release）：从缓存里拿掉，贴图在没人引用后释放
static func white_drop(src: Texture2D) -> void:
	if src != null:
		var wt = _white_cache.get(src.get_instance_id())
		if wt != null:
			note_drop("白:" + str(_name_rid.get(tkey(src), "?")), wt, 2 if OS.has_feature("web") else 4)
		_white_cache.erase(src.get_instance_id())


static func white_of(src: Texture2D) -> Texture2D:
	if src == null:
		return null
	var wk := src.get_instance_id()
	if _white_cache.has(wk):
		return _white_cache[wk]
	var crop_src = src if src is CropTex else null
	var img: Image = (crop_src.inner.get_image() if crop_src != null else src.get_image())
	if img.is_compressed():
		img.decompress()
	# 剪影只需要亮度与原始 alpha；网页每个像素存两字节。桌面仍走原格式。
	var compact := OS.has_feature("web")
	var format := Image.FORMAT_LA8 if compact else Image.FORMAT_RGBA8
	img.convert(format)
	if img.detect_alpha() == Image.ALPHA_BIT:
		# 只有全透明和不透明两种像素（敌人、干员帧条都是）：拿一张白图按原图自己抠着盖上去，引擎里整块做完，
		# 和下面逐像素写逐字节相同，快约 5 倍（12-23 量：一局要建的 200 张 166 → 32 毫秒，docs/449 §3）
		var full := Image.create_empty(img.get_width(), img.get_height(), false, format)
		full.fill(Color.WHITE)
		img.blit_rect_mask(full, img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	else:
		var data := img.get_data()
		var stride := 2 if compact else 4
		for alpha in range(stride - 1, data.size(), stride):
			if data[alpha] != 0:
				data[alpha - 1] = 255
				if not compact:
					data[alpha - 2] = 255
					data[alpha - 3] = 255
		img = Image.create_from_data(img.get_width(), img.get_height(), false, format, data)
	var w: Texture2D = ImageTexture.create_from_image(img)
	if crop_src != null:
		w = crop_src.with_inner(w)
	_hires_rid[tkey(w)] = hires_of(src)
	_white_cache[wk] = w
	note_up("白:" + str(_name_rid.get(tkey(src), "?")), w, 2 if compact else 4)
	return w


## 分帧预载（10-21，图鉴 / 选人 / 封面「演示」首点卡顿）：进界面后每帧按时间预算把一局要用的贴图读进 tex() 缓存、
## 敌人的白色剪影一并算好；法线预热线程没做完时不读（否则主线程当场算法线）。不在标题页启动时跑。
static var _warm_q: Array = []
static var _warm_white := {}
static var _warm_n := 0   # 本轮入队总数（warm_progress）


static func warm_begin(names: Array, white_names: Array) -> void:
	if _warm_q.is_empty():
		_warm_n = 0
	var seen := {}
	for n in _warm_q:
		seen[n] = true
	for n in names + white_names:
		if n is String and n != "" and not seen.has(n) and not _cache.has(n):
			seen[n] = true
			_warm_q.append(n)
			_warm_n += 1
	for n in white_names:
		_warm_white[n] = true


## 分帧预读的进度（进局载入页用）：(已读, 入队总数)；队列读空后再入队时重新计数
static func warm_progress() -> Vector2i:
	return Vector2i(_warm_n - _warm_q.size(), _warm_n)


## 桌面：队列最前面几张先交给后台线程读文件和解码，主线程只收成品（12-28：一张大特效图在主线程上读要 10–18 毫秒，预算 4 毫秒也会卡一帧）
const WARM_AHEAD := 6
static var _warm_ask := {}   # 名字 -> 正在后台读的文件

static func _warm_look() -> void:
	for i in mini(WARM_AHEAD, _warm_q.size()):
		var n: String = _warm_q[i]
		if _warm_ask.has(n) or _cache.has(n):
			continue
		var p := first_path(n)
		if p != "" and not ResourceLoader.has_cached(p) and ResourceLoader.load_threaded_request(p) == OK:
			_warm_ask[n] = p


## tex() 会先去读的那个文件（查找顺序同 tex）；没有返回 ""
static func first_path(name: String) -> String:
	for q in [name + "@1x" if op_1x_on() else "", name + "@h" if fx_half_on() else "", name + "@2x" if USE_HIRES else "", name]:
		var p: String = _packed_path(q) if q != "" else ""
		if p != "":
			return p
	return ""


## 每帧调一次：budget_usec 微秒内尽量多读；返回是否还有剩
static func warm_step(budget_usec: int) -> bool:
	if _warm_q.is_empty():
		return false
	if prewarm_busy():
		return true
	var t0 := Time.get_ticks_usec()
	var thr: bool = OS.has_feature("threads") and not OS.has_feature("web") and DisplayServer.get_name() != "headless"
	if thr:
		_warm_look()
	while not _warm_q.is_empty() and Time.get_ticks_usec() - t0 < budget_usec:
		var held: Resource = null   # 拿在手里，下面 tex() 去读时直接就有
		if _warm_ask.has(_warm_q[0]):
			var ask: String = _warm_ask[_warm_q[0]]
			if ResourceLoader.load_threaded_get_status(ask) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				break   # 还没读好：这一帧先不等
			held = ResourceLoader.load_threaded_get(ask)
			_warm_ask.erase(_warm_q[0])
		var n: String = _warm_q.pop_front()
		var w0 := Time.get_ticks_usec()
		var t := tex(n)
		if late_log and Time.get_ticks_usec() - w0 > 20000:
			print("WARMSLOW %s %.1fms" % [n, (Time.get_ticks_usec() - w0) / 1000.0])
		if t != null and _warm_white.has(n) and not n.ends_with("_death"):
			white_of(t)
		held = null
		if thr:
			_warm_look()
	return not _warm_q.is_empty()


## 帧条逐帧水平镜像（2026-10-13，docs/84）：干员 json 的 sprites.<kind>.mirror = true 表示这条帧条画反了（朝左），
## 界面（选人 / 图鉴 / 编队像 / HUD 头像 / 标题陪伴）直接贴图、不走翻转变换，用这张镜像过的副本；战斗绘制在翻转标志上处理，不用它。
## 每帧在自己的格子里翻（帧序不变）；按源贴图缓存；读不到像素（无头空驱动）就返回原图
static var _mirror_cache := {}

static func mirror_strip(src: Texture2D, frames: int, keep_cached := true) -> Texture2D:
	if src == null:
		return null
	var key := "%d:%d" % [tkey(src).get_id(), frames]
	if _mirror_cache.has(key):
		return _mirror_cache[key]
	if src is CropTex and int(src.n) == maxi(1, frames):
		var mt: Texture2D = src.mirrored()
		if mt != null:
			mt.set_meta(&"_ui_density", hires_of(src))
			_hires_rid[tkey(mt)] = hires_of(src)
			if keep_cached:
				_mirror_cache[key] = mt
			return mt
	var base: Texture2D = src.diffuse_texture if src is CanvasTexture else src
	var img: Image = base.get_image() if base != null else null
	if img == null or img.is_empty():
		return src
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var n: int = maxi(1, frames)
	var fw: int = img.get_width() / n
	var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for f in n:
		var fr := img.get_region(Rect2i(f * fw, 0, fw, img.get_height()))
		fr.flip_x()
		out.blit_rect(fr, Rect2i(Vector2i.ZERO, fr.get_size()), Vector2i(f * fw, 0))
	var t := ImageTexture.create_from_image(out)
	t.set_meta(&"_ui_density", hires_of(src))
	if keep_cached:
		_mirror_cache[key] = t
	return t


# ---------------------------------------------------------------- 数据表（10-15 从 game.gd 搬来，docs/101 S5；game.gd 留同名别名）
## 开局固定预载的贴图（_ready；标题页预热法线图也按这份名单 + preload_tex_names）
const BASE_TEX := ["e_donqm", "e_donqm_move", "e_donqm_thrust", "e_donqm_kneel", "e_donqm_wound", "drifter", "dart", "crawler", "shell", "boss", "tiles", "seaweed", "coral", "shell_prop", "rock",
			"gem_small", "gem_big", "oil", "chest", "slash", "tentacle", "jelly", "light", "shadow", "player",
			"ally_sniper", "ally_caster", "ally_medic", "ally_support", "orb",
			"e_bone", "e_slider", "e_stone", "e_offspring", "e_brood", "e_pocket", "e_skimmer", "e_mother", "e_chest", "e_mimic", "e_event",
			"e_path", "e_fractal", "e_izumik", "e_ishar", "e_tear", "e_iberia", "e_carmen", "e_bishop", "e_archon", "e_immortal", "e_paranoia", "e_paranoia2", "e_bishop_feign", "e_archon_feign", "e_immortal_feign", "ebullet", "ingot", "merchant", "pickup_magnet", "pickup_heal", "drone", "drone_laser",
			"terrain_patches", "prop_pillar", "prop_wall", "prop_wreck", "terrain_ridge", "terrain_peak", "terrain_mire"]
## 敌人贴图的附加帧条后缀（_ready 按 data/enemies.json 逐个尝试；_slash / _reload / _rooting：Codex V13（卡门 / 伊比利亚 / 伊祖米克））
const ENEMY_SUFFIXES := ["_move", "_attack", "_charge", "_death", "_slash", "_reload", "_rooting", "_melee", "_wound", "_revive", "_skill", "_spin", "_reveal", "_change"]
## 美术交付的特效帧数（见 docs/05_art_handoff.md）
## 11-01 删掉从没交过图的水月旧特效 9 条（fx_s1_burst / fx_cast / fx_stun 等，docs/214 A4），只剩 fx_hit
const FXF := {"fx_hit": 4}

## 干员专属特效帧条的名字前缀（fx_<前缀>_… / proj_<前缀>_…；终结技 fx_ult_<干员>_…）→ 干员 id。
## 手机网页开局只读编队里干员的这些帧条，中途入队时补读（docs/287 §3 ①：原来全员 V6 帧条开局全读，与编队无关，约 130 MB）。
## 不在表里的前缀（公共命中 / 敌方 / 道具）照旧开局读
const OP_FX := {
	"skalter": ["skalter", "sk", "ult_skalter"], "skadi": ["skadi", "sd"], "logos": ["logos", "lo"], "lappland": ["lappland", "la"],
	"eyjafjalla": ["ey", "eyja"], "siege": ["siege", "sg"], "irene": ["irene", "ir", "irv"], "ulpianus": ["ulpianus", "ul", "ult_ulpianus"],
	"angelina": ["angelina", "an"], "gladiia": ["gladiia", "gl"], "mizuki": ["mizuki", "mz"], "hoshiguma": ["hoshiguma", "hs"],
	"wisadel": ["wisadel", "wd"], "lumen": ["lumen"], "saria": ["saria", "sa"], "specter_unchained": ["specter"], "suzuran": ["suzuran"],
	"texas": ["texas", "ult_texas"], "exusiai": ["exusiai", "ult_exusiai"], "kaltsit": ["mon3tr", "ult_kaltsit"],
}
static var _fx_tok := {}
## 前缀是 ul_ 但多人共用的地裂 / 碎石 / 尘墙（星熊、斯卡蒂终结技、推进之王连携、升级特效 levelup_v2 等都在用）：算公共，开局照读。
## 原来归到乌尔比安：手机网页编队里没有他时这几张延后、局中用到才补读，性能报告「本局干员特效读入」里就出现编队外的乌尔比安 0.2 MiB（11-12 四 Boss 连测第 2 / 4 局）
const SHARED_FX := {"fx_ul_crack_line": true, "fx_ul_crack_fork": true, "fx_ul_crack_fork2": true, "fx_ul_crack_fork3": true, "fx_ul_crack_fork4": true,
	"fx_ul_rock": true, "fx_ul_rock2": true, "fx_ul_dust_ring": true, "fx_ul_dust_wall": true}

## 帧条名 → 所属干员 id（不是干员专属特效时为 ""）
static func fx_owner(n: String) -> String:
	if not (n.begins_with("fx_") or n.begins_with("proj_")) or SHARED_FX.has(n):
		return ""
	if _fx_tok.is_empty():
		for cid in OP_FX:
			for t in OP_FX[cid]:
				_fx_tok[t] = cid
	var p: PackedStringArray = n.split("_")
	if p.size() < 2:
		return ""
	var tk: String = p[1]
	if tk == "ult" and p.size() > 2:
		tk = "ult_" + p[2]
	return str(_fx_tok.get(tk, ""))

## 美术 V6 帧条：名称 -> [帧数, fps]
const V6_FRAMES := {
	"prop_knight_frost_stake": [4, 4.0], "prop_knight_frost_stake_rise": [3, 12.0], "prop_knight_frost_stake_break": [6, 14.0],
	"fx_knight_ice_wall": [36, 30.0],
	"fx_knight_crystal_rise": [7, 28.0], "fx_knight_crystal_hold": [3, 8.0], "fx_knight_crystal_break": [10, 32.0],
	"fx_knight_ice_crest": [11, 30.0], "proj_knight_ice": [10, 18.0], "fx_knight_ice_hit": [12, 24.0],
	"fx_wisadel_cannon": [4, 12.0],
	"fx_wd_cannon_nr": [4, 12.0],   # 维什戴尔普攻炮击去蓝紫环（fx_wd_cannon 再把残留的蓝紫填充压成暗烟色；fx/wd_ring = 0 时用，docs/220 §5）
	"fx_mon3tr_claw": [4, 16.0], "fx_mon3tr_melt_slash": [4, 16.0],
	"proj_arrow": [1, 0.0], "proj_fireball": [4, 12.0], "proj_arcane": [4, 12.0],
	"fx_fire_explode": [6, 15.0], "fx_missile_explode": [6, 15.0], "fx_bullet_hit": [3, 24.0],
	"fx_arcane_hit": [4, 20.0], "fx_heal_cross": [4, 10.0],
	# 美术 V7（docs/13_art_v7_spec.md）：触手 / 水刃 / 触手桩 / 巨触 / 受击 / 击杀
	"fx_tentacle_strike": [6, 16.0],
	"proj_tide_blade_abyss": [4, 12.0],
	"fx_hit_flesh": [4, 20.0], "fx_hit_shell": [4, 20.0], "fx_hit_spirit": [4, 20.0], "fx_death_dissolve": [6, 14.0],
	# 美术 V9：最后的骑士
	"fx_knight_impact": [4, 12.0], "fx_knight_rebirth": [4, 10.0],
	# Boss 招式改版第 1 批特效（docs/95 §13，Codex 单；缺图时 fx_sprite 返回 false、各处走程序版回退）
	"fx_paranoia_gaze_hit": [4, 16.0], "fx_paranoia_stack": [6, 14.0], "fx_paranoia_howl": [6, 12.0], "fx_paranoia_aura_rune": [2, 2.0],
	"fx_ishar_song_ring": [4, 12.0], "fx_ishar_maw_red": [4, 14.0], "fx_ishar_line_muzzle": [3, 16.0],
	"fx_izumik_share": [6, 12.0], "fx_izumik_wave_rim": [4, 12.0], "fx_izumik_lamp_safe": [2, 4.0],
	"fx_knight_frost_burst": [5, 14.0], "fx_knight_frost_floor": [2, 2.0],
	"fx_saint_shell_burst": [6, 14.0],
	# 第 2 批（docs/95 §5.4 / §6.4 / §7.4；帧条 e_path_slam / e_saint_dark_lob / e_carmen_spin 由 world.boss_strip_animation 按帧数取，不在这里登记）
	"fx_path_fractal_rise": [5, 12.0], "fx_path_correct_ring": [4, 12.0], "fx_path_reflow": [3, 12.0],
	"proj_saint_shell": [2, 8.0], "fx_saint_scatter": [3, 16.0], "fx_saint_clear_ring": [4, 12.0], "fx_carmen_smash": [4, 14.0],
	# 第 3 批（docs/95 §8.4 / §9.4 / §10.4；帧条 e_bishop_attack / e_archon_attack / e_immortal_attack 在 world.boss_strip_animation）
	"fx_bishop_wave": [6, 12.0], "fx_tide_link_tile": [4, 12.0], "fx_immortal_burst": [5, 16.0],
	# 第三方开放许可素材魔改（tools/fx_import.py，docs/25 §3）：圣光 / 治疗 / 火 / 爪 / 斩 / 碎石 / 弹道
	"fx_holy_pillar": [16, 14.0], "fx_holy_pillar_amber": [16, 14.0], "fx_holy_impact": [7, 16.0],
	"fx_heal_aura_green": [5, 10.0], "fx_heal_aura_amber": [5, 10.0], "fx_circle_gold": [4, 8.0], "fx_circle_amber": [4, 8.0], "fx_shield_amber": [6, 12.0],
	"fx_flam_hit": [8, 14.0], "fx_sunburst": [16, 16.0], "proj_lavaball": [6, 12.0],
	"fx_claw_double_green": [5, 16.0], "fx_felspell": [17, 16.0], "fx_logos_s2": [17, 16.0],
	"fx_slash_arc_deep": [6, 18.0], "fx_slash_heavy_deep": [5, 16.0], "fx_water_splash": [11, 14.0],
	"fx_rock_burst": [14, 14.0], "fx_rock_spike": [10, 14.0], "proj_foxfire": [6, 12.0],
	# 第二批干员的重调色变体（tools/fx_recolor.py，帧数 / fps 与源相同）
	"fx_slash_arc_rose": [6, 18.0], "fx_slash_heavy_rose": [5, 16.0],
	"fx_slash_heavy_steel": [5, 16.0], "fx_circle_steel": [4, 8.0],
	"fx_circle_ghost": [4, 8.0],
	"fx_ink_hit": [8, 14.0], "fx_holy_pillar_ink": [16, 14.0], "fx_circle_ink": [4, 8.0],
	"proj_lumen_bolt": [6, 12.0], "fx_holy_impact_lantern": [7, 16.0],
	# ansimuz 爆炸与魔法合集（tools/fx_import.py 'dir' 模式，2026-09-26）
	# docs/54 §6 事件特效帧条（tools/gen_fx_strips.py，程序生成；有图用图、没图走原程序画法）
	"fx_beacon_ignite": [8, 16.0], "fx_beacon_ignite_lm": [8, 16.0], "fx_ember": [4, 8.0], "fx_mire_dissolve": [6, 8.0], "fx_levelup_pillar": [6, 12.0], "fx_elite_spawn": [6, 6.7],
	"fx_splash_blue": [9, 18.0],
	"fx_thrust_hit_rose": [5, 20.0], "fx_star_hit_rose": [7, 20.0], "fx_cannon_burst": [10, 20.0], "fx_cannon_burst_br": [10, 20.0], "fx_muzzle_flash": [7, 28.0],
	# Codex fx30（docs/30，双密度 @2x）：帧数 / fps 按 art/incoming/fx30_handoff.md；钙质晶体放慢到 10fps 以延长停留
	"proj_ulpianus_anchor": [2, 10.0], "fx_irene_thrust": [5, 25.0], "fx_specter_saw": [6, 24.0], "fx_specter_saw_blood": [6, 24.0],
	"fx_mizuki_s3_field": [6, 20.0], "fx_mizuki_tentacle": [6, 15.0], "fx_mizuki_tentacle_mass": [6, 15.0], "fx_suzuran_foxfire_gather": [6, 24.0],
	"fx_logos_glyph": [6, 18.0], "fx_logos_script": [4, 12.0], "fx_saria_shield_bash": [5, 20.0], "fx_saria_calcite": [8, 10.0],
	# Codex 逻各斯实机参考特效（art/incoming/logos_fx_handoff.md）
	"fx_logos_s3_orbit": [6, 10.0], "fx_logos_s3_back": [6, 10.0], "fx_logos_s3_front": [6, 10.0],
	"fx_logos_s1_link": [4, 12.0], "proj_logos_ink": [4, 12.0],
	"fx_logos_s1_chain": [4, 12.0],
	"fx_logos_s3_fan_ground": [4, 6.0], "fx_logos_s3_fan_open": [8, 16.0], "fx_logos_s3_fan_close": [6, 16.0], "fx_logos_s3_ribbon": [8, 8.0], "fx_logos_s3_slow": [4, 12.0],   # 延异视阈扇形咒域（docs/192，缺图回退程序画法）
	"proj_logos_ink_a": [4, 16.0], "proj_logos_ink_b": [4, 16.0],
	# 艾雅法拉 S2 点燃：彗星火球 + 大团熔岩爆炸（ansimuz，fx_import）
	"proj_eyja_ignite": [5, 14.0], "fx_eyja_ignite_boom": [11, 18.0], "fx_eyja_ignite_hit": [9, 21.0],
	# 第三批干员（docs/59）弹体 / 特效帧条（tools/gen_fx_batch3.py，程序生成 + @2x；锚点见 docs/25 §6）。暂未接玩法，数据干员实现时取用
	"proj_exusiai_bullet": [2, 20.0], "proj_exusiai_bullet_power": [2, 20.0], "fx_exusiai_muzzle": [3, 30.0], "fx_exusiai_muzzle_gold": [3, 30.0], "fx_exusiai_hit": [3, 24.0],
	# 能天使技能弹药换色（docs/25 §6.1，gen_fx_batch3.py EXU_VARIANTS）：S1 冰青 / S2 琥珀橙 / S3 过热白；倾泻补金色命中
	"proj_exusiai_bullet_s1": [2, 20.0], "proj_exusiai_bullet_s2": [2, 20.0], "proj_exusiai_bullet_s3": [2, 20.0],
	"fx_exusiai_muzzle_s1": [3, 30.0], "fx_exusiai_muzzle_s2": [3, 30.0], "fx_exusiai_muzzle_s3": [3, 30.0],
	"fx_exusiai_hit_s1": [3, 24.0], "fx_exusiai_hit_s2": [3, 24.0], "fx_exusiai_hit_s3": [3, 24.0], "fx_exusiai_hit_gold": [3, 24.0],
	"proj_angelina_orb": [4, 12.0], "fx_angelina_pull": [6, 15.0], "fx_angelina_levitate": [6, 10.0],
	"fx_skalter_wave": [6, 12.0], "fx_skalter_wave_dim": [6, 12.0], "fx_skalter_note": [4, 8.0],
	# 预留：Codex 原尺寸大声浪（docs/61 §5.6 扩散缓动、§10 第 17 条；还没交图，缺图时 skalter.json 回退到上面的小帧条 + 程序余波环）：
	# 8 帧 12fps（≈ 扩散 0.65 秒），1x 帧 208×120、圈心 = 帧中心，末帧外圈半径约 95（= 歌域 190 / 2 世界像素）；明 / 暗两套共用规格
	"fx_skalter_wave_big": [8, 12.0], "fx_skalter_wave_big_dim": [8, 12.0],
	# Codex 浊心斯卡蒂 S3 重绘（art/incoming/skalter_s3_handoff.md，ec06672e）：贴身绕行潮流，back / front 分层夹住本体，原点脚下 (48, 84)；orbit 是不分层预览 / 回退，不接
	# Codex 浊心斯卡蒂 S3 地面大漩涡（docs/66，art/incoming/skalter_vortex_handoff.md，b49d0047）：320×176 × 8 帧 10fps 循环，原点 (160, 88) = 帧中心；
	# 1x 像素 = 歌域外半径 / 160（fit 160），地面 ground 层、整体透明度 0.5、进出 0.45 秒淡入淡出（skalter.json S3 verb.mode 的 hold 条目）
	"fx_skalter_vortex_floor": [8, 10.0],
	"fx_hoshiguma_block": [5, 20.0], "fx_hoshiguma_sand": [4, 8.0], "fx_hoshiguma_demon_slash": [5, 20.0],
	"fx_texas_dash": [4, 20.0],
	# 德克萨斯剑雨（10-12 重做，docs/70，verb.fx_rain docs/61 §13.5）：剑 16×40（0–1 下落循环 / 2–5 插地按停留时间铺开，锚 (8, 38)）、冲击 32×24（锚 (16, 20)）、地面标记 24×12（0–2 预兆 / 3–5 焦痕，锚帧中心）
	# 终结技第一批 5 人（Codex 交付 codex/art 9d57cf262，art/incoming/ult_batch1_1029/manifest.json；docs/198 §8 / docs/199）
	"fx_ult_texas_slash_front": [8, 24.0], "fx_ult_texas_scar_back": [4, 10.0], "fx_ult_texas_sword_front": [6, 20.0],
	"fx_ult_exusiai_burst_front": [6, 30.0], "fx_ult_exusiai_lock_orbit": [8, 24.0],
	"fx_ult_skalter_seaborn_front": [10, 12.0], "fx_ult_skalter_seaborn_back": [6, 12.0], "fx_ult_skalter_beam_front": [6, 24.0], "fx_ult_skalter_domain_back": [6, 10.0],
	"fx_lk_tx1": [1, 0.0], "fx_lk_tx2": [1, 0.0], "fx_lk_tx3": [1, 0.0], "fx_lk_sd_trail": [1, 0.0],   # 技能连携 A 组（docs/199 §7.14）
	"fx_irv_seal": [1, 0.0], "fx_irv_chain1": [1, 0.0], "fx_irv_chain2": [1, 0.0], "fx_irv_chain3": [1, 0.0], "fx_irv_chain4": [1, 0.0], "fx_irv_smear1": [1, 0.0], "fx_irv_smear2": [1, 0.0], "fx_irv_smear3": [1, 0.0], "fx_irv_smear4": [1, 0.0],   # 艾丽妮终结技「宣判」（docs/199 §7.15）
	"fx_ir_slash1": [1, 0.0], "fx_ir_slash2": [1, 0.0], "fx_ir_slash3": [1, 0.0], "fx_ir_smoke1": [1, 0.0], "fx_ir_smoke2": [1, 0.0], "fx_ir_smoke3": [1, 0.0], "fx_ir_smoke4": [1, 0.0], "fx_ir_gale": [1, 0.0], "fx_la_x1": [1, 0.0], "fx_la_x2": [1, 0.0], "fx_la_x3": [1, 0.0], "fx_la_x4": [1, 0.0], "fx_la_ring2": [1, 0.0], "fx_la_ring3": [1, 0.0], "fx_la_ring4": [1, 0.0], "fx_la_whirl": [1, 0.0], "fx_lo_rune": [1, 0.0], "fx_lo_glyph1": [1, 0.0], "fx_lo_glyph2": [1, 0.0], "fx_lo_glyph3": [1, 0.0], "fx_lo_glyph4": [1, 0.0], "fx_sd_wave": [1, 0.0], "fx_sd_blast1": [1, 0.0], "fx_sd_blast2": [1, 0.0], "fx_sd_blast3": [1, 0.0], "fx_sd_blast4": [1, 0.0], "fx_sd_cleave": [1, 0.0], "fx_sd_wall1": [1, 0.0], "fx_sd_wall2": [1, 0.0],   # pixfx 大贴图：艾丽妮 / 拉普兰德 / 逻各斯 / 斯卡蒂（docs/199 §7.10）
	"fx_ult_kaltsit_melt_front": [8, 24.0], "fx_ult_kaltsit_crack_back": [6, 20.0], "fx_ult_kaltsit_rebuild_orbit": [12, 16.0],
	"fx_ult_ulpianus_anchor_front": [4, 0.0], "fx_ult_ulpianus_chain_front": [2, 12.0], "fx_ult_ulpianus_crack_back": [6, 20.0], "fx_ult_ulpianus_burst_front": [8, 20.0],
	"fx_ul_crack_line": [1, 0.0], "fx_ul_rock": [4, 0.0], "fx_ul_dust_ring": [1, 0.0], "fx_ul_crack_fork": [1, 0.0], "fx_ul_dust_wall": [1, 0.0], "fx_sk_beam": [1, 0.0], "fx_sk_blast": [1, 0.0], "fx_sk_flash": [1, 0.0], "fx_sg_shock": [1, 0.0], "fx_gl_vortex": [1, 0.0], "fx_px_burst1": [8, 9.0], "fx_px_burst2": [8, 9.0], "fx_px_burst_s": [8, 9.0], "fx_mz_tent": [1, 0.0], "fx_hs_crack": [1, 0.0], "fx_hs_ring": [1, 0.0], "fx_ws_crater": [4, 0.0], "fx_wd_cannon": [4, 12.0], "fx_wd_cannon_br": [4, 12.0], "fx_ey_rock": [2, 0.0], "fx_ey_pool": [1, 0.0], "fx_ey_steam": [1, 0.0], "fx_ey_bomb": [1, 0.0], "fx_ey_pumice": [4, 0.0], "fx_ey_fount": [1, 0.0], "fx_sa_funnel1": [1, 0.0], "fx_sa_funnel2": [1, 0.0], "fx_sa_air": [1, 0.0], "fx_dust_seq": [7, 10.0], "fx_ey_fork1": [1, 0.0], "fx_ey_fork2": [1, 0.0], "fx_ey_fork3": [1, 0.0], "fx_ey_fork4": [1, 0.0], "fx_an_core": [1, 0.0], "fx_an_crater": [1, 0.0], "fx_ul_crack_fork2": [1, 0.0], "fx_ul_crack_fork3": [1, 0.0], "fx_ul_crack_fork4": [1, 0.0], "fx_ul_rock2": [4, 0.0], "fx_sg_shock2": [1, 0.0], "fx_sg_shock3": [1, 0.0], "fx_sg_fork1": [1, 0.0], "fx_sg_fork2": [1, 0.0], "fx_sg_fork3": [1, 0.0], "fx_sg_fork4": [1, 0.0], "fx_ey_pool_pxe": [1, 0.0], "fx_ey_steam_pxe": [1, 0.0], "fx_ey_bomb_pxe": [1, 0.0], "fx_ey_pumice_pxe": [4, 0.0], "fx_ey_fount_pxe": [1, 0.0], "fx_ey_fork1_pxe": [1, 0.0], "fx_ey_fork2_pxe": [1, 0.0], "fx_ey_fork3_pxe": [1, 0.0], "fx_ey_fork4_pxe": [1, 0.0],   # pixfx 大贴图：乌尔比安裂地 / 浊心斯卡蒂吐息 / 凯尔希爆点（docs/199 §7.6–7.7）
	# 终结技第二批 Codex 单（art/incoming/ult_batch2_1029）的 front / back 帧条登记 11-01 删掉：素材没交，全部由程序特效做完（docs/199、docs/214 A4）
	"op_vulpis_walk": [8, 10.0], "op_vulpis_slash": [8, 0.0],   # 忍冬本体（Spine 自产，docs/207 §6.3）：铃兰终结技走路进场 + 拔刀斩（斩帧由 ult_fx_c 逐帧指定）
	"fx_texas_blade": [6, 20.0], "fx_texas_rain_mark": [6, 12.0],
	# Codex 精英化第 1 批（docs/93 §1，art/incoming/elite_art_1_manifest.json；接入见 docs/91 第 1 批）：帧数 / fps 按 manifest，原点写在各干员 JSON 的 anchor。
	# fx_hoshiguma_slash_rose / fx_exusiai_pierce_gold 是 Codex 这批交来时覆盖了已有的 fx_slash_heavy_rose（艾丽妮用）/ fx_exusiai_hit_gold（倾泻用），
	# 规格不同（4 帧 35×34 / 5 帧 24×24），改名成本批专用，原文件恢复原样
	"fx_angelina_halt": [5, 14.0], "fx_angelina_well_back": [8, 10.0], "fx_angelina_well_front": [8, 10.0], "fx_angelina_well_open": [5, 14.0],
	"fx_angelina_well_close": [5, 14.0], "fx_angelina_float_dust": [4, 8.0],
	"proj_exusiai_bullet_t1": [2, 20.0], "proj_exusiai_bullet_t2": [2, 20.0], "proj_exusiai_bullet_t3": [2, 20.0], "fx_exusiai_pierce_gold": [5, 20.0],
	"fx_exusiai_halo": [8, 10.0], "fx_exusiai_blessed_flash": [4, 20.0],
	"fx_hoshiguma_slash_rose": [4, 20.0], "fx_hoshiguma_guard_glow": [6, 10.0], "proj_hoshiguma_sawshield": [8, 24.0], "fx_hoshiguma_saw_spark": [4, 20.0],
	"fx_mon3tr_slam_ring": [6, 16.0],
	"fx_texas_pin_sword": [4, 12.0], "fx_texas_pin_shatter": [5, 18.0], "fx_texas_sword_drop": [5, 20.0],
	# 手写干员迁积木（docs/61 §17）：斯卡蒂成长线帧条原来由 skadi.gd 自己按帧切，积木的 fx 条目要登记在这里（帧数 / fps 同原脚本）
	"fx_skadi_surge": [6, 14.0], "fx_skadi_wave": [6, 14.0],
	# Codex 精英化第 2 批（docs/93 §2，art/incoming/elite_art_2_manifest.json；接入见 docs/91 §24）：帧数 / fps 按 manifest，原点写在各干员 JSON 的 anchor（缺省帧中心）。
	# 人物帧条 op_skadi_leap_strike / op_ulpianus_throw 登记在各干员 JSON 的 sprites（leap_strike / throw）
	"fx_logos_soul_rune_1": [4, 8.0], "fx_logos_soul_rune_2": [4, 8.0], "fx_logos_soul_rune_3": [4, 8.0],
	"fx_logos_chain_tile": [6, 12.0], "fx_logos_chain_pulse": [4, 20.0], "fx_logos_chain_anchor": [6, 12.0],
	"fx_eyja_melt_crack": [6, 8.0], "proj_eyja_lava_lob": [4, 16.0], "fx_eyja_lava_pool": [8, 10.0], "fx_eyja_lava_splash": [6, 18.0],
	"fx_skadi_leap_splash": [6, 18.0], "proj_skadi_surge_blade": [4, 16.0], "fx_skadi_surge_hit": [5, 18.0], "fx_skadi_surge_release": [4, 18.0],
	# 拉普兰德 / 歌蕾蒂娅（Codex 199d7b73 + skill_completion，docs/122 / 123 §6）：刀光、剑气弹体、倒钩头、到位冲击、牵引水带、水龙卷 open / loop / close
	"fx_lappland_slash": [4, 10.0], "proj_lappland_sword": [4, 16.0], "proj_gladiia_hook": [4, 16.0], "fx_gladiia_ram": [6, 18.0], "fx_gladiia_pull": [4, 10.0],
	"fx_gladiia_tornado_open": [6, 20.0], "fx_gladiia_tornado_loop": [6, 12.0], "fx_gladiia_tornado_close": [6, 15.0], "fx_gladiia_water_glide": [4, 10.0],
	"fx_ulpianus_chain_tile": [2, 12.0],
	"fx_ulpianus_drag_dust": [4, 14.0],
	# Codex 精英化第 3 批（docs/93 §3，art/incoming/elite_art_3_manifest.json；接入见 docs/91 §25）：帧数 / fps 按 manifest。
	# 人物帧条 op_specter_unchained_doll_spin / op_irene_finisher 登记在各干员 JSON 的 sprites（doll_spin / finisher）
	"fx_specter_inward_ripple": [6, 18.0], "fx_specter_doll_appear": [5, 18.0], "fx_specter_doll_burst": [6, 18.0],
	"fx_mizuki_tentacle_curl": [4, 14.0], "fx_mizuki_jelly_dart": [6, 14.0], "fx_mizuki_jelly_sting": [5, 18.0], "fx_mizuki_bind_ring": [6, 10.0],
	"fx_irene_lift_arc": [4, 20.0], "fx_irene_crescent_wide": [5, 20.0], "fx_irene_gun_burst": [3, 24.0],
	"fx_lumen_refract_hit": [4, 20.0], "fx_lumen_beam": [4, 20.0], "fx_lumen_beam_flare": [5, 20.0], "fx_lumen_beam_flare_lm": [5, 20.0], "fx_lumen_beam_hit": [4, 20.0],
	# Codex 精英化第 4 批（docs/93 §4，art/incoming/elite_art_4_manifest.json；接入见 docs/91 §26）：帧数 / fps 按 manifest。
	# 重画的 fx_wisadel_soul / fx_wisadel_mark（9140fe7b，尺寸帧数同原文件）照原规格切帧，不在这里登记
	"fx_siege_pebbles": [6, 16.0], "fx_siege_rock_spike": [7, 18.0], "fx_siege_fissure_tile": [4, 12.0],
	"fx_suzuran_seal": [6, 10.0], "fx_suzuran_bigfox_trail": [5, 12.0],
	"fx_wisadel_gift_mark": [6, 10.0], "op_wisadel_soul_native_die": [12, 12.0], "proj_wisadel_soul_shell": [2, 20.0],
	"fx_saria_amber_spot": [4, 8.0], "fx_saria_pillar_rise": [5, 20.0], "fx_saria_pillar_idle": [4, 6.0], "fx_saria_pillar_break": [6, 18.0],
	# Codex 精英化第 5 批（docs/93 §5，art/incoming/elite_art_5_manifest.json；接入见 docs/91 §27）：浊心斯卡蒂余音回声环、海嗣小歌域。
	# 海嗣本体帧条 op_skalter_ishar_* 是人物帧条，登记在 skalter.json sprites（extra_sprites）
	"fx_skalter_echo_ring": [5, 14.0], "fx_skalter_seaborn_zone": [8, 10.0],
	# 美术 V8 新敌人（art/incoming/enemy_v8_handoff.md）：本体 / 移动 / 攻击按 enemies.json 的 tex 自动加载，这里登记附加帧条
	"e_reaper_dormant": [4, 3.0], "e_reaper_awaken": [6, 10.0], "e_tracer_enraged": [2, 5.0], "proj_floater_nerve": [4, 12.0], "proj_knight_spear": [2, 12.0], "prop_ice_stake": [2, 4.0], "prop_ice_stake_break": [4, 12.0], "prop_ice_pillar": [4, 4.0], "prop_ice_pillar_rise": [3, 12.0], "prop_ice_pillar_break": [6, 14.0], "prop_lamp_post": [3, 4.0], "proj_rock_shard": [4, 12.0], "proj_acid": [2, 8.0], "proj_nova": [4, 10.0], "fx_acid_splash": [4, 12.0],
	# Codex 怪物攻击特效第 1 批（docs/96 §1.1）投嗣育母：投出的拟嗣弹体（缺图时用 e_brood 帧缩小旋转）/ 出手（缺图时无）/ 落地孵化（缺图时 fx_acid_splash + 拟嗣直接出现）
	"proj_mother_brood": [4, 12.0], "fx_mother_throw": [4, 16.0], "fx_brood_land": [6, 14.0],
	# Codex 怪物攻击特效第 1 批（docs/96 §1.2–1.4，art/incoming/enemy_fx_1_manifest.json）：帧数 / fps 按 manifest；
	# 漂移体侵蚀弹 + 发射口 + 命中（蓝）/ 侵蚀变体（紫蓝，喷吐者酸弹命中用）；囊海爬行者鼓胀帧条（10fps 不循环、停末帧）+ 破膜 back / front（同原点 (24,28)）+ 地面残留；
	# 喷吐者酸团（沿 lob 轨迹）+ 落点溅射（地面层）。enemies.json 的 shot_tex / muzzle_fx / hit_fx / lob_tex / land_fx 引用；缺图回退原程序画法
	"proj_skimmer_corrode": [4, 16.0], "fx_skimmer_muzzle": [3, 20.0], "fx_corrode_hit": [5, 18.0], "fx_corrode_hit_acid": [5, 18.0],
	"e_pocket_swell": [4, 10.0], "fx_pocket_burst_back": [6, 16.0], "fx_pocket_burst_front": [6, 16.0], "fx_pocket_puddle": [4, 8.0],
	"proj_spitter_acid": [4, 12.0], "fx_spitter_land": [6, 14.0],
	# 第 2 批（docs/96 §2，Codex 未交，先登记）：飘航者神经弹命中；收割者镰肢 / 引痕者触须刺击（含狂暴版）/ 巢涌者触须横扫（enemies.json atk_fx，boss_ai._atk_fx 挂点）
	"fx_nerve_hit": [4, 18.0], "fx_reaper_scythe": [4, 18.0], "fx_tracer_thrust": [4, 20.0], "fx_tracer_thrust_enraged": [4, 24.0], "fx_nest_sweep": [5, 16.0],
	# 第 3 批（docs/96 §3，Codex 未交，先登记；fps 本单没写的按同类取）：凿石者碎石命中、箱形恐鱼咬合（enemies.json atk_fx，telegraph._atk_fx）、子代孢子弹（shot_tex）、狂奔者自爆（blast_fx）、滑动者冲刺水痕（dash_fx，地面层）
	"fx_rock_hit": [4, 16.0], "fx_mimic_bite": [4, 20.0], "proj_offspring_spore": [4, 12.0], "fx_runner_blast": [6, 16.0], "fx_slider_dash": [4, 12.0], "fx_goo_blob": [6, 1.0], "fx_icebrk_crack": [2, 1.0],
	# >>> enemy_redraw 死亡帧条（tools/install_enemy_redraw.py 生成，别手改）
	"e_archon_death": [8, 8.0], "e_bishop_death": [8, 5.7], "e_bone_death": [6, 6.0], "e_brood_death": [6, 10.0],
	"e_floater_death": [6, 5.0], "e_founder_death": [6, 6.0], "e_fractal_death": [6, 4.5], "e_immortal_death": [8, 8.0],
	"e_ishar_death": [8, 8.0], "e_ishar_t_death": [8, 8.0], "e_skad_t_death": [11, 8.3], "e_izumik_death": [8, 3.7], "e_izu_death": [10, 8.3], "e_syboy_death": [11, 8.1], "e_syfrac_death": [6, 10.0], "e_syevil_death": [10, 8.93], "e_symon_death": [10, 9.6], "e_symonb_death": [10, 9.6], "e_udga_death": [12, 6.98], "e_udgb_death": [12, 6.98], "e_izukid_death": [6, 10.0], "e_knight_death": [4, 3.1], "e_donq_ride_death": [10, 7.7],
	"e_donqe_death": [10, 7.7], "e_mimic_death": [8, 8.0], "e_mother_death": [8, 7.1], "e_nest_death": [6, 5.1],
	"e_offspring_death": [6, 6.0], "e_paranoia_death": [8, 8.0], "e_paranoia_phase2_death": [8, 8.0], "e_path_death": [8, 4.4],
	"e_pocket_death": [8, 8.0], "e_reaper_death": [6, 6.0], "e_runner_death": [6, 6.0], "e_saint_dark_death": [8, 3.4],
	"e_saint_death": [8, 3.4], "e_skimmer_death": [8, 8.0], "e_slider_death": [6, 3.6], "e_spitter_death": [6, 4.7],
	"e_stone_death": [6, 6.0], "e_tear_death": [6, 7.5], "e_tracer_death": [6, 6.0],
	# <<< enemy_redraw
	# >>> sami 死亡帧条（tools/install_sami_enemies.py 生成，别手改）
	"e_sami_blade_death": [8, 8.0], "e_sami_bslime_death": [6, 6.0], "e_sami_breaker_death": [6, 6.0], "e_sami_caster_death": [6, 6.0], "e_sami_cresson_death": [10, 1.7],
	"e_sami_drone_death": [6, 12.0], "e_sami_frostd_death": [8, 8.0], "e_sami_hound_death": [6, 6.0], "e_sami_husk_death": [6, 6.0],
	"e_sami_icebug_death": [6, 6.0], "e_sami_khan_death": [8, 3.2], "e_sami_lead_death": [12, 12.0], "e_sami_lion_death": [8, 2.7],
	"e_sami_mhshep_death": [6, 6.0], "e_sami_rockback_death": [6, 6.0], "e_sami_shadow_death": [6, 6.0], "e_sami_shaman2_death": [8, 4.4],
	"e_sami_shaman_death": [8, 4.4], "e_sami_snmage_death": [6, 6.0], "e_sami_snsbr_death": [6, 6.0], "e_sami_uamord_death": [8, 9.6],
	"e_sami_uterer2_death": [6, 6.0], "e_sami_uterer_death": [6, 6.0], "e_sami_vine2_death": [10, 5.0], "e_sami_vine_death": [10, 5.0],
	"e_sami_vinebox_death": [6, 6.0], "e_sami_wanderer_death": [8, 8.0], "e_sami_warrior_death": [8, 12.0], "e_sami_will_death": [8, 7.3],
	# <<< sami
	# 危机合约「进阶杂兵」第一批（docs/425 §12.31，tools/spine_px_adv.py）：死亡帧条同基础型帧数 / fps；收割者休眠 / 唤醒同基础型；
	# 退行三种的残骸单帧（_remains，run/enemies.add_remains 用地面层帧条画，寿命另设）
	"e_slider_adv_death": [6, 3.6], "e_spitter_adv_death": [6, 4.7], "e_runner_adv_death": [6, 6.0], "e_floater_adv_death": [6, 5.0],
	"e_reaper_adv_death": [6, 6.0], "e_founder_adv_death": [6, 6.0], "e_tracer_adv_death": [6, 6.0], "e_nest_adv_death": [6, 5.1],
	"e_sami_snsbr_adv_death": [6, 6.0], "e_sami_mhshep_adv_death": [6, 6.0],
	"e_reaper_adv_dormant": [4, 3.0], "e_reaper_adv_awaken": [6, 10.0],
	"e_founder_adv_remains": [1, 1.0], "e_tracer_adv_remains": [1, 1.0], "e_nest_adv_remains": [1, 1.0],
}

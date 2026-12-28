extends Control
## 图鉴：干员 / 敌人 / 精英 / Boss / 道具 / 藏品 / 结局。版式 C4'（docs/58 §8 / §11，10-11 用户定）：左暗舞台 + 右浅色终端面板、
## 平行四边形页签、黄黑警示条、警示黄 #FFCE00（docs/37：只用于图鉴）；干员页三页签 档案 / 技能 / 成长。
## 从标题菜单打开（斜切黑带转场）；Q/E 或点击切换分页，方向键或点击选择条目（最左一列再 ← 进职业轨），Z/X 或点击切换动作/形态，
## Enter / 1–3 或点击切换干员页签，Esc 返回；手柄经 Pad 翻译成同样的键；触屏用 740×360 手机版式。

const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 主题数据路径门面（docs/359 §2）
const UI = preload("res://scripts/ui.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")   # 局内键名按当前绑定（可改键）
const A = preload("res://scripts/art.gd")
const D = preload("res://scripts/data.gd")
const DmgCurve = preload("res://scripts/run/dmg_curve.gd")
const Doctor = preload("res://scripts/characters/doctor.gd")
const Character = preload("res://scripts/characters/character.gd")
const Roster = preload("res://scripts/core/roster.gd")   # 干员解锁（docs/109 §12）：未解锁的干员在图鉴里显示锁定
const Bal = preload("res://scripts/core/balance.gd")
const Ult = preload("res://scripts/run/ult.gd")
const Bond = preload("res://scripts/run/link_bond.gd")   # 羁绊连携（docs/217）：图鉴连携栏列羁绊   # 终结技 / 连携技名称表（图鉴技能页两行）
const UIMo = preload("res://scripts/ui_motion.gd")
const InitialStats = preload("res://scripts/screens/initial_stats.gd")
const EventBook = preload("res://scripts/core/event_book.gd")   # 事件页（docs/184 §11）

const TABS := [
	{"cn": "干员", "en": "OPERATOR"},
	{"cn": "敌人", "en": "ENEMY"},
	{"cn": "精英", "en": "ELITE"},
	{"cn": "Boss", "en": "BOSS"},
	{"cn": "道具", "en": "ITEM"},
	{"cn": "藏品", "en": "RELIC"},
	{"cn": "结局", "en": "ENDING"},
	{"cn": "事件", "en": "EVENT"},
]
const TAB_EVENT := 7
## 结局的显示顺序（编号 Ⅰ–Ⅳ）：waves.json endings 的 no（docs/368 §1，原 ENDING_ORDER 写死）

## 敌人图鉴说明（机制按本作实现）
## 敌人图鉴的机制说明：enemies.json 的 gallery 字段（docs/368 §1，原 ENEMY_DESC 写死 25 种），没写的用 desc
const RelicDb = preload("res://scripts/core/relic_db.gd")
var lore: Dictionary = {}       # data/lore.json
var relic_db: RefCounted
var scroll := 0                 # 网格滚动的行数
var font: Font
var t := 0.0
var tab := 0
var sel := 0
var form := 0
var form_t := 0.0
var entries: Array = []
## 攻击演示：把 game.tscn 以 demo_op 模式放进 SubViewport，在展示台位置画出来（见 scripts/run/demo.gd）
var demo_vp: SubViewport
var demo_game: Node
var demo_id := ""
## 手动切换（2026-09-26 用户要求）：阶段 0 精零 / 1 精一 / 2 精二；动作 -1 轮播 / 0–2 只放该技能 / 3 只普攻。换干员时保留，方便横向比较
var demo_stage := 2
var enemy_demo_mode := 0
var demo_mode := -1
## 干员详情的信息页：档案 / 技能 / 成长（docs/58 §11，10-11 用户定：不要藏品契合、不要战绩；旧「数值」页并进技能页顶部的大数字）
var info_tab := 0
const INFO_TABS := ["档案", "属性", "技能", "成长"]   # 属性：主控数值表（与选人「属性」页同源，InitialStats.sheet）
func _ready() -> void:
	lore = ThemePack.load_merged("lore")   # 干员档案（共享）+ 本主题敌人档案（docs/368 §4）
	relic_db = RelicDb.new()
	relic_db.load_files()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = load("res://fonts/ui.ttf")
	# 画面分三层：背后层（舞台）→ 背缓冲拷贝 → 玻璃层（面板底磨砂）→ 本节点（顶栏 / 名册 / 面板正文）
	back_ci = Control.new()
	bbc = BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	glass_ci = Control.new()
	for c in [back_ci, bbc, glass_ci]:
		c.show_behind_parent = true
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	back_ci.draw.connect(_draw_back)
	glass_ci.draw.connect(_draw_glass)
	var sh = load("res://shaders/ui_glass.gdshader")
	if sh is Shader:
		glass_mat = ShaderMaterial.new()
		glass_mat.shader = sh
		glass_mat.set_shader_parameter("tint", Color(UI.C_L_BG.r, UI.C_L_BG.g, UI.C_L_BG.b, 0.70))
	if Cfg.dev_args().has("--noglassfx") or not Cfg.screen_copy_ok():
		glass_fx = false   # 手机网页 / 苹果 WebKit 不中途拷屏（Cfg.screen_copy_ok，10-14 iPhone 图鉴只剩舞台）：平涂 UI.C_L_GLASS
	bbc.visible = glass_on()
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	glow_tex = gt


## 手机网页：图鉴打开期间新读进贴图缓存的（各干员动作帧条、演示局读的特效、敌人图鉴）关图鉴时拿掉（docs/319 §2）。--bal=web/mobile_gallery_trim=0 退回
var _pre_cache := {}

static func _mobile_trim() -> bool:
	return Cfg.mobile_web() and Cfg.mobile_knob("mobile_gallery_trim", 1.0)


func open() -> void:
	if not visible:
		load("res://scripts/core/crash_box.gd").opened("图鉴")   # 闪退报告开局信息（docs/332 §4）；原来记在 _ready，标题页一建图鉴就算「打开 1 次」（11-12 四 Boss 连测每页都报 1 次）
	if _mobile_trim() and not visible:
		_pre_cache = A.cache_keys()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	_build()
	_restart_open()
	_skip()   # 10-22 用户：进图鉴不要入场动效（卡片浮现 / 面板滑入），直接出现；换页、换干员的动效不变
	_logo_start()   # 11-05 用户：先显示罗德岛标志再进图鉴（_draw_logo_intro，0.55 秒短版）
	_warm_demo()


## 「演示」首点卡顿（10-21）：进图鉴后后台编译干员脚本、分帧把一局要用的贴图读进缓存（_process 里每帧 4 毫秒），
## 演示建局时就只剩建节点。只做一次；标题页启动不受影响。
static var _warmed := false
var _warm_wait := false   # 对局脚本还在后台编：编完再排贴图名单（_process）

func _warm_demo() -> void:
	if _warmed or DisplayServer.get_name() == "headless":
		return
	_warmed = true
	ResourceLoader.load_threaded_request("res://scripts/characters/data_operator.gd")
	if _mobile_trim():
		return   # 手机网页不预读整局贴图（docs/319 §2：全员 V6 特效 + 全部敌人 + 白剪影约 260 MB，真机开局 600 MB 的大头）；演示首点现读，慢一点
	var icons: Array = []
	for r in relic_db.implemented():
		icons.append("relic_" + str(r.id))
	A.warm_begin(icons, [])   # 藏品页 260 多个图标先读：以前点进藏品页时一口气读，停 0.14 秒
	_warm_wait = true


func _warm_lists() -> void:
	_warm_wait = false
	var G = load("res://scripts/screens/title_base.gd")._game()   # 对局脚本桌面由标题页在后台编好（title_base.pre_bg_step）；网页在这里逐个读（docs/50 §51）
	var enemies: Array = []   # 敌人帧条：一局开局要算白色剪影（受击闪白）
	for k in D.ENEMIES:
		var tn: String = D.ENEMIES[k].tex
		if not enemies.has(tn):
			enemies.append(tn)
			for suffix in A.ENEMY_SUFFIXES:
				enemies.append(tn + suffix)
	A.warm_begin(G.preload_tex_names() + G.demo_warm_names(), enemies)


## 「返回」键在屏幕（本节点局部）坐标里的矩形（主界面引导框它；hits 每次绘制重建，桌面 / 手机各一份）；还没画过返回空
func back_screen_rect() -> Rect2:
	for h in hits:
		if h[1] == "back":
			var r: Rect2 = h[0]
			return Rect2(r.position * dk + doff, r.size * dk)
	return Rect2()


func close() -> void:
	visible = false
	rail_focus = false
	_demo_stop()
	if OS.has_feature("web"):
		ev_cg.clear()   # 桌面留着（23 张约 80 MB 显存，离开标题页就放）：再进事件页不用重读
	Sfx.play("ui_ok")
	if _mobile_trim() and not _pre_cache.is_empty():
		var nd: int = A.drop_new(_pre_cache)
		_pre_cache = {}
		if not Cfg.dev_args().is_empty():
			print("PF GALTRIM dropped=%d" % nd)


## 启动 / 切换演示：同一干员不重建
func _demo_start(cid: String, sz: Vector2i) -> void:
	if demo_id == cid and demo_vp != null:
		if demo_vp.size != sz:
			demo_vp.size = sz
		return
	_demo_stop()
	demo_vp = SubViewport.new()
	demo_vp.size = sz
	demo_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	demo_vp.handle_input_locally = false
	add_child(demo_vp)
	load("res://scripts/screens/title_base.gd").game_pre()
	demo_game = load("res://game.tscn").instantiate()
	demo_game.demo_op = cid
	demo_game.demo_sys.configure(demo_stage, demo_mode)
	demo_vp.add_child(demo_game)
	demo_id = cid


## 敌人预览复用同一 game 场景，但逐帧由独立 enemy_demo 模块运行正式敌方 AI。
func _enemy_demo_start(eid: String, sz: Vector2i) -> void:
	if demo_id == "enemy:" + eid and demo_vp != null:
		demo_vp.size = sz
		return
	_demo_stop()
	demo_vp = SubViewport.new()
	demo_vp.size = sz
	demo_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	demo_vp.handle_input_locally = false
	add_child(demo_vp)
	load("res://scripts/screens/title_base.gd").game_pre()
	demo_game = load("res://game.tscn").instantiate()
	demo_game.demo_op = "mizuki"    # 沿用演示场景的 HUD、音乐、玩家输入隔离
	demo_game.demo_enemy = eid
	demo_game.enemy_demo.configure(enemy_demo_mode)
	demo_vp.add_child(demo_game)
	demo_id = "enemy:" + eid


## 点击阶段 / 动作按钮：未解锁的技能（阶段不够）不响应
func _demo_click(kind: String, v: int) -> void:
	if kind in ["enemy_phase", "enemy_replay"]:
		if kind == "enemy_phase":
			enemy_demo_mode = v
		if demo_game != null:
			demo_game.enemy_demo.configure(enemy_demo_mode)
		Sfx.play("ui_move")
		return
	if kind == "stage":
		demo_stage = v
		if demo_mode >= 0 and demo_mode <= 2 and demo_mode > demo_stage:
			demo_mode = -1   # 降阶段后当前技能还没解锁：回到轮播
	else:
		if v >= 0 and v <= 2 and v > demo_stage:
			return
		demo_mode = v
	if demo_game != null:
		demo_game.demo_sys.configure(demo_stage, demo_mode)
	Sfx.play("ui_move")


func _demo_stop() -> void:
	if demo_vp != null:
		demo_vp.queue_free()
	demo_vp = null
	demo_game = null
	demo_id = ""


func _process(delta: float) -> void:
	if not visible:
		return
	if _warm_wait and load("res://scripts/screens/title_base.gd").pre_bg_step():
		_warm_lists()
	A.warm_step(4000)
	UIMo.advance(delta)
	_intro_rec_tick()
	t += delta
	form_t += delta
	# 悬停：120 ms 抬 4 px（触屏不认悬停；减少动态时直接到位）
	var hov := -1
	if not phone() and not Pad.touch:
		var mp := _design(get_local_mouse_position())
		for h in hits:
			if h[1] == "card" and h[0].has_point(mp):
				hov = h[2]
	for i in vlist:
		var target := 1.0 if (i == hov and i != sel) else 0.0
		var cur: float = hover.get(i, 0.0)
		if cur != target:
			hover[i] = target if UIMo.rm() else move_toward(cur, target, delta / 0.12)
	bbc.visible = glass_on()
	queue_redraw()
	back_ci.queue_redraw()
	glass_ci.queue_redraw()


# ---------------------------------------------------------------- 数据
func _anim(label: String, name: String, fps: float, loop := true, fine := false) -> Dictionary:
	var tx: Texture2D = A.tex_hi(name) if fine else A.tex(name)   # fine：博士没有「演示」，动作也用精细版，和旁边的干员一样细
	var frames := 1
	if tx != null:
		frames = max(1, tx.get_width() / tx.get_height()) if tx.get_width() >= tx.get_height() * 2 else 1
		# 重画帧条（10-23）宽高比不等于帧数：读 enemy_redraw.json 的真实帧数，速度 = 帧数 / 原作时长
		var rd := A.enemy_redraw(name)
		if not rd.is_empty():
			frames = int(rd.frames)
			fps = A.enemy_loop_fps(name, fps)
			loop = bool(rd.get("loop", loop))
	return {"label": label, "tex": tx, "frames": frames, "fps": fps, "loop": loop}


func _anim_n(label: String, name: String, frames: int, fps: float, loop := true) -> Dictionary:
	# 重画帧条（10-23）的真实帧数以 enemy_redraw.json 为准（docs/137 §7：按旧的 2 帧切，一格里并排出现好几只）
	var rd := A.enemy_redraw(name)
	if not rd.is_empty():
		frames = int(rd.frames)
		fps = A.enemy_loop_fps(name, fps)
	return {"label": label, "tex": A.tex(name), "frames": frames, "fps": fps, "loop": loop}


## 干员 json 的 sprites 项：字符串（帧数按宽高比推算）或 {tex, frames, fps}
func _sprite_form(label: String, v, fps: float, loop: bool) -> Dictionary:
	if v is String:
		return _anim(label, v, fps, loop)
	var result := _anim_n(label, v.tex, int(v.get("frames", 2)), float(v.get("fps", fps)), loop)
	if v.get("attack_timing", {}).has("frame_durations"):
		result["frame_durations"] = v.attack_timing.frame_durations
	elif v.has("frame_durations"):
		result["frame_durations"] = v.frame_durations
	elif v.has("attack_timing"):
		var t: Dictionary = v.attack_timing
		var ds := []
		for i in int(v.frames):
			ds.append(float(t.fire_time) / int(v.fire) if i < int(v.fire) else (float(t.duration) - float(t.fire_time)) / (int(v.frames) - int(v.fire)))
		result["frame_durations"] = ds
	return result


## 博士动画预览：data/doctor.json 的 sprites
func _doctor_forms(dd: Dictionary) -> Array:
	var sp: Dictionary = dd.get("sprites", {})
	var out: Array = []
	for kind in [["待机", "idle", 4.0], ["跑步", "run", 10.0], ["受击", "hurt", 10.0], ["倒下", "death", 6.0]]:
		var n = sp.get(kind[1], "")
		if n is String and n != "" and A.tex(n) != null:
			out.append(_anim(kind[0], n, kind[2], kind[1] != "death", true))   # 倒下播一次停在末帧；帧数按图的宽高比算（12-28：待机换成 8 帧后这里还写着 4，一格里挤出两个博士）
	return out


func _build() -> void:
	entries.clear()
	match tab:
		0:
			# 干员：data/characters/*.json（新干员自动出现）；顺序同选人页：封面干员水月在前，其余按职业；博士放最后
			var ops: Array = []
			for cid in Character.list_ids():
				var cdef: Dictionary = _op_def(cid)
				if not bool(cdef.get("recruitable", true)) and Roster.active():   # 11-19：未上线（recruitable=false）的新干员不进图鉴，免得显示「用寻访凭证解锁」却永远抽不到；调试版 / 测试局照常显示
					continue
				var oe: Dictionary = _op_entry(cid, cdef)
				oe["first"] = bool(cdef.get("list_first", false))   # list_first：干员 json（封面干员水月排第一）
				if not Roster.is_unlocked(cid):   # 干员页只认名册（Roster.is_unlocked 与寻访「未解锁 N 名」同一来源；调试版 / 测试局名册视为全开）
					oe["locked"] = true
					oe["locked_text"] = "未招募。\n\n探索结算后用寻访凭证解锁。"
				ops.append(oe)
			ops.sort_custom(func(x, y):
				var kx: int = 0 if x.get("first", false) else 1
				var ky: int = 0 if y.get("first", false) else 1
				if kx != ky:
					return kx < ky
				var cx: int = CLASS_ORDER.find(x.cls)
				var cy: int = CLASS_ORDER.find(y.cls)
				return cx < cy if cx != cy else x.id < y.id)
			entries.append_array(ops)
			entries.append(_doctor_entry())
		1, 2, 3:
			var role: String = ["", "", "elite", "boss"][tab]
			for k in D.ENEMIES:
				var e: Dictionary = D.ENEMIES[k]
				if e.get("role", "") != role:
					continue
				if k == "knight":
					continue   # 敌对骑士在数据里是精英（进精英池），图鉴只在 Boss 页列一条「最后的骑士」（用户 10-24）
				# 敌人 / Boss 页签只留「待机」和「演示」（用户 10-24）：移动 / 攻击 / 变身等帧条不再单列，演示里的实机 AI 会演出来
				var forms: Array = [_anim_n("待机", e.tex, 2, 2.0 if role == "boss" else 5.0)]
				# 换色复用贴图的怪（撕裂者 / 潜地者 / 吐酸者 / 巨骸）：展示台按 enemies.json 的 tint 染色、按 draw_scale 放大（和实战一致）
				forms[0].tint = e.get("tint", Color.WHITE)
				forms[0].dscale = float(e.get("draw_scale", 1.0))
				forms.append({"label": "演示", "tex": null, "frames": 1, "fps": 1.0, "loop": true, "enemy_demo": k})
				var ai: String = {"melee": "近战", "ranged": "远程", "static": "固定"}.get(e.ai, "")
				var sp: Array = _enemy_spawn_stats(k, e, role)   # 10-28 用户：图鉴原来显示 json 原值，局内出场还要乘密度 / 精英 / Boss 倍率
				var st := [["生命", str(int(round(sp[0])))], ["伤害", str(int(round(sp[1])))], ["移速", str(int(e.spd))], ["类型", ai]]
				if e.has("range"):
					st.append(["射程", str(int(e.range))])
				if float(e.get("draw_scale", 1.0)) > 1.05:
					st.append(["体型", "×%.1f" % float(e.draw_scale)])
				var tags: Array = []
				if e.get("corrode", 0.0) > 0.0:
					tags.append("侵蚀")
				# 命中附带神经损伤缺省不生效（enemy/nerve_hit_mult = 0，神经只由溟痕 / 巢涌者光环累积）：倍率打开了才标
				if (e.get("nerve", 0.0) > 0.0 or e.get("shot_nerve", 0.0) > 0.0) and Bal.v("enemy/nerve_hit_mult", 0.0) > 0.0:
					tags.append("神经损伤")
				if e.get("hover", false):
					tags.append("悬浮")
				if e.get("pair", false):
					tags.append("成对")
				if e.has("ammo"):
					tags.append("装填")
				tags.append_array(e.get("chips", []))
				# 英文版（docs/276 §10）：各段先查表再按英文模板拼；中文分支与原来逐字相同
				var en_m: bool = UI.Loc.en()
				var ja_m: bool = UI.Loc.ja()
				var ko_m: bool = UI.Loc.ko()   # 韩文（docs/276 §14）
				var mech: String = UI.Loc.s(str(e.get("gallery", e.get("desc", ""))))
				if e.has("extra"):
					if ja_m:   # 日文（docs/276 §13）：整句在这里拼
						mech += "\n\n追加攻撃：%s（%s）。" % [UI.Loc.s(str(e.extra.name)), {"swipe": "扇状薙ぎ払い", "pulse": "近接衝撃", "pierce": "直線突き", "volley": "扇状弾幕"}.get(str(e.extra.mode), "攻撃")]
					elif ko_m:
						mech += "\n\n추가 공격: %s (%s)." % [UI.Loc.s(str(e.extra.name)), {"swipe": "부채꼴 휩쓸기", "pulse": "근접 충격파", "pierce": "직선 찌르기", "volley": "부채꼴 탄막"}.get(str(e.extra.mode), "공격")]
					elif en_m:
						mech += "\n\nExtra attack: %s (%s)." % [UI.Loc.s(str(e.extra.name)), {"swipe": "fan sweep", "pulse": "close-range burst", "pierce": "line thrust", "volley": "fan barrage"}.get(str(e.extra.mode), "attack")]
					else:
						mech += "\n\n附加攻击：%s（%s）。" % [str(e.extra.name), {"swipe": "扇形扫击", "pulse": "近身震爆", "pierce": "直线突刺", "volley": "扇形弹幕"}.get(str(e.extra.mode), "攻击")]
					if float(e.extra.get("frost", 0.0)) > 0.0:
						mech += "命中時、短時間寒冷を付与。" if ja_m else (" 적중 시 잠시 한랭 부여." if ko_m else (" Hits briefly inflict Cold." if en_m else "命中附加短暂寒冷。"))
					if float(e.extra.get("nerve", 0.0)) > 0.0 and Bal.v("enemy/nerve_hit_mult", 0.0) > 0.0:
						mech += "命中時、神経損傷が蓄積。" if ja_m else (" 적중 시 신경 손상 누적." if ko_m else (" Hits build up Nervous Impairment." if en_m else "命中累积神经损伤。"))
					if float(e.extra.get("stun", 0.0)) > 0.0:
						mech += "命中時、短時間怯ませる。連続命中には保護時間あり。" if ja_m else (" 적중 시 잠시 경직. 연속 적중에는 보호 시간이 있다." if ko_m else (" Hits cause a brief stagger; repeated hits have a protection window." if en_m else "命中造成短暂僵直，连续命中有保护间隔。"))
				if e.has("patterns"):
					var moves: Array[String] = []
					for move in e.patterns:
						moves.append(UI.Loc.s(str(move.name)))
					if ja_m:
						mech += "\n\n攻撃パターン：" + "／".join(moves) + "。"
					elif ko_m:
						mech += "\n\n공격 패턴: " + " / ".join(moves) + "."
					else:
						mech += ("\n\nAttack patterns: " + " / ".join(moves) + ".") if en_m else ("\n\n攻击模式：" + " / ".join(moves) + "。")
				entries.append({"id": k, "name": e.name, "en": k.to_upper(), "tag": ["", "普通敌人", "精英敌人", "Boss"][tab],
					"forms": forms, "stats": st, "chips": tags, "desc": _lore_text(k, mech),
					"locked": not Cfg.unlock_all and not Cfg.gallery_seen.has("enemy:" + str(k)) and not (k == "knight_boss" and Cfg.gallery_seen.has("enemy:knight")), "locked_text": "尚未遭遇，遇到后收录。"})
		6:
			# 结局：四格；未达成显示 ???，达成后显示最终 Boss 立绘与一句话
			for i in D.ending_order().size():
				var eid: String = D.ending_order()[i]
				if not D.ENDINGS.has(eid):
					continue
				var en: Dictionary = D.ENDINGS[eid]
				var bd: Dictionary = D.ENEMIES.get(en.boss, {})
				var gal: Dictionary = en.get("gallery", {})
				var forms: Array = [_anim_n("最终 Boss", bd.get("tex", "boss"), 2, 2.0)]
				if en.boss == "paranoia" and A.tex("e_paranoia2") != null:
					forms.append(_anim_n("二阶段", "e_paranoia2", 2, 2.0))
				var c = en.get("col", [0.8, 0.6, 1.0])
				entries.append({"id": eid, "name": en.name, "en": en.get("en", eid.to_upper()), "tag": "结局 · %s" % ["Ⅰ", "Ⅱ", "Ⅲ", "Ⅳ"][i],
					"forms": forms, "stats": [["Boss", bd.get("name", "")]], "chips": [], "col": Color(c[0], c[1], c[2]),
					"desc": gal.get("lore", "") + "\n\n触发：" + gal.get("hint", ""), "locked": not Cfg.endings_cleared.has(eid) and not Cfg.dev_args().has("--allend"), "locked_text": "尚未达成。\n\n线索：" + gal.get("hint", "")})
		5:
			# 藏品：已实装的全部列出；没获得过的显示为 ???（开发参数 --allrelics：连未实装的也列出并解锁，用来检查图标）
			var all_relics: bool = Cfg.dev_args().has("--allrelics")
			var lst: Array = relic_db.items.values() if all_relics else relic_db.implemented()
			var order := {"基础": 0, "稀有": 1, "核心": 2, "升华": 3, "遭诅古物": 4, "结局": 5}
			lst.sort_custom(func(a, b): return (order.get(a.rarity, 9) * 1000 + int(a.id)) < (order.get(b.rarity, 9) * 1000 + int(b.id)))
			for r in lst:
				var seen: bool = Cfg.seen_relics.has(r.id)
				# 分类只此一套（docs/197）：7 条流派写「流派」，职业 / 通用 / 生存 / 经济写「分类」
				var stt: Array = [["等级", r.rarity], ["流派" if RelicDb.LANES7.has(r.lane) else "分类", r.lane_name]]
				entries.append({"id": r.id, "name": r.name, "en": "NO. " + r.id, "tag": "藏品 · " + r.rarity + ("" if r.implemented else " · 未实装"), "forms": [_anim_n("图标", "relic_" + r.id, 1, 1.0)],
					"stats": stt, "chips": [], "desc": r.get("desc", ""), "locked": not seen and not all_relics, "locked_text": "尚未获得，拿到后收录。"})
		TAB_EVENT:
			# 事件（docs/184 §11）：遇到过才解锁；没遇到的格子是压暗的插画 + ???。点开看插画、正文、见过的选项（选过的打勾）
			for be in EventBook.entries():
				var met: int = EventBook.seen_n(str(be.id))
				var picks := 0
				for o in be.opts:
					picks += EventBook.pick_n(str(o.key))
				entries.append({"id": be.id, "name": be.name, "en": str(be.id).to_upper(), "tag": EventBook.GROUPS[int(be.group)],
					"forms": [{"label": "插画", "tex": null, "frames": 1, "fps": 1.0, "loop": true}],
					"stats": [["遇到", "%d 次" % met], ["选择", "%d 次" % picks]], "chips": [], "desc": be.text, "ev": be,
					"locked": met <= 0 and not Cfg.unlock_all, "locked_text": "尚未遇到，遇到后收录。"})
		4:
			entries.append({"name": "经验结晶", "en": "EXP", "tag": "掉落物", "forms": [_anim_n("小", "gem_small", 1, 1.0), _anim_n("大", "gem_big", 1, 1.0)], "stats": [], "desc": "击败敌人掉落，拾取后获得经验。"})
			entries.append({"name": "灯油", "en": "OIL", "tag": "掉落物", "forms": [_anim_n("灯油", "oil", 1, 1.0)], "stats": [], "desc": "补充灯火。灯火分三档：通明（≥ 70）照亮范围内敌人受到的伤害 +%d%%，技力回复 +30%%；摇曳（30–70）照亮范围内敌人受到的伤害 +%d%%；暗淡（< 30）队长受到的伤害 +5%%，海嗣移速与接触伤害 +10%%，灯圈外的海嗣难以看清。灯火寂灭（0）时每秒失去 3 点生命。" % [int(round(Bal.v("lamp/lit_bonus_hi", 0.40) * 100.0)), int(round(Bal.v("lamp/lit_bonus", 0.25) * 100.0))]})
			entries.append({"name": "源石锭", "en": "INGOT", "tag": "货币", "forms": [_anim_n("源石锭", "ingot", 1, 1.0)], "stats": [], "desc": "精英、Boss 与箱形恐鱼会掉落，可在商人处购买藏品与补给。最后一位商人离开后，剩余和之后获得的源石锭会熔铸为全队伤害。"})
			entries.append({"name": "磁铁", "en": "MAGNET", "tag": "道具", "forms": [_anim_n("磁铁", "pickup_magnet", 1, 1.0)], "stats": [], "desc": "拾取后吸取全场的经验结晶、灯油与源石锭。小怪低概率掉落，精英与 Boss 必掉磁铁或回复药剂。"})
			entries.append({"name": "回复药剂", "en": "HEAL", "tag": "道具", "forms": [_anim_n("回复药剂", "pickup_heal", 1, 1.0)], "stats": [], "desc": "拾取后立即回复 30% 最大生命。小怪低概率掉落，队长生命低于 70% 时掉率翻倍；精英与 Boss 必掉磁铁或回复药剂。"})
			entries.append({"name": "补给箱", "en": "CHEST", "tag": "宝箱", "forms": [_anim_n("补给箱", "e_chest", 2, 1.0)], "stats": [], "desc": "地图上定期出现，打开后获得藏品。其中一部分是伪装的箱形恐鱼。"})
			for sp in [["遗迹残柱", "PILLAR", "prop_pillar", 1], ["断墙", "RUINED WALL", "prop_wall", 1], ["沉船碎片", "WRECK", "prop_wreck", 1],
					["海底岩脊", "RIDGE", "ds_ridge_a" if A.has_override("ds_ridge_a") else "terrain_ridge", 1], ["海底山峰", "PEAK", "ds_peak_a" if A.has_override("ds_peak_a") else "terrain_peak", 1], ["溟痕", "MIRE", "terrain_mire", 2], ["引航灯标", "BEACON", "prop_beacon", 2]]:
				if A.tex(sp[2]) != null:
					entries.append({"name": sp[0], "en": sp[1], "tag": "场景", "forms": [_anim_n(sp[0], sp[2], sp[3], 2.0)], "stats": [],
						"desc": {"terrain_mire": "地面上周期性出现并逐渐扩大的溟痕。站在上面会减速、持续受伤并累积神经损伤；点燃引航灯标可以驱散。", "prop_beacon": "仿照伊比利亚灯塔做的小型引航灯标，熄灭着立在海床上。站进光圈点燃它，灯标的光会驱散周围的溟痕、清空神经损伤，这片地方也暂时不会再长出溟痕。"}.get(sp[2], "深海遗迹中的残骸。底座阻挡移动与直线弹道，冲刺碰撞后停止。")})
			entries.append({"name": "商人", "en": "MERCHANT", "tag": "NPC", "forms": [_anim_n("商人", "merchant", 2, 2.0)], "stats": [], "desc": "每次探索出现 3 次，每次停留 60 秒。靠近即可交易：藏品、回复、灯油与刷新。"})
	if tab == 4:
		# 主题覆盖（docs/412 B70–B76）：gallery.hide = 不收录的英文键（「|」分隔），gallery.desc.<EN> = 改写说明
		var TT = preload("res://scripts/core/theme_text.gd")
		var hide: Array = Array(TT.t("gallery.hide", "").split("|", false))
		entries = entries.filter(func(en0): return not hide.has(str(en0.get("en", ""))))
		for en1 in entries:
			if TT.has("gallery.desc." + str(en1.get("en", ""))):
				en1["desc"] = TT.t("gallery.desc." + str(en1.get("en", "")), str(en1.get("desc", "")))
		for entry in entries:
			entry["locked"] = not Cfg.unlock_all and not Cfg.gallery_seen.has("item:" + str(entry.en))
			entry["locked_text"] = "尚未发现，遇到后收录。"
	sel = clampi(sel, 0, max(0, entries.size() - 1))
	if tab == 0 and sel == 0 and not entries.is_empty() and entries[0].get("locked", false):
		# 干员页缺省停在第一名：没招募时一打开就是灰影和「未招募」，改停在第一名已招募的（12-29）
		for i in entries.size():
			if not entries[i].get("locked", false):
				sel = i
				break
	_rebuild_view()
	if not vlist.is_empty() and not vlist.has(sel):
		sel = vlist[0]
	form = 0
	form_t = 0.0
	_follow()


## 干员定义：图鉴里留一份，换页签回来不再重新解析 20 份 JSON（12-28：每次约 25 毫秒）；换语言重读
var _defs := {}

func _op_def(cid: String) -> Dictionary:
	var k: String = UI.Loc.lang + ":" + cid
	if not _defs.has(k):
		_defs[k] = Character.load_def(cid)
	return _defs[k]


## 干员条目：形态（专属动作帧条 + 实机演示）、名册卡 / 立绘源（待机帧条）、职业色、精英阶段数
func _op_entry(cid: String, cd: Dictionary) -> Dictionary:
	var sp: Dictionary = cd.get("sprites", {})
	var forms: Array = []
	# 专属动作（docs/32 验收 §2 接线的新帧条）：有就列出来，没有就跳过
	# 10-23 用户「图鉴里面只保留待机和演示」：动作帧条只列待机，其余动作看「演示」（实机）
	for kind in [["待机", "idle", 4.0]]:
		if not sp.has(kind[1]):
			continue
		var fm: Dictionary = _sprite_form(kind[0], sp[kind[1]], kind[2], kind[1] != "death" and kind[1] != "fall")
		if Character.strip_mirror(cd, kind[1]):
			fm.tex = A.mirror_strip(fm.tex, int(fm.frames))   # 帧条画反了（docs/84）：用镜像副本
		# 召唤物（凯尔希的 Mon3tr，帧条键 m_*）不单列：和本体同名动作并排站在一起（2026-09-27 用户）
		if sp.has("m_" + kind[1]):
			fm.pair = _sprite_form(kind[0], sp["m_" + kind[1]], kind[2], true)
			fm.pair_label = {"attack": "Mon3tr 爪击", "skill": "Mon3tr 熔毁"}.get(kind[1], "Mon3tr")
			fm.main_label = cd.get("name", cid)
		forms.append(fm)
	# 攻击演示：实机跑一段（弹道 / 命中 / 技能都是战斗里的真实效果）
	forms.append({"label": "演示", "tex": null, "frames": 1, "fps": 1.0, "loop": true, "demo": cid})
	var mech: String = cd.get("gallery", {}).get("desc", "")
	var lines: Array = []
	for si in cd.get("skills", []).size():
		var sk3: Dictionary = cd.skills[si]
		if UI.Loc.en():   # 本地化：名字 / 说明分开查（拼好再折行，折在名字中间就查不到了）
			lines.append("S%d \"%s\": %s" % [si + 1, UI.Loc.s(str(sk3.get("name", ""))), UI.Loc.s(str(sk3.get("desc", "")))])
		elif UI.Loc.ja():
			lines.append("S%d「%s」：%s" % [si + 1, UI.Loc.s(str(sk3.get("name", ""))), UI.Loc.s(str(sk3.get("desc", "")))])
		elif UI.Loc.ko():
			lines.append("S%d '%s': %s" % [si + 1, UI.Loc.s(str(sk3.get("name", ""))), UI.Loc.s(str(sk3.get("desc", "")))])
		else:
			lines.append("S%d「%s」：%s" % [si + 1, sk3.get("name", ""), sk3.get("desc", "")])
	if cd.has("talent"):
		if UI.Loc.en():
			lines.append("Talent \"%s\" (Elite 1): %s" % [UI.Loc.s(str(cd.talent.get("name", ""))), UI.Loc.s(str(cd.talent.get("desc", "")))])
		elif UI.Loc.ja():
			lines.append("素質「%s」（昇進1で解放）：%s" % [UI.Loc.s(str(cd.talent.get("name", ""))), UI.Loc.s(str(cd.talent.get("desc", "")))])
		elif UI.Loc.ko():
			lines.append("재능 '%s' (정예화 1 해제): %s" % [UI.Loc.s(str(cd.talent.get("name", ""))), UI.Loc.s(str(cd.talent.get("desc", "")))])
		else:
			lines.append("天赋「%s」（精英一解锁）：%s" % [cd.talent.get("name", ""), cd.talent.get("desc", "")])
	if not lines.is_empty():
		mech += "\n" + "\n".join(lines)
	var st: Array = []
	if cd.has("attack"):
		st.append(["普攻", cd.attack.get("name", "")])
	# 名册卡 / 立绘：待机帧条（同选人页 title._open_op_pick）
	var idle = sp.get("idle", "")
	var tn: String = idle if idle is String else str(idle.get("tex", ""))
	var tx: Texture2D = A.tex_hi(tn) if tn != "" else null   # 名册卡 / 立绘用 @2x 精细版；动作演示（forms）照旧 1 倍（10-23 用户）
	var frames := 1
	if idle is Dictionary and idle.has("frames"):
		frames = int(idle.frames)
	elif tx != null:
		frames = maxi(1, tx.get_width() / tx.get_height())
	if Character.strip_mirror(cd, "idle"):
		tx = A.mirror_strip(tx, frames)
	var cls: String = cd.get("class", "")
	var col: Color = Character.CLASS_COL.get(cls, UI.CYAN)
	var cc = cd.get("col", null)
	if cc is Array and cc.size() >= 3:
		col = Color(float(cc[0]), float(cc[1]), float(cc[2]))
	var elite := 0
	for nd in cd.get("progression", []):
		if nd is Dictionary and nd.get("type", "") == "elite":
			elite += 1
	return {"id": cid, "name": cd.get("name", cid), "en": cd.get("en", cid.to_upper()), "tag": "%s干员" % cls, "forms": forms,
		"stats": st, "chips": cd.get("gallery", {}).get("tags", []), "desc": _lore_text(cid, mech), "op": cd, "cls": cls, "col": col,
		"od": {"tex": tx, "frames": frames, "hires": A.hires_of(tx)}, "elite": elite if elite > 0 else 2}


## 敌人图鉴的生命 / 伤害：常规档、刚出场（不含之后的时间成长、难度档与分级调整）时的实际值，公式同 run/spawner.gd spawn_enemy
## （普通怪：密度换算 + 早期修正；精英：elite_hp_mult / elite_dmg_mult；Boss：hp_mid / hp_final × hp_x_<id>、dmg_x_<id>，圣徒另乘 saint.gd 的出场倍率）
static func _enemy_spawn_stats(k: String, e: Dictionary, role: String) -> Array:
	var hp: float = float(e.hp)
	var dmg: float = float(e.dmg)
	if role == "boss":
		var fin := false
		for ek in D.ENDINGS:
			if str(D.ENDINGS[ek].get("boss", "")) == k:
				fin = true
		hp *= Bal.v("boss/hp_final" if fin else "boss/hp_mid", 1.0) * Bal.v("boss/hp_x_" + k, 1.0)
		dmg *= Bal.v("boss/dmg_x_" + k, 1.0)
		if k == "iberia":
			hp *= Bal.v("boss/iberia_hp_k", 2.9)
			dmg *= Bal.v("boss/saint_dmg_mult", 0.8)
		elif k == "carmen":
			hp *= Bal.v("boss/carmen_hp_k", 2.4)
			dmg *= Bal.v("boss/carmen_dmg_mult", 1.5)
		return [hp, dmg]
	# 图鉴写的是开局的数：伤害曲线开时 = 浅滩刷怪池在 0 秒的时间倍率（docs/194），关时 = 旧的前期加成
	dmg *= DmgCurve.mult(0.0, 0) if DmgCurve.enabled() else Bal.v("enemy/dmg_early", 1.3) * Bal.v("enemy/dmg_gain_early", 1.15)
	if role == "elite":
		return [hp * Bal.v("enemy/elite_hp_mult", 7.0), dmg * Bal.v("enemy/elite_dmg_mult", 1.3)]
	var den: float = Bal.v("enemy/density", 0.4)
	if den > 0.0 and den != 1.0:
		hp *= pow(1.0 / den, Bal.v("enemy/density_hp_exp", 0.75))
		dmg *= pow(1.0 / den, Bal.v("enemy/density_dmg_exp", 0.5))
	return [hp * Bal.v("enemy/trim_early_hp", 1.08), dmg * (1.0 if DmgCurve.enabled() else Bal.v("enemy/trim_early_dmg", 1.08))]


## 博士：受击体（data/doctor.json）；放在干员页最后，不属于任何职业（筛选时不出现）
func _doctor_entry() -> Dictionary:
	var dd: Dictionary = {}
	var df := FileAccess.open(ThemePack.path("doctor"), FileAccess.READ)
	if df != null:
		var dj = JSON.parse_string(df.get_as_text())
		if dj is Dictionary:
			dd = dj
	var ds: Dictionary = dd.get("stats", {})
	var forms := _doctor_forms(dd)
	var f0: Dictionary = forms[0]
	return {"id": "doctor", "name": dd.get("name", "博士"), "en": dd.get("en", "DOCTOR"), "tag": "指挥 · 随行", "forms": forms,
		"stats": [["回复", "随队长"], ["移速", str(int(round(float(ds.get("move_speed", 150)) * Bal.v("squad/leader_speed_mult", 1.2))))],
			["闪避", "%d%%" % int(Bal.v("squad/leader_dodge", float(ds.get("dodge", 0.0))) * 100.0)], ["拾取", str(int(ds.get("pickup", 70)))]],
		"chips": Array(preload("res://scripts/core/theme_text.gd").t("gallery.doctor_chips", "随行|指挥|排异").split("|")), "cls": "", "col": UI.STEEL,
		"od": {"tex": f0.tex, "frames": int(f0.frames), "hires": A.hires_of(f0.tex)},
		"desc": _lore_text("doctor", "跟在队长身后指挥小队，不攻击，也不会受到攻击。队长的移速、拾取的初始值来自博士（初始没有闪避，靠认知塑造、升级与藏品获得），生命、减伤与回复由队长干员决定。灯火照亮的是队长身边，队长受击时灯火熄灭一截。升级时的生存 / 机动 / 协同卡是博士给小队的指挥加成；排异反应记在博士名下，可在属性面板查看。")}


## 介绍文字：lore.json 的档案文字在前，机制说明在后
func _lore_text(key: String, mech: String) -> String:
	var lr: String = UI.Loc.s(str(lore.get(key, {}).get("lore", "")))   # 英文版：整段先查表再截首行 / 拼机制说明
	mech = UI.Loc.s(mech)
	if lr != "" and tab == 0:
		var first: String = lr.split("\n")[0]
		return first + ("\n" + mech if mech != "" else "")
	var out: String = lr
	if out != "" and mech != "":
		out += "\n\n" + mech
	elif out == "":
		out = mech
	return out


# ---------------------------------------------------------------- C4' 版式（docs/58 §8 / §11）
## 两张设计稿：桌面 1280×720、触屏 740×360（概念图同尺寸），整体等比缩放进当前界面（dk / doff）；
## 命中区都记在设计坐标里，按终态位置算（docs/62 §2.5：动效只是视觉上追上去）。
## 动效全是界面层：界面时钟 UIMo.now()（真实帧间隔）、不碰任何随机数；「减少动态效果」时位移 / 缩放 / 扫入直接终态，只留 ≤ 120 ms 淡入。
const DESK := Vector2(1280, 720)
const PHONE := Vector2(740, 360)
var _ir := 0.0   # 顶栏右侧让出的设计单位（B站胶囊压在设计稿右上角时，Cfg.capsule_ui；同 headhunt._ir）
const ART_K := 4.0                 # 立绘倍数上限（@2x 像素）：与选人页 title.gd OP_ART_K 相同，手机 ×0.6
const CLASS_ORDER: Array = D.CLASS_ORDER
## 原作职业线稿图标（寻访同一套，来源见 art/archive/incoming_1028/headhunt_professions_1025/sources.json）
const CLASS_ICONS := {
	"先锋": preload("res://art/ui/professions/pioneer.png"), "近卫": preload("res://art/ui/professions/warrior.png"),
	"重装": preload("res://art/ui/professions/tank.png"), "狙击": preload("res://art/ui/professions/sniper.png"),
	"术师": preload("res://art/ui/professions/caster.png"), "医疗": preload("res://art/ui/professions/medic.png"),
	"辅助": preload("res://art/ui/professions/support.png"), "特种": preload("res://art/ui/professions/special.png"),
}
## 非干员页斜带颜色（干员页用干员色）：敌人 / 精英 / Boss / 道具 / 藏品；结局用各结局自己的颜色
const TAB_COL := [Color(0.212, 0.886, 0.863), Color(0.85, 0.3, 0.42), Color(0.957, 0.753, 0.306), Color(1.0, 0.239, 0.545),
	Color(0.212, 0.886, 0.863), Color(0.66, 0.52, 1.0), Color(0.66, 0.52, 1.0), Color(0.38, 0.62, 1.0)]
const STAT_EN := {"生命": "HP", "伤害": "DMG", "移速": "SPD", "类型": "TYPE", "射程": "RNG", "体型": "SIZE", "等级": "RANK", "效果分类": "CAT",
	"原类别": "ORIG", "流派": "LANE", "Boss": "BOSS", "回复": "REGEN", "闪避": "DODGE", "拾取": "PICKUP", "遇到": "MET", "选择": "PICKS"}
const LIGHT_BLOCK := Color(0.925, 0.933, 0.941)
var glass: Color = UI.C_L_GLASS    # 磨砂不可用时的平涂底（截图对照：--codexglass=<透明度>）
var glass_fx := true               # 磨砂玻璃（--noglassfx 关；--glassperf 轮换开关量帧时）
const GLASS_R := 8.0               # 模糊半径（设计像素，按 dk 与界面缩放换算成屏幕像素）
var glass_mat: ShaderMaterial
var glow_tex: Texture2D
var back_ci: Control               # 背后层（舞台）
var bbc: BackBufferCopy            # 玻璃层之前的整屏拷贝：只在磨砂开着时可见（关掉时不再每帧白拷一次屏）
var glass_ci: Control              # 玻璃层（面板底 + ARCHIVE 块）
var demo_hits: Array = []          # 演示按钮命中区（背后层画的）
const SPEC_TICKS := false          # 非干员页舞台四角的黄色小角标：10-11 去掉底框后对照过，没有框时角标像悬空的残框，关掉，只留 SPECIMEN 代码
var dk := 1.0
var doff := Vector2.ZERO
var hits: Array = []               # [Rect2（设计坐标）, 种类, 值]：按绘制顺序，命中从后往前查
var vlist: Array = []              # 网格里显示的条目（entries 下标，干员页按职业筛选）
## 干员页「按职业」分组查看（10-26 用户；同日改：职业标记不要占一张卡，学原作只用小图标）：每个职业另起一行，
## 行前一条细分组条（原作职业小图标 + 职业名 + 人数 + 细线），干员卡照常铺满整行。只在「全部」筛选下生效；本次运行内记住
static var group_cls := false
var vcell: Array = []              # vlist 每一项在网格里的格号（行 × 列数 + 列）；不分组时就是下标
var vhead: Array = []              # 分组条：[该职业第一行的行号, 职业]
var filter := ""                   # 干员页职业筛选（"" = 全部）
var rail_focus := false            # 键盘 / 手柄：焦点在左侧职业轨（↑↓ 换筛选，→ 回网格）
var hover := {}                    # 卡（entries 下标）→ 悬停 0–1
var row_sel := -1                  # 技能页（桌面 + 手机）/ 成长页（手机）展开说明的那一行
var row_from := -1                 # 上一次展开的行（收起 / 换行动效从它的高度过渡）
var row_t0 := -100.0               # 展开 / 收起的起始时刻
var sk_scroll := 0.0               # 技能页列表滚动（设计像素；滚轮 / 手机拖动，docs/290）
var sk_scroll_max := 0.0
var sk_list_r := Rect2()           # 技能页列表区（设计坐标）：滚轮 / 拖动落在这里时滚列表
var sk_follow := false             # 刚展开：下一帧把展开行滚进视野
var press_row := -1                # 按下时落在哪一行（松手且没拖动才算点击，免得拖动滚列表时误展开）
var press_p := Vector2.ZERO
var open_t0 := -100.0              # 打开干员页：卡片错开浮现 → 面板滑入 → 色带 / 立绘 / 英文名
var sw_t0 := -100.0                # 换干员：色带扫入、立绘缩放进入、英文名打字、卡片抬起
var prev_sel := -1
var body_t0 := -100.0              # 面板正文开始进场（换干员 +120 ms / 打开 +200 ms / 换页签 +100 ms）
var body_slide := true             # 正文整体从右 60 px 滑入（换干员 / 打开）；换页签只逐行错开
var itab_t0 := -100.0              # 换页签：下划线 200 ms、旧正文 100 ms 淡出
var itab_from := 0.0
var itab_prev := 0
var cat_t0 := -100.0               # 非干员页：标本柜格子对角线启辉（docs/62 §3.5）
var sel_t0 := -100.0               # 非干员页：详情灯箱
var ev_cg := {}                    # 事件页插画缓存（按需读；网页关图鉴就放掉）
var ev_ask := {}                   # 桌面：正在后台读的插画，键 -> 文件
var ev_in := {}                    # 插画读到的时刻（t）：淡入用
var ev_scroll := 0.0               # 事件详情选项列表的滚动（设计像素；手机拖动 / 滚轮）
var ev_scroll_max := 0.0
var ev_list_r := Rect2()           # 选项列表区域（设计坐标）：拖动 / 滚轮落在这里时滚列表而不是翻网格


## 触屏用手机版式（同选人页 _touch_mode）
func phone() -> bool:
	return Cfg.touch_device()


func _dsz() -> Vector2:
	return PHONE if phone() else DESK


func _fit_view() -> void:
	var d := _dsz()
	if size.x <= 0.0 or size.y <= 0.0:
		dk = 1.0
		doff = ((size - d) / 2.0).round()
		return
	# 触屏放进安全区（灵动岛 / 圆角），桌面同原来的居中缩放。11-14 用户 iPhone 14 Pro Max：为胶囊整版缩到胶囊下面后，
	# 左上浅色块往上补出一大块、右侧面板右边空出一大片白——改同寻访页：整版不为胶囊缩，顶栏「返回」用 _ir 让开胶囊
	var fit: Array = Cfg.fit_design(size, d, false)
	dk = fit[0]
	doff = fit[1]
	var cap: Rect2 = Cfg.capsule_ui()
	_ir = maxf(0.0, (doff.x + d.x * dk) - (cap.position.x - 6.0)) / dk if cap.size.x > 0.0 and cap.end.y > doff.y else 0.0


func _design(p: Vector2) -> Vector2:
	return (p - doff) / dk


## 设计坐标变换（dx / dy = 动效位移，设计像素）
func _xf(dx := 0.0, dy := 0.0) -> void:
	draw_set_transform(doff + Vector2(dx, dy) * dk, 0.0, Vector2(dk, dk))


func _grid() -> Dictionary:
	var op := tab == 0
	if phone():
		# 干员页左侧是职业筛选栏（10-26 用户：手机也只留这一条，好选），卡缩到 54 宽，网格整体右移，不压立绘区（x 146 起）
		var c := Vector2(54, 86) if op else Vector2(62, 74)
		var s := Vector2(57, 100) if op else Vector2(68, 80)   # 11-06 用户「手机版这里会重叠」：行距 94 → 100（卡间 8 → 14），选中卡抬起与上沿黄线不再压上一行的名字条
		return {"x0": 32.0 if op else 8.0, "y0": 42.0, "card": c, "step": s, "cols": 2, "rows": maxi(1, int((PHONE.y - 18.0 - 42.0 + s.y - c.y) / s.y))}
	var c2 := Vector2(80, 110 if op else 92)
	var s2 := Vector2(88, 120 if op else 100)
	return {"x0": 76.0 if op else 24.0, "y0": 86.0, "card": c2, "step": s2, "cols": 4, "rows": maxi(1, int((684.0 - 86.0 + s2.y - c2.y) / s2.y))}


func cols() -> int:
	return _grid().cols


func rows_vis() -> int:
	return _grid().rows


func _max_scroll() -> int:
	if not _grouped():
		return maxi(0, _rows_total() - rows_vis())
	var last := _rows_total() - 1
	for s0 in last + 1:
		if _row_fits(last, s0):
			return s0
	return maxi(0, last)


## 分组条高度（设计单位）：字在上半，下半留给选中卡抬起（10 px + 黄线 7 px）不压字
func _band_h() -> float:
	return 30.0


## 第 r 行卡片顶端相对第 0 行分组条顶端的偏移：行距 × r + 到这一行为止（含）的分组条数 × 条高
func _row_y(r: int) -> float:
	var n := 0
	for h in vhead:
		if int(h[0]) <= r:
			n += 1
	return r * float(_grid().step.y) + n * _band_h()


## 从第 s0 行起显示时，第 r 行卡片顶端的设计 y（分组时 s0 行前的分组条也算进可视区）
func _row_top(r: int, s0: int) -> float:
	var g := _grid()
	if not _grouped():
		return g.y0 + (r - s0) * g.step.y
	var top := _row_y(s0) - (_band_h() if _has_head(s0) else 0.0)
	return g.y0 + _row_y(r) - top


func _has_head(r: int) -> bool:
	for h in vhead:
		if int(h[0]) == r:
			return true
	return false


## 第 r 行整张卡是否落在可视区内（从第 s0 行起显示）
func _row_fits(r: int, s0: int) -> bool:
	if r < s0:
		return false
	var g := _grid()
	var bottom: float = g.y0 + (g.rows - 1) * g.step.y + g.card.y
	return _row_top(r, s0) + g.card.y <= bottom + 0.5


func _grouped() -> bool:
	return tab == 0 and filter == "" and group_cls and not phone()   # 手机只用左侧职业栏筛选，不分组


## vlist 第 vi 项的格号
func _cell(vi: int) -> int:
	return vcell[vi] if vi >= 0 and vi < vcell.size() else vi


func _rows_total() -> int:
	var last := -1
	for c in vcell:
		last = maxi(last, int(c))
	return ceili((last + 1) / float(cols()))


func _set_group(on: bool) -> void:
	if on == group_cls:
		return
	group_cls = on
	_rebuild_view()
	scroll = 0
	_follow()
	Sfx.play("ui_move")


func _stage() -> Rect2:
	return Rect2(146, 34, 320, 264) if phone() else Rect2(436, 56, 444, 388)


func _rebuild_view() -> void:
	vlist.clear()
	vcell.clear()
	vhead.clear()
	for i in entries.size():
		if tab != 0 or filter == "" or entries[i].get("cls", "") == filter:
			vlist.append(i)
	if not _grouped():
		for k in vlist.size():
			vcell.append(k)
		return
	var c := cols()
	var cell := 0
	var order: Array = []
	for cls in CLASS_ORDER:
		var mem: Array = vlist.filter(func(i): return entries[i].has("op") and str(entries[i].get("cls", "")) == cls)
		if mem.is_empty():
			continue
		vhead.append([cell / c, cls])
		var col := 0
		for i in mem:
			if col >= c:
				cell += c
				col = 0
			order.append(i)
			vcell.append(cell + col)
			col += 1
		cell += c
	for i in vlist:   # 其余（博士）另起一行，不加分组条
		if not order.has(i):
			order.append(i)
			vcell.append(cell)
			cell += 1
	vlist = order


# ---------------------------------------------------------------- 动效进度
func _now() -> float:
	return UIMo.now()


func _still() -> bool:
	return UIMo.skip_all() or UIMo.rm()


## 位移类进度：从 t0 + delay 起 dur 秒；减少动态 / 无头 = 1
func _p(t0: float, delay: float, dur: float) -> float:
	if _still():
		return 1.0
	return clampf((_now() - t0 - delay) / dur, 0.0, 1.0)


## 透明度进度：减少动态时只留从 t0 起 120 ms 的淡入
func _pa(t0: float, delay: float, dur: float) -> float:
	if UIMo.rm() and not UIMo.skip_all():
		return UIMo.rm_fade(t0)
	return _p(t0, delay, dur)


## 招牌动效进行中：这时的输入先把画面跳到终态，再照常算操作（docs/62 §2.5，12-29 改）
func _busy() -> bool:
	if _still():
		return false
	var n := _now()
	return n - open_t0 < 0.75 if tab == 0 else n - cat_t0 < 0.62


func _skip() -> void:
	open_t0 = -100.0
	sw_t0 = -100.0
	body_t0 = -100.0
	itab_t0 = -100.0
	cat_t0 = -100.0
	sel_t0 = -100.0


## 打开 / 切到某一页：干员页重放打开动效，其余页重放标本柜启辉
func _restart_open() -> void:
	var n := _now()
	open_t0 = n
	sw_t0 = n
	prev_sel = -1
	body_t0 = n if UIMo.rm() else n + 0.2
	body_slide = true
	itab_t0 = -100.0
	cat_t0 = n
	sel_t0 = n
	hover.clear()


## 名册卡抬起：选中 220 ms ease-out back，旧卡 160 ms 落回
func _lift(i: int) -> float:
	if i == sel:
		return 1.0 if _still() else UI.ease_back(clampf((_now() - sw_t0) / 0.22, 0.0, 1.0))
	if i == prev_sel:
		return 0.0 if _still() else 1.0 - UI.ease_out(clampf((_now() - sw_t0) / 0.16, 0.0, 1.0))
	return 0.0


## 面板正文第 i 行的 (横移, 透明度)
func _row(i: int) -> Vector2:
	if UIMo.skip_all():
		return Vector2(0, 1)
	if UIMo.rm():
		return Vector2(0, UIMo.rm_fade(body_t0))
	var n := _now()
	var dx := 0.0
	var a := 1.0
	if body_slide:
		var pp := clampf((n - body_t0) / 0.26, 0.0, 1.0)
		dx = 60.0 * (1.0 - UI.ease_out(pp))
		a = minf(1.0, pp * 1.5)
	var rt := UI.ease_out(clampf((n - body_t0 - 0.05 * mini(i, 7)) / (0.24 if body_slide else 0.22), 0.0, 1.0))
	return Vector2(dx + 40.0 * (1.0 - rt), a * rt)


## 数字跳动（450 ms ease-out，只影响显示）
func _count() -> float:
	return UI.ease_out(_p(body_t0, 0.0, 0.45))


## 打开时整个面板正文从右 300 px 滑入
func _open_dx() -> float:
	return 300.0 * (1.0 - UI.ease_out(_p(open_t0, 0.0, 0.52))) if tab == 0 else 0.0


func _open_a() -> float:
	if tab != 0:
		return 1.0
	if UIMo.rm() and not UIMo.skip_all():
		return UIMo.rm_fade(open_t0)
	return minf(1.0, _p(open_t0, 0.0, 0.52) * 2.0)


func _itab_pos() -> float:
	return lerpf(itab_from, float(info_tab), UI.ease_out(_p(itab_t0, 0.0, 0.2)))


func _name_frac() -> float:
	return _p(sw_t0, 0.08, 0.42) if tab == 0 else 1.0


func _name_a() -> float:
	if tab != 0:
		return 1.0
	if UIMo.rm() and not UIMo.skip_all():
		return UIMo.rm_fade(sw_t0)
	return minf(1.0, _name_frac() * 1.6)


## 标本柜启辉（docs/62 §3.5）：「行 + 列」对角线错开 30 ms、每格 120 ms，steps(3)：暗 → 半亮 → 闪 → 稳。返回 (亮度, 闪光)
func _ign(d: int) -> Vector2:
	if _still():
		return Vector2(1, 0)
	var p := clampf((_now() - cat_t0 - 0.03 * mini(d, 16)) / UIMo.T1, 0.0, 1.0)
	if p >= 1.0:
		return Vector2(1, 0)
	return [Vector2(0.15, 0), Vector2(0.5, 0), Vector2(1.0, 1.0)][mini(2, int(UIMo.steps(p, 3) * 3.0))]


# ---------------------------------------------------------------- 输入
var drag_acc := 0.0   # 触屏上下滑动翻页（没有滚轮）


func _gui_input(event: InputEvent) -> void:
	if logo_active() and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed)):
		_logo_skip()   # 标志入场中：点一下 / 按键直接进图鉴
		accept_event()
		return
	if event is InputEventMouseMotion:
		if tab == TAB_EVENT and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and ev_list_r.has_point(_design(event.position)):
			ev_scroll = clampf(ev_scroll - event.relative.y / maxf(dk, 0.01), 0.0, ev_scroll_max)
			queue_redraw()
			return
		if tx_max > 0.0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and tx_r.has_point(_design(event.position)):
			tx_scroll = clampf(tx_scroll - event.relative.y / maxf(dk, 0.01), 0.0, tx_max)
			queue_redraw()
			return
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) and _skill_page() and sk_scroll_max > 0.0 and sk_list_r.has_point(press_p):
			sk_scroll = clampf(sk_scroll - event.relative.y / maxf(dk, 0.01), 0.0, sk_scroll_max)
			if _design(event.position).distance_to(press_p) > 8.0:
				press_row = -2   # 拖过了：松手不算点击
			queue_redraw()
			return
		if Pad.touch and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			drag_acc += event.relative.y / maxf(dk, 0.01)
			if absf(drag_acc) > 50.0:
				scroll = clampi(scroll + (-1 if drag_acc > 0.0 else 1), 0, _max_scroll())
				drag_acc = 0.0
		return
	if event is InputEventMouseButton and event.pressed:
		if (event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP) and tab == TAB_EVENT and ev_list_r.has_point(_design(event.position)):
			ev_scroll = clampf(ev_scroll + (40.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40.0), 0.0, ev_scroll_max)
			queue_redraw()
			accept_event()
			return
		if (event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP) and tx_max > 0.0 and tx_r.has_point(_design(event.position)):
			tx_scroll = clampf(tx_scroll + (40.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40.0), 0.0, tx_max)
			queue_redraw()
			accept_event()
			return
		if (event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP) and _skill_page() and sk_scroll_max > 0.0 and sk_list_r.has_point(_design(event.position)):
			sk_scroll = clampf(sk_scroll + (40.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40.0), 0.0, sk_scroll_max)
			queue_redraw()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll = clampi(scroll + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, _max_scroll())
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			drag_acc = 0.0
			if _busy():
				_skip()   # 入场 / 换分类的动画立刻到位，这一下照样算点击（12-28 用户：「第一下没有任何反馈感觉是没点到」）
			var p := _design(event.position)
			press_p = p
			press_row = -1
			var all: Array = demo_hits + hits
			for j in range(all.size() - 1, -1, -1):
				if all[j][0].has_point(p):
					if all[j][1] == "row":
						press_row = int(all[j][2])   # 行：松手且没拖动才展开 / 收起
					else:
						_hit(all[j][1], all[j][2])
					break
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if press_row >= 0 and _design(event.position).distance_to(press_p) <= 8.0:
			_hit("row", press_row)
		press_row = -1
	accept_event()


func _hit(kind: String, v) -> void:
	match kind:
		"back":
			close()
		"cat":
			_set_tab(v)
		"itab":
			_set_info(v)
		"form":
			_set_form(v)
		"cls":
			rail_focus = false
			_set_filter(v)
		"card":
			rail_focus = false
			_set_sel(v)
		"group":
			_set_group(v)
		"demo":
			_demo_click(v[0], v[1])
		"row":
			_toggle_row(-1 if row_sel == v else int(v))


## 展开 / 收起技能页（成长页手机）的一行：同时只展开一行；记下动效起点，下一帧把展开行滚进视野
func _toggle_row(i: int) -> void:
	if i == row_sel:
		return
	row_from = row_sel
	row_sel = i
	row_t0 = _now()
	sk_follow = i >= 0
	Sfx.play("ui_move")


## 可展开列表在显示（干员详情 · 技能 / 成长页签）
func _skill_page() -> bool:
	return _is_op() and info_tab in [2, 3] and not entries.is_empty() and entries[sel].has("op") and not entries[sel].get("locked", false)


func _exp_rows_n() -> int:
	var cd: Dictionary = entries[sel].op
	return _skill_rows(cd).size() if info_tab == 2 else cd.get("progression", []).size()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if _busy():
		_skip()   # 同上：键盘也不吃掉第一下
	var k: int = Pad.kc(event)
	if rail_focus:
		match k:
			KEY_UP, KEY_W:
				_filter_step(-1)
				return
			KEY_DOWN, KEY_S:
				_filter_step(1)
				return
			KEY_RIGHT, KEY_D, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_BACKSPACE:
				rail_focus = false
				Sfx.play("ui_move")
				return
		rail_focus = false
	match k:
		KEY_ESCAPE, KEY_BACKSPACE:
			close()
		KEY_Q, KEY_PAGEUP:
			_set_tab((tab + TABS.size() - 1) % TABS.size())
		KEY_E, KEY_TAB, KEY_PAGEDOWN:
			_set_tab((tab + 1) % TABS.size())
		KEY_LEFT, KEY_A:
			# 网格最左一列再往左：焦点进职业轨（桌面干员页）
			if tab == 0 and not phone() and _cell(vlist.find(sel)) % cols() == 0:
				rail_focus = true
				Sfx.play("ui_move")
			else:
				_step(-1)
		KEY_RIGHT, KEY_D:
			_step(1)
		KEY_UP, KEY_W:
			if _skill_page():
				_toggle_row(row_sel - 1 if row_sel > 0 else -1)
			else:
				_step(-cols())
		KEY_DOWN, KEY_S:
			if _skill_page():
				_toggle_row(mini(row_sel + 1, _exp_rows_n() - 1))
			else:
				_step(cols())
		KEY_Z:
			_form_step(-1)
		KEY_X, KEY_SPACE:
			_form_step(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_F:
			if _is_op():
				_set_info((info_tab + 1) % INFO_TABS.size())
			else:
				_form_step(1)
		KEY_1, KEY_2, KEY_3, KEY_4:
			if _is_op():
				_set_info(k - KEY_1)
		KEY_G:
			if tab == 0 and filter == "":
				_set_group(not group_cls)   # 干员页：全部 ↔ 按职业


func _is_op() -> bool:
	return sel >= 0 and sel < entries.size() and entries[sel].has("op") and not entries[sel].get("locked", false)


func _step(d: int) -> void:
	if vlist.is_empty():
		return
	var vi := vlist.find(sel)
	var c := cols()
	if not _grouped() or absi(d) < c:
		_set_sel(vlist[clampi(vi + d, 0, vlist.size() - 1)])
		return
	# 分组时上下：到上 / 下一行里列最近的那张（中间只有职业格的空行跳过）
	var cur := _cell(vi)
	var dir := signi(d)
	var r := cur / c + dir
	var last := _rows_total() - 1
	while r >= 0 and r <= last:
		var best := -1
		var bd := 99
		for k in vlist.size():
			if _cell(k) / c == r and absi(_cell(k) % c - cur % c) < bd:
				bd = absi(_cell(k) % c - cur % c)
				best = k
		if best >= 0:
			_set_sel(vlist[best])
			return
		r += dir


func _form_step(d: int) -> void:
	if entries.is_empty() or entries[sel].get("locked", false):
		return
	var n: int = entries[sel].forms.size()
	_set_form(posmod(form + d, n))


func _set_form(i: int) -> void:
	if i == form:
		return
	form = i
	form_t = 0.0
	Sfx.play("ui_move")


func _set_tab(i: int) -> void:
	if i == tab:
		return
	tab = i
	sel = 0
	scroll = 0
	filter = ""
	rail_focus = false
	row_sel = -1
	sk_scroll = 0.0
	Sfx.play("ui_move")
	_build()
	_restart_open()


func _set_sel(i: int) -> void:
	if entries.is_empty():
		return
	var n := clampi(i, 0, entries.size() - 1)
	if n != sel:
		prev_sel = sel
		sel = n
		form = 0
		form_t = 0.0
		row_sel = -1
		ev_scroll = 0.0
		sk_scroll = 0.0
		var now := _now()
		sw_t0 = now
		sel_t0 = now
		body_t0 = now if UIMo.rm() else now + 0.12
		body_slide = true
		Sfx.play("ui_move")
	_follow()


## 选中项滚进可视行
func _follow() -> void:
	var vi := vlist.find(sel)
	if vi < 0:
		return
	var row: int = _cell(vi) / cols()
	if row < scroll:
		scroll = row
	elif _grouped():
		while not _row_fits(row, scroll) and scroll < row:
			scroll += 1
	elif row >= scroll + rows_vis():
		scroll = row - rows_vis() + 1
	scroll = clampi(scroll, 0, _max_scroll())


func _set_info(i: int) -> void:
	if i == info_tab or i < 0 or i >= INFO_TABS.size():
		return
	itab_from = _itab_pos()
	itab_prev = info_tab
	info_tab = i
	var n := _now()
	itab_t0 = n
	body_t0 = n if UIMo.rm() else n + 0.1
	body_slide = false
	row_sel = -1
	sk_scroll = 0.0
	Sfx.play("ui_move")


func _filter_classes() -> Array:
	var out: Array = [""]
	for c in CLASS_ORDER:
		if _class_count(c) > 0:
			out.append(c)
	return out


func _class_count(c: String) -> int:
	var n := 0
	for e in entries:
		if e.has("op") and (c == "" or e.cls == c):
			n += 1
	return n


func _set_filter(c: String) -> void:
	if c == filter:
		return
	filter = c
	_rebuild_view()
	scroll = 0
	if not vlist.is_empty() and not vlist.has(sel):
		_set_sel(vlist[0])
	_follow()
	Sfx.play("ui_move")


func _filter_step(d: int) -> void:
	var cs := _filter_classes()
	_set_filter(cs[posmod(cs.find(filter) + d, cs.size())])


## 选中某个干员 / 条目（截图自测 --galleryid=）
func select_id(id: String) -> void:
	for i in entries.size():
		if str(entries[i].get("id", "")) == id:
			sel = i
			form = 0
			_follow()
			return


# ---------------------------------------------------------------- 绘制
var _white_cache := {}
func _white_of(tx: Texture2D) -> Texture2D:
	if not _white_cache.has(tx):
		_white_cache[tx] = A.white_of(tx)
	return _white_cache[tx]


func _form_frame(f: Dictionary) -> int:
	if f.has("frame_durations"):
		var total := 0.0
		for dt in f.frame_durations:
			total += float(dt)
		var age := fposmod(form_t, total) if f.loop else form_t
		for i in f.frame_durations.size():
			age -= float(f.frame_durations[i])
			if age < 0.0:
				return i
		return int(f.frames) - 1
	var fr := int(form_t * f.fps)
	return fr % f.frames if f.loop else mini(fr, f.frames - 1)


## 条目的卡面 / 立绘源（干员：待机帧条；其余：第一个形态），并集区第一次用到时算
func _od(e: Dictionary) -> Dictionary:
	if not e.has("od"):
		var f: Dictionary = e.forms[0] if not e.forms.is_empty() else {}
		e.od = {"tex": f.get("tex"), "frames": int(f.get("frames", 1)), "hires": A.hires_of(f.get("tex")), "ds": UI.op_scale(e.get("op"))}
	var od: Dictionary = e.od
	if not od.has("bb"):
		od.bb = UI.idle_bb(od.get("tex"), int(od.get("frames", 1)))
	return od


func _fbb(f: Dictionary) -> Rect2:
	if not f.has("bb"):
		f.bb = UI.idle_bb(f.get("tex"), int(f.get("frames", 1)))
	return f.bb


## 立绘适配（与选人页 title._op_fit 同一规则 UI.art_fit）：返回 [倍数（@2x 像素）, 脚底中点]；ph = 手机版式
func _art_fit(e: Dictionary, ph: bool) -> Array:
	var od := _od(e)
	var sr := Rect2(146, 34, 320, 264) if ph else Rect2(436, 56, 444, 388)
	var bb: Rect2 = od.bb
	var hi: float = float(od.get("hires", 1.0))
	var tx: Texture2D = od.get("tex")
	var w2: float = bb.size.x * 2.0 / hi
	var h2: float = bb.size.y * 2.0 / hi
	if e.has("op"):   # 干员按全员统一的参考尺寸取倍数（10-21 用户：每人一样大，长武器 / 大盾不另降倍）；整幅仍须在舞台内（full2）
		w2 = maxf(w2, UI.CARD_REF.x)
		h2 = UI.CARD_REF.y
	return UI.art_fit(w2, h2, sr, ART_K * (0.6 if ph else 1.0), 380.0 if ph else 680.0, sr.end.y - 8.0, 8.0, bb.size.y * 2.0 / hi)


func _band_col(e: Dictionary) -> Color:
	if e.has("col"):
		return e.col
	return TAB_COL[tab]


func _demo_form(e: Dictionary) -> bool:
	if e.is_empty() or e.get("locked", false):
		return false
	var f: Dictionary = e.forms[clampi(form, 0, e.forms.size() - 1)]
	return f.has("demo") or f.has("enemy_demo")


func _draw() -> void:
	_fit_view()
	hits.clear()
	_xf()
	var ph := phone()
	var vr := Rect2(-doff / dk, size / dk)
	var e: Dictionary = entries[sel] if sel >= 0 and sel < entries.size() else {}
	if not e.is_empty():
		form = clampi(form, 0, e.forms.size() - 1)
	var demo := _demo_form(e)
	_draw_panel_edge(ph, vr)
	_draw_top(ph, vr)
	if tab == 0:
		_draw_rail(ph)
	_draw_grid(ph)
	if not e.is_empty():
		_draw_name(e, ph, demo)
		_draw_forms(e, ph)
		_draw_panel(e, ph)
	_draw_hint(ph)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_logo_intro()   # 「档案解密」入场（盖在最上面，1.2 秒）


## 职业色斜带 + 延伸到右侧面板底下的回声带（同一扫入：换干员时新颜色从左扫过、透过磨砂玻璃也看得见）
func _bands(ci: CanvasItem, H: float, b: Array, col: Color, prev: Color, t: float, alpha: float, a: float, ph: bool) -> void:
	UI.c_band(ci, H, b[0], b[1], b[2], col, prev, t, alpha, b[3], UI.C_D_INK, a)
	if ph:
		UI.c_band(ci, H, b[0] + 250.0, 70.0, b[2], col, prev, t, alpha * 0.85, Vector2(84, 6), UI.C_D_INK, a)
	else:
		UI.c_band(ci, H, b[0] + 440.0, 160.0, b[2], col, prev, t, alpha * 0.85, Vector2(180, 12), UI.C_D_INK, a)


## 立绘背后的职业色辉光：从舞台一直铺到右侧面板底下（磨砂玻璃透出来的颜色）
func _draw_glow(ci: CanvasItem, col: Color, ph: bool) -> void:
	if glow_tex == null:
		return
	var c := Vector2(380, 150) if ph else Vector2(700, 250)
	var r := Vector2(420, 230) if ph else Vector2(700, 420)
	ci.draw_texture_rect(glow_tex, Rect2(c - r, r * 2.0), false, Color(col.r, col.g, col.b, 0.3))


## 左侧暗舞台：职业色斜带（换干员时从左扫入盖住旧带）+ 描边英文名 + 立绘 / 演示
func _draw_stage(ci: CanvasItem, e: Dictionary, ph: bool, demo: bool) -> void:
	var H := _dsz().y
	var col: Color = _band_col(e) if not e.is_empty() else TAB_COL[tab]
	var b := [300.0, 100.0, 120.0, Vector2(110, 8)] if ph else [560.0, 240.0, 210.0, Vector2(258, 16)]
	# 远处淡带（静止）
	_draw_glow(ci, col, ph)
	var fx: float = 380.0 if ph else 470.0
	var fw: float = 8.0 if ph else 16.0
	ci.draw_colored_polygon(PackedVector2Array([Vector2(fx, H), Vector2(fx + fw, H), Vector2(fx + fw + b[2], 0), Vector2(fx + b[2], 0)]), UI.fa(UI.C_D_INK, 0.14))
	if tab == 0:
		var prev := Color(0, 0, 0, 0)
		if prev_sel >= 0 and prev_sel < entries.size() and prev_sel != sel:
			prev = _band_col(entries[prev_sel])
		if UIMo.rm() and not UIMo.skip_all():
			var f := UIMo.rm_fade(sw_t0)
			if f < 1.0 and prev.a > 0.0:
				_bands(ci, H, b, prev, Color(0, 0, 0, 0), 1.0, 0.6, 1.0 - f, ph)
			_bands(ci, H, b, col, Color(0, 0, 0, 0), 1.0, 0.6, f, ph)
		else:
			_bands(ci, H, b, col, prev, _p(sw_t0, 0.0, 0.38), 0.6, 1.0, ph)
	else:
		_bands(ci, H, b, col, Color(0, 0, 0, 0), 1.0, 0.45, 1.0, ph)
	if e.is_empty():
		return
	var locked: bool = e.get("locked", false)
	if demo:
		_draw_demo(ci, e, e.forms[form])
		return
	_demo_stop()
	if tab == TAB_EVENT:
		_draw_ev_art(ci, e, ph)
		return
	if not locked:
		UI.ghost_name(ci, font, Vector2(150, 40) if ph else Vector2(440, 60), str(e.en), _name_frac(), 90 if ph else 150, UI.C_D_GHOST, 2)
	if e.has("od") and form == 0 and tab == 0:
		_draw_op_art(ci, e, ph)
	else:
		_draw_form_art(ci, e, e.forms[form], ph)


## 干员待机帧（整数倍最近邻、底部 25 % 渐隐、黑色硬投影；换干员 60 ms 后 300 ms 缩放 0.92 → 1、右移 24 → 0、淡入；全部裁进舞台框）
func _draw_op_art(ci: CanvasItem, e: Dictionary, ph: bool) -> void:
	var od := _od(e)
	var tx: Texture2D = od.get("tex")
	if tx == null:
		return
	var fit := _art_fit(e, ph)
	var c := UI.ease_out(_p(sw_t0, 0.06, 0.3))
	var a := _pa(sw_t0, 0.06, 0.3) if UIMo.rm() else c
	if a <= 0.0:
		return
	var frames: int = int(od.frames)
	var locked: bool = e.get("locked", false)
	var tint: Color = Color(0.2, 0.21, 0.25) if locked else Color.WHITE
	_blit_art(ci, tx, frames, od.bb, float(od.hires), float(fit[0]) * float(od.get("ds", 1.0)), fit[1], c, a, _stage(), tint, int(t * 4.0) % maxi(1, frames), true, locked, true, true)


## 一张帧条的一帧：k2 = @2x 像素倍数，foot = 脚底中点，c = 进场进度（缩放 / 右移），a = 透明度，clip = 舞台框
## at_foot：干员立绘按帧内脚底点摆（10-21 水月：并集区底边 / 中线摆会被伞尖抬高）；非干员仍按并集区底边居中
func _blit_art(ci: CanvasItem, tx: Texture2D, frames: int, bb: Rect2, hires: float, k2: float, foot: Vector2, c: float, a: float, clip: Rect2, tint: Color, fr: int, shadow: bool, sil := false, fade := true, at_foot := false) -> void:
	var fw: float = tx.get_width() / float(maxi(1, frames))
	var k: float = k2 * 2.0 / hires * (0.92 + 0.08 * c)
	var sz := bb.size * k
	var pos := Vector2(foot.x - sz.x / 2.0 + 24.0 * (1.0 - c), foot.y - sz.y)
	if at_foot:
		pos = UI.foot_pos(foot, bb, fw, tx.get_height(), hires, k) + Vector2(24.0 * (1.0 - c), 0.0)
	if c >= 1.0:
		pos = pos.round()
	var src := Rect2(fw * fr + bb.position.x, bb.position.y, bb.size.x, bb.size.y)
	var cut := floorf(bb.size.y * 0.75) if fade else bb.size.y
	var wt := _white_of(tx)
	if shadow and wt != null:
		UI.blit_clipped(ci, wt, Rect2(pos + Vector2(14, 10) * k2 / 4.0, Vector2(sz.x, cut * k)), Rect2(src.position, Vector2(src.size.x, cut)), clip, Color(0, 0, 0, 0.35 * a))
	var body: Texture2D = wt if sil and wt != null else tx
	var col := Color(tint.r, tint.g, tint.b, tint.a * a)
	UI.blit_clipped(ci, body, Rect2(pos, Vector2(sz.x, cut * k)), Rect2(src.position, Vector2(src.size.x, cut)), clip, col)
	var rows: int = int(bb.size.y - cut)
	for y in rows:
		var f := 1.0 - (y + 0.5) / float(rows)
		UI.blit_clipped(ci, body, Rect2(pos + Vector2(0, (cut + y) * k), Vector2(sz.x, k)), Rect2(src.position + Vector2(0, cut + y), Vector2(src.size.x, 1)), clip, Color(col.r, col.g, col.b, col.a * f))


## 其他形态 / 非干员条目：同一适配规则，直接画在舞台斜带前（同干员页，不画底框，10-11 用户：「敌人那里为什么有个黑框」）；
## 非干员页换条目时四角黄色小角标与 SPECIMEN 代码先亮（T2，「灯箱」只剩角标），再出精灵（T1）；未解锁画暗剪影
func _draw_form_art(ci: CanvasItem, e: Dictionary, f: Dictionary, ph: bool) -> void:
	var sr := _stage()
	var locked: bool = e.get("locked", false)
	var a := 1.0
	var box := sr
	var cx: float = 380.0 if ph else 680.0
	var foot_y: float = sr.end.y - 8.0
	if tab != 0:
		var lb := _pa(sel_t0, 0.0, UIMo.T2)
		var tk := sr.grow(-12.0)
		if SPEC_TICKS:
			for cn in [tk.position, Vector2(tk.end.x - 14, tk.position.y), Vector2(tk.position.x, tk.end.y - 2), tk.end - Vector2(14, 2)]:
				ci.draw_rect(Rect2(cn, Vector2(14, 2)), UI.fa(UI.C_ACC, lb))
		UI.code(ci, font, tk.position + Vector2(10, 8), "SPECIMEN  //  NO.%02d" % (vlist.find(sel) + 1), 7 if ph else 8, UI.fa(UI.C_D_SUB, lb))
		a = _pa(sel_t0, UIMo.T2, UIMo.T1)
		box = sr.grow(-4.0)   # 留出 SPECIMEN 代码行；其余同干员页的舞台框
		box.position.y += 14.0
		box.size.y -= 14.0
	if f.get("tex") == null or a <= 0.0:
		return
	var tx: Texture2D = f.tex
	var hi: float = A.hires_of(tx)
	var bb := _fbb(f)
	var pf: Dictionary = f.get("pair", {})
	var bb2 := Rect2()
	var gap := 4.0
	var w2: float = bb.size.x * 2.0 / hi
	var h2: float = bb.size.y * 2.0 / hi
	if pf.get("tex") != null:
		bb2 = _fbb(pf)
		w2 += (bb2.size.x + gap) * 2.0 / hi
		h2 = maxf(h2, bb2.size.y * 2.0 / hi)
	var kmax: float = ART_K * (0.6 if ph else 1.0) if tab == 0 else (2.0 if ph else ART_K - 1.0)   # 标本：桌面 3、手机 2
	var fit := UI.art_fit(w2, h2, box, kmax, cx, foot_y)
	var k2: float = fit[0]
	var foot: Vector2 = fit[1]
	var tint: Color = Color(0.2, 0.21, 0.25) if locked else f.get("tint", Color.WHITE)
	var clip := sr
	if pf.get("tex") != null:
		var k: float = k2 * 2.0 / hi
		var total: float = (bb.size.x + gap + bb2.size.x) * k
		var x0: float = foot.x - total / 2.0
		_blit_art(ci, tx, int(f.frames), bb, hi, k2, Vector2(x0 + bb.size.x * k / 2.0, foot.y), 1.0, a, clip, tint, _form_frame(f), not locked, locked)
		_blit_art(ci, pf.tex, int(pf.frames), bb2, hi, k2, Vector2(x0 + (bb.size.x + gap) * k + bb2.size.x * k / 2.0, foot.y), 1.0, a, clip, tint, _form_frame(pf), not locked, locked)
		if not locked:
			UI.code(ci, font, Vector2(x0 + bb.size.x * k / 2.0, foot.y + 4), str(f.get("main_label", "")), 8, UI.C_D_SUB, "ma")
			UI.code(ci, font, Vector2(x0 + (bb.size.x + gap) * k + bb2.size.x * k / 2.0, foot.y + 4), str(pf.get("pair_label", f.get("pair_label", ""))), 8, UI.C_D_SUB, "ma")
		return
	var ds: float = float(f.get("dscale", 1.0))
	if ds > 1.05:
		fit = UI.art_fit(w2, h2, box, minf(kmax * ds, 6.0), cx, foot_y)
		k2 = fit[0]
	if tab in [1, 2, 3] and not locked:
		# 敌人：一圈淡青白描边（同实战「怪物轮廓光」），深色小怪在暗展示台上也看得清
		var wt := _white_of(tx)
		if wt != null:
			var k3: float = k2 * 2.0 / hi
			var fr2 := _form_frame(f)
			var fw: float = tx.get_width() / float(maxi(1, int(f.frames)))
			var src := Rect2(fw * fr2 + bb.position.x, bb.position.y, bb.size.x, bb.size.y)
			var dst := Rect2((foot - Vector2(bb.size.x * k3 / 2.0, bb.size.y * k3)).round(), bb.size * k3)
			for d in [Vector2(k3, 0), Vector2(-k3, 0), Vector2(0, k3), Vector2(0, -k3)]:
				UI.blit_clipped(ci, wt, Rect2(dst.position + d, dst.size), src, clip, Color(0.7, 0.85, 0.95, 0.5 * a))
	_blit_art(ci, tx, int(f.frames), bb, hi, k2, foot, 1.0, a, clip, tint, _form_frame(f), not locked, locked, tab in [0, 1, 2, 3, 6])


## 实机演示（干员技能 / 敌人攻击）：SubViewport 画进舞台框；右上两排平行四边形按钮，左下名字与当前段落
func _draw_demo(ci: CanvasItem, e: Dictionary, f: Dictionary) -> void:
	var dr := Rect2(146, 34, 320, 262) if phone() else _stage()
	var is_enemy: bool = f.has("enemy_demo")
	if is_enemy:
		_enemy_demo_start(f.enemy_demo, Vector2i(dr.size))
	else:
		_demo_start(f.demo, Vector2i(dr.size))
	if demo_vp != null:
		ci.draw_texture_rect(demo_vp.get_texture(), dr, false)
	ci.draw_rect(dr, UI.C_D_INK, false, 1.0)
	for cn in [dr.position, Vector2(dr.end.x - 16, dr.position.y)]:
		ci.draw_rect(Rect2(cn, Vector2(16, 3)), UI.C_ACC)
	var cur: int = -9
	if demo_game != null and demo_game.demo_pi >= 0 and not demo_game.demo_phases.is_empty():
		cur = demo_game.demo_phases[demo_game.demo_pi]
	var rows := [
		["stage", [["精零", 0], ["精一", 1], ["精二", 2]]],
		["mode", [["普攻", 3], ["一技能", 0], ["二技能", 1], ["三技能", 2], ["轮播", -1]]],
	]
	if not is_enemy and Ult.on():
		rows[1][1].insert(4, ["终结技", 4])   # 终结技演示段（run/demo.gd ULT）
	if is_enemy:
		rows = [["enemy_replay", [["重播", 0]]]]
		if f.enemy_demo in ["ishar", "paranoia", "knight_boss", "izumik"]:
			rows.push_front(["enemy_phase", [["完整转化", 0], ["人形治疗", 1], ["敌对", 2]]] if f.enemy_demo == "ishar" else ["enemy_phase", [["轮播", 0], ["一阶段", 1], ["二阶段", 2]]])
	var fs := 10 if phone() else 11
	for ri in rows.size():
		var kind: String = rows[ri][0]
		var cx := dr.end.x - 8.0
		var items: Array = rows[ri][1]
		var bf := font   # 外文：按译文量宽，整排放不下就缩字 / 换窄体（docs/276 §16.7）
		if UI.Loc.on():
			fs = 10 if phone() else 11
			var pick := [UI.slim(font, fs - 2), fs - 2]
			for q in [[font, fs], [font, fs - 1], [UI.slim(font, fs), fs], [UI.slim(font, fs - 1), fs - 1]]:
				var tot := -4.0
				for it in items:
					tot += q[0].get_string_size(UI.Loc.s(it[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, q[1]).x + 22.0
				if tot <= dr.size.x - 16.0:
					pick = q
					break
			bf = pick[0]
			fs = pick[1]
		for ii in range(items.size() - 1, -1, -1):
			var lbl: String = items[ii][0]
			var v: int = items[ii][1]
			var w: float = bf.get_string_size(lbl if not UI.Loc.on() else UI.Loc.s(lbl), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0
			cx -= w
			var cr := Rect2(Vector2(cx, dr.position.y + 8 + ri * 25), Vector2(w, 20))
			var on: bool = enemy_demo_mode == v if kind == "enemy_phase" else ((demo_stage == v) if kind == "stage" else (demo_mode == v and kind == "mode"))
			var locked_skill: bool = kind == "mode" and v >= 0 and v <= 2 and v > demo_stage
			var playing: bool = kind == "mode" and demo_mode == -1 and v == cur and demo_game != null and not demo_game.demo_basic
			UI.para(ci, cr, 6, UI.C_D_INK if on else UI.C_D_PANEL, Color(0, 0, 0, 0) if on else (UI.C_ACC if playing else UI.fa(UI.C_D_INK, 0.55)))
			UI.text_at(ci, bf, cr.get_center(), lbl, fs, UI.C_D_INV if on else (UI.fa(UI.C_D_SUB, 0.6) if locked_skill else UI.C_D_INK), "mm")
			demo_hits.append([cr, "demo", [kind, v]])
			cx -= 4.0
	var by := dr.end.y - 40.0
	ci.draw_rect(Rect2(dr.position.x + 1, by - 4, dr.size.x - 2, 43), Color(0, 0, 0, 0.55))
	if UI.Loc.on() and demo_game != null and str(demo_game.demo_label) != "":
		var n1 := UI.Loc.s("%s · 攻击演示" % e.name)
		var n2 := UI.Loc.s(str(demo_game.demo_label))
		if font.get_string_size(n1, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if phone() else 13).x + font.get_string_size(n2, HORIZONTAL_ALIGNMENT_LEFT, -1, 11 if phone() else 12).x + 14.0 > dr.size.x - 20.0:
			UI.at_w(ci, font, Vector2(dr.position.x + 10, by - 1), n1, 12 if phone() else 13, UI.C_D_INK, dr.size.x - 20.0)   # 外文长：名字一行、招式名一行（不再写英文小字，名字本身就是外文）
			UI.at_w(ci, font, Vector2(dr.position.x + 10, by + 17), n2, 11 if phone() else 12, UI.C_ACC, dr.size.x - 20.0)
			return
	UI.code(ci, font, Vector2(dr.position.x + 10, by), "%s  //  %s" % [str(e.en), "ATTACK DEMO"], 7 if phone() else 8, UI.C_D_SUB)
	UI.text_at(ci, font, Vector2(dr.position.x + 10, by + 11), "%s · 攻击演示" % e.name, 12 if phone() else 13, UI.C_D_INK)
	if demo_game != null:
		UI.text_at(ci, font, Vector2(dr.end.x - 10, by + 13), str(demo_game.demo_label), 11 if phone() else 12, UI.C_ACC, "ra")


## 右侧浅色终端面板（斜边分区 + 3 px 警示黄线）；超出设计稿的部分（宽屏 / 高屏）一直铺到屏幕边
func _panel_poly(ph: bool, vr: Rect2) -> PackedVector2Array:
	var D := _dsz()
	var top := 0.0 if ph else 48.0
	var xt := 492.0 if ph else 910.0
	var xb := 470.0 if ph else 866.0
	var y0 := minf(top, vr.position.y) if ph else top
	var y1 := maxf(D.y, vr.end.y)
	var xa := xt + (xb - xt) * (y0 - top) / (D.y - top)
	var xz := xt + (xb - xt) * (y1 - top) / (D.y - top)
	var xr := maxf(D.x, vr.end.x) + 1.0
	return PackedVector2Array([Vector2(xa, y0), Vector2(xr, y0), Vector2(xr, y1), Vector2(xz, y1)])


## 左上 ARCHIVE 浅色块（也是磨砂玻璃）
func _block_rect(ph: bool, vr: Rect2) -> Rect2:
	if ph:
		return Rect2(vr.position.x, minf(0.0, vr.position.y), 96.0 - vr.position.x, 30.0 - minf(0.0, vr.position.y))
	return Rect2(vr.position.x, 0, 120.0 - vr.position.x, 48)


## 背后层：暗底 + 辉光 + 斜带 + 描边英文名 + 立绘 / 演示（show_behind_parent，画在前层之下、玻璃之下）
func _draw_back() -> void:
	_fit_view()
	back_ci.draw_rect(Rect2(Vector2.ZERO, size), UI.C_D_BG)
	back_ci.draw_set_transform(doff, 0.0, Vector2(dk, dk))
	demo_hits.clear()
	var e: Dictionary = entries[sel] if sel >= 0 and sel < entries.size() else {}
	if not e.is_empty():
		form = clampi(form, 0, e.forms.size() - 1)
	_draw_stage(back_ci, e, phone(), _demo_form(e))


## 玻璃层：右侧面板与 ARCHIVE 块。磨砂（ui_glass.gdshader：模糊背后层 + 浅色底 0.70）；着色器不可用 / 无头 / --noglassfx 时退回 UI.C_L_GLASS 平涂
func _draw_glass() -> void:
	var ph := phone()
	var vr := Rect2(-doff / dk, size / dk)
	glass_ci.draw_set_transform(doff, 0.0, Vector2(dk, dk))
	var on := glass_on()
	glass_ci.material = glass_mat if on else null
	if on:
		var sc: float = glass_ci.get_global_transform_with_canvas().get_scale().x * get_viewport().get_final_transform().get_scale().x
		glass_mat.set_shader_parameter("radius", GLASS_R * dk * sc)
	var col := Color.WHITE if on else glass
	glass_ci.draw_colored_polygon(_panel_poly(ph, vr), col)
	glass_ci.draw_rect(_block_rect(ph, vr), col if on else UI.fa(LIGHT_BLOCK, glass.a))


func glass_on() -> bool:
	return glass_fx and glass_mat != null and not UIMo.skip_all() and Cfg.screen_copy_ok()


func _draw_panel_edge(ph: bool, vr: Rect2) -> void:
	var p := _panel_poly(ph, vr)
	draw_line(p[0], p[3], UI.C_ACC, 3.0, true)


## 顶栏：浅色标题块「ARCHIVE / 图鉴」+ 警示条（30 px / 秒缓慢滚动）+ 七个平行四边形大页签 + 收录数 + 返回
func _draw_top(ph: bool, vr: Rect2) -> void:
	var W := _dsz().x
	var ht := 0.0 if _still() else _now() * 30.0
	var unl := 0
	var total := 0
	for en in entries:
		if tab == 0 and not en.has("op"):
			continue   # 干员页的收录数只数名册干员（博士不在寻访名册里），与寻访「未解锁 N 名」对得上
		total += 1
		if not en.get("locked", false):
			unl += 1
	if ph:
		UI.hazard(self, Rect2(96, 0, 14, 30), ht)
		var cap: String = UI.Loc.s("图鉴") if UI.Loc.en() else "图鉴 · " + str(TABS[tab].cn)
		if UI.Loc.on() and font.get_string_size(UI.Loc.s(cap), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 84.0:
			cap = UI.Loc.s("图鉴")   # 日 / 韩文页名长也会压进斜纹：同英文，只留「图鉴」
		UI.text_at(self, font, Vector2(10, 15), cap, 13, UI.C_HZ, "lm", true)   # 英文「Archive · Operator」压进斜纹，只留 Archive（页签里有当前页）
		var tn: Array = TABS.map(func(q): return UI.Loc.s(str(q.cn)))
		var tc: Array = UI.tab_cols(font, tn, 11, 376.0, 14.0, 8) if UI.Loc.on() else []   # 外文：各页签按字宽分格，总宽不变（docs/276 §16.7）
		if UI.Loc.on() and not tc[3]:   # 全名放不下才用短版
			tn = TABS.map(func(q): return UI.Loc.short(str(q.cn)))
			tc = UI.tab_cols(font, tn, 11, 376.0, 14.0, 8)
		for i in TABS.size():
			var r := Rect2(116 + i * 47, 5, 45, 21)   # 8 个页签（10-30 加「事件」）：步距 50 → 47，最后一格止于 490，不压右侧面板（504 起）
			if UI.Loc.on():
				r.position.x = 116.0 + tc[2][i]
				r.size.x = tc[2][i + 1] - tc[2][i] - 2.0
			var on := i == tab
			UI.para(self, r, 6, UI.C_ACC if on else UI.C_D_PANEL, Color(0, 0, 0, 0) if on else UI.fa(UI.C_D_INK, 0.8))
			var tf := UI.fit_line(font, UI.Loc.short(str(TABS[i].cn)), 11, 39.0, 8)   # 英文 Operator / Ending 比两个汉字宽：缩字号塞进 45 宽的斜格
			if UI.Loc.on():
				UI.text_at(self, tc[0], r.get_center() + Vector2(0, 1), tn[i], tc[1], UI.C_HZ if on else UI.C_D_INK, "mm")
			else:
				UI.text_at(self, font, r.get_center() + Vector2(0, 1), tf[0], tf[1], UI.C_HZ if on else UI.C_D_INK, "mm")
			hits.append([r.grow(2.0), "cat", i])
		var br := Rect2(W - 52 - _ir, 6, 42, 20)
		UI.para(self, br, 6, UI.C_L_INK)
		if UI.Loc.on():
			UI.at_w(self, font, br.get_center() + Vector2(0, 1), Pad.hint("ESC", "Ⓑ", "返回"), 10, UI.C_L_INV, 32.0, "mm")
		else:
			UI.text_at(self, font, br.get_center() + Vector2(0, 1), Pad.hint("ESC", "Ⓑ", "返回"), 10, UI.C_L_INV, "mm")
		hits.append([br.grow(6.0), "back", 0])
		return
	draw_rect(Rect2(120, 0, vr.end.x - 120.0, 48), UI.C_D_PANEL)
	draw_line(Vector2(vr.position.x, 48), Vector2(vr.end.x, 48), UI.C_D_INK, 2.0)
	UI.hazard(self, Rect2(120, 0, 20, 48), ht)
	UI.code(self, font, Vector2(18, 7), "ARCHIVE", 9, UI.C_HZ)
	UI.text_at(self, font, Vector2(18, 19), "图鉴", 18, UI.C_HZ, "la", true)
	for i in TABS.size():
		var x := 156.0 + i * 106.0
		var r := Rect2(x, 8, 100, 34)
		var on := i == tab
		UI.para(self, r, 10, UI.C_ACC if on else Color(0, 0, 0, 0), Color(0, 0, 0, 0) if on else UI.C_D_INK)
		if UI.Loc.on():   # 外文：右边是斜边，字长了就缩，不压边（日文「オペレーター」；docs/276 §16.7）
			var tf := UI.word_fit(font, UI.Loc.s(str(TABS[i].cn)), 13, 70.0)
			UI.text_at(self, tf[0], Vector2(x + 22, 10), str(TABS[i].cn), tf[1], UI.C_HZ if on else UI.C_D_INK, "la", on)
		else:
			UI.text_at(self, font, Vector2(x + 22, 10), str(TABS[i].cn), 13, UI.C_HZ if on else UI.C_D_INK, "la", on)
		UI.code(self, font, Vector2(x + 20, 28), str(TABS[i].en), 7, UI.C_HZ if on else UI.C_D_SUB)
		hits.append([r, "cat", i])
	UI.code(self, font, Vector2(W - 128, 20), "%d / %d" % [unl, total], 9, UI.C_D_SUB, "ra")
	var back := Rect2(W - 112, 10, 96, 28)
	UI.para(self, back, 8, Color(0, 0, 0, 0), UI.C_D_INK)
	var bk := "" if Pad.using else "ESC"   # 11-01 巡检：键名不夹在按钮文字里（同 10-31 TA H7），左内侧按键牌、字往右让
	var bx: float = back.position.x + 12.0 + UI.key_w(self, font, bk, 9) + 4.0
	if UI.Loc.on() and UI.key_shift(bk, 1.0) > 0.0:   # 外文：字放在按键牌右边剩下的地方（韩文「돌아가기」原来压着 ESC 牌）
		UI.at_w(self, font, Vector2((bx + back.end.x - 7.0) * 0.5, back.get_center().y + 1.0), "返回", 12, UI.C_D_INK, back.end.x - 7.0 - bx, "mm")
	else:
		UI.text_at(self, font, back.get_center() + Vector2(UI.key_shift(bk, 14.0), 1), Pad.hint("返回", "返回  Ⓑ", "返回"), 12, UI.C_D_INK, "mm")
	UI.btn_key(self, font, back, bk, UI.C_D_INK, 9, 12.0)
	hits.append([back.grow(4.0), "back", 0])


## 左职业框轨（桌面干员页）：ALL + 8 职业；当前筛选 = 黄底黑图标；当前干员的职业 = 黄色细框；没有干员的职业变暗、不可点
func _draw_rail(ph := false) -> void:
	var cs: Array = [""]
	cs.append_array(CLASS_ORDER)
	var cur_cls: String = entries[sel].get("cls", "") if sel < entries.size() else ""
	var sz := 24.0 if ph else 36.0
	for i in cs.size():
		var c: String = cs[i]
		var r := Rect2(4, 42 + i * 33, sz, sz) if ph else Rect2(24, 64 + i * 44, sz, sz)
		var n := _class_count(c)
		var dim := 1.0 if n > 0 else 0.3
		var on := c == filter
		if on:
			draw_rect(r, UI.C_ACC)
		else:
			draw_rect(r, UI.C_D_PANEL)
			draw_rect(r, UI.fa(UI.C_D_INK, dim), false, 1.0)
		var gc := UI.C_HZ if on else UI.fa(UI.C_D_INK, dim)
		if c == "":
			UI.text_at(self, font, r.get_center() + Vector2(0, 1), "ALL", 8 if ph else 10, gc, "mm", true)
		else:
			UI.class_glyph(self, c, r.get_center(), 6.0 if ph else 9.0, gc, 1.5 if ph else 2.0)
			if c == cur_cls and not on:
				draw_rect(r.grow(2.0), UI.C_ACC, false, 1.0)
		if rail_focus and on:
			draw_rect(r.grow(4.0), UI.C_ACC, false, 2.0)
		if n > 0:
			hits.append([r.grow(3.0), "cls", c])


func _draw_grid(ph: bool) -> void:
	var g := _grid()
	var cols_n: int = g.cols
	var rows_n: int = g.rows
	scroll = clampi(scroll, 0, _max_scroll())
	if not ph:
		var hdr := "%s  //  %s" % [["OPERATORS", "ENEMIES", "ELITES", "BOSSES", "ITEMS", "RELICS", "ENDINGS", "EVENTS"][tab], ("GROUP: CLASS" if group_cls else "SORT: CLASS") if tab == 0 and filter == "" else (filter if tab == 0 else "%d ENTRIES" % vlist.size())]
		UI.code(self, font, Vector2(g.x0, 56), hdr, 8, UI.C_D_SUB)
	if tab == 0 and filter == "" and not ph:
		_draw_group_toggle(g, ph)
	var u := _now() - open_t0
	var grp := _grouped()
	for h in vhead:
		var hr0: int = int(h[0])
		if not _row_fits(hr0, scroll):
			continue
		var hr: int = hr0 - scroll
		var ha := 1.0 if _still() else UI.ease_out(clampf((u - 0.02 * hr * cols_n) / 0.2, 0.0, 1.0))
		_class_band(Vector2(g.x0, _row_top(hr0, scroll) - _band_h()), cols_n * g.step.x - (g.step.x - g.card.x), str(h[1]), ha, ph)
	for vi in vlist.size():
		var row0: int = _cell(vi) / cols_n
		var row: int = row0 - scroll
		if (grp and not _row_fits(row0, scroll)) or (not grp and (row < 0 or row >= rows_n)):
			continue
		var cc: int = _cell(vi) % cols_n
		var i: int = vlist[vi]
		var r := Rect2(g.x0 + cc * g.step.x, _row_top(row0, scroll), g.card.x, g.card.y)
		hits.append([r, "card", i])
		var a := 1.0
		var flash := 0.0
		if tab == 0:
			if UIMo.rm() and not UIMo.skip_all():
				a = UIMo.rm_fade(open_t0)
			elif not _still():
				var ti := UI.ease_out(clampf((u - 0.02 * (row * cols_n + cc)) / 0.2, 0.0, 1.0))
				a = ti
				r.position.y += roundf(16.0 * (1.0 - ti))
		else:
			var ig := _ign(row + cc)
			a = ig.x
			flash = ig.y
		if a <= 0.0:
			continue
		_card(r, entries[i], i, a, flash, ph)
	var ms := _max_scroll()
	if ms > 0:
		var gx: float = g.x0 + cols_n * g.step.x - 2.0
		var gh: float = (rows_n - 1) * g.step.y + g.card.y
		draw_rect(Rect2(gx, g.y0, 2, gh), UI.fa(UI.C_D_INK, 0.15))
		var th := maxf(16.0, gh * rows_n / float(rows_n + ms))
		draw_rect(Rect2(gx, g.y0 + (gh - th) * scroll / float(ms), 2, th), UI.C_ACC)
		if ph:
			var more := 0
			for vi in vlist.size():
				var rv: int = _cell(vi) / cols_n
				if (grp and rv > scroll and not _row_fits(rv, scroll)) or (not grp and rv >= scroll + rows_n):
					more += 1
			UI.code(self, font, Vector2(g.x0 + (cols_n * g.step.x - 6.0) / 2.0, PHONE.y - 14), "SWIPE  +%d" % more if more > 0 else "SWIPE  ▲", 7, UI.C_D_SUB, "ma")


## 「全部 / 按职业」切换：桌面在网格表头右侧，键盘 G；手机不显示（只用左侧职业栏）
func _draw_group_toggle(g: Dictionary, ph: bool) -> void:
	var w := 58.0
	var h := 18.0
	var x1: float = g.x0 + g.cols * g.step.x - 8.0
	var y := 50.0
	var labels := ["全部", "按职业"]
	for k in 2:
		var r := Rect2(x1 - (2 - k) * (w + 2.0), y, w, h)
		var on := (k == 1) == group_cls
		draw_rect(r, UI.C_ACC if on else UI.C_D_PANEL)
		draw_rect(r, UI.C_D_INK if on else UI.fa(UI.C_D_INK, 0.6), false, 1.0)
		UI.text_at(self, font, r.get_center() + Vector2(0, 1), labels[k], 10 if ph else 11, UI.C_HZ if on else UI.C_D_INK, "mm", on)
		hits.append([r.grow(3.0), "group", k == 1])
	if not ph and not Pad.touch:
		# 键名画成按键牌（11-01 巡检二轮：原先一个孤零零的 8 号「G」，看不出是快捷键）
		var gw: float = font.get_string_size("G", HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 12.0
		UI.keycap(self, font, Vector2(x1 - 2.0 * (w + 2.0) - 6.0 - gw, y + 1.0), "G", UI.C_D_SUB, 9)


## 分组条（学原作：只用小图标，不占卡位）：原作职业线稿小图标 + 职业名 + 人数，后面一条细线，左端职业色短竖条
func _class_band(p: Vector2, w: float, cls: String, a: float, ph: bool) -> void:
	if a <= 0.0:
		return
	var h := _band_h()
	var col: Color = Character.CLASS_COL.get(cls, UI.C_D_INK)
	var cy := p.y + (5.0 if phone() else 7.0)
	draw_rect(Rect2(p.x, cy - 5.0, 2.0, 10.0), UI.fa(col, a))
	var isz := 12.0 if ph else 14.0
	var ic: Texture2D = CLASS_ICONS.get(cls)
	if ic != null:
		draw_texture_rect(ic, Rect2(Vector2(p.x + 6.0, cy - isz * 0.5).round(), Vector2(isz, isz)), false, UI.fa(UI.C_D_INK, a))
	var tx := p.x + 6.0 + isz + 5.0
	var fs := 11 if ph else 12
	UI.text_at(self, font, Vector2(tx, cy + 1.0), cls, fs, UI.fa(UI.C_D_INK, a), "lm", true)
	var nx := tx + UI.cwidth(font, cls, fs) + 6.0
	UI.text_at(self, font, Vector2(nx, cy + 1.0), str(_class_count(cls)), fs - 2, UI.fa(UI.C_D_SUB, a), "lm")
	var lx := nx + UI.cwidth(font, str(_class_count(cls)), fs - 2) + 8.0
	draw_line(Vector2(lx, cy + 1.0), Vector2(p.x + w, cy + 1.0), UI.fa(UI.C_D_INK, 0.25 * a), 1.0)


## C4' 名册卡（暗场）：顶部 4 px 色条、左上职业框、右上精英菱形、底部反色名字条；选中 = 抬起 10 px + 黑投影 + 2 px 框 + 底部黄条 + 卡上方黄线
func _card(r: Rect2, e: Dictionary, i: int, a: float, flash: float, ph: bool) -> void:
	var lift := _lift(i)
	var hv: float = hover.get(i, 0.0)
	var ph_lift := phone()   # 手机卡间只有 14：抬起 10 → 4、上沿黄线 7 → 5，留在缝里不压上一行
	var rise := Vector3(4.0 if ph_lift else 10.0, 4.0, 5.0 if ph_lift else 7.0)   # 选中抬起、悬停抬起、黄线离卡顶
	if UI.Loc.on() and not (ph_lift and tab == 0):   # 外文名字有往下伸的字母、会折两行：抬起和黄线都留在卡间的空隙里（电脑 10 / 8，手机 6），不盖上面那张卡的名字
		rise = Vector3(2.0, 0.0, 4.0) if ph_lift else Vector3(3.0, 1.0, 4.0)
	r.position.y -= roundf(rise.x * lift + rise.y * hv)
	var locked: bool = e.get("locked", false)
	var op: bool = e.has("op")
	var selv := lift > 0.5
	if lift > 0.01:
		draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(0, 0, 0, 0.85 * a * minf(1.0, lift)))
	draw_rect(r, UI.fa(UI.C_D_PANEL if selv else UI.C_D_CARD, a))
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, 4), UI.fa(UI.C_D_SUB if locked else _band_col(e), a))
	var nf := {}   # 外文名字长：折行写全，名字条往上长 up，图让到条的上方（docs/276 §16.7）
	var up := 0.0
	if UI.Loc.on():
		nf = _card_name("???" if locked else str(e.name), 11 if ph else 12, r.size.x - 6.0)
		if nf.lines.size() > 1:
			up = nf.lines.size() * (nf.size + 1.0) + 7.0 - 21.0
	if e.has("od") and tab == 0:
		var od := _od(e)
		if locked:
			var od2 := od.duplicate()
			od2.tex = _white_of(od.get("tex"))
			UI.card_art(self, r, od2, 0, UI.fa(Color(0.3, 0.31, 0.35), a), 24.0)
		else:
			UI.card_art(self, _op_up(r, od, up), od, 0, Color(1, 1, 1, a), 24.0)
	else:
		_tile_art(r, e, a, up)
	var nb := Rect2(r.position.x + 1, r.end.y - 22, r.size.x - 2, 21)
	if UI.Loc.on():
		var nlh: float = nf.size + 1.0
		var two: bool = nf.lines.size() > 1
		nb = Rect2(nb.position.x, nb.position.y - up, nb.size.x, nb.size.y + up)
		draw_rect(nb, UI.fa(UI.C_D_INK, a))
		for li in nf.lines.size():   # 多行时底下多留 2：选中的黄条不压末行
			UI.text_at(self, nf.font, Vector2(nb.get_center().x, nb.get_center().y - (1.0 if two else 0.0) + (li - (nf.lines.size() - 1) * 0.5) * nlh), nf.lines[li], nf.size, UI.fa(UI.C_D_INV, a), "mm")
	else:
		draw_rect(nb, UI.fa(UI.C_D_INK, a))
		var fl := UI.fit_line(font, "???" if locked else str(e.name), 11 if ph else 12, r.size.x - 8.0, 8)
		UI.text_at(self, font, nb.get_center(), fl[0], fl[1], UI.fa(UI.C_D_INV, a), "mm")
	if op:
		UI.class_box(self, r.position + Vector2(4, 8), 14 if ph else 16, str(e.cls), false, UI.C_D_INK, UI.C_D_INV, a)
		for k in int(e.get("elite", 0)):
			UI.diamond(self, Vector2(r.end.x - 8 - k * 9, r.position.y + 14), 3.0, UI.fa(UI.C_ACC, a))
	draw_rect(r, UI.fa(UI.C_D_INK, a * (1.0 if selv else 0.8)), false, 2.0 if selv else 1.0)
	var hl := maxf(lift, hv * 0.6)
	if hl > 0.01:
		var e2 := UI.ease_out(minf(hl, 1.0))
		draw_rect(Rect2(r.position.x, r.end.y - 4, r.size.x * e2, 4), UI.fa(UI.C_ACC, a))
		draw_rect(Rect2(r.position.x - 4, r.position.y - rise.z, (r.size.x + 8) * e2, 2), UI.fa(UI.C_ACC, a))
	if flash > 0.0:
		draw_rect(r, Color(1, 1, 1, 0.3 * flash))


## 外文的卡片名：先两行（字号不小于 9），再三行，最长的名字四行（手机上的 Derivative Terminal - Supercharged Mod）；都写全，只在词间断
func _card_name(s: String, size: int, w: float) -> Dictionary:
	var f := UI.rows_any(font, s, size, w, 2, 9)
	if f.fit and not f.get("cut", false):
		return f
	var f3 := UI.rows_any(font, s, size, w, 3, 8)
	if not f.fit and not f3.fit:   # 固定 8 号，写满名字条；连字号跟着前一个词放不下时，让它起头一行
		var f4 := UI.rows_px(font, s, 8, w + 4.0, 4, 8, true, true)
		return f4 if f4.fit else UI.rows_px(font, UI.Loc.s(s).replace(" - ", "\n- "), 8, w + 4.0, 4, 8, true, true)
	return f if f.fit and (f3.get("cut", false) or not f3.fit) else f3   # 日文两行要拆词、三行不用：写三行


## 外文：列表行标题里的名字放进 room：先一行，手机放不下折两行（在 hh 高的标题区里居中），都写全（docs/276 §16.7）
func _head_name(s: String, x: float, y: float, dy: float, size: int, room: float, hh: float, ph: bool, col: Color) -> void:
	var one := UI.word_fit(font, UI.Loc.s(s), size, room, 9)
	if not ph or one[2] <= room and one[1] >= size - 2:
		UI.at_w(self, font, Vector2(x, y + dy), s, size, col, room)
		return
	var f := UI.rows_any(font, s, size - 1, room, 2, 9)
	var lh: float = f.size + 1.5
	for i in f.lines.size():
		UI.text_at(self, f.font, Vector2(x, y + hh * 0.5 + (i - (f.lines.size() - 1) * 0.5) * lh), f.lines[i], f.size, col, "lm")


## 外文名字折行时，干员小像同倍率上移 up，最多移到头顶离上沿色条 2（docs/276 §16.7）
func _op_up(r: Rect2, od: Dictionary, up: float) -> Rect2:
	var tx: Texture2D = od.get("tex")
	if tx != null and up > 0.0:
		var fw: float = tx.get_width() / float(maxi(1, int(od.get("frames", 1))))
		var d := UI.card_place(r, fw, tx.get_height(), od.get("hires", 1.0), UI.card_bb(od, tx), 24.0, float(od.get("ds", 1.0)))
		r.position.y -= clampf(d.position.y - r.position.y - 7.0, 0.0, up)
	return r


## 非干员格子：第一个形态的第 0 帧，按格子缩放（≥ 2 倍取整数倍），裁进卡框；未解锁画暗剪影。up：外文名字条长高的部分，图缩在条的上方
func _tile_art(r: Rect2, e: Dictionary, a: float, up := 0.0) -> void:
	if tab == TAB_EVENT:
		var area := Rect2(r.position.x + 2, r.position.y + 5, r.size.x - 4, r.size.y - 5 - 22 - up)
		_ev_blit(self, e, area, a, true)
		return
	var f: Dictionary = e.forms[0] if not e.forms.is_empty() else {}
	var tx: Texture2D = f.get("tex")
	if tx == null:
		return
	var bb := _fbb(f)
	var area := Rect2(r.position.x + 5, r.position.y + 9, r.size.x - 10, r.size.y - 9 - 26)
	if up > 0.0:
		area = Rect2(area.position.x, r.position.y + 7, area.size.x, r.size.y - 7 - 25 - up)
	var hi: float = A.hires_of(tx)   # @2x 帧条（docs/94 重画）按美术像素取整数倍，和 1x 同尺寸
	var k: float = minf(area.size.x / bb.size.x, area.size.y / bb.size.y) * hi
	if k >= 2.0:
		k = floorf(k)
	k /= hi
	var sz := bb.size * k
	var dst := Rect2(Vector2(area.get_center().x - sz.x / 2.0, area.end.y - sz.y).round(), sz)
	var locked: bool = e.get("locked", false)
	var src := Rect2(bb.position, bb.size)   # 第 0 帧（并集区是帧内坐标）
	if locked:
		UI.blit_clipped(self, _white_of(tx), dst, src, r.grow(-2.0), Color(0.3, 0.31, 0.35, a))
	else:
		var tint: Color = f.get("tint", Color.WHITE)
		UI.blit_clipped(self, tx, dst, src, r.grow(-2.0), Color(tint.r, tint.g, tint.b, a))


## 名字块：微型代码 + 中文名（粗）+ 宽字距英文（打字机）+ 职业框 + 标签片；桌面干员页再加 2×2 档案小表
func _draw_name(e: Dictionary, ph: bool, demo: bool) -> void:
	if ph and demo:
		return
	var locked: bool = e.get("locked", false)
	var op: bool = e.has("op")
	var x: float = 152.0 if ph else 452.0
	var y0: float = 208.0 if ph else 452.0
	var na := _name_a()
	var frac := _name_frac()
	var no := vlist.find(sel) + 1
	var nr := {}   # 外文手机：标本图从 x ≈ 325 起，名字一行放不下就折两行往上长（docs/276 §16.7）
	var one: Array = []
	if ph and UI.Loc.on() and not locked:
		one = UI.word_fit(font, UI.Loc.s(str(e.name)), 28, 166.0, 20)
		if one[2] > 166.0:
			nr = UI.rows_any(font, str(e.name), 21, 166.0, 2, 12)
	var up: float = 0.0 if nr.is_empty() else nr.lines.size() * (nr.size + 3.0) - 34.0
	var kind := str(e.cls) if op else str(e.tag)
	if kind == "Boss":   # 「No.05  //  Boss」整串没有汉字，查表时不拆段，先单独译（docs/276 §16.8）
		kind = UI.Loc.s(kind)
	UI.code(self, font, Vector2(x, y0 - maxf(0.0, up)), "No.%02d  //  %s" % [no, kind], 7 if ph else 9, UI.C_D_SUB)
	if na > 0.0:
		var fl := UI.fit_line(font, "???" if locked else str(e.name), 28 if ph else 44, 310.0 if ph else 400.0, 16)
		var nfo := font
		if not one.is_empty():
			nfo = one[0]
			fl = [UI.Loc.s(str(e.name)), one[1]]
		elif UI.Loc.on() and not locked and fl[0] != UI.Loc.s(str(e.name)):   # 外文：缩到底还放不下就换压缩字，不截断
			var wf := UI.word_fit(font, UI.Loc.s(str(e.name)), 28 if ph else 44, 310.0 if ph else 400.0, 14)
			nfo = wf[0]
			fl = [UI.Loc.s(str(e.name)), wf[1]]
		if nr.is_empty():
			UI.text_at(self, nfo, Vector2(x - 2, y0 + (10 if ph else 14)), fl[0], fl[1], UI.fa(UI.C_D_INK, na), "la", true)
		else:
			for li in nr.lines.size():
				UI.text_at(self, nr.font, Vector2(x - 1, y0 + 10.0 - up + li * (nr.size + 3.0)), nr.lines[li], nr.size, UI.fa(UI.C_D_INK, na), "la", true)
		var en_s: String = "UNKNOWN" if locked else str(e.en)
		en_s = en_s.substr(0, int(round(en_s.length() * clampf(frac, 0.0, 1.0))))
		var es := 10 if ph else 13
		var ew := UI.en_width(font, en_s, es, 4.0 if ph else 5.0)
		var max_w := 310.0 if ph else 400.0
		if ew > max_w and en_s.length() > 0:
			es = maxi(7, int(es * max_w / ew))
		UI.en(self, font, Vector2(x + 2, y0 + (46 if ph else 70) + UI.cond(font).get_ascent(es)), en_s, es, UI.fa(UI.C_D_SUB, na), 4.0 if ph else 5.0)
	if locked:
		return
	var ty: float = y0 + (64 if ph else 96)
	var tx: float = x
	if op:
		var bs: float = 18.0 if ph else 22.0
		UI.class_box(self, Vector2(x, ty), bs, str(e.cls), false, UI.C_D_INK, UI.C_D_INV, na)
		tx += bs + 8.0
	var xmax: float = 466.0 if ph else 860.0
	var n := 0
	var csz := 10 if ph else 11
	if UI.Loc.on():   # 外文：按画出来的译文量宽，一排放不下先缩一两号
		for sz in range(csz, csz - 3, -1):
			csz = sz
			var tot := 0.0
			for tg in e.get("chips", []).slice(0, 2 if ph else 99):
				tot += font.get_string_size(UI.Loc.short(str(tg)), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 22.0
			if tx + tot - 6.0 <= xmax:
				break
	for tg in e.get("chips", []):
		var tw: float = font.get_string_size(str(tg), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0
		if UI.Loc.on():
			tw = font.get_string_size(UI.Loc.short(str(tg)), HORIZONTAL_ALIGNMENT_LEFT, -1, csz).x + 16.0
		if tx + tw > xmax or (ph and n >= 2):
			break
		tx += UI.ctag(self, font, Vector2(tx, ty + (0 if ph else 1)), str(tg), csz, true, na)
		n += 1
	if op and not ph:
		var pf: Dictionary = lore.get(str(e.id), {}).get("profile", {})
		var i := 0
		for k in ["性别", "出身地", "种族", "所属"]:
			if not pf.has(k) or str(pf[k]) == "":
				continue
			var px: float = x + (i % 2) * 200.0
			var py: float = 584.0 + (i / 2) * 30.0
			UI.text_at(self, font, Vector2(px, py - 2), k, 9, UI.C_D_SUB)
			UI.text_at(self, font, Vector2(px, py + 10), str(pf[k]), 13, UI.C_D_INK)
			i += 1


## 动作 / 形态切换：平行四边形小按钮（待机 / 跑步 / 攻击 / 技能 / … / 演示），一行放不下时按比例压窄
func _draw_forms(e: Dictionary, ph: bool) -> void:
	if e.get("locked", false) or e.forms.size() <= 1:
		return
	var y: float = 300.0 if ph else 652.0
	var x0: float = 150.0 if ph else 452.0
	var avail: float = (466.0 if ph else 860.0) - x0
	var n: int = e.forms.size()
	var gap := 6.0 if not ph else 4.0
	var w: float = minf(66.0 if not ph else 60.0, (avail - gap * (n - 1)) / n)
	for i in n:
		var r := Rect2(x0 + i * (w + gap), y, w, 26.0 if not ph else 22.0)
		var on := i == form
		UI.para(self, r, 8.0 if not ph else 6.0, UI.C_D_INK if on else UI.fa(UI.C_D_BG, 0.6), Color(0, 0, 0, 0) if on else UI.C_D_INK)
		var fl := UI.fit_line(font, str(e.forms[i].label), 11 if not ph else 10, w - 14.0, 8)
		UI.text_at(self, font, r.get_center() + Vector2(0, 1), fl[0], fl[1], UI.C_D_INV if on else UI.C_D_INK, "mm")
		hits.append([r.grow(2.0), "form", i])


# ---------------------------------------------------------------- 右侧数据面板
func _panel_x() -> Vector2:
	return Vector2(504, 730) if phone() else Vector2(932, 1244)


func _draw_panel(e: Dictionary, ph: bool) -> void:
	var px := _panel_x()
	var oa := _open_a()
	var odx := _open_dx()
	tx_max = 0.0
	_xf(odx)
	if not e.has("op") or e.get("locked", false):
		_draw_data(e, ph, px, oa, odx)
		_xf()
		return
	var fh: String = ["PROFILE", "STATS", "SKILL", "GROWTH"][info_tab]
	UI.code(self, font, Vector2(px.x, 14 if ph else 72), fh if ph and _ir > 0.0 else "OPERATOR FILE  //  %s" % fh, 7 if ph else 8, UI.fa(UI.C_L_SUB, oa))   # 手机「返回」为胶囊左挪时只留页名，不压字
	var tr := Rect2(px.x, 34 if ph else 86, px.y - px.x, 26 if ph else 30)
	var rs: Array = UI.c_tabs(self, font, tr, INFO_TABS, _itab_pos(), 6.0 if ph else 8.0, 12 if ph else 13, oa)
	for i in rs.size():
		hits.append([rs[i], "itab", i])
	var box := Rect2(px.x, 72 if ph else 130, px.y - px.x, (352 if ph else 696) - (72 if ph else 130))
	var n := _now()
	if not _still() and itab_t0 > 0.0 and n - itab_t0 < 0.1 and itab_prev != info_tab:
		_content(e, itab_prev, box, ph, oa * (1.0 - (n - itab_t0) / 0.1), odx, false)
	else:
		_content(e, info_tab, box, ph, oa, odx, true)
	_xf()


func _content(e: Dictionary, which: int, box: Rect2, ph: bool, am: float, odx: float, motion: bool) -> void:
	match which:
		0:
			_c_profile(e, box, ph, am, odx, motion)
		1:
			_c_stats(e, box, ph, am, odx, motion)
		2:
			_c_skills(e, box, ph, am, odx, motion)
		3:
			_c_growth(e, box, ph, am, odx, motion)


## 第 i 行的位移与透明度（含打开时整体滑入），并把变换设好
func _rowm(i: int, am: float, odx: float, motion: bool) -> float:
	var m := _row(i) if motion else Vector2(0, 1)
	_xf(odx + m.x)
	return m.y * am


func _c_profile(e: Dictionary, box: Rect2, ph: bool, am: float, odx: float, motion: bool) -> void:
	var a := _rowm(0, am, odx, motion)
	var paras: Array = _op_profile(str(e.id), e.op, ph)
	var y := box.position.y
	if UI.Loc.on():
		_profile_loc(paras, box, ph, am, odx, motion)
		return
	for pi in paras.size():
		a = _rowm(pi, am, odx, motion)
		var s: String = paras[pi]
		var hdr := ""
		if s.begins_with("【本作定位】"):
			hdr = "ROLE  //  本作定位"
			s = s.substr(6)
		elif pi == 0 and not ph:
			hdr = "PROFILE  //  档案"
		elif pi == 0:
			hdr = "PROFILE"
		if hdr != "":
			UI.code(self, font, Vector2(box.position.x, y), hdr, 7 if ph else 8, UI.fa(UI.C_L_SUB, a))
			y += 14.0
		var left := box.end.y - y - 6.0 * (paras.size() - pi - 1) - 18.0 * (paras.size() - pi - 1)
		var share := left if pi == paras.size() - 1 else left * (0.7 if pi == 0 else 0.5)
		var f := UI.fit(font, s, box.size.x, share, [13, 12, 11] if not ph else [12, 11, 10])
		y += UI.draw_fit(self, font, Vector2(box.position.x, y), f, UI.fa(UI.C_L_INK, a)) + 10.0


## 外文的长说明（docs/276 §16.7）：手机上最小字号也写不下时写全，整段上下拖着看，右边一条细滚动条
var tx_key := ""
var tx_scroll := 0.0
var tx_max := 0.0
var tx_r := Rect2()


## rows = [[高, 画法(顶边 y)]…]，从上往下排进 box；写不下就滚，只画完整落在框里的行（没有裁剪层，整行出入）。key 变了（换条目、换页）回到最上面
func _scroll_rows(key: String, rows: Array, box: Rect2, a: float) -> void:
	if key != tx_key:
		tx_key = key
		tx_scroll = 0.0
	tx_max = maxf(0.0, rows.reduce(func(h, r): return h + float(r[0]), 0.0) - box.size.y)
	tx_scroll = clampf(tx_scroll, 0.0, tx_max)
	tx_r = box.grow(6.0)
	var y := box.position.y - tx_scroll
	for r in rows:
		if r[1] is Callable and y >= box.position.y - 1.0 and y + float(r[0]) <= box.end.y + 1.0:
			r[1].call(y)
		y += float(r[0])
	if tx_max > 0.0:
		var tr := Rect2(box.end.x + 4.0, box.position.y, 2.0, box.size.y)
		draw_rect(tr, UI.fa(UI.C_L_INK, 0.15 * a))
		var th: float = tr.size.y * tr.size.y / (tr.size.y + tx_max)
		draw_rect(Rect2(tr.position.x - 1.0, tr.position.y + (tr.size.y - th) * tx_scroll / tx_max, 4.0, th), UI.fa(UI.C_L_INK, 0.6 * a))


## 外文的档案几段：用同一个字号，取全部写得下的最大一档（收行距、窄体依次试）；最小一档也写不下就按它写全，整页拖着看
func _profile_loc(paras: Array, box: Rect2, ph: bool, am: float, odx: float, motion: bool) -> void:
	var body: Array = paras.map(func(s): return UI.Loc.s(str(s).trim_prefix("【本作定位】")))
	var heads: Array = range(paras.size()).map(func(i): return "ROLE  //  本作定位" if str(paras[i]).begins_with("【本作定位】") else (("PROFILE" if ph else "PROFILE  //  档案") if i == 0 else ""))   # 各段上面的小标题
	var room := box.size.y - 14.0 * heads.filter(func(h): return h != "").size() - 10.0 * (paras.size() - 1)
	var sizes: Array = [12, 11, 10] if ph else [13, 12, 11, 10]
	var ft: Array = []
	for q in [[false, 0.0], [false, -1.0], [true, -1.0], [true, -2.0], [false, 0.0]]:
		for sz in sizes:
			var f: Font = UI.slim(font, UI.fs(sz)) if q[0] else font
			ft = body.map(func(b):
				var r := UI.fit(f, b, box.size.x, 9999.0, [sz], q[1])
				r.font = f
				return r)
			if ft.reduce(func(h, r): return h + float(r.h), 0.0) <= room:
				break
		if ft.reduce(func(h, r): return h + float(r.h), 0.0) <= room:
			break
	var rows: Array = []
	for i in paras.size():
		if heads[i] != "":
			rows.append([14.0, func(y): UI.code(self, font, Vector2(box.position.x, y), heads[i], 7 if ph else 8, UI.fa(UI.C_L_SUB, _rowm(i, am, odx, motion)))])
		var fi: Dictionary = ft[i]
		var asc: float = fi.font.get_ascent(fi.size)
		for ln in fi.lines:
			rows.append([fi.lh, func(y): draw_string(fi.font, Vector2(box.position.x, y + asc), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fi.size, UI.fa(UI.C_L_INK, _rowm(i, am, odx, motion)))])
		if i < paras.size() - 1:
			rows.append([10.0, null])
	_scroll_rows("profile|%d|%d" % [tab, sel], rows, box, _rowm(0, am, odx, motion))


## 数值表缓存（条目字典里存一份；InitialStats 读 doctor.json）
func _sheet(e: Dictionary) -> Dictionary:
	if not e.has("sheet"):
		e["sheet"] = InitialStats.sheet(str(e.id), e.op)
	return e.sheet


func b_mon3tr(sh: Dictionary) -> bool:
	return "Mon3tr" in str(InitialStats.row(sh, "atk").get("label", ""))


## 属性页：主控数值表（与选人「属性」页同源）。两列大数字（攻击行带段数 / 附加伤害），干员特有行（治疗 / 歌域 / 穿透 / 对精英）接在后面，
## 再是定位标签与口径说明；数字过长时按列宽缩字
func _c_stats(e: Dictionary, box: Rect2, ph: bool, am: float, odx: float, motion: bool) -> void:
	var sh: Dictionary = _sheet(e)
	var x0 := box.position.x
	var w := box.size.x
	var y := box.position.y
	var a := _rowm(0, am, odx, motion)
	UI.code(self, font, Vector2(x0, y), "LEADER  //  E0  //  NO RELIC", 7 if ph else 8, UI.fa(UI.C_L_SUB, a))
	y += 14.0 if ph else 18.0
	var all: Array = sh.rows + sh.extra
	var cw := w / 2.0
	var lh := 34.0 if ph else 46.0
	var vs := 15 if ph else 19
	for i in all.size():
		var r: Dictionary = all[i]
		if i % 2 == 0:
			a = _rowm(1 + i / 2, am, odx, motion)
		var cx := x0 + (i % 2) * cw
		var cy := y + (i / 2) * lh
		if UI.Loc.on():   # 外文（docs/276 §16.7）：英文标签和英文小字说的是同一个词，只留标签；日 / 韩文两样放不下时也只留标签
			var lt := UI.Loc.s(InitialStats.label_text(r))
			var cwd: float = UI.en_width(font, str(r.en), 8, 2.0) + 4.0
			if UI.Loc.en() or UI.word_fit(font, lt, 9, cw - 8.0 - cwd, 8)[2] > cw - 8.0 - cwd:
				cwd = 0.0
			else:
				UI.code(self, font, Vector2(cx, cy), str(r.en), 8, UI.fa(UI.C_L_SUB, a))
			UI.at_w(self, font, Vector2(cx + cwd, cy - 2), lt, 9, UI.fa(UI.C_L_SUB, a), cw - 8.0 - cwd, "la", 7)   # 7 = 原来的下限
			var vf := UI.word_fit(font, UI.Loc.s(InitialStats.value_text(r)), vs, cw - 10.0)
			UI.text_at(self, vf[0], Vector2(cx, cy + (9 if ph else 12)), UI.Loc.s(InitialStats.value_text(r)), vf[1], UI.fa(UI.C_L_INK, a), "la", vf[1] >= 18)
		else:
			var lbl := UI.fit_line(font, InitialStats.label_text(r), 9, cw - UI.en_width(font, str(r.en), 8, 2.0) - 12.0, 7)
			var ew := UI.code(self, font, Vector2(cx, cy), str(r.en), 8, UI.fa(UI.C_L_SUB, a))
			UI.text_at(self, font, Vector2(cx + ew + 4, cy - 2), lbl[0], lbl[1], UI.fa(UI.C_L_SUB, a))
			var fl := UI.fit_line(font, InitialStats.value_text(r), vs, cw - 10.0, 10)
			UI.text_at(self, font, Vector2(cx, cy + 12), fl[0], fl[1], UI.fa(UI.C_L_INK, a), "la", fl[1] >= 18)
		if i % 2 == 1 or i == all.size() - 1:
			draw_line(Vector2(x0, cy + lh - 6.0), Vector2(box.end.x, cy + lh - 6.0), UI.fa(UI.C_L_INK, 0.18 * a), 1.0)
	y += ceili(all.size() / 2.0) * lh + 2.0
	a = _rowm(2 + ceili(all.size() / 2.0), am, odx, motion)
	var cx2 := x0
	for c in sh.tags:
		var cwid: float = font.get_string_size(str(c) if not UI.Loc.on() else UI.Loc.short(str(c)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if ph else 11).x + 22.0
		if cx2 + cwid - (0.0 if not UI.Loc.on() else 6.0) > box.end.x:
			cx2 = x0
			y += 24.0
		cx2 += UI.ctag(self, font, Vector2(cx2, y), str(c), 10 if ph else 11, false, a)
	y += 26.0
	var nf := UI.fit_line(font, str(sh.note), 10 if ph else 11, w, 8)
	UI.text_at(self, font, Vector2(x0, minf(y, box.end.y - 14.0)), nf[0], nf[1], UI.fa(UI.C_L_SUB, a))


## 技能页数据：[代码, 名称, 英文, 图标, SP, 标签, 手动, 说明]
func _skill_rows(cd: Dictionary) -> Array:
	var rows: Array = []
	if cd.has("attack"):
		var forms: Array = []   # 精英化后的普攻形态（data progression elite.attack，局内属性面板同源）
		for nd in cd.get("progression", []):
			if nd is Dictionary and nd.get("type", "") == "elite" and nd.get("attack", null) is Dictionary:
				forms.append("精英%s「%s」：%s" % [["", "一", "二"][clampi(int(nd.get("level", 1)), 0, 2)], str(nd.attack.get("name", "")), str(nd.attack.get("desc", ""))])
		rows.append(["ATTACK  //  普攻", str(cd.attack.get("name", "")), "", "", "", "普攻", false, str(cd.attack.get("desc", "")), "\n".join(forms)])
	var sks: Array = cd.get("skills", [])
	for si in sks.size():
		var sk: Dictionary = sks[si]
		var tag := "自动"
		if sk.get("mode", "auto") == "manual" and Bal.vi("ult/on", 1) <= 0:   # 终结技开着时手动技能按自动放
			tag = "手动 Q"
		elif sk.get("permanent", false):
			tag = "永久"
		rows.append(["SKILL %d  //  %s" % [si + 1, ["招募", "精英一", "精英二"][mini(si, 2)]], str(sk.get("name", "")), str(sk.get("en", "")), str(sk.get("icon", "")),
			str(int(sk.sp)) if sk.has("sp") else "", tag, sk.get("mode", "auto") == "manual", str(sk.get("desc", "")), _skill_meta(sk, si)])
	if cd.has("talent"):
		rows.append(["TALENT  //  精英一", str(cd.talent.get("name", "")), "", "", "", "天赋", false, str(cd.talent.get("desc", "")), "精英一解锁"])
	# 终结技 / 连携技（10-31 协调人：接在技能后面；本作新增招式，名称自拟，data/ult_text.json）；ult/on 关时不列
	var ut := Ult.text_table()
	var ue: Dictionary = ut.get("ops", {}).get(str(cd.get("id", "")), {})
	if not ue.is_empty() and Bal.vi("ult/on", 1) > 0:
		var tu := "_touch" if UI._touch_ui() else ""
		var ul: Dictionary = ue.get("ult", {})
		var lk: Dictionary = ue.get("link", {})
		var un := "ult_note_aim" if Bal.vi("ult/aim", 0) > 0 and ut.has("ult_note_aim") else "ult_note"
		# 外文（docs/276 §10）：说明和提示各自查表，再用本语言的句号拼（整串拼好再查是查不到的）；译文自己带的句号先去掉（§16.9）
		var L10 = UI.Loc
		var stop := "." if L10.en() or L10.ko() else "。"
		var dot := stop + "\n"
		var ds := func(t: String) -> String: return L10.s(t).trim_suffix("。").trim_suffix(".") if L10.on() else t
		rows.append(["ULTIMATE  //  终结技", str(ul.get("name", "")), str(ul.get("en", "")), "", "", "终结技", true,
			ds.call(str(ul.get("desc", ""))) + dot + PlayKeys.fill(L10.s(str(ut.get(un + tu, ut.get(un, "")))))])
		var l2: Dictionary = ue.get("link_v2", {})
		if Bal.vi("link/v2", 0) > 0 and not l2.is_empty():   # 指挥 v2（docs/209 §2）：技能连携，全自动、没有 E 键
			var lb := {}
			for k in ["link_irene_amp", "link_kaltsit_heal", "link_lumen_lamp", "link_skalter_atk"]:
				lb[k] = Bal.v("ult/" + k, {"link_irene_amp": 0.2, "link_kaltsit_heal": 0.03, "link_lumen_lamp": 10.0, "link_skalter_atk": 1.2}[k])
			rows.append(["LINK  //  连携", str(l2.get("name", "")), str(l2.get("en", "")), "", "", str(l2.get("kind", "连携")), false,
				Character.fill_line(ds.call(str(l2.get("desc", ""))), lb) + dot
					+ ds.call(str(ut.get("link_note_v2", ""))).replace("{gap}", Character.text_fmt(Bal.v("link/v2_gap", 60.0), 0)) + stop])
		else:
			rows.append(["LINK  //  连携技", str(lk.get("name", "")), str(lk.get("en", "")), "", "", "连携", false,
				(ds.call(str(lk.get("desc", ""))) + dot + ("Trigger: %s. %s" if L10.en() else "触发：%s。%s") % [ds.call(str(lk.get("trigger", ""))), L10.s(str(ut.get("link_note" + tu, "")))])])
		if Bond.ui_on():   # 羁绊连携（docs/217）：连携栏下列出这名干员的全部羁绊
			for br in Bond.gallery_rows(str(cd.get("id", ""))):
				rows.append(["BOND  //  羁绊 · %s" % br[1], br[0], "", "", "", "羁绊", false, br[2]])
	for r in rows:
		if r.size() < 9:
			r.append("")
	return rows


## 技能行展开后的数值行：解锁阶段 · 所需技力 · 持续时间 · 释放方式（只用数据里有的字段，不另写）
func _skill_meta(sk: Dictionary, si: int) -> String:
	var parts: Array = ["%s解锁" % ["招募", "精英一", "精英二"][mini(si, 2)]]
	if sk.has("sp"):
		parts.append("所需技力 %d" % int(sk.sp))
	if float(sk.get("dur", 0.0)) > 0.0:
		parts.append("持续 %s 秒" % Character.text_fmt(float(sk.dur), 1))
	if sk.get("permanent", false):
		parts.append("永久生效")
	elif sk.get("mode", "auto") == "manual" and Bal.vi("ult/on", 1) <= 0:
		parts.append("手动释放")
	else:
		parts.append("技力回满自动释放")
	return " · ".join(parts)



func _c_skills(e: Dictionary, box: Rect2, ph: bool, am: float, odx: float, motion: bool) -> void:
	var cd: Dictionary = e.op
	var x0 := box.position.x
	var w := box.size.x
	var y := box.position.y
	# 大数字：初始生命 / 攻击 / 间隔 / 范围（数字跳动；间隔从 2× 降到终值）
	var a := _rowm(0, am, odx, motion)
	var sh: Dictionary = _sheet(e)
	var cnt := _count() if motion else 1.0
	var defs := [["hp", "生命", "HP"], ["atk", "Mon3tr" if b_mon3tr(sh) else "攻击", "ATK"], ["cd", "间隔", "INT"], ["reach", "范围", "RNG"]]
	var cw := w / 4.0
	var rows := _skill_rows(cd)
	# 手机点开一行时收起这排数字，让出高度给说明（7 行时只剩一行说明，10-31 加终结技 / 连携技后）
	if ph and row_sel >= 0 and row_sel < rows.size():
		defs = []
	for j in defs.size():
		var raw: String = str(InitialStats.row(sh, defs[j][0]).text).split(" ")[0]
		var v := raw.to_float()
		var shown: String
		if defs[j][0] == "cd":
			shown = "%.2f" % (v * (2.0 - cnt))
		elif "." in raw:
			shown = "%.1f" % (v * cnt)
		else:
			shown = "%d" % int(round(v * cnt))
		UI.stat_big(self, font, Vector2(x0 + j * cw, y), defs[j][1], defs[j][2], shown, 16 if ph else 20, UI.C_L_INK, UI.C_L_SUB, a, cw - 3.0)
	if not defs.is_empty():
		y += 38.0 if ph else 46.0
	# 桌面行多（加了终结技 / 连携技）时标题区压紧：不写英文名，说明多出一到两行
	var tight: bool = not ph and rows.size() > 5
	var hh := 28.0 if ph else (34.0 if tight else 46.0)
	var gap := 4.0 if ph else 6.0
	var big3: Array = []   # 终结技 / 连携两行放不下时也保证 3 行说明（docs/213 P6）
	for ri in rows.size():
		if str(rows[ri][0]).begins_with("ULTIMATE") or str(rows[ri][0]).begins_with("LINK"):
			big3.append(ri)
	var head := func(i: int, full: Rect2, a2: float) -> void: _sk_head(rows[i], full, ph, tight, a2)
	_exp_list(rows.map(func(r): return [r[7], r[8]]), rows.map(func(r): return bool(r[6])), Rect2(x0, y, w, box.end.y - y), hh, gap, ph, big3, am, odx, motion, 1, head)


# ---------------------------------------------------------------- 可展开列表（技能页 / 成长页共用，11-07 用户「点击可以看到完整的文字描述」「成长那里也同理」）
## 点一行（键盘 / 手柄 ↑↓）在这一行下方展开全文 + 数值 / 精英化差别 / 分支，同时只展开一行；
## 没展开时各行按 _row_heights 铺满面板，放不下时每行留标题 + 一行说明、整列滚动；展开后放不下也整列按像素滚动（docs/290：滚轮 / 手机拖动，不截断）。
## 动效「卷宗抽屉」：行高 160 ms 抽开（out_cubic）、标题下一道黄线从左划开、正文逐行 20 ms 错开浮现；收起 120 ms（docs/62：图鉴其余处没有用过）
## items = [[说明, 附加数值行], …]；hl = 各行是否高亮（终结技 / 精英化）；head = 画标题的回调 (行号, 整行矩形, 透明度)
func _exp_list(items: Array, hl: Array, area: Rect2, hh: float, gap: float, ph: bool, big3: Array, am: float, odx: float, motion: bool, row0: int, head: Callable) -> void:
	var x0 := area.position.x
	var y := area.position.y
	var w := area.size.x
	var dw := w - (16.0 if ph else 24.0)
	var avail := area.size.y
	sk_list_r = Rect2(x0, y, w + 8.0, avail)
	var n := items.size()
	var cur := row_sel if row_sel < n else -1
	var e_t := 1.0 if _still() else UI.ease_out(clampf((_now() - row_t0) / (0.16 if cur >= 0 else 0.12), 0.0, 1.0))
	var h_to := _exp_heights(items, cur, avail, hh, gap, dw, ph, big3)
	var hs: Array = h_to
	if e_t < 1.0:
		var h_from := _exp_heights(items, row_from if row_from < n else -1, avail, hh, gap, dw, ph, big3)
		hs = []
		for i in n:
			hs.append(lerpf(h_from[i], h_to[i], e_t))
	var tot_to := -gap
	var top_to: Array = []
	for h in h_to:
		top_to.append(tot_to + gap)
		tot_to += h + gap
	sk_scroll_max = maxf(0.0, tot_to - avail)
	if sk_follow and cur >= 0:   # 刚展开：把这一行滚进视野（行太高时让行首贴顶）
		var t0r: float = top_to[cur]
		var b0r: float = t0r + h_to[cur]
		if t0r < sk_scroll:
			sk_scroll = t0r
		elif b0r > sk_scroll + avail:
			sk_scroll = minf(t0r, b0r - avail)
	sk_follow = false
	sk_scroll = clampf(sk_scroll, 0.0, sk_scroll_max)
	var list_r := Rect2(x0 - 1.0, y - 1.0, w + 2.0, avail + 2.0)
	var yy := y - sk_scroll
	var a := 1.0
	for i in n:
		a = _rowm(i + row0, am, odx, motion)
		var full := Rect2(x0, yy, w, hs[i])
		yy += hs[i] + gap
		var rr := full.intersection(list_r)
		if rr.size.y < 3.0:
			continue
		var opened: bool = i == cur
		var head_in: bool = full.position.y >= list_r.position.y and full.position.y + hh <= list_r.end.y
		if not opened and not head_in and e_t >= 1.0:
			continue   # 收着的行滚到一半：整行不画（只剩空框不好看），展开行才按行裁
		UI.cpanel(self, rr, bool(hl[i]) or opened, a)
		hits.append([rr, "row", i])   # 点一行展开 / 再点收起（桌面 + 手机）
		_sk_chevron(rr, opened, a)
		if head_in:
			head.call(i, full, a)
		if opened:
			_sk_detail(items[i], full, list_r, hh, ph, a)
		elif e_t >= 1.0 and rr.size.y >= full.size.y - 0.5:
			_row_desc(str(items[i][0]), full, hh, ph, a)
	if sk_scroll_max > 0.0:   # 2 像素细滚动条（暗轨 + 墨色滑块，docs/290）
		var a2 := _rowm(0, am, odx, motion)
		var track := Rect2(x0 + w + 4.0, y, 2.0, avail)
		draw_rect(track, UI.fa(UI.C_L_INK, 0.15 * a2))
		var th: float = track.size.y * track.size.y / (track.size.y + sk_scroll_max)
		draw_rect(Rect2(track.position.x - 1.0, y + (track.size.y - th) * sk_scroll / sk_scroll_max, 4.0, th), UI.fa(UI.C_L_INK, 0.6 * a2))


## 技能行标题：图标 / 编号块、英文小标签、名字、SP、标签片、终结技键牌
func _sk_head(r: Array, rr: Rect2, ph: bool, tight: bool, a: float) -> void:
	var x0 := rr.position.x
	var y := rr.position.y
	var isz := 24.0 if ph or tight else 32.0
	var ib := Rect2(x0 + (6 if ph else 8), y + (3 if ph else (5 if tight else 7)), isz, isz)
	draw_rect(ib, UI.fa(UI.C_L_INK, a))
	var itx: Texture2D = A.tex(r[3]) if r[3] != "" else null
	if itx != null:
		draw_texture_rect(itx, ib.grow(-2.0), false, Color(1, 1, 1, a))
	else:
		UI.text_at(self, font, ib.get_center() + Vector2(0, 1), r[0].left(1), 13 if ph else 15, UI.fa(UI.C_L_INV, a), "mm", true)
	var tx0 := ib.end.x + 8.0
	var right := rr.end.x - 8.0
	if r[4] != "":
		var o := UI.Loc.on()   # 外文：SP 往左让开右下角的小三角，手机上数字和 SP 都往上提，不压行框和黄线（docs/276 §16.7）
		var spw := UI.text_at(self, font, Vector2(right, y + ((-2 if o else 2) if ph else (2 if tight else 4))), r[4], 16 if ph or tight else 20, UI.fa(UI.C_L_INK, a), "ra", true)
		UI.code(self, font, Vector2(right - (9.0 if o else 0.0), y + ((15 if o else 20) if ph else (21 if tight else 29))), "SP", 7, UI.fa(UI.C_L_SUB, a), "ra")
		right -= maxf(spw, 14.0) + 8.0
	var tgw := font.get_string_size(r[5] if not UI.Loc.on() else UI.Loc.s(str(r[5])), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + (14.0 if UI.Loc.on() and ph else 22.0)   # 外文在手机上收标签的留白，让给左边的名字
	var tg := Rect2(right - tgw, y + (5 if ph else 8), tgw, 18)
	UI.para(self, tg, 6, UI.fa(UI.C_ACC, a) if r[6] else Color(0, 0, 0, 0), Color(0, 0, 0, 0) if r[6] else UI.fa(UI.C_L_INK, a))
	UI.text_at(self, font, tg.get_center() + Vector2(0, 1), r[5], 10, UI.fa(UI.C_HZ if r[6] else UI.C_L_INK, a), "mm")
	if not ph:
		UI.code(self, font, Vector2(tx0, y + 5), r[0], 7, UI.fa(UI.C_L_SUB, a))
	var kcw := 0.0   # 终结技键画成按键牌放在标签左边（docs/213 P6：原来写进标签「终结技 Q」）；触屏不画
	if str(r[0]).begins_with("ULTIMATE") and not UI._touch_ui():
		var uk: String = PlayKeys.cur("ult")   # 按当前绑定（11-17 体检：改键后这里仍写死 Q）
		kcw = UI.cond(font).get_string_size(uk, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0
		UI.keycap(self, font, Vector2(tg.position.x - kcw, tg.position.y + 1.0), uk, UI.fa(UI.C_L_INK, a), 10)
	var nf := UI.fit_line(font, r[1], 12 if ph else 14, tg.position.x - tx0 - 6.0 - kcw, 9)
	if UI.Loc.on():
		_head_name(str(r[1]), tx0, y, 8.0 if ph else (12.0 if tight else 15.0), 12 if ph else 14, tg.position.x - tx0 - (2.0 if ph else 6.0) - kcw, 24.0, ph, UI.fa(UI.C_L_INK, a))   # 24 = 黄线以上的高
	else:
		UI.text_at(self, font, Vector2(tx0, y + (8 if ph else (12 if tight else 15))), nf[0], nf[1], UI.fa(UI.C_L_INK, a))   # 紧凑行（>5 行）上提 3：展开时名字底不压黄线（11-08）
	if not ph and not tight and r[2] != "":
		UI.code(self, font, Vector2(tx0 + 1, y + 33), r[2], 7, UI.fa(UI.C_L_SUB, a))


## 行右下角的小三角：收着朝下（可展开）、展开朝上
func _sk_chevron(rr: Rect2, opened: bool, a: float) -> void:
	if rr.size.y < 16.0:
		return
	var c := Vector2(rr.end.x - 9.0, rr.end.y - 6.0)
	var k := 4.0
	if opened and UI.Loc.on():   # 外文说明长，展开后滚着看时末行会排到三角底下：三角收进右边的空白（docs/276 §16.7）
		k = 2.8 if phone() else 4.0
		c.x = rr.end.x - (4.5 if phone() else 6.5)
	var pts := PackedVector2Array([c + Vector2(-k, 2), c + Vector2(k, 2), c + Vector2(0, -2)]) if opened else PackedVector2Array([c + Vector2(-4, -2), c + Vector2(4, -2), c + Vector2(0, 2)])
	draw_colored_polygon(pts, UI.fa(UI.C_L_INK if opened else UI.C_L_SUB, a))


## 展开行：全文说明 + 附加数值行；按行画，只画落在列表区里的行（滚动时整行出入），逐行错开浮现
func _sk_detail(it: Array, full: Rect2, list_r: Rect2, hh: float, ph: bool, a: float) -> void:
	var x := full.position.x + (8.0 if ph else 12.0)
	var dw := full.size.x - (16.0 if ph else 24.0)
	var ly := full.position.y + hh
	var wipe := 1.0 if _still() else UI.ease_out(clampf((_now() - row_t0) / 0.16, 0.0, 1.0))
	var sy := ly - (3.0 if ph else 1.0)   # 桌面黄线下移 2（11-08：原来压在名字底上）
	if sy >= list_r.position.y and sy <= list_r.end.y:
		draw_line(Vector2(full.position.x + 6.0, sy), Vector2(full.position.x + 6.0 + (full.size.x - 12.0) * wipe, sy), UI.fa(UI.C_ACC, a), 2.0)
	var k := 0
	for part in _sk_parts(it, dw, ph):
		var f: Dictionary = part[0]
		var asc := font.get_ascent(f.size)
		for ln in f.lines:
			if ly >= list_r.position.y and ly + f.lh <= list_r.end.y + 0.5 and ly + f.lh <= full.end.y + 0.5:
				var la: float = a * (1.0 if _still() else clampf((_now() - row_t0 - 0.06 - 0.02 * k) / 0.08, 0.0, 1.0))
				draw_string(font, Vector2(x, ly + asc), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, f.size, UI.fa(part[1], la))
			ly += f.lh
			k += 1
		ly += part[2]


## 展开内容分段：[排好的文字, 颜色, 段后空]；说明用墨色、附加数值行用次要色
func _sk_parts(it: Array, dw: float, ph: bool) -> Array:
	var out: Array = [[UI.fit(font, str(it[0]), dw, 99999.0, [11] if ph else [12]), UI.C_L_INK, 4.0]]
	if str(it[1]) != "":
		out.append([UI.fit(font, str(it[1]), dw, 99999.0, [10] if ph else [11]), UI.C_L_SUB, 0.0])
	return out


## 各行目标高度：没有展开时沿用 _row_heights（铺满面板；放不下时每行留标题 + 一行、整列滚动）；
## 展开一行时其余只留标题，这一行 = 标题 + 全文 + 附加行
func _exp_heights(items: Array, cur: int, avail: float, hh: float, gap: float, dw: float, ph: bool, big3: Array) -> Array:
	if cur < 0:
		var keep := row_sel
		row_sel = -1
		var hs := _row_heights(items.map(func(it): return str(it[0])), avail, hh, gap, dw, ph, big3, true)
		row_sel = keep
		return hs
	var out: Array = []
	for i in items.size():
		if i != cur:
			out.append(hh)
			continue
		var h := hh + 8.0
		for part in _sk_parts(items[i], dw, ph):
			h += float(part[0].h) + float(part[2])
		out.append(h)
	return out


## 成长页：progression 节点按出现顺序竖排（成长节点用 growth_* 图标，精英化用本人二 / 三技能图标 + 黄底）；局内升级时成长卡按此顺序出现。
## 每行点开看全文（同技能页 _exp_list），分支节点附上另一条分支 / 后续路线的说明
func _c_growth(e: Dictionary, box: Rect2, ph: bool, am: float, odx: float, motion: bool) -> void:
	var cd: Dictionary = e.op
	var nodes: Array = cd.get("progression", [])
	var sks: Array = cd.get("skills", [])
	var x0 := box.position.x
	var lx := x0 + (0.0 if ph else 8.0)
	var cx0 := lx + (0.0 if ph else 18.0)
	var w := box.end.x - cx0
	var y := box.position.y
	var hh := 28.0 if ph else 40.0
	var gap := 4.0 if ph else 8.0
	var bottom := box.end.y - (0.0 if ph else 18.0)
	var ftxt := "成长卡按此顺序出现；成长节点各带攻击 +%d%%，精英化强化普攻" % int(round(Character.NODE_ATK * 100.0))
	var ff := {}
	if UI.Loc.on() and not ph:   # 外文页脚长：折两行，列表跟着短一行
		ff = UI.rows_any(font, ftxt, 10, box.end.x - x0, 2, 9)
		bottom -= (ff.lines.size() - 1) * 13.0
	var items: Array = []
	var hl: Array = []
	var icons: Array = []
	for nd0 in nodes:
		var nd: Dictionary = nd0 if nd0 is Dictionary else {}
		var el: bool = nd.get("type", "") == "elite"
		items.append([str(nd.get("desc", "")), _growth_meta(nd, nodes)])
		hl.append(el)
		var icon: String = str(nd.get("icon", ""))
		if el:
			var si: int = 1 if int(nd.get("level", 1)) == 1 else 2
			if icon == "" and si < sks.size():
				icon = str(sks[si].get("icon", ""))
		if icon == "" or A.tex(icon) == null:
			icon = "growth_hp"
		icons.append(icon)
	if not ph and nodes.size() > 1:   # 左侧时间线：贯穿整列（滚动时也在）
		var a0 := _rowm(0, am, odx, motion)
		draw_line(Vector2(lx, y + 4.0), Vector2(lx, bottom - 4.0), UI.fa(UI.C_L_INK, a0), 2.0)
	var head := func(i: int, rr: Rect2, a: float) -> void:
		var nd: Dictionary = nodes[i] if nodes[i] is Dictionary else {}
		var el: bool = hl[i]
		var yy := rr.position.y
		if not ph:
			var mk := Rect2(lx - 7, yy + 11, 14, 14)
			draw_rect(mk, UI.fa(UI.C_ACC if el else UI.C_L_INK, a))
			draw_rect(mk, UI.fa(UI.C_L_INK, a), false, 2.0)
		var isz := 24.0 if ph else 32.0
		var ib := Rect2(rr.position.x + (6 if ph else 8), yy + (3 if ph else 4), isz, isz)
		draw_rect(ib, UI.fa(UI.C_L_INK, a))
		var itx: Texture2D = A.tex(icons[i])
		if itx != null:
			draw_texture_rect(itx, ib.grow(-2.0), false, Color(1, 1, 1, a))
		var tx0 := ib.end.x + 8.0
		var lbl := ("精英化" if el else "成长")
		var lr: float = 17.0 if ph and UI.Loc.on() else 8.0   # 手机行矮，右下角的小三角压着「成长」的尾字：外文往左让开（docs/276 §16.7）
		var lw := UI.text_at(self, font, Vector2(rr.end.x - lr, yy + (9 if ph else 12)), lbl, 10, UI.fa(UI.C_L_SUB, a), "ra")
		if not ph:
			UI.code(self, font, Vector2(tx0, yy + 3), "NODE %02d" % (i + 1), 7, UI.fa(UI.C_L_SUB, a))
		var nf := UI.fit_line(font, str(nd.get("name", "")), 12 if ph else 13, rr.end.x - 16.0 - lw - tx0, 9)
		if UI.Loc.on():
			_head_name(str(nd.get("name", "")), tx0, yy, 8.0 if ph else 14.0, 12 if ph else 13, rr.end.x - 8.0 - lr - lw - tx0, 24.0, ph, UI.fa(UI.C_L_INK, a))
			return
		UI.text_at(self, font, Vector2(tx0, yy + (8 if ph else 14)), nf[0], nf[1], UI.fa(UI.C_L_INK, a))
	_exp_list(items, hl, Rect2(cx0, y, w, bottom - y), hh, gap, ph, [], am, odx, motion, 0, head)
	if not ph:
		var a2 := _rowm(nodes.size(), am, odx, motion)
		if not ff.is_empty():
			for li in ff.lines.size():
				UI.text_at(self, ff.font, Vector2(x0, box.end.y - 12.0 - (ff.lines.size() - 1 - li) * 13.0), ff.lines[li], ff.size, UI.fa(UI.C_L_SUB, a2))
			return
		var foot := UI.fit_line(font, ftxt, 10, box.end.x - x0, 8)
		UI.text_at(self, font, Vector2(x0, box.end.y - 12), foot[0], foot[1], UI.fa(UI.C_L_SUB, a2))


## 成长节点展开后的附加行：分支节点列出另一条分支（branch），后续节点列出按前一分支变成的版本（routes）；文字都取局内同一套（data progression）
func _growth_meta(nd: Dictionary, nodes: Array) -> String:
	var lines: Array = []
	var br = nd.get("branch", null)
	if br is Dictionary:
		for k in br:
			var b: Dictionary = br[k] if br[k] is Dictionary else {}
			if str(b.get("name", "")) != str(nd.get("name", "")):
				lines.append("另一条分支「%s」：%s" % [str(b.get("name", "")), str(b.get("desc", ""))])
	var rt = nd.get("routes", null)
	if rt is Dictionary:
		for k in rt:
			var r: Dictionary = rt[k] if rt[k] is Dictionary else {}
			var from_name := str(k)
			for n0 in nodes:
				if n0 is Dictionary and n0.get("branch", null) is Dictionary and n0.branch.has(k):
					from_name = str(n0.branch[k].get("name", k))
			lines.append("选了「%s」后：「%s」%s" % [from_name, str(r.get("name", "")), str(r.get("desc", ""))])
	return "\n".join(lines)


## 各行高度：桌面每行 = 标题 + 说明（字号 12 → 10，仍放不下就平分剩余高度并截断）；
## 手机 = 未展开时每行标题 + 一行说明，点开一行后其余只留标题、这一行拿剩下的高度
func _row_heights(descs: Array, avail: float, hh: float, gap: float, dw: float, ph: bool, big3: Array = [], overflow := false) -> Array:
	var n := descs.size()
	var out: Array = []
	if n == 0:
		return out
	var room := avail - gap * (n - 1)
	if ph:
		if row_sel < 0 or row_sel >= n:
			var h := minf(46.0, room / n)
			if overflow:
				h = maxf(h, 44.0)   # 可滚动列表（_exp_list）：每行至少留标题 + 一行说明，放不下就滚（docs/290）
			for i in n:
				out.append(h)
			return out
		var small := 28.0
		for i in n:
			out.append(small if i != row_sel else maxf(small, room - small * (n - 1)))
		return out
	for fs in [12, 11, 10]:
		var tot := 0.0
		var hs: Array = []
		for d in descs:
			var h2: float = hh + (UI.fit(font, d, dw, 9999.0, [fs]).h if d != "" else 0.0) + 8.0
			hs.append(h2)
			tot += h2
		if tot <= room:
			return hs
	# 放不下（10-31 加了终结技 / 连携技两行）：每行先保证标题 + 一行说明，剩下的按各行还差多少分；
	# 点开的一行（row_sel，桌面也能点）先拿满它要的高度，其余只留标题 + 一行
	var need: Array = []
	var mins: Array = []
	var tmin := 0.0
	for d in descs:
		var nd: float = hh + (UI.fit(font, d, dw, 9999.0, [10]).h if d != "" else 0.0) + 8.0
		# 每行保底：标题 + 一行说明（三技能 / 终结技两行）；英文版行数约是中文 1.6–2 倍（docs/276 §9），保底多给一行
		var mn: float = minf(nd, hh + ((58.0 if big3.has(mins.size()) else 36.0) if UI.Loc.en() else (44.0 if big3.has(mins.size()) else 22.0)))
		need.append(nd)
		mins.append(mn)
		tmin += mn
	if tmin > room:
		if overflow:
			return mins   # 可滚动列表：每行标题 + 一行（终结技 / 连携两行）说明，整列滚动，不再平分到看不见说明
		for i in n:
			out.append(room / n)
		return out
	var extra := room - tmin
	if row_sel >= 0 and row_sel < n:
		var give: float = minf(extra, need[row_sel] - mins[row_sel])
		for i in n:
			out.append(mins[i] + (give if i == row_sel else 0.0))
		return out
	var want := 0.0
	for i in n:
		want += need[i] - mins[i]
	for i in n:
		out.append(mins[i] + (extra * (need[i] - mins[i]) / want if want > 0.0 else 0.0))
	return out


## 行内说明：桌面在标题下按剩余高度排（12 → 10，截断加「…」）；手机未展开时一行、展开时整段
func _row_desc(d: String, rr: Rect2, hh: float, ph: bool, a: float) -> void:
	if d == "":
		return
	var x := rr.position.x + (8.0 if ph else 12.0)
	var w := rr.size.x - (16.0 if ph else 24.0)
	var top := rr.position.y + hh
	var room := rr.end.y - top - 4.0
	if room < (6.0 if ph else 10.0):
		return
	if ph and room < 24.0:
		if room < 8.0:
			return
		if UI.Loc.on():
			w -= 8.0   # 行尾的「…」不碰右下角的小三角
		var fl := UI.fit_line(font, d.replace("\n", " "), 10, w, 10)
		UI.text_at(self, font, Vector2(x, top - 2), fl[0], fl[1], UI.fa(UI.C_L_SUB, a))
		return
	var f := UI.fit(font, d, w, room, [12, 11, 10] if not ph else [11, 10])
	UI.draw_fit(self, font, Vector2(x, top - 2), f, UI.fa(UI.C_L_SUB if ph else UI.C_L_INK, a))


## 手机：名字右边的小标。外文藏品名长，会和「藏品 · 稀有度」叠在一起：放不下就只写稀有度，再放不下就不写（下面一行有等级）；中文照旧
func _side_tag(tag: String, room: float) -> String:
	if not UI.Loc.on() or not tag.begins_with("藏品 · "):
		return tag
	for t2 in [tag, tag.trim_prefix("藏品 · ")]:
		if font.get_string_size(UI.Loc.s(t2), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= room:
			return t2
	return ""


## 非干员（和博士 / 未解锁）的数据面板：类别代码 + 标签行 + 大数字属性 + 标签片 + 说明
func _draw_data(e: Dictionary, ph: bool, px: Vector2, oa: float, odx: float) -> void:
	var locked: bool = e.get("locked", false)
	var a := oa
	if tab == 0 and not locked:
		a = _rowm(0, oa, odx, true)
	var x0 := px.x
	var w := px.y - px.x
	var y := 14.0 if ph else 72.0
	var fs: String = "LOCKED" if locked else "DATA"
	UI.code(self, font, Vector2(x0, y), fs if ph and _ir > 0.0 else "%s FILE  //  %s" % [str(TABS[tab].en), fs], 7 if ph else 8, UI.fa(UI.C_L_SUB, a))   # 同 OPERATOR FILE：「返回」为胶囊左挪时只留短名
	y += 20.0 if ph else 16.0
	var tag: String = str(e.get("tag", ""))
	if UI.Loc.on():   # 外文名字长：折两行写全，右边的小标放得下才写（docs/276 §16.7）
		var hf := UI.rows_any(font, ("???" if locked else str(e.name)) if ph else tag, 15 if ph else 17, w, 2, 10)
		for li in hf.lines.size():
			UI.text_at(self, hf.font, Vector2(x0, y + li * (hf.size + 3.0)), hf.lines[li], hf.size, UI.fa(UI.C_L_INK, a), "la", true)
		if ph and not locked and hf.lines.size() == 1:
			var st := _side_tag(tag, w - hf.w - 10.0)
			if font.get_string_size(UI.Loc.s(st), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= w - hf.w - 10.0:
				UI.text_at(self, font, Vector2(px.y, y + 4), st, 10, UI.fa(UI.C_L_SUB, a), "ra")
		y += (hf.lines.size() - 1) * (hf.size + 3.0)
	var nw := 0.0 if UI.Loc.on() else UI.text_at(self, font, Vector2(x0, y), ("???" if locked else str(e.name)) if ph else tag, 15 if ph else 17, UI.fa(UI.C_L_INK, a), "la", true)
	if ph and not locked and not UI.Loc.on():
		UI.text_at(self, font, Vector2(px.y, y + 4), _side_tag(tag, w - nw - 10.0), 10, UI.fa(UI.C_L_SUB, a), "ra")
	y += 26.0 if ph else 30.0
	draw_line(Vector2(x0, y), Vector2(px.y, y), UI.fa(UI.C_L_INK, a), 2.0)
	y += 10.0
	if locked:
		var lf := UI.fit(font, str(e.get("locked_text", "")), w, (352.0 if ph else 680.0) - y, [13, 12, 11])
		UI.draw_fit(self, font, Vector2(x0, y), lf, UI.fa(UI.C_L_INK, a))
		ev_list_r = Rect2()
		return
	if tab == TAB_EVENT:
		_ev_detail(e, ph, x0, w, y, a)
		return
	# 属性：短值两列大数字；长值（流派、效果分类…）占整行
	var cw := w / 2.0
	var col := 0
	for s in e.get("stats", []):
		var lbl := str(s[0])
		var val := str(s[1])
		var en_s: String = STAT_EN.get(lbl, "DATA")
		var vs := 15 if ph else 18
		var long: bool = font.get_string_size(val if not UI.Loc.on() else UI.Loc.s(val), HORIZONTAL_ALIGNMENT_LEFT, -1, vs).x > cw - 8.0
		if long and col == 1:
			col = 0
			y += 36.0 if ph else 42.0
		if long:
			UI.code(self, font, Vector2(x0, y), en_s, 7, UI.fa(UI.C_L_SUB, a))
			UI.text_at(self, font, Vector2(x0 + UI.en_width(font, en_s, 7) + 4, y - 2), lbl, 9, UI.fa(UI.C_L_SUB, a))
			var ff := UI.fit(font, val, w, 34.0, [13, 12, 11])
			y += 12.0 + UI.draw_fit(self, font, Vector2(x0, y + 12), ff, UI.fa(UI.C_L_INK, a)) + 6.0
			continue
		UI.stat_big(self, font, Vector2(x0 + col * cw, y), lbl, en_s, val, vs, UI.C_L_INK, UI.C_L_SUB, a, cw - 3.0)
		col += 1
		if col == 2:
			col = 0
			y += 36.0 if ph else 42.0
	if col == 1:
		y += 36.0 if ph else 42.0
	var cx := x0
	var chips: Array = e.get("chips", [])
	if not chips.is_empty():
		for c in chips:
			var cwid: float = font.get_string_size(str(c), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0 if not UI.Loc.on() else font.get_string_size(UI.Loc.short(str(c)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10 if ph else 11).x + 16.0
			if cx + cwid > px.y:
				cx = x0
				y += 24.0
			cx += UI.ctag(self, font, Vector2(cx, y), str(c), 10 if ph else 11, false, a)
		y += 28.0
	draw_line(Vector2(x0, y), Vector2(px.y, y), UI.fa(UI.C_L_INK, 0.3 * a), 1.0)
	y += 8.0
	var szs: Array = [13, 12, 11, 10] if not ph else [11, 10, 9]
	if UI.Loc.on():
		var box := Rect2(x0, y, w, (352.0 if ph else 688.0) - y)
		var pf := UI.fit_para(font, str(e.get("desc", "")), w, box.size.y, szs)
		if not pf.whole:   # 最小字号也写不全：按 10 号写全，拖着看
			pf = UI.fit(font, str(e.get("desc", "")), w, 9999.0, [10])
			pf.font = font
		var asc: float = pf.font.get_ascent(pf.size)
		_scroll_rows("data|%d|%d|%d" % [tab, sel, form], Array(pf.lines).map(func(ln): return [pf.lh, func(ly): draw_string(pf.font, Vector2(x0, ly + asc), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, pf.size, UI.fa(UI.C_L_INK, a))]), box, a)
		return
	var f := UI.fit(font, str(e.get("desc", "")), w, (352.0 if ph else 688.0) - y, szs)
	UI.draw_fit(self, font, Vector2(x0, y), f, UI.fa(UI.C_L_INK, a))


func _draw_hint(ph: bool) -> void:
	if ph or Pad.touch_ui():
		return
	# 职业轨只在干员页（11-01 巡检二轮：敌人 / 道具等页也写着「最左再 ← 进职业轨」）
	var s := Pad.hint("Q / E 分类 · 方向键选择%s· Z / X 动作 · ENTER 页签 · ESC 返回" % ("（最左再 ← 进职业轨）" if tab == 0 else " "), "LB / RB 分类 · 十字键选择 · Ⓧ / Ⓨ 动作 · Ⓐ 页签 · Ⓑ 返回")
	if _skill_page():   # 技能 / 成长页：↑↓ 逐行展开说明（点行也可以）
		s = Pad.hint("Q / E 分类 · ←→ 选择 · ↑↓ 展开说明 · Z / X 动作 · ENTER 页签 · ESC 返回", "LB / RB 分类 · 十字键 ←→ 选择 · ↑↓ 展开说明 · Ⓐ 页签 · Ⓑ 返回")
	if UI.Loc.on():   # 外文长：换压缩字写全
		UI.at_w(self, font, Vector2(24, 694), s, 11, UI.C_D_SUB, 404.0)
		return
	var fl := UI.fit_line(font, s, 11, 404.0, 9)
	UI.text_at(self, font, Vector2(24, 694), fl[0], fl[1], UI.C_D_SUB)


# ---------------------------------------------------------------- 干员档案文字
## 档案页：介绍段落 + 【本作定位】；手机版式的名字块没有档案小表，性别 / 出身 / 种族 / 所属放在第一段
func _op_profile(cid: String, cd: Dictionary, with_fields := false) -> Array:
	var lr: Dictionary = lore.get(cid, {})
	var out: Array = []
	var pf: Dictionary = lr.get("profile", {})
	if with_fields:
		var fields: Array = []
		for k in ["性别", "出身地", "种族", "所属"]:
			if pf.has(k) and str(pf[k]) != "":
				fields.append("%s：%s" % [k, pf[k]])
		if not fields.is_empty():
			out.append("　".join(fields))
	if lr.has("lore"):
		out.append(str(lr.lore))
	var mech: String = cd.get("gallery", {}).get("desc", "")
	if mech != "":
		out.append("【本作定位】" + mech)
	return out


# ---------------------------------------------------------------- 事件页（docs/184 §11）
## 插画：桌面读 hi、网页读 web（同事件面板），第一次画到才读，关图鉴放掉
func _ev_tex(key: String) -> Texture2D:
	if ev_cg.has(key):
		return ev_cg[key]
	var p := "res://art/event_cg/%s/%s.webp" % ["web" if OS.has_feature("web") else "hi", key]
	if OS.has_feature("threads") and not OS.has_feature("web") and DisplayServer.get_name() != "headless" and ResourceLoader.exists(p):
		# 桌面交给后台线程，同时最多两张，读好了淡入（12-28：以前第一次进事件页一口气读 23 张，停 0.4 秒）
		if not ev_ask.has(key):
			if ev_ask.size() < 2 and ResourceLoader.load_threaded_request(p) == OK:
				ev_ask[key] = p
			return null
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
		ev_ask.erase(key)
		ev_cg[key] = ResourceLoader.load_threaded_get(p)
		ev_in[key] = t
		return ev_cg[key]
	var tx: Texture2D = load(p) if ResourceLoader.exists(p) else null
	ev_cg[key] = tx
	return tx


## 把插画按 cover 裁进 dst（偏上取景：插画主体在上方 60%）；未解锁压成剪影色
func _ev_blit(ci: CanvasItem, e: Dictionary, dst: Rect2, a: float, cover: bool) -> void:
	var ek := str(e.get("ev", {}).get("cg", e.get("id", "")))
	var tx := _ev_tex(ek)
	var locked: bool = e.get("locked", false)
	ci.draw_rect(dst, UI.fa(UI.C_D_BG, a))
	if tx == null:
		return
	var ts := Vector2(tx.get_width(), tx.get_height())
	var src := Rect2(Vector2.ZERO, ts)
	var out := dst
	if cover:
		var k: float = maxf(dst.size.x / ts.x, dst.size.y / ts.y)
		var sz := dst.size / k
		src = Rect2(Vector2((ts.x - sz.x) / 2.0, (ts.y - sz.y) * 0.3), sz)
	else:
		var k2: float = minf(dst.size.x / ts.x, dst.size.y / ts.y)
		out = Rect2((dst.get_center() - ts * k2 / 2.0).round(), (ts * k2).round())
	if ev_in.has(ek) and not UIMo.rm():
		a *= clampf((t - float(ev_in[ek])) / 0.15, 0.0, 1.0)
	var lk: Color = Color(0.13, 0.14, 0.17, a) if cover else Color(0.055, 0.06, 0.075, a)   # 未解锁：格子压暗、舞台再暗一档（只看得出轮廓，不剧透画面）
	ci.draw_texture_rect_region(tx, out, src, lk if locked else Color(1, 1, 1, a))


## 舞台：整张插画（contain）+ 底部细框；未解锁是压暗剪影
func _draw_ev_art(ci: CanvasItem, e: Dictionary, ph: bool) -> void:
	var sr := _stage()
	var lb := _pa(sel_t0, 0.0, UIMo.T2)
	var tk := sr.grow(-12.0)
	UI.code(ci, font, tk.position + Vector2(10, 8), "RECORD  //  NO.%02d" % (vlist.find(sel) + 1), 7 if ph else 8, UI.fa(UI.C_D_SUB, lb))
	var a := _pa(sel_t0, UIMo.T2, UIMo.T1)
	var box := sr.grow(-6.0)
	box.position.y += 16.0
	box.size.y -= 16.0
	_ev_blit(ci, e, box, a, false)


## 详情：遇到 / 选择次数，事件正文，选项列表（见过的写原文、选过的打勾并记次数，没见过的 ???）；列表放不下时可滚动
func _ev_detail(e: Dictionary, ph: bool, x0: float, w: float, y: float, a: float) -> void:
	var cw := w / 2.0
	var i := 0
	for s in e.get("stats", []):
		UI.stat_big(self, font, Vector2(x0 + i * cw, y), str(s[0]), STAT_EN.get(str(s[0]), "DATA"), str(s[1]), 15 if ph else 18, UI.C_L_INK, UI.C_L_SUB, a, cw - 3.0)
		i += 1
	y += 36.0 if ph else 42.0
	draw_line(Vector2(x0, y), Vector2(x0 + w, y), UI.fa(UI.C_L_INK, 0.3 * a), 1.0)
	y += 8.0
	var tf := UI.fit(font, str(e.get("desc", "")), w, 44.0 if ph else 72.0, [13, 12, 11] if not ph else [11, 10]) if not UI.Loc.on() else UI.fit(font, str(e.get("desc", "")), w, 112.0 if ph else 130.0, [13, 12, 11, 10] if not ph else [11, 10, 9, 8])   # 外文长：多给几行，下面的选项列表本来就能滚
	y += UI.draw_fit(self, font, Vector2(x0, y), tf, UI.fa(UI.C_L_INK, a)) + (8.0 if ph else 12.0)
	UI.code(self, font, Vector2(x0, y), "OPTIONS", 7 if ph else 8, UI.fa(UI.C_L_SUB, a))
	UI.text_at(self, font, Vector2(x0 + UI.en_width(font, "OPTIONS", 7 if ph else 8) + 6, y - 2), "选项", 9, UI.fa(UI.C_L_SUB, a))
	y += 14.0
	var bottom: float = 352.0 if ph else 688.0
	ev_list_r = Rect2(x0 - 6.0, y, w + 12.0, bottom - y)
	var rh: float = 40.0 if ph else 50.0
	var opts: Array = e.get("ev", {}).get("opts", [])
	if UI.Loc.on():
		_ev_opts_loc(opts, ph, x0, w, y, bottom, a)
		return
	ev_scroll_max = maxf(0.0, opts.size() * rh - (bottom - y))
	ev_scroll = clampf(ev_scroll, 0.0, ev_scroll_max)
	for k in opts.size():
		var o: Dictionary = opts[k]
		var ry: float = y + k * rh - ev_scroll
		if ry < y - 1.0 or ry + rh - 6.0 > bottom + 1.0:
			continue   # 只画完整落在列表区里的行（没有裁剪层，滚动时整行出入）
		var seen: bool = EventBook.opt_seen(str(o.key)) or Cfg.unlock_all
		var n: int = EventBook.pick_n(str(o.key))
		var bx := Rect2(x0, ry + 3.0, 14.0, 14.0)
		draw_rect(bx, UI.fa(UI.C_L_INK, a), false, 1.5)
		if n > 0:
			draw_rect(bx.grow(-1.0), UI.fa(UI.C_ACC, a))
			draw_polyline(PackedVector2Array([bx.position + Vector2(3, 7), bx.position + Vector2(6, 10), bx.position + Vector2(11, 3)]), UI.fa(UI.C_HZ, a), 2.0)
		var lw: float = w - 22.0 - (40.0 if n > 0 else 0.0)
		var fl := UI.fit_line(font, str(o.label) if seen else "???", 13 if ph else 14, lw, 9)
		UI.text_at(self, font, Vector2(x0 + 22.0, ry + 1.0), fl[0], fl[1], UI.fa(UI.C_L_INK if seen else UI.C_L_SUB, a), "la", seen)
		if n > 0:
			UI.text_at(self, font, Vector2(x0 + w, ry + 3.0), "×%d" % n, 11 if ph else 12, UI.fa(UI.C_L_INK, a), "ra")
		if seen:
			var dl := UI.fit_line(font, str(o.desc), 10 if ph else 11, w - 22.0, 8)
			UI.text_at(self, font, Vector2(x0 + 22.0, ry + (19.0 if ph else 22.0)), dl[0], dl[1], UI.fa(UI.C_L_SUB, a))
	if ev_scroll_max > 0.0:
		var track := Rect2(x0 + w + 4.0, y, 2.0, bottom - y)
		draw_rect(track, UI.fa(UI.C_L_INK, 0.15 * a))
		var th: float = track.size.y * track.size.y / (track.size.y + ev_scroll_max)
		draw_rect(Rect2(track.position.x - 1.0, y + (track.size.y - th) * ev_scroll / ev_scroll_max, 4.0, th), UI.fa(UI.C_L_INK, 0.6 * a))



## 外文的选项列表（docs/276 §16.7）：选项名、效果说明都折行写全，每条按行数定高，整列滚动
func _ev_opts_loc(opts: Array, ph: bool, x0: float, w: float, y: float, bottom: float, a: float) -> void:
	var its: Array = []
	var tot := 0.0
	for o in opts:
		var seen: bool = EventBook.opt_seen(str(o.key)) or Cfg.unlock_all
		var n: int = EventBook.pick_n(str(o.key))
		var nf := UI.rows_any(font, str(o.label) if seen else "???", 13 if ph else 14, w - 22.0 - (40.0 if n > 0 else 0.0), 2, 9)
		var df := UI.fit(font, str(o.desc), w - 22.0, 1e6, [10 if ph else 11]) if seen else {}
		var h: float = nf.lines.size() * (nf.size + 3.0) + (float(df.h) if not df.is_empty() else 0.0) + 10.0
		its.append([o, seen, n, nf, df, h])
		tot += h
	ev_scroll_max = maxf(0.0, tot - (bottom - y))
	ev_scroll = clampf(ev_scroll, 0.0, ev_scroll_max)
	var ry: float = y - ev_scroll
	for it in its:
		var y0 := ry
		ry += it[5]
		if y0 < y - 1.0 and y0 + it[5] - 6.0 <= y or y0 > bottom:
			continue
		var seen: bool = it[1]
		var n: int = it[2]
		var nf: Dictionary = it[3]
		if y0 >= y - 1.0 and y0 + 20.0 <= bottom:
			var bx := Rect2(x0, y0 + 3.0, 14.0, 14.0)
			draw_rect(bx, UI.fa(UI.C_L_INK, a), false, 1.5)
			if n > 0:
				draw_rect(bx.grow(-1.0), UI.fa(UI.C_ACC, a))
				draw_polyline(PackedVector2Array([bx.position + Vector2(3, 7), bx.position + Vector2(6, 10), bx.position + Vector2(11, 3)]), UI.fa(UI.C_HZ, a), 2.0)
				UI.text_at(self, font, Vector2(x0 + w, y0 + 3.0), "×%d" % n, 11 if ph else 12, UI.fa(UI.C_L_INK, a), "ra")
		var ly := y0 + 1.0
		for li in nf.lines.size():   # 只画完整落在列表区里的行（没有裁剪层，滚动时整行出入）
			if ly >= y - 1.0 and ly + nf.size + 3.0 <= bottom + 1.0:
				UI.text_at(self, nf.font, Vector2(x0 + 22.0, ly), nf.lines[li], nf.size, UI.fa(UI.C_L_INK if seen else UI.C_L_SUB, a), "la", seen)
			ly += nf.size + 3.0
		if not it[4].is_empty():
			ly += 1.0
			var asc := font.get_ascent(it[4].size)
			for ln in it[4].lines:
				if ly >= y - 1.0 and ly + it[4].lh <= bottom + 1.0:
					draw_string(font, Vector2(x0 + 22.0, ly + asc), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, it[4].size, UI.fa(UI.C_L_SUB, a))
				ly += it[4].lh
	if ev_scroll_max > 0.0:
		var track := Rect2(x0 + w + 4.0, y, 2.0, bottom - y)
		draw_rect(track, UI.fa(UI.C_L_INK, 0.15 * a))
		var th: float = track.size.y * track.size.y / (track.size.y + ev_scroll_max)
		draw_rect(Rect2(track.position.x - 1.0, y + (track.size.y - th) * ev_scroll / ev_scroll_max, 4.0, th), UI.fa(UI.C_L_INK, 0.6 * a))


# ---------------------------------------------------------------- 入场：「档案解密」（screens/prts_intro.gd，11-05 用户「参考莱茵生命风格的动效」，短版 0.8 秒）
## 罗德岛标志逐笔描出 → 两条对角线合拢到中心、停一下、收回 → 磨砂层由糊变清揭开图鉴。磨砂用一层拷屏模糊（ui_glass.gdshader：
## 半径与底色透明度随 intro.frost() 退到 0）；不能拷屏（手机网页 / 苹果 WebKit，Cfg.screen_copy_ok）时 prts_intro 自己平涂淡出。
## 点击 / 按键直接跳到图鉴并吞掉这次输入；减少动态 ≤ 0.12 秒淡出；截图 / 无头直接终态（--galleryintro 录像时才播）
const PrtsIntro = preload("res://scripts/screens/prts_intro.gd")
var intro = PrtsIntro.new()
var frost_bbc: BackBufferCopy = null
var frost_ci: ColorRect = null


func _logo_start() -> void:
	var test: bool = DisplayServer.get_name() == "headless" or (Array(Cfg.dev_args()).any(func(a): return str(a).begins_with("--galleryshot=")) and not Cfg.dev_args().has("--galleryintro"))
	var nc := 0
	for e in entries:
		if not e.get("locked", false):
			nc += 1
	intro.info = {"count": nc, "total": entries.size()}
	intro.slow = 1.5   # 用户 11-05「可以稍微慢一点」：0.8 → 1.2 秒
	intro.start("decrypt", test)
	if frost_ci == null and glass_mat != null and glass_fx:
		frost_bbc = BackBufferCopy.new()
		frost_bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		frost_ci = ColorRect.new()
		frost_ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frost_ci.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = glass_mat.shader
		frost_ci.material = m
		add_child(frost_bbc)
		add_child(frost_ci)
	_frost_tick()


## 磨砂层：只在揭开阶段显示，半径 14 → 0、底色 0.85 → 0
func _frost_tick() -> void:
	if frost_ci == null:
		return
	var f: float = intro.frost()
	frost_ci.visible = f >= 0.0
	frost_bbc.visible = f >= 0.0
	if f >= 0.0:
		frost_ci.material.set_shader_parameter("radius", 14.0 * f)
		frost_ci.material.set_shader_parameter("tint", Color(PrtsIntro.BG.r, PrtsIntro.BG.g, PrtsIntro.BG.b, 0.85 * f))


var _intro_rec := false   # --galleryintro 录像：开图鉴 1.5 秒（等启动卡顿过去）后重播一次入场


func _intro_rec_tick() -> void:
	if not _intro_rec and Cfg.dev_args().has("--galleryintro") and _now() > 1.5:
		_intro_rec = true
		_logo_start()
	_frost_tick()


func logo_active() -> bool:
	return intro.active()


func _logo_skip() -> void:
	intro.skip()
	_frost_tick()


func _draw_logo_intro() -> void:
	if not intro.active():
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	intro.host_frost = frost_ci != null
	intro.draw(self, size, font)

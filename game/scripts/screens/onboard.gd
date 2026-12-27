extends RefCounted
## 新手引导（docs/219，11-01 用户改口径）：问一次 + 1–2 分钟演示局 + 正式局里第一次碰到时弹提示卡（带实时小演示）。取代首局聚光框引导。
## 1. 问一次：首局开场结束后（intro.end_opening）暂停局内弹问题框「玩过《吸血鬼幸存者》这类游戏吗？」玩过 / 没玩过 / 跳过引导，
##    结果存 Cfg.onboard（"" 未问 / new / vet / off），设置「操作 · 新手引导」可改。
## 2. 没玩过（new）：先走演示局（drill）——移动与自动攻击 → 捡经验升级三选一（身边放经验结晶）→ 招募一名队友（直接弹招募画面）
##    → 放一次终结技（直接充满）→「演示结束」，2.5 秒后重开进正式局（同一套开局配置）。演示局怪少（onboard/density）、敌伤低（onboard/enemy_dmg），
##    最晚 onboard/drill_max 秒强制结束；每张卡的「跳过演示」直接进正式局。
## 3. 正式局（两条线共用，11-07 用户 Toy 预览实测后改）：不再弹大卡片。演示局教过的（灯火 / 溟痕与引航灯标 / 精英 / 小队 / 指挥 / 终结技 / 连携 / 升级，
##    见 TAUGHT_BY）走完演示局就记成看过；没教过的（商人 / Boss / 最终 Boss / 鸭爵 / 节点卡 …）第一次碰到时在左上角弹一行小字（toast），
##    TOAST_SECS 秒后自己淡出，无演示框、无「跳过」、不拦输入。tour.gd 的到点小提示（精英 / Boss / 灯火 / 升级）也转到这里画，同一时刻只有一条。
##    演示局里、教程卡显示期间、模态框打开时都不弹。每样只出一次（Cfg.onboard_seen）。演示图鉴：暂停菜单「演示」，←/→ 翻全部卡。
## 4. 演示局结尾（11-07）：集火下令后等精英倒下（超时 / 被别的打死 / 刷不出都算），然后弹「演示结束」框（暂停，state INTRO），
##    点「开始作战」才进正式局，不自动倒计时；总上限、卡住兜底也都走这张框。
## 只在真人对局生效（机器人 / 自动测试 / 演练 / 练习 / 图鉴演示不进，同 seed 不变）。
## 强制（docs/219 §6，11-02 用户「第一把开局的指南设置成不能跳过」）：本机和云存档都没有完成记录（Cfg.onboard_done）时，两条线都走演示局
##   （没玩过 drill / 玩过 drill_vet：小队、连携、终结技、指挥圆盘），问题框不给「跳过引导」、Esc 不选、卡上没有「跳过」；
##   演示局最长 onboard/drill_max 秒。暂停菜单照常可用，中途退出不算完成，下次进来从头。走完记 onboard_done（随云存档同步），之后照常可跳过。
## 测试 / 录片：--onboard=new|vet|ask|view（自动测试局里也走引导，不读不写存档；ask = 先弹问题框，2.4 秒后自动选「没玩过」；
##   测试里演示局结束时直接退出，不重开；new / vet / ask 按第一次进游戏的强制版走，加 --onboardfree 走可跳过版；
##   强制版里机器人不会用圆盘、按 Q，到点由这里代按）、--onboarddemo=<卡 id>（进局即出该卡，常驻不收起）。文案在 data/onboard.json，演示画法在 screens/onboard_demos.gd。

const ThemePack = preload("res://scripts/core/theme_pack.gd")   # 主题数据路径门面（docs/359 §2）
const TT = preload("res://scripts/core/theme_text.gd")
const UI = preload("res://scripts/ui.gd")
const Game = preload("res://scripts/game.gd")
const Bal = preload("res://scripts/core/balance.gd")
const Demos = preload("res://scripts/screens/onboard_demos.gd")
const Character = preload("res://scripts/characters/character.gd")
const LinkV2 = preload("res://scripts/run/link_v2.gd")
const PlayKeys = preload("res://scripts/core/play_keys.gd")
const RunReload = preload("res://scripts/core/run_reload.gd")

## 指挥台开着时（v3）卡片 / 问题框按属性面板画（11-07 用户「开局指南卡要不要改成面板风格 要的」，docs/301）：
## 深底 + 白直角刻度、标题（Heavy）+ 灰英文小签 + 细分隔线与白短条、细线进度条、灰字小按钮；可操作的仍是青
const W3 := Color(0.925, 0.933, 0.941)
const G3 := Color(0.588, 0.612, 0.643)
const INFO_SECS := 9.0       # 看完自动收起的卡（hint 为空）停留秒数
const MOVE_NEED := 450.0     # 「移动」做完：累计移动像素
const XP_DIST := 170.0       # 演示局「经验与升级」：经验结晶放在队长身边多远（拾取半径之外，要走过去）
const END_AUTO := 2.4       # 测试 / 录片：「演示结束」框出现这么久后代按「开始作战」（真人局只认点击 / 确认键）
const TOAST_SECS := 6.0      # 正式局小字提示停留秒数
const LAMP_SET := 55.0       # 演示局「灯火」：先把灯火压到这么多（看得见降下来，再捡灯油补回去）
const LAMP_OIL := 15.0       # 演示局「灯火」：身边放的每份灯油
const LAMP_DIST := 180.0     # 灯油放在队长身边多远（拾取半径之外，要走过去）
const LAMP_WAIT := 16.0      # 等这么久还没捡到灯油就往下走
const FOCUS_SHOW := 1.5   # 集火下令后再停这么久就算做完（11-08 用户：下令即满足，不等精英倒下）
## 演示局步骤 → 它教过的正式局提示（步骤真出过才算；id 相同的如 lamp / ult / link 本来就共用「看过」记录）
const TAUGHT_BY := {"beacon": ["mire"], "focus": ["elite"], "recruit": ["squad"], "deploy": ["command"], "regroup": ["command"], "xp": ["levelup"], "move": []}
const ACT_SECS := 40.0       # 特有系统的动作卡（指挥 / 终结技）等这么久没做也收起，不挡后面的卡
const MIN_SHOW := 4.0        # 每张卡至少显示几秒（动作做得快也让人看完一句话；期间做完的动作照算）
const GAP := 1.6             # 两张卡之间至少隔几秒
const DRILL_MIN := 4.0       # 演示局里每张卡至少显示几秒（11-07 用户「新手指南太急」2.5 → 4.0）
const DRILL_GAP := 1.2       # 演示局里两张卡之间隔几秒（11-07 0.6 → 1.2）
const PACK_N := 10          # 演示局「部署」：从一侧涌来的怪
const PACK_D := 400.0        # 这群怪离队长多远出现（屏内靠边：看得见涌来、看得见队友过去挡）
const LINK_PACK := 8         # 演示局「连携」：在队长身边放几只怪
const LINK_NUDGE := 3.0      # 演示局「连携」：这么久队长还没放出技能就直接触发连携
const LINK_WAIT := 10.0      # 演示局「连携」：充满队长技力后等这么久还没连携（附近没敌人）就往下走
const BEACON_DIST := 240.0   # 演示局「引航灯标」：灯标放在队长身边多远（走几步就到，光圈半径 70）
const BEACON_WAIT := 24.0    # 等这么久还没点燃就由引导代点亮（演示一遍效果），不让人卡在这一步
const BEACON_MIRES := 3      # 灯标周围放几片溟痕（点燃后退散，看得见效果）
const FOCUS_DIST := 380.0    # 演示局「集火」：精英放在队长身边多远（圆盘选点范围内，屏内）
const FOCUS_WAIT := 24.0     # 等这么久还没下集火就由引导代下一次
const FOCUS_HP_K := 8.0      # 精英生命 ×：别被自动攻击提前打死
const DRILL_STUCK := 45.0    # 演示局到总上限后，当前卡最多再等几秒（灯标 / 集火各自 24 秒代做，留足余量）
const STEP_TRIES := 2        # 灯标 / 精英刷不出来或被打掉：最多重放几次，再不行就跳过这一步
const MATE_FALLBACK := ["saria", "exusiai", "texas", "silverash", "ptilopsis"]

var g: Game
var data: Dictionary = {}
var mode := ""               # 本局生效的线：new / vet / ""（不引导）
var dev := ""                # --onboard=…：测试用，不读不写存档
var demo_id := ""            # --onboarddemo=<id>
var seen_mem: Array = []     # 测试模式下的「已出过」（不进存档）
var drill := false           # 演示局进行中
var end_on := false          # 「演示结束」框（模态）
var end_t := 0.0
var end_auto := true         # 测试 / 录片（dev）里到点代按；单元测试关掉
var end_rect := Rect2()
var _shown: Array = []       # 本次演示局真出过的步骤（TAUGHT_BY）
var _focus_t := -1.0         # 集火下令时的 cur_t
var _oil_pos := Vector2.INF  # 演示局「灯火」：放灯油的位置（录片代走）
var lamp0 := 0.0
var toast_q: Array = []      # 小字提示队列：{id, title, text}
var toast: Dictionary = {}   # 正在显示的一条
var toast_t := 0.0
var toast_pin := false       # --onboardtoast=<id>：常驻不收起（截图）
var forced := false          # 第一次进游戏：引导不可跳过（docs/219 §6）
var _nudged := false
var demo_beacon = null        # 演示局「引航灯标」：放出来的那座灯标（字典，g.beacons 里同一个）
var beacon_tries := 0
var focus_tgt = null          # 演示局「集火」：放出来的精英
var focus_tries := 0
var _focus_given := false     # 玩家（或引导代做）已经下过集火
var _skip_beacon := false     # 「引航灯标」刷不出来：这一步直接跳过
var _skip_focus := false      # 「集火」刷不出精英 / 编队不能下令：这一步直接跳过
var pack_dir := Vector2.RIGHT   # 演示局「部署」：怪群从哪一侧来（世界方向）
var drill_t0 := -1.0         # 演示局开始的局内时刻（强制部分时长）
static var _reloaded := false   # --onboardreload：演示局结束后已重开过场景

var cur := ""                # 当前卡
var cur_t := 0.0             # 当前卡在 PLAY 状态下已显示的秒数
var out_id := ""             # 正在收起的卡（做完：打勾后滑出）
var out_t := -1.0
var gap_t := 0.0
var moved := 0.0
var _last_p := Vector2.INF
var ev := {}                 # 事件计数：oil / wheel
var ev0 := {}                # 当前卡开始时的事件计数
var recruit_t := -1.0        # 第一次编队 ≥ 2 人的局内时刻
var beacons0 := 0
var decl0 := 0           # 萨米「密文板」一步开始时已宣告的次数（docs/413 §4）
var lv0 := 1                 # 当前卡开始时的等级（「经验与升级」：升过一级才算）
var skip_rect := Rect2()
var now := 0.0               # 真实秒（演示动画用）

var ask_on := false
var ask_stage := 0          # 0 = 玩过吗；1 = 摇杆方式（只在触屏设备首次进游戏时多问这一问）
var _ask_pending := ""      # 第一问选了什么，第二问答完再 _setup
var ask_sel := 1
var ask_t := 0.0
var ask_rects: Array = []
var _ask_shot_stage := -1

var view_on := false
var view_i := 0
var view_t := 0.0
var view_back := 0
var view_rects := {}


func _init(game: Game) -> void:
	g = game
	data = ThemePack.load_merged("onboard")   # 通用卡片 + 本主题的卡片与演示局 / 提示顺序（docs/368 §4）
	for a in Cfg.dev_args():
		if a.begins_with("--onboard="):
			dev = a.substr(10)
		elif a.begins_with("--onboarddemo="):
			demo_id = a.substr(14)
	if _reloaded:
		dev = ""   # --onboardreload：演示局结束重开后按走完处理，进正式局
		print("ONBOARD reloaded")


func _dev_arg(key: String, def: String) -> String:
	for a in Cfg.dev_args():
		if a.begins_with(key):
			return a.substr(key.length())
	return def


# ---------------------------------------------------------------- 开局

## 只在真人对局里引导（测试开关 --onboard 例外）
func eligible() -> bool:
	if dev != "" or demo_id != "":
		return true
	if Cfg.test_auto():
		return false   # 无敌包自动模式（run/auto_play.gd）：不走新手引导（真机测试的人早已走完；新浏览器第一次进局的强制教程会卡住机器人）
	return g.mode == g.Mode.PLAY and not g.trial.active and g.demo_op == "" and not Cfg.practice_active


## 开场结束时调（intro.end_opening）：返回 true = 引导接管（不再弹旧的聚光框引导）
func begin() -> bool:
	if not eligible():
		return false
	if demo_id != "":
		mode = "vet"
		if demo_id.begins_with("toast:"):   # --onboarddemo=toast:<id>：正式局小字提示（截图用，常驻）
			toast_pin = true
			mode = ""   # 不走正式局提示轮询（只看这一条）
			var tid: String = demo_id.substr(6)
			_toast_card(tid, true)
			return true
		if demo_id == "drill_end":
			drill = true
			end_auto = false
		_show(demo_id)
		return true
	var m: String = dev if dev != "" else str(Cfg.onboard)
	forced = _first_time()
	if forced:
		if dev == "":
			m = ""   # 没走完过：不管设置里选了什么，从问题框重新开始
			for id in all_ids() + ["drill", "drill_end", "elite", "levelup"]:   # 上次中途退出：演示局从头走
				Cfg.onboard_seen.erase(id)
		elif m not in ["new", "vet"]:
			m = "ask"
	if m == "view":
		open_viewer()   # --onboard=view：直接打开演示图鉴（截图用；--onboardview=<序号> 定在第几张）
		for a in Cfg.dev_args():
			if a.begins_with("--onboardview="):
				view_i = int(a.substr(14))
		return true
	if m == "" or m == "ask":
		_open_ask()
		return true
	_setup(m)
	return true


## 第一次进游戏（本机和云存档都没有完成记录）：引导强制走完
func _first_time() -> bool:
	if dev != "":
		return dev in ["new", "vet", "ask"] and not Cfg.dev_args().has("--onboardfree")
	return not Cfg.onboard_done


func _setup(m: String) -> void:
	mode = m if m in ["new", "vet"] else ""
	if dev == "":
		Cfg.seen_intro = true   # 新引导取代旧的聚光框引导
		if mode != "":
			for id in ["levelup", "lamp", "boss"]:   # 旧到点小提示里这三条由演示局 / 提示卡覆盖
				if not Cfg.seen_tips.has(id):
					Cfg.seen_tips.append(id)
		Cfg.save()
	if mode != "" and not _seen("drill"):
		_drill_on()   # 玩过 / 没玩过都走演示局（玩过 = 快速版 drill_vet）


func _drill_on() -> void:
	drill = true
	drill_t0 = g.t
	g.stats.add(&"enemy_dmg", "mult", Bal.v("onboard/enemy_dmg", 0.5), "onboard")
	g.sync_stats()


func _drill_off() -> void:
	if not drill:
		return
	drill = false
	g.stats.remove_source("onboard")
	g.sync_stats()


## 演示局的怪物密度系数（spawner.density 乘上）
func dens_k() -> float:
	return Bal.v("onboard/density", 0.5) if drill else 1.0


## 演示局「招募」这一步：升级面板按保底招募画面弹（build_guide.must_recruit）
func force_recruit() -> bool:
	return drill and cur == "recruit"


## 演示局结束：记下看过，重开进正式局（测试里直接退出）
func _drill_end() -> void:
	end_on = false
	if g.state == Game.S.INTRO:
		g.state = Game.S.PLAY
	_mark("drill")
	_mark_taught()
	if forced:
		print("ONBOARD forced_done route=%s t=%.1f real=%.1f" % [mode, g.t - drill_t0, now])
		forced = false
		if dev == "":
			Cfg.onboard_done = true   # 强制部分走完：之后照常可跳过（随云存档同步）
			Cfg.save()
	_drill_off()
	cur = ""
	if dev != "":
		if not Cfg.dev_args().has("--onboardreload"):
			g.get_tree().quit()
			return
		_reloaded = true   # 测试：像真人一样重开场景进正式局（11-04 教程结束闪退，之前测试一律直接退出、没走过这条路）
	# 手机网页：演示局 → 正式局也走整页重载（11-10 iPhone 真机 055f8723e：演示局 52 秒后同页直接开正式局，
	# WASM 堆 412 MiB，比重载后开局的 286 MiB 多 126 MiB；堆只涨不缩，core/run_reload.gd）。重载回来同队长同难度直接出发。
	if RunReload.wanted(g):
		RunReload.go(g, "restart")
		return
	# 延到帧末再重开：当场重开时旧场景立即离树，这一帧剩下的 squad / world / 音乐更新拿不到视口（get_viewport 为空），
	# 对内包里就是「教程结束以后闪退」（11-04 用户实测 a055a6bd6）
	g.get_tree().reload_current_scene.call_deferred()


## 演示局教过的（真出过的步骤 + TAUGHT_BY）：记成看过，正式局不再提示
func _mark_taught() -> void:
	for st in _shown:
		_mark(str(st))
		for tid in TAUGHT_BY.get(st, []):
			_mark(str(tid))
	if mode == "vet":
		_mark("levelup")   # 玩过这类游戏：升级三选一不用提示


func _seen(id: String) -> bool:
	return seen_mem.has(id) if dev != "" else Cfg.onboard_seen.has(id)


func _mark(id: String) -> void:
	if dev != "":
		if not seen_mem.has(id):
			seen_mem.append(id)
		return
	if not Cfg.onboard_seen.has(id):
		Cfg.onboard_seen.append(id)
		Cfg.save()


## 局内事件（指挥圆盘下令 "wheel"）
func note(what: String) -> void:
	ev[what] = int(ev.get(what, 0)) + 1


# ---------------------------------------------------------------- 卡片

func card(id: String) -> Dictionary:
	return data.get("cards", {}).get(id, {})


func text_of(id: String, touch: bool) -> String:
	var c := card(id)
	var tx: String = str(c.get("touch", c.get("text", ""))) if touch else str(c.get("text", ""))
	if touch and c.has("touch_left") and preload("res://scripts/touch_layout.gd").cluster_left(Cfg.touch_layout):
		tx = str(c.touch_left)   # 左手模式（12-04）：摇杆在右半屏
	if touch and Cfg.stick_fixed:
		tx = tx.replace("按住左半屏拖动移动", "拖动摇杆移动").replace("按住右半屏拖动移动", "拖动摇杆移动")   # 固定摇杆（docs/445）：不再是「半屏任意处」
	return PlayKeys.fill(UI.Loc.s(tx), Pad.using)   # 键名占位（{cmd} {dash} {ult} {move} …）先整句查表、再按当前绑定填（填完的句子查不到表）


## 卡上的做完条件（集火下过令后改成「击败精英」）
func _hint_of(id: String) -> String:
	if id == "focus" and _focus_given and drill:
		return str(card(id).get("hint_after", card(id).get("hint", "")))
	return str(card(id).get("hint", ""))


## 局内按键提示（键名按 play_keys 取，手柄时给手柄键；演示卡 / 文案共用）
func key_of(action: String) -> String:
	return Pad.hint(PlayKeys.hint(action, true, false), PlayKeys.hint(action, true, true))


## 本局演示局的步骤（玩过 = 快速版 drill_vet）
func _drill_list() -> Array:
	return (data.get("drill_vet", []) as Array) if mode == "vet" else (data.get("drill", []) as Array)


## 演示局的步骤（不含「演示结束」）
func drill_ids() -> Array:
	return _drill_list().filter(func(x): return x != "drill_end")


## 演示图鉴列出的卡：演示局步骤 + 正式局提示卡（去重，不含「演示结束」）
func all_ids() -> Array:
	var out: Array = (data.get("drill", []) as Array).filter(func(x): return x != "drill_end")
	for id in data.get("tips", []):
		if not out.has(id) and not bool(card(id).get("toast_only", false)):
			out.append(id)
	return out


## 当前该轮询的卡：演示局只走演示步骤，正式局走提示卡
func _queue_ids() -> Array:
	return _drill_list() if drill else (data.get("tips", []) as Array)


## 卡能否出现（触发条件）
func _trigger(id: String) -> bool:
	var sq: int = g.squad.size()
	if drill:
		if id == "deploy" and g.ult != null and g.ult.phase != "":
			return false   # 终结技演出完再摆怪群（余波会把它清掉）
		var lst: Array = _drill_list()   # 按顺序：前面的都做完才出
		var i: int = lst.find(id)
		for k in maxi(i, 0):
			if not _seen(str(lst[k])):
				return false
		return i >= 0
	match id:
		"lamp":
			return g.lamp < 75.0 and g.t > 5.0
		"merchant":
			return not g.merchant.is_empty()
		"boss":
			return g.spawner.boss_alive() and not _final_alive()
		"final":
			return _final_alive()
		"duck":
			for e in g.enemies:
				if str(e.get("type", "")) == "duck" and not e.dead and e.pos.distance_to(g.ppos) < 700.0:
					return true
			return false
		"squad":
			return sq >= 2
		"command":
			return g.squad.cmd_on() and sq >= 2 and recruit_t >= 0.0 and g.t - recruit_t >= 8.0
		"ult":
			return g.ult != null and g.ult.full()
		"link":
			return g.ult != null and int(g.ult.stats.get("v2_links", 0)) > 0
		"cold":   # 萨米：寒冷积到三成以上才提示（docs/413 §4）
			var cm = g.mech("cold")
			return cm != null and float(cm.cold) > 30.0
		"totem":   # 萨米：手里第一次凑出能宣告的一对密文板
			var tm = g.mech("totem")
			return tm != null and not (tm.pairs() as Array).is_empty()
		"mire":
			if g.in_mire > 0.05:
				return true
			for b in g.beacons:
				if not b.get("lit", false) and not b.get("dead", false) and b.pos.distance_to(g.ppos) < 520.0:
					return true
			return false
	return false


## 已经不用教了：不弹，直接记成看过（演示局里招募过 → 正式局不出小队卡；没有终结技 / 招募不了 → 演示局跳过那一步）
func _moot(id: String) -> bool:
	match id:
		"squad":
			return _seen("recruit")
		"recruit":
			return drill and g.progression.recruit_cards().is_empty() and g.squad.size() < 2
		"ult":
			return drill and g.ult == null
		"link":
			return drill and (g.squad.size() < 2 or not LinkV2.on())
		"command":
			return (drill and (g.squad.size() < 2 or not g.squad.cmd_on())) or (not drill and _seen("deploy"))   # 演示局教过部署 / 随行：正式局不再出圆盘卡
		"deploy", "regroup":
			return drill and (g.squad.size() < 2 or not g.squad.cmd_on() or not g.pick.proto_on())
		"focus":
			return drill and (g.squad.size() < 2 or not g.squad.cmd_on() or g.wheel.item_index("focus") < 0 or _skip_focus)
		"beacon":
			return drill and (Bal.v("beacon/enabled", 1.0) <= 0.0 or _skip_beacon)
		"cold":
			return g.mech("cold") == null
		"totem":
			return g.mech("totem") == null
	return false


## 萨米演示局：发一对同色、能配的密文板（先找手里已有的；没有就挑第一块不带前置的布局 + 同色本因）
func _give_totem_pair(tm) -> void:
	if not (tm.pairs() as Array).is_empty():
		return
	for lid in tm.boards:
		var L: Dictionary = tm.boards[lid]
		if str(L.get("pos", "")) != "LOCATION" or L.has("needs") or str(L.get("color", "")) == "NONE":
			continue
		for eid in tm.boards:
			var E: Dictionary = tm.boards[eid]
			if str(E.get("pos", "")) != "EFFECT" or E.has("needs") or str(E.get("color", "")) != str(L.get("color", "")):
				continue
			tm.give(str(lid), true)
			tm.give(str(eid), true)
			if tm.why_not(str(lid), str(eid)) == "":
				return
			tm.hand.erase(str(lid))
			tm.hand.erase(str(eid))


## 当前卡做完了吗
func _done(id: String) -> bool:
	if demo_id != "" or id == "drill_end":
		return false
	match id:
		"move":
			return moved >= MOVE_NEED
		"xp":
			return g.level > lv0
		"recruit":
			return g.squad.size() >= 2
		"merchant":
			return g.merchant.is_empty() or g.state == Game.S.SHOP
		"command":
			return int(ev.get("wheel", 0)) > int(ev0.get("wheel", 0)) or (cur_t > ACT_SECS and not drill)
		"link":
			return _links() > int(ev0.get("links", 0)) or (drill and cur_t > LINK_WAIT)
		"deploy":
			return _deployed()
		"regroup":
			return int(ev.get("wheel", 0)) > int(ev0.get("wheel", 0)) and g.squad.order_kind == "" and g.squad.stance != g.squad.ROAM
		"ult":
			return not g.ult.full() or (cur_t > ACT_SECS and not drill)
		"mire":
			return _lit_count() > beacons0 or cur_t > 25.0
		"beacon":
			return _skip_beacon or (demo_beacon != null and bool(demo_beacon.lit))
		"focus":
			# 11-08 用户：下了集火就算做完，不用等精英打完（容易卡住）；留 FOCUS_SHOW 秒让玩家看到队友转火
			return _skip_focus or (_focus_given and (focus_tgt == null or bool(focus_tgt.dead) or cur_t - _focus_t >= FOCUS_SHOW))
		"lamp":
			return not drill or g.lamp > lamp0 + 1.0 or cur_t >= LAMP_WAIT
		"totem":   # 宣告过一次就算做完；演示局等太久也放行
			var tm = g.mech("totem")
			return tm == null or (tm.log_decl as Array).size() > decl0 or (drill and cur_t > 25.0) or not drill
	return cur_t >= INFO_SECS


## 「部署」做完：部署指令已下达就算（11-08 用户：点了部署出去就行，不用等队友走到位、不限落点方向，否则容易卡住）
func _deployed() -> bool:
	var sq = g.squad
	return sq.order_kind == "point" and sq.order_pos != Vector2.INF


## 演示局放东西用的空地：队长身边 dist 处，朝部署怪群的侧面起转一圈 8 个方向，挑第一个放得下（没被地形挡、在缩圈里）的；都不行返回 INF
func _free_spot(dist: float, margin: float) -> Vector2:
	var a0: float = pack_dir.angle() + PI * 0.5
	for k in 8:
		var want: Vector2 = g.spawner.safe_event_pos(g.ppos + Vector2.from_angle(a0 + TAU * k / 8.0) * dist, 110.0)
		var got: Vector2 = g.map.push_out(want, margin)
		if got.distance_to(want) < 24.0 and got.distance_to(g.ppos) > dist * 0.5:
			return got
	return Vector2.INF


## 演示局「引航灯标」：队长身边放一座灯标，周围几片溟痕（点燃后退散）；放不下就跳过这一步
func _place_beacon() -> void:
	demo_beacon = null
	for b in g.beacons:
		if not b.lit and not b.dead:
			demo_beacon = b   # 场上已经有一座没点的：直接用它
			return
	var p: Vector2 = _free_spot(BEACON_DIST, 40.0)
	if p == Vector2.INF:
		_skip_beacon = true
		return
	demo_beacon = g.beacon_sys.spawn_demo(p) if g.beacon_sys != null else null
	for k in BEACON_MIRES:
		var m: Dictionary = g.map.mire_new(p + Vector2.from_angle(TAU * k / BEACON_MIRES + 0.5) * 120.0, g.t, false)
		m.r = m.maxr
		m.life = 90.0
		m["boss"] = true   # 演示局灯火是满的，自然溟痕会被灯火自己退散；按 Boss 溟痕画 / 算（不吃灯火退散、伤害轻），点燃灯标时一起驱散
		g.mires.append(m)


## 演示局「集火」：队长身边放一只精英（生命加厚，别被自动攻击提前打死）；放不下就跳过这一步
func _place_focus() -> void:
	focus_tgt = null
	var p: Vector2 = _free_spot(FOCUS_DIST, 30.0)
	if p == Vector2.INF:
		_skip_focus = true
		return
	var e: Dictionary = g.spawner.new_enemy("mother", p)
	e.hp *= FOCUS_HP_K
	e.maxhp = e.hp
	g.enemies.append(e)
	focus_tgt = e


## 「引航灯标」一步每帧：灯标被熄灭 / 清掉就重放（最多 STEP_TRIES 次）；等太久没点就代点亮
func _beacon_tick() -> void:
	if _skip_beacon:
		return
	if demo_beacon == null or bool(demo_beacon.dead):
		beacon_tries += 1
		if beacon_tries > STEP_TRIES:
			_skip_beacon = true
			return
		_place_beacon()
		return
	if cur_t >= BEACON_WAIT and not bool(demo_beacon.lit) and g.beacon_sys != null:
		g.beacon_sys.light_demo(demo_beacon)


## 「集火」一步每帧：下了集火指令就算做完；精英被打掉就重放（最多 STEP_TRIES 次）；等太久没下就代下一次
func _focus_tick() -> void:
	if _skip_focus:
		return
	if _focus_given:
		if focus_tgt != null and bool(focus_tgt.dead) and dev != "" and not focus_tgt.get("_ob_logged", false):
			focus_tgt["_ob_logged"] = true
			print("ONBOARD focus_kill after=%.1f" % (cur_t - _focus_t))
		return
	if g.squad.order_kind == "focus":
		_focus_given = true
		_focus_t = cur_t
		return
	if focus_tgt == null or bool(focus_tgt.dead):
		focus_tries += 1
		if focus_tries > STEP_TRIES:
			_skip_focus = true
			return
		_place_focus()
		return
	if cur_t >= FOCUS_WAIT:
		g.squad.apply_order("focus", focus_tgt.pos, focus_tgt)
		_focus_given = g.squad.order_kind == "focus"
		_focus_t = cur_t
		if not _focus_given:
			_skip_focus = true   # 编队不能下令（作战时限没恢复之类）：不卡在这一步


## 指挥圆盘打开时各扇区依次亮起（command_wheel.draw 读）：演示局「部署」这一步
func wheel_tour() -> bool:
	return drill and cur == "deploy"


## 最终 Boss 在场（正式局「最终 Boss」提示；中 Boss 提示让给它）
func _final_alive() -> bool:
	return g.final_boss != null and not bool(g.final_boss.get("dead", false))


func _links() -> int:
	return int(g.ult.stats.get("v2_links", 0)) if g.ult != null else 0


func _lit_count() -> int:
	var n := 0
	for b in g.beacons:
		if b.get("lit", false):
			n += 1
	return n


func _show(id: String) -> void:
	cur = id
	cur_t = 0.0
	lv0 = g.level
	ev0 = ev.duplicate()
	ev0["links"] = _links()
	beacons0 = _lit_count()
	lamp0 = g.lamp
	if drill and id != "drill_end" and not _shown.has(id):
		_shown.append(id)
	if id == "drill_end":
		_end_open()
	if drill and demo_id == "":
		match id:
			"xp":
				# 身边放一圈经验结晶，够升一级（走过去捡）
				var need: float = maxf(1.0, g.xp_need - g.xp) * 1.15
				for k in 5:
					var dir := Vector2.RIGHT.rotated(-0.9 + k * 0.45)
					g.pickups.drop(g.ppos + dir * (XP_DIST + k * 12.0), "xp", need / 5.0)
			"recruit":
				g.pending_levelups += 1   # 下一次升级面板按保底招募画面弹（force_recruit）
			"link":
				var ld = g.squad.leader()
				if ld != null:
					ld.fill_sp()   # 队长技力充满：自动放技能，队友接连携（羁绊搭档在队时换专属合击）
				for k in LINK_PACK:   # 身边放一圈怪：技能和连携都要有目标（演示局怪少，附近常常是空的）
					var ep: Vector2 = g.map.push_out(g.ppos + Vector2.RIGHT.rotated(TAU * k / LINK_PACK) * 210.0, 12.0)
					g.enemies.append(g.spawner.new_enemy(g.spawner.pick_type(), ep))
			"deploy":
				# 固定场景：一群怪从队长右侧（离得远就换左侧，挑地图里放得下的一边）涌来，提示部署队友阻挡
				pack_dir = Vector2.RIGHT if g.map.push_out(g.ppos + Vector2.RIGHT * PACK_D, 12.0).distance_to(g.ppos + Vector2.RIGHT * PACK_D) < 40.0 else Vector2.LEFT
				for k in PACK_N:
					var ep: Vector2 = g.ppos + pack_dir * (PACK_D + (k % 2) * 40.0) + pack_dir.orthogonal() * (k - (PACK_N - 1) / 2.0) * 34.0
					g.enemies.append(g.spawner.new_enemy(g.spawner.pick_type(), g.map.push_out(ep, 12.0)))
				if g.squad.stance == g.squad.ROAM:
					g.squad.apply_command("guard")   # 从随行开始
			"ult":
				g.ult.energy = g.ult.FULL   # 终结技直接充满
			"beacon":
				beacon_tries = 0
				_skip_beacon = false
				_place_beacon()
			"focus":
				focus_tries = 0
				_skip_focus = false
				_focus_given = false
				_focus_t = -1.0
				_place_focus()
			"cold":   # 萨米：队长寒冷先涨到七成，看得见减速（docs/413 §4）
				var cm = g.mech("cold")
				if cm != null:
					cm.cold = maxf(float(cm.cold), 70.0)
			"totem":   # 萨米：发一对同色、能配的布局 + 本因，教一次宣告
				var tm = g.mech("totem")
				if tm != null:
					decl0 = (tm.log_decl as Array).size()
					_give_totem_pair(tm)
			"lamp":
				# 灯火先降一截（看得见），身边两份灯油走过去捡
				if g.lamp > LAMP_SET:
					g.lamp = LAMP_SET
				lamp0 = g.lamp
				_oil_pos = Vector2.INF
				for k in 2:
					var op: Vector2 = g.map.push_out(g.ppos + Vector2.from_angle(pack_dir.angle() + PI * (0.5 + k)) * LAMP_DIST, 12.0)
					g.pickups.drop(op, "oil", LAMP_OIL, "onboard")
					if k == 0:
						_oil_pos = op
	Sfx.play("ui_move", -6.0)
	if dev != "":
		print("ONBOARD card=%s t=%.1f real=%.1f" % [id, g.t - maxf(drill_t0, 0.0), now])   # 录片 / 测试：每张卡出现的局内时刻


func _finish(skipped := false) -> void:
	if cur == "":
		return
	_mark(cur)
	out_id = cur
	out_t = 0.0 if not skipped else 0.5
	cur = ""
	gap_t = DRILL_GAP if drill else GAP
	if not skipped:
		Sfx.play("ui_ok", -6.0)


func skip_all() -> void:
	if forced:
		return   # 第一次进游戏：不可跳过
	if cur != "":
		_finish(true)
	mode = ""
	_drill_off()
	if dev == "":
		Cfg.onboard = "off"
		Cfg.save()


# ---------------------------------------------------------------- 每帧（game._process 真实 delta）

func update(dt: float) -> void:
	now += dt
	if ask_on:
		ask_t += dt
		if dev == "ask":
			if _ask_shot_stage != ask_stage and ask_t >= 1.2 and DisplayServer.get_name() != "headless":
				_ask_shot_stage = ask_stage
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/onb_ask%s.png" % ("_stick" if ask_stage == 1 else ""))   # 录片：问题框截图
			if ask_t >= 2.4:
				_choose(int(_dev_arg("--onboardpick=", "1")))   # 录片：--onboardpick=<序号> 选哪一项（缺省第 2 项）
		return
	if view_on:
		view_t += dt
		if dev == "view" and DisplayServer.get_name() != "headless" and view_t >= 1.6:
			# 截图：每张卡第 1.6 秒存一张 onb_view_<序号>.png，翻完退出
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/onb_view_%02d.png" % view_i)
			if view_i >= all_ids().size() - 1:
				g.get_tree().quit()
			else:
				_view_step(1)
		return
	if end_on:
		end_t += dt
		if dev != "" and end_auto and end_t >= END_AUTO:
			if DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/onb_end.png")   # 录片：结束框截图
			print("ONBOARD end_go auto")
			_end_go()
		return
	if out_t >= 0.0:
		out_t += dt
		if out_t > 1.0:
			out_t = -1.0
			out_id = ""
	_toast_tick(dt)
	if mode == "" and cur == "":
		return
	if g.state != Game.S.PLAY:
		if cur == "merchant" and g.state == Game.S.SHOP:
			_finish()
		return
	if _last_p != Vector2.INF:
		moved += minf(g.ppos.distance_to(_last_p), 40.0)
	_last_p = g.ppos
	if recruit_t < 0.0 and g.squad.size() >= 2:
		recruit_t = g.t
	# 11-07 用户「灯塔之类还没点完就直接结束了」：到上限也先让当前这张卡做完（各步自己有代做兜底），只在卡与卡之间收尾；
	# 当前卡卡住超过 DRILL_STUCK 秒仍强制结束，防卡死
	if drill and g.t - drill_t0 >= Bal.v("onboard/drill_max", 90.0) and cur != "drill_end" and (cur == "" or cur_t > DRILL_STUCK):
		cur = ""
		_show("drill_end")   # 演示局拖太久：直接结束
		return
	if cur != "":
		cur_t += dt
		if forced and dev != "":
			_dev_act()
		if drill and cur == "lamp" and forced and dev != "" and _oil_pos != Vector2.INF and cur_t >= 1.6 and g.lamp <= lamp0 + 1.0:
			g.ppos = _oil_pos   # 录片 / 测试：机器人不会去捡，挪到灯油上
			if g.ch != null:
				g.ch.pos = _oil_pos
		if drill and cur == "beacon":
			_beacon_tick()
		elif drill and cur == "focus":
			_focus_tick()
		if drill and cur == "link" and cur_t >= LINK_NUDGE and not _nudged and _links() <= int(ev0.get("links", 0)):
			_nudged = true   # 有的队长技能是蓄在下一次普攻里的（水月）或要等目标：到点按「队长放了技能」触发一次连携
			var ld = g.squad.leader()
			if ld != null and g.ult != null:
				g.ult.on_skill(ld, 0)
		if cur_t >= (DRILL_MIN if drill else MIN_SHOW) and _done(cur):
			_finish()
		return
	if gap_t > 0.0:
		gap_t -= dt
		return
	for id in _queue_ids():
		if _seen(id):
			continue
		if _moot(id):
			_mark(id)
			continue
		if _trigger(id):
			if drill:
				_show(id)
				return
			_mark(id)   # 正式局：不弹大卡片，只在角落给一行小字
			_toast_card(id)


## 录片 / 自动测试的强制版：机器人不会用圆盘、按 Q，到点代按（真人局不走这里）
func _dev_act() -> void:
	if cur_t < 1.6:
		return
	match cur:
		"ult":
			if g.ult.full() and g.ult.phase == "" and g.ult.press_q():
				g.ult.release_q()
		"command":
			if int(ev.get("wheel", 0)) <= int(ev0.get("wheel", 0)):
				g.wheel.confirm(1)   # 突击
		"deploy":
			# 打开圆盘 → 看完扇区依次亮起 → 选「部署」→ 准星挪到怪群前方 → 确认
			if g.squad.order_kind == "point":
				return
			if not g.wheel.is_open and not g.pick.active and cur_t >= 1.6 and cur_t < 2.0:
				g.wheel.open()
			elif g.wheel.is_open and g.wheel.t_open >= g.wheel.TOUR_STEP * (g.wheel.ITEMS.size() + 0.6):
				g.wheel.confirm(g.wheel.item_index("point"))
			elif g.pick.active:
				g.pick._goal = g.hud_ct() * (g.ppos + pack_dir * float(_dev_arg("--onboarddeploy=", "220"))) - g.pick._offset()   # --onboarddeploy=<距离>：录片用，部署点放远一点（撤回时触发瞬回）
				if g.pick.t >= 1.3:
					g.pick.confirm()
		"totem":   # 机器人不会开面板：到点代为宣告手里第一对
			var tm = g.mech("totem")
			if tm != null and (tm.log_decl as Array).size() <= decl0:
				var ps: Array = tm.pairs()
				if not ps.is_empty():
					tm.declare(ps[0][0], ps[0][1], tm._bot_picks(ps[0][0], ps[0][1]))
		"beacon":
			# 机器人不会踩灯标：队长挪到灯标上，光圈自己读条点燃
			if demo_beacon != null and not bool(demo_beacon.lit) and not bool(demo_beacon.dead):
				g.ppos = demo_beacon.pos   # 每帧钉在灯标上，直到光圈读条点燃（机器人自己会走开）
				if g.ch != null:
					g.ch.pos = demo_beacon.pos
		"focus":
			# 打开圆盘 → 选「集火」→ 准星挪到精英上 → 确认
			if _focus_given or focus_tgt == null or bool(focus_tgt.dead):
				return
			if not g.wheel.is_open and not g.pick.active and cur_t >= 1.6 and cur_t < 2.0:
				g.wheel.open()
			elif g.wheel.is_open and g.wheel.t_open >= 0.9:
				g.wheel.confirm(g.wheel.item_index("focus"))
			elif g.pick.active:
				g.pick._goal = g.hud_ct() * focus_tgt.pos - g.pick._offset()
				if g.pick.t >= 1.3:
					g.pick.confirm()
		"regroup":
			if int(ev.get("wheel", 0)) > int(ev0.get("wheel", 0)):
				return
			if not g.wheel.is_open and cur_t >= 1.6 and cur_t < 2.0:
				g.wheel.open()
			elif g.wheel.is_open and g.wheel.t_open >= 0.9:
				g.wheel.confirm(g.wheel.item_index("guard"))


# ---------------------------------------------------------------- 问题框

## 问题框的选项（强制时不给「跳过引导」）
func _ask_opts() -> Array:
	var opts: Array = _ask_data().get("opts", [])
	return opts.filter(func(o): return str(o[2]) != "off") if forced else opts


## 当前这一问的文案（第二问「摇杆方式」在 data.ask_stick）
func _ask_data() -> Dictionary:
	return data.get("ask_stick" if ask_stage == 1 else "ask", {})


func modal() -> bool:
	return ask_on or view_on or end_on


## 引导占着屏幕（演示局、教程卡、模态框）：这期间不弹小字提示（tour.gd 也读）
func busy() -> bool:
	return card_busy()


# ---------------------------------------------------------------- 演示结束框（模态，点「开始作战」才进正式局）

func _end_open() -> void:
	end_on = true
	end_t = 0.0
	cur = ""
	out_id = ""
	out_t = -1.0
	if g.wheel.is_open:
		g.wheel.close()
	if g.pick.active:
		g.pick.cancel()
	g.intro_back = Game.S.PLAY
	g.state = Game.S.INTRO


func _end_go() -> void:
	if not end_on:
		return
	Sfx.play("ui_ok")
	if demo_id == "drill_end":   # 截图演示：只关框
		end_on = false
		g.state = Game.S.PLAY
		return
	_drill_end()


func _draw_end(vs: Vector2) -> void:
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var c := card("drill_end")
	var touch: bool = g.touch != null and g.touch.active
	var e: float = Demos._e(clampf(end_t / 0.3, 0.0, 1.0))
	var v3on: bool = g.hud_view.v3 != null and g.hud_view.v3.on()
	hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.008, 0.012, 0.018, 0.6 * e))
	var w: float = minf(vs.x - 32.0, 520.0 if touch else 480.0)   # 触屏多一行设置路径，放宽到一行放得下
	var fsz: int = 16
	var lines: PackedStringArray = UI.wrap_lines(font, text_of("drill_end", touch), fsz, w - 64.0)
	var lh: float = font.get_height(UI.fs(fsz)) + 4.0
	var bh: float = 48.0 if touch else 40.0
	# 触屏多一行：按键位置 / 大小可在设置里自定义（12-03 用户；只在触屏设备出现）
	var subt: PackedStringArray = UI.wrap_lines(font, str(c.get("sub_touch", "")), 13, w - 64.0) if touch and str(c.get("sub_touch", "")) != "" else PackedStringArray()
	var h: float = 92.0 + lines.size() * lh + 30.0 + subt.size() * 20.0 + bh + 28.0
	var pr := Rect2(Vector2((vs.x - w) / 2.0, (vs.y - h) / 2.0 + (1.0 - e) * 24.0), Vector2(w, h))
	if v3on:
		hud.draw_rect(pr, Color(0.008, 0.012, 0.018, 0.96 * e))
		_brackets(pr, e)
		_head_v3(pr.position + Vector2(32, 52), w - 64.0, str(c.get("title", "")), "TUTORIAL  ·  " + str(c.get("en", "")), 24 if touch else 22, 7.5 if touch else 6.5, e)
	else:
		UI.panel(hud, pr, Color(UI.BG2.r, UI.BG2.g, UI.BG2.b, 0.97 * e), Color(1, 1, 1, 0.16 * e), 14.0, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, e))
		UI.en(hud, font, pr.position + Vector2(32, 30), "TUTORIAL  ·  " + str(c.get("en", "")), 11, _ca(UI.CYAN, e), 3.0)
		UI.text(hud, font, pr.position + Vector2(32, 62), str(c.get("title", "")), 24, _ca(UI.TEXT, e))
	var asc: float = font.get_ascent(UI.fs(fsz))
	var y: float = pr.position.y + 84.0
	for i in lines.size():
		hud.draw_string(font, Vector2(pr.position.x + 32.0, y + asc + i * lh), UI.Loc.s(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(fsz), _ca(W3, 0.9 * e))
	y += lines.size() * lh + 8.0
	UI.text(hud, font, Vector2(pr.position.x + 32.0, y + 14.0), str(c.get("sub", "")), 13, _ca(G3, e))
	for i in subt.size():
		UI.text(hud, font, Vector2(pr.position.x + 32.0, y + 34.0 + i * 20.0), subt[i], 13, _ca(G3, e))
	var bw: float = minf(w - 64.0, 220.0)
	if UI.Loc.on() and not touch:   # 外文按钮字长：按字宽放宽，不压右端的按键提示
		bw = minf(w - 64.0, maxf(bw, UI.tw(font, str(c.get("button", "开始作战")), 18) + 2.0 * (UI.tw(font, Pad.hint("Enter", "Ⓐ"), 12) + 22.0)))
	end_rect = Rect2(Vector2(pr.position.x + (w - bw) / 2.0, pr.end.y - 24.0 - bh), Vector2(bw, bh))
	var pulse: float = 0.75 + 0.25 * sin(end_t * 4.0)
	hud.draw_rect(end_rect, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.16 * e))
	hud.draw_rect(end_rect, _ca(UI.CYAN, pulse * e), false, 1.5)
	var label: String = str(c.get("button", "开始作战"))
	var lfs: int = 18
	var lw: float = font.get_string_size(UI.Loc.s(label), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(lfs)).x
	hud.draw_string(font, end_rect.get_center() + Vector2(-lw / 2.0, UI.fs(lfs) * 0.36), UI.Loc.s(label), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(lfs), _ca(W3, e))
	if not touch:
		var kh: String = Pad.hint("Enter", "Ⓐ")
		var kw: float = font.get_string_size(UI.Loc.s(kh), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(12)).x
		hud.draw_string(font, Vector2(end_rect.end.x - kw - 10.0, end_rect.get_center().y + UI.fs(12) * 0.36), UI.Loc.s(kh), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(12), _ca(G3, e))


# ---------------------------------------------------------------- 正式局小字提示（左上角一行，几秒后淡出）

## 卡片 id → 小字提示（标题 + toast 字段，没有就用正文）
func _toast_card(id: String, force := false) -> void:
	var c := card(id)
	if c.is_empty():
		return
	var touch: bool = g.touch != null and g.touch.active
	var tx: String = str(c.get("toast_touch", c.get("toast", ""))) if touch else str(c.get("toast", ""))
	if tx == "":
		tx = text_of(id, touch)
	_toast_push(id, TT.t("tip.%s.title" % id, str(c.get("title", ""))), PlayKeys.fill(UI.Loc.s(TT.t("tip.%s.text" % id, tx)), Pad.using))
	if force:
		toast_t = 0.0


## 外部（tour.gd 到点小提示）弹一行：教过 / 弹过就不弹。force = 演示用，不查不记。返回是否排上
func toast_tip(id: String, title: String, text: String, force := false) -> bool:
	if not force:
		if _seen(id):
			return false
		_mark(id)
	_toast_push(id, title, text)
	return true


func _toast_push(id: String, title: String, text: String) -> void:
	if str(toast.get("id", "")) == id or toast_q.any(func(x): return str(x.id) == id):
		return
	toast_q.append({"id": id, "title": title, "text": text})
	if dev != "" or demo_id != "":
		print("ONBOARD toast=%s" % id)


func toast_active() -> bool:
	return not toast.is_empty() or not toast_q.is_empty()


func _toast_tick(dt: float) -> void:
	if busy() or g.state != Game.S.PLAY:
		return   # 演示局 / 教程卡 / 模态框 / 面板打开时不计时、不换下一条
	if not toast.is_empty():
		toast_t += dt
		if toast_t >= TOAST_SECS and not toast_pin:
			toast = {}
	if toast.is_empty() and not toast_q.is_empty():
		toast = toast_q.pop_front()
		toast_t = 0.0
		Sfx.play("ui_move", -10.0)


const TOAST_TITLE := 0.36   # 外文标题宽过整条的这个比例时单独占一行
## 小字提示矩形（测试读）：左上角，与教程卡同一角（教程卡在时不弹，同一时刻只有一个）
func toast_rect(vs: Vector2) -> Rect2:
	if toast.is_empty():
		return Rect2()
	var touch: bool = g.touch != null and g.touch.active
	var font: Font = g.font
	var tfs: int = 14 if touch else 13
	var w_max: float = minf(vs.x - 32.0, 460.0 if touch else 440.0)
	var tw: float = font.get_string_size(UI.Loc.s(str(toast.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(tfs)).x + 14.0
	if UI.Loc.on() and tw > w_max * TOAST_TITLE:   # 外文标题长：标题自己占一行，正文在下面排满整宽
		var ls: PackedStringArray = UI.wrap_lines(font, str(toast.text), tfs, w_max - 24.0)
		var lw := tw - 14.0
		for ln in ls:
			lw = maxf(lw, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(tfs)).x)
		return Rect2(_corner(touch), Vector2(minf(w_max, 24.0 + lw), 12.0 + (ls.size() + 1) * (font.get_height(UI.fs(tfs)) + 3.0)))
	var lines: PackedStringArray = UI.wrap_lines(font, str(toast.text), tfs, w_max - 24.0 - tw)
	var lh: float = font.get_height(UI.fs(tfs)) + 3.0
	var tx_w := 0.0
	for ln in lines:
		tx_w = maxf(tx_w, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(tfs)).x)
	return Rect2(_corner(touch), Vector2(minf(w_max, 24.0 + tw + tx_w), 12.0 + lines.size() * lh))


func _corner(touch: bool) -> Vector2:
	return Vector2(16.0, 72.0) if touch else Vector2(16.0, 112.0)


func _draw_toast(vs: Vector2) -> void:
	var r: Rect2 = toast_rect(vs)
	if not r.has_area():
		return
	var a: float = clampf(toast_t / 0.25, 0.0, 1.0) * (1.0 if toast_pin else clampf((TOAST_SECS - toast_t) / 0.5, 0.0, 1.0))
	if a <= 0.01:
		return
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var touch: bool = g.touch != null and g.touch.active
	var tfs: int = 14 if touch else 13
	r.position.x -= (1.0 - Demos._e(clampf(toast_t / 0.25, 0.0, 1.0))) * 30.0
	hud.draw_rect(r, Color(0.008, 0.012, 0.018, 0.72 * a))
	hud.draw_rect(Rect2(r.position, Vector2(2.0, r.size.y)), _ca(UI.GOLD, a))
	var tw: float = font.get_string_size(UI.Loc.s(str(toast.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(tfs)).x + 14.0
	var lh: float = font.get_height(UI.fs(tfs)) + 3.0
	var ty := 0.0   # 正文第一行比标题低多少
	if UI.Loc.on() and tw > minf(vs.x - 32.0, 460.0 if touch else 440.0) * TOAST_TITLE:
		tw = 0.0
		ty = lh
	var lines: PackedStringArray = UI.wrap_lines(font, str(toast.text), tfs, r.size.x - 24.0 - tw)
	var asc: float = font.get_ascent(UI.fs(tfs))
	var x0: float = r.position.x + 12.0
	var y0: float = r.position.y + 6.0 + asc
	hud.draw_string(UI.name_font(font), Vector2(x0, y0), UI.Loc.s(str(toast.title)), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(tfs), _ca(UI.GOLD, a))
	for i in lines.size():
		hud.draw_string(font, Vector2(x0 + tw, y0 + ty + i * lh), UI.Loc.s(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(tfs), _ca(W3, 0.92 * a))


func _open_ask() -> void:
	ask_on = true
	ask_stage = 0
	ask_t = 0.0
	ask_sel = 1
	g.intro_back = Game.S.PLAY
	g.state = Game.S.INTRO


func _choose(i: int) -> void:
	var opts: Array = _ask_opts()
	if i < 0 or i >= opts.size():
		return
	var m: String = str(opts[i][2])
	if ask_stage == 1:
		Cfg.stick_fixed = (m == "fixed")
		if dev == "":
			Cfg.save()
		ask_stage = 0
		m = _ask_pending
	elif Cfg.touch_device() and not data.get("ask_stick", {}).is_empty() and (forced or m != "off"):
		_ask_pending = m   # 触屏：再问一次摇杆方式（选「跳过引导」的非首次玩家不问，设置里可改）
		ask_stage = 1
		ask_t = 0.0
		ask_sel = 0
		Sfx.play("ui_ok", -4.0)
		return
	ask_on = false
	if dev == "":
		Cfg.onboard = m
		Cfg.save()
	if g.state == Game.S.INTRO:
		g.state = Game.S.PLAY
	g.combat.panel_grace()
	Sfx.play("ui_ok")
	_setup(m)


# ---------------------------------------------------------------- 演示图鉴（暂停菜单「演示」）

func open_viewer() -> void:
	view_on = true
	view_i = 0
	view_t = 0.0
	view_back = g.state
	g.state = Game.S.INTRO


func _view_step(d: int) -> void:
	var n: int = all_ids().size()
	view_i = (view_i + d + n) % n
	view_t = 0.0
	Sfx.play("ui_move")


func _view_close() -> void:
	view_on = false
	g.state = view_back
	Sfx.play("ui_ok", -4.0)


# ---------------------------------------------------------------- 输入（game._input 最前面转进来）；返回 true = 已处理

func input(event: InputEvent) -> bool:
	if not ask_on and not view_on and not end_on and (cur == "" or g.state != Game.S.PLAY):
		return false
	var touch: bool = g.touch != null and g.touch.active
	var press := false
	var mp := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		press = true
		mp = (g.hud.make_input_local(event) as InputEventScreenTouch).position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not touch:
		press = true
		mp = g.hud.get_local_mouse_position()
	elif event is InputEventMouseMotion and ask_on and not touch:
		var lp: Vector2 = g.hud.get_local_mouse_position()
		for i in ask_rects.size():
			if (ask_rects[i] as Rect2).has_point(lp):
				ask_sel = i
	if end_on:
		if end_t < 0.4:
			return true   # 刚弹出：别把正在按的键当成确认
		if event is InputEventKey and event.pressed and not event.echo and Pad.kc(event) in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_end_go()
		elif press and end_rect.has_point(mp):
			_end_go()
		return true
	if ask_on:
		if event is InputEventKey and event.pressed and not event.echo:
			match Pad.kc(event):
				KEY_UP, KEY_W:
					ask_sel = posmod(ask_sel - 1, _ask_opts().size())
					Sfx.play("ui_move")
				KEY_DOWN, KEY_S, KEY_TAB:
					ask_sel = posmod(ask_sel + 1, _ask_opts().size())
					Sfx.play("ui_move")
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_choose(ask_sel)
				KEY_1, KEY_2, KEY_3:
					_choose(Pad.kc(event) - KEY_1)
				KEY_ESCAPE:
					if not forced:
						_choose(2)   # 跳过引导（第一次进游戏时 Esc 不选）
			return true
		if press:
			for i in ask_rects.size():
				if (ask_rects[i] as Rect2).has_point(mp):
					_choose(i)
					return true
		return event is InputEventMouseButton or event is InputEventScreenTouch
	if view_on:
		if event is InputEventKey and event.pressed and not event.echo:
			match Pad.kc(event):
				KEY_LEFT, KEY_A, KEY_PAGEUP:
					_view_step(-1)
				KEY_RIGHT, KEY_D, KEY_PAGEDOWN, KEY_SPACE, KEY_ENTER:
					_view_step(1)
				KEY_ESCAPE, KEY_H, KEY_BACKSPACE:
					_view_close()
			return true
		if press:
			for k in view_rects:
				if (view_rects[k] as Rect2).has_point(mp):
					match k:
						"prev":
							_view_step(-1)
						"next":
							_view_step(1)
						"close":
							_view_close()
					return true
		return event is InputEventMouseButton or event is InputEventScreenTouch
	if press and skip_rect.has_area() and skip_rect.has_point(mp) and not (forced and drill):
		if drill:
			_drill_end()   # 演示局：直接进正式局
		else:
			_finish(true)
		return true
	return false


# ---------------------------------------------------------------- 画

func _ctx() -> Dictionary:
	var lead_id: String = str(g.ch.id) if g.ch != null else "mizuki"
	var mates: Array = []
	for o in g.squad.ops:
		if o != g.ch and mates.size() < 2:
			mates.append(g.panel_ui.op_idle(str(o.id)))
	for cid in MATE_FALLBACK:
		if mates.size() >= 2:
			break
		if cid != lead_id and not g.squad.has(cid):
			var idl: Dictionary = g.panel_ui.op_idle(cid)
			if not idl.is_empty():
				mates.append(idl)
	return {"g": g, "font": g.font, "touch": g.touch != null and g.touch.active, "lead": g.panel_ui.op_idle(lead_id), "mates": mates}


## 局内提示卡（hud 每帧调）：桌面左上（生命 / 灯火条下方），触屏顶部居中；做完打勾后滑出
## 引导占着左上角（演示局进行中 / 有卡在显示或收起 / 问题框 / 演示图鉴）：tour.gd 的到点小提示要让开，排队到这里空了再弹
## （11-07 Toy 实测：演示局第 7/7 张「指挥 · 集火」卡和正式局提示「精英海嗣」叠在同一位置）
func card_busy() -> bool:
	return drill or cur != "" or out_id != "" or ask_on or view_on or end_on


func draw(vs: Vector2) -> void:
	skip_rect = Rect2()
	if ask_on or view_on or end_on or g.state != Game.S.PLAY:
		return
	var id: String = cur if cur != "" else out_id
	if id == "":
		if not toast.is_empty():
			_draw_toast(vs)
		return
	var a := 1.0
	var slide := 0.0
	var done_k := 0.0
	if cur != "":
		var e: float = Demos._e(clampf(cur_t / 0.3, 0.0, 1.0))
		a = e
		slide = 1.0 - e
	else:
		done_k = clampf(out_t / 0.25, 0.0, 1.0)
		var o: float = clampf((out_t - 0.6) / 0.3, 0.0, 1.0)
		a = 1.0 - o
		slide = Demos._e(o)
	if a <= 0.01:
		return
	var touch: bool = g.touch != null and g.touch.active
	var v3on: bool = g.hud_view.v3 != null and g.hud_view.v3.on()
	var w: float = minf(vs.x - 24.0, (400.0 if touch else 380.0) if v3on else (540.0 if touch else 500.0))   # v3 卡收小（11-07 用户「新手引导的格子能不能小一点」440 / 470；再次「不要挡视野」→ 380 / 400）
	var pos := Vector2(16.0, 72.0) if touch else Vector2(16.0, 112.0)   # 触屏也放左上（生命 / 灯火条下方）：顶部居中会盖住屏幕中央的队长
	pos.x -= slide * 50.0
	_card(vs, id, Rect2(pos, Vector2(w, 0.0)), now, a, done_k, cur != "", touch, false)


## 一张卡：左演示、右文字（窄屏上下排）。big = 演示图鉴里的大卡。返回卡片矩形
func _card(vs: Vector2, id: String, frame: Rect2, t: float, a: float, done_k: float, live: bool, touch: bool, big: bool) -> Rect2:
	if g.hud_view.v3 != null and g.hud_view.v3.on():
		return _card_v3(id, frame, t, a, done_k, live, touch, big)
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var c := card(id)
	var w: float = frame.size.x
	var stacked: bool = w < 440.0
	var pad: float = 14.0 if not big else 22.0
	var dw: float = (w - pad * 2.0) if stacked else (w * 0.44)
	var dh: float = dw * 0.6
	var tx_w: float = (w - pad * 2.0) if stacked else (w - dw - pad * 3.0)
	var fsz: int = 15 if not big else 18
	var lines: PackedStringArray = UI.wrap_lines(font, text_of(id, touch), fsz, tx_w)
	var lh: float = font.get_height(UI.fs(fsz)) + 3.0
	var text_h: float = 52.0 + lines.size() * lh + 30.0
	var h: float = (pad + dh + 10.0 + text_h) if stacked else maxf(dh + pad * 2.0, text_h + pad)
	var pr := Rect2(frame.position, Vector2(w, h))
	var gold := Color(UI.GOLD.r, UI.GOLD.g, UI.GOLD.b, a)
	var v3: bool = g.hud_view.v3 != null and g.hud_view.v3.on()   # 指挥台统一（docs/222 §20）：金边 / 金竖条换成白，英文小签换灰；做完条件仍是青（可操作）
	if v3:
		gold = Color(0.925, 0.933, 0.941, a)
		hud.draw_rect(pr, Color(0.02, 0.03, 0.04, 0.9 * a))
		hud.draw_polyline(PackedVector2Array([pr.position + Vector2(0, 12), pr.position, pr.position + Vector2(12, 0)]), Color(1, 1, 1, 0.55 * a), 1.0)
		hud.draw_polyline(PackedVector2Array([pr.end - Vector2(0, 12), pr.end, pr.end - Vector2(12, 0)]), Color(1, 1, 1, 0.55 * a), 1.0)
		hud.draw_rect(Rect2(pr.position + Vector2(0, 10), Vector2(2, h - 20)), gold)
	else:
		UI.panel(hud, pr, Color(UI.BG2.r, UI.BG2.g, UI.BG2.b, 0.95 * a), Color(1, 1, 1, 0.16 * a), 10.0, gold)
		hud.draw_rect(Rect2(pr.position + Vector2(0, 10), Vector2(4, h - 20)), gold)
	var dr := Rect2(pr.position + Vector2(pad, pad), Vector2(dw, dh))
	if a > 0.6:
		Demos.draw(hud, id, dr, t, _ctx())
	var tp: Vector2 = (dr.position + Vector2(0, dh + 12.0)) if stacked else Vector2(dr.end.x + pad, pr.position.y + pad - 2.0)
	var basic: Array = drill_ids()
	var en: String = ("TUTORIAL  %d / %d" % [basic.find(id) + 1, basic.size()]) if (drill and basic.has(id) and not big) else (("TUTORIAL  ·  %s" % c.get("en", "")) if id == "drill_end" else ("NEW  ·  %s" % c.get("en", "")))
	UI.en(hud, font, tp + Vector2(0, 14), en, 10, Color(0.6, 0.63, 0.66, a) if v3 else gold, 2.5)
	UI.text(hud, font, tp + Vector2(0, 40), str(c.get("title", "")), 20 if not big else 24, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, a))
	var asc: float = font.get_ascent(UI.fs(fsz))
	for i in lines.size():
		hud.draw_string(font, Vector2(tp.x, tp.y + 52.0 + asc + i * lh), UI.Loc.s(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(fsz), Color(0.85, 0.93, 0.95, a))
	# 做完条件 / 进度
	var hy: float = tp.y + 52.0 + lines.size() * lh + 10.0
	var hint: String = _hint_of(id)
	if live and not big:
		if hint != "":
			var pulse: float = 0.6 + 0.4 * sin(t * 5.0)
			hud.draw_circle(Vector2(tp.x + 4.0, hy + 7.0), 3.5, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, pulse * a))
			UI.text(hud, font, Vector2(tp.x + 14.0, hy + 13.0), hint, 13, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, a))
			if id == "move":
				var bw: float = minf(120.0, tx_w - 110.0)
				var br := Rect2(Vector2(tp.x + tx_w - bw, hy + 4.0), Vector2(bw, 5.0))
				hud.draw_rect(br, Color(1, 1, 1, 0.12 * a))
				hud.draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(moved / MOVE_NEED, 0.0, 1.0), br.size.y)), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, a))
		else:
			var left: float = clampf(1.0 - cur_t / INFO_SECS, 0.0, 1.0)
			hud.draw_rect(Rect2(Vector2(tp.x, hy + 6.0), Vector2(tx_w * left, 2.0)), Color(1, 1, 1, 0.3 * a))
		# 跳过（只跳这一张）；第一次进游戏的演示局不给
		if forced and drill:
			return pr
		var skip_s: String = "跳过演示" if drill else "跳过"
		var sw: float = (58.0 if touch else 46.0) + (28.0 if drill else 0.0)
		var sh: float = 30.0 if touch else 22.0
		skip_rect = Rect2(Vector2(pr.end.x - sw - 10.0, pr.position.y + 8.0), Vector2(sw, sh))
		hud.draw_rect(skip_rect, Color(0.03, 0.04, 0.05, 0.8 * a))
		hud.draw_rect(skip_rect, Color(1, 1, 1, 0.3 * a), false, 1.0)
		var stw: float = font.get_string_size(skip_s, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(12)).x
		hud.draw_string(font, skip_rect.get_center() + Vector2(-stw / 2.0, UI.fs(12) * 0.36), UI.Loc.s(skip_s), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(12), Color(UI.SUB.r, UI.SUB.g, UI.SUB.b, a))
	# 做完：打勾
	if done_k > 0.0:
		var cc: Vector2 = pr.position + Vector2(pr.size.x - 30.0, 26.0)
		var k: float = Demos._e(done_k)
		hud.draw_circle(cc, 13.0 * k, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, a))
		hud.draw_polyline(PackedVector2Array([cc + Vector2(-6, 0) * k, cc + Vector2(-1.5, 5) * k, cc + Vector2(7, -5) * k]), Color(0.04, 0.07, 0.09, a), 2.5)
	return pr


static func _ca(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


## 两角直角刻度（同属性面板 draw_v3 / draw_phone_v3）
func _brackets(r: Rect2, a: float) -> void:
	var tc := Color(1, 1, 1, 0.45 * a)
	g.hud.draw_polyline(PackedVector2Array([r.position + Vector2(0, 12), r.position, r.position + Vector2(12, 0)]), tc, 1.0)
	g.hud.draw_polyline(PackedVector2Array([r.end - Vector2(0, 12), r.end, r.end - Vector2(12, 0)]), tc, 1.0)


## 节标题（同属性面板 _v3_head）：中文标题（Heavy）+ 右侧灰英文小签，下面一道细线 + 左端白短条
func _head_v3(p: Vector2, w: float, cn: String, en: String, fs: int, cfs: float, a: float, cap_max := -1.0, rows := {}) -> void:
	var v2 = g.hud_view.v2
	if not rows.is_empty():   # 外文标题折了行（_title_loc）：细线跟着往下，英文小签只在一行时画
		UI.draw_rows(g.hud, UI.name_font(g.font), p + Vector2(1, 1 + float(rows.dy)), rows, Color(v2.SHADOW, v2.SHADOW.a * a))
		UI.draw_rows(g.hud, UI.name_font(g.font), p + Vector2(0, float(rows.dy)), rows, _ca(W3, a))
		if rows.lines.size() == 1 and _cap_w(en, cfs, 1.6) <= (cap_max if cap_max >= 0.0 else w) - rows.w - 10.0:
			v2.cap(Vector2(p.x + rows.w + 10.0, p.y - 1.0), en, cfs, _ca(G3, a), 1.6)
		p.y += float(rows.th)
		g.hud.draw_rect(Rect2(p.x, p.y + 8.0, w, 1), Color(1, 1, 1, 0.2 * a))
		g.hud.draw_rect(Rect2(p.x, p.y + 7.5, 18, 2), _ca(W3, a))
		return
	v2.txt(p, cn, fs, _ca(W3, a), HORIZONTAL_ALIGNMENT_LEFT, -1.0, UI.name_font(g.font))
	if en != "" and cap_max >= 0.0 and _cap_w(en, cfs, 1.6) > cap_max - v2.twidth(cn, fs) - 10.0:
		en = ""   # 右上角有「跳过」：英文小签放不下就不画（手机卡窄）
	if en != "":
		v2.cap(Vector2(p.x + v2.twidth(cn, fs) + 10.0, p.y - 1.0), en, cfs, _ca(G3, a), 1.6)
	g.hud.draw_rect(Rect2(p.x, p.y + 8.0, w, 1), Color(1, 1, 1, 0.2 * a))
	g.hud.draw_rect(Rect2(p.x, p.y + 7.5, 18, 2), _ca(W3, a))


## 外文卡片标题（docs/276 §16.7）：先放在「跳过」键左边（room，最多两行），放不下就从「跳过」键下面起用整栏的宽（full，最多三行）。
## 返回 rows_px 的结果 + dy（整体下移）、th（比一行标题多占的高）
func _title_loc(cn: String, fs: int, room: float, full: float, drop: float) -> Dictionary:
	var f: Font = UI.name_font(g.font)
	var r := UI.fit_rows(f, cn, fs, room, 2, int(ceil(fs * 0.85))).duplicate()
	r.dy = 0.0
	if not r.fit or r.get("cut", false):   # cut：日文「移動」两个字各占一行，也算放不下
		r = UI.fit_rows(f, cn, fs, full, 3, 13).duplicate()
		r.dy = drop if room < full else 0.0
	r.th = (r.lines.size() - 1) * float(r.lh) + float(r.dy)
	return r


## hud_v2.cap 的宽度（同一套逐字量法）
func _cap_w(s: String, size: float, sp: float) -> float:
	s = UI.Loc.s(s)   # 本地化（docs/276 §10）：逐字画之前整串查表
	var f: Font = UI.latin(true)
	var w := 0.0
	for ch in s:
		w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size))).x + sp
	return w - sp


## 细线进度条（同属性面板 _v3_hair）
func _hair_v3(x: float, y: float, w: float, frac: float, col: Color, a: float) -> void:
	g.hud.draw_rect(Rect2(x, y, w, 1.6), Color(1, 1, 1, 0.16 * a))
	g.hud.draw_rect(Rect2(x, y - 0.8, w * clampf(frac, 0.0, 1.0), 3.2), _ca(col, a))


## v3 卡片：几何与行为同 _card（左演示、右文字，窄屏上下排；做完条件 / 进度 / 跳过 / 打勾），只换画法
func _card_v3(id: String, frame: Rect2, t: float, a: float, done_k: float, live: bool, touch: bool, big: bool) -> Rect2:
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var v2 = g.hud_view.v2
	var c := card(id)
	var w: float = frame.size.x
	var stacked: bool = w < 380.0
	var pad: float = 12.0 if not big else 24.0
	var dw: float = (w - pad * 2.0) if stacked else (w * (0.44 if big else 0.4))
	var dh: float = dw * 0.6
	var tx_w: float = (w - pad * 2.0) if stacked else (w - dw - pad * 3.0)
	var fsz: int = 15 if not big else 18
	var tfs: int = (22 if touch else 18) if not big else 24   # 标题：手机同手机属性面板名字一级（24 / 22），桌面同节标题放大一级
	var cfs: float = 7.5 if touch else 6.5                  # 英文小签：同各自属性面板
	var lines: PackedStringArray = UI.wrap_lines(font, text_of(id, touch), fsz, tx_w)
	var lh: float = font.get_height(UI.fs(fsz)) + 3.0
	var head_h: float = 46.0 if touch else 42.0
	var skip_s: String = "跳过演示" if drill else "跳过"
	var sfs: int = 13 if touch else 12
	var skw: float = (58.0 if touch else 46.0) + (28.0 if drill else 0.0)   # 「跳过」键的宽
	var trw := {}
	var hrw := {}
	if UI.Loc.on():   # 外文：标题 / 提示折行，卡跟着加高；「跳过」键按译文放宽
		skw = maxf(skw, v2.twidth(skip_s, sfs) + 16.0)
		var has_skip: bool = live and not big and not (forced and drill)
		trw = _title_loc(str(c.get("title", "")), tfs, tx_w - (skw + 10.0 if has_skip and not stacked else 0.0), tx_w, 31.0 if touch else 22.0)
		head_h += float(trw.th)
		if live and not big and _hint_of(id) != "":
			hrw = UI.fit_rows(font, _hint_of(id), 13, tx_w - 14.0, 2)
	var below := PackedStringArray()   # 外文正文长：演示框旁边排不下的几行接到框下面，用整张卡的宽，卡不往屏幕外长（docs/276 §16.7）
	var by := 0.0                      # 框下面那段的顶边（相对卡片顶边）
	if UI.Loc.on() and not stacked and not big and head_h + lines.size() * lh + 30.0 > dh + pad:
		var n1: int = clampi(int(floor((dh + 10.0 - head_h) / lh)), 0, lines.size())
		var src: String = UI.Loc.s(text_of(id, touch))
		var at := 0
		for i in n1:
			var q: int = src.find(lines[i], at)
			if q < 0:
				at = -1
				break
			at = q + lines[i].length()
		if at >= 0 and lines.size() - n1 > 1:
			below = UI.wrap_px(font, src.substr(at).strip_edges(), UI.fs(fsz), w - pad * 2.0)
			lines = lines.slice(0, n1)
			by = maxf(pad - 2.0 + head_h + n1 * lh, pad + dh + 8.0)
	if not below.is_empty() and live and _hint_of(id) != "":
		hrw = UI.fit_rows(font, _hint_of(id), 13, w - pad * 2.0 - 14.0, 2)
	var text_h: float = head_h + lines.size() * lh + 30.0 + ((hrw.lines.size() - 1) * float(hrw.lh) if not hrw.is_empty() else 0.0)
	var h: float = (pad + dh + 12.0 + text_h) if stacked else maxf(dh + pad * 2.0, text_h + pad)
	if not below.is_empty():
		h = by + below.size() * lh + 32.0 + ((hrw.lines.size() - 1) * float(hrw.lh) if not hrw.is_empty() else 0.0)
	var pr := Rect2(frame.position, Vector2(w, h))
	hud.draw_rect(pr, Color(0.008, 0.012, 0.018, 0.92 * a))
	_brackets(pr, a)
	var dr := Rect2(pr.position + Vector2(pad, pad), Vector2(dw, dh))
	if a > 0.6:
		Demos.draw(hud, id, dr, t, _ctx())
	hud.draw_rect(dr.grow(1.0), Color(1, 1, 1, 0.2 * a), false, 1.0)   # 演示框：细框（同属性面板分隔线亮度）
	var tp: Vector2 = (dr.position + Vector2(0, dh + 14.0)) if stacked else Vector2(dr.end.x + pad, pr.position.y + pad - 2.0)
	var basic: Array = drill_ids()
	var en: String = ("TUTORIAL  %d / %d" % [basic.find(id) + 1, basic.size()]) if (drill and basic.has(id) and not big) else (("TUTORIAL  ·  %s" % c.get("en", "")) if id == "drill_end" else ("NEW  ·  %s" % c.get("en", "")))
	var sk_w: float = 0.0
	if live and not big and not (forced and drill):
		sk_w = skw + 12.0
	_head_v3(tp + Vector2(0, 20.0 if touch else 18.0), tx_w if stacked else (pr.end.x - pad - tp.x), str(c.get("title", "")), en, tfs, cfs, a, (pr.end.x - 10.0 - sk_w - tp.x) if sk_w > 0.0 else -1.0, trw)
	var asc: float = font.get_ascent(UI.fs(fsz))
	for i in lines.size():
		hud.draw_string(font, Vector2(tp.x, tp.y + head_h + asc + i * lh), UI.Loc.s(lines[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(fsz), _ca(W3, 0.9 * a))
	for i in below.size():
		hud.draw_string(font, Vector2(pr.position.x + pad, pr.position.y + by + asc + i * lh), below[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(fsz), _ca(W3, 0.9 * a))
	# 做完条件 / 进度
	var hy: float = tp.y + head_h + lines.size() * lh + 10.0
	if not below.is_empty():
		hy = pr.position.y + by + below.size() * lh + 10.0
		tp.x = pr.position.x + pad
		tx_w = w - pad * 2.0
	var hint: String = _hint_of(id)
	if live and not big:
		if hint != "":
			var pulse: float = 0.6 + 0.4 * sin(t * 5.0)
			hud.draw_rect(Rect2(Vector2(tp.x, hy + 3.0), Vector2(6, 6)), _ca(UI.CYAN, pulse * a))   # 方点（指挥台没有圆点）
			if not hrw.is_empty():
				UI.draw_rows(hud, font, Vector2(tp.x + 14.0, hy + 13.0), hrw, _ca(UI.CYAN, a))
			else:
				UI.text(hud, font, Vector2(tp.x + 14.0, hy + 13.0), hint, 13, _ca(UI.CYAN, a))
			if id == "move":
				var bw: float = minf(120.0, tx_w - 110.0)
				if not hrw.is_empty():
					bw = clampf(tx_w - 14.0 - hrw.w - 12.0, 24.0, 120.0)
				_hair_v3(tp.x + tx_w - bw, hy + 7.0, bw, moved / MOVE_NEED, UI.CYAN, a)
		else:
			var left: float = clampf(1.0 - cur_t / INFO_SECS, 0.0, 1.0)
			_hair_v3(tp.x, hy + 7.0, tx_w, left, W3, 0.55 * a)
		# 跳过（只跳这一张）；第一次进游戏的演示局不给
		if forced and drill:
			return pr
		var sw: float = sk_w - 12.0
		var sh: float = 30.0 if touch else 22.0
		skip_rect = Rect2(Vector2(pr.end.x - sw - 10.0, pr.position.y + 8.0), Vector2(sw, sh))
		hud.draw_rect(skip_rect, Color(0.02, 0.03, 0.05, 0.92 * a))   # 同属性面板等级牌：深底 + 35% 白框
		hud.draw_rect(skip_rect, Color(1, 1, 1, 0.35 * a), false, 1.0)
		v2.txt(Vector2(skip_rect.position.x, skip_rect.get_center().y + UI.fs(sfs) * 0.36), skip_s, sfs, _ca(G3, a), HORIZONTAL_ALIGNMENT_CENTER, skip_rect.size.x)
	# 做完：打勾（青方块 + 勾，同指挥台「可用」色）
	if done_k > 0.0:
		var cc: Vector2 = pr.position + Vector2(pr.size.x - 30.0, 26.0)
		var k: float = Demos._e(done_k)
		hud.draw_rect(Rect2(cc - Vector2(12, 12) * k, Vector2(24, 24) * k), _ca(UI.CYAN, a))
		hud.draw_polyline(PackedVector2Array([cc + Vector2(-6, 0) * k, cc + Vector2(-1.5, 5) * k, cc + Vector2(7, -5) * k]), Color(0.04, 0.07, 0.09, a), 2.5)
	return pr


## v3 问题框：几何同 _draw_ask，只换画法
func _draw_ask_v3(vs: Vector2) -> void:
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var ask: Dictionary = _ask_data()
	var opts: Array = _ask_opts()
	var e: float = Demos._e(clampf(ask_t / 0.3, 0.0, 1.0))
	var touch: bool = g.touch != null and g.touch.active
	hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.008, 0.012, 0.018, 0.72 * e))
	var w: float = minf(vs.x - 32.0, 560.0)
	var oh: float = 64.0 if touch else 56.0
	var subs: Array = []   # 外文说明长：折两行，每个选项加高（docs/276 §16.7）
	if UI.Loc.on():
		subs = opts.map(func(o): return UI.fit_rows(font, str(o[1]), 12, w - 64.0 - (50.0 if not touch else 18.0) - 10.0, 2))
		if subs.any(func(f): return f.lines.size() > 1):
			oh += 10.0
	var h: float = 150.0 + opts.size() * (oh + 10.0) + 20.0
	var pr := Rect2(Vector2((vs.x - w) / 2.0, (vs.y - h) / 2.0 + (1.0 - e) * 24.0), Vector2(w, h))
	hud.draw_rect(pr, Color(0.008, 0.012, 0.018, 0.96 * e))
	_brackets(pr, e)
	_head_v3(pr.position + Vector2(32, 60), w - 64.0, str(ask.get("title", "")), str(ask.get("en", "")), 24 if touch else 22, 7.5 if touch else 6.5, e)
	if UI.Loc.on():
		UI.text_w(hud, font, pr.position + Vector2(32, 106), str(ask.get("q", "")), 17, _ca(W3, 0.85 * e), w - 64.0, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		UI.text(hud, font, pr.position + Vector2(32, 106), str(ask.get("q", "")), 17, _ca(W3, 0.85 * e))
	ask_rects = []
	for i in opts.size():
		var r := Rect2(pr.position + Vector2(32, 134 + i * (oh + 10.0)), Vector2(w - 64.0, oh))
		ask_rects.append(r)
		var hot: bool = i == ask_sel
		if hot:   # 选中：青框 + 淡青底 + 左青竖条（同属性面板页签当前项用青）
			hud.draw_rect(r, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.12 * e))
			hud.draw_rect(r, _ca(UI.CYAN, e), false, 1.0)
			hud.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), _ca(UI.CYAN, e))
		else:
			hud.draw_rect(r, Color(1, 1, 1, 0.03 * e))
			hud.draw_rect(r, Color(1, 1, 1, 0.2 * e), false, 1.0)
		var fg: Color = _ca(W3, e)
		var sub: Color = _ca(G3, e)
		if not touch:
			UI.keycap(hud, font, r.position + Vector2(14, oh / 2.0 - 18.0), str(i + 1), _ca(UI.CYAN, e) if hot else fg, 11)
		var x0: float = 50.0 if not touch else 18.0
		if not subs.is_empty():
			var two: float = (subs[i].lines.size() - 1) * float(subs[i].lh) / 2.0
			UI.text_w(hud, font, r.position + Vector2(x0, oh / 2.0 - 3.0 - two), str(opts[i][0]), 18, fg, r.size.x - x0 - 10.0, HORIZONTAL_ALIGNMENT_LEFT)
			UI.draw_rows(hud, font, r.position + Vector2(x0, oh / 2.0 + 17.0 - two), subs[i], sub)
			continue
		UI.text(hud, font, r.position + Vector2(x0, oh / 2.0 - 3.0), str(opts[i][0]), 18, fg)
		UI.text(hud, font, r.position + Vector2(x0, oh / 2.0 + 17.0), str(opts[i][1]), 12, sub)


## 模态（state INTRO，intro.draw 转进来）：问题框 / 演示图鉴
func draw_modal(vs: Vector2) -> void:
	if end_on:
		_draw_end(vs)
	elif ask_on:
		_draw_ask(vs)
	elif view_on:
		_draw_view(vs)


func _draw_ask(vs: Vector2) -> void:
	if g.hud_view.v3 != null and g.hud_view.v3.on():
		_draw_ask_v3(vs)
		return
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var ask: Dictionary = _ask_data()
	var opts: Array = _ask_opts()
	var e: float = Demos._e(clampf(ask_t / 0.3, 0.0, 1.0))
	var touch: bool = g.touch != null and g.touch.active
	hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.02, 0.04, 0.72 * e))
	var w: float = minf(vs.x - 32.0, 560.0)
	var oh: float = 64.0 if touch else 56.0
	var h: float = 150.0 + opts.size() * (oh + 10.0) + 20.0
	var pr := Rect2(Vector2((vs.x - w) / 2.0, (vs.y - h) / 2.0 + (1.0 - e) * 24.0), Vector2(w, h))
	UI.panel(hud, pr, Color(UI.BG2.r, UI.BG2.g, UI.BG2.b, 0.97 * e), Color(1, 1, 1, 0.16 * e), 14.0, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, e))
	hud.draw_rect(Rect2(pr.position + Vector2(0, 14), Vector2(4, h - 28)), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, e))
	UI.en(hud, font, pr.position + Vector2(32, 38), str(ask.get("en", "")), 11, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, e), 3.0)
	UI.text(hud, font, pr.position + Vector2(32, 72), str(ask.get("title", "")), 24, Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, e))
	UI.text(hud, font, pr.position + Vector2(32, 112), str(ask.get("q", "")), 17, Color(0.85, 0.93, 0.95, e))
	ask_rects = []
	for i in opts.size():
		var r := Rect2(pr.position + Vector2(32, 134 + i * (oh + 10.0)), Vector2(w - 64.0, oh))
		ask_rects.append(r)
		var hot: bool = i == ask_sel
		hud.draw_rect(r, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, (0.95 if hot else 0.0) * e) if hot else Color(0.03, 0.04, 0.05, 0.8 * e))
		hud.draw_rect(r, Color(1, 1, 1, (0.0 if hot else 0.28) * e), false, 1.0)
		var fg := Color(0.04, 0.07, 0.09, e) if hot else Color(UI.TEXT.r, UI.TEXT.g, UI.TEXT.b, e)
		var sub := Color(0.04, 0.07, 0.09, 0.75 * e) if hot else Color(UI.SUB.r, UI.SUB.g, UI.SUB.b, e)
		if not touch:
			UI.keycap(hud, font, r.position + Vector2(14, oh / 2.0 - 18.0), str(i + 1), fg, 11)   # 与标题行居中对齐
		var x0: float = 50.0 if not touch else 18.0
		UI.text(hud, font, r.position + Vector2(x0, oh / 2.0 - 3.0), str(opts[i][0]), 18, fg)
		UI.text(hud, font, r.position + Vector2(x0, oh / 2.0 + 17.0), str(opts[i][1]), 12, sub)


func _draw_view(vs: Vector2) -> void:
	var hud: CanvasItem = g.hud
	var font: Font = g.font
	var touch: bool = g.touch != null and g.touch.active
	hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.02, 0.04, 0.85))
	var ids: Array = all_ids()
	var id: String = ids[clampi(view_i, 0, ids.size() - 1)]
	var w: float = minf(vs.x - 48.0, 860.0)
	var pr: Rect2 = _card(vs, id, Rect2(Vector2((vs.x - w) / 2.0, view_top(vs)), Vector2(w, 0.0)), view_t, 1.0, 0.0, false, touch, true)
	_view_h = pr.size.y
	view_rects = {}
	var by: float = pr.end.y + 18.0
	var bh: float = 44.0 if touch else 34.0
	view_rects["prev"] = Rect2(Vector2(pr.position.x, by), Vector2(110, bh))
	view_rects["next"] = Rect2(Vector2(pr.end.x - 110.0, by), Vector2(110, bh))
	view_rects["close"] = Rect2(Vector2(vs.x / 2.0 - 60.0, by), Vector2(120, bh))
	UI.button(hud, font, view_rects.prev, "‹ 上一张", "outline", false, 14)
	UI.button(hud, font, view_rects.next, "下一张 ›", "outline", false, 14)
	UI.button(hud, font, view_rects.close, UI.Loc.k("contract.close", "关闭"), "primary", false, 14)   # 译表里「关闭」是开关的「关」（Off），关窗口用单独的键（docs/276 §16）
	UI.en(hud, font, Vector2(pr.position.x, pr.position.y - 12.0), "DEMO  %d / %d" % [view_i + 1, ids.size()], 11, UI.CYAN, 3.0)
	if not touch:
		UI.text(hud, font, Vector2(vs.x / 2.0 - 120.0, by + bh + 28.0), "← → 翻页　Esc 关闭", 12, UI.SUB)


var _view_h := 0.0

## 演示图鉴的卡片纵向位置：按上一帧量出的高度垂直居中
func view_top(vs: Vector2) -> float:
	return maxf(40.0, (vs.y - _view_h - 70.0) / 2.0)

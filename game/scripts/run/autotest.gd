extends RefCounted
## 自动测试 / 平衡机器人（docs/29、docs/36）：--autotest / --balance 的逐帧驱动、截图开关、机器人走位与选卡。
## 只在带测试参数启动时运行；正常游戏不经过这里。2026-09-26 从 game.gd 拆出。

const Bal = preload("res://scripts/core/balance.gd")   # data/balance.json 数值旋钮（docs/27）

const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
const D = preload("res://scripts/data.gd")
const UM = preload("res://scripts/ui_motion.gd")
const MotionShot = preload("res://scripts/run/motion_shot.gd")   # --motionshot / --motionrec / --motionperf / --motionpress（docs/62）
static var _tworun_n := 0   # --tworuns：已结束的局数（静态，跨场景）


## 同一进程连开几局（--tworuns = 2；--nruns=<N> 看跨局内存累积，docs/50 §52）
static func _nruns() -> int:
	for a in Cfg.dev_args():
		if a.begins_with("--nruns="):
			return maxi(1, int(a.substr(8)))
	return 2 if Cfg.dev_args().has("--tworuns") else 1
var g: Game
var mshot: MotionShot
var winshot := false
const KILL_TYPES := ["bone", "stone", "offspring", "runner", "floater", "reaper", "spitter", "tracer"]   # --killshot 一行 8 只
const KILL_SHOTS := [-1, 3, 8, 14, 22]   # --killshot 截图帧（相对击杀那一帧；-1 = 击杀前一帧）
var _kill_row: Array = []
var hunt_rec_end := 0  # --huntrec：进寻访结果后又录了几张
var hunt_mode := ""     # --huntrec：当前寻访段与已停留帧数（拉包段点一下自动拉开、揭示段停够再翻下一名）
var hunt_age := 0
var _dash_at: Array = []
var _m3_at := 0.0
var _tab_at := 0.0
var _tab_f := -1
var _spawn_at: Array = []
var _elite_at := -1.0   # --eliteat=秒（docs/249 §5）：-1 = 还没读参数，0 = 不用 / 已触发
var touchtest_p0 := Vector2.ZERO
var bal_done := false
var _mimicscream_done := false
var _lampat_done := false  # --lampat 只生效一次
var zone_out_since := -1.0   # 普通机器人：本次出圈的开始时间（-1 = 在圈内）
var want_dash := false       # 普通机器人：这一帧要冲刺（出圈回圈用；game.gd 在记下移动方向后执行）
var shop_visits := 0
var shop_hold := false   # --shopids：截卡面前机器人不买（docs/240）
var lv_marks := {}
var bosstest := false
var _spawn_hold: Array = []   # --spawnhold 刷出的敌人（只截图用）
var bossintro_kill_at := -1   # --bossintro：登场演完后击杀 Boss 的帧号（之后 90 帧退出）
# --bossmoves=<type>[2][+<搭档>]（docs/95 §12 验收开关）：在主控旁刷出该 Boss（后缀 2 = 二阶段；+搭档 = 接潮组另一具，停在左上不出招），按 bosses/<type>.gd demo_moves 的顺序
# 逐招 force_move，预警进度 60% 截 shot_bossmove_<type>_<招>.png、结算后 8 帧截 _hit.png；全部放完退出
var bm_boss: Dictionary = {}
var ba_boss: Dictionary = {}   # --bossacts（docs/142b §9 逐幕演示 gif）：演示中的 Boss / 搭档 / 下一次过卡点的时刻
var ba_mate: Dictionary = {}
var ba_next := 0.0
var ba_qfull: Array = []         # --qfull：登场后把终结技充满的时刻
var ba_pin := false             # --qpin：队长钉在 Boss 正下方 150
var ba_qpress: Array = []        # --qpress：登场后按 Q 的时刻（游戏时间，升序）
var ba_qheld := false
var ba_p2 := -2.0               # --actsp2：登场后几秒切二阶段血量（-2 = 未读参数，-1 = 没开）
var ba_ft := {"a": [], "b": []}   # --bossacts --perfab：每帧用时（微秒），a = 新画法、b = g.perf_alt 旧画法
var ba_us := 0
var hd_boss: Dictionary = {}   # --hardendemo=<Boss>（11-16 最后一幕硬化对照录像）：演示中的 Boss
var hd_t0 := 0.0
var hd_dead_t := -1.0
var hd_dead_f := 0
var bm_mate: Dictionary = {}   # --bossmoves=<type>[2]+<搭档>：接潮组的搭档（停在主控左上、不出招、不死，供「统一」等两体招式验收）
var bm_list: Array = []
var bm_i := 0
var bm_state := "idle"
var bm_shot := false
var bm_hit_at := 0
var bm_next_t := 0.0
var bm_tag := ""
var choice_wait := 0
var choice_shot := false
var _tabplay_f := -1   # --tabplay：属性栏打开时的渲染帧号
var choice_n := 0   # --choiceshots：每个选卡画面都截一张（shot_choice_<n>.png，干员文字验收）
var trace_last := -1
# --perf（仅测试，开窗口跑 --balance 时用）：按游戏时间分段记真实帧时间、渲染 CPU / GPU 时间与同屏敌人数，
# 结束时打印一行 PERF {...}。注意 --balance 每帧推进 0.066 秒（正常游戏约 0.017 秒），每帧的模拟量偏大，帧时间是偏保守的上界
var perf_on := false
var perf_last := 0
var perf := {}
var perf_prev := {}            # 上一帧的 g.prof 累计（配合 --prof：逐帧分段）
var perf_slow: Array = []      # 慢帧（≥ 33 毫秒）明细，结束时取最慢 25 帧
var perf_kills := 0
var perf_test := 0         # 上一帧采样时的 g.test_us
const A_ = preload("res://scripts/art.gd")
const PlayClockT = preload("res://scripts/run/play_clock.gd")
const Dc = preload("res://scripts/render/declutter.gd")   # 后期降噪预设（--clutterab / --clutterlog 量测，tools/late_clutter.py）
const WallT = preload("res://scripts/core/wall.gd")   # 画面用真实时钟
const IceGrains = preload("res://scripts/render/final_attack_grains.gd")   # --iceab：骑士冰颗粒同局轮换（10-27 骑士特效打磨）
const OutWin = preload("res://scripts/run/outwin_probe.gd")   # --outwin：骑士战输出窗口统计（10-27）
var outwin = null
var perf_upd := 0
var perf_min := false          # --perfmin：按游戏分钟分段（docs/50 §10）
var perf_ab := 0               # --perfab=N：每 N 帧轮换 g.perf_alt，分 /a /b 两桶
var perf_line_buf := PackedStringArray()
var perf_line := false         # --perfline（docs/50 §26.9）：逐帧打印 PF 行（帧时、敌人数、绘制调用、--stackab 掩码），按敌人数分档算帧时曲线
var perf_dump: FileAccess = null   # --perfdump=<路径>：逐帧 CSV（帧时间、各列表长度、--prof 分段）
const PERF_DUMP_KEYS := ["engine", "draw_world", "draw_hud", "draw_fxadd", "draw_fg", "autotest", "pre", "spawn", "grid", "enemies", "squad", "bullets", "ebullets",
	"relic", "misc", "fx", "cleanup", "visuals", "tail", "dw_sorted_entities", "dw_gems", "dw_ground", "dw_mire", "dw_zone", "dw_fx", "dw_bullets", "dw_shadows", "dw_warns_auras", "dw_ebullets_lobs_shocks", "dw_tells_outlines", "dw_snow_tail", "dw_shield_drones"]
# --perfdump 的三段（毫秒）：ph_main 本帧脚本 + 发绘制命令，ph_draw 引擎画（含交换缓冲），ph_wait 画完到下一帧脚本开始（系统事件、别的节点）
var ph_pre := 0
var ph_post := 0
var opticalab := -1           # --opticalab=N（docs/50 §25）：每 N 帧轮换光学观感原型开 / 关；-1 = 还没读参数
var fx1ab := 0                # --fx1ab=N（docs/50 §25.2）：每 N 帧轮换特效处理第 1 步开 / 关（光学观感开着时）
var partab := 0               # --partab=N（docs/136 §2 排查）：每 N 帧轮换光学 GPU 粒子开 / 关（--perf 分 /p1 /p0 两桶）
var matab := 0                # --matab=N：每 N 帧轮换材质颗粒开 / 关（--perf 分 /m1 /m0）
var iceab := 0                # --iceab=N：每 N 帧轮换骑士冰颗粒开 / 关（--perf 分 /i1 /i0）
var advab := 0                # --advab=N（docs/425 §12.31 帧率验收）：每 N 帧把场上可换的杂兵整批换成进阶型 / 换回基础型，同时切 enemy/adv_frac（--perf 分 /a1 /a0）
var adv_on := false
var samiab := 0               # --samiab=N：每 N 帧轮换萨米雪原氛围层 + 软影开 / 关（docs/396 §14；--perf 分 /w1 /w0）
var grainab := 0              # --grainab=N：每 N 帧轮换刀光第四版（粒子）开 / 关（--perf 分 /g1 /g0）
var shdemo_full_t := INF      # --shielddemo：护盾充满的时刻
var bulfxab := 0              # --bulfxab=N：每 N 帧轮换子弹出现 / 消失画面开 / 关（render/bullet_fx.gd；--perf 分 /b1 /b0）
var fxab := 0                 # --fxab=N（docs/398）：每 N 帧在「特效显示」完整档与当前档之间轮换（--perf 分 /fs0 /fsN 两桶量净差）
var fx_alt := false
var tierab := 0               # --tierab=N（docs/50 §25.3）：每 N 帧轮换命中三档 + 近战刀光开 / 关（只轮换 vfx.tier_off，fx/hit_tiers 开关已删）
# --stackab=N:m1,m2,…（docs/50 §26）：每 N 帧换下一个掩码（optical.ab_mask：1 CPU 颗粒 / 2 GPU 粒子 / 4 特效照明 / 8 发光层 / 16 低分辨率层 / 32 整套光学），
# --perf 分 /s<掩码> 桶；切换后 3 帧记进 /sx 不算（低分辨率层重挂、粒子重启）
var stackab := 0
var stack_masks: Array = [0]
var stack_i := 0
var stack_sw := -99
var vfxab := -1               # --vfxab=N（docs/54）：每 N 帧轮换 vfx.p2；-1 = 还没读参数
var vfxdemo := false           # --vfxdemo：按固定时刻强制灯标点燃 / 升级 / 灯火暗淡 / 精英 / 拾取 / 商人（录对照片段用）
var _vd_step := 0
var _vd_beacon = null
var sfx_win_t := 0.0           # --sfxstat 批跑：每 30 秒（局内时间）打印一次各音名的 [请求, 实播] 增量（SFXWIN），查哪个音连发；实播要配 --realtime 才是真实间隔
var sfx_win_prev := {}


## --vfxdemo（docs/54 录像用，只在 --balance 下）：t≥18 在主控旁放 3 片溟痕 + 1 座灯标，20 秒点燃；26 秒升级；
## 31 秒灯火降到 29 + 右侧刷一只精英 + 脚边掉灯油；34 秒商人出现。模拟随机数照常消耗（对照的两边同一套参数，仍逐帧相同）
func _vfx_demo() -> void:
	if not g.balance or g.state != g.S.PLAY:
		return
	if _vd_step == 0 and g.t >= 18.0:
		_vd_step = 1
		var bp: Vector2 = g.ppos + Vector2(90, 0)
		for k in 3:
			var m: Dictionary = g.map.mire_new(bp + Vector2.from_angle(k * 2.1) * 150.0, g.t, false)
			m.r = m.maxr
			m.life = 60.0
			g.mires.append(m)
		_vd_beacon = {"pos": bp, "lit": false, "prog": 0.0, "need": 2.5, "lit_t": -1.0, "count_end": 0.0, "count_max": 0.0, "dead": false,
			"r": 70.0, "clear_r": 260.0, "safe_end": 0.0, "age": 0.0, "out_t": 0.0}
		g.beacons.append(_vd_beacon)
	elif _vd_step == 1 and g.t >= 20.0:
		_vd_step = 2
		if _vd_beacon != null and not _vd_beacon.lit and g.beacon_sys != null:
			g.beacon_sys._light(_vd_beacon)
	elif _vd_step == 2 and g.t >= 26.0:
		_vd_step = 3
		g.pickups.gain_xp(g.xp_need - g.xp + 0.5)
	elif _vd_step == 3 and g.t >= 31.0:
		_vd_step = 4
		g.lamp = 29.0
		g.spawner.spawn_enemy("pocket", g.ppos + Vector2(230, -30))
		g.pickups.drop(g.ppos + Vector2(50, 10), "oil", 10.0)
	elif _vd_step == 4 and g.t >= 34.0:
		_vd_step = 5
		if g.merchant.is_empty():
			g.merchant = {"pos": g.ppos + Vector2(-220, -70), "life": 60.0, "near": false, "purchases": 0}


func _init(game: Game) -> void:
	g = game
	mshot = MotionShot.new(game)


## TRACE 行尾追加字段（10-29，docs/126 R3，docs/36 §3.2）：只读、不碰 rng、不改状态，只在 --balance --trace 下被调用。
## sq = 队友聚合哈希：按编队顺序（squad.ops）对每人 [id, 位置×100 取整, 突击生命 cmd_hp×1000, 三条技力×100, attack_t×1000, fire_t×1000, 普攻冷却 cd×1000（数据干员）, 普攻次数 atk_n] 拼串后取 String.hash
## lamp = 灯火 ×100 取整；nd = 神经损伤哈希（队长这一份：nerve / nerve_lock / nerve_taken_mult / nerve_aura_t；敌人身上没有神经损伤累积，所以不聚合敌人）
## rl = 藏品数
func trace_extra() -> String:
	return " sq=%d lamp=%d nd=%d rl=%d" % [trace_squad_hash(), int(roundf(g.lamp * 100.0)), trace_nerve_hash(), g.relics.size()]


## --parity=N（theme_parity，docs/359）：每 N 帧打印一行 PARITY 快照（按帧不按 g.t，--bosstest 里 g.t 冻结也照样出）。
## 只读、不碰 rng、不改状态；字段按 key=value 排开，tools/theme_parity.py 逐字段比、报第一处分歧。只在 debug 构建的 autotest 里，正式游戏路径零开销。
var parity_every := -1


func parity_line() -> String:
	var eh: PackedStringArray = []
	for e in g.enemies:
		eh.append("%s,%.3f,%.3f,%.3f" % [e.type, e.pos.x, e.pos.y, e.hp])
	var bh: PackedStringArray = []
	for b in g.bosses:
		bh.append("%s:%.2f" % [b.type, b.hp])
	var rl: PackedStringArray = []
	for r in g.relics:
		rl.append(str(r))
	var zone := "%d,%.2f,%.2f,%.2f,%d" % [g.zone_state, g.zone_r, g.zone_c.x, g.zone_c.y, int(g.zone_frozen)]
	var endg := ""
	if g.endg != null:
		endg = "%s/%d/%d/%s/%d" % [g.endg.cur, g.endg.cross_done, g.endg.flipped, g.endg.slot, int(g.endg.frozen)]
	var f := {
		"t": "%.3f" % g.t, "st": g.state, "lv": g.level, "xp": "%.3f" % g.xp, "xpn": "%.2f" % g.xp_need, "k": g.kills,
		"hp": "%.3f" % g.hp, "mhp": "%.2f" % g.max_hp, "lamp": "%.3f" % g.lamp, "lcap": "%.1f" % g.lamp_cap, "thr": g.threat,
		"ing": g.ingots, "n": g.enemies.size(), "eh": ";".join(eh).hash(), "boss": ";".join(bh),
		"rng": "%d/%d/%d/%d/%d" % [g.rng.state, g.rng_spawn.state, g.rng_enemy.state, g.rng_drop.state, g.rng_op.state],
		"pos": "%.3f,%.3f" % [g.ppos.x, g.ppos.y], "rl": ";".join(rl).hash(), "nrl": g.relics.size(), "gr": JSON.stringify(g.growth).hash(),
		"wp": JSON.stringify(g.weapons).hash(), "sq": trace_squad_hash(), "nd": trace_nerve_hash(), "zone": zone,
		"mire": "%d/%.2f/%.3f" % [g.mires.size(), g.next_mire, g.in_mire], "bcn": g.beacons.size(), "eb": g.ebullets.size(),
		"gem": g.gems.size(), "end": g.ending, "endg": endg, "ck": g.choice_kind, "nch": g.choices.size(),
		"plv": g.pending_levelups, "pch": g.pending_chests, "shield": g.shield,
	}
	var parts: PackedStringArray = []
	for k in f:
		parts.append("%s=%s" % [k, str(f[k]).replace(" ", "_")])
	return "PARITY f=%d " % g.at_frames + " ".join(parts)


func trace_squad_hash() -> int:
	var parts: PackedStringArray = []
	for o in g.squad.ops:
		var cdv := int(roundf(float(o.get("cd")) * 1000.0)) if o.get("cd") != null else -1
		var atkn := int(o.get("atk_n")) if o.get("atk_n") != null else -1
		parts.append("%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [o.id, int(roundf(o.pos.x * 100.0)), int(roundf(o.pos.y * 100.0)), int(roundf(o.cmd_hp * 1000.0)),
			int(roundf(o.sp[0] * 100.0)), int(roundf(o.sp[1] * 100.0)), int(roundf(o.sp[2] * 100.0)), int(roundf(o.attack_t * 1000.0)), int(roundf(o.fire_t * 1000.0)), cdv, atkn])
	return ";".join(parts).hash()


func trace_nerve_hash() -> int:
	return ("%d,%d,%d,%d" % [int(roundf(g.nerve * 1000.0)), int(roundf(g.nerve_lock * 1000.0)), int(roundf(g.nerve_taken_mult * 1000.0)), int(roundf(g.nerve_aura_t * 1000.0))]).hash()


## --resultwait=<秒>：结算截图再多等这么久（底栏按钮淡入完，11-01 巡检看按键牌）
var _winrec_f0 := -1


func _ss_wait() -> float:
	for a in Cfg.dev_args():
		if a.begins_with("--resultwait="):
			return float(a.substr(13))
	return 0.0


## --statsshot=<秒>[,dead]（docs/77 实机截图）：机器人照常打到第 <秒> 秒后直接进胜利（结局一）/ 失败结算，
## 依次截 结算面板（多了「作战记录」按钮）→ 作战记录总览动效中（0.3 秒）→ 总览终态 → 主控详情 → 第二名干员详情，
## 存到 --shotdir：shot_stats_result / _motion / _overview / _detail0 / _detail1 / _taken（承伤来源，有数据时）.png，截完退出。无头不截（只走流程）。
## 失败截图可加 cause=corrode@<敌人类型> 或 cause=mire / zone 摆拍击倒者（倒下前补一段扣血记账，只影响击倒者显示）。
var _ss := {}
func _stats_shot() -> bool:
	if _ss.is_empty():
		_ss = {"on": false}
		for a in Cfg.dev_args():
			if a.begins_with("--statsshot="):
				var pp: PackedStringArray = a.substr(12).split(",")
				_ss = {"on": true, "sec": float(pp[0]), "dead": pp.has("dead"), "hold": pp.has("hold"), "phase": 0, "f": 0, "cause": ""}   # hold：停在结算页不截图（帧时记录 --ftrec 用）
				for q in pp:
					if q.begins_with("end="):
						_ss["end"] = q.substr(4)   # end=<结局 id>：看别的结局的结算页
					if q.begins_with("cause="):
						_ss.cause = q.substr(6)   # 截图摆拍：cause=corrode@<敌人类型> / cause=mire —— 倒下前补一段对应的扣血记账（只改击倒者显示）
	if not _ss.on:
		return false
	var shot := func(name: String) -> void:
		if DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_stats_%s.png" % name)
		print("STATSSHOT ", name)
	match int(_ss.phase):
		0:
			if g.state != g.S.PLAY or g.t < float(_ss.sec):
				return false
			if _ss.dead:
				var cz: String = str(_ss.cause)
				if cz == "limit":
					g.timed_out = true   # 危机合约「限时击破」超时判负的结算页截图（击倒者 = 限时击破，run_stats）
				elif cz.begins_with("corrode@"):
					g.telemetry.on_status("corrode", cz.substr(8), 40.0)
					g.telemetry.on_lose(30.0, "corrode")
				elif cz != "":
					g.telemetry.on_status("nerve", "", 5.0)
					g.telemetry.on_lose(30.0, cz)
				g.state = g.S.DEAD
			else:
				g.ending = str(_ss.get("end", "standard"))
				g.endg.cur = g.ending
				g.state = g.S.WIN
			_ss.phase = 1
			_ss.f = 0
		1:
			_ss.f += 1
			if _ss.hold:
				return true
			if g.state_age > (2.6 if _ss.dead else 0.8) + _ss_wait():
				shot.call("result")
				g._do_action("stats")
				_ss.phase = 2
				_ss.t = UM.now()
		2:
			if UM.now() - float(_ss.t) >= 0.3 and not _ss.has("m"):
				_ss["m"] = true
				shot.call("motion")
			if UM.now() - float(_ss.t) >= 1.4 and not _ss.has("o"):
				_ss["o"] = true
				shot.call("overview")
				if Cfg.touch_device():
					g.run_stats.tab = 1   # 手机：再截「藏品」「数据」两页
			if _ss.has("o") and Cfg.touch_device() and g.run_stats.tab == 1 and UM.now() - float(_ss.t) >= 1.8:
				shot.call("tab1")
				g.run_stats.tab = 2
			if _ss.has("o") and Cfg.touch_device() and g.run_stats.tab == 2 and UM.now() - float(_ss.t) >= 2.2:
				shot.call("tab2")
				g.run_stats.tab = 0
			if _ss.has("o") and (not Cfg.touch_device() or UM.now() - float(_ss.t) >= 2.5) and g.run_stats.tab == 0:
				g.run_stats.key(KEY_ENTER)
				_ss.phase = 3
				_ss.t = UM.now()
		3:
			if UM.now() - float(_ss.t) >= 0.9:
				shot.call("detail0")
				if g.run_stats.rows().size() > 1:
					g.run_stats.key(KEY_RIGHT)
				_ss.phase = 4
				_ss.t = UM.now()
		4:
			if UM.now() - float(_ss.t) >= 0.9:
				shot.call("detail1")
				_ss.phase = 5
				_ss.t = UM.now()
				if g.run_stats.has_taken():   # 承伤来源（11-01）：桌面 V 键进页，手机总览第四页
					g.run_stats.page = 0
					if Cfg.touch_device():
						g.run_stats.tab = 3
					else:
						g.run_stats.key(KEY_V)
		5:
			if UM.now() - float(_ss.t) >= 0.9:
				if g.run_stats.has_taken():
					shot.call("taken")
				var m: Dictionary = g.run_stats.model
				print("STATSSHOT_MODEL ", JSON.stringify({"total": m.total, "taken": int(m.leader.taken), "heal": int(m.leader.heal), "heal_src": m.leader.heal_src.map(func(x): return [x.name, int(x.v)]), "taken_src": m.leader.taken_src.map(func(x): return [x.name, int(x.v)]), "hp": [int(g.hp), int(g.max_hp)], "floor": g.floor_hits, "hits": g.telemetry.hits, "rows": m.rows.map(func(r): return [r.key, int(r.dmg), r.pct, r.kills, r.casts, snappedf(r.join_t, 1)])}))
				g.get_tree().quit()
				_ss.phase = 6
	return true


## 平衡机器人选卡（docs/27 §6）：像一个「懂玩」的玩家——优先干员深度 / 技能卡，早期见招募就招，
## 被动按 data/balance.json bot.growth_weights 加权，填充卡只在没得选时拿；--botrandom 退回纯随机
func bot_pick() -> int:
	if g.choices.is_empty():
		return 0
	if g.choice_kind == "mech" and g.mech(str(g.choices[0].get("mech", ""))) != null:
		return g.mech(str(g.choices[0].get("mech", ""))).choice_bot()   # 主题机制面板（萨米密文板）
	if g.choice_kind in ["cross", "event"] and g.endg.route != "" and g.endg.deck_cfg.has("bot_routes"):
		return g.endg.bot_choice()   # 萨米指定了 --route：翻节点卡和事件按结局路线走（docs/410 §5）；水月的批跑口径不变
	if g.choice_kind == "swap":
		return g.progression.auto_swap_pick()   # 更换队友画面（bot/swap 缺省 0 = 不替换）
	if g.choice_kind == "branch":
		return g.progression.auto_branch_pick()   # 培养路线二选一：固定路线（character.bot_route），不取随机数
	# 满员招募卡（更换队友）：bot/swap 关时不进候选，其余选法照旧；下标映射回 g.choices
	var idx: Array = g.progression.auto_choices()
	if idx.size() < g.choices.size():
		var keep: Array = g.choices
		g.choices = idx.map(func(k): return keep[k])
		var sub_i: int = _bot_pick_inner()
		g.choices = keep
		return int(idx[clampi(sub_i, 0, idx.size() - 1)])
	return _bot_pick_inner()


func _bot_pick_inner() -> int:
	if g.bot != null:
		var bp: int = g.bot.pick(g.choices)
		if bp >= 0:
			return bp
	if Cfg.dev_args().has("--botrandom"):
		return g.rng.randi() % g.choices.size()
	var W: Dictionary = Bal.sec("bot/weights")
	var GW: Dictionary = Bal.sec("bot/growth_weights")
	var early_recruit: int = Bal.vi("bot/prefer_recruit_before", 8)
	var ws: Array = []
	var total := 0.0
	for c in g.choices:
		var w: float = float(W.get(c.get("kind", ""), 1.0))
		if c.kind == "recruit" and g.level < early_recruit:
			w = 100.0
		elif c.kind == "growth":
			w *= float(GW.get(c.get("id", ""), 1.0))
		elif c.kind == "prog" and int(c.get("elite", 0)) > 0:
			w *= 1.5   # 精英化卡：解锁技能与天赋，价值最高
		ws.append(w)
		total += w
	var r := g.rng.randf() * total
	for i in ws.size():
		r -= ws[i]
		if r <= 0.0:
			return i
	return ws.size() - 1


## --knightshots（结局二终局验收，10-14；配 --balance --relics=222）：骑士开始走向黑潮中心后 24 帧截 shot_knight_walk.png，
## 入潮演出中截 shot_knight_sink.png，消失后 12 帧截 shot_knight_hud.png（HUD 灰格），最终 Boss 出现后 30 帧截 shot_knight_boss.png，
## 150 帧截 shot_knight_boss2.png 并退出。无头不截（只走流程）。
## 镜头一瞥开着时（缺省，game.camera_glance）：不用 view_override，截图按一瞥的节奏（--fixed-fps 60：0.35 秒去 + 0.6 秒停 + 0.35 秒回 = 78 帧）——
## sink（入潮 +24 帧，镜头停在圈心）、hud（+48 帧，仍在圈心）、sink_back（+90 帧，镜头已回到队长）、boss（+30 帧，圈心）、boss_back（+90 帧，队长）。
## 关着时（--bal=render/camera_glance=0）照旧用 view_override 把镜头指过去。
var _ks := {"walk": -1, "sink": -1, "hud": -1, "boss": -1}
func _knight_shots() -> void:
	var shot := func(name: String) -> void:
		if DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_knight_%s.png" % name)
		var kp: Vector2 = g.knight.pos - g.ppos
		var bp: Vector2 = (g.final_boss.pos - g.ppos) if g.final_boss != null else Vector2.INF
		print("KNIGHTSHOT %s t=%.1f knight_off=%s boss_off=%s zone_off=%s cam_off=%s" % [name, g.t, kp.round(), bp.round(), (g.zone_c - g.ppos).round(), (g.cam.position - g.ppos).round()])
	var k = g.knight
	var glance: bool = Bal.vi("render/camera_glance", 1) > 0 and not g.headless_batch
	# 黑潮中心通常在屏幕外（离队长 400–600）：一瞥关着时，入潮演出到灰格截图期间、Boss 登场后，镜头临时看向那里（只动镜头）
	g.view_override = Vector2.INF
	if not glance:
		if (k.alive and k.state == "sink") or (k.submerged and _ks.hud >= 0 and g.at_frames <= _ks.hud + 12):
			g.view_override = k.vanish_pos
		elif _ks.boss >= 0 and g.final_boss != null:
			g.view_override = g.final_boss.pos
	if _ks.walk < 0 and k.alive and k.state == "walk":
		_ks.walk = g.at_frames
	if _ks.walk >= 0 and g.at_frames == _ks.walk + 24:
		shot.call("walk")
	if _ks.sink < 0 and k.alive and k.state == "sink":
		_ks.sink = g.at_frames
	if _ks.sink >= 0 and g.at_frames == _ks.sink + (24 if glance else 7):
		shot.call("sink")
	if glance and _ks.sink >= 0 and g.at_frames == _ks.sink + 90:
		shot.call("sink_back")
	if _ks.hud < 0 and k.submerged:
		_ks.hud = g.at_frames
	if _ks.hud >= 0 and g.at_frames == _ks.hud + 12:
		shot.call("hud")
	if _ks.boss < 0 and g.final_boss != null and g.final_boss.type == "knight_boss":
		_ks.boss = g.at_frames
	if _ks.boss >= 0 and g.at_frames == _ks.boss + 30:
		shot.call("boss")
	if glance and _ks.boss >= 0 and g.at_frames == _ks.boss + 90:
		shot.call("boss_back")
	if _ks.boss >= 0 and g.at_frames == _ks.boss + 150:
		shot.call("boss2")   # Boss 登场演出过后，看得见 Boss 本体与场地
		g.get_tree().quit()


## --recframes=<起始秒>,<帧数>（docs/50 §10 顿帧前后对照录像，配 --playclock --fixed-fps 30）：游戏时间过了起始秒后连存 N 帧
## rec_<帧>.png 到 --shotdir（--recintro：新手引导问题框打开时也录，docs/219 §6 录片）；--legacyfeel：整局用旧的切步与顿帧规则（g.perf_alt + PlayClock.test_legacy）
var _grantat_done := false
var _downat_done := false
var _rec_t0 := -2.0
var _rec_left := 0
var _rec_sfx0 := {}
var _rec_f0 := 0               # --sfxtrace：第一张录屏帧的渲染帧号
var _rec_music: Array = []     # --sfxtrace：每张录屏帧的配乐采样 [帧号, 低通截止 Hz, [[曲目文件, 音量 dB, 播放位置秒], …]]（tools/ult_rec.py --sfx 离线混配乐）
var _rec_i := 0
var _rec_dumped := false   # 录屏中途结束时已补打 SFXTRACE
var _rec_stride := -1   # --recstride=N（量测）：录像每 N 帧存一张
## --breakloop=<周期秒>:<持续秒>（仅测试，录像用）：每过一个周期给所有活着的 Boss 开一次破绽窗口（combat.start_break），看 / 听「打在破绽上」（break_hit）
var _brk_next := -1.0
var _brk_period := 0.0
var _brk_dur := 0.0
func _breakloop_step() -> void:
	if _brk_next == -1.0:
		_brk_next = -2.0
		for a in Cfg.dev_args():
			if a.begins_with("--breakloop="):
				var p: PackedStringArray = a.substr(12).split(":")
				_brk_period = float(p[0])
				_brk_dur = float(p[1])
				_brk_next = 0.0
	if _brk_next < 0.0 or g.state != g.S.PLAY or g.t < _brk_next:
		return
	_brk_next = g.t + _brk_period
	for e in g.enemies:
		if e.boss and not e.dead:
			g.combat.start_break(e, _brk_dur)


## --pickframes=<帧数>（仅测试，录像用：docs/213 选卡余光演示）：进选卡面板后机器人等这么多渲染帧再选（录屏每帧存图，按真实秒会只剩几帧）；
## 配 --recchoice 让 --recframes 在面板打开时也录
var _pick_ms := -1
var _pick_delay := -1.0
func _pick_wait() -> bool:
	if _pick_delay < 0.0:
		_pick_delay = 0.0
		for a in Cfg.dev_args():
			if a.begins_with("--pickframes="):
				_pick_delay = float(a.substr(13))
	if _pick_delay <= 0.0:
		return false
	if _pick_ms < 0:
		_pick_ms = Engine.get_process_frames()
	if Engine.get_process_frames() - _pick_ms < int(_pick_delay):
		return true
	_pick_ms = -1
	return false


func _rec_step() -> void:
	if _rec_t0 < -1.0:
		_rec_t0 = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--recframes="):
				var p: PackedStringArray = a.substr(12).split(",")
				_rec_t0 = float(p[0])
				_rec_left = int(p[1])
			if a == "--legacyfeel":
				g.perf_alt = true
				PlayClockT.test_legacy = true
	if _rec_t0 >= 0.0 and _rec_left > 0 and g.t >= _rec_t0 and (g.state == g.S.PLAY or (g.state == g.S.CHOICE and Cfg.dev_args().has("--recchoice")) or (g.state == g.S.INTRO and g.onboard.modal() and Cfg.dev_args().has("--recintro")) or (g.state == g.S.STATS and Cfg.dev_args().has("--recstats"))) and DisplayServer.get_name() != "headless":
		if _rec_i == 0 and Cfg.dev_args().has("--sfxtrace"):
			Sfx.trace_on = true   # --sfxtrace：录屏配音（测试局照样静音）：记下每次真正放出的音效，结束时打印 SFXTRACE，离线混音合进 mp4（tools/exu_sync_rec.py）
			_rec_f0 = Engine.get_process_frames()
			_rec_sfx0 = Sfx.sfx_by.duplicate(true)   # 配 --sfxstat：录像这段里各音名的 [请求, 实播, 合并, 丢弃, 降音量] 增量，结束时打印 SFXREQ
		if Sfx.trace_on:   # 配乐只读采样：正在放的 Music 总线播放器（各层 / 叠加乐句）+ 低通（终结技冲击压低配乐）
			var ms: Array = []
			for c in Sfx.get_children():
				if c is AudioStreamPlayer and c.bus == "Music" and c.playing and c.stream != null:
					ms.append([c.stream.resource_path, c.volume_db, c.get_playback_position()])
			_rec_music.append([Engine.get_process_frames(), Sfx.music_lp.cutoff_hz, ms])
		if _rec_stride < 0:
			_rec_stride = 1
			for a in Cfg.dev_args():
				if a.begins_with("--recstride="):
					_rec_stride = maxi(1, int(a.substr(12)))   # 量测（docs/221 分层像素比较）：每 N 帧存一张，帧号照连续记
		if _rec_i % _rec_stride == 0:
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/rec_%05d.png" % _rec_i)
			if Cfg.dev_args().has("--recpos"):
				var lp: Vector2 = g.get_viewport().get_canvas_transform() * g.ppos
				print("RECPOS %d %.1f %.1f %d" % [_rec_i, lp.x, lp.y, g.get_viewport().get_visible_rect().size.x])   # 队长屏幕坐标（量「队长周围被改色」）
			if Cfg.dev_args().has("--clutterlog") and _rec_i % 30 == 0:
				_clutter_log()   # 同步录屏统计；只读状态，不增加截图
		_rec_i += 1
		_rec_left -= 1
		if _rec_left == 0:
			if Sfx.trace_on:
				print("SFXTRACE " + JSON.stringify({"frame0": _rec_f0, "trace": Sfx.trace}))
				var buses := {}
				for bn in ["Music", "SFX", "Voice"]:
					var bi := AudioServer.get_bus_index(bn)
					buses[bn] = AudioServer.get_bus_volume_db(bi) if bi >= 0 else 0.0
				print("MUSTRACE " + JSON.stringify({"buses": buses, "frames": _rec_music}))
				var dq := {}
				for n in Sfx.sfx_by:
					var b: Array = _rec_sfx0.get(n, [0, 0, 0, 0, 0])
					var d: Array = []
					for i in 5:
						d.append(int(Sfx.sfx_by[n][i]) - int(b[i]))
					if d[0] > 0:
						dq[n] = d
				print("SFXREQ " + JSON.stringify(dq))
			g.get_tree().quit()
	# 录到一半局面离开可录状态（打赢进胜利 / 结算）：音效记录补打一次，录屏混音照样有声（tools/harden_rec.py 普通构筑整局）
	if _rec_i > 0 and _rec_left > 0 and Sfx.trace_on and not _rec_dumped and g.state in [g.S.WIN, g.S.DEAD, g.S.STATS]:
		_rec_dumped = true
		print("SFXTRACE " + JSON.stringify({"frame0": _rec_f0, "trace": Sfx.trace}))


## --camlog=<起始秒>（docs/139 画面眩晕排查，仅测试）：游戏时间过了起始秒后每帧打印一行 CAMLOG：镜头位置 / 偏移、
## 画布变换原点（窗口像素）、镜头缩放、低分辨率贴图位置、本帧是否顿帧、正在后坐 / 形变的敌人数、敌人总数；
## --nohitstop：整局关命中顿帧（同设置「命中顿帧」关）
var _camlog_t0 := -2.0
func _camlog_step() -> void:
	if _camlog_t0 < -1.0:
		_camlog_t0 = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--camlog="):
				_camlog_t0 = float(a.substr(9))
			if a == "--nohitstop":
				Cfg.hitstop = false
			if a.begins_with("--perfdump=") and DisplayServer.get_name() != "headless":
				var sc: int = DisplayServer.window_get_current_screen()
				print("SCREEN idx=%d refresh=%.2f size=%s win=%s vsync=%d max_fps=%d" % [sc, DisplayServer.screen_get_refresh_rate(sc), str(DisplayServer.screen_get_size(sc)),
					str(DisplayServer.window_get_size()), DisplayServer.window_get_vsync_mode(), Engine.max_fps])
	if _camlog_t0 < 0.0 or g.t < _camlog_t0 or g.state != g.S.PLAY or g.cam == null:
		return
	var vp: Viewport = g.get_viewport()
	var xf: Transform2D = vp.get_final_transform() * vp.get_canvas_transform()
	var nrc := 0
	var nsq := 0
	for e in g.enemies:
		var rt: float = float(e.get("rc_t", g.world.rc_t))
		if g.t - float(e.get("rc_at", -99.0)) < rt:
			nrc += 1
		if float(e.get("squash", 0.0)) > 0.0:
			nsq += 1
	var lr: Vector2 = g.optical.lo_rect.position if g.optical != null and g.optical.lo_rect != null and g.optical_lo else Vector2.ZERO
	print("CAMLOG %d %.4f %.1f %.1f %.1f %.1f %.3f %.3f %.4f %.3f %.3f %d %d %d %d %.1f %.1f" % [Engine.get_process_frames(), g.t, g.cam.position.x, g.cam.position.y,
		g.cam.offset.x, g.cam.offset.y, xf.origin.x, xf.origin.y, xf.x.x, lr.x, lr.y, 1 if (g.hitstop > 0.0 and Cfg.hitstop) else 0, nrc, nsq, g.enemies.size(), g.ppos.x, g.ppos.y])


## --flashrec=<起始秒>,<帧数>[,<宽>]（docs/137 Boss 频闪测量，配 --balance --realtime --fixed-fps 30）：游戏时间过了起始秒后每帧
## 存一张缩到 <宽>（缺省 480）的 fr_<帧>.png 到 --shotdir，并在同目录 flashrec.csv 记同一帧的画面状态（Boss 白闪 / 阶段 / 茧、
## 震屏、全屏闪光、顿帧、命中星、预警数、登场演出），tools/boss_flash_measure.py 统计亮度跳变。
## --flashspawn=<boss>[2|_cocoon]：第 20 帧在主控旁刷出该 Boss（二阶段加 2，同 --bosstest；paranoia_cocoon 直接结茧），但时间照常走、自测不扣 Boss 血；加 --flasharena 同正式登场冻结最终 Boss 场地
var _fr_t0 := -2.0
var _fr_left := 0
var _fr_w := 480
var _fr_i := 0
var _fr_csv: FileAccess = null
var _fr_spawn := ""
var _fr_spawned := false
var _fr_ring_done := false
var _fr_volley_t := 0.0
func _flashrec_step() -> void:
	if _fr_t0 < -1.0:
		_fr_t0 = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--flashrec="):
				var p: PackedStringArray = a.substr(11).split(",")
				_fr_t0 = float(p[0])
				_fr_left = int(p[1])
				if p.size() > 2:
					_fr_w = int(p[2])
			if a.begins_with("--flashspawn="):
				_fr_spawn = a.substr(13)
	# 带 --rtfrom 时等快进结束再刷（10-27 骑士特效帧时：后期 100 只同屏 + Boss 战），否则照旧第 20 帧
	var fr_due: bool = g.at_frames == 20 if g.rt_from < 0.0 else (not _fr_spawned and g.t >= g.rt_from)
	# --flashdrop：同一时刻在主控右下 / 屏外左上各放一个磁铁（看地图上的磁铁和屏外指针，docs/284）
	if fr_due and Cfg.dev_args().has("--flashdrop"):
		_fr_spawned = true
		g.pickups.drop(g.ppos + Vector2(260, 90), "magnet", 1.0)
		g.pickups.drop(g.ppos + Vector2(-1100, -500), "magnet", 1.0)
	# --flashring=<怪>:<数>,…：同一时刻在主控周围 420 处刷一圈远程杂兵（11-08 敌弹改红对照：画面里要有足够多的杂兵弹）
	if fr_due and not _fr_ring_done:
		for a in Cfg.dev_args():
			if a.begins_with("--flashring="):
				_fr_ring_done = true
				_fr_spawned = true
				var lst: Array = []
				for it in a.substr(12).split(","):
					var kv: PackedStringArray = it.split(":")
					for _i in (int(kv[1]) if kv.size() > 1 else 1):
						lst.append(kv[0])
				for i in lst.size():
					var re: Dictionary = g.spawner.spawn_enemy(lst[i], g.ppos + Vector2.from_angle(TAU * i / lst.size()) * Vector2(420.0, 300.0))
					re.age = 5.0
	if _fr_spawn != "" and fr_due:
		_fr_spawned = true
		var b: Dictionary = g.spawner.spawn_enemy(_fr_spawn.trim_suffix("2").trim_suffix("_cocoon"), g.ppos + Vector2(230, -40))
		b.age = 5.0
		if _fr_spawn.ends_with("2"):
			g.bai.setup_preview_phase2(b)
		if _fr_spawn.ends_with("_cocoon"):
			g.bai.boss(b.type).paranoia_cocoon(b)   # 泡影茧（外壳白闪 +「抵抗」）
		g.bosses.append(b)
		g.boss = b
		if g.final_boss == null and g.spawner.is_final_boss_type(b.type):
			g.final_boss = b
			if Cfg.dev_args().has("--flasharena"):
				g.spawner.enter_arena(b.type)   # 同正式登场冻结最终 Boss 场地（弹幕飞到场边才消失，shot_pool._arena_fly）
	if _fr_spawn != "" and g.at_frames == 25 and Cfg.dev_args().has("--texdump"):
		for k in g.tex.keys():
			var ks := str(k)
			if (ks.begins_with("e_knight") or ks.begins_with("e_paranoia")) and not ks.ends_with("_white") and g.tex[k] != null:
				var wt = g.tex.get(ks + "_white")
				print("TEXDUMP %s %s white=%s same_src=%s" % [ks, g.tex[k].get_size(), wt.get_size() if wt != null else "none", str(wt == A_.white_of(g.tex[k])) if wt != null else "-"])
	# --flashvolley：录像前 1.5 秒起每 0.4 秒从队长周围一圈朝队长打 16 发杂兵弹（普通 / 神经 / 新星 / 漂移体侵蚀弹轮换），
	# 只为对照截图里一定有足够敌弹（11-08 敌弹改红；伤害 0，配 --nodeath）
	if _fr_t0 > 0.0 and _fr_left > 0 and g.t >= _fr_t0 - 1.5 and g.t >= _fr_volley_t and Cfg.dev_args().has("--flashvolley"):
		_fr_volley_t = g.t + 0.4
		var kinds: Array = [["orb", "stone", ""], ["nerve", "floater", ""], ["nova", "stone", ""], ["orb", "skimmer", "proj_skimmer_corrode"]]
		for i in 16:
			var a0: float = TAU * i / 16.0 + g.t * 0.7
			var p0: Vector2 = g.ppos + Vector2.from_angle(a0) * Vector2(520.0, 340.0)
			var kd: Array = kinds[i % kinds.size()]
			var vb := {"pos": p0, "vel": (g.ppos - p0).normalized().rotated(0.35) * 150.0, "dmg": 0.0, "slow": false, "r": 5.0, "life": 4.0,
				"corrode": 0.0, "nerve": 0.0, "true": false, "kind": kd[0], "home": false, "src_type": kd[1], "atk": "法术"}
			if kd[2] != "":
				vb["tex"] = kd[2]
			g.ebullets.append(vb)
	if _fr_t0 < 0.0 or _fr_left <= 0 or g.t < _fr_t0 or DisplayServer.get_name() == "headless":
		return
	if _fr_csv == null:
		_fr_csv = FileAccess.open(g.shot_dir + "/flashrec.csv", FileAccess.WRITE)
		_fr_csv.store_line("i,frame,t,state,boss,hp,phase,cocoon,bflash,shake,gflash,hitstop,hstar,warns,intro,bx,by,br,fx")
	var bb = g.final_boss if g.final_boss != null else (g.bosses[0] if not g.bosses.is_empty() else null)
	if Cfg.dev_args().has("--enemydump") and _fr_i % 10 == 0 and bb != null:
		var near: Array = []
		for e in g.enemies:
			if not e.dead and (e.pos as Vector2).distance_to(bb.pos) < 700.0:
				near.append("%s/%s#%d@%d,%d%s" % [e.type, e.tex, e.id, e.pos.x, e.pos.y, " B" if e.boss else ""])
		print("ENEMYDUMP i=%d %s" % [_fr_i, " ".join(near)])
	var img: Image = g.get_viewport().get_texture().get_image()
	img.resize(_fr_w, int(_fr_w * img.get_height() / float(img.get_width())), Image.INTERPOLATE_BILINEAR)
	img.save_png(g.shot_dir + "/fr_%05d.png" % _fr_i)
	var hs := 0
	for f in g.fx:
		if f.get("kind", "") == "hstar":
			hs += 1
	var vs: Vector2 = g.get_viewport().get_visible_rect().size
	var bs: Vector2 = (g.get_canvas_transform() * (bb.pos as Vector2)) / vs if bb != null else Vector2(-1, -1)
	var brr: float = float(bb.get("r", 0.0)) * g.get_canvas_transform().get_scale().y / vs.y if bb != null else 0.0
	_fr_csv.store_line("%d,%d,%.4f,%d,%s,%.0f,%d,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d,%d,%.4f,%.4f,%.4f,%d" % [_fr_i, g.at_frames, g.t, g.state,
		bb.type if bb != null else "", bb.hp if bb != null else 0.0, int(bb.get("phase", 0)) if bb != null else 0,
		float(bb.get("cocoon_t", 0.0)) if bb != null else 0.0, float(bb.get("flash", 0.0)) if bb != null else 0.0,
		g.shake, g.flash, g.hitstop, hs, g.warns.size(), 0 if g.boss_intro.cur.is_empty() else 1, bs.x, bs.y, brr,
		int(bb.fx) if bb != null else 0])
	_fr_i += 1
	_fr_left -= 1
	if _fr_left == 0:
		_fr_csv.close()
		g.get_tree().quit()


## --bossdup（docs/137 §7，仅测试，可无头）：每秒查一次场上活着的 Boss（g.enemies 里 role = boss 的），
## 不同组（不是接潮搭档）同时在场、或同一种 Boss 出现两只时打印 BOSSDUP t=… [类型#id@位置 …]
var _bd_on := -1
var _bd_last := -1
func _bossdup_step() -> void:
	if _bd_on < 0:
		_bd_on = 1 if Cfg.dev_args().has("--bossdup") else 0
	if _bd_on == 0 or int(g.t) == _bd_last:
		return
	_bd_last = int(g.t)
	var alive: Array = []
	for e in g.enemies:
		if not e.dead and str(D.ENEMIES.get(e.type, {}).get("role", "")) == "boss":
			alive.append(e)
	if alive.size() < 2:
		return
	var types := {}
	var dup := false
	var groups := 0
	for e in alive:
		if types.has(e.type):
			dup = true
		types[e.type] = true
		if e.get("partner") == null or not alive.has(e.partner) or int(e.id) < int(e.partner.id):
			groups += 1
	if dup or groups > 1:
		print("BOSSDUP t=%d %s" % [int(g.t), " ".join(alive.map(func(x): return "%s#%d@%d,%d%s%s" % [x.type, x.id, x.pos.x, x.pos.y, "" if g.bosses.has(x) else "(不在bosses)", "(final)" if is_same(x, g.final_boss) else ""]))])


## --optab=N / --optmask=位 / --optold=位（docs/50 §11，仅测试）：每 N 帧在新 / 旧实现之间轮换 g.opt_old（只在真实步长段轮换）；
## --perf 分 /new /old 两桶
var _optab := -1
var _optmask := 0xffff
func _opt_ab() -> void:
	if _optab < 0:
		_optab = 0
		for a in Cfg.dev_args():
			if a.begins_with("--optab="):
				_optab = int(a.substr(8))
			elif a.begins_with("--optmask="):
				_optmask = int(a.substr(10))
			elif a.begins_with("--optold="):
				g.opt_old = int(a.substr(9))
	if _optab > 0 and g.at_frames % _optab == 0 and g.realtime:
		g.opt_old = 0 if g.opt_old != 0 else _optmask


## 仅用于开发自测：快速模拟一整局，自动选择升级，打印状态后退出
## --cmdat=<秒>,<秒>,…（指挥模式录片 / 复现，docs/114）：游戏时间到这些秒各按一次指挥键（同玩家按 F），切换照常记进 squad.stance_log
var _cmd_at: Array = []
var _cmd_read := false
var _cmd_down_at := -1.0
func _cmd_step() -> void:
	if not _cmd_read:
		_cmd_read = true
		for a in Cfg.dev_args():
			if a.begins_with("--cmddown="):
				_cmd_down_at = float(a.substr(10))
			if a.begins_with("--cmdat="):
				_cmd_at = Array(a.substr(8).split(",")).map(func(x): return float(x))
	if _cmd_down_at >= 0.0 and g.state == g.S.PLAY and g.t >= _cmd_down_at:
		_cmd_down_at = -1.0
		for o in g.squad.ops:   # --cmddown=<秒>（录片用）：到点让全部队友原地倒地，看倒地姿势 / 复活
			if not o.is_leader:
				o.cmd_hp = 0.0
				o.cmd_down = Bal.v("command/revive_secs", 25.0)
				o.cmd_down_age = 0.0
				print("CMD t=%.2f down %s at %.0f,%.0f" % [g.t, o.id, o.pos.x, o.pos.y])
	if not _cmd_at.is_empty() and g.state == g.S.PLAY and g.t >= float(_cmd_at[0]):
		_cmd_at.pop_front()
		g.toggle_command()


## --powerseq（tools/probes/power_web.py，docs/50 §33 发烫代理指标）：按墙钟走 对局 → 暂停 → 对局 → 选卡 → 对局；
## 段名写进 window.__phase 给测量脚本按段记账各进程 CPU 时间，段末打 PF POWER（实际帧率）。暂停 / 选卡段里机器人不动
const PW_SEQ := [["play", 20.0], ["pause", 20.0], ["play2", 3.0], ["choice", 20.0], ["play3", 6.0]]
var _pw := -2
var _pw_t0 := -1
var _pw_fr := 0

func _pw_mark(nm: String) -> void:
	preload("res://scripts/core/frame_rec.gd").mark("pw_" + nm)   # 带 --ftrec 时按段打 PF FTBUSY（每秒忙碌毫秒）
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__phase='%s'" % nm, true)


func _power_step() -> bool:
	if _pw == -2:
		_pw = 0 if Cfg.dev_args().has("--powerseq") else -1
	if _pw < 0:
		return false
	if _pw_t0 < 0:
		if g.state != g.S.PLAY or g.t < 3.0 or (g.rt_from >= 0.0 and g.t < g.rt_from + 2.0):   # 带 --rtfrom：快进完再开始（后期场景）
			return false
		_pw_t0 = Time.get_ticks_msec()
		_pw_fr = Engine.get_frames_drawn()
		g.power_cap = true   # 按玩家的帧率上限跑（批跑缺省不限帧；手机网页自动档 = 30），静止界面降帧也照玩家
		Engine.max_fps = Cfg.effective_max_fps()
		_pw_mark(PW_SEQ[0][0])
	var el: float = (Time.get_ticks_msec() - _pw_t0) / 1000.0
	if el >= float(PW_SEQ[_pw][1]):
		print("PF POWER %s secs=%.1f fps=%.1f max_fps=%d" % [PW_SEQ[_pw][0], el, (Engine.get_frames_drawn() - _pw_fr) / el, Engine.max_fps])
		if PW_SEQ[_pw][0] == "pause":
			g.state = g.S.PLAY
		_pw += 1
		if _pw >= PW_SEQ.size():
			_pw = -1
			_pw_mark("end")
			print("PF FTDONE")
			return true
		_pw_t0 = Time.get_ticks_msec()
		_pw_fr = Engine.get_frames_drawn()
		_pw_mark(PW_SEQ[_pw][0])
	var nm: String = PW_SEQ[_pw][0]
	if nm == "pause" and g.state == g.S.PLAY:
		g.state = g.S.PAUSE
	if nm == "choice" and g.state == g.S.PLAY:
		g.progression.open_levelup()
	return nm == "pause" or nm == "choice"


## --webshot=<对局秒>（tools/probes/shot_web.py，docs/50 §34）：到点后定格（Engine.time_scale = 0，要带 --realtime），window.__shot = 1；
## 不带 --realtime 时按固定步长快进到点（同 seed 两版同一时刻），定格同时把 bal_dt 置 0；之后每帧读 window.__cmd 执行：q:<low|mid|high> 运行中换档（同设置面板：set_quality_mode + apply）、levelup 打开选卡（恢复时间让卡片动效走完）、
## freeze 再定格。测量脚本按顺序截图，同一时刻对比各档镜头 / 清晰度
var _ws := -2.0
func _webshot_step() -> bool:
	if _ws == -2.0:
		_ws = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--webshot="):
				_ws = float(a.substr(10))
	if _ws < 0.0 or not OS.has_feature("web"):
		return false
	if _ws > 0.0:
		if g.state != g.S.PLAY or g.t < _ws:
			return false
		_ws = 0.0
		Engine.time_scale = 0.0
		g.bal_dt = 0.0   # 固定步长快进时（不带 --realtime）模拟步长是 bal_dt，也定住
		JavaScriptBridge.eval("window.__shot=1", true)
		var kinds := {}
		for f in g.fx:
			kinds[f.kind] = int(kinds.get(f.kind, 0)) + 1
		var gpu = g.optical.particles if g.optical != null else null
		print("PF WEBSHOT freeze q=%s grains=%d fx=%d gpu_active=%s kinds=%s" % [Cfg.quality, g.optical.grains.pos.size() if g.optical != null and g.optical.grains != null else -1,
			g.fx.size(), str(gpu.active) if gpu != null else "-", str(kinds)])
	var cmd = JavaScriptBridge.eval("window.__cmd||''", true)
	if cmd is String and cmd != "":
		JavaScriptBridge.eval("window.__cmd=''", true)
		if cmd.begins_with("q:"):
			Cfg.set_quality_mode(cmd.substr(2))
			Cfg.apply()
		elif cmd == "levelup":
			Engine.time_scale = 1.0
			g.progression.open_levelup()
		elif cmd == "freeze":
			Engine.time_scale = 0.0
		print("PF WEBSHOT cmd=%s q=%s zoom=%.3f view_h=%.0f" % [cmd, Cfg.quality, g.cam.zoom.x, g.view_size().y])
	return true


func step() -> void:
	_cdpshot_step()
	_prof_dump()
	g.at_frames += 1
	if Dc.dbg("noparts"):
		WallT.frame = g.at_frames   # 逐像素对照（tools/probes/px_ab.py）：画面时钟按帧数走，两次运行逐帧相同
	if parity_every < 0:
		parity_every = 0
		for a in Cfg.dev_args():
			if a.begins_with("--parity="):
				parity_every = maxi(1, int(a.substr(9)))
	if parity_every > 0 and g.mode == g.Mode.BALANCE and g.at_frames % parity_every == 0:
		print(parity_line())
	if g.ult_bench == null and g.ult != null and g.mode == g.Mode.BALANCE and g.at_frames == 1:
		for a in Cfg.dev_args():
			if a == "--ultbench" or a.begins_with("--ultbench="):
				g.ult_bench = preload("res://scripts/run/ult_bench.gd").new(g, a.substr(11) if a.length() > 10 else "")
	if g.ult_bench != null:
		if Cfg.dev_args().has("--perf"):
			_perf_sample()
		g.ult_bench.step()   # 终结技对齐测试：整局只走测试台（不刷怪、不选卡、机器人不动）
		_opt_ab()     # --optold / --optab：新旧画法对照也能在测试台里做（tools/probes/px_ab.py ult）
		_rec_step()   # 配 --ub_once --recframes=300,N：录第一次放招（测试台把时间拨到 300 秒、静置 60 帧、按下时再拨回 300，所以前 60 张是静置）
		return
	if g.prof_on:   # --prof：同屏敌弹 / 我方子弹峰值（docs/50 §37 子弹系统量测）
		g.prof["peak_ebul"] = maxi(int(g.prof.get("peak_ebul", 0)), g.ebullets.size())
		g.prof["peak_bul"] = maxi(int(g.prof.get("peak_bul", 0)), g.bullets.size())
	if _power_step() or _webshot_step():
		return
	if g.rt_from >= 0.0 and not g.realtime and g.t >= g.rt_from:
		g.realtime = true   # --rtfrom：快进结束，之后按真实步长（--fixed-fps 60 时每帧 1/60 秒）
		preload("res://scripts/core/frame_rec.gd").mark("late")   # 帧时 / 内存记录（--ftrec --memlog）：快进结束那一刻
		print("PF RTFROM t=%.1f" % g.t)   # 网页低配测量（tools/perf_web.py --throttle）：看到这行才开 CPU 节流，快进段不节流
		g.prof.clear()   # --prof 只记快进之后的实时段（docs/50 §37：Boss 弹幕段分段计时）
	if vfxab < 0:
		vfxab = 0
		for a in Cfg.dev_args():
			if a.begins_with("--vfxab="):
				vfxab = int(a.substr(8))
		vfxdemo = Cfg.dev_args().has("--vfxdemo")
		opticalab = 0
		for a in Cfg.dev_args():
			if a.begins_with("--opticalab="):
				opticalab = int(a.substr(12))
			if a.begins_with("--fx1ab="):
				fx1ab = int(a.substr(8))
			if a.begins_with("--tierab="):
				tierab = int(a.substr(9))
			if a.begins_with("--fxab="):
				fxab = int(a.substr(7))
			if a.begins_with("--partab="):
				partab = int(a.substr(9))
			if a.begins_with("--matab="):
				matab = int(a.substr(8))
			if a.begins_with("--grainab="):
				grainab = int(a.substr(10))
			if a.begins_with("--iceab="):
				iceab = int(a.substr(8))
			if a.begins_with("--advab="):
				advab = int(a.substr(8))
			if a.begins_with("--samiab="):
				samiab = int(a.substr(9))
			if a.begins_with("--bulfxab="):
				bulfxab = int(a.substr(10))
			if a.begins_with("--stackab="):
				var sp: PackedStringArray = a.substr(10).split(":")
				stackab = int(sp[0])
				stack_masks = Array(sp[1].split(",")).map(func(x): return int(x)) if sp.size() > 1 else [0, 1]
				g.optical.ab_mask = int(stack_masks[0])
			if a == "--nohud" and g.hud != null and g.hud.get_parent() is CanvasLayer:
				(g.hud.get_parent() as CanvasLayer).visible = false   # 概念样图底图（tools/probes/map_concept.py）：只要世界画面，界面层整层不画
			if a == "--optical":
				g.optical.force = 1   # 截图 / 录像：强制开光学观感（不改 balance）
			if a == "--nooptical":
				g.optical.force = 0
	if g.mode == g.Mode.BALANCE and Cfg.dev_args().has("--perf"):
		_perf_sample()
	if g.mode == g.Mode.BALANCE and Cfg.dev_args().has("--outwin"):
		if outwin == null:
			outwin = OutWin.new()
		outwin.step(g)
	if g.mode == g.Mode.BALANCE and g.t >= sfx_win_t + 30.0 and Cfg.dev_args().has("--sfxstat"):
		_sfx_win()
	_breakloop_step()
	_rec_step()
	_camlog_step()
	_flashrec_step()
	_bossdup_step()
	_cmd_step()
	_opt_ab()   # 在 --perf 采样之后轮换：采样记的是上一帧所走的实现
	Dc.ab_step(g.at_frames)   # --clutterab=N：每 N 帧在降噪 0 档与当前档之间轮换（--perf 分 /d0 /dN 两桶）
	if opticalab > 0 and g.at_frames % opticalab == 0 and g.optical != null:
		g.optical.force = 0 if g.optical.force == 1 else 1   # --opticalab=N：同局轮换光学观感开 / 关（--perf 分 /opt /base 两桶）
	if partab > 0 and g.at_frames % partab == 0 and g.optical != null and g.optical.particles != null:
		g.optical.particles.set_active(not g.optical.particles.active)   # --partab=N：同局轮换 GPU 粒子（--perf 分 /p1 /p0）
	if iceab > 0 and g.at_frames % iceab == 0:
		IceGrains.ice_off = not IceGrains.ice_off   # --iceab=N：同局轮换骑士冰颗粒
	if advab > 0 and g.at_frames % advab == 0:
		_adv_flip()
	if samiab > 0 and g.at_frames % samiab == 0 and g.map != null:
		g.map.look_off = not g.map.look_off   # --samiab=N：同局轮换萨米雪原氛围层 + 软影
		g.map.apply_shadow()
	if grainab > 0 and g.at_frames % grainab == 0 and g.optical != null and g.optical.grains != null:
		g.optical.grains.off = not g.optical.grains.off   # --grainab=N：同局轮换刀光第四版
	if stackab > 0 and g.at_frames % stackab == 0 and g.optical != null:
		stack_i = (stack_i + 1) % stack_masks.size()   # --stackab：换下一个逐层关闭掩码
		g.optical.ab_mask = int(stack_masks[stack_i]) & 127
		if stack_masks.any(func(m): return int(m) & 128):
			Cfg.set_render_scale((int(stack_masks[stack_i]) & 128) != 0)   # 位 128：分辨率缩放（docs/50 §28 自动档第 3 级）
		stack_sw = g.at_frames
	if matab > 0 and g.at_frames % matab == 0 and g.optical != null and g.optical.grains != null:
		g.optical.grains.mat_off = not g.optical.grains.mat_off   # --matab=N：同局轮换材质颗粒
	if bulfxab > 0 and g.at_frames % bulfxab == 0:
		g.world.bulfx.off = not g.world.bulfx.off   # --bulfxab=N：同局轮换子弹出现 / 消失画面
	if fxab > 0 and g.at_frames % fxab == 0:
		fx_alt = not fx_alt
		Bal.set_fx_show(0 if fx_alt else Cfg.fx_show)   # --fxab=N：同局轮换特效显示档（--perf 分 /fs0 /fsN）
		preload("res://scripts/render/declutter.gd").reset()
	if tierab > 0 and g.at_frames % tierab == 0:
		g.vfx.tier_off = not g.vfx.tier_off   # --tierab=N：同局轮换命中三档（--perf 分 /t1 /t0 两桶）
	if fx1ab > 0 and g.at_frames % fx1ab == 0 and g.optical != null:
		g.optical.fx1_force = 0 if g.optical.fx1_force == 1 else 1   # --fx1ab=N：同局轮换特效处理第 1 步（--perf 分 /fx1 /fx0 两桶）
	if vfxab > 0 and g.at_frames % vfxab == 0:
		g.vfx.p2 = not g.vfx.p2   # --vfxab=N：每 N 帧轮换画面特效二轮开 / 关（docs/54 同局对照测量；--perf 分 /on /off 两桶）
	if vfxdemo:
		_vfx_demo()
	if mshot.step():
		return   # 界面动效自测接管这一局（docs/62）
	if _stats_shot():
		return   # 作战记录截图接管（docs/77）
	if g.state == g.S.OPENING and Cfg.dev_args().has("--openshot"):
		if g.at_frames % 3 == 0 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_open_%03d.png" % g.at_frames)
		if g.at_frames > 240:
			g.get_tree().quit()
		return
	if g.state == g.S.INTRO and not g.tour.active and not g.onboard.modal():
		if g.intro_t > 0.5 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_intro_%d.png" % g.intro_page)
			if g.intro_page >= g.intro_screen.view_count() - 1:
				g.get_tree().quit()
				return
			g.intro_page += 1
			g.intro_t = 0.0
		return
	if Cfg.dev_args().has("--gallery"):
		g.demo_sys.gallery_step()
		return
	if g.state == g.S.SHOP and not shop_hold:
		var lane_i: int = g.bot.shop_pick() if g.bot != null else -1
		if lane_i >= 0:
			g.shop_sys.buy(lane_i)
		for i in (g.shop_items.size() if lane_i < 0 else 0):
			if g.shop_sys.bot_can_buy(g.shop_items[i]):
				g.shop_sys.buy(i)
				break
		if shop_visits == 1 and DisplayServer.get_name() != "headless" and g.mode != g.Mode.BALANCE:
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_shop.png")
		shop_visits += 1
		if shop_visits % 3 == 0:
			g.shop_sys.close()
	for m in [120, 300, 480]:
		if g.t >= m and not lv_marks.has(m):
			lv_marks[m] = g.level
	if Cfg.dev_args().has("--knightshots"):
		_knight_shots()
	# --tabplay=<秒>,<帧>：录像用（属性栏入场 / 退场动效，docs/222 §19）：局内 <秒> 时打开 Tab 属性面板，<帧> 个渲染帧后关上（配 --recframes --recstats 连着录）
	for a in Cfg.dev_args():
		if a.begins_with("--tabplay="):
			var tp: PackedStringArray = a.substr(10).split(",")
			if _tabplay_f < 0 and g.state == g.S.PLAY and g.t >= float(tp[0]):
				_tabplay_f = Engine.get_process_frames()
				g.state = g.S.STATS
			elif _tabplay_f >= 0 and g.state == g.S.STATS and Engine.get_process_frames() - _tabplay_f >= int(tp[1]):
				g.state = g.S.PLAY
	# --tabshot=<帧>：第 <帧> 帧打开 Tab 属性面板，3 帧后截图 shot_tab.png 并退出（干员文字验收：技能 / 天赋 / 普攻形态行，10-14）
	for a in Cfg.dev_args():
		if a.begins_with("--tabshot="):
			var tf := int(a.substr(10))
			if g.at_frames == tf:
				g.state = g.S.STATS
			if g.at_frames == tf + 3 and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_tab.png")
				g.get_tree().quit()
	if Cfg.dev_args().has("--fxtest"):
		g.ppos = Vector2(1500, 900)
		if g.at_frames == 90:
			g.hp = g.max_hp * 0.2
			g.combat.hurt(g.max_hp * 0.1)
		if g.at_frames == 96 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_fx_hurt.png")
		if g.at_frames == 175:
			g.zone_c = g.ppos + Vector2(560, 60)
			g.zone_r = 480.0
			g.zone_state = 3
			g.zone_t = -999.0
		if g.at_frames == 188 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_fx_zone.png")
		if g.at_frames == 130:
			g.state = g.S.STATS
		if g.at_frames == 132:
			for c in g.stats_cells:
				if c[1] == "relic":
					Input.warp_mouse(c[0].get_center())
					break
		if g.at_frames == 134 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_fx_stats.png")
			g.state = g.S.PLAY
		if g.at_frames == 20:
			g.weapons = {"drone": 4}
			for rid in ["118", "199", "100"]:
				g.relics.append(rid)
				g.progression.apply_relic(rid)
			g.shield = 2
			g.ch.elite = 2
			g.ch.fill_sp()
			for k in ["wisadel", "eyjafjalla", "suzuran"]:
				var op = g.squad.add(k)
				if op != null:
					op.advance()
					op.advance()
			g.t = 149.0
			g.next_horde = g.t + 60.0
			g.merchant = {"pos": g.ppos + Vector2(900, -300), "life": 60.0, "near": false}
		if g.at_frames == 150 and not g.tray_cells.is_empty():
			Input.warp_mouse(g.tray_cells[0][0].get_center())
		if g.at_frames == 60:
			g.pickups.drop(g.ppos + Vector2(120, 40), "magnet", 1.0)
			g.pickups.drop(g.ppos + Vector2(-120, 40), "heal", 1.0)
		for f in [64, 72, 100, 125, 160, 200]:
			if g.at_frames == f and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_fx_%d.png" % f)
	for a in Cfg.dev_args():
		if a.begins_with("--spawntest="):
			# 小怪 / 精英招式截图（docs/36 §5）：第 20 帧把逗号分隔的敌人刷在主控右侧（跳过登场保护），时间照常走（--bosstest 的 g.t 不动，
			# 远程蓄力 shot_wind_until 永远到不了），之后每 6 帧截一张 shot_spawn_<id>_<帧>.png 到第 320 帧，第 330 帧退出
			if g.at_frames == 20:
				g.ppos = Vector2(1500, 900)
				g.max_hp = 900.0
				g.hp = 900.0
				var hold: bool = Cfg.dev_args().has("--spawnhold")
				for st in a.substr(12).split(","):
					var se: Dictionary = g.spawner.spawn_enemy(st, g.ppos + (Vector2(560, 40) if hold else Vector2(230, -40)))
					se.age = 5.0
					if hold:
						# --spawnhold（萨米帧条对照截图，tools/sami_enemy_shots.py）：刷远一点、不动、打不死，每张截图打印它在屏幕上的脚底位置
						se.spd = 0.0
						se.busy_t = 1.0e9   # 萨米 Boss 选招（sami_boss.pick）一直「占用中」：不出招，预警圈不盖本体
						se.hp = 1.0e9
						se.maxhp = 1.0e9
						se["stops"] = []   # 木裂停驻点（lead.gd）：空表 = 不建停驻点，不会走去停驻、开破绽圈盖住本体
						se["hold_pos"] = se.pos
						_spawn_hold.append(se)
			for se in _spawn_hold:
				se.pos = se.hold_pos   # 每帧钉回原位（Boss 脚本自己的位移 / 击退不算）
			if g.at_frames > 20 and g.at_frames % 6 == 0 and g.at_frames <= 320 and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_spawn_%s_%03d.png" % [a.substr(12).replace(",", "_"), g.at_frames])
				for se in _spawn_hold:
					var sp: Vector2 = g.get_viewport().get_canvas_transform() * Vector2(se.pos)
					print("SPAWNPOS %d %s %.1f %.1f" % [g.at_frames, se.type, sp.x, sp.y])
			if g.at_frames > 330:
				g.get_tree().quit()
		if a.begins_with("--bosstest="):
			# Boss 招式测试：在水月旁刷出指定 Boss，定时截图
			bosstest = true
			if g.at_frames == 20:
				g.ppos = Vector2(1500, 900)
				g.max_hp = 900.0
				g.hp = 900.0
				g.t = 150.0
				for bt in a.substr(11).split(","):
					var b = g.spawner.spawn_enemy(bt.trim_suffix("2"), g.ppos + Vector2(230, -40))
					b.age = 5.0
					if bt.ends_with("2"):
						g.bai.setup_preview_phase2(b)   # 与演练 / 图鉴使用同一阵营、形态和技能初始化。
					# 只有 role == boss 的进 bosses（HUD 大血条、Boss 在场判定）；参数里列的小怪（碎片、之泪等）照常刷出来当靶子
					if not b.boss:
						continue
					g.bosses.append(b)
					g.boss = b
					# 结局 Boss 也设「最终 Boss」标记，走终局音乐 / 终局藏品倍率（docs/38 B0 第 9 项）
					if g.final_boss == null and g.spawner.is_final_boss_type(b.type):
						g.final_boss = b
				if g.bosses.size() == 2:
					g.bosses[0].partner = g.bosses[1]
					g.bosses[1].partner = g.bosses[0]
			if g.at_frames > 20 and g.at_frames % 30 == 0 and g.at_frames <= 600 and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_boss_%s_%03d.png" % [a.substr(11).replace(",", "_"), g.at_frames])
		if a.begins_with("--bossmoves="):
			bosstest = true
			_bossmoves_step(a.substr(12))
		if a.begins_with("--bossacts="):
			bosstest = true
			_bossacts_step(a.substr(11))
		if a.begins_with("--hardendemo="):
			bosstest = true
			_hardendemo_step(a.substr(13))
		if a.begins_with("--bossintro="):
			# Boss 登场演出测试（docs/36 §5）：第 20 帧在主控旁刷出指定 Boss（逗号分隔 = 同组登场）并走一遍登场，
			# 登场进行到 0.35 / 0.6 / 0.85 / 1.1 秒各截一张；演完后把 Boss 击杀，击破一拍 0.12 / 0.35 秒再各截一张，然后退出
			bosstest = true   # 别让自测每帧扣 Boss 血
			var tag: String = a.substr(12).replace(",", "_")
			if g.at_frames == 20:
				g.ppos = Vector2(1500, 900)
				g.t = 150.0
				var grp: Array = []
				for bt in a.substr(12).split(","):
					var b = g.spawner.spawn_enemy(bt, g.ppos + Vector2(230 + 90 * grp.size(), -40))
					b.age = 5.0
					if not b.boss:
						continue
					g.bosses.append(b)
					g.boss = b
					grp.append(b)
				if grp.size() == 2:
					grp[0].partner = grp[1]
					grp[1].partner = grp[0]
				g.boss_intro.on_spawn(grp, true)
				g.boss_intro._test_shots = [0.35, 0.6, 0.85, 1.1]
			if g.at_frames > 20 and DisplayServer.get_name() != "headless":
				var bi = g.boss_intro
				if bi.active() and not bi._test_shots.is_empty() and bi.cur.t >= float(bi._test_shots[0]):
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_bossintro_%s_%03d.png" % [tag, int(bi.cur.t * 100.0)])
					bi._test_shots.pop_front()
				if not bi.active() and bi.outro.is_empty() and g.at_frames > 40 and bossintro_kill_at < 0 and g.bosses.any(func(b): return not b.dead):
					for b in g.bosses:
						if not b.dead:
							g.combat.kill(b)
					bossintro_kill_at = g.at_frames
					bi._test_shots = [0.12, 0.35]
				if not bi.outro.is_empty() and not bi._test_shots.is_empty() and bi.outro.t >= float(bi._test_shots[0]):
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_bossout_%s_%03d.png" % [tag, int(bi.outro.t * 100.0)])
					bi._test_shots.pop_front()
				if bossintro_kill_at >= 0 and g.at_frames > bossintro_kill_at + 90:
					g.get_tree().quit()
		if a.begins_with("--bossdeath=") and D.ENDINGS.has(a.substr(12)):
			# 最终 Boss 击破演出测试（docs/36 §5，docs/38 §1.8）：第 20 帧把该结局的最终 Boss 刷在主控旁、走登场演出，
			# 登场演完再过 30 帧击杀它 → victory_flow 慢动作 + boss_intro 击破演出；演出 0.2 / 0.5 / 0.9 / 1.4 / 1.8 秒各截一张
			# shot_bossdeath_<结局>_<百分秒>.png，进结算面板 45 帧后退出。开着窗口的 --balance 也演（录片用），无头不演
			bosstest = true
			var eid: String = a.substr(12)
			if g.at_frames == 20:
				g.ppos = Vector2(1500, 900)
				g.t = 600.0
				g.ending = eid
				g.endg.cur = eid
				var b = g.spawner.spawn_enemy(str(D.ENDINGS[eid].boss), g.ppos + Vector2(230, -40))
				b.age = 5.0
				g.bosses.append(b)
				g.boss = b
				g.final_boss = b
				g.boss_intro.on_spawn([b], true)
				g.boss_intro._test_shots = [0.2, 0.5, 0.9, 1.4, 1.8]
			if g.at_frames > 20:
				var bi = g.boss_intro
				if not bi.active() and g.at_frames > 40 and bossintro_kill_at < 0 and g.final_boss != null and not g.final_boss.dead:
					bossintro_kill_at = g.at_frames   # 登场演完的帧号：再过 30 帧击杀
				if bossintro_kill_at > 0 and g.at_frames == bossintro_kill_at + 30 and g.final_boss != null and not g.final_boss.dead:
					g.combat.kill(g.final_boss)
				if DisplayServer.get_name() != "headless" and not bi.finale.is_empty() and not bi._test_shots.is_empty() and float(bi.finale.t) >= float(bi._test_shots[0]):
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_bossdeath_%s_%03d.png" % [eid, int(float(bi.finale.t) * 100.0)])
					bi._test_shots.pop_front()
				if g.state == g.S.WIN and g.state_age > 1.5:
					g.get_tree().quit()
	if _spawn_at.is_empty():
		_spawn_at = [-1.0]
		for a in Cfg.dev_args():
			if a.begins_with("--spawnat="):   # 截图（docs/312 触屏集火）：--spawnat=<秒>:<敌人>@<dx>:<dy>;…  到点在队长旁刷出（跳过登场保护）
				var ps: PackedStringArray = a.substr(10).split(":", true, 1)
				_spawn_at = [float(ps[0]), ps[1] if ps.size() > 1 else ""]
	if float(_spawn_at[0]) >= 0.0 and g.state == g.S.PLAY and g.t >= float(_spawn_at[0]):
		for tok in str(_spawn_at[1]).split(";", false):
			var ip: PackedStringArray = tok.split("@")
			if tok == "knight_down":   # 同伴骑士倒下、敌对的那只出来（docs/448 §17.8 截图；配 --relics=222）
				g.knight.die()
				continue
			var off := Vector2(220, -40)
			if ip.size() > 1:
				var xy: PackedStringArray = ip[1].split(":")
				off = Vector2(float(xy[0]), float(xy[1]) if xy.size() > 1 else 0.0)
			var se: Dictionary = g.spawner.spawn_enemy(ip[0].trim_suffix("!"), g.ppos + off)
			se.age = 5.0
			if ip[0].ends_with("!"):
				se["barren"] = true   # 录屏：名字后加 ! = 不掉落（演示画面不叠掉落物）
		_spawn_at = [-1.0]
	if _elite_at < 0.0:
		_elite_at = 0.0
		for a in Cfg.dev_args():
			if a.begins_with("--eliteat="):
				_elite_at = float(a.substr(10))   # 截图 / 录屏（docs/249 §5）：到点把队长推到精英二，拍精英化时刻
	if _dash_at.is_empty():
		_dash_at = [-1.0]
		for a in Cfg.dev_args():
			if a.begins_with("--dashat="):
				_dash_at = Array(a.substr(9).split(",")).map(func(x): return float(x))   # 截图（docs/290 冲刺格充能）：到点让队长冲刺一次
	if _m3_at == 0.0:
		_m3_at = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--m3downat="):
				_m3_at = float(a.substr(11))   # 截图（docs/298 指挥台 Mon3tr 小牌）：到点让场上的 Mon3tr 倒下（走正常复活倒计时）
	if _tab_at == 0.0:
		_tab_at = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--tabat="):
				_tab_at = float(a.substr(8))   # 截图（docs/290 Tab 编队栏技能细格）：到点打开属性面板，20 帧后存 shot_tab.png 并退出
	if _tab_at > 0.0 and g.state == g.S.PLAY and g.t >= _tab_at and _tab_f < 0:
		g.state = g.S.STATS
		_tab_f = 0
	elif _tab_f >= 0:
		_tab_f += 1
		if _tab_f == 5:
			for a in Cfg.dev_args():
				if a.begins_with("--tabscroll="):   # 截图：属性面板各块滚 N 行（docs/290 放不下就滚轮）
					for key in ["skills", "squad_items", "p_skills", "p_relics"]:
						g.stats_screen._sc[key] = int(a.substr(12))
				if a.begins_with("--tabpage="):
					g.stats_page = int(a.substr(10))   # 手机五页版翻到第 N 页（0 起）
				if a.begins_with("--tabdrag="):   # 手机：在 (x, y) 按下、往上拖 d 界面像素再松开，走真的触屏输入（touch.gd 拖动滚）
					var v: PackedStringArray = a.substr(10).split(",")
					var at := Vector2(float(v[0]), float(v[1])) * Cfg.ui_k
					var t0 := InputEventScreenTouch.new()
					t0.index = 0
					t0.position = at
					t0.pressed = true
					Input.parse_input_event(t0)
					for k in 6:
						var dr := InputEventScreenDrag.new()
						dr.index = 0
						dr.relative = Vector2(0, -float(v[2]) / 6.0 * Cfg.ui_k)
						at += dr.relative
						dr.position = at
						Input.parse_input_event(dr)
					var t1 := InputEventScreenTouch.new()
					t1.index = 0
					t1.position = at
					t1.pressed = false
					Input.parse_input_event(t1)
		if _tab_f == 20 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_tab.png")
			g.get_tree().quit()
	if _m3_at > 0.0 and g.state == g.S.PLAY and g.t >= _m3_at:
		_m3_at = -1.0
		var M3h = load("res://scripts/characters/blocks/m3_hp.gd")
		for e in M3h.entries(g):
			if not M3h.is_down(e[1]):
				M3h.down(e[0], e[1], {}, M3h.k(e[0], "m3_revive_secs", 18.0), false)
	if _dash_at[0] > 0.0 and g.state == g.S.PLAY and g.t >= _dash_at[0]:
		g._try_dash()
		_dash_at.pop_front()
		if _dash_at.is_empty():
			_dash_at = [-1.0]
	if _elite_at > 0.0 and g.state == g.S.PLAY and g.t >= _elite_at:
		_elite_at = 0.0
		var lo = g.squad.leader()
		while lo != null and lo.elite < 2 and not lo.next_node().is_empty():
			lo.advance("")
		if g.elite_moment.queue.size() > 1:
			g.elite_moment.queue = g.elite_moment.queue.slice(-1)   # 一次推过精一和精二：只拍精二那一次
	if Cfg.dev_args().has("--fastlevel") and g.state == g.S.PLAY and (g.at_frames == 30 or g.at_frames == 400):
		g.level = 9 if g.at_frames == 30 else 19
		g.pickups.gain_xp(g.xp_need + 0.1)
	if g.state == g.S.SHOW:
		if g.mode == g.Mode.BALANCE:
			g.show_t = 2.0
			g.show_screen.close()
			return
		if g.show_t > 1.4 and not g.show_shot and DisplayServer.get_name() != "headless":
			g.show_shot = true
			# 按演出的干员和阶段命名（编队里别的干员精英化时，主控的 elite 对不上）
			var sc: Dictionary = g.show_screen.show_cur
			var tag: String = "%s_%d" % [sc.op.id, int(sc.get("elite", 0))] if sc.has("op") and sc.op != null else str(g.ch.elite)
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_show_%s.png" % tag)
		if g.show_t > 1.6:
			g.show_screen.close()
		return
	if g.at_frames == 30 and g.state == g.S.PLAY:
		for a in Cfg.dev_args():
			if a.begins_with("--grant="):
				for rid in a.substr(8).split(","):
					g.progression.gain_relic(rid)
	# --grantat=<秒>:<藏品,…>：到这一秒再给一次藏品（录片用：--grant=222 骑士登场后 --grantat=6:221 看他离队，docs/224；会改之后的对局）
	if not _grantat_done and g.state == g.S.PLAY:
		for a in Cfg.dev_args():
			if a.begins_with("--grantat=") and g.t >= float(a.substr(10).split(":")[0]):
				_grantat_done = true
				for rid in a.substr(10).split(":")[1].split(","):
					g.progression.gain_relic(rid)
	# --downat=<秒>：到这一秒让第一名队友倒地一次（录片用：倒地 → 复活过渡，docs/224 #14；配 --bal=command/revive_secs=… 缩短倒地；会改之后的对局）
	if not _downat_done and g.state == g.S.PLAY:
		for a in Cfg.dev_args():
			if a.begins_with("--downat=") and g.t >= float(a.substr(9)):
				_downat_done = true
				for o in g.squad.ops:
					if not o.is_leader and o.pos != Vector2.INF:
						g.squad.op_hurt(o, 1e9)
						break
	# --lampat=<秒>:<灯火>：到这一秒把灯火设成这个值一次（截暗处画面用，docs/50 §16 怪物体型的暗处可读性；会改之后的对局）
	if not _lampat_done and g.state == g.S.PLAY:
		for a in Cfg.dev_args():
			if a.begins_with("--lampat=") and g.t >= float(a.substr(9).split(":")[0]):
				_lampat_done = true
				g.lamp = float(a.substr(9).split(":")[1])
	# --lamphold=<秒>:<灯火>,<秒>:<灯火>…：从每个秒数起每帧把灯火钉在该值，直到下一段（灯火三档对照录像用，docs/222；会改之后的对局）
	if g.state == g.S.PLAY:
		for a in Cfg.dev_args():
			if a.begins_with("--lamphold="):
				var hv := -1.0
				for seg in a.substr(11).split(","):
					if g.t >= float(seg.split(":")[0]):
						hv = float(seg.split(":")[1])
				if hv >= 0.0:
					g.lamp = hv
	# --mimicscream=<秒>：到这一秒在主控右侧 70 处刷一只箱形恐鱼并立刻现形尖叫、灯火 / 神经损伤归位（10-28 尖叫圈录像用，会改之后的对局）
	if not _mimicscream_done and g.state == g.S.PLAY:
		for a in Cfg.dev_args():
			if a.begins_with("--mimicscream=") and g.t >= float(a.substr(14)):
				_mimicscream_done = true
				g.lamp = 100.0
				g.afflict.clear_nerve()
				var mm: Dictionary = g.spawner.spawn_enemy("mimic", g.ppos + Vector2(70, 0))
				mm.age = 5.0
				mm.dormant = false
				g.spawner.reveal_mimic(mm)
	if Cfg.dev_args().has("--materialmovie") and not g.has_node("MaterialMovie"):
		var movie = load("res://tests/material_movie.gd").new()
		movie.name = "MaterialMovie"
		movie.g = g
		g.add_child(movie)
	# 短时人工验收：同一场景左原版、右材质颗粒，沿用实际光照后处理。
	if Cfg.dev_args().has("--materialshots") and g.at_frames in [40, 65, 90] and g.optical.grains != null:
		var names := ["fx_flam_hit", "fx_water_splash", "fx_corrode_hit"]
		var index: int = int((g.at_frames - 40) / 25)
		var pool = g.optical.grains
		g.fx.clear()   # 仅验收模式：隔离上一组帧条，避免实时模拟步长造成混图
		pool.step(2.0)
		var previous: bool = pool.off
		pool.off = true
		g.vfx.fx_sprite(names[index], g.ppos + Vector2(-90, -50), g.PX)
		pool.off = false
		g.vfx.fx_sprite(names[index], g.ppos + Vector2(90, -50), g.PX)
		pool.off = previous
		print("MATERIALSHOT %s particles=%d optical=%s" % [names[index], pool.pos.size(), g.optical_on])
	# --shots 在平衡模式下也生效（平衡分支会提前 return）：特效连拍用 --balance --nodeath 跳过精英化演出
	if g.mode == g.Mode.BALANCE and g.shot_at.has(g.at_frames) and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):   # 网页存不了 PNG（/tmp 不可写），整屏 get_image 还会临时占 ~22 MB 把 WASM 容量撑到 344（docs/50 §51）
		g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_%d.png" % g.at_frames)
		if Cfg.dev_args().has("--clutterlog"):
			_clutter_log()
	# 机器人的手动技能（契约 v2.3：只有主控有手动技能）：就绪且干员自己想放时替玩家按下。
	# 时机由干员的 bot_wants_manual 决定：缺省保命型（主控生命 < bot/manual_hp），乌尔比安 S3 就绪即放
	if g.state == g.S.PLAY and g.ult == null:   # ult/on：没有手动技能（Q 是终结技，机器人由 ult.gd 自动放）
		for o in g.squad.ops:
			var mi: int = o.manual_index()
			if o.manual_ready(mi) and o.bot_wants_manual(mi):
				o.cast_manual(mi)
				break
	# --relics=id,id… 或 --relics=all（仅 --balance）：开局第 20 帧直接获得这些藏品，冒烟测试藏品效果（docs/35 / docs/36）
	# --maxprog（仅 --balance）：同一帧把编队里每名干员推到成长线末端（精二 + 全部节点），让所有技能与成长钩子都跑一遍
	if g.mode == g.Mode.BALANCE:
		g.bench.step()   # Boss 单场测试台（docs/170）：录制快照 / 还原队伍 / 结算这场 Boss
	if g.mode == g.Mode.BALANCE and g.at_frames == 20:
		for a in Cfg.dev_args():
			if a.begins_with("--relics="):
				var want: String = a.substr(9)
				var ids: Array = g.RL.keys() if want == "all" else Array(want.split(","))
				for rid in ids:
					if g.RL.has(rid):
						g.progression.gain_relic(rid)
		if Cfg.dev_args().has("--maxprog"):
			for o in g.squad.ops:
				var guard := 0
				while not o.next_node().is_empty() and guard < 12:
					o.advance("")
					guard += 1
	if g.mode == g.Mode.BALANCE and Cfg.dev_args().has("--shielddemo") and g.state == g.S.PLAY:
		# 护盾画面录像（render/world.gd draw_shield，10-28）：每帧钉住 3 层上限、1.2 秒一层，从 0 充起；每次充满后停 1 秒挡一次（假受击）
		if g.shield_max != 3:
			g.shield = 0
			g.shield_cd = 1.2
		g.shield_max = 3
		g.shield_every = 1.2
		if g.shield < 3:
			shdemo_full_t = INF
		else:
			shdemo_full_t = minf(shdemo_full_t, g.t)
			if g.t - shdemo_full_t > 1.0:
				g.combat.shield_block()
				print("SHIELDDEMO block t=%.2f" % g.t)
	if Cfg.dev_args().has("--tierdemo") and g.at_frames % 30 == 10 and g.ch != null and g.ch.pos != Vector2.INF:
		# 特效第 2 步对照图：主控面前从左到右同时放一次轻 / 中 / 重命中 + 同档刀光（纯画面，不扣血、不碰随机数）
		for t in [1, 2, 3]:
			var hp: Vector2 = g.ppos + Vector2(-150.0 + 150.0 * (t - 1), -70.0)
			g.vfx.melee_arc(g.ch, hp + Vector2(0, 30), -PI / 2.0, 0.7, 46.0)
			if not g.fx.is_empty() and g.fx[-1].get("kind", "") == "marc":
				g.fx[-1].tier = t
				g.fx[-1].t = -1.0   # 不让同帧命中再改它
				g.fx[-1].op = ""   # 演示刀光固定在原处，不跟主控
			g.vfx._tier_fx({"pos": hp, "r": 14.0}, {"op": g.ch.id}, t)
	if g.mode == g.Mode.BALANCE and Cfg.dev_args().has("--elite2") and g.at_frames == 20:
		# 特效连拍（docs/50 §25 特效处理）：队友直接精二（三个技能都解锁）
		for o in g.squad.ops:
			if o != g.ch:
				var guard := 0
				while not o.next_node().is_empty() and guard < 12:
					o.advance("")
					guard += 1
	if g.mode == g.Mode.BALANCE and Cfg.dev_args().has("--sptest") and g.at_frames % 45 == 0:
		var only := -1
		for a in Cfg.dev_args():
			if a.begins_with("--onlyskill="):
				only = int(a.substr(12))   # 特效连拍：只给队友充第 only 个技能（队长不充）
		for o in g.squad.ops:
			if only < 0:
				o.fill_sp()
			elif o != g.ch and o.skill_unlocked(only):
				o.sp[only] = o.sp_need(only)
	if g.mode == g.Mode.BALANCE:
		if g.trace_every > 0.0 and g.state == g.S.PLAY and int(g.t / g.trace_every) != trace_last:
			trace_last = int(g.t / g.trace_every)
			var hsum := 0.0
			for e in g.enemies:
				hsum += e.pos.x * 0.37 + e.pos.y * 0.11 + e.hp * 0.01
			print(("TRACE t=%.2f lv=%d k=%d hp=%.2f n=%d rng=%d/%d/%d/%d/%d pos=%.2f,%.2f h=%.3f" % [g.t, g.level, g.kills, g.hp, g.enemies.size(), g.rng.state,
				g.rng_spawn.state, g.rng_enemy.state, g.rng_drop.state, g.rng_op.state, g.ppos.x, g.ppos.y, hsum]) + trace_extra())   # 五条玩法流：主 / 刷怪 / 敌人 / 掉落 / 积木（docs/101 B7）；行尾 sq= lamp= nd= rl= 10-29 起追加（docs/36 §3.2）
		if g.bot != null and g.state == g.S.PLAY:
			g.telemetry.tick(g.bal_dt)   # 整局指标（原 bot.tick，挪到 run/telemetry.gd）；步长同批跑 --dt
		if false:
			print("dbg t=%d state=%d lv=%d hp=%d en=%d" % [g.t, g.state, g.level, g.hp, g.enemies.size()])
		if g.state == g.S.CHOICE:
			if g.choice_kind == "cross" and g.endg.flipped >= 0:
				return   # 翻面中（有画面时等计时器兑现）
			if _pick_wait():
				return   # --pickframes：录像用，面板先停一会儿再选
			var pi := bot_pick()
			for a in Cfg.dev_args():
				# --evpick=1 或 --evpick=madness:0,knight_stay:0,default:1
				if a.begins_with("--evpick=") and g.choice_kind == "event":
					var spec: String = a.substr(9)
					if spec.is_valid_int():
						pi = mini(int(spec), g.choices.size() - 1)
					else:
						var evid: String = String(g.choices[0].id).split(":")[0]
						for part in spec.split(","):
							var kv: PackedStringArray = part.split(":")
							if kv.size() == 2 and (kv[0] == evid or kv[0] == "default") and (kv[0] != "default" or not spec.contains(evid + ":")):
								pi = mini(int(kv[1]), g.choices.size() - 1)
			g.progression.pick(pi)
		# 10:00 最终 Boss 登场后给 3 分钟打完（之前 620 秒截断只留 20 秒，胜负基本看不出来）
		if (g.state == g.S.DEAD or g.state == g.S.WIN or g.t > g.bal_maxt) and not bal_done:
			bal_done = true
			if _tworun_n < _nruns() - 1:
				# 连开两局的内存（docs/319 §7）：第一局到点按倒下进结算，停 4 秒 → 回标题 → 标题页照 --balance 自动再进一局；第二局正常收尾
				_tworun_n += 1
				g.hp = 0.0
				g.state = g.S.DEAD
				print("PF TWORUN end%d t=%.0f" % [_tworun_n, g.t])
				var ex := ""
				for a2 in Cfg.dev_args():
					if a2.begins_with("--rlexit="):
						ex = a2.substr(9)   # 测试：从结算页的「认知塑造」/「寻访」出口离开（core/run_reload.gd，docs/319 §14）
				if ex != "":
					g.get_tree().create_timer(4.0).timeout.connect(func(): g.settlement._action(ex))
				else:
					g.get_tree().create_timer(4.0).timeout.connect(func(): g._do_action("title"))
				return
			if _nruns() > 1:
				print("PF TWORUN end%d t=%.1f state=%d hp=%.1f maxt=%.0f" % [_tworun_n + 1, g.t, g.state, g.hp, g.bal_maxt])
			if perf_on:
				print("PERF ", JSON.stringify(_perf_summary()))
			if outwin != null:
				print("OUTWIN ", JSON.stringify(outwin.report()))
			if perf_dump != null:
				perf_dump.close()
				perf_dump = null
			print("BALANCE ", JSON.stringify(g.telemetry.record(lv_marks)))
			if g.telemetry.bprobe_on:
				print("BPROBE ", JSON.stringify(g.telemetry.bprobe))
				print("BPROBESRC ", JSON.stringify(g.telemetry.bprobe_src))   # 选敌排查（11-17）：按干员 [打 Boss, 全部, Boss 命中数]，只在 Boss 在场期间
			if g.squad != null and Cfg.dev_args().has("--pfxstat"):   # 全队装饰粒子兜底上限（docs/226 §3）：每人被跳过的装饰件、全队同屏峰值
				print("PFXCAP ", JSON.stringify({"peak": g.squad.pfx_peak, "skipped": g.squad.ops.map(func(o): return [o.op_key, o.pfx_skipped])}))   # 整局记录的格式在 run/telemetry.gd（与玩家本地记录同一份）
			print("SPAWNQ ", JSON.stringify(g.spawner.queue_report()))   # 同屏普通怪存活上限的刷怪队列统计（docs/50 §15 B）
			g.get_tree().quit()
		return
	if not (Cfg.dev_args().has("--fxtest") and g.at_frames >= 90 and g.at_frames < 100):
		g.hp = g.max_hp
	if g.lvup_show > 1.05 and g.lvup_show < 1.12 and g.level == 3 and DisplayServer.get_name() != "headless":
		g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_lvup.png")
	for a in Cfg.dev_args():
		# --eventtest=<事件 id>：第 30 帧直接弹这件事件（截图 / 文案检查）；--eventtest=cross1 / cross2：直接发路口一 / 二的牌
		if a.begins_with("--eventtest=") and g.at_frames == 30 and g.state == g.S.PLAY:
			var want: String = a.substr(12)
			if want.begins_with("cross"):
				g.endg.enabled = true
				g.endg._checked = true
				g.endg._deal(int(want.substr(5)))
			elif g.endg.ev_by_id.has(want):
				g.endg.open(want)
	if Cfg.dev_args().has("--touchtest") and g.state == g.S.PLAY:
		# 模拟：第 60 帧按下左半屏，拖到右上，第 120 帧松开；第 90 帧截图
		if g.at_frames == 60:
			var tp := InputEventScreenTouch.new()
			tp.index = 0
			tp.pressed = true
			tp.position = Vector2(200, 500)
			Input.parse_input_event(tp)
			touchtest_p0 = g.ppos
		elif g.at_frames > 60 and g.at_frames < 120:
			var td := InputEventScreenDrag.new()
			td.index = 0
			td.position = Vector2(200, 500) + Vector2(1.2, -0.7) * float(g.at_frames - 60)
			Input.parse_input_event(td)
		elif g.at_frames == 120:
			var tr := InputEventScreenTouch.new()
			tr.index = 0
			tr.pressed = false
			tr.position = Vector2(272, 458)
			Input.parse_input_event(tr)
			print("TOUCHTEST moved=%s" % str((g.ppos - touchtest_p0).round()))
		if g.at_frames == 90 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_touch.png")
		if g.at_frames == 130:
			g.get_tree().quit()
	# --killshot（docs/130 C5 击杀观感对比）：第 360 帧在队长下方排一行 8 只怪（开场横幅已退）、同帧击杀，之后按 KILL_SHOTS 帧截 shot_kill_<帧>.png 并退出
	if Cfg.dev_args().has("--killshot"):
		if g.at_frames >= 300:
			g.speed = 0.0   # 队长定住，镜头不动
		if g.at_frames == 360:
			for o in g.enemies:
				o.pos += Vector2(4000, 0)   # 其余怪挪出画面（截图摆拍）
			var row: Array = []
			for i in KILL_TYPES.size():
				var e: Dictionary = g.spawner.spawn_enemy(KILL_TYPES[i], g.ppos + Vector2(-224 + i * 64, 70))
				e.hidden = false
				row.append(e)
			_kill_row = row
		if g.at_frames == 366:
			for e in _kill_row:
				if not e.get("dead", false):
					g.combat.kill(e)
		if g.at_frames - 366 in KILL_SHOTS and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_kill_%02d.png" % (g.at_frames - 366))
		if g.at_frames - 366 > KILL_SHOTS[-1]:
			g.get_tree().quit()
	# --fgshot（docs/130 A3 前景剪影对照）：第 60 帧起每 20 帧把队长挪到下一处取景点并截 shot_fg_<n>.png，8 处后退出
	if Cfg.dev_args().has("--fgshot"):
		if g.at_frames >= 60 and (g.at_frames - 60) % 20 == 0:
			var n: int = (g.at_frames - 60) / 20
			if n > 0 and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_fg_%d.png" % n)
			if n >= 8:
				g.get_tree().quit()
			else:
				g.ppos = g.map.push_out(Vector2(1500 + n * 430, 900 + (n % 3) * 380), 12.0)
				g.cam.position = g.ppos
	# --worldspec（world_spec_1024 接入验收）：第 60 帧在队长周围摆 溟痕 ×3（大中小）、商人、经验结晶大小各几颗、无人机、黑潮圈边，
	# 第 100 帧截 shot_ws_scene.png；第 101 帧让两块溟痕播退散，第 104 / 110 帧截 shot_ws_dissolve_<帧>.png，之后退出
	if Cfg.dev_args().has("--worldspec"):
		if g.at_frames >= 60:
			g.speed = 0.0
			g.hp = g.max_hp
			g.pickup = 0.0   # 结晶留在地上（不吸、不升级）
		if g.at_frames == 60:
			g.ppos = g.map.push_out(Vector2(1500, 900), 12.0)
			g.cam.position = g.ppos
			for o in g.enemies:
				o.pos += Vector2(4000, 0)
			g.mires.clear()
			for q in [[Vector2(-330, -120), 110.0], [Vector2(-170, 150), 70.0], [Vector2(230, -170), 40.0]]:
				g.mires.append({"pos": g.ppos + q[0], "r": q[1], "maxr": q[1], "life": 999.0, "seed": 1.7})
			g.merchant = {"pos": g.ppos + Vector2(150, 70), "life": 60.0, "near": false}
			for k in 10:
				g.pickups.drop(g.ppos + Vector2(-60 + (k % 5) * 26, 120 + (k / 5) * 26), "xp", 8.0 if k % 3 == 0 else 1.0)
			g.drones.append({"pos": g.ppos + Vector2(70, -60), "cd": 99.0, "ang": 0.0, "beam": 0.0, "face": 1.0})
			g.zone_c = g.ppos + Vector2(-200, 0)
			g.zone_r = 560.0   # 队长在安全区内，圈边从画面右侧穿过
			g.zone_state = 3
			g.zone_t = -999.0
		if g.at_frames == 100 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_ws_scene.png")
		if g.at_frames == 101:
			var pts: Array = []
			for mm in g.mires.slice(0, 2):
				pts.append([mm.pos, mm.r])
			g.mires = g.mires.slice(2)
			g.fx.append({"kind": "mire_recoil", "pts": pts, "from": g.ppos, "life": 0.75, "max": 0.75, "tex": true})
		if g.at_frames in [104, 110] and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_ws_dissolve_%d.png" % g.at_frames)
		if g.at_frames > 112:
			g.get_tree().quit()
	# --gpuprobe（docs/136 §2 排查，10-24）：第 360 帧（低分辨率层早已打开）才往世界节点下挂两个持续发射的 GPUParticles2D
	# （红：game 直接子节点；绿：再套一层 Node2D），第 400 帧截 shot_gpu.png 并列出世界子树里各画布的可见层后退出
	if Cfg.dev_args().has("--gpuprobe"):
		g.pickup = 0.0   # 不拾取、不升级（升级面板会暂停并盖住画面）
		if g.at_frames >= 340:
			g.speed = 0.0
		g.hp = g.max_hp
		if g.at_frames == 360:
			var holder := Node2D.new()
			holder.name = "probe_holder"
			g.add_child(holder)
			for k in 2:
				var p := GPUParticles2D.new()
				p.name = "probe_gpu_%d" % k
				p.amount = 64
				p.lifetime = 2.0
				p.local_coords = false
				var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
				img.fill(Color.WHITE)
				p.texture = ImageTexture.create_from_image(img)
				var m := ParticleProcessMaterial.new()
				m.gravity = Vector3.ZERO
				m.spread = 180.0
				m.initial_velocity_min = 10.0
				m.initial_velocity_max = 30.0
				m.scale_min = 3.0
				m.scale_max = 3.0
				p.process_material = m
				p.modulate = Color(2.0, 0.2, 0.2) if k == 0 else Color(0.2, 2.0, 0.2)
				(g if k == 0 else holder).add_child(p)
				p.global_position = g.ppos + Vector2(-90 if k == 0 else 90, -60)
				p.process_mode = Node.PROCESS_MODE_ALWAYS
				p.emitting = true
		if g.at_frames == 400:
			var rows: Array = []
			var stack: Array = [[g, 0]]
			while not stack.is_empty():
				var it: Array = stack.pop_back()
				for c in (it[0] as Node).get_children():
					if c is CanvasLayer:
						continue
					if c is CanvasItem and int(it[1]) >= 1:
						rows.append("%s:%s:L%d" % [c.get_parent().name, c.name, (c as CanvasItem).visibility_layer])
					stack.append([c, int(it[1]) + 1])
			print("GPUPROBE lo=%s nested=%s" % [str(g.get("optical_lo")), str(rows)])
			for pn in ["probe_gpu_0", "probe_holder/probe_gpu_1"]:
				var pp: GPUParticles2D = g.get_node_or_null(pn)
				if pp != null:
					print("GPUPROBE %s emit=%s vis=%s gpos=%s ppos=%s cam=%s layer=%d g_layer=%d" % [pn, pp.emitting, pp.is_visible_in_tree(), pp.global_position.round(), g.ppos.round(), g.cam.get_screen_center_position().round(), pp.visibility_layer, g.visibility_layer])
			if DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_gpu.png")
			g.get_tree().quit()
	if Cfg.dev_args().has("--gemshot"):
		if g.at_frames == 60:
			for k in 14:
				g.pickups.drop(g.ppos + Vector2.from_angle(TAU * k / 14.0) * 150.0, "xp", 8.0 if k % 4 == 0 else 1.0)
			g.pickups.drop(g.ppos + Vector2(60, -40), "xp", 1.0)
		if g.at_frames in [72, 100] and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_gem_%d.png" % g.at_frames)
			if g.at_frames == 100:
				g.get_tree().quit()
	if Cfg.dev_args().has("--relicshot"):
		if g.at_frames == 30:
			g.pending_chests = 1
			g.ingots = 40
		if g.at_frames == 400:
			g.merchant = {"pos": g.ppos, "life": 60.0, "near": false}
			g.shop_sys.open()
			shop_hold = Array(Cfg.dev_args()).any(func(x): return str(x).begins_with("--shopids="))
		if g.at_frames == 401:
			for a in Cfg.dev_args():
				if a.begins_with("--shopids="):   # 指定商店藏品格（截卡面对照用，docs/240）：--shopids=205,30,31
					var keep: Array = g.shop_items.filter(func(it): return it.kind != "relic")
					g.shop_items.clear()
					for id in a.substr(10).split(","):
						g.shop_items.append({"kind": "relic", "id": id, "name": g.rfx.display_name(id), "desc": g.rfx.display_desc(id), "full": g.rfx.display_desc(id, true), "price": g.rfx.db.price(id, g.shop_sys.relic_mult()), "sold": false})
					g.shop_items.append_array(keep)
					for it in g.shop_items:
						g.shop_sys.ingot_desc(it)
					g.shop_ui.build(true)
		if g.at_frames == 440 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_shop.png")
			g.get_tree().quit()
	if g.state == g.S.CHOICE:
		choice_wait += 1
		var cshots: bool = Cfg.dev_args().has("--choiceshots")   # 等卡片全部翻面再截，选卡也相应推迟
		if choice_wait == 90 and cshots and DisplayServer.get_name() != "headless":
			choice_n += 1
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_choice_%d.png" % choice_n)
		if choice_wait == 40 and not choice_shot and DisplayServer.get_name() != "headless" and (g.choice_kind == "relic" or not Cfg.dev_args().has("--relicshot")):
			choice_shot = true
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_choice.png")
		if choice_wait > (95 if cshots else 45):
			choice_wait = 0
			# 机器人像真人一样偏好干员深度 / 精英化卡（70%），其余均匀随机（满员招募卡按 bot/swap，缺省不选；更换画面选「不替换」）
			var ok_i: Array = g.progression.auto_choices()
			var deep: Array = []
			for ci in ok_i:
				if g.choices[ci].kind == "prog":
					deep.append(ci)
			if g.choice_kind == "cross" and g.endg.flipped >= 0:
				pass   # 翻面中：等计时器兑现
			elif g.choice_kind == "cross" or g.choice_kind == "event":
				g.progression.pick(g.endg.bot_choice())   # 翻节点卡与事件：按路线选（docs/154，--route）
			elif g.choice_kind == "swap":
				g.progression.pick(g.progression.auto_swap_pick())
			elif g.choice_kind == "mech":
				g.progression.pick(bot_pick())
			elif not deep.is_empty() and g.rng.randf() < 0.7:
				g.progression.pick(deep[g.rng.randi() % deep.size()])
			else:
				g.progression.pick(ok_i[g.rng.randi() % ok_i.size()])
	if g.at_frames % 1200 == 0:
		print("t=%d lv=%d E%d hp=%d enemies=%d mires=%d kills=%d lamp=%d growth=%s relics=%s squad=%s fps=%d" % [g.t, g.level, g.ch.elite, g.hp, g.enemies.size(), g.mires.size(), g.kills, g.lamp, g.growth, g.relics, g.squad.ops.map(func(o): return "%s%d/%d" % [o.id, o.elite, o.prog]), Engine.get_frames_per_second()])
	for bb in g.bosses:
		if not bb.dead and not bb.invuln and not bosstest and _fr_spawn == "":
			bb.hp -= 4.0 if bosstest else 40.0
			if bb.hp <= 0.0:
				g.combat.kill(bb)
	# --winrec=<秒>（11-05 结算数字滚动录像，配 --fixed-fps 60）：机器人打到第 <秒> 秒直接进胜利结算（结局一），之后每 2 帧存 rec_<n>.png（30 fps）共 5 秒
	for a in Cfg.dev_args():
		if a.begins_with("--winrec=") and DisplayServer.get_name() != "headless":
			if _winrec_f0 < 0 and g.t >= float(a.substr(9)):
				_winrec_f0 = g.at_frames
				winshot = true   # 别让「AUTOTEST END」在进结算那一刻退出
				g.ending = "standard"
				g.endg.cur = g.ending
				g.state = g.S.WIN
			if _winrec_f0 >= 0:
				var df: int = g.at_frames - _winrec_f0
				if df % 2 == 0:
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/rec_%04d.png" % (df / 2))
				if df >= 300:
					g.get_tree().quit()
	for a in Cfg.dev_args():
		# --abandonshot（11-15 放弃探索）：第 60 帧开暂停菜单，150 帧点一下「放弃探索」截一张，170 帧确认进结算，430 帧截结算终态 shot_abandon_settle.png
		if a == "--abandonshot":
			if g.at_frames == 60:
				g.state = g.S.PAUSE
			if g.at_frames == 150:
				g._do_action("abandon")
			if g.at_frames == 160 and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_abandon_pause.png")
			if g.at_frames == 170:
				g._do_action("abandon")
			if g.at_frames == 400:
				g.settlement.skip()
			if g.at_frames == 430 and DisplayServer.get_name() != "headless":
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_abandon_settle.png")
				g.get_tree().quit()
		# --settleshot=win|lose（docs/326 寻访凭证 / 结算兑换 / 关注作者按钮截图）：配 --roster=start5 --metacells=N [--fbtoy]；
		# 第 60 帧进胜利 / 倒下（走正常局终结算：发凭证、记细胞），第 200 帧跳到结算终态，第 215 帧存 shot_settle_<win|lose>.png
		if a.begins_with("--settleshot="):
			var sw := a.substr(13) == "win"
			if g.at_frames == 60:
				winshot = true
				if sw:
					g.ending = "standard"
					g.endg.cur = g.ending
					g.state = g.S.WIN
				else:
					g.state = g.S.DEAD
				# 测试局不走局终记账：按新规则直接写本局获得（通关 1 张 / 未通关 0 张，细胞随便给个数）
				g.roster_new = {"hunt": 1} if sw else {"hunt": 0, "lost": true}
				g.meta_result = {"cells": 38 if sw else 17}
			if g.at_frames == 200:
				g.state_age = 99.0
				g.settlement.skip()
			if g.at_frames == 380 and Cfg.dev_args().has("--sharesave") and g.settlement.share_toy != null:   # 导出图（带相框时 outer_size 1:1）存进 shotdir
				g.settlement.share_toy.out_dir = g.shot_dir
				g.settlement._save_share()
			if g.at_frames == (215 if not (Cfg.dev_args().has("--shareopen") or Cfg.dev_args().has("--shareauto")) else 420) and DisplayServer.get_name() != "headless":   # 配 --shareopen：等分享卡拍照出场演完再截
				g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_settle_%s.png" % ("win" if sw else "lose"))
				g.get_tree().quit()
		# --winshot=deep：第 60 帧直接进入胜利结算并截图
		if a.begins_with("--winshot=") and g.at_frames == 60:
			winshot = true
			g.ending = a.substr(10)
			g.endg.cur = g.ending
			g.ending_new = true
			g.state = g.S.WIN
		if a.begins_with("--winshot=") and g.at_frames == 130 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_win.png")
			g.get_tree().quit()
	# --huntshot（docs/109 §12、docs/124 寻访演出截图）：配 --roster=start5 --rostertickets=1,1,1。第 60 帧进胜利结算，
	# 之后依次截 入口 → 定向选职业 → 指定干员 → 拉包 → 揭示 → 本次寻访 → 回入口，存 shot_hunt_<n>.png；无头只走流程。
	# 演出按帧计时（headhunt.clock_frames）。另加 --huntrec：从入口起每 2 帧存一张 rec_<n>.png（30 fps 录屏），到本次寻访约 1.3 秒后退出
	if Cfg.dev_args().has("--huntshot"):
		if g.at_frames == 60:
			winshot = true
			preload("res://scripts/screens/headhunt.gd").clock_frames = true
			g.ending = "standard"
			g.endg.cur = g.ending
			g.state = g.S.WIN
			g.meta_result = preload("res://scripts/core/meta.gd").run_reward(g, true)   # 结算面板的「生机细胞」行（截图用）
		if Cfg.dev_args().has("--rostertickets=0,0,0") and g.at_frames == 100 and DisplayServer.get_name() != "headless":
			g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_result_meta.png")   # 没有券：直接截结算面板
			g.get_tree().quit()
		var shoot := DisplayServer.get_name() != "headless" and not Cfg.dev_args().has("--huntnoshot")   # --huntnoshot：只走流程不存图（网页量寻访内存，docs/349）
		if g.at_frames == 100 and not g.headhunt.open:
			g.headhunt.maybe_open()   # 同结算「寻访」按钮（settlement_screen._action）；11-01 巡检：以前没打开，7 张都截成结算页
		# 新流程（10-22，单一寻访凭证）：入口 → 定向寻访 → 选职业 → 指定干员 → 拉包 → 揭示 → 本次寻访；[帧, 动作]，动作在截图之后执行
		var acts := {120: "directed", 170: "ok", 220: "ok"}
		if Cfg.dev_args().has("--huntten"):   # 十连录屏（11-08 寻访光效回归对照）：配 --rostertickets=10
			acts = {120: "ten"}
		if Cfg.dev_args().has("--huntrec"):
			var hh = g.headhunt
			if hh.mode != hunt_mode or (hh.mode == "op" and hh.idx != hunt_age / 100000):
				hunt_mode = hh.mode
				hunt_age = hh.idx * 100000
			hunt_age += 1
			if hh.mode == "bag" and hunt_age % 100000 == 60:
				hh._tap()   # 11-08 拉包要滑拉链：录屏停 1 秒后单点 = 自动拉开
			elif hh.mode == "op" and hunt_age % 100000 == 150:
				hh._advance()   # 十连逐个揭示：每名停 2.5 秒
			if g.at_frames >= 56 and (g.at_frames - 56) % 2 == 0:
				if shoot:
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/rec_%04d.png" % ((g.at_frames - 56) / 2))
				if g.headhunt.mode == "summary" or g.at_frames > 2000:   # 2000 帧兜底（十连停在逐个揭示时不录满 14000 帧）
					hunt_rec_end += 1
					if hunt_rec_end > 90:
						print("HUNTREC frames=%d" % ((g.at_frames - 56) / 2))
						g.get_tree().quit()
			if acts.has(g.at_frames):
				if g.at_frames == 170 and Cfg.dev_args().has("--huntgold"):   # 金档录屏：定向选一个还没有人的职业（近卫）
					g.headhunt.sel = g.headhunt.CLASS_ORDER.find("近卫")
				g.headhunt._act(acts[g.at_frames])
		else:
			var steps := [[110, "directed"], [160, "ok"], [210, "ok"], [270, null], [480, "skip"], [510, "ok"], [540, ""]]
			for k in steps.size():
				if g.at_frames == steps[k][0]:
					if shoot:
						g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_hunt_%d.png" % k)
					print("HUNTSHOT %d mode=%s reveal=%s open=%s vouchers=%d" % [k, g.headhunt.mode, g.headhunt.reveal_id, g.headhunt.open, int(Cfg.roster_tickets.get("hunt", 0))])
					var act = steps[k][1]
					if act is String and act == "":
						g.get_tree().quit()
					elif act != null:
						g.headhunt._act(act)
	# --akmock=<屏>（docs/125 结算 / 寻访静态样张）：第 20 帧盖一层样张画布，第 60 帧截 shot_akmock.png 退出
	for da in Cfg.dev_args():
		if str(da).begins_with("--akmock="):
			if g.at_frames == 20:
				var mk = preload("res://scripts/screens/ak_mock.gd").new()
				mk.g = g
				mk.which = str(da).substr(9)
				mk.size = g.hud.size
				g.hud.add_child(mk)
			if g.at_frames == 60:
				if DisplayServer.get_name() != "headless":
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_akmock.png")
				g.get_tree().quit()
	# --sptest：每 2 秒把全队技力充满（截图 / 观察技能特效用）
	if Cfg.dev_args().has("--sptest") and g.at_frames % 120 == 0:
		for o in g.squad.ops:
			o.fill_sp()
	if g.shot_at.has(g.at_frames) and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):   # 同上（docs/50 §51）
		g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_%d.png" % g.at_frames)
	if bosstest and g.at_frames > 610 and bm_boss.is_empty() and ba_boss.is_empty() and hd_boss.is_empty():   # --bossmoves / --bossacts 自己数、放完才退
		g.get_tree().quit()
	if (g.state == g.S.WIN and not winshot) or g.at_frames > 14000:
		print("AUTOTEST END state=%d t=%d" % [g.state, g.t])
		g.get_tree().quit()


## --bossacts=<type>[+<搭档>]（docs/142b §9 逐幕演示，tools/probes/boss_act_gifs.py 拼 gif）：第 20 帧在队长右侧刷出 Boss（伊莎玛拉直接变身、
## 伊祖米克直接扎根），按自己的 AI 出招；每 boss/acts_demo_len（7）秒把血放到下一道刻度并过卡点，最后一幕放满后退出。
## 队长不死、绕圈慢走，Boss 血不低于当前刻度（自动攻击照打，打不进下一幕）；第 30 帧起每 3 帧截一张 shot_acts_<tag>_<帧>.png
func _bossacts_step(spec: String) -> void:
	var act_len: float = Bal.v("boss/acts_demo_len", 7.0)
	if g.at_frames == 20:
		var parts: PackedStringArray = spec.split("+")
		g.ppos = Vector2(1500, 900)
		g.max_hp = 900.0
		g.hp = 900.0
		g.t = 150.0
		var learn: bool = parts[0].ends_with("_learn")   # 「izumik_learn」：伊祖米克照正式登场走 20 秒学习期（docs/435 §四.2 锁 Q 录像）
		var b = g.spawner.spawn_enemy(parts[0].trim_suffix("_learn").trim_suffix("2"), g.ppos + Vector2(260, -40))
		b.age = 5.0
		g.bosses.append(b)
		g.boss = b
		if g.final_boss == null and g.spawner.is_final_boss_type(b.type):
			g.final_boss = b
		if parts[0] == "knight_boss2":
			g.bai.setup_preview_phase2(b)   # 骑士直接二阶段（同 --bossmoves 的「2」后缀）：一阶段到半血卡点会入潮离场
		if parts.size() > 1:
			var m = g.spawner.spawn_enemy(parts[1], g.ppos + Vector2(-260, -60))
			m.age = 5.0
			b.partner = m
			m.partner = b
			g.bosses.append(m)
			ba_mate = m
		if b.type in ["ishar", "izumik"] and not learn:
			g.bai.setup_preview_phase2(b)
			b.invuln = false
		# --qfull=<秒,秒…>：登场后这些时刻把终结技充满；--qpress=<秒,秒…>：这些时刻按一下 Q；有 --qpress 时 autotest 不自动放 Q（免疫提醒录像，docs/435 §四.2）
		for a2 in Cfg.dev_args():
			if a2.begins_with("--qfull="):
				for x in a2.substr(8).split(","):
					ba_qfull.append(150.0 + float(x))
			if a2 == "--qpin":
				ba_pin = true
			if a2.begins_with("--qpress="):
				for x in a2.substr(9).split(","):
					ba_qpress.append(150.0 + float(x))
				if g.ult != null:
					g.ult.manual_q = true
		ba_boss = b
		ba_next = g.t + act_len
		print("BOSSACTS %s gates=%s" % [spec, str(b.get("gates", []))])
		return
	if g.at_frames < 20 or ba_boss.is_empty():
		return
	if g.ult != null:
		if ba_qheld:
			ba_qheld = false
			g.ult.release_q()
		if not ba_qfull.is_empty() and g.t >= float(ba_qfull[0]):
			ba_qfull.pop_front()
			g.ult.energy = g.ult.FULL
		if not ba_qpress.is_empty() and g.t >= float(ba_qpress[0]):
			ba_qpress.pop_front()
			ba_qheld = g.ult.press_q()
			if not ba_qheld:
				g.ult.q_held = false
	# --actsp2=<秒>（配乐录像 tools/boss_bgm_rec.py，docs/164 §7）：登场后这么多秒把 Boss 血放到 45% 并清掉卡点（music_director 半血切 p2），录屏录完就退出
	if ba_p2 < -1.0:
		ba_p2 = -1.0
		for a in Cfg.dev_args():
			if a.begins_with("--actsp2="):
				ba_p2 = float(a.substr(9))
	if ba_p2 >= 0.0:
		if g.t >= 150.0 + ba_p2 and not ba_boss.get("acts_p2", false):
			ba_boss.acts_p2 = true
			ba_boss.gates = []
			ba_boss.hp = ba_boss.maxhp * 0.45
		if _rec_i > 0 and _rec_left == 0:
			g.get_tree().quit()
			return
	g.hp = g.max_hp
	# 队长绕 (1500, 900) 半径 230 慢走（约 100 像素 / 秒）：站着不动时 Boss 会贴脸近战，远程招和主轴画面（火线、路线）都看不到
	g.ppos = Vector2(1500, 900) + Vector2.from_angle((g.t - 150.0) * 0.45) * 230.0
	if ba_pin:
		g.ppos = ba_boss.pos + Vector2(0, 150)   # --qpin：队长钉在 Boss 正下方 150（免疫火花录像，Boss 完整入镜）
	# 演示只看 Boss 自己：普通波次的杂兵每帧清掉（不掉经验、不计击杀）；机制小怪（部件、连线海嗣、幻影、子代、分形、骑士重生波）留着
	for o in g.enemies:
		if not o.dead and not o.boss and not o.chest and not o.get("part", false) and not o.has("web_of") and not o.has("decoy_of") and not o.feed and not o.get("song_eye", false) and not o.has("izu_dir") and o.type != "fractal" and o.age > 0.05 and not o.has("ba_keep"):
			o.dead = true
	for e in [ba_boss, ba_mate]:
		if e.is_empty() or e.dead:
			continue
		var gl: Array = e.get("gates", [])
		e.hp = maxf(e.hp, e.maxhp * ((float(gl[0]) + 0.02) if not gl.is_empty() else 0.12))
	if g.t >= ba_next:
		ba_next = g.t + act_len
		var passed := false
		for e in [ba_boss, ba_mate]:
			if e.is_empty() or e.dead or e.get("gates", []).is_empty():
				continue
			e.hp = e.maxhp * float(e.gates[0])
			g.combat.gate_pass(e)
			passed = true
		print("BOSSACTS gate t=%.1f passed=%s phase=%d" % [g.t, str(passed), int(ba_boss.phase)])
		if not passed:
			for k in ["a", "b"]:
				var v: Array = ba_ft[k]
				if v.size() > 10:
					v.sort()
					print("BOSSACTS PERF %s n=%d p50=%.2f p95=%.2f ms" % [k, v.size(), v[v.size() / 2] / 1000.0, v[int(v.size() * 0.95)] / 1000.0])
			print("BOSSACTS END %s" % spec)
			g.get_tree().quit()
			return
	if g.at_frames % 60 == 0:
		print("BOSSACTS state t=%.1f %s" % [g.t, _ba_state(ba_boss)])
	_ba_perf()
	if g.at_frames >= 30 and g.at_frames % _ba_step() == 0 and DisplayServer.get_name() != "headless" and not Cfg.dev_args().has("--noshots"):
		g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_acts_%s_%04d.png" % [spec.replace("+", "_"), g.at_frames])


## --hardendemo=<Boss>[,<秒>]（11-16 B站玩家「高伤害秒了 Boss 还得硬扛一段出招」对照录像）：第 20 帧在队长右侧刷出 Boss，
## 直接摆到最后一幕开头（偏执泡影 = 破茧后二阶段：cocoon_done、半血、act_min 取最后一项 25 秒），登场 <秒>（缺省 3；-1 = 不打，普通构筑照常打）时
## 一发打空血量（模拟玻璃大炮秒杀，gate_clamp 截在剩 3%）。队长绕圈慢走、血量不低于 70%（照常挨打，看得见掉血；不会倒下）。Boss 倒下 4 秒后退出。
## 对照旧行为：--bal=boss/last_hold_max=0 --bal=boss/last_auto_kill=0（护盾撑满这一幕最短时长、剩 3% 要补刀）
func _hardendemo_step(spec: String) -> void:
	var parts: PackedStringArray = spec.split(",")
	var burst_at: float = float(parts[1]) if parts.size() > 1 else 3.0
	if g.at_frames == 20:
		g.ppos = Vector2(1500, 900)
		g.max_hp = 900.0
		g.hp = 900.0
		g.t = 150.0
		var b = g.spawner.spawn_enemy(parts[0], g.ppos + Vector2(260, -40))
		b.age = 5.0
		g.bosses.append(b)
		g.boss = b
		if g.final_boss == null and g.spawner.is_final_boss_type(b.type):
			g.final_boss = b
		if b.type == "paranoia":
			b.cocoon_done = true
			g.bai.setup_preview_phase2(b)
		b.gates = []
		var ams: Array = b.get("act_mins", [])
		if not ams.is_empty():
			b.act_min = float(ams[-1])
			b.act_mins = []
		b.act_t = 0.0
		b.last_done = false
		b.gate_hold = false
		b.hp = b.maxhp * 0.5
		hd_boss = b
		hd_t0 = g.t
		print("HARDENDEMO %s act_min=%.1f maxhp=%.0f" % [parts[0], float(b.act_min), float(b.maxhp)])
		return
	if g.at_frames < 20 or hd_boss.is_empty():
		return
	g.hp = maxf(g.hp, g.max_hp * 0.7)   # 主控保护单发 ≤40% / 2 秒 ≤68%：留 70% 底，演示不会倒下
	g.ppos = Vector2(1500, 900) + Vector2.from_angle((g.t - 150.0) * 0.45) * 230.0
	for o in g.enemies:
		if not o.dead and not o.boss and not o.chest and not o.get("part", false) and not o.has("decoy_of") and o.age > 0.05:
			o.dead = true   # 普通波次的杂兵清掉，只看 Boss
	var b: Dictionary = hd_boss
	if burst_at >= 0.0 and not b.dead and not b.get("hd_burst", false) and g.t >= hd_t0 + burst_at:
		b.hd_burst = true
		for k in 400:   # 玻璃大炮：连打到护盾升起（单发会被防御 / 承伤倍率 / 伤害上限削掉）
			if b.dead or b.get("gate_hold", false) or b.get("part", false):
				break
			g.combat.damage(b, b.maxhp * 0.5, {})
		print("HARDENDEMO burst t=%.1f hp=%.3f hold=%s" % [g.t - hd_t0, b.hp / b.maxhp, str(b.get("gate_hold", false))])
	if not b.dead and not b.invuln and not b.get("part", false) and b.get("hd_burst", false) and not b.get("gate_hold", false):
		# 队伍持续输出（演示队长单人太弱）：每秒 1.2% 最大生命，过 gate_clamp（护盾期打不动；旧行为护盾碎后 3% 约 2.5 秒补完）
		var dd: float = g.combat.gate_clamp(b, b.maxhp * 0.012 * minf(g.get_process_delta_time(), 0.05))
		b.hp -= dd
		if b.hp <= 0.0:
			b.hp = 0.0
			var bh = g.bai.boss(b.type)
			if bh == null or not bh.on_lethal(b):
				g.combat.kill(b)
	if g.at_frames % 30 == 0 and not b.dead:
		print("HARDENDEMO t=%.1f hp=%.3f hold=%s act_t=%.1f buls=%d warns=%d php=%.0f" % [g.t - hd_t0, b.hp / b.maxhp, str(b.get("gate_hold", false)), float(b.act_t),
			g.ebullets.filter(func(x): return x.get("src_type", "") == b.type and x.life > 0.0).size(), g.warns.size(), g.hp])
	if b.dead and hd_dead_t < 0.0:
		hd_dead_t = g.t
		hd_dead_f = g.at_frames
		print("HARDENDEMO dead t=%.1f" % (g.t - hd_t0))
	if (hd_dead_t >= 0.0 and g.at_frames >= hd_dead_f + 240) or g.t >= hd_t0 + 75.0:
		print("HARDENDEMO END")
		if Sfx.trace_on and not _rec_dumped:
			print("SFXTRACE " + JSON.stringify({"frame0": _rec_f0, "trace": Sfx.trace}))   # 录屏没录满就退：这里补打音效记录（tools/harden_rec.py 混音）
		g.get_tree().quit()


## --shotstep=N：每 N 帧截一张（缺省 3；激光收尾等要逐帧看时用 1）
func _ba_step() -> int:
	for a in Cfg.dev_args():
		if a.begins_with("--shotstep="):
			return maxi(1, int(a.substr(11)))
	return 3


## --bossacts 帧时（协调人 10-25：每只 Boss 改完同局轮换量 P50 / P95）：记上一帧到这一帧的真实用时，按上一帧所用画法分桶；
## 轮换（--perfab=N，每 N 帧切 g.perf_alt）后的头 2 帧不记（切换那一帧混着两种画法）
var ba_sw := 0
func _ba_perf() -> void:
	var ab: int = 0
	for a in Cfg.dev_args():
		if a.begins_with("--perfab="):
			ab = int(a.substr(9))
	if ab <= 0:
		return
	var now: int = Time.get_ticks_usec()
	if ba_us > 0 and g.at_frames - ba_sw > 2 and g.at_frames > 80:
		ba_ft["b" if g.perf_alt else "a"].append(now - ba_us)
	ba_us = now
	if g.at_frames % ab == 0:
		g.perf_alt = not g.perf_alt
		ba_sw = g.at_frames


## 演示日志：主轴状态的个数（火线 / 路线 / 幻影 / 网 / 泪 / 子代 / 强化层 / 冰柱 / 同步护盾），核对 gif 里该出现的东西有没有出现
func _ba_state(e: Dictionary) -> String:
	var out: Array = ["act=%d" % int(e.get("gates_passed", 0)), "phase=%d" % int(e.phase)]
	for k in ["fire_lines", "paths", "stakes", "batch", "eyes"]:
		if e.has(k):
			out.append("%s=%d" % [k, e[k].size()])
	for k in ["web_n", "izu_stacks", "absorb_n", "pair_shield", "drop_until", "aura_off_until", "kcold", "brk_label"]:
		if e.has(k):
			out.append("%s=%s" % [k, str(e[k])])
	if g.has_meta("boss_decoys"):
		out.append("decoys=%d" % g.get_meta("boss_decoys").size())
	return " ".join(out)


## --bossmoves=<type>[2]：逐招验收（docs/95 §12）。主控不动（autotest 模式没有移动输入），每招：force_move → 预警 60% 截图 → 结算后 8 帧截图
func _bossmoves_step(spec: String) -> void:
	var headless: bool = DisplayServer.get_name() == "headless"
	if g.at_frames == 20:
		bm_tag = spec
		var parts: PackedStringArray = spec.split("+")
		var type: String = parts[0].trim_suffix("2")
		g.ppos = Vector2(1500, 900)
		g.max_hp = 900.0
		g.hp = 900.0
		g.t = 150.0
		var b = g.spawner.spawn_enemy(type, g.ppos + Vector2(230, -40))
		b.age = 5.0
		if parts[0].ends_with("2"):
			g.bai.setup_preview_phase2(b)
			b.invuln = false
			b.channel = 0.0
		g.bosses.append(b)
		g.boss = b
		if g.final_boss == null and g.spawner.is_final_boss_type(b.type):
			g.final_boss = b
		bm_boss = b
		if parts.size() > 1:
			var m = g.spawner.spawn_enemy(parts[1], g.ppos + Vector2(-200, -60))
			m.age = 5.0
			b.partner = m
			m.partner = b
			g.bosses.append(m)
			bm_mate = m
		var h = g.bai.boss(type)
		bm_list = h.demo_moves(b) if h != null else []
		for a in Cfg.dev_args():
			if a.begins_with("--bossonly="):   # 只放这几招，按给出的顺序、可重复（逗号分隔；录修后短片 / 改前改后对照用，docs/215、docs/212 §5）
				bm_list = Array(a.substr(11).split(","))
		bm_next_t = g.t + 1.0
		print("BOSSMOVES %s moves=%s" % [spec, str(bm_list)])
		return
	if g.at_frames < 20 or bm_boss.is_empty():
		return
	var e: Dictionary = bm_boss
	e.hp = e.maxhp if e.phase == 1 or e.type != "knight_boss" else e.maxhp * 0.5   # 别让它死；骑士二阶段保持重生血量
	if not bm_mate.is_empty():
		bm_mate.hp = bm_mate.maxhp
		bm_mate.wind = maxf(bm_mate.get("wind", 0.0), 0.5)   # 搭档只当「统一」的另一端，不出招
		if bm_state == "idle":
			bm_mate.pos = g.ppos + Vector2(-200, -60)
	var mine: Array = g.warns.filter(func(w): return is_same(w.owner, e))
	match bm_state:
		"idle":
			if bm_i >= bm_list.size():
				if g.at_frames % 10 == 0:
					print("BOSSMOVES END %s shots=%d" % [bm_tag, bm_i])
					g.get_tree().quit()
				return
			if g.t < bm_next_t or not mine.is_empty():
				return
			e.wind = 0.0
			e.cdt = 0.0
			e.stun = 0.0
			e.break_t = 0.0
			e.dash_t = 0.0
			e.kb = Vector2.ZERO
			e.kb_self = false
			e.pos = g.ppos + Vector2(230, -40)   # 每招都从主控右上 230 处放，截图里本体和预警都在画面内（冲锋 / 迫近会把它带远）
			var name: String = str(bm_list[bm_i])
			var dir: Vector2 = (g.ppos - e.pos).normalized()
			if g.bai.boss(e.type).force_move(e, name, dir, e.pos.distance_to(g.ppos)):
				bm_state = "warn"
				bm_shot = false
				print("BOSSMOVES fire %s" % name)
			else:
				print("BOSSMOVES skip %s" % name)
				bm_i += 1
		"warn":
			var prog := 0.0
			var any_done := false
			for w in mine:
				prog = maxf(prog, w.t / w.dur)
				any_done = any_done or w.done
			if mine.is_empty():
				any_done = true
			if prog >= 0.6 and not bm_shot and not any_done:
				bm_shot = true
				if not headless:
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_bossmove_%s_%s.png" % [bm_tag, str(bm_list[bm_i])])
			if any_done:
				bm_state = "hit"
				bm_hit_at = g.at_frames + 8
		"hit":
			if g.at_frames >= bm_hit_at:
				if not headless:
					g.get_viewport().get_texture().get_image().save_png(g.shot_dir + "/shot_bossmove_%s_%s_hit.png" % [bm_tag, str(bm_list[bm_i])])
				bm_i += 1
				bm_state = "idle"
				bm_next_t = g.t + 2.5   # 等连发 / 冲刺 / 冲击环都收完再放下一招


## 平衡测试用的简单 AI：躲开贴身的敌人、保持在挥伞距离、捡掉落物
func bot_move() -> Vector2:
	var push := Vector2.ZERO
	var nearest_d := 99999.0
	var nearest_p := g.ppos
	for j in g.enemies_sys.query(g.ppos, 220.0):
		var e: Dictionary = g.enemies[j]
		if e.dead or e.type == "duck":
			continue   # 鸭爵不攻击，不躲
		var d: Vector2 = g.ppos - e.pos
		var l := d.length()
		if l < nearest_d:
			nearest_d = l
			nearest_p = e.pos
		var danger: float = 48.0 + e.r
		if l < danger and l > 0.01:
			push += d / l * (danger - l) / danger * (3.0 if (e.elite or e.boss) else 1.0)
		# 远程怪：像真人一样不站在它射程里干等（保持在它射程外沿）
		if e.ai == "ranged" and not e.boss and l > 0.01 and l < e.range + 20.0:
			push += d / l * 0.6
	# 低血量：远离敌群重心，先活下来再打
	if g.hp < g.max_hp * 0.5:
		var cen := Vector2.ZERO
		var cn := 0
		for j in g.enemies_sys.query(g.ppos, 320.0):
			var e2: Dictionary = g.enemies[j]
			if not e2.dead:
				cen += e2.pos
				cn += 1
		if cn > 0:
			var away: Vector2 = g.ppos - cen / cn
			if away.length() > 1.0:
				push += away.normalized() * (1.6 if g.hp < g.max_hp * 0.3 else 0.9)
	# 躲开招式预警、溟痕与敌方弹幕（让自测更接近真人）
	for w in g.warns:
		if w.done:
			continue
		var dv: Vector2 = g.ppos - w.pos
		if w.shape == "circle" and dv.length() < w.r + 30.0:
			push += (dv.normalized() if dv.length() > 1.0 else Vector2.RIGHT) * 1.4
		elif w.shape == "line":
			var b2: Vector2 = w.pos + Vector2.from_angle(w.ang) * w.len
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(g.ppos, w.pos, b2)
			if cp.distance_to(g.ppos) < w.wid + 40.0:
				var away: Vector2 = g.ppos - cp
				push += (away.normalized() if away.length() > 1.0 else Vector2.from_angle(w.ang).orthogonal()) * 1.4
		elif w.shape == "cone" and dv.length() < w.r + 30.0:
			push += dv.normalized() * 1.4
	for m in g.mires:
		var dm: Vector2 = g.ppos - m.pos
		if dm.length() < m.r + 24.0:
			push += dm.normalized() * 2.0
	for bl in g.ebullets:
		if bl.life <= 0.0 or bl.pos.distance_to(g.ppos) > 170.0:
			continue
		var toward: Vector2 = (g.ppos - bl.pos)
		if bl.vel.dot(toward) <= 0.0:
			continue
		# 只躲会打到自己的子弹：算它的直线路径离自己多近，往远离路径的一侧闪
		var vdir: Vector2 = bl.vel.normalized()
		var along: float = toward.dot(vdir)
		var side: Vector2 = toward - vdir * along
		var miss: float = side.length()
		if miss < bl.r + 40.0:
			var sdir: Vector2 = side.normalized() if miss > 1.0 else vdir.orthogonal()
			var urgency: float = clampf(1.0 - along / 170.0, 0.3, 1.0)
			push += sdir * 1.6 * urgency
	var pull := Vector2.ZERO
	var best := 260.0
	for g_item in g.gems:
		if g_item.kind == "pack" and g.hp > g.max_hp * Bal.v("crate/bot_below", 0.85):
			continue   # 应急补给：残血才去捡（docs/133 §6）
		var gd: float = g_item.pos.distance_to(g.ppos)
		var w: float = gd * (0.4 if (g_item.kind == "oil" and g.lamp < 60.0) or g_item.kind == "chest" or g_item.kind == "pack" else 1.0)
		if w < best:
			best = w
			pull = (g_item.pos - g.ppos).normalized() * 0.7
	if g.hp > g.max_hp * 0.5:
		for bb in g.bosses:
			if not bb.dead and not bb.invuln and bb.pos.distance_to(g.ppos) > 90.0:
				pull = (bb.pos - g.ppos).normalized() * 0.8
				break
	if not g.merchant.is_empty() and g.merchant.pos.distance_to(g.ppos) < 500.0 and not g.merchant.near:
		pull = (g.merchant.pos - g.ppos).normalized() * 0.9
	for e in g.enemies:
		if e.chest and not e.dead and e.pos.distance_to(g.ppos) < 400.0:
			pull = (e.pos - g.ppos).normalized() * 0.8
			break
	for m in g.mechs:
		pull = m.bot_pull(pull)   # 主题机制（docs/364 §6）：引航灯标
	var dk: Vector2 = g.duck.chase_dir(g.ppos) if g.duck != null else Vector2.ZERO
	if dk != Vector2.ZERO:
		pull = dk   # 鸭爵：追得到就优先追（docs/216 §11）
	if pull == Vector2.ZERO and nearest_d > 100.0 and nearest_d < 99999.0 and g.hp > g.max_hp * 0.4:
		pull = (nearest_p - g.ppos).normalized() * 0.5
	var mv := push * 2.2 + pull
	for m in g.mechs:
		mv = m.bot_steer(self, mv)   # 主题机制（docs/364 §6）：黑潮缩圈（贴圈边 / 出圈时回圈、出圈 0.5 秒冲刺）
	# 溟痕：像真人玩家一样绕开（在里面时全力往外走）；放在回圈之后，回圈时也照样绕开（2026-09-27：放在前面时外推被回圈一起削掉，机器人直穿圈边溟痕，溟痕 / 侵蚀死亡变多）
	for m in g.mires:
		var md: Vector2 = g.ppos - m.pos
		var ml := md.length()
		if ml < m.r + 50.0 and ml > 0.01:
			mv += md / ml * (2.5 if ml < m.r else 1.2)
	if mv.length() < 0.15:
		mv = Vector2.from_angle(g.t * 0.3) * 0.3
	return mv


func _sfx_win() -> void:
	sfx_win_t = floorf(g.t / 30.0) * 30.0
	var d := {}   # 音名 -> [请求, 实播]
	for n in Sfx.sfx_by:
		var pr: Array = sfx_win_prev.get(n, [0, 0])
		var k: int = int(Sfx.sfx_by[n][0]) - int(pr[0])
		if k > 0:
			d[n] = [k, int(Sfx.sfx_by[n][1]) - int(pr[1])]
		sfx_win_prev[n] = [int(Sfx.sfx_by[n][0]), int(Sfx.sfx_by[n][1])]
	print("SFXWIN t=%d %s" % [int(sfx_win_t), JSON.stringify(d)])
	print("SFXOP t=%d %s" % [int(sfx_win_t), JSON.stringify(Sfx.sfx_op)])   # 累计：干员动作 -> 实际文件 / 音量 / 音高


func _perf_sample() -> void:
	var rid: RID = g.get_viewport().get_viewport_rid()
	if not perf_on:
		perf_on = true
		RenderingServer.viewport_set_measure_render_time(rid, true)
		for a in Cfg.dev_args():
			if a == "--perfmin":
				perf_min = true
			elif a.begins_with("--perfab="):
				perf_ab = int(a.substr(9))
			elif a.begins_with("--danmakuab="):
				g.set_meta("danmaku_ab", maxi(1, int(a.substr(12))))   # Boss 弹幕第二版同局轮换（render/boss_bullet_draw.gd，docs/306 §8）
			elif a == "--perfline":
				perf_line = true
			elif a.begins_with("--perfdump="):
				perf_dump = FileAccess.open(a.substr(11), FileAccess.WRITE)
				if perf_dump != null:
					perf_dump.store_line("frame,t,ft,rcpu,gpu,alt,steps,en,bul,ebul,fx,texts,gems,warns,mires,boss,final,dcalls,objs,ph_main,ph_draw,ph_wait," + ",".join(PERF_DUMP_KEYS))
					RenderingServer.frame_pre_draw.connect(func(): ph_pre = Time.get_ticks_usec())
					RenderingServer.frame_post_draw.connect(func(): ph_post = Time.get_ticks_usec())
	var now := Time.get_ticks_usec()
	if perf_last > 0 and g.state == g.S.PLAY and not A_.late_log:
		A_.late_log = true
	if perf_last > 0 and g.state == g.S.PLAY and (g.rt_from < 0.0 or g.realtime):   # --rtfrom：快进段不记
		var w := "0-8" if g.t < 480.0 else ("8-10" if g.t < 600.0 else "10+")
		if perf_min:
			w = "m%02d" % int(g.t / 60.0) + ("F" if g.final_boss != null and not g.final_boss.dead else "")   # --perfmin：按游戏分钟分段，F = 最终 Boss 在场
		if partab > 0:
			w += "/p1" if g.optical.particles.active else "/p0"
		if matab > 0:
			w += "/m0" if g.optical.grains.mat_off else "/m1"
		if grainab > 0:
			w += "/g0" if g.optical.grains.off else "/g1"
		if iceab > 0:
			w += "/i0" if IceGrains.ice_off else "/i1"
		if advab > 0:
			w += "/a1" if adv_on else "/a0"
		if samiab > 0:
			w += "/w0" if g.map.look_off else "/w1"
		if stackab > 0:
			w += "/sx" if g.at_frames - stack_sw <= 3 else "/s%d" % (g.optical.ab_mask | (128 if Cfg.render_scaled else 0))   # 采样在轮换之前：记的是上一帧所用掩码
		if bulfxab > 0:
			w += "/b0" if g.world.bulfx.off else "/b1"   # --bulfxab：上一帧的子弹出现 / 消失画面开关
		if fxab > 0:
			w += "/fs0" if fx_alt else "/fsN"   # --fxab：上一帧的特效显示档（轮换在采样之后）
		if tierab > 0:
			w += "/t0" if g.vfx.tier_off else "/t1"   # --tierab：上一帧的命中三档开关
		if fx1ab > 0:
			w += "/fx1" if g.optical.fx1 else "/fx0"   # --fx1ab：上一帧的特效处理开关（轮换在采样之后）
		if opticalab > 0:
			w += "/opt" if g.optical_on else "/base"   # --opticalab：上一帧是否在光学观感下画的（轮换在采样之后）
		if vfxab > 0:
			w += "/on" if g.vfx.p2 else "/off"   # --vfxab：上一帧是在哪个模式下画的（轮换在采样之后）
		if Dc.ab_every > 0:
			w += "/d0" if Dc.ab_alt else "/dN"   # --clutterab：上一帧按哪一档画的（轮换在采样之后）
		if _optab > 0:
			w += "/old" if g.opt_old != 0 else "/new"   # --optab：这一帧（上一帧的模拟与绘制）走的是旧 / 新实现
		if perf_ab > 0:
			w += "/b" if g.perf_alt else "/a"
		if g.world.wd_ab > 0:
			w += "/wd0" if g.world.wd_mask != 0 else "/wd1"   # --wdab：上一帧世界绘制走旧 / 新写法（docs/319 §22）
		if g.world._lr_ab > 0:
			w += "/ft0" if g.world._ft_force_off else "/ft1"   # --lrab：上一帧敌方顶层 + 队长剪影关 / 开（docs/226 §4）   # --perfab：上一帧是在哪个实现下跑的（轮换在采样之后）
		if not perf.has(w):
			perf[w] = {"ft": PackedFloat32Array(), "net": PackedFloat32Array(), "rcpu": PackedFloat32Array(), "gpu": PackedFloat32Array(), "en": PackedInt32Array(), "dc": PackedInt32Array(), "stage": {}, "slow_stage": {}, "slow_n": 0,
				"sfx0": _sfx_snap(), "fps40": 0}
		var d: Dictionary = perf[w]
		d.ft.append((now - perf_last) / 1000.0)
		d.net.append((now - perf_last - (g.test_us - perf_test)) / 1000.0)   # 扣掉机器人和自测，约等于真人玩的帧时
		d.rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		d.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		d.en.append(g.enemies.size())
		d.dc.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))   # 上一帧的绘制调用数
		if (now - perf_last) > 25000:
			d.fps40 += 1   # 帧时间 > 25 毫秒（低于 40 fps）
		var ft: float = (now - perf_last) / 1000.0
		var br := {}
		if g.prof_on:
			for k in g.prof:
				var v: int = int(g.prof[k]) - int(perf_prev.get(k, 0))
				if v > 0:
					br[k] = v / 1000.0
					d.stage[k] = float(d.stage.get(k, 0.0)) + v / 1000.0
					if ft >= 33.3:
						d.slow_stage[k] = float(d.slow_stage.get(k, 0.0)) + v / 1000.0
		if perf_dump != null:
			var row := PackedStringArray([str(g.at_frames), str(snappedf(g.t, 0.01)), str(snappedf(ft, 0.01)),
				str(snappedf(RenderingServer.viewport_get_measured_render_time_cpu(rid), 0.01)), str(snappedf(RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.01)),
				str(int(g.perf_alt) + 2 * int(g.opt_old != 0) + 4 * int(g.world.bulfx.off)), str(g.upd_n - perf_upd), str(g.enemies.size()), str(g.bullets.size()), str(g.ebullets.size()), str(g.fx.size()), str(g.texts.size()),
				str(g.gems.size()), str(g.warns.size()), str(g.mires.size()), str(g.bosses.size()), str(int(g.final_boss != null and not g.final_boss.dead)),
				str(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))), str(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))])
			row.append_array([str((ph_pre - perf_last) / 1000.0), str((ph_post - ph_pre) / 1000.0), str((now - ph_post) / 1000.0)])
			for k in PERF_DUMP_KEYS:
				row.append(str(snappedf(float(br.get(k, 0.0)), 0.01)))
			perf_dump.store_line(",".join(row))
		if perf_line:
			# --perfline：逐帧「帧号,游戏秒,帧时,敌人数,最终 Boss 在场,绘制调用,掩码」，攒 60 帧打一行 PF（网页没有 --perfdump 的文件，走控制台；每帧一次 print 在网页上本身就贵）
			perf_line_buf.append("%d,%.1f,%.2f,%d,%d,%d,%d" % [g.at_frames, g.t, ft, g.enemies.size(), int(g.final_boss != null and not g.final_boss.dead), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), g.optical.ab_mask if g.optical != null else 0])
			if perf_line_buf.size() >= 60:
				print("PF " + " ".join(perf_line_buf))
				perf_line_buf.clear()
		if ft >= 33.3:
			d.slow_n += 1
			perf_slow.append({"t": snappedf(g.t, 0.1), "ft": snappedf(ft, 0.1), "en": g.enemies.size(), "kills": g.kills - perf_kills,
				"ebul": g.ebullets.size(), "warns": g.warns.size(), "fx": g.fx.size(), "gems": g.gems.size(), "mires": g.mires.size(), "boss": g.bosses.size(), "btypes": g.bosses.filter(func(b): return not b.dead).map(func(b): return str(b.type)), "stage": _top_stages(br, 8)})
			if perf_slow.size() > 400:
				perf_slow.sort_custom(func(a, b): return a.ft > b.ft)
				perf_slow.resize(100)
	if g.prof_on:
		perf_prev = g.prof.duplicate()
	perf_kills = g.kills
	perf_test = g.test_us
	perf_upd = g.upd_n
	perf_last = now
	if perf_ab > 0 and g.at_frames % perf_ab == 0:
		g.perf_alt = not g.perf_alt
		PlayClockT.test_legacy = g.perf_alt   # --perfab=N：每 N 帧轮换 g.perf_alt（/b = 旧的 PlayClock 切步与顿帧规则，同局对照，docs/50 §10）


## 各段：帧数、帧时间中位 / 最差 1%（P99）/ 最大、渲染 CPU 中位 / P99、GPU 中位 / P99（毫秒）、敌人数中位 / 峰值
func _perf_summary() -> Dictionary:
	var out := {}
	for w in perf:
		var d: Dictionary = perf[w]
		var fsum := 0.0
		var over := 0
		for x in d.ft:
			fsum += x
			if x > 16.7:
				over += 1
		var nsum := 0.0
		var nover := 0
		for x in d.net:
			nsum += x
			if x > 16.7:
				nover += 1
		out[w] = {"n": d.ft.size(), "ft_mean": snappedf(fsum / maxf(1.0, d.ft.size()), 0.01), "ft_med": _pct(d.ft, 0.5), "ft_p95": _pct(d.ft, 0.95), "ft_p99": _pct(d.ft, 0.99), "ft_max": _pct(d.ft, 1.0),
			"over16_pct": snappedf(100.0 * over / maxf(1.0, d.ft.size()), 0.1),
			"net_mean": snappedf(nsum / maxf(1.0, d.net.size()), 0.01), "net_med": _pct(d.net, 0.5), "net_p95": _pct(d.net, 0.95), "net_p99": _pct(d.net, 0.99), "net_over16_pct": snappedf(100.0 * nover / maxf(1.0, d.net.size()), 0.1),
			"rcpu_med": _pct(d.rcpu, 0.5), "rcpu_p99": _pct(d.rcpu, 0.99), "gpu_med": _pct(d.gpu, 0.5), "gpu_p99": _pct(d.gpu, 0.99),
			"en_med": _pct(d.en, 0.5), "en_peak": _pct(d.en, 1.0), "dc_med": _pct(d.dc, 0.5), "slow_n": d.slow_n,
			"stage_ms": _per_frame(d.stage, d.ft.size()), "slow_stage_ms": _per_frame(d.slow_stage, d.slow_n),
			"below40_pct": snappedf(100.0 * d.fps40 / maxf(1.0, d.ft.size()), 0.1), "sfx": _sfx_delta(d.sfx0)}
	perf_slow.sort_custom(func(a, b): return a.ft > b.ft)
	out["slow_top"] = perf_slow.slice(0, 25)
	out["realtime"] = g.realtime
	out["mem"] = {"static_peak_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0, 0.1),
		"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"tex_mb": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1)}   # 内存峰值（docs/396 §14 实测）
	var bf = g.world.bulfx
	out["bulfx"] = {"spawn": bf.stat_spawn, "die": bf.stat_die, "why": bf.stat_why, "grains": bf.stat_grains}   # 子弹出现 / 消失画面计数（render/bullet_fx.gd）
	out["hitstop"] = g.vfx.stop_stat   # 顿帧：kind -> [请求, 实给, 实给秒数]（docs/50 §10）
	var sfx: Node = g.get_node_or_null("/root/Sfx")
	if sfx != null and "sfx_by" in sfx and not sfx.sfx_by.is_empty():
		out["sfx_by_cat"] = _sfx_cats(sfx.sfx_by)
		var names: Array = sfx.sfx_by.keys()
		names.sort_custom(func(x, y): return sfx.sfx_by[x][0] > sfx.sfx_by[y][0])
		var top := {}
		for n in names.slice(0, 20):
			top[n] = sfx.sfx_by[n]
		out["sfx_by_top"] = top   # 音名 -> [请求, 实播, 合并, 丢弃, 降音量]
	out["video"] = {"bloom": Cfg.bloom, "dof": Cfg.dof, "normal_maps": Cfg.normal_maps, "water_filter": Cfg.water_filter,
		"size": str(g.get_viewport().get_visible_rect().size), "window": str(DisplayServer.window_get_size())}
	return out


func _pct(a, q: float) -> float:
	if a.size() == 0:
		return 0.0
	var b: Array = Array(a)
	b.sort()
	return snappedf(float(b[mini(b.size() - 1, int(q * (b.size() - 1) + 0.5))]), 0.01)


## 分段耗时按帧平均（毫秒 / 帧），从大到小
func _per_frame(tot: Dictionary, n: int) -> Dictionary:
	var out := {}
	var ks: Array = tot.keys()
	ks.sort_custom(func(a, b): return tot[a] > tot[b])
	for k in ks:
		out[k] = snappedf(float(tot[k]) / maxf(1.0, float(n)), 0.01)
	return out


func _top_stages(br: Dictionary, n: int) -> Dictionary:
	var ks: Array = br.keys()
	ks.sort_custom(func(a, b): return br[a] > br[b])
	var out := {}
	for k in ks.slice(0, n):
		out[k] = snappedf(br[k], 0.1)
	return out


## 音效计数（sfx.gd 的 sfx_stat：实际播放 / 同名合并 / 满槽丢弃 / 抢占 / 降音量 / 同时发声峰值）；--perf 按段给增量
func _sfx_snap() -> Dictionary:
	var sfx: Node = g.get_node_or_null("/root/Sfx")
	if sfx == null or not ("sfx_stat" in sfx):
		return {}
	return sfx.sfx_stat.duplicate()


func _sfx_delta(s0: Dictionary) -> Dictionary:
	var s1 := _sfx_snap()
	var out := {}
	for k in s1:
		if k == "voices_max":
			out[k] = s1[k]
		else:
			out[k] = int(s1[k]) - int(s0.get(k, 0))
	return out


## 音效按类别汇总：命中 / 击杀 / 拾取 / 受击 / 干员普攻 / 干员技能 / 敌人 / Boss 与演出 / 其他；每类 [请求, 实播, 合并, 丢弃, 降音量]
func _sfx_cats(by: Dictionary) -> Dictionary:
	var out := {}
	for n in by:
		var c := "其他"
		if n == "hit" or n.ends_with("_hit"):
			c = "命中"
		elif n == "kill":
			c = "击杀"
		elif n == "pickup":
			c = "拾取"
		elif n == "hurt" or n == "heartbeat":
			c = "受击"
		elif n.begins_with("op_") and (n.ends_with("_s1") or n.ends_with("_s2") or n.ends_with("_s3") or n.ends_with("_big")):
			c = "干员技能"
		elif n.begins_with("op_") or n == "swing":
			c = "干员普攻"
		elif n.begins_with("enemy_"):
			c = "敌人"
		elif n.begins_with("boss_") or n.begins_with("cue_") or n.ends_with("_break") or n == "roar":
			c = "Boss 与演出"
		if not out.has(c):
			out[c] = [0, 0, 0, 0, 0]
		for i in 5:
			out[c][i] += int(by[n][i])
	return out


## --clutterlog（配 --shots）：截图的同一帧写 shot_<帧>.json——画面上各类东西的数量与拥挤度（tools/late_clutter.py 量后期画面杂乱）。
## 只读状态，不改对局
func _clutter_log() -> void:
	var ct: Transform2D = g.get_viewport().get_canvas_transform()
	var vs: Vector2 = g.get_viewport_rect().size
	var scr := Rect2(Vector2.ZERO, vs)
	var on := func(p: Vector2) -> bool: return scr.has_point(ct * p)
	var en := 0
	var en_on := 0
	var el_on := 0
	var dash_full := 0
	var dash_dim := 0
	for e in g.enemies:
		if e.dead:
			continue
		en += 1
		if on.call(e.pos):
			en_on += 1
			if e.elite or e.boss:
				el_on += 1
		if e.get("dash_w", 0.0) > 0.0 and e.has("dash_dir"):
			if e.get("tell_dim", false):
				dash_dim += 1
			else:
				dash_full += 1
	var kinds := {}
	var fx_friend := 0
	var fx_foe := 0
	var by_op := {}   # 后期特效分账：干员 → {帧条名: 条数}（g.fx 里该干员出手生成的帧条，vfx 记的 sop）
	for f in g.fx:
		var foe: bool = f.get("enemy", false) or g.world.FOE_KINDS.has(f.kind)
		var key: String = ("foe:" if foe else "") + str(f.kind)
		kinds[key] = int(kinds.get(key, 0)) + 1
		if f.has("sop") and f.life > 0.0:
			var bo: Dictionary = by_op.get(str(f.sop), {})
			var nm: String = str(f.get("name", f.kind))
			bo[nm] = int(bo.get(nm, 0)) + 1
			by_op[str(f.sop)] = bo
		if foe:
			fx_foe += 1
		else:
			fx_friend += 1
	var ops := []
	for o in g.squad.ops:
		var pk := {}
		for f in o.pfx:
			pk[str(f.kind)] = int(pk.get(str(f.kind), 0)) + 1
		ops.append({"id": o.id, "leader": o.is_leader, "pfx": o.pfx.size(), "kinds": pk})
	var wfull := 0
	var wdim := 0
	for w in g.warns:
		if w.get("dim", false):
			wdim += 1
		else:
			wfull += 1
	var eb_on := 0
	for b in g.ebullets:
		if on.call(b.pos):
			eb_on += 1
	var gems_on := 0
	for gm in g.gems:
		if on.call(gm.pos):
			gems_on += 1
	var lp: Vector2 = ct * g.ppos
	var d := {"frame": g.at_frames, "t": snappedf(g.t, 0.01), "enemies": en, "enemies_on": en_on, "elite_boss_on": el_on,
		"bosses": g.bosses.filter(func(b): return not b.dead).map(func(b): return str(b.type)),
		"fx": g.fx.size(), "fx_friend": fx_friend, "fx_foe": fx_foe, "fx_kinds": kinds, "ops": ops, "fx_by_op": by_op,
		"bullets": g.bullets.size(), "ebullets": g.ebullets.size(), "ebullets_on": eb_on, "lobs": g.lobs.size(), "shocks": g.shocks.size(),
		"warns_full": wfull, "warns_dim": wdim, "dash_full": dash_full, "dash_dim": dash_dim, "texts": g.texts.size(),
		"texts_drawn": g.hud_view.clarity_text_drawn,
		"gems_on": gems_on, "mires": g.mires.size(), "snow": g.map.snow.size(),
		"env_dim": snappedf(g.world.env_dim, 0.001), "env_crowd": snappedf(g.world.env_crowd, 0.001), "dl": g.optical.dl_stat.duplicate() if g.optical != null else {},   # docs/251：环境压暗系数、照地光分账
		"crowd": snappedf(g.world.crowd, 0.001), "ecrowd": snappedf(g.world.ecrowd, 0.001), "dcrowd": snappedf(g.world.dcrowd, 0.001),
		"fx_dim": snappedf(g.world.fx_dim, 0.001), "declutter": Dc.level(), "leader_scr": [lp.x, lp.y], "lamp": g.lamp,
		"lamp_r": g.lamp_light.texture_scale * 64.0}
	# docs/247 量测：干员 / 召唤物 / 地雷 / 轰隆隆的屏幕坐标（小队被盖比例、放置物可见度），降噪的装饰层系数
	d["deco_dim"] = snappedf(g.world.deco_dim, 0.001)
	d["fx_grow"] = g.fx.filter(func(f): return f.has("grow")).size()
	d["ops_scr"] = g.squad.ops.filter(func(o): return o.pos != Vector2.INF).map(func(o): return [o.id, (ct * o.pos).x, (ct * o.pos).y, o.elite])
	d["mines_scr"] = g.rfx.mines.map(func(m): return [(ct * m.pos).x, (ct * m.pos).y])
	d["bombs_scr"] = g.rfx.bombs.map(func(b): return [(ct * b.pos).x, (ct * b.pos).y])
	var f := FileAccess.open(g.shot_dir + "/shot_%d.json" % g.at_frames, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


## --cdpshot=<秒,…>（网页测量，docs/319 §20 A）：局内时间到点打 PF CDPSHOT t<秒>，游戏停 3 个真实秒让 perf_web 用 DevTools 截整页
var _cds: Array = []
var _cds_init := false
func _cdpshot_step() -> void:
	if not _cds_init:
		_cds_init = true
		for a in Cfg.dev_args():
			if a.begins_with("--cdpshot="):
				for v in a.substr(10).split(",", false):
					_cds.append(float(v))
	if _cds.is_empty() or g.t < float(_cds[0]):
		return
	var sec: float = _cds.pop_front()
	print("PF CANVAS %s" % str(JavaScriptBridge.eval("(function(){var c=document.querySelector('canvas');return c?c.width+'x'+c.height+' css '+c.clientWidth+'x'+c.clientHeight+' dpr '+window.devicePixelRatio:'none'})()", true)) if OS.has_feature("web") else "")
	print("PF CDPSHOT t%d" % int(sec))
	Engine.time_scale = 0.0
	g.get_tree().create_timer(3.0, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


## --prof 的网页版输出（网页测量副本只回传 PF 行，BALANCE 行里的 prof 回不来；docs/319 §20）：局内实时段每 10 个真实秒打一行
## PF PROF t=<局内秒> fr=<帧数> 各段每帧平均毫秒（_pm 分段：engine = 上一帧结束到这一帧开始，含引擎渲染与各 _draw）
var _pd_last := {}
var _pd_us := 0
var _pd_fr := 0
func _prof_dump() -> void:
	if not g.prof_on or not (g.rt_from < 0.0 or g.realtime):
		return
	_pd_fr += 1
	var now := Time.get_ticks_usec()
	if _pd_us == 0:
		_pd_us = now
		_pd_last = g.prof.duplicate()
		_pd_fr = 0
		return
	if now - _pd_us < 10000000:
		return
	var parts := PackedStringArray()
	var ks: Array = g.prof.keys()
	ks.sort_custom(func(a, b): return int(g.prof[a]) - int(_pd_last.get(a, 0)) > int(g.prof[b]) - int(_pd_last.get(b, 0)))
	for k in ks:
		var d: float = (int(g.prof[k]) - int(_pd_last.get(k, 0))) / 1000.0 / maxf(1.0, float(_pd_fr))
		if d >= 0.05:
			parts.append("%s=%.2f" % [k, d])
	print("PF PROF t=%d fr=%d wall_ms=%.1f e=%d %s" % [int(g.t), _pd_fr, (now - _pd_us) / 1000.0 / maxf(1.0, float(_pd_fr)), g.enemies.size(), " ".join(parts)])
	_pd_us = now
	_pd_last = g.prof.duplicate()
	_pd_fr = 0


## --advab 轮换一次：开 = 刷怪全换 + 场上基础型就地换成进阶型（只换种类 / 贴图，生命、位置、招式计时不动）；关 = 反过来
func _adv_flip() -> void:
	adv_on = not adv_on
	var base_of := {}
	for b in D.ADV_OF:
		base_of[D.ADV_OF[b]] = b
	Bal.run_over({"enemy/adv_frac": 1.0} if adv_on else {})
	for e in g.enemies:
		if e.dead:
			continue
		var to: String = str(D.ADV_OF.get(e.type, "")) if adv_on else str(base_of.get(e.type, ""))
		if to != "" and D.ENEMIES.has(to):
			e.type = to
			e.tex = str(D.ENEMIES[to].tex)


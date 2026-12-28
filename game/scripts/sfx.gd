extends Node
## 全局音频（自动加载为 Sfx）：背景音乐 + 音效池。标题界面与游戏共用，切换场景时音乐不中断。

const NAMES := ["op_siege_s1_soft", "op_texas_s2_soft", "heartbeat", "swing", "swing_heavy", "hit", "kill", "tentacle", "hurt", "dodge", "pickup", "oil",
	"levelup", "relic", "skill", "roar", "boom", "ui_move", "ui_ok", "start", "lamp_out",
	"knight_charge", "knight_stab", "knight_frost", "hunt_warn", "hunt_close", "hunt_break", "enemy_screech", "enemy_spit", "enemy_bite", "enemy_nerve", "mire_clear", "enemy_acid", "enemy_elite", "crit_tick", "break_open", "break_hit", "lamp_empty", "heartbeat_hi", "lamp_heart", "beacon_tick", "beacon_lit", "beacon_end", "nerve_burst", "mire_splat",
	"cocoon_form", "shell_break", "cocoon_revive", "izu_lamp_lit", "izu_absorb", "izu_wave_count", "apop_pause", "apop_resume", "stake_hit", "stake_shatter", "carmen_sword", "ishar_land_break", "paranoia_land_break", "bishop_panic",
	"ulp_charge_loop", "ulp_release", "atk_gate", "beacon_fizzle", "kill_big", "kill_shell", "hurt_heavy",
	"boss_archon", "boss_bishop", "boss_carmen", "boss_iberia", "boss_immortal", "boss_ishar", "boss_izumik", "boss_knight_boss", "boss_paranoia", "boss_path", "cue_beam_hit", "cue_beam_start", "cue_charge_hit", "cue_charge_start", "cue_global_hit", "cue_global_start", "cue_land_hit", "cue_land_start", "cue_melee_hit", "cue_melee_start", "cue_phase_start", "shaman_drum", "shaman_drum_hi",
	"bm_ice_start", "bm_ice_hit", "bm_wood_start", "bm_wood_hit", "bm_earth_start", "bm_earth_hit", "bm_fire_start", "bm_fire_hit", "bm_sand_start", "bm_sand_hit",
	"src_burst"]
## 倒下过渡的「灯灭」（music_director 触发）：-8 dB 时比同时段的 lose 乐句低约 3 dB（全频段），不盖过配乐
const LAMP_OUT_DB := -8.0
## 同一音效的最短间隔（秒），避免大量敌人同时被击中时声音糊成一片
const LIMIT := {"src_burst": 0.12, "crit_tick": 0.08, "break_hit": 0.25, "enemy_acid": 0.25, "enemy_elite": 0.25, "enemy_nerve": 0.25, "atk_gate": 0.1, "mire_splat": 0.12, "enemy_screech": 1.2, "enemy_spit": 0.22, "enemy_bite": 0.18, "op_wisadel_atk": 0.12, "op_wisadel_hit": 0.16, "op_wisadel_big": 0.25, "op_wisadel_quake": 0.25, "op_kaltsit_big": 0.3, "knight_charge": 0.15, "knight_stab": 0.08, "hit": 0.035, "kill": 0.045, "kill_big": 0.045, "kill_shell": 0.045, "hurt_heavy": 0.1, "pickup": 0.04, "tentacle": 0.07, "swing": 0.05, "dodge": 0.1, "hurt": 0.1}

## 干员专属音效（docs/28，tools/gen_sfx_ops.py 合成）：audio/sfx/op_<干员>_<类别>.wav
## 类别：atk 普攻出手 / hit 命中 / s1 s2 s3 技能发动（character.spend_sp 统一播放）/ big 大招落点 / heal 治疗 / quake 余震
const OP_SFX := {
	"mizuki": ["atk", "hit", "s1", "s2", "s3"],
	"skadi": ["atk", "hit", "s1", "s2", "s3", "big"],
	"siege": ["atk", "hit", "s1", "s2", "s3", "big"],
	"saria": ["atk", "hit", "s1", "s2", "s3"],
	"suzuran": ["atk", "hit", "s1", "s2", "s3"],
	"eyjafjalla": ["atk", "hit", "s1", "s2", "s3", "big"],
	"kaltsit": ["atk", "s1", "s2", "s3", "big", "heal"],
	"wisadel": ["atk", "hit", "s1", "s2", "s3", "quake", "big"],
	# 第二批（docs/28 §第二批）
	"irene": ["atk", "hit", "s1", "s2", "s3", "big"],
	"logos": ["atk", "hit", "s1", "s2", "s3", "big"],
	"lumen": ["atk", "hit", "s1", "s2", "s3", "big"],
	"specter_unchained": ["atk", "s1", "s2", "s3"],
	"ulpianus": ["atk", "s1", "s2", "s3", "big"],
	# 网上 CC0 录音截取（docs/113 §8，tools/import_sfx_cc0.py）：能天使枪声 / 命中 / 弹匣倾泻、德克萨斯刀划、星熊格挡；其余类别仍走 OP_ALT 借用
	"exusiai": ["atk", "atk_b", "atk_c", "hit", "s1", "s2", "s3", "big"],   # 10-25 用户「能天使的音效没有替换」：三条枪声轮换 + 技能连射全换（docs/113 §17）
	"texas": ["atk", "hit", "s3"],   # s3：原作剑雨 p_skill_swordrain（11-07，game/tools/gen_sfx_texas_s3_1107.py），不再借艾丽妮
	"hoshiguma": ["hit"],
	"skalter": ["atk"],   # 11-16：原借 op_suzuran_atk ×0.75（OP_ALT），铃兰普攻换原作 p_atk_magfar_n 后把旧合成音按 ×0.75 烘成专属文件，听感不变
}
## 各类别的默认音量（dB）：普攻 / 命中最频繁，压低；技能发动是一局里少数几次的"高光"，放开
const OP_VOL := {"atk": -11.0, "hit": -10.0, "s1": -4.0, "s2": -4.0, "s3": -2.0, "big": -6.0, "heal": -9.0, "quake": -13.0}
## 各类别的最短间隔（秒，按单个干员计）：三四名干员同时开火时不糊成一片
const OP_LIMIT := {"atk": 0.06, "hit": 0.06, "quake": 0.08, "big": 0.1, "heal": 0.3}
## 音效盘点（docs/113，10-21 用户「枪击、锁链等各种音效都需要优化」）按请求名（op_<干员>_<类别>）的三张旋钮表：
## OP_DB 音量偏移（dB，叠在 OP_VOL 与调用处偏移上）；OP_GAP 最短间隔（秒，按请求名算，借用同一文件的干员各算各的）；
## OP_PVAR 音高随机（±，取它与调用处的较大值）。数字来自 docs/113 §2 实测：混音里最响的是长尾低频重击的高频连发
const OP_DB := {"op_eyjafjalla_big": -3.0, "op_kaltsit_big": -2.0, "op_wisadel_quake": -3.0, "op_wisadel_hit": -1.5, "op_exusiai_hit": -6.5,
	"op_siege_s1_soft": -2.0, "op_texas_s2_soft": -2.0, "op_exusiai_s1": -3.0, "op_exusiai_s2": -3.0, "op_exusiai_s3": -3.0, "op_exusiai_big": -3.0, "op_texas_hit": -3.0,
	"op_skalter_atk": -3.0}   # 原 OP_ALT 借用时的 −3 dB
## 流明（docs/255 §7，11-05 用户「攻击音效有点吵」）：命中光弹 / 发光单元每颗都放，后期一秒十来次 → 最短间隔 0.09 秒 + 音高随机 ±4%；音色用原作 p_atk_lantern_n / p_imp_lantern_n 截短（game/tools/gen_sfx_lumen_atk_1105.py v2）
const OP_GAP := {"op_exusiai_atk": 0.05, "op_exusiai_hit": 0.2, "op_exusiai_big": 0.5, "op_eyjafjalla_big": 0.2, "op_lumen_hit": 0.09}   # 能天使两项取 docs/262 最新
const OP_PVAR := {"op_exusiai_atk": 0.09, "op_exusiai_hit": 0.1, "op_irene_atk": 0.08, "op_texas_atk": 0.08, "op_eyjafjalla_atk": 0.08, "op_lumen_atk": 0.07, "op_lumen_hit": 0.04, "op_wisadel_quake": 0.12}
var limit_override := {}
var op_last := {}          # 请求名 -> 上次放行的墙钟秒（OP_GAP）
## 轮换：同一请求名有多个录音时按次序轮着放（连射不像同一声复读）；次序只用于声音，不碰玩法随机
const OP_ROT := {"op_exusiai_atk": ["op_exusiai_atk_b", "op_exusiai_atk_c"]}
var op_rot := {}           # 请求名 -> 已放次数
## 缺文件时退回的通用音效（新干员还没配音时也有声音）
const OP_FALLBACK := {"atk": "swing", "hit": "hit", "s1": "skill", "s2": "skill", "s3": "skill", "big": "boom", "heal": "oil", "quake": "boom"}
## 缺专属文件时优先借用的近似音（docs/53，比通用 hit 更贴角色；[音名, 音高倍率, 音量偏移 dB]）。正式音色见 docs/53 §5 的制作清单
const OP_ALT := {"op_logos_hit": ["op_mizuki_hit", 0.8, -4.0],
	# 浊心斯卡蒂（docs/61，数据干员，暂无专属音）：普攻借铃兰低八度的吟唱，技能借流明 / 铃兰 / 凯尔希的发动音（docs/28 加新干员前的借用）
	"op_skalter_s1": ["op_lumen_s1", 0.85, 0.0],
	"op_skalter_s2": ["op_suzuran_s2", 0.8, 0.0], "op_skalter_s3": ["op_kaltsit_s3", 0.85, 0.0],
	# 星熊（docs/61「星熊」节，数据干员）：盾沿横扫借塞雷娅普攻降调，技能借塞雷娅 / 推进之王 / 斯卡蒂；格挡「铛」已换 CC0 录音 op_hoshiguma_hit（docs/113 §8）
	"op_hoshiguma_atk": ["op_saria_atk", 0.85, 0.0], "op_hoshiguma_big": ["op_siege_big", 1.25, -2.0],
	"op_hoshiguma_s1": ["op_saria_s1", 0.9, 0.0], "op_hoshiguma_s2": ["op_siege_s2", 0.85, 0.0], "op_hoshiguma_s3": ["op_skadi_s3", 0.85, 0.0],
	# 安洁莉娜（docs/61 §12，数据干员，暂无专属音）：普攻借 Logos 低沉的法术起手（「嗡」），落点借铃兰命中压低（内收短鸣），技能借 Logos / 铃兰 / 流明
	"op_angelina_atk": ["op_logos_atk", 0.7, -2.0], "op_angelina_hit": ["op_suzuran_hit", 0.7, -2.0], "op_angelina_s1": ["op_logos_s1", 0.85, 0.0],
	"op_angelina_s2": ["op_suzuran_s2", 0.6, 0.0], "op_angelina_s3": ["op_lumen_s3", 0.9, -1.0],
	# 德克萨斯（docs/61 §13，数据干员）：技能借艾丽妮 / 推进之王；冲刺起冲 op_texas_atk、收势 op_texas_hit 是合成版专属音（docs/113 §15，10-24 用户定）
	"op_texas_s1": ["op_irene_s1", 1.05, 0.0],
	"op_texas_s2": ["op_siege_s2", 1.15, 0.0], "op_texas_s3": ["op_irene_s3", 1.1, 0.0],
	# 能天使（docs/61 §14，数据干员）：技能借艾丽妮 / 维什戴尔；枪声 / 命中 / 弹匣倾泻已换 CC0 录音 op_exusiai_atk / hit / big（docs/113 §8）
	# 技能 s1 / s2 / s3 也已换成枪声连射拼的专属音（docs/113 §17），借用表里不再有能天使
	}
## 通用音缺文件时的借用（docs/53 §5 的三个材质 / 重击层，正式文件已由 tools/gen_sfx_hitfeel.py 合成；[音名, 音高倍率, 音量偏移 dB]，
## 偏移按调用处的音量算成和原顶替一样：kill_big −8 → mire_splat −9 ×0.85，kill_shell −6 → hit −6 ×0.6，hurt_heavy −8 → boom −10 ×0.7）
const ALT := {"kill_big": ["mire_splat", 0.85, -1.0], "kill_shell": ["hit", 0.6, 0.0], "hurt_heavy": ["boom", 0.7, -2.0]}

## ---- 高频音叠响控制（docs/441，12-11 用户「游戏内音效廉价」）：data/balance.json 的 sfx 段逐项开关，--bal=sfx/<键>=0 关掉单项、sfx/mix=0 全部回到旧行为。
## 只管 MIX_NAMES 这七个最高频的通用音（命中 / 击杀 / 受击 / 拾取 / 升级；界面音 12-15 退出），干员专属音、Boss 音不动。
## - gap：同名最短间隔改用 MIX_GAP（取它与旧 LIMIT 的较大值）
## - frame_cap：同名音同一渲染帧最多开播几次
## - win：同名音 MIX_WIN 秒滑动窗口内最多开播 MIX_WIN_N 次（后期一秒二十声「哒哒哒」的根源，见 docs/441 §2）
## - pvar：音高随机下限（调用处给 0 的也随机，MIX_PVAR）；vvar：音量随机 ±sfx/vvar_db
## - kill_merge：击杀 KILL_WIN 秒内连着来的只放第一声，第 KILL_THICK_N 声时补一层低沉的「厚」声（kill 降调 + kill_big 轻层），一片倒下听成一声闷响
const BalS = preload("res://scripts/core/balance.gd")
## 12-15 用户：主菜单 ui_ok / ui_move 换回 12-11 前的旧音，叠响控制也退出（同名间隔 / 音高音量随机回到旧行为）
const MIX_NAMES := ["hit", "kill", "kill_big", "hurt", "hurt_heavy", "pickup", "levelup"]
const MIX_GAP := {"hit": 0.07, "kill": 0.06, "kill_big": 0.12, "hurt": 0.12, "hurt_heavy": 0.25, "pickup": 0.06, "levelup": 0.3}
const MIX_WIN := 0.5
const MIX_WIN_N := {"hit": 5, "kill": 5, "kill_big": 3, "pickup": 5, "hurt": 3}
const MIX_PVAR := {"hit": 0.07, "kill": 0.07, "kill_big": 0.06, "hurt": 0.05, "hurt_heavy": 0.05, "pickup": 0.05, "levelup": 0.0}
const KILL_WIN := 0.09
const KILL_THICK_N := 3
var mix := {}              # sfx 段开关（_mix_init 读）
var mix_frame := -1
var mix_fcount := {}       # 本帧各名已开播次数
var mix_hist := {}         # 名 -> 最近开播时刻（滑动窗口）
var tame_mute := {}        # 去叮（docs/441 §7，balance.json sfx/mute）：名 -> true，整条不放
var tame_pmax := {}        # sfx/pitch_max：名 -> 音高上限（调用处升调的叮压回去）
var tame_db := {}          # sfx/vol_ofs：名 -> 音量偏移 dB
var kill_t0 := -99.0
var kill_n := 0
var clock_frames := false  # 录像（--fixed-fps）时按渲染帧算节流时钟，录出来的叠响与真机实时一致
var clock_fps := 30.0


func _mix_init() -> void:
	var s: Dictionary = BalS.sec("sfx")
	var on: bool = float(s.get("mix", 1.0)) > 0.0
	for k in ["gap", "frame_cap", "win", "pvar", "vvar", "kill_merge"]:
		mix[k] = on and float(s.get(k, 1.0)) > 0.0
	mix["frame_n"] = int(s.get("frame_n", 1.0))
	mix["vvar_db"] = float(s.get("vvar_db", 1.5))
	var tame_on: bool = float(s.get("tame", 1.0)) > 0.0
	tame_mute = {}
	tame_pmax = {}
	tame_db = {}
	if tame_on:
		var mu: Variant = s.get("mute", [])
		if mu is Array:
			for n in mu:
				tame_mute[str(n)] = true
		var pm: Variant = s.get("pitch_max", {})
		if pm is Dictionary:
			for k in pm:
				if not str(k).begins_with("_"):
					tame_pmax[str(k)] = float(pm[k])
		var vo: Variant = s.get("vol_ofs", {})
		if vo is Dictionary:
			for k in vo:
				if not str(k).begins_with("_"):
					tame_db[str(k)] = float(vo[k])
	# 录屏（--recframes，录像工具一律配 --fixed-fps 30；引擎参数脚本里读不到，帧率用 --recfps= 改）：节流按渲染帧计时
	for a in (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()):
		if a.begins_with("--recframes="):
			clock_frames = true
		elif a.begins_with("--recfps="):
			clock_fps = maxf(1.0, float(a.substr(9)))


func _clock() -> float:
	if clock_frames:
		return Engine.get_process_frames() / clock_fps
	return Time.get_ticks_usec() / 1000000.0


## 叠响控制的门：返回 [放不放, 音量偏移, 音高随机]；只对 MIX_NAMES
func _mix_gate(name: String, now: float, vol: float, pitch_var: float) -> Array:
	if mix.get("pvar", false):
		pitch_var = maxf(pitch_var, float(MIX_PVAR.get(name, 0.0)))
	if mix.get("vvar", false):
		vol += prng.randf_range(-float(mix.vvar_db), float(mix.vvar_db))
	if name == "kill" and mix.get("kill_merge", false):
		if now - kill_t0 > KILL_WIN:
			kill_t0 = now
			kill_n = 1
		else:
			kill_n += 1
			if kill_n == KILL_THICK_N:
				_play_raw("kill", vol + 1.0, 0.82, 0.04)
				_play_raw("kill_big", vol - 4.0, 1.1, 0.05)
			return [false, vol, pitch_var]
	var f := Engine.get_process_frames()
	if f != mix_frame:
		mix_frame = f
		mix_fcount.clear()
	if mix.get("frame_cap", false) and int(mix_fcount.get(name, 0)) >= int(mix.frame_n):
		return [false, vol, pitch_var]
	if mix.get("win", false) and MIX_WIN_N.has(name):
		var h: Array = mix_hist.get(name, [])
		while not h.is_empty() and now - float(h[0]) > MIX_WIN:
			h.pop_front()
		if h.size() >= int(MIX_WIN_N[name]):
			mix_hist[name] = h
			return [false, vol, pitch_var]
		mix_hist[name] = h
	return [true, vol, pitch_var]


func _mix_commit(name: String, now: float) -> void:
	mix_fcount[name] = int(mix_fcount.get(name, 0)) + 1
	if MIX_WIN_N.has(name):
		var h: Array = mix_hist.get(name, [])
		h.append(now)
		mix_hist[name] = h


## 合并击杀补的「厚」层：绕开同名间隔（它本身就是合并的结果），其余照常走优先级 / 满槽
func _play_raw(name: String, vol: float, pitch: float, pitch_var: float) -> void:
	last.erase(name)
	play(name, vol, pitch, pitch_var, true)


var streams := {}
var players: Array = []
var _v_grp := PackedStringArray()   # 各播放器正在放的音的分组 / 优先级（同 meta 里的 sname、prio）
var _v_pri := PackedInt32Array()
var next := 0
var last := {}
var op_limit := {}         # op_<干员>_<类别> -> 最短间隔（由 OP_LIMIT 展开）
var prng := RandomNumberGenerator.new()   # 音高抖动专用：限流按墙钟时间，不能碰全局随机流（否则 --seed 不可复现）
## 音乐（docs/21 v3）。两种曲目：
## - 整首循环（MUSIC）：标题 / 开场 / 商人 / 结算循环，一首一个文件
## - Suno 整首分层（lay，docs/164）：战斗三段 / 中期 Boss / 最终 Boss，见 SUNO_TRACKS。
##   旧的程序合成乐句（SEQ 乐句拼接，battle*_A–E_* / 危险层 / boss_A–D_full / final_A–D_p1/p2）10-28 连同代码删掉，生成器 game/tools/gen_music_battle.py 还在
## 图鉴曲目文件（docs/21「局外配乐」）：用户 10-12 定 V2「卫戍」战术律动电子，编制与标题曲区分开（无钢琴 / 竖琴 / 人声 / 弦乐 / 鲸歌）。
## V0《潮汐档案》、V1「本舰」的文件已删（省包体），要试回去先 `python gen_music.py archive` / `archive_v1` 重新生成再改这一行；
## 曲目名仍叫 archive（title.gd 选曲、menu_bgm_test 都不用动）
const ARCHIVE_FILE := "archive_v2"
const MUSIC := {
	"title": ["title"],
	"archive": [ARCHIVE_FILE],
	"deploy": ["deploy"],
	"opening": ["opening"],
	"shop": ["shop"],
	"final": ["final_suno"],   # 10-27 最终 Boss 换 Suno《The Deep Sea Awakens》整首循环（暂无分轨，二阶段不叠层）
}
## 不循环的曲目（播完即停，之后由游戏选下一首）
const ONESHOT := ["opening"]
## 叠加短乐句，叠在当前音乐之上、不打断曲目：Boss 登场 / 击破
const OVERLAYS := ["boss_in", "boss_down"]
const BOSS_HIT := 0.75       # boss_in 里太鼓重击的时刻：Boss 曲从这里进
const BAR_AHEAD := 0.1       # 分层提前这么多秒开始淡入，保证小节线上的重拍是满音量
const STEM_IN := 10.0        # 分层淡入 / 淡出速度（每秒）：进层干脆，退层用两秒慢慢收
const STEM_OUT := 0.5
## 局外配乐（docs/21「局外配乐」，用户 10-12）：标题 / 设置 / 操作说明 / 致谢 = title，图鉴 = archive，选人 / 难度 / Boss 演练 = deploy。
## 局外曲目之间约 1 秒交叉淡化；离开时记住播到第几秒，回来接着放（不从头）；两个界面共用一首时 play_music 同名无副作用，不会重开。
## 进局（任何不是局外曲目的曲目开播）清空记忆：打完一局回标题，标题曲从头放
const MENU_TRACKS := ["title", "archive", "deploy"]
const MENU_FADE := 1.0       # 局外曲目互切的淡入 / 淡出速度（每秒）= 1 秒
var menu_pos := {}           # 局外曲目 -> 淡出停下时播到的秒数
## 商人来回接着放（11-12 用户「肉鸽大部分时候配乐是循环的」）：原来出商店战斗曲从头放，一局三个商人 = 战斗曲前奏重放三遍、来回进出时只听得到开头。
## 进商店时记下战斗曲播到第几秒，出商店回到同一首就从那里接着放（商店里局内时间不走，接回原处）；换了别的曲目（Boss 等）就作废
var shop_resume := {}        # {track 战斗曲名, pos 播到的秒数}
## 结算配乐（10-28 用户「结算的 BGM 还是老的主题曲，换成新的主题曲」）：胜 / 负都放新主题曲 title（Suno《Deep Ocean Drift》，标题页同一首），
## 从结算入场的黑场从头淡入；胜利原音量 2 秒淡入，失败同曲压低 SETTLE_LOSE_DB、4 秒慢淡入（这首没有分层，docs/164）。
## 回标题时 title 已在放，play_music 不重开、接着放，失败压的音量 2 秒回到原样。旧的 win / lose 短乐句与 win_loop / lose_loop 循环已删
const SETTLE_LOSE_DB := -6.0
const SETTLE_FADE_WIN := 2.0
const SETTLE_FADE_LOSE := 4.0
var settle_on := false       # 结算在放主题曲：别被「局内没选曲就补战斗曲」的兜底切走
var title_db := 0.0          # title 的额外增益（dB）：失败结算压低，回标题时收回 0
var title_db_target := 0.0
var track_t0 := {}           # 整首曲目 -> 「第 0 秒」对应的墙钟（算播放位置，不依赖音频驱动：网页样本播放位置滞后、无界面哑驱动偏慢）
var groups := {}          # 整首曲目 -> Array[AudioStreamPlayer]
var group_vol := {}       # 曲目 -> 当前整体音量（0~1）
var group_rate := {}      # 曲目 -> [淡入, 淡出] 速度（每秒）
var stem_on := {}         # 分层曲目 -> 各层当前开关（小节线上才从游戏请求同步过来）
var stem_vol := {}        # 分层曲目 -> 各层实际音量
## Suno 整首分层循环（docs/164，10-27）：曲目 -> {players 各层播放器, bpm, offset 首拍偏移秒, len 时长秒}；各层同长度、同时开播、各层单独控音量（stem_on / stem_vol 复用）、
## 小节线上切层。10-28 起没有开关、也没有旧乐句回退：suno_layers.json 或某层文件缺失时那首没有配乐（最终 Boss 退回 MUSIC 里的整首 final_suno）
var lay := {}
var cur_track := ""
var battle_lv := 0        # 游戏请求：0 平静 / 1 交战 / 2 激战
var battle_danger := false
var final_p2 := false     # 游戏请求：最终 Boss 二阶段
var clock_beat := -1      # 当前句已处理到的拍号
var pending := {}         # 等着开播的曲目：{track, at, fade_in, out}（战斗换段等小节线、Boss 进出，墙钟）
var stinger: AudioStreamPlayer
var after_stinger := ""      # 结算短乐句播完后接续的循环曲目
var overlay_pl: Array = []   # 叠加短乐句播放器（两个，Boss 登场与击破可以同时响）
var overlays := {}
var overlay_t := {}          # 叠加短乐句 -> 本次开播时它第 0 秒对应的时刻
var music: AudioStreamPlayer               # 兼容旧引用：指向当前曲目的第一层
var music_lp: AudioEffectLowPassFilter
var cut_target := 20000.0
var vol_target := -4.0
var music_muted := false
var world_duck_db := 0.0       # 时停（逻各斯终结技）期间别的音效一起压低多少 dB；ult.gd 每帧写，0 = 不压
var world_duck_keep := ""      # 不压的音效名前缀（时停自己的声音）


## 自动测试 / 截图 / 平衡批跑（任何 `--xxx` 命令行用户参数）一律静音：开发者在跑测试时还要工作
static func is_automated() -> bool:
	for a in (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()):
		if a.begins_with("--"):
			return true
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web") and (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--audiofree"):
		_audio_free_test.call_deferred()
	if OS.has_feature("web") and (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--musictour"):
		_music_tour.call_deferred()
	var master := AudioServer.get_bus_index("Master")
	if is_automated():
		AudioServer.set_bus_mute(master, true)
	# HardLimiter 的 2 ms 预读必须至少有一个采样；无 WebAudio 时 Dummy 可报告 0 Hz。
	if AudioServer.get_mix_rate() >= 500.0:
		var has_limiter := false
		for i in AudioServer.get_bus_effect_count(master):
			if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var limiter := AudioEffectHardLimiter.new()
			limiter.resource_name = "HardLimiter"
			limiter.ceiling_db = -0.5
			AudioServer.add_bus_effect(master, limiter, 0)
	var mbus := _ensure_bus("Music")
	if AudioServer.get_bus_effect_count(mbus) == 0:
		music_lp = AudioEffectLowPassFilter.new()
		music_lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(mbus, music_lp)
	else:
		music_lp = AudioServer.get_bus_effect(mbus, 0)
	_ensure_bus("SFX")
	_ensure_bus("Voice")
	voice_player = AudioStreamPlayer.new()
	voice_player.bus = "Voice"
	add_child(voice_player)
	voice_fader = AudioStreamPlayer.new()
	voice_fader.bus = "Voice"
	add_child(voice_fader)
	var cfg: Node = get_node_or_null("/root/Cfg")
	if cfg != null and "voice" in cfg:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voice"), linear_to_db(maxf(float(cfg.voice), 0.0001)))
	voice_log = cfg != null and cfg.has_method("dev_args") and cfg.dev_args().has("--voicelog")
	sfx_log = cfg != null and cfg.has_method("dev_args") and cfg.dev_args().has("--sfxlog")
	if cfg != null and cfg.has_method("dev_args"):
		for a in cfg.dev_args():
			if a.begins_with("--cmdcue="):
				cmd_cue = a.substr(9)
			if a.begins_with("--sfxgap="):   # 仅测试：--sfxgap=名字:秒 覆盖这个音名的最短间隔（录像对照新旧节流用）
				var kv: PackedStringArray = a.substr(9).split(":")
				limit_override[kv[0]] = float(kv[1])
	for n in NAMES:
		streams[n] = _load_wav("res://audio/sfx/%s.wav" % n)
	for oid in OP_SFX:
		for kind in OP_SFX[oid]:
			var sn := "op_%s_%s" % [oid, kind]
			streams[sn] = _load_wav("res://audio/sfx/%s.wav" % sn)
			var lk: String = "atk" if kind.begins_with("atk_") else kind   # atk_b / atk_c 是普攻的轮换录音，限流同普攻
			if OP_LIMIT.has(lk):
				op_limit[sn] = OP_LIMIT[lk]
	op_limit["op_siege_s1"] = SIEGE_S1_GAP   # 冲锋号令（见 VOICE_CAP 上方的实测）
	for i in 32:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	_wm_init()
	_mix_init()
	for tname in MUSIC:
		var arr: Array = []
		var files: Array = MUSIC[tname]
		if tname == "archive" and ResourceLoader.exists("res://audio/music/suno_archive_full.ogg"):
			files = ["suno_archive_full"]   # 图鉴：Suno 分轨相加成整曲（docs/164）；文件缺失时回到 archive_v2
		for f in files:
			var st: AudioStream = _wm_stream(f)   # 网页配乐出包（docs/319 §12）：静音占位，由 web_music.js 出声
			if st == null:
				var ov: AudioStreamOggVorbis = _load_ogg("res://audio/music/%s.ogg" % f)
				if ov == null:
					continue
				ov.loop = not ONESHOT.has(tname)
				if tname == "shop":
					ov.loop_offset = SHOP_LOOP   # 用户提供的前奏只播一次，之后循环正文（docs/21）
				st = ov
			var pl := AudioStreamPlayer.new()
			pl.stream = st
			pl.bus = "Music"
			pl.volume_db = -80.0
			add_child(pl)
			arr.append(pl)
			_wm_reg(pl, tname, f)
		groups[tname] = arr
		group_vol[tname] = 0.0
		group_rate[tname] = [0.8, 0.6]
	_suno_init()
	for k in streams:
		_base_streams[k] = true   # 启动时的固定音效表（局中 ensure 补进来的在 release_run 里退）
	stinger = AudioStreamPlayer.new()
	stinger.bus = "Music"
	add_child(stinger)
	for i in 2:
		var op := AudioStreamPlayer.new()
		op.bus = "Music"
		add_child(op)
		overlay_pl.append(op)
	for o in OVERLAYS:
		var ost: AudioStreamOggVorbis = _load_ogg("res://audio/music/%s.ogg" % o)
		if ost != null:
			ost.loop = false
			overlays[o] = ost
	_mobile_audio.call_deferred()   # Cfg 比本节点后加载：下一帧再判手机网页，标题曲也挪到那时开（先定播放方式再放）


## 手机网页的配乐改「流式」播放（10-26 用户「不崩溃优先」，docs/50 §30）：网页缺省按样本播放，每条曲子第一次放就整段解码成 PCM 留在 JS 里，
## 一首三四分钟的 Boss 曲就六十多 MB、而且没法从脚本注销；流式边解码边放，不留整段（代价：没有线程时在主线程混音，卡帧时可能断续）。音效照旧按样本
func _mobile_audio() -> void:
	var cfg = get_node_or_null("/root/Cfg")
	if cfg != null and cfg.mobile_web() and cfg.mobile_knob("mobile_music_stream", 0.0):   # 缺省关：polish-fx 实测手机流式配乐几乎无声（标题页电平 0.0009，桌面 0.022），改回样本 + 少放几首（MOBILE_MUSIC_MAP）
		for n in find_children("*", "AudioStreamPlayer", true, false):
			var pl := n as AudioStreamPlayer
			if pl.bus == "Music":
				pl.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	if OS.has_feature("web") and cfg != null and cfg.mobile_web() and cfg.mobile_knob("mobile_music_lite", 1.0):
		# 手机网页战斗曲只放底层（docs/319 §3，恢复 b53b835bf 的手机口径，6b3275b74 删旧乐句时丢了）：三层整首在网页上整段解码驻留，
		# 战斗一约 110 MB（24 kHz），只留底层约 37 MB；加层 / 全奏层的播放器连同流一起释放，从没注册成样本。--bal=web/mobile_music_lite=0 退回
		for tname in lay:
			if not str(tname).begins_with("battle"):
				continue
			var pls: Array = lay[tname].players
			while pls.size() > 1:
				(pls.pop_back() as AudioStreamPlayer).queue_free()
			stem_on[tname].resize(1)
			stem_vol[tname].resize(1)
	play_music("title")


## 网页音频样本预热（10-22 网页开局掉帧）：网页版按「样本」播放，每条流第一次 play 时才整段解码、建 Web Audio 缓冲，
## 当帧卡 50–130 ms。战斗乐 battle1 按乐句随机接续（A–E × 三层 + 危险层，每句约 13 秒），开局前一两分钟每换一句卡一下；
## 音效同理（每种第一次响时）。标题页点出发后的「载入中」等待里把这些流逐条注册成样本（AudioServer.register_stream_as_sample），
## 进局后就不再现解码。只在网页版做；声音本身、播放时机都不变
var _warm_q: Array = []
var _warm_total := 0

func warm_begin(ops: Array = []) -> void:
	if not OS.has_feature("web"):
		return
	var list: Array = _track_streams("battle1")
	_wm_preload("battle1")   # 出包的配乐：载入页先让浏览器解码第一首战斗曲
	var cfg = get_node_or_null("/root/Cfg")   # sfx 比 Cfg 先加载，不能直接写 Cfg
	if cfg != null and cfg.mobile_web() and not cfg.mobile_knob("mobile_warm_music", 1.0):   # 10-27 起缺省开（docs/50 §40）：24 kHz + 切曲释放后内存够，局内首段解码改在载入页做
		list.clear()
	if not list.is_empty():
		_next["battle1"] = true   # 载入页预热后保留到第一首开播；不预解码后续整首分层曲
		_freed.erase("battle1")
	# 手机网页：干员专属音效（op_<id>_*）只预注册开局编队的，中途入队时 warm_op 补（docs/319 §15：17 名干员约 65 秒、常驻 12 MB）
	var only_ops: bool = cfg != null and cfg.mobile_knob("mobile_op_sfx_lazy", 1.0) and not ops.is_empty()   # 全部网页（桌面不注册样本，没有这一步）
	for n in streams:
		if only_ops and str(n).begins_with("op_") and not ops.has(_op_of(str(n))):
			continue
		list.append(streams[n])
	var seen := {}
	for st in list:
		if st is AudioStream and not seen.has(st) and not _warm_q.has(st) and not AudioServer.is_stream_registered_as_sample(st):
			seen[st] = true
			_warm_q.append(st)
	_warm_total = _warm_q.size()


## op_<id>_<kind> → id（干员 id 本身可能带下划线：按 OP_SFX 的键匹配最长前缀）
func _op_of(sn: String) -> String:
	var best := ""
	for oid in OP_SFX:
		var o: String = str(oid)
		if sn.begins_with("op_" + o + "_") and o.length() > best.length():
			best = o
	return best


## 按音名预注册一条网页样本（Boss 登场名片音效等，boss_intro.prewarm）；没有这个音名 / 已注册就不做事
func warm_name(n: String) -> void:
	if not OS.has_feature("web"):
		return
	var st = streams.get(n, null)
	if st is AudioStream and not AudioServer.is_stream_registered_as_sample(st):
		AudioServer.register_stream_as_sample(st)


## 中途入队（choice_panel.load_op_tex）：补注册这名干员的专属音效（开局只注册了编队的，见 warm_begin）
func warm_op(cid: String) -> void:
	if not OS.has_feature("web") or not OP_SFX.has(cid):
		return
	for kind in OP_SFX[cid]:
		var st = streams.get("op_%s_%s" % [cid, kind], null)
		if st is AudioStream and not AudioServer.is_stream_registered_as_sample(st):
			AudioServer.register_stream_as_sample(st)


## 每帧调一次：budget_usec 微秒内尽量多注册（至少一条）；返回是否还有剩
func warm_step(budget_usec: int) -> bool:
	var t0 := Time.get_ticks_usec()
	while not _warm_q.is_empty():
		var st: AudioStream = _warm_q.pop_front()
		if not AudioServer.is_stream_registered_as_sample(st):
			AudioServer.register_stream_as_sample(st)
		if Time.get_ticks_usec() - t0 > budget_usec:
			break
	return not _warm_q.is_empty()


## 已注册成网页样本的音频解码后大约占多少 MB（float32 × 声道 × 混音采样率 × 时长；--memlog / 内存护栏 / 性能报告用）。
## 发布包打了引擎补丁时直接读引擎样本表的实际字节（window.__syAudioMB，docs/50 §40：切曲释放后估算会偏高）
func sample_mem_mb() -> float:
	if not OS.has_feature("web"):
		return 0.0
	var js = JavaScriptBridge.eval("window.__syAudioMB?window.__syAudioMB()+(window.__syMus&&window.__syMusOn?window.__syMus.mb():0):-1", true)   # 出包配乐的浏览器解码缓冲也算进来（docs/319 §12）
	if js != null and float(js) >= 0.0:
		return float(js)
	var seen := {}
	var total := 0.0
	var lists: Array = streams.values()
	for tn in lay.keys() + groups.keys():
		lists.append_array(_track_streams(tn))
	for child in get_children():
		if child is AudioStreamPlayer:
			lists.append(child.stream)
	for st in lists:
		if st is AudioStream and not seen.has(st) and AudioServer.is_stream_registered_as_sample(st):
			seen[st] = true
			total += st.get_length() * AudioServer.get_mix_rate() * 2.0 * 4.0
	return total / 1048576.0


## --memlog（docs/287 §3 ③）：已注册成网页样本的音频按来源分组的秒数（music / op_<干员> / ult_<干员> / voice / 其他），只在测试参数下打印
func sample_report() -> String:
	var seen := {}
	var by := {}
	var names := {}
	for n in streams:
		names[streams[n]] = str(n)
	var lists: Array = streams.values()
	for tn in lay.keys() + groups.keys():
		for st in _track_streams(tn):
			if st is AudioStream and not names.has(st):
				names[st] = "music:" + str(tn)
			lists.append(st)
	for child in get_children():
		if child is AudioStreamPlayer and child.stream is AudioStream:
			lists.append(child.stream)
			if not names.has(child.stream):
				names[child.stream] = "player/" + str(child.bus)
	for st in lists:
		if st is AudioStream and not seen.has(st) and AudioServer.is_stream_registered_as_sample(st):
			seen[st] = true
			var nm: String = str(names.get(st, "?"))
			var k: String = nm
			if nm.begins_with("op_") or nm.begins_with("ult_"):
				var pp := nm.split("_")
				k = pp[0] + "_" + (pp[1] if pp.size() > 1 else "")
			elif not nm.begins_with("music:") and not nm.begins_with("player/"):
				k = "sfx"
			by[k] = float(by.get(k, 0.0)) + st.get_length()
	var ks: Array = by.keys()
	ks.sort_custom(func(x, y): return by[x] > by[y])
	return "rate=%d n=%d " % [int(AudioServer.get_mix_rate()), seen.size()] + " ".join(ks.map(func(k): return "%s=%.0fs" % [k, by[k]]))


func warm_busy() -> bool:
	return not _warm_q.is_empty()


func warm_progress() -> Vector2i:
	return Vector2i(_warm_total - _warm_q.size(), _warm_total)


## 加载音频：优先用编辑器导入好的资源；直接用源码运行而没有导入记录时（.godot/imported 缺失），
## 退回到从原始文件解码，这样不打开编辑器也有声音
func _load_ogg(path: String) -> AudioStreamOggVorbis:
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is AudioStreamOggVorbis:
			return r
	if FileAccess.file_exists(path):
		return AudioStreamOggVorbis.load_from_file(path)
	return null


func _load_wav(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is AudioStream:
			return r
	if FileAccess.file_exists(path):
		return AudioStreamWAV.load_from_file(path)
	return null


func _ensure_bus(name: String) -> int:
	var b := AudioServer.get_bus_index(name)
	if b == -1:
		AudioServer.add_bus()
		b = AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, name)
		AudioServer.set_bus_send(b, "Master")
	return b


var WEB := OS.has_feature("web")


func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0


## Suno 整首分层循环的曲目表（文件由 tools/suno_layers.py 生成，bpm / 首拍偏移 / 时长在 suno_layers.json）。
## 层的含义：battle 三段 = [底层 平静, 打击乐 交战, 驱动 激战]；boss = [全曲]；final* = [p1 一阶段, p2 二阶段叠加]
## final = 结局一最终 Boss；final_knight / final_ishar / final_izumik = 结局二 / 三 / 四最终 Boss 各自的曲子（10-28，docs/164 §7；缺文件时 music_director 退回 final）
const SUNO_TRACKS := ["battle1", "battle2", "battle3", "boss", "final", "final_knight", "final_ishar", "final_izumik"]
const SUNO_META := "res://audio/music/suno_layers.json"   # 水月（缺省）；别的主题由清单 assets.music_layers 指向自己的曲目表（docs/416 §1，T-D1）


## 当前主题的分层曲目表路径（清单 assets.music_layers，没写 = SUNO_META；曲目名同 SUNO_TRACKS，文件仍按名字在 res://audio/music/ 找）
static func suno_meta_path() -> String:
	var p := str((preload("res://scripts/core/theme_pack.gd").manifest().get("assets", {}) as Dictionary).get("music_layers", ""))
	return p if p != "" and FileAccess.file_exists(p) else SUNO_META


func _suno_init() -> void:
	var meta_p := suno_meta_path()
	if not FileAccess.file_exists(meta_p):
		return
	if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--nomusic"):
		return   # 测量：不建配乐（量配乐注册对 WASM 堆高水位的贡献，docs/319 §10）
	var meta = JSON.parse_string(FileAccess.get_file_as_string(meta_p))
	if not meta is Dictionary:
		return
	for tname in SUNO_TRACKS:
		var m = meta.get(tname, null)
		if not m is Dictionary:
			continue
		var pls: Array = []
		var ok := true
		for i in m.files.size():
			var st: AudioStream = _wm_stream(str(m.files[i]))
			if st == null:
				var ov: AudioStreamOggVorbis = _load_ogg("res://audio/music/%s.ogg" % m.files[i])
				if ov == null:
					ok = false
					break
				ov.loop = true
				st = ov
			var pl := AudioStreamPlayer.new()
			pl.stream = st
			pl.bus = "Music"
			pl.volume_db = -80.0
			add_child(pl)
			pls.append(pl)
			_wm_reg(pl, tname, str(m.files[i]))
		if not ok:
			for pl in pls:
				pl.queue_free()
			continue
		lay[tname] = {"players": pls, "bpm": float(m.bpm), "offset": float(m.offset), "len": float(m.len)}
		for old_pl in groups.get(tname, []):
			old_pl.queue_free()   # 释放被分层版取代的整曲播放器及资源引用
		groups.erase(tname)   # MUSIC 里同名的整首（final_suno）让位
		group_vol[tname] = 0.0
		group_rate[tname] = [0.8, 0.6]
		stem_on[tname] = []
		stem_vol[tname] = []
		for i in pls.size():
			stem_on[tname].append(0.0)
			stem_vol[tname].append(0.0)


## 整首分层曲目当前播到第几秒（按开播时记的墙钟算，对时长取模；网页样本播放的 get_playback_position 滞后约 1 秒，所以一律用墙钟）
func _lay_pos(tname: String) -> float:
	return fposmod(_now() - float(track_t0.get(tname, _now())), float(lay[tname].len))


## 下一条小节线（墙钟）：战斗段之间切换时等它再换曲，换曲点永远落在上一首的小节线上
func _lay_next_bar_at(tname: String) -> float:
	var q: Dictionary = lay[tname]
	var bar: float = 4.0 * 60.0 / float(q.bpm)
	var pos: float = _lay_pos(tname) - float(q.offset)
	var nxt: float = ceilf(pos / bar + 0.0001) * bar - pos
	return _now() + maxf(nxt, 0.05)


## 整首分层曲目每帧：小节线上把游戏请求的分层同步过来（进层提前 BAR_AHEAD 淡入，保证重拍满音量）
func _lay_tick(tname: String) -> void:
	var q: Dictionary = lay[tname]
	var pos: float = _lay_pos(tname)
	var beat := int(floor((pos - float(q.offset) + BAR_AHEAD) * float(q.bpm) / 60.0))
	if beat != clock_beat:
		clock_beat = beat
		var on: Array = stem_on[tname]
		for i in on.size():
			var w := _stem_want(tname, i)
			if w != on[i] and beat % 4 == 0:
				on[i] = w


## 切换曲目（游戏每帧都会调用，同一曲目重复调用没有副作用）：
## - 战斗换段：当前句唱完、下一句的位置直接接新段的第一句（新段句首的镲就是段落感，不另加提示音）
## - Boss 登场：旧曲马上淡出，Boss 曲落在 boss_in 的太鼓重击上
## - Boss 倒下回到战斗：先让击破乐句响 1.2 秒，战斗曲再从头缓缓回来
## - 其余：新曲从头淡入，旧曲淡出后停止
## 手机与桌面使用相同曲目与分层；网页用共享样本、切曲释放及 24 kHz 上下文控制内存。

func play_music(tname: String) -> void:
	settle_on = false
	title_db_target = 0.0
	if not MENU_TRACKS.has(tname):
		driven_t = 0.0
	if not lay.has(tname) and (not groups.has(tname) or groups[tname].is_empty()):
		return
	if tname == cur_track:
		pending = {}
		return
	if pending.get("track", "") == tname:
		return
	after_stinger = ""
	stinger.stop()
	var now := _now()
	var old := cur_track
	if lay.has(old) and old.begins_with("battle") and lay.has(tname) and tname.begins_with("battle"):
		# 战斗换段：当前曲照常放到下一条小节线，新曲在小节线上从头开（淡入 / 淡出速度 6 / 秒 ≈ 0.17 秒，近乎硬切）
		pending = {"track": tname, "at": _lay_next_bar_at(old), "fade_in": 6.0, "out": 6.0}
	elif (tname == "boss" or tname.begins_with("final")) and now - float(overlay_t.get("boss_in", -99.0)) < BOSS_HIT:
		pending = {"track": tname, "at": float(overlay_t["boss_in"]) + BOSS_HIT, "fade_in": 8.0, "out": 1.5}
		_release(1.5)
	elif (old == "boss" or old.begins_with("final")) and tname.begins_with("battle"):
		pending = {"track": tname, "at": now + 1.2, "fade_in": 0.5, "out": 0.8}
		_release(0.8)
	elif MENU_TRACKS.has(tname) and MENU_TRACKS.has(old):
		pending = {}
		_start(tname, MENU_FADE, MENU_FADE)
	elif old == "shop" and lay.has(tname) and str(shop_resume.get("track", "")) == tname:
		pending = {}
		_start(tname, 0.8, 0.6, float(shop_resume.pos))   # 出商店：战斗曲接着放
	else:
		pending = {}
		_start(tname, 0.8, 0.6)
	if tname == "shop" and lay.has(old) and old.begins_with("battle"):
		shop_resume = {"track": old, "pos": _lay_pos(old)}
	elif tname != "shop":
		shop_resume = {}


## 开播一首（乐句式从第一句开始；各层同一时刻开，保证同步）；旧曲按 old_out 淡出
func _start(tname: String, fade_in: float, old_out: float, from := 0.0) -> void:
	_freed.erase(tname)
	_queue_next(tname)
	if cur_track != "" and cur_track != tname:
		group_rate[cur_track][1] = old_out
	cur_track = tname
	clock_beat = -1
	group_rate[tname] = [fade_in, 0.6]
	if not MENU_TRACKS.has(tname):
		menu_pos.clear()
	if lay.has(tname):
		if OS.has_feature("web"):
			# 先注册全部层再一起 play，避免逐层解码把三层的起点拉开。
			for st in _track_streams(tname):
				if not AudioServer.is_stream_registered_as_sample(st):
					AudioServer.register_stream_as_sample(st)
		for i in stem_on[tname].size():
			stem_on[tname][i] = _stem_want(tname, i)
			stem_vol[tname][i] = stem_on[tname][i]
		for pl in lay[tname].players:
			pl.play(from)
		track_t0[tname] = _now() - from
		music = lay[tname].players[0]
	else:
		var menu := MENU_TRACKS.has(tname)
		if menu and group_vol[tname] > 0.0 and (groups[tname][0] as AudioStreamPlayer).playing:
			pass   # 局外曲目还没淡完就切回来：接着淡入，不重开
		else:
			if menu and from == 0.0:
				from = float(menu_pos.get(tname, 0.0))
			for pl in groups[tname]:
				pl.play(from)
			track_t0[tname] = _now() - from
		music = groups[tname][0]


## 整首曲目当前播到第几秒（按开播时记的墙钟算，循环取模；没在播时给离开时记下的位置）
func track_pos(tname: String) -> float:
	if not groups.has(tname) or groups[tname].is_empty():
		return 0.0
	var pl: AudioStreamPlayer = groups[tname][0]
	if not pl.playing or not track_t0.has(tname):
		return float(menu_pos.get(tname, 0.0))
	var t := _now() - float(track_t0[tname])
	var ln := _wm_len(pl) if _wm_pl.has(pl.get_instance_id()) else (pl.stream.get_length() if pl.stream != null else 0.0)
	return fposmod(t, ln) if ln > 0.0 else t


## 结算配乐：新主题曲从头淡入（胜利原音量，失败压低慢淡入），见 SETTLE_*
func play_settle(win: bool) -> void:
	if not groups.has("title") or groups["title"].is_empty():
		return
	after_stinger = ""
	stinger.stop()
	pending = {}
	menu_pos.erase("title")
	title_db = 0.0 if win else SETTLE_LOSE_DB
	title_db_target = title_db
	_start("title", 1.0 / (SETTLE_FADE_WIN if win else SETTLE_FADE_LOSE), 1.2)
	settle_on = true


## 当前曲目淡出、不接新曲（倒下过渡 / 终局击破慢动作里先收掉战斗曲，结算入场再放主题曲）
func music_out(out: float) -> void:
	pending = {}
	_release(out)


## 当前曲目提前放手（淡出），等 pending 里的下一首
func _release(out: float) -> void:
	if cur_track != "":
		group_rate[cur_track][1] = out
	cur_track = ""


## 游戏请求的分层 -> 某曲目第 i 层该不该开
func _stem_want(tname: String, i: int) -> float:
	if tname.begins_with("battle"):
		# 整首分层没有单独的危险层：危险时把驱动层（吉他 / 铜管）拉出来代替（原先危险层 = 高频紧张音）
		return 1.0 if [true, battle_lv >= 1, battle_lv >= 2 or battle_danger][i] else 0.0
	if tname.begins_with("final"):
		return 1.0 if i == 0 or final_p2 else 0.0
	return 1.0


## 战斗曲分层：lv 0 平静（base）/ 1 交战（+ 打击乐）/ 2 激战（+ 全奏）；danger 叠危险层。落在小节线上生效
func set_battle(lv: int, danger: bool) -> void:
	driven_t = 0.0
	battle_lv = lv
	battle_danger = danger


## 最终 Boss 二阶段加强层（落在小节线上）
func set_final_phase(p2: bool) -> void:
	final_p2 = p2


## 叠加短乐句：不改变当前曲目，直接叠在音乐之上（Boss 登场 / 击破）；from 为从第几秒开始
func play_overlay(oname: String, gain_db := 2.0, from := 0.0) -> void:
	if not overlays.has(oname):
		return
	var op: AudioStreamPlayer = overlay_pl[0]
	for p in overlay_pl:
		if not p.playing:
			op = p
			break
	op.stream = overlays[oname]
	op.volume_db = vol_target + gain_db
	op.play(from)
	overlay_t[oname] = _now() - from


## 某曲目是否正是当前曲目且仍在播放（用于等待不循环曲目播完）
func track_playing(tname: String) -> bool:
	if cur_track != tname:
		return false
	if lay.has(tname):
		return (lay[tname].players[0] as AudioStreamPlayer).playing
	return not groups[tname].is_empty() and (groups[tname][0] as AudioStreamPlayer).playing


var driven_t := 0.0      # 距离游戏上一次主动选曲的时间


# ---------------------------------------------------------------- 干员语音（Codex 交付 game/audio/voice，README 事件映射）
## 用户定（2026-09-26 第二版）：语音要全（不再按时长筛掉），但**不打断正在播的语音**、整体频率要低。
## 规则：同一时刻只有一条，占线时新语音直接放弃（部署语音排队）；两条之间至少隔 VOICE_GAP 秒；
## 每名干员自己的任意语音之间至少隔 VOICE_OP_GAP 秒；同一句另有冷却（一技能最长，因为它放得最频繁）。缺文件静默跳过。
## 例外（用户 2026-10-12「语音用1」，方案 A）：技能语音（skill_1/2/3）可以打断**正在播的战斗台词**（battle / W 笑声，
## VOICE_CHATTER）——台词 0.1 秒淡出，技能语音立即开播，全队间隔从打断时刻起算。部署语音、技能语音之间仍互不打断，
## 战斗台词不打断任何语音；台词播完后的 VOICE_GAP 静默期里技能语音照旧放弃（只打断「正在说的台词」，不抢间隔）。
const VOICE_MAX_LEN := 10.0            # 只防意外的超长文件；中文最长 7.2 秒，外语整句最长 9.5 秒（韩语 W 突击，11-15 由 8 提到 10）
const VOICE_GAP := 3.0                 # 两条语音之间至少间隔（全队）
const VOICE_OP_GAP := 15.0             # 同一名干员两条语音之间至少间隔
const VOICE_CD := {"ult": 0.0, "entry": 0.0, "command": 6.0, "skill_1": 45.0, "skill_2": 30.0, "skill_3": 20.0, "battle": 60.0, "w_laugh": 75.0, "lowhp": 20.0}
const VOICE_PRIO := {"ult": 5, "skill_3": 4, "skill_2": 3, "skill_1": 3, "entry": 2, "command": 1, "battle": 1, "w_laugh": 1, "lowhp": 1}
const VOICE_CHATTER := ["battle", "w_laugh", "lowhp"]   # 可被技能语音打断的战斗台词
const VOICE_CUT_FADE := 0.1            # 被打断的台词淡出秒数
## 响度归一（Codex 交付的各段 RMS 相差约 7 dB）：按各干员实测平均 RMS 拉到 -17 dB 附近（2026-09-26 测量）
## 第五批（10-12 量母带）：能天使平均 -13.2 dB → -4；德克萨斯 -17.7 → +0.5；星熊 / 安洁莉娜 / 浊心 -16.2～-16.4，与斯卡蒂、艾琳同档不调
## 第六批（10-22）：拉普兰德五条标准母带平均 -13.52 dB → -3.5；歌蕾蒂娅 -18.23 dB → +1。
const VOICE_TRIM := {"eyjafjalla": -4.0, "saria": 1.0, "wisadel": 1.0, "logos": 0.5, "exusiai": -4.0, "texas": 0.5, "lappland": -3.5, "gladiia": 1.0}
var voice_player: AudioStreamPlayer
var voice_fader: AudioStreamPlayer     # 被打断的台词换到这里淡出（与 voice_player 轮换）
var voice_fade_tw: Tween
var voice_key := ""                    # 正在播（或刚播完）的事件
var voice_cid := ""
var voice_play_end := 0.0              # 当前这条播完的时刻（不含 VOICE_GAP）
var voice_now := -1.0                  # 测试用时钟（≥ 0 时代替墙钟，test_core.test_voice_interrupt）
var voice_streams := {}                # 路径 -> AudioStream（null = 缺文件或超长）
var voice_last := {}                   # "cid:key" -> 上次播放时间
var voice_op_last := {}                # cid -> 该干员上次开口时间
var voice_prio := 0
var voice_end := 0.0
var voice_queue: Array = []            # [cid, key]


## 离开一局（game._release_run，手机网页）：局中 ensure() 补进来的音效（终结技等）从表里拿掉，连同全部历史语音一起退网页样本
## （引擎按双声道注册语音，237 条全播过约 99 MB）；正在播放的样本 __syAudioFree 返回 false，留着不动。返回退掉的条数
var _base_streams := {}

## 局内语音样本预算（11-08 iPhone 局中白屏：每句语音第一次播时被整段解码成双声道 float 注册进网页样本，一局里说过的每一句都留到离局，
## 三人局几分钟就是几十 MB）。手机网页每读一句新的之前：已注册语音合计超过 VOICE_KEEP_MB 就按最久没播先退（正在播的不动），
## 退掉的下次再说时重新解码（一句约 10–30 ms）。--bal=web/mobile_voice_trim=0 退回
const VOICE_KEEP_MB := 10.0
var voice_used := {}                   # 路径 -> 最近一次取用（毫秒）
var voice_trimmed := 0


func _voice_trim(keep_path: String) -> void:
	var cfg = get_node_or_null("/root/Cfg")   # sfx 比 Cfg 先加载，不能直接写 Cfg（-s 契约测试编译失败）
	if not (OS.has_feature("web") and cfg != null and cfg.mobile_web() and cfg.mobile_knob("mobile_voice_trim", 1.0)):
		return
	var sr: float = float(JavaScriptBridge.eval("window.__sySampleRate||0", true))   # 手机网页音频上下文 24 kHz（tools/web/power.js）
	if sr <= 0.0:
		sr = AudioServer.get_mix_rate()
	var reg: Array = []
	var total := 0.0
	for path in voice_streams:
		var st = voice_streams[path]
		if path != keep_path and st is AudioStream and AudioServer.is_stream_registered_as_sample(st):
			var mb: float = st.get_length() * sr * 2.0 * 4.0 / 1048576.0
			reg.append([int(voice_used.get(path, 0)), path, mb])
			total += mb
	if total <= VOICE_KEEP_MB:
		return
	if _free_ok == -1:
		_free_ok = 1 if str(JavaScriptBridge.eval("typeof window.__syAudioFree", true)) == "function" else 0
	if _free_ok != 1:
		return
	reg.sort()
	for r in reg:
		if total <= VOICE_KEEP_MB:
			break
		var st2: AudioStream = voice_streams[r[1]]
		var ok = JavaScriptBridge.eval("window.__syAudioFree('%d')" % st2.get_instance_id(), true)
		if ok != null and not bool(ok):
			continue   # 还在播
		voice_streams.erase(r[1])
		total -= float(r[2])
		voice_trimmed += 1

func release_run() -> int:
	var n := 0
	var ok := OS.has_feature("web") and str(JavaScriptBridge.eval("typeof window.__syAudioFree", true)) == "function"
	var drop: Array = []
	for k in streams:
		if not _base_streams.is_empty() and not _base_streams.has(k):
			drop.append(k)
	for k in drop:
		var st = streams[k]
		if ok and st is AudioStream and AudioServer.is_stream_registered_as_sample(st):
			var r0 = JavaScriptBridge.eval("window.__syAudioFree('%d')" % st.get_instance_id(), true)
			if r0 != null and not bool(r0):
				continue
			n += 1
		streams.erase(k)
	for path in voice_streams.keys():
		var st = voice_streams[path]
		if ok and st is AudioStream and AudioServer.is_stream_registered_as_sample(st):
			var r = JavaScriptBridge.eval("window.__syAudioFree('%d')" % st.get_instance_id(), true)
			if r != null and not bool(r):
				continue   # 还在播（结算语音）：留着
			n += 1
		voice_streams.erase(path)
	return n


func _voice_stream(cid: String, key: String) -> AudioStream:
	return _voice_file("%s_%s" % [cid, key])


## 语音语言（11-15 用户：原作日 / 英 / 韩配音，设置「语音语言」，缺省跟随界面语言；Cfg.voice_lang()）：
## 外语读 audio/voice/<ja|en|ko>/<主名>.ogg（tools/voice_lang_1115.py），该语言缺这一条时回退中文 audio/voice/<主名>.ogg。
## B站 Toy 包不带外语目录（tools/export_web.py --toy），Cfg 在 Toy 里也固定返回 zh
var voice_lang_test := ""              # 测试用：非空时代替 Cfg.voice_lang()（test_core.test_voice）
func _voice_lang() -> String:
	if voice_lang_test != "":
		return voice_lang_test
	if not is_inside_tree():
		return "zh"
	var cfg = get_node_or_null("/root/Cfg")
	return str(cfg.voice_lang()) if cfg != null and cfg.has_method("voice_lang") else "zh"


func _voice_file(stem: String) -> AudioStream:
	var lang := _voice_lang()
	if lang != "zh":
		var st_l := _voice_load("res://audio/voice/%s/%s.ogg" % [lang, stem])
		if st_l != null:
			return st_l
	return _voice_load("res://audio/voice/%s.ogg" % stem)   # WAV 母带在仓库 art/source/voice（不进包），见 tools/voice_ogg.py


func _voice_load(path: String) -> AudioStream:
	voice_used[path] = Time.get_ticks_msec()
	if not voice_streams.has(path):
		_voice_trim(path)
		var st: AudioStreamOggVorbis = _load_ogg(path)
		if st != null:
			st.loop = false
			if st.get_length() > VOICE_MAX_LEN:
				st = null
		voice_streams[path] = st
	return voice_streams[path]


## ---- 语音池（10-29 用户「语音多一点，否则歌蕾蒂娅一直重复『谁是猎物』」，docs/190）：
## 每名干员按触发类别各有一池原作语音（audio/voice/voice_pools.json，tools/voice_more_1029.py 生成），事件只决定用哪个池：
## 冷却 / 优先级 / 打断 / 间隔 / 合唱规则仍按事件名，完全不变。池内「洗牌不重复」：一轮放完再洗，新一轮第一句不接上一轮最后一句；
## 同一句（同一文件，几个池共用的也算）VOICE_REPEAT_GAP 秒内不再播——都在间隔内时普通语音放弃，玩家指挥回应（urgent / 合唱）播最久没播的那句。
## 选句用自己的 RNG，不碰玩法随机数（同 seed TRACE 不变）。没有池的事件（W 笑声、协同语音）照旧读 <干员>_<事件>.ogg。
const VOICE_POOL_OF := {"ult": "skill", "entry": "entry", "command": "command", "skill_1": "skill", "skill_2": "skill", "skill_3": "skill", "battle": "battle"}
const VOICE_REPEAT_GAP := 60.0
var voice_pools := {}                  # 干员 -> 池 -> [文件主名]；空字典 = 还没读
var voice_bags := {}                   # "干员:池" -> 这一轮还没放的
var voice_bag_last := {}               # "干员:池" -> 上一句
var voice_line_last := {}              # 文件主名 -> 上次播放时间
var voice_rng := RandomNumberGenerator.new()


func _voice_pool(cid: String, key: String) -> Array:
	if voice_pools.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice/voice_pools.json")) if FileAccess.file_exists("res://audio/voice/voice_pools.json") else null
		voice_pools = d.get("pools", {}) if d is Dictionary else {}
		voice_pools["_"] = {}   # 读过的标记
	return voice_pools.get(cid, {}).get(VOICE_POOL_OF.get(key, ""), [])


## 这次该播哪句（只看不改，真正开播时 _voice_commit）；"" = 池里都在同句间隔内
func _voice_pick(cid: String, key: String, force: bool) -> String:
	var pool := _voice_pool(cid, key)
	if pool.is_empty():
		return "%s_%s" % [cid, key]
	var bk: String = cid + ":" + str(VOICE_POOL_OF[key])
	var bag: Array = voice_bags.get(bk, [])
	if bag.is_empty():
		bag = pool.duplicate()
		for i in range(bag.size() - 1, 0, -1):
			var j := voice_rng.randi_range(0, i)
			var t = bag[i]
			bag[i] = bag[j]
			bag[j] = t
		if bag.size() > 1 and bag[0] == voice_bag_last.get(bk, ""):
			bag.push_back(bag.pop_front())
		voice_bags[bk] = bag
	var now := _vnow()
	for s in bag:
		if now - float(voice_line_last.get(s, -999.0)) >= VOICE_REPEAT_GAP:
			return s
	if not force:
		return ""
	var best: String = bag[0]
	for s in pool:
		if float(voice_line_last.get(s, -999.0)) < float(voice_line_last.get(best, -999.0)):
			best = s
	return best


func _voice_commit(cid: String, key: String, stem: String, now: float) -> void:
	voice_line_last[stem] = now
	if VOICE_POOL_OF.has(key):
		var bk: String = cid + ":" + str(VOICE_POOL_OF[key])
		voice_bags.get(bk, []).erase(stem)
		voice_bag_last[bk] = stem


func _vnow() -> float:
	return voice_now if voice_now >= 0.0 else Time.get_ticks_msec() / 1000.0


## 技能语音能否打断现在这条：只打断正在说的战斗台词（10-12 方案 A）
func voice_can_cut(key: String, now: float) -> bool:
	return key.begins_with("skill") and voice_key in VOICE_CHATTER and now < voice_play_end


## 播一条干员语音；queue = true 时占线则排队（部署语音用），否则直接放弃。
## urgent = true（指挥模式突击 / 归队回应，玩家按键触发，10-23 用户实测「听不到」）：不受同人 15 秒间隔、不受全队静默间隔，
## 能打断正在说的战斗闲聊（同技能语音口径）；只有正在播技能 / 部署 / 指挥语音时才放弃
## 终结技语音（用户 10-30「放终结技时把别的干员的语音停掉」）：开口时淡出正在说的任何一句、清掉排队，
## 说完后再留 VOICE_ULT_HOLD 秒，这段时间别的语音一律不播（ult.gd 也可用 voice_lock 延长到招式结束）
const VOICE_ULT_HOLD := 0.5
var voice_lock_until := -1.0
var op_skill_mute_until := -1.0   # 终结技放出期间干员技能音效静音（ult.gd 每帧续，docs/205 §2.1）
var voice_urgent: Array = []          # [干员, 事件, 截止时刻]：等当前这条播完立即补播的指挥回应
var voice_log := false                 # --voicelog（测试）：真正开播时打印 VOICEPLAY <干员> <事件>

## 这名干员有没有这条语音素材（指挥喊话缺素材时退到通用音效）
func has_voice(cid: String, key: String) -> bool:
	return not _voice_pool(cid, key).is_empty() or _voice_stream(cid, key) != null


## 终结技期间只让队长开口（用户 10-30「超必杀暂停直到干员必杀放完，队友都没有语音」；ult.gd 设 / 清，开关 ult/mate_voice_mute）：
## voice_only 非空时，别的干员的语音（技能 / 闲聊 / 指挥回应 / 合唱 / 笑声……）一律不播：正在播的淡出 MUTE_FADE 秒，新触发的直接丢（不排队补播）
var voice_only := ""
const MUTE_FADE := 0.15


func mute_mates(cid: String) -> void:
	voice_only = cid
	if cid == "":
		return
	voice_queue = voice_queue.filter(func(q): return str(q[0]) == cid)
	if not voice_urgent.is_empty() and str(voice_urgent[0]) != cid:
		voice_urgent = []
	chorus_pending = chorus_pending.filter(func(c): return str(c[0]) == cid)
	if voice_player != null and voice_player.playing and voice_cid != cid:
		_mute_fade(voice_player)
	for k in chorus:
		if str(k) != cid and (chorus[k] as AudioStreamPlayer).playing:
			_mute_fade(chorus[k])


func _mute_fade(p: AudioStreamPlayer) -> void:
	if not p.is_inside_tree():
		p.stop()
		return
	var tw := create_tween()
	var v0: float = p.volume_db
	tw.tween_property(p, "volume_db", v0 - 40.0, MUTE_FADE)
	tw.tween_callback(func():
		p.stop()
		p.volume_db = v0)


func voice(cid: String, key: String, queue := false, urgent := false, line := "") -> void:
	if voice_only != "" and cid != voice_only:
		return
	var now := _vnow()
	if key != "ult" and now < voice_lock_until:
		if voice_log:
			print("VOICESKIP %s %s ult_lock" % [cid, key])
		return
	var stem := line if line != "" else _voice_pick(cid, key, urgent)   # line：指定哪一句（终结技固定句，docs/205）
	var st: AudioStream = _voice_file(stem) if stem != "" else null
	if st == null:
		return
	var lk := cid + ":" + key
	if not urgent and now - float(voice_last.get(lk, -999.0)) < float(VOICE_CD.get(key, 8.0)):
		return
	if key != "entry" and not urgent and now - float(voice_op_last.get(cid, -999.0)) < VOICE_OP_GAP:
		return
	var prio: int = VOICE_PRIO.get(key, 1)
	# 占线：不打断（用户要求）；部署语音排队，其余放弃。例外：技能语音打断正在说的战斗台词（10-12）
	var busy: bool = voice_player.playing or now < voice_end
	if key == "ult":
		if voice_player.playing:
			_voice_fade_out()
		busy = false
		voice_queue.clear()
		voice_urgent = []
	elif urgent:
		busy = voice_player.playing and now < voice_play_end   # 静默间隔里照播
		if busy and (voice_key in VOICE_CHATTER or voice_key == "entry"):
			_voice_fade_out()   # 战斗闲聊 / 部署语音让路给玩家指挥回应
			busy = false
		elif busy:
			voice_urgent = [cid, key, now + 1.5]   # 技能 / 指挥语音正在播：等它播完补播，1.5 秒内没轮到就算了
			return
	if busy and voice_can_cut(key, now):
		_voice_fade_out()
		busy = false
	if busy:
		if voice_log:
			print("VOICESKIP %s %s busy(%s %s)" % [cid, key, voice_cid, voice_key])
		if queue and voice_queue.size() < 4:
			voice_queue.append([cid, key])
		return
	voice_last[lk] = now
	voice_op_last[cid] = now
	_voice_commit(cid, key, stem, now)
	voice_prio = prio
	voice_key = key
	voice_cid = cid
	voice_player.stream = st
	voice_player.volume_db = float(VOICE_TRIM.get(cid, 0.0))
	if voice_player.is_inside_tree():   # test_core 里不在场景树中，只验证调度
		voice_player.play()
	voice_play_end = now + st.get_length()
	voice_end = voice_play_end + VOICE_GAP
	if key == "ult":
		voice_lock_until = maxf(voice_lock_until, voice_play_end + VOICE_ULT_HOLD)
	if trace_on:
		trace.append([Engine.get_process_frames(), "voice:" + stem, voice_player.volume_db, 1.0])
	if voice_log:
		print("VOICEPLAY %s %s %s %s" % [cid, key, stem, voice_player.stream.resource_path if voice_player.stream != null else ""])


## 终结技期间别的干员不开口（ult.gd 在招式进行中调用，延长锁定）
const OP_SKILL_KINDS := ["s1", "s2", "s3", "big"]


func op_skill_mute(sec: float) -> void:
	op_skill_mute_until = maxf(op_skill_mute_until, Time.get_ticks_usec() / 1000000.0 + sec)


func voice_lock(sec: float) -> void:
	voice_lock_until = maxf(voice_lock_until, _vnow() + sec)


## 终结技按下的那一刻：正在说的语音淡出、清掉排队，再锁 sec 秒（提示音单独响，固定句随后开口，docs/205 §2.1）
func voice_hush(sec: float) -> void:
	if voice_player.playing:
		_voice_fade_out()
	voice_queue.clear()
	voice_urgent = []
	voice_lock(sec)


## 把正在播的那条换到 voice_fader 上淡出停掉，voice_player 腾出来给新语音
func _voice_fade_out() -> void:
	if voice_fade_tw != null and voice_fade_tw.is_valid():
		voice_fade_tw.kill()
	voice_fader.stop()
	var p := voice_fader
	voice_fader = voice_player
	voice_player = p
	if voice_fader.playing and is_inside_tree():
		voice_fade_tw = create_tween()
		voice_fade_tw.tween_property(voice_fader, "volume_db", voice_fader.volume_db - 40.0, VOICE_CUT_FADE)
		voice_fade_tw.tween_callback(voice_fader.stop)
	else:
		voice_fader.stop()


func _voice_tick() -> void:
	if not voice_urgent.is_empty() and not voice_player.playing:
		var u: Array = voice_urgent
		voice_urgent = []
		if _vnow() <= float(u[2]):
			voice(u[0], u[1], false, true)
	if voice_queue.is_empty() or voice_player.playing:
		return
	if _vnow() < voice_end:
		return
	var q: Array = voice_queue.pop_front()
	voice_prio = 0
	voice(q[0], q[1], false)


## 场景切换 / 回标题时清空（避免上一局的部署语音串到下一局）
func voice_reset() -> void:
	voice_lock_until = -1.0
	op_skill_mute_until = -1.0
	for lp in loops.values():
		lp.stop()
	voice_queue.clear()
	voice_only = ""
	voice_bags.clear()
	voice_line_last.clear()
	chorus_pending.clear()
	for cp in chorus.values():
		cp.stop()
	voice_player.stop()
	if voice_fade_tw != null and voice_fade_tw.is_valid():
		voice_fade_tw.kill()
	voice_fader.stop()
	voice_prio = 0
	voice_key = ""
	voice_play_end = 0.0


## ---- 指挥合唱（10-28 用户「突击时两名队友的台词可以交替或一起喊」）：突击 / 归队回应不走单通道，每名干员各一个播放器，
## 两名队友可以重叠（squad._stance_voice 按 command/voice_stagger 错开触发）；同一名干员自己不重叠（他这条还在播就不再喊）。
## 两条以上同时在播时每条压 duck_db（缺省 −3 dB）防爆音。其余口径同 urgent 指挥回应：不受同人 15 秒 / 全队静默间隔，
## 正在说的战斗闲聊 / 部署语音淡出让路；正在播技能语音时等它播完补播，截止 1.5 秒。播完后照常记全队静默间隔（其它语音规则不变）
var chorus := {}                       # 干员 id -> AudioStreamPlayer
var chorus_pending: Array = []         # [干员, 事件, 开播时刻, 截止时刻, 压低 dB]


func voice_chorus(cid: String, key: String, delay := 0.0, duck_db := -3.0) -> void:
	if voice_only != "" and cid != voice_only:
		return
	var now := _vnow()
	chorus_pending.append([cid, key, now + delay, now + delay + 1.5, duck_db])
	_chorus_tick()


func _chorus_tick() -> void:
	if chorus_pending.is_empty():
		return
	var now := _vnow()
	var keep: Array = []
	for c in chorus_pending:
		if now < float(c[2]):
			keep.append(c)
		elif not _chorus_play(c[0], c[1], float(c[4])) and now <= float(c[3]):
			keep.append(c)
	chorus_pending = keep


## true = 处理完（播了或放弃）；false = 等技能语音播完再试
func _chorus_play(cid: String, key: String, duck_db: float) -> bool:
	if voice_only != "" and cid != voice_only:
		return true   # 终结技期间队友不出声：放弃（不等）
	var stem := _voice_pick(cid, key, true)
	var st := _voice_file(stem)
	if st == null:
		return true
	var now := _vnow()
	var cp: AudioStreamPlayer = chorus.get(cid)
	if cp != null and cp.playing:
		return true   # 同一名干员自己不重叠
	if voice_player.playing and now < voice_play_end:
		if voice_key in VOICE_CHATTER or voice_key == "entry":
			_voice_fade_out()
		else:
			return false   # 技能语音正在播：等它播完
	if cp == null:
		cp = AudioStreamPlayer.new()
		cp.bus = "Voice"
		add_child(cp)
		chorus[cid] = cp
	var others: Array = chorus.values().filter(func(p): return p != cp and p.playing)
	var trim: float = float(VOICE_TRIM.get(cid, 0.0))
	cp.stream = st
	cp.volume_db = trim + (duck_db if not others.is_empty() else 0.0)
	cp.set_meta("trim", trim)
	if cp.is_inside_tree():
		cp.play()
	for p in others:
		if is_equal_approx(float(p.volume_db), float(p.get_meta("trim", 0.0))):
			p.volume_db = float(p.get_meta("trim", 0.0)) + duck_db   # 先开口的那条也压一点（只压一次）
			if trace_on:
				trace.append([Engine.get_process_frames(), "vduck:" + str(p.get_meta("vpath", "")), duck_db, 1.0])
	cp.set_meta("vpath", stem)
	voice_last[cid + ":" + key] = now
	_voice_commit(cid, key, stem, now)
	voice_op_last[cid] = now
	voice_end = maxf(voice_end, now + st.get_length() + VOICE_GAP)
	if trace_on:
		trace.append([Engine.get_process_frames(), "voice:" + stem, cp.volume_db, 1.0])
	if voice_log:
		print("VOICEPLAY %s %s %s chorus" % [cid, key, stem])
	return true


func _process(delta: float) -> void:
	_voice_tick()
	_chorus_tick()
	music_lp.cutoff_hz = lerp(music_lp.cutoff_hz, cut_target, clamp(delta * 3.0, 0.0, 1.0))
	# 兜底：若游戏场景没有主动选曲（未接入分层逻辑的版本），进入战斗时自动播放战斗曲
	driven_t += delta
	var sc := get_tree().current_scene
	if driven_t > 1.0 and not settle_on and sc != null and sc.get_script() != null and str(sc.get_script().resource_path).ends_with("game.gd") and MENU_TRACKS.has(cur_track):
		battle_lv = 1
		play_music("battle1")
	var now := _now()
	# 等着开播的曲目（Boss 进出，按墙钟）；迟到的那几毫秒从曲中补上
	if pending.has("at") and now >= float(pending.at):
		var p := pending
		pending = {}
		_start(p.track, float(p.fade_in), float(p.out), now - float(p.at))
	title_db = move_toward(title_db, title_db_target, delta * 3.0)   # 失败结算压低的主题曲回标题时 2 秒回到原音量
	if lay.has(cur_track):
		_lay_tick(cur_track)
	for tname in lay:
		var want := 1.0 if tname == cur_track else 0.0
		var rate: Array = group_rate[tname]
		var gv: float = move_toward(group_vol[tname], want, delta * (rate[0] if want > group_vol[tname] else rate[1]))
		group_vol[tname] = gv
		var on: Array = stem_on[tname]
		var sv: Array = stem_vol[tname]
		var pls: Array = lay[tname].players
		for i in pls.size():
			sv[i] = move_toward(sv[i], on[i], delta * (STEM_IN if on[i] > sv[i] else STEM_OUT))
			var pl: AudioStreamPlayer = pls[i]
			if pl.playing:
				var sdb: float = linear_to_db(maxf(gv * sv[i], 0.0001)) + vol_target
				if absf(pl.volume_db - sdb) > 0.0001:
					pl.volume_db = sdb
				if gv <= 0.0:
					pl.stop()
		if gv <= 0.0:
			_maybe_free(tname)
		else:
			_last_on[tname] = now
	for tname in groups:
		var want := 1.0 if tname == cur_track else 0.0
		var rate: Array = group_rate[tname]
		var gv: float = move_toward(group_vol[tname], want, delta * (rate[0] if want > group_vol[tname] else rate[1]))
		group_vol[tname] = gv
		if gv <= 0.0 and MENU_TRACKS.has(tname) and MENU_TRACKS.has(cur_track) and not groups[tname].is_empty() 				and (groups[tname][0] as AudioStreamPlayer).playing:
			menu_pos[tname] = track_pos(tname)   # 局外曲目淡完：记住位置，回到这个界面时接着放
		var gdb: float = linear_to_db(maxf(gv, 0.0001)) + vol_target + (title_db if tname == "title" else 0.0)
		for pl in groups[tname]:
			if absf(pl.volume_db - gdb) > 0.0001:   # 只在变了时设（性能 docs/50 §21：网页样本播放每设一次就是一次 JS 调用，稳态时每帧十几次）；属性按 32 位存，留一点容差
				pl.volume_db = gdb
			if gv <= 0.0 and pl.playing:
				pl.stop()
		if gv <= 0.0:
			_maybe_free(tname)
		else:
			_last_on[tname] = _now()
	if stinger.playing:
		if absf(stinger.volume_db - (vol_target + 4.0)) > 0.0001:
			stinger.volume_db = vol_target + 4.0
	elif after_stinger != "":
		# 结算短乐句播完：接续对应的循环（胜利变奏 / 沉底氛围）
		var nxt := after_stinger
		after_stinger = ""
		play_music(nxt)
	_wm_sync()


## 网页切曲释放（docs/50 §40）：引擎把每段配乐整段解码成样本、脚本没有注销接口，播过的曲子会一直占着（48 kHz 时 15 秒一句 5.5 MB）。
## 发布包 / 测量副本给引擎 JS 打了 window.__syAudioFree（tools/web/engine_patch.py）：一首曲子完全淡出、不是当前也不是下一首时，
## 把它所有句 / 层的样本按流的 instance id 释放；再播时引擎重新解码注册。局外也释放，保留 menu_pos 供返回时续播。
## 当前、待播、预热中的曲目不释放，JS 还会保护仍在播放或暂停的样本。不是网页或没打补丁时什么也不做。
var _freed := {}
var _next := {}
var _free_ok := -1


## 换曲时取消上一首尚未执行的预热；整首分层曲只在载入页预热第一首，避免提前驻留两三首完整 PCM。
func _queue_next(tname: String) -> void:
	if tname == "opening" and _next.has("battle1"):
		return   # 第一首已在载入页预热，开场引子期间继续保留
	for old in _next:
		for st in _track_streams(old):
			_warm_q.erase(st)   # 换曲 / 退出后，取消尚未执行的旧音乐预热，音效队列保留
	_next.clear()


func warm_pending() -> bool:
	return not _warm_q.is_empty()

var _last_on := {}   # 曲目最后一次是当前曲目的时刻（墙钟）：离开满 FREE_AFTER 秒才放，刚点播还没开起来的不放
const FREE_AFTER := 3.0

## 三种音乐容器共用的流清单：预热、释放与内存统计必须覆盖同一批资源。
func _track_streams(tname: String) -> Array:
	var sts: Array = []
	if lay.has(tname):
		for pl in lay[tname].players:
			sts.append(pl.stream)
	elif groups.has(tname):
		for pl in groups[tname]:
			sts.append(pl.stream)
	return sts

## 旧曲淡完到释放的等待（docs/305）：缺省 FREE_AFTER；手机网页换进 Boss / 最终 Boss 曲时不等——
## 旧曲 1.5 / 秒淡出约 0.67 秒到 0，Boss 曲 BOSS_HIT（0.75 秒）后才开：原来旧战斗曲要再挂 3 秒，最终 Boss 曲（406 秒 × 双声道）注册进来那几秒两首同驻，
## 网页实测音频 123 → 198 MB、护栏读数 452 → 527 MB（超 520 线触发清缓存）。web/mobile_music_swap = 0 退回旧写法
var _swap_fast := -1

func _free_after() -> float:
	if not _wm.is_empty() and _fast_swap_on():
		return 0.0   # 出包配乐（docs/319 §12）：浏览器异步解码，再回来重新解不卡主线程——手机网页任何换曲都立刻放掉旧曲（商人曲来回等不再两首同驻）
	var nt := str(pending.get("track", ""))
	if nt != "boss" and not nt.begins_with("final") and not nt.begins_with("battle"):
		return FREE_AFTER   # 11-08：换进战斗曲也不等（iPhone 两局恰好死在 3:00 / 7:00 的战斗曲换曲点，docs/319 §10）
	return 0.0 if _fast_swap_on() else FREE_AFTER


## 商店防抖（11-11 iPhone 四 Boss 连测第 2 局 2:43 闪退：闪退前约 1 分钟商店 ↔ 战斗一每 2 秒切一次、30 多次，
## 每次切回都重新下载 + 解码 + 混单声道（音频 35 ↔ 54 MiB 来回、JS 65 ↔ 85），iOS 的解码缓冲 / 离线渲染上下文回收跟不上）：
## - 在商店里：上一首战斗曲不放（商店是短停留，关店就回同一首），回战斗直接用还在内存里的解码结果；
## - 回到战斗后：商店曲再留 SHOP_LINGER 秒，期间又进商店也不重解。
## 只有「战斗 + 商店」两首同驻（≈ 原来每次换曲那一刻的峰值，不抬高峰值）；Boss / 最终 Boss 曲在播或待播时照旧立刻放（docs/305 换 Boss 曲不两首同驻）
## --bal=web/music_shop_hold=0 退回旧写法（tests/music_shop_flip_test 修前修后对照用）
const SHOP_LINGER := 20.0
var _shop_k := -1

func _shop_hold(tname: String) -> bool:
	if _shop_k < 0:
		var cfg = get_node_or_null("/root/Cfg")
		_shop_k = 1 if cfg == null or cfg.mobile_knob("music_shop_hold", 1.0) else 0
	if _shop_k == 0:
		return false
	var nt := str(pending.get("track", ""))
	if cur_track == "boss" or cur_track.begins_with("final") or nt == "boss" or nt.begins_with("final"):
		return false
	if cur_track == "shop" and tname.begins_with("battle"):
		return true
	if tname == "shop" and _now() - float(_last_on.get("shop", -99.0)) < SHOP_LINGER:
		return true
	return false


func _fast_swap_on() -> bool:
	if _swap_fast < 0:
		var cfg = get_node_or_null("/root/Cfg")
		_swap_fast = 1 if cfg != null and cfg.web_lean("mobile_music_swap", "desk_music_swap") else 0   # 11-17 电脑网页也立刻放（docs/355：48 kHz 双声道一首战斗曲三层约 146 MB）
	return _swap_fast == 1


func _maybe_free(tname: String) -> void:
	if tname == cur_track or tname == str(pending.get("track", "")):
		_last_on[tname] = _now()
		return
	if _freed.has(tname) or _next.has(tname) or tname == after_stinger or cur_track == "" or _now() - float(_last_on.get(tname, -99.0)) < _free_after():
		return
	if _shop_hold(tname):
		return
	if _wm_free(tname):
		_freed[tname] = true
		return
	if _free_ok < 0:
		_free_ok = 1 if OS.has_feature("web") and str(JavaScriptBridge.eval("typeof window.__syAudioFree", true)) == "function" else 0
	if _free_ok == 0:
		return
	var sts: Array = _track_streams(tname)
	var released := true
	var n := 0
	for st in sts:
		if st is AudioStream and AudioServer.is_stream_registered_as_sample(st):
			var result = JavaScriptBridge.eval("window.__syAudioFree('%d')" % st.get_instance_id(), true)
			if result != null and not bool(result):   # JS Boolean 经 eval 返回 int 0 / 1
				released = false   # 尚有播放引用：下一帧重试，不能提前标记已释放
			else:
				n += 1
	if released:
		_freed[tname] = true
	if n > 0 and not (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).is_empty():
		print("PF AUDIOFREE track=%s n=%d mb=%s" % [tname, n, str(JavaScriptBridge.eval("window.__syAudioMB?window.__syAudioMB().toFixed(1):-1", true))])


func toggle_music() -> bool:
	music_muted = not music_muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), music_muted)
	return music_muted


## Boss 大招固定音效（docs/38 §8.11，tools/gen_sfx_cues.py）：同一类招式同一组音，听音就知道怎么躲；
## 起手音上再叠这只 Boss 的专属音色。CUE_VOL 把各文件拉到同一实际电平（外放口径）：起手 / 命中约 -18、专属层 -22、
## 光束改用中低频脉冲，最响 100 ms 约 -24（起手）/ -23（命中），给配乐留空间。
## 全场警报最响（-11）。类别可用中文或英文键；缺文件时 play() 本来就静默
const CUE_CAT := {"落地": "land", "冲锋": "charge", "光束": "beam", "近身": "melee", "全场": "global", "阶段": "phase"}
const CUE_VOL := {"boss_archon": -10.2, "boss_bishop": -11.0, "boss_carmen": -11.5, "boss_iberia": -11.5, "boss_immortal": -11.2, "boss_ishar": -5.1, "boss_izumik": -6.1, "boss_knight_boss": -7.9, "boss_paranoia": -7.5, "boss_path": -7.1, "cue_beam_hit": -4.1, "cue_beam_start": -8.6, "cue_charge_hit": -0.6, "cue_charge_start": -3.6, "cue_global_hit": -1.8, "cue_global_start": -6.5, "cue_land_hit": -2.0, "cue_land_start": -1.3, "cue_melee_hit": 0.9, "cue_melee_start": -2.6, "cue_phase_start": -3.1}


func play_cue(cat: String, boss: String, stage := "start") -> void:
	var c: String = CUE_CAT.get(cat, cat)
	var n := "cue_%s_%s" % [c, stage]
	play(n, float(CUE_VOL.get(n, -18.0)), 1.0, 0.03)
	if stage == "start":
		var b := "boss_" + boss
		play(b, float(CUE_VOL.get(b, -22.0)), 1.0, 0.0)


## 萨米 Boss 材料音（docs/455 第 13–17 号，用户 12-25 定）：冰 / 木 / 土 / 火 / 沙各一对起手和命中，代替五种材料共用的 cue_*；哪招是什么材料在 sami_boss.SND_MAT / SND_MV。
## cat 是招式类别（telegraph.cue_cat），只拿来取音量。连着落的小落点走 mat_tap：轻 4 dB、同一种材料 MAT_GAP 秒内只放一声、音高小幅随机（意志的冰凌原来每秒 10 声一样的 boom）
const MAT_GAP := 0.13
var mat_last := {}
var mat_soft := {}   # 这种材料上一声是不是轻的小落点


func play_mat(mat: String, stage: String, cat := "land") -> void:
	var v := float(CUE_VOL.get("cue_%s_%s" % [CUE_CAT.get(cat, cat), stage], -18.0))
	var n := "bm_%s_%s" % [mat, stage]
	if stage == "hit":
		if mat_soft.get(mat, false):
			last.erase(n)   # 刚放过一声轻的，也不能把招式这一声并掉
		mat_soft[mat] = false
		mat_last[mat] = _clock()   # 紧跟着的小落点并进这一声
	play(n, maxf(v, -5.0 if stage == "start" else -2.0), 1.0, 0.03)


func mat_tap(mat: String) -> void:
	var now := _clock()
	if now - float(mat_last.get(mat, -1.0)) < MAT_GAP:
		return
	mat_last[mat] = now
	mat_soft[mat] = true
	play("bm_%s_hit" % mat, -6.0, 1.0, 0.06)


## 手动操作的音量（tools/gen_sfx_events.py；外放口径）：蓄距离循环 -24、释放 -17、被闸门拦住的「咔」-28
const ULP_LOOP_DB := -18.0
const ULP_RELEASE_DB := -2.1
const ATK_GATE_DB := -10.6

## 循环音效（乌尔比安 S3 手动蓄距离等）：loop_start 开始（已在播只改音量 / 音高），loop_pitch 每帧改音高，loop_stop 停。
## 各名字一个独立播放器，不占一次性音效的 32 个；新一局（voice_reset）时全部停掉
var loops := {}


func loop_start(name: String, vol := 0.0, pitch := 1.0) -> void:
	if streams.get(name) == null:
		return
	var p: AudioStreamPlayer = loops.get(name)
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		var st: AudioStream = streams[name]
		if st is AudioStreamWAV:
			st = st.duplicate()
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(st.get_length() * st.mix_rate)
		p.stream = st
		loops[name] = p
	p.volume_db = vol
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	if not p.playing:
		p.play()


func loop_pitch(name: String, pitch: float) -> void:
	var p: AudioStreamPlayer = loops.get(name)
	if p != null:
		p.pitch_scale = clampf(pitch, 0.25, 4.0)


func loop_stop(name: String) -> void:
	var p: AudioStreamPlayer = loops.get(name)
	if p != null:
		p.stop()


## ---- 混音优先级（协调人 9/30：后期 200+ 敌人时同时发声会糊）
## 一次性音效共 32 个播放器。同名音 MERGE_T 秒内合并（取 LIMIT 与它的较大者）；满槽时抢占正在播的最低优先级音，
## 自己优先级不高于它就丢弃；已有 DUCK_AT 个在响时，优先级 ≤2 的音降 6 dB。统计计数给 --perf 测量用（sfx_stat）
const MERGE_T := 0.05
const LOW_CAP := 16   # 低画质档（Cfg.quality == "low"）：同时发声上限 16，拥挤时优先级 ≤2 直接丢弃而不是降音量
const DUCK_AT := 12   # 标准局 99% 的帧 ≤15 个同时发声：只在最密的几成帧里压低优先级 ≤2 的音
## 5 Boss 大招 / 阶段 / Boss 事件；4 主控状态与操作反馈；3 灯标、技能发动；2 一般攻击 / 敌人（缺省）；1 拾取、击杀、命中
const PRIO_NAME := {
	"lamp_out": 5, "roar": 5, "hunt_warn": 5, "hunt_close": 5, "hunt_break": 4, "izu_wave_count": 5, "cocoon_form": 5, "shell_break": 5,
	"cocoon_revive": 5, "izu_lamp_lit": 5, "izu_absorb": 5, "stake_hit": 5, "stake_shatter": 4, "carmen_sword": 5, "ishar_land_break": 5, "paranoia_land_break": 5, "bishop_panic": 5, "knight_frost": 4,
	"nerve_burst": 4, "apop_pause": 4, "apop_resume": 4, "hurt": 4, "dodge": 4, "levelup": 4, "relic": 4, "heartbeat": 4, "ulp_release": 4,
	"atk_gate": 4, "ui_move": 4, "ui_ok": 4, "start": 4, "skill": 3, "hurt_heavy": 4, "kill_big": 3, "kill_shell": 3,
	"beacon_tick": 3, "beacon_lit": 3, "beacon_end": 3, "beacon_fizzle": 3, "mire_clear": 3, "crit_tick": 3, "break_hit": 3, "break_open": 5, "lamp_empty": 4, "heartbeat_hi": 4, "lamp_heart": 4,
	"shaman_drum": 4, "shaman_drum_hi": 4,   # 雪祀鼓点（docs/393 §16.1）：节拍是玩法信息，不能被挤掉
	"pickup": 1, "kill": 1, "hit": 1,
	# Repeated gunfire yields to telegraphs and can be attenuated in a dense mix.
	"op_exusiai_atk": 2, "op_exusiai_atk_b": 2, "op_exusiai_atk_c": 2, "op_exusiai_hit": 1,
}
## ---- 连发节流（用户 10-13「冲锋的音效触发太频繁了有点吵闹」）：在 LIMIT（同名最短间隔）之外再加两道旋钮——
## VOICE_CAP：同名音同时在响的上限（到上限就丢弃这次，不抢占）；带位置的音（play_at）按离画面多远降音量：
## 画面内照常，出画面边缘后 OFF_FADE 像素内线性降到 −OFF_DB，再远（> OFF_FADE）不播。view 由 music_director 每帧写（空 = 不按距离处理）
## 实测（安洁莉娜 + 德克萨斯 + 推进之王，8–12 分钟）：用户说的「冲锋」是推进之王 S1「冲锋号令」的发动音 op_siege_s1——
## 技能类音量（OP_VOL s1 = −4 dB），S1 回技力快，每秒 0.4–0.53 次（约 2 秒一下）；敌方冲锋预警 cue_charge_* 只在 Boss 战 0.03–0.13 次 / 秒，
## 骑士 knight_charge 没出现。节流：冲锋号令全局至少隔 SIEGE_S1_GAP 秒（技能照常放，只是不每次都响），同名音同时只响 1 个；
## 冲锋类预警同时最多 1 个；骑士冲锋按位置降音量（world.gd 用 play_at）
const SIEGE_S1_GAP := 4.5
const VOICE_CAP := {"op_siege_s1": 1, "cue_charge_start": 1, "cue_charge_hit": 1, "knight_charge": 2,
	"cue_beam_start": 1, "cue_beam_hit": 1, # 后续轮次重启同名音，起手与命中各保留一个
	"op_wisadel_quake": 2, "op_wisadel_hit": 3, "op_wisadel_big": 2, "op_kaltsit_big": 2, "op_eyjafjalla_big": 3,
	"exusiai_gun": 4, "exusiai_burst": 1, "op_exusiai_hit": 1}
const OFF_FADE := 480.0
const OFF_DB := 12.0
var view := Rect2()

func voice_group(name: String) -> String:
	if name in ["op_exusiai_atk", "op_exusiai_atk_b", "op_exusiai_atk_c"]:
		return "exusiai_gun"
	if name in ["op_exusiai_s1", "op_exusiai_s2", "op_exusiai_s3", "op_exusiai_big"]:
		return "exusiai_burst"
	return name


## 带世界坐标的音效：离画面越远越轻，太远不播（见 OFF_FADE / OFF_DB）
func play_at(name: String, pos: Vector2, vol := 0.0, pitch := 1.0, pitch_var := 0.08) -> void:
	if view.has_area() and not view.has_point(pos):
		var q: Vector2 = pos.clamp(view.position, view.end)
		var d: float = pos.distance_to(q)
		if d > OFF_FADE:
			_by(name, 0)
			_by(name, 3)
			return
		vol -= OFF_DB * d / OFF_FADE
	play(name, vol, pitch, pitch_var)


var sfx_stat := {"plays": 0, "merged": 0, "dropped": 0, "stolen": 0, "ducked": 0, "voices_max": 0, "us": 0}
## --sfxstat（仅测试，Cfg.dev_args）：按音名计数 [请求, 实播, 同名合并, 满槽丢弃, 降音量]；--perf 结束时按类别汇总打印（run/autotest.gd）
var sfx_by := {}
var sfx_by_on := -1   # -1 = 还没读开关


func _by(name: String, idx: int) -> void:
	if sfx_by_on < 0:
		var cfg: Node = get_node_or_null("/root/Cfg")
		sfx_by_on = 1 if (cfg != null and cfg.dev_args().has("--sfxstat")) else 0
	if sfx_by_on == 0:
		return
	if not sfx_by.has(name):
		sfx_by[name] = [0, 0, 0, 0, 0]
	sfx_by[name][idx] += 1


func sfx_prio(name: String) -> int:
	if PRIO_NAME.has(name):
		return PRIO_NAME[name]
	if name.begins_with("cue_") or name.begins_with("boss_"):
		return 5
	if name.begins_with("bm_"):   # 材料音：起手和 cue_* 一样不能被挤掉；命中有密集的小落点，低一档
		return 5 if name.ends_with("_start") else 4
	if name.begins_with("op_"):
		return 3 if (name.ends_with("_s1") or name.ends_with("_s2") or name.ends_with("_s3") or name.ends_with("_big")) else 2
	return 2


## 寻访 / 十连音效（tools/gen_hh_sfx.py 程序合成，10-26）：不进开局预载表，第一次打开寻访时才读（网页包按需、不预解码）
const HH_SFX := ["hh_drop", "hh_zip", "hh_hum", "hh_burst", "hh_star6", "hh_reveal", "hh_card", "hh_done"]
## 录屏配音用（测试局主线照样静音）：trace_on 时把每次真正放出的音效记成 [渲染帧号, 名字, 音量 dB, 音高]，
## 录屏脚本按记录离线混音再合进视频（tools/probes/first_tenpull_rec.py）；不改变任何播放行为
var trace_on := false
var trace: Array = []


func ensure(names: Array) -> void:
	for n in names:
		if not streams.has(n):
			streams[n] = _load_wav("res://audio/sfx/%s.wav" % n)


## --sfxlog（仅测试，Cfg.dev_args）：干员音效请求（op，节流前）打 SFXOP，每次播放请求打一行 SFXLOG <游戏时间> <音名> <音量 dB> <音高> <音高随机>（节流前；离线按同一份事件表混音对照新旧音效用，docs/255 §7）
var sfx_log := false


## --sfxlog 用的游戏时间（快进局一帧走好几步，引擎帧号对不上时间）：当前场景是 game.gd 时取它的 t，否则 −1
func _log_t() -> float:
	var sc := get_tree().current_scene
	return float(sc.get("t")) if sc != null and sc.get("t") != null else -1.0

func play(name: String, vol := 0.0, pitch := 1.0, pitch_var := 0.08, raw := false) -> void:
	if sfx_log:
		print("SFXLOG %.4f %s %.2f %.3f %.3f" % [_log_t(), name, vol, pitch, pitch_var])
	if not raw and not tame_mute.is_empty() and tame_mute.has(name):
		return
	if not raw and tame_pmax.has(name):
		pitch = minf(pitch, float(tame_pmax[name]))
	if not raw and tame_db.has(name):
		vol += float(tame_db[name])
	if not streams.has(name) and name.begins_with("hh_"):
		ensure([name])
	if not streams.has(name) or streams[name] == null:
		if ALT.has(name) and streams.get(ALT[name][0]) != null:   # 缺文件：借近似音（docs/53）
			var alt: Array = ALT[name]
			play(alt[0], vol + float(alt[2]), pitch * float(alt[1]), pitch_var)
		return
	var t0 := Time.get_ticks_usec()
	var now := _clock()
	_by(name, 0)
	var lim: float = maxf(MERGE_T, float(limit_override.get(name, LIMIT.get(name, op_limit.get(name, 0.0)))))
	var mixed: bool = not raw and MIX_NAMES.has(name)
	if mixed and mix.get("gap", false):
		lim = maxf(lim, float(MIX_GAP.get(name, 0.0)))
	if now - float(last.get(name, -1.0)) < lim:
		sfx_stat.merged += 1
		_by(name, 2)
		if mixed and name == "kill" and mix.get("kill_merge", false):
			_mix_gate(name, now, vol, pitch_var)   # 间隔内被并掉的击杀也计数，凑够数补「厚」层
		return
	if mixed:
		var gate: Array = _mix_gate(name, now, vol, pitch_var)
		if not gate[0]:
			sfx_stat.merged += 1
			_by(name, 2)
			return
		vol = gate[1]
		pitch_var = gate[2]
	# 同轮已在 MERGE_T 内合并；新一轮替换旧尾音，不能因上一轮仍在响而吞掉。
	if name in ["cue_beam_start", "cue_beam_hit"]:
		for c in players:
			if c.playing and c.get_meta("sname", "") == name:
				c.stop()
	var prio := sfx_prio(name)
	var cfg: Node = get_node_or_null("/root/Cfg")
	var low: bool = cfg != null and str(cfg.get("quality")) == "low"
	var busy := 0
	var p: AudioStreamPlayer = null
	var lowest: AudioStreamPlayer = null
	var low_prio := 99
	var same := 0
	var group := voice_group(name)
	var np: int = players.size()
	var i0: int = next
	var pj := -1
	var lj := -1
	if _v_pri.size() != np:
		_v_pri.resize(np)
		_v_pri.fill(2)
		_v_grp.resize(np)
	for i in np:   # 一声要看一遍 32 个播放器：分组和优先级记在自己的数组里，不逐个翻 meta（docs/50 §54.4）
		var j: int = (i0 + i) % np
		if not players[j].playing:
			if pj < 0:
				pj = j
				i0 = (i0 + i + 1) % np   # 原来就是取到空位后从新的起点接着数，照旧
				next = i0
			continue
		busy += 1
		if _v_grp[j] == group:
			same += 1
		if _v_pri[j] < low_prio:
			low_prio = _v_pri[j]
			lj = j
	if pj >= 0:
		p = players[pj]
	if lj >= 0:
		lowest = players[lj]
	if VOICE_CAP.has(group) and same >= int(VOICE_CAP[group]):
		sfx_stat.dropped += 1
		_by(name, 3)
		return
	if low and busy >= LOW_CAP:
		p = null   # 低画质：按 16 个算满槽
	if low and busy >= DUCK_AT and prio <= 2:
		sfx_stat.dropped += 1
		_by(name, 3)
		return
	if p == null:
		if lowest == null or low_prio >= prio:   # 满槽且没有比自己低的：丢弃
			sfx_stat.dropped += 1
			_by(name, 3)
			return
		p = lowest
		pj = lj
		p.stop()
		sfx_stat.stolen += 1
		busy -= 1
	last[name] = now
	if mixed:
		_mix_commit(name, now)
	if busy >= DUCK_AT and prio <= 2:
		vol -= 6.0
		sfx_stat.ducked += 1
		_by(name, 4)
	if world_duck_db < 0.0 and (world_duck_keep == "" or not name.begins_with(world_duck_keep)):
		vol += world_duck_db   # 时停：世界的声音一起沉下去
	p.stream = streams[name]
	p.volume_db = vol
	p.pitch_scale = pitch * prng.randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	p.set_meta("prio", prio)
	p.set_meta("sname", name)
	_v_pri[pj] = prio
	_v_grp[pj] = group
	p.play()
	if trace_on:
		trace.append([Engine.get_process_frames(), name, p.volume_db, p.pitch_scale])
	sfx_stat.plays += 1
	_by(name, 1)
	sfx_stat.voices_max = maxi(int(sfx_stat.voices_max), busy + 1)
	sfx_stat.us += Time.get_ticks_usec() - t0


## 干员音效：op("skadi", "atk")；vol 为相对该类别默认音量的偏移。没有专属文件时退回通用音效
## 「冲锋号令·γ型」（推进之王 S1、德克萨斯 S2）发动音（10-28 用户「有点烦」→「碎响一声就行」）：
## "soft"（定稿缺省）= 发动时只响一下约 0.1 秒、比普攻轻约 6 dB 的碎响（op_*_soft，tools/gen_sfx_cmd_cue_1028.py）；两个技能共用一道节流
## CMD_SOFT_GAP，同时触发 / 连续触发合并成一声；"old" 原样（推进之王 0.91 秒号角 / 德克萨斯借跃空锤风声）、"mute" 不播，测试用 --cmdcue=old|mute 对照
const CMD_CUE_NAMES := ["op_siege_s1", "op_texas_s2"]
const CMD_SOFT_GAP := 0.6
var cmd_cue := "soft"


func op(oid: String, kind: String, vol := 0.0, pitch := 1.0, pitch_var := 0.05) -> void:
	if kind in OP_SKILL_KINDS and Time.get_ticks_usec() / 1000000.0 < op_skill_mute_until:
		return   # 终结技播放中：队友 / 队长技能自带的音效不出声（10-31 用户：推进之王落地给全队回技力，技能当场放出，那声「咚」盖住砸地）
	var sn := "op_%s_%s" % [oid, kind]
	if sfx_log:
		print("SFXOP %.4f %s %.2f %.3f %.3f" % [_log_t(), sn, vol, pitch, pitch_var])   # 干员音效请求（OP_GAP 节流前）
	if sn in CMD_CUE_NAMES and cmd_cue != "old":
		if cmd_cue == "mute":
			return
		sn += "_soft"
		pitch = 1.0
		var nowc := _clock()
		if nowc - float(op_last.get("cmd_cue", -99.0)) < CMD_SOFT_GAP:
			sfx_stat.merged += 1
			return
		op_last["cmd_cue"] = nowc
	if OP_GAP.has(sn):
		var now := _clock()
		if now - float(op_last.get(sn, -99.0)) < float(OP_GAP[sn]):
			sfx_stat.merged += 1
			return
		op_last[sn] = now
	var v: float = float(OP_VOL.get(kind, -8.0)) + vol + float(OP_DB.get(sn, 0.0))
	pitch_var = maxf(pitch_var, float(OP_PVAR.get(sn, 0.0)))
	var pn := sn
	if OP_ROT.has(sn) and streams.get(OP_ROT[sn][0]) != null:
		var vs: Array = OP_ROT[sn]
		var k: int = int(op_rot.get(sn, 0))
		op_rot[sn] = k + 1
		k %= vs.size() + 1
		pn = sn if k == 0 else str(vs[k - 1])
	if streams.get(pn) != null:
		_op_log(sn, pn, v, pitch, pitch_var)
		play(pn, v, pitch, pitch_var)
	elif OP_ALT.has(sn) and streams.get(OP_ALT[sn][0]) != null:
		var alt: Array = OP_ALT[sn]
		_op_log(sn, alt[0], v + float(alt[2]), pitch * float(alt[1]), pitch_var)
		play(alt[0], v + float(alt[2]), pitch * float(alt[1]), pitch_var)
	elif OP_FALLBACK.has(kind):
		_op_log(sn, OP_FALLBACK[kind], v, pitch, pitch_var)
		play(OP_FALLBACK[kind], v, pitch, pitch_var)


## --sfxstat：干员动作 -> 实际文件、音量、音高（docs/113 音效盘点用）。sfx_op[op_<id>_<类别>] = {n, file, v0, v1, vsum, p0, p1, var}
var sfx_op := {}


func _op_log(sn: String, file: String, v: float, p: float, pv: float) -> void:
	if sfx_by_on < 0:
		var cfg: Node = get_node_or_null("/root/Cfg")
		sfx_by_on = 1 if (cfg != null and cfg.dev_args().has("--sfxstat")) else 0
	if sfx_by_on != 1:
		return
	var r: Dictionary = sfx_op.get(sn, {"n": 0, "file": {}, "v0": 99.0, "v1": -99.0, "vsum": 0.0, "p0": 99.0, "p1": 0.0, "var": pv})
	r.n += 1
	r.file[file] = int(r.file.get(file, 0)) + 1
	r.v0 = minf(r.v0, v)
	r.v1 = maxf(r.v1, v)
	r.vsum += v
	r.p0 = minf(r.p0, p)
	r.p1 = maxf(r.p1, p)
	r["var"] = maxf(float(r["var"]), pv)
	sfx_op[sn] = r


## 重击闷音（combat.hurt，docs/53）：配乐低通立刻压到 hz，之后由 cut_target（music_director 每帧设）按 _process 的速率回升
func duck_music(hz: float) -> void:
	if music_lp != null:
		music_lp.cutoff_hz = minf(music_lp.cutoff_hz, hz)


## Enemy attack cues: distance attenuation and shared per-kind throttling.
## Called once when the attack begins, never per animation frame.
func enemy(kind: String, distance := 0.0) -> void:
	if kind not in ["screech", "spit", "bite", "nerve", "acid", "elite"] or distance > 800.0:
		return
	var attenuation := clampf(distance / 800.0, 0.0, 1.0) * 18.0
	play("enemy_" + kind, -13.0 - attenuation, 1.0, 0.07)


## --audiofree（仅测试，网页，docs/50 §40）：量网页样本解码后的实际字节、以及丢掉流 / 播放器后样本是否真释放。
## 要配合 tools/probes/audio_web.py（测量副本里把引擎的 GodotAudio.samples 挂到 window.__GAS 才读得到）
func _js_samples() -> String:
	var r = JavaScriptBridge.eval("(()=>{const m=window.__GAS;if(!m)return 'nomap';let n=0,live=0,b=0;for(const [k,s] of m){n++;const a=s._audioBuffer;if(a){live++;b+=a.length*a.numberOfChannels*4;}}return n+' live='+live+' MB='+(b/1048576).toFixed(1)+' sr='+(window.__GACTX?window.__GACTX.sampleRate:0);})()", true)
	return str(r)


func _audio_free_test() -> void:
	await get_tree().create_timer(2.0).timeout
	print("PF AUDIOFREE start " + _js_samples())
	var path := "res://audio/music/suno_battle1_base.ogg"
	var st: AudioStream = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	print("PF AUDIOFREE len=%.2fs" % st.get_length())
	AudioServer.register_stream_as_sample(st)
	await get_tree().create_timer(1.0).timeout
	print("PF AUDIOFREE registered " + _js_samples())
	var pl := AudioStreamPlayer.new()
	pl.stream = st
	pl.bus = "Music"
	add_child(pl)
	pl.play()
	await get_tree().create_timer(2.0).timeout
	print("PF AUDIOFREE playing " + _js_samples())
	pl.stop()
	pl.queue_free()
	pl = null
	await get_tree().create_timer(1.0).timeout
	print("PF AUDIOFREE player_freed " + _js_samples())
	print("PF AUDIOFREE ids keys=%s mine=%d" % [str(JavaScriptBridge.eval("Array.from(window.__GAS.keys()).join(',')", true)), st.get_instance_id()])
	JavaScriptBridge.eval("(()=>{const s=window.__GAS.get('%d');if(s)s.clear();})()" % st.get_instance_id(), true)
	await get_tree().create_timer(1.0).timeout
	print("PF AUDIOFREE js_cleared %s registered=%s" % [_js_samples(), str(AudioServer.is_stream_registered_as_sample(st))])
	AudioServer.register_stream_as_sample(st)
	var pl2 := AudioStreamPlayer.new()
	pl2.stream = st
	pl2.bus = "Music"
	add_child(pl2)
	pl2.play()
	await get_tree().create_timer(1.5).timeout
	print("PF AUDIOFREE reregistered_playing %s playing=%s pos=%.2f" % [_js_samples(), str(pl2.playing), pl2.get_playback_position()])
	pl2.queue_free()
	st = null
	await get_tree().create_timer(2.0).timeout
	print("PF AUDIOFREE stream_dropped " + _js_samples())
	# 再试：一次读战斗二的三层、全注册，再全部丢掉
	var arr: Array = []
	for layer in ["base", "pulse", "drive"]:
		var s2: AudioStream = ResourceLoader.load("res://audio/music/suno_battle2_%s.ogg" % layer, "", ResourceLoader.CACHE_MODE_IGNORE)
		if s2 != null:
			AudioServer.register_stream_as_sample(s2)
			arr.append(s2)
	await get_tree().create_timer(2.0).timeout
	print("PF AUDIOFREE battle2_all_registered n=%d %s" % [arr.size(), _js_samples()])
	arr.clear()
	await get_tree().create_timer(2.0).timeout
	print("PF AUDIOFREE battle2_dropped " + _js_samples())
	print("PF FTDONE")


## --musictour（仅测试，网页，docs/50 §40）：停在标题页，按 标题 → 战斗一 → 中期 Boss → 战斗二 → 战斗三 → 最终 Boss → 标题 依次切曲，
## 战斗强度拉满（各层都响），每 5 秒打一行 PF AUDIOMEM（引擎样本表实际 MB），看切曲释放后音频内存的曲线
func _music_tour() -> void:
	var plan := [["title", 8.0], ["battle1", 40.0], ["boss", 35.0], ["battle2", 40.0], ["battle3", 40.0], ["final", 45.0], ["title", 12.0]]
	var t0 := _now()
	for st in plan:
		battle_lv = 2
		play_music(str(st[0]))
		var end := _now() + float(st[1])
		while _now() < end:
			await get_tree().create_timer(5.0).timeout
			print("PF AUDIOMEM t=%.0f want=%s cur=%s mb=%.1f" % [_now() - t0, str(st[0]), cur_track, sample_mem_mb()])
	print("PF FTDONE")


# ---------------------------------------------------------------- 网页配乐出包（11-08 docs/319 §12，tools/web_music.py + tools/web/web_music.js）
## 引擎把配乐注册成网页样本时先在 WASM 堆里整段解码（一首 200 秒约 +100 MB 堆高水位，只涨不缩；iPhone B站 App 开局 WASM 513 MB）。
## 网页包里长配乐不进主包，改成单独的 AAC，由浏览器 decodeAudioData 解码、在引擎同一个音频上下文里播。这里的播放器换成 1/10 秒静音循环占位：
## 淡入淡出、分层、换曲、Boss 进出、记位置续播等逻辑一律照旧作用在占位器上；每帧末尾 _wm_sync 把「谁在播 / 从第几秒 / 音量」同步给 JS，
## 位置按 track_t0 墙钟算（同 _lay_pos），同一帧开播的各层一批交给 JS 同时 start。配乐总线音量 / 静音（Music × Master）与低通（music_lp）一并同步。
## 只在网页、副本里有 audio/music/web_music.json 且页面装了 web_music.js 时启用；桌面与旧包照旧走 OGG
const SHOP_LOOP := 972797.0 / 44100.0
var _wm := {}           # 文件名 -> {len, url}
var _wm_pl := {}        # 占位播放器 instance id -> {pl, track, name, on, g}
var _wm_ph: AudioStreamWAV = null
var _wm_busv := Vector2(-1.0, -1.0)


func _wm_init() -> void:
	if not OS.has_feature("web") or not FileAccess.file_exists("res://audio/music/web_music.json"):
		return
	if str(JavaScriptBridge.eval("typeof window.__syMus", true)) != "object":
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music/web_music.json"))
	if not d is Dictionary or d.is_empty():
		return
	_wm = d
	JavaScriptBridge.eval("window.__syMusOn=1", true)
	_wm_ph = AudioStreamWAV.new()
	_wm_ph.format = AudioStreamWAV.FORMAT_8_BITS
	_wm_ph.mix_rate = 8000
	_wm_ph.stereo = false
	var z := PackedByteArray()
	z.resize(800)
	_wm_ph.data = z
	_wm_ph.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wm_ph.loop_begin = 0
	_wm_ph.loop_end = 800


func _wm_stream(fname: String) -> AudioStream:
	return _wm_ph if _wm.has(fname) else null


func _wm_reg(pl: AudioStreamPlayer, tname: String, fname: String) -> void:
	if _wm.has(fname):
		_wm_pl[pl.get_instance_id()] = {"pl": pl, "track": tname, "name": fname, "on": false, "g": -1.0}


func _wm_len(pl: AudioStreamPlayer) -> float:
	var w: Dictionary = _wm_pl.get(pl.get_instance_id(), {})
	return float(_wm.get(str(w.get("name", "")), {}).get("len", 0.0))


func _wm_url(fname: String) -> String:
	return str(_wm.get(fname, {}).get("url", ""))


func _wm_preload(tname: String) -> void:
	if _wm.is_empty():
		return
	var urls: Array = []
	for k in _wm_pl:
		var w: Dictionary = _wm_pl[k]
		if w.track == tname and is_instance_valid(w.pl):
			urls.append(_wm_url(w.name))
	if not urls.is_empty():
		JavaScriptBridge.eval("window.__syMus.preload(%s)" % JSON.stringify(urls), true)


## 曲目放完：丢掉浏览器解码缓冲；返回这首是不是出包的配乐（是就不用再走引擎样本释放）
func _wm_free(tname: String) -> bool:
	if _wm.is_empty():
		return false
	var urls: Array = []
	for k in _wm_pl:
		var w: Dictionary = _wm_pl[k]
		if w.track == tname:
			urls.append(_wm_url(w.name))
	if urls.is_empty():
		return false
	JavaScriptBridge.eval("window.__syMus.free(%s)" % JSON.stringify(urls), true)
	return true


var _wm_ll := -1
func _wm_lazy_layer() -> bool:
	if _wm_ll < 0:
		var cfg = get_node_or_null("/root/Cfg")
		_wm_ll = 1 if cfg != null and cfg.web_lean("mobile_music_lazy_layer", "desk_music_lazy_layer") else 0   # 11-17 电脑网页也按需（docs/355）
	return _wm_ll == 1


func _wm_sync() -> void:
	if _wm.is_empty():
		return
	var plays: Array = []
	var stops: Array = []
	var gains: Array = []
	var dead: Array = []
	var now := _now()
	for k in _wm_pl:
		var w: Dictionary = _wm_pl[k]
		var pl = w.pl
		if not is_instance_valid(pl):
			dead.append(k)
			if w.on:
				stops.append(k)
			continue
		var g: float = db_to_linear(pl.volume_db) if pl.volume_db > -79.0 else 0.0
		# 手机网页：静音的分层（最终 Boss 二阶段加强层 p2、战斗加层）听得见了才解码开播（按墙钟对齐），原来跟着本层一起解码，
		# 最终 Boss 登场时 p1 + p2 两首同驻（配乐一栏 18 → 37 MB，11-09 真机 10:02 被杀页，docs/319 §22）。--bal=web/mobile_music_lazy_layer=0 退回
		if pl.playing and not w.on and g <= 0.001 and _wm_lazy_layer():
			continue
		if pl.playing and not w.on:
			var ln: float = float(_wm.get(w.name, {}).get("len", 0.0))
			var pos: float = now - float(track_t0.get(w.track, now))
			var ls: float = SHOP_LOOP if w.track == "shop" else 0.0
			if ln > 0.0 and pos >= ln:
				pos = ls + fposmod(pos - ls, maxf(ln - ls, 0.1))
			# 末项：AAC 编码器前置的预滚秒数（web_music.py 记）。浏览器解码没去掉预滚时 JS 按它平移循环点，否则每圈有约 32 ms 空档 + 跳接
			plays.append([k, _wm_url(w.name), maxf(pos, 0.0), ls, ln, g, float(_wm.get(w.name, {}).get("pre", 0.0))])
			w.on = true
			w.g = g
		elif not pl.playing and w.on:
			stops.append(k)
			w.on = false
		elif w.on and absf(g - float(w.g)) > 0.0005:
			gains.append([k, g])
			w.g = g
	for k in dead:
		_wm_pl.erase(k)
	if not stops.is_empty():
		JavaScriptBridge.eval("window.__syMus.stop(%s)" % JSON.stringify(stops), true)
	if not plays.is_empty():
		JavaScriptBridge.eval("window.__syMus.play(%s)" % JSON.stringify(plays), true)
	if not gains.is_empty():
		JavaScriptBridge.eval("window.__syMus.gain(%s)" % JSON.stringify(gains), true)
	var mi := AudioServer.get_bus_index("Music")
	var ma := AudioServer.get_bus_index("Master")
	var bv := 0.0
	if not AudioServer.is_bus_mute(mi) and not AudioServer.is_bus_mute(ma):
		bv = db_to_linear(AudioServer.get_bus_volume_db(mi)) * db_to_linear(AudioServer.get_bus_volume_db(ma))
	var hz: float = music_lp.cutoff_hz if music_lp != null else 20000.0
	if absf(bv - _wm_busv.x) > 0.0005 or absf(hz - _wm_busv.y) > 1.0:
		_wm_busv = Vector2(bv, hz)
		JavaScriptBridge.eval("window.__syMus.bus(%f,%f)" % [bv, hz], true)

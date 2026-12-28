extends RefCounted
## Boss 每招对应的原作动作：取帧（docs/448 §9.3；用户 12-23：可汗冲锋要有起手 / 指挥动作，所有 Boss 的招式都要注意这种细节）。
## 招式脚本用 pose(e, rel, act, x) 点名动作（纯画面字段：e.pose_q，旋钮关着时是萨米的 e.sfx_pose），这里按 act 找帧条 <tex>_<act>，或 <tex>_<act>_begin / _loop / _end 三段接起来，
## 让出手帧正好落在 rel。帧条由 tools/spine_px_pose.py 从原作骨骼取样，登记在主题 enemy_redraw.json：
##   sample_times 每帧起始秒、event_frames 出手帧（没有 = 整条放完那一刻出手）、duration 总长
##   wait [i, j]：预警比动作长，多出来的时间停在第 i–j 帧循环（举着刀等）；三段式就是 _loop
##   hold [i, j]：出手后要多撑一会儿，停在第 i–j 帧循环（刀指着前方）
## 可选键 x：hold = 在 hold 段停几秒、fx = 脸朝哪边（±1）、again = 上一拍的出手时刻（同一个动作还举着，接着打下一拍，不从头举）
##
## 出招动作跟着预警走（旋钮 render/boss_pose_sync，docs/452 §3；用户 12-23「这种细节也得注意，在所有的boss设计里面」）：
## 原来按「姿态剩几成」平分四格，出手格总比真打出来早（预警的一半 − 0.15 秒），结算后又从头播一遍；有的招根本没有动作。开着时：
##   · 出手格落在预警结算那一刻；预警比起手长就举起来停着等，短就整段压快；打完接着放收势，不重播
##   · 一招打几下就动几下；两下挨得太近（< CHAIN 秒）停在打出去的姿势里，不来回抖；普通弹开火前也有起手
##   · 不动身体的预警：无伤又没招名的预告、写了 pose = false 的背景招；萨米缺省只认锁身体或有招名的（sami_boss._warn）
const A = preload("res://scripts/art.gd")
const Bal = preload("res://scripts/core/balance.gd")

## 哪一招用哪条动作：键 = 预警的 skin 或 act（"" = 缺省，不写 = 攻击条），值 = 帧条后缀，或 [后缀, 出手格, 等待格]
const STRIP := {
	"e_path": {"slam": "skill", "spin_ring": "skill"},
	"e_saint": {"bite": "melee", "smash": "melee", "pattern_ring": "spin"},
	"e_saint_dark": {"bite": "melee", "lob": "lob"},
	# 照原作改（docs/448 §21）：右手手炮、左手细剑、腰间提灯。fire 平端开炮、lob 举高曲射、slash 抡剑、lunge 踏步突刺、command 举剑号令火铳队、recoil 朝脚下开一炮借力后退
	"e_udga": {"": "fire", "bite": "slash", "smash": "lunge", "lob": "lob", "saint_volley": "command"},
	"e_udgb": {"": "fire", "bite": "slash", "smash": "lunge", "lob": "lob", "saint_volley": "command"},
	# 照原作改（docs/448 §23）：charge 低头往前拱、slam 前肢举高拍地、roar 仰头张开（弹从头上、背上分出去）；铺路、吐种子由 path.gd 点名
	"e_syboy": {"": "roar", "dash": "charge", "slam": "slam", "spin_ring": "slam"},
	# 照原作改（docs/448 §24）：主教 cast 举杖挥下、stir 杖往下搅；螳螂虾 slash 前肢扫 / 弹、slam 举爪蹦起来砸、burst 蜷着猛地张开
	"e_syevil": {"": "cast", "pattern_ring": "stir"},
	"e_symon": {"": "slash", "leap": "slam", "erupt": "burst", "pattern_ring": "slam"},
	"e_symonb": {"": "slash", "leap": "slam", "erupt": "burst", "pattern_ring": "burst"},
	"e_paranoia": {"": "gaze"},
	"e_paranoia_phase2": {"": "howl"},
	"e_ishar_t": {"song_ring": "sing"},
	# 照原作改（docs/448 §18）：人形抱着杖唱，变身后白鳞金棘。落点三招共用 ishar_strike，各自用 strip 点名
	"e_skad": {"": "heal"},
	"e_skad_t": {"": "voice", "ishar_strike": "slam", "bite": "slam", "sweep": "slam", "ishar_dash": "rush", "dash": "rush", "choir": "rear", "tentacle": "rear"},
	"e_izumik": {"final_attack": "share", "tentacle": "attack", "sweep": "share", "share_all": "share"},
	# 照原作改（docs/448 §20）：flare 伞盖张开、share 压低再往前送、slam 整个往上一挺砸下来、plant 触须扎进地里。弹幕招由 izumik.gd 的 POSE 点名
	"e_izu": {"": "flare", "sweep": "share", "share_all": "share", "izu_wave": "slam", "tentacle": "plant", "current": "plant", "tide": "slam", "pattern_rain": "slam"},
	"e_knight": {"ice": "plant", "ice_field": "plant", "ice_lance": "plant", "ice_wall": "plant", "frost_track": "plant", "knight_seed": "plant",
		"ice_wave": "spin", "crescent": ["spin", 3, 1], "ice_thrust": "thrust", "ice_javelin": "thrust", "thrust": "thrust",
		"dash": "charge", "knight_drive": "charge", "knight_lap": "charge", "step": "charge", "leap": "charge"},
	# 照原作改（docs/448 §17）：一形态徒步，重生后骑着罗辛南特。knight_seed 由脚本点名（throw / chop）
	"e_donq": {"": "thrust", "dash": "thrust", "frost_track": "chop", "shot": "throw", "ice_field": "chop", "crescent": "chop", "ice_wave": "chop", "step": "hop", "spear": "thrust"},
	"e_donq_ride": {"": "dash", "dash": "dash", "knight_drive": "dash", "knight_lap": "dash", "frost_track": "stomp", "ice_field": "stomp", "ice_lance": "stomp", "ice_wall": "stomp",
		"crescent": "stomp", "ice_wave": "spin", "ice_thrust": "thrust", "ice_javelin": "throw", "shoot": "thrust", "step": "leap", "spear": "thrust"},
}
## 看帧条定的 [出手格, 等待格]；没列的：出手格 = 登记的 event_frames / release_frame（原作 OnAttack），等待格 = 出手前一格
const CUT := {
	"e_path_attack": [4, 2], "e_path_skill": [4, 2],   # 原作出手时刻爪子 / 头还在半空，第 4 格才拍到地
	"e_saint_melee": [4, 2], "e_saint_dark_melee": [4, 2], "e_saint_dark_lob": [2, 1], "e_saint_spin": [2, 1],
	"e_archon_attack": [3, 1], "e_immortal_attack": [3, 1],   # 第 2 格镰刀还举着，第 3 格落下
	"e_ishar_attack": [3, 1], "e_ishar_t_sing": [2, 1], "e_knight_plant": [2, 1],   # 插枪第 2 格枪尖就触地
	"e_sami_lead_attack": [6, 4],
	"e_sami_vine_attack": [3, 2], "e_sami_vine2_attack": [3, 2],   # 藤臂伸得最长是第 3 格
}
const CHAIN := 0.35   # 两下间隔比这短：中间不再举
const KEEP := 0.3     # 打出去至少留这么久才举下一下（间隔不到 0.6 秒时留一半）
const PRE := 0.45     # 普通弹开火前多久举起来
const STEP := 0.45    # 打完这么久以后，一迈步就换回走路，不拖着收势平移（飘着的不管）
const FLOAT := ["izumik", "paranoia", "will", "cresson"]
const WALK := [0.25, 0.2]   # 骑士边走边甩的冰屑：出手前举多久、出手后多久接着走（同原来 world.knight_animation 的口径，不拖着走）
## 预警长的时候不定在一格上：本来就在飘 / 蠕动 / 披风在动的，等的时候在举起来的两格之间慢慢来回（人形的就举着等）
const SWAY := ["e_izumik", "e_paranoia", "e_sami_will", "e_sami_cresson", "e_sami_vine", "e_sami_blade", "e_sami_wanderer"]

static var _lines := {}   # <tex>_<act> → 时间表；{} = 没有这段动作


static func on() -> bool:
	return Bal.v("render/boss_pose_sync", 0.0) > 0.0


## 伊莎玛拉照原作的身体（boss/ishar_canon，docs/448 §18）：预警、声、水、护盾、连线都由 themes/deep_sea/mech/ishar_canon.gd 画
static func skad(e) -> bool:
	return e is Dictionary and str(e.get("tex", "")).begins_with("e_skad")


## 偏执泡影照原作的画面（boss/paranoia_canon，docs/448 §19）：预警、光、水、骨笼、影子都由 themes/deep_sea/mech/paranoia_canon.gd 画
static func parac(e) -> bool:
	return e is Dictionary and str(e.get("type", "")) == "paranoia" and Bal.v("boss/paranoia_canon", 1.0) > 0.0


## 她身上一直保持的姿势（只读状态，不碰玩法）：被撞下来躺着再弹起来、落进二阶段、光环被撞散塌一下、力竭和破绽里垂着、茧里蜷着。{} = 照旧
static func para_hold(e: Dictionary, t: float) -> Dictionary:
	if not parac(e) or e.get("dead", false):
		return {}
	var p2: bool = int(e.phase) == 2
	var nm: String = "e_paranoia_phase2_death" if p2 else "e_paranoia_death"
	var f := -1
	var brk: float = float(e.get("break_t", 0.0))
	var tire: float = float(e.get("pc_tire_at", 0.0)) - t
	if brk <= 0.0:
		e.erase("pb0")
	elif not e.has("pb0"):
		e["pb0"] = t
	if float(e.get("cocoon_t", 0.0)) > 0.0:
		f = 3 + mini(4, int((float(e.count_max) - float(e.cocoon_t)) / 0.15))
	elif str(e.get("vis_act", "")) != "":
		return {}
	elif t < float(e.get("pc_fall", -9.0)) + 1.3:
		var u: float = t - float(e.pc_fall)
		if u < 0.85:
			nm = "e_paranoia_death"
			f = int(u / 0.11)
		else:
			f = 7 - int((u - 0.85) / 0.065)
	elif not p2 and float(e.get("drop_until", 0.0)) > t:
		var left: float = float(e.drop_until) - t
		if left < 0.8:   # 从地上弹起来，回到悬着
			return {"name": "e_paranoia_revive", "frames": 8, "frame": clampi(2 + int((0.8 - left) / 0.134), 2, 7)}
		f = int((Bal.v("boss/paranoia_drop_t", 5.0) - left) / 0.1)
	elif brk > 0.0:
		var low: int = 5 if p2 else 2
		f = mini(low, 2 + int((t - float(e.pb0)) / 0.12))
		if f == low and int(t * 1.3) % 2 == 0:
			f -= 1   # 垂着的时候还在喘
		f = mini(f, int(brk / 0.4 * float(low)))
	elif tire > 0.0:
		f = int(clampf(1.0 - tire / 0.6, 0.0, 1.0) * 2.9)
	elif p2 and float(e.get("aura_off_until", 0.0)) > t:
		var u: float = t - (float(e.aura_off_until) - float(e.get("aura_off_max", 5.0)))
		if u < 1.0:   # 往下一塌，再撑起来
			f = mini(4, int(u / 0.1)) if u < 0.65 else 4 - int((u - 0.65) / 0.08)
	return {} if f < 0 else {"name": nm, "frames": 8, "frame": clampi(f, 0, 7)}


## 伊祖米克照原作的身体（boss/izumik_canon，docs/448 §20）：触须、枝根、海水、星都由 themes/deep_sea/mech/izumik_canon.gd 画
static func izuc(e) -> bool:
	return e is Dictionary and str(e.get("tex", "")) == "e_izu"


## 她身上一直保持的姿势（只读状态）：学习期扎着根一口一口地吸（放小分享时先放完那一下），学完了拔起来；破绽和眩晕里伞垂着。{} = 照旧
static func izu_hold(e: Dictionary, t: float) -> Dictionary:
	if not izuc(e) or e.get("dead", false):
		return {}
	var b0: float = float(e.get("izu_up", -9.0))   # 学完那一刻
	if int(e.phase) == 1:
		if not e.has("learn_t") or t < float(e.get("izu_small", -9.0)):
			return {}
		var el: float = float(e.get("count_max", 20.0)) - float(e.learn_t)
		if el < 0.36:
			return {"name": "e_izu_drink_begin", "frames": 4, "frame": clampi(int(el / 0.09), 0, 3)}
		return {"name": "e_izu_drink_loop", "frames": 9, "frame": int(t * 5.0) % 9}
	if t < b0 + 0.36:
		return {"name": "e_izu_drink_end", "frames": 4, "frame": clampi(int((t - b0) / 0.09), 0, 3)}
	var daze: float = maxf(float(e.get("break_t", 0.0)), float(e.get("stun", 0.0)))
	if daze <= 0.0:
		e.erase("pb0")
		return {}
	if not e.has("pb0"):
		e["pb0"] = t
	var u: float = t - float(e.pb0)
	var f: int = int(u / 0.11)
	if f >= 2:
		f = 2 + [0, 1, 2, 3, 2, 1][int((u - 0.22) * 3.4) % 6]   # 垂着的时候还在喘
	if daze < 0.24:
		f = maxi(f if f < 2 else 6, 6 if daze > 0.12 else 7)
	return {"name": "e_izu_droop", "frames": 8, "frame": clampi(f, 0, 7)}


## 这只 Boss 走不走：全局旋钮；「萨米的意志」、克雷松、木裂、藤蔓两只、雪祀两只、利刃两只每招都点名动作，一直走（docs/448 §11–§16）
## 圣徒两位照原作改（docs/448 §21，旋钮 boss/saint_canon；关了 saint.gd 换回旧身体）
static func saintc(e) -> bool:
	return e is Dictionary and str(e.get("tex", "")).begins_with("e_udg")


## 圣徒：打断后跪倒撑着剑、装填（一发一发往里塞，跟读条对齐）、过卡点竖剑行礼。招式照打，这里只管没在出招的时候
static func saint_hold(e: Dictionary, t: float) -> Dictionary:
	if not saintc(e) or e.get("dead", false):
		return {}
	var tb: String = str(e.tex)
	if float(e.get("channel", 0.0)) > 0.0:
		var el: float = float(e.count_max) - float(e.channel)
		if float(e.channel) < 0.4:
			return {"name": tb + "_reload_end", "frames": 5, "frame": clampi(int((0.4 - float(e.channel)) / 0.08), 0, 4)}
		if el < 0.32:
			return {"name": tb + "_reload_begin", "frames": 4, "frame": clampi(int(el / 0.08), 0, 3)}
		var n: int = maxi(1, int(e.get("rl_n", 1)))   # 装几发就塞几下
		var u: float = fposmod((el - 0.32) / maxf(0.1, float(e.count_max) - 0.72) * float(n), 1.0)
		return {"name": tb + "_reload_loop", "frames": 8, "frame": clampi(int(u * 8.0), 0, 7)}
	if e.get("gate_hold", false):
		if not e.has("sl0"):
			e["sl0"] = t
		var u: float = t - float(e.sl0)
		return {"name": tb + "_salute", "frames": 10, "frame": int(u / 0.09) if u < 0.45 else 5 + int(t * 2.4) % 2}
	if e.has("sl0"):
		if not e.has("sl1"):
			e["sl1"] = t
		var u: float = t - float(e.sl1)
		if u < 0.3:
			return {"name": tb + "_salute", "frames": 10, "frame": 7 + int(u / 0.1)}
		e.erase("sl0")
		e.erase("sl1")
	return {}


static func saint_daze(e: Dictionary, t: float) -> Dictionary:
	if not saintc(e) or e.get("dead", false):
		return {}
	var daze: float = maxf(float(e.get("break_t", 0.0)), float(e.get("stun", 0.0)))
	if daze <= 0.0:
		e.erase("pb0")
		return {}
	if not e.has("pb0"):
		e["pb0"] = t
	var u: float = t - float(e.pb0)
	var f: int = mini(2, int(u / 0.09))
	if f == 2:
		f = 2 + [0, 1, 2, 3, 2, 1][int((u - 0.18) * 3.0) % 6]   # 撑着剑喘
	if daze < 0.24:
		f = maxi(f if f < 2 else 6, 6 if daze > 0.12 else 7)
	return {"name": str(e.tex) + "_daze", "frames": 8, "frame": clampi(f, 0, 7)}


## 塑路者照原作改（docs/448 §23，旋钮 boss/path_canon；关了 path.gd 换回旧身体）
static func pathc(e) -> bool:
	return e is Dictionary and str(e.get("tex", "")) == "e_syboy"


## 塑路者：所有的路都断了 = 扑倒在地上爬不起来；别的破绽、眩晕 = 头垂着；过卡点 = 仰着头张开。招式照打，这里只管没在出招的时候
static func path_hold(e: Dictionary, t: float) -> Dictionary:
	if not pathc(e) or e.get("dead", false):
		return {}
	var daze: float = maxf(float(e.get("break_t", 0.0)), float(e.get("stun", 0.0)))
	if daze > 0.0:
		var lost: bool = e.get("lost", false)
		if not e.has("pb0"):
			e["pb0"] = t
		var u: float = t - float(e.pb0)
		var n: int = 10 if lost else 8
		var a: int = 3 if lost else 2   # 撑着的那几格
		var f: int = mini(a, int(u / 0.08))
		if f == a:
			f = a + [0, 1, 2, 3, 2, 1][int((u - 0.08 * float(a)) * 3.0) % 6]
		var back: float = 0.09 * float(n - a - 4)
		if daze < back:
			f = clampi(n - 1 - int(daze / 0.09), a + 3, n - 1)
		return {"name": "e_syboy_lost" if lost else "e_syboy_droop", "frames": n, "frame": clampi(f, 0, n - 1)}
	e.erase("pb0")
	if e.get("gate_hold", false):
		if not e.has("sl0"):
			e["sl0"] = t
		var u: float = t - float(e.sl0)
		return {"name": "e_syboy_roar", "frames": 10, "frame": int(u / 0.075) if u < 0.45 else 6 + int(t * 5.0) % 2}
	if e.has("sl0"):
		if not e.has("sl1"):
			e["sl1"] = t
		var u: float = t - float(e.sl1)
		if u < 0.18:
			return {"name": "e_syboy_roar", "frames": 10, "frame": 8 + int(u / 0.09)}
		e.erase("sl0")
		e.erase("sl1")
	return {}


## 接潮三只照原作改（docs/448 §24，旋钮 boss/tide_canon；关了各自脚本换回旧身体）：e_syevil 主教、e_symon 蔑死体、e_symonb 斥亡体
static func tidec(e) -> bool:
	return e is Dictionary and (str(e.get("tex", "")).begins_with("e_syevil") or str(e.get("tex", "")).begins_with("e_symon"))


## 接潮三只：连段打完、挨晕 = 垂着喘；过卡点 = 杖举着 / 爪子张着。招式照打，这里只管没在出招的时候
static func tide_hold(e: Dictionary, t: float) -> Dictionary:
	if not tidec(e) or e.get("dead", false) or e.get("coma", false):
		return {}
	var tb: String = str(e.tex)
	var daze: float = maxf(float(e.get("break_t", 0.0)), float(e.get("stun", 0.0)))
	if daze > 0.0:
		if not e.has("pb0"):
			e["pb0"] = t
		var u: float = t - float(e.pb0)
		var f: int = mini(2, int(u / 0.1))
		if f == 2:
			f = 2 + [0, 1, 2, 3, 2, 1][int((u - 0.2) * 3.2) % 6]
		if daze < 0.24:
			f = maxi(f if f < 2 else 6, 6 if daze > 0.12 else 7)
		return {"name": tb + "_droop", "frames": 8, "frame": clampi(f, 0, 7)}
	e.erase("pb0")
	var strip: String = tb + ("_cast" if tb == "e_syevil" else "_burst")
	var n: int = 11 if tb == "e_syevil" else 9
	if e.get("gate_hold", false):
		if not e.has("sl0"):
			e["sl0"] = t
		var u: float = t - float(e.sl0)
		return {"name": strip, "frames": n, "frame": int(u / 0.09) if u < 0.27 else 3 + int(t * 5.0) % 2}
	if e.has("sl0"):
		if not e.has("sl1"):
			e["sl1"] = t
		var u: float = t - float(e.sl1)
		if u < 0.27:
			return {"name": strip, "frames": n, "frame": n - 3 + int(u / 0.09)}
		e.erase("sl0")
		e.erase("sl1")
	return {}


static func on_e(e: Dictionary) -> bool:
	return on() or saintc(e) or pathc(e) or tidec(e) or str(e.get("tex", "")).begins_with("e_donq") or str(e.get("tex", "")).begins_with("e_skad") or parac(e) or izuc(e) or str(e.get("type", "")) in ["will", "cresson", "lead", "vine", "vine2", "shaman", "shaman2", "blade", "wanderer"]


## 时间表：f = [[帧条名, 帧数, 帧号, 起始秒], …]，at = 出手秒，keep = 出手帧占几秒，dur = 总长，w / h = wait / hold 段 [起, 止]（秒）；
## 没标 act 的帧条（攻击条和旧的专用条）没登记 wait / hold：等待格、出手格按 CUT 补，one = 等待只有一格，lead = 跳过开头站着不动的第 0 格
static func line(base: String, ev := -1, wt := -1) -> Dictionary:
	var key: String = base if ev < 0 else "%s|%d|%d" % [base, ev, wt]
	if _lines.has(key):
		return _lines[key]
	var o := {"f": [], "at": -1.0, "keep": 0.1, "dur": 0.0, "w": Vector2.ZERO, "h": Vector2.ZERO, "one": false, "lead": 0.0}
	for part in ([base] if not A.enemy_redraw(base).is_empty() else [base + "_begin", base + "_loop", base + "_end"]):
		var rd: Dictionary = A.enemy_redraw(part)
		if rd.is_empty():
			continue
		var t0: float = o.dur
		var ts: Array = rd.sample_times + [rd.duration]
		for i in int(rd.frames):
			o.f.append([part, int(rd.frames), i, t0 + float(ts[i])])
		if str(part).ends_with("_loop"):
			o.w = Vector2(t0, t0 + float(rd.duration))
		for q in [["wait", "w"], ["hold", "h"]]:
			if rd.has(q[0]):
				o[q[1]] = Vector2(t0 + float(ts[int(rd[q[0]][0])]), t0 + float(ts[int(rd[q[0]][1]) + 1]))
		var evs: Array = rd.get("event_frames", [])
		if not evs.is_empty():
			o.at = t0 + float(ts[int(evs[0])])
			o.keep = float(ts[int(evs[0]) + 1]) - float(ts[int(evs[0])])
		o.dur = t0 + float(rd.duration)
		if not rd.get("act", false):
			var n: int = int(rd.frames)
			var c: Array = [ev, wt] if ev >= 0 else CUT.get(part, [])
			if c.is_empty():
				var f0: int = int(evs[0]) if not evs.is_empty() else (int(rd.release_frame) if rd.get("release_frame") != null else n / 2)
				c = [f0, f0 - 1]
			var hit: int = clampi(int(c[0]), 0, n - 1)
			var hold: int = clampi(int(c[1]), 0, hit)
			if n <= 6 and float(ts[n - 1]) >= float(rd.duration) - 0.01:   # 旧的 4–6 格条：最后一格登记在总长上，会一闪就没，补 0.2 秒
				ts[n] = float(ts[n - 1]) + 0.2
				o.dur = ts[n]
			o.at = float(ts[hit])
			o.keep = float(ts[hit + 1]) - float(ts[hit])
			o["sway"] = hold > 0 and SWAY.any(func(q): return base.begins_with(q))
			o.w = Vector2(ts[hold - 1 if o.sway else hold], ts[hold + 1])
			o.h = Vector2(ts[hit], ts[hit + 1])
			o.one = true
			o.lead = float(ts[1]) if hold >= 1 else 0.0
	if float(o.at) < 0.0:
		o.at = o.dur
	_lines[key] = {} if o.f.is_empty() else o
	return _lines[key]


## 现在画哪一帧：{name, frames, frame[, flip]}；放完了返回 {}
static func pick(l: Dictionary, sp: Dictionary, now: float) -> Dictionary:
	var rel: float = float(sp.rel)
	var at: float
	if now < rel:
		var w: Vector2 = l.w
		var wl: float = w.y - w.x
		var wind: float = maxf(0.01, rel - float(sp.t0))
		var el: float = now - float(sp.t0)
		var skip: float = w.x if sp.has("again") else float(l.lead)   # 手还举着：从等的那一段接上
		el += skip
		wind += skip
		var net: float = float(l.at) - wl   # 抽掉 wait 段的动作长
		if sp.has("again") and now < float(sp.again) + float(l.keep):
			at = float(l.at)
		elif l.one and wind < float(l.at):   # 等待只有一格：压快时这一格也留着（举起来的样子不能丢）
			at = el * float(l.at) / wind
		elif wind < net:   # 预警比动作短：整段压快
			at = el * net / wind
			at += wl if at >= w.x else 0.0
		elif el < w.x:
			at = el
		elif el < w.x + wind - net:
			if l.get("sway", false):
				at = w.y - 0.001 - fmod(w.x + wind - net - el, wl)   # 倒着数：最后一定停在举得最高的那一格
			elif not l.one:
				at = minf(w.x + (fmod(el - w.x, wl) if wl > 0.0 else 0.0), maxf(w.x, w.y - 0.001))
			else:
				at = w.x
		else:
			at = el - (wind - net) + wl
	else:
		var h: Vector2 = l.h
		at = float(l.at) + now - rel
		if h.y > h.x and at >= h.x:
			var stay: float = float(sp.get("hold", h.y - h.x))
			if l.one:
				stay = maxf(stay, h.y - h.x)   # 出手格至少露够它自己那么久
			at = minf(h.x + fmod(at - h.x, h.y - h.x), h.y - 0.001) if at < h.x + stay else at - stay + h.y - h.x
		if at >= float(l.dur):
			return {}
	var k: Array = l.f[0]
	for q in l.f:
		if float(q[3]) > at + 0.0001:
			break
		k = q
	var o := {"name": k[0], "frames": k[1], "frame": k[2]}
	if sp.has("fx"):
		o["flip"] = float(sp.fx) < 0.0
	return o


## 这只 Boss 登记过的动作帧条（开场分帧预读用）
static func strips(tex: String) -> Array:
	A.enemy_redraw(tex)   # 确保表读进来
	return A._redraw.keys().filter(func(k): return str(k).begins_with(tex + "_") and A._redraw[k] is Dictionary and A._redraw[k].get("act", false))


## ---- 以下：动作跟着预警走 ----

## 当前形态的帧条前缀
static func base(e: Dictionary) -> String:
	if int(e.get("phase", 1)) == 2:
		if e.type == "paranoia":
			return "e_paranoia_phase2"
		if e.type == "ishar" and not str(e.tex).begins_with("e_skad"):
			return "e_ishar_t"
	return str(e.tex)


## 这条预警要不要身体来一下
static func drives(w: Dictionary) -> bool:
	return bool(w.pose) if w.has("pose") else (float(w.get("dmg", 0.0)) > 0.0 or str(w.get("name", "")) != "")


## 这一招用的动作的时间表（w = 预警，或 struck 记下来的那几个字段）
static func line_of(tb: String, w: Dictionary) -> Dictionary:
	var m: Dictionary = STRIP.get(tb, {})
	var v = m.get("", "attack")
	if str(w.get("strip", "")) != "":
		return line(tb + "_" + str(w.strip))   # 预警自己点名用哪条
	for k in ["thrust" if w.get("thrust", false) else "", "share_all" if w.get("share_all", false) else "", str(w.get("skin", "")), str(w.get("act", ""))]:
		if k != "" and m.has(k):
			v = m[k]
			break
	return line(tb + "_" + v[0], v[1], v[2]) if v is Array else line(tb + "_" + str(v))


## 打出来的那一刻记一笔（telegraph._resolve、普通弹、当场生效的招）：只给画面用
static func struck(e: Dictionary, now: float, w: Dictionary) -> void:
	e["struck"] = {"rel": now, "act": w.get("act", ""), "skin": w.get("skin", ""), "strip": w.get("strip", ""), "thrust": w.get("thrust", false), "share_all": w.get("share_all", false), "step": w.get("step", STEP),
		"slide": float(w.get("spd", 0.0)) / maxf(1.0, float(w.get("dash_decel", 900.0))) if str(w.get("act", "")) in ["dash", "stab"] else 0.0, "ang": float(w.get("ang", 0.0))}


## 开着、而且这只 Boss 有出招帧条（没有的照旧后仰 / 前冲）
static func on_for(e: Dictionary) -> bool:
	return e.get("boss", false) and on_e(e) and not line_of(base(e), {}).is_empty()


## 旧的「姿态」写法（t 秒里把攻击条平分四格放一遍）：跟着预警走时不写
static func old(e: Dictionary, t: float) -> void:
	if not on_for(e):
		e.pose = t
		e.pose_max = t


## 预警结算 / 当场生效的招（普通弹、治疗、召唤）：记下这一下，画面从出手格接着放收势
static func hit(e: Dictionary, now: float, w: Dictionary) -> void:
	if not drives(w):
		return
	for o in [e, w.get("b_owner")]:   # 接潮连线两具一起出手
		if o is Dictionary and o.get("boss", false) and on_e(o):
			struck(o, now, w)


## 快要打出来的普通弹（没有预警的）：照旧读现成的开火时刻。条件和真正开火那一句一样（run/enemies.gd 远程开火、knight_boss._extra_shards）——
## 人形友方、站死的阶段、读条、封印里倒数不走或者走到 0 也不打，不能一直举着手
static func _shot(g, e: Dictionary, tb: String) -> Dictionary:
	if float(e.get("wind", 0.0)) > 0.0:
		return {}
	var left := 0.0
	var pre := PRE
	if str(e.get("ai", "")) == "ranged":
		left = float(e.get("cdt", 9.0))
		if left < PRE and (float(e.get("age", 0.0)) < 2.0 or float(e.get("spd", 0.0)) <= 0.0 or float(e.get("channel", 0.0)) > 0.0 or float(e.get("seal_t", 0.0)) > g.t \
				or e.get("friendly", false) or e.get("ishar_p1", false) or e.pos.distance_to(g.ppos) >= float(e.get("range", 0.0))):
			return {}
	elif e.has("kn_walk_shard_at") and float(e.get("break_t", 0.0)) <= 0.0 and float(e.get("dash_t", 0.0)) <= 0.0:
		left = float(e.kn_walk_shard_at) - g.t
		pre = WALK[0]
	if left <= 0.0 or left >= pre:
		return {}
	return {"rel": g.t + left, "t0": g.t + left - pre, "l": line_of(tb, {"act": "shoot"}), "shot": true}


## 这一刻身体该做什么：{name, frames, frame[, flip]}；没有要做的返回 {}（照旧待机 / 走路）。
## 眩晕、破绽、阶段护盾都不取消已经亮出来的招（telegraph.update_warns 照走；docs/38「护盾期间 Boss 照常出招」）：招还打，身体就跟到打完
static func now(g, e: Dictionary) -> Dictionary:
	if e.get("dead", false) or e.get("coma", false):
		e.erase("pose_q")   # 倒下：点过名还没打出来的不补
		return {}
	var t: float = g.t
	if t < float(e.get("transform_until", -1.0)):
		return {}
	var tb: String = base(e)
	var daze: float = maxf(float(e.get("break_t", 0.0)), float(e.get("stun", 0.0)) * g.control_mult)   # 还要愣几秒
	# 下一下：已经该起手的预警里最先结算的
	var go: Array = []   # [结算时刻, 起手时刻, 时间表, 预警]
	for w in g.warns:
		if w.done or not (is_same(w.owner, e) or is_same(w.get("b_owner"), e)) or not drives(w):
			continue
		var left: float = float(w.dur) - float(w.t)
		if left < daze and str(w.act) == "final_attack":
			continue   # 公共大招打出来那一刻人还愣着就作废（final_attacks.cancelled）：不举
		var l := line_of(tb, w)
		var s: float = t - float(w.t) + float(w.get("tell_after", 0.0))
		if not w.get("lock", true) and not l.is_empty():
			s = maxf(s, t + left - float(l.at) - 0.3)   # 不锁身体的招：临出手才举，不举着走半天
		if s <= t:   # 还没轮到它：照常走路 / 装填
			go.append([t + left, s, l, w])
	var nx := {}
	for q in go:
		if nx.is_empty() or float(q[0]) < float(nx.rel):
			nx = {"rel": q[0], "t0": q[1], "l": q[2], "w": q[3]}
	for q in go:
		if is_same(q[2], nx.l):
			nx.t0 = minf(nx.t0, q[1])   # 手已经为后面那招举着：先打近的这一下，不放下重举
	if nx.is_empty():
		nx = _shot(g, e, tb)
	elif str(nx.w.act) in ["dash", "stab", "knight_drive"] or saintc(e) and str(nx.w.act) in ["shot", "bite", "smash", "pattern_fan"] and not nx.w.has("sc_sq"):   # 圣徒：枪口、剑尖朝着打的那边，队长跑到另一边也不甩头
		nx["fx"] = cos(float(nx.w.ang))
	var nrel: float = float(nx.get("rel", INF))
	# 上一下
	var cur := {}
	var la = e.get("struck")
	if la is Dictionary:
		cur = {"rel": la.rel, "t0": la.rel, "l": line_of(tb, la), "step": la.step}
		if float(la.slide) > 0.0:
			cur["hold"] = maxf(float(cur.l.keep) if not cur.l.is_empty() else 0.0, float(la.slide) - 0.15)   # 冲出去：低着头一直到快停下
			cur["fx"] = cos(float(la.ang))
		elif saintc(e) and str(la.act) in ["shot", "bite", "smash", "pattern_fan"] and str(la.strip) == "" and t - float(la.rel) < 0.5:
			cur["fx"] = cos(float(la.ang))
	# 脚本点名的动作（pose()）：和预警同一刻的听脚本的；点名还没到的那一下先等它，除非有锁身体的招先打出来
	for sp in e.get("pose_q", []):
		var c := {"rel": float(sp.rel), "t0": float(sp.t0), "l": line(tb + "_" + str(sp.act)) if sp.has("act") else line_of(tb, {})}
		if c.l.is_empty():
			c.l = line_of(tb, {})
		for k in ["hold", "fx", "again"]:
			if sp.has(k):
				c[k] = sp[k]
		if float(sp.rel) > t:
			if nx.is_empty() or float(sp.rel) < nrel + 0.1:
				nx = c
				nx["own"] = true
				nrel = float(sp.rel)
		elif cur.is_empty() or float(sp.rel) >= float(cur.rel) - 0.1:
			cur = c
	if not nx.is_empty() and (nx.l.is_empty() or nx.has("shot") and not cur.is_empty() and t < float(cur.rel) + float(cur.get("hold", 0.0))):
		nx = {}   # 手还伸着（弹幕没放完）：普通弹不另外起手
	if cur.is_empty() or cur.l.is_empty() or t - float(cur.rel) > 6.0:
		return {} if nx.is_empty() else pick(nx.l, nx, t)
	var gap: float = INF if nx.is_empty() else float(nx.rel) - float(cur.rel)
	if gap < 0.1 and nx.has("own"):
		return pick(nx.l, nx, t)   # 点名的和刚结算的是同一下：等点名的那一格
	var keep: float = INF if gap == INF or gap < CHAIN else maxf(minf(KEEP, gap * 0.5), minf(float(cur.get("hold", 0.0)), gap - 0.5))
	if t > float(cur.rel) + maxf(float(cur.get("step", STEP)), float(cur.get("hold", 0.0))) and t < float(e.get("mv_until", -1.0)) and not FLOAT.has(e.type):
		e["pose_cut"] = cur.rel
	if t < float(cur.rel) + keep and float(e.get("pose_cut", -1.0)) != float(cur.rel):
		var o: Dictionary = pick(cur.l, cur, t)
		if not o.is_empty() or nx.is_empty():
			return o
	if nx.is_empty():
		return {}
	var from: float = float(cur.rel) + (keep if keep < INF else 0.0)
	if float(nx.t0) < from + 0.05 and is_same(nx.l, cur.l) and not nx.has("again"):
		nx["again"] = -1.0   # 接着打下一下：从举着的那一格起
	nx.t0 = maxf(float(nx.t0), from)
	return pick(nx.l, nx, t)


## 骑着马的精英（e_donqe）不是 Boss，出招不走上面那套：冲刺读 enemy_ai 的蓄力 / 冲刺计时，掷枪和大群领头的冲撞读预警
static func rider(g, e: Dictionary) -> Dictionary:
	var t: float = g.t
	var dash := line("e_donqe_dash")
	if float(e.get("dash_w", 0.0)) > 0.0:
		var rel: float = t + float(e.dash_w)
		return pick(dash, {"rel": rel, "t0": rel - float(e.get("dash_w0", 0.6)), "fx": e.dash_dir.x}, t)
	if float(e.get("dash_t", 0.0)) > 0.0:
		var at: float = t + float(e.dash_t) - float(e.get("dash_dur", 0.35))
		return pick(dash, {"rel": at, "t0": at, "hold": 9.0, "fx": e.dash_dir.x}, t)
	for w in g.warns:
		if not w.done and is_same(w.owner, e):
			return pick(dash if str(w.act) == "dash" else line("e_donqe_throw"), {"rel": t + float(w.dur) - float(w.t), "t0": t - float(w.t), "fx": cos(float(w.get("ang", 0.0)))}, t)
	var la = e.get("last_act")
	if la is Dictionary and t - float(la.t) < 1.2 and str(la.act) in ["dash", "shot", "charge"]:
		var shot: bool = str(la.act) == "shot"
		return pick(line("e_donqe_throw") if shot else dash, {"rel": float(la.t), "t0": float(la.t), "hold": 0.15 if shot else float(e.get("dash_dur", 0.35)), "fx": cos(float(la.ang))}, t)
	return {}


## 脚本点名的动作排队（boss_base.pose 调；一下还没打出来又点了下一下，两下都要做）：打过的只留最近一下
static func queue(e: Dictionary, sp: Dictionary, now_t: float) -> void:
	var q: Array = []
	var last = null
	for o in e.get("pose_q", []):
		if float(o.rel) <= now_t:
			if last == null or float(o.rel) >= float(last.rel):
				last = o
		elif absf(float(o.rel) - float(sp.rel)) > 0.05:
			q.append(o)
	if last != null:
		q.push_front(last)
	q.append(sp)
	e["pose_q"] = q

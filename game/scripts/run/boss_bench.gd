extends RefCounted
## Boss 单场测试台（docs/170）。只在 --balance 下生效，正常游戏不经过这里。
##   录制：--benchsnap=<路径前缀>：批跑局在每只 Boss 登场那一刻（刷出之前）写一份队伍快照 <前缀>_slot<k>.json，局照常往下跑；
##         每场 Boss 战结束（打死 / 局终）打印一行 BENCHREAL {...}（真实局里这场的结果，给测试台对照保真度）。
##   开打：--bossbench=<快照.json> [--benchboss=<id>[+<搭档>]] [--benchmaxt=秒] [--benchhp=snap]：
##         开局后按快照还原队伍，把时间拨到该 Boss 的登场时刻，由刷怪器照常刷出（场地规则、最终 Boss 场地冻结、伴随机制同正式局），
##         时间照常走；打到 Boss 全灭 / 队长倒下 / 超时，打印一行 BENCH {...} 退出。
## 快照 = 成长事件日志：每次「顶层」改动（藏品 / 入队 / 换人 / 推进成长节点 / 成长卡 / 补充卡 / 支援 / 事件给的最大生命与效果）
## 连同当时的 g.rng 状态与 g.t；还原时按顺序重放同一批函数，嵌套在里面的随机效果（藏品招募随机干员等）靠恢复 g.rng 逐个复现。
## 录制只读不写、不抽随机数：同 seed 结果不变。
const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")   # 12-22 docs/448 D1：祭鼓拍长读 boss/<种类>_dens

var g
var rec_prefix := ""
var armed := false        # 开局设置完成后才开始记（开局编队 / 认知塑造由测试台自己的开局按同一组参数重做）
var depth := 0
var events: Array = []
var on := false           # 测试台局
var snap: Dictionary = {}
var stage := 0            # 0 等开局 / 1 已还原、等刷出 / 2 Boss 在场 / 3 已结束
var group_override: Array = []
var maxt := 180.0
var hp_mode := "full"
var fights: Array = []    # 进行中的 Boss 战 {slot, group, t0, n0, targets, ...}
var fp_diff: Array = []
var fp_tmp: Dictionary = {}   # 12-22 三次复核：快照里的临时修正还原后的去向（_tmp_diff）
var totem_lost: Array = []    # 没还原的密文板时机（_restore_totem）
var totem_fresh: Array = []   # 还原那一刻这一局自己开局宣告的时机（id 状态 时机类型 名字）：新旧快照都撤掉（_restore_totem）
var taken := 0.0          # 队长累计承伤（combat.lose_hp）
var live := false         # 录制或测试台开着（热路径钩子只读这个）
static var cur = null     # 开着的那一个（录制钩子走静态函数：编队 / 干员 / 藏品脚本里的 g 可能是测试替身）


func _init(game) -> void:
	g = game
	for a in _dev_args():
		if a.begins_with("--benchsnap="):
			rec_prefix = a.substr(12)
		elif a.begins_with("--bossbench="):
			var f := FileAccess.open(a.substr(12), FileAccess.READ)
			if f != null:
				var v = JSON.parse_string(f.get_as_text())
				if v is Dictionary:
					snap = v
					on = true
		elif a.begins_with("--benchboss="):
			group_override = Array(a.substr(12).split("+"))
		elif a.begins_with("--benchmaxt="):
			maxt = float(a.substr(12))
		elif a.begins_with("--benchhp="):
			hp_mode = a.substr(10)
	live = active()
	if live:
		cur = self


func active() -> bool:
	return rec_prefix != "" or on


static func rb(kind: String, args: Array) -> void:
	if cur != null:
		cur.begin(kind, args)


static func re() -> void:
	if cur != null:
		cur.end()


## ---- 录制钩子：被包住的函数在入口调 begin、出口调 end；只记最外层（depth 0）
func begin(kind: String, args: Array) -> void:
	if armed and depth == 0 and rec_prefix != "":
		events.append([kind, args, str(g.rng.state), g.t])
	depth += 1


func end() -> void:
	depth -= 1


## 每个模拟步调一次（autotest.step，只在 --balance）
func step() -> void:
	if not live:
		return
	if not armed and g.state == g.S.PLAY:
		armed = true
	if on and stage == 0 and g.state == g.S.PLAY and g.at_frames >= 2:
		_restore()
		stage = 1
	_tick_fights()


## 持续伤害来源（每帧扣一点）：苗圃、花墓、活性源石、藤痕、寒冷（12-22 docs/448 D2：不算受击次数和单发分布）
const DOT_SRC := ["nursery", "cresson_tomb", "vine_ori", "vine_trail", "cold"]


## 队长掉血（combat.lose_hp 实际扣的量）
func on_lose(amount: float, boss := false, src := "") -> void:
	taken += amount
	var dot: bool = src in DOT_SRC   # 12-22 docs/448 D2：持续伤害按 lose_hp 的 src 记（原来读 g.dmg_src，记到上一下受击的来源上：苗圃按帧切的小跳混进 boss_cresson）
	var ds: String = src if dot else str(g.dmg_src)
	for f in fights:
		if not f.done:
			f.taken += amount
			var sk: String = ds + ("/" + str(g.trial.move) if g.trial.move != "" and not dot else "")
			if ds == "bullet":
				sk = "bullet_" + str(g.telemetry.hit_type)   # 敌弹按发射者分开记（11-26：原来 Boss 弹和普通怪弹都记成 bullet）
			var lay: String = str(g.get_meta("bench_lay")) if g.has_meta("bench_lay") else ""   # 12-22 docs/448 D2：萨米弹的来源层（shot_pool 命中时设）
			var sk_b: String = sk + ("/" + lay if lay != "" else "") + ("@" + str(snappedf(float(g.get_meta("bench_pct")), 0.001)) if g.has_meta("bench_pct") else "")   # 12-19 单发分布按招式 pct 分开（12-22 D2：预警 / 弹也带 pct）
			f.src[sk] = float(f.src.get(sk, 0.0)) + amount / maxf(1.0, float(f.maxhp0))   # 承伤来源（占登场时最大生命）
			if ds.begins_with("boss_") or ds == "bullet" or (dot and boss):
				var ar: Array = _act_row(f)
				ar[1] += amount / maxf(1.0, float(f.maxhp0))
				ar[2] += int(not dot)
				f["taken_boss"] = float(f.get("taken_boss", 0.0)) + amount   # Boss 来源（招式 + 敌弹；12-22 D2 加 Boss 的持续伤害：苗圃 / 花墓 / 源石 / 藤痕）
			if dot:
				continue   # 12-22 docs/448 D2：持续伤害按帧切的小跳不算受击：不进 hits / hn / hit_max / hbin（只记 src）
			f["hits"] = int(f.get("hits", 0)) + 1   # 12-02 受击次数（每次实际扣血算一次；按来源另记 hn）
			if not f.has("hn"):
				f["hn"] = {}
			f.hn[sk] = int(f.hn.get(sk, 0)) + 1
			if not f.has("hit_max"):
				f["hit_max"] = {}
			f.hit_max[sk] = maxf(float(f.hit_max.get(sk, 0.0)), amount / maxf(1.0, g.max_hp))   # 单发最大（查单发上限 40%；12-02 按受击当时的最大生命算，和 combat 的 40% 钳同口径）
			if not f.has("hbin"):
				f["hbin"] = {}
			if not f.hbin.has(sk_b):
				f.hbin[sk_b] = [0, 0, 0, 0, 0, 0, 0, 0, 0]
			f.hbin[sk_b][mini(8, int(amount / maxf(1.0, g.max_hp) * 20.0 + 0.001))] += 1   # 12-19 单发分布：每 5% 一档（占当时最大生命），末档 = 40% 封顶


## 12-24 docs/448 §12.6：按 Boss 的幕分开记（只记账）：f.acts[幕] = [秒数, Boss 来源掉血（占登场时最大生命）, 受击次数, 当量逐帧和, 帧数]。
## 幕 = 过了几道血线；克雷松的回荡段记 3，倒在地上的 3 秒不记。多目标按第一只算；双王没有血线，问他自己（bench_act）：两位合计血量分幕、决胜记 3，头一位倒下的 3 秒不记
func _act_row(f: Dictionary) -> Array:
	if f.targets.is_empty() or f.targets[0].get("coma", false):
		return [0.0, 0.0, 0, 0.0, 0]
	var e: Dictionary = f.targets[0]
	var bh = g.bai.boss(str(e.type))
	var n: int = bh.bench_act(e) if bh != null and bh.has_method("bench_act") else (3 if e.get("echo", false) else int(e.get("gates_passed", 0)))
	if n < 0:
		return [0.0, 0.0, 0, 0.0, 0]
	var k := str(n)
	if not f.has("acts"):
		f["acts"] = {}
	if not f.acts.has(k):
		f.acts[k] = [0.0, 0.0, 0, 0.0, 0]
	return f.acts[k]


## 队长站在国度里的累计秒数（萨米 mech_kingdom.in_t；没有国度机制 = 0）
func _kin_t() -> float:
	var km = g.mech("kingdom") if g.has_method("mech") else null
	return float(km.in_t) if km != null else 0.0


## Boss 此刻的总受伤倍率 = 分类型抗性（物理那一项）× 脚本倍率 taken_mult × 破绽 boss/break_mult（12-22 docs/448 §4 第 18 / 19 条：主轴倍率收窄按各状态占时加权取值，只记账）
func _taken_now(e: Dictionary) -> String:
	var bh = g.bai.boss(e.type)
	var m: float = float(e.get("phys_taken", D.ENEMIES.get(e.type, {}).get("phys_taken", 1.0)))
	if bh != null:
		m *= bh.taken_mult(e)
	if float(e.get("break_t", 0.0)) > 0.0:
		m *= Bal.v("boss/break_mult", 1.4)
	return "%.2f" % m


## 打在 Boss 身上的实际伤害（combat._damage）；破绽 = e.break_t > 0 或 Boss 脚本受伤倍率 > 1（骑士撞柱 / 泡影坠地等）
func boss_hit(e: Dictionary, eff: float) -> void:
	if eff <= 0.0:
		return
	var bh = g.bai.boss(e.type)
	var brk: bool = float(e.get("break_t", 0.0)) > 0.0 or (bh != null and bh.taken_mult(e) > 1.0)
	for f in fights:
		if not f.done and f.targets.any(func(x): return is_same(x, e)):
			f.dmg += eff
			var tkk: String = _taken_now(e)
			if not f.has("tk_d"):
				f["tk_d"] = {}
			f.tk_d[tkk] = float(f.tk_d.get(tkk, 0.0)) + eff
			var mk: String = _seg(e)   # 12-18 秒伤诊断：按 Boss 当前招式段分伤害
			f.dseg[mk] = float(f.dseg.get(mk, 0.0)) + eff
			if brk:
				f.dmg_brk += eff


## 秒伤诊断用的招式段：出手后 4 秒内记到这一招，其余记「间隙」
func _seg(e: Dictionary) -> String:
	if g.t - float(e.get("move_t", -99.0)) < 4.0 and str(e.get("move_name", "")) != "":
		return str(e.move_name)
	return "间隙"


## 刷怪器决定好这一批 Boss、刷出之前调（spawner.update）；返回实际要刷的种类
func on_boss_group(slot: int, group: Array) -> Array:
	if not live:
		return group
	if on and not group_override.is_empty():
		group = group_override.duplicate()
		if slot == D.BOSS_TIMES.size():
			for k in D.ENDINGS:
				if str(D.ENDINGS[k].boss) == str(group[0]):
					g.ending = k
	if rec_prefix != "" and not on:
		_write_snap(slot, group)
	if on and stage != 1:
		return group   # 测试台只跟它自己那一场
	fights.append({"slot": slot, "group": group.duplicate(), "t0": g.t, "n0": g.bosses.size(), "targets": [], "done": false,
		"taken": 0.0, "q_ready0": _q_full(), "q_n": _q_count(), "q_casts": 0, "q_brk": 0, "dmg": 0.0, "dmg_brk": 0.0, "brk_t": 0.0, "last_t": g.t, "phases": [], "maxhp0": g.max_hp, "hp0": g.hp, "blk0": int(g.telemetry.blocks), "sha0": float(g.telemetry.shield_abs), "heal0": _heal_sum(), "shmax0": int(g.shield_max), "kin0": _kin_t(), "moves": {}, "src": {}, "dseg": {}, "tseg": {}, "dist": [0.0, 0.0, 0.0, 0.0]})
	if on:
		stage = 2
	return group


## 终结技状态（g.ult 为空 = 没开终结技）：登场那一刻是否充满、累计释放次数（ult + 连携终结技）
func _q_full() -> bool:
	return g.ult != null and g.ult.full()


func _q_count() -> int:
	return int(g.ult.stats.ult) + int(g.ult.stats.cult) if g.ult != null else 0


func _tick_fights() -> void:
	for f in fights:
		if f.done:
			continue
		if f.targets.is_empty() and g.bosses.size() > int(f.n0):
			f.targets = g.bosses.slice(int(f.n0))
			for e in f.targets:
				f.phases.append([str(e.type), int(e.get("phase", 1)), 0.0])
		var dt: float = g.t - float(f.last_t)
		f.last_t = g.t
		_beat_stat(f, g.t - dt)
		if f.targets.is_empty():
			continue
		var bh_any := false
		for e in f.targets:
			if e.dead:
				continue
			if float(e.get("move_t", -1.0)) > float(e.get("bench_mt", -1.0)):
				e["bench_mt"] = float(e.move_t)   # 招式出手计数（预警带名字的那一下，telegraph 写 move_name / move_t）
				var mk: String = str(e.type) + ":" + str(e.get("move_name", ""))
				f.moves[mk] = int(f.moves.get(mk, 0)) + 1
			var bh = g.bai.boss(e.type)
			if float(e.get("break_t", 0.0)) > 0.0 or (bh != null and bh.taken_mult(e) > 1.0):
				bh_any = true
			var ph := int(e.get("phase", 1))
			var last := -1
			for p in f.phases:
				if p[0] == str(e.type):
					last = int(p[1])
			if ph != last:
				f.phases.append([str(e.type), ph, snappedf(g.t - float(f.t0), 0.1)])
		if bh_any:
			f.brk_t += dt
		if dt > 0.0:   # 受伤倍率占时：多目标取当时最高的那只（主轴打法会去打它，同 brk_t 的读法）
			var tkb := ""
			for e in f.targets:
				if not e.dead and (tkb == "" or float(_taken_now(e)) > float(tkb)):
					tkb = _taken_now(e)
			if tkb != "":
				if not f.has("tk_t"):
					f["tk_t"] = {}
				f.tk_t[tkb] = float(f.tk_t.get(tkb, 0.0)) + dt
		# 12-18 秒伤诊断：各招式段时长、队长到最近目标 Boss 的距离分布（<150 / 150–300 / 300–500 / ≥500）
		var live_t: Array = f.targets.filter(func(x): return not x.dead)
		if not live_t.is_empty() and dt > 0.0:
			var e0: Dictionary = live_t[0]
			var mk2: String = _seg(e0)
			f.tseg[mk2] = float(f.tseg.get(mk2, 0.0)) + dt
			var dmin := 1e9
			for x in live_t:
				dmin = minf(dmin, (x.pos as Vector2).distance_to(g.ppos))
			f.dist[0 if dmin < 150.0 else (1 if dmin < 300.0 else (2 if dmin < 500.0 else 3))] += dt
		# 终结技 Q（docs/435 §4、spec/boss §10 第 5 条，12-04）：这一帧新放的 Q 次数；放的那一刻这场 Boss 是否在破绽里
		var qn: int = _q_count()
		if qn > int(f.q_n):
			f.q_casts = int(f.q_casts) + qn - int(f.q_n)
			if bh_any:
				f.q_brk = int(f.q_brk) + qn - int(f.q_n)
			f.q_n = qn
		# 同屏敌弹（11-26 加：弹幕密度对照）：Boss 来源（b.boss）存活弹数，按帧取均值与峰值
		var nb := 0
		var tw := 0.0   # 12-01「威胁宽度当量」（docs/393 §15.16）：每颗 Boss 弹按拦截宽度计 r / 5（小 1、中 1.4、大 2、重 2.4），每个未结算伤害预警计 3
		for b in g.ebullets:
			if b.life > 0.0 and b.get("boss", false):
				nb += 1
				tw += float(b.get("r", 5.0)) / 5.0
		# 11-30：「Boss 弹 / 判定物」——再加上这场 Boss 未结算的伤害预警（落点圈、线、扇形；只画不判的 tell 不算）
		for w in g.warns:
			if not w.done and float(w.get("dmg", 0.0)) > 0.0 and w.owner is Dictionary and f.targets.has(w.owner):
				nb += 1
				tw += 3.0
		f.bul_sum = float(f.get("bul_sum", 0.0)) + nb
		f.bul_n = int(f.get("bul_n", 0)) + 1
		f.bul_peak = maxi(int(f.get("bul_peak", 0)), nb)
		f.thr_sum = float(f.get("thr_sum", 0.0)) + tw
		var ar: Array = _act_row(f)
		ar[0] += dt
		ar[3] += tw
		ar[4] += 1
		f.thr_peak = maxf(float(f.get("thr_peak", 0.0)), tw)
		# 空窗（11-30 协调人：水月框架「两次威胁之间没有任何危险物」的时长）：这一帧场上既没有 Boss 的预警（未结算），也没有 Boss 的弹 → 算空窗；
		# 连续空窗段结束时记一段长度（秒）。只在 Boss 可受伤时计（登场无敌 / 撤走不算）
		var ids: Array = f.targets.map(func(x): return int(x.id))
		var danger: bool = nb > 0
		if not danger:
			for w in g.warns:
				if not w.done and w.owner is Dictionary and ids.has(int(w.owner.get("id", -1))):
					danger = true
					break
		if not danger:
			for x in f.targets:
				if not (x.get("ents", []) as Array).is_empty() or x.has("swave") or not (x.get("bands", []) as Array).is_empty() or x.has("cage") or not (x.get("sweeps", []) as Array).is_empty():
					danger = true   # 脚本自己结算的场上实体（大刃片、雪浪、苗圃环、围笼、链扫）
					break
		if danger:
			if float(f.get("gap_run", 0.0)) > 0.0:
				var gl: Array = f.get("gaps", [])
				gl.append(float(f.gap_run))
				f["gaps"] = gl
			f.gap_run = 0.0
		else:
			f.gap_run = float(f.get("gap_run", 0.0)) + dt
		var fin: bool = int(f.slot) == D.BOSS_TIMES.size()
		var all_dead: bool = f.targets.all(func(x): return x.dead)
		var res := ""
		if f.targets.any(func(x): return x.get("retreated", false)):
			res = "retreat"   # 中期 Boss 拖到最终 Boss 登场被撤走
		elif (fin and g.state == g.S.WIN) or (not fin and all_dead):
			res = "win"
		elif g.state == g.S.DEAD:
			res = "dead"
		elif on and g.t - float(f.t0) > maxt:
			res = "timeout"
		elif not on and (g.state == g.S.WIN or g.t > g.bal_maxt):
			res = "end"
		if res != "":
			_finish(f, res)


## 12-03 雪祀祭鼓验收（docs/393 §16.1）：Boss 有拍网格（e.bar0）时统计
##   bt_off：带招名的伤害预警结算时刻到最近重拍（小节第 1 拍）的偏差（秒）；
##   bt_rest / bt_new：落在空拍窗口（第 4 拍起一拍长，前移 0.05）里新生成的 Boss 弹 / 全部新生成的 Boss 弹；bt_rest_q 是其中部族应和小节（生命 <33% 的奇数小节）的
func _beat_stat(f: Dictionary, t_prev: float) -> void:
	for e in f.targets:
		if e.dead or not e.has("bar0"):
			continue
		var bt: float = (1.5 if str(e.type) == "shaman2" else 1.6) / maxf(0.2, Bal.v("boss/" + str(e.type) + "_dens", 1.0))   # 12-22 docs/448 D1：同 shaman._bt（拍长 ÷ boss/<种类>_dens）
		var b0: float = float(e.bar0)
		for w in g.warns:
			if w.owner is Dictionary and is_same(w.owner, e) and not w.done and str(w.get("name", "")) != "" and not w.get("bt_seen", false) and float(w.get("dmg", 0.0)) > 0.0:
				w["bt_seen"] = true
				var x: float = (g.t - float(w.t) + float(w.dur) - b0) / (4.0 * bt)
				var ol: Array = f.get("bt_off", [])
				ol.append(snappedf(absf(x - roundf(x)) * 4.0 * bt, 0.01))
				f["bt_off"] = ol
		for b in g.ebullets:
			var bn: float = float(b.get("born", -1.0))
			if bn <= t_prev or bn > g.t or int(b.get("source_id", -1)) != int(e.id):
				continue
			f.bt_new = int(f.get("bt_new", 0)) + 1
			var q: float = fposmod((bn - b0) / bt + 0.05, 4.0)
			if q >= 3.0:
				var bar: int = int(floor((bn - b0) / bt + 0.05)) / 4
				var hpf: float = float(e.hp) / maxf(1.0, float(e.maxhp))
				if hpf <= 0.33 and bar % 2 == 1:
					f.bt_rest_q = int(f.get("bt_rest_q", 0)) + 1
				else:
					f.bt_rest = int(f.get("bt_rest", 0)) + 1


func _finish(f: Dictionary, res: String) -> void:
	f.done = true
	var ft: float = g.t - float(f.t0)
	var hp_left := 0.0
	var hp_max := 0.0
	for e in f.targets:
		hp_left += maxf(0.0, float(e.hp)) if not e.dead else 0.0
		hp_max += float(e.maxhp)
	var r := {"result": res, "win": res == "win", "slot": f.slot, "boss": "+".join(f.group), "fight_t": snappedf(ft, 0.1),
		"taken": snappedf(f.taken, 0.1), "taken_pct": snappedf(f.taken / maxf(1.0, float(f.maxhp0)), 0.001),
		"boss_src_share": snappedf(float(f.get("taken_boss", 0.0)) / maxf(1.0, float(f.taken)), 0.001),
		"q_ready0": bool(f.q_ready0), "q_casts": int(f.q_casts), "q_brk": int(f.q_brk),
		"bul_avg": snappedf(float(f.get("bul_sum", 0.0)) / maxf(1.0, float(f.get("bul_n", 0))), 0.1), "bul_peak": int(f.get("bul_peak", 0)),
		"acts": f.get("acts", {}), "thr_avg": snappedf(float(f.get("thr_sum", 0.0)) / maxf(1.0, float(f.get("bul_n", 0))), 0.1), "thr_peak": snappedf(float(f.get("thr_peak", 0.0)), 0.1),
		"gaps": (f.get("gaps", []) as Array).map(func(x): return snappedf(float(x), 0.05)),
		"shield_max0": int(f.get("shmax0", 0)), "blocks": int(g.telemetry.blocks) - int(f.get("blk0", 0)),   # 12-18 意志 v10 查认知 18：这场护盾抵挡次数 / 抵挡掉的原始伤害 / 有效治疗（占最大生命）
		"shield_abs_pct": snappedf((float(g.telemetry.shield_abs) - float(f.get("sha0", 0.0))) / maxf(1.0, float(f.maxhp0)), 0.001),
		"heal_pct": snappedf((_heal_sum() - float(f.get("heal0", 0.0))) / maxf(1.0, float(f.maxhp0)), 0.001),
		"hp0_frac": snappedf(float(f.hp0) / maxf(1.0, float(f.maxhp0)), 0.001), "hp_end_frac": snappedf(maxf(0.0, g.hp) / maxf(1.0, g.max_hp), 0.001),
		"kingdom_t": snappedf(_kin_t() - float(f.get("kin0", 0.0)), 0.1), "kingdom_share": snappedf((_kin_t() - float(f.get("kin0", 0.0))) / maxf(0.1, ft), 0.001),   # 12-22 docs/448 D2：这场队长站在国度里的秒数 / 占比（国度内受伤 ×1.5）
		"boss_hp_left": snappedf(hp_left / maxf(1.0, hp_max), 0.001), "boss_maxhp": snappedf(hp_max, 1.0),
		"dmg": snappedf(f.dmg, 1.0), "brk_dmg_share": snappedf(f.dmg_brk / maxf(1.0, f.dmg), 0.001),
		"brk_time_share": snappedf(f.brk_t / maxf(0.1, ft), 0.001), "tk_t": f.get("tk_t", {}), "tk_d": f.get("tk_d", {}), "dseg": f.get("dseg", {}), "tseg": f.get("tseg", {}), "dist": f.get("dist", []), "phases": f.phases, "moves": f.moves, "src": f.src, "hit_max": f.get("hit_max", {}), "hits": int(f.get("hits", 0)), "hn": f.get("hn", {}), "hbin": f.get("hbin", {}), "k_evict": f.targets.reduce(func(acc, x): return acc + int(x.get("k_evict", 0)), 0), "k_merge": f.targets.reduce(func(acc, x): return acc + int(x.get("k_merge", 0)), 0), "hit_log": f.targets.map(func(x): return x.get("hit_log", {})), "bt_off": f.get("bt_off", []), "bt_new": int(f.get("bt_new", 0)), "bt_rest": int(f.get("bt_rest", 0)), "bt_rest_q": int(f.get("bt_rest_q", 0)),
		"leader": str(g.ch.id) if g.ch != null else "", "squad": g.squad.ids(), "level": g.level, "max_hp": snappedf(g.max_hp, 1.0)}
	if on:
		r["snap"] = str(snap.get("name", ""))
		r["fp_diff"] = fp_diff
		if not fp_tmp.is_empty():
			r["fp_tmp"] = fp_tmp   # 12-22 三次复核：快照里的临时修正还原后的去向（rebuild / lost / extra）
		if not totem_fresh.is_empty():
			r["totem_fresh"] = totem_fresh   # 还原那一刻撤掉的、这一局自己开局宣告的时机（见 _restore_totem）
		r["seed"] = int(snap.get("seed", 0))
		print("BENCH ", JSON.stringify(r))
		stage = 3
		g.get_tree().quit()
	else:
		print("BENCHREAL ", JSON.stringify(r))


## ---- 快照
const G_VARS := ["level", "xp", "xp_need", "kills", "lamp", "lamp_cap", "ingots", "next_mire", "merchant_idx", "next_horde", "threat",
	"zone_c", "zone_r", "zone_next_c", "zone_next_r", "zone_state", "zone_t", "zone_frozen", "ppos", "shield", "shield_cd", "meta_once_heal", "ending"]
const OBJ_VARS := {
	"spawner": ["next_elite", "fixed_i", "next_chest", "spawn_acc", "mid_used"],
	"hunt": ["state"],
	"beacon_sys": ["next_at", "lit_n", "spawned_n"],
	"rfx": ["perm_dmg", "sp_stack", "medkits", "used", "revived", "kh_cnt", "kh_frac", "fuse_on", "fuse_pool", "contract_op", "shatter", "rules"],
	"progression": ["heal_pick", "focus_op"],
	"ult": ["energy", "full_since", "cells"],   # 12-04 加（docs/435 §四.3）：终结技能量随快照还原；之前开打时 Q 一律从 0 充起
}


func _write_snap(slot: int, group: Array) -> void:
	var s: Dictionary = snapshot(slot, group)
	var f := FileAccess.open(rec_prefix + "_slot%d.json" % slot, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(s))
		f.close()
	print("BENCHSNAP slot=%d t=%.1f group=%s events=%d mobs=%d" % [slot, g.t, "+".join(group), events.size(), (s.mobs as Array).size()])


## 快照内容（_write_snap 写文件；tests/bench_restore_test 直接拿来还原）
func snapshot(slot: int, group: Array) -> Dictionary:
	var vars := {}
	for k in G_VARS:
		vars[k] = var_to_str(g.get(k))
	var objs := {}
	for on_ in OBJ_VARS:
		var o = g.get(on_)
		var d := {}
		for k in OBJ_VARS[on_]:
			if o != null and k in o:
				d[k] = var_to_str(o.get(k))
		objs[on_] = d
	var mobs: Array = []
	for e in g.enemies:
		if e.dead or e.boss or e.get("chest", false) or e.get("friendly", false) or mobs.size() >= 400:
			continue
		# 第 5 项是敌人 id（12-22 三次复核 gauge:F1：开着的密文板精英时机按它改绑到重生的那只）
		mobs.append([str(e.type), snappedf(e.pos.x, 0.1), snappedf(e.pos.y, 0.1), snappedf(float(e.hp) / maxf(1.0, float(e.maxhp)), 0.001), int(e.id)])
	var mires: Array = []
	for m in g.mires:
		mires.append(var_to_str({"pos": m.pos, "r": m.r, "maxr": m.maxr, "life": m.life, "seed": m.get("seed", 0.0)}))
	var args: Array = []
	for a in _dev_args():
		for p in ["--seed=", "--op=", "--squad=", "--bot=", "--meta=", "--metanodes=", "--tide=", "--diff=", "--tier=", "--bal=", "--dens="]:
			if a.begins_with(p):
				args.append(a)
	var seed := 0
	for a in args:
		if a.begins_with("--seed="):
			seed = int(a.substr(7))
	var name: String = rec_prefix.get_file() + "_slot%d" % slot
	return {"name": name, "slot": slot, "t": g.t, "real_group": group, "seed": seed, "args": args, "events": events.duplicate(true),
		"rng": str(g.rng.state), "rng_spawn": str(g.rng_spawn.state), "vars": vars, "objs": objs, "mobs": mobs, "mires": mires,
		"leader": str(g.ch.id) if g.ch != null else "", "hp": g.hp, "max_hp": g.max_hp, "growth": g.growth.duplicate(), "fp": fingerprint(), "mech": _mech_state(),
		"ops": _ops_state(), "totem_live": _totem_state()}


## 主题机制的长期状态（12-18 意志 v9 测试台 fp 18/18：萨米坍缩等级 / 范式、手里的密文板、祭坛层数没进快照，
## 还原后技力回复 +60–80%、伤害 / 减伤、最大生命 +3% × n 全丢，Boss 打得慢）。只存这些机制里跨整局累计的变量；进行中的时机 / 画面不存
const MECH_VARS := {
	"collapse": ["value", "level", "slots", "_stage", "_stage_kingdom", "_gates"],
	"relics": ["altar_n", "ode_n", "_once", "_last_collapse"],
	"totem": ["hand", "uses", "drops", "_wid", "_deals", "_seen_elites", "_started"],
}


func _mech_state() -> Dictionary:
	var out := {}
	for mid in MECH_VARS:
		var m = g.mech(mid) if g.has_method("mech") else null
		if m == null:
			continue
		var d := {}
		for k in MECH_VARS[mid]:
			if k in m:
				d[k] = var_to_str(m.get(k))
		out[mid] = d
	return out


func _restore_mech() -> void:
	var ms: Dictionary = snap.get("mech", {})
	for mid in ms:
		var m = g.mech(str(mid)) if g.has_method("mech") else null
		if m == null:
			continue
		for k in ms[mid]:
			if k in m:
				m.set(k, str_to_var(str(ms[mid][k])))
		if m.has_method("_apply"):
			m._apply()   # 坍缩范式：技力回复块（sami_chaos）、国度块数按还原后的范式重挂


## 干员技能状态（12-22 三次复核 gauge:F2：原来没存——安洁莉娜 S2 的移速 ×1.08 是永久技能，不是临时加成，还原后丢；twin1222b 有 26 份快照对不上，全是这一项）。
## 第三轮 verify-bench:M1 加两样：field = 铃兰暖光给其他干员的攻击加成（来源 blk4:<id>:field，只给施放那一刻在队的人、按当时的技能强度；迷雾期间不存：
## 迷雾一结束本来就按当时全队重写成暖光那档，和补放写的一样）；s2n = 提丰 S2 放过几次（第 2 次起才永久）
func _ops_state() -> Array:
	var out: Array = []
	for o in g.squad.ops:
		if "perm_on" in o:
			var d := {"id": str(o.id), "perm": (o.perm as Array).duplicate(), "perm_on": (o.perm_on as Array).duplicate(), "sp": (o.sp as Array).duplicate(), "cur_skill": int(o.cur_skill)}
			if not _fox_haze(o):
				d["field"] = _src_rows(_field_src(o))   # 没有也写 []（四次复核）：不写的话，还原时补放按全队写上的那份会留着
			var ty = o.ext.get("ty") if o.get("ext") is Dictionary else null
			if ty is Dictionary:
				d["s2n"] = int(ty.s2n)
			out.append(d)
	return out


func _field_src(o) -> String:
	return "blk4:%s:field" % str(o.id)


## 铃兰狐火迷雾（S3，非永久）正开着
func _fox_haze(o) -> bool:
	var sz = o.hw.get("sz") if o.get("hw") is Dictionary else null
	return sz is Dictionary and float(sz.get("haze_t", 0.0)) > 0.0


## 某个来源现有的属性修正行 [属性, op, 值, 作用域]
func _src_rows(src: String) -> Array:
	var out: Array = []
	for k in g.stats._mods:
		for m in g.stats._mods[k]:
			if str(m.source) == src:
				out.append([str(k), int(m.op), float(m.value), str(m.scope)])
	return out


## 还原永久技能：快照里 perm_on 为真、这一局还没放的，走一遍真实的释放（_release_skill：执行技能的 do、绑永久生效；不经过 spend_sp，
## 藏品触发 / 语音 / 遥测 / 连携那些副作用不重放）；队长开技能的计数复原，响应动作不会当成刚开了技能。之后写回技力与起手序号，
## 全队按常驻积木重算一遍属性（_restat：只写属性修正，不跑治疗 / 计时）——指纹比的是还原后这一刻。
## 返回 [[干员, 技能序号]…] = 快照正好拍在永久技能起手到出手之间的（perm 真、perm_on 假，起手 0.19–0.57 秒；第三轮 bench:F1）：当成正在起手，
## 核对完指纹再补放（_restore 末尾）。单独写回 perm 会让测试台整场放不出这个技能（自动出手一律跳过 perm）
func _restore_ops() -> Array:
	var wind: Array = []
	var lsn: int = int(g.leader_skill_n)
	var lsi: int = int(g.leader_skill_i)
	for d in snap.get("ops", []):
		var o = g.squad.get_op(str(d.get("id", ""))) if d is Dictionary else null
		if o == null or not ("perm_on" in o):
			continue
		var po: Array = d.get("perm_on", [])
		var pm: Array = d.get("perm", [])
		for i in mini(maxi(po.size(), pm.size()), (o.perm_on as Array).size()):
			if bool(o.perm_on[i]):
				continue
			if i < po.size() and bool(po[i]):
				_release_perm(o, i, d)
			elif i < pm.size() and bool(pm[i]):
				wind.append([o, i])
		if d.has("s2n"):
			_ty_st(o)["s2n"] = int(d.s2n)
		var sp: Array = d.get("sp", [])
		for i in mini(sp.size(), (o.sp as Array).size()):
			o.sp[i] = float(sp[i])
		o.cur_skill = int(d.get("cur_skill", o.cur_skill))
	g.leader_skill_n = lsn
	g.leader_skill_i = lsi
	_restat_all()
	return wind


func _restat_all() -> void:
	for o in g.squad.ops:
		if o.has_method("_restat"):
			o._restat()


## 补放一个永久技能；d = 这名干员的快照（空 = 起手中的那种，按此刻的全队和技能强度算，同实战出手）
func _release_perm(o, i: int, d: Dictionary) -> void:
	o.cur_skill = i
	o.perm[i] = true
	if d.has("s2n"):
		_ty_st(o)["s2n"] = maxi(0, int(d.s2n) - 1)   # 提丰 ty_s2 自己 +1，满 2 次才置永久并绑 permanent 生命周期
	o._release_skill()
	if not bool(o.perm_on[i]):   # 兜底：快照说已永久，按永久算
		o.perm_on[i] = true
		o.s_t[i] = 0.0
		o.bind_skill_duration(i)
	if d.has("field"):   # 铃兰：补放按还原后的全队重写了一遍，换回快照里的（施放后才入队的人没有）
		var src := _field_src(o)
		g.stats.remove_source(src)
		for r in d.field:
			g.stats.add(StringName(str(r[0])), int(r[1]), float(r[2]), src, str(r[3]))
		o.refresh_stats()


## 提丰段的状态（seg_typhon.ty_st；别的干员没有就建个空的，不影响）
func _ty_st(o) -> Dictionary:
	return o.ObCore._S(&"seg_typhon").ty_st(o)


## 密文板进行中的时机（12-22 三次复核 gauge:F1：原来只存跨整局的变量——古老 kaltsit_m0_s6 第 2 位录制时开着「沉默」（最大生命 ×1.5 + 盾卫），
## 还原后 279 → 186；twin1222b kaltsit_m18_s1_slot3 同根）。INF（Boss / 本阶段时机的结束时刻）存成 INF_SAVE
const INF_SAVE := 1.0e18


func _totem_state() -> Dictionary:
	var tm = g.mech("totem") if g.has_method("mech") else null
	if tm == null:
		return {}
	return {"t": g.t, "heal": _heal_sum(), "ing": tm._ing_sum(), "wins": var_to_str(_inf_out(tm.wins)), "drones": var_to_str(_inf_out(tm.drones)), "guards": var_to_str(_inf_out(tm.guards))}


## 还原密文板。不论新旧快照：重生的精英都记成「已见过」（录制时场上的精英都已过了一遍；快照里的旧 id 在这一局会撞上别的敌人，不留），
## 阶段 / 兽潮的边沿基准对齐还原后的值；这一局开头几帧机器人自己宣告的时机整批撤掉（开着的撤修正、友军清掉）——录制局里同样开局宣告的
## （当场 / 等路口 / 等精英 / 等第一只 Boss）到第 2、3 位早已用掉，留着就是白送：当场的还原后第一帧到点结算（筑巢 +2 护盾），等 Boss 的在测试台
## Boss 登场时打开，等精英的被重生的精英打开（12-22 三次复核扫 twin1222c：36 份第 3 位快照 30 份带着）。旧快照没存录制时的时机，按没有还原。
## 带 totem_live 的快照换成快照里开着 / 等着的；时刻按还原后的 g.t 平移，治疗基数按这一局的累计重定；开着的战斗类重挂 totem_<id> 修正（mech_totem.fight_mods），
## 友军按快照放回（剩余血量 / 位置）；精英时机按敌人 id 表改绑到重生的那只。目标是旧 Boss 的（测试台不还原旧 Boss）和精英没重生的不还原，记进 fp_tmp.lost
func _restore_totem(idmap: Dictionary) -> void:
	var tm = g.mech("totem") if g.has_method("mech") else null
	if tm == null:
		return
	var seen := {}
	for e in g.enemies:
		if e.elite and not e.dead and not e.boss:
			seen[int(e.id)] = true
	tm._seen_elites = seen
	tm._prev_threat = g.threat
	tm._prev_warn = g.horde_warn
	totem_fresh = (tm.wins as Array).map(func(w): return "%d %s %s %s" % [int(w.id), str(w.st), str(w.get("t", "")), str(w.get("name", ""))])
	for w in tm.wins:
		if str(w.st) == "on":
			g.stats.remove_source("totem_%d" % int(w.id))
	tm.wins = []
	tm.drones = []
	tm.guards = []
	var tl: Dictionary = snap.get("totem_live", {})
	if tl.is_empty():
		return
	var shift: float = g.t - float(tl.get("t", g.t))
	var heal_d: float = _heal_sum() - float(tl.get("heal", 0.0))
	var keep: Array = []
	var on_ids: Array = []
	var ws = _inf_in(str_to_var(str(tl.get("wins", "[]"))))
	for w in (ws if ws is Array else []):
		if not (w is Dictionary) or str(w.get("st", "")) == "done":
			continue
		for k in ["t0", "t_open"]:
			if w.has(k):
				w[k] = float(w[k]) + shift
		if str(w.st) == "on":
			var tt := str(w.get("t", ""))
			if tt == "elite" and idmap.has(int(w.get("target", -1))):
				w.target = int(idmap[int(w.target)])
			elif tt == "elite" or tt == "boss" or tt == "mid":
				totem_lost.append("totem_%d %s：%s" % [int(w.id), str(w.get("name", "")), "精英没重生" if tt == "elite" else "目标是旧 Boss"])
				continue
			if float(w.get("end", INF)) < INF:
				w.end = float(w.end) + shift
			if w.has("heal0"):
				w.heal0 = float(w.heal0) + heal_d
			if w.has("ing0"):   # 憧憬的源石锭基数（12-26 起按累计拾取数记）；旧快照没存那时的累计，从还原这一刻算起
				w.ing0 = tm._ing_sum() + (int(w.ing0) - int(tl.ing) if tl.has("ing") else 0)
			if str(w.get("kind", "")) == "fight":
				tm.fight_mods(w)
			on_ids.append(int(w.id))
		keep.append(w)
	tm.wins = keep
	for key in ["drones", "guards"]:
		var al = _inf_in(str_to_var(str(tl.get(key, "[]"))))
		for d in (al if al is Array else []):
			if d is Dictionary and on_ids.has(int(d.get("w", -1))):
				if float(d.get("end", INF)) < INF:
					d.end = float(d.end) + shift
				if d.has("hurt_t"):
					d.hurt_t = float(d.hurt_t) + shift
				(tm.get(key) as Array).append(d)


## var_to_str 往返不保 INF：存之前换成 INF_SAVE，读回来再换回
static func _inf_out(v):
	if v is float:
		return INF_SAVE if is_inf(v) and v > 0.0 else v
	if v is Array:
		var a: Array = []
		for x in v:
			a.append(_inf_out(x))
		return a
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _inf_out(v[k])
		return o
	return v


static func _inf_in(v):
	if v is float:
		return INF if v >= INF_SAVE * 0.5 else v
	if v is Array:
		var a: Array = []
		for x in v:
			a.append(_inf_in(x))
		return a
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _inf_in(v[k])
		return o
	return v


## 指纹比的属性。speed：12-22 二次复核 S7 曾去掉（当时以为只差临时移速加成、快照里没有对应的修正条）；三次复核查明 twin1222b 双王（第 3 位）fp 不一致的 15 局里
## 10 局带 speed 差（其中 6 局只差它），根因是安洁莉娜 S2（永久移速 ×1.08）没还原（gauge:F2 / verify-yield-gauge:M1）——S7 等于把漏还原藏了起来。
## 现在 speed 放回，两边都先剔掉能解释的临时项再比（_val_wo：按规则重建的来源整条不算；干员临时积木的行各去一条，见 _op_tmp_rows）。
## regen_pct 仍跳过：灯标庇护按站位临时 +1.5%
const FP_STATS := ["max_hp", "armor", "regen", "dmg_mult", "arts_mult", "ally_mult", "boss_mult", "dodge", "dmg_taken_mult", "followup_mult", "sp_mult", "heal_mult", "shield_max", "speed"]
## 指纹属性 → 属性块里的名字（同 game.gd STAT_SYNC；max_hp / shield_max 的换算同 sync_stats）
const FP_STAT_OF := {"max_hp": &"max_hp", "armor": &"armor", "regen": &"regen", "dmg_mult": &"dmg", "arts_mult": &"arts_dmg", "ally_mult": &"ally_dmg", "boss_mult": &"boss_dmg",
	"dodge": &"dodge", "dmg_taken_mult": &"dmg_taken", "followup_mult": &"followup_dmg", "sp_mult": &"sp_gain", "heal_mult": &"heal_mult", "shield_max": &"shield_max", "speed": &"move_speed"}
const OP_ID := {"flat": 0, "add": 1, "mult": 2, "override": 3}   # 同 stat_block.gd OP_NAMES
## 快照版本（12-22 三次复核）。2 = fp 带 v / tmp（临时来源的行）/ tmp_op（干员临时积木的行），stats 两边都剔可解释的临时项、含 speed；
## 快照带 ops（永久技能 / 技力）与 totem_live（开着 / 等着的密文板时机与友军），mobs 第 5 项是敌人 id。没有 v 的旧快照照旧读：不比 speed、不还原这两样
const FP_VER := 2


## 按局内规则随时重建的临时来源：后期形态每帧重挂 / 突击加成 / 灯标庇护 / 藏品加速；12-22 二次复核 S7 补萨米三条：sami_whet（凝冰砥石定时攻击）、
## sami_aspd（国度里攻速）、sami_bxp（利刃经验藏品按坍缩等级重挂的经验倍率）
func _rule_tmp(src: String) -> bool:
	return src.begins_with("lshape:") or src == "command" or src == "beacon_zone" or src == "relic_haste" or src in ["sami_whet", "sami_aspd", "sami_bxp"]


## 指纹 mods 不比的临时修正：上面那些 + 密文板时机生效期间的加成（totem_<id>；永久的 totem_perm_ 照比）+ 干员常驻积木（blk:<id>，每帧按 _sustain 重写）。
## 这些行另存在 fp.tmp，还原后按 _tmp_diff 分「会按规则重建」和「不会重建」
func _tmp_src(src: String) -> bool:
	return _rule_tmp(src) or (src.begins_with("totem_") and not src.begins_with("totem_perm_")) or src.begins_with("blk")


## 快照指纹按现行口径过滤后再比：去掉不比的属性、临时修正条和诊断字段；旧快照（没有 v）的 speed 不比——S7 前录的含没剔的临时项，S7 后录的干脆没有
func _fp_norm(fp: Dictionary) -> Dictionary:
	var o: Dictionary = fp.duplicate(true)
	var v2: bool = int(o.get("v", 0)) >= FP_VER
	for k in ["v", "tmp", "tmp_op", "tmp_zone"]:
		o.erase(k)
	if o.get("stats") is Dictionary:
		for k in (o.stats as Dictionary).keys():
			if not FP_STATS.has(str(k)) or (str(k) == "speed" and not v2):
				o.stats.erase(k)
	if o.get("mods") is Dictionary:
		for k in (o.mods as Dictionary).keys():
			var rows: Array = []
			for r in o.mods[k]:
				var f: PackedStringArray = str(r).split("|")
				if f.size() < 4 or not _tmp_src(f[2]):
					rows.append(r)
			if rows.is_empty():
				o.mods.erase(k)
			else:
				o.mods[k] = rows
	return o


## 干员临时积木这一刻写的属性行（行格式同指纹 op|值|来源|作用域；同 data_operator._sustain 第二遍的写法，见 _block_rows）：
## 非永久技能生效期间的 do（如安洁莉娜 S3：队长移速 ×(1 + s3_speed 0.15)、全队攻速光环）、响应动作的站定类被动（trig.passive；响应关着时没有）、
## 精英化限时增益（el.timed），加上铃兰迷雾期间的场地加成。还原后技能不在，这些行要等下次放技能才回来
func _op_tmp_rows() -> Dictionary:
	var out := {}
	for o in g.squad.ops:
		if not ("perm_on" in o) or not o.has_method("_collect_trig"):
			continue
		var act: Array = []
		var sk: Array = o.B.get("skills", [])
		for i in mini(3, sk.size()):
			if o.skill_on(i) and not bool(o.perm_on[i]):
				o._collect_trig({"_tag": "trig.passive", "do": sk[i].get("do", [])}, act)   # 借 _collect_trig 逐块求 cond（同 _sustain）
		if o.Responses.on():
			for t in o.B.get("response", []):
				if str(t.get("_tag", "")) == "trig.passive":
					o._collect_trig(t, act)
		_timed_act(o, act)
		for b in act:
			for r in _block_rows(o, b):
				_put_row(out, r, str(o._src_tag()))
		if _fox_haze(o):
			for r in _src_rows(_field_src(o)):
				_put_row(out, r, _field_src(o))
	return out


func _timed_act(o, act: Array) -> void:
	var el = o.get("el")
	if el is Dictionary and el.get("timed") is Dictionary:
		for k in el.timed:
			if float(el.timed[k].until) > float(g.t):
				act.append(el.timed[k].b)


## 一块常驻积木写的属性行 [属性, op, 值, 作用域]，同 data_operator._sustain 第二遍（第三轮 bench:F2 补 aura.* 和 verb.lamp）；
## any_pos：光环不看成员站位，全队都算（只给 _zone_rows 用）
func _block_rows(o, b: Dictionary, any_pos := false) -> Array:
	var out: Array = []
	match str(b.get("_tag", "")):
		"verb.buff_self", "verb.buff_timed":
			if not (o.loc as Dictionary).has(str(b.stat)):
				out.append([str(b.stat), str(b.get("op", "add")), float(b.value) * (float(o.skill_power()) if b.get("power", false) else 1.0), str(o.op_key)])
		"verb.lamp":
			if b.has("loss_mult"):
				out.append(["light_loss", "mult", float(b.loss_mult), ""])
			if b.has("decay_mult"):
				out.append(["light_decay", "mult", float(b.decay_mult), ""])
		"verb.buff_leader":
			out.append([str(b.stat), str(b.op), float(b.value), ""])
		"aura.atk", "aura.aspd", "aura.skill_power", "aura.range":
			var v: float = float(b.value)
			if b.get("power", false):
				v *= float(o.skill_power())
			if b.has("per"):
				v *= float(mini(int(o.ObCore.count_others(o, str(b.per))), int(b.get("cap", 99))))
			if v != 0.0:
				for m in (g.squad.ops if any_pos else o.ObCore.aura_members(o, str(b.scope))):
					if not (b.get("exclude_self", false) and is_same(m, o)):
						out.append([str(o.ObCore.AURA_STAT[str(b.aura)]), "add", v, str(m.op_key)])
	return out


func _put_row(out: Dictionary, r: Array, src: String) -> void:
	var opi: int = int(OP_ID.get(r[1], int(r[1]) if str(r[1]).is_valid_int() else 1))
	if not out.has(str(r[0])):
		out[str(r[0])] = []
	out[str(r[0])].append("%d|%s|%s|%s" % [opi, str(snappedf(float(r[2]), 0.0001)), src, str(r[3])])


## 按站位判的光环（scope = in_zone，如浊心斯卡蒂的歌域）此刻可能写出的全部行，不看谁站在区里（第三轮 verify-bench:M2）：队员位置不进快照，
## 还原那一帧全队还没归位（下一帧瞬移回队长身边才重写），这些行缺了 / 多了都不算没还原。所有生效中的常驻积木都要过一遍（特性 / 天赋 / 成长节点 / 永久技能）
func _zone_rows() -> Dictionary:
	var out := {}
	for o in g.squad.ops:
		if not ("perm_on" in o) or not o.has_method("_collect_trig"):
			continue
		var act: Array = []
		for t in o.B.get("trait", []):
			o._collect_trig(t, act)
		var sk: Array = o.B.get("skills", [])
		for i in mini(3, sk.size()):
			if o.skill_on(i):
				o._collect_trig({"_tag": "trig.passive", "do": sk[i].get("do", [])}, act)
		if int(o.elite) >= 1:
			for t in o.B.get("talent", []):
				o._collect_trig(t, act)
		var pg: Dictionary = o.B.get("progression", {})
		var nodes: Array = (o.taken as Array).duplicate()
		for k in o._ELITE_KEYS:
			if int(o.elite) >= int(k[1]):
				nodes.append(k[0])
		for nid in nodes:
			if pg.has(nid):
				for t in o._node_list(pg[nid]):
					o._collect_trig(t, act)
		_timed_act(o, act)
		for b in act:
			if str(b.get("scope", "")) == "in_zone" and str(b.get("_tag", "")).begins_with("aura."):
				for r in _block_rows(o, b, true):
					_put_row(out, r, str(o._src_tag()))
	return out


## 属性当前值，去掉能解释的临时项：按规则重建的来源整条不算，drops 里的行（干员临时积木）各去一条。
## 同 StatBlock._calc 的全局口径（作用域 "" / doctor / squad；max_hp 的固定加成放倍率之后）
func _val_wo(sn: StringName, drops: Array) -> float:
	var S = g.stats
	var pool: Array = drops.duplicate()
	var flat := 0.0
	var addp := 0.0
	var mult := 1.0
	var ov = null
	for m in S._mods.get(sn, []):
		var sc := str(m.get("scope", ""))
		if not (sc in ["", "doctor", "squad"]) or _rule_tmp(str(m.source)):
			continue
		var j := pool.find("%d|%s|%s|%s" % [int(m.op), str(snappedf(float(m.value), 0.0001)), str(m.source), sc])
		if j >= 0:
			pool.remove_at(j)
			continue
		match int(m.op):
			0:
				flat += float(m.value)
			1:
				addp += float(m.value)
			2:
				mult *= float(m.value)
			3:
				ov = float(m.value)
	var base: float = float(S._base.get(sn, 0.0))
	var v: float = (base * (1.0 + addp) * mult + flat) if sn == &"max_hp" else (base + flat) * (1.0 + addp) * mult
	if ov != null:
		v = float(ov)
	var lim: Vector2 = S._limit.get(sn, Vector2(-INF, INF))
	return clampf(v, lim.x, lim.y)


## 核对用：还原后与快照逐项比较（不一致的项写进 BENCH 的 fp_diff）。clean（缺省）：属性两边都剔可解释的临时项，并带 v / tmp / tmp_op；
## 旧快照（没有 v）还原后比的时候传 false，同旧口径（属性直接读缓存变量）
func fingerprint(clean := true) -> Dictionary:
	var sq: Array = []
	for o in g.squad.ops:
		sq.append([str(o.id), int(o.elite), int(o.prog), str(o.route), bool(o.is_leader)])
	var rl := {}
	for id in g.relics:
		rl[str(id)] = int(g.rfx.lv.get(id, 1))
	var drops: Dictionary = _op_tmp_rows() if clean else {}
	var st := {}
	for k in FP_STATS:
		var sn: StringName = FP_STAT_OF.get(k, &"")
		if clean and sn != &"" and g.stats.has_stat(sn):
			var v: float = _val_wo(sn, drops.get(str(sn), []))
			if k == "max_hp":
				v = maxf(20.0, v)
			elif k == "shield_max":
				v = float(int(v))
			st[k] = snappedf(v, 0.001)
		else:
			st[k] = snappedf(float(g.get(k)), 0.001)
	# 属性修正逐条（op|值|来源|作用域）：还原后缺了 / 多了哪一条一眼看出来；临时来源的行另放 tmp
	var mods := {}
	var tmp := {}
	for k in g.stats._mods:
		var row: Array = []
		var trow: Array = []
		for m in g.stats._mods[k]:
			var src := str(m.source)
			var s := "%d|%s|%s|%s" % [int(m.op), str(snappedf(float(m.value), 0.0001)), src, str(m.scope)]
			if _tmp_src(src):
				trow.append(s)
			else:
				row.append(s)
		row.sort()
		trow.sort()
		if not row.is_empty():
			mods[str(k)] = row
		if not trow.is_empty():
			tmp[str(k)] = trow
	var out := {"squad": sq, "relics": rl, "stats": st, "weapons": g.weapons.duplicate(), "level": g.level, "mods": mods}
	if clean:
		out["v"] = FP_VER
		out["tmp"] = tmp
		out["tmp_op"] = drops
		out["tmp_zone"] = _zone_rows()
	return out


## 还原后临时修正的去向（只对 v2 快照）：rebuild = 会回来的——规则来源和按站位判的光环下一帧就重写，录制时属于干员临时积木的行（非永久技能 / 限时增益）
## 要等下次放技能才回来，剩余时长不还原；lost = 不会自己回来的（没还原的密文板时机 totem_<id>、录制时不属于临时积木却缺了的 blk 行，
## 加上 _restore_totem 没还原的时机）；extra = 还原后多出来的（不含规则来源、按站位判的光环）；windup = 快照拍在起手中、核对完指纹才补放的永久技能
func _tmp_diff(fp0: Dictionary, got: Dictionary) -> Dictionary:
	var out := {}
	var wt: Dictionary = fp0.get("tmp", {})
	var wop: Dictionary = fp0.get("tmp_op", {})
	var wz: Dictionary = fp0.get("tmp_zone", {})
	var gz: Dictionary = got.get("tmp_zone", {})
	var gt: Dictionary = got.get("tmp", {})
	for k in wt:
		var pool: Array = (gt.get(k, []) as Array).duplicate()
		var opk: Array = (wop.get(k, []) as Array).duplicate()
		for row in wt[k]:
			var i := pool.find(row)
			if i >= 0:
				pool.remove_at(i)
				continue
			var f: PackedStringArray = str(row).split("|")
			var j := opk.find(row)
			if j >= 0:
				opk.remove_at(j)
			var cls: String = "rebuild" if (f.size() >= 4 and _rule_tmp(f[2])) or j >= 0 or (wz.get(k, []) as Array).has(row) else "lost"
			if not out.has(cls):
				out[cls] = []
			out[cls].append("%s:%s" % [k, row])
	for k in gt:
		var pool: Array = (wt.get(k, []) as Array).duplicate()
		for row in gt[k]:
			var i := pool.find(row)
			if i >= 0:
				pool.remove_at(i)
				continue
			var f: PackedStringArray = str(row).split("|")
			if (f.size() >= 4 and _rule_tmp(f[2])) or (gz.get(k, []) as Array).has(row):
				continue
			if not out.has("extra"):
				out["extra"] = []
			out["extra"].append("%s:%s" % [k, row])
	if not totem_lost.is_empty():
		if not out.has("lost"):
			out["lost"] = []
		(out["lost"] as Array).append_array(totem_lost)
	return out


func _restore() -> void:
	g.meta_start_relic = 0   # 「物由心生」的开局三选一已记在事件日志里（选中的藏品），别再弹一次
	for ev in snap.get("events", []):
		g.t = float(ev[3])
		g.rng.state = int(str(ev[2]))
		_replay(str(ev[0]), ev[1])
	var vars: Dictionary = snap.get("vars", {})
	for k in vars:
		g.set(k, str_to_var(str(vars[k])))
	var objs: Dictionary = snap.get("objs", {})
	for on_ in objs:
		var o = g.get(on_)
		if o == null:
			continue
		for k in objs[on_]:
			if k in o:
				o.set(k, str_to_var(str(objs[on_][k])))
	var ld = g.squad.get_op(str(snap.get("leader", "")))
	if ld != null and not ld.is_leader:
		g.squad.swap_leader(ld)
	var slot := int(snap.get("slot", 1))
	g.spawner.boss_idx = slot - 1
	# 快照在登场那一刻写，mid_used 已含这一场的抽签；复原后 spawner 会对同一位置再抽一次，
	# 不退掉就会把这一位的候选全排除（萨米 3:30 三个本体共用 person，池空 → spawner 除以零，11-25）
	if slot < D.BOSS_TIMES.size() and not g.spawner.mid_used.is_empty():
		g.spawner.mid_used.pop_back()
	g.t = float(D.BOSS_TIMES[slot - 1]) - 0.02
	g.rng.state = int(str(snap.get("rng", "0")))
	g.rng_spawn.state = int(str(snap.get("rng_spawn", "0")))
	g.bal_maxt = 1.0e9
	var idmap := {}   # 快照里的敌人 id → 重生后的 id（12-22 三次复核：密文板精英时机改绑；旧快照的 mobs 没有第 5 项）
	for m in snap.get("mobs", []):
		var e: Dictionary = g.spawner.spawn_enemy(str(m[0]), Vector2(float(m[1]), float(m[2])))
		if not e.is_empty():
			e.hp = float(e.maxhp) * clampf(float(m[3]), 0.05, 1.0)
			if (m as Array).size() >= 5:
				idmap[int(m[4])] = int(e.id)
	g.mires.clear()
	for ms in snap.get("mires", []):
		var m = str_to_var(str(ms))
		if m is Dictionary:
			g.mires.append(m)
	_restore_mech()
	var wind: Array = _restore_ops()   # 12-22 三次复核 gauge:F2：永久技能（v2 快照）
	_restore_totem(idmap)    # 12-22 三次复核 gauge:F1：密文板时机（v2 快照；旧快照只重记已见过的精英）
	_backfill_mods()
	g.pickups.sync_level_pickup()   # 拾取范围随等级（来源「等级」）：等级是直接写回的，不经过升级
	g.rfx._fuse_sync()              # 源石锭熔铸的伤害加成按恢复后的熔铸池重算
	g.show_queue.clear()
	g.pending_levelups = 0
	g.pending_chests = 0
	g.chest_src.clear()
	g.choices = []
	g.panel.visible = false
	g.state = g.S.PLAY
	g.sync_stats()
	g.hp = g.max_hp if hp_mode != "snap" else minf(g.max_hp, float(snap.get("hp", g.max_hp)))
	g.hp_trail = g.hp
	var fp0: Dictionary = snap.get("fp", {})
	var v2: bool = int(fp0.get("v", 0)) >= FP_VER
	var want: Dictionary = _fp_norm(fp0)
	var got = JSON.parse_string(JSON.stringify(fingerprint(v2)))   # 与快照同样过一遍 JSON（整数 / 小数写法一致）
	if not v2 and got.get("stats") is Dictionary:
		got.stats.erase("speed")   # 旧快照不比 speed（同 _fp_norm）
	fp_diff = []
	for k in want:
		if JSON.stringify(want[k]) == JSON.stringify(got.get(k)):
			continue
		if want[k] is Dictionary:
			var gd: Dictionary = got.get(k, {})
			for kk in want[k]:
				var wv = want[k][kk]
				var gv = gd.get(kk)
				if JSON.stringify(wv) == JSON.stringify(gv):
					continue
				if wv is Array and (gv is Array or gv == null):
					var ga: Array = gv if gv is Array else []
					var miss: Array = wv.filter(func(x): return not ga.has(x))
					var extra: Array = ga.filter(func(x): return not wv.has(x))
					if miss.is_empty() and extra.is_empty():
						fp_diff.append("%s.%s: 条数 %d -> %d" % [k, kk, wv.size(), ga.size()])   # 同一条修正叠了不同次数
					else:
						fp_diff.append("%s.%s: 缺 %s 多 %s" % [k, kk, JSON.stringify(miss), JSON.stringify(extra)])
				else:
					fp_diff.append("%s.%s: %s -> %s" % [k, kk, JSON.stringify(wv), JSON.stringify(gv)])
			for kk in gd:
				if not (want[k] as Dictionary).has(kk):
					fp_diff.append("%s.%s: 多 %s" % [k, kk, JSON.stringify(gd[kk])])
		else:
			fp_diff.append("%s: %s -> %s" % [k, JSON.stringify(want[k]), JSON.stringify(got.get(k))])
	fp_tmp = _tmp_diff(fp0, got) if v2 else {}
	if not wind.is_empty():   # 快照拍在起手中的永久技能：指纹比完（两边都还没出手）再补放
		for x in wind:
			_release_perm(x[0], int(x[1]), {})
		_restat_all()
		g.sync_stats()
		if hp_mode != "snap":
			g.hp = g.max_hp
			g.hp_trail = g.hp
		fp_tmp["windup"] = wind.map(func(x): return "%s S%d" % [str(x[0].id), int(x[1]) + 1])
	print("BENCHRESTORE events=%d mobs=%d fp_diff=%d %s fp_tmp=%s totem_fresh=%s" % [snap.get("events", []).size(), snap.get("mobs", []).size(), fp_diff.size(), JSON.stringify(fp_diff),
		JSON.stringify(fp_tmp), JSON.stringify(totem_fresh)])


## Boss 演练 · 成品分队（run/practice_squads.gd）：只把快照里的队伍成长还原到当前局——事件日志重放、等级 / 经验、
## 藏品与选卡的运行期变量、当时的队长、长期修正补齐；不碰时间、场地、刷怪、杂兵与随机数口径（演练自己摆场）。
## 调用方之后自己 sync_stats / 回满血。
const BUILD_VARS := ["level", "xp", "xp_need", "lamp_cap", "meta_once_heal"]


func apply_build(s: Dictionary) -> void:
	var keep_snap := snap
	snap = s
	var t0: float = g.t
	g.meta_start_relic = 0
	for ev in s.get("events", []):
		g.t = float(ev[3])
		g.rng.state = int(str(ev[2]))
		_replay(str(ev[0]), ev[1])
	g.t = t0
	var vars: Dictionary = s.get("vars", {})
	for k in BUILD_VARS:
		if vars.has(k):
			g.set(k, str_to_var(str(vars[k])))
	var objs: Dictionary = s.get("objs", {})
	for on_ in ["rfx", "progression"]:
		var o = g.get(on_)
		if o == null or not objs.has(on_):
			continue
		for k in objs[on_]:
			if k in o:
				o.set(k, str_to_var(str(objs[on_][k])))
	var ld = g.squad.get_op(str(s.get("leader", "")))
	if ld != null and not ld.is_leader:
		g.squad.swap_leader(ld)
	_backfill_mods()
	g.pickups.sync_level_pickup()
	g.rfx._fuse_sync()
	g.show_queue.clear()
	g.pending_levelups = 0
	g.pending_chests = 0
	g.chest_src.clear()
	g.choices = []
	g.panel.visible = false
	g.state = g.S.PLAY
	snap = keep_snap


## 局中按击杀 / 击败 Boss / 放技能累加、又不经过上面那批函数的长期修正（如「生还者合约」每击败一只 Boss +20%、
## 叠层藏品）：按快照指纹里逐条的修正补齐缺的那几条（只补藏品与事件来源；临时减益、站位加成不补）
const BACKFILL := ["relic:", "relic_stack:", "event:", "rej:", "totem_perm_", "sami_altar", "sami_chaos", "sami_ode", "relic_sprout"]   # 12-22 二次复核 S7：米诺斯颂诗（击杀精英 / Boss 叠的最大生命，_restore_mech 只还原层数）、新芽（开局护盾上限 +1）


func _backfill_mods() -> void:
	var want: Dictionary = (snap.get("fp", {}) as Dictionary).get("mods", {})
	var have: Dictionary = fingerprint().mods
	for k in want:
		var pool: Array = (have.get(k, []) as Array).duplicate()
		for row in want[k]:
			var i := pool.find(row)
			if i >= 0:
				pool.remove_at(i)
				continue
			var f: PackedStringArray = str(row).split("|")
			if f.size() == 4 and BACKFILL.any(func(p): return f[2].begins_with(p)) and g.stats.has_stat(StringName(k)):
				g.stats.add(StringName(k), int(f[0]), float(f[1]), f[2], f[3])
	g.sync_stats()


func _replay(kind: String, a: Array) -> void:
	match kind:
		"relic":
			g.progression.gain_relic(str(a[0]))
		"add":
			g.squad.add(str(a[0]), bool(a[1]))
		"replace":
			g.squad.replace(str(a[0]), str(a[1]), str(a[2]))
		"adv":
			var o = g.squad.get_op(str(a[0]))
			if o != null:
				o.advance(str(a[1]))
		"growth":
			g.growth[str(a[0])] = int(g.growth.get(str(a[0]), 0)) + 1
			if not g.doctor.apply_passive(str(a[0])):
				var gop = g.squad.get_op(str(a[1]))
				if gop != null:
					gop._apply_growth(str(a[0]))
		"filler":
			g.doctor.apply_filler(str(a[0]))
		"weapon":
			g.weapons[str(a[0])] = int(a[1])
		"maxhp":
			g.endg._max_hp(float(a[0]))
		"gain":
			g.rfx._on_gain(str(a[0]), a[1] if a[1] is Dictionary else {})
		"rej", "unrej":
			var ro = g.squad.get_op(str(a[0]))
			if ro != null:
				if kind == "rej":
					ro.apply_rejection()
				else:
					ro.clear_rejection()


## 与 Cfg.dev_args 同口径（只在 debug 构建读命令行）；不直接引用 Cfg：settings.gd → relic_db → … → 本脚本 → Cfg 会循环编译失败（-s 测试里 core 挂）
static func _dev_args() -> PackedStringArray:
	return OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()


func _heal_sum() -> float:
	var t := 0.0
	for k in g.heal_log:
		t += float(g.heal_log[k])
	return t

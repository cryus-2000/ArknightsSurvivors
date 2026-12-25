## 接潮主教（type bishop，docs/38 §2.3；招式改版 docs/95 §8，10-14 第 3 批）
## Boss 行为脚本（docs/55 §6 拆分，10-10）：状态仍在敌人字典 e 上，预警 / 冷却 / 迫近经基类转给 boss_ai.gd。本文件只有这只 Boss 自己的招式与阶段逻辑。
## 4 招：A 潮汐柱（① 直线上等距三圈）/ B 交错潮环（④，patterns）/ C 统一（② 两体之间的直线，boss_ai 公共段 + unite）/ D 接潮扇浪（③，第二幕，patterns manual）
## 机制不占名额：召潮、祝福、慌乱、假死赛跑
## 主轴「同步」（docs/142b §3.8 / §8.2，10-25）：血量差护盾（boss_base._pair_shield）、一幕两具推开 ≥360；
##   二幕「统一」（关卡名）：每 pair_swap_cd（10）秒「换位」——两体连线 + 各自连向主控的两条线（统一三角）同时结算，结算那一刻两具互换位置；取代原第二幕靠拢
## 弹幕（docs/170，本作改编，10-27）：两具各从自己身上出弹、互为镜像（关于两体中垂线）；每幕两套图案逐拍交替，幕沿用现有卡点（任一具过 50%）。
##   一幕：镜潮（一具朝你放 5 向扇，0.6 秒后另一具放镜像，领头逐拍交替）/ 交错潮环（两具同放 16 向环，一具左弯、一具右弯，交出菱形格）
##   二幕：换位潮墙（两体连线上隔点显形一排弹，向两侧镜像推开；换位照旧）/ 双螺潮（两具各放两臂螺旋，转向相反，放 1.6 秒停 0.9 秒）
## 照原作改（docs/448 §24，旋钮 boss/tide_canon；画面在 themes/deep_sea/mech/tide_canon.gd）：他的潮水是墨绿的、杖头是白珊瑚。镜潮 →「异体同心」（两具做同一个动作）；
##   交错潮环 →「合潮」；换位潮墙 →「分潮」（两具之间那股水鼓成墙、裂开往两边倒）；双螺潮 →「涡潮」；祝福 →「归还骨血」（先举杖，光点顺着水送到，才回血）；
##   召潮先举杖、水面翻起来半秒再爬出来；慌乱 →「维系」；弹都有起手（_pat_tell）
## 配合连段（≤4 段，结束两具一起破绽）：一幕 潮汐柱 → 搭档跃击 / 连斩 → 镜潮齐射；二幕 搭档横扫 / 连斩 → 潮汐柱 → 搭档吐息 / 迸发
extends "res://scripts/enemies/bosses/boss_base.gd"

const MC = preload("res://scripts/enemies/mid_cards.gd")

const MOVES := ["潮汐柱", "交错潮环", "统一", "接潮扇浪", "镜潮", "换位潮墙", "双螺潮"]
const TINT2 := Color(0.86, 1.1, 1.16)   # 第二幕常驻青色（docs/95 §8.2）


## 每帧（boss_ai._boss_ai 公共段之后）：ready = 本帧可以出招；mate = 接潮搭档（没有则 null）
func step(e: Dictionary, dt: float, dir: Vector2, dist: float, ready: bool, mate) -> void:
	# 慌乱（协调人 9/30 定 C，boss/bishop_panic，0 = 关）：搭档假死时停召潮、加速朝搭档靠拢，假死赛跑的 8 秒里能打到它
	# （原来它远程 300 站在自己召的杂兵后面，Ⅷ on_boss 0%）
	var panic: bool = Bal.v("boss/bishop_panic", 1.0) > 0.0 and mate != null and not mate.dead and mate.get("coma", false)
	_pair_body(e, "e_bishop")
	var p2: bool = _pair_p2(e)
	var cn: bool = BossPose.tidec(e)
	if p2 and not cn:
		_tint2(e, TINT2)
	_pair_spread(e, dt)
	# 第二幕换位 + 统一三角（取代原来的两体靠拢）
	if p2 and mate != null and not mate.dead and not panic and not mate.get("coma", false) and not e.get("coma", false):
		e.link_next_at = INF   # 二幕的「统一」由换位取代（boss_ai 公共段不再单放）
		if g.t >= float(e.get("swap_next", 0.0)) and e.get("wind", 0.0) <= 0.0 and e.stun <= 0.0 and float(e.get("break_t", 0.0)) <= 0.0:
			e.swap_next = g.t + Bal.v("boss/pair_swap_cd", 10.0)
			_swap(e, mate)
	elif float(e.get("link_next_at", 0.0)) == INF:
		e.link_next_at = g.t + 2.0   # 搭档假死 / 本体假死时恢复公共段的「统一」（假死赛跑那条连线）
	if panic:
		if not e.get("panic", false):
			e.panic_n = int(e.get("panic_n", 0)) + 1   # 遥测 panic_n
			if not cn:
				g.vfx.add_alert(e.pos + Vector2(0, -50), "慌乱", Color(1.0, 0.45, 0.8), 16)
			Sfx.play("bishop_panic", -4.8, 1.0, 0.0)   # 慌乱：结巴的吸气颤音
		e.ai = "melee"
		e.aggro = mate.pos
		e.haste = maxf(float(e.get("haste", 0.0)), 0.1)
	elif e.ai == "melee":
		e.ai = "ranged"
	e.panic = panic
	var live: bool = mate != null and not mate.dead and not mate.get("coma", false) and not e.get("coma", false)
	_act_check(e, p2)
	MC.step_shots(g, e, dt)
	if mate != null and not mate.dead:
		MC.step_shots(g, mate, dt)
	_mirror_step(e, mate)
	_ramp_step(e, mate)
	if cn:
		_later(e)
	if live and not panic:
		if cn:
			_pat_tell(e, mate)
		_pat_beat(e, mate)
	if MC.q_step(g, e, Callable(self, "_exec").bind(mate), p2):
		return
	if not ready:
		return
	var p = e.get("partner")
	# 配合连段（docs/170）：取代原来单放的潮汐柱 / 接潮扇浪；冷却与收招破绽时长走旋钮（10-27 测试台：破绽期输出目标 ≥25%）
	if live and not panic and _cd(e, "pair_combo", Bal.v("boss/tide_combo_cd2", 7.0) if p2 else Bal.v("boss/tide_combo_cd1", 7.5)):
		var m2: String = "跃击" if mate.type == "archon" else "连斩"
		if p2:
			MC.q_start(g, e, [{"actor": mate, "move": "横扫" if mate.type == "archon" else "连斩"}, {"actor": e, "move": "潮汐柱"},
				{"actor": mate, "move": "蚀潮吐息" if mate.type == "archon" else "迸发"}], Bal.v("boss/tide_brk2", 3.4), [mate])
		else:
			MC.q_start(g, e, [{"actor": e, "move": "潮汐柱"}, {"actor": mate, "move": m2}, {"actor": e, "move": "镜潮"}], Bal.v("boss/tide_brk1", 3.0), [mate])
	elif not live and _cd(e, "pillar", 7.0):
		_pillar(e, dir)
	elif cn and not live and not panic and _cd(e, "solo_fan", 4.0):   # 搭档没了：镜像那一半没人放，自己照样一把珊瑚枝
		pose(e, 0.3)
		e["solo_at"] = g.t + 0.3
	elif not cn and not live and not panic and _cd(e, "solo_ring", 8.0):
		# 搭档不在（倒下 / 假死赛跑之外的单体情形）：没有镜像，退回原来的交错潮环
		e.pattern_force = "交错潮环"
		g.bai.patterns.try_attack(e, dir, dist)
	elif p != null and not p.dead and not p.get("coma", false) and p.hp < p.maxhp * 0.9 and _cd(e, "bless", 10.0):
		if cn:   # 举杖半秒 → 光点顺着连着的那股水送过去 → 到了才回血
			e["bless_at"] = g.t + 0.5
			pose(e, 0.5, "", {"fx": signf(p.pos.x - e.pos.x), "hold": 0.5})
			return
		p.hp = minf(p.maxhp, p.hp + p.maxhp * 0.08)
		p.haste = 5.0
		BossPose.old(e, 0.5)
		pose(e, 0.0)
		# 敌方增益用敌方洋红（docs/48 ⑤：原来借用友方治疗十字和绿环，看着像我方在回血）
		g.fx.append({"kind": "ring", "pos": p.pos, "r": p.r * 2.0, "life": 0.5, "max": 0.5, "col": Color(1.0, 0.3, 0.72)})
		g.fx.append({"kind": "rays", "pos": p.pos, "life": 0.5, "max": 0.5, "col": Color(1.0, 0.3, 0.72)})
		g.vfx.add_alert(e.pos + Vector2(0, -50), "祝福", Color(1.0, 0.45, 0.8), 16)
		g.vfx.add_alert(p.pos + Vector2(0, -50), "加速", Color(1.0, 0.45, 0.8), 14)
		Sfx.play("pickup", -6.0, 0.8)
	elif cn and not panic and _cd(e, "summon", 14.0):
		var at: Array = []
		for k in 4:   # 前后错开，不是正四角
			at.append(e.pos + Vector2.from_angle(TAU * (float(k) + [0.0, 0.22, -0.16, 0.12][k]) / 4.0 + 0.4) * float([76, 98, 84, 110][k]))
		e["call_pts"] = at
		e["call_at"] = g.t + 0.5
		pose(e, 0.5)
		_tide_ev(e, "call", {"at": at, "dur": 0.5})
		Sfx.play("tentacle", -9.0, 0.6)
	elif not panic and _cd(e, "summon", 14.0):
		BossPose.old(e, 0.6)
		pose(e, 0.0)
		for k in 4:
			var sp: Vector2 = e.pos + Vector2.from_angle(TAU * k / 4.0) * 70.0
			g.spawner.spawn_enemy("bone" if k % 2 == 0 else "slider", sp)
			g.fx.append({"kind": "ring", "pos": sp, "r": 22.0, "life": 0.4, "max": 0.4, "col": Color(0.5, 0.9, 1.0)})
		g.vfx.add_alert(e.pos + Vector2(0, -50), "召潮", Color(0.5, 0.9, 1.0), 16)
		Sfx.play("tentacle", -6.0, 0.8)


## 举过杖之后才发生的事：归还骨血、召潮、单具时的一把弹。半路被打断（晕、倒下、破绽）就算了
func _later(e: Dictionary) -> void:
	var off: bool = e.stun > 0.0 or e.get("coma", false) or float(e.get("break_t", 0.0)) > 0.0
	var p = e.get("partner")
	if e.has("bless_at") and g.t >= float(e.bless_at):
		e.erase("bless_at")
		if not off and p is Dictionary and not p.dead and not p.get("coma", false):
			e["mend_at"] = g.t + 0.8
			_tide_ev(e, "mend", {"to": p})
			Sfx.play("pickup", -9.0, 0.6)
	if e.has("mend_at") and g.t >= float(e.mend_at):
		e.erase("mend_at")
		if p is Dictionary and not p.dead and not p.get("coma", false):
			p.hp = minf(p.maxhp, p.hp + p.maxhp * 0.08)
			p.haste = 5.0
			_tide_ev(p, "mended")
			Sfx.play("pickup", -6.0, 0.8)
	if e.has("call_at") and g.t >= float(e.call_at):
		e.erase("call_at")
		if not off:
			_tide_ev(e, "called")
			for k in e.call_pts.size():
				g.spawner.spawn_enemy("bone" if k % 2 == 0 else "stone", e.call_pts[k])
			Sfx.play("tentacle", -6.0, 0.8)
		e.erase("call_pts")
	if e.has("solo_at") and g.t >= float(e.solo_at):
		e.erase("solo_at")
		if not off:
			var a: float = (g.ppos - e.pos).angle()
			e.move_name = "镜潮"
			e.move_t = g.t
			_tide_ev(e, "fan", {"a": a})
			for k in 7:
				MC.shot(g, e, _muz(e, a + (float(k) - 3.0) * 0.2), a + (float(k) - 3.0) * 0.2, 120.0, 3, {"hold": 0.25, "mult": 0.4, "col": _shot_col(e), "grow": 0.25})


## 起手：弹还没出来，两具的身体先动（异体同心 = 领头那具先举、另一具 0.6 秒后照做；合潮 / 涡潮 = 杖往下搅、爪子抬起来；分潮 = 两具一起把水往上提）
func _pat_tell(e: Dictionary, mate: Dictionary) -> void:
	if e.stun > 0.0 or float(e.get("break_t", 0.0)) > 0.0 or mate.stun > 0.0 or float(mate.get("break_t", 0.0)) > 0.0 or e.age < 1.6:
		return
	var left: float = float(e.get("pat_beat", INF)) - g.t
	var n: int = int(e.get("beat_n", 0))
	var key: int = n + 100 * int(e.get("pat_act", 0))
	if left <= 0.0 or left >= 0.4 or int(e.get("told_beat", -1)) == key:
		return
	e["told_beat"] = key
	match int(e.pat_act) * 2 + n % 2:
		0:
			pose(e if int(n / 2.0) % 2 == 0 else mate, left)
		1:
			for o in [e, mate]:
				pose(o, left, "stir" if is_same(o, e) else ("slam" if o.type == "archon" else "burst"))
		2:
			for o in [e, mate]:
				o["plant_until"] = g.t + left + 0.6   # 水墙是在两具脚下之间提起来的，提着的时候都站住
				pose(o, left + 0.55, "" if is_same(o, e) else ("slam" if o.type == "archon" else "burst"), {"fx": signf(mate.pos.x - e.pos.x) * (1.0 if is_same(o, e) else -1.0)})
		3:
			for o in [e, mate]:
				pose(o, left, "stir" if is_same(o, e) else ("slash" if o.type == "archon" else "burst"), {"hold": 1.4})


## 弹从哪儿出来：蔑死体、斥亡体从尾扇边上甩出来（离身体中心 28），主教也是绕身一圈——两具离中心一样远，镜像才对得上
func _muz(o: Dictionary, a: float) -> Vector2:
	return o.pos + Vector2.from_angle(a) * 28.0


## 图鉴 / Boss 演练：直接进入第二幕
func setup_preview_phase2(e: Dictionary) -> void:
	e.gates_passed = maxi(1, int(e.get("gates_passed", 0)))
	if not BossPose.tidec(e):
		_tint2(e, TINT2)


func demo_moves(_e: Dictionary) -> Array:
	return MOVES


func force_move(e: Dictionary, name: String, dir: Vector2, dist: float) -> bool:
	match name:
		"潮汐柱":
			_pillar(e, dir)
			return true
		"交错潮环":
			e.pattern_force = name
			return g.bai.patterns.try_attack(e, dir, dist)
		"统一":
			var m = e.get("partner")
			if m == null or m.dead:
				return false
			g.bai.unite(e, m)
			return true
		"接潮扇浪":
			if not _pair_p2(e):
				return false
			_wave(e, dir, dist)
			return true
		"镜潮", "换位潮墙", "双螺潮":
			var m = e.get("partner")
			if m == null or m.dead:
				return false
			match name:
				"镜潮":
					_mirror_fan(e, m, dir)
				"换位潮墙":
					_link_wall(e, m)
				"双螺潮":
					e.spiral_t0 = g.t
					e.spiral_until = g.t + 1.6
					_spiral_pose(e, m)
			return true
	return false


## A · 潮汐柱（保留微调）：3 圈 r64 改为一条直线上等距三点——主控脚下 + 沿「主教 → 主控」方向前后各 110，同时锁定 1.1 秒；
## 侧向一步就全躲开（原来两个随机偏移圈读不出规律）；e.dmg × 1.1 法术 / 柱
## 11-26 水月加强（docs/418，359 §2.6 中期每幕 ≥1 招 ≥12% 屏）：3 圈 r64 间距 110 → 5 圈 r100 间距 170（约 12% 屏），仍是一条直线、侧向一步躲开
func _pillar(e: Dictionary, dir: Vector2) -> void:
	var n: int = int(Bal.v("boss/tide_pillar_n", 5))
	var spc: float = Bal.v("boss/tide_pillar_gap", 170.0)
	for k in n:
		var off: Vector2 = dir * spc * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
		_warn(e, "circle", 1.1, {"pos": g.ppos + off, "r": Bal.v("boss/tide_pillar_r", 100.0), "act": "pillar", "name": "潮汐柱" if k == 0 else "", "col": Color(0.4, 0.9, 1.0), "dmg": e.dmg * 1.1, "lock": k == 0, "skin": "mc_pillar"})


## 二幕「换位」（docs/142b §3.8）：两体连线（双端跟随 0.6 秒后锁定，Kanpelle 靛蓝光束）+ 各自连向主控的两条线，1.0 秒同时结算；
## 连线结算那一刻两具互换位置（telegraph tide_link 的 swap）。读法：别站两体之间、也别站在任一体与自己的连线上，往三角外斜走，换完重新选边
func _swap(e: Dictionary, mate: Dictionary) -> void:
	var sw := _warn(e, "line", 1.0, {"ang": (mate.pos - e.pos).angle(), "len": e.pos.distance_to(mate.pos), "wid": 24.0, "track": 0.6, "act": "tide_link", "name": "换位",
		"col": g.vfx.boss_color(e.type), "dmg": e.dmg * 0.47, "cancel_dead": true, "b_owner": mate, "lock": false, "swap": true, "kp": "bishop", "kp_k": 1.0, "skin": "mc_link"})
	for o in [e, mate]:   # 两具各自沉下去，换到对面再冒出来（world 画，判定不变）；带 kp 的预警会被缩短，按它真正结算的时刻算
		o["dive_at"] = g.t + float(sw.dur)
	if _ramp():
		e["swap_out"] = g.t + float(sw.dur) + 0.3
	# 各自连向主控的线 + 穿过主控、与两体连线平行的第 4 道（10-25 加密：原三角 3 道；×0.78）
	for src in [e, mate]:
		var v: Vector2 = g.ppos - src.pos
		_warn(e, "line", 1.0, {"pos": src.pos, "source": src, "aim_extend": true, "ang": v.angle(), "len": v.length() + 40.0, "wid": 20.0, "track": 0.4, "act": "shot", "name": "",
			"col": g.vfx.boss_color(src.type), "dmg": e.dmg * 0.39, "lock": false, "kp": "bishop", "kp_k": 1.0, "skin": "mc_link"})
	var pa: float = (mate.pos - e.pos).angle()
	# 11-26 水月加强（docs/418）：线宽 17 / 14 / 14 → 24 / 20 / 20，第 4 道 840 → 1100（换位合计约 11.5% → 16% 屏）
	_warn(e, "line", 1.15, {"pos": g.ppos - Vector2.from_angle(pa) * 550.0, "ang": pa, "len": 1100.0, "wid": 20.0, "track": 0.5, "track_center": true, "act": "shot", "name": "",
		"col": g.vfx.boss_color(e.type), "dmg": e.dmg * 0.39, "lock": false, "kp": "bishop", "kp_k": 1.0, "skin": "mc_link"})
	if not BossPose.tidec(e):
		g.vfx.add_alert(e.pos + Vector2(0, -50), "统一", Color(0.4, 0.9, 1.0), 16)


## D · 接潮扇浪（第二幕）：enemies.json patterns「接潮扇浪」（manual）——扇形 r260 半角 0.9，追踪 0.3 总 1.4；扇形本身一次 e.dmg × 0.9 + 7 发浪弹 320px/s
func _wave(e: Dictionary, dir: Vector2, dist: float) -> void:
	e.pattern_force = "接潮扇浪"
	g.bai.patterns.try_attack(e, dir, dist)


## 同步护盾（docs/142b §3.8）：血量比搭档低出门槛时受伤 × 0.4
func taken_mult(e: Dictionary) -> float:
	return _pair_shield(e)


## ---- 弹幕节拍（docs/170）
## 幕沿用现有卡点（_pair_p2）；进新幕时从 A 图案重新数拍，第一拍晚 1.6 秒
func _act_check(e: Dictionary, p2: bool) -> void:
	var act: int = 1 if p2 else 0
	if int(e.get("pat_act", -1)) != act:
		e.pat_act = act
		e.beat_n = 0
		e.pat_beat = g.t + (1.5 if act == 0 else 1.6)
		e.spiral_until = -1.0


## 连段一段：主教自己的招在这里，搭档的招转给搭档脚本 pair_move（返回占用秒数，放不出 -1）
func _exec(actor: Dictionary, move: String, mate) -> float:
	var dir: Vector2 = (g.ppos - actor.pos).normalized() if g.ppos.distance_to(actor.pos) > 1.0 else Vector2.RIGHT
	if actor.type == "bishop":
		match move:
			"潮汐柱":
				_pillar(actor, dir)
				return 1.1
			"镜潮":
				if mate == null or mate.dead:
					return -1.0
				_mirror_fan(actor, mate, dir)
				return 1.0
		return -1.0
	var h = g.bai.boss(actor.type)
	return h.pair_move(actor, move, dir) if h != null and h.has_method("pair_move") else -1.0


## 节拍（不占招式令牌，是这一幕的底色）；任一具破绽 / 眩晕时停。一幕：镜潮 / 交错潮环；二幕：换位潮墙 / 双螺潮
func _pat_beat(e: Dictionary, mate: Dictionary) -> void:
	for o in [e, mate]:
		if o.stun > 0.0 or float(o.get("break_t", 0.0)) > 0.0:
			return
	_spiral(e, mate)
	if g.t < float(e.get("pat_beat", INF)) or e.age < 2.0:
		return
	var n: int = int(e.get("beat_n", 0))
	var i: int = int(e.pat_act) * 2 + n % 2
	e.beat_n = n + 1
	match i:
		0:
			e.pat_beat = g.t + Bal.v("boss/tide_pat_mirror_cd", 2.6)
			var lead: Dictionary = e if int(n / 2.0) % 2 == 0 else mate
			var other: Dictionary = mate if is_same(lead, e) else e
			_mirror_fan(lead, other, (g.ppos - lead.pos).normalized())
		1:
			e.pat_beat = g.t + Bal.v("boss/tide_pat_ring_cd", 3.0) + (0.4 if _ramp() else 0.0)
			_twin_rings(e, mate)
		2:
			e.pat_beat = g.t + Bal.v("boss/tide_pat_wall_cd", 3.2)
			_link_wall(e, mate)
		3:
			e.pat_beat = g.t + 2.5
			e.spiral_t0 = g.t
			e.spiral_until = g.t + 1.6
			_spiral_pose(e, mate)


## 镜潮（一幕 A）：lead 朝队长放 5 向扇（出弹点离本体中心 28，两具一致才镜像得准）（间隔 0.2 弧度，120 px/s，中弹，0.25 秒显形）；0.6 秒后 other 放它的镜像（关于两体中垂线）
func _mirror_fan(lead: Dictionary, other: Dictionary, dir: Vector2) -> void:
	var angs: Array = []
	# 11-26 水月加强（docs/418）：5 → 7 向、中弹 → 重弹（tier 3，可见约 14，359 §2.6 中期大弹）
	for k in 7:
		var a: float = dir.angle() + (float(k) - 3.0) * 0.2
		angs.append(MC.mirror_ang(a, lead.pos, other.pos))
		MC.shot(g, lead, lead.pos + Vector2.from_angle(a) * 28.0, a, 120.0, 3, {"hold": 0.25, "mult": 0.4, "col": _shot_col(lead), "grow": 0.25})
	lead.mirror_q = {"at": g.t + 0.6, "src": other, "angs": angs}
	if BossPose.tidec(lead):
		_tide_ev(lead, "fan", {"a": dir.angle()})
		lead.mirror_q["a"] = MC.mirror_ang(dir.angle(), lead.pos, other.pos)
		pose(other, 0.6)
	lead.move_name = "镜潮"
	lead.move_t = g.t


## 镜像那一半的延迟发射（主教每帧查两具）
func _mirror_step(e: Dictionary, mate) -> void:
	for o in [e, mate]:
		if o == null or o.dead:
			continue
		var q = o.get("mirror_q")
		if not (q is Dictionary) or g.t < float(q.at):
			continue
		o.erase("mirror_q")
		var src: Dictionary = q.src
		if src.dead or src.get("coma", false):
			continue
		if q.has("a"):
			_tide_ev(src, "fan", {"a": float(q.a)})
		for a in q.angs:
			MC.shot(g, src, src.pos + Vector2.from_angle(float(a)) * 28.0, float(a), 120.0, 3, {"hold": 0.25, "mult": 0.4, "col": _shot_col(src), "grow": 0.25})


## 交错潮环（一幕 B）：两具同时放 16 向小弹环（90 px/s），主教的每秒左转 0.35 弧度、搭档的右转（2.2 秒后不再转），两环交出菱形格
func _twin_rings(e: Dictionary, mate: Dictionary) -> void:
	var base: float = (mate.pos - e.pos).angle()
	var cn: bool = BossPose.tidec(e)
	for o in [e, mate]:
		if cn:   # 两圈水各走一半路，在中间撞上
			_tide_ev(o, "twin", {"mid": e.pos.lerp(mate.pos, 0.5) + Vector2(0, 24), "after": 0.42} if is_same(o, e) and e.pos.distance_to(mate.pos) < 420.0 else {})
		var sgn: float = 1.0 if is_same(o, e) else -1.0
		var ob: float = MC.mirror_ang(base, e.pos, mate.pos) if is_same(o, mate) else base
		var n: int = 14 if _ramp() else 20   # 11-26 水月加强：16 → 20 向；12-25 收到 14，第一幕不能比第二幕还密（docs/448 §24.5）
		for k in n:
			var a: float = ob + TAU * k / float(n) + PI / float(n) * float(int(e.beat_n) % 2)
			var out: float = float([0, 18, 7, 25, 12][k % 5]) if cn else 0.0   # 前后错开：一圈浪头，不是一串珠子
			MC.shot(g, o, o.pos + Vector2.from_angle(a) * (float(o.r) + 4.0 + out), a, 90.0, 0, {"hold": 0.2, "mult": 0.4, "col": _shot_col(o), "turn": 0.35 * sgn, "turn_until": 2.2, "life": 4.5})
	e.move_name = "交错潮环"
	e.move_t = g.t


## 换位潮墙（二幕 A）：两体连线上等距 10 点，逐拍隔点取 5 点；每点显形一对弹（0.6 秒），各向连线两侧推开（60 → 115 px/s），颜色取近的那具
## 12-25：再来一道余浪（0.9 秒后，两具再提一次水；弹落在头一道的空档里，换成重弹）（boss/tide_ramp）
func _link_wall(e: Dictionary, mate: Dictionary, again := false) -> void:
	var ramp: bool = _ramp()
	if ramp and not again:
		e["wall2_at"] = g.t + 0.9
		for o in [e, mate]:
			o["plant_until"] = maxf(float(o.get("plant_until", 0.0)), g.t + 1.55)
	var a: Vector2 = e.pos
	var b: Vector2 = mate.pos
	if ramp and a.distance_to(b) < 300.0:   # 两具贴得近：水从两边脚下漫出去，墙不短于 300，弹不挤成一团
		var u: Vector2 = (b - a).normalized() if a.distance_to(b) > 8.0 else (g.ppos - a).normalized().orthogonal()
		var c: Vector2 = a.lerp(b, 0.5)
		a = c - u * 150.0
		b = c + u * 150.0
	var nrm: Vector2 = (b - a).normalized().orthogonal()
	var cn: bool = BossPose.tidec(e)
	_tide_ev(e, "wall", {"a": a + Vector2(0, 14), "b": b + Vector2(0, 14)})
	var top := 10
	for k in range(1, top + 1):
		if (k + int(e.get("beat_n", 0)) + (1 if again else 0)) % 2 == 0:
			continue
		var at: Vector2 = a.lerp(b, (float(k) + (float([0.0, 0.3, -0.25, 0.15, -0.35][int(k / 2.0) % 5]) if cn else 0.0)) / float(top + 1))
		var src: Dictionary = e if k <= top / 2 else mate
		for s in [1.0, -1.0]:
			MC.shot(g, src, at, (nrm * s).angle(), 60.0, 3 if again else 1, {"hold": 0.6, "mult": 0.4, "col": _shot_col(src), "acc": 70.0, "vmax": 115.0, "life": 5.0 if ramp else 4.0})   # 5 秒：飞得到场边，不在半路没掉
	e.move_name = "换位潮墙"
	e.move_t = g.t


## 双螺潮起手：两具都摆出招姿态（docs/429 第 6 项 A③；pose 只有画面读，出弹时刻不变）
func _spiral_pose(e: Dictionary, mate) -> void:
	if BossPose.tidec(e):   # 身体在 _pat_tell 里先举好了
		for b in [e, mate]:
			_tide_ev(b, "whirl", {"s": 1.0 if is_same(b, e) else -1.0})
		return
	for b in [e, mate]:
		if b is Dictionary and not b.dead and float(b.get("pose", 0.0)) <= 0.0:
			BossPose.old(b, 0.5)
			pose(b, 0.0, "", {"hold": 1.4})   # 弹臂放 1.6 秒，手一直伸着


## 双螺潮（二幕 B）：放的 1.6 秒里每 0.24 秒两具各出两臂小弹（100 px/s），主教的臂每秒转 +1.1 弧度、搭档的是它的镜像
func _spiral(e: Dictionary, mate: Dictionary) -> void:
	if g.t >= float(e.get("spiral_until", -1.0)) or g.t < float(e.get("spiral_next", -1.0)):
		return
	e.spiral_next = g.t + 0.24
	var t: float = g.t - float(e.get("spiral_t0", 0.0))
	var base: float = (mate.pos - e.pos).angle()
	for o in [e, mate]:
		var a0: float = base + 1.1 * t if is_same(o, e) else MC.mirror_ang(base + 1.1 * t, e.pos, mate.pos)
		var arms: int = 3 if _ramp() else 2
		for arm in arms:
			var a: float = a0 + TAU * arm / float(arms)
			MC.shot(g, o, o.pos + Vector2.from_angle(a) * (float(o.r) + 4.0), a, 100.0, 0, {"mult": 0.4, "col": _shot_col(o), "life": 5.0 if arms == 3 else 4.0})


## 二幕比一幕难（用户 12-24「每个阶段都更难」）：原来二幕的弹只有一幕的四成，补在有来由的地方——余浪、第三条涡臂、换位时从水里冒出来溅开的一圈
func _ramp() -> bool:
	return Bal.v("boss/tide_ramp", 1.0) > 0.0


func _ramp_step(e: Dictionary, mate) -> void:
	var live: bool = mate is Dictionary and not mate.dead and not mate.get("coma", false) and not e.get("coma", false)
	if e.has("wall2_at") and g.t >= float(e.wall2_at):
		e.erase("wall2_at")
		if live and e.stun <= 0.0 and mate.stun <= 0.0 and float(e.get("break_t", 0.0)) <= 0.0:
			if BossPose.tidec(e):
				for o in [e, mate]:
					pose(o, 0.55, "" if is_same(o, e) else ("slam" if o.type == "archon" else "burst"))
			_link_wall(e, mate, true)
	if _ramp() and float(e.get("spiral_until", -1.0)) > 0.0 and g.t >= float(e.spiral_until):   # 水涡散掉的那一下：剩下的水往外甩一圈
		e.spiral_until = -1.0
		if live and float(e.get("break_t", 0.0)) <= 0.0:
			for o in [e, mate]:
				_tide_ev(o, "burst_out")
				_splash(o, 5, 104.0)
	if e.has("swap_out") and g.t >= float(e.swap_out):
		e.erase("swap_out")
		if live:
			for o in [e, mate]:
				_tide_ev(o, "burst_out")
				_splash(o, 6, 92.0)


## 溅开的一圈重弹：颗数少、前后错开，正对着人的地方留空（多了，贴身打的人就没有喘气的空当，tests/mid_boss_test 的低压占比）
func _splash(o: Dictionary, n: int, spd: float) -> void:
	var h: float = (g.ppos - o.pos).angle()
	for k in n:
		var a: float = h + TAU * (float(k) + 0.5) / float(n)
		MC.shot(g, o, o.pos + Vector2.from_angle(a) * (float(o.r) + float([2, 12, 6][k % 3])), a, spd, 3, {"hold": 0.12, "mult": 0.4, "col": _shot_col(o), "life": 5.0})


## 弹体本色：各具专属色提亮（主教靛蓝太暗，各分量压到下限以上）
func _shot_col(o: Dictionary) -> Color:
	var c: Color = g.vfx.boss_color(o.type)
	if BossPose.tidec(o):
		return c
	return Color(maxf(c.r, 0.42), maxf(c.g, 0.5), maxf(c.b, 0.6))

## 猎潮的骑士（结局二同伴，docs/18 §2）：不占援护位；跟在水月侧后方，每 4 秒对 320 内目标冲锋→刺击；
## 有生命（固定 600，不随时间涨），会被接触与弹幕伤害，50% 的近战敌人把他当目标；血量 <30% 退到水月身后 3 秒（2026-09-27 协调人定）。
## 道中阵亡 → 退行的罗辛南特 (223)，结局回退，并立即生成敌对精英骑士。
## 终局（2026-10-14 用户定）：结局为骑士时 9:00 起走向黑潮中心（game.gd 每帧调 tick_final），到达即「入潮」消失（0.6 秒沉入，
## 走向中心及入潮期间无敌；之后不出手、不拉仇恨、不吃治疗；HUD 骑士格变灰「已入潮」）；10:00 spawner 调 take_over，Boss 从黑潮中心出现。
## 9:00 的提醒只由 endings.tick_final_warning 的终局预告播一次，这里不再重复播「走向黑潮中心」。
extends RefCounted

const D = preload("res://scripts/data.gd")
const UI = preload("res://scripts/ui.gd")
const A = preload("res://scripts/art.gd")
const BossPose = preload("res://scripts/render/boss_pose.gd")
const FD = preload("res://scripts/render/frame_dst.gd")

const R := 17.0            # 2026-09-27 画面缩到 0.7 后判定跟着缩一点（22 → 17，Boss与怪物建议 0.75–0.8）；冲锋命中半径按 R 算，同比变小
const FOLLOW_SPD := 6.0
const CHARGE_RANGE := 320.0
const CHARGE_CD := 4.0
const CHARGE_WIND := 0.3
const CHARGE_T := 0.42
const CHARGE_SPD := 760.0
const STAB_T := 0.4
const STAB_HIT_T := 0.2      # 第 3 帧（零基 2）命中
const FROST_T := 1.2
const WALK_AT := 540.0       # 终局：9:00 起走向黑潮中心（2026-10-14 用户定，原 9:45）
const WALK_SPD := 110.0
const SINK_T := 1.0          # 入潮演出时长：水面翻涌、整个人沉下去（制作人 10-14：0.6 → 1.0，镜头一瞥 0.35 秒到位后还能看到沉入主体段）
## 画面（12-28，docs/448 §17.8；用户「为什么最后的骑士还是老特效」）：身子是终局那位徒步造型的小一号 e_donqm（和队长差不多高，2026-09-27 用户反馈过大了挡视线），
## 水、霜、雾由 mech/knight_canon.gd 画。这里只在出手的那一刻记一笔 cues，画的那边看完就清；没人画（无界面跑）时攒到 24 条就不再记
const BODY := "e_donqm"
var cues: Array = []           # [hit / stab / sink / fall / leave, 在哪, 朝哪, 几时]

var g
var alive := false
var pos := Vector2.ZERO
var hp := 600.0
var maxhp := 600.0
var face := 1.0
var state := "idle"           # idle / wind / charge / stab / retreat / walk
var cd := 2.0
var st := 0.0                 # 当前状态计时
var retreat_t := 0.0
var dash_dir := Vector2.RIGHT
var dash_hit: Dictionary = {}  # 冲锋中已命中的敌人 id
var hit_cd: Dictionary = {}    # 敌人 id -> 下次可造成接触伤害的时间
var flash := 0.0
var mv := 0.0
var mt := 0.0
var walk_to := Vector2.INF     # 终局：走向黑潮中心
var arrived := false
var walked := false            # 终局：已经开始走向黑潮中心（一次性，防止别的状态把 walk 改回去后重复触发）
var submerged := false         # 已入潮：作为队友消失，等 10:00 以 Boss 身份从黑潮中心出现（knight_alive 仍为 true，结局二照常判定）
var vanish_pos := Vector2.INF  # 入潮的位置（黑潮未启动时 10:00 Boss 从这里出现）
var fallen := false            # 道中阵亡过（退行）
var low_armed := true          # 低血撤退每个"低血阶段"只触发一次，回到 45% 以上再重新武装


func _init(game) -> void:
	g = game


## 获得「海潮的气息」：骑士从画面外奔来
func spawn() -> void:
	alive = true
	fallen = false
	maxhp = 600.0   # 2026-09-27：原 900 起、随时间涨到 1350，改为固定 600
	hp = maxhp
	pos = g.ppos + Vector2(-g.facing * 520.0, 40.0)
	state = "idle"
	cd = 1.5
	walk_to = Vector2.INF
	arrived = false
	walked = false
	submerged = false
	vanish_pos = Vector2.INF
	gone = ""
	g.knight_alive = true
	g._pf_q.append(["res", "e_donq"])   # 水和冰的小件、他倒下后那只精英的动作：趁他跑过来时一张张读好，不在出招那一帧卡
	for n in ["e_donqe_dash", "e_donqe_throw"]:
		g._pf_q.append(["strip", n])


## 骑士离队（选了深蓝之心）：无法接受海嗣的气息
func leave() -> void:
	if not alive:
		return
	alive = false
	g.knight_alive = false
	leave_t = g.t   # 就地离开（11-02 用户「突然向上飞走」排查）：海雾合上来，雾散了人就不在了
	gone = "leave"
	_cue("leave", foot(), Vector2.RIGHT)
	g.vfx.show_banner("骑士无法接受海嗣的气息 —— 他离开了")
	if not g.rfx.has_relic("rocinante"):
		g.progression.gain_relic("223", "knight")


## 道中阵亡：退行为罗辛南特
func die() -> void:
	if not alive or state in ["walk", "sink"]:
		return
	if g.mode == g.Mode.BALANCE:
		print("KNIGHT died t=%d hp_max=%d" % [int(g.t), int(maxhp)])
	alive = false
	fallen = true
	g.knight_alive = false
	leave_t = g.t   # 佝下去，没进水里；敌对的那只从同一片水里骑着马出来（knight_canon._arrive）
	gone = "fall"
	_cue("fall", foot(), Vector2.RIGHT)
	g.vfx.show_banner("骑士倒下了 —— 罗辛南特退行，黑潮中出现了敌对的骑士")
	Sfx.play("boom", -2.0, 0.8, 0.0)
	g.vfx.shake_screen(0.8)
	if D.ENEMIES.has("knight"):
		D.ENEMIES.knight.no_spawn = false
		g.spawner.spawn_enemy("knight", pos)
	if not g.rfx.has_relic("rocinante"):
		g.progression.gain_relic("223", "knight")


## 终局每帧（game.gd 调，结局为骑士时）：9:00 起走向黑潮中心。黑潮已启动 → 目标每帧跟着圈心（收缩期圈心会动）；
## 黑潮未启动 → 开始走时取队长前方 220，之后不再改。横幅由 endings.tick_final_warning 的终局预告负责（只播一次）。
func tick_final() -> void:
	if not alive or g.ending != "knight" or g.t < WALK_AT or state == "sink":
		return
	if g.zone_state != 0:
		walk_to_center(g.zone_c)
	elif not walked:
		walk_to_center(g.ppos + Vector2(0, -220))


## 终局：走向黑潮中心（已在走 → 只更新目标）
func walk_to_center(target: Vector2) -> void:
	if not alive or state == "sink":
		return
	walk_to = target
	if state != "walk":
		state = "walk"
		walked = true
		retreat_t = 0.0
		dash_hit.clear()


## 到达黑潮中心：入潮演出（SINK_T 秒），之后 _submerge 消失
func _arrive() -> void:
	arrived = true
	state = "sink"
	st = 0.0
	vanish_pos = pos
	g.camera_glance(pos)   # 镜头一瞥黑潮中心（用户 10-14：圈心通常在屏幕外，让玩家看见入潮；只动镜头）
	_cue("sink", foot(), Vector2.RIGHT)
	Sfx.play("knight_frost", -6.0, 0.8, 0.0)


## 入潮：作为队友消失。不再被打、不出手、不拉仇恨、不吃治疗；HUD 骑士格变灰。
## knight_alive 保持 true：结局二的 requires 仍成立，10:00 由 spawner 调 take_over 在黑潮中心重生为 Boss
func _submerge() -> void:
	alive = false
	submerged = true
	state = "idle"
	g.vfx.show_banner("骑士没入了黑潮中心 —— 10:00 最后的骑士将在那里出现")


## 10:00：重生为 Boss，返回 Boss 的出现位置：黑潮中心（黑潮未启动时用入潮的位置；还没走到就在原地）。
## 登场的水由 knight_canon._arrive 画，横幅在 spawner
func take_over() -> Vector2:
	var p: Vector2 = pos
	if alive:
		alive = false
		vanish_pos = pos
	else:
		p = vanish_pos if vanish_pos != Vector2.INF else pos
	if g.zone_state != 0:
		p = g.zone_c
	submerged = false
	state = "idle"
	# knight_alive 保持 true：结局判定（requires flag）在 Boss 战期间不能回退
	g.vfx.shake_screen(1.2)
	return p


func update(dt: float) -> void:
	if not alive:
		return
	flash -= dt
	mt += dt
	var prev: Vector2 = pos
	# 伤害随时间成长（与敌人生命曲线同步），再乘援护倍率
	var lvm: float = g.ally_mult * (1.0 + minf(g.t, 480.0) / 120.0 + maxf(g.t - 480.0, 0.0) / 300.0)
	match state:
		"walk":
			var d: Vector2 = walk_to - pos
			if d.length() > 6.0:
				pos += d.normalized() * minf(WALK_SPD * dt, d.length())
				face = signf(d.x) if absf(d.x) > 1.0 else face
			else:
				_arrive()
		"sink":
			st += dt
			if st >= SINK_T:
				_submerge()
				return
		"retreat":
			retreat_t -= dt
			var slot: Vector2 = g.ppos + Vector2(-g.facing * 44.0, 30.0)
			pos = pos.lerp(slot, minf(1.0, dt * FOLLOW_SPD))
			hp = minf(maxhp, hp + maxhp * 0.012 * dt)
			if retreat_t <= 0.0 or hp > maxhp * 0.45:
				state = "idle"
				cd = 1.0
				low_armed = false
		"idle":
			var slot: Vector2 = g.ppos + Vector2(-g.facing * 66.0, 26.0)
			pos = pos.lerp(slot, minf(1.0, dt * FOLLOW_SPD))
			if absf(g.ppos.x - pos.x) > 8.0:
				face = signf(g.ppos.x - pos.x)
			cd -= dt
			if cd <= 0.0 and not (g.ult != null and g.ult.mute_atk()):   # 终结技期间不出击（ult/mute_atk）
				var tgt: Dictionary = _target()
				if tgt.is_empty():
					cd = 0.3
				else:
					state = "wind"
					st = 0.0
					dash_dir = (tgt.pos - pos).normalized()
					face = signf(dash_dir.x) if absf(dash_dir.x) > 0.05 else face
					dash_hit.clear()
		"wind":
			st += dt
			if st >= CHARGE_WIND:
				state = "charge"
				st = 0.0
				Sfx.play("swing", -6.0, 0.6)
		"charge":
			st += dt
			pos += dash_dir * CHARGE_SPD * dt
			if g.zone_state != 0 and pos.distance_to(g.zone_c) > g.zone_r - 20.0:
				st = CHARGE_T
			for j in g.enemies_sys.query(pos, 60.0):
				var e: Dictionary = g.enemies[j]
				if e.dead or e.chest or dash_hit.has(e.id) or e.pos.distance_to(pos) > e.r + R + 6.0:
					continue
				dash_hit[e.id] = true
				g.combat.damage(e, 45.0 * lvm * g.dmg_mult, g.combat.make_hit("骑士", ["ally", "charge"]))
				if not e.dead:
					g.enemies_sys.apply_kb(e, dash_dir * 260.0)
				_cue("hit", e.pos, dash_dir)   # 冲锋撞到的每个敌人都有冲击
			if st >= CHARGE_T:
				state = "stab"
				st = 0.0
				dash_hit.clear()
		"stab":
			st += dt
			if st >= STAB_HIT_T and not dash_hit.has(-1):
				dash_hit[-1] = true
				var ang: float = dash_dir.angle()
				var nd: float = 110.0
				for j in g.enemies_sys.query(pos, 110.0):
					var ne: Dictionary = g.enemies[j]
					if ne.dead or ne.chest:
						continue
					var dd: float = ne.pos.distance_to(pos)
					if dd < nd:
						nd = dd
						ang = (ne.pos - pos).angle()
				face = signf(cos(ang)) if absf(cos(ang)) > 0.05 else face
				stab_at = g.t
				_cue("stab", pos, Vector2.from_angle(ang))   # 往前推的一道水，扇面就是打得到的范围（半角 0.9、半径 92）
				for e in g.enemies_sys.arc_hit(pos, ang, 0.9, 92.0):
					if e.chest:
						continue
					g.combat.damage(e, 60.0 * lvm * g.dmg_mult, g.combat.make_hit("骑士", ["ally", "stab"]))
					if not e.dead:
						g.enemies_sys.add_cc(e, -INF, FROST_T, "cold")
				Sfx.play("swing", -4.0, 0.9)
			if st >= STAB_T:
				state = "idle"
				cd = CHARGE_CD
				dash_hit.clear()
	# 跟随、撤退、冲锋都约束位置；仅结束冲锋计时不能撤销本帧越界的位移。
	if g.zone_state != 0:
		# 整幅最远顶角而非半宽，圈顶也能容纳贴底立绘和描边。余量是换图前那张画布的（判定口径，不跟着图变）
		var margin: float = (Vector2(48.0, 80.0) * g.PX * 0.7 + Vector2(2.0, 2.0)).length()
		var limit := maxf(0.0, g.zone_r - margin)
		var off: Vector2 = pos - g.zone_c
		if off.length_squared() > limit * limit:
			pos = g.zone_c + off.normalized() * limit
	# 移动量（帧条选择用）
	var vel: Vector2 = (pos - prev) / maxf(dt, 0.0001)
	mv = lerpf(mv, vel.length(), clampf(dt * 10.0, 0.0, 1.0))
	if state in ["walk", "sink"]:
		return   # 终局入潮期间无敌，不拉仇恨，也不替队长挡掉弹幕。
	# 仇恨：50% 的近战敌人把骑士当目标（按 id 固定，避免来回摇摆；2026-09-27 原 30%）。走向黑潮中心时不再拉仇恨，
	# 入潮期间已在上方退出。
	if state != "walk":
		for j in g.enemies_sys.query(pos, 420.0):
			var e: Dictionary = g.enemies[j]
			if e.dead or e.chest or e.boss or e.ai != "melee" or e.id % 10 >= 5:
				continue
			e.aggro = pos
	# 接触伤害（每个敌人 1 秒一次）
	for j in g.enemies_sys.query(pos, 80.0):
		var e: Dictionary = g.enemies[j]
		if e.dead or e.chest or e.dmg <= 0.0 or e.ai != "melee" or e.get("coma", false) or e.get("under", false):
			continue
		# 只有把他当目标的那 30%（以及精英 / Boss）会伤到他；路过的杂兵不打他
		if not (e.boss or e.elite or e.id % 10 < 3):
			continue
		if e.pos.distance_to(pos) > e.r + R and not (e.boss and e.pos.distance_to(pos) > e.r + R + 10.0):
			continue
		if g.t < hit_cd.get(e.id, 0.0):
			continue
		hit_cd[e.id] = g.t + 1.0
		_hurt(e.dmg * 0.4)
	# 弹幕
	for b in g.ebullets:
		if b.life <= 0.0:
			continue
		if b.pos.distance_to(pos + Vector2(0, -20)) < b.r + 16.0:
			b.life = 0.0
			b["_die"] = "block"   # 消失原因（只给画面，render/bullet_fx.gd）
			_hurt(b.dmg * 0.6)
	if hp <= 0.0:
		die()
		return
	hp = minf(maxhp, hp + maxhp * 0.005 * dt)
	if hp > maxhp * 0.45:
		low_armed = true
	if state in ["idle", "wind"] and hp < maxhp * 0.3 and low_armed:
		state = "retreat"
		retreat_t = 3.0   # 2026-09-27 原 6 秒
		g.vfx.add_text(pos + Vector2(0, -60), "骑士退到了你身后", Color(0.7, 0.85, 1.0), 14)


func _hurt(v: float) -> void:
	if not alive or state in ["walk", "sink"]:
		return
	hp -= v
	flash = 0.1


func heal(v: float) -> void:
	if alive:
		hp = minf(maxhp, hp + v)


func _target() -> Dictionary:
	var best: Dictionary = {}
	var bd: float = CHARGE_RANGE
	for j in g.enemies_sys.query(pos, CHARGE_RANGE):
		var e: Dictionary = g.enemies[j]
		if e.dead or e.chest or e.get("under", false) or e.get("coma", false):
			continue
		var d: float = e.pos.distance_to(pos)
		if d < bd and d > 40.0:
			bd = d
			best = e
	return best


const GONE_T := {"leave": 0.45, "fall": 0.55}   # 离队 / 倒下以后还画多久（纯画面）
var gone := ""
var leave_t := -1.0
var stab_at := -9.0            # 上一下刺出去是几时：收势接着放完


## 不在队了、人还没消失的那一会儿（world 照常把他排进绘制顺序）
func leaving() -> bool:
	return not alive and gone != "" and g.t - leave_t < float(GONE_T[gone])


## 脚踩在哪（世界坐标）
func foot() -> Vector2:
	return pos + Vector2(0, 18)


func _cue(kind: String, p: Vector2, d: Vector2) -> void:
	if cues.size() < 24:
		cues.append([kind, p, d, g.t])


## 这一刻画哪一帧。出手帧对着判定那一刻：冲出去的一刻枪正好递到头，一路端着；刺的那一下先收回来再递出去
func pose_now() -> Dictionary:
	var t: float = g.t
	var th: Dictionary = BossPose.line(BODY + "_thrust")
	var kn: Dictionary = BossPose.line(BODY + "_kneel")
	var o := {}
	if not alive:
		o = BossPose.pick(kn, {"rel": leave_t, "t0": leave_t, "hold": 9.0}, t) if gone == "fall" else {}
	else:
		match state:
			"wind":
				o = BossPose.pick(th, {"rel": t + CHARGE_WIND - st, "t0": t - st}, t)
			"charge":
				o = BossPose.pick(th, {"rel": t - st, "t0": t - st, "hold": 9.0}, t)
			"stab":
				if st < STAB_HIT_T:
					o = BossPose.pick(th, {"rel": t + STAB_HIT_T - st, "t0": t - st}, t)
				else:
					o = BossPose.pick(th, {"rel": t - st + STAB_HIT_T, "t0": t, "hold": 0.2}, t)
			"idle":
				if mv < 60.0 and t - stab_at < 1.0:
					o = BossPose.pick(th, {"rel": stab_at, "t0": stab_at, "hold": 0.2}, t)
			"retreat":
				if mv < 40.0:   # 退到身后喘口气：佝着，肩膀一起一伏
					o = BossPose.pick(kn, {"rel": t - 3.0 + retreat_t, "t0": t, "hold": 9.0}, t)
	if o.is_empty():
		var n: String = BODY + "_move" if alive and mv > 40.0 else BODY
		o = {"name": n, "frames": A.enemy_frames(n, 8)}
		o["frame"] = int((mt if mv > 40.0 else t) * A.enemy_loop_fps(n, 5.0)) % int(o.frames)
		if flash > 0.0 and state != "sink" and g.tex.get(BODY + "_wound") != null:
			o = {"name": BODY + "_wound", "frames": 1, "frame": 0}
	return o


## 没进水里多少（0 = 站着，1 = 全没了）
func _sunk() -> float:
	if not alive:
		var u: float = g.t - leave_t
		return clampf((u - 0.12) / 0.3, 0.0, 1.0) if gone == "leave" else clampf((u - 0.2) / 0.32, 0.0, 1.0)
	return clampf((st - 0.15) / (SINK_T - 0.3), 0.0, 1.0) if state == "sink" else 0.0


## 画一格：脚底对准 at，沉下去的那一截按美术像素从脚往上截掉
func _blit(ci: CanvasItem, tx: Texture2D, o: Dictionary, at: Vector2, k: float, col: Color) -> void:
	var den: float = A.hires_of(tx)
	var fw: int = tx.get_width() / int(o.frames)
	var fh: float = tx.get_height()
	var anc: Vector2 = A.enemy_pixel_anchor(o.name, Vector2(0.5, 0.94))
	var row: float = roundf(fh * anc.y)
	if k > 0.0:
		fh = row - floorf(row * k / den) * den
		if fh <= 0.0:
			return
		anc.y = 1.0
	else:
		anc.y = row / fh
	FD.blit(ci, tx, FD.src(fw, int(fh), int(o.frames), int(o.frame)), at, Vector2(fw, fh) * g.PX / den, anc, face < 0.0, col)


func draw(mask: CanvasItem = null) -> void:
	if not alive and (mask != null or not leaving()):
		return
	var o: Dictionary = pose_now()
	var tx: Texture2D = g.tex.get(o.name)
	if tx == null:
		return
	var at: Vector2 = foot() + g.draw_off
	var k: float = _sunk()
	# 保色遮罩复用同一动画选帧与脚底，只画身体，不重复触发残影或血条。
	if mask != null:
		_blit(mask, tx, o, at, k, Color.WHITE)
		return
	var ci: CanvasItem = g.wcv
	var wh: Texture2D = g.tex.get(str(o.name) + "_white")
	if wh != null and k <= 0.0:
		if state == "charge":   # 残影：深水 → 浅水，越近越清楚（同终局那位）
			for q in [[40.0, 0.24, Color8(86, 152, 182)], [23.0, 0.38, Color8(146, 198, 218)], [10.0, 0.5, Color8(208, 234, 244)]]:
				if st * CHARGE_SPD > float(q[0]):
					_blit(ci, wh, o, at - dash_dir * float(q[0]), 0.0, Color(q[2], q[1]))
		elif Cfg.outline:
			for d in [Vector2(g.PX, 0), Vector2(-g.PX, 0), Vector2(0, g.PX), Vector2(0, -g.PX)]:
				_blit(ci, wh, o, at + d, 0.0, RIM)
	_blit(ci, tx, o, at, k, Color(1.5, 1.5, 1.55) if flash > 0.0 else Color.WHITE)
	if k > 0.0 or not alive or state in ["walk", "sink"]:
		return
	# 血条
	var w := 40.0
	var top: Vector2 = (at + Vector2(-w / 2.0, -98.0)).round()
	ci.draw_rect(Rect2(top, Vector2(w, 4)), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(top, Vector2(w * clampf(hp / maxhp, 0.0, 1.0), 4)), Color(0.6, 0.85, 1.0))


const RIM := Color(0.85, 1.6, 2.1, 0.22)   # 我方的一圈淡青边


## HUD：援护栏右侧的骑士格（不占 3 个援护位）
## 已入潮（submerged）：格子不删，整格变灰，标「已入潮」——结局二仍按「骑士在」判定
## HUD 圆头像：待机第 0 帧里头和肩那一块（枪很长，整只塞进圈里人就看不清了）
func _hud_src(at: Texture2D) -> Rect2:
	var fw: float = float(at.get_width()) / A.enemy_frames(BODY, 8)
	var h: float = minf(at.get_height(), fw) * 0.5
	var x: float = fw * A.enemy_pixel_anchor(BODY, Vector2(0.45, 0.94)).x
	return Rect2(roundf(x - h * 0.5), 0.0, h, h)


func draw_hud(hud: CanvasItem, c: Vector2) -> void:
	if not alive and not submerged:
		return
	var font: Font = g.font
	var grey := Color(0.45, 0.5, 0.56)
	var acol := grey if submerged else Color(0.6, 0.85, 1.0)
	UI.ring(hud, c, 21.0, 1.0 if submerged else clampf(hp / maxhp, 0.0, 1.0), acol, false, submerged)
	var at: Texture2D = g.tex.get(BODY)
	if at != null:
		var src: Rect2 = _hud_src(at)
		var mod := Color(0.4, 0.42, 0.46, 0.75) if submerged else Color.WHITE
		hud.draw_texture_rect_region(at, Rect2((c - Vector2(15, 15)).round(), Vector2(30, 30)), src, mod)
	UI.text(hud, font, c + Vector2(-30, 36), "骑士", 11, grey if submerged else UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 60, 2)
	if submerged:
		UI.text(hud, font, c + Vector2(-30, -40), "已入潮", 10, grey, HORIZONTAL_ALIGNMENT_CENTER, 60, 2)
	elif state == "retreat":
		UI.text(hud, font, c + Vector2(-30, -40), "撤退", 10, Color(1.0, 0.7, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 60, 2)

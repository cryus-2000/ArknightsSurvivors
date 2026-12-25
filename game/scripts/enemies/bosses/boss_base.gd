## Boss 行为脚本基类（docs/55 §6，10-10）：每只 Boss 一个 scripts/enemies/bosses/<type>.gd，继承本类、覆写 step()；
## 多个 type 共用一份脚本时在 enemies.json 写同一个 "script"（圣徒 iberia / carmen → saint.gd；docs/126 A3）。
## 状态全部还在敌人字典 e 上（docs/39：敌人用字典），脚本本身无状态，所以同一只 Boss 的多个实例共用一个脚本对象。
## 预警管线在 enemies/telegraph.gd（g.tele，docs/101 B2）；招式冷却 _cd、远程迫近 _close_in、招式令牌都留在 boss_ai.gd，这里只转发。
extends RefCounted

const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")
const BossPose = preload("res://scripts/render/boss_pose.gd")

var g  # Game (Node2D)


func _init(game) -> void:
	g = game


## 点名一个出招动作（纯画面，不进判定，不抽随机数）：rel 秒后出手（0 = 就是现在）。有预警的招不用写，身体自己跟着预警走（render/boss_pose.gd）；
## 没有预警的招（弹幕段、召唤、起跳）、要用专门帧条的招才写。act = 帧条后缀（空 = 攻击条）；x：hold 出手后停几秒、fx 脸朝哪边
func pose(e: Dictionary, rel: float, act := "", x := {}) -> void:
	if not BossPose.on_e(e):
		return
	var sp := {"t0": g.t, "rel": g.t + maxf(0.0, rel)}
	if act != "":
		sp["act"] = act
	sp.merge(x)
	BossPose.queue(e, sp, g.t)


## 每帧：boss_ai._boss_ai 跑完公共段（卡点、冲刺计时、假死、骑士追击、接潮统一、令牌、招式轮换）后调用。
## ready = 本帧可以出招；mate = 接潮搭档（没有则 null）
func step(_e: Dictionary, _dt: float, _dir: Vector2, _dist: float, _ready: bool, _mate) -> void:
	pass


## 图鉴 / Boss 演练：直接进入二阶段的完整状态（没有二阶段的 Boss 不用覆写）
func setup_preview_phase2(_e: Dictionary) -> void:
	pass


## 接潮假死复苏时（boss_ai 公共段）调用（docs/95 §12 on_revive；斥亡体「迸发」）
func on_revive(_e: Dictionary) -> void:
	pass


## 验收（autotest --bossmoves=<type>）：这只 Boss 的招式名列表（按节奏表顺序），和 force_move 一一对应
func demo_moves(_e: Dictionary) -> Array:
	return []


## 验收：无视冷却 / 距离条件立刻放出名为 name 的招（只放预警，结算走正式管线）；放了返回 true
func force_move(_e: Dictionary, _name: String, _dir: Vector2, _dist: float) -> bool:
	return false


## ---- 受击钩子（docs/101 B1c，10-15：原来 combat.gd 里按 type 写死的 Boss 特例搬到各自脚本；combat 在原位置调用，结算顺序不变）
## combat.damage 最前面（灯光增伤之前）：返回 true = 这一下整个不算（伊莎玛拉变身保护）
func block_damage(_e: Dictionary) -> bool:
	return false


## combat.damage 灯光增伤之后、卡点无敌之前：返回 true = 伤害由 Boss 自己吃掉、不再往下结算（偏执泡影的茧壳）
func absorb_damage(_e: Dictionary, _dmg: float) -> bool:
	return false


## combat.damage 弱点 / 灯光等加成之后、破绽加成之前：受伤倍率（骑士「斗牛」重甲 ×0.4、破绽期 ×2.0，docs/142b §3.1）。缺省 1
func taken_mult(_e: Dictionary) -> float:
	return 1.0


## combat.damage 扣血、飘伤害数字之后：dmg = 扣完潮盾的伤害，eff = 实际掉的血（最后的骑士寒冷滑窗、圣徒装填打断）
func on_damaged(_e: Dictionary, _dmg: float, _eff: float) -> void:
	pass


## combat.damage 血量归零时：返回 true = 这次不死（结茧 / 重生 / 假死），combat 不再走击杀。覆写的 Boss 自己的情况不成立时调 super。
## 基类 = 接潮假死（D.ENEMIES pair：主教 / 执政官 / 不朽者）：每具最多复苏 boss/pair_revives（2）次，之后直接倒下（docs/38 §8.4）
func on_lethal(e: Dictionary) -> bool:
	var race: float = pair_race(e)
	if D.ENEMIES.get(e.type, {}).get("pair", false) and e.get("partner") != null and not e.partner.dead and int(e.get("revives", 0)) < int(Bal.v("boss/pair_revives", 2.0)):
		e.hp = 1.0
		e.coma = true
		e.invuln = true
		e.stun = 0.0
		e.coma_t = 0.0
		e.vis_act = "death"   # 先播一遍倒下（*_death），播完躺着循环 *_feign（纯画面，world._vis_anim）
		e.vis_t0 = g.t
		e.count_end = g.t + race   # 倒计时环（界面与美术读 count_end / count_max）
		e.count_max = race
		if BossPose.tidec(e):
			e["tex_feign"] = g.world._lazy_tex(str(e.tex) + "_feign") != null
			Sfx.play("tentacle", -5.0, 0.55)   # 身子拍进水里；还要多久起来看它身边的水漫到哪了（tide_canon._race）
			return true
		g.vfx.add_alert(e.pos + Vector2(0, -50), "假死 · %d 秒内击倒另一体" % int(e.count_max), Color(0.6, 1.0, 0.9), 16)
		return true
	return false


## boss_ai 每帧、通用补充攻击（finals.try_attack）之前：返回改过的 ready（false = 这一帧自己占了出招窗口）。缺省原样返回（docs/368 §2）
func pre_attack(_e: Dictionary, _dt: float, _dir: Vector2, _dist: float, ready: bool) -> bool:
	return ready


## 部件吸取把茧壳打空时（combat.kill 的部件吸取段）：偏执泡影破茧（docs/368 §2）
func on_shell_broken(_e: Dictionary) -> void:
	pass


## combat.kill 里（干员击杀回调之后、部件吸取之前）
func on_kill(_e: Dictionary) -> void:
	pass


## 倒下时还在飞的自己的弹：从它身边往外一颗颗散掉（近的先散，0.5 秒内散完），不再伤人。散的画面走弹的公共消失
func drop_bullets(e: Dictionary) -> void:
	for b in g.ebullets:
		if b.life > 0.0 and int(b.get("source_id", -1)) == int(e.id):
			b.life = minf(float(b.life), 0.04 + 0.46 * clampf((b.pos as Vector2).distance_to(e.pos) / 620.0, 0.0, 1.0))
			b["ghost"] = true
			b["no_extend"] = true   # 不然场地收拢后会被续命、接着飞到圈边（shot_pool._arena_fly）
			b.erase("split")


## combat.gate_pass 过卡点后（卡点无敌、清预警之后，最终 Boss 掉落之前）
func on_gate(_e: Dictionary) -> void:
	pass


## D 招（二阶段变化招）第一次出现前副标题先亮招式名 0.6 秒再出预警（docs/95 §0.2）：
## 第一次调用只点亮副标题并占住 0.6 秒出招窗口，返回 false；0.6 秒后再调用返回 true（之后每次都直接 true）
func _first_tell(e: Dictionary, key: String, name: String) -> bool:
	var k: String = "told_" + key
	if e.has(k) and float(e[k]) < 0.0:
		return true
	if not e.has(k):
		e[k] = g.t + 0.6
		e["move_name"] = name
		e["move_t"] = g.t
		e.wind = maxf(e.get("wind", 0.0), 0.6)
		return false
	if g.t >= float(e[k]):
		e[k] = -1.0
		return true
	return false


## 二阶段常驻着色（docs/95 §0.2「阶段切换一眼可见」②）：低幅度乘色，render/world 画本体时乘上；不改帧条
func _tint2(e: Dictionary, col: Color) -> void:
	e["tint2"] = col


## 冲刺穿身（docs/142b §1.0 公共判定，10-25）：主控正在冲刺、且离本体中心 < 半径 + pad。圣徒装填打断、泡影打落 / 打散光环 / 戳破幻影共用
func _dash_through(e: Dictionary, pad: float = 24.0) -> bool:
	return g.dash_t > 0.0 and g.ppos.distance_to(e.pos) < float(e.r) + pad


## 接潮组「同步」（docs/142b §3.8，10-25；取材深岩银河：幸存者的无畏舰双子，原作没有）：两具血量比例差超过门槛（一幕 pair_shield_gap 0.25、
## 二幕 0.15）时，血少的那具出护盾、受伤 × pair_shield_mult（0.4）——自动攻击打射程内最近的 Boss，玩家靠站位决定打谁，要把两具拉平再一起打进假死
func _pair_shield(e: Dictionary) -> float:
	var m = e.get("partner")
	if m == null or m.dead or m.get("coma", false) or e.get("coma", false):
		e.pair_shield = false
		return _tide_armor(e)
	var gap: float = Bal.v("boss/pair_shield_gap2", 0.15) if _pair_p2(e) else Bal.v("boss/pair_shield_gap", 0.25)
	e.pair_shield = e.hp / maxf(1.0, e.maxhp) < m.hp / maxf(1.0, m.maxhp) - gap
	return (Bal.v("boss/pair_shield_mult", 0.4) if e.pair_shield else 1.0) * _tide_armor(e)


## 接潮组破绽输出（10-27 测试台：目标破绽期输出 ≥35%）：平时受伤 × tide_armor，收招破绽期合计 × tide_break_taken（除掉公共破绽加成 boss/break_mult），同骑士重甲
func _tide_armor(e: Dictionary) -> float:
	if float(e.get("break_t", 0.0)) > 0.0:
		return Bal.v("boss/tide_break_taken", 2.0) / maxf(0.01, Bal.v("boss/break_mult", 1.4))
	return Bal.v("boss/tide_armor", 0.7)


## 接潮组一幕两具保持 ≥ pair_sep（360，比大多数干员射程远）的距离：近了每秒互相推开 60 像素（站位分得开，才分得出打谁）
func _pair_spread(e: Dictionary, dt: float) -> void:
	var m = e.get("partner")
	if m == null or m.dead or m.get("coma", false) or e.get("coma", false):
		return
	var d: float = e.pos.distance_to(m.pos)
	if _pair_p2(e):   # 二幕不用离那么开，但也别站成一坨：招看不清是谁的（docs/448 §24）
		if not BossPose.tidec(e) or d >= Bal.v("boss/pair_sep2", 180.0) or float(e.get("plant_until", 0.0)) > g.t or float(e.get("dash_t", 0.0)) > 0.0 or float(e.get("air", 0.0)) > 0.0:
			return
		var u: Vector2 = (e.pos - m.pos).normalized() if d > 1.0 else Vector2.RIGHT.rotated(float(int(e.id) % 7))
		e.pos = g.combat.arena_clamp(e.pos + u * 80.0 * dt, 80.0)
		return
	if d < Bal.v("boss/pair_sep", 360.0) and d > 1.0:
		e.pos = g.combat.arena_clamp(e.pos + (e.pos - m.pos).normalized() * 60.0 * dt, 80.0)


## 假死多久爬起来：斥亡体更快（原作：斥亡体复苏所需的时间更短；docs/448 §24）
func pair_race(e: Dictionary) -> float:
	var t: float = Bal.v("boss/pair_race", 8.0)
	return minf(t, Bal.v("boss/pair_race_immortal", 6.0)) if BossPose.tidec(e) and e.type == "immortal" else t


## 接潮三只照原作改以后（docs/448 §24，旋钮 boss/tide_canon）：身体、招式画面交给 themes/deep_sea/mech/tide_canon.gd，脚本里不弹字、不放旧特效
func _pair_body(e: Dictionary, old_tex: String) -> void:
	if not e.has("sc_body"):
		e["sc_body"] = true
		if Bal.v("boss/tide_canon", 1.0) <= 0.0:
			e.tex = old_tex
			g._load_enemy_tex(e.tex)
			e["tex_death"] = g.tex.get(old_tex + "_death") != null
			e["tex_feign"] = g.tex.get(old_tex + "_feign") != null
			e["tex_move"] = g.tex.get(old_tex + "_move") != null
		elif BossPose.tidec(e):
			e["tex_feign"] = g.world._lazy_tex(str(e.tex) + "_feign") != null   # 假死躺着的那条不在通用后缀里
			e["pose_warm"] = BossPose.strips(str(e.tex))   # 动作帧条先一张张读好，不在出招那一帧卡
	if e.has("pose_warm") and not e.pose_warm.is_empty():
		g.world._lazy_tex(str(e.pose_warm.pop_back()))
	if BossPose.tidec(e) and float(e.get("break_t", 0.0)) > 0.0:   # 垂着的时候站住（原来照样追着人走）
		e.still_until = g.t + float(e.break_t)


## 给画面留个话（tide_canon._watch 取走）
func _tide_ev(e: Dictionary, k: String, x := {}) -> void:
	if not BossPose.tidec(e):
		return
	var q: Array = e.get("tide_ev", [])
	if q.size() > 40:
		q.clear()   # 无头跑的时候没人取
	var o := {"k": k}
	o.merge(x)
	q.append(o)
	e["tide_ev"] = q


## 接潮组的「第二幕」（docs/95 §8–§10「合计 50% 卡点后」）：两具各有自己的 50% 卡点，任一具过了就算整组进第二幕
func _pair_p2(e: Dictionary) -> bool:
	var m = e.get("partner")
	return int(e.get("gates_passed", 0)) >= 1 or (m != null and not m.dead and int(m.get("gates_passed", 0)) >= 1)


## ---- 转发到 boss_ai.gd（docs/38 §1.17：包装方法放基类，各 Boss 脚本只调基类）
## boss_ai.gd 按 type 运行时 load() 这些脚本，所以这里 preload 它不构成循环
const SKILL_COOLDOWN_SCALE: float = preload("res://scripts/boss_ai.gd").SKILL_COOLDOWN_SCALE


func _warn(e: Dictionary, shape: String, dur: float, d: Dictionary) -> Dictionary:
	return g.tele.warn(e, shape, dur, d)


## 瞄准主控的多道激光（10-25 用户「三条激光都要瞄准人打」）：出招这一刻锁定主控位置（沿移动方向提前 boss/aim_lead 秒），
## n 道的起点在本体两侧等距排开（相邻 boss/aim_fan_px 像素），全部穿过锁定点，带一点点夹角；之后不再转向（调用方 track 写 0）。
## 返回每道的 {pos, ang, len}；len 至少穿过锁定点再延伸 200
func _aim_fan(e: Dictionary, n: int, len_px: float) -> Array:
	var tgt: Vector2 = g.ppos + Vector2(0, -14) + g.pvel * Bal.v("boss/aim_lead", 0.12)
	var fwd: Vector2 = (tgt - e.pos).normalized() if tgt.distance_to(e.pos) > 1.0 else Vector2.RIGHT
	var out := []
	for k in n:
		var o: Vector2 = e.pos + fwd.orthogonal() * Bal.v("boss/aim_fan_px", 60.0) * (float(k) - (n - 1) * 0.5)
		out.append({"pos": o, "ang": (tgt - o).angle(), "len": maxf(len_px, o.distance_to(tgt) + 200.0)})
	return out


func _cd(e: Dictionary, key: String, dur: float) -> bool:
	return g.bai.cd_ready(e, key, dur)


func _close_in(e: Dictionary, dir: Vector2, dist: float, key: String, title: String, col: Color) -> float:
	return g.bai.close_in(e, dir, dist, key, title, col)

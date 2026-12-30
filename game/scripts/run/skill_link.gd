## 连携的接法动作：队长放技能触发、谁来接在 link_v2.gd，出手由 ult._fire_head 调 fire()，这里推进每人那一招（ult.combo_acts 每帧 step()）。
## 每人一招（SAMPLE / KIND4，docs/199 §7.5）；和队长有原作关系的队友换成专属合击（BONDS，动作在 link_bond.gd）。
## 层级（用户 10-29 返工：「连携技变成大招一样了，范围太大了」）：普攻 < 技能 < 连携 < 终结技，只有终结技是全屏级；要轻要快，不出立绘条带、不慢放、不压暗。
## 伤害见 _dmg；纯演出部分不碰随机数。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const LFX = preload("res://scripts/run/link_fx_common.gd")   # 连携画面公用件：衔接（接力光 + 光柱）/ 变体种子（用户 10-31 连携美术重做）
const LFB = preload("res://scripts/run/link_fx_b.gd")   # B 组 10 人画面（link-fx-b）
const Fxr = preload("res://scripts/render/fx_recipe.gd")   # 转平面（docs/254）：接管的干员连携画面改由 fx_pxplane 画（只画）
const _FXR = preload("res://scripts/render/fx_recipe.gd")   # 转平面（docs/255）：流明「清创光弹」接管时改画流明光弹，只画
const LFA = preload("res://scripts/run/link_fx_a.gd")   # 连携画面 A 组 10 人（德克萨斯 / 能天使 / 浊心斯卡蒂 / 凯尔希 / 乌尔比安 / 斯卡蒂 / 歌蕾蒂娅 / 安洁莉娜 / 艾雅法拉 / 维什戴尔）

## 羁绊连携（docs/217，开关 link/bond）：原作关系配对 → 专属合击（逻辑在 link_bond.gd）。
## ops = 一对（对称，谁当队长谁原地出手）；group = 群体（队长在内同队 ≥ min 人）。tag = 选人页 / 招募卡 / 图鉴的羁绊名，name = 合击名（本作自拟）
const BONDS := [
	{"id": "b_penguin", "ops": ["texas", "exusiai"], "tag": "企鹅物流", "name": "急件专送",
		"desc": "能天使朝区域连射八发曳光，德克萨斯一侧的六把剑随后从上空落下，落地炸开"},
	{"id": "b_rival", "ops": ["texas", "lappland"], "tag": "宿敌", "name": "旧怨交锋",
		"desc": "一方瞬身穿过目标，另一方原地挥出剑气，两道刃光在目标处交叉；拉普兰德那一道附带沉默"},
	{"id": "b_lesson", "ops": ["ulpianus", "skadi"], "tag": "深海猎人", "name": "潮下授课",
		"desc": "乌尔比安掷锚钉住目标，把周围的敌人拖过去；斯卡蒂随后一剑砸在钉住的位置"},
	{"id": "b_tide", "ops": ["gladiia", "specter_unchained"], "tag": "深海猎人", "name": "引潮夺命",
		"desc": "歌蕾蒂娅甩钩把外圈的敌人拖进区域，归溟幽灵鲨随即冲进中心横斩"},
	{"id": "b_vortex", "ops": ["gladiia", "ulpianus"], "tag": "深海猎人", "name": "漩涡钉锚",
		"desc": "歌蕾蒂娅在区域中心卷起漩涡，乌尔比安的锚从高处砸进漩涡中心"},
	{"id": "b_fins", "ops": ["skadi", "specter_unchained"], "tag": "深海猎人", "name": "双鳍",
		"desc": "斯卡蒂与归溟幽灵鲨的冲锋在区域中心交错，各留下一道水痕"},
	{"id": "b_inq", "ops": ["irene", "lumen"], "tag": "审判庭", "name": "灯下审决",
		"desc": "流明提灯照亮区域，其中的敌人受到的伤害提高；艾丽妮随后一刺穿过目标"},
	{"id": "b_hunt", "group": ["skadi", "gladiia", "specter_unchained", "ulpianus", "skalter"], "min": 3, "tag": "深海猎人", "name": "群猎",
		"desc": "其余深海猎人依次扑向同一个目标；浊心斯卡蒂改为原地吟唱，提高全队攻击"},
]

static func _dmg(o, mult: float, e = null) -> float:
	var atk: float = o.base("atk", 0.0) * mult * o._dmg_bonus()
	if e == null or o.g.get("ult") == null:
		return atk
	# docs/209 §2.2「少而重」：和终结技同一套「按目标生命的预算」——小怪按当前基准生命、精英 / Boss 按最大生命的比例，
	# 后期也打得动；× 这一下的倍率（各接法原倍率）× link/v2_mult。取它和攻击力口径的较大者
	var b: float
	if e.boss:
		var fin: bool = is_same(e, o.g.final_boss) or (o.g.spawner != null and o.g.spawner.is_final_boss_type(str(e.get("type", ""))))   # 12-22 docs/448 二次复核 twin:F1：按类型判，双王两位都算最终 Boss
		b = e.maxhp * (Bal.v("link/v2_final", 0.004) if fin else Bal.v("link/v2_boss", 0.01))
	elif e.elite or e.get("part", false):
		b = e.maxhp * Bal.v("link/v2_elite", 0.06)
	else:
		b = o.g.ult.ref_hp() * Bal.v("link/v2_minion", 0.9)
	return maxf(atk, b * mult * Bal.v("link/v2_mult", 1.0) * o.g.ult.build_mult(o))


static func _src(o, kind: String) -> String:
	var k: String = "技能连携·%s·%s" % [kind, str(o.id)]
	if not o.g.hit_src.has(k):
		o.g.hit_src[k] = {"emitter": "operator", "origin": "skill", "range": "范围", "kind": "物理", "tags": ["skill", "连携"], "class": o.cls, "op": str(o.id)}
	return k


## 出手：返回动作（u.combo_acts 推进）
static func fire(u, p, info: Dictionary) -> Dictionary:
	var a := {"p": p, "link": info.link, "from": info.from, "pos": info.pos, "r": info.get("r", 150.0), "age": 0.0, "done": {}, "k": 0}
	if info.has("mates"):
		a["mates"] = info.mates   # 羁绊连携：本次出手的全部队友
	if SAMPLE.values().has(str(info.link)):
		_fire_sample(u, p, info, a)
	return a


## 合成瞬间：两人颜色的短促双色闪 + 专属音效
static func _merge_flash(u, c: Vector2, c1: Color, c2: Color, r: float) -> void:
	u.light(c, r * 1.8, c1, 0.12)   # 用户 10-31「一直闪频不太好」：原来的实心白闪改成短灯（两人颜色），不再整团发白
	u.shape({"kind": "ring", "c": c, "r": r * 1.6, "r1": r * 0.5, "w": 4.0, "col": LFX.tint(c2, 1.0, 0.8), "life": 0.18})
	var sfx: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() else null
	if sfx != null:
		sfx.play("crit_tick", -2.0, 0.7)
		sfx.play("hit", -4.0, 1.35)


## 每帧；true = 结束
static func step(u, a: Dictionary, dt: float) -> bool:
	a.age = float(a.age) + dt
	match str(a.link):
		"pursue", "lava", "gather", "cover":
			return _step_sample(u, a)
	if str(a.link).begins_with("l_"):
		return _step16(u, a)
	return true


# ================================================================ 每人的接法（四类：追击 / 冲阵 / 附加 / 聚拢 / 掩护）：主技能用队长现有技能，接的人按类出手
## 规则：① 接的干员本人出现在画面里做动作；② 0.5–1 秒结束、范围只比原技能大一点；③ 不碰她终结技 / S1–S3 的标志元素。
## 技能区域：队长放技能那一刻，身边 260 内最密的一团（半径 ult/link_area_r 150）；没有敌人就不亮
const SAMPLE := {"texas": "pursue", "eyjafjalla": "lava", "gladiia": "gather", "hoshiguma": "cover",
	# 其余 16 人（10-30 协调人「连携补齐 20 人」，接法按协调人 10-30 接法表；做法见 docs/199 §7.5）
	"lappland": "l_lappland", "specter_unchained": "l_specter", "irene": "l_irene", "mizuki": "l_mizuki", "skadi": "l_skadi", "siege": "l_siege",
	"exusiai": "l_exusiai", "wisadel": "l_wisadel", "logos": "l_logos", "suzuran": "l_suzuran",
	"angelina": "l_angelina",
	"ulpianus": "l_ulpianus", "saria": "l_saria", "kaltsit": "l_kaltsit", "lumen": "l_lumen", "skalter": "l_skalter",
	"typhon": "l_typhon"}   # 提丰（docs/402 §2.7、docs/404）
## 每人所属四类（文档 / 遥测用）
const KIND4 := {"texas": "追击", "lappland": "追击", "skadi": "追击", "specter_unchained": "追击", "siege": "冲阵",
	"exusiai": "附加", "typhon": "附加", "eyjafjalla": "附加", "suzuran": "附加", "irene": "附加", "wisadel": "附加", "logos": "附加",
	"angelina": "聚拢", "gladiia": "聚拢", "ulpianus": "聚拢", "mizuki": "聚拢",
	"saria": "掩护", "hoshiguma": "掩护", "kaltsit": "掩护", "lumen": "掩护", "skalter": "掩护"}
## 连携熔岩块（用户 10-30「没有熔岩的力量感」）：暗红岩壳 + 裂缝透亮橙 + 橙白芯，沉甸甸地抛过去；
## 她自己技能的熔岩池是亮橙圆片，这里主体是暗色岩块（形态 / 明度跳开，不用白金）
const CRUST := Color(0.15, 0.045, 0.035)
const CRACK := Color(1.0, 0.45, 0.1)
const CORE := Color(1.0, 0.8, 0.45)
const SMOKE := Color(0.32, 0.27, 0.26)
const PRE := 0.18    # 现身：接的人先亮起 0.18 秒再出手（用户 10-29「展示的可以稍微久一点」）
const HOOK := Color(0.35, 0.85, 0.95)
const AMBER := Color(1.0, 0.72, 0.3)


## 区域里的主目标：精英 / Boss 优先，其次离中心最近
static func _main(u, c: Vector2, r: float) -> Variant:
	var best: Variant = null
	var bd := INF
	for e in u.in_circle(c, r):
		var d: float = e.pos.distance_to(c) - (10000.0 if (e.elite or e.boss) else 0.0)
		if d < bd:
			bd = d
			best = e
	return best


static func _fire_sample(u, p, info: Dictionary, a: Dictionary) -> void:
	var c: Vector2 = info.pos
	var r: float = float(info.r)
	if str(info.link).begins_with("l_"):
		a["tg"] = _main(u, c, r)
		return
	match str(info.link):
		"pursue":
			var tg: Variant = _main(u, c, r)
			a["tg"] = tg
		"gather":
			var outs: Array = []
			for e in u.in_circle(c, r + 210.0):
				if e.pos.distance_to(c) > r and not e.boss:
					outs.append(e)
			outs.sort_custom(func(x, y): return x.pos.distance_squared_to(c) < y.pos.distance_squared_to(c))
			a["pull"] = outs.slice(0, 6)
		"cover":
			var taunt: Array = []
			for e in u.in_circle(c, r):
				if str(e.get("ai", "")) == "melee" and not e.boss:
					taunt.append(e)
			a["taunt"] = taunt


## 现身（0..PRE）：接的人脚下亮起干员色光柱，告诉玩家「谁来了」
static func _appear(u, p, t: float) -> void:
	LFX.appear(u, p, t, PRE, u._col(p))   # 衔接：队长亮 → 接力光飞到队友脚下 → 本人色光柱


static func _step_sample(u, a: Dictionary) -> bool:
	var p = a.p
	var t0: float = a.age
	if t0 < PRE:
		_appear(u, p, t0)
		return false
	var t: float = t0 - PRE
	var c: Vector2 = a.pos
	var r: float = float(a.get("r", 150.0))
	match str(a.link):
		"pursue":   # 德克萨斯：瞬身穿过主目标到其身后 120（0.12 秒），留橙色直线短斩痕，残留 0.6 秒
			if not a.done.has("go"):
				a.done["go"] = true
				var tg: Variant = a.tg
				var tp: Vector2 = tg.pos if tg != null and not tg.dead else c
				var d: Vector2 = (tp - p.pos).normalized() if tp != p.pos else Vector2.RIGHT
				a["from_p"] = p.pos
				a["to_p"] = tp + d * 120.0
				p.syn_mv = {"from": p.pos, "to": a.to_p, "t": 0.0, "dur": 0.12}
				p.cmd_inv = maxf(p.cmd_inv, 0.5)
				p._set_face(1.0 if d.x >= 0.0 else -1.0, true)
				p.play_vis_anim("attack")
			if t >= 0.12 and not a.done.has("cut"):
				a.done["cut"] = true
				var tg2: Variant = a.tg
				var mid: Vector2 = tg2.pos if tg2 != null and not tg2.dead else (Vector2(a.from_p) + Vector2(a.to_p)) * 0.5
				var pxo2: bool = Fxr.owns(p)
				if pxo2:   # 转平面（docs/257）：冲刺直线刀光 + 目标处十字斩由 fx_pxplane 画（只画）
					Fxr.ev(p, "tx_link", {"from": a.from_p, "to": a.to_p, "mid": mid, "es": u.in_band(a.from_p, a.to_p, 34.0)})
				else:
					LFA.texas_cut(u, a.from_p, a.to_p, mid)
				for e in u.in_band(a.from_p, a.to_p, 34.0):
					p.log_hit(_src(p, "追击"), ["连携"])
					p.deal_damage(e, _dmg(p, Bal.v("ult/link_pursue_mult", 1.6), e))
					if not e.dead and not e.boss:
						p.add_cc(e, 0.5 * (0.5 if e.elite else 1.0))
			return t >= 0.85
		"lava":   # 艾雅法拉：抬杖 → 熔岩块（约 2 倍大、旋转、滴火星冒烟、地上有影子）0.42 秒砸进区域 → 顿帧 + 碎岩迸溅 + 熔岩溅落灼地 → 两跳点燃
			var T := 0.42
			var R: float = Bal.v("ult/link_lava_rock_r", 42.0)
			var pxo: bool = Fxr.owns(p)   # 转平面（docs/259）：接管时岩块 / 砸地画面改由 fx_pxplane 画，下面只留玩法
			if not a.done.has("go"):
				a.done["go"] = true
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("skill")
				a["from_p"] = p.pos + Vector2(float(p.face) * 10.0, -44.0)
				if pxo:
					Fxr.ev(p, "ey_link", {"a": a.from_p, "c": c, "T": T, "R": R, "foot": p.pos})
					return false
				u.grain("fire", a.from_p, Vector2.UP, Color.WHITE, 8)
				u.light(a.from_p, 120.0, CRACK, 0.3)
				var rock := {"kind": "rock", "c": a.from_p, "r": R * 0.5, "col": CRUST, "glow": CRACK, "core": CORE, "seed": 3.0, "life": T + 0.2}
				var shadow := {"kind": "ellipse", "c": p.pos, "rx": R, "ry": R * 0.4, "col": Color(0.04, 0.02, 0.02), "fill": 0.45, "hold": true, "layer": "back", "life": T + 0.2}
				u.shape(rock)
				u.shape(shadow)
				a["rock"] = rock
				a["shadow"] = shadow
			if t < T and pxo:
				return false
			if t < T:
				var k: float = t / T
				var gp: Vector2 = Vector2(a.from_p).lerp(c, k)   # 地面投影
				var hgt: float = 140.0 * sin(PI * k)
				var pos: Vector2 = gp + Vector2(0, -hgt)
				var rock: Dictionary = a.rock
				rock.c = pos
				rock.r = R * minf(1.0, 0.5 + k * 3.0)   # 出手时从杖头长大
				rock.rot = k * 5.0
				LFB.ey_rock(u, a, pos, k, R)
				rock.fill = 0.0   # 贴图熔岩块代替程序岩块
				var sh: Dictionary = a.shadow
				sh.c = gp + Vector2(0, 10)
				sh.fill = 0.2 + 0.35 * k
				u.grain("bfx_dust", pos + Vector2(0, -R * 0.4), Vector2.UP, SMOKE, 1)   # 拖烟
				u.grain("lava", pos, Vector2.DOWN, Color.WHITE, 2)
				if int(t * 60.0) % 3 == 0:
					u.spark(pos + Vector2(0, R * 0.5), CRACK, 1, hgt)   # 往下滴的火星，落到地面
				u.light(gp, 120.0, CRACK, 0.06)   # 灯打在地面投影上（照在岩块上会把暗壳照成亮红）
				return false
			if not a.done.has("hit") and pxo:
				a.done["hit"] = true
				u.g.vfx.stop(0.07, "link", true)   # 砸地顿一下
				var hr2: float = r * 0.75
				var burn2: Array = u.in_circle(c, hr2)
				a["burn"] = burn2
				Fxr.ev(p, "ey_link_hit", {"c": c, "r": hr2, "es": burn2})
				for e in burn2:
					p.log_hit(_src(p, "熔岩"), ["连携"])
					p.deal_damage(e, _dmg(p, Bal.v("ult/link_lava_mult", 1.0), e))
			if not a.done.has("hit"):
				a.done["hit"] = true
				a.rock.life = 0.0
				a.rock.max = 0.0
				a.shadow.max = 0.0
				u.g.vfx.stop(0.07, "link", true)   # 砸地顿一下
				var hr: float = r * 0.75
				u.light(c, 300.0, CRACK, 0.7)
				u.debris(c, CRACK, 3)
				u.grain("lava", c, Vector2.UP, Color.WHITE, 40)
				u.grain("bfx_dust", c, Vector2.UP, SMOKE, 18)
				u.spark(c + Vector2(0, -6), CRACK, 14, 8.0)
				LFB.ey_slam(u, c, hr, R)
				# 冲击：中心一团橙白
				u.shape({"kind": "rock", "c": c, "r": R * 0.9, "col": CRACK, "glow": CORE, "core": CORE, "seed": 7.0, "hold": false, "life": 0.18})
				u.shape({"kind": "ellipse", "c": c, "rx": R * 1.3, "ry": R * 0.6, "col": Color(0.2, 0.05, 0.03), "fill": 0.8, "layer": "back", "life": 1.8})
				var burn: Array = u.in_circle(c, hr)
				a["burn"] = burn
				for e in burn:
					p.log_hit(_src(p, "熔岩"), ["连携"])
					p.deal_damage(e, _dmg(p, Bal.v("ult/link_lava_mult", 1.0), e))
			for j in 2:
				var tj: float = T + 0.3 * (j + 1)
				var key := "b%d" % j
				if t >= tj and not a.done.has(key):
					a.done[key] = true
					for e in a.burn:
						if e.dead:
							continue
						p.log_hit(_src(p, "点燃"), ["连携"])
						p.deal_damage(e, _dmg(p, Bal.v("ult/link_burn_mult", 0.25), e))
						if not pxo:
							u.grain("fire", e.pos + Vector2(0, -12), Vector2.UP, Color.WHITE, 3)
					if pxo:
						Fxr.ev(p, "ey_link_burn", {"es": a.burn})
			return t >= T + 0.9
		"gather":   # 歌蕾蒂娅：甩钩 0.14 秒 → 拖 0.36 秒 → 落地，钩索残留 0.5 秒慢慢收
			var pull: Array = a.pull
			var pxg: bool = Fxr.owns(p)   # 转平面（docs/263）：接管时链 / 落地画面改由 fx_pxplane 画（只画）
			if not a.done.has("go"):
				a.done["go"] = true
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("attack")
				if pxg:
					Fxr.ev(p, "gl_lthrow", {"pull": pull, "c": c, "r": r})
			if t < 0.14:
				for e in pull:
					if not e.dead and not pxg:
						u.shape({"kind": "line", "a": p.pos + Vector2(0, -20), "b": Vector2(p.pos).lerp(e.pos, t / 0.14), "w": 3.0, "col": HOOK, "life": 0.04})
				return false
			if t < 0.5:
				for e in pull:
					if e.dead:
						continue
					var to: Vector2 = c + (e.pos - c).normalized() * r * 0.45
					p.nudge(e, (to - e.pos) * 0.22)
					if not pxg:
						u.shape({"kind": "line", "a": p.pos + Vector2(0, -20), "b": e.pos, "w": 3.0, "col": HOOK, "life": 0.04})
						u.shape({"kind": "circle", "c": e.pos, "r": 6.0, "col": HOOK, "fill": 1.0, "life": 0.04})
				return false
			if not a.done.has("land"):
				a.done["land"] = true
				if pxg:
					Fxr.ev(p, "gl_lland", {"c": c, "r": r, "pull": pull})
				else:
					LFB.gl_land(u, c, r)
				for e in pull:
					if not e.dead:
						if not pxg:
							u.grain("water", e.pos, Vector2.UP, HOOK, 6)   # 被拖到的怪落地溅水
							u.shape({"kind": "line", "a": p.pos + Vector2(0, -20), "b": e.pos, "w": 2.0, "col": HOOK, "life": 0.5})   # 钩索残留
						p.log_hit(_src(p, "聚拢"), ["连携"])
						p.deal_damage(e, _dmg(p, Bal.v("ult/link_gather_mult", 0.6), e))
						if not e.boss:
							p.add_cc(e, 0.4 * (0.5 if e.elite else 1.0))
			return t >= 1.0
		"cover":   # 星熊：瞬到队长身侧（0.1 秒）举盾 1.0 秒、盾面再淡出 0.5 秒；挡一次 + 嘲讽区域内近战 1 秒
			var lp: Vector2 = u.g.ppos
			if not a.done.has("go"):
				a.done["go"] = true
				var ld = u.g.squad.leader()
				var ne: Variant = _main(u, lp, 300.0)
				var side: Vector2 = ((ne.pos - lp).normalized() if ne != null else Vector2(float(ld.face) if ld != null else 1.0, 0.0))
				a["side"] = side
				p.syn_mv = {"from": p.pos, "to": lp + side * 46.0, "t": 0.0, "dur": 0.1}
				p.cmd_inv = maxf(p.cmd_inv, 1.2)
				p._set_face(1.0 if side.x >= 0.0 else -1.0, true)
				p.play_vis_anim("skill")
				a["shield0"] = int(u.g.shield)
				u.g.shield = int(u.g.shield) + 1
			var side2: Vector2 = a.side
			if t >= 0.1 and not a.done.has("beat"):
				a.done["beat"] = true
				if Fxr.owns(p):
					Fxr.ev(p, "cover", {"side": side2, "at": lp + side2 * 46.0, "es": a.taunt})   # 转平面（docs/254）：举盾（盾跟着队长走，fx_pxplane 画 1.5 秒）
				else:
					LFB.hs_plant(u, lp + side2 * 46.0, side2)
				for e in a.taunt:
					if not e.dead:
						u.shape({"kind": "line", "a": e.pos + Vector2(0, -24), "b": e.pos + Vector2(0, -38), "w": 3.0, "col": AMBER, "life": 1.0})
			if t < 1.5:
				var fa: float = 1.0 if t < 1.0 else 1.0 - (t - 1.0) / 0.5
				if not Fxr.owns(p):
					if t < 0.1:
						u.shape({"kind": "sector", "c": lp + side2 * 46.0, "r": 60.0, "a": side2.angle(), "half": 0.9, "col": AMBER, "fill": 0.5 * fa, "life": 0.04})
						u.shape({"kind": "line", "a": lp + side2 * 46.0 + side2.orthogonal() * 42.0, "b": lp + side2 * 46.0 - side2.orthogonal() * 42.0, "w": 5.0, "col": Color(AMBER, fa), "life": 0.04})
					else:
						LFB.hs_shield(u, lp + side2 * 46.0, side2, fa, t)
				if t < 1.0:
					for e in a.taunt:
						if not e.dead:
							u.g.enemies_sys.set_aggro(e, p.pos)
			if t >= 1.5 and not a.done.has("unshield"):
				a.done["unshield"] = true
				if int(u.g.shield) > int(a.shield0):
					u.g.shield = int(u.g.shield) - 1
			return t >= 1.5
	return true


# ================================================================ 其余 16 人（10-30 协调人「连携补齐 20 人」，口径同四段样片）
## 共同规则：现身 PRE（0.18 秒光柱）→ 出手 → 痕迹残留 0.4–0.6 秒；范围只比原技能大一点（区域半径 ult/link_area_r 150，
## 追击路径宽 30–40、附加爆点 ≤ 90、掩护以队长为圆心 ≤ 150）；伤害按出手干员攻击力：追击约 1.4–1.6 倍、附加约 1.0、聚拢 0.5–0.6、掩护以保命为主。
## 每人的接法避开她 / 他自己终结技与 S1–S3 的标志元素（docs/199 §7.5 表）。全部 3 像素格画法（ult.gd 光栅化）+ 光学颗粒 / 短灯。
const LINK_COL := {
	"lappland": Color(0.78, 0.74, 0.95), "specter_unchained": Color(0.95, 0.3, 0.35), "irene": Color(1.0, 0.85, 0.45), "mizuki": Color(0.55, 0.5, 1.0),
	"skadi": Color(0.95, 0.25, 0.3), "siege": Color(1.0, 0.72, 0.3), "exusiai": Color(1.0, 0.45, 0.35), "wisadel": Color(1.0, 0.35, 0.4),
	"logos": Color(0.95, 0.8, 0.45), "suzuran": Color(1.0, 0.7, 0.35), "angelina": Color(0.75, 0.5, 1.0), "ulpianus": Color(0.3, 0.75, 0.8),
	"saria": Color(1.0, 0.78, 0.35), "kaltsit": Color(0.45, 0.95, 0.6), "lumen": Color(0.6, 0.9, 1.0), "skalter": Color(0.95, 0.3, 0.4),
	"typhon": Color(0.7, 0.55, 0.95)}


static func _lc(u, p) -> Color:
	return LINK_COL.get(str(p.id), u._col(p))


static func _hit16(p, e, name: String, mult: float) -> void:
	p.log_hit(_src(p, name), ["连携"])
	p.deal_damage(e, _dmg(p, mult * Bal.v("ult/link16_mult", 1.0), e))


static var _TYD = null


## 提丰连携选目标用：enemies.json 的 heavy（同 seg_angelina._heavy，运行时取 data.gd）
static func _ty_heavy(e: Dictionary) -> bool:
	if _TYD == null:
		_TYD = load("res://scripts/data.gd")
	return bool(_TYD.ENEMIES.get(str(e.get("type", "")), {}).get("heavy", false))


static func _cc(p, e, stun: float) -> void:
	if not e.dead and not e.boss:
		p.add_cc(e, stun * (0.5 if e.elite else 1.0))


## 瞬身 / 冲锋：dur 秒从当前位置到 to（期间无敌），并朝向目标
static func _dash(p, to: Vector2, dur: float, anim := "attack") -> void:
	var d: Vector2 = to - p.pos
	p.syn_mv = {"from": p.pos, "to": to, "t": 0.0, "dur": dur}
	p.cmd_inv = maxf(p.cmd_inv, dur + 0.3)
	p._set_face(1.0 if d.x >= 0.0 else -1.0, true)
	p.play_vis_anim(anim)


## 凯尔希的 Mon3tr（召唤物字典，有 pos）；不在场返回 null
static func _m3(p):
	var sm = p.get("sm")
	if sm is Dictionary and sm.has("list"):
		for x in sm.list:
			if str(x.kind) == "mon3tr" and not x.get("gone", false):
				return x
	return null


static func _tgp(a: Dictionary) -> Vector2:
	var tg: Variant = a.get("tg")
	return tg.pos if tg != null and not tg.dead else Vector2(a.pos)


static func _sfx_hit(u) -> void:
	var sfx: Node = u.g.get_node_or_null("/root/Sfx") if u.g.is_inside_tree() else null
	if sfx != null:
		sfx.play("hit", -5.0, 1.2)


static func _step16(u, a: Dictionary) -> bool:
	var p = a.p
	var t0: float = a.age
	if t0 < PRE:
		_appear(u, p, t0)
		return false
	var t: float = t0 - PRE
	var c: Vector2 = a.pos
	var r: float = float(a.get("r", 150.0))
	var cl: Color = _lc(u, p)
	var once := func(k: String) -> bool:
		if a.done.has(k):
			return false
		a.done[k] = true
		return true
	match str(a.link):
		# ---------------------------------------------------------------- 追击
		"l_lappland":   # 月牙剑气：她站到区域边缘，掷一道大月牙剑气横扫过区域（宽 60、长 = 区域直径 + 80），命中沉默 1 秒
			if once.call("go"):
				var d0: Vector2 = (c - p.pos).normalized() if c != p.pos else Vector2.RIGHT
				var ep: Vector2 = c - d0 * (r + 30.0)
				_dash(p, ep, 0.1)
				a["d"] = d0
				a["sp"] = ep
			var T := 0.28
			var pxo_lp: bool = Fxr.owns(p)   # 转平面（docs/273）：月牙剑气 + 斩痕改由 fx_pxplane 画（只画）
			if pxo_lp and t >= 0.1 and once.call("pxlp"):
				Fxr.ev(p, "ll_link", {"sp": a.sp, "ep": c + Vector2(a.d) * (r + 50.0), "T": T, "d": a.d})
			if t >= 0.1 and t < 0.1 + T:
				if once.call("beat"):
					p.play_vis_anim("attack")
				var k: float = (t - 0.1) / T
				var dd: Vector2 = a.d
				var q: Vector2 = Vector2(a.sp).lerp(c + dd * (r + 50.0), k)
				if not pxo_lp:
					LFB.lp_wave(u, a, q, dd, k)
				for e in u.in_circle(q, 70.0):
					if not a.done.has("h%d" % int(e.id)):
						a.done["h%d" % int(e.id)] = true
						_hit16(p, e, "月牙剑气", 1.4)
						u.g.enemies_sys.silence(e, u.g.t + 1.0)
				return false
			if once.call("trail"):
				u.light(c, 150.0, cl, 0.3)
				if not Fxr.owns(p):
					LFB.lp_scar(u, a, a.sp, c + Vector2(a.d) * (r + 50.0))
			return t >= 0.1 + T + 0.45
		"l_specter":   # 替身：她身后分出一个暗红替身，冲过区域斩一次（替身 = 一串干员色残影块 + 一刀）；本人不动
			if once.call("go"):
				p.play_vis_anim("skill")
				var tp: Vector2 = _tgp(a)
				var d0: Vector2 = (tp - p.pos).normalized() if tp != p.pos else Vector2.RIGHT
				a["fp"] = p.pos
				a["tp"] = tp + d0 * 120.0
				if Fxr.owns(p):
					Fxr.ev(p, "su_lgo", {"fp": a.fp, "tp": a.tp, "T": 0.2})   # 转平面（docs/268）：替身残影冲过由 fx_pxplane 画（只画）
			var T := 0.2
			var pxs: bool = Fxr.owns(p)
			if t < T:
				var q: Vector2 = Vector2(a.fp).lerp(a.tp, t / T)
				if pxs:
					return false
				LFB.sp_ghost(u, p, q, (Vector2(a.tp) - Vector2(a.fp)).normalized())
				u.grain("fluid", q, Vector2.UP, Color(0.5, 0.05, 0.08), 1)
				return false
			if once.call("cut"):
				var fp: Vector2 = a.fp
				var tp2: Vector2 = a.tp
				if pxs:
					Fxr.ev(p, "su_lcut", {"fp": fp, "tp": tp2, "es": u.in_band(fp, tp2, 40.0)})   # 转平面（docs/268）：斩线 / 火星（只画）
				else:
					LFB.sp_cut(u, fp, tp2)
				for e in u.in_band(fp, tp2, 40.0):
					_hit16(p, e, "替身斩", 1.6)
				_sfx_hit(u)
			return t >= T + 0.6
		"l_irene":   # 提灯一照：区域被暖金灯光照亮，区域内敌人 3 秒受到的伤害 +20%；随后她补一刺穿过主目标
			if once.call("go"):
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("skill")
				if Fxr.owns(p):   # 转平面（docs/272）：提灯光圈 + 光尘 + 手提灯改由 fx_pxplane 画（只画）
					Fxr.ev(p, "ir_link", {"ph": "go", "c": c, "r": r})
				else:
					LFB.ir_lamp(u, p, c, r)
				for e in u.in_circle(c, r):
					e["frag_t"] = maxf(float(e.get("frag_t", 0.0)), u.g.t + 3.0)
					e["frag_v"] = maxf(float(e.get("frag_v", 0.0)), Bal.v("ult/link_irene_amp", 0.2))
			if t >= 0.3 and once.call("dash"):
				var tp: Vector2 = _tgp(a)
				var d: Vector2 = (tp - p.pos).normalized() if tp != p.pos else Vector2.RIGHT
				a["fp"] = p.pos
				a["tp"] = tp + d * 110.0
				_dash(p, a.tp, 0.12)
			if t >= 0.42 and once.call("cut"):
				var fp: Vector2 = a.fp
				var tp2: Vector2 = a.tp
				var pxo_ir: bool = Fxr.owns(p)   # 转平面（docs/272）：补刺长光刃 + 贯穿改由 fx_pxplane 画（只画）
				if not pxo_ir:
					u.shape({"kind": "blade", "a": fp, "b": tp2, "w": 3.0, "col": Color(1.0, 0.96, 0.85), "glow": cl, "grow": 0.04, "life": 0.55})
					for q in 5:
						u.spark(fp.lerp(tp2, (q + 0.5) / 5.0), cl, 2, 10.0)
				var band: Array = u.in_band(fp, tp2, 30.0)
				if pxo_ir:
					Fxr.ev(p, "ir_link", {"ph": "cut", "a": fp, "b": tp2, "es": band})
				for e in band:
					_hit16(p, e, "补刺", 1.2)
				_sfx_hit(u)
			return t >= 1.0
		"l_mizuki":   # 小触手：区域里 6 名敌人脚下钻出小触手，缠住 1 秒（束缚 = 眩晕，精英减半）
			if once.call("go"):
				p.play_vis_anim("skill")
				var ts: Array = u.in_circle(c, r)
				ts.sort_custom(func(x, y): return x.pos.distance_squared_to(c) < y.pos.distance_squared_to(c))
				a["ts"] = ts.slice(0, 6)
				var mzpx: bool = _FXR.owns(p)   # 转平面（docs/261）：接管时脚下钻出触手 + 缠住 1 秒由 fx_pxplane 画（只画）
				for e in a.ts:
					_hit16(p, e, "小触手", 0.5)
					_cc(p, e, 1.0)
					if not mzpx:
						u.grain("water", e.pos, Vector2.UP, cl, 3)
				if mzpx:
					_FXR.ev(p, "mz_link", {"es": a.ts, "c": c, "r": r})
				else:
					LFB.mz_tentacles(u, a.ts)
			if t < 1.0:
				if once.call("lt"):
					u.light(c, 150.0, cl, 0.6)
				return false
			return t >= 1.1
		"l_skadi":   # 拖刃冲锋：跑着冲过区域、大剑拖地，身后留一道水痕 1.5 秒，踩在上面的敌人每 0.5 秒受伤
			if once.call("go"):
				var tp: Vector2 = _tgp(a)
				var d: Vector2 = (tp - p.pos).normalized() if tp != p.pos else Vector2.RIGHT
				a["fp"] = p.pos
				a["tp"] = tp + d * 120.0
				_dash(p, a.tp, 0.24)
			if t < 0.24:
				var q: Vector2 = Vector2(a.fp).lerp(a.tp, t / 0.24)
				LFA.skadi_run(u, q, t)
				return false
			var fp: Vector2 = a.fp
			var tp2: Vector2 = a.tp
			if once.call("cut"):
				LFA.skadi_trail(u, fp, tp2)
				for e in u.in_band(fp, tp2, 38.0):
					_hit16(p, e, "拖刃", 1.2)
				_sfx_hit(u)
			for j in 3:   # 水痕持续伤害
				if t >= 0.24 + 0.5 * (j + 1) and once.call("w%d" % j):
					for e in u.in_band(fp, tp2, 20.0):
						_hit16(p, e, "水痕", 0.25)
					LFA.skadi_tick(u, fp, tp2, j)
			return t >= 0.24 + 1.6
		"l_siege":   # 冲阵：从队长身边冲进区域（不跃起），沿途撞开敌人，尾端一锤砸地（碎裂冲击 + 碎石）
			if once.call("go"):
				var lp: Vector2 = u.g.ppos
				var d: Vector2 = (c - lp).normalized() if c != lp else Vector2.RIGHT
				p.pos = lp + d.orthogonal() * 30.0
				a["fp"] = p.pos
				a["tp"] = c
				_dash(p, c, 0.26)
			if t < 0.26:
				var q: Vector2 = Vector2(a.fp).lerp(a.tp, t / 0.26)
				var nv: Vector2 = (Vector2(a.tp) - Vector2(a.fp)).normalized().orthogonal()
				for e in u.in_circle(q, 40.0):
					if not e.boss and not a.done.has("pushed%d" % int(e.id)):
						a.done["pushed%d" % int(e.id)] = true
						var side: float = signf((e.pos - q).dot(nv))
						p.apply_kb(e, nv * (side if side != 0.0 else 1.0) * 200.0)
						_hit16(p, e, "冲阵", 0.6)
				if Fxr.owns(p):
					Fxr.ev(p, "link_dash", {"q": q})   # 转平面（docs/264）：冲刺扬起的碎土由 fx_pxplane 画（只画）
				else:
					LFB.sg_dash(u, q, (Vector2(a.tp) - Vector2(a.fp)).normalized())
				return false
			if once.call("slam"):
				u.g.vfx.stop(0.05, "link", true)
				if Fxr.owns(p):
					Fxr.ev(p, "link_slam", {"c": c, "es": u.in_circle(c, 90.0)})   # 转平面（docs/264）：尾锤大砸坑由 fx_pxplane 画（只画）
				else:
					LFB.sg_slam(u, c)
				for e in u.in_circle(c, 90.0):
					_hit16(p, e, "冲阵", 1.4)
					_cc(p, e, 0.5)
				_sfx_hit(u)
			return t >= 0.95
		# ---------------------------------------------------------------- 附加
		"l_exusiai":   # 穿透扫射：原地朝区域打一轮 8 发红金交替的细长曳光（±8° 散开），每发穿过区域再往后 250；不用爆裂弹
			if once.call("go"):
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("attack")
				a["base"] = (c - p.pos).normalized() if c != p.pos else Vector2.RIGHT
			var n: int = mini(8, int(t / 0.03) + 1)
			while int(a.k) < n:
				var i: int = int(a.k)
				var d: Vector2 = Vector2(a.base).rotated(deg_to_rad((float(i % 4) - 1.5) * 5.3 * (1.0 if i % 2 == 0 else -1.0)))
				var fp: Vector2 = p.pos + Vector2(0, -20)
				var tp: Vector2 = fp + d * (fp.distance_to(c) + 250.0)
				var band: Array = u.in_band(fp, tp, 14.0)
				if _FXR.owns(p):   # 转平面（docs/262）：一发长曳光 + 枪口焰 + 前 2 只被穿的火花，只画
					_FXR.ev(p, "exu_link", {"fp": fp, "tp": tp, "i": i, "es": band.slice(0, 2)})
				else:
					LFA.exusiai_shot(u, fp, tp, i)
				for e in band:
					_hit16(p, e, "穿透扫射", 0.35)
				a.k = i + 1
			if t >= 0.1 and once.call("lt"):
				u.light(p.pos, 120.0, cl, 0.3)
			return t >= 0.7
		"l_typhon":   # 狩猎灾异（docs/402 §2.7）：朝区域里最重的敌人补一支重箭（Boss → 精英 → 重型 → 生命最多），定身 1 秒（精英减半）；Boss 改为 3 秒内受到伤害 +15%
			if once.call("go"):
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("attack")
				var best = null
				var bk: Array = []
				for e in u.in_circle(c, float(a.get("r", 150.0)) + 40.0):
					if e.dead:
						continue
					var key: Array = [0 if e.boss else (1 if e.elite else (2 if _ty_heavy(e) else 3)), -float(e.hp), int(e.id)]
					if best == null or key < bk:
						best = e
						bk = key
				if best != null:
					var fp: Vector2 = p.pos + Vector2(0, -24)
					_hit16(p, best, "狩猎灾异", Bal.v("ult/link_ty_mult", 2.0))
					if best.boss:
						best["frag_v"] = maxf(float(best.get("frag_v", 0.0)) if float(best.get("frag_t", 0.0)) > u.g.t else 0.0, Bal.v("ult/link_ty_vuln", 0.15))
						best["frag_t"] = maxf(float(best.get("frag_t", 0.0)), u.g.t + 3.0)
					else:
						_cc(p, best, Bal.v("ult/link_ty_root", 1.0))
					if _FXR.owns(p):
						_FXR.ev(p, "ty_link", {"fp": fp, "tp": best.pos + Vector2(0, -10), "e": best})
					_sfx_hit(u)
			return t >= 0.6
		"l_wisadel":   # 好礼（天赋）：这次技能 1 秒内在区域里打死的敌人原地留下暗红残影，0.35 秒后炸开（半径 60）；一个都没死就在主目标处补一发
			if once.call("go"):
				if _FXR.owns(p):
					_FXR.ev(p, "wd_lgo", {})   # 转平面（docs/274）：朝天开一炮，只画
				p.play_vis_anim("skill")
				a["watch"] = u.in_circle(c, r + 40.0)
				a["gh"] = []
			if t < 1.0:
				for e in a.watch:
					if e.dead and not a.done.has("d%d" % int(e.id)):
						a.done["d%d" % int(e.id)] = true
						a.gh.append([e.pos, t])
						if _FXR.owns(p):
							_FXR.ev(p, "wd_lghost", {"at": e.pos})   # 转平面（docs/274）：炮弹从天上砸向死者处（0.35 秒后落地），只画
						else:
							LFB.wd_ghost(u, e.pos)
			if t >= 0.8 and a.gh.is_empty() and once.call("fallback"):
				a.gh.append([_tgp(a), t - 0.35])
				if _FXR.owns(p):
					_FXR.ev(p, "wd_lghost", {"at": _tgp(a), "late": true})   # 转平面（docs/274）：补的一发也画成从天而降（画面晚 0.35 秒落地，伤害照旧当下结算），只画
			for j in a.gh.size():
				var gp: Vector2 = a.gh[j][0]
				if t >= float(a.gh[j][1]) + 0.35 and once.call("b%d" % j):
					if _FXR.owns(p):
						_FXR.ev(p, "wd_lblast", {"at": gp, "r": 60.0, "j": j, "late": a.done.has("fallback")})   # 转平面（docs/274）：落地矮爆 + 余震涟漪，只画
					else:
						LFB.wd_blast(u, gp, j)
					for e in u.in_circle(gp, 60.0):
						_hit16(p, e, "好礼", 0.6)
			return t >= 1.0 + 0.35 + 0.45
		"l_logos":   # 消弹：区域上空浮出一圈黑金咒文，区域内敌方弹幕当场消掉（每颗留一个小碎块），区域内敌人减速 50% 1 秒
			if once.call("go"):
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("skill")
				var R2: float = r + 40.0
				var gone: PackedVector2Array = u.g.shots.cancel_in(func(q: Vector2) -> bool: return q.distance_to(c) <= R2)
				if Fxr.owns(p):
					Fxr.ev(p, "lg_link", {"c": c, "r": r, "gone": gone})   # 转平面（docs/258）：只画
				else:
					for q in gone:
						u.shape({"kind": "rock", "c": q, "r": 6.0, "col": cl, "glow": Color(0.15, 0.12, 0.05), "seed": q.x, "hold": false, "life": 0.3})
				for e in u.in_circle(c, r):
					u.g.enemies_sys.lite_slow(e, 0.5, 1.0)
				u.light(c, r + 40.0, cl, 0.6)
			if t < 0.8:
				if not Fxr.owns(p):
					LFB.lo_ring(u, c, r + 20.0, t)
				return false
			return t >= 0.9
		"l_suzuran":   # 狐火：4 团狐火绕她转一圈，再各追向区域内一名敌人；命中 0.6 倍 + 减速 30% 1.5 秒
			if once.call("go"):
				p.play_vis_anim("skill")
				var ts: Array = u.in_circle(c, r)
				ts.sort_custom(func(x, y): return x.pos.distance_squared_to(c) < y.pos.distance_squared_to(c))
				a["ts"] = ts.slice(0, 4)
				if Fxr.owns(p):
					Fxr.ev(p, "sz_link", {"ts": a.ts, "c": c})   # 转平面（docs/271）：四团狐火绕身 + 追迹由 fx_pxplane_sz 画，只画
			var szpx: bool = Fxr.owns(p)
			var T1 := 0.35
			var T2 := 0.25
			for j in 4:
				var orb: Vector2 = p.pos + Vector2(0, -24) + Vector2.from_angle(TAU * (j / 4.0 + minf(t, T1) / T1)) * 40.0
				var q: Vector2 = orb
				if t >= T1:
					var e = a.ts[j] if j < a.ts.size() else null
					var to: Vector2 = (e.pos + Vector2(0, -12)) if e != null and not e.dead else c
					q = orb.lerp(to, minf(1.0, (t - T1) / T2))
					if t >= T1 + T2 and once.call("h%d" % j):
						if e != null and not e.dead:
							_hit16(p, e, "狐火", 0.6)
							u.g.enemies_sys.lite_slow(e, 0.3, 1.5)
						if szpx:
							Fxr.ev(p, "sz_link_hit", {"at": to, "e": e})   # 转平面（docs/271）：只画
						else:
							LFB.sz_pop(u, to)
				if t < T1 + T2 and not szpx:
					var dv: Vector2 = (q - orb).normalized() if t >= T1 and q != orb else Vector2.from_angle(TAU * (j / 4.0 + minf(t, T1) / T1) + PI / 2.0)
					LFB.sz_fox(u, q, dv, j)
					u.grain("fire", q, Vector2.UP, cl, 1)
			return t >= T1 + T2 + 0.45
		# ---------------------------------------------------------------- 聚拢
		"l_angelina":   # 引力环：三枚紫色碎片绕区域外圈转一圈、往里收，把区域外 180 内的敌人一路带进来；落定 0.5 倍 + 减速
			if once.call("go"):
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("skill")
				var outs: Array = []
				for e in u.in_circle(c, r + 180.0):
					if e.pos.distance_to(c) > r * 0.5 and not e.boss:
						outs.append(e)
				a["outs"] = outs.slice(0, 14)
				if Fxr.owns(p):
					Fxr.ev(p, "ang_link", {"c": c, "r": r})   # 转平面（docs/267）：三枚碎片绕圈收拢由 fx_pxplane_ang 画，只画
			var T2 := 0.45
			var apx: bool = Fxr.owns(p)
			if t < T2:
				var k2: float = t / T2
				var rr: float = lerpf(r + 150.0, r * 0.4, k2)
				for j in (0 if apx else 3):
					var sp: Vector2 = c + Vector2.from_angle(TAU * (k2 * 1.0 + j / 3.0)) * rr
					LFB.an_core(u, sp, k2, j)
					u.grain("mote_in", sp, (c - sp).normalized(), cl, 1)
				for e in a.outs:
					if not e.dead:
						var to: Vector2 = c + (e.pos - c).normalized() * r * 0.45
						p.nudge(e, (to - e.pos) * 0.16)
				return false
			if once.call("land"):
				if apx:
					Fxr.ev(p, "ang_link_land", {"c": c, "r": r, "es": a.outs})   # 转平面（docs/267）：只画
				else:
					LFB.an_land(u, c, r)
				for e in a.outs:
					if not e.dead:
						_hit16(p, e, "引力环", 0.5)
						p.add_cc(e, -INF, 0.6)
				_sfx_hit(u)
			return t >= T2 + 0.55
		# ---------------------------------------------------------------- 掩护（以队长为圆心）
		"l_ulpianus":   # 掷锚：锚钉在区域主目标（精英优先）身上，把它钉住 1.5 秒；附近 180 内的小怪被拖向它
			if once.call("go"):
				p._set_face(1.0 if c.x >= p.pos.x else -1.0, true)
				p.play_vis_anim("skill")
				a["fp"] = p.pos + Vector2(0, -20)
				if Fxr.owns(p):   # 转平面（docs/266）：锚 / 锁链 / 钉下 / 回卷改由 fx_pxplane 画（只画）
					Fxr.ev(p, "ul_link", {"fp": a.fp, "tg": a.get("tg"), "tp": _tgp(a)})
			var T := 0.2
			var tp: Vector2 = _tgp(a)
			var pxu: bool = Fxr.owns(p)
			if t < T:
				if pxu:
					return false
				var q: Vector2 = Vector2(a.fp).lerp(tp, t / T)
				LFA.ulpianus_fly(u, a.fp, q, t / T)
				return false
			if once.call("pin"):
				u.g.vfx.stop(0.05, "link", true)
				var tg: Variant = a.get("tg")
				if tg != null and not tg.dead:
					_hit16(p, tg, "掷锚", 1.0)
					if not tg.boss:
						p.add_cc(tg, 1.5)
				a["pull"] = []
				for e in u.in_circle(tp, 180.0):
					if e != tg and not e.boss and not e.elite:
						a.pull.append(e)
				if pxu:
					Fxr.ev(p, "ul_link_pin", {"tp": tp, "pull": a.pull})
				else:
					LFA.ulpianus_pin(u, tp)
				_sfx_hit(u)
			if t < T + 0.5:
				if not pxu:
					LFA.ulpianus_hold(u, p.pos + Vector2(0, -20), tp)
				for e in a.pull:
					if not e.dead:
						p.nudge(e, (tp - e.pos) * 0.12)
				return false
			if once.call("land"):
				for e in a.pull:
					if not e.dead and e.pos.distance_to(tp) < 90.0:
						_hit16(p, e, "掷锚", 0.4)
			return t >= T + 0.95
		"l_saria":   # 钙质护盾：给队长一层钙质护盾（挡一次伤害，1.5 秒没用掉收回），区域地面钙化 1.5 秒（琥珀色碎晶斑，踩上的敌人减速 40%）
			var lp2: Vector2 = u.g.ppos
			if once.call("go"):
				p.play_vis_anim("skill")
				a["shield0"] = int(u.g.shield)
				u.g.shield = int(u.g.shield) + 1
				var pxo_sa: bool = Fxr.owns(p)   # 转平面（docs/269）：晶板护盾 + 钙化地面斑改由 fx_pxplane 画（只画）
				if pxo_sa:
					Fxr.ev(p, "sa_link", {"c": c, "r": r})
				else:
					LFB.sa_ground(u, c, r)
				u.light(c, r, cl, 0.6)
			if t < 1.5:
				var hk: float = 1.0 if t < 1.2 else (1.5 - t) / 0.3
				for j in (0 if Fxr.owns(p) else 6):   # 队长身周一圈钙质护盾块（转平面接管时由 fx_pxplane 画）
					var sp: Vector2 = lp2 + Vector2(0, -16) + Vector2.from_angle(TAU * j / 6.0 + t) * 30.0
					u.shape({"kind": "rock", "c": sp, "r": 6.0, "col": cl, "glow": Color(1.0, 0.92, 0.7), "seed": float(j), "fill": hk, "life": 0.04})
				if int(t * 10.0) % 3 == 0:
					for e in u.in_circle(c, r):
						u.g.enemies_sys.lite_slow(e, 0.4, 0.4)
				return false
			if once.call("unshield"):
				if int(u.g.shield) > int(a.shield0):
					u.g.shield = int(u.g.shield) - 1
			return true
		"l_kaltsit":   # Mon3tr 掩护：Mon3tr 落到队长前方（面朝最近的敌人那侧）挡一下：挡一次伤害（1.2 秒）+ 把身前敌人推开；凯尔希给队长回复 3% 最大生命
			var lp3: Vector2 = u.g.ppos
			if once.call("go"):
				var ne: Variant = _main(u, lp3, 300.0)
				var side: Vector2 = ((ne.pos - lp3).normalized() if ne != null else Vector2.RIGHT)
				a["side"] = side
				a["mp"] = lp3 + side * 50.0
				a["shield0"] = int(u.g.shield)
				u.g.shield = int(u.g.shield) + 1
				p.play_vis_anim("skill")
				var m3 = _m3(p)
				if m3 != null:
					m3.pos = a.mp
			if t >= 0.08 and once.call("block"):
				var sd: Vector2 = a.side
				var mp: Vector2 = a.mp
				if Fxr.owns(p):
					Fxr.ev(p, "kal_link", {"at": mp, "side": sd})   # 转平面（docs/265）：骨刺墙 + 推波由 fx_pxplane_kal 画（只画）
				else:
					LFB.ka_block(u, mp, sd)
				p.heal_leader(u.g.max_hp * Bal.v("ult/link_kaltsit_heal", 0.03), "技能连携")
				for e in u.in_circle(mp + sd * 40.0, 90.0):
					_hit16(p, e, "Mon3tr", 0.8)
					if not e.boss:
						p.apply_kb(e, sd * 260.0)
				_sfx_hit(u)
			if t < 1.2:
				var sd2: Vector2 = a.side
				var mp2: Vector2 = a.mp
				var fa: float = 1.0 if t < 0.9 else (1.2 - t) / 0.3
				if _m3(p) == null:   # 没有 Mon3tr 在场时画一个绿色占位身形
					u.shape({"kind": "rock", "c": mp2 + Vector2(0, -22), "r": 18.0, "col": Color(0.1, 0.25, 0.15), "glow": cl, "seed": 2.0, "fill": fa, "life": 0.04})
				var nv: Vector2 = sd2.orthogonal()
				u.shape({"kind": "line", "a": mp2 + sd2 * 22.0 + nv * 34.0, "b": mp2 + sd2 * 22.0 - nv * 34.0, "w": 5.0, "col": Color(cl, fa), "life": 0.04})   # 挡格面
				return false
			if once.call("unshield"):
				if int(u.g.shield) > int(a.shield0):
					u.g.shield = int(u.g.shield) - 1
			return true
		"l_lumen":   # 灯火：队长灯火 +10、清神经损伤；区域里飘起灼烧光点 1.2 秒（每 0.3 秒对区域内敌人小伤害）
			var lp4: Vector2 = u.g.ppos
			if once.call("go"):
				p.play_vis_anim("skill")
				u.g.lamp = minf(float(u.g.lamp_cap), float(u.g.lamp) + Bal.v("ult/link_lumen_lamp", 10.0))
				u.g.nerve = 0.0
				u.light(lp4, 160.0, cl, 0.6)
				if _FXR.owns(p):
					_FXR.ev(p, "lm_lfire", {"a": p.pos + Vector2(20.0 * float(p.face), -37.0), "at": lp4, "c": c, "r": r})   # 转平面（docs/255）：只画
				else:
					u.grain("mote_up", lp4, Vector2.UP, cl, 10)
			if t < 1.2:
				var pxo: bool = _FXR.owns(p)
				if int(t * 30.0) % 2 == 0 and not pxo:
					u.grain("mote_up", c + Vector2.from_angle(t * 11.0) * r * fposmod(t * 3.7, 1.0), Vector2.UP, cl, 2)
				if not pxo:
					LFB.lu_motes(u, c, r, t)
				for j in 4:
					if t >= 0.3 * j and once.call("b%d" % j):
						for e in u.in_circle(c, r):
							_hit16(p, e, "灼烧光点", 0.2)
							if pxo:
								_FXR.ev(p, "lm_xhit", {"e": e, "at": e.pos + Vector2(0, -float(e.r) * 0.5)})   # 转平面（docs/255）：只画
						u.light(c, r, cl, 0.2)
				return false
			return t >= 1.3
		"l_skalter":   # 歌声：她唱一句，歌声覆盖区域 3 秒（一圈红色音点绕区域转）；队长站在区域里时全队攻击 +20%
			if once.call("go"):
				p.play_vis_anim("skill")
				u.team_buff("link:skalter", 3.0, [[&"dmg", "mult", Bal.v("ult/link_skalter_atk", 1.2)]], c, r)
				u.light(c, r, cl, 0.5)
				if _FXR.owns(p):
					_FXR.ev(p, "sk_link", {"c": c, "r": r})   # 转平面（docs/260）：歌声区域由 fx_pxplane 画 3 秒，只画
			if t < 3.0:
				if _FXR.owns(p):
					return false
				LFA.skalter_song(u, c, r, t, a)
				return false
			return true
	return true

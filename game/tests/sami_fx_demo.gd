extends Node
## 萨米敌人攻击特效试点演示（docs/401 §4 / §9）：--theme=sami 下跑正式 enemies_sys / Boss 脚本 / 弹幕 / 预警。
## 每个镜头录两遍：先 1 倍全景，再 2 倍放大中心（同种子重放，画面一致）。镜头：染污躯壳（爪击 + 受击暴冲）→ 歪曲施法者（黑针法术弹）
## → 冰爆源石虫（死亡冰爆）→ 邪魔的利刃逐招（docs/393 §11.2 七招 + 呼吸，每招一个镜头；队长绕小圈走，看瞄准 / 落点跟人）。
## 队长不会死（每帧补满血，照常挨打好看命中件）；水下滤镜（含暗角）关掉。
## 录像：--write-movie <avi> --fixed-fps 30，加 --nokingdomdraw 不画国度占位（国度画面暂停）；--seg=N 只录第 N 个镜头；--z1 只录 1 倍不放大；--check 无头只跑模拟。
var g
var title: Label
var base_zoom := Vector2.ONE
const DT := 1.0 / 30.0
const O := Vector2(0, 0)
const BLADE_MOVES := ["斩击·竖刃", "投刃·切雾", "国度爆发", "黑毯", "追猎·卷毯", "国度刃雨"]   # docs/393 §11.2 新招
const KINGDOM_SEGS := ["国度爆发", "国度刃雨"]   # 这几镜先摆 3 块它的国度


func _shots() -> Array:
	if "--final" in OS.get_cmdline_user_args():
		return _final_shots()
	var a: Array = [
		{"name": "染污躯壳 · 爪击 / 受击暴冲", "dur": 6.0, "spawn": [["husk", 6, 150.0]], "hurt": "husk"},
		{"name": "歪曲施法者 · 法术弹", "dur": 6.0, "rad": 0.0, "spawn": [["caster", 3, 200.0]]},
		{"name": "冰爆源石虫 · 死亡冰爆", "dur": 5.0, "spawn": [["icebug", 4, 170.0]], "kill": "icebug", "kill_t": 0.3},
	]
	for m in BLADE_MOVES:
		a.append({"name": "邪魔的利刃 · " + m, "dur": 4.0, "boss": "blade", "move": m, "orbit": 200.0})
	a.append({"name": "邪魔的利刃，游荡者 · 皇帝的猎杀", "dur": 4.0, "boss": "wanderer", "move": "皇帝的猎杀", "orbit": 200.0})
	a.append({"name": "邪魔的利刃 · 呼吸（国度外胀）", "dur": 4.2, "boss": "blade", "rad": 0.0, "kd": true})
	return a


## 结局四 Boss 招牌招（docs/401 §14）：--final 只录这一组
func _final_shots() -> Array:
	return [
		{"name": "萨米的意志 · 冰凌连落（坠冰）", "dur": 4.0, "boss": "will", "move": "冰凌连落", "orbit": 200.0, "follow": true},
		{"name": "萨米的意志 · 风雪环（雪花环）", "dur": 3.6, "boss": "will", "move": "风雪环", "orbit": 200.0, "follow": true},
		{"name": "木裂 · 泯灭冲（墨绿剥落）", "dur": 5.0, "boss": "lead", "move": "泯灭冲", "orbit": 200.0},
		{"name": "木裂 · 自我泯灭", "dur": 4.0, "boss": "lead", "move": "自我泯灭", "orbit": 200.0},
		{"name": "克雷松 · 稳定场（锚桩光柱）+ 苗圃", "dur": 5.5, "boss": "cresson", "dev": true},
		# 12-22 换成双王现行招（12-03 §16.7 后鞭影 / 鞭链 / 日晷 / 王令弹幕已删，force_move 找不到会空录）；逆历要场上先有路加的弹，单镜头不演
		{"name": "哈兰杜汗 · 鞭扫", "dur": 3.0, "boss": "khan", "move": "鞭扫", "orbit": 110.0, "sand": true},
		{"name": "哈兰杜汗 · 鞭梢", "dur": 3.0, "boss": "khan", "move": "鞭梢", "orbit": 200.0, "sand": true},
		{"name": "哈兰杜汗 · 可汗冲阵", "dur": 3.0, "boss": "khan", "move": "可汗冲阵", "orbit": 200.0, "sand": true},
		{"name": "哈兰杜汗 · 战意鞭笞", "dur": 4.4, "boss": "khan", "move": "战意鞭笞", "orbit": 150.0, "sand": true},
		{"name": "哈兰杜汗 · 天途", "dur": 3.0, "boss": "khan", "move": "天途", "orbit": 200.0, "sand": true},
		{"name": "路加萨尔古斯 · 历盘", "dur": 5.0, "boss": "lion", "move": "历盘", "orbit": 200.0, "sand": true},
		{"name": "路加萨尔古斯 · 瞬身", "dur": 3.0, "boss": "lion", "move": "瞬身", "orbit": 200.0, "sand": true},
		{"name": "路加萨尔古斯 · 王令", "dur": 3.0, "boss": "lion", "move": "王令", "orbit": 200.0, "sand": true},
		{"name": "路加萨尔古斯 · 沙漏", "dur": 3.4, "boss": "lion", "move": "沙漏", "orbit": 200.0, "sand": true},
		{"name": "路加萨尔古斯 · 万历", "dur": 6.5, "boss": "lion", "move": "万历", "orbit": 200.0, "sand": true},
	]


func _ready() -> void:
	var check_only := "--check" in OS.get_cmdline_user_args()
	Cfg.quality = "high"
	Cfg.character_id = "mizuki"
	Cfg.water_filter = false   # 水下滤镜带暗角（用户 11-25：看不清）
	AudioServer.set_bus_mute(0, true)
	g = load("res://game.tscn").instantiate()
	add_child(g)
	g.set_process(false)
	g.state = g.S.PLAY
	g.mode = g.Mode.PLAY
	g.hud.visible = false
	g.panel.hide()
	g.zone_frozen = true
	g.zone_state = 3
	g.zone_c = O
	g.zone_next_c = O
	g.zone_r = 900.0
	g.zone_next_r = 900.0
	base_zoom = g.cam.zoom
	var overlay := CanvasLayer.new()
	overlay.layer = 120
	add_child(overlay)
	title = Label.new()
	title.position = Vector2(22, 14)
	title.add_theme_font_override("font", load("res://fonts/ui.ttf"))
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_shadow_color", Color.BLACK)
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	overlay.add_child(title)
	if "--ai" in OS.get_cmdline_user_args():
		await _ai_run()
		g.queue_free()
		await get_tree().process_frame
		get_tree().quit()
		return
	var counts := {}
	var only := -1
	var zooms := [1.0, 2.0]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seg="): only = int(arg.substr(6))
		if arg == "--z1": zooms = [1.0]   # 只录 1 倍全景
	var shots := _shots()
	for si in shots.size():
		if only >= 0 and si != only:
			continue
		var seg: Dictionary = shots[si]
		for zk in zooms:
			setup(seg)
			var n: int = int(float(seg.dur) / DT)
			var moved := false
			var prev_p: Vector2 = g.ppos
			var dev_on := false
			for frame_i in n:
				var el: float = frame_i * DT
				g.t += DT
				g.hp = g.max_hp
				g.zone_r = 2400.0
				g.zone_next_r = 2400.0   # 结局 Boss 会冻结场地缩圈；演示里推远，暴风雪白边不进画面
				g.invuln = maxf(0.0, g.invuln - DT)
				g.state = g.S.PLAY   # 开场飞行器只在 OPENING 画；游戏自己可能延后切回开场
				var rad: float = float(seg.get("rad", 40.0))
				var a: float = el * 0.6
				g.ppos = O + Vector2(cos(a), sin(a) * 0.75) * rad + Vector2(60, 0)
				if seg.has("dev") and not g.bosses.is_empty() and g.bosses[0].has("devs"):
					# 克雷松：队长绕第一台稳定设施走，0.3 秒时启动它（1 秒充能后开场）；旁边摆一块苗圃
					var dv0: Dictionary = g.bosses[0].devs[0]
					g.ppos = dv0.pos + Vector2(cos(el * 1.2), sin(el * 1.2) * 0.8) * 70.0
					if el > 0.3 and not dev_on:
						dev_on = true
						dv0.charge = g.t + 1.0
						var kmm = g.mech("kingdom")
						if kmm != null:
							kmm.add(dv0.pos + Vector2(150, 50), 70.0, "nursery", g.bosses[0])
				if seg.has("orbit"):
					# 中距离绕 Boss 走（约 150–250），1.6 秒时掉头变向：看瞄准 / 落点是不是追着队长
					var oa: float = -0.5 + el * 1.0 if el < 1.6 else 1.1 - (el - 1.6) * 1.3
					var oc: Vector2 = (g.bosses[0].pos as Vector2) if seg.get("follow", false) and not g.bosses.is_empty() else O + Vector2(-90, 0)
					g.ppos = oc + Vector2(cos(oa), sin(oa) * 0.8) * float(seg.orbit)
					g.pvel = (g.ppos - prev_p) / DT
				prev_p = g.ppos
				g.doc_pos = g.ppos + Vector2(10, 35)
				if seg.has("hurt") and frame_i % 20 == 0:
					_poke(str(seg.hurt))
				if seg.has("kill") and el > float(seg.get("kill_t", 0.8)) and frame_i % 30 == 0:
					_kill_near(str(seg.kill))
				if seg.has("move") and not moved and el >= 0.5:
					moved = true
					var b: Dictionary = g.bosses[0]
					var sc = g.bai.boss(b.type)
					var dv: Vector2 = g.ppos - b.pos
					if sc != null and sc.force_move(b, str(seg.move), dv.normalized(), dv.length()):
						counts[str(seg.move)] = 1
					b.busy_t = g.t + 9.0
				g.enemies_sys.build_grid()
				var nfx: int = g.fx.size()
				g.enemies_sys.update(DT)
				g.vfx.mark_enemy_fx(nfx)
				g.shots.step(DT)
				g.tele.update_warns(DT)
				g.enemies_sys.update_status(DT)
				g.enemies = g.enemies.filter(func(e): return not e.dead)
				title.text = "%s · %s" % [seg.name, "1 倍全景" if zk == 1.0 else "2 倍放大"]
				g.vfx.update(DT)
				g.fx = g.fx.filter(func(f): return f.life > 0.0)
				visual_step(DT, zk, seg)
				await get_tree().process_frame
	var fx = g.mech("fx")
	print("SAMI_FX_DEMO moves=%d hits=%s" % [counts.size(), JSON.stringify(fx.hits if fx else {})])
	g.queue_free()
	await get_tree().process_frame
	get_tree().quit()


func setup(seg: Dictionary) -> void:
	g.t = 100.0
	for arr in [g.warns, g.enemies, g.fx, g.ebullets, g.shocks, g.lobs]:
		arr.clear()
	g.bosses = []
	g.boss = null
	g.bai.token_owner = null
	g.rng.seed = 40121
	g.rng_enemy.seed = 40122
	g.vrng.seed = 40123
	var fx = g.mech("fx")
	if fx != null:
		fx.rng.seed = 40124
		fx.strips.clear()
		fx.parts.clear()
		fx.rushers.clear()
		fx.marks.clear()
		fx.bevents.clear()
		fx.ice_ev.clear()
		fx.puffs.clear()
		fx.gpuffs.clear()
		fx.flakes.clear()
		fx.trails.clear()
		fx.cres_list.clear()
		fx.obj_list.clear()
		fx.sand_floor = seg.get("sand", false)
		fx.blade_list.clear()
	var foes = g.mech("foes")
	if foes != null:
		foes.ices.clear()
	g.ppos = O + Vector2(60, 0)
	var km = g.mech("kingdom")
	if km != null:
		km.list.clear()
	for sp in seg.get("spawn", []):
		for i in int(sp[1]):
			var p: Vector2 = g.ppos + Vector2.from_angle(TAU * float(i) / float(sp[1]) + 0.4) * float(sp[2])
			var e: Dictionary = g.spawner.new_enemy(str(sp[0]), p)
			e.age = 3.0
			e.cdt = 0.3 + 0.5 * float(i)
			g.enemies.append(e)
	if seg.has("boss"):
		var e: Dictionary = g.spawner.new_enemy(str(seg.boss), O + Vector2(-90, 0))
		e.age = 3.0
		e.invuln = false
		e.wind = 0.0
		e.friendly = false
		e.hp = 1e9
		e.maxhp = 1e9
		e.busy_t = 1e9   # 不自己挑招，只放镜头指定的那招
		e.spd = 0.0      # 站定不追人（队长中距离绕它走，看得出斩击距离和追踪）
		e.lay_t = 1e9   # 镜头里不自己再铺国度（国度画面暂停；国度爆发只用下面摆好的几块）
		g.enemies.append(e)
		g.bosses = [e]
		g.boss = e
		if km != null and (str(seg.get("move", "")) in KINGDOM_SEGS or seg.get("kd", false)):
			for k in 3:
				km.add(O + Vector2(-150 + 150 * k, 110 - 70 * (k % 2)), 70.0, "boss", e, 40.0)


## 打一下离队长最近的躯壳（触发受击暴冲）
func _poke(type: String) -> void:
	var best = null
	var bd := 1e9
	for e in g.enemies:
		if e.dead or e.type != type or e.hp <= 2.0:
			continue
		var d: float = e.pos.distance_to(g.ppos)
		if d < bd:
			bd = d
			best = e
	if best != null:
		best.hp -= 1.0


func _kill_near(type: String) -> void:
	for e in g.enemies:
		if not e.dead and e.type == type:
			g.combat.kill(e)
			return


func visual_step(dt: float, zk: float, seg: Dictionary) -> void:
	for op in g.squad.ops:
		op.pos = g.ppos if op.is_leader else g.ppos + Vector2(-45, 45)
		op.anim_t += dt
	g.cam.zoom = base_zoom * zk
	g.world.update_visuals(dt)
	if zk > 1.0:
		# 2 倍放大中心：小怪镜头对准队长，Boss 镜头对准 Boss 与队长的中点
		var c: Vector2 = g.ppos
		if not g.bosses.is_empty():
			c = (g.ppos + (g.bosses[0].pos as Vector2)) * 0.5
		g.cam.position = c.round()
	g.queue_redraw()
	g.fx_add.queue_redraw()
	g.fg.queue_redraw()
	if g.foe_top != null:
		g.foe_top.queue_redraw()


## ==== 真 AI 全招式演示（协调人 11-26，docs/401 §18）：--ai [--boss=blade|wanderer|will|lead|cresson|twin]
## Boss 按自己的 AI 走位（移速、雾行、跳点、双王导演都照常跑），每招按 all_moves 顺序逐个放（招间 1.4 秒）；
## 自己挑招被 busy_t 挡住，只放演示点名的招。队长保持中距离（离 Boss 约 240）绕着走，看瞄准 / 落点追不追人。
## 每招放之前把 gates_passed 设到这招所在的幕（结局 Boss 的场上图案按幕变）。镜头 1 倍跟队长与 Boss 中点。
const AI_GROUPS := {
	"blade": [["blade"], "“邪魔的利刃”"],
	"wanderer": [["wanderer"], "“邪魔的利刃”，游荡者"],
	"will": [["will"], "“萨米的意志”"],
	"lead": [["lead"], "「木裂」埃克提尔尼尔"],
	"cresson": [["cresson"], "无垠回荡克雷松"],
	"shaman": [["shaman"], "陷落雪祀"],
	"vine": [["vine"], "纠缠藤蔓"],
	"twin": [["khan", "lion"], "哈兰杜汗与路加萨尔古斯"],
}
const AI_ORDER := ["blade", "wanderer", "will", "lead", "cresson", "shaman", "vine", "twin"]
const AI_SKIP := {"wanderer": ["雾中突袭", "国度猎斩"]}   # 游荡者只演和利刃不同的招。12-22：黑毯·回旋 12-02 起只归游荡者（利刃组不演），不再跳过；横扫 / 追猎游荡者本来就没有，删掉


func _ai_run() -> void:
	var want := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss="):
			want = a.substr(7)
	for key in AI_ORDER:
		if want != "" and key != want:
			continue
		await _ai_group(key)
	var fx = g.mech("fx")
	print("SAMI_FX_DEMO_AI done hits=%s" % JSON.stringify(fx.hits if fx else {}))


func _ai_moves(sc, b: Dictionary) -> Array:
	var out: Array = []
	for m in sc.all_moves(b):
		if b.type == "will" and str(m[0]) == "冰凌" and "--will_all" not in OS.get_cmdline_user_args():
			continue   # 12-16 协调人：只演 12-09 定稿招表（三幕各 4 招 + 叹息段崩落 / 寒息 / 叹息）；冰凌是平静段主拍，不单列
		if b.type == "will" and str(m[0]) == "自然涌动":
			var fn: Callable = m[4]
			out.append([b, "自然涌动", func(e, d, l):
				if g.squad.ops.filter(func(o): return not o.is_leader).is_empty():
					var mate = g.squad.add("lappland", false)   # 自然涌动只选队友：演示里先补一名队友站在队长身边
					if mate != null:
						mate.pos = g.ppos + Vector2(-45, 45)
				return fn.call(e, d, l)])
			continue
		out.append([b, str(m[0]), m[4]])
	if b.type == "shaman":
		# 反自然馈赠（主轴，平时每 15 秒自动）：演示里先在雪祀身侧摆一串慢走的小怪（间距约 95，折线），再立刻放一次
		out.append([b, "反自然馈赠", func(e, _d, _l):
			var side: Vector2 = (g.ppos - e.pos).normalized().orthogonal()
			var fw: Vector2 = (g.ppos - e.pos).normalized()
			for k in 5:
				var q: Vector2 = e.pos + fw * (70.0 + 76.0 * k) + side * (34.0 if k % 2 == 0 else -34.0)   # 朝队长方向一串折线（链在镜头里、队长看得见往哪拦）
				var m: Dictionary = g.spawner.new_enemy("husk", q)
				m.age = 3.0
				m.spd = 8.0
				m.hp = 1e6
				m.maxhp = 1e6
				g.enemies.append(m)
			sc._gift(e)
			for bb in e.get("balls", []):
				bb.t0 = g.t + 0.8
			return 4.5])
	if b.type == "will" and "--will_all" in OS.get_cmdline_user_args():
		# 震落（docs/392 §18）：演示里直接让队长站到最近一棵银凇身后、砸碎它（正式局靠瞄队长的冰凌落到树上）
		out.append([b, "震落", func(e, _d, _l):
			var best = null
			for t in e.get("trees", []):
				if float(t.dead_t) <= 0.0 and (best == null or t.pos.distance_to(g.ppos) < best.pos.distance_to(g.ppos)):
					best = t
			if best == null:
				return -1.0
			g.ppos = best.pos + Vector2(0, 80)
			sc._tree_hit(e, best)
			return 11.0])
	return out


## 这招在哪一幕（结局 Boss 用 gates_passed 分幕；克雷松回荡段另有 echo）
func _ai_act(sc, b: Dictionary, nm: String) -> Array:
	if not sc.has_method("moves") or b.type in ["khan", "lion", "blade", "wanderer"]:
		return []
	for st in [[0, false], [1, false], [2, false], [3, false], [2, true]]:
		b["gates_passed"] = st[0]
		b["echo"] = st[1]
		for m in sc.moves(b):
			if str(m[0]) == nm:
				return st
	return [0, false]


func _ai_group(key: String) -> void:
	var grp: Array = AI_GROUPS[key]
	setup({"name": "", "dur": 1.0})
	var fx = g.mech("fx")
	if fx != null:
		fx.sand_floor = false   # 双王沙地由 mech_sand（claude/sami-sand-arena）画；没合入就是雪地
	var bs: Array = []
	var x0 := -120.0
	for t in grp[0]:
		var e: Dictionary = g.spawner.new_enemy(str(t), O + Vector2(x0, -60))
		x0 += 240.0
		e.age = 3.0
		e.invuln = false
		e.wind = 0.0
		e.friendly = false
		e.hp = 1e9
		e.maxhp = 1e9
		e.busy_t = g.t + 2.0
		g.enemies.append(e)
		bs.append(e)
	g.bosses = bs
	g.boss = bs[0]
	if key == "shaman":
		# 寒链弹跳要有小怪可跳：雪祀和队长之间、两侧先摆 7 只慢走的小怪（跳距 240 内成串）
		for k in 7:
			var q: Vector2 = O + Vector2(-260.0 + 85.0 * k, 40.0 + (70.0 if k % 2 == 0 else -50.0))
			var m: Dictionary = g.spawner.new_enemy("husk", q)
			m.age = 3.0
			m.spd = 6.0
			m.hp = 1e6
			m.maxhp = 1e6
			g.enemies.append(m)
	g.ppos = O + Vector2(0, 220)
	var plan: Array = []
	for b in bs:
		var sc = g.bai.boss(b.type)
		for m in _ai_moves(sc, b):
			if m[1] in AI_SKIP.get(key, []):
				continue
			if not _ai_only().is_empty() and not (m[1] in _ai_only()):
				continue
			plan.append(m)
	var ang := PI * 0.5
	var next_t: float = g.t + 1.8
	if key == "will" and "--will_all" not in OS.get_cmdline_user_args():
		var mate0 = g.squad.add("lappland", false)   # 自然涌动只选队友：开场先补一名队友，入队那 3 秒多的登场态在第一招前走完（录像剪掉这段）
		if mate0 != null:
			mate0.pos = g.ppos + Vector2(-45, 45)
		next_t = g.t + 5.5
	var mi := 0
	var cur := ""
	var end_t := INF
	var amb := "--amb" in OS.get_cmdline_user_args()   # 木裂常驻层（冰屑环 + 霜息主拍）照常放
	var tail := 2.5
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--tail="):
			tail = float(a2.substr(7))   # 最后一招后再录几秒（常驻条要看几轮）
	var prev_p: Vector2 = g.ppos
	var bul_n := 0     # 12-16 §18：每招弹数 / 同屏峰值（招间切换时打印上一招）
	var bul_pk := 0
	var bul_all := 0
	var bul_t0: float = g.t
	var bul_shape := ""   # 峰值那一帧各弹形 / 来源的颗数（排查用）
	while g.t < end_t:
		var t_prev: float = g.t
		g.t += DT
		g.hp = g.max_hp
		g.zone_r = 2400.0
		g.zone_next_r = 2400.0
		g.invuln = maxf(0.0, g.invuln - DT)
		g.state = g.S.PLAY
		# 队长：离最近的 Boss 保持约 240，绕着它慢慢走（每 6 秒换一次方向）；场地内
		var foc: Dictionary = bs[0]
		for b in bs:
			if not b.dead and b.pos.distance_to(g.ppos) < foc.pos.distance_to(g.ppos):
				foc = b
		var rel: Vector2 = g.ppos - foc.pos
		if rel.length() < 1.0:
			rel = Vector2(0, 1)
		var sgn: float = 1.0 if int(g.t / 6.0) % 2 == 0 else -1.0
		var tang: Vector2 = rel.normalized().orthogonal() * sgn
		var keep_d: float = 420.0 if foc.type == "will" else 240.0   # 意志冰柱破土：离远一点，冰柱一排更长
		var radial: Vector2 = rel.normalized() * clampf((keep_d - rel.length()) / 120.0, -1.0, 1.0)
		var v: Vector2 = (tang * 0.75 + radial).limit_length(1.0) * 150.0
		var np: Vector2 = g.ppos + v * DT
		if np.length() > 470.0:
			np = np.normalized() * 470.0
		g.ppos = np
		g.pvel = (g.ppos - prev_p) / DT
		prev_p = g.ppos
		g.doc_pos = g.ppos + Vector2(10, 35)
		for b in bs:
			if g.t < next_t or end_t != INF:   # 收尾那几秒也不让 Boss 自己挑招（常驻条 --tail 时会自己出招混进来）
				b.busy_t = maxf(float(b.get("busy_t", 0.0)), maxf(next_t, minf(end_t, g.t + 1.0)) + 0.5)
			if b.type == "cresson":
				for dv in b.get("devs", []):
					dv.cd = 1e9   # 演示只看招式：稳定设施不被队长路过触发（光柱 / 花苞稳定场是主轴画面，另录）
					dv.charge = -1.0
			if b.type == "will":
				b["press_act"] = g.bai.boss("will").act_i(b)   # 演示只看招式本身：关掉幕开头的本体南压与三幕召怪
				b["call_t"] = 1e9
			if b.type == "lead" and not amb:
				b["amb_acc"] = -1e9   # 12-09 协调人「一条一招」：常驻冰屑环 + 霜息主拍（每 5 秒自动）在招式条里关掉，另加 --amb 单独录一条「常驻」
				b["breath_t"] = 1e9
		if g.t >= next_t and end_t == INF:
			if mi >= plan.size():
				end_t = g.t + tail
			else:
				var it: Array = plan[mi]
				mi += 1
				var b: Dictionary = it[0]
				var sc = g.bai.boss(b.type)
				var st: Array = _ai_act(sc, b, str(it[1]))
				if not st.is_empty():
					b["gates_passed"] = st[0]
					b["echo"] = st[1]
					if b.type == "will":
						b["press_act"] = sc.act_i(b)
				var dv: Vector2 = g.ppos - b.pos
				var busy: float = float((it[2] as Callable).call(b, dv.normalized(), dv.length()))
				if cur != "":
					print("SAMI_FX_DEMO_BUL %s spawned=%d peak=%d shapes=%s" % [cur, bul_n, bul_pk, bul_shape])
				bul_n = 0
				bul_pk = 0
				cur = str(it[1])
				print("SAMI_FX_DEMO_MOVE frame=%d t=%.2f %s busy=%.2f" % [Engine.get_frames_drawn(), g.t, cur, busy])   # 录像剪头用（帧号 ≈ --write-movie 帧序）
				if busy < 0.0:
					next_t = g.t + 0.1
					cur = ""
				else:
					b.busy_t = g.t + busy + 0.3
					next_t = g.t + maxf(busy, 1.0) + 1.4
		g.enemies_sys.build_grid()
		var nfx: int = g.fx.size()
		g.enemies_sys.update(DT)
		g.vfx.mark_enemy_fx(nfx)
		g.shots.step(DT)
		g.tele.update_warns(DT)
		var alive := 0
		var vh: Vector2 = Vector2(640, 360) / g.cam.zoom.x   # 同屏 = 当前镜头视野内
		for eb in g.ebullets:
			if eb.life > 0.0:
				var dd: Vector2 = (eb.pos as Vector2) - g.cam.position
				if absf(dd.x) < vh.x and absf(dd.y) < vh.y:
					alive += 1
				if float(eb.get("born", -1.0)) > t_prev:
					bul_n += 1
		if alive > bul_pk:
			var hs := {}
			for eb in g.ebullets:
				if eb.life > 0.0:
					var kk: String = str(eb.get("bshape", "-")) + "/" + str(eb.get("src_type", "?")) + ("@%d" % int(float(eb.get("born", 0.0))) if "--bul_born" in OS.get_cmdline_user_args() else "")
					hs[kk] = int(hs.get(kk, 0)) + 1
			bul_shape = JSON.stringify(hs)
		bul_pk = maxi(bul_pk, alive)
		bul_all = maxi(bul_all, alive)
		g.enemies_sys.update_status(DT)
		g.enemies = g.enemies.filter(func(e): return not e.dead)
		title.text = "%s · %s" % [grp[1], cur] if cur != "" else str(grp[1])
		g.vfx.update(DT)
		g.fx = g.fx.filter(func(f): return f.life > 0.0)
		for op in g.squad.ops:
			if not op.is_leader and g.t < float(g.squad.hold_until.get(str(op.id), 0.0)):
				op.anim_t += DT
				continue   # 被意志「自然涌动」冻住的队友站在原地（同正式局 squad.update），解冻后再跟回队长身边
			op.pos = g.ppos if op.is_leader else g.ppos + Vector2(-45, 45)
			op.anim_t += DT
		g.cam.zoom = base_zoom
		var mid: Vector2 = g.ppos
		for b in bs:
			mid += b.pos
		g.cam.position = (mid / float(bs.size() + 1)).lerp(g.ppos, 0.35).round()
		g.world.update_visuals(DT)
		if bs[0].type == "will":
			g.cam.position = ((g.ppos + bs[0].pos) * 0.5).round()   # 意志：镜头取 Boss 与队长正中（update_visuals 会按队长重设镜头），整排冰柱都在画面里
		g.view_override = g.cam.position   # 12-16 协调人：地砖区块按 view_center 铺，镜头被挪开后要同步，否则屏幕一侧露出没铺地砖的暗条
		g.queue_redraw()
		g.fx_add.queue_redraw()
		g.fg.queue_redraw()
		if g.foe_top != null:
			g.foe_top.queue_redraw()
		await get_tree().process_frame
	if cur != "":
		print("SAMI_FX_DEMO_BUL %s spawned=%d peak=%d" % [cur, bul_n, bul_pk])
	print("SAMI_FX_DEMO_BUL_ALL peak=%d" % bul_all)
	print("SAMI_FX_DEMO_AI group=%s moves=%d" % [key, plan.size()])


## --moves=招1,招2：只演这几招（局部确认录像用）
func _ai_only() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--moves="):
			return Array(a.substr(8).split(","))
	return []

extends Node
## 萨米敌人攻击特效试点演示（docs/401 §4 / §9）：--theme=sami 下跑正式 enemies_sys / Boss 脚本 / 弹幕 / 预警。
## 每个镜头录两遍：先 1 倍全景，再 2 倍放大中心（同种子重放，画面一致）。镜头：染污躯壳（爪击 + 受击暴冲）→ 歪曲施法者（黑针法术弹）
## → 冰爆源石虫（死亡冰爆）→ 邪魔的利刃逐招（现行 6 招 + 游荡者非线性行动 + 呼吸，每招一个镜头；队长绕小圈走，看瞄准 / 落点跟人）。
## 队长不会死（每帧补满血，照常挨打好看命中件）；水下滤镜（含暗角）关掉。
## 录像：--write-movie <avi> --fixed-fps 30，加 --nokingdomdraw 不画国度占位（国度画面暂停）；--seg=N 只录第 N 个镜头；--z1 只录 1 倍不放大；--check 无头只跑模拟。
var g
var title: Label
var base_zoom := Vector2.ONE
var cam_s := Vector2.INF   # 录像时匀着走的取景中心
const DT := 1.0 / 30.0
const O := Vector2(0, 0)
const MCD = preload("res://scripts/enemies/mid_cards.gd")
const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")
# 12-22 第三步补充 B27：换成利刃现行 6 招（12-03 §16.7 后的招表，blade.gd all_moves）；原 docs/393 §11.2 旧招名（斩击·竖刃 / 投刃·切雾 / 国度爆发 / 黑毯 / 追猎·卷毯 / 国度刃雨）已作废，force_move 找不到会空录
const BLADE_MOVES := ["斩击·横扫", "雾中突袭", "裂兽同行", "非线性移动", "漆黑长枪", "降下国度"]
const KINGDOM_SEGS := ["漆黑长枪", "裂兽同行", "降下国度"]   # 这几镜先摆 3 块它的国度


## 灯火一直点满：挨打会熄；开场演出还会在第一帧把灯关掉（正式局等博士站定才点）。没有灯的场子一片黑，和实机对不上
func _lamp() -> void:
	g.lamp = 100.0
	if g.lamp_light.energy <= 0.0:
		g.lamp_light.energy = 1.15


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
	a.append({"name": "邪魔的利刃，游荡者 · 非线性行动", "dur": 4.0, "boss": "wanderer", "move": "非线性行动", "orbit": 200.0})
	a.append({"name": "邪魔的利刃 · 呼吸（国度外胀）", "dur": 4.2, "boss": "blade", "rad": 0.0, "kd": true})
	return a


## 结局四 Boss 招牌招（docs/401 §14）：--final 只录这一组
func _final_shots() -> Array:
	return [
		{"name": "萨米的意志 · 冰凌连落（坠冰）", "dur": 4.0, "boss": "will", "move": "冰凌连落", "orbit": 200.0, "follow": true},
		{"name": "萨米的意志 · 暴风雪", "dur": 5.0, "boss": "will", "move": "暴风雪", "orbit": 200.0, "follow": true},   # 12-22 B27：风雪环 01e376040 重做时已删（force_move 找不到会空录），换现行暴风雪
		{"name": "木裂 · 泯灭冲", "dur": 5.0, "boss": "lead", "move": "泯灭冲", "orbit": 200.0},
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
	Cfg.water_filter = "--theme=deep_sea" in OS.get_cmdline_user_args()   # 水下滤镜带暗角（用户 11-25：看不清）；水月的场子留着，关了整片发黑，和实机对不上
	AudioServer.set_bus_mute(0, true)
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--rec=")):   # 录像：随机数和显卡粒子固定种子，同一份代码录两遍逐帧一样，改完能逐帧比
		seed(7)
		get_tree().node_added.connect(func(n):
			if n is GPUParticles2D:
				n.use_fixed_seed = true
				n.seed = 7)
	g = load("res://game.tscn").instantiate()
	add_child(g)
	g.set_process(false)
	g.state = g.S.PLAY
	g.mode = g.Mode.PLAY
	g.hud.visible = "--hud" in OS.get_cmdline_user_args()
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
	if "--twin_hp" in OS.get_cmdline_user_args():
		_twin_hp()
		g.queue_free()
		await get_tree().process_frame
		get_tree().quit()
		return
	if "--sami_load" in OS.get_cmdline_user_args():
		_sami_load()
		g.queue_free()
		await get_tree().process_frame
		get_tree().quit()
		return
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
				_lamp()
				g.zone_r = 2400.0
				g.zone_next_r = 2400.0   # 结局 Boss 会冻结场地缩圈；演示里推远，暴风雪白边不进画面
				g.invuln = maxf(0.0, g.invuln - DT)
				g.hurt_flash = maxf(0.0, g.hurt_flash - DT)   # 队长受击闪白：正式局在 game._process 里减，这里自己减，不然挨一下就一直白着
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
					if str(seg.move) == "降下国度":
						b["beat_at"] = g.t - 1.7   # 12-22 B27：降下国度只在处刑结算后 1.6–2.1 秒抬手（_blast_ok），单镜头里把处刑节拍摆到 1.7 秒前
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
	var miss: Array = _shots().filter(func(sg): return sg.has("move") and not counts.has(str(sg.move))).map(func(sg): return str(sg.move))
	if not miss.is_empty():
		print("SAMI_FX_DEMO_MISS %s" % [JSON.stringify(miss)])   # 12-22 B27：镜头里 force_move 没放出的招（招名过期 / 条件不满足）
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
		fx.cres_list.clear()
		fx.wcanon = fx.wcanon.get_script().new(g)   # 每遍从头来：眼睛、碎冰、震屏的时刻都不带过来
		fx.lcanon = fx.lcanon.get_script().new(g)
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
		if str(seg.boss) in ["khan", "lion"]:
			# 12-22 第三步补充 B27：双王单刷时入场 3 秒（_intro 每帧改写位置、设无敌、跳过沙漏）会盖住整段镜头（瞬身被拉回、沙漏两段挤到一起结算）
			# → 先建好导演状态，入场时刻记成 3 秒前
			var tsc = g.bai.boss(str(seg.boss))
			if tsc != null and tsc.has_method("_ctl"):
				var tc: Dictionary = tsc._ctl(e)
				tc.start = g.t - 3.0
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


## ==== 真 AI 全招式演示（协调人 11-26，docs/401 §18）：--ai [--boss=blade|wanderer|will|lead|cresson|shaman|shaman2|vine|vine2|twin]
## Boss 按自己的 AI 走位（移速、雾行、跳点、双王导演都照常跑），每招按 all_moves 顺序逐个放（招间 1.4 秒）；
## 自己挑招被挡住（12-22 docs/448 A1：demo_hold + 出招组计时，不再顶 busy_t——主拍 / 压力层 / 常驻层照常；意志 / 木裂照旧顶 busy_t），只放演示点名的招；
## 放不出的招逐帧重试（≤10 秒）。队长保持中距离（离 Boss 约 240）绕着走，看瞄准 / 落点追不追人。
## 计数：SAMI_FX_DEMO_BUL（全部，旧格式）+ SAMI_FX_DEMO_SRC（本招 / 各压力层 / 上一招残留分开）；16:9 口径加 --bal=render/view_h_desk=1920。
## 每招放之前把 gates_passed 设到这招所在的幕（结局 Boss 的场上图案按幕变）。镜头 1 倍跟队长与 Boss 中点。
const AI_GROUPS := {
	"blade": [["blade"], "“邪魔的利刃”"],
	"wanderer": [["wanderer"], "“邪魔的利刃”，游荡者"],
	"will": [["will"], "“萨米的意志”"],
	"lead": [["lead"], "「木裂」埃克提尔尼尔"],
	"cresson": [["cresson"], "无垠回荡克雷松"],
	"shaman": [["shaman"], "陷落雪祀"],
	"shaman2": [["shaman2"], "空洞雪祀"],   # 12-22 docs/448 A4
	"vine": [["vine"], "纠缠藤蔓"],
	"vine2": [["vine2"], "古老藤蔓"],
	"twin": [["khan", "lion"], "哈兰杜汗与路加萨尔古斯"],
	"knight": [["knight_boss"], "最后的骑士"],
	"izumik": [["izumik"], "伊祖米克"],
	"ishar": [["ishar"], "伊莎玛拉"],
	"paranoia": [["paranoia"], "偏执泡影"],
	"path": [["path"], "塑路者"],
	"pair": [["bishop", "archon"], "接潮主教与蔑死体"],
	"pair2": [["bishop", "immortal"], "接潮主教与斥亡体"],
	"pair3": [["archon", "immortal"], "蔑死体与斥亡体"],
	"iberia": [["iberia"], "圣徒伊比利亚"],
	"carmen": [["carmen"], "圣徒卡门"],
}
const SEA_KEYS := ["knight", "izumik", "ishar", "paranoia", "path", "pair", "pair2", "pair3", "iberia", "carmen"]
## 水月的最终 Boss（12-25 docs/448 §17，配 --theme=deep_sea）：[招, 第几幕（3 = 重生）, 演多久]。没有招表，按名字 force_move
const SEA := {
	"path": [["登场", 0, 2.4], ["生路", 0, 6.0], ["探路分形", 0, 4.6], ["探到生路", 0, 4.0], ["冲撞", 0, 2.2], ["震地", 0, 4.0], ["召分形", 0, 4.4], ["错误路线", 0, 4.6], ["踩断", 0, 6.4],
		["过幕", 1, 2.8], ["生路", 1, 4.0], ["走回来", 1, 3.4], ["订正", 1, 3.0], ["踩断", 1, 5.0], ["冲撞", 1, 3.6], ["改道", 1, 4.4], ["震地", 1, 4.6], ["回流", 1, 5.4], ["定向演化", 1, 5.0]],
	"bishop": [["登场", 0, 2.6], ["祝福", 0, 3.0], ["召潮", 0, 3.4], ["镜潮", 0, 3.4], ["交错潮环", 0, 4.0], ["潮汐柱", 0, 3.0], ["统一", 0, 3.4], ["单放", 0, 2.4],
		["过幕", 1, 2.8], ["换位", 1, 3.2], ["换位潮墙", 1, 4.4], ["双螺潮", 1, 4.6], ["接潮扇浪", 1, 3.4], ["潮汐柱", 1, 3.0], ["假死", 1, 10.6], ["搭档假死", 1, 10.6]],
	"archon": [["横扫", 0, 3.0], ["跃击", 0, 2.6], ["蚀潮吐息", 0, 2.4], ["裂潮", 1, 3.6]],
	"immortal": [["连斩", 0, 4.4], ["斥亡旋刃", 0, 3.6], ["迸发", 0, 2.4], ["连斩", 1, 5.0], ["掠海飞刃", 1, 3.6]],
	"knight_boss": [["冲锋", 0, 1.8], ["再冲锋", 2, 1.8], ["冰线", 0, 1.6], ["寒冷追击", 0, 1.8], ["长枪连刺", 0, 2.6], ["踏冰裂阵", 0, 3.4], ["断潮劈击", 0, 2.8], ["侧踏挑枪", 0, 2.2],
		["插枪布柱", 0, 3.0], ["掷枪布柱", 0, 3.2], ["撞柱", 0, 4.0], ["掷枪", 1, 3.0], ["脱身跳", 1, 2.6], ["寒潮回卷", 2, 8.0], ["雪幕劈", 2, 2.8], ["冻结重击", 2, 1.6], ["过幕", 1, 1.6],
		["登场", 0, 2.0], ["重生", 3, 4.0], ["长驱冲锋", 3, 6.5], ["长枪回旋", 3, 5.0], ["绕场巡猎", 3, 9.0], ["冰枪封径", 3, 4.6], ["冻潮夹击", 3, 2.8], ["三连冲", 3, 6.0]],
	"ishar": [["人形", 0, 4.0], ["变身", 0, 3.0], ["三重齐击", 0, 2.6], ["歌声涟漪", 0, 8.5], ["合唱齐射", 0, 3.0], ["三线扫射", 0, 3.2], ["大群之声", 0, 4.0],
		["潮涌突进", 1, 3.0], ["泪雨", 1, 4.0], ["潮涡", 1, 4.0], ["撕咬", 1, 2.6], ["抚愈之歌", 1, 3.0], ["泪落", 1, 3.0], ["大群之歌", 1, 4.6],
		["网鸣", 2, 3.4], ["合围之歌", 2, 4.0], ["重生之歌", 2, 4.0], ["侵蚀之泪", 2, 4.0], ["合唱环颂", 2, 4.0], ["大群之声·双束", 2, 4.4]],
	"izumik": [["学习", 0, 9.0], ["潮汐相位流", 0, 5.0], ["海流牵引", 0, 4.4], ["潮门环", 0, 6.0], ["护群触腕", 0, 4.6], ["子代共鸣", 0, 4.4], ["潮汐坠落", 0, 4.4], ["震撼", 0, 5.4],
		["过幕", 1, 2.4], ["沉潮闪现", 1, 2.8], ["螺旋弹臂", 1, 5.4], ["解读旋涡", 1, 5.4], ["深渊涌流", 1, 3.8], ["习得弹", 1, 4.4], ["习得路径", 1, 4.0], ["信息回传", 1, 4.4], ["结茧", 1, 5.6], ["破绽", 1, 3.6],
		["过幕", 2, 2.4], ["分享·全场", 2, 6.4], ["迁徙潮", 2, 5.4], ["分享", 2, 3.0], ["回流弹", 2, 5.4], ["孢子潮", 2, 6.4], ["子代化生", 2, 4.0]],
	"paranoia": [["凝视", 0, 3.4], ["千目注视", 0, 4.6], ["环流狙击", 0, 3.4], ["坠地", 0, 6.4], ["硬化", 0, 3.4], ["凝视", 1, 3.6], ["镜影齐射", 1, 4.0], ["幻象冲撞", 1, 4.0], ["叠影", 1, 4.6], ["偏执双旋", 1, 4.4],
		["侵蚀帘幕", 2, 5.4], ["无声波环", 2, 4.6], ["泡影环", 2, 3.8], ["追猎泡", 2, 5.0], ["坠落", 2, 3.4], ["呼号", 3, 2.8], ["潮涌环", 3, 5.4], ["群愿回响", 3, 5.4], ["沉浮双层", 3, 4.6],
		["泡影收束", 3, 4.6], ["溟泡迸裂", 3, 5.0], ["打散", 3, 6.0], ["结茧", 3, 11.0]],
	"carmen": [["登场", 0, 2.4], ["狙击", 0, 2.6], ["封锁线", 0, 7.0], ["炮身横扫", 0, 2.4], ["曳光弹列", 0, 4.0], ["押阵", 0, 3.4], ["退避", 0, 1.6], ["装填", 0, 4.0],
		["过幕", 1, 2.6], ["横枪", 1, 3.0], ["炮身砸击", 1, 2.4], ["环射", 1, 4.6], ["交叉弹列", 1, 4.2], ["押阵", 1, 3.4], ["装填", 1, 4.0], ["打断", 1, 6.0]],
	"iberia": [["登场", 0, 2.4], ["手炮", 0, 3.4], ["轰击", 0, 3.4], ["手炮·三连", 0, 4.0], ["余烬", 0, 5.0], ["押阵", 0, 3.4], ["装填", 0, 4.0],
		["过幕", 1, 2.6], ["三连曲射", 1, 3.0], ["抡击", 1, 2.4], ["炮身砸击", 1, 2.4], ["散射", 1, 4.6], ["清膛", 1, 2.8], ["重炮弹", 1, 4.4], ["押阵", 1, 3.4], ["打断", 1, 6.0]]
}
const AI_ORDER := ["blade", "wanderer", "will", "lead", "cresson", "shaman", "shaman2", "vine", "vine2", "twin"]
const AI_FINAL := ["will", "lead", "cresson", "twin", "knight", "izumik", "ishar", "paranoia"]   # 最终 Boss：正式局有冻结的圈。中期 Boss 没有（12-22 起演示也不冻结；冻结时没带 no_extend 的弹到寿命还会续飞，当量偏高）
# 加 --skip_dup 时游荡者只演和利刃不同的招（审片录像用）。12-22 docs/448：量单招峰值（缺省）全演——游荡者有铺场、弧刃 ×1.25，同名招峰值也不同
const AI_SKIP := {"wanderer": ["雾中突袭", "漆黑长枪"]}
const AI_RETRY := 10.0   # 12-22 docs/448 A1：放不出的招（降下国度 / 三重闪现 / 地火 / 对决 / 逆历…）逐帧重试，最多这么多秒，还不行打 SKIP 跳过


func _ai_run() -> void:
	var want := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss="):
			want = a.substr(7)
	for key in AI_ORDER if want not in SEA_KEYS else [want]:   # 水月的 Boss 只在点名时演
		if want != "" and key != want:
			continue
		await _ai_group(key)
	var fx = g.mech("fx")
	var made: Dictionary = g.world.bbv2.made if g.world.bbv2 != null else {}   # 战斗里只贴图、不现算（docs/453 §7）：缺一格，出现那一帧就要卡一下
	if not made.is_empty():
		print("SAMI_FX_DEMO_AI 弹没预先烘好：%s（加进 bullet_atlas_test 的 USE 再重烘）" % "、".join(PackedStringArray(made.keys())))
		return
	for k in g.world._ol_cache:   # 白影还没做就去取描边会记成空，往后一直没有轮廓
		if g.world._ol_cache[k] == null and (str(k).begins_with("e_sami_khan") or str(k).begins_with("e_sami_lion")):
			_late[k] = "空"
	if not _late.is_empty():
		print("SAMI_FX_DEMO_AI 动作帧条等到画的时候才现做：%s（该在 twin.gd first_strips / _on_fall 里提前备）" % JSON.stringify(_late))
		return
	print("SAMI_FX_DEMO_AI done hits=%s" % JSON.stringify(fx.hits if fx else {}))


## 双王的动作帧条和描边图里，哪些是画的那一刻才现做的：名 → 几秒。现做一条卡 10–40 毫秒（docs/448 §10.10）
var _late := {}

func _twin_strips() -> Dictionary:
	var o := {}
	for k in g.tex.keys() + g.world._ol_cache.keys():
		if (str(k).begins_with("e_sami_khan") or str(k).begins_with("e_sami_lion")) and not str(k).ends_with("_white"):
			o[k] = true
	return o


## 照正式局先过一遍登场前那 30 秒该备的
func _twin_ready(fx) -> void:
	g.spawner._pre_idx = g.spawner.boss_idx + 1
	g.spawner._pre_group = ["khan", "lion"]
	for i in 200:   # 30 秒里隔 0.15 秒备一样，正好这么多次
		fx.canon.ahead_t = 0.0
		fx.canon.get_ready(fx)
	g.spawner._pre_idx = g.spawner.boss_idx


func _ai_moves(sc, b: Dictionary) -> Array:
	var out: Array = []
	if SEA.has(b.type):
		for q in SEA[b.type]:
			out.append([b, str(q[0]), func(e, d, l): return _sea_cast(sc, e, q, d, l)])
		return out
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
	if b.type in ["shaman", "shaman2"]:
		out.append([b, "部族应和", func(e, _d, _l):   # 12-22 docs/448 A2：<33% 空拍的部族应和原来从没量过；演示挡了空拍，这里单独演一招（_ai_prep 把生命设到 0.3）
			sc._chorus_pre(e)
			sc.later(e, sc.CHORUS_PRE, func(): sc._chorus(e))
			return 1.9])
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
		out.append([b, "注视", func(e, _d, _l):   # 正式局每幕开头自动；演示里关掉了自动的那一次，单独演
			sc._press(e)
			return 1.6])
	return out


## 水月最终 Boss 点名放一招：先把幕数 / 重生摆对，放不出返回 -1（逐帧重试）
## 伊莎玛拉（docs/448 §18）：先是人形，「变身」以后才有招；三幕按 act 换
func _ishar_cast(sc, e: Dictionary, nm: String, act: int, t: float, d: Vector2, l: float) -> float:
	e["ishar_next_at"] = INF   # 演示只看点名的招，不许她自己起连段
	if nm == "人形":
		return t if e.phase == 1 else 0.0
	if e.phase == 1:
		sc.transform_ishar(e)
		return t if nm == "变身" else -1.0
	if g.t < float(e.get("transform_until", 0.0)) or float(e.get("break_t", 0.0)) > 0.0:
		return -1.0
	if int(e.get("gates_passed", 0)) != act:
		e["gates_passed"] = act
		sc.on_gate(e)
		return -1.0
	sc.cards().play(e, nm, d, l)
	return t


func _izu_cast(sc, e: Dictionary, nm: String, act: int, t: float, d: Vector2, l: float) -> float:
	if nm == "学习":   # 扎根：8 秒看它吸，到点自己拔起来
		if not e.has("demo_learn"):
			e["demo_learn"] = true
			e["learn_t"] = t - 2.0
			e["count_max"] = t - 2.0
			e["count_end"] = g.t + t - 2.0
			for k in 3:   # 头一批子代放近一点，看得见它们被收回去
				var o: Dictionary = g.spawner.spawn_enemy("offspring", e.pos + Vector2.from_angle(0.5 + 1.9 * k) * (190.0 + 40.0 * k))
				o.feed = true
				o.feed_to_id = e.id
				o.spd = 60.0
				sc._tame(o)
			return t
		return -1.0
	if e.phase == 1:
		sc.setup_preview_phase2(e)
		sc._izumik_lamps(e)
		return -1.0
	e.invuln = false
	e["izu_next"] = INF   # 只看点名的招，不许它自己起连段
	e["batch_next"] = INF
	if float(e.get("break_t", 0.0)) > 0.0 or e.get("izu_blink") is Dictionary:
		return -1.0
	if int(e.get("gates_passed", 0)) != act:
		e["gates_passed"] = act
		sc.on_gate(e)
		e["izu_next"] = INF
		e["share_all_next"] = INF
		e["izu_wander_n"] = int(e.get("izu_card_n", 0))
		e["izu_wander"] = e.pos
		if nm == "过幕":
			return t
		return -1.0
	match nm:
		"分享·全场":
			sc._share_all(e)
			return t
		"子代化生":
			sc._brood(e)
			return t
		"沉潮闪现":
			sc._blink_start(e, g.zone_c)
			return t
		"结茧":
			var live: Array = []
			for k in 3:
				var o: Dictionary = g.spawner.spawn_enemy("offspring", e.pos + Vector2.from_angle(0.7 + 2.1 * k) * 78.0)
				sc._tame(o)
				live.append(o)
				sc._cocoon(e, o)
			e.batch = live
			return t
		"护群触腕", "海流牵引", "震撼":
			return t if sc.force_move(e, nm, d, l) else -1.0
		"破绽":
			g.combat.start_break(e, 2.4)
			return t
	if sc.PATTERNS.has(nm):
		return t if sc._emit_start(e, nm, d) else -1.0
	return t if sc.force_move(e, nm, d, l) else -1.0


## 圣徒两位（docs/448 §21）：只看点名的招——自己的出招组、押阵、灯油都停着；点到「装填 / 打断」才让他装
func _saint_cast(sc, e: Dictionary, nm: String, act: int, t: float, d: Vector2, l: float) -> float:
	e["gates_passed"] = act
	e.invuln = false
	e["card_ph"] = act
	if float(e.get("break_t", 0.0)) > 0.0 or float(e.get("channel", 0.0)) > 0.0:
		return -1.0
	e["cq"] = []
	e["cq_next"] = INF
	e["guard_t"] = 99.0
	e["ember_t"] = 99.0
	e["reload_t"] = 99.0
	e["ranged_t"] = -99.0
	e.ammo = 3
	e.ai = "ranged"
	e["cds"] = {"hop": INF, "sweep": INF, "lunge": INF}
	match nm:
		"登场":
			g.mech("saint").canon.known.erase(int(e.id))
			e.age = 0.0
		"过幕":
			e["gates_passed"] = act - 1
			e["cr_gp"] = act - 1
			e["gates_passed"] = act
			e["gate_hold"] = true
			g.get_tree().create_timer(1.6).timeout.connect(func(): e["gate_hold"] = false)
		"封锁线":
			e.ammo = 3
			for k in 3:
				g.get_tree().create_timer(1.3 * float(k) + 0.01).timeout.connect(func(): sc._lane_shot(e, (g.ppos - e.pos).normalized(), k))
		"横枪":
			e.ammo = 3
			sc._lane_shot(e, d, 2)
		"押阵":
			e["guard_t"] = 0.0
		"退避":
			sc._hop(e, d, 760.0)
		"余烬":
			e["ember_t"] = 0.0
			g.get_tree().create_timer(1.8).timeout.connect(func(): e["ember_t"] = 99.0)
		"手炮·三连":
			sc._volley(e, d, 0.0)
		"装填", "打断":
			e.ammo = 0
			e.ai = "melee"
			e.wind = 0.0
			e["reload_t"] = 0.0
			e["app_t"] = 9.0
			if nm == "打断":
				g.get_tree().create_timer(1.3).timeout.connect(func(): sc.saint_interrupt(e))
		_:
			if not sc.force_move(e, nm, d, l):
				return -1.0
	return t


## 塑路者（docs/448 §23）：只看点名的招——自己的节拍、连段、铺路都停着
func _path_cast(sc, e: Dictionary, nm: String, act: int, t: float, d: Vector2, l: float) -> float:
	if float(e.get("break_t", 0.0)) > 0.0:
		return -1.0
	var was: int = int(e.get("gates_passed", 0))
	e["gates_passed"] = act
	e.invuln = false
	e["pat_act"] = act
	e["pat_beat"] = INF
	e["cds"] = {"slam": INF, "dash": INF}
	if nm not in ["探路分形", "回流", "踩断", "走回来", "探到生路"]:
		e["path_next"] = INF
	elif e.get("paths", []).is_empty():
		e["path_next"] = minf(float(e.get("path_next", INF)), g.t + 0.3)
		return -1.0
	elif g.t - float(e.paths[0].born) < 0.9:
		return -1.0
	match nm:
		"登场":
			e.erase("cr_in")
			e.age = 0.0
		"生路":
			sc._clear_paths(e)
			e["path_next"] = g.t + 0.4
			if act > 0:
				g.get_tree().create_timer(1.0).timeout.connect(func(): e["path_next"] = g.t + 0.35)
		"探到生路", "走回来":
			for p in e.paths:
				if p.frs.is_empty():
					return -1.0
				p.frs[0].s = maxf(float(p.frs[0].s), 400.0)
		"召分形":
			e["move_n"] = 2
			sc._third(e)
			sc._slam(e, d)
		"踩断":
			for i in e.paths.size():
				var p: Dictionary = e.paths[i]
				g.get_tree().create_timer(0.6 + 0.9 * float(i)).timeout.connect(func():
					if not p.cut and e.paths.has(p):
						sc._cut(e, p, 2, act > 0))
		"过幕":
			e["gates_passed"] = act
			e["cr_act"] = act - 1
			sc.on_gate(e)
			e["path_next"] = INF
			e["gate_hold"] = true
			g.get_tree().create_timer(1.6).timeout.connect(func(): e["gate_hold"] = false)
		"改道":
			sc._dash(e, d)
			g.get_tree().create_timer(1.25).timeout.connect(func(): sc._exec(e, "冲撞折"))
		"定向演化":
			sc._evolve(e, d)
		_:
			if not sc.force_move(e, nm, d, l):
				return -1.0
	if was != act and nm != "过幕":
		e["cr_act"] = act
	return t


## 接潮三只（docs/448 §24）：只看点名的招——两具的节拍、连段、连线都停着
func _pair_cast(sc, e: Dictionary, nm: String, act: int, t: float, d: Vector2, l: float) -> float:
	var m = e.get("partner")
	if float(e.get("break_t", 0.0)) > 0.0 or e.get("coma", false) or m != null and m.get("coma", false):
		return -1.0
	var was: int = int(e.get("gates_passed", 0))
	for o in [e, m]:
		if o == null:
			continue
		o["gates_passed"] = act
		o["pat_act"] = act
		o["pat_beat"] = INF
		o["link_next_at"] = g.t + 99.0
		o["swap_next"] = INF
		o.invuln = false
		o["cds"] = {}
		for k in ["pair_combo", "pillar", "solo_fan", "solo_ring", "bless", "summon", "sweep", "breath", "leap", "combo", "burst", "fan"]:
			o.cds[k] = INF
	if was != act and nm != "过幕":
		for o in [e, m]:
			if o != null:
				o["cr_act"] = act
	match nm:
		"登场":
			for o in [e, m]:
				if o != null:
					o.erase("cr_in")
					o.age = 0.0
		"祝福":
			m.hp = float(m.maxhp) * 0.5
			e.cds.erase("bless")
		"召潮":
			m.hp = float(m.maxhp)
			e.cds.erase("summon")
		"单放":
			e["solo_at"] = g.t + 0.3
			sc.pose(e, 0.3)
		"镜潮", "交错潮环", "换位潮墙", "双螺潮":
			e["pat_beat"] = g.t + 0.5
			e["beat_n"] = 0 if nm in ["镜潮", "换位潮墙"] else 1
			e.erase("told_beat")
			g.get_tree().create_timer(0.9).timeout.connect(func(): e["pat_beat"] = INF)
		"换位":
			e["swap_next"] = 0.0
		"过幕":
			for o in [e, m]:
				if o != null:
					o["cr_act"] = act - 1
			g.combat.start_break(e, 1.2)
		"假死", "搭档假死":
			var o: Dictionary = e if nm == "假死" else m
			o["revives"] = 0
			o.hp = 0.0
			g.bai.boss(o.type).on_lethal(o)
		_:
			if not sc.force_move(e, nm, d, l):
				return -1.0
	return t


func _sea_cast(sc, e: Dictionary, q: Array, d: Vector2, l: float) -> float:
	var nm: String = str(q[0])
	var act: int = int(q[1])
	if e.type == "izumik":
		return _izu_cast(sc, e, nm, act, float(q[2]), d, l)
	if e.type == "ishar":
		return _ishar_cast(sc, e, nm, act, float(q[2]), d, l)
	if e.type in ["carmen", "iberia"]:
		return _saint_cast(sc, e, nm, act, float(q[2]), d, l)
	if e.type == "path":
		return _path_cast(sc, e, nm, act, float(q[2]), d, l)
	if e.type in ["bishop", "archon", "immortal"]:
		return _pair_cast(sc, e, nm, act, float(q[2]), d, l)
	e.erase("seal_t")
	if act < 3:
		e["gates_passed"] = act
	elif e.phase == 1 and not (e.type == "paranoia" and nm == "坠落"):
		if nm == "重生":
			sc.on_lethal(e)
			return float(q[2])
		sc.setup_preview_phase2(e)
		return -1.0
	if float(e.get("channel", 0.0)) > 0.0 or float(e.get("break_t", 0.0)) > 0.0 or e.has("stake_cast"):
		return -1.0
	e.invuln = false
	if e.type == "paranoia":
		e["pc_act"] = sc.combos().act(e)   # 幕数是上面硬改的：当场对上，不然下一帧按换幕把刚放的招撤掉
	match nm:
		"登场":   # 从头来一遍：第一眼看见他的那半秒
			var kc = g.mech("knight").canon
			kc.known.erase(int(e.id))
			e.age = 0.0
			return float(q[2])
		"过幕":
			sc.on_gate(e)
			return float(q[2])
		"坠地":
			sc.knock_down(e)
			return float(q[2])
		"打散":
			sc.scatter(e)
			return float(q[2])
		"坠落":   # 过最后一道卡点：从悬着摔下来
			e["gates"] = []
			sc.on_gate(e)
			return float(q[2])
		"结茧":
			e.maxhp = 30000.0
			sc.on_lethal(e)
			e["demo_shell"] = g.t + 6.0   # 6 秒时打破（正式局每秒最多掉四分之一）
			return float(q[2])
		"硬化":
			e["gate_hold"] = true
			e["act_t"] = 0.0
			e["hold_t"] = 0.0
			return float(q[2])
		"再冲锋", "寒冷追击":
			sc._warn(e, "line", 0.8, {"ang": d.angle(), "len": 520.0 if nm == "寒冷追击" else 364.0, "wid": 34.0, "track": 0.0 if nm == "寒冷追击" else 0.35, "act": "dash", "fit_len": true, "name": nm, "dmg": e.dmg * 1.35})
			return float(q[2])
		"三连冲":
			e.kn_z = {"k": 0, "t": g.t}
			sc._charge(e, d)
			e["demo_combo"] = g.t + float(q[2])
			return float(q[2])
		"插枪布柱", "掷枪布柱":
			sc._clear_stakes(e)
			e.stakes = []
			e.stakes_seeded = nm == "掷枪布柱"
			e.stakes_empty_at = g.t - 1.0
			sc.stake_cast_step(e, d, true)
			return float(q[2])
		"撞柱":   # 队长和他之间摆一根，冲过去撞碎
			sc._clear_stakes(e)
			e.erase("stake_cast")
			e.stakes = [{"pos": e.pos + d * 170.0, "until": INF, "born": g.t - 1.0}]
			sc._charge(e, d)
			return float(q[2])
		"脱身跳":
			e.kn_hug = 99.0
			e.kn_leap_at = 0.0
			return float(q[2]) if sc._leap_step(e, DT, d) else -1.0
		"冻结重击":
			sc._frost_hit(e)
			return float(q[2])
	return float(q[2]) if sc.force_move(e, nm, d, l) else -1.0


## 这招在哪一幕（结局 Boss 用 gates_passed 分幕；克雷松回荡段另有 echo）
## --from_act=N：从第 N 幕找起（同一招后面几幕更难的，录后面那幕的样子）
func _ai_act(sc, b: Dictionary, nm: String) -> Array:
	var from := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from_act="):
			from = int(a.substr(11))
	if SEA.has(b.type) or not sc.has_method("moves") or b.type in ["khan", "lion", "blade", "wanderer"]:
		return []
	if b.type == "cresson" and nm == "三重闪现":
		return [2, true]   # 12-22 二次复核 cresson:F3：B11 后三重闪现不在任何幕的招表里（只在回荡段由 _land / on_revive 起），按回荡段状态放（原来回落到一幕）
	for st in [[0, false], [1, false], [2, false], [3, false], [2, true]].slice(from):
		b["gates_passed"] = st[0]
		b["echo"] = st[1]
		for m in sc.moves(b):
			if str(m[0]) == nm:
				return st
	return [0, false]


func _ai_spawn(types: Array) -> Array:
	var bs: Array = []
	var x0 := -120.0
	for t in types:
		var e: Dictionary = g.spawner.new_enemy(str(t), O + Vector2(x0, -60))
		x0 += 240.0
		e.age = 3.0
		e.invuln = false
		e.wind = 0.0
		e.friendly = false
		e.hp = 1e9
		e.maxhp = 1e9
		e.busy_t = g.t + 2.0
		g.enemies_sys.admit(e)   # 12-22 docs/448 A3：走正式登记（by_id），双王 mate_of 才找得到对方（原来直接 append，两王 t≈103 起都进决胜）
		bs.append(e)
	if bs.size() == 2 and D.ENEMIES.get(str(types[0]), {}).get("pair", false):
		bs[0]["partner"] = bs[1]
		bs[1]["partner"] = bs[0]
	return bs


func _ai_group(key: String) -> void:
	var grp: Array = AI_GROUPS[key]
	setup({"name": "", "dur": 1.0})
	g.zone_frozen = key in AI_FINAL or Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--arena="))
	var fx = g.mech("fx")
	if fx != null:
		fx.sand_floor = false   # 双王沙地由 mech_sand（claude/sami-sand-arena）画；没合入就是雪地
	var twin_on: bool = key == "twin" and fx != null and fx.canon.on() and not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--free="))
	if twin_on:
		_twin_ready(fx)   # 照正式局：先备图，再刷 Boss
	var bs: Array = _ai_spawn(grp[0])
	g.bosses = bs
	g.boss = bs[0]
	if key in ["shaman", "shaman2"]:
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
	for a3 in OS.get_cmdline_user_args():
		if a3.begins_with("--free="):
			await _free_run(key, bs, float(a3.substr(7)))   # 12-22 docs/448 第三步补充：真 AI 选招量具
			return
	var plan: Array = []
	for b in bs:
		var sc = g.bai.boss(b.type)
		for m in _ai_moves(sc, b):
			if "--skip_dup" in OS.get_cmdline_user_args() and m[1] in AI_SKIP.get(key, []):
				continue
			if not _ai_only().is_empty() and not (m[1] in _ai_only()):
				continue
			plan.append(m)
	var planned := false
	for a4 in OS.get_cmdline_user_args():
		if a4.begins_with("--plan="):   # 只放名单里的招，照名单的顺序，写两遍就放两遍（样张录像用）
			planned = true
			var all: Array = plan
			plan = []
			for nm in a4.substr(7).split(",", false):
				plan.append_array(all.filter(func(m): return str(m[1]) == nm))
				if nm.begins_with("倒下·"):   # 双王：倒下·khan / 倒下·lion，让这一位照正式局倒下（定格 3 秒后剩下那位进决胜），录兵器留场和决胜用
					plan.append_array(bs.filter(func(b): return "倒下·" + str(b.type) == nm).map(func(b): return [b, nm, Callable()]))
	if "--smoke" in OS.get_cmdline_user_args():
		plan = plan.slice(0, 2)   # 快检冒烟（check.py sami_boss_demo）：每组只演前 2 招
	var ang := PI * 0.5
	var next_t: float = g.t + 1.8
	if key == "will" and "--will_all" not in OS.get_cmdline_user_args():
		var mate0 = g.squad.add("lappland", false)   # 自然涌动只选队友：开场先补一名队友，入队那 3 秒多的登场态在第一招前走完（录像剪掉这段）
		if mate0 != null:
			mate0.pos = g.ppos + Vector2(-45, 45)
		next_t = g.t + 5.5
	var mi := 0
	var cur := ""
	var cur_nm := ""   # 标题上显示的招名（照原作改名的招，will.gd _move_nm）
	var end_t := INF
	var amb := "--amb" in OS.get_cmdline_user_args()   # 木裂常驻层（黑雪 + 霜息主拍）照常放
	var fervor := -1   # --fervor=N：哈兰的战意一直压在 N 层（录他身上随层数变的画面；真局里打中队长才涨）
	for a1 in OS.get_cmdline_user_args():
		if a1.begins_with("--fervor="):
			fervor = int(a1.substr(9))
		elif a1.begins_with("--hp="):   # 从几成血开始演（半血后才有的画面）
			for b in bs:
				b.hp = float(b.maxhp) * float(a1.substr(5))
	var tail := 0.5 if "--smoke" in OS.get_cmdline_user_args() else 2.5
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--tail="):
			tail = float(a2.substr(7))   # 最后一招后再录几秒（常驻条要看几轮）
	var prev_p: Vector2 = g.ppos
	var turn: Array = [g.facing, g.t]   # 队长正往哪边走（_lead_look）
	for a5 in OS.get_cmdline_user_args():
		if a5.begins_with("--rec="):
			_rec_dir = a5.substr(6)
		elif a5.begins_with("--lead="):
			next_t = g.t + float(a5.substr(7))   # 第一招前空走几秒（等沙地铺满、入场动作做完）
	var bul_n := 0     # 12-16 §18：每招弹数 / 同屏峰值（招间切换时打印上一招）
	var bul_pk := 0
	var bul_all := 0
	var bul_t0: float = g.t
	var bul_shape := ""   # 峰值那一帧各弹形 / 来源的颗数（排查用）
	var src := _src_new(g.t)   # 12-22 docs/448 A5：按来源分开（本招 / 压力层·常驻层（弹带 lay）/ 上一招残留）
	var try_t0 := -1.0   # 当前这招第一次放不出的时刻（逐帧重试）
	while g.t < end_t:
		var t_prev: float = g.t
		g.t += DT
		g.hp = g.max_hp
		_lamp()
		g.zone_r = 520.0 if SEA.has(bs[0].type) or str(D.ENEMIES[bs[0].type].get("role", "")) == "boss" and bs[0].type in ["izumik", "ishar", "paranoia"] else 2400.0   # 骑士的长驱冲锋 / 绕场要真场地
		g.zone_next_r = g.zone_r
		g.invuln = maxf(0.0, g.invuln - DT)
		g.hurt_flash = maxf(0.0, g.hurt_flash - DT)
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
		prev_p = g.ppos   # 博士不在这里摆：update_visuals 里的 doctor.update_follow 让 ta 跟在队长身后，同正式局
		for b in bs:
			if b.type in ["will", "lead"]:
				if g.t < next_t or end_t != INF:   # 收尾那几秒也不让 Boss 自己挑招（常驻条 --tail 时会自己出招混进来）
					b.busy_t = maxf(float(b.get("busy_t", 0.0)), maxf(next_t, minf(end_t, g.t + 1.0)) + 0.5)
			else:
				_ai_hold(b)
				if fervor >= 0 and b.type == "khan":
					b["fervor"] = fervor
					b["fervor_t"] = g.t
				if planned and g.has_meta("twin_ctl"):
					(g.get_meta("twin_ctl") as Dictionary)["swap_t"] = 1e9   # 双王一幕到点自己放的拖圈大招也压住
			if b.type == "cresson":
				for dv in b.get("devs", []):
					dv.cd = 1e9   # 演示只看招式：稳定设施不被队长路过触发（光柱 / 花苞稳定场是主轴画面，另录）
					dv.charge = -1.0
			if b.type == "will":
				b["press_act"] = g.bai.boss("will").act_i(b)   # 演示只看招式本身：关掉幕开头的本体南压与三幕召怪
				b["call_t"] = 1e9
			if b.type == "lead" and not amb:
				b["amb_acc"] = -1e9   # 12-09 协调人「一条一招」：常驻黑雪 + 霜息主拍（每 5 秒自动）在招式条里关掉，另加 --amb 单独录一条「常驻」
				b["breath_t"] = 1e9
		if g.t >= next_t and end_t == INF:
			if mi >= plan.size():
				end_t = g.t + tail
			else:
				var it: Array = plan[mi]
				var b: Dictionary = it[0]
				if str(it[1]).begins_with("倒下·"):
					b.hp = 1.0
					g.combat.last_hold_end(b)
					print("SAMI_FX_DEMO_MOVE frame=%d t=%.2f %s busy=3.00" % [Engine.get_frames_drawn(), g.t, it[1]])
					mi += 1
					next_t = g.t + 3.4
					continue
				var sc = g.bai.boss(b.type)
				var st: Array = _ai_act(sc, b, str(it[1]))
				if not st.is_empty():
					b["gates_passed"] = st[0]
					b["echo"] = st[1]
					if b.type == "will":
						b["press_act"] = sc.act_i(b)
				_ai_prep(b, str(it[1]))
				var dv: Vector2 = g.ppos - b.pos
				# 12-22 第三步补充 P0：走 sami_boss.cast（共用出招入口），§19 #3 让路和正式局一样由招自己记，演示不再补写 bg_quiet
				var busy: float = float(sc.cast(b, [str(it[1]), 0.0, 0.0, 9999.0, it[2]], dv.normalized(), dv.length())) if sc.has_method("cast") else float((it[2] as Callable).call(b, dv.normalized(), dv.length()))
				if busy < 0.0 and b.type not in ["will", "lead"]:
					# 12-22 docs/448 A1：放不出（降下国度等处刑后的空拍、三重闪现等落地、逆历等场上有弹…）就逐帧重试，上一招的计数窗照常延续
					if try_t0 < 0.0:
						try_t0 = g.t
					if g.t - try_t0 < AI_RETRY:
						next_t = g.t
					else:
						print("SAMI_FX_DEMO_SKIP %s tried=%.1f" % [str(it[1]), g.t - try_t0])
						try_t0 = -1.0
						mi += 1
						next_t = g.t + 0.1
				else:
					mi += 1
					try_t0 = -1.0
					if cur != "":
						print("SAMI_FX_DEMO_BUL %s spawned=%d peak=%d shapes=%s" % [cur, bul_n, bul_pk, bul_shape])
						print(_src_line(cur, src, bul_pk))
					bul_n = 0
					bul_pk = 0
					src = _src_new(g.t)
					cur = str(it[1])
					cur_nm = str(sc._move_nm(cur)) if sc.has_method("_move_nm") else cur
					print("SAMI_FX_DEMO_MOVE frame=%d t=%.2f %s busy=%.2f pf=%d" % [Engine.get_frames_drawn(), g.t, cur, busy, Engine.get_process_frames()])   # 录像剪头用（帧号 ≈ --write-movie 帧序）
					if busy < 0.0:
						next_t = g.t + 0.1
						cur = ""
					else:
						_ai_after(sc, b, cur, busy)
						next_t = g.t + maxf(busy, 1.0) + 1.4
		g.enemies_sys.build_grid()
		var nfx: int = g.fx.size()
		g.enemies_sys.update(DT)
		g.vfx.mark_enemy_fx(nfx)
		g.shots.step(DT)
		g.tele.update_warns(DT)
		var alive := 0
		var vh: Vector2 = Vector2(640, 360) / g.cam.zoom.x   # 同屏 = 当前镜头视野内（16:9 口径加 --bal=render/view_h_desk=1920）
		var mv_now := 0
		var old_now := 0
		var lay_now := {}
		var lay_new := 0   # 12-22 二次复核 M2：压力层拆「窗内新生」/「窗前残弹」（原来带 lay 的弹不看出生时刻，窗前残弹也算进压力层峰值）
		var lay_old := 0
		for eb in g.ebullets:
			if eb.life > 0.0:
				var dd: Vector2 = (eb.pos as Vector2) - g.cam.position
				var born: float = float(eb.get("born", -1.0))
				var ly: String = "" if eb.has("spill") else str(eb.get("lay", ""))
				if absf(dd.x) < vh.x and absf(dd.y) < vh.y:
					alive += 1
					if ly != "":
						lay_now[ly] = int(lay_now.get(ly, 0)) + 1
						if born >= float(src.t0):
							lay_new += 1
						else:
							lay_old += 1
					elif born >= float(src.t0):
						mv_now += 1
					else:
						old_now += 1
				if born > t_prev:
					bul_n += 1
					if ly != "":
						src.lay_sp[ly] = int(src.lay_sp.get(ly, 0)) + 1
					else:
						src.mv_sp = int(src.mv_sp) + 1
		_src_peak(src, mv_now, old_now, lay_now, lay_new, lay_old)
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
		title.text = "%s · %s" % [grp[1], cur_nm] if cur != "" else str(grp[1])
		g.vfx.update(DT)
		g.fx = g.fx.filter(func(f): return f.life > 0.0)
		for op in g.squad.ops:
			if not op.is_leader and g.t < float(g.squad.hold_until.get(str(op.id), 0.0)):
				op.anim_t += DT
				continue   # 被意志「自然涌动」冻住的队友站在原地（同正式局 squad.update），解冻后再跟回队长身边
			op.pos = g.ppos if op.is_leader else g.ppos + Vector2(-45, 45)
			op.anim_t += DT
		if _rec_dir != "":
			_lead_look(turn)
		g.cam.zoom = base_zoom
		var mid: Vector2 = g.ppos
		for b in bs:
			mid += b.pos
		var cam_p: Vector2 = (mid / float(bs.size() + 1)).lerp(g.ppos, 0.35).round()
		if _rec_dir != "" and bs[0].type != "will":   # 录像：Boss 瞬移时取景的中点一步跳开上百像素，镜头匀着跟过去（游戏里镜头跟队长，没有这一下）
			cam_s = cam_p if cam_s == Vector2.INF else cam_s + ((cam_p - cam_s) * 0.18).limit_length(14.0)
			cam_p = cam_s.round()
		if bs[0].type != "will":
			g.view_override = cam_p   # 12-22 docs/448 A6：update_visuals 按 view_center（= view_override）摆镜头，要先设好；原来先摆后设，非意志组的镜头和计数框一直冻在队长出生点
		g.cam.position = cam_p
		g.world.update_visuals(DT)
		if bs[0].type == "will":
			g.cam.position = ((g.ppos + bs[0].pos) * 0.5).round()   # 意志：镜头取 Boss 与队长正中（update_visuals 会按队长重设镜头），整排冰柱都在画面里
		else:
			g.cam.position = cam_p
		if _rec_dir != "":
			g.cam.force_update_scroll()   # 光照层按这一帧的镜头取景；不催一下它慢一帧，镜头一快边上就露一条没压暗的亮边
		g.view_override = g.cam.position   # 12-16 协调人：地砖区块按 view_center 铺，镜头被挪开后要同步，否则屏幕一侧露出没铺地砖的暗条
		g.queue_redraw()
		g.fx_add.queue_redraw()
		g.fg.queue_redraw()
		if g.foe_top != null:
			g.foe_top.queue_redraw()
		var had: Dictionary = _twin_strips() if twin_on else {}
		await get_tree().process_frame
		if twin_on:
			for k in _twin_strips():
				if not had.has(k):
					_late[k] = snappedf(g.t, 0.1)
		if _rec_dir != "":
			_rec_shot()
	_rec_done()
	if cur != "":
		print("SAMI_FX_DEMO_BUL %s spawned=%d peak=%d" % [cur, bul_n, bul_pk])
		print(_src_line(cur, src, bul_pk))
	print("SAMI_FX_DEMO_BUL_ALL peak=%d" % bul_all)
	print("SAMI_FX_DEMO_AI group=%s moves=%d" % [key, plan.size()])


## ---- 12-22 docs/448 第三步补充：「真 AI 选招」量具（--free=<每幕秒数>，配 --ai --boss=<组>）。
## 不强制出招、不挡 Boss 自己挑招（pick / 出招组 / 主拍 / 双王导演都照正式局），按幕各跑 free_s 秒（每幕先空跑 4 秒不计，回荡段 6 秒），
## 队长同演示：离最近的 Boss 约 240 绕圈、不掉血。每幕一行 SAMI_FREE：
##   quiet = §19 #3 让路（bg_quiet）占比；bul = 同屏 Boss 弹（镜头视野内）均值 / 峰值；lay = 只算带 lay 的压力层·常驻层；
##   lays = 各层每分钟 [轮数, 颗数]（同层两颗隔 ≥0.25 秒算新一轮）；moves = 各招每分钟出手次数（12-22 二次复核 M1：按出手记 e.cast_n，
##   sami_boss.note_cast；原来按冷却表 cds 变动记，漏组内招 / 克雷松三重闪现 / 双王一幕拖圈大招；藤蔓主拍按 vb_n 记「主拍」）。
## 每幕另一行 SAMI_FREE_THR = 威胁当量（393 §15.16，算法同 boss_bench thr_avg / thr_peak：全场每颗 Boss 弹 r / 5——0 档弹抬到 r 6 后计 1.2、1 档 1.4、
##   2 档 2.0、3 档 2.4；每个没结算的伤害预警计 3）：均值 / 峰值 / 90 分位，warn = 其中预警、lay = 其中压力层·常驻层的均值，
##   by = 按来源的均值（弹记这只 Boss 最近一次出手的招，带 lay 的记层名；预警记自己的招名）
## 双王另有「决胜·路加」（哈兰先倒）、「决胜·哈兰」（路加先倒，换一对新的）两段：1 秒后让一位照正式局倒下，定格 3 秒 + 再空跑 4 秒后开始计。
## 只量某几幕：--acts=<从 0 起的序号，逗号分开>，例：--boss=twin --free=120 --acts=3,4
## 每幕再一行 SAMI_FREE_IN = 只数离场心 FREE_IN_R（520，结局 Boss 真场地的半径）以内的弹（预警照旧全算）：当量均值 / 峰值 / 90 分位、场内弹数均值 / 峰值、
##   out = 全场当量里落在场外的比例。中期 Boss 没有圈，这一行和全场一样。演示把场地推到 2400，弹会飞出真场地，SAMI_FREE_THR 偏高，docs/448 §8.6 起按这一行看（协调人 12-22）
## 时间线：--thrlog=<目录> 每幕另写一个 <组>_<幕序号>.json = {"dt", "thr": 每帧当量, "thr_in": 每帧场内当量, "bul_in": 每帧场内弹数, "spill_in": 其中的余波弹数,
##   "beat": 每帧在第几拍（雪祀 0–3，别的 Boss −1；查余波进没进空拍）, "casts": [[秒, 种类, 招名], …]}（秒从开始计起算），
##   拟补弹时把余波离线叠上去估均值 / 峰值用（docs/448 §8）
## 利刃 / 游荡者另一行 SAMI_FREE_EXEC：xquiet = 处刑静场（_quiet 为真，含 A 档让路）占比，beats = 每分钟处刑次数（beat_n 增量）（二次复核 blade:F6）。
## 让路档位缺省 0（只关让路）；量 1 档 / 半档加 --bal=boss/<knob>_bg_quiet=1 / 0.5；视野同 §7：--bal=render/view_h_desk=1920
## ---- 补弹（docs/448 §8，协调人 12-22）的附加量法，不给就和原来一样：
## --arena=<半径>：真场地（结局 Boss 520，场心 = 原点）；不给 = 2400。给了就同正式局一样每帧清掉散了的弹。中期 Boss 正式局没有圈，不用给（给了就照旧冻结、队长走不出 470）
## --walk=stand|along|out|bot：队长走法，180 px/秒（减速照吃）。stand 一直站着；along / out 预警画到身上时先走到最近的干净出口，结算后 1.6 秒沿线（圈 = 切向）跑 / 背着线（圈心）往外直跑，
##   没招时照旧绕圈；bot = 测试机器人（master：躲预警、躲弹、会冲刺）
## --path=<秒>:<x>:<y>,…：队长照这些点匀速走（秒从开录起算，能走出圈），盖过 --walk；--cam=lead：镜头跟队长，同正式局（录场外那一圈用）
## --cold：圈外照正式局积寒冷 / 冻结（最终 Boss 时的第五圈）；身上越重走得越慢、冻住就站着，--path 的时间跟着往后推（docs/448 §10.16）；--hud：界面也画（头上的字、场外提示）
## --ladder=<k>：跑完比各幕的场内当量，每幕该是上一幕的 k 倍以上，打一行 SAMI_LADDER（用户 12-24「每个阶段都更难」，docs/448 §12.6）
## --seed=<n>：换敌人随机流的种子；--rec=<目录>：（开窗口跑）只存计数段的帧 f00000.png …，标题只写 Boss 名和幕名
## 出了余波的幕另有一行 SAMI_FREE_SPILL：n = 每招余波颗数；waves / hit = 一共几把（一次出手的余波算一把，不管分几簇、先后几拨；回声另算）、碰到队长的几把（中弹率 rate = 两者之比）；touch = 碰到几颗（含受击无敌里挡掉的）；
##   dmg = 单颗真扣血占最大生命的最小 / 最大。再一行 SAMI_FREE_SPMV 按招分列：[把数, 碰到队长的把数, 实际飞的时间 ÷ 该飞的时间, 飞出圈散掉的比例]
func _free_acts(key: String) -> Array:
	match key:
		"twin":
			return ["一幕", "二幕", "三幕", "决胜·路加", "决胜·哈兰"]
		"knight":
			return ["一幕", "二幕", "三幕", "重生"]
		"cresson":
			return ["一幕", "二幕", "三幕", "回荡段"]
		"will":
			return ["一幕", "二幕", "三幕", "叹息段"]
		"lead":
			return ["一幕", "二幕", "三幕", "末段"]
		"izumik", "path":
			return ["一幕", "二幕", "三幕"]
		"paranoia":
			return ["一幕", "二幕", "三幕", "二阶段", "破茧后"]
		"ishar":
			return ["人形", "一幕", "二幕", "三幕"]
	return ["一幕", "二幕"]


## 换幕：清掉上一幕留在场上的弹（预警不清：钻地 / 跳跃这类状态靠预警结算回调收尾，清了会卡住），卡点清空（不让 act_max / 阶段护盾插手），
## 幕内计时归零；返回这一幕先空跑几秒（上一幕的预警在这段里结算完）
func _free_set_act(bs: Array, key: String, ai: int) -> float:
	for eb in g.ebullets:
		eb.life = 0.0
		eb["sp_wi"] = 0   # 上一幕的余波不记到这一幕
	if key == "twin" and ai >= 3:
		if ai == 4 or bs.size() < 2:   # 决胜·哈兰：上一段的路加撤掉，换一对新的
			for b in bs:
				b.dead = true
			g.warns.clear()
			g.enemies = g.enemies.filter(func(e): return not e.dead)
			bs.assign(_ai_spawn(AI_GROUPS[key][0]))
			g.bosses = bs
			g.boss = bs[0]
		for b in bs:
			b["gates"] = []
			b.hp = float(b.maxhp) * 0.2
		_free_fall = {"who": "khan" if ai == 3 else "lion", "t": g.t + _fall_lead()}
		return _fall_lead() + 3.0 + 4.0
	for b in bs:
		b["gates"] = []
		b["last_done"] = true
		b["act_t"] = 0.0
		match key:
			"twin":
				b.hp = float(b.maxhp) * [1.0, 0.5, 0.2][ai]   # 双王按两王合计血量分幕（>66% / >33% / 其余）
			"cresson":
				if ai >= 3:
					if not b.has("cps"):
						g.bai.boss("cresson").step(b, 0.0, Vector2.DOWN, 300.0, false, null)   # 只量回荡段（--acts=3）时 Boss 还没走过一帧：先让它把落点建好
					if "--fall" in OS.get_cmdline_user_args():   # 录倒下和复起：站着录 1.5 秒再倒（_free_fall 同双王决胜段）
						b.hp = float(b.maxhp) * 0.2
						_free_fall = {"who": "cresson", "t": g.t + 5.5}
						return 4.0
					g.bai.boss("cresson").on_lethal(b)   # 回荡段照正式局走：倒下 3 秒后复活（on_revive 起三重闪现）
					return 6.0
				b["gates_passed"] = ai
			"will":
				b["gates_passed"] = ai
				if ai >= 3:
					b.hp = float(b.maxhp) * 0.03   # 叹息段直接从最后 3% 起：崩落 → 叹息 → 注视
					if not b.has("call_t"):
						b["call_t"] = g.t + 8.0   # 正式局三幕就开始数了，不会和进段同一帧
			"shaman", "shaman2":
				b["gates_passed"] = ai
				b.hp = float(b.maxhp) * (1.0 if ai == 0 else 0.5)
			"knight":
				b.erase("seal_t")
				if ai >= 3:
					if "--fall" in OS.get_cmdline_user_args() or b.phase == 2:   # 录重生：站着打 3 秒再倒
						_free_fall = {"who": b.type, "t": g.t + 3.0}
					else:
						g.bai.boss(b.type).on_lethal(b)
				else:
					b["gates_passed"] = ai
					if ai > 0:
						g.bai.boss(b.type).on_gate(b)
			"blade", "wanderer":
				b["gates_passed"] = ai
				if "--fall" in OS.get_cmdline_user_args():   # 录倒下：站着打 4 秒再倒
					_free_fall = {"who": b.type, "t": g.t + 4.0}
			_:
				if key in SEA_KEYS:
					if key == "ishar" and b.phase == 1 and ai > 0:   # 0 = 人形，1–3 = 转化后三幕
						g.bai.boss("ishar").transform_ishar(b)
					if key == "izumik":
						b["learn_t"] = 5.0 if ai == 0 else 0.1   # 扎根学习 20 秒太长，5 秒够看
						b.count_end = g.t + b.learn_t
						b.count_max = 20.0
						if ai > 0:   # 后两幕从二阶段开始：灯柱照正式局换幕那样重排
							g.bai.boss("izumik").setup_preview_phase2(b)
							g.bai.boss("izumik")._izumik_lamps(b)
							b["gates_passed"] = ai
							g.bai.boss("izumik").on_gate(b)
					var gp: int = maxi(0, ai - 1) if key == "ishar" else ai
					b["gates_passed"] = gp
					if key == "paranoia":   # 卡点清空时 on_gate 会直接落地：前三幕只记幕数，第四段才落地
						if ai >= 3:
							g.bai.boss(b.type).on_gate(b)
							if ai >= 4:   # 茧没打破、自己挣出来以后
								b["cocoon_done"] = true
								b["gaze_bonus"] = 1
							if "--fall" in OS.get_cmdline_user_args():   # 录结茧：站着打 4 秒再归零
								_free_fall = {"who": b.type, "t": g.t + 4.0}
					elif gp > 0:
						g.bai.boss(b.type).on_gate(b)
					if (ai >= 3 and key == "ishar" or ai >= 2 and key == "izumik" or ai >= 1 and key in ["carmen", "iberia", "path", "pair", "pair2", "pair3"]) and "--fall" in OS.get_cmdline_user_args():   # 录倒下：站着打 4 秒再倒
						_free_fall = {"who": b.type, "t": g.t + (14.0 if key in ["carmen", "iberia"] else 4.0)}
				else:
					b["gates_passed"] = ai
	return 4.0


var _free_fall: Dictionary = {}   # 双王决胜段：{"who": 先倒的那位, "t": 倒下时刻}


## 双王决胜段进段多久后倒下（缺省 1 秒）。--fall_lead=5 配 --from_start：等沙地铺满、开场对撞演完再倒，从倒下前 1 秒录起；
## --fall_rec=12 改成从倒下前 12 秒录起（带上三幕的尾巴，连着看一位倒下、另一位换形态）
func _fall_lead() -> float:
	return _fall_arg("--fall_lead=")


func _fall_rec() -> float:
	return minf(_fall_arg("--fall_rec="), _fall_lead())


func _fall_arg(k: String) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k):
			return maxf(1.0, float(a.substr(k.length())))
	return 1.0


const FREE_IN_R := 520.0   # 结局 Boss 真场地半径（enemies.json arena_r / boss/arena_r）


## 队长走法（--walk）；brush = 同 out，再加上：石像够得着、冲刺好了就冲过去拂雪（木裂的战士碑林）
const WALK_SPD := 180.0
var _wk := {}               # 最近一次结算的招：{"t", "d": 离危险区边, "n": 往外, "u": 沿线 / 切向}
var _wk_live: Array = []    # 上一帧还没结算的伤害预警
var _wk_to := Vector2.INF   # 正在往哪个出口躲
var _wk_ph := ""            # 这一帧在做什么：避 = 往出口走，跑:<招> = 那招结算后往外 / 沿线跑，绕 = 没事绕圈，站


## 一条预警对站在 p 的队长（缺省现在的位置）：[离危险区边多远（负 = 在里面）, 往外的方向, 沿线 / 切向的方向（朝场心那头）]
func _walk_geo(w: Dictionary, p := Vector2.INF) -> Array:
	if p == Vector2.INF:
		p = g.ppos
	var d: Vector2 = p - (w.pos as Vector2)
	var ina: Vector2 = O - p
	if str(w.shape) == "line":
		var u := Vector2.from_angle(float(w.ang))
		var nv: Vector2 = u.orthogonal()
		var off: float = (d - u * clampf(d.dot(u), 0.0, float(w.len))).length()
		return [off - float(w.wid) - 12.0, nv if d.dot(nv) >= 0.0 else -nv, u if ina.dot(u) >= 0.0 else -u]
	var r: float = d.length()
	var rd: Vector2 = d / r if r > 1.0 else Vector2.RIGHT
	var tn: Vector2 = rd.orthogonal()
	if ina.dot(tn) < 0.0:
		tn = -tn
	if str(w.shape) == "cone":
		var da: float = angle_difference(float(w.ang), d.angle())
		var side: float = (float(w.half) - absf(da)) * r   # 离扇边的弧长（正 = 在扇里）
		if r < float(w.r) + 12.0 and side > 0.0 and side < float(w.r) - r:
			return [-side, -rd.orthogonal() * (1.0 if da >= 0.0 else -1.0), rd]
		return [maxf(r - float(w.r) - 12.0, -side), rd, tn]
	return [r - float(w.r) - 12.0, rd, tn]


var _br := {}               # --walk=brush：正冲过去拂的那尊石像；冲了几次、几次没拂掉
var _br_n := 0
var _br_bad := 0


## 这一帧走到哪（orbit = 原来绕圈该走到的点）
func _walk_np(walk: String, bs: Array, bot, orbit: Vector2) -> Vector2:
	var sp: float = WALK_SPD * g.combat.move_mult(1.0)
	_wk_ph = {"stand": "站", "bot": "高手"}.get(walk, "绕")
	if walk == "stand":
		return g.ppos
	if walk == "bot":
		var mvv: Vector2 = bot.move(DT)
		g.move_in = mvv
		if g.autotest_sys.want_dash:
			g.autotest_sys.want_dash = false
			g._try_dash()
		var np: Vector2 = g.ppos + mvv.limit_length(1.0) * sp * DT
		g.dash_cd = maxf(0.0, g.dash_cd - DT)
		if g.dash_t > 0.0:
			g.dash_t -= DT
			np += g.dash_dir * g.dash_dist() / g.DASH_TIME * DT
			g.invuln = maxf(g.invuln, 0.05)
		return np
	if walk == "brush":
		g.dash_cd = maxf(0.0, g.dash_cd - DT)
		if g.dash_t > 0.0:
			g.dash_t -= DT
			g.invuln = maxf(g.invuln, 0.05)
			return g.ppos + g.dash_dir * g.dash_dist() / g.DASH_TIME * DT
		if not _br.is_empty():   # 刚才那一冲：拂掉了没有，它那根荆棘还在不在
			_br_n += 1
			_br_bad += int(not _br.has("off") or g.warns.any(func(w): return not w.done and str(w.get("lc", "")) == "oath" and (w.pos as Vector2).distance_to(_br.pos) < 6.0))
			_br = {}
		var bo := {}   # 最近那尊还盖着雪的石像：先走近到差一次冲刺，立满 0.8 秒再冲（人也要看一眼才按）
		for b in bs:
			for o in b.get("obst", []):
				if o.has("lc_v") and not o.has("off") and float(o.until) - g.t > 0.5 and (bo.is_empty() or g.ppos.distance_to(o.pos) < g.ppos.distance_to(bo.pos)):
					bo = o
		if not bo.is_empty() and g.dash_ready():
			var bd: float = g.ppos.distance_to(bo.pos)
			if bd < g.dash_dist() + 10.0 and float(bo.until) - g.t < 3.2:
				g.move_in = (bo.pos - g.ppos).normalized()
				g._try_dash()
				_br = bo
				return g.ppos
			if bd < 300.0 and bd > g.dash_dist():
				return g.ppos + (bo.pos - g.ppos).normalized() * sp * DT
	var fin: Array = _wk_live.filter(func(w): return w.done)
	for w in fin:
		var q: Array = _walk_geo(w)
		var x := 0   # 往外跑 220 会横穿几条同时结算的线
		for w2 in fin:
			if str(w2.shape) == "line" and not is_same(w, w2):
				x += int(Geometry2D.segment_intersects_segment(g.ppos, g.ppos + (q[1] as Vector2) * 220.0, w2.pos, (w2.pos as Vector2) + Vector2.from_angle(float(w2.ang)) * float(w2.len)) != null)
		var sc: float = float(q[0]) + 1000.0 * float(x)
		if float(q[0]) < 220.0 and (_wk.is_empty() or g.t - float(_wk.t) > 0.25 or sc < float(_wk.d)):
			_wk = {"t": g.t, "d": sc, "n": q[1], "u": q[2], "mv": str(w.get("mv", w.get("name", "")))}
	_wk_live = []
	var soon: Array = []   # 1.2 秒内要结算的
	for w in g.warns:
		if w.done or float(w.get("dmg", 0.0)) <= 0.0 or not bs.any(func(b): return is_same(b, w.owner)):
			continue
		_wk_live.append(w)
		if float(w.dur) - float(w.t) < 1.2:
			soon.append(w)
	var dv := Vector2.ZERO
	if soon.any(func(w): return float(_walk_geo(w)[0]) < 10.0):
		var ok := func(p: Vector2) -> bool: return (p.length() < 470.0 or not g.zone_frozen) and soon.all(func(w): return float(_walk_geo(w, p)[0]) >= 10.0)
		if _wk_to == Vector2.INF or not ok.call(_wk_to):   # 离得最近、对所有预警都干净的出口；还干净就不换
			_wk_to = Vector2.INF
			for i in 12:
				for k in 24:
					var p2: Vector2 = g.ppos + Vector2.from_angle(TAU * float(k) / 24.0) * 20.0 * float(i + 1)
					if _wk_to == Vector2.INF and ok.call(p2):
						_wk_to = p2
		if _wk_to != Vector2.INF:
			dv = (_wk_to - g.ppos).normalized()
			_wk_ph = "避"
	else:
		_wk_to = Vector2.INF
	if dv == Vector2.ZERO and not _wk.is_empty() and g.t - float(_wk.t) < 1.6:
		dv = _wk.u if walk == "along" else _wk.n
		_wk_ph = "跑:" + str(_wk.mv)
	return g.ppos + dv * sp * DT if dv != Vector2.ZERO else orbit


## 存帧（--rec）：画布取帧，线程里写 PNG
var _rec_dir := ""
var _rec_n := 0
var _rec_f0 := 0
var _rec_jobs: Array = []


func _rec_shot() -> void:
	if _rec_n == 0 and "--sfxtrace" in OS.get_cmdline_user_args():   # docs/455：记下每次真正放出的音效，离线混音用（照样静音）
		Sfx.trace_on = true
		_rec_f0 = Engine.get_process_frames()
	var im: Image = get_viewport().get_texture().get_image()
	var path := "%s/f%05d.png" % [_rec_dir, _rec_n]
	_rec_n += 1
	_rec_jobs.append(WorkerThreadPool.add_task(func(): im.save_png(path)))
	if _rec_jobs.size() >= 12:
		WorkerThreadPool.wait_for_task_completion(_rec_jobs.pop_front())


func _rec_done() -> void:
	for j in _rec_jobs:
		WorkerThreadPool.wait_for_task_completion(j)
	_rec_jobs.clear()
	if _rec_dir != "":
		print("SAMI_REC frames=%d" % _rec_n)
		if Sfx.trace_on:
			print("SFXTRACE " + JSON.stringify({"frame0": _rec_f0, "trace": Sfx.trace}))


## --path：t 秒时该在哪（两点之间匀速，头尾停住）
func _path_at(path: Array, t: float) -> Vector2:
	for i in range(1, path.size()):
		if t < float(path[i][0]):
			return (path[i - 1][1] as Vector2).lerp(path[i][1], clampf((t - float(path[i - 1][0])) / maxf(0.01, float(path[i][0]) - float(path[i - 1][0])), 0.0, 1.0))
	return path[-1][1]


## 队长走着时播跑步条、按移动方向转身（只画）。博士跟在队长身后，左右看 g.facing（正式局由 game.gd 按移动写）；
## 走法一秒能转向两次，朝一边跑满 0.4 秒才换，免得 ta 老从队长身上穿过去。turn = [正往哪边跑, 从什么时候起]，就地改
func _lead_look(turn: Array) -> void:
	for op in g.squad.ops:
		op.mv = g.pvel.length()
		op.anim_kind = "run" if op.mv > 40.0 and op.anim_tex("run") != null else "idle"
		op.advance_run_phase(DT)
		if absf(g.pvel.x) > 25.0:
			op._set_face(signf(g.pvel.x), true)
	if absf(g.pvel.x) > 25.0:
		if signf(g.pvel.x) != turn[0]:
			turn[0] = signf(g.pvel.x)
			turn[1] = g.t
		elif g.t - float(turn[1]) >= 0.4:
			g.facing = turn[0]


func _free_run(key: String, bs: Array, free_s: float) -> void:
	var prev_p: Vector2 = g.ppos
	var acts: Array = _free_acts(key)
	var only: Array = []
	var tl_dir := ""
	var ar := 0.0
	var walk := ""
	var lad_k := 0.0
	var lad: Array = []
	var path: Array = []   # --path：[[秒, 位置], …]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ladder="):
			lad_k = float(a.substr(9))
		elif a.begins_with("--acts="):
			only = Array(a.substr(7).split(",", false)).map(func(s): return int(s))
		elif a.begins_with("--thrlog="):
			tl_dir = a.substr(9)
		elif a.begins_with("--arena="):
			ar = float(a.substr(8))
		elif a.begins_with("--walk="):
			walk = a.substr(7)
		elif a.begins_with("--seed="):
			g.rng_enemy.seed = 40122 + int(a.substr(7))
		elif a.begins_with("--rec="):
			_rec_dir = a.substr(6)
		elif a.begins_with("--path="):
			for q in a.substr(7).split(",", false):
				var qf: PackedStringArray = q.split(":")
				path.append([float(qf[0]), Vector2(float(qf[1]), float(qf[2]))])
	var cam_lead: bool = "--cam=lead" in OS.get_cmdline_user_args()
	var cold_m = g.mech("cold") if "--cold" in OS.get_cmdline_user_args() else null
	var late := 0.0   # --path 往后推了几秒
	var bot = load("res://scripts/core/bot.gd").new(g, "master", 1) if walk == "bot" else null
	if walk != "":
		g.speed = WALK_SPD
	for ai in acts.size():
		if not only.is_empty() and not only.has(ai):
			continue
		var t_cnt: float = g.t + _free_set_act(bs, key, ai)
		if "--from_start" in OS.get_cmdline_user_args():   # 从进幕那一刻录起（看幕开头的招，如意志的注视、召唤）
			t_cnt = g.t + (_fall_lead() - _fall_rec() if key == "twin" and ai >= 3 else 0.0)
		var t_end: float = t_cnt + free_s
		var fr := 0
		var qf := 0
		var bsum := 0
		var bpk := 0
		var lsum := 0
		var lpk := 0
		var lay_n := {}
		var lay_r := {}
		var lay_last := {}
		var mv := {}
		var cn0 := {}
		for b in bs:
			cn0[int(b.id)] = (b.get("cast_n", {}) as Dictionary).duplicate()   # cast_n 是整场累加的：每幕从当时的数起算（12-22 协调人：原来从空表起算，第二幕起第一帧把前几幕放过的招全记成刚出手）
		var sp_n := {}    # 余波：招名 → 颗数
		var sp_pl: Array = []   # 每 0.1 秒：PILE_D 里最多挤了几颗余波（_pile）
		var sp_pt: Array = []   # 挤成团的时刻：[第几秒, 几颗, 哪几招]
		var sp_w := 0     # 几把（一次出手的余波算一把，回声另算；批号 = sami_boss.spill_batch）
		var sp_hw := {}   # 碰到队长的那几把
		var sp_h := 0
		var sp_hd: Array = []   # 中弹明细：[余波招名, 弹出来几秒, 队长离场心, 当时在做什么]
		var sp_mv := {}   # 招名 → [把数, 碰到队长的把数, 散掉的颗数, 实际飞的秒数, 该飞的秒数, 飞出圈的颗数]
		var sp_b := {}   # 招名 / 哪只 / 批号 → 第几把
		var sp_d: Array = []
		var vb0 := {}
		var isum := 0.0   # 场内（离场心 FREE_IN_R 以内）的当量 / 弹数
		var iall: Array = []
		var ibul: Array = []
		var isp: Array = []
		var ibeat: Array = []
		var tsum := 0.0
		var tpk := 0.0
		var twn := 0.0
		var tly := 0.0
		var tall: Array = []
		var tcast: Array = []   # --thrlog：[相对秒, 种类, 招名]
		var tby := {}
		var last_mv := {}
		var xq := 0
		var bt0: int = int(bs[0].get("beat_n", 0))
		var bt_n := 0
		var turn: Array = [g.facing, g.t]   # [正往哪边跑, 从什么时候起]
		var bsc = g.bai.boss(str(bs[0].type))
		var exe: bool = str(bs[0].type) in ["blade", "wanderer"]
		while g.t < t_end:
			var t_prev: float = g.t
			g.t += DT
			g.hp = g.max_hp
			_lamp()
			g.zone_r = ar if ar > 0.0 else 2400.0
			g.zone_next_r = g.zone_r
			g.invuln = maxf(0.0, g.invuln - DT)
			g.hurt_flash = maxf(0.0, g.hurt_flash - DT)
			g.state = g.S.PLAY
			if not _free_fall.is_empty() and g.t >= float(_free_fall.t):
				for b in bs.duplicate():
					if str(b.type) == str(_free_fall.who):
						b.hp = 1.0
						if b.type == "cresson":   # 它 3 秒后自己复起，不从场上摘掉
							g.bai.boss("cresson").on_lethal(b)
							continue
						g.combat.last_hold_end(b)   # 照正式局倒下（on_lethal → kill），剩下那位由 twin._on_fall 接手
						if bs.size() > 1 and not b.get("coma", false):   # 接潮组只是假死，还在场上
							bs.erase(b)
				var again: bool = "--fall_twice" in OS.get_cmdline_user_args() and not _free_fall.has("again")   # 骑士：重生 7 秒后再倒一次，录骑马形态倒下
				_free_fall = {"who": _free_fall.who, "t": g.t + 7.0, "again": true} if again else {}
			if exe and "--kbreak" in OS.get_cmdline_user_args() and g.t > t_end - free_s + 3.0:   # 录封冻国度：最近的一块接一块封住、崩碎，三块之后它踉跄
				var km = g.mech("kingdom")
				var mine: Array = km.list.filter(func(k): return k.kind == "boss")
				mine.sort_custom(func(p, q): return p.pos.distance_squared_to(g.ppos) < q.pos.distance_squared_to(g.ppos))
				if not mine.is_empty():
					mine[0].crack += DT / 0.9
					if mine[0].crack >= 1.0:
						km._break(mine[0])
			var foc: Dictionary = bs[0]
			for b in bs:
				if not b.dead and b.pos.distance_to(g.ppos) < foc.pos.distance_to(g.ppos):
					foc = b
			var rel: Vector2 = g.ppos - foc.pos
			if rel.length() < 1.0:
				rel = Vector2(0, 1)
			var sgn: float = 1.0 if int(g.t / 6.0) % 2 == 0 else -1.0
			var tang: Vector2 = rel.normalized().orthogonal() * sgn
			var radial: Vector2 = rel.normalized() * clampf((240.0 - rel.length()) / 120.0, -1.0, 1.0)
			var np: Vector2 = g.ppos + (tang * 0.75 + radial).limit_length(1.0) * 150.0 * DT
			if walk != "":
				np = _walk_np(walk, bs, bot, np)
			if not path.is_empty():
				late += DT * (1.0 if g.frozen_t > 0.0 else 1.0 - g.cold_move)
				np = _path_at(path, g.t - t_cnt - late)
			elif g.zone_frozen and np.length() > 470.0:
				np = np.normalized() * 470.0
			g.ppos = np
			g.pvel = (g.ppos - prev_p) / DT
			prev_p = g.ppos   # 博士不在这里摆：update_visuals 里的 doctor.update_follow 让 ta 跟在队长身后，同正式局
			if cold_m != null:
				cold_m.zone_phase = 4
				cold_m.on_player_tick(DT)
			for b in bs:
				b["demo_hold"] = false
				if b.type == "cresson":
					for dv in b.get("devs", []):
						if "--dev" in OS.get_cmdline_user_args():   # 录设施：它落在哪台旁边，哪台就启动（队长不用跑过去）
							if dv.cd <= g.t and dv.charge < 0.0 and not b.has("jump") and b.pos.distance_to(dv.pos) < 150.0 and g.ppos.distance_to(dv.pos) >= 40.0:
								dv.charge = g.t + 1.0
								dv.cd = g.t + 99.0
							continue
						dv.cd = 1e9   # 同演示：稳定设施不被队长路过触发
						dv.charge = -1.0
			g.enemies_sys.build_grid()
			var nfx: int = g.fx.size()
			g.enemies_sys.update(DT)
			g.vfx.mark_enemy_fx(nfx)
			var hp_s: float = g.hp
			g.shots.step(DT)
			var counting: bool = g.t >= t_cnt
			var sp_hb: Array = g.ebullets.filter(func(b): return b.life <= 0.0 and str(b.get("_die", "")) == "hit" and not b.has("sp_c"))
			for eb in sp_hb:
				eb["sp_c"] = true
				if counting and int(eb.get("sp_wi", 0)) > 0:
					sp_h += 1
					if not sp_hw.has(int(eb.sp_wi)):
						sp_mv[str(eb.spill)][1] += 1
						sp_hd.append([str(eb.spill), snappedf(float(eb.age), 0.1), roundi(g.ppos.distance_to(O)), _wk_ph])
					sp_hw[int(eb.sp_wi)] = true
			if counting and sp_hb.size() == 1 and sp_hb[0].has("spill") and g.hp < hp_s:
				sp_d.append((hp_s - g.hp) / g.max_hp)
			for eb in g.ebullets:
				if eb.life <= 0.0 and int(eb.get("sp_wi", 0)) > 0 and not eb.has("sp_e"):
					eb["sp_e"] = true
					var se: Array = sp_mv[str(eb.spill)]
					se[2] += 1
					se[3] += float(eb.age)
					se[4] += float(eb.sp_l0)
					se[5] += 1 if ar > 0.0 and (eb.pos as Vector2).distance_to(O) > ar else 0
			g.tele.update_warns(DT)
			for eb in g.ebullets:
				if eb.has("spill") and not eb.has("sp_wi"):
					eb["sp_wi"] = 0
					eb["sp_l0"] = eb.life
					if counting:
						var sk: String = str(eb.spill)
						if not sp_mv.has(sk):
							sp_mv[sk] = [0, 0, 0, 0.0, 0.0, 0]
						var bk := "%s/%d/%d" % [sk, int(eb.source_id), int(eb.spill_b)]
						if not sp_b.has(bk):
							sp_w += 1
							sp_mv[sk][0] += 1
							sp_b[bk] = sp_w
						eb["sp_wi"] = sp_b[bk]
						sp_n[sk] = int(sp_n.get(sk, 0)) + 1
			if counting and sp_w > 0 and Engine.get_process_frames() % 3 == 0:
				var pq: Array = _pile(g.ebullets.filter(func(b): return b.life > 0.0 and b.has("spill")))
				sp_pl.append(pq[0])
				if int(pq[0]) >= PILE_N and (sp_pt.is_empty() or g.t - t_cnt - float(sp_pt[-1][0]) > 1.0):
					sp_pt.append([snappedf(g.t - t_cnt, 0.1), pq[0], pq[1]])
			for b in bs:
				var cn: Dictionary = b.get("cast_n", {})
				var old: Dictionary = cn0.get(int(b.id), {})
				for k in cn:
					var dn: int = int(cn[k]) - int(old.get(k, 0))
					if dn > 0:
						last_mv[int(b.id)] = str(k)
					if dn > 0 and tl_dir != "":
						tcast.append([snappedf(g.t - t_cnt, 0.01), str(b.type), str(k)])
					if counting and dn > 0:
						var mk: String = (str(b.type) + ":" + str(k)) if bs.size() > 1 else str(k)
						mv[mk] = int(mv.get(mk, 0)) + dn
				cn0[int(b.id)] = cn.duplicate()
				var vb: int = int(b.get("vb_n", 0))
				if counting and vb > int(vb0.get(int(b.id), vb)):
					mv["主拍"] = int(mv.get("主拍", 0)) + vb - int(vb0.get(int(b.id), vb))
					if tl_dir != "":
						tcast.append([snappedf(g.t - t_cnt, 0.01), str(b.type), "主拍"])
				vb0[int(b.id)] = vb
			if exe:
				var bn: int = int(bs[0].get("beat_n", 0))
				if counting:
					bt_n += bn - bt0
					if bsc._quiet(bs[0]):
						xq += 1
				bt0 = bn
			if counting:
				fr += 1
				if g.t < float(bs[0].get("bg_quiet", 0.0)):
					qf += 1
				var vh: Vector2 = Vector2(640, 360) / g.cam.zoom.x
				var on := 0
				var lon := 0
				var seen := {}
				for eb in g.ebullets:
					if eb.life <= 0.0:
						continue
					var ly: String = "" if eb.has("spill") else str(eb.get("lay", ""))   # 余波算招式自己的，不进压力层
					var dd: Vector2 = (eb.pos as Vector2) - g.cam.position
					if absf(dd.x) < vh.x and absf(dd.y) < vh.y:
						on += 1
						if ly != "":
							lon += 1
					if ly != "" and float(eb.get("born", -1.0)) > t_prev:
						lay_n[ly] = int(lay_n.get(ly, 0)) + 1
						seen[ly] = true
				for ly in seen:
					if g.t - float(lay_last.get(ly, -99.0)) >= 0.25:
						lay_r[ly] = int(lay_r.get(ly, 0)) + 1
					lay_last[ly] = g.t
				var tw := 0.0
				var ti := 0.0
				var bi := 0
				var si := 0
				for eb in g.ebullets:
					if eb.life <= 0.0 or not eb.get("boss", false):
						continue
					var q: float = float(eb.get("r", 5.0)) / 5.0
					tw += q
					if not g.zone_frozen or (eb.pos as Vector2).distance_squared_to(O) <= FREE_IN_R * FREE_IN_R:
						ti += q
						bi += 1
						si += int(eb.has("spill"))
					var lk: String = str(eb.get("lay", ""))
					if eb.has("spill"):
						lk = "余波·" + str(eb.spill)
					elif lk != "":
						tly += q
						lk = "层·" + lk
					elif eb.has("dmv"):
						lk = str(eb.dmv)
					else:
						lk = str(last_mv.get(int(eb.get("source_id", -1)), "?"))
						eb["dmv"] = lk
					tby[lk] = float(tby.get(lk, 0.0)) + q
				for wa in g.warns:
					if not wa.done and float(wa.get("dmg", 0.0)) > 0.0 and wa.owner is Dictionary and bs.has(wa.owner):
						tw += 3.0
						ti += 3.0
						twn += 3.0
						var wk: String = "预警·" + str(wa.get("mv", wa.get("name", "")))
						tby[wk] = float(tby.get(wk, 0.0)) + 3.0
				tsum += tw
				tpk = maxf(tpk, tw)
				tall.append(tw)
				isum += ti
				iall.append(ti)
				ibul.append(bi)
				isp.append(si)
				ibeat.append(posmod(floori((g.t - float(bs[0].bar0)) / float(bsc._bt(bs[0]))), 4) if bs[0].has("bar0") and bsc.has_method("_bt") else -1)
				bsum += on
				bpk = maxi(bpk, on)
				lsum += lon
				lpk = maxi(lpk, lon)
			g.enemies_sys.update_status(DT)
			g.enemies = g.enemies.filter(func(e): return not e.dead)
			if ar > 0.0 or not g.zone_frozen:
				g.ebullets = g.ebullets.filter(func(b): return b.life > 0.0)   # 同 game._cleanup（最终 Boss 不给 --arena 时照旧留着，和以前的数对得上）
			title.text = "%s · %s%s" % [str(AI_GROUPS[key][1]), str(acts[ai]), "" if _rec_dir != "" else "（真 AI）"]
			g.vfx.update(DT)
			g.fx = g.fx.filter(func(f): return f.life > 0.0)
			for op in g.squad.ops:
				op.pos = g.ppos if op.is_leader else g.ppos + Vector2(-45, 45)
				op.anim_t += DT
			if walk != "" or not path.is_empty():
				_lead_look(turn)
			g.cam.zoom = base_zoom
			var mid: Vector2 = g.ppos
			for b in bs:
				mid += b.pos
			var cam_p: Vector2 = (mid / float(bs.size() + 1)).lerp(g.ppos, 0.35).round()
			if cam_lead:
				cam_p = g.ppos.round()
			elif _rec_dir != "" and bs[0].type != "will":   # 同上面按计划演招那边：录像时镜头匀着走，不跟着瞬移一步跳开
				cam_s = cam_p if cam_s == Vector2.INF else cam_s + ((cam_p - cam_s) * 0.18).limit_length(14.0)
				cam_p = cam_s.round()
			g.view_override = cam_p
			g.cam.position = cam_p
			g.world.update_visuals(DT)
			g.cam.position = cam_p
			if _rec_dir != "":
				g.cam.force_update_scroll()
			g.view_override = cam_p
			g.queue_redraw()
			if g.hud.visible:
				g.banner_t = 0.0   # 开场横幅的计时演示里不走，会一直挂着
				g.hud.queue_redraw()
			g.fx_add.queue_redraw()
			g.fg.queue_redraw()
			if g.foe_top != null:
				g.foe_top.queue_redraw()
			await get_tree().process_frame
			if counting and _rec_dir != "":
				_rec_shot()
		var pm: float = 60.0 / maxf(1.0, free_s)
		var lays := {}
		for ly in lay_n:
			lays[ly] = [snappedf(float(lay_r.get(ly, 0)) * pm, 0.1), snappedf(float(lay_n[ly]) * pm, 0.1)]
		var mvs := {}
		for k in mv:
			mvs[k] = snappedf(float(mv[k]) * pm, 0.1)
		print("SAMI_FREE group=%s act=%s secs=%d quiet=%.2f bul_mean=%.1f bul_pk=%d lay_mean=%.1f lay_pk=%d lays=%s moves=%s" % [key, str(acts[ai]), int(free_s),
			float(qf) / maxf(1.0, float(fr)), float(bsum) / maxf(1.0, float(fr)), bpk, float(lsum) / maxf(1.0, float(fr)), lpk, JSON.stringify(lays), JSON.stringify(mvs)])
		var fk: float = maxf(1.0, float(fr))
		if tl_dir != "":
			var tf := FileAccess.open("%s/%s_%d.json" % [tl_dir, key, ai], FileAccess.WRITE)
			if tf != null:
				tf.store_string(JSON.stringify({"group": key, "act": str(acts[ai]), "dt": DT, "thr": tall.map(func(x): return snappedf(x, 0.1)),
					"thr_in": iall.map(func(x): return snappedf(x, 0.1)), "bul_in": ibul, "spill_in": isp, "beat": ibeat, "casts": tcast}))
				tf.close()
		tall.sort()
		var by := {}
		for k in tby:
			if float(tby[k]) / fk >= 0.3:
				by[k] = snappedf(float(tby[k]) / fk, 0.1)
		print("SAMI_FREE_THR group=%s act=%s thr_mean=%.1f thr_pk=%.1f thr_p90=%.1f warn=%.1f lay=%.1f by=%s" % [key, str(acts[ai]), tsum / fk, tpk,
			float(tall[int(tall.size() * 0.9)]) if not tall.is_empty() else 0.0, twn / fk, tly / fk, JSON.stringify(by)])
		iall.sort()
		lad.append(snappedf(isum / fk, 0.1))
		print("SAMI_FREE_IN group=%s act=%s thr_mean=%.1f thr_pk=%.1f thr_p90=%.1f bul_mean=%.1f bul_pk=%d out=%.2f" % [key, str(acts[ai]), isum / fk,
			float(iall.back()) if not iall.is_empty() else 0.0, float(iall[int(iall.size() * 0.9)]) if not iall.is_empty() else 0.0,
			float(ibul.reduce(func(a, x): return a + x, 0)) / fk, int(ibul.max()) if not ibul.is_empty() else 0, 1.0 - isum / maxf(0.001, tsum)])
		if exe:
			print("SAMI_FREE_EXEC group=%s act=%s xquiet=%.2f beats=%.1f" % [key, str(acts[ai]), float(xq) / maxf(1.0, float(fr)), float(bt_n) * pm])
		if sp_w > 0:
			print("SAMI_FREE_SPILL group=%s act=%s walk=%s waves=%d hit=%d rate=%.2f touch=%d dmg=%.4f/%.4f n=%s" % [key, str(acts[ai]), walk if walk != "" else "orbit", sp_w, sp_hw.size(),
				float(sp_hw.size()) / float(sp_w), sp_h, float(sp_d.min()) if not sp_d.is_empty() else 0.0, float(sp_d.max()) if not sp_d.is_empty() else 0.0, JSON.stringify(sp_n)])
			var sm := {}
			for k in sp_mv:
				var s6: Array = sp_mv[k]
				sm[k] = [s6[0], s6[1], snappedf(float(s6[3]) / maxf(0.01, float(s6[4])), 0.01), snappedf(float(s6[5]) / maxf(1.0, float(s6[2])), 0.01)]
			print("SAMI_FREE_SPMV group=%s act=%s walk=%s mv=%s" % [key, str(acts[ai]), walk if walk != "" else "orbit", JSON.stringify(sm)])
			print("SAMI_FREE_PILE group=%s act=%s max=%d pile=%.3f at=%s" % [key, str(acts[ai]), int(sp_pl.max()) if not sp_pl.is_empty() else 0,
				float(sp_pl.filter(func(x): return x >= PILE_N).size()) / maxf(1.0, float(sp_pl.size())), JSON.stringify(sp_pt)])
			if not sp_hd.is_empty():
				print("SAMI_FREE_SPHIT group=%s act=%s walk=%s hits=%s" % [key, str(acts[ai]), walk if walk != "" else "orbit", JSON.stringify(sp_hd)])
	if lad_k > 0.0:
		var low: Array = range(1, lad.size()).filter(func(i): return float(lad[i]) < float(lad[i - 1]) * lad_k)
		var brf: int = _br_bad + int(_br_n == 0) if walk == "brush" else 0
		if walk == "brush":
			print("SAMI_BRUSH tries=%d bad=%d" % [_br_n, _br_bad])
		print("SAMI_LADDER failures=%d group=%s 每幕场内当量 %s（每幕该是上一幕的 %.2f 倍以上）%s" % [low.size() + int(lad.size() < 2) + brf, key, str(lad), lad_k,
			"" if low.is_empty() else "；没涨够的：" + "、".join(low.map(func(i): return str(acts[i])))])
	_rec_done()


## 12-22 docs/448 第三步补充 B17：两王 10:00 登场血量（按难度预设；局内成长 enemy_hp_mult 记 1、不带危机合约），
## 现行（路加也按最终 Boss）一行，另按「路加算中期 Boss」（× hp_mid × mid_boss_hp ÷ hp_final ÷ final_boss_hp）折回改前
func _twin_hp() -> void:
	g.t = 600.0
	g.enemy_hp_mult = 1.0
	for i in D.DIFF_PRESETS.size():
		g.dmod = D.dmod_for_preset(i)
		var k: Dictionary = g.spawner.new_enemy("khan", O)
		var l: Dictionary = g.spawner.new_enemy("lion", O)
		var fin_k: float = Bal.v("boss/hp_final", 1.0) * float(g.dmod.get("final_boss_hp", 1.0))
		var mid_k: float = Bal.v("boss/hp_mid", 1.0) * float(g.dmod.get("mid_boss_hp", 1.0))
		var l_old: float = float(l.maxhp) / fin_k * mid_k if g.spawner.is_final_boss_type("lion") else float(l.maxhp)
		print("SAMI_TWIN_HP preset=%s boss_hp=%.3f final_boss_hp=%.3f mid_boss_hp=%.4f khan=%.0f lion_now=%.0f lion_old=%.0f lion_final=%s" % [
			str(D.DIFF_PRESETS[i].name), float(g.dmod.get("boss_hp", 1.0)), float(g.dmod.get("final_boss_hp", 1.0)), float(g.dmod.get("mid_boss_hp", 1.0)),
			float(k.maxhp), float(l.maxhp), l_old, str(g.spawner.is_final_boss_type("lion"))])


## 画即判（用户 12-22 定，docs/448 §4 第 10 条）：利刃 / 游荡者整道刀光的外形（mech_fx.wave_outline）对 blade._arc 真放出的那串弹——
## 每颗弹的判定圆都落在外形里（画面外一定不中），弹所在处外形又不比判定宽（±1.5 px）；刀尖末段最多多画 (WAVE_TIP − 1) × R。返回失败数
func _wave_check() -> int:
	var fails := 0
	var fx = load("res://themes/sami/mech/mech_fx.gd")
	for t in ["blade", "wanderer"]:
		var e: Dictionary = g.spawner.new_enemy(t, O)
		var sc = g.bai.boss(t)
		for p in [[300.0, 34.0, 3], [260.0, 32.0, 3], [200.0, 26.0, 2], [140.0, 20.0, 2], [90.0, 14.0, 2]]:   # 冲击波 / 大弧 / 中弧 / 铺场 / 同行者
			g.ebullets.clear()
			sc._arc(e, O, 0.7, float(p[0]), float(p[1]), 14.0, 150.0, 560.0, int(p[2]), 0.3)
			if g.ebullets.size() < 3:
				print("FAIL sami_wave %s L%d 只有 %d 颗弹" % [t, int(p[0]), g.ebullets.size()])
				fails += 1
				continue
			var gp: Dictionary = g.ebullets[0].wv
			var dir := Vector2.from_angle(float(gp.a))
			var nv: Vector2 = dir.orthogonal()
			var R: float = g.shots.hit_r(g.ebullets[0])
			var c: Vector2 = g.shots.hit_c(g.ebullets[0]) - nv * float(g.ebullets[0].wv_s) - dir * float(g.ebullets[0].wv_f)
			var ol: PackedVector2Array = fx.wave_outline(c, dir, float(gp.L), float(gp.bow), R)
			var bad_in := 0
			var bad_out := 0
			for b in g.ebullets:
				var hc: Vector2 = g.shots.hit_c(b)
				for k in 24:   # 判定圆周（往里收 0.6 px，容许折线近似）都要画到
					if not Geometry2D.is_point_in_polygon(hc + Vector2.from_angle(TAU * float(k) / 24.0) * (R - 0.6), ol):
						bad_in += 1
				var f: float = float(b.wv_s) / (float(gp.L) * 0.5)
				var m: Vector2 = (dir * float(gp.L) * 0.5 + nv * 2.0 * float(gp.bow) * f).normalized()
				for s in [-1.0, 1.0]:   # 弹所在处，画面边不超出判定边
					if Geometry2D.is_point_in_polygon(hc + m * s * (R + 1.5), ol):
						bad_out += 1
			var far := 0.0
			for q in ol:
				var d := INF
				for b in g.ebullets:
					d = minf(d, q.distance_to(g.shots.hit_c(b)))
				far = maxf(far, d - R)
			if bad_in > 0 or bad_out > 0 or far > (float(fx.WAVE_TIP) - 1.0) * R + 0.5:
				print("FAIL sami_wave %s L%d R%.0f 判定在画面外 %d 处、画面比判定宽 %d 处、刀尖多画 %.1f" % [t, int(p[0]), R, bad_in, bad_out, far])
				fails += 1
	g.ebullets.clear()
	return fails


## 用户 12-22 定（docs/448 §4）：古老藤蔓【致幻缠绕】破土命中 → 队长只减速（entangle），不定身（root_t 恒 0）；冲刺挣开，且不清别的来源的减速 / 寒冷。返回失败数
func _entangle_check() -> int:
	var e: Dictionary = g.spawner.new_enemy("vine2", O + Vector2(300, 0))
	g.enemies.append(e)
	var sc = g.bai.boss("vine2")
	g.combat.slows.clear()
	g.root_t = 0.0
	g.invuln = 0.0
	g.dash_t = 0.0
	var n0: int = g.warns.size()
	sc._surface(e, g.ppos, 75.0, 0.16, "", true)
	var w = g.warns.back() if g.warns.size() > n0 else null
	var bad := []
	if w == null:
		bad.append("没起破土预警")
	else:
		(w.cb as Callable).call(w)
		g.warns.erase(w)
		if g.root_t > 0.0 or g.pstun > 0.0:
			bad.append("队长被定身 root %.2f / 僵直 %.2f" % [g.root_t, g.pstun])
		if not g.combat.slows.has("entangle") or absf(float(g.combat.slows.entangle[0]) - float(sc.ROOT_T)) > 0.01:
			bad.append("没挂缠绕减速 %s" % [g.combat.slows])
		g.combat.slow_leader("boss_move", 1.0, 0.7)
		g.combat.frost_leader(1.0, "other")
		g.combat.on_dash_break()
		if g.combat.slows.has("entangle") or not g.combat.slows.has("boss_move") or g.frost <= 0.0:
			bad.append("冲刺后减速 %s、寒冷 %.2f（该只清掉缠绕）" % [g.combat.slows, g.frost])
	g.combat.slows.clear()
	g.frost = 0.0
	g.ebullets.clear()
	g.enemies.erase(e)
	for b in bad:
		print("FAIL sami_entangle %s" % b)
	return bad.size()


## 同种子复现（协调人 12-22）：木裂泯灭冲收尾的黑雪（lead._arc_shards）只吃 g.rng_enemy——敌人随机流起点相同时，全局随机种子换 8 个，放出的弹逐颗一样。返回失败数
func _shard_seed_check() -> int:
	var e: Dictionary = g.spawner.new_enemy("lead", O)
	var sc = g.bai.boss("lead")
	var st: int = g.rng_enemy.state
	var ref: Array = []
	var diff := 0
	for s in 8:
		seed(1000 + s)
		g.rng_enemy.state = st
		g.ebullets.clear()
		sc._arc_shards(e, O, 180.0, 0.08, {"hold": 0.6, "life": 3.0})
		var row: Array = g.ebullets.map(func(b): return [b.pos, b.v0])
		if s == 0:
			ref = row
		elif row != ref:
			diff += 1
	g.rng_enemy.state = st
	g.ebullets.clear()
	if ref.size() >= 3 and diff == 0:
		return 0
	print("FAIL sami_shard_seed 黑雪 %d 颗，换全局种子后 %d / 7 次不一样" % [ref.size(), diff])
	return 1


## 利刃冻结的出招节奏（12-22 四次复核）：猎犬扑击预警加长到 0.8 之后，仍只有前 0.6 秒挡着降下国度的抬手（blade._blast_ok）；别的伤害预警照旧挡满。返回失败数
func _pounce_gate_check() -> int:
	var e: Dictionary = g.spawner.new_enemy("blade", O)
	var sc = g.bai.boss("blade")
	e["beat_at"] = g.t - 1.8   # 抬手窗口 = 处刑起手 +1.6 到 +2.1
	var got := [sc._blast_ok(e)]
	var w: Dictionary = sc.w_line(e, 0.0, 180.0, 40.0, sc.POUNCE_T, 0.08, "", {"track": 0.2, "fx": "pounce"})
	for t in [0.0, 0.59, 0.61]:
		w.t = t
		got.append(sc._blast_ok(e))
	w.erase("fx")
	got.append(sc._blast_ok(e))
	g.warns.erase(w)
	if got == [true, false, false, true, false]:
		return 0
	print("FAIL sami_pounce_gate 没预警 / 扑击 0 / 0.59 / 0.61 秒 / 别的预警：%s（该是 能、不能、不能、能、不能）" % [got])
	return 1


## 木裂连冲（自我泯灭 / 追迹）：预警画的起点 = 出手那一刻身体所在处（协调人 12-22：第 2 段起原来按还在滑的身体画，差 180–300 px）。
## 两招各走一遍真的位移，逐段比；30 帧一步的取整误差约 17 px，差 24 以上算不合格。返回失败数
func _lunge_check() -> int:
	var sc = g.bai.boss("lead")
	var fails := 0
	for nm in ["自我泯灭", "追迹"]:
		g.warns.clear()
		var e: Dictionary = g.spawner.new_enemy("lead", O + Vector2(-220, 0))
		e["gates_passed"] = 1
		e["gates"] = []
		e["demo_hold"] = true
		e["busy_t"] = 1e9
		g.enemies.append(e)
		g.bosses.append(e)
		g.ppos = O + Vector2(180, 40)
		if nm == "追迹":
			sc._track(e, Vector2.RIGHT, 400.0)
		else:
			sc._annihilate(e)
		var gap: Array = []
		for i in int(4.5 / DT):
			g.t += DT
			g.hp = g.max_hp
			_lamp()
			g.ppos = O + Vector2.from_angle(0.2 + float(i) * DT * 0.7) * 190.0
			g.enemies_sys.build_grid()
			g.enemies_sys.update(DT)
			var p: Vector2 = e.pos
			var live: Array = g.warns.filter(func(w): return is_same(w.owner, e) and str(w.act) == "stab" and not w.done)
			g.tele.update_warns(DT)
			for w in live:
				if w.done:
					gap.append(roundi(p.distance_to(w.pos)))
		g.warns.clear()
		g.ebullets.clear()
		g.bosses.erase(e)
		g.enemies.erase(e)
		if gap.size() < 3 or int(gap.max()) > 24:
			print("FAIL sami_lunge %s 各段「预警起点 − 出手位置」%s px（该 ≥3 段、都 ≤24）" % [nm, gap])
			fails += 1
	return fails


## 鞭扫 48 次：队长刚跑出扇，接着往外直跑、到圈边顺着滑，看火星扫不扫得到他。返回 [次数, 中弹次数, 平均颗数]
func _sweep_run(sc, e: Dictionary) -> Array:
	return _walk_run(sc, e, 2.2, func(k: int) -> Vector2:
		e.pos = O + Vector2.from_angle(2.4 * k) * (120.0 + 6.5 * k)   # 照真局量到的摆：哈兰离场心 120–430，队长在他斜侧（和场心→哈兰夹 35°–120°）
		var rd := Vector2.from_angle(2.4 * k + (1.0 if k % 2 == 0 else -1.0) * (0.6 + 0.25 * float(k % 7)))
		g.ppos = O + (e.pos + rd * 285.0 - O).limit_length(470.0)
		sc._sweep_spill(e, {"pos": e.pos, "ang": (g.ppos - e.pos).angle() + 0.5 * sin(3.1 * k), "half": PI / 3.0, "r": 260.0})
		return (g.ppos - e.pos).normalized())


## 固定场景里走 48 次：place.call(k) 摆好位置、放出余波、返回队长往哪走（ZERO = 站着）；走 secs 秒，到了圈边就顺着圈边滑。返回 [次数, 中弹次数, 平均每次几颗]
func _walk_run(sc, e: Dictionary, secs: float, place: Callable) -> Array:
	var keep := [e.pos, g.ppos]
	var hits := 0
	var tot := 0
	for k in 48:
		g.ebullets.clear()
		g.hp = g.max_hp
		_lamp()
		g.invuln = 0.0
		var dir: Vector2 = place.call(k)
		tot += g.ebullets.size()
		for i in int(secs / DT):
			g.ppos = O + (g.ppos + dir * WALK_SPD * DT - O).limit_length(470.0)
			if sc.has_method("_tick_snow"):
				sc._tick_snow(e)
			sc.MC.step_shots(g, e, DT)   # 弹要它推才飞（正式局由 Boss 自己的 tick 调）
			g.shots.step(DT)
			if g.ebullets.any(func(b): return b.life <= 0.0 and str(b.get("_die", "")) == "hit"):
				hits += 1
				break
	g.ebullets.clear()
	g.hp = g.max_hp
	g.invuln = 0.0
	e.pos = keep[0]
	g.ppos = keep[1]
	return [48, hits, float(tot) / 48.0]


## 路加的沙漏：腰口在他自己、轴正对队长（二幕他离队长 300–420）。落沙那一刻起，队长一直站着 / 背着他往外直跑 1.6 秒
func _glass_run(sc, e: Dictionary, stand: bool) -> Array:
	return _walk_run(sc, e, 2.6 if stand else 1.6, func(k: int) -> Vector2:
		g.ppos = O + Vector2.from_angle(1.7 * k) * (40.0 + 4.0 * k)
		var ax := Vector2.from_angle(1.7 * k + 2.4 * float(k % 5))
		var c: Vector2 = O + (g.ppos - ax * (270.0 + 30.0 * float(k % 6)) - O).limit_length(460.0)
		ax = (g.ppos - c).normalized()
		sc._glass_spill(e, PackedVector2Array([c, c + ax * 460.0 + ax.orthogonal() * 230.0, c + ax * 460.0 - ax.orthogonal() * 230.0]))
		return Vector2.ZERO if stand else ax)


## 双王决胜大招蓄力（boss/twin_form）：大圈以起手时队长站的地方为心，他愣 0.3 秒后背着圈心往外直跑，会不会撞进从圈心漫出来的那几批。
## 四十八个方向各跑一次，放招那位的位置也换着来。返回 [次数, 中弹次数, 平均每次几颗]
func _brew_run(sc, e: Dictionary) -> Array:
	var keep := [e.pos, g.ppos]
	var hits := 0
	var tot := 0
	for k in 48:
		g.ebullets.clear()
		g.hp = g.max_hp
		g.invuln = 0.0
		var c: Vector2 = O + Vector2.from_angle(1.7 * k) * (4.0 * float(k % 12))
		var rd := Vector2.from_angle(TAU * (float(k) + 0.5) / 48.0)
		e.pos = O + (c + Vector2.from_angle(2.4 * k) * (110.0 + 50.0 * float(k % 5)) - O).limit_length(440.0)
		g.ppos = c
		var w := {"pos": c, "r": 440.0, "dur": 4.5, "t": 0.0, "done": false}
		var nb := 0
		for i in int(3.2 / DT):
			w.t = DT * float(i)
			if nb < 6 and float(w.t) >= sc.BREW_T + sc.BREW_GAP * float(nb):
				var n0: int = g.ebullets.size()
				sc._brew_spill(e, w)
				tot += g.ebullets.size() - n0
				nb += 1
			if float(w.t) > 0.3:
				g.ppos = O + (g.ppos + rd * WALK_SPD * DT - O).limit_length(490.0)
			sc.MC.step_shots(g, e, DT)
			g.shots.step(DT)
			if g.ebullets.any(func(b): return b.life <= 0.0 and str(b.get("_die", "")) == "hit"):
				hits += 1
				break
	g.ebullets.clear()
	g.hp = g.max_hp
	g.invuln = 0.0
	e.pos = keep[0]
	g.ppos = keep[1]
	return [48, hits, float(tot) / 48.0]


## 双王决胜开打、坐骑前蹄落地（boss/twin_form）：两只前蹄的都放，队长离它 50–300（近的就贴着坐骑），愣 0.3 秒后背着它直跑 / 原地站着。返回 [次数, 中弹次数, 平均每次几颗]
func _stomp_run(sc, e: Dictionary, stand: bool) -> Array:
	var keep := [e.pos, g.ppos]
	var hits := 0
	var tot := 0
	for k in 48:
		g.ebullets.clear()
		g.hp = g.max_hp
		g.invuln = 0.0
		e.pos = O + Vector2.from_angle(2.4 * k) * (7.0 * k)
		var rd := Vector2.from_angle(1.7 * k)
		g.ppos = O + (e.pos + rd * (50.0 + 35.0 * float(k % 8)) - O).limit_length(470.0)
		rd = (g.ppos - e.pos).normalized()
		for i in int(3.1 / DT):
			if i == 0 or i == int(sc.KICK_2 / DT):
				var n0: int = g.ebullets.size()
				sc._land_spill(e, i > 0)
				tot += g.ebullets.size() - n0
			if not stand and i > int(0.3 / DT):
				g.ppos = O + (g.ppos + rd * WALK_SPD * DT - O).limit_length(490.0)
			sc.MC.step_shots(g, e, DT)
			g.shots.step(DT)
			if g.ebullets.any(func(b): return b.life <= 0.0 and str(b.get("_die", "")) == "hit"):
				hits += 1
				break
	e["sq"] = []
	g.ebullets.clear()
	g.hp = g.max_hp
	g.invuln = 0.0
	e.pos = keep[0]
	g.ppos = keep[1]
	return [48, hits, float(tot) / 48.0]


## 双王对决撞完那一刻：队长躲在冲锋线一侧的缺口里，离相撞处 130–270，接着往外直跑 1.8 秒 / 原地站着，自己那半边溅出来的碰不碰得到他。返回 [次数, 中弹次数, 平均每次几颗]
func _duel_run(sc, e: Dictionary, stand: bool) -> Array:
	return _walk_run(sc, e, 2.6 if stand else 1.8, func(k: int) -> Vector2:
		var x: Vector2 = O + Vector2.from_angle(2.4 * k) * (8.0 * k)
		var a: float = 1.7 * k
		var rd := Vector2.from_angle(a + PI * 0.5 * (1.0 if k % 2 == 0 else -1.0) + 0.12 * float(k % 5 - 2))
		e.pos = x + Vector2.from_angle(a) * 30.0
		g.ppos = O + (x + rd * (130.0 + 20.0 * float(k % 8)) - O).limit_length(470.0)
		sc._duel_spill(e, x, a)
		return Vector2.ZERO if stand else rd)


## 雪祀的寒链：旁边没有小怪、只有队长这一个落点（雪全落在这一节两侧）时，他刚走出落点圈就背着落点往外直跑 1.6 秒，会不会跑进雪里。返回 [次数, 中弹次数, 平均每次几颗]
func _chain_run(sc, e: Dictionary) -> Array:
	return _walk_run(sc, e, 1.6, func(k: int) -> Vector2:
		var b: Vector2 = O + Vector2.from_angle(1.7 * k) * 60.0
		e.pos = b + Vector2.from_angle(2.4 * k) * (230.0 + 20.0 * float(k % 5))
		var rd := Vector2.from_angle(2.4 * k + TAU * (float(k) + 0.5) / 48.0)   # 和链子的夹角一圈都走到
		g.ppos = b + rd * 100.0
		sc._chain_spill(e, e.pos, b, {"ice": 18, "left": 24, "segs": 1})
		return rd)


## 克雷松的花瓣不盖住自己（协调人 12-22 审样片）：回荡段状态，六个跳点各落 4 次，每次接三重闪现收尾和一对双击。
## 返回 [离 Boss 最近的一片, 落击 / 三重闪现 / 双击平均每次几片]
func _petal_run(sc, e: Dictionary) -> Array:
	var keep := [e.pos, g.ppos]
	var near := 9999.0
	var n := [0, 0, 0]
	e["echo"] = true
	e["prev_pos"] = O
	for k in 24:
		e.pos = O + Vector2.from_angle(TAU * float(k % 6) / 6.0) * 320.0
		e["ord_i"] = k
		g.ppos = O + (e.pos + Vector2.from_angle(2.4 * k) * 280.0 - O).limit_length(470.0)
		e["sq"] = []
		g.ebullets.clear()
		sc._land_spill(e, true)
		n[0] += g.ebullets.size()
		for it in e.sq:
			(it[1] as Callable).call()
		n[1] += g.ebullets.size()
		var a: float = (g.ppos - e.pos).angle()
		sc._double_spill(e, {"pos": e.pos, "ang": a, "len": 1000.0}, true)
		sc._double_spill(e, {"pos": e.pos, "ang": a + 0.35, "len": 1000.0}, false)
		n[2] += g.ebullets.size()
		for b in g.ebullets:
			near = minf(near, (b.pos as Vector2).distance_to(e.pos))
	g.ebullets.clear()
	e.erase("echo")
	e["sq"] = []
	e.pos = keep[0]
	g.ppos = keep[1]
	return [near, n[0] / 24.0, (n[1] - n[0]) / 24.0, (n[2] - n[1]) / 24.0]


## 余波挤成一团没有（docs/448 §8.1「前后两波不叠成一团」）：PILE_D 里最多几颗、是哪几招。PILE_N 颗起画面上就分不出一颗颗了
const PILE_D := 40.0
const PILE_N := 12
func _pile(bl: Array) -> Array:
	var best := 0
	var who := {}
	for b in bl:
		var near: Array = bl.filter(func(x): return (x.pos as Vector2).distance_squared_to(b.pos) < PILE_D * PILE_D)
		if near.size() > best:
			best = near.size()
			who = {}
			for x in near:
				who[str(x.spill)] = int(who.get(str(x.spill), 0)) + 1
	return [best, who]


## 克雷松后一拨花瓣让开前一拨：同一处、同一朝向，隔 0.3 秒先后开两簇（各 6 片），36 次。返回 [最挤的一次几颗, 平均几颗]
func _pile_run(sc, e: Dictionary) -> Array:
	var keep := [e.pos, g.ppos]
	var top := 0
	var sum := 0
	for k in 36:
		g.ebullets.clear()
		var c: Vector2 = O + Vector2.from_angle(2.4 * k) * (40.0 + 8.0 * k)
		e.pos = O - c.normalized() * 300.0
		var a: float = (O - c).angle() + 0.9 * sin(1.7 * k)
		g.ppos = O + (c - Vector2.from_angle(a) * 200.0 - O).limit_length(470.0)
		sc._bloom_out(e, "播种", c, [a], 6, 45.0, 45.0, 110.0, 110.0, 1, 2.2, 1.0)
		var m := 0
		for i in 36:
			if i == 9:
				sc._bloom_out(e, "满园", c, [a], 6, 45.0, 45.0, 110.0, 110.0, 1, 2.2, 1.0)
			sc.MC.step_shots(g, e, DT)
			g.shots.step(DT)
			m = maxi(m, int(_pile(g.ebullets.filter(func(b): return b.life > 0.0))[0]))
		top = maxi(top, m)
		sum += m
	g.ebullets.clear()
	e.pos = keep[0]
	g.ppos = keep[1]
	return [top, float(sum) / 36.0]


## 每只的余波入口，各给一组最小参数：[[入口, 调一次], …]。_spill_check 在旋钮 0 和 1 下逐个调一遍；加了新入口也加到这里。
## 后加的带第三项 true：调完把随机流放回去，不挪后面各项的摆放（那几项的线照固定那串随机数定的）
func _spill_calls(sc, e: Dictionary) -> Array:
	var p: Vector2 = e.pos
	var a: float = (g.ppos - p).angle()
	var ult := {"pos": O + Vector2(-40, 60), "r": 240.0}
	var fin := {"pos": O + Vector2(100, 40), "r": 440.0}
	match str(e.type):
		"cresson":
			return [["_land_spill", func(): sc._land_spill(e, true)],
				["_tri_spill", func(): sc._tri_spill(e, p, [a - 1.2, a + 0.1, a + 1.4], a, 1.0)],
				["_double_spill", func(): sc._double_spill(e, {"pos": p, "ang": a, "len": 1000.0}, true)],
				["_band_spill", func(): sc._band_spill(e, {"c": p, "sn": 36, "sk0": 1}, 250.0)],
				["_sow_spill", func(): sc._sow_spill(e, "播种", O + Vector2(60, 120), 10, 2, 2.2)],
				["_rift_spill", func(): sc._rift_spill(e, {"pos": O + Vector2(0, 40), "ang": 1.2, "len": 120.0}, 0)],
				["_flower_spill", func(): sc._flower_spill(e, p, [[a + 0.9, 0.3, 310.0], [a - 1.1, 0.3, 260.0]])],
				["_scissor_spill", func(): sc._scissor_spill(e, {"pivot": g.ppos + Vector2(200, 0), "a0": PI})],
				["_eye_spill", func(): sc._eye_spill(e, O + Vector2(60, 120))],
				["_hex_spill", func(): sc._hex_spill(e, {"pos": O + Vector2(0, -280)}, 0.0)]]
		"khan":
			return [["_sweep_spill", func(): sc._sweep_spill(e, {"pos": p, "ang": a, "half": PI / 3.0, "r": 260.0})],
				["_tip_spill", func(): sc._tip_spill(e, O + Vector2(60, 140), 0.5, 12)],
				["_ride_spill", func(): sc._ride_spill(e, {"pos": O + Vector2(-640, 165), "ang": 0.0, "len": 1280.0}, 1.0, 16)],
				["_sky_spill", func(): sc._sky_spill(e, {"pos": O + Vector2(-150, 120), "ang": 0.5, "len": 480.0}, 1.0, 20)],
				["_final_spill", func(): sc._final_spill(e, fin)],
				["_brew_spill", func(): sc._brew_spill(e, fin.merged({"dur": 4.5, "t": 1.1, "done": false}))],
				["_line_spill", func():
					e["foot_tex"] = str(e.tex)   # 骑着才出
					sc._line_spill(e, "天途", O + Vector2(-260, 150), 0.0, 520.0, func(d): return d / 900.0)
					e.erase("foot_tex")],
				["_land_spill", func(): sc._land_spill(e), true],
				["_duel_spill", func(): sc._duel_spill(e, O + Vector2(0, 60), PI)],
				["_ult_spill", func(): sc._ult_spill(e, ult)]]
		"lion":
			return [["_ult_spill", func(): sc._ult_spill(e, ult)],
				["_final_spill", func(): sc._final_spill(e, fin)],
				["_brew_spill", func(): sc._brew_spill(e, fin.merged({"dur": 4.5, "t": 1.1, "done": false}))],
				["_line_spill", func():
					e["foot_tex"] = str(e.tex)   # 骑着才出
					sc._line_spill(e, "瞬身", O + Vector2(-260, 150), 0.0, 520.0, func(d): return d / 900.0)
					e.erase("foot_tex")],
				["_land_spill", func(): sc._land_spill(e), true],
				["_blink_spill", func(): sc._blink_spill(e, O + Vector2(60, -140), 0.4)],
				["_reverse_spill", func(): sc._reverse_spill(e, O + Vector2(-90, 60))],
				["_duel_spill", func(): sc._duel_spill(e, O + Vector2(0, 60), PI)],
				["_myriad_spill", func(): sc._myriad_spill(e, p, [a + 0.2, a + 0.2 + PI * 0.5, a + 0.2 + PI, a + 0.2 - PI * 0.5])],
				["_edict_spill", func(): sc._edict_spill(e, {"pos": O + Vector2(-100, 0), "ang": 1.2, "len": 260.0})],
				["_glass_spill", func(): sc._glass_spill(e, PackedVector2Array([O + Vector2(0, 40), O + Vector2(-90, 240), O + Vector2(90, 240)]))]]
		"shaman", "shaman2":
			return [["_chain_spill", func(): sc._chain_spill(e, p, O + Vector2(20, 130), {"ice": sc.spill_n(e, 18), "left": sc.spill_n(e, 24), "segs": 2})],
				["_crystal_spill", func(): sc._crystal_spill(e, O + Vector2(20, -90), 0.3)],
				["_cage_spill", func(): sc._cage_spill(e, O + Vector2(-20, 0), 1.8, 120.0, 0)],
				["_snow_along", func(): sc._snow_along(e, "寒链·弹射", O + Vector2(-200, 120), O + Vector2(200, 120), 28, 34.0)],
				["_snow", func(): sc._snow(e, "寒链·弹射", O + Vector2(0, -140), 0.0, 10, 2.2)],
				["_black_spill", func(): sc._black_spill(e, "腐树" if e.type == "shaman2" else "无树之部", O + Vector2(30, -60), sc._sn(e, 20, 28))]]
	return []


## 调一个余波入口，连它排的延时一起跑掉。返回排了几个延时
func _spill_call(e: Dictionary, f: Callable) -> int:
	e["sq"] = []
	f.call()
	var q: Array = e.sq
	e["sq"] = []
	for it in q:
		(it[1] as Callable).call()
	return q.size()


## 从一点开的花飞开以后，簇和簇最近的两片隔多远（圆心距；一簇的片起飞方向差不到 0.24 弧度，按方向分簇）。只有一簇返回 9999
func _spill_gap(bl: Array) -> float:
	var srt: Array = bl.map(func(b): return [fposmod((b.v0 as Vector2).angle(), TAU), b.pos])
	srt.sort_custom(func(x, y): return x[0] < y[0])
	var cl: Array = [[]]
	for i in srt.size():
		if i > 0 and float(srt[i][0]) - float(srt[i - 1][0]) > 0.3:
			cl.append([])
		cl[-1].append(srt[i][1])
	if cl.size() > 1 and float(srt[0][0]) + TAU - float(srt[-1][0]) <= 0.3:
		cl[0].append_array(cl.pop_back())
	var best := 9999.0
	for i in cl.size():
		for j in i:
			for p in cl[i]:
				for q in cl[j]:
					best = minf(best, (p as Vector2).distance_to(q))
	return best


## 一批弹里最近的两颗隔多远
func _spill_min(bl: Array) -> float:
	var best := 9999.0
	for i in bl.size():
		for j in i:
			best = minf(best, (bl[i].pos as Vector2).distance_to(bl[j].pos))
	return best


## 第 k 种三重闪现收尾：六个跳点轮着来，照真局的节拍，落地开第一层，0.6 秒后再开第二层。返回两层各簇实际开出去的朝向（朝场内算 0，从小到大）
func _tri_open(sc, e: Dictionary, k: int) -> Array:
	g.ebullets.clear()
	e["sq"] = []
	e.pos = O + Vector2.from_angle(TAU * float(k % 6) / 6.0) * 320.0
	e["ord_i"] = k
	g.ppos = O + (e.pos + Vector2.from_angle(2.4 * k) * 280.0 - O).limit_length(470.0)
	var d1: Array = sc._land_spill(e, true)
	for i in int(0.6 / DT):
		sc.MC.step_shots(g, e, DT)
		g.shots.step(DT)
	var d2: Array = (e.sq[0][1] as Callable).call()
	e["sq"] = []
	return [d1, d2].map(func(ds):
		var rs: Array = ds.map(func(a): return angle_difference((sc.center(e) - e.pos).angle(), float(a)))
		rs.sort()
		return rs)


## 克雷松：无之花起手后，瓣间进了余波就散、瓣里的留着；双击·回声的花印朝着花飞的方向；三重闪现第二层不开到第一层最外那簇的外侧；
## 回荡第一道放满 36 片；从一点开的花飞开 0.5–1 秒后簇间空够 80（圆心距 100）。返回毛病
func _cresson_spill_check(sc, e: Dictionary) -> Array:
	var bad: Array = []
	e["prev_pos"] = O + Vector2(120, -200)
	sc._flower(e, Vector2.ZERO, 300.0)
	var cn: Array = g.warns.filter(func(w): return is_same(w.owner, e)).map(func(w): return float(w.ang))   # 各片的中线
	var gap := [0.0, 0.0]   # [离最近一片的中线多远, 方向]：瓣间最宽的那个方向
	for k in 72:
		var a: float = TAU * float(k) / 72.0
		var d: float = cn.map(func(x): return absf(angle_difference(a, x))).min()
		if d > float(gap[0]):
			gap = [d, a]
	for a in [cn[0], gap[1]]:
		sc.spill(e, "试", e.pos + Vector2.from_angle(a) * 150.0, float(a) + PI, 20.0, 1, 2.0)
	sc._tick_spill(e)
	if g.ebullets.size() != 2 or g.ebullets[0].life <= 0.0 or g.ebullets[1].life > 0.0:
		bad.append("无之花：瓣间的余波没散 / 瓣里的也散了")
	e.erase("fl_lane")
	g.ebullets.clear()
	_spill_call(e, func(): sc._double_spill(e, {"pos": e.pos, "ang": 0.2, "len": 1000.0}, true))
	var mk: Array = e.spill_marks[0].pts
	var eb: Array = g.ebullets.filter(func(b): return str(b.spill) == "双击·回声")
	if eb.is_empty() or not eb.all(func(b): return mk.any(func(q): return (q[0] as Vector2).distance_to(b.pos) < 1.0 and absf(angle_difference(float(q[1]), (b.v0 as Vector2).angle())) < 0.2)):
		bad.append("双击·回声：花印的朝向和花飞的方向对不上")
	e.erase("spill_marks")
	var sum := 0
	for k in 12:
		g.ebullets.clear()
		e.pos = O + Vector2.from_angle(TAU * float(k % 6) / 6.0) * 320.0
		g.ppos = O + (e.pos + Vector2.from_angle(2.4 * k) * 280.0 - O).limit_length(470.0)
		sc._bloom(e, e.pos, "回荡")
		for i in 90:
			sc._band_spill(e, e.bands.back(), 100.0 + 5.0 * float(i))
		sum += g.ebullets.size()
	e.erase("bands")
	g.warns = g.warns.filter(func(w): return not is_same(w.owner, e))
	var line := "SPILL_BLOOM 克雷松：回荡第一道 %.1f 片（该 36）" % [float(sum) / 12.0]
	if sum < 12 * 34:
		bad.append("回荡第一道平均只放出 %.1f 片（该 36）" % [float(sum) / 12.0])
	var wide := 0
	var nar := 9.0
	for k in 96:   # 三重闪现第二层：不开到第一层最外那簇的外侧，自己两簇的朝向隔 0.6 弧度以上
		var ds: Array = _tri_open(sc, e, k)
		wide += (ds[1] as Array).filter(func(a): return ds[0].size() > 1 and (a < ds[0][0] or a > ds[0][-1])).size()
		for i in range(1, ds[1].size()):
			nar = minf(nar, float(ds[1][i]) - float(ds[1][i - 1]))
	for nm in ["落击", "三重闪现", "落击·回声", "播种"]:
		var gaps: Array = []
		for k in 24:
			g.ebullets.clear()
			e.pos = O + Vector2.from_angle(TAU * float(k % 6) / 6.0) * 320.0
			e["prev_pos"] = O + Vector2.from_angle(TAU * float((k + 2) % 6) / 6.0) * 320.0
			e["ord_i"] = k
			g.ppos = O + (e.pos + Vector2.from_angle(2.4 * k) * 280.0 - O).limit_length(470.0)
			if nm == "播种":
				sc._sow_spill(e, nm, O + Vector2.from_angle(2.4 * k) * (12.0 * k), 10, 2, 2.2)
			elif nm == "三重闪现":
				_tri_open(sc, e, k)
			else:
				_spill_call(e, func(): sc._land_spill(e, false))
			var bl: Array = g.ebullets.filter(func(b): return str(b.spill) == nm)
			var top := 0.0
			for i in int(1.2 / DT):   # 先停 0.2 秒再飞 1 秒
				sc.MC.step_shots(g, e, DT)
				g.shots.step(DT)
				if i * DT >= 0.7:
					top = maxf(top, _spill_gap(bl.filter(func(b): return b.life > 0.0)))
			gaps.append(top)
		gaps.sort()
		line += "；%s 飞开后簇间 %d（最少 %d）" % [nm, roundi(gaps[12]), roundi(gaps[0])]
		if float(gaps[2]) < 100.0:
			bad.append("%s 飞开 1 秒后簇间圆心距还有不到 100 的：%s" % [nm, gaps.slice(0, 5)])
	print(line + "；三重闪现第二层 96 次开到外侧 %d 簇、两簇最少隔 %.2f 弧度" % [wide, nar])
	if wide > 0 or nar < 0.59:
		bad.append("三重闪现第二层有 %d 簇开到了第一层最外那簇的外侧 / 两簇只隔 %.2f 弧度" % [wide, nar])
	return bad


## 雪祀：旋钮不是 1 时颗数也对（寒链的冰按落点平分、无树之部四段合起来）；沿链的雪要得多不会反而落得少；霜陷的冰和雪不朝着他自己崩。返回毛病
func _shaman_spill_check(sc, e: Dictionary) -> Array:
	var bad: Array = []
	var kk: String = "boss/spill_x_" + str(sc.knob_key(e))
	e.pos = O + Vector2(-150, -250)
	g.ppos = O + Vector2(200, -300)
	for x in [0.9, 1.1, 1.0]:
		Bal.run_over({kk: x})
		for segs in [1, 2, 4]:
			g.ebullets.clear()
			var sn := {"ice": sc.spill_n(e, 18), "left": 0, "segs": segs}
			for i in segs:
				var p: Vector2 = O + Vector2(-300 + 200 * i, 120)
				sc._chain_spill(e, p - Vector2(100, 150), p, sn)
			if g.ebullets.size() != sc.spill_n(e, 18):
				bad.append("寒链 %d 个落点、旋钮 %.1f：冰 %d 颗，该 %d" % [segs, x, g.ebullets.size(), sc.spill_n(e, 18)])
		g.ebullets.clear()
		for k in 4:
			_spill_call(e, func(): sc._cage_spill(e, O + Vector2(0, 120), TAU * (float(k) + 0.3) / 4.0, 120.0, k))
		if g.ebullets.size() != sc.spill_n(e, 12) + sc.spill_n(e, 24):
			bad.append("无树之部、旋钮 %.1f：%d 颗，该 %d" % [x, g.ebullets.size(), sc.spill_n(e, 12) + sc.spill_n(e, 24)])
	var last := 0
	for n in range(6, 40):
		g.ebullets.clear()
		var put: int = sc._snow_along(e, "根爪牵行", O + Vector2(-210, 150), O + Vector2(210, 150), n, 34.0)
		if put < last or put != g.ebullets.size():
			bad.append("沿链的雪：要 %d 颗只落 %d，少要一颗倒落 %d" % [n, put, last])
		last = put
	g.ebullets.clear()
	if sc._snow_along(e, "根爪牵行", O + Vector2(-175, 150), O + Vector2(175, 150), 18, 34.0) != 18:   # 350 长：每侧两片只放得下 6 颗，一片能放 9
		bad.append("沿链的雪：350 长的链子没挑落得多的那种，只落 %d / 18" % g.ebullets.size())
	var frz: bool = g.zone_frozen
	for z in [true, false]:   # 队长站着不动时，二幕多弹的那一下起点落点是同一处：没有方向可撒雪，也不许放出坐标坏掉的弹
		g.zone_frozen = z
		g.ebullets.clear()
		_spill_call(e, func(): sc._chain_spill(e, O + Vector2(0, 120), O + Vector2(0, 120), {"ice": 9, "left": 9, "segs": 1}))
		if g.ebullets.is_empty() or g.ebullets.any(func(b): return not (b.pos as Vector2).is_finite() or not (b.vel as Vector2).is_finite()):
			bad.append("寒链原地再弹一下（场地冻结 %s）：%d 颗，有坐标坏掉的或一颗没出" % [z, g.ebullets.size()])
	g.zone_frozen = frz
	for k in 12:
		g.ebullets.clear()
		var p: Vector2 = O + Vector2(20, 60)
		e.pos = p + Vector2.from_angle(TAU * float(k) / 12.0) * 170.0
		_spill_call(e, func(): sc._crystal_spill(e, p, 0.3))
		if g.ebullets.any(func(b): return absf(angle_difference(((b.pos as Vector2) - p).angle(), ((e.pos as Vector2) - p).angle())) < 0.2):
			bad.append("霜陷的冰朝着雪祀自己崩")
			break
	return bad


## 双王：征服的绺、敕令的簇隔得开，颗数不减；沙漏两股、王令两扑的时砂不叠；马缝里有余波时先不选冲阵，起手后进了缝的散掉；鞭梢收回来的火星避开哈兰。返回毛病
func _twin_spill_check(sc, e: Dictionary) -> Array:
	var bad: Array = []
	if str(e.type) == "khan":
		g.ppos = O + Vector2(120, 80)
		e.pos = O + Vector2(-200, 0)
		sc.spill(e, "试", g.ppos + Vector2(70, 0), 0.0, 20.0, 1, 2.0)
		if g.ebullets.size() != 1 or float(sc._cavalry(e, Vector2.ZERO, 300.0)) >= 0.0 or not g.warns.filter(func(w): return is_same(w.owner, e)).is_empty():
			bad.append("马缝里有余波也起了冲阵")
		if float(sc._cavalry(e, Vector2.ZERO, -1.0)) < 0.0:
			bad.append("合招的冲阵没起")
		sc._tick_ride(e)
		if g.ebullets[0].life > 0.0:
			bad.append("冲阵起手后马缝里的余波没散")
		e.erase("ride_lane")
		g.warns = g.warns.filter(func(w): return not is_same(w.owner, e))
		g.ebullets.clear()
		e.pos = O + Vector2(-60, 170)
		g.ppos = O + Vector2(-300, -250)
		var tp: Vector2 = O + Vector2(210, -40)
		sc._tip_spill(e, tp, ((e.pos as Vector2) - tp).angle(), 12)
		if g.ebullets.size() != 12 or g.ebullets.any(func(b): return absf(((e.pos as Vector2) - b.pos).cross((b.v0 as Vector2).normalized())) < 70.0):
			bad.append("鞭梢收回来的火星没避开哈兰")
		var cn := 0
		var cg := 9999.0
		for k in 96:   # 圈靠边，多数只放得下两三绺，一绺 11–16 颗
			g.ebullets.clear()
			g.ppos = O + Vector2.from_angle(1.3 * k) * 200.0
			sc._ult_spill(e, {"pos": O + Vector2.from_angle(2.4 * k) * (250.0 + 2.0 * k), "r": 240.0})
			cn += g.ebullets.size()
			cg = minf(cg, _spill_gap(g.ebullets))
		print("SPILL_GLASS 哈兰：征服平均 %.1f 颗、两绺最近 %d" % [float(cn) / 96.0, roundi(cg)])
		if cg < 94.0 or cn < 96 * 26:   # 净空 80 + 判定直径约 20，再让每颗随机错开的那一点
			bad.append("征服两绺最近只隔 %.0f / 平均只出 %.1f 颗" % [cg, float(cn) / 96.0])
		return bad
	var tot := 0
	var near := 9999.0
	for x in [1.1, 1.0]:   # 1.1 = 以后开让路时余波加一成；那一轮圈心放到靠边，多数放不下 4 簇
		Bal.run_over({"boss/spill_x_twin": x})
		tot = 0
		for k in (48 if x == 1.0 else 144):
			g.ebullets.clear()
			g.ppos = O + Vector2.from_angle(1.3 * k) * 200.0
			var cl: Array = sc._glass_ring(e, O + Vector2.from_angle(2.4 * k) * (9.0 * k if x == 1.0 else 300.0 + k), 240.0, sc.spill_n(e, 32))
			for i in cl.size():
				tot += (cl[i][1] as Array).size()
				for j in i:
					for p in cl[i][1]:
						for q in cl[j][1]:
							near = minf(near, (p as Vector2).distance_to(q))
	var gl := 9999.0
	var gn := 0
	var ed := 9999.0
	var en := 0
	for k in 24:
		g.ebullets.clear()
		var c: Vector2 = O + Vector2.from_angle(2.4 * k) * (12.0 * k)
		g.ppos = O + (c + Vector2.from_angle(1.1 * k) * 230.0 - O).limit_length(470.0)
		var ax := Vector2.from_angle((O - c).angle() + 0.3 * sin(k))
		sc._glass_spill(e, PackedVector2Array([c, c + ax * 200.0 + ax.orthogonal() * 90.0, c + ax * 200.0 - ax.orthogonal() * 90.0]))
		gl = minf(gl, _spill_min(g.ebullets))
		gn += g.ebullets.size()
		g.ebullets.clear()
		var ww := {"pos": c - ax * 260.0, "ang": ax.angle(), "len": 260.0}
		sc._edict_spill(e, ww)
		for i in int(0.7 / DT):   # 两次扑击隔 0.7 秒
			sc.MC.step_shots(g, e, DT)
			g.shots.step(DT)
		sc._edict_spill(e, ww)
		ed = minf(ed, _spill_min(g.ebullets.filter(func(b): return b.life > 0.0)))
		en += g.ebullets.size()
	print("SPILL_GLASS 路加：敕令平均 %.1f 颗、两簇最近 %d；沙漏平均 %.1f 颗、最近两颗 %d；王令同一处两扑平均 %.1f 颗、最近两颗 %d" % [float(tot) / 48.0, roundi(near), float(gn) / 24.0, roundi(gl), float(en) / 24.0, roundi(ed)])
	if near < sc.SPILL_CLEAR - 0.5 or tot < 48 * 28:
		bad.append("敕令两簇最近只隔 %.0f / 平均只出 %.1f 颗" % [near, float(tot) / 48.0])
	if gl < 15.0 or ed < 15.0:
		bad.append("时砂叠在一起：沙漏最近 %.0f、王令最近 %.0f" % [gl, ed])
	var st: Array = _glass_run(sc, e, true)
	var ot: Array = _glass_run(sc, e, false)
	print("SPILL_GLASS 沙漏 48 次，站着中弹 %d 次、往外直跑 %d 次，平均每次 %.1f 颗" % [st[1], ot[1], st[2]])
	if int(st[1]) > 2 or int(ot[1]) > 2 or float(st[2]) < 14.0:
		bad.append("沙漏的沙冲着队长去 / 出得太少：站着 %s、往外 %s" % [st, ot])
	return bad


## 招式余波公共函数（docs/448 §8.1，协调人 12-22；sami_boss.spill 一族），逐只查：旋钮 0 时每个入口都不出弹、不排延时、不动敌人随机流；旋钮 1 时每个入口都放得出、
## 在场 ≤2.6 秒、招名对得上批号，倒在地上（coma）时不出；离队长 60 以内 / 圈外不出、沿线和沿弧的出点颗数不少、都在场内、簇间圆心距够（净空 ≥80）、弧上不朝队长 ±15°、
## 飞出圈边当帧散、圈内到期也散、单颗真扣血 = 最大生命 5% × 难度 × 队长自己的减伤；雪祀倒下时余波跟着散。返回失败数
func _spill_check() -> int:
	var fails := 0
	var seen := {}   # 脚本路径 → [脚本, 查过的入口]
	var sv := [g.zone_r, g.zone_next_r, g.ppos, g.rng_enemy.state]
	g.rng_enemy.seed = 40122   # 每次跑同一组摆放
	g.zone_r = 520.0
	g.zone_next_r = 520.0
	for t in ["cresson", "khan", "lion", "shaman", "shaman2", "vine2"]:
		var e: Dictionary = g.spawner.new_enemy(t, O + Vector2(-150, 0))
		var sc = g.bai.boss(t)
		var bad: Array = []
		g.enemies.append(e)
		g.ebullets.clear()
		g.ppos = O + Vector2(180, 0)
		var st: int = g.rng_enemy.state
		var x_key: String = "boss/spill_x_" + str(sc.knob_key(e))
		var x_one: float = 1.0 / float(sc.RAMP_SPILL[0]) if t == "cresson" else 1.0   # 克雷松的颗数还按段打折（一幕 0.6）：除掉，下面照 1 倍的颗数查
		Bal.run_over({x_key: 0.0})
		if sc.spill(e, "试", O, 0.0, 100.0, 1, 2.0) or not g.ebullets.is_empty() or g.rng_enemy.state != st:
			bad.append("旋钮 0 也出弹 / 动随机流")
		e["prev_pos"] = O + Vector2(120, -200)   # 克雷松落地要读的两项
		e["ord_i"] = 0
		var calls: Array = _spill_calls(sc, e)
		var gs: GDScript = sc.get_script()
		seen[gs.resource_path] = [gs, seen.get(gs.resource_path, [gs, []])[1] + calls.map(func(c): return c[0])]
		var names: Array = sc.all_moves(e).map(func(m): return str(m[0])) + ["落击", "三重闪现", "决胜·征服", "决胜·敕令", "对决", "落地"]
		for k in [0, 1, 2]:   # 旋钮 0 / 旋钮 1 / 旋钮 1 但倒在地上
			if k == 1:
				Bal.run_over({x_key: x_one})
			e["coma"] = k == 2
			for c in calls:
				g.ebullets.clear()
				e.erase("spill_marks")
				st = g.rng_enemy.state
				var nq: int = _spill_call(e, c[1])
				if k != 1:
					if not g.ebullets.is_empty() or nq > 0 or e.has("spill_marks") or g.rng_enemy.state != st:
						bad.append("%s %s 也出弹 / 排延时 / 动随机流" % ["旋钮 0 时" if k == 0 else "倒在地上时", c[0]])
				elif g.ebullets.is_empty():
					bad.append("旋钮 1 时 %s 一颗没出" % c[0])
				if k == 1 and c.size() > 2:
					g.rng_enemy.state = st
				for b in g.ebullets:
					if float(b.life) > 2.6001 or not str(b.spill).trim_suffix("·回声") in names:
						bad.append("%s：在场 %.2f 秒（该 ≤2.6）/ 招名 %s 不在招表里" % [c[0], float(b.life), str(b.spill)])
						break
			if t == "shaman" and k == 1:
				sc._ice_bits(e, "试", O + Vector2(-60, 60), 0.0, 3, 1, 2.0)
				sc.shot(e, O, 0.0, 100.0, 1, 0.05, {})
				sc.on_kill(e)
				if g.ebullets.filter(func(b): return b.life > 0.0).size() != 1:
					bad.append("雪祀倒下时余波没散 / 自己的冰棱也散了")
		e.erase("coma")
		g.ebullets.clear()
		if sc.spill(e, "试", g.ppos + Vector2(40, 0), 0.0, 100.0, 1, 2.0) or sc.spill(e, "试", O + Vector2(0, 512), 0.0, 100.0, 1, 2.0):
			bad.append("离队长 40 / 圈边也出")
		if sc.spill(e, "试", g.ppos + Vector2(-110, 10), 0.0, 200.0, 1, 2.0) or not sc.spill(e, "试", g.ppos + Vector2(-110, 10), PI, 200.0, 1, 2.0) or not sc.spill(e, "试", g.ppos + Vector2(-140, 10), 0.0, 200.0, 1, 2.0):
			bad.append("0.7 秒内会碰上的也出 / 不该拦的拦了")
		var lost := 0
		for k in 60:
			var a: Vector2 = O + Vector2.from_angle(2.4 * k) * (7.0 * k)
			var u := Vector2.from_angle(1.7 * k)
			var sg: Array = sc.spill_seg(a, a + u * 1000.0)
			if sg.is_empty():
				continue
			var ps: Array = sc.spill_line(a, a + u * 1000.0, 36, 14.0, [1.0, -1.0], 0.1 * float(k % 7))
			var xs := {1.0: [], -1.0: []}
			for q in ps:
				lost += int(not sc.spill_in(q[0]))
				xs[q[1]].append(((q[0] as Vector2) - a).dot(u))
			for s in xs:
				xs[s].sort()
				for i in range(1, xs[s].size()):
					var gp: float = float(xs[s][i]) - float(xs[s][i - 1])
					if gp > 30.0 and gp < sc.SPILL_CLEAR - 0.5:
						bad.append("沿线两簇只隔 %.0f" % gp)
			if ps.size() != 36:
				bad.append("沿线少了：%d / 36" % ps.size())
		var out_n := 0
		for k in 60:
			var c: Vector2 = O + Vector2.from_angle(2.4 * k) * (5.0 * k)
			var pa: Array = sc.spill_arc(c, 220.0, 1.1 * k, 1.05, 3, 190.0)
			for i in pa.size():
				out_n += int(not sc.spill_in(pa[i][0], 40.0))
				if absf(angle_difference(float(pa[i][1]), (g.ppos - c).angle())) < sc.SPILL_FACE - 0.001:
					bad.append("弧上正对队长")
				for j in i:
					if (pa[i][0] as Vector2).distance_to(pa[j][0]) < 189.5:
						bad.append("弧上两簇心只隔 %.0f" % (pa[i][0] as Vector2).distance_to(pa[j][0]))
		if out_n > 0 or lost > 60 * 36 * 0.03:
			bad.append("弧上 %d 簇心、沿线 %d / 2160 颗在圈外出不来" % [out_n, lost])
		for n in range(1, 25):   # 簇形排出来的颗数要对
			if sc.spill_rows(n).reduce(func(x, y): return x + y, 0) != n or (t == "lion" and sc._glass_rows(n).reduce(func(x, y): return x + y, 0) != n):
				bad.append("%d 颗的簇形排错了：%s" % [n, sc.spill_rows(n)])
		if t == "cresson":   # 一簇花瓣：片数对、两两不叠
			for n in range(1, 33):
				for big in [false, true]:
					var sp: Array = sc._spots(n, big)
					var nd := INF
					for i in sp.size():
						for j in i:
							nd = minf(nd, (sp[i] as Vector2).distance_to(sp[j]))
					if sp.size() != n or nd < 22.0:
						bad.append("一簇 %d 片摆出 %d 片、最近 %.0f（大瓣 %s）" % [n, sp.size(), nd, big])
		if t in ["khan", "lion"]:
			g.ebullets.clear()
			bad.append_array(_twin_spill_check(sc, e))
			Bal.run_over({x_key: 1.0, "boss/twin_form": 1.0, "boss/twin_pose": 1.0, "boss/twin_canon": 1.0})
			e["decisive"] = true
			var bw: Array = _brew_run(sc, e)
			st = g.rng_enemy.state
			var lw: Array = [_stomp_run(sc, e, false), _stomp_run(sc, e, true)]
			g.rng_enemy.state = st
			print("SPILL_STOMP %s 前蹄落地 %d 次，往外直跑中弹 %d 次、站着 %d 次，平均每次 %.1f 颗" % [t, lw[0][0], lw[0][1], lw[1][1], lw[0][2]])
			if int(lw[0][1]) > 1 or float(lw[1][2]) < 40.0:
				bad.append("前蹄落地滚开的弹挡住往外直跑的路 / 出得太少：%s" % [lw])
			e.erase("decisive")
			Bal.run_over({x_key: x_one})
			print("SPILL_BREW %s 决胜大招蓄力 %d 次，往外直跑中弹 %d 次，平均每次 %.1f 颗" % ([t] + bw))
			if int(bw[1]) > 1 or float(bw[2]) < 40.0:
				bad.append("圈心漫出来的弹挡住往外直跑的路 / 出得太少：%s" % [bw])
			var dw: Array = [_duel_run(sc, e, false), _duel_run(sc, e, true)]
			print("SPILL_DUEL %s 对决 %d 次，躲在缺口里往外直跑中弹 %d 次、站着 %d 次，平均每次 %.1f 颗" % [t, dw[0][0], dw[0][1], dw[1][1], dw[0][2]])
			if int(dw[0][1]) + int(dw[1][1]) > 1 or float(dw[0][2]) < 8.0:
				bad.append("对决溅出来的弹挡住缺口 / 出得太少：%s" % [dw])
		if t == "cresson":
			g.ebullets.clear()
			bad.append_array(_cresson_spill_check(sc, e))
		if t in ["shaman", "shaman2"]:
			bad.append_array(_shaman_spill_check(sc, e))
			var ch: Array = _chain_run(sc, e)
			print("SPILL_CHAIN %s 寒链 %d 次，往外直跑中弹 %d 次，平均每次 %.1f 颗" % ([t] + ch))
			if int(ch[1]) > 2 or float(ch[2]) < 24.0:
				bad.append("寒链的雪挡住往外直跑的路 / 出得太少：%s" % [ch])
		e.pos = O + Vector2(-150, 0)
		g.ppos = O + Vector2(180, 0)
		if t == "cresson":
			var pr: Array = _petal_run(sc, e)
			print("SPILL_PETAL 克雷松的花瓣离自己最近 %.0f；平均每次 落击 %.1f、三重闪现 %.1f、双击 %.1f 片" % pr)
			if float(pr[0]) < 99.5 or float(pr[1]) < 12.0 or float(pr[2]) < 20.0 or float(pr[3]) < 9.0:   # 改前最近 16，颗数 14 / 24 / 14
				bad.append("花瓣盖住 Boss / 出得太少：%s" % [pr])
			var pi: Array = _pile_run(sc, e)
			print("SPILL_PILE 克雷松同一处先后两簇：40 px 里最多 %d 颗，平均 %.1f" % pi)
			if float(pi[1]) > 8.0:   # 不让开时平均 10 以上
				bad.append("前后两拨花瓣叠成一团：%s" % [pi])
		if t == "khan":
			var sw: Array = _sweep_run(sc, e)
			print("SPILL_SWEEP 鞭扫 %d 次，往外直跑中弹 %d 次，平均每次 %.1f 颗" % sw)
			if int(sw[1]) > 1 or float(sw[2]) < 10.0:   # 不让路时 48 次中 14 次、平均 16 颗
				bad.append("鞭扫的火星挡住往外直跑的路 / 出得太少：%s" % [sw])
		g.ebullets.clear()
		sc.spill(e, "试", O + Vector2(0, 470), PI * 0.5, 300.0, 1, 5.0, {"hold": 0.0})
		for i in 12:
			g.shots.step(DT)
			if not g.ebullets.is_empty() and g.ebullets[0].life > 0.0 and (g.ebullets[0].pos as Vector2).length() > 520.0:
				bad.append("飞出圈边没散")
				break
		if g.ebullets.is_empty() or g.ebullets[0].life > 0.0:
			bad.append("圈边那颗没出 / 没散")
		g.ebullets.clear()
		g.ppos = O + Vector2(180, 0)
		sc.spill(e, "试", O + Vector2(-60, 200), PI, 100.0, 1, 1.0)   # 慢于 30 的弹本来就不续命，要快一点才查得出
		for i in int(1.4 / DT):
			sc.MC.step_shots(g, e, DT)
			g.shots.step(DT)
		if g.ebullets.is_empty() or g.ebullets[0].life > 0.0:
			bad.append("圈内的余波到期没散")
		g.ebullets.clear()
		g.t += 3.0   # 错开主控保护的 2 秒合计
		g.hp = g.max_hp
		_lamp()
		g.invuln = 0.0
		g.combat.enemy_hit(0.05 * g.max_hp, {"boss": true, "src_type": t}, false, false, ["远程", "法术"], "bullet")   # 参照：同一条管线打 5% 最大生命，量出队长自己的减伤（水月法抗等）
		var own_k: float = (g.max_hp - g.hp) / (0.05 * g.max_hp)
		g.t += 3.0
		g.hp = g.max_hp
		_lamp()
		g.invuln = 0.0
		sc.spill(e, "试", g.ppos + Vector2(-180, 2), 0.0, 200.0, 1, 3.0, {"hold": 0.0})
		for i in 40:
			g.shots.step(DT)
			if g.hp < g.max_hp:
				break
		var dif: float = float(e.dmg) / float(D.ENEMIES[t].dmg) / Bal.v("boss/dmg_x_" + t, 1.0)   # 难度和局内涨伤照常乘
		var want: float = 0.05 * dif * own_k   # 5% 写死在这里，不跟着 SPILL_PCT 变
		var got: float = (g.max_hp - g.hp) / g.max_hp
		print("SPILL_DMG %s 真扣血 %.4f（该 %.4f = 5%% × 难度 %.2f × 队长自己的减伤 %.2f）；沿线出不来 %d / 2160" % [t, got, want, dif, own_k, lost])
		if absf(got - want) > 0.004:
			bad.append("单颗真扣血 %.3f，该 %.3f" % [got, want])
		if t == "cresson":   # 第一条命打空：没出发的花瓣散、花印撤；已经飞起来的照飞
			g.ebullets.clear()
			sc.spill(e, "试", O + Vector2(-60, 200), PI, 20.0, 1, 2.0)
			sc.spill(e, "试", O + Vector2(-60, -200), PI, 20.0, 1, 2.0, {"hold": 0.0})
			e["spill_marks"] = [{}]
			if not sc.on_lethal(e) or g.ebullets.size() != 2 or g.ebullets[0].life > 0.0 or g.ebullets[1].life <= 0.0 or e.has("spill_marks"):
				bad.append("第一条命打空时，没出发的花瓣 / 花印还留着")
		Bal.run_over({})
		g.ebullets.clear()
		g.enemies.erase(e)
		for b in bad.slice(0, 4):
			print("FAIL sami_spill %s %s" % [t, b])
		fails += bad.size()
	for k in seen:   # 新加的入口漏了自检参数
		for m in seen[k][0].get_script_method_list():
			if str(m.name).ends_with("_spill") and m.name != "_tick_spill" and not str(m.name) in seen[k][1]:
				print("FAIL sami_spill %s 的 %s 没写进 _spill_calls" % [k.get_file(), m.name])
				fails += 1
	g.zone_r = sv[0]
	g.zone_next_r = sv[1]
	g.ppos = sv[2]
	g.rng_enemy.state = sv[3]
	g.hp = g.max_hp
	g.invuln = 0.0
	return fails


## 12-22 docs/448 A7（快检 sami_boss_load）：bosses/sami 下每个脚本都能加载、实例化；enemies.json 里每只萨米 Boss 都能生成、all_moves 非空；
## 另并进利刃刀光画即判（_wave_check）、古老缠绕只减速不定身（_entangle_check）、木裂冰屑同种子一致（_shard_seed_check）、扑击不多挡降下国度（_pounce_gate_check）、木裂连冲预警起点（_lunge_check）、
## 招式余波公共函数（_spill_check）
func _sami_load() -> void:
	var fails := 0
	var dir := "res://scripts/enemies/bosses/sami/"
	var n := 0
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		n += 1
		var s = load(dir + f)
		if s == null or not (s as GDScript).can_instantiate():
			print("FAIL sami_load %s" % f)
			fails += 1
	var nb := 0
	for t in D.ENEMIES:
		if not str(D.ENEMIES[t].get("script", "")).begins_with("sami/"):
			continue
		nb += 1
		var e: Dictionary = g.spawner.new_enemy(str(t), O)
		var sc = g.bai.boss(str(t))
		if sc == null or not sc.has_method("all_moves") or (sc.all_moves(e) as Array).is_empty():
			print("FAIL sami_load %s all_moves" % t)
			fails += 1
	if n == 0 or nb == 0:
		print("FAIL sami_load scripts=%d bosses=%d" % [n, nb])
		fails += 1
	fails += _wave_check()
	fails += _entangle_check()
	fails += _shard_seed_check()
	fails += _pounce_gate_check()
	fails += _lunge_check()
	fails += _spill_check()
	print("SAMI BOSS LOAD failures=%d scripts=%d bosses=%d" % [fails, n, nb])


## ---- 12-22 docs/448 A1–A5：挡住自己挑招 / 出招前摆场 / 出招后补正式选招会写的东西 / 按来源计数

## 挡住 Boss 自己挑招，但不碰 busy_t：利刃处刑与静场、雪祀祭鼓、各压力层照常按自己的节拍走
## （原来每帧把 busy_t 顶到下一招之后：利刃 _beat 饿死、处刑一次不放、_quiet 恒真，弧刃 / 同行者 / 铺场全停，降下国度恒 -1）。
## 意志 / 木裂这次不动，照旧顶 busy_t（主循环里）
func _ai_hold(b: Dictionary) -> void:
	b["demo_hold"] = true   # sami_boss.pick、雪祀 _plan / _rest 直接返回
	match str(b.type):
		"knight_boss":
			if g.t > float(b.get("demo_combo", -1.0)):
				b["seal_t"] = g.t + 1.0   # 不自己挑招、不接连段（封印只挡起新招，手上的照走完）
				b["knight_combo_active"] = false
				b["knight_combo_queue"] = []
		"paranoia":
			b["pc_next"] = 1e9   # 不自己起连段
			b["pc_rested"] = true
			if float(b.get("demo_shell", INF)) <= g.t:
				b.erase("demo_shell")
				if float(b.get("cocoon_t", 0.0)) > 0.0:
					b.shell_room = b.shell_max   # 照正式局的路打破外壳
					g.bai.boss("paranoia").absorb_damage(b, b.shell_max)
			elif b.has("demo_shell") and int(g.t * 2.0) % 2 == 0 and float(b.get("shell_hp", 0.0)) > float(b.shell_max) * 0.2:
				g.bai.boss("paranoia").absorb_damage(b, b.shell_max * 0.012)
		"blade", "wanderer":
			b["grp_t"] = 1e9   # 出招组不起；组空时回落的 pick 由 demo_hold 挡
			b["grp"] = []
		"vine", "vine2":
			b["grp_t"] = 1e9
			b["grp"] = []
			b["vb_t"] = 1e9    # 主拍藤鞭（抽击 / 根鞭 / 致幻缠绕）本身在招表里逐招演，不自己敲
			b["bur_t"] = 1e9   # 位移破土不演（会把本体挪走）


## 出招前摆场：雪祀按幕设生命（祭鼓 seg：一幕满血、二幕 0.5、部族应和 0.3）；克雷松三重闪现只能在落地后、下一个落点圈亮之前起，把下一跳推到 3 秒后
func _ai_prep(b: Dictionary, nm: String) -> void:
	match str(b.type):
		"shaman", "shaman2":
			if nm == "部族应和":
				b["gates_passed"] = 1
			b.hp = float(b.maxhp) * (0.3 if nm == "部族应和" else (0.5 if int(b.get("gates_passed", 0)) >= 1 else 1.0))
		"cresson":
			if nm == "三重闪现" and not b.has("jump") and not b.has("land_warned"):
				b.blink_t = maxf(float(b.blink_t), g.t + 3.0)


## 强制出招后补上正式选招会写的东西：雪祀 cast_until / mv_bars（第 2 拍减半、出招那一小节的重拍让路，同 _plan / _cast）。
## 藤蔓 / 克雷松 / 游荡者的 §19 #3 让路改由 sami_boss.cast 记（12-22 第三步补充 P0），这里不再补写
func _ai_after(sc, b: Dictionary, _nm: String, busy: float) -> void:
	b.busy_t = g.t + busy + 0.3
	match str(b.type):
		"shaman", "shaman2":
			b["cast_until"] = g.t + busy
			if b.has("bar0") and b.has("mv_bars"):
				var span: float = 4.0 * float(sc._bt(b))
				var k0: int = maxi(0, int(ceil((g.t - float(b.bar0)) / span)))
				var k1: int = int(floor((g.t + busy - float(b.bar0)) / span))
				for bar in range(k0, maxi(k0, k1) + 1):
					b.mv_bars[bar] = true


func _src_new(t0: float) -> Dictionary:
	return {"t0": t0, "mv_sp": 0, "mv_pk": 0, "old_pk": 0, "lay_pk": 0, "lay_new_pk": 0, "lay_old_pk": 0, "lay_sp": {}, "lay_pke": {}}


func _src_peak(src: Dictionary, mv_now: int, old_now: int, lay_now: Dictionary, lay_new := 0, lay_old := 0) -> void:
	src.mv_pk = maxi(int(src.mv_pk), mv_now)
	src.old_pk = maxi(int(src.old_pk), old_now)
	src.lay_new_pk = maxi(int(src.lay_new_pk), lay_new)
	src.lay_old_pk = maxi(int(src.lay_old_pk), lay_old)
	var tot := 0
	for k in lay_now:
		tot += int(lay_now[k])
		src.lay_pke[k] = maxi(int(src.lay_pke.get(k, 0)), int(lay_now[k]))
	src.lay_pk = maxi(int(src.lay_pk), tot)


## 一招一行：mv = 这招自己（窗内新生、不带 lay）；lay = 压力层 / 常驻层（弹带 lay，各层 [新生颗数, 同屏峰值]）；old = 窗前生的无 lay 弹（上一招残留）；
## lay_peak 压力层同屏峰值（含窗前残弹），拆成 lay_new_peak（窗内新生）/ lay_old_peak（窗前残弹）（12-22 二次复核 M2）；
## all_peak = 同屏全部（= SAMI_FX_DEMO_BUL 的 peak）。各项峰值不在同一帧，不能相加
func _src_line(cur: String, src: Dictionary, all_pk: int) -> String:
	var ly := {}
	for k in src.lay_sp:
		ly[k] = [int(src.lay_sp[k]), int(src.lay_pke.get(k, 0))]
	for k in src.lay_pke:
		if not ly.has(k):
			ly[k] = [0, int(src.lay_pke[k])]
	return "SAMI_FX_DEMO_SRC %s mv_spawned=%d mv_peak=%d lay_peak=%d lay_new_peak=%d lay_old_peak=%d old_peak=%d all_peak=%d lay=%s" % [cur, int(src.mv_sp), int(src.mv_pk), int(src.lay_pk), int(src.lay_new_pk), int(src.lay_old_pk), int(src.old_pk), all_pk, JSON.stringify(ly)]


## --moves=招1,招2：只演这几招（局部确认录像用）；--plan=招1,招1,招2：照名单的顺序放，写两遍放两遍（双王还能写 倒下·khan / 倒下·lion）；--fervor=<层>：哈兰的战意一直压在这么多层；--rec=<目录>：（开窗口跑）逐帧存 f00000.png …；--lead=<秒>：第一招前先空走几秒
func _ai_only() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--moves="):
			return Array(a.substr(8).split(","))
	return []

extends RefCounted
## 局内配乐调度：按战斗强度 / Boss / 灯火选曲与分层（Sfx 负责播放与对拍），--musiclog 记录。
## 2026-09-26 从 game.gd 拆出。

const D = preload("res://scripts/data.gd")   # enemies.json final_track（docs/367 §3）
const Game = preload("res://scripts/game.gd")   # 带类型：g.xxx 能推断类型，成员名拼错在加载时就报错
const Bal = preload("res://scripts/core/balance.gd")
const UM = preload("res://scripts/ui_motion.gd")
var g: Game
var stinger_done := false
var lamp_prev := 100.0          # 上一帧灯火：战斗中降到 0 那一刻播 lamp_empty
var lamp_out_done := false      # 倒下过渡里灯光半径收到 0（Game.DEATH_LAMP_T）时播「灯灭」（tools/gen_sfx_lamp.py）
var music_lv := 0               # 战斗配乐强度：0 平静 / 1 交战（打击乐）/ 2 激战（全奏），docs/21 v2.0
var music_hold := 0.0           # 降一档之前还要保持的秒数
var music_calm := 0.0           # Boss 倒下后的喘息（秒）：只要局面不到激战，就压回平静层
var music_boss := false
var music_hp_avg := -1.0        # 生命的 4 秒指数均值：当前生命比它低多少 = 近几秒的净掉血（治疗抵掉的不算）
var music_t := 0.0              # 上次更新时的局内时间：各计时按局内时间走（暂停 / 选卡时不动，平衡批跑加速时也对）
var music_horde := 0.0          # 大群来袭后维持激战的秒数
var music_hot := 0.0            # 分数连续够「激战」的秒数（一闪而过的尖峰不升档）
var music_danger := false
var music_log: bool = Cfg.dev_args().has("--musiclog")   # 打印配乐状态切换（调强度阈值用）
var music_log_key := ""
var music_log_tick := -1


func _init(game: Game) -> void:
	g = game


func update(_dt: float) -> void:
	if g.demo_op != "":
		return
	var target := 20000.0
	if g.state == g.S.PLAY and g.lamp < 30.0:
		target = lerp(700.0, 4000.0, g.lamp / 30.0)
	if g.state == g.S.PAUSE or g.state == g.S.CHOICE or g.state == g.S.SHOP or g.state == g.S.SHOW or g.state == g.S.STATS or g.state == g.S.INTRO or g.state == g.S.OPENING:
		target = 1800.0
	if g.hurt_duck > 0.0:
		target = minf(target, Bal.v("fx/hurt_duck_hz", 900.0))   # 重击闷音（combat.hurt 写，docs/53）
	if g.ult != null and UM.now() < float(g.ult.hush_until):
		target = minf(target, 400.0)   # 逻各斯终结技：配乐闷成一片寂静（用户 10-31「时空暂停的感觉」）
	Sfx.cut_target = target
	Sfx.view = g.world.view_rect(0.0) if g.state == g.S.PLAY and g.world != null else Rect2()   # 带位置的音效按离画面多远降音量（Sfx.play_at）
	if g.state == g.S.PLAY and lamp_prev > 0.0 and g.lamp <= 0.0:
		Sfx.play("lamp_empty", -6.6, 1.0, 0.0)   # 灯火熄灭（之后持续掉血）：噗噗灭掉 + 低沉小调
	lamp_prev = g.lamp
	if g.state != g.S.PLAY:
		Sfx.loop_stop("ulp_charge_loop")   # 暂停 / 选卡 / 倒下时蓄力循环音别一直响（doctor.tick_input 不跑）
	Sfx.vol_target = -4.0 if g.ult == null or UM.now() >= float(g.ult.hush_until) else -26.0
	# ---- 选曲与战斗分层（v2.0 配乐，docs/21）
	if g.state == g.S.DEAD or g.state == g.S.WIN:
		# 灯灭：过渡被跳过（state_age 直接跳到 DEATH_T）就不播，免得在结算面板上响
		if g.state == g.S.DEAD and not lamp_out_done and g.state_age >= Game.DEATH_LAMP_T:
			lamp_out_done = true
			if g.state_age < Game.DEATH_T:
				Sfx.play("lamp_out", Sfx.LAMP_OUT_DB, 1.0, 0.0)
		# 结算配乐（10-28 用户换新主题曲）：倒下过渡里先把战斗曲收掉，结算入场（黑场）时主题曲从头淡入；胜利直接进结算
		if not stinger_done:
			if g.state == g.S.WIN or g.state_age >= Game.DEATH_T:
				stinger_done = true
				Sfx.play_settle(g.state == g.S.WIN)
			else:
				Sfx.music_out(1.2)
		return
	if g.victory.active and g.victory.finale:
		# 最终 Boss 击破演出（victory_flow / boss_intro）：慢动作里收掉 Boss 曲，进 WIN 后结算入场再放主题曲
		Sfx.music_out(1.5)
		return
	if g.state == g.S.SHOP:
		Sfx.play_music("shop")
		return
	if g.state == g.S.OPENING or (g.state == g.S.INTRO and g.intro_back == g.S.PLAY and Sfx.track_playing("opening")):
		# 开场动画（及首次进入的指南）：播放开场引子《沉降》，动画结束后战斗曲淡入
		Sfx.play_music("opening")
		return
	if g.final_boss != null and not g.final_boss.dead:
		Sfx.play_music(final_track(g.final_boss.type))
		# 二段：半血以下。伊祖米克以 35% 生命、无敌的学习阶段登场，要进入解读阶段（phase 2）后才算（docs/38 B0 第 9 项）
		var fb: Dictionary = g.final_boss
		var fhp: float = float(fb.hp)
		var fmx: float = float(fb.maxhp)
		var grp: Array = g.spawner.final_group(str(fb.type))
		if grp.size() > 1:
			# 双王（12-22 docs/448 二次复核 twin:F1）：按两王合计血量判（同 twin._phase 分幕）；先倒的王交出 final_boss 后不再按剩下那位自己的血量回落到一段
			fhp = 0.0
			fmx = 0.0
			for b in g.bosses:
				if str(b.type) in grp:
					fhp += maxf(0.0, float(b.hp))
					fmx += float(b.maxhp)
		var p2: bool = fhp < fmx * 0.5 and not (fb.type == "izumik" and fb.phase == 1)
		Sfx.set_final_phase(p2)
		music_boss = true
		write_log("%s %s" % [final_track(fb.type), "p2" if p2 else "p1"])
		return
	if g.spawner.boss_alive():
		Sfx.play_music("boss")
		music_boss = true
		write_log("boss")
		return
	if music_boss:
		music_boss = false
		music_calm = 12.0
		music_lv = 0
		music_horde = 0.0
	# 战斗曲三段：按威胁等级推进（0–1 开局 / 2–3 中期 / 4+ 后期），换段落在小节线上
	var sec := "battle1" if g.threat < 2 else ("battle2" if g.threat < 4 else "battle3")
	Sfx.play_music(sec)
	var dt := clampf(g.t - music_t, 0.0, 1.0)
	music_t = g.t
	# 强度打分：一屏内的敌人密度（门槛随时间提高）+ 精英 + 大群 + 缩圈 + 近几秒掉血；技能不再算（几乎一直有技能在放）
	var near := 0
	var elite := false
	for e in g.enemies:
		if e.dead or e.chest:
			continue
		if e.elite:
			elite = true
		if e.pos.distance_squared_to(g.ppos) < 640000.0:
			near += 1
	if music_hp_avg < 0.0:
		music_hp_avg = g.hp
	music_hp_avg += (g.hp - music_hp_avg) * minf(1.0, dt / 4.0)
	var hurt := (music_hp_avg - g.hp) / maxf(g.max_hp, 1.0)
	if g.horde_warn > 0.0 or g.horde_hit > 0.0:
		music_horde = 15.0
	music_horde = maxf(0.0, music_horde - dt)
	# 正常密度（机器人实测 800 像素内敌人数，中位到上四分位之间，docs/21 标定记录）≈ 55 + 0.25·t；比它多出来的部分才加分
	var score := maxf(0.0, float(near) / (55.0 + 0.25 * g.t) - 1.0)
	if elite:
		score += 0.45
	if music_horde > 0.0:
		score += 1.0
	if g.zone_state == 2:
		score += 0.45
	if hurt > 0.12:
		score += 0.5
	if g.threat >= 4:
		score += 0.15
	var lv := 2 if score >= 1.15 else (1 if score >= 0.35 or g.t > 20.0 else 0)
	music_hot = music_hot + dt if lv == 2 else 0.0
	if lv == 2 and music_lv < 2 and music_hot < 1.5:
		lv = 1
	music_calm = maxf(0.0, music_calm - dt)
	if music_calm > 0.0 and lv < 2:
		lv = 0
	# 升档马上（落在下一个小节线；激战要连续 1.5 秒够格），降档要这一档连续 12 秒不够格
	if lv >= music_lv:
		music_lv = lv
		music_hold = 12.0
	else:
		music_hold -= dt
		if music_hold <= 0.0:
			music_lv -= 1
			music_hold = 8.0
	var out_zone := g.zone_state != 0 and g.ppos.distance_to(g.zone_c) > g.zone_r
	music_danger = g.hp < g.max_hp * (0.42 if music_danger else 0.35) or g.lamp <= 0.0 or out_zone
	Sfx.set_battle(music_lv, music_danger)
	write_log("%s lv%d%s score=%.2f near=%d" % [sec, music_lv, " danger" if music_danger else "", score, near])


## --musiclog：配乐状态变化时打印一行（只比较曲目 / 档位 / 危险，分数随附）；另外每 5 秒采样一行（MUSICS）
## 最终 Boss 的曲目：结局二 / 三 / 四各有自己的分层曲（docs/164 §7），其余（结局一）和缺文件时用 final
## 最终 Boss 的配乐键：enemies.json 的 final_track（docs/367 §3），没写的用 final

static func final_track(btype: String) -> String:
	var t: String = str(D.ENEMIES.get(btype, {}).get("final_track", "final"))
	return t if Sfx.lay.has(t) else "final"


func write_log(s: String) -> void:
	if not music_log:
		return
	var key := s.get_slice(" score", 0)
	if key != music_log_key:
		music_log_key = key
		print("MUSIC t=%.1f %s" % [g.t, s])
	if int(g.t / 5.0) != music_log_tick:
		music_log_tick = int(g.t / 5.0)
		var close := 0
		var elite := 0
		for e in g.enemies:
			if not e.dead and not e.chest:
				if e.pos.distance_squared_to(g.ppos) < 90000.0:
					close += 1
				if e.elite:
					elite += 1
		print("MUSICS t=%.0f n=%d close=%d elite=%d horde=%.0f zone=%d hurt=%.2f threat=%d hp=%.2f | %s" % [
			g.t, g.enemies.size(), close, elite, music_horde, g.zone_state, (music_hp_avg - g.hp) / maxf(g.max_hp, 1.0), g.threat, g.hp / maxf(g.max_hp, 1.0), s])

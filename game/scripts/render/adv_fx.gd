extends RefCounted
## 进阶杂兵的出手特效（危机合约「进阶杂兵」，docs/425 §12.32）：让进阶型出手和基础型一眼分得开。
## 只加画面（g.fx 粒子 / 贴地贴花），不碰任何玩法随机流（只用 g.vrng）；判定、伤害、时机在 enemy_ai / enemies.gd。
## enemies.json 的 adv_fx 键选配方（"slider" / "icebrk" …）；balance enemy/adv_fx：0 = 不加（同基础型）、1 = 加。
## 敌弹颜色不变（§12.32：差异只放在形状、档位、前摇、命中反馈、拖尾 / 碎屑）。
## 12-06 退回意见（用户 + 协调人逐帧看过）：滑动者拖痕改贴地暗色黏液（弯、宽窄不齐、边缘不规整、不发光、1–2 秒淡掉），
## 出手前的青色收缩圈保留，残影不要；凿冰人命中改冰面裂纹 + 白 / 浅青冰屑 + 少量雪粉 + 地上一小块裂冰慢慢淡掉（原来的深色地裂像海嗣触手）。

const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")

var g

# 滑动者黏液：基础型 ecol 的蓝绿压暗，不发光（贴花 fx_goo_blob 自带颜色，飞溅粒子同色系）
const GOO_DARK := Color(0.12, 0.19, 0.21, 0.9)
const GOO_MID := Color(0.2, 0.31, 0.34, 0.85)
const WARN_RING := Color(0.5, 0.85, 1.2)
# 凿冰：萨米寒色。冰屑白 / 浅青（雪地上靠数量和迸开的动势读），雪粉更淡更慢
const ICE_WHITE := Color(0.95, 0.99, 1.0, 1.0)
const ICE_CYAN := Color(0.66, 0.9, 1.0, 1.0)
const ICE_BLUE := Color(0.32, 0.6, 0.82, 0.95)   # 少量深一档的碎片，让一簇冰屑在亮雪上有轮廓
const SNOW := Color(0.93, 0.97, 1.0, 0.7)
const FROST := Color(0.7, 0.92, 1.05, 0.9)

const GOO_LIFE := 1.6
const GOO_STEP := 7.0     # 每走这么远落一块黏液
const CRACK_LIFE := 2.4
const THRUST_LEN := 72.0
const THRUST_CORE := Color(1.0, 1.0, 1.0, 1.0)
const THRUST_EDGE := Color(0.62, 0.9, 1.0, 0.95)
const THRUST_DARK := Color(0.12, 0.32, 0.52, 0.95)   # 外圈深一档冰蓝：浅色雪地上的轮廓（12-06 协调人：白 + 浅青贴在雪地上看不见）
const THRUST_LIFE := 0.24


func _init(game) -> void:
	g = game


func style(e: Dictionary) -> String:
	if Bal.vi("enemy/adv_fx", 1) <= 0:
		return ""
	return str(D.ENEMIES.get(e.type, {}).get("adv_fx", ""))


func _vis(p: Vector2) -> bool:
	return g.ppos.distance_squared_to(p) < 1000000.0 and g.fx.size() < 380


## 贴地贴花（world._draw_ground_sprites 画 kind "decal"：单位之下、按美术像素对齐、不转不缩；最后 fade 比例的寿命里淡出）
func _decal(name: String, frames: int, frame: int, pos: Vector2, life: float, fade := 0.6, col := Color.WHITE) -> void:
	g.fx.append({"kind": "decal", "name": name, "frames": frames, "frame": frame, "pos": pos.round(), "col": col, "life": life, "max": life, "fade": fade, "enemy": true})


## 冲刺蓄力中（每帧；e.dash_w > 0）：身下一圈青色水纹往里收，蓄满时亮一下（出手前看得见；原 B 方向的预警，12-06 搬过来）
func dash_wind(e: Dictionary, dt: float) -> void:
	if style(e) == "mhshep":
		# 亢角兽蓄力冲撞：前蹄刨雪（一下一下往后扬）
		if _vis(e.pos) and _every(e, 0.14):
			_hoof_snow(e, 3)
		return
	if style(e) != "slider" or not _vis(e.pos):
		return
	var w0: float = maxf(0.05, float(e.get("dash_w0", 0.5)))
	var k: float = clampf(1.0 - float(e.dash_w) / w0, 0.0, 1.0)
	e["afx_t"] = float(e.get("afx_t", 0.0)) - dt
	if e.afx_t > 0.0:
		return
	e.afx_t = 0.05
	if int(e.get("afx_n", 0)) % 3 == 0:
		g.fx.append({"kind": "ring", "pos": e.pos + Vector2(0, e.r * 0.6), "r": 34.0 - 16.0 * k, "life": 0.22, "max": 0.22, "col": WARN_RING, "enemy": true})
	e["afx_n"] = int(e.get("afx_n", 0)) + 1
	if float(e.dash_w) < 0.08 and not e.get("afx_flash", false):
		e["afx_flash"] = true
		g.vfx.glow(e.pos, 30.0, Color(0.5, 0.9, 1.4, 0.7), 0.18, 0.4)
	# 起冲时的路径相位（每段冲刺换一个弯法）
	e["goo_ph"] = g.vrng.randf() * TAU
	e["goo_s"] = 0.0
	e["goo_last"] = e.pos


## 冲刺中（每帧；e.dash_t > 0）：身后沿一条弯曲路线一块块落暗色黏液（大小交替 = 宽窄不齐），各自 1.6 秒淡掉
func dash_run(e: Dictionary, dt: float) -> void:
	if style(e) == "mhshep":
		# 亢角兽冲撞中：蹄下一路扬起雪尘（贴地、慢散），夹几粒白雪块
		if _vis(e.pos) and _every(e, 0.04):
			var back: Vector2 = -(e.get("dash_dir", Vector2.RIGHT) as Vector2)
			var foot: Vector2 = e.pos + Vector2(0, e.r * 0.8)
			g.vfx.motes(foot, back + Vector2.UP * 0.5, ICE_WHITE, 4, 100.0, 0.9, 60.0, 2.0, 4.0, 1.0, 5.0)
			g.vfx.motes(foot + Vector2(0, 3), back + Vector2.UP * 0.3, SNOW_SHADE, 3, 80.0, 0.9, 60.0, 2.0, 4.0, 1.0, 5.0)
		return
	if style(e) != "slider":
		return
	e["afx_flash"] = false
	if not _vis(e.pos):
		return
	var last: Vector2 = e.get("goo_last", e.pos)
	var moved: float = last.distance_to(e.pos)
	if moved < GOO_STEP:
		return
	var dd: Vector2 = (e.pos - last) / moved
	var side := Vector2(-dd.y, dd.x)
	var foot := Vector2(0, e.r * 0.7)
	var ph: float = float(e.get("goo_ph", 0.0))
	var s: float = float(e.get("goo_s", 0.0))
	var n: int = mini(int(moved / GOO_STEP), 6)
	for i in n:
		s += GOO_STEP
		var p: Vector2 = last.lerp(e.pos, float(i + 1) / float(n)) + foot
		# 横向摆：两个不同周期的正弦叠起来，痕迹不走直线
		p += side * (5.0 * sin(s * 0.045 + ph) + 2.5 * sin(s * 0.11 + ph * 1.7))
		# 宽窄：慢变的「稠度」选大中小块，偶尔断一下
		var thick: float = 0.5 + 0.5 * sin(s * 0.07 + ph * 0.6) + g.vrng.randf_range(-0.25, 0.25)
		if thick < 0.08:
			continue
		var fr: int = clampi(int(thick * 3.0), 0, 2) * 2 + g.vrng.randi_range(0, 1)
		_decal("fx_goo_blob", 6, fr, p, GOO_LIFE * g.vrng.randf_range(0.8, 1.0), 0.75)
		if g.vrng.randf() < 0.18:
			_decal("fx_goo_blob", 6, g.vrng.randi_range(0, 1), p + side * g.vrng.randf_range(-12.0, 12.0) * (1.0 if g.vrng.randf() < 0.5 else -1.0), GOO_LIFE * 0.7, 0.75)
	e["goo_s"] = s
	e["goo_last"] = e.pos


## 二段冲刺转向（进阶滑动者第一段扑空、原地转身那一刻）：刹停处甩出一滩黏液 + 几滴飞溅
func dash_turn(e: Dictionary) -> void:
	if style(e) != "slider" or not _vis(e.pos):
		return
	var old: Vector2 = e.get("dash_dir", Vector2.RIGHT)
	var foot: Vector2 = e.pos + Vector2(0, e.r * 0.7)
	_decal("fx_goo_blob", 6, 5, foot + old * 4.0, GOO_LIFE * 1.2, 0.7)
	_decal("fx_goo_blob", 6, 3, foot + old * 14.0 + Vector2(-old.y, old.x) * 6.0, GOO_LIFE, 0.7)
	g.vfx.motes(e.pos, old, GOO_DARK, 8, 200.0, 0.4, 420.0, 1.6, 4.0, 0.8)
	g.vfx.motes(e.pos, old, GOO_MID, 5, 150.0, 0.35, 420.0, 1.6, 2.0, 1.0)
	e["goo_last"] = e.pos


## 近战接触命中队长（enemies.gd 接触伤害处调；frozen = 出手前队长是否已冻结）。凿冰人不走接触（no_contact），命中见 chop()
func contact(e: Dictionary, frozen: bool) -> void:
	if style(e) == "mhshep" and e.get("dash_t", 0.0) > 0.0:
		# 亢角兽撞上：撞击点雪块迸开（白 / 浅青大块往上飞、落回）+ 一团雪粉
		var hp: Vector2 = g.ppos + Vector2(0, -8)
		var dd: Vector2 = e.get("dash_dir", Vector2.RIGHT)
		g.vfx.motes(hp, dd + Vector2.UP, ICE_WHITE, 9, 220.0, 0.5, 600.0, 1.0, 4.0, 1.2)
		g.vfx.motes(hp, dd + Vector2.UP, ICE_CYAN, 5, 180.0, 0.5, 600.0, 1.0, 2.0, 1.3)
		g.vfx.motes(hp, dd + Vector2.UP, SNOW_SHADE, 6, 170.0, 0.5, 600.0, 1.0, 4.0, 1.3)
		g.vfx.motes(hp, Vector2.ZERO, SNOW, 6, 60.0, 0.8, -20.0, 2.5, 2.0, 3.0, 6.0)
		return
	if style(e) == "slider" and e.get("dash_t", 0.0) > 0.0:
		var p: Vector2 = g.ppos
		g.vfx.motes(p, e.dash_dir, GOO_DARK, 10, 220.0, 0.45, 460.0, 1.5, 4.0, 0.9)
		g.vfx.motes(p, e.dash_dir, GOO_MID, 6, 160.0, 0.4, 460.0, 1.5, 2.0, 1.1)
		_decal("fx_goo_blob", 6, 4, p + Vector2(0, 16), GOO_LIFE, 0.7)


## 进阶凿冰人举镐蓄力中（world 不管；enemy_ai._chop 每帧经 enemies.gd near() 调）：镐尖凝霜，砸下前看得见
func near(e: Dictionary, dist: float, dt: float) -> void:
	if style(e) != "icebrk" or not _vis(e.pos):
		return
	var ct: float = float(e.get("chop_t", -1.0))
	if ct < 0.0 or ct > float(D.ENEMIES[e.type].chop.get("wind", 0.4)):
		return
	e["afx_t"] = float(e.get("afx_t", 0.0)) - dt
	if e.afx_t > 0.0:
		return
	e.afx_t = 0.05
	# 镐举过头：尖端在身后上方（帧 2 的镐尖约在脚底上方 1.9 个身高、身后半个身宽）
	var f: float = float(e.get("fx", 1.0))
	var tip: Vector2 = e.pos + Vector2(-f * 10.0, -e.r * 6.2)
	g.vfx.motes(tip, Vector2.UP, FROST, 2, 26.0, 0.4, -10.0, 2.0, 2.0, 1.2, 5.0)


## 进阶凿冰人镐落地（enemy_ai._chop_hit；at = 镐尖落点，hit = 打中队长，frozen = 打中时队长正冻结）
## 冰面裂纹贴花（2.4 秒，后 60% 淡出）+ 白 / 浅青冰屑往上迸开 + 少量雪粉；砸冻结的队长换大一档裂冰、冰屑加倍
func chop(e: Dictionary, at: Vector2, hit: bool, frozen: bool) -> void:
	if style(e) != "icebrk":
		return
	g.eai.adv_log("chop_fx" + ("_frozen" if frozen else ""), e)
	if not _vis(at):
		return
	var to: Vector2 = e.get("chop_dir", Vector2.RIGHT)
	var gp: Vector2 = at + Vector2(0, e.r * 0.6)
	# 12-06 用户「加刀光更明显」：前刺那一下一道沿出手方向的直线刺光（细长尖锥、白主体浅青边，从镐尖往前拉 THRUST_LEN，0.14 秒由亮转淡）；
	# 命中时镐尖一个亮点（扑出残光看不见，12-06 删掉）。它是刺不是砍，不做弧形斩光
	var tp: Vector2 = at + Vector2(0, -3.0)
	g.fx.append({"kind": "thrust", "pos": tp - to * 22.0, "dir": to, "len": THRUST_LEN + 16.0, "w": 8.0, "wmin": 2.0, "full": 0.067, "core": THRUST_CORE, "edge": THRUST_EDGE, "dark": THRUST_DARK, "life": THRUST_LIFE, "max": THRUST_LIFE, "enemy": true})
	if hit:
		g.vfx.glow(tp, 26.0, Color(1.6, 1.8, 2.0, 0.95), 0.16, 0.5)
		g.fx.append({"kind": "glint", "pos": tp, "life": 0.18, "max": 0.18, "enemy": true, "s": 0.55})
	_decal("fx_icebrk_crack", 2, 1 if frozen else 0, gp, CRACK_LIFE * (1.3 if frozen else 1.0), 0.6)
	var k: int = 2 if frozen else 1
	# 冰屑：往上 / 往前迸开、落回地面（重力大），白多青少，夹几粒深一档的
	g.vfx.motes(gp, Vector2.UP + to * 0.4, ICE_WHITE, 9 * k, 230.0, 0.55, 620.0, 1.0, 2.0, 1.0)
	g.vfx.motes(gp, Vector2.UP - to * 0.2, ICE_CYAN, 6 * k, 200.0, 0.5, 620.0, 1.0, 4.0, 1.1)
	g.vfx.motes(gp, Vector2.UP, ICE_BLUE, 3 * k, 170.0, 0.5, 620.0, 1.0, 2.0, 1.0)
	# 雪粉：贴地往两侧扬起、慢慢散
	g.vfx.motes(gp, Vector2.ZERO, SNOW, 5 + 3 * k, 60.0, 0.9, -20.0, 2.5, 2.0, 3.2, 8.0)
	if hit:
		g.vfx.motes(g.ppos, -to, ICE_WHITE, 4 * k, 150.0, 0.35, 400.0, 1.4, 2.0, 0.9)


# ---------------------------------------------------------------------------------------------
# 12-06 第二批（协调人按 §12.32 表铺开另外 8 种；规格卡 docs/spec/fx.md §0「近战武器出手带刀光」）：
# 刀光只给拿武器 / 爪的近战——收割者镰刀弧光、引痕者肢刺短刺光；奠基者踏地、巢涌者触须爆发、喷吐者 / 飘航者（远程）、
# 狂奔者（自爆）、亢角兽（冲撞）都不加刀光，只做前摇和命中反馈。全部硬边像素 / 颗粒，不画半透明圆盘和细环。
# ---------------------------------------------------------------------------------------------

# 收割者镰刀弧光：白芯、浅青边、外圈深一档海蓝描边（深海地面偏暗，外圈深色压住边界）
const REAP_CORE := Color(0.95, 1.0, 1.0, 1.0)
const REAP_EDGE := Color(0.5, 0.84, 1.0, 0.95)
const REAP_DARK := Color(0.07, 0.2, 0.36, 0.95)
const REAP_GHOST := Color(0.3, 0.62, 0.95, 0.6)      # 镰影残像（只有边和描边，没有白芯）
const GROOVE := Color(0.05, 0.07, 0.09, 0.8)         # 劈空地槽：比地面暗一档
const GROOVE_LIP := Color(0.32, 0.4, 0.44, 0.55)     # 槽沿翻起的浅色一线
# 退行三种：攻击甩出冷蓝碎屑；残骸波纹冷蓝
const COLD := Color(0.48, 0.78, 1.0, 1.0)
const COLD_PALE := Color(0.78, 0.93, 1.0, 1.0)
const COLD_DARK := Color(0.14, 0.27, 0.46, 0.95)
# 喷吐者酸液 / 增生碎屑
const ACID := Color(0.62, 1.05, 0.42, 1.0)
const ACID_DARK := Color(0.22, 0.4, 0.17, 0.95)
const GROWTH := Color(0.78, 0.62, 0.5, 1.0)          # 增生组织碎块（肉色偏灰）
# 飘航者神经光（同神经弹本色）
const NERVE := Color(1.35, 1.2, 0.5, 1.0)
const NERVE_DARK := Color(0.45, 0.36, 0.12, 0.95)
# 狂奔者外壳
const SHELL := Color(0.72, 0.36, 0.5, 1.0)
const SHELL_DARK := Color(0.26, 0.1, 0.2, 0.95)
# 亢角兽：呼气白雾、雪块
const BREATH := Color(0.95, 0.98, 1.0, 0.95)
const SNOW_SHADE := Color(0.42, 0.48, 0.57, 1.0)   # 深一档冷灰：雪地上托住白雪 / 白雾，1 倍下才读得出（协调人 12-06 退回）

const WIND_T := 0.35   # 远程杂兵开火前摇（enemies.gd shot_wind_until），喷吐者鼓囊 / 飘航者聚光按它算进度


## 每帧（enemies.gd，带 adv_fx 的敌人）：前摇 / 狂暴中的持续画面
func tick(e: Dictionary, dist: float, dt: float) -> void:
	var st: String = style(e)
	if st == "":
		return
	if st == "icebrk":
		if dist < 90.0:
			near(e, dist, dt)
		return
	if not _vis(e.pos):
		return
	match st:
		"spitter", "floater":
			if e.get("shot_ready", false):
				var u: float = clampf(1.0 - (float(e.get("shot_wind_until", 0.0)) - g.t) / WIND_T, 0.0, 1.0)
				if st == "spitter":
					_spit_wind(e, u)
				else:
					_float_wind(e, u, dt)
			else:
				e["afx_stage"] = 0
		"runner":
			if e.get("enraged", false) and _every(e, 0.06):
				var back: Vector2 = (e.pos - g.ppos).normalized()
				g.vfx.motes(e.pos + Vector2(0, e.r * 0.5), back + Vector2.UP * 0.3, SHELL, 2, 90.0, 0.4, 380.0, 1.6, 2.0, 0.7)
				if g.vrng.randf() < 0.5:
					g.vfx.motes(e.pos + Vector2(0, e.r * 0.5), back, SHELL_DARK, 1, 70.0, 0.45, 380.0, 1.6, 2.0, 0.8)
		"mhshep":
			if e.get("enraged", false) and _every(e, 0.45):
				_breath(e, 3)


func _every(e: Dictionary, iv: float) -> bool:
	if g.t < float(e.get("afx_next", 0.0)):
		return false
	e["afx_next"] = g.t + iv
	return true


## 喷吐者开火前喉囊鼓两下：每鼓一下喉部一圈酸绿颗粒往外鼓开、落回（第二下更大），最后吐出时发射口闪（抛射物出现过渡在 world_ebullet_draw）
func _spit_wind(e: Dictionary, u: float) -> void:
	var stg: int = int(e.get("afx_stage", 0))
	var f: float = 1.0 if float(e.get("fx", 1.0)) >= 0.0 else -1.0
	var throat: Vector2 = e.pos + Vector2(f * e.r * 0.55, -e.r * 0.5)
	if stg == 0 and u >= 0.05:
		e["afx_stage"] = 1
		g.vfx.motes(throat, Vector2.UP, ACID, 5, 70.0, 0.25, 260.0, 2.5, 2.0, 1.4)
		g.vfx.motes(throat, Vector2.UP, ACID_DARK, 2, 50.0, 0.25, 260.0, 2.5, 2.0, 1.4)
	elif stg == 1 and u >= 0.55:
		e["afx_stage"] = 2
		g.vfx.motes(throat, Vector2.UP, ACID, 8, 100.0, 0.3, 260.0, 2.5, 2.0, 1.6)
		g.vfx.motes(throat, Vector2.UP, ACID_DARK, 3, 70.0, 0.3, 260.0, 2.5, 4.0, 1.6)


## 飘航者开火前：伞盖下两团神经光点往里聚（硬边小颗粒从四周收拢到两个点），满了各亮一下
func _float_wind(e: Dictionary, u: float, dt: float) -> void:
	var pts: Array = [e.pos + Vector2(-e.r * 0.5, e.r * 0.15), e.pos + Vector2(e.r * 0.5, e.r * 0.15)]
	if _every(e, 0.045):
		for p in pts:
			var a: float = g.vrng.randf() * TAU
			var rr: float = lerpf(18.0, 8.0, u)
			var sp: Vector2 = p + Vector2.from_angle(a) * rr
			g.vfx.motes(sp, (p - sp).normalized(), NERVE, 1, rr / 0.16, 0.16, 0.0, 0.0, 2.0, 0.05)
	if u >= 0.8 and int(e.get("afx_stage", 0)) == 0:
		e["afx_stage"] = 1
		for p in pts:
			_spark(p, 2, NERVE)


## 飘航者神经弹：画面大一档（vis_k，判定半径不变）；命中多一层溅开（bullet_fx._die 调 bullet_hit）
func floater_shot(e: Dictionary, n: int) -> void:
	if style(e) != "floater":
		return
	for i in range(maxi(0, g.ebullets.size() - n), g.ebullets.size()):
		g.ebullets[i]["vis_k"] = 1.35
		g.ebullets[i]["afx_hit"] = true


func bullet_hit(b: Dictionary, p: Vector2) -> void:
	var v: Vector2 = b.get("vel", Vector2.ZERO)
	var d: Vector2 = -v.normalized() if v.length_squared() > 1.0 else Vector2.UP
	g.vfx.motes(p, d, NERVE, 7, 150.0, 0.32, 200.0, 2.0, 2.0, 1.3)
	g.vfx.motes(p, d, NERVE_DARK, 3, 110.0, 0.35, 200.0, 2.0, 2.0, 1.4)
	_spark(p, 3, NERVE)


## 喷吐者酸团飞行中拖酸液滴（enemies.gd 每帧调一次；只认进阶型的抛射）
func lob_trail() -> void:
	if Bal.vi("enemy/adv_fx", 1) <= 0:
		return
	for l in g.lobs:
		var st: String = str(D.ENEMIES.get(str(l.get("src_type", "")), {}).get("adv_fx", ""))
		if st != "spitter" or g.t < float(l.get("afx_next", 0.0)):
			continue
		l["afx_next"] = g.t + 0.04
		var k: float = float(l.t) / maxf(0.01, float(l.dur))
		var gp: Vector2 = (l.from as Vector2).lerp(l.to, k)
		var rp: Vector2 = gp + Vector2(0, -sin(k * PI) * 120.0 - 8.0)
		if not _vis(rp):
			continue
		g.vfx.motes(rp, Vector2.DOWN, ACID, 1, 30.0, 0.35, 420.0, 0.5, 2.0, 0.6)
		if g.vrng.randf() < 0.35:
			g.vfx.motes(rp, Vector2.DOWN, ACID_DARK, 1, 20.0, 0.4, 420.0, 0.5, 2.0, 0.6)


## 喷吐者酸团落地（shot_pool.update_lobs 落地那一刻）：原落点溅开之外多一层增生碎块往上迸、落回
func lob_land(l: Dictionary) -> void:
	if Bal.vi("enemy/adv_fx", 1) <= 0 or str(D.ENEMIES.get(str(l.get("src_type", "")), {}).get("adv_fx", "")) != "spitter":
		return
	var p: Vector2 = l.to
	if not _vis(p):
		return
	g.vfx.motes(p, Vector2.UP, GROWTH, 6, 190.0, 0.5, 600.0, 1.0, 4.0, 1.0)
	g.vfx.motes(p, Vector2.UP, ACID, 6, 160.0, 0.45, 600.0, 1.0, 2.0, 1.2)
	g.vfx.motes(p, Vector2.UP, ACID_DARK, 3, 130.0, 0.5, 600.0, 1.0, 2.0, 1.2)


## 受伤狂暴（enemy_ai._rage_one；亢角兽被连带的同伴也走这里）
func rage(e: Dictionary) -> void:
	var st: String = style(e)
	if st == "" or not _vis(e.pos):
		return
	if st == "runner":
		# 外壳迸开成碎片：向四周 + 往上，落回地面
		g.vfx.motes(e.pos, Vector2.UP, SHELL, 9, 210.0, 0.5, 560.0, 1.0, 2.0, 1.6)
		g.vfx.motes(e.pos, Vector2.UP, SHELL_DARK, 5, 170.0, 0.55, 560.0, 1.0, 4.0, 1.6)
	elif st == "mhshep":
		_breath(e, 6)
		_hoof_snow(e, 7)


func _breath(e: Dictionary, n: int) -> void:
	# 呼气白雾：口鼻前一团大颗粒白雾往前上方喷出、慢慢散，夹冷灰颗粒做阴影
	var f: float = 1.0 if float(e.get("fx", 1.0)) >= 0.0 else -1.0
	var mouth: Vector2 = e.pos + Vector2(f * e.r * 1.0, -e.r * 0.3)
	g.vfx.motes(mouth, Vector2(f, -0.4), BREATH, n * 3, 80.0, 0.8, -40.0, 2.2, 4.0, 0.5, 4.0)
	g.vfx.motes(mouth + Vector2(0, 3), Vector2(f, -0.2), SNOW_SHADE, n * 2, 70.0, 0.75, -30.0, 2.2, 4.0, 0.5, 4.0)


func _hoof_snow(e: Dictionary, n: int) -> void:
	# 蹄下扬雪：白雪块（4 像素）+ 冷灰阴影块往后上方甩起、落回
	var f: float = 1.0 if float(e.get("fx", 1.0)) >= 0.0 else -1.0
	var foot: Vector2 = e.pos + Vector2(-f * e.r * 0.4, e.r * 0.8)
	g.vfx.motes(foot, Vector2(-f, -1.0), ICE_WHITE, n * 3, 160.0, 0.6, 480.0, 1.4, 4.0, 0.8)
	g.vfx.motes(foot, Vector2(-f, -0.8), SNOW_SHADE, n * 2, 140.0, 0.6, 480.0, 1.4, 4.0, 0.8)
	g.vfx.motes(foot, Vector2(-f, -1.0), SNOW, n, 90.0, 0.7, 200.0, 2.0, 2.0, 1.0)


## 狂奔者自爆（enemy_ai._blast 结算）：原洋红爆炸之外多一圈壳片往外飞、落回
func blast(e: Dictionary, r: float) -> void:
	if style(e) != "runner" or not _vis(e.pos):
		return
	for i in 10:
		var d := Vector2.from_angle(TAU * float(i) / 10.0 + g.vrng.randf_range(-0.2, 0.2))
		g.vfx.motes(e.pos + d * r * 0.3, d + Vector2.UP * 0.4, SHELL if i % 3 != 0 else SHELL_DARK, 1, g.vrng.randf_range(260.0, 340.0), 0.5, 520.0, 1.2, 4.0 if i % 2 == 0 else 2.0, 0.2)


## 收割者劈空后突进（enemy_ai._reap_lunge 每帧）：身后留镰影残像（无白芯的弧形，0.18 秒淡掉）
func lunge(e: Dictionary) -> void:
	if style(e) != "reaper" or not _vis(e.pos) or not _every(e, 0.05):
		return
	var d: Vector2 = e.get("lunge_dir", Vector2.RIGHT)
	g.fx.append({"kind": "arcslash", "pos": e.pos + Vector2(0, -e.r * 0.5), "ang": d.angle(), "half": 0.75, "r": 34.0, "w": 6.0, "seed": g.vrng.randf() * 10.0,
		"sgn": 1.0 if int(e.get("afx_sw", 0)) % 2 == 0 else -1.0, "core": REAP_GHOST, "edge": REAP_GHOST, "dark": Color(REAP_DARK.r, REAP_DARK.g, REAP_DARK.b, 0.5),
		"full": 0.0, "sweep": 0.0, "life": 0.18, "max": 0.18, "enemy": true})


## 预警结算（telegraph.warn_resolve，非 Boss 进阶型）：收割者弧光 / 劈空地槽，引痕者短刺光，退行三种冷蓝碎屑
func strike(e: Dictionary, w: Dictionary, n0 := -1) -> void:
	var st: String = style(e)
	if st == "" or not _vis(e.pos):
		return
	var dv := Vector2.from_angle(float(w.get("ang", 0.0)))
	match st:
		"reaper":
			if w.act != "bite":
				return
			# 通用宽弧刀光 bslash（半透明粗弧）换成这道硬边弧光：只删这次结算刚加的那一条
			if n0 >= 0:
				for i in range(g.fx.size() - 1, n0 - 1, -1):
					if str(g.fx[i].get("kind", "")) == "bslash":
						g.fx.remove_at(i)
			var sw: int = int(e.get("afx_sw", 0)) + 1
			e["afx_sw"] = sw
			var sgn: float = 1.0 if sw % 2 == 0 else -1.0
			var ctr: Vector2 = e.pos + Vector2(0, -e.r * 0.5)
			var rr: float = float(w.r) * 0.82
			g.fx.append({"kind": "arcslash", "pos": ctr, "ang": w.ang, "half": float(w.half) * 0.95, "r": rr, "w": 11.0, "seed": g.vrng.randf() * 10.0, "sgn": sgn,
				"core": REAP_CORE, "edge": REAP_EDGE, "dark": REAP_DARK, "full": 0.067, "sweep": 0.06, "life": 0.22, "max": 0.22, "enemy": true})
			var lp: Vector2 = g.ppos - e.pos
			var hit: bool = lp.length() < float(w.r) and absf(angle_difference(float(w.ang), lp.angle())) < float(w.half) and g.invuln <= 0.0
			if hit:
				_spark(g.ppos + Vector2(0, -14), 3, REAP_EDGE)
				g.vfx.motes(g.ppos + Vector2(0, -14), dv, REAP_EDGE, 5, 160.0, 0.3, 300.0, 1.6, 2.0, 0.9)
			else:
				# 劈空：镰尖扫过的地上留一道浅槽（贴地、外暗内浅，1.6 秒淡掉）+ 几粒翻起的土屑
				var foot: Vector2 = e.pos + Vector2(0, e.r * 0.7)
				g.fx.append({"kind": "groove", "pos": foot, "ang": w.ang, "half": float(w.half) * 0.7, "r": rr * 0.8, "seed": g.vrng.randf() * 10.0, "life": 1.6, "max": 1.6, "fade": 0.6, "enemy": true, "ground": true})
				g.vfx.motes(foot + dv * rr * 0.8, Vector2.UP, GROOVE_LIP, 4, 90.0, 0.35, 500.0, 1.4, 2.0, 1.0)
		"tracer":
			if w.act != "stab":
				return
			# 肢刺短刺光：从肢尖往前一道细尖锥（冷蓝），刺出方向一串冷蓝碎屑
			var tip: Vector2 = e.pos + Vector2(0, -e.r * 0.4) + dv * e.r * 0.8
			g.fx.append({"kind": "thrust", "pos": tip, "dir": dv, "len": 46.0, "w": 6.0, "wmin": 1.5, "full": 0.067, "core": REAP_CORE, "edge": COLD, "dark": COLD_DARK, "life": 0.2, "max": 0.2, "enemy": true})
			g.vfx.motes(tip, dv, COLD, 6, 220.0, 0.35, 200.0, 2.0, 2.0, 0.5)
			g.vfx.motes(tip, dv, COLD_DARK, 3, 160.0, 0.4, 200.0, 2.0, 2.0, 0.6)
		"founder":
			if w.act != "slam":
				return
			_cold_debris(w.pos, float(w.r) * 0.55, 14)
		"nest":
			if w.act != "burst":
				return
			_cold_debris(w.pos, float(w.r) * 0.45, 10)


## 冷蓝碎屑：落点一圈往外 / 往上迸开、落回（浅 / 本色 / 深一档三种，深色给浅地面上的轮廓）
func _cold_debris(p: Vector2, rad: float, n: int) -> void:
	for i in n:
		var d := Vector2.from_angle(TAU * float(i) / float(n) + g.vrng.randf_range(-0.25, 0.25))
		var c: Color = COLD if i % 3 == 0 else (COLD_PALE if i % 3 == 1 else COLD_DARK)
		g.vfx.motes(p + d * rad * g.vrng.randf_range(0.3, 1.0), d + Vector2.UP * 0.8, c, 1, g.vrng.randf_range(150.0, 230.0), 0.5, 560.0, 1.0, 4.0 if i % 4 == 0 else 2.0, 0.3)


## 退行型残骸：放波纹前 0.45 秒冷蓝颗粒从四周收进残骸（蓄能），放出时沿地面推出一圈断续波纹（ground 层），代替原来的细环
func remains_charge(m: Dictionary) -> void:
	if Bal.vi("enemy/adv_fx", 1) <= 0 or g.ppos.distance_squared_to(m.pos) > 640000.0:
		return
	var left: float = float(m.next) - g.t
	if left > 0.45 or left < 0.0 or g.t < float(m.get("afx_next", 0.0)):
		return
	m["afx_next"] = g.t + 0.05
	for i in 2:
		var a: float = g.vrng.randf() * TAU
		var sp: Vector2 = m.pos + Vector2(cos(a) * 30.0, sin(a) * 15.0)
		g.vfx.motes(sp, (m.pos - sp).normalized(), COLD_PALE if i == 0 else COLD, 1, 30.0 / 0.2, 0.2, 0.0, 0.0, 2.0, 0.05)
	if left < 0.1 and not m.get("afx_glint", false):
		m["afx_glint"] = true
		_spark(m.pos + Vector2(0, -6), 3, COLD)


func remains_pulse(m: Dictionary) -> bool:
	if Bal.vi("enemy/adv_fx", 1) <= 0:
		return false
	m["afx_glint"] = false
	if g.ppos.distance_squared_to(m.pos) < 640000.0:
		# 不画环：残骸下一小片冷蓝地裂（共用 ground_crack，贴地、硬边）+ 一圈碎屑贴着地面往外推到波纹半径（y 压扁同地面椭圆）
		g.fx.append({"kind": "gcrack", "pos": m.pos, "r": 40.0, "life": 0.9, "max": 0.9, "col": Color(0.35, 0.62, 0.95), "enemy": true, "ground": true, "opts": {"n": 7}})
		var rr: float = float(m.r)
		for i in 16:
			var a: float = TAU * float(i) / 16.0 + g.vrng.randf_range(-0.15, 0.15)
			var d := Vector2(cos(a), sin(a) * 0.5)
			var c: Color = COLD if i % 3 == 0 else (COLD_PALE if i % 3 == 1 else COLD_DARK)
			g.vfx.motes(m.pos + d * 10.0, d, c, 1, rr / 0.5 * g.vrng.randf_range(0.85, 1.05), 0.5, 0.0, 0.0, 4.0 if i % 4 == 0 else 2.0, 0.02)
	return true


# ---------------- 画法（world_fx_draw 画 arcslash；world._draw_ground_sprites 画 groove；pxspark 硬边十字闪）----------------

## 弧形刀光（按美术像素格）：沿 ang ± half 从一端扫到另一端（sweep 秒扫完），厚度中段最厚、刀尖端比起手端厚，
## 外缘与厚度按 seed 加不规整起伏；最外一圈 dark 描边、内一圈 edge、中间 core；前 full 秒满亮过曝一档，之后整条淡出
static func draw_arc(g, f: Dictionary) -> void:
	var px: float = g.PX
	var el: float = f.max - f.life
	var full: float = float(f.get("full", 0.067))
	var sweep_t: float = float(f.get("sweep", 0.06))
	var ta: float = 1.0 if el < full else clampf(f.life / maxf(0.001, f.max - full), 0.0, 1.0)
	var hot: float = 1.25 if el < full else 1.0
	var rev: float = 1.0 if sweep_t <= 0.0 else clampf(el / sweep_t, 0.0, 1.0)
	var R: float = float(f.r)
	var half: float = float(f.half)
	var sgn: float = float(f.get("sgn", 1.0))
	var W: float = float(f.w)
	var sd: float = float(f.get("seed", 0.0))
	var steps: int = maxi(3, int(R * half * 2.0 / px) + 1)
	var cells := {}
	for i in steps:
		var t: float = float(i) / float(steps - 1)
		if t > rev:
			break
		var a: float = float(f.ang) - sgn * half + sgn * 2.0 * half * t
		var prof: float = pow(maxf(0.0, sin(PI * t)), 0.6) * lerpf(0.55, 1.0, t)
		var jag: float = 1.0 + 0.3 * sin(t * 17.0 + sd) + 0.15 * sin(t * 41.0 + sd * 2.3)
		var th: float = maxf(px, W * prof * jag)
		var dirv := Vector2.from_angle(a)
		var rr: float = R + round(sin(t * 9.0 + sd * 1.7)) * px
		var n: int = int(th / px)
		for v in range(-1, n + 2):
			var q: Vector2 = (f.pos as Vector2) + dirv * (rr - float(v) * px)
			var key := Vector2i(floori(q.x / px), floori(q.y / px))
			var layer: int = 0 if v == -1 else (1 if (v == 0 or v >= n) else 2)
			if int(cells.get(key, -1)) < layer:
				cells[key] = layer
	var cs: Array = [f.dark, f.edge, f.core]
	for key in cells:
		var ly: int = cells[key]
		var c: Color = cs[ly]
		var hk: float = 1.0 if ly == 0 else hot
		g.wcv.draw_rect(Rect2(Vector2(key) * px, Vector2(px, px)), Color(c.r * hk, c.g * hk, c.b * hk, c.a * ta))


static func draw_ground(g, f: Dictionary) -> void:
	if f.life <= 0.0:
		return
	var px: float = g.PX
	var sd: float = float(f.get("seed", 0.0))
	if f.kind == "groove":
		# 劈空地槽：贴地压扁的弧（y × 0.5），2 格宽的暗槽 + 内侧一格浅色槽沿；中段宽、两端收尖；最后 fade 比例寿命淡出
		var a: float = clampf(f.life / (f.max * float(f.get("fade", 0.6))), 0.0, 1.0)
		var R: float = float(f.r)
		var half: float = float(f.half)
		var steps: int = maxi(3, int(R * half * 2.0 / px) + 1)
		var cells := {}
		for i in steps:
			var t: float = float(i) / float(steps - 1)
			var ang: float = float(f.ang) - half + 2.0 * half * t
			var wd: int = 2 if sin(PI * t) > 0.35 else 1
			var rr: float = R + round(sin(t * 7.0 + sd) * 0.8) * px
			for v in range(0, wd + 1):
				var o := Vector2.from_angle(ang) * (rr - float(v) * px)
				var q: Vector2 = (f.pos as Vector2) + Vector2(o.x, o.y * 0.5)
				var key := Vector2i(floori(q.x / px), floori(q.y / px))
				var ly: int = 1 if v == wd else 0
				if int(cells.get(key, 9)) > ly:
					cells[key] = ly
		for key in cells:
			var c: Color = GROOVE if int(cells[key]) == 0 else GROOVE_LIP
			g.wcv.draw_rect(Rect2(Vector2(key) * px, Vector2(px, px)), Color(c.r, c.g, c.b, c.a * a))


## 硬边十字闪（代替 glint：glint 中间是一块白圆盘、两臂是细线）：按美术像素格画 + 字，白芯、本色一圈、外一圈深色描边；前 2 帧满长，之后收短淡出
func _spark(p: Vector2, arm: int, col: Color) -> void:
	g.fx.append({"kind": "pxspark", "pos": p, "arm": arm, "col": col, "life": 0.14, "max": 0.14, "enemy": true})


static func draw_spark(g, f: Dictionary) -> void:
	var px: float = g.PX
	var el: float = f.max - f.life
	var k: float = 1.0 if el < 0.067 else clampf(f.life / (f.max - 0.067), 0.0, 1.0)
	var arm: int = maxi(1, int(round(float(f.arm) * k)))
	var c0 := Vector2i(floori(f.pos.x / px), floori(f.pos.y / px))
	var cells := {}
	for i in range(-arm - 1, arm + 2):
		for v in [Vector2i(i, 0), Vector2i(0, i)]:
			var ai: int = absi(i)
			var ly: int = 0 if ai == arm + 1 else (2 if ai <= arm - 1 or arm == 1 and ai == 0 else 1)
			if int(cells.get(c0 + v, -1)) < ly:
				cells[c0 + v] = ly
	for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if not cells.has(c0 + d):
			cells[c0 + d] = 0
	var c: Color = f.col
	var a: float = 1.0 if el < 0.067 else k
	var cs: Array = [Color(0.06, 0.1, 0.16, 0.9), Color(c.r, c.g, c.b, 1.0), Color(2.0, 2.0, 2.0, 1.0)]
	for key in cells:
		var cc: Color = cs[int(cells[key])]
		g.wcv.draw_rect(Rect2(Vector2(key) * px, Vector2(px, px)), Color(cc.r, cc.g, cc.b, cc.a * a))

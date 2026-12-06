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
	# 扑出段身后一道短残光；命中时镐尖一个小亮点。它是刺不是砍，不做弧形斩光
	var tp: Vector2 = at + Vector2(0, -3.0)
	g.fx.append({"kind": "thrust", "pos": tp - to * 22.0, "dir": to, "len": THRUST_LEN + 16.0, "w": 6.0, "core": THRUST_CORE, "edge": THRUST_EDGE, "grow": 0.25, "life": 0.14, "max": 0.14, "enemy": true})
	g.fx.append({"kind": "thrust", "pos": e.pos + Vector2(0, -e.r * 2.2) - to * 6.0, "dir": -to, "len": 26.0, "w": 3.0, "core": Color(THRUST_EDGE, 0.55), "edge": Color(THRUST_EDGE, 0.3), "grow": 0.2, "life": 0.12, "max": 0.12, "enemy": true})
	if hit:
		g.vfx.glow(tp, 14.0, Color(1.6, 1.8, 2.0, 0.95), 0.1, 0.5)
		g.fx.append({"kind": "glint", "pos": tp, "life": 0.12, "max": 0.12, "enemy": true, "s": 0.3})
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

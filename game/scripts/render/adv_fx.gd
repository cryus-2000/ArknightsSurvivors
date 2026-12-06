extends RefCounted
## 进阶杂兵的出手特效（危机合约「进阶杂兵」，docs/425 §12.32）：让进阶型出手和基础型一眼分得开。
## 只加画面（g.fx 粒子 / 地裂 / 残影），不碰任何玩法随机流（只用 g.vrng），判定、伤害、时机全部照旧。
## enemies.json 的 adv_fx 键选配方（"slider" / "icebrk" …）；balance enemy/adv_fx 选方向：0 = 不加（同基础型）、1 = A、2 = B（样张阶段两版并存，定稿后删掉没选中的）。
## 敌弹颜色不变（docs/425 §12.32：差异只放在形状、档位、前摇、命中反馈、拖尾 / 碎屑）。

const D = preload("res://scripts/data.gd")
const Bal = preload("res://scripts/core/balance.gd")
const A = preload("res://scripts/art.gd")

var g

# 配色：滑动者沿用基础型 ecol 的蓝绿（富营养 = 粘液更稠、更暗的增生块）；凿冰人用萨米寒色（色相 194°，同萨米杂兵弹）
const SL_MUCUS := Color(0.42, 0.78, 0.95, 0.9)
const SL_CLOT := Color(0.16, 0.34, 0.46, 0.95)
const SL_GHOST := Color(0.4, 0.78, 0.95, 0.5)
# 萨米地面是亮雪：冰屑 / 裂缝取深一档的冰蓝（同色相 194°），不然在雪上看不见
const ICE_HI := Color(0.4, 0.82, 1.1, 1.0)
const ICE_MID := Color(0.18, 0.52, 0.75, 0.95)
const ICE_CRACK := Color(0.1, 0.32, 0.5)


func _init(game) -> void:
	g = game


func style(e: Dictionary) -> String:
	var s: String = str(D.ENEMIES.get(e.type, {}).get("adv_fx", ""))
	if s == "":
		return ""
	return s if Bal.vi("enemy/adv_fx", 1) > 0 else ""


func dir_b() -> bool:
	return Bal.vi("enemy/adv_fx", 1) == 2


func _vis(p: Vector2) -> bool:
	return g.ppos.distance_squared_to(p) < 1000000.0 and g.fx.size() < 380


## 冲刺蓄力中（每帧；e.dash_w > 0）
func dash_wind(e: Dictionary, dt: float) -> void:
	if style(e) != "slider" or not _vis(e.pos):
		return
	var w0: float = maxf(0.05, float(e.get("dash_w0", 0.5)))
	var k: float = clampf(1.0 - float(e.dash_w) / w0, 0.0, 1.0)
	e["afx_t"] = float(e.get("afx_t", 0.0)) - dt
	if e.afx_t > 0.0:
		return
	e.afx_t = 0.05
	var dd: Vector2 = e.dash_dir
	if not dir_b():
		# A「增生粘液」：粘液从周围往身体收拢（越到后段越密），身后甩出几滴
		for i in (2 if k < 0.5 else 4):
			var a: float = g.vrng.randf() * TAU
			var p: Vector2 = e.pos + Vector2.from_angle(a) * g.vrng.randf_range(30.0, 44.0) * Vector2(1.0, 0.7)
			g.fx.append({"kind": "mote", "pos": p, "vel": (e.pos - p) * 3.2, "life": 0.28, "max": 0.28, "col": SL_MUCUS, "grav": 0.0, "drag": 2.0, "sz": 4.0})
		if k > 0.5:
			# 身下鼓出一滩粘液（地面层水痕帧条放大、压暗），越到后段越大
			if g.vfx.fx_sprite("fx_slider_adv_smear", e.pos + Vector2(0, e.r * 0.6), g.PX * (0.8 + 0.6 * k), dd.angle(), false, false, Color(1, 1, 1, 0.85), true):
				g.fx[g.fx.size() - 1]["enemy"] = true
			g.vfx.motes(e.pos - dd * 10.0, -dd, SL_CLOT, 2, 90.0, 0.5, 0.0, 3.0, 5.0, 0.5)
	else:
		# B「残影疾冲」：身下一圈水纹往里收，蓄满时亮一下
		if int(e.get("afx_n", 0)) % 3 == 0:
			g.fx.append({"kind": "ring", "pos": e.pos + Vector2(0, e.r * 0.6), "r": 34.0 - 16.0 * k, "life": 0.22, "max": 0.22, "col": Color(0.5, 0.85, 1.2), "enemy": true})
		e["afx_n"] = int(e.get("afx_n", 0)) + 1
		if float(e.dash_w) < 0.08 and not e.get("afx_flash", false):
			e["afx_flash"] = true
			g.vfx.glow(e.pos, 30.0, Color(0.5, 0.9, 1.4, 0.7), 0.18, 0.4)


## 冲刺中（每帧；e.dash_t > 0）
func dash_run(e: Dictionary, dt: float) -> void:
	if style(e) != "slider" or not _vis(e.pos):
		return
	e["afx_flash"] = false
	e["afx_t"] = float(e.get("afx_t", 0.0)) - dt
	if e.afx_t > 0.0:
		return
	var dd: Vector2 = e.dash_dir
	if not dir_b():
		# A：粘液拖尾更稠——身后连续落下深色增生块（贴地、慢慢淡），两侧甩出亮粘液滴
		e.afx_t = 0.045
		var side := Vector2(-dd.y, dd.x)
		# 粗粘液带：水痕帧条放大 1.7 倍、压成深蓝绿，比基础型的细水痕宽一倍
		if g.vfx.fx_sprite("fx_slider_adv_smear", e.pos + Vector2(0, e.r * 0.5), g.PX * 1.4, dd.angle(), false, false, Color(0.62, 0.72, 0.75, 0.85), true):
			g.fx[g.fx.size() - 1]["enemy"] = true
		for q in 2:
			g.fx.append({"kind": "mote", "pos": e.pos + Vector2(0, e.r * 0.5) + side * g.vrng.randf_range(-10.0, 10.0), "vel": -dd * 20.0, "life": 1.0, "max": 1.0,
				"col": SL_CLOT, "grav": 0.0, "drag": 4.0, "sz": 6.0 if g.vrng.randf() < 0.5 else 4.0})
		var sd: float = 1.0 if g.vrng.randf() < 0.5 else -1.0
		g.fx.append({"kind": "mote", "pos": e.pos, "vel": (side * sd * 0.9 - dd * 0.4) * g.vrng.randf_range(90.0, 150.0), "life": 0.35, "max": 0.35,
			"col": SL_MUCUS, "grav": 260.0, "drag": 1.5, "sz": 2.0})
	else:
		# B：一路留下淡蓝残影（同一帧画面，渐隐 0.22 秒）
		e.afx_t = 0.05
		_ghost(e, 0.22)


## 二段冲刺转向（进阶滑动者第一段扑空、原地转身那一刻）
func dash_turn(e: Dictionary) -> void:
	if style(e) != "slider" or not _vis(e.pos):
		return
	var old: Vector2 = e.get("dash_dir", Vector2.RIGHT)
	if not dir_b():
		# A：刹停甩出一大滩粘液（沿原冲刺方向前冲的飞溅 + 贴地一圈尘）
		g.vfx.motes(e.pos, old, SL_MUCUS, 14, 240.0, 0.45, 240.0, 1.8, 3.0, 0.7)
		g.vfx.motes(e.pos + Vector2(0, e.r * 0.5), old, SL_CLOT, 8, 130.0, 1.0, 0.0, 4.0, 6.0, 0.9)
		g.vfx.ground_dust(e.pos + Vector2(0, e.r * 0.6), 26.0, 8)
	else:
		# B：急转处一个短促的水环 + 残影定格
		g.fx.append({"kind": "ring", "pos": e.pos + Vector2(0, e.r * 0.6), "r": 30.0, "life": 0.25, "max": 0.25, "col": Color(0.55, 0.9, 1.3), "enemy": true})
		_ghost(e, 0.4)


## 近战接触命中队长（enemies.gd 接触伤害处调；frozen = 出手前队长是否已冻结）
func contact(e: Dictionary, frozen: bool) -> void:
	var s := style(e)
	if s == "":
		return
	var p: Vector2 = g.ppos
	if s == "slider" and e.get("dash_t", 0.0) > 0.0:
		if not dir_b():
			g.vfx.motes(p, e.dash_dir, SL_MUCUS, 14, 240.0, 0.45, 300.0, 1.5, 3.0, 0.9)
			g.vfx.motes(p + Vector2(0, 14), Vector2.ZERO, SL_CLOT, 8, 60.0, 1.0, 0.0, 4.0, 6.0, 1.0, 12.0)
		else:
			g.fx.append({"kind": "ring", "pos": p, "r": 26.0, "life": 0.2, "max": 0.2, "col": Color(0.6, 0.95, 1.4), "enemy": true})
			g.vfx.sparks(p, e.dash_dir, Color(0.7, 0.95, 1.4), 8, 260.0)
	elif s == "icebrk":
		g.eai.adv_log("icehit" + ("_frozen" if frozen else ""), e)
		var foot: Vector2 = p + Vector2(0, 16)
		var to: Vector2 = (p - e.pos).normalized() if p != e.pos else Vector2.RIGHT
		if not dir_b():
			# A「凿冰裂地」：凿子砸下处地面裂开一束冰裂（朝出手方向），冰屑往上崩；打冻结的队长时裂成一整圈、碎冰四溅
			var big := frozen
			g.fx.append({"kind": "gcrack", "pos": foot + to * 10.0, "r": 130.0 if big else 84.0, "life": 0.9 if big else 0.6, "max": 0.9 if big else 0.6, "col": ICE_CRACK, "enemy": true, "ground": true,
				"grow_t": 0.1, "hot": 1.0, "ang": to.angle(),
				"opts": {"n": 10, "w0": Vector2(4.0, 6.0)} if big else {"n": 5, "spread": 1.4, "crater": false, "w0": Vector2(3.0, 4.5)}})
			g.vfx.motes(foot, Vector2.UP, ICE_HI, 14 if big else 8, 260.0 if big else 190.0, 0.5, 520.0, 1.2, 3.0, 1.1)
			if big:
				g.vfx.motes(foot, Vector2.ZERO, ICE_MID, 10, 200.0, 0.55, 300.0, 1.5, 3.0, 3.2)
				g.vfx.glow(p, 46.0, Color(0.6, 0.9, 1.4, 0.6), 0.25, 0.5)
		else:
			# B「霜刃寒痕」：凿子划过留一道冰蓝弧光，霜雾往下飘；打冻结的队长时冰壳炸成一圈碎片
			g.vfx.slash_fx(e.pos, to.angle(), 0.9, 52.0, Color(0.25, 0.65, 1.0), "slash", 0.3)
			g.vfx.motes(p, Vector2.DOWN, Color(0.3, 0.62, 0.9, 0.85), 10, 40.0, 0.9, 30.0, 2.0, 3.0, 1.5, 16.0)
			if frozen:
				g.fx.append({"kind": "ring", "pos": p, "r": 40.0, "life": 0.3, "max": 0.3, "col": Color(0.6, 0.95, 1.4), "enemy": true})
				g.vfx.sparks(p, Vector2.ZERO, ICE_MID, 16, 300.0)


## 进阶凿冰人逼近（距离 < 90 时每帧）：凿子上凝霜，越近越密——出手前看得见
func near(e: Dictionary, dist: float, dt: float) -> void:
	if style(e) != "icebrk" or dist > 90.0 or not _vis(e.pos):
		return
	e["afx_t"] = float(e.get("afx_t", 0.0)) - dt
	if e.afx_t > 0.0:
		return
	e.afx_t = 0.12 if dist > 50.0 else 0.07
	var tip: Vector2 = e.pos + Vector2(e.fx * 14.0 if e.has("fx") else 14.0, -e.r * 1.4)
	if not dir_b():
		g.vfx.motes(tip, Vector2.UP, ICE_HI, 2, 30.0, 0.45, -20.0, 2.0, 3.0, 0.6, 6.0)
	else:
		g.vfx.motes(tip, Vector2.DOWN, Color(0.3, 0.62, 0.9, 0.85), 2, 25.0, 0.6, 20.0, 1.5, 3.0, 0.8, 8.0)


## 残影：当前画面帧的淡蓝剪影，画在地面特效层（单位之下）
func _ghost(e: Dictionary, life: float) -> void:
	var name: String = str(e.tex)
	if g.tex.get(name + "_move") != null:
		name += "_move"
	if g.tex.get(name) == null:
		return
	var fr: int = A.enemy_frames(name, 1)
	g.fx.append({"kind": "ghost", "name": name, "frames": fr, "frame": int(g.t * 10.0) % maxi(1, fr), "pos": e.pos + Vector2(0, e.r * 0.8 + 3.0 * g.PX),
		"scale": D.enemy_scale(e, g.t, g.PX), "flip": e.fx < 0.0, "col": SL_GHOST, "life": life, "max": life, "enemy": true})

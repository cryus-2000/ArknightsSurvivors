## docs/415 第 5 步：skalter 的终结技招式（由 ult_moves.gd 拆出，按编队运行时读；公用函数 / 常量在父脚本里，不加前缀直接用）
extends "res://scripts/run/ult_moves.gd"


# ================================================================ 浊心斯卡蒂（§4.3）：海嗣张口聚光 → 粗吐息追着敌群烧、经过处接连爆炸 → 收尾大爆 + 领域
## 10-30 用户「激光扫得太快，没有力量感，像随便扫过去；扫过的地方应该爆炸」返工：
## 蓄力 ult/sk_charge（0.35 秒，海嗣升起张口、口中聚光）→ 吐息 ult/sk_sweep（3.4 秒，整段约 4.3 秒）→ 收尾一次大爆（第二个强调点：短顿帧 + 大一点的震屏）。
## 10-30 第二轮（用户「固定扫一圈 → 改成追着打」「吐息力量感不够」「爆炸像好几个小素材拼接」）：
## 吐息不再匀速扫圈，改为锁定目标追着转：每次挑「当前最密的一团没被烧过的敌人」（按角度分 32 格加权、精英 / Boss × 4，离当前朝向越远越扣分），
## 光束以最大角速度 ult/sk_turn（3.2 弧度 / 秒，加速度 ult/sk_turn_acc 14）转过去跟住它；烧到后再停 ult/sk_dwell（0.2 秒）换下一团，目标倒下立刻换；
## 圈里没剩没烧过的就跟着最密的一团烧（只有画面 + 轨迹爆点）。判定：光束（她本人为起点、长 ult/sk_r、半宽 ult/sk_beam_hw 56）或本帧转过的扇面扫到即算烧到。
## 光束画成一整条连续的吐息（不再用 fx_ult_skalter_beam_front 拼接段）：口部往外张开的辉光锥 + 深红主体带 + 青白芯带 + 白芯线 + 口部根焰 + 命中点冲击闪 + 沿线颗粒 / 灯。
## 轨迹爆点由「每 0.055 秒 3 个小爆点」改为每 ult/sk_trail_dt（0.16 秒）把这段时间新烧到的敌人按 70 合并成团、至多 3 团各炸一个大爆点（碎岩团 + 冲击环 + 灼地 + 碎屑 + 灯），
## 没有新烧到的就在命中点炸一个；判定半径仍 ult/sk_trail_r（85）。
## 伤害（份额合计 1）：激光烧到 ult/sk_laser（0.6）+ 轨迹爆点每人一次 ult/sk_trail（0.15）+ 收尾大爆（剩下的 0.25；深海的回响 0.55 / 0.15 / 0.3，领域 9 秒；潮汐和声份额同缺省、每个爆点留 2 秒共鸣地带，见 _sk_zone）；
## 收尾大爆时圈内还没被光束烧到的（追不过来 / 后进圈的）补上激光那一份（单程份额不变：每人至多 激光 + 轨迹 + 大爆 = 1）。判定以她本人为圆心、半径 ult/sk_r（515），外缘 15% 半径为衰减带。
## 11-12 用户看 PV v7 要求改回 360 度（「改回 360 度，至少这样好看点」）：ult/sk_spin = 1（缺省）以她为圆心从起手朝向匀速转满一圈（时长 = 段表 sweep），
## 光束画法 / 轨迹爆点 / 收尾大爆与领域 / 伤害份额都不变；ult/sk_spin = 0 = 上面的追踪版。
## 领域不再每秒掉血（整段要压在约 4 秒内）：收尾大爆时全队攻击 +20%、队长每秒回复 1.5% 最大生命，持续领域时长（缺省 6 秒，画面同时长）


static func _sk_start(u, o, dir: Vector2) -> Dictionary:
	var rt := _route(o)
	var laps := 1   # 用户 10-30：所有路线都只一程，不来回、不多圈
	var lfrac: float = 0.55 if rt == "resonance" else Bal.v("ult/sk_laser", 0.6)
	var tfrac: float = Bal.v("ult/sk_trail", 0.15)
	var bfrac: float = maxf(0.0, 1.0 - float(laps) * lfrac - tfrac)
	var dd: float = 4.0 if rt == "echo" else (9.0 if rt == "resonance" else Bal.v("ult/sk_dom_t", 6.0))
	# 海嗣（fx_ult_skalter_seaborn_front / _back，同一世界脚底）站在她身后；激光原点 = 海嗣张口处（f6 口在脚底 +8, −99）
	var fs: float = 1.0 if float(u.g.facing) >= 0.0 else -1.0
	var foot := Vector2(-56.0 * fs, -4.0)
	var soff: Vector2 = foot + Vector2(8.0 * fs, -99.0)
	var T: float = u.seg("skalter", "sweep", Bal.v("ult/sk_sweep", 3.4))   # 段表 sweep：吐息追烧时长（docs/216 §7 v2，只裁追烧的重复段，转速 / 节奏不变）
	var ch: float = Bal.v("ult/sk_charge", 0.35)
	var life: float = ch + float(laps) * T + 0.8
	var sf: Dictionary = u.strip("fx_ult_skalter_seaborn_front", o.pos + foot, {"o": Vector2(160, 316), "f": 0, "sx": fs, "life": life})
	var sb: Dictionary = u.strip("fx_ult_skalter_seaborn_back", o.pos + foot, {"o": Vector2(160, 48), "f": 0, "sx": fs, "layer": "back", "life": life})
	var a := {"k": "skalter", "soff": soff, "foot": foot, "sf": sf, "sb": sb, "fx": [sf, sb], "beam": [], "close_t": -1.0,
		"a0": dir.angle(), "cur": dir.angle(), "w": 0.0, "tgt": null, "tgt_hit": -1.0, "laps": laps, "lap": 0, "lfrac": lfrac, "tfrac": tfrac, "bfrac": bfrac, "lseg": {}, "tseg": {},
		"T": T, "L": Bal.v("ult/sk_r", 515.0), "ch": ch, "dd": dd, "pend": [], "newp": [], "trail_t": ch, "nb": 0, "ci_t": 0.0, "blast_t": -1.0, "blasted": false, "fr2": 0,
		"echo": rt == "echo", "col": u._col(o), "spin": Bal.v("ult/sk_spin", 1.0) > 0.0, "swept": 0.0}
	# 口中聚光（蓄力期间长大，吐息期间成根焰）+ 吐息本体各层（每帧改位置）
	var org: Vector2 = o.pos + soff
	a["cone"] = _sk_keep(u, a, {"kind": "sector", "c": org, "r": 1.0, "a": 0.0, "half": 0.1, "col": COL_SK_RED, "fill": 0.0, "life": life})
	a["halo"] = _sk_keep(u, a, {"kind": "band", "a": org, "b": org, "w": 1.0, "col": COL_SK_RED, "fill": 0.0, "life": life})
	a["body"] = _sk_keep(u, a, {"kind": "band", "a": org, "b": org, "w": 1.0, "col": COL_SK_RED.lerp(Color(1.0, 0.3, 0.35), 0.35), "fill": 0.0, "life": life})
	a["inner"] = _sk_keep(u, a, {"kind": "band", "a": org, "b": org, "w": 1.0, "col": COL_SK_TEAL.lerp(Color.WHITE, 0.35), "fill": 0.0, "life": life})
	a["wire"] = _sk_keep(u, a, {"kind": "line", "a": org, "b": org, "w": 1.0, "col": Color(1.0, 0.95, 0.97), "life": life})
	a["glow"] = _sk_keep(u, a, {"kind": "circle", "c": org, "r": 6.0, "col": COL_SK_TEAL, "fill": 0.85, "life": life})
	a["core"] = _sk_keep(u, a, {"kind": "circle", "c": org, "r": 3.0, "col": Color.WHITE, "fill": 0.95, "life": life})
	a["tipc"] = _sk_keep(u, a, {"kind": "circle", "c": org, "r": 1.0, "col": COL_SK_TEAL, "fill": 0.0, "life": life})
	a["tipw"] = _sk_keep(u, a, {"kind": "circle", "c": org, "r": 1.0, "col": Color(1.0, 0.95, 0.97), "fill": 0.0, "life": life})
	if _sk_v2(u):   # 吐息 v2：程序画的各层带子换成 pixgen 整条光束贴图（两层错开滚动）+ 根部 / 命中点爆闪贴图
		a["v2"] = true
		u.shapes.erase(a.body)   # 只换暗红主体带；外辉光 / 青白芯 / 白芯线 / 命中点亮核照旧（用户 10-30「亮度我喜欢左边的」）
		var bh: float = float(u._strip_tex(SK_BEAM).get_height())
		for key in ["bm", "bm2"]:
			a[key] = u.strip(SK_BEAM, org, {"o": Vector2(0.0, bh * 0.5), "uw": 1.0, "life": life, "col": Color(1, 1, 1, 0.0)})
			a.fx.append(a[key])
		for key in ["rf", "tf"]:
			a[key] = u.strip(SK_FLASH, org, {"sc": 0.1, "life": life, "col": Color(1, 1, 1, 0.0)})
			a.fx.append(a[key])
		for key in ["inner", "wire", "tipw"]:   # 亮芯画在贴图上面
			u.shapes.erase(a[key])
			u.shapes.append(a[key])
	o.play_vis_anim("attack")
	return a


static func _sk_keep(u, a: Dictionary, s: Dictionary) -> Dictionary:
	u.shape(s)
	a.fx.append(s)
	return s


## 海嗣帧号（自己按时间算，写进两个实例的 f）：front 起 0–5（24 fps 快升，0.25 秒）
## → 张口 6–7 乒乓循环（12 fps，蓄力末段到激光结束）→ 激光结束沉下 8–9（12 fps）后收；back 按 manifest front_to_back_frame_mapping 跟 front
const SK_F2B := [0, 0, 1, 1, 2, 2, 3, 4, 5, 5]


static func _sk_sea(u, a: Dictionary, o) -> void:
	if not a.fx.has(a.sf):
		return
	var t: float = a.t
	var ff: int
	if float(a.close_t) >= 0.0:
		ff = 8 + int((t - float(a.close_t)) * 12.0)
		if ff > 9:
			u.shapes.erase(a.sf)
			u.shapes.erase(a.sb)
			a.fx.erase(a.sf)
			a.fx.erase(a.sb)
			return
	elif t < 0.25:
		ff = mini(5, int(t * 24.0))
	else:
		ff = 6 + int((t - 0.25) * 12.0) % 2
	a.sf.f = ff
	a.sb.f = SK_F2B[ff]
	if float(a.close_t) < 0.0:   # 激光期间跟着她走（激光原点同样每帧按她的位置算）
		a.sf.c = o.pos + Vector2(a.foot)
		a.sb.c = a.sf.c


## 轨迹爆点：到点结算（半径 ult/sk_trail_r 85，每人只吃一次轨迹份额）——一团一个大爆点：碎岩炸团 + 白芯闪 + 冲击环 + 灼地 + 掀起的碎岩 + 碎屑 / 灯
static func _sk_trail(u, a: Dictionary, o, p: Vector2, c: Vector2, vis_only := false) -> void:
	var rb: float = Bal.v("ult/sk_trail_r", 85.0)
	var er: float = float(a.L) * (1.0 - _edge_w())
	for e in ([] if vis_only else u.in_circle(p, rb)):   # vis_only：360 版沿途补的爆点只画面（不结算、不留共鸣地带）
		if a.tseg.has(int(e.id)):
			continue
		a.tseg[int(e.id)] = true
		_hit(u, a, o, e, float(a.tfrac), {"src": "爆裂", "edge": e.pos.distance_to(c) > er})
	var i: int = int(a.nb)
	a.nb = i + 1
	if not a.has("tp"):
		a["tp"] = []
	a.tp.append(p)   # 轨迹爆点位置：收尾大爆沿这条吐息走过的路裂地（用户 10-31）
	if a.echo and not vis_only:
		_sk_zone(u, a, p)
	if a.spin:
		_sk_trail_particles(u, a, p, i, vis_only)
		return
	if a.get("v2", false):
		_sk_blast_v2(u, p, (0.62 + 0.5 * fposmod(float(i) * 0.618, 1.0)) if vis_only else 1.0, float(i))   # 补的沿途爆点大小错开（0.62–1.12）
	else:
		u.shape({"kind": "circle", "c": p, "r": 40.0, "col": Color(1.0, 0.9, 0.92), "fill": 0.9, "life": 0.07})
		u.shape({"kind": "rock", "c": p, "r": 58.0, "col": COL_SK_RED, "glow": COL_SK_RED.lerp(COL_SK_TEAL, 0.5), "core": COL_SK_TEAL, "seed": float(i), "rot": float(i) * 0.7, "fill": 0.9, "hold": false, "life": 0.22})
		u.shape({"kind": "ring", "c": p, "r": 96.0, "r1": 24.0, "w": 6.0, "col": COL_SK_RED.lerp(Color.WHITE, 0.3), "solid": true, "life": 0.2})
	u.shape({"kind": "ring", "c": p, "r": 130.0, "r1": 30.0, "w": 8.0, "col": COL_SK_TEAL, "life": 0.34})   # 缺省碎裂
	u.shape({"kind": "ellipse", "c": p + Vector2(0, 8), "rx": 70.0, "ry": 32.0, "col": COL_SK_RED.darkened(0.7), "fill": 0.4, "life": 1.1, "layer": "back"})   # 灼地
	for m in 4:   # 掀起的碎岩（带重力）
		var h: float = fposmod(float(i * 5 + m) * 0.618, 1.0)
		var dv := Vector2.from_angle(TAU * (float(m) + h) / 4.0 + float(i) * 0.9)
		u.shape({"kind": "rock", "c": p + dv * 20.0, "r": 8.0 + 7.0 * h, "col": Color(0.2, 0.12, 0.14), "glow": COL_SK_RED, "seed": float(i * 4 + m), "rot": h * TAU, "spin": (h - 0.5) * 10.0,
			"v": dv * (140.0 + 120.0 * h) + Vector2(0, -330.0 - 160.0 * h), "grav": 1500.0, "hold": true, "life": 0.55 + 0.15 * h})
	u.grain("bfx_burst", p, Vector2.from_angle(float(i) * 2.39996), COL_SK_RED if i % 2 == 0 else COL_SK_TEAL, 10)
	u.grain("lava", p, Vector2.UP, COL_SK_RED, 4)
	u.grain("bfx_dust", p, Vector2.UP, Color(0.5, 0.42, 0.45), 4)
	u.light(p, 190.0, COL_SK_RED.lerp(COL_SK_TEAL, 0.25 if i % 2 == 0 else 0.0), 0.26)
	u.debris(p, COL_SK_RED if i % 2 == 0 else COL_SK_TEAL, 2)
	u.shake(4.0, 0.14)


## 360 版轨迹爆点（用户 11-12「跟水月的特效一样，是那种粒子感」）：不贴爆炸图 / 碎岩，改水月终结技同款像素粒子云（ult_pixfx.particles：
## ult_burst 大云 + ult_burst_s 亮芯 + ult_ember 余烬，深红 / 青白两色）+ 颗粒迸散 + 短照地光；结算的爆点大一圈、补的爆点小一圈。只画面
static func _sk_trail_particles(u, a: Dictionary, p: Vector2, i: int, vis_only: bool) -> void:
	var k: float = (0.55 + 0.35 * PF.h(float(i) * 1.7)) if vis_only else 1.0
	var seed0: float = float(i) * 3.1 + 40.0
	u.shape({"kind": "circle", "c": p, "r": 26.0 * k, "col": Color(1.0, 0.86, 0.9), "fill": 0.85, "life": 0.06})   # 一拍白芯闪
	PF.particles(u, p, 600, "ult_burst", [COL_SK_RED, COL_SK_RED.lerp(COL_SK_TEAL, 0.35)], 0.0, seed0, 150.0 * k)
	PF.particles(u, p, 40, "ult_burst_s", [COL_SK_TEAL.lerp(Color.WHITE, 0.4)], 0.02, seed0 + 7.0, 60.0 * k)
	PF.particles(u, p, 30, "ult_ember", [COL_SK_RED.lerp(Color(1.0, 0.5, 0.4), 0.3)], 0.12, seed0 + 13.0, 70.0 * k)
	u.grain("bfx_burst", p, Vector2.from_angle(float(i) * 2.39996), COL_SK_RED if i % 2 == 0 else COL_SK_TEAL, int(round(8.0 * k)))
	u.grain("lava", p, Vector2.UP, COL_SK_RED, 3)
	u.light(p, 160.0 * k, COL_SK_RED.lerp(COL_SK_TEAL, 0.25 if i % 2 == 0 else 0.0), 0.24)
	if not vis_only:
		u.shake(3.0, 0.12)


## ---------------- 吐息 v2（ult/sk_beam_v2，缺省 1；0 = 程序画的各层带子版。pixfx 技能，docs/199 §7.7）
## 光束 = pixgen 整条光束贴图（fx_sk_beam，原点左端中心）从口部铺到末端，两层错开往外滚动 + 粗细随脉动；口部 / 命中点 = 爆闪贴图（fx_sk_flash）转着闪；
## 轨迹爆点 = 爆炸贴图（fx_sk_blast）先白亮后冷成暗红、缓出放大；收尾大爆 = 中心大爆 + 一圈错开的爆 + 裂网 + 地块隆起。只画画面
const SK_BEAM := "fx_sk_beam"


const SK_FLASH := "fx_sk_flash"


const SK_BLAST := "fx_sk_blast"


const SK_COLD := Color(0.45, 0.22, 0.26)


static func _sk_v2(u) -> bool:
	return Bal.v("ult/sk_beam_v2", 1.0) > 0.0 and u.fx_ready(SK_BEAM) and u.fx_ready(SK_FLASH) and u.fx_ready(SK_BLAST)


static func _sk_beam_v2(u, a: Dictionary, org: Vector2, tip: Vector2, imp: Vector2, wk: float, t: float) -> void:
	var tex: Texture2D = u._strip_tex(SK_BEAM)
	var k: float = u.g.PX / A.hires_of(tex)
	var tw: float = float(tex.get_width())
	var uw: float = minf(tw, org.distance_to(tip) / k)
	var room: float = maxf(0.0, tw - uw)
	var ang: float = (tip - org).angle()
	var hk: float = 112.0 * wk / (tex.get_height() * k)   # 光束总宽约 112 × 粗细倍率
	var i := 0
	for key in ["bm", "bm2"]:
		var s: Dictionary = a[key]
		s.c = org
		s.ang = ang
		s.uw = uw
		s.ux = floorf(pingpong(t * (520.0 + 170.0 * i) + 130.0 * i, room)) if room > 0.0 else 0.0   # 往外流
		s.sy = hk * (1.0 if i == 0 else -0.78)
		s.col = Color(1.45, 1.3, 1.3, 1.0) if i == 0 else Color(1.3, 1.2, 1.2, 0.6)   # 提亮到接近程序画版（用户 10-30 喜欢原亮度）
		i += 1
	a.rf.c = org
	a.rf.sc = 0.75 * wk
	a.rf.ang = t * 7.0
	a.rf.col = Color(1, 1, 1, 1)
	a.tf.c = imp
	a.tf.sc = (0.9 + 0.25 * sin(t * 41.0)) * wk
	a.tf.ang = -t * 9.0
	a.tf.col = Color(1, 1, 1, 1)


## 一个爆点：爆闪 + 爆炸贴图（缓出放大，白亮 → 暗红余烬）；k = 大小倍率
static func _sk_blast_v2(u, p: Vector2, k: float, seed0: float, delay := 0.0) -> void:
	var bt: Texture2D = u._strip_tex(SK_BLAST)
	var br: float = bt.get_width() * 0.5 * u.g.PX / A.hires_of(bt)
	u.strip(SK_FLASH, p, {"sc": 1.1 * k, "ang": seed0 * 0.9, "life": 0.07, "delay": delay})
	u.strip(SK_BLAST, p, {"sc": 40.0 * k / br, "sc1": 95.0 * k / br, "scd": 0.16, "ang": seed0 * 1.7, "life": 0.38, "fade": 0.22,
		"col": Color.WHITE, "col1": SK_COLD, "cold": 0.22, "delay": delay})


## 收尾大爆 v3（用户 10-31「最后的爆炸应该是在攻击方式内裂地」）：不再以她为圆心放一圈放射裂网，改沿吐息烧过的轨迹——
## 相邻轨迹爆点之间撕开一道暗红裂缝（分叉裂缝贴图顺着路径铺、从吐息起点往末端依次裂开），每个轨迹点（至多 10 个）再炸一团 + 碎岩 + 逐帧烟尘。判定不动
static func _sk_final_v3(u, tp: Array, c: Vector2) -> void:
	var pts: Array = []
	var step: int = maxi(1, ceili(float(tp.size()) / 10.0))
	for i in range(0, tp.size(), step):
		pts.append(tp[i])
	var t: Texture2D = u._strip_tex(UL_FORK) if u.fx_ready(UL_FORK) else null
	var tw: float = t.get_width() / A.hires_of(t) * u.g.PX if t != null else 1.0
	for i in pts.size():
		var p: Vector2 = pts[i]
		var dl: float = 0.04 * i   # 从吐息起点往末端依次炸开
		var h: float = _ulh(i * 3.7 + 600.0)
		_sk_blast_v2(u, p, 0.9 + 0.5 * h, float(i), dl)
		if t != null and i + 1 < pts.size():   # 裂缝顺着这一段轨迹撕开
			var q: Vector2 = pts[i + 1]
			var seg: Vector2 = q - p
			if seg.length() > 30.0:
				u.strip(UL_FORK, p, {"layer": "back", "ang": seg.angle(), "o": Vector2(0.0, t.get_height() * 0.5),
					"sx": seg.length() * 1.15 / tw, "sy": (0.7 if i % 2 == 0 else 0.5) * (1.0 if h < 0.5 else -1.0),
					"rev": 0.12, "rev0": 0.15, "delay": dl, "life": 1.9, "fade": 0.7, "col": Color(1.0, 0.75, 0.8), "col1": Color(0.4, 0.22, 0.26), "cold": 0.7})
		if t != null and h < 0.5:   # 轨迹点上再往旁边岔一条短裂缝
			u.strip(UL_FORK, p, {"layer": "back", "ang": (p - c).angle() + (h - 0.25) * 2.4, "o": Vector2(0.0, t.get_height() * 0.5),
				"sx": (90.0 + 80.0 * h) / tw, "sy": 0.4, "rev": 0.12, "rev0": 0.15, "delay": dl + 0.04, "life": 1.6, "fade": 0.6,
				"col": Color(1.0, 0.75, 0.8), "col1": Color(0.4, 0.22, 0.26), "cold": 0.6})
		for m in 2:
			var hm: float = _ulh(i * 5.0 + m + 700.0)
			var dv := Vector2.from_angle(hm * TAU)
			_ul_rock(u, p + dv * 20.0, dv * 50.0, 160.0 + 160.0 * hm, hm, 0.45, dl + 0.02 * m)
		if i % 2 == 0:
			PF.dust(u, p, 170.0 + 60.0 * h, dl + 0.06, h * 40.0 + i, (p - c).normalized() * 40.0, Color(1.0, 0.82, 0.84))


## 收尾大爆：中心大爆 + 外围一圈错开的爆 + 裂网（借乌尔比安分叉裂缝，调成暗红）+ 地块隆起
static func _sk_final_v2(u, c: Vector2, L: float) -> void:
	_sk_blast_v2(u, c, 1.8, 3.0)
	for m in 7:
		var h: float = _ulh(m + 70.0)
		_sk_blast_v2(u, c + Vector2.from_angle(TAU * (m + h) / 7.0) * L * (0.45 + 0.25 * h), 0.9, float(m), 0.04 + 0.04 * (m % 4))
	if u.fx_ready(UL_FORK):
		var t: Texture2D = u._strip_tex(UL_FORK)
		var tw: float = t.get_width() / A.hires_of(t) * u.g.PX
		for j in 11:
			var h1: float = _ulh(j + 80.0)
			u.strip(UL_FORK, c, {"layer": "back", "ang": TAU * (j + (h1 - 0.5) * 0.7) / 11.0, "o": Vector2(0.0, t.get_height() * 0.5),
				"sx": L * (0.6 + 0.4 * _ulh(j + 90.0)) / tw, "sy": (0.8 if j % 3 == 0 else 0.5) * (1.0 if j % 2 == 0 else -1.0),
				"rev": 0.28, "rev0": 0.15, "life": 1.9, "fade": 0.7, "col": Color(1.0, 0.75, 0.8), "col1": Color(0.4, 0.22, 0.26), "cold": 0.7})
	for q in 18:
		var hh: float = _ulh(q * 7.0 + 300.0)
		var dv := Vector2.from_angle(TAU * (q + 0.6 * hh) / 18.0)
		_ul_rock(u, c + dv * L * (0.3 + 0.6 * hh), dv * 40.0, (120.0 + 60.0 * hh) if q % 3 else (300.0 + 120.0 * hh), hh, 0.5, 0.03 * (q % 4))


## 挑下一个追的目标：圈内（没烧过的优先）敌人按角度分 32 格加权（精英 / Boss × 4），相邻格平滑后除以 (1 + 0.6 × 与当前朝向的角差)，
## 取最高那格里的精英 / Boss，否则取离格中心角最近的一只；圈里没人 → null
static func _sk_pick(u, a: Dictionary, c: Vector2):
	var L: float = a.L
	var all: Array = u.in_circle(c, L)
	var cand: Array = []
	for e in all:
		if not a.lseg.has(int(e.id)):
			cand.append(e)
	if cand.is_empty():
		cand = all
	if cand.is_empty():
		return null
	var NB := 32
	var bins: Array = []
	bins.resize(NB)
	bins.fill(0.0)
	for e in cand:
		var b: int = int(floor(fposmod((e.pos - c).angle(), TAU) / TAU * NB)) % NB
		bins[b] = float(bins[b]) + (4.0 if (e.elite or e.boss or e.get("part", false)) else 1.0)
	var cur: float = a.cur
	var best := -1
	var bs := -1.0
	for b in NB:
		var s: float = float(bins[b]) + 0.5 * (float(bins[(b + 1) % NB]) + float(bins[(b + NB - 1) % NB]))
		if s <= 0.0:
			continue
		var ang: float = (float(b) + 0.5) * TAU / NB
		s /= 1.0 + 0.6 * absf(wrapf(ang - cur, -PI, PI))
		if s > bs:
			bs = s
			best = b
	var mid: float = (float(best) + 0.5) * TAU / NB
	var pick = null
	var pd := INF
	for e in cand:
		var ea: float = (e.pos - c).angle()
		var dA: float = absf(wrapf(ea - mid, -PI, PI))
		if dA > 1.5 * TAU / NB:
			continue
		var sc: float = dA - (1.0 if (e.elite or e.boss or e.get("part", false)) else 0.0)
		if sc < pd:
			pd = sc
			pick = e
	return pick


static func _sk_step(u, a: Dictionary, o, dt: float) -> bool:
	var L: float = a.L
	var T: float = a.T
	var ch: float = a.ch
	var t: float = a.t
	var org: Vector2 = o.pos + Vector2(a.soff)
	var c: Vector2 = o.pos
	# 到点的轨迹爆点
	for k in range(a.pend.size() - 1, -1, -1):
		var pd: Array = a.pend[k]
		if t >= float(pd[0]):
			_sk_trail(u, a, o, pd[1], pd[2], pd.size() > 3 and bool(pd[3]))
			a.pend.remove_at(k)
	_sk_sea(u, a, o)
	if t < ch:   # 蓄力：海嗣张口，口中聚光（深红 / 青绿光往口里收）；同时先挑好第一个目标、光束朝向它
		var kc: float = t / ch
		a.glow.c = org
		a.glow.r = lerpf(6.0, 38.0, kc * kc)
		a.core.c = org
		a.core.r = lerpf(3.0, 18.0, kc)
		a.glow.age = 0.0
		a.core.age = 0.0
		if a.tgt == null:
			a.tgt = _sk_pick(u, a, c)
			if a.tgt != null:
				a.cur = (a.tgt.pos - c).angle()
		if t >= float(a.ci_t):
			a.ci_t = t + 0.08
			var j: int = int(t * 100.0)
			_ring(u, org, 12.0, 150.0, COL_SK_RED if j % 2 == 0 else COL_SK_TEAL, 0.16, 4.0)
			for m in 6:   # 光点往口里收
				var dv := Vector2.from_angle(float(m) * TAU / 6.0 + float(j) * 0.7)
				u.grain("mote_in", org + dv * 110.0, -dv, COL_SK_TEAL if m % 2 == 0 else COL_SK_RED, 2)
			u.light(org, lerpf(60.0, 200.0, kc), COL_SK_TEAL, 0.1)
		if a.get("v2", false):   # 口中爆闪贴图跟着长大
			a.rf.c = org
			a.rf.sc = lerpf(0.15, 0.6, kc * kc)
			a.rf.ang = t * 6.0
			a.rf.col = Color(1, 1, 1, kc)
		u.shake(2.0, 0.15)
		return false
	if int(a.lap) < int(a.laps):
		var tb: float = t - ch
		# 追目标：目标倒下 / 烧到后停留 ult/sk_dwell 秒 → 换下一团
		var tg = null
		var prev: float = a.cur
		if a.spin:
			# 11-12 用户看 PV v7「改回 360 度，至少这样好看点」（ult/sk_spin = 1）：以她为圆心，从起手朝向匀速转满一圈，时长 = 段表 sweep；
			# 判定照旧用「光束 + 本帧转过的扇面」，一圈扫完圈内每个敌人都被扫到一次（份额不变）
			a.swept = TAU if tb >= T else minf(TAU, TAU * tb / maxf(0.001, T))
			a.cur = float(a.a0) + float(a.swept)
		else:
			tg = a.tgt
			if tg != null and (tg.dead or tg.pos.distance_to(c) > L + 40.0):
				tg = null
			if tg != null and float(a.tgt_hit) >= 0.0 and t - float(a.tgt_hit) >= Bal.v("ult/sk_dwell", 0.2):
				tg = null
			if tg == null:
				tg = _sk_pick(u, a, c)
				a.tgt = tg
				a.tgt_hit = -1.0
			var wmax: float = Bal.v("ult/sk_turn", 3.2)
			var wd := 0.0
			if tg != null:
				wd = clampf(wrapf((tg.pos - c).angle() - prev, -PI, PI) * 7.0, -wmax, wmax)
			else:
				wd = 0.6   # 圈里没人：慢慢转着烧
			a.w = move_toward(float(a.w), wd, Bal.v("ult/sk_turn_acc", 14.0) * dt)
			a.cur = prev + float(a.w) * dt
		var cur: float = a.cur
		var dir: Vector2 = Vector2.from_angle(cur)
		var tip: Vector2 = c + dir * L
		# 判定：光束（她为起点、半宽 ult/sk_beam_hw）或本帧转过的扇面
		var hw: float = Bal.v("ult/sk_beam_hw", 56.0)
		var er: float = L * (1.0 - _edge_w())
		var dA: float = wrapf(cur - prev, -PI, PI)
		for e in u.in_circle(c, L):
			if a.lseg.has(int(e.id)):
				continue
			var d: Vector2 = e.pos - c
			var along: float = d.dot(dir)
			var hit: bool = d.length() < 24.0 or (along > 0.0 and absf(d.cross(dir)) <= hw + float(e.get("r", 10.0)) * 0.5)
			if not hit and absf(dA) > 0.0001:
				var rel: float = wrapf(d.angle() - prev, -PI, PI)
				hit = (rel * signf(dA) >= 0.0) and absf(rel) <= absf(dA)
			if hit:
				a.lseg[int(e.id)] = true
				a.newp.append(e.pos)
				_hit(u, a, o, e, float(a.lfrac), {"src": "激光", "edge": d.length() > er})
				if e == tg and float(a.tgt_hit) < 0.0:
					a.tgt_hit = t
		# 命中点：追着的目标在光束上就是它，否则光束末端
		var imp: Vector2 = tip
		if tg != null and not tg.dead:
			var dq: Vector2 = tg.pos - c
			if dq.dot(dir) > 0.0 and absf(dq.cross(dir)) <= hw * 1.5:
				imp = c + dir * clampf(dq.dot(dir), 60.0, L)
		# 吐息本体（一整条连续的程序画，不拼帧条）：口部往外张开的辉光锥 → 深红主体带 → 青白芯带 → 白芯线；口部根焰 + 命中点冲击闪
		var bw: float = Bal.v("ult/sk_beam_w", 1.6)
		var pul: float = 1.0 + 0.1 * sin(t * 37.0) + 0.05 * sin(t * 61.0)
		var ramp: float = clampf(tb / 0.12, 0.25, 1.0)   # 起喷 0.12 秒内从细到满
		var blen: float = org.distance_to(tip)
		var bang: float = (tip - org).angle()
		a.cone.c = org
		a.cone.r = blen
		a.cone.a = bang
		a.cone.half = atan2(110.0 * bw * ramp * pul * 0.5, maxf(1.0, blen))
		a.cone.fill = 0.2
		a.halo.a = org
		a.halo.b = tip
		a.halo.w = 104.0 * bw * ramp * pul
		a.halo.fill = 0.3
		a.body.a = org
		a.body.b = tip
		a.body.w = 62.0 * bw * ramp * pul
		a.body.fill = 0.85
		a.inner.a = org
		a.inner.b = tip
		a.inner.w = 24.0 * bw * ramp * (1.0 + 0.2 * sin(t * 53.0))
		a.inner.fill = 0.95
		a.wire.a = org
		a.wire.b = tip
		a.wire.w = 7.0 * pul
		a.glow.c = org
		a.glow.r = 48.0 * pul
		a.core.c = org
		a.core.r = 24.0 * pul
		a.tipc.c = imp
		a.tipc.r = 62.0 * pul
		a.tipc.fill = 0.6
		a.tipw.c = imp
		a.tipw.r = 26.0 * pul
		a.tipw.fill = 0.95
		for s in [a.cone, a.halo, a.body, a.inner, a.wire, a.glow, a.core, a.tipc, a.tipw]:
			s.age = 0.0
		if a.get("v2", false):
			_sk_beam_v2(u, a, org, tip, imp, bw * ramp * pul, t)
		u.shake(3.5, 0.2)   # 吐息全程小幅持续震
		var fr2: int = int(a.fr2)
		var side: Vector2 = dir.orthogonal()
		for m in 3:   # 沿线颗粒：往两侧迸 + 顺着光束冲出去
			var bp: Vector2 = org.lerp(tip, 0.2 + 0.27 * float(m) + 0.08 * float(fr2 % 3))
			u.grain("bfx_flash", bp, side * (1.0 if (fr2 + m) % 2 == 0 else -1.0), COL_SK_TEAL if m == 1 else COL_SK_RED, 2)
		u.grain("lava", imp, -dir, COL_SK_RED, 2)
		u.grain("bfx_burst", imp, Vector2.from_angle(cur + PI + 0.6 * sin(t * 23.0)), COL_SK_TEAL if fr2 % 2 == 0 else COL_SK_RED, 2)
		if fr2 % 4 == 0:
			u.light(imp, 200.0, COL_SK_RED, 0.1)
			u.light(org.lerp(tip, 0.45), 220.0, COL_SK_TEAL, 0.1)
			u.light(org, 140.0, COL_SK_TEAL, 0.1)
		if fr2 % 3 == 0:   # 光束根部往外喷的气浪
			u.shape({"kind": "ring", "c": org, "r": 56.0, "r1": 20.0, "w": 6.0, "col": COL_SK_TEAL.lerp(Color.WHITE, 0.3), "solid": true, "life": 0.12})
		# 轨迹爆点：每 ult/sk_trail_dt 秒把新烧到的敌人按 70 合并成团，至多 3 团各炸一个（延迟 0.08 秒）；没有新烧到就在命中点炸一个
		if t >= float(a.trail_t):
			a.trail_t = t + Bal.v("ult/sk_trail_dt", 0.16)
			var pts: Array = a.newp
			var made := 0
			while not pts.is_empty() and made < 3:
				var p0: Vector2 = pts[0]
				var sum := Vector2.ZERO
				var n := 0
				for k in range(pts.size() - 1, -1, -1):
					if Vector2(pts[k]).distance_to(p0) <= 70.0:
						sum += Vector2(pts[k])
						n += 1
						pts.remove_at(k)
				a.pend.append([t + 0.08 + 0.04 * float(made), sum / float(n), c])
				made += 1
			if made == 0:
				a.pend.append([t + 0.06, (c + dir * L * 0.45) if a.spin else imp, c])
			if a.spin and tb < T - 0.2:   # 最后一拍不补（补的爆点要在吐息收尾前炸完，不拖长终结技结束时刻）
				# 360 版（11-12 用户「浊心斯卡蒂的终结技没有粒子效果了」）：转圈时大半时间扫的是空地，按团合并的爆点每拍常常只有 0–1 个，
				# 沿途几乎不炸。照 10-30 前旧 360 版：每拍在刚扫过的光束上补到 3 个（近 / 中 / 远，按拍号错开），只画面、不结算伤害
				var nb: int = int(round(t / Bal.v("ult/sk_trail_dt", 0.16)))
				for j in range(maxi(made, 1), 3):
					var hj: float = fposmod(float(nb) * 0.618 + float(j) * 0.37, 1.0)   # 按拍号 / 档位的黄金比错开：半径、落后角、时刻都不等距（预审报过等距重复的拼接感）
					var rr: float = L * (0.15 + 0.15 * float(j) + 0.15 * hj)   # 圈内（0.15–0.6 半径）：用户 11-12「不应该在边缘炸，而是在内部炸」
					a.pend.append([t + 0.06 + 0.1 * fposmod(hj * 2.7 + float(j) * 0.29, 1.0), c + Vector2.from_angle(cur - 0.04 - 0.14 * fposmod(hj * 1.9, 1.0)) * rr, c, true])
			a.newp = []   # 一拍排不完的不再另炸（没吃到轨迹份额的由收尾大爆补上）
		a.fr2 = fr2 + 1
		if a.spin and fr2 % 3 == 0:   # 360 版扫过的余迹（旧 360 版同款）：光束身后一片淡红扇面
			u.shape({"kind": "sector", "c": c, "r": L, "a": cur - 0.2, "half": 0.2, "col": COL_SK_RED, "fill": 0.14, "life": 0.35})
		if tb >= T:
			a.lap = int(a.lap) + 1
			if int(a.lap) >= int(a.laps):
				for s in [a.cone, a.halo, a.body, a.inner, a.wire, a.tipc, a.tipw]:
					u.shapes.erase(s)
					a.fx.erase(s)
				for key in ["bm", "bm2", "tf"]:
					if a.has(key):
						u.shapes.erase(a[key])
						a.fx.erase(a[key])
				a.newp = []
				a.close_t = t   # 海嗣沉下
				a.blast_t = t + Bal.v("ult/sk_blast_delay", 0.12)
				_ring(u, org, 10.0, 160.0, COL_SK_TEAL, 0.12, 8.0)   # 口中的光往回一收
		return false
	# 收尾大爆（第二个强调点）：她周围半径 L 一次炸开，短顿帧 + 大一点的震屏；之后留下领域（画面 + 增益）
	if not a.blasted and t >= float(a.blast_t):
		a.blasted = true
		for s in [a.glow, a.core]:
			u.shapes.erase(s)
			a.fx.erase(s)
		if a.has("rf"):
			u.shapes.erase(a.rf)
			a.fx.erase(a.rf)
		var er2: float = L * (1.0 - _edge_w())
		for e in u.in_circle(c, L):   # 收尾大爆份额 + 光束没烧到 / 轨迹没炸到的补上那一份（每人单程合计至多 1）
			var bf: float = float(a.bfrac) + (0.0 if a.lseg.has(int(e.id)) else float(a.lfrac)) + (0.0 if a.tseg.has(int(e.id)) else float(a.tfrac))
			a.lseg[int(e.id)] = true
			a.tseg[int(e.id)] = true   # 之后才到点的轨迹爆点不再打它
			if bf > 0.0:
				_hit(u, a, o, e, bf, {"src": "爆裂", "edge": e.pos.distance_to(c) > er2, "kb": (e.pos - c).normalized() * _kb_v(160.0)})
		u.g.vfx.stop(Bal.v("ult/sk_blast_freeze", 0.08), "ult", true)
		u.shake(9.0, 0.45)
		# 收尾大爆：不铺满屏实心红圆（10-30 美术口径），中心一团碎块炸开 + 一圈圈碎裂冲击 + 大量颗粒 / 碎屑
		if a.get("v2", false):
			var n0: int = u.shapes.size()
			var v3: bool = Bal.v("ult/sk_fx_v3", 1.0) > 0.0 and a.get("tp", []).size() >= 2
			if v3:
				_sk_final_v3(u, a.tp, c)
				PF.hf_since(u, n0, [SK_BLAST])   # 打击感（10-31）：收尾大爆冲击帧（爆团剪影）+ 顿帧
				PF.hf_on(u, a)
				u.g.vfx.stop(Bal.v("ult/sk_hitstop", 0.1), "ult", true)
			else:
				_sk_final_v2(u, c, L)
		else:
			u.shape({"kind": "rock", "c": c, "r": 90.0, "col": COL_SK_RED, "glow": COL_SK_RED.lerp(COL_SK_TEAL, 0.4), "core": COL_SK_TEAL, "seed": 5.0, "fill": 0.9, "hold": false, "life": 0.22})
		for m2 in 16:
			var dm: Vector2 = Vector2.from_angle(TAU * float(m2) / 16.0 + 0.2)
			u.grain("bfx_burst", c + dm * L * 0.3, dm, COL_SK_RED if m2 % 2 == 0 else COL_SK_TEAL, 6)
			u.grain("lava", c + dm * L * 0.6, dm, COL_SK_RED, 3)
		u.debris(c, COL_SK_RED, 3)
		_ring(u, c, L, 40.0, COL_SK_RED.lerp(Color.WHITE, 0.3), 0.5, 18.0)
		u.light(c, L, COL_SK_RED, 0.5)
		u.debris(c, COL_SK_RED, 3)
		for m in 8:
			var dq := Vector2.from_angle(float(m) * TAU / 8.0 + 0.3)
			u.debris(c + dq * L * 0.6, COL_SK_TEAL if m % 2 == 0 else COL_SK_RED, 2)
			u.grain("bfx_burst", c + dq * L * 0.35, dq, COL_SK_RED, 8)
		_ring(u, c, L * 0.92, 30.0, COL_SK_TEAL, 0.55, 10.0, 0.04)
		_ring(u, c, L * 0.7, 20.0, COL_SK_RED.lerp(Color.WHITE, 0.3), 0.5, 6.0, 0.08)
		for m in (0 if a.get("v2", false) else 16):
			var dv := Vector2.from_angle(float(m) * TAU / 16.0 + 0.1)
			u.shape({"kind": "blade", "a": c + dv * 60.0, "b": c + dv * 200.0, "w": 10.0, "col": COL_SK_TEAL.lerp(Color.WHITE, 0.3), "glow": COL_SK_TEAL if m % 2 == 0 else COL_SK_RED,
				"life": 0.32, "v": dv * 900.0})
		u.shape({"kind": "dots", "c": c, "r": L * 0.9, "n": 40, "col": COL_SK_TEAL.lerp(Color.WHITE, 0.3), "life": 0.6})
		var dd: float = a.dd
		u.shape({"kind": "ring", "c": c, "r": L, "w": 6.0, "col": COL_SK_RED, "life": dd, "layer": "back"})   # 领域边：碎裂像素环（原实心淡红圆）
		# 领域花纹（fx_ult_skalter_domain_back 弧状拼接段，地面层循环）：铺在领域边上往里 20，外缘不出伤害圈
		_arc(u, "fx_ult_skalter_domain_back", c, L - 20.0, {"layer": "back", "loop": true, "life": dd})
		u.team_buff("ult:skalter_dom", dd, [[&"dmg", "mult", Bal.v("ult/sk_atk", 1.2)], [&"regen_pct", "flat", Bal.v("ult/sk_heal", 0.015)]], c, L)   # 只在领域里生效（协调人 10-30）
		o.play_vis_anim("attack")
	return a.blasted and a.pend.is_empty() and not a.fx.has(a.sf)


## 潮汐和声（skalter 路线 echo，协调人 10-30 定，取代原「扫两圈、第二圈反向」）：每个轨迹爆点留下一块共鸣地带 ult/sk_echo_t（2 秒）——
## 半径 ult/sk_echo_r（90）内的敌人减速（引擎统一减速档：移速 × 0.65，即 −35%）、受到的伤害 + ult/sk_echo_amp（15%，走 e.frag_t / frag_v 通用增伤，同名取最高）；
## 离已有地带不到 70 的爆点不另起一块（同一处不叠）。地带挂在 u 的 meta「sk_zones」上由 tick_bg 推进，终结技动作本身照常结束；地面层画干员色像素椭圆
static func _sk_zone(u, a: Dictionary, p: Vector2) -> void:
	var zs: Array = u.get_meta("sk_zones", [])
	for z in zs:
		if Vector2(z[0]).distance_squared_to(p) < 70.0 * 70.0:
			return
	var dur: float = Bal.v("ult/sk_echo_t", 2.0)
	var r: float = Bal.v("ult/sk_echo_r", 90.0)
	zs.append([p, u.g.t + dur, r, Bal.v("ult/sk_echo_amp", 0.15), 0.0])
	u.set_meta("sk_zones", zs)
	var col: Color = a.col
	u.shape({"kind": "ellipse", "c": p + Vector2(0, 4), "rx": r, "ry": r * 0.55, "col": col.darkened(0.25), "fill": 0.32, "life": dur, "layer": "back"})
	u.shape({"kind": "ring", "c": p + Vector2(0, 4), "r": r * 0.8, "w": 4.0, "col": col, "life": dur, "layer": "back"})   # 缺省碎裂：地带边上一圈碎光

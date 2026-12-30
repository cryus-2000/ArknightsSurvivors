## 能天使终结技转平面画面（docs/262 §11，11-06 用户「能天使没问题」）：只改画面，判定 / 时长 / 伤害 / 发数一律照 ult_op/exusiai.gd。
## 以原版为底，只做配色对齐（危险红换朱橙）和两处加强：举枪时头顶大光环（halo，代替原来那对斜举光刃）；最大那一下叠冲击环 / 照地光 / 崩解（big_blast）。
## 画面件都是 ult 的图形（u.shape），kind = "pxfn"、px = 画法；ult.gd 的 draw_world / draw_world_back / 冲击帧见到 pxfn 就交给 draw()。
## 光环用 fx_pxplane 的 pxp_ex_ult_halo 帧条（tools/pxplane_bake_exusiai.py 烤，图形 tools/pxplane_exu_ult_art.py），1 特效像素 = 1 美术像素、按 15 fps 节拍选帧。
## 冲击帧（整屏白 + 黑剪影，用户认可）照原样：那一下的爆点帧条 + 碎环由 ult_op/exusiai.gd 画并进剪影。画面随机不用（全部按序号 / 坐标哈希）。
extends RefCounted

const Pxp = preload("res://scripts/render/fx_pxplane.gd")
const PxCells = preload("res://scripts/render/px_cells.gd")
const PxSeq = preload("res://scripts/render/px_seq.gd")   # 逐格的画面照原来的先后整批交（docs/50 §54.31）

const GOLD := [Color("#2a1c06"), Color("#5c3e0a"), Color("#a8741a"), Color("#e8b030"), Color("#ffd86a"), Color("#fff2c0"), Color("#ffffff")]
const VERM := [Color("#2a100c"), Color("#5c2418"), Color("#a8402a"), Color("#f07048"), Color("#ffa880"), Color("#ffe0cc"), Color("#ffffff")]
const SQ := 0.72
const HALO_Y := -80.0
const RB := 170.0          # 最大爆炸的判定边缘（原冲击帧碎环半径，世界像素）
const SPRAY_N := 22        # 崩解喷散每只颗数（docs/270 爆发档一簇 ≤ 25）
const SPRAY_CAP := 16      # 最大爆炸一次至多碎多少只（多了不画喷散，引擎击杀碎屑照补）
const D = preload("res://scripts/data.gd")   # 怪物代表色 ecol（崩解喷散取怪物自身颜色）


static func _snap(v: Vector2) -> Vector2:
	return (v / 2.0).round() * 2.0


# ================================================================ 生成（ult_op/exusiai.gd 调）

static func strip(u, key: String, c: Vector2, life: float, opt := {}) -> Dictionary:
	var s := {"kind": "pxfn", "px": "strip", "key": key, "c": c, "life": life}
	s.merge(opt, true)
	u.shape(s)
	return s


## 整招最大的一下爆炸（冲击帧那一发；11-05 用户「最大的爆炸的时候才是应该慢动作和冲击帧的时候」，口径 ult_brief.md §3 / §8「以原版为底，只往上加」）：
## 原爆点帧条 ×2.4 + 碎环 + 冲击帧剪影照旧（ult_op/exusiai.gd 原样画）；这里只往上叠：照地灯打满 240 + 轻震 3px / 0.12 秒、半拍后 8 格厚压扁冲击环 3.5 拍推到判定边缘（环后地面一闪）、
## 崩解（被打中过的怪按冲击环推到它那一刻，补一次引擎击杀碎屑 + 本色像素喷散）。
## 慢动作 / 定格走共用的 ult.impact（冲击帧两拍 + 定格 + 0.25 倍慢放 + 缓回），这里主动在爆心调一次，冲击、慢放、大灯都落在这一下
static func big_blast(u, a: Dictionary, imp: Vector2, gold: Color, red: Color) -> void:
	u.shape({"kind": "pxfn", "px": "bring", "c": imp, "delay": 0.5 / 15.0, "life": 5.5 / 15.0, "layer": "back"})
	u.light(imp, 240.0, red.lerp(gold, 0.6), 0.6)   # docs/429 第 5 项：160 颗闪烁粒子云和 Noita 碎石颗粒删了，留爆点帧条 + 冲击环 + 崩解
	u.shake(3.0, 0.12)
	var seen := {}
	var n := 0
	for e in a.normals + a.eq:
		var id: int = int(e.id)
		if seen.has(id) or not (a.done.has(id) or a.hitd.has(id)):
			continue
		seen[id] = true
		var dd: float = e.pos.distance_to(imp)
		var uu: float = clampf((dd - RB * 0.16) / (RB * 0.84), 0.0, 1.0)
		var ta: float = (0.5 + 3.5 * (1.0 - sqrt(1.0 - uu))) / 15.0   # 冲击环 r(t) 的反函数（先快后慢）
		var out: Vector2 = (e.pos - imp).normalized() if dd > 1.0 else Vector2.RIGHT
		u.shape({"kind": "pxfn", "px": "spray", "e": e, "c": e.pos + Vector2(0, -10), "out": out, "sd": id * 13 + 5, "draw_spray": n < SPRAY_CAP, "delay": ta, "life": 1.3})
		n += 1
	u.impact(imp)


## 举枪：头顶大光环（新 S3 光环的放大版，跟着她，循环到扫射结束），代替原来那对斜举光刃
static func halo(u, o, dur: float) -> void:
	strip(u, "ex_ult_halo", o.pos, dur + 0.3, {"loop": true, "o": o, "off": Vector2(0, HALO_Y)})


# ================================================================ 绘制（ult.gd 调；sil = 冲击帧剪影色，null = 正常）

static func draw(g, s: Dictionary, dim: float, sil = null) -> void:
	var beat: int = int(floor(maxf(0.0, float(s.age)) * 15.0))
	match str(s.px):
		"strip":
			var c: Vector2 = s.c
			if s.has("o") and s.o != null and s.o.pos != Vector2.INF:
				c = s.o.pos + Vector2(s.get("off", Vector2.ZERO))
			var mod: Color = Color(sil.r, sil.g, sil.b, 1.0) if sil != null else Color(1, 1, 1, dim)
			Pxp.of(g)._draw_strip(g, str(s.key), beat, _snap(c), bool(s.get("flip", false)), not s.get("loop", false), mod)
		"bring":   # 冲击环（贴地压扁）：8 格厚，3.5 拍从 0.16 R 推到判定边缘（先快后慢），环后 6–14 格地面一闪，到边后 2 拍淡掉
			var t: float = float(s.age) * 15.0
			var uu: float = minf(1.0, t / 3.5)
			var R1: float = RB / 2.0
			var R0b: float = R1 * 0.16
			var rr2: float = R0b + (R1 - R0b) * (1.0 - (1.0 - uu) * (1.0 - uu))
			var al: float = 1.0 if t <= 3.5 else maxf(0.0, 1.0 - (t - 3.5) / 2.0)
			var cols: Array = [GOLD[6], GOLD[6], GOLD[5], GOLD[5], VERM[5], VERM[4], VERM[3], VERM[2]]
			var n2: int = maxi(48, int(TAU * rr2))
			var cs3: Vector2 = _snap(s.c)
			# 逐格照原来的先后、原来的取整算好，整批一次交
			var K8 := PackedColorArray()
			for j in 8:
				K8.append(Color(cols[j] if sil == null else sil, al * dim))
			var back: bool = t <= 4.0 and sil == null
			var K5 := PackedColorArray()   # 环后地面一闪：j2 = 6、8、10、12、14
			for j2 in range(6, 15, 2):
				K5.append(Color(GOLD[4], 0.45 * al * dim * (1.0 - float(j2 - 6) / 9.0)))
			var P := PackedVector2Array()
			var K := PackedColorArray()
			P.resize(n2 * 10)   # 每个方向 8 格环，环后五档里每三档取一档，最多 2 格
			var w := 0
			for i in n2:
				var th: float = float(i) / float(n2) * TAU
				var ct := Vector2(cos(th), sin(th) * SQ)
				P[w] = cs3 + (ct * rr2).round() * 2.0
				P[w + 1] = cs3 + (ct * (rr2 - 1.0)).round() * 2.0
				P[w + 2] = cs3 + (ct * (rr2 - 2.0)).round() * 2.0
				P[w + 3] = cs3 + (ct * (rr2 - 3.0)).round() * 2.0
				P[w + 4] = cs3 + (ct * (rr2 - 4.0)).round() * 2.0
				P[w + 5] = cs3 + (ct * (rr2 - 5.0)).round() * 2.0
				P[w + 6] = cs3 + (ct * (rr2 - 6.0)).round() * 2.0
				P[w + 7] = cs3 + (ct * (rr2 - 7.0)).round() * 2.0
				K.append_array(K8)
				w += 8
				if back:
					for q3 in 5:
						if (i + 6 + q3 * 2) % 3 != 0:
							continue
						P[w] = cs3 + (ct * (rr2 - float(6 + q3 * 2) - 2.0)).round() * 2.0
						K.append(K5[q3])
						w += 1
			P.resize(w)
			PxCells.quads(g.get_canvas_item(), P, K, 2.0)
		"spray":   # 崩解：第一次画时补一次引擎击杀碎屑（按怪物贴图像素碎开）；再画本色像素喷散
			if sil != null:
				return
			if not s.get("fired", false):
				s["fired"] = true
				var e = s.e
				if g.optical_on and g.optical != null and g.optical.particles != null and not e.get("boss", false):
					g.optical.particles.kill_burst(e)
			if s.get("draw_spray", true):
				var ec: Color = D.ENEMIES.get(str(s.e.get("type", "")), {}).get("ecol", Color(0.6, 0.9, 0.9))
				_spray(g, s, ec, dim)


## 崩解本色喷散（同 pxplane_exu_ult_art.spray_px，k = 1.6 倍）
static func _spray(g, s: Dictionary, ec: Color, dim: float) -> void:
	var age: float = s.age
	if age < 0.0 or age > 1.3:
		return
	if not s.has("tab"):
		s["tab"] = PxSeq.tab(s.out, int(float(SPRAY_N) * minf(1.4, 1.6)), int(s.sd), 1.6, 2.2, 30.0, 70.0, true)
	var sq := PxSeq.new()
	sq.spray(s.tab, s.c, age, ec, (1.0 if age < 0.9 else maxf(0.0, (1.3 - age) / 0.4)) * dim, age < 2.0 / 15.0, true)
	sq.flush(g.get_canvas_item())

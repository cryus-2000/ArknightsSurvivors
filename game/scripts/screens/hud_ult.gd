extends RefCounted
## 界面 · 终结技 / 连携技 HUD（docs/198 §2.3 / §2.4 / §2.5 / §7.1 / §7.2 / §7.3）。g.ult 为 null（balance ult/on = 0）时 hud.gd 不调本文件。
## 桌面的能量画在正下方指挥台的队长头像环上（hud_v3），触屏画在右下「终结技」键上（hud_ult_v，位置 / 点按在 touch.gd 的 ult_btn）。
## 本文件管：立绘切入、连携演出的左侧标识、小像素圆头像（没有高清帧时用）、界面自测 --ulthud=demo。
## 立绘切入（draw_cutins）：屏边斜切条带宽 1/3 屏、底色干员色、只写干员名，立绘用图鉴同款待机帧 @2x（A.tex_hi）；队长在左半屏从右边切入；
## 连携终结技多条按 i 叠成阶梯；按界面时钟 UM.now() − t0 与 dur 滑入 → 停留 → 滑出；Boss 战透明度 × 0.7。每帧重画（签名 null）。
## 合批：色块 / 圆 / 环进 Tris，头像是贴图多边形（圆形裁切，每个一次绘制，最多十来个），字最后按字号成组（hud.text_flush）
const A = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const Game = preload("res://scripts/game.gd")
const Tris = preload("res://scripts/screens/hud_tris.gd")
const Bal = preload("res://scripts/core/balance.gd")
const UM = preload("res://scripts/ui_motion.gd")
const HudUltV = preload("res://scripts/screens/hud_ult_v.gd")   # 就绪提醒、触屏终结技键、高清圆头像
var g: Game
## The HUD owns its sections; the return link must not retain it after a run.
var _owner_ref: WeakRef
var h:
	get:
		return _owner_ref.get_ref() if _owner_ref != null else null
	set(value):
		_owner_ref = weakref(value) if value != null else null
var v: HudUltV

func _init(hud) -> void:
	h = hud
	g = hud.g
	v = HudUltV.new(self)


func _on() -> bool:
	return g.ult != null and g.demo_op == "" and g.squad != null


## 截图自测 --ulthud=demo（只认调试参数 Cfg.dev_args，对外包无效）：连携 / 协同还没有真实来源时看界面用——只改 HUD 读到的显示值，
## 不改 g.ult 的状态（排队 = 全体队友轮流亮起、协同按 g.t 每 8 秒 +1 格）；另外每 5 秒（界面时钟）往 cutins 里塞一组连携终结技条带（cutins 只有 HUD 读）
static var _demo: int = -1
var _demo_q: Array = []
var _demo_t := -99.0


func _demo_on() -> bool:
	if _demo < 0:
		_demo = 1 if Cfg.dev_args().has("--ulthud=demo") else 0
	return _demo == 1


func _q() -> Array:
	if Bal.vi("link/v2", 1) > 0:
		return []   # 连携 v2（docs/209 §2）：全自动，不亮头像、不画连携键 / E 提示
	if not _demo_on():
		return g.ult.queue
	_demo_q.clear()
	var lt: float = _lit_t()
	var k := 0
	for o in g.squad.ops:
		if o.is_leader or o.pos == Vector2.INF:
			continue
		_demo_q.append({"o": o, "info": {}, "t0": 0.0, "left": lt - fmod(g.t, lt) if k == 0 else lt})
		k += 1
	return _demo_q


## 协同格数（balance ult/cells）；连携终结技关着（ult/cult_on 0）时 0 = 协同格不画、不出「连携终结技」字样
func _n() -> int:
	return int(g.ult.CELLS) if g.ult.cult_on() else 0


func _cells() -> int:
	return mini(_n(), int(g.t / 8.0)) if _demo_on() else int(g.ult.cells)


func _up() -> bool:
	return g.ult.cult_on() and g.ult.full() and _cells() >= _n()


func _demo_tick() -> void:
	var now: float = UM.now()
	if now - _demo_t < 5.0 or not g.ult.cult_on():
		return
	_demo_t = now
	var i := 0
	for o in g.squad.ops:
		if o.pos == Vector2.INF or i >= 4:
			continue
		g.ult.cutins.append({"id": str(o.id), "name": o.display_name(), "col": o.col(), "t0": now + 0.12 * i, "dur": 1.1, "i": i, "cult": true})
		i += 1


# ================================================================ 头像（圆形裁切的待机帧头部）

var _bb := {}   # 贴图名 → 待机帧并集区（UI.idle_bb，读一次图像，之后缓存）


static func _base(t: Texture2D) -> Texture2D:
	return t.diffuse_texture if t is CanvasTexture and (t as CanvasTexture).diffuse_texture != null else t


func _bb_of(key: String, t: Texture2D, frames: int) -> Rect2:
	if not _bb.has(key):
		_bb[key] = UI.idle_bb(_base(t), frames)
	return _bb[key]


## 头像的贴图与源矩形（帧 0 头部的正方形）：[贴图, Rect2]；没有立绘返回 []
func _head(o) -> Array:
	var pt: Dictionary = o.portrait()
	var t: Texture2D = g.tex.get(pt.tex)
	if t == null:
		return []
	t = _base(t)
	var bb: Rect2 = _bb_of(str(pt.tex), t, int(pt.frames))
	var s: float = clampf(bb.size.y * 0.42, 4.0, bb.size.x if bb.size.x > 0.0 else 4.0)
	s = maxf(s, minf(bb.size.x, bb.size.y) * 0.5)
	var cx: float = bb.position.x + bb.size.x * 0.5
	var src := Rect2(cx - s * 0.5, bb.position.y - s * 0.04, s, s)
	return [t, src]


## 圆形头像：贴图多边形（uv 取头部正方形的内切圆）；tint 调暗 / 透明
func _avatar(o, c: Vector2, r: float, tint := Color.WHITE) -> void:
	var hd: Array = _head(o)
	if hd.is_empty():
		return
	var t: Texture2D = hd[0]
	var src: Rect2 = hd[1]
	var ts: Vector2 = t.get_size()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var n := 20
	for i in n:
		var d := Vector2.from_angle(TAU * i / n)
		pts.append(c + d * r)
		uvs.append((src.get_center() + d * src.size.x * 0.5) / ts)
	g.hud.draw_colored_polygon(pts, tint, uvs, t)


func _lit_t() -> float:
	return Bal.v("ult/lit_t", 2.5)


func _boss_on() -> bool:
	return (g.final_boss != null and not g.final_boss.dead) or not g.bosses.is_empty()


# ================================================================ HUD 本体

func draw(vs: Vector2) -> void:
	if not _on():
		return
	if g.state == Game.S.PLAY or g.state == Game.S.PAUSE or (g.touch.active and g.hud_live()):
		v.draw(vs)


# ================================================================ 立绘切入（§7.1 / §7.3）

var _art := {}   # 干员 id → {"tex", "bb", "hi"}（图鉴同款待机帧 @2x）


func _art_of(o) -> Dictionary:
	var oid := str(o.id)
	if _art.has(oid):
		return _art[oid]
	var out := {}
	var spec: Dictionary = o.sprite_spec("idle")
	var tn: String = str(spec.get("tex", ""))
	var tx: Texture2D = A.tex_hi(tn) if tn != "" else null
	if tx != null:
		var frames: int = int(o.portrait().frames)
		if o.sprite_mirror("idle"):
			tx = A.mirror_strip(tx, frames)
		var hi: float = A.hires_of(tx)
		tx = _base(tx)
		out = {"tex": tx, "bb": UI.idle_bb(tx, frames), "hi": hi}
	_art[oid] = out
	return out


func _op_by_id(oid: String):
	for o in g.squad.ops:
		if str(o.id) == oid:
			return o
	return null


const CUT_IN := 0.14    # 滑入（界面秒）
const CUT_OUT := 0.16   # 滑出
const CUT_SLANT := 30.0
const CUT_HOLD_MAX := 2.5   # 演出排队最多等几秒（界面秒）
var _cut_last := 0.0


func draw_cutins(vs: Vector2) -> void:
	if preload("res://scripts/render/declutter.gd").dbg("noult"):
		return   # --clutterdbg=noult（量测，docs/368 §1.3）：立绘切入条也不画
	if not _on() or (g.state != Game.S.PLAY and g.state != Game.S.PAUSE):
		return
	if _demo_on() and g.state == Game.S.PLAY and g.t > 20.0:
		_demo_tick()
	# 终结技冲击帧闪白（10-29）：0.22 秒淡出；减少动态效果开时不闪（世界层另画暗色描边扩散），Boss 战减半
	var ft: float = UM.now() - float(g.ult.flash_rt)
	if ft >= 0.0 and ft < 0.22 and not Cfg.reduce_motion:
		var fcol: Color = g.ult._col(g.ult.caster).lerp(Color(0.9, 0.88, 0.82), 0.55) if g.ult.caster != null else Color(0.9, 0.88, 0.82)
		g.hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(fcol, 0.26 * (1.0 - ft / 0.22) * (0.5 if _boss_on() else 1.0)))   # 闪光：干员色偏暖、封顶不发白（10-30 美术口径）
	_draw_link_tag(vs)
	var cs: Array = g.ult.cutins
	var now: float = UM.now()
	var fdt: float = clampf(now - _cut_last, 0.0, 0.1)
	_cut_last = now
	if cs.is_empty():
		return
	# 演出排队（docs/221 H1）：Boss 登场卡在场时，还没滑进来的条带整体往后挪（保持连携终结技的阶梯间隔），
	# 卡片收起后再切入；累计等了 CUT_HOLD_MAX 还没轮到的就不出了（终结技本身照放，只排画面）
	if g.boss_intro.active():
		for ci in cs:
			if now - float(ci.t0) < CUT_IN:
				ci.t0 = float(ci.t0) + fdt
				ci["held"] = float(ci.get("held", 0.0)) + fdt
				if float(ci.held) > CUT_HOLD_MAX:
					ci.dur = -1.0
	var boss: bool = _boss_on()
	var dim: float = 0.7 if boss else 1.0
	var rm: bool = Cfg.reduce_motion
	# Boss 在场用窄版（docs/221 H2，用户 11-02 批）：宽 × ult/cutin_boss_w、高 × ult/cutin_boss_h，少挡左右两侧的弹幕
	var W: float = vs.x / 3.0 * (Bal.v("ult/cutin_boss_w", 0.6) if boss else 1.0)
	var H: float = clampf(vs.y * 0.15, 72.0, 112.0) * (Bal.v("ult/cutin_boss_h", 0.8) if boss else 1.0)
	var step: float = H * 0.72
	var y0: float = vs.y * 0.26
	var ld = g.squad.leader()
	for ci in cs:
		var tt: float = now - float(ci.t0)
		var dur: float = float(ci.dur)
		if tt < 0.0 or tt > dur:
			continue
		if not ci.has("side"):
			# 队长在左半屏 → 条带从右边切入（同一次连携终结技的几条跟队首同侧）。
			# 触屏：右侧是终结技 / 连携 / 冲刺键（按住瞄准时不能被盖住），队长不在左侧 35% 以内就一律从左边切入
			var right: bool = true
			if ld != null and ld.pos != Vector2.INF:
				right = (g.hud_ct() * ld.pos).x < vs.x * (0.35 if g.touch.active else 0.5)
			for cj in cs:
				if absf(float(cj.t0) - float(ci.t0) + 0.12 * int(ci.i) - 0.12 * int(cj.i)) < 0.01 and cj.has("side"):
					right = bool(cj.side)
			ci["side"] = right
		var right2: bool = ci.side
		var i: int = int(ci.i)
		var a: float = dim
		var off: float = 0.0   # 0 = 停留位，1 = 完全在屏外
		if tt < CUT_IN:
			var k: float = tt / CUT_IN
			off = 0.0 if rm else pow(1.0 - k, 3.0)
			a *= k if rm else 1.0
		elif tt > dur - CUT_OUT:
			var k2: float = (tt - (dur - CUT_OUT)) / CUT_OUT
			off = 0.0 if rm else k2 * k2
			a *= (1.0 - k2) if rm else (1.0 - 0.5 * k2)
		if ci.get("small", false):   # 连携：小号条带，压在屏幕中下
			_strip(ci, vs, right2, vs.y * 0.60, W * 0.62, H * 0.6, off, a)
		else:
			_strip(ci, vs, right2, y0 + i * step, W - i * 22.0, H, off, a)


## 一条斜切条带：贴着 right（右边缘 / 左边缘），内侧斜切；立绘在靠屏边那头，名字在内侧
func _strip(ci: Dictionary, vs: Vector2, right: bool, y: float, w: float, hh: float, off: float, a: float) -> void:
	var col: Color = ci.col
	var sx: float = (w + CUT_SLANT + 20.0) * off * (1.0 if right else -1.0)
	# 触屏：立绘与名字让开刘海 / 灵动岛（Cfg.hud_ins，桌面为 0），底色仍铺到屏边
	var ins: Array = Cfg.hud_ins()
	var e: float = (vs.x - float(ins[2])) if right else float(ins[0])   # 屏边（安全区边）
	var inner: float = (e - w) if right else e + w
	var sg: float = -1.0 if right else 1.0   # 朝屏内的方向
	var eo: float = vs.x if right else 0.0   # 真正的屏边
	# 平行四边形：屏边一侧伸出屏外 30（滑动时不露边），内侧上沿比下沿多出 CUT_SLANT
	var p := PackedVector2Array([
		Vector2(eo - sg * 30.0 + sx, y), Vector2(inner + sg * CUT_SLANT + sx, y),
		Vector2(inner + sx, y + hh), Vector2(eo - sg * 30.0 + sx, y + hh)])
	var tb := Tris.new()
	tb.poly(p, Color(col.r * 0.55, col.g * 0.55, col.b * 0.55, 0.92 * a))
	# 内侧亮边 + 上下细线
	tb.line(p[1], p[2], Color(col.lerp(Color.WHITE, 0.55), 0.95 * a), 4.0)
	tb.line(p[0], p[1], Color(col.lerp(Color.WHITE, 0.3), 0.7 * a), 2.0)
	tb.line(p[3], p[2], Color(col.lerp(Color.WHITE, 0.3), 0.7 * a), 2.0)
	# 斜纹（干员色亮一档），沿条带走
	var nstr: int = int(w / 26.0)
	for k in nstr:
		var x: float = minf(inner, e) + (k + 0.5) * w / nstr + sx
		var mid := Color(col.lerp(Color.WHITE, 0.2), 0.10 * a)
		tb.line(Vector2(x + 10.0, y + 3.0), Vector2(x - 10.0, y + hh - 3.0), mid, 6.0)
	tb.flush(g.hud)
	# 立绘：图鉴同款待机帧（@2x），取上半身，按条带高放大；裁在条带框内（不出框）
	var box := Rect2(minf(e, inner) + sx, y + 3.0, w, hh - 6.0)
	var ids: Array = [str(ci.id)]
	if ci.has("id2"):
		ids.append(str(ci.id2))   # 组合升级：两人同框
	var push := 0.0
	var prev := 0.0
	for oid in ids:
		prev = push
		push = _strip_art(_op_by_id(oid), e, sg, sx, y, hh, box, a, push)
	# 名字：内侧，大号白字
	var nm: String = str(ci.name)
	var fs: int = 28 if hh >= 90.0 else (24 if hh >= 60.0 else 18)
	if UI.Loc.on():
		var d0: float = 34.0 + prev + (push - prev) / 0.8 + 8.0   # 立绘靠屏内的一边离屏边多远
		var key := [nm, fs, w, hh, d0, UI.Loc.lang, UI.fk]
		if ci.get("nk") != key:   # 一条带子上的名字只排一次
			ci["nk"] = key
			ci["nf"] = _strip_fit(_duo(nm), UI._ks(g.hud, fs), w, hh, d0)
		var f: Dictionary = ci.nf
		var nx: float = inner - sg * float(f.m) - (float(f.room) if sg > 0.0 else 0.0) + sx
		UI.draw_rows(g.hud, f.font, Vector2(nx, y + hh * 0.5 + f.size * 0.38 - (f.lines.size() - 1) * float(f.lh) * 0.5), f, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT, f.room, 5)
		return
	var tw := 260.0
	var tx0: float = (inner + 40.0 - tw * 0.0) if not right else (inner + 46.0)
	if not right:
		tx0 = inner - 46.0 - tw
	UI.text(g.hud, g.font, Vector2(tx0 + sx, y + hh * 0.5 + fs * 0.38), nm, fs, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT, tw, 5)


## 外文用：两人连携的名字「甲 × 乙」整串查不到译文，名字分开查
func _duo(nm: String) -> String:
	return " × ".join(Array(nm.split(" × ")).map(func(x: String) -> String: return UI.Loc.s(x)))


## 外文用：条带上的名字怎么排（docs/276 §16.7）。w × hh = 条带，d0 = 立绘靠屏内的一边离屏边多远。先照中文离斜边 46 排一行；放不下离斜边 22、折两行。
## Boss 在场的窄条上，立绘和斜边之间只剩二三十像素：85% 的字号还排不下，就往立绘靠里的一边压，压到刚好写全（字有描边，中文也压着画）。不拆词，不截断。
## 返回 rows_px 的字段，另有 m（离斜边多远）、room（这段字占多宽）
func _strip_fit(nm: String, hi: int, w: float, hh: float, d0: float) -> Dictionary:
	var lo: int = ceili(hi * 0.85)
	var f := {}
	for m in [46.0, 22.0]:
		var room: float = w - m - d0
		if room < hi:
			continue
		f = UI.rows_any(g.font, nm, hi, room, 1 if m > 22.0 else 2, hi if m > 22.0 else lo)
		if f.fit and not f.get("cut", false):
			f.m = m
			f.room = room
			return f
	var s: String = UI.Loc.s(nm)
	var need: float = g.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, lo).x
	var two: Dictionary = UI.rows_px(g.font, nm, lo, need * 0.9, 2, lo, true)   # 折两行时最宽的一行
	if two.fit and not two.get("cut", false):
		need = minf(need, two.w)
	var room2: float = clampf(need + 1.0, maxf(1.0, w - 22.0 - d0), maxf(40.0, w - 32.0))
	f = UI.rows_any(g.font, nm, hi, room2, 2, 10)
	if f.lines.size() > 1 and f.size * 2.3 > hh:   # 两行不高出条带（连携的小号条）
		f = UI.rows_any(g.font, nm, floori(hh / 2.3), room2, 2, 10)
	f.m = 22.0
	f.room = room2
	return f


## 条带上的一张立绘（push = 已画立绘占去的宽度，第二张往屏内挪）；返回新的 push
func _strip_art(o, e: float, sg: float, sx: float, y: float, hh: float, box: Rect2, a: float, push: float) -> float:
	if o != null:
		var art: Dictionary = _art_of(o)
		if not art.is_empty() and art.bb.size.y > 0.0:
			var bb: Rect2 = art.bb
			var src_h: float = bb.size.y * 0.62
			var k: float = (hh - 6.0) / src_h
			var dw: float = bb.size.x * k
			var px: float = (e + sg * (dw * 0.5 + 34.0 + push)) + sx   # 中心离屏边 34 + 半宽（第二张再往里挪）
			push += dw * 0.8
			var dst := Rect2(px - dw * 0.5, y + 3.0, dw, hh - 6.0)
			var src := Rect2(bb.position, Vector2(bb.size.x, src_h))
			var cl: Rect2 = dst.intersection(box)
			if cl.has_area():
				var s0: Vector2 = src.position + (cl.position - dst.position) / k
				var t: Texture2D = art.tex
				g.hud.draw_texture_rect_region(t, Rect2(cl.position + Vector2(4, 4), cl.size), Rect2(s0, cl.size / k), Color(0, 0, 0, 0.35 * a))
				g.hud.draw_texture_rect_region(t, cl, Rect2(s0, cl.size / k), Color(1, 1, 1, a))
	return push


## 连携轻量演出的标识（用户 10-31）：左侧闪出接手队友的小头像 + 连携名，0.08 秒淡入、link/tag_t（0.6）秒淡出；
## 防疲劳（只打聚光）的那几次不出；不做斜带切入。Boss 战透明度 × 0.7
## 演出排队（docs/221 H1）：Boss 登场卡在场时连携提示先不出，卡片收起后再闪。只挪界面上的起点（_tag_rt），
## 不动 ult.lf_rt（它还管压暗 / 慢放）
var _tag_src := -99.0
var _tag_rt := -99.0
func _tag_t() -> float:
	var u = g.ult
	if float(u.lf_rt) != _tag_src:
		_tag_src = float(u.lf_rt)
		_tag_rt = _tag_src
	var now: float = UM.now()
	if g.boss_intro.active() and now - _tag_rt < 0.1:
		_tag_rt = now
		return -1.0
	return now - _tag_rt


func link_tag_on() -> bool:
	var u = g.ult
	if not u.lf_full or u.lf_op == null:
		return false
	var t: float = _tag_t()
	return t >= 0.0 and t <= Bal.v("link/tag_t", 0.6)


func _draw_link_tag(vs: Vector2) -> void:
	var u = g.ult
	if not u.lf_full or u.lf_op == null:
		return
	var t: float = _tag_t()
	var T: float = Bal.v("link/tag_t", 0.6)
	if t < 0.0 or t > T:
		return
	var a: float = minf(1.0, t / 0.08) * (1.0 if t < T - 0.2 else (T - t) / 0.2) * (0.7 if _boss_on() else 1.0)
	var col: Color = u._col(u.lf_op)
	var sx: float = 0.0 if Cfg.reduce_motion else -18.0 * pow(1.0 - minf(1.0, t / 0.12), 2.0)   # 从左边滑进来一点
	var c := Vector2(48.0 + sx + float(Cfg.hud_ins()[0]), h.banners.lane_y(vs) + 30.0)   # 左侧事件槽（docs/221 H3），在状态标签与横幅之下
	var r := 26.0
	var tw := 200.0
	var nm: String = str(u.lf_name)
	if UI.Loc.on():   # 外文连携名长：底板按字宽加长（docs/276 §16.7）
		nm = _duo(nm)
		var duo = u.get("lf_op2")
		tw = clampf(UI.tw(g.font, nm, 22) + (r * 1.55 if duo != null and duo.pos != Vector2.INF else 0.0) + 28.0, 200.0, 460.0)
	var tb := Tris.new()
	tb.poly(PackedVector2Array([c + Vector2(-r - 8.0, -r - 4.0), c + Vector2(r + tw + 10.0, -r - 4.0), c + Vector2(r + tw - 10.0, r + 4.0), c + Vector2(-r - 8.0, r + 4.0)]),
		Color(col.r * 0.3, col.g * 0.3, col.b * 0.3, 0.78 * a))
	tb.line(c + Vector2(-r - 8.0, r + 4.0), c + Vector2(r + tw - 10.0, r + 4.0), Color(col.lerp(Color.WHITE, 0.35), 0.9 * a), 2.0)
	tb.circle(c, r + 2.0, Color(col.lerp(Color.WHITE, 0.3), a))
	tb.flush(g.hud)
	var tx: float = c.x + r + 12.0
	var op2 = u.get("lf_op2")
	if op2 != null and op2.pos != Vector2.INF:   # 羁绊连携：两人头像并排（队长在后）
		var c2 := c + Vector2(r * 1.55, 0.0)
		var tb2 := Tris.new()
		tb2.circle(c2, r + 2.0, Color(u._col(op2).lerp(Color.WHITE, 0.3), a))
		tb2.flush(g.hud)
		_avatar(op2, c2, r, Color(1, 1, 1, a))
		tx += r * 1.55
	_avatar(u.lf_op, c, r, Color(1, 1, 1, a))
	UI.text(g.hud, g.font, Vector2(tx, c.y + 8.0), nm, 22, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_LEFT, 200.0 if not UI.Loc.on() else -1.0, 4)

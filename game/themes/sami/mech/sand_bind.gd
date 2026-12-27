extends RefCounted
## 双王战沙尘暴里的「积沙」「沙埋」（docs/448 §10.16；用户 12-28：沙尘暴里人不该还结冰，换成沙）。
## 规则和数值仍是寒冷那一套（mech_cold）；这里只在它说「这一份是沙尘暴给的」（mech_cold.sandy）时画队长身上的沙：
##   积沙 = 沙从鞋面一档一档往小腿上堆；外面贴地一圈绕着脚打转，积了几成就有多长（正北起顺时针，和霜条一个读法）；
##   沙埋 = 沙从上风口涌过来扑到腰，之后一直往下淌，细沙绕着人顺风飘走；
##   脱身 = 沙堆垮掉被风吹散，留在原地，人已经能走了。
## 身后那半画在单位之下；身前那半紧跟着队长本体画（squad.body_over），站在人前面的敌人、敌弹照样盖得住它。
## 贴图 tools/sami_sandbind_bake.py 预烘（1 格 = 2 世界像素）。只画，不碰模拟、不取随机数；纹路的快慢读 mech_sand.storm_t：风停，沙也停。

const Game = preload("res://scripts/game.gd")
const TEX := "res://art/world/sami/sand_bind.png"
const CELL := Vector2(64, 48)            # 沙埋：一格多大、脚底在格子里哪（美术像素）
const FOOT := Vector2(28, 38)
const RW := 64                           # 积沙：第 4 行，一格多大、圈心在哪
const RH := 28
const RC := Vector2(32, 15)
const RAD := Vector2(15, 8)              # 那一圈沙的横竖半径
const RY := 192                          # 第 4 行从贴图哪一行起
const STEPS := 60                        # 一圈分几档长短
const LV := 5                            # 往腿上堆的分几档：从 LY 行起每档一行 8 帧，最后一行是各档的身后半（不动）
const LCELL := Vector2(64, 24)
const LFOOT := Vector2(28, 15)
const LY := 220
const RISE_T := 0.2                      # 涌上来（4 帧）、垮掉（8 帧）各多久
const FALL_T := 0.5
const FPS := 12.0                        # 纹路几帧一秒 ÷ storm_t 的快慢（一幕 0.8，三幕 1.4）

var g: Game
var tex: Texture2D
var buried := false
var at := Vector2.ZERO                   # 埋在哪
var clk := 0.0                           # 这里自己的钟：队长倒下以后也走，沙堆照样垮掉
var t0 := 0.0                            # 什么时候埋住的、什么时候脱身的
var t1 := -99.0
var amt := 0.0                           # 积了几成
var _cut := {}                           # 第几档长短 → [顶点, 贴图坐标]（格子为单位，圈心 = 原点）


func _init(game) -> void:
	g = game
	tex = load(TEX)


func draw(w, m, top: bool) -> void:
	var cm = g.mech("cold")
	if cm == null or tex == null:
		return
	if not top:   # 一帧先画地面这一遍：钟、积了几成、刚埋住 / 刚脱身都在这里认；身前那遍可能画不止一次，只画
		var dead: bool = g.state == g.S.DEAD
		var dt: float = g.get_process_delta_time()
		if dead or g.state == g.S.PLAY and not g.get_tree().paused:
			clk += dt
		var now: bool = g.frozen_t > 0.0 and cm.sandy() and not dead
		if now:
			at = g.ppos
		if now != buried:
			buried = now
			if now:
				t0 = clk
			else:
				t1 = clk
		if dead:
			amt = maxf(0.0, amt - dt * 2.0)
		else:
			amt = clampf(cm.cold / 100.0, 0.0, 1.0) if cm.sandy() and not now else 0.0
		g.squad.pool_x = 0.0 if now else minf(clampf((clk - t1) / FALL_T * 1.5 - 0.5, 0.0, 1.0), 1.0 - minf(amt * 4.0, 1.0))   # 队长脚下的软影画在最上层，压在沙上像个洞：沙散开了再淡回来
	if buried:
		var f: int = int((clk - t0) / RISE_T * 4.0)
		if f < 4:
			_cell(w, m, f + (4 if top else 0), 2)
		else:
			_cell(w, m, _frame(m), 1 if top else 0)
		return
	var u: float = (clk - t1) / FALL_T
	if u < 1.0 and (u < 0.5 and g.ppos.y <= at.y + 4.0) == top:   # 垮到一半以前还挡在腿前面；摊开了、或者人已经走到它前面，就贴地
		_cell(w, m, int(u * 8.0), 3)
	if amt <= 0.0:
		return
	var i: int = clampi(ceili(amt * LV), 1, LV) - 1
	if top:
		_blit(w, m, g.ppos, Rect2(Vector2(_frame(m) * LCELL.x, LY + i * LCELL.y), LCELL), LFOOT)
	else:
		_ring(w, m, ceili(amt * STEPS))
		_blit(w, m, g.ppos, Rect2(Vector2(i * LCELL.x, LY + LV * LCELL.y), LCELL), LFOOT)


func _frame(m) -> int:
	return posmod(int(m.storm_t * FPS), 8)


func _org(p: Vector2) -> Vector2:
	return (p + Vector2(0, 4)).snapped(Vector2(2, 2))


func _cell(w, m, cx: int, cy: int) -> void:
	_blit(w, m, at, Rect2(Vector2(cx, cy) * CELL, CELL), FOOT)


## p = 脚底在世界哪里，foot = 脚底在这一格里哪里；画到队长本体正在画的那个画布上
func _blit(w, m, p: Vector2, src: Rect2, foot: Vector2) -> void:
	var ci: CanvasItem = w.draw_target
	if ci == null:
		ci = g.wcv
		w.tb_flush()
	ci.draw_texture_rect_region(tex, Rect2(_org(p) - foot * 2.0, src.size * 2.0), src, _col(m, p))


func _ring(w, m, n: int) -> void:
	if not _cut.has(n):
		_cut[n] = _sector(n)
	var P: PackedVector2Array = _cut[n][0]
	var C := PackedColorArray()
	C.resize(P.size())
	C.fill(_col(m, g.ppos))
	w.tb_flush()
	RenderingServer.canvas_item_add_triangle_array(g.wcv.get_canvas_item(), PackedInt32Array(), Transform2D(0.0, _org(g.ppos)) * P, C,
		Transform2D(0.0, Vector2(float(_frame(m) * RW) / tex.get_width(), 0.0)) * (_cut[n][1] as PackedVector2Array), PackedInt32Array(), PackedFloat32Array(), tex.get_rid())


## 长短切成扇面：正北起顺时针转到 n / STEPS 圈。按格子一行一行切，断口是一格一格的台阶，不出斜边
func _sector(n: int) -> Array:
	var k: float = float(n) / STEPS
	var tn: float = absf(tan(TAU * k)) * RAD.x / RAD.y   # 断口那条线：离圈心竖着走 1 格，横着走几格
	var P := PackedVector2Array()
	var U := PackedVector2Array()
	for y in RH:
		var dy: int = y - int(RC.y)
		var x: int = mini(floori(absf(float(dy)) * tn), 99)
		var no := Vector2i(0, -1)
		# 右半边、左半边各要哪一段（离中轴几格）
		var r := Vector2i(0, 31)
		var l := Vector2i(1, 32)
		if dy < 0:
			r = r if k >= 0.25 else Vector2i(0, mini(x, 31))
			l = l if k >= 1.0 else (Vector2i(maxi(x + 1, 1), 32) if k >= 0.75 else no)
		else:
			r = r if k >= 0.5 else (Vector2i(x + 1, 31) if k >= 0.25 else no)
			l = l if k >= 0.75 else (Vector2i(1, mini(x, 32)) if k >= 0.5 else no)
		for s in [Vector2i(-l.y, -l.x), r]:
			if s.y < s.x:
				continue
			var a := Vector2(s.x, dy)
			var b := Vector2(s.y + 1, dy + 1)
			for q in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
				P.append(q * 2.0)
				U.append((q + RC + Vector2(0, RY)) / tex.get_size())
	return [P, U]


## 颜色跟着沙地走（黄昏、二幕两色、决胜只剩一色），明暗不跟：人就站在沙幕前面，三幕跟着一起压暗就看不出来了
func _col(m, p: Vector2) -> Color:
	var col: Color = m.storm._tint(m)
	col /= maxf(col.get_luminance(), 0.1)
	col.a = 1.0
	if m.split > 0.01:
		col = col * Color.WHITE.lerp(m.K_COL.lerp(m.L_COL, clampf((p - m.split_mid).dot(m.split_dir) / 260.0, -1.0, 1.0) * 0.5 + 0.5), m.split)
	return col

extends RefCounted
## 双王战沙尘暴里的「积沙」「沙埋」（docs/448 §10.16；用户 12-28：沙尘暴里人不该还结冰，换成沙）。
## 规则和数值仍是寒冷那一套（mech_cold）；这里只在它说「这一份是沙尘暴给的」（mech_cold.sandy）时画队长身上的沙：
##   积沙 = 贴地绕着脚打转的一圈沙，积了几成就有多长（正北起顺时针，和霜条一个读法）；
##   沙埋 = 沙从上风口涌过来扑到腰，之后一直往下淌，细沙绕着人顺风飘走；身后那半画在单位之下，身前那半压在人上、敌弹之下；
##   脱身 = 沙堆垮掉被风吹散，留在原地，人已经能走了。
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
const RISE_T := 0.2                      # 涌上来（4 帧）、垮掉（8 帧）各多久
const FALL_T := 0.5
const FPS := 12.0                        # 纹路几帧一秒 ÷ storm_t 的快慢（一幕 0.8，三幕 1.4）

var g: Game
var tex: Texture2D
var buried := false
var at := Vector2.ZERO                   # 埋在哪
var t0 := 0.0                            # 什么时候埋住的、什么时候脱身的（mech_sand.vt）
var t1 := -99.0
var _cut := {}                           # 第几档长短 → [顶点, 贴图坐标]（格子为单位，圈心 = 原点）


func _init(game) -> void:
	g = game
	tex = load(TEX)


func draw(w, m, top: bool) -> void:
	var cm = g.mech("cold")
	if cm == null or tex == null:
		return
	if not top:   # 一帧先画地面这一遍：在这里认刚埋住 / 刚脱身
		var now: bool = g.frozen_t > 0.0 and cm.sandy()
		if now:
			at = g.ppos
		if now != buried:
			buried = now
			if now:
				t0 = m.vt
			else:
				t1 = m.vt
		g.squad.pool_x = 0.0 if now else clampf((m.vt - t1) / FALL_T * 1.5 - 0.5, 0.0, 1.0)   # 队长脚下的软影画在最上层，压在沙堆上像个洞：沙散开了再淡回来
	if buried:
		var f: int = int((m.vt - t0) / RISE_T * 4.0)
		if f < 4:
			_cell(w, m, f + (4 if top else 0), 2)
		else:
			_cell(w, m, _frame(m), 1 if top else 0)
		return
	var u: float = (m.vt - t1) / FALL_T
	if u < 1.0 and (u < 0.25) == top:   # 刚垮的两帧还压在人前面，摊开以后就贴地了
		_cell(w, m, int(u * 8.0), 3)
	if not top and cm.cold > 0.0 and cm.sandy():
		_ring(w, m, ceili(clampf(cm.cold / 100.0, 0.0, 1.0) * STEPS))


func _frame(m) -> int:
	return posmod(int(m.storm_t * FPS), 8)


func _org(p: Vector2) -> Vector2:
	return (p + Vector2(0, 4)).snapped(Vector2(2, 2))


func _cell(w, m, cx: int, cy: int) -> void:
	w.tb_flush()
	g.wcv.draw_texture_rect_region(tex, Rect2(_org(at) - FOOT * 2.0, CELL * 2.0), Rect2(Vector2(cx, cy) * CELL, CELL), _col(m, at))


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

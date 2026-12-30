## pixfx 斩痕 / 巨锯的公用画法（铃兰、归溟幽灵鲨；docs/199 §7.9，做法见 .claude/skills/pixfx）。只画画面，散布按 PF.h 哈希 / PF.vseed，不抽模拟随机数。
extends RefCounted

const PF = preload("res://scripts/run/ult_pixfx.gd")
const NOCOL := Color(0, 0, 0, 0)   # 转平面开着时：原版里「出声」的图形照常生成（音效按图形种类 / 半径挂，docs/205 §4），只是不画
const SP_SAW := "fx_sp_saw"   # 归溟幽灵鲨的整圈巨锯：一张 pixgen 图（黑钢锯身 + 银刃口 + 缺口锯齿，中间空）


## 一道斩痕贴图（左端为原点），沿 ang 铺成 L 长
static func _sz_slash(u, name: String, p: Vector2, ang: float, L: float, opt: Dictionary) -> Dictionary:
	var t: Texture2D = u._strip_tex(name)
	var s := {"ang": ang, "o": Vector2(0.0, t.get_height() * 0.5), "sx": L / PF.tex_w(u, name)}
	s.merge(opt)
	return u.strip(name, p, s)

## pixfx 第三组：归溟幽灵鲨 / 流明 / 水月 / 铃兰（docs/199 §7.9，做法见 .claude/skills/pixfx）。
## 只画画面：ult_moves_b / _c 里各人那段在原画法的位置调这里，u.hit、时序、半径、判定都留在原处不动；散布按 PF.h 哈希 / PF.vseed，不抽模拟随机数。
## 每人一个开关（缺省 1；0 = 原程序画法），贴图缺时自动退回旧版。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const PF = preload("res://scripts/run/ult_pixfx.gd")
const A = preload("res://scripts/art.gd")
const NOCOL := Color(0, 0, 0, 0)   # 转平面开着时：原版里「出声」的图形照常生成（音效按图形种类 / 半径挂，docs/205 §4），只是不画


# ================================================================ 归溟幽灵鲨：整圈巨锯（ult/sp_saw_v2）
## 一张 pixgen 整圈锯（黑钢锯身 + 银刃口 + 缺口锯齿，中间空），按锯半径缩放、跟着队长走、持续转；
## 两层运动残影拖在后面（转速快，30 帧录像里不残影会像原地抖）；每圈咬一下（亮一拍 + 短灯 + 锯缘迸火星），锯到的敌人身上迸红 / 银火星。
const SP_SAW := "fx_sp_saw"
const SP_SPARK := [Color(0.66, 0.34, 0.12), Color(0.58, 0.6, 0.64), Color(0.6, 0.1, 0.12)]   # PF.particles 会 ×1.35 提亮，这里给暗一档


const LU_RINGS := ["fx_lu_ring1", "fx_lu_ring2", "fx_lu_ring3"]


static func _sz_slash(u, name: String, p: Vector2, ang: float, L: float, opt: Dictionary) -> Dictionary:
	var t: Texture2D = u._strip_tex(name)
	var s := {"ang": ang, "o": Vector2(0.0, t.get_height() * 0.5), "sx": L / PF.tex_w(u, name)}
	s.merge(opt)
	return u.strip(name, p, s)

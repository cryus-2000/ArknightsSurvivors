extends Node
## 三位骑士是同一套画（docs/448 §17.8；用户 12-28「为什么最后的骑士还是老特效」）：跟着走的（e_donqm）、他倒下后回来的精英（e_donqe）、终局（e_donq）。
## 看三件事：每个状态取对帧条、出手帧正好落在判定那一刻；老图老特效一处不剩；战斗数值和时刻不变

const A = preload("res://scripts/art.gd")
const D = preload("res://scripts/data.gd")
const Knight = preload("res://themes/deep_sea/mod/knight.gd")
const BossPose = preload("res://scripts/render/boss_pose.gd")

class GameProbe extends RefCounted:
	var t := 20.0
	var PX := 2.0
	var warns: Array = []
	var _pf_q: Array = []
	var tex := {}

var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("KNIGHT_PIXEL_SPLIT FAIL ", what)

func _ready() -> void:
	var g := GameProbe.new()
	var k = Knight.new(g)
	k.alive = true
	var hit: int = int(A.enemy_redraw("e_donqm_thrust").event_frames[0])
	for row in [["idle", 0.0, 0.0, "e_donqm"], ["idle", 50.0, 0.0, "e_donqm_move"], ["walk", 110.0, 0.0, "e_donqm_move"], ["wind", 0.0, 0.1, "e_donqm_thrust"],
			["charge", 700.0, 0.2, "e_donqm_thrust"], ["stab", 0.0, 0.1, "e_donqm_thrust"], ["retreat", 0.0, 0.0, "e_donqm_kneel"], ["retreat", 90.0, 0.0, "e_donqm_move"]]:
		k.state = row[0]
		k.mv = row[1]
		k.st = row[2]
		k.retreat_t = 2.0
		var o: Dictionary = k.pose_now()
		ok(o.name == row[3], "%s mv=%s → %s（要 %s）" % [row[0], row[1], o.name, row[3]])
		ok(int(o.frame) < int(o.frames), "%s 的帧号超出" % row[0])
	k.mv = 0.0
	k.state = "wind"
	k.st = Knight.CHARGE_WIND - 0.02
	ok(k.pose_now().frame < hit, "蓄力还没完，枪就递出去了")
	k.state = "charge"
	k.st = 0.0
	ok(k.pose_now().frame == hit, "冲出去那一刻枪没有递到头")
	k.state = "stab"
	k.st = Knight.STAB_HIT_T - 0.02
	ok(k.pose_now().frame < hit, "刺的判定还没到，枪就递出去了")
	k.st = Knight.STAB_HIT_T
	ok(k.pose_now().frame == hit, "刺中那一刻枪没有递到头")
	# 倒下：佝着沉下去，沉完就不画了
	k.alive = false
	k.gone = "fall"
	k.leave_t = g.t
	ok(k.leaving() and k.pose_now().name == "e_donqm_kneel" and k._sunk() == 0.0, "倒下的头一刻")
	g.t += 0.54
	ok(k.leaving() and k._sunk() == 1.0, "倒下以后没沉完就消失")
	g.t += 0.02
	ok(not k.leaving(), "沉完了还在画")
	# 精英：冲刺读蓄力 / 冲刺计时，掷枪读预警
	var e := {"id": 1, "type": "knight", "tex": "e_donqe", "dash_w": 0.3, "dash_w0": 0.6, "dash_t": 0.0, "dash_dur": 0.5, "dash_dir": Vector2.LEFT}
	var dh: int = int(A.enemy_redraw("e_donqe_dash").event_frames[0])
	var w: Dictionary = BossPose.rider(g, e)
	ok(w.name == "e_donqe_dash" and w.frame < dh and w.flip, "精英蓄力")
	e.dash_w = 0.0
	e.dash_t = 0.5
	ok(BossPose.rider(g, e).frame == dh, "精英冲出去那一刻不在出手帧")
	e.dash_t = 0.0
	g.warns = [{"owner": e, "act": "shot", "dur": 0.85, "t": 0.4, "ang": 0.0, "done": false}]
	w = BossPose.rider(g, e)
	ok(w.name == "e_donqe_throw" and not w.flip, "精英掷枪")
	g.warns = []
	ok(BossPose.rider(g, e).is_empty(), "没出招时该照常走路")
	# 图都在、老图不再读
	for n in ["e_donqm", "e_donqm_move", "e_donqm_thrust", "e_donqm_kneel", "e_donqm_wound", "e_donqe", "e_donqe_move", "e_donqe_dash", "e_donqe_throw", "e_donqe_wound", "e_donqe_death"]:
		var tx: Texture2D = A.tex(n)
		var fs: Array = A.enemy_pixel_spec(n).get("frame_size", [0, 0])
		ok(tx != null and Vector2(tx.get_size()) * 2.0 / A.hires_of(tx) == Vector2(float(fs[0]) * A.enemy_frames(n, 0), fs[1]), "%s 的图 %s 和登记的 %d 帧 × %s 对不上" % [n, tx.get_size() if tx != null else "缺", A.enemy_frames(n, 0), fs])
	ok(str(D.ENEMIES.knight.tex) == "e_donqe" and not A.BASE_TEX.any(func(n): return str(n).begins_with("e_knight")), "还在读老图")
	# 换图不动战斗
	ok(Knight.CHARGE_WIND == 0.3 and Knight.CHARGE_T == 0.42 and Knight.STAB_T == 0.4 and Knight.STAB_HIT_T == 0.2 and Knight.R == 17.0, "战斗数值变了")
	k.g = null
	print("KNIGHT_PIXEL_SPLIT_OK" if bad == 0 else "KNIGHT_PIXEL_SPLIT failures=%d" % bad)
	Sfx.set_process(false)
	get_tree().quit(1 if bad else 0)

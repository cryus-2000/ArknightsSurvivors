extends Node
## 危机合约界面全流程演示录帧（docs/425 §10，12-09 审片用）：--ccflow（配 --fixed-fps 30 --ccopen --shotdir=…）。
## 标题开场 → 焦点移到左侧「危机合约」警示行（悬停：暗红扫满）→ Enter（白闪 + 三角格转场）→ 主页入场 → Enter 进条目板 →
## 逐格点级（弹出 / 同条目换级横滑 / 跨条目互斥降级抖动 / 取消）→ 出发（不 arm、不写存档，直接进选队长页）→ 结算（示例结果，跳过局内）→ Esc 回通道主页（排行进场）。
## 每个渲染帧存 rec_<帧>.png 到 --shotdir，结束打印 CCFLOW end frames=N 后退出。只在开发版由 title._ready 挂上；不写存档（不按「开始行动」）。
const CD = preload("res://scripts/screens/contract_data.gd")

var title: Node
var frame := 0
var dir := ""
var _done := {}

## [秒, 动作, 参数]
const STEPS := [
	[3.2, "sel", 12],
	[4.8, "key", KEY_ENTER],
	[7.4, "key", KEY_ENTER],
	[8.5, "tog", ["active", 1]],
	[9.1, "tog", ["active", 2]],
	[9.7, "tog", ["erosion", 2]],
	[10.3, "tog", ["boss_hp", 3]],
	[11.0, "tog", ["hunt", 1]],
	[11.8, "tog", ["spec", 1]],
	[12.4, "tog", ["active", 3]],
	[13.0, "tog", ["stim", 2]],
	[13.6, "tog", ["erosion", 2]],
	[14.6, "go", null],
	[17.4, "res", null],
	[21.8, "key", KEY_ESCAPE],
	[24.6, "end", null],
]
## --ccflow=entry：只录标题页合约入口（静止微动 → 6.5 秒选中看悬停），9.6 秒结束
const STEPS_ENTRY := [
	[6.5, "sel", 12],
	[9.6, "end", null],
]
## --ccflow=nav（12-15）：只录通道内进出转场——标题 → 主页（三角格铺开）→ 进入合约 → 条目板（铺开）→ 返回主页（收拢）→ 返回标题（收拢）
const STEPS_NAV := [
	[3.0, "sel", 12],
	[3.4, "key", KEY_ENTER],
	[5.6, "key", KEY_ENTER],
	[7.3, "key", KEY_ESCAPE],
	[9.2, "key", KEY_ESCAPE],
	[10.6, "end", null],
]
var steps: Array = STEPS


func _ready() -> void:
	for a in Cfg.dev_args():
		if a.begins_with("--shotdir="):
			dir = a.substr(10)
		elif a == "--ccflow=entry":
			steps = STEPS_ENTRY
		elif a == "--ccflow=nav":
			steps = STEPS_NAV
	process_priority = 1000   # 在标题 / 合约界面都画完之后存帧


func _process(_dt: float) -> void:
	var now := frame / 30.0
	for i in steps.size():
		var s: Array = steps[i]
		if _done.has(i) or now < float(s[0]):
			continue
		_done[i] = true
		_act(str(s[1]), s[2])
	if dir != "":
		get_viewport().get_texture().get_image().save_png(dir + "/rec_%05d.png" % frame)
	frame += 1


func _act(what: String, arg) -> void:
	var cc: Control = title.contract_ui
	match what:
		"key":
			for down in [true, false]:
				var e := InputEventKey.new()
				e.keycode = int(arg)
				e.physical_keycode = int(arg)
				e.pressed = down
				Input.parse_input_event(e)
		"sel":
			title.sel = int(arg)
		"tog":
			cc._toggle(str(arg[0]), int(arg[1]))
		"go":   # 出发：同「开始行动」的画面走向（关合约层 → 标题页选队长），但不 Contract.arm（录像不写存档）
			Sfx.play("ui_ok")
			cc.visible = false
			title._contract_captain()
		"res":   # 跳过局内：用条目板当前组合拼一份示例结果（此前最高 = --ccrec 的等级，高过它 → 新纪录）；回主页时显示新纪录与上次合约
			var r: Dictionary = title._cc_demo_result()
			var hb: Array = cc._hub_best()
			r["pick"] = cc.pick.duplicate()
			r["lv"] = CD.total(cc.theme_id, cc.pick)
			r["prev"] = int(hb[0])
			r["prev_t"] = float(hb[3])
			cc.dev_best = [int(r.lv), str(r.cid), "2026-12-09", float(r.t)]
			cc.dev_last = cc.pick.duplicate()
			title.transition.switch_tri(title.size * 0.5, func(): cc.open("res", r))
		"end":
			print("CCFLOW end frames=%d" % frame)
			get_tree().quit()

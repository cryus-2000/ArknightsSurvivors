extends RefCounted
## 一局结束时的局外结算（docs/126 C1，10-22 由 game._process 原样搬出）：进入胜 / 负那一帧调一次（演练局不调）。
## 寻访凭证（Roster）、生机细胞（Meta）、各档最佳成绩（倒下这里记，通关的在 victory_flow.record_win 记）、B站云存档上传。不碰 g.rng

const Roster = preload("res://scripts/core/roster.gd")
const Meta = preload("res://scripts/core/meta.gd")
const Medals = preload("res://scripts/core/medals.gd")


static func settle(g) -> void:
	# 每局只结算一次（防守：状态机若从胜 / 负切出去再切回来，不会重复发凭证 / 细胞）
	if g.get_meta("run_settled", false):
		return
	g.set_meta("run_settled", true)
	var won: bool = g.state == g.S.WIN
	Roster.on_run_end(g, won)   # 干员解锁：发寻访凭证（docs/109 §12；不碰 g.rng）
	var cc: bool = int(g.get("contract_lv")) >= 0
	if not cc:
		Meta.on_run_end(g, won)   # 局外成长：记生机细胞（docs/109 §3.1）；危机合约局只给荣誉、不给细胞（docs/425 §11.6）
	preload("res://scripts/core/contract.gd").finish(g, won)   # 危机合约：记结果给结算屏，通关记纪录 / 交排行榜
	Medals.on_run_end(g)   # 蚀刻章：补判并写盘（只读记录）
	if not cc and g.state == g.S.DEAD and g.mode == g.Mode.PLAY and g.preset >= 0 and g.demo_op == "" and not Cfg.practice_active:
		Cfg.note_diff_best(g.preset, false, g.t)
	Cloud.flush("run_end")   # B站云存档：一局结算时上传（只在 B站环境生效，docs/89）

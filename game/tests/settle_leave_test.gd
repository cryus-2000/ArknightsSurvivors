extends Node
## 结算页点「返回主界面」（12-28 用户「点击返回主界面会直接关闭游戏」）：按钮在 game._process 里执行，当场切场景后这一帧剩下的画面更新
## 拿不到视口——开发版报 SCRIPT ERROR，打包版对空对象调用直接崩。这里真的走一遍：对局 → 放弃 → 结算 → 按钮 → 主界面；
## 过程中任何 SCRIPT ERROR 都由 tools/check.py 判失败。

var bad := 0


func _ready() -> void:
	if name != "LeaveWatch":   # 自己会随场景切换被放掉：另挂一个到根节点上看全程
		var w: Node = get_script().new()
		w.name = "LeaveWatch"
		get_tree().root.add_child.call_deferred(w)
		return
	for act in ["title", "meta"]:
		await _once(act)
	print("SETTLE LEAVE failures=%d" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _once(act: String) -> void:
	get_tree().change_scene_to_file("res://game.tscn")
	await _frames(12)
	var g = get_tree().current_scene
	if g == null or not ("settlement" in g):
		_ck(false, "没进到对局")
		return
	g.abandoned = true
	g.state = g.S.DEAD
	await _frames(30)
	g.settlement._press(act)
	for i in 120:
		await get_tree().process_frame
		var c = get_tree().current_scene
		if c != null and c.scene_file_path == "res://main.tscn":
			break
	var cur = get_tree().current_scene
	_ck(cur != null and cur.scene_file_path == "res://main.tscn", "%s：要回到主界面（现在是 %s）" % [act, cur.scene_file_path if cur != null else "空"])
	await _frames(20)


func _ck(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("SETTLE LEAVE 不对：", what)

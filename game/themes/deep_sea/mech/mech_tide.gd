extends "res://scripts/core/theme_mechanic.gd"
## 水月主题 · 接潮三只的画面（docs/448 §24）：只把 tide_canon.gd 挂到世界绘制的两层上，不碰玩法。
## 旋钮 boss/tide_canon（缺省 1；0 = 旧画法、旧造型）

const Canon = preload("res://themes/deep_sea/mech/tide_canon.gd")

var g
var canon


func _init(game) -> void:
	g = game
	canon = Canon.new(game)


func _es() -> Array:
	var es: Array = []
	for b in g.bosses:
		if not b.dead and Canon._mine(b):
			es.append(b)
	return es


func draw_ground(w) -> void:
	if not Canon.on():
		return
	var es := _es()
	if es.is_empty() and not canon.busy():
		return
	canon.ground(w, es, g.t)
	canon.mid(w, es, g.t)


func draw_front(w) -> void:
	if not Canon.on():
		return
	var es := _es()
	if es.is_empty() and not canon.busy():
		return
	canon.front(w, es, g.t)

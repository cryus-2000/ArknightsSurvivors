extends "res://scripts/core/theme_mechanic.gd"
## 水月主题 · 最后的骑士的画面（docs/448 §17）：只把 knight_canon.gd 挂到世界绘制的两层上，不碰玩法。
## 旋钮 boss/knight_canon（缺省 1；0 = 旧画法和旧的骑马造型）

const Canon = preload("res://themes/deep_sea/mech/knight_canon.gd")

var g
var canon


func _init(game) -> void:
	g = game
	canon = Canon.new(game)


func _es() -> Array:
	var es: Array = []
	for b in g.bosses:
		if str(b.type) == "knight_boss" and not b.dead and not b.get("friendly", false):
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

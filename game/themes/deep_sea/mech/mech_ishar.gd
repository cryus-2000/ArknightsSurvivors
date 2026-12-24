extends "res://scripts/core/theme_mechanic.gd"
## 水月主题 · 伊莎玛拉的画面（docs/448 §18）：只把 ishar_canon.gd 挂到世界绘制的两层上，不碰玩法。
## 旋钮 boss/ishar_canon（缺省 1；0 = 旧画法和旧造型）

const Canon = preload("res://themes/deep_sea/mech/ishar_canon.gd")

var g
var canon


func _init(game) -> void:
	g = game
	canon = Canon.new(game)


func _es() -> Array:
	var es: Array = []
	for b in g.bosses:
		if str(b.type) == "ishar" and not b.dead and (int(b.phase) == 1 or not b.get("friendly", false)):   # 人形可能标着友方（boss/ishar_p1_hit = 0），照样画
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

extends "res://scripts/core/theme_mechanic.gd"
## 水月主题 · 最后的骑士的画面（docs/448 §17）：只把 knight_canon.gd 挂到世界绘制的两层上，不碰玩法。
## 跟着走的「猎潮的骑士」和他倒下后回来的精英也归这里（12-28）：同一套水和冰，小一圈。
## 旋钮 boss/knight_canon（缺省 1；0 = 终局那只用旧画法和旧的骑马造型，另外两位不画水）

const Canon = preload("res://themes/deep_sea/mech/knight_canon.gd")
const D = preload("res://scripts/data.gd")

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
	if not D.ENEMIES.get("knight", {}).get("no_spawn", true):   # 同伴倒下过才会有这只精英，平时不去翻整张敌人表
		for e in g.enemies:
			if e.type == "knight" and not e.dead:
				es.append(e)
	return es


## 没有要画的：一路上骑士只是跟着走时不花功夫
func _idle(es: Array) -> bool:
	return es.is_empty() and not canon.busy() and g.knight.cues.is_empty() and g.knight.state not in ["wind", "charge"] and canon.mate.is_empty()


func draw_ground(w) -> void:
	if not Canon.on():
		return
	var es := _es()
	if _idle(es):
		return
	canon.ground(w, es, g.t)
	canon.mid(w, es, g.t)


func draw_front(w) -> void:
	if not Canon.on():
		return
	var es := _es()
	if _idle(es):
		return
	canon.front(w, es, g.t)

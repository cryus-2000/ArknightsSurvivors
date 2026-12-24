extends Node
## 小怪死亡碎块（render/death_bits.gd，docs/453 §8）：碎、落地、收掉、上限、终结技催碎；Boss 不碎。
##   godot --headless --path game res://tests/death_bits_test.tscn      全部通过时打印 "DEATH BITS failures=0"
const Bits = preload("res://scripts/render/death_bits.gd")

class Canvas:
	var n := 0
	var low := -1.0e9
	var texs := {}
	func draw_texture_rect_region(tx, rect: Rect2, src: Rect2, _col, turn := false) -> void:
		n += 1
		texs[tx] = true
		low = maxf(low, rect.position.y + absf(rect.size.x if turn else rect.size.y))
		if src.size.y < 1.0 or src.size.x < 1.0:
			low = 1.0e9

class Vfx:
	func int_scale(s: float) -> float:
		return s

class Run:
	var t := 10.0
	var PX := 2.0
	var tex := {}
	var draw_off := Vector2.ZERO
	var vfx := Vfx.new()
	var wcv := Canvas.new()

var failures := 0


func ok(b: bool, s: String) -> void:
	if not b:
		failures += 1
		print("FAIL ", s)


func shown(b, g) -> int:
	g.wcv.n = 0
	b.draw()
	return g.wcv.n


func _ready() -> void:
	var g := Run.new()
	g.tex["e_sami_husk_death"] = true
	var b := Bits.new()
	b.setup(g)
	ok(b.on and b.has("e_sami_husk_death") and b.has("e_slider_death"), "两个主题的小怪都有碎块")
	ok(not b.has("e_sami_khan_death") and not b.has("e_paranoia_death"), "Boss 不碎")
	var e := {"id": 7, "tex": "e_sami_husk", "type": "sami_husk", "pos": Vector2(100, 100), "r": 12.0, "kb": Vector2(200, 0), "fx": 1.0}
	b.burst(e, "e_sami_husk_death", Vector2(100, 112), 2.0, false)
	var full: int = shown(b, g)
	ok(full >= 3 and full <= 7, "一只碎成 3–7 块（%d）" % full)
	ok(g.wcv.texs.size() == 1, "同一张图集，一批画完")
	var x0: float = 0.0
	for i in 60:   # 逐步往后走：不钻到地底下，半秒多一点收干净
		g.t += 0.02
		b.draw()
	ok(g.wcv.low < 100.0 + 12.0 * 0.8 + 3.0 + 12.0, "落在脚底附近，不往下掉（%.1f）" % g.wcv.low)
	ok(shown(b, g) == 0 and b._q.is_empty(), "1.2 秒后收干净")
	g.t = 20.0
	b.burst(e, "e_sami_husk_death", Vector2(100, 112), 2.0, false)
	g.t = 20.95
	ok(shown(b, g) == 0, "一秒内收掉")
	for i in 60:
		e.id = 100 + i
		b.burst(e, "e_sami_husk_death", Vector2(100, 112), 2.0, i % 2 == 0)
	ok(b._q.size() <= Bits.CAP, "同屏不超过上限（%d）" % b._q.size())
	b.clear()
	var f := {"life": 0.3, "max": 0.3, "shatter": {}}
	b.watch(e, f)
	b.hurry(e)
	ok(f.life <= 0.02 and f.shatter.has("hard") and b._q.is_empty(), "终结技打死的：倒地动作马上碎，不叠第二份")
	b.burst(e, "e_sami_husk_death", Vector2(100, 112), 2.0, false, true)
	ok(not b._body.has(e.id), "碎过就不再记着")
	b.clear()
	e["draw_k"] = 1.0
	b.hurry(e)
	ok(b._q.size() == 3, "已经碎过的补三块（%d）" % b._q.size())
	b.clear()
	print("DEATH BITS failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)

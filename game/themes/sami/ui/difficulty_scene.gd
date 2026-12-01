extends RefCounted
## 萨米选难度页的剖面画：冰湖剖面（11-25 用户定方向 B；GCP Gemini 出图，tools/sami_title_bake.py difficulty_scene 像素化，调色板与标题页统一）。
## 与水月 difficulty_ocean.gd 同一接口：在 282 × 160 美术像素格里画（difficulty_screen 已经按 ×2 缩放好），
## 三档深度对应三层：常规 = 湖冰、高压 = 冰下冷水、深潮 = 湖底石层。画面静止，只有零星落雪（不取随机数，减少动态效果时不动）。

const TEX := "res://themes/sami/ui/difficulty_lake.png"
const DEPTH_Y := [66.0, 98.0, 126.0]        # 三档深度线的 y（湖冰中部 / 冷水中部 / 湖底石层）
const SURFACE_Y := 56                        # 冰面（落雪只在它上面）
var _tex: Texture2D


## 页面上的两处说明文字（水月是「海域剖面」「海面 / 深水 / 海渊」）
func labels() -> Array:
	return ["冰湖剖面", ["湖冰 / ICE", "冷水 / COLD WATER", "湖底 / LAKEBED"]]


func draw(c: CanvasItem, tier: int, depth: float, tm: float, change: float, color: Color) -> void:
	if _tex == null:
		_tex = load(TEX)
	c.draw_texture(_tex, Vector2.ZERO)
	# 零星落雪：冰面以上，慢慢斜落
	for j in 14:
		var x := fposmod(float((j * 53) % 282) + tm * (2.0 + float(j % 3)), 282.0)
		var y := fposmod(float((j * 29) % SURFACE_Y) + tm * (5.0 + float(j % 4)), float(SURFACE_Y))
		c.draw_rect(Rect2(floorf(x), floorf(y), 1, 1), Color(0.86, 0.9, 0.94, 0.7))
	# 深度线与标记：随选中档位在三层之间滑动（depth 是 0–2 的过渡值）
	var i0 := clampi(int(floorf(depth)), 0, 2)
	var i1 := mini(i0 + 1, 2)
	var py := roundf(lerpf(DEPTH_Y[i0], DEPTH_Y[i1], depth - float(i0)))
	var px := roundf(66.0 + depth * 84.0)
	c.draw_rect(Rect2(0, py, 282, 1), color)
	c.draw_rect(Rect2(px - 5, py - 5, 11, 11), Color("101924"))
	c.draw_rect(Rect2(px - 5, py - 5, 11, 11), color, false, 1)
	c.draw_rect(Rect2(px - 1, py - 1, 3, 3), color)
	if change < 1.0:
		c.draw_rect(Rect2(floorf(change * 282.0), 0, 1, 160), Color("6f8496"))

extends RefCounted
## 萨米文字（鹰角官方字体 FarNorthRunes，用户 11-25 批准进包；署名见 themes/sami/data/credits_extra.json 与 fonts/FarNorthRunes_NOTICE.txt）。
## 字体只截取了 A–Z（萨米文字是拉丁字母一一替换的字母表，PRTS「泰拉文字 · 萨米文字」）；小写一律转大写再画。
## 只写原作里查得到的串（docs/397 §8.6）：密文宣告分组头「布局」旁 KVAMA、「本因」旁 AESTAR。查不到的地方不放。

const FONT := preload("res://themes/sami/fonts/far_north_runes_heavy.ttf")
const HEAD := {"layout": "KVAMA", "cause": "AESTAR"}


## 画一串萨米文字（pos = 基线左端），返回宽度
static func draw(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color) -> float:
	var t := s.to_upper()
	ci.draw_string(FONT, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

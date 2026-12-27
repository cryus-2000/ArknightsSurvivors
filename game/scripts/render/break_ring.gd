extends RefCounted
## 最终 Boss 破绽的画面提示（用户 10-28「最终 Boss 的破绽字都不要」）：脚下一圈慢呼吸的金色地面环 + 剩余时间弧（满 → 空）。
## 四只最终 Boss（spawner.is_final_boss_type）共用一套；boss/break_text_final 1 = 恢复「破绽」字时也照画。纯画面，不碰随机数。
## 萨米主题：boss_beam.draw_top 调用（顶层，金沙带）。水月四只：boss_beam.draw_ground 调用，铺在脚下、身子压着它；大小跟着身体的宽度走，
## 0.25 秒从脚心张开、末尾 0.3 秒收掉（原来压在身上，骑马时小小一圈扣在马肚子上；一帧冒出来一帧没）


const GOLD := Color(1.0, 0.85, 0.45)
const WIDE := {"e_donq_ride": 2.25, "e_skad_t": 2.5}   # 身子比判定宽得多的：圈的半径 ÷ 判定半径（缺省 1.6）


static func draw(g, ground := false) -> void:
	for e in g.bosses:
		if e.dead or float(e.get("break_t", 0.0)) <= 0.0 or not g.spawner.is_final_boss_type(str(e.type)):
			continue
		var bt: float = float(e.break_t)
		var frac: float = clampf(bt / maxf(0.1, float(e.get("brk_len", bt))), 0.0, 1.0)
		var sfx = g.mech("fx")
		var sand: bool = sfx != null and sfx.has_method("break_ring")
		if sand == ground:
			continue
		if sand:
			sfx.break_ring(e, frac)   # 萨米主题：连续金沙带（themes/sami/mech/mech_fx.gd，docs/401 §18.2）
			continue
		var since: float = float(e.get("brk_len", bt)) - bt
		var k: float = clampf(minf(since / 0.25, bt / 0.3), 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)
		var r: float = (float(e.r) * float(WIDE.get(str(e.tex), 1.6)) + 3.0 * sin(g.t * 3.0)) * k
		if r < 2.0:
			continue
		g.wcv.draw_set_transform(e.pos + Vector2(0.0, float(e.r) * 0.8), 0.0, Vector2(1.0, g.world.ground_y()))
		g.wcv.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(0, 0, 0, 0.45), 7.0)
		g.wcv.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(GOLD.r, GOLD.g, GOLD.b, 0.3), 4.0)
		g.wcv.draw_arc(Vector2.ZERO, r, -PI / 2.0, -PI / 2.0 + TAU * frac, 48, Color(GOLD.r, GOLD.g, GOLD.b, 1.0), 3.5)
		g.wcv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

extends RefCounted
## Boss 每招对应的原作动作：取帧（docs/448 §9.3；用户 12-23：可汗冲锋要有起手 / 指挥动作，所有 Boss 的招式都要注意这种细节）。
## 招式脚本用 sami_boss.pose(e, rel, act, x) 写 e.sfx_pose（纯画面字段），这里按 act 找帧条 <tex>_<act>，或 <tex>_<act>_begin / _loop / _end 三段接起来，
## 让出手帧正好落在 rel。帧条由 tools/spine_px_pose.py 从原作骨骼取样，登记在主题 enemy_redraw.json：
##   sample_times 每帧起始秒、event_frames 出手帧（没有 = 整条放完那一刻出手）、duration 总长
##   wait [i, j]：预警比动作长，多出来的时间停在第 i–j 帧循环（举着刀等）；三段式就是 _loop
##   hold [i, j]：出手后要多撑一会儿，停在第 i–j 帧循环（刀指着前方）
## sfx_pose 可选键：hold = 在 hold 段停几秒、fx = 脸朝哪边（±1）、again = 上一拍的出手时刻（同一个动作还举着，接着打下一拍，不从头举）
const A = preload("res://scripts/art.gd")

static var _lines := {}   # <tex>_<act> → 时间表；{} = 没有这段动作


## 时间表：f = [[帧条名, 帧数, 帧号, 起始秒], …]，at = 出手秒，keep = 出手帧占几秒，dur = 总长，w / h = wait / hold 段 [起, 止]（秒）
static func line(base: String) -> Dictionary:
	if _lines.has(base):
		return _lines[base]
	var o := {"f": [], "at": -1.0, "keep": 0.1, "dur": 0.0, "w": Vector2.ZERO, "h": Vector2.ZERO}
	for part in ([base] if not A.enemy_redraw(base).is_empty() else [base + "_begin", base + "_loop", base + "_end"]):
		var rd: Dictionary = A.enemy_redraw(part)
		if rd.is_empty():
			continue
		var t0: float = o.dur
		var ts: Array = rd.sample_times + [rd.duration]
		for i in int(rd.frames):
			o.f.append([part, int(rd.frames), i, t0 + float(ts[i])])
		if str(part).ends_with("_loop"):
			o.w = Vector2(t0, t0 + float(rd.duration))
		for q in [["wait", "w"], ["hold", "h"]]:
			if rd.has(q[0]):
				o[q[1]] = Vector2(t0 + float(ts[int(rd[q[0]][0])]), t0 + float(ts[int(rd[q[0]][1]) + 1]))
		var ev: Array = rd.get("event_frames", [])
		if not ev.is_empty():
			o.at = t0 + float(ts[int(ev[0])])
			o.keep = float(ts[int(ev[0]) + 1]) - float(ts[int(ev[0])])
		o.dur = t0 + float(rd.duration)
	if float(o.at) < 0.0:
		o.at = o.dur
	_lines[base] = {} if o.f.is_empty() else o
	return _lines[base]


## 现在画哪一帧：{name, frames, frame[, flip]}；放完了返回 {}
static func pick(l: Dictionary, sp: Dictionary, now: float) -> Dictionary:
	var rel: float = float(sp.rel)
	var at: float
	if now < rel:
		var w: Vector2 = l.w
		var wl: float = w.y - w.x
		var wind: float = maxf(0.01, rel - float(sp.t0))
		var el: float = now - float(sp.t0)
		if sp.has("again"):
			el = w.x + el   # 手还举着：从等的那一段接上
			wind += w.x
		var net: float = float(l.at) - wl   # 抽掉 wait 段的动作长
		if sp.has("again") and now < float(sp.again) + float(l.keep):
			at = float(l.at)
		elif wind < net:   # 预警比动作短：整段压快
			at = el * net / wind
			at += wl if at >= w.x else 0.0
		elif el < w.x:
			at = el
		elif el < w.x + wind - net:
			at = w.x + (fmod(el - w.x, wl) if wl > 0.0 else 0.0)
		else:
			at = el - (wind - net) + wl
	else:
		var h: Vector2 = l.h
		at = float(l.at) + now - rel
		if h.y > h.x and at >= h.x:
			var stay: float = float(sp.get("hold", h.y - h.x))
			at = h.x + fmod(at - h.x, h.y - h.x) if at < h.x + stay else at - stay + h.y - h.x
		if at >= float(l.dur):
			return {}
	var k: Array = l.f[0]
	for q in l.f:
		if float(q[3]) > at + 0.0001:
			break
		k = q
	var o := {"name": k[0], "frames": k[1], "frame": k[2]}
	if sp.has("fx"):
		o["flip"] = float(sp.fx) < 0.0
	return o


## 这只 Boss 登记过的动作帧条（开场分帧预读用）
static func strips(tex: String) -> Array:
	A.enemy_redraw(tex)   # 确保表读进来
	return A._redraw.keys().filter(func(k): return str(k).begins_with(tex + "_") and A._redraw[k] is Dictionary and A._redraw[k].get("act", false))

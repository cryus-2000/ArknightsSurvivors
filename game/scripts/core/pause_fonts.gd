## 暂停时清字形缓存（12-02，docs/50 §47 方案 B）：手机网页在暂停类画面（升级选卡 / 暂停菜单 / 商店 / 属性）打开时清一次字形缓存，
## 暂停期间按每帧预算把各字号的数字和常用符号分帧补回。重新画字的成本落在暂停画面里，回到对局时伤害数字、计时等已经在缓存，不卡。
## 暂停画面里的 HUD 本身照常在画，它用到的字会自然补回。
## 开关：web/pause_font_clear（缺省 1，只在手机网页生效；--bal=web/pause_font_clear=0 退回）；--pausefontclear 任何平台都开（测量用）。
## 两次清至少隔 web/pause_font_gap 秒（缺省 60）：前期升级很密，每次都清只会反复重画字。
## 测量：有开发参数时每次暂停结束后打印 PF PAUSEFONT（暂停画面里最长一帧、回到对局 1 秒内最长一帧），不清时也打印，当对照。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const WARM_CHARS := "0123456789+-.%/:×x"
const WARM_US := 3000   # 每帧预热预算（微秒）
const RESUME_MS := 1000.0

var _on := -1
var _meas := false
var _prev_paused := false
var _last_clear_ms := -10000000
var _warm: Array = []   # [FontFile, cache_index, size(Vector2i), glyph]
var _t_prev := 0
var _kind := ""   # 上一帧属于哪一段："pause" / "resume" / ""（帧间隔量的是上一帧的工作，包括它的绘制）
var _resume_ms := 0.0
var _open_max := 0.0
var _resume_max := 0.0
var _frames := 0
var _cleared := false
var _clear_ms := 0.0
var _warm_n := 0
var _t_open := 0.0
var _warm_left_at_resume := 0


func _enabled() -> bool:
	if Cfg.dev_args().has("--pausefontclear"):
		return true
	return Cfg.mobile_web() and Bal.v("web/pause_font_clear", 1.0) > 0.0


func step(g) -> void:
	if _on < 0:
		_on = 1 if _enabled() else 0
		_meas = not Cfg.dev_args().is_empty()
	var now := Time.get_ticks_usec()
	var dt: float = (now - _t_prev) / 1000.0 if _t_prev > 0 else 0.0
	_t_prev = now
	var st: int = g.state
	var paused: bool = st == g.S.CHOICE or st == g.S.PAUSE or st == g.S.SHOP or st == g.S.STATS
	if _meas:
		_measure(g, dt, paused)
	if paused and not _prev_paused:
		_on_open(g)
	elif not paused and _prev_paused:
		_warm.clear()   # 没补完的不追：回到对局按需栅格化
	_prev_paused = paused
	if paused and not _warm.is_empty():
		var t0 := Time.get_ticks_usec()
		while not _warm.is_empty() and Time.get_ticks_usec() - t0 < WARM_US:
			var w: Array = _warm.pop_back()
			(w[0] as FontFile).render_glyph(w[1], w[2], w[3])


func _on_open(g) -> void:
	_cleared = false
	_clear_ms = 0.0
	_warm_n = 0
	_t_open = float(g.t) if "t" in g else 0.0
	if _on != 1 or Time.get_ticks_msec() - _last_clear_ms < int(Bal.v("web/pause_font_gap", 60.0) * 1000.0):
		return
	_last_clear_ms = Time.get_ticks_msec()
	var c0 := Time.get_ticks_usec()
	# 清之前记下各字体用过的字号，清完只补这些字号的数字和常用符号（字形号与字号无关，按字体取一次）
	var plan: Array = []
	for fp in Cfg.FONT_PATHS:
		var ff = load(fp)
		if not ff is FontFile:
			continue
		var sizes: Array = []
		for ci in ff.get_cache_count():
			for sz in ff.get_size_cache_list(ci):
				sizes.append([ci, sz])
		if sizes.is_empty():
			continue
		var glyphs: Array = []
		for i in WARM_CHARS.length():
			var gi: int = ff.get_glyph_index(sizes[0][1].x, WARM_CHARS.unicode_at(i), 0)
			if gi != 0:
				glyphs.append(gi)
		plan.append([ff, sizes, glyphs])
	Cfg.slim_fonts(true)
	_warm.clear()
	for p in plan:
		for s in p[1]:
			for gi in p[2]:
				_warm.append([p[0], s[0], s[1], gi])
	_warm.reverse()   # pop_back 从前往后补：先补主字体
	_warm_n = _warm.size()
	_cleared = true
	_clear_ms = (Time.get_ticks_usec() - c0) / 1000.0
	if g.get("perf_rep") != null:
		g.perf_rep.tag("清字形")


func _measure(g, dt: float, paused: bool) -> void:
	if _kind == "pause":
		_open_max = maxf(_open_max, dt)
		_frames += 1
	elif _kind == "resume":
		_resume_max = maxf(_resume_max, dt)
		_resume_ms += dt
	if paused:
		if not _prev_paused:
			_open_max = 0.0
			_frames = 0
		_kind = "pause"
	elif _prev_paused:
		_kind = "resume"
		_resume_ms = 0.0
		_resume_max = 0.0
	elif _kind == "resume" and _resume_ms >= RESUME_MS:
		_kind = ""
		print("PF PAUSEFONT t=%.0f cleared=%d clear_ms=%.1f warm=%d warm_left=%d pause_frames=%d open_max_ms=%.1f resume_max_ms=%.1f" % [
			_t_open, 1 if _cleared else 0, _clear_ms, _warm_n, _warm_left_at_resume, _frames, _open_max, _resume_max])
	if not paused and _prev_paused:
		_warm_left_at_resume = _warm.size()


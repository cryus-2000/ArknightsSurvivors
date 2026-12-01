## 暂停时清字形缓存（12-02，docs/50 §47 方案 B）：手机网页在暂停类画面（升级选卡 / 暂停菜单 / 商店 / 属性）打开时清一次字形缓存，
## 暂停期间按每帧预算把各字号的数字和常用符号分帧补回。重新画字的成本落在暂停画面里，回到对局时伤害数字、计时等已经在缓存，不卡。
## 暂停画面里的 HUD 本身照常在画，它用到的字会自然补回。
## 补字靠真的画一遍（界面层和世界层各挂一个看不见的画笔节点）：屏上的字按窗口过采样倍数栅格化，FontFile.render_glyph 只补基础字号那份，补了也用不上。
## web/pause_font_warm_all（缺省 0）：1 = 清之前各字号用过的字全部补回（不只数字），测量用
## 开关：web/pause_font_clear（缺省 1，只在手机网页生效；--bal=web/pause_font_clear=0 退回）；--pausefontclear 任何平台都开（测量用）。
## 两次清至少隔 web/pause_font_gap 秒（缺省 60）：前期升级很密，每次都清只会反复重画字。
## 测量：有开发参数时每次暂停结束后打印 PF PAUSEFONT（暂停画面里最长一帧、回到对局 1 秒内最长一帧），不清时也打印，当对照。
extends RefCounted

const Bal = preload("res://scripts/core/balance.gd")
const WARM_CHARS := "0123456789+-.%/:×x"
const RESUME_MS := 1000.0

var _on := -1
var _meas := false
var _prev_paused := false
var _last_clear_ms := -10000000
var _warm: Array = []   # [Font, 字号, 描边, 文字]
var _painters: Array = []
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
		for pn in _painters:
			pn.pos = 0
		_done_n = 0
	_prev_paused = paused
	if paused and not _warm.is_empty():
		for pn in _painters:
			pn.queue_redraw()
	var mn := _warm.size()
	for pn in _painters:
		mn = mini(mn, pn.pos)
	_warm_left_now = _warm.size() - mn


var _warm_left_now := 0


## 看不见的画笔：在画面外用几乎透明的颜色把待补的字画一遍（画字时缺的字形当场栅格化）；两个画笔共用一份队列，各自按每帧预算往下画
class Painter extends Node2D:
	var owner_pf
	var pos := 0
	func _draw() -> void:
		var q: Array = owner_pf._warm
		var t0 := Time.get_ticks_usec()
		var c := Color(1, 1, 1, 0.004)
		while pos < q.size() and Time.get_ticks_usec() - t0 < 2000:
			var w: Array = q[pos]
			pos += 1
			if int(w[2]) > 0:
				draw_string_outline(w[0], Vector2(-6000, -6000), w[3], HORIZONTAL_ALIGNMENT_LEFT, -1, w[1], w[2], c)
			else:
				draw_string(w[0], Vector2(-6000, -6000), w[3], HORIZONTAL_ALIGNMENT_LEFT, -1, w[1], c)
		if pos >= q.size():
			owner_pf._painter_done(self)


func _painter_done(p) -> void:
	p.pos = 0
	_done_n += 1
	if _done_n >= _painters.size():
		_warm.clear()
		_done_n = 0


var _done_n := 0


func _ensure_painters(g) -> void:
	if not _painters.is_empty():
		return
	for parent in [g.get("ui_layer"), g]:
		if parent == null:
			continue
		var p := Painter.new()
		p.owner_pf = self
		p.z_index = -4096
		parent.add_child(p)
		_painters.append(p)


func _on_open(g) -> void:
	_cleared = false
	_clear_ms = 0.0
	_warm_n = 0
	_t_open = float(g.t) if "t" in g else 0.0
	if _on != 1 or Time.get_ticks_msec() - _last_clear_ms < int(Bal.v("web/pause_font_gap", 60.0) * 1000.0):
		return
	_last_clear_ms = Time.get_ticks_msec()
	var c0 := Time.get_ticks_usec()
	# 清之前记下各字体用过的字号（基础字号缓存里有登记），清完把这些字号的数字和常用符号画一遍
	var all: bool = Bal.v("web/pause_font_warm_all", 0.0) > 0.0
	var ts := TextServerManager.get_primary_interface()
	var plan: Array = []
	for fp in Cfg.FONT_PATHS:
		var ff = load(fp)
		if not ff is FontFile or ff.get_cache_count() == 0:
			continue
		for sz in ff.get_size_cache_list(0):
			var txt := WARM_CHARS
			if all:
				txt = ""
				for gi in ff.get_glyph_list(0, sz):
					var ch: int = ts.font_get_char_from_glyph_index(ff.get_rid(), sz.x, gi)
					if ch > 32:
						txt += String.chr(ch)
			var i := 0
			while i < txt.length():
				plan.append([ff, sz.x, sz.y, txt.substr(i, 24)])
				i += 24
	Cfg.slim_fonts(true)
	_ensure_painters(g)
	_warm.clear()
	_warm.append_array(plan)
	for pn in _painters:
		pn.pos = 0
	_done_n = 0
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
		_warm_left_at_resume = _warm_left_now


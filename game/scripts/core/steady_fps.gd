extends RefCounted
## 稳帧（12-31，设置「稳住帧率」，缺省关）：对局里一直看真实帧间隔，连着几秒跟不上现在这档帧率，就降到下一档；这一局只降不升，下一局从头来。
## 为什么：跟不上 60 帧时，屏幕在 60 和 30 之间来回跳，平均帧数不低，看着却一顿一顿的；老老实实少跑几帧、每帧间隔一样，反而顺。
## 只管帧率上限（Engine.max_fps），不动画质、不动同屏数；逻辑按 PlayClock 固定步长，和渲染帧率无关。
## 档位见 settings.gd 的 paced_fps / effective_max_fps。每档都是屏幕刷新率的整除数，Windows 版由引擎按刷新次数等着换屏，
## 每一帧在屏幕上停的时间一样长（tools/engine 的补丁，docs/467 §5、§6）

const BAD_SHARE := 0.15   # 一秒里有这么多帧迟到，这一秒算跟不上（60 帧时 9 帧）
const NEED := 4           # 跟不上的秒数攒到 4 就降；跟得上的一秒减 1，所以偶尔一两秒的大场面不会触发
const LATE_PACED := 1.17  # 桌面：帧率是屏幕刷新率的整除档，准时的帧就是 1 倍；最密的情况（一帧等 3 次刷新）晚一次是 1.33 倍
const LATE_WEB := 1.35    # 网页：不知道屏幕多少赫兹，144 赫兹屏上按 60 帧跑本来就有 1.25 倍的间隔，那不算迟到

static var _run := new()   # 正在打的这一局

var late := LATE_PACED
var _t := 0.0
var _n := 0
var _bad := 0
var _score := 0


func reset() -> void:
	_t = 0.0
	_n = 0
	_bad = 0
	_score = 0


## rd：这一帧的真实间隔（秒）；cap：现在的帧率上限。该降一档时返回 true（同时清零，换档后重新攒）
func feed(rd: float, cap: int) -> bool:
	if cap <= 0 or rd <= 0.0:
		return false
	_t += rd
	_n += 1
	if rd * cap > late:
		_bad += 1
	if _t < 1.0:
		return false
	_score = maxi(0, _score + (1 if _bad >= _n * BAD_SHARE else -1))
	_t = 0.0
	_n = 0
	_bad = 0
	if _score < NEED:
		return false
	_score = 0
	return true


## 对局每帧喂一次（game._auto_quality）；rd：真实帧间隔
static func track(g, rd: float) -> void:
	_run.late = LATE_WEB if OS.has_feature("web") else LATE_PACED
	if not _run.feed(rd, Engine.max_fps) or not Cfg.cut_fps():
		return
	Engine.max_fps = Cfg.effective_max_fps()
	g.perf_rep.tag("稳帧 %d" % Engine.max_fps)
	if not Cfg.dev_args().is_empty():
		print("STEADY cap=%d t=%.1f" % [Engine.max_fps, g.t])


## 离开对局、局内关掉开关：回到原来的帧率上限
static func stop() -> void:
	_run.reset()
	if Cfg.fps_cut > 0:
		Cfg.fps_cut = 0
		if Engine.max_fps > 0:
			Engine.max_fps = Cfg.effective_max_fps()

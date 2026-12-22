extends RefCounted
## 画面用的真实时钟：血条白条 / 进场、指挥范围格淡出、命中火花限频、激光淡出、光学层波光这类「按真实时间走」的画面从这里取时间。
## 平时就是系统时钟。逐像素对照（tools/probes/px_ab.py，--clutterdbg=noparts，docs/449）时换成「本局第几帧 × 1/60 秒」：
## 同种子两次运行逐帧相同，画法改动才能严格比到零差异。只给画面用，玩法不许读真实时间（docs/36）

static var frame := -1   # < 0 = 系统时钟；对照时 run/autotest.gd 每帧写 g.at_frames


static func ms() -> int:
	return Time.get_ticks_msec() if frame < 0 else frame * 1000 / 60


static func us() -> int:
	return Time.get_ticks_usec() if frame < 0 else frame * 1000000 / 60

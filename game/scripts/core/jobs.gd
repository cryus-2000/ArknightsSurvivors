extends RefCounted
## 把一份活分给几个核心一起做（docs/464 §3）。只有带线程的版本（Windows）真的分；网页版没有线程，同一份活在主核心上按次序做完，结果相同。
##
## 分出去的活只许：读游戏数据、算、写自己那一份结果。不许写游戏状态，不许碰节点、贴图、RenderingServer，不许抽随机数（vrng / rng 先在主核心抽好），
## 也不许往共用的缓存表里添东西（要用的格子先在主核心备好）。每份结果按份号放好，主核心等齐了再按份号次序提交，先后和一个核心做时一样。

const Bal = preload("res://scripts/core/balance.gd")

static var _lanes := 0   # 分几份；0 = 还没定，1 = 不分
static var _force := 0   # 测试指定几份


## 这台机器分几份。threads = 这个版本有没有线程；knob = render/jobs（0 关，1 自动，2 以上 = 最多几份）
static func lanes_for(cores: int, threads: bool, knob: int) -> int:
	if not threads or knob <= 0 or cores < 4:   # 双核机器：再分就和系统、声音抢核心了
		return 1
	return clampi(cores / 2, 2, 4) if knob == 1 else clampi(knob, 1, cores - 1)


static func lanes() -> int:
	if _force > 0:
		return _force
	if _lanes == 0:
		_lanes = lanes_for(OS.get_processor_count(), OS.has_feature("threads"), int(Bal.v("render/jobs", 1.0)))
	return _lanes


## 会分成几份：count 件活，每份至少 min_each 件（太碎的话派活的开销比省的还多）
static func parts(count: int, min_each := 32) -> int:
	return clampi(count / maxi(1, min_each), 1, lanes())


## 第 i 份管哪些件：[从, 到)。前面几份多一件，各份差不超过一件
static func span(count: int, n: int, i: int) -> Vector2i:
	var q := count / n
	var r := count % n
	var a := i * q + mini(i, r)
	return Vector2i(a, a + q + (1 if i < r else 0))


## 分头做完才回来。fn(第几份, 从, 到)；主核心自己做第 0 份。返回分了几份
static func each(count: int, fn: Callable, min_each := 32) -> int:
	if count <= 0:
		return 0
	var n := parts(count, min_each)
	if n == 1:
		fn.call(0, 0, count)
		return 1
	var id := WorkerThreadPool.add_group_task(_part.bind(fn, count, n), n - 1, n - 1, true, "jobs")
	var s := span(count, n, 0)
	fn.call(0, s.x, s.y)
	WorkerThreadPool.wait_for_group_task_completion(id)
	return n


static func _part(i: int, fn: Callable, count: int, n: int) -> void:
	var s := span(count, n, i + 1)
	fn.call(i + 1, s.x, s.y)


## 先派出去，主核心接着干别的，要用结果时再 join。fn(第几份)，共 n 份。没有线程就当场做完，返回 -1
static func start(n: int, fn: Callable) -> int:
	if n <= 0:
		return -1
	if lanes() == 1:
		for i in n:
			fn.call(i)
		return -1
	return WorkerThreadPool.add_group_task(fn, n, mini(n, lanes()), true, "jobs")


## 每个 start 都要 join 一次；还没做完就等它做完。
## 派活的对象别在自己的 PREDELETE 里 join：干活的线程可能拿着它最后一个引用，放掉就发生在那个线程上，等于自己等自己。由它的主人来等（boss_bullet_draw）
static func join(id: int) -> void:
	if id >= 0:
		WorkerThreadPool.wait_for_group_task_completion(id)

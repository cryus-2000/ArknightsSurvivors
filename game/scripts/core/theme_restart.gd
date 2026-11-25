extends RefCounted
## 切换主题后重启（docs/416 §2）：主题数据在几十个静态变量里（data.gd 的敌人 / 波次表、各缓存、ThemePack 本身），不做热切换，一律重来一遍。
##   桌面：记下目标主题、存档落盘 → OS.set_restart_on_exit（同一套命令行参数）→ quit，Godot 退出后用同一个 exe 再起；
##   网页（itch）：走手机局间整页重载同一条路（core/run_reload.gd，act = "theme"）：盖底色 → 存档 → 等 IndexedDB 写回 → location.reload，
##   重载回来 resume() 读到 theme 不出发，停在标题页；ThemePack 启动时读存档 [theme] current 进新主题。
## Toy 包只带一个主题，标题页不出现这一项，走不到这里。


static func go(node: Node, tid: String) -> void:
	Cfg.theme_next = tid
	Cfg.save()
	if not Cfg.dev_args().is_empty():
		print("THEME RESTART go %s -> %s" % [Cfg.theme_cur, tid])
	if Cfg.dev_args().has("--themenorestart"):
		return   # 测试：只验证存档写了什么，不真的重启
	if OS.has_feature("web"):
		# 加载器在引擎起来之前就要画启动页 / 重载页：目标主题写进重载标记（本次）和 localStorage sy_theme（以后每次打开），不闪水月（tools/web/loader.js）
		JavaScriptBridge.eval("try{localStorage.setItem('sy_theme', %s)}catch(e){}" % JSON.stringify(tid), true)
		load("res://scripts/core/run_reload.gd").go(node, "theme", {"theme": tid})
		return
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	node.get_tree().quit()

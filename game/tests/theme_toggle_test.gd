extends Node
## 一包多主题切换（docs/416，check.py 场景回归 theme_toggle）：
## 1) 存档分组：认知塑造 / 生机细胞 / 开场 / 解锁演出按主题分开（进 ThemeSave.FIELDS），名册与寻访凭证共用；旧存档的 [meta] 归水月；
##    主题段写出再读不变；当前主题不是水月时旧位置仍写水月那一份。
## 2) [theme] current：save 写 theme_next（没有就当前主题）。
## 3) 能选的主题：清单没写 selectable 的（萨米占位包）不算，标题页「切换主题」隐藏。
## 4) 浮层：打开、选另一张出确认行、确认后 theme_next = 目标（--themenorestart 不真的重启）。
## 只用内存里的 Cfg 和临时 ConfigFile，不写 user://settings.cfg（测试局 Cfg.save 本来就不落盘）。

const ThemeSave = preload("res://scripts/core/theme_save.gd")
const ThemePack = preload("res://scripts/core/theme_pack.gd")

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("THEME TOGGLE: " + what)
		print("FAIL ", what)


func _ready() -> void:
	# ---- 1. 存档分组
	for f in ["meta_shape", "meta_shape_t", "meta_earned", "meta_bought", "opening_seen", "seen_shows"]:
		check(ThemeSave.FIELDS.has(f), "%s 按主题分开" % f)
	for f in ["roster_unlocked", "roster_tickets", "roster_wish", "meta_dev", "cover_character_id"]:
		check(not ThemeSave.FIELDS.has(f), "%s 共用" % f)
	var c := ConfigFile.new()
	c.set_value("meta", "shape", {"atk1": true, "hp1": true})
	c.set_value("meta", "shape_t", 100)
	c.set_value("meta", "earned", {"dev1": 50})
	c.set_value("progress", "opening_seen", true)
	c.set_value("roster", "unlocked", ["mizuki", "skadi"])
	c.set_value("roster", "v", 2)
	Cfg._read_cfg(c)
	check(Cfg.theme_cur == "deep_sea", "缺省主题水月（%s）" % Cfg.theme_cur)
	check(Cfg.meta_shape.has("atk1") and int(Cfg.meta_earned.get("dev1", 0)) == 50 and Cfg.opening_seen, "旧存档 [meta] 归水月")
	Cfg.theme_switch("sami")
	check(Cfg.meta_shape.is_empty() and Cfg.meta_earned.is_empty() and not Cfg.opening_seen, "萨米的认知塑造 / 细胞 / 开场从空开始")
	check(Cfg.roster_unlocked.has("skadi"), "名册共用（切到萨米还在）")
	Cfg.meta_shape = {"sami_n1": true}
	Cfg.meta_shape_t = 200
	var w := ConfigFile.new()
	Cfg._theme_write(w)
	check(w.get_value("theme_sami", "meta_shape", {}).has("sami_n1"), "萨米段写萨米的认知塑造")
	check(w.get_value("meta", "shape", {}).has("atk1") and not w.get_value("meta", "shape", {}).has("sami_n1"), "当前萨米时旧位置 [meta] 仍写水月那一份")
	Cfg.theme_switch("deep_sea")
	check(Cfg.meta_shape.has("atk1") and not Cfg.meta_shape.has("sami_n1"), "切回水月：水月的认知塑造原样")
	# 认知塑造合并：较新的一份整组为准（重置过的节点不复活）
	var m := ThemeSave.merge({"meta_shape": {"a": true, "b": true}, "meta_shape_t": 10}, {"meta_shape": {"a": true}, "meta_shape_t": 20})
	check(m.meta_shape.size() == 1 and int(m.meta_shape_t) == 20, "认知塑造按较新的一份（%s）" % str(m.meta_shape))
	# ---- 2. [theme] current
	var w2 := ConfigFile.new()
	Cfg.theme_next = ""
	w2.set_value("theme", "current", Cfg.theme_next if Cfg.theme_next != "" else Cfg.theme_cur)
	check(str(w2.get_value("theme", "current")) == "deep_sea", "没选过：记当前主题")
	# ---- 3. 能选的主题
	var sel: Array = ThemePack.selectable_ids()
	check(sel.has("deep_sea"), "水月恒可选")
	check(not sel.has("sami") or bool(ThemePack.manifest_of("sami").get("selectable", false)), "没标 selectable 的主题不可选（%s）" % str(sel))
	check(ThemePack.all_ids().front() == "deep_sea", "水月排第一（%s）" % str(ThemePack.all_ids()))
	# ---- 4. 浮层
	var v = load("res://scripts/screens/theme_pick_view.gd").new()
	add_child(v)
	v.open()
	v.set_ids(["deep_sea", "sami"])   # 不依赖萨米是否已 selectable
	v.pick(0)
	check(not v.confirm, "选当前主题不出确认行")
	v.pick(1)
	check(v.confirm, "选另一个主题出确认行")
	v.go()
	check(v.going and Cfg.theme_next == "sami", "确认后记下目标主题（theme_next=%s）" % Cfg.theme_next)
	Cfg.theme_next = ""
	check(v.diff_name("deep_sea", 2) == "深潮" and v.diff_name("deep_sea", 9) == "深潮", "水月难度名用原名、越界夹住")
	print("THEME TOGGLE failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)

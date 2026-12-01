extends RefCounted
## 主题包清单与数据路径门面（docs/357 §6.1 阶段 0、docs/359 §2）。
## 主题相关的数据文件一律经这里取路径：ThemePack.path("waves") → "res://themes/deep_sea/data/waves.json"（11-18 起主题自己的数据在主题包里，共享 / 混合的仍在 res://data/，docs/367 §2）。
## 清单：res://themes/<id>/theme.json 的 data 段（键 → res:// 路径）、maps 段（地图目录 / 缺省地图）、assets 段（标题 / 配乐 / 地面 / 光照引用，阶段 2 才接线）。
## 干员、通用 UI、balance.json 等通用数据不走这里。用法：const ThemePack = preload("res://scripts/core/theme_pack.gd")（不做自动加载：-s 契约测试里也要能用）。
## 只读文件、不抽随机数、结果缓存在静态变量里；同种子玩法逐帧不变（tools/theme_parity.py）。

const DEFAULT_ID := "deep_sea"
const ROOT := "res://themes/"

static var _id := ""
static var _man: Dictionary = {}


## 当前主题 id（docs/391 T-R1）：开发版读命令行 --theme=<id>，否则读 res://data/build.json 的 theme（export_web.py / export_build.py --theme 写入，
## 一个 Toy 包只带一个主题）；都没有 = deep_sea。要求 res://themes/<id>/theme.json 存在，不存在报错退回 deep_sea。第一次调用后缓存，局中不切
static func id() -> String:
	if _id == "":
		_id = _resolve()
	return _id


static func _resolve() -> String:
	var want := ""
	var args: PackedStringArray = OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
	for a in args:
		if a.begins_with("--theme="):
			want = a.substr(8).strip_edges()
	if want == "":
		var b = _read_json("res://data/build.json")
		want = str(b.get("theme", ""))
	# 玩家上次选的主题（docs/416 §2、§5：itch / Windows 一包多主题，标题页徽记切换后重启生效）：存档 [theme] current。
	# Toy 包 build.json 已锁主题，走不到这里；测试局（带 -- 参数）不读，免得开发机存档里选了别的主题让同种子对照跑偏
	if want == "" and not _test_run():
		want = saved_choice()
	if want == "" or want == DEFAULT_ID:
		return DEFAULT_ID
	if not FileAccess.file_exists(ROOT + want + "/theme.json"):
		push_error("theme not found: %s（退回 %s）" % [want, DEFAULT_ID])
		return DEFAULT_ID
	return want


## 存档里记的主题（user://settings.cfg [theme] current；没有 = ""）。ThemePack 自己读，不依赖 Cfg 的加载顺序
static func saved_choice() -> String:
	var c := ConfigFile.new()
	if c.load("user://settings.cfg") != OK:
		return ""
	return str(c.get_value("theme", "current", ""))


static func _test_run() -> bool:
	for a in (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()):
		if a.begins_with("--"):
			return true
	return false


## 包里的全部主题 id（res://themes/<id>/theme.json 存在的；水月排第一）。标题页徽记在这里多于 1 个时才显示
static func all_ids() -> Array:
	var out: Array = []
	var d := DirAccess.open(ROOT)
	if d != null:
		for t in d.get_directories():
			if FileAccess.file_exists(ROOT + t + "/theme.json"):
				out.append(t)
	out.sort()
	if out.has(DEFAULT_ID):
		out.erase(DEFAULT_ID)
		out.push_front(DEFAULT_ID)
	return out


## 标题页「切换主题」里能选的主题（docs/416）：水月恒在；别的主题清单写了 "selectable": true 才算（占位 / 做到一半的主题包不出现）。
## 少于 2 个时标题页不显示这一项（Toy 包只带一个主题，自然没有）
static func selectable_ids() -> Array:
	return all_ids().filter(func(t): return t == DEFAULT_ID or bool(manifest_of(t).get("selectable", false)))


## 某个主题的清单（不切当前主题；标题页二选一卡片读名字 / 徽记用）
static func manifest_of(tid: String) -> Dictionary:
	return _read_json(ROOT + tid + "/theme.json")


## 本主题清单里有没有这个机制（lamp / beacon / …）。game 未建好时（-s 契约测试、界面）也能问
static func has_mechanic(mid: String) -> bool:
	for it in manifest().get("mechanics", []):
		if str(it.get("id", "")) == mid:
			return true
	return false


static func manifest() -> Dictionary:
	if _man.is_empty():
		var p := ROOT + id() + "/theme.json"
		var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		if not (d is Dictionary):
			push_error("theme manifest missing: " + p)
			d = {}
		_man = d
	return _man


## 主题数据文件路径。key 是清单 data 段的键（waves / enemies / events_v2 / relics / …）。
## 清单里没有这个键时报错并退回 res://data/<key>.json（与改造前的写死路径相同），不让游戏因清单漏项起不来。
static func path(key: String) -> String:
	var data: Dictionary = manifest().get("data", {})
	if data.has(key):
		return str(data[key])
	push_error("theme %s: data key missing: %s" % [id(), key])
	return "res://data/%s.json" % key


## 主题机制（docs/364）：按清单 mechanics 段的顺序实例化 → {id: 实例}（字典按插入顺序 = 清单顺序，game.mechs 取 values()）。
## 每项 {"id": "lamp", "script": "res://themes/deep_sea/mech/mech_lamp.gd"}；脚本继承 scripts/core/theme_mechanic.gd、_init(game)。
static func make_mechanics(game) -> Dictionary:
	var out: Dictionary = {}
	for it in manifest().get("mechanics", []):
		var sc = load(str(it.script))
		if sc == null:
			push_error("theme %s: mechanic script missing: %s" % [id(), it.script])
			continue
		var m = sc.new(game)
		m.id = str(it.id)
		out[m.id] = m
	return out


## 主题专属玩法模块（docs/368 §3）：清单 modules 段 {键: 脚本}，脚本 _init(game)；本主题没有这个模块时用 fallback（res:// 脚本路径，空 = 返回 null）
## knight 的 fallback 是 scripts/core/knight_none.gd（核心多处直接读 g.knight，docs/369 §5）
static func make_module(game, key: String, fallback := ""):
	var path = manifest().get("modules", {}).get(key)
	if path == null:
		path = fallback
	if str(path) == "":
		return null
	var sc = load(str(path))
	if sc == null:
		push_error("theme %s: module script missing: %s" % [id(), path])
		return null
	return sc.new(game)


## 共享 + 主题两份合并读（docs/368 §4，lore / guide / onboard 这类混合文件）：先读 res://data/<键>.json（共享部分），
## 再把清单 data 段指向的主题部分叠上去——两边都是字典的键合并（主题优先）、pages_insert 按 at 插回 pages、其余主题覆盖；_doc 不合并。
## 主题部分和共享路径相同（没拆）时就是那一份。tools/theme_paths.load_json 是同一条规则
static func load_merged(key: String) -> Dictionary:
	var shared_p := "res://data/%s.json" % key
	var out := _read_json(shared_p)
	var tp := path(key)
	if tp == shared_p:
		return out
	var th := _read_json(tp)
	for k in th:
		if str(k) == "_doc":
			continue
		if str(k) == "text_replace":
			continue   # 最后统一处理（见下）
		if str(k) == "pages_insert":
			var ins: Array = (th[k] as Array).duplicate()
			ins.sort_custom(func(a, b): return int(a.at) < int(b.at))
			if not out.has("pages"):
				out["pages"] = []
			for it in ins:
				(out.pages as Array).insert(int(it.at), it.page)
		elif th[k] is Dictionary and out.get(k) is Dictionary:
			(out[k] as Dictionary).merge(th[k], true)
		else:
			out[k] = th[k]
	# text_replace（docs/413，萨米清水月内容）：主题部分写 {"旧串": "新串"}，合并后对共享部分的所有文字逐串替换；
	# 整句被替换成空串的行从数组里去掉。水月主题部分没有这个键 = 内容不变
	var rep = th.get("text_replace", null)
	if rep is Dictionary and not (rep as Dictionary).is_empty():
		out = _replace_all(out, rep)
	return out


static func _replace_all(x, rep: Dictionary):
	if x is String:
		var s: String = x
		for k in rep:
			if str(k) != "_doc":
				s = s.replace(str(k), str(rep[k]))
		return s
	if x is Array:
		var arr: Array = []
		for v in x:
			var r = _replace_all(v, rep)
			if v is String and str(v) != "" and str(r) == "":
				continue
			arr.append(r)
		return arr
	if x is Dictionary:
		var d: Dictionary = {}
		for k in x:
			d[k] = x[k] if str(k) == "_doc" else _replace_all(x[k], rep)
		return d
	return x


static func _read_json(p: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	return d if d is Dictionary else {}


## 地图目录（Map.list_ids 列这个目录下的 *.json）
static func maps_dir() -> String:
	return str(manifest().get("maps", {}).get("dir", "res://data/maps"))


## 某张地图的 json 路径
static func map_path(map_id: String) -> String:
	return "%s/%s.json" % [maps_dir(), map_id]

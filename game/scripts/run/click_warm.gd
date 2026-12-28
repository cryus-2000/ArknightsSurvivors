extends RefCounted
## 战斗里点一下就要用的脚本和干员资料提前备好（用户 12-28「点击一个按钮之后就会卡顿」，docs/50 §53.3）。
## 这些界面脚本改成用到才读是为了手机网页省内存（docs/50 §51）；电脑上改在开局后由后台线程一个个读好，点到时直接有。
## 只在真人局、有线程的桌面版跑；网页 / 手机 / 批跑 / 图鉴演示照旧。不碰随机数和对局状态
const Character = preload("res://scripts/characters/character.gd")

## 顺序 = 先用到的先读
const SCRIPTS := ["res://scripts/run/gallery_progress.gd", "res://scripts/screens/elite_show.gd", "res://scripts/run/demo.gd", "res://scripts/screens/stats_panel.gd",
	"res://scripts/screens/boss_intro.gd", "res://scripts/run/defeat_outro.gd", "res://scripts/run/victory_flow.gd", "res://scripts/screens/result.gd",
	"res://scripts/screens/run_log_screen.gd"]

var _i := 0
var _req := ""
var _keep: Array = []      # 拿着引用，免得读完没人用又被放掉
var _ids: Array = Character.list_ids()


static func wanted(game) -> bool:
	return game.mode == game.Mode.PLAY and game.demo_op == "" and game.demo_enemy == "" and threads()


static func threads() -> bool:
	return OS.has_feature("threads") and not OS.has_feature("web") and DisplayServer.get_name() != "headless"


## 每帧一次；全部备好返回 true
func tick() -> bool:
	if not _ids.is_empty():
		Character.def_of(_ids.pop_back())   # 一帧一名，约 2 毫秒
	if _req != "":
		var st := ResourceLoader.load_threaded_get_status(_req)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_keep.append(ResourceLoader.load_threaded_get(_req))
		_req = ""
	while _i < SCRIPTS.size():
		var p: String = SCRIPTS[_i]
		_i += 1
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			_req = p
			return false
	return _ids.is_empty()

## docs/415 第 5 步：各人终结技招式（run/ult_op/<id>.gd）按编队运行时读。
## 读：载入页 / 招募卡预读 / 入队都经 fx_pxplane.px_warm → warm；招式第一次 start 时 get_op 兜底同步读。
## 放：跨局（载入页）与招募面板关上时经 fx_pxplane.px_release → release，放掉编队外的。
extends RefCounted

const DIR := "res://scripts/run/ult_op/"
## 有单独招式文件的干员（ult_moves / ult_moves_b / ult_moves_c 管的 20 人）
const IDS: Array = ["skadi", "gladiia", "angelina", "eyjafjalla", "wisadel", "specter_unchained", "mizuki",
		"saria", "suzuran", "logos", "hoshiguma", "siege", "irene", "lappland", "lumen",
		"texas", "exusiai", "skalter", "kaltsit", "ulpianus", "typhon", "sbell2"]   # 后 5 人：ult_moves.gd 自己的（12-02 协调人）

## 各人专用的转平面画面脚本（由她的 ult_op 文件 preload，跟着一起读 / 放）；公用的 ult.gd / ult_draw / ult_fx_c 只在她的状态在场时经 px() 取
const PX := {"irene": "res://scripts/run/ult_px_ir.gd", "skadi": "res://scripts/run/ult_px_sd.gd", "gladiia": "res://scripts/run/ult_px_gl.gd",
		"mizuki": "res://scripts/run/ult_px_mz.gd", "hoshiguma": "res://scripts/run/ult_px_ho.gd", "angelina": "res://scripts/run/ult_an_fine.gd",
		"wisadel": "res://scripts/run/ult_wd_proto.gd", "exusiai": "res://scripts/run/ult_px_exusiai.gd"}   # exusiai：kind = "pxfn" 的图形只由她的招式放

static var _ops := {}
static var _ft := -1


static func get_op(id: String) -> GDScript:
	var s = _ops.get(id)
	if s == null:
		if _ft < 0:
			_ft = 1 if (OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()).has("--ftrec") else 0
		var t0 := Time.get_ticks_usec()
		s = load(DIR + id + ".gd")
		_ops[id] = s
		if _ft == 1:
			print("PF SEGLOAD_T ult_op/%s %.0f ms" % [id, (Time.get_ticks_usec() - t0) / 1000.0])
	return s


static func loaded(id: String) -> bool:
	return _ops.has(id)


static func warm(ids: Array) -> void:
	for cid in ids:
		if str(cid) in IDS:
			get_op(str(cid))


static func release(keep: Dictionary) -> void:
	for k in _ops.keys():
		if not keep.has(k):
			_ops.erase(k)


static func px(id: String):
	get_op(id)   # 她的招式文件在，画面脚本就在资源缓存里（下面 load 直接命中）
	return load(PX[id])

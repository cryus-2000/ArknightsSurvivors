extends RefCounted
## 载入提示（进局载入页 loading_screen.gd、启动页 boot_screen.gd 共用；每句 3.5–4 秒换一句，docs/62 §3.7）。
## 只写局内指南（data/guide.json）里有的机制，改机制时一起核对；网页启动加载页（tools/web/loader.js）在引擎起来前显示，抄的是同一批。
## 单独成文件：启动页在读入其余脚本之前就要用，不能经 data.gd（它会带出敌人表与数值表）

const TIPS := [
	"「大群来袭」前 3 秒有紫色预警。包围圈总留一个缺口，没有箭头的一侧就是突围方向。",
	"冲刺中无敌。",
	"灯火只在受击时损失，拾取灯油补充。灯火 ≥ 70 时技力回复 +30%。",
	"商人在 2:00、5:00、8:00 出现，只停留 60 秒。",
	"2:30 起安全区分 4 轮收缩。看到「黑潮将至」就往白色虚线圈里走。",
	"伪装成补给箱的箱形恐鱼会现形扑来，击败后掉落 10 枚源石锭；趁它尖叫结束前击倒，掉落 ×1.5。",
	"同一件藏品再次拿到会升级。",
	"精英一解锁二技能与天赋，精英二解锁三技能。",
	"紫黑色的溟痕会减速、持续造成伤害，并累积神经损伤。",
]

## 当前主题的提示（themes/<id>/data/loading_tips.json 的 tips；没有这个文件 = 上面的 TIPS，水月不变）。
## 主题 id 经 ThemePack（只读 build.json / theme.json，不带出其余脚本，启动页可用）
const ThemePack = preload("res://scripts/core/theme_pack.gd")
static var _cache = null
static var _labels := {}
static var _accent := ""

static func _load() -> void:
	if _cache != null:
		return
	_cache = TIPS
	var p := "res://themes/%s/data/loading_tips.json" % ThemePack.id()
	if not FileAccess.file_exists(p):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary:
		if d.get("tips", []) is Array and not (d.tips as Array).is_empty():
			_cache = d.tips
		_accent = str(d.get("boot_accent", ""))
		if d.get("boot_labels", {}) is Dictionary:
			_labels = d.boot_labels

static func tips() -> Array:
	_load()
	return _cache

## 启动页「编译 · 类别」的类别名按主题改写（萨米：海嗣 → 敌人）
static func label(s: String) -> String:
	_load()
	var out := s
	for k in _labels:
		out = out.replace(str(k), str(_labels[k]))   # 子串替换：载入阶段名「读取干员与海嗣形象」也一并改写
	return out

## 启动页强调色（萨米 boot_accent 霜白；空 = 各画法自己的缺省青色）
static func accent() -> String:
	_load()
	return _accent

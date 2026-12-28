extends RefCounted
## 干员定义的读取与文字占位（docs/126 C3，10-22 由 characters/character.gd 原样搬出；Character 留同名转发）：
## 名单、data/characters/<id>.json（+ 测试专用干员）、--bal=opbase 覆盖、desc / banner 的「{表达式}」填数、技能帧条段的帧条名。
## 全是静态函数，不碰局内状态


## 干员流派（docs/181，10-28 用户定）：每名干员 1–2 个，数据 data/characters/<id>.json 的 lanes；流派藏品主效果只给本流派（作用域 lane:<键>）
const LANES := {"multi": "多弹火力", "melee": "近战扩域", "summon": "召唤驻场", "control": "控场引爆", "weak": "弱点收割", "shield": "护盾反击", "heal": "治疗转伤"}


## 目录内容运行中不变：第一次扫完记住（10-25 帧率：界面每帧经 op_idle 调到，每次都是一次目录扫描）。返回副本，调用方改了不影响缓存
static var _ids: Array = []

## 暂不上线的干员（11-23 用户定：对外只放实装的 20 人；令 / 傀影 / 史尔特尔 / 夕 / 黍 / 菲亚梅塔 缺指挥语音、培养分支、帧条验收，留给后续主题）。
## 数据留在 data/characters，名单 / 名册 / 图鉴 / 选人 / 寻访都看不到；调试构建带 --allops 才列出（做这几人时用）
## 12-21 合入萨米新干员提丰 / 圣聆初雪（docs/402 / 403：recruitable false、未进池，缺图标 / 语音 / 档案 / 共享表）：同样先隐藏，进池时删掉这两项
const HIDDEN := ["dusk", "fiammetta", "ling", "phantom", "shu", "surtr", "typhon", "sbell2"]

static func list_ids() -> Array:
	if _ids.is_empty():
		var all_ops: bool = OS.is_debug_build() and OS.get_cmdline_user_args().has("--allops")
		var d := DirAccess.open("res://data/characters")
		if d != null:
			for f in d.get_files():
				if f.ends_with(".json"):
					var cid := f.get_basename()
					if all_ops or not HIDDEN.has(cid):
						_ids.append(cid)
	return _ids.duplicate()


static func hidden(cid: String) -> bool:
	return not list_ids().has(cid) and HIDDEN.has(cid)


## 存档里的干员 id 能不能用（11-25 老存档兜底）：在当前名单里才算。对外 / 对内包导出时 HIDDEN 的 6 人整块不进包（tools/release_slim.drop_hidden_ops），
## 11-20 那版 Toy 里他们还可见，老存档的封面 / 意向 / 名册 / 刚解锁里可能有这些 id：读档和用的时候按这个静默跳过或退回缺省
static func usable(cid: String) -> bool:
	return cid != "" and list_ids().has(cid)


static func load_def(cid: String) -> Dictionary:
	var f := FileAccess.open(def_path(cid), FileAccess.READ) if FileAccess.file_exists(def_path(cid)) else null
	if f == null:
		# 读不到：暂不上线的干员在导出包里整块删掉了（11-25），老存档 / 云存档里还可能有 id，静默返回空定义（调用方按 usable 过滤）；
		# 开发版里别的 id 读不到仍报错（数据真丢了）
		if OS.is_debug_build() and not HIDDEN.has(cid):
			push_error("character def missing: " + cid)
		return {"id": cid}
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return {"id": cid}
	# 测试旋钮（docs/88）：--bal=opbase/<id>/<base 键>=值 覆盖干员 JSON 的 base 段（含数据干员 "$键" 引用）；
	# 只在命令行带 --bal 时才有这一段（Bal 只在 debug 构建读命令行），正式游玩与发布版不受影响
	var ob: Dictionary = preload("res://scripts/core/balance.gd").sec("opbase/" + cid)
	if not ob.is_empty() and d.get("base") is Dictionary:
		for k in ob:
			d.base[k] = ob[k]
	# 英文版（docs/276 §10）：说明 / 简介 / 触发条件等长文本按路径键换成英文模板，再由 fill_text 填数；名字、伤害来源名留中文（代码拿它们当 ID），显示时 UI 再查表
	preload("res://scripts/core/loc.gd").tree(d, "op." + cid)
	fill_text(d, text_base(cid, d.get("base", {}) if d.get("base") is Dictionary else {}))
	return d


## 只读的干员定义：同一份反复用，不每次重读 JSON、重填文字（12-28：每次升级弹三选一都把没入队的十几人整份重读一遍，约 40 毫秒，点一下卡一下）。
## 数值或语言变了（难度、合约改档位、切语言）自动重读。整份锁成只读：要改内容的（干员实例自己那份）照旧用 load_def
static var _shared := {}   # cid → [依据, 定义]

static func def_of(cid: String) -> Dictionary:
	var B = preload("res://scripts/core/balance.gd")
	var tier: Dictionary = B.op(cid)
	var k := [preload("res://scripts/core/loc.gd").lang, B.v("squad/op_atk_base", 0.9), tier.get("atk", 0.0), tier.get("skill_power", 0.0), B.v("enemy/density", 0.4),
		B.sec("opbase/" + cid).hash()]
	var c = _shared.get(cid)
	if c != null and c[0] == k:
		return c[1]
	var d := load_def(cid)
	_lock(d)
	_shared[cid] = [k, d]
	return d


static func _lock(n) -> void:
	for v in (n.values() if n is Dictionary else n):
		if v is Dictionary or v is Array:
			_lock(v)
	n.make_read_only()


## 文字占位可用的派生键（10-28 用户「说明和实际对不上」）：k_atk = 开局攻击倍率 op_atk（squad/op_atk_base ×(1 + 档位 atk)），
## k_pow = 开局技能强度（1 + 档位 skill_power），k_kill = 普通怪击杀权重 1 / enemy/density。治疗写 {$heal_pct*$k_atk*100}%、带 power 的技能倍数写 {$s1_mult*$k_pow}，
## 文字就等于局内开局实际值（tools/op_text_check.py 同规则）
static func text_base(cid: String, base: Dictionary) -> Dictionary:
	var B = preload("res://scripts/core/balance.gd")
	var tier: Dictionary = B.op(cid)
	var tb: Dictionary = base.duplicate()
	tb["k_atk"] = B.v("squad/op_atk_base", 0.9) * (1.0 + float(tier.get("atk", 0.0)))
	tb["k_pow"] = 1.0 + float(tier.get("skill_power", 0.0))
	tb["k_kill"] = 1.0 / maxf(0.01, B.v("enemy/density", 0.4))   # 普通怪击杀权重（spawner._dens_apply e.dk）：水月击杀回复等按「每只」写时乘它
	return tb


## 玩家可见文字里的数值占位（docs/61 §1.4）：desc / banner 里的「{表达式}」按 base 求值后填进去。
## 表达式至少引用一个 $键，支持数字、+ - * / 与括号，例如 {$s1_mult}、{$e1_per*100}%、{$n2_mult*100-100}%、{(1-$slow)*100}%；末尾 :N 指定小数位（{$a*$b:0}）；
## 结果按 text_fmt 去掉多余的小数（最多 3 位）。填在 load_def 里：选人 / 图鉴 / 升级卡 / 精英化演出 / 属性面板读到的都是填好的文字，
## 改 base 数值（含 --bal=opbase）文字自动跟着变。求不出值的占位原样留下并报错（tools/op_text_check.py 同规则静态检查）
const TEXT_FILL_KEYS := ["desc", "banner", "branch_desc", "brief"]   # brief：卡面一句话（手写，docs/211 D5）


static func fill_text(n, base: Dictionary) -> void:
	if n is Dictionary:
		for k in n:
			if k == "base" or k == "_doc":
				continue
			var v = n[k]
			if v is String and k in TEXT_FILL_KEYS and v.contains("{"):
				n[k] = fill_line(v, base)
			elif v is Dictionary or v is Array:
				fill_text(v, base)
	elif n is Array:
		for v in n:
			if v is Dictionary or v is Array:
				fill_text(v, base)


## 一行文字里的全部 {…$键…} 占位换成数值
static func fill_line(s: String, base: Dictionary) -> String:
	var out := ""
	var i := 0
	while i < s.length():
		var a := s.find("{", i)
		if a < 0:
			break
		var b := s.find("}", a + 1)
		if b < 0:
			break
		var expr := s.substr(a + 1, b - a - 1)
		out += s.substr(i, a - i)
		if expr.contains("$"):
			var nd := 3
			var ci := expr.rfind(":")
			if ci > 0 and expr.substr(ci + 1).is_valid_int():   # {表达式:N}：四舍五入到 N 位小数（150.15 → {…:0} → 150）
				nd = clampi(expr.substr(ci + 1).to_int(), 0, 3)
				expr = expr.substr(0, ci)
			var r := text_eval(expr, base)
			if r[0]:
				out += text_fmt(r[1], nd)
			else:
				push_error("干员文字占位「{%s}」求值失败：%s" % [expr, r[2]])
				out += s.substr(a, b - a + 1)
		else:
			out += "{" + expr + "}"
		i = b + 1
	return out + s.substr(i)


## 去掉多余的小数：最多保留 nd 位（缺省 3：0.15 → 0.15，1.50 → 1.5，15.0 → 15，1.275 → 1.275）
static func text_fmt(v: float, nd := 3) -> String:
	var k := pow(10.0, nd)
	var r := floorf(v * k + 0.5) / k   # 与 tools/op_text_check.py 同算法（.5 进位）
	if absf(r - roundf(r)) < 0.0001:
		return str(int(roundf(r)))
	var t := ("%." + str(nd) + "f") % r
	while t.ends_with("0"):
		t = t.left(-1)
	return t


## 文字占位的表达式求值：[ok, 值, 错误说明]；递归下降（加减 < 乘除 < 负号 / 括号）
static func text_eval(expr: String, base: Dictionary) -> Array:
	var toks: Array = []
	var s := expr.replace(" ", "")
	var i := 0
	while i < s.length():
		var c := s[i]
		if c in "+-*/()":
			toks.append(c)
			i += 1
		elif c == "$" or c.is_valid_int() or c == ".":
			var j := i + 1
			while j < s.length() and not (s[j] in "+-*/()"):
				j += 1
			toks.append(s.substr(i, j - i))
			i = j
		else:
			return [false, 0.0, "看不懂的字符「%s」" % c]
	var st := {"t": toks, "i": 0, "err": ""}
	var v := _te_sum(st, base)
	if st.err == "" and int(st.i) != toks.size():
		st.err = "多余的「%s」" % str(toks[st.i])
	return [st.err == "", v, st.err]


static func _te_sum(st: Dictionary, base: Dictionary) -> float:
	var v := _te_prod(st, base)
	while st.err == "" and int(st.i) < st.t.size() and st.t[st.i] in ["+", "-"]:
		var op: String = st.t[st.i]
		st.i += 1
		var r := _te_prod(st, base)
		v = v + r if op == "+" else v - r
	return v


static func _te_prod(st: Dictionary, base: Dictionary) -> float:
	var v := _te_atom(st, base)
	while st.err == "" and int(st.i) < st.t.size() and st.t[st.i] in ["*", "/"]:
		var op: String = st.t[st.i]
		st.i += 1
		var r := _te_atom(st, base)
		if op == "*":
			v *= r
		elif r == 0.0:
			st.err = "除以 0"
		else:
			v /= r
	return v


static func _te_atom(st: Dictionary, base: Dictionary) -> float:
	if int(st.i) >= st.t.size():
		st.err = "表达式不完整"
		return 0.0
	var t: String = st.t[st.i]
	st.i += 1
	if t == "-":
		return -_te_atom(st, base)
	if t == "(":
		var v := _te_sum(st, base)
		if int(st.i) >= st.t.size() or st.t[st.i] != ")":
			st.err = "缺「)」"
			return 0.0
		st.i += 1
		return v
	if t.begins_with("$"):
		var k := t.substr(1)
		if not base.has(k) or not (base[k] is int or base[k] is float):
			st.err = "base 里没有数字「%s」" % k
			return 0.0
		return float(base[k])
	if t.is_valid_float():
		return t.to_float()
	st.err = "看不懂的「%s」" % t
	return 0.0


## 测试专用干员（docs/61 §测试）：不在 data/characters/ 里（不进名单 / 招募池 / 图鉴），只能用 --op=<id> 指名加载
const TEST_OPS_DIR := "res://tests/data_ops/"


## 干员定义文件：data/characters/<id>.json；没有时找测试专用干员
static func def_path(cid: String) -> String:
	var p := "res://data/characters/%s.json" % cid
	if not FileAccess.file_exists(p) and FileAccess.file_exists(TEST_OPS_DIR + cid + ".json"):
		return TEST_OPS_DIR + cid + ".json"
	return p


## 能按 id 加载（正式名单 + 测试专用干员）
static func exists(cid: String) -> bool:
	return cid != "" and FileAccess.file_exists(def_path(cid))


## 技能帧条「段」的帧条名（段可写成名字或 {anim, frames, reverse}）
static func seq_anim(seg) -> String:
	if seg is Dictionary:
		return str(seg.get("anim", ""))
	return str(seg) if seg != null else ""


## 奶位标签（docs/49e C 口径，用户 9/30 定）：普攻 / 技能 / 天赋 JSON 里写的 cleanse（能清的状态）与 heal（回复主控），
## 汇总成「净化：侵蚀 · 神经损伤」「回复」。状态名与排序按 docs/37 §6。选人页和招募卡共用
## （10-25 从 run/affects.gd 搬来：标题页引用 affects 会把对局那一圈 41 个脚本带进启动，docs/50 §29）
const CLEANSE_ORDER := ["侵蚀", "神经损伤", "凋亡损伤", "寒冷", "束缚", "创口"]

static func care_labels(def: Dictionary) -> Array:
	var parts: Array = [def.get("attack", {}), def.get("talent", {})]
	parts.append_array(def.get("skills", []))
	var got := {}
	var heal := false
	for p in parts:
		if not (p is Dictionary):
			continue
		heal = heal or bool(p.get("heal", false))
		for st in p.get("cleanse", []):
			got[st] = true
	var out: Array = []
	var cl: Array = CLEANSE_ORDER.filter(func(k): return got.has(k))
	if not cl.is_empty():
		out.append("净化：" + " · ".join(PackedStringArray(cl)))
	if heal:
		out.append("回复")
	return out

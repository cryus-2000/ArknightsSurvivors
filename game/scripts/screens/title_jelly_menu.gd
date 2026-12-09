extends RefCounted
## 标题页菜单·深海水母（docs/67 §13，10-24 用户定：Codex 47-C「探索徽记」构图 + 方向二「青光航标」精修；对照图 art/archive/incoming_1028/title_jelly_1024/）。
## 左侧入口分主次（10-25 用户定原 B，对照图 art/archive/incoming_1028/title_jelly_1024/hierarchy/B.png）：「成长」寻访 / 认知塑造（大）、
## 「档案」图鉴 / 蚀刻章（小一号）、试炼（一行小字）；刻度圆盘「集结出发」；底部一行（设置 / 操作说明 / 退出）。
## 选中态：深色半透明斜切底条 + 青色左边标 + 青下划线 + 实心圆环图标（各档同一套，按行高缩放）；青色只给「可操作 / 选中」。
## 版式两套：桌面（UI 逻辑高 ≥ 712，设计坐标 1280×720，多出的高度给下半部）；紧凑（手机横屏 / 矮窗口：缩小、「集结出发」挪到右下拇指区）。
## 都按 Cfg.safe_insets() 让开刘海 / 圆角。导航按几何方向找最近的一项（不循环），Tab 按可见顺序线性走。

const UI = preload("res://scripts/ui.gd")

## 菜单表：id 是 title.gd sel / item_rects / menu_water 的下标（沿用旧磁贴表的 id，不重排）。
## slot：list = 左侧入口、deploy = 圆盘主按钮、foot = 底部一行
const MENU := [
	{"id": 0, "cn": "集结出发", "en": "DEPLOY", "slot": "deploy"},
	{"id": 7, "cn": "寻访", "en": "HEADHUNT", "slot": "list", "icon": "headhunt", "tier": 0},
	{"id": 6, "cn": "认知塑造", "en": "COGNITION", "slot": "list", "icon": "cognition", "tier": 0},
	{"id": 1, "cn": "图鉴", "en": "ARCHIVE", "slot": "list", "icon": "gallery", "tier": 1},
	{"id": 8, "cn": "蚀刻章", "en": "MEDALS", "slot": "list", "icon": "medals", "tier": 1},   # 10-25 蚀刻章「深蓝之下」（screens/medals_ui.gd）
	# B站 Toy「支持作者」奖励（docs/313）：只在 Toy 版、有奖励项时出现（title._menu_ids）。11-08 用户嫌底部一行太隐蔽，提到左侧入口，
	# 还有没领的奖励时带「领 N 张」角标（N = 没领的项 × 每项张数，st.sup_badge）
	{"id": 10, "cn": "支持作者", "en": "SUPPORT", "slot": "list", "icon": "support", "tier": 1},
	# 12-03 危机合约独立通道（docs/425 §10；screens/contract_screen.gd）。12-09 按 §10.3 从左侧列表挪到「集结出发」旁：
	# 桌面在圆盘右侧并排一块中号入口，紧凑版式（手机）在集结出发正下方一行；通关常规后开放
	{"id": 12, "cn": "危机合约", "en": "CONTINGENCY", "slot": "cc", "icon": "contract"},
	{"id": 2, "cn": "Boss 演练", "en": "TRIAL", "slot": "list", "icon": "trial", "tier": 2, "tag": "测试版"},
	{"id": 11, "cn": "切换主题", "en": "THEME", "slot": "foot"},   # 11-25 一包多主题（docs/416）：包里能选的主题 ≥ 2 才出现（title._menu_ids）；放底部一行，不挤左侧列表与集结出发
	{"id": 4, "cn": "设置", "en": "SETTINGS", "slot": "foot"},
	{"id": 3, "cn": "操作说明", "en": "GUIDE", "slot": "foot"},
	{"id": 9, "cn": "意见反馈", "en": "FEEDBACK", "slot": "foot"},   # 11-07 用户：标题页底部一行（docs/311）；没配反馈目标时 title._menu_ids 去掉
	{"id": 5, "cn": "退出", "en": "EXIT", "slot": "foot"},
]

const C := Color(0.616, 0.898, 0.937)          # #9de5ef 青（选中 / 可操作）
const T := Color(0.914, 0.941, 0.953)          # #e9f0f3
const M := Color(0.635, 0.725, 0.784)          # #a2b9c8 次级字
const L := Color(0.275, 0.380, 0.443)          # #466171 线
const INK := Color(0.075, 0.153, 0.204)        # #132734
const RING := Color(0.361, 0.494, 0.561)       # #5c7e8f
const GLYPH := Color(0.792, 0.851, 0.882)      # #cad9e1
const STRIP := Color(0.094, 0.204, 0.267, 0.84)
## 三档入口（设计坐标）：h 行高、gap 行后空、ring 圆环半径（0 = 不画圈）、ix 图标中心 x、ik 图标缩放、tx 中文左边、fs 中文字号、
## en 英文字号（0 = 不写）、en_inline 英文跟在中文右边、sw 选中底条宽、ul 选中下划线 y
const TIERS := [
	{"h": 52.0, "gap": 6.0, "ring": 19.0, "ix": 26.0, "ik": 1.0, "tx": 60.0, "fs": 25, "en": 9, "en_inline": false, "sw": 300.0, "ul": 53.0},
	{"h": 40.0, "gap": 4.0, "ring": 15.0, "ix": 24.0, "ik": 0.8, "tx": 50.0, "fs": 20, "en": 7, "en_inline": true, "sw": 262.0, "ul": 38.0},
	{"h": 26.0, "gap": 0.0, "ring": 0.0, "ix": 24.0, "ik": 0.55, "tx": 38.0, "fs": 13, "en": 0, "en_inline": false, "sw": 176.0, "ul": 25.0},
]
## 组小标题（设计坐标高 22；档案组前多空 10）。第三组「挑战」只在 --ccmerge=m1 时用（危机合约 + Boss 演练）
const GROUPS := [["成长", "GROWTH"], ["档案", "RECORDS"], ["挑战", "CHALLENGE"]]
const LABEL_H := 22.0
const EDGE := 40.0                              # 桌面版式整体离左边再收进来的量（设计坐标）


## 12-09 危机合约并入菜单的审阅方案（--ccmerge=m1|m2；用户选定后成为缺省）：
## m1「挑战组」：左侧新开一组「挑战」，危机合约（红三角 + 右侧 LV.N）与 Boss 演练放进去，行样式同档案组；
## m2「副出发」：集结出发正下方、底部一行上方一行小一号大字「危机合约」+ 红色 CONTINGENCY 标签 + 小表盘里的等级，与集结出发共用一条底线
static var _merge := "?"


static func merge_mode() -> String:
	if _merge == "?":
		_merge = ""
		for a in Cfg.dev_args():
			if a.begins_with("--ccmerge="):
				_merge = a.substr(10)
	return _merge


static var _menu_cache: Array = []


static func menu() -> Array:
	if _menu_cache.is_empty():
		var mm := merge_mode()
		for m0 in MENU:
			var m: Dictionary = (m0 as Dictionary).duplicate()
			if mm == "m1" and int(m.id) == 12:
				m.slot = "list"
				m.tier = 1
				m.grp = 2
			elif mm == "m1" and int(m.id) == 2:
				m.grp = 2
			elif mm == "n2" and int(m.id) == 12:   # N2：左侧列表里一行（与成长组同档字号，自带红色斜纹底条 + 警示角标）
				m.slot = "list"
				m.tier = 0
				m.grp = -1
			elif mm == "m2p" and int(m.id) == 2:   # M2+：两个出发口占满下半，Boss 演练挪进底部一行（排第一）
				m.slot = "foot"
			_menu_cache.append(m)
	return _menu_cache


static func item(id: int) -> Dictionary:
	for m in menu():
		if int(m.id) == id:
			return m
	return {}


## 可见顺序（Tab 线性走）：左侧入口 → 集结出发 → 底部一行 → 危机合约（右下角，最后）
static func order() -> Array:
	var out: Array = []
	for slot in (["list", "deploy", "cc", "foot"] if merge_mode() in ["m2", "m2p"] else ["list", "deploy", "foot", "cc"]):
		for m in menu():
			if m.slot == slot:
				out.append(int(m.id))
	return out


static func linear(ids: Array, sel: int, step: int) -> int:
	var k := ids.find(sel)
	if k < 0:
		return ids[0]
	return ids[posmod(k + step, ids.size())]


## 分组导航（不循环）：左侧入口上下走；桌面版式 入口 ↓ 集结出发 ↓ 底部一行（↓ 落到第一项）、↑ 反向；底部一行 ← → 走。
## 紧凑版式（集结出发在右下）：入口 ↓ 底部一行、入口 → 集结出发、底部一行最右再 → 集结出发、集结出发 ← 底部最后一项 / ↑ 最后一个入口
## 危机合约（docs/425 §10.3；12-09 用户挪到屏幕右下角）：桌面 集结出发 → 合约、底部一行最右 → 合约，合约 ← / ↑ 集结出发；
## 紧凑（集结出发在右下，合约贴在它正下方）集结出发 ↓ 合约、合约 ↑ 集结出发 / ← 底部最后一项，底部一行最右 → 仍到集结出发
static func nav(lay: Dictionary, sel: int, d: Vector2i) -> int:
	var lst: Array = lay.list.ids
	var ft: Array = lay.foot.ids
	var has_d: bool = lay.rects.has(0)
	var has_c: bool = lay.has("cc")
	var cp: bool = lay.compact
	var li := lst.find(sel)
	var fi := ft.find(sel)
	var out := sel
	var m2 := lay.has("cc") and bool(lay.cc.get("m2", false))
	if m2 and not cp:   # 副出发：集结出发 ↓ 合约 ↓ 底部一行，反向 ↑
		if sel == 12:
			if d.y < 0 and has_d:
				return 0
			if d.y > 0 and not ft.is_empty():
				return ft[0]
			return sel
		if sel == 0 and d.y > 0:
			return 12
		if ft.has(sel) and d.y < 0:
			return 12
	if sel == 12 and lay.has("cc"):
		if cp:
			if d.y < 0 and has_d:
				out = 0
			elif d.x < 0 and not ft.is_empty():
				out = ft[ft.size() - 1]
		else:
			if (d.x < 0 or d.y < 0) and has_d:
				out = 0
			elif d.x < 0 and not ft.is_empty():
				out = ft[ft.size() - 1]
		return out
	if sel == 0 and has_c and ((d.x > 0 and not cp) or (d.y > 0 and cp)):
		return 12
	if li >= 0:
		if d.y != 0:
			out = lst[li + d.y] if li + d.y >= 0 and li + d.y < lst.size() else sel
			if li + d.y >= lst.size():
				out = (0 if has_d and not cp else (ft[0] if not ft.is_empty() else sel))
		elif d.x > 0 and cp and has_d:
			out = 0
	elif fi >= 0:
		if d.x != 0:
			if fi + d.x >= 0 and fi + d.x < ft.size():
				out = ft[fi + d.x]
			elif d.x > 0 and cp and has_d:
				out = 0
			elif d.x > 0 and not cp and has_c:
				out = 12
		elif d.y < 0:
			out = 0 if has_d and not cp else (lst[lst.size() - 1] if not lst.is_empty() else sel)
	elif sel == 0:
		if d.y < 0 and not lst.is_empty():
			out = lst[lst.size() - 1]
		elif d.y > 0 and not cp and not ft.is_empty():
			out = ft[0]
		elif d.x < 0 and cp and not ft.is_empty():
			out = ft[ft.size() - 1]
	return out


## 版式。ids：可见项；ins：安全边距 [左, 上, 右, 下]；touch：触屏（命中区至少 44 高）
## 返回 {compact, rects{id: Rect2}, logo{o,k}, list{o,k,ids}, deploy{o,k}, foot{o,k,ids,xs}, legal{pos, align}}
static func layout(vs: Vector2, ids: Array, ins: Array, touch: bool, font: Font) -> Dictionary:
	var compact := vs.y < 712.0
	var il: float = ins[0]
	var it: float = ins[1]
	var ir: float = ins[2]
	var ib: float = ins[3]
	var lay := {"compact": compact, "rects": {}, "vs": vs}
	var list_ids: Array = []
	var foot_ids: Array = []
	for m in menu():
		if ids.has(int(m.id)):
			if m.slot == "list":
				list_ids.append(int(m.id))
			elif m.slot == "foot":
				foot_ids.append(int(m.id))
	var lo: Vector2
	var lk: float
	var dO: Vector2
	var dk: float
	var fo: Vector2
	var fk: float
	if not compact:
		var dy := vs.y - 720.0
		var x0 := EDGE + maxf(0.0, il)   # 10-24 用户：字别太靠边
		lo = Vector2(68 + x0, 52 + it)
		lk = 1.0
		lay.list = {"o": Vector2(64 + x0, 176 + dy * 0.55), "k": 1.0, "ids": list_ids}
		dO = Vector2(64 + x0, 466 + dy - ib)
		dk = 1.0
		fo = Vector2(68 + x0, 648 + dy - ib)
		fk = 1.0
		if merge_mode() == "m2" and ids.has(12):   # 副出发：底部一行下移 24、圆盘缩到 0.86，圆盘下方让出一行 M2_H
			fo.y += 24.0
			dk = 0.86
			dO.y = fo.y - 6.0 - M2_H - 176.0 * dk
		elif merge_mode() == "m2p" and ids.has(12):   # M2+：集结出发与危机合约同款两块（各 320×176 × 0.85）上下叠，底部一行下移 24
			fo.y += 24.0
			dk = 0.85
			dO.y = fo.y - 6.0 - 176.0 * dk * 2.0 - 4.0
		if merge_mode() != "":   # 并入方案：列表放不下时先上移（不高过 Logo 下方），再整列等比缩（最小 0.8）
			var h1: float = _stack(list_ids, 1.0, touch).h
			lay.list.o.y = maxf(lo.y + (124.0 if merge_mode() == "n3" else 98.0), minf(lay.list.o.y, dO.y - 12.0 - h1))
			var avail: float = dO.y - 12.0 - lay.list.o.y
			var kk := 1.0
			while kk > (0.76 if merge_mode() == "m2p" else 0.8) and _stack(list_ids, kk, touch).h * kk > avail:
				kk -= 0.02
			lay.list.k = kk
	else:
		var lm := maxf(64.0, il + 30.0)
		var tm := maxf(22.0, it + 14.0)
		var bm := vs.y - maxf(10.0, ib + 8.0)
		var rm := vs.x - maxf(48.0, ir + 26.0)
		lk = 0.86
		lo = Vector2(lm, tm)
		var ly := tm + 86.0 * lk
		var avail := bm - 56.0 - ly   # 列表一直排到底部一行上面（集结出发在右下）
		var k := 1.0
		while k > 0.66 and _stack(list_ids, k, touch).h * k > avail:
			k -= 0.02
		lay.list = {"o": Vector2(lm - 4.0, ly), "k": k, "ids": list_ids}
		dk = clampf(vs.y / 600.0, 0.7, 0.92)
		dO = Vector2(rm - 320.0 * dk, bm - 178.0 * dk)
		if ids.has(12):   # 合约入口占集结出发正下方一行：圆盘整体上移一行
			dO.y -= _cc_row_h(dk, touch) + 6.0
		fk = 0.9
		fo = Vector2(lm, bm - 48.0)
	lay.logo = {"o": lo, "k": lk}
	var lst: Dictionary = lay.list
	var stk: Dictionary = _stack(list_ids, lst.k, touch)
	lst.rows = stk.rows
	lst.labels = stk.labels
	for r in stk.rows:
		var o: Vector2 = lst.o + Vector2(0, r.y) * lst.k
		lay.rects[r.id] = Rect2(o.x, o.y, (TIERS[r.tier].sw + 8.0) * lst.k, r.h * lst.k)
	lay.deploy = {"o": dO, "k": dk}
	if ids.has(0):
		lay.rects[0] = Rect2(dO, Vector2(320, 176) * dk)
	# 底部一行：各项文字宽度排开，中间「/」
	var xs: Array = []
	var x := 7.0
	var phone := Cfg.phone_ui()
	var fsz := UI.phone_body_step(int(round(15 * fk))) if phone else 15
	for j in foot_ids.size():
		if j > 0:
			x += 30.0
		var w: float = font.get_string_size(UI.Loc.s(item(foot_ids[j]).cn), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x   # 按译文量（docs/276 §12）
		if phone:
			w /= fk   # xs stores design units; the label is measured at its drawn size.
		xs.append([x, w])
		var h := (44.0 / fk) if touch else 34.0   # 触屏：缩放后命中区仍至少 44 高
		lay.rects[foot_ids[j]] = Rect2(fo + Vector2(x - 8.0, 25.0 - h / 2.0) * fk, Vector2(w + 16.0, h) * fk)
		x += w
	lay.foot = {"o": fo, "k": fk, "ids": foot_ids, "xs": xs, "end": fo.x + x * fk}
	if ids.has(12) and merge_mode() == "n1" and not compact:   # N1：集结出发表盘右缘挂一枚合约挂签（引线接表盘外圈）
		lay.cc = {"r": Rect2(dO + Vector2(318.0, 88.0) * dk, Vector2(176.0, 50.0)), "k": 1.0, "row": false, "n1": true, "dO": dO, "dk": dk}
		lay.rects[12] = lay.cc.r
	elif ids.has(12) and merge_mode() == "n3" and not compact:   # N3：标题 Logo 下方一条窄横幅
		lay.cc = {"r": Rect2(lo + Vector2(-4.0, 78.0), Vector2(300.0, 30.0)), "k": 1.0, "row": false, "n3": true}
		lay.rects[12] = lay.cc.r
	elif ids.has(12) and merge_mode() == "m2p" and not compact:
		lay.cc = {"r": Rect2(dO.x, dO.y + 176.0 * dk + 4.0, 320.0 * dk, 176.0 * dk), "k": dk, "row": false, "m2": true, "pair": true}
		lay.rects[12] = lay.cc.r
	elif ids.has(12) and merge_mode() == "m2" and not compact:
		lay.cc = {"r": Rect2(dO.x, dO.y + 176.0 * dk + 2.0, 320.0 * dk, M2_H), "k": dk, "row": false, "m2": true}
		lay.rects[12] = lay.cc.r
	elif ids.has(12) and item(12).slot == "cc":
		if compact:   # 正下方一行（宽同圆盘）
			var ch := _cc_row_h(dk, touch)
			lay.cc = {"r": Rect2(dO.x + 8.0 * dk, dO.y + 182.0 * dk, 304.0 * dk, ch), "k": dk, "row": true}
		else:   # 12-09 用户：中号入口放屏幕右下角，右缘对齐声明 / 版本号，底边在声明一行上方留 18
			# 声明上方可能还有一两行小字（英 / 日 / 韩文版 AI 翻译标注、对内包记录提示，title._draw 每行上移 20）：一并让开
			var extra := (1 if (UI.Loc.en() or UI.Loc.ja() or UI.Loc.ko()) else 0) + (1 if (not OS.is_debug_build() and Cfg.runs_log_enabled()) else 0)
			var cr := Rect2(vs.x - 48.0 - ir - 244.0, vs.y - 24.0 - ib - 18.0 - 20.0 * extra - 18.0 - 100.0, 244.0, 100.0)
			if cr.position.x < maxf(dO.x + 336.0, lay.foot.end + 24.0):   # 窄屏（竖屏）右下放不下（会压集结出发 / 底部一行）：叠到集结出发圆盘上方右侧
				cr.position = Vector2(maxf(dO.x + 320.0 - 244.0, vs.x - 48.0 - ir - 244.0), dO.y - 100.0 - 16.0)
			lay.cc = {"r": cr, "k": 1.0, "row": false}
		lay.rects[12] = lay.cc.r
	if compact:
		lay.legal = {"pos": Vector2(maxf(fo.x + x * fk + 28.0, fo.x), fo.y + 30.0 * fk), "align": "l", "max_x": dO.x - 16.0}
		if lay.has("cc"):
			lay.legal.max_x = minf(lay.legal.max_x, lay.cc.r.position.x - 16.0)
	else:
		lay.legal = {"pos": Vector2(vs.x - 48.0 - ir, vs.y - 24.0 - ib), "align": "r", "max_x": vs.x}
	return lay


## 紧凑版式合约入口一行的高度（触屏至少 44 逻辑像素）
static func _cc_row_h(dk: float, touch: bool) -> float:
	return maxf(54.0 * dk, 44.0 if touch else 0.0)


## 左侧入口逐行排：组小标题 + 各档行高（触屏时一行至少 44 逻辑像素高，内容在行内竖直居中）
## 返回 {rows: [{id, tier, y, h, pad}], labels: [{y, cn, en}], h}（设计坐标，相对列表原点）
static func _stack(list_ids: Array, k: float, touch: bool) -> Dictionary:
	var rows: Array = []
	var labels: Array = []
	var y := 0.0
	var last := -1
	var last_g := -9
	for id in list_ids:
		var it: Dictionary = item(id)
		var tier: int = it.tier
		var grp: int = int(it.get("grp", tier if tier < 2 else -1))   # 组：成长 0 / 档案 1 / 挑战 2（m1）；-1 = 不带组标题（试炼）
		if tier != last or grp != last_g:
			var new_g := grp != last_g and grp >= 0
			if last >= 0:
				y += 10.0 if new_g else 6.0
			if new_g:
				labels.append({"y": y, "cn": GROUPS[grp][0], "en": GROUPS[grp][1]})
				y += LABEL_H
		last = tier
		last_g = grp
		var tt: Dictionary = TIERS[tier]
		var h: float = maxf(tt.h, (44.0 / k) if touch else 0.0)
		rows.append({"id": id, "tier": tier, "y": y, "h": h, "pad": (h - tt.h) / 2.0})
		y += h + tt.gap
	return {"rows": rows, "labels": labels, "h": y}


# ---------------------------------------------------------------- 绘制
## st：{font, sel, water[], now, rm, a_logo, a_list[], a_deploy, a_foot, slide, dim[], tickets(-1 = 不显示), sup_badge(0 = 不显示), logo_tex}

static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func _fa(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


static func _txt(ci: CanvasItem, font: Font, top_left: Vector2, s: String, size: int, col: Color) -> float:
	if Cfg.phone_ui():
		size = UI.phone_body_step(size)
	s = UI.Loc.s(s)   # 本地化（docs/276 §12）：先翻再画、按译文量宽
	ci.draw_string(font, top_left + Vector2(0, font.get_ascent(size)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## 拉丁小标签（压缩字 + 字距），pos 左上
static func _en(ci: CanvasItem, font: Font, top_left: Vector2, s: String, size: int, col: Color, sp: float) -> float:
	var f: Font = UI.cond(font)
	return UI.en(ci, font, top_left + Vector2(0, f.get_ascent(size)), s, size, col, sp)


static func _spaced(ci: CanvasItem, font: Font, top_left: Vector2, s: String, size: int, col: Color, sp: float) -> void:
	var x := top_left.x
	var y := top_left.y + font.get_ascent(size)
	for ch in s:
		ci.draw_string(font, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + sp


static func _arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	ci.draw_arc(c, r, deg_to_rad(a0), deg_to_rad(a1), maxi(6, int(absf(a1 - a0) / 4.0)), col, w, true)


static func draw(ci: CanvasItem, lay: Dictionary, st: Dictionary) -> void:
	var font: Font = st.font
	_draw_logo(ci, lay.logo.o, lay.logo.k, font, st.a_logo, st.logo_tex)
	var lst: Dictionary = lay.list
	var a0: float = st.a_list[0] if not st.a_list.is_empty() else 0.0
	for lb in lst.labels:
		_draw_label(ci, lst.o + Vector2(-st.slide * (1.0 - a0), lb.y * lst.k), lst.k, font, lb.cn, lb.en, a0)
	for i in lst.rows.size():
		var r: Dictionary = lst.rows[i]
		var a: float = st.a_list[i]
		if a <= 0.0:
			continue
		var o: Vector2 = lst.o + Vector2(0, r.y + r.pad) * lst.k + Vector2(-st.slide * (1.0 - a), 0)
		_draw_row(ci, o, lst.k, font, item(r.id), TIERS[r.tier], st.water[r.id], a, st.dim.has(r.id), st.tickets if r.id == 7 else -1, int(st.get("sup_badge", 0)) if r.id == 10 else 0, int(st.get("sup_ready", 0)) > 0 and r.id == 10, _cc_row_info(st) if r.id == 12 else {})
	if lay.rects.has(0) and st.a_deploy > 0.0:
		_draw_deploy(ci, lay.deploy.o, lay.deploy.k, font, st.water[0], st.a_deploy, st.now, st.rm, lay.has("cc") and bool(lay.cc.get("m2", false)) and not bool(lay.cc.get("pair", false)))
	if lay.has("cc") and float(st.get("a_cc", 0.0)) > 0.0:
		_draw_cc(ci, lay.cc, font, st.water[12], float(st.a_cc), st)
	if st.a_foot > 0.0:
		_draw_foot(ci, lay.foot, font, st.water, st.a_foot)


static func _draw_logo(ci: CanvasItem, o: Vector2, k: float, font: Font, a: float, tex: Texture2D) -> void:
	if a <= 0.0:
		return
	var w := 262.0 * k
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(o, Vector2(w, w * tex.get_height() / tex.get_width())), false, Color(1, 1, 1, a))
	var sc := w / 482.0
	_en(ci, font, o + Vector2(132.0 * sc + 1.0, -3.0 * k), "ARKNIGHTS", int(round(9 * k)), _fa(Color(0.765, 0.827, 0.863), a), 3.2 * k)
	var ry := o.y + 92.0 * sc
	ci.draw_line(Vector2(o.x, ry), Vector2(o.x + w, ry), _fa(Color(0.231, 0.333, 0.4), a), 1.0)
	ci.draw_line(Vector2(o.x, ry), Vector2(o.x + 22.0 * k, ry), _fa(C, a), 2.0)
	var sx := o.x + 30.0 * k
	var fs := int(round(9 * k))
	sx += _en(ci, font, Vector2(sx, ry + 6.0 * k), "RHODES ISLAND", fs, _fa(M, a), 2.6 * k) + 6.0 * k
	sx += _en(ci, font, Vector2(sx, ry + 6.0 * k), "·", fs, _fa(L, a), 0.0) + 8.0 * k
	_en(ci, font, Vector2(sx, ry + 6.0 * k), "SURVIVORS", fs, _fa(Color(0.835, 0.886, 0.91), a), 2.6 * k)


## 组小标题：青色短竖条 + 中文 + 英文
static func _draw_label(ci: CanvasItem, o: Vector2, k: float, font: Font, cn: String, en: String, a: float) -> void:
	if a <= 0.0:
		return
	ci.draw_rect(Rect2(o + Vector2(2, 2) * k, Vector2(3, 11) * k), _fa(C, a))
	var w := _txt(ci, font, o + Vector2(12, 0) * k, cn, int(round(12 * k)), _fa(C, a))
	if not UI.Loc.en():   # 英文版主标签已是英文，装饰小英文不再重复
		_en(ci, font, o + Vector2(20, 3) * k + Vector2(w, 0), en, int(round(8 * k)), _fa(M, a), 2.2 * k)


## 一行入口（tt = TIERS 里的一档；o = 行左上，内容按 tt.h 画）
static func _draw_row(ci: CanvasItem, o: Vector2, k: float, font: Font, m: Dictionary, tt: Dictionary, water: float, a: float, dim: bool, tickets: int, sup_badge := 0, sup_ready := false, cc := {}) -> void:
	var w := _ease(water)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	var h: float = tt.h
	var n2 := int(m.id) == 12 and merge_mode() == "n2"
	if n2:
		_n2_strip(ci, o, k, tt, w, a, bool(cc.get("open", false)), float(cc.get("now", 0.0)), bool(cc.get("rm", false)))
	elif w > 0.0:
		var rx: float = tt.sw * w
		ci.draw_colored_polygon(PackedVector2Array([P.call(0, 0), P.call(rx, 0), P.call(maxf(0.0, rx - h * 0.3), h), P.call(0, h)]), _fa(STRIP, a * w))
		ci.draw_rect(Rect2(P.call(0, 0), Vector2(3, h) * k), _fa(C, a))
	var dm := 0.45 if dim else 1.0
	var rc: Vector2 = P.call(tt.ix, h / 2.0)
	if tt.ring > 0.0:
		if w > 0.0:
			ci.draw_circle(rc, tt.ring * k, _fa(Color(0.055, 0.157, 0.204), a * w))
		ci.draw_arc(rc, tt.ring * k, 0.0, TAU, 48, _fa((Color(0.5, 0.22, 0.24).lerp(CC_RED_HI, w) if n2 else RING.lerp(C, w)), a * dm), maxf(1.0, 1.2 * k), true)
	var is_cc := int(m.id) == 12
	var cc_open: bool = bool(cc.get("open", false))
	if is_cc:   # 危机合约（m1）：图标 = 信号红实心三角套内三角（未开放灰），其余同档案组
		var s3: float = 11.0 * k * tt.ik / 0.8
		var tcol := CC_RED if cc_open else Color(0.36, 0.36, 0.4)
		ci.draw_colored_polygon(PackedVector2Array([rc + Vector2(0, -s3), rc + Vector2(s3 * 1.1, s3 * 0.85), rc + Vector2(-s3 * 1.1, s3 * 0.85)]), _fa(tcol, a))
		var s4 := s3 * 0.42
		var c4 := rc + Vector2(0, s3 * 0.28)
		ci.draw_colored_polygon(PackedVector2Array([c4 + Vector2(0, -s4), c4 + Vector2(s4 * 1.1, s4 * 0.85), c4 + Vector2(-s4 * 1.1, s4 * 0.85)]), _fa(Color(0.055, 0.157, 0.204).lerp(Color.WHITE, w), a))
	else:
		_icon(ci, rc, str(m.icon), _fa(GLYPH.lerp(C, w), a * dm * (1.0 if tt.ring > 0.0 else 0.8)), k * tt.ik)
	var fs := int(round(tt.fs * k))
	var tc: Color = Color(0.859, 0.898, 0.918).lerp(Color.WHITE, w)
	if tt.ring == 0.0:
		tc = Color(0.627, 0.69, 0.729).lerp(Color.WHITE, w)   # 最轻一档（试炼）：字也暗一档
	var ty: float = 7.0 if tt.en > 0 and not tt.en_inline else (h - tt.fs * 1.3) / 2.0
	var cw := _txt(ci, font, P.call(tt.tx, ty), m.cn, fs, _fa(tc, a * dm))
	var tx: Vector2 = P.call(tt.tx, ty) + Vector2(cw + 10.0 * k, 0)
	if n2 and not UI.Loc.en():
		_en(ci, font, P.call(tt.tx + 1, 37), "CONTINGENCY", int(round(tt.en * k)), _fa(CC_RED_HI, a), 2.4 * k)
	if tt.en > 0 and not UI.Loc.en() and not is_cc:   # 英文版不画重复的装饰小英文；危机合约行右侧放等级，不写小英文
		var efs := int(round(tt.en * k))
		if tt.en_inline:
			tx.x += _en(ci, font, tx + Vector2(0, (fs - efs) * 0.62), m.en, efs, _fa(M.lerp(C, w), a * dm), 2.2 * k) + 8.0 * k
		else:
			_en(ci, font, P.call(tt.tx + 1, 37), m.en, efs, _fa(M.lerp(C, w), a * dm), 2.4 * k)
	if n2:   # N2：等级靠右（「最高等级」小字 + 白色数字，竖直居中）
		var best2: int = int(cc.get("best", 0))
		var ns2 := (str(best2) if best2 > 0 else "—") if cc_open else "—"
		var nfs2 := int(round(22 * k))
		var rx2: float = tt.sw - 56.0
		var nw2: float = font.get_string_size(ns2, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs2).x
		_txt(ci, font, P.call(rx2, 11) - Vector2(nw2, 0), ns2, nfs2, _fa(Color.WHITE if cc_open else CC_GREY, a))
		var sub := "最高等级" if cc_open else "通关常规后开放"
		var sfs := int(round(10 * k))
		var sw2: float = font.get_string_size(UI.Loc.s(sub), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		_txt(ci, font, P.call(rx2 - 6, 20) - Vector2(nw2 + sw2, 0), sub, sfs, _fa(CC_GREY.lerp(Color.WHITE, w), a))
	elif is_cc:   # 右侧小字：最高合约等级（信号红）；未开放写开放条件（灰）
		var best: int = int(cc.get("best", 0))
		var lv := ("LV.%d" % best if best > 0 else "LV.—") if cc_open else "通关常规后开放"
		var lfs := int(round((13 if cc_open else 11) * k))
		_txt(ci, font, tx + Vector2(0, (fs - lfs) * 0.55), lv, lfs, _fa(CC_RED_HI if cc_open else M, a))
	if m.has("tag"):
		var tfs := int(round((10 if tt.ring > 0.0 else 9) * k))
		_txt(ci, font, tx + Vector2(0, (fs - tfs) * 0.55), m.tag, tfs, _fa(M, a))
	if tickets >= 0:
		# 寻访凭证数：黄底斜块 + 黑字（寻访界面的黄色，hh_style）；没有凭证时灰
		var s := "×%d" % tickets
		var bfs := int(round(13 * k))
		var bw: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x + 14.0 * k
		var by := tx.y + 6.0 * k
		var bh := 18.0 * k
		var col := Color8(255, 206, 0) if tickets > 0 else Color8(110, 118, 128)
		var q := bh * 0.2
		ci.draw_colored_polygon(PackedVector2Array([Vector2(tx.x + q, by), Vector2(tx.x + bw, by), Vector2(tx.x + bw - q, by + bh), Vector2(tx.x, by + bh)]), _fa(col, a))
		ci.draw_string(font, Vector2(tx.x, by + bh * 0.5 + (font.get_ascent(bfs) - font.get_descent(bfs)) * 0.5), UI.Loc.s(s), HORIZONTAL_ALIGNMENT_CENTER, bw, bfs, Color(0.07, 0.07, 0.09, a))
	if sup_badge > 0:
		# 支持作者还有没领的凭证：青底斜块「领 N 张」（青色 = 可操作，和寻访的黄色凭证数分开）
		var s2 := "可领取" if sup_ready else "领 %d 张" % sup_badge   # 11-16 用户：查到满足后要点进去领，角标改「可领取」+ 小红点
		var bfs2 := int(round(12 * k))
		var bw2: float = font.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs2).x + 16.0 * k
		var bh2 := 18.0 * k
		var by2 := tx.y + (fs - bh2) * 0.5 + 2.0 * k
		var q2 := bh2 * 0.2
		# 11-14 用户：「领 10 张」两位数字挤在一起（中文字体与数字回退字体的字距不一致）——逐字画、每字按自身宽度 + 1 像素间隔排
		var txt2 := UI.Loc.s(s2)
		var gap2 := maxf(1.0, 1.0 * k)
		var tw2 := 0.0
		for ch2 in txt2:
			tw2 += font.get_string_size(ch2, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs2).x + gap2
		tw2 -= gap2
		bw2 = maxf(bw2, tw2 + 16.0 * k)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(tx.x + q2, by2), Vector2(tx.x + bw2, by2), Vector2(tx.x + bw2 - q2, by2 + bh2), Vector2(tx.x, by2 + bh2)]), _fa(Color8(255, 206, 0) if sup_ready else C, a))
		var base2 := by2 + bh2 * 0.5 + (font.get_ascent(bfs2) - font.get_descent(bfs2)) * 0.5
		var x2 := tx.x + (bw2 - tw2) * 0.5
		for ch2 in txt2:
			ci.draw_string(font, Vector2(round(x2), base2), ch2, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs2, _fa(INK, a))
			x2 += font.get_string_size(ch2, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs2).x + gap2
		if sup_ready:   # 可领取：右上角小红点
			ci.draw_circle(Vector2(tx.x + bw2 - q2 * 0.5, by2), 4.0 * k, _fa(Color8(232, 69, 60), a))
	if w > 0.0 and n2:
		var cx2: float = tt.sw - 22.0 - h * 0.15
		var ch2: float = minf(10.0, h * 0.2)
		ci.draw_polyline(PackedVector2Array([P.call(cx2 - 5, h / 2 - ch2), P.call(cx2 + 4, h / 2), P.call(cx2 - 5, h / 2 + ch2)]), _fa(Color.WHITE, a * w), maxf(1.0, 1.8 * k), true)
	elif w > 0.0:
		ci.draw_line(P.call(tt.tx, tt.ul), P.call(tt.tx + (tt.sw - tt.tx - 64.0) * w, tt.ul), _fa(C, a * w), maxf(1.0, 1.4 * k))
		var cx: float = tt.sw - 22.0 - h * 0.15
		var ch: float = minf(10.0, h * 0.2)
		ci.draw_polyline(PackedVector2Array([P.call(cx - 5, h / 2 - ch), P.call(cx + 4, h / 2), P.call(cx - 5, h / 2 + ch)]), _fa(C, a * w), maxf(1.0, 1.8 * k), true)


## 线框图标（同 Codex 41 版 icon()，尺寸统一到同一光学大小）
static func _icon(ci: CanvasItem, c: Vector2, kind: String, col: Color, k: float) -> void:
	var s: float = {"support": 0.78, "headhunt": 0.82, "gallery": 0.74, "cognition": 0.78, "trial": 0.78, "medals": 0.8}.get(kind, 0.8) * k
	var lw := maxf(1.0, 1.3 * k)
	var ln := func(pts: Array) -> void:
		var pv := PackedVector2Array()
		for p in pts:
			pv.append(c + Vector2(p[0], p[1]) * s)
		ci.draw_polyline(pv, col, lw, true)
	match kind:
		"headhunt":
			ci.draw_arc(c + Vector2(-3, -5) * s, 4.0 * s, 0.0, TAU, 20, col, lw, true)
			ln.call([[-11, 10], [-11, 6], [-8, 2], [1, 2], [5, 6], [5, 10]])
			ln.call([[6, -8], [11, -5], [10, 0], [7, 2], [12, 4], [14, 9]])
		"gallery":
			c += Vector2(0, 1) * k
			ln.call([[0, 12], [-11, 7], [-14, 7], [-14, -10], [-6, -10], [0, -6], [6, -10], [14, -10], [14, 7], [11, 7], [0, 12], [0, -6]])
			ln.call([[-10, -5], [-5, -3]])
			ln.call([[5, -3], [10, -5]])
		"cognition":
			ln.call([[-12, -6], [0, 5], [10, -11]])
			ln.call([[0, 5], [13, 12]])
			for p in [[-12, -6], [0, 5], [10, -11], [13, 12]]:
				ln.call([[p[0], p[1] - 3], [p[0] + 3, p[1]], [p[0], p[1] + 3], [p[0] - 3, p[1]], [p[0], p[1] - 3]])
		"medals":
			ln.call([[-7, -13], [-3, -4]])
			ln.call([[7, -13], [3, -4]])
			ci.draw_arc(c + Vector2(0, 4) * s, 8.0 * s, 0.0, TAU, 28, col, lw, true)
			ci.draw_arc(c + Vector2(0, 4) * s, 3.5 * s, 0.0, TAU, 16, col, lw, true)
		"support":   # 心形（支持作者）
			ln.call([[0, 11], [-11, 0], [-12, -6], [-9, -10], [-4, -11], [0, -6], [4, -11], [9, -10], [12, -6], [11, 0], [0, 11]])
		"theme":   # 两枚交叠的菱形徽记（切换主题，docs/416）
			ln.call([[-5, -11], [4, -2], [-5, 7], [-14, -2], [-5, -11]])
			ln.call([[5, -7], [14, 2], [5, 11], [-4, 2]])
		"contract":   # 三角徽记套小三角（危机合约赛季徽章的读法）
			ln.call([[0, -12], [13, 10], [-13, 10], [0, -12]])
			ln.call([[0, -3], [5, 6], [-5, 6], [0, -3]])
		"trial":
			ln.call([[-11, -10], [11, 10]])
			ln.call([[-11, 10], [11, -10]])
			ln.call([[-11, -10], [-6, -9], [-10, -5]])
			ln.call([[11, -10], [6, -9], [10, -5]])


static var _glow_tex: Texture2D


static func _glow() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.45))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_glow_tex = gt
	return _glow_tex


## 集结出发：刻度圆盘 + 方向箭头 + 双行大字。动效都很慢：外圈弧 4°/秒转、中心光晕 7 秒一呼吸（±0.03）、选中时箭头沿方向 3.2 秒往复 2.5 像素；
## 减少动态效果全部静止
static func _draw_deploy(ci: CanvasItem, o: Vector2, k: float, font: Font, water: float, a: float, now: float, rm: bool, shared_ul := false) -> void:
	var w := _ease(water)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	var cc: Vector2 = P.call(224, 80)
	var breathe := 0.0 if rm else 0.03 * sin(now * TAU / 7.0)
	var gr := 96.0 * k
	ci.draw_texture_rect(_glow(), Rect2(cc - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, _fa(Color(0.43, 0.82, 0.9), a * (0.14 + 0.1 * w + breathe)))
	var rot := 0.0 if rm else fmod(now * 4.0, 360.0)
	for seg in [[76, 197, 342], [86, 12, 123], [67, 16, 126], [82, 133, 174]]:
		_arc(ci, cc, seg[0] * k, seg[1] + rot, seg[2] + rot, _fa(Color(0.365, 0.592, 0.667), a), 1.0)
	var tick: Color = Color(0.333, 0.471, 0.541).lerp(Color(0.561, 0.827, 0.875), w)
	for i in 28:
		var g := deg_to_rad(-78.0 + i * 5.4)
		var lng := i % 7 == 0
		var dv := Vector2(cos(g), sin(g))
		ci.draw_line(cc + dv * (70.0 if lng else 73.0) * k, cc + dv * 82.0 * k, _fa(tick, a), 1.2 if lng else 1.0, true)
	_arc(ci, cc, 76.0 * k, -78.0, -78.0 + lerpf(22.0, 58.0, w), _fa(C, a), maxf(1.5, 2.4 * k))
	var nudge := Vector2(1, -1).normalized() * (0.0 if rm else 2.5 * w * (0.5 + 0.5 * sin(now * TAU / 3.2)))
	ci.draw_line(P.call(194, 126) + nudge, P.call(258, 62) + nudge, _fa(C, a), maxf(1.5, 2.4 * k), true)
	ci.draw_colored_polygon(PackedVector2Array([P.call(266, 54) + nudge, P.call(240, 60) + nudge, P.call(260, 80) + nudge]), _fa(C, a))
	ci.draw_circle(P.call(190, 130), 4.0 * k, _fa(C, a))
	var fs := int(round(50 * k))
	if UI.Loc.en():   # 英文版：一行「Deploy」（官方用词），不拆两行
		_spaced(ci, font, P.call(8, 44), "Deploy", fs, _fa(Color.WHITE, a), 1.0 * k)
	elif UI.Loc.ja():   # 日文版：日服出撃按钮「作戦開始」，同中文拆两行
		_spaced(ci, font, P.call(8, 14), "作戦", fs, _fa(Color.WHITE, a), 4.0 * k)
		_spaced(ci, font, P.call(34, 74), "開始", fs, _fa(Color.WHITE, a), 4.0 * k)
	elif UI.Loc.ko():   # 韩文版：韩服出击按钮「작전 개시」，同中文拆两行
		_spaced(ci, font, P.call(8, 14), "작전", fs, _fa(Color.WHITE, a), 4.0 * k)
		_spaced(ci, font, P.call(34, 74), "개시", fs, _fa(Color.WHITE, a), 4.0 * k)
	else:
		_spaced(ci, font, P.call(8, 14), "集结", fs, _fa(Color.WHITE, a), 4.0 * k)
		_spaced(ci, font, P.call(34, 74), "出发", fs, _fa(Color.WHITE, a), 4.0 * k)
	ci.draw_colored_polygon(PackedVector2Array([P.call(12, 142), P.call(84, 142), P.call(78, 158), P.call(12, 158)]), _fa(C, a))
	_en(ci, font, P.call(18, 144), "DEPLOY", int(round(10 * k)), _fa(INK, a), 3.0 * k)
	if not shared_ul:   # m2：底线移到副出发下方共用
		ci.draw_line(P.call(11, 168), P.call(11 + 161.0 * lerpf(0.55, 1.0, w), 168), _fa(L.lerp(C, w), a), maxf(1.0, 1.3 * k))


static func _draw_foot(ci: CanvasItem, f: Dictionary, font: Font, water: Array, a: float) -> void:
	var o: Vector2 = f.o
	var k: float = f.k
	ci.draw_line(o, o + Vector2(250, 0) * k, _fa(Color(0.149, 0.224, 0.29), a), 1.0)
	var fs := int(round(15 * k))
	for j in f.ids.size():
		var id: int = f.ids[j]
		var x: float = f.xs[j][0]
		var tw: float = f.xs[j][1]
		if j > 0:
			_txt(ci, font, o + Vector2(x - 19.0, 13) * k, "/", int(round(12 * k)), _fa(Color(0.231, 0.333, 0.4), a))
		var w := _ease(water[id])
		_txt(ci, font, o + Vector2(x, 12) * k, item(id).cn, fs, _fa(Color(0.776, 0.831, 0.863).lerp(Color.WHITE, w), a))
		if w > 0.0:
			ci.draw_line(o + Vector2(x, 36) * k, o + Vector2(x + tw * w, 36) * k, _fa(C, a), 2.0)


# ---------------------------------------------------------------- 危机合约入口（docs/425 §10.3，12-09）
## 合约通道专属配色例外（§10.2.2）：黑 / 白 / 信号红，不用标题的青色。桌面 = 圆盘右侧中号块（三角徽记 + 名 + 最高合约等级 + 三角链），
## 紧凑 = 集结出发正下方一行（三角徽记 + 名 + 「最高 N」）。未开放：暗灰空盾 +「通关常规后开放」，点了只抖一下（title 底部给提示）。
## 动效（docs/62 合约通道：三角为母题，不与标题青色底条混用）：
##   悬停 / 焦点：信号红斜块从左扫入（T2，跟 water）、底部三角链按 steps 逐个点亮、徽记内三角翻成白；
##   按下：整块下沉 2 像素 + 白闪（T1 120 ms）；未开放时按下：水平抖动 0.32 秒（减少动态效果时不抖，只闪）。
## st.cc：{open, best, press（按下时刻，title.t）, deny（被拒时刻）}
const CC_RED := Color(0.784, 0.157, 0.176)      # #c8282d 原作危机合约红（与 contract_ui.RED 同）
const CC_RED_HI := Color(0.925, 0.29, 0.275)
const CC_INK := Color(0.07, 0.07, 0.078)
const CC_GREY := Color(0.627, 0.627, 0.659)


static func _draw_cc(ci: CanvasItem, cc: Dictionary, font: Font, water: float, a: float, st: Dictionary) -> void:
	var info: Dictionary = st.get("cc", {})
	var open: bool = info.get("open", false)
	var best: int = int(info.get("best", 0))
	var now: float = st.now
	var rm: bool = st.rm
	var k: float = cc.k
	var row: bool = cc.row
	var w := _ease(water)
	var r: Rect2 = cc.r
	var off := Vector2(-float(st.get("slide", 0.0)) * (1.0 - a), 0.0)
	var pt: float = now - float(info.get("press", -9.0))
	var dt: float = now - float(info.get("deny", -9.0))
	if pt >= 0.0 and pt < 0.12 and not rm:
		off.y += 2.0 * k
	if dt >= 0.0 and dt < 0.32 and not rm:
		off.x += round(sin(dt * 55.0) * 5.0 * k * (1.0 - dt / 0.32))
	r.position += off
	var o := r.position
	var sz := r.size
	if bool(cc.get("pair", false)):
		_draw_cc_pair(ci, cc.r.position, cc.k, font, water, a, st)
		return
	if bool(cc.get("n1", false)) or bool(cc.get("n3", false)):
		var shp2: PackedVector2Array
		if bool(cc.get("n1", false)):
			shp2 = _cc_n1(ci, o, sz, font, open, best, w, a, now, rm, cc.dO + off, float(cc.dk), _ease(float(st.water[0])))
		else:
			shp2 = _cc_n3(ci, o, sz, font, open, best, w, a, now, rm)
		if pt >= 0.0 and pt < 0.12:
			ci.draw_colored_polygon(shp2, Color(1, 1, 1, a * 0.35 * (1.0 - pt / 0.12)))
		elif dt >= 0.0 and dt < 0.12:
			ci.draw_colored_polygon(shp2, Color(CC_RED_HI, a * 0.3 * (1.0 - dt / 0.12)))
		return
	if bool(cc.get("m2", false)):
		_draw_cc_m2(ci, cc.r, font, water, a, st, st.water[0])
		return
	var sty := cc_style()
	if not row and sty in ["a", "b", "c", "d", "a1", "a2"]:   # 12-09 外观方向审阅（--ccstyle）
		var shp: PackedVector2Array
		match sty:
			"a":
				shp = _cc_a(ci, o, sz, font, open, best, w, a, now, rm)
			"b":
				shp = _cc_b(ci, o, sz, font, open, best, w, a, now, rm)
			"d":
				shp = _cc_d(ci, o, sz, font, open, best, w, a, now, rm)
			"a1":
				shp = _cc_a1(ci, o, sz, font, open, best, w, a, now, rm)
			"a2":
				shp = _cc_a2(ci, o, sz, font, open, best, w, a, now, rm)
			_:
				shp = _cc_c(ci, o, sz, font, open, best, w, a, now, rm)
		if pt >= 0.0 and pt < 0.12:
			ci.draw_colored_polygon(shp, Color(1, 1, 1, a * 0.35 * (1.0 - pt / 0.12)))
		elif dt >= 0.0 and dt < 0.12:
			ci.draw_colored_polygon(shp, Color(CC_RED_HI, a * 0.3 * (1.0 - dt / 0.12)))
		return
	var cut := minf(12.0 * k, sz.y * 0.22)
	var shape := PackedVector2Array([o + Vector2(cut, 0), o + Vector2(sz.x, 0), o + Vector2(sz.x, sz.y - cut), o + Vector2(sz.x - cut, sz.y), o + Vector2(0, sz.y), o + Vector2(0, cut)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a * (0.8 + 0.12 * w)))
	# 悬停：信号红斜块从左扫入（右缘斜切，像原作合约选中横带）
	if sz.x * w > cut + 2.0:   # 太窄时多边形会自交，先不画
		var sw := sz.x * w
		var sk := sz.y * 0.35
		var band := PackedVector2Array([o + Vector2(0, cut), o + Vector2(cut, 0), o + Vector2(sw, 0), o + Vector2(maxf(0.0, sw - sk), sz.y), o + Vector2(0, sz.y)])
		ci.draw_colored_polygon(band, _fa(CC_RED if open else Color(0.3, 0.3, 0.33), a * 0.3 * w))
	var edge := _fa((CC_RED if open else Color(0.36, 0.36, 0.4)).lerp(CC_RED_HI if open else CC_GREY, w), a)
	var loop := shape.duplicate()
	loop.append(shape[0])
	ci.draw_polyline(loop, edge, maxf(1.0, 1.3 * k))
	ci.draw_rect(Rect2(o + Vector2(0, cut), Vector2(4.0 * k, sz.y - cut)), _fa(CC_RED_HI if open else Color(0.36, 0.36, 0.4), a))
	# 徽记：信号红实心三角 + 内三角（悬停翻白）；未开放 = 暗灰空盾
	var tc := Vector2(o.x + (sz.y * 0.5 + 8.0 * k if row else 42.0 * k), o.y + sz.y * 0.5)
	var ts := (sz.y * 0.34) if row else 26.0 * k
	if open:
		ci.draw_colored_polygon(PackedVector2Array([tc + Vector2(0, -ts), tc + Vector2(ts * 1.1, ts * 0.85), tc + Vector2(-ts * 1.1, ts * 0.85)]), _fa(CC_RED, a))
		var it := ts * 0.42
		var ic := tc + Vector2(0, ts * 0.28)
		ci.draw_colored_polygon(PackedVector2Array([ic + Vector2(0, -it), ic + Vector2(it * 1.1, it * 0.85), ic + Vector2(-it * 1.1, it * 0.85)]), _fa(CC_INK.lerp(Color.WHITE, w), a))
	else:
		var sh := PackedVector2Array([tc + Vector2(-ts, -ts * 0.9), tc + Vector2(ts, -ts * 0.9), tc + Vector2(ts, ts * 0.1), tc + Vector2(0, ts), tc + Vector2(-ts, ts * 0.1), tc + Vector2(-ts, -ts * 0.9)])
		ci.draw_polyline(sh, _fa(Color(0.42, 0.42, 0.46), a), maxf(1.0, 1.6 * k))
	var tx := tc.x + ts * 1.1 + 14.0 * k
	var cn_col := Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.6, 0.6, 0.64)
	var right := o.x + sz.x - 14.0 * k
	if row:
		var fs := int(round(20 * k))
		var cw := _txt(ci, font, Vector2(tx, o.y + (sz.y - fs * 1.3) * 0.5), "危机合约", fs, _fa(cn_col, a))
		var vs := ("最高 %d" % best if best > 0 else "最高 —") if open else "通关常规后开放"
		var vfs := int(round((18 if open else 13) * k))
		if Cfg.phone_ui():
			vfs = UI.phone_body_step(vfs)   # 和 _txt 画时同一字号，量宽才对
		var vw: float = font.get_string_size(UI.Loc.s(vs), HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x
		_txt(ci, font, Vector2(right - vw, o.y + (sz.y - vfs * 1.3) * 0.5), vs, vfs, _fa(Color.WHITE if open and best > 0 else CC_GREY, a))
		var efs := int(round(8 * k))
		var ew := UI.cond(font).get_string_size("CONTINGENCY", HORIZONTAL_ALIGNMENT_LEFT, -1, efs).x + 11.0 * 2.0 * k
		if not UI.Loc.en() and tx + cw + 8.0 * k + ew < right - vw - 12.0 * k:   # 装饰小英文放不下（手机字号放大后）就不画
			_en(ci, font, Vector2(tx + cw + 8.0 * k, o.y + sz.y * 0.5 - 4.0 * k), "CONTINGENCY", efs, _fa(CC_GREY, a), 2.0 * k)
	else:
		var cw2 := _txt(ci, font, Vector2(tx, o.y + 16.0 * k), "危机合约", int(round(22 * k)), _fa(cn_col, a))
		if not UI.Loc.en():
			_en(ci, font, Vector2(tx + 1.0, o.y + 47.0 * k), "CONTINGENCY", int(round(8 * k)), _fa(CC_RED_HI if open else CC_GREY, a), 2.4 * k)
		if not open:
			_txt(ci, font, Vector2(tx, o.y + 64.0 * k), "通关常规后开放", int(round(12 * k)), _fa(CC_GREY, a))
		# 右上：最高合约等级（没有纪录写「—」）
		var lfs := int(round(10 * k))
		var lw: float = font.get_string_size(UI.Loc.s("最高等级"), HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
		_txt(ci, font, Vector2(right - lw, o.y + 12.0 * k), "最高等级", lfs, _fa(CC_GREY, a))
		var vs2 := str(best) if open and best > 0 else "—"
		var vfs2 := int(round(32 * k))
		var vw2: float = font.get_string_size(vs2, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs2).x
		var vcol := Color.WHITE if open and best > 0 else Color(0.45, 0.45, 0.5)
		ci.draw_string(font, Vector2(right - vw2, o.y + 30.0 * k + font.get_ascent(vfs2) * 0.8), vs2, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs2, _fa(vcol, a))
		# 底部三角链：悬停时按 steps 逐个点亮（▲▼ 交替，原作危机等级刻度的读法）
		if open:
			var n := 9
			var lit := int(floor(w * n + 0.001)) if not rm else (n if w > 0.5 else 0)
			var u := 7.0 * k
			var cy := o.y + sz.y - 12.0 * k
			var x0 := tx
			for i in n:
				var cx := x0 + i * u * 1.2
				var up := i % 2 == 0
				var col := CC_RED_HI if i < lit else Color(0.24, 0.24, 0.27)
				var pts := PackedVector2Array([Vector2(cx, cy + (u * 0.5 if up else -u * 0.5)), Vector2(cx + u, cy + (u * 0.5 if up else -u * 0.5)), Vector2(cx + u * 0.5, cy + (-u * 0.5 if up else u * 0.5))])
				ci.draw_colored_polygon(pts, _fa(col, a))
	# 按下：白闪（T1）
	if pt >= 0.0 and pt < 0.12:
		ci.draw_colored_polygon(shape, Color(1, 1, 1, a * 0.35 * (1.0 - pt / 0.12)))
	elif dt >= 0.0 and dt < 0.12:
		ci.draw_colored_polygon(shape, Color(CC_RED_HI, a * 0.3 * (1.0 - dt / 0.12)))


## ── 12-09 右下角入口外观方向（审阅用，--ccstyle=a|b|c；选定后只留一套） ──
## 共同：信号红 + 黑、红三角徽记、最高等级大数字；线条整像素（轴向线用 draw_rect，斜线 2 像素无抗锯齿）；静止时一种微动、悬停时结构展开 / 点亮。
## 返回外形多边形（按下白闪 / 拒绝红闪用）
static var _cc_style := "?"


static func cc_style() -> String:
	if _cc_style == "?":
		_cc_style = ""
		for a in Cfg.dev_args():
			if a.begins_with("--ccstyle="):
				_cc_style = a.substr(10)
	return _cc_style


static func _sn(v: Vector2) -> Vector2:
	return Vector2(round(v.x), round(v.y))


static func _hl(ci: CanvasItem, p: Vector2, ln: float, col: Color, t := 2.0) -> void:   # 横线（整像素）
	ci.draw_rect(Rect2(_sn(p), Vector2(round(ln), t)), col)


static func _vl(ci: CanvasItem, p: Vector2, ln: float, col: Color, t := 2.0) -> void:   # 竖线（整像素）
	ci.draw_rect(Rect2(_sn(p), Vector2(t, round(ln))), col)


static func _poly_line(ci: CanvasItem, pts: PackedVector2Array, col: Color, closed := true) -> void:
	var q := PackedVector2Array()
	for p in pts:
		q.append(_sn(p))
	if closed:
		q.append(q[0])
	ci.draw_polyline(q, col, 2.0, false)


static func _tri(ci: CanvasItem, c: Vector2, s: float, col: Color, down := false) -> void:
	var d := -1.0 if down else 1.0
	ci.draw_colored_polygon(PackedVector2Array([_sn(c + Vector2(0, -s * d)), _sn(c + Vector2(s * 1.1, s * 0.85 * d)), _sn(c + Vector2(-s * 1.1, s * 0.85 * d))]), col)


static func _emblem(ci: CanvasItem, c: Vector2, s: float, open: bool, w: float, a: float) -> void:
	if open:
		_tri(ci, c, s, _fa(CC_RED, a))
		_tri(ci, c + Vector2(0, s * 0.28), s * 0.42, _fa(CC_INK.lerp(Color.WHITE, w), a))
	else:
		_poly_line(ci, PackedVector2Array([c + Vector2(-s, -s * 0.9), c + Vector2(s, -s * 0.9), c + Vector2(s, s * 0.1), c + Vector2(0, s), c + Vector2(-s, s * 0.1)]), _fa(Color(0.42, 0.42, 0.46), a))


static func _big_num(ci: CanvasItem, font: Font, right_x: float, top_y: float, s: String, fs: int, col: Color) -> float:
	var vw: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, _sn(Vector2(right_x - vw, top_y + font.get_ascent(fs) * 0.8)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return vw


## A「终端接口」：台阶形机身（左低右高）+ 右侧红色读数仓 + 读数仓下刻度尺（红游标逐格跳）+ 四角外括号 + 左侧引线。
## 悬停：外括号向外张开并转红、刻度尺整条点亮、徽记内三角翻白
static func _cc_a(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var P := func(x: float, y: float) -> Vector2: return _sn(o + Vector2(x, y))
	var shape := PackedVector2Array([P.call(0, 12), P.call(136, 12), P.call(148, 0), P.call(W, 0), P.call(W, H - 14), P.call(W - 14, H), P.call(18, H), P.call(0, H - 18)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a * 0.9))
	var red := CC_RED if open else Color(0.3, 0.3, 0.33)
	var hi := CC_RED_HI if open else CC_GREY
	# 读数仓：红色斜切块
	var bay := PackedVector2Array([P.call(176, 8), P.call(W - 8, 8), P.call(W - 8, 60), P.call(168, 60)])
	ci.draw_colored_polygon(bay, _fa(red, a))
	_txt(ci, font, P.call(178, 11), "最高等级", 10, _fa(CC_INK, a))
	_big_num(ci, font, o.x + W - 14, o.y + 22, str(best) if open and best > 0 else "—", 34, _fa(Color.WHITE, a))
	# 刻度尺：11 格，每 5 格长刻度；红游标每 0.4 秒跳一格（减少动态效果时停在等级对应位置）
	var rx := o.x + 172.0
	var ry := o.y + H - 26.0
	for i in 11:
		var lng := i % 5 == 0
		_vl(ci, Vector2(rx + i * 6.0, ry + (0.0 if lng else 4.0)), 8.0 if lng else 4.0, _fa(Color(0.36, 0.36, 0.4).lerp(hi, w), a), 1.0 if not lng else 2.0)
	_hl(ci, Vector2(rx, ry + 8.0), 62.0, _fa(Color(0.36, 0.36, 0.4).lerp(hi, w), a), 1.0)
	if open:
		var step := (best % 11) if rm else int(now / 0.4) % 11
		_tri(ci, Vector2(rx + step * 6.0 + 1.0, ry - 5.0), 3.0, _fa(CC_RED_HI, a), true)
	# 外框线
	_poly_line(ci, shape, _fa(red.lerp(hi, w), a))
	# 四角外括号（悬停张开 6 → 10 像素）
	var g := roundf(lerpf(6.0, 10.0, w))
	var bc := _fa(Color(0.45, 0.45, 0.5).lerp(hi, w), a)
	var L := 12.0
	_hl(ci, o + Vector2(-g, -g), L, bc); _vl(ci, o + Vector2(-g, -g), L, bc)
	_hl(ci, o + Vector2(W + g - L + 2, -g), L, bc); _vl(ci, o + Vector2(W + g, -g), L, bc)
	_hl(ci, o + Vector2(-g, H + g), L, bc); _vl(ci, o + Vector2(-g, H + g - L + 2), L, bc)
	_hl(ci, o + Vector2(W + g - L + 2, H + g), L, bc); _vl(ci, o + Vector2(W + g, H + g - L + 2), L, bc)
	# 左侧引线：机身中线向左 30 像素 + 两个刻度 + 末端方点
	var ly := o.y + 54.0
	_hl(ci, Vector2(o.x - 30.0 - g, ly), 30.0 + g, bc)
	_vl(ci, Vector2(o.x - 14.0 - g, ly - 3.0), 8.0, bc, 1.0)
	ci.draw_rect(Rect2(_sn(Vector2(o.x - 36.0 - g, ly - 2.0)), Vector2(6, 6)), _fa(red.lerp(hi, w), a))
	# 徽记 + 名称
	_emblem(ci, o + Vector2(38, 60), 22.0, open, w, a)
	_txt(ci, font, P.call(70, 22), "危机合约", 22, _fa(Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.6, 0.6, 0.64), a))
	if not UI.Loc.en():
		_en(ci, font, P.call(71, 52), "CONTINGENCY", 8, _fa(hi, a), 1.2)
	if not open:
		_txt(ci, font, P.call(70, 66), "通关常规后开放", 12, _fa(CC_GREY, a))
	return shape


## B「三角骨架」：平行四边形机身，红三角徽记冲出上沿；上沿架一条三角桁架（▲▼ 交替，一格红光沿桁架走）；
## 右侧红色斜隔条后放大号等级；底下一条红色斜脚。悬停：桁架逐格填满、斜脚伸到全长
static func _cc_b(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var P := func(x: float, y: float) -> Vector2: return _sn(o + Vector2(x, y))
	var red := CC_RED if open else Color(0.3, 0.3, 0.33)
	var hi := CC_RED_HI if open else CC_GREY
	var dim := Color(0.24, 0.24, 0.27)
	var shape := PackedVector2Array([P.call(18, 8), P.call(W, 8), P.call(W - 18, H), P.call(0, H)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a * 0.9))
	_poly_line(ci, shape, _fa(red.lerp(hi, w), a))
	# 桁架：上弦 y = -6，下弦 = 机身上沿 y = 8，斜杆每 12 像素；三角里一格红光走动
	var x0 := 92.0
	var n := 12
	var cell := (W - 6.0 - x0) / n
	var lit := int(floor(w * n + 0.001)) if not rm else (n if w > 0.5 else 0)
	var walker := -1 if (rm or not open) else int(now / 0.12) % (n + 6)
	for i in n:
		var xa := x0 + i * cell
		var up := i % 2 == 0
		var tri := PackedVector2Array([P.call(xa, 8 if up else -6), P.call(xa + cell, 8 if up else -6), P.call(xa + cell * 0.5, -6 if up else 8)])
		if i < lit or i == walker:
			ci.draw_colored_polygon(tri, _fa(CC_RED_HI if i < lit else CC_RED, a))
		_poly_line(ci, tri, _fa(dim.lerp(hi, w * 0.6), a))
	_hl(ci, o + Vector2(x0, -6), W - 6.0 - x0, _fa(red.lerp(hi, w), a))
	# 红色斜脚：底边下方 4 像素一条，悬停伸长
	var fl := lerpf(W * 0.45, W - 4.0, w)
	ci.draw_colored_polygon(PackedVector2Array([P.call(-2, H + 4), P.call(fl, H + 4), P.call(fl - 4, H + 8), P.call(-6, H + 8)]), _fa(red.lerp(hi, w), a))
	# 徽记冲出上沿
	_emblem(ci, o + Vector2(42, 44), 26.0, open, w, a)
	# 名称
	_txt(ci, font, P.call(76, 30), "危机合约", 22, _fa(Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.6, 0.6, 0.64), a))
	if not UI.Loc.en():
		_en(ci, font, P.call(77, 60), "CONTINGENCY", 8, _fa(hi, a), 1.2)
	if not open:
		_txt(ci, font, P.call(76, 74), "通关常规后开放", 12, _fa(CC_GREY, a))
	# 红色斜隔条 + 等级
	ci.draw_colored_polygon(PackedVector2Array([P.call(184, 18), P.call(190, 18), P.call(180, H - 10), P.call(174, H - 10)]), _fa(red.lerp(hi, w), a))
	_txt(ci, font, P.call(190, 20), "最高等级", 10, _fa(CC_GREY, a))
	_big_num(ci, font, o.x + W - 24, o.y + 38, str(best) if open and best > 0 else "—", 36, _fa(Color.WHITE if open and best > 0 else Color(0.45, 0.45, 0.5), a))
	return shape


## C「错位双层」：后层红板（斜纹）向右下错开 8 像素露边，前层黑板左缘 V 形缺口；
## 上沿一条刻度引线向左伸出 96 像素，末端红方点；等级数字压在前板右缘、越出边框；前板内一条扫描线自上而下走。
## 悬停：前板向左上抬 4 像素（红层露得更多）、引线刻度逐个点亮
static func _cc_c(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var red := CC_RED if open else Color(0.3, 0.3, 0.33)
	var hi := CC_RED_HI if open else CC_GREY
	# 后层：红板 + 斜纹（45°，每 6 像素一条暗线，按矩形裁剪）
	var bo := _sn(o + Vector2(8, 8))
	ci.draw_rect(Rect2(bo, Vector2(W - 8, H - 8)), _fa(red, a))
	var bw := W - 8.0
	var bh := H - 8.0
	var s := 0.0
	while s < bw + bh:
		var p1 := Vector2(minf(s, bw), maxf(0.0, s - bw))
		var p2 := Vector2(maxf(0.0, s - bh), minf(s, bh))
		ci.draw_line(bo + p1, bo + p2, _fa(Color(0.5, 0.08, 0.1), a), 2.0, false)
		s += 8.0
	# 前层（悬停抬 4 像素）
	var lift := roundf(4.0 * w)
	var fo := _sn(o + Vector2(-lift, -lift))
	var P := func(x: float, y: float) -> Vector2: return fo + Vector2(x, y)
	var shape := PackedVector2Array([P.call(14, 0), P.call(W - 8, 0), P.call(W - 8, H - 22), P.call(W - 22, H - 8), P.call(0, H - 8), P.call(0, 58), P.call(8, 46), P.call(0, 34), P.call(0, 14)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a))
	_poly_line(ci, shape, _fa(Color(0.36, 0.36, 0.4).lerp(hi, w), a))
	# 扫描线：前板内自上而下 2.4 秒一趟，2 像素整像素步进
	if open and not rm:
		var sy := fmod(now, 2.4) / 2.4 * (H - 12.0)
		_hl(ci, P.call(10, 2 + round(sy / 2.0) * 2.0), W - 20.0, _fa(CC_RED_HI, a * 0.22))
	# 刻度引线：前板上沿左端向左上 45° 折出，再水平伸 96 像素
	var lc := Color(0.45, 0.45, 0.5)
	var k0: Vector2 = P.call(14, 0)
	ci.draw_line(k0, k0 + Vector2(-10, -10), _fa(lc.lerp(hi, w), a), 2.0, false)
	_hl(ci, k0 + Vector2(-106, -11), 96.0, _fa(lc.lerp(hi, w), a))
	var nt := 8
	var lit := int(floor(w * nt + 0.001))
	for i in nt:
		var tx := k0.x - 18.0 - i * 11.0
		_vl(ci, Vector2(tx, k0.y - 17.0), 5.0, _fa(CC_RED_HI if i < lit else lc, a), 2.0)
	ci.draw_rect(Rect2(k0 + Vector2(-114, -14), Vector2(8, 8)), _fa(red.lerp(hi, w), a))
	# 徽记 + 名称
	_emblem(ci, P.call(36, 56), 22.0, open, w, a)
	_txt(ci, font, P.call(68, 16), "危机合约", 22, _fa(Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.6, 0.6, 0.64), a))
	if not UI.Loc.en():
		_en(ci, font, P.call(69, 46), "CONTINGENCY", 8, _fa(hi, a), 1.6)
	if not open:
		_txt(ci, font, P.call(68, 62), "通关常规后开放", 12, _fa(CC_GREY, a))
	_txt(ci, font, P.call(W - 74, 10), "最高等级", 10, _fa(CC_GREY, a))
	# 等级：压在前板右缘，越出边框落到红层上
	_big_num(ci, font, fo.x + W + 4, fo.y + 30, str(best) if open and best > 0 else "—", 46, _fa(Color.WHITE if open and best > 0 else Color(0.55, 0.55, 0.6), a))
	return shape


## D「阶梯」（12-09 用户：阶梯状、P5 那种张扬感 + 本作合约红黑）：三层斜切板一级级向左下错开成台阶，
## 每层带实心黑投影；顶层黑板写 CONTINGENCY + 三角链，中层红板写「危机合约」（逐字大小 / 高低错落），底层黑板放徽记；
## 右侧一块白色不规则多边形压住中下两层，黑色大号等级数字。微动：红板上一道白色斜光 3 秒扫过一次。
## 悬停：台阶向左张开（每级多错 6 像素）、白块外扩一圈红边、三角链点亮
static func _cc_d(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var red := CC_RED if open else Color(0.3, 0.3, 0.33)
	var hi := CC_RED_HI if open else CC_GREY
	var sh := Color(0, 0, 0, 0.85)
	var fan := roundf(6.0 * w)
	var P := func(x: float, y: float) -> Vector2: return _sn(o + Vector2(x, y))
	# 三级台阶（左缘一级比一级靠左，左右两缘都斜切）
	var t1 := PackedVector2Array([P.call(104 - fan, -6), P.call(W + 6, -6), P.call(W + 2, 26), P.call(96 - fan, 26)])
	var t2 := PackedVector2Array([P.call(62 - fan * 2, 22), P.call(W - 2, 22), P.call(W - 8, 64), P.call(52 - fan * 2, 64)])
	var t3 := PackedVector2Array([P.call(18 - fan * 3, 60), P.call(W - 12, 60), P.call(W - 18, H + 2), P.call(6 - fan * 3, H + 2)])
	for t in [t3, t2, t1]:
		var s := PackedVector2Array()
		for p in t:
			s.append(p + Vector2(5, 5))
		ci.draw_colored_polygon(s, _fa(sh, a))
	ci.draw_colored_polygon(t3, _fa(CC_INK, a))
	_poly_line(ci, t3, _fa(Color(0.36, 0.36, 0.4).lerp(hi, w), a))
	ci.draw_colored_polygon(t2, _fa(red.lerp(hi, w * 0.5), a))
	_hl(ci, o + Vector2(62 - fan * 2, 22), W - 64 + fan * 2, _fa(Color.WHITE, a))   # 红板上沿白边
	# 白色斜光（红板内，3 秒一趟；减少动态效果时不扫）
	if open and not rm:
		var gx := fmod(now, 3.0) / 3.0 * (W + 120.0) - 40.0
		if gx > 60.0 - fan * 2 and gx < W - 20.0:
			ci.draw_colored_polygon(PackedVector2Array([P.call(gx + 10, 24), P.call(gx + 16, 24), P.call(gx + 6, 62), P.call(gx, 62)]), _fa(Color.WHITE, a * 0.85))
	ci.draw_colored_polygon(t1, _fa(CC_INK, a))
	_poly_line(ci, t1, _fa(red.lerp(hi, w), a))
	# 顶层：CONTINGENCY + 三角链（悬停逐个点亮）
	if not UI.Loc.en():
		_en(ci, font, P.call(112 - fan, 2), "CONTINGENCY", 8, _fa(Color.WHITE, a), 1.4)
	var n := 6
	var lit := int(floor(w * n + 0.001)) if not rm else (n if w > 0.5 else 0)
	for i in n:
		_tri(ci, o + Vector2(116 - fan + i * 9.0, 19), 3.0, _fa(CC_RED_HI if i < lit else Color(0.3, 0.3, 0.33), a), i % 2 == 1)
	# 中层：「危机合约」逐字错落（白字 + 黑投影）
	var chars := ["危", "机", "合", "约"]
	var sizes := [24, 20, 22, 20]
	var dys := [-3, 3, -1, 2]
	var cx := o.x + 66.0 - fan * 2
	var cn_col := Color.WHITE if open else Color(0.75, 0.75, 0.78)
	for i in 4:
		var fs: int = sizes[i]
		var top: float = o.y + 43.0 - fs * 0.62 + float(dys[i])
		_txt(ci, font, _sn(Vector2(cx + 2, top + 2)), chars[i], fs, _fa(CC_INK, a))
		cx += _txt(ci, font, _sn(Vector2(cx, top)), chars[i], fs, _fa(cn_col, a)) + 1.0
	# 底层：徽记 + 小字
	_emblem(ci, o + Vector2(36 - fan * 3, 82), 14.0, open, w, a)
	_txt(ci, font, P.call(58 - fan * 3, 72), "最高等级" if open else "通关常规后开放", 11, _fa(CC_GREY.lerp(Color.WHITE, w), a))
	# 右侧白块（不规则六边形）+ 黑色大号等级
	var bx := W - 66.0
	var wb := PackedVector2Array([P.call(bx + 6, 16), P.call(W + 4, 10), P.call(W + 10, 54), P.call(W - 2, 98), P.call(bx - 4, 104), P.call(bx - 10, 58)])
	if w > 0.0:
		var g := PackedVector2Array()
		var c := (wb[0] + wb[3]) * 0.5
		for p in wb:
			g.append(_sn(p + (p - c).normalized() * 4.0 * w))
		ci.draw_colored_polygon(g, _fa(hi, a))
	var ws := PackedVector2Array()
	for p in wb:
		ws.append(p + Vector2(5, 5))
	ci.draw_colored_polygon(ws, _fa(sh, a))
	ci.draw_colored_polygon(wb, _fa(Color(0.9, 0.9, 0.91) if open else Color(0.62, 0.62, 0.65), a))
	_big_num(ci, font, o.x + W + 2, o.y + 34, str(best) if open and best > 0 else "—", 40, _fa(CC_INK, a))
	return t2


## A 重排（12-09 用户选 A「终端接口」，嫌排版怪）：共用 —— 面板 = 外框矩形，左上 / 右下斜切 12；四角外括号离面板四边同距 4（悬停 6、转红）；
## 左侧引线从面板左缘中点伸出 18 像素，端点一个 6×6 节点
static func _cc_frame(ci: CanvasItem, o: Vector2, sz: Vector2, open: bool, w: float, a: float) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var red := CC_RED if open else Color(0.3, 0.3, 0.33)
	var hi := CC_RED_HI if open else CC_GREY
	var P := func(x: float, y: float) -> Vector2: return _sn(o + Vector2(x, y))
	var shape := PackedVector2Array([P.call(12, 0), P.call(W, 0), P.call(W, H - 12), P.call(W - 12, H), P.call(0, H), P.call(0, 12)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a * 0.92))
	_poly_line(ci, shape, _fa(red.lerp(hi, w), a))
	var g := 4.0 + roundf(2.0 * w)
	var bc := _fa(Color(0.45, 0.45, 0.5).lerp(hi, w), a)
	var L := 12.0
	var x0 := -g - 2.0
	var y0 := -g - 2.0
	var x1 := W + g
	var y1 := H + g
	_hl(ci, o + Vector2(x0, y0), L, bc); _vl(ci, o + Vector2(x0, y0), L, bc)
	_hl(ci, o + Vector2(x1 + 2.0 - L, y0), L, bc); _vl(ci, o + Vector2(x1, y0), L, bc)
	_hl(ci, o + Vector2(x0, y1), L, bc); _vl(ci, o + Vector2(x0, y1 + 2.0 - L), L, bc)
	_hl(ci, o + Vector2(x1 + 2.0 - L, y1), L, bc); _vl(ci, o + Vector2(x1, y1 + 2.0 - L), L, bc)
	var ly := roundf(H * 0.5) - 1.0
	_hl(ci, o + Vector2(-18, ly), 18.0, _fa(red.lerp(hi, w), a))
	ci.draw_rect(Rect2(_sn(o + Vector2(-24, ly - 2)), Vector2(6, 6)), _fa(red.lerp(hi, w), a))
	return shape


static func _txt_w(font: Font, s: String, fs: int) -> float:
	return font.get_string_size(UI.Loc.s(s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## A1 三栏：上下内边距 10、内容带 y 10..H-14；左栏红三角（高度撑满内容带）、中栏「危机合约」+ CONTINGENCY 左对齐、
## 右栏等高红色数字块（「最高等级」小标在上、数字居中在下）；底边内侧一条刻度装饰线，红游标逐格跳（微动），悬停整条点亮
static func _cc_a1(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var hi := CC_RED_HI if open else CC_GREY
	var shape := _cc_frame(ci, o, sz, open, w, a)
	var top := 10.0
	var bot := H - 16.0
	var mid := (top + bot) * 0.5
	# 左栏
	var ts := 22.0
	_emblem(ci, o + Vector2(33, roundf(mid + 0.075 * ts)), ts, open, w, a)
	# 中栏（标题组整体竖直居中）
	var tfs := 24
	var efs := 9
	var gh := tfs * 1.25 + 4.0 + efs * 1.3
	var gy := roundf(mid - gh * 0.5)
	_txt(ci, font, o + Vector2(62, gy), "危机合约", tfs, _fa(Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.6, 0.6, 0.64), a))
	if not UI.Loc.en():
		_en(ci, font, o + Vector2(63, gy + tfs * 1.25 + 4.0), "CONTINGENCY", efs, _fa(hi, a), 1.4)
	# 右栏：等高数字块
	var bw := 64.0
	var bx := W - 10.0 - bw
	ci.draw_rect(Rect2(_sn(o + Vector2(bx, top)), Vector2(bw, bot - top)), _fa((CC_RED if open else Color(0.3, 0.3, 0.33)).lerp(hi, w * 0.4), a))
	var lfs := 12
	var lw := _txt_w(font, "最高等级", lfs)
	_txt(ci, font, _sn(o + Vector2(bx + (bw - lw) * 0.5, top + 5.0)), "最高等级", lfs, _fa(Color(1, 1, 1, 0.85), a))
	var ns := str(best) if open and best > 0 else "—"
	var nfs := 36
	var nw: float = font.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	ci.draw_string(font, _sn(o + Vector2(bx + (bw - nw) * 0.5, bot - 6.0)), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, _fa(Color.WHITE, a))
	# 底边刻度装饰线
	var ry := H - 9.0
	var x0 := 14.0
	var n := int((W - 28.0) / 6.0)
	var cur := -1 if (rm or not open) else int(now / 0.25) % (n + 1)
	for i in n + 1:
		var lng := i % 5 == 0
		var col := CC_RED_HI if (i == cur or w > 0.5) else Color(0.32, 0.32, 0.36)
		_vl(ci, o + Vector2(x0 + i * 6.0, ry + (0.0 if lng else 2.0)), 4.0 if lng else 2.0, _fa(col, a), 1.0)
	return shape


## A2 上下两层：上层标题条（红三角 + 危机合约 / CONTINGENCY），中间一条分隔线；下层一行「最高等级 ─── 20」，
## 引线上一个红点来回走（微动），数字右对齐放大。悬停：分隔线与引线转红、红点停在数字前
static func _cc_a2(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var W := sz.x
	var H := sz.y
	var red := CC_RED if open else Color(0.3, 0.3, 0.33)
	var hi := CC_RED_HI if open else CC_GREY
	var shape := _cc_frame(ci, o, sz, open, w, a)
	# 上层（y 8..50）
	var ts := 15.0
	_emblem(ci, o + Vector2(28, roundf(29 + 0.075 * ts)), ts, open, w, a)
	_txt(ci, font, o + Vector2(52, 10), "危机合约", 22, _fa(Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.6, 0.6, 0.64), a))
	if not UI.Loc.en():
		var ew := UI.cond(font).get_string_size("CONTINGENCY", HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0 * 1.4
		_en(ci, font, o + Vector2(W - 14.0 - ew, 18), "CONTINGENCY", 9, _fa(hi, a), 1.4)
	_hl(ci, o + Vector2(12, 52), W - 24.0, _fa(Color(0.32, 0.32, 0.36).lerp(hi, w), a))
	# 下层（y 54..H-8）：标签左、数字右，基线一致
	var base := H - 14.0
	var lfs := 14
	var lab := "最高等级" if open else "通关常规后开放"
	var lw := _txt_w(font, lab, lfs)
	ci.draw_rect(Rect2(_sn(o + Vector2(12, base - 17)), Vector2(4, 18)), _fa(red.lerp(hi, w), a))
	_txt(ci, font, _sn(o + Vector2(22, base - lfs * 1.25)), lab, lfs, _fa(Color(0.85, 0.85, 0.88), a))
	var ns := str(best) if open and best > 0 else "—"
	var nfs := 38
	var nw: float = font.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	var nx := W - 14.0 - nw
	ci.draw_string(font, _sn(o + Vector2(nx, base + 2.0)), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, _fa(Color.WHITE if open and best > 0 else Color(0.5, 0.5, 0.55), a))
	var l0 := 22.0 + lw + 10.0
	var l1 := nx - 10.0
	if l1 > l0 + 8.0:
		var lyy := base - 8.0
		_hl(ci, o + Vector2(l0, lyy), l1 - l0, _fa(Color(0.36, 0.36, 0.4).lerp(hi, w), a))
		if open:
			var span := l1 - l0 - 6.0
			var px := span if (rm or w > 0.5) else roundf(absf(fmod(now * 0.5, 2.0) - 1.0) * span / 2.0) * 2.0
			ci.draw_rect(Rect2(_sn(o + Vector2(l0 + px, lyy - 2)), Vector2(6, 6)), _fa(CC_RED_HI, a))
	return shape


## m2「副出发」：集结出发（缩到 0.86）正下方一行（宽 320×dk、高 M2_H）。
## 小一号同款大字「危机合约」（34，字距 3）+ 红底 CONTINGENCY 标签（DEPLOY 标签同形）+ 右侧小表盘（刻度环 + 等级，中心与集结出发表盘对齐）+「最高等级」；
## 两者共用一条底线：集结出发选中时青色、合约选中时信号红，长度跟各自 water。
## 悬停：小表盘刻度从顶部逐格点亮成红、底线变红拉长、左边红竖标；静止：表盘外圈一段短弧慢转（同集结出发表盘，4°/秒）
const M2_H := 66.0


static func _draw_cc_m2(ci: CanvasItem, r: Rect2, font: Font, water: float, a: float, st: Dictionary, water_d: float) -> void:
	var info: Dictionary = st.get("cc", {})
	var open: bool = info.get("open", false)
	var best: int = int(info.get("best", 0))
	var now: float = st.now
	var rm: bool = st.rm
	var w := _ease(water)
	var wd := _ease(water_d)
	var dk := r.size.x / 320.0
	var o := r.position + Vector2(-float(st.get("slide", 0.0)) * (1.0 - a), 0.0)
	var pt: float = now - float(info.get("press", -9.0))
	if pt >= 0.0 and pt < 0.12 and not rm:
		o.y += 2.0
	var red := CC_RED if open else Color(0.36, 0.36, 0.4)
	var hi := CC_RED_HI if open else CC_GREY
	var fs := 34
	var tcol := Color(0.92, 0.92, 0.94).lerp(Color.WHITE, w) if open else Color(0.55, 0.57, 0.6)
	if UI.Loc.en():
		_spaced(ci, font, o + Vector2(8, 0), "Contingency", fs - 8, _fa(tcol, a), 1.0)
	else:
		_spaced(ci, font, o + Vector2(8, 0), "危机合约", fs, _fa(tcol, a), 3.0)
	var ew := UI.cond(font).get_string_size("CONTINGENCY", HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 10.0 * 2.0 + 14.0
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(12, 46), o + Vector2(12 + ew + 6, 46), o + Vector2(12 + ew, 60), o + Vector2(12, 60)]), _fa(red.lerp(hi, w), a))
	_en(ci, font, o + Vector2(18, 48), "CONTINGENCY", 9, _fa(CC_INK, a), 2.0)
	# 小表盘：中心 x 对齐集结出发表盘中心（设计 224 × dk）
	var cc := o + Vector2(roundf(224.0 * dk), 29)
	var rad := 25.0
	var rot := 0.0 if rm else fmod(now * 4.0, 360.0)
	_arc(ci, cc, rad + 5.0, 200.0 + rot, 290.0 + rot, _fa(Color(0.365, 0.592, 0.667).lerp(red, 0.6), a), 1.0)
	var n := 20
	var lit := int(floor(w * n + 0.001)) if not rm else (n if w > 0.5 else 0)
	for i in n:
		var g := deg_to_rad(-90.0 + i * 18.0)
		var lng := i % 5 == 0
		var dv := Vector2(cos(g), sin(g))
		var col := hi if i < lit else Color(0.42, 0.33, 0.36)
		ci.draw_line(cc + dv * (rad - (6.0 if lng else 3.0)), cc + dv * rad, _fa(col, a), 1.2 if lng else 1.0, true)
	var ns := str(best) if open and best > 0 else "—"
	var nfs := 22
	var nw: float = font.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	ci.draw_string(font, Vector2(round(cc.x - nw * 0.5), round(cc.y + font.get_ascent(nfs) * 0.36)), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, _fa(Color.WHITE if open and best > 0 else Color(0.5, 0.5, 0.55), a))
	_txt(ci, font, cc + Vector2(rad + 10.0, -8.0), "最高等级" if open else "通关常规后开放", 11, _fa(CC_GREY.lerp(Color.WHITE, w), a))
	# 共用底线
	var uy := o.y + r.size.y - 2.0
	var ul_w := 161.0 * dk * lerpf(0.55, 1.0, maxf(w, wd))
	var ucol := red.lerp(hi, w) if w >= wd and w > 0.0 else L.lerp(C, wd)
	ci.draw_line(Vector2(o.x + 11 * dk, uy), Vector2(o.x + 11 * dk + ul_w, uy), _fa(ucol, a), 1.3)
	if w > 0.0:
		ci.draw_rect(Rect2(o + Vector2(0, 4), Vector2(3, 56)), _fa(hi, a * w))
	if pt >= 0.0 and pt < 0.12:
		ci.draw_rect(Rect2(o, r.size), Color(1, 1, 1, a * 0.25 * (1.0 - pt / 0.12)))



## M2+「一对出发口」（12-09 用户：危机合约要和集结出发分量相当）：与 _draw_deploy 同一套构图（设计 320×176，按 k 缩），换信号红：
## 刻度圆盘 + 双行大字「危机 / 合约」（46，比集结出发 50 小 8%）+ 红底 CONTINGENCY 标签 + 自己的底线。
## 表盘左半写最高等级（指针只在右半扫，不压数字）。静止：外圈弧慢转 4°/秒（同集结出发）、标签上每 3.5 秒扫过一道白光；
## 悬停：指针从起点转到等级位置（满 100 级 = 刻度尽头）、走过的刻度与进度弧点亮红、底线拉满。未开放：全灰、指针不动、写开放条件
static func _draw_cc_pair(ci: CanvasItem, o: Vector2, k: float, font: Font, water: float, a: float, st: Dictionary) -> void:
	var info: Dictionary = st.get("cc", {})
	var open: bool = info.get("open", false)
	var best: int = int(info.get("best", 0))
	var now: float = st.now
	var rm: bool = st.rm
	var w := _ease(water)
	o += Vector2(-float(st.get("slide", 0.0)) * (1.0 - a), 0.0)
	var pt: float = now - float(info.get("press", -9.0))
	var dt: float = now - float(info.get("deny", -9.0))
	if pt >= 0.0 and pt < 0.12 and not rm:
		o.y += 2.0
	if dt >= 0.0 and dt < 0.32 and not rm:
		o.x += round(sin(dt * 55.0) * 5.0 * (1.0 - dt / 0.32))
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	var red := CC_RED if open else Color(0.36, 0.36, 0.4)
	var hi := CC_RED_HI if open else CC_GREY
	var dim := Color(0.42, 0.2, 0.22) if open else Color(0.3, 0.3, 0.33)
	var cc: Vector2 = P.call(224, 80)
	var gr := 96.0 * k
	ci.draw_texture_rect(_glow(), Rect2(cc - Vector2(gr, gr), Vector2(gr, gr) * 2.0), false, _fa(Color(0.85, 0.25, 0.25) if open else Color(0.5, 0.5, 0.55), a * (0.1 + 0.08 * w)))
	var rot := 0.0 if rm else fmod(now * 4.0, 360.0)
	for seg in [[76, 197, 342], [86, 12, 123], [67, 16, 126], [82, 133, 174]]:
		_arc(ci, cc, seg[0] * k, seg[1] + rot, seg[2] + rot, _fa(dim, a), 1.0)
	# 刻度：28 格 -78° → +67.8°；悬停时走过的格点亮
	var a0 := -78.0
	var span := 27.0 * 5.4
	var lvf := clampf(float(best) / 100.0, 0.0, 1.0) if open and best > 0 else 0.0
	var ang := a0 + span * lvf * w
	for i in 28:
		var gdeg := a0 + i * 5.4
		var g := deg_to_rad(gdeg)
		var lng := i % 7 == 0
		var dv := Vector2(cos(g), sin(g))
		var on := open and gdeg <= ang + 0.01 and w > 0.0
		ci.draw_line(cc + dv * (70.0 if lng else 73.0) * k, cc + dv * 82.0 * k, _fa(hi if on else dim.lerp(red, 0.5), a), 1.2 if lng else 1.0, true)
	if open:
		_arc(ci, cc, 76.0 * k, a0, maxf(a0 + 6.0, ang), _fa(hi, a * (0.5 + 0.5 * w)), maxf(1.5, 2.4 * k))
	# 指针（中心 → 半径 62）
	var nd := Vector2(cos(deg_to_rad(ang)), sin(deg_to_rad(ang)))
	ci.draw_line(cc, cc + nd * 62.0 * k, _fa(hi, a), maxf(1.5, 2.4 * k), true)
	var tip := cc + nd * 66.0 * k
	var side := Vector2(-nd.y, nd.x)
	ci.draw_colored_polygon(PackedVector2Array([tip + nd * 6.0 * k, tip - nd * 6.0 * k + side * 6.0 * k, tip - nd * 6.0 * k - side * 6.0 * k]), _fa(hi, a))
	ci.draw_circle(cc, 4.0 * k, _fa(hi, a))
	# 等级：表盘左半
	var ns := str(best) if open and best > 0 else "—"
	var nfs := int(round(30 * k))
	var nw: float = font.get_string_size(ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x
	var nc := cc + Vector2(-34, 4) * k
	ci.draw_string(font, Vector2(round(nc.x - nw * 0.5), round(nc.y + font.get_ascent(nfs) * 0.36)), ns, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, _fa(Color.WHITE if open and best > 0 else Color(0.55, 0.55, 0.6), a))
	var lfs := int(round(10 * k))
	var lab := "最高等级"
	var lw: float = font.get_string_size(UI.Loc.s(lab), HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
	_txt(ci, font, Vector2(round(nc.x - lw * 0.5), round(nc.y + 16.0 * k)), lab, lfs, _fa(CC_GREY, a))
	# 双行大字
	var fs := int(round(46 * k))
	var tcol := Color.WHITE if open else Color(0.6, 0.62, 0.66)
	if UI.Loc.en():
		_spaced(ci, font, P.call(8, 44), "Contingency", int(round(40 * k)), _fa(tcol, a), 1.0 * k)
	else:
		_spaced(ci, font, P.call(8, 16), "危机", fs, _fa(tcol, a), 4.0 * k)
		_spaced(ci, font, P.call(34, 72), "合约", fs, _fa(tcol, a), 4.0 * k)
	# 红底标签 + 白光（3.5 秒一趟，扫过 0.5 秒）
	var tw := 118.0
	ci.draw_colored_polygon(PackedVector2Array([P.call(12, 138), P.call(12 + tw, 138), P.call(6 + tw, 154), P.call(12, 154)]), _fa(red.lerp(hi, w), a))
	if open and not rm:
		var e := fmod(now, 3.5)
		if e < 0.5:
			var gx := 12.0 + (tw + 10.0) * (e / 0.5) - 10.0
			var x0 := maxf(12.0, gx)
			var x1 := minf(6.0 + tw, gx + 8.0)
			if x1 > x0 + 1.0:
				ci.draw_colored_polygon(PackedVector2Array([P.call(x0 + 4, 138), P.call(x1 + 4, 138), P.call(x1, 154), P.call(x0, 154)]), _fa(Color.WHITE, a * 0.75))
	_en(ci, font, P.call(18, 140), "CONTINGENCY", int(round(10 * k)), _fa(CC_INK, a), 2.4 * k)
	if not open:
		_txt(ci, font, P.call(12 + tw + 10, 139), "通关常规后开放", int(round(12 * k)), _fa(CC_GREY, a))
	# 底线（同集结出发：静止 55%，悬停拉满，红）
	ci.draw_line(P.call(11, 166), P.call(11 + 161.0 * lerpf(0.55, 1.0, w), 166), _fa(dim.lerp(hi, w), a), maxf(1.0, 1.3 * k))
	if pt >= 0.0 and pt < 0.12:
		ci.draw_rect(Rect2(o, Vector2(320, 176) * k), Color(1, 1, 1, a * 0.22 * (1.0 - pt / 0.12)))
	elif dt >= 0.0 and dt < 0.12:
		ci.draw_rect(Rect2(o, Vector2(320, 176) * k), Color(CC_RED_HI, a * 0.2 * (1.0 - dt / 0.12)))


# ---------------------------------------------------------------- 12-09 第二轮：危机合约降一级并入（--ccmerge=n1|n2|n3）
## 用户否了 M2+（两块并排喧宾夺主）：集结出发是唯一主按钮，合约显眼但明确低一级。三个方向：
## n1「挂签」：集结出发表盘右缘挂一枚小挂签（引线接表盘外圈），红刻度尺露出最高等级；
## n2「警示行」：左侧列表一行（成长组同档字号），常驻深色底条 + 底边红色斜纹警示带 + 右上红警示角标，比成长 / 档案亮一级；
## n3「窄横幅」：标题 Logo 下方一条 30 高的窄横幅（红块三角 + 危机合约 + 等级）。


## N2 行用：把 now / rm 带进行内绘制
static func _cc_row_info(st: Dictionary) -> Dictionary:
	var d: Dictionary = (st.get("cc", {}) as Dictionary).duplicate()
	d.now = st.now
	d.rm = st.rm
	return d


## N2 常驻底条：深色斜切底 + 红左边标 + 底边红斜纹（每秒右移 8 像素）+ 右上警示角标；悬停：暗红从左扫满
static func _n2_strip(ci: CanvasItem, o: Vector2, k: float, tt: Dictionary, w: float, a: float, open: bool, now: float, rm: bool) -> void:
	var h: float = tt.h
	var sw: float = tt.sw
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	var red := CC_RED if open else Color(0.36, 0.36, 0.4)
	ci.draw_colored_polygon(PackedVector2Array([P.call(0, 0), P.call(sw, 0), P.call(sw - h * 0.3, h), P.call(0, h)]), _fa(Color(0.06, 0.05, 0.06), a * 0.72))
	if w > 0.0:
		var rx: float = sw * w
		ci.draw_colored_polygon(PackedVector2Array([P.call(0, 0), P.call(rx, 0), P.call(maxf(0.0, rx - h * 0.3), h), P.call(0, h)]), _fa(Color(0.42, 0.07, 0.09) if open else Color(0.25, 0.25, 0.28), a * w))
	ci.draw_rect(Rect2(P.call(0, 0), Vector2(3, h) * k), _fa(red.lerp(CC_RED_HI, w), a))
	# 底边斜纹警示带
	var x0: float = tt.tx
	var x1: float = sw - h * 0.3 - 12.0
	var off := 0.0 if rm else fmod(now * 8.0, 8.0)
	var y0 := h - 3.0
	var i := -1
	while true:
		var xs := x0 + off + i * 8.0
		if xs > x1:
			break
		var q := PackedVector2Array([P.call(clampf(xs + 3, x0, x1), y0), P.call(clampf(xs + 7, x0, x1), y0), P.call(clampf(xs + 4, x0, x1), h + 1.0), P.call(clampf(xs, x0, x1), h + 1.0)])
		if q[1].x - q[0].x > 0.5 or q[2].x - q[3].x > 0.5:
			ci.draw_colored_polygon(q, _fa(red.lerp(CC_RED_HI, w), a))
		i += 1
	# 右上警示角标（贴斜边的实心三角 + 白色感叹号）
	var cw := 24.0
	ci.draw_colored_polygon(PackedVector2Array([P.call(sw - cw, 0), P.call(sw, 0), P.call(sw - cw * 0.3, cw)]), _fa(red.lerp(CC_RED_HI, w), a))
	var ex: Vector2 = P.call(sw - cw * 0.42, 3)
	ci.draw_rect(Rect2(_sn(ex), Vector2(2, 6) * maxf(1.0, k)), _fa(Color.WHITE, a))
	ci.draw_rect(Rect2(_sn(ex + Vector2(0, 8) * maxf(1.0, k)), Vector2(2, 2) * maxf(1.0, k)), _fa(Color.WHITE, a))


## N1「挂签」：176×50 挂签，左端尖角 + 穿孔，引线从表盘外圈（22°）水平接过来。内容：红三角 + 危机合约 17 + CONTINGENCY + 20 格红刻度尺（走到 best/100）+ 右侧等级。
## 静止：三角每 3.5 秒白闪 0.25 秒；悬停：挂签右移 6 张开、描边转亮红、刻度尺点亮
static func _cc_n1(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool, dO: Vector2, dk: float, wd: float) -> PackedVector2Array:
	var red := CC_RED if open else Color(0.36, 0.36, 0.4)
	var hi := CC_RED_HI if open else CC_GREY
	var ox := roundf(6.0 * w)
	var P := func(x: float, y: float) -> Vector2: return _sn(o + Vector2(x + ox, y))
	var W := sz.x
	var H := sz.y
	var dc := dO + Vector2(224, 80) * dk
	var ep := _sn(dc + Vector2(cos(deg_to_rad(22.0)), sin(deg_to_rad(22.0))) * 84.0 * dk)
	var my := roundf(o.y + H * 0.5)
	# 引线：表盘外圈 → 挂签尖角（先斜后平）
	var lc := Color(0.5, 0.2, 0.22).lerp(hi, maxf(w, 0.0))
	ci.draw_polyline(PackedVector2Array([ep, Vector2(ep.x + 6.0, my), Vector2(o.x + ox, my)]), _fa(lc, a), 2.0, false)
	ci.draw_rect(Rect2(ep - Vector2(2, 2), Vector2(4, 4)), _fa(hi, a))
	var shape := PackedVector2Array([P.call(0, H * 0.5), P.call(12, 0), P.call(W, 0), P.call(W - 10, H), P.call(12, H)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a * 0.88))
	_poly_line(ci, shape, _fa(red.lerp(hi, w), a))
	ci.draw_rect(Rect2(P.call(9, H * 0.5 - 2), Vector2(4, 4)), _fa(red.lerp(hi, w), a))   # 穿孔
	var flash := (not rm) and open and fmod(now, 3.5) < 0.25
	_tri(ci, P.call(26, 16), 6.0, _fa(Color.WHITE if flash else red.lerp(hi, w), a))
	var tcol := Color(0.9, 0.9, 0.92).lerp(Color.WHITE, w) if open else Color(0.55, 0.57, 0.6)
	_txt(ci, font, P.call(38, 4), "危机合约", 17, _fa(tcol, a))
	_en(ci, font, P.call(39, 25), "CONTINGENCY", 7, _fa(hi if open else CC_GREY, a), 1.6)
	# 刻度尺
	var lit := int(round(clampf(float(best) / 100.0, 0.0, 1.0) * 20.0)) if open else 0
	for j in 20:
		var lng := j % 5 == 0
		var on := j < lit
		var col := (hi if w > 0.0 else red) if on else Color(0.3, 0.22, 0.24)
		ci.draw_rect(Rect2(P.call(39 + j * 4, H - 9 - (3 if lng else 0)), Vector2(2, 5 + (3 if lng else 0))), _fa(col, a))
	# 等级
	var ns := (str(best) if best > 0 else "—") if open else "—"
	_big_num(ci, font, o.x + ox + W - 16.0, o.y + 3.0, ns, 22, _fa(Color.WHITE if open else CC_GREY, a))
	var sub := "最高等级" if open else "未开放"
	var sw2: float = font.get_string_size(UI.Loc.s(sub), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	_txt(ci, font, P.call(W - 16.0 - sw2, 33), sub, 9, _fa(CC_GREY, a))
	return shape


## N3「窄横幅」：300×30，左红块（白三角）+ 危机合约 15 + CONTINGENCY + 右侧「最高等级 20」，底边 2 像素红线。
## 静止：底线上一段白光每 4 秒从左走到右（0.8 秒）；悬停：暗红从左扫满、白色箭头
static func _cc_n3(ci: CanvasItem, o: Vector2, sz: Vector2, font: Font, open: bool, best: int, w: float, a: float, now: float, rm: bool) -> PackedVector2Array:
	var red := CC_RED if open else Color(0.36, 0.36, 0.4)
	var hi := CC_RED_HI if open else CC_GREY
	var P := func(x: float, y: float) -> Vector2: return _sn(o + Vector2(x, y))
	var W := sz.x
	var H := sz.y
	var shape := PackedVector2Array([P.call(0, 0), P.call(W, 0), P.call(W - 10, H), P.call(0, H)])
	ci.draw_colored_polygon(shape, _fa(CC_INK, a * 0.8))
	if w > 0.0:
		var rx := 30.0 + (W - 30.0) * w
		ci.draw_colored_polygon(PackedVector2Array([P.call(0, 0), P.call(rx, 0), P.call(maxf(0.0, rx - 10.0), H), P.call(0, H)]), _fa(Color(0.42, 0.07, 0.09) if open else Color(0.25, 0.25, 0.28), a * w))
	ci.draw_colored_polygon(PackedVector2Array([P.call(0, 0), P.call(30, 0), P.call(22, H), P.call(0, H)]), _fa(red.lerp(hi, w), a))
	_tri(ci, P.call(13, 16), 6.0, _fa(Color.WHITE, a))
	var tcol := Color(0.9, 0.9, 0.92).lerp(Color.WHITE, w) if open else Color(0.55, 0.57, 0.6)
	var tw := _txt(ci, font, P.call(36, 5), "危机合约", 15, _fa(tcol, a))
	if not UI.Loc.en():
		_en(ci, font, P.call(36 + tw + 8, 11), "CONTINGENCY", 7, _fa(hi if open else CC_GREY, a), 1.6)
	var ns := (str(best) if best > 0 else "—") if open else "—"
	var nw := _big_num(ci, font, o.x + W - (34.0 if w > 0.0 else 22.0), o.y + 2.0, ns, 18, _fa(Color.WHITE if open else CC_GREY, a))
	var sub := "最高等级" if open else "通关常规后开放"
	var sw2: float = font.get_string_size(UI.Loc.s(sub), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	_txt(ci, font, P.call(W - (34.0 if w > 0.0 else 22.0) - nw - 6 - sw2, 11), sub, 9, _fa(CC_GREY.lerp(Color.WHITE, w), a))
	if w > 0.0:
		ci.draw_polyline(PackedVector2Array([P.call(W - 26, 9), P.call(W - 20, 15), P.call(W - 26, 21)]), _fa(Color.WHITE, a * w), 2.0, false)
	_hl(ci, P.call(0, H), W - 10.0, _fa(red.lerp(hi, w), a))
	if open and not rm:
		var e := fmod(now, 4.0)
		if e < 0.8:
			var gx := (W - 24.0) * (e / 0.8)
			_hl(ci, P.call(gx, H), 14.0, _fa(Color.WHITE, a * 0.85))
	return shape

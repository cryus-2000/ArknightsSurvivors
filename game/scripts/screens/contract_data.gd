extends RefCounted
## 危机合约条目表（docs/425 §12 规则表 v3 + §12.11 分数表 v0.4 + §12.13 第一批新键定级）。条目板 / 结算（screens/contract_screen.gd）与开局套用（core/contract.gd）都读这里。
## lv = 各级危机等级（选 Ⅲ 就是第三格的数，不叠加）；fx = 各级效果文字（条目卡第一行，§12.8）；
## lock = 要解锁的级（§11.4，用户 12-06 定：逐条解锁，带这一条的上一级通关一次就开；Contract.tier_open）；
## cal = 状态：ok 已校准 / human 待真人数据 / code 新代码，待云端子批定级（分数为暂定）；icon = contract_ui.ICONS 的键。
## eff = 各级的效果，开局由 Contract.apply 套用：
##   dm {dmod 键: 倍率}  乘在底板（常规）修正表上；ds {dmod 键: 值} 直接写（控制 / 词条时刻这类绝对值）；
##   bm {balance 路径: 倍率} 乘在 balance.json 原值上；bs {balance 路径: 值} 直接写。
## 第二批（中件：后勤断供、重负、限时击破、漫灌 / 敌群合围、源石残留、萨米两条）合入后再加到表里。
## 12-08（§14.3）：隐秘行动删；结晶散逸 / 负重行军 / 战地救援按用户新口径改成现有键实装（分数暂定，cal = code）。

const GROUPS := ["成长", "续航", "构筑", "敌人", "Boss", "主题"]

const ENTRIES := [
	# ---- 成长
	{"id": "slowgrow", "name": "成长迟滞", "short": "成长迟滞", "group": 0, "icon": "late", "cal": "ok",
		"lv": [4, 6], "fx": ["升级所需经验 +20%", "升级所需经验 +40%"],
		"eff": [{"bm": {"xp/a": 1.2, "xp/b": 1.2, "xp/c": 1.2}}, {"bm": {"xp/a": 1.4, "xp/b": 1.4, "xp/c": 1.4}}]},
	{"id": "intel", "name": "情报受限", "short": "情报受限", "group": 0, "icon": "cards", "cal": "ok",
		"lv": [1, 3], "fx": ["升级时少一个选项", "升级与藏品选择都少一个选项"],
		"eff": [{"bs": {"levelup/pick_minus": 1}}, {"bs": {"levelup/pick_minus": 1, "relic/pick_minus": 1}}]},
	# 结晶散逸（§14.3，用户 12-08）：只压拾取范围；原 Ⅱ「15 秒消散、屏外不回收」删
	{"id": "scatter", "name": "结晶散逸", "short": "结晶散逸", "group": 0, "icon": "affix", "cal": "code",
		"lv": [1, 2], "fx": ["拾取范围 -30%", "拾取范围 -50%"],
		"eff": [{"bm": {"pickup/range_mult": 0.7}}, {"bm": {"pickup/range_mult": 0.5}}]},
	# ---- 续航
	{"id": "erosion", "name": "源石环境：侵蚀", "short": "侵蚀", "group": 1, "icon": "heart_down", "cal": "ok",
		"lv": [2, 5], "fx": ["队长初始最大生命 -10%", "队长初始最大生命 -20%"],
		"eff": [{"dm": {"max_hp": 0.9}}, {"dm": {"max_hp": 0.8}}]},
	{"id": "cover", "name": "失去掩护", "short": "失去掩护", "group": 1, "icon": "shield", "cal": "ok",
		"lv": [1, 2], "fx": ["连续受击保护减弱：2 秒内承伤上限 70% → 85%", "取消连续受击保护，受击后无敌时间 0.45 → 0.35 秒"],
		"eff": [{"bs": {"protect/any_2s_cap": 0.85}}, {"bs": {"protect/any_2s_cap": 0, "protect/hit_invuln": 0.35}}]},
	{"id": "trudge", "name": "步履维艰", "short": "步履维艰", "group": 1, "icon": "boot", "cal": "ok",
		"lv": [3, 5], "fx": ["队长移速 -10%", "队长移速 -20%"],
		"eff": [{"bm": {"squad/leader_speed_mult": 0.9}}, {"bm": {"squad/leader_speed_mult": 0.8}}]},
	# 负重行军（§14.3，用户 12-08）：冲刺冷却 +20% / +40%（原 +35 / +70，§12.11 机器人测偏删过，这次按真人口径减半回来）
	{"id": "burden", "name": "负重行军", "short": "负重行军", "group": 1, "icon": "cooldown", "cal": "code",
		"lv": [1, 2], "fx": ["冲刺冷却 +20%", "冲刺冷却 +40%"],
		"eff": [{"bm": {"dash/cd": 1.2}}, {"bm": {"dash/cd": 1.4}}]},
	# ---- 构筑
	{"id": "firectl", "name": "火力管制", "short": "火力管制", "group": 2, "icon": "atk_down", "cal": "ok",
		"lv": [3, 6, 9], "fx": ["全队造成的伤害 -10%", "全队造成的伤害 -20%", "全队造成的伤害 -30%"], "lock": [3],
		"eff": [{"bs": {"squad/player_dmg_mult": 0.9}}, {"bs": {"squad/player_dmg_mult": 0.8}}, {"bs": {"squad/player_dmg_mult": 0.7}}]},
	{"id": "scarce", "name": "物资匮乏", "short": "物资匮乏", "group": 2, "icon": "box", "cal": "ok",
		"lv": [2], "fx": ["精英不再掉落藏品"],
		"eff": [{"bs": {"relic/elite_drop_chance": 0}}]},
	{"id": "pricey", "name": "物价上涨", "short": "物价上涨", "group": 2, "icon": "affix", "cal": "human",
		"lv": [1], "fx": ["商店价格 +60%"],
		"eff": [{"bs": {"shop/price_mult": 1.6}}]},
	# 战地救援（§14.3，用户 12-08）：突击站位的队友倒地后复活时间 ×1.5 / ×2（command/revive_secs）；随行队友本来就不倒地
	{"id": "rescue", "name": "战地救援", "short": "战地救援", "group": 2, "icon": "squad", "cal": "code",
		"lv": [1, 2], "fx": ["突击中倒地的队友复活时间 ×1.5", "突击中倒地的队友复活时间 ×2"],
		"eff": [{"bm": {"command/revive_secs": 1.5}}, {"bm": {"command/revive_secs": 2.0}}]},
	# ---- 敌人
	{"id": "active", "name": "源石环境：活性", "short": "活性", "group": 3, "icon": "hp_up", "cal": "ok",
		"lv": [3, 6, 9], "fx": ["敌人生命 +20%", "敌人生命 +45%", "敌人生命 +70%"], "lock": [3],
		"eff": [{"dm": {"enemy_hp": 1.2}}, {"dm": {"enemy_hp": 1.45}}, {"dm": {"enemy_hp": 1.7}}]},
	{"id": "stim", "name": "源石环境：刺激", "short": "刺激", "group": 3, "icon": "atk_up", "cal": "ok",
		"lv": [3, 5, 8], "fx": ["敌人造成的伤害 +15%", "敌人造成的伤害 +30%", "敌人造成的伤害 +45%"], "lock": [3],
		"eff": [{"dm": {"enemy_dmg": 1.15}}, {"dm": {"enemy_dmg": 1.3}}, {"dm": {"enemy_dmg": 1.45}}]},
	{"id": "antimob", "name": "反机动", "short": "反机动", "group": 3, "icon": "speed", "cal": "ok",
		"lv": [1], "fx": ["行动迟缓的普通敌人移速 +30%"],
		"eff": [{"bs": {"enemy/spd_gain": 1.35}}]},
	{"id": "elite", "name": "精英强化", "short": "精英强化", "group": 3, "icon": "elite", "cal": "ok",
		"lv": [1], "fx": ["精英生命与伤害 +30%"],
		"eff": [{"bm": {"enemy/elite_hp_mult": 1.3, "enemy/elite_dmg_mult": 1.3}}]},
	# 进阶杂兵（docs/425 §12.30–31，12-05 用户批准）：有进阶型的杂兵换成进阶型（原作富营养 / 退行 / 凿冰人 / 亢角兽），掉落与经验不变；分数暂按方案初猜，等招式定稿后云端定级
	{"id": "advmob", "name": "进阶杂兵", "short": "进阶杂兵", "group": 3, "icon": "swarm", "cal": "code",
		"lv": [3, 6], "fx": ["三分之一的普通敌人换成进阶型", "普通敌人全部换成进阶型"],
		"eff": [{"bs": {"enemy/adv_frac": 0.3334}}, {"bs": {"enemy/adv_frac": 1.0}}]},
	{"id": "inert", "name": "源石环境：惰性", "short": "惰性", "group": 3, "icon": "frost", "cal": "ok",
		"lv": [3, 4], "fx": ["带词条的敌人与寒霜、束缚、创口都提前到 5:00", "另加队长受到的控制时间 +50%"],
		"eff": [{"ds": {"affix_start": 300.0, "affix_max": 0.45, "ctrl_start": 300.0}},
			{"ds": {"affix_start": 300.0, "affix_max": 0.45, "ctrl_start": 300.0}, "bs": {"enemy/ctrl_dur_mult": 1.5}}]},
	# ---- Boss
	{"id": "boss_hp", "name": "Boss 强化", "short": "Boss 强化", "group": 4, "icon": "boss", "cal": "ok",
		"lv": [2, 4, 6], "fx": ["Boss 生命 +15%", "Boss 生命 +35%", "Boss 生命 +35%，最终 Boss 生命再 +30%"], "lock": [3],
		"eff": [{"dm": {"boss_hp": 1.15}}, {"dm": {"boss_hp": 1.35}}, {"dm": {"boss_hp": 1.35, "final_boss_hp": 1.3}}]},
	{"id": "boss_fast", "name": "Boss 迅击", "short": "Boss 迅击", "group": 4, "icon": "warn", "cal": "human",
		"lv": [1, 2], "fx": ["Boss 招式预警缩短 15%", "Boss 招式预警缩短 25%，Boss 伤害 +15%"],
		"eff": [{"dm": {"boss_warn": 0.85}}, {"dm": {"boss_warn": 0.75, "boss_dmg": 1.15}}]},
]

## 主题专属（group 5）。萨米两条要先给主题 mechanics.json 加覆盖口，与敌群合围一起排第二批
const THEME_ENTRIES := {
	"deep_sea": [
		{"id": "candle", "name": "残烛", "short": "残烛", "group": 5, "icon": "lamp", "cal": "ok",
			"lv": [3, 6], "fx": ["受击灯火损失 +30%，灯油掉落 -30%", "受击灯火损失 +60%，灯油掉落 -60%"],
			"eff": [{"dm": {"lamp_hit": 1.3, "oil_drop": 0.7}}, {"dm": {"lamp_hit": 1.6, "oil_drop": 0.4}}]},
		{"id": "abyss", "name": "深渊之息", "short": "深渊之息", "group": 5, "icon": "mire", "cal": "ok",
			"lv": [1, 2], "fx": ["溟痕伤害与神经损伤累积 +30%", "溟痕伤害与神经损伤累积 +60%，引航灯标间隔 +30%"],
			"eff": [{"dm": {"mire_dmg": 1.3, "nerve_rate": 1.3}}, {"dm": {"mire_dmg": 1.6, "nerve_rate": 1.6, "beacon_every": 1.3}}]},
	],
	"sami": [],
}

## 主题外观：赛季徽章用的点缀色、徽章母题、占位行动名
const THEMES := {
	"deep_sea": {"name": "水月", "op": "潮汐行动", "accent": Color8(96, 224, 232), "accent2": Color8(30, 92, 116), "motif": "jelly", "emblem_tex": "deep"},
	"sami": {"name": "萨米", "op": "雪境行动", "accent": Color8(226, 238, 246), "accent2": Color8(120, 140, 160), "motif": "peak", "emblem_tex": "sami"},
}

## 跨条目互斥（§11.3 / §12.4）：[甲, 甲的级, 乙, 乙的级]，两边同时达到时后选的那方把另一方降到最高可选级。
## 限时击破 Ⅱ ⟂ Boss 强化 Ⅲ 随第二批条目一起加（隐秘行动连同它的互斥 12-08 删，§14.3）
const EXCLUSIVE := []


static func theme_of(theme: String) -> String:
	return theme if THEMES.has(theme) else "deep_sea"


static func entries(theme: String) -> Array:
	return ENTRIES + THEME_ENTRIES.get(theme_of(theme), [])


static func entry(theme: String, id: String) -> Dictionary:
	for e in entries(theme):
		if e.id == id:
			return e
	return {}


static func level_of(e: Dictionary, tier: int) -> int:
	return int(e.lv[tier - 1]) if tier >= 1 and tier <= e.lv.size() else 0


## 条目组合 {id: 级} → 合约等级（不认识的条目 / 越界的级不计）
static func total(theme: String, pick: Dictionary) -> int:
	var t := 0
	for e in entries(theme):
		t += level_of(e, int(pick.get(e.id, 0)))
	return t


static func group_sums(theme: String, pick: Dictionary) -> Array:
	var out := []
	out.resize(GROUPS.size())
	out.fill(0)
	for e in entries(theme):
		out[int(e.group)] += level_of(e, int(pick.get(e.id, 0)))
	return out


## 只留本主题认识的条目与合法的级（旧存档 / 命令行写错的条目直接丢掉）
static func clean(theme: String, pick: Dictionary) -> Dictionary:
	var out := {}
	for e in entries(theme):
		var k := int(pick.get(e.id, 0))
		if k >= 1 and k <= e.lv.size():
			out[e.id] = k
	return out


## 每组满选分（雷达各轴的满格）
static func group_max(theme: String) -> Array:
	var out := []
	out.resize(GROUPS.size())
	out.fill(0)
	for e in entries(theme):
		out[int(e.group)] += int(e.lv[e.lv.size() - 1])
	return out


## 满选：每条取最高级（§12.9 口径；互斥随第二批再扣）
static func max_total(theme: String) -> int:
	var t := 0
	for e in entries(theme):
		t += int(e.lv[e.lv.size() - 1])
	return t

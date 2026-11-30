extends RefCounted
## 危机合约条目表（docs/425 §11 完整规则表 v1）。界面原型（screens/contract_demo.gd）先读这里；
## 玩法接入（P1a）时搬到 data/contracts.json，键名不变。
## lv = 各级危机等级（累计值，选 Ⅲ 就是第三格的数）；fx = 各级效果文字；lock = 默认未解锁的级（1 起，§11.4）；
## cal = 状态：ok 已校准 / human 待校准（真人）/ code 待校准（要新代码）；icon = contract_ui.ICONS 的键

const GROUPS := ["敌方增益", "Boss", "我方减益", "编队与构筑", "主题"]

const ENTRIES := [
	{"id": "active", "name": "源石环境：活性", "short": "活性", "group": 0, "icon": "hp_up", "cal": "ok",
		"lv": [4, 5, 9], "fx": ["敌人生命 +20%", "敌人生命 +45%", "敌人生命 +70%"], "lock": [3]},
	{"id": "stim", "name": "源石环境：刺激", "short": "刺激", "group": 0, "icon": "atk_up", "cal": "ok",
		"lv": [1, 6, 8], "fx": ["敌人造成的伤害 +15%", "敌人造成的伤害 +30%", "敌人造成的伤害 +45%"], "lock": [3]},
	{"id": "antimob", "name": "反机动", "short": "反机动", "group": 0, "icon": "speed", "cal": "code",
		"lv": [2, 4], "fx": ["普通敌人移速 +15%", "普通敌人移速 +30%"]},
	{"id": "elite", "name": "精英强化", "short": "精英强化", "group": 0, "icon": "elite", "cal": "code",
		"lv": [2, 4], "fx": ["精英生命与伤害 +30%", "精英生命与伤害 +60%"]},
	{"id": "affix", "name": "敌方词条", "short": "敌方词条", "group": 0, "icon": "affix", "cal": "ok",
		"lv": [1], "fx": ["带词条的敌人提前到 5:00，概率上限 45%"]},
	{"id": "boss_hp", "name": "Boss 强化", "short": "Boss 强化", "group": 1, "icon": "boss", "cal": "ok",
		"lv": [2, 3, 6], "fx": ["Boss 生命 +15%", "Boss 生命 +35%", "Boss 生命 +35%，最终 Boss 生命再 +30%"], "lock": [3]},
	{"id": "boss_fast", "name": "Boss 迅击", "short": "Boss 迅击", "group": 1, "icon": "warn", "cal": "human",
		"lv": [1, 2], "fx": ["Boss 招式预警缩短 15%", "Boss 招式预警缩短 25%，Boss 伤害 +15%"]},
	{"id": "limit", "name": "限时击破", "short": "限时击破", "group": 1, "icon": "clock", "cal": "code",
		"lv": [1, 3], "fx": ["最终 Boss 登场后 5:00 内未击破即失败", "最终 Boss 登场后 3:00 内未击破即失败"], "lock": [2]},
	{"id": "ceaseless", "name": "不息", "short": "不息", "group": 1, "icon": "swarm", "cal": "code",
		"lv": [2, 4], "fx": ["最终 Boss 在场时敌人照常涌来，伤害 +50%", "最终 Boss 在场时敌人照常涌来，伤害 +100%"]},
	{"id": "erosion", "name": "源石环境：侵蚀", "short": "侵蚀", "group": 2, "icon": "heart_down", "cal": "ok",
		"lv": [3, 6], "fx": ["队长初始最大生命 -10%", "队长初始最大生命 -20%"]},
	{"id": "hvt", "name": "环境：高价值目标", "short": "高价值目标", "group": 2, "icon": "atk_down", "cal": "code",
		"lv": [2, 4, 6], "fx": ["全队伤害 -10%", "全队伤害 -20%", "全队伤害 -30%"], "lock": [3]},
	{"id": "burden", "name": "源石环境：重负", "short": "重负", "group": 2, "icon": "cooldown", "cal": "code",
		"lv": [1, 3], "fx": ["技能冷却 +20%", "技能冷却 +40%"]},
	{"id": "restrain", "name": "源石环境：阻抑", "short": "阻抑", "group": 2, "icon": "ult", "cal": "code",
		"lv": [1, 2], "fx": ["终结技充能 -25%", "终结技充能 -50%"]},
	{"id": "inert", "name": "源石环境：惰性", "short": "惰性", "group": 2, "icon": "frost", "cal": "ok",
		"lv": [1, 3], "fx": ["敌人的寒霜、束缚、创口提前到 5:00", "另加队长受到的控制时间 +50%"]},
	{"id": "covert", "name": "目标：隐秘行动", "short": "隐秘行动", "group": 3, "icon": "squad", "cal": "code",
		"lv": [2, 4, 7], "fx": ["编队人数上限 -1", "编队人数上限 -2", "编队人数上限 -3"], "lock": [3]},
	{"id": "infil", "name": "目标：深度渗透", "short": "深度渗透", "group": 3, "icon": "cards", "cal": "code",
		"lv": [2, 4], "fx": ["升级时少一个选项", "升级与藏品选择都少一个选项"]},
	{"id": "late", "name": "后期强化", "short": "后期强化", "group": 3, "icon": "late", "cal": "code",
		"lv": [2, 4], "fx": ["6:00 起敌人生命每分钟再 +6%", "6:00 起敌人生命每分钟再 +12%"]},
	{"id": "laststand", "name": "目标：最后防线", "short": "最后防线", "group": 3, "icon": "shield", "cal": "code",
		"lv": [2], "fx": ["队长倒下即失败，复活全部失效"], "lock": [1]},
]

## 主题专属（每主题 3 条，group 4）
const THEME_ENTRIES := {
	"deep_sea": [
		{"id": "candle", "name": "残烛", "short": "残烛", "group": 4, "icon": "lamp", "cal": "ok",
			"lv": [3, 6], "fx": ["受击灯火损失 +30%，灯油掉落 -30%", "受击灯火损失 +60%，灯油掉落 -60%"]},
		{"id": "flood", "name": "漫灌", "short": "漫灌", "group": 4, "icon": "wave", "cal": "ok",
			"lv": [2], "fx": ["大群 +60%，Boss 在场时大群照常来袭"]},
		{"id": "abyss", "name": "深渊之息", "short": "深渊之息", "group": 4, "icon": "mire", "cal": "ok",
			"lv": [1, 2], "fx": ["溟痕伤害与神经损伤累积 +30%", "溟痕伤害与神经损伤累积 +60%，引航灯标间隔 +30%"]},
	],
	"sami": [
		{"id": "blizzard", "name": "风雪加剧", "short": "风雪加剧", "group": 4, "icon": "snow", "cal": "code",
			"lv": [2, 4], "fx": ["风雪缩圈提前，伤害 +30%", "风雪缩圈提前，伤害 +60%"]},
		{"id": "collapse", "name": "坍缩加速", "short": "坍缩加速", "group": 4, "icon": "collapse", "cal": "code",
			"lv": [2, 4], "fx": ["坍缩值累积 +25%", "坍缩值累积 +50%"]},
		{"id": "encircle", "name": "敌群合围", "short": "敌群合围", "group": 4, "icon": "wave", "cal": "code",
			"lv": [2], "fx": ["敌群 +60%，Boss 在场时敌群照常来袭"]},
	],
}

## 主题外观：赛季徽章用的点缀色、徽章母题、占位行动名
const THEMES := {
	"deep_sea": {"name": "水月", "op": "潮汐行动", "accent": Color8(96, 224, 232), "accent2": Color8(30, 92, 116), "motif": "jelly"},
	"sami": {"name": "萨米", "op": "雪境行动", "accent": Color8(226, 238, 246), "accent2": Color8(120, 140, 160), "motif": "peak"},
}

## 跨条目互斥（§11.3）：选其一时另一方降到最高可选级
const EXCLUSIVE := [["limit", 2, "boss_hp", 3]]


static func entries(theme: String) -> Array:
	return ENTRIES + THEME_ENTRIES.get(theme, THEME_ENTRIES.deep_sea)


static func level_of(e: Dictionary, tier: int) -> int:
	return int(e.lv[tier - 1]) if tier >= 1 and tier <= e.lv.size() else 0


## 条目组合 {id: 级} → 合约等级
static func total(theme: String, pick: Dictionary) -> int:
	var t := 0
	for e in entries(theme):
		t += level_of(e, int(pick.get(e.id, 0)))
	return t


static func group_sums(theme: String, pick: Dictionary) -> Array:
	var out := [0, 0, 0, 0, 0]
	for e in entries(theme):
		out[int(e.group)] += level_of(e, int(pick.get(e.id, 0)))
	return out


## 演示用的组合：合约等级 23（敌方增益 12 / Boss 2 / 我方减益 3 / 编队 0 / 主题 6）
const DEMO_PICK := {"active": 2, "stim": 2, "affix": 1, "boss_hp": 1, "erosion": 1, "candle": 1, "flood": 1, "abyss": 1}

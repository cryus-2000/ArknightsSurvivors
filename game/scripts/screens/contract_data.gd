extends RefCounted
## 危机合约条目表（docs/425 §12 规则表 v3 + §12.11 分数表 v0.4 + §12.13 第一批新键定级）。条目板 / 结算（screens/contract_screen.gd）与开局套用（core/contract.gd）都读这里。
## lv = 各级危机等级（选 Ⅲ 就是第三格的数，不叠加）；fx = 各级效果文字（条目卡第一行，§12.8）；
## lock = 要解锁的级（§11.4，用户 12-06 定：逐条解锁，带这一条的上一级通关一次就开；Contract.tier_open）；
## by_theme = 按主题覆盖（v1.3，docs/425 §14.17）：{主题: {lv / fx / eff / cal / lock 中要换的键}}，entries(主题) 取出时合并；没写的主题沿用通用值。
## cal = 状态：ok 已校准 / human 待真人数据 / code 新代码，待云端子批定级（分数为暂定）；icon = contract_ui.ICONS 的键。
## eff = 各级的效果，开局由 Contract.apply 套用：
##   dm {dmod 键: 倍率}  乘在底板（常规）修正表上；ds {dmod 键: 值} 直接写（控制 / 词条时刻这类绝对值）；
##   bm {balance 路径: 倍率} 乘在 balance.json 原值上；bs {balance 路径: 值} 直接写。
## 12-11 v1.3（docs/425 §14.17，docs/440 §5，用户批）：条目分数可按主题覆盖（by_theme）。萨米 进阶杂兵 3 / 7 → 1 / 2、Boss 强化 2 / 4 / 6 → 2 / 3 / 4、
## 惰性只留 Ⅰ（只剩词条提前）1 级；满选 水月 106 / 萨米 88；水月 情报受限 Ⅱ 3 → 2、残烛 3 / 6 → 2 / 4；深渊之息 Ⅱ 加强到 +100%（分数不变）；反机动标 human。
## 12-10 v1.2（docs/425 §14.16，S14）：猎杀小队 Ⅱ 减负（6→5 人、生命 ×3→×2、扑击间隔 1.0→1.3 秒）21 → 13；满选 水月 109 / 萨米 98。
## 12-10 v1.1（docs/425 §14.15，S13）：猎杀小队狼群式围猎重新定级 1 / 5 → 5 / 21；满选 水月 117 / 萨米 106。
## 12-09 v1.0（docs/425 §14.14，用户）：限时击破下板（代码与键保留），互斥随之去掉；满选 水月 101 / 萨米 90，条目 水月 22 / 萨米 19。
## 12-09 分数表 v0.9（docs/425 §14.13，用户「收不到真人数据」；S12 + S12b 云端定级 1232 局）：猎杀小队 1 / 5、狙击压制 2 / 3（ok）；精英护卫、物价上涨、战地救援、Boss 迅击下板；
## 阻抑 2 / 4、编制禁令 2 / 3、负重行军 2 / 4 标 judged。条目 水月 23 / 萨米 20，满选 106 / 95。物价上涨、战地救援、Boss 迅击下板。
## 12-09 分数表 v0.8（docs/425 §14.12，S11 云端定级 672 局）：专精限制改精二推迟后 2 / 4；编制禁令改医疗留 1 人后两档都 < 1 级，压到 1 / 2 标 human。
## 12-09 分数表 v0.7（docs/425 §14.11，S10 云端定级 1792 局）：结晶散逸 6 / 17、专精限制 12 / 13、编制禁令 6 / 16；阻抑 / 精英护卫 / 猎杀小队 / 狙击压制加强后仍 < 1 级，压到 1 / 2 标 human；限时击破按 S9 实测改 4 / 7。
## 12-08 v0.7 第三步：负重行军改冲刺充能格（N2，真人）、精英强化改精英护卫（N5）、新加猎杀小队（N6）、狙击压制（N7）。
## 12-08 v0.7 第二步：新加编制禁令（N1）、阻抑改次数上限（N3）、结晶散逸改磁铁不掉（N4）、专精限制（N8），分数暂定（cal = code），待 S9。
## 12-08 v0.7 第一步（docs/425 §14.9，用户「做」）：删成长迟滞、步履维艰、火力管制、重负、后期强化、增援延误；活性 / 刺激去掉 Ⅲ。
## 12-09 v0.6（docs/425 §14.6，用户「做吧」）：负重行军 / 战地救援按真人口径回板（cal = human，1 / 2 暂定）；结晶散逸加到 −50 / −75、源石残留拆回两级，云端定级：结晶散逸 1 / 6（S6）、源石残留 5 / 8（S7）。
## 12-08 分数表 v0.5（docs/425 §14.5，S5 云端定级）：测出 < 1 级的 6 条下板，移到 SHELVED（代码与键保留，不上条目板）。
## 12-08 第二批全部上表（增援延误、医疗短缺、后勤断供、重负、阻抑、后期强化、源石残留、限时击破、漫灌）；萨米两条暂不做（THEME_ENTRIES.sami 留空）。
## 12-08（§14.3）：隐秘行动删；结晶散逸 / 负重行军 / 战地救援按用户新口径改成现有键实装（分数暂定，cal = code）。

const GROUPS := ["成长", "续航", "构筑", "敌人", "Boss", "主题"]

const ENTRIES := [
	# ---- 成长
	{"id": "intel", "name": "情报受限", "short": "情报受限", "group": 0, "icon": "cards", "cal": "ok",
		"lv": [1, 3], "fx": ["升级时少一个选项", "升级与藏品选择都少一个选项"],
		"eff": [{"bs": {"levelup/pick_minus": 1}}, {"bs": {"levelup/pick_minus": 1, "relic/pick_minus": 1}}],
		# v1.3：水月 Ⅱ 实测与 Ⅰ 分不开（docs/440 §2.1：单测 −0.7、联合 0.3），按「台阶 ≥ 1」取 2；萨米没单测，沿用 3
		"by_theme": {"deep_sea": {"lv": [1, 2]}}},
	# 结晶散逸（v0.7 改行为，docs/425 §14.9 N4；S10 加强 §14.11）：磁铁不掉（pickups.drop）+ 离开画面的经验结晶不再自动回收、到时散逸（pickup/recall_lost）；
	# Ⅱ 另加拾取范围 −50%。S9 机器人不疼的原因：屏外结晶 6 秒自动回收，磁铁本来就可有可无
	# 12-15 用户：Ⅰ 太难、删 Ⅱ——只留一级，磁铁照常掉落，只剩屏外结晶散逸；分数暂定 3（cal = code，待云端定级）。旧存档的 Ⅱ 由 clean 剔除
	{"id": "scatter", "name": "结晶散逸", "short": "结晶散逸", "group": 0, "icon": "affix", "cal": "code",
		"lv": [3], "fx": ["离开画面的经验结晶会散逸"],
		"eff": [{"bs": {"pickup/recall_lost": 1}}]},
	# 专精限制（v0.8，§14.12，用户 12-09「精二质变不能禁」）：Ⅰ 升级卡不出机动 / 协同类；
	# Ⅱ 另加精二推迟——走到精二节点后博士再升 6 级才能晋升（levelup/e2_delay_lv，character.e2_gate；S10 基线约 4 级 / 2 分钟，算上本来的等待约晚 2 分钟）
	{"id": "spec", "name": "专精限制", "short": "专精限制", "group": 0, "icon": "late", "cal": "ok",
		"lv": [2, 3], "fx": ["升级不再出现机动类与协同类卡", "升级不再出现机动类与协同类卡；精英二晋升推迟：到达后博士再升 4 级才能晋升"],
		"eff": [{"bs": {"levelup/ban_mobility": 1, "levelup/ban_squad": 1}}, {"bs": {"levelup/ban_mobility": 1, "levelup/ban_squad": 1, "levelup/e2_delay_lv": 4}}]},
	# ---- 续航
	{"id": "erosion", "name": "源石环境：侵蚀", "short": "侵蚀", "group": 1, "icon": "heart_down", "cal": "ok",
		"lv": [1, 3], "fx": ["队长初始最大生命 -7%", "队长初始最大生命 -14%"],
		"eff": [{"dm": {"max_hp": 0.93}}, {"dm": {"max_hp": 0.86}}]},
	{"id": "cover", "name": "失去掩护", "short": "失去掩护", "group": 1, "icon": "shield", "cal": "ok",
		"lv": [1, 2], "fx": ["连续受击保护减弱：2 秒内承伤上限 70% → 85%", "连续受击保护减弱：2 秒内承伤上限 70% → 95%；受击后无敌时间 0.45 → 0.4 秒"],
		"eff": [{"bs": {"protect/any_2s_cap": 0.85}}, {"bs": {"protect/any_2s_cap": 0.95, "protect/hit_invuln": 0.4}}]},
	# 负重行军（v0.7 改行为，docs/425 §14.9 N2）：冲刺改成充能格——每格回复 6 秒（dash/cd × 5），Ⅰ 多一格（dash/charge_add）共 2 格、Ⅱ 只有 1 格；机动卡照常缩短。机器人测不准，按真人口径暂定
	{"id": "burden", "name": "负重行军", "short": "负重行军", "group": 1, "icon": "boot", "cal": "judged",
		"lv": [2, 4], "fx": ["冲刺可储存 2 次，每 6 秒回复 1 次", "冲刺只能储存 1 次，每 6 秒回复"],
		"eff": [{"bm": {"dash/cd": 5.0}, "bs": {"dash/charge_add": 1}}, {"bm": {"dash/cd": 5.0}}]},
	# 医疗短缺（#6，§12 改：补给箱回血包一起降）：队长自带回复、入队回复台阶、击杀回血掉落、补给箱回血包同降
	{"id": "medshort", "name": "医疗短缺", "short": "医疗短缺", "group": 1, "icon": "heart_down", "cal": "ok",
		"lv": [1], "fx": ["生命回复与回血掉落 -45%"],
		"eff": [{"bm": {"sustain/base_regen_mult": 0.55, "squad/regen_per_member": 0.55, "pickup/heal_kill_chance": 0.55, "crate/pack_pct": 0.55}}]},
	# ---- 构筑
	{"id": "scarce", "name": "物资匮乏", "short": "物资匮乏", "group": 2, "icon": "box", "cal": "ok",
		"lv": [2], "fx": ["精英不再掉落藏品"],
		"eff": [{"bs": {"relic/elite_drop_chance": 0}}]},
	# 编制禁令（v0.8，§14.12，用户 12-09「医疗别全禁，多少留点；重装保留；编队上限不要砍」）：招募 / 更换 / 邀请不出辅助，
	# 编队（含队长）医疗满 1 人后不再出医疗（progression.banned_cls、levelup/medic_max）；Ⅱ 另加回复 ×0.7（同医疗短缺的四个乘数）
	{"id": "ban_cls", "name": "编制禁令", "short": "编制禁令", "group": 2, "icon": "lock", "cal": "judged",
		"lv": [2, 3], "fx": ["招募不再出现辅助干员；医疗干员最多 1 名", "招募不再出现辅助干员；医疗干员最多 1 名；生命回复与回血掉落 -30%"],
		"eff": [{"bs": {"levelup/ban_support": 1, "levelup/medic_max": 1}},
			{"bs": {"levelup/ban_support": 1, "levelup/medic_max": 1}, "bm": {"sustain/base_regen_mult": 0.7, "squad/regen_per_member": 0.7, "pickup/heal_kill_chance": 0.7, "crate/pack_pct": 0.7}}]},
	# 源石环境：阻抑（v0.7 改行为，§14.9 N3；S10 加强 §14.11）：一局终结技次数上限（连携终结技算一次），用完不再充能（run/ult.gd spent）；
	# 另加队友连携冷却 ×2 / ×4（ult/combo_cd_mult）。S9 机器人不疼的原因：终结技击杀占比大但不决定胜负，连携照常转
	{"id": "ult_cap", "name": "源石环境：阻抑", "short": "阻抑", "group": 2, "icon": "ult", "cal": "judged",
		"lv": [1, 3], "fx": ["终结技一局最多释放 3 次；连携冷却 ×1.5", "终结技一局最多释放 2 次；连携冷却 ×2.5"],
		"eff": [{"bs": {"ult/max_casts": 3}, "bm": {"ult/combo_cd_mult": 1.5}}, {"bs": {"ult/max_casts": 2}, "bm": {"ult/combo_cd_mult": 2.5}}]},
	# ---- 敌人
	{"id": "active", "name": "源石环境：活性", "short": "活性", "group": 3, "icon": "hp_up", "cal": "ok",
		"lv": [2, 4], "fx": ["敌人生命 +12%", "敌人生命 +28%"],
		"eff": [{"dm": {"enemy_hp": 1.12}}, {"dm": {"enemy_hp": 1.28}}]},
	{"id": "stim", "name": "源石环境：刺激", "short": "刺激", "group": 3, "icon": "atk_up", "cal": "ok",
		"lv": [2, 4], "fx": ["敌人造成的伤害 +10%", "敌人造成的伤害 +20%"],
		"eff": [{"dm": {"enemy_dmg": 1.1}}, {"dm": {"enemy_dmg": 1.2}}]},
	{"id": "antimob", "name": "反机动", "short": "反机动", "group": 3, "icon": "speed", "cal": "human",
		"lv": [1], "fx": ["行动迟缓的普通敌人移速 +30%"],   # v1.3：机器人局反而好打（docs/440 单测 −2.9），按「Ⅰ ≥ 1」留 1，待真人数据
		"eff": [{"bs": {"enemy/spd_gain": 1.35}}]},
	# 猎杀小队 / 狙击压制（v0.7 新，§14.9 N6 / N7，本作拟）：run/contract_foes.gd。S10 加强（§14.11）：小队不掉经验（barren）、更密更多；
	# 狙击 Ⅰ / Ⅱ 伤害 15% / 20% 最大生命、Ⅱ 锁定段 0.4 → 0.3 秒
	# v0.9（§14.13）：小队生命 ×5 / ×6、移速 ×1.4 / ×1.5（enemy/hunt_hp_mult、hunt_spd_mult）；狙击 snipe_hp_frac 0.4 / 0.54（× bullet_dmg_mult 0.75 ≈ 30% / 40% 最大生命），锁定段 0.15 / 0.08 秒（S12 机器人照躲）。画面同 v2 录像
	# S12b 实测：猎杀 Ⅰ +0.7 / Ⅱ +5.2（S12）、狙击 Ⅰ +1.6 / Ⅱ +3.0 → 1 / 5、2 / 3
	# 猎杀小队 v3（12-09 用户「像是送人头来的」）：改行为——少而精的猎手分路包抄、圈住队长、轮流带预警扑击、圈跟着走，25 秒撤；分数待 S13（cal code）
	# S13（docs/425 §14.15，12-10 狼群式围猎 v3b）：Ⅰ +4.6 ± 2.3 / Ⅱ +21.1 ± 4.1 → 5 / 21；S14（§14.16）Ⅱ 减负：5 人、生命 ×2、扑击间隔 1.3 秒，+12.6 ± 3.0 → 13
	{"id": "hunt", "name": "猎杀小队", "short": "猎杀小队", "group": 3, "icon": "speed", "cal": "ok",
		"lv": [3, 7], "fx": ["每 45 秒 4 名猎手分两路包抄，散开游走、轮流扑击", "每 35 秒 4 名猎手分三路包抄，散开游走、轮流扑击，扑击更频繁"],
		"eff": [{"bs": {"enemy/hunt_every": 45, "enemy/hunt_n": 4, "enemy/hunt_routes": 2, "enemy/hunt_hp_mult": 1.8, "enemy/hunt_dmg_mult": 1.2, "enemy/hunt_pounce_gap": 1.6}},
			{"bs": {"enemy/hunt_every": 35, "enemy/hunt_n": 4, "enemy/hunt_routes": 3, "enemy/hunt_hp_mult": 1.5, "enemy/hunt_dmg_mult": 1.4, "enemy/hunt_pounce_gap": 1.4}}]},
	{"id": "snipe", "name": "狙击压制", "short": "狙击压制", "group": 3, "icon": "atk_up", "cal": "ok",
		"lv": [1, 2], "fx": ["每 18 秒屏外狙击一次，先拉预警线；命中约损失 22% 最大生命", "每 14 秒屏外狙击一次，预警更短；命中约损失 30% 最大生命"],
		"eff": [{"bs": {"enemy/snipe_every": 18, "enemy/snipe_hp_frac": 0.3, "enemy/snipe_lock": 0.25}}, {"bs": {"enemy/snipe_every": 14, "enemy/snipe_hp_frac": 0.4, "enemy/snipe_lock": 0.15}}]},
	# 进阶杂兵（docs/425 §12.30–31，12-05 用户批准）：有进阶型的杂兵换成进阶型（原作富营养 / 退行 / 凿冰人 / 亢角兽），掉落与经验不变；分数暂按方案初猜，等招式定稿后云端定级
	{"id": "advmob", "name": "强化个体", "short": "强化个体", "group": 3, "icon": "swarm", "cal": "ok",
		"lv": [2, 4], "fx": ["四分之一的普通敌人换成强化个体", "六成普通敌人换成强化个体"],
		"eff": [{"bs": {"enemy/adv_frac": 0.25}}, {"bs": {"enemy/adv_frac": 0.6}}],
		# v1.3：萨米只有凿冰人、亢角兽 2 种进阶型，单测 1.9 ± 2.2、联合 1.6 ± 1.5（docs/440 §2.2）
		"by_theme": {"sami": {"lv": [1, 2]}}},
	{"id": "inert", "name": "源石环境：惰性", "short": "惰性", "group": 3, "icon": "frost", "cal": "ok",
		"lv": [2, 3], "fx": ["带词条的敌人与寒霜、束缚、创口都提前到 5:00", "另加队长受到的控制时间 +30%"],
		"eff": [{"ds": {"affix_start": 300.0, "affix_max": 0.35, "ctrl_start": 300.0}},
			{"ds": {"affix_start": 300.0, "affix_max": 0.35, "ctrl_start": 300.0}, "bs": {"enemy/ctrl_dur_mult": 1.3}}],
		# v1.3（docs/439 P1）：萨米敌人没有寒霜 / 束缚 / 创口，控制两项不起作用，只留 Ⅰ 的词条提前。
		# 分数按词条那一半给 1：§11 单测「敌方词条」（同样 5:00 / 45%）1.4 ± 1.1 → 1；萨米底板本来就松（docs/440 §2.2），不往上取
		"by_theme": {"sami": {"lv": [1], "cal": "judged", "fx": ["带词条的敌人提前到 5:00 出现，出现概率上限 35%"],
			"eff": [{"ds": {"affix_start": 300.0, "affix_max": 0.35}}]}}},
	# 源石残留（#29，v0.6 用户 12-09）：Ⅰ 普通敌人死亡处留 2 秒伤害区（无精英爆裂）；Ⅱ 精英死亡爆裂 + 3 秒伤害区；伤害区伤害 Ⅰ ×0.5 / Ⅱ ×0.85，12-17 下调到 ×0.3 / ×0.35、Ⅱ 伤害区也改 2 秒（docs/425 §14.18）（S6 两档同剂量倒挂后改，S7 实测 5.7 / 8.2 → 5 / 8；enemy/death_burst、death_pool*）
	{"id": "residue", "name": "源石残留", "short": "源石残留", "group": 3, "icon": "collapse", "cal": "ok",
		"lv": [3, 5], "fx": ["普通敌人死亡处留下 2 秒伤害区", "精英死亡时爆裂；普通敌人死亡处留下 2 秒伤害区"],
		"eff": [{"bs": {"enemy/death_pool": 1, "enemy/death_pool_secs": 2}, "bm": {"enemy/death_pool_dps": 0.3}},
			{"bs": {"enemy/death_burst": 1, "enemy/death_pool": 1, "enemy/death_pool_secs": 2}, "bm": {"enemy/death_pool_dps": 0.35}}]},
	# ---- Boss
	{"id": "boss_hp", "name": "Boss 强化", "short": "Boss 强化", "group": 4, "icon": "boss", "cal": "ok",
		"lv": [1, 3, 4], "fx": ["Boss 生命 +10%", "Boss 生命 +25%", "Boss 生命 +25%，最终 Boss 生命再 +20%"], "lock": [3],
		"eff": [{"dm": {"boss_hp": 1.1}}, {"dm": {"boss_hp": 1.25}}, {"dm": {"boss_hp": 1.25, "final_boss_hp": 1.2}}],
		# v1.3（协调人定）：萨米 Ⅲ 单测 2.9 ± 2.2、联合 2.9 ± 1.6（docs/440 §2.2）→ 取 4（误差内且保持递增）；Ⅰ / Ⅱ 萨米没单测，不凭推断下压，Ⅱ 取 3 让位递增
		"by_theme": {"sami": {"lv": [1, 2, 3]}}},
]

## 下板条目：v0.9（docs/425 §14.13，12-09 用户「收不到真人数据」）把机器人测不到 1 级的纯数值条目下板，代码与键保留：
## 物价上涨、战地救援、Boss 迅击；精英护卫（行为条目，S12 加强后机器人仍测不出，协调人 12-09 定下板）
const SHELVED := [
	{"id": "pricey", "name": "物价上涨", "short": "物价上涨", "group": 2, "icon": "affix", "cal": "human",
		"lv": [1], "fx": ["商店价格 +60%"],
		"eff": [{"bs": {"shop/price_mult": 1.6}}]},
	# 战地救援（§14.3，用户 12-08）：突击站位的队友倒地后复活时间 ×1.5 / ×2（command/revive_secs）；随行队友本来就不倒地
	{"id": "rescue", "name": "战地救援", "short": "战地救援", "group": 2, "icon": "squad", "cal": "human",
		"lv": [1, 2], "fx": ["突击中倒地的队友复活时间 ×1.5", "突击中倒地的队友复活时间 ×2"],
		"eff": [{"bm": {"command/revive_secs": 1.5}}, {"bm": {"command/revive_secs": 2.0}}]},
	{"id": "boss_fast", "name": "Boss 迅击", "short": "Boss 迅击", "group": 4, "icon": "warn", "cal": "human",
		"lv": [1, 3], "fx": ["Boss 招式预警缩短 15%", "Boss 招式预警缩短 25%，Boss 伤害 +15%"],
		"eff": [{"dm": {"boss_warn": 0.85}}, {"dm": {"boss_warn": 0.75, "boss_dmg": 1.15}}]},
	# 精英护卫（v0.7 由精英强化改行为，§14.9 N5）：精英带护卫一起出场（spawner._elite_guards）
	# S10 加强（§14.11）：护卫不掉经验 / 不充能（barren），护卫活着时精英受到伤害 −50%（enemy/elite_guard_dr）。S9 机器人不疼的原因：护卫是白送的经验
	# v0.9（§14.13）：减伤 −85% / −95% 后 S12 机器人仍 ≈ 0 级（赢局不需要打精英，改数字无解），协调人 12-09 定下板
	{"id": "elite", "name": "精英护卫", "short": "精英护卫", "group": 3, "icon": "elite", "cal": "human",
		"lv": [1, 2], "fx": ["精英出场时带 6 只护卫，护卫在场时精英受到伤害 -85%", "精英出场时带 10 只护卫，护卫在场时精英受到伤害 -95%"],
		"eff": [{"bs": {"enemy/elite_guard": 6, "enemy/elite_guard_dr": 0.85}}, {"bs": {"enemy/elite_guard": 10, "enemy/elite_guard_dr": 0.95}}]},
	# 限时击破 v1.0 下板（docs/425 §14.14，用户 12-09：Boss 战按 60–120 秒设计，限时会让演出 / 动画强行拖时间；排行按通关用时已奖励打得快）
	# 限时击破（#24，§12.5）：最终 Boss 登场后限时内没击破即失败（game._update，contract/final_limit 秒）；顶栏 Boss 血条下倒计时
	{"id": "limit", "name": "限时击破", "short": "限时击破", "group": 4, "icon": "clock", "cal": "ok",
		"lv": [4, 7], "fx": ["最终 Boss 登场后 3:00 内未击破即失败", "最终 Boss 登场后 2:00 内未击破即失败"], "lock": [2],
		"eff": [{"bs": {"contract/final_limit": 180}}, {"bs": {"contract/final_limit": 120}}]},
]

## 主题专属（group 5）。萨米两条要先给主题 mechanics.json 加覆盖口，与敌群合围一起排第二批
const THEME_ENTRIES := {
	"deep_sea": [
		# v1.3：单测 −0.1 / 3.4、联合 1.7 / 3.8（docs/440 §2.1）→ 3 / 6 改 2 / 4
		{"id": "candle", "name": "残烛", "short": "残烛", "group": 5, "icon": "lamp", "cal": "ok",
			"lv": [1, 3], "fx": ["受击灯火损失 +20%，灯油掉落 -20%", "受击灯火损失 +40%，灯油掉落 -40%"],
			"eff": [{"dm": {"lamp_hit": 1.2, "oil_drop": 0.8}}, {"dm": {"lamp_hit": 1.4, "oil_drop": 0.6}}]},
		# v1.3：两档机器人局都测不疼（docs/440 单测 −2.1 / −1.7），分数按「Ⅰ ≥ 1」留 1 / 2，Ⅱ 加到 +100%（§11 定级时就写过可加）
		{"id": "abyss", "name": "深渊之息", "short": "深渊之息", "group": 5, "icon": "mire", "cal": "ok",
			"lv": [1, 2], "fx": ["溟痕伤害与神经损伤累积 +30%", "溟痕伤害与神经损伤累积 +100%，引航灯标间隔 +30%"],
			"eff": [{"dm": {"mire_dmg": 1.3, "nerve_rate": 1.3}}, {"dm": {"mire_dmg": 2.0, "nerve_rate": 2.0, "beacon_every": 1.3}}]},
		# 漫灌（D2，§12.6）：大群 +60%、Boss 在场时照常来袭；合约加出来的那部分打「贫瘠」标记，什么都不掉（enemy/horde_barren）
		{"id": "flood", "name": "漫灌", "short": "漫灌", "group": 5, "icon": "wave", "cal": "ok",
			"lv": [2], "fx": ["大群 +40%，Boss 在场时照常来袭；多出来的敌人什么都不掉"],
			"eff": [{"dm": {"horde": 1.4}, "ds": {"horde_in_boss": 1}, "bs": {"enemy/horde_barren": 1}}]},
	],
	"sami": [],
}

## 主题外观：赛季徽章用的点缀色、徽章母题、占位行动名
const THEMES := {
	"deep_sea": {"name": "水月", "op": "潮汐行动", "accent": Color8(96, 224, 232), "accent2": Color8(30, 92, 116), "motif": "jelly", "emblem_tex": "deep"},
	"sami": {"name": "萨米", "op": "雪境行动", "accent": Color8(226, 238, 246), "accent2": Color8(120, 140, 160), "motif": "peak", "emblem_tex": "sami"},
}

## 跨条目互斥（§11.3 / §12.4）：[甲, 甲的级, 乙, 乙的级]，两边同时达到时后选的那方把另一方降到最高可选级。
## v1.0（§14.14）限时击破下板，最后一处互斥「限时击破 Ⅱ ⟂ Boss 强化 Ⅲ」随之去掉；机制（max_total / 条目板降级）保留
const EXCLUSIVE := []


static func theme_of(theme: String) -> String:
	return theme if THEMES.has(theme) else "deep_sea"


static var _merged := {}


## 本主题的条目板：通用条目（套上 by_theme 覆盖）+ 主题专属。结果按主题缓存，调用方只读不改
static func entries(theme: String) -> Array:
	var th := theme_of(theme)
	if not _merged.has(th):
		var out := []
		for e in ENTRIES + THEME_ENTRIES.get(th, []):
			var ov: Dictionary = e.get("by_theme", {}).get(th, {})
			if ov.is_empty():
				out.append(e)
				continue
			var m: Dictionary = e.duplicate()
			m.merge(ov, true)
			out.append(m)
		_merged[th] = out
	return _merged[th]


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


## 满选：每条取最高级（§12.9 口径），再扣互斥：每对互斥里让损失小的一方降一级
static func max_total(theme: String) -> int:
	var t := 0
	for e in entries(theme):
		t += int(e.lv[e.lv.size() - 1])
	for x in EXCLUSIVE:
		var a := entry(theme, str(x[0]))
		var b := entry(theme, str(x[2]))
		if a.is_empty() or b.is_empty() or a.lv.size() < int(x[1]) or b.lv.size() < int(x[3]):
			continue
		var la := int(a.lv[a.lv.size() - 1]) - level_of(a, int(x[1]) - 1)
		var lb := int(b.lv[b.lv.size() - 1]) - level_of(b, int(x[3]) - 1)
		t -= mini(la, lb)
	return t

# -*- coding: utf-8 -*-
"""docs/455 候选规格：音名 → {zh 中文说明, cur 现版文件, rec 推荐, v {字母: (一句话, [层…])}}。层的写法见 gen_sfx_upgrade_1225.L。"""
from gen_sfx_upgrade_1225 import L

SPEC = {}


def S(name, zh, cur, rec, v, **kw):
    SPEC[name] = dict(zh=zh, cur=cur, rec=rec, v=v, **kw)


# ---- 萨米 Boss：按材料分的起手 / 命中（现在五种材料共用 cue_land_start / cue_land_hit 两条合成低音）
S("bm_ice_start", "冰 · 起手", "cue_land_start", "A", {
    "A": ("冰面裂开的细碎声，压着一点低气流", [L("p_skill_iceprickbuff2", 0, 0.62, tone=0.25, head=20, tail=0.3), L("p_atk_iceprick_n", 0, 0.18, db=-3, tone=0.3, tail=0.07, hp=700)]),
    "B": ("寒气聚拢，末尾一声脆裂", [L("p_skill_goldswordcold", 0, 0.6, tone=0.2, tail=0.35, hp=150), L("p_atk_icecamera_h", 0, 0.3, at=0.28, db=-4, tone=0.3, tail=0.1)]),
}, att=400, ofs=-4)
S("bm_ice_hit", "冰 · 命中", "cue_land_hit", "A", {
    "A": ("冰锥砸碎：硬起音、碎冰散落，底下有重量", [L("p_imp_iceprick_d", 0, 0.5, tone=0.3, tail=0.16), L("p_imp_icecamera_h", 0, 0.3, db=-5, tone=0.3, tail=0.09, hp=500)]),
    "B": ("整块冰崩裂，更沉、碎片更长", [L("p_skill_iceprickexplo", 0, 0.7, tone=0.35, tail=0.25), L("p_imp_iceprick_n", 0, 0.25, db=-3, tone=0.2, tail=0.08)]),
}, ofs=-2)
S("bm_earth_start", "土石 · 起手", "cue_land_start", "A", {
    "A": ("地下碎石滚动、往上顶", [L("p_skill_rocksleep", 0, 0.65, tone=0.3, tail=0.45), L("p_atk_earthprick_h", 0, 0.5, db=-5, tone=0.4, pre=True)]),
    "B": ("一声闷裂后土块松动", [L("p_skill_breachinground_cast", 0, 0.55, tone=0.3, tail=0.3), L("p_skill_rocksleep", 0.3, 0.45, at=0.1, db=-6, tone=0.3, tail=0.3)]),
}, att=400, ofs=-4)
S("bm_earth_hit", "土石 · 命中", "cue_land_hit", "A", {
    "A": ("冻土块砸地：重一下、碎石溅开", [L("p_skill_MHshieldaxe_ground2", 0, 0.55, tone=0.3, tail=0.2), L("p_atk_earthprick_s", 0, 0.4, db=-3, tone=0.4, tail=0.15)]),
    "B": ("地面整片塌一下，低频更足", [L("p_skill_shieldhitground", 0, 0.6, tone=0.4, tail=0.22), L("p_imp_bighammer_h", 0, 0.4, db=-4, tone=0.2, tail=0.12, hp=200)]),
}, ofs=-2)
S("bm_wood_start", "藤木 · 起手", "cue_land_start", "A", {
    "A": ("粗枝被拉弯、绷紧的吱嘎声", [L("p_atk_MHPurebow_draw", 0, 0.75, tone=0.5, pre=True), L("p_atk_gtshpbrnch_n", 0, 0.42, at=0.1, db=-6, tone=0.3)]),
    "B": ("藤条抽离地面，叶子沙沙带过", [L("p_atk_brmblhl_n", 0, 0.5, tone=0.3), L("p_atk_gtshpbrnch_d", 0, 0.6, db=-3, tone=0.3, tail=0.4)]),
}, att=700, ofs=-4)
S("bm_wood_hit", "藤木 · 命中", "cue_land_hit", "A", {
    "A": ("藤鞭抽实：一声脆响接断枝", [L("p_imp_whip_h", 0, 0.3, tone=0.3, tail=0.1), L("p_imp_brmblhl_n", 0, 0.45, db=-2, tone=0.3, tail=0.15)]),
    "B": ("粗木断裂，低频更足", [L("p_imp_gtshpbrnch_d", 0, 0.5, tone=0.3, tail=0.18), L("p_imp_axe_h", 0, 0.35, db=-3, tone=0.2, tail=0.1)]),
}, ofs=-2)
S("bm_fire_start", "火 · 起手", "cue_land_start", "A", {
    "A": ("火苗窜起、往上涌", [L("p_skill_fireboomcast", 0, 0.7, tone=0.3, pre=True), L("p_skill_fireblock_n", 0, 0.45, db=-5, tone=0.2, hp=300)]),
    "B": ("喷口点着，短促一呼", [L("p_atk_firespear_h", 0, 0.5, tone=0.3, tail=0.3), L("p_atk_darkfire_n", 0, 0.2, db=-4, tone=0.2)]),
}, att=700, ofs=-4)
S("bm_fire_hit", "火 · 命中", "cue_land_hit", "A", {
    "A": ("火团炸开：爆一下，余火噼啪", [L("p_imp_darkfire_n", 0, 0.55, tone=0.35, tail=0.2), L("p_imp_firespear_h", 0, 0.45, db=-4, tone=0.3, tail=0.15)]),
    "B": ("熔岩溅落，更闷更重", [L("p_skill_flameexplo_4", 0, 0.45, tone=0.4, tail=0.2), L("p_skill_fireboomshot", 0, 0.4, db=-3, tone=0.3, tail=0.15)]),
}, ofs=-2)
S("bm_sand_start", "沙 · 起手", "cue_land_start", "A", {
    "A": ("沙粒流动，越来越急", [L("p_atk_sandswd_s", 0.1, 0.7, tone=0.3, pre=True), L("p_atk_sandatk_h", 0, 0.3, db=-6, tone=0.3)]),
    "B": ("一把沙撒开，短、干", [L("p_atk_sandswd_h", 0, 0.45, tone=0.3, tail=0.25), L("p_atk_sandtrap_n", 0, 0.2, db=-4, tone=0.3, tail=0.1)]),
}, att=700, ofs=-4)
S("bm_sand_hit", "沙 · 命中", "cue_land_hit", "A", {
    "A": ("一大把沙砸在地上散开", [L("p_imp_sandexplo_n", 0, 0.6, tone=0.4, tail=0.25), L("p_imp_sandatk_n", 0, 0.3, db=-1, tone=0.3, tail=0.1)]),
    "B": ("更干更脆的沙砾撞击", [L("p_imp_sandswd_h", 0, 0.45, tone=0.2, tail=0.14), L("p_imp_sandatk_h", 0, 0.4, db=-3, tone=0.3, tail=0.15)]),
}, ofs=-2)

# ---- 实战里最常听到的通用音
S("tentacle", "触手抽打 / 落水", "tentacle", "A", {
    "A": ("湿的触手抽实：有拍击、有水", [L("p_imp_tentacle_n", 0, 0.3, tone=0.4, tail=0.1), L("p_imp_waterbubble_n", 0, 0.28, db=-3, tone=0.3, tail=0.09)]),
    "B": ("水团砸开，水花更明显", [L("p_imp_waterball_h", 0, 0.32, tone=0.3, tail=0.1), L("p_imp_waterball_n", 0, 0.25, db=-4, tone=0.3, tail=0.09)]),
})
S("boom", "爆炸 / 重落地", "boom", "A", {
    "A": ("爆一下就收：硬起音、低频重量", [L("p_imp_powerpunch_h", 0, 0.45, tone=0.4, tail=0.16), L("p_imp_magexplo_s", 0, 0.4, db=-3, tone=0.5, tail=0.18)]),
    "B": ("更炸：带碎屑飞散", [L("p_imp_fireboom_n", 0.12, 0.5, tone=0.4, tail=0.2), L("p_skill_MHshieldaxe_ground", 0.1, 0.4, db=-4, tone=0.2, tail=0.15)]),
})
S("skill", "敌人技能预警", "skill", "B", {
    "A": ("短促的聚气一响", [L("p_atk_darkstaffeye_h", 0.1, 0.3, tone=0.4, tail=0.14), L("p_atk_gmag_n", 0.02, 0.2, db=-3, tone=0.3, tail=0.1)]),
    "B": ("更短更干的一下，只提醒不抢戏", [L("p_atk_gmag_n", 0.04, 0.22, tone=0.3, tail=0.1, lp=7000)]),
}, att=160)
S("roar", "怪物吼叫", "roar", "A", {
    "A": ("真的兽吼：先冲一下再落下去", [L("p_skill_wolfroar", 0, 1.0, tone=0.9, rate=0.92)]),
    "B": ("更低更闷，像大家伙从胸腔里出来", [L("p_skill_wolfroar", 0, 1.1, tone=0.9, rate=0.75, lp=5000), L("p_atk_vwwolff", 0, 0.8, rate=0.7, db=-5, tone=0.8, lp=4000)]),
}, att=200)
S("op_mizuki_hit", "水月 · 命中", "op_mizuki_hit", "A", {
    "A": ("触手抽中，湿、短", [L("p_imp_tentacle_n", 0, 0.14, tone=0.3, tail=0.05), L("p_imp_waterball_h", 0, 0.12, db=-5, tone=0.3, tail=0.04)]),
    "B": ("水泡破开的一下", [L("p_imp_bublwlf_h", 0, 0.16, tone=0.3, tail=0.05)]),
}, max=0.18)
S("op_skadi_hit", "斯卡蒂 · 命中", "op_skadi_hit", "A", {
    "A": ("重剑砍实：先利后沉", [L("p_imp_hdvysword_n", 0, 0.24, tone=0.3, tail=0.08), L("p_imp_powerpunch_h", 0, 0.18, db=-4, tone=0.3, tail=0.06)]),
    "B": ("海水裹着的一剑，低频更足", [L("p_imp_seasword_n", 0, 0.24, tone=0.3, tail=0.08), L("p_imp_punchhit_n", 0, 0.2, db=-2, tone=0.3, tail=0.07)]),
}, max=0.3)
S("op_eyjafjalla_hit", "艾雅法拉 · 火球命中", "op_eyjafjalla_hit", "B", {
    "A": ("火团扑上去：短促一爆、带火星", [L("p_imp_darkfire_n", 0, 0.24, tone=0.35, tail=0.08), L("p_imp_firemag_n", 0, 0.26, db=-3, tone=0.5, tail=0.1)]),
    "B": ("更轻更干，连发时不糊", [L("p_imp_firespear_h", 0, 0.18, tone=0.3, tail=0.06), L("p_imp_punchhit_n", 0, 0.14, db=-3, tone=0.4, tail=0.05)]),
}, max=0.28)
S("op_eyjafjalla_big", "艾雅法拉 · 熔岩落点", "op_eyjafjalla_big", "B", {
    "A": ("熔岩块砸地炸开", [L("p_skill_flameexplo_4", 0, 0.4, tone=0.4, tail=0.15), L("p_imp_darkfire_n", 0, 0.36, db=-2, tone=0.3, tail=0.12)]),
    "B": ("爆得更散，火星更多", [L("p_imp_firespear_h", 0, 0.4, tone=0.3, tail=0.14), L("p_imp_firemag_n", 0, 0.4, db=-2, tone=0.5, tail=0.16)]),
})
S("swing_heavy", "重挥 / 冲刺起冲", "swing_heavy", "A", {
    "A": ("重物抡起来的风声", [L("p_atk_hdvysword_s", 0.05, 0.42, tone=0.3, tail=0.2), L("p_atk_dbsword_n", 0, 0.24, db=-3, tone=0.3, tail=0.12)]),
    "B": ("更快更薄的一道", [L("p_atk_lightsword_n", 0, 0.34, tone=0.3, tail=0.15)]),
}, max=0.5, att=150)
S("op_kaltsit_atk", "凯尔希 · Mon3tr 爪击", "op_kaltsit_atk", "A", {
    "A": ("爪子撕开皮肉，利、短", [L("p_imp_ddmetalclaw_n", 0, 0.14, tone=0.2, tail=0.05), L("p_imp_cypunch_n", 0, 0.12, db=-4, tone=0.3, tail=0.04)]),
    "B": ("带风声的一爪", [L("p_atk_ddmetalclaw_h", 0.06, 0.18, tone=0.3, tail=0.07), L("p_imp_punch8bit", 0, 0.1, at=0.02, db=-3, tone=0.3, tail=0.04)]),
}, max=0.2, att=80)
S("op_kaltsit_s1", "凯尔希 · 指令一", "op_kaltsit_s1", "A", {
    "A": ("甲壳合拢的一声", [L("p_atk_slbless_n", 0, 0.34, tone=0.2, tail=0.12), L("p_imp_magshield_n", 0, 0.2, db=-3, tone=0.2, tail=0.07)]),
    "B": ("机件咬合，更短", [L("g_ui_gearlock", 0, 0.2, tone=0.3, tail=0.07), L("p_imp_blunt_w", 0, 0.16, db=-2, tone=0.3, tail=0.06)]),
}, max=0.4)
S("op_kaltsit_heal", "凯尔希 · 治疗", "op_kaltsit_heal", "B", {
    "A": ("药剂推出去的一口气", [L("p_atk_heal_water", 0.04, 0.3, tone=0.3, tail=0.12, lp=9000)]),
    "B": ("医疗枪的轻响", [L("p_atk_healpistol_n", 0, 0.24, tone=0.3, tail=0.08)]),
}, max=0.35, att=120)

# ---- 第二批（12-25 用户「别的一些主要音效，比如说升级之类的」）。奖励类要有「得到了东西」的分量：中低频有身体、上面一下清楚的起音，不带音阶；低于 90 Hz 的收掉，免得又闷
S("levelup", "升级 · 选卡", "levelup", "A", {
    "A": ("装置锁紧：清楚的一扣，中低频有身体", [L("g_ui_techupgrade", 0, 0.42, tone=0.2, tail=0.12, hp=220), L("g_ui_targethint", 0, 0.3, db=1, tone=0.2, tail=0.1, hp=120), L("p_imp_lanternsoul_h", 0, 0.25, db=-3, tone=0.3, tail=0.08, hp=150)]),
    "B": ("翻开卡片：纸面一掀，带一口气流", [L("g_ui_unlock", 0, 0.45, tone=0.25, tail=0.14, hp=110), L("g_ui_newspopup", 0, 0.3, db=-3, tone=0.3, tail=0.08), L("g_ui_collection", 0.06, 0.35, db=-5, tone=0.3, tail=0.12, hp=120, fin=4)]),
})
S("promote", "晋升 · 精英化", "levelup", "A", {
    "A": ("落定再展开：比升级沉一点、长一倍", [L("g_ui_specialbosskill", 0, 0.8, tone=0.25, tail=0.28, hp=110, lp=7000), L("p_skill_shieldhitground", 0, 0.6, db=5, tone=0.4, tail=0.22, hp=85), L("g_ui_targethint", 0, 0.3, db=2, tone=0.2, tail=0.14, hp=110), L("g_ui_techupgrade", 0, 0.3, db=-4, tone=0.2, tail=0.1, hp=200)]),
    "B": ("旗帜抖开、气流冲上来", [L("g_ui_rldisasterclear", 0, 0.8, tone=0.25, tail=0.3, hp=130), L("g_ui_seal", 0, 0.18, db=-3, tone=0.3), L("p_imp_lanternsoul_h", 0, 0.3, db=3, tone=0.3, tail=0.12, hp=100), L("p_atk_lightsword_n", 0, 0.5, db=-3, tone=0.25, tail=0.18, hp=130, lp=7000)]),
}, ofs=1)
S("relic", "获得藏品 · 补给", "relic", "A", {
    "A": ("开箱：木箱一声闷响，里面的东西轻轻一碰", [L("p_imp_lanternsoul_h", 0, 0.3, db=3, tone=0.4, tail=0.12, hp=100), L("g_ui_unlock", 0, 0.35, db=-3, tone=0.2, tail=0.1, hp=150, lp=7000)]),
    "B": ("盖章：短促一按，纸面摩擦", [L("g_ui_seal", 0, 0.18, tone=0.4), L("g_ui_tearupstamp", 0, 0.25, db=-6, tone=0.3, tail=0.07), L("g_ui_targethint", 0, 0.25, db=1, tone=0.2, tail=0.08, hp=110), L("p_imp_lanternsoul_h", 0, 0.25, db=-3, tone=0.3, tail=0.08, hp=150)]),
})
S("dodge", "冲刺", "dodge", "A", {
    "A": ("衣摆带风，蹬地一下", [L("p_skill_redflash", 0, 0.32, tone=0.2, tail=0.12, hp=250, lp=6500), L("p_atk_lightoff", 0, 0.22, db=-4, tone=0.3, tail=0.08, lp=5000)]),
    "B": ("更贴地：脚步蹬开，风声更低", [L("p_skill_jumphammer_1", 0, 0.34, tone=0.2, tail=0.12, hp=120), L("p_atk_watercannon_n", 0, 0.16, db=-5, tone=0.2, tail=0.06)]),
}, att=90)
S("oil", "拾取灯油", "oil", "A", {
    "A": ("油瓶一提，液体晃一下", [L("g_ui_changebottle", 0, 0.32, tone=0.35, tail=0.12), L("p_atk_waterbubble_n", 0, 0.22, db=-5, tone=0.25, tail=0.07)]),
    "B": ("灌进灯里：短短一咕", [L("p_atk_watermag_s", 0, 0.2, tone=0.1, tail=0.05), L("p_imp_waterbubble_n", 0, 0.32, db=-2, tone=0.3, tail=0.1), L("g_ui_changebottle", 0, 0.2, db=-6, tone=0.3, tail=0.08)]),
}, att=90)
S("beacon_lit", "灯标点亮", "beacon_lit", "A", {
    "A": ("火一下窜着，热气往外推", [L("p_skill_fireboomcast", 0, 0.8, tone=0.3, tail=0.35), L("p_imp_lanternsoul_n", 0, 0.5, db=-3, tone=0.3, tail=0.15)]),
    "B": ("大灯合闸：重重一扣，灯芯亮起的气流", [L("g_ui_searchlight", 0, 0.8, tone=0.3, tail=0.3), L("p_atk_firespear_h", 0, 0.6, db=-3, tone=0.25, tail=0.25)]),
}, att=200)
S("break_open", "破绽打开", "break_open", "A", {
    "A": ("护甲崩开：硬裂一声，碎片往外掉", [L("p_atk_stunpistol_n", 0, 0.45, tone=0.3, tail=0.14, hp=100, lp=7000), L("p_imp_axe_h", 0, 0.3, db=-1, tone=0.2, tail=0.1, hp=100), L("p_skill_shieldhitground", 0, 0.5, db=-5, tone=0.4, tail=0.16, hp=90)]),
    "B": ("岩壳裂开：更沉，碎石落地", [L("p_skill_MHshieldaxe_ground2", 0, 0.6, tone=0.3, tail=0.2, hp=80), L("p_imp_redflash_n", 0, 0.3, db=-3, tone=0.2, tail=0.09)]),
})

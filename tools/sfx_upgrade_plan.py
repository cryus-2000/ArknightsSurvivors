# -*- coding: utf-8 -*-
"""docs/455 试听片的取材表。COMMON（音名, 取哪一局, 实战秒数）；BOSS（材料, 局, 起点秒, 秒数, 规格）；WHOLE（局, 起点秒, 秒数, 标题, Boss 规格或 None）。
规格 moves：招名 → 材料；base：不在表里的招用哪种；amb：常驻层（招外的 boom）用哪种；gap：小落点几帧内只放一声（30 帧 / 秒）；title：片上小字"""
VINE = {"title": "纠缠藤蔓", "moves": {"藤臂横抽": "wood", "自然之怒": "earth", "热泵轮喷": "fire"}, "base": "wood", "amb": "fire"}
SHAMAN = {"title": "陷落雪祀", "moves": {}, "base": "ice", "amb": "ice"}
WILL = {"title": "萨米的意志", "moves": {}, "base": "ice", "amb": "ice", "gap": 4}
LION = {"title": "路加萨尔古斯", "moves": {}, "base": "sand", "amb": "sand"}
COMMON = [("boom", "sm", 2.2), ("roar", "sm", 2.2), ("tentacle", "sm", 2.0), ("swing_heavy", "sm", 2.0), ("skill", "sk", 2.0),
          ("op_mizuki_hit", "sm", 2.0), ("op_skadi_hit", "ds", 2.0), ("op_eyjafjalla_hit", "ds", 2.0), ("op_eyjafjalla_big", "ds", 2.0),
          ("op_kaltsit_atk", "sk", 2.0), ("op_kaltsit_s1", "sk", 2.0), ("op_kaltsit_heal", "sk", 2.0)]
BOSS = [("ice", "b_shaman", 1.8, 3.2, SHAMAN), ("wood", "b_vine", 1.8, 2.8, VINE), ("earth", "b_vine", 5.4, 2.6, VINE), ("fire", "b_vine", 16.8, 3.0, VINE),
        ("sand", "b_lion", 4.8, 2.4, LION)]
# 第二批（编号接着 18）：COMMON2（音名, 取哪一局, 实战秒数）；秒数 0 = 没有实战段，只放单发两遍。
# CUR2：现版实际是几条叠着放的（晋升 = 藏品音降调 + 升级音降调），单发照叠；候选按 CAND2 的音量音高放一条
COMMON2 = [("levelup", "ds", 2.2), ("promote", "ds", 0), ("relic", "sm", 2.2), ("dodge", "ds", 2.0), ("oil", "ds", 2.0), ("beacon_lit", "n_lamp", 2.2), ("break_open", "n_break", 0)]
CUR2 = {"promote": [("relic", 0.0, 0.8), ("levelup", -4.0, 0.7)], "break_open": [("break_open", 0.0, 1.0)]}
CAND2 = {"promote": (-2.0, 1.0), "break_open": (0.0, 1.0)}
SOLO = {"levelup": (-2.0, 1.0), "relic": (-4.0, 1.0)}   # 单发按这个音量、音高放（这两个音各处音高不同，取中位数会落在没人用的音高上）
# 13–17 装进去之后的实录（起点秒, 秒数, 片上小字），直接放录到的 trace，不替换任何音
NOW = [("n_vine", 1.5, 12.0, "纠缠藤蔓 · 藤臂横抽（木） 自然之怒（土）"), ("n_vine", 16.5, 5.5, "纠缠藤蔓 · 热泵轮喷（火）"), ("n_shaman", 1.5, 8.0, "陷落雪祀（冰）"),
       ("n_will", 1.5, 8.0, "萨米的意志（冰）"), ("n_lead", 1.5, 8.0, "木裂（木）"), ("n_twin", 1.0, 9.0, "路加（沙） 哈兰（火）")]
WHOLE = [("ds", 5.0, 8.0, "水月主题实战", None), ("sm", 16.0, 8.0, "萨米主题实战", None), ("b_vine", 1.0, 8.0, "纠缠藤蔓", VINE), ("b_will", 1.5, 8.0, "萨米的意志", WILL)]

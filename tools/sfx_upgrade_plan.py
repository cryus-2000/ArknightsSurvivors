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
WHOLE = [("ds", 5.0, 8.0, "水月主题实战", None), ("sm", 16.0, 8.0, "萨米主题实战", None), ("b_vine", 1.0, 8.0, "纠缠藤蔓", VINE), ("b_will", 1.5, 8.0, "萨米的意志", WILL)]

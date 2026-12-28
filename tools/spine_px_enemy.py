# -*- coding: utf-8 -*-
"""萨米敌人 / Boss 像素帧条（11-20：PRTS Spine 渲染 → 像素化 → 直接进包，11-19 用户把干员的 B 方案扩到敌人和 Boss；docs/399）。

借 tools/spine_px.py 的整条流程（逐附件渲染 → 调色板 → 清理 → 描边），本脚本只管敌人这边的约定：
  1. 按下面 ENEMIES 表写 tools/spine_run_trial/cfg/sami_<id>{.src,,_px}.json（无腿：地线 = 待机首帧最低点，同令的召唤物）
  2. 调 spine_px.py 出大画布帧条（build/spine_px/sami_<id>/strips/）
  3. 按全部动作的并集包围盒裁成紧框（宽高偶数），写运行时帧条到 game/art/enemies/sami/：
     e_sami_<id>@2x.png（待机）、e_sami_<id>_<动作>@2x.png；Boss 另出 1 倍 e_sami_<id>[_<动作>].png（同 install_enemy_redraw.BOSS_1X：boss_intro 读 1 倍）
     wound = 1 帧（原作没有受击轨，取 Die 开头 0.1 秒的后仰姿势），同水月敌人
  4. 规格写 tools/spine_run_trial/cfg/sami_enemies_sprites.json：每个运行时键的 enemy_pixels 条目（anchor / frames / frame_size）
     + enemy_redraw 条目（frames / event_frames / sample_times / loop / duration），主题开关合入后并进 game/themes/sami/data/；现在游戏不读

    python tools/spine_px_enemy.py                 # 全部
    python tools/spine_px_enemy.py husk will       # 只做这几只
    python tools/spine_px_enemy.py husk --no-render  # 只重新裁框 / 写规格（大画布帧条已出）
"""
import argparse, json, os, subprocess, sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import godot_runner as _GR
COMMON = _GR.common_root()
CFG = os.path.join(ROOT, "tools", "spine_run_trial", "cfg")
RAW = os.path.join(COMMON, "build", "prts_ref", "_raw")
DST = os.path.join(ROOT, "game", "art", "enemies", "sami")
SPEC_OUT = os.path.join(CFG, "sami_enemies_sprites.json")
CMP1X = os.path.join(COMMON, "build", "spine_px", "_sami_cmp", "1x")


def A(anim, n, dur, loop=True, at=None, x=None):
    """动作：Spine 轨名、帧数、轨长；loop 均分不含终点，非循环含终点；at = 单帧取样时刻；
    x = 并进 run_trial 动作配置的额外键（如 WALK：上半身按 anim 取样、腿按步态表摆）"""
    if at is not None:
        return {"anim": anim, "n": 1, "times": [at], "loop": False, "dur": 0.12}
    return {"anim": anim, "n": n, "dur": dur, "loop": loop, **({"x": x} if x else {})}


# 利刃 / 游荡者走路（12-02 用户「漂浮感」：原作 Move 是压低身子滑行，腿几乎不动）：上半身、披风、刀照原作 Move 逐帧取样，
# 腿按 run_trial 步态表（8 相、左右脚相差半周、支撑相鞋底贴地）摆出交替迈步，身体随步伐起伏（move_attack 模式）。
# 骨架有完整腿链 Thigh / Calf / Foot（脚踝 IK 骨不用：run_trial 直接改世界变换）
BLADE_WALK = {"mode": "move_attack", "legs": {"L": ["Thigh_L", "Calf_L", "Foot_L"], "R": ["Thigh_R", "Calf_R", "Foot_R"]},
              "body": {"hip": "Hip", "chest": "Chest", "head": "Head"}, "leadLeg": "L",
              "arms": {"L": ["Arm_L", "Forearm_L", "Hand_L"], "R": ["Arm_R", "Forearm_R", "Hand_R"]},   # move_attack 不摆手臂，只给 run_trial 写编辑台数据包用
              "params": {"maLean": 3, "hipKeep": 0.6, "bob": 1.3, "stride": 1.15, "lift": 0.75, "facing": 1}}


# 木裂（12-24 用户「boss美术也都优化一下」，docs/448 §13.8）：原作的眼睛、黄挑染、头盔黄纹、毛领符文、锤头符文、棕色鹿角在 1 倍里都并没了，脸只剩一块白。
# 小件先在贴图上加粗，眼睛和毛领符文按骨骼位置贴小图；颜色全取自原作贴图。外圈改压本色（原来往墨绿压，白毛领一圈都发黑）
_YL = ("hue", .13, .23, .4, .4)
_EYE = {"L": ["KK", "IK"], "R": ["KK", "IK"], "rune": ["W.W", ".W.", "W.W", ".W."]}
_EYE_AT = {"L": [0, 0], "R": [0, 0], "rune": [2, 2]}
LEAD_LOOK = {
    "keep": ["#b1b129", "#3e6870", "#446666", "#5d7f6e", "#d8d0bf", "#ffffff", "#5e4b48", "#bdb4a0"],
    "detail": [{"r": "F_Cape", "pick": ("lum", .93, 1.0), "grow": 1, "c": "#bdb4a0"},   # 白符文先抹成毛色，再贴一个看得清的（rune）
               {"r": "F_Coat_A", "pick": _YL, "grow": 2, "c": "#b1b129"}, {"r": "F_L_Forearm", "pick": _YL, "grow": 2, "c": "#b1b129"}, {"r": "F_R_Bangs", "pick": _YL, "grow": 2, "c": "#b1b129"},
               {"r": "F_Weapon", "pick": ("lum", .17, .3), "box": (56, 180, 86, 210), "grow": 0, "c": "#5d7f7e"},
               {"r": "F_L_Horn", "pick": ("lum", .12, 1.0), "grow": 1, "c": "#5e4b48"}, {"r": "F_R_Horn", "pick": ("lum", .12, 1.0), "grow": 1, "c": "#5e4b48"}],
    "fix": {"eyes": {"bones": {"L": "F_L_Eyeball", "R": "F_R_Eyeball"}, "points": {"rune": ["F_L_Armor1", 55, -12]}, "colors": {"K": "#141c20", "I": "#6f9c94", "W": "#ffffff"},
                     "pattern": _EYE, "anchor": _EYE_AT, "x1": {"pattern": _EYE, "anchor": _EYE_AT}}}}

# 藤蔓两只（12-24，docs/448 §14）：原作挂在身上的东西——额头那颗宝石、三只金铃、一排金流苏、彩色布条——在 1 倍里都并进了一团灰褐。
# 布条和枝梢按色相加粗提亮，铃铛 / 流苏 / 宝石按骨骼位置贴小图；颜色全取自原作贴图（古老多一种蓝布条）
def vine_look(c, dk, gem, gem_dk, blue=None):
    lo, hi = (.36, .47) if blue is None else (.86, .96)
    dt = [{"r": r, "pick": ("hue", lo, hi, .35, .12), "grow": 2, "c": c} for r in ("Tape_A", "Tape_B", "Tape_C", "Tape_D", "Tape_E", "Tape_F", "Tentacles_B", "Tentacles_F", "Foot_L", "Foot_R")]
    if blue:
        dt += [{"r": r, "pick": ("hue", .6, .7, .5, .3), "grow": 2, "c": blue} for r in ("Tape_A", "Tape_B", "Tape_C", "Tape_D", "Tape_E", "Tape_F")]
    dt += [{"r": r, "pick": ("lum", .72, 1.0, .25), "grow": 2, "c": "#e6e6ee"} for r in ("Tape_A", "Tape_B", "Tape_C", "Tape_D", "Tape_E", "Tape_F")]
    dt += [{"r": "Ornaments_" + r, "pick": ("lum", .0, 1.0), "grow": 0, "c": "#4a3f3e"} for r in ("L_A", "L_B", "L_C", "R_A", "R_B", "R_C")]   # 流苏原图先抹成皮色，再贴看得清的小扇子
    bell = [".GG.", "GLYG", "GYKG", ".GK."]
    fan = [".Y.", "GLG", "K.K"]
    pt = {"pattern": {"gem": ["dgd", "ghg", "dgd"], "b1": bell, "b2": bell, "b3": bell, "f1": fan, "f2": fan, "f3": fan, "f4": fan, "f5": fan, "f6": fan},
          "anchor": {"gem": [1, 0], "b1": [1, 0], "b2": [1, 0], "b3": [1, 0], "f1": [1, 0], "f2": [1, 0], "f3": [1, 0], "f4": [1, 0], "f5": [1, 0], "f6": [1, 0]}}
    return {"colors": 96, "outline": None, "own_outline": 0.42, "lift": 0.8, "keep": [c, dk, gem, gem_dk, "#f3dcae", "#e9c793", "#b98c5a", "#e6e6ee"] + ([blue] if blue else []), "detail": dt,
            "fix": {"eyes": {"bones": {"gem": "Ornaments_F", "b1": "Bell_A", "b2": "Bell_B", "b3": "Bell_C", "f1": "Ornaments_L_A", "f2": "Ornaments_L_B", "f3": "Ornaments_R_A", "f4": "Ornaments_R_B", "f5": "Ornaments_L_C", "f6": "Ornaments_R_C"},
                             "colors": {"g": gem, "h": "#eafff6" if blue is None else "#ffe6f4", "d": gem_dk, "G": "#b98c5a", "L": "#f8e8c4", "Y": "#e9c793", "K": "#3a2a20"},
                             **pt, "x1": pt}}}


VINE_ACTS = {"idle": A("Idle", 8, 2.6667), "move": A("Move", 8, 2.6667), "attack": A("Attack", 10, 1.8333, False), "death": A("Die", 10, 2.0, False), "wound": A("Die", 1, 0, at=0.1)}

# 雪祀两只（12-24，docs/448 §15）：杖头垂下来的那根绳是它唯一的武器——绳上一颗菱形珠、一截骨管、末端一只根爪，1 倍里断成几截看不清。
# 绳和爪加粗连住，珠子 / 骨管 / 腰间三枚扇坠 / 帽扣按骨骼位置贴小图，角上的骨环提亮；颜色全取自原作贴图
_BEAD = [".Y.", "YLY", ".Y."]
_TUBE = ["YL", "YL", "KY"]
_FANS = ["GYG", "YKY"]
SHAMAN_LOOK = {
    "colors": 96, "outline": None, "own_outline": 0.42, "lift": 0.88, "keep": ["#f8e8c4", "#e9c793", "#b98c5a", "#ffffff", "#0c0a0c"],
    "detail": [{"r": "C_Weapon_Rope", "pick": ("lum", .0, .2), "grow": 2, "c": "#0c0a0c"}, {"r": "C_Horn", "pick": ("lum", .62, 1.0), "grow": 1, "c": "#e9c793"}],
    "fix": {"eyes": {"bones": {"f1": "C_Ornament", "f2": "C_Ornament2", "f3": "C_Ornament3", "b1": "C_Weapon_Rope3", "b2": "C_Weapon_Rope5"},
                     "colors": {"Y": "#e9c793", "L": "#f8e8c4", "G": "#b98c5a", "K": "#3a2a20"},
                     "pattern": {"f1": _FANS, "f2": _FANS, "f3": _FANS, "b1": _BEAD, "b2": _TUBE},
                     "anchor": {"f1": [1, 0], "f2": [1, 0], "f3": [1, 0], "b1": [1, 1], "b2": [0, 1]},
                     "x1": {"pattern": {"f1": _FANS, "f2": _FANS, "f3": _FANS, "b1": _BEAD, "b2": _TUBE},
                            "anchor": {"f1": [1, 0], "f2": [1, 0], "f3": [1, 0], "b1": [1, 1], "b2": [0, 1]}}}}}

# 利刃、游荡者（12-25，docs/448 §16）：护目镜是三片亮镜（一青一品红），右肘上折着一把细长的刀，肩章一块橙红。1 倍里镜片剩一两个像素、刀断成虚线、整个人黑成一团。
# 镜片、刀、臂甲上那盏红灯、大衣翻边在贴图上加粗；颜色全取自原作贴图
def blade_look(eye, eye2, hue, lamp):
    return {"colors": 96, "outline": None, "own_outline": 0.42, "lift": 0.78, "keep": [eye, eye2, lamp, "#dfe3ea", "#8f97a6", "#a01c1e", "#d98a1e"],
            "detail": [{"r": "Head", "pick": ("hue", hue[0], hue[1], .2, .75), "grow": 2, "c": eye},
                       {"r": "Arm_R_Acc", "pick": ("lum", .45, 1.0), "grow": 4, "c": "#dfe3ea"},
                       {"r": "Forearm_R", "pick": ("hue", hue[2], 1.0, .7, .55), "grow": 2, "c": lamp}, {"r": "Forearm_R", "pick": ("hue", .0, .03, .7, .55), "grow": 2, "c": lamp},
                       {"r": "Coat", "pick": ("lum", .72, 1.0), "grow": 2, "c": "#cfc9bc"}, {"r": "Arm_L_Cloak", "pick": ("lum", .6, 1.0, .3), "grow": 1, "c": "#cfd4cf"},
                       {"r": "Arm_L_Cloak", "pick": ("hue", .0, .03, .6, .35), "grow": 1, "c": "#a01c1e"}]}


# 最后的骑士（12-25，docs/448 §17）：银甲、蓝紫的鬃毛和鱼尾，颜色全取自原作贴图
# 伊莎玛拉（12-25，docs/448 §18）：白鳞、金棘、嘴里的青光；人形的白发红眼、金冠、青绿披带。颜色全取自原作贴图
SKAD_LOOK = {"colors": 112, "outline": None, "own_outline": 0.42, "lift": 0.86, "keep": ["#1ff0ff", "#0fb4cc", "#ffe98a", "#d9a93c", "#fbf8ee", "#b8141e", "#12b6ae"]}
IZU_LOOK = {"colors": 112, "outline": None, "own_outline": 0.42, "lift": 0.86, "keep": ["#7fd0c0", "#c08ed4", "#e08fe0", "#5a78d8", "#8ab8ec", "#f4f6fb", "#b4bdd2", "#cfe0dc", "#d8c890"],
            "detail": [{"r": "C_Head_03", "sat": 1.75, "val": 1.08}]}
KID_LOOK = {"colors": 64, "outline": None, "own_outline": 0.42, "lift": 0.82, "keep": ["#7fd0c0", "#c08ed4", "#e08fe0", "#8ab8ec", "#f4f6fb", "#b4bdd2", "#cfe0dc"]}
UDG_LOOK = {"colors": 88, "outline": None, "own_outline": 0.42, "lift": 0.8, "keep": ["#f2efe6", "#cfccc6", "#e8d2b8", "#9c3f7c", "#6f2c5c", "#8f9196", "#5c5e66", "#d9dce2", "#eef2f8", "#ffd27a", "#f08a2c", "#c8a24a"],
            "detail": [{"r": "Weapon", "pick": ("lum", .55, 1.0), "grow": 2, "c": "#eef2f8"}, {"r": "Gun", "pick": ("lum", .58, 1.0), "grow": 1, "c": "#d9dce2"},
                       {"r": "Hat_A", "pick": ("lum", .55, 1.0), "grow": 1, "c": "#eef2f8"}]}
# 接潮三只（12-25，docs/448 §24）：主教 = 墨绿长袍、骨白珊瑚杖头、一串串金珠；蔑死体 = 黑身亮黄边、紫白头胸、爪内侧红；斥亡体 = 黑蓝身蓝边、白角冠、爪内侧红
SYEVIL_LOOK = {"colors": 88, "outline": None, "own_outline": 0.42, "lift": 0.8, "keep": ["#fff6e4", "#f0dcb4", "#c89a5e", "#8a6238", "#2f8f78", "#1f6c5a", "#164a42", "#6f6a62", "#a49c8e", "#8fd0c4"]}
SYMON_LOOK = {"colors": 72, "outline": None, "own_outline": 0.42, "lift": 0.8, "keep": ["#ffee3a", "#e0c400", "#9a8400", "#a05cb4", "#6c3f86", "#efeaf6", "#bdb6d2", "#e0402e", "#8e2230", "#3a3440"]}
SYMONB_LOOK = {"colors": 72, "outline": None, "own_outline": 0.42, "lift": 0.78, "keep": ["#8fbcff", "#5f8fe8", "#3c62b8", "#6a55b8", "#483c8c", "#f4f6fd", "#b8c2dc", "#d23c4a", "#8a2438", "#2c3246"]}
# 塑路者（12-25，docs/448 §23）：整只是黑蓝的，靠头顶白骨刺、一嘴蓝牙、胸口和须鞭梢上的蓝光认；暗部提亮，不然夜里只剩一团黑
SYBOY_LOOK = {"colors": 80, "outline": None, "own_outline": 0.42, "lift": 0.7, "keep": ["#f1e2d8", "#cdb8b0", "#6f9cff", "#4a74e6", "#2f4fae", "#39435e", "#232b40", "#4a3f5a"]}
# 分形：原作是它的纯黑影子，只有骨刺和蓝边还亮着；个头小，暗部再提一点才看得清手脚
SYFRAC_LOOK = {"colors": 40, "outline": None, "own_outline": 0.42, "lift": 0.78, "keep": ["#f1e2d8", "#cdb8b0", "#6f9cff", "#4a74e6", "#2f4fae", "#39435e", "#232b40"]}
DONQ_LOOK = {"colors": 96, "outline": None, "own_outline": 0.42, "lift": 0.74, "keep": ["#eef3ff", "#b9c4dc", "#5a62d8", "#39429e"],
             "detail": [{"r": "F_Weapon", "lines": [[(3, 3), (102, 36)]], "w": 11, "c": "#d3dbee", "over": True}, {"r": "F_Weapon", "lines": [[(3, 3), (102, 36)]], "w": 7, "c": "#eef3ff", "over": True},   # 枪尖：贴图里这块转了半圈，尖在左上角
                        {"r": "F_Weapon", "pick": ("lum", .6, 1.0), "box": (60, 10, 230, 86), "grow": 2, "c": "#eef3ff"}, {"r": "F_Weapon", "pick": ("lum", .4, .6), "box": (60, 10, 230, 86), "grow": 1, "c": "#b9c4dc"}]}
DONQ_S_LOOK = dict(DONQ_LOOK, detail=[dict(q, w=round(q["w"] * 1.7)) if "w" in q else q for q in DONQ_LOOK["detail"]])   # 小一号的两位：枪杆按原宽缩下来只剩描边，贴图上先加粗


# 本作 id → 原作素材键（tools/prts_spine.py ENEMY 表）、尺度（Spine → @2x 像素，按 docs/399 §2 体型档定）、画布、动作
# keep：设定色（瞳色等）补进调色板，量化时不被并掉（docs/87 §4.3；利刃青眼 / 游荡者品红眼取自原作 Head 贴图）
# 帧数照水月同档：普通 4 / 4 / 6 / 6 / 1，精英 6 / 6 / 8 / 8 / 1，Boss 6 / 6 / 8 / 8 + 招式 8
# 五种杂兵（husk / drone / snsbr ×1.5，caster / snmage ×1.25）12-23 起 scale、canvas 也按 12-01 的放大倍数重渲、走路 4 → 8 张（docs/451 §5.6），
# enemy_pixels.json 的 scale 回到 1.0：屏幕上一样大，1 美术像素 = 1 格同地面和干员
# 中期 Boss（萨米 waves_full.json mid_pool：利刃 / 游荡者 / 雪祀 / 空洞雪祀 / 藤蔓 / 古老藤蔓）11-25 起 scale、canvas 已乘 1.35（docs/399 §11 方案 A）：
# 体型靠多画像素变大，运行时 render/mid_boss_scale_<id> = 1.0 不再放大像素格
ENEMIES = {
    "husk": {"src": "sami_shell", "name": "染污躯壳", "tier": "normal", "scale": 0.2115, "canvas": 288,
             "acts": {"idle": A("Idle", 4, 1.0), "move": A("Move", 8, 1.0), "rush": A("Run", 4, 0.6667),   # Move 轨 2 秒里是同一个 1 秒循环放两遍，只取一遍
                      "attack": A("Attack", 6, 1.1667, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "drone": {"src": "sami_drone", "name": "坍缩构造体", "tier": "normal", "scale": 0.2955, "canvas": 288, "post": "post_drone", "hover": 40,   # 飞行单位离地 40（用户 11-30，docs/spec/art.md §1）；倒下那条不抬
              "acts": {"idle": A("Idle", 1, 0, at=0.0), "move": A("Move", 1, 0, at=0.0), "attack": A("Attack", 1, 0, at=0.0),
                       "death": A("Die", 6, 0.5, False), "wound": A("Die", 1, 0, at=0.05)}},
    "caster": {"src": "sami_caster", "name": "歪曲施法者", "tier": "normal", "scale": 0.18875, "canvas": 240,
               "acts": {"idle": A("Idle", 4, 2.0), "move": A("Move", 8, 2.0), "rush": A("Run", 4, 0.6667),
                        "attack": A("Attack", 6, 1.6667, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "icebug": {"src": "snslime_a", "name": "冰爆源石虫·α", "tier": "normal", "scale": 0.166, "canvas": 192,
               "acts": {"idle": A("Idle", 4, 1.0), "move": A("Move", 4, 1.0), "attack": A("Attack", 6, 2.5, False),
                        "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    # 纠缠藤蔓招来的高能源石虫（docs/448 §14）：黑壳橙裂纹，死前肚子鼓起来。没有自己的敌人条目，vine._bugs 给染污躯壳换上这身
    "bslime": {"src": "bslime", "name": "高能源石虫", "tier": "normal", "scale": 0.166, "canvas": 192, "keep": ["#ffb01e", "#ff7a10", "#ffe27a"],
               "acts": {"idle": A("Idle", 4, 1.0), "move": A("Move", 6, 1.0), "attack": A("Attack", 6, 2.5, False),
                        "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "breaker": {"src": "snow_icebreaker", "name": "雪怪小队破冰者", "tier": "high", "scale": 0.183, "canvas": 256,
                "acts": {"idle": A("Idle", 4, 2.0), "move": A("Move", 4, 1.2), "attack": A("Attack", 8, 3.0, False),
                         "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "warrior": {"src": "sami_warrior", "name": "木裂战士", "tier": "elite", "scale": 0.161, "canvas": 256,
                "acts": {"idle": A("Idle", 6, 1.6667), "move": A("Move", 6, 0.8), "attack": A("Attack_A", 8, 1.0, False),
                         "attack_b": A("Attack_B", 8, 1.0, False), "death": A("Die", 8, 0.6667, False), "wound": A("Die", 1, 0, at=0.08)}},
    "vinebox": {"src": "sami_vinebox", "name": "巨壳藤蔓", "tier": "rare", "scale": 0.193, "canvas": 192,
                "acts": {"disguised": A("Idle", 4, 2.0), "reveal": A("Start", 6, 1.1, False), "idle": A("Move", 1, 0, at=0.0),
                         "move": A("Move", 6, 1.3333), "attack": A("Attack", 6, 1.0, False), "death": A("Die", 6, 1.0, False),
                         "wound": A("Die", 1, 0, at=0.1)}},
    "blade": {"src": "sami_blade", "name": "“邪魔的利刃”", "tier": "boss", "scale": 0.2252, "canvas": 352, **blade_look("#a9eddc", "#62b7a6", (.36, .56, .97), "#ff3a2e"),
              "eyes_from": ["wanderer", {"#ff2a6e": "#a9eddc", "#f02a75": "#62b7a6"}],
              "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move", 8, 1.3333, x=BLADE_WALK), "attack": A("Attack", 8, 2.1667, False),
                       "combat": A("Combat", 8, 1.8333, False), "death": A("Die", 8, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "wanderer": {"src": "sami_blade2", "name": "“邪魔的利刃”，游荡者", "tier": "boss", "scale": 0.2252, "canvas": 352, **blade_look("#ff2a6e", "#f02a75", (.86, 1.0, .88), "#f02a75"),
                 "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move", 8, 1.3333, x=BLADE_WALK), "attack": A("Attack", 8, 2.1667, False),
                          "combat": A("Combat", 8, 1.8333, False), "death": A("Die", 8, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "will": {"src": "sami_will", "name": "“萨米的意志”", "tier": "boss", "scale": 0.135, "canvas": 448, "colors": 96,
             "acts": {"idle": A("Idle", 6, 4.0), "attack": A("Attack", 8, 3.0, False),
                      "surge_begin": A("Skill_01_Begin", 8, 3.0, False), "surge_loop": A("Skill_01_Loop", 6, 2.0),
                      "surge_end": A("Skill_01_End", 4, 0.6667, False), "sigh": A("Skill_02", 8, 2.6667, False),
                      "death": A("Die", 8, 1.1, False), "wound": A("Die", 1, 0, at=0.1)}},
    # ---- 全量（11-20 用户定处理方式 A；帧条只出到 F 盘 --dst，不进 game/、不接入）。尺度 = 目标高 / Spine 待机高（docs/399 §6）
    "shadow": {"src": "sami_shadow", "name": "可汗片影", "tier": "normal", "scale": 0.116, "canvas": 192,
        "acts": {"idle": A("Idle", 4, 2.0), "move": A("Move", 4, 1.1), "attack": A("Attack", 6, 2.0, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "hound": {"src": "sami_hound", "name": "王者友伴", "tier": "high", "scale": 0.165, "canvas": 256,
        "acts": {"idle": A("Idle", 4, 1.3333), "move": A("Move", 4, 0.5), "attack": A("Attack", 6, 1.0, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "car": {"src": "sami_car", "name": "勘察用自走车", "tier": "normal", "scale": 0.131, "canvas": 192,
        "acts": {"idle": A("Idle", 4, 3.2), "move": A("Move", 4, 3.2), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "uterer": {"src": "ursus_uterer", "name": "乌萨斯裂兽", "tier": "normal", "scale": 0.159, "canvas": 192,
        "acts": {"idle": A("Idle", 4, 2.6667), "move": A("Move_Loop", 4, 0.6), "attack": A("Attack", 6, 1.0, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "uterer2": {"src": "ursus_uterer2", "name": "乌萨斯裂兽族母", "tier": "normal", "scale": 0.159, "canvas": 192,
        "acts": {"idle": A("Idle", 4, 2.6667), "move": A("Move_Loop", 4, 0.6), "attack": A("Attack", 6, 1.0, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "frostd": {"src": "frost_drone", "name": "寒霜", "tier": "elite", "scale": 0.159, "canvas": 256,
        "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move_Loop", 6, 2.0), "death": A("Die", 8, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "snsbr": {"src": "snow_sbr", "name": "雪怪小队", "tier": "normal", "scale": 0.2055, "canvas": 288,
        "acts": {"idle": A("Idle", 4, 1.0), "move": A("Run_Loop", 8, 0.8), "attack": A("Attack", 6, 1.0, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "icechisel": {"src": "snow_icechisel", "name": "雪怪小队凿冰人", "tier": "elite", "scale": 0.183, "canvas": 256,
        "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move", 6, 1.2), "attack": A("Attack", 8, 3.0, False), "death": A("Die", 8, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "mhshep": {"src": "mh_shep", "name": "角兽", "tier": "normal", "scale": 0.185, "canvas": 192,
        "acts": {"idle": A("Idle", 4, 9.3333), "move": A("Move", 4, 1.2667), "attack": A("Attack", 6, 0.8, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "snmage": {"src": "snow_mage", "name": "雪怪术师组长", "tier": "normal", "scale": 0.18875, "canvas": 240,
        "acts": {"idle": A("Idle", 4, 1.0), "move": A("Move", 8, 1.3333), "attack": A("Attack", 6, 1.1667, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "rockback": {"src": "mh_rockback", "name": "坚岩冠兽", "tier": "high", "scale": 0.177, "canvas": 256,
        "acts": {"idle": A("Idle", 4, 1.6667), "move": A("Move", 4, 1.6667), "attack": A("Attack", 6, 1.3333, False), "death": A("Die", 6, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "uamord": {"src": "ursus_amord", "name": "乌萨斯高级着铠术师", "tier": "elite", "scale": 0.202, "canvas": 256,
        "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move_Loop", 6, 1.0), "attack": A("Attack", 8, 1.2, False), "death": A("Die", 8, 0.8333, False), "wound": A("Die", 1, 0, at=0.1)}},
    "shaman": {"src": "sami_shaman", "name": "陷落雪祀", "tier": "boss", "scale": 0.2195, "canvas": 352, **SHAMAN_LOOK,
        "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move", 6, 0.8), "attack": A("Attack", 8, 1.5, False), "skill": A("Skill", 8, 1.6667, False), "death": A("Die", 8, 1.8, False), "wound": A("Die", 1, 0, at=0.1)}},
    "shaman2": {"src": "sami_shaman2", "name": "空洞雪祀", "tier": "boss", "scale": 0.2195, "canvas": 352, **SHAMAN_LOOK,
        "acts": {"idle": A("Idle", 6, 2.0), "move": A("Move", 6, 0.8), "attack": A("Attack", 8, 1.5, False), "skill": A("Skill", 8, 1.6667, False), "death": A("Die", 8, 1.8, False), "wound": A("Die", 1, 0, at=0.1)}},
    "vine": {"src": "sami_vine", "name": "纠缠藤蔓", "tier": "boss", "scale": 0.2255, "canvas": 448, **vine_look("#1f8a55", "#0f5a38", "#35f0a4", "#0c7a50"),
        "acts": VINE_ACTS},
    "vine2": {"src": "sami_vine2", "name": "古老藤蔓", "tier": "boss", "scale": 0.2255, "canvas": 448, **vine_look("#a02a66", "#6b1a48", "#ff3aa8", "#9a1262", "#2c34d8"),
        "acts": VINE_ACTS},
    # 水月最终 Boss「最后的骑士」（12-25，docs/448 §17）：原作一副骨骼两套动作——徒步（Idle / Move / Attack / Skill_1_*）和骑着罗辛南特（Move_2 / Die）。
    # 只从 spine_px_pose.py 出条（POSES 里连待机、走路一起列），out = 写到哪、用什么键、登记到哪个主题
    "donq": {"src": "sea_knight", "name": "最后的骑士（徒步）", "tier": "boss", "scale": 0.1982, "canvas": 512, **DONQ_LOOK, "acts": {}, "out": ["knight", "e_donq", "deep_sea"]},
    "donq_ride": {"src": "sea_knight", "name": "最后的骑士（骑马）", "tier": "boss", "scale": 0.1982, "canvas": 704, **DONQ_LOOK, "acts": {}, "out": ["knight", "e_donq_ride", "deep_sea"]},
    # 同一个人的小一号（12-28，docs/448 §17.8）：跟着走的「猎潮的骑士」（和队长差不多高）、他倒下后回来的骑马精英。单独出图，不在游戏里缩——缩了像素会一格宽一格窄
    "donqm": {"src": "sea_knight", "name": "猎潮的骑士（同伴）", "tier": "boss", "scale": 0.1586, "canvas": 512, **DONQ_S_LOOK, "acts": {}, "out": ["knight", "e_donqm", "deep_sea"]},
    "donqe": {"src": "sea_knight", "name": "最后的骑士（骑马精英）", "tier": "boss", "scale": 0.1546, "canvas": 704, **DONQ_S_LOOK, "acts": {}, "out": ["knight", "e_donqe", "deep_sea"]},
    # 水月最终 Boss「伊莎玛拉，腐化之心」（12-25，docs/448 §18）：同一副骨骼两套动作——人形（Idle / Move / Attack / Skill）和变身以后（*_02）；Start = 变身
    "skad": {"src": "sea_ishar", "name": "伊莎玛拉（人形）", "tier": "boss", "scale": 0.2059, "canvas": 448, **SKAD_LOOK, "acts": {}, "out": ["ishar", "e_skad", "deep_sea"]},
    "skad_t": {"src": "sea_ishar", "name": "伊莎玛拉（变身后）", "tier": "boss", "scale": 0.2214, "canvas": 896, **SKAD_LOOK, "acts": {}, "out": ["ishar", "e_skad_t", "deep_sea"]},
    # 伊祖米克，生态泉源（12-25，docs/448 §20）：珠光的伞盖（青绿 → 淡紫粉）、白花结、黑刺、蓝到粉的触须、银白根须
    "izu": {"src": "sea_izumik", "name": "伊祖米克，生态泉源", "tier": "boss", "scale": 0.204, "canvas": 448, **IZU_LOOK, "acts": {}, "out": ["izumik", "e_izu", "deep_sea"]},
    "izukid": {"name": "伊祖米克的子代", "src": "sea_offspring", "scale": 0.213, "canvas": 256, **KID_LOOK, "acts": {}, "out": ["offspring", "e_izukid", "deep_sea"]},
    # 圣徒卡门 / 圣徒伊比利亚（12-25，docs/448 §21）：同一个人的两档，骨骼动作一样；伊比利亚多一根羽、一件紫斗篷、腰间一盏灯
    "udg": {"src": "sea_carmen", "name": "圣徒卡门", "tier": "boss", "scale": 0.21, "canvas": 384, **UDG_LOOK, "acts": {}, "out": ["saint", "e_udga", "deep_sea"]},
    "udg2": {"src": "sea_iberia", "name": "圣徒伊比利亚", "tier": "boss", "scale": 0.21, "canvas": 384, **UDG_LOOK, "acts": {}, "out": ["saint", "e_udgb", "deep_sea"]},
    # 接潮三只（12-25，docs/448 §24）
    "syevil": {"src": "sea_bishop", "name": "接潮主教", "tier": "boss", "scale": 0.176, "canvas": 384, **SYEVIL_LOOK, "acts": {}, "out": ["bishop", "e_syevil", "deep_sea"]},
    "symon": {"src": "sea_archon", "name": "接潮蔑死体", "tier": "boss", "scale": 0.262, "canvas": 384, **SYMON_LOOK, "acts": {}, "out": ["archon", "e_symon", "deep_sea"]},
    "symonb": {"src": "sea_immortal", "name": "接潮斥亡体", "tier": "boss", "scale": 0.262, "canvas": 384, **SYMONB_LOOK, "acts": {}, "out": ["immortal", "e_symonb", "deep_sea"]},
    # 塑路者（12-25，docs/448 §23）：两足海嗣；分形 = 同一副骨骼的影子
    "syboy": {"src": "sea_path", "name": "塑路者", "tier": "boss", "scale": 0.2767, "canvas": 512, **SYBOY_LOOK, "acts": {}, "out": ["path", "e_syboy", "deep_sea"]},
    "syfrac": {"src": "sea_fractal", "name": "塑路者分形", "scale": 0.096, "canvas": 256, **SYFRAC_LOOK, "acts": {}, "out": ["fractal", "e_syfrac", "deep_sea"]},
    "lead": {"src": "sami_lead", "name": "「木裂」埃克提尔尼尔", "tier": "boss", "scale": 0.218, "canvas": 384, "colors": 96, "outline": None, "own_outline": 0.42, **LEAD_LOOK,
        "acts": {"idle": A("Idle", 10, 3.3333), "move": A("Move_A", 10, 1.3333), "attack": A("Attack", 14, 2.5, False), "death": A("Die", 12, 1.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    "cresson": {"src": "sami_cresson", "name": "无垠回荡克雷松", "tier": "boss", "scale": 0.245, "canvas": 384,
        "acts": {"idle": A("Idle", 6, 4.0), "attack": A("Attack", 8, 3.1667, False), "blink_out": A("Move_Begin", 6, 0.6667, False), "blink_in": A("Move_End", 6, 0.6667, False), "death": A("Die", 10, 6.0, False), "wound": A("Die", 1, 0, at=0.1)}},
    # 12-28 用户嫌人形 Boss 太大：站着顶到脚 哈兰 70、路加 69 → 58 个美术像素（×0.84，原来 0.253 / 0.26）
    "khan": {"src": "sami_khan", "name": "哈兰杜汗，大地之鞭", "tier": "boss", "scale": 0.2125, "canvas": 448,
        "acts": {"idle": A("Idle", 6, 1.6667), "move": A("Move", 6, 1.8667), "attack": A("Attack", 8, 2.0333, False), "conquer_begin": A("Skill_Begin", 8, 1.4333, False), "conquer_loop": A("Skill_Loop", 6, 1.0), "conquer_end": A("Skill_End", 8, 2.1, False), "death": A("Die", 8, 2.5, False), "wound": A("Die", 1, 0, at=0.1)}},
    "lion": {"src": "sami_lion", "name": "路加萨尔古斯，历法之王", "tier": "boss", "scale": 0.2184, "canvas": 576,
        "acts": {"idle": A("Idle", 6, 1.5), "move": A("Move", 6, 1.5), "attack": A("Attack", 8, 1.6667, False), "combat": A("Combat", 8, 1.6667, False), "blink_out": A("Skill_1_Begin", 6, 0.7667, False), "blink_in": A("Skill_1_End", 6, 1.0333, False), "edict_begin": A("Skill_2_Begin", 8, 1.3333, False), "edict_loop": A("Skill_2_Loop", 6, 1.0), "edict_end": A("Skill_2_End", 8, 2.5, False), "death": A("Die", 8, 3.0, False), "wound": A("Die", 1, 0, at=0.1)}},
}


def times(a):
    if "times" in a:
        return a["times"]
    n, d = a["n"], a["dur"]
    if n == 1:
        return [0.0]
    return [round(d * k / (n if a["loop"] else n - 1), 4) for k in range(n)] if a["loop"] else [round(min(d * k / (n - 1), d - 0.001), 4) for k in range(n)]


# 处理方式候选（11-20 用户：先给躯壳 / 意志各出几种，选定再批量）：A = 现行（ENEMIES 表），其余在 A 上覆盖
VARIANTS = {
    "A": {"_doc": "现行：64 色（意志 96）+ 外描边（#0a1418，混 55%）"},
    "B": {"outline": None, "lift": 0.8, "_doc": "无外描边 + 提亮暗部（明度 v^0.8）：更接近原作的亮度，只留原作线稿"},
    "C": {"colors": 24, "outline": {"color": "#0a1418", "mix": 1.0}, "_doc": "少色平涂：24 色（暗面并块）+ 纯色硬外描边，更像手绘像素"},
    # 11-20 用户嫌 A 太黑太淡、B / C 发灰、高光白和蓝都没了：在原图（贴图页）上先调再量化
    "D": {"tex": {"lift": 0.8, "sat": 1.25, "hi_pct": 0.03, "hi_colors": 12, "contrast": 1.18}, "outline": None, "own_outline": 0.45,
          "_doc": "原图提亮 v^0.8 + 饱和 ×1.25 → 最亮 3% 单列 12 色 → 主色按色相拉开明度 ×1.18 → 描边 = 本色压暗 45%"},
}
NATIVE2X = False   # True = 旧口径：@2x 原生直出（像素只有水月的一半大）
SUFFIX = ""   # --variant 时 = "_v<名>"，帧条与规格写到候选目录，不进 game/


def prep_tex(k, e, base):
    """候选 D：贴图页先调色，再自己做调色板。返回 (改过的 atlas 路径, 调色板 png)。产物写 build/spine_px/<k>/tex/（F 盘联接）"""
    import colorsys, shutil
    t = e["tex"]
    od = os.path.join(COMMON, "build", "spine_px", k, "tex")
    os.makedirs(od, exist_ok=True)
    atlas = base + ".atlas"
    shutil.copyfile(atlas, os.path.join(od, os.path.basename(atlas)))
    pages = [ln.strip() for ln in open(atlas, encoding="utf-8") if ln.strip().lower().endswith(".png")]
    allpx = []
    for pg in pages:
        im = Image.open(os.path.join(os.path.dirname(atlas), pg)).convert("RGBA")
        px = im.load()
        cache = {}
        for y in range(im.height):
            for x in range(im.width):
                c = px[x, y]
                if not c[3]:
                    continue
                q = cache.get(c[:3])
                if q is None:
                    h, sat, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
                    r, g, b = colorsys.hsv_to_rgb(h, min(1.0, sat * t["sat"]), v ** t["lift"])
                    q = cache[c[:3]] = (round(r * 255), round(g * 255), round(b * 255))
                px[x, y] = q + (c[3],)
                if c[3] >= 230:
                    allpx.append(q)
        im.save(os.path.join(od, pg))
    lum = lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
    allpx.sort(key=lum)
    cut = int(len(allpx) * (1 - t["hi_pct"]))
    main, hi = allpx[:cut], allpx[cut:]

    def mc(cols, n):
        im = Image.new("RGB", (len(cols), 1))
        im.putdata(cols)
        p = im.quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).getpalette()[:n * 3]
        return [tuple(p[i * 3:i * 3 + 3]) for i in range(len(p) // 3)]
    pal = mc(main, e.get("colors", 64))
    # 局部对比：主色按色相分 12 组（灰另成一组），组内明度离组均值 ×contrast——防中间调糊成一片
    groups = {}
    for c in pal:
        h, sat, v = colorsys.rgb_to_hsv(*(x / 255 for x in c))
        groups.setdefault(-1 if sat < 0.12 else int(h * 12) % 12, []).append((c, h, sat, v))
    out = []
    for g in groups.values():
        m = sum(x[3] for x in g) / len(g)
        for c, h, sat, v in g:
            r, gg, b = colorsys.hsv_to_rgb(h, sat, max(0.0, min(1.0, m + (v - m) * t["contrast"])))
            out.append((round(r * 255), round(gg * 255), round(b * 255)))
    out += mc(hi, t["hi_colors"])   # 高光单列，不参与上面的并色和拉伸
    out = list(dict.fromkeys(out))
    pp = os.path.join(od, "palette_D.png")
    o = Image.new("RGBA", (len(out), 1))
    o.putdata([c + (255,) for c in out])
    o.save(pp)
    print("%s 调色板 %d 色（高光 %d 色，阈值亮度 %.0f）" % (k, len(out), t["hi_colors"], lum(hi[0])), flush=True)
    return os.path.join(od, os.path.basename(atlas)).replace("\\", "/"), pp.replace("\\", "/")


def prep_detail(k, e, base):
    """小件加粗（12-24 用户「boss美术也都优化一下」）：黄纹、符文、宝石这些在 1 倍里不到一个像素，4×4 平均后并进旁边的大色块。
    渲染前先在贴图上把它们涂粗（只在本附件的不透明范围里涂，颜色用本附件自己的），骨骼怎么转都跟着走。
    e["detail"] = [{r: 附件名, pick: ("hue", 低, 高, 最低饱和, 最低明度) 或 ("lum", 低, 高[, 最高饱和]), grow: 往外涂几个贴图像素, c: 颜色, box: 只在这块里挑（可省）}, …]"""
    import colorsys, shutil
    from spine_px import atlas_regions, hexrgb
    od = os.path.join(COMMON, "build", "spine_px", k, "tex")
    os.makedirs(od, exist_ok=True)
    atlas = base + ".atlas"
    shutil.copyfile(atlas, os.path.join(od, os.path.basename(atlas)))
    pages, reg = {}, {n: (pg, b) for n, pg, b in atlas_regions(atlas)}
    for d in e["detail"]:
        pg, (rx, ry, w, h) = reg[d["r"]]
        im = pages.setdefault(pg, Image.open(os.path.join(os.path.dirname(atlas), pg)).convert("RGBA"))
        if "lines" in d:   # 在这块贴图上画几道折线（tools/spine_px_crack.py：裂纹跟着骨骼走）
            al = im.getchannel("A")
            dr = ImageDraw.Draw(im)
            for q in d["lines"]:
                dr.line([(rx + x, ry + y) for x, y in q], fill=hexrgb(d["c"]) + (255,), width=d.get("w", 4), joint="curve")
            if not d.get("over"):   # over = 连透明的地方也画上（枪尖比一格还细，只在原来的像素里涂还是断的）
                im.putalpha(al)   # 画出边的部分照原来的透明度
            continue
        if "sat" in d:   # 整块提饱和（伊祖米克的伞盖：原作是半透明的一层珠光，缩小以后青、粉都并成了灰）
            px = im.load()
            for y in range(ry, ry + h):
                for x in range(rx, rx + w):
                    c = px[x, y]
                    if c[3]:
                        hh, sat, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
                        px[x, y] = tuple(round(u * 255) for u in colorsys.hsv_to_rgb(hh, min(1.0, sat * d["sat"]), min(1.0, v * d.get("val", 1.0)))) + (c[3],)
            continue
        px, hit, q = im.load(), [], d["pick"]
        bx = d.get("box", (0, 0, w, h))
        for y in range(ry + bx[1], ry + min(h, bx[3])):
            for x in range(rx + bx[0], rx + min(w, bx[2])):
                c = px[x, y]
                if c[3] < 128:
                    continue
                hh, sat, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
                if (q[1] <= hh <= q[2] and sat >= q[3] and v >= q[4]) if q[0] == "hue" else (q[1] <= v <= q[2] and sat <= (q[3] if len(q) > 3 else 1.0)):
                    hit.append((x, y))
        g, col = d.get("grow", 1), hexrgb(d["c"])
        for x, y in hit:
            for dy in range(-g, g + 1):
                for dx in range(-g, g + 1):
                    if dx * dx + dy * dy <= g * g + 1 and rx <= x + dx < rx + w and ry <= y + dy < ry + h and px[x + dx, y + dy][3] >= 128:
                        px[x + dx, y + dy] = col + (px[x + dx, y + dy][3],)
        print("%s %s 加粗 %d 个贴图像素" % (k, d["r"], len(hit)), flush=True)
    for pg in {pg for pg, _ in reg.values()}:
        if pg in pages:
            pages[pg].save(os.path.join(od, pg))
        else:
            shutil.copyfile(os.path.join(os.path.dirname(atlas), pg), os.path.join(od, pg))
    return os.path.join(od, os.path.basename(atlas)).replace("\\", "/")


def lift(im, k):
    """提亮暗部（明度 v^k，k < 1）：萨米雪地的冷光会把单位再压暗一档，画得和原作一样暗，进游戏就比原作暗"""
    import colorsys
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, al = px[x, y]
            if al:
                hh, ss, vv = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                r2, g2, b2 = colorsys.hsv_to_rgb(hh, ss, vv ** k)
                px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), al)


def own_outline(im, k):
    """外圈像素 = 本色 ×(1-k)，不吸回调色板（同 spine_px.outline 的判定：与透明四邻接、一像素细件不压）"""
    W, H = im.size
    p = im.load()
    tr = lambda x, y: not (0 <= x < W and 0 <= y < H) or p[x, y][3] == 0
    ch = []
    for y in range(H):
        for x in range(W):
            c = p[x, y]
            if c[3] == 0 or not (tr(x - 1, y) or tr(x + 1, y) or tr(x, y - 1) or tr(x, y + 1)):
                continue
            if (tr(x - 1, y) and tr(x + 1, y)) or (tr(x, y - 1) and tr(x, y + 1)):
                continue
            ch.append((x, y, tuple(round(v * (1 - k)) for v in c[:3]) + (c[3],)))
    for x, y, c in ch:
        p[x, y] = c


def write_cfg(eid, e):
    k = "sami_" + eid + SUFFIX
    raw = os.path.join(RAW, e["src"])
    meta = json.load(open(os.path.join(raw, "meta.json"), encoding="utf-8"))
    base = os.path.join(raw, os.path.basename(meta["file"])).replace("\\", "/")
    atlas, pal = base + ".atlas", None
    if e.get("tex"):
        atlas, pal = prep_tex(k, e, base)
    elif e.get("detail"):
        atlas = prep_detail(k, e, base)
    json.dump({"skel": base + ".skel", "atlas": atlas}, open(os.path.join(CFG, k + ".src.json"), "w", encoding="utf-8"))
    rig = {"id": k, "src": k + ".src.json", "name": e["name"], "pack": {"scale": e["scale"], "root": [64, 120], "palette_png": ""},
           "skipAdditive": not e.get("additive"), "_doc": "萨米敌人「%s」（%s）：无腿，地线 = 待机首帧最低点（tools/spine_px_enemy.py 生成）" % (e["name"], e["src"])}
    json.dump(rig, open(os.path.join(CFG, k + ".json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    acts = {}
    for name, a in e["acts"].items():
        t = times(a)
        acts[name] = {"sample": {"anim": a["anim"], "times": t}, "durations": durs(a, t), **a.get("x", {})}
    px = {"id": k, "rig": k + ".json", "tex_prefix": "e_" + k, "scale": e["scale"], "canvas": e["canvas"], "dens": [2, 1],
          "colors": e.get("colors", 64), "palette_alpha": 230, "palette_protect": False,
          "outline": e["outline"] if "outline" in e else {"color": "#0a1418", "mix": 0.55}, "actions": acts, "keep_colors": e.get("keep", []),
          **({"palette_prebuilt": pal} if pal else {}), **({"fix": e["fix"]} if e.get("fix") else {}),
          "_doc": "tools/spine_px_enemy.py 生成，别手改；改 ENEMIES 表再跑"}
    json.dump(px, open(os.path.join(CFG, k + "_px.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


def durs(a, t):
    if a["n"] == 1:
        return [a["dur"]]
    if a["loop"]:
        step = a["dur"] / a["n"]
        return [round(step, 4)] * a["n"]
    return [round(t[i + 1] - t[i], 4) for i in range(len(t) - 1)] + [round(max(a["dur"] - t[-1], 0.06), 4)]


def events(src, anim):
    info = os.path.join(COMMON, "build", "prts_ref", src, src + "_info.json")
    if not os.path.exists(info):   # 没跑过 prts_spine 参照帧的：直接问骨骼
        import glob, tempfile
        import prts_spine as S
        sk = glob.glob(os.path.join(RAW, src, "*.skel"))[0]
        return [ev["t"] for ev in S.run_render({"skel": sk, "atlas": sk[:-5] + ".atlas", "out_dir": tempfile.gettempdir(), "size": 64, "flip": False, "frames": []})["anims"].get(anim, {}).get("events", []) if ev.get("name") == "OnAttack"]
    d = json.load(open(info, encoding="utf-8"))
    return [ev["t"] for ev in d["anims"].get(anim, {}).get("events", []) if ev.get("name") == "OnAttack"]


def borrow_eyes(e, other, im):
    """利刃与游荡者同一骨骼同一动画：游荡者的品红眼量化后留得住（利刃的青眼并进了灰白），
    按游荡者同帧眼睛像素的位置把利刃这几格换成原作青色（Head 贴图取色）"""
    src = Image.open(os.path.join(DST, other)).convert("RGBA")
    m = {tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)): tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for c, v in e["eyes_from"][1].items()}
    if src.size != im.size:
        raise SystemExit("借眼帧条尺寸不同：%s %s %s" % (other, src.size, im.size))
    n = 0
    sp, ip = src.load(), im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = sp[x, y]
            if p[3] and p[:3] in m and ip[x, y][3]:
                ip[x, y] = m[p[:3]] + (255,)
                n += 1
    return n


def post_drone(outs, w, h):
    """坍缩构造体：原作 Spine 本体只有墨色剪影 + 两端蓝灯，图鉴里的「黑核 + 白色光晕 + 横竖光芒」是游戏里另挂的特效，
    这里按图鉴头像手补进帧条（本体中心）；原作 Die 轨是整体渐隐，二值透明后整段消失，死亡帧改为：光核爆亮 → 本体按点溶解、光核收缩"""
    import math
    K, W, L, P = (11, 8, 32), (244, 240, 255), (201, 184, 242), (233, 163, 184)
    BIG = ENEMIES["drone"]["scale"] / 0.197   # 光核跟着本体放大（下面的尺寸是按 0.197 画的）

    def core(im, cx, cy, d, r=1.0):
        """d = 密度（2 = @2x，1 = @1x），r = 大小倍数（死亡时收缩）"""
        px = im.load()
        small = r <= 0.15
        r *= BIG
        R = math.ceil(8 * max(1.0, BIG)) * d // 2
        for dy in range(-R, R + 1):
            for dx in range(-R, R + 1):
                x, y = cx + dx, cy + dy
                if not (0 <= x < im.width and 0 <= y < im.height):
                    continue
                q = math.hypot(dx, dy) / (d / 2) / max(r, 0.01)   # 以 @2x 像素计
                adx, ady = abs(dx) / (d / 2) / max(r, 0.01), abs(dy) / (d / 2) / max(r, 0.01)
                c = None
                if q <= 1.2:
                    c = K
                elif q <= 2.7:
                    c = W
                elif q <= 3.7:
                    c = L
                elif dy == 0 and adx <= 8:
                    c = W if adx <= 5 else L
                elif dx == 0 and ady <= 6:
                    c = W if ady <= 4.5 else P
                if c and (not small or q <= 2.7):
                    px[x, y] = c + (255,)

    def center(f):
        px = f.load()
        pts = [(x, y) for y in range(f.height) for x in range(f.width) if px[x, y][3] and px[x, y][2] < 120]   # 墨色本体（不算两端蓝灯）
        xs, ys = sorted(p[0] for p in pts), sorted(p[1] for p in pts)
        return xs[len(xs) // 2], ys[len(ys) // 2]

    for name, (o2, o1) in outs.items():
        for strip, d in ((o2, 2), (o1, 1)):
            fw = w // (2 // d)
            n = strip.width // fw
            if name == "death":
                base = outs["idle"][0 if d == 2 else 1].crop((0, 0, fw, strip.height))
                cx, cy = center(base)
                for i in range(n):
                    f = base.copy()
                    fp = f.load()
                    keep = 1.0 - i / (n - 1)
                    for y in range(f.height):
                        for x in range(f.width):
                            if fp[x, y][3] and ((x * 73856093 ^ y * 19349663) % 1000) / 1000.0 >= keep:
                                fp[x, y] = (0, 0, 0, 0)
                    core(f, cx, cy, d, [1.35, 1.0, 0.75, 0.5, 0.3, 0.1][min(i, 5)])
                    strip.paste(f, (fw * i, 0))
            else:
                for i in range(n):
                    f = strip.crop((fw * i, 0, fw * (i + 1), strip.height))
                    cx, cy = center(f)
                    core(f, cx, cy, d)
                    strip.paste(f, (fw * i, 0))


def finish(eid, e):
    """大画布帧条 → 紧框运行时帧条 + 规格"""
    k = "sami_" + eid + SUFFIX
    sd = os.path.join(COMMON, "build", "spine_px", k, "strips")
    size = e["canvas"]
    pad = (size - 128) // 2
    ox, oy = 64 + pad, 120 + pad
    strips = {}
    for name in e["acts"]:
        im = Image.open(os.path.join(sd, "e_%s_%s@2x.png" % (k, name))).convert("RGBA")
        n = im.width // size
        strips[name] = [im.crop((size * i, 0, size * (i + 1), size)) for i in range(n)]
    bb = [f.getbbox() for fr in strips.values() for f in fr if f.getbbox()]
    x0 = min(b[0] for b in bb) - 2
    y0 = min(b[1] for b in bb) - 2
    x1 = max(b[2] for b in bb) + 2
    y1 = max(max(b[3] for b in bb), oy + 4) + 2
    x0, y0 = max(0, x0 - x0 % 2), max(0, y0 - y0 % 2)
    x1, y1 = min(size, x1 + x1 % 2), min(size, y1 + y1 % 2)
    clip = [name for name, fr in strips.items() for f in fr if f.getbbox() and (f.getbbox()[0] <= 0 or f.getbbox()[1] <= 0 or f.getbbox()[2] >= size or f.getbbox()[3] >= size)]
    w, h = x1 - x0, y1 - y0
    os.makedirs(DST, exist_ok=True)
    boss = e["tier"] == "boss"
    spec = {}
    outs = {}
    for name, fr in strips.items():
        o2 = Image.new("RGBA", (w * len(fr), h))
        for i, f in enumerate(fr):
            o2.paste(f.crop((x0, y0, x1, y1)), (w * i, 0))
        im1 = Image.open(os.path.join(sd, "e_%s_%s@1x.png" % (k, name))).convert("RGBA")
        s1 = size // 2
        o1 = Image.new("RGBA", (w // 2 * len(fr), h // 2))
        for i in range(len(fr)):
            o1.paste(im1.crop((s1 * i + x0 // 2, y0 // 2, s1 * i + x1 // 2, y1 // 2)), (w // 2 * i, 0))
        outs[name] = (o2, o1)
    if e.get("post"):
        globals()[e["post"]](outs, w, h)
    if e.get("lift"):
        for o2, o1 in outs.values():
            for im in (o2, o1):
                lift(im, e["lift"])
    if e.get("own_outline"):
        for o2, o1 in outs.values():
            for im in (o2, o1):
                own_outline(im, e["own_outline"])
    os.makedirs(CMP1X, exist_ok=True)
    for name, fr in strips.items():
        key = "e_" + k if name == "idle" else "e_%s_%s" % (k, name)
        out, o1 = outs[name]
        if e.get("eyes_from"):
            borrow_eyes(e, key.replace("e_" + k, "e_sami_" + e["eyes_from"][0]) + "@2x.png", out)
            borrow_eyes(e, key.replace("e_" + k, "e_sami_" + e["eyes_from"][0]) + ".png", o1)
        if not NATIVE2X:
            # 11-20 用户：像素颗粒要和水月敌人一样大——@2x = 1 倍帧条最近邻 ×2（1 美术像素 = 2 屏幕像素，2×2 块一致率 1.00）。
            # 1 倍本来就是原生出图（Spine 按 0.5 倍逐附件像素化 + 1 倍下 1 像素描边，见 spine_px.render dens=1），不是从 @2x 缩的
            out = o1.resize((o1.width * 2, o1.height * 2), Image.NEAREST)
        out.save(os.path.join(DST, key + "@2x.png"))
        # 1 倍只给 Boss 进包（同 install_enemy_redraw.BOSS_1X）；其余写 build/ 只供对照图
        o1.save(os.path.join(DST if boss else CMP1X, key + ".png"))
        a = e["acts"][name]
        t = times(a)
        ev = []
        for et in events(e["src"], a["anim"]):
            idx = next((i for i, tt in enumerate(t) if tt >= et - 1e-3), len(t) - 1)
            ev.append(idx)
        hov = 0 if name == "death" else e.get("hover", 0)   # 别叫 lift：和上面提亮用的 lift() 撞名
        spec[key] = {"pixels": {"anchor": [round((ox - x0) / w, 4), round((oy - y0 + hov) / h, 4)], "scale": 1.0, "preserve_palette": True,
                                "frames": len(fr), "frame_size": [w, h]},
                     "redraw": {"frames": len(fr), "event_frames": sorted(set(ev)), "release_frame": None, "sample_times": t,
                                "loop": a["loop"], "duration": a["dur"] if a["n"] > 1 else 0.12},
                     "src_anim": a["anim"]}
    body = strips["idle"][0].getbbox()
    print("%s %s 框 %dx%d 待机 %dx%d（顶到脚 %d）%s" % (eid, e["name"], w, h, body[2] - body[0], body[3] - body[1], oy - body[1],
                                                 " 贴边：" + ",".join(sorted(set(clip))) if clip else ""), flush=True)
    return spec, {"id": eid, "name": e["name"], "src": e["src"], "tier": e["tier"], "frame_size_2x": [w, h],
                  "idle_body_2x": [body[2] - body[0], body[3] - body[1]], "top_to_foot_2x": oy - body[1], "clipped": sorted(set(clip))}


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--variant", help="处理方式候选（VARIANTS 键）：帧条写到 --out，不进 game/、不改规格文件")
    ap.add_argument("--out", help="候选输出目录")
    ap.add_argument("--native2x", action="store_true", help="@2x 原生直出（11-20 前的旧口径）；缺省 = 1 倍 ×2 最近邻")
    ap.add_argument("--dst", help="运行时帧条改写到这个目录（11-20：全量先放 F 盘，不进 game/）；1 倍对照写 <dst>/1x")
    a = ap.parse_args()
    global SUFFIX, DST, CMP1X
    global NATIVE2X
    NATIVE2X = a.native2x
    if a.dst:
        DST, CMP1X = a.dst, os.path.join(a.dst, "1x")
    if a.variant:
        SUFFIX = "_v" + a.variant
        DST = CMP1X = os.path.join(a.out, a.variant)
        os.makedirs(DST, exist_ok=True)
    ids = a.ids or list(ENEMIES)
    ids.sort(key=lambda i: 1 if ENEMIES[i].get("eyes_from") else 0)   # 借眼的排在被借的后面
    old = json.load(open(SPEC_OUT, encoding="utf-8")) if os.path.exists(SPEC_OUT) else {}
    old.setdefault("_doc", "萨米敌人 / Boss 帧条规格（tools/spine_px_enemy.py 生成，docs/399）：每个运行时键 pixels = enemy_pixels.json 条目、"
                           "redraw = enemy_redraw.json 条目；主题开关合入后并进 game/themes/sami/data/。现在游戏不读这个文件。")
    old.setdefault("sprites", {})
    old.setdefault("enemies", {})
    for eid in ids:
        e = dict(ENEMIES[eid])
        if a.variant:
            e.update({kk: vv for kk, vv in VARIANTS[a.variant].items() if not kk.startswith("_")})
        if not a.no_render:
            write_cfg(eid, e)
            r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "spine_px.py"), "sami_" + eid + SUFFIX], capture_output=True, text=True, encoding="utf-8", errors="replace")
            if r.returncode != 0:
                print(eid, "失败", r.stdout[-1500:], r.stderr[-1500:])
                continue
        spec, info = finish(eid, e)
        if a.variant:
            json.dump({"spec": spec, "info": info}, open(os.path.join(DST, eid + "_spec.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
            continue
        for kk in [x for x in old["sprites"] if x == "e_sami_" + eid or x.startswith("e_sami_%s_" % eid)]:
            del old["sprites"][kk]
        old["sprites"].update(spec)
        old["enemies"][eid] = info
    json.dump(old, open(SPEC_OUT, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()

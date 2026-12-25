# -*- coding: utf-8 -*-
"""Boss 每招对应的原作动作帧条（docs/448 §9.3；用户 12-23：可汗冲锋要有对应的起手 / 指挥动作，所有 Boss 的招式都要注意这种细节）。

tools/spine_px_enemy.py 只出待机 / 移动 / 攻击 / 死亡 / 受击五条，所有招式共用一条攻击。这里把原作的其余动作（技能三段、胜利、死亡前的举刀……）
按下面 POSES 表取样，拼成「起手 → 出手 → 收势」的帧条。渲染、调色板、像素化、描边全走 spine_px_enemy / spine_px 那一套，像素尺度和现有帧条相同；
每条单独裁紧框（不动现有五条的框）。

一格 = (原作轨, 取样时刻, 播放秒数[, 往地里沉几纹素])；同一条里可以跨轨、可以倒着取（举刀 = 收刀倒放）。
  ev   = 出手帧（招式结算 / 大军起跑那一刻画的就是它）
  wait = 预警比动作长时，多出来的时间停在第 i–j 帧循环（举着刀等）
  hold = 出手后要多撑一会儿时，停在第 i–j 帧循环（刀指着前方）
名字以 _begin / _loop / _end 结尾的三条由 render/boss_pose.gd 接成一段。

    py -3.12 tools/spine_px_pose.py khan lion              # 渲染 → 装进 game/ → 登记 enemy_pixels / enemy_redraw → 生成 .import
    py -3.12 tools/spine_px_pose.py khan --dst DIR --only command   # 只出图到 DIR 看，不进 game/
原作骨骼读 build/prts_ref/（tools/prts_spine.py 的目录，不入库）。
"""
import argparse, glob, json, os, shutil, subprocess, sys, tempfile
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as gr
import spine_px_enemy as P

DATA = os.path.join(P.ROOT, "game", "themes", "sami", "data")
SE, S2B, S2E = "Skill_End", "Skill_2_Begin", "Skill_2_End"
W1B, W1L, W1E, W2 = "Skill_01_Begin", "Skill_01_Loop", "Skill_01_End", "Skill_02"
MB, ME, DB, DE = "Move_Begin", "Move_End", "Die_Begin", "Die_End"
AT = "Attack"
NO_EYES = {"lead": ["Move_B"]}   # 这几条轨里脸埋在阴影里（原作换成黑脸附件），不贴眼睛

POSES = {
    "khan": {
        # 举刀发令：收势里「刀从肩上举到头顶」倒放，举着等，再把「平 → 举」倒放 = 挥下来指着前方
        "command": {"f": [(SE, 1.95, .05), (SE, 1.85, .05), (SE, 1.75, .06), (SE, 1.45, .2), (SE, 1.1, .2), (SE, .757, .035), (SE, .737, .035),
                          (SE, .7185, .09), (SE, .7265, .2), (SE, .7235, .2), ("Attack", 1.6, .1), ("Attack", 1.78, .1)], "ev": 7, "wait": [3, 4], "hold": [8, 9]},
        "conquer_begin": {"f": [("Skill_Begin", t, d) for t, d in [(0, .2), (.2, .2), (.4, .1), (.5, .1), (.6, .2), (.8, .2), (1.0, .2), (1.2, .2333)]]},
        "conquer_loop": {"f": [("Skill_Loop", k / 6.0, 1 / 6.0) for k in range(6)]},
        "conquer_end": {"f": [(SE, 0, .3), (SE, .3, .2), (SE, .5, .13), (SE, .63, .03), (SE, .66, .03), (SE, .69, .03), (SE, .72, .03), (SE, .75, .05), (SE, .8, .4),
                              (SE, 1.2, .55), (SE, 1.75, .2), (SE, 1.95, .15)], "ev": 6, "hold": [8, 9]},
    },
    "lion": {
        # 举剑号令：胜利动作举剑，再挥到身前指出去
        "command": {"f": [("Victory", .1, .05), ("Victory", .22, .05), ("Victory", .32, .05), ("Victory", .45, .2), ("Victory", .65, .2), (S2B, .22, .035), (S2B, .185, .035),
                          (S2B, .155, .2), (S2B, .165, .2), (S2B, .1, .08), (S2B, .04, .08)], "ev": 7, "wait": [3, 4], "hold": [7, 8]},
        "blink_out": {"f": [("Skill_1_Begin", t, d) for t, d in [(0, .1), (.1, .1), (.2, .1), (.3, .16), (.46, .16), (.62, .1467)]]},   # 原作最后 0.07 秒（和落地头 0.15 秒）是半透明残影，像素里 alpha 只有 0 / 255 会糊成一团，不取
        "blink_in": {"f": [("Skill_1_End", t, d) for t, d in [(.16, .11), (.22, .1), (.32, .13), (.45, .15), (.6, .2), (.8, .2333)]], "ev": 0},
        # 举手握拳（时间的招）：敕令的收剑、举手接成一条快的。张着手等，握拳那一下出手
        "cast": {"f": [(S2B, .19, .06), (S2B, .29, .06), (S2B, .38, .07), (S2B, .52, .07), (S2E, .42, .06), (S2E, .5, .2), (S2E, .56, .2), (S2E, .6, .04),
                       (S2E, .635, .2), (S2E, .9, .4), (S2E, 1.3, .4), (S2E, 1.6, .15), (S2E, 1.9, .12), (S2E, 2.1, .1), (S2E, 2.3, .12)], "ev": 8, "wait": [5, 6], "hold": [9, 10]},
        "edict_begin": {"f": [(S2B, t, d) for t, d in [(.1, .09), (.19, .1), (.29, .09), (.38, .12), (.5, .3), (.8, .2), (1.0, .14), (1.14, .1933)]]},
        "edict_loop": {"f": [("Skill_2_Loop", k / 6.0, 1 / 6.0) for k in range(6)]},
        "edict_end": {"f": [(S2E, 0, .3), (S2E, .3, .1), (S2E, .4, .08), (S2E, .48, .08), (S2E, .56, .075), (S2E, .635, .2), (S2E, .9, .4), (S2E, 1.3, .3),
                            (S2E, 1.6, .3), (S2E, 1.9, .2), (S2E, 2.1, .2), (S2E, 2.3, .2)], "ev": 5, "hold": [6, 7]},
    },
    "will": {
        # 自然涌动：尖刺先沉下去，再顶到最高、撑住（原作那一下枝条从四面窜出来），放完落回去
        "surge": {"f": [(W1B, .12, .1), (W1B, .3, .12), (W1B, .45, .2), (W1B, .6, .2), (W1B, .75, .08), (W1B, .88, .07), (W1B, 1.0, .15), (W1L, .1, .5), (W1L, .6, .5), (W1L, 1.1, .5), (W1L, 1.6, .5),
                        (W1E, .1, .14), (W1E, .3, .16), (W1E, .5, .16)], "ev": 6, "wait": [2, 3], "hold": [7, 10]},
        # 叹息：整个身子往下压住，再一下顶起来
        "sigh": {"f": [(W2, .1, .12), (W2, .3, .14), (W2, .5, .14), (W2, .75, .35), (W2, 1.2, .35), (W2, 1.7, .1), (W2, 1.9, .07), (W2, 2.07, .15), (W2, 2.25, .3), (W2, 2.55, .3), (W1E, .1, .14), (W1E, .3, .16), (W1E, .5, .16)],
                 "ev": 7, "wait": [3, 4], "hold": [8, 9]},
    },
    "cresson": {
        # 闪现（原作 Move_Begin / Move_End）：星星熄灭、往中心拧成一小团；从一小团撑开。0.54 秒以后（和落地头 0.04 秒）原作是空的
        "close": {"f": [(MB, t, .05) for t in (.06, .16, .26, .34, .40, .45, .50, .54)]},
        "open": {"f": [(ME, t, .06) for t in (.05, .09, .13, .17, .22, .28, .36, .44, .54, .64)], "ev": 0},
        # 收拢 → 撑开：花圃蔓生、无之花、剪枝、空洞之眼、维度回荡。拧着等，撑开那一下出手
        "pulse": {"f": [(MB, .06, .08), (MB, .18, .1), (MB, .3, .12), (MB, .36, .2), (MB, .42, .2), (MB, .48, .06), (ME, .13, .06), (ME, .17, .06), (ME, .25, .2), (ME, .36, .2),
                        (ME, .52, .15), (ME, .66, .1)], "ev": 6, "wait": [3, 4], "hold": [8, 9]},
        # 第一条命倒下：沉一下、往上一挣、沉到底；重生：从底下浮回来
        "down": {"f": [(DB, t, .07) for t in (.02, .12, .22, .34, .46, .6, .72, .82, .9, .98)]},
        "rise": {"f": [(DE, t, .09) for t in (.1, .18, .26, .34, .42, .5, .6, .72, .84, .96)], "ev": 0},
    },
    # 木裂（docs/448 §13.3）：原作只有一条 Attack，里面有抡锤、砸地、立锤、横指四段，拆开各招用各的；狂奔 = Move_B（拖锤、脸埋进阴影），停驻 / 喘 = Die 的单膝跪地倒放起身
    "lead": {
        # 重锤 / 荆棘勇士 / 英雄之誓：蹲下 → 抡过头顶举着等 → 砸到身前，压着不起来
        "slam": {"f": [(AT, .2, .07), (AT, .3, .09), (AT, .5, .09), (AT, .62, .07), (AT, .75, .25), (AT, .9, .25), (AT, 1.0, .035), (AT, 1.05, .03), (AT, 1.11, .1), (AT, 1.115, .2), (AT, 1.125, .2),
                       (AT, 1.8, .12), (AT, 1.94, .14), (AT, 2.12, .14), (AT, 2.34, .14)], "ev": 8, "wait": [4, 5], "hold": [9, 10]},
        # 荆棘所指 / 战士之誓：把锤立在身边 → 横着指出去
        "point": {"f": [(AT, 1.25, .08), (AT, 1.32, .08), (AT, 1.38, .25), (AT, 1.42, .25), (AT, 1.47, .035), (AT, 1.52, .035), (AT, 1.58, .1), (AT, 1.62, .2), (AT, 1.67, .2), (AT, 1.8, .12), (AT, 1.94, .14), (AT, 2.12, .14), (AT, 2.34, .14)],
                  "ev": 6, "wait": [2, 3], "hold": [7, 8]},
        # 冬夜 / 剥离本我：提起锤 → 往地上一杵，拄着
        "plant": {"f": [(AT, .2, .08), (AT, .3, .1), (AT, 1.18, .08), (AT, 1.25, .25), (AT, 1.28, .25), (AT, 1.32, .04), (AT, 1.36, .04), (AT, 1.39, .12), (AT, 1.4, .25), (AT, 1.43, .25), (AT, 1.94, .14), (AT, 2.12, .14), (AT, 2.34, .14)],
                  "ev": 7, "wait": [3, 4], "hold": [8, 9]},
        # 扫雪：锤压到身后低处 → 贴地往上撩
        "sweep": {"f": [(AT, .2, .06), (AT, .24, .08), (AT, .28, .22), (AT, .33, .22), (AT, .42, .035), (AT, .5, .035), (AT, .56, .09), (AT, .62, .1), (AT, .7, .2), (AT, .82, .2), (AT, 1.94, .14), (AT, 2.12, .14), (AT, 2.34, .14)],
                  "ev": 6, "wait": [2, 3], "hold": [8, 9]},
        # 冲：锤压到身后、身子压低蓄着 → 拖着锤低头猛冲
        "dash": {"f": [(AT, .2, .06), (AT, .24, .08), (AT, .28, .2), (AT, .33, .2)] + [("Move_B", k * .8667 / 8, .8667 / 16) for k in range(8)], "ev": 4, "wait": [2, 3], "hold": [4, 11]},
        # 脚下一软单膝跪下，撑着，再站起来
        "kneel": {"f": [("Die", .2, .07), ("Die", .38, .07), ("Die", .56, .09), ("Die", .7, .1), ("Die", .8, .1), ("Die", .88, .55), ("Die", .9, .55), ("Die", .88, .55), ("Die", .8, .14), ("Die", .68, .14), ("Die", .5, .14), ("Die", .3, .14)], "ev": 4, "hold": [5, 7]},
    },
}

# 藤蔓两只（docs/448 §14.3）：同一副骨骼同一套动作。原作只有普攻（藤臂直着刺出去）和技能（藤臂抡过头顶砸到地上、按着不放）
SK, IDL, DIE = "Skill", "Idle", "Die"
POSES["vine"] = POSES["vine2"] = {
    # 藤臂直刺：缩着蓄 → 一下刺直 → 收回
    "thrust": {"f": [(AT, .1, .06), (AT, .2, .07), (AT, .3, .18), (AT, .4, .18), (AT, .5, .03), (AT, .53, .035), (AT, .56, .13), (AT, .575, .1), (AT, .62, .08), (AT, .7, .1), (AT, 1.0, .14), (AT, 1.4, .14)], "ev": 6, "wait": [2, 3], "hold": [6, 7]},
    # 藤臂横抽：身子鼓起来 → 抡过头顶 → 扫到地上 → 马上收
    "lash": {"f": [(SK, .1, .06), (SK, .2, .07), (SK, .3, .08), (SK, .41, .2), (SK, .47, .2), (SK, .53, .05), (SK, .56, .04), (SK, .59, .05), (SK, .62, .07), (SK, .66, .14), (SK, .72, .1), (SK, 1.55, .09), (SK, 1.63, .1), (SK, 1.75, .1)],
             "ev": 8, "wait": [3, 4], "hold": [9, 10]},
    # 致幻缠绕 / 纠缠 / 古根合围：快快一抡，藤臂按在地上不抬（根从那里钻下去），等根破土了才收
    "root": {"f": [(SK, .2, .06), (SK, .41, .06), (SK, .53, .05), (SK, .56, .04), (SK, .59, .05), (SK, .62, .05), (SK, .66, .1), (SK, .75, .22), (SK, .9, .22), (SK, 1.1, .22), (SK, 1.4, .22), (SK, 1.55, .09), (SK, 1.63, .1), (SK, 1.75, .1)],
             "ev": 6, "hold": [7, 10]},
    # 自然之怒 / 大地醒转：整个身子缩下去，压着发抖 → 鼓起来 → 砸地
    "quake": {"f": [(SK, .1, .08), (SK, .18, .1), (SK, .22, .24), (SK, .28, .24), (SK, .41, .08), (SK, .5, .08), (SK, .56, .04), (SK, .59, .05), (SK, .62, .05), (SK, .66, .14), (SK, .75, .2), (SK, .95, .2), (SK, 1.55, .09), (SK, 1.63, .1), (SK, 1.75, .1)],
              "ev": 8, "wait": [2, 3], "hold": [9, 11]},
    # 抖身子（抖落余烬 / 源石剥落 / 地上一裂它就缩）：缩、鼓来回快抖
    "shake": {"f": [(SK, .1, .06), (SK, .2, .07)] + [(SK, t, .05) for t in (.28, .47, .28, .47, .28, .47, .28)] + [(SK, .5, .1), (SK, .41, .2), (SK, .47, .2), (IDL, .1, .1)], "ev": 9, "wait": [2, 5], "hold": [10, 11]},
    # 钻下去 / 拱出来：第四项 = 整个身子往地里沉几纹素，地面以下的截掉
    "sink": {"f": [(SK, .2, .06, 2), (SK, .24, .05, 9), (SK, .28, .05, 19), (SK, .28, .05, 31), (SK, .28, .05, 44), (SK, .28, .05, 57)]},
    "rise": {"f": [(SK, .28, .04, 46), (SK, .41, .04, 26), (SK, .47, .05, 10), (SK, .5, .1, 0), (SK, .41, .08, 0), (IDL, .1, .08, 0)], "ev": 0},
}

# 雪祀两只（docs/448 §15.3）：同一副骨骼同一套动作。普攻 = 举杖过头 → 杖尾顿地 → 杖头那根绳甩到最远；技能 = 竖杖后拉 → 杖头压下指出去；Move = 双脚离地往前飘；Die 开头 = 屈膝
MV = "Move"
POSES["shaman"] = POSES["shaman2"] = {
    # 鼓点 / 部族应和：举杖过头 → 顿地（出手）→ 绳甩出去
    "drum": {"f": [(AT, .1, .05), (AT, .2, .06), (AT, .28, .2), (AT, .33, .2), (AT, .38, .03), (AT, .41, .07), (AT, .48, .05), (AT, .55, .06), (AT, .62, .1), (AT, .7, .12), (AT, .82, .1), (AT, 1.0, .1), (AT, 1.3, .1)],
             "ev": 5, "wait": [2, 3], "hold": [8, 9]},
    # 寒链：同一下，出手对的是绳甩到最远、根爪抓出去那一刻
    "whip": {"f": [(AT, .1, .05), (AT, .2, .06), (AT, .28, .15), (AT, .33, .15), (AT, .38, .03), (AT, .41, .04), (AT, .48, .04), (AT, .55, .05), (AT, .62, .15), (AT, .7, .15), (AT, .82, .1), (AT, 1.0, .1), (AT, 1.3, .1)],
             "ev": 7, "wait": [2, 3], "hold": [8, 9]},
    # 无树之部 / 枯枝结霜 / 寒灾 / 道标 / 馈赠：竖杖后拉举着 → 杖头压下指出去，绳荡开
    "cast": {"f": [(SK, .1, .06), (SK, .2, .07), (SK, .3, .08), (SK, .36, .2), (SK, .42, .2), (SK, .47, .03), (SK, .52, .04), (SK, .58, .08), (SK, .75, .2), (SK, .95, .2), (SK, 1.11, .1), (SK, 1.3, .1), (SK, 1.5, .1)],
             "ev": 6, "wait": [3, 4], "hold": [8, 9]},
    # 根爪牵行：先把根爪甩出去抓住地，拽着等 → 屈膝 → 双脚离地被拽过去 → 落地
    "pull": {"f": [(AT, .2, .05), (AT, .3, .07), (AT, .41, .04), (AT, .55, .05), (AT, .62, .15), (AT, .7, .15), (DIE, .2, .05), (DIE, .26, .06), (MV, .36, .04), (MV, .46, .12), (MV, .53, .12), (MV, .71, .08), (IDL, .1, .1)],
             "ev": 8, "wait": [4, 5], "hold": [9, 10]},
    # 换位 / 躲人：点地 → 飘出去 → 落地
    "hop": {"f": [(MV, .3, .04), (MV, .36, .04), (MV, .46, .12), (MV, .53, .12), (MV, .6, .08), (MV, .71, .09)], "ev": 1, "hold": [2, 3]},
    # 冻僵：屈膝跪下，杖撑着；化开以后站起来
    "frozen": {"f": [(DIE, .1, .05), (DIE, .2, .05), (DIE, .27, .05), (DIE, .32, .4), (DIE, .33, .4), (DIE, .27, .08), (DIE, .2, .08), (DIE, .1, .08)], "ev": 3, "hold": [3, 4]},
}

# 利刃、游荡者（12-25，docs/448 §16.3）：同一副骨骼。右臂肘上折着一把长刀（Attack：抬臂前伸，刀垂着 → 整条臂劈下去）；左手拽着大衣（Combat：把大衣拉到面前裹住 → 往身后一掀）；Die 开头 = 单膝跪下、刀尖点地
CB = "Combat"
_BLADE = {
    # 处刑 / 国度猎斩：抬臂前伸，刀垂着等 → 劈下去，刀拖在前面停住
    "cut": {"f": [(AT, .09, .05), (AT, .18, .05), (AT, .27, .05), (AT, .36, .06), (AT, .54, .2), (AT, .72, .2), (AT, .9, .06), (AT, 1.08, .04), (AT, 1.17, .035), (AT, 1.26, .1), (AT, 1.35, .12), (AT, 1.4, .12), (AT, 1.53, .09), (AT, 1.62, .08), (AT, 1.71, .08)],
            "ev": 9, "wait": [4, 5], "hold": [10, 11]},
    # 横扫 / 国度蔓延：大衣拉到面前裹住 → 整个人往后一拧，大衣掀起来
    "sweep": {"f": [(CB, .08, .05), (CB, .16, .05), (CB, .24, .05), (CB, .32, .05), (CB, .4, .05), (CB, .56, .2), (CB, .72, .2), (CB, .88, .05), (CB, .96, .04), (CB, 1.04, .05), (CB, 1.12, .14), (CB, 1.2, .14), (CB, 1.36, .08), (CB, 1.44, .08), (CB, 1.52, .08), (CB, 1.6, .08)],
              "ev": 9, "wait": [5, 6], "hold": [10, 11]},
    # 单膝压低，刀尖点地 → 贴着地蹿出去，大衣拖在身后 → 落脚
    "charge": {"f": [(DIE, .2, .05), (DIE, .25, .05), (DIE, .3, .05), (DIE, .35, .05), (DIE, .4, .16), (DIE, .45, .16), (CB, .96, .03), (CB, 1.04, .03), (CB, 1.12, .12), (CB, 1.2, .12), (CB, 1.28, .12), (CB, 1.44, .07), (CB, 1.52, .08), (CB, 1.6, .08)],
               "ev": 7, "wait": [4, 5], "hold": [8, 10]},
    # 从黑雾里立起来，刀已经劈到地上（第四项 = 身子还有几纹素在地下）
    "form": {"f": [(AT, 1.08, .04, 42), (AT, 1.08, .04, 24), (AT, 1.17, .04, 8), (AT, 1.26, .12, 0), (AT, 1.35, .14), (AT, 1.4, .14), (AT, 1.53, .09), (AT, 1.62, .08), (AT, 1.71, .08)], "ev": 3, "hold": [4, 5]},
    # 国度被冻碎：跪倒，刀撑着地；缓过来才站起
    "stagger": {"f": [(DIE, .2, .04), (DIE, .3, .04), (DIE, .4, .04), (DIE, .5, .08), (DIE, .6, .3), (DIE, .7, .3), (DIE, .5, .08), (DIE, .4, .08), (DIE, .3, .08), (DIE, .2, .08), (DIE, .05, .08)], "ev": 3, "hold": [4, 5]},
}
POSES["blade"] = dict(_BLADE, **{
    # 裂兽同行：抬臂往前一指，刀不落下
    "command": {"f": [(AT, .09, .1), (AT, .18, .1), (AT, .27, .08), (AT, .36, .06), (AT, .45, .1), (AT, .63, .2), (AT, .81, .2), (AT, .36, .07), (AT, .27, .07), (AT, .18, .07), (AT, .09, .07)], "ev": 4, "hold": [5, 6]},
    # 降下国度：左手连大衣举到面前攥着一团国度 → 往下一砸
    "blast": {"f": [(CB, .16, .05), (CB, .24, .05), (CB, .32, .06), (CB, .4, .08), (CB, .48, .2), (CB, .64, .2), (CB, .88, .04), (CB, .96, .12), (CB, 1.68, .12), (CB, 1.76, .1)], "ev": 7, "wait": [4, 5]},
})
POSES["wanderer"] = dict(_BLADE, **{
    # 坍缩恐惧：跪下，刀插进地里，把四周的国度吸过来 → 往上一挺，炸开
    "spin": {"f": [(DIE, .2, .06), (DIE, .3, .06), (DIE, .4, .06), (DIE, .5, .1), (DIE, .55, .2), (DIE, .65, .2), (DIE, .35, .05), (CB, .96, .03), (CB, 1.04, .05), (CB, 1.12, .14), (CB, 1.2, .14), (CB, 1.36, .08), (CB, 1.44, .08), (CB, 1.52, .08), (CB, 1.6, .08)],
             "ev": 8, "wait": [4, 5], "hold": [9, 10]},
})


# 最后的骑士（12-25，docs/448 §17）：徒步一套、骑马一套。原作徒步的 Attack = 枪往后收 → 整个人跟着枪扑出去；Skill_1_Begin / Loop = 佝着喘；
# Skill_1_End = 伏低、枪朝前 → 举枪指天 → 罗辛南特出现 → 上马 → 跃出去。骑马的只有跑（Move_2）和倒下（Die 前半段 = 前蹄扬起 → 踏落）
S1B, S1L, S1E, M2 = "Skill_1_Begin", "Skill_1_Loop", "Skill_1_End", "Move_2"
BARE = {"hide": True}   # 枪掷出去了，手里是空的
HIDE = {"donq": ["F_Weapon", "F_Weapon_s"]}
_PULL = [(AT, .1, .05), (AT, .2, .06), (AT, .3, .18), (AT, .34, .18), (AT, .45, .03), (AT, .5, .035)]   # 枪往后收着等 → 扑出去
_BACK = [(AT, 1.14, .08), (AT, 1.25, .08), (AT, 1.36, .08)]
POSES["donq"] = {
    "": {"f": [("Idle", k * 1.6667 / 8, 1.6667 / 8) for k in range(8)], "loop": True},
    "move": {"f": [(MV, k * 1.6667 / 8, 1.6667 / 8) for k in range(8)], "loop": True},
    # 刺 / 冲：整个人扑出去，枪伸到底停住（冲的时候一直端着，脚下是推着他走的浪）
    "thrust": {"f": _PULL + [(AT, .55, .12), (AT, .7, .15), (AT, .9, .15)] + _BACK, "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    # 掷枪：同一下扑，脱手以后手里是空的；最后一格枪才从霜里重新凝出来（knight_canon 在那一刻画霜）
    "throw": {"f": _PULL + [(AT, .55, .1, 0, BARE), (AT, .7, .13, 0, BARE), (AT, .9, .13, 0, BARE), (AT, 1.14, .1, 0, BARE), (AT, 1.25, .1, 0, BARE), (AT, 1.36, .12)], "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    # 劈浪 / 插枪：举枪指天等着 → 整个人压下去，枪砸到身前
    "chop": {"f": [(S1E, .28, .06), (S1E, .34, .06), (S1E, .5, .2), (S1E, .8, .2), (S1E, .36, .035), (S1E, .3, .035), (S1E, .2, .14), (S1E, .12, .2), (S1E, .2, .2), (S1B, .4, .1), (S1B, .2, .1)], "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    # 海天风暴 / 发令：枪举上去就一直举着
    "raise": {"f": [(S1B, .3, .07), (S1E, .2, .07), (S1E, .28, .06), (S1E, .34, .06), (S1E, .42, .12), (S1E, .6, .3), (S1E, .8, .3), (S1E, 1.0, .3), (S1E, .34, .08), (S1E, .24, .08), (S1B, .3, .1)], "ev": 4, "hold": [5, 7]},
    # 撞晕 / 喘：佝下去，肩膀一起一伏；缓过来才直起身
    "kneel": {"f": [(S1B, .15, .05), (S1B, .35, .05), (S1B, .6, .07), (S1B, .95, .1), (S1L, .5, .3), (S1L, 1.2, .3), (S1L, 2.0, .3), (S1L, 2.8, .3), (S1B, .7, .1), (S1B, .45, .1), (S1B, .2, .1)], "ev": 3, "hold": [4, 7]},
    # 脱身跳：伏低 → 收着枪蹿出去 → 落地还是伏着
    "hop": {"f": [(S1B, .3, .06), (S1B, .7, .1), (S1E, .2, .1), (AT, .34, .04), (AT, .45, .12), (AT, .4, .12), (S1E, .2, .12), (S1B, .4, .08), (S1B, .2, .08)], "ev": 3, "wait": [1, 2], "hold": [4, 5]},
    # 倒下那一下（重生前半段）：跪住 → 撑着枪站起来，举枪指天
    "call": {"f": [(S1B, .4, .06), (S1B, .95, .16), (S1L, .5, .14), (S1E, .2, .08), (S1E, .3, .05), (S1E, .36, .05), (S1E, .45, .2), (S1E, .7, .2), (S1E, 1.0, .2)], "ev": 0},
    "wound": {"f": [(S1B, .2, .12)], "plain": True},
}
_RUN = [(M2, k * 1.1333 / 8, .07) for k in range(8)]
POSES["donq_ride"] = {
    "": {"f": [(S1E, t, .16) for t in (1.98, 2.04, 2.1, 2.18, 2.1, 2.04)], "loop": True},
    "move": {"f": [(M2, k * 1.1333 / 8, 1.1333 / 8) for k in range(8)], "loop": True},
    # 冲：马身往下压住 → 蹿出去，一直跑
    "dash": {"f": [(S1E, 2.18, .06), (S1E, 2.26, .08), (S1E, 2.33, .16), (S1E, 2.38, .16), (S1E, 2.46, .035), (S1E, 2.56, .05)] + _RUN + [(S1E, 2.1, .1)], "ev": 5, "wait": [2, 3], "hold": [6, 13]},
    # 从浪里跃出来（重生后半段）、脱身跳
    "leap": {"f": [(S1E, 2.33, .1), (S1E, 2.38, .1), (S1E, 2.46, .04), (S1E, 2.56, .06), (S1E, 2.64, .12), (S1E, 2.72, .12), (S1E, 2.8, .08), (DIE, .9, .1), (S1E, 2.26, .1), (S1E, 2.18, .1)], "ev": 2, "wait": [0, 1], "hold": [4, 5]},
    # 踏：前蹄扬起来等着 → 踏落
    "stomp": {"f": [(DIE, .1, .05), (DIE, .2, .06), (DIE, .32, .07), (DIE, .46, .16), (DIE, .58, .16), (DIE, .72, .07), (DIE, .8, .035), (DIE, .87, .12), (DIE, .92, .16), (DIE, 1.0, .16), (S1E, 2.26, .1), (S1E, 2.18, .1)], "ev": 7, "wait": [3, 4], "hold": [8, 9]},
    # 马上出枪 / 掷枪：枪横举过头 → 往前压出去
    "thrust": {"f": [(S1E, 1.94, .06), (S1E, 1.86, .07), (S1E, 1.78, .16), (S1E, 1.74, .16), (S1E, 1.82, .03), (S1E, 1.9, .035), (S1E, 1.98, .12), (S1E, 2.04, .15), (S1E, 2.1, .15), (S1E, 2.18, .1)], "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    "throw": {"f": [(S1E, 1.94, .05), (S1E, 1.86, .05), (S1E, 1.78, .12), (S1E, 1.74, .12), (S1E, 1.82, .03), (S1E, 1.9, .035, 0, BARE), (S1E, 1.98, .1, 0, BARE), (S1E, 2.04, .1, 0, BARE), (S1E, 2.1, .1, 0, BARE), (S1E, 2.18, .1)], "ev": 5, "wait": [2, 3], "hold": [7, 8]},
    # 鱼尾横扫：扬蹄 → 整匹马拧过去，尾巴甩到前面，再拧回来
    "spin": {"f": [(DIE, .1, .05), (DIE, .2, .06), (DIE, .32, .07), (DIE, .46, .16), (DIE, .58, .16), (DIE, .46, .05, 0, {"flip": True}), (M2, .28, .07, 0, {"flip": True}), (M2, .43, .07, 0, {"flip": True}), (DIE, .32, .05), (M2, .28, .08), (DIE, .9, .14), (S1E, 2.26, .1), (S1E, 2.18, .1)],
             "ev": 5, "wait": [3, 4]},
    "kneel": {"f": [(DIE, .72, .05), (DIE, .8, .05), (DIE, .87, .08), (DIE, .92, .28), (DIE, .96, .28), (DIE, 1.0, .28), (DIE, .96, .28), (S1E, 2.33, .1), (S1E, 2.26, .1), (S1E, 2.18, .1)], "ev": 2, "hold": [3, 6]},
    "wound": {"f": [(DIE, .1, .12)], "plain": True},
    "death": {"f": [(DIE, t, .13) for t in (.1, .25, .42, .58, .72, .82, .9, .98, 1.06, 1.12)], "plain": True},
}


# 伊莎玛拉（12-25，docs/448 §18）。变身以后头在右边那一端，嘴里亮着青光。原作 Attack_02 = 低头蜷身 → 昂起来张口 → 合口；
# Die_02 = 低头甩尾 → 上身竖起来昂首 → 砸下去 → 趴平；Start = 人往前倾 → 巨兽从身后腾起来扑下去、砸在地上 → 起身
SK, A2, D2, ST = "Skill", "Attack_02", "Die_02", "Start"
POSES["skad"] = {
    "": {"f": [("Idle", k * 9.0 / 10, .24) for k in range(10)], "loop": True},
    "move": {"f": [(MV, k * 1.3333 / 8, 1.3333 / 8) for k in range(8)], "loop": True},
    # 治疗：杖抡到身后 → 压到前下 → 平举指出去停住
    "heal": {"f": [(AT, .15, .07), (AT, .3, .07), (AT, .45, .16), (AT, .5, .16), (AT, .59, .05), (AT, .75, .05), (AT, .89, .06), (AT, 1.17, .16), (AT, 1.5, .16), (AT, 1.9, .1), (AT, 2.2, .1), (AT, 2.4, .1)], "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    # 抗争之泪：抡杖 → 双手抱着杖低头祈祷，停住
    "pray": {"f": [(SK, .3, .08), (SK, .59, .1), (SK, .75, .08), (SK, .89, .12), (SK, 1.1, .3), (SK, 1.4, .3), (SK, 1.78, .3), (SK, 2.07, .12), (SK, 2.4, .12)], "ev": 3, "hold": [4, 6]},
    "wound": {"f": [(AT, .3, .12)], "plain": True},
}
POSES["skad_t"] = {
    "": {"f": [("Idle_02", k * .25, .22) for k in range(8)], "loop": True},
    "move": {"f": [("Move_02", k * .2, .17) for k in range(8)], "loop": True},
    # 发声：低头蜷身蓄着 → 昂起来张口，青光大亮，张着不合
    "voice": {"f": [(A2, .15, .07), (A2, .3, .08), (A2, .4, .16), (A2, .44, .16), (A2, .52, .04), (A2, .59, .05), (A2, .67, .1), (A2, .75, .14), (A2, .82, .14), (A2, 1.04, .1), (A2, 1.2, .1)], "ev": 5, "wait": [2, 3], "hold": [6, 8]},
    # 昂首：低头甩尾 → 上身整个竖起来，停在高处（甩泪、唤海嗣、起潮）
    "rear": {"f": [(A2, .2, .06), (D2, .11, .07), (D2, .18, .14), (D2, .22, .14), (D2, .33, .05), (D2, .4, .05), (D2, .44, .14), (D2, .48, .16), (D2, .42, .16), (D2, .33, .1), (A2, .15, .1)], "ev": 5, "wait": [2, 3], "hold": [6, 8]},
    # 砸：竖起来等着 → 整个身子砸到地上 → 撑起来
    "slam": {"f": [(D2, .2, .07), (D2, .33, .06), (D2, .42, .16), (D2, .47, .16), (D2, .56, .04), (D2, .67, .04), (D2, .78, .16), (D2, .74, .16), (D2, .67, .1), (A2, .3, .1), (A2, .12, .1)], "ev": 5, "wait": [2, 3], "hold": [6, 7]},
    # 潮涌：低头蜷紧 → 长身窜出去，头一直探在前面 → 落地砸一下
    "rush": {"f": [(A2, .15, .06), (A2, .3, .08), (A2, .42, .16), (A2, .44, .16), (ST, 1.42, .04), (ST, 1.5, .06), (ST, 1.56, .1), (ST, 1.6, .1), (ST, 1.85, .06), (ST, 2.0, .14), (ST, 2.33, .12), (ST, 2.7, .1)], "ev": 4, "wait": [2, 3], "hold": [6, 7]},
    # 盘身：低头 → 整条身子拧过去，再拧回来
    "coil": {"f": [(A2, .2, .06), (A2, .4, .14), (A2, .44, .14), (A2, .3, .06, 0, {"flip": True}), (D2, .33, .08, 0, {"flip": True}), (A2, .4, .08, 0, {"flip": True}), (A2, .4, .07), (D2, .33, .08), (A2, .44, .08), (A2, .3, .08), (A2, .12, .1)], "ev": 3, "wait": [1, 2], "hold": [3, 8]},
    # 趴下：倒在地上，身子一起一伏；缓过来再撑起来（破绽、眩晕、重生）
    "lie": {"f": [(D2, .33, .05), (D2, .6, .05), (D2, .78, .1), (D2, .9, .3), (D2, 1.0, .34), (D2, .94, .3), (D2, .86, .3), (D2, .74, .1), (D2, .67, .1), (A2, .3, .1), (A2, .12, .1)], "ev": 2, "hold": [3, 6]},
    # 变身：巨兽从她身后腾起来 → 扑下去砸在地上 → 起身
    "born": {"f": [(ST, 1.33, .07), (ST, 1.42, .06), (ST, 1.5, .05), (ST, 1.67, .04), (ST, 1.85, .05), (ST, 2.0, .2), (ST, 2.33, .12), (ST, 2.7, .12)], "ev": 4, "hold": [5, 5]},
    "wound": {"f": [(A2, .3, .12)], "plain": True},
    "death": {"f": [(D2, t, .12) for t in (.11, .22, .33, .44, .56, .67, .72, .78, .86, .95, 1.0)], "plain": True},
}


# 伊祖米克（12-25，docs/448 §20）。原作 Attack = 伞盖拔高 → 猛压扁、三根黑刺往外翻（.93 出手）→ 弹回；Skill_2 = 下蹲 → 拔高、触须平展 → 1.67 猛收下压；
# Skill_1 = 扎根时一鼓一收地吸；Revive = 收成一束 → 根须往两边大张撑住地；Die = 沉下去再浮起来淡掉
S1L, S2, RV = "Skill_1_Loop", "Skill_2", "Revive"
POSES["izu"] = {
    "": {"f": [("Idle", k * .4, .32) for k in range(10)], "loop": True},
    "move": {"f": [("Move", k * .4, .26) for k in range(10)], "loop": True},
    # 压：伞盖拔高等着 → 猛压扁、黑刺外翻 → 压着不起 → 弹回
    "slam": {"f": [(AT, .3, .06), (AT, .49, .08), (AT, .62, .14), (AT, .7, .14), (AT, .78, .04), (AT, .87, .04), (AT, .93, .1), (AT, .99, .14), (AT, 1.03, .14), (AT, 1.14, .08), (AT, 1.33, .1), (AT, 1.6, .1)], "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    # 分享：拔高、触须平展等着 → 猛收下压，触须收回来 → 慢慢松开
    "share": {"f": [(S2, .42, .08), (S2, .58, .08), (S2, 1.06, .09), (S2, 1.38, .16), (S2, 1.46, .16), (S2, 1.56, .05), (S2, 1.64, .04), (S2, 1.7, .12), (S2, 1.8, .16), (S2, 1.88, .16), (S2, 2.1, .1), (S2, 2.4, .12)], "ev": 7, "wait": [3, 4], "hold": [8, 9]},
    # 舒展：蹲下去等着 → 一下拔高、触须全甩开 → 张着
    "flare": {"f": [(S2, .26, .06), (S2, .42, .16), (S2, .5, .16), (S2, .9, .05), (S2, 1.22, .04), (S2, 1.42, .12), (S2, 1.52, .16), (S2, 1.46, .16), (S2, 1.22, .1), (S2, .98, .1)], "ev": 5, "wait": [1, 2], "hold": [6, 7]},
    # 扎根：收成一束等着 → 根须往两边大张、撑进地里 → 撑着
    "plant": {"f": [(RV, 1.66, .06), (RV, 1.92, .08), (RV, 2.24, .16), (RV, 2.44, .16), (RV, 2.7, .05), (RV, 2.96, .05), (RV, 3.42, .1), (RV, 3.56, .16), (RV, 3.7, .16), (RV, 4.0, .1), (RV, 4.26, .1)], "ev": 6, "wait": [2, 3], "hold": [7, 8]},
    # 吸：一鼓一收地往里吸（学习、泉源、海流）
    "drink_begin": {"f": [("Skill_1_Begin", t, .09) for t in (.05, .14, .24, .32)]},
    "drink_loop": {"f": [(S1L, k * .24, .2) for k in range(9)]},
    "drink_end": {"f": [("Skill_1_End", t, .09) for t in (.05, .14, .24, .32)]},
    # 站不住：伞盖塌着，一起一伏（破绽、眩晕）
    "droop": {"f": [(S1L, .2, .06), (S1L, .34, .08), (S1L, .42, .3), (S1L, .48, .34), (S1L, .44, .3), (S1L, .36, .3), (S1L, .24, .1), (S1L, .08, .1)], "ev": 1, "hold": [2, 5]},
    "wound": {"f": [(AT, .87, .12)], "plain": True},
    "death": {"f": [("Die", t, .12) for t in (.3, .8, 1.15, 1.26, 1.37, 1.42, 1.48, 1.54, 1.59, 1.62)], "plain": True},
}
# 她的子代：原作只有待机、移动、倒下三条。出手 = 伞盖一收一放（移动里伞盖最扁和最鼓的两下）
POSES["izukid"] = {
    "": {"f": [("Idle", k / 6.0, .2) for k in range(8)], "loop": True},
    "move": {"f": [("Move", k / 6.0, .17) for k in range(8)], "loop": True},
    "attack": {"f": [("Move", .1, .1), ("Move", .35, .1), ("Move", .55, .1), ("Move", .75, .1), ("Move", .95, .1), ("Move", 1.15, .1)], "plain": True},
    "wound": {"f": [("Move", .35, .12)], "plain": True},
    "death": {"f": [("Die", t, .1) for t in (.05, .2, .35, .5, .58, .66)], "plain": True},
}


# 圣徒两位（12-25，docs/448 §21）。同一副骨骼：Attack_1 = 抽枪、平举、.87 开火、枪口扬起；Skill = 举枪开膛、.9 抛一颗铜弹、1.4 起合膛上抬；
# Die = 踉跄 → 举剑 → 竖剑行礼。Attack_2 两人不一样：卡门向前直刺，伊比利亚抡过头顶、弯腰劈到地上
A1, A3, SKL, DIE = "Attack_1", "Attack_2", "Skill", "Die"


def _saint(ib):
    stab = [(A3, .87, .05), (A3, .95, .12), (A3, 1.05, .14), (A3, 1.15, .14), (A3, 1.3, .08), (A3, 1.42, .08)]
    return {
        "": {"f": [("Idle", k * .25, .25) for k in range(8)], "loop": True},
        "move": {"f": [("Move", k * .15, .13) for k in range(8)], "loop": True},
        # 开炮：抽枪 → 平举等着 → 枪口猛地扬起来 → 压平、收
        "fire": {"f": [(A1, .3, .05), (A1, .42, .06), (A1, .5, .05), (A1, .62, .16), (A1, .78, .16), (A1, .9, .06), (A1, .97, .1), (A1, 1.08, .14), (A1, 1.18, .14), (A1, 1.3, .08), (A1, 1.42, .08)], "ev": 5, "wait": [3, 4], "hold": [7, 8]},
        # 曲射：炮口抬过帽檐等着 → 开火一沉一扬 → 举着看它落 → 收
        "lob": {"f": [(SKL, .1, .05), (SKL, .2, .06), (SKL, .3, .16), (SKL, .37, .16), (SKL, 1.62, .06), (SKL, 1.5, .1), (SKL, .3, .16), (SKL, .37, .16), (SKL, .5, .08), (SKL, .62, .08)], "ev": 4, "wait": [2, 3], "hold": [6, 7]},
        # 圣徒之剑：举剑等着 → 刺 / 劈 → 收
        "slash": {"f": [(A3, .2, .05), (A3, .3, .05), (A3, .42, .16), (A3, .5 if ib else .55, .16), (A3, .72, .05)] + stab, "ev": 5, "wait": [2, 3], "hold": [7, 8]},
        # 踏步突刺：压低身子端平了剑冲过去 → 到跟前刺出去
        "lunge": {"f": [(DIE, .13, .05), (DIE, .26, .16), (DIE, .23, .16), (A3, .72, .04)] + stab, "ev": 4, "wait": [1, 2], "hold": [6, 7]},
        # 后坐：枪口压向脚前 → 一炮把自己推出去，人往后仰着滑 → 屈膝停住
        "recoil": {"f": [(A1, .42, .05), (A1, .5, .08), (A1, .9, .06), (A1, .97, .16), (A1, 1.05, .16), (DIE, .2, .1), (DIE, .26, .16), (DIE, .13, .1)], "ev": 2, "hold": [3, 4]},
        # 装填：举枪开膛 → 抛一颗、接一颗（一发一圈）→ 合膛
        "reload_begin": {"f": [(SKL, t, .08) for t in (.1, .2, .32, .5)]},
        "reload_loop": {"f": [(SKL, t, .1) for t in (.65, .8, .9, .98, 1.06, 1.14, 1.22, 1.32)]},
        "reload_end": {"f": [(SKL, t, .08) for t in (1.4, 1.5, 1.62, 1.72, 1.84)]},
        # 被打断：拄着东西佝下去喘
        "daze": {"f": [(DIE, .13, .06), (DIE, .2, .08)] + ([(A3, .95, .3), (A3, 1.05, .34), (A3, 1.12, .3), (A3, 1.05, .3), (A3, 1.3, .1), (A3, 1.42, .1)] if ib else [(DIE, .26, .3), (DIE, .23, .34), (DIE, .26, .3), (DIE, .2, .3), (DIE, .13, .1), (DIE, .05, .1)]), "ev": 1, "hold": [2, 5]},
        # 发令：剑举过头等着 → 往前一指，指着不放
        "command": {"f": [(DIE, .39, .06), (DIE, 1.3, .06), (DIE, 1.43, .06), (DIE, 1.56, .16), (DIE, 1.69, .16), (A3, .3, .05), (A3, .2, .05), (DIE, .26, .14), (DIE, .23, .14), (A3, .2, .08), (A3, .1, .08)], "ev": 6, "wait": [3, 4], "hold": [7, 8]},
        # 竖剑行礼（过幕）
        "salute": {"f": [(DIE, .39, .07), (DIE, .52, .08), (DIE, 1.3, .07), (DIE, 1.43, .08), (DIE, 1.69, .1), (DIE, 1.82, .3), (DIE, 1.95, .3), (DIE, 1.56, .08), (DIE, 1.43, .08), (DIE, .39, .08)], "ev": 5, "hold": [5, 6]},
        # 倒下：踉跄 → 撑住 → 竖剑行最后一礼（之后散成灰，碎粒由 death_bits 接）
        "death": {"f": [(DIE, t, d) for t, d in ((0, .08), (.13, .1), (.26, .22), (.39, .1), (.52, .12), (.9, .16), (1.3, .1), (1.43, .1), (1.56, .1), (1.69, .12), (1.82, .22), (1.95, .3))], "plain": True},
        "wound": {"f": [(DIE, .13, .12)], "plain": True},
    }


POSES["udg"] = _saint(False)
POSES["udg2"] = _saint(True)


def split(acts, dark=(), hide=()):
    """一条帧条按「连续同一轨」拆成几段分别渲染（run_trial 一段只认一条轨）"""
    out = {}
    for name, a in acts.items():
        runs = []
        for anim, t, d, *q in a["f"]:
            bare = len(q) > 1 and bool(q[1].get("hide"))
            if not runs or runs[-1][0] != anim or runs[-1][2] != bare:
                runs.append((anim, [], bare))
            runs[-1][1].append(round(float(t), 4))
        for i, (anim, ts, bare) in enumerate(runs):
            out["%s__%d" % (name or "idle", i)] = {"anim": anim, "n": len(ts), "times": ts, "loop": False, "dur": ts[-1] + 0.1, "x": {**({"eyes": False} if anim in dark else {}), **({"hide": list(hide)} if bare else {})}}
    return out


def render(eid, acts, dst):
    P.SUFFIX = "_pose"
    k = "sami_" + eid + P.SUFFIX
    e = dict(P.ENEMIES[eid], acts=split(acts, NO_EYES.get(eid, ()), HIDE.get(eid.split("_")[0], ())))
    P.durs = lambda a, t: [0.1] * len(t)   # 播放时长在本表里，渲染配置里的不用
    P.write_cfg(eid, e)
    try:
        r = subprocess.run([sys.executable, os.path.join(P.ROOT, "tools", "spine_px.py"), k], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            sys.exit(eid + " 渲染失败\n" + r.stdout[-1500:] + r.stderr[-1500:])
    finally:
        for f in glob.glob(os.path.join(P.CFG, k + "*.json")):
            os.remove(f)
    work = os.path.join(P.COMMON, "build", "spine_px", k)
    sd, s1 = os.path.join(work, "strips"), e["canvas"] // 2
    pad = (e["canvas"] - 128) // 2
    ox, oy = (64 + pad) // 2, (120 + pad) // 2   # 1 倍画布里的脚底锚点
    spec = {}
    for name, a in acts.items():
        fr = []
        for sub in [x for x in e["acts"] if x.rsplit("__", 1)[0] == (name or "idle")]:
            im = Image.open(os.path.join(sd, "e_%s_%s@1x.png" % (k, sub))).convert("RGBA")
            if e.get("lift"):
                P.lift(im, e["lift"])
            if e.get("own_outline"):
                P.own_outline(im, e["own_outline"])
            fr += [im.crop((s1 * i, 0, s1 * (i + 1), s1)) for i in range(im.width // s1)]
        assert len(fr) == len(a["f"]), (name, len(fr), len(a["f"]))
        for i, q in enumerate(a["f"]):   # 第五项 flip：左右翻（以脚底为轴），转身那几格
            if len(q) > 4 and q[4].get("flip"):
                z = Image.new("RGBA", (s1, s1))
                z.paste(fr[i].transpose(Image.FLIP_LEFT_RIGHT), (2 * ox - s1, 0))
                fr[i] = z
        for i, q in enumerate(a["f"]):   # 往地里沉：整格往下挪，脚底线以下截掉
            if len(q) > 3 and q[3]:
                z = Image.new("RGBA", (s1, s1))
                z.paste(fr[i].crop((0, 0, s1, oy + 3 - q[3])), (0, q[3]))
                fr[i] = z
        bb = [f.getbbox() for f in fr if f.getbbox()]
        x0, y0, x1, y1 = (max(0, min(b[0] for b in bb) - 1), max(0, min(b[1] for b in bb) - 1), min(s1, max(b[2] for b in bb) + 1), min(s1, max(max(b[3] for b in bb), oy + 2) + 1))
        edge = any(b[0] <= 0 or b[1] <= 0 or b[2] >= s1 or b[3] >= s1 for b in bb)
        w, h, n = x1 - x0, y1 - y0, len(fr)
        o1 = Image.new("RGBA", (w * n, h))
        for i, f in enumerate(fr):
            o1.paste(f.crop((x0, y0, x1, y1)), (w * i, 0))
        key = e.get("out", ["", "e_sami_" + eid])[1] + ("_" + name if name else "")
        if not name:   # 待机另出一张 1 倍的（boss_intro 读）
            o1.save(os.path.join(dst, key + ".png"))
        o1.resize((o1.width * 2, o1.height * 2), Image.NEAREST).save(os.path.join(dst, key + "@2x.png"))   # @2x = 1 倍 ×2 最近邻，同现有帧条
        t, ts = 0.0, []
        for _, _, d, *_ in a["f"]:
            ts.append(round(t, 4))
            t += d
        red = {"frames": n, "event_frames": [a["ev"]] if "ev" in a else [], "release_frame": None, "sample_times": ts, "loop": a.get("loop", name.endswith("_loop")), "duration": round(t, 4)}
        if not a.get("loop") and not a.get("plain"):
            red["act"] = True
        for q in ("wait", "hold"):
            if q in a:
                red[q] = a[q]
        spec[key] = ({"anchor": [round((ox - x0) / w, 4), round((oy - y0) / h, 4)], "scale": 1.0, "preserve_palette": True, "frames": n, "frame_size": [w * 2, h * 2]}, red)
        print("%s %d 帧 框 %dx%d 长 %.2f 秒 整条宽 %d%s" % (key, n, w * 2, h * 2, t, w * 2 * n, "  贴边！" if edge else ""), flush=True)
    shutil.rmtree(work, ignore_errors=True)
    return spec


def register(spec, theme="sami"):
    for fn, i in (("enemy_pixels.json", 0), ("enemy_redraw.json", 1)):
        p = os.path.join(P.ROOT, "game", "themes", theme, "data", fn)
        d = json.load(open(p, encoding="utf-8"))
        for key, v in spec.items():
            d[key] = v[i]
        open(p, "w", encoding="utf-8", newline="\n").write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")


def imports(pngs):
    """新 png 的 .import 由 Godot 在临时工程里生成（uid 不手写），fix_alpha_border 改 false 同现有敌人。
    重出的 png 清掉旧导入缓存，下次起游戏时重新导入（不清的话登记是新帧宽、贴图是旧的，画面会花）"""
    for p in pngs:
        for f in glob.glob(os.path.join(P.ROOT, "game", ".godot", "imported", glob.escape(os.path.basename(p)) + "-*")):
            os.remove(f)
    pngs = [p for p in pngs if not os.path.exists(p + ".import")]
    if not pngs:
        return
    tmp = tempfile.mkdtemp(prefix="poseimp_")
    try:
        d = os.path.join(tmp, "art", "enemies", "sami")
        os.makedirs(d)
        open(os.path.join(tmp, "project.godot"), "w", encoding="utf-8").write('config_version=5\n\n[application]\n\nconfig/name="imp"\n')
        for p in pngs:
            shutil.copy(p, d)
        subprocess.run([gr.find_godot(), "--headless", "--path", tmp, "--import", "--audio-driver", "Dummy"], capture_output=True, timeout=900)
        for p in pngs:
            f = os.path.join(d, os.path.basename(p) + ".import")
            txt = open(f, encoding="utf-8").read()
            assert "uid=" in txt, f
            open(p + ".import", "w", encoding="utf-8", newline="\n").write(txt.replace("process/fix_alpha_border=true", "process/fix_alpha_border=false"))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--only", help="只做这几条，逗号分隔")
    ap.add_argument("--dst", help="只出图到这个目录看，不进 game/、不登记")
    a = ap.parse_args()
    done = {}
    for eid in a.ids or list(POSES):
        out = P.ENEMIES[eid].get("out", ["sami", "", "sami"])
        dst = a.dst or os.path.join(os.path.dirname(P.DST), out[0])
        os.makedirs(dst, exist_ok=True)
        acts = {k: v for k, v in POSES[eid].items() if not a.only or (k or "idle") in a.only.split(",")}
        sp = render(eid, acts, dst)
        if a.dst:
            done.update(sp)
            continue
        register(sp, out[2])
        imports([os.path.join(dst, k + "@2x.png") for k in sp] + [os.path.join(dst, k + ".png") for k in sp if os.path.exists(os.path.join(dst, k + ".png"))])
    if a.dst:
        json.dump(done, open(os.path.join(a.dst, "pose_spec.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()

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


def split(acts, dark=()):
    """一条帧条按「连续同一轨」拆成几段分别渲染（run_trial 一段只认一条轨）"""
    out = {}
    for name, a in acts.items():
        runs = []
        for anim, t, d, *_ in a["f"]:
            if not runs or runs[-1][0] != anim:
                runs.append((anim, []))
            runs[-1][1].append(round(float(t), 4))
        for i, (anim, ts) in enumerate(runs):
            out["%s__%d" % (name, i)] = {"anim": anim, "n": len(ts), "times": ts, "loop": False, "dur": ts[-1] + 0.1, "x": {"eyes": False} if anim in dark else {}}
    return out


def render(eid, acts, dst):
    P.SUFFIX = "_pose"
    k = "sami_" + eid + P.SUFFIX
    e = dict(P.ENEMIES[eid], acts=split(acts, NO_EYES.get(eid, ())))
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
        for sub in [x for x in e["acts"] if x.rsplit("__", 1)[0] == name]:
            im = Image.open(os.path.join(sd, "e_%s_%s@1x.png" % (k, sub))).convert("RGBA")
            if e.get("lift"):
                P.lift(im, e["lift"])
            if e.get("own_outline"):
                P.own_outline(im, e["own_outline"])
            fr += [im.crop((s1 * i, 0, s1 * (i + 1), s1)) for i in range(im.width // s1)]
        assert len(fr) == len(a["f"]), (name, len(fr), len(a["f"]))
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
        key = "e_sami_%s_%s" % (eid, name)
        o1.resize((o1.width * 2, o1.height * 2), Image.NEAREST).save(os.path.join(dst, key + "@2x.png"))   # @2x = 1 倍 ×2 最近邻，同现有帧条
        t, ts = 0.0, []
        for _, _, d, *_ in a["f"]:
            ts.append(round(t, 4))
            t += d
        red = {"frames": n, "event_frames": [a["ev"]] if "ev" in a else [], "release_frame": None, "sample_times": ts, "loop": name.endswith("_loop"), "duration": round(t, 4), "act": True}
        for q in ("wait", "hold"):
            if q in a:
                red[q] = a[q]
        spec[key] = ({"anchor": [round((ox - x0) / w, 4), round((oy - y0) / h, 4)], "scale": 1.0, "preserve_palette": True, "frames": n, "frame_size": [w * 2, h * 2]}, red)
        print("%s %d 帧 框 %dx%d 长 %.2f 秒 整条宽 %d%s" % (key, n, w * 2, h * 2, t, w * 2 * n, "  贴边！" if edge else ""), flush=True)
    shutil.rmtree(work, ignore_errors=True)
    return spec


def register(spec):
    for fn, i in (("enemy_pixels.json", 0), ("enemy_redraw.json", 1)):
        p = os.path.join(DATA, fn)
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
    dst = a.dst or P.DST
    os.makedirs(dst, exist_ok=True)
    done = {}
    for eid in a.ids or list(POSES):
        acts = {k: v for k, v in POSES[eid].items() if not a.only or k in a.only.split(",")}
        done.update(render(eid, acts, dst))
    if a.dst:
        json.dump(done, open(os.path.join(dst, "pose_spec.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        return
    register(done)
    imports([os.path.join(dst, k + "@2x.png") for k in done])


if __name__ == "__main__":
    main()

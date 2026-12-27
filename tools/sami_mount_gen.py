# -*- coding: utf-8 -*-
"""双王「决胜」换形态的帧条：哈兰杜汗上马、路加萨尔古斯骑狮（docs/448 §10.10；用户 12-25「击败任意一个之后，另外一个变得更难，形态也改」）。

造型的依据是官方插图里两位对冲的那张：可汗骑黑鳞甲红毛的战马，路加骑披着暗红鞍、白布的狮子，高举缠着橙烟的剑。
  骑手 = 原作骨骼藏掉两条腿，近侧那条另出一层压在衣摆上面；狮子 = 原作的王者友伴放大 1.47 倍；马 = 程序骨架（tools/sami_horse.py，和冲阵的骑兵同一匹的大号）。
  骨骼渲染、调色板、像素化、描边全走 spine_px_enemy / spine_px，像素尺度和步行那套相同；每一格的坐骑和骑手按鞍点对齐。

动作名和步行那套一样（tools/spine_px_pose.py），出手帧、等待、撑住的写法也一样，render/boss_pose.gd 照常取帧；多出来的几条：
  charge_* 纵马 / 天途：刨地 → 蹬出去一路奔 → 刹住；mount 跳上鞍、人立长啸、落蹄；steed 空着鞍的坐骑奔跑（跑进场、倒下后跑掉）

    py -3.12 tools/sami_mount_gen.py khan lion                     # 渲染 → 装进 game/ → 登记 enemy_pixels / enemy_redraw → 生成 .import
    py -3.12 tools/sami_mount_gen.py khan --dst DIR --only move    # 只出图到 DIR 看，不进 game/；另存一张放大的一览 <谁>_sheet.png
骨骼渲染的单格存在 build/spine_px/_ride/ 当缓存（按姿势记），改叠法不用重渲。原作骨骼读 build/prts_ref/，不入库。
"""
import argparse, glob, hashlib, json, math, os, shutil, subprocess, sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sami_horse as H
import spine_px_enemy as P
import spine_px_pose as SP

CACHE = os.path.join(P.COMMON, "build", "spine_px", "_ride")
VER = 1
K = 0.84      # 12-28 人和坐骑一起收小：下面手调的像素（鞍、镫、缰绳、烟、落鞍的位移）都还按收小以前量的，用的时候乘它
CELL, ORG = (330, 250), (150, 214)      # 拼图用的大格和脚底原点（1 倍，出条时再裁紧）
KINDS = {
    "khan": ("khan", 1.0, 448, ["C_Hip", "C_L_Weapon"]),
    "lion": ("lion", 1.0, 576, ["C_Waist", "C_Sword", "C_Sword_TF", "C_Sword_TB"]),
    "beast": ("hound", 1.75 * K, 768, ["C_Body4", "C_Body5", "C_Armer_a", "C_Mouth"]),
}
LEGS = {"khan": ["C_%s_%s" % (s, b) for s in "RL" for b in ("Leg", "Thigh", "Foot")], "lion": ["C_%s_%s" % (s, b) for s in "RL" for b in ("Leg", "Calf", "Foot")]}
NEAR = {"khan": {"C_L_Leg_ik": [46, -92], "C_L_Foot_ik": [50, -84]}, "lion": {"C_L_Leg_IK": [92, 62], "C_L_Foot_IK": [96, 66]}}     # 近侧那条腿：脚踩在镫上
CLOAK = {"C_Cloak_F": -30, "C_Cloak_F6": -34, "C_Cloak_B": -26, "C_Cloak_B5": -32, "C_Cloak": -18, "C_Cloak2": -8}     # 披风往后拨，坐着不压在腿上


# ------------------------------------------------------------ 骨骼渲染（一次出一批姿势，按姿势缓存）
def key_of(kind, pose):
    return hashlib.sha1(json.dumps([VER, KINDS[kind], P.ENEMIES[KINDS[kind][0]]["scale"], pose], sort_keys=True).encode()).hexdigest()[:20]     # 尺度也算进去，改了大小就重渲


def job(a):
    kind, poses, no = a
    eid, mul, canvas, marks = KINDS[kind]
    P.SUFFIX = "_ride%d_%d" % (os.getpid(), no)
    k = "sami_" + eid + P.SUFFIX
    e = dict(P.ENEMIES[eid], scale=P.ENEMIES[eid]["scale"] * mul, canvas=canvas)
    e["acts"] = {"mt": {"anim": "Idle", "n": len(poses), "dur": 1.0, "times": [0.0] * len(poses), "loop": False}}
    P.write_cfg(eid, e)
    f = os.path.join(P.CFG, k + "_px.json")
    c = json.load(open(f, encoding="utf-8"))
    c["dens"] = [1]
    c["actions"]["mt"] = {"durations": [0.1] * len(poses), "poses": [dict(q, mark=marks) for q in poses], "body": {"hip": "Common", "root": "Bone"}}
    json.dump(c, open(f, "w", encoding="utf-8"), ensure_ascii=False)
    rf = os.path.join(P.CFG, k + ".json")
    r = json.load(open(rf, encoding="utf-8"))
    r["plainMouth"] = True      # 狮子的下颌也叫 Mouth，1 倍照画
    json.dump(r, open(rf, "w", encoding="utf-8"), ensure_ascii=False)
    work = os.path.join(P.COMMON, "build", "spine_px", k)
    try:
        q = subprocess.run([sys.executable, os.path.join(P.ROOT, "tools", "spine_px.py"), k], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if q.returncode != 0:
            raise RuntimeError(kind + " 渲染失败\n" + q.stdout[-1500:] + q.stderr[-1500:])
        im = Image.open(os.path.join(work, "strips", "e_%s_mt@1x.png" % k)).convert("RGBA")
        rep = json.load(open(glob.glob(os.path.join(work, "mt", "frames_1x", "report.json"))[0], encoding="utf-8"))
        s1, pad = canvas // 2, (canvas - 128) // 2
        ox, oy = (64 + pad) // 2, (120 + pad) // 2
        for i, pose in enumerate(poses):
            n = os.path.join(CACHE, key_of(kind, pose))
            im.crop((s1 * i, 0, s1 * (i + 1), s1)).save(n + ".png")
            m = rep["frames"][i]["contacts"][0]["marks"]
            json.dump({"o": [ox, oy], "m": {b: [v[0] - ox, v[1] - oy] for b, v in m.items()}}, open(n + ".json", "w"))
    finally:
        for q in glob.glob(os.path.join(P.CFG, k + "*.json")):
            os.remove(q)
        shutil.rmtree(work, ignore_errors=True)


def need(poses, ex, chunk=7):
    """poses = [(kind, pose)]：没缓存的分批渲染"""
    os.makedirs(CACHE, exist_ok=True)
    todo, seen = {}, set()
    for kind, q in poses:
        n = key_of(kind, q)
        if n not in seen and not os.path.exists(os.path.join(CACHE, n + ".json")):
            seen.add(n)
            todo.setdefault(kind, []).append(q)
    jobs, i = [], 0
    for kind, v in todo.items():
        for j in range(0, len(v), chunk):
            jobs.append((kind, v[j:j + chunk], i))
            i += 1
    list(ex.map(job, jobs))
    return sum(len(v) for v in todo.values())


_got = {}


def got(kind, pose):
    n = key_of(kind, pose)
    if n not in _got:
        j = json.load(open(os.path.join(CACHE, n + ".json")))
        _got[n] = (Image.open(os.path.join(CACHE, n + ".png")).convert("RGBA"), j["o"], j["m"])
    return _got[n]


# ------------------------------------------------------------ 姿势
def rider(who, r):
    """r = (原作哪条, 时刻, 往后仰几度[, 附加转角])"""
    rot = {"Bone": r[2]} if len(r) > 2 and r[2] else {}
    if who == "lion":
        rot = {**rot, **{k: v + (r[3] if len(r) > 3 else 0) for k, v in CLOAK.items()}}
    q = {"anim": r[0], "t": round(r[1], 4), "hide": LEGS[who]}
    if rot:
        q["rot"] = rot
    return q


def near_leg(who, lean):
    q = {"anim": "Idle", "t": 0.0, "only": LEGS[who][3:], "pos": NEAR[who]}
    if lean:
        q["rot"] = {"Bone": lean}
    return q


def beast(k):
    """狮子坐骑的姿势 → 骨骼参数。k：("idle", t) / ("walk", t) / ("run", t) / ("low", t) 伏低 / ("rear", 起多高 0–1, 爪子扒到哪一拍)；第四项 = 张嘴几度"""
    roar = k[3] if len(k) > 3 else 0
    q = {"anim": "Idle", "t": 0.0}
    if k[0] == "idle":
        q["t"] = round(k[1], 4)
    elif k[0] == "run":
        q = {"anim": "Move", "t": round((k[1] % 1.0) * 0.5, 4)}
        if k[2]:
            q["rot"] = {"Bone": k[2]}
    elif k[0] == "low":
        q = {"anim": "Die", "t": k[1]}
    elif k[0] == "walk":       # 四拍慢走：每条腿贴地往后退六成、提起来往前四成（和走路速度对得上，不打滑）
        pos, t = {}, k[1]
        for b, ph in (("C_L_Leg_IK", 0.0), ("C_L_Arm_IK", 0.25), ("C_R_Leg_IK", 0.5), ("C_R_Arm_IK", 0.75)):
            u = (t + ph) % 1.0
            if u < 0.6:
                pos[b] = [round(85 * (1 - 2 * u / 0.6), 1), 0]
            else:
                v = (u - 0.6) / 0.4
                pos[b] = [round(-85 * math.cos(math.pi * v), 1), round(46 * math.sin(math.pi * v), 1)]
        pos["C_Body"] = [0, round(7 * math.cos(4 * math.pi * (t + 0.05)) - 8, 1)]
        q["pos"] = pos
        q["rot"] = {"C_Body6": round(4 * math.sin(4 * math.pi * t), 1), "C_Tail": round(10 * math.sin(2 * math.pi * t), 1)}
    elif k[0] == "rear":
        h, w = k[1], math.sin(2 * math.pi * k[2])
        q["rot"] = {"C_Body": round(37 * h, 1), "C_L_Head": 6 * h}
        q["pos"] = {"C_Body": [round(-20 * h, 1), round(36 * h, 1)], "C_L_Arm_IK": [round(78 * h + 22 * w * h, 1), round(235 * h + 34 * w * h, 1)],
                    "C_R_Arm_IK": [round(96 * h - 18 * w * h, 1), round(178 * h - 30 * w * h, 1)], "C_R_Leg_IK": [round(-46 * h, 1), 0]}
    if roar:
        rot = q.setdefault("rot", {})
        rot["C_Mouth"] = rot.get("C_Mouth", 0) - roar
        rot["C_L_Head"] = rot.get("C_L_Head", 0) + roar * 0.35
    return q


# ------------------------------------------------------------ 拼一格
def put(cv, im, at, frm):
    """把 im 贴到大格上：im 里的 frm 点落在大格的 at 点"""
    t = Image.new("RGBA", cv.size)
    t.paste(im, (round(at[0] - frm[0]), round(at[1] - frm[1])))
    cv.alpha_composite(t)


def below(im, y):
    """只留第 y 行以下（腿从衣摆底下露出来，大腿根还盖在衣服里）"""
    a = np.array(im)
    a[:max(0, int(round(y)))] = 0
    return Image.fromarray(a, "RGBA")


def line(cv, pts, cols):
    """一像素粗的绳：pts 折线，cols = (亮, 暗)，下面压一格暗的"""
    d = ImageDraw.Draw(cv)
    p = [(round(x), round(y)) for x, y in pts]
    d.line([(x, y + 1) for x, y in p], fill=cols[1])
    d.line(p, fill=cols[0])


def sag(a, b, k, n=10):
    """a 到 b 垂下去 k 像素的弧"""
    return [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n + k * 4 * (i / n) * (1 - i / n)) for i in range(n + 1)]


def khan_cell(f):
    cv = Image.new("RGBA", CELL)
    sc = H.build(H.pose_stand(**f["m"]))
    cv.alpha_composite(Image.fromarray(H.render(sc, CELL, ORG), "RGBA"))
    seat, bit = H.to_px(sc.seat, ORG), H.to_px(sc.bit, ORG)
    if f.get("r") is None:
        line(cv, sag(bit, (seat[0] + 12 * K, seat[1] - 2 * K), 5 * K), ((190, 40, 24, 255), (84, 8, 10, 255)))
        return cv
    lean = f["r"][2] if len(f["r"]) > 2 else 0
    im, o, m = got("khan", rider("khan", f["r"]))
    hip = m["C_Hip"]
    at = (seat[0] + f.get("dx", 0) * K, seat[1] + (f.get("dy", 0) - 2) * K)
    line(cv, sag(bit, (at[0] + 13 * K, at[1] - 11 * K), 6 * K), ((196, 42, 24, 255), (84, 8, 10, 255)))
    put(cv, im, at, hip)
    lg, _, lm = got("khan", near_leg("khan", f.get("leg", 0)))
    put(cv, below(lg, lm["C_Hip"][1] + 8 * K), (at[0] + 7 * K, at[1] + 7 * K), lm["C_Hip"])
    return cv


CLOTH = np.array([[62, 66, 76], [112, 118, 130], [160, 167, 176], [198, 203, 207], [226, 226, 221]], np.uint8)
VEIL = (112, 134, 158)
SADDLE = [(58, 10, 12), (96, 20, 20), (136, 34, 28), (174, 58, 38)]
SMOKE = [(112, 54, 20), (184, 98, 38), (232, 160, 88)]


def beast_img(k):
    """狮子：把原作臀上那块黑布染成官方图里的白花布，背上加暗红鞍。返回 (图, 鞍点, 身子转了几度)"""
    q = beast(k)
    im, o, m = got("beast", q)
    bare, _, _ = got("beast", dict(q, hide=["C_Black"]))
    a, b = np.array(im).astype(int), np.array(bare).astype(int)
    msk = (np.abs(a - b).sum(-1) > 0) & (a[..., 3] > 0)
    A4, A5, S0 = m["C_Body4"], m["C_Body5"], m["C_Armer_a"]
    ang = math.atan2(A5[1] - A4[1], A5[0] - A4[0]) - 0.064      # 相对站着那格转了多少
    ux, uy = np.array([math.cos(ang), math.sin(ang)]), np.array([-math.sin(ang), math.cos(ang)])
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    u0 = (xx - S0[0]) * ux[0] + (yy - S0[1]) * ux[1]
    v0 = (xx - S0[0]) * uy[0] + (yy - S0[1]) * uy[1]
    u, v = u0 / K, v0 / K
    lum = a[..., :3].max(-1)
    dark = msk & (lum < 70)
    fold = ((u * 0.22 + v * 0.05) % 1.0)
    idx = np.where(fold < 0.22, 1, np.where(fold < 0.62, 3, 2))
    idx = np.where(v > 15, np.maximum(idx - 1, 0), idx)
    lace = dark & ((np.round(u0) + 2 * np.round(v0)).astype(int) % 7 == 0) & (np.round(v0).astype(int) % 3 == 0)      # 花纹按像素排，不跟着缩
    edge = dark & ~(np.roll(dark, 1, 0) & np.roll(dark, -1, 0) & np.roll(dark, 1, 1) & np.roll(dark, -1, 1))
    out = np.array(im)
    out[dark, :3] = CLOTH[idx[dark]]
    out[lace, :3] = VEIL
    out[edge, :3] = CLOTH[0]
    # 鞍：贴着背的一块，前后圆角，浅色滚边
    solid = a[..., 3] > 0
    su, sv = u + 7.0, v + 3.5
    lim = 10.5 - 0.035 * np.clip(sv - 8, 0, 9) ** 2
    sad = (np.abs(su) < lim) & (sv > 0) & (sv < 15.5) & solid
    rim = sad & ~((np.abs(su) < lim - 1.4) & (sv < 14.0))
    g = np.clip((3.2 - sv * 0.17 + 0.6 * np.sin(su * 0.9)).astype(int), 0, 2)
    out[sad, :3] = np.array(SADDLE, np.uint8)[g[sad]]
    out[rim, :3] = SADDLE[3]
    ed = sad & ~(np.roll(sad, 1, 0) & np.roll(sad, -1, 0) & np.roll(sad, 1, 1) & np.roll(sad, -1, 1))
    out[ed & ~rim, :3] = SADDLE[0]
    seat = (S0[0] - (6 * ux[0] + 2 * uy[0]) * K, S0[1] - (6 * ux[1] + 2 * uy[1]) * K)
    return Image.fromarray(out, "RGBA"), o, seat, math.degrees(-ang)


def smoke(cv, a, d, L, ph, front):
    """剑上绕的一缕橙褐烟（官方图）：一股粗细不匀的烟松松绕着剑往上走，到剑尖外散开，中段另分出半圈细的。
    a = 剑格，d = 剑的方向，L = 剑长（像素，已经乘过 K），ph = 0–1 走一圈接回去；front = 画剑前面那半圈还是后面那半圈"""
    px = cv.load()
    n = (-d[1], d[0])
    T = 2 * math.pi
    for u0, u1, turns, off, amp, fat in ((0.06, 1.30, 1.30, 0.0, 6.2, 2.7), (0.44, 1.12, 0.85, 0.56, 3.9, 1.3)):
        N = int(L * (u1 - u0) * 3)
        for i in range(N):
            k = i / N
            u = u0 + (u1 - u0) * k
            w = T * (turns * u - ph + off)
            if (math.cos(w) > 0) != front:
                continue
            am = K * amp * (0.42 + 0.58 * math.sin(math.pi * min(1.0, k * 1.05)) ** 0.7) * (1.0 + 0.22 * math.sin(T * (0.9 * u + ph) + off * 9))
            x = a[0] + d[0] * L * u + n[0] * am * math.sin(w)
            y = a[1] + d[1] * L * u + n[1] * am * math.sin(w) - max(0.0, u - 0.9) * 10 * K
            th = K * fat * (0.45 + 0.55 * abs(math.sin(T * (0.75 * u - ph * 1.0) + off * 5))) * min(1.0, k / 0.12) * min(1.0, (1.0 - k) / 0.22)
            hot = 0.5 + 0.5 * math.cos(w + 0.5)
            if k > 0.80 and (int(i * 0.45) + int(ph * 8)) % 3 == 0:      # 尾巴断成一截一截
                continue
            c = SMOKE[2 if hot > 0.86 and th > 1.2 else (1 if hot > 0.34 else 0)]
            r = max(0, int(round(th)) - 1)
            for ex in range(-(r // 2), r - r // 2 + 1):
                for ey in range(-(r // 2), r - r // 2 + 1):
                    q = (int(round(x)) + ex, int(round(y)) + ey)
                    if 0 <= q[0] < cv.width and 0 <= q[1] < cv.height:
                        px[q] = c + (255,)


BLADE = 58.0      # 剑格到剑尖


def lion_cell(f):
    cv = Image.new("RGBA", CELL)
    im, o, seat, turn = beast_img(f["m"])
    lift = f.get("up", 0) * K
    put(cv, im, (ORG[0], ORG[1] - lift), o)
    if f.get("r") is None:
        return cv
    at = (ORG[0] + seat[0] - o[0] + f.get("dx", 0) * K, ORG[1] - lift + seat[1] - o[1] + f.get("dy", 0) * K)
    ri, _, m = got("lion", rider("lion", f["r"]))
    hip = m["C_Waist"]
    sw = None
    if f.get("smoke") is not None:
        c = m["C_Sword"]
        md = ((m["C_Sword_TF"][0] + m["C_Sword_TB"][0]) / 2, (m["C_Sword_TF"][1] + m["C_Sword_TB"][1]) / 2)
        l = math.hypot(md[0] - c[0], md[1] - c[1]) or 1.0
        d = ((md[0] - c[0]) / l, (md[1] - c[1]) / l)
        sw = ((at[0] + c[0] - hip[0] + d[0] * 5 * K, at[1] + c[1] - hip[1] + d[1] * 5 * K), d, K * BLADE * f.get("sl", 1.0), f["smoke"])
        smoke(cv, *sw, False)
    put(cv, ri, at, hip)
    if sw:
        smoke(cv, *sw, True)
    lg, _, lm = got("lion", near_leg("lion", f.get("leg", 0)))
    put(cv, below(lg, lm["C_Waist"][1] + 5 * K), (at[0] + 3 * K, at[1] + 5 * K), lm["C_Waist"])
    return cv


# ------------------------------------------------------------ 每条动作的分镜：f = 每格 {r 骑手, m 坐骑, d 秒数, …}
SE, S2B, S2E, S1B, S1E = "Skill_End", "Skill_2_Begin", "Skill_2_End", "Skill_1_Begin", "Skill_1_End"
SB, SL, AT, VI = "Skill_Begin", "Skill_Loop", "Attack", "Victory"


def st(ph, **k):
    return dict({"ph": ph}, **k)


def gallop(t, **k):
    return st(t, **{**dict(legs=("run", t), neck=16, blow=1.0, tail=1.0, dz=0.03 * math.cos(2 * math.pi * (t - .5)) - .02, pitch=3 * math.sin(2 * math.pi * (t - .30)) - 3), **k})


def rear(p, w, **k):
    """马人立：p = 起到几成，w = 前蹄刨到哪一拍"""
    return st(w, **{**dict(legs=("rear", min(1.0, .35 + p), w), pitch=46 * p, neck=8 * p, head=6 * p, tail=.4 * p, blow=.15, dz=-.06 * p), **k})


def khan():
    A = {}
    A[""] = {"f": [{"r": ("Idle", i / 8 * 1.6667), "m": st(i / 8, neck=2.0 * math.sin(2 * math.pi * i / 8), head=3.0 * math.sin(2 * math.pi * (i / 8 + .15))), "d": 1.6667 / 8} for i in range(8)], "loop": True}
    A["move"] = {"f": [{"r": ("Idle", i / 8 * 1.6667, -5), "m": st(i / 8, legs=("trot", i / 8), neck=3, blow=.25, tail=.35, dz=.035 * abs(math.sin(2 * math.pi * i / 8)) - .01), "dy": -1 if i % 4 in (1, 2) else 0, "d": .1125}
                         for i in range(8)], "loop": True}
    # 转身横斩：两把刀甩开那一刻马往前踏一步
    A["attack"] = {"f": [{"r": (AT, t, l), "m": m, "d": d} for t, l, d, m in [
        (.10, 0, .10, st(.1, neck=-2)), (.20, 2, .12, st(.2, neck=-5, head=4)), (.33, 3, .20, st(.3, neck=-8, head=8, lift=.4)), (.40, 3, .20, st(.45, neck=-8, head=8, lift=.7)), (.52, 0, .05, st(.6, neck=-6, pitch=5, lift=.8)),
        (.62, -3, .05, st(.7, neck=0, pitch=7, lift=1.0)), (.72, -6, .05, st(.75, neck=6, pitch=2, lift=.5, dz=-.02)), (.87, -8, .10, st(.8, neck=11, pitch=-3, dz=-.03, blow=.35)), (1.0, -8, .18, st(.9, neck=10, pitch=-2, dz=-.02, blow=.2)),
        (1.1, -6, .18, st(1.0, neck=8, pitch=-1, dz=-.01)), (1.3, -3, .12, st(.1, neck=4)), (1.8, 0, .12, st(.2))]], "ev": 7, "wait": [2, 3], "hold": [8, 9]}
    # 举刀发令 / 鞭梢：马抬前蹄，刀挥下来指出去的那一刻踏实
    CM = [(1.95, .05), (1.85, .05), (1.75, .06), (1.45, .2), (1.1, .2), (.757, .035), (.737, .035), (.7185, .09), (.7265, .2), (.7235, .2)]
    CH = [st(.1), st(.15, neck=-3), st(.2, neck=-6, pitch=4, lift=.4), st(.3, neck=-8, pitch=8, head=8, lift=1.0), st(.55, neck=-8, pitch=9, head=6, lift=.7), st(.7, neck=-2, pitch=9, lift=.8), st(.75, neck=4, pitch=4, lift=.4),
          st(.8, neck=10, pitch=-3, dz=-.03, blow=.3), st(.9, neck=9, pitch=-2, dz=-.02, blow=.2), st(1.0, neck=8, pitch=-1, dz=-.01, blow=.1)]
    A["command"] = {"f": [{"r": (SE, t, 0 if i < 7 else -6), "m": CH[i], "d": d} for i, (t, d) in enumerate(CM)] + [{"r": (AT, 1.6), "m": st(.1, neck=4), "d": .1}, {"r": (AT, 1.78), "m": st(.2), "d": .1}], "ev": 7, "wait": [3, 4], "hold": [8, 9]}
    # 纵马 / 天途：收住 → 刨地 → 蹬出去一路奔 → 刹住
    A["charge_begin"] = {"f": [{"r": (SE, 1.95, 0), "m": st(.1, neck=-4), "d": .06}, {"r": (SE, 1.75, 2), "m": st(.2, neck=-9, head=10, dz=-.02), "d": .08}, {"r": (SE, 1.45, 3), "m": st(.3, neck=-12, head=14, dz=-.05, lift=.5), "d": .08}]}
    A["charge_loop"] = {"f": [{"r": (SE, t, 3), "m": st(i / 4, neck=-12 + 2 * (i % 2), head=14, dz=-.05, lift=l), "d": .1} for i, (t, l) in enumerate([(1.40, 1.0), (1.25, .55), (1.10, 0.0), (1.25, .5)])], "loop": True}
    A["charge_end"] = {"f": [{"r": (SE, .80, 2), "m": gallop(.18, pitch=9, neck=2, blow=.4), "d": .05}, {"r": (SE, .757, -3), "m": gallop(.30, pitch=6, neck=8, blow=.7), "d": .05}] +
                            [{"r": (SE, .7265 if i % 2 else .7185, -11), "m": gallop(.42 + i / 8), "dy": round(-1.2 * math.cos(2 * math.pi * (i / 8 - .08))), "d": .05} for i in range(8)] +
                            [{"r": (AT, 1.55, 4), "m": st(.1, legs=("brake", 1.0), pitch=7, dz=-.07, neck=-10, head=6, blow=-.2), "d": .13}, {"r": (AT, 1.8), "m": st(.3, legs=("brake", .3), neck=-3), "d": .11}],
                       "ev": 2, "hold": [2, 9]}
    # 征服：刨地压着 → 人立到最高 → 前蹄和刀一起砸下
    A["conquer_begin"] = {"f": [{"r": (SB, t, l), "m": m, "d": d} for t, d, l, m in [
        (0, .2, 0, st(0.0)), (.2, .2, 0, st(.12, neck=-3)), (.4, .1, 2, st(.25, neck=-6, head=5)), (.5, .1, 0, st(.35, neck=-3, lift=.5)), (.6, .2, -2, st(.45, neck=2, lift=1.0)), (.8, .2, -2, st(.6, neck=-2, head=6, lift=.4)),
        (1.0, .2, 0, st(.75, neck=-6, head=8)), (1.2, .2333, 1, st(.9, neck=-9, head=10, dz=-.02, lift=.3))]]}
    A["conquer_loop"] = {"f": [{"r": (SL, k / 6, 2), "m": st(k / 6, neck=-10 + 2 * math.sin(2 * math.pi * k / 6), head=12, dz=-.03, lift=[1.0, .7, .2, 0, .3, .8][k]), "d": 1 / 6} for k in range(6)], "loop": True}
    A["conquer_end"] = {"f": [{"r": (SE, t, l), "m": m, "d": d} for t, d, l, m in [
        (0, .14, 3, rear(.22, .0)), (.15, .10, 2, rear(.55, .1)), (.3, .10, 0, rear(.86, .2)), (.45, .14, -4, rear(1.0, .35)), (.55, .14, -4, rear(1.02, .6)), (.63, .04, -6, rear(.88, .8)), (.67, .03, -8, rear(.52, .95)),
        (.72, .06, -10, st(.1, pitch=-5, neck=14, dz=-.05, blow=.5)), (.75, .06, -8, st(.15, pitch=-3, neck=10, dz=-.04, blow=.35)), (.8, .4, -2, st(.3, neck=2, blow=.1)), (1.2, .4, 0, st(.7, neck=-3)), (1.75, .15, 0, st(.9)), (1.95, .12, 0, st(1.0))]],
        "ev": 7, "hold": [9, 10]}
    # 坐骑刹到跟前 → 蹬上去、落进鞍里 → 人立长啸 → 落蹄
    A["mount"] = {"f": [{"r": (SE, 1.95, 5), "m": st(.1, legs=("brake", 1.0), pitch=6, dz=-.06, neck=-8, head=6, blow=-.1), "dx": -9, "dy": 10, "d": .07}, {"r": (SE, 1.9, -5), "m": st(.12, legs=("brake", .4), pitch=2, dz=-.02, neck=-2), "dx": -4, "dy": -13, "d": .07}] +
        [{"r": (SE, t, l), "m": m, "d": d} for t, d, l, m in [
        (1.95, .10, -6, st(.1, dz=-.07, neck=6)), (1.75, .07, 0, rear(.35, 0.0)), (1.6, .07, 0, rear(.72, .1)), (1.45, .13, -3, rear(.98, .25)), (1.3, .13, -4, rear(1.03, .55)), (1.1, .13, -3, rear(.98, .85)),
        (1.1, .06, -4, rear(.72, 1.0)), (.95, .05, -4, rear(.35, 1.1)), (.8, .10, -3, st(.3, pitch=-4, neck=10, dz=-.05, blow=.4)), (1.1, .2, 0, st(.5, neck=-2)), (1.45, .2, 0, st(.7, neck=-4)), (1.95, .1, 0, st(.9))]], "ev": 10, "wait": [5, 7], "hold": [11, 12]}
    A["steed"] = {"f": [{"m": gallop(i / 8), "d": .05} for i in range(8)], "loop": True}
    return A


def lion():
    A = {}
    tri = [.45, .5, .55, .6, .65, .6, .55, .5]
    sway = [0, 2, 4, 5, 4, 2, 0, -1]
    A[""] = {"f": [{"r": (VI, tri[i], 0, sway[i]), "m": ("idle", i / 8 * 1.3333, 0), "smoke": i / 8, "d": 1.3333 / 8} for i in range(8)], "loop": True}
    A["move"] = {"f": [{"r": (VI, tri[i], -4, -8 + 3 * math.sin(2 * math.pi * i / 8)), "m": ("walk", i / 8, 0), "smoke": i / 8, "d": .1} for i in range(8)], "loop": True}
    # 举手握拳：剑收到背后，握拳那一下狮子仰头吼
    CS = [(S2B, .22, .06), (S2B, .30, .06), (S2B, .38, .07), (S2B, .52, .07), (S2E, .42, .06), (S2E, .5, .2), (S2E, .56, .2), (S2E, .6, .04), (S2E, .635, .2), (S2E, .9, .4), (S2E, 1.3, .4), (S2E, 1.6, .15), (S2E, 2.1, .13), (VI, .22, .09), (VI, .36, .09)]
    RM = [0, 0, 0, 4, 6, 8, 10, 22, 30, 28, 24, 8, 0, 0, 0]
    A["cast"] = {"f": [{"r": (a, t), "m": ("idle", (i * .09) % 1.3333, 0, RM[i]), "smoke": i / 8 if a == VI or i < 2 else None, "d": d} for i, (a, t, d) in enumerate(CS)], "ev": 8, "wait": [5, 6], "hold": [9, 10]}
    # 敕令：伏低压着 → 人立握拳 → 前爪砸下
    A["edict_begin"] = {"f": [{"r": (S2B, t), "m": m, "smoke": i / 8 if i < 2 else None, "d": d} for i, (t, d, m) in enumerate([
        (.22, .1, ("idle", 0.0, 0)), (.30, .1, ("idle", .1, 0)), (.38, .12, ("idle", .2, 0, 6)), (.5, .3, ("idle", .4, 0, 10)), (.8, .2, ("idle", .7, 0, 12)), (1.0, .14, ("idle", .9, 0, 12)), (1.14, .1933, ("idle", 1.1, 0, 10))])]}
    A["edict_loop"] = {"f": [{"r": ("Skill_2_Loop", k / 6), "m": ("idle", k / 6 * 1.3333, 0, 12 + 4 * math.sin(2 * math.pi * k / 6)), "d": 1 / 6} for k in range(6)], "loop": True}
    A["edict_end"] = {"f": [{"r": (S2E, t, l), "m": m, "d": d} for t, d, l, m in [
        (0, .12, 0, ("rear", .25, 0.0, 10)), (.2, .10, 4, ("rear", .6, .1, 14)), (.32, .10, 6, ("rear", .9, .2, 20)), (.42, .14, 8, ("rear", 1.0, .35, 26)), (.5, .14, 8, ("rear", 1.0, .65, 28)), (.56, .04, 4, ("rear", .75, .9, 20)), (.6, .035, 0, ("rear", .35, 1.0, 14))]] +
        [{"r": (S2E, .635, -4), "m": ("low", .46, 0), "d": .10}, {"r": (S2E, .7, -2), "m": ("idle", 0.0, 0, 26), "d": .16}, {"r": (S2E, .9), "m": ("idle", .2, 0, 30), "d": .3}, {"r": (S2E, 1.3), "m": ("idle", .4, 0, 26), "d": .3},
         {"r": (S2E, 1.6), "m": ("idle", .6, 0, 10), "d": .15}, {"r": (S2E, 2.1), "m": ("idle", .8, 0), "d": .12}, {"r": (VI, .3), "m": ("idle", 1.0, 0), "smoke": .3, "d": .1}], "ev": 7, "hold": [9, 10]}
    # 瞬身：伏低端平剑 → 扑出去；落地滑一段
    A["blink_out"] = {"f": [{"r": (S1B, t, l), "m": m, "dy": dy, "smoke": s, "sl": sl, "d": d} for t, d, l, dy, s, sl, m in [
        (0, .08, 0, 0, None, 1, ("idle", 0.0, 0)), (.1, .08, -2, 0, None, 1, ("low", .42, 0)), (.2, .1, -4, 1, .1, .8, ("low", .46, 0)), (.3, .15, -4, 1, .3, .7, ("low", .5, 0)), (.42, .15, -4, 1, .5, .7, ("low", .52, 0)), (.46, .06, -4, 0, .7, .7, ("run", .72, 14)), (.46, .06, -6, 0, .9, .7, ("run", .08, 14))]]}
    A["blink_in"] = {"f": [{"r": (S1E, t, l), "m": m, "smoke": s, "sl": .9, "d": d} for t, d, l, s, m in [
        (.16, .07, -8, 0.0, ("run", .30, -8)), (.22, .07, -8, .2, ("run", .42, -10)), (.32, .12, -5, .4, ("low", .44, 0)), (.45, .13, -3, .6, ("low", .42, 0)), (.6, .16, 0, .8, ("idle", .2, 0)), (.8, .16, 0, None, ("idle", .5, 0))]] +
        [{"r": (VI, .2), "m": ("idle", .8, 0), "smoke": .2, "d": .08}, {"r": (VI, .34), "m": ("idle", 1.0, 0), "smoke": .3, "d": .08}], "ev": 0}
    A["mount"] = {"f": [{"r": (VI, .05, 4), "m": ("low", .36, 0), "dx": -9, "dy": 9, "d": .07}, {"r": (VI, .08, -5), "m": ("low", .42, 0), "dx": -4, "dy": -13, "d": .07}] +
        [{"r": (VI, t, l), "m": m, "smoke": s, "d": d} for t, d, l, s, m in [
        (.1, .07, -5, None, ("low", .46, 0)), (.16, .07, -3, None, ("low", .42, 0)), (.22, .07, 0, 0.0, ("rear", .3, 0.0, 8)), (.32, .07, 4, .1, ("rear", .7, .1, 18)), (.45, .13, 7, .25, ("rear", 1.0, .25, 28)), (.55, .13, 8, .5, ("rear", 1.0, .55, 30)),
        (.65, .13, 7, .75, ("rear", 1.0, .85, 28)), (.6, .06, 3, .85, ("rear", .7, 1.0, 20)), (.55, .05, 0, .95, ("rear", .3, 1.1, 14)), (.45, .10, -4, 0.05, ("low", .44, 0)), (.5, .2, 0, .25, ("idle", .1, 0, 26)), (.6, .2, 0, .5, ("idle", .3, 0, 28)), (.5, .1, 0, .75, ("idle", .5, 0, 8))]],
        "ev": 11, "wait": [6, 8], "hold": [12, 13]}
    A["steed"] = {"f": [{"m": ("run", i / 8, 0), "d": .0625} for i in range(8)], "loop": True}
    return A


ACTS = {"khan": khan, "lion": lion}
CELLS = {"khan": khan_cell, "lion": lion_cell}


def poses_of(who, f):
    out = []
    if f.get("r") is not None:
        out += [(who, rider(who, f["r"])), (who, near_leg(who, f.get("leg", 0)))]
    if who == "lion":
        q = beast(f["m"])
        out += [("beast", q), ("beast", dict(q, hide=["C_Black"]))]
    return out


def one(a):
    who, f = a
    return CELLS[who](f)


def build(who, only, dst, ex):
    acts = {k: v for k, v in ACTS[who]().items() if not only or (k or "idle") in only}
    fr = [(k, f) for k, a in acts.items() for f in a["f"]]
    n = need([q for _, f in fr for q in poses_of(who, f)], ex)
    ims = list(ex.map(one, [(who, f) for _, f in fr], chunksize=4))
    spec, i, rows = {}, 0, []
    for k, a in acts.items():
        cs = ims[i:i + len(a["f"])]
        i += len(cs)
        bb = [c.getbbox() for c in cs]
        x0, y0, x1, y1 = min(b[0] for b in bb) - 1, min(b[1] for b in bb) - 1, max(b[2] for b in bb) + 1, max(max(b[3] for b in bb) + 1, ORG[1] + 3)
        edge = x0 < 0 or y0 < 0 or x1 > CELL[0] or y1 > CELL[1]
        w, h = x1 - x0, y1 - y0
        o = Image.new("RGBA", (w * len(cs), h))
        for j, c in enumerate(cs):
            o.paste(c.crop((x0, y0, x1, y1)), (w * j, 0))
        key = "e_sami_%s_ride" % who + ("_" + k if k else "")
        o.resize((o.width * 2, o.height * 2), Image.NEAREST).save(os.path.join(dst, key + "@2x.png"), optimize=True)
        t, ts = 0.0, []
        for f in a["f"]:
            ts.append(round(t, 4))
            t += f["d"]
        red = {"frames": len(cs), "event_frames": [a["ev"]] if "ev" in a else [], "release_frame": None, "sample_times": ts, "loop": bool(a.get("loop")), "duration": round(t, 4)}
        if k not in ("", "move"):
            red["act"] = True
        for q in ("wait", "hold"):
            if q in a:
                red[q] = a[q]
        spec[key] = ({"anchor": [round((ORG[0] - x0) / w, 4), round((ORG[1] - y0) / h, 4)], "scale": 1.0, "preserve_palette": True, "frames": len(cs), "frame_size": [w * 2, h * 2]}, red)
        print("%s %d 帧 框 %d×%d 长 %.2f 秒 整条宽 %d%s" % (key, len(cs), w * 2, h * 2, t, w * 2 * len(cs), "  贴边！" if edge else ""), flush=True)
        rows.append((key, cs))
    print("%s：新渲染 %d 格" % (who, n), flush=True)
    return spec, rows


def sheet(rows, path, crop=(20, 34, 300, 224), z=2, cols=8):
    """一览：每条动作一段，底下一条地线"""
    w, h = crop[2] - crop[0], crop[3] - crop[1]
    n = sum((len(c) + cols - 1) // cols for _, c in rows)
    im = Image.new("RGBA", (w * cols, h * n), (190, 170, 140, 255))
    d = ImageDraw.Draw(im)
    y = 0
    for key, cs in rows:
        for i, c in enumerate(cs):
            q = (i % cols * w, y + i // cols * h)
            d.line([(q[0], q[1] + ORG[1] - crop[1]), (q[0] + w, q[1] + ORG[1] - crop[1])], fill=(168, 148, 118, 255))
            im.alpha_composite(c.crop(crop), q)
            d.text((q[0] + 3, q[1] + 2), "%s %d" % (key.split("_ride")[-1] or "idle", i), fill=(40, 20, 10, 255))
        y += (len(cs) + cols - 1) // cols * h
    im.resize((im.width * z, im.height * z), Image.NEAREST).save(path)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("who", nargs="*")
    ap.add_argument("--only", help="只做这几条，逗号分隔（待机写 idle）")
    ap.add_argument("--dst", help="只出图到这个目录看，不进 game/、不登记")
    ap.add_argument("--jobs", type=int, default=6)
    a = ap.parse_args()
    dst = a.dst or P.DST
    os.makedirs(dst, exist_ok=True)
    done = {}
    with ProcessPoolExecutor(a.jobs) as ex:
        for who in a.who or list(ACTS):
            spec, rows = build(who, a.only.split(",") if a.only else None, dst, ex)
            done.update(spec)
            if a.dst:
                sheet(rows, os.path.join(dst, who + "_sheet.png"))
    if a.dst:
        return
    SP.register(done)
    SP.imports([os.path.join(dst, k + "@2x.png") for k in done])


if __name__ == "__main__":
    main()

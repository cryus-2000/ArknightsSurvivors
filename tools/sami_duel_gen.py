# -*- coding: utf-8 -*-
"""双王对冲的动作帧条（docs/448 §10.12；用户 12-25「双王对战的时候也不要直挺挺的冲过去，像是立绘碰撞。要做成那种起手式的感觉」）。

原作没有对冲这一招，原来整段只有一张举着兵器的姿势在平移。这里把原作几条动作里的姿势接起来，再用原作骨骼压低胯、跨开脚（两位的腿都是 IK，胯一沉膝盖自己弯）：
  退开站定 → 起手式（压低身子、兵器收到身后等着）→ 往后一坐 → 拖着兵器跨步冲 → 抡出去、正好在结算那一刻咬上 → 被弹开、人往后仰 → 兵器杵地刹住，喘 → 起身
  哈兰 = Skill_Begin 的收刀、Skill_End 双刀从身后往前一剪、Attack 的开步；路加 = Attack 的扛剑和上撩、Combat 的以剑拄地
渲染、调色板、像素化、描边走 spine_px_enemy / spine_px，登记和导入借 spine_px_pose。另外两样是照着帧画的：
  刀光 = 兵器尖和刃中段这一小段时间里真走过的弧（骨骼上取点），几层平涂，尾巴收尖；单独一条 <本体>_slash，盖在身子上面亮着画（画在身子里会跟着压暗、被描一圈边）；
  拖影 = 冲刺那几格的身子往后拉出去的横条（本体自己的颜色，长短不一），单独一条 <本体>_smear，画在身子底下，斜着冲时才不会方向不对。

    py -3.12 tools/sami_duel_gen.py [khan lion]             # 渲染 → 装进 game/ → 登记 enemy_pixels / enemy_redraw → 生成 .import
    py -3.12 tools/sami_duel_gen.py khan --preview 图.png    # 只铺开看，不装
原作骨骼读 build/prts_ref/_raw/（tools/prts_spine.py 的目录，不入库）。
"""
import argparse, glob, json, math, os, random, shutil, subprocess, sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spine_px_enemy as P
import spine_px_pose as Q

SB, SE, AT, CB = "Skill_Begin", "Skill_End", "Attack", "Combat"


def K(a, t, d, hip=(0, 0), lean=0, head=0, front=(0, 0, 0), back=(0, 0, 0), tail=0, **rot):
    """哈兰的一格：原作哪条、取样时刻、播多久；胯挪 (高, 前)、上身前倾几度、头再低几度、前脚 / 后脚挪 (高, 前, 脚尖往下几度)、尾巴往后飘几度"""
    r = dict({"C_Waist": -lean, "C_Head": -head, "C_R_Leg_ik": -front[2], "C_L_Leg_ik": -back[2], "C_Tail_1": -tail, "C_Tail_2": -tail * .7, "C_Tail_3": -tail}, **rot)
    return a, t, d, {"rot": {k: v for k, v in r.items() if v}, "pos": {"C_Hip": [hip[0], -hip[1]], "C_R_Leg_ik": [front[0], -front[1]], "C_L_Leg_ik": [back[0], -back[1]]}}


def L(a, t, d, hip=(0, 0), lean=0, head=0, front=(0, 0, 0), back=(0, 0, 0), cape=0, **rot):
    """路加的一格：同上，cape = 披风往后飘几度"""
    r = dict({"C_Chest": -lean, "C_Head": -head, "C_R_Leg_IK": -front[2], "C_L_Leg_IK": -back[2]}, **{k: -cape for k in ("C_Cloak_F", "C_Cloak_F6", "C_Cloak_B", "C_Cloak_B5")})
    r.update(rot)
    return a, t, d, {"rot": {k: v for k, v in r.items() if v}, "pos": {"C_Waist": [hip[1], hip[0]], "C_R_Leg_IK": [front[1], front[0]], "C_L_Leg_IK": [back[1], back[0]]}}


# 冲的四格：蹬出去、收腿、再跨、收腿（胯, 前倾, 头, 前脚, 后脚, 尾巴 / 披风）
RUN = [((-50, 40), 22, -6, (30, 100, 0), (6, -90, 50), 34), ((-26, 40), 25, -8, (60, -10, 30), (70, 110, 10), 48),
       ((-50, 40), 22, -6, (40, 110, -10), (16, -100, 60), 40), ((-28, 44), 26, -8, (74, 14, 40), (50, 86, 0), 52)]
POSES = {
    "khan": [
        K(SB, .66, .05, (-30, 10), 4, 0, (0, 30, 0), (0, -30, 0)), K(SB, .85, .05, (-36, 0), 4, 0, (0, 40, 0), (0, -40, 0)), K(SB, .95, .06, (-40, 0), 6, 0, (0, 45, 0), (0, -45, 0)),
        K(SB, 1.12, .2, (-46, -5), 8, 4, (0, 50, 0), (0, -50, 0)), K(SB, 1.32, .2, (-56, -10), 11, 6, (0, 50, 0), (0, -50, 0)),
        K(SE, .30, .06, (-80, -40), 14, 8, (0, 50, 0), (0, -50, 0)), K(SE, .45, .06, (-86, -48), 18, 8, (0, 50, 0), (0, -50, 0)),
        K(SE, .56, .045, *RUN[0]), K(SE, .60, .045, *RUN[1]), K(SE, .628, .045, *RUN[2]), K(SE, .60, .045, *RUN[3]),
        K(SE, .662, .035, (-56, 40), 16, 0, (0, 90, 0), (0, -80, 40), 24),
        K(SE, .694, .1, (-62, 52), 18, 0, (0, 92, 0), (0, -80, 40), 12),
        K(SE, .74, .05, (-48, 10), 2, -4, (6, 80, -14), (0, -60, 20)),
        K(SE, .80, .1, (-34, -70), -18, -10, (22, 60, -26), (0, -84, 0), -16), K(AT, .95, .12, (-74, -70), -2, 16, (0, 70, 0), (0, -92, 0)),
        K(AT, 1.10, .3, (-84, -44), 8, 14, (0, 60, 0), (0, -74, 0)), K(AT, 1.30, .3, (-94, -44), 12, 18, (0, 60, 0), (0, -74, 0)),
        K(AT, 1.60, .1, (-50, -10), 4, 4, (0, 30, 0), (0, -30, 0)), K(AT, 1.78, .1, (-20, 0), 0, 0, (0, 10, 0), (0, -10, 0)),
    ],
    "lion": [
        L(AT, .11, .05, (-30, 10), 4, 0, (0, 30, 0), (0, -30, 0)), L(AT, .22, .05, (-36, 0), 4, 0, (0, 40, 0), (0, -40, 0)), L(AT, .32, .06, (-40, 0), 6, 0, (0, 45, 0), (0, -45, 0)),
        L(AT, .46, .2, (-50, -5), 8, 4, (0, 55, 0), (0, -50, 0)), L(AT, .58, .2, (-60, -10), 11, 6, (0, 55, 0), (0, -50, 0)),
        L(AT, .64, .06, (-84, -40), 14, 8, (0, 55, 0), (0, -50, 0)), L(AT, .672, .06, (-90, -48), 18, 8, (0, 55, 0), (0, -50, 0)),
        L(AT, .695, .045, *RUN[0]), L(AT, .70, .045, *RUN[1]), L(AT, .705, .045, *RUN[2]), L(AT, .70, .045, *RUN[3]),
        L(AT, .742, .035, (-56, 40), 16, 0, (0, 90, 0), (0, -80, 40), 34),
        L(AT, .774, .1, (-62, 52), 18, 0, (0, 92, 0), (0, -80, 40), 24),
        L(AT, .806, .05, (-48, 10), 2, -4, (6, 80, -14), (0, -60, 20), 10),
        L(AT, .84, .1, (-34, -70), -18, -10, (22, 60, -26), (0, -84, 0), -14), L(CB, .84, .12, (-74, -66), -2, 14, (0, 70, 0), (0, -92, 0)),
        L(CB, 1.0, .3, (-84, -44), 6, 12, (0, 60, 0), (0, -74, 0)), L(CB, 1.15, .3, (-94, -44), 10, 16, (0, 60, 0), (0, -74, 0)),
        L(CB, 1.36, .1, (-50, -10), 4, 4, (0, 30, 0), (0, -30, 0)), L(CB, 1.50, .1, (-20, 0), 0, 0, (0, 10, 0), (0, -10, 0)),
    ],
}
STRIPS = {"clash_begin": (0, 3, {}), "clash_loop": (3, 5, {}), "clash_end": (5, 14, {"ev": 7, "hold": [8, 8]}), "reel": (14, 20, {"ev": 0, "hold": [2, 3]})}   # 名字: 哪几格、登记什么（写法同 spine_px_pose）
DASH = range(7, 11)                        # 要拖影的几格
HIP = {"khan": "C_Hip", "lion": "C_Waist"}
EDGE = {"khan": [("C_R_Weapon", 190, 436), ("C_L_Weapon", 190, 436)], "lion": [("C_Sword", 215, 480)]}   # 刃：骨骼、刃中段和尖离骨头根多远
SWING = {"khan": {11: .05, 12: .055, 13: .026}, "lion": {11: .036, 12: .046, 13: .024}}   # 哪几格画刀光：往回取这么久的弧（原作动作里的秒）
GLOW = {"khan": [(255, 244, 226), (255, 142, 84), (204, 42, 30), (110, 18, 22)], "lion": [(255, 252, 236), (255, 214, 96), (222, 146, 38), (132, 78, 26)]}
ARC = 12                                   # 一段弧取几个点


def render(who):
    """→ (每格 1 倍画布, 脚底原点, {格: [每把刃的 [(中段, 尖), …]]})"""
    P.SUFFIX = "_duel"
    k = "sami_" + who + P.SUFFIX
    ps = POSES[who]
    path = [dict({"anim": ps[i][0], "t": ps[i][1] - w * (1 - j / (ARC - 1))}, **ps[i][3]) for i, w in SWING[who].items() for j in range(ARC)]
    path += [dict({"anim": a, "t": t}, **x) for a, t, _, x in ps]
    acts = {"duel": [dict({"anim": a, "t": t}, **x) for a, t, _, x in ps], "path": path}
    e = dict(P.ENEMIES[who], acts={n: {"anim": "Idle", "n": len(v), "dur": 1.0, "times": [0.0] * len(v), "loop": False} for n, v in acts.items()})
    P.durs = lambda a, t: [0.1] * len(t)
    P.write_cfg(who, e)
    f = os.path.join(P.CFG, k + "_px.json")
    c = json.load(open(f, encoding="utf-8"))
    for n, v in acts.items():
        del c["actions"][n]["sample"]
        c["actions"][n].update(poses=v, body={"hip": HIP[who], "root": "Bone"}, eyes=False, dens=[1])
    pts = {"%d%s" % (i, s): [b, x, 0] for i, (b, m, t) in enumerate(EDGE[who]) for s, x in (("m", m), ("t", t))}
    c["fix"] = {"eyes": {"bones": {}, "points": pts, "colors": {}, "pattern": {}, "anchor": {}, "x1": {"pattern": {}, "anchor": {}}}}   # 只为让渲染端逐帧报出刃上两点在哪
    json.dump(c, open(f, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    try:
        r = subprocess.run([sys.executable, os.path.join(P.ROOT, "tools", "spine_px.py"), k], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            sys.exit("渲染失败\n" + r.stdout[-1500:] + r.stderr[-1500:])
    finally:
        for q in glob.glob(os.path.join(P.CFG, k + "*.json")):
            os.remove(q)
    work = os.path.join(P.COMMON, "build", "spine_px", k)
    im = Image.open(os.path.join(work, "strips", "e_%s_duel@1x.png" % k)).convert("RGBA")
    s1, pad = e["canvas"] // 2, (e["canvas"] - 128) // 2
    org = (64 + pad, 120 + pad)
    off = [v - v // 2 for v in org]
    rep = json.load(open(os.path.join(work, "path", "frames_1x", "report.json"), encoding="utf-8"))["frames"]
    arcs = {}
    for j, i in enumerate(SWING[who]):
        q = [r["bones"] for r in rep[j * ARC:(j + 1) * ARC]]
        arcs[i] = [[tuple(np.array(b["%d%s" % (n, s)][:2]) - off for s in "mt") for b in q] for n in range(len(EDGE[who]))]
    for i, r in enumerate(rep[len(arcs) * ARC:]):   # 刃上两点离脚底多远（世界像素），接画面时对着放寒光、火星
        print(who, i, " ".join("%s(%d,%d)" % (n, *(2 * (np.array(r["bones"][n][:2]) - off - np.array(org) / 2)).round()) for n in pts))
    shutil.rmtree(work, ignore_errors=True)
    return [im.crop((s1 * i, 0, s1 * (i + 1), s1)) for i in range(im.width // s1)], (org[0] // 2, org[1] // 2), arcs


def trail(im, arc, pal, late, seed):
    """刀光：画面上每一点落在弧上哪一刻（u：0 = 弧尾，1 = 刃现在在的地方）、离刃尖多远（v）。外沿亮、往里一层层暗，弧尾收窄，每一圈的尾巴长短不一像刷出来的。
    late = 已经挥过去了：只剩外沿几道，断成几截"""
    rng = random.Random(seed)
    s = np.array(im)
    yy, xx = np.mgrid[:im.height, :im.width]
    c = np.array([arc[0]] + list(arc) + [arc[-1]], float)   # 先连成顺滑的一条，再按刃尖走过的路均匀取点（越抡越快，按时刻取的话外沿会断成一排齿）
    f = np.array([.5 * (2 * c[i] + (c[i + 1] - c[i - 1]) * t + (2 * c[i - 1] - 5 * c[i] + 4 * c[i + 1] - c[i + 2]) * t * t + (3 * c[i] - c[i - 1] - 3 * c[i + 1] + c[i + 2]) * t ** 3)
                  for i in range(1, ARC) for t in np.arange(16) / 16] + [c[-1]])
    s0 = np.r_[0, np.cumsum(np.hypot(*np.diff(f[:, 1], axis=0).T))]
    n = max(24, int(s0[-1] * 1.5))
    k = np.linspace(0, s0[-1], n)
    M, T = (np.stack([np.interp(k, s0, f[:, j, c]) for c in (0, 1)], 1) for j in (0, 1))
    D = M - T
    L2 = (D ** 2).sum(1)
    dx, dy = xx[..., None] - T[:, 0], yy[..., None] - T[:, 1]
    v = (dx * D[:, 0] + dy * D[:, 1]) / L2
    d = np.abs(dx * D[:, 1] - dy * D[:, 0]) / np.sqrt(L2)
    d = np.where((v < -.01) | (v > 1), 99, d)
    i = d.argmin(-1)
    v = np.take_along_axis(v, i[..., None], -1)[..., 0]
    u = i / (n - 1)
    row = (np.clip(v, 0, 1) * math.sqrt(L2.mean()) / 1.5).astype(int)        # 离刃尖第几圈（一圈一格半）
    tail = np.array([rng.choice((0, .04, .1, .2, .3)) for _ in range(row.max() + 2)])[row]
    wide = .82 * u ** .8 * (.5 if late else 1)
    on = (d.min(-1) < 1.1) & (u > tail) & (v < wide)
    if late:
        on &= (row % 3 != 1) & ((u * 7 + row * .7).astype(int) % 3 != 1)
    q = v / np.maximum(wide, .01)
    for lo, hi, c in ((.8, 9, 3), (.5, .8, 2), (.22, .5, 1), (-1, .22, 0)):
        t = on & (q >= lo) & (q < hi)
        s[t] = (*pal[c], 255)
        if c < 2:   # 最亮的两层只到弧的后半，尾巴压成下一档
            s[t & (u < (.34, .16)[c])] = (*pal[c + 1], 255)
    return Image.fromarray(s)


def smear(im, seed):
    """拖影：身子往后（左）拉出去的横条，本体自己的颜色，一两行一组、长短不一；只要拉出去的部分，本体另画"""
    rng = random.Random(seed)
    a = np.array(im)
    h, w = a.shape[:2]
    out = np.zeros_like(a)
    op = a[:, :, 3] > 0
    y = 0
    while y < h:
        g = rng.choice((1, 1, 2))
        ln = rng.choice((0, 3, 5, 8, 12, 17, 24, 30))
        for r in range(y, min(h, y + g)):
            xs = np.nonzero(op[r])[0]
            if not len(xs) or ln == 0:
                continue
            for s in [x for x in xs if x == 0 or not op[r, x - 1]]:   # 每一段的左头各拉一条
                e = s
                while e + 1 < w and op[r, e + 1]:
                    e += 1
                if e - s < 2:
                    continue
                c = max((tuple(int(v) for v in a[r, x][:3]) for x in range(s, min(e + 1, s + 5))), key=sum)   # 描边是黑的，往里挑亮一点的本色
                n = ln if e - s > 5 else ln // 2
                for x in range(max(0, s - n), s):
                    if not op[r, x] and (s - x < n * .7 or (x + r) % 3):   # 尾巴上断一断
                        out[r, x] = (*c, 255)
        y += g
    return Image.fromarray(out)


def build(who):
    """→ {帧条名: ([格…], 每格秒数, 登记的附加项)}, 脚底原点"""
    fr, org, arcs = render(who)
    ps = POSES[who]
    assert len(fr) == len(ps), len(fr)
    out = {n: (fr[a:b], [ps[i][2] for i in range(a, b)], x) for n, (a, b, x) in STRIPS.items()}
    sl = []
    for i, q in arcs.items():
        sl.append(Image.new("RGBA", fr[i].size))
        for arc in q:
            sl[-1] = trail(sl[-1], arc, GLOW[who], i == max(arcs), i)
    out["slash"] = (sl, [ps[i][2] for i in arcs], {})
    out["smear"] = ([smear(fr[i], 7 + i) for i in DASH], [ps[i][2] for i in DASH], {})
    return out, org


def install(who, out, org):
    spec, pngs = {}, []
    for n, (fr, du, x) in out.items():
        bb = [f.getbbox() for f in fr]
        sz = fr[0].width
        assert all(b[0] > 0 and b[1] > 0 and b[2] < sz and b[3] < sz for b in bb), (who, n, "贴边", bb)
        x0, y0, x1, y1 = min(b[0] for b in bb) - 1, min(b[1] for b in bb) - 1, max(b[2] for b in bb) + 1, max(max(b[3] for b in bb), org[1] + 2) + 1
        w, h = x1 - x0, y1 - y0
        o = Image.new("RGBA", (w * len(fr), h))
        for i, f in enumerate(fr):
            o.paste(f.crop((x0, y0, x1, y1)), (w * i, 0))
        key = "e_sami_%s_%s" % (who, n)
        pngs.append(os.path.join(P.DST, key + "@2x.png"))
        o.resize((o.width * 2, o.height * 2), Image.NEAREST).save(pngs[-1], optimize=True)
        ts = [round(sum(du[:i]), 4) for i in range(len(du))]
        spec[key] = ({"anchor": [round((org[0] - x0) / w, 4), round((org[1] - y0) / h, 4)], "scale": 1.0, "preserve_palette": True, "frames": len(fr), "frame_size": [w * 2, h * 2]},
                     dict({"frames": len(fr), "event_frames": [x["ev"]] if "ev" in x else [], "release_frame": None, "sample_times": ts, "loop": n.endswith("_loop"), "duration": round(sum(du), 4), "act": n in STRIPS},
                          **({"hold": x["hold"]} if "hold" in x else {})))
        print("%s %d 帧 框 %dx%d 整条宽 %d 长 %.3f 秒 %.1f KB" % (key, len(fr), w * 2, h * 2, o.width * 2, sum(du), os.path.getsize(pngs[-1]) / 1024))
    Q.register(spec)
    Q.imports(pngs)


def sheet(who, out, org, f):
    fr = [q for n, (a, _, _) in out.items() for q in a]
    nm = ["%s %d" % (n, i) for n, (a, _, _) in out.items() for i in range(len(a))]
    bb = [q.getbbox() for q in fr]
    x0, y0, x1, y1 = min(b[0] for b in bb) - 2, min(b[1] for b in bb) - 2, max(b[2] for b in bb) + 2, max(b[3] for b in bb) + 2
    w, h, n = (x1 - x0) * 2, (y1 - y0) * 2, 8
    o = Image.new("RGBA", (w * n, h * -(-len(fr) // n)), (150, 156, 164, 255))
    d = ImageDraw.Draw(o)
    for i, q in enumerate(fr):
        x, y = w * (i % n), h * (i // n)
        o.alpha_composite(q.crop((x0, y0, x1, y1)).resize((w, h), Image.NEAREST), (x, y))
        d.text((x + 3, y + 2), nm[i], fill=(0, 0, 0, 255))
        d.line([(x + (org[0] - x0) * 2 - 8, y + (org[1] - y0) * 2), (x + (org[0] - x0) * 2 + 8, y + (org[1] - y0) * 2)], fill=(0, 255, 255, 255))
    o.convert("RGB").save(f)
    print(f, o.size)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--preview", help="只铺开存成一张图看，不装进 game/")
    a = ap.parse_args()
    for who in a.ids or list(POSES):
        out, org = build(who)
        if a.preview:
            sheet(who, out, org, a.preview)
        else:
            install(who, out, org)


if __name__ == "__main__":
    main()

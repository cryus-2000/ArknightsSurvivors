#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""令特效 v3 方案关键帧示意图（docs/370 §8）：离线像素毛笔引擎，按「原作的形和节奏 + 我们的像素水墨语言」画每招一格关键帧。
只是方案图（给用户点头用），不进游戏；点头后同一套笔法（笔毛、起笔顿 / 行笔 / 收笔出锋、飞白断毛）移植到 fx_pxplane_ling.gd 运行时画。
输出 build/ling_fx/ling_v3_concept.png。
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "game", "art")
OUT = os.path.join(ROOT, "build", "ling_fx")

BG = (29, 42, 51)
BG2 = (34, 49, 59)
K0, K1, K2 = (11, 14, 20), (28, 36, 46), (52, 65, 77)
T, TH = (107, 220, 242), (200, 244, 255)
TM = (58, 140, 166)      # 中青：墨笔上沿
K2E = (70, 86, 100)      # 墨边晕开（比淡墨再亮一档）
G, GH, GD = (255, 207, 106), (255, 236, 180), (192, 120, 42)
PW, PH = 200, 112   # 一格（美术像素）
SC = 3


class Cv:
    def __init__(self, w, h, seed=1):
        r = np.random.RandomState(seed)
        self.a = np.zeros((h, w, 3), np.uint8)
        self.a[:] = BG
        m = r.rand(h // 8 + 1, w // 8 + 1) > 0.7
        for y in range(h):
            for x in range(w):
                if m[y // 8, x // 8] and (x + y) % 2 == 0:
                    self.a[y, x] = BG2
        self.ink = np.zeros((h, w), np.int8)   # 墨层：0 无 / 3 浓 / 2 中 / 1 淡

    def px(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= y < self.a.shape[0] and 0 <= x < self.a.shape[1]:
            self.a[y, x] = c

    def inkpx(self, x, y, lv):
        x, y = int(round(x)), int(round(y))
        if 0 <= y < self.a.shape[0] and 0 <= x < self.a.shape[1]:
            self.ink[y, x] = max(self.ink[y, x], lv)

    def flush_ink(self, rim=True, rim_col=T, every=3, seed=0):
        r = random.Random(seed)
        h, w = self.ink.shape
        for y in range(h):
            for x in range(w):
                lv = self.ink[y, x]
                if lv <= 0:
                    continue
                self.a[y, x] = {3: K0, 2: K1, 1: K2}[lv]
                up_empty = y == 0 or self.ink[y - 1, x] == 0
                dn_empty = y == h - 1 or self.ink[y + 1, x] == 0
                if rim and lv >= 2 and up_empty:   # 上沿一格青（受光），浓墨处亮青、其余中青：暗地面上墨的形读得出
                    self.a[y, x] = rim_col if (lv == 3 and r.random() < 1.0 / every) else TM
                elif rim and lv >= 2 and dn_empty:   # 下沿一格淡墨（墨边晕开）
                    self.a[y, x] = K2E
        self.ink[:] = 0

    def sprite(self, path, frame, nfr, cx, foot_y, flip=False, scale=1.0, tint=None, crop_bottom=0):
        im = Image.open(path).convert("RGBA")
        fw = im.width // nfr
        f = im.crop((fw * frame, 0, fw * (frame + 1), im.height))
        if scale != 1.0:
            f = f.resize((max(1, int(f.width * scale)), max(1, int(f.height * scale))), Image.NEAREST)
        if flip:
            f = f.transpose(Image.FLIP_LEFT_RIGHT)
        a = np.asarray(f)
        ys, xs = np.where(a[..., 3] > 128)
        if len(ys) == 0:
            return
        bot = ys.max()
        x0 = int(cx - f.width / 2)
        y0 = int(foot_y - bot)
        for y, x in zip(ys, xs):
            if crop_bottom and y > bot - crop_bottom:
                continue
            c = tuple(int(v) for v in a[y, x, :3])
            if tint:
                c = tuple(int(c[i] * tint[i]) for i in range(3))
            self.px(x0 + x, y0 + y, c)


def bez(pts, t):
    while len(pts) > 1:
        pts = [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in zip(pts, pts[1:])]
    return pts[0]


def brush(cv, pts, w0, w1, start=1.6, hairs=7, dry=0.5, upto=1.0, seed=1, tip="sharp"):
    """毛笔一笔：pts 贝塞尔控制点；宽 w0 → w1；起笔顿（start 倍宽，前 12%）；收笔 tip=sharp 出锋 / round 回锋；
    笔身实心铺满（按笔宽逐格填），笔毛分成 hairs 道，尾段有的毛断开（dry 越大断得越早越多）= 飞白；upto < 1 只画到这一段（逐拍长出来）"""
    r = random.Random(seed)
    cut = [1.0 - dry * r.uniform(0.25, 1.0) for _ in range(hairs)]
    for i in (0, hairs - 1):
        cut[i] = min(cut[i], 1.0 - dry)   # 两侧的毛先断
    L = 0.0
    prev = bez(pts, 0)
    for i in range(1, 50):
        p = bez(pts, i / 49)
        L += math.hypot(p[0] - prev[0], p[1] - prev[1])
        prev = p
    steps = max(8, int(L * 3))
    for s in range(int(steps * upto)):
        t = s / steps
        p = bez(pts, t)
        q = bez(pts, min(1.0, t + 0.01))
        dx, dy = q[0] - p[0], q[1] - p[1]
        dl = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / dl, dx / dl
        w = w0 + (w1 - w0) * t
        if t < 0.12:
            w *= 1.0 + (start - 1.0) * (1.0 - t / 0.12)
        if tip == "sharp" and t > 0.75:
            w *= 1.0 - (t - 0.75) / 0.25 * 0.85
        n = max(1, int(w * 2))
        for k in range(n + 1):
            o = -0.5 + k / n
            hb = min(hairs - 1, int((o + 0.5) * hairs))
            lv = 3 if abs(o) < 0.3 else 2
            if t > cut[hb]:
                if (s // 2 + hb) % 4:
                    continue
                lv = 1
            cv.inkpx(p[0] + nx * o * w, p[1] + ny * o * w, lv)


def dot(cv, x, y, size, ang=0.6, seed=1, upto=1.0):
    """书法「点」：侧锋下按、往右下一顿再提起（水滴形）"""
    ca, sa = math.cos(ang), math.sin(ang)
    pts = [(x - ca * size * 0.5, y - sa * size * 0.5), (x + ca * size * 0.1 - sa * size * 0.25, y + sa * size * 0.1 + ca * size * 0.25),
           (x + ca * size * 0.5, y + sa * size * 0.5)]
    brush(cv, pts, size * 0.45, size * 0.75, start=0.5, hairs=8, dry=0.15, upto=upto, seed=seed, tip="round")


def blot(cv, x, y, rr, seed=1, sats=4, flat=0.6):
    r = random.Random(seed)
    for yy in range(int(-rr - 2), int(rr + 3)):
        for xx in range(int(-rr - 2), int(rr + 3)):
            d = math.hypot(xx, yy / flat)
            ang = math.atan2(yy, xx)
            edge = rr * (0.85 + 0.15 * math.sin(ang * 5 + seed) + 0.08 * math.sin(ang * 11 + seed * 2))
            if d < edge:
                cv.inkpx(x + xx, y + yy, 3 if d < edge * 0.75 else 2)
    for i in range(sats):
        a = r.uniform(0, math.tau)
        d = rr * r.uniform(1.25, 1.9)
        s = r.choice([1, 1, 2])
        for yy in range(-s + 1, s):
            for xx in range(-s + 1, s):
                cv.inkpx(x + math.cos(a) * d + xx, y + math.sin(a) * d * flat + yy, 3)


def star(cv, x, y, L=4, col=G, hot=GH):
    for k in range(-L, L + 1):
        cv.px(x + k, y, hot if abs(k) < 2 else col)
        if abs(k) <= L // 2:
            cv.px(x, y + k, hot if abs(k) < 2 else col)


def lamp(cv, x, y):
    cv.px(x + 1, y - 1, GD)
    for xx in range(3):
        cv.px(x + xx, y, GD)
        cv.px(x + xx, y + 1, G)
        cv.px(x + xx, y + 2, G)
        cv.px(x + xx, y + 3, GD)
    cv.px(x + 1, y + 1, GH)


def ling(cv, x, foot, frame=0, anim="idle", flip=False):
    cv.sprite(os.path.join(ART, "operators", "ling", "op_ling_%s@1x.png" % anim), frame, 8, x, foot, flip)


def soul(cv, kind, anim, frame, x, foot, scale=1.0, flip=False, tint=None, crop_bottom=0):
    cv.sprite(os.path.join(ART, "operators", "ling", "op_ling_%s_%s@1x.png" % (kind, anim)), frame, 8, x, foot, flip, scale, tint, crop_bottom)


def enemy(cv, x, foot, flip=True):
    p = os.path.join(ART, "enemies", "runner", "e_runner@2x.png")
    im = Image.open(p)
    n = max(1, im.width // im.height)
    cv.sprite(p, 0, n, x, foot, flip, 0.5)


# ---------------------------------------------------------------- 各招一格

def p_atk():
    cv = Cv(PW, PH, 1)
    ling(cv, 34, 92, 3, "attack")
    for i, (x, f) in enumerate([(140, 86), (156, 92), (170, 84)]):
        enemy(cv, x, f)
    # 墨灯弹：金芯裹一圈墨，身后滴墨（三颗落地成小墨痕）
    for k, (x, y) in enumerate([(64, 52), (74, 50), (84, 50)]):
        cv.inkpx(x, y + 18 + k % 2, 2)
    for t in range(8):
        cv.inkpx(96 - t * 2, 49 + t * 0.2, 3 if t < 4 else 2)
    cv.flush_ink(seed=2)
    for yy in range(-2, 3):
        for xx in range(-2, 3):
            if abs(xx) + abs(yy) <= 3:
                cv.px(100 + xx, 48 + yy, K0)
    cv.px(100, 48, GH)
    cv.px(99, 48, G)
    cv.px(101, 48, G)
    # 落点：书法「点」落在敌人脚下 + 墨珠 + 金星从墨里一闪；头顶小灯（精一）
    dot(cv, 150, 90, 18, 0.5, seed=3)
    for a in [(-14, -6), (12, -9), (16, 4), (-9, 7)]:
        cv.inkpx(150 + a[0], 90 + a[1], 3)
        cv.inkpx(151 + a[0], 90 + a[1], 2)
    cv.flush_ink(seed=4)
    star(cv, 151, 88, 5)
    lamp(cv, 154, 58)
    return cv, "普攻「灯影」"


def p_summon():
    cv = Cv(PW, PH, 2)
    ling(cv, 30, 92, 4, "skill")
    # 出场：一笔大圆点晕开，龙从墨里升起（下半截被墨盖着）
    blot(cv, 100, 92, 14, seed=5, sats=6)
    cv.flush_ink(seed=6)
    soul(cv, "soul1", "appear", 5, 100, 90, crop_bottom=6)
    # 散去：龙化成墨团干掉成飞白 + 光点回灯
    blot(cv, 166, 94, 9, seed=7, sats=3)
    cv.flush_ink(seed=8)
    for yy in range(84, 100):
        for xx in range(155, 178):
            if cv.a[yy, xx].tolist() == list(K0) and (xx * 7 + yy * 3) % 5 < 2:
                cv.a[yy, xx] = K2
    for k, (x, y) in enumerate([(150, 70), (128, 58), (100, 48), (70, 44)]):
        cv.px(x, y, TH)
        cv.px(x + 1, y, TH)
        cv.px(x + 2, y + 1, T)
    star(cv, 44, 54, 3)
    return cv, "龙出场 / 散去"


def p_s1():
    cv = Cv(PW, PH, 3)
    ling(cv, 26, 92)
    soul(cv, "soul1", "attack", 4, 112, 90, flip=False)
    enemy(cv, 146, 90)
    # 扑咬：一撇一捺交叉成牙痕，逐拍写出、收笔飞白
    brush(cv, [(134, 68), (146, 80), (158, 94)], 7, 3, start=1.8, dry=0.5, seed=9)
    brush(cv, [(162, 68), (150, 81), (136, 96)], 7, 3, start=1.8, dry=0.5, seed=10)
    cv.flush_ink(seed=11)
    # 小图：撇的三拍（起笔 / 行笔 / 收笔）
    for k, u in enumerate([0.3, 0.65, 1.0]):
        brush(cv, [(8 + k * 22, 14), (14 + k * 22, 20), (22 + k * 22, 28)], 4, 1.5, start=1.8, dry=0.5, seed=12, upto=u)
    cv.flush_ink(seed=13)
    return cv, "S1 清平扑咬"


def p_s2():
    cv = Cv(PW, PH, 4)
    ling(cv, 30, 92, 3, "skill")
    soul(cv, "soul2", "skill", 3, 70, 70, scale=0.9)
    for x, f in [(150, 84), (168, 92)]:
        enemy(cv, x, f)
    # 起手：令挥灯写一笔竖弯钩（每次三种字形轮换，不再两道一样的勾）
    brush(cv, [(46, 34), (48, 52), (52, 62), (74, 62)], 7, 3, start=1.7, dry=0.45, seed=14)
    # 鸣瑟：不拉直线——目标头顶三短横「弦纹」逐拍写出、轻颤，随后墨团炸开 + 脚下一笔绕身墨圈
    for k in range(3):
        brush(cv, [(138, 48 + k * 5), (150, 47 + k * 5 + (1 if k == 1 else 0)), (162, 48 + k * 5)], 3.5, 1.5, start=1.5, dry=0.4, seed=15 + k)
    blot(cv, 168, 76, 6, seed=18, sats=3)
    brush(cv, [(156, 94), (150, 100), (168, 103), (186, 97), (180, 90), (166, 89)], 4, 1.5, start=1.4, dry=0.5, seed=19)
    # 逍遥远射：水滴形墨珠带尾
    for t in range(6):
        cv.inkpx(96 + t * 3, 68 + t * 1.2, 3 if t > 2 else 2)
    cv.flush_ink(seed=20)
    cv.px(113, 75, TH)
    return cv, "S2 笑鸣瑟"


def p_s3():
    cv = Cv(PW, PH, 5)
    ling(cv, 22, 92, 2, "skill_s3_loop")
    # 龙化墨：两道墨流贴地淌向弦惊，路径弧度 / 起止时间错开（不重叠）
    brush(cv, [(30, 104), (60, 110), (84, 98)], 5, 3, start=1.3, dry=0.3, seed=21, tip="round")
    brush(cv, [(64, 70), (70, 84), (88, 92)], 5, 3, start=1.3, dry=0.3, seed=22, tip="round", upto=0.7)
    cv.flush_ink(seed=23)
    soul(cv, "soul3", "attack", 4, 112, 94, scale=0.85, tint=None)
    enemy(cv, 168, 92)
    # 剑痕：一笔「横折」大笔画（起笔顿、行笔、折处再顿、收笔出锋）
    brush(cv, [(122, 52), (150, 46), (166, 48)], 9, 7, start=1.5, dry=0.25, seed=24, tip="round")
    brush(cv, [(166, 48), (164, 70), (156, 96)], 9, 3, start=1.6, dry=0.55, seed=25)
    cv.flush_ink(seed=26)
    # 金色笔圈（合体那一下），一笔绕成、尾巴断开
    for s in range(260):
        a = -2.2 + s / 259 * math.radians(300)
        for h in (-1, 0, 1):
            if s > 200 and (s + h) % 3 == 0:
                continue
            cv.px(112 + math.cos(a) * (22 + h), 96 + math.sin(a) * (22 + h) * 0.45, G if h == 0 else GD)
    return cv, "S3 宁作吾"


def p_ult():
    cv = Cv(PW * 2, PH * 2, 6)
    cx, cy, R = 200, 132, 150
    # 池：一笔圆（起笔重 → 绕 330° → 收笔飞白），不是很多段拼起来
    pts = [(cx + math.cos(a) * R, cy + math.sin(a) * R * 0.45) for a in np.linspace(-2.6, -2.6 + math.radians(330), 9)]
    brush(cv, pts, 14, 5, start=1.6, hairs=9, dry=0.5, seed=31, tip="sharp")
    # 双龙绕行留下的墨迹就是地上的笔画
    brush(cv, [(cx - 90, cy + 40), (cx - 20, cy + 70), (cx + 70, cy + 44)], 7, 3, start=1.3, dry=0.5, seed=32)
    brush(cv, [(cx + 90, cy - 38), (cx + 10, cy - 62), (cx - 80, cy - 40)], 7, 3, start=1.3, dry=0.5, seed=33)
    # 池心大墨团（留白露地）
    blot(cv, cx, cy + 6, 18, seed=34, sats=8)
    # 弦惊下劈：一笔大「悬针竖」——顶部顿笔、行笔、尖收
    brush(cv, [(cx, cy - 116), (cx + 1, cy - 50), (cx, cy + 4)], 12, 6, start=1.7, hairs=9, dry=0.2, seed=35)
    # 墨珠四溅 + 圈外飞白碎笔
    r = random.Random(36)
    for k in range(10):
        a = k / 10 * math.tau + r.uniform(-0.2, 0.2)
        d = R * r.uniform(0.6, 1.1)
        blot(cv, cx + math.cos(a) * d, cy + math.sin(a) * d * 0.45, r.choice([2, 3, 4]), seed=40 + k, sats=1)
    for k in range(6):
        a = k / 6 * math.tau + 0.3
        p0 = (cx + math.cos(a) * R * 1.12, cy + math.sin(a) * R * 0.5)
        brush(cv, [p0, (p0[0] - math.sin(a) * 22, p0[1] + math.cos(a) * 9)], 5, 2, start=1.2, dry=0.7, seed=50 + k)
    cv.flush_ink(seed=37)
    soul(cv, "soul3", "attack_02", 4, cx, cy + 10, scale=1.4)
    soul(cv, "soul1", "idle", 2, cx + 70, cy + 44, scale=1.2)
    soul(cv, "soul2", "idle", 5, cx - 80, cy - 40, scale=1.2, flip=True)
    ling(cv, 40, 210, 4, "skill")
    for x, y in [(cx + 40, cy - 10), (cx - 50, cy + 20), (cx + 100, cy + 10), (cx - 110, cy - 6)]:
        enemy(cv, x, y)
    return cv, "终结技「诗短梦长」（落剑前一拍）"


def p_link():
    cv = Cv(PW, PH, 7)
    ling(cv, 24, 92, 4, "skill")
    for x, f in [(140, 84), (168, 90), (150, 98)]:
        enemy(cv, x, f)
    dot(cv, 120, 92, 20, 0.4, seed=60)
    blot(cv, 110, 88, 6, seed=61, sats=4)
    cv.flush_ink(seed=62)
    soul(cv, "soul1", "attack", 3, 128, 86, crop_bottom=0)
    star(cv, 122, 90, 4)
    return cv, "连携「对影」"


def main():
    os.makedirs(OUT, exist_ok=True)
    panels = [p_atk(), p_summon(), p_s1(), p_s2(), p_s3(), p_link()]
    ult = p_ult()
    f = None
    for fp in ["C:/Windows/Fonts/msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"]:
        if os.path.exists(fp):
            f = ImageFont.truetype(fp, 22)
            break
    gw, gh = PW * SC, PH * SC
    W = gw * 3 + 40
    H = (gh + 36) * 2 + gh * 2 + 36 + 30
    sheet = Image.new("RGB", (W, H), (16, 18, 22))
    d = ImageDraw.Draw(sheet)
    for i, (cv, name) in enumerate(panels):
        x = 10 + (i % 3) * (gw + 10)
        y = 10 + (i // 3) * (gh + 36)
        d.text((x, y), name, font=f, fill=(240, 240, 240))
        sheet.paste(Image.fromarray(cv.a).resize((gw, gh), Image.NEAREST), (x, y + 30))
    y = 10 + 2 * (gh + 36)
    d.text((10, y), ult[1], font=f, fill=(240, 240, 240))
    sheet.paste(Image.fromarray(ult[0].a).resize((gw * 2, gh * 2), Image.NEAREST), (10, y + 30))
    d.text((gw * 2 + 30, y + 40), "方案示意图（离线像素毛笔引擎画，\n非实机截图）。\n\n笔法：起笔顿 → 行笔 → 收笔出锋，\n笔毛断开 = 飞白；\n浓墨 / 中墨 / 淡墨三档实色，\n上沿一格青；金只给提灯与金星。\n\n所有笔画逐拍长出来，\n不再有一帧冒出的直线。", font=f, fill=(200, 200, 200))
    p = os.path.join(OUT, "ling_v3_concept.png")
    sheet.save(p)
    print(p, sheet.size)


if __name__ == "__main__":
    main()

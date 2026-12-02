"""萨米坍缩范式提示条 + 图鉴样张（docs/397 §10，11-25）。

照原作「坍缩范式加深」提示条（用户给的 B 站截图，同「萨米肉鸽中三大结局Boss及解锁条件一览」视频，build/sami_event_ref/user_ref_paradigm_1125.png）：
深紫渐变横条 + 雾纹、左侧白色线描大图标、浅紫圆角标签、下面大字范式名。
图标 = PRTS 文件「集成战略 4 坍缩范式 1–10.png」（build/sami_event_ref/paradigm_icons/，不进 git），编号与范式对应按 PRTS「冬夜展览馆 §坍缩范式辑录」。
图鉴的风味文字照抄 PRTS 同页；效果行写本作数值（mechanics.json paradigms）。

用法：python tools/probes/sami_paradigm_mock.py <出图目录> <图标目录> <游戏截图作底> <paradigm_text.json>
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(__file__))
import sami_totem_mock as M  # noqa: E402

S = M.S
W, H = M.W, M.H
P, F, hexc, text, tw = M.P, M.F, M.hexc, M.text, M.tw
CJK, CJK_B = M.CJK, M.CJK_B
INK = M.INK
PURPLE_BG = hexc("#9266b2")   # PRTS 坍缩范式表格的图标底色

# 本作 id → PRTS 图标编号、本作效果文字（数值读 mechanics.json paradigms 的普通 / 加深两档）
PARA = [
    ("chaos_1", 1, "事件中付出源石锭、希望或坍缩值时，25% 概率多付 1"),
    ("chaos_2", 2, "场上出现 4 处【国度】，国度上的我方攻击速度 −50%"),
    ("chaos_3", 3, "【坍缩体】生命 +15%，移动速度 +15%"),
    ("chaos_4", 4, "普通敌人出场时 5% 概率生命 +100%"),
    ("chaos_5", 5, "诡意行商售价 +25%"),
    ("chaos_6", 6, "全队技力回复 −20%"),
    ("chaos_7", 7, "干员入队 / 换人上场时损失 30% 生命"),
    ("chaos_8", 8, "抗干扰指数每降 1，最大生命 −2%"),
    ("chaos_9", 9, "敌人血条不再可见"),
]


def icon(icdir, n, px, alpha=1.0):
    im = Image.open(os.path.join(icdir, "paradigm_%02d.png" % n)).convert("RGBA")
    im.thumbnail((P(px), P(px)), Image.LANCZOS)
    if alpha < 1:
        a = (np.asarray(im.split()[3]).astype(np.float32) * alpha).astype(np.uint8)
        im.putalpha(Image.fromarray(a))
    return im


def fog_tex(w, h, seed, k=1.0):
    rng = np.random.default_rng(seed)
    small = rng.uniform(0, 1, (max(2, h // 18), max(2, w // 18))).astype(np.float32)
    f = Image.fromarray((small * 255).astype(np.uint8)).resize((P(w), P(h)), Image.BICUBIC).filter(ImageFilter.GaussianBlur(P(6)))
    return np.asarray(f).astype(np.float32) / 255 * k


def bar(w, h, seed):
    """原作提示条：左浅右深的深紫渐变 + 雾纹，左端带一点亮"""
    W2, H2 = P(w), P(h)
    xx = np.linspace(0, 1, W2)[None, :, None]
    c0 = np.array([92, 58, 140], np.float32)
    c1 = np.array([28, 16, 48], np.float32)
    rgb = c0 * (1 - xx) + c1 * xx
    rgb = np.repeat(rgb, H2, axis=0)
    fog = fog_tex(w, h, seed)[:, :, None]
    rgb = rgb + fog * 60 - 20
    yy = np.linspace(0, 1, H2)[:, None, None]
    rgb = rgb * (1.08 - 0.25 * yy)
    a = np.full((H2, W2, 1), 235, np.float32)
    arr = np.concatenate([np.clip(rgb, 0, 255), a], axis=2).astype(np.uint8)
    lay = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(lay)
    d.line([(0, 0), (W2, 0)], fill=(200, 180, 240, 90), width=S)
    return lay


def pill(d, x, y, s, f, bg=(190, 165, 225, 150), fg=INK):
    w = tw(d, s, f) + 22
    h = 26
    d.rounded_rectangle([P(x), P(y), P(x + w), P(y + h)], radius=P(13), fill=bg)
    text(d, (x + 11, y + 2), s, f, fg)
    return w


def toast(img, icdir, x, y, n, label, name, seed):
    w, h = 440, 92
    img.alpha_composite(bar(w, h, seed), (P(x), P(y)))
    d = ImageDraw.Draw(img, "RGBA")
    ic = icon(icdir, n, 84)
    img.alpha_composite(ic, (P(x + 14), P(y + (h - ic.height / S) / 2)))
    pill(d, x + 118, y + 12, label, F(CJK_B, 15))
    text(d, (x + 122, y + 44), name, F(CJK_B, 28), INK)


def render_toast(od, icdir, shot):
    img = M.backdrop(shot, blur=0.6, dim=60)
    # 原作提示条位置：截图里在画面中上偏右、两条上下堆叠；本作放在 HUD 顶栏下方右侧，不挡队长
    toast(img, icdir, W - 470, 96, 4, "坍缩范式加深", "情绪实体", 3)
    toast(img, icdir, W - 470, 200, 8, "坍缩范式加深", "趋同性消耗", 4)
    M.save(img, os.path.join(od, "sami_paradigm_toast.png"))


def render_codex(od, icdir, shot, ptext):
    img = M.backdrop(shot, blur=4, dim=210)
    d = ImageDraw.Draw(img, "RGBA")
    byn = {r["n"]: r for r in ptext}
    text(d, (40, 26), "COLLAPSE PARADIGM", F(CJK, 11), (200, 190, 225, 200))
    text(d, (40, 42), "坍缩范式", F(CJK_B, 26), INK)
    text(d, (170, 52), "已记录 3 / 9", F(CJK, 13), (210, 205, 225, 220))
    d.line([(P(40), P(84)), (P(W - 40), P(84))], fill=(255, 255, 255, 60), width=P(1))
    got = {"chaos_2": "deep", "chaos_4": "normal", "chaos_8": "normal"}
    cw, ch, gx, gy = 392, 188, 16, 14
    for k, (pid, n, eff) in enumerate(PARA):
        col, row = k % 3, k // 3
        x = 40 + col * (cw + gx)
        y = 100 + row * (ch + gy)
        st = got.get(pid)
        hidden = pid == "chaos_9" and st is None
        # 卡底：深色 + 左侧 PRTS 紫图标块
        d.rectangle([P(x), P(y), P(x + cw), P(y + ch)], fill=(16, 12, 24, 225), outline=(255, 255, 255, 40), width=P(1))
        tile = (146, 102, 178, 255) if st else (70, 58, 84, 255)
        d.rectangle([P(x), P(y), P(x + 104), P(y + ch)], fill=tile)
        if not hidden:
            ic = icon(icdir, n, 92, 1.0 if st else 0.35)
            img.alpha_composite(ic, (P(x + 52 - ic.width / S / 2), P(y + 48 - ic.height / S / 2 + 20)))
        else:
            text(d, (x + 52, y + 66), "?", F(CJK_B, 40), (220, 210, 235, 160), "ma")
        r = byn.get(n, {})
        names = [s.replace("{{污染|", "").replace("}}", "") for s in r.get("names", ["", ""])]
        tx = x + 118
        if hidden:
            text(d, (tx, y + 16), "未记录", F(CJK_B, 18), (170, 165, 185, 230))
            text(d, (tx, y + 46), "这类坍缩范式在触发之前不会被记录。", F(CJK, 12), (170, 165, 185, 220))
            continue
        nm_col = INK if st else (170, 165, 185, 230)
        text(d, (tx, y + 12), names[0], F(CJK_B, 19), nm_col)
        nx = tx + tw(d, names[0], F(CJK_B, 19)) + 8
        if st == "deep":
            pill(d, nx, y + 14, "加深 · " + names[1], F(CJK_B, 11), bg=(190, 165, 225, 170))
        elif not st:
            pill(d, nx, y + 14, "未获得", F(CJK, 11), bg=(90, 84, 104, 200), fg=(200, 196, 210, 255))
        fl = (r.get("flavor") or [""])[0]
        # 风味文字（PRTS 原文），按宽度折行
        yy = y + 46
        line = ""
        f = F(CJK, 12)
        for ch_ in fl:
            if tw(d, line + ch_, f) > cw - 132:
                text(d, (tx, yy), line, f, (200, 195, 215, 210 if st else 120))
                yy += 18
                line = ""
            line += ch_
        if line:
            text(d, (tx, yy), line, f, (200, 195, 215, 210 if st else 120))
            yy += 18
        d.line([(P(tx), P(y + ch - 52)), (P(x + cw - 14), P(y + ch - 52))], fill=(255, 255, 255, 40), width=P(1))
        e = eff if st != "deep" else {"chaos_2": "场上出现 8 处【国度】，国度上的我方攻击速度 −75%"}.get(pid, eff)
        # 效果按宽度折两行
        f2 = F(CJK_B, 12)
        lines, cur = [], ""
        for ch_ in e:
            if tw(d, cur + ch_, f2) > cw - 132:
                lines.append(cur)
                cur = ""
            cur += ch_
        lines.append(cur)
        for i, ln in enumerate(lines[:2]):
            text(d, (tx, y + ch - 44 + i * 18), ln, f2, INK if st else (150, 146, 165, 230))
    M.save(img, os.path.join(od, "sami_paradigm_codex.png"))


if __name__ == "__main__":
    od, icdir, shot, tj = sys.argv[1:5]
    os.makedirs(od, exist_ok=True)
    ptext = json.load(open(tj, encoding="utf-8"))
    render_toast(od, icdir, shot)
    render_codex(od, icdir, shot, ptext)

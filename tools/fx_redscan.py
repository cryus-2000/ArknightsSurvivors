# 第 4 项清单：干员特效和敌方红系（敌弹 0°、危险色 342°、暗红、品红）同色系的程度
# 帧条（像素占比）+ 运行时代码里的颜色字面量（红系占比）+ 干员签名色
import os, re, glob, colorsys, json
import numpy as np
from PIL import Image
G = 'game'
PFX = {"an": "angelina", "ey": "eyjafjalla", "ex": "exusiai", "gl": "gladiia", "ir": "irene", "ka": "kaltsit", "lg": "logos", "lm": "lumen",
       "lp": "lappland", "sa": "saria", "sk": "skalter", "su": "specter_unchained", "sz": "suzuran", "ul": "ulpianus", "wd": "wisadel",
       "hsg": "hoshiguma", "mz": "mizuki", "sg": "siege", "tx": "texas"}
GDF = {"angelina": ["fx_pxplane_ang.gd", "seg_angelina.gd"], "eyjafjalla": ["fx_pxplane_ey.gd", "seg_eyjafjalla.gd"], "exusiai": ["fx_pxplane_exu.gd", "seg_exusiai.gd"],
       "gladiia": ["fx_pxplane_gl.gd", "seg_gladiia.gd"], "irene": ["fx_pxplane_ir.gd", "seg_irene.gd"], "kaltsit": ["fx_pxplane_kal.gd"], "logos": ["fx_pxplane_lg.gd", "seg_logos.gd"],
       "lumen": ["fx_pxplane_lm.gd", "seg_lumen.gd"], "lappland": ["fx_pxplane_lp.gd", "seg_lappland.gd"], "saria": ["fx_pxplane_sa.gd", "seg_saria.gd"],
       "skalter": ["fx_pxplane_sk.gd", "seg_skalter.gd"], "specter_unchained": ["fx_pxplane_su.gd", "seg_specter.gd"], "suzuran": ["fx_pxplane_sz.gd", "seg_suzuran.gd"],
       "ulpianus": ["fx_pxplane_ul.gd", "seg_ulpianus.gd"], "wisadel": ["fx_pxplane_wd.gd", "seg_wisadel.gd"], "hoshiguma": ["fx_pxplane_hsg.gd", "seg_hoshiguma.gd"],
       "mizuki": ["fx_pxplane_mz.gd", "seg_mizuki.gd"], "siege": ["fx_pxplane_sg.gd", "seg_siege.gd"], "texas": ["fx_pxplane_tx.gd", "seg_texas.gd"],
       "skadi": ["seg_skadi.gd"], "ling": ["seg_ling.gd"]}


def hue_cls(r, g, b):
    m = max(r, g, b)
    if m <= 0:
        return None
    h, s, v = colorsys.rgb_to_hsv(r / m, g / m, b / m)
    if s < 0.45:
        return None
    hd = h * 360
    if hd >= 345 or hd < 18:
        return 'red'
    if 290 <= hd < 345:
        return 'mag'
    return 'other'


def png_frac(files):
    tot = red = mag = 0.0
    for f in files:
        a = np.asarray(Image.open(f).convert('RGBA')).astype(np.float32) / 255.0
        al = a[..., 3]; m = al > 0.2
        if not m.any():
            continue
        rgb = a[..., :3][m]; w = al[m]
        mx = rgb.max(1); mn = rgb.min(1); s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
        r, g, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]; d = np.maximum(mx - mn, 1e-6)
        h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
        sat = (s > 0.45) & (mx > 0.3)
        tot += float(w.sum())
        red += float((w * (sat & ((h >= 345) | (h < 18)))).sum())
        mag += float((w * (sat & (h >= 290) & (h < 345))).sum())
    return (red / tot, mag / tot) if tot else (0, 0)


def gd_frac(files):
    n = red = mag = 0
    for fn in files:
        for root in ['scripts/render', 'scripts/characters/blocks']:
            p = os.path.join(G, root, fn)
            if not os.path.exists(p):
                continue
            src = open(p, encoding='utf-8').read()
            for mo in re.finditer(r'Color\("#([0-9a-fA-F]{6})', src):
                hx = mo.group(1); c = hue_cls(int(hx[0:2], 16) / 255, int(hx[2:4], 16) / 255, int(hx[4:6], 16) / 255)
                if c:
                    n += 1; red += c == 'red'; mag += c == 'mag'
            for mo in re.finditer(r'Color\(([-0-9.]+),\s*([-0-9.]+),\s*([-0-9.]+)', src):
                try:
                    c = hue_cls(float(mo.group(1)), float(mo.group(2)), float(mo.group(3)))
                except ValueError:
                    continue
                if c:
                    n += 1; red += c == 'red'; mag += c == 'mag'
    return (red / n, mag / n, n) if n else (0, 0, 0)


groups = {}
for f in glob.glob(G + '/art/fx/pxp/pxp_*.png'):
    k = os.path.basename(f).split('_')[1]
    if k in PFX:
        groups.setdefault(PFX[k], []).append(f)
rows = []
ops = sorted(set(list(groups) + list(GDF) + [os.path.basename(f)[:-5] for f in glob.glob(G + '/data/characters/*.json')]))
for op in ops:
    pr, pm = png_frac(groups.get(op, []))
    gr, gm, gn = gd_frac(GDF.get(op, []))
    cj = os.path.join(G, 'data/characters', op + '.json')
    sig = ''
    if os.path.exists(cj):
        c = json.load(open(cj, encoding='utf-8')).get('col')
        if c:
            m = max(c[:3]); h, s, v = colorsys.rgb_to_hsv(*[x / m for x in c[:3]])
            sig = '%3d°' % round(h * 360)
    rows.append((op, len(groups.get(op, [])), pr, pm, gn, gr, gm, sig))
rows.sort(key=lambda r: -(r[2] + r[3] + 0.5 * (r[5] + r[6])))
print('| 干员 | 帧条数 | 帧条红 | 帧条品红 | 代码色数 | 代码红 | 代码品红 | 签名色相 |')
print('|---|---|---|---|---|---|---|---|')
for r in rows:
    print('| %s | %d | %.0f%% | %.0f%% | %d | %.0f%% | %.0f%% | %s |' % (r[0], r[1], r[2] * 100, r[3] * 100, r[4], r[5] * 100, r[6] * 100, r[7]))

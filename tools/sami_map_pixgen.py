"""萨米地图：用户 11-20 挑定的 pixgen 景物 → game/art/world/sami/（docs/396 §8）

源：F:/ArknightsSurvivors_build/sami-map-art/gen/<tag>/{raw,pix}_<i>.png（pixgen 出图 + 像素化，不进 git）。
编号：总览图上的 1–4 = 文件 i 0–3。
- 族树 2、苔原斑块 4、冰岩 / 焦黑枯树 / 冰晶花簇 / 雪下石块 / 枯灌丛 / 雪堆 3；雪地底砖 2（协调人选，风纹最轻）。
- 地砖：底砖原图 → 64 格亮度场 → 4 个 16 格裁片各自做周期化（Moisan 周期 + 平滑分解），
  再环绕高通（去掉每块一团的低频明暗）、统一均值与幅度 → 每块自身无缝，块间只剩细风纹、看不出格子；按亮度分位映射到 SHADE + SNOWG 五档。
- 地形块：雪堆 3、苔原 4（提亮）、雪堆 4 三种，128 格横排（程序冰湖在游戏里像深色污渍，已换掉）。
"""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
import sami_map_art as S

G = r"F:/ArknightsSurvivors_build/sami-map-art/gen"
OUT = os.path.join(os.path.dirname(__file__), "..", "game", "art", "world", "sami")
PICK = {  # 目标贴图名: (tag, 文件序号)
    "prop_sami_tree": ("sami_tree", 1),
    "prop_sami_icerock": ("sami_rock", 2),
    "prop_sami_deadtree": ("sami_deadtree", 2),
    "sami_iceflower": ("sami_icecrystal", 2),
    "sami_stones": ("sami_stones", 2),
    "sami_shrub": ("sami_shrub", 2),
    # 11-20 第二轮（协调人代选）：远雾 2、近雪线 4、远山剪影 2、山脊景物 2；像素化见 docs/396 §9（雾双向无缝、雪线 / 剪影横向无缝）
    "terrain_sami_ridge": ("sami_ridge", 1),
    "sami_fogfar": ("sami_fogfar", 1),
    "sami_fognear": ("sami_fognear", 3),
    "sami_ridgesil": ("sami_ridgesil", 1),
}


def periodic(u):
    """Moisan 周期分量：去掉边界不连续，留下可平铺的部分"""
    h, w = u.shape
    v = np.zeros_like(u)
    v[0, :] += u[-1, :] - u[0, :]
    v[-1, :] += u[0, :] - u[-1, :]
    v[:, 0] += u[:, -1] - u[:, 0]
    v[:, -1] += u[:, 0] - u[:, -1]
    q = np.arange(h).reshape(-1, 1)
    r = np.arange(w).reshape(1, -1)
    den = 2 * np.cos(2 * np.pi * q / h) + 2 * np.cos(2 * np.pi * r / w) - 4
    den[0, 0] = 1
    s = np.fft.fft2(v) / den
    s[0, 0] = 0
    return u - np.real(np.fft.ifft2(s))


def tiles():
    im = np.array(Image.open(os.path.join(G, "sami_snowtile", "raw_1.png")).convert("RGB")).astype(float)
    h, w, _ = im.shape
    s = min(h, w)
    im = im[(h - s) // 2:(h - s) // 2 + s, (w - s) // 2:(w - s) // 2 + s]
    lu = im @ np.array([0.299, 0.587, 0.114])
    n = 64
    e = np.linspace(0, s, n + 1).astype(int)
    L = np.array([[lu[e[y]:e[y + 1], e[x]:e[x + 1]].mean() for x in range(n)] for y in range(n)])
    crops = [periodic(L[y:y + 16, x:x + 16]) for x, y in [(0, 0), (24, 8), (40, 40), (8, 44)]]
    # 环绕高通：去掉每块一团的低频明暗（铺开会成 32 px 格子），只留细风纹；各块统一均值与幅度
    f = np.fft.fftfreq(16).reshape(-1, 1) ** 2 + np.fft.fftfreq(16).reshape(1, -1) ** 2
    hp = 1 - np.exp(-f / (2 * 0.09 ** 2))
    vs = []
    for c in crops:
        v = np.real(np.fft.ifft2(np.fft.fft2(c) * hp))
        vs.append(v / (v.std() + 1e-6))
    allv = np.concatenate([v.ravel() for v in vs])
    q = np.quantile(allv, [0.015, 0.2, 0.8, 0.975])   # 中档占六成、暗点极少：低对比、不抢弹幕
    ramp = np.array([S.SHADE] + S.SNOWG, np.uint8)
    strip = np.zeros((16, 64, 4), np.uint8)
    for i, v in enumerate(vs):
        strip[:, i * 16:(i + 1) * 16, :3] = ramp[np.digitize(v, q)]
    strip[..., 3] = 255
    return strip


def brighten_tundra(a, v_mul=1.45, s_mul=1.35):
    """苔原提亮（11-20 用户：保留苔绿褐、不像污渍）：只动有色相的苔 / 土像素（饱和度 > 0.12），
    提亮度 + 提饱和抵消引擎去饱和 0.55；雪边不动"""
    rgb = a[..., :3].astype(float) / 255
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    m = (a[..., 3] > 0) & (sat > 0.12)
    gray = rgb.mean(-1, keepdims=True)
    out = gray + (rgb - gray) * s_mul
    out = out * v_mul
    out = np.clip(out, 0, 0.78)
    a = a.copy()
    a[m, :3] = (out[m] * 255).astype(np.uint8)
    return a


def patches():
    drift = np.array(Image.open(os.path.join(G, "sami_drift", "pix_2.png")).convert("RGBA"))
    tundra = brighten_tundra(np.array(Image.open(os.path.join(G, "sami_tundra", "pix_3.png")).convert("RGBA")))
    drift2 = np.array(Image.open(os.path.join(G, "sami_drift", "pix_3.png")).convert("RGBA"))   # 雪堆候选 4 补第三种（程序冰湖在游戏里像深色污渍，11-20 换掉）
    return np.concatenate([drift, tundra, drift2], axis=1)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (tag, i) in PICK.items():
        Image.open(os.path.join(G, tag, "pix_%d.png" % i)).convert("RGBA").save(os.path.join(OUT, name + ".png"))
    Image.fromarray(tiles(), "RGBA").save(os.path.join(OUT, "sami_tiles.png"))
    Image.fromarray(patches(), "RGBA").save(os.path.join(OUT, "sami_patches.png"))
    print("ok ->", os.path.abspath(OUT))


if __name__ == "__main__":
    main()

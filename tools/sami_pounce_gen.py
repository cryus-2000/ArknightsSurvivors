# -*- coding: utf-8 -*-
"""王者友伴（路加召来的狮子）扑出去的帧条（docs/448 §10.9；用户 12-25「狮子召唤出来现在没有前扑之类的动作」）。

原作这只只有 待机 / 走 / 咬 / 死 四条，没有扑。这里用原作的骨骼摆：伏低 = 死亡动作里身子刚沉下去那几帧，蹬地、腾空 = 跑步的几个相位加上整只身体抬头 / 低头，
落地 = 咬的那一下。渲染、调色板、像素化、描边全走 spine_px_enemy / spine_px，和现有的 e_sami_hound 同一套尺度。

输出 game/themes/sami/fx/twin/pounce.png（1 纹素 = 2 世界像素）：上一行 = 帧，下一行 = 同一帧的平涂剪影（从影子里冒出来、散回去用，白色，游戏里上色）。
格宽、格高、脚底原点打印出来，抄进 mech_fx.gd 的 LEO_*。

    py -3.12 tools/sami_pounce_gen.py [--preview 图片路径]
原作骨骼读 build/prts_ref/_raw/sami_hound/（tools/prts_spine.py 的目录，不入库）。
"""
import argparse, glob, json, os, shutil, subprocess, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spine_px_enemy as P

OUT = os.path.join(P.ROOT, "game", "themes", "sami", "fx", "twin", "pounce.png")
D, M, A = "Die", "Move", "Attack"
POSES = [   # (原作哪条, 取样时刻, 整只身体转几度：正 = 抬头)
    (D, .46, 0), (D, .50, 0), (D, .53, 0),              # 0–2 伏低、蓄着
    (M, .334, 18), (M, 0.0, 16),                         # 3–4 扬身、蹬地
    (M, .042, 10), (M, .083, 4),                         # 5–6 腾空伸展
    (M, .125, -6), (M, .167, -16),                       # 7–8 低头、亮爪
    (M, .208, -12),                                      # 9 前爪落地
    (A, .583, 0), (A, .666, 0), (A, .833, 0),            # 10–12 按住、咬、收
]


def frames():
    P.SUFFIX = "_pounce"
    k = "sami_hound" + P.SUFFIX
    act = {"anim": "Idle", "n": len(POSES), "dur": 1.0, "times": [0.0] * len(POSES), "loop": False}
    e = dict(P.ENEMIES["hound"], acts={"idle": P.ENEMIES["hound"]["acts"]["idle"], "pounce": act})
    P.write_cfg("hound", e)
    f = os.path.join(P.CFG, k + "_px.json")
    c = json.load(open(f, encoding="utf-8"))
    pn = c["actions"]["pounce"]
    del pn["sample"]
    pn["durations"] = [0.1] * len(POSES)
    pn["poses"] = [dict({"anim": a, "t": t}, **({"rot": {"Bone": r}} if r else {})) for a, t, r in POSES]
    pn["body"] = {"hip": "C_Body5", "root": "Bone"}
    json.dump(c, open(f, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    try:
        r = subprocess.run([sys.executable, os.path.join(P.ROOT, "tools", "spine_px.py"), k], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            sys.exit("渲染失败\n" + r.stdout[-1500:] + r.stderr[-1500:])
    finally:
        for q in glob.glob(os.path.join(P.CFG, k + "*.json")):
            os.remove(q)
    work = os.path.join(P.COMMON, "build", "spine_px", k)
    im = Image.open(os.path.join(work, "strips", "e_%s_pounce@1x.png" % k)).convert("RGBA")
    shutil.rmtree(work, ignore_errors=True)
    s1 = e["canvas"] // 2
    pad = (e["canvas"] - 128) // 2
    return [im.crop((s1 * i, 0, s1 * (i + 1), s1)) for i in range(im.width // s1)], ((64 + pad) // 2, (120 + pad) // 2)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--preview", help="另存一张放大 4 倍、灰底的")
    a = ap.parse_args()
    fr, (ox, oy) = frames()
    assert len(fr) == len(POSES), len(fr)
    bb = [f.getbbox() for f in fr]
    x0, y0, x1, y1 = min(b[0] for b in bb) - 1, min(b[1] for b in bb) - 1, max(b[2] for b in bb) + 1, max(b[3] for b in bb) + 1
    w, h = x1 - x0, y1 - y0
    o = Image.new("RGBA", (w * len(fr), h * 2))
    for i, f in enumerate(fr):
        q = f.crop((x0, y0, x1, y1))
        o.paste(q, (w * i, 0))
        o.paste(Image.merge("RGBA", [Image.new("L", q.size, 255)] * 3 + [q.getchannel("A")]), (w * i, h))
    o.save(OUT, optimize=True)
    print("pounce.png %d×%d，%d 帧；格 %d×%d，脚底原点 (%d, %d)，颜色 %d" % (o.width, o.height, len(fr), w, h, ox - x0, oy - y0, len(o.getcolors(9999) or [])))
    if a.preview:
        n = 7
        pv = Image.new("RGBA", (w * n, h * ((len(fr) + n - 1) // n)), (150, 156, 164, 255))
        for i, f in enumerate(fr):
            pv.alpha_composite(f.crop((x0, y0, x1, y1)), (w * (i % n), h * (i // n)))
        pv.resize((pv.width * 4, pv.height * 4), Image.NEAREST).save(a.preview)


if __name__ == "__main__":
    main()

# -*- coding: utf-8 -*-
"""木裂身上的黑裂痕（docs/448 §13.3：自我泯灭、霜息时亮起来，过一次卡点更深一档）。

本体图不改：把裂纹用洋红画在原作各部件的贴图上，照 spine_px_enemy / spine_px_pose 原样再渲一遍，只抠出洋红像素的位置，
存成 game/themes/sami/data/lead_cracks.json：帧条键 → 每帧一串 [x, y, 长]（1 倍像素，相对脚底锚点，横着连在一起的并成一段）。
画面 themes/sami/mech/lead_canon.gd 照着点亮。重出了帧条就要重跑：

    py -3.12 tools/spine_px_crack.py        # 两组并行，约 1 分钟
"""
import json, os, shutil, subprocess, sys, tempfile
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spine_px_enemy as P
import spine_px_pose as Q

MG = "#ff00ff"
# 部件 → 折线（部件贴图自己的像素坐标）
LINES = {
    "F_Body": [[(8, 30), (16, 38), (13, 48), (22, 56), (19, 70)], [(16, 38), (27, 33)], [(49, 32), (42, 43), (47, 54), (40, 68)]],
    "F_L_Cape": [[(64, 18), (56, 38), (66, 56), (52, 74), (60, 94), (48, 114)], [(66, 56), (82, 66)], [(52, 74), (34, 82)]],
    "F_R_Cape": [[(20, 16), (27, 38), (15, 56), (29, 76), (23, 98), (35, 120)], [(29, 76), (48, 86)]],
    "F_Cape": [[(12, 30), (22, 42), (15, 56)], [(22, 42), (38, 46)]],
    "F_L_Arm": [[(6, 14), (20, 20), (30, 12), (46, 22)]],
    "F_R_Arm": [[(9, 5), (17, 17), (10, 28), (19, 39)]],
    "F_L_Thigh": [[(5, 18), (20, 13), (31, 25), (49, 19)]],
    "F_R_Thigh": [[(9, 5), (19, 20), (10, 33), (19, 50)]],
    "F_Tail": [[(52, 10), (43, 34), (58, 54), (40, 72), (52, 96)], [(43, 34), (26, 48)], [(58, 54), (76, 64)]],
    "F_Face": [[(45, 16), (38, 30), (45, 42), (38, 56)]],
}
OUT = os.path.join(P.ROOT, "game", "themes", "sami", "data", "lead_cracks.json")


def part(which, dst):
    e = dict(P.ENEMIES["lead"])
    e["detail"] = e["detail"] + [{"r": r, "lines": q, "c": MG, "w": 5} for r, q in LINES.items()]
    e["keep"] = e["keep"] + [MG, "#b010b0", "#802080"]
    P.ENEMIES["lead"] = e
    if which == "pose":
        Q.render("lead", Q.POSES["lead"], dst)
        return
    P.SUFFIX, P.DST, P.CMP1X = "_crk", dst, os.path.join(dst, "1x")
    P.write_cfg("lead", e)
    try:
        r = subprocess.run([sys.executable, os.path.join(P.ROOT, "tools", "spine_px.py"), "sami_lead_crk"], capture_output=True, text=True, encoding="utf-8", errors="replace")
        assert r.returncode == 0, r.stdout[-1500:] + r.stderr[-1500:]
        P.finish("lead", e)
    finally:
        for f in ("sami_lead_crk.json", "sami_lead_crk_px.json", "sami_lead_crk.src.json"):
            if os.path.exists(os.path.join(P.CFG, f)):
                os.remove(os.path.join(P.CFG, f))
        shutil.rmtree(os.path.join(P.COMMON, "build", "spine_px", "sami_lead_crk"), ignore_errors=True)


def main():
    if len(sys.argv) > 2:
        return part(sys.argv[1], sys.argv[2])
    tmp = tempfile.mkdtemp(prefix="crack_")
    try:
        ps = [subprocess.Popen([sys.executable, "-X", "utf8", os.path.abspath(__file__), w, tmp]) for w in ("base", "pose")]
        assert [p.wait() for p in ps] == [0, 0]
        spec = json.load(open(os.path.join(P.ROOT, "game", "themes", "sami", "data", "enemy_pixels.json"), encoding="utf-8"))
        out = {}
        for name in list(P.ENEMIES["lead"]["acts"]) + list(Q.POSES["lead"]):
            if name == "death":
                continue
            key = "e_sami_lead" + ("" if name == "idle" else "_" + name)
            f = key if name in Q.POSES["lead"] else key.replace("lead", "lead_crk", 1)
            im = Image.open(os.path.join(tmp, f + "@2x.png")).convert("RGBA")
            real = Image.open(os.path.join(P.ROOT, "game", "art", "enemies", "sami", key + "@2x.png"))
            assert im.size == real.size, (key, im.size, real.size, "帧条重出过？两边要同一版")
            sp = spec[key]
            w, h = sp["frame_size"]
            ax, ay = round(sp["anchor"][0] * w / 2), round(sp["anchor"][1] * h / 2)
            px, fr = im.load(), []
            for i in range(sp["frames"]):
                runs = []
                for y in range(h // 2):
                    x = 0
                    while x < w // 2:
                        n = 0
                        while x + n < w // 2:
                            r, g, b, a = px[i * w + (x + n) * 2, y * 2]
                            if a < 128 or r < 70 or b < 70 or r < g * 1.5 or b < g * 1.5:
                                break
                            n += 1
                        if n:
                            runs.append([x - ax, y - ay, n])
                        x += n + 1
                fr.append(runs)
            out[key] = fr
            print(key, [sum(r[2] for r in q) for q in fr], flush=True)
        open(OUT, "w", encoding="utf-8", newline="\n").write(json.dumps(out, separators=(",", ":")) + "\n")
        print(OUT, os.path.getsize(OUT))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()

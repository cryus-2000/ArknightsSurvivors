"""危机合约徽记贴图出图（用户 12-06 定：代号字标改白色）：L1 错位纵深（contract_emblem_v5.py）原样，
280 档的字标（「潮汐」行动 / 「雪境」行动、左侧 #1、TIDEWATER / SNOWBOUND）改用界面主白 #EEEEF0（contract_ui.WHITE，不用刺眼的纯白），
右侧小红字 #1 保留合约红；徽记图形本身（含淡色错位层）仍是主题色。88 / 52 档只有字形，与 v5 相同。
12-15 用户定（经 Codex，art/incoming/cc_tidewater_v34_1215/HANDOFF.md）：水月 #1「潮汐行动」换新版潮汐钟水母徽记。deep 三档改为直接读
定稿源 art/source/contract/emblem_deep_tidewater_v34_<档>.png（280 档已含原字标与编号），不再由 v5 字形生成；萨米仍按 v5 生成。

  python tools/imagegen/contract_emblem_white.py            # 写 game/art/ui/contract/emblem_<deep|sami>_<280|88|52>.png
  python tools/imagegen/contract_emblem_white.py --check    # 只比对，不写
"""
import sys, os
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import contract_emblem_v3 as V3
import contract_emblem_v5 as V5
from contract_emblem_v2 import Canvas, THEMES, CELLS

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "art", "ui", "contract")
UI_WHITE = (238, 238, 240)
KEYS = {"deep": ("deep_sea", V5.deep(1)), "sami": ("sami", V5.sami(1))}
SRC = {"deep": os.path.join(ROOT, "art", "source", "contract", "emblem_deep_tidewater_v34_%d.png")}   # 定稿源（独立于输出，不拿目标图比自身）


def render(key, sz):
    if key in SRC:
        return Image.open(SRC[key] % sz).convert("RGBA")
    tid, g = KEYS[key]
    th = THEMES[tid]
    L = V5.Layers(CELLS[sz])
    V3.lockup(L.cv, th, lambda cv, box, detail: g(L, box, detail), sz)
    im = np.asarray(L.image(th["acc"])).copy()
    if sz == 280:
        # 只画字标（不画字形）的一张画布：它的主题色层就是要改白的格
        t = Canvas(CELLS[sz])
        V3.lockup(t, th, lambda cv, box, detail: None, sz)
        a = np.asarray(t.acc.resize((t.n, t.n), Image.BOX)) >= 128
        r = np.asarray(t.red.resize((t.n, t.n), Image.BOX)) >= 128
        m = a & ~r & (im[..., :3] == np.array(th["acc"], np.uint8)).all(-1)
        im[m] = (*UI_WHITE, 255)
    return Image.fromarray(im, "RGBA")


if __name__ == "__main__":
    check = "--check" in sys.argv
    for key in KEYS:
        for sz in (280, 88, 52):
            im = render(key, sz)
            p = os.path.join(OUT, "emblem_%s_%d.png" % (key, sz))
            old = np.asarray(Image.open(p).convert("RGBA"))
            diff = int((old != np.asarray(im)).any(-1).sum())
            print(key, sz, "diff cells", diff)
            if not check:
                im.save(p)

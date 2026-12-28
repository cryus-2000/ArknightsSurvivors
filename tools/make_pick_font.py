"""切换主题页写主题名用的重字体小子集：game/fonts/ui_heavy_pick.ttf（12-28）。
整份 ui_heavy.ttf 不进发行包（release_slim.OPTIONAL_FONTS），切换主题页原来直接读它，包里读不到、一画字就崩。
这里只留各主题名用到的字 + 英文数字，几 KB。加了新主题、改了主题名要重跑；缺字时 release_slim.check_pick_font 会报。
用法：py -3.12 -X utf8 tools/make_pick_font.py"""
import glob, json, os
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SRC = os.path.join(ROOT, "game", "fonts", "ui_heavy.ttf")
OUT = os.path.join(ROOT, "game", "fonts", "ui_heavy_pick.ttf")


def chars():
    s = set("田囗") | {chr(c) for c in range(0x20, 0x7F)}   # 田囗：FreeType 自动微调量笔画用（release_slim.AUTOHINT_CHARS）
    for p in glob.glob(os.path.join(ROOT, "game", "themes", "*", "theme.json")):
        s |= set(str(json.load(open(p, encoding="utf-8")).get("name", "")))
    return s


if __name__ == "__main__":
    f = TTFont(SRC)
    o = subset.Options()
    o.layout_features = ["kern"]
    o.name_IDs = ["*"]
    o.notdef_outline = True
    o.hinting = False
    q = subset.Subsetter(o)
    q.populate(unicodes=[ord(c) for c in chars()])
    q.subset(f)
    f.save(OUT)
    print(OUT, os.path.getsize(OUT), "字节", len(TTFont(OUT).getBestCmap()), "字")

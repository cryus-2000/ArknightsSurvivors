# -*- coding: utf-8 -*-
"""生成 game/fonts/ui_fallback.otf（界面与美术 2026-10-01）：ui.ttf（Noto Sans CJK SC 子集）缺的字的回退字体。
扫发行包运行时文本（release_slim.runtime_text：全部 .gd / JSON / 场景 / 工程文件）里 ui.ttf 没有的字，从 Noto Sans SC Bold（OFL，与 ui.ttf 同族同字重）只取这些字形；
另补全套 A–Z 圈字（手柄提示 Ⓐ Ⓑ Ⓧ Ⓨ）。settings.gd 启动时挂到 ui.ttf 的 fallbacks 上——网页版没有系统字体可回退。
英文译文用到的字母也收（docs/276 §16.9：Ægir、Wiš'adel）；源字体没有的 š 用它自己的 s 加 ě 的小勾拼（MADE）。
代码里带假名、谚文的行整行不收：那些字由 l10n/ui_ja.otf、ui_ko.otf 画，收进来会排在它们前面，「込」「後」这些字就换成简体字形了。字体里原来有的字都留着。
新文案用到生僻字后重跑一次（check.py release_slim 会报「ui.ttf 与 ui_fallback.otf 都没有的字」）：python tools/make_ui_fallback.py [Noto Sans SC Bold 路径]
"""
import csv, glob, os, re, sys, unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = "C:/Windows/Fonts/Noto Sans SC Bold (TrueType).otf"
OUT = os.path.join(ROOT, "game", "fonts", "ui_fallback.otf")
MADE = {"š": "sě", "Š": "SĚ"}   # 源字体没有的字母：前一个字的轮廓 + 后一个字头上的小勾


def en_text(game=os.path.join(ROOT, "game")):
    """英文译文用到的非 ASCII 字符（各 CSV 的 en 列）"""
    chars = set()
    for p in glob.glob(os.path.join(game, "l10n", "*.csv")):
        for r in csv.DictReader(open(p, encoding="utf-8")):
            chars |= set(r.get("en") or "")
    return {c for c in chars if ord(c) > 0x7F and not c.isspace() and unicodedata.category(c) != "Cf"}


def zh_text(game=os.path.join(ROOT, "game")):
    """发行包运行时文本用到的字，不算日文、韩文：.gd 按行去掉带假名、谚文的（「後」「場合」这种没有假名的词和别的日文词写在同一行），JSON 按句去掉"""
    import release_slim
    jk = re.compile("[ぁ-ゖァ-ヺ가-힣]")
    gds, _, _ = release_slim._runtime_files(game)
    code = set()    # 整份代码里的字符串
    lits = []       # 去掉那些行以后的
    for p in gds:
        txt = open(p, encoding="utf-8").read()
        code |= set(release_slim.gd_split(txt)[0])
        lits += release_slim.gd_split("\n".join(x for x in txt.splitlines() if not jk.search(x)))[0]
    lits += [s for s in release_slim.runtime_text(game)[0] if s not in code and not jk.search(s)]   # JSON、场景、工程文件
    return {c for s in lits for c in s}


def missing(game=os.path.join(ROOT, "game")):
    """英文译文里 ui.ttf 子集和 ui_fallback.otf 都没有的字（空 = 网页版不会出方框；release_slim 快检也调）"""
    from fontTools.ttLib import TTFont
    import release_slim
    ui = os.path.join(game, "fonts", "ui.ttf")
    have = {chr(c) for c in TTFont(ui).getBestCmap()} & release_slim.font_chars(game, ui)
    have |= {chr(c) for c in TTFont(os.path.join(game, "fonts", release_slim.FALLBACK_FONT)).getBestCmap()}
    return sorted(c for c in en_text(game) if c not in have and c not in release_slim.FONT_GAP_OK)


def _add_made(font, src, chars):
    """把 chars（MADE 里的字母）拼出来接在 font 的字形表末尾：字母的轮廓、字宽、提示，加上另一个字头上的小勾，小勾对齐到字母的中线"""
    from fontTools import subset
    from fontTools.pens.boundsPen import BoundsPen
    from fontTools.pens.recordingPen import RecordingPen
    from fontTools.pens.t2CharStringPen import T2CharStringPen
    from fontTools.pens.transformPen import TransformPen
    from fontTools.ttLib import TTFont
    if not chars:
        return
    opt = subset.Options()
    opt.desubroutinize = True   # 子程序展开，才看得到提示
    flat = TTFont(src)
    s = subset.Subsetter(opt)
    s.populate(text="".join(MADE[c] for c in chars))
    s.subset(flat)
    gs, cmap = flat.getGlyphSet(), flat.getBestCmap()
    cff = font["CFF "].cff
    top = cff.topDictIndex[0]
    cs = top.CharStrings

    def mid(ops):   # 左右边的中线
        p = BoundsPen(None)
        for op, a in ops:
            getattr(p, op)(*a)
        return (p.bounds[0] + p.bounds[2]) / 2, p.bounds[3]

    def prog(ch):
        t = flat["CFF "].cff.topDictIndex[0].CharStrings[cmap[ord(ch)]]
        t.decompile()
        return t.program

    for c in chars:
        base, donor = MADE[c]
        letter, other = RecordingPen(), RecordingPen()
        gs[cmap[ord(base)]].draw(letter)
        gs[cmap[ord(donor)]].draw(other)
        at = [i for i, x in enumerate(other.value) if x[0] == "moveTo"] + [len(other.value)]
        hook = max((other.value[i:j] for i, j in zip(at, at[1:])), key=lambda ops: mid(ops)[1])   # 小勾 = 最高的那一圈
        pen = T2CharStringPen(None, None)
        letter.replay(pen)
        move = TransformPen(pen, (1, 0, 0, 1, round(mid(letter.value)[0] - mid(hook)[0]), 0))
        for op, a in hook:
            getattr(move, op)(*a)
        # 提示照抄字母的（没有提示，小字号会比旁边的字母糊），横的再加小勾那一条：存的是和前一条的差
        head, dh = prog(base), prog(donor)
        i, dh = head.index("hstem"), dh[1:dh.index("hstem")]   # 第一个数是字宽
        g = font.getBestCmap()[ord(base)]
        fd = top.FDSelect[font.getGlyphID(g)]
        t = pen.getCharString(top.FDArray[fd].Private, cff.GlobalSubrs)
        t.program = head[:i] + [sum(dh) - dh[-1] - sum(head[1:i]), dh[-1]] + head[i:head.index("vstem") + 1] + t.program
        name = next(n for n in ("cid%05d" % k for k in range(65000, 65535)) if n not in cs.charStrings)
        cs.charStringsIndex.append(t)
        cs.charStrings[name] = len(cs.charStringsIndex) - 1
        top.charset.append(name)
        top.FDSelect.append(fd)
        font.setGlyphOrder(list(top.charset))
        for tb in ("hmtx", "vmtx"):
            font[tb][name] = font[tb][g]
        for tb in font["cmap"].tables:
            if tb.isUnicode():
                tb.cmap[ord(c)] = name


def main(src=SRC, out=OUT):
    from fontTools.ttLib import TTFont
    from fontTools import subset
    have = TTFont(os.path.join(ROOT, "game", "fonts", "ui.ttf")).getBestCmap()
    font = TTFont(src, recalcTimestamp=False)   # 不写生成时间，重跑一遍文件不变
    src_cmap = font.getBestCmap()
    chars = {chr(c) for c in TTFont(OUT).getBestCmap()} | en_text() | zh_text()   # 运行时文本 11-08 起和 check.py release_slim 的缺字检查同一套
    chars = {c for c in chars if ord(c) > 0x7F and ord(c) not in have}
    made = sorted(c for c in chars if c in MADE and ord(c) not in src_cmap)
    chars = {c for c in chars if ord(c) in src_cmap} | {chr(c) for c in range(0x24B6, 0x24D0) if c in src_cmap}
    _add_made(font, src, made)
    text = "".join(sorted(chars | set(made)))
    opt = subset.Options()
    opt.layout_features = ["*"]
    opt.name_IDs = ["*"]
    opt.name_languages = ["*"]
    opt.notdef_outline = True
    s = subset.Subsetter(opt)
    s.populate(text=text)
    s.subset(font)
    font.save(out)
    print(len(text), "字：", text)
    print("拼出来的：", "".join(made))
    print(out, os.path.getsize(out), "bytes")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    main(*sys.argv[1:3])

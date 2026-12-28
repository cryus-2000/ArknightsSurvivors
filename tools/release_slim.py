# -*- coding: utf-8 -*-
"""发行包瘦身（docs/33 §包体瘦身，用户 2026-10-14 批准；不改画面和声音）。

三件事，导出脚本（export_build.py / export_web.py）共用这里的规则：
1. 审阅用图片不进包：art/incoming 里 Codex 交付审阅用的拼图（contact / compare / art_review / elite_art / *_qa / 返修对照条 …）。
   规则在 REVIEW_ART_GLOBS；Windows 包按它挑要打进 pck 的 PNG，网页包复制美术时按它跳过，两个导出预设的 exclude_filter 也写着同一组规则。
2. 字体按实际用字子集化：只在打包副本里把 fonts/ui.ttf、fonts/serif.ttf 换成子集（仓库里的原字体不动）。
   用字 = game/scripts 的字符串与注释 + game/data 的 JSON + 场景 / project.godot 的全部字符 + ASCII + 原字体里所有非汉字字符（标点、数字、符号、全角）。
   ui_fallback.otf 不动，回退链（settings.gd 挂到 ui.ttf 上）照旧。
3. 测试与工具脚本不进包：两个预设的 exclude_filter 都有 tests/*、tools/*（发布版不读命令行，测试入口不可达，check_release 第 1 项）；
   scripts/ 下只给开发参数用的脚本（DEV_SCRIPTS：自动测试、平衡机器人、录像 / 基准探针）也排除（11-07 docs/285（原 295））。
   前提：包里其余脚本不得 preload 它们（只许开发守卫后的运行时 load()），本脚本 check_dev_scripts 检查。

    python tools/release_slim.py            # 快检项：审阅图规则不误伤运行时引用的贴图、预设与规则一致、扫描到的字全在子集字体里
    python tools/release_slim.py --report   # 另列出：被排除的审阅图、未被引用但保留的 PNG、字体子集前后大小
"""
import argparse, fnmatch, glob, io, json, os, re, sys, unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
INCOMING = os.path.join(ROOT, "art", "incoming")

# 审阅用图片（按文件名，小写，fnmatch）。前五条是原来的 SKIP_WORDS / Web exclude_filter。
# 只用 * 和 ?：同一组规则原样写进导出预设的 exclude_filter，Godot 的 matchn 不认 [0-9] 之类的字符组。
# 新加规则后跑一次本脚本：被排除的图若在运行时文本里能找到名字（含「前缀 + 后缀」「格式串」拼法）就算失败
REVIEW_ART_GLOBS = (
    "*preview*", "*overview*", "*_frames.png", "*reference*", "*_ref.*",
    "*contact*", "*compare*", "*comparison*", "*composite*", "*_qa.*", "*_qa_*",
    "art_review_*", "elite_art_*", "run_rework_*", "idle_pose_*", "facing_*", "*lineup*",
)
# 只在开发 / 测试时用的目录（相对 game/）
DEV_EXCLUDES = ("tests/*", "tools/*")
# 只在开发参数（--autotest / --balance / --motionshot / --outwin / --ultbench …）下加载的脚本（相对 game/）。
# boss_bench.gd 不在内：Boss 演练的成品分队（boss_trial → bench.apply_build）正式包也用；perf_report / frame_rec 也被正式界面 / 启动页调用
DEV_SCRIPTS = (
    "scripts/run/autotest.gd",       # game.gd：OS.is_debug_build() 才 load
    "scripts/core/bot.gd",           # run_setup：Mode.BALANCE（只由 --balance 进）才 load；无敌包 export_web --god 保留
    "scripts/run/auto_play.gd",      # game.gd：Cfg.test_auto()（无敌包）才 load；无敌包保留（docs/335）
    "scripts/core/god_suite.gd",     # 四 Boss 连测，只被 auto_play / title / settings / perf_report 在 Cfg.test_suite() 下 load；无敌包保留
    "scripts/run/motion_shot.gd",    # 以下四个只被 autotest.gd 引用
    "scripts/run/outwin_probe.gd",
    "scripts/run/ult_bench.gd",
    "scripts/screens/ak_mock.gd",
)
SUBSET_FONTS = ("ui.ttf", "serif.ttf", "ui_phone.ttf")   # ui_phone.ttf（11-05 手机字体）字表同 ui.ttf；11-06 起也子集化（docs/285 §2.2：840 KB → 约 300 KB）
# 只在开关打开时才加载、不进发行包的字体（相对 game/）：ui_heavy / ui_regular 是原作式字重（docs/292，ui/font_ark）。
# 11-06 用户定退回旧的全粗体，给羁绊技腾网页包空间；仓库文件先留着，开关缺省 0 时运行时不 load 它们（ui.gd name_font / settings.gd）
OPTIONAL_FONTS = ("fonts/ui_heavy.ttf", "fonts/ui_regular.ttf")
# FreeType 自动微调（serif.ttf 是没有微调指令的 TrueType，Godot 用 FreeType 自动微调）按「标准字」量全字体的笔画宽度：
# 汉字用「田」（缺了退「囗」）。子集里少了它，所有字的微调结果都会变（实测 serif 子集全体像素有差），所以一律保留
AUTOHINT_CHARS = "田囗"
FALLBACK_FONT = "ui_fallback.otf"
# 缺字检查放过的字：Noto Sans SC 也没有、补不进 ui_fallback 的。ə 在 credits.json 的 Freesound 用户名里（原样保留署名）；📝 只在开发校验报错里
FONT_GAP_OK = "ə📝"


def is_review_art(name):
    n = os.path.basename(name).lower()
    return any(fnmatch.fnmatchcase(n, g) for g in REVIEW_ART_GLOBS)


def is_fallback_2x(name, siblings):
    """干员 @2x 回退条（docs/128）：同名 @1x 存在时，render/op_1x 缺省开、游戏读 1x，@2x 只在 op_1x=0 时回退用。
    对外包与网页包不带（Toy 50 MB 上限），对内包保留以便对照。siblings = 同目录文件名集合。
    10-23 用户「选人和图鉴放之前的精细版（@2x）」：界面立绘位（选人 / 图鉴 / 招募卡 / 属性面板，art.gd tex_hi）只用待机条，
    所以名字含 idle 的 @2x 照样进包；其余动作的 @2x 只是 op_1x=0 的回退"""
    n = os.path.basename(name)
    return n.lower().endswith("@2x.png") and (n[:-7] + "@1x.png") in siblings and "idle" not in n.lower()


def preset_excludes():
    """两个导出预设 exclude_filter 里应有的项（art/incoming 前缀 + 开发目录）"""
    return (["art/incoming/" + g for g in REVIEW_ART_GLOBS] + list(DEV_EXCLUDES) + [s + "*" for s in DEV_SCRIPTS]   # * 连 .gd.uid 一起
            + [f + "*" for f in OPTIONAL_FONTS])   # * 连 .import 一起


def check_dev_scripts(game=GAME):
    """DEV_SCRIPTS 不进包：包里其余脚本 / 场景不得 preload 或挂载它们（运行时 load() 须在开发守卫后，check_release 管命令行读法）"""
    errs = []
    dev = set("res://" + s for s in DEV_SCRIPTS)
    for s in DEV_SCRIPTS:
        if not os.path.isfile(os.path.join(game, s)):
            errs.append("DEV_SCRIPTS 里的 %s 不存在（改名了要同步）" % s)
    for root, dirs, files in os.walk(game):
        rel_root = os.path.relpath(root, game).replace("\\", "/")
        if rel_root.split("/")[0] in ("tests", "tools", "addons", ".godot", "build", "bin"):
            dirs[:] = []
            continue
        for f in files:
            if not f.endswith((".gd", ".tscn", ".tres")):
                continue
            rel = (f if rel_root == "." else rel_root + "/" + f)
            if rel in DEV_SCRIPTS:
                continue
            txt = open(os.path.join(root, f), encoding="utf-8", errors="replace").read()
            for d in dev:
                if f.endswith(".gd") and re.search(r'preload\(\s*"%s"' % re.escape(d), txt):
                    errs.append("%s 静态 preload 了开发脚本 %s（发行包不带它，改成开发守卫后的 load()）" % (rel, d))
                elif not f.endswith(".gd") and ('path="%s"' % d) in txt:
                    errs.append("%s 挂载了开发脚本 %s（发行包不带它）" % (rel, d))
    return errs


def check_optional_fonts(game=GAME):
    """OPTIONAL_FONTS 不进包：除了开关后面那几处，别的脚本读它在包里会拿到空字体，一画字游戏就关掉（12-28 切换主题页）。
    切换主题页用的小子集 ui_heavy_pick.ttf 要盖住各主题名（盖不住的字得在 ui_fallback 里）"""
    errs = []
    ok = {"scripts/ui.gd", "scripts/settings.gd", "scripts/core/loc.gd"}   # 前两处由 ui/font_ark 开关守着，loc.gd 先问 exists
    for root, dirs, files in os.walk(game):
        rel_root = os.path.relpath(root, game).replace("\\", "/")
        if rel_root.split("/")[0] in ("tests", "tools", "addons", ".godot", "build", "bin", "art"):
            dirs[:] = []
            continue
        for f in files:
            rel = f if rel_root == "." else rel_root + "/" + f
            if not f.endswith((".gd", ".tscn", ".tres")) or rel in ok:
                continue
            txt = open(os.path.join(root, f), encoding="utf-8", errors="replace").read()
            for o in OPTIONAL_FONTS:
                if '"res://%s"' % o in txt:
                    errs.append("%s 读了不进包的字体 %s" % (rel, o))
    from fontTools.ttLib import TTFont
    pick = os.path.join(game, "fonts", "ui_heavy_pick.ttf")
    if not os.path.isfile(pick):
        return errs + ["缺 fonts/ui_heavy_pick.ttf（tools/make_pick_font.py 生成）"]
    have = set(TTFont(pick).getBestCmap()) | set(TTFont(os.path.join(game, "fonts", FALLBACK_FONT)).getBestCmap())
    import glob as _g
    for p in _g.glob(os.path.join(game, "themes", "*", "theme.json")):
        miss = [c for c in str(json.load(open(p, encoding="utf-8")).get("name", "")) if ord(c) not in have]
        if miss:
            errs.append("主题名缺字 %s（%s）：重跑 tools/make_pick_font.py" % ("".join(miss), os.path.relpath(p, game)))
    return errs


# ---------- 运行时文本 ----------

def gd_split(txt):
    """GDScript 源码拆成（字符串字面量, 注释）两段文本。处理 \"\"\" / ''' 长串与转义"""
    lits, comments = [], []
    i, n = 0, len(txt)
    while i < n:
        c = txt[i]
        if c == "#":
            j = txt.find("\n", i)
            j = n if j < 0 else j
            comments.append(txt[i + 1:j])
            i = j
            continue
        if c in "\"'":
            q = txt[i:i + 3] if txt[i:i + 3] in ('"""', "'''") else c
            j = i + len(q)
            buf = []
            while j < n and txt[j:j + len(q)] != q:
                if txt[j] == "\\" and j + 1 < n:
                    m = re.match(r"u([0-9a-fA-F]{4})|U([0-9a-fA-F]{6})", txt[j + 1:j + 8])
                    if m:
                        buf.append(chr(int(m.group(1) or m.group(2), 16)))
                        j += 1 + len(m.group(0))
                        continue
                    buf.append(txt[j:j + 2])
                    j += 2
                    continue
                buf.append(txt[j])
                j += 1
            lits.append("".join(buf))
            i = j + len(q)
            continue
        i += 1
    return lits, comments


def _json_strings(v, out, docs):
    if isinstance(v, dict):
        for k, x in v.items():
            out.append(k)
            if isinstance(k, str) and k.startswith("_"):   # "_doc" / "_note" 之类设计说明：只算字（余量），不算贴图引用
                _json_strings(x, docs, docs)
            else:
                _json_strings(x, out, docs)
    elif isinstance(v, list):
        for x in v:
            _json_strings(x, out, docs)
    elif isinstance(v, str):
        out.append(v)


def _runtime_files(game):
    skip = ("tests", "tools", "addons", ".godot")   # 不进包 / 不是游戏内容的目录（相对 game/ 的第一级）
    keep = lambda p: os.path.relpath(p, game).replace("\\", "/").split("/")[0] not in skip
    gds = [p for p in glob.glob(os.path.join(game, "scripts", "**", "*.gd"), recursive=True) + glob.glob(os.path.join(game, "themes", "**", "*.gd"), recursive=True) if keep(p)]   # 主题包脚本（机制 / 模块，docs/364、368）的字也进字体子集
    jsons = [p for p in glob.glob(os.path.join(game, "data", "**", "*.json"), recursive=True) if keep(p)]
    jsons += [p for p in glob.glob(os.path.join(game, "themes", "**", "*.json"), recursive=True) if keep(p)]   # 主题包数据（11-18 搬家，docs/367）：字体子集要带上它们的字
    scenes = [p for p in glob.glob(os.path.join(game, "**", "*.tscn"), recursive=True) + glob.glob(os.path.join(game, "**", "*.tres"), recursive=True) if keep(p)]
    return gds, jsons, scenes + [os.path.join(game, "project.godot")]


def runtime_text(game=GAME):
    """返回 (literals, margin)：literals = 运行时可能用到的字符串（.gd 字符串字面量、JSON 的键与值、场景与工程文件全文）；
    margin = 只当字体余量的文本（.gd 注释、JSON 里 _doc 之类说明字段）"""
    gds, jsons, others = _runtime_files(game)
    lits, margin = [], []
    for p in gds:
        a, b = gd_split(open(p, encoding="utf-8").read())
        lits += a
        margin += b
    for p in jsons:
        _json_strings(json.load(open(p, encoding="utf-8")), lits, margin)
    for p in others:
        if os.path.isfile(p):
            lits.append(open(p, encoding="utf-8").read())
    return lits, margin


# ---------- 1. 审阅图 ----------

def art_files(incoming=INCOMING):
    """随包候选：运行时贴图 [(文件名, 路径)]（game/art 索引，docs/189 §6.1）；带前缀的 portraits/ / optical_fx/ 不在内"""
    import asset_paths
    return sorted((n + ".png", p) for n, p in asset_paths.runtime_files().items() if "/" not in n)


_PXP_RAW = re.compile(r"^pxp_([a-z0-9]+_)?raw_")


def is_pxp_raw(name):
    """pixelfx 转平面「旧做法对照」帧条（fx/px_plane = 2，docs/246 §7；只由开发参数打开，正式包缺省 1 且读不到开发参数）：
    pxp_<干员缩写>_raw_*.png / pxp_raw_*.png（docs/285 §2.1，115 张 1.28 MiB）。对外包 / 网页包不带，对内包保留以便对照"""
    return bool(_PXP_RAW.match(os.path.basename(name)))


def prune_game_art(gpath, drop_fallback):
    """导出副本 gpath（= 打包用的 game/）：drop_fallback 时删掉 game/art 里的干员 @2x 回退条（is_fallback_2x）和转平面「旧做法对照」帧条（is_pxp_raw），（对外包 / 网页包），
    再按剩下的文件重写副本里的 art/index.json。返回 (剩余 PNG 列表 [(名字, 路径)], 删掉的字节数)"""
    import asset_index
    art = os.path.join(gpath, "art")
    freed = 0
    if drop_fallback:
        idx, _ = asset_index.build(art)
        for name, rp in idx.items():
            p = os.path.join(art, rp[len("res://art/"):].replace("/", os.sep))
            if os.path.exists(p) and (is_fallback_2x(os.path.basename(p), set(os.listdir(os.path.dirname(p)))) or is_pxp_raw(p)):
                freed += os.path.getsize(p)
                os.remove(p)
                if os.path.exists(p + ".import"):
                    os.remove(p + ".import")
    idx, _ = asset_index.build(art)
    with open(os.path.join(art, "index.json"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(asset_index.dump(idx))
    return sorted((n, os.path.join(art, rp[len("res://art/"):].replace("/", os.sep))) for n, rp in idx.items()), freed


def hidden_ops(gpath):
    """暂不上线的干员 id（scripts/characters/operator_defs.gd 的 HIDDEN，唯一来源；11-25 协调人定：对外 / 对内包都不带，只有调试构建 --allops 看得到）"""
    src = open(os.path.join(gpath, "scripts", "characters", "operator_defs.gd"), encoding="utf-8").read()
    m = re.search(r"^const HIDDEN := \[([^\]]*)\]", src, re.M)
    if not m:
        raise SystemExit("operator_defs.gd 里找不到 const HIDDEN := [...]（改名了要同步 tools/release_slim.hidden_ops）")
    return re.findall(r'"([a-z0-9_]+)"', m.group(1))


# 积木单继承链上的段（op_blocks → seg_ling → seg_gladiia …，docs/319 §16.4）：删了整条链编译不过，先留在包里（11-25 协调人定）
HIDDEN_KEEP_SCRIPTS = ("scripts/characters/blocks/seg_ling.gd",)


def hidden_ops_rx(ids):
    """包里 / 副本里属于暂不上线干员的路径：只认干员目录（art/operators、data/characters、scripts/characters）、
    导入产物 / 翻译行不在这里查；敌人 / Boss 特效里同名的词（phantom 皮肤）不会命中"""
    alt = "|".join(re.escape(i) for i in ids)
    return re.compile(r"(art/operators/(%s)/|data/characters/(%s)\.json|scripts/characters/(.*/)?(op_|seg_)(%s)\.gd|\.godot/imported/op_(%s)_)" % (alt, alt, alt, alt))


def drop_hidden_ops(gpath):
    """导出副本 gpath（= 打包用的 game/）里删掉暂不上线干员（hidden_ops）的整块内容：data/characters/<id>.json、art/operators/<id>/（含 .import）、
    JSON 里 script 字段指向的独立脚本（op_surtr.gd 之类，不在积木链上），以及 l10n/ops.csv 的 op.<id>.* 行。
    要在 prune_game_art 之前调（它按剩下的文件重写副本的 art/index.json）。返回 (id 列表, 删掉的字节数)"""
    import csv, shutil
    ids = hidden_ops(gpath)
    freed = 0

    def rm(p):
        nonlocal freed
        if os.path.isdir(p):
            for dp, _, fs in os.walk(p):
                freed += sum(os.path.getsize(os.path.join(dp, f)) for f in fs)
            shutil.rmtree(p)
        elif os.path.isfile(p):
            freed += os.path.getsize(p)
            os.remove(p)

    # 独立脚本只删「这 6 人专用」的：文件名带他们的 id（op_surtr.gd），且没有任何留下的干员 JSON 用它——
    # 大部分干员（含隐藏的）写的是共用的 data_operator.gd，11-25 第一版误删过它，云端 / 本机冒烟抓到
    chars = os.path.join(gpath, "data", "characters")
    keep_scripts = set()
    for f in os.listdir(chars):
        if f.endswith(".json") and f[:-5] not in ids:
            d = json.load(open(os.path.join(chars, f), encoding="utf-8"))
            keep_scripts.add(str(d.get("script", "")))
    own = hidden_ops_rx(ids)
    for cid in ids:
        jp = os.path.join(chars, cid + ".json")
        if os.path.isfile(jp):
            d = json.load(open(jp, encoding="utf-8"))
            sp = str(d.get("script", ""))
            rel = sp[len("res://"):] if sp.startswith("res://") else ""
            if rel and sp not in keep_scripts and rel not in HIDDEN_KEEP_SCRIPTS and own.search(rel):
                p = os.path.join(gpath, rel.replace("/", os.sep))
                rm(p)
                rm(p + ".uid")
        rm(jp)
        rm(os.path.join(gpath, "art", "operators", cid))
        # docs/415 以后各人的积木段 seg_<id>.gd 只经 ObCore._S(&"seg_<id>") 运行时读（没人 preload），带这人积木的 JSON 删了就读不到；
        # 12-21 提丰 / 圣聆初雪隐藏后段文件随人删，免得 assert_no_hidden_ops 拦包（seg_ling 仍按 HIDDEN_KEEP_SCRIPTS 留）
        sg = "scripts/characters/blocks/seg_%s.gd" % cid
        if sg not in HIDDEN_KEEP_SCRIPTS:
            rm(os.path.join(gpath, sg.replace("/", os.sep)))
            rm(os.path.join(gpath, sg.replace("/", os.sep)) + ".uid")
    for sp in sorted(keep_scripts):   # 留下的干员用到的脚本一个都不能少
        if sp.startswith("res://") and not os.path.isfile(os.path.join(gpath, sp[len("res://"):].replace("/", os.sep))):
            raise SystemExit("drop_hidden_ops 之后留下的干员脚本缺失：" + sp)
    cp = os.path.join(gpath, "l10n", "ops.csv")
    if os.path.isfile(cp):
        raw = open(cp, encoding="utf-8", newline="").read()
        rows = list(csv.reader(io.StringIO(raw)))
        pre = tuple("op.%s." % i for i in ids)
        keep = [r for r in rows if not (r and r[0].startswith(pre))]
        if len(keep) != len(rows):
            out = io.StringIO()
            csv.writer(out, lineterminator="\n").writerows(keep)
            freed += len(raw.encode("utf-8")) - len(out.getvalue().encode("utf-8"))
            open(cp, "w", encoding="utf-8", newline="").write(out.getvalue())
    return ids, freed


def assert_no_hidden_ops(paths, ids, what):
    """导出断言（11-25）：paths（pck 目录 / 副本文件列表，res:// 相对或绝对都行）里不许出现暂不上线干员的路径（白名单 HIDDEN_KEEP_SCRIPTS 除外）"""
    rx = hidden_ops_rx(ids)
    bad = sorted({p for p in paths if rx.search(p.replace(os.sep, "/")) and not any(p.replace(os.sep, "/").endswith(k) or p.replace(os.sep, "/").endswith(k + ".uid") for k in HIDDEN_KEEP_SCRIPTS)})
    if bad:
        raise SystemExit("%s里还有暂不上线干员（operator_defs.HIDDEN）的文件 %d 个，例如：%s" % (what, len(bad), "、".join(bad[:5])))
    print("[检查] %s不含暂不上线干员（%s）" % (what, "、".join(ids)), flush=True)


def tree_paths(gpath):
    out = []
    for dp, _, fs in os.walk(gpath):
        if ".godot" in dp.replace(os.sep, "/").split("/"):
            continue
        out += [os.path.relpath(os.path.join(dp, f), gpath).replace(os.sep, "/") for f in fs]
    return out


def art_report(game=GAME, incoming=INCOMING):
    """把 art/incoming 根目录 PNG 分成：referenced（运行时文本里能找到名字或「前缀 + 后缀」拼法）、review（审阅图规则排除）、
    unreferenced（找不到引用、但不是审阅图，照旧随包）。violations = 被审阅图规则排除、却能在运行时文本里找到的（不许有）"""
    lits, _ = runtime_text(game)
    blob = "\n".join(lits)
    litset = set(lits)
    fmts = []
    for s in litset:
        if "%s" in s and len(s) < 80 and len(s.replace("%s", "")) >= 3 and re.fullmatch(r"[A-Za-z0-9_%@/]+", s):
            fmts.append(re.compile("".join("[A-Za-z0-9_]+" if t == "%s" else re.escape(t) for t in re.split(r"(%s)", s))))
    out = {"referenced": [], "review": [], "unreferenced": [], "violations": []}
    for f, fp in art_files(incoming):
        base = f[:-4].replace("@2x", "")
        size = os.path.getsize(fp)
        ref = base in blob
        if not ref:   # 拼出来的名字（"growth_" + id、tex + "_move" 之类）：在某个 _ 处切开，前后两段各自是完整的字符串字面量，下划线归其中一段
            parts = base.split("_")
            for k in range(len(parts) - 1, 0, -1):
                pre, suf = "_".join(parts[:k]), "_".join(parts[k:])
                if (pre + "_" in litset and suf in litset) or (pre in litset and "_" + suf in litset):
                    ref = True
                    break
        if not ref:   # 格式串（"op_%s_%s" % [...] 之类）
            ref = any(rx.fullmatch(base) for rx in fmts)
        if is_review_art(f):
            out["review"].append((f, size))
            if ref:
                out["violations"].append(f)
        else:
            out["referenced" if ref else "unreferenced"].append((f, size))
    return out


def check_presets(game=GAME):
    """两个导出预设的 exclude_filter 都要含 preset_excludes() 的每一项"""
    errs = []
    text = open(os.path.join(game, "export_presets.cfg"), encoding="utf-8").read()
    for block in re.split(r"(?=^\[preset\.\d+\]$)", text, flags=re.M):
        m = re.search(r'^name="(.*)"$', block, re.M)
        ex = re.search(r'^exclude_filter="(.*)"$', block, re.M)
        if not m or not ex:
            continue
        have = {s.strip() for s in ex.group(1).split(",")}
        miss = [p for p in preset_excludes() if p not in have]
        if miss:
            errs.append("导出预设「%s」exclude_filter 缺：%s" % (m.group(1), ", ".join(miss)))
    return errs


# ---------- 2. 字体子集 ----------

def font_chars(game=GAME, src_font=None):
    """子集要保留的字：运行时文本 + 余量文本 + ASCII + 原字体里所有非汉字字符"""
    lits, margin = runtime_text(game)
    chars = set("".join(lits)) | set("".join(margin)) | {chr(c) for c in range(0x20, 0x7F)} | set(AUTOHINT_CHARS)
    if src_font:
        from fontTools.ttLib import TTFont
        chars |= {chr(c) for c in TTFont(src_font).getBestCmap() if not _is_han(c)}
    return {c for c in chars if c not in "\r\n\t"}


def _is_han(cp):
    return 0x3400 <= cp <= 0x9FFF or 0xF900 <= cp <= 0xFAFF or 0x20000 <= cp <= 0x3FFFF


def subset_bytes(src_font, chars):
    """fontTools 子集：保留全部 OpenType 特性 / 名称 / 未识别的表（字形、度量、排版行为不变），只去掉用不到的字"""
    from fontTools.ttLib import TTFont
    from fontTools import subset
    opt = subset.Options()
    opt.layout_features = ["*"]
    opt.name_IDs = ["*"]
    opt.name_languages = ["*"]
    opt.name_legacy = True
    opt.notdef_outline = True
    opt.notdef_glyph = True
    opt.glyph_names = True
    opt.drop_tables = []
    opt.passthrough_tables = True
    opt.prune_unicode_ranges = False
    opt.prune_codepage_ranges = False
    font = TTFont(src_font, recalcTimestamp=False)   # 保留原字体 head.modified：否则每次出包字节都不同，导入缓存（tools/import_cache.py）命不中（11-17）
    have = font.getBestCmap()
    s = subset.Subsetter(opt)
    s.populate(unicodes=sorted(ord(c) for c in chars if ord(c) in have))
    s.subset(font)
    buf = io.BytesIO()
    font.save(buf)
    return buf.getvalue()


def subset_fonts(game_dir, scan_game=None):
    """打包副本用：把 game_dir/fonts 下的 SUBSET_FONTS 就地换成子集。拒绝改仓库里的 game/fonts。
    返回 [(文件名, 原字节, 子集字节, 原字形数, 子集字形数)]"""
    from fontTools.ttLib import TTFont
    if os.path.normcase(os.path.abspath(game_dir)) == os.path.normcase(os.path.abspath(GAME)):
        raise ValueError("只能对打包副本做字体子集，不改仓库里的 game/fonts")
    rows = []
    for fn in SUBSET_FONTS:
        p = os.path.join(game_dir, "fonts", fn)
        if not os.path.isfile(p):
            continue
        before = os.path.getsize(p)
        g0 = TTFont(p)["maxp"].numGlyphs
        data = subset_bytes(p, font_chars(scan_game or game_dir, p))
        with open(p, "wb") as fh:
            fh.write(data)
        rows.append((fn, before, len(data), g0, TTFont(p)["maxp"].numGlyphs))
    return rows


def print_font_rows(rows):
    tb = sum(r[1] for r in rows)
    ta = sum(r[2] for r in rows)
    for fn, b, a, g0, g1 in rows:
        print("[瘦身] 字体子集 %s：%.2f MB → %.2f MB（字形 %d → %d）" % (fn, b / 1e6, a / 1e6, g0, g1), flush=True)
    if rows:
        print("[瘦身] 字体合计：%.2f MB → %.2f MB" % (tb / 1e6, ta / 1e6), flush=True)


def check_fonts(game=GAME, report=False):
    """扫描到的字：原字体有的，子集里必须都有；ui.ttf 与 ui_fallback.otf 都没有的字只提示（与子集无关，原来就缺）"""
    from fontTools.ttLib import TTFont
    errs, info = [], []
    lits, _ = runtime_text(game)
    used = {c for c in "".join(lits) if ord(c) > 0x7F}
    fb = TTFont(os.path.join(game, "fonts", FALLBACK_FONT)).getBestCmap()
    for fn in SUBSET_FONTS:
        p = os.path.join(game, "fonts", fn)
        orig = TTFont(p).getBestCmap()
        data = subset_bytes(p, font_chars(game, p))
        sub = TTFont(io.BytesIO(data)).getBestCmap()
        lost = sorted(c for c in used if ord(c) in orig and ord(c) not in sub)
        if lost:
            errs.append("%s 子集缺字 %d 个：%s" % (fn, len(lost), "".join(lost[:40])))
        lost_nonhan = [c for c in orig if not _is_han(c) and c not in sub]
        if lost_nonhan:
            errs.append("%s 子集丢了非汉字字符 %d 个（标点 / 数字 / 符号要全留）" % (fn, len(lost_nonhan)))
        info.append("%s %.2f → %.2f MB" % (fn, os.path.getsize(p) / 1e6, len(data) / 1e6))
        if fn == "ui.ttf":
            # 11-08 Toy 实测「噤声」「羁绊」首字成方框：网页版没有系统字体，ui.ttf 与 ui_fallback.otf 都没有的字就是方框。
            # 原来只提示，现在报错——新文案用到生僻字后重跑 python tools/make_ui_fallback.py（ui_phone.ttf 字表同 ui.ttf，一并覆盖）
            jp = os.path.join(game, "l10n", "ui_ja.otf")   # 日文分支的字面量（假名等）由日文回退字体覆盖（docs/276 §13）
            jcm = TTFont(jp).getBestCmap() if os.path.isfile(jp) else {}
            kp = os.path.join(game, "l10n", "ui_ko.otf")   # 韩文分支的字面量（韩文音节）由韩文回退字体覆盖（docs/276 §14）
            kcm = TTFont(kp).getBestCmap() if os.path.isfile(kp) else {}
            nowhere = sorted(c for c in used if ord(c) not in orig and ord(c) not in fb and ord(c) not in jcm and ord(c) not in kcm and not c.isspace()
                             and unicodedata.category(c) != "Cf" and c not in FONT_GAP_OK)
            if os.path.isdir(os.path.join(game, "l10n")):
                sys.path.insert(0, os.path.join(ROOT, "tools", "l10n"))
                import make_ja_font
                jm = make_ja_font.missing(game)
                if jm:
                    errs.append("日文文本里 ui.ttf 子集、ui_fallback、l10n/ui_ja.otf 都没有的字 %d 个（重跑 tools/l10n/make_ja_font.py）：%s" % (len(jm), "".join(jm[:60])))
                import make_ko_font
                km = make_ko_font.missing(game)
                if km:
                    errs.append("韩文文本里 ui.ttf 子集、ui_fallback、l10n/ui_ko.otf 都没有的字 %d 个（重跑 tools/l10n/make_ko_font.py）：%s" % (len(km), "".join(km[:60])))
                import make_ui_fallback   # 英文没有自己的字体文件，译文里的 Æ、š 靠 ui_fallback（docs/276 §16.9）
                em = make_ui_fallback.missing(game)
                if em:
                    errs.append("英文译文里 ui.ttf 子集和 ui_fallback.otf 都没有的字 %d 个（网页版显示方框；重跑 tools/make_ui_fallback.py）：%s" % (len(em), "".join(em[:60])))
            if nowhere:
                errs.append("ui.ttf 与 ui_fallback.otf 都没有的字 %d 个（网页版显示方框；重跑 tools/make_ui_fallback.py）：%s" % (len(nowhere), "".join(nowhere)))
    return errs, info


def check(report=False):
    errs = []
    rep = art_report()
    for f in rep["violations"]:
        errs.append("审阅图规则排除了运行时文本里引用到的贴图：%s" % f)
    errs += check_presets()
    errs += check_dev_scripts()
    errs += check_optional_fonts()
    ferrs, finfo = check_fonts(report=report)
    errs += ferrs
    rb = sum(s for _, s in rep["review"])
    detail = "审阅图 %d 张（%.2f MB）不进包，未误伤运行时引用；开发脚本 %d 个不进包；字体子集 %s" % (len(rep["review"]), rb / 1e6, len(DEV_SCRIPTS), "，".join(finfo))
    if report:
        print("== 审阅图（排除）%d 张，%.2f MB" % (len(rep["review"]), rb / 1e6))
        for f, s in rep["review"]:
            print("   %8d %s" % (s, f))
        ub = sum(s for _, s in rep["unreferenced"])
        print("== 运行时文本里找不到引用、但不是审阅图（照旧随包，多为待接入的素材）%d 张，%.2f MB" % (len(rep["unreferenced"]), ub / 1e6))
        for f, s in rep["unreferenced"]:
            print("   %8d %s" % (s, f))
        print("== 引用到的 %d 张" % len(rep["referenced"]))
    return errs, detail


def main():
    for st in (sys.stdout, sys.stderr):
        try:
            st.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--report", action="store_true")
    a = ap.parse_args()
    errs, detail = check(a.report)
    print(detail)
    for e in errs:
        print("失败：" + e)
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())

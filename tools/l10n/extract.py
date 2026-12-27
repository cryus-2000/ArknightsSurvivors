"""英文版文本抽取 + 官方术语表（docs/276 §2.3、§3）。

  python tools/l10n/extract.py            # 抽 ops / enemies 两块 → build/l10n_work/<模块>.items.json，官方表 → build/l10n_work/glossary.json
  python tools/l10n/extract.py --sami     # 只抽萨米主题（12-28）→ build/l10n_work/sami.items.json；没有官方表也能跑，只是认不出官方译名

只读 game/ 与 build/l10n_ref/（ArknightsGameData zh_CN / en_US 原表，不进 git，见 docs/276 文首）。不改游戏文件。
条目：{key, zh, file, path, field, official?, note?}；official 有值的不送模型，直接用官方英文。
"""
import csv, json, os, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import theme_paths as TP   # 主题数据路径（docs/367 §2）
REF = ROOT / "build/l10n_ref"
WORK = ROOT / "build/l10n_work"
CJK = re.compile(r"[一-鿿]")

# 暂定词（docs/276 §3.6、§7；协调人 11-05 按建议暂定，用户可改）。整串命中时强制替换，来源记「暂定」
PROVISIONAL = {
    "队长": "Leader", "终结技": "Ultimate", "连携": "Link", "噤声": "Hush",
    "灯火": "Light", "灯油": "Lamp Oil", "照亮范围": "Light Radius", "照亮": "Illuminated",
    "引航灯标": "Guiding Beacon", "灯标": "Beacon", "黑潮": "Black Tide", "安全区": "Safe Zone",
    "通明": "Bright", "摇曳": "Flickering", "暗淡": "Dim", "寂灭": "Out",
    "光域": "Foxfire Field", "灯塔光圈": "Lighthouse Zone", "灯柱": "Lamp Pillar", "光圈": "Beacon Ring",
    "随行": "Follow", "突击": "Assault", "集火": "Focus Fire",
    "指挥": "Command", "坚守": "Steadfast", "鼓舞": "Rally", "祈愿": "Prayer",
    "海嗣祭坛": "Seaborn Altar", "抉择": "Decision", "生机细胞": "Vital Cells",
    "精英一": "Elite 1", "精英二": "Elite 2", "精一": "E1", "精二": "E2", "精英化": "Promotion",
    "技力": "SP", "技力回复": "SP Recovery", "探索": "run", "一次探索": "a run",
    "中期 Boss": "Mid-Boss", "最终 Boss": "Final Boss", "精英": "Elite",
}
# 非整串、只进提示词的固定写法
STYLE_TERMS = {
    "物理": "Physical", "法术": "Arts", "法术伤害": "Arts damage", "物理伤害": "Physical damage", "真实伤害": "True damage",
    "最大生命": "Max HP", "当前生命": "current HP", "生命": "HP", "攻击力": "ATK", "防御力": "DEF", "法术抗性": "RES",
    "攻击速度": "ATK speed", "攻速": "ASPD", "移动速度": "movement speed", "所需技力": "SP cost", "Boss 除外": "Bosses excepted",
    "精英减半": "halved on Elites", "博士": "Doctor", "干员": "Operator", "编队": "squad", "加入编队": "join the squad",
    "罗德岛": "Rhodes Island", "海嗣": "Seaborn", "恐鱼": "Sea Terror", "藏品": "Collectible", "酒意": "Tipsiness", "深海猎人": "Abyssal Hunter", "伊比利亚": "Iberia", "阿戈尔": "Ægir",
    "审判庭": "Inquisition", "源石技艺": "Originium Arts", "源石": "Originium", "侵蚀": "Corrosion", "停顿": "Halt",
    "失重": "Weightless", "击退": "knockback", "拉拽": "pull", "护盾": "Shield", "召唤物": "summon",
    "释放技能": "cast a skill", "自动释放": "auto-cast", "松手释放": "release to cast", "松开释放": "release to cast",   # 放技能是 cast，release 是松手（docs/276 §16）
    "方舟幸存者": "Arknights Survivors", "护队长": "Protect Leader", "灯火寂灭": "Light Out", "遥乡": "Distant Home", "接潮": "Tidelinked",   # docs/276 §16.8
    # docs/276 §16.9 通读后统一的用词。「点燃」「升级」「流派」一词多义，不放：状态「点燃」是 ignite，技能名是 Ignition；升一级是 Level Up，藏品升级是 Upgrade
    "束缚": "Bind", "浮空": "Levitate", "屏障": "Barrier", "破绽": "Opening", "假死": "Feigned Death", "转化": "Transformation",
    "归队": "Regroup", "撤回": "Withdraw", "圆盘": "disk", "歌域": "song domain", "成长三选一": "Growth Choice", "主流派": "main build",
    "噬尘": "devouring dust", "溶洞": "cave", "升华": "Sublimation", "排异反应": "Rejection", "深蓝线": "Caerula Animus route",
    "科学院": "scientific academy", "后勤部门": "Logistics", "海民": "the sea people", "炮手": "Artilleryman",
}


def L(name):
    return json.load(open(REF / name, encoding="utf-8"))


def official_glossary():
    """zh → (en, 来源) ：干员、技能、天赋、敌人、藏品、职业、分支、状态词。全部来自 en_US 原表。"""
    g = {}
    def put(zh, en, src):
        if zh and en and zh not in g:
            g[zh.strip()] = (en.strip(), src)
    cc, ec = L("cn_character_table.json"), L("en_character_table.json")
    cs, es = L("cn_skill_table.json"), L("en_skill_table.json")
    ce, ee = L("cn_enemy_handbook_table.json")["enemyData"], L("en_enemy_handbook_table.json")["enemyData"]
    cr, er = L("cn_roguelike_topic_table.json"), L("en_roguelike_topic_table.json")
    ck, ek = L("cn_gamedata_const.json")["termDescriptionDict"], L("en_gamedata_const.json")["termDescriptionDict"]
    cu, eu = L("cn_uniequip_table.json").get("subProfDict", {}), L("en_uniequip_table.json").get("subProfDict", {})
    ours = {json.load(open(p, encoding="utf-8")).get("name") for p in (ROOT / "game/data/characters").glob("*.json")}
    usage = {}
    for cid, c in cc.items():
        if not cid.startswith("char_") or cid not in ec:
            continue
        e = ec[cid]
        if c["name"] in ours:
            put(c["name"], e["name"], "character_table." + cid)
            usage[cid] = (c.get("itemUsage"), e.get("itemUsage"), c["name"])
            for i, s in enumerate(c.get("skills") or []):
                sid = s.get("skillId")
                if sid in cs and sid in es:
                    put(cs[sid]["levels"][0]["name"], es[sid]["levels"][0]["name"], "skill_table." + sid)
            for ti, t in enumerate(c.get("talents") or []):
                try:
                    put(t["candidates"][-1]["name"], e["talents"][ti]["candidates"][-1]["name"], "character_table.%s.talents[%d]" % (cid, ti))
                except (KeyError, IndexError, TypeError):
                    pass
    # 德克萨斯「剑雨滂沱」= 缄默德克萨斯三技能（docs/276 §3.2）
    if "skchr_texas2_3" in cs:
        put(cs["skchr_texas2_3"]["levels"][0]["name"], es["skchr_texas2_3"]["levels"][0]["name"], "skill_table.skchr_texas2_3")
    for eid, v in ce.items():
        if eid in ee:
            put(v.get("name"), ee[eid].get("name"), "enemy_handbook_table." + eid)
            put((v.get("name") or "").strip("“”\""), (ee[eid].get("name") or ""), "enemy_handbook_table." + eid)
    for iid, it in cr["details"]["rogue_2"]["items"].items():
        en = er["details"]["rogue_2"]["items"].get(iid, {}).get("name")
        put(it.get("name"), en, "roguelike_topic_table.rogue_2.items." + iid)
    for k, v in ck.items():
        if k in ek:
            put(v.get("termName"), ek[k].get("termName"), "gamedata_const.termDescriptionDict." + k)
    for k, v in cu.items():
        if k in eu:
            put(v.get("subProfessionName"), eu[k].get("subProfessionName"), "uniequip_table.subProfDict." + k)
    # 集成战略 #2 结局、猎潮的骑士、大群等（en_US 原表逐条查过，docs/276 §8）
    E = "roguelike_topic_table.rogue_2.archiveComp.endbook"
    for zh, en, src in [("平凡即是喜乐", "Precious Days", E), ("静谧时代", "Age of the Silence", E), ("息潮的代价", "Price of Peace", E),
                        ("如星空般深蓝", "Stella Caerula", E), ("猎潮的骑士", "Tide-Hunt Knight", "character_table.trap_079_allydonq"),
                        ("大群", "We Many", "enemy_handbook_table.enemy_1529_dsdevr（The Endspeaker, Will of We Many）"),
                        ("罗辛南特", "Rocinante", "rogue_2_relic_grace_84（Regressed Rocinante）")]:
        g[zh] = (en, src)
    for zh, en in {"先锋": "Vanguard", "近卫": "Guard", "重装": "Defender", "狙击": "Sniper", "术师": "Caster",
                   "医疗": "Medic", "辅助": "Supporter", "特种": "Specialist"}.items():
        g[zh] = (en, "character_table profession（data.gd CLASS_EN）")
    return g, usage


SKIP_KEYS = {"foot_exempt", "cond", "tex", "id", "script", "icon", "sprites", "src_note"}


def walk(o, path, out, skip_path=lambda p: False):
    if isinstance(o, str):
        if CJK.search(o) and not skip_path(path):
            out.append((path, o))
    elif isinstance(o, dict):
        for k, v in o.items():
            if k.startswith("_") or k in SKIP_KEYS:
                continue
            walk(v, path + [k], out, skip_path)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            walk(v, path + [str(i)], out, skip_path)


def gd_strings(path):
    """脚本里的中文字面量（去注释、去 print / push_*）。按出现顺序去重。"""
    res = []
    seen = set()
    for ln, line in enumerate(open(path, encoding="utf-8"), 1):
        code, q = "", False
        for i, c in enumerate(line):
            if c == '"' and (i == 0 or line[i - 1] != "\\"):
                q = not q
            if c == "#" and not q:
                break
            code += c
        if re.search(r"\b(print|prints|printerr|push_warning|push_error|assert)\(", code):
            continue
        for m in re.finditer(r'"((?:[^"\\\n]|\\.)*)"', code):
            s = m.group(1)
            # 还原 GDScript 字面量转义，键要和运行时的字符串一字不差（\" → "、\n → 换行）
            s = s.replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")
            if CJK.search(s) and s not in seen:
                seen.add(s)
                res.append((ln, s))
    return res


def item(key, zh, file, path, field):
    return {"key": key, "zh": zh, "file": file, "path": path, "field": field}


def extract():
    g, usage = official_glossary()
    use_by_zhname = {v[2]: (v[0], v[1], cid) for cid, v in usage.items()}
    ops, ens = [], []
    op_ids = []
    for p in sorted((ROOT / "game/data/characters").glob("*.json")):
        d = json.load(open(p, encoding="utf-8"))
        oid = d.get("id") or p.stem
        op_ids.append(oid)
        out = []
        walk(d, [], out)
        for path, s in out:
            ops.append(item("op.%s.%s" % (oid, ".".join(path)), s, "game/data/characters/" + p.name, "/".join(path), path[-1] if not path[-1].isdigit() else path[-2]))
    ut = json.load(open(ROOT / "game/data/ult_text.json", encoding="utf-8"))
    out = []
    walk(ut, [], out)
    for path, s in out:
        ops.append(item("ult." + ".".join(path), s, "game/data/ult_text.json", "/".join(path), path[-1]))
    lore = TP.load_json("lore.json")   # 干员档案（共享）+ 主题敌人档案（docs/368 §4）；键照旧 lore.<id>.…
    enemy_ids = set(json.load(open(ROOT / "game/themes/deep_sea/data/enemies.json", encoding="utf-8"))["enemies"].keys())
    for k, v in lore.items():
        if k.startswith("_"):
            continue
        out = []
        walk(v, [], out)
        dst = ens if k in enemy_ids or k in ("iberia", "carmen", "bishop", "archon", "immortal", "paranoia", "izumik", "ishar", "knight", "path", "mimic", "mother", "tear", "fractal", "tracer", "nest", "founder", "runner", "floater", "reaper", "skimmer", "pocket", "spitter", "brood", "offspring", "stone", "slider", "bone") else ops
        for path, s in out:
            dst.append(item("lore.%s.%s" % (k, ".".join(path)), s, "game/data/lore.json", k + "/" + "/".join(path), "lore" if path[-1] == "lore" else "profile"))
        # 档案键名（性别 / 出身地 …）也要翻
        for pk in (v.get("profile") or {}):
            if CJK.search(pk):
                dst.append(item("lore.%s.profile_key.%s" % (k, pk), pk, "game/data/lore.json", k + "/profile(key)", "profile_key"))
    ej = json.load(open(ROOT / "game/themes/deep_sea/data/enemies.json", encoding="utf-8"))
    out = []
    walk(ej["enemies"], [], out)
    for path, s in out:
        ens.append(item("enemy." + ".".join(path), s, "game/themes/deep_sea/data/enemies.json", "/".join(path), path[-1]))
    # Boss 血条把「名字，称号」拆成两段画（hud_bossbar.split_name）：称号单独收一条，官方译名取各服全名的后半（docs/276 §15）
    for eid, e in ej["enemies"].items():
        nm = str(e.get("name", "")) if isinstance(e, dict) else ""
        if "，" in nm:
            ens.append(item("enemy.%s.title" % eid, nm.split("，", 1)[1], "game/themes/deep_sea/data/enemies.json", eid + "/name(title)", "title"))
    # 图鉴机制行：11-18 起是 enemies.json 的 gallery 字段（docs/368 §1），上面 enemies.json 整体遍历时已按 enemy.<id>.gallery 抽出，键不变
    # 敌人 / Boss 脚本里的招式名、横幅、飘字（框架阶段再挂 tr 键）
    for p in sorted((ROOT / "game/scripts/enemies").rglob("*.gd")):
        rel = p.relative_to(ROOT).as_posix()
        for i, (ln, s) in enumerate(gd_strings(p)):
            ens.append(item("enemy.gd.%s.%03d" % (p.stem, i), s, rel, "L%d" % ln, "gd"))
    # 官方英文：整串命中官方表或暂定词
    for it in ops + ens:
        zh = it["zh"].strip()
        f = it["field"]
        core = zh.strip("“”\"")
        hit = None
        if zh in PROVISIONAL:
            hit = (PROVISIONAL[zh], "暂定（docs/276 §3.6）")
        elif zh in g:
            hit = g[zh]
        elif core in g and core != zh:
            hit = ("'%s'" % g[core][0].strip("'"), g[core][1])
        if hit and f not in ("desc", "lore", "intro", "text", "branch_desc", "gallery", "brief"):
            it["official"], it["official_src"] = hit
        # 招聘合同原文（干员简介）= 官方 itemUsage
        if f in ("intro", "lore"):
            for cnu, enu, cid in use_by_zhname.values():
                if not cnu:
                    continue
                if zh.rstrip("。") == cnu.rstrip("。"):
                    it["official"], it["official_src"] = enu, "character_table.%s.itemUsage" % cid
                elif f == "lore" and zh.startswith("「" + cnu + "」"):
                    it["quote_en"], it["quote_src"] = enu, "character_table.%s.itemUsage" % cid
    WORK.mkdir(parents=True, exist_ok=True)
    gl_out = {k: {"en": v[0], "src": v[1]} for k, v in g.items()}
    json.dump(gl_out, open(WORK / "glossary.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    for name, items in (("ops", ops), ("enemies", ens)):
        json.dump(items, open(WORK / (name + ".items.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        uz = {i["zh"] for i in items if "official" not in i}
        print("%-8s 条目 %4d  官方 %4d  需翻（去重）%4d  中文字数 %6d" % (
            name, len(items), sum(1 for i in items if "official" in i), len(uz), sum(len(CJK.findall(z)) for z in uz)))
    print("官方表", len(g), "条 →", WORK / "glossary.json")
    extract_modules(g)


# ---------------------------------------------------------------- 其余模块（docs/276 §11，11-11 恢复）：按原文键接入
# 模块 → {json: [数据文件]，gd: [脚本 glob]，skip: [不抽的脚本]}。键：<模块>.<文件名>.<路径> / <模块>.gd.<相对路径>.<序号>。
# 显示时 ui.gd 助手按原文查表（Loc.s），所以这些键只作 CSV 行标识，代码不引用；json 不改结构
MODULES = {
    "ui": {"json": ["guide.json", "onboard.json", "credits.json", "balance.json", "boot_order.json", "boot_operator_order.json", "doctor.json"],
           "gd": ["scripts/*.gd", "scripts/screens/*.gd", "scripts/screens/settle/*.gd", "scripts/core/*.gd", "scripts/render/*.gd", "scripts/world/*.gd", "scripts/native/*.gd"],
           "skip": ["screens/ak_mock.gd", "core/perf_report.gd", "core/loc.gd", "screens/perf_view.gd",
                    "screens/contract_data.gd", "screens/contract_screen.gd", "screens/contract_ui.gd", "core/contract.gd"]},   # 危机合约单列一个模块；contract_ui 的图标名、core/contract 的排行昵称（只在锁中文的 B站版出现）不翻
    "relics": {"json": ["relics.json", "relic_effects.json"], "gd": [], "skip": []},
    "events": {"json": ["waves.json", "events_v2.json"], "gd": [], "skip": []},
    "meta": {"json": ["meta_tree.json", "meta_roots.json", "cards.json", "medals.json", "synergy.json", "practice_squads.json"],
             "gd": [], "skip": []},
    "run": {"json": [], "gd": ["scripts/run/*.gd", "scripts/characters/**/*.gd", "scripts/allies/*.gd", "themes/deep_sea/mech/*.gd", "themes/deep_sea/mod/*.gd"], "skip": []},   # 主题包的机制 / 模块（docs/364、368）；萨米单列一块，见 extract_sami
    # 危机合约（docs/276 §15）：fresh = 别的模块已经按原文键译过的（返回 / 技能 / 击杀……）不再收，沿用那份，免得同一原文两种译法
    "contract": {"json": [], "gd": ["scripts/screens/contract_data.gd", "scripts/screens/contract_screen.gd"], "skip": [], "fresh": True},
}
# 只给代码 / 工具看的字段（中文也不翻）
JSON_SKIP = {"src", "_doc", "requires", "conflicts", "id", "tex", "icon", "sfx", "script", "set", "lane", "pool"}


def official_extra():
    """集成战略 #2 的藏品原作说明（usage）、事件 / 选项标题：中文原文 → 官方英文（整串命中才用）"""
    cr, er = L("cn_roguelike_topic_table.json")["details"]["rogue_2"], L("en_roguelike_topic_table.json")["details"]["rogue_2"]
    m = {}
    for iid, it in cr["items"].items():
        e = er["items"].get(iid, {})
        for f in ("usage", "description", "name"):
            if it.get(f) and e.get(f):
                m.setdefault(it[f].strip(), (e[f].strip(), "roguelike_topic_table.rogue_2.items.%s.%s" % (iid, f)))
    for sec in ("choiceScenes", "choices"):
        for k, v in cr.get(sec, {}).items():
            e = er.get(sec, {}).get(k, {})
            for f in ("title", "description"):
                if v.get(f) and e.get(f):
                    m.setdefault(v[f].strip(), (e[f].strip(), "roguelike_topic_table.rogue_2.%s.%s.%s" % (sec, k, f)))
    for k, v in cr.get("nodeTypeData", {}).items():
        e = er.get("nodeTypeData", {}).get(k, {})
        if v.get("name") and e.get("name"):
            m.setdefault(v["name"], (e["name"], "roguelike_topic_table.rogue_2.nodeTypeData.%s" % k))
    return m


def extract_modules(g):
    import glob
    ex = official_extra()
    done_zh = set()
    for m in ("ops", "enemies"):
        for it in json.load(open(WORK / (m + ".items.json"), encoding="utf-8")):
            done_zh.add(it["zh"])
    for name, spec in MODULES.items():
        items = []
        split = {n: (sp, tp) for n, sp, tp in TP.split_files()}
        for f in spec["json"]:
            # 拆成「共享 + 主题」的文件（lore / guide / onboard，docs/368 §4）：共享部分键照旧 <模块>.<文件>.<路径>，主题部分 <模块>.<主题>.<文件>.<路径>
            srcs = [(Path(split[f][0]), name), (Path(split[f][1]), "%s.%s" % (name, TP.DEFAULT))] if f in split else [(Path(TP.data_file(f)), name)]   # 主题数据在主题包里（docs/367 §2）
            for p, pre in srcs:
                if not p.exists():
                    print("  缺文件", f); continue
                d = json.load(open(p, encoding="utf-8"))
                out = []
                walk(d, [], out)
                for path, s in out:
                    if any(x in JSON_SKIP for x in path):
                        continue
                    field = path[-1] if not path[-1].isdigit() else (path[-2] if len(path) > 1 else "")
                    items.append(item("%s.%s.%s" % (pre, p.stem, ".".join(path)), s, p.relative_to(ROOT).as_posix(), "/".join(path), field))
        for gpat in spec["gd"]:
            for p in sorted(glob.glob(str(ROOT / "game" / gpat), recursive=True)):
                pp = Path(p)
                rel = (pp.relative_to(ROOT / "game/scripts") if (ROOT / "game/scripts") in pp.parents else pp.relative_to(ROOT / "game")).as_posix()   # 主题包脚本按 game/ 相对（docs/368）
                if rel in spec["skip"] or "/ult" in "/" + rel and Path(p).name.startswith("ult"):
                    pass
                if rel in spec["skip"]:
                    continue
                for i, (ln, s) in enumerate(gd_strings(Path(p))):
                    items.append(item("%s.gd.%s.%03d" % (name, rel[:-3].replace("/", "."), i), s, "game/scripts/" + rel, "L%d" % ln, "gd"))
        if spec.get("fresh"):
            have = set()
            for p in (ROOT / "game/l10n").glob("*.csv"):
                if p.stem != name:
                    have |= {r["keys"] for r in csv.DictReader(open(p, encoding="utf-8"))}
            items = [it for it in items if it["zh"] not in have]
        for it in items:
            zh = it["zh"].strip()
            hit = PROVISIONAL.get(zh) and (PROVISIONAL[zh], "暂定（docs/276 §3.6）") or g.get(zh) or ex.get(zh)
            if hit:
                it["official"], it["official_src"] = hit
        json.dump(items, open(WORK / (name + ".items.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        uz = {i["zh"] for i in items if "official" not in i and i["zh"] not in done_zh}
        print("%-8s 条目 %4d  官方 %4d  需翻（去重、扣除 ops / enemies 已有）%4d  中文字数 %6d" % (
            name, len(items), sum(1 for i in items if "official" in i), len(uz), sum(len(CJK.findall(z)) for z in uz)))


# ---------------------------------------------------------------- 萨米主题（12-28）：单独一个模块 sami，不动水月那几张表
SAMI = ROOT / "game/themes/sami"
SAMI_NOTE = re.compile(r"(^|_)(doc|src|note|formula|rule|replaces|boss_kingdom|original)$")   # 数据里写给人看的说明（含藏品的原作原文），不上屏
SAMI_SKIP_FILES = {"enemy_pixels.json", "enemy_redraw.json", "lead_cracks.json"}   # 出图 / 裂纹工具自己的数据，玩家看不到


def official_sami():
    """集成战略 #3（探索者的银凇止境）的原文 → 官方英文；敌人名走图鉴表。整串命中才用"""
    cr, er = L("cn_roguelike_topic_table.json")["details"]["rogue_3"], L("en_roguelike_topic_table.json")["details"]["rogue_3"]
    m = {}

    def pair(a, b, path):   # 两边结构相同：同一位置的中文和英文配成一对
        if isinstance(a, str) and isinstance(b, str):
            if CJK.search(a) and b.strip():
                m.setdefault(a.strip(), (b.strip(), "roguelike_topic_table.rogue_3." + path))
        elif isinstance(a, dict) and isinstance(b, dict):
            for k in a:
                if k in b:
                    pair(a[k], b[k], path + "." + k if path else k)
        elif isinstance(a, list) and isinstance(b, list) and len(a) == len(b):
            for i, (x, y) in enumerate(zip(a, b)):
                pair(x, y, "%s.%d" % (path, i))
    pair(cr, er, "")
    ce, ee = L("cn_enemy_handbook_table.json")["enemyData"], L("en_enemy_handbook_table.json")["enemyData"]
    for eid, v in ce.items():
        if eid in ee and v.get("name") and ee[eid].get("name"):
            m.setdefault(v["name"].strip(), (ee[eid]["name"].strip(), "enemy_handbook_table." + eid))
    return m


def extract_sami():
    ref = (REF / "cn_roguelike_topic_table.json").exists()
    ex = official_sami() if ref else {}
    have = set()   # 别的模块已经按原文译过的（共用的词）沿用那份，免得同一原文两种译法
    for p in (ROOT / "game/l10n").glob("*.csv"):
        if p.stem != "sami":
            have |= {r["_zh"] for r in csv.DictReader(open(p, encoding="utf-8"))}
    items, seen, shared = [], set(), set()

    def add(key, zh, file, path, field):
        if zh in have:
            shared.add(zh)
        elif zh not in seen:
            seen.add(zh)
            items.append(item(key, zh, file, path, field))
    for p in sorted((SAMI / "data").glob("*.json")):
        if p.name in SAMI_SKIP_FILES:
            continue
        out = []
        walk(json.load(open(p, encoding="utf-8")), [], out)
        for path, s in out:
            if any(x in JSON_SKIP or SAMI_NOTE.search(x) for x in path):
                continue
            add("sami.%s.%s" % (p.stem, ".".join(path)), s, p.relative_to(ROOT).as_posix(), "/".join(path), path[-1] if not path[-1].isdigit() else (path[-2] if len(path) > 1 else ""))
    for p in sorted(SAMI.rglob("*.gd")):
        rel = p.relative_to(SAMI).as_posix()
        for i, (ln, s) in enumerate(gd_strings(p)):
            add("sami.gd.%s.%03d" % (rel[:-3].replace("/", "."), i), s, p.relative_to(ROOT).as_posix(), "L%d" % ln, "gd")
    for it in items:
        zh = it["zh"].strip()
        hit = PROVISIONAL.get(zh) and (PROVISIONAL[zh], "暂定（docs/276 §3.6）") or ex.get(zh)
        if hit:
            it["official"], it["official_src"] = hit
    WORK.mkdir(parents=True, exist_ok=True)
    json.dump(items, open(WORK / "sami.items.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    by = {}
    for it in items:
        k = "/".join(it["file"].split("/")[3:5]) if it["file"].endswith(".gd") else it["file"].split("/")[-1]
        n = by.setdefault(k, [0, 0]); n[0] += 1; n[1] += len(CJK.findall(it["zh"]))
    for k, (n, c) in sorted(by.items(), key=lambda x: -x[1][1]):
        print("  %-24s %4d 条 %6d 字" % (k, n, c))
    print("sami     条目 %4d  官方 %4d  沿用别处译文 %4d  中文字数 %6d%s" % (
        len(items), sum(1 for i in items if "official" in i), len(shared), sum(len(CJK.findall(i["zh"])) for i in items), "" if ref else "  （没有官方表 build/l10n_ref，官方译名没认）"))


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    extract_sami() if "--sami" in sys.argv else extract()

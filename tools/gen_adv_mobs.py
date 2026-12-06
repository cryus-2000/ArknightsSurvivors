# -*- coding: utf-8 -*-
"""危机合约「进阶杂兵」（docs/425 §12.30）：从基础型生成进阶型敌人条目，写进各主题 enemies.json。

进阶型 = 基础型整份拷贝 + 生命 ×HP_MULT + 一个行为键 + 名字 / 贴图 / 图鉴文字；掉落、经验不变。
条目带 adv_of = 基础型 id：刷怪入口（spawner.spawn_enemy）按 balance enemy/adv_frac 用独立随机流把基础型换成进阶型，
同种上限按基础型合计（run/enemies.type_alive）。再跑一次会覆盖已生成的进阶型条目（基础型改了数值就重跑）。

    python tools/gen_adv_mobs.py          # 写入
    python tools/gen_adv_mobs.py --check  # 只检查生成结果与文件一致（快检用），不一致 rc=1
"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HP_MULT = 1.3

# 本作 id → (主题, 基础型, 原作名, 原作 enemy id, 行为覆盖, 图鉴一句)
# 名字全部照 PRTS（第一批 = 原作有进阶版的 10 种）；行为是本作拟，原作依据见 docs/425 §12.30 / §12.31
ADV = {
    "slider_adv": ("deep_sea", "slider", "富营养的滑动者", "enemy_1148_dssbr_2",
                   {"dash_n": 2, "dash_rewind": 0.4, "adv_fx": "slider"},
                   "冲刺扑空后约 0.4 秒转向，再冲一次。"),
    "spitter_adv": ("deep_sea", "spitter", "富营养的喷吐者", "enemy_1149_dsbow_2",
                    {"lob_n": 2, "adv_fx": "spitter"},
                    "一次抛出两团酸液：一团落在队长前方，一团落在身后。"),
    "runner_adv": ("deep_sea", "runner", "富营养的狂奔者", "enemy_1147_dshond_2",
                   {"hurt_rage": {"spd": 1.6}, "adv_fx": "runner"},
                   "受伤但没被击倒时立刻加速冲向队长。"),
    "floater_adv": ("deep_sea", "floater", "富营养的飘航者", "enemy_1150_dsjely_2",
                    {"shot_n": 2, "adv_fx": "floater"},
                    "每次发射两枚神经弹。"),
    "reaper_adv": ("deep_sea", "reaper", "富营养的收割者", "enemy_1151_dslntc_2",
                   {"reap_lunge": 0.3, "adv_fx": "reaper"},
                   "镰肢劈砍落空后，朝队长短距离突进。"),
    "founder_adv": ("deep_sea", "founder", "退行的奠基者", "enemy_1230_dsbudr_4",
                    {"remains": {"life": 6.0, "r": 110.0, "pulse": 1.5}, "adv_fx": "founder"},
                    "被击倒后留下残骸：6 秒内每 1.5 秒向周围放出一圈神经波纹，圈内累积神经损伤。"),
    "tracer_adv": ("deep_sea", "tracer", "退行的引痕者", "enemy_1232_dssalr_4",
                   {"remains": {"life": 6.0, "r": 110.0, "pulse": 1.5}, "adv_fx": "tracer"},
                   "被击倒后留下残骸：6 秒内每 1.5 秒向周围放出一圈神经波纹，圈内累积神经损伤。"),
    "nest_adv": ("deep_sea", "nest", "退行的巢涌者", "enemy_1234_dsubrl_4",
                 {"remains": {"life": 6.0, "r": 110.0, "pulse": 1.5}, "adv_fx": "nest"},
                 "被击倒后留下残骸：6 秒内每 1.5 秒向周围放出一圈神经波纹，圈内累积神经损伤。"),
    "snsbr_adv": ("sami", "snsbr", "雪怪小队凿冰人", "enemy_1069_icebrk",
                  {"cold_add": 20.0, "frozen_mult": 2.5, "adv_fx": "icebrk", "no_contact": True,
                   "chop": {"reach": 92.0, "tip": 86.0, "hit_near": 20.0, "hit_over": 30.0, "hit_w": 24.0, "wind": 0.4, "rec": 0.6, "cd": 1.8}},
                  "停在镐够得着的地方蓄力前刺，不贴身；命中使队长寒冷 +20；攻击被冻结的队长时伤害 ×2.5（雪怪小队 ×2）。"),
    "mhshep_adv": ("sami", "mhshep", "亢角兽", "enemy_1303_mhshep_2",
                   {"hurt_rage": {"spd": 1.35, "herd_r": 260.0}, "adv_fx": "mhshep"},
                   "受到攻击后，与附近的角兽一同进入临战状态：移速提高，立刻蓄力冲撞。"),
}


def tex_of(theme, aid):
    return ("e_sami_" if theme == "sami" else "e_") + aid


def build(theme, enemies):
    out = {}
    for aid, (th, base, name, src, beh, line) in ADV.items():
        if th != theme:
            continue
        b = enemies[base]
        e = {}
        e["adv_of"] = base
        e["src_id"] = src
        for k, v in b.items():
            if k in ("gallery", "desc", "lore"):
                continue
            e[k] = v
        e["name"] = name
        e["hp"] = round(float(b["hp"]) * HP_MULT, 2)
        e["tex"] = tex_of(theme, aid)
        if "tex_final" in b:
            e["tex_final"] = tex_of(theme, aid)
        e["no_spawn"] = True   # 不进刷怪池；只由合约替换产生
        e.update(beh)
        base_txt = str(b.get("gallery", b.get("desc", "")))
        e["gallery"] = "进阶型（基础型：%s，生命 ×%.1f）。%s" % (b["name"], HP_MULT, line)
        if "desc" in b:
            e["desc"] = str(b["desc"]) + "进阶型：" + line
        out[aid] = e
    return out


def dump_entry(k, v):
    """同文件现有风格：一键一行、缩进 3 空格，嵌套字典 / 数组写一行"""
    lines = ['  "%s": {' % k]
    items = list(v.items())
    for i, (kk, vv) in enumerate(items):
        s = json.dumps(vv, ensure_ascii=False)
        lines.append('   "%s": %s%s' % (kk, s, "," if i < len(items) - 1 else ""))
    lines.append("  }")
    return "\n".join(lines)


def apply(theme, check):
    p = os.path.join(ROOT, "game", "themes", theme, "data", "enemies.json")
    txt = open(p, encoding="utf-8", newline="").read()
    data = json.loads(txt)
    ens = data["enemies"]
    gen = build(theme, ens)
    # 去掉旧的生成条目（按 dump_entry 的固定格式整段匹配）
    for aid in gen:
        txt = re.sub(r',\r?\n  "%s": \{\r?\n(?:   .*\n)*?  \}(?=,|\r?\n)' % re.escape(aid), "", txt)
    # 插在 enemies 字典的收尾（" }" + "}"）之前
    end = re.search(r"\r?\n \}\r?\n\}\s*$", txt)
    assert end, "enemies.json 收尾格式变了"
    body = "".join(",\n" + dump_entry(k, v) for k, v in gen.items())
    new = txt[:end.start()] + body + txt[end.start():]
    json.loads(new)   # 校验
    old = open(p, encoding="utf-8", newline="").read()
    if check:
        return new == old
    if new != old:
        open(p, "w", encoding="utf-8", newline="").write(new)
        print("写入", p, len(gen), "条")
    return True


def main():
    check = "--check" in sys.argv
    ok = all([apply("deep_sea", check), apply("sami", check)])
    if check and not ok:
        print("进阶杂兵条目与基础型不一致：跑 python tools/gen_adv_mobs.py 重生成")
        sys.exit(1)


if __name__ == "__main__":
    main()

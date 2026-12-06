# -*- coding: utf-8 -*-
"""危机合约「进阶杂兵」像素帧条（12-05，docs/425 §12.30）：PRTS Spine 渲染 → 像素化 → 进包，同 tools/spine_px_enemy.py 的萨米口径。

借 tools/spine_px.py 出 1 倍帧条（逐附件像素化 + 调色板 + 清理 + 描边），@2x = 1 倍最近邻 ×2（像素颗粒同水月敌人）。
动作 / 帧数照对应基础型现有帧条（水月：读基础型 enemy_redraw 的 sample_times / loop / duration；萨米：本表）。
尺度：待机首帧可见高度 = 基础型待机首帧可见高度 × FIT（自动标定 scale，最多迭代 4 次）。
退行版（founder / tracer / nest）另出 1 帧残骸 _remains（Die 轨中段，压暗 15%、降饱和），尺寸 / 锚点同 death。

  水月：game/art/enemies/<id>/e_<id>[_<动作>]@2x.png      萨米：game/art/enemies/sami/e_sami_<id>[_<动作>]@2x.png
  规格：tools/spine_run_trial/cfg/adv_mobs_sprites.json；--install 把新键加进主题 enemy_pixels.json / enemy_redraw.json（只加新键）
  （水月新键同时加进萨米的两个文件：萨米文件 = 水月同名文件 + 萨米条目，见 tools/install_sami_enemies.py）

    python tools/spine_px_adv.py                    # 全部（渲染 + 裁框 + 规格）
    python tools/spine_px_adv.py slider_adv --no-render
    python tools/spine_px_adv.py --install          # 规格写进主题数据
"""
import argparse, colorsys, json, os, subprocess, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import spine_px_enemy as SPE
COMMON = SPE.COMMON
CFG = SPE.CFG
RAW = SPE.RAW
ART = os.path.join(ROOT, "game", "art", "enemies")
THEMES = os.path.join(ROOT, "game", "themes")
SPEC_OUT = os.path.join(CFG, "adv_mobs_sprites.json")
FIT = 1.08


def D(anim, n=None, dur=None, loop=None, at=None, times=None, poses=None):
    return {"anim": anim, "n": n, "dur": dur, "loop": loop, "at": at, "times": times, "poses": poses}


DS = {"idle": D("Idle"), "move": D("Move"), "attack": D("Attack"), "death": D("Die"), "wound": D("Die", at=0.1)}
# remains = 残骸取 Die 轨的时刻：原作 Die 不淡出（奠基者倒地后静止、巢涌者不倒只落球、引痕者 0.65 后开始压扁变薄），各取倒下后最完整的一帧
# 本作 id → 主题、基础型（帧条键）、原作素材键（prts_spine.ENEMY）、画布、动作（水月动作缺 n/dur 时按基础型 enemy_redraw 填）
ADV = {
    "slider_adv": {"theme": "deep_sea", "base": "e_slider", "src": "ds_slider2", "name": "富营养的滑动者", "canvas": 192, "acts": dict(DS)},
    "spitter_adv": {"theme": "deep_sea", "base": "e_spitter", "src": "ds_spitter2", "name": "富营养的喷吐者", "canvas": 192, "acts": dict(DS)},
    "runner_adv": {"theme": "deep_sea", "base": "e_runner", "src": "ds_runner2", "name": "富营养的狂奔者", "canvas": 192, "acts": dict(DS)},
    "floater_adv": {"theme": "deep_sea", "base": "e_floater", "src": "ds_floater2", "name": "富营养的飘航者", "canvas": 192, "acts": dict(DS)},
    "reaper_adv": {"theme": "deep_sea", "base": "e_reaper", "src": "ds_reaper2", "name": "富营养的收割者", "canvas": 256,
                   "acts": {"idle": D("Skill_Idle"), "move": D("Skill_Move"), "attack": D("Skill_Attack"), "dormant": D("Idle"),
                            "awaken": D("Skill_Begin"), "death": D("Die"), "wound": D("Die", at=0.1)}},
    "founder_adv": {"theme": "deep_sea", "base": "e_founder", "src": "ds_founder4", "name": "退行的奠基者", "canvas": 256, "acts": dict(DS), "remains": 0.8},
    "tracer_adv": {"theme": "deep_sea", "base": "e_tracer", "src": "ds_tracer4", "name": "退行的引痕者", "canvas": 256, "acts": dict(DS), "remains": 0.65},
    "nest_adv": {"theme": "deep_sea", "base": "e_nest", "src": "ds_nest4", "name": "退行的巢涌者", "canvas": 256, "acts": dict(DS), "remains": 0.93},
    # 12-06 退回：① 原作 Attack 是平端前刺 + 横身扑出，用户要举镐过头下砸——攻击改用骨骼重摆的 6 个姿势（cfg/adv_snsbr_adv_chop_poses.json：
    #   起手 / 举到半 / 过头蓄力 | 砸下刀尖触地 / 压到底 / 收回，enemy_ai._chop 按出手进度选帧）；② 像素密度和干员一致：@2x 原生直出（native2x）、
    #   待机高按干员口径 78 @2x、运行时不放大（基础型雪怪小队是 1 倍 ×2 再 ×1.5，颗粒粗一倍多）
    "snsbr_adv": {"theme": "sami", "base": "e_sami_snsbr", "src": "snow_icechisel", "name": "雪怪小队凿冰人", "canvas": 256, "native2x": True, "fit_h2x": 78,
                  "acts": {"idle": D("Idle", 4, 2.0, True), "move": D("Move", 4, 1.2, True),
                           "attack": D("Idle", 6, 0.8, False, poses="adv_snsbr_adv_chop_poses.json"),
                           "death": D("Die", 6, 1.0, False), "wound": D("Die", at=0.1)}},
    "mhshep_adv": {"theme": "sami", "base": "e_sami_mhshep", "src": "mh_shep2", "name": "亢角兽", "canvas": 192,
                   "acts": {"idle": D("Idle", 4, 9.3333, True), "move": D("Move", 4, 1.2667, True), "attack": D("Attack", 6, 0.8, False),
                            "death": D("Die", 6, 1.0, False), "wound": D("Die", at=0.1)}},
}


def jload(p):
    return json.load(open(p, encoding="utf-8"))


def theme_json(theme, name):
    return jload(os.path.join(THEMES, theme, "data", name + ".json"))


def key_of(aid):
    return ("e_sami_" if ADV[aid]["theme"] == "sami" else "e_") + aid


def dst_of(aid):
    return os.path.join(ART, "sami" if ADV[aid]["theme"] == "sami" else aid)


def resolve_acts(aid):
    """动作 → spine_px_enemy.A 格式（anim / n / dur / loop / times）"""
    e = ADV[aid]
    red = theme_json(e["theme"], "enemy_redraw")
    info = jload(os.path.join(COMMON, "build", "prts_ref", e["src"], e["src"] + "_info.json"))["anims"]
    out = {}
    acts = dict(e["acts"])
    if e.get("remains") is not None:
        acts["remains"] = D("Die", at=e["remains"])
    for name, a in acts.items():
        if a["anim"] not in info:
            raise SystemExit("%s 缺动画 %s（有 %s）" % (aid, a["anim"], list(info)))
        if a["at"] is not None:
            out[name] = SPE.A(a["anim"], 1, 0, at=a["at"])
            continue
        if a["n"] is None:   # 水月：照基础型
            r = red[e["base"] + ("" if name == "idle" else "_" + name)]
            n, dur, loop, t = r["frames"], float(r["duration"]), r["loop"], [round(x, 4) for x in r["sample_times"]]
            sd = float(info[a["anim"]]["dur"])
            if abs(sd - dur) > 0.02:
                print("  注意 %s %s：原作轨长 %.4f ≠ 基础型 %.4f，按原作轨长等分" % (aid, name, sd, dur))
                dur, t = sd, None
        else:
            n, dur, loop, t = a["n"], a["dur"], a["loop"], a["times"]
        x = SPE.A(a["anim"], n, round(dur, 4), loop)
        if t:
            x["times"] = t
        if a.get("poses"):
            x["poses"] = jload(os.path.join(CFG, a["poses"]))
        out[name] = x
    return out


def write_cfg(aid, scale, acts):
    e = ADV[aid]
    k = "adv_" + aid
    raw = os.path.join(RAW, e["src"])
    meta = jload(os.path.join(raw, "meta.json"))
    base = os.path.join(raw, os.path.basename(meta["file"])).replace("\\", "/")
    json.dump({"skel": base + ".skel", "atlas": base + ".atlas"}, open(os.path.join(CFG, k + ".src.json"), "w", encoding="utf-8"))
    rig = {"id": k, "src": k + ".src.json", "name": e["name"], "pack": {"scale": scale, "root": [64, 120], "palette_png": ""},
           "skipAdditive": True, "plainMouth": True,   # 海嗣的 Mouth 附件是口器 / 花瓣（喷吐者头部、狂奔者颚、引痕者口器），不能按人脸嘴处理
           "_doc": "进阶杂兵「%s」（%s）：tools/spine_px_adv.py 生成" % (e["name"], e["src"])}
    if e.get("native2x"):
        rig["body"] = {"hip": "C_Hip", "root": "C_Hip"}   # 重摆姿势（poses）要髋骨名；目前只有凿冰人
    json.dump(rig, open(os.path.join(CFG, k + ".json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    pa = {}
    for name, a in acts.items():
        t = SPE.times(a)
        pa[name] = {"poses": a["poses"], "durations": [round(a["dur"] / a["n"], 4)] * a["n"]} if a.get("poses") else {"sample": {"anim": a["anim"], "times": t}, "durations": SPE.durs(a, t)}
    px = {"id": k, "rig": k + ".json", "tex_prefix": "e_" + k, "scale": scale, "canvas": e["canvas"], "dens": [2] if e.get("native2x") else [1],
          "colors": e.get("colors", 64), "palette_alpha": 230, "palette_protect": False,
          "outline": {"color": "#0a1418", "mix": 0.55}, "actions": pa, "keep_colors": e.get("keep", []),
          "_doc": "tools/spine_px_adv.py 生成，别手改"}
    json.dump(px, open(os.path.join(CFG, k + "_px.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


def render(aid, scale, acts, only=None):
    write_cfg(aid, scale, acts)
    cmd = [sys.executable, os.path.join(ROOT, "tools", "spine_px.py"), "adv_" + aid]
    if only:
        cmd += ["--only"] + only
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        raise SystemExit("%s 渲染失败\n%s\n%s" % (aid, r.stdout[-1500:], r.stderr[-1500:]))


def strips1x(aid, acts):
    """1 倍帧条（native2x 的条目读 @2x 原生帧条）"""
    nat = ADV[aid].get("native2x")
    size = ADV[aid]["canvas"] // (1 if nat else 2)
    sd = os.path.join(COMMON, "build", "spine_px", "adv_" + aid, "strips")
    out = {}
    for name in acts:
        im = Image.open(os.path.join(sd, "e_adv_%s_%s@%dx.png" % (aid, name, 2 if nat else 1))).convert("RGBA")
        out[name] = [im.crop((size * i, 0, size * (i + 1), size)) for i in range(im.width // size)]
    return out


def vis_h2x(img, fw, fh, frame=0):
    bb = img.crop((fw * frame, 0, fw * (frame + 1), fh)).getbbox()
    return bb[3] - bb[1]


def base_height(aid):
    e = ADV[aid]
    sp = theme_json(e["theme"], "enemy_pixels")[e["base"]]
    sub = "sami" if e["theme"] == "sami" else e["base"][2:]
    im = Image.open(os.path.join(ART, sub, e["base"] + "@2x.png")).convert("RGBA")
    return vis_h2x(im, *sp["frame_size"]), sp


def remains_tone(im):
    p = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = p[x, y]
            if a:
                h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
                r2, g2, b2 = colorsys.hsv_to_rgb(h, s * 0.8, v * 0.85)
                p[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)


def finish(aid, acts):
    e = ADV[aid]
    nat = 1 if e.get("native2x") else 2   # 帧条像素 → @2x 的倍数
    size = e["canvas"] // 2 * (2 // nat)
    pad = (e["canvas"] - 128) // 2
    ox, oy = (64 + pad) // nat, (120 + pad) // nat   # 帧条原点（1 倍条目 = @2x 原点 / 2）
    st = strips1x(aid, acts)
    bb = [f.getbbox() for fr in st.values() for f in fr if f.getbbox()]
    x0 = max(0, min(b[0] for b in bb) - 1)
    y0 = max(0, min(b[1] for b in bb) - 1)
    x1 = min(size, max(b[2] for b in bb) + 1)
    y1 = min(size, max(max(b[3] for b in bb), oy + 2) + 1)
    clip = sorted({n for n, fr in st.items() for f in fr if f.getbbox() and (f.getbbox()[0] <= 0 or f.getbbox()[1] <= 0 or f.getbbox()[2] >= size or f.getbbox()[3] >= size)})
    w, h = x1 - x0, y1 - y0
    key = key_of(aid)
    dst = dst_of(aid)
    os.makedirs(dst, exist_ok=True)
    spec = {}
    for name, fr in st.items():
        o1 = Image.new("RGBA", (w * len(fr), h))
        for i, f in enumerate(fr):
            o1.paste(f.crop((x0, y0, x1, y1)), (w * i, 0))
        if name == "remains":
            remains_tone(o1)
        o2 = o1.resize((o1.width * nat, o1.height * nat), Image.NEAREST)
        k = key if name == "idle" else "%s_%s" % (key, name)
        o2.save(os.path.join(dst, k + "@2x.png"))
        a = acts[name]
        t = SPE.times(a)
        ev = sorted({next((i for i, tt in enumerate(t) if tt >= et - 1e-3), len(t) - 1) for et in SPE.events(e["src"], a["anim"])})
        pix = {"anchor": [round((ox - x0) / w, 4), round((oy - y0) / h, 4)], "scale": 1.0, "preserve_palette": True,
               "frames": len(fr), "frame_size": [w * nat, h * nat]}
        spec[k] = {"pixels": pix, "src_anim": a["anim"]}
        if name != "remains":
            spec[k]["redraw"] = {"frames": len(fr), "event_frames": ev, "release_frame": None, "sample_times": t,
                                 "loop": a["loop"], "duration": a["dur"] if a["n"] > 1 else 0.12}
    ib = st["idle"][0].getbbox()
    return spec, {"frame_size_2x": [w * nat, h * nat], "idle_h_2x": (ib[3] - ib[1]) * nat, "clipped": clip}


def build(aid, no_render):
    e = ADV[aid]
    acts = resolve_acts(aid)
    bh, bsp = base_height(aid)
    nat = e.get("native2x")
    if nat:
        bh = e["fit_h2x"] / FIT   # 按干员口径定高（下面的判据 / 目标都按 bh 推）
    target = bh * FIT
    sf = os.path.join(CFG, "adv_%s_px.json" % aid)
    scale = jload(sf)["scale"] if os.path.exists(sf) else 0.16
    if not no_render:
        for it in range(4):
            render(aid, scale, {"idle": acts["idle"]}, ["idle"])
            st = strips1x(aid, {"idle": acts["idle"]})["idle"][0]
            hh = (st.getbbox()[3] - st.getbbox()[1]) * (1 if nat else 2)
            print("  %s 标定 %d：scale %.4f → 待机高 %d（目标 %.1f）" % (aid, it, scale, hh, target), flush=True)
            if bh * 1.05 <= hh <= bh * 1.1:
                break
            scale = round(scale * (target - 2) / max(1, hh - 2), 4)   # 描边约占 2 像素（@2x）
        render(aid, scale, acts)
    spec, info = finish(aid, acts)
    # 萨米基础型带运行时放大（雪怪小队 enemy_pixels.scale = 1.5）：进阶型照抄
    for k in spec:
        spec[k]["pixels"]["scale"] = 1.0 if nat else bsp.get("scale", 1.0)
    info.update({"id": aid, "name": e["name"], "src": e["src"], "theme": e["theme"], "base": e["base"], "scale": scale,
                 "base_idle_h_2x": bh, "ratio": round(info["idle_h_2x"] / bh, 3)})
    print("%s %s 框 %s 待机高 %d / 基础型 %d = %.3f%s" % (aid, e["name"], info["frame_size_2x"], info["idle_h_2x"], bh, info["ratio"],
                                                  " 贴边：" + ",".join(info["clipped"]) if info["clipped"] else ""), flush=True)
    return spec, info


def dump_like(path, d):
    raw = open(path, encoding="utf-8", newline="").read()
    nl = "\r\n" if "\r\n" in raw else "\n"
    s = json.dumps(d, ensure_ascii=False, indent=1).replace("\n", nl)
    if raw.endswith(nl):
        s += nl
    open(path, "w", encoding="utf-8", newline="").write(s)


def install():
    sp = jload(SPEC_OUT)["sprites"]
    for theme in ("deep_sea", "sami"):
        for fname, part in (("enemy_pixels", "pixels"), ("enemy_redraw", "redraw")):
            p = os.path.join(THEMES, theme, "data", fname + ".json")
            d = jload(p)
            n = 0
            for k, v in sp.items():
                if part not in v:
                    continue
                if k.startswith("e_sami_") and theme != "sami":
                    continue
                if d.get(k) != v[part]:
                    d[k] = v[part]
                    n += 1
            dump_like(p, d)
            print("%s/%s：写 %d 条" % (theme, fname, n))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--no-render", action="store_true")
    ap.add_argument("--install", action="store_true")
    a = ap.parse_args()
    if a.install and not a.ids:
        install()
        return
    old = jload(SPEC_OUT) if os.path.exists(SPEC_OUT) else {"_doc": "进阶杂兵帧条规格（tools/spine_px_adv.py 生成）", "sprites": {}, "enemies": {}}
    for aid in a.ids or list(ADV):
        spec, info = build(aid, a.no_render)
        key = key_of(aid)
        for kk in [x for x in old["sprites"] if x == key or x.startswith(key + "_")]:
            del old["sprites"][kk]
        old["sprites"].update(spec)
        old["enemies"][aid] = info
        json.dump(old, open(SPEC_OUT, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
    if a.install:
        install()


if __name__ == "__main__":
    main()

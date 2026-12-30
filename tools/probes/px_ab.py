"""改画法前后的画面对照（docs/449）：同 seed、同帧，两份代码（或只差一个旋钮）各跑一遍，逐像素比整屏截图。

  py -3.12 tools/probes/px_ab.py all --oldgame=<旧的 game 目录> [--only=mz1,sm2,…] [--n=50 --stride=12]      # CASES 里八组队伍（两个主题、后期 520 秒起，20 名干员都轮到）各比一遍
  py -3.12 tools/probes/px_ab.py <名字> --oldgame=… --op=irene --squad=ulpianus,specter_unchained --theme=sami [--t=520] [--n=40] [--stride=6]
        [--noise] [--seed=13] [--quality=mid] [--res=1280x720] [--timeout=420] [--snap] [-- 其它游戏参数…]
  py -3.12 tools/probes/px_ab.py ult --oldgame=… --only=irene,mizuki,… [--stride=3]    # 终结技测试台（run/ult_bench）里第一次放招：静置 1 秒 → 按下 → 放完再等 2.5 秒；结果在 build/px_ab/u_<干员>/

--snap：先把 game/ 复制到 build/_snap/ 再跑，跑的时候可以继续改代码。
--oldgame=<另一份 game 目录>：旧的那一边跑这份代码（改之前用 tools/probes/game_snap.py 存一份）。旧写法不留在代码里（docs/465 第二步），比画法就这么比。
--oldx=<游戏参数>：只加在旧的那一边（几个用 ; 隔开），比某个旋钮用，如 --oldx=--bal=render/fx_line_axis=0；--tag=<后缀>：结果另存一个目录。
--old / --new：两边的 g.opt_old，缺省都是 0；只有 game.gd 里还列着的 OPT_* 有用。
--noprog：不开成长拉满（缺省带 --maxprog），比中等成长的画面；配 --t=500 能盖到安全区收缩那一段。
--noise：旧的那一边再跑一次，旧对旧 = 噪声底（应当是 0）。为了能严格比到零差异：--clutterdbg=noparts 藏起显卡颗粒（落点每次随机）、
并把画面用的真实时钟换成按帧数走（core/wall.gd）；--bal=fx/grains=0 关掉 CPU 颗粒（按帧时自适应增减）。这两类颗粒不在比对范围内。
两边同时跑（各占一个 Godot 名额）。输出 build/px_ab/<名字>/{old,new,old2}/rec_*.png + result.json + worst.png（旧 / 新 / 差异放大）。
对局快进到 --t 再按 1/60 秒走（--rtfrom），所以两边局面逐帧相同；局面不同（画法影响了模拟）会表现成大片差异。
退出码：有一组没录全、超时或有脚本错误 = 1（那一组的「没有差异」不算数）；画面有差异不算失败，看打印。
"""
import json, os, sys, time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import godot_runner as gr  # noqa: E402

ULT_PRE = 60   # 终结技测试台：时间拨到 300 秒、静置 60 帧、按下时又拨回 300。从 300 秒起录 = 静置 60 帧 + 按下后全程（12-22 前从 300.95 起录，漏了按下后头 0.95 秒，多数干员的斩击正在那一段）。
# 配 --ub_once：放完一次就收工；接着放第二轮会把时间拨回去，上一次的画面状态变成「未来」的，两种画法对它处理不同，比出来是假差异


# 名字: [队长, 队友, 主题]（同 docs/449 §2 逐函数剖析的八组）
CASES = {
    "mz1": ["mizuki", "skadi,gladiia", "deep_sea"], "sm2": ["irene", "ulpianus,specter_unchained", "sami"],
    "mz3": ["logos", "wisadel,kaltsit", "deep_sea"], "sm4": ["eyjafjalla", "lappland,suzuran", "sami"],
    "mz5": ["hoshiguma", "saria,siege", "deep_sea"], "sm6": ["angelina", "lumen,exusiai", "sami"],
    "sm7": ["skalter", "texas,wisadel", "sami"], "mz8": ["wisadel", "exusiai,eyjafjalla", "deep_sea"],
}


def one(out, name, optold, o, extra):
    d = os.path.join(out, name)
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        if f.endswith(".png"):
            os.remove(os.path.join(d, f))
    t, n, st = float(o["t"]), int(o["n"]), int(o["stride"])
    shot = "--shotdir=" + d.replace(os.sep, "/")
    if o.get("ult"):
        args = [gr.find_godot(), "--path", o["game"], "--audio-driver", "Dummy", "--fixed-fps", "60", "--resolution", o["res"], "--", "--balance", "--realtime",
                "--bot=expert", "--seed=" + o["seed"], "--op=" + o["op"], "--squad=" + o["squad"], "--theme=" + o["theme"], "--quality=" + o["quality"], "--maxt=900",
                "--ultbench", "--ub_once", "--recframes=300,%d" % (ULT_PRE + (n - 1) * st + 1), "--recstride=%d" % st, shot, "--bal=fx/grains=0", "--clutterdbg=noparts", "--optold=%d" % optold] + extra
    else:
        args = [gr.find_godot(), "--path", o["game"], "--audio-driver", "Dummy", "--fixed-fps", "60", "--resolution", o["res"], "--",
            "--balance", "--realtime", "--nodeath", "--bot=expert", "--seed=" + o["seed"], "--op=" + o["op"], "--squad=" + o["squad"], "--theme=" + o["theme"],
            "--quality=" + o["quality"], *([] if o["noprog"] else ["--maxprog"]), "--rtfrom=%g" % t, "--maxt=%g" % (t + n * st / 60.0 + 3.0), "--recframes=%g,%d" % (t + 0.3, (n - 1) * st + 1),
            "--recstride=%d" % st, shot, "--bal=fx/grains=0", "--clutterdbg=noparts", "--optold=%d" % optold] + extra
    t0 = time.time()
    so, se, to = gr.run_godot(args, int(o["timeout"]))
    with open(os.path.join(out, name + ".log"), "w", encoding="utf-8") as fh:
        fh.write(so + "\n" + se)
    errs = gr.script_errors(so, se)
    got = len([f for f in os.listdir(d) if f.startswith("rec_") and f.endswith(".png")])
    want = ((ULT_PRE if o.get("ult") else 0) + (n - 1) * st) // st + 1
    if o.get("ult") and "ULTBENCH_AVG" in so and got > ULT_PRE // st + 20:
        want = got   # 放完一次自己收工：有多少张算多少张（两边张数要一样，report 里查）
    return {"name": name, "secs": round(time.time() - t0, 1), "timeout": to, "errors": errs[:5], "want": want, "frames": got}


def diff(out, a, b, save=None):
    from PIL import Image, ImageChops
    rows, worst = [], (-1, None)
    fs = sorted(f for f in set(os.listdir(os.path.join(out, a))) & set(os.listdir(os.path.join(out, b))) if f.startswith("rec_"))
    for f in fs:
        x = Image.open(os.path.join(out, a, f)).convert("RGB")
        y = Image.open(os.path.join(out, b, f)).convert("RGB")
        r, g, bl = ImageChops.difference(x, y).split()
        m = ImageChops.lighter(ImageChops.lighter(r, g), bl)
        h = m.histogram()
        n1, n8, n32 = sum(h[1:]), sum(h[9:]), sum(h[33:])
        mx = max((i for i, c in enumerate(h) if c), default=0)
        rows.append([f, n1, n8, n32, mx, m.getbbox()])
        if n8 * 1000 + n1 > worst[0]:
            worst = (n8 * 1000 + n1, f, x, y, m)
    if save and worst[1] and worst[0] > 0:
        _, f, x, y, m = worst
        w, hh = x.size
        im = Image.new("RGB", (w * 3, hh))
        im.paste(x, (0, 0))
        im.paste(y, (w, 0))
        im.paste(m.point(lambda v: min(255, v * 8)).convert("RGB"), (w * 2, 0))
        im.save(save)
    return rows


def report(name, out, res, noise):
    rows = diff(out, "old", "new", os.path.join(out, "worst.png"))
    rep = {"runs": res, "old_new": rows}
    if noise:
        rep["old_old"] = diff(out, "old", "old2")
    json.dump(rep, open(os.path.join(out, "result.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    head = " ".join("%s %.0fs %s帧%s%s%s" % (r["name"], r["secs"], r["frames"], "（应 %d，没录全）" % r["want"] if r["frames"] != r["want"] else "", " 超时" if r["timeout"] else "", " 脚本错误 %s" % r["errors"] if r["errors"] else "") for r in res)
    good = all(r["frames"] == r["want"] and not r["timeout"] and not r["errors"] for r in res) and len({r["frames"] for r in res}) == 1
    for lab, rr in [("旧对新", rows)] + ([("旧对旧", rep["old_old"])] if noise else []):
        bad = [x for x in rr if x[1]]
        print("%-6s %s | %s：%d 帧里 %d 帧有差异；每帧差异像素（>0 / >8 / >32 级）最大 %d / %d / %d，最大色差 %d" % (
            name, head, lab, len(rr), len(bad), max((x[1] for x in rr), default=0), max((x[2] for x in rr), default=0), max((x[3] for x in rr), default=0), max((x[4] for x in rr), default=0)))
        for x in sorted(bad, key=lambda x: -x[1])[:3]:
            print("         ", x)
    if not good:
        print("       **%s 这一组不算数：没录全、两边张数不同、超时或有脚本错误**" % name)
    sys.stdout.flush()
    return good


def main():
    av = sys.argv[1:]
    extra = av[av.index("--") + 1:] if "--" in av else []
    av = av[:av.index("--")] if "--" in av else av
    o = {"op": "skalter", "squad": "texas,exusiai", "theme": "deep_sea", "t": "520", "n": "50", "stride": "12", "seed": "13", "quality": "mid",
         "res": "1280x720", "timeout": "600", "old": "0", "new": "0", "only": "", "jobs": "2", "oldx": "", "tag": "", "oldgame": "", "noprog": "--noprog" in av}
    noise = "--noise" in av
    o["game"] = os.path.join(ROOT, "game")
    for x in av:
        if x.startswith("--") and "=" in x:
            k, v = x[2:].split("=", 1)
            o[k] = v
    if not (o["oldgame"] or o["oldx"] or noise or o["old"] != o["new"]):   # 两边一模一样，比了也白比
        print("没说旧的那一边是什么：写 --oldgame=<旧的 game 目录>，或 --oldx=<游戏参数>")
        return 1
    if o["oldgame"] and not os.path.exists(os.path.join(o["oldgame"], "project.godot")):
        print("--oldgame 不是 game 目录：" + o["oldgame"])
        return 1
    name = [x for x in av if not x.startswith("--")][0]
    cases = {name: [o["op"], o["squad"], o["theme"]]}
    if name == "all":
        cases = {k: v for k, v in CASES.items() if not o["only"] or k in o["only"].split(",")}
    if name == "ult":
        o["ult"] = "1"
        o["n"], o["stride"] = ("400" if o["n"] == "50" else o["n"]), ("3" if o["stride"] == "12" else o["stride"])
        cases = {"u_" + k: [k, "", o["theme"]] for k in o["only"].split(",") if k}
    lost = [k for k in o["only"].split(",") if k and name == "all" and k not in CASES]   # 写错组名 / 一组都没选上时不能悄悄「全过」
    if lost or not cases:
        print("没有这一组：" + ",".join(lost) if lost else "没有要比的组（ult 要写 --only=<干员>,…）")
        return 1
    if o["quality"] not in ("low", "mid", "high"):   # 画质写错时游戏照缺省跑
        print("没有这个画质：" + o["quality"])
        return 1
    for op, sq, th in cases.values():
        for x in [op] + [y for y in sq.split(",") if y]:   # 名字写错时游戏会悄悄换成水月，比出来是她自己和自己
            if not os.path.exists(os.path.join(ROOT, "game", "data", "characters", x + ".json")):
                print("没有这名干员：" + x)
                return 1
        if not os.path.exists(os.path.join(ROOT, "game", "themes", th, "theme.json")):   # 同上：主题写错会悄悄换成深海
            print("没有这个主题：" + th)
            return 1
    if "--snap" in av:
        if o["oldgame"] and os.path.realpath(o["oldgame"]) == os.path.realpath(os.path.join(gr.common_root(), "build", "_snap", "px_" + name, "game")):
            print("--oldgame 正是 --snap 要覆盖的那一份，换个名字另存")
            return 1
        from game_snap import snap
        o["game"] = snap("px_" + name)
    sides = [("old", int(o["old"])), ("new", int(o["new"]))] + ([("old2", int(o["old"]))] if noise else [])
    with ThreadPoolExecutor(int(o["jobs"])) as ex:
        futs = {}
        for k, (op, sq, th) in cases.items():
            out = os.path.join(gr.common_root(), "build", "px_ab", k + o["tag"])
            os.makedirs(out, exist_ok=True)
            for f in ("worst.png", "result.json"):   # 上一次留下的结果先删，免得和这次的混在一起
                if os.path.exists(os.path.join(out, f)):
                    os.remove(os.path.join(out, f))
            oo = dict(o, op=op, squad=sq, theme=th)
            og = dict(oo, game=o["oldgame"]) if o["oldgame"] else oo
            futs[k] = (out, [ex.submit(one, out, nm, bit, oo if nm == "new" else og, extra + ([x for x in o["oldx"].split(";") if x] if nm != "new" else [])) for nm, bit in sides])
        ok = [report(k, out, [f.result() for f in fs], noise) for k, (out, fs) in futs.items()]
    return 0 if all(ok) else 1


if __name__ == "__main__":
    sys.exit(main())

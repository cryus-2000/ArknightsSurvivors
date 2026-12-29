# -*- coding: utf-8 -*-
"""正式模式整局巡检（docs/463）：机器人用 Mode.PLAY 从开局玩到结算，两个主题 × 各条结局路线，出包前跑一遍。

为什么要有它：--balance 批跑和无头检查会跳过精英化实机演示、结算、终结技慢放、录入图鉴等只有正式局才有的画面。
12-29 萨米第一次精英化打包版整个退出，就是演示刷了一个萨米没有的敌人，批跑一次都没碰到。
编辑器版遇到脚本错误只打印一行、照跑；发行版直接退出。所以这里把每一行 SCRIPT ERROR 都算失败。

用法：
  python tools/autoplay_sweep.py                     # 两个主题 × 4 条结局路线 + 1 局倒下，每局换一名队长
  python tools/autoplay_sweep.py --theme sami --route abyss --op logos --seed 7
  python tools/autoplay_sweep.py --jobs 3            # 一次开几局
静音、窗口在屏幕外、临时存档（tools/godot_runner.py）。每局日志 build/check/autoplay/<主题>_<队长>_<路线>.txt。
全套都过、跑的时候 game/ 没有未提交的改动，就记一笔「这份内容查过了」，ship.py 发同样的内容时不再跑第二遍。
"""
import argparse, os, re, sys, time
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as gr

ROUTES = {"deep_sea": ["none", "knight", "heart", "memory", "die"], "sami": ["none", "winter", "abyss", "eternal", "die"]}
OPS = {"deep_sea": ["mizuki", "skadi", "irene", "exusiai", "logos"], "sami": ["ulpianus", "eyjafjalla", "lappland", "gladiia", "suzuran"]}
OUT = os.path.join(gr.ROOT, "build", "check", "autoplay")
BAD = re.compile(r"SCRIPT ERROR|SHADER ERROR|USER ERROR|Invalid (?:access|call|operands|type)|^ERROR:")
OK = re.compile(r"leaked at exit|still in use at exit|ObjectDB instances leaked|RID allocations|Texture with GL ID|PagedAllocator")   # 局里直接退出时的收尾提示，不是局内错误


def one(theme, op, route, seed, timeout):
    """route 写 die = 打到第 200 秒让队长真的倒下，看倒下演出和失败结算"""
    a = [gr.find_godot(), "--path", os.path.join(gr.ROOT, "game"), "--disable-vsync", "--fixed-fps", "60", "--resolution", "1280x720",
         "res://game.tscn", "--", "--god", "--autoplay", "--autoquit", "--allend",
         "--theme=" + theme, "--op=" + op, "--seed=%d" % seed]
    a += ["--mortal", "--dieat=200"] if route == "die" else ["--route=" + route]
    t0 = time.time()
    out, err, to = gr.run_godot(a, timeout)
    lines = (out + "\n" + err).splitlines()
    with open(os.path.join(OUT, "%s_%s_%s.txt" % (theme, op, route)), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    bad = [l.strip()[:200] for l in lines if BAD.search(l) and not OK.search(l)]
    done = [l for l in lines if "AUTOPLAY done" in l]
    last = [l for l in lines if "AUTOPLAY st=" in l][-1:]
    ok = bool(done) and not bad and not to
    print("%s %s · %s · %s（%d 秒）：%s" % ("通过" if ok else "失败", theme, op, route, time.time() - t0,
          done[0].split("AUTOPLAY ")[1] if done else "没走到结算" + ("（超时）" if to else "") + "；最后一行 " + (last[0] if last else "-")), flush=True)
    for l in dict.fromkeys(bad):
        print("    ×%d %s" % (bad.count(l), l), flush=True)
    return ok


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--theme"); ap.add_argument("--op"); ap.add_argument("--route")
    ap.add_argument("--seed", type=int, default=61); ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--timeout", type=int, default=1500)
    z = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    tree = "" if z.theme or z.op or z.route else gr.game_tree()
    jobs = []
    for th in ([z.theme] if z.theme else ["deep_sea", "sami"]):
        for i, rt in enumerate([z.route] if z.route else ROUTES[th]):
            jobs.append((th, z.op or OPS[th][i % 5], rt, z.seed + i, z.timeout))
    with ThreadPoolExecutor(z.jobs) as ex:
        res = list(ex.map(lambda j: one(*j), jobs))
    print("AUTOPLAY SWEEP %d 局，失败 %d" % (len(res), res.count(False)))
    if tree and all(res) and tree == gr.game_tree():   # 跑的途中改了代码也不算
        gr.mark_passed("autoplay", tree, "%d 局" % len(res))
    sys.exit(0 if all(res) else 1)


if __name__ == "__main__":
    main()

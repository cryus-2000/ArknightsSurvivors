"""web_pair.py <副本A> <副本B> [--reps=2] [--from=540] [--maxt=600] [--phone] [--a=<只给A的参数>] [--b=<只给B的参数>] -- <游戏参数…>
同一个副本也能和自己比，两边只差 --a / --b（多个参数用逗号隔开），不用为一个开关导出两份。
浏览器版的对跑（docs/50 §54.34）：两个测量副本同时开，假时钟让局面逐帧相同，只比主线程真正用掉的处理器时间。
显卡忙、别的程序抢处理器都不影响比较；单看绝对值不行，绝对帧时仍用 tools/perf_web.py run。
每遍把整段按 120 帧切块，逐块相减，给平均差和误差；先后开的次序每遍对调。遍数用双数，否则两半核心没换匀。
误差按「遍与遍之间」算，不按块算：同一个副本自己比自己，一遍能差 0.5–2 毫秒，整遍偏向一边，按块算的误差看不出来（docs/50 §54.36）。
所以差 2 毫秒以内的要跑 6 遍以上，或者先跑一次空对照看这台机器当时能分辨到多细。
"""
import ctypes
import json
import math
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import perf_web as pw  # noqa: E402


def curve(ref, tag):
    """[(第几帧, 累计处理器毫秒)]，只取快进结束以后"""
    out, on = [], False
    for ln in open(os.path.join(pw.BASE, ref, "out_%s.txt" % tag), encoding="utf-8", errors="replace"):
        if "PF RTFROM" in ln:
            on = True
        m = re.match(r"PF VC n=(-?\d+) task=([\d.]+)", ln)
        if on and m and int(m[1]) >= 0 and (not out or int(m[1]) > out[-1][0]):
            out.append((int(m[1]), float(m[2])))
    return out


def at(c, n):
    for (a, x), (b, y) in zip(c, c[1:]):
        if a <= n <= b:
            return x + (y - x) * (n - a) / (b - a)
    return None


def pin(mask):
    """把自己（和之后起的子进程）限在这些核心上：两边各占一半，免得后开的那个总分到挤的核心"""
    if os.name == "nt":
        k = ctypes.windll.kernel32
        k.GetCurrentProcess.restype = ctypes.c_void_p
        k.SetProcessAffinityMask(ctypes.c_void_p(k.GetCurrentProcess()), ctypes.c_size_t(mask))


def main():
    av = sys.argv[1:]
    k = av.index("--")
    game, av = av[k + 1:], av[:k]
    opt = dict(x[2:].split("=", 1) if "=" in x else (x[2:], "1") for x in av if x.startswith("--"))
    refs = [pw.commit_of(x) for x in av if not x.startswith("--")][:2]
    reps, t0, t1 = int(opt.get("reps", 2)), opt.get("from", "540"), opt.get("maxt", "600")
    dev = ["--mobile", "--dpr", "2", "--lowgpu"] if "phone" in opt else ["--desk", "1920x1080", "--dpr", "1"]
    alld, each = [], []
    for i in range(reps):
        ps = []
        n_cpu = os.cpu_count() or 2
        half = (1 << (n_cpu // 2)) - 1
        for j in ((0, 1) if i % 2 == 0 else (1, 0)):
            r = refs[j]
            own = [x for x in opt.get("ab"[j], "").split(",") if x]
            pin(half if (j + i + i // 2) % 2 == 0 else half << (n_cpu // 2))   # 每两遍里各占一次两半核心、各先开一次
            tag = "vp%d_%d_%d" % (os.getpid(), i, j)
            ps.append(subprocess.Popen([sys.executable, "-X", "utf8", os.path.join(pw.TOOLS, "perf_web.py"), "run", "--ref", r, "--tag", tag, "--vclock", *dev, "--",
                                        "--balance", "--perf", "--realtime", "--rtfrom=" + t0, "--maxt=" + t1, *game, *own],
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
        pin((1 << n_cpu) - 1)
        for p in ps:
            p.wait()
        c = [curve(r, "vp%d_%d_%d" % (os.getpid(), i, j)) for j, r in enumerate(refs)]
        if min(len(x) for x in c) < 4:
            print("第 %d 遍没记到" % (i + 1), [len(x) for x in c])
            continue
        lo, hi = max(x[0][0] for x in c) + 60, min(x[-1][0] for x in c)
        d, m = [], [0.0, 0.0]
        for n in range(lo, hi - 120, 120):
            v = [(at(x, n + 120) - at(x, n)) / 120.0 for x in c]
            d.append(v[0] - v[1])
            m[0] += v[0]
            m[1] += v[1]
        if not d:
            print("第 %d 遍重叠的帧太少 %d–%d" % (i + 1, lo, hi))
            continue
        a = sum(d) / len(d)
        print("第 %d 遍 第 %d–%d 帧 %d 块：处理器 毫秒/帧 %.2f → %.2f，省 %.2f（%.1f%%）" % (i + 1, lo, hi, len(d), m[0] / len(d), m[1] / len(d), a, 100 * a * len(d) / m[0]))
        bal = []
        for j, r in enumerate(refs):
            t = open(os.path.join(pw.BASE, r, "out_vp%d_%d_%d.txt" % (os.getpid(), i, j)), encoding="utf-8", errors="replace").read()
            q = re.findall(r"BALANCE (\{.*\})", t)
            bal.append(json.loads(q[-1]) if q else {})
        same = [x for x in ("kills", "level", "t") if bal[0].get(x) != bal[1].get(x)]
        print("    两边局面" + ("不同：%s" % [(x, bal[0].get(x), bal[1].get(x)) for x in same] if same else "相同（击杀 %s，等级 %s）" % (bal[0].get("kills"), bal[0].get("level"))))
        alld += d
        each.append(a)
    if len(each) > 1:
        a = sum(each) / len(each)
        sd = math.sqrt(sum((x - a) ** 2 for x in each) / (len(each) - 1))
        print("合计 %d 遍 %d 块：省 %.2f ± %.2f 毫秒/帧（按遍算；少于 4 遍只能看方向）" % (len(each), len(alld), a, 2 * sd / math.sqrt(len(each))))


if __name__ == "__main__":
    main()

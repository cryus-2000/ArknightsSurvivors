# -*- coding: utf-8 -*-
"""连打三局查内存漏（docs/465 第一步、docs/50 §55）：同一个进程里打三局，看打完的局有没有东西留在内存里放不掉。

为什么要有它：12-28 描边模块和特效平面互相抓着，每打一局多占 9–16 MB。显存、节点数都平稳，别的检查一个没报。
无头跑局不开特效层，看不到这类漏，所以这里开着画面跑：本机窗口在屏幕外、静音；云端没有显示器时自己起 Xvfb。

看两样，有一样不对就算失败：
  1. 第 3 局开头，第 1 局的脚本对象还有活着的（--leakprobe 的清单，会写明从哪条路径抓着）。和一局打多久没关系，主要靠它：
     把 12-28 那个漏放回去试过，每局 60 秒就报得出来，那时内存数字只多 0.2 MB；
  2. 第 2 局开头 → 第 3 局开头，静态内存多了 4 MB 以上。第 1 → 2 局那 100 多 MB 是常驻的贴图、字体缓存，不看。

用法：
  python tools/leak_check.py                        # 两个主题各三局，每局 60 秒（局内时间），本机一共约 1 分钟；ship.py 出包前会跑
  python tools/leak_check.py --theme sami --maxt 780   # 打满整局：只有最终 Boss 身上才有的漏要这样才看得到，慢得多
已知的：伊莎玛拉、偏执泡影打完各留两个对象（arch_lint 基线「互相抓着」），修好之前深海打满整局会报它们。
退出码 0 = 没漏。日志 build/check/leak/<主题>.txt。云端每天跑一次的写法见 docs/36 §7.8。
"""
import argparse, json, os, re, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as gr

OPS = {"deep_sea": "skadi", "sami": "ulpianus"}
MAX_MB = 4.0   # 漏的时候每局多 9–16 MB，不漏时 0–1.4 MB（docs/50 §55）
OUT = os.path.join(gr.ROOT, "build", "check", "leak")


def one(theme, op, maxt, timeout):
    a = [gr.find_godot(), "--audio-driver", "Dummy", "--path", os.path.join(gr.ROOT, "game"), "--disable-vsync", "--fixed-fps", "60", "--resolution", "1280x720"]
    if os.name != "nt":
        a += ["--rendering-driver", "opengl3"]
    a += ["--", "--balance", "--nruns=3", "--memlog", "--leakprobe", "--seed=5", "--theme=" + theme, "--op=" + op, "--maxt=%d" % maxt]
    t0 = time.time()
    out, err, to = gr.run_godot(a, timeout)
    with open(os.path.join(OUT, theme + ".txt"), "w", encoding="utf-8") as f:
        f.write(out + "\n" + err)
    mem = [float(x) for x in re.findall(r"PF MEMSTAGE ready_begin .*?static=([\d.]+)MB", out)]
    probes = [json.loads(x) for x in re.findall(r"PF LEAKPROBE marked=\d+ alive=\d+ (\{.*\})", out)]
    bad = []
    if len(mem) < 3 or len(probes) < 3:
        bad.append("只开了 %d 局，没量成%s" % (len(mem), "（超时）" if to else ""))
    else:
        if mem[2] - mem[1] > MAX_MB:
            bad.append("第 2 → 3 局开头多了 %.1f MB" % (mem[2] - mem[1]))
        left = {k: [p for p in v if p.startswith("#1 ")] for k, v in probes[2].items()}
        left = {k: v for k, v in left.items() if v}
        if left:
            bad.append("第 1 局的对象到第 3 局还活着：" + "；".join("%s ×%d（%s）" % (k or "内部类", len(v), v[0][3:]) for k, v in sorted(left.items(), key=lambda x: -len(x[1]))[:8]))
    errs = gr.script_errors(out, err)
    if errs:
        bad.append("脚本报错 %d 条：%s" % (len(errs), errs[0][:160]))
    print("%s %s · %s，每局 %d 秒（用时 %d 秒）：每局开头静态内存 %s MB%s" % ("失败" if bad else "通过", theme, op, maxt, time.time() - t0,
          " → ".join("%.1f" % x for x in mem) or "-", "".join("\n    " + b for b in bad)), flush=True)
    return not bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--theme", choices=list(OPS))
    ap.add_argument("--op")
    ap.add_argument("--maxt", type=int, default=60, help="每局打到第几秒（局内时间）")
    ap.add_argument("--timeout", type=int, default=3600)
    z = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    x = None
    if os.name != "nt" and not os.environ.get("DISPLAY"):
        x = subprocess.Popen(["Xvfb", ":97", "-screen", "0", "1280x720x24", "-nolisten", "tcp"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.environ["DISPLAY"] = ":97"
        time.sleep(2)
    try:
        ok = [one(t, z.op or OPS[t], z.maxt, z.timeout) for t in ([z.theme] if z.theme else OPS)]
    finally:
        if x:
            x.terminate()
    print("LEAK CHECK %d 组，失败 %d" % (len(ok), ok.count(False)))
    return 0 if all(ok) else 1


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main())

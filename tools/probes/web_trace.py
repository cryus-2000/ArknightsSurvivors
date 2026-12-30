"""web_trace.py <trace_*.json> [几段]：浏览器时间线里最长的几帧各花在哪（配 tools/perf_web.py run --trace A:D，docs/50 §54.34）。

一帧 = 主线程上一次 FireAnimationFrame。列出它里面和紧挨着它的垃圾回收、合成、提交等事件，再给整段的回收次数与总时长。
"""
import collections
import json
import sys


def main() -> None:
    ev = json.load(open(sys.argv[1], encoding="utf-8"))["traceEvents"]
    top = int(sys.argv[2]) if len(sys.argv) > 2 else 4
    X = [e for e in ev if e.get("ph") == "X" and "dur" in e]
    fr = [e for e in X if e["name"] == "FireAnimationFrame"]
    if not fr:
        print("没有 FireAnimationFrame", collections.Counter(e["name"] for e in ev).most_common(20))
        return
    key = collections.Counter((e["pid"], e["tid"]) for e in fr).most_common(1)[0][0]
    fr = sorted((e for e in fr if (e["pid"], e["tid"]) == key), key=lambda e: e["ts"])
    main_x = sorted((e for e in X if (e["pid"], e["tid"]) == key), key=lambda e: e["ts"])
    t0 = fr[0]["ts"]
    span = (fr[-1]["ts"] - t0) / 1e6
    print("帧 %d，%.1f 秒" % (len(fr), span))
    tot = collections.defaultdict(lambda: [0, 0.0, 0.0])
    for e in main_x:
        q = tot[e["name"]]
        q[0] += 1
        q[1] += e["dur"] / 1000.0
        q[2] = max(q[2], e["dur"] / 1000.0)
    print("主线程事件合计（次数 / 总毫秒 / 最长毫秒）")
    for k, q in sorted(tot.items(), key=lambda x: -x[1][1])[:24]:
        print("  %6d %9.1f %7.1f  %s" % (q[0], q[1], q[2], k))
    gaps = sorted(((b["ts"] - a["ts"], a, b) for a, b in zip(fr, fr[1:])), key=lambda x: -x[0])
    for g, a, b in gaps[:top]:
        print("== 第 %.2f 秒，这一帧到下一帧 %.1f ms" % ((a["ts"] - t0) / 1e6, g / 1000.0))
        for e in main_x:
            if e["ts"] < b["ts"] and e["ts"] + e["dur"] > a["ts"] and e["dur"] > 1500:
                print("     +%6.1f  %6.1f ms  %s" % ((e["ts"] - a["ts"]) / 1000.0, e["dur"] / 1000.0, e["name"]))


if __name__ == "__main__":
    main()

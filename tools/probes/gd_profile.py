# -*- coding: utf-8 -*-
"""函数级 GDScript 分析（12-22）：用引擎自带的脚本分析器量每个函数的自耗时 / 总耗时 / 每帧调用次数，可带原生调用次数。

  py -3.12 tools/probes/gd_profile.py <名字> [--native] [--from=540] [--dur=20] [--port=6107] [--timeout=600] [--snap] -- <游戏参数…>

做法：以 --remote-debug 起 Godot（经 tools/godot_runner.run_godot：静音、屏幕外、不抢焦点、守并发上限），
本脚本当调试端：看到「PF RTFROM」（快进结束、进入真实步长）后开分析器，过 --dur 秒（对局时间按 60 帧 / 秒算帧数）关掉，收累计值。
快进段不开分析器。结果写 build/gdprof/<名字>.json 和 <名字>.md（按自耗时排）。

读数注意：分析器给每次脚本函数调用加两次取时，小函数会被放大；--native 再给每次引擎调用拼字符串，耗时失真很大，只看次数。
所以：找热点用不带 --native 的自耗时占比；找「每帧多少次引擎调用」用带 --native 的次数；净收益仍要同局轮换（docs/spec/perf.md §5）。
"""
import json, os, socket, struct, sys, threading, time

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import godot_runner as gr

OUT = os.path.join(gr.common_root(), "build", "gdprof")


# ---------------------------------------------------------------- Variant 编解码（只做调试协议用到的类型）

class R:
    def __init__(self, b):
        self.b = b
        self.i = 0

    def u32(self):
        v = struct.unpack_from("<I", self.b, self.i)[0]
        self.i += 4
        return v

    def s(self):
        n = self.u32()
        v = self.b[self.i:self.i + n].decode("utf-8", "replace")
        self.i += n + (-n % 4)
        return v

    def raw(self, fmt):
        v = struct.unpack_from("<" + fmt, self.b, self.i)
        self.i += struct.calcsize("<" + fmt)
        return v

    def _ctype(self, k):
        if k == 1:
            self.u32()
        elif k in (2, 3):
            self.s()

    def var(self):
        h = self.u32()
        t, f64 = h & 0xFF, bool(h & 0x10000)
        if t == 0:
            return None
        if t == 1:
            return bool(self.u32())
        if t == 2:
            return self.raw("q" if f64 else "i")[0]
        if t == 3:
            return self.raw("d" if f64 else "f")[0]
        if t in (4, 21):
            return self.s()
        n = {5: 2, 7: 4, 9: 3, 11: 6, 12: 4, 14: 4, 15: 4, 16: 6, 17: 9, 18: 12, 19: 16}.get(t)
        if n:
            return self.raw(("d" if f64 else "f") * n)
        n = {6: 2, 8: 4, 10: 3, 13: 4}.get(t)
        if n:
            return self.raw("i" * n)
        if t == 20:
            return self.raw("ffff")
        if t == 23:
            return self.raw("Q")[0]
        if t == 27:
            self._ctype((h >> 16) & 3)
            self._ctype((h >> 18) & 3)
            return {str(self.var()): self.var() for _ in range(self.u32() & 0x7FFFFFFF)}
        if t == 28:
            self._ctype((h >> 16) & 3)
            return [self.var() for _ in range(self.u32() & 0x7FFFFFFF)]
        if t == 29:
            n = self.u32()
            v = self.b[self.i:self.i + n]
            self.i += n + (-n % 4)
            return v
        if t == 34:
            return [self.s().rstrip("\0") for _ in range(self.u32())]
        if t in (30, 31, 32, 33):
            return list(self.raw({30: "i", 31: "q", 32: "f", 33: "d"}[t] * self.u32()))
        raise ValueError("variant 类型 %d 没写解码" % t)


def enc(v):
    if v is None:
        return struct.pack("<I", 0)
    if isinstance(v, bool):
        return struct.pack("<II", 1, int(v))
    if isinstance(v, int):
        return struct.pack("<Ii", 2, v)
    if isinstance(v, str):
        b = v.encode("utf-8")
        return struct.pack("<II", 4, len(b)) + b + b"\0" * (-len(b) % 4)
    if isinstance(v, (list, tuple)):
        return struct.pack("<II", 28, len(v)) + b"".join(enc(x) for x in v)
    raise TypeError(type(v))


# ---------------------------------------------------------------- 调试端

class Dbg(threading.Thread):
    def __init__(self, port, frames, native, wait_mark):
        super().__init__(daemon=True)
        self.srv = socket.create_server(("127.0.0.1", port))
        self.frames_want, self.native, self.wait_mark = frames, native, wait_mark
        self.sig, self.total, self.frames, self.errors = {}, None, [], []
        self.on = False
        self.done = False
        self.sock = None

    def send(self, msg, data):
        b = enc([msg, 1, data])
        self.sock.sendall(struct.pack("<I", len(b)) + b)

    def _recv(self, n):
        out = b""
        while len(out) < n:
            c = self.sock.recv(min(1 << 20, n - len(out)))
            if not c:
                raise EOFError
            out += c
        return out

    def run(self):
        self.sock, _ = self.srv.accept()
        try:
            if not self.wait_mark:
                self._start()
            while True:
                n = struct.unpack("<I", self._recv(4))[0]
                try:
                    m = R(self._recv(n)).var()
                except (ValueError, struct.error) as e:
                    self.errors.append("解码：%s" % e)
                    continue
                self._on(m[0], m[-1])
        except (EOFError, OSError):
            pass

    def _start(self):
        self.on = True
        self.send("profiler:servers", [True, [512, self.native]])

    def _on(self, msg, d):
        if msg == "output":
            if self.wait_mark and not self.on and not self.done and any("PF RTFROM" in str(s) for s in d[0]):
                self._start()
        elif msg == "debug_enter":   # 脚本报错会停在断点：记下来、继续跑
            self.errors.append("断点：%s" % (d,))
            self.send("continue", [])
        elif msg == "error":
            if len(d) > 9 and not d[9]:   # d[9] = 是否警告；脚本编译警告很多，不记
                self.errors.append("报错：%s" % (d[4:9],))
        elif msg == "servers:function_signature":
            self.sig[d[1]] = d[0]
        elif msg == "servers:profile_frame" and self.on:
            self.frames.append(self._frame(d))
            if len(self.frames) >= self.frames_want:
                self.on, self.done = False, True
                self.send("profiler:servers", [False, []])
        elif msg == "servers:profile_total":
            self.total = self._frame(d)

    @staticmethod
    def _frame(d):
        f = {"frame_time": d[1], "process": d[2], "physics": d[3], "script": d[5], "servers": {}, "fn": []}
        i = 7
        for _ in range(d[6]):
            name, n = d[i], d[i + 1]
            i += 2
            f["servers"][name] = {d[i + 2 * k]: d[i + 2 * k + 1] for k in range(n // 2)}
            i += n
        n = d[i]
        i += 1
        f["fn"] = [d[i + 5 * k:i + 5 * k + 5] for k in range(n // 5)]   # [签名号, 次数, 自耗时, 总耗时, 原生耗时]
        return f


def rows_of(frames, sig):
    """逐帧累加成每帧均值（只含每帧按总耗时排前 512 的函数，尾巴可忽略）"""
    nf = max(1, len(frames))
    agg = {}
    for f in frames:
        for s, c, st, tt, it in f["fn"]:
            a = agg.setdefault(sig.get(s, "?%s" % s), [0, 0.0, 0.0, 0.0])
            a[0] += c
            a[1] += st
            a[2] += tt
            a[3] += it
    return sorted(({"fn": k, "calls": v[0] / nf, "self_ms": v[1] * 1000 / nf, "total_ms": v[2] * 1000 / nf, "native_ms": v[3] * 1000 / nf}
                   for k, v in agg.items()), key=lambda r: -r["self_ms"])


def report(name, dbg, args):
    dbg.frames = dbg.frames[3:]   # 开分析器那一刻正在跑的函数没有起始时刻，会把整段运行时间算进去：丢掉头 3 帧
    nf = max(1, len(dbg.frames))
    script = sum(f["script"] for f in dbg.frames)
    rows = rows_of(dbg.frames, dbg.sig)
    top = sorted(dbg.frames, key=lambda f: -f["script"])[:max(1, nf // 20)]   # 最重的 5% 帧单独一份：终结技 / 技能尖峰看这里，不被平均摊薄
    peak = {"frames": len(top), "script_ms": sum(f["script"] for f in top) * 1000 / len(top) if dbg.frames else 0.0, "rows": rows_of(top, dbg.sig)[:160]}
    ft = sorted(f["frame_time"] * 1000 for f in dbg.frames)
    head = {"name": name, "args": args, "frames": len(dbg.frames), "native": dbg.native, "script_ms": script * 1000 / nf,
            "ft_mean": sum(ft) / nf, "ft_p50": ft[nf // 2] if ft else 0, "ft_p95": ft[int(nf * 0.95)] if ft else 0, "errors": dbg.errors[:20]}
    os.makedirs(OUT, exist_ok=True)
    json.dump({"head": head, "rows": rows, "peak": peak}, open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    md = ["# %s" % name, "", "%d 帧，脚本 %.2f ms / 帧，帧时均值 %.2f / P50 %.2f / P95 %.2f（分析器开着，绝对值偏大）" %
          (head["frames"], head["script_ms"], head["ft_mean"], head["ft_p50"], head["ft_p95"]), "",
          "| 函数 | 自耗时 ms/帧 | 占脚本 | 总耗时 ms/帧 | 次数/帧 | 单次 µs |", "|---|---|---|---|---|---|"]
    for r in rows[:220]:
        md.append("| %s | %.3f | %.1f%% | %.3f | %.1f | %.2f |" % (r["fn"], r["self_ms"], 100 * r["self_ms"] / max(1e-9, head["script_ms"]), r["total_ms"],
                                                                  r["calls"], 1000 * r["self_ms"] / max(1e-9, r["calls"])))
    open(os.path.join(OUT, name + ".md"), "w", encoding="utf-8").write("\n".join(md) + "\n")
    print("\n".join(md[:70]))
    if dbg.errors:
        print("报错 / 断点 %d 条，前几条：" % len(dbg.errors), *dbg.errors[:5], sep="\n  ")


def main():
    a = sys.argv[1:]
    cut = a.index("--") if "--" in a else len(a)
    opt = {x.split("=", 1)[0]: (x.split("=", 1)[1] if "=" in x else "1") for x in a[:cut] if x.startswith("--")}
    name = [x for x in a[:cut] if not x.startswith("--")][0]
    game = a[cut + 1:]
    port = int(opt.get("--port", "6107"))
    gamedir = opt.get("--game", os.path.join(ROOT, "game"))   # --game=<目录>：用现成的副本（几组一起跑时共用一份）
    if "--snap" in opt:   # 先复制一份再跑，跑的时候可以继续改代码
        from game_snap import snap
        gamedir = snap("prof_" + name)
    frames = int(float(opt.get("--dur", "20")) * 60)
    dbg = Dbg(port, frames, "--native" in opt, any(x.startswith("--rtfrom=") for x in game))
    dbg.start()
    eng = ["--headless"] if "--headless" in opt else []
    t0 = time.time()
    args = [gr.find_godot()] + eng + ["--path", gamedir, "--remote-debug", "tcp://127.0.0.1:%d" % port, "--fixed-fps", "60",
                                      "--resolution", opt.get("--res", "1280x720"), "--"] + game
    out, err, to = gr.run_godot(args, float(opt.get("--timeout", "600")))
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, name + ".log"), "w", encoding="utf-8").write(out + "\n==== stderr\n" + err)
    time.sleep(0.5)
    print("用时 %.0f 秒，超时 %s，收到 %d 帧" % (time.time() - t0, to, len(dbg.frames)))
    report(name, dbg, game)


if __name__ == "__main__":
    main()

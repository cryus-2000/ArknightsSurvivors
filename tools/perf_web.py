"""网页帧时测量（docs/50 §17.1 / §16.6 口径的可复用版，10-24 粒子化会话；原测试会话 scratchpad 里的脚本已随清理丢失）。

  python tools/perf_web.py export [--ref HEAD]                 # 导出测量副本到 build/_perfweb/<提交>/（只导一次，同提交复用）
  python tools/perf_web.py run --ref HEAD --tag x -- <游戏参数…>   # 起本地服务 + 独立 Edge（屏幕外 / 副屏），收 PERF / BALANCE 行
      例：-- --balance --perf --realtime --rtfrom=360 --maxt=600 --nodeath --seed=1 --op=mizuki --norecruit --bot=expert --quality=mid --matab=60
      引擎参数（--fixed-fps 60 等）写在游戏参数前面、用 -- 分开，与桌面相同：-- --fixed-fps 60 -- --balance …

测量副本与发布版的差别（只在副本里改，不进仓库）：
  1. 发布版也读命令行参数：`OS.get_cmdline_user_args() if OS.is_debug_build() else …` 一律改为直接读（--bal= / --perf / 测试静音都靠它）；
  2. 网页参数从网址 ?a=<参数>（可多个）进 GODOT_CONFIG.args；
  3. requestAnimationFrame 换 MessageChannel（不被显示器刷新率卡在 16.7 / 33.3 两档，量到的是真实帧耗时，同 §16.6）；
  4. console.log / console.error 另 POST 回本地服务，按行写进 build/_perfweb/<提交>/out_<tag>.txt。
仍带发布版的 WebGL 状态缓存 gl_state.js（§21），不带分片加载器（本地直接读 index.pck / index.wasm）。
Edge 用独立用户目录、关后台节流；窗口放副屏或屏幕外（同 godot_runner）；结束后按 PID 结束这一棵 Edge 进程树。
"""
import argparse, http.server, io, json, os, re, shutil, socket, subprocess, sys, tarfile, threading, time, urllib.parse

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import godot_runner as gr
import release_slim

ROOT = os.path.dirname(TOOLS)
BASE = os.path.join(gr.common_root(), "build", "_perfweb")
EDGE = os.environ.get("PERFWEB_BROWSER") or r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
# 12-15（docs/443）：Linux 云机（GCP 无显卡）用 PERFWEB_BROWSER=chromium + PERFWEB_EXTRA="--headless=new --no-sandbox ..."，只看相对差
EXTRA = [x for x in os.environ.get("PERFWEB_EXTRA", "").split() if x]
ARGS_RE = re.compile(r"OS\.get_cmdline_user_args\(\) if OS\.is_debug_build\(\) else PackedStringArray\(\)")
RAF_JS = """<script>
if(new URLSearchParams(location.search).get("gldepth")==="1")window.__syGLDepth=1;
// 假时钟（12-30，--vclock，docs/50 §54.34）：每帧正好走 1/60 秒，同种子的两个版本打出一模一样的局面；一帧里每读一次钟多走一点点，按时间预算的循环才停得下来
(function(){if(new URLSearchParams(location.search).get("vclock")!=="1")return;var v=performance.now(),k=0,d0=Date.now()-v;window.__realNow=performance.now.bind(performance);window.__vN=0;
performance.now=function(){k+=0.0002;return v+k;};Date.now=function(){return Math.floor(d0+v+k);};window.__vTick=function(){v+=1000/60;k=0;window.__vN++;};
var L=console.log;console.log=function(m){if(String(m).indexOf("PF RTFROM")===0)window.__vR=window.__vN;return L.apply(console,arguments);};})();
(function(){var ch=new MessageChannel(),q=[];ch.port1.onmessage=function(){if(window.__vTick)window.__vTick();var t=performance.now(),a=q;q=[];for(var i=0;i<a.length;i++)a[i](t);};
window.requestAnimationFrame=function(cb){q.push(cb);if(q.length===1)ch.port2.postMessage(0);return q.length;};window.cancelAnimationFrame=function(){};
var buf=[],send=function(){if(!buf.length)return;var b=buf.join("\\n");buf=[];fetch("/log",{method:"POST",body:b}).catch(function(){});};
setInterval(send,1000);var wrap=function(k){var o=console[k];console[k]=function(){var s=Array.prototype.join.call(arguments," ");
if(/^(PERF|PF |BALANCE|TRACE|SCRIPT ERROR|ERROR|USER ERROR|BOSSACTS)/.test(s)||k!=="log"){buf.push(s);if(/^(PERF|BALANCE|PF FTDONE|BOSSACTS END)/.test(s))send();}return o.apply(console,arguments);};};
wrap("log");wrap("error");wrap("warn");})();
// 未捕获异常 / wasm 中止（12-11 合约帧率：满选局游戏循环停了却没有任何错误行）：一律打成 JSERR 行送回
window.addEventListener("error",function(e){console.error("JSERR "+(e.message||"")+" @"+(e.filename||"")+":"+(e.lineno||0)+" "+((e.error&&e.error.stack)||"").slice(0,600));});
window.addEventListener("unhandledrejection",function(e){var r=e.reason;console.error("JSERR rejection "+((r&&(r.stack||r.message))||String(r)).slice(0,600));});
(function(){if(new URLSearchParams(location.search).get("glcount")!=="1")return;var P=WebGL2RenderingContext.prototype,c={},f=0,t0=performance.now();
["createVertexArray","drawElements","drawArrays","drawElementsInstanced","drawArraysInstanced","bufferData","bufferSubData","texSubImage2D","texImage2D","useProgram","uniform4fv","uniformMatrix4fv","bindTexture","copyTexSubImage2D","generateMipmap","readPixels"].forEach(function(k){var o=P[k];if(!o)return;P[k]=function(){c[k]=(c[k]||0)+1;return o.apply(this,arguments);};});
var rr=window.requestAnimationFrame;window.requestAnimationFrame=function(cb){return rr(function(t){f++;var n=performance.now();if(n-t0>=5000){var s=[];for(var k in c)s.push(k+"="+(c[k]/f).toFixed(1));console.log("PF GLC frames="+f+" "+s.join(" "));c={};f=0;t0=n;}cb(t);});};})();
// 逐秒帧数 + wasm 线性内存（12-01 改：原来钩 WebAssembly.Memory 构造函数恒为 0——Godot 的 wasm 内存是模块自己导出的、不经 JS 构造；
// 改读 perf_probe.js 在实例化时记下的 window.__syWasm）；输出 PF W <本秒帧数> <当前容量 MB> <峰值 MB>
(function(){var mx=0,cnt=0,t0=performance.now();
var rr=window.requestAnimationFrame;window.requestAnimationFrame=function(cb){return rr(function(t){cnt++;var n=performance.now();
if(n-t0>=1000){var f=cnt*1000/(n-t0);cnt=0;t0=n;var m=window.__syWasm,c=m&&m.buffer?m.buffer.byteLength:0;mx=Math.max(mx,c);console.log("PF W "+f.toFixed(1)+" "+(c/1048576).toFixed(0)+" "+(mx/1048576).toFixed(0));}cb(t);});};})();
</script>"""


def commit_of(ref):
    if os.path.isfile(os.path.join(BASE, ref, "index.pck")):
        return ref   # 直接给副本目录名（手工改过的对照副本，如 <提交>_snd）
    r = subprocess.run(["git", "-C", ROOT, "rev-parse", "--short=9", ref], capture_output=True, text=True)
    if r.returncode != 0 and re.fullmatch(r"[0-9a-f]{9,40}", ref):
        return ref[:9]   # 云机浅拉没有这个提交：测量副本已从桶里下载到 build/_perfweb/<提交>（docs/443）
    r.check_returncode()
    return r.stdout.strip()


_LOCKS = []


def export(ref):
    c = commit_of(ref)
    # PERFWEB_DEBUG=1：用调试版网页模板导出（引擎 Memory 记账 OS.get_static_memory_usage 只有调试版有数，wasm 堆分项用，docs/50 §50），
    # 放在 <提交>_dbg，和发布版测量副本分开
    if os.environ.get("PERFWEB_DEBUG") == "1":
        c = c + "_dbg"
    out = os.path.join(BASE, c)
    if os.path.exists(os.path.join(out, "index.pck")):
        return out
    work = os.path.join(BASE, "_src_" + c)
    # 同一版正在导出时不许再来一遍：下面会先清空源码副本，正在导入的那份被删空，引擎卡死，共用导入缓存也跟着没了（12-30 踩过）
    lock = os.path.join(BASE, "_src_%s.lock" % c)
    os.makedirs(BASE, exist_ok=True)
    try:
        lf = open(lock, "a+")
        if os.name == "nt":
            import msvcrt
            lf.seek(0)
            msvcrt.locking(lf.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(lf, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        sys.exit("%s 正在导出，等它完再量" % c)
    _LOCKS.append(lf)   # 进程结束时系统自动放开
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    data = subprocess.run(["git", "archive", "--format=tar", commit_of(ref), "game", "art/incoming"], cwd=ROOT, stdout=subprocess.PIPE, check=True).stdout
    tarfile.open(fileobj=io.BytesIO(data)).extractall(work, filter="data")
    n = 0
    for dp, _, fs in os.walk(os.path.join(work, "game", "scripts")):
        for f in fs:
            if f.endswith(".gd"):
                p = os.path.join(dp, f)
                s = open(p, encoding="utf-8").read()
                s2, k = ARGS_RE.subn("OS.get_cmdline_user_args()", s)
                if k:
                    open(p, "w", encoding="utf-8", newline="").write(s2)
                    n += k
    print("[副本] 发布版读命令行：改了 %d 处" % n)
    # 11-06 起发行包不带开发脚本（be9da95f8 autotest 开发版守卫、f7b624eea 导出预设排除 autotest / bot 等）：
    # 测量副本要靠它们跑 --balance 机器人局，副本里放回（docs/305；不放回时网页局停在启动页、一行 PERF 都没有）
    gd = os.path.join(work, "game", "scripts", "game.gd")
    s = open(gd, encoding="utf-8").read()
    s2 = s.replace('load("res://scripts/run/autotest.gd").new(self) if OS.is_debug_build() else null', 'load("res://scripts/run/autotest.gd").new(self)')
    if s2 == s and "autotest.gd\").new(self) if OS.is_debug_build()" in s:
        sys.exit("game.gd 的 autotest 守卫写法变了，测量副本放不回 autotest")
    open(gd, "w", encoding="utf-8", newline="").write(s2)
    ep = os.path.join(work, "game", "export_presets.cfg")
    s = open(ep, encoding="utf-8").read()
    for dev in ["scripts/run/autotest.gd*", "scripts/core/bot.gd*", "scripts/run/motion_shot.gd*", "scripts/run/outwin_probe.gd*", "scripts/run/ult_bench.gd*", "scripts/screens/ak_mock.gd*"]:
        s = s.replace(", " + dev, "")
    open(ep, "w", encoding="utf-8", newline="").write(s)
    art_src = os.path.join(work, "art", "incoming")
    art_dst = os.path.join(work, "game", "art", "incoming")
    os.makedirs(art_dst, exist_ok=True)
    sib = set(os.listdir(art_src))
    for f in os.listdir(art_src):
        if f.lower().endswith(".png") and os.path.isfile(os.path.join(art_src, f)) and not release_slim.is_review_art(f) and not release_slim.is_fallback_2x(f, sib):
            shutil.copy2(os.path.join(art_src, f), art_dst)
    gpath = os.path.join(work, "game")
    release_slim.prune_game_art(gpath, drop_fallback=True)   # 已搬进 game/art 的回退条同样不带（docs/189）
    tmp = os.path.join(BASE, "_out_" + c)
    shutil.rmtree(tmp, ignore_errors=True)
    os.makedirs(tmp)
    import web_music   # 长配乐出包（同发布包，docs/319 §12）
    print("[副本] " + web_music.report(web_music.externalize(gpath, tmp)))
    import web_half   # 半分辨率贴图（同发布包，docs/319 §16）
    print("[副本] " + web_half.report(web_half.make(gpath)))
    exe = gr.find_godot()
    # 导入缓存（11-17）：各次导出共用一份 .godot（导入结果按源文件 md5 判断，只重导改过的），省掉每次 10 多分钟的全量导入
    icache = os.path.join(BASE, "_importcache", ".godot")
    if os.path.isdir(icache) and not os.path.exists(os.path.join(gpath, ".godot")):
        shutil.copytree(icache, os.path.join(gpath, ".godot"))
    subprocess.run([exe, "--headless", "--path", gpath, "--import"], capture_output=True)
    try:
        if os.path.isdir(os.path.join(gpath, ".godot", "imported")):   # 没有新的导入结果就留着旧缓存
            shutil.rmtree(icache, ignore_errors=True)
            shutil.copytree(os.path.join(gpath, ".godot"), icache)
    except OSError as e:
        print("[副本] 导入缓存没存上：%s" % e)
    p = subprocess.run([exe, "--headless", "--path", gpath, "--export-debug" if os.environ.get("PERFWEB_DEBUG") == "1" else "--export-release", "Web", os.path.join(tmp, "index.html")], capture_output=True, text=True, encoding="utf-8", errors="replace")
    if not os.path.exists(os.path.join(tmp, "index.pck")):
        print(p.stdout[-3000:], p.stderr[-3000:])
        sys.exit("导出失败")
    sys.path.insert(0, os.path.join(TOOLS, "web"))
    import engine_patch
    engine_patch.patch_index_js(os.path.join(tmp, "index.js"))   # 同发布包（docs/50 §40）
    html = open(os.path.join(tmp, "index.html"), encoding="utf-8").read()
    gl = open(os.path.join(TOOLS, "web", "gl_mem.js"), encoding="utf-8").read() + "\n"   # 显存估算（只测量副本，docs/50 §46）：先于 gl_state 钩原型
    gl += open(os.path.join(TOOLS, "web", "gl_state.js"), encoding="utf-8").read()
    gl += "\n" + open(os.path.join(TOOLS, "web", "power.js"), encoding="utf-8").read()   # 页面隐藏挂起音频（同发布版，docs/50 §33）
    gl += "\n" + open(os.path.join(TOOLS, "web", "web_music.js"), encoding="utf-8").read()   # 出包配乐（同发布版，docs/319 §12）
    gl += "\n" + open(os.path.join(TOOLS, "web", "perf_probe.js"), encoding="utf-8").read()   # 性能自检浮层的 WASM 内存读数（同发布版）
    html = html.replace("<head>", "<head>\n" + RAF_JS + "\n<script>\n" + gl + "\n</script>", 1)
    html, k = re.subn(r'"args":\s*\[\]', '"args":new URLSearchParams(location.search).getAll("a")', html)
    if k != 1:
        sys.exit("index.html 里找不到 \"args\":[]（Godot 网页模板变了？）")
    open(os.path.join(tmp, "index.html"), "w", encoding="utf-8").write(html)
    shutil.rmtree(out, ignore_errors=True)
    os.rename(tmp, out)
    shutil.rmtree(work, ignore_errors=True)
    print("[导出] %s  pck %.1f MB" % (out, os.path.getsize(os.path.join(out, "index.pck")) / 1e6))
    return out


# ---------------------------------------------------------------- 低配模拟（docs/50 §28）：DevTools 协议（CPU 节流 / 手机视口 / 触屏）
def _ws_connect(url):
    """最小 WebSocket 客户端（只发文本帧、收文本帧，够 DevTools 用；不引第三方库）"""
    import base64, struct
    u = urllib.parse.urlparse(url)
    s0 = socket.create_connection((u.hostname, u.port), timeout=10)
    s = _Sock(fileno=s0.detach())   # 子类才能挂属性（cmd）
    s.settimeout(30)
    key = base64.b64encode(os.urandom(16)).decode()
    s.sendall(("GET %s HTTP/1.1\r\nHost: %s:%d\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: %s\r\nSec-WebSocket-Version: 13\r\n\r\n"
               % (u.path, u.hostname, u.port, key)).encode())
    buf = b""
    while b"\r\n\r\n" not in buf:
        buf += s.recv(4096)

    def send(obj):
        data = json.dumps(obj).encode()
        hdr = bytearray([0x81])
        n = len(data)
        if n < 126:
            hdr.append(0x80 | n)
        elif n < 65536:
            hdr.append(0x80 | 126)
            hdr += struct.pack(">H", n)
        else:
            hdr.append(0x80 | 127)
            hdr += struct.pack(">Q", n)
        mask = os.urandom(4)
        hdr += mask
        s.sendall(bytes(hdr) + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))

    def recv():
        def rd(k):
            out = b""
            while len(out) < k:
                c = s.recv(k - len(out))
                if not c:
                    raise OSError("closed")
                out += c
            return out
        b0, b1 = rd(2)
        n = b1 & 0x7F
        if n == 126:
            n = struct.unpack(">H", rd(2))[0]
        elif n == 127:
            n = struct.unpack(">Q", rd(8))[0]
        return rd(n).decode("utf-8", "replace")
    return s, send, recv


class _Sock(socket.socket):
    pass


def _cdp_setup(port, url, throttle, mobile, throttle_late=False, dpr=3, vw=844, vh=390, desk=None):
    """等 Edge 起来，按需开 CPU 节流 / 手机视口 + 触屏，再导航到游戏页（先设好再加载，游戏启动时就认成触屏设备）"""
    t0 = time.time()
    tgt = None
    while time.time() - t0 < 30 and tgt is None:
        try:
            import urllib.request
            lst = json.loads(urllib.request.urlopen("http://127.0.0.1:%d/json" % port, timeout=2).read())
            tgt = next((x for x in lst if x.get("type") == "page"), None)
        except Exception:
            time.sleep(0.5)
    if tgt is None:
        print("[网页] DevTools 连不上，按不节流跑")
        return None
    s, send, recv = _ws_connect(tgt["webSocketDebuggerUrl"])
    mid = [0]

    def cmd(method, params=None):
        mid[0] += 1
        send({"id": mid[0], "method": method, "params": params or {}})
        while True:
            m = json.loads(recv())
            if m.get("id") == mid[0]:
                return m
    if throttle and throttle > 1 and not throttle_late:
        cmd("Emulation.setCPUThrottlingRate", {"rate": throttle})
    if mobile:
        cmd("Emulation.setDeviceMetricsOverride", {"width": vw, "height": vh, "deviceScaleFactor": dpr, "mobile": True,
                                                    "screenOrientation": {"type": "landscapePrimary", "angle": 90}})
        cmd("Emulation.setTouchEmulationEnabled", {"enabled": True, "maxTouchPoints": 5})
        cmd("Emulation.setUserAgentOverride", {"userAgent": "Mozilla/5.0 (Linux; Android 13; Pixel 6a) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/129.0 Mobile Safari/537.36",
                                               "platform": "Linux armv8l"})
    elif desk:   # --desk WxH --ddpr N（11-17 电脑网页基线）：电脑视口 + 像素比用 DevTools 设，不受窗口 / 屏幕大小限制；不是触屏、不改 UA
        cmd("Emulation.setDeviceMetricsOverride", {"width": desk[0], "height": desk[1], "deviceScaleFactor": dpr, "mobile": False})
    cmd("Page.navigate", {"url": url})

    def snap(path):
        """堆快照（--jssnap，docs/332 §4）：收 addHeapSnapshotChunk 事件拼成 .heapsnapshot"""
        mid[0] += 1
        my = mid[0]
        send({"id": my, "method": "HeapProfiler.takeHeapSnapshot", "params": {"reportProgress": False}})
        with open(path, "w", encoding="utf-8") as fh:
            while True:
                m = json.loads(recv())
                if m.get("method") == "HeapProfiler.addHeapSnapshotChunk":
                    fh.write(m["params"]["chunk"])
                elif m.get("id") == my:
                    return
    def trace_end(path):
        """收完浏览器时间线（--trace）：Tracing.dataCollected 事件拼成一个 json，Chrome 的 about:tracing 也能打开"""
        ev = []
        mid[0] += 1
        send({"id": mid[0], "method": "Tracing.end", "params": {}})
        while True:
            m = json.loads(recv())
            if m.get("method") == "Tracing.dataCollected":
                ev += m["params"]["value"]
            elif m.get("method") == "Tracing.tracingComplete":
                break
        json.dump({"traceEvents": ev}, open(path, "w", encoding="utf-8"))
        return ev
    s.cmd = cmd
    s.snap = snap
    s.trace_end = trace_end
    return s   # 连接留着：断开后节流会失效


def run(ref, tag, game_args, timeout, throttle=0, mobile=False, lowgpu=False, dpr=3, win="1280x720", scale=0.0, jsgc=0, jssnap=None, desk=None, cpuprof=None, trace=None, allocprof=None, vclock=False):
    jssnap = sorted(jssnap or [])
    d = export(ref)
    # 旧内核兼容模板对照（docs/22「旧内核兼容模板评估」，12-04）：PERFWEB_VARIANT=compat 读 <提交>_compat（同一副本换了 index.wasm / index.js，
    # 由 tools/web_compat_patch.py 那份模板编出）；PERFWEB_BROWSER=<chrome.exe> 换浏览器（如 F 盘的 Chromium 83 快照）
    if os.environ.get("PERFWEB_VARIANT"):
        d = d + "_" + os.environ["PERFWEB_VARIANT"]
        if not os.path.exists(os.path.join(d, "index.wasm")):
            sys.exit("没有变体副本 %s" % d)
    lastgc = time.time()
    vclock_on = False
    log_p = os.path.join(d, "out_%s.txt" % tag)
    open(log_p, "w").close()
    done = threading.Event()

    class H(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *a, **k):
            super().__init__(*a, directory=d, **k)

        def do_POST(self):
            body = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode("utf-8", "replace")
            with open(log_p, "a", encoding="utf-8") as fh:
                fh.write(body + "\n")
            if "PERF " in body or "BALANCE " in body or "PF FTDONE" in body or "BOSSACTS END" in body:   # BOSSACTS：--bossacts --perfab 同局轮换（11-01 Boss 粒子化网页帧时）
                done.set()
            self.send_response(204)
            self.end_headers()

        def log_message(self, *a):
            pass

    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", port), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    if "--" not in game_args:
        game_args = ["--"] + list(game_args)   # 网页上 get_cmdline_user_args 只认 -- 之后的参数（11-07 实测：不带 -- 时游戏收不到 --balance，停在启动页，docs/305）
    url = "http://127.0.0.1:%d/index.html?%s" % (port, urllib.parse.urlencode([("a", x) for x in game_args] + ([("glmem", "1")] if "--memlog" in game_args else []) + ([("vclock", "1")] if vclock else []) + [(k, v) for k, v in (q.split("=", 1) for q in os.environ.get("PERFWEB_QS", "").split("&") if "=" in q)]))
    ud = os.path.join(BASE, "_edge_" + tag)
    shutil.rmtree(ud, ignore_errors=True)
    px, py = gr._TEST_POS if gr._SEC else (-3000, 0)
    emu = bool(throttle) or mobile or bool(desk)
    dbg = 0
    if emu:
        with socket.socket() as s2:
            s2.bind(("127.0.0.1", 0))
            dbg = s2.getsockname()[1]
    p = subprocess.Popen([os.environ.get("PERFWEB_BROWSER") or EDGE, "--user-data-dir=" + ud, "--app=" + ("about:blank" if emu else url), "--window-position=%d,%d" % (px, py),
                          "--window-size=%s" % ("844,390" if mobile else ("%d,%d" % (desk[0], desk[1] + 40)) if desk else ("%d,%d" % (int(win.split("x")[0]), int(win.split("x")[1]) + 40))),   # 电脑：+40 是 app 窗口标题栏，画布约等于 --win
                          "--no-first-run", "--no-default-browser-check", "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
                          "--disable-backgrounding-occluded-windows", "--disable-features=CalculateNativeWinOcclusion", "--mute-audio",
                          "--autoplay-policy=no-user-gesture-required",   # 音频上下文直接 running（仍静音），配乐电平自测读得到（docs/319 §12）
                          # 12-11（docs/442 §1）：全新用户目录会被 Edge 隐式登录用户账号、同步装上十几个扩展，各开欢迎页 / 广告页，
                          # 后期帧时被拖慢约 3 倍、游戏循环还会停住。测量用浏览器一律不登录、不同步、不带扩展
                          "--disable-extensions", "--disable-sync", "--disable-component-extensions-with-background-pages",
                          "--disable-features=msImplicitSignin,msEdgeSyncConsent,EdgeEnhanceImagesEnabled,msEdgeShoppingUI,msUndersideButton",
                          "--no-service-autorun", "--disable-default-apps"]
                         + (["--remote-debugging-port=%d" % dbg] if emu else []) + (["--force_low_power_gpu"] if lowgpu else [])
                         + (["--force-device-scale-factor=%g" % scale] if scale > 0 and not mobile else []) + EXTRA)
    late = bool(throttle) and "--rtfrom" in " ".join(game_args)   # 后期场景：快进段不节流，看到 PF RTFROM 再开
    cdp = _cdp_setup(dbg, url, throttle, mobile, late, dpr, desk=desk) if emu else None
    t0 = time.time()
    lastmem = 0
    memk = 0   # Edge 进程树（渲染 / GPU / 主进程）私有内存之和的峰值，字节（10-30 加；wasm 线性内存在渲染进程里）
    try:
        import psutil
        root = psutil.Process(p.pid)
    except Exception:
        psutil = None
    shots_done = set()
    lastgc = time.time()
    vclock_on = False
    while not done.is_set() and time.time() - t0 < timeout:
        done.wait(0.5)
        # 游戏打 PF CDPSHOT <名>（--cdpshot=<秒,…>，游戏随即停 3 秒）：用 DevTools 截整页（浏览器放大后的样子，docs/319 §20 A 对照）
        if cdp is not None:
            try:
                for ln in open(log_p, encoding="utf-8").read().splitlines():
                    if ln.startswith("PF CDPSHOT ") and ln not in shots_done:
                        shots_done.add(ln)
                        r = cdp.cmd("Page.captureScreenshot", {"format": "png"})
                        import base64
                        nm = ln.split()[2]
                        open(os.path.join(os.path.dirname(log_p), "shot_%s_%s.png" % (tag, nm)), "wb").write(base64.b64decode(r["result"]["data"]))
            except Exception as e:
                print("[网页] 截图失败 %s" % e)
        if psutil is not None:
            try:
                tot = 0
                for q in [root] + root.children(recursive=True):
                    try:
                        tot += q.memory_full_info().uss
                    except Exception:
                        pass
                memk = max(memk, tot)
                if time.time() - lastmem >= 15:   # 每 15 秒一行：按进程类型分的私有内存（MB），用来看是哪类进程在涨
                    lastmem = time.time()
                    by = {}
                    for q in [root] + root.children(recursive=True):
                        try:
                            cl = q.cmdline()
                            ty = next((a[7:] for a in cl if a.startswith("--type=")), "browser")
                            us = q.memory_full_info().uss
                            by[ty] = by.get(ty, 0) + us
                            if ty == "renderer":
                                by["rmax"] = max(by.get("rmax", 0), us)   # 单个最大的渲染进程 = 游戏标签页（其余是扩展 / 备用渲染进程）
                        except Exception:
                            pass
                    open(log_p, "a", encoding="utf-8").write("PF MEM wall=%d %s" % (lastmem - t0, " ".join("%s=%d" % (k, v / 1048576) for k, v in sorted(by.items())) + chr(10)))
            except Exception:
                pass
        # --jsgc N（11-11 docs/332 §4）：每 N 秒强制 GC 后读 JS 堆（usedJSHeapSize 含没回收的垃圾，GC 后才是真驻留；iOS 没有这个读数，只能在这里量）
        if jsgc > 0 and cdp is not None and time.time() - lastgc >= jsgc:
            lastgc = time.time()
            try:
                cdp.cmd("HeapProfiler.collectGarbage")
                r = cdp.cmd("Runtime.getHeapUsage")
                u = r.get("result", {})
                open(log_p, "a", encoding="utf-8").write("PF JSGC wall=%d used=%.1f total=%.1f\n" % (lastgc - t0, float(u.get("usedSize", 0)) / 1048576, float(u.get("totalSize", 0)) / 1048576))
            except Exception as e:
                print("[网页] JSGC 失败 %s" % e)
        # 不强制 GC 的 JS 堆读数（11-17 电脑网页基线）：每 15 秒一行 PF JSHEAP，jsgc 关着时才读（强制 GC 会卡帧、干扰帧时）
        if jsgc <= 0 and cdp is not None and time.time() - lastgc >= 15:
            lastgc = time.time()
            try:
                r = cdp.cmd("Runtime.getHeapUsage")
                u = r.get("result", {})
                # 同一行带 WASM 容量 / 摸过的页、引擎网页样本、出包配乐解码缓冲（MB）：引擎显存统计之外、浏览器渲染进程里的大头
                e = cdp.cmd("Runtime.evaluate", {"expression": "JSON.stringify({w:window.__syWasm&&window.__syWasm.buffer?Math.round(window.__syWasm.buffer.byteLength/1048576):-1,"
                                                                 "sa:window.__syAudioMB?Math.round(window.__syAudioMB()):-1,"
                                                                 "mu:window.__syMus?Math.round(window.__syMus.mb()):-1,cv:(function(){var c=document.querySelector('canvas');return c?c.width+'x'+c.height:''})(),"
                                                                 "gpu:window.__syGpuName||(window.__syGpuName=(function(){try{var g=document.createElement('canvas').getContext('webgl2'),e=g.getExtension('WEBGL_debug_renderer_info');return String(g.getParameter(e.UNMASKED_RENDERER_WEBGL)).slice(0,60)}catch(x){return '?'}})())})",
                                                   "returnByValue": True})
                ex = e.get("result", {}).get("result", {}).get("value", "")
                open(log_p, "a", encoding="utf-8").write("PF JSHEAP wall=%d used=%.1f total=%.1f %s" % (lastgc - t0, float(u.get("usedSize", 0)) / 1048576, float(u.get("totalSize", 0)) / 1048576, ex) + chr(10))
            except Exception:
                pass
        # --cpuprof A:D（11-17）：快进结束（PF RTFROM）后 A 秒开 DevTools CPU 采样 D 秒，存 prof_<tag>.cpuprofile，并打印按函数的自耗时前列
        if cpuprof and cdp is not None:
            if cpuprof[2] == 0 and "PF RTFROM" in open(log_p, encoding="utf-8").read():
                cpuprof[2] = time.time()
            if cpuprof[2] > 0 and cpuprof[3] == 0 and time.time() - cpuprof[2] >= cpuprof[0]:
                cdp.cmd("Profiler.enable")
                cdp.cmd("Profiler.setSamplingInterval", {"interval": 250})
                cdp.cmd("Profiler.start")
                cpuprof[3] = time.time()
            if cpuprof[3] > 0 and cpuprof[4] == 0 and time.time() - cpuprof[3] >= cpuprof[1]:
                cpuprof[4] = 1
                r = cdp.cmd("Profiler.stop")
                prof = r.get("result", {}).get("profile", {})
                pp = os.path.join(d, "prof_%s.cpuprofile" % tag)
                json.dump(prof, open(pp, "w"))
                print("[网页] CPU 采样 → %s" % pp)
                cpuprof_report(prof)
        # --vclock：每轮记一次 [快进结束后第几帧, 主线程真正用掉的处理器毫秒]（不含等显卡、被别的程序挤走的时间），tools/probes/web_pair.py 按同一段帧比两个版本
        if vclock and cdp is not None:
            try:
                if not vclock_on:
                    cdp.cmd("Performance.enable", {"timeDomain": "threadTicks"})
                    vclock_on = True
                n0 = cdp.cmd("Runtime.evaluate", {"expression": "window.__vR?window.__vN-window.__vR:-1", "returnByValue": True})["result"]["result"].get("value", 0)
                mt = {x["name"]: x["value"] for x in cdp.cmd("Performance.getMetrics")["result"]["metrics"]}
                open(log_p, "a", encoding="utf-8").write("PF VC n=%d task=%.3f script=%.3f\n" % (n0, mt.get("TaskDuration", 0) * 1000, mt.get("ScriptDuration", 0) * 1000))
            except Exception as e:
                print("[网页] VC 失败 %s" % e)
        # --trace A:D / --allocprof A:D（12-30，docs/50 §54.34）：快进结束后 A 秒开 D 秒。前者录浏览器时间线（垃圾回收、合成、提交），
        # 后者按函数记 JS 堆分配（含已经回收掉的），找谁在产生垃圾
        for pr, kind in ((trace, "trace"), (allocprof, "alloc")):
            if not pr or cdp is None:
                continue
            if pr[2] == 0 and "PF RTFROM" in open(log_p, encoding="utf-8").read():
                pr[2] = time.time()
            if pr[2] > 0 and pr[3] == 0 and time.time() - pr[2] >= pr[0]:
                if kind == "trace":
                    cdp.cmd("Tracing.start", {"transferMode": "ReportEvents", "traceConfig": {"recordMode": "recordAsMuchAsPossible", "includedCategories": [
                        "v8", "blink_gc", "disabled-by-default-v8.gc", "devtools.timeline", "blink.user_timing", "disabled-by-default-devtools.timeline"]}})
                else:
                    cdp.cmd("HeapProfiler.enable")
                    cdp.cmd("HeapProfiler.startSampling", {"samplingInterval": 4096, "includeObjectsCollectedByMajorGC": True, "includeObjectsCollectedByMinorGC": True})
                pr[3] = time.time()
            if pr[3] > 0 and pr[4] == 0 and time.time() - pr[3] >= pr[1]:
                pr[4] = 1
                if kind == "trace":
                    pp = os.path.join(d, "trace_%s.json" % tag)
                    print("[网页] 时间线 %d 条 → %s" % (len(cdp.trace_end(pp)), pp))
                else:
                    alloc_report(cdp.cmd("HeapProfiler.stopSampling").get("result", {}).get("profile", {}), time.time() - pr[3])
        if jssnap and cdp is not None and time.time() - t0 >= jssnap[0]:
            ws = jssnap.pop(0)
            sp = os.path.join(d, "heap_%s_%d.heapsnapshot" % (tag, int(ws)))
            try:
                cdp.snap(sp)
                open(log_p, "a", encoding="utf-8").write("PF JSSNAP wall=%d %s\n" % (int(time.time() - t0), sp))
            except Exception as e:
                print("[网页] 堆快照失败 %s" % e)
        if late and cdp is not None and "PF RTFROM" in open(log_p, encoding="utf-8").read():
            cdp.cmd("Emulation.setCPUThrottlingRate", {"rate": throttle})
            print("[网页] 快进结束，开 CPU 节流 %gx" % throttle)
            late = False
    time.sleep(2)
    if memk:
        print("[网页] Edge 进程树私有内存峰值 %.0f MB" % (memk / 1048576))
        open(log_p, "a", encoding="utf-8").write("PF EDGEMEM peak_mb=%.0f\n" % (memk / 1048576))
    if cdp is not None:
        if "--perfhud" in game_args:   # 性能自检浮层日志（docs/305）：结束前从 localStorage 取出，存 out_<tag>_hud.txt
            try:
                r = cdp.cmd("Runtime.evaluate", {"expression": "localStorage.getItem('sy_perf_log')||''", "returnByValue": True})
                open(os.path.join(d, "out_%s_hud.txt" % tag), "w", encoding="utf-8").write(r.get("result", {}).get("result", {}).get("value", ""))
            except Exception as e:
                print("[网页] 取浮层日志失败：%s" % e)
        cdp.close()
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
    else:
        p.kill()
    # Edge 启动进程会把浏览器交给另一个进程、自己退出，按启动 PID 的树杀不全（11-13 docs/342：整局跑完后 30–40 个渲染进程仍常驻、占约 3 GB）；
    # 再按这一局独占的 --user-data-dir 找出余下的 msedge 逐个结束（只匹配本局目录，不碰用户自己的 Edge）
    try:
        import psutil
        for q in psutil.process_iter(["name", "cmdline"]):
            try:
                if ((q.info["name"] or "").lower() == "msedge.exe" or os.name != "nt") and any(ud in (c or "") for c in (q.info["cmdline"] or [])):
                    q.kill()
            except (psutil.NoSuchProcess, psutil.AccessDenied):
                pass
    except ImportError:
        print("[网页] 没有 psutil：残留 Edge 进程请按 --user-data-dir=%s 手动结束" % ud)
    srv.shutdown()
    shutil.rmtree(ud, ignore_errors=True)
    lines = open(log_p, encoding="utf-8").read().splitlines()
    perf = [l for l in lines if l.startswith("PERF ")]
    print("[网页] %s：%d 行，PERF %d，用时 %.0f 秒%s" % (tag, len(lines), len(perf), time.time() - t0, "" if done.is_set() else "（超时）"))
    if perf:
        summarize(json.loads(perf[-1][5:]))
    if "--memlog" in game_args:
        memsum(log_p)
    return log_p


def alloc_report(prof, sec, top=25):
    """--allocprof：按函数合计 JS 堆分配，每秒 KB"""
    tot = {}

    def walk(n, up):
        c = n["callFrame"]
        k = "%s [%s] ← %s" % (c.get("functionName") or "(anon)", os.path.basename(c.get("url", ""))[:14], up)
        tot[k] = tot.get(k, 0) + n.get("selfSize", 0)
        for q in n.get("children", []):
            walk(q, c.get("functionName") or "(anon)")
    if prof.get("head"):
        walk(prof["head"], "")
    print("[网页] JS 分配 %.0f KB/秒（%.1f 秒）" % (sum(tot.values()) / 1024 / sec, sec))
    for k, v in sorted(tot.items(), key=lambda x: -x[1])[:top]:
        if v > 0:
            print("  %8.1f KB/秒  %s" % (v / 1024 / sec, k))


def cpuprof_report(prof, top=40):
    """DevTools CPU 采样：按函数名合计自耗时（采样数 × 间隔），打印前列与 wasm / JS 胶水 / GC / 空闲大类"""
    nodes = {n["id"]: n for n in prof.get("nodes", [])}
    cnt = {}
    for sid in prof.get("samples", []):
        cnt[sid] = cnt.get(sid, 0) + 1
    by = {}
    tot = 0
    for nid, c in cnt.items():
        cf = nodes[nid]["callFrame"]
        nm = cf.get("functionName") or "(anon)"
        url = cf.get("url", "")
        k = "%s [%s]" % (nm, "wasm" if url.startswith("wasm") or "wasm-function" in nm else os.path.basename(url)[:20])
        by[k] = by.get(k, 0) + c
        tot += c
    cat = {}
    for k, c in by.items():
        if "[wasm]" in k:
            g = "wasm"
        elif k.startswith("(idle)") or k.startswith("(program)") or k.startswith("(garbage"):
            g = k.split(" ")[0]
        elif k.startswith("_gl") or k.startswith("gl") or "GL." in k:
            g = "GL 胶水"
        else:
            g = "其他 JS"
        cat[g] = cat.get(g, 0) + c
    print("[CPU] 样本 %d：" % tot + "  ".join("%s %.1f%%" % (g, 100.0 * c / max(tot, 1)) for g, c in sorted(cat.items(), key=lambda x: -x[1])))
    for k, c in sorted(by.items(), key=lambda x: -x[1])[:top]:
        print("  %5.1f%%  %s" % (100.0 * c / max(tot, 1), k))


def summarize(pf):
    for k in sorted(pf):
        v = pf[k]
        if isinstance(v, dict) and "ft_mean" in v:
            print("  %-12s n=%5d 平均 %6.2f P50 %6.2f P95 %6.2f P99 %6.2f >16.7 %5.1f%% 敌人中位 %s 绘制调用 %s" % (
                k, v["n"], v["ft_mean"], v["ft_med"], v["ft_p95"], v["ft_p99"], v["over16_pct"], v["en_med"], v["dc_med"]))
            if "net_mean" in v:   # 测试机器人挑走位也占时间（水月后期约 3 毫秒），真人玩没有这笔
                print("  %-12s 扣掉机器人 平均 %6.2f P50 %6.2f P95 %6.2f P99 %6.2f >16.7 %5.1f%%" % ("", v["net_mean"], v["net_med"], v["net_p95"], v["net_p99"], v["net_over16_pct"]))


def memsum(log_p):
    """--memlog 局的内存摘要（12-01，docs/50 §46）：游戏自身的 wasm 堆（容量 / 摸过的页）+ 引擎显存统计（显存合计 / 其中贴图）+ 网页音频样本估算，
    取「进局 5 秒」「后期（late 标记 = 快进结束）」两个时刻与全局峰值。不含浏览器自身与 GPU 进程（那是 PF EDGEMEM，整棵 Edge 树）"""
    rows = {}
    peak = {}
    def put(tag, k, v):
        rows.setdefault(tag, {})[k] = v
        peak[k] = max(peak.get(k, 0.0), v)
    for ln in open(log_p, encoding="utf-8", errors="replace").read().splitlines():
        m = re.match(r"PF MEM (\S+) heap=([\d.]+)MB tex=([\d.]+)MB buf=([\d.]+)MB vid=([\d.]+)MB audio=([\d.]+)MB.* q=(\S+)", ln)
        if m:
            t = m.group(1)
            for k, i in (("tex", 3), ("vid", 5), ("aud", 6)):
                put(t, k, float(m.group(i)))
            rows[t]["q"] = m.group(7)
            continue
        m = re.match(r"PF MEMJS (\S+) wasm=([\d.]+)MB js=([\d.]+)MB", ln)
        if m:
            put(m.group(1), "wasm", float(m.group(2)))
            continue
        m = re.match(r"PF WASMTOUCH (\S+) touched=(-?[\d.]+)MB", ln)
        if m:
            put(m.group(1), "touch", float(m.group(2)))
            continue
        m = re.match(r"PF GLMEM (\S+) (\{.*\})$", ln)
        if m:
            try:
                gj = json.loads(m.group(2))
                put(m.group(1), "gl", float(gj["mb"]))
                put(m.group(1), "glc", float(gj.get("canvas", 0)))
                rows[m.group(1)]["gltop"] = gj.get("top", [])
            except (ValueError, KeyError):
                pass
            continue
        m = re.match(r"PF W [\d.]+ (\d+)(?: (\d+))?$", ln)
        if m:
            peak["wasm"] = max(peak.get("wasm", 0.0), float(m.group(2) or m.group(1)))
            continue
        m = re.match(r"PF EDGEMEM peak_mb=(\d+)", ln)
        if m:
            peak["edge"] = float(m.group(1))
    def fmt(d):
        return "wasm %4.0f（摸过 %4.0f） 浏览器显存 %4.0f（+画布 %3.0f）  引擎显存 %4.0f（贴图 %4.0f） 音频 %3.0f  引擎显存+音频 %4.0f  画质 %s" % (
            d.get("wasm", -1), d.get("touch", -1), d.get("gl", -1), d.get("glc", 0), d.get("vid", -1), d.get("tex", -1), d.get("aud", -1), d.get("vid", 0) + d.get("aud", 0), d.get("q", "-"))
    out = []
    for t in ("game+5s", "late"):
        if t in rows:
            out.append("  %-8s %s" % (t, fmt(rows[t])))
            if rows[t].get("gltop"):
                out.append("           浏览器显存前列：" + "  ".join("%s ×%d %.1f" % (k, n, mb) for k, n, mb in rows[t]["gltop"][:8]))
    out.append("  %-8s %s" % ("峰值", fmt(peak)) + ("  Edge 树 %.0f" % peak["edge"] if "edge" in peak else ""))
    print("[内存] %s（MB）\n%s" % (os.path.basename(log_p), "\n".join(out)))
    return rows, peak


def main():
    argv = sys.argv[1:]
    game_args = []
    if "--" in argv:
        i = argv.index("--")
        argv, game_args = argv[:i], argv[i + 1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["export", "run", "memsum"])
    ap.add_argument("--ref", default="HEAD")
    ap.add_argument("--tag", default="run")
    ap.add_argument("--timeout", type=float, default=1800)
    ap.add_argument("--throttle", type=float, default=0, help="低配模拟：CPU 节流倍数（DevTools，4 / 6）")
    ap.add_argument("--mobile", action="store_true", help="低配模拟：手机横屏视口 844×390、3 倍像素、触屏、安卓 UA")
    ap.add_argument("--dpr", type=float, default=3, help="手机视口的设备像素比（iPhone 3、中低端安卓 2）")
    ap.add_argument("--win", default="1280x720", help="电脑窗口（画布）大小 WxH，如 1514x720（docs/319 §18）")
    ap.add_argument("--scale", type=float, default=0, help="电脑缩放（Windows 显示缩放，如 1.25）：--force-device-scale-factor")
    ap.add_argument("--lowgpu", action="store_true", help="低配模拟：Edge 用核显（--force_low_power_gpu）")
    ap.add_argument("--cpuprof", default="", help="快进结束后 A 秒开 CPU 采样 D 秒（A:D，如 30:8；要 --desk / --mobile 才有 DevTools 连接，11-17）")
    ap.add_argument("--trace", default="", help="快进结束后 A 秒录浏览器时间线 D 秒（A:D），存 trace_<tag>.json；tools/probes/web_trace.py 看")
    ap.add_argument("--vclock", action="store_true", help="假时钟：每帧正好 1/60 秒，记主线程处理器时间（配 tools/probes/web_pair.py）")
    ap.add_argument("--allocprof", default="", help="快进结束后 A 秒按函数记 JS 分配 D 秒（A:D）")
    ap.add_argument("--jssnap", default="", help="在这些墙钟秒数取 JS 堆快照（逗号分隔），存 heap_<tag>_<秒>.heapsnapshot（docs/332 §4）")
    ap.add_argument("--desk", default="", help="电脑网页视口 WxH（DevTools 设，配 --dpr 设像素比，如 --desk 1920x1080 --dpr 1.5；11-17）")
    ap.add_argument("--jsgc", type=float, default=0, help="每 N 秒强制 GC 后读 JS 堆真驻留（PF JSGC；要 --mobile 或 --throttle 才有 DevTools 连接）")
    a = ap.parse_args(argv)
    if a.cmd == "export":
        print(export(a.ref))
    elif a.cmd == "memsum":   # python tools/perf_web.py memsum --ref <提交> --tag <tag>（或 --tag 给 out_*.txt 路径）
        memsum(a.tag if os.path.isfile(a.tag) else os.path.join(BASE, commit_of(a.ref), "out_%s.txt" % a.tag))
    else:
        run(a.ref, a.tag, game_args, a.timeout, a.throttle, a.mobile, a.lowgpu, a.dpr, a.win, a.scale, a.jsgc, [float(x) for x in a.jssnap.split(",") if x],
            [int(x) for x in a.desk.split("x")] if a.desk else None,
            *[([float(x) for x in v.split(":")] + [0, 0, 0]) if v else None for v in (a.cpuprof, a.trace, a.allocprof)], vclock=a.vclock)


if __name__ == "__main__":
    main()

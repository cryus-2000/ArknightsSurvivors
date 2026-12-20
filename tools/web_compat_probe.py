"""旧内核兼容引擎的浏览器探针（docs/22「旧内核兼容模板评估（12-04）」）：本地起服务 + 独立浏览器（静音、不抢焦点、屏幕外或 PROBE_POS 副屏），
经 DevTools 收控制台 / 异常、每 PROBE_STEP 秒记一次加载器状态，最后执行 --evals 并截图。不动发布流程。

  python tools/web_compat_probe.py <网页包目录> <浏览器.exe | adb:<adb.exe>> <标签> <秒数> [网址查询串] [选项…]
  （adb: 模式驱动安卓模拟器 / 真机里的 Chrome：adb reverse 同源 127.0.0.1、DevTools 走 chrome_devtools_remote、点击按触屏发）
    --evals=<js>;;<js>      结束前依次求值（可返回 Promise），结果写 [EVALn]
    --clicks=<秒>:<x>,<y>;<秒>:key[=Escape|Space];<秒>:shot   到点点击（CSS 像素）/ 按键（缺省回车）/ 截图
    --pre=<js>              先打开同源的 build.txt 执行（例：改 IndexedDB 里的 settings.cfg 做存档读写测试）
    --inject=<js>           每个新文档最先执行（例：WebGL 调用跟踪）
    --android               DevTools 模拟安卓 WebView（触屏 + Chrome 83 WebView UA + 844×390 横屏）
    --keepud                沿用上次同标签的用户目录（配 PROBE_PORT 固定端口 = 同源，存档还在）
  环境变量：PROBE_PORT 固定端口；PROBE_POS 窗口位置（缺省 -3000,0 屏幕外；Chrome 83 在屏幕外 rAF 被压到约 5 帧/秒）；PROBE_STEP 状态采样秒；PROBE_FLAGS 额外浏览器参数（空格分隔，如 --use-angle=gl）；
  PROBE_OUT 输出目录（缺省 F:/webcompat/probe）：<标签>.log / <标签>.png / <标签>_<秒>.png
"""
import sys, os, json, time, socket, threading, subprocess, http.server, base64, shutil, urllib.request
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import perf_web as pw
d, exe, tag, secs = sys.argv[1], sys.argv[2], sys.argv[3], float(sys.argv[4])
q = sys.argv[5] if len(sys.argv) > 5 else ''
outd = os.environ.get('PROBE_OUT', r'F:/webcompat/probe'); os.makedirs(outd, exist_ok=True)
logf = open(os.path.join(outd, tag + '.log'), 'w', encoding='utf-8')
def L(s): logf.write(s + '\n'); logf.flush()
class H(http.server.SimpleHTTPRequestHandler):
    extensions_map = dict(http.server.SimpleHTTPRequestHandler.extensions_map, **{'.wasm': 'application/wasm', '.js': 'text/javascript', '.pck': 'application/octet-stream'})
    def __init__(s, *a, **k): super().__init__(*a, directory=d, **k)
    def log_message(s, *a): pass
port = int(os.environ.get('PROBE_PORT', '0'))
if not port:
    with socket.socket() as s: s.bind(('127.0.0.1', 0)); port = s.getsockname()[1]
srv = http.server.ThreadingHTTPServer(('127.0.0.1', port), H); threading.Thread(target=srv.serve_forever, daemon=True).start()
with socket.socket() as s: s.bind(('127.0.0.1', 0)); dbg = s.getsockname()[1]
ud = os.path.join(outd, '_ud_' + tag); 
if '--keepud' not in sys.argv: shutil.rmtree(ud, ignore_errors=True)
ADB = exe.startswith('adb:')   # adb:<adb.exe 路径>：驱动安卓模拟器 / 真机里的 Chrome（adb reverse 让手机上的 127.0.0.1:<端口> 通到本机服务，经 chrome_devtools_remote 连 DevTools）
if ADB:
    adb = exe[4:]
    def A(*a): return subprocess.run([adb] + list(a), capture_output=True, text=True, timeout=60).stdout
    A('reverse', 'tcp:%d' % port, 'tcp:%d' % port)
    A('shell', 'settings', 'put', 'system', 'accelerometer_rotation', '0'); A('shell', 'settings', 'put', 'system', 'user_rotation', '1')   # 横屏
    if '--keepud' not in sys.argv: A('shell', 'pm', 'clear', 'com.android.chrome')
    A('shell', 'echo "_ --disable-fre --no-default-browser-check --no-first-run --autoplay-policy=no-user-gesture-required" > /data/local/tmp/chrome-command-line')
    A('shell', 'am', 'set-debug-app', '--persistent', 'com.android.chrome')
    A('shell', 'am', 'start', '-n', 'com.android.chrome/com.google.android.apps.chrome.Main', '-d', 'about:blank')
    time.sleep(4)
    A('forward', 'tcp:%d' % dbg, 'localabstract:chrome_devtools_remote')
    p = None
else:
  p = subprocess.Popen([exe, '--user-data-dir=' + ud, '--app=about:blank', '--window-position=' + os.environ.get('PROBE_POS', '-3000,0'), '--window-size=1280,760', '--no-first-run', '--no-default-browser-check',
    '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows', '--disable-features=CalculateNativeWinOcclusion',
    '--mute-audio', '--autoplay-policy=no-user-gesture-required', '--remote-debugging-port=%d' % dbg] + os.environ.get('PROBE_FLAGS', '').split())
def _kill_tree():
    if ADB:
        A('shell', 'am', 'force-stop', 'com.android.chrome'); A('forward', '--remove', 'tcp:%d' % dbg); return
    try:
        import psutil
        r = psutil.Process(p.pid)
        for c in r.children(recursive=True) + [r]:
            try: c.kill()
            except Exception: pass
    except Exception:
        pass
import atexit, signal
atexit.register(_kill_tree)   # 超时 / 出错退出时也按 PID 结束这一棵浏览器进程树（不留孤儿占着用户目录）
signal.signal(signal.SIGTERM, lambda *a: sys.exit(1))
tgt = None; t0 = time.time()
while tgt is None and time.time() - t0 < 30:
    try: tgt = next((x for x in json.loads(urllib.request.urlopen('http://127.0.0.1:%d/json' % dbg, timeout=2).read()) if x.get('type') == 'page'), None)
    except Exception: time.sleep(0.5)
if tgt is None:
    sys.exit('DevTools 连不上（同标签的旧浏览器还占着用户目录？）')
ws, send, recv = pw._ws_connect(tgt['webSocketDebuggerUrl'])
try: ws.settimeout(30)
except Exception as e: print('no settimeout', e)
mid = [0]; ev = []
def cmd(m, pr=None):
    mid[0] += 1; send({'id': mid[0], 'method': m, 'params': pr or {}}); dl = time.time() + 30
    while True:
        if time.time() > dl: raise TimeoutError('cdp %s' % m)
        r = json.loads(recv())
        if r.get('id') == mid[0]: return r
        ev.append(r)
def drain():
    for r in ev:
        m = r.get('method')
        if m == 'Runtime.consoleAPICalled':
            a = ' '.join(str(x.get('value', x.get('description', ''))) for x in r['params']['args'])
            L('[%s %.1f] %s' % (r['params']['type'], time.time() - t0, a[:400]))
        elif m == 'Runtime.exceptionThrown':
            e = r['params']['exceptionDetails']; L('[EXC %.1f] %s %s' % (time.time() - t0, e.get('text'), (e.get('exception') or {}).get('description', '')[:400]))
        elif m == 'Log.entryAdded':
            e = r['params']['entry']; L('[log-%s %.1f] %s' % (e.get('level'), time.time() - t0, e.get('text', '')[:300]))
    ev.clear()
print('UA', cmd('Runtime.evaluate', {'expression': 'navigator.userAgent', 'returnByValue': True})['result']['result'].get('value'))
cmd('Runtime.enable'); cmd('Log.enable'); cmd('Page.enable')
if '--android' in sys.argv:
    cmd('Emulation.setDeviceMetricsOverride', {'width': 844, 'height': 390, 'deviceScaleFactor': 2, 'mobile': True, 'screenOrientation': {'type': 'landscapePrimary', 'angle': 90}})
    cmd('Emulation.setTouchEmulationEnabled', {'enabled': True, 'maxTouchPoints': 5})
    cmd('Emulation.setUserAgentOverride', {'userAgent': 'Mozilla/5.0 (Linux; Android 10; MI 8 Build/QKQ1.190828.002; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/83.0.4103.106 Mobile Safari/537.36 BiliApp/9190400'})
    L('[ANDROID EMU]')
inj = next((x.split('=', 1)[1] for x in sys.argv if x.startswith('--inject=')), '')
if inj: cmd('Page.addScriptToEvaluateOnNewDocument', {'source': inj}); L('[INJECT] %d chars' % len(inj))
url = 'http://127.0.0.1:%d/index.html%s' % (port, q); L('URL ' + url)
pre = next((x.split('=', 1)[1] for x in sys.argv if x.startswith('--pre=')), '')
if pre:
    cmd('Page.navigate', {'url': 'http://127.0.0.1:%d/build.txt' % port}); time.sleep(2)
    r = cmd('Runtime.evaluate', {'expression': pre, 'returnByValue': True, 'awaitPromise': True}); L('[PRE] %s' % json.dumps(r.get('result', {}).get('result', {}).get('value'), ensure_ascii=False)[:500])
t0 = time.time(); cmd('Page.navigate', {'url': url})
evals = next((a.split('=', 1)[1] for a in sys.argv if a.startswith('--evals=')), '')
nxt = 0
clicks = []
for x in next((a.split('=', 1)[1] for a in sys.argv if a.startswith('--clicks=')), '').split(';'):
    if not x: continue
    t, v = x.split(':')
    clicks.append((float(t), v if v == 'shot' or v.startswith('key') else tuple(float(z) for z in v.split(','))))
while time.time() - t0 < secs:
    time.sleep(1); 
    try: cmd('Runtime.evaluate', {'expression': '1'})
    except TimeoutError as e: L('[BUSY %.0f] 页面 30 秒没响应（主线程长任务），接着等' % (time.time() - t0)); continue
    except Exception as e: L('cdp err %s' % e); break
    drain()
    for ck in list(clicks):
        if time.time() - t0 >= ck[0]:
            clicks.remove(ck)
            if ck[1].__class__ is str and ck[1].startswith('key'):
                kn = ck[1][4:] or 'Enter'; vk = {'Enter': 13, 'Escape': 27, 'Space': 32}.get(kn, 0)
                for ty in ('keyDown', 'keyUp'):
                    cmd('Input.dispatchKeyEvent', {'type': ty, 'key': ' ' if kn == 'Space' else kn, 'code': kn, 'windowsVirtualKeyCode': vk})
                L('[KEY %d]' % ck[0]); continue
            if ck[1] == 'shot':
                try:
                    r = cmd('Page.captureScreenshot', {'format': 'png'}); open(os.path.join(outd, '%s_%d.png' % (tag, ck[0])), 'wb').write(base64.b64decode(r['result']['data'])); L('[SHOT %d]' % ck[0])
                except Exception as e: L('shot fail %s' % e)
            else:
                x, y = ck[1]
                if ADB:   # 手机 Chrome：按触屏点
                    cmd('Input.dispatchTouchEvent', {'type': 'touchStart', 'touchPoints': [{'x': x, 'y': y}]}); time.sleep(0.08)
                    cmd('Input.dispatchTouchEvent', {'type': 'touchEnd', 'touchPoints': []}); L('[TAP %d] %s' % (ck[0], ck[1])); continue
                cmd('Input.dispatchMouseEvent', {'type': 'mouseMoved', 'x': x, 'y': y})
                for ty in ('mousePressed', 'mouseReleased'):
                    cmd('Input.dispatchMouseEvent', {'type': ty, 'x': x, 'y': y, 'button': 'left', 'clickCount': 1})
                L('[CLICK %d] %s,%s' % (ck[0], x, y))
    if time.time() - t0 >= nxt:
        nxt += float(os.environ.get('PROBE_STEP', '10'))
        r = cmd('Runtime.evaluate', {'expression': 'JSON.stringify({info: window.__syLoadInfo, T: window.__syLoadT, old: window.__syOldCore, js: window.__syEngineJs, pct: window.__syPct, err: window.__syFirstErr, compat: window.__syCompat})', 'returnByValue': True})
        L('[STATE %.0f] %s' % (time.time() - t0, r['result']['result'].get('value')))
for i, e in enumerate(x for x in evals.split(';;') if x):
    r = cmd('Runtime.evaluate', {'expression': e, 'returnByValue': True, 'awaitPromise': True}); L('[EVAL%d] %s' % (i, json.dumps(r.get('result', {}).get('result', {}).get('value'), ensure_ascii=False)[:int(os.environ.get('PROBE_EVALMAX', '2000'))]))
try:
    r = cmd('Page.captureScreenshot', {'format': 'png'})
    open(os.path.join(outd, tag + '.png'), 'wb').write(base64.b64decode(r['result']['data']))
except Exception as e: L('shot fail %s' % e)
drain(); L('END %.0f' % (time.time() - t0))
_kill_tree()
srv.shutdown(); print('done', tag)

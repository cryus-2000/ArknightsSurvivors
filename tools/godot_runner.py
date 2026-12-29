# -*- coding: utf-8 -*-
"""跑 Godot 无界面测试的公共部分（docs/36）：找 Godot、全机并发上限、结果缓存、报错扫描。
balance_run.py 与 check.py 共用。

全机并发上限：同一台电脑上所有会话的测试加起来最多同时开 GODOT_MAX_PROCS 个 Godot（缺省 = 逻辑核数 - 4）。
每次启动前在 build/.godot_launch.lock 上加锁、数一遍正在运行的 Godot 进程，满了就等。多个会话同时批跑时
不再互相把 CPU 挤爆（2026-09-26 实测：两批同时跑，每局耗时变成 4–5 倍）。

结果缓存：同 seed 的一局现在可以完全复现（docs/36 §3），所以「游戏源文件内容 + 参数」相同的局直接读缓存。
缓存放在主仓库的 build/balance/cache/ 下，所有工作树共用：main 的基线跑过一次，别的会话做 A/B 时直接复用。
"""
import hashlib, json, os, re, subprocess, sys, time

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)


def find_godot():
    import shutil
    for c in [os.environ.get("GODOT"), "godot", "godot4",
              r"E:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"]:
        if not c:
            continue
        if os.path.exists(c):
            return c
        if os.sep not in c and shutil.which(c):
            return shutil.which(c)
    sys.exit("找不到 Godot，请设置环境变量 GODOT")


def common_root(root=ROOT):
    """主仓库根目录（在工作树里也指向主仓库），缓存和锁文件放这里，所有工作树共用"""
    try:
        d = subprocess.run(["git", "rev-parse", "--git-common-dir"], cwd=root, capture_output=True, text=True).stdout.strip()
        if d:
            d = d if os.path.isabs(d) else os.path.join(root, d)
            return os.path.dirname(os.path.abspath(d))
    except OSError:
        pass
    return root


# ---------------------------------------------------------------- 全机并发上限

# 全机并发上限（10-24 用户：给我的 CPU 留空间）：环境变量 GODOT_MAX_PROCS > 主仓库 build/godot_max_procs.txt（所有工作树共用，改它即时生效）
# > 缺省 逻辑核数 / 4（24 核 = 6；原来是核数 - 4 = 20，多会话同时跑时把整机吃满）
def _max_procs():
    if os.environ.get("GODOT_MAX_PROCS"):
        return int(os.environ["GODOT_MAX_PROCS"])
    try:
        return max(1, int(open(os.path.join(common_root(), "build", "godot_max_procs.txt"), encoding="utf-8").read().strip()))
    except (OSError, ValueError):
        return max(2, (os.cpu_count() or 8) // 4)


MAX_PROCS = _max_procs()
_LOCK = os.path.join(common_root(), "build", ".godot_launch.lock")


def _win_procs():
    """全机进程名（小写）。直接取系统进程快照，几毫秒；原来每半秒叫一次 tasklist，它走 WMI，整机满载时一次要几十秒，排队的录制和快检跟着卡住"""
    import ctypes
    from ctypes import wintypes as wt

    class Entry(ctypes.Structure):
        _fields_ = [("dwSize", wt.DWORD), ("cntUsage", wt.DWORD), ("pid", wt.DWORD), ("heap", ctypes.c_size_t), ("module", wt.DWORD),
                    ("threads", wt.DWORD), ("ppid", wt.DWORD), ("pri", wt.LONG), ("flags", wt.DWORD), ("exe", wt.WCHAR * 260)]
    k = ctypes.WinDLL("kernel32", use_last_error=True)
    k.CreateToolhelp32Snapshot.argtypes, k.CreateToolhelp32Snapshot.restype = [wt.DWORD, wt.DWORD], wt.HANDLE
    k.Process32FirstW.argtypes = k.Process32NextW.argtypes = [wt.HANDLE, ctypes.POINTER(Entry)]
    k.CloseHandle.argtypes = [wt.HANDLE]
    h = k.CreateToolhelp32Snapshot(2, 0)
    if h is None or h == wt.HANDLE(-1).value:
        raise OSError("取不到进程快照")
    names = []
    try:
        e = Entry()
        e.dwSize = ctypes.sizeof(Entry)
        ok = k.Process32FirstW(h, ctypes.byref(e))
        while ok:
            names.append(e.exe.lower())
            ok = k.Process32NextW(h, ctypes.byref(e))
    finally:
        k.CloseHandle(h)
    return names


def count_godot():
    """正在运行的 Godot 进程数（Windows 上 _console 包装进程与真正的进程各算一边，取大的那个）"""
    try:
        if os.name == "nt":
            names = [n for n in _win_procs() if n.startswith("godot")]
            con = sum(1 for n in names if "_console" in n)
            return max(con, len(names) - con)
        out = subprocess.run(["ps", "-A", "-o", "comm="], capture_output=True, text=True).stdout
        return sum(1 for l in out.splitlines() if "godot" in l.lower())
    except OSError:
        return 0


def _lock(path=None):
    """在 path（缺省：启动锁）上加独占文件锁，拿到才返回；用 _unlock 释放"""
    path = path or _LOCK
    os.makedirs(os.path.dirname(path), exist_ok=True)
    f = open(path, "a+b")
    while True:
        try:
            if os.name == "nt":
                import msvcrt
                f.seek(0)
                msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return f
        except OSError:
            time.sleep(0.1)


class file_lock:
    """with file_lock(path): ... —— 跨进程独占锁（出包用：build/_export 一次只能有一个 export_build / 验证在用）"""
    def __init__(self, path):
        self.path = path
        self.f = None

    def __enter__(self):
        self.f = _lock(self.path)
        return self

    def __exit__(self, *_):
        _unlock(self.f)


def _unlock(f):
    try:
        if os.name == "nt":
            import msvcrt
            f.seek(0)
            msvcrt.locking(f.fileno(), msvcrt.LK_UNLCK, 1)
        else:
            import fcntl
            fcntl.flock(f, fcntl.LOCK_UN)
    finally:
        f.close()


# 快检 / 批跑用的固定设置（2026-10-01 协调人：数值发现 prot_test 读到本机存档里的难度 Ⅳ 误报）：
# 每次启动 Godot 都给一个临时的用户目录（Windows 的 APPDATA、Linux 的 XDG_DATA_HOME），里面只有这份 settings.cfg——
# 难度 = 标准、画质 = 高、手动普攻 = 关、静音，其他偏好走缺省；测试改设置（例如 ea_ui 的封面干员）也不会写进玩家的真实存档。
# 设环境变量 ARK_REAL_USERDIR=1 可退回旧行为（用真实用户目录）
TEST_SETTINGS = """[video]
fullscreen=false
res_index=0
quality="high"

[audio]
master=0.0
music=0.0
sfx=0.0
voice=0.0

[progress]
difficulty=0

[game]
dmg_numbers=true
"""


def _test_userdir():
    if os.environ.get("ARK_REAL_USERDIR") == "1":
        return None, None
    import tempfile
    root = tempfile.mkdtemp(prefix="ark_test_")
    d = os.path.join(root, "ArknightsSurvivors")
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "settings.cfg"), "w", encoding="utf-8") as fh:
        fh.write(TEST_SETTINGS)
    env = dict(os.environ, APPDATA=root, XDG_DATA_HOME=root)
    return root, env


def _secondary_rect():
    """副屏的工作区矩形 (l, t, r, b)；没有副屏返回 None（用户 10-11：测试窗口只放副屏，主屏在玩游戏）。
    ARK_TEST_SCREEN=off 时也返回 None（退回屏幕外）"""
    if os.name != "nt" or os.environ.get("ARK_TEST_SCREEN") == "off":
        return None
    try:
        import ctypes, ctypes.wintypes as W
        u = ctypes.windll.user32
        class MI(ctypes.Structure):
            _fields_ = [("cbSize", W.DWORD), ("rcMonitor", W.RECT), ("rcWork", W.RECT), ("dwFlags", W.DWORD)]
        found = []
        idx = [0]
        def cb(h, dc, r, l):
            mi = MI(); mi.cbSize = ctypes.sizeof(MI)
            if u.GetMonitorInfoW(h, ctypes.byref(mi)) and not (mi.dwFlags & 1):   # 1 = MONITORINFOF_PRIMARY
                w = mi.rcWork
                found.append((w.left, w.top, w.right, w.bottom, idx[0]))
            idx[0] += 1
            return 1
        CB = ctypes.WINFUNCTYPE(ctypes.c_int, W.HMONITOR, W.HDC, ctypes.POINTER(W.RECT), W.LPARAM)
        u.EnumDisplayMonitors(None, None, CB(cb), 0)
        return found[0] if found else None
    except Exception:
        return None


_SEC = _secondary_rect()   # (l, t, r, b, 屏幕序号)；Godot 在 Windows 上的屏幕序号与 EnumDisplayMonitors 顺序一致（10-11 实测）
_TEST_POS = (_SEC[0] + 40, _SEC[1] + 40) if _SEC else (5000, 100)


def _no_focus_kwargs(args):
    """开窗口的测试局不抢前台（用户 10-06：别让弹窗打扰）：Windows 下以「最小化且不激活」启动，截图仍从画布取帧不受影响；
    设 ARK_SHOW_WINDOW=1 可恢复正常弹窗（肉眼看局时用）。--headless 不受影响"""
    if os.name != "nt" or "--headless" in args or os.environ.get("ARK_SHOW_WINDOW") == "1":
        return {}
    si = subprocess.STARTUPINFO()
    si.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    si.wShowWindow = 7   # SW_SHOWMINNOACTIVE
    return {"startupinfo": si}


NO_FOCUS_OVERRIDE = """; 由 tools/godot_runner.py 为测试局临时写入（不入库，跑完即删）：窗口不抢焦点、创建时就在副屏（无副屏时在屏幕外）
[display]
window/size/no_focus=true
window/size/initial_position_type=%s
""" % ("3\nwindow/size/initial_screen=%d" % _SEC[4] if _SEC else "0\nwindow/size/initial_position=Vector2i(5000, 100)")


def _hide_offscreen(p):
    """开窗口测试局：用 Win32 把该进程的窗口挪到副屏（无副屏时挪到屏幕外）并压到 Z 序最底（Godot 自己会把 --position 夹回屏幕内，所以从外面挪）。
    窗口不最小化（最小化后画布不渲染、截图全黑）。后台线程跟到进程结束，前 10 秒每 50 ms、之后每 0.5 秒补一次"""
    if os.name != "nt":
        return
    import ctypes, ctypes.wintypes as W, threading
    u = ctypes.windll.user32
    HWND_BOTTOM = 1

    def family():
        # console 版 Godot exe 会再起一个真正的 GUI 进程，窗口挂在子进程上：按父子关系收集整个进程树
        k = ctypes.windll.kernel32
        class PE(ctypes.Structure):
            _fields_ = [("dwSize", W.DWORD), ("cntUsage", W.DWORD), ("th32ProcessID", W.DWORD), ("th32DefaultHeapID", ctypes.c_void_p),
                        ("th32ModuleID", W.DWORD), ("cntThreads", W.DWORD), ("th32ParentProcessID", W.DWORD), ("pcPriClassBase", ctypes.c_long),
                        ("dwFlags", W.DWORD), ("szExeFile", ctypes.c_char * 260)]
        snap = k.CreateToolhelp32Snapshot(0x2, 0)
        pairs = []
        e = PE(); e.dwSize = ctypes.sizeof(PE)
        if k.Process32First(snap, ctypes.byref(e)):
            while True:
                pairs.append((e.th32ProcessID, e.th32ParentProcessID))
                if not k.Process32Next(snap, ctypes.byref(e)):
                    break
        k.CloseHandle(snap)
        fam = {p.pid}
        changed = True
        while changed:
            changed = False
            for pid, ppid in pairs:
                if ppid in fam and pid not in fam:
                    fam.add(pid); changed = True
        return fam

    def tick():
        hs = []
        fam = family()
        def cb(h, _):
            pid = W.DWORD()
            u.GetWindowThreadProcessId(h, ctypes.byref(pid))
            if pid.value in fam and u.IsWindowVisible(h):
                hs.append(h)
            return True
        u.EnumWindows(ctypes.WINFUNCTYPE(ctypes.c_bool, W.HWND, W.LPARAM)(cb), 0)
        if os.environ.get("ARK_NOFOCUS_DEBUG"):
            sys.stderr.write("[nofocus] fam=%s windows=%s\n" % (sorted(fam), hs))
        for h in hs:
            r = W.RECT()
            u.GetWindowRect(h, ctypes.byref(r))
            if _SEC:
                inside = _SEC[0] <= r.left < _SEC[2] and _SEC[1] <= r.top < _SEC[3]
                tx, ty = _TEST_POS
            else:
                inside = r.left <= -3000
                tx, ty = -4000, -4000
            if not inside:
                ok = u.SetWindowPos(h, HWND_BOTTOM, tx, ty, 0, 0, 0x0001 | 0x0010)   # NOSIZE | NOACTIVATE
                if os.environ.get("ARK_NOFOCUS_DEBUG"):
                    r2 = W.RECT(); u.GetWindowRect(h, ctypes.byref(r2))
                    sys.stderr.write("[nofocus] move %s: %s -> ok=%s now %s\n" % (h, (r.left, r.top), ok, (r2.left, r2.top)))

    def loop():
        t0 = time.time()
        while p.poll() is None:
            try:
                tick()
            except Exception as e:   # 只影响窗口位置，不影响测试结果
                if os.environ.get("ARK_NOFOCUS_DEBUG"):
                    import traceback; traceback.print_exc()
            time.sleep(0.05 if time.time() - t0 < 10 else 0.5)
    threading.Thread(target=loop, daemon=True).start()


def _write_override(args):
    """在 --path 指向的项目目录写 override.cfg（已存在且内容相同就复用，不动别人的）。返回要删除的路径或 None"""
    if "--path" not in args:
        return None
    d = args[args.index("--path") + 1]
    p = os.path.join(d, "override.cfg")
    if os.path.exists(p):
        return None
    try:
        with open(p, "w", encoding="utf-8") as fh:
            fh.write(NO_FOCUS_OVERRIDE)
        return p
    except OSError:
        return None


def _apply_affinity(p):
    """低配模拟（docs/50 §28）：环境变量 ARK_CORES=N 时把这个 Godot 限在 N 个逻辑核上（从第 2 个核起，避开系统常用的 0 号）"""
    n = int(os.environ.get("ARK_CORES", "0") or 0)
    if n <= 0:
        return
    try:
        import psutil
        total = psutil.cpu_count() or 1
        psutil.Process(p.pid).cpu_affinity([(2 + i) % total for i in range(n)])
    except Exception as e:   # 没有 psutil / 无权限：照常跑，打印一行
        print("ARK_CORES 设置失败：%s" % e)


def run_godot(args, timeout):
    """在全机并发上限内启动一个 Godot，返回 (stdout, stderr, 是否超时)。缺省用临时用户目录 + 固定设置（见 TEST_SETTINGS）"""
    root, env = _test_userdir()
    if "--audio-driver" not in args:
        args = list(args)
        args[1:1] = ["--audio-driver", "Dummy"]   # 测试一律静音（10-24 用户）：不靠设置里的音量 0，直接不开音频设备
    override = None
    if os.name == "nt" and "--headless" not in args and os.environ.get("ARK_SHOW_WINDOW") != "1":
        env = dict(env or os.environ)
        env["ARK_NO_FOCUS"] = "1"   # 游戏内 settings.gd：不居中、unfocusable、前 6 秒持续最小化
        override = _write_override(args)   # 项目级 no_focus + 初始位置屏幕外：窗口创建那一瞬间就不抢前台、不可见
        if "--position" not in args and not _SEC:
            args = list(args)
            i = args.index("--") if "--" in args else len(args)
            args[i:i] = ["-w", "--position", "%d,%d" % _TEST_POS]
    while True:
        f = _lock()
        try:
            if count_godot() < _max_procs():
                p = subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, **_no_focus_kwargs(args))
                _apply_affinity(p)
                if override is not None or (env or {}).get("ARK_NO_FOCUS") == "1":
                    _hide_offscreen(p)
                break
        finally:
            _unlock(f)
        time.sleep(0.5)
    try:
        out, err = p.communicate(timeout=timeout)
        timed_out = False
    except subprocess.TimeoutExpired:
        p.kill()
        out, err = p.communicate()
        timed_out = True
    if root:
        import shutil
        shutil.rmtree(root, ignore_errors=True)
    if override and count_godot() == 0:
        try:
            os.remove(override)
        except OSError:
            pass
    return out.decode("utf-8", "replace"), err.decode("utf-8", "replace"), timed_out


_IMPORT_EXT = (".png", ".jpg", ".jpeg", ".webp", ".svg", ".ogg", ".wav", ".mp3", ".ttf", ".otf")
_IMPORTED_RE = re.compile(r'"res://\.godot/imported/([^"]+)"')


def stale_imports(game_dir):
    """导入缓存缺了哪些：.import 里登记的缓存文件不存在，或素材还没有 .import（新拉来的）。跳过带 .gdignore 的目录"""
    imp = os.path.join(game_dir, ".godot", "imported")
    miss = []
    for root, dirs, files in os.walk(game_dir):
        if ".gdignore" in files:
            dirs[:] = []
            continue
        dirs[:] = [d for d in dirs if not d.startswith(".") and not d.startswith("_probe")]
        for f in files:
            p = os.path.join(root, f)
            if f.endswith(".import"):
                with open(p, encoding="utf-8", errors="replace") as fh:
                    for m in _IMPORTED_RE.finditer(fh.read()):
                        if not os.path.exists(os.path.join(imp, m.group(1))):
                            miss.append(m.group(1))
            elif f.lower().endswith(_IMPORT_EXT) and not os.path.exists(p + ".import"):
                miss.append(os.path.relpath(p, game_dir))
            elif f.endswith(".csv") and os.path.exists(p + ".import"):
                # 翻译表（docs/276 §10）：*.translation 由导入从 CSV 生成、不进 git。CSV 改了（合入新译文）而导入缓存还在时，
                # 上面两条都查不出来，测试会读到旧译文（11-19 l10n 在 main 上残留已删字段）。任一语言的 .translation 比 CSV 旧就重导入
                stem = p[:-4]
                tr = [os.path.join(root, x) for x in files if x.startswith(os.path.basename(stem) + ".") and x.endswith(".translation")]
                if not tr or min(os.path.getmtime(x) for x in tr) < os.path.getmtime(p):
                    miss.append(os.path.relpath(p, game_dir))
    return miss


def ensure_imported(game_dir, timeout=900):
    """新工作树没有 game/.godot 导入缓存时先导入，否则贴图全是空的、快检大面积报错（2026-09-26 实测 18/19 项失败）。
    第一遍导入有时只导入一部分（缓存里只有几个文件），所以导入到缓存文件数不再增加为止，最多 3 遍。返回导入的遍数（0 = 本来就有）"""
    imp = os.path.join(game_dir, ".godot", "imported")
    # 运行时贴图索引 art/index.json 不进 git（docs/364 §5）：每次起测试前按磁盘重建，新工作树 / 临时基线工作树也有
    if os.path.isdir(os.path.join(game_dir, "art")):
        import asset_index
        asset_index.write(os.path.join(game_dir, "art"))

    def count():
        return len(os.listdir(imp)) if os.path.isdir(imp) else 0

    if count() >= 50:
        miss = stale_imports(game_dir)
        if not miss:
            return 0
        # 缓存在但不全：从 main 拉来新图 / 新音频后没导入过，引用它们的测试会失败（2026-09-29 Boss与怪物报告 ea_ui 失败）
        print("导入资源（%s 缺 %d 个导入文件，例如 %s）" % (game_dir, len(miss), miss[0]), flush=True)
        _, _, timed_out = run_godot([find_godot(), "--headless", "--path", game_dir, "--import"], timeout)
        # Godot 按内容判断要不要重导入，上面按修改时间判断：git 切分支把 CSV 的时间改新、内容没变时，导入不会重写译文，
        # 下次又判成旧的，每起一次测试都白导入一遍（12-23）。导入跑完就把译文的时间也跟上
        for m in [x for x in miss if x.endswith(".csv")] if not timed_out else []:
            d, stem = os.path.split(os.path.join(game_dir, m[:-4]))
            for x in os.listdir(d):
                if x.startswith(stem + ".") and x.endswith(".translation"):
                    os.utime(os.path.join(d, x))
        return 1
    passes = 0
    last = -1
    while passes < 3 and count() != last:
        last = count()
        print("导入资源（%s 没有完整的导入缓存）：第 %d 遍" % (game_dir, passes + 1), flush=True)
        run_godot([find_godot(), "--headless", "--path", game_dir, "--import"], timeout)
        passes += 1
    print("导入完成：缓存 %d 个文件" % count(), flush=True)
    return passes


ERR_RE = re.compile(r"^(SCRIPT ERROR: .*|Parse Error: .*|ERROR: Failed to load script.*)$", re.M)


def script_errors(out, err):
    """脚本错误与解析错误（Godot 写在 stderr；两边都查）"""
    return ERR_RE.findall(out + "\n" + err)


# ---------------------------------------------------------------- 结果缓存

_SRC_EXT = (".gd", ".json", ".tscn", ".tres", ".cfg", ".godot")


def tree_key(game_dir):
    """游戏源文件内容的摘要：scripts / data / themes / tests / 场景与工程文件的内容，加上美术文件名单（有没有某张图会影响少量逻辑）。
    12-29 补上 themes：之前只改主题脚本或数据时摘要不变，balance_run 会把旧结果当新结果"""
    h = hashlib.sha1()
    for sub in ["scripts", "data", "themes", "tests"]:
        base = os.path.join(game_dir, sub)
        for dp, dn, fn in os.walk(base):
            dn.sort()
            for n in sorted(fn):
                if n.endswith(_SRC_EXT):
                    p = os.path.join(dp, n)
                    h.update(os.path.relpath(p, game_dir).replace("\\", "/").encode())
                    with open(p, "rb") as fh:
                        h.update(fh.read().replace(b"\r\n", b"\n"))
    for n in sorted(os.listdir(game_dir)):
        if n.endswith(_SRC_EXT) and os.path.isfile(os.path.join(game_dir, n)):   # 注意 .godot 目录本身也以 .godot 结尾
            with open(os.path.join(game_dir, n), "rb") as fh:
                h.update(n.encode() + fh.read().replace(b"\r\n", b"\n"))
    for art in [os.path.join(os.path.dirname(game_dir), "art", "incoming"), os.path.join(game_dir, "art", "px")]:
        if os.path.isdir(art):
            h.update("|".join(sorted(os.listdir(art))).encode())
    idx = os.path.join(game_dir, "art", "index.json")   # 已搬进 game/art 的运行时贴图名单（docs/189）
    if os.path.isfile(idx):
        with open(idx, "rb") as fh:
            h.update(fh.read().replace(b"\r\n", b"\n"))
    return h.hexdigest()[:16]


def cache_dir():
    return os.path.join(common_root(), "build", "balance", "cache")


def cache_get(tkey, args_key):
    p = os.path.join(cache_dir(), tkey, hashlib.sha1(args_key.encode()).hexdigest()[:20] + ".json")
    if os.path.exists(p):
        try:
            return json.load(open(p, encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return None
    return None


def cache_put(tkey, args_key, rec):
    d = os.path.join(cache_dir(), tkey)
    os.makedirs(d, exist_ok=True)
    p = os.path.join(d, hashlib.sha1(args_key.encode()).hexdigest()[:20] + ".json")
    tmp = p + ".tmp%d" % os.getpid()
    json.dump(rec, open(tmp, "w", encoding="utf-8"), ensure_ascii=False)
    os.replace(tmp, p)


# ---------------------------------------------------------------- 「这份游戏内容已经查过」的记录（ship.py 认它，同样的内容不再跑第二遍）

def game_tree(root=ROOT):
    """HEAD 里 game/ 的内容号。工作区的 game/ 有没提交的改动时返回空：查的不是这个提交，不能算数"""
    def git(*a):
        return subprocess.run(["git", "-c", "core.quotepath=false"] + list(a), cwd=root, capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
    dirty = [l for l in git("status", "--porcelain", "--", "game").splitlines() if not l.strip('"').endswith((".uid", ".import", "art/index.json"))]
    return "" if dirty else git("rev-parse", "HEAD:game").strip()


def _passed_path(what, tree):
    return os.path.join(common_root(), "build", "check", "passed", "%s_%s.json" % (what, tree[:16]))


def mark_passed(what, tree, detail):
    p = _passed_path(what, tree)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        json.dump({"what": what, "game_tree": tree, "time": time.strftime("%Y-%m-%d %H:%M"), "detail": detail}, f, ensure_ascii=False)


def passed(what, tree):
    p = _passed_path(what, tree)
    return json.load(open(p, encoding="utf-8")) if tree and os.path.exists(p) else None


# ---------------------------------------------------------------- 出包副本：无头 Godot 不起 MCP 服务

_MCP_GUARD = ('func _start_server() -> void:\n'
              '\tif OS.get_environment("GODOT_MCP_DISABLE") == "1":\n'
              '\t\tprint("[Godot MCP] Server disabled (GODOT_MCP_DISABLE=1)")\n'
              '\t\treturn\n')


def disable_mcp_in_copy(game_dir):
    """出包用的干净副本里给 addons/godot_mcp/plugin.gd 加开关，并给本进程（及子进程）设 GODOT_MCP_DISABLE=1。
    无头 --import / --export 也会加载编辑器插件；Windows 包与网页包并行导出（或用户开着编辑器）时两个进程抢 6505 端口，
    后起的那个 push_error，export_build 按「输出里有 ERROR」判导出失败（11-17 实测）。addons/ 不进包，pck 内容不受影响"""
    os.environ["GODOT_MCP_DISABLE"] = "1"
    p = os.path.join(game_dir, "addons", "godot_mcp", "plugin.gd")
    if not os.path.isfile(p):
        return False
    txt = open(p, encoding="utf-8").read()
    if "GODOT_MCP_DISABLE" in txt:
        return True
    head = "func _start_server() -> void:\n"
    if txt.count(head) != 1:
        raise RuntimeError("plugin.gd 里 _start_server 不是恰好一处，没法加 MCP 开关：%s" % p)
    with open(p, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(txt.replace(head, _MCP_GUARD, 1))
    return True

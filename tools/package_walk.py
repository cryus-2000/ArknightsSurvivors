#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把打好的 Windows 包真的走一遍：标题页 → 开局 → 打到倒下或到点放弃 → 结算 → 主界面 → 图鉴 → 正常退出。两个主题各一遍，同时跑。

  python tools/package_walk.py "build/release/方舟幸存者_Internal_EA_Encrypted_….zip"
  python tools/package_walk.py <zip> --theme sami --limit 420 --new      # 当成第一次打开的新玩家（开场、新手引导都会播，要久一点）

正式包不认测试参数，只能像玩家那样按键。全程静音（Dummy 音频 + 音量 0），窗口在屏幕外，存档放临时目录，不碰玩家的。
看的是：进程还在不在、crash_box.json（每 2 秒写一次局内时间 / 等级 / 怪数）、runs.jsonl（结果、精英化）、日志里有没有 ERROR。
不截图：锁屏后系统不再刷新窗口，从外面截到的永远是第一帧（12-29 夜里就是这样）；画面另看 autoplay_sweep / 录像。
编辑器只报错、打包版却整个退出的那类错误（docs/50 §54.16），这里查得到。
"""
import argparse, ctypes as C, ctypes.wintypes as W, json, os, re, shutil, subprocess, sys, tempfile, threading, time, zipfile
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
U = C.windll.user32 if os.name == "nt" else None
ENTER, ESC, SPACE = 0x0D, 0x1B, 0x20
OVERRIDE = '[audio]\n\ndriver/driver="Dummy"\n\n[display]\n\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(-6000, 100)\n'
MUTE = "[audio]\n\nmaster=0.0\nmusic=0.0\nsfx=0.0\nvoice=0.0\n"
OLD = "\n[progress]\n\nopening_seen=true\nonboard_done=true\nonboard=\"off\"\nseen_intro=true\ntitle_tour=2\n\n[roster]\n\nv=2\nunlocked=[\"saria\"]\n"   # 老玩家：看过开场、做完新手引导、名册只有塞雷娅（队长耐打，活得到第一次精英化）；v 不写会被当成旧存档，补上开局五人


class Game:
    def __init__(self, exe: Path, appdata: Path):
        si = subprocess.STARTUPINFO(); si.dwFlags = 1; si.wShowWindow = 4
        self.p = subprocess.Popen([str(exe), "--audio-driver", "Dummy"], cwd=str(exe.parent), env=dict(os.environ, APPDATA=str(appdata)),
                                  startupinfo=si, creationflags=0x8, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.h = 0
        for _ in range(150):
            hs = self._wins()
            if hs:
                self.h = hs[0]; break
            time.sleep(.1)
        if self.h:
            U.SetWindowPos(self.h, 1, -6000, 100, 0, 0, 0x0011)   # 屏幕外、最底层、不抢焦点

    def _wins(self):
        out = []

        @C.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
        def cb(h, _):
            pid = W.DWORD(); U.GetWindowThreadProcessId(h, C.byref(pid))
            if pid.value == self.p.pid and U.IsWindowVisible(h):
                out.append(h)
            return True
        U.EnumWindows(cb, 0)
        return out

    def alive(self): return self.p.poll() is None

    def key(self, vk, hold=.06):
        sc = U.MapVirtualKeyW(vk, 0)
        U.PostMessageW(self.h, 0x100, vk, 1 | (sc << 16)); time.sleep(hold)
        U.PostMessageW(self.h, 0x101, vk, 1 | (sc << 16) | 0xC0000000)

    def click(self, fx, fy):
        r = W.RECT(); U.GetClientRect(self.h, C.byref(r)); at = (int(fy * r.bottom) << 16) | int(fx * r.right)
        U.PostMessageW(self.h, 0x200, 0, at); time.sleep(.08)
        U.PostMessageW(self.h, 0x201, 1, at); time.sleep(.06)
        U.PostMessageW(self.h, 0x202, 0, at)

    def close(self):
        U.PostMessageW(self.h, 0x10, 0, 0)
        try:
            self.p.wait(15); return True
        except subprocess.TimeoutExpired:
            self.p.kill(); return False


def find(o, k):
    if isinstance(o, dict):
        if k in o:
            return o[k]
        o = list(o.values())
    if isinstance(o, list):
        for v in o:
            r = find(v, k)
            if r is not None:
                return r
    return None


def walk(exe: Path, theme: str, limit: float, root: Path, res: dict, new: bool):
    say = lambda *a: print("[%s]" % theme, *a, flush=True)
    app = root / ("appdata_" + theme); bad = []
    man = json.loads((exe.parent.parent / "release_manifest.json").read_text("utf-8"))
    commit = str(man.get("commit", ""))[:9]
    user = app / ("ArknightsSurvivors_Internal_" + commit if man.get("audience") == "internal" else "ArknightsSurvivors")   # 口径同 export_build.py
    user.mkdir(parents=True)
    (user / "settings.cfg").write_text(MUTE + ("" if new else OLD + "\n[theme_%s]\n\nopening_seen=true\n" % theme) + '\n[theme]\n\ncurrent="%s"\n' % theme, "utf-8", newline="\n")
    runs, box = user / "runs/runs.jsonl", user / "crash_box.json"
    lines = lambda: runs.read_text("utf-8").splitlines() if runs.exists() else []

    def now():
        try:
            x = json.loads(box.read_text("utf-8"))["s"][-1]; return int(x["t"]), int(x["lv"]), int(x["e"])
        except Exception:
            return None
    g = Game(exe, app)
    try:
        if not g.h:
            bad.append("窗口没出来"); return
        time.sleep(14); g.key(ENTER); time.sleep(3)
        if new:   # 名册是空的：先做新手十连，再跟着引导点「图鉴 → 返回 → 集结出发」
            time.sleep(12); g.click(.15, .265); time.sleep(3)
            for _ in range(45):
                g.key(ENTER); time.sleep(1.1)
            got = re.search(r'^unlocked=\[(.*)\]', (user / "settings.cfg").read_text("utf-8"), re.M)
            say("新手十连：名册 %d 人" % (got.group(1).count('"') // 2 if got else 0))
            g.key(ESC); time.sleep(3); g.click(.12, .43); time.sleep(4); g.key(ESC); time.sleep(3)
        g.click(.12, .78); time.sleep(3); g.key(ENTER); time.sleep(3); g.key(ENTER); time.sleep(10)   # 集结出发 → 编队 → 出发
        t0 = time.time(); i = 0; said = 0.0
        while time.time() - t0 < limit and g.alive() and not lines():
            g.key((0x44, 0x57, 0x41, 0x53)[i % 4], 1.5)   # 圈绕大一点：0.6 秒的小圈等于站着挨打，半分钟就倒，走不到精英化
            g.key(0x31 + i % 3); time.sleep(.2); g.key(ENTER); time.sleep(.1)   # 1 / 2 / 3 轮着选：有的选项要源石锭，买不起
            i += 1
            if i % 3 == 0:
                g.key(0x51); g.key(SPACE)      # 终结技、冲刺
            if i % 7 == 0:
                g.key(0x45)                    # 离开商人
            if theme == "sami" and i % 23 == 0:
                g.key(0x54); time.sleep(1.2); g.key(ESC)   # 密文板面板开一下再关
            if time.time() - said > 30:
                said = time.time(); say("局内 秒 / 等级 / 怪数", now())
        if g.alive() and not lines():
            g.key(ESC); time.sleep(1.5); g.key(0x54); time.sleep(1); g.key(0x54); time.sleep(5)       # 暂停 → 放弃
        if g.alive():
            time.sleep(6); g.click(.492, .942); time.sleep(6)       # 结算 → 返回主界面
            g.click(.12, .43); time.sleep(4); g.key(ESC); time.sleep(2)   # 图鉴进出
        if not g.alive():
            bad.append("中途自己退出了，最后 秒 / 等级 / 怪数 %s" % (now(),))
        elif not g.close():
            bad.append("关窗口 15 秒还没退")
        rec = json.loads(lines()[-1]) if lines() else None
        if rec is None:
            bad.append("没能开局" if now() is None else "没有对局记录")
        else:
            say("对局：结果 %s · %s 秒 · 等级 %s · 地图 %s · 干员 %s · 精英化 %s" % (find(rec, "result"), find(rec, "t"), find(rec, "level"), rec["meta"].get("map"),
                [o.get("id") for o in find(rec, "ops") or []], find(rec, "elite_t")))
        logs = "".join(p.read_text("utf-8", "replace") for p in (user / "logs").glob("*.log"))
        errs = [l for l in logs.splitlines() if re.search(r"SCRIPT ERROR|SHADER ERROR|^ERROR", l) and "resources still in use" not in l]
        if errs:
            bad.append("日志报错 %d 条：%s" % (len(errs), errs[0][:160]))
            ls = logs.splitlines(); k = ls.index(errs[0])
            say("报错前后：\n    " + "\n    ".join(x[:200] for x in ls[max(0, k - 12):k + 9]))   # 日志随临时目录一起删，这里留下前后文
    finally:
        if g.alive():
            g.p.kill()
        res[theme] = bad


def main() -> int:
    ap = argparse.ArgumentParser(); ap.add_argument("zip"); ap.add_argument("--theme"); ap.add_argument("--limit", type=float, default=300.0)
    ap.add_argument("--new", action="store_true", help="第一次打开的新玩家（带开场和新手引导）")
    a = ap.parse_args()
    if U is None:
        print("只能在 Windows 上跑"); return 2
    root = Path(tempfile.mkdtemp(prefix="ark_walk_"))
    try:
        zipfile.ZipFile(a.zip).extractall(root / "pkg")
        exe = next((root / "pkg").rglob("ArknightsSurvivors.exe")); (exe.parent / "override.cfg").write_text(OVERRIDE, "utf-8", newline="\n")
        res: dict = {}; ts = []
        for th in ([a.theme] if a.theme else ["sami", "deep_sea"]):
            ts.append(threading.Thread(target=walk, args=(exe, th, a.limit, root, res, a.new))); ts[-1].start(); time.sleep(3)
        for t in ts:
            t.join()
        for th, bad in res.items():
            print("%s %s%s" % ("失败" if bad else "通过", th, "：" + "；".join(bad) if bad else ""))
        return 1 if any(res.values()) or not res else 0
    finally:
        time.sleep(1); shutil.rmtree(root, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())

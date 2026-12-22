"""把当前工作树的 game/ 复制一份再跑（px_ab.py / gd_profile.py 的 --snap）：长跑期间可以继续改代码，跑的那份不受影响。

  from game_snap import snap
  path = snap("名字")      # build/_snap/<名字>/game，增量镜像（robocopy /MIR，第二次起几秒）；同名的正在跑时不要再调
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import godot_runner as gr  # noqa: E402


def snap(name):
    dst = os.path.join(gr.common_root(), "build", "_snap", name, "game")
    os.makedirs(dst, exist_ok=True)
    r = subprocess.run(["robocopy", os.path.join(ROOT, "game"), dst, "/MIR", "/MT:16", "/NFL", "/NDL", "/NJH", "/NJS", "/NP", "/R:2", "/W:1"], capture_output=True)
    if r.returncode >= 8:
        raise SystemExit("robocopy 失败（%d）：%s" % (r.returncode, r.stdout.decode("mbcs", "replace")[-400:]))
    return dst

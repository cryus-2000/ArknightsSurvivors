# 萨米 Boss 实战时间轴图：读 Godot 输出里的 FXTL 行（mech_fx.gd --fxtl），画「起手 / 预警 / 命中 / 收招 / 压力层出现」
# 用法：python tools/sami_fx_timeline.py <log> <out.png> [--t0 秒] [--len 秒] [--boss blade]
import sys, re
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager

args = sys.argv[1:]
log, out = args[0], args[1]
t0 = float(args[args.index("--t0") + 1]) if "--t0" in args else None
ln = float(args[args.index("--len") + 1]) if "--len" in args else 20.0
boss = args[args.index("--boss") + 1] if "--boss" in args else None
for f in ["Microsoft YaHei", "SimHei"]:
    if any(f in x.name for x in font_manager.fontManager.ttflist):
        plt.rcParams["font.sans-serif"] = [f]
        break
ev = []
for line in open(log, encoding="utf-8", errors="ignore"):
    m = re.match(r"FXTL ([\d.]+) (\S+) (.*)", line.strip())
    if m:
        ev.append((float(m.group(1)), m.group(2), m.group(3)))
if not ev:
    sys.exit("no FXTL lines")
if t0 is None:
    t0 = min(t for t, k, _ in ev if k in ("warn", "pose"))
ev = [(t - t0, k, i) for t, k, i in ev if t0 <= t <= t0 + ln and (boss is None or k in ("player_hit",) or i.split()[0] in (boss, boss + "2"))]
rows = {"压力层": 0, "命中": 1, "结算": 2, "预警": 3, "起手（出招动作）": 4}
fig, ax = plt.subplots(figsize=(16, 4.6))
for t, k, i in ev:
    p = i.split()
    if k == "warn":
        dur = float(re.search(r"dur=([\d.]+)", i).group(1))
        harm = "dmg=1" in i
        ax.barh(rows["预警"], dur, left=t, height=0.55, color="#c0392b" if harm else "#95a5a6", alpha=0.75, edgecolor="#222")
        if p[1] != "-":
            ax.text(t, rows["预警"] + 0.38, p[1], fontsize=8)
    elif k == "pose":
        rel = float(re.search(r"rel=([\d.]+)", i).group(1))
        ax.barh(rows["起手（出招动作）"], rel, left=t, height=0.45, color="#2c3e50", alpha=0.7)
        ax.barh(rows["起手（出招动作）"], 1.24, left=t + rel, height=0.45, color="#7f8c8d", alpha=0.6)   # 出手后收招（攻击帧条剩余约 1.24 秒）
    elif k == "hit_t":
        ax.plot([t], [rows["结算"]], marker="v", color="#e74c3c", ms=9)
    elif k == "player_hit":
        ax.plot([t], [rows["命中"]], marker="*", color="#f1c40f", ms=13, mec="#333")
    elif k == "layer":
        ax.plot([t], [rows["压力层"]], marker="s", color="#34495e", ms=8)
ax.set_yticks(list(rows.values()))
ax.set_yticklabels(list(rows.keys()))
ax.set_xlim(0, ln)
ax.set_xticks([x * 0.5 for x in range(int(ln * 2) + 1)], minor=True)
ax.set_xticks(range(int(ln) + 1))
ax.grid(axis="x", which="major", alpha=0.4)
ax.grid(axis="x", which="minor", alpha=0.12)
ax.set_xlabel("秒（录像起点 = 0）")
ax.set_title("实战时间轴：起手（深色 = 出招动作到出手，灰 = 收招）/ 预警（红 = 伤人，灰 = 提示）/ 结算 ▼ / 命中 ★ / 压力层出现 ■")
plt.tight_layout()
plt.savefig(out, dpi=110)
print("ok", len(ev))

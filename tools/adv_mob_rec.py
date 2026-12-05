# -*- coding: utf-8 -*-
"""危机合约「进阶杂兵」演示录像（docs/425 §12.31）：真实对局里在队长旁刷几只某种进阶型，机器人照常打，录一段原速 mp4 给协调人审。
1920×1080、--realtime 30 帧、原色原速；音轨 = 真正放出的音效（测试局静音，--sfxtrace 记录后离线混，同 tools/duck_rec.py）。
左上角标出种类名。只录游戏画面，不改游戏数据。

用法：python tools/adv_mob_rec.py slider_adv [--theme deep_sea] [--at 40] [--n 3] [--secs 14] [--extra "..."]
输出：主仓库 Claude outputs/adv_mobs_1205/<id>.mp4
"""
import argparse, glob, json, os, re, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import exu_sync_rec as R

ROOT = R.ROOT
FPS = R.FPS
ap = argparse.ArgumentParser()
ap.add_argument("type")
ap.add_argument("--theme", default="")
ap.add_argument("--seed", type=int, default=1)
ap.add_argument("--at", type=float, default=40.0, help="刷出时刻（游戏秒）")
ap.add_argument("--n", type=int, default=3, help="刷几只（围在队长周围）")
ap.add_argument("--dist", type=float, default=300.0, help="离队长多远")
ap.add_argument("--secs", type=float, default=14.0)
ap.add_argument("--op", default="", help="队长 id（缺省按 seed）")
ap.add_argument("--bot", default="expert")
ap.add_argument("--crf", type=int, default=20)
ap.add_argument("--viewh", type=int, default=760, help="render/view_h_desk（缺省 760 ≈ 拉近 1.4 倍，看得清招式）；0 = 正常镜头")
ap.add_argument("--extra", default="", help="透传给游戏的额外参数（空格分隔）")
ap.add_argument("--label", default="")
ap.add_argument("--also", default="", help="同时刷的其他种类 <id>:<只数>,…（亢角兽带几只普通角兽看连带临战）")
ap.add_argument("--out", default="")
a = ap.parse_args()

theme = a.theme or ("sami" if a.type in ("snsbr_adv", "mhshep_adv") else "deep_sea")
OUT = os.path.join(GR.common_root(), "Claude outputs", "adv_mobs_1205")
WORK = os.path.join(GR.common_root(), "build", "adv_mob_rec", a.type)
fdir = os.path.join(WORK, "frames")
shutil.rmtree(fdir, ignore_errors=True)
os.makedirs(fdir)
os.makedirs(OUT, exist_ok=True)
GR.ensure_imported(os.path.join(ROOT, "game"))
import math
toks = []
for k in range(a.n):
    ang = -0.5 + k * (2.0 * math.pi / max(1, a.n))
    toks.append("%s@%d:%d" % (a.type, int(math.cos(ang) * a.dist), int(math.sin(ang) * a.dist * 0.8)))
for part in [x for x in a.also.split(",") if x]:
    tid, cnt = (part.split(":") + ["1"])[:2]
    for k in range(int(cnt)):
        ang = 0.3 + k * (2.0 * math.pi / max(1, int(cnt)))
        toks.append("%s@%d:%d" % (tid, int(math.cos(ang) * a.dist * 0.7), int(math.sin(ang) * a.dist * 0.6)))
t0 = a.at - 0.5
args = [GR.find_godot(), "--path", os.path.join(ROOT, "game"), "--audio-driver", "Dummy", "--fixed-fps", str(FPS), "--resolution", "1920x1080", "--",
        "--balance", "--realtime", "--nodeath", "--seed=%d" % a.seed, "--bot=" + a.bot, "--theme=" + theme,
        "--spawnat=%g:%s" % (a.at, ";".join(toks)),
        "--rtfrom=%g" % (t0 - 3), "--recframes=%g,%d" % (t0, int(a.secs * FPS)), "--shotdir=" + fdir.replace(os.sep, "/"),
        "--sfxtrace", "--advlog", "--maxt=%d" % (t0 + a.secs + 3)] + (["--op=" + a.op] if a.op else []) + (["--bal=render/view_h_desk=%d" % a.viewh] if a.viewh else []) + a.extra.split()
out, err, to = GR.run_godot(args, 3000)
open(os.path.join(WORK, "run.log"), "w", encoding="utf-8").write(" ".join(args) + "\n" + out + "\n----\n" + err)
errs = GR.script_errors(out, err)
tr = None
import collections
evc = collections.Counter()
for ln in out.splitlines():
    if ln.startswith("SFXTRACE "):
        tr = json.loads(ln[9:])
    m = re.match(r"ADVEV (\S+) (\S+) t=([\d.]+)", ln)
    if m and t0 <= float(m.group(3)) <= t0 + a.secs:
        evc[m.group(1) + ":" + m.group(2)] += 1
print("录像段内进阶行为触发：", dict(evc))
frames = sorted(glob.glob(os.path.join(fdir, "rec_*.png")))
if errs or to or not frames or tr is None:
    print("失败：", "超时" if to else ("；".join(errs[:3]) or "没有帧 / SFXTRACE"), len(frames), os.path.join(WORK, "run.log"))
    sys.exit(1)
n = len(frames)
if a.label:
    R.label_frames(fdir, a.label)
f0 = tr["frame0"]
ev = [[e[0] - f0, e[1], e[2], e[3]] for e in tr["trace"] if 0 <= e[0] - f0 < n]
wav = os.path.join(WORK, "mix.wav")
R.write_wav(wav, R.mix(ev, 0, n))
import imageio_ffmpeg
ff = imageio_ffmpeg.get_ffmpeg_exe()
final = a.out or os.path.join(OUT, "%s.mp4" % a.type)
crf = a.crf
while True:
    subprocess.run([ff, "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(fdir, "rec_%05d.png"), "-i", wav, "-frames:v", str(n),
                    "-vf", "scale=1920:1080:flags=neighbor", "-c:v", "libx264", "-crf", str(crf), "-preset", "slow", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", "-shortest", final], check=True)
    mb = os.path.getsize(final) / 1048576.0
    if mb <= 25.0 or crf >= 32:
        break
    crf += 2
print("帧", n, "；crf", crf, "；%.1f MiB" % mb, final)

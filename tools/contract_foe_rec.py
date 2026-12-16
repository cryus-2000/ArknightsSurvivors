# -*- coding: utf-8 -*-
"""危机合约 v0.7 敌招演示录像（docs/425 §14.9 N6 猎杀小队 / N7 狙击压制）：真实合约对局，机器人照常打，录一段原速 mp4 给协调人审。
1920×1080、--realtime 30 帧、原色原速、正常镜头；音轨 = 真正放出的音效（测试局静音，--sfxtrace 离线混，同 tools/adv_mob_rec.py）。
一条一招：hunt 只开猎杀小队，snipe 只开狙击压制；用 --bal=enemy/cc_foe_start 把第一次提前到 --start 秒。

用法：python tools/contract_foe_rec.py hunt|snipe [--tier 1] [--start 20] [--secs 14] [--seed 1] [--op skadi]
输出：--out（缺省 build/contract_foe_rec/<招>.mp4）
"""
import argparse, glob, json, os, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import exu_sync_rec as R

ROOT = R.ROOT
FPS = R.FPS
NAMES = {"hunt": "猎杀小队", "snipe": "狙击压制"}
ap = argparse.ArgumentParser()
ap.add_argument("kind", choices=sorted(NAMES))
ap.add_argument("--tier", type=int, default=1)
ap.add_argument("--start", type=float, default=20.0, help="第一次出招的游戏秒（猎杀小队的预警在这之前 1.5 秒）")
ap.add_argument("--lead", type=float, default=2.5, help="录像从第一次出招前多少秒开始")
ap.add_argument("--secs", type=float, default=14.0)
ap.add_argument("--seed", type=int, default=1)
ap.add_argument("--op", default="skadi")
ap.add_argument("--bot", default="expert")
ap.add_argument("--crf", type=int, default=20)
ap.add_argument("--out", default="")
a = ap.parse_args()

WORK = os.path.join(GR.common_root(), "build", "contract_foe_rec", a.kind)
fdir = os.path.join(WORK, "frames")
shutil.rmtree(fdir, ignore_errors=True)
os.makedirs(fdir)
GR.ensure_imported(os.path.join(ROOT, "game"))
t0 = a.start - a.lead
args = [GR.find_godot(), "--path", os.path.join(ROOT, "game"), "--audio-driver", "Dummy", "--fixed-fps", str(FPS), "--resolution", "1920x1080", "--",
        "--balance", "--realtime", "--nodeath", "--seed=%d" % a.seed, "--bot=" + a.bot, "--theme=deep_sea", "--op=" + a.op,
        "--contract=%s:%d" % (a.kind, a.tier), "--bal=enemy/cc_foe_start=%g" % a.start,
        "--rtfrom=%g" % max(0.0, t0 - 3), "--recframes=%g,%d" % (t0, int(a.secs * FPS)), "--shotdir=" + fdir.replace(os.sep, "/"),
        "--sfxtrace", "--maxt=%d" % (t0 + a.secs + 3)]
out, err, to = GR.run_godot(args, 3000)
open(os.path.join(WORK, "run.log"), "w", encoding="utf-8").write(" ".join(args) + "\n" + out + "\n----\n" + err)
errs = GR.script_errors(out, err)
tr = None
ev_lines = []
for ln in out.splitlines():
    if ln.startswith("SFXTRACE "):
        tr = json.loads(ln[9:])
    if ln.startswith("CFOE ") or ln.startswith("CONTRACT "):
        ev_lines.append(ln)
print("\n".join(ev_lines))
frames = sorted(glob.glob(os.path.join(fdir, "rec_*.png")))
if errs or to or not frames or tr is None:
    print("失败：", "超时" if to else ("；".join(errs[:3]) or "没有帧 / SFXTRACE"), len(frames), os.path.join(WORK, "run.log"))
    sys.exit(1)
n = len(frames)
R.label_frames(fdir, "%s %s" % (NAMES[a.kind], "Ⅰ" if a.tier == 1 else "Ⅱ"))
f0 = tr["frame0"]
ev = [[e[0] - f0, e[1], e[2], e[3]] for e in tr["trace"] if 0 <= e[0] - f0 < n]
wav = os.path.join(WORK, "mix.wav")
R.write_wav(wav, R.mix(ev, 0, n))
import imageio_ffmpeg
ff = imageio_ffmpeg.get_ffmpeg_exe()
final = a.out or os.path.join(WORK, "%s.mp4" % a.kind)
os.makedirs(os.path.dirname(final), exist_ok=True)
crf = a.crf
while True:
    subprocess.run([ff, "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(fdir, "rec_%05d.png"), "-i", wav, "-frames:v", str(n),
                    "-vf", "scale=1920:1080:flags=neighbor", "-c:v", "libx264", "-crf", str(crf), "-preset", "slow", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", "-shortest", final], check=True)
    mb = os.path.getsize(final) / 1048576.0
    if mb <= 25.0 or crf >= 32:
        break
    crf += 2
print("帧", n, "；crf", crf, "；%.1f MiB" % mb, final)

# -*- coding: utf-8 -*-
"""危机合约界面全流程录像（docs/425 §10 / docs/62 §3.26）：标题入口 → 三角格转场 → 通道主页 → 条目板点级 → 结算 → 回主页排行进场。
水月、萨米各录一段（game 内 --ccflow 驱动，--fixed-fps 30 原速），左上角标段名，拼成一个 1080p mp4。
用法：python tools/contract_flow_rec.py <输出.mp4> [--only deep_sea|sami] [--nav]
--nav（12-15）：只录通道内进出转场（标题 → 主页 → 条目板 → 返回主页 → 返回标题，游戏内 --ccflow=nav），从 2.8 秒起截约 8 秒
"""
import glob, os, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import exu_sync_rec as R

FPS = 30
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "build", "contract_flow_rec")
SEGS = [
    ("deep_sea", "水月 · 危机合约全流程（出发后跳过局内）", ["--theme=deep_sea", "--ccrec=20:skadi:702"]),
    ("sami", "萨米 · 危机合约全流程（出发后跳过局内）", ["--theme=sami", "--ccrec=15:skadi:731"]),
]


def ffmpeg():
    import imageio_ffmpeg
    return imageio_ffmpeg.get_ffmpeg_exe()


def label_top(fdir, text):
    """段名小字放在画面顶部正中（合约各屏顶栏中间是空的，左上是标题）"""
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 20)
    for p in sorted(glob.glob(os.path.join(fdir, "rec_*.png"))):
        im = Image.open(p).convert("RGB")
        d = ImageDraw.Draw(im)
        w = d.textlength(text, font=font)
        x = (im.width - w) / 2
        d.rectangle([x - 10, 0, x + w + 10, 32], fill=(10, 12, 16))
        d.text((x, 3), text, font=font, fill=(225, 228, 232))
        im.save(p)


def record(name, label, extra, flow="--ccflow"):
    fdir = os.path.join(OUT, "frames_" + name)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    GR.ensure_imported(GAME)
    args = [GR.find_godot(), "--path", GAME, "--audio-driver", "Dummy", "--fixed-fps", str(FPS), "--resolution", "1920x1080", "--",
            flow, "--ccopen", "--shotdir=" + fdir.replace(os.sep, "/")] + extra
    out, err, to = GR.run_godot(args, 900)
    errs = GR.script_errors(out, err)
    for ln in out.splitlines():
        if ln.startswith("CCFLOW"):
            print(name, ln)
    frames = sorted(glob.glob(os.path.join(fdir, "rec_*.png")))
    if errs or not frames:
        print(name, "失败：", "超时" if to else ("；".join(errs[:3]) or "没有帧"))
        return None
    label_top(fdir, label)
    mp4 = os.path.join(OUT, "seg_%s.mp4" % name)
    subprocess.run([ffmpeg(), "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(fdir, "rec_%05d.png"),
                    "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", mp4], check=True)
    print(name, "帧数 %d（%.1f 秒）" % (len(frames), len(frames) / FPS), mp4)
    return mp4


def main():
    a = sys.argv[1:]
    final = a[0]
    only = a[a.index("--only") + 1] if "--only" in a else ""
    os.makedirs(OUT, exist_ok=True)
    nav = "--nav" in a
    if nav:
        segs = [record(n, lb.replace("全流程（出发后跳过局内）", "进出转场"), ex, "--ccflow=nav") for n, lb, ex in SEGS if n == (only or "deep_sea")]
        if None in segs:
            return 1
        os.makedirs(os.path.dirname(os.path.abspath(final)), exist_ok=True)
        subprocess.run([ffmpeg(), "-y", "-loglevel", "error", "-ss", "2.8", "-i", segs[0], "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p",
                        "-movflags", "+faststart", final], check=True)
        print("视频", final, "%.1f MiB" % (os.path.getsize(final) / 1048576))
        return 0
    segs = [record(n, lb, ex) for n, lb, ex in SEGS if not only or n == only]
    if None in segs:
        return 1
    lst = os.path.join(OUT, "list.txt")
    open(lst, "w", encoding="utf-8").write("".join("file '%s'\n" % s.replace("\\", "/") for s in segs))
    os.makedirs(os.path.dirname(os.path.abspath(final)), exist_ok=True)
    subprocess.run([ffmpeg(), "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", "-movflags", "+faststart", final], check=True)
    print("视频", final, "%.1f MiB" % (os.path.getsize(final) / 1048576))
    return 0


if __name__ == "__main__":
    sys.exit(main())

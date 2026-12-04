# -*- coding: utf-8 -*-
"""最终 Boss 无敌段「免疫」提醒录像（12-04，docs/435 §四.2）：伊祖米克照正式登场走 20 秒学习期（无敌），
头像环冷灰 + 慢转刻度提醒；第 8 秒按 Q 照常放出（Boss 身上免疫火花 + 弹开声、杂兵照常被清），17 秒再充满，20 秒免疫结束亮闪（12-04 改「只提醒、不拦截」）。
原速 30 帧 / 秒（--realtime），原色；测试局静音，--sfxtrace 记下真正放出的音效离线混进 mp4。
用法：python tools/ult_lock_rec.py [--out <目录>] [--touch]
输出：主仓库 build/ult_lock_1204/免疫提醒_伊祖米克学习期[_触屏].mp4
"""
import argparse, glob, os, shutil, subprocess, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import godot_runner as GR
import exu_sync_rec as EX

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = EX.FPS
REC_T0, SECS = 150.5, 17.0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(GR.common_root(), "build", "ult_lock_1204"))
    ap.add_argument("--touch", action="store_true", help="触屏版式（Q 键）")
    ap.add_argument("--close", action="store_true", help="近景短片：队长钉在 Boss 正下方 150、第 4 秒放 Q，只录放 Q → 免疫火花约 5 秒")
    a = ap.parse_args()
    import imageio_ffmpeg
    ff = imageio_ffmpeg.get_ffmpeg_exe()
    os.makedirs(a.out, exist_ok=True)
    GR.ensure_imported(os.path.join(ROOT, "game"))
    tag = "_触屏" if a.touch else ""
    fdir = os.path.join(a.out, "frames" + tag)
    shutil.rmtree(fdir, ignore_errors=True)
    os.makedirs(fdir)
    t0, secs, qf, qp, lab = REC_T0, SECS, "0,17", "8", "伊祖米克学习期（无敌 20 秒）：Q 满时冷灰提醒；第 8 秒放 Q（免疫火花 + 清杂兵），17 秒再充满，20 秒免疫结束亮闪"
    if a.close:
        t0, secs, qf, qp, lab = 152.0, 5.0, "0", "4", "伊祖米克学习期：放 Q → 打到无敌 Boss 的免疫火花 + 弹开声"
        tag += "_近景"
        fdir = os.path.join(a.out, "frames" + tag)
        shutil.rmtree(fdir, ignore_errors=True)
        os.makedirs(fdir)
    nf = int(secs * FPS)
    args = [GR.find_godot(), "--path", os.path.join(ROOT, "game"), "--audio-driver", "Dummy", "--fixed-fps", str(FPS), "--",
            "--autotest", "--seed=1", "--op=mizuki", "--bossacts=izumik_learn", "--realtime", "--bal=boss/acts_demo_len=60",
            "--qfull=" + qf, "--qpress=" + qp, "--recframes=%g,%d" % (t0, nf), "--shotdir=" + fdir.replace(os.sep, "/"), "--sfxtrace"]
    if a.touch:
        args.append("--touch")
    if a.close:
        args.append("--qpin")
    out, err, to = GR.run_godot(args, 900)
    open(os.path.join(a.out, "run%s.log" % tag), "w", encoding="utf-8").write(out + "\n----\n" + err)
    errs = GR.script_errors(out, err)
    tr = None
    import json
    for ln in out.splitlines():
        if ln.startswith("SFXTRACE "):
            tr = json.loads(ln[9:])
    n = len(glob.glob(os.path.join(fdir, "rec_*.png")))
    print("%d 帧；%s" % (n, "超时" if to else ("；".join(errs[:3]) or "无脚本错误")), flush=True)
    if n == 0:
        sys.exit(1)
    EX.label_frames(fdir, lab)
    wav = os.path.join(fdir, "mix.wav")
    if tr is not None:
        EX.write_wav(wav, EX.mix(tr["trace"], tr["frame0"], n))
    mp4 = os.path.join(a.out, "免疫提醒_伊祖米克学习期%s.mp4" % tag)
    cmd = [ff, "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(fdir, "rec_%05d.png")]
    if tr is not None:
        cmd += ["-i", wav, "-c:a", "aac", "-b:a", "192k", "-shortest"]
    cmd += ["-vf", "scale=1280:-2", "-c:v", "libx264", "-crf", "24", "-pix_fmt", "yuv420p", mp4]
    subprocess.run(cmd, check=True)
    shutil.rmtree(fdir, ignore_errors=True)
    print(mp4)


if __name__ == "__main__":
    main()

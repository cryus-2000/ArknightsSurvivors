"""Record only the new pilot FX: controlled showcase and 30–60s late battle.

All launches use godot_runner, Dummy audio and its no-focus window placement.
Example: python tools/px_ul_pilot_rec.py --op mizuki --mode both --secs 45
Use --sanity for a short headless scene check, without recording.
"""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

import godot_runner as GR
import imageio_ffmpeg
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FPS = 30
LIMIT = 25 * 1024 * 1024


def run_checked(args, log, marker, timeout=3600):
    # runner owns process creation, concurrency and no-focus handling; retain its
    # process handle here because its legacy return tuple omits the exit status.
    popen = subprocess.Popen
    launched = []

    def track(*pargs, **kwargs):
        proc = popen(*pargs, **kwargs)
        if pargs and isinstance(pargs[0], list) and pargs[0] == args:
            launched.append(proc)
        elif pargs and isinstance(pargs[0], list) and str(pargs[0][0]) == str(args[0]):
            launched.append(proc)
        return proc

    subprocess.Popen = track
    try:
        stdout, stderr, timed_out = GR.run_godot(args, timeout)
    except BaseException:
        for proc in launched:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()
        raise
    finally:
        subprocess.Popen = popen
    code = launched[-1].returncode if launched else None
    log.write_text(stdout + "\n" + stderr + f"\nEXIT_STATUS={code}\n", encoding="utf-8")
    errors = GR.script_errors(stdout, stderr)
    if timed_out or code != 0 or errors or marker not in stdout:
        raise RuntimeError(f"Capture failed: timeout={timed_out}, exit={code}, errors={errors[:4]}; {log}")


def encode(frames, target, expected):
    files = sorted(frames.glob("rec_*.png"))
    if len(files) != expected or any(p.name != f"rec_{i:05d}.png" for i, p in enumerate(files)):
        raise RuntimeError(f"Incomplete frame sequence: expected {expected}, found {len(files)}")
    for path in [files[0], files[-1]]:
        with Image.open(path) as im:
            if im.size != (1920, 1080):
                raise RuntimeError(f"Wrong capture dimensions: {im.size}, {path}")
    seconds = expected / FPS
    bitrate = int(LIMIT * 0.90 * 8 / seconds)
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    for attempt in range(3):
        subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-framerate", str(FPS),
                        "-i", str(frames / "rec_%05d.png"), "-frames:v", str(expected),
                        "-an", "-c:v", "libx264", "-preset", "slow", "-pix_fmt", "yuv420p",
                        "-b:v", str(bitrate), "-maxrate", str(bitrate), "-bufsize", str(bitrate * 2),
                        "-movflags", "+faststart", str(target)], check=True)
        if target.stat().st_size <= LIMIT:
            decoded, duration = imageio_ffmpeg.count_frames_and_secs(str(target))
            if decoded != expected or abs(duration - seconds) > 0.1:
                raise RuntimeError(f"Encoded timing mismatch: frames={decoded}, duration={duration}")
            return {"frames": expected, "fps": FPS, "seconds": seconds, "bytes": target.stat().st_size}
        bitrate = int(bitrate * LIMIT / target.stat().st_size * 0.92)
    raise RuntimeError(f"Video exceeds 25 MiB: {target}")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--op", choices=["mizuki", "eyjafjalla", "eyja"], required=True)
    ap.add_argument("--mode", choices=["showcase", "late", "both"], default="both")
    ap.add_argument("--secs", type=int, default=45)
    ap.add_argument("--at", type=int, default=420)
    ap.add_argument("--out", type=Path)
    ap.add_argument("--sanity", action="store_true")
    ap.add_argument("--low", action="store_true", help="Record only the low-tier showcase with fx/px_ul_lo=1")
    a = ap.parse_args()
    if not 30 <= a.secs <= 60:
        ap.error("--secs must be 30–60")
    if not 420 <= a.at <= 540 - a.secs:
        ap.error("late clip must remain within 7:00–9:00")
    who = "eyjafjalla" if a.op == "eyja" else a.op
    if a.low:
        if a.mode == "late":
            ap.error("--low only records the showcase")
        a.mode = "showcase"
    suffix = "_low" if a.low else ""
    out = (a.out or Path(GR.common_root()) / "Claude outputs" / f"pixelfx_unleashed_{who}").resolve()
    out.mkdir(parents=True, exist_ok=True)
    temp_parent = (ROOT / "build" / "px_ul_pilot_frames").resolve()
    temp_parent.mkdir(parents=True, exist_ok=True)
    tempfile.tempdir = str(temp_parent)  # runner's isolated userdir also stays in the writable workspace.
    temp = Path(tempfile.mkdtemp(prefix=f"{who}_", dir=temp_parent)).resolve()
    # Only remove this newly-created directory, never a user-supplied path.
    assert temp.parent == temp_parent and temp != temp_parent
    try:
        base = [GR.find_godot(), "--path", str(ROOT / "game"), "--audio-driver", "Dummy", "--fixed-fps", "30"]
        user = ["--balance", "--realtime", "--playclock", "--winsize=1920x1080", "--nodeath", "--seed=13", f"--op={who}",
                "--bal=fx/px_unleashed=1", "--bal=ult/test_fill_at=-1", "--bal=ult/test_swarm_at=-1"]
        user += ["--bal=fx/px_ul_lo=" + ("1" if a.low else "0")]
        report = {"operator": who, "new_only": True, "low": a.low, "clips": {}}
        if a.sanity or a.mode in ["showcase", "both"]:
            frames = temp / "showcase"
            frames.mkdir()
            args = base + (["--headless"] if a.sanity else ["--resolution", "1920x1080"])
            args += ["res://tests/px_ul_pilot_capture.tscn", "--"] + user
            args += [f"--capture-op={who}", f"--capture-out={frames.as_posix()}"]
            if a.sanity:
                args += ["--capture-sanity", "--bal=render/look_white_lift=0"]  # Dummy renderer cannot compile actor_light's texture builtins.
            run_checked(args, out / (("sanity" if a.sanity else "showcase") + suffix + ".log"),
                        "PX_UL_SANITY_OK" if a.sanity else "PX_UL_SHOWCASE_OK", 60 if a.sanity else 3600)
            manifest = json.loads((frames / "showcase.json").read_text(encoding="utf-8"))
            validate_showcase(manifest, a.sanity)
            if a.sanity:
                shutil.copy2(frames / "showcase.json", out / ("sanity" + suffix + "_timeline.json"))
                print("Headless capture sanity passed, including core-only stages")
                return
            report["clips"]["showcase"] = encode(frames, out / ("showcase_low.mp4" if a.low else "showcase_new.mp4"), manifest["frames"])
            shutil.copy2(frames / "showcase.json", out / ("showcase" + suffix + "_timeline.json"))
        if a.mode in ["late", "both"]:
            frames = temp / "late"
            frames.mkdir()
            mates = [x for x in ["saria", "lumen", "skadi", "exusiai", "mizuki", "eyjafjalla"] if x != who][:5]
            args = base + ["--resolution", "1920x1080", "--"] + user
            args += ["--bot=expert", "--maxprog", "--squad=" + ",".join(mates),
                     f"--rtfrom={a.at - 3}", f"--recframes={a.at},{a.secs * FPS}",
                     f"--shotdir={frames.as_posix()}", f"--maxt={a.at + a.secs + 10}"]
            run_checked(args, out / "late.log", "BALANCE ")
            report["clips"]["late"] = encode(frames, out / "late_new.mp4", a.secs * FPS)
        (out / ("capture" + suffix + "_report.json")).write_text(json.dumps(report, indent=2), encoding="utf-8")
        print(json.dumps(report, indent=2))
    finally:
        if temp.resolve().parent != temp_parent or temp.is_symlink():
            raise RuntimeError(f"Refusing to remove unexpected frame directory: {temp}")
        shutil.rmtree(temp)


def validate_showcase(manifest, sanity=False):
    normal_count = 1 if sanity else 2
    expected = [(stage, deco) for stage in ["attack", "s1", "s2", "s3", "ult", "tm"]
                for deco in [1.0] * normal_count + [0.0]]
    actual = [(s["stage"], s.get("deco_k")) for s in manifest["stages"]]
    if actual != expected or not all(s["triggered"] for s in manifest["stages"]):
        raise RuntimeError("Showcase is missing a triggered normal/core-only stage or its decoration coefficient")


if __name__ == "__main__":
    main()

"""Windows 引擎：给官方 Godot 4.7.2 打我们的提速补丁，按真实对局的记录编译（docs/467）。

  engine_build.py source                 解开官方源码（build/_engine/src）并打补丁
  engine_build.py build <名字> [--mode tuned|record|plain]
                                         编一个试验引擎（不带密钥，不能发布）→ build/_engine/<名字>.exe
  engine_build.py record <引擎.exe>      用 --mode record 编的引擎跑四局真实对局，更新 tools/engine/game.profdata.xz
                                         （引擎旁边要有同名 .pck）
  engine_build.py patch                  把 build/_engine/src 里改过的地方存回 tools/engine/godot-4.7.2.patch

发布用的模板仍由 prepare_encrypted_template.py 编，它用同一份补丁、记录和参数。密钥只在那边，这里从不读它。
"""
import argparse, hashlib, lzma, os, shutil, subprocess, sys, threading, time, zipfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import godot_runner as gr

HERE = Path(__file__).resolve().parent / 'engine'
PATCH = HERE / 'godot-4.7.2.patch'
PROFILE = HERE / 'game.profdata.xz'
COMMIT = 'ed1daf0bf001b61586d9930840f2f1394092c079'
TOOLCHAIN = 'llvm-mingw-20260922-ucrt-x86_64'
SOURCE_ZIP = Path.home() / '.codex' / 'private' / 'ArknightsSurvivors' / 'godot-source.zip'
WORK = Path(gr.common_root()) / 'build' / '_engine'
SRC = WORK / 'src'

def toolchains():
    return Path(os.environ.get('ARK_TOOLCHAINS') or Path(gr.common_root()).parent / 'toolchains')

def patch_digest():
    return hashlib.sha256(PATCH.read_bytes()).hexdigest()

def apply_patch(src):
    """给一份官方源码打补丁。打过同一份就不动，打过别的就报错（要重新解一份源码）。"""
    src = Path(src); mark = src / '.ark-patch'
    if mark.exists():
        if mark.read_text(encoding='ascii').strip() == patch_digest():
            return
        raise SystemExit('源码打过另一版补丁：删掉 %s 重来' % src)
    # 不让 git 认到外面的仓库，否则它会按外面仓库的根算路径、悄悄跳过
    env = dict(os.environ, GIT_CEILING_DIRECTORIES=str(src.parent))
    subprocess.run(['git', '-c', 'core.autocrlf=false', 'apply', '--whitespace=nowarn', str(PATCH)], cwd=src, env=env, check=True)
    if not (src / 'core' / 'os' / 'small_alloc.inc').exists():
        raise SystemExit('补丁没有打上')
    mark.write_text(patch_digest(), encoding='ascii')

def scons_options(mode, work):
    """mode：tuned = 链接时优化 + 按对局记录编；record = 记录用；plain = 官方的编法。"""
    if mode == 'plain':
        return ['lto=none']
    if mode == 'record':
        return ['lto=none', 'ccflags=-fprofile-generate', 'linkflags=-fprofile-generate']
    data = lzma.decompress(PROFILE.read_bytes())
    # 文件名带内容指纹：scons 只看参数有没有变，同名换内容它不会重编
    prof = Path(work) / ('game-%s.profdata' % hashlib.sha256(data).hexdigest()[:8])
    prof.write_bytes(data)
    use = '-fprofile-use=' + prof.as_posix()
    if ' ' in use:
        raise SystemExit('路径里有空格，编译参数会断开：' + use)
    return ['lto=thin', 'ccflags=%s -Wno-profile-instr-unprofiled -Wno-profile-instr-out-of-date' % use, 'linkflags=' + use]

def source():
    if SRC.exists():
        apply_patch(SRC); print('源码已在', SRC); return
    WORK.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(SOURCE_ZIP) as z:
        root = 'godot-' + COMMIT + '/'
        if any(not n.startswith(root) or '..' in n for n in z.namelist()):
            raise SystemExit('源码包不对')
        z.extractall(WORK)
    (WORK / ('godot-' + COMMIT)).rename(SRC)
    apply_patch(SRC); print('源码解好了', SRC)

def build(name, mode, jobs):
    source(); t = time.time()
    tc = toolchains()
    env = dict(os.environ, PYTHONPATH=str(tc / 'scons'), PATH=str(tc / TOOLCHAIN / 'bin') + os.pathsep + os.environ['PATH'])
    env.pop('SCRIPT_AES256_ENCRYPTION_KEY', None)
    cmd = [sys.executable, '-m', 'SCons', 'platform=windows', 'target=template_release', 'arch=x86_64', 'use_mingw=yes', 'use_llvm=yes',
        'd3d12=no', 'accesskit=no', 'production=yes', 'debug_symbols=no', 'disable_path_overrides=no', 'extra_suffix=' + name, '-j%d' % jobs] + scons_options(mode, WORK)
    log = WORK / ('build_%s.log' % name)
    with log.open('w', encoding='utf-8') as f:
        rc = subprocess.run(cmd, cwd=SRC, env=env, stdout=f, stderr=subprocess.STDOUT).returncode
    if rc:
        raise SystemExit('编译失败，看 %s' % log)
    out = WORK / (name + '.exe')
    shutil.copy2(SRC / 'bin' / ('godot.windows.template_release.x86_64.llvm.%s.exe' % name), out)
    print('编好了 %s（%.0f 秒）' % (out, time.time() - t))

# 记录要覆盖两张地图、不同干员和后期最挤的时候：前半无画面快进，后半正常出画面。
MATCHES = [
    ('540', '600', ['--op=skalter', '--squad=texas,exusiai', '--seed=13']),
    ('480', '600', ['--op=mizuki', '--squad=skadi,lumen', '--seed=5']),
    ('540', '620', ['--theme=sami', '--op=gladiia', '--squad=wisadel,suzuran', '--seed=5218']),
    ('420', '560', ['--theme=sami', '--op=logos', '--squad=lappland,eyjafjalla', '--seed=7'])]

def record(exe):
    exe = Path(exe).resolve()
    if not exe.with_suffix('.pck').exists():
        raise SystemExit('引擎旁边没有同名 .pck')
    raw = WORK / 'raw'; shutil.rmtree(raw, ignore_errors=True); raw.mkdir(parents=True)
    os.environ['LLVM_PROFILE_FILE'] = str(raw / '%p.profraw'); bad = []
    def go(frm, to, extra):
        o, e, _to = gr.run_godot([str(exe), '--resolution', '1280x720', '--max-fps', '0', '--fixed-fps', '60', '--', '--balance', '--perf', '--realtime',
            '--rtfrom=' + frm, '--maxt=' + to, '--nodeath', '--bot=expert'] + extra, 560)
        bad.extend(l for l in (o + e).splitlines() if 'SCRIPT ERROR' in l)
        if _to: bad.append('超时 ' + ' '.join(extra))
    ts = [threading.Thread(target=go, args=m) for m in MATCHES]
    [t.start() for t in ts]; [t.join() for t in ts]
    files = sorted(raw.glob('*.profraw'))
    if bad or len(files) != len(MATCHES):
        raise SystemExit('记录不完整：%d 份，%s' % (len(files), bad[:3]))
    out = WORK / 'game.profdata'
    # 不用 --sparse：没走到的函数要留着「0 次」，编译器才知道它们是冷的；精简掉的话引擎从 67 MB 胀到 121 MB
    subprocess.run([str(toolchains() / TOOLCHAIN / 'bin' / 'llvm-profdata.exe'), 'merge', '-o', str(out)] + [str(f) for f in files], check=True)
    PROFILE.write_bytes(lzma.compress(out.read_bytes(), preset=9)); shutil.rmtree(raw)
    print('记录更新了 %s（%.1f MB）' % (PROFILE, PROFILE.stat().st_size / 1e6))

def save_patch():
    # 官方文件从源码包里取，不靠 src 里的 git 记录
    tmp = WORK / 'diff'; shutil.rmtree(tmp, ignore_errors=True)
    root = 'godot-' + COMMIT + '/'; names = []
    with zipfile.ZipFile(SOURCE_ZIP) as z:
        have = {n[len(root):] for n in z.namelist()}
        for d in ('core', 'modules/gdscript', 'servers', 'scene', 'drivers', 'platform'):
            for p in (SRC / d).rglob('*'):
                if p.suffix not in ('.cpp', '.h', '.inc', '.c') or '.gen.' in p.name: continue
                n = p.relative_to(SRC).as_posix(); new = p.read_bytes()
                old = z.read(root + n) if n in have else None
                if old == new: continue
                names.append(n)
                for side, b in (('a', old), ('b', new)):
                    if b is not None:
                        (tmp / side / n).parent.mkdir(parents=True, exist_ok=True); (tmp / side / n).write_bytes(b)
    out = []
    env = dict(os.environ, GIT_CEILING_DIRECTORIES=str(tmp.parent))
    for n in names:
        a = 'a/' + n if (tmp / 'a' / n).exists() else '/dev/null'
        r = subprocess.run(['git', '-c', 'core.autocrlf=false', 'diff', '--no-index', '--no-prefix', '--no-color', a, 'b/' + n], cwd=tmp, env=env, capture_output=True)
        out.append(r.stdout)
    PATCH.write_bytes(b''.join(out)); shutil.rmtree(tmp)
    (SRC / '.ark-patch').write_text(patch_digest(), encoding='ascii')
    print('补丁存好了', PATCH, '改了', names)

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest='cmd', required=True)
    sp.add_parser('source'); sp.add_parser('patch')
    b = sp.add_parser('build'); b.add_argument('name'); b.add_argument('--mode', choices=('tuned', 'record', 'plain'), default='tuned')
    b.add_argument('--jobs', type=int, default=max(2, (os.cpu_count() or 4) - 3))
    r = sp.add_parser('record'); r.add_argument('exe')
    a = ap.parse_args()
    if a.cmd == 'source': source()
    elif a.cmd == 'patch': save_patch()
    elif a.cmd == 'build': build(a.name, a.mode, a.jobs)
    else: record(a.exe)

if __name__ == '__main__':
    main()

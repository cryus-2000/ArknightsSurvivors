"""Bounded, silent real-game capture. One Godot, encode immediately; discard own frames."""
import os, sys, pathlib, shutil, subprocess, json, argparse
os.environ['GODOT_MAX_PROCS']='1'
task_tmp=pathlib.Path(__file__).resolve().parents[1]/'build'/'probe_tmp'
task_tmp.mkdir(parents=True,exist_ok=True)
os.environ['TMP']=os.environ['TEMP']=str(task_tmp)
import godot_runner as gr
FFMPEG=os.environ.get('FFMPEG') or shutil.which('ffmpeg')
if not FFMPEG:
    import imageio_ffmpeg
    FFMPEG=imageio_ffmpeg.get_ffmpeg_exe()
ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=pathlib.Path(gr.common_root())/'Claude outputs/codex_late_clarity'
OUT.mkdir(parents=True,exist_ok=True)
ap=argparse.ArgumentParser()
ap.add_argument('tag'); ap.add_argument('dev',nargs='?',default='all')
ap.add_argument('--start',type=float,default=596); ap.add_argument('--frames',type=int,default=480)
ap.add_argument('--stride',type=int,default=1); ap.add_argument('--dbg',default='')
ap.add_argument('--nohud',action='store_true'); ap.add_argument('--before',action='store_true')
a=ap.parse_args(); tag=a.tag
os.environ['GODOT_MAX_PROCS']='1'
if tag=='import':
    gr.ensure_imported(str(ROOT/'game'))
    sys.exit()
for dev,w,h in [('pc',1920,1080),('touch',1170,540)]:
    if a.dev!='all' and dev != a.dev: continue
    frames=OUT/('_frames_'+tag+'_'+dev)
    frames.mkdir(exist_ok=True)
    args=[gr.find_godot(),'--path',str(ROOT/'game'),'--audio-driver','Dummy','--fixed-fps','30','--resolution',f'{w}x{h}','--',
    '--balance','--nodeath','--seed=13','--bot=expert','--op=texas','--squad=exusiai,lappland','--relics=1',
    '--realtime',f'--rtfrom={a.start-3}',f'--recframes={a.start},{a.frames}',f'--recstride={a.stride}','--recchoice','--recpos','--clutterlog',
    '--shotdir='+frames.as_posix(),f'--maxt={int(a.start+a.frames/30+5)}']+(['--touch'] if dev=='touch' else [])
    if a.dbg: args+=['--clutterdbg='+a.dbg]
    if a.nohud: args+=['--nohud']
    if tag=='before' or a.before: args+=['--bal=render/clarity_bloom=0','--bal=render/clarity_text=0']
    else: args+=['--bal=render/clarity_bloom=1','--bal=render/clarity_text=1']
    o,e,to=gr.run_godot(args,1800)
    (OUT/(tag+'_'+dev+'.log')).write_text(o+'\n'+e,encoding='utf8')
    errs=gr.script_errors(o,e)
    files=sorted(frames.glob('rec_*.png'))
    if errs or to or len(files)<(a.frames//a.stride)*.9: raise RuntimeError((tag,dev,len(files),errs[:3],to))
    # Keep one honest unaltered source frame; videos retain original resolution/rate/color.
    shutil.copy2(files[min(100//a.stride,len(files)-1)],OUT/(tag+'_'+dev+'.png'))
    if a.stride==1:
        subprocess.run([FFMPEG,'-y','-loglevel','error','-framerate','30','-i',str(frames/'rec_%05d.png'),'-c:v','libx264','-crf','24','-preset','fast','-pix_fmt','yuv420p',str(OUT/(tag+'_'+dev+'.mp4'))],check=True)
        for f in files: f.unlink()
    samples=sorted(frames.glob('shot_*.json'))
    (OUT/(tag+'_'+dev+'_stats.json')).write_text(json.dumps([json.loads(f.read_text()) for f in samples],ensure_ascii=False),encoding='utf8')
    for f in samples: f.unlink()
    for f in frames.glob('shot_*.png'): f.unlink()
    if a.stride==1: frames.rmdir()
    print(tag,dev,len(files),'frames; no script errors',flush=True)

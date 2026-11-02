"""Compact local evidence and PixelFX delivery; no runtime assets are overwritten."""
import json, pathlib, subprocess, shutil, copy, re, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import godot_runner as gr
FFMPEG=os.environ.get('FFMPEG') or shutil.which('ffmpeg')
if not FFMPEG:
    import imageio_ffmpeg
    FFMPEG=imageio_ffmpeg.get_ffmpeg_exe()

ROOT=pathlib.Path(__file__).resolve().parents[1]
OUT=pathlib.Path(gr.common_root())/'Claude outputs/codex_late_clarity'
FX=OUT/'pixelfx'
DELIVERY=ROOT/'art/incoming/pixelfx_clarity_1103'
DELIVERY.mkdir(parents=True,exist_ok=True)
specs=json.loads((FX/'manifest.json').read_text(encoding='utf8'))
old=[('fx_lappland_slash@2x.png',4,10,1),('fx_eyja_ignite_boom.png',11,18,2),('fx_exusiai_hit@2x.png',3,24,1)]
for s,(name,n,fps,scale) in zip(specs,old):
    metrics={}
    for suffix in ['','_glow']:
        src=Image.open(FX/(s['id']+suffix+'.png')).convert('RGBA')
        pal=src.quantize(colors=32,method=Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
        dst=DELIVERY/(s['id']+suffix+'.png')
        pal.save(dst,optimize=True)
        pal.resize((pal.width*2,pal.height*2),Image.Resampling.NEAREST).save(DELIVERY/(s['id']+suffix+'@2x.png'),optimize=True)
        a=np.asarray(pal.convert('RGBA')); w,h=s['frameSize']
        metrics[suffix or 'color']={'colors':len(pal.getcolors(100000)), 'bytes':dst.stat().st_size,
            'endEmpty':bool((a[:,-w:,:3]==0).all()) if suffix else bool((a[:,-w:,3]==0).all())}
        if not suffix:
            opaque=a[:,:,3]>127
            white=(a[:,:,:3].min(2)>216)&((a[:,:,:3].max(2).astype(float)-a[:,:,:3].min(2))/np.maximum(1,a[:,:,:3].max(2))<.2)&opaque
            metrics['nearWhitePct']=round(100*white.sum()/max(1,opaque.sum()),2)
            metrics['opaqueWorldPeak']=max(int((a[:,i*w:(i+1)*w,3]>127).sum())*4 for i in range(s['frames']))
            assert metrics['color']['endEmpty']
    assert metrics['_glow']['endEmpty']
    oldpath=ROOT/'game/art/fx'/name
    arr=np.asarray(Image.open(oldpath).convert('RGBA')); fw=arr.shape[1]//n
    metrics['oldOpaqueWorldPeak']=max(int((arr[:,i*fw:(i+1)*fw,3]>127).sum())*scale*scale for i in range(n))
    s['qa']=metrics
    s['old']={'src':oldpath.as_uri(),'w':fw,'h':arr.shape[0],'n':n,'fps':fps,'scale':scale}
    s['new']={'src':(DELIVERY/(s['id']+'.png')).as_uri(),'glow':(DELIVERY/(s['id']+'_glow.png')).as_uri(),
              'w':s['frameSize'][0],'h':s['frameSize'][1],'n':s['frames'],'fps':s['fps'],'scale':2}
    s['glowBlend']='add; same pivot/frame; gain 0.5'
portable=copy.deepcopy(specs)
for s in portable:
    s['reference']='game/art/fx/'+pathlib.Path(s['old']['src']).name.replace('%40','@')
    s.pop('old'); s.pop('new')
    s['playbackSeconds']=s['frames']/s['fps']
    s['worldPixelsPerSourcePixel']=2
    s['density2x']='nearest; same world size; double frame size and pivot'
(DELIVERY/'manifest.json').write_text(json.dumps(portable,ensure_ascii=False,indent=2),encoding='utf8')

metrics={}
for dev in ['pc','touch']:
    b=json.loads((OUT/f'before_{dev}_stats.json').read_text()); a=json.loads((OUT/f'after_{dev}_stats.json').read_text())
    rows=[x for x in a if x['t']>=596]
    before=[x for x in b if x['t']>=596]
    assert len(rows)==len(before) and len(rows)>0
    metrics[dev]={'sampleCount':len(rows),'from':min(x['t'] for x in rows),'to':max(x['t'] for x in rows),
        'sourceTextsMean':round(np.mean([x['texts'] for x in rows]),2),
        'drawnTextsMean':round(np.mean([x['texts_drawn'] for x in rows]),2),
        'textReductionPct':round(100*(1-sum(x['texts_drawn'] for x in rows)/max(1,sum(x['texts'] for x in rows))),1),
        'sourceTextsPeak':max(x['texts'] for x in rows),'drawnTextsPeak':max(x['texts_drawn'] for x in rows),
        'enemyOnPeak':max(x['enemies_on'] for x in before),'enemyBulletsOnPeak':max(x['ebullets_on'] for x in before),
        'friendFxPeak':max(x['fx_friend']+sum(o['pfx'] for o in x['ops']) for x in before),
        'gemsPeak':max(x['gems_on'] for x in before),
        'sameGameplaySamples':all(all(x[k]==y[k] for k in ['t','enemies','enemies_on','ebullets','ebullets_on','gems_on','bosses','lamp']) for x,y in zip(rows,before))}
    for tag in ['before','after']:
        subprocess.run([FFMPEG,'-y','-loglevel','error','-ss',str(100/30),'-i',str(OUT/f'{tag}_{dev}.mp4'),'-frames:v','1',str(OUT/f'{tag}_{dev}.png')],check=True)
(OUT/'metrics.json').write_text(json.dumps(metrics,ensure_ascii=False,indent=2),encoding='utf8')

# Recompute counterfactual layer metrics while capture frames exist. After cleanup,
# retain the measured JSON; these percentages are not additive opaque coverage.
if (OUT/'_frames_layer_full_pc').is_dir():
    from scipy import ndimage
    def difference(a,b):
        mask=np.abs(a.astype('int16')-b.astype('int16')).max(2)>24
        label,_=ndimage.label(mask)
        keep=np.bincount(label.ravel())>=40
        keep[0]=False
        return keep[label]
    layers={}
    for kind in ['friend','enemy','ground','ambient','hud','mire','gem']:
        if not (OUT/('_frames_layer_'+kind+'_pc')).is_dir():
            continue
        rows=[]
        for f in sorted((OUT/'_frames_layer_full_pc').glob('rec_*.png')):
            a=np.array(Image.open(f).convert('RGB'))
            b=np.array(Image.open(OUT/('_frames_layer_'+kind+'_pc')/f.name).convert('RGB'))
            world=~difference(a,np.array(Image.open(OUT/'_frames_layer_hud_pc'/f.name).convert('RGB')))
            mask=difference(a,b)
            rows.append({'frame':f.name,'screenPct':round(float(mask.mean()*100),3),
                         'worldPct':round(float((mask&world).sum()/world.sum()*100),3)})
        layers[kind]={'samples':rows,'meanScreenPct':round(float(np.mean([r['screenPct'] for r in rows])),3),
                      'meanWorldPct':round(float(np.mean([r['worldPct'] for r in rows])),3)}
    survey=OUT/'survey_pc_stats.json'
    if survey.exists():
        rows=sorted([r for r in json.loads(survey.read_text()) if r['t']>=420],key=lambda r:r['t'])
        layers['survey']={'sampleCount':len(rows),'from':rows[0]['t'],'to':rows[-1]['t'],
                         'operatorCounts':sorted(set(len(r['ops']) for r in rows)),
                         'fields':{k:{'median':float(np.median([r[k] for r in rows])),
                                      'peak':max(r[k] for r in rows)}
                                   for k in ['enemies_on','ebullets_on','gems_on','texts','fx_friend','fx_foe']}}
    (OUT/'layer_metrics.json').write_text(json.dumps(layers,ensure_ascii=False,indent=2),encoding='utf8')

html='''<!doctype html><meta charset="utf-8"><title>后期画面清晰度 · 实战对照</title>
<style>*{box-sizing:border-box}body{background:#0c151c;color:#e5eaf0;font:16px/1.6 system-ui;margin:0;padding:28px}main{max-width:1500px;margin:auto}h1{font-size:28px;margin:0}h2{font-size:19px;margin:24px 0 10px}p{color:#abbac7}button{background:#1b3543;border:1px solid #53727e;color:#e6f2fa;padding:10px 16px;cursor:pointer;margin:0 8px 8px 0}button.sel{background:#285365}section{display:none}section.sel{display:block}.pair{display:grid;grid-template-columns:1fr 1fr;gap:14px}video{width:100%;background:#05090c}.tag{color:#77d5d5}.fxrow{display:grid;grid-template-columns:210px 1fr;gap:18px;border-top:1px solid #2b3c47;padding:15px 0}canvas{width:100%;max-width:900px;image-rendering:pixelated;background:#18262e}small{color:#a2b6c2}a{color:#75d5df}table{border-collapse:collapse}td,th{padding:6px 14px;border-bottom:1px solid #30404c;text-align:left}@media(max-width:850px){.pair{grid-template-columns:1fr}.fxrow{grid-template-columns:1fr}}
</style><main><h1>后期画面清晰度</h1><p>seed 13 · 德克萨斯 / 能天使 / 拉普兰德 / 星熊 · 09:56 起，原速 30 fps。左为 87149a00c 基线，右为两项显示原型。未改变伤害与攻击时刻。</p>
<button class="sel" onclick="tab('pc',this)">电脑</button><button onclick="tab('touch',this)">触屏横屏</button><button onclick="tab('fx',this)">PixelFX 候选小样</button>
<section class="sel" id="pc"><h2>文字避让＋辉光收束</h2><button onclick="playPair('pc')">同步播放 / 暂停</button><button onclick="resetPair('pc')">从头对照</button><div class="pair"><div>改前<video id="pc0" src="before_pc.mp4" poster="before_pc.png" muted playsinline preload="none" controls></video></div><div><span class="tag">改后</span><video id="pc1" src="after_pc.mp4" poster="after_pc.png" muted playsinline preload="none" controls></video></div></div></section>
<section id="touch"><h2>触屏横屏 · 1170 × 540</h2><button onclick="playPair('touch')">同步播放 / 暂停</button><button onclick="resetPair('touch')">从头对照</button><div class="pair"><div>改前<video id="touch0" src="before_touch.mp4" poster="before_touch.png" muted playsinline preload="none" controls></video></div><div><span class="tag">改后</span><video id="touch1" src="after_touch.mp4" poster="after_touch.png" muted playsinline preload="none" controls></video></div></div></section>
<section id="fx"><h2>形态小样，不是上方实战视频中的已替换资源</h2><p>左：该基线的原始帧条；右：PixelFX 候选。仅比较帧条，不模拟游戏光照或命中判定。光晕独立加色层；保持 2 px 格。正式接入需与 Claude 正在进行的 docs/229 批次择优合并。</p><button id="fxplay" onclick="fxOn=!fxOn;this.textContent=fxOn?'暂停小样':'播放小样'">播放小样</button><div id="fxrows"></div></section>
<h2>已落实与判断</h2><p>优先处理重复伤害文字的重叠：普通飘字不再压住队长，保留治疗、受伤和状态提示；升级反馈集中在原有等级 HUD。辉光预算只作用于光晕，不再压暗所有亮色本体。队友特效整体透明度、终结技整屏冲击帧均未改动。</p>
<div id="metrics"></div><p>这是隔离分支上的可回退原型，尚未合入主游戏。录像没有脚本或解析错误；退出资源泄漏提示在基线也存在。正式 check.py 与同 seed TRACE 的状态以交付文档为准。</p>
<p><a href="REPORT_URL">诊断、规格与实施顺序</a> · <a href="metrics.json">原始统计</a></p></main>
<script>
const S=FX_DATA,M=METRICS_DATA;let fxOn=false,active='pc';
function tab(id,b){document.querySelectorAll('video').forEach(v=>v.pause());fxOn=false;document.querySelectorAll('section').forEach(s=>s.classList.toggle('sel',s.id===id));document.querySelectorAll('main>button').forEach(x=>x.classList.toggle('sel',x===b));active=id;document.getElementById('fxplay').textContent='播放小样'}
function playPair(id){const a=document.getElementById(id+'0'),b=document.getElementById(id+'1');if(!a.paused){a.pause();b.pause()}else{b.currentTime=a.currentTime;Promise.all([a.play(),b.play()]).catch(()=>{})}}
function resetPair(id){for(const i of [0,1]){const v=document.getElementById(id+i);v.pause();v.currentTime=0}playPair(id)}
const cells=[];for(const s of S){const row=document.createElement('div');row.className='fxrow';row.innerHTML=`<div><b>${s.name}</b><p>${s.frames} 帧 / ${s.fps} fps</p><small>候选原色层最多 32 色<br>末帧清空 / 独立辉光</small></div><canvas width="600" height="230"></canvas>`;document.getElementById('fxrows').append(row);const cv=row.querySelector('canvas');const imgs=[new Image(),new Image(),new Image()];imgs[0].src=s.old.src;imgs[1].src=s.new.src;imgs[2].src=s.new.glow;cells.push({s,cv,imgs});}
let t0=performance.now(),last=0;function draw(now){if(now-last>1000/24){last=now;for(const {s,cv,imgs} of cells){if(imgs.some(i=>!i.complete||!i.naturalWidth))continue;const c=cv.getContext('2d');c.imageSmoothingEnabled=false;c.fillStyle='#18262e';c.fillRect(0,0,600,230);c.fillStyle='#aabfc9';c.font='14px system-ui';c.fillText('原帧条',35,24);c.fillText('PixelFX 候选',330,24);let time=fxOn&&active==='fx'?((now-t0)/1000)%1.4:.08;for(let j=0;j<2;j++){const a=j?s.new:s.old;if(time>=a.n/a.fps)continue;const i=Math.floor(time*a.fps),k=a.scale,x=(j?450:150)-a.w*k/2,y=128-a.h*k/2;c.drawImage(imgs[j],i*a.w,0,a.w,a.h,x,y,a.w*k,a.h*k);if(j){c.globalCompositeOperation='lighter';c.globalAlpha=.5;c.drawImage(imgs[2],i*a.w,0,a.w,a.h,x,y,a.w*k,a.h*k);c.globalAlpha=1;c.globalCompositeOperation='source-over';}}}}requestAnimationFrame(draw)}requestAnimationFrame(draw);
document.addEventListener('visibilitychange',()=>{if(document.hidden){fxOn=false;document.querySelectorAll('video').forEach(v=>v.pause())}});
document.getElementById('metrics').innerHTML='<table><tr><th>抽样</th><th>原文字平均数</th><th>实际显示平均数</th><th>敌弹同屏峰值</th></tr>'+Object.entries(M).map(([k,v])=>`<tr><td>${k}</td><td>${v.sourceTextsMean}</td><td>${v.drawnTextsMean}</td><td>${v.enemyBulletsOnPeak}</td></tr>`).join('')+'</table>';
</script>'''
html=html.replace('FX_DATA',json.dumps(specs,ensure_ascii=False)).replace('METRICS_DATA',json.dumps(metrics)).replace('REPORT_URL',(ROOT/'docs/241_late_clarity_1103.md').as_uri())
(OUT/'review.html').write_text(html,encoding='utf8')

# Direct movie alternative: no browser, no intermediate image sequence, no real-time simulation.
movie=OUT/'pixelfx_compare.mp4'
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',18)
small=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',14)
src=[]
for s,(name,n,fps,scale) in zip(specs,old):
    src.append([Image.open(ROOT/'game/art/fx'/name).convert('RGBA'),
                Image.open(DELIVERY/(s['id']+'.png')).convert('RGBA'),
                Image.open(DELIVERY/(s['id']+'_glow.png')).convert('RGB')])
cmd=[FFMPEG,'-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s','720x720','-r','30','-i','-',
     '-an','-c:v','libx264','-crf','21','-preset','fast','-pix_fmt','yuv420p',str(movie)]
proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
for frame in range(252):
    canvas=Image.new('RGB',(720,720),(24,38,46)); d=ImageDraw.Draw(canvas)
    d.text((25,8),'原帧条（基线）',font=font,fill='#b6c8d2'); d.text((385,8),'PixelFX 候选 · 未接入',font=font,fill='#8bd0d3')
    for k,(s,imgs) in enumerate(zip(specs,src)):
        cy=130+k*220; d.text((25,cy-72),s['name'],font=small,fill='#a4b6c0')
        for j,a in enumerate([s['old'],s['new']]):
            time=(frame/30)%1.4
            if time>=a['n']/a['fps']: continue
            i=int(time*a['fps']); w,h=a['w'],a['h']; z=a['scale']
            tile=imgs[j].crop((i*w,0,(i+1)*w,h)).resize((w*z,h*z),Image.Resampling.NEAREST)
            pos=((180+360*j)-w*z//2,cy-h*z//2+20)
            canvas.paste(tile,pos,tile)
            if j:
                glow=np.asarray(imgs[2].crop((i*w,0,(i+1)*w,h)).resize((w*z,h*z),Image.Resampling.NEAREST)).astype(float)
                bg=np.asarray(canvas.crop((pos[0],pos[1],pos[0]+w*z,pos[1]+h*z))).astype(float)
                canvas.paste(Image.fromarray(np.clip(bg+glow*.5,0,255).astype('uint8')),pos)
        d.line((20,cy+105,700,cy+105),fill='#30434c')
    proc.stdin.write(canvas.tobytes())
proc.stdin.close()
assert proc.wait()==0

# This is offline source validation, not browser visual QA.
script=re.search(r'<script>(.*?)</script>',html,re.S).group(1)
syntax=subprocess.run(['node','--check','--input-type=commonjs'],input=script,text=True,capture_output=True)
assert syntax.returncode==0,syntax.stderr
for rel in re.findall(r'(?:src|poster)="([^"]+)"',html):
    assert (OUT/rel).is_file(),rel
for s in portable:
    assert s['qa']['nearWhitePct']<=12
    for tail in ['', '_glow']:
        p=DELIVERY/(s['id']+tail+'.png'); q=DELIVERY/(s['id']+tail+'@2x.png')
        a=Image.open(p); b=Image.open(q)
        assert a.mode=='P' and len(a.getcolors(100000))<=32
        assert np.array_equal(np.asarray(a.convert('RGBA').resize(b.size,Image.Resampling.NEAREST)),np.asarray(b.convert('RGBA')))
print('OFFLINE_QA_PASS: HTML JavaScript syntax/paths; indexed <=32 colors; exact @2x; empty end; white <=12%; direct movie')
print(json.dumps({'game':metrics,'fx':[{'id':s['id'],**s['qa']} for s in specs]},ensure_ascii=False,indent=2))

"""Irene S2 E2 trial: isolated library, owned targets, exporter checks and static comparison."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import hashlib
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parents[1]
OP='irene'
PREFIX='fx_irene_ul_s2'
BUILD=ROOT/'build/irene_s2_trial'
REF=ROOT/'tools/pixelfx_fx/ref'
FONT=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',17)
SM=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',13)

def initialise():
    BUILD.mkdir(parents=True,exist_ok=True)
    lib=ROOT/'build/pixelfx';source=ROOT.parents[1]/'build/pixelfx'
    for part in ['src','tools']:
        shutil.copytree(source/part,lib/part,dirs_exist_ok=True)
    shutil.copy2(source/'package.json',lib/'package.json')
    targets={}
    for suffix,k in [('',1),('_r25',1.25),('_r50',1.5)]:
        for tail,opts in [('',{'seed':3}),('2',{'seed':19}),('_tm',{'seed':3,'quick':1})]:
            name=PREFIX+suffix+'_e2'+tail
            targets[name]={'fx':'melee/ak-irene-ul-s2-trial','opts':dict(opts,range_k=k,world_per_pixel=4),
                'judge':{'op':OP,'opts':{'radius_world':'len*s2_reach','span':'2*s2_half'},
                         'src':'irene.json /blocks/skills/1/do/0; /base/len,s2_reach,s2_half; h3_cleave uses h3_thrust_len then r_mult'},
                'palette_src':'build/ark_ref/irene/irene_hit.png','ref':'tools/pixelfx_fx/ref/irene_s2_cleave.png',
                'colors':256,'layers':True,'lo':tail=='','move':'skill','check_sy':1.0}
    path=ROOT/'tools/pixelfx_fx/targets_irene_ul_trial.json'
    path.write_text(json.dumps(targets,ensure_ascii=False,indent=2),encoding='utf-8')
    return targets

def export(targets):
    temp=BUILD/'temp';temp.mkdir(exist_ok=True)
    env=dict(os.environ,PYTHONIOENCODING='utf-8',TMP=str(temp),TEMP=str(temp))
    args=[sys.executable,'tools/pixelfx_export.py','--lib','build/pixelfx','--only',','.join(targets)]
    p=subprocess.run(args,cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf-8')
    (BUILD/'export_check.log').write_text(p.stdout,encoding='utf-8')
    print(p.stdout)
    if p.returncode:raise RuntimeError('Exporter failed: see build/irene_s2_trial/export_check.log')
    lines=[line for line in p.stdout.splitlines() if line.startswith('"'+PREFIX)]
    (REF/'irene_e2_trial_v6_rows.txt').write_text('\n'.join(lines)+'\n',encoding='utf-8')

def metadata():
    log=(BUILD/'export_check.log').read_text(encoding='utf-8')
    return {m[1]:(int(m[2]),float(m[3])) for m in re.finditer(r'"('+PREFIX+r'[^\"]+)": \[(\d+), ([\d.]+)\]',log)}

def frames(name):
    tab=json.loads((ROOT/'game/data/px_frames.json').read_text(encoding='utf-8'))[name]
    with Image.open(ROOT/'game/art/fx'/f'{name}.png') as f:sheet=f.convert('RGBA')
    return [(sheet.crop((x,y,x+w,y+h)),(ax,ay)) for x,y,w,h,ax,ay in tab]

def compare():
    meta=metadata();base=PREFIX+'_e2'
    core=frames(base);deco=frames(base+'_deco')
    oldfile=next((ROOT/'game/art/fx').glob('fx_slash_heavy_rose@2x.png'),None)
    hires=2
    if oldfile is None:oldfile=ROOT/'game/art/fx/fx_slash_heavy_rose.png';hires=1
    old=Image.open(oldfile).convert('RGBA');ow=old.width//5
    r=json.loads((ROOT/'game/data/characters/irene.json').read_text(encoding='utf-8-sig'))['base'];radius=r['len']*r['s2_reach']
    times=[0,.067,.20,.40];cw,ch=460,340
    canvas=Image.new('RGBA',(cw*4,205+ch*3),(19,30,43,255));d=ImageDraw.Draw(canvas)
    d.text((18,12),'艾丽妮 S2「裂潮」｜同招旧/新静态重建｜同世界坐标与尺度，非实机截图',font=FONT,fill='white')
    d.text((18,40),'旧：_h3_cleave_fx，rose_heavy默认图，sc=r/28、位置(0.32r,-14)。新：判定原点(0,-10)、每源像素4世界px。',font=SM,fill='#b8c5d0')
    d.text((18,63),'省略角色动作、敌人、旧随机火星和公共命中反馈；红十字=判定原点；细蓝弧=真实r198.9/半角0.8。',font=SM,fill='#b8c5d0')
    for row in range(3):
        for col,t in enumerate(times):
            x=col*cw;y=110+row*ch;origin=(x+100,y+165)
            d.text((x+12,y+8),['旧S2本体','新E2 core+deco','新E2 core only'][row]+f'  t={t:.3f}s',font=FONT,fill='white')
            d.arc((origin[0]-radius,origin[1]-radius,origin[0]+radius,origin[1]+radius),-45.84,45.84,fill='#284960',width=1)
            if row==0 and t<5/16:
                i=min(4,int(t*16));f=old.crop((i*ow,0,(i+1)*ow,old.height));scale=radius/28/hires
                f=f.resize((round(f.width*scale),round(f.height*scale)),Image.Resampling.NEAREST)
                canvas.alpha_composite(f,(round(origin[0]+radius*.32-f.width/2),round(origin[1]-4-f.height/2)))
            if row>0:
                i=min(len(core)-1,int(t*meta[base][1]))
                layers=[deco,core] if row==1 else [core]
                for layer in layers:
                    f,anchor=layer[i]
                    if not f.width or not f.height:continue
                    f=f.resize((f.width*4,f.height*4),Image.Resampling.NEAREST)
                    canvas.alpha_composite(f,(origin[0]-anchor[0]*4,origin[1]-anchor[1]*4))
            d.line((origin[0]-5,origin[1],origin[0]+5,origin[1]),fill='#ea6c6c',width=1)
            d.line((origin[0],origin[1]-5,origin[0],origin[1]+5),fill='#ea6c6c',width=1)
    ramp=json.loads(re.search(r'irene:\s*(\[[^\]]+\])',(ROOT/'tools/pixelfx_fx/house.js').read_text(encoding='utf-8'))[1])
    y=110+ch*3
    d.text((18,y+8),'实际读取 house.OP.irene 七阶；当前粉紫。palette_src为ark_ref/irene/irene_hit.png，金色倾向与现house不同，待协调人统一；未改共享色阶。',font=SM,fill='#c8d3dc')
    for i,col in enumerate(ramp):
        x=18+i*164;d.rectangle((x,y+34,x+150,y+63),fill=col);d.text((x,y+67),col,font=SM,fill='white')
    canvas.convert('RGB').save(REF/'irene_e2_trial_compare.png')

def verify():
    sys.path.insert(0,str(ROOT/'tools'));import pixelfx_check as PC
    meta=metadata();ft=json.loads((ROOT/'game/data/px_frames.json').read_text(encoding='utf-8'))
    totals={'full_bytes':0,'low_bytes':0,'full_vram_bytes':0,'low_vram_bytes':0};entries=[];checks=[]
    for name,(n,fps) in meta.items():
        path=ROOT/'game/art/fx'/f'{name}.png';im=Image.open(path);lo=name.endswith('_lo');assert im.mode=='P'
        assert len(ft[name])==n
        if lo:assert n<=12 and all(max(t[2:4])<=192 for t in ft[name])
        tag='low' if lo else 'full';totals[tag+'_bytes']+=path.stat().st_size;totals[tag+'_vram_bytes']+=im.width*im.height*4
        entries.append({'name':name,'frames':n,'fps':fps,'atlas':list(im.size),'bytes':path.stat().st_size,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
        restored=[]
        for f,(ax,ay) in frames(name):
            full=Image.new('RGBA',(192,192));full.alpha_composite(f,(24-ax,96-ay));restored.append(full)
        results=PC.check_frames(restored,(24,96),1.0)
        checks += [f'{name} {key}: {"FAIL" if bad else "PASS"} {note}' for key,bad,note in results]
        assert not any(bad for _,bad,_ in results),name
    assert totals['full_bytes']<=900*1024 and totals['full_vram_bytes']<=48*1024**2 and totals['low_vram_bytes']<=12*1024**2
    # Teammate core preserves each nonempty leader frame in origin space; no transparent padding is added.
    for s in ['', '_r25','_r50']:
        leader=frames(PREFIX+s+'_e2');mate=frames(PREFIX+s+'_e2_tm')
        def nonempty(fs):return [(im.tobytes(),im.size,anchor) for im,anchor in fs if im.width and im.height and im.getbbox()]
        assert nonempty(leader)==nonempty(mate),'teammate core differs'
    source=json.loads((ROOT/'game/data/characters/irene.json').read_text(encoding='utf-8-sig'))['base'];r=source['len']*source['s2_reach']
    ranges=[{'base':PREFIX+s,'factor':k,'judge_world_radius':r*k,'raster_radius':round(r*k/4),'rendered_world_radius':round(r*k/4)*4,'error_world_px':round(r*k/4)*4-r*k} for s,k in [('',1),('_r25',1.25),('_r50',1.5)]]
    tails={}
    for name in [PREFIX+'_e2_deco',PREFIX+'_e2_tm_deco']:
        fs=frames(name);tails[name]={'last_visible_frame':max(i for i,(im,_) in enumerate(fs) if im.getbbox()),'fps':meta[name][1],'first_frame_peak_alpha':max(fs[0][0].getchannel('A').getdata())}
    report={'operator':OP,'runtime_integrated':False,'approved':False,'world_per_pixel':4,'range_bins':ranges,'deco_tails':tails,'totals':totals,'entries':entries,'check':'shared exporter check_frames; no check_skip','web_team_budget_mib':4}
    (REF/'irene_e2_trial_manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (REF/'irene_e2_trial_checks.txt').write_text('Shared checker on decoded palette PNGs reconstructed via px_frames; no waivers.\n'+'\n'.join(checks)+'\n'+json.dumps(totals,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(totals,indent=2))

def variants():
    meta=metadata();canvas=Image.new('RGBA',(1536,930),(19,30,43,255));d=ImageDraw.Draw(canvas)
    d.text((18,10),'艾丽妮 E2 S2｜三范围峰值同世界尺度；队友仅装饰尾短，不降核心/初始透明度',font=FONT,fill='white')
    for col,s in enumerate(['','_r25','_r50']):
        name=PREFIX+s+'_e2';org=(col*512+100,300)
        d.text((col*512+18,50),['基础 r198.9','+25% r248.625','+50% r298.35'][col]+' → int_scale=4',font=FONT,fill='white')
        for layer in [frames(name+'_deco'),frames(name)]:
            f,(ax,ay)=layer[0];f=f.resize((f.width*4,f.height*4),Image.Resampling.NEAREST);canvas.alpha_composite(f,(org[0]-ax*4,org[1]-ay*4))
        d.line((org[0]-5,org[1],org[0]+5,org[1]),fill='#ea6c6c')
    times=[0,.1,.2,.3,.4,.5,.6]
    for row,tail in enumerate(['','_tm']):
        name=PREFIX+'_e2'+tail+'_deco';fs=frames(name);y=560+row*170
        d.text((18,y),('队长deco' if row==0 else '队友deco')+'（仅装饰）',font=FONT,fill='white')
        for col,t in enumerate(times):
            org=(col*215+50,y+100);d.text((col*215+18,y+27),f't={t:.1f}s',font=SM,fill='white');i=int(t*meta[name][1])
            if i>=len(fs):continue
            f,(ax,ay)=fs[i]
            if f.width and f.height:
                f=f.resize((f.width*2,f.height*2),Image.Resampling.NEAREST);canvas.alpha_composite(f,(org[0]-ax*2,org[1]-ay*2))
    canvas.convert('RGB').save(REF/'irene_e2_trial_variants.png')

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--init-only',action='store_true');ap.add_argument('--review-only',action='store_true');a=ap.parse_args()
    if not a.review_only:
        targets=initialise()
        if a.init_only:raise SystemExit
        export(targets)
    compare();verify();variants()

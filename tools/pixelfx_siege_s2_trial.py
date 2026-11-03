"""Siege S2 E2 trial: isolated library, owned targets, exporter checks and static comparison."""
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
OP='siege'
PREFIX='fx_siege_ul_s2'
BUILD=ROOT/'build/siege_s2_trial'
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
            targets[name]={'fx':'melee/ak-siege-ul-s2-trial','opts':dict(opts,range_k=k,world_per_pixel=4),
                'judge':{'op':OP,'opts':{'radius_world':'s2_r','span':'2*pi'},
                         'src':'siege.json /blocks/skills/1/do/0/r -> /base/s2_r; seg_siege._h4_slam multiplies op_range'},
                'palette_src':'build/prts_ref/_colors/siege.png','ref':'tools/pixelfx_fx/ref/siege_s2_slam.png',
                'colors':256,'layers':True,'lo':tail=='','move':'skill','check_sy':0.55}
    path=ROOT/'tools/pixelfx_fx/targets_siege_ul_trial.json'
    path.write_text(json.dumps(targets,ensure_ascii=False,indent=2),encoding='utf-8')
    return targets

def export(targets):
    temp=BUILD/'temp';temp.mkdir(exist_ok=True)
    env=dict(os.environ,PYTHONIOENCODING='utf-8',TMP=str(temp),TEMP=str(temp))
    args=[sys.executable,'tools/pixelfx_export.py','--lib','build/pixelfx','--only',','.join(targets)]
    p=subprocess.run(args,cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf-8')
    (BUILD/'export_check.log').write_text(p.stdout,encoding='utf-8')
    print(p.stdout)
    if p.returncode:raise RuntimeError('Exporter failed: see build/siege_s2_trial/export_check.log')
    lines=[line for line in p.stdout.splitlines() if line.startswith('"'+PREFIX)]
    (REF/'siege_e2_trial_v6_rows.txt').write_text('\n'.join(lines)+'\n',encoding='utf-8')

def metadata():
    log=(BUILD/'export_check.log').read_text(encoding='utf-8')
    return {m[1]:(int(m[2]),float(m[3])) for m in re.finditer(r'"('+PREFIX+r'[^\"]+)": \[(\d+), ([\d.]+)\]',log)}

def frames(name):
    tab=json.loads((ROOT/'game/data/px_frames.json').read_text(encoding='utf-8'))[name]
    with Image.open(ROOT/'game/art/fx'/f'{name}.png') as f:sheet=f.convert('RGBA')
    return [(sheet.crop((x,y,x+w,y+h)),(ax,ay)) for x,y,w,h,ax,ay in tab]

def old_crack(layer,origin,r,t):
    # Parameter reconstruction of ground_crack.gd; Python RNG is a fixed illustrative seed,
    # not Godot's position-hash PCG, so this is not a claim of pixel-identical capture.
    import math,random
    rng=random.Random(13);d=ImageDraw.Draw(layer);age=t;a=max(0,1-t/.55);grow=min(1,age/.06);alpha=min(1,a*2);hot=max(0,min(1,(a-.5)*2))
    ox,oy=origin;cr=r*rng.uniform(.22,.3)
    ring=[]
    nv=rng.randint(8,11)
    for i in range(nv):
        an=math.tau*i/nv+rng.uniform(-.12,.12);rr=cr*rng.uniform(.8,1.15);ring.append((ox+math.cos(an)*rr*(.35+.65*grow),oy+math.sin(an)*rr*.55*(.35+.65*grow)))
    segs=[]
    for q in range(10):
        an=math.tau*q/10+rng.uniform(-.35,.35);length=r*rng.uniform(.5,1);steps=rng.randint(5,7);w0=rng.uniform(4,6);x=math.cos(an)*cr*.8;y=math.sin(an)*cr*.8;points=[(x,y,w0)]
        for st in range(steps):
            an+=rng.uniform(-.55,.55);step=(length-cr)/steps*rng.uniform(.7,1.3);x+=math.cos(an)*step;y+=math.sin(an)*step;w=max(.5,w0*(1-(st+1)/steps)**.9*rng.uniform(.65,1.25));points.append((x,y,w))
            if st>=1 and st<steps-1 and rng.random()<.4:
                ba=an+rng.uniform(.6,1.1)*rng.choice([-1,1]);bx=x;by=y;bpoints=[(bx,by,w*.6)]
                for k in range(3):
                    ba+=rng.uniform(-.4,.4);bs=(length-cr)/steps*rng.uniform(.5,.9);bx+=math.cos(ba)*bs;by+=math.sin(ba)*bs;bpoints.append((bx,by,max(.5,w*.6*(1-(k+1)/3))))
                segs.append(bpoints)
        segs.append(points)
    for points in segs:
        count=min(len(points),max(2,math.ceil(len(points)*grow)))
        for p0,p1 in zip(points[:count-1],points[1:count]):
            x0,y0,w0=p0;x1,y1,w1=p1;dx=x1-x0;dy=(y1-y0)*.55;L=math.hypot(dx,dy)
            if L<1:continue
            nx=-dy/L;ny=dx/L
            d.polygon([(ox+x0+nx*w0,oy+y0*.55+ny*w0),(ox+x1+nx*w1,oy+y1*.55+ny*w1),(ox+x1-nx*w1,oy+y1*.55-ny*w1),(ox+x0-nx*w0,oy+y0*.55-ny*w0)],fill=(11,9,10,round(230*alpha)))
            if hot>0 and w0>1.4:d.line((ox+x0,oy+y0*.55,ox+x1,oy+y1*.55),fill=(255,255,107,round(191*hot)),width=max(1,round(w0*.6)))
    d.polygon(ring,fill=(15,13,13,round(255*alpha)))
    d.polygon([(ox+(x-ox)*.55,oy+(y-oy)*.55) for x,y in ring],fill=(5,4,5,round(255*alpha)))

def compare():
    import math
    meta=metadata();base=PREFIX+'_e2';core=frames(base);deco=frames(base+'_deco')
    radius=json.loads((ROOT/'game/data/characters/siege.json').read_text(encoding='utf-8-sig'))['base']['s2_r']
    times=[0,.067,.20,.40];cw,ch=460,340
    canvas=Image.new('RGBA',(cw*4,205+ch*3),(19,30,43,255));d=ImageDraw.Draw(canvas)
    d.text((18,12),'推进之王 S2「跃空锤」｜同招旧程序/新静态重建｜同世界尺度，非实机截图',font=FONT,fill='white')
    d.text((18,40),'旧：_h4_slam + character.draw_pfx/ground_crack + h4_pillar；r110、地裂r88/n10/life0.55、y×0.55，光柱H150/w30。',font=SM,fill='#b8c5d0')
    d.text((18,63),'旧裂纹用同参数Python固定seed13重建，非Godot随机序列；省略角色、火星、扬尘、optical和总降噪。默认hit_rings=0不画旧环。',font=SM,fill='#b8c5d0')
    for row in range(3):
        for col,t in enumerate(times):
            x=col*cw;y=110+row*ch;origin=(x+230,y+210)
            d.text((x+12,y+8),['旧S2程序重建','新E2 core+deco','新E2 core only'][row]+f'  t={t:.3f}s',font=FONT,fill='white')
            d.ellipse((origin[0]-radius,origin[1]-radius*.55,origin[0]+radius,origin[1]+radius*.55),outline='#284960',width=1)
            if row==0:
                layer=Image.new('RGBA',canvas.size)
                if t<.55:old_crack(layer,(origin[0],origin[1]+2),radius*.8,t)
                ld=ImageDraw.Draw(layer)
                if t<.38:
                    a=1-t/.38;k=1-a;H=150*min(1,k*4);w=30*(1-k*.8);ox,oy=origin;oy+=2
                    ld.polygon([(ox-w,oy),(ox-w*.25,oy-H),(ox+w*.25,oy-H),(ox+w,oy)],fill=(255,255,153,round(255*.35*a)))
                    ld.polygon([(ox-w*.35,oy),(ox-2,oy-H*.9),(ox+2,oy-H*.9),(ox+w*.35,oy)],fill=(255,255,255,round(255*.6*a)))
                if t<.16:
                    a=1-t/.16;k=math.sin(a*math.pi);rr=34*(.4+.6*k);ox,oy=origin;oy-=6
                    ld.ellipse((ox-rr,oy-rr,ox+rr,oy+rr),fill=(255,255,230,round(255*.8*a)))
                canvas.alpha_composite(layer)
            else:
                i=min(len(core)-1,int(t*meta[base][1]))
                for layer in ([deco,core] if row==1 else [core]):
                    f,(ax,ay)=layer[i]
                    if f.width and f.height:
                        f=f.resize((f.width*4,f.height*4),Image.Resampling.NEAREST);canvas.alpha_composite(f,(origin[0]-ax*4,origin[1]-ay*4))
            d.line((origin[0]-5,origin[1],origin[0]+5,origin[1]),fill='#ea6c6c');d.line((origin[0],origin[1]-5,origin[0],origin[1]+5),fill='#ea6c6c')
    ramp=json.loads(re.search(r'siege:\s*(\[[^\]]+\])',(ROOT/'tools/pixelfx_fx/house.js').read_text(encoding='utf-8'))[1]);y=110+ch*3
    d.text((18,y+8),'实际house.OP.siege七阶；与_colors/siege标示头发#B48B59同属金棕方向，但现house更亮更饱和，尚非逐色匹配。',font=SM,fill='#c8d3dc')
    for i,col in enumerate(ramp):
        x=18+i*164;d.rectangle((x,y+34,x+150,y+63),fill=col);d.text((x,y+67),col,font=SM,fill='white')
    canvas.convert('RGB').save(REF/'siege_e2_trial_compare.png')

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
            full=Image.new('RGBA',(176,112));full.alpha_composite(f,(88-ax,68-ay));restored.append(full)
            box=full.getbbox()
            if box:assert box[0]>0 and box[1]>0 and box[2]<176 and box[3]<112,(name,'source canvas edge clipping',box)
        results=PC.check_frames(restored,(88,68),.55)
        checks += [f'{name} {key}: {"FAIL" if bad else "PASS"} {note}' for key,bad,note in results]
        assert not any(bad for _,bad,_ in results),name
    assert totals['full_bytes']<=900*1024 and totals['full_vram_bytes']<=48*1024**2 and totals['low_vram_bytes']<=12*1024**2
    # Teammate core preserves each nonempty leader frame in origin space; no transparent padding is added.
    for s in ['', '_r25','_r50']:
        leader=frames(PREFIX+s+'_e2');mate=frames(PREFIX+s+'_e2_tm')
        def nonempty(fs):return [(im.tobytes(),im.size,anchor) for im,anchor in fs if im.width and im.height and im.getbbox()]
        assert nonempty(leader)==nonempty(mate),'teammate core differs'
    source=json.loads((ROOT/'game/data/characters/siege.json').read_text(encoding='utf-8-sig'))['base'];r=source['s2_r']
    ranges=[{'base':PREFIX+s,'factor':k,'judge_world_radius':r*k,'raster_radius':round(r*k/4),'rendered_world_radius':round(r*k/4)*4,'error_world_px':round(r*k/4)*4-r*k} for s,k in [('',1),('_r25',1.25),('_r50',1.5)]]
    tails={}
    for name in [PREFIX+'_e2_deco',PREFIX+'_e2_tm_deco']:
        fs=frames(name);tails[name]={'last_visible_frame':max(i for i,(im,_) in enumerate(fs) if im.getbbox()),'fps':meta[name][1],'first_frame_peak_alpha':max(fs[0][0].getchannel('A').getdata())}
    report={'operator':OP,'runtime_integrated':False,'approved':False,'world_per_pixel':4,'range_bins':ranges,'deco_tails':tails,'totals':totals,'entries':entries,'check':'shared exporter check_frames; no check_skip','web_team_budget_mib':4}
    (REF/'siege_e2_trial_manifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (REF/'siege_e2_trial_checks.txt').write_text('Shared checker on decoded palette PNGs reconstructed via px_frames; no waivers.\n'+'\n'.join(checks)+'\n'+json.dumps(totals,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(totals,indent=2))

def variants():
    meta=metadata();canvas=Image.new('RGBA',(1536,930),(19,30,43,255));d=ImageDraw.Draw(canvas)
    d.text((18,10),'推进之王 E2 S2｜三范围峰值同世界尺度；队友仅装饰尾短，不降核心/初始透明度',font=FONT,fill='white')
    for col,s in enumerate(['','_r25','_r50']):
        name=PREFIX+s+'_e2';org=(col*512+256,300)
        d.text((col*512+18,50),['基础 r110','+25% r137.5','+50% r165'][col]+' → int_scale=4',font=FONT,fill='white')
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
    canvas.convert('RGB').save(REF/'siege_e2_trial_variants.png')

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--init-only',action='store_true');ap.add_argument('--review-only',action='store_true');a=ap.parse_args()
    if not a.review_only:
        targets=initialise()
        if a.init_only:raise SystemExit
        export(targets)
    compare();verify();variants()

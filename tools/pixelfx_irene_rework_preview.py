"""Base-only visual studies; no game export or runtime edits."""
from pathlib import Path
import importlib.util,json,math,sys
from PIL import Image,ImageDraw,ImageFont
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
FONT=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',17)
SM=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',13)
def unpremultiply(im):
 a=np.array(im,dtype=np.float32);al=a[:,:,3:4]
 a[:,:,:3]=np.where(al>0,np.minimum(255,a[:,:,:3]*255/np.maximum(al,1)+.5),0)
 return Image.fromarray(a.astype('uint8'),'RGBA')
def run(op):
 tree=ROOT
 ident=f'ak-{op}-ul-s2-rework';src=tree/'build/pixelfx/records/melee'/ident
 meta=json.loads((src/(ident+'.json')).read_text())
 sheet=unpremultiply(Image.open(src/(ident+'.png')).convert('RGBA'))
 frames=[]
 for f in meta['frames']:
  r=f['frame'];frames.append(sheet.crop((r['x'],r['y'],r['x']+r['w'],r['y']+r['h'])))
 origin=meta['meta']['pixelfx']['pivot'];fps=30
 out=tree/'tools/pixelfx_fx/ref'/f'{op}_rework';out.mkdir(exist_ok=True)
 sheet.save(out/'new_sheet.png');(out/'new_sheet.json').write_text(json.dumps(meta),encoding='utf-8')
 width,height=460,340;anchor=(100,165) if op=='irene' else (230,210)
 def ground():
  im=Image.new('RGBA',(width,height),(19,30,43,255));d=ImageDraw.Draw(im);x,y=anchor
  d.line((x-4,y,x+4,y),fill='#ea6c6c');d.line((x,y-4,x,y+4),fill='#ea6c6c')
  return im
 if op=='irene':
  oldpath=tree/'game/art/fx/fx_slash_heavy_rose@2x.png';hires=2
  if not oldpath.exists():oldpath=tree/'game/art/fx/fx_slash_heavy_rose.png';hires=1
  old=Image.open(oldpath).convert('RGBA');ow=old.width//5
  def old_frame(t):
   im=ground()
   if t<5/16:
    j=min(4,int(t*16));f=old.crop((j*ow,0,(j+1)*ow,old.height));sc=198.9/28/hires
    f=f.resize((round(f.width*sc),round(f.height*sc)),Image.Resampling.NEAREST)
    im.alpha_composite(f,(round(anchor[0]+198.9*.32-f.width/2),round(anchor[1]-4-f.height/2)))
   return im
 else:
  spec=importlib.util.spec_from_file_location('siege_old',tree/'tools/pixelfx_siege_s2_trial.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
  def old_frame(t):
   im=ground();layer=Image.new('RGBA',im.size);d=ImageDraw.Draw(layer);x,y=anchor;y+=2
   if t<.55:m.old_crack(layer,(x,y),88,t)
   if t<.38:
    a=1-t/.38;k=1-a;h=150*min(1,k*4);w=30*(1-k*.8)
    d.polygon([(x-w,y),(x-w*.25,y-h),(x+w*.25,y-h),(x+w,y)],fill=(255,255,153,round(255*.35*a)))
    d.polygon([(x-w*.35,y),(x-2,y-h*.9),(x+2,y-h*.9),(x+w*.35,y)],fill=(255,255,255,round(255*.6*a)))
   if t<.16:
    a=1-t/.16;r=34*(.4+.6*math.sin(a*math.pi));d.ellipse((x-r,y-8-r,x+r,y-8+r),fill=(255,255,230,round(255*.8*a)))
   im.alpha_composite(layer);return im
 def new_frame(t):
  im=ground();j=int(t*fps+1e-6)
  if j<len(frames):
   f=frames[j].resize((frames[j].width*2,frames[j].height*2),Image.Resampling.NEAREST)
   im.alpha_composite(f,(anchor[0]-origin[0]*2,anchor[1]-origin[1]*2))
  return im
 # Uniform frame previews expose the temporal shape rather than selected best poses.
 n=19;atlas=Image.new('RGB',(width*n,height*2))
 for i in range(n):
  atlas.paste(old_frame(i/fps),(width*i,0));atlas.paste(new_frame(i/fps),(width*i,height))
 atlas.save(out/'playback.png')
 name='艾丽妮 S2 前方裂潮' if op=='irene' else '推进之王 S2 落地裂纹'
 board=Image.new('RGB',(width*4,height*2+110),(19,30,43));d=ImageDraw.Draw(board)
 d.text((12,10),name+'｜基础返工：上旧版，下新稿；同世界尺寸与时间',font=FONT,fill='white')
 d.text((12,39),'仅技能本体预览，非实机；不含角色、命中反馈。推进之王旧图为同参数程序重建。',font=SM,fill='#b8c5d0')
 for row,fn in enumerate([old_frame,new_frame]):
  for i,t in enumerate([0,2/30,6/30,12/30]):
   board.paste(fn(t).convert('RGB'),(width*i,85+height*row));ImageDraw.Draw(board).text((width*i+12,65+height*row),('旧 ' if row==0 else '新 ')+f'{t:.3f}s',font=SM,fill='white')
 board.save(out/'compare.png')
 html='''<!doctype html><meta charset="utf-8"><title>NAME</title><style>body{background:#131e2b;color:#eee;font:17px system-ui;max-width:1000px;margin:30px auto}canvas{width:100%;image-rendering:pixelated}button,input{margin:10px}a{color:#9bd8ff}</style><h1>NAME</h1><p>左旧版，右新稿。同世界尺寸、同一时刻；红十字为落点。只看特效本体，非实机。</p><button id="play">暂停</button><input id="time" type="range" min="0" max="18" value="0"><span id="label"></span><canvas id="c" width="920" height="340"></canvas><p><a href="compare.png">静态对照</a> · 循环播放之间有停顿；每次施放本身不循环。</p><script>const im=new Image();im.src='playback.png';const c=document.getElementById('c'),ctx=c.getContext('2d'),slider=document.getElementById('time'),label=document.getElementById('label');let active=true,start=performance.now(),frame=0;function draw(){ctx.imageSmoothingEnabled=false;ctx.clearRect(0,0,920,340);ctx.drawImage(im,frame*460,0,460,340,0,0,460,340);ctx.drawImage(im,frame*460,340,460,340,460,0,460,340);label.textContent=(frame/30).toFixed(3)+' 秒';slider.value=frame;}im.onload=draw;document.getElementById('play').onclick=()=>{active=!active;start=performance.now()-frame/30*1000;document.getElementById('play').textContent=active?'暂停':'播放';};slider.oninput=()=>{active=false;frame=+slider.value;document.getElementById('play').textContent='播放';draw();};function tick(now){if(active&&im.complete){frame=Math.min(18,Math.floor(((now-start)/1000%1.2)*30));draw();}requestAnimationFrame(tick);}requestAnimationFrame(tick);</script>'''.replace('NAME',name)
 (out/'preview.html').write_text(html,encoding='utf-8');print(out/'compare.png')
if __name__=='__main__':
 run('irene')

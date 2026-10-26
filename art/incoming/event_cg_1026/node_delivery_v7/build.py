"""Native geometric UI artwork. Reference images are read only for comparison QA."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageChops, ImageFont
import math,json,hashlib
R=Path(__file__).resolve().parent
S=4
NAMES={'incident':'不期而遇','wish':'得偿所愿','shop':'诡意行商','rest':'安全的角落','elite':'紧急作战','fog':'迷雾重重'}
def make(key):
 m=Image.new('L',(128*S,128*S)); d=ImageDraw.Draw(m)
 def poly(p,fill=255):d.polygon([(round(x*S),round(y*S)) for x,y in p],fill=fill)
 def line(p,w=2,fill=255):d.line([(round(x*S),round(y*S)) for x,y in p],fill=fill,width=round(w*S),joint='curve')
 def rect(b,fill=255):d.rectangle(tuple(round(v*S) for v in b),fill=fill)
 if key=='incident':
  # Eight detached radial blocks and paired diagonal cuts around an open centre.
  for i in range(8):
   a=i*math.pi/4
   def rot(x,y):return (64+x*math.cos(a)-y*math.sin(a),64+x*math.sin(a)+y*math.cos(a))
   poly([rot(x,y) for x,y in [(-6,-45),(6,-45),(6,-20),(-6,-20)]])
   if i%2:
    poly([rot(x,y) for x,y in [(-10,-43),(-8,-43),(-8,-24),(-10,-24)]])
 if key=='shop':
  line([(64,17),(99,37),(99,90),(64,110),(29,90),(29,37),(64,17)],3)
  poly([(43,49),(52,44),(78,57),(69,62)])
  poly([(57,41),(65,37),(88,49),(80,54)])
  poly([(42,55),(61,66),(61,91),(42,81)])
  poly([(66,66),(88,54),(88,80),(66,92)])
  poly([(71,61),(77,58),(77,72),(71,75)],0)
 if key=='wish':
  # Suspended faceted die, radiating rods, and the distinctive open arch pedestal.
  line([(64,24),(78,33),(76,51),(64,59),(51,50),(49,33),(64,24)],2)
  for p in [[(64,24),(59,38),(49,33)],[(59,38),(76,51),(78,33),(59,38),(64,59)],[(51,50),(59,38),(76,51)],[(64,24),(78,33)],[(64,59),(76,51)]]:line(p,1.4)
  for p in [[(18,27),(45,36)],[(84,36),(111,27)],[(17,61),(45,51)],[(84,51),(111,61)],[(53,15),(57,21)],[(70,21),(74,15)],[(64,12),(64,20)]]:line(p,3)
  poly([(48,65),(80,65),(89,80),(82,89),(86,103),(75,103),(70,88),(57,88),(53,103),(42,103),(46,89),(38,81)])
  d.ellipse((54*S,78*S,74*S,108*S),fill=0)
  line([(47,65),(81,65)],2)
 if key=='rest':
  # Narrow safe-house portal, flared foundation and double vertical supports.
  poly([(43,17),(85,17),(80,40),(82,69),(91,100),(97,108),(31,108),(37,100),(46,69),(48,40)])
  poly([(49,22),(79,22),(74,42),(76,68),(84,99),(44,99),(52,68),(54,42)],0)
  poly([(54,23),(74,23),(70,41),(72,59),(56,59),(58,41)])
  line([(39,18),(43,40),(41,71),(33,101)],1.5)
  line([(89,18),(85,40),(87,71),(95,101)],1.5)
  line([(32,110),(96,110)],2)
  font=ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf',12*S)
  for text,y in [('SAFE',66),('HOUSE',78)]:
   box=d.textbbox((0,0),text,font=font);d.text(((128*S-(box[2]-box[0]))/2,y*S),text,font=font,fill=255,stroke_width=0)
 if key=='elite':
  for off,w in [(0,3),(8,1.5)]:
   line([(44-off,20),(15-off,64),(44-off,108)],w)
   line([(84+off,20),(113+off,64),(84+off,108)],w)
  for p in [[(48,24),(60,38),(54,44),(41,31)],[(80,24),(68,38),(74,44),(87,31)],[(26,60),(39,44),(45,51),(35,65),(46,76),(39,83),(26,70)],[(102,60),(89,44),(83,51),(93,65),(82,76),(89,83),(102,70)],[(48,85),(58,79),(61,92),(51,99)],[(80,85),(70,79),(67,92),(77,99)],[(57,101),(64,93),(71,101),(64,108)]]:poly(p)
  poly([(64,48),(76,74),(52,74)])
  rect((62,56,65,65),0);rect((62,68,65,71),0)
 if key=='fog':
  line([(53,22),(64,13),(104,54)],2)
  line([(104,73),(64,113),(24,73)],2)
  line([(24,54),(40,38)],2)
  line([(51,46),(55,38),(72,38),(80,46),(80,55),(64,69),(64,79)],6)
  rect((61,87,67,93))
  line([(17,61),(45,61)],3);line([(81,82),(110,82)],3)
 return m

records=[]; cards=[]
contact=Image.new('RGB',(960,520),'#101c29'); cd=ImageDraw.Draw(contact)
font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',19)
for idx,(key,name) in enumerate(NAMES.items()):
 mask=make(key)
 # Glow uses the same geometry; no background pixels are introduced.
 glow_alpha=ImageChops.lighter(mask.filter(ImageFilter.GaussianBlur(2*S)).point(lambda x:int(x*.35)),mask.filter(ImageFilter.GaussianBlur(5*S)).point(lambda x:int(x*.18)))
 for size in [32,48,96,128]:
  core=mask.resize((size,size),Image.Resampling.LANCZOS)
  halo=glow_alpha.resize((size,size),Image.Resampling.LANCZOS)
  # Explicit transparent perimeter prevents clipped rectangular edges.
  hd=ImageDraw.Draw(halo);hd.rectangle((0,0,size-1,size-1),outline=0,width=1)
  body=Image.new('RGBA',(size,size),(245,249,250,0));body.putalpha(core)
  glow=Image.new('RGBA',(size,size),(188,211,231,0));glow.putalpha(halo)
  combined=Image.alpha_composite(glow,body)
  for layer,img in [('body',body),('glow',glow),('combined',combined)]:
   filename=f'node_{key}_{size}_{layer}.png';p=R/filename;img.save(p)
   with Image.open(p) as check:
    assert check.mode=='RGBA' and check.size==(size,size)
    assert all(check.getpixel(pos)[3]==0 for pos in [(0,0),(size-1,0),(0,size-1),(size-1,size-1)])
   records.append(dict(file=filename,size=[size,size],origin=[size/2,size/2],sha256=hashlib.sha256(p.read_bytes()).hexdigest()))
  if size==128:
   x=idx%3*320;y=idx//3*260;contact.paste(combined,(x+96,y+75),combined);cd.text((x+80,y+12),name,font=font,fill='#dce6ef')
   if key!='fog':
    ref=Image.open(R.parents[3]/'build/node_refs'/f'{key}.webp').convert('RGBA');contact.paste(ref,(x+100,y+210),ref)
 refuri=(R.parents[3]/'build/node_refs'/f'{key}.webp').as_uri()
 refhtml=f'<img src="{refuri}" class="ref">' if key!='fog' else '本作未知符号，无独立原图'
 samples=''.join(f'<figure><img src="node_{key}_{s}_combined.png" width="{s}" height="{s}"><figcaption>{s}px</figcaption></figure>' for s in [32,48,96,128])
 cards.append(f'<article><h2>{name}</h2><div class="reference">{refhtml}<span>原作参考</span></div><div class="samples">{samples}</div><div class="checks"><div><img src="node_{key}_96_combined.png">浅底检查</div><div class="checker"><img src="node_{key}_96_combined.png">透明检查</div></div></article>')
contact.save(R/'contact.png')
(R/'manifest.json').write_text(json.dumps(dict(status='technical_checked_visual_pending',source='https://arknights.fandom.com/wiki/Integrated_Strategies#Nodes',files=records),ensure_ascii=False,indent=2),encoding='utf-8')
(R/'review.html').write_text('''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>节点图标 V7 · 原作轮廓与柔光</title><style>body{background:#101c29;color:#dce6ef;font:15px system-ui;max-width:1100px;margin:30px auto;padding:0 20px}h1,h2{font-weight:500}h1{font-size:26px}h2{font-size:21px}main{display:grid;grid-template-columns:1fr 1fr;gap:30px}article{border-top:1px solid #34485b;padding:10px 0}.reference{display:flex;gap:20px;align-items:center;min-height:65px;color:#93a8b9}.samples{display:flex;align-items:center;justify-content:space-between;min-height:170px}figure{margin:0;text-align:center}figcaption{color:#93a8b9;font-size:12px}img{vertical-align:middle}.checks{display:flex;gap:12px}.checks>div{flex:1;background:#c9d3dc;color:#2b3c4a;font-size:12px}.checker{background:repeating-conic-gradient(#1a2530 0% 25%,#3a4651 0% 50%) 50%/16px 16px!important;color:white!important}p{color:#9eafbd;line-height:1.8}@media(max-width:800px){main{grid-template-columns:1fr}}</style><h1>原作约束节点图标 · V7</h1><p>32 / 48 / 96 / 128 px 原生输出，主体与柔光分层，透明背景。前五枚按原作几何轮廓重建，迷雾为本作补充符号。此页为待视觉确认候选，未接入游戏。</p><main>'''+''.join(cards)+'</main></html>',encoding='utf-8')
print(f'PASS {len(records)} PNGs: RGBA, sizes, transparent corners. Original references unchanged.')

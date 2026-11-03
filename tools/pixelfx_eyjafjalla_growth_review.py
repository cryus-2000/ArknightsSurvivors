"""Static design review only. Reads current Eyja data; never exports animation/game assets."""
from pathlib import Path
import json, math
from PIL import Image, ImageDraw, ImageFont
ROOT=Path(__file__).resolve().parents[1]
def main():
 data=json.loads((ROOT/'game/data/characters/eyjafjalla.json').read_text(encoding='utf8'));b=data['base']
 out=ROOT/'tools/pixelfx_fx/ref';out.mkdir(exist_ok=True)
 im=Image.new('RGB',(1440,1000),'#151923');d=ImageDraw.Draw(im)
 fontpath='C:/Windows/Fonts/msyh.ttc'
 font=ImageFont.truetype(fontpath,18);small=ImageFont.truetype(fontpath,15);big=ImageFont.truetype(fontpath,23)
 def text(x,y,s,fill='#dce2eb',f=font):d.text((x,y),s,font=f,fill=fill)
 def disc(x,y,r,col,edge=None):d.ellipse((x-r,y-r,x+r,y+r),fill=col,outline=edge)
 def rock(x,y,rad=9):
  pts=[(x+math.cos(i*math.tau/7)*rad*(.8 if i%2 else 1),y+math.sin(i*math.tau/7)*rad) for i in range(7)]
  d.polygon(pts,fill='#8c341b',outline='#ffb868');d.line((x-3,y+4,x,y-5,x+4,y-2),fill='#ffe6b3',width=2)
 def cracks(x,y):
  for pts in [[(-21,4),(-9,0),(-2,4),(8,-3),(19,-2)], [(-15,12),(-3,6),(4,10),(14,7)], [(-4,-4),(0,-9),(10,-13)]]:
   d.line([(x+a,y+b) for a,b in pts],fill='#c96436',width=2)
 text(20,12,'艾雅法拉｜成长关键帧提案｜本作设计，待确认', '#ffd59d',big)
 text(20,43,'原作技能特效缺失不阻塞：以下为本作设计。轨迹线/范围圆仅供审阅，不是落点预示圈。',f=small)
 rows=[105,285,485,720]
 for tier in range(3):
  x=tier*480;d.rectangle((x+8,78,x+470,975),outline='#465165');text(x+22,84,f'E{tier}  '+['基础：单发短焰','熔蚀：敌人脚下裂纹','低抛三连＋中心熔池'][tier], '#ffca8b')
  cx=x+240
  # Launch / in-flight design keypose. Dashed trajectories are review annotations, never telegraphs.
  text(x+22,125,'A. 飞行姿态（灰线仅为轨迹注释）',f=small)
  d.rectangle((x+44,165,x+58,202),fill='#616b7d');d.line((x+58,177,x+75,168),fill='#d5c8b0',width=3)
  if tier<2:
   d.line((x+90,176,x+360,176),fill='#4f5b70',width=1);rock(cx,176,8 if tier==0 else 10)
   if tier==1:
    text(x+22,229,'Second shell only when twin_cast node is owned.',f=small)
   else:text(x+22,229,'No E1 melt mark. No E2 triple volley / pool.',f=small)
  else:
   targets=[(cx+24,208),(cx-12,224),(cx-12,192)]
   for i,(tx,ty) in enumerate(targets):
    px=x+160+i*48;py=159-i*5;rock(px,py,9);d.ellipse((px-6,209,px+6,213),fill='#383e49')
    d.line((px,py+13,px,205),fill='#354153')
   text(x+22,229,'三发低弧＋随弹小影子；不画落点预示圈。',f=small)
  # Impact. One perimeter indicates true data radius, no concentric glow pattern.
  text(x+22,286,'B. 命中姿态（细圈仅标判定半径）',f=small)
  rr=b['aoe']*(b['talent_aoe'] if tier>=1 else 1)*.55
  d.ellipse((cx-rr,356-rr,cx+rr,356+rr),outline='#ee9861',width=2);rock(cx,350,12)
  if tier>=1:
   d.rectangle((cx-6,337,cx+6,359),fill='#68717c');cracks(cx,367)
   text(x+22,416,'熔蚀裂纹持续4秒，法术易伤+8%；不是爆点光晕。',f=small)
  else:text(x+22,416,'Small local afterglow; short sparse tail.',f=small)
  # After hit.
  text(x+22,486,'C. 命中后：机制的视觉标识',f=small)
  if tier==0:
   rock(cx,548,5);text(x+22,600,'Deco ~0.25s; glow <=0.25; full core retained.',f=small)
  elif tier==1:
   d.rectangle((cx-6,525,cx+6,552),fill='#68717c');cracks(cx,565)
   text(x+22,600,'熔蚀是状态信息：关装饰后仍清楚可见。',f=small)
  else:
   pts=[(cx+23,546),(cx-12,560),(cx-12,531)]
   for px,py in pts:rock(px,py,7)
   # Only show pool after all three have landed, no pre-impact ring.
   rr=b['pool_r']*.55;d.ellipse((cx-rr,621-rr,cx+rr,621+rr),outline='#d97844',width=2);cracks(cx,621)
   text(x+22,670,'三发落完后出现中心池：r50×S，1.2秒。',f=small)
  text(x+22,729,'D. 本档反馈', '#ffca8b')
  policies=[['hitstop normal .03 / skill .05 (leader only)','deco tail .25s; teammate .125s','S2 / S3 locked by progression'],['hitstop normal .03 / skill .05 (leader only)','deco tail .4s; teammate .2s','S2 available; status mark follows target'],['hitstop normal .05 / skill .075 (leader only)','deco tail .5-.7s; teammate half','S3 unlocked; ultimate always uses E2 assets']][tier]
  for i,line in enumerate(policies):text(x+22,771+i*29,line,f=small)
  text(x+22,879,'Range growth: scale BOTH layers by live r / baked r.',f=small)
  text(x+22,908,'Hitstop + full core remain when deco coefficient = 0.',f=small)
 im.save(out/'eyjafjalla_growth_keyposes.png')
 meta={'status':'UNAPPROVED_STATIC_DESIGN_ONLY','provenance':'CUSTOM GAME DESIGN; not PRTS FX tracing','source':'game/data/characters/eyjafjalla.json','base_geometry':{k:b[k] for k in ['aoe','talent_aoe','s1_aoe','s2_aoe','lob_spacing','lob_flight','lob_apex','pool_r','pool_dur','pool_every','melt_v','melt_dur']},'tiers':{'e0':{'deco_s':.25,'hitstop':[.03,.05]},'e1':{'deco_s':.4,'hitstop':[.03,.05],'visible_mechanism':'melt cracks'},'e2':{'deco_s':[.5,.7],'hitstop':[.05,.075],'visible_mechanism':'low-arc triple volley then center pool'}},'budgets_bytes':{'full':900*1024,'low':300*1024},'runtime_edited':False}
 (out/'eyjafjalla_growth_review.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf8')
if __name__=='__main__':main()

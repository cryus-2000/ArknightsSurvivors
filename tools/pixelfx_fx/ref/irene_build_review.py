"""Rebuild static review only. No game assets, animation, targets or runtime writes."""
from pathlib import Path
import hashlib
import json
import math
import re
import random
import io
import subprocess
from PIL import Image, ImageDraw, ImageFont, ImageOps

OP = Path(__file__).stem.split('_')[0]
ROOT = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent
CN = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 17)
SM = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 13)
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p): return (ROOT / p).read_text(encoding='utf-8-sig')
DATA = json.loads(read(f'game/data/characters/{OP}.json'))
BASE = DATA['base']
ART = read('game/scripts/art.gd')
ROWS = []

def save(stem, title, im, origin, src, meaning):
    name = f'{OP}_{stem}'
    path = OUT / (name + '.png')
    im=im.convert('1',dither=Image.Dither.NONE)
    source_canvas=list(im.size);source_origin=list(origin)
    box=ImageOps.invert(im.convert('L')).getbbox()
    assert box,stem
    im=im.crop(box);origin=[origin[0]-box[0],origin[1]-box[1]]
    im.save(path)
    meta = {'origin': origin, 'source_origin':source_origin,'source_canvas':source_canvas,
            'crop_offset':list(box[:2]),'crop_box':list(box),
            'approved': False, 'approval': None,
            'black_is_inside': True, 'role': 'static_shape_review_only',
            'source': src, 'meaning': meaning, 'sha256': digest(path)}
    (OUT / (name + '.json')).write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding='utf-8')
    ROWS.append({'name': name, 'title': title, **meta, 'size': list(im.size)})

def raw(stem, title, tex, meaning, anchor='center'):
    # Authored polygons/paths after viewing references; never threshold original art.
    mask=Image.new('1',(320,224),1);d=ImageDraw.Draw(mask);ox,oy=40,120
    def poly(points):d.polygon([(ox+x,oy+y) for x,y in points],fill=0)
    def line(points,width=5):d.line([(ox+x,oy+y) for x,y in points],fill=0,width=width)
    if stem=='attack_thrust':
        poly([(0,0),(28,-2),(74,-6),(124,-3),(154,0),(119,3),(59,5),(17,2)])
    elif stem=='s1_lift':
        line([(20,18),(36,9),(48,-10),(46,-31),(34,-47),(18,-54)],9)
        poly([(18,-54),(35,-48),(25,-36)])
    elif stem=='s2_cleave':
        points=[(76,-68),(105,-52),(127,-21),(135,9),(122,42),(96,64),(80,59),(105,34),(113,6),(103,-27),(83,-48)]
        poly(points)
    elif stem=='s3_cannon':
        poly([(0,0),(20,-3),(51,-7),(82,-4),(108,0),(76,5),(42,6),(12,2)])
    elif stem=='s3_muzzle':
        poly([(0,-3),(20,-9),(35,-25),(39,-8),(69,-4),(44,5),(51,17),(24,6),(9,10)])
    elif stem=='ult_chain':
        # Continuous tension line, irregular kinks rather than repeated link stamps.
        line([(0,9),(31,5),(45,-3),(77,1),(98,-5),(137,-2),(163,-12),(206,-14)],6)
        poly([(198,-14),(217,-23),(227,-16),(220,-6),(207,-7)])
    elif stem=='e1_crush':
        for p in [[(15,5),(23,-12),(38,-8),(33,9)],[(49,-4),(61,-29),(77,-17),(72,-1)],[(86,14),(103,-5),(120,6),(108,25)],[(136,-8),(145,-20),(155,-10),(149,-2)]]:poly(p)
    elif stem=='e2_fissure':
        line([(0,2),(27,-5),(44,7),(83,-4),(115,6),(148,-10),(183,-4),(222,-17)],8)
        for p in [[(44,7),(52,28),(74,36)],[(115,6),(123,-24),(145,-37)],[(183,-4),(193,19),(211,24)]]:line(p,4)
    elif stem=='e2_spike':
        poly([(32,0),(43,-24),(48,-28),(56,-75),(65,-58),(71,-20),(82,-12),(88,2)])
    elif stem=='ult_fracture':
        line([(0,0),(24,-10),(55,6),(94,-15),(126,-5),(168,-26),(215,-15)],3)
        for p in [[(55,6),(73,39),(113,47)],[(94,-15),(107,-48),(148,-69)],[(168,-26),(190,-48),(227,-48)],[(24,-10),(31,-33),(62,-43)],[(126,-5),(141,19),(175,26)],[(73,39),(87,23),(104,21)],[(107,-48),(96,-66),(106,-84)],[(190,-48),(212,-66),(237,-67)]]:line(p,2)
    save(stem,title,mask,[ox,oy],{'kind':'authored_reference_drawing','previous_local_fx':tex,
         'original_pixels_copied':False,'origin_status':'authored local origin; crop transform recorded'},meaning)

def shape(stem, title, kind, params, meaning):
    extent=max(256,int(params.get('radius',0))+24)
    im = Image.new('1', (extent*2, extent*2), 1); d = ImageDraw.Draw(im); c = extent
    if kind == 'hammer':
        r = params['radius']; half = params['half']
        angles = [-half + 2*half*i/95 for i in range(96)]
        points = [(c+r*math.cos(a), c+r*math.sin(a)) for a in angles]
        inner = [(c+(r-12)*math.cos(a), c+(r-12)*math.sin(a)) for a in reversed(angles)]
        d.polygon(points+inner, fill=0)
        d.polygon([(c+18,c-5),(c+r-20,c-5),(c+r-20,c+5),(c+18,c+5)],fill=0)
        d.polygon([(c+r-27,c-20),(c+r-8,c-25),(c+r,c-7),(c+r-6,c+21),(c+r-27,c+17)],fill=0)
        if stem=='s3_heavy':
            for p in [[(r-27,-20),(r-23,-30),(r-15,-24)],[(r-9,-23),(r-2,-25),(r,-16)],[(r-10,18),(r-4,25),(r-15,23)]]:
                d.polygon([(c+x,c+y) for x,y in p],fill=0)
    elif kind == 'wave':
        r = params['radius']; sy = params.get('sy',1)
        # A single edge, with a small non-repeating opening rather than multiple rings.
        rng=random.Random(731)
        controls=[rng.uniform(.0,.025) for _ in range(25)];controls[-1]=controls[0]
        path=[]
        for i in range(721):
            a=i*math.tau/720;u=i/720*24;j=min(23,int(u));f=u-j
            edge=r*(1-(controls[j]*(1-f)+controls[j+1]*f))
            gap=any(lo<a<hi for lo,hi in [(0.18,.34),(2.21,2.48),(4.86,5.04)])
            if gap:
                if len(path)>1:d.line(path,fill=0,width=3)
                path=[]
            else:path.append((c+edge*math.cos(a),c+edge*math.sin(a)*sy))
        if len(path)>1:d.line(path,fill=0,width=3)
        if OP=='irene':
            d.polygon([(c-8,c+15),(c-8,c-8),(c-17,c-8),(c,c-28),(c+17,c-8),(c+8,c-8),(c+8,c+15)],fill=0)
        else:
            d.polygon([(c-5,c-32),(c+5,c-32),(c+5,c-3),(c+22,c-3),(c+18,c+14),(c-22,c+14),(c-22,c-3),(c-5,c-3)],fill=0)
            if stem in ['s2_slam','ult_slam']:
                for a,reach in [(-2.6,.65),(-.45,.8),(1.1,.68)]:
                    d.line([(c,c+12),(c+math.cos(a)*r*.3,c+12+math.sin(a)*r*.3*sy),(c+math.cos(a+.16)*r*reach,c+math.sin(a+.16)*r*reach*sy)],fill=0,width=3)
    elif kind == 'cut':
        r = params['radius']
        d.polygon([(c-r,c+3),(c-r*.45,c-5),(c+r*.88,c-3),(c+r,c),(c+r*.4,c+5),(c-r*.8,c+7)],fill=0)
        for x,y in [(c-r*.6,4),(c+r*.15,-5),(c+r*.7,3)]:
            d.line([(x,c+y),(x+15,c+y-19),(x+23,c+y-15)],fill=0,width=3)
    elif kind == 'seal':
        # Freehand cross cue after irene_02 reference; no octagon or copied pixels.
        p=[(-24,-125),(-8,-132),(18,-119),(22,-30),(71,-27),(124,-18),(130,2),(115,24),(23,25),(18,87),(7,131),(-18,120),(-23,33),(-78,27),(-132,11),(-120,-15),(-31,-22)]
        rng=random.Random(191)
        d.polygon([(c+x+rng.randint(-4,4),c+y+rng.randint(-4,4)) for x,y in p],fill=0)
        for a,b in [[(-30,-69),(25,-58)],[(58,-30),(68,28)],[(-83,-24),(-70,33)],[(-30,63),(24,70)]]:
            d.line([(c+a[0],c+a[1]),(c+b[0],c+b[1])],fill=1,width=6)
    save(stem,title,im,[c,c],{'kind':'local_design_proposal','params':params,
         'basis':'current gameplay geometry; no claim of PRTS silhouette approval'},meaning)

def proof():
    columns=3; cellw=400; cellh=340
    im=Image.new('RGB',(columns*cellw,80+math.ceil(len(ROWS)/columns)*cellh),'#ecf0f4');d=ImageDraw.Draw(im)
    d.text((20,12),f'{OP.upper()} 静态轮廓审阅｜黑=核心候选内部，白=外部',font=CN,fill='#152334')
    d.text((20,40),'已查本机原作参照后自行描稿；不复制或二值化原图。蓝十字仅在proof；裁后原点可在画外。',font=SM,fill='#38465a')
    for i,row in enumerate(ROWS):
        x=(i%columns)*cellw;y=80+(i//columns)*cellh
        tile=Image.new('RGB',(cellw,cellh),'#ecf0f4');td=ImageDraw.Draw(tile)
        src=Image.open(OUT/(row['name']+'.png')).convert('RGB')
        zoom=min(340/src.width,220/src.height)
        src=src.resize((round(src.width*zoom),round(src.height*zoom)),Image.Resampling.NEAREST)
        px=(cellw-src.width)//2;py=44+(220-src.height)//2
        tile.paste(src,(px,py));sx=src.width/row['size'][0];sy=src.height/row['size'][1]
        ox=px+row['origin'][0]*sx;oy=py+row['origin'][1]*sy
        td.line((ox-5,oy,ox+5,oy),fill='#1670ae',width=2);td.line((ox,oy-5,ox,oy+5),fill='#1670ae',width=2)
        td.text((18,4),row['title'],font=CN,fill='#152334')
        td.text((18,276),row['name'],font=SM,fill='#30475a')
        td.text((18,298),f"裁紧尺寸 {row['size'][0]}×{row['size'][1]}｜最近邻审阅×{zoom:.2f}",font=SM,fill='#30475a')
        td.text((18,318),f"origin {row['origin']}｜待确认",font=SM,fill='#30475a')
        im.paste(tile,(x,y))
    im.save(OUT/f'{OP}_shape_proof.png')

def growth():
    im=Image.new('RGB',(1440,640),'#eef2f6');d=ImageDraw.Draw(im)
    labels=(['E0 直线二段刺击','E1 第二段命中首敌 → 挑起','E2 每三轮收尾 → 锥斩 → 手炮'] if OP=='irene' else ['E0 扇形抡锤 → 命中','E1 本锤击倒 → 该位置碎石','E2 落锤 → 直线地裂 → 岩刺'])
    for level in range(3):
        x=480*level;d.text((x+18,20),labels[level],font=CN,fill='#142435')
        d.line((x+24,310,x+455,310),fill='#b1bcc6',width=2)
        # Attacker / target are neutral mechanism markers, not canonical character designs.
        d.ellipse((x+55,255,x+85,285),fill='#29485d');d.line((x+70,285,x+70,310),fill='#29485d',width=5)
        ey=230 if level>=1 and OP=='irene' else 275
        d.rectangle((x+320,ey,x+345,ey+35),fill='#794e57')
        if OP=='irene':
            d.line((x+90,280,x+320,280),fill='#425d89',width=7)
            d.line((x+108,292,x+320,292),fill='#7e799f',width=4)
            if level>=1:
                d.line((x+332,280,x+332,205),fill='#3179a6',width=4)
                d.polygon([(x+322,215),(x+342,215),(x+332,201)],fill='#3179a6')
            if level==2:
                d.arc((x+65,178,x+405,378),305,55,fill='#265591',width=12)
                d.line((x+85,253,x+330,240),fill='#ac783b',width=3)
                d.polygon([(x+101,244),(x+123,252),(x+101,261)],fill='#ac783b')
        else:
            d.line((x+83,272,x+250,295),fill='#84633e',width=8)
            d.polygon([(x+232,270),(x+265,275),(x+270,306),(x+232,300)],fill='#84633e')
            if level>=1:
                d.line((x+320,300,x+350,304),fill='#794e57',width=9)
                for dx,dy in [(297,285),(352,275),(371,300),(307,321)]:d.polygon([(x+dx,dy),(x+dx+8,dy+2),(x+dx+3,dy+8)],fill='#9b783f')
            if level==2:
                d.line([(x+255,310),(x+282,318),(x+315,308),(x+347,320),(x+410,311)],fill='#997238',width=6)
                for dx,h in [(287,25),(331,40),(385,29)]:d.polygon([(x+dx-8,317),(x+dx,317-h),(x+dx+9,317)],fill='#997238')
        notes=(['同一轮两段；再审节点可追加第三段','挑刺仅第二段首敌；有冷却，非全体抬升','有再审时替换最后一段；浮空后再追击'] if OP=='irene' else ['命中回复其他干员技力，不新造召唤物','仅本锤击倒；每锤至多两处，非全队击杀','先裂缝，后沿线岩刺；不是火焰圈'])
        d.text((x+18,370),notes[level],font=SM,fill='#253a4b')
        d.text((x+18,410),['余韵约0.25s；小光晕','余韵约0.4s；机制元素可见','余韵0.5–0.7s；形态质变'][level],font=CN,fill='#253a4b')
        d.text((x+18,450),'核心完整；关装饰仍保留判定边缘',font=CN,fill='#253a4b')
        d.text((x+18,486),'队长定格 '+('普攻0.03 / 技能0.05s' if level<2 else '普攻0.05 / 技能0.075s'),font=SM,fill='#253a4b')
    d.text((20,570),'机制关键姿示意，不是动画/游戏截图；敌方标记与箭头只在proof，不进入mask。终结技仅E2。',font=CN,fill='#152334')
    im.save(OUT/f'{OP}_growth_proof.png')

def revision_compare():
    baseline={'irene':'9a1a181b817d586e8d61b00bada576f63de9468f','siege':'7323baecc01d232c84c4cbe629f514821e02a2af'}[OP]
    previous=subprocess.run(['git','show',f'{baseline}:tools/pixelfx_fx/ref/{OP}_shape_proof.png'],cwd=ROOT,capture_output=True,check=True).stdout
    images=[Image.open(io.BytesIO(previous)).convert('RGB'),Image.open(OUT/f'{OP}_shape_proof.png').convert('RGB')]
    canvas=Image.new('RGB',(1840,980),'#eaf0f5');d=ImageDraw.Draw(canvas)
    d.text((20,12),f'{OP.upper()} 静态修订对照｜仅本作审阅图，无原作图片复制',font=CN,fill='#152334')
    for i,im in enumerate(images):
        im.thumbnail((880,870),Image.Resampling.NEAREST)
        canvas.paste(im,(20+i*920,88))
        d.text((20+i*920,48),'修订前｜旧稿' if i==0 else '修订后｜自绘 / 断边 / 非空裁紧 / §11',font=CN,fill='#152334')
    canvas.save(OUT/f'{OP}_revision_compare.png')

def main():
    if OP=='irene':
        raw('attack_thrust','普攻｜窄直刺剑', 'fx_irene_thrust','两段同判定；不能画成扇形')
        raw('s1_lift','S1 / E1｜上挑钩弧','fx_irene_lift_arc','S1首敌浮空；E1第二段首敌浮空，触发条件不同')
        raw('s2_cleave','S2｜前方新月斩','fx_irene_crescent_wide','半角来自s2_half；半径当前刺击长度×s2_reach')
        shape('s3_wave','S3｜冲击波边缘与上掀','wave',{'radius':BASE['s3_r']},'起手全周浮空边缘；内部光归装饰')
        raw('s3_cannon','S3 / E2｜手炮命中爆点','fx_cannon_burst','当前_h3_cannon默认命中爆点；范围来自cannon_r；12发不是12等距图案')
        raw('s3_muzzle','S3 / E2｜手铳枪口','fx_irene_gun_burst','自行绘制枪口提案；proof放大展示，不复制原图')
        shape('ult_crest','终结技E2｜不规则十字断边','seal',{'radius':195},'参考irene_02十字方向自行绘制；非八边剑徽，不声称原作终结技')
        raw('ult_chain','终结技E2｜单根锁链','fx_irv_chain1','锁链按实际目标连接；不是等距圆阵列')
        shape('ult_cut','终结技E2｜贯穿收尾斩','cut',{'radius':210},'本作宣判收尾视觉；实际范围读ir_verdict_r，当前缺省550')
    else:
        shape('attack_hammer','普攻｜锤头与前方弧','hammer',{'radius':BASE['reach'],'half':DATA['blocks']['attack']['half']},'以当前reach和half绘制；不是360度')
        shape('s1_command','S1｜单道号令边缘','wave',{'radius':BASE['cmd_r'],'sy':.55},'仅有beast_king节点时有伤害号令波；基础S1只强化下一锤和回复技力')
        shape('s2_slam','S2｜落点裂地边缘','wave',{'radius':BASE['s2_r'],'sy':.55},'跃起落锤；不恢复用户删掉的火圈')
        shape('s3_heavy','S3｜重锤面与钝弧','hammer',{'radius':BASE['reach'],'half':DATA['blocks']['attack']['half']},'S3增强每一锤，不能误用reach_skill=108代替当前attack.r')
        raw('e1_crush','E1｜击倒处碎石','fx_siege_pebbles','本锤击倒才触发；碎石是有伤害范围的命中主体，余尘归装饰')
        raw('e2_fissure','E2｜前伸地裂','fx_siege_fissure_tile','线长crack_len，宽crack_w；此图仅参考瓦片，不以瓦片长度代替判定')
        raw('e2_spike','E2｜地裂岩刺','fx_siege_rock_spike','在地裂后出现，独立岩刺轮廓；原点提案为底部',anchor='bottom')
        raw('ult_fracture','终结技E2｜不规则地面分叉','fx_sg_fork1','本作落锤终结技；不是三道同心圈，参考局部分叉')
        gd=read('game/scripts/run/ult_moves_c.gd')
        default=float(re.search(r'Bal.v\("ult/sg_r",\s*([\d.]+)\)',gd)[1])
        radius=json.loads(read('game/data/balance.json'))['ult'].get('sg_r',default)
        shape('ult_slam','终结技E2｜落锤与完整判定边缘','wave',{'radius':radius,'sy':.55},'当前GD/Bal resolved sg_r；分叉为内部主体，单道完整边缘对应落点判定；leap路线再缩450/480')
    proof();growth();revision_compare()
    paths=[f'game/data/characters/{OP}.json',f'game/scripts/characters/blocks/seg_{OP}.gd','game/scripts/run/ult_moves_c.gd','game/data/balance.json','game/scripts/art.gd','docs/91_elite_forms.md','docs/242_pixelfx_unleashed_spec.md']
    common=ROOT.parents[1]
    refs=[f'build/ark_ref/{OP}/contact.png',f'build/ark_ref/{OP}/index.md']
    refs += ([f'build/ark_ref/{OP}/irene_hit.png',f'build/ark_ref/{OP}/irene_02.png'] if OP=='irene' else [f'build/ark_ref/{OP}/dilie_06.png',f'build/ark_ref/{OP}/chuizi_01.png',f'build/prts_ref/_colors/{OP}.png'])
    refs += [str(p.relative_to(common)).replace('\\','/') for p in (common/f'build/prts_ref/_raw/{OP}').glob('*')]
    manifest={'operator':OP,'approved':False,'approval':None,'stage':'static_shape_and_growth_review_only','sources':{p:digest(ROOT/p) for p in paths},'reference_inputs':{p:digest(common/p) for p in refs},'original_pixels_copied':False,'rules_revision':'1418c62bc docs/242 section11','builder_sha256':digest(Path(__file__)),'masks':ROWS,'proofs':{f'{OP}_{p}_proof.png':digest(OUT/f'{OP}_{p}_proof.png') for p in ['shape','growth']},'base_snapshot':BASE,'budget':{'full_per_operator_kib':900,'web_team_mib':4,'full_vram_mb':48,'low_vram_mb':12,'low_elite':[2],'low_max_frames':12,'low_max_canvas_px':192,'basic_deco_lo':False},'canonical_reference_verified':False}
    manifest['proofs'][f'{OP}_revision_compare.png']=digest(OUT/f'{OP}_revision_compare.png')
    (OUT/f'{OP}_shape_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')

if __name__=='__main__':main()

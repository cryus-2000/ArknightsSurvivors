"""Rebuild static review only. No game assets, animation, targets or runtime writes."""
from pathlib import Path
import hashlib
import json
import math
import re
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
    im.convert('1', dither=Image.Dither.NONE).save(path)
    meta = {'origin': origin, 'approved': False, 'approval': None,
            'black_is_inside': True, 'role': 'static_shape_review_only',
            'source': src, 'meaning': meaning, 'sha256': digest(path)}
    (OUT / (name + '.json')).write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding='utf-8')
    ROWS.append({'name': name, 'title': title, **meta, 'size': list(im.size)})

def raw(stem, title, tex, meaning, anchor='center'):
    source = 'game/art/fx/' + tex + '@2x.png'
    if not (ROOT/source).exists(): source='game/art/fx/'+tex+'.png'
    with Image.open(ROOT / source) as sheet:
        sheet = sheet.convert('RGBA')
    m = re.search(r'"' + re.escape(tex) + r'":\s*\[(\d+),', ART)
    assert m, tex
    count = int(m[1]); w, h = sheet.width // count, sheet.height
    frames = [sheet.crop((i*w, 0, (i+1)*w, h)) for i in range(count)]
    # Representative occupied pose, not a union of animation frames.
    idx = max(range(count), key=lambda i: sum(a >= 96 for a in frames[i].getchannel('A').getdata()))
    mask = frames[idx].getchannel('A').point(lambda a: 0 if a >= 96 else 255).convert('1')
    # Fill enclosed checkerboard holes: reference is a silhouette, not old shading.
    filled=mask.convert('L')
    for x,y in [(x,y) for x in range(w) for y in (0,h-1)]+[(x,y) for y in range(h) for x in (0,w-1)]:
        if filled.getpixel((x,y))==255: ImageDraw.floodfill(filled,(x,y),128)
    mask=filled.point(lambda v:255 if v==128 else 0).convert('1')
    origin = [w//2, h if anchor == 'bottom' else h//2]
    if anchor == 'bottom':
        # Keep the source foot boundary anchor inside the review-mask canvas.
        padded=Image.new('1',(w,h+1),1)
        padded.paste(mask,(0,0))
        mask=padded
    save(stem, title, mask, origin, {'kind': 'local_existing_fx_snapshot', 'file': source,
         'sha256': digest(ROOT/source), 'frame': idx, 'frames': count,
         'threshold_alpha': 96, 'bottom_white_padding_px':1 if anchor=='bottom' else 0,
         'origin_status': 'review_proposal; not an assertion of runtime anchor'}, meaning)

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
    elif kind == 'wave':
        r = params['radius']; sy = params.get('sy',1)
        # A single edge, with a small non-repeating opening rather than multiple rings.
        d.arc((c-r,c-r*sy,c+r,c+r*sy),0,360,fill=0,width=5)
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
        r=params['radius']
        # Proposed local verdict crest: asymmetric sword and interrupted eight-sided border.
        p=[(c+r*math.cos(a),c+r*math.sin(a)) for a in [i*math.pi/4+math.pi/8 for i in range(8)]]
        for i in [0,1,2,4,5,6]: d.line([p[i],p[(i+1)%8]],fill=0,width=5)
        d.polygon([(c-6,c-r*.65),(c+6,c-r*.65),(c+7,c+r*.3),(c,c+r*.65),(c-7,c+r*.3)],fill=0)
        d.polygon([(c-35,c-15),(c+40,c-15),(c+30,c-5),(c-25,c-5)],fill=0)
    save(stem,title,im,[c,c],{'kind':'local_design_proposal','params':params,
         'basis':'current gameplay geometry; no claim of PRTS silhouette approval'},meaning)

def proof():
    columns=3; cellw=400; cellh=340
    im=Image.new('RGB',(columns*cellw,80+math.ceil(len(ROWS)/columns)*cellh),'#ecf0f4');d=ImageDraw.Draw(im)
    d.text((20,12),f'{OP.upper()} 静态轮廓审阅｜黑=核心候选内部，白=外部',font=CN,fill='#152334')
    d.text((20,40),'待协调人确认；本作旧素材截形 / 本作设计草图，不是原作认证。蓝十字仅在proof标原点。',font=SM,fill='#38465a')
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
        td.text((18,298),f"原尺寸 {row['size'][0]}×{row['size'][1]}｜最近邻审阅×{zoom:.2f}",font=SM,fill='#30475a')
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

def main():
    if OP=='irene':
        raw('attack_thrust','普攻｜窄直刺剑', 'fx_irene_thrust','两段同判定；不能画成扇形')
        raw('s1_lift','S1 / E1｜上挑钩弧','fx_irene_lift_arc','S1首敌浮空；E1第二段首敌浮空，触发条件不同')
        raw('s2_cleave','S2｜前方新月斩','fx_irene_crescent_wide','半角来自s2_half；半径当前刺击长度×s2_reach')
        shape('s3_wave','S3｜冲击波边缘与上掀','wave',{'radius':BASE['s3_r']},'起手全周浮空边缘；内部光归装饰')
        raw('s3_cannon','S3 / E2｜手炮命中爆点','fx_cannon_burst','当前_h3_cannon默认命中爆点；范围来自cannon_r；12发不是12等距图案')
        raw('s3_muzzle','S3 / E2｜手铳枪口','fx_irene_gun_burst','小枪口实帧仅60个有效像素；proof放大展示，mask仍保留原尺寸')
        shape('ult_crest','终结技E2｜断边剑徽草图','seal',{'radius':195},'本作宣判设计草图；195为审阅画布尺寸，不是判定半径')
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
    proof();growth()
    paths=[f'game/data/characters/{OP}.json',f'game/scripts/characters/blocks/seg_{OP}.gd','game/scripts/run/ult_moves_c.gd','game/data/balance.json','game/scripts/art.gd','docs/91_elite_forms.md','docs/242_pixelfx_unleashed_spec.md']
    manifest={'operator':OP,'approved':False,'approval':None,'stage':'static_shape_and_growth_review_only','sources':{p:digest(ROOT/p) for p in paths},'builder_sha256':digest(Path(__file__)),'masks':ROWS,'proofs':{f'{OP}_{p}_proof.png':digest(OUT/f'{OP}_{p}_proof.png') for p in ['shape','growth']},'base_snapshot':BASE,'budget_kib':{'full':900,'low':300},'canonical_reference_verified':False}
    (OUT/f'{OP}_shape_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')

if __name__=='__main__':main()

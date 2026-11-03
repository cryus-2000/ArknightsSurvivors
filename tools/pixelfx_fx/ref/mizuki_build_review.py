"""Rebuild static review proofs; validate masks and refresh keypose hashes. No FX export."""
from pathlib import Path
import hashlib,json
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parent

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()

def main():
    meta=json.loads((ROOT/'mizuki_shape_proposals.json').read_text(encoding='utf8'))
    proof=Image.new('RGB',(1200,590),'#20242b');d=ImageDraw.Draw(proof)
    for i,(name,m) in enumerate(meta['files'].items()):
        path=ROOT/m['file'];im=Image.open(path)
        assert im.mode=='1' and list(im.size)==m['canvas'] and sha(path)==m['sha256'],name
        ox,oy=m['origin'];assert 0<=ox<im.width and 0<=oy<im.height
        scale=min(185/im.width,225/im.height);dim=(round(im.width*scale),round(im.height*scale))
        im=im.convert('RGB').resize(dim,Image.Resampling.NEAREST);x=i*200+(200-dim[0])//2;y=65;proof.paste(im,(x,y))
        ox=x+ox*scale;oy=y+oy*scale;d.line((ox-6,oy,ox+6,oy),fill='red',width=2);d.line((ox,oy-6,ox,oy+6),fill='red',width=2)
        d.text((i*200+5,8),name+' PROPOSAL',fill='white');d.text((i*200+5,25),str(m['canvas'])+' origin '+str(m['origin']),fill='white')
        d.text((i*200+5,310),'PRTS attachment' if name=='tendril' else 'CUSTOM / UNAPPROVED',fill='#ffc070')
    d.text((10,355),'Red cross = local authoring origin, not native Spine pivot. Resized proof only; masks stay original canvas.',fill='white')
    for i,name in enumerate(['umbrella_open','umbrella_front','umbrella_back','tentacle2']):
        im=Image.open(ROOT/f'mizuki_prts_{name}.png');assert im.mode=='1';proof.paste(im.convert('RGB'),(20+i*220,385));d.text((20+i*220,368),'Official atlas: '+name,fill='#80d8ff')
    proof.save(ROOT/'mizuki_shape_review_proof.png')
    fontpath=Path('C:/Windows/Fonts/msyh.ttc')
    font=ImageFont.truetype(str(fontpath),18);small=ImageFont.truetype(str(fontpath),16)
    combo=Image.new('RGB',(1280,1070),'#20242b');combo.paste(proof,(0,0));d=ImageDraw.Draw(combo)
    labels=['E0：伞击／定点触手追击','E1：拖拽／命中卷钩朝水月收回','E2：水母游猎／离身→蜇刺→回巢']
    poses=json.loads((ROOT/'mizuki_elite_keyposes.json').read_text(encoding='utf8'));poses['files']={}
    for e in range(3):
        name=f'mizuki_elite_e{e}_keypose.png';path=ROOT/name;im=Image.open(path);assert im.mode=='1' and list(im.size)==poses['canvas']
        poses['files'][str(e)]={'file':name,'sha256':sha(path),'classification':'CUSTOM UNAPPROVED mechanism keypose; arrows are annotations, not FX mask'}
        im=im.convert('RGB').resize((416,166),Image.Resampling.NEAREST);x=e*425;y=650;combo.paste(im,(x,y));d.text((x+10,610),labels[e],font=font,fill='white')
        ox=x+poses['origin'][0]*416/640;oy=y+poses['origin'][1]*166/256;d.line((ox-5,oy,ox+5,oy),fill='red',width=2);d.line((ox,oy-5,ox,oy+5),fill='red',width=2)
    lines=['本作关键姿势提案，未批准；形状包也未批准。箭头只表示真实机制方向，不是特效mask内容。','E1按实际drag_dist=20表现收回（旧docs91写40已过时）；E2跟随现有home/out/back状态，不增加命中。','同一实际半径下三档主判定核心完整一致；E1卷钩／E2水母为机制可读形态，不随deco_k关闭。','装饰余韵 E0约0.25秒／E1约0.4秒／E2约0.5–0.7秒；队友仅在本档将deco余韵减半。','仅队长定格：E0/E1普攻0.03／技能0.05秒；E2普攻0.05／技能0.075秒，不受deco_k影响。','新预算：全档900KB／低档300KB。终结技仅用E2视觉规格，不改变任何精英化解锁或玩法。']
    for i,line in enumerate(lines):d.text((10,850+i*31),line,font=small,fill='#ffc070' if i==0 else 'white')
    combo.save(ROOT/'mizuki_shape_growth_review_proof.png')
    (ROOT/'mizuki_elite_keyposes.json').write_text(json.dumps(poses,ensure_ascii=False,indent=2),encoding='utf8')
    print('PASS: 6 silhouette SHA256/dimensions/origins/mode1; 4 official evidence mode1; 3 keyposes mode1/dimensions; proofs rebuilt; keypose hashes refreshed')

if __name__=='__main__':main()

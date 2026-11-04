"""Produce the specified 15 fps low tier by nearest-time sampling the full-tier PNGs."""
import json, math, re
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
def main():
 targets=json.loads((ROOT/'tools/pixelfx_fx/targets_eyjafjalla_ul.json').read_text())
 art=(ROOT/'game/scripts/art.gd').read_text(encoding='utf-8-sig');manifest={}
 for name,entry in [(nm + suffix, entry) for nm,entry in targets.items() for suffix in (["", "_deco"] if entry.get("layers") else [""])]:
  if name.startswith('_') or not entry.get('lo',False):continue
  match=re.search(r'"'+re.escape(name)+r'":\s*\[(\d+),\s*([\d.]+)\]',art);assert match,name
  n,fps=int(match[1]),float(match[2]);im=Image.open(ROOT/'game/art/fx'/f'{name}.png');w,h=im.width//n,im.height
  ids=[min(n-1,int(i*fps/15+.5)) for i in range(math.ceil(n/fps*15))]
  out=Image.new('P',(w*len(ids),h));out.putpalette(im.getpalette());out.info['transparency']=im.info['transparency']
  for i,idx in enumerate(ids):out.paste(im.crop((idx*w,0,(idx+1)*w,h)),(i*w,0))
  path=ROOT/'game/art/fx'/f'{name}_lo.png';out.save(path,optimize=True)
  manifest[name+'_lo']={'frames':len(ids),'fps':15,'frame':[w,h],'source':name,'source_frames':ids,'bytes':path.stat().st_size}
 assert sum(v['bytes'] for v in manifest.values())<=150*1024
 dest=ROOT/'build/eyja_low';dest.mkdir(exist_ok=True);(dest/'manifest.json').write_text(json.dumps(manifest,indent=2))
 for name,m in manifest.items():print(f'"{name}": [{m["frames"]}, 15],')
 print('LOW bytes',sum(v['bytes'] for v in manifest.values()))
if __name__=='__main__':main()

"""Generate the formal 15 fps _lo strips from first-seed desktop PNGs.
Nearest-time sampling preserves each full-resolution frame canvas and pivot.
"""
import json
import math
import re
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]

def main():
    targets = json.loads((ROOT / 'tools/pixelfx_fx/targets_mizuki_ul.json').read_text())
    targets = [k for k in targets if not k.endswith(('2', '_tm')) and not k.startswith('_')]
    targets = [layer for name in targets for layer in (name, name + "_deco")]
    registry = (ROOT / 'game/scripts/art.gd').read_text(encoding='utf8')
    manifest = {'fps': 15, 'variants': False, 'teammate_shared': True, 'source': 'desktop first-seed PNG; nearest time', 'files': {}}
    for name in targets:
        match = re.search(r'"' + re.escape(name) + r'": \[(\d+), ([\d.]+)\]', registry)
        assert match, name
        count, fps = int(match[1]), float(match[2])
        source = ROOT / 'game/art/fx' / (name + '.png')
        original = Image.open(source)
        assert original.mode == 'P' and original.width % count == 0
        w, h = original.width // count, original.height
        samples = [min(count - 1, int(math.floor(i * fps / 15 + .5))) for i in range(math.ceil(count / fps * 15))]
        strip = Image.new('P', (w * len(samples), h))
        strip.putpalette(original.getpalette())
        strip.info.update(original.info)
        for i, source_index in enumerate(samples):
            strip.paste(original.crop((w * source_index, 0, w * (source_index + 1), h)), (w * i, 0))
        output = source.with_name(name + '_lo.png')
        strip.save(output, optimize=True)
        # Match decoded pixels, not palette slot numbers (PNG may optimize the palette).
        decoded = Image.open(output).convert('RGBA')
        for i, source_index in enumerate(samples):
            assert decoded.crop((w*i,0,w*(i+1),h)).tobytes() == original.crop((w*source_index,0,w*(source_index+1),h)).convert('RGBA').tobytes()
        manifest['files'][name + '_lo'] = {'frames': len(samples), 'fps':15, 'frame_size':[w,h], 'source_frames':samples, 'bytes':output.stat().st_size}
        print(f'"{name}_lo": [{len(samples)}, 15.0], # {w}x{h}, {output.stat().st_size} bytes')
    manifest['png_bytes'] = sum(x['bytes'] for x in manifest['files'].values())
    assert manifest['png_bytes'] <= 150 * 1024
    out = ROOT / 'build/mizuki_low_1103'
    out.mkdir(parents=True,exist_ok=True)
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
    print('Total',manifest['png_bytes'],'bytes; decoded frame identity PASS')

if __name__ == '__main__':
    main()

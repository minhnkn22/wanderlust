"""Rebuild the scanned building finishes. Run from the repository root.

  python3 art/finishes.py [cache-dir]          verify pinned inputs, convert
  python3 art/finishes.py [cache-dir] --pin    record URL, size and SHA-256

Inputs are pinned in art/finishes-inputs.json. Outputs are WebP maps (1K colour, 768 px relief) in
src/assets and the measured table src/data/finishScans.json. Needs Python 3
and Pillow. Originals stay in the cache, outside the game.
"""
import hashlib, json, sys
from pathlib import Path
from urllib.request import Request, urlopen
from PIL import Image

args = [a for a in sys.argv[1:] if not a.startswith('--')]
pin = '--pin' in sys.argv
cache = Path(args[0] if args else '/tmp/wanderlust-finishes')
cache.mkdir(parents=True, exist_ok=True)
register = Path('art/finishes-inputs.json')
inputs = json.loads(register.read_text())
agent = {'User-Agent': 'finish-converter/1.0'}
sides = inputs['output']['side']


def get(url, name):
    f = cache / name
    if not f.exists():
        with urlopen(Request(url, headers=agent), timeout=120) as res:
            f.write_bytes(res.read())
    return f


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


measured = {}
for slug, scan in inputs['scans'].items():
    if pin:
        files = json.loads(get(inputs['api'] + 'files/' + slug, slug + '.files.json').read_bytes())
        info = json.loads(get(inputs['api'] + 'info/' + slug, slug + '.info.json').read_bytes())
        scan['authors'] = sorted(info['authors'])
        scan['millimetres'] = round(info['dimensions'][0])
        for key, m in scan['maps'].items():
            m['url'] = files[m['source']]['1k']['jpg']['url']
    row = measured[slug] = {'metres': scan['millimetres'] / 1000, 'maps': {}}
    for key, m in scan['maps'].items():
        data = get(m['url'], slug + '_' + key + '.jpg').read_bytes()
        sha = hashlib.sha256(data).hexdigest()
        if pin:
            m['bytes'], m['sha256'] = len(data), sha
        if (len(data), sha) != (m['bytes'], m['sha256']):
            raise SystemExit('changed upstream: ' + m['url'])
        if m.get('skip'):
            continue
        im = Image.open(cache / (slug + '_' + key + '.jpg')).convert('RGB')
        side = sides[key]
        im = im.resize((side, side), Image.Resampling.LANCZOS)
        out = Path('src/assets') / (slug + '_' + key + '.webp')
        im.save(out, quality=inputs['output']['quality'][key], method=6)
        row['maps'][key] = {'file': out.name, 'bytes': out.stat().st_size}
        if key == 'diff':
            # Mean albedo in linear light. The shader divides by it, so the
            # regional palette sets the colour and the scan sets the detail.
            small = im.resize((64, 64), Image.Resampling.BOX)
            px = [small.getpixel((x, y)) for y in range(64) for x in range(64)]
            row['mean'] = [
                round(sum(linear(p[i]) for p in px) / len(px), 4) for i in range(3)
            ]
if pin:
    register.write_text(json.dumps(inputs, indent=1, ensure_ascii=False) + '\n')
Path('src/data/finishScans.json').write_text(
    json.dumps({'version': 1, 'side': sides, 'scans': measured}, indent=1) + '\n'
)
total = sum(m['bytes'] for s in measured.values() for m in s['maps'].values())
print(json.dumps(measured, indent=1))
print('converted bytes', total)

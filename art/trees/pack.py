"""Encode the raw buffers written by bake.mjs as WebP.

python3 art/trees/pack.py WORK OUT ID SETTINGS_JSON TRUNK_BARK BOUGH_BARK

Raw buffers are RGBA with rows bottom-up, as read from WebGL. Colour keeps
straight alpha with its colour kept under transparent texels (exact=True),
so filtering never pulls in black.
"""
import json
import sys
from pathlib import Path
from PIL import Image

work, out, tree = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
cfg = json.loads(sys.argv[4])
q = cfg['quality']
out.mkdir(parents=True, exist_ok=True)


def raw(name, w, h):
    im = Image.frombytes('RGBA', (w, h), (work / name).read_bytes())
    return im.transpose(Image.FLIP_TOP_BOTTOM)


side = cfg['cell'] * cfg['grid']
colour = raw('colour.rgba', side, side)
# The last cells of the atlas's top row carry the trunk and bough bark, so
# wood and cards draw as one mesh with one material.
cell = cfg['cell']
for i, name in enumerate(sys.argv[5:7]):
    tile = Image.open(name).convert('RGBA').resize((cell, cell), Image.LANCZOS)
    colour.paste(tile, ((cfg['grid'] - 2 + i) * cell, 0))
colour.save(out / f'{tree}.webp', quality=q['colour'], method=6, exact=True)
n = int(side * cfg['normalScale'])
raw('normal.rgba', side, side).convert('RGB').resize(
    (n, n), Image.LANCZOS).save(out / f'{tree}_n.webp', quality=q['normal'], method=6)
far = cfg['farCell']
raw('far.rgba', far * 2, far).save(
    out / f'{tree}_far.webp', quality=q['far'], method=6, exact=True)

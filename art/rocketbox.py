"""Convert Microsoft Rocketbox avatars and clips (MIT) for the browser.

Usage: python3 -I art/rocketbox.py <rocketbox checkout> <FBX2glTF binary>

Reads art/rocketbox-inputs.json, converts each listed FBX to binary glTF
with FBX2glTF, packs each clip (see `pack`), and writes the listed textures as WebP at the stated size
into src/assets/rocketbox. Records byte sizes in src/data/rocketbox.json.
"""
import hashlib, json, os, struct, subprocess, sys, tempfile
import numpy as np
from PIL import Image

root, tool = sys.argv[1], sys.argv[2]
here = os.path.dirname(os.path.abspath(__file__))
spec = json.load(open(os.path.join(here, 'rocketbox-inputs.json')))
out = os.path.join(here, '..', 'src', 'assets', 'rocketbox')
os.makedirs(out, exist_ok=True)
report = {'source': spec['source'], 'commit': spec['commit'], 'license': spec['license'], 'avatars': {}, 'clips': {}}


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def convert(src, name):
    target = os.path.join(out, name)
    subprocess.run([tool, '--binary', '-i', src, '-o', target], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return os.path.getsize(target + '.glb')


for key, a in spec['avatars'].items():
    base = os.path.join(root, 'Assets', 'Avatars', a['group'], a['name'])
    fbx = os.path.join(base, 'Export', a['name'] + '.fbx')
    entry = {'name': a['name'], 'prefix': a['prefix'], 'fbx_sha256': sha(fbx), 'glb': convert(fbx, key), 'textures': {}}
    for part, size in spec['textures'].items():
        src = os.path.join(base, 'Textures', f"{a['prefix']}_{part}.tga")
        image = Image.open(src)
        image = image.convert('RGBA' if part.startswith('opacity') else 'RGB').resize((size, size), Image.LANCZOS)
        target = os.path.join(out, f'{key}_{part}.webp')
        image.save(target, quality=spec['quality'], method=6)
        entry['textures'][part] = os.path.getsize(target)
    if a.get('reserved'):
        entry['reserved'] = True
    report['avatars'][key] = entry


def accessor(g, blob, i):
    a = g['accessors'][i]
    v = g['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]
    return np.frombuffer(blob, dtype=np.float32, count=a['count'] * n, offset=v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, n)


def pack(fbx, key, rate):
    """One clip as: uint32 frames, uint32 bones, float32 root[frames*3],
    int16 quaternion[frames*bones*4]. The root track is the Bip01 position
    with its straight-line travel removed; travel is reported in metres."""
    with tempfile.TemporaryDirectory() as tmp:
        target = os.path.join(tmp, 'clip')
        subprocess.run([tool, '--binary', '-i', fbx, '-o', target], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        g, blob = read_glb(target + '.glb')
    anim = g['animations'][0]
    duration = max(float(accessor(g, blob, s['input'])[-1, 0]) for s in anim['samplers'])
    frames = max(2, int(round(duration * rate)) + 1)
    at = np.linspace(0, duration, frames)
    names, quats, root = [], [], None
    for c in anim['channels']:
        name = g['nodes'][c['target']['node']]['name']
        s = anim['samplers'][c['sampler']]
        t = accessor(g, blob, s['input'])[:, 0]
        v = accessor(g, blob, s['output'])
        if c['target']['path'] == 'rotation':
            v = v.copy()
            for k in range(1, len(v)):
                if np.dot(v[k], v[k - 1]) < 0:
                    v[k] *= -1
            q = np.stack([np.interp(at, t, v[:, k]) for k in range(4)], 1)
            q /= np.linalg.norm(q, axis=1, keepdims=True)
            names.append(name)
            quats.append(q)
        elif c['target']['path'] == 'translation' and name == 'Bip01':
            root = np.stack([np.interp(at, t, v[:, k]) for k in range(3)], 1)
    travel = root[-1] - root[0]
    root = root - np.outer(at / duration, travel)
    out_path = os.path.join(out, f'clip_{key}.bin')
    with open(out_path, 'wb') as f:
        f.write(struct.pack('<II', frames, len(names)))
        f.write(root.astype('<f4').tobytes())
        f.write(np.round(np.stack(quats, 1) * 32767).astype('<i2').tobytes())
    return {'bytes': os.path.getsize(out_path), 'duration': round(duration, 4), 'frames': frames, 'travel': round(float(np.linalg.norm(travel)), 4), 'bones': names}


def texture(key, part):
    a = spec['avatars'][key]
    return Image.open(os.path.join(root, 'Assets', 'Avatars', a['group'], a['name'], 'Textures', f"{a['prefix']}_{part}.tga"))


def read_glb(path):
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), b[20 + n + 8:]


def read(g, blob, i):
    a = g['accessors'][i]
    v = g['bufferViews'][a['bufferView']]
    kind = {5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a['componentType']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    start = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = v.get('byteStride') or np.dtype(kind).itemsize * n
    raw = np.frombuffer(blob, dtype=np.uint8, count=stride * (a['count'] - 1) + np.dtype(kind).itemsize * n, offset=start)
    rows = np.lib.stride_tricks.as_strided(raw, (a['count'], np.dtype(kind).itemsize * n), (stride, 1))
    return np.ascontiguousarray(rows).view(kind).reshape(a['count'], n)


def apron(key):
    """A staff apron as a mask over the body colour map: every texel of the
    body mesh takes its 3D rest position, and the mask is set where that
    position lies on the bib, waist band or straps described in the inputs."""
    k = spec['apron']
    size = k['size']
    g, blob = read_glb(os.path.join(out, key + '.glb'))
    scale = next(n for n in g['nodes'] if n['name'] == 'Bip01')['translation'][1] / 0.923
    mask = np.zeros((size, size), np.uint8)
    for prim in g['meshes'][0]['primitives']:
        if not g['materials'][prim['material']]['name'].endswith('body'):
            continue
        at = prim['attributes']
        pos, nor, uv = read(g, blob, at['POSITION']) / scale, read(g, blob, at['NORMAL']), read(g, blob, at['TEXCOORD_0']) * size
        for tri in read(g, blob, prim['indices']).reshape(-1, 3):
            p, q = uv[tri], pos[tri]
            x0, y0 = np.floor(p.min(0)).astype(int)
            x1, y1 = np.ceil(p.max(0)).astype(int) + 1
            xs, ys = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
            if abs(d) < 1e-9:
                continue
            u = ((p[1, 1] - p[2, 1]) * (xs - p[2, 0]) + (p[2, 0] - p[1, 0]) * (ys - p[2, 1])) / d
            v = ((p[2, 1] - p[0, 1]) * (xs - p[2, 0]) + (p[0, 0] - p[2, 0]) * (ys - p[2, 1])) / d
            w = 1 - u - v
            inside = (u >= -0.02) & (v >= -0.02) & (w >= -0.02)
            x, z = (u * q[0, i] + v * q[1, i] + w * q[2, i] for i in (0, 2))
            front = (u * nor[tri[0], 1] + v * nor[tri[1], 1] + w * nor[tri[2], 1])
            wide = np.interp(z, [1.0, k['bib'][1]], k['half_width'])
            side = np.abs(x)
            on = (front < -0.2) & (z > k['bib'][0]) & (z < k['bib'][1]) & (side < wide)
            on |= (z > k['band'][0]) & (z < k['band'][1]) & (side < 0.26)
            strap = (side > k['straps'][0]) & (side < k['straps'][1]) & (z < k['strap_top'])
            on |= strap & ((z >= k['bib'][1]) | ((front > 0.2) & (z > k['band'][1])))
            ys_i, xs_i = (ys - 0.5).astype(int) % size, (xs - 0.5).astype(int) % size
            mask[ys_i[inside & on], xs_i[inside & on]] = 255
    target = os.path.join(out, f'{key}_apron.webp')
    Image.fromarray(mask).save(target, lossless=True)
    return os.path.getsize(target), int((mask > 0).sum())


def step(x, lo, hi):
    u = np.clip((x - lo) / (hi - lo), 0, 1)
    return u * u * (3 - 2 * u)


LUMA = np.array([0.299, 0.587, 0.114])


def source(key, part):
    size = spec['textures'][part]
    return np.asarray(texture(key, part).convert('RGBA').resize((size, size), Image.LANCZOS)).astype(np.float64)


def variant(key, v):
    """Colour maps for a recorded variant of one avatar. Geometry, normals
    and skeleton are the source's. Three optional steps, in this order:
    skin  move skin colour to another avatar's: per-channel mean and spread
          of log colour, measured on the bare neck patch `sample` of each
          head map, applied to head and body where a pixel is skin (lit,
          red well over blue). `protect` (mouth and eye islands) is kept.
    hair  scale dark hair and brow pixels of the head and hair-card maps.
    paint repaint a garment: pixels of one kind (`pick`) inside `rects`
          take a two-colour ramp by their own brightness, so folds stay."""
    maps = {part: source(v['from'], part) for part in ('body_color', 'head_color', 'opacity_color')}
    changed = set()
    if 'skin' in v:
        k = v['skin']
        size = maps['head_color'].shape[0]
        x0, y0, x1, y1 = (int(round(n * size)) for n in k['sample'])
        a = np.log(maps['head_color'][y0:y1, x0:x1, :3] + 1).reshape(-1, 3)
        b = np.log(source(k['like'], 'head_color')[y0:y1, x0:x1, :3] + 1).reshape(-1, 3)
        gain = np.clip(b.std(0) / a.std(0), 0.8, 1.25)
        for part in ('head_color', 'body_color'):
            rgb = maps[part][..., :3]
            moved = np.exp((np.log(rgb + 1) - a.mean(0)) * gain + b.mean(0)) - 1
            w = step(rgb @ LUMA, 60, 115) * step(rgb[..., 0] - rgb[..., 2], 8, 28)
            if part == 'head_color':
                x0, y0, x1, y1 = (int(round(n * size)) for n in k['protect'])
                w[y0:y1, x0:x1] = 0
            maps[part][..., :3] = rgb + (moved - rgb) * w[..., None]
            changed.add(part)
    if 'hair' in v:
        for part in ('head_color', 'opacity_color'):
            rgb = maps[part][..., :3]
            w = 1 - step(rgb @ LUMA, 70, 120)
            if part == 'head_color':
                # Mouth and eye islands sit bottom left on every head map.
                n = rgb.shape[0]
                w[int(n * 0.6):, :int(n * 0.36)] = 0
            maps[part][..., :3] = rgb * (1 - w[..., None] * (1 - v['hair']))
            changed.add(part)
    for job in v.get('paint', []):
        rgb = maps[job['part']][..., :3]
        n = rgb.shape[0]
        light, top, low = rgb @ LUMA, rgb.max(-1), rgb.min(-1)
        r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        pick = {
            'dark': (light > 6) & (light < 100) & (top - low < 28),
            'grey': (light > 12) & (top - low < 34),
            'blue': (b > r + 4) & (light > 10),
            'red': (r > g * 1.25) & (r > b + 20) & (light > 14),
        }[job['pick']]
        area = np.zeros_like(pick)
        for x0, y0, x1, y1 in job['rects']:
            area[int(round(y0 * n)):int(round(y1 * n)), int(round(x0 * n)):int(round(x1 * n))] = True
        pick &= area
        lo, hi = np.percentile(light[pick], [1, 99])
        u = np.clip((light - lo) / (hi - lo), 0, 1)[..., None]
        c0, c1 = (np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], float) for c in job['ramp'])
        rgb[pick] = (c0 + (c1 - c0) * u)[pick]
        changed.add(job['part'])
    made = {}
    for part in sorted(changed):
        target = os.path.join(out, f'{key}_{part}.webp')
        image = Image.fromarray(np.clip(maps[part], 0, 255).astype(np.uint8))
        (image if part.startswith('opacity') else image.convert('RGB')).save(target, quality=spec['quality'], method=6)
        made[part] = os.path.getsize(target)
    return made


for key, entry in report['avatars'].items():
    entry['apron'], texels = apron(key)
    assert texels > 2000, (key, texels)
report['player'] = spec['player']
report['variants'] = {key: {'from': v['from'], 'label': v['label'], 'cabin': v['cabin'], 'textures': variant(key, v)} for key, v in spec.get('variants', {}).items()}
for key, c in spec['clips'].items():
    fbx = os.path.join(root, 'Assets', 'Animations', c['path'])
    report['clips'][key] = {'path': c['path'], 'fbx_sha256': sha(fbx), **pack(fbx, key, c['rate'])}
json.dump(report, open(os.path.join(here, '..', 'src', 'data', 'rocketbox.json'), 'w'), indent=1)
print({k: v['glb'] + sum(v['textures'].values()) for k, v in report['avatars'].items()}, {k: (v['bytes'], v['travel'], v['duration']) for k, v in report['clips'].items()})

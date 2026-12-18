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


def read_glb(path):
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), b[20 + n + 8:]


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


def match_skin(v):
    """The head avatar's colour map with its skin moved to the body avatar's
    skin colour: per-channel mean and spread of log colour, measured on the
    bare neck patch `skin_sample` of each map, applied where a pixel is
    skin (lit, red over blue). `protect` (mouth and eye islands) and hair
    are left as they are."""
    size = spec['textures']['head_color']
    src = np.asarray(texture(v['head'], 'head_color').convert('RGB').resize((size, size), Image.LANCZOS)).astype(np.float64)
    ref = np.asarray(texture(v['body'], 'head_color').convert('RGB').resize((size, size), Image.LANCZOS)).astype(np.float64)
    x0, y0, x1, y1 = (int(round(n * size)) for n in v['skin_sample'])
    a, b = np.log(src[y0:y1, x0:x1] + 1).reshape(-1, 3), np.log(ref[y0:y1, x0:x1] + 1).reshape(-1, 3)
    gain = np.clip(b.std(0) / a.std(0), 0.8, 1.25)
    moved = np.exp((np.log(src + 1) - a.mean(0)) * gain + b.mean(0)) - 1
    light = src @ np.array([0.299, 0.587, 0.114])
    step = lambda x, lo, hi: np.clip((x - lo) / (hi - lo), 0, 1) ** 2 * (3 - 2 * np.clip((x - lo) / (hi - lo), 0, 1))
    w = step(light, 60, 115) * step(src[..., 0] - src[..., 2], 8, 28)
    x0, y0, x1, y1 = (int(round(n * size)) for n in v['protect'])
    w[y0:y1, x0:x1] = 0
    return Image.fromarray(np.clip(src + (moved - src) * w[..., None], 0, 255).astype(np.uint8))


report['player'] = spec['player']
report['variants'] = {}
for key, v in spec.get('variants', {}).items():
    target = os.path.join(out, f'{key}_head_color.webp')
    match_skin(v).save(target, quality=spec['quality'], method=6)
    report['variants'][key] = {k: v[k] for k in ('body', 'head', 'keep', 'back', 'label')} | {'head_color': os.path.getsize(target)}
for key, c in spec['clips'].items():
    fbx = os.path.join(root, 'Assets', 'Animations', c['path'])
    report['clips'][key] = {'path': c['path'], 'fbx_sha256': sha(fbx), **pack(fbx, key, c['rate'])}
json.dump(report, open(os.path.join(here, '..', 'src', 'data', 'rocketbox.json'), 'w'), indent=1)
print({k: v['glb'] + sum(v['textures'].values()) for k, v in report['avatars'].items()}, {k: (v['bytes'], v['travel'], v['duration']) for k, v in report['clips'].items()})

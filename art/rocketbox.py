"""Convert Microsoft Rocketbox avatars and clips (MIT) for the browser.

Usage: python3 -I art/rocketbox.py <rocketbox checkout> <FBX2glTF binary>

Reads art/rocketbox-inputs.json, converts each listed FBX to binary glTF
with FBX2glTF, and writes the listed textures as WebP at the stated size
into src/assets/rocketbox. Records byte sizes in src/data/rocketbox.json.
"""
import hashlib, json, os, subprocess, sys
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
    report['avatars'][key] = entry
for key, path in spec['clips'].items():
    fbx = os.path.join(root, 'Assets', 'Animations', path)
    report['clips'][key] = {'path': path, 'fbx_sha256': sha(fbx), 'glb': convert(fbx, 'clip_' + key)}
json.dump(report, open(os.path.join(here, '..', 'src', 'data', 'rocketbox.json'), 'w'), indent=1)
print(json.dumps({k: v['glb'] + sum(v['textures'].values()) for k, v in report['avatars'].items()}), {k: v['glb'] for k, v in report['clips'].items()})

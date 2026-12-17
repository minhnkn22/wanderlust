"""Prepare credited Commons photos from verified originals or the exact 960 px derivatives. Run at project root with ImageMagick. Blueys images are reference links only."""
from pathlib import Path
import json, hashlib, subprocess, sys

target = Path('src/assets/journey')
target.mkdir(exist_ok=True)
cache = Path(sys.argv[1])
cache.mkdir(exist_ok=True)
for key, meta in json.loads(Path('src/builder/pacificPhotos.json').read_text()).items():
    if len(sys.argv)>2 and key not in sys.argv[2:]: continue
    if 'original' not in meta:
        continue
    url = meta['original']
    thumb = url.replace('commons/', 'commons/thumb/') + '/960px-' + url.split('/')[-1]
    path = cache / (key+'.jpg')
    for source in (None, thumb, url):
        if source:
            data = subprocess.run(['curl','-fsSL','--max-time','35',source],capture_output=True).stdout
        else:
            data = path.read_bytes() if path.exists() else b''
        if hashlib.sha256(data).hexdigest() == meta['sha256']:
            path.write_bytes(data)
            break
    else:
        raise ValueError('Verify the source before updating '+key)
    subprocess.run(['convert',str(path),'-auto-orient','-resize','880x740>','-strip','-quality','80',str(target/(key+'.webp'))],check=True)

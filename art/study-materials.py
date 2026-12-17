"""Build the CC0 detail set from the original 1K Poly Haven JPEGs."""
import hashlib, json, urllib.request,sys
from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parents[1]
cache=Path(sys.argv[1]);cache.mkdir(exist_ok=True,parents=True)
pins=root/'art/study-materials.json'
hashes=json.loads(pins.read_text()) if pins.exists() else {}
for name,size in [('coast_sand_04',768),('concrete_floor_02',512),('cotton_jersey',512),('denim_fabric',768),('natural_walnut_veneer',768),('oak_wood_planks',1024)]:
    for layer in ['diff','nor_gl']:
        src=f'{name}_{layer}_1k.jpg'
        path=cache/src
        if not path.exists():
            path.write_bytes(urllib.request.urlopen(f'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{name}/{src}',timeout=40).read())
        digest=hashlib.sha256(path.read_bytes()).hexdigest()
        if hashes.setdefault(src,digest)!=digest: raise RuntimeError(src)
        im=Image.open(path).convert('RGB')
        im.resize((size,size),Image.Resampling.LANCZOS).save(root/'src/assets'/f'{name}_{layer}.webp',quality=84)
pins.write_text(json.dumps(hashes,indent=2)+'\n')

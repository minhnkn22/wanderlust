"""The street trees as models: plants.py ATUM LEAVES OUT

Three kinds by Atum World's tools/planting/grow.py from plants.json, some twenty seconds each. LEAVES is a folder with
ambientCG's LeafSet010, LeafSet022 and LeafSet024 and a scanned bark `bark_platanus` (all CC0). Nobody comes nearer to
these crowns than a pavement's width: leaves are kept at 512 points and the pictures for far trees at half their size.
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image

atum, leaves, out = (Path(p).expanduser() for p in sys.argv[1:4])
out.mkdir(parents=True, exist_ok=True)
subprocess.run([sys.executable, "-m", "tools.planting.grow", str(Path(__file__).with_name("plants.json")), str(leaves), str(out)], cwd=atum, check=True)
for name in ("far.bin", "far_n.bin"):
    img = Image.open(out / name)
    img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(out / name, "WEBP", quality=88, exact=True)
for leaf in out.glob("*.leaf.bin"):
    img = Image.open(leaf)
    if img.width > 512: img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(leaf, "WEBP", quality=88, exact=True)
print("plants", sum(p.stat().st_size for p in out.iterdir()) >> 10, "KB")

"""The scanned surfaces of Bush Street, smaller than they come: scans.py THIS_FOLDER OUT

Four surfaces of Poly Haven (CC0), pinned in scans/polyhaven.json and brought back by
`python3 atum/tools/polyhaven.py restore sources/streets/sf_bush/scans`. The ground's colour is kept at 1024 points, a wall's
and the wood's at 512, relief and roughness at 512. Also writes the mean of each colour, linear, which paint is divided by.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageStat

folder, out = (Path(p) for p in sys.argv[1:3])
LARGE = {"asphalt_04", "concrete_floor_worn_001"}
pins = json.loads((folder / "scans/polyhaven.json").read_text())
rows = {}
for name, row in pins.items():
    (out / name).mkdir(parents=True, exist_ok=True)
    mean = None
    for file in row["files"]:
        small = 1024 if file.endswith("_diff.jpg") and name in LARGE else 512
        img = Image.open(folder / "scans" / name / file).convert("RGB").resize((small, small), Image.LANCZOS)
        img.save(out / name / file, quality=84)
        if file.endswith("_diff.jpg"): mean = [round((v / 255) ** 2.2, 4) for v in ImageStat.Stat(img).mean]
    rows[name] = dict(title=row["title"], by=row["by"], license=row["license"], page=row["page"], metres=row["metres"], files=sorted(row["files"]), mean=mean)
(out / "polyhaven.json").write_text(json.dumps(rows, indent=1) + "\n")
print("scans", sum(p.stat().st_size for p in out.rglob("*.jpg")) >> 10, "KB", {k: v["mean"] for k, v in rows.items()})

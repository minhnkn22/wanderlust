"""What colour the unpaved roads have: PYTHONPATH=atum python3 sources/tracks.py, from this folder and with all stretches there.

Reads the ground's colours, which come from aerial photographs with the sunlight taken off, every 2 m along each road that the map calls unpaved, where
nothing green covers it. Prints the middle of each stretch and of all, and the tint for main.gd that gives the scan of a gravel road that colour.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from shapely.geometry import LineString

from tools.landscape.colour import linear, shown
from tools.streets.town import Map

LOOSE = ("unpaved", "gravel", "fine_gravel", "compacted", "dirt", "earth", "ground", "sand")
Image.MAX_IMAGE_PIXELS = None
found = []
for folder in sorted(Path("game/data/stretches").iterdir()):
    plan = Path("sources/stretches") / folder.name
    changes, sheet = plan / "map/changes.json", json.loads((plan / "colour.json").read_text())
    town = Map(plan / "map/map.osm", json.loads(changes.read_text()) if changes.exists() else None)
    town.place(json.loads((plan / "map/map.json").read_text())["box"])
    at, step, ground, here = sheet["area"]["at"], sheet.get("step", 1), np.asarray(Image.open(folder / "ground.webp").convert("RGBA")), []
    for way in town.ways:
        tags = town.tags.get(way, {})
        if tags.get("highway") not in ("service", "track", "unclassified", "residential") or tags.get("surface") not in LOOSE or len(town.line(way)) < 2: continue
        line = LineString(town.line(way))
        for d in np.arange(0, line.length, 2):
            p = line.interpolate(d)
            i, j = int((p.y - at[1]) // step), int((p.x - at[0]) // step)
            if 0 <= i < ground.shape[0] and 0 <= j < ground.shape[1] and ground[i, j, 3] < 60: here.append(ground[i, j, :3])
    if not here: continue
    found += here
    print(folder.name, len(here), np.median(here, 0))
middle = np.median(found, 0)
scan = linear(np.asarray(Image.open("game/assets/scans/gravel_road/gravel_road_diff.jpg"), float) / 255).reshape(-1, 3).mean(0)
print("all", len(found), middle, "tint", shown(linear(middle / 255) / scan).round(2))

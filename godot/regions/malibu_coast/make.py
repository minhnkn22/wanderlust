"""Malibu's measured coast for this game, whose road is flat.

    python3 ~/anka-world/tools/measuring/ground.py godot/regions/malibu_coast/plan.json real.npz
    python3 godot/regions/malibu_coast/make.py real.npz PROJECT/data/route.json

Writes coast.bin and coast.json here, which godot/coast.mjs reads. The real road lies 4.3 to 7.8 m above the sea along this stretch and the game's at
one height. So ground between the sea and the road is drawn out or in by up to a third, to meet the road where it is, and everything under water keeps
its depth. Below `deepest` the bed goes on flat: the pier's piles end there, and the water hides it.
"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy import ndimage

HERE = Path(__file__).parent
SEA = -5.2  # still water below the road: the road's mean height above it
VERGE = -0.11
DEEPEST = -8.9

plan = json.loads((HERE / "plan.json").read_text())
real = np.load(sys.argv[1])
line = np.array([row[:2] for row in json.loads(Path(sys.argv[2]).read_text())["samples"]])
(x0, z0), step, (nx, nz) = plan["grid"]["at"], plan["grid"]["step"], plan["grid"]["size"]
above = real["height"].astype("f8") - plan["water"]

road = ndimage.map_coordinates(above, [(line[:, 1] - z0) / step, (line[:, 0] - x0) / step], order=1)
road = ndimage.gaussian_filter1d(road, 60, mode="nearest")  # samples are a metre apart
order = np.argsort(line[:, 0])
at = np.interp(x0 + np.arange(nx) * step, line[order, 0], road[order])
print(f"the road lies {road.min():.1f} to {road.max():.1f} m above still water, {road.mean():.1f} on average")

height = SEA + np.where(above > 0, above * -SEA / at, above)
bed = np.round((VERGE - height.clip(DEEPEST, VERGE)) / (VERGE - DEEPEST) * 65535).astype("<u2")
shore = np.round(real["shore"].clip(-127, 128) + 127).astype("u1")
packed = zlib.compress(shore.tobytes() + bed.tobytes(), 9)
(HERE / "coast.bin").write_bytes(packed)
(HERE / "coast.json").write_text(json.dumps({"sea": SEA, "verge": VERGE, "deepest": DEEPEST, "size": [nx, nz],
    "road_above_sea": [round(float(v), 2) for v in (road.min(), road.mean(), road.max())]}, indent=1) + "\n")
print(len(packed), "bytes")

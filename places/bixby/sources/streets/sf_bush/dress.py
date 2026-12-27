"""What stands in the streets of the town: dress.py ATUM THIS_FOLDER OUT

  trees   every tree of trees.json (DataSF, M: place, kind, trunk) as a row for planting/grove.gd, and a pit of soil under it
  lamps   steel masts with an arm over Bush Street, 36 m apart and in turn on both sides. I: that there are such; V: where
  cars    parked along both kerbs of Bush Street, all looking east as the street runs. V: every one. None before the hotel's door

Writes OUT/dress.glb.gz.bin (pits and lamps, a gzipped GLB) and OUT/dress.json (trees, cars, the lamps' lights), in the town's metres.
"""
import gzip
import json
import math
import random
import sys
from pathlib import Path

import numpy as np

atum, folder, out = (Path(p) for p in sys.argv[1:4])
sys.path.insert(0, str(atum))
from tools.kerbside import things
from tools.kerbside.mesh import Mesh, write

LAT, LON = 37.79025, -122.4098
KX, KZ = 111320 * math.cos(math.radians(LAT)), 110950
got = np.load(folder / "heights.npz")
grid, (gx, gz), step = got["height"], got["at"], float(got["step"])
street = json.loads((folder / "street.json").read_text())
k, d = street["line"]
along = np.array([1.0, k]) / math.hypot(1.0, k)
south = np.array([-along[1], along[0]])
CROSSINGS = [-203.0, -58.0, 87.0, 162.0]        # where Taylor, Mason and Powell Street and Dashiell Hammett Street meet Bush Street, in x
KERB = {"south": 7.6, "north": -7.4}            # from the middle line, M
HOTEL = [-21.0, -8.0]                           # x of the kerb before 775: the story's car stops there
CARS = [("volvo_s90", 4.96), ("model_y", 4.75), ("wrangler_jk", 4.33), ("defender_110", 4.76), ("porsche_930", 4.29), ("vw_t1", 4.28)]
PAINTS = ["#d8d8d4", "#1c1d20", "#8d9196", "#3a3f46", "#f2f1ec", "#7a1f1c", "#27405e", "#b9b2a0", "#4d5a48"]


def ground(x, z):
    u, v = (x - gx) / step, (z - gz) / step
    i, j = int(np.clip(np.floor(u), 0, grid.shape[1] - 2)), int(np.clip(np.floor(v), 0, grid.shape[0] - 2))
    s, t = u - i, v - j
    return float(grid[j, i] * (1 - s) * (1 - t) + grid[j, i + 1] * s * (1 - t) + grid[j + 1, i] * (1 - s) * t + grid[j + 1, i + 1] * s * t)


def on_street(x, off):
    """A point `off` metres south of Bush Street's middle line where that line is at x."""
    p = np.array([x, k * x + d]) + south * off
    return float(p[0]), float(p[1])


mesh, rng = Mesh(), random.Random(775)
kinds = {"Ficus": "ficus", "Platanus": "plane"}
heights = {"ficus": 7.0, "plane": 10.0, "small": 5.0}
trees = []
for t in json.loads((folder / "trees.json").read_text())["trees"]:
    x, z = (t["at"][0] - LON) * KX, -(t["at"][1] - LAT) * KZ
    if not (gx + 4 < x < gx + step * (grid.shape[1] - 3) and gz + 4 < z < gz + step * (grid.shape[0] - 3)): continue
    kind = kinds.get(t["kind"].split(" ")[0], "small")
    try: inches = float(t["trunk_in"])
    except (TypeError, ValueError): inches = 6.0
    # A trunk of 3 inches is a young tree at 0.6 of the kind's size, one of 20 a grown one at 1.25.
    scale = float(np.clip(0.55 + inches / 28.0, 0.6, 1.25))
    y = ground(x, z) + 0.13
    trees.append([kind, round(x, 2), round(y, 2), round(z, 2), round(rng.uniform(0, math.tau), 2), round(scale, 2)])
    half = 0.6
    mesh.quad("pit.soil", (x - half, y + 0.012, z + half), (x + half, y + 0.012, z + half), (x + half, y + 0.012, z - half), (x - half, y + 0.012, z - half), (0, 1, 0), step=9)

lamps = []
for i, x in enumerate(np.arange(-190.0, 195.0, 36.0)):
    if min(abs(x - c) for c in CROSSINGS) < 7: x += 9.0
    side = "south" if i % 2 == 0 else "north"
    off = KERB[side] + (0.55 if side == "south" else -0.55)
    px, pz = on_street(x, off)
    tx, tz = on_street(x, off * 0.62)
    y = ground(px, pz) + 0.13
    at = things.street_lamp(mesh, px, y, pz, 9.0, (tx, tz))
    lamps.append([round(float(v), 2) for v in at])

cars = []
for side, kerb in KERB.items():
    off = kerb - 1.05 if side == "south" else kerb + 1.05
    for a, b in zip(CROSSINGS, CROSSINGS[1:]):
        x = a + 16.0
        while x < b - 16.0:
            name, length = rng.choice(CARS)
            if rng.random() < 0.72 and not (side == "south" and HOTEL[0] - length / 2 < x < HOTEL[1] + length / 2):
                px, pz = on_street(x, off + rng.uniform(-0.08, 0.08))
                cars.append(dict(car=name, at=[round(px, 2), round(ground(px, pz) + 0.02, 2), round(pz, 2)], heading=[round(float(along[0]), 4), round(float(along[1]), 4)],
                                 slope=round((ground(*on_street(x + 2, off)) - ground(*on_street(x - 2, off))) / 4.0, 3), paint=rng.choice(PAINTS)))
            x += length + rng.uniform(0.9, 1.8)

out.mkdir(parents=True, exist_ok=True)
plain = out / "dress.glb"
write(plain, {"dress": [(f, *v, None) for f, v in mesh.merged().items()]})
(out / "dress.glb.gz.bin").write_bytes(gzip.compress(plain.read_bytes(), 9, mtime=0))
plain.unlink()
(out / "dress.json").write_text(json.dumps(dict(
    about="Trees, lamps and parked cars of the town, written by sources/streets/sf_bush/dress.py, in the town's metres. trees: [kind, x, y, z, yaw, scale]; lamps: where each one's light is; cars: `heading` is where the nose looks (x, z), `slope` how much it rises in a metre.",
    trees=trees, lamps=lamps, cars=cars), separators=(",", ":")))
print(f"{len(trees)} trees, {len(lamps)} lamps, {len(cars)} cars, {mesh.triangles()} triangles, {(out / 'dress.glb.gz.bin').stat().st_size // 1024} KB; finishes {sorted(mesh.merged())}")

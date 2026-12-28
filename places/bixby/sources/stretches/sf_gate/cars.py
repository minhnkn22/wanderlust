"""Cars that stand before the fort: python3 -I cars.py map OUT/parked.json

Both free photographs of views/photos show parked cars where Marine Drive runs up to the fort. How many stand there on a
day and which they are is made up (a seed, so the same every time): along the last straight 60 m of the road, on the
level strip between its lane and the sea wall (the laser has 3 m of it; the land side climbs a bank), one behind the
other in stalls of 5.8 m, each taken with six chances in ten. No number plates. Rows as
addons/anka_world/streets/lot_cars.gd takes them, in the town's frame.
"""
import json, math, sys
from pathlib import Path

import numpy as np
from scipy import ndimage

MAP, OUT = Path(sys.argv[1]), Path(sys.argv[2])
A, B = np.array([-130.0, -4.5]), np.array([-152.0, -60.5])       # Marine Drive's last straight, map/map.osm way 106042063
CARS = [("defender_110", 4.8), ("wrangler_jk", 4.3)]      # two models: each whole one costs some 10 MB of graphics memory in a browser
PAINTS = ["#dfe1e2", "#1b1c1e", "#7d8084", "#2a2d31", "#8a1f1c", "#24382e", "#30415c", "#c9c5b8"]
STALL, LANE = 5.8, 3.05
with np.load(MAP / "heights.npz") as got: height, (x0, z0), step = got["height"].astype(float), got["at"], float(got["step"])
ground = lambda p: float(ndimage.map_coordinates(height, [[(p[1] - z0) / step], [(p[0] - x0) / step]], order=1, mode="nearest")[0])
rng = np.random.default_rng(1937)
way = (B - A) / np.linalg.norm(B - A)
bay = np.array([way[1], -way[0]])
if ground(A + way * 30 + bay * 14) > ground(A + way * 30 - bay * 14): bay = -bay      # the water is the lower side
rows = []
for d in np.arange(4.0, np.linalg.norm(B - A) - 4.0, STALL):
    kind, length = CARS[rng.integers(len(CARS))]
    paint = PAINTS[rng.integers(len(PAINTS))]
    if rng.random() > 0.6: continue
    at = A + way * d + bay * (LANE + 1.0)
    if abs(ground(at + bay * 0.9) - ground(at - bay * 0.9)) > 0.3: continue
    rows.append({"at": [round(float(at[0]), 2), round(float(at[1]), 2)], "yaw": round(math.atan2(way[0], way[1]) + rng.normal(0, 0.02), 4), "car": kind, "paint": paint})
OUT.write_text("[\n" + ",\n".join(" " + json.dumps(row) for row in rows) + "\n]\n")
print(len(rows), "cars")

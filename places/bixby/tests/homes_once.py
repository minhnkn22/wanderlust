#!/usr/bin/env python3
"""The parcels of houses between Dewey Street and Bubuey's against the town they stand in: python3 tests/homes_once.py ATUM

Every wall is told once: the town has the outlines, a parcel only what the town lacks. The manifest, the journey and homes.py name the same stretches. `draw` with a WORK that lacks one of them says so and writes nothing. ATUM is a checkout of the engine at the pin."""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, Polygon

HERE = Path(__file__).resolve().parents[1]
STORY, SOURCE, ATUM = HERE / "game/data/story", HERE / "sources/streets/sm", Path(sys.argv[1]).resolve()
sys.path.insert(0, str(ATUM))
from tools.streets.town import Plane    # noqa: E402

failed = 0


def check(good, what):
    global failed
    failed += not good
    print("  ok   " if good else "  FAIL ", what)


town = json.loads((STORY / "sm/town.json").read_text())
plane = Plane(town["latitude"], town["longitude"])
walls = np.frombuffer((STORY / "sm/walls.bin").read_bytes(), "<f4").reshape(-1, 5)
houses = [[Polygon([plane.metres(*p) for p in ring]).buffer(0) for ring in one["rings"]] for one in json.loads((SOURCE / "homes/drawn.json").read_text())["houses"]]
rings = [p for some in houses for p in some]
of_town = shapely.STRtree(shapely.linestrings(walls[:, [[0, 1], [2, 3]]]))
edges = [LineString([a, b]) for p in rings for a, b in zip(p.exterior.coords, p.exterior.coords[1:]) if np.hypot(b[0] - a[0], b[1] - a[1]) > 0.5]
lone = [e for e in edges if not len(of_town.query(e.centroid, predicate="dwithin", distance=0.1))]
check(not lone, f"the town has the walls of all {len(houses)} houses from the first moment: {len(edges)} edges, {len(lone)} without a wall")
known = shapely.STRtree(rings)
manifest = json.loads((STORY / "sm_streets/homes.json").read_text())
for word in manifest:
    told = json.loads((STORY / ("sm_homes" + word) / "homes.json").read_text())["walls"]
    twice = [w for w in told if all(len(known.query(shapely.Point(w[0] * (1 - t) + w[2] * t, w[1] * (1 - t) + w[3] * t), predicate="dwithin", distance=0.3)) for t in (0.02, 0.5, 0.98))]
    check(not twice, f"sm_homes{word}: {len(twice)} of its {len(told)} walls are told twice")
parcels = {p.removeprefix("sm_homes") for p in json.dumps(json.loads((HERE / "game/data/journey.json").read_text())["scenes"]["sm"]["on_the_way"]).split('"') for p in [p.rsplit("/", 1)[-1]] if p.startswith("sm_homes")}
check(parcels | {""} == set(manifest), f"the journey brings the stretches that the streets ask for: {sorted(parcels | {''})}, {sorted(manifest)}")
with tempfile.TemporaryDirectory() as work:
    files = [STORY / "sm_streets/homes.json", STORY / "sm_streets/yards.bin", SOURCE / "homes/drawn.json", STORY / "sm_homes_2/homes.json"]
    before = [f.read_bytes() for f in files]
    run = subprocess.run([sys.executable, "-W", "ignore", "homes.py", ATUM, work, "draw", "2"], cwd=SOURCE, capture_output=True, text=True)
    check(run.returncode != 0 and "stretch 1" in run.stderr, "homes.py draws no town that lacks a stretch: " + (run.stderr.strip().splitlines() or ["it drew one"])[-1][:160])
    check(before == [f.read_bytes() for f in files], "and leaves the files as they were")
    for f, b in zip(files, before): f.write_bytes(b)
sys.exit(failed > 0)

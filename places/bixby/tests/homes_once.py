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
# The plain houses that are left stand beside the drawn ones and with no wing in them. boxes.bin has the walls that the game draws of them.
plain = shapely.linestrings(np.frombuffer((STORY / "sm_houses/boxes.bin").read_bytes(), "<f4").reshape(-1, 6)[:, [[0, 1], [2, 3]]].astype(float))
deep = shapely.unary_union(rings).buffer(-0.5)
into = shapely.length(shapely.intersection(plain, deep))
check(into.sum() < 1.0, f"no plain house stands in a drawn one: {into.sum():.1f} m of {np.count_nonzero(into > 0.1)} walls do" + "".join(f", {shapely.centroid(plain[k]).coords[0][0]:.0f} {shapely.centroid(plain[k]).coords[0][1]:.0f}" for k in np.argsort(-into)[:3] if into[k] > 0.1))
manifest = json.loads((STORY / "sm_streets/homes.json").read_text())
for word in manifest:
    told = json.loads((STORY / ("sm_homes" + word) / "homes.json").read_text())["walls"]
    # Every quarter of a metre of it, for one that begins in a house and goes on in the garden is new only from there on.
    twice = sum(np.mean([len(known.query(shapely.Point(w[0] * (1 - t) + w[2] * t, w[1] * (1 - t) + w[3] * t), predicate="dwithin", distance=0.28)) > 0 for t in np.linspace(0.01, 0.99, max(3, int(4 * np.hypot(w[2] - w[0], w[3] - w[1]))))]) * np.hypot(w[2] - w[0], w[3] - w[1]) for w in told)
    check(twice < 0.1, f"sm_homes{word}: {twice:.2f} m of its {len(told)} walls are told twice")
parcels = {p.removeprefix("sm_homes") for p in json.dumps(json.loads((HERE / "game/data/journey.json").read_text())["scenes"]["sm"]["on_the_way"]).split('"') for p in [p.rsplit("/", 1)[-1]] if p.startswith("sm_homes")}
check(parcels | {""} == set(manifest), f"the journey brings the stretches that the streets ask for: {sorted(parcels | {''})}, {sorted(manifest)}")
with tempfile.TemporaryDirectory() as work:
    files = [STORY / "sm_streets/homes.json", STORY / "sm_streets/yards.bin", SOURCE / "homes/drawn.json", STORY / "sm_homes_2/homes.json"]
    before = [f.read_bytes() for f in files]
    # What an older homes.py told of stretch 1, before bays were solid: no use to this one.
    for told in (None, {"ids": [], "houses": []}, {"version": "of yesterday", "ids": [], "houses": []}):
        if told: (Path(work) / "told_1.json").write_text(json.dumps(told))
        run = subprocess.run([sys.executable, "-W", "ignore", "homes.py", ATUM, work, "draw", "2"], cwd=SOURCE, capture_output=True, text=True)
        check(run.returncode != 0 and "stretch 1" in run.stderr, "homes.py draws no town that lacks a stretch%s: " % (" of its own version" if told else "") + (run.stderr.strip().splitlines() or ["it drew one"])[-1][:160])
    check(before == [f.read_bytes() for f in files], "and leaves the files as they were")
    for f, b in zip(files, before): f.write_bytes(b)
sys.exit(failed > 0)

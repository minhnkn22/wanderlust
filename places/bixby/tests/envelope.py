#!/usr/bin/env python3
"""A car on every lane and turn of Santa Monica against all that stops it in the running game: python3 tests/envelope.py ATUM FILE, where tests/solids.gd wrote FILE.

The build of the town asks sources/streets/sm/solid.npz the same thing, without a game. So first the two are held against each other, wall by wall. Then no lane may have less room than that file knows,
which began as origin/main of 28 December 2026 and only ever gets better (solid.py)."""
import json
import sys
from pathlib import Path

import numpy as np
import shapely

HERE = Path(__file__).resolve().parents[1]
STORY = HERE / "game/data/story"
sys.path.insert(0, str(Path(sys.argv[1]).resolve()))
from tools.streets import envelope    # noqa: E402

failed = 0


def check(good, what):
    global failed
    failed += not good
    print("  ok   " if good else "  FAIL ", what)


game = np.fromfile(sys.argv[2], "<f4").reshape(-1, 7).astype(float)
houses = np.fromfile(STORY / "sm/walls.bin", "<f4").size // 5
# Under what begins two metres over the ground, a railing on a bridge, one drives through.
own = game[houses:][game[houses:, 5] < game[houses:, 6] + 2.0]
walls, kinds, known = envelope.read(HERE / "sources/streets/sm/solid.npz")
line = lambda some: shapely.linestrings(some[:, :4].reshape(-1, 2, 2))


def without(some, others):
    """Those walls that none of the others lies along from end to end."""
    a, b = line(some), line(others)
    k, at = shapely.STRtree(b).query(a, predicate="dwithin", distance=0.03)
    return np.setdiff1d(np.arange(len(a)), k[shapely.hausdorff_distance(a[k], b[at]) < 0.05])


stray, missing = without(walls, own), without(own, walls)
check(not len(stray), f"the game has each of the {len(walls)} walls that the build knows: {len(stray)} not")
rows = json.loads((STORY / "sm/network.json").read_text())["lanes"]
far = envelope.Way(rows)
near = [k for k in missing if min(far.far(own[k, :4].reshape(2, 2))) < 2.0]
check(not near, f"and the build each of the {len(own)} of the game within 2 m of a car: {len(near)} not" + "".join(f", {own[k, :2].round(1).tolist()}" for k in near[:3]))
bad = envelope.blocked(rows, own[:, :4], known)
check(not bad, f"{len(rows)} lanes and turns, {len(known)} known to be tight, {len(bad)} have less room for a car than they had")
print(*envelope.sentences(rows, own[:, :4], np.full(len(own), "something"), bad), sep="\n") if bad else None
sys.exit(failed > 0)

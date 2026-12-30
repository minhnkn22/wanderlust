"""Check the staggered display. An optional finish folder checks the actual bake."""
import json
import math
from pathlib import Path
import sys

import numpy as np
from shapely.geometry import LineString, Point

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import technopark


def load(path):
    return json.loads(path.read_text())


def invented():
    strips = np.zeros((5, 20), dtype="<f4")
    # One four-metre storey. Insert a return behind it, a reversed strip,
    # an unlit cell, and a duplicate at the join between solids.
    strips[:, [0, 7, 14, 16, 17]] = [1, 4, 1, 8, 4]
    strips[1, [0, 3, 8, 16]] = [0, 4, 1, 1]
    strips[2, [0, 3]] = [-1, 8]
    strips[3, [7, 12]] = [12, 1]
    index = {"kinds": ["techno test", "techno unlit"], "sections": [{"strips": [0, 5]}]}
    kinds = {"techno test": {"led": .4, "led_wide": 3, "led_high": 4}, "techno unlit": {}}
    row = {"id": "test", "make": "points", "low": 0, "high": 40, "walls": [[0, 0], [8, 0]], "out": .12}
    actual = technopark.lights([row], kinds, index, strips)["test"]
    assert actual == [[x, y, .12, 0] for y in (4, 6, 8) for x in ((1.5, 4.5, 7.5) if y == 6 else (0, 3, 6))]
    star = {"at": [4, 0], "middle": 4, "high": 4, "reach": [4, 4], "skip": [5, 7], "inner": .47}
    on = technopark.star(LineString(row["walls"]), star)
    assert on((4, 0), 4) and not on((4, 0), 6)
    assert on((4, 0), 9) and not on((4, 0), 10.1)
    assert not on((.5, 0), 1)


def registered(lamps, strips, row, kinds, names):
    """Check every position independently against the wall and shader phase."""
    assert len(lamps) > 200 and len({tuple(p[:3]) for p in lamps}) == len(lamps)
    x, y, z, yaw = np.array(lamps).T
    hit = np.zeros(len(x), bool)
    for record in strips:
        name = names[int(record[12])]
        if not name.startswith("techno ") or not kinds[name].get("led"):
            continue
        u, v = record[[0, 8]].astype(float)
        u, v = np.array([u, v]) / math.hypot(u, v)
        a = x - record[3]
        b = z - record[11]
        front = u * b - v * a
        along = u * a + v * b
        present = abs(front - row["out"]) < .008
        present &= (along > -.008) & (along < record[16] + .008)
        present &= (y >= record[7] - .001) & (y <= record[7] + record[14] * record[17] + .001)
        present &= abs(yaw - math.atan2(-v, u)) < .00006
        # a or b in anka_led: either both grid coordinates are integers
        # or both are half-integers. Saved positions are rounded to 1 cm.
        s = (x * u + z * v) / kinds[name]["led_wide"]
        t = y / kinds[name]["led_high"]
        for shift in (0, .5):
            hit |= present & (abs(s + shift - np.rint(s + shift)) < .003) & (abs(t + shift - np.rint(t + shift)) < .003)
    assert hit.all(), (row["id"], "unregistered", np.count_nonzero(~hit))
    line = LineString(row["walls"])
    assert all(line.distance(Point(a, b)) < .9 for a, b in zip(x, z))
    if "star" in row:
        low, high = row["star"]["skip"]
        assert not ((low < y) & (y < high)).any()
        assert len(set(np.round(yaw, 1))) == 2
    else:
        assert len(set(np.round(yaw, 1))) == 3
        assert max(np.diff(np.unique(y))) < 2


def built(folder):
    rows = load(ROOT / "game/data/landmarks.json")["rows"]
    kinds = load(ROOT / "game/data/fronts.json")["kinds"]
    index = load(folder / "fronts/index.json")
    records = np.memmap(folder / "fronts/records.bin", "<f4", "r").reshape(-1, index["fields"])
    actual = load(folder / "points.json")
    assert actual == technopark.lights(rows, kinds, index, records)
    names = index["kinds"]
    cells = []
    for section in index["sections"]:
        start, count = section["strips"]
        cells.extend(a for a in records[start:start + count] if names[int(a[12])].startswith("techno "))
    for row in rows:
        if row["make"] == "points":
            markers = actual[row["id"]]
            registered(markers, cells, row, kinds, names)
            print(row["id"], len(markers))


if __name__ == "__main__":
    invented()
    if len(sys.argv) > 1:
        built(Path(sys.argv[1]))
    print("TECHNOPARK POINTS OK")

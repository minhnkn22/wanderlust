"""Replace bad elevation readings in the statewide grids with surveyed ones.

The global elevation tiles behind `src/assets/coastal.bin` and `ranges.bin`
hold a few broken cells, mostly along the shore: a 381 m "peak" in the sea by
San Simeon, a 337 m one off Gaviota. `readings/record.json` lists each replaced
cell with the old value and the USGS 3DEP height. The build reads only that.

    python3 readings.py --survey   # ask USGS again and rewrite the record
"""

import json
from pathlib import Path
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import numpy as np

RECORD = Path(__file__).resolve().parent / "readings/record.json"
SERVICE = (
    "https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/"
    "ImageServer/getSamples"
)
# USGS flattens the open sea to 0.9 m here, not to zero.
SEA = 1.0
SEA_BED = {"local": -4, "far": -8}
WATER = 8


def mend(name, grid, labels=None):
    """Write the recorded heights into a coast.TileGrid, and mark sea as sea."""
    for i, j, was, height in json.loads(RECORD.read_text())["cells"][name]:
        k = int(grid.lookup(np.int64(i), np.int64(j)))
        at = (k, j % grid.n, i % grid.n)
        if k < 0 or abs(grid.h[at] - was) > 0.01:
            raise ValueError(f"{name} {i},{j} is no longer {was}; survey again")
        if height <= SEA:
            height = SEA_BED[name]
            if labels is not None:
                labels[at] = WATER
        grid.h[at] = height


def ask(points):
    form = {
        "geometry": json.dumps({"points": points, "spatialReference": {"wkid": 4326}}),
        "geometryType": "esriGeometryMultipoint",
        "returnFirstValueOnly": "true",
        "f": "json",
    }
    request = urllib.request.Request(
        SERVICE,
        urllib.parse.urlencode(form).encode(),
        {"User-Agent": "Atum World terrain build"},
    )
    for left in (3, 2, 1, 0):
        try:
            with urllib.request.urlopen(request, timeout=60) as reply:
                samples = json.load(reply)["samples"]
            break
        except (urllib.error.URLError, TimeoutError, KeyError, ValueError):
            if not left:
                raise
            time.sleep(3)
    heights = {s["locationId"]: float(s["value"]) for s in samples}
    return [heights[i] for i in range(len(points))]


def save(record):
    """One place or cell to a line, so a change reads well in a diff."""
    head = {k: v for k, v in record.items() if k not in ("places", "cells")}
    rows = [json.dumps(head, indent=1)[:-2]]
    for name, group in (("places", record["places"]), *record["cells"].items()):
        lines = ",\n  ".join(json.dumps(row) for row in group)
        opening = ' "cells": {\n "local"' if name == "local" else f' "{name}"'
        rows.append(f"{opening}: [\n  {lines}\n ]")
    RECORD.write_text(",\n".join(rows) + "\n}}\n")


def survey():
    import coast
    from scipy.spatial import cKDTree

    record = json.loads(RECORD.read_text())
    record["cells"] = {"local": [], "far": []}
    RECORD.write_text(json.dumps(record))  # start from the untouched grids
    land, frame = coast.Land(), coast.Frame()
    road = np.asarray(coast.read(coast.SRC / "data/road.json")["points"])[:, :2]
    tree = cKDTree(road + np.column_stack(frame.shift(frame.dist)))
    for place in record["places"]:
        for name, grid in (("local", land.local), ("far", land.far)):
            reach = int(np.ceil(place["radius_m"] / grid.step))
            ci, cj = (round(v / grid.step) for v in place["centre"])
            j, i = np.mgrid[cj - reach : cj + reach + 1, ci - reach : ci + reach + 1]
            i, j = i.ravel(), j.ravel()
            k = grid.lookup(i, j)
            i, j, k = i[k >= 0], j[k >= 0], k[k >= 0]
            if not len(i):
                continue
            xz = np.column_stack((i, j)) * grid.step
            old = frame.dist[tree.query(xz)[1]]
            dx, dz = frame.shift(old)
            lon, lat = frame.gps(xz[:, 0] - dx, xz[:, 1] - dz, old)
            points = np.round(np.column_stack((lon, lat)), 6).tolist()
            found = []
            for n in range(0, len(points), 100):
                found += ask(points[n : n + 100])
            have = grid.h[k, j % grid.n, i % grid.n]
            # Two surveys of a steep bank differ by a few metres. Keep those.
            wrong = np.abs(have - np.maximum(found, 0)) > record["tolerance_m"]
            record["cells"][name] += [
                [int(a), int(b), float(c), round(d, 1)]
                for a, b, c, d in zip(
                    i[wrong], j[wrong], have[wrong], np.array(found)[wrong]
                )
            ]
            print(place["name"], name, len(i), "checked", int(wrong.sum()), "replaced")
    save(record)


if __name__ == "__main__" and sys.argv[1:] == ["--survey"]:
    survey()

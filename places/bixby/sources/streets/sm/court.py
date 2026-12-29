"""Run after plants.py place and homes.py. Use --check for a read-only check.

The small returns from the court sails and canopies also register as green
in the town's aerial survey. The measured courtyard already has plants from
the café photographs. Its own plants take precedence inside the walls.
"""
import argparse
import json
from pathlib import Path
import zlib

import numpy as np


DATA = Path(__file__).resolve().parents[3] / "game/data"


def covered(story, xz):
    """In town metres. Only the court, yard, and café, never the street outside."""
    venue = json.loads((story.parent / "venues/sm_bubueys.json").read_text())
    model = json.loads((story / "sm_bubueys/place.json").read_text())
    origin = (np.array(venue["at"]) + model["origin"])[[0, 2]]
    angle = model["yaw"]
    c, s = np.cos(angle), np.sin(angle)
    x, z = ((xz - origin) @ np.array([[c, s], [-s, c]])).T
    plan = model["plan"]
    shed = plan["shed"]
    return ((x >= plan["yard"]["edge"]) & (z >= plan["hall"]["wall"]) &
            (((x <= plan["court"]["to"]) & (z <= shed["near"])) |
             ((x <= shed["cafe"]) & (z <= shed["far"]))))


def trim(story, check=False):
    folder = story / "sm_plants"
    trees = folder / "trees.bin"
    book = json.loads(trees.with_suffix(".json").read_text())
    rows = np.frombuffer(zlib.decompress(trees.read_bytes()), "<f4").reshape(-1, 6)
    assert len(rows) == book["trees"]
    keep = ~covered(story, rows[:, :2])
    under = folder / "low.bin"
    low = json.loads(under.with_suffix(".json").read_text())
    data = bytearray(zlib.decompress(under.read_bytes()))
    r, c = low["rows"], low["columns"]
    raster = np.frombuffer(data, np.uint8, count=r * c).reshape(r, c)
    j, i = np.nonzero(raster)
    masked = covered(story, np.c_[i, j] * low["step"] + low["at"])
    print("Street plants in the court and yard:", int((~keep).sum()), "stems,", int(masked.sum()), "cells")
    if check:
        if not keep.all() or masked.any():
            raise SystemExit("Clear the independently furnished yard after growing the street plants")
        return
    if not keep.all():
        if "beds" in book:
            book["beds"] = int(keep[len(rows) - book["beds"]:].sum())
        rows = rows[keep]
        book.update(trees=len(rows), bytes=rows.nbytes)
        trees.write_bytes(zlib.compress(rows.tobytes(), 9))
        trees.with_suffix(".json").write_text(json.dumps(book))
    if masked.any():
        raster[j[masked], i[masked]] = 0
        under.write_bytes(zlib.compress(data, 9))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--data", type=Path, default=DATA)
    args = parser.parse_args()
    trim(args.data / "story", args.check)

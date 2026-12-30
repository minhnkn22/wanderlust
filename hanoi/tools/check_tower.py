"""Check the two counted faces against the packed walls seen by the game and the S1 study.

    python3 tools/check_tower.py [--frame /path/to/s102.png]
"""
import argparse
from pathlib import Path

import numpy as np

from check_bay import HERE, project, read, tones


def packed(folder):
    index = read(folder / "index.json")
    records = np.fromfile(folder / "records.bin", "<f4").reshape(-1, index["fields"])
    strips = np.concatenate([records[s["strips"][0]:sum(s["strips"])] for s in index["sections"]])
    return index, strips


def bays(index, strips, trace, bands, top, height, style):
    """Read the packed strips in the direction a surveyor counted the openings."""
    total = 0
    point = np.array(trace["from"])
    along = np.subtract(trace["to"], point)
    length = np.linalg.norm(along)
    along /= length
    out = np.array([-along[1], along[0]])
    rows = strips[np.linalg.norm(strips[:, [3, 11]] - point, axis=1) < length + .1]
    forward = rows[:, [0, 8]] @ along
    distance = (rows[:, [3, 11]] - point) @ along
    on_wall = ((np.abs((rows[:, [3, 11]] - point) @ out) < .02) & (np.abs(forward) > .9999)
               & (distance > -.02) & (distance < length + .02))
    for band in bands:
        openings = band.get("cells", trace["cells"])
        cells = [name for name, _ in openings]
        widths = np.array([w for _, w in openings], float)
        # The map coordinates in the wall file carry slightly more precision.
        widths *= length / sum(widths)
        match = on_wall & (np.abs(rows[:, 7] - top) < .025)
        selected = rows[match]
        if len(selected) != len(cells): raise ValueError(f"Expected {len(cells)} bays at {top:.2f} m")
        starts = distance[match] + np.where(forward[match] > 0, 0., -selected[:, 16])
        by = np.argsort(starts)
        if ([index["kinds"][int(k)].removesuffix(" of " + style) for k in selected[by, 12]] != cells or
                not np.allclose(selected[by, 16], widths, atol=.01) or
                not np.allclose(starts[by], np.r_[0, np.cumsum(widths)[:-1]], atol=.01)):
            raise ValueError("Wrong window sequence on the surveyed wall")
        if (any(index["palettes"][int(k)] != band["palette"] for k in selected[:, 13]) or
                not np.all(selected[:, 14] == band["floors"]) or not np.allclose(selected[:, 17], height, atol=.01)):
            raise ValueError("Wrong band of floors")
        total += len(selected) * band["floors"]
        top += float(selected[0, 17]) * band["floors"]
    return total, point, along, out, widths, cells, forward[on_wall]


def check(game, fronts=None):
    data = game / "data"
    source = read(HERE / "research/sapphire.json")
    tower, = [r for r in read(data / "landmarks.json")["rows"] if r.get("building") == source["building"]]
    index, strips = packed(fronts or data / "finish/fronts")
    marks = np.asarray(source["solve"]["marks"])
    frame = source["camera"], source["size"]
    difference = np.linalg.norm(project(*frame, marks[:, 2:]) - marks[:, :2], axis=1)
    if (difference > np.asarray(source["residual_px"]) + .08).any():
        raise ValueError("A storey or corner of the reference moved")
    total, numbers = 0, 0
    for trace in tower["traces"]:
        count, point, along, out, widths, cells, forward = bays(index, strips, trace, tower["bands"], 4.6, 3.27, "sapphire")
        total += count
        if "number" in trace:
            number = trace["number"]
            if number["top"] + "." + number["bottom"] != tower["id"].split(" ")[-1]:
                raise ValueError("Wrong tower number")
            if (number["along"] + number["width"] * .5 >= widths[0] or cells[0] != "s blank"
                    or number["along"] <= number["width"] * .5 or not np.all(forward > 0.)):
                raise ValueError("Number is on an opening or faces into the building")
            x, z = point + along * number["along"] + out * number["out"]
            miss = np.linalg.norm(project(*frame, [[x, number["level"], z]])[0] - source["number_px"])
            if miss > 6: raise ValueError(f"Tower number misses by {miss:.1f} pixels")
            numbers += 1
    if numbers != 1 or len(tower["traces"]) != 2 or total != 988: raise ValueError("Incomplete corner")
    print(f"PASS {total} cells, {len(marks)} landmarks, median {np.median(difference):.2f} px, tower number {miss:.2f} px")
    return source


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=HERE / "game")
    parser.add_argument("--frame", type=Path)
    parser.add_argument("--fronts", type=Path, help="A separate bake of the same walls")
    args = parser.parse_args()
    reference = check(args.game, args.fronts)
    if args.frame: tones(args.frame, reference)

"""The bluff beside the California Incline and the Pacific Coast Highway, out of the laser's points of 2023: what tools/streets/bank.py is told.

    python3 bluff.py ATUM WORK        # half a minute. WORK as in plants.py. Then tools.streets.build, and python3 -m tools.streets.bank bluff.json TOWN .../sm_bluff

Writes bluff.npz (bare ground every metre and NAIP 2022's colours, both public domain), bluff.json (rings and walls) and the same rings as `holes` into changes.json, so that the town leaves them empty.
Measured: the ground, where plants stand on it, where the slope begins and ends, the retaining wall to the right of the Incline (1.7 m) and the edge of its shelf to the left. The kerbs are those of trace_sea.py.
"""
import json
import sys
from pathlib import Path

import numpy as np
import shapely
from PIL import Image
from scipy import ndimage
from shapely.geometry import LineString, Polygon

HERE = Path(__file__).resolve().parent
ATUM, WORK = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
sys.path.insert(0, str(ATUM))
from kerb import survey
from tools.measuring import canopy
from tools.streets.town import Plane
from tools.streets.traced import Along

FRAME = json.loads((HERE / "ground.json").read_text())["frame"]
plane = Plane(FRAME["at"][1], FRAME["at"][0])
MEASURED = json.loads((HERE / "kerbs_sea.json").read_text())
EDGE = 9.2           # metres left of the middle where the shelf of the Incline ends
CORNER, WIDE, DEEP = np.array([-4750, -240]), 1010, 960


def raster():
    x, z, y = [], [], []
    for i in range(CORNER[0] // 128, (CORNER[0] + WIDE) // 128 + 1):
        for j in range(CORNER[1] // 128, (CORNER[1] + DEEP) // 128 + 1):
            if not (WORK / f"laser/{i}_{j}.npz").exists(): continue
            d = survey(WORK / f"laser/{i}_{j}.npz")
            k = d["kind"] == 2
            for into, v in ((x, "x"), (z, "z"), (y, "y")): into.append(np.asarray(d[v][k], "f8"))
    h = canopy.surface(np.concatenate(x), np.concatenate(z), np.concatenate(y), CORNER, 1.0, (DEEP, WIDE))
    known = np.isfinite(h)
    fill = h[tuple(ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True))]
    # What stands sheer stays so; bushes that were taken for ground go.
    return np.where(known, ndimage.median_filter(fill, 3), ndimage.gaussian_filter(fill, 2)), known


def colours():
    out = np.zeros((DEEP, WIDE, 3), "f4")
    for f in (WORK / "photo").glob("*.webp"):
        i, j = map(int, f.stem.split("_"))
        x, z = i * 64 - CORNER[0], j * 64 - CORNER[1]
        a, b, c, d = max(x, 0), max(z, 0), min(x + 64, WIDE), min(z + 64, DEEP)
        if a >= c or b >= d: continue
        out[b:d, a:c] = np.asarray(Image.open(f).convert("RGB").resize((64, 64), Image.BOX), "f4")[b - z:d - z, a - x:c - x]
    out = np.stack([ndimage.gaussian_filter(out[..., k], 1.6) for k in range(3)], -1) * [1.09, 1.0, 1.06]
    # An aerial photograph sees a cliff from its edge, through haze: of its own it keeps how light a place is and how green. What bare earth looks like there, buff and grey-brown, is common knowledge and no measurement.
    bright = np.clip((out.mean(-1) - 88) / 52, 0, 1)[..., None]
    with np.load(HERE / "shore/high.npz") as d:
        high, at = d["height"] * float(d["unit"]) > .4, np.rint(d["at"] - CORNER).astype(int)
    cover = np.zeros((DEEP, WIDE))
    a, b = np.maximum(at, 0), np.minimum(at + high.shape[::-1], (WIDE, DEEP))
    cover[a[1]:b[1], a[0]:b[0]] = high[a[1] - at[1]:b[1] - at[1], a[0] - at[0]:b[0] - at[0]]
    cover = ndimage.gaussian_filter(cover, 1.6)[..., None] * .8
    green = np.clip((out[..., 1] / np.maximum(out.sum(-1), 1) - .338) / .022, 0, 1)[..., None] * .75
    earth = np.array([112, 101, 83]) * (1 - bright) + np.array([201, 187, 158]) * bright
    # Where the laser saw plants, dry leaves lie under them, and from afar the plants themselves are not drawn.
    earth = earth * (1 - cover) + np.array([104, 101, 72]) * (.75 + .4 * bright) * cover
    return earth * (1 - green) + np.array([98, 104, 64]) * (.75 + .5 * bright) * green


def ends(h, line, s, side, first, most=70):
    """How far from the line the slope goes, a value for each s."""
    out = []
    o = np.arange(first, most, 1.0)
    for v in s:
        p = np.array([line.at([v], side * t)[0] for t in o])
        y = ndimage.map_coordinates(h, [p[:, 1] - CORNER[1], p[:, 0] - CORNER[0]], order=1, mode="nearest")
        steep = np.flatnonzero(abs(np.diff(ndimage.uniform_filter1d(y, 3))) > .3)
        out.append(o[steep[-1]] + 1 if len(steep) else first + 1)
    wide = ndimage.maximum_filter1d(np.array(out), max(1, round(16 / np.diff(s).mean())))
    return ndimage.gaussian_filter1d(wide, 2, mode="nearest") + 3


def side(row): return lambda s: np.interp(s, *zip(*row))


if __name__ == "__main__":
    h, known = raster()
    street = {k: Along([plane.metres(*p) for p in MEASURED["lines"][k]]) for k in ("incline", "pch")}
    down, coast = street["incline"], street["pch"]
    traced = {t["key"]: t["kerbs"] for t in json.loads((HERE / "traced.json").read_text())["streets"]}
    right = {k: side(traced[k]["right"]) for k in street}
    end = coast.length - 2
    # To the right: behind the wall of the Incline, round the corner, and along the Highway.
    a, b = np.arange(90, 478, 4.0), np.arange(84, end, 4.0)
    wall = down.at(a, right["incline"](a) - .5)
    corner = down.at([486, 494, 502, 510, 516], [-9.6, -10.6, -12.2, -14.8, -18.2])
    toe = coast.at(b, right["pch"](b) - 1.4)
    high = coast.at(b, -ends(h, coast, b, -1, 14))
    top = down.at(a, -ends(h, down, a, -1, 8))
    upper = Polygon(np.concatenate([wall, corner, toe, high[::-1]])).buffer(0).union(Polygon(np.concatenate([wall, corner[:1], top[::-1]])).buffer(0)).buffer(1).buffer(-1)
    # To the left: from the edge of the shelf down to the Highway's other half.
    c = np.arange(80, 468, 4.0)
    edge = down.at(c, EDGE)
    lower = Polygon(np.concatenate([edge, down.at(c, np.maximum(ends(h, down, c, 1, 11, 36) - 1.5, EDGE + 1.5))[::-1]])).buffer(0)
    big = lambda g: max(getattr(g, "geoms", [g]), key=lambda q: q.area)
    rings = [np.round(np.array(shapely.simplify(big(g), .15).exterior.coords), 2) for g in (upper, lower)]
    sheer = [np.round(wall, 2), np.round(edge, 2)]
    # Simplified rings and these lines have to be the same.
    grid = lambda p: shapely.snap(Polygon(p), shapely.union_all([LineString(l) for l in sheer]), .25)
    rings = [np.array(big(grid(r).buffer(0)).exterior.coords) for r in rings]
    # The points stand a metre or two apart and round the head of the retaining wall off. The ground behind it begins as high as it lies two metres on.
    gx, gz = np.meshgrid(CORNER[0] + .5 + np.arange(WIDE), CORNER[1] + .5 + np.arange(DEEP))
    behind = np.array([down.at([s], -(d - right["incline"](s)))[0] for s in np.arange(90, 478, .5) for d in (0., .5, 1., 1.5, 2.)])
    head = np.array([ndimage.map_coordinates(h, [[q[1] - CORNER[1] - .5], [q[0] - CORNER[0] - .5]], order=1)[0] for s in np.arange(90, 478, .5) for q in [down.at([s], right["incline"](s) - 2.8)[0]]])
    # No higher than the wall is there: 1.7 m over the lanes, by the points.
    lanes = np.array([ndimage.map_coordinates(h, [[q[1] - CORNER[1] - .5], [q[0] - CORNER[0] - .5]], order=1)[0] for s in np.arange(90, 478, .5) for q in [down.at([s], right["incline"](s) + 1.5)[0]]])
    lanes = ndimage.gaussian_filter1d(ndimage.median_filter(lanes, 25), 12)
    head = np.repeat(np.minimum(ndimage.gaussian_filter1d(ndimage.maximum_filter1d(head, 5), 4), lanes + 1.7), 5)
    fresh = np.full(h.shape, -np.inf)
    i, j = np.rint(behind[:, 0] - CORNER[0] - .5).astype(int), np.rint(behind[:, 1] - CORNER[1] - .5).astype(int)
    print("behind the wall it rises by up to", round(float((head - h[j, i]).max()), 1), "m")
    np.maximum.at(fresh, (j, i), head)
    h = np.where(np.isfinite(fresh), fresh, h)
    np.savez_compressed(HERE / "bluff.npz", height=np.rint(h * 100).astype("i2"), at=CORNER + .5, step=1.0, unit=.01, colour=colours().clip(0, 255).astype("u1"))
    plan = {"about": __doc__.split("\n")[0], "survey": "bluff.npz", "step": 1.5, "meets": 3.0, "wall": "#aaa498", "tones": ["#38381f", "#d6c29c"], "outline": [r.round(2).tolist() for r in rings], "sheer": [l.tolist() for l in sheer]}
    (HERE / "bluff.json").write_text(json.dumps(plan, separators=(",", ":")) + "\n")
    changes = json.loads((HERE / "changes.json").read_text())
    degrees = lambda p: [round(FRAME["at"][0] + p[0] / plane.east, 7), round(FRAME["at"][1] - p[1] / plane.north, 7)]
    changes["holes"] = changes["holes"][:1] + [[degrees(p) for p in r[:-1]] for r in rings]
    (HERE / "changes.json").write_text(json.dumps(changes, indent=1) + "\n")
    print("slopes of", [round(Polygon(r).area) for r in rings], "square metres,", round(float(known.mean()), 2), "of the raster measured")

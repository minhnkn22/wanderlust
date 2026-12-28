"""Gardens between the houses of a town and its streets: what of the open ground is lawn, planted or paved, with straight drives and paths, for streets/sheet.gdshader.

    from tools.streets import gardens
    town = gardens.Kinds(TOWN)                               # what tools/streets drew where
    plan = gardens.plan(town, houses, seen)                  # houses: what homes.draw told of each, seen: what a survey says of the ground
    gardens.write(FOLDER, plan)                              # yards.bin and yards.json

A photograph from the air tells a lawn from a bed and a bed from stone, half a metre at a time and only where no tree stands over it. What makes a front garden is drawn with a straight edge: the drive runs from the gate of a garage to the street, as
wide as the gate, the path from the door to the pavement, along the wall is a bed and before it a lawn, if the survey saw any there. So from each gate and each door a ray looks for asphalt, and what it crosses becomes the drive.

``seen``: a function (x, z) -> the share of lawn, bed and paved ground there, 0 to 1 in the last axis, all three 0 for bare earth.

Each section gets one picture of the distance to the edge of each of the three, a metre to either side: at a quarter of a metre a point that keeps the edge of a drive straight to a finger's breadth, which a picture of the ground itself would not.
"""
import io
import json
import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage

from .coloured import sheet

CELL = 0.25
REACH = 1.0          # metres that a picture knows to both sides of an edge
LAWN, BED, PAVED = 0, 1, 2


class Kinds:
    """Which finish the ground of a town has, a quarter of a metre a cell, from the triangles that are drawn. Sections are read as they are asked for."""

    def __init__(self, town):
        self.folder, self.plan = Path(town), json.loads((Path(town) / "town.json").read_text())
        self.names, self.size, self.has = self.plan["sheet"], float(self.plan["section"]), {}

    def section(self, i, j):
        if (i, j) not in self.has:
            n = round(self.size / CELL)
            out = np.full((n, n), -1, np.int16)
            file = self.folder / f"s_{i}_{j}.glb.bin"
            if file.is_file():
                at, kind = sheet(file, bool(self.plan.get("packed")))
                p = np.round((at - [i * self.size, j * self.size]) / CELL * 16).astype(np.int32)
                order = np.argsort([self.names[k] != "ground" for k in range(len(self.names))])
                for k in order:
                    for t in p[kind == k]: cv2.fillConvexPoly(out_ := out, t, int(k), shift=4)
            self.has[i, j] = out
        return self.has[i, j]

    def __call__(self, x, z):
        """The finishes at places, "" where nothing is drawn."""
        x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float))
        out = np.full(x.shape, -1)
        i, j = np.floor(x / self.size).astype(int), np.floor(z / self.size).astype(int)
        for a, b in {*zip(i.ravel(), j.ravel())}:
            m = (i == a) & (j == b)
            s = self.section(a, b)
            out[m] = s[np.clip(((z[m] - b * self.size) / CELL).astype(int), 0, len(s) - 1), np.clip(((x[m] - a * self.size) / CELL).astype(int), 0, len(s) - 1)]
        return np.array([*self.names, ""])[out]


ROADS = ("road", "concrete_road")
WALKS = ("pavement", "path")


def ray(kinds, at, way, most=26.0, step=0.125, walls=()):
    """How far it is along a line to the pavement and to the asphalt: (metres or None, metres or None)."""
    t = np.arange(0.0, most, step)
    p = np.asarray(at) + t[:, None] * np.asarray(way)
    what = kinds(p[:, 0], p[:, 1])
    walk, road = np.isin(what, WALKS + ("kerb",)), np.isin(what, ROADS)
    return (float(t[walk.argmax()]) if walk.any() else None), (float(t[road.argmax()]) if road.any() else None)


def strip(at, way, long, wide, back=0.6):
    """The corners of a rectangle that begins `back` metres behind a place."""
    at, way = np.asarray(at, float), np.asarray(way, float)
    side = np.array([-way[1], way[0]]) * wide / 2
    a, b = at - way * back, at + way * long
    return np.array([a - side, b - side, b + side, a + side])


def crossed(ring, shapes):
    import shapely
    from shapely.geometry import Polygon
    p = Polygon(ring)
    return any(p.intersects(s) for s in shapes)


def verges(zone, half, seen=None, gx=None, gz=None, most=1.7, walk=1.25, least=2.2):
    """The planted strip between a kerb and those who walk: (mask, kinds there) for a picture of finishes. It lies where a pavement is `least` metres wide or more, leaves `walk` metres to walk on, and ends before a crossing.
    `seen`: a function (x, z) -> the share of lawn, bed and paved ground in that strip."""
    walked = zone == "pavement"
    if not walked.any(): return np.zeros(zone.shape, bool), None
    ground = (zone == "ground") | (zone == "")
    street = ~walked & ~ground
    if not street.any() or not ground.any(): return np.zeros(zone.shape, bool), None
    kerb, back = ndimage.distance_transform_edt(~street) * half, ndimage.distance_transform_edt(~ground) * half
    wide = ndimage.gaussian_filter(kerb + back, 0.5 / half)
    into = np.minimum(kerb - 0.1, np.clip(wide - walk, 0, most) - kerb)
    crossing = np.char.startswith(zone, "zebra")
    if crossing.any(): into = np.minimum(into, ndimage.distance_transform_edt(~crossing) * half - 2.4)
    mask = (ndimage.gaussian_filter(np.where(walked, into, np.minimum(into, 0)), 0.2 / half) > 0) & walked & (wide > least)
    if seen is None: return mask, np.zeros(zone.shape, int)
    s = np.asarray(seen(gx, gz), float)
    return mask, np.where(s.max(-1) > 0, s.argmax(-1), BED)


def plan(kinds, houses, seen, bed=0.9, verge=None, trees=(), barriers=()):
    """{"sections": {(i, j): h x w x 3 of 0 or 1 at CELL / 2}, "drives": [...], "paths": [...], "aprons": [...], "strips": [x, z] of every place where a bed lies beside a kerb}. A house is {"outline": rings, "gates", "doors"} as tools/houses/homes.py tells of it, and may have `lawn`, False
    for a front garden without one. `verge`: like `seen`, for the strip between the kerb and the pavement; without it pavements are stone from kerb to garden. `trees`: [x, z] of trunks: where such
    a strip is paved, each has a bed of its own.
    `barriers`: shapely shapes of hedges and garden walls."""
    import shapely
    from shapely.geometry import Polygon
    solid = [Polygon(r).buffer(-0.3) for h in houses for r in h["outline"]]
    drives, paths, aprons, fronts = [], [], [], []
    grown = shapely.STRtree(list(barriers))
    # Nobody drives through a hedge or a garden wall, or walks through one. What was laid through it is left out: the survey saw the hedge, and the gate behind it is a guess.
    def free(at, way, long, *wides):
        """The broadest of these strips that no barrier touches, or None: (its corners as they are drawn, how wide)."""
        for wide in wides:
            ring = strip(at, way, long, wide)
            if not len(barriers) or not len(grown.query(Polygon(ring), predicate="intersects")): return ring, wide
        return None, 0
    for h in houses:
        for x, z, ox, oz, wide, y in h["gates"]:
            walk, road = ray(kinds, (x + ox * 0.5, z + oz * 0.5), (ox, oz))
            if road is None: continue
            # A little broader than the gate, or a little narrower between two hedges.
            ring, broad = free((x, z), (ox, oz), road + 0.5, wide + 0.5, wide, wide * 0.9)
            if ring is None or crossed(strip((x, z), (ox, oz), road + 0.5, wide * 0.6, back=-0.8), solid): continue
            drives.append(ring)
            if walk is not None or road > 1.2: aprons.append({"at": [x + ox * (road + 0.5), z + oz * (road + 0.5)], "way": [ox, oz], "wide": broad})
        for x, z, ox, oz, wide, y in h["doors"]:
            walk, road = ray(kinds, (x, z), (ox, oz))
            to = walk if walk is not None else road
            if to is None or to > 24: continue
            fronts.append((h, np.array([ox, oz]), to))
            ring, _ = free((x, z), (ox, oz), to + 0.3, 1.15, 1.0)
            if ring is None or crossed(strip((x, z), (ox, oz), to, 0.8, back=-0.4), solid): continue
            paths.append(ring)
            # Whoever gets out of a car at the kerb walks over the grass on a slab or two.
            if verge is not None and walk is not None and road is not None and road - walk < 6:
                ring, _ = free((x + ox * walk, z + oz * walk), (ox, oz), road - walk + 0.2, 1.3, 1.0)
                if ring is not None: paths.append(ring)
    half = CELL / 2
    n = round(kinds.size / half)
    sections, beds = {}, []
    every = {(math.floor(x / kinds.size), math.floor(z / kinds.size)) for h in houses for r in h["outline"] for x, z in r}
    every = {(i + a, j + b) for i, j in every for a in (-1, 0, 1) for b in (-1, 0, 1) if (kinds.folder / f"s_{i + a}_{j + b}.glb.bin").is_file()}

    def fill(mask, ring, at): cv2.fillPoly(mask, [np.round((np.asarray(ring) - at) / half * 16).astype(np.int32)], 1, lineType=cv2.LINE_8, shift=4)
    for i, j in sorted(every):
        at = np.array([i, j]) * kinds.size
        # A little of the neighbours, so that no edge ends at a seam.
        pad = round((REACH if verge is None else 6.0) / half) + 4
        gx, gz = np.meshgrid(at[0] + (np.arange(-pad, n + pad) + 0.5) * half, at[1] + (np.arange(-pad, n + pad) + 0.5) * half)
        s = np.asarray(seen(gx, gz), float)
        kind = np.where(s.max(-1) > 0.5, s.argmax(-1), 3)
        base = at - pad * half
        wall, stone = np.zeros(gx.shape, np.uint8), np.zeros(gx.shape, np.uint8)
        for h in houses:
            for r in h["outline"]:
                if np.abs(np.mean(r, 0) - at - kinds.size / 2).max() < kinds.size: fill(wall, r, base)
        for ring in (*drives, *paths):
            if np.abs(ring.mean(0) - at - kinds.size / 2).max() < kinds.size: fill(stone, ring, base)
        # The front gardens: from the wall to the pavement, a lawn where the survey saw one or could not see.
        for h, way, to in fronts:
            ring = max(h["outline"], key=len)
            if np.abs(np.mean(ring, 0) - at - kinds.size / 2).max() > kinds.size: continue
            p = np.asarray(ring) @ np.c_[way, [-way[1], way[0]]]
            own = (gx * way[0] + gz * way[1], -gx * way[1] + gz * way[0])
            m = (own[0] > p[:, 0].max() - 5) & (own[0] < p[:, 0].max() + to + 1.5) & (own[1] > p[:, 1].min() - 0.8) & (own[1] < p[:, 1].max() + 0.8)
            told = kind[m]
            if len(told) == 0: continue
            green = (told == LAWN).mean() > 0.12 if h.get("lawn") is None else h["lawn"]
            # What stands high and green stays a bed; scraps of the rest become one garden.
            kind[m & (kind != BED)] = LAWN if green else BED
        far = ndimage.distance_transform_edt(wall == 0) * half
        kind[(far < bed) & (kind == LAWN)] = BED
        kind[stone > 0] = PAVED
        kind[(kind == PAVED) & (stone == 0)] = np.where(ndimage.median_filter((kind == PAVED).astype(np.uint8), 7) > 0, PAVED, 3)[(kind == PAVED) & (stone == 0)]
        if verge is not None:
            zone = kinds(gx, gz)
            strips, what = verges(zone, half, verge, gx, gz)
            if strips.any():
                for x, z in trees:
                    if abs(x - at[0] - kinds.size / 2) < kinds.size and abs(z - at[1] - kinds.size / 2) < kinds.size: what = np.where((what == PAVED) & (np.hypot(gx - x, gz - z) < 1.05), BED, what)
            open_ = (zone == "ground") | (zone == "")
            inner = np.zeros(zone.shape, bool)
            inner[pad:-pad, pad:-pad] = ndimage.binary_erosion(strips & (what == BED) & (stone == 0), iterations=2)[pad:-pad, pad:-pad]
            beds.append(np.c_[gx[inner], gz[inner]])
            # What grows beside a pavement hangs over it by a hand's breadth, and the rest of the pavement has nothing on it.
            far, near = ndimage.distance_transform_edt(~open_, return_indices=True)
            kind = np.where(open_, kind, np.where((far * half < 0.2) & (stone == 0) & (zone == "pavement"), kind[tuple(near)], np.where(strips & (stone == 0), what, 4)))
        out = np.zeros((n // 2, n // 2, 3), np.uint8)
        for k in range(3):
            m = kind == k
            d = (np.where(m, ndimage.distance_transform_edt(m) - 0.5, 0.5 - ndimage.distance_transform_edt(~m)) if m.any() else np.full(m.shape, -99.0)) * half
            d = d[pad:-pad, pad:-pad].reshape(n // 2, 2, n // 2, 2).mean((1, 3))
            out[..., k] = np.round(np.clip(0.5 + d / (2 * REACH), 0, 1) * 255)
        sections[i, j] = out
    return {"sections": sections, "drives": drives, "paths": paths, "aprons": aprons, "strips": np.concatenate(beds) if beds else np.zeros((0, 2))}


def write(folder, plan, size=64.0, quality=88):
    """yards.bin, one WebP after another, and yards.json: {"version", "section", "pixels", "reach", "sections": {id: [from, bytes]}}."""
    data, rows = bytearray(), {}
    for (i, j), a in sorted(plan["sections"].items()):
        if a.max() == 0: continue
        f = io.BytesIO()
        Image.fromarray(a).save(f, "WEBP", quality=quality, method=6)
        rows[f"s_{i}_{j}"] = [len(data), f.tell()]
        data += f.getvalue()
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "yards.bin").write_bytes(data)
    (folder / "yards.json").write_text(json.dumps({"version": 1, "section": size, "pixels": round(size / CELL), "reach": REACH, "sections": rows}, separators=(",", ":")) + "\n")
    return len(data)


def apron(mesh, finish, one, height, kerb, foot=None, steep=0.45):
    """The lowered kerb at the end of a drive: a slab that comes down from the pavement to the road, with a wing at each side. `kerb` is how high the pavement lies over the asphalt."""
    at, way, wide = np.asarray(one["at"], float), np.asarray(one["way"], float), one["wide"]
    side = np.array([-way[1], way[0]])
    rows = []
    for out, drop in ((-1.25, 0.012), (-0.35, 0.012 - kerb * 0.35), (0.16, 0.022 - kerb)):
        row = []
        for t, wing in ((-wide / 2 - 0.9, True), (-wide / 2, False), (wide / 2, False), (wide / 2 + 0.9, True)):
            p = at + way * out + side * t
            row.append([p[0], float(height(p[0], p[1])) + (0.012 if wing and out < 0.1 else drop), p[1]])
        rows.append(row)
    p = np.array(rows)
    uv = np.stack(np.meshgrid([-wide / 2 - 0.9, -wide / 2, wide / 2, wide / 2 + 0.9], [0, 0.9, 1.4]), -1)
    mesh.grid(finish, p, uv, (0, 1, 0))

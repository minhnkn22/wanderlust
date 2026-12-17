"""Sample OpenFreeMap crop polygons and USGS colour at the route's ground cells.
Run in geodata after edges.py and colour.py. Uses only cached data.
"""

import json, math, zlib
from collections import Counter, defaultdict
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from PIL import Image
import shapely as sh
from alignment import xy, dist, line, pixels, corridor
from get import get

base = Path("../src")
meta = json.loads((base / "data/coastal.json").read_text())
size = 160
radius = 300
tile_tree = cKDTree(np.stack(pixels(xy[:, 0], xy[:, 1], 14), axis=1) + 0.5)
coast = np.asarray(Image.open(base / "assets/coastal.webp"))
lookup = {tuple(pair): i for i, pair in enumerate(meta["cells"])}
cells = defaultdict(list)
plots = []
occupied = {}
sources = []
counts = Counter()
near = line.buffer(radius, quad_segs=2)
away = line.buffer(19, quad_segs=4)
# Exclude mapped building rectangles. Missing detailed sectors have their own
# renderers, excluded by the runtime caller.
bounds = []
for key in json.loads((base / "data/sectorKeys.json").read_text()):
    for x, z, w, d, a, *_ in json.loads(
        Path("../public/geo/" + str(key) + ".json").read_text()
    ):
        c, s = math.cos(a), math.sin(a)
        bounds.append(
            sh.Polygon(
                [
                    (
                        x + (w * 0.5 + 2) * i * c + (d * 0.5 + 2) * j * s,
                        z - (w * 0.5 + 2) * i * s + (d * 0.5 + 2) * j * c,
                    )
                    for i, j in [(1, 1), (1, -1), (-1, -1), (-1, 1)]
                ]
            )
        )
buildings = sh.STRtree(bounds)
types = {"farmland": 0, "farm": 0, "orchard": 1, "vineyard": 2}


def tint(x, z):
    tile = meta["size"]
    i, j = math.floor(x / tile), math.floor(z / tile)
    k = lookup.get((i, j))
    if k is None:
        return None
    n = meta["colourSamples"]
    stride = n + 1
    cx = k % meta["columns"] * stride + round((x / tile - i) * n)
    cz = k // meta["columns"] * stride + round((z / tile - j) * n)
    return coast[cz, cx]


def parts(geom):
    for piece in sh.get_parts(geom):
        if piece.geom_type == "Polygon" and piece.area > 120:
            yield piece


def field(shape, kind):
    x0, z0, x1, z1 = shape.bounds
    if max(x1 - x0, z1 - z0) < 14:
        return
    # Use long dimension of mapped parcel as row bearing before road crop.
    rect = shape.minimum_rotated_rectangle
    edges = np.diff(np.asarray(rect.exterior.coords), axis=0)
    v = max(edges, key=lambda row: math.hypot(*row))
    alpha = math.atan2(v[1], v[0]) % math.pi
    crop = sh.difference(sh.intersection(shape, near), away)
    if crop.is_empty or crop.area < 320:
        return
    collision = buildings.query(crop, predicate="intersects")
    if len(collision):
        crop = sh.difference(crop, sh.union_all([bounds[k] for k in collision]))
    for parcel in parts(crop):
        p = parcel.representative_point()
        station = round(line.project(p))
        idx = len(plots)
        retained = False
        x, z, u, v = parcel.bounds
        for i in range(math.floor(x / size), math.floor(u / size) + 1):
            for j in range(math.floor(z / size), math.floor(v / size) + 1):
                xx, zz = i * size, j * size
                tile = sh.box(xx, zz, xx + size, zz + size)
                clipped = sh.intersection(tile, parcel)
                if (i, j) in occupied:
                    clipped = sh.difference(clipped, occupied[i, j])
                for part in parts(clipped):
                    retained = True
                    occupied[i, j] = (
                        sh.union(occupied[i, j], part) if (i, j) in occupied else part
                    )
                    rings = []
                    for ring in [part.exterior, *part.interiors]:
                        points = np.asarray(ring.coords)[:-1]
                        rings.append(
                            np.rint((points - [xx, zz]) * 4)
                            .astype(int)
                            .ravel()
                            .tolist()
                        )
                    # A few ortho observations in the actual clipped area.
                    shades = []
                    for a in range(12, size, 28):
                        for b in range(12, size, 28):
                            if sh.contains_xy(part, xx + a, zz + b):
                                q = tint(xx + a, zz + b)
                                if q is not None:
                                    shades.append(q)
                    if shades:
                        rgb = np.median(shades, axis=0).astype(int).tolist()
                    else:
                        rgb = [105, 100, 77]
                    cells[f"{i}:{j}"].append([idx, rgb, rings])
        if retained:
            plots.append([station, round(alpha, 4), kind])
            counts[kind] += 1


def scan(i, j, z):
    assert Path(f"{i}-{j}.pbf").exists()
    data = get(i, j)
    anchor = xy[tile_tree.query([i * 256 + 128, j * 256 + 128])[1]]
    tx, ty = pixels(*anchor[:2], 14)
    scale = 40075017 * math.cos(math.radians(anchor[3])) / 2**26
    offset = anchor[:2] + (np.array([i, j]) * 256 - [tx + 0.5, ty + 0.5]) * scale * 16
    clip = sh.box(0, 0, 4096, 4096)
    for f in data.get("landcover", {}).get("features", []):
        if f["properties"].get("class") != "farmland":
            continue
        kind = f["properties"].get("subclass")
        if kind not in types:
            continue
        g = sh.geometry.shape(f["geometry"])
        if not g.is_valid:
            g = g.buffer(0)
        for piece in parts(sh.intersection(g, clip)):
            sources.append(
                (sh.transform(piece, lambda xy: offset + xy * scale), types[kind])
            )


for n, t in enumerate(corridor(14, 0.184)):
    scan(*t)
    if n % 100 == 0:
        print(n, counts, flush=True)
# Specific orchard/vineyard polygons take priority over enclosing farmland.
for shape, kind in sorted(sources, key=lambda item: (-item[1], item[0].area)):
    field(shape, kind)
out = {"version": 1, "size": size, "plots": plots, "cells": cells}
blob = zlib.compress(json.dumps(out, separators=(",", ":")).encode(), 9)
(base / "assets/cropland.bin").write_bytes(blob)
print(len(plots), len(cells), counts, len(blob))
for k in {1, 2}:
    print(k, [s for s, angle, kind in plots if kind == k][:25])

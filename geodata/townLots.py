"""Bake road corridor lot rings from pinned GlobalMLBuildingFootprints tiles."""

import argparse
from collections import Counter
import gzip
import hashlib
import json
import math
from pathlib import Path
import subprocess

import numpy as np
from shapely import contains_xy
from shapely.geometry import LineString, Polygon, box
from shapely.geometry.polygon import orient
from shapely.affinity import translate
from shapely.strtree import STRtree

ROOT = Path(__file__).resolve().parent.parent
# Reuse the same registered geographic polyline as the in-game comparison.
# Keep x,z in the original game frame rather than applying registration twice.
ROUTE = """
import {registeredRoute} from './lab/registeredRoute.mjs'
import {registrationAt} from './src/routePosition.js'
import data from './src/data/registration.json' with {type:'json'}
console.log(JSON.stringify(registeredRoute().map(([x,z,s,lat,lon])=>{
  const [dx,dz]=registrationAt(data.offsets,s)
  return [x-dx,z-dz,s,lat,lon]
})))
"""


def quadkey(lon, lat, zoom=9):
    i = int((lon + 180) / 360 * (1 << zoom))
    j = int((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * (1 << zoom))
    return "".join(str((i >> k & 1) + 2 * (j >> k & 1)) for k in reversed(range(zoom)))


def fetch(folder, key, info):
    target = folder / (key + ".gz")
    if not target.exists():
        tmp = target.with_suffix(".tmp")
        subprocess.run(
            [
                "curl",
                "-fsSL",
                "--max-time",
                "120",
                "--retry",
                "2",
                info["url"],
                "-o",
                tmp,
            ],
            check=True,
        )
        tmp.replace(target)
    h = hashlib.sha256()
    with target.open("rb") as f:
        while part := f.read(1 << 20):
            h.update(part)
    if h.hexdigest() != info["sha256"]:
        raise ValueError(f"Wrong edition of {key}, check download against manifest")
    return target


def outer_ring(shape):
    """Keep usable exterior edges. Reject tiny spurs and invalid simplifications."""
    coords = list(shape.exterior.coords)[:-1]
    while len(coords) > 3:
        length, i = min((math.dist(p, coords[i - 1]), i) for i, p in enumerate(coords))
        if length >= 1.04:
            break
        candidates = []
        for index in (i, (i - 1) % len(coords)):
            test = coords[:index] + coords[index + 1 :]
            face = Polygon(test)
            if face.is_valid:
                candidates.append((abs(face.area - shape.area), test))
        if not candidates:
            return None
        coords = min(candidates)[1]
    result = Polygon(coords)
    if result.area < 35 or abs(result.area - shape.area) > shape.area * 0.06:
        return None
    if result.area / result.length < 0.84:
        return None
    result = orient(result, sign=1)
    return result


class Window:
    def __init__(self, region, route, half, radius):
        self.id, self.center = region["id"], region["station"]
        self.half, self.radius = half, radius
        s = route[:, 2]
        self.lat = np.interp(self.center, s, route[:, 3])
        self.lon = np.interp(self.center, s, route[:, 4])
        self.scale = 111320 * math.cos(math.radians(self.lat))
        ext = half + radius + 250
        lo = max(0, s.searchsorted(self.center - ext) - 1)
        hi = s.searchsorted(self.center + ext) + 1
        self.rows = route[lo:hi]
        loc = np.array([self.xy(lon, lat) for lat, lon in self.rows[:, 3:]])
        self.dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(loc, axis=0), axis=1))]
        self.line = LineString(loc)
        # Check all touched tiles including a buffer for roofs that straddle a tile.
        px, py = radius + 220, radius + 220
        minx, miny, maxx, maxy = self.line.bounds
        self.bbox = box(minx - px, miny - py, maxx + px, maxy + py)
        self.bounds = (
            self.lon + (minx - px) / self.scale,
            self.lat - (maxy + py) / 110980,
            self.lon + (maxx + px) / self.scale,
            self.lat - (miny - py) / 110980,
        )
        self.tiles = {
            quadkey(self.lon + x / self.scale, self.lat - y / 110980)
            for x, y in self.bbox.exterior.coords
        }

    def xy(self, lon, lat):
        return ((lon - self.lon) * self.scale, (self.lat - lat) * 110980)

    def lot(self, coords, properties, key):
        if not contains_xy(self.bbox, *self.xy(*coords[0])):
            return
        shape = Polygon([self.xy(lon, lat) for lon, lat in coords])
        if not shape.is_valid or shape.area < 35:
            return
        c = shape.centroid
        d = self.line.project(c)
        anchor = self.line.interpolate(d)
        if anchor.distance(c) > self.radius:
            return
        a, b, s = [np.interp(d, self.dist, self.rows[:, k]) for k in range(3)]
        if abs(s - self.center) > self.half:
            return
        result = outer_ring(shape)
        if not result:
            return
        c = result.centroid
        x, z = round(a + c.x - anchor.x, 2), round(b + c.y - anchor.y, 2)
        ring = [
            [round(u - c.x, 2), round(v - c.y, 2)]
            for u, v in list(result.exterior.coords)[:-1]
        ]
        rounded = Polygon(ring)
        if not rounded.is_valid or any(
            math.dist(p, ring[i - 1]) < 1 for i, p in enumerate(ring)
        ):
            return
        hi = properties.get("height")
        height = round(hi, 2) if hi and hi > 0 else None
        row = dict(
            id=key, town=self.id, x=x, z=z, s=round(s, 2), ring=ring, height=height
        )
        return row, translate(rounded, xoff=x, yoff=z)


def compile_pack(manifest, folder):
    route = np.asarray(
        json.loads(
            subprocess.check_output(
                ["node", "--input-type=module", "-e", ROUTE], cwd=ROOT
            )
        )
    )
    windows = [
        Window(row, route, manifest["halfLength"], manifest["radius"])
        for row in manifest["regions"]
    ]
    if len({w.id for w in windows}) != len(windows):
        raise ValueError("Repeated window ID")
    records = {}
    for tile in sorted(set().union(*(w.tiles for w in windows))):
        filename = fetch(folder, tile, manifest["files"][tile])
        local = [w for w in windows if tile in w.tiles]
        with gzip.open(filename, "rb") as f:
            for line in f:
                feature = json.loads(line)
                geometry = feature["geometry"]
                if geometry["type"] != "Polygon" or not geometry["coordinates"]:
                    continue
                coords = geometry["coordinates"][0]
                for area in local:
                    lo, la = coords[0]
                    left, bottom, right, top = area.bounds
                    if lo < left or lo > right or la < bottom or la > top:
                        continue
                    key = "ms-" + hashlib.sha256(line).hexdigest()[:14]
                    pair = area.lot(coords, feature["properties"], key)
                    if pair:
                        if key in records:
                            raise ValueError("Overlapping windows or duplicate ID")
                        records[key] = pair
        print(tile, len(records), flush=True)
    rows = sorted(records.values(), key=lambda v: (-v[1].area, v[0]["id"]))
    index = STRtree([p for _, p in rows])
    chosen = set()
    for n, (lot, shape) in enumerate(rows):
        if not any(
            i in chosen and rows[i][1].intersection(shape).area > 0.05
            for i in index.query(shape)
        ):
            chosen.add(n)
    lots = sorted([rows[i][0] for i in chosen], key=lambda x: (x["s"], x["id"]))
    counts = Counter(lot["town"] for lot in lots)
    if any(not counts[w.id] for w in windows):
        raise ValueError("Empty town")
    print(counts, "overlaps removed", len(records) - len(lots))
    return dict(version=1, lots=lots)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "folder", type=Path, help="External cache of pinned input files"
    )
    parser.add_argument(
        "--manifest", type=Path, default=Path(__file__).with_suffix(".json")
    )
    parser.add_argument("--output", type=Path, default=ROOT / "src/data/townLots.json")
    args = parser.parse_args()
    args.folder.mkdir(exist_ok=True, parents=True)
    manifest = json.loads(args.manifest.read_text())
    if manifest["version"] != 1:
        raise ValueError("Unknown source manifest")
    pack = compile_pack(manifest, args.folder)
    args.output.write_text(json.dumps(pack, separators=(",", ":")) + "\n")

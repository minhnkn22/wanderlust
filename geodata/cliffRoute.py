"""Extract a directed street drive and its open shoreline from OpenFreeMap tiles.

Run from geodata. Coordinates and data terms in lab/cliffSurvey.md.
"""

from functools import lru_cache
from pathlib import Path
import json
from math import atan2, ceil
import subprocess
import sys

import numpy as np
from PIL import Image
from pyproj import Transformer
from scipy.ndimage import gaussian_filter1d

from shapely.affinity import translate
from shapely.geometry import box, shape, Point, LineString
from shapely.ops import substring, unary_union, nearest_points
from shapely import get_parts

from get import get

# Shared with the main Santa Cruz walk in cruzWaterfront.json.
BASE = (2638, 6379)
SIZE = 4096
ANCHOR = (233, -345)
SCALE = 0.477148585
TILES = ((2638, 6379), (2637, 6379), (2637, 6380), (2636, 6380), (2636, 6379))
tile = lru_cache(None)(get)


def metres(p):
    return [round((n - a) * SCALE, 2) for n, a in zip(p, ANCHOR)]


def parts(t, layer, *, crop=False, **attrs):
    """Convert unprojected tile coordinates to a common east/south grid."""
    extent = box(0, 0, SIZE, SIZE)
    dx, dz = [SIZE * (n - b) for n, b in zip(t, BASE)]
    for row in tile(*t)[layer]["features"]:
        p = row["properties"]
        if all(p.get(k) == v for k, v in attrs.items()):
            feature = shape(row["geometry"])
            if crop:
                feature = feature.intersection(extent)
            for part in getattr(feature, "geoms", [feature]):
                if not part.is_empty:
                    yield translate(part, dx, dz), p


def drive():
    def lane(t, name, kind, start):
        candidates = parts(t, "transportation_name", name=name, **{"class": kind})
        candidates = [
            list(g.coords)
            for g, _ in candidates
            if g.coords[0] == start and g.coords[-1] != (2035, 1136)
        ]
        if len(candidates) != 1:
            raise ValueError((name, start))
        return candidates[0]

    # Follow the outbound half of the Beach St fork. Shared interior vertices
    # in the tile gutters avoid introducing joins at an arbitrary tile edge.
    name = "West Cliff Drive"
    beach = lane(BASE, "Beach Street", "secondary", (2253, 1071))
    a = lane(BASE, name, "secondary", (2026, 1203))
    b = lane(BASE, name, "secondary", (2040, 1231))
    c = lane(BASE, name, "tertiary", (1975, 1443))
    d = lane(TILES[1], name, "tertiary", (128, 3501))
    e = lane(TILES[2], name, "tertiary", (-1710, 3968))
    road = [(2165, 1109)] + beach[2:] + a[1:] + b[2:] + c[1:]
    for segment in [d, e]:
        shared = next(p for p in segment if p in road)
        road = road[: road.index(shared)] + segment[segment.index(shared) :]
    return LineString(road)


def shoreline():
    surfaces = [
        g for t in TILES for g, _ in parts(t, "water", crop=True, **{"class": "ocean"})
    ]
    coast = LineString(unary_union(surfaces).exterior.coords)
    start, end = Point(2528, 1226), Point(-5095, 4304)
    shore = substring(coast, coast.project(start), coast.project(end))
    # The generalized ocean shape connects the arch to the mainland along
    # a narrow isthmus. Separate the sea stack using the measured cliff ring.
    return LineString(
        [(x, z) for x, z in shore.coords if not (-4040 < x < -3962 and z > 4191)]
    )


def crossings(road):
    """Map named side streets. Merge divided approaches at one mouth."""
    cuts = {}
    for t in TILES[:3]:
        for line, p in parts(t, "transportation_name"):
            name = p.get("name")
            if p.get("class") not in {"minor", "secondary", "tertiary"} or not name:
                continue
            if name in {"West Cliff Drive", "Beach Street"} or line.distance(road) > 3:
                continue
            q, r = nearest_points(road, line)
            s = line.project(r)
            arms = [
                line.interpolate(s + h) for h in [-44, 44] if 0 <= s + h <= line.length
            ]
            if not arms or name in cuts:
                continue
            x, z = metres(q.coords[0])
            # Three.js yaw from -Z. The arms of a divided road are averaged.
            angle = atan2(sum(q.x - a.x for a in arms), sum(q.y - a.y for a in arms))
            cuts[name] = (
                road.project(q),
                dict(x=x, z=z, name=name, angle=round(angle, 5)),
            )
    return [c for _, c in sorted(cuts.values(), key=lambda p: (p[0], p[1]["name"]))]


def beaches(coast):
    """Merge beach fragments across tiles. Return rings without duplicate ends."""
    sand = unary_union(
        [
            g
            for t in TILES
            for g, _ in parts(t, "landcover", crop=True, subclass="beach")
        ]
    )
    pieces = [
        g
        for g in get_parts(sand)
        if g.area * SCALE * SCALE > 100 and g.distance(coast) < 20
    ]
    return [
        list(map(metres, g.simplify(1).exterior.coords[:-1]))
        for g in sorted(pieces, key=lambda g: coast.project(g.centroid))
    ]


def approach():
    """Walk California south from Laurel and connect east on Bay."""
    name = "California Street"
    north, south = [
        next(g for g, _ in parts(t, "transportation_name", name=name))
        for t in [(2638, 6378), BASE]
    ]
    way = list(north.coords)[north.coords[:].index(ANCHOR) :: -1][:-1]
    way += list(south.coords)[-2::-1]
    bay = next(g for g, _ in parts(BASE, "transportation_name", name="Bay Street"))
    way += list(bay.coords)[-4::-1]
    return LineString(way)


def elevation_source(cache):
    """Read small windows from public one-metre Santa Cruz County elevation rasters."""
    cache.mkdir(parents=True, exist_ok=True)
    extents = [
        ("410", 410, 583600, 4091400, 587000, 4090000),
        ("409", 409, 583600, 4090000, 587000, 4089400),
        ("approach", 410, 585700, 4092100, 586200, 4091400),
    ]
    dem = np.full((2700, 3400), np.nan, dtype=np.float32)
    for label, row, left, top, right, bottom in extents:
        source = (
            "https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/"
            f"CA_SantaCruzCounty_2020_A20/TIFF/USGS_1M_10_x58y{row}_CA_SantaCruzCounty_2020_A20.tif"
        )
        target = cache / f"{label}.tif"
        if not target.exists():
            subprocess.run(
                [
                    "gdal_translate",
                    "--config",
                    "GDAL_DISABLE_READDIR_ON_OPEN",
                    "EMPTY_DIR",
                    "-projwin",
                    *map(str, [left, top, right, bottom]),
                    "-co",
                    "COMPRESS=LZW",
                    "-co",
                    "PREDICTOR=3",
                    "/vsicurl/" + source,
                    str(target),
                ],
                check=True,
            )
        with Image.open(target) as raster:
            dem[4092100 - top : 4092100 - bottom, left - 583600 : right - 583600] = (
                np.asarray(raster)
            )
    tr = Transformer.from_crs(3857, 26910, always_xy=True)

    def height(p):
        x, z = [(v + c * SIZE) / (2**14 * SIZE) for v, c in zip(p, BASE)]
        a, b = tr.transform(
            (x - 0.5) * 40075016.68557848, (0.5 - z) * 40075016.68557848
        )
        i, j = int(4092100 - b), int(a - 583600)
        if not (1 <= i < dem.shape[0] - 1 and 1 <= j < dem.shape[1] - 1):
            raise ValueError("Location outside elevation windows", p)
        return np.median(dem[i - 1 : i + 2, j - 1 : j + 2])

    return height


def profile(track, height):
    """Median of a three-by-three metre window, low pass over ~9 m."""
    stations = np.linspace(0, track.length, ceil(track.length * SCALE / 2) + 1)
    measured = np.array([height(track.interpolate(d).coords[0]) for d in stations])
    valid = (measured > 1) & (measured < 80)
    if not valid.all():
        raise ValueError("Bad elevation sample", stations[~valid])
    smooth = gaussian_filter1d(measured, 4.5, mode="nearest")
    heights = [
        round(float(np.interp(track.project(Point(p)), stations, smooth)), 2)
        for p in track.coords
    ]
    return heights


def write():
    height = elevation_source(
        Path(sys.argv[1] if len(sys.argv) > 1 else "cliffDemCache")
    )
    road = drive()
    link = approach()
    assert (
        link.coords[-1] in road.coords
        and link.is_simple
        and not link.crosses(road)
        and road.is_simple
        and link.intersection(road).equals(Point(link.coords[-1]))
    )
    print("Link", link.length * SCALE)
    link_data = dict(
        version=1,
        name="California Street · Bay Street",
        road=list(map(metres, link.coords)),
    )
    link_data["heights"] = profile(link, height)

    coast = shoreline()
    assert coast.is_simple and road.distance(coast) * SCALE > 10
    landmarks = {
        "light": (1757, 3730),
        "arch": (-3995, 4250),
        "lookout": (-3828, 4229),
        "steamer": (2164, 3780),
        "field": (1322, 3234),
        "whale": (-2974, 4216),
        "cowell": (2256, 1617),
        "statue": (2116, 2966),
    }
    ring = next(
        p
        for p, _ in parts(TILES[2], "mountain_peak", **{"class": "cliff"})
        if p.is_ring and p.distance(Point(landmarks["arch"])) < 40
    )
    rect = ring.minimum_rotated_rectangle
    landmarks["arch"] = rect.centroid.coords[0]
    a, b, c = rect.exterior.coords[:3]
    arch = dict(
        angle=round(atan2(a[1] - b[1], b[0] - a[0]), 5),
        width=round(Point(a).distance(Point(b)) * SCALE, 2),
        depth=round(Point(b).distance(Point(c)) * SCALE, 2),
        height=round(float(height(landmarks["arch"])), 2),
    )
    assert arch["width"] > arch["depth"]
    result = dict(
        version=1,
        id="west-cliff",
        name="West Cliff Drive",
        anchor="cruz-30",
        road=list(map(metres, road.coords)),
        coast=list(map(metres, coast.coords)),
        points={k: metres(v) for k, v in landmarks.items()},
        cuts=crossings(road),
        beaches=beaches(coast),
    )
    result["archProfile"] = arch
    result["surf"] = ["steamer", "mitchell"]
    result["points"]["mitchell"] = [-326, 1920]
    result["heights"] = profile(road, height)
    joint = list(road.coords).index(link.coords[-1])
    assert abs(link_data["heights"][-1] - result["heights"][joint]) < 0.3
    link_data["heights"][-1] = result["heights"][joint]
    Path("../src/builder/cliffLink.json").write_text(
        json.dumps(link_data, ensure_ascii=False) + "\n"
    )
    print("Road elevation range", min(result["heights"]), max(result["heights"]))
    print("Road", len(result["road"]), road.length * SCALE, road.is_simple)
    print("Coast", len(result["coast"]), coast.length * SCALE, coast.is_simple)
    print("Gap", road.distance(coast) * SCALE)
    print("Landmarks", result["points"])
    path = Path("../src/builder/westCliff.json")
    path.write_text(json.dumps(result, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    write()

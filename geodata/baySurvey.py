"""Monterey highway branch and Pacific Grove, X east Z south local metres."""

from pathlib import Path
import os
import subprocess
import json
from math import atan2, ceil
from functools import lru_cache

import numpy as np
from shapely.geometry import box, shape, Point, LineString, Polygon
from shapely.ops import substring, unary_union, nearest_points
from shapely.affinity import translate
from shapely import get_parts

from get import get
from PIL import Image
from pyproj import Transformer
from scipy.ndimage import gaussian_filter1d

ROOT = Path(__file__).resolve().parent
OUT = ROOT.parent / "src/builder"
FRAME = json.loads((OUT / "bayFrame.json").read_text())
BASE = tuple(FRAME["tile"])
SCALE = FRAME["metresPerUnit"]
ANCHOR = tuple(FRAME["origin"])
SIZE = 4096
TILES = [
    (2643, 6401),
    (2643, 6400),
    (2644, 6400),
    (2644, 6399),
    (2643, 6399),
    (2644, 6398),
    (2643, 6398),
    (2642, 6398),
    (2642, 6397),
    (2643, 6397),
    (2641, 6397),
    (2641, 6398),
    (2642, 6399),
]
CACHE = Path(os.environ.get("BAY_CACHE", "/dev/shm/baysurvey")).resolve()
CACHE.mkdir(exist_ok=True, parents=True)
assert FRAME["rotation"] == 0


def metres(p):
    return [round((n - a) * SCALE, 2) for n, a in zip(p, ANCHOR)]


@lru_cache(None)
def tile(x, y):
    cur = Path.cwd()
    os.chdir(ROOT if (ROOT / f"{x}-{y}.pbf").exists() else CACHE)
    try:
        return get(x, y)
    finally:
        os.chdir(cur)


def parts(t, layer, *, crop=False, **attrs):
    extent = box(0, 0, SIZE, SIZE)
    dx, dz = [SIZE * (n - b) for n, b in zip(t, BASE)]
    for row in tile(*t).get(layer, {}).get("features", []):
        p = row["properties"]
        if all(p.get(k) == v for k, v in attrs.items()):
            feature = shape(row["geometry"])
            if crop:
                feature = (
                    feature if feature.is_valid else feature.buffer(0)
                ).intersection(extent)
            for part in get_parts(feature):
                if not part.is_empty:
                    yield translate(part, dx, dz), p


def lane(i, name, start, kind=None):
    candidates = [
        list(g.coords)
        for g, p in parts(TILES[i], "transportation_name", name=name)
        if g.coords[0] == start and (not kind or p["class"] == kind)
    ]
    if len(candidates) != 1:
        raise ValueError((i, name, start))
    return candidates[0]


def drive():
    # The game needs a dedicated separated northwest slip from the highway.
    merge = [[0, 0], [-25, -14], [-56, -33]]
    ramp = [
        (2443, 1270),
        (2436, 1233),
        (2440, 1193),
        (2454, 1151),
        (2491, 1111),
        (2544, 1071),
        (2682, 979),
        (2980, 774),
        (3140, 660),
        (3600, 311),
        (4017, -5),
        (4092, -51),
        (4131, -90),
        (4164, -129),
        (4192, -167),
        (4360, -427),
    ]
    road = (
        ramp
        + lane(2, "Munras Avenue", (6099, -2910), "primary")[::-1]
        + lane(2, "Munras Avenue", (6099, -2910), "tertiary")[1:]
    )
    road += lane(3, "Alvarado Street", (5846, -4058))[1:]
    road += lane(3, "Del Monte Avenue", (6328, -4742), "secondary")[-2:]
    road += lane(3, "Pacific Street", (5801, -5693))[6::-1]
    road += lane(3, "Pacific Street", (5888, -6003))[-2::-1]
    lighthouse = lane(3, "Lighthouse Avenue", (4177, -8320))
    road += lighthouse[
        lighthouse.index((5888, -6003)) - 1 : lighthouse.index((5393, -6553)) : -1
    ]
    road += [(5708, -6406), (5613, -6542), (5356, -6919), (5487, -7028)]
    road += lane(3, "Cannery Row", (5487, -7028))[1:]
    road += lane(3, "Cannery Row", (5018, -8046))[1:-1] + [
        (4574, -8695),
        (4571, -8700),
        (4551, -8728),
    ]
    road += lane(5, "David Avenue", (4551, -8728))[1:] + [(4349, -8716)]
    road += lane(5, "Ocean View Boulevard", (4349, -8716))[1:-1]
    road += lane(6, "Ocean View Boulevard", (4224, -8897))[1:-1]
    road += lane(9, "Ocean View Boulevard", (599, -12160))[1:7]
    road += lane(8, "Ocean View Boulevard", (128, -12724))[1:-4]
    road += lane(7, "Ocean View Boulevard", (-2243, -12416))[4:]
    return LineString(merge + [metres(p) for p in road])


def shoreline():
    water = unary_union(
        [
            g
            for t in TILES[3:]
            for g, p in parts(t, "water", crop=True)
            if p.get("class") == "ocean"
        ]
    )
    coast = LineString(water.exterior.coords)
    start = coast.project(Point(8192, -4866))
    end = coast.project(Point(-2746, -10359))
    if start < end:
        p = (
            substring(coast, start, 0).coords[:]
            + substring(coast, coast.length, end).coords[1:]
        )
    else:
        p = substring(coast, start, end).coords[:]
    return LineString(list(map(metres, p)))


def polygons(coast, kind):
    raw = unary_union(
        [
            g
            for t in TILES[3:]
            for g, p in parts(t, "landcover", crop=True, subclass=kind)
        ]
    )
    output = []
    for poly in get_parts(raw):
        if poly.geom_type != "Polygon" or poly.area * SCALE * SCALE < 8:
            continue
        ring = list(map(metres, poly.simplify(1).exterior.coords[:-1]))
        if len(ring) > 2 and coast.distance(LineString(ring)) < 110:
            output.append(ring)
    return sorted(output, key=lambda a: coast.project(Point(a[0])))


def elevation_source():
    """Small extracts from the public USGS 1 m elevation tiles."""
    projected = Transformer.from_crs(3857, 26910, always_xy=True)
    dem = np.full((7500, 5000), np.nan, dtype=np.float32)
    for row, extent in [
        (405, (597000, 4050000, 599250, 4048000)),
        (406, (594500, 4055500, 599500, 4050000)),
    ]:
        target = CACHE / f"{row}.tif"
        if not target.exists():
            url = (
                "https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1m/Projects/"
                f"CA_AZ_FEMA_R9_Lidar_2017_D18/TIFF/USGS_1M_10_x59y{row}_CA_AZ_FEMA_R9_Lidar_2017_D18.tif"
            )
            subprocess.run(
                [
                    "gdal_translate",
                    "--config",
                    "GDAL_DISABLE_READDIR_ON_OPEN",
                    "EMPTY_DIR",
                    "-projwin",
                    *map(str, extent),
                    "-co",
                    "COMPRESS=LZW",
                    "-co",
                    "PREDICTOR=3",
                    "/vsicurl/" + url,
                    str(target),
                ],
                check=True,
            )
        x, y, X, Y = extent
        with Image.open(target) as raster:
            dem[4055500 - y : 4055500 - Y, x - 594500 : X - 594500] = np.asarray(raster)

    def height(p):
        x, z = [
            (v / SCALE + o + c * SIZE) / (2**14 * SIZE)
            for v, o, c in zip(p, ANCHOR, BASE)
        ]
        a, b = projected.transform(
            (x - 0.5) * 40075016.68557848, (0.5 - z) * 40075016.68557848
        )
        i, j = int(4055500 - b), int(a - 594500)
        if not (1 <= i < dem.shape[0] - 1 and 1 <= j < dem.shape[1] - 1):
            return np.nan
        return np.median(dem[i - 1 : i + 2, j - 1 : j + 2])

    return height


def cuts(road):
    """Trace only the inland arm of each minor street crossing."""
    crossings = []
    for t in TILES:
        for g, p in parts(t, "transportation_name"):
            name = p.get("name")
            if not name or p.get("class") not in {"minor", "secondary", "tertiary"}:
                continue
            if g.length < 14 or g.geom_type != "LineString":
                continue
            line = LineString(list(map(metres, g.coords)))
            if line.distance(road) > 1.5:
                continue
            a, b = nearest_points(road, line)
            d = road.project(a)
            if d < 1200 or d > road.length - 15:
                continue
            before = road.interpolate(d - 3)
            after = road.interpolate(d + 3)
            x, z = a.coords[0]
            s = line.project(b)
            for sign in (1, -1):
                target = s + sign * 19
                if target < 0 or target > line.length:
                    continue
                q = line.interpolate(target)
                dx, dz = q.x - x, q.y - z
                # -Z forward, inland on the left. Exclude tangential continuations.
                side = dz * (after.x - before.x) - dx * (after.y - before.y)
                if side >= -70 or road.distance(q) < 9:
                    continue
                cut = dict(
                    name=name,
                    x=round(x, 2),
                    z=round(z, 2),
                    angle=round(atan2(-dx, -dz), 5),
                )
                if not any(
                    abs(old - d) < 6 and val["name"] == name for old, val in crossings
                ):
                    crossings.append((d, cut))
    return [cut for _, cut in sorted(crossings, key=lambda v: (v[0], v[1]["name"]))]


def heights(road, sample):
    stations = np.linspace(0, road.length, ceil(road.length / 2) + 1)
    measured = np.array([sample(road.interpolate(d).coords[0]) for d in stations])
    valid = (measured > 1) & (measured < 200)
    if not valid.all():
        raise ValueError("Bad elevation sample", stations[~valid])
    smooth = gaussian_filter1d(measured, 4.5, mode="nearest")
    # Keep a gentle transition through the synthetic slip. Its anchor lies
    # near a grade separation where the ground raster follows underpasses.
    start = np.searchsorted(stations, 105)
    smooth[:start] = np.linspace(smooth[0], smooth[start], start, endpoint=False)
    return [
        round(float(np.interp(road.project(Point(p)), stations, smooth)), 2)
        for p in road.coords
    ]


def write():
    road = drive()
    points = {
        "light": (-1390.53, -12340.27),
        "lovers": (1762, -10711),
        "loversPark": (1825, -10577),
        "loversTip": (2008, -10792),
        "wharf": (6441, -5004),
        "otters": (4711, -8788),
        "kissing": (339, -12679),
        "sanCarlos": (5543, -6985),
        "aquarium": (4585, -8787),
        "cannery": (5285, -7243),
    }
    data = dict(
        version=1,
        name="Ocean View Boulevard",
        id="monterey",
        anchor="monterey",
        seaSide=1,
        road=list(road.coords),
        points={k: metres(p) for k, p in points.items()},
        coast=[],
        cuts=[],
        beaches=[],
        surf=[],
    )
    coast = shoreline()
    data["coast"] = list(coast.coords)
    data["closure"] = [
        [-2600, -4000],
        [-100, -2100],
        [450, -1250],
        [-270, -420],
        [-190, -92],
        [-55, 20],
        [14, 10],
        [15, -30],
        [-28, -52],
        [-35, -85],
        [-14, -110],
        [198, -258],
        [404, -413],
        [729, -655],
        [800, -726],
        [942, -844],
        [1100, -930],
        [1390, -1030],
        [1960, -1920],
        [2691, -2370],
    ]
    data["beaches"] = polygons(coast, "beach")
    data["rocks"] = polygons(coast, "bare_rock")
    samples = elevation_source()
    data["heights"] = heights(road, samples)
    data["lightHeight"] = round(float(samples(data["points"]["light"])), 2)
    data["aquariumHeight"] = round(float(samples(data["points"]["aquarium"])), 2)
    data["cuts"] = cuts(road)
    region = Polygon(data["coast"] + data["closure"])
    print(
        "Closure", region.is_valid, region.covers(road), region.boundary.distance(road)
    )
    assert region.is_valid and region.covers(road)
    assert road.is_simple and coast.is_simple
    assert road.distance(coast) > 14 and region.boundary.distance(road) > 11
    assert region.boundary.distance(Point(data["points"]["light"])) > 20
    assert len(data["road"]) == len(data["heights"])
    for c in data["cuts"]:
        assert road.distance(Point(c["x"], c["z"])) < 0.01
    for key in ["beaches", "rocks"]:
        assert all(Polygon(r).is_valid for r in data[key])
    # Compare station-level interpolation with terrain away from the slip.
    ds = np.arange(1200, road.length, 5)
    expected = np.interp(
        ds, [road.project(Point(p)) for p in road.coords], data["heights"]
    )
    terrain = np.array([samples(road.interpolate(d).coords[0]) for d in ds])
    delta = np.abs(expected - terrain)
    print(
        "LiDAR residual MAE/P95/Max",
        delta.mean(),
        np.percentile(delta, 95),
        delta.max(),
    )
    print(
        "Shore",
        len(data["coast"]),
        coast.is_simple,
        road.distance(coast),
        len(data["beaches"]),
        len(data["rocks"]),
    )
    print("Length", road.length, road.is_simple)
    print("points", data["points"])
    output = json.dumps(data, separators=(",", ":")) + "\n"
    target = OUT / "bayRoad.json"
    if not target.exists() or target.read_text() != output:
        target.write_text(output)


if __name__ == "__main__":
    write()

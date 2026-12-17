"""Build coastal park tiles. Run in geodata, using the road.json Santa Monica tie."""

from pathlib import Path
import json, math, subprocess
from PIL import Image
from get import get
from shapely.geometry import LineString, Point

points = json.loads(Path("../src/data/road.json").read_text())["points"]
route = LineString([p[:2] for p in points])
# Invert prepare.py's local metre increments from the known Santa Monica tie.
lon, lat = -118.497242, 34.012294
x = z = 0
gps = []
for a, b, _ in points:
    lat = 34.012294 - b / 110980
    lon += (a - x) / (111320 * math.cos(math.radians(lat)))
    gps.append((lon, lat))
    x, z = a, b


def geo(i, j, u, v):
    return (i + u / 4096) * 360 / 16384 - 180, math.degrees(
        math.atan(math.sinh(math.pi * (1 - (j + v / 4096) / 8192)))
    )


def position(a, b):
    k = min(
        range(len(points)),
        key=lambda k: math.hypot((gps[k][0] - a) * 92400, (gps[k][1] - b) * 110980),
    )
    x, z, _ = points[k]
    return x + (a - gps[k][0]) * 92400, z - (b - gps[k][1]) * 110980


roads = [
    a["geometry"]["coordinates"]
    for a in get(2784, 6544)["transportation_name"]["features"]
    if a["properties"].get("name") == "Westward Beach Road"
]
parks = [
    (
        "dume",
        2784,
        6544,
        roads[1]
        + roads[0][1:]
        + [
            [3813, 2911],
            [3893, 2940],
            [3922, 3010],
            [3880, 3126],
            [3900, 3200],
            [3998, 3286],
        ],
    ),
    ("zuma", 2783, 6543, [[3936, 3204]]),
    (
        "matador",
        2781,
        6542,
        [
            [3556, 3058],
            [3541, 3111],
            [3502, 3165],
            [3516, 3191],
            [3484, 3234],
            [3485, 3260],
            [3551, 3282],
            [3574, 3280],
            [3592, 3291],
        ],
    ),
    ("mugu", 2773, 6540, [[1733, 662]]),
    ("ventura", 2762, 6529, [[3277, 2857]]),
]
from PIL import ImageDraw
import numpy as np, zlib
from scipy.ndimage import (
    distance_transform_edt,
    map_coordinates,
    gaussian_filter,
    gaussian_filter1d,
)
from scipy.spatial import cKDTree
from shapely.geometry import shape


def ramp(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def build(name, i, j, path):
    origin = position(*geo(i, j, 0, 0))
    dx = (position(*geo(i, j, 4096, 0))[0] - origin[0]) / 4096
    dz = (position(*geo(i, j, 0, 4096))[1] - origin[1]) / 4096

    def pos(a, b):
        return (origin[0] + a * dx, origin[1] + b * dz)

    gps0 = geo(i, j, *path[0])
    s = round(route.project(Point(position(*gps0))))
    anchor = np.array(route.interpolate(s).coords[0])
    tangent = np.array(route.interpolate(s + 1).coords[0]) - anchor
    normal = np.array([tangent[1], -tangent[0]])
    pts = [anchor + normal * 26] + [
        np.array(pos(*pt)) for pt in path if (np.array(pos(*pt)) - anchor) @ normal > 32
    ]
    if name == "zuma":
        pts.append(anchor + normal * 165)
    if name == "mugu":
        pts = [pts[0], anchor + normal * 40 - tangent * 40]
    if name == "ventura":
        pts = [pts[0], anchor + normal * 61]
    step = 4 if name != "matador" else 2
    lo = np.floor((np.min(pts, axis=0) - 435) / 160) * 160
    hi = np.ceil((np.max(pts, axis=0) + 435) / 160) * 160
    nx, nz = ((hi - lo) / step).astype(int) + 1
    z, x = np.mgrid[:nz, :nx] * step + lo[::-1, None, None]
    u = (x - origin[0]) / dx / 4096
    v = (z - origin[1]) / dz / 4096
    wet = Image.new("L", (nx, nz))
    draw = ImageDraw.Draw(wet)
    h = np.zeros_like(u)
    for a in range(math.floor(u.min()), math.floor(u.max()) + 1):
        for b in range(math.floor(v.min()), math.floor(v.max()) + 1):
            ii, jj = i + a, j + b
            f = Path(f"14-{ii}-{jj}.png")
            if not f.exists():
                subprocess.run(
                    [
                        "curl",
                        "--retry",
                        "2",
                        "-fsSL",
                        f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/{ii}/{jj}.png",
                        "-o",
                        str(f),
                    ],
                    check=True,
                )
            r, g, blue = np.array(Image.open(f).convert("RGB"), dtype=float).transpose(
                2, 0, 1
            )
            mask = (np.floor(u) == a) & (np.floor(v) == b)
            h[mask] = map_coordinates(
                r * 256 + g + blue / 256 - 32768,
                [(v[mask] - b) * 256 - 0.5, (u[mask] - a) * 256 - 0.5],
                order=1,
                mode="nearest",
            )
            for feature in get(ii, jj).get("water", {}).get("features", []):
                if feature["properties"]["class"] != "ocean":
                    continue
                poly = shape(feature["geometry"])
                for part in getattr(poly, "geoms", [poly]):
                    draw.polygon(
                        [
                            tuple(
                                np.round(
                                    (np.array(pos(4096 * a + t, 4096 * b + w)) - lo)
                                    / step
                                )
                            )
                            for t, w in part.exterior.coords
                        ],
                        fill=1,
                    )
    water = np.asarray(wet) > 0
    shore = gaussian_filter(
        (distance_transform_edt(~water) - distance_transform_edt(water)) * step, 1
    )

    def lookup(grid, xy):
        return map_coordinates(grid, ((xy - lo) / step).T[::-1], order=1)

    base = max(4, round(lookup(h, np.array([anchor]))[0]))
    print(
        name,
        s,
        "base",
        base,
        "shore",
        lookup(shore, np.array(pts))[[0, -1]],
        "end",
        pts[-1],
        "elevation",
        lookup(h, np.array(pts))[-1],
        flush=True,
    )
    # regularize the swash zone and underwater shelf, keeping the surveyed relief inland
    shoreWidth = {"dume": 10, "matador": 18, "mugu": 7}.get(name, 28)
    bed = np.clip(shore * 0.123, -7, 2.3)
    h = bed + (np.maximum(bed, gaussian_filter(h, 0.83)) - bed) * ramp(
        (shore - shoreWidth * 0.55) / shoreWidth
    )
    if name == "zuma":
        pts[-1] = anchor + normal * (165 + lookup(shore, np.array(pts))[-1] - 11)
    if name == "matador":
        pts[-1] -= normal * (10 - lookup(shore, np.array(pts))[-1])
    if name == "ventura":
        h = h + (base - h) * (
            1 - ramp((np.hypot(x - pts[-1][0], z - pts[-1][1]) - 32) / 24)
        )
    # Extend the hike to the ocean-facing shoulder beyond the high point.
    if name == "dume":
        pts.append(pts[-1] + np.array([-32, 31]))
    if name == "mugu":
        pts.append(pts[-1] + np.array([7, 23]))
    line = LineString(pts)
    xy = np.array(
        [
            line.interpolate(t).coords[0]
            for t in np.linspace(0, line.length, round(line.length) + 1)
        ]
    )
    profile = lookup(h, xy)
    if name == "matador":
        profile = np.minimum(profile, 1.35 + np.arange(len(xy))[::-1] * 0.246)
    profile = base + (profile - base) * ramp(np.arange(len(xy)) / 27)
    # bound grades along the approach. Clamp both ascent and descent.
    for p in [profile, profile[::-1]] * 2:
        for k in range(1, len(p)):
            p[k] = max(p[k - 1] - 0.259, min(p[k - 1] + 0.259, p[k]))
    profile = gaussian_filter1d(profile, 3)
    d, k = cKDTree(xy).query(np.stack((x, z), axis=-1), distance_upper_bound=32)
    d = np.minimum(d, 32)
    h += (profile[np.minimum(k, len(profile) - 1)] - h) * (
        1 - ramp((d - step * 1.5) / 11)
    )
    raw = np.round(
        np.stack(((h - base) * 10, np.clip(shore, -100, 200) * 4, d * 10), axis=-1)
    ).astype("<i2")
    end = xy[-1]
    ex, ez = map(int, (end - lo) / step)
    gz, gx = np.gradient(shore)
    sea = np.array([-gx[ez, ex], -gz[ez, ex]])
    sea = sea / max(0.001, np.linalg.norm(sea))
    print(
        "target",
        end,
        "water",
        sea,
        "elevation",
        profile[-1],
        "distance",
        line.length,
        "shore",
        shore[ez, ex],
        flush=True,
    )
    record = dict(
        lo=lo.tolist(),
        nx=int(nx),
        nz=int(nz),
        base=base,
        step=step,
        offset=len(buf) // 2,
        sea=sea.round(4).tolist(),
        length=round(line.length),
        path=np.round(xy[list(range(0, len(xy) - 7, 12)) + [-1]], 2).tolist(),
    )
    buf.extend(raw.tobytes())
    return dict(
        id=name,
        station=s,
        gps=[round(t, 6) for t in gps0],
        offset=round(route.distance(Point(position(*gps0))), 1),
        reserve=record,
    )


buf = bytearray()
result = [build(*park) for park in parks]
Path("../src/assets/reserves.bin").write_bytes(zlib.compress(buf, 9))
Path("../src/data/reserves.json").write_text(json.dumps(result, separators=(",", ":")))

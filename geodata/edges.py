"""Bake cover classes and road-facing masses from the same OSM edition."""

import math, json, subprocess, zlib, concurrent.futures as futures
from alignment import cfg, dist, corridor, xy, pixels, centers, start, end
from pathlib import Path
from get import get, url
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree
import shapely as sh

tiles = corridor(14, 0.184)


def download(t):
    x, y, z = t
    f = f"{x}-{y}.pbf"
    if Path(f).exists():
        return
    if subprocess.run(
        [
            "curl",
            "--compressed",
            "-fsL",
            "--max-time",
            "28",
            "--retry",
            "1",
            url.format(z=z, x=x, y=y),
            "-o",
            f,
        ]
    ).returncode:
        print("missing", f, flush=True)


print("tiles", len(tiles), flush=True)
with futures.ThreadPoolExecutor(max_workers=5) as pool:
    list(pool.map(download, tiles))
root = Path("../src")
meta = json.loads((root / "data/coastal.json").read_text())
n = meta["n"]
a, b = np.array(meta["cells"]).T
dx = np.arange(n) * meta["size"] / n
u, v = pixels(
    meta["size"] * a[:, None, None] + dx,
    meta["size"] * b[:, None, None] + dx[:, None],
    14,
)
u += 0.5
v += 0.5
codes = (u // 256 * 16384 + v // 256).astype(int).ravel()
order = np.argsort(codes)
packed = codes[order]
land = np.zeros(len(order), np.uint8)
groups = {
    "wood": 1,
    "forest": 1,
    "scrub": 2,
    "grass": 3,
    "meadow": 3,
    "farmland": 4,
    "farm": 4,
    "vineyard": 4,
    "orchard": 4,
    "residential": 5,
    "commercial": 5,
    "industrial": 6,
    "retail": 6,
    "sand": 7,
    "beach": 7,
    "ocean": 8,
    "sea": 8,
    "rock": 9,
    "bare_rock": 9,
    "wetland": 10,
    "park": 11,
    "cemetery": 11,
    "golf_course": 11,
}


def polygons(f):
    g = f["geometry"]
    if g["type"] == "Polygon":
        yield g["coordinates"]
    if g["type"] == "MultiPolygon":
        yield from g["coordinates"]


road = cKDTree(np.array(centers(4)).T)
tileTree = cKDTree(np.stack(pixels(xy[:, 0], xy[:, 1], 14), axis=1) + 0.5)
rows = {}


def tile(t):
    i, j, z = t
    key = i * 16384 + j
    l, r = packed.searchsorted([key, key + 1])
    idx = order[l:r]
    data = get(i, j)
    im = Image.new("L", (256, 256))
    painter = ImageDraw.Draw(im)
    for layer in ("landuse", "park", "landcover", "water"):
        for f in data.get(layer, {}).get("features", []):
            c = groups.get(f["properties"].get("class"))
            if not c:
                continue
            for poly in polygons(f):
                for ring, k in zip(poly, [c] + [0] * len(poly)):
                    if len(ring) > 2:
                        painter.polygon([(x / 16, y / 16) for x, y in ring], fill=k)
    land[idx] = np.asarray(im)[
        (v.ravel()[idx] % 256).astype(int), (u.ravel()[idx] % 256).astype(int)
    ]
    anchor = xy[tileTree.query([i * 256 + 128, j * 256 + 128])[1]]
    tx, ty = pixels(*anchor[:2], 14)
    scale = 40075017 * math.cos(math.radians(anchor[3])) / 2**26
    ox, oz = anchor[:2] + (np.array([i, j]) * 256 - [tx + 0.5, ty + 0.5]) * scale * 16
    # Filter by distance to route before fitting rectangles.
    for f in data.get("building", {}).get("features", []):
        props = f["properties"]
        if props.get("render_min_height", 0) > 1:
            continue
        for poly in polygons(f):
            if not poly or len(poly[0]) < 4:
                continue
            pts = np.array(poly[0])
            center = (pts.min(axis=0) + pts.max(axis=0)) * 0.5
            if min(center) < 0 or max(center) >= 4096:
                continue
            p = [ox, oz] + center * scale
            d, k = road.query(p)
            station = k * 4
            sector = int(station // 600)
            if (
                d > 268
                or d < 14
                or station < 880
                or station > meta["length"] - 880
                or 8 <= sector <= 74
                or start - 250 < station < end + 250
            ):
                continue
            rect = sh.Polygon(pts * scale).minimum_rotated_rectangle
            if rect.area < 37:
                continue
            a, b, c, *_ = rect.exterior.coords
            w = math.dist(a, b)
            depth = math.dist(b, c)
            if min(w, depth) < 3 or max(w, depth) > 155:
                continue
            if d < math.hypot(w, depth) * 0.47 + 14:
                continue
            angle = math.atan2(a[1] - b[1], b[0] - a[0])
            x = ox + rect.centroid.x
            z = oz + rect.centroid.y
            rows.setdefault(sector, []).append(
                (
                    d,
                    [
                        round(x, 1),
                        round(z, 1),
                        round(w, 1),
                        round(depth, 1),
                        round(angle, 3),
                        round(props.get("render_height", 4)),
                        station,
                    ],
                )
            )


for k, t in enumerate(tiles):
    tile(t)
    if k % 100 == 0:
        print(k, len(rows), flush=True)
(root / "assets/cover.bin").write_bytes(zlib.compress(land.tobytes(), 9))
print(np.bincount(land), len(rows), sum(map(len, rows.values())))
# Cap loaded work per sector. Stream in the same format as the detailed local pack.
out = Path("../public/geo")
for key, items in rows.items():
    (out / f"{key}.json").write_text(
        json.dumps([row for _, row in sorted(items)[:110]], separators=(",", ":"))
    )
keys = [
    k for k in json.loads((root / "data/sectorKeys.json").read_text()) if 8 <= k <= 74
] + list(rows)
(root / "data/sectorKeys.json").write_text(json.dumps(sorted(keys)))

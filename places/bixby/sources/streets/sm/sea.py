"""What one sees from the Incline beyond the town: beach, seabed, the mountains to Point Dume, Palos Verdes, and Santa Monica Pier.

    python3 sea.py ATUM WORK fetch     # two minutes: WORK/bay.npz and WORK/hills.npz from public elevation data. Asks for a rectangle of the coast and nothing else
    python3 sea.py ATUM WORK           # ten seconds: the game's sm_sea

Measured: beach and seabed (USGS CoNED, Southern California 2016, 1 m), mountains (USGS 3DEP, 1 arc-second), both public domain and above NAVD88. pier.json has the outlines and what heights are known of the pier's
deck, its houses and the place of its wheel (OpenStreetMap contributors, ODbL). Inferred: heights of houses that nobody told, 7 m. The deck lies 6.7 m up. The wheel is 26 m across. Invented: piles, spokes, all colours.
Still water stands at 0.8 m, the mean at the tide gauge of the pier.
"""
import json
import os
import sys
import zlib
from pathlib import Path

import numpy as np
import shapely
from scipy import ndimage
from shapely.geometry import LineString, Polygon

HERE = Path(__file__).resolve().parent
GAME = Path(os.environ.get("GAME", HERE.parents[2] / "game/data/story"))
ATUM, WORK = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
sys.path.insert(0, str(ATUM))
from tools.kerbside.mesh import Mesh, plain, write
from tools.kerbside.street import ground, light
from tools.streets import coloured
from tools.streets.town import Plane

LON, LAT = json.loads((HERE / "ground.json").read_text())["frame"]["at"]
plane = Plane(LAT, LON)
EYE = np.array([-4150.0, 150.0])        # where the Incline is halfway down: the land beyond is as fine as it looks from here
WATER = 0.8


def fetch():
    import rasterio
    from rasterio.enums import Resampling
    from rasterio.transform import from_origin
    from rasterio.vrt import WarpedVRT
    os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR", CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif,.vrt", GDAL_HTTP_USERAGENT="generic-client/1.0")
    usgs = "/vsicurl/https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1/TIFF/current/{0}/USGS_1_{0}.tif"
    for name, files, (x0, z0, wide, deep, step) in (
            ("bay", ["/vsicurl/https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/CA_Southern_CoNED_DEM_2016_8658/CA_Southern_CoNED_DEM_2016_m8658_EPSG-26911.vrt"], (-6400., -1700., 5120., 5120., 8.)),
            ("hills", [usgs.format(t) for t in ("n35w119", "n34w119")], (-49000., -26000., 76000., 64000., 80.))):
        nx, nz = int(wide / step), int(deep / step)
        out = np.full((nz, nx), np.nan, "f4")
        for file in files:
            with rasterio.open(file) as src, WarpedVRT(src, crs="EPSG:4326", transform=from_origin(LON + x0 / plane.east, LAT - z0 / plane.north, step / plane.east, step / plane.north), width=nx, height=nz, resampling=Resampling.average) as v:
                out = np.where(np.isfinite(out), out, v.read(1, masked=True).filled(np.nan))
        np.savez_compressed(WORK / (name + ".npz"), h=out, at=[x0 + step / 2, z0 + step / 2], step=step)
        print(name, float(np.nanmin(out)), float(np.nanmax(out)))


def raster(name):
    with np.load(WORK / (name + ".npz")) as d: h, at, step = d["h"].astype(float), d["at"], float(d["step"])
    h = np.where(np.isfinite(h), h, -5)
    return lambda p: ndimage.map_coordinates(h, [(p[:, 1] - at[1]) / step, (p[:, 0] - at[0]) / step], order=1, mode="nearest"), h, at, step


rgb = lambda t: light(np.array([int(t[k:k + 2], 16) for k in (1, 3, 5)]) / 255)
SAND, WET, SCRUB, GRASS, EARTH, TOWN, TREES = (np.array(c) for c in ((.40, .345, .26), (.20, .17, .13), (.075, .080, .045), (.21, .175, .095), (.29, .235, .17), (.20, .185, .16), (.055, .07, .035)))


def noise(p, long, seed):
    """Something between 0 and 1 that changes over `long` metres."""
    dice = np.random.default_rng(seed).random((256, 256))
    return ndimage.map_coordinates(ndimage.gaussian_filter(dice, 1, mode="wrap"), [p[:, 1] / long % 256, p[:, 0] / long % 256], order=1, mode="grid-wrap") * 3.4 - 1.2


def tones(p, y, steep, beach):
    """Which ground it is there, by height and slope, since no photograph of the whole coast lies here."""
    out = np.where((y > 90)[:, None] | (steep > .22)[:, None], SCRUB, TOWN).astype(float)
    n = np.clip(noise(p, 90, 1), 0, 1)[:, None]
    wild = ((y > 90) | (steep > .22))[:, None]
    out = np.where(wild, SCRUB * (1 - n * .3) + GRASS * n * .3, TOWN * (1 - n * .75) + TREES * n * .75)
    bare = np.clip((steep - .45) / .4, 0, 1)[:, None] * (y < 90)[:, None]
    out = out * (1 - bare) + EARTH * bare
    out = np.where(beach[:, None], SAND * (1 - .12 * n), out)
    return np.where((beach & (y < 1.9))[:, None], WET + (SAND - WET) * np.clip((y - 1.0) / .9, 0, 1)[:, None], out)


def squares(town):
    """Those that the town draws, and draws whole."""
    side = json.loads((town / "town.json").read_text())["section"]
    whole = set()
    for f in town.glob("s_*.glb.bin"):
        t, _ = coloured.sheet(f)
        if not len(t): continue
        a = abs((t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 1, 1] - t[:, 0, 1]) * (t[:, 2, 0] - t[:, 0, 0])).sum() / 2
        i, j = map(int, f.name.split(".")[0].split("_")[1:])
        whole.add((i, j, a > .5 * side * side))
    return side, {(i, j) for i, j, _ in whole}, {(i, j) for i, j, w in whole if w}


def near(bay, town, base):
    """The beach and the land beside the town, a point every 32 m, where the town draws nothing."""
    side, drawn, _ = squares(town)
    cell = side / 2
    i0, i1, j0, j1 = -100, -46, -26, 52
    n, m = (i1 - i0) * 2 + 1, (j1 - j0) * 2 + 1
    gx, gz = np.meshgrid(i0 * side + np.arange(n) * cell, j0 * side + np.arange(m) * cell)
    p = np.c_[gx.ravel(), gz.ravel()]
    y = bay(p)
    # Along the town's edge as high as the town is.
    has = np.zeros(((j1 - j0) * 2, (i1 - i0) * 2), bool)
    for i, j in drawn:
        if i0 <= i < i1 and j0 <= j < j1: has[(j - j0) * 2:(j - j0) * 2 + 2, (i - i0) * 2:(i - i0) * 2 + 2] = True
    touch = np.zeros((m, n), bool)
    for a, b in ((0, 0), (0, 1), (1, 0), (1, 1)): touch[a:m - 1 + a, b:n - 1 + b] |= has
    far = ndimage.distance_transform_edt(~touch).ravel()
    w = np.clip(1 - far / 2, 0, 1)
    y = y * (1 - w) + np.asarray(base(p[:, 0], p[:, 1]), float) * w - .04
    h = y.reshape(m, n)
    f = []
    keep = ~has & (np.maximum.reduce([h[:-1, :-1], h[1:, :-1], h[:-1, 1:], h[1:, 1:]]) > -2.5)
    r, c = np.nonzero(keep)
    k = r * n + c
    f = np.r_[np.c_[k, k + 1, k + n + 1], np.c_[k, k + n + 1, k + n]]
    return p, y, f, (i0 * side, j0 * side, i1 * side, j1 * side), h


def far(hills, hole, town, eye_high=30.0):
    """All round, in rings that widen, without what stands behind something higher."""
    turn = np.linspace(0, 2 * np.pi, 721)[:-1]
    ring = 900 * 1.045 ** np.arange(0, 92)
    p = EYE + np.stack([np.outer(ring, np.cos(turn)), np.outer(ring, np.sin(turn))], -1).reshape(-1, 2)
    h = hills(p).reshape(len(ring), -1)
    # What is hundreds of metres broad hides its own little ups and downs; a ridge keeps its top.
    rise = (h - eye_high - ring[:, None] ** 2 / 1.5e7) / ring[:, None]
    before = np.maximum.accumulate(np.vstack([np.full((1, len(turn)), -1.0), rise[:-1]]), 0)
    seen = rise > before - .0015
    n = len(turn)
    a, b = np.meshgrid(np.arange(len(ring) - 1), np.arange(n), indexing="ij")
    a, b = a.ravel(), b.ravel()
    c = (b + 1) % n
    corner = np.stack([a * n + b, a * n + c, (a + 1) * n + c, (a + 1) * n + b], 1)
    y = h.ravel()
    x0, z0, x1, z1 = hole
    inside = ((p[corner] > (x0 + 60, z0 + 60)) & (p[corner] < (x1 - 60, z1 - 60))).all((1, 2))
    good = seen.ravel()[corner].any(1) & (y[corner].max(1) > 1.2) & ~inside
    q = corner[good]
    # It passes below what the town draws.
    side, drawn, _ = squares(town)
    held = np.array([(i, j) in drawn for i, j in np.floor(p / side).astype(int)])
    q = q[~held[q].all(1)]
    y = y - 4.0 * held
    # The earth is round.
    return p, y - np.hypot(*(p - EYE).T) ** 2 / 1.5e7, np.r_[q[:, [0, 1, 2]], q[:, [0, 2, 3]]]


def surface(p, y, f, beach):
    v = np.c_[p[:, 0], y, p[:, 1]]
    n = np.zeros_like(v)
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    back = face[:, 1] < 0
    f = np.where(back[:, None], f[:, ::-1], f)
    face[back] *= -1
    for k in range(3): np.add.at(n, f[:, k], face)
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    n[~np.isfinite(n).all(1) | (n[:, 1] <= 0)] = (0, 1, 0)
    used, turn = np.unique(f, return_inverse=True)
    steep = np.sqrt(np.maximum(1 - n[:, 1] ** 2, 0)) / n[:, 1]
    return ("land", v[used], n[used], None, turn.reshape(-1, 3), np.c_[tones(p, y, steep, beach)[used], np.ones(len(used))])


def pier():
    told, deck = json.loads((HERE / "pier.json").read_text()), 6.7
    m, colours = Mesh(), {"pier.wood": "#8a7a66", "pier.under": "#4c4238", "pier.pile": "#5d5145", "pier.steel": "#e4e2dc", "pier.red": "#b63a2c", "pier.yellow": "#d8a02c", "pier.blue": "#3d7fae"}
    ring = np.array(told["deck"][:-1])
    m.area("pier.wood", ring, lambda q: np.full(len(q), deck))
    m.area("pier.under", ring, lambda q: np.full(len(q), deck - .9), -1.0)
    for a, b in zip(ring, np.roll(ring, -1, 0)):
        out = np.array([b[1] - a[1], 0, a[0] - b[0]])
        if np.hypot(*(b - a)) < .3: continue
        if Polygon(ring).contains(shapely.Point((a + b) / 2 + out[[0, 2]] / np.hypot(*out[[0, 2]]) * .3)): out = -out
        m.quad("pier.under", *(np.array(q) for q in ((a[0], deck - .9, a[1]), (b[0], deck - .9, b[1]), (b[0], deck, b[1]), (a[0], deck, a[1]))), out / np.linalg.norm(out), step=999)
    shape = Polygon(ring).buffer(0)
    way = np.array([-.72, .69])
    for u in np.arange(-700, 700, 9.0):
        for v in np.arange(-700, 700, 9.0):
            q = ring.mean(0) + way * u + np.array([-way[1], way[0]]) * v
            if shape.buffer(-1).contains(shapely.Point(q)): m.box("pier.pile", (q[0], 0, q[1]), (.45, 2 * deck - 1.8, .45), .77, "xXzZ", step=999)
    walls = ["#e9e4d8", "#d9cfc0", "#c9d3d6", "#e3d3b4", "#b9654f", "#f0ece4"]
    for k, (outline, high) in enumerate(told["houses"]):
        q = np.array(outline[:-1])
        if len(q) < 3 or Polygon(q).area < 4: continue
        colours[f"pier.house{k % 6}"] = walls[k % 6]
        colours["pier.roof"] = "#8d8a84"
        m.area("pier.roof", q, lambda r: np.full(len(r), deck + high))
        for a, b in zip(q, np.roll(q, -1, 0)):
            out = np.array([b[1] - a[1], 0, a[0] - b[0]])
            if Polygon(q).contains(shapely.Point((a + b) / 2 + out[[0, 2]] / max(np.hypot(*out[[0, 2]]), 1e-6) * .1)): out = -out
            m.quad(f"pier.house{k % 6}", *(np.array(r) for r in ((a[0], deck, a[1]), (b[0], deck, b[1]), (b[0], deck + high, b[1]), (a[0], deck + high, a[1]))), out / max(np.linalg.norm(out), 1e-6), step=999)
    # The wheel stands along its outline, seen broadside from the beach to the north-west.
    w = np.array(told["wheel"])
    x, z0, z1 = w[:, 0].mean(), w[:, 1].min(), w[:, 1].max()
    r, hub = 13.0, np.array([x, deck + 15.0, (z0 + z1) / 2])
    t = np.linspace(0, 2 * np.pi, 41)
    circle = lambda r, o: hub + np.c_[np.full(41, o), r * np.sin(t), r * np.cos(t)]
    for o in (-1.0, 1.0):
        m.tube("pier.steel", circle(r, o), .16, 4)
        m.tube("pier.steel", circle(r * .62, o), .1, 4)
        for k in range(0, 40, 2): m.tube("pier.steel", [hub + [o, 0, 0], circle(r, o)[k]], .07, 3)
        for e in (-6.5, 6.5): m.tube("pier.steel", [hub + [o * 1.6, 0, 0], [x + o * 2.2, deck, hub[2] + e]], .3, 5)
    for k in range(0, 40, 2):
        m.box(("pier.red", "pier.yellow", "pier.blue")[k // 2 % 3], circle(r, 0)[k] - [0, 1.1, 0], (1.5, 1.3, 1.5), step=999)
    # The coaster round it: a track on trestles, by its outlines.
    for line in told.get("coaster", []):
        q = np.array(line)
        s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
        if s[-1] < 40: continue
        at = np.arange(0, s[-1], 3.0)
        y = deck + 7 + 5 * np.sin(at / 19.0)
        track = np.c_[np.interp(at, s, q[:, 0]), y, np.interp(at, s, q[:, 1])]
        m.tube("pier.yellow", track, .3, 4)
        for v in track[::3]: m.tube("pier.yellow", [[v[0], deck, v[2]], v], .13, 3)
    rows = []
    for finish, (p, n, uv, f) in plain(m.merged(), colours).items(): rows.append((finish, p, n, None, f, np.c_[light(uv[:, 4:7]), uv[:, 7]]) if finish == "plain" else (finish, p, n, uv, f, None))
    return rows


if __name__ == "__main__":
    if sys.argv[3:] == ["fetch"]: raise SystemExit(fetch())
    out, town = GAME / "sm_sea", GAME / "sm"
    out.mkdir(exist_ok=True)
    (bay, bed, at, step), (hills, _, _, _) = raster("bay"), raster("hills")
    base, _ = ground(town)
    p, y, f, hole, h = near(bay, town, base)
    # The beach is what lies low and level on the side of the water: what one can walk to from there below 6 m.
    low = (h < 6.0) & (h > -3)
    names, _ = ndimage.label(low & (np.hypot(*np.gradient(h)) < 1.6))
    # The strip along the water, 200 m deep at most.
    beach = (h < 6.0) & (ndimage.distance_transform_edt(h > WATER) * 32 < 260)
    q, u, g = far(hills, hole, town)
    dry = (u < 5.5) & (hills(q + (0, 0)) < 5.5)
    groups = {"near": [surface(p, y, f, beach.ravel())], "far": [surface(q, u, g, dry)], "pier": pier()}
    size = write(out / "sea.glb.bin", groups)
    # The bed for the water's colour and its breakers, half as fine as measured.
    b = bed[:len(bed) // 2 * 2, :bed.shape[1] // 2 * 2]
    b = b.reshape(len(b) // 2, 2, -1, 2).mean((1, 3)).astype("<f2")
    (out / "bed.bin").write_bytes(zlib.compress(b.tobytes(), 9))
    (out / "sea.json").write_text(json.dumps({"level": WATER, "columns": b.shape[1], "rows": b.shape[0], "bytes": b.nbytes, "at": [float(at[0] - step / 2), float(at[1] - step / 2)], "cell": step * 2}) + "\n")
    print({k: sum(len(r[4]) for r in v) for k, v in groups.items()}, "triangles,", size, "bytes, bed", (out / "bed.bin").stat().st_size)

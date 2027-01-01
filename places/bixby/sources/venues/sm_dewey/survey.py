"""What block.py reads of the real place: heights, outlines, aerial photographs and the roofs of the houses round the bend.

    python3 atum/tools/measuring/lidar.py https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23 SURVEY/points.npz --box -118.45740 34.00885 -118.45522 34.01053
    python3 survey.py ATUM SURVEY              a minute: outlines.json, ground.npy, top.npy, photo.webp (2022), looks.npz (2024 with infrared), roofs.json

Needs rasterio. Nothing but the box of the square is sent to anybody.
"""
import json
import sys
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np
import shapely
from PIL import Image
from scipy import ndimage as nd
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
from shapely.geometry import Polygon

sys.path.insert(0, sys.argv[1])
import plan as P  # noqa: E402
from tools.houses import planes  # noqa: E402

HERE = Path(sys.argv[2])
WEST, SOUTH, EAST, NORTH = -118.45740, 34.00885, -118.45522, 34.01053
HALF, CELL, N = 75.0, 0.25, 600
COUNTY = "https://public.gis.lacounty.gov/public/rest/services/LACounty_Dynamic/LARIAC_Buildings_2020/MapServer/0/query?"
NAIP = "https://naipeuwest.blob.core.windows.net/naip/v002/ca/"
PHOTOS = dict(y2022="2022/ca_060cm_2022/34118/m_3411861_sw_11_060_20220511", y2024="2024/ca_060cm_2024/34118/m_3411861_sw_11_060_20240506")
east, south = lambda lon: (lon - P.ORIGIN[0]) * 92260, lambda lat: (P.ORIGIN[1] - lat) * 110920


def get(url): return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"}), timeout=40).read()


def outlines():
    ask = dict(where="1=1", geometry=f"{WEST},{SOUTH},{EAST},{NORTH}", geometryType="esriGeometryEnvelope", inSR=4326, outSR=4326, spatialRel="esriSpatialRelIntersects", outFields="OBJECTID", returnGeometry="true", f="geojson")
    (HERE / "outlines.json").write_bytes(get(COUNTY + urllib.parse.urlencode(ask)))


def heights():
    """Bare ground: the mean of each cell, straight lines between cells. All that stands on it: the highest of each cell."""
    d = np.load(HERE / "points.npz")
    x, z, y, kind = east(d["lon"]), south(d["lat"]), d["z"], d["kind"]
    rim, w = HALF + 8, int((2 * HALF + 16) / CELL)
    inside = (abs(x) < rim) & (abs(z) < rim)
    at = np.floor((np.c_[x, z] + rim) / CELL).astype(int)
    cell = at[:, 1] * w + at[:, 0]
    m = (kind == 2) & inside
    total, count = np.bincount(cell[m], y[m], w * w), np.bincount(cell[m], minlength=w * w)
    g = np.where(count > 0, total / np.maximum(count, 1), np.nan).reshape(w, w)
    known = np.argwhere(~np.isnan(g))[:, ::-1]
    gx, gz = np.meshgrid(np.arange(w), np.arange(w))
    full = LinearNDInterpolator(known, g[~np.isnan(g)])(gx, gz)
    gone = np.isnan(full)
    if gone.any(): full[gone] = NearestNDInterpolator(known, g[~np.isnan(g)])(gx[gone], gz[gone])
    k = int(8 / CELL)
    ground = nd.gaussian_filter(nd.median_filter(full, 3), 1.0)[k:k + N, k:k + N]
    t, m = np.full(w * w, -1e9), inside & ~np.isin(kind, (7, 18))
    np.maximum.at(t, cell[m], y[m])
    t = t.reshape(w, w)
    t = np.where(t < -1e8, nd.maximum_filter(t, 3), t)[k:k + N, k:k + N]
    np.save(HERE / "ground.npy", ground.astype("f4")), np.save(HERE / "top.npy", np.maximum(t, ground).astype("f4"))


def photographs(n=500):
    import rasterio
    from rasterio.warp import transform
    token = json.loads(get("https://planetarycomputer.microsoft.com/api/sas/v1/token/naip"))["token"]
    a = (np.arange(n) + 0.5) * 2 * HALF / n - HALF
    ax, az = np.meshgrid(a, a)
    out = {}
    for name, at in PHOTOS.items():
        with rasterio.open(f"/vsicurl/{NAIP}{at}.tif?{token}") as r:
            col, row = (~r.transform) * tuple(np.array(v) for v in transform("EPSG:4326", r.crs, (P.ORIGIN[0] + ax / 92260).ravel(), (P.ORIGIN[1] - az / 110920).ravel()))
            c0, r0 = int(col.min()) - 3, int(row.min()) - 3
            px = r.read(window=((r0, r0 + int(np.ptp(row)) + 8), (c0, c0 + int(np.ptp(col)) + 8)))
        out[name] = np.stack([nd.map_coordinates(px[i].astype("f4"), [row - r0 - 0.5, col - c0 - 0.5], order=1).reshape(n, n) for i in range(4)], -1).clip(0, 255).astype("u1")
    np.savez_compressed(HERE / "looks.npz", **out)
    Image.fromarray(out["y2022"][..., :3]).save(HERE / "photo.webp", quality=95)


def roofs():
    """Every house as the slopes that the laser saw, by the engine's planes.py, with the row of its outline as its id."""
    d, ground = np.load(HERE / "points.npz"), np.load(HERE / "ground.npy").astype("f8")
    x, z = east(d["lon"]), south(d["lat"])
    soil = lambda a, b: nd.map_coordinates(ground, [(np.asarray(b) + HALF) / CELL - 0.5, (np.asarray(a) + HALF) / CELL - 0.5], order=1, mode="nearest")  # noqa: E731
    hints = []
    for i, row in enumerate(json.loads((HERE / "outlines.json").read_text())["features"]):
        ring = np.array(row["geometry"]["coordinates"][0])
        ring = np.c_[east(ring[:, 0]), south(ring[:, 1])]
        if i != 1 and np.abs(ring.mean(0)).max() < 95: hints.append((i, ring))     # the first is the frame over the reservoir
    area = shapely.unary_union([Polygon(r).buffer(1.2) for _, r in hints])
    k = ~np.isin(d["kind"], (7, 18)) & shapely.contains_xy(area, x, z) & (d["z"] - soil(x, z) < 7.5) & (np.abs(x) < 100) & (np.abs(z) < 100)
    shape = lambda s: [np.round(q.coords, 2).tolist() for q in (s.exterior, *s.interiors)]  # noqa: E731
    found = [dict(id=h["id"], at=list(map(float, h["at"])), yaw=float(h["yaw"]), true=h["true"], roofs=[dict(shape=shape(r["shape"]), plane=np.round(r["plane"], 4).tolist()) for r in h["roofs"]], stacks=h.get("stacks", []))
             for h in planes.houses(x[k], d["z"][k], z[k], soil, hints)]
    (HERE / "roofs.json").write_text(json.dumps(found, default=float))
    print(len(found), "houses")


if __name__ == "__main__":
    for step in sys.argv[3:] or ["outlines", "heights", "photographs", "roofs"]: globals()[step]()

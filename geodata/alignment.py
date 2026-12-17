"""Common local road frame for the renderer-independent survey products."""

from pathlib import Path
from shapely.geometry import LineString
import math, json, numpy as np

cfg = json.loads(Path("../src/builder/bigSur.json").read_text())
start, end = cfg["span"]
points = json.loads(Path("../src/data/road.json").read_text())["points"]
line = LineString([p[:2] for p in points])
lon, lat = cfg["tie"]
x = 0
rows = []
for a, b, _ in points:
    lat = cfg["tie"][1] - b / 110980
    lon += (a - x) / (111320 * math.cos(math.radians(lat)))
    rows.append([a, b, lon, lat])
    x = a
xy = np.array(rows)
from scipy.spatial import cKDTree

tree = cKDTree(xy[:, :2])


def pixels(x, z, zoom):
    x, z = np.broadcast_arrays(x, z)
    k = tree.query(np.stack((x, z), axis=-1))[1]
    lat = np.radians(cfg["tie"][1] - z / 110980)
    lon = xy[k, 2] + (x - xy[k, 0]) / (111320 * np.cos(lat))
    r = 256 * 2**zoom
    return (lon + 180) * r / 360 - 0.5, (
        1 - np.arcsinh(np.tan(lat)) / np.pi
    ) * r / 2 - 0.5


def centers(step):
    s = np.arange(0, line.length + step, step)
    return np.interp(s, dist, xy[:, 0]), np.interp(s, dist, xy[:, 1])


dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(xy[:, :2], axis=0), axis=1))]


def corridor(z, radius):
    u, v = pixels(*centers(140), z)
    t = set()
    for x, y in zip(u / 256, v / 256):
        for a in range(int(x - radius), int(x + radius) + 1):
            for b in range(int(y - radius), int(y + radius) + 1):
                t.add((a, b, z))
    return sorted(t)

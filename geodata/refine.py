"""Tie reviewed Highway 1 centerlines into the original route's station frame.

Run in geodata after the coastal survey. Uses the same OpenFreeMap cache and
Terrarium tiles as get.py and miles.py. No route-wide recomputation or edits
to road.json. A new reach needs an unbranched, reviewed highway reference.
"""

from functools import lru_cache
from pathlib import Path
import json
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d
from shapely.geometry import Point, LineString, box, shape
from shapely.ops import linemerge, unary_union
from shapely.affinity import affine_transform
from alignment import xy, dist, line, points, pixels, cfg
from get import get

# Search limits, desired ties, highway ref, smoothing sigma and node spacing (m).
# At Mud Creek tie back in south of the 423444 m service area.
REACHES = [
    (391500, 397500, 391840, 396550, "1", 22, 30),
    (420000, 424100, 421300, 423200, "1", 15, 15),
]


def world(i, j, frame):
    """Affine tile frame, valid over one z14 tile to sub-metre precision."""
    x, z, lon, lat = frame

    def latitude(v):
        return np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * v / 16384))))

    width = 360 / 16384
    east = 111320 * np.cos(np.radians(lat))
    north = latitude(j)
    return [
        width * east / 4096,
        0,
        0,
        (north - latitude(j + 1)) * 110980 / 4096,
        x + (i * width - 180 - lon) * east,
        z + (lat - north) * 110980,
    ]


def reference(a, b, ref):
    coords = [np.interp(np.arange(a, b, 40), dist, axis) for axis in xy.T[:2]]
    tiles = set()
    for u, v in zip(*pixels(*coords, 14)):
        for i in (-0.38, 0.38):
            for j in (-0.38, 0.38):
                tiles.add((int(u / 256 + i), int(v / 256 + j)))
    bits, water = [], []
    for i, j in sorted(tiles):
        data = get(i, j)
        matrix = world(i, j, xy[dist.searchsorted((a + b) / 2)])
        for f in data.get("transportation_name", {}).get("features", []):
            if f["properties"].get("ref") != ref:
                continue
            seg = shape(f["geometry"]).intersection(box(0, 0, 4096, 4096))
            for l in getattr(seg, "geoms", [seg]):
                if not l.is_empty and l.geom_type == "LineString":
                    bits.append(affine_transform(l, matrix))
        for f in data.get("water", {}).get("features", []):
            if f["properties"]["class"] == "ocean":
                water.append(affine_transform(shape(f["geometry"]), matrix))
    pieces = linemerge(bits)
    parts = []
    for p in getattr(pieces, "geoms", [pieces]):
        first, last = [line.project(Point(p.coords[k])) for k in (0, -1)]
        if last < first:
            p, first, last = p.reverse(), last, first
        if first < b and last > a:
            parts.append((first, p))
    track = []
    for _, p in sorted(parts, key=lambda item: item[0]):
        coords = list(p.coords)
        if track:
            # Endpoints rounded independently across adjoining vector tiles.
            if Point(track[-1]).distance(Point(coords[0])) > 1.6:
                raise ValueError("Unresolved gap or fork in highway")
            track[-1] = tuple(np.mean([track[-1], coords[0]], axis=0))
            coords.pop(0)
        track.extend(coords)
    road = LineString(track)
    if not road.is_simple or not water:
        raise ValueError("Review route and adjacent coastline")
    print(len(parts), "source pieces,", len(track), "source vertices")
    return road, unary_union(water)


@lru_cache(None)
def dem(i, j):
    image = Image.open(f"12-{i}-{j}.png").convert("RGB")
    rgb = np.asarray(image, float)
    return rgb @ [256, 1, 1 / 256] - 32768


def elevations(stations, path, s0, s1):
    # Same base DEM, smoothing scales and half-metre units as miles.py.
    profile = json.loads(Path("../src/data/coastal.json").read_text())
    step = profile["spacing"]
    start, end = int(s0 // step), int(np.ceil(s1 / step))
    k = np.arange(start, end + 1)
    sample = np.clip(k * step, s0, s1)
    u, v = pixels(*[np.interp(sample, stations, axis) for axis in path.T], 12)

    def height(x, y):
        return dem(x // 256, y // 256)[y % 256, x % 256]

    h = np.zeros(len(k))
    for n, (x, y) in enumerate(zip(u, v)):
        for i in (int(x), int(x) + 1):
            for j in (int(y), int(y) + 1):
                h[n] += height(i, j) * (1 - abs(x - i)) * (1 - abs(y - j))
    deck = np.maximum(3, gaussian_filter1d(h, 2))
    for seq in (deck, deck[::-1]):
        for n in range(1, len(seq)):
            seq[n] = min(seq[n], seq[n - 1] + 0.085 * step)
    base = np.array(profile["profile"])[k]
    t = np.clip(np.minimum(sample - s0, s1 - sample) / 350, 0, 1)
    delta = (gaussian_filter1d(deck, 1.2) * 2 - base) * t * t * (3 - 2 * t)
    print("DEM update range (m)", np.round([delta.min() / 2, delta.max() / 2], 2))
    return dict(
        start=start * step,
        step=step,
        heights=np.rint(base + delta).astype(int).tolist(),
    )


def refine(a, b, entry, exit, ref, sigma=22, spacing=30):
    path, water = reference(a, b, ref)
    i, j = [np.argmin(abs(dist - s)) for s in [entry, exit]]
    s0, s1 = dist[i], dist[j]
    u0, u1 = [path.project(Point(xy[k, :2])) for k in [i, j]]
    # Smooth tile simplification corners before resampling for the game.
    # Extend samples at both ends, then blend into the original tangents.
    t = np.linspace(u0, u1, int((u1 - u0) / 2) + 1)
    pad = np.arange(1, 51) * (t[1] - t[0])
    raw = np.array(
        [path.interpolate(u).coords[0] for u in np.r_[u0 - pad[::-1], t, u1 + pad]]
    )
    smooth = gaussian_filter1d(raw, sigma / (t[1] - t[0]), axis=0)[50:-50]
    for end, k in [(0, i), (-1, j)]:
        w = np.clip(1 - abs(t - t[end]) / 150, 0, 1)
        smooth += (w * w * (3 - 2 * w))[:, None] * (xy[k, :2] - smooth[end])
    arc = np.r_[0, np.linalg.norm(np.diff(smooth, axis=0), axis=1).cumsum()]
    target = np.linspace(0, arc[-1], round(arc[-1] / spacing) + 1)
    v = np.stack([np.interp(target, arc, q) for q in smooth.T], axis=1).round(3)
    lengths = np.linalg.norm(np.diff(v, axis=0), axis=1)
    stations = s0 + np.r_[0, lengths.cumsum()] * ((s1 - s0) / lengths.sum())
    coast = np.array([water.distance(Point(q)) for q in v])
    taper = np.clip(np.minimum(stations - s0, s1 - stations) / 175, 0, 1)
    coast = (
        np.interp(stations, dist, np.array(points)[:, 2]) * (1 - taper) + taper * coast
    )
    nodes = np.c_[v, coast.round(1), stations.round(6)].tolist()
    nodes[0], nodes[-1] = points[i] + [s0], points[j] + [s1]
    check = LineString(v)
    before, after = [], []
    for s in np.arange(s0, s1, 4):
        before.append(path.distance(line.interpolate(s)))
        after.append(
            path.distance(check.interpolate((s - s0) / (s1 - s0), normalized=True))
        )
    for title, err in [("old", before), ("new", after)]:
        print(
            title,
            "p50/p95/max offset (m)",
            np.round(np.percentile(err, [50, 95, 100]), 3),
        )
    ratio = check.length / (s1 - s0)
    print(
        len(nodes),
        "vertices",
        s0,
        s1,
        "scale",
        round(ratio, 6),
        "closest sea",
        coast.min(),
    )
    assert (
        0.98 < ratio < 1.025 and max(after) < 4 and min(coast) > 25 and check.is_simple
    )
    result = dict(start=s0, end=s1, nodes=nodes)
    # A dedicated local corridor owns its deck, including bridges and grade.
    # Do not replace it with coarse ground heights under a road embankment.
    low, high = cfg["span"]
    if s1 <= low or s0 >= high:
        result["deck"] = elevations(stations, v, s0, s1)
    elif s0 < low + cfg["blend"] or s1 > high - cfg["blend"]:
        raise ValueError("Split alignment at the local elevation blend")
    return result


if __name__ == "__main__":
    data = dict(version=1, alignments=[refine(*r) for r in REACHES])
    Path("../src/data/refined.json").write_text(
        json.dumps(data, separators=(",", ":")) + "\n"
    )

"""Derive real road identities, creek crossings and settlements from the
same OpenFreeMap cache as edges.py. No network access during gameplay."""

import math, json
from collections import Counter
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Point
from alignment import dist, corridor, xy, pixels, centers, line
from get import get

step = 48
samples = np.array(centers(step)).T
# Match names in geographic space, including local-frame registration
# and physical realignments. Station indices remain on the original route.
survey = Path("../src/data")
sample_s = np.arange(len(samples)) * step
registration = np.array(
    json.loads((survey / "registration.json").read_text())["offsets"]
)
for row in json.loads((survey / "refined.json").read_text())["alignments"]:
    nodes = np.array(row["nodes"])
    mask = (sample_s >= row["start"]) & (sample_s <= row["end"])
    for k in (0, 1):
        samples[mask, k] = np.interp(sample_s[mask], nodes[:, 3], nodes[:, k])
for k in (0, 1):
    samples[:, k] += np.interp(
        sample_s, registration[:, 0], registration[:, k + 1], left=0, right=0
    )
tree = cKDTree(samples)
tile_tree = cKDTree(np.stack(pixels(xy[:, 0], xy[:, 1], 14), axis=1) + 0.5)
matches = [[] for row in samples]
points = {}
tiles = corridor(14, 0.184)


def record(kind, label, pos, error):
    s = round(line.project(pos))
    if s < 24 or s >= line.length - 24:
        return
    key = kind, label
    if key not in points or error < points[key][0]:
        points[key] = (error, s)


def scan(i, j, z):
    data = get(i, j)
    anchor = xy[tile_tree.query([i * 256 + 128, j * 256 + 128])[1]]
    tx, ty = pixels(*anchor[:2], 14)
    scale = 40075017 * math.cos(math.radians(anchor[3])) / 2**26
    offset = anchor[:2] + (np.array([i, j]) * 256 - [tx + 0.5, ty + 0.5]) * scale * 16
    for layer in ("place", "waterway", "transportation_name"):
        for f in data.get(layer, {}).get("features", []):
            attrs, geom = f["properties"], f["geometry"]
            name = attrs.get("name_en") or attrs.get("name")
            kind = attrs.get("class")
            if layer == "place":
                if (
                    name
                    and kind in ("town", "city", "village", "hamlet")
                    and geom["type"] == "Point"
                ):
                    pt = Point(offset + np.array(geom["coordinates"]) * scale)
                    error = line.distance(pt)
                    if error < (1900 if kind in ("city", "town") else 500):
                        record("place", name, pt, error)
                continue
            if layer == "waterway":
                if not name or kind not in ("stream", "river", "canal"):
                    continue
            elif kind not in (
                "motorway",
                "trunk",
                "primary",
                "secondary",
                "tertiary",
                "minor",
            ):
                continue
            if geom["type"] not in ("LineString", "MultiLineString"):
                continue
            for coords in (
                [geom["coordinates"]]
                if geom["type"] == "LineString"
                else geom["coordinates"]
            ):
                pts = offset + np.array(coords) * scale
                if len(pts) < 2:
                    continue
                if layer == "waterway":
                    x = LineString(pts).intersection(line)
                    if x.geom_type == "Point" and not x.is_empty:
                        record("water", name, x, 0)
                    continue
                ref = attrs.get("ref", "")
                if not (name or ref):
                    continue
                for a, b in zip(pts, pts[1:]):
                    dx, dy = b - a
                    length = math.hypot(dx, dy)
                    if length < 1:
                        continue
                    for k in tree.query_ball_point(0.5 * (a + b), 0.5 * length + 28):
                        t = np.clip(np.dot(samples[k] - a, b - a) / length**2, 0, 1)
                        error = math.hypot(*(samples[k] - (a + t * (b - a))))
                        if error > 28:
                            continue
                        tangent = (
                            samples[min(len(samples) - 1, k + 1)]
                            - samples[max(0, k - 1)]
                        )
                        dot = abs(np.dot(tangent, b - a)) / (
                            length * max(1, math.hypot(*tangent))
                        )
                        if dot < 0.76:
                            continue
                        score = error + 22 * (1 - dot) + (0.0 if ref else 4)
                        matches[k].append((score, (kind, ref, name or "")))


for n, t in enumerate(tiles):
    scan(*t)
    if n % 100 == 0:
        print(n, flush=True)
raw = [min(m)[1] if m else ("", "", "") for m in matches]
spans = []
for k in range(len(raw)):
    if k * step >= line.length:
        break
    value = Counter(raw[max(0, k - 2) : k + 3]).most_common(1)[0][0]
    if not spans or list(value) != spans[-1][1:]:
        spans.append([max(0, k * step - step // 2), *value])
markers = sorted([s, kind, name] for (kind, name), (error, s) in points.items())
Path("../src/data/roadbook.json").write_text(
    json.dumps(
        dict(version=1, spans=spans, markers=markers),
        separators=(",", ":"),
        ensure_ascii=False,
    )
)
print(len(spans), Counter(k for _, k, _ in markers), Counter(k for k, _, _ in raw))

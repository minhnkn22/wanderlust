"""Check the TechnoPark lamp survey. No photographs needed for the street grid.

Run from hanoi with python3 research/measure/technopark.py. Pass a local
lake-night.jpg as an optional argument for the colour overlap diagnostic.
"""
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter
from scipy.spatial import cKDTree
from shapely.geometry import LineString

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "atum"), str(ROOT / "tools")]
from tools.fronts.read import camera_of
from technopark import star


def read(name):
    return json.loads((ROOT / name).read_text())


def street(data, fronts):
    """Project the measured marks and compare the two regular grids on the same wall."""
    cam = camera_of(**data["camera"])
    start = np.array(data["wall"]["start"])
    along = np.array(data["wall"]["along"])
    i, j, px, py = np.array(data["marks"]).T
    pixels = np.column_stack([px, py])

    def project(u, h):
        xyz = start + along * u[:, None]
        xyz[:, 1] = h
        return cam.project(xyz)[0]

    def error(dx, dy, off=(0, 0)):
        # Match anka_led's half-row staggering and phase from the world origin.
        m = start @ along
        n = data["wall"]["length"]
        first, last = int(np.floor(m / dx)) - 1, int(np.ceil((m + n) / dx)) + 1
        row, col = np.meshgrid(np.arange(0, np.ceil(2 * 168 / dy)), np.arange(first, last + 1))
        h = row * dy / 2
        x = dx * (col + .5 * (row % 2)) - m
        keep = (0 <= x) & (x <= n) & ~((off[0] < h) & (h < off[1]))
        candidates = project(x[keep], h[keep])
        return np.percentile(cKDTree(candidates).query(pixels)[0], [50, 90])

    pitch, phase, high, odd, upper = data["fit"]
    h = high + 1.9 * j + odd * (j % 2) + upper * (j >= 14)
    fitted = project(phase + pitch * i / 2, h)
    residual = np.percentile(np.linalg.norm(pixels - fitted, axis=1), [50, 90])
    spec = fronts["kinds"]["techno avenue glass"]
    tower = fronts["styles"]["techno"]
    height = 0.0
    for zone in tower["zones"]:
        step = zone.get("height", tower["storey"]) * zone.get("floors", 1)
        if zone.get("palette") == "techno break":
            break
        height += step
    else:
        raise ValueError("missing dark storeys")
    old = error(*data["before"])
    built = error(spec["led_wide"], spec["led_high"], (height, height + step))
    print(f"{len(i)} marks, pixel distance, median and p90")
    for name, result in (("measured", residual), ("previous", old), ("regular", built)):
        print(name, np.round(result, 3))
    assert np.all(built < old)


def colour(file, source, previous, current):
    """Compare the earlier and revised star at candidate lamps on the two mapped faces."""
    from PIL import Image

    if hashlib.sha256(file.read_bytes()).hexdigest() != source["sha256"]:
        raise ValueError("expected the lake-night photograph recorded in technopark.json")
    image = np.asarray(Image.open(file).convert("RGB"), float)
    r, g, b = image.transpose(2, 0, 1)
    level = r + .25 * g + .1 * b
    peak = (level == maximum_filter(level, size=3)) & (level - gaussian_filter(level, 1.45) > 36)
    y, x = np.where(peak & (r > 108) & (b < r + 35))
    r, g, b = gaussian_filter(image, sigma=(1, 1, 0))[y, x].T
    yellow = np.minimum(g - .35 * r, g - .75 * b - 26) > 20
    cameras = read("research/cameras.json")["cameras"]
    view = next(entry["camera"] for entry in cameras if entry["id"] == "lake-night")
    cam = camera_of(**view)
    rays = cam.sight(np.column_stack([x, y]))
    line = LineString(current["walls"])
    old, new = star(line, previous), star(line, current["star"])
    marks = []
    for a, b in zip(current["walls"], current["walls"][1:]):
        start = np.array([a[0], 0, a[1]])
        delta = np.array([b[0], 0, b[1]]) - start
        width = np.linalg.norm(delta)
        along = delta / width
        normal = np.array([-along[2], 0, along[0]])
        depth = ((start - cam.place) @ normal + current["out"]) / (rays @ normal)
        hit = cam.place + rays * depth[:, None]
        u = (hit - start) @ along
        for i in np.where((0 <= u) & (u < width) & (32 < hit[:, 1]) & (hit[:, 1] < 135))[0]:
            p = (start + u[i] * along)[[0, 2]]
            h = hit[i, 1]
            marks.append([yellow[i], old(p, h), new(p, h)])
    observed, before, after = np.array(marks).T

    def overlap(points):
        return (points & observed).sum() / (points | observed).sum()

    print(f"{len(marks)} candidate lamps, {observed.sum()} yellow")
    print(f"intersection over union, previous {overlap(before):.3f}, revised {overlap(after):.3f}")
    assert overlap(after) > overlap(before)


if __name__ == "__main__":
    record = read("research/technopark.json")
    street(record["street"], read("game/data/fronts.json"))
    if len(sys.argv) > 1:
        row = next(r for r in read("game/data/landmarks.json")["rows"] if r["id"] == "techno star lake")
        colour(Path(sys.argv[1]), record["sources"]["lake-night"], record["star"]["before"], row)

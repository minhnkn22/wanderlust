"""Compare the built lagoon with the marks in research/lagoon.json.

python3 tools/check_bay.py [--game game] [--frame build/views/lagoon-posts.png]
The image, if supplied, is a frame drawn by the game. No source photograph is needed.
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE / "atum"))
from tools.vehicles.photos import Camera


def read(path): return json.loads(path.read_text())


def project(camera, size, points):
    xy, depth = Camera.from_view(camera, size).project(points)
    if depth.min() <= 0: raise ValueError("A landmark is behind the camera")
    return xy


def check(game):
    measured = read(HERE / "research/lagoon.json")
    camera = measured["camera"]
    size = np.array(measured["size"])
    plan = read(game / "data/ground/set.json")
    boxes = np.array(read(game / "data/furniture_solids.json")["boxes"])
    styles = read(game / "data/furniture.json")["styles"]
    bay = read(game / "data/bays.json")["bays"][0]
    record = min(plan["rails"], key=lambda r: np.linalg.norm(np.array(r["posts"][0])[::2] - bay["rail"]["start"]))
    posts = np.array(record["posts"])
    # Test the actual centres and the orientation of each collision box.
    for a, b in zip(posts, posts[1:]):
        dx, dz = b[::2] - a[::2]
        start = (a + b)[::2] / 2
        width = record["radius"]
        box = np.r_[start, np.hypot(dx, dz)/2 + width, width, -np.arctan2(dz, dx), record["high"]]
        if not np.any(np.max(np.abs(boxes - box), axis=1) < .0002):
            raise ValueError("Missing rail collision at %s" % start)
    # The order of the instances in the built town is immaterial.
    huts = np.array(plan["set"][bay["kind"]])[:, :3]
    centres = np.array(bay["places"])
    distance = np.linalg.norm(huts[:, None, ::2]-centres[None], axis=-1)
    if not np.all((distance < .02).sum(axis=0) == 1):
        raise ValueError("A surveyed place must have one hut")
    first = huts[distance.argmin(0)[:len(measured["huts"])]]
    for tag, points, height in [("posts", posts, record["high"]), ("huts", first, styles[bay["kind"]]["high"])]:
        markers = np.array(measured[tag])
        if len(markers) != len(points): raise ValueError(f"Wrong number of {tag}")
        base = project(camera, size, points)
        top = project(camera, size, points + [0, height, 0])
        for part, errors in [("foot", np.linalg.norm(base - markers[:, :2], axis=1)), ("top_y", abs(top[:, 1] - markers[:, 2]))]:
            name = tag + "_" + part
            values = np.percentile(errors, [50, 95, 100])
            print(name, np.round(values, 2), "px (median, p95, max)")
            if np.any(values > np.array(measured["residual_px"][name]) + .25):
                raise ValueError(f"{name} moved by more than the rounding allowance")
    # Independently read the tower position from the town's own list of landmarks.
    pin = measured["landmarks"][0]
    spire, = [r for r in read(game / "data/landmarks.json")["rows"] if r["id"] == pin["id"]]
    prediction = project(camera, size, [[spire["at"][0], pin["at"][1], spire["at"][1]]])[0]
    if np.linalg.norm(prediction - pin["pixel"]) > 1: raise ValueError("Check the skyline bearing")
    print("PASS lagoon, %d posts, %d spans, %d hut positions" % (len(posts), len(posts)-1, len(centres)))
    return measured


def tones(path, measured):
    from PIL import Image
    image = np.asarray(Image.open(path).convert("RGB"))
    ratio = np.array(image.shape[1::-1]) / measured["size"]
    if abs(ratio[0] - ratio[1]) > .002: raise ValueError("Use the same frame shape as the reference")
    for name, zone in measured["tones"].items():
        x0, y0, x1, y1 = np.rint(np.tile(ratio, 2) * zone["box"]).astype(int)
        median = np.median(image[y0:y1, x0:x1], axis=(0, 1))
        print(name, "render", np.rint(median).astype(int), "photograph", zone["rgb"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=HERE / "game")
    parser.add_argument("--frame", type=Path)
    args = parser.parse_args()
    reference = check(args.game)
    if args.frame: tones(args.frame, reference)

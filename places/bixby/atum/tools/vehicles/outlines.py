"""Measure changes of shape in traffic copies through the same camera.

    python3 -m tools.vehicles.outlines assets/cars/vinfast_vf7 --mid 18 --far 40

Sizes are metres, degrees and screen pixels. See PIPELINE.md.
"""
import argparse
import json
import math
from pathlib import Path

import cv2
import numpy as np

from . import far, glance


def triangles(rows):
    return np.vstack([v[f] for _, _, v, _, f, _ in rows]).astype(np.float32, copy=False)


def project(tris, distance, angle, focal):
    # Horizontal camera at eye height. Positive Z points backwards.
    s, c = math.sin(angle), math.cos(angle)
    x, y, z = tris.transpose(2, 0, 1)
    depth = distance - x*s + z*c
    if depth.min() <= 0.1:
        raise ValueError("Camera inside the vehicle")
    return np.stack(((x*c + z*s)*focal/depth, (1.6 - y)*focal/depth, 1./depth), axis=-1)


def compare(body, light, distance, yaw, focal):
    """Difference between two occupied areas as a share of the detailed body, both ways."""
    samples = 4
    pair = [project(t, distance, math.radians(yaw), focal*samples) for t in (body, light)]
    # Crop to the union. Both renders must use exactly the same pixel grid.
    lo = np.floor(np.min([p[:, :, :2].min((0, 1)) for p in pair], 0)) - 1
    hi = np.ceil(np.max([p[:, :, :2].max((0, 1)) for p in pair], 0)) + 2
    size = [int(n) for n in hi - lo]
    if max(size) > 10000 or math.prod(size) > 16_000_000:
        raise ValueError("Oversized projection")
    for p in pair:
        p[:, :, :2] -= lo
    a, b = (glance.coverage(p, size) for p in pair)
    if not a.any() or not b.any():
        raise ValueError("Missing projected shape")
    missing, excess = a & ~b, b & ~a

    def widest(over, under):
        if not over.any():
            return 0.
        pixels = cv2.distanceTransform((~under).astype(np.uint8), cv2.DIST_L2, 5)
        return float(pixels[over].max() / samples)

    return dict(missing_pct=round(100*float(missing.sum()/a.sum()), 3),
                excess_pct=round(100*float(excess.sum()/a.sum()), 3),
                max_px=round(max(widest(missing, b), widest(excess, a)), 2))


def inspect(path, mid, beyond, height=1080, fov=62.):
    if not (0 < mid < beyond and height > 0 and 0 < fov < 180):
        raise ValueError("Check the viewing distances and camera")
    whole = triangles(far.folder(path)[0])
    data = {}
    focal = height/2/math.tan(math.radians(fov/2))
    for tier, distance in [("mid", mid), ("far", beyond)]:
        light = triangles(far.rows(path / (tier + ".glb.bin")))
        data[tier] = {str(yaw): compare(whole, light, distance, yaw, focal) for yaw in range(0, 360, 45)}
    return data


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("vehicles", nargs="+", type=Path)
    cli.add_argument("--mid", type=float, required=True)
    cli.add_argument("--far", type=float, required=True)
    cli.add_argument("--height", type=int, default=1080)
    cli.add_argument("--fov", type=float, default=62.)
    args = cli.parse_args()
    result = {str(p): inspect(p, args.mid, args.far, args.height, args.fov) for p in args.vehicles}
    print(json.dumps(result, indent=2))

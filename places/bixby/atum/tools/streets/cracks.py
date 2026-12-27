"""Cracks, sealed seams and patches of an old street as one picture that repeats: python3 -m tools.streets.cracks OUT.png [--metres 24] [--pixels 1024] [--seed 1]

Red: how deep in a crack a spot is. Green: how much of it is covered by the tar that somebody poured over one. Blue: how much lighter or darker the asphalt of a patch is than what lies round it, 0.5 where there is none.
The picture's rows run along the street. Drawn, not measured: tools/streets/worn.py measures one road. For addons/anka_world/streets/sheet.gdshader, which turns it the way each street runs.
"""
import argparse

import cv2
import numpy as np
from scipy import ndimage


def drawn(pixels=1024, metres=24.0, seed=1, cracks=9, sealed=5, patches=7):
    rng, px = np.random.default_rng(seed), pixels / metres
    layer = lambda value=0.0: np.full((pixels * 3, pixels * 3), value, "f4")
    crack, tar, patch = layer(), layer(), layer(0.5)
    def nine(draw, at):
        # Everything is drawn nine times, a picture apart, and the one in the middle is kept: so it goes on over the edge.
        for a in (0, 1, 2):
            for b in (0, 1, 2): draw(at + np.array([a, b]) * pixels)
    def walk(start, angle, long, wild):
        p, out = np.array(start, float), []
        for _ in range(int(long / 0.18)):
            angle += rng.normal(0, wild)
            p = p + 0.18 * px * np.array([np.cos(angle), np.sin(angle)])
            out.append(p.copy())
        return np.array(out), angle
    line = lambda where, points, value, wide: nine(lambda q: cv2.polylines(where, [np.round(q * 16).astype("i4")], False, float(value), wide, cv2.LINE_AA, 4), points)
    for _ in range(cracks):
        # Along the street or across it, with branches.
        way = rng.choice([0, np.pi / 2, np.pi]) + rng.normal(0, 0.25)
        points, _ = walk(rng.uniform(0, pixels, 2), way, rng.uniform(2, 9), 0.33)
        line(crack, points, rng.uniform(0.55, 1.0), 1)
        for k in rng.integers(2, max(3, len(points) - 1), rng.integers(0, 4)): line(crack, walk(points[k], way + rng.choice([-1, 1]) * rng.uniform(0.6, 1.4), rng.uniform(0.6, 2.5), 0.4)[0], rng.uniform(0.35, 0.8), 1)
    # A net of them where the ground below gave way.
    for _ in range(2):
        c, r = rng.uniform(0, pixels, 2), rng.uniform(0.5, 1.1) * px
        for _ in range(16): line(crack, walk(c + rng.normal(0, r * 0.45, 2), rng.uniform(0, 6.28), rng.uniform(0.3, 1.0), 0.7)[0], 0.6, 1)
    for _ in range(sealed):
        points, _ = walk(rng.uniform(0, pixels, 2), rng.choice([0, 0, np.pi / 2]) + rng.normal(0, 0.08), rng.uniform(3, 12), 0.12)
        line(tar, points, rng.uniform(0.45, 0.8), max(1, round(0.035 * px)))
    for _ in range(patches):
        at, size, tone = rng.uniform(0, pixels, 2), np.array([rng.uniform(0.8, 5.5), rng.uniform(0.6, 1.7)]) * px, 0.5 + rng.choice([-1, 1]) * rng.uniform(0.15, 0.45)
        def lay(q):
            a, b = np.round(q).astype(int), np.round(q + size).astype(int)
            cv2.rectangle(patch, a.tolist(), b.tolist(), float(tone), -1)
            cv2.rectangle(tar, a.tolist(), b.tolist(), 0.75, max(1, round(0.035 * px)), cv2.LINE_AA)
        nine(lay, at)
    mid = slice(pixels, 2 * pixels)
    # Oil and rubber: broad and faint.
    cloud = ndimage.gaussian_filter(rng.normal(size=(pixels, pixels)), 0.35 * px, mode="wrap")
    patch = patch[mid, mid] + cloud / cloud.std() * 0.05
    return np.clip(np.dstack([ndimage.gaussian_filter(crack[mid, mid], 0.45, mode="wrap") * 1.3, tar[mid, mid], patch]), 0, 1)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out"); parser.add_argument("--metres", type=float, default=24.0); parser.add_argument("--pixels", type=int, default=1024); parser.add_argument("--seed", type=int, default=1)
    args = parser.parse_args()
    picture = drawn(args.pixels, args.metres, args.seed)
    cv2.imwrite(args.out, (picture[..., ::-1] * 255 + 0.5).astype("u1"))

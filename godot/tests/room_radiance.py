#!/usr/bin/env python3
"""What a lit pane sends out at night, for the window light's style pack.

  python3 godot/tests/room_radiance.py [--rows] [room fraction ...]

Mirrors the night branch of streetWindow (src/windowStudy.js, compiled into
facade.gdshader by godot/facade.mjs) and of anka_pane_view, and averages it
over a pane and over the directions it is seen from, cosine weighted, which
is what a surface in front of the window receives. Scene linear units, the
same the glass shader's EMISSION is in. A room's fraction is the seed
godot/malibu/openings.gd gives its panes. --rows prints the style's `rooms`
table: the mean over each 0.02 of the fraction from where lamps come on.
Re-run when the room panoramas, their gains, the drapes or the lamp colours
change, and copy the rows into the regional style.
"""
import math, random, sys
from pathlib import Path
from PIL import Image

ASSETS = Path(__file__).resolve().parents[2] / "src" / "assets"
OPENING = (2.0, 2.4)  # a typical pane, metres
SAMPLES = 60000


def linear(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def load(name):
    im = Image.open(ASSETS / name).convert("RGB").resize((512, 256), Image.BOX)
    px = im.load()
    return [[tuple(linear(v) for v in px[x, y]) for x in range(512)] for y in range(256)]


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def fract(x):
    return x - math.floor(x)


def radiance(seed, rooms, rng):
    total = [0.0, 0.0, 0.0]
    roll = fract(seed * 7.73)
    lit = smooth(0.51, 0.54, seed)
    light = [1.54 * lit + 0.018, 0.93 * lit + 0.018, 0.48 * lit + 0.018]
    depth = 3.21 + 1.63 * seed
    extent = (max(OPENING[0] * 0.62, 1.82), max(OPENING[1] * 0.62, 1.53))
    for _ in range(SAMPLES):
        # A cosine weighted direction towards the viewer, in the pane's frame.
        r, phi = math.sqrt(rng.random()), rng.random() * math.tau
        vx, vy = r * math.cos(phi), r * math.sin(phi)
        facing = max(0.003, math.sqrt(max(0.0, 1 - r * r)))
        d = (-vx, -vy, facing)
        off = ((rng.random() - 0.5) * OPENING[0], (rng.random() - 0.5) * OPENING[1])
        t = [(extent[k] - math.copysign(1, d[k]) * off[k]) / max(abs(d[k]), 1e-4) for k in (0, 1)]
        s = min(t[0], t[1], depth / facing)
        hit = (off[0] + d[0] * s, off[1] + d[1] * s, -depth * 0.46 + d[2] * s)
        n = math.sqrt(sum(h * h for h in hit))
        u = math.atan2(hit[0], hit[2]) / math.tau + 0.5
        v = math.asin(max(-1.0, min(1.0, hit[1] / n))) / math.pi + 0.5
        if roll < 0.5:
            u += (-0.38 if roll < 0.25 else 0.27) + 0.13 * (seed - 0.5)
            gain, tex = 1.85, rooms[0]
        else:
            u += (-0.35 if roll < 0.75 else 0.22) + 0.21 * (seed - 0.5)
            gain, tex = 0.46, rooms[1]
        # The shader reads v upward; images are stored top row first.
        texel = tex[min(255, int((1 - fract(v)) * 256))][int(fract(u) * 512) % 512]
        room = [(texel[k] * gain + 0.023) * light[k] for k in range(3)]
        glow = (0.122, 0.056, 0.019)
        room = [room[k] + glow[k] * lit for k in range(3)]
        behind = (off[0] + 0.085 * d[0] / facing, off[1] + 0.085 * d[1] / facing)
        reveal = (0.5 * OPENING[0] - abs(behind[0]), 0.5 * OPENING[1] - abs(behind[1]))
        inset = smooth(-0.01, 0.092, min(reveal))
        hem = (0.5 - 0.37 * smooth(0.23, 0.49, seed) * (1 - smooth(0.52, 0.78, seed))) * OPENING[1]
        blind = smooth(hem - 0.021, hem + 0.021, behind[1])
        gather = OPENING[0] * (0.09 + 0.13 * roll)
        curtain = smooth(0.5, 0.69, seed) * (1 - smooth(gather - 0.048, gather + 0.012, reveal[0]))
        linen = [c * l for c, l in zip((0.43, 0.38, 0.31), light)]
        room = [room[k] + (linen[k] * 0.77 - room[k]) * blind * 0.84 for k in range(3)]
        room = [room[k] + (linen[k] * 0.72 - room[k]) * curtain * 0.94 for k in range(3)]
        f = 1 - facing
        through = (0.24 + 0.76 * inset) * (1 - (0.1 + 0.9 * f ** 5)) * 0.78
        for k in range(3):
            total[k] += room[k] * through
    return [c / SAMPLES for c in total]


if __name__ == "__main__":
    rooms = [load("kiara_interior.webp"), load("lythwood_lounge.webp")]
    args = [a for a in sys.argv[1:] if a != "--rows"]
    if "--rows" in sys.argv:
        SAMPLES = 6000
        step, rows = 0.02, []
        for k in range(25):
            lo = 0.5 + k * step
            parts = [radiance(lo + step * (j + 0.5) / 5, rooms, random.Random(7 + j)) for j in range(5)]
            mean = [round(sum(p[c] for p in parts) / 5, 3) for c in range(3)]
            if max(mean) >= 0.02:
                rows.append('      {"above": %.2f, "radiance": [%s]}' % (lo, ", ".join("%.3f" % c for c in mean)))
        print(",\n".join(rows))
    else:
        for seed in [float(a) for a in args] or [0.53, 0.6, 0.7, 0.85, 0.95]:
            out = radiance(seed, rooms, random.Random(7))
            print("room %.4f  radiance %.3f %.3f %.3f" % (seed, *out))

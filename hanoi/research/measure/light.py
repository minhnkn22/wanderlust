"""How bright road, white walls and sky are on photographs under a closed sky, and on our own picture: linear luminance, the sRGB curve undone.

    python3 research/measure/light.py PHOTOGRAPHS [PICTURE]       # PHOTOGRAPHS: a folder with the files that light.json names, fetched from the pages it gives
    python3 research/measure/light.py PHOTOGRAPHS PICTURE 1.15 2.5   # and what 1.15 times the light with white at 2.5 would make of it

PICTURE is the view `shops-mall` of views.json: godot --path game --resolution 1280x720 -- --capture FOLDER shops-mall --views PATH/views.json
A wall is the upper quarter of the grey pixels of a front, for windows and palms are in its box as well. A telephone has a curve of its own, so nobody gets nearer than about.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

GREY = 0.18


def linear(path, wide):
    im = Image.open(path).convert("RGB")
    a = np.asarray(im.resize((wide, round(im.height * wide / im.width)), Image.LANCZOS)) / 255.0
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def luminance(a): return a @ [0.2126, 0.7152, 0.0722]


def read(a, row):
    y = luminance(a)
    cut = lambda b, what: what[b[1]:b[3], b[0]:b[2]]
    c, wall = cut(row["wall"], a).reshape(-1, 3), cut(row["wall"], y).ravel()
    grey = c.max(1) - c.min(1) < 0.22 * c.max(1)
    return [float(np.median(cut(row["road"], y))), float(np.percentile(wall[grey], 75)), float(np.median(cut(row["sky"], y)))]


def curve(x, contrast=1.35, white=16.29):
    """Godot's AgX for greys, with the numbers of lighting/light_rig.gd."""
    x = np.asarray(x, float)
    toe = (1 / GREY - 1) * GREY ** contrast
    slope = contrast * GREY ** (contrast - 1) * toe / (GREY ** contrast + toe) ** 2
    room, top = white - GREY, 1 - GREY
    bend, s = slope * room * room / top, x - GREY
    low = np.maximum(x, 1e-9) ** contrast
    return np.where(x < GREY, low / (low + toe), slope * s * (1 + s / bend) / (1 + slope * s / top) + GREY)


def say(name, r): print(f"{name:22s} road {r[0]:.3f}   wall {r[1]:.3f}   sky {r[2]:.3f}   wall to road {r[1] / r[0]:.2f}")


def main(folder, picture=None, more=None, white=None):
    book = json.loads(Path(__file__).with_name("light.json").read_text())
    got = []
    for row in book["photographs"]:
        got.append(read(linear(Path(folder) / row["file"], row["wide"]), row))
        say(row["name"], got[-1])
    say("middle", np.median(got, 0))
    if not picture: return
    a, row = linear(picture, book["ours"]["wide"]), book["ours"]
    say("ours", read(a, row))
    if more:
        light = np.geomspace(1e-5, 16, 4000)
        y = luminance(a)
        then = curve(np.interp(y, curve(light), light) * float(more), white=float(white or 16.29))
        say(f"light x {more}, white {white or 16.29}", read(a * (then / np.maximum(y, 1e-6))[..., None], row))


if __name__ == "__main__":
    if len(sys.argv) < 2: raise SystemExit(__doc__)
    main(*sys.argv[1:5])

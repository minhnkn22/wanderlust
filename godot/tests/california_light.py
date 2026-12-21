"""Measure the raw 720p native light study, with identical cameras and wave time."""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

old, new = map(Path, sys.argv[1:])
a, b = [json.loads((p / "metrics.json").read_text()) for p in (old, new)]
assert len(a) == len(b) == 15 and a.keys() == b.keys()
for key in a:
    for field in ("camera", "fov", "tiles"):
        assert a[key][field] == b[key][field], (key, field)


def frame(root, name):
    image = Image.open(root / (name + ".png")).convert("RGB")
    assert image.size == (1280, 720)
    return image


for name in ["gold", "sunset", "blue", "dawn", "mist", "moon", "rain"]:
    left, right = [frame(p, name) for p in (old, new)]
    delta = ImageStat.Stat(ImageChops.difference(left, right)).mean
    print(name, "RGB change", round(sum(delta) / 3, 2), "draw delta", b[name]["calls"] - a[name]["calls"])
    if name in ("rain", "moon"):
        assert sum(delta) / 3 < 2
    if name in ("gold", "sunset", "blue"):
        # Stay above the horizon and right of the boat in the Carbon framing.
        bright = [sum(view.crop((530, 0, 1160, 300)).convert("L").histogram()[245:]) for view in (left, right)]
        print("  near-white sky pixels", *bright)
        if name == "gold":
            assert bright[1] < bright[0]

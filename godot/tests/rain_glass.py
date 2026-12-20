"""Check the 1280x720 PNG pairs from rain_glass.gd before WebP encoding."""
import json
from pathlib import Path
import sys

from PIL import Image, ImageChops

root = Path(sys.argv[1])


def difference(stop, a, b):
    def read(name):
        with Image.open(root / f"{stop}-{name}.png") as image:
            assert image.size == (1280, 720)
            return image.convert("RGB")

    r, g, b = ImageChops.difference(read(a), read(b)).split()
    return ImageChops.lighter(r, ImageChops.lighter(g, b))


def changed(delta, box=None):
    area = delta.crop(box) if box else delta
    return sum(area.histogram()[4:])


def compare(stop):
    baseline = difference(stop, "base", "on")
    optics = difference(stop, "flat", "on")
    stroke = difference(stop, "out-flat", "out-on")
    guard = difference(stop, "unguarded", "on")
    wake = (570, 210, 665, 280)
    outside = (400, 190, 480, 240)
    counts = {
        "baseline": changed(baseline),
        "optics": changed(optics),
        "guard": changed(guard),
        "guard_near_mirror": changed(guard, (810, 50, 1070, 152)),
        "wake": [changed(d, wake) for d in (optics, stroke)],
        "outside": [changed(d, outside) for d in (optics, stroke)],
        "lower_cabin": max(changed(d, (0, 380, 1280, 720)) for d in (baseline, optics, stroke)),
        "mirror_interior": max(changed(d, (840, 72, 1030, 124)) for d in (baseline, optics, stroke)),
        "pause": changed(difference(stop, "out-on", "paused-on")),
        "dry": changed(difference(stop, "dry-base", "dry-on")),
    }
    print(stop, counts)
    assert counts["baseline"] > 5000 and counts["optics"] > 1000
    assert counts["guard_near_mirror"] > 10
    assert counts["lower_cabin"] <= 5 and counts["mirror_interior"] <= 5
    assert counts["wake"][0] > 60 and counts["wake"][1] < counts["wake"][0] / 5
    assert counts["outside"][0] > 50 and abs(counts["outside"][0] - counts["outside"][1]) <= 5
    assert counts["pause"] <= 5 and counts["dry"] <= 5
    return counts


pixels = {stop: compare(stop) for stop in ("shop", "pier")}
(root / "pixels.json").write_text(json.dumps(pixels, indent=2) + "\n")

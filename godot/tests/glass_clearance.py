"""Check matched full-scene frames against the CPU projection at 1280 × 720."""

import json
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageFilter

root = Path(sys.argv[1])


def load(name, mode="RGB"):
    with Image.open(root / (name + ".png")) as image:
        assert image.size == (1280, 720)
        return image.convert(mode)


def delta(a, b):
    r, g, b = ImageChops.difference(a, b).split()
    return ImageChops.lighter(r, ImageChops.lighter(g, b)).point(lambda x: 255 if x >= 4 else 0)


def count(mask):
    return mask.histogram()[255]


def compare(site, pose):
    label = f"clearance-{site}-{pose}"
    door, bare, tint, on = (load(label + "-" + variant) for variant in ("door", "bare", "tint", "on"))
    # The same shader on the old door must retain the forward mirror image.
    mirror = count(delta(door, on).crop((1145, 470, 1280, 570)))
    assert mirror <= 5, (label, "mirror", mirror)
    region = "closed" if pose == "return" else pose
    exposed = Image.new("L", on.size) if pose == "open" else load("glass-" + region, "L")
    # Ignore a one-pixel MSAA fringe only at the boundary of the CPU mask.
    core = exposed.filter(ImageFilter.MinFilter(3))
    fringe = exposed.filter(ImageFilter.MaxFilter(3))
    counts = {"mirror": mirror}
    for key, change in [("tint", delta(bare, tint)), ("rain", delta(tint, on))]:
        inside = count(ImageChops.multiply(change, core))
        outside = ImageChops.subtract(change, fringe)
        # Only x < 465 is exclusively the new area. The original door sits
        # farther right. Fully open must leave the entire frame unchanged.
        blocked = count(outside if pose == "open" else outside.crop((0, 0, 465, 720)))
        assert blocked <= 5, (label, key, "over trim or air", blocked)
        if pose != "open":
            assert inside > count(core) * (0.25 if key == "tint" else 0.01), (label, key, inside)
        counts[key] = {"changed": inside, "blocked": blocked}
    print(label, counts)
    return counts


results = {}
for stop in ("shop", "pier"):
    for hour in (11, 21):
        site = f"{stop}-{hour}"
        results[site] = {pose: compare(site, pose) for pose in ("closed", "half", "open", "raising", "return")}
(root / "glass-clearance.json").write_text(json.dumps(results, indent=2) + "\n")

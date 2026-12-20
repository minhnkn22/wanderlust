"""Measure the isolated 1280 × 720 pairs from cabin_rain.gd before compression."""

import json
from pathlib import Path
import sys

from PIL import Image, ImageChops

root = Path(sys.argv[1])


def delta(label, variant="base"):
    def read(key):
        with Image.open(root / f"{label}-{key}.png") as frame:
            assert frame.size == (1280, 720)
            return frame.convert("RGB")

    r, g, b = ImageChops.difference(read("on"), read(variant)).split()
    return ImageChops.lighter(r, ImageChops.lighter(g, b)).point(lambda x: 255 if x >= 4 else 0)


def compare(site):
    # Keep the fixed seat, B-pillar, roof trim and hatch headrests outside
    # these bounds. Looking down still shows a sliver of glass at top left.
    bounds = {
        "Driver": (465, 30, 1280, 685),
        "Passenger": (110, 145, 830, 485),
        "RearLeft": (350, 130, 710, 685),
        "RearRight": (435, 130, 650, 485),
        "Roof": (0, 0, 1280, 600),
        "Hatch": (335, 205, 935, 410),
        "half": (465, 375, 1280, 685),
        "rear-open": (350, 130, 710, 685),
        "closed": (465, 30, 1280, 685),
        "inward": (390, 78, 1280, 470),
        "down": (0, 0, 80, 110),
    }
    counts = {}
    for pose, box in bounds.items():
        label = f"{site}-{pose}"
        mask = delta(label)
        total = mask.histogram()[255]
        outside = total - mask.crop(box).histogram()[255]
        assert outside <= 5, (label, outside, mask.getbbox())
        assert total > 1000 or pose == "down", (label, total)
        counts[pose] = {"changed": total, "outside": outside}
        if pose[0].isupper():
            optical = delta(label, "flat").histogram()[255]
            # Uniform night sky has no measurable displaced detail.
            assert optical > 50 or (site == "night" and pose == "Roof"), (label, optical)
            counts[pose]["displaced"] = optical
        if pose == "Passenger":
            assert mask.crop((0, 0, 215, 250)).histogram()[255] <= 5, "Across A-pillar"
        if pose == "Hatch":
            assert mask.crop((0, 320, 450, 720)).histogram()[255] <= 5, "Rear headrest"
        if pose == "inward":
            assert mask.crop((585, 265, 1040, 290)).histogram()[255] <= 5, "Headliner"
            assert mask.crop((865, 370, 1150, 545)).histogram()[255] <= 5, "Front headrest"
            assert mask.crop((780, 310, 813, 418)).histogram()[255] <= 5, "B-pillar"
            assert mask.crop((0, 490, 1280, 720)).histogram()[255] <= 5, "Driver and display"
    assert counts["half"]["changed"] < counts["Driver"]["changed"] * 0.7
    for pose in ("front", "front-up", "open", "lean", "outside", "dry"):
        count = delta(f"{site}-{pose}").histogram()[255]
        assert count <= 5, (site, pose, count)
        counts[pose] = {"changed": count}
    print(site, counts)
    return counts


pixels = {site: compare(site) for site in ("shop", "pier", "night")}
(root / "cabin-pixels.json").write_text(json.dumps(pixels, indent=2) + "\n")

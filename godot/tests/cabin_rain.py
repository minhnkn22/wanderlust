"""Measure the isolated 1280 × 720 pairs from cabin_rain.gd before compression."""

import json
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageFilter

root = Path(sys.argv[1])


def delta(label, variant="base"):
    def read(key):
        with Image.open(root / f"{label}-{key}.png") as frame:
            assert frame.size == (1280, 720)
            return frame.convert("RGB")

    r, g, b = ImageChops.difference(read("on"), read(variant)).split()
    return ImageChops.lighter(r, ImageChops.lighter(g, b)).point(lambda x: 255 if x >= 4 else 0)


def outside_count(mask, pose, box):
    # Only the added glass inside the unobstructed ray mask is eligible.
    # Keep the original test unchanged for old captures without these files.
    outside = mask.histogram()[255] - mask.crop(box).histogram()[255]
    if pose not in ("Driver", "half", "closed") or not outside:
        return outside
    half = pose == "half"
    path = root / ("glass-half.png" if half else "glass-closed.png")
    if not path.exists():
        return outside
    with Image.open(path) as image:
        assert image.mode == "L" and image.size == mask.size
        bounds = (393, 423, 492, 678) if half else (360, 38, 501, 678)
        assert image.getbbox() == bounds, (pose, image.getbbox())
        assert image.histogram()[255] == (21498 if half else 67728)
        allowed = image.point(lambda v: 255 if v == 255 else 0)
    # Match glass_clearance.py: a pixel-centre ray can miss a covered
    # MSAA subsample on the silhouette. Restrict the fringe to one pixel.
    remaining = ImageChops.subtract(mask, allowed.filter(ImageFilter.MaxFilter(3)))
    return remaining.histogram()[255] - remaining.crop(box).histogram()[255]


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
        # Over-shoulder view includes the wet roof at the top edge.
        "inward": (280, 0, 1280, 470),
        "down": (0, 0, 80, 110),
    }
    counts = {}
    for pose, box in bounds.items():
        label = f"{site}-{pose}"
        mask = delta(label)
        total = mask.histogram()[255]
        outside = outside_count(mask, pose, box)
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
            assert mask.crop((990, 410, 1275, 585)).histogram()[255] <= 5, "Front headrest"
            assert mask.crop((795, 310, 828, 418)).histogram()[255] <= 5, "B-pillar"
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

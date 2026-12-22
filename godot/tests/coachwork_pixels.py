"""Probe raw 1280x720 Metal frames from coachwork_views.gd, before compression."""
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageStat


def frame(path, name):
    with Image.open(path / (name + ".png")) as source:
        assert source.size == (1280, 720)
        return source.convert("RGB")


for path in map(Path, sys.argv[1:]):
    # A clear hole exposes alternating white headrests and dark cabin. The
    # reflective layer should subdue that contrast without turning black.
    for name in ("roof", "wet"):
        patch = frame(path, name).crop((540, 226, 680, 287)).convert("L")
        stats = ImageStat.Stat(patch)
        print(path.name, name, "luma %.2f spread %.2f" % (stats.mean[0], stats.stddev[0]))
        assert 20 < stats.mean[0] < 160 and stats.stddev[0] < (40 if name == "roof" else 15)
    # Front door opening must change the view of the driver.
    difference = ImageChops.difference(frame(path, "shop"), frame(path, "open"))
    delta = sum(ImageStat.Stat(difference.crop((700, 300, 760, 339))).mean) / 3
    print(path.name, "opening RGB delta %.2f" % delta)
    assert delta > 12

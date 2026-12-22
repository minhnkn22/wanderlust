"""The paths from shore_walk.gd must leave observable prints on the ground."""
from pathlib import Path
import sys

from PIL import Image, ImageChops


def changed(a, b):
    return sum(ImageChops.difference(a, b).convert("L").histogram()[10:])


root = Path(sys.argv[1])
for beach in ("carbon", "pier"):
    on, off, repeat = (Image.open(root / f"{beach}-{suffix}.png").convert("RGB")
                       for suffix in ("on", "off", "repeat"))
    if not on.size == off.size == repeat.size == (1280, 720):
        sys.exit("Wrong viewport")
    ground = (500, 350, 1220, 715)
    control = (0, 0, 320, 240)
    prints = changed(on.crop(ground), off.crop(ground))
    elsewhere = changed(on.crop(control), off.crop(control))
    drift = changed(on, repeat)
    print(beach, "footprint pixels", prints, "control", elsewhere, "repeat drift", drift)
    if prints <= 500 or elsewhere >= 100 or drift >= 100:
        sys.exit("Unstable footprint comparison")

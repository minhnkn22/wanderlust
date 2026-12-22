"""Check original 720p Metal samples from living_coast.gd without compression."""
from pathlib import Path
import sys
from PIL import Image, ImageChops

root = Path(sys.argv[1])
for name, box in [
    ("brush", (720, 380, 1200, 670)),
    ("palm", (370, 115, 610, 306)),
    ("pier", (500, 350, 1220, 715)),
    ("carbon", (500, 350, 1220, 715)),
]:
    reference = "0" if name in ("brush", "palm") else "off"
    a = Image.open(root / f"{name}-2.png").convert("RGB")
    b = Image.open(root / f"{name}-{reference}.png").convert("RGB")
    assert a.size == b.size == (1280, 720)
    diff = ImageChops.difference(a, b).convert("L")
    changed = sum(diff.crop(box).histogram()[10:])
    control = sum(diff.crop((0, 0, 320, 240)).histogram()[10:])
    print(name, "changed", changed, "control", control)
    assert changed > 500 and control < 100, name

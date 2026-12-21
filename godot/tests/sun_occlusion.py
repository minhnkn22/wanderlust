"""Check the sun's actual shadow contribution against a shadow-disabled control."""
from pathlib import Path
import sys

from PIL import Image, ImageStat


def patches(path, y, xs):
    with Image.open(path) as frame:
        if frame.size != (1280, 720):
            raise ValueError("Expected a 1280 by 720 capture")
        gray = frame.convert("L")
        return [ImageStat.Stat(gray.crop((x, y, x + 40, y + 40))).mean[0] for x in xs]


views, controls = map(Path, sys.argv[1:])
for name, y, xs, threshold in (("bench", 280, (40, 480), 45), ("front", 640, (0, 160), 15)):
    packaged = patches(views / f"{name}.png", y, xs)
    on, off, repeat = (patches(controls / f"{name}-{mode}.png", y, xs)
                       for mode in ("on", "off", "repeat"))
    for actual in (packaged, repeat):
        if any(abs(a-b) > 3 for a, b in zip(on, actual)):
            sys.exit(f"{name} packaged or repeated view differs from shadow-on control")
    lit, shaded = (a-b for a, b in zip(off, on))
    print(f"{name} shadow reduction in display codes: lit {lit:.1f}, shaded {shaded:.1f}")
    if shaded < threshold or shaded-lit < threshold or packaged[0] <= packaged[1]:
        sys.exit(f"{name} lost directional shading")

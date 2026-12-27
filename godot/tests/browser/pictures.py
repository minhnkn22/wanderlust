"""Does the browser still show what the full game shows?  python3 pictures.py PICTURES REFERENCE [--sheet OUT.webp]

PICTURES come from try.mjs with VIEWS and HOUR (0-17698.png and so on), REFERENCE holds the same names from the full renderer as WebP (records/runs/engines/browser/views/HOUR).
Four things are held against each other in each of 12 x 7 fields: how light, how colourful, how rough it is from one point to the next, and how strongly thin lines lie across it. The first two
find a sky that is one flat grey; roughness finds leaves pulled into sheets; the lines are the rings on a road. A few fields may differ, since leaves move and people walk. Rings fill a whole row
of fields, and all other things that lie across, such as a roof, only some of it.

--itself spoils the reference in these ways and says whether each is found. The rings were also tried on the page of 27 December 2026 that had them: 8 of 12 fields in a row, now none.
"""
import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

WIDE, HIGH, ACROSS, DOWN = 720, 405, 12, 7
# The browser has no glow, so near a low sun it is darker. A field differs from these on: L*, a* and b* together, and the share of the roughness. So many of 84 fields may.
LIGHT, COLOUR, ROUGH, MANY = 11.0, 7.0, 2.2, 8
# And so many times stronger may lines across the picture be, except in so many of the 12 fields of a row.
LINES, ROW = 2.0, 5


def lab(im):
    c = np.asarray(im, float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / [0.9505, 1.0, 1.089]
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def picture(path):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    t = min(h, w * 9 // 16)
    return im.crop((0, (h - t) // 2, w, (h - t) // 2 + t)).resize((WIDE, HIGH), Image.LANCZOS)


def fields(im):
    def mean(a):
        a = a[: HIGH // DOWN * DOWN]
        return a.reshape(DOWN, HIGH // DOWN, ACROSS, WIDE // ACROSS, -1).mean((1, 3))
    colours = mean(lab(im))
    grey = im.convert("L")
    # Finer than leaves and broader than a point of the screen.
    band = np.asarray(grey.filter(ImageFilter.GaussianBlur(1.5)), float) - np.asarray(grey.filter(ImageFilter.GaussianBlur(5)), float)
    return colours, np.sqrt(mean(band[..., None] ** 2))[..., 0]


def lines(im):
    """Averaged along the row, leaves and gravel vanish and what lies across the picture stays."""
    a = np.asarray(im.convert("L").resize((960, 540), Image.LANCZOS), float)

    def mean(a, n):
        sums = np.cumsum(np.pad(a, ((0, 0), (n // 2 + 1, n // 2)), mode="edge"), 1)
        return (sums[:, n:] - sums[:, :-n]) / n
    a = mean(a, 41)
    a = a - mean(a.T, 9).T
    return np.sqrt((a[:539].reshape(DOWN, 77, ACROSS, 80) ** 2).mean((1, 3)))


def compare(x, y):
    (cx, rx), (cy, ry) = fields(x), fields(y)
    light, colour = np.abs(cx[..., 0] - cy[..., 0]), np.hypot(*np.moveaxis(cx[..., 1:] - cy[..., 1:], -1, 0))
    rough = (np.maximum(rx, ry) + 1.5) / (np.minimum(rx, ry) + 1.5)
    across = ((lines(x) + 0.3) / (lines(y) + 0.3) > LINES).sum(1).max()
    off = [int((light > LIGHT).sum()), int((colour > COLOUR).sum()), int((rough > ROUGH).sum()), int(across)]
    said = f"light {np.median(light):.1f} and {light.max():.0f} at most, colour {np.median(colour):.1f} and {colour.max():.0f}, roughness {np.median(rough):.2f} and {rough.max():.1f}; fields that differ {off[:3]}, lines across {across} in a row"
    return max(off[:3]) <= MANY and across <= ROW, said


def itself(names):
    """Each fault has to be found in at least one view, and a little noise in none."""
    y, x = np.mgrid[:HIGH, :WIDE]
    faults = {
        "noise": lambda a: a + np.random.default_rng(1).normal(0, 3, a.shape),
        "rings": lambda a: np.where((y > HIGH * 0.6)[..., None], a + 2.5 * np.sin(np.hypot(x - WIDE / 2, (y - HIGH * 0.4) * 9) / 7)[..., None], a),
        "a flat sky": lambda a: np.minimum(a, 170),
        "violet": lambda a: np.where((y > HIGH * 0.8)[..., None], a + [12, -8, 16], a),
        "sheets": lambda a: np.where((x > WIDE * 0.7)[..., None], np.asarray(Image.fromarray(a.astype("uint8")).filter(ImageFilter.GaussianBlur(9)), float), a)}
    fine = True
    for name, spoil in faults.items():
        found = 0
        for path in names:
            good = picture(path)
            found += not compare(Image.fromarray(np.clip(spoil(np.asarray(good, float)), 0, 255).astype("uint8")), good)[0]
        right = found == 0 if name == "noise" else found > 0
        fine &= right
        print(f"{name}: found in {found} of {len(names)}{'' if right else ', WRONG'}")
    print("PASS pictures themselves" if fine else "FAILED pictures themselves")
    sys.exit(0 if fine else 1)


def main():
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("--itself", action="store_true")
    ask.add_argument("pictures", type=Path, nargs="?")
    ask.add_argument("reference", type=Path)
    ask.add_argument("--sheet", type=Path)
    a = ask.parse_args()
    names = sorted(a.reference.glob("*.webp"))
    if not names:
        sys.exit("No reference")
    if a.itself:
        itself(names)
    bad, rows = [], []
    for want in names:
        have = a.pictures / (want.stem + ".png")
        if not have.exists():
            bad.append(want.stem)
            print(f"{want.stem}: no picture")
            continue
        x, y = picture(have), picture(want)
        ok, said = compare(x, y)
        if not ok:
            bad.append(want.stem)
        print(f"{want.stem}: {'ok' if ok else 'DIFFERS'}, {said}")
        rows.append((x, y))
    if a.sheet and rows:
        sheet = Image.new("RGB", (WIDE * 2, HIGH * len(rows)))
        for i, (x, y) in enumerate(rows):
            sheet.paste(x, (0, HIGH * i))
            sheet.paste(y, (WIDE, HIGH * i))
        sheet.save(a.sheet, quality=80)
    print("FAILED pictures: " + ", ".join(bad) if bad else "PASS pictures")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()

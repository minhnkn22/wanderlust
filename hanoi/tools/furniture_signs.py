"""Draws the road signs and street names of Ocean Park into one picture: called by furniture.py.

Shapes and colours of QCVN 41:2024/BGTVT as remembered and as research/ground.json gives them (round and triangle 0.70 m). The figures are
redrawn, not copied. Letters are Liberation Sans Bold (SIL OFL 1.1), a stand-in for the standard's own.
"""
import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

# In the repository, for a Mac has none of the usual ones of Linux.
FONT = str(Path(__file__).resolve().parent.parent / "sources/fonts/LiberationSans-Bold.ttf")
RED, BLUE, WHITE, YELLOW, BLACK, GREEN = (190, 24, 32), (14, 70, 150), (240, 240, 236), (246, 196, 26), (22, 22, 24), (16, 122, 84)
FINE = 3
CELL = 256
WIDE = 2048


class Sheet:
    def __init__(self):
        self.cells, self.rows = [], {}

    def add(self, name, image): self.cells.append((name, image))

    def picture(self):
        """Square cells first, then name plates, packed in rows. Returns the picture and {name: [u, v, width, height, metres...]}."""
        x = y = high = 0
        spots = []
        for name, im in sorted(self.cells, key=lambda c: -c[1].size[1]):
            w, h = im.size
            if x + w > WIDE: x, y, high = 0, y + high, 0
            spots.append((name, im, x, y))
            x, high = x + w, max(high, h)
        deep = math.ceil((y + high) / 64) * 64
        page = Image.new("RGBA", (WIDE, deep))
        for name, im, x, y in spots:
            page.paste(im, (x, y))
            self.rows[name] = [x / WIDE, y / deep, im.size[0] / WIDE, im.size[1] / deep]
        # Drawn twice as large as it is kept: 2 cm of a street sign are still two dots, and the page takes 12 MB in place of 49.
        page = page.resize((WIDE // 2, deep // 2), Image.LANCZOS)
        return np.asarray(page).astype(np.float32) / 255, self.rows


def blank(w=CELL, h=CELL, tone=None):
    im = Image.new("RGBA", (w * FINE, h * FINE), (*tone, 255) if tone else (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


# Three quarters of a cell are enough: a sign is 0.7 m wide.
def done(im): return im.resize((im.size[0] * 3 // 4 // FINE, im.size[1] * 3 // 4 // FINE), Image.LANCZOS)


def ring(tone=RED, inner=WHITE, thick=0.115):
    im, d = blank()
    s = CELL * FINE
    d.ellipse([2, 2, s - 3, s - 3], fill=(*WHITE, 255))
    d.ellipse([0.015 * s, 0.015 * s, 0.985 * s, 0.985 * s], fill=(*tone, 255))
    d.ellipse([thick * s, thick * s, (1 - thick) * s, (1 - thick) * s], fill=(*inner, 255))
    return im, d, s


def words(d, text, middle, high, tone, wide=None):
    """Text in the middle of a spot, squeezed if it must be."""
    size = int(high)
    while True:
        font = ImageFont.truetype(FONT, size)
        a = d.textbbox((0, 0), text, font=font)
        if wide is None or a[2] - a[0] <= wide or size < 12: break
        size = int(size * 0.95)
    d.text((middle[0] - (a[0] + a[2]) / 2, middle[1] - (a[1] + a[3]) / 2), text, font=font, fill=(*tone, 255))


def walker(d, x, y, s, tone, turn=1):
    """A person who walks, about `s` tall, its feet at (x, y)."""
    p = lambda a, b: (x + turn * a * s, y - b * s)
    line = lambda pts, w: (d.line([p(*q) for q in pts], fill=(*tone, 255), width=int(w * s), joint="curve"), [d.ellipse([p(*q)[0] - w * s / 2, p(*q)[1] - w * s / 2, p(*q)[0] + w * s / 2, p(*q)[1] + w * s / 2], fill=(*tone, 255)) for q in pts])
    c = p(0.03, 0.91)
    d.ellipse([c[0] - 0.085 * s, c[1] - 0.085 * s, c[0] + 0.085 * s, c[1] + 0.085 * s], fill=(*tone, 255))
    line([(0.02, 0.74), (-0.02, 0.45)], 0.17)
    line([(0.0, 0.45), (0.12, 0.25), (0.1, 0.04), (0.17, 0.03)], 0.09)
    line([(-0.02, 0.45), (-0.08, 0.24), (-0.22, 0.05)], 0.09)
    line([(0.04, 0.74), (0.17, 0.56), (0.27, 0.6)], 0.06)
    line([(-0.02, 0.74), (-0.16, 0.58), (-0.15, 0.44)], 0.06)


def arrow(d, a, b, w, tone, head=2.6):
    a, b = np.array(a, float), np.array(b, float)
    ahead = (b - a) / np.linalg.norm(b - a)
    side = np.array([-ahead[1], ahead[0]])
    neck = b - ahead * w * head * 0.9
    d.polygon([tuple(v) for v in (a + side * w / 2, neck + side * w / 2, neck + side * w * head / 2, b, neck - side * w * head / 2, neck - side * w / 2, a - side * w / 2)], fill=(*tone, 255))


def signs():
    sheet = Sheet()
    # P.102 no entry
    im, d, s = ring(RED, RED)
    d.rectangle([0.18 * s, 0.41 * s, 0.82 * s, 0.59 * s], fill=(*WHITE, 255))
    sheet.add("no_entry", done(im))
    for v in (20, 30, 40, 50):
        im, d, s = ring()
        words(d, str(v), (s / 2, s / 2), 0.56 * s, BLACK)
        sheet.add(f"limit_{v}", done(im))
    # P.130 no stopping, P.131a no parking
    for name, cross in (("no_stopping", True), ("no_parking", False)):
        im, d, s = ring(RED, BLUE)
        r = 0.385 * s
        for turn in ((1, -1) if cross else (1,)):
            a = r * 0.98 * math.sqrt(0.5)
            d.line([s / 2 - a, s / 2 - turn * a, s / 2 + a, s / 2 + turn * a], fill=(*RED, 255), width=int(0.1 * s))
        sheet.add(name, done(im))
    # R.303 roundabout, R.302a keep right
    im, d, s = ring(BLUE, BLUE)
    for k in range(3):
        a0 = k * 2 * math.pi / 3
        pts = [(s / 2 + 0.27 * s * math.cos(a0 - t), s / 2 + 0.27 * s * math.sin(a0 - t)) for t in np.linspace(0.25, 1.45, 14)]
        d.line(pts, fill=(*WHITE, 255), width=int(0.085 * s), joint="curve")
        arrow(d, pts[-2], np.array(pts[-1]) + 5.5 * (np.array(pts[-1]) - np.array(pts[-2])) * 0.6, 0.085 * s, WHITE)
    sheet.add("roundabout", done(im))
    im, d, s = ring(BLUE, BLUE)
    arrow(d, (0.3 * s, 0.26 * s), (0.72 * s, 0.75 * s), 0.12 * s, WHITE)
    sheet.add("keep_right", done(im))
    # I.423 crossing
    im, d = blank(tone=BLUE)
    s = CELL * FINE
    d.rectangle([0.02 * s, 0.02 * s, 0.98 * s, 0.98 * s], outline=(*WHITE, 255), width=int(0.018 * s))
    d.polygon([(0.5 * s, 0.14 * s), (0.12 * s, 0.82 * s), (0.88 * s, 0.82 * s)], fill=(*WHITE, 255))
    walker(d, 0.49 * s, 0.76 * s, 0.42 * s, BLACK)
    for k in range(6): d.rectangle([(0.2 + 0.105 * k) * s, 0.765 * s, (0.25 + 0.105 * k) * s, 0.80 * s], fill=(*BLACK, 255))
    sheet.add("crossing", done(im))
    # I.408 parking
    im, d = blank(tone=BLUE)
    d.rectangle([0.02 * s, 0.02 * s, 0.98 * s, 0.98 * s], outline=(*WHITE, 255), width=int(0.018 * s))
    words(d, "P", (s / 2, s / 2), 0.78 * s, WHITE)
    sheet.add("parking", done(im))
    # W.225 children, W.207 junction with a lesser street
    for name in ("children", "junction"):
        im, d = blank()
        tri = lambda k: [(s / 2, k * 1.5 * s), ((0.01 + k) * s, (0.93 - 0.55 * k) * s), ((0.99 - k) * s, (0.93 - 0.55 * k) * s)]
        d.polygon([(0.5 * s, 0.03 * s), (0.0, 0.93 * s), (s, 0.93 * s)], fill=(*RED, 255))
        d.polygon([(0.5 * s, 0.2 * s), (0.13 * s, 0.86 * s), (0.87 * s, 0.86 * s)], fill=(*YELLOW, 255))
        if name == "children":
            walker(d, 0.42 * s, 0.8 * s, 0.4 * s, BLACK)
            walker(d, 0.6 * s, 0.8 * s, 0.33 * s, BLACK)
        else:
            d.rectangle([0.46 * s, 0.4 * s, 0.54 * s, 0.8 * s], fill=(*BLACK, 255))
            d.rectangle([0.34 * s, 0.6 * s, 0.66 * s, 0.64 * s], fill=(*BLACK, 255))
        sheet.add(name, done(im))
    # I.434a bus stop
    im, d = blank(tone=BLUE)
    d.rectangle([0.02 * s, 0.02 * s, 0.98 * s, 0.98 * s], outline=(*WHITE, 255), width=int(0.018 * s))
    d.rectangle([0.12 * s, 0.14 * s, 0.88 * s, 0.86 * s], fill=(*WHITE, 255))
    d.rounded_rectangle([0.2 * s, 0.3 * s, 0.8 * s, 0.64 * s], 0.05 * s, fill=(*BLACK, 255))
    for k in range(4): d.rectangle([(0.24 + 0.14 * k) * s, 0.35 * s, (0.35 + 0.14 * k) * s, 0.47 * s], fill=(*WHITE, 255))
    for x in (0.33, 0.67): d.ellipse([(x - 0.06) * s, 0.58 * s, (x + 0.06) * s, 0.7 * s], fill=(*BLACK, 255), outline=(*WHITE, 255), width=int(0.015 * s))
    sheet.add("bus", done(im))
    # Back of every plate, and the screen of a charger
    im, d = blank(64, 64, (128, 130, 132))
    sheet.add("back", done(im))
    im, d = blank(128, 256, (22, 26, 30))
    d.rectangle([10, 10, 128 * FINE - 10, 120 * FINE], fill=(18, 96, 74, 255))
    words(d, "100%", (64 * FINE, 60 * FINE), 90, WHITE)
    words(d, "VINFAST", (64 * FINE, 160 * FINE), 60, WHITE, 110 * FINE)
    sheet.add("charger", done(im))
    return sheet


def name_plate(sheet, name):
    """White letters on blue in a white line, as street names are written in Hanoi. `ĐƯỜNG` above in small letters where the name has it."""
    im, d = blank(512, 160, BLUE)
    w, h = im.size
    d.rectangle([10, 10, w - 11, h - 11], outline=(*WHITE, 255), width=9)
    kind, rest = ("ĐƯỜNG", name[6:]) if name.startswith("Đường ") else ("PHỐ", name[4:]) if name.startswith("Phố ") else ("", name)
    if kind: words(d, kind, (w / 2, 0.24 * h), 0.2 * h, WHITE)
    words(d, rest.upper(), (w / 2, (0.62 if kind else 0.5) * h), (0.44 if kind else 0.5) * h, WHITE, 0.88 * w)
    sheet.add("name " + name, done(im))


def stop_plate(sheet, name, routes):
    im, d = blank(512, 256, WHITE)
    w, h = im.size
    d.rectangle([0, 0, w, 0.3 * h], fill=(*GREEN, 255))
    words(d, "ĐIỂM DỪNG XE BUÝT", (w / 2, 0.15 * h), 0.17 * h, WHITE, 0.9 * w)
    words(d, name, (w / 2, 0.48 * h), 0.17 * h, BLACK, 0.92 * w)
    words(d, routes, (w / 2, 0.78 * h), 0.2 * h, GREEN, 0.9 * w)
    sheet.add("stop " + name, done(im))

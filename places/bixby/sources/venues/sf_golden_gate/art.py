"""The hotel's own pictures, all drawn here by rule, none taken from anywhere: art.py OUT [TOWN]

  carpet.png   a dark green carpet with a lattice of small cream dots, one metre a tile (I: the hotel's rooms have such a one)
  cane.png     woven cane for the wicker chairs, 40 cm a tile
  marble.png   brown marble with pale veins for the fire's surround (I: its colour)
  toile.png    yellow cloth with a small blue sprig, for the curtains (I: yellow curtains with a blue pattern)
  grain.png    straight dark wood, a metre a tile, for an engine that has no scan
  print_a.png  a red suspension bridge at dusk
  print_b.png  a coast road over a concrete arch
  print_c.png  a plan of the block, from the outlines the town was built from (TOWN/changes.json: the city's, DataSF, PDDL)

V: what the three prints show. The hotel's walls carry landscapes in gilt frames; these are ours.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = Path(sys.argv[1])
town = Path(sys.argv[2]) if len(sys.argv) > 2 else None
out.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(775)


def noise(n, cells, seed=0, tile=True):
    """Smooth noise of n by n points that repeats, `cells` bumps across."""
    r = np.random.default_rng(seed)
    g = r.random((cells, cells))
    x = np.arange(n) * cells / n
    i, f = x.astype(int), x - x.astype(int)
    f = f * f * (3 - 2 * f)
    j = (i + 1) % cells
    a = g[i][:, i] * (1 - f)[None, :] + g[i][:, j] * f[None, :]
    b = g[j][:, i] * (1 - f)[None, :] + g[j][:, j] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def cloud(n, seed=0, octaves=5, first=4):
    return sum(noise(n, first * 2 ** k, seed + k) / 2 ** k for k in range(octaves)) / (2 - 2 ** (1 - octaves))


def save(name, a):
    Image.fromarray(np.clip(a, 0, 255).astype("u1")).save(out / name, optimize=True)


# ---- carpet: 256 points a metre
n = 256
y, x = np.mgrid[:n, :n] / n
base = np.array([34, 52, 46], float)
a = base * (0.86 + 0.28 * cloud(n, 1, 4, 32))[..., None]
for step, r, tone in ((8, 0.011, [214, 200, 150]), (8, 0.005, [150, 60, 50])):
    u, v = (x * step) % 1, (y * step) % 1
    if r < 0.01: u, v = (u + 0.5) % 1, (v + 0.5) % 1
    d = np.hypot(u - 0.5, v - 0.5) / step
    a = np.where((d < r)[..., None], np.array(tone, float) * (0.85 + 0.15 * cloud(n, 3, 2, 64))[..., None], a)
# The lattice between the dots, a shade lighter than the ground.
lattice = np.minimum(np.abs(((x + y) * 8) % 1 - 0.5), np.abs(((x - y) * 8) % 1 - 0.5)) < 0.02
a = np.where(lattice[..., None], a * 1.22, a)
save("carpet.png", a)

# ---- cane: over and under, 128 points for 40 cm
n = 128
y, x = np.mgrid[:n, :n] / n
k = 16
u, v = (x * k) % 1, (y * k) % 1
over = ((np.floor(x * k) + np.floor(y * k)) % 2) == 0
strand = np.where(over, np.sin(u * np.pi), np.sin(v * np.pi))
gap = np.where(over, np.abs(v - 0.5) > 0.42, np.abs(u - 0.5) > 0.42)
tone = 150 + 95 * strand ** 0.7
tone = np.where(gap, 70, tone)
save("cane.png", np.stack([tone, tone * 0.97, tone * 0.9], -1))

# ---- marble
n = 256
warp = cloud(n, 11, 4, 2)
veins = np.abs(np.sin((np.mgrid[:n, :n][1] / n * 5 + warp * 7) * np.pi))
fine = np.abs(np.sin((np.mgrid[:n, :n][0] / n * 9 + cloud(n, 12, 4, 4) * 9) * np.pi))
body = np.array([142, 88, 70], float) * (0.75 + 0.5 * cloud(n, 13, 5, 3))[..., None]
pale = np.array([226, 208, 190], float)
a = body + (pale - body) * (np.clip(1 - veins * 9, 0, 1) * 0.8 + np.clip(1 - fine * 14, 0, 1) * 0.35)[..., None]
save("marble.png", a)

# ---- toile
n = 128
a = np.array([232, 206, 120], float) * (0.94 + 0.12 * cloud(n, 21, 3, 32))[..., None] * np.ones((n, n, 1))
img = Image.fromarray(a.astype("u1"))
d = ImageDraw.Draw(img)
for cx, cy in ((32, 32), (96, 96)):
    for t in np.linspace(0, 2 * np.pi, 7)[:-1]:
        px, py = cx + 11 * np.cos(t), cy + 11 * np.sin(t)
        d.ellipse([px - 5, py - 3, px + 5, py + 3], fill=(96, 118, 150))
    d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=(70, 92, 130))
    d.line([cx, cy + 6, cx - 6, cy + 26], fill=(96, 124, 110), width=2)
img.filter(ImageFilter.GaussianBlur(0.6)).save(out / "toile.png", optimize=True)

# ---- grain
n = 256
ring = cloud(n, 31, 4, 3)
lines = 0.5 + 0.5 * np.sin((np.mgrid[:n, :n][1] / n * 46 + ring * 9) * np.pi)
tone = 0.72 + 0.2 * lines + 0.16 * (cloud(n, 32, 4, 24) - 0.5)
pores = noise(n, 128, 33) > 0.86
tone = np.where(pores, tone * 0.8, tone)
save("grain.png", np.stack([tone * 255, tone * 236, tone * 208], -1))


def sky(w, h, top, low):
    t = (np.arange(h) / h)[:, None, None]
    return np.array(top, float) * (1 - t) + np.array(low, float) * t + np.zeros((h, w, 3))


# ---- print_a: a red suspension bridge at dusk
w, h = 384, 288
a = sky(w, h, [58, 86, 140], [246, 168, 104])
a += (cloud(384, 41, 5, 3)[:h, :w, None] - 0.5) * 50
img = Image.fromarray(np.clip(a, 0, 255).astype("u1"))
d = ImageDraw.Draw(img)
horizon = 178
d.polygon([(0, horizon - 22), (70, horizon - 46), (150, horizon - 20), (230, horizon - 8), (384, horizon - 30), (384, horizon), (0, horizon)], fill=(86, 84, 104))
d.rectangle([0, horizon, w, h], fill=(64, 92, 122))
for i in range(40):
    yy = horizon + 4 + i * 3
    xx = int(rng.integers(0, w - 60))
    d.line([xx, yy, xx + int(rng.integers(20, 90)), yy], fill=(236, 170, 120) if i % 3 == 0 else (86, 116, 146), width=1)
red = (196, 70, 46)
deck = lambda px: 150 + (px - 192) ** 2 / 9000
d.line([(px, deck(px)) for px in range(-10, 400, 8)], fill=red, width=4)
for tx in (112, 272):
    d.rectangle([tx - 5, 60, tx + 5, horizon + 8], fill=red)
    for yy in (78, 104, 130): d.rectangle([tx - 8, yy, tx + 8, yy + 4], fill=red)
cable = lambda px, x0, x1, y0, y1, sag: y0 + (y1 - y0) * (px - x0) / (x1 - x0) + sag * 4 * ((px - x0) / (x1 - x0)) * (1 - (px - x0) / (x1 - x0))
for x0, x1, y0, y1, sag in ((-40, 112, 150, 62, 30), (112, 272, 62, 62, 84), (272, 430, 62, 150, 30)):
    pts = [(px, cable(px, x0, x1, y0, y1, sag)) for px in range(max(x0, 0), min(x1, w) + 1, 4)]
    d.line(pts, fill=red, width=2)
    for px, py in pts[::2]: d.line([px, py, px, deck(px)], fill=(170, 80, 60), width=1)
img.filter(ImageFilter.GaussianBlur(0.5)).save(out / "print_a.png", optimize=True)

# ---- print_b: a coast road over an arch
a = sky(w, h, [128, 170, 206], [226, 226, 214])
img = Image.fromarray(np.clip(a + (cloud(384, 51, 5, 3)[:h, :w, None] - 0.5) * 30, 0, 255).astype("u1"))
d = ImageDraw.Draw(img)
d.rectangle([0, 150, w, h], fill=(52, 104, 128))
for i in range(36):
    yy = 156 + i * 4
    xx = int(rng.integers(0, w - 50))
    d.line([xx, yy, xx + int(rng.integers(15, 70)), yy], fill=(150, 190, 200), width=1)
d.polygon([(0, 60), (60, 44), (120, 86), (150, 150), (140, 288), (0, 288)], fill=(96, 110, 70))
d.polygon([(384, 40), (330, 52), (270, 100), (236, 150), (250, 288), (384, 288)], fill=(120, 112, 78))
d.polygon([(0, 110), (70, 104), (124, 132), (138, 200), (120, 288), (0, 288)], fill=(126, 104, 72))
concrete = (218, 210, 196)
d.rectangle([120, 118, 266, 126], fill=concrete)
arch = [(140 + 106 * (t + 1) / 2, 232 - 100 * (1 - t * t)) for t in np.linspace(-1, 1, 30)]
d.line(arch, fill=concrete, width=5)
for px, py in arch[2:-2:3]: d.line([px, py, px, 126], fill=concrete, width=2)
for px in (136, 250): d.rectangle([px - 3, 126, px + 3, 236], fill=concrete)
d.polygon([(118, 232), (150, 288), (236, 288), (268, 232), (250, 250), (136, 250)], fill=(70, 96, 100))
img.filter(ImageFilter.GaussianBlur(0.5)).save(out / "print_c.png" if False else out / "print_b.png", optimize=True)

# ---- print_c: a plan of the block
w, h = 448, 320
paper = np.array([226, 214, 186], float) * (0.94 + 0.12 * cloud(448, 61, 4, 6)[:h, :w, None])
img = Image.fromarray(np.clip(paper, 0, 255).astype("u1"))
d = ImageDraw.Draw(img)
if town and (town / "changes.json").exists():
    # The houses' outlines as the town was built from them, in degrees: metres from the town's zero, a point a metre.
    import math
    LAT, LON = 37.79025, -122.4098
    scale, mid = 1.05, (-14.0, 26.0)
    px = lambda p: (w / 2 + ((p[0] - LON) * 111320 * math.cos(math.radians(LAT)) - mid[0]) * scale, h / 2 + (-(p[1] - LAT) * 110950 - mid[1]) * scale)
    rings = json.loads((town / "changes.json").read_text()).get("outlines", {})
    for ring in (rings.values() if isinstance(rings, dict) else rings):
        if isinstance(ring, dict): ring = ring.get("ring") or ring.get("outline") or []
        if not ring or not isinstance(ring[0], (list, tuple)): continue
        pts = [px(p) for p in ring]
        if all(-20 < x_ < w + 20 and -20 < y_ < h + 20 for x_, y_ in pts): d.polygon(pts, fill=(196, 150, 120), outline=(110, 80, 60))
d.rectangle([6, 6, w - 7, h - 7], outline=(90, 70, 50), width=2)
d.rectangle([12, 12, w - 13, h - 13], outline=(90, 70, 50), width=1)
d.rectangle([w / 2 - 70, h - 46, w / 2 + 70, h - 22], fill=(226, 214, 186), outline=(90, 70, 50))
d.text((w / 2 - 34, h - 39), "BUSH STREET", fill=(70, 50, 36))
img.save(out / "print_c.png", optimize=True)
print("art", sum(p.stat().st_size for p in out.glob("*.png")) >> 10, "KB", sorted(p.name for p in out.glob("*.png")))

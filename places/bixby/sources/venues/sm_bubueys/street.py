"""The lane before Bubuey's: ivy on the hall, the fence across with what grows on it, the studio at the north-west end, bins, cones, wheel stops and the worn ground.

    street.py ATUM LEAVES OUT          from places/bixby; LEAVES holds LeafSet024 of ambientCG (CC0)

OUT gets lane.glb.bin (things, leaves, link), lane.json (trees), lane.png (paints, signs and ivy in one picture), link.png and lot.jpg. Everything is in court metres, as plan.json: x runs
from the mouth of the court into it, z to the north-west along the lane, and the ground is level. The game's own sun lights it; only how much sky a corner sees is baked.
Seen in street-level pictures, by eye: what stands where and its colour. Measured: the walls behind it (plan.json, map/). Invented: each leaf, crack, board and word.
"""
import json
import math
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path[:0] = [sys.argv[1], str(Path(__file__).resolve().parents[1])]
from streetside import board, boards, chain_link, fold, post, tuft, words  # noqa: E402
from tools.kerbside import light as daylight  # noqa: E402
from tools.kerbside.mesh import Mesh, unit, write  # noqa: E402

LEAVES, OUT = Path(sys.argv[2]), Path(sys.argv[3])
plan = json.loads((Path(__file__).parent / "plan.json").read_text())
FENCE, HALL, TOP = plan["yard"]["hedge"], plan["hall"]["wall"], plan["hall"]["top"]
LOT = (-20.5, -46.0, 20.5, 76.0)        # the worn ground: from x, from z, its breadth and its length
WALLS = -31.95                          # before the low pavilions across
STUDIO = -0.35                          # before the tall building at the north-west end
TALL = 672                              # of the picture: ivy in the lowest 512 rows, paints and signs above it
GREEN, DRY, RED = (1.0, 1.0, 1.0), (1.0, 0.86, 0.62), (1.0, 0.62, 0.50)
rng = np.random.default_rng(1814)
level = lambda p: np.zeros(len(np.atleast_2d(p)))  # noqa: E731


# ---------- pictures ----------

def signs():
    out = {}

    def sheet(name, w, h, back):
        out[name] = Image.new("RGB", (w, h), back)
        return ImageDraw.Draw(out[name])
    for name, lines, ink in (("parking", [("NO", 1.4), ("PARKING", 1.2), ("Customers only", 0.7)], (34, 40, 44)), ("tow", [("PRIVATE", 1), ("Others are", 0.7), ("towed away", 0.7)], (150, 30, 30))):
        d = sheet(name, 96, 128, (226, 226, 220))
        d.rectangle([3, 3, 92, 124], outline=ink, width=2)
        words(d, (10, 12, 86, 116), lines, ink)
    d = sheet("notice", 128, 80, (214, 218, 222))
    words(d, (10, 8, 118, 30), [("DELIVERIES", 1)], (40, 62, 110))
    for y in range(38, 72, 8): d.line([(12, y), (int(rng.integers(80, 116)), y)], fill=(120, 126, 134), width=2)
    return out


def ivy(n=512):
    """Two squares of ivy, 50 and 70 leaves, each leaf three blades of a scanned one on a stalk, the lower ones in the shade of the upper."""
    folder = LEAVES / "LeafSet024"
    colour = np.asarray(Image.open(next(folder.glob("*Color*"))).convert("RGB"))
    cut = np.asarray(Image.open(next(folder.glob("*Opacity*"))).convert("L").resize(colour.shape[1::-1]))
    lab, many = nd.label(nd.binary_opening(cut > 128, iterations=2))
    blades = []
    for s in nd.find_objects(lab):
        if (s[0].stop - s[0].start) < 120: continue
        blades.append(Image.fromarray(np.dstack([colour[s], cut[s]])))
    whole = [b for b in blades[:6]]
    leaves = []
    for k in range(10):
        c = Image.new("RGBA", (300, 300))
        for turn, size in ((52, 0.72), (-52, 0.72), (0, 1.0)):
            b = whole[int(rng.integers(len(whole)))]
            h = int(150 * size)
            b = b.resize((int(h * 0.86), h), Image.LANCZOS)
            # It turns about the stalk's end, its foot.
            t = Image.new("RGBA", (300, 300))
            t.paste(b, (150 - b.size[0] // 2, 150 - h), b)
            c.alpha_composite(t.rotate(turn, Image.BICUBIC))
        leaves.append(c)
    out = []
    for many, spread in ((92, 0.40), (120, 0.47)):
        sheet = Image.new("RGBA", (n, n))
        for i in range(many):
            k = i / many
            size = int(rng.uniform(78, 128))
            one = leaves[int(rng.integers(len(leaves)))].resize((size, size), Image.LANCZOS).rotate(180 + rng.normal(0, 38), Image.BICUBIC)
            a = np.asarray(one).astype("f4")
            grey = a[..., :3].mean(-1, keepdims=True)
            tone = np.array([0.80, 1.0, 0.62]) * (0.42 + 0.62 * k) * rng.uniform(0.8, 1.15)
            if rng.random() < 0.10: tone = np.array([1.25, 1.02, 0.5]) * (0.5 + 0.4 * k)
            a[..., :3] = np.clip((a[..., :3] * 0.6 + grey * 0.4) * tone, 0, 255)
            one = Image.fromarray(a.astype("u1"), "RGBA")
            r, t = spread * n * math.sqrt(rng.random()), rng.uniform(0, 2 * math.pi)
            at = (int(n / 2 + r * math.cos(t) - size / 2), int(n / 2 + r * math.sin(t) - size / 2))
            at = tuple(int(np.clip(v, 2, n - size - 2)) for v in at)
            dark = Image.new("RGBA", one.size, (8, 12, 4, 0))
            dark.putalpha(one.getchannel("A").point(lambda v: v * 0.5))
            soft = Image.new("RGBA", (n, n))
            soft.paste(dark, (at[0] + 3, at[1] + 5))
            under = sheet.getchannel("A")
            sheet.alpha_composite(soft)
            sheet.putalpha(under)           # shade falls on leaves and not on the air between them
            sheet.alpha_composite(one, at)
        a = np.asarray(sheet).copy()
        near = nd.distance_transform_edt(a[..., 3] < 100, return_distances=False, return_indices=True)
        a[..., :3] = a[..., :3][tuple(near)]  # the air has the nearest leaf's colour, for the smaller copies
        out.append(a)
    return np.hstack(out)


def link(n=256, across=6):
    """Wire mesh: diamonds of 5 cm, the square 30 cm wide."""
    y, x = (np.mgrid[0:n * 2, 0:n * 2] + 0.5) / (n * 2) * across
    d = np.minimum(np.abs((x + y + 0.5) % 1 - 0.5), np.abs((x - y + 0.5) % 1 - 0.5))
    a = np.clip((0.062 - d) / 0.03 + 0.5, 0, 1)
    a = cv2.resize(a, (n, n), interpolation=cv2.INTER_AREA)
    g = 150 + 50 * np.cos((x - y)[::2, ::2] * np.pi)
    Image.fromarray(np.dstack([g, g * 1.005, g * 1.01, a * 255]).astype("u1"), "RGBA").save(OUT / "link.png", optimize=True)


def lot(n=40):
    """What lies on the asphalt, to be multiplied with it: mended squares, seams, a net of cracks, oil where cars stand, dust along the edges."""
    w, h = int(LOT[2] * n), int(LOT[3] * n)
    noise = lambda s, seed: (lambda a: a / a.std())(nd.gaussian_filter(np.random.default_rng(seed).normal(size=(h, w)), s))  # noqa: E731
    at = lambda x, z: ((x - LOT[0]) * n, (z - LOT[1]) * n)  # noqa: E731
    c = np.ones((h, w), "f4") * 0.76 + 0.03 * noise(4, 1) + 0.018 * noise(32, 2) + 0.03 * noise(130, 3)
    for k in range(26):
        x, z = rng.uniform(LOT[0] + 2, -4), rng.uniform(LOT[1] + 2, LOT[1] + LOT[3] - 2)
        p = np.array([at(*q) for q in cv2.boxPoints(((x, z), (rng.uniform(0.7, 3.2), rng.uniform(0.6, 1.8)), float(rng.normal(0, 5))))], "i4")
        f = np.zeros((h, w), "f4")
        cv2.fillPoly(f, [p], 1.0)
        c *= 1 + f * (rng.choice([-0.24, -0.18, 0.08, 0.10]))
        cv2.polylines(c, [p], True, 0.42, 1, cv2.LINE_AA)
    # Alligator cracks: the borders between random cells, where the ground is weak.
    weak = noise(90, 5)
    for count, strong, wide, seed in ((3400, 0.34, 1, 7), (420, 0.50, 1, 8)):
        g = np.random.default_rng(seed)
        q = np.c_[g.uniform(0, w, count), g.uniform(0, h, count)]
        near = np.zeros((h, w), "i4")
        from scipy.spatial import cKDTree
        yy, xx = np.mgrid[0:h, 0:w]
        bend = 8 * np.stack([noise(10, seed + 20), noise(10, seed + 21)], -1)
        near = cKDTree(q).query(np.c_[xx.ravel(), yy.ravel()] + bend.reshape(-1, 2), workers=4)[1].reshape(h, w)
        e = (near != np.roll(near, 1, 0)) | (near != np.roll(near, 1, 1))
        if wide > 1: e = nd.binary_dilation(e, iterations=1)
        on = np.clip((weak - (0.45 if count > 1000 else -0.3)) * 2.5, 0, 1) * np.clip(0.6 + 0.5 * noise(5, seed + 30), 0, 1)
        c *= 1 - strong * nd.gaussian_filter(e.astype("f4"), 0.6) * on
    # A long seam down the lane where a trench was closed, and its tar.
    for x0 in (-11.6, -12.5):
        line = np.array([at(x0 + 0.06 * math.sin(z * 0.9) + 0.03 * rng.normal(), z) for z in np.arange(LOT[1], LOT[1] + LOT[3], 0.5)], "f4")
        cv2.polylines(c, [(line * 8).astype("i4")], False, 0.5, 1, cv2.LINE_AA, 3)
    oil = np.zeros((h, w), "f4")
    for z in np.arange(LOT[1] + 1.5, LOT[1] + LOT[3], 2.7):
        for x in (-17.0, -3.6, -9.8 if 0 < z < 12 else -3.4):
            if rng.random() < 0.3: continue
            p = at(x + rng.normal(0, 0.5), z + rng.normal(0, 0.3))
            cv2.ellipse(oil, (int(p[0]), int(p[1])), (int(rng.uniform(5, 15)), int(rng.uniform(5, 20))), 0, 0, 360, float(rng.uniform(0.2, 0.6)), -1, cv2.LINE_AA)
    c *= 1 - nd.gaussian_filter(oil, 3) * np.clip(0.7 + 0.3 * noise(3, 40), 0, 1.2)
    for _ in range(900): cv2.circle(c, (int(rng.integers(w)), int(rng.integers(h))), int(rng.integers(1, 3)), float(rng.uniform(0.45, 0.7)), -1, cv2.LINE_AA)
    edge = np.exp(-np.abs(np.arange(w) / n - 1.3) / 0.5)[None] * np.clip(0.6 + 0.4 * noise(8, 41), 0, 1.3)
    rgb = np.dstack([c * (1 - 0.10 * edge), c * (1 - 0.22 * edge) * 0.985, c * (1 - 0.42 * edge) * 0.955])
    Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype("u1")).save(OUT / "lot.jpg", quality=84)


# ---------- leaves ----------

class Ivy:
    """Squares of leaves that hang before a face, all of them one surface."""

    def __init__(self): self.p, self.n, self.uv, self.tint = [], [], [], []

    def add(self, spots, out, size=0.62, tint=GREEN, lean=0.30, dark=0.0):
        """spots: (n, 3). out: the way the face looks."""
        spots = np.asarray(spots, float).reshape(-1, 3)
        out = unit(np.asarray(out, float))
        for s in spots:
            n = unit(out + rng.normal(0, lean, 3))
            side = unit(np.cross((0, 1, 0), n))
            up = np.cross(n, side)
            a = rng.normal(0, 0.45)
            u, v = side * math.cos(a) + up * math.sin(a), up * math.cos(a) - side * math.sin(a)
            r = size * rng.uniform(0.36, 0.62)
            c = s + out * rng.uniform(0.02, 0.16)
            self.p += [c - u * r - v * r, c + u * r - v * r, c + u * r + v * r, c - u * r + v * r]
            self.n += [unit(out * 0.9 + (0, 0.55, 0) + rng.normal(0, 0.22, 3))] * 4
            k = int(rng.integers(2))
            x0, x1, y0, y1 = k * 0.5 + 0.002, k * 0.5 + 0.498, 1 - 510 / TALL, 1 - 2 / TALL
            if rng.random() < 0.5: x0, x1 = x1, x0
            self.uv += [(x0, y1), (x1, y1), (x1, y0), (x0, y0)]
            self.tint += [np.clip(np.array(tint) * rng.uniform(0.72, 1.0) * (1 - dark), 0, 1)] * 4

    def parts(self):
        p = np.array(self.p)
        b = np.arange(len(p) // 4)[:, None] * 4
        return p, np.array(self.n), np.array(self.uv), (b[:, :, None] + np.array([[0, 1, 2], [0, 2, 3]])[None]).reshape(-1, 3), np.array(self.tint)


def scatter(a, b, low, high, dense, keep=lambda s, y: 1.0):
    """Spots on an upright face over the ground line a-b. keep(along, height): the share that stays there."""
    a, b = np.array(a, float), np.array(b, float)
    long = np.linalg.norm(b - a)
    n = int(long * (high - low) * dense)
    s, y = rng.uniform(0, long, n), rng.uniform(low, high, n)
    on = np.array([rng.random() < keep(u, v) for u, v in zip(s, y)], bool) if n else np.zeros(0, bool)
    q = a + (b - a) * (s[on] / long)[:, None]
    return np.c_[q[:, 0], y[on], q[:, 1]]


# ---------- what stands there ----------

LOOKS = {
    "pole.wood": ((0.045, 0.034, 0.026), 0.95), "pole.iron": ((0.30, 0.31, 0.31), 0.5), "wire": ((0.006, 0.006, 0.007), 0.6), "fence.steel": ((0.36, 0.37, 0.37), 0.5), "sign.post": ((0.33, 0.335, 0.335), 0.5), "sign.back": ((0.25, 0.255, 0.26), 0.5),
    "slat.0": ((0.060, 0.047, 0.038), 0.9), "slat.1": ((0.085, 0.068, 0.055), 0.9), "slat.2": ((0.042, 0.034, 0.029), 0.9), "slat.3": ((0.11, 0.092, 0.076), 0.9), "slat.post": ((0.04, 0.033, 0.028), 0.9),
    "stop.stone": ((0.40, 0.385, 0.35), 0.9), "kerb": ((0.27, 0.262, 0.245), 0.92), "line": ((0.50, 0.50, 0.47), 0.85), "dirt": ((0.17, 0.125, 0.08), 1.0),
    "bin": ((0.008, 0.045, 0.235), 0.42), "bin.lid": ((0.014, 0.015, 0.017), 0.6), "bin.dark": ((0.005, 0.02, 0.10), 0.5), "cone": ((0.62, 0.085, 0.018), 0.6), "cone.band": ((0.60, 0.60, 0.58), 0.4), "cone.foot": ((0.03, 0.03, 0.03), 0.8),
    "bollard": ((0.52, 0.37, 0.05), 0.6), "pipe.red": ((0.35, 0.035, 0.025), 0.5), "door.dark": ((0.016, 0.022, 0.021), 0.5), "frame.white": ((0.58, 0.58, 0.55), 0.6), "plate": ((0.17, 0.155, 0.145), 0.85), "sheet.grey": ((0.20, 0.22, 0.235), 0.5),
    "studio": ((0.205, 0.208, 0.222), 0.9), "studio.low": ((0.11, 0.112, 0.12), 0.9), "studio.edge": ((0.15, 0.153, 0.163), 0.9), "studio.frame": ((0.03, 0.03, 0.033), 0.6), "roller": ((0.018, 0.018, 0.02), 0.6),
    "glass.0": ((0.030, 0.036, 0.042), 0.12), "glass.1": ((0.055, 0.063, 0.070), 0.12), "glass.2": ((0.10, 0.108, 0.115), 0.2), "glass.3": ((0.018, 0.021, 0.025), 0.1), "under": ((0.016, 0.024, 0.008), 1.0),
    "grass.blade.0": ((0.19, 0.20, 0.075), 0.9), "grass.blade.1": ((0.10, 0.16, 0.045), 0.9), "grass.blade.2": ((0.23, 0.19, 0.09), 0.9), "grass.ear.0": ((0.20, 0.155, 0.085), 0.9), "grass.ear.1": ((0.17, 0.135, 0.08), 0.9), "grass.ear.2": ((0.24, 0.185, 0.10), 0.9),
    "grass.plume": ((0.27, 0.195, 0.14), 0.95),
}  # fmt: skip


def window(m, x, z, y, wide, high, bars=(3, 2), glass="glass.0", frame="frame.white"):
    """In a face that looks along -x."""
    m.box(glass, (x - 0.01, y + high / 2, z), (0.02, high, wide), sides="x", step=9)
    for v, h in ((y, 0.06), (y + high, 0.06)): m.box(frame, (x - 0.02, v, z), (0.07, h, wide + 0.06), step=9)
    for k in range(bars[0] + 1):
        w = 0.055 if k in (0, bars[0]) else 0.025
        m.box(frame, (x - 0.02, y + high / 2, z - wide / 2 + wide * k / bars[0]), (0.05, high, w), sides="xzZ", step=9)
    for k in range(1, bars[1]): m.box(frame, (x - 0.02, y + high * k / bars[1], z), (0.05, 0.025, wide), sides="xyY", step=9)


def hall(m, leaves):
    """Its front to the lane. The plaster is the game's; here what hangs on it, stands before it and grows over it."""
    x = -0.02
    window(m, x, -4.7, 3.35, 1.35, 1.05)
    window(m, x, -10.3, 2.75, 1.25, 1.0)
    m.box("door.dark", (x - 0.02, 1.17, -6.9), (0.05, 2.34, 1.02), step=9)
    for z in (-7.45, -6.35): m.box("studio.edge", (x - 0.03, 1.2, z), (0.07, 2.42, 0.07), step=9)
    m.box("plate", (x - 0.03, 0.62, -2.9), (0.06, 1.24, 2.3), step=0.8)
    m.tube("pipe.red", [[-0.28, 0, -3.0], [-0.28, 0.95, -3.0]], 0.07, 8, ends=True)
    m.tube("pipe.red", [[-0.28, 0.8, -3.22], [-0.28, 0.8, -2.78]], 0.05, 7, ends=True)
    board(m, "notice", x - 0.01, 1.72, -5.7, (-1, 0), 0.62, 0.40)
    for k, z in enumerate(np.arange(-14.6, -44.5, -4.5)):
        window(m, x, z, 1.95, 1.5, 0.95, (4, 2), f"glass.{k % 3}")
        if k % 2: board(m, "parking" if k % 4 == 1 else "tow", x - 0.01, 1.25, z + 1.9, (-1, 0), 0.34, 0.46)
    # A slab to walk on, two steps of it gone.
    for z0, z1 in ((-45.0, -30.2), (-30.15, -17.0), (-16.9, -8.1), (-8.0, -1.2)): m.box("kerb", (-0.75, 0.04, (z0 + z1) / 2), (1.5, 0.12, z1 - z0), sides="xYzZ", step=1.2)
    for z in (-9.2, -11.4, -14.9, -16.1): m.tube("bollard", [[-1.75, 0, z], [-1.75, 1.05, z]], 0.07, 8, ends=True)
    # Ivy comes over the roof's edge. By the corner it is a few strands that fan out; down the lane it reaches the windows.
    def hang(s, y):
        z = -1.1 - s
        wave = 0.35 * math.sin(z * 1.1) + 0.28 * math.sin(z * 2.7 + 1) + 0.18 * math.sin(z * 6.1)
        foot = np.interp(z, [-45, -34, -24, -14, -11, -7.5, -4.0, -1.5], [1.2, 1.7, 2.9, 3.3, 3.0, 3.9, 5.2, 6.4]) + wave * 0.8
        for w in np.arange(-14.6, -44.5, -4.5):
            if abs(z - w) < 0.95 and 1.8 < y < 3.0: return 0.0
        if abs(z + 10.3) < 0.8 and 2.6 < y < 3.9 or abs(z + 4.7) < 0.9 and 3.2 < y < 4.6: return 0.0
        return float(np.clip((y - foot) / (0.55 if z < -12 else 1.5), 0.0, 1.0)) * (1.0 if z < -11.5 else 0.75)
    a, b = (-0.03, HALL), (-0.03, -45.0)
    spots = scatter(a, b, 1.2, TOP + 0.12, 22, hang)
    near = spots[:, 2] > -13.5
    red = near & (rng.random(len(spots)) < 0.45)
    leaves.add(spots[~red], (-1, 0, 0), 0.58)
    leaves.add(spots[red], (-1, 0, 0), 0.60, RED)
    strands = []
    for _ in range(70):
        z, y = rng.uniform(-30, -3), rng.uniform(3.0, 4.6)
        way = rng.choice([-1, 1]) * rng.uniform(0.5, 1.6)
        for t in np.linspace(0, 1, 7): strands.append((-0.03, y - 1.3 * t, z + way * t))
    strands = [s for s in strands if hang(-1.1 - s[2], s[1] + 1.6) > 0.05 and not any(abs(s[2] - w) < 0.9 and 1.8 < s[1] < 3.0 for w in np.arange(-14.6, -44.5, -4.5)) and not (abs(s[2] + 4.7) < 0.9 and s[1] < 4.6)]
    leaves.add(strands, (-1, 0, 0), 0.26, GREEN)
    top = np.c_[rng.uniform(-0.35, 0.5, 620), np.full(620, TOP + 0.10), rng.uniform(-45, -3, 620)]
    leaves.add(top, (-0.3, 1, 0), 0.6)
    low = scatter(a, b, 0.1, 1.5, 3, lambda s, y: float(s > 26) * 0.9)
    leaves.add(low, (-1, 0, 0), 0.5)


def poles(m, solid):
    """Two that stand together and one further on before the hall, one at the studio, one at the fence, and the bundles of wire between them."""
    def pole(x, z, tall, r=0.15, arms=(0.5,), pot=False):
        m.tube("pole.wood", [[x, -0.2, z], [x, tall, z]], [r, r * 0.72], 9, ends=True)
        for down in arms:
            m.box("pole.wood", (x, tall - down, z), (0.10, 0.12, 2.5), step=9)
            for o in (-1.15, -0.7, 0.7, 1.15): m.tube("pole.iron", [[x, tall - down + 0.06, z + o], [x, tall - down + 0.24, z + o]], 0.035, 5, ends=True)
        if pot:
            for s in (-1, 1): m.tube("pole.iron", [[x - 0.1, tall - 2.6, z + 0.36 * s], [x - 0.1, tall - 1.7, z + 0.36 * s]], 0.20, 10, ends=True)
        solid.append([x, z])
    def wire(a, b, sag, r=0.012):
        t = np.linspace(0, 1, 9)
        p = np.array(a)[None] * (1 - t)[:, None] + np.array(b)[None] * t[:, None]
        p[:, 1] -= 4 * sag * t * (1 - t)
        m.tube("wire", p, r, 3)
    pole(-1.95, -12.6, 10.6, pot=True)
    pole(-1.95, -13.5, 9.4, arms=())
    pole(-2.05, -21.5, 10.2, arms=(0.4, 1.3))
    pole(-1.7, 22.4, 10.8, arms=(0.4, 1.4), pot=True)
    pole(-18.9, -14.5, 10.4, arms=(0.4,), pot=True)
    line = [(-3.0, 9.6, -74.0), (-2.05, 9.9, -21.5), (-1.95, 10.2, -12.6), (-1.7, 10.5, 22.4), (4.0, 10.0, 66.0)]
    for a, b in zip(line, line[1:]):
        for o in (-1.15, -0.7, 0.7, 1.15): wire((a[0], a[1], a[2] + o), (b[0], b[1], b[2] + o), 0.9 if abs(a[2] - b[2]) > 20 else 0.25)
        for d in (1.0, 2.2, 2.45): wire((a[0], a[1] - d, a[2]), (b[0], b[1] - d, b[2]), 1.0 if abs(a[2] - b[2]) > 20 else 0.3, 0.022 if d > 2 else 0.014)
    for d in (0, 0.25, 2.3): wire((-1.95, 10.1 - d, -12.6), (-18.9, 10.1 - d, -14.5), 0.5, 0.014)
    wire((-18.9, 9.9, -14.5), (-34.0, 9.4, -30.0), 0.7), wire((-18.9, 9.7, -14.5), (-34.0, 9.2, -29.0), 0.7)
    wire((-1.95, 7.9, -12.6), (0.1, 6.3, HALL - 0.2), 0.35), wire((-1.7, 8.2, 22.4), (-0.55, 4.1, 15.4), 0.4)


def across(m, leaves, solid):
    """The fence, what grows on it, and behind the cars of the neighbours their wall of slats and ivy."""
    line = np.array([[FENCE, -46.0], [FENCE, 26.0]])
    chain_link(m, line, level, 1.55, None)
    m.box("dirt", (FENCE + 0.32, 0.012, -10), (0.72, 0.004, 72), sides="Y", step=2)
    thick = lambda s, y: 1.0 if s > 48.5 else 0.0  # noqa: E731
    for side in (-1, 1): leaves.add(scatter((FENCE + 0.05 * side, -46), (FENCE + 0.05 * side, 26), 0.05, 1.66, 13, thick), (side, 0, 0), 0.62)
    leaves.add(np.c_[rng.uniform(FENCE - 0.2, FENCE + 0.2, 190), np.full(190, 1.62), rng.uniform(2.5, 26, 190)], (0, 1, 0), 0.6)
    dry = scatter((FENCE + 0.1, 2.5), (FENCE + 0.1, 26), 0.0, 0.8, 4)
    leaves.add(dry, (1, 0, 0), 0.55, DRY)
    # Between: bushes that grew through the mesh.
    for z, high, wide in ((0.6, 1.8, 1.5), (-2.6, 1.5, 1.2), (-5.4, 1.9, 1.0), (-22.0, 1.5, 1.3), (-35.5, 2.2, 1.8), (-38.5, 2.4, 2.0), (-41.8, 2.3, 2.0), (-45.0, 2.1, 1.6)):
        n = int(70 * wide)
        d = unit(rng.normal(size=(n, 3)))
        for q in d * rng.uniform(0.7, 1, (n, 1)) * (0.45, high / 2, wide) + (FENCE - 0.15, high / 2, z): leaves.add(q, q - (FENCE - 0.15, high / 2 - 0.2, z), 0.5, GREEN if rng.random() < 0.85 else DRY)
    for z, size in ((-7.6, 1.5), (-8.9, 1.2), (-10.3, 1.45), (-1.0, 0.9), (-18.4, 1.3), (-20.2, 0.8), (-25.5, 1.6), (-28.3, 0.9), (-30.0, 1.7), (-32.2, 1.0), (-43.2, 1.2)):
        tuft(m, FENCE + 0.38 + rng.normal(0, 0.06), 0, z, size, rng, blades=210, plumes=52)
    for z, name in ((4.2, "parking"), (8.4, "parking"), (11.0, "tow"), (17.8, "parking"), (22.5, "parking")):
        post(m, FENCE + 0.34, 0, z, 1.75)
        board(m, name, FENCE + 0.36, 1.5, z, (1, 0), 0.34, 0.46)
    for z in (-21.0, -27.0, -33.5): board(m, "notice", FENCE + 0.06, 1.1, z, (1, 0), 0.4, 0.28)
    for z in [*np.arange(-44.2, -18, 2.7), *np.arange(5.6, 25, 2.9)]:
        if rng.random() < 0.9: m.box("stop.stone", (FENCE + 1.15 + rng.normal(0, 0.05), 0.065, z), (0.16, 0.13, 1.75), float(rng.normal(0, 0.03)), step=0.9)
    # The wall across: slats, ivy between them, a strip of sheet above.
    for z0, z1, what in ((-21.0, -13.6, "ivy"), (-13.6, -5.2, "slat"), (-5.2, -1.8, "ivy"), (-1.8, 7.4, "sheet"), (7.4, 11.0, "ivy"), (11.0, 19.0, "slat"), (19.0, 25.6, "ivy")):
        if what != "ivy":
            tall = 2.15 if what == "sheet" else 3.0
            boards(m, np.array([[WALLS, z0], [WALLS, z1]]), level, tall, "slat", 4, rng, [], pitch=0.17, gap=0.02, post="slat.post", steps=False, low=0.15)
            if what == "sheet": m.box("sheet.grey", (WALLS - 0.08, 2.85, (z0 + z1) / 2), (0.05, 1.2, z1 - z0), sides="X", step=1)
        leaves.add(scatter((WALLS + 0.05, z0), (WALLS + 0.05, z1), 0.0, 3.55, 12, lambda s, y, what=what: 1.0 if what == "ivy" else float(y > 2.9) * 0.9), (1, 0, 0), 0.72)
    del solid


def lot_things(m, solid):
    for k, z in enumerate((-15.9, -18.0)):
        x = FENCE + 2.1
        m.box("bin", (x, 0.72, z), (1.15, 1.02, 1.80), step=0.5)
        m.box("bin.dark", (x + 0.585, 0.95, z), (0.03, 0.10, 1.74), step=9)
        for o in (-0.5, 0.5): m.box("bin.dark", (x + 0.585, 0.55, z + o), (0.03, 0.5, 0.07), step=9)
        for s in (-1, 1):
            m.box("bin.dark", (x, 0.95, z + 0.98 * s), (0.8, 0.14, 0.16), step=9)
            for o in (-0.42, 0.42): m.tube("cone.foot", [[x + o, 0.10, z + 0.7 * s - 0.03], [x + o, 0.10, z + 0.7 * s + 0.03]], 0.10, 8, ends=True)
        for s in (-1, 1): m.box("bin.lid", (x + 0.02, 1.27, z + 0.45 * s), (1.22, 0.07, 0.87), step=9)
        solid.append(dict(name=f"bin_{k}", low=[x - 0.6, 0, z - 1.05], high=[x + 0.6, 1.35, z + 1.05]))
    for x, z, fallen in ((-17.3, -14.3, 0), (-18.4, -11.9, 0), (-18.2, -12.5, 0), (-18.55, -12.9, 0), (-2.6, -24.3, 0), (-2.5, -17.9, 0), (-3.1, -30.6, 0)):
        m.box("cone.foot", (x, 0.02, z), (0.36, 0.04, 0.36), float(rng.uniform(0, 1)), step=9)
        m.lathe("cone", x, z, [(0.135, 0.04), (0.035, 0.70), (0.0, 0.71)], 12)
        m.lathe("cone.band", x, z, [(0.098, 0.30), (0.072, 0.46)], 12)
    for z in np.arange(-43.5, -18.5, 2.7): m.box("stop.stone", (-1.95, 0.065, z), (0.16, 0.13, 1.75), float(rng.normal(0, 0.04)), step=0.9)
    # Bays in paint that is half gone.
    def line(a, b, gone=0.3, wide=0.10):
        a, b = np.array(a, float), np.array(b, float)
        long = float(np.linalg.norm(b - a))
        s = 0.0
        yaw = math.atan2(-(b - a)[1], (b - a)[0])
        while s < long - 0.1:
            t = min(float(rng.uniform(0.2, 0.9)), long - s)
            if rng.random() > gone:
                c = a + (b - a) * (s + t / 2) / long
                m.box("line", (c[0], 0.0125, c[1]), (t, 0.004, wide * rng.uniform(0.6, 1)), yaw, sides="Y", step=9)
            s += t
    for z in np.arange(-44.9, -17, 2.7):
        line((-7.0, z), (-2.1, z)), line((FENCE + 1.3, z), (FENCE + 6.2, z + 0.9))
    for z in np.arange(4.1, 26, 2.9): line((FENCE + 1.2, z), (FENCE + 6.0, z + 1.0), 0.45)
    for z in (17.8, 20.6, 23.4): line((-1.5, z), (-6.6, z), 0.4)


def studio(m, leaves):
    """The building at the north-west end: a low front with one long band of dark panes over a clipped hedge, and a storey more behind. The town's box is as high all over, so the
    storey stands on the front's own line, under a ledge."""
    x, z0, z1, ledge, top = STUDIO, 23.9, 56.0, 5.35, 9.6
    m.box("studio", (x + 0.3, (0.5 + ledge) / 2, (z0 + z1) / 2), (0.6, ledge - 0.5, z1 - z0), sides="xzZ", step=1.5)
    m.box("studio.low", (x + 0.3, 0.25, (z0 + z1) / 2), (0.6, 0.5, z1 - z0), sides="xzZ", step=1.5)
    m.box("studio.edge", (x + 0.1, ledge + 0.1, (z0 + z1) / 2), (1.0, 0.2, z1 - z0 + 0.2), step=3)
    m.box("studio", (x + 0.42, (ledge + top) / 2, (z0 + z1) / 2), (0.36, top - ledge, z1 - z0), sides="xzZY", step=1.5)

    def band(a, b, low, high, rows, wide=1.02):
        n = max(1, round((b - a) / wide))
        for i in range(n):
            for k in range(rows):
                y0, y1 = low + (high - low) * k / rows, low + (high - low) * (k + 1) / rows
                c = a + (b - a) * (i + 0.5) / n
                tone = int(rng.choice(4, p=(0.35, 0.3, 0.2, 0.15)))
                m.box(f"glass.{tone}", (x - 0.015, (y0 + y1) / 2, c), (0.02, y1 - y0, (b - a) / n), sides="x", step=9)
        for i in range(n + 1): m.box("studio.frame", (x - 0.03, (low + high) / 2, a + (b - a) * i / n), (0.07, high - low, 0.055), step=9)
        for k in range(rows + 1): m.box("studio.frame", (x - 0.03, low + (high - low) * k / rows, (a + b) / 2), (0.075, 0.07, b - a), step=9)
    band(24.5, 43.9, 1.95, 4.45, 2)
    m.box("roller", (x - 0.02, 1.0, 27.3), (0.05, 1.95, 5.6), step=2)
    band(44.6, 47.7, 0.1, 4.45, 2, 1.55)
    m.box("frame.white", (x - 0.06, 1.15, 46.15), (0.05, 2.2, 0.98), step=9)
    m.box("glass.1", (x - 0.09, 1.25, 46.15), (0.02, 1.75, 0.74), sides="x", step=9)
    band(49.0, 55.4, 1.9, 3.7, 1)
    x += 0.24
    band(44.0, 55.4, 6.6, 8.2, 1, 1.3)
    x -= 0.24
    for a, b in ((30.3, 44.2), (48.2, 55.8)):
        m.box("under", (x - 0.62, 0.82, (a + b) / 2), (0.75, 1.62, b - a), step=3)
        leaves.add(scatter((x - 1.0, a), (x - 1.0, b), 0.05, 1.7, 15), (-1, 0, 0), 0.5, (0.62, 0.80, 0.55), 0.12)
        n = int((b - a) * 11)
        leaves.add(np.c_[rng.uniform(x - 1.0, x - 0.2, n), np.full(n, 1.64), rng.uniform(a, b, n)], (0, 1, 0), 0.5, (0.7, 0.9, 0.6), 0.12)


# What grows behind: kind of trees.json, x, z, size. In the lane two small ones at the hall. V, after the outline of crowns over the roofs.
TREES = [("crown", -2.3, -32.6, 0.78), ("crown", -2.1, -36.4, 0.9), ("gum", -25.5, -50, 1.7), ("gum", -31, -47, 2.0), ("gum", -12.5, -69, 2.1), ("crown", -19, -72, 1.25), ("gum", -2, -76, 1.8), ("gum", -50.5, -7, 2.2), ("crown", -50.0, 4.5, 1.0),
         ("crown", -51.0, 11.5, 0.95), ("gum", -50.5, -19, 1.8), ("crown", -50.0, 24, 1.1), ("gum", -29.5, 34.5, 1.5),
         ("crown", -9.5, -60, 1.1), ("crown", -5.5, -66, 1.3), ("crown", -15, -62, 0.9), ("gum", -23, -66, 1.9), ("crown", -36, -58, 1.3), ("gum", 4.5, -66, 2.0), ("crown", -28, -60, 1.0), ("crown", 9, -58, 1.2)]  # fmt: skip


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    m, leaves, stands, solid = Mesh(), Ivy(), [], []
    hall(m, leaves)
    across(m, leaves, solid)
    lot_things(m, solid)
    poles(m, stands)
    studio(m, leaves)
    looks = {k: dict(rgb=c, rough=r) for k, (c, r) in LOOKS.items()} | {"link": dict(rgb=(1, 1, 1), map="link")}
    parts = m.merged()
    missing = sorted(k for k in parts if k not in looks and not k.startswith("sign."))
    if missing: raise SystemExit(f"No look for {missing}")
    wires = parts.pop("wire")
    parts["cord"] = wires
    looks["cord"] = looks.pop("wire")
    parts, sheet, _ = fold(parts, looks, signs(), tall=TALL)
    sheet[TALL - 512:] = ivy()
    Image.fromarray(sheet, "RGBA").save(OUT / "lane.png", optimize=True)
    link(), lot()
    # How much of the sky each corner sees: what is drawn here, and the houses as boxes.
    block = Mesh()
    S = plan["shed"]
    for lo, hi in (((0.0, 0, -45.1), (39.5, TOP, HALL)), ((S["front"], 0, S["near"]), (S["to"], S["eaves"], S["far"])), ((0.19, 0, 23.96), (37, 9.4, 56)), ((-47, 0, -21.5), (-32.3, 3.4, 25.8))):
        block.box("x", [(a + b) / 2 for a, b in zip(lo, hi)], [b - a for a, b in zip(lo, hi)], step=9)
    block.quad("x", (-90, 0, -90), (-90, 0, 90), (90, 0, 90), (90, 0, -90), (0, 1, 0), step=999)
    p, n, uv, f, tint = leaves.parts()
    tris = np.concatenate([q[g] for name, (q, _, _, g) in parts.items() if name == "things"] + [q[g] for q, _, _, g in block.merged().values()])
    half = p[f][rng.random(len(f)) < 0.5]
    rays = daylight.Rays(np.concatenate([tris, half]), 34.03, 20.0, (12.0,))
    sky = lambda q, k, g, many: nd_soft(rays.light(q, k, many)[:, -1])  # noqa: E731
    rows = []
    for name, (q, k, t, g) in sorted(parts.items()):
        if name == "blades": shade, colour = np.full(len(q), 0.9), np.ones((len(q), 3))
        elif name == "link": shade, colour = np.ones(len(q)), np.ones((len(q), 3)) * 0.8
        else: shade, colour = sky(q, k, g, 48), np.ones((len(q), 3))
        if name == "link": t = t[:, :2] / 0.30
        rows.append((name, q, k, t, g, np.c_[colour * (0.35 + 0.65 * shade)[:, None], np.ones(len(q))].astype("f4")))
    middle = p.reshape(-1, 4, 3).mean(1)
    shade = np.repeat(np.clip(rays.light(middle, n[::4], 32, off=0.10)[:, -1] * 1.25, 0.25, 1), 4)
    rows.append(("leaves", p, n, uv, f, np.c_[tint * shade[:, None], np.ones(len(p))].astype("f4")))
    size = write(OUT / "lane.glb.bin", {"Lane": rows})
    json.dump(dict(version=1, lot=LOT, trees=[[k, x, z, s] for k, x, z, s in TREES], poles=stands, solids=solid), open(OUT / "lane.json", "w"), separators=(",", ":"))
    print(f"{sum(len(r[4]) for r in rows):,} triangles in {[r[0] for r in rows]}, {len(p) // 4:,} squares of leaves, {size / 1e6:.1f} MB")


def nd_soft(a): return np.clip(a, 0, 1)


if __name__ == "__main__":
    main()

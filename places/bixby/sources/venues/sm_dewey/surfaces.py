"""The room's surface pictures, drawn here or cut from CC0 scans: surfaces.py SCANS OUT [street|hall]

With ``hall`` it draws what the shared area has beside the bedroom's own pictures, and needs no scans.

SCANS holds the Poly Haven folders named in README.md. Each finish gets NAME.jpg (colour) and, where it has any
relief, NAME_n.png: red and green are the slope, blue is roughness against the finish's own (0.5 is no change).
"""
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd


def noise(h, w, cells, seed, octaves=4, stretch=1.0):
    """Smooth tiling noise, about -1 to 1."""
    rng, out, amp, total = np.random.default_rng(seed), np.zeros((h, w), "f4"), 1.0, 0.0
    for o in range(octaves):
        a, b = max(1, int(round(cells * 2**o))), max(1, int(round(cells * 2**o * stretch)))
        g = np.pad(rng.normal(0, 1, (a, b)).astype("f4"), 2, mode="wrap")
        y, x = np.mgrid[0:h, 0:w].astype("f4")
        out += amp * nd.map_coordinates(g, [2 + y / h * a, 2 + x / w * b], order=3, prefilter=False, mode="wrap")
        total += amp**2
        amp *= 0.5
    return out / np.sqrt(total) / 0.6


def relief(height, metres, rough=None, strength=1.0):
    """Heights in metres over a tile of ``metres`` to the packed picture."""
    h, w = height.shape
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * metres / w) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * metres / w) * strength
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    b = np.full_like(height, 0.5) if rough is None else np.clip(rough, 0, 1)
    return np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, b])


def keep(out, name, colour=None, packed=None):
    if colour is not None:
        Image.fromarray((np.clip(colour, 0, 1) * 255 + 0.5).astype("u1")).save(out / f"{name}.jpg", quality=90, subsampling=0)
    if packed is not None:
        im = Image.fromarray((np.clip(packed, 0, 1) * 255 + 0.5).astype("u1"))
        if size := {"floor": 1024, "tile": 512, "band": 256, "bathfloor": 512, "concrete": 512, "stucco": 512, "plaster": 512, "shingle": 512}.get(name):
            im = im.resize((size, size), Image.LANCZOS)
        im.save(out / f"{name}_n.png", optimize=True)


def scan(folder, name, kind="diff"):
    return np.asarray(Image.open(folder / name / f"{name}_{kind}.jpg").convert("RGB"), "f4") / 255


def floor(scans, out):
    """Strip oak, 57 mm wide, random lengths, oiled orange as in the pictures. 2.28 m a tile, grain along u."""
    rng = np.random.default_rng(57)
    n, strips = 2048, 40
    metre = n / 2.28
    veneer, planks = scan(scans, "red_oak_veneer"), scan(scans, "oak_wood_planks")
    veneer = cv2.resize(veneer, None, fx=metre * 1.0 / 1024, fy=metre / 1024, interpolation=cv2.INTER_AREA)
    planks = cv2.resize(planks, None, fx=metre * 1.2 / 1024, fy=metre * 1.2 / 1024, interpolation=cv2.INTER_LINEAR)
    # Only the figure of a scan is used, so that all strips share one oil.
    figure = [v / nd.gaussian_filter(v, (60, 200, 0), mode="wrap") for v in (veneer, planks)]
    colour, high, rough = np.zeros((n, n, 3), "f4"), np.zeros((n, n), "f4"), np.full((n, n), 0.5, "f4")
    edge = np.round(np.arange(strips + 1) * n / strips).astype(int)
    base = np.array([0.800, 0.560, 0.330], "f4")
    for i in range(strips):
        a, b = edge[i], edge[i + 1]
        joints = np.sort(rng.uniform(0, n, rng.integers(2, 4)).astype(int))
        for j, start in enumerate(joints):
            end = joints[j + 1] if j + 1 < len(joints) else joints[0] + n
            long = end - start
            from_planks = rng.random() < 0.45
            src = figure[int(from_planks)]
            y0, x0 = rng.integers(0, src.shape[0] - (b - a)), rng.integers(0, src.shape[1])
            piece = src[y0 : y0 + b - a][:, (x0 + np.arange(long)) % src.shape[1]]
            tone = np.exp(rng.normal(0, 0.065)) * np.array([1, np.exp(rng.normal(0, 0.022)), np.exp(rng.normal(0, 0.06))])
            if rng.random() < 0.045:
                tone = tone * [0.80, 0.72, 0.66]  # the few dark red strips
            board = np.clip(piece, 0.45, 1.5) ** (1.0 if from_planks else 1.7) * base * tone
            at = (start + np.arange(long)) % n
            colour[a:b, at] = board
            crown = 1 - np.abs(np.linspace(-1, 1, b - a)) ** 6
            high[a:b, at] = crown[:, None] * 0.00035 + rng.normal(0, 0.00005)
            rough[a:b, at] = 0.5 + rng.normal(0, 0.06)
            colour[a:b, [start % n, (start + 1) % n]] *= 0.42
            high[a:b, start % n] = -0.0004
        colour[a] *= 0.40
        colour[a + 1] *= 0.80
        high[a] = -0.0005
    pores = nd.gaussian_filter(colour.mean(-1), 1)
    wear = noise(n, n, 5, 4)
    rough += 0.10 * wear + 0.25 * (nd.gaussian_filter(pores, 20) - pores)
    keep(out, "floor", colour, relief(high + pores * 0.0002, 2.28, rough))


def wood(scans, out, name, colour, seed, contrast=1.6):
    """Dark stained veneer, 1 m a tile."""
    v = scan(scans, "black_walnut_veneer_01")
    f = v / nd.gaussian_filter(v, 90, axes=(0, 1), mode="wrap")
    cloud = noise(1024, 1024, 3, seed, 4, 0.4)[..., None]
    keep(out, name, np.clip(f, 0.5, 1.5) ** contrast * np.array(colour) * (1 + 0.10 * cloud), None)


def plaster(out):
    """Rolled paint over a hand-textured wall: 0.8 m a tile."""
    n = 768
    lumps = noise(n, n, 40, 1, 3)
    broad = noise(n, n, 5, 2, 2)
    height = np.maximum(lumps, -0.3) * 0.00017 + noise(n, n, 160, 3, 2) * 0.00005 + broad * 0.0002
    keep(out, "plaster", None, relief(height, 0.8, 0.5 + 0.01 * lumps))


def creases(scans, out):
    """Slept-on cotton: long shallow pulls crossed by short sharp folds. One tile of 2.2 m covers the duvet."""
    n, metres = 1024, 2.2
    rng = np.random.default_rng(12)
    height = noise(n, n, 5, 5, 3) * 0.0032
    y, x = np.mgrid[0:n, 0:n] * (metres / n)
    for k in range(620):
        cx, cz = rng.uniform(0, metres, 2)
        a, long = rng.normal(0.6, 0.75), rng.gamma(2.6, 0.034)
        wide, tall = rng.uniform(0.003, 0.009), rng.uniform(0.0004, 0.0017) * rng.choice([1, 1, -0.7])
        dx, dz = (x - cx + metres / 2) % metres - metres / 2, (y - cz + metres / 2) % metres - metres / 2
        u, v = dx * np.cos(a) + dz * np.sin(a), -dx * np.sin(a) + dz * np.cos(a)
        v = v + rng.normal(0, 1.2) * u**2 + 0.006 * np.sin(u * rng.uniform(15, 40))
        height += tall * np.exp(-((v / wide) ** 2)) * np.clip(1 - (u / long) ** 2, 0, 1)
    keep(out, "creases", None, relief(height.astype("f4"), metres, 0.5 + 0 * y))
    weave = scan(scans, "cotton_jersey")
    keep(out, "cotton", np.clip(0.93 * weave / weave.mean((0, 1)), 0, 1)[::2, ::2])


def tiles(out, name, metres, count, colour, grout, seed, joint=0.0035, bump=0.0012, vary=0.02):
    """Square glazed tiles, ``count`` along a tile of ``metres``."""
    n = 1024
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n] / n * count
    fy, fx = y % 1, x % 1
    size = metres / count
    gap = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) * size
    face = np.clip((gap - joint / 2) / 0.0012, 0, 1)
    bevel = np.clip((gap - joint / 2) / 0.006, 0, 1) ** 0.5
    each = rng.normal(0, 1, (count, count))[y.astype(int), x.astype(int)]
    slope = rng.normal(0, 0.0045, (2, count, count))[:, y.astype(int), x.astype(int)]
    height = bevel * bump + face * ((fx - 0.5) * slope[0] + (fy - 0.5) * slope[1]) * size + noise(n, n, 14, seed, 2) * 0.00004
    c = np.array(grout) * (1 - face[..., None]) + np.array(colour) * (1 + vary * each[..., None]) * face[..., None]
    c *= 1 + 0.015 * noise(n, n, 9, seed + 1, 3)[..., None]
    keep(out, name, c, relief(height.astype("f4"), metres, 0.5 + 0.45 * (1 - face)))


def quartz(out):
    """Speckled tan counter, 0.5 m a tile."""
    n = 768
    rng = np.random.default_rng(8)
    pts = rng.uniform(0, n, (15000, 2))
    from scipy.spatial import cKDTree

    y, x = np.mgrid[0:n, 0:n]
    _, k = cKDTree(pts, boxsize=n).query(np.stack([y.ravel(), x.ravel()], 1), workers=2)
    palette = np.array([[0.80, 0.70, 0.55], [0.72, 0.58, 0.40], [0.86, 0.80, 0.70], [0.58, 0.43, 0.29], [0.66, 0.63, 0.58], [0.93, 0.90, 0.84]])
    kind = rng.choice(6, len(pts), p=[0.34, 0.24, 0.16, 0.10, 0.10, 0.06])
    c = palette[kind][k].reshape(n, n, 3) * (1 + rng.normal(0, 0.05, len(pts))[k].reshape(n, n, 1))
    keep(out, "quartz", nd.gaussian_filter(c, (0.6, 0.6, 0)))


def concrete(out):
    n = 768
    c = np.array([0.62, 0.60, 0.56]) * (1 + 0.07 * noise(n, n, 3, 21, 5)[..., None] + 0.05 * noise(n, n, 200, 22, 1)[..., None])
    keep(out, "concrete", c, relief(noise(n, n, 90, 23, 3) * 0.0004, 2.0, 0.5 + 0 * c[..., 0]))


def stucco(out):
    n = 768
    lumps = noise(n, n, 55, 31, 3)
    c = np.ones((n, n, 3)) * (0.96 + 0.02 * noise(n, n, 4, 33, 4)[..., None] + 0.02 * lumps[..., None])
    keep(out, "stucco", c * 0.97, relief(np.clip(lumps, -1, 1.4) * 0.0014, 1.2, 0.5 + 0 * lumps))


def woven(out):
    """Rush of the basket, the black net of the organiser and the bath mat share one weave."""
    n = 256
    y, x = np.mgrid[0:n, 0:n] / n * 8
    over = (np.floor(x) + np.floor(y)) % 2
    h = np.where(over > 0, np.sin((x % 1) * np.pi), np.sin((y % 1) * np.pi))
    grey = 0.45 + 0.5 * h * (1 + 0.15 * noise(n, n, 16, 41, 3))
    keep(out, "woven", np.repeat(grey[..., None], 3, 2), relief((h * 0.0022).astype("f4"), 0.09, 0.5 + 0 * h))


def elephant(out):
    """An own painting for the wall over the bed: an elephant's head from the front, thin paint on an ochre ground."""
    w, h = 1024, 784
    rng = np.random.default_rng(77)
    ground = np.array([0.74, 0.60, 0.40]) * (1 + 0.13 * noise(h, w, 3, 71, 5, 1.4)[..., None])
    drip = nd.gaussian_filter(rng.normal(0, 1, (h // 8, w)), (3, 1.6), mode="wrap")
    drip = cv2.resize(drip.astype("f4"), (w, h), interpolation=cv2.INTER_CUBIC)
    ground *= 1 + 0.9 * drip[..., None]
    ground = ground * (1 - 0.35 * np.clip(noise(h, w, 4, 72, 4) - 0.5, 0, 1)[..., None]) + 0.0

    def shape(points, blur):
        im = Image.new("L", (w * 2, h * 2))
        p = np.array(points, float)
        p = np.r_[p, p[:1]]
        t = np.arange(len(p))
        from scipy.interpolate import CubicSpline

        q = CubicSpline(t, p, bc_type="periodic")(np.linspace(0, len(p) - 1, 240))
        ImageDraw.Draw(im).polygon([tuple(v * 2) for v in q], fill=255)
        return np.asarray(im.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur)), "f4") / 255

    flip = lambda pts: [(w - x, y) for x, y in pts][::-1]
    ear = [(430, 190), (330, 120), (200, 110), (110, 180), (100, 300), (150, 420), (230, 500), (320, 505), (390, 430), (420, 320)]
    head = [(512, 95), (590, 110), (650, 180), (668, 290), (640, 400), (600, 480), (590, 600), (580, 740), (512, 790), (444, 740), (434, 600), (424, 480), (384, 400), (356, 290), (374, 180), (434, 110)]
    trunk = [(512, 330), (580, 380), (578, 520), (566, 640), (560, 800), (464, 800), (458, 640), (446, 520), (444, 380)]
    tusk = [(436, 540), (456, 560), (440, 640), (400, 700), (372, 712), (396, 670), (420, 600)]
    y, x = np.mgrid[0:h, 0:w].astype("f4")
    brush = nd.gaussian_filter(rng.normal(0, 1, (h, w)), (9, 1.2)) * 9
    across = nd.gaussian_filter(rng.normal(0, 1, (h, w)), (1.5, 9)) * 9
    paint = ground.copy()
    warp = lambda m, a: nd.map_coordinates(m, [y + a * brush, x + a * across], order=1, mode="nearest")

    def put(mask, colour, dense, texture=0.3):
        a = np.clip(mask * dense * (0.8 + texture * brush + 0.18 * across), 0, 1)[..., None]
        paint[:] = paint * (1 - a) + np.array(colour) * a

    for pts in (ear, flip(ear)):
        m = warp(shape(pts, 5), 5)
        put(m, (0.90, 0.85, 0.74), 0.82)
        inner = warp(shape([(512 + (px - 512) * 0.86, 300 + (py - 300) * 0.82) for px, py in pts], 24), 5)
        put(m * (1 - inner), (0.36, 0.27, 0.19), 0.55)
        put(inner * np.clip(noise(h, w, 7, 73, 3, 1.5), 0, 1), (0.52, 0.40, 0.28), 0.5)
    m = warp(shape(head, 4), 4)
    put(m, (0.86, 0.80, 0.69), 0.88)
    side = np.clip(np.abs(x - 512) / 165, 0, 1) ** 2.2
    put(m * side, (0.30, 0.22, 0.16), 0.75)
    t = warp(shape(trunk, 6), 4)
    put(t, (0.90, 0.85, 0.75), 0.55)
    rings = (np.sin(y / 9.5 + 0.9 * np.sin(x / 26) + brush * 0.8) > 0.35) * np.clip((y - 390) / 90, 0, 1)
    put(t * nd.gaussian_filter(rings.astype("f4"), 1.2), (0.28, 0.20, 0.15), 0.55)
    edge = np.clip(np.abs(x - 512) / 62, 0, 1) ** 4
    put(t * edge * np.clip((y - 360) / 80, 0, 1), (0.22, 0.15, 0.11), 0.7)
    for pts in (tusk, flip(tusk)):
        put(warp(shape(pts, 2), 2), (0.97, 0.94, 0.86), 1.0, 0.1)
    for s in (-1, 1):
        ex, ey = 512 + s * 112, 318
        d = np.hypot((x - ex) / 1.5, y - ey)
        put(np.exp(-((d / 30) ** 2)), (0.34, 0.25, 0.18), 0.6)
        put(np.exp(-((d / 9) ** 4)), (0.05, 0.04, 0.03), 1.0, 0.0)
        put(np.exp(-(((x - ex + 5) / 4) ** 2 + ((y - ey + 5) / 3) ** 2)), (0.95, 0.92, 0.86), 0.9, 0.0)
    folds = np.exp(-(((np.sin(x / 23 + 0.02 * y) * 0.6 + np.sin(y / 17 + 0.6 * np.sin(x / 40))) / 0.16) ** 2))
    put(m * folds * (y < 330), (0.40, 0.30, 0.22), 0.35)
    wash = np.clip(noise(h, w, 6, 75, 4, 0.5) - 0.7, 0, 1)
    put(wash, (0.95, 0.90, 0.78), 0.6)
    weave = 0.02 * (np.sin(x * 2.1) + np.sin(y * 2.1))
    keep(out, "elephant", np.clip(paint * (1 + weave[..., None]), 0.02, 1))


def sprig(out):
    """A small botanical print for the bathroom, own drawing."""
    im = Image.new("RGB", (512, 512), (244, 240, 230))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(5)
    stem = [(256 + 26 * np.sin(t * 2.2), 450 - 370 * t) for t in np.linspace(0, 1, 40)]
    d.line(stem, fill=(86, 98, 66), width=5)
    for i in range(3, 38, 3):
        x, y = stem[i]
        for s in (-1, 1):
            long, a = 92 * (1 - 0.55 * i / 40) * rng.uniform(0.85, 1.1), -0.75 + rng.normal(0, 0.1)
            u, v = np.array([s * np.cos(a), np.sin(a)]), np.array([-np.sin(a) * s, np.cos(a)])
            t = np.linspace(0, 1, 14)
            wide = np.sin(t * np.pi) ** 0.8 * long * 0.17
            ring = [tuple(np.array([x, y]) + u * long * p + v * q) for p, q in zip(t, wide)] + [tuple(np.array([x, y]) + u * long * p - v * q) for p, q in zip(t[::-1], wide[::-1])]
            d.polygon(ring, fill=tuple(int(c * rng.uniform(0.85, 1.12)) for c in (112, 134, 88)))
            d.line([(x, y), tuple(np.array([x, y]) + u * long * 0.93)], fill=(168, 180, 138), width=2)
    keep(out, "sprig", np.asarray(im.filter(ImageFilter.GaussianBlur(0.8)), "f4") / 255)


def street(scans, out):
    """What the ground, the pavements and the roofs outside are made of. Each picture is divided by its own mean in the game."""
    c, n = scan(scans, "asphalt_floor"), scan(scans, "asphalt_floor", "nor_gl")
    grey = c.mean(-1)
    grey = grey - nd.gaussian_filter(grey, 60, mode="wrap") + 0.45
    grit = np.clip(0.45 + (grey - 0.45) * 1.15, 0, 1)
    keep(out, "grit", np.array(Image.fromarray((np.repeat(grit[..., None], 3, 2) * 255).astype("u1")).resize((512, 512), Image.LANCZOS), "f4") / 255)
    slope = np.dstack([n[..., 0], n[..., 1], np.full(n.shape[:2], 0.5)])
    Image.fromarray((slope * 255).astype("u1")).resize((512, 512), Image.LANCZOS).save(out / "grit_n.png", optimize=True)
    # A pavement square of five feet: tooled edges a finger wide, brushed across, trodden darker in its middle.
    k = 768
    y, x = np.mgrid[0:k, 0:k] / k
    edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) * 1.52
    v = 0.60 * (1 + 0.055 * noise(k, k, 3, 51, 5) + 0.016 * noise(k, k, 190, 52, 1) + 0.02 * noise(k, k, 6, 53, 2, 30))
    v *= 1 + 0.06 * np.exp(-(((edge - 0.022) / 0.014) ** 2)) - 0.62 * np.exp(-((edge / 0.0045) ** 2)) - 0.10 * np.exp(-((edge / 0.05) ** 2))
    spots = (noise(k, k, 26, 54, 1) > 2.7).astype("f4")
    v *= 1 - 0.3 * nd.gaussian_filter(spots, 1.0)
    keep(out, "walk", v[..., None] * np.array([1.0, 0.985, 0.95]))
    # Asphalt shingles: courses of 14 cm, tabs of 30 cm, two metres square.
    rows, tabs, rng = 14, 20, np.random.default_rng(55)
    course, down = np.floor(y * rows).astype(int), (y * rows) % 1
    shift = rng.uniform(0, 1, rows)[course]
    tab = np.floor(x * tabs / 3 * 1.0 + shift * 1).astype(int) % 7
    along = (x * tabs / 3 + shift) % 1
    shade = rng.normal(0, 1, (rows, 7))[course, tab]
    v = 0.5 * (1 + 0.10 * shade + 0.09 * noise(k, k, 190, 56, 1) + 0.05 * noise(k, k, 3, 57, 3))
    slit = np.exp(-(((np.minimum(along, 1 - along)) * 0.3 / 0.004) ** 2)) * (down < 0.95)
    v *= 1 - 0.45 * slit - 0.42 * np.exp(-(((1 - down) * 0.143 / 0.010) ** 2)) - 0.12 * (1 - down) ** 4
    keep(out, "shingle", np.repeat(v[..., None], 3, 2))
    h = 0.006 * down + 0.0004 * noise(k, k, 190, 58, 1) - 0.003 * slit
    keep(out, "shingle", None, relief(h.astype("f4"), 2.0, 0.5 + 0 * h))


def oak(out):
    """Light oiled oak for shelves, tables and the desk, 1 m a tile, grain along u. Own drawing."""
    n = 768
    y, x = np.mgrid[0:n, 0:n] / n
    bend = 0.030 * noise(n, n, 2, 81, 3, 0.5) + 0.006 * noise(n, n, 7, 82, 2, 0.3)
    rings = 0.5 + 0.5 * np.sin(2 * np.pi * 15 * (y + bend))
    streak = nd.gaussian_filter1d(np.random.default_rng(83).normal(0, 1, (n, n)), 34, axis=1, mode="wrap")
    streak = nd.gaussian_filter1d(streak / streak.std(), 0.7, axis=0, mode="wrap")
    pore = nd.gaussian_filter1d(np.random.default_rng(84).normal(0, 1, (n, n)), 9, axis=1, mode="wrap")
    pore = np.clip(pore / pore.std() - 1.5, 0, 2)
    v = 1 - 0.085 * rings**2.2 + 0.035 * streak - 0.085 * pore + 0.035 * noise(n, n, 3, 85, 3, 0.4)
    red = 1 + 0.03 * rings
    keep(out, "oak", np.dstack([0.775 * v, 0.605 * v / red, 0.425 * v / red**2]))


def rug(out):
    """A flat-woven wool rug, 2.0 by 2.9 m: oat ground, a worn border and rows of small diamonds in rust and indigo. Own drawing."""
    w, h = 704, 1024
    y, x = np.mgrid[0:h, 0:w].astype("f4")
    u, v = x / w * 2.0, y / h * 2.9
    ground, rust, blue, dark = (np.array(c, "f4") for c in ((0.80, 0.745, 0.65), (0.66, 0.34, 0.22), (0.27, 0.34, 0.43), (0.34, 0.28, 0.24)))
    c = np.tile(ground, (h, w, 1))
    wear = noise(h, w, 9, 91, 4)

    def lay(mask, tone, most=0.9):
        a = (np.clip(mask, 0, 1) * np.clip(most + 0.16 * wear, 0.35, 1))[..., None]
        c[:] = c * (1 - a) + tone * a

    step = lambda t, e=0.006: np.clip(t / e, 0, 1)  # noqa: E731
    edge = np.minimum(np.minimum(u, 2.0 - u), np.minimum(v, 2.9 - v))
    for at, wide, tone in ((0.10, 0.018, dark), (0.16, 0.055, rust), (0.235, 0.012, dark)):
        lay(step(wide / 2 - np.abs(edge - at)), tone)
    inner = step(edge - 0.28)
    cell_u, cell_v = (u - 1.0) / 0.36, (v - 1.45) / 0.44
    k = np.round(cell_v)
    du, dv = (cell_u + 0.5 * (k % 2)) - np.round(cell_u + 0.5 * (k % 2)), cell_v - k
    # Woven shapes go up in steps.
    d = np.abs(np.round(du * 22) / 22) + np.abs(np.round(dv * 26) / 26)
    lay(inner * step(0.40 - d, 0.02) * step(d - 0.32, 0.02), dark, 0.8)
    lay(inner * step(0.25 - d, 0.02), np.where((k % 2)[..., None] > 0, blue, rust), 0.85)
    lay(inner * step(0.09 - d, 0.02), ground)
    weave = 0.035 * np.sin(y * np.pi) + 0.03 * np.sin(y * 1.1) * np.sin(x * 1.6) + 0.045 * nd.gaussian_filter(np.random.default_rng(92).normal(0, 1, (h, w)), (0.6, 2.5)) * 3
    abrash = 0.05 * nd.gaussian_filter1d(np.random.default_rng(93).normal(0, 1, h), 9)[:, None] * 5
    keep(out, "rug", c * (1 + weave + abrash + 0.03 * wear)[..., None])


def dunes(out):
    """A print for the wall behind the desk: flat hills over a pale sea under a low sun. Own drawing."""
    w, h = 720, 512
    y, x = np.mgrid[0:h, 0:w].astype("f4")
    u, v = x / w, y / h
    c = np.array([0.93, 0.88, 0.79]) * (1 - 0.10 * v[..., None]) + np.array([0.02, -0.02, -0.06]) * v[..., None]

    def lay(mask, tone):
        a = np.clip(mask, 0, 1)[..., None]
        c[:] = c * (1 - a) + np.array(tone) * a

    lay(np.clip((0.115 - np.hypot((u - 0.66) * w / h, v - 0.30)) * 300, 0, 1), (0.89, 0.55, 0.32))
    lay(np.clip((v - 0.50) * 400, 0, 1), (0.52, 0.66, 0.68))
    for j in range(7):
        t = 0.53 + 0.035 * j + 0.004 * np.sin(u * 20 + j)
        lay(np.clip(1 - np.abs(v - t) * 420, 0, 1) * (np.sin(u * (23 + 5 * j) + 2 * j) > 0.2) * 0.7, (0.82, 0.86, 0.82))
    for base, amp, f, ph, tone in ((0.47, 0.10, 3.1, 0.3, (0.62, 0.66, 0.60)), (0.60, 0.13, 2.3, 1.5, (0.47, 0.55, 0.46)), (0.78, 0.12, 2.0, 3.3, (0.71, 0.55, 0.38)), (0.93, 0.08, 2.9, 5.0, (0.33, 0.37, 0.32))):
        ridge = base + amp * (np.sin(u * f * 2 + ph) * 0.6 + np.sin(u * f * 4.7 + ph * 2) * 0.16) + (0.28 * np.clip(u - 0.25, 0, 1) if base < 0.65 else 0)
        lay(np.clip((v - ridge) * 260, 0, 1), tone)
    c *= 1 + 0.022 * noise(h, w, 60, 95, 3)[..., None]
    paper = (np.minimum(np.minimum(u * w / h, (1 - u) * w / h), np.minimum(v, 1 - v)) < 0.055)[..., None]
    keep(out, "dunes", np.where(paper, [0.95, 0.94, 0.90], c))


def laptop(out):
    """What is on the host's screen: a page of text beside a table, unreadable on purpose. Own drawing."""
    im = Image.new("RGB", (512, 320), (246, 247, 248))
    d, rng = ImageDraw.Draw(im), np.random.default_rng(97)
    d.rectangle((0, 0, 512, 16), fill=(222, 225, 229))
    d.rectangle((0, 16, 92, 320), fill=(36, 48, 62))
    for i in range(9):
        d.rectangle((12, 34 + i * 22, 12 + int(rng.integers(34, 66)), 39 + i * 22), fill=(126, 142, 158))
    d.rectangle((112, 34, 268, 44), fill=(48, 56, 66))
    for i in range(20):
        if i % 6 != 5:
            d.rectangle((112, 58 + i * 12, 112 + int(rng.integers(130, 186)), 61 + i * 12), fill=(150, 156, 164))
    for i in range(11):
        d.rectangle((322, 36 + i * 24, 494, 54 + i * 24), fill=(232, 238, 240) if i % 2 else (212, 226, 228))
        d.rectangle((330, 43 + i * 24, 330 + int(rng.integers(24, 76)), 47 + i * 24), fill=(104, 130, 138))
        d.rectangle((452, 43 + i * 24, 486, 47 + i * 24), fill=(196, 128, 92) if i % 4 == 2 else (126, 150, 140))
    keep(out, "laptop", np.asarray(im, "f4") / 255)


def main():
    scans, out = Path(sys.argv[1]).expanduser(), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    if "hall" in sys.argv:
        for draw in (oak, rug, dunes, laptop):
            draw(out)
        return
    if "street" in sys.argv:
        return street(scans, out)
    floor(scans, out)
    wood(scans, out, "chest", (0.285, 0.150, 0.100), 3)
    wood(scans, out, "boards", (0.17, 0.115, 0.09), 4, 1.3)
    plaster(out)
    creases(scans, out)
    tiles(out, "tile", 0.864, 8, (0.90, 0.90, 0.885), (0.80, 0.80, 0.78), 6)
    tiles(out, "band", 0.432, 4, (0.36, 0.315, 0.26), (0.76, 0.75, 0.72), 7, vary=0.05)
    tiles(out, "bathfloor", 1.22, 4, (0.80, 0.765, 0.70), (0.66, 0.63, 0.57), 9, joint=0.005, bump=0.0006, vary=0.02)
    quartz(out)
    concrete(out)
    stucco(out)
    woven(out)
    elephant(out)
    sprig(out)


if __name__ == "__main__":
    main()

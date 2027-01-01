"""What stands along streets and in no catalogue of the engine: rails, fences, walls, mesh, signs, tufts of grass, and the one picture that all plain paints and signs of a place share.

Each function draws into a tools.kerbside.mesh.Mesh. Lines are (n, 2) points on the ground in metres, h(points) gives the ground's heights. `solid` is a list that collects what stops feet and wheels.
sm_dewey/bend.py and sm_bubueys/street.py draw with it.
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from tools.kerbside import paint, rails, things
from tools.kerbside.mesh import unit

CELL, FIELD = 16, 256      # a paint's square in the picture, and how much of its breadth they take


def font(size): return ImageFont.load_default(size)   # Aileron, CC0, comes with Pillow


def words(d, box, lines, colour):
    """Lines of text, each as large as its share of the box allows."""
    x0, y0, x1, y1 = box
    whole, y = sum(s for _, s in lines), y0
    for text, share in lines:
        tall = (y1 - y0) * share / whole
        size = tall * 1.28
        while size > 4 and d.textlength(text, font=font(size)) > (x1 - x0): size *= 0.95
        d.text(((x0 + x1) / 2, y + tall / 2), text, fill=colour, font=font(size), anchor="mm", stroke_width=max(0, round(size / 34)), stroke_fill=colour)
        y += tall


def packed(names, looks, signs, wide=1024, tall=512):
    """One picture with a square for every plain paint on the left and the signs beside them. Alpha is how rough it is. Returns it and {finish: (u0, v0, u1, v1)}."""
    sheet, at = np.zeros((tall, wide, 4), "u1"), {}
    sheet[..., 3] = 140
    for k, name in enumerate(names):
        x, y = k % (FIELD // CELL) * CELL, k // (FIELD // CELL) * CELL
        c = np.clip(np.array(looks[name]["rgb"], float), 0, 1)
        srgb = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
        sheet[y:y + CELL, x:x + CELL] = [*np.round(srgb * 255), round(255 * looks[name].get("rough", 0.8))]
        at[name] = ((x + CELL / 2) / wide, (y + CELL / 2) / tall) * 2
    x = y = high = 0
    for name, i in sorted(signs.items(), key=lambda q: -q[1].size[1]):
        w, h = i.size
        if FIELD + 4 + x + w + 4 > wide: x, y, high = 0, y + high + 8, 0
        u, v = FIELD + 4 + x, y + 4
        if v + h > tall: raise SystemExit("The signs need a larger sheet")
        a = np.asarray(i)
        # Their edges go on a little, for the smaller copies of the sheet.
        sheet[v - 4:v + h + 4, u - 4:u + w + 4, :3] = np.pad(a, ((4, 4), (4, 4), (0, 0)), mode="edge")
        at["sign." + name] = (u / wide, v / tall, (u + w) / wide, (v + h) / tall)
        x, high = x + w + 8, max(high, h)
    return sheet, at


def fold(parts, looks, signs, double=("grass",), wide=1024, tall=512):
    """Puts every plain finish into `things`, and those of leaves that are seen from both sides into `blades`. Returns the parts, the picture's pixels and which finishes went in."""
    plain = sorted(n for n in parts if n in looks and not set(looks[n]) & {"map", "relief", "worn", "glow"} and not n.startswith(("pane", "wire", "paint", "concrete", "soil", "link", "panel")))
    picture, at = packed(plain, looks, signs, wide, tall)
    rows, out = {}, {}
    for name, (p, n, uv, f) in parts.items():
        if name not in at:
            out[name] = (p, n, uv, f)
            continue
        u0, v0, u1, v1 = at[name]
        t = uv[:, :2] / np.maximum(uv[:, :2].max(0), 1e-6) if name.startswith("sign.") and name not in plain else np.zeros((len(p), 2))
        rows.setdefault("blades" if name.startswith(double) else "things", []).append((p, n, np.c_[u0 + (u1 - u0) * t[:, 0], v1 + (v0 - v1) * t[:, 1]], f))
    for name, some in rows.items():
        base = np.cumsum([0] + [len(r[0]) for r in some])
        out[name] = (*(np.concatenate([r[i] for r in some]) for i in range(3)), np.concatenate([r[3] + b for r, b in zip(some, base)]))
    return out, picture, plain


def line3(line, y): return np.c_[line[:, 0], np.broadcast_to(y, len(line)), line[:, 1]]


def pieces(line, long):
    """A line cut into straight pieces of nearly `long` metres."""
    n = max(1, round(paint.length(line) / long))
    return list(zip((p := paint.even(line, paint.length(line) / n)), p[1:]))


def barrier(a, b, low, high, half=0.08):
    """What stops feet and wheels along a straight piece."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = unit(b - a)
    n = np.array([-t[1], t[0]]) * half
    return dict(ring=[(a - n).tolist(), (b - n).tolist(), (b + n).tolist(), (a + n).tolist()], low=round(float(low), 2), high=round(float(high), 2), mine=False)


def guard_rail(m, line, h, road, solid, ends=(True, True)):
    """A W-beam on blocks: `road` is +1 if the road lies on the left of the line."""
    way = unit(np.gradient(np.c_[line[:, 0], 0 * line[:, 0], line[:, 1]], axis=0))
    y = np.array([float(v) for v in h(line)])
    path = line3(line, y + 0.56)
    # Two waves that stand towards the road; `out` of a section is to the right of the way, and it runs upwards to look left.
    beam = [(0.0, -0.155), (0.055, -0.10), (0.055, -0.045), (0.005, 0.0), (0.055, 0.045), (0.055, 0.10), (0.0, 0.155)]
    front = [(-o * road, u) for o, u in beam][::road]
    rails.sweep(m, "rail.zinc", path, way, front, close=False)
    rails.sweep(m, "rail.back", path, way, [(o + 0.006 * road, u) for o, u in front][::-1], close=False)
    left = paint.left(line)
    step = max(1, round(1.9 / 0.5))
    for i in range(1, len(line) - 1, step):
        c = line[i] - left[i] * road * 0.16
        yaw = math.atan2(-way[i][2], way[i][0])
        m.box("rail.post", (c[0], y[i] + 0.34, c[1]), (0.15, 0.78, 0.17), yaw, step=9)
    for e, on in ((0, ends[0]), (-1, ends[1])):
        c = line[e] - left[e] * road * 0.03
        if on: m.box("rail.zinc", (c[0], y[e] + 0.56, c[1]), (0.10, 0.40, 0.14), math.atan2(-way[e][2], way[e][0]), step=9)
    for a, b in pieces(line, 2.4): solid.append(barrier(a, b, float(h(a)[0]) - 0.3, float(h(a)[0]) + 0.80, 0.16))


def boards(m, line, h, tall, finish, tones, rng, solid, pitch=0.152, gap=0.010, post="slate.post", steps=True, low=0.06):
    """A fence of lying boards between posts, its top in steps."""
    for a, b in pieces(line, 2.35):
        ya, yb = float(h(a)[0]), float(h(b)[0])
        t, long = unit(b - a), float(np.linalg.norm(b - a))
        out = np.array([-t[1], t[0]])
        top = max(ya, yb) + tall + (float(rng.choice([0.0, 0.06, 0.14])) if steps else 0.0)
        bottom = min(ya, yb) + low
        rows = int((top - bottom) / pitch)
        for k in range(rows):
            y1 = top - k * pitch
            y0 = y1 - pitch + gap
            name = f"{finish}.{int(rng.integers(tones))}"
            jog = float(rng.normal(0, 0.002))
            p = lambda q, y, o: np.array([q[0] + out[0] * (o + jog), y, q[1] + out[1] * (o + jog)])  # noqa: E731
            m.quad(name, p(a, y0, 0.012), p(b, y0, 0.012), p(b, y1, 0.012), p(a, y1, 0.012), (out[0], 0, out[1]), step=0.9)
            m.quad(name, p(a, y0, -0.012), p(b, y0, -0.012), p(b, y1, -0.012), p(a, y1, -0.012), (-out[0], 0, -out[1]), step=1.2)
            if k == 0: m.quad(name, p(a, y1, -0.012), p(b, y1, -0.012), p(b, y1, 0.012), p(a, y1, 0.012), (0, 1, 0), step=9)
        m.box(post, (a[0], (bottom + top) / 2 - 0.02, a[1]), (0.09, top - bottom - 0.02, 0.06), math.atan2(-t[1], t[0]), step=1.0)
        solid.append(barrier(a, b, bottom - 0.5, top))


def masonry(m, finish, line, h, tall, thick, solid=None, cap=None, level=False, foot=0.3, step=2.0, bite=0.6):
    """A wall along a line. `level`: each piece has a level top, as walls of blocks have."""
    for a, b in pieces(line, step):
        ya, yb = float(h(a)[0]), float(h(b)[0])
        t = unit(b - a)
        out = np.array([-t[1], t[0]]) * thick / 2
        ta, tb = (max(ya, yb) + tall,) * 2 if level else (ya + tall, yb + tall)
        p = lambda q, y, s: np.array([q[0] + out[0] * s, y, q[1] + out[1] * s])  # noqa: E731
        s0 = float(np.linalg.norm(a - line[0]))
        for s in (-1, 1): m.quad(finish, p(a, ya - foot, s), p(b, yb - foot, s), p(b, tb, s), p(a, ta, s), (out[0] * s, 0, out[1] * s), (s0, 0), bite)
        m.quad(cap or finish, p(a, ta, -1.12 if cap else -1), p(b, tb, -1.12 if cap else -1), p(b, tb, 1.12 if cap else 1), p(a, ta, 1.12 if cap else 1), (0, 1, 0), (s0, 0), bite)
        for q, v, y, s in ((a, -1, ta, ya), (b, 1, tb, yb)): m.quad(finish, p(q, s - foot, -1), p(q, s - foot, 1), p(q, y, 1), p(q, y, -1), (t[0] * v, 0, t[1] * v), step=9)
        if solid is not None: solid.append(barrier(a, b, min(ya, yb) - 0.5, max(ta, tb), max(thick / 2, 0.06)))


def chain_link(m, line, h, tall=1.8, solid=None, finish="link", every=3.0):
    """Wire mesh between posts, a rail on top. The wires are the game's to draw (link.gdshader): here it is a sheet whose layout is in metres."""
    along = 0.0
    spots = pieces(line, every)
    for k, (a, b) in enumerate(spots):
        ya, yb = float(h(a)[0]), float(h(b)[0])
        long = float(np.linalg.norm(b - a))
        q = [np.array([c[0], y, c[1]]) for c, y in ((a, ya + 0.03), (b, yb + 0.03), (b, yb + tall), (a, ya + tall))]
        n = np.cross(q[1] - q[0], q[3] - q[0])
        m.quad(finish, *q, n, (along, 0), 9)
        along += long
        m.tube("fence.steel", [q[3], q[2]], 0.021, 5)
        for c, y in ((a, ya),) + (((b, yb),) if k == len(spots) - 1 else ()): m.tube("fence.steel", [[c[0], y - 0.3, c[1]], [c[0], y + tall + 0.05, c[1]]], 0.030, 6)
        if solid is not None: solid.append(barrier(a, b, min(ya, yb) - 0.6, max(ya, yb) + tall, 0.05))


def pillars(m, line, h, solid, low=0.45, high=1.05, every=2.1, wide=0.38, white="wall.white", rail="iron", bars=0.125, top=None):
    """White pillars on a low wall with upright iron bars between."""
    spots = pieces(line, every)
    for k, (a, b) in enumerate(spots):
        ya, yb = float(h(a)[0]), float(h(b)[0])
        t, long = unit(b - a), float(np.linalg.norm(b - a))
        yaw = math.atan2(-t[1], t[0])
        for c, y in ((a, ya),) + (((b, yb),) if k == len(spots) - 1 else ()):
            m.box(white, (c[0], y + high / 2 - 0.15, c[1]), (wide, high + 0.3, wide), yaw, step=0.6)
            m.box(white, (c[0], y + high + 0.03, c[1]), (wide + 0.08, 0.06, wide + 0.08), yaw, step=9)
        if low: masonry(m, white, np.array([a, b]), h, low, 0.16)
        y0, y1 = max(ya, yb) + low + 0.06, max(ya, yb) + (top or high) - 0.10
        for y in (y0, y1): m.box(rail, ((a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2), (long - wide, 0.028, 0.028), yaw, step=9)
        for s in np.arange(wide / 2 + bars, long - wide / 2, bars):
            c = a + t * s
            m.box(rail, (c[0], (y0 + y1) / 2, c[1]), (0.014, y1 - y0, 0.014), yaw, sides="xXzZ", step=9)
        solid.append(barrier(a, b, min(ya, yb) - 0.5, max(ya, yb) + high, 0.12))


def pickets(m, line, h, solid, tall=1.0, finish="picket", pitch=0.14):
    for a, b in pieces(line, 2.2):
        ya, yb = float(h(a)[0]), float(h(b)[0])
        t, long = unit(b - a), float(np.linalg.norm(b - a))
        yaw = math.atan2(-t[1], t[0])
        for s in np.arange(pitch / 2, long, pitch):
            c, y = a + t * s, ya + (yb - ya) * s / long
            m.box(finish, (c[0], y + tall / 2, c[1]), (0.085, tall - 0.06, 0.018), yaw, sides="xXzZY", step=9)
        for v in (0.25, 0.75): m.tube(finish, [[a[0], ya + tall * v, a[1]], [b[0], yb + tall * v, b[1]]], 0.03, 4)
        m.box(finish, (a[0], ya + tall / 2, a[1]), (0.10, tall + 0.1, 0.10), yaw, step=9)
        solid.append(barrier(a, b, min(ya, yb) - 0.5, max(ya, yb) + tall))


def board(m, name, x, y, z, to, wide, tall, diamond=False, back="sign.back"):
    """A sheet of metal with something on it. y is its middle."""
    at, out = things._facing(x, y, z, to)
    ring = [(-wide / 2, 0), (0, -wide / 2), (wide / 2, 0), (0, wide / 2)] if diamond else [(-wide / 2, -tall / 2), (wide / 2, -tall / 2), (wide / 2, tall / 2), (-wide / 2, tall / 2)]
    p = np.array([at(r, u, 0.036) for r, u in ring])
    uv = np.array(ring) + [wide / 2, (wide if diamond else tall) / 2]
    m.add("sign." + name, p, np.tile(out, (4, 1)), uv, [[0, 1, 2], [0, 2, 3]])
    p = np.array([at(r, u, 0.030) for r, u in ring])
    m.add(back, p, np.tile(-out, (4, 1)), uv, [[0, 1, 2], [0, 2, 3]])


def post(m, x, y, z, tall, finish="sign.post"): m.tube(finish, [[x, y - 0.2, z], [x, y + tall, z]], 0.030, 6, ends=True)


def tuft(m, x, y, z, size, rng, blades=150, plumes=34):
    """Purple fountain grass: blades that fall outwards, and ears over them."""
    for kind, many, long, wide in (("blade", blades, 0.80, 0.0065), ("ear", plumes, 1.02, 0.016)):
        a, lean = rng.uniform(0, 2 * np.pi, many), rng.uniform(0.10, 1.0, many) ** 0.8
        d = np.c_[np.cos(a), np.sin(a)]
        L = long * size * rng.uniform(0.75, 1.1, many)
        root = d * rng.uniform(0, 0.10, (many, 1)) * size
        t = np.array([0, 0.4, 0.75, 1.0])
        out = L[:, None] * lean[:, None] * (0.25 * t + 0.62 * t**2)
        up = L[:, None] * (t - (0.18 + 0.50 * lean[:, None]) * t**2.2)
        side = np.c_[-d[:, 1], d[:, 0]]
        w = (wide * np.array([1.0, 1.0, 0.7, 0.1]) if kind == "blade" else 0.0022 * np.ones(4)) * max(size, 0.7)
        c = np.stack([x + root[:, :1] + d[:, :1] * out, y + up, z + root[:, 1:] + d[:, 1:] * out], -1)
        off = np.stack([side[:, :1] * w, 0 * up, side[:, 1:] * w], -1)
        p = np.stack([c - off, c + off], 2).reshape(-1, 3)
        n = np.repeat(unit(np.c_[d[:, 0] * 0.35, np.ones(many), d[:, 1] * 0.35]), 8, 0)
        base = np.arange(many)[:, None] * 8
        f = (base[:, :, None] + np.array([[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4], [4, 5, 7], [4, 7, 6]])[None]).reshape(-1, 3)
        pick = rng.integers(0, 3, many)
        for k in range(3):
            own = np.repeat(pick == k, 6)
            if own.any(): m.add(f"grass.{kind}.{k}", p, n, np.zeros((len(p), 2)), f[own])
        if kind == "ear":
            # The ear itself, two crossed leaves of it.
            tip, mid = c[:, 3], c[:, 2] * 0.55 + c[:, 1] * 0.45
            way = unit(tip - mid)
            for s in (np.c_[side[:, 0], 0 * a, side[:, 1]], unit(np.cross(way, np.c_[side[:, 0], 0 * a, side[:, 1]]))):
                q = np.stack([mid, mid * 0.5 + tip * 0.5 - s * 0.011 * size, mid * 0.5 + tip * 0.5 + s * 0.011 * size, tip + way * 0.05], 1).reshape(-1, 3)
                b = np.arange(many)[:, None] * 4
                m.add("grass.plume", q, np.repeat(unit(np.c_[d[:, 0] * 0.3, np.ones(many), d[:, 1] * 0.3]), 4, 0), np.zeros((len(q), 2)), (b[:, :, None] + np.array([[0, 1, 2], [1, 3, 2]])[None]).reshape(-1, 3))


def agave(m, x, y, z, size, rng, leaves=26, finish="grass.agave"):
    for k in range(leaves):
        a, up = k * 2.39996 + rng.normal(0, 0.1), np.interp(k / leaves, [0, 1], [0.25, 1.35])
        d, side = np.array([math.cos(a) * math.cos(up), math.sin(up), math.sin(a) * math.cos(up)]), np.array([-math.sin(a), 0, math.cos(a)])
        L = size * rng.uniform(0.85, 1.1)
        t = np.array([0.0, 0.35, 0.7, 1.0])
        c = np.array([x, y + 0.05, z]) + np.outer(t * L, d) - np.outer(0.18 * L * t**2, [0, 1, 0])
        w = L * np.array([0.10, 0.125, 0.085, 0.004])
        p = np.stack([c - np.outer(w, side), c + np.outer(w, side)], 1).reshape(-1, 3)
        m.add(f"{finish}.{k % 2}", p, np.tile(unit(np.cross(side, d) * np.sign(np.cross(side, d)[1] + 1e-6) + [0, 0.3, 0]), (8, 1)), np.zeros((8, 2)), [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4], [4, 5, 7], [4, 7, 6]])


def blocks(out, n=1024):
    """Concrete blocks, 40 by 20 cm, painted over: 3.2 m of wall, drawn here. Two pictures, the second with the way each spot looks."""
    rng = np.random.default_rng(8)
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 3.2
    from scipy import ndimage as nd
    row = np.floor(y / 0.2).astype(int)
    u = (x + 0.2 * (row % 2)) % 0.4
    edge = np.minimum(np.minimum(u, 0.4 - u), np.minimum(y % 0.2, 0.2 - y % 0.2))
    joint = np.exp(-(edge / 0.007) ** 2)
    noise = lambda s, seed: (lambda a: a / a.std())(nd.gaussian_filter(np.random.default_rng(seed).normal(size=(n, n)), s, mode="wrap"))  # noqa: E731
    which = (row * 97 + np.floor((x + 0.2 * (row % 2)) / 0.4).astype(int) % 8 * 31) % 211
    tone = rng.normal(0, 0.035, 211)[which]
    run = nd.gaussian_filter(np.random.default_rng(3).normal(size=(n, n)), (60, 5), mode="wrap")
    c = 0.80 * (1 + tone + 0.028 * noise(2, 1) + 0.045 * noise(30, 2) + 0.05 * run / run.std() * 0.6 - 0.20 * joint)
    high = -0.6 * joint + 0.05 * noise(1.5, 4)
    gy, gx = np.gradient(high * 9)
    k = np.stack([-gx, gy, np.ones_like(gx)], -1)
    k /= np.linalg.norm(k, axis=-1, keepdims=True)
    Image.fromarray((np.clip(np.stack([c, c * 0.995, c * 0.985], -1), 0, 1) * 255 + 0.5).astype("u1")).save(out / "blocks.jpg", quality=86)
    Image.fromarray(((k * 0.5 + 0.5) * 255 + 0.5).astype("u1")).resize((512, 512), Image.LANCZOS).save(out / "blocks_n.png", optimize=True)

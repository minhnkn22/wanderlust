"""The guest room on Dewey Street, from its measurements to a model with baked light.

    room.py ATUM MAPS OUT [draft|plan]      ATUM is a checkout of Atum World with tools/interior/guest.py

Room frame: metres, x from the bath and entrance wall to the head of the bed, y up from the oak floor, z from the
window wall to the closet. The street is -z. Behind the door, at -x, lies the shared area, which hall.py draws. The room is what
pictures of the real one show, so nothing in it moves for the sake of the house round it. README.md says where each number is from.
"""
import json
import sys
from math import cos, pi, sin
from pathlib import Path

import numpy as np

ATUM, MAPS, OUT = (Path(p).expanduser().resolve() for p in sys.argv[1:4]) if len(sys.argv) > 3 else (None, None, None)
if ATUM:
    sys.path.insert(0, str(ATUM))
from tools.interior import get  # noqa: E402
from tools.interior.guest import bend, slats_at  # noqa: E402
from tools.interior.scene import Scene  # noqa: E402

TALL, WIDE, DEEP = 2.50, 3.52, 3.23
CLOSET = dict(x0=1.41, x1=3.19, top=2.04, face=3.23, back=3.95)
ENTRY = dict(x=-0.26, z0=3.14, z1=3.90, top=2.03)
BATH = dict(x0=-1.60, x1=-0.12, z1=2.75, door=(0.785, 1.37), top=2.04)
WINDOW = dict(x0=0.055, x1=2.035, y0=0.86, y1=2.03, post=1.045)
OUTSIDE = -1.80  # face of the wall on the far side of the bath


def linear(r, g, b):
    c = np.array([r, g, b]) / 255
    return np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92).round(5).tolist()


# Finish: colour (display values), roughness, metal, picture, metres a tile, opacity, glow. ``relief`` names a
# picture of slopes if it is not the colour's own, ``shine`` the reflection straight on (0.04 is paint and varnish).
F = {
    "hidden": dict(rgb=(12, 11, 10), rough=1.0),
    "wall": dict(rgb=(222, 212, 198), rough=0.62, relief="plaster", scale=0.8),
    "bathwall": dict(rgb=(206, 200, 187), rough=0.5, relief="plaster", scale=0.8),
    "ceiling": dict(rgb=(241, 238, 232), rough=0.9, relief="plaster", scale=1.1),
    "trim": dict(rgb=(236, 234, 229), rough=0.32),
    "door": dict(rgb=(229, 225, 217), rough=0.42),
    "slider": dict(rgb=(231, 229, 224), rough=0.5),
    "floor": dict(rgb=(255, 255, 255), rough=0.24, map="floor", scale=2.28),
    "chest": dict(rgb=(255, 255, 255), rough=0.34, map="chest", scale=1.0, uv="upright"),
    "boards": dict(rgb=(255, 255, 255), rough=0.36, map="boards", scale=1.0, uv="upright"),
    "pine": dict(rgb=(214, 184, 140), rough=0.6),
    "iron": dict(rgb=(30, 30, 31), rough=0.42),
    "plastic": dict(rgb=(27, 27, 29), rough=0.38),
    "leather": dict(rgb=(28, 28, 31), rough=0.45, relief="plaster", scale=0.25),
    "nickel": dict(rgb=(196, 190, 182), rough=0.3, metal=1.0),
    "chrome": dict(rgb=(222, 224, 226), rough=0.06, metal=1.0),
    "duvet": dict(rgb=(230, 208, 197), rough=0.92, map="cotton", relief="creases", scale=0.264, relief_scale=2.2),
    "band": dict(rgb=(84, 90, 112), rough=0.92, map="cotton", relief="creases", scale=0.264, relief_scale=2.2),
    "sheet": dict(rgb=(76, 86, 116), rough=0.92, map="cotton", relief="creases", scale=0.264, relief_scale=2.2),
    "piping": dict(rgb=(214, 160, 62), rough=0.8),
    "white": dict(rgb=(238, 238, 236), rough=0.34),
    "blind": dict(rgb=(240, 239, 235), rough=0.42),
    "cord": dict(rgb=(228, 226, 220), rough=0.9),
    "cabinet": dict(rgb=(234, 235, 234), rough=0.36),
    "quartz": dict(rgb=(255, 255, 255), rough=0.16, map="quartz", scale=0.5),
    "ceramic": dict(rgb=(243, 243, 240), rough=0.10),
    "tile": dict(rgb=(255, 255, 255), rough=0.12, map="tile", scale=0.864, uv="tile"),
    "band_tile": dict(rgb=(255, 255, 255), rough=0.12, map="band", scale=0.432, uv="tile"),
    "bathfloor": dict(rgb=(255, 255, 255), rough=0.38, map="bathfloor", scale=1.22),
    "towel": dict(rgb=(240, 239, 235), rough=0.96, relief="plaster", scale=0.12),
    "rush": dict(rgb=(118, 84, 60), rough=0.8, map="woven", scale=0.09),
    "mat": dict(rgb=(176, 140, 104), rough=0.95, map="woven", scale=0.05),
    "blackcloth": dict(rgb=(30, 31, 34), rough=0.95),
    "red": dict(rgb=(168, 34, 36), rough=0.9),
    "twig": dict(rgb=(98, 64, 46), rough=0.8),
    "amber": dict(rgb=(74, 40, 20), rough=0.12),
    "leaf": dict(rgb=(74, 110, 62), rough=0.5),
    "painting": dict(rgb=(255, 255, 255), rough=0.75, map="elephant", scale=1.0, whole=True),
    "print": dict(rgb=(255, 255, 255), rough=0.7, map="sprig", scale=1.0, whole=True),
    "stucco": dict(rgb=(232, 226, 212), rough=0.9, map="stucco", scale=1.2),
    "concrete": dict(rgb=(255, 255, 255), rough=0.85, map="concrete", scale=2.0),
    "mirror": dict(rgb=(225, 230, 230), rough=0.02, metal=1.0),
    "glass": dict(rgb=(200, 222, 218), rough=0.03, opacity=0.10),
    "lampglass": dict(rgb=(255, 226, 184), rough=0.4, glow=1.0),
    "bathglass": dict(rgb=(255, 222, 170), rough=0.4, glow=1.0),
    "deskbulb": dict(rgb=(255, 226, 184), rough=0.4, glow=1.0),
    "screen": dict(rgb=(255, 255, 255), rough=0.12, glow=1.0),
    "digits": dict(rgb=(255, 255, 255), rough=0.2, glow=1.0),
}
STRUCTURE = ("wall", "bathwall", "ceiling", "floor", "tile", "band_tile", "bathfloor", "stucco", "concrete")


class Room(Scene):
    BACK = "Back"  # stands where another part of the house does, so that no sky shines in through a crack. Of the finish "hidden", and not written.

    def __init__(self, finishes):
        super().__init__()
        self.F = finishes

    def passes(self, m):
        return m == "glass"

    def shaded(self, m):
        return m not in ("glass", "mirror", "hidden") and not self.F[m].get("glow")

    def lit(self, group):
        return True


def scene(finishes=None):
    finishes = finishes or F
    s = Room(finishes)
    looks, classes = {}, {}
    for name, f in finishes.items():
        looks[name] = (linear(*f["rgb"]), f["rough"], f.get("metal", 0), f.get("map", ""), 1.0, f.get("opacity", 1), f.get("glow", 0))
        classes[name] = dict(uv=f.get("uv"), name="emulsion" if name in STRUCTURE else name)
    s.paint(looks, classes)
    return s


def put(s, kind, x, z, yaw=0.0, y=0.0, finish=None, id=None, style=None, **params):
    """One archetype of the kit, its front turned from +z by ``yaw`` degrees."""
    item = get(kind)
    p = item.fill(style, params)
    given = dict(finish or {})
    roles = {role: given[slot] for slot, role in item.slots.items() if slot in given}
    roles |= {role: m for role, m in given.items() if role not in item.slots}  # what the kit gives no slot is called by its role
    lacking = [slot for slot in item.slots if slot not in given]
    if lacking:
        raise ValueError(f"{kind} needs a finish for {lacking}")
    with s.frame(x, y, z, yaw * pi / 180), s.owned(id or kind, roles):
        item.build(s, p)


def wall(s, m, a, b, thick, holes=(), top=TALL, low=0.0):
    """A wall along x or z from a to b, solid towards the right of a-b seen from above, with holes (from, to, low, high)."""
    a, b = np.array(a, float), np.array(b, float)
    long = np.linalg.norm(b - a)
    yaw = -np.arctan2(b[1] - a[1], b[0] - a[0])
    with s.frame(a[0], 0, a[1], yaw):
        at = 0.0
        for h0, h1, y0, y1 in sorted(holes):
            if h0 > at + 1e-6:
                s.box(m, (at + h0) / 2, (low + top) / 2, thick / 2, h0 - at, top - low, abs(thick))
            if y0 > low + 1e-6:
                s.box(m, (h0 + h1) / 2, (low + y0) / 2, thick / 2, h1 - h0, y0 - low, abs(thick))
            if y1 < top - 1e-6:
                s.box(m, (h0 + h1) / 2, (y1 + top) / 2, thick / 2, h1 - h0, top - y1, abs(thick))
            at = h1
        if long > at + 1e-6:
            s.box(m, (at + long) / 2, (low + top) / 2, thick / 2, long - at, top - low, abs(thick))


def slab(s, m, x0, x1, z0, z1, y, up=True):
    """A floor or a ceiling. Its map lies along x."""
    x, z = np.meshgrid([x0, x1], [z1, z0] if up else [z0, z1])
    p = np.stack([x, 0 * x + y, z], -1)
    s.patch(m, p, np.tile([0.0, 1.0 if up else -1.0, 0.0], (2, 2, 1)), np.stack([x, -z], -1))


def base(s, x0, z0, x1, z1, h=0.095, t=0.013):
    """Baseboard on the left of the way from one point to the other, seen from above, where the room is."""
    a, b = np.array([x0, z0]), np.array([x1, z1])
    with s.frame(x0, 0, z0, -np.arctan2(z1 - z0, x1 - x0)):
        long = float(np.linalg.norm(b - a))
        s.box("trim", long / 2, h / 2 - 0.004, -t / 2 + 0.0005, long, h - 0.008, t, 0.001)
        s.box("trim", long / 2, h - 0.006, -t / 2 + 0.0025, long, 0.012, t - 0.004, 0.003, 2)


def casing(s, x, z, yaw, w, h, wide=0.06, t=0.016, sill=False):
    """Flat trim round an opening of ``w`` by ``h`` standing on the floor, its middle at x, z on the wall's face."""
    with s.frame(x, 0, z, yaw * pi / 180):
        for e in (-1, 1):
            s.box("trim", e * (w + wide) / 2, (h + wide) / 2, t / 2, wide, h + wide, t, 0.003, 2)
        s.box("trim", 0, h + wide / 2, t / 2, w, wide, t, 0.003, 2)


def jamb(s, x, z, yaw, w, h, deep, stop=0.0):
    """The lining of an opening, from the face at x, z back into the wall."""
    with s.frame(x, 0, z, yaw * pi / 180):
        for e in (-1, 1):
            s.box("trim", e * (w / 2 - 0.009), h / 2, -deep / 2, 0.018, h, deep + 0.002, 0.001)
        s.box("trim", 0, h - 0.009, -deep / 2, w - 0.036, 0.018, deep + 0.002, 0.001)
        if stop:  # what the shut leaf rests against
            for e in (-1, 1):
                s.box("trim", e * (w / 2 - 0.024), h / 2, -(deep + stop) / 2, 0.016, h - 0.03, deep - stop, 0.001)
            s.box("trim", 0, h - 0.024, -(deep + stop) / 2, w - 0.036, 0.016, deep - stop, 0.001)


def outlet(s, x, y, z, yaw, switch=False, gang=1):
    with s.frame(x, y, z, yaw * pi / 180):
        w = 0.07 + 0.046 * (gang - 1)
        s.box("white", 0, 0, 0.003, w, 0.115, 0.006, 0.002, 2)
        if switch:
            with s.frame(0, 0, 0.006, pitch=0.06):
                s.box("white", 0, 0, 0.002, 0.033, 0.066, 0.006, 0.001)
        else:
            for e in (-1, 1):
                s.box("white", 0, e * 0.0195, 0.0065, 0.034, 0.028, 0.004, 0.0015)
                for q in (-1, 1):
                    s.box("plastic", q * 0.0063, e * 0.0195 + 0.003, 0.0086, 0.0018, 0.0075, 0.0006)


def shell(s):
    s.group = "Bedroom"
    c, e, b, w = CLOSET, ENTRY, BATH, WINDOW
    # Floors and ceilings.
    slab(s, "floor", 0, WIDE, 0, DEEP, 0)
    slab(s, "floor", 0, 1.05, DEEP, c["back"], 0)
    slab(s, "floor", ENTRY["x"] - 0.06, 0, 3.08, c["back"], 0)
    slab(s, "ceiling", 0, WIDE, 0, DEEP, TALL, False)
    slab(s, "ceiling", 0, 1.05, DEEP, c["back"], TALL, False)
    slab(s, "ceiling", ENTRY["x"], 0, 3.08, c["back"], TALL, False)
    # Walls, each seen from the room: window, head of the bed, closet, entrance, television.
    wall(s, "wall", (WIDE, 0), (0, 0), 0.15, [(WIDE - w["x1"], WIDE - w["x0"], w["y0"], w["y1"])])
    wall(s, "wall", (WIDE, c["back"] + 0.1), (WIDE, -0.15), 0.12)
    wall(s, "wall", (1.05, DEEP), (WIDE, DEEP), 0.10, [(c["x0"] - 1.05, c["x1"] - 1.05, 0, c["top"])])
    wall(s, "wall", (1.05, c["back"]), (1.05, DEEP + 0.10), -0.10)
    wall(s, "wall", (-0.38, c["back"]), (WIDE, c["back"]), 0.10)
    wall(s, "wall", (e["x"], c["back"]), (e["x"], 3.08), -0.12, [(c["back"] - e["z1"], c["back"] - e["z0"], 0, e["top"])])
    wall(s, "wall", (0, 3.08), (0, 0), -0.12, [(3.08 - b["door"][1], 3.08 - b["door"][0], 0, b["top"])])
    wall(s, "wall", (e["x"] - 0.12, 3.08), (-0.12, 3.08), -0.10)
    # Trim.
    jamb(s, 0, sum(b["door"]) / 2, 90, b["door"][1] - b["door"][0], b["top"], 0.12)
    casing(s, 0, sum(b["door"]) / 2, 90, b["door"][1] - b["door"][0], b["top"])
    casing(s, b["x1"], sum(b["door"]) / 2, -90, b["door"][1] - b["door"][0], b["top"])
    jamb(s, e["x"], (e["z0"] + e["z1"]) / 2, 90, e["z1"] - e["z0"], e["top"], 0.12, 0.052)
    s.box("trim", e["x"] + 0.008, 1.035, e["z0"] - 0.024, 0.016, 2.07, 0.05, 0.003)
    s.box("trim", e["x"] + 0.008, 1.035, e["z1"] + 0.022, 0.016, 2.07, 0.046, 0.003)
    s.box("trim", e["x"] + 0.008, e["top"] + 0.025, (e["z0"] + e["z1"]) / 2, 0.016, 0.05, 0.76, 0.003)
    for x0, z0, x1, z1 in (
        (0, 0, WIDE, 0), (WIDE, 0, WIDE, DEEP), (WIDE, DEEP, c["x1"], DEEP), (c["x0"], DEEP, 1.05, DEEP), (1.05, DEEP, 1.05, c["back"]),
        (1.05, c["back"], e["x"], c["back"]), (0, 3.08, 0, b["door"][1] + 0.06), (0, b["door"][0] - 0.06, 0, 0),
    ):  # fmt: skip
        base(s, x0, z0, x1, z1)
    # The window: two units side by side behind one trim, each a fixed and a sliding pane in white frames.
    top, low = w["y1"], w["y0"]
    for x in (w["x0"] - 0.028, w["x1"] + 0.028):
        s.box("trim", x, (top + low) / 2, 0.008, 0.056, top - low + 0.02, 0.016, 0.003)
    s.box("trim", (w["x0"] + w["x1"]) / 2, top + 0.035, 0.009, w["x1"] - w["x0"] + 0.112, 0.07, 0.018, 0.003)
    s.box("trim", (w["x0"] + w["x1"]) / 2, low - 0.012, 0.012, w["x1"] - w["x0"] + 0.15, 0.024, 0.075, 0.004, 2)
    s.box("trim", (w["x0"] + w["x1"]) / 2, low - 0.055, 0.007, w["x1"] - w["x0"] + 0.112, 0.06, 0.014, 0.003)
    for x in (w["x0"] + 0.01, w["post"], w["x1"] - 0.01):
        s.box("trim", x, (top + low) / 2, -0.075, 0.075 if x == w["post"] else 0.02, top - low, 0.15, 0.001)
    for y in (low + 0.01, top - 0.01):
        s.box("trim", (w["x0"] + w["x1"]) / 2, y, -0.075, w["x1"] - w["x0"], 0.02, 0.15, 0.001)
    for x0, x1 in ((w["x0"] + 0.02, w["post"] - 0.0375), (w["post"] + 0.0375, w["x1"] - 0.02)):
        middle = (low + top) / 2 + 0.04
        for (y0, y1), z in (((low + 0.02, middle + 0.02), -0.088), ((middle - 0.02, top - 0.02), -0.112)):
            for x in (x0 + 0.02, x1 - 0.02):
                s.box("trim", x, (y0 + y1) / 2, z, 0.04, y1 - y0, 0.024, 0.002)
            for y in (y0 + 0.02, y1 - 0.02):
                s.box("trim", (x0 + x1) / 2, y, z, x1 - x0 - 0.08, 0.04, 0.024, 0.002)
            s.box("glass", (x0 + x1) / 2, (y0 + y1) / 2, z, x1 - x0 - 0.08, y1 - y0 - 0.08, 0.004)
    outlet(s, 1.75, 0.48, 0, 0)
    outlet(s, 0, 1.23, 2.90, 90, True)
    put(s, "air_grille", 0, 2.495, 90, finish=dict(frame="white", blades="plastic"), width=0.35, height=0.245, bottom=2.235, blades=2)
    with s.frame(0, 2.3575, 2.495, pi / 2):
        for x in np.linspace(-0.145, 0.145, 17):
            s.box("white", x, 0, 0.012, 0.0035, 0.2, 0.012)
    with s.frame(0.67, TALL, 3.5):
        put(s, "ceiling_fitting", 0, 0, finish=dict(body="white", dark="plastic", metal="chrome"), width=0.12)
    with s.frame(1.77, TALL, 1.6):
        put(s, "dome_light", 0, 0, finish=dict(ring="nickel", bowl="lampglass"), id="ceiling lamp", glow=0.62)


def closet(s):
    s.group = "Closet"
    c = CLOSET
    slab(s, "floor", 1.15, WIDE, DEEP, c["back"], 0)
    slab(s, "ceiling", 1.15, WIDE, DEEP + 0.1, c["back"], TALL, False)
    base(s, WIDE, c["back"], 1.15, c["back"])
    x = (c["x0"] + c["x1"]) / 2
    with s.frame(x, 0, DEEP + 0.004, pi):
        for e in (-1, 1):
            s.box("wall", e * (c["x1"] - c["x0"]) / 2, c["top"] / 2, -0.05, 0.004, c["top"], 0.098)
    # Seen from the room the outer leaf stands at the bed's end.
    put(s, "bypass_doors", x, DEEP + 0.004, 180, finish=dict(leaves="slider", track="nickel", pull="nickel"), id="closet doors",
        width=c["x1"] - c["x0"] - 0.006, height=c["top"], front="left")  # fmt: skip
    s.box("white", (1.15 + WIDE) / 2, 1.70, c["back"] - 0.16, WIDE - 1.17, 0.018, 0.30, 0.001)
    s.box("trim", (1.15 + WIDE) / 2, 1.665, c["back"] - 0.012, WIDE - 1.17, 0.05, 0.02, 0.001)
    s.rod("nickel", [1.15, 1.62, c["back"] - 0.30], [WIDE, 1.62, c["back"] - 0.30], 0.016, k=16)
    rng = np.random.default_rng(6)
    for i, x in enumerate(np.r_[np.linspace(1.88, 2.02, 6), np.linspace(2.06, 2.24, 5)]):
        m = "pine" if i < 6 else "plastic"
        with s.frame(x + rng.normal(0, 0.004), 1.62, c["back"] - 0.30, pi / 2 + rng.normal(0, 0.09), roll=rng.normal(0, 0.02)):
            hook = [[0.018 * sin(a), 0.018 * cos(a), 0] for a in np.linspace(-1.9, pi, 12)] + [[0, -0.05, 0]]
            s.tube("nickel", hook, 0.0016, 6)
            s.beam(m, bend([[-0.215, -0.135, 0.012], [-0.12, -0.085, 0.004], [0, -0.05, 0], [0.12, -0.085, 0.004], [0.215, -0.135, 0.012]], 5), 0.012, 0.026, k=10)
            s.rod(m, [-0.19, -0.128, 0.008], [0.19, -0.128, 0.008], 0.0045, k=8)
    # A hanging organiser of black cloth, and boxes over it.
    with s.frame(1.62, 0, c["back"] - 0.30):
        for y in np.linspace(0.62, 1.58, 7):
            s.box("blackcloth", 0, y, 0, 0.30, 0.008, 0.30, 0.002)
        for e in (-1, 1):
            s.box("blackcloth", e * 0.15, 1.10, 0, 0.006, 0.968, 0.30, 0.002)
        s.box("blackcloth", 0, 1.10, 0.148, 0.30, 0.968, 0.005)
        for e in (-1, 1):
            s.tube("nickel", bend([[e * 0.08, 1.585, 0], [e * 0.08, 1.63, 0.012], [e * 0.08, 1.642, 0.0]], 5), 0.002, 6)
        s.box("blackcloth", -0.03, 1.80, 0.02, 0.26, 0.18, 0.24, 0.012, 2)
    # The shoe rack.
    for y, n in ((0.12, 7), (0.29, 7)):
        for i in range(n):
            s.rod("nickel", [1.72, y + 0.011 * i, c["back"] - 0.33 + 0.036 * i], [2.42, y + 0.011 * i, c["back"] - 0.33 + 0.036 * i], 0.004, k=8)
    for x in (1.715, 2.425):
        for z in (0.34, 0.08):
            s.rod("white", [x, 0, c["back"] - z], [x, 0.37, c["back"] - z], 0.009, k=10)
        s.rod("white", [x, 0.37, c["back"] - 0.34], [x, 0.37, c["back"] - 0.08], 0.009, k=10)


def furniture(s):
    s.group = "Furniture"
    put(s, "board_bed", WIDE - 0.035, 1.545, -90, id="bed", shift=0.10, hang=0.25,
        finish=dict(boards="boards", slats="pine", frame="iron", mattress="sheet", duvet="duvet", lining="band", piping="piping"))  # fmt: skip
    put(s, "drawer_chest", 0.018, 2.18, 90, finish=dict(body="chest", pulls="nickel"), id="chest")
    put(s, "leg_table", 0.5, 0.032, 0, finish=dict(top="white", legs="white", feet="plastic"), id="desk")
    put(s, "task_chair", 0.44, 0.84, 168, finish=dict(cover="leather", shell="plastic", frame="iron", post="nickel"), id="chair")
    put(s, "gooseneck_lamp", 0.17, 0.17, 62, 0.73, finish=dict(metal="nickel", bulb="deskbulb"), id="desk lamp")
    # A black tower heater under the desk's far end.
    with s.frame(0.86, 0, 0.17, 0.25):
        s.box("plastic", 0, 0.012, 0, 0.26, 0.024, 0.24, 0.006, 2)
        s.prism("plastic", 0, 0.27, 0, 0.17, 0.46, 0.16, (0.04, 0.04, 0.05, 0.05))
        for i in range(17):
            s.box("iron", 0, 0.10 + 0.019 * i, 0.081, 0.125, 0.006, 0.006, 0.001)
        s.box("plastic", 0, 0.503, 0, 0.14, 0.008, 0.13, 0.003)
    # The television and the round speaker on the chest.
    with s.frame(0.02, 1.49, 2.21, pi / 2):
        s.box("plastic", 0, 0, 0.045, 0.42, 0.30, 0.09, 0.004)
        s.box("plastic", 0, 0, 0.112, 1.232, 0.712, 0.032, 0.004, 2)
        u, v = np.meshgrid([-0.609, 0.609], [-0.343, 0.344])
        s.patch("screen", np.stack([u, v, 0 * u + 0.1286], -1), None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))
    s.ball("white", 0.15, 1.04 + 0.046, 2.50, 0.049, 0.046, 0.049, 24)
    # The painting over the bed.
    with s.frame(WIDE, 1.72, 1.59, -pi / 2):
        s.box("white", 0, 0, 0.018, 1.02, 0.78, 0.034, 0.002)
        for e in (-1, 1):
            s.box("pine", e * 0.512, 0, 0.018, 0.004, 0.784, 0.036)
        u, v = np.meshgrid([-0.51, 0.51], [-0.39, 0.39])
        s.patch("painting", np.stack([u, v, 0 * u + 0.0365], -1), None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))
    # A tray table with what the pictures show on it, and an alarm clock.
    x, z, r = 3.17, 0.39, 0.205
    s.disc("iron", x, 0.545, z, r, 0.006, 44)
    s.ring("iron", x, 0.562, z, r, 0.0045, k=48)
    for i in range(3):
        a = 0.5 + i * 2 * pi / 3
        s.rod("iron", [x + 0.17 * cos(a), 0, z + 0.17 * sin(a)], [x + 0.13 * cos(a), 0.545, z + 0.13 * sin(a)], 0.0065, k=10)
    s.ring("iron", x, 0.17, z, 0.156, 0.004, k=40)
    s.box("red", x - 0.02, 0.5505, z + 0.07, 0.17, 0.004, 0.13, 0.001)
    with s.owned("vase"):
        s.vessel("vase", "ceramic", x + 0.09, 0.549, z - 0.07, [(0.034, 0), (0.05, 0.04), (0.052, 0.10), (0.03, 0.16), (0.026, 0.19)], wall=0.004, clear=False)
    rng = np.random.default_rng(14)
    for i in range(17):
        a, lean = rng.uniform(0, 2 * pi), rng.uniform(0.10, 0.62)
        long, p, way = rng.uniform(0.32, 0.56), np.array([x + 0.09, 0.62, z - 0.07]), np.array([cos(a) * lean, 1, sin(a) * lean])
        path = [p]
        for _ in range(9):
            way = way + rng.normal(0, 0.16, 3) + [0, 0.02, 0]
            q = path[-1] + way / np.linalg.norm(way) * long / 9
            path.append(np.minimum(q, [WIDE - 0.03, 3, 9]).clip([-9, 0, 0.05], None))
        s.tube("twig", bend(path, 3), 0.0022, 5)
        for k in (4, 6):
            q = path[k] + np.array([rng.normal(0, 0.06), rng.uniform(0.04, 0.1), rng.normal(0, 0.06)])
            s.rod("twig", path[k], np.minimum(q, [WIDE - 0.02, 3, 9]).clip([-9, 0, 0.05], None), 0.0016, 0.0009, 5)
    with s.owned("carafe"):
        s.vessel("carafe", "glass", x - 0.03, 0.553, z - 0.075, [(0.036, 0), (0.042, 0.05), (0.04, 0.10), (0.02, 0.15), (0.024, 0.175)], wall=0.0028, clear=False)
    for dx, dz in ((-0.09, 0.05), (-0.02, 0.09)):
        s.vessel("glass", "glass", x + dx, 0.553, z + dz, [(0.025, 0), (0.029, 0.045), (0.031, 0.09)], wall=0.0028, clear=False)
    with s.frame(x - 0.135, 0.549, z - 0.04, yaw=-2.05):
        s.box("plastic", 0, 0.032, -0.012, 0.13, 0.062, 0.042, 0.009, 3)
        u, v = np.meshgrid([-0.052, 0.052], [0.011, 0.055])
        s.patch("digits", np.stack([u, v, 0 * u + 0.0095], -1), None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))
    # Cables that no real wall is without.
    s.tube("white", bend([[0.012, 1.14, 1.98], [0.010, 1.02, 1.985], [0.010, 0.75, 1.75], [0.010, 0.45, 1.735]], 8), 0.003, 6)
    outlet(s, 0, 0.42, 1.735, 90)
    outlet(s, 0.62, 0.36, 0, 0)
    s.tube("plastic", bend([[0.86, 0.06, 0.06], [0.76, 0.012, 0.05], [0.66, 0.02, 0.04], [0.63, 0.34, 0.012]], 8), 0.0032, 6)


def blinds(s):
    """Two blinds under one valance. The slats are a node of their own, which the game turns."""
    w = WINDOW
    for x0, x1, side in ((w["x0"] + 0.004, w["post"] - 0.004, "left"), (w["post"] + 0.004, w["x1"] - 0.004, "left")):
        p = dict(width=x1 - x0, height=w["y1"] + 0.07 - w["y0"] - 0.004, bottom=w["y0"] + 0.002, wand=side)
        with s.frame((x0 + x1) / 2, 0, 0.012):
            s.group = "Blinds"
            put(s, "slat_blind", 0, 0, finish=dict(slats="blind", valance="blind", cord="cord"), slats=False, **p)
            s.group = "Slats"
            full = get("slat_blind").fill(None, p)
            for y in slats_at(full):
                with s.frame(0, full["bottom"] + y, 0.033, pitch=BLIND * pi / 180):
                    s.box("blind", 0, 0, 0, x1 - x0 - 0.024, 0.003, 0.05, 0.001)
    s.group = "Bedroom"


BLIND = 14.0  # degrees the slats stand at in the bake


def bath(s):
    s.group = "Bath"
    b = BATH
    x0, x1, z1 = b["x0"], b["x1"], b["z1"]
    glass = 1.86
    slab(s, "bathfloor", x0, x1, 0, glass - 0.05, 0.012)
    slab(s, "bathfloor", x1, 0.0, *b["door"], 0.0125)
    s.box("bathfloor", 0.004, 0.0065, sum(b["door"]) / 2, 0.02, 0.013, b["door"][1] - b["door"][0], 0.004, 2)
    slab(s, "tile", x0, x1, glass + 0.05, z1, 0.02)
    slab(s, "ceiling", x0, x1, 0, z1, TALL - 0.1, False)
    s.box("ceiling", (x0 + x1) / 2, TALL - 0.05, z1 / 2, x1 - x0, 0.1, z1)
    wall(s, "bathwall", (x1 + 0.001, 0), (x0 - 0.2, 0), 0.15)
    wall(s, "bathwall", (x0, 0), (x0, z1), 0.2)
    wall(s, "bathwall", (x0, z1), (x1, z1), 0.23)
    wall(s, "bathwall", (x1, z1), (x1, 0), 0.004, [(z1 - b["door"][1], z1 - b["door"][0], 0, b["top"])])
    # Tiles in the shower, with the dark course.
    for a, c in (((x0, glass), (x0, z1)), ((x0, z1), (x1, z1)), ((x1, z1), (x1, glass))):
        for m, low, high in (("tile", 0.02, 1.62), ("band_tile", 1.62, 1.728), ("tile", 1.728, TALL - 0.1)):
            wall(s, m, a, c, -0.012, low=low, top=high)
    s.box("tile", (x0 + x1) / 2, 0.055, glass, x1 - x0, 0.11, 0.10, 0.004)
    # Clear glass on clips: a fixed pane at the vanity and a door with a D-shaped grip.
    middle = x0 + 0.62
    for a, c in ((x0 + 0.014, middle - 0.004), (middle + 0.004, x1 - 0.02)):
        s.box("glass", (a + c) / 2, 0.11 + 0.93, glass, c - a, 1.86, 0.009)
        for x in (a, c):
            s.box("glass", x, 1.04, glass, 0.003, 1.86, 0.0095)
    for y in (0.45, 1.65):
        s.box("chrome", x1 - 0.035, y, glass, 0.06, 0.055, 0.022, 0.003)
    for e in (-1, 1):
        grip = bend([[middle + 0.07, 0.98, glass + e * 0.005], [middle + 0.07, 0.98, glass + e * 0.05], [middle + 0.07, 1.0, glass + e * 0.062], [middle + 0.07, 1.16, glass + e * 0.062], [middle + 0.07, 1.18, glass + e * 0.05], [middle + 0.07, 1.18, glass + e * 0.005]], 5)
        s.tube("chrome", grip, 0.0095, 14)
    with s.frame(x0 + 0.012, 0, 2.34, pi / 2):
        s.tube("chrome", bend([[0, 2.02, 0], [0, 2.05, 0.08], [0, 2.02, 0.16], [0, 1.99, 0.19]], 6), 0.009, 12)
        s.tube("chrome", [[0, 2.0, 0.18], [0, 1.975, 0.20], [0, 1.955, 0.217]], [0.012, 0.045, 0.047], 28)
        with s.frame(0, 1.12, 0, pitch=pi / 2):
            s.disc("chrome", 0, 0.004, 0, 0.082, 0.008, 40)
            s.disc("chrome", 0, 0.03, 0, 0.02, 0.05, 24)
        s.rod("chrome", [0, 1.12, 0.05], [0.0, 1.03, 0.062], 0.007, 0.0055, 12)
    s.disc("chrome", (x0 + x1) / 2, 0.0215, 2.32, 0.045, 0.003, 28)
    # The vanity on the far wall: doors to the left, drawers to the right.
    put(s, "slab_vanity", x0, 1.21, 90, id="vanity", drawer_side="right", width=1.18, mirror_top=2.06,
        finish=dict(counter="quartz", bowl="ceramic", tap="chrome", fronts="cabinet", pulls="nickel", dark="plastic", glass="mirror"))  # fmt: skip
    put(s, "vanity_bar", x0, 1.21, 90, finish=dict(metal="nickel", shade="bathglass"), id="bath lamp", width=0.72, centre=2.18, glow=0.75)
    top = 0.84
    with s.frame(x0 + 0.17, top, 0.80, pi / 2 + 0.1):
        s.box("rush", 0, 0.048, 0, 0.23, 0.095, 0.15, 0.012, 2)
        for i, dx in enumerate((-0.062, 0.012, 0.075)):
            s.rod("towel", [dx, 0.105 + 0.004 * i, -0.062], [dx, 0.105 + 0.004 * i, 0.062], 0.036, k=22)
    for i in range(3):
        with s.frame(x0 + 0.10, top, 1.05 + 0.036 * i):
            s.disc("amber", 0, 0, 0, 0.0145, 0.056, 20)
            s.disc("white", 0, 0.056, 0, 0.011, 0.02, 18)
    s.disc("iron", x0 + 0.13, top, 1.62, 0.033, 0.14, 28)
    s.rod("iron", [x0 + 0.13, top + 0.14, 1.62], [x0 + 0.13, top + 0.185, 1.62], 0.006, k=10)
    s.box("iron", x0 + 0.145, top + 0.188, 1.62, 0.055, 0.009, 0.016, 0.003)
    outlet(s, x0, 1.0, 0.70, 90)
    # The toilet stands against the street wall, open, with a print over it.
    put(s, "toilet", -0.92, 0.012, 0, 0.012, finish=dict(body="ceramic", button="chrome", panel="white", keys="nickel"), controls="none", lid="open")
    with s.frame(-0.92, 1.66, 0.0):
        for e in (-1, 1):
            s.box("plastic", e * 0.112, 0, 0.011, 0.016, 0.29, 0.022, 0.001)
            s.box("plastic", 0, e * 0.137, 0.011, 0.208, 0.016, 0.022, 0.001)
        u, v = np.meshgrid([-0.104, 0.104], [-0.129, 0.129])
        s.patch("print", np.stack([u, v, 0 * u + 0.012], -1), None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))
    with s.owned("plant"):
        s.vessel("plant pot", "ceramic", -0.80, 0.836, 0.115, [(0.03, 0), (0.036, 0.06), (0.038, 0.075)], wall=0.004, clear=False)
        rng = np.random.default_rng(3)
        for i in range(5):
            a = rng.uniform(0, 2 * pi)
            tip = np.array([-0.80 + 0.07 * cos(a), 0.836 + rng.uniform(0.18, 0.30), 0.13 + 0.05 * abs(sin(a))])
            s.tube("leaf", bend([[-0.80, 0.87, 0.115], (np.array([-0.80, 0.87, 0.115]) + tip) / 2 + [0, 0.03, 0], tip], 5), 0.0024, 6)
            for k in range(4):
                with s.frame(*tip + rng.normal(0, 0.018, 3) * [1, 1, 0.5], yaw=rng.uniform(0, 6), pitch=rng.uniform(-0.9, 0.4)):
                    s.ball("leaf", 0, 0, 0.03, 0.009, 0.0022, 0.034, 10)
    s.box("mat", -0.80, 0.018, 1.10, 0.50, 0.012, 0.80, 0.005, 2)
    # The door stands open into the bathroom, on its hinges at the window side.
    h0 = b["door"][0] + 0.012
    put(s, "flush_door", x1 - 0.005, h0 + (b["door"][1] - b["door"][0] - 0.024) / 2, -90, 0.012, id="bath door", hinge="left", lock=False,
        width=b["door"][1] - b["door"][0] - 0.024, height=b["top"] - 0.03, angle=96, finish=dict(leaf="door", metal="nickel", dark="plastic"))  # fmt: skip


def porch(s):
    """The covered step outside the room's door, with the wall round it. The room's light was baked with it, so it stays in the model; the shared
    area stands there now and the game leaves this node out."""
    s.group = "Porch"
    e = ENTRY
    x0, x1, z0, z1 = OUTSIDE, e["x"] - 0.12, 3.08, 4.05
    slab(s, "concrete", x0 - 0.12, x1 + 0.06, z0, z1, -0.02)
    s.box("concrete", x0 - 0.12, -0.085, (z0 + z1) / 2, 0.02, 0.13, z1 - z0)
    s.box("nickel", x1 + 0.055, -0.004, (e["z0"] + e["z1"]) / 2, 0.09, 0.018, e["z1"] - e["z0"], 0.004)
    slab(s, "ceiling", x0, x1, z0, z1, 2.36, False)
    s.box("ceiling", (x0 + x1) / 2, 2.43, (z0 + z1) / 2, x1 - x0, 0.14, z1 - z0)
    wall(s, "stucco", (x1, z0), (x0, z0), 0.004, low=-0.02, top=2.36)
    wall(s, "stucco", (x0, z1), (x1, z1), 0.004, low=-0.02, top=2.36)
    wall(s, "stucco", (x1, z1), (x1, z0), 0.004, [(z1 - e["z1"], z1 - e["z0"], -0.02, e["top"])], low=-0.02, top=2.36)
    casing(s, x1, (e["z0"] + e["z1"]) / 2, -90, e["z1"] - e["z0"], e["top"], 0.055, 0.02)


def entrance(s):
    """The door that the story opens. A node of its own, drawn shut, turned by the game about its hinge at high z."""
    s.group = "Entrance"
    leaf(s)


def leaf(s):
    e = ENTRY
    put(s, "flush_door", e["x"] - 0.012, (e["z0"] + e["z1"]) / 2, 90, 0.004, id="entrance", hinge="left", hook=True, lock=True,
        width=e["z1"] - e["z0"] - 0.04, height=e["top"] - 0.022, finish=dict(leaf="door", metal="nickel", dark="plastic"))  # fmt: skip


def plan(s):
    """What the story needs of the house: where one stands, what stops one, and named places. hall.py and plan.py tell their own."""
    import hall
    import plan as street

    c, e, b = CLOSET, ENTRY, BATH
    shared = hall.plan(s)
    floors = {
        "Main": (0, WIDE, -0.1, 0, 0, DEEP + 0.05), "Entry": (e["x"] - 0.1, 1.05, -0.1, 0, 3.08, c["back"]), "Closet": (1.15, WIDE, -0.1, 0, DEEP, c["back"]),
        "Bath": (b["x0"], 0.02, -0.1, 0.012, 0, b["z1"]),
    }  # fmt: skip
    t = TALL
    solids = {
        "WindowWall": (-1.8, WIDE + 0.12, 0, t, -0.15, 0), "HeadWall": (WIDE, WIDE + 0.12, 0, t, 0, 4.05), "BackWall": (-0.38, WIDE, 0, t, c["back"], 4.05),
        "ClosetEnd": (1.05, c["x0"], 0, t, DEEP, DEEP + 0.1), "ClosetSide": (1.05, 1.15, 0, t, DEEP, c["back"]),
        "ClosetDoors": (2.27, WIDE, 0, t, DEEP, DEEP + 0.1), "Organiser": (1.45, 1.78, 0, 1.6, 3.5, c["back"]), "ShoeRack": (1.78, 2.44, 0, 0.37, 3.58, c["back"]),
        "BathWallNear": (-0.12, 0, 0, t, 0, b["door"][0]), "BathWallFar": (-0.12, 0, 0, t, b["door"][1], 3.08), "BathEnd": (-1.8, 0, 0, t, b["z1"], 3.08),
        "BathOuter": (-1.8, b["x0"], 0, t, 0, b["z1"]), "EntryNear": (e["x"] - 0.12, e["x"], 0, t, 3.0, e["z0"]), "EntryFar": (e["x"] - 0.12, e["x"], 0, t, e["z1"], 4.05),
        "Door": (e["x"] - 0.06, e["x"] - 0.01, 0, e["top"], e["z0"], e["z1"]),
        "Bed": (1.33, WIDE, 0, 0.56, 0.72, 2.40), "Chest": (0, 0.52, 0, 1.04, 1.77, 2.59), "Desk": (0, 1.0, 0, 0.73, 0, 0.62), "Chair": (0.22, 0.70, 0, 0.9, 0.62, 1.08),
        "Tray": (2.97, WIDE, 0, 0.6, 0, 0.6), "Vanity": (b["x0"], -1.07, 0, 0.84, 0.62, 1.80), "Toilet": (-1.13, -0.71, 0, 0.8, 0, 0.74), "Shower": (b["x0"], b["x1"], 0, t, 1.81, b["z1"]),
    }  # fmt: skip
    # The walls over the doors, for the camera.
    overheads = {"DoorOver": (e["x"] - 0.12, e["x"], e["top"], t, e["z0"], e["z1"]), "BathDoorOver": (-0.12, 0, b["top"], t, *b["door"])}
    x, z, turn = street.bay()
    ground = street.feet
    door = (e["z0"] + e["z1"]) / 2
    anchors = dict(
        spawn=(2.05, 0, 2.80), bed=(3.12, 0.56, 1.55), desk=(0.5, 0.73, 0.32), door=(e["x"], 1.0, door), bay=(x, ground(x, z), z, turn), alarm=(3.03, 0.60, 0.35), shower=(-0.86, 1.1, 1.86),
        window=(WINDOW["post"], 1.45, 0), blinds=(1.95, 1.3, 0.08), lamp=(0, 1.23, 2.90), closet=(1.84, 1.0, DEEP), mirror=(-1.6, 1.5, 1.21), television=(0.15, 1.49, 2.21), corridor=(street.CORRIDOR[0], ground(*street.CORRIDOR), street.CORRIDOR[1]),
        street=(street.STREET[0], ground(*street.STREET), street.STREET[1]),
    )  # fmt: skip
    s.spec["shell"] = dict(Floors=floors | shared["Floors"], Solids=solids | shared["Solids"], Overheads=overheads | shared["Overheads"], Anchors=anchors | shared["Anchors"])
    s.spec["hinge"] = (e["x"] - 0.006, 0, e["z1"] - 0.02)
    full = get("slat_blind").fill(None, dict(height=WINDOW["y1"] + 0.07 - WINDOW["y0"] - 0.004, bottom=WINDOW["y0"] + 0.002))
    at = slats_at(full)
    s.spec["slats"] = dict(first=round(float(full["bottom"] + at[0]), 5), pitch=round(float(at[1] - at[0]), 6), middle=0.045, rest=round(BLIND * pi / 180, 5))


def draw():
    s = scene()
    for part in (shell, closet, furniture, blinds, bath, porch, entrance):
        part(s)
    plan(s)
    return s


if __name__ == "__main__":
    from build import finish, shell_scene

    if "plan" in sys.argv:  # only the boxes and the named places
        s = scene()
        plan(s)
        shell_scene(s.spec["shell"], OUT.parent / f"{OUT.name}.tscn")
    else:
        finish(draw(), F, MAPS, OUT, "draft" in sys.argv)

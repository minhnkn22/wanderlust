"""The shared area behind the guest room's door: kitchen on the left, living room on the right, the front door ahead.

    hall.py ATUM MAPS OUT [draft]      OUT is the folder hall/ beside the bedroom's files; MAPS has the bedroom's pictures and the hall's

The room's own frame (room.py). One steps out of the bedroom towards -x: the living room is on the right, at the street's side, and the
kitchen on the left. Nobody has measured these rooms. The kitchen's end stands in the main house as the survey has it; the living
room's end is an addition to that outline, beside the wing (plan.py). README.md says more. Everything that stands still is one
node, so each finish is one draw.
"""
import json
import sys
from math import cos, pi, sin

import numpy as np

import room
from room import MAPS, OUT, TALL, base, casing, jamb, outlet, put, slab, wall
from tools.interior.guest import bend

# Faces of the walls. EAST is the one with the bedroom's door. North of BATH[1] the bedroom's bath takes the room as far as BATH[0].
WEST, EAST, NORTH, SOUTH = -7.54, -0.38, -0.03, 9.60
BATH = (-2.00, 3.08)
FORMER = 5.65  # where the front of the main house runs in the survey: a beam carries the roof there now
OUTER = 0.145  # the outer walls are 15 cm: the last 5 mm are the plaster that the street sees, and belong to block.py
DOOR = dict(a=4.35, b=5.25, top=2.08)  # west, z
# Openings in the outer walls, along the wall and up. block.py cuts the same into the house outside.
LIVING = dict(a=-4.95, b=-2.55, y0=0.95, y1=2.05)  # street side, x
SIDE = dict(a=-6.95, b=-5.85, y0=0.95, y1=2.05)  # the same
SINK = dict(a=6.75, b=8.15, y0=1.08, y1=2.05)  # west, z
ROOF_LIGHT = (-3.10, -2.30, 3.45, 4.85)  # x and z of the opening; passage.py opens the roof over it
HOST, HOST_TURN = (-6.15, 2.86), -pi / 2  # he looks along +x, at the bedroom's door
SOFA = (-3.75, 0.51)
ISLAND = (-5.14, 7.55)
TABLE = (-1.95, 6.95)
LAMP = (-2.27, 0.31)
LAMPS = [(-4.30, 1.85), (-1.95, 6.95), (-1.15, 3.95)]
HOSTS = -2.55  # x of the door to the rooms that are not the guests'


B = room.F
F = {k: B[k] for k in ("wall", "ceiling", "trim", "door", "floor", "iron", "plastic", "nickel", "chrome", "white", "ceramic", "tile", "rush", "glass", "lampglass", "leaf", "stucco", "concrete", "twig", "hidden")}
F |= {
    "wall": dict(B["wall"], rgb=(232, 226, 214)),
    "shaft": dict(rgb=(118, 117, 114), rough=0.9),  # white paint in the full light of the sky, as an eye used to the room would see it
    "sage": dict(rgb=(146, 158, 138), rough=0.42),
    "stone": dict(rgb=(238, 235, 228), rough=0.15),
    "oak": dict(rgb=(255, 255, 255), rough=0.42, map="oak", scale=1.0, uv="upright"),
    "steel": dict(rgb=(176, 176, 174), rough=0.34, metal=1.0),
    "blackglass": dict(rgb=(15, 15, 17), rough=0.06),
    "linen": dict(rgb=(222, 212, 192), rough=0.94, map="cotton", relief="creases", scale=0.264, relief_scale=1.6),
    "oatmeal": dict(rgb=(190, 176, 152), rough=0.95, map="cotton", relief="plaster", scale=0.18, relief_scale=0.16),
    "clay": dict(rgb=(184, 98, 66), rough=0.93, map="cotton", relief="creases", scale=0.264, relief_scale=1.6),
    "indigo": dict(rgb=(62, 80, 106), rough=0.93, map="cotton", relief="creases", scale=0.264, relief_scale=1.6),
    "wicker": dict(rgb=(214, 172, 120), rough=0.8, map="woven", scale=0.07),
    "mustard": dict(rgb=(214, 168, 66), rough=0.8),
    "terracotta": dict(rgb=(184, 106, 74), rough=0.8, relief="plaster", scale=0.5),
    "soil": dict(rgb=(58, 44, 34), rough=1.0),
    "olive": dict(rgb=(104, 124, 84), rough=0.55),
    "rug": dict(rgb=(255, 255, 255), rough=0.96, map="rug", scale=1.0, whole=True),
    "print": dict(rgb=(255, 255, 255), rough=0.6, map="dunes", scale=1.0, whole=True),
    "sprig": dict(rgb=(255, 255, 255), rough=0.7, map="sprig", scale=1.0, whole=True),
    "board": dict(rgb=(243, 233, 206), rough=0.16),
    "paper": dict(rgb=(236, 232, 222), rough=0.85),
    "aluminium": dict(rgb=(190, 192, 196), rough=0.38, metal=0.7),
    "teal": dict(rgb=(58, 104, 104), rough=0.36),
    "laptop": dict(rgb=(255, 255, 255), rough=0.3, map="laptop", scale=1.0, whole=True, glow=1.0),
}


def sky(d):
    """A clear morning with the sun behind the house: the sunlit slope over the street to the north, houses and trees along the rest of the horizon."""
    up, out = d[:, 1:2], -d[:, 2:3]
    high, haze = np.array([0.62, 0.86, 1.30]) * 0.95, np.array([0.98, 1.10, 1.22]) * 1.15
    t = np.clip(up, 0, 1) ** 0.45
    c = haze * (1 - t) + high * t
    c = np.where(up < 0.16, np.array([0.66, 0.64, 0.50]) * 0.72, c)
    c = np.where((up < 0.36 * np.clip(out * 2, 0, 1)) & (out > 0), np.array([1.02, 0.92, 0.66]) * 0.82, c)
    return np.where(up < 0.0, np.array([0.62, 0.58, 0.52]) * 0.60, c).astype("f4")


# ---------- the rooms ----------


def window(s, x, z, yaw, w, y0, y1, posts=(), deep=0.15, inside=True):
    """A white window in an opening, seen from the room: its middle at x, z on the wall's inner face. ``posts`` are shares of the width."""
    with s.frame(x, 0, z, yaw * pi / 180):
        m, h = (y0 + y1) / 2, y1 - y0
        for e in (-1, 1):
            s.box("trim", e * (w / 2 + 0.030), m, 0.008, 0.06, h + 0.02, 0.016, 0.003)
            s.box("trim", e * (w / 2 - 0.009), m, -deep / 2, 0.018, h, deep)
        s.box("trim", 0, y1 + 0.036, 0.009, w + 0.12, 0.07, 0.018, 0.003)
        s.box("trim", 0, y0 - 0.012, 0.016, w + 0.15, 0.024, 0.085, 0.004, 2)
        s.box("trim", 0, y0 - 0.053, 0.007, w + 0.12, 0.058, 0.014, 0.003)
        for y in (y0 + 0.009, y1 - 0.009):
            s.box("trim", 0, y, -deep / 2, w, 0.018, deep)
        ends = [-w / 2 + 0.018, *((v - 0.5) * w for v in posts), w / 2 - 0.018]
        for v in ends[1:-1]:
            s.box("trim", v, m, -0.09, 0.05, h - 0.03, 0.06, 0.002)
        for a, b in zip(ends, ends[1:]):
            a, b = a + (0.025 if a != ends[0] else 0), b - (0.025 if b != ends[-1] else 0)
            for v in (a + 0.019, b - 0.019):
                s.box("trim", v, m, -0.095, 0.038, h - 0.036, 0.028, 0.002)
            for y in (y0 + 0.037, y1 - 0.037):
                s.box("trim", (a + b) / 2, y, -0.095, b - a - 0.076, 0.038, 0.028, 0.002)
            s.box("glass", (a + b) / 2, m, -0.095, b - a - 0.076, h - 0.112, 0.004)


def shell(s):
    e, d, t, (bx, bz) = room.ENTRY, DOOR, TALL, BATH
    over = 0.03  # into the walls, or the edge where both meet shows specks
    slab(s, "floor", WEST - over, EAST + 0.003, bz, SOUTH + over, 0)
    slab(s, "floor", WEST - over, bx + over, NORTH - over, bz, 0)
    slab(s, "floor", EAST, e["x"] - 0.06, e["z0"], e["z1"], 0)
    a, b, c, f = ROOF_LIGHT
    under = t - 0.004  # the walls end above it, for the same reason
    for x0, x1, z0, z1 in ((WEST - over, a, bz - 0.02, SOUTH + over), (b, EAST + 0.003, bz - 0.02, SOUTH + over), (a, b, bz - 0.02, c), (a, b, f, SOUTH + over)):
        slab(s, "ceiling", x0, x1, z0, z1, under, False)
    for x, z, w, d_ in ((a - 0.015, (c + f) / 2, 0.03, f - c), (b + 0.015, (c + f) / 2, 0.03, f - c), ((a + b) / 2, c - 0.015, b - a + 0.06, 0.03), ((a + b) / 2, f + 0.015, b - a + 0.06, 0.03)):
        s.box("shaft", x, t + 0.209, z, w, 0.422, d_)
    s.box("shaft", (a + b) / 2, t + 0.39, (c + f) / 2, 0.04, 0.03, f - c)
    for k in (-1, 1):
        s.box("glass", (a + b) / 2 + k * ((b - a) / 4 + 0.01), t + 0.395, (c + f) / 2, (b - a) / 2 - 0.02, 0.004, f - c)
    slab(s, "ceiling", WEST - over, bx + over, NORTH - over, bz - 0.02, under, False)
    wall(s, "wall", (WEST, SOUTH), (EAST, SOUTH), 0.10)
    wall(s, "wall", (WEST, NORTH), (WEST, SOUTH), OUTER, [(d["a"] - NORTH, d["b"] - NORTH, 0, d["top"]), (SINK["a"] - NORTH, SINK["b"] - NORTH, SINK["y0"], SINK["y1"])])
    wall(s, "wall", (bx, NORTH), (WEST, NORTH), OUTER, [(bx - o["b"], bx - o["a"], o["y0"], o["y1"]) for o in (LIVING, SIDE)])
    wall(s, "wall", (bx, bz), (bx, NORTH), 0.05)
    wall(s, "wall", (EAST, bz), (bx + 0.05, bz), 0.03)
    wall(s, "wall", (EAST, SOUTH), (EAST, bz), 0.004, [(SOUTH - e["z1"], SOUTH - e["z0"], 0, e["top"])])
    # Where the main house was opened to the front a beam carries the roof.
    s.box("wall", (WEST + EAST) / 2, t - 0.10, FORMER, EAST - WEST, 0.20, 0.20, 0.004)
    # Trim: the bedroom's door, whose lining the bedroom has, a shut one to the host's own rooms, skirtings.
    z, w = (e["z0"] + e["z1"]) / 2, e["z1"] - e["z0"]
    casing(s, EAST, z, -90, w, e["top"], 0.055)
    with s.frame(EAST, 0, z, -pi / 2):  # a hair before the bedroom's own, which is not drawn while the door is shut
        for k in (-1, 1):
            s.box("trim", k * (w / 2 - 0.0168), e["top"] / 2, -0.0335, 0.0336, e["top"], 0.067, 0.001)
        s.box("trim", 0, e["top"] - 0.0168, -0.0335, w - 0.066, 0.0336, 0.067, 0.001)
        s.box("nickel", 0, -0.004, -0.050, w, 0.018, 0.09, 0.004)
    casing(s, HOSTS, SOUTH, 180, 0.76, 2.03, 0.06)
    put(s, "flush_door", HOSTS, SOUTH - 0.006, 180, 0.004, id="host's door", hinge="left", width=0.75, height=2.02, finish=dict(leaf="door", metal="nickel", dark="plastic"))
    for x0, z0, x1, z1 in (
        (bx, NORTH, bx, bz), (bx, bz, EAST, bz), (EAST, e["z1"] + 0.055, EAST, SOUTH), (EAST, SOUTH, HOSTS + 0.44, SOUTH), (HOSTS - 0.44, SOUTH, ISLAND[0] - 0.72, SOUTH),
        (WEST, 5.95, WEST, d["b"] + 0.07), (WEST, d["a"] - 0.07, WEST, NORTH), (WEST, NORTH, bx, NORTH),
    ):  # fmt: skip
        base(s, x0, z0, x1, z1)
    mid = lambda o: ((o["a"] + o["b"]) / 2, o["b"] - o["a"])  # noqa: E731
    window(s, mid(LIVING)[0], NORTH, 0, mid(LIVING)[1], LIVING["y0"], LIVING["y1"], (0.5,))
    window(s, mid(SIDE)[0], NORTH, 0, mid(SIDE)[1], SIDE["y0"], SIDE["y1"])
    window(s, WEST, mid(SINK)[0], 90, mid(SINK)[1], SINK["y0"], SINK["y1"], (0.5,))
    # Folded shades of linen at the top of the windows to the street.
    for o in (LIVING, SIDE):
        with s.frame(mid(o)[0], o["y1"] + 0.03, NORTH):
            for i in range(4):
                s.box("linen", 0, -0.035 - 0.052 * i, 0.034 + 0.005 * (i % 2), mid(o)[1] + 0.05, 0.062, 0.022, 0.010, 2)
    outlet(s, WEST, 1.2, 5.50, 90, True, 2)
    outlet(s, EAST, 0.35, 6.3, -90)
    outlet(s, bx, 0.33, 2.75, -90)
    for x, z in LAMPS:
        with s.frame(x, t, z):
            put(s, "dome_light", 0, 0, finish=dict(ring="nickel", bowl="lampglass"), id=f"ceiling lamp {x}", glow=0.55)
    with s.frame(-3.7, t, 5.1):
        put(s, "ceiling_fitting", 0, 0, finish=dict(body="white", dark="plastic", metal="chrome"), width=0.12)


def kitchen(s):
    """Along the west wall under the window, with an island before it and a round table by the bedroom's wall."""
    fin = dict(carcass="sage", recess="plastic", uppers="white", splash="tile", counter="stone", edge="oak", sink="steel", tap="chrome", oven="steel", glass="blackglass", seam="plastic", grate="iron", display="blackglass")
    put(s, "kitchen_run", WEST + 0.002, 9.55, 90, finish=fin, id="kitchen", modules=["door", "oven", "door", "door", "drawers", "door"], widths=[0.75, 0.90, 0.45, 0.45, 0.55, 0.5],
        sink_at=3.0, hob_at=1.5, sink="single", cooktop="gas_2", hood="none", splash=0.17, uppers=False)  # fmt: skip
    # Pulls on the fronts, which the kit leaves off.
    with s.frame(WEST, 0, 9.55, pi / 2):
        for x, y, tall in ((3.17, 0.70, 1), (2.825, 0.76, 0), (2.825, 0.52, 0), (2.825, 0.27, 0), (2.17, 0.70, 1), (2.03, 0.70, 1), (0.68, 0.70, 1)):
            a, b = ([x, y - 0.07, 0.655], [x, y + 0.07, 0.655]) if tall else ([x - 0.08, y, 0.655], [x + 0.08, y, 0.655])
            s.rod("nickel", a, b, 0.0055, k=8)
            for p in (a, b):
                s.rod("nickel", p, [p[0], p[1], 0.63], 0.004, k=6)
        s.box("sage", 3.606, 0.42, 0.318, 0.012, 0.84, 0.632, 0.001)  # the run's open end
        # Tiles up to the shelves and the hood, on both sides of the window.
        for a, b, top in ((2.87, 3.60, 1.50), (0.0, 1.33, 1.62)):
            s.box("tile", (a + b) / 2, (1.07 + top) / 2, 0.006, b - a, top - 1.07, 0.012)
        # A hood in plaster over the hob, two boards of oak on the window's other side.
        s.box("wall", 0.95, 2.02, 0.20, 0.74, 0.96, 0.40, 0.012, 2)
        s.box("steel", 0.95, 1.53, 0.20, 0.68, 0.02, 0.36, 0.003)
        for y in (1.50, 1.86):
            s.box("oak", 3.25, y, 0.135, 0.66, 0.030, 0.25, 0.003)
            for x in (3.02, 3.48):
                s.box("iron", x, y - 0.019, 0.12, 0.022, 0.006, 0.2)
                s.box("iron", x, y - 0.06, 0.004, 0.022, 0.09, 0.006)
        # On the shelves: bowls, plates, glasses, a small plant.
        for k in range(5):
            s.disc("ceramic", 3.41, 1.516 + 0.011 * k, 0.14, 0.105 - 0.002 * (k % 2), 0.009, 28)
        for x, y, m, r in ((3.16, 1.516, "ceramic", 0.065), (3.16, 1.556, "ceramic", 0.065), (3.00, 1.516, "terracotta", 0.052)):
            with s.owned(f"bowl {x} {y}"):
                s.vessel("bowl", m, x, y, 0.13, [(0.45 * r, 0), (0.9 * r, 0.035), (r, 0.06)], wall=0.004, clear=False)
        for i in range(4):
            a, m = 3.48 - 0.105 * i, ("ceramic", "sage", "ceramic", "clay")[i]
            with s.owned(f"mug {i}"):
                s.vessel("mug", m, a, 1.876, 0.13, [(0.033, 0), (0.037, 0.045), (0.038, 0.088)], wall=0.004, clear=False)
            s.tube(m, [[a + 0.036, 1.95, 0.13], [a + 0.058, 1.94, 0.13], [a + 0.058, 1.91, 0.13], [a + 0.036, 1.90, 0.13]], 0.0045, 6)
        trailing(s, 3.015, 1.876, 0.13, 0.05, 31, 9)
        top = 0.877
        # On the counter: boards, jars, a kettle, soap, a toaster, spoons.
        for x, h, lean in ((3.40, 0.40, 0.16), (3.30, 0.30, 0.12)):
            with s.frame(x, top, 0.055 + 0.05 * (x < 3.35), pitch=-lean):
                s.box("oak", 0, h / 2, 0, 0.24 if h > 0.35 else 0.2, h, 0.018, 0.006, 2)
        for x, r, h, m in ((3.10, 0.052, 0.19, "paper"), (2.98, 0.046, 0.15, "mustard")):
            s.disc(m, x, top + 0.004, 0.13, r - 0.005, h * 0.62, 20)
            s.disc("glass", x, top, 0.13, r, h, 20)
            s.disc("oak", x, top + h, 0.13, r * 0.96, 0.018, 20)
        kettle(s, 1.26, top, 0.24)
        with s.owned("soap"):
            s.disc("rush", 1.67, top, 0.10, 0.029, 0.13, 20)
            s.rod("iron", [1.67, top + 0.13, 0.10], [1.67, top + 0.17, 0.10], 0.005, k=8)
            s.box("iron", 1.67, top + 0.172, 0.115, 0.014, 0.008, 0.05, 0.003)
        with s.frame(0.27, top, 0.20):
            s.box("steel", 0, 0.105, 0, 0.27, 0.19, 0.17, 0.03, 3)
            for e in (-1, 1):
                s.box("plastic", 0, 0.2005, e * 0.035, 0.21, 0.002, 0.026)
            s.box("plastic", 0, 0.006, 0, 0.24, 0.012, 0.14)
        with s.frame(0.66, top, 0.10):
            with s.owned("spoons"):
                s.vessel("crock", "terracotta", 0, 0, 0, [(0.045, 0), (0.055, 0.07), (0.055, 0.14)], wall=0.005, clear=False)
            for a, long, m in ((0.3, 0.30, "oak"), (1.9, 0.28, "oak"), (3.4, 0.31, "steel"), (4.8, 0.27, "oak")):
                tip = [0.05 * cos(a), long, 0.04 * sin(a)]
                s.rod(m, [0.02 * cos(a), 0.02, 0.02 * sin(a)], tip, 0.005, k=6)
                s.ball(m, *tip, 0.022, 0.03, 0.008, 10)
        # A tea towel over the oven's bar.
        for y, z, h in ((0.55, 0.700, 0.34), (0.60, 0.672, 0.24)):
            s.box("linen", 0.98, y, z, 0.26, h, 0.006, 0.003)
        s.box("linen", 0.98, 0.722, 0.686, 0.26, 0.006, 0.034, 0.003)
    p = dict(case="iron", doors="steel", panel="blackglass", cabinet="sage", label="steel", label_mark="steel", label_text="white")
    fx = WEST + 1.17
    put(s, "fridge", fx, SOUTH, 180, finish=p, id="fridge", style="top_freezer", height=1.74, over_cabinet=False)
    for x in (fx - 0.475, fx + 0.475):  # set between two boards, with a cupboard over it
        s.box("sage", x, 1.10, SOUTH - 0.33, 0.02, 2.20, 0.66, 0.002)
    for e in (-1, 1):
        s.box("sage", fx + e * 0.2325, 1.985, SOUTH - 0.33, 0.461, 0.41, 0.66, 0.003)
        s.rod("nickel", [fx + e * 0.05, 1.82, SOUTH - 0.68], [fx + e * 0.05, 1.94, SOUTH - 0.68], 0.0055, k=8)
    for x, y, m, a in ((-0.18, 1.56, "paper", 0.04), (-0.08, 1.50, "mustard", -0.06), (0.10, 1.53, "paper", 0.02)):  # slips of paper under magnets
        with s.frame(fx + x, y, SOUTH - 0.7445, pi, roll=a):
            s.box(m, 0, 0, 0, 0.08, 0.105, 0.001)
            s.disc("clay", 0, 0.03, 0.002, 0.009, 0.004, 10)
    # The island: oak round a stone top, with stools on the side of the bedroom's door.
    with s.frame(ISLAND[0], 0, ISLAND[1], -pi / 2):  # long way along z, drawers towards the run
        put(s, "kitchen_island", 0, 0, 0, finish=dict(body="sage", counter="stone", recess="plastic", inset="oak"), id="island", length=1.90, depth=0.80, radius=0.03, overhang=0.02,
            bays=["drawers", "drawers", "door"], back="inset")  # fmt: skip
        for x in (-0.60, 0.02):
            for y in (0.74, 0.50, 0.25):
                s.rod("nickel", [x - 0.08, y, 0.415], [x + 0.08, y, 0.415], 0.0055, k=8)
        h = 0.90
        with s.frame(0.35, h, 0.05, 0.2):
            with s.owned("fruit bowl"):
                s.vessel("fruit bowl", "oak", 0, 0, 0, [(0.06, 0), (0.13, 0.035), (0.165, 0.085)], wall=0.008, clear=False)
            for i in range(8):
                a = i * 2.4
                r = 0.078 if i < 6 else 0.03
                s.ball("mustard", r * cos(a), 0.062 + (0.045 if i > 5 else 0.008 * (i % 2)), r * sin(a), 0.034, 0.031, 0.040, 14)
        # What a host sets out for a guest: a card, two cups and a jug on a tray.
        with s.frame(-0.42, h, 0.02, -0.12):
            s.box("wicker", 0, 0.008, 0, 0.42, 0.016, 0.28, 0.008, 2)
            for e in (-1, 1):
                with s.owned(f"cup {e}"):
                    s.vessel("cup", "ceramic", -0.10 + 0.06 * e, 0.016, 0.07 - 0.01 * e, [(0.027, 0), (0.038, 0.035), (0.042, 0.07)], wall=0.004, clear=False)
            with s.owned("jug"):
                s.vessel("jug", "ceramic", 0.09, 0.016, 0.05, [(0.042, 0), (0.055, 0.05), (0.045, 0.12), (0.05, 0.17)], wall=0.005, clear=False)
            with s.frame(0.03, 0.016, -0.08, 0.1, pitch=-0.35):
                s.box("paper", 0, 0.05, 0, 0.13, 0.10, 0.002)
            with s.frame(0.03, 0.016, -0.045, 0.1, pitch=0.35):
                s.box("paper", 0, 0.05, 0, 0.13, 0.10, 0.002)
    for z in (-0.59, 0.0, 0.59):
        bar_stool(s, ISLAND[0] + 0.65, ISLAND[1] + z, -90 + 18 * z)
    for z in (ISLAND[1] - 0.47, ISLAND[1] + 0.47):  # white glass over the island
        with s.frame(ISLAND[0], TALL, z):
            put(s, "pendant", 0, 0, finish=dict(shade="nickel", cord="plastic", light="lampglass"), id=f"pendant {z}", style="globe", diameter=0.24, drop=0.92)
        s.spec.setdefault("strips", []).append({"from": [ISLAND[0] - 0.03, 1.56, z], "to": [ISLAND[0] + 0.03, 1.56, z], "facing": [0, -1, 0], "reach": 3.0, "power": 0.34, "color": "#ffe2b8"})
    # A round oak table, two chairs, a vase.
    x, z = TABLE
    s.disc("oak", x, 0.715, z, 0.44, 0.028, 56)
    s.disc("oak", x, 0.04, z, 0.055, 0.68, 24)
    for a in np.arange(4) * pi / 2 + 0.5:
        s.beam("oak", [[x + 0.03 * cos(a), 0.11, z + 0.03 * sin(a)], [x + 0.17 * cos(a), 0.06, z + 0.17 * sin(a)], [x + 0.30 * cos(a), 0.014, z + 0.30 * sin(a)]], 0.045, 0.034, k=10)
    for at, turn in (((x - 0.08, z - 0.64), 4), ((x + 0.06, z + 0.66), 184)):
        put(s, "chair", *at, turn, finish=dict(frame="oak", cover="linen", tips="iron", outside="linen", metal="iron"), id=f"chair {turn}", style="spindle")
    with s.owned("vase"):
        s.vessel("vase", "terracotta", x + 0.06, 0.743, z - 0.08, [(0.035, 0), (0.06, 0.05), (0.055, 0.11), (0.028, 0.155), (0.033, 0.18)], wall=0.004, clear=False)
    sprigs(s, x + 0.06, 0.90, z - 0.08, 15, 0.36)
    with s.frame(x - 0.17, 0.743, z + 0.12, 0.5):
        put(s, "book_stack", 0, 0, finish=dict(cover_a="indigo", cover_b="paper", cover_c="clay", pages="paper"), id="table top books", books=2, seed=4)


def kettle(s, x, y, z):
    """A stove kettle with a bow of oak."""
    with s.frame(x, y, z, 0.6):
        t = np.linspace(0, pi / 2, 9)
        path = [(0.0, 0.082), (0.012, 0.100)] + [(0.02 + 0.115 * sin(a), 0.104 * cos(a) ** 0.7 if a < pi / 2 - 1e-6 else 0.022) for a in t]
        s.tube("steel", [[0, h, 0] for h, _ in path], [r for _, r in path], 32)
        s.disc("steel", 0, 0.134, 0, 0.03, 0.006, 24)
        s.ball("plastic", 0, 0.152, 0, 0.012, 0.012, 0.012, 12)
        s.tube("steel", bend([[0.085, 0.06, 0], [0.125, 0.085, 0], [0.15, 0.125, 0]], 6), np.linspace(0.02, 0.011, 13).tolist()[: len(bend([[0.085, 0.06, 0], [0.125, 0.085, 0], [0.15, 0.125, 0]], 6))], 12)
        bow = bend([[-0.085, 0.10, 0], [-0.088, 0.20, 0], [0, 0.245, 0], [0.088, 0.20, 0], [0.085, 0.10, 0]], 7)
        s.tube("iron", bow, 0.0045, 8)
        s.tube("oak", [p for p in bow if p[1] > 0.222], 0.0105, 10)


def bar_stool(s, x, z, yaw):
    with s.frame(x, 0, z, yaw * pi / 180):
        s.box("oak", 0, 0.655, 0, 0.38, 0.034, 0.30, 0.014, 2)
        for a in (-1, 1):
            for b in (-1, 1):
                s.rod("iron", [a * 0.19, 0, b * 0.17], [a * 0.13, 0.64, b * 0.10], 0.0095, k=10)
        y = 0.22
        k = 1 - y / 0.64
        q = [[a * (0.13 + 0.06 * k), y, b * (0.10 + 0.07 * k)] for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
        for a, b in zip(q, q[1:]):
            s.rod("iron", a, b, 0.007, k=8)


def leafy(s, m, at, out, long, wide, droop=0.5, fold=0.12, front=None):
    """One broad leaf as a bent sheet with two sides, from ``at`` along ``out``."""
    out = np.array(out, float)
    out /= np.linalg.norm(out)
    side = np.cross(out, [0, 1, 0])
    side /= max(np.linalg.norm(side), 1e-6)
    up = np.cross(side, out)
    t = np.linspace(0, 1, 7)
    spine = np.array(at) + out * (long * t)[:, None] - np.array([0, 1, 0]) * (droop * long * t**2)[:, None]
    half = wide / 2 * np.sin(np.clip(t * 0.97 + 0.03, 0, 1) ** 0.72 * pi) ** 0.8
    sheet = np.stack([spine + side * (half * e)[:, None] + up * (abs(e) * fold * half * 2)[:, None] for e in (-1, 0, 1)], 1)
    if front is not None:  # what would go through the wall there lies against it
        sheet[..., 2] = np.where(sheet[..., 2] < front, front + 0.04 * (sheet[..., 2] - front), sheet[..., 2])
    s.patch(m, sheet)
    s.patch(m, sheet[:, ::-1])


def potted(s, x, z, r, h, tall, seed, leaves, long, wide, pot="terracotta", stand=0.0, m="leaf", wild=0.35, front=None):
    """A house plant with broad leaves on thin stalks in a pot."""
    rng = np.random.default_rng(seed)
    if stand:
        for a in np.arange(3) * 2.1 + 0.4:
            s.rod("oak", [x + r * 1.05 * cos(a), 0, z + r * 1.05 * sin(a)], [x + r * 0.8 * cos(a), stand + 0.05, z + r * 0.8 * sin(a)], 0.011, k=8)
        s.disc("oak", x, stand - 0.02, z, r * 0.95, 0.02, 28)
    with s.owned(f"pot {x} {z}"):
        s.vessel("plant pot", pot, x, stand, z, [(r * 0.72, 0), (r * 0.9, h * 0.5), (r, h)], wall=0.009, clear=False)
    s.disc("soil", x, stand + h * 0.80, z, r * 0.86, 0.01, 28)
    for i in range(leaves):
        a = i * 2.39996 + rng.uniform(-0.3, 0.3)
        up = tall * (0.35 + 0.65 * (i + 0.5) / leaves) * rng.uniform(0.9, 1.08)
        lean = wild * tall * (1.15 - 0.75 * i / leaves) * rng.uniform(0.7, 1.1)
        foot = np.array([x + 0.02 * cos(a), stand + h * 0.8, z + 0.02 * sin(a)])
        tip = np.array([x + lean * cos(a), stand + h + up, z + lean * sin(a)])
        path = bend([foot, (foot + tip) / 2 + [-0.15 * lean * cos(a), 0.06, -0.15 * lean * sin(a)], tip], 5)
        s.tube("olive", path, 0.0035, 5)
        leafy(s, m, tip, [cos(a), rng.uniform(0.0, 0.5), sin(a)], long * rng.uniform(0.75, 1.1), wide * rng.uniform(0.8, 1.1), rng.uniform(0.25, 0.6), front=front)


def trailing(s, x, y, z, r, seed, strands):
    rng = np.random.default_rng(seed)
    with s.owned(f"pot {seed}"):
        s.vessel("small pot", "ceramic", x, y, z, [(r * 0.75, 0), (r, r * 1.5)], wall=0.004, clear=False)
    for i in range(strands):
        a = rng.uniform(-0.6, pi + 0.6)
        far, fall = r * rng.uniform(1.0, 1.5), rng.uniform(0.05, 0.30)
        at = np.array([x, y + r * 1.4, z])
        path = bend([at, at + [far * cos(a), 0.035, far * sin(a)], at + [far * 1.25 * cos(a), -fall * 0.5, far * 1.1 * sin(a)], at + [far * 1.2 * cos(a), -fall, far * 1.15 * sin(a)]], 4)
        s.tube("olive", path, 0.0016, 4)
        for q in path[2::2]:
            b = rng.uniform(0, 2 * pi)
            leafy(s, "leaf", q, [cos(b), -0.2, sin(b)], 0.05, 0.036, 0.5)


def sprigs(s, x, y, z, seed, long, count=9, m="olive"):
    """Cut branches of olive in a vase."""
    rng = np.random.default_rng(seed)
    for i in range(count):
        a, lean = i * 2.4 + rng.uniform(-0.3, 0.3), rng.uniform(0.12, 0.6)
        tip = np.array([x, y, z]) + np.array([cos(a) * lean, 1.0, sin(a) * lean]) / np.hypot(1, lean) * long * rng.uniform(0.75, 1.1)
        foot = np.array([x, y - 0.05, z])
        path = np.array(bend([foot, (foot + tip) / 2 + [0, 0.03, 0], tip], 7))
        s.tube("twig", path.tolist(), 0.0016, 5)
        for k, q in enumerate(path[3:]):
            b = a + (1.2 if k % 2 else -1.2) + rng.uniform(-0.3, 0.3)
            leafy(s, m, q, [cos(b), 0.55, sin(b)], 0.062, 0.016, 0.2)


def living(s):
    """A sofa under the window to the street, a rug, and the host's desk before the shelves, which looks at the bedroom's door."""
    with s.frame(SOFA[0], 0, SOFA[1] + 1.38, pi / 2):
        s.box("rug", 0, 0.004, 0, 1.99, 0.007, 2.89)
        u, v = np.meshgrid([-1.0, 1.0], [-1.45, 1.45])
        s.patch("rug", np.stack([u, 0 * u + 0.0085, v], -1)[::-1], None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))
    with s.frame(SOFA[0], 0, SOFA[1]):
        put(s, "sofa", 0, 0, finish=dict(cover="linen", shell="linen", frame="oak", legs="oak"), id="sofa", style="box_3seat", seats=3, seat_width=0.70, arm=0.15, feet="block")
        for px, m, turn, size in ((-0.92, "clay", 0.25, 0.44), (0.86, "indigo", -0.2, 0.46), (0.52, "oatmeal", 0.05, 0.38)):
            with s.frame(px, 0.46, -0.06 if size < 0.4 else -0.10, turn):
                put(s, "pillow", 0, 0, finish=dict(cover=m), id=f"pillow {m}", width=size, height=size, depth=0.15, seed=int(size * 100))
        # A throw over one arm.
        arm = [[1.125 + 0.02, 0.20, 0.10], [1.215, 0.50, 0.10], [1.19, 0.625, 0.10], [1.12, 0.632, 0.10], [1.03, 0.62, 0.10], [1.005, 0.52, 0.10], [1.0, 0.47, 0.10]]
        drape(s, "oatmeal", bend(arm, 4), 0.46)
    # The low table, with books and a bowl.
    with s.frame(SOFA[0] + 0.05, 0, SOFA[1] + 1.28, 0.03):
        put(s, "coffee_table", 0, 0, finish=dict(body="oak", top="oak", metal="iron", glass="glass", edge="nickel"), id="low table", style="slab", height=0.38, thickness=0.035, legs="trestles")
        with s.frame(-0.28, 0.38, -0.03, 0.15):
            put(s, "book_stack", 0, 0, finish=dict(cover_a="paper", cover_b="indigo", cover_c="clay", pages="paper"), id="table books", books=3, seed=8)
        with s.frame(0.30, 0.38, 0.05):
            with s.owned("table bowl"):
                s.vessel("table bowl", "ceramic", 0, 0, 0, [(0.05, 0), (0.10, 0.03), (0.125, 0.065)], wall=0.005, clear=False)
        with s.owned("table mug"):
            s.vessel("table mug", "sage", 0.02, 0.38, 0.16, [(0.034, 0), (0.039, 0.045), (0.040, 0.085)], wall=0.004, clear=False)
    # Shelves of oak on the wall behind the host, with books and what gathers between them.
    shelves(s, WEST, HOST[1], 1.60, pi / 2)
    # A wicker chair that looks to the window.
    put(s, "wicker_chair", -2.62, 2.42, -152, finish=dict(wicker="wicker", cushion="linen"), id="wicker chair")
    # A lamp on a tripod in the corner beside the sofa, a tall plant between the windows, a smaller one on a stand in the corner.
    lx, lz = LAMP
    for a in np.arange(3) * 2 * pi / 3 + 0.3:
        s.rod("oak", [lx + 0.24 * cos(a), 0, lz + 0.24 * sin(a)], [lx + 0.03 * cos(a), 1.22, lz + 0.03 * sin(a)], 0.011, k=8)
    s.tube("linen", [[lx, 1.24, lz], [lx, 1.56, lz]], [0.20, 0.155], 36)
    s.ball("lampglass", lx, 1.36, lz, 0.045, 0.06, 0.045, 14)
    for facing, y in (([0, -1, 0], 1.23), ([0, 1, 0], 1.57)):
        s.spec.setdefault("strips", []).append({"from": [lx - 0.03, y, lz], "to": [lx + 0.03, y, lz], "facing": facing, "reach": 2.6, "power": 0.30, "color": "#ffd9a6"})
    potted(s, -5.38, 0.33, 0.17, 0.32, 1.10, 5, 15, 0.34, 0.20, pot="ceramic", front=NORTH + 0.03)
    potted(s, -7.18, 0.33, 0.13, 0.22, 0.42, 9, 13, 0.24, 0.13, stand=0.40, front=NORTH + 0.03)
    # A surfboard against the wall, straight ahead as one leaves the bedroom.
    with s.frame(WEST + 0.004, 0, 3.96, -pi / 2):
        surfboard(s, 0, 0)
    with s.frame(HOST[0], 0, HOST[1], HOST_TURN):
        desk(s)
    small_prints(s)
    # Beside the bedroom's door: a bench for shoes, hooks, a hat, a bag and a round mirror.
    with s.frame(EAST, 0, 4.64, -pi / 2):
        s.box("oak", 0, 0.43, 0.19, 1.02, 0.034, 0.34, 0.006, 2)
        for e in (-1, 1):
            s.box("oak", e * 0.47, 0.207, 0.19, 0.034, 0.414, 0.32, 0.004)
        s.box("oak", 0, 0.15, 0.19, 0.906, 0.022, 0.30, 0.003)
        for sx, m, k in ((-0.32, "white", 0), (-0.21, "white", 1), (0.05, "indigo", 2), (0.16, "indigo", 3)):
            with s.frame(sx, 0.161, 0.20, 0.05 * (k % 2 * 2 - 1)):
                s.ball(m, 0, 0.035, 0.07, 0.042, 0.036, 0.075, 12)
                s.ball(m, 0, 0.045, -0.055, 0.036, 0.046, 0.075, 12)
                s.box("paper", 0, 0.006, 0.01, 0.082, 0.014, 0.265, 0.006, 2)
        s.box("oak", 0, 1.66, 0.012, 0.96, 0.085, 0.022, 0.004)
        for i in range(5):
            hx = -0.40 + 0.20 * i
            s.rod("oak", [hx, 1.655, 0.02], [hx, 1.675, 0.085], 0.010, 0.012, 10)
        # A straw hat and a canvas bag.
        with s.frame(-0.20, 1.60, 0.055, pitch=pi / 2 - 0.12):
            s.disc("wicker", 0, 0, 0, 0.172, 0.007, 36)
            s.tube("wicker", [[0, 0.006, 0], [0, 0.06, 0], [0, 0.085, 0]], [0.096, 0.089, 0.078], 32)
            s.ball("wicker", 0, 0.082, 0, 0.078, 0.024, 0.078, 24)
            s.tube("indigo", [[0, 0.016, 0], [0, 0.038, 0]], [0.100, 0.097], 32)
        bag = bend([[0.16, 1.66, 0.075], [0.145, 1.45, 0.06], [0.11, 1.24, 0.05]], 5)
        for e in (-1, 1):
            s.tube("linen", [[0.20 + e * (p[0] - 0.20) * (-1), p[1], p[2]] for p in bag], 0.006, 6)
        s.box("linen", 0.20, 1.05, 0.055, 0.34, 0.40, 0.055, 0.026, 3)
    # The print over the round table.
    with s.frame(EAST, 1.62, TABLE[1], -pi / 2):
        s.box("oak", 0, 0, 0.012, 0.98, 0.70, 0.024, 0.003)
        u, v = np.meshgrid([-0.475, 0.475], [-0.337, 0.337])
        s.patch("print", np.stack([u, v, 0 * u + 0.0255], -1), None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))


def surfboard(s, x, z, long=2.16, wide=0.53, lean=0.085):
    """A round-nosed board that leans against the wall, deck to the room, with a stripe of colour across it."""
    t, k = np.linspace(0, 1, 33), np.linspace(2 * pi, 0, 21)
    half = wide / 2 * np.sin(pi * (0.035 + 0.93 * t)) ** 0.56 * (0.84 + 0.16 * np.sin(pi * t) ** 0.5)
    thick, rocker = 0.030 * np.sin(pi * (0.03 + 0.94 * t)) ** 0.5, 0.07 * (2 * t - 1) ** 2
    square = lambda v, e: np.sign(v) * np.abs(v) ** e  # noqa: E731
    with s.frame(x, 0.004, z, pi):
        with s.frame(0, 0, lean * long + 0.065, pitch=-lean):
            rings = np.stack([np.stack([half[i] * square(np.cos(k), 0.8), t[i] * long + 0 * k, rocker[i] + thick[i] * np.sin(k)], -1) for i in range(len(t))])
            for a, b, m in ((0, 20, "board"), (20, 23, "clay"), (23, 24, "board"), (24, 25, "sage"), (25, 32, "board")):
                s.patch(m, rings[a : b + 1])


def small_prints(s):
    """Two botanical prints beside the host's door."""
    for x, y in ((-3.60, 1.66), (-4.04, 1.66)):
        with s.frame(x, y, SOUTH, pi):
            s.box("iron", 0, 0, 0.009, 0.32, 0.42, 0.018, 0.002)
            s.box("paper", 0, 0, 0.0185, 0.296, 0.396, 0.001)
            u, v = np.meshgrid([-0.10, 0.10], [-0.10, 0.10])
            s.patch("sprig", np.stack([u if x > -3.8 else -u[:, ::-1], v, 0 * u + 0.0195], -1), None, np.stack(np.meshgrid([0.0, 1.0] if x > -3.8 else [1.0, 0.0], [1.0, 0.0]), -1))


def drape(s, m, path, wide):
    """A folded blanket along a path in the x, y plane, ``wide`` across it."""
    p = np.array(path)
    across = np.linspace(-0.5, 0.5, 15)
    rng = np.random.default_rng(3)
    wave = 0.006 * np.sin(across * 26 + 0.6) + 0.004 * np.sin(across * 47)
    t = np.gradient(p, axis=0)
    n = np.stack([t[:, 1], -t[:, 0], 0 * t[:, 0]], 1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    n *= np.where((n @ [0, 1, 0]) + (n @ [1, 0, 0]) * (p[:, 0] > 1.1) >= 0, 1, -1)[:, None]
    sheet = np.stack([p + n * (0.016 + w)[None] + np.array([0, 0, a * wide]) + rng.normal(0, 0.0015, p.shape) for a, w in zip(across, wave)], 1)
    s.patch(m, sheet)
    s.patch(m, sheet[:, ::-1])


def shelves(s, x, z, w, turn):
    h, d, boards = 1.84, 0.30, (0.08, 0.50, 0.88, 1.24, 1.58)
    with s.frame(x, 0, z, turn):
        for e in (-1, 1):
            s.box("oak", e * (w / 2 - 0.012), h / 2, d / 2, 0.024, h, d, 0.002)
        s.box("oak", 0, h - 0.012, d / 2, w - 0.05, 0.024, d, 0.002)
        for y in boards:
            s.box("oak", 0, y, d / 2, w - 0.05, 0.024, d, 0.002)
        s.box("oak", 0, 0.68, d / 2, 0.022, 0.34, d - 0.01)
        rows = [(-0.72, 0.9, 5, 3), (0.05, 0.9, 6, 11), (0.42, 1.252, 7, 5), (-0.72, 1.252, 8, 6), (-0.74, 0.512, 9, 7), (0.06, 1.592, 7, 21)]
        for i, (at, y, books, seed) in enumerate(rows):
            with s.frame(at, y + 0.0, 0.14):
                put(s, "book_stack", 0, 0, finish=dict(cover_a=("indigo", "sage", "clay")[i % 3], cover_b=("paper", "clay", "indigo")[i % 3], cover_c=("linen", "mustard", "paper")[i % 3], pages="paper"),
                    id=f"books {i}", books=books, seed=seed, style="upright")  # fmt: skip
        for at, y, m, profile in (
            (-0.18, 1.252, "terracotta", [(0.05, 0), (0.085, 0.06), (0.07, 0.13), (0.035, 0.17), (0.04, 0.19)]), (0.18, 1.252, "ceramic", [(0.04, 0), (0.055, 0.05), (0.03, 0.11), (0.026, 0.16)]),
            (-0.45, 1.592, "sage", [(0.05, 0), (0.07, 0.05), (0.072, 0.10), (0.06, 0.13)]), (0.55, 0.512, "wicker", [(0.10, 0), (0.125, 0.08), (0.13, 0.17)]), (0.22, 0.512, "wicker", [(0.10, 0), (0.125, 0.08), (0.13, 0.17)]),
        ):  # fmt: skip
            with s.owned(f"shelf {at} {y}"):
                s.vessel("jar", m, at, y, 0.15, profile, wall=0.005, clear=False)
        trailing(s, 0.62, 1.592, 0.16, 0.065, 77, 12)
        with s.frame(-0.18, 1.592, 0.10, 0.2, pitch=-0.14):  # a small picture that leans there
            s.box("oak", 0, 0.085, 0, 0.14, 0.17, 0.012, 0.002)
            s.box("paper", 0, 0.085, 0.0065, 0.115, 0.145, 0.001)
        # A radio of oak and cloth.
        with s.frame(-0.12, 0.512, 0.15):
            s.box("oak", 0, 0.085, 0, 0.27, 0.17, 0.13, 0.012, 2)
            s.box("oatmeal", -0.03, 0.085, 0.0655, 0.17, 0.13, 0.002)


def desk(s):
    """A desk that stands at 1.06 m on two columns, in the frame of who works there: he stands at zero and looks along -z, over the
    laptop, whose back is towards the bedroom."""
    x, z, h = 0.0, -0.59, 1.06
    with s.frame(x, 0, z, pi):  # the front, where he stands, is towards +z: local -z
        s.box("oak", 0, h - 0.0135, 0, 1.40, 0.027, 0.70, 0.006, 2)
        for e in (-1, 1):
            s.box("white", e * 0.50, 0.50, 0.02, 0.075, 1.0, 0.055, 0.004)
            s.box("white", e * 0.50, 0.33, 0.02, 0.09, 0.62, 0.07, 0.004)
            s.box("white", e * 0.50, 0.014, 0.0, 0.085, 0.028, 0.62, 0.006)
        s.box("white", 0, h - 0.055, 0.02, 1.1, 0.045, 0.06, 0.003)
        s.box("plastic", -0.52, h - 0.038, -0.31, 0.13, 0.018, 0.05, 0.004)
    with s.frame(x, h, z):
        # The laptop: a slab, its keys, and the lid leaning away from him.
        with s.frame(0, 0, 0.075):
            s.box("aluminium", 0, 0.0085, 0.0, 0.325, 0.013, 0.225, 0.005, 2)
            s.box("plastic", 0, 0.0152, -0.022, 0.275, 0.0012, 0.105, 0.0003)
            s.box("aluminium", 0, 0.0153, 0.068, 0.115, 0.0008, 0.068)
            with s.frame(0, 0.012, -0.112, pitch=-0.30):
                s.box("aluminium", 0, 0.108, -0.004, 0.325, 0.212, 0.0065, 0.003, 2)
                s.box("plastic", 0, 0.108, -0.0003, 0.316, 0.204, 0.0012)
                u, v = np.meshgrid([-0.150, 0.150], [-0.094, 0.094])
                s.patch("laptop", np.stack([u, v + 0.11, 0 * u + 0.0009], -1), None, np.stack(np.meshgrid([0.0, 1.0], [1.0, 0.0]), -1))
        # A cup, a notebook with a pen, headphones, a small plant, a lamp.
        with s.owned("desk cup"):
            s.vessel("desk cup", "ceramic", 0.30, 0, 0.10, [(0.033, 0), (0.039, 0.045), (0.040, 0.092)], wall=0.004, clear=False)
        s.disc("twig", 0.30, 0.072, 0.10, 0.034, 0.002, 20)
        s.tube("ceramic", [[0.338, 0.074, 0.10], [0.362, 0.066, 0.10], [0.362, 0.036, 0.10], [0.337, 0.026, 0.10]], 0.005, 6)
        with s.frame(-0.34, 0, 0.12, 0.12):
            s.box("indigo", 0, 0.007, 0, 0.15, 0.014, 0.21, 0.003)
            s.box("paper", 0.002, 0.007, 0.002, 0.147, 0.011, 0.209)
            s.rod("plastic", [0.02, 0.0185, -0.07], [0.05, 0.0185, 0.07], 0.0045, k=8)
        trailing(s, 0.52, 0, -0.16, 0.055, 13, 11)
        with s.frame(-0.52, 0, -0.18, 0.5):
            s.disc("iron", 0, 0, 0, 0.075, 0.014, 28)
            s.tube("iron", bend([[0, 0.014, 0], [-0.02, 0.22, 0], [0.02, 0.40, 0.02], [0.13, 0.43, 0.05]], 6), 0.005, 8)
            with s.frame(0.15, 0.415, 0.055, roll=-0.35):
                s.tube("iron", [[0, 0.03, 0], [0, 0.015, 0], [0, -0.05, 0]], [0.014, 0.03, 0.062], 24)
                s.ball("lampglass", 0, -0.036, 0, 0.026, 0.02, 0.026, 12)
        a, b = s.world_point(-0.40, 0.36, -0.13), s.world_point(-0.36, 0.36, -0.13)
        s.spec.setdefault("strips", []).append({"from": [float(v) for v in a], "to": [float(v) for v in b], "facing": [0, -1, 0], "reach": 1.1, "power": 0.05, "color": "#ffd9a6"})
    # A mat to stand on.
    s.box("iron", 0, 0.008, 0.02, 0.86, 0.016, 0.50, 0.007, 2)


def front_door(s):
    """A half-glazed door that opens inward about the edge on the kitchen's side, drawn as if its wall were at z = 0 and the room at +z. Its outer
    face belongs to the street's light and is a node of its own."""
    d = DOOR
    x, w = 0.0, d["b"] - d["a"]
    jamb(s, x, 0, 0, w, d["top"], 0.075)
    casing(s, x, 0, 0, w, d["top"], 0.065)
    s.box("rush", x, 0.007, 0.44, 0.78, 0.014, 0.50, 0.005, 2)
    lw, lh, z = w - 0.044, d["top"] - 0.024, -0.055
    with s.frame(x, 0.006, z):
        for group, side in (("FrontDoor", 1), ("FrontOut", -1)):
            s.group = group
            c = side * 0.011
            with s.owned(group):
                for e in (-1, 1):
                    s.box("teal", e * (lw / 2 - 0.058), lh / 2, c, 0.116, lh, 0.022, 0.0015)
                rails = ((0.0, 0.24), (0.86, 1.00), (lh - 0.12, lh))
                for a, b in rails:
                    s.box("teal", 0, (a + b) / 2, c, lw - 0.232, b - a, 0.022, 0.0015)
                s.box("teal", 0, 0.55, side * 0.006, lw - 0.24, 0.63, 0.010)
                for e in (-1, 1):  # a raised frame round the lower panel
                    s.box("teal", e * (lw / 2 - 0.13), 0.55, side * 0.014, 0.014, 0.60, 0.008, 0.002)
                for m in (1, 2):
                    s.box("teal", 0, 1.0 + (lh - 1.12) * m / 3, c, lw - 0.232, 0.022, 0.018, 0.001)
                # A lever, and the lock with keys that lets guests in.
                hx = lw / 2 - 0.058
                with s.frame(hx, 0.95, side * 0.022, 0 if side > 0 else pi):
                    s.box("iron", 0, 0, 0.004, 0.05, 0.15, 0.008, 0.003)
                    s.rod("iron", [0, 0.02, 0.008], [0, 0.02, 0.046], 0.009, k=10)
                    f = -1 if side > 0 else 1
                    s.tube("iron", bend([[0, 0.02, 0.046], [f * 0.03, 0.021, 0.052], [f * 0.115, 0.02, 0.05]], 5), 0.0075, 8)
                    s.box("iron", 0, 0.19, 0.011, 0.062, 0.13, 0.022, 0.006, 2)
                    if side < 0:
                        for i in range(12):
                            s.box("white", -0.016 + 0.016 * (i % 3), 0.165 + 0.018 * (i // 3), 0.0224, 0.009, 0.010, 0.0012)
                    else:
                        s.box("iron", 0, 0.19, 0.030, 0.012, 0.046, 0.016, 0.004)
        s.group = "FrontDoor"
        for m in range(3):
            a, b = 1.0 + (lh - 1.12) * m / 3 + 0.011 * (m > 0), 1.0 + (lh - 1.12) * (m + 1) / 3 - 0.011 * (m < 2)
            s.box("glass", 0, (a + b) / 2, 0, lw - 0.232, b - a, 0.005)
    # The outer half of the frame, the sill and a mat on the step: in the street's light.
    s.group = "Out"
    with s.frame(x, 0, -0.15, pi):
        for e in (-1, 1):
            s.box("trim", e * (w / 2 - 0.009), d["top"] / 2, -0.0375, 0.018, d["top"], 0.075)
            s.box("trim", e * (w / 2 + 0.04), d["top"] / 2 + 0.03, 0.012, 0.085, d["top"] + 0.10, 0.03, 0.003)
        s.box("trim", 0, d["top"] - 0.009, -0.0375, w - 0.036, 0.018, 0.075)
        s.box("trim", 0, d["top"] + 0.045, 0.014, w + 0.20, 0.09, 0.034, 0.003)
        s.box("nickel", 0, -0.006, -0.045, w, 0.014, 0.16, 0.003)
        s.box("rush", 0, -0.013, 0.36, 0.74, 0.014, 0.44, 0.005, 2)


def bedroom_door(s):
    """The leaf as the shared area's light shows it. The game shows either this one or the bedroom's own."""
    s.group = "RoomDoor"
    room.leaf(s)


def beyond(s):
    """The bedroom's side of its door, for the light only: close against the wall, or the sky shines through the cracks."""
    s.group = s.BACK
    e = room.ENTRY
    s.box("hidden", -0.2338, 1.1, (e["z0"] + e["z1"]) / 2, 0.05, 2.5, 1.2)


def plan(s):
    """Floors, things to run into and named places, which room.py puts beside the bedroom's own."""
    import plan as street

    t, d, e, (bx, bz), (hx, hz), q = TALL, DOOR, room.ENTRY, BATH, HOST, street.PASSAGE
    l0, l1, l2, l3, y = q["landing"]
    floors = {
        "Hall": (WEST, EAST, -0.1, 0, bz, SOUTH), "HallFront": (WEST, bx, -0.1, 0, NORTH, bz + 0.05), "RoomSill": (EAST - 0.05, e["x"], -0.1, 0, e["z0"], e["z1"]),
        "FrontSill": (-7.72, WEST + 0.05, -0.1, 0, d["a"], d["b"]), "Landing": (l0, l1, y - 0.2, y, l2, l3), "Step": (l0, l1, q["step"] - 0.2, q["step"], l2 - 0.34, l2),
    }  # fmt: skip
    kx, kz = ISLAND
    tx, tz = TABLE
    solids = {
        "FrontDoor": (-7.655, -7.575, 0, 2.03, d["a"], d["b"]),
        "BathSide": (-2.0, -1.8, 0, t, -0.18, bz), "BathFront": (-2.0, -0.26, 0, t, 2.95, bz), "HallEast": (EAST, -0.26, 0, t, 4.0, SOUTH), "HallSouth": (WEST, EAST, 0, t, SOUTH, SOUTH + 0.1),
        "HallNorth": (-7.69, bx, -0.2, t, -0.18, NORTH), "WestA": (-7.69, WEST, -0.2, t, -0.18, d["a"]), "WestB": (-7.69, WEST, -0.2, t, d["b"], SOUTH + 0.1),
        "HouseBack": (-7.69, 5.30, 0, t, SOUTH + 0.1, 16.5), "HouseEast": (-0.26, 5.30, 0, t, 4.05, SOUTH + 0.1),
        "Kitchen": (WEST, WEST + 0.65, 0, 0.9, 5.95, SOUTH), "Fridge": (WEST + 0.65, WEST + 1.66, 0, t, 8.86, SOUTH), "Island": (kx - 0.40, kx + 0.40, 0, 0.9, kz - 0.95, kz + 0.95),
        "Stools": (kx + 0.40, kx + 0.82, 0, 0.66, kz - 0.77, kz + 0.77), "Table": (tx - 0.38, tx + 0.38, 0, 0.74, tz - 0.38, tz + 0.38), "ChairA": (tx - 0.32, tx + 0.16, 0, 0.85, tz - 0.88, tz - 0.38),
        "ChairB": (tx - 0.18, tx + 0.30, 0, 0.85, tz + 0.38, tz + 0.90), "Bench": (EAST - 0.37, EAST, 0, 0.45, 4.12, 5.16),
        "Sofa": (SOFA[0] - 1.25, SOFA[0] + 1.25, 0, 0.75, NORTH, 1.01), "LowTable": (SOFA[0] - 0.58, SOFA[0] + 0.68, 0, 0.38, 1.47, 2.11), "Wicker": (-3.02, -2.22, 0, 0.85, 2.02, 2.82),
        "FloorLamp": (-2.52, bx, 0, 1.56, NORTH, 0.56), "TallPlant": (-5.56, -5.20, 0, 1.4, 0.15, 0.51), "SmallPlant": (-7.34, -7.02, 0, 0.9, 0.17, 0.49),
        "Shelves": (WEST, WEST + 0.30, 0, 1.84, hz - 0.80, hz + 0.80), "Surfboard": (WEST, WEST + 0.38, 0, 2.2, 3.69, 4.23),
        "HostDesk": (hx + 0.24, hx + 0.94, 0, 1.06, hz - 0.70, hz + 0.70), "Host": (hx - 0.22, hx + 0.20, 0, 1.78, hz - 0.27, hz + 0.27),
    }  # fmt: skip
    z = (d["a"] + d["b"]) / 2
    anchors = dict(host=(hx, 0, hz, HOST_TURN), kitchen=(-3.60, 0, 6.30), living=(-4.30, 0, 2.95), front_door=(-7.62, 1.0, z))
    overheads = {"FrontDoorOver": (-7.69, WEST, 2.03, t, d["a"], d["b"])}
    return dict(Floors=floors, Solids=solids, Overheads=overheads, Anchors=anchors, hinge=(WEST - 0.040, 0, d["b"] - 0.022))


def draw():
    s = room.scene(F)
    for part in (shell, kitchen, living):
        s.group = "Hall"
        part(s)
    s.group = "Hall"
    with s.frame(WEST, 0, (DOOR["a"] + DOOR["b"]) / 2, pi / 2):
        front_door(s)
    bedroom_door(s)
    beyond(s)
    told = plan(s)
    s.spec["hinge"], s.spec["slats"] = told["hinge"], {}
    return s


# Two panoramas for what shines: one from the kitchen, one from the living room, both measured against the whole space.
ROOMS = {"kitchen": dict(low=(WEST, 0, NORTH), high=(EAST, 2.5, SOUTH), eye=(-3.60, 1.40, 6.30)), "living": dict(low=(WEST, 0, NORTH), high=(BATH[0], 2.5, SOUTH), eye=(-4.35, 1.40, 2.75))}



def round_the_host(out):
    """What reaches the host from six sides, his own, for each unit of sky and of lamps, out of the panorama of the living room."""
    from PIL import Image

    def sides(picture):
        a = np.asarray(Image.open(picture).convert("RGB")).astype(float) / 255
        a = a * a * 4.0  # build.REACH
        h, w = a.shape[:2]
        up, round_ = np.meshgrid((0.5 - (np.arange(h) + 0.5) / h) * pi, ((np.arange(w) + 0.5) / w - 0.5) * 2 * pi, indexing="ij")
        d = np.stack([np.cos(up) * np.sin(round_), np.sin(up), -np.cos(up) * np.cos(round_)], -1)
        c, s = cos(HOST_TURN), sin(HOST_TURN)
        d = np.stack([c * d[..., 0] - s * d[..., 2], d[..., 1], s * d[..., 0] + c * d[..., 2]], -1)  # as he sees it, turned
        share = np.cos(up) * (pi / h) * (2 * pi / w) / pi
        return np.array([(a * (np.clip(d[..., k // 2] * (1 - 2 * (k % 2)), 0, 1) * share)[..., None]).sum((0, 1)) for k in range(6)])

    told = json.loads((out / "room.json").read_text())
    told["host"] = {kind: sides(out / f"living_{kind}.png").round(4).tolist() for kind in ("sky", "lamp")}
    (out / "room.json").write_text(json.dumps(told, indent=1) + "\n")


if __name__ == "__main__":
    import build

    build.finish(draw(), F, MAPS, OUT, "draft" in sys.argv, rooms=ROOMS, sky=sky, own=("oak", "rug", "dunes", "laptop"), whole=True)
    round_the_host(OUT)

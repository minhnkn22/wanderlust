"""What stands along the bend besides its ground: the frame over the reservoir, the bank's wall, fences, guard rails, signs, grass, bins, and the houses round it.

block.py calls it while it draws and folds its plain finishes into one picture afterwards (`fold`), so that all of this is a handful of draws. Places are in the plan's metres (plan.py).
Seen from the street (README.md says by whom): which kind of fence, wall, rail or sign stands where, its height to a hand's breadth, its colour by eye. Measured: the roofs and the frame
over the reservoir (laser), the line of every kerb (photograph). Invented: everything nobody reads, such as a door's place in a wall, and the order of the boards' greys.
"""
import json
import math

import numpy as np
import shapely
from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString, Polygon

import plan as P
from tools.houses import homes as builder, yard
from tools.kerbside import paint, rails, things
from tools.kerbside.mesh import Mesh, unit
from streetside import agave, barrier, blocks, board, boards, chain_link, font, fold, guard_rail, line3, masonry, pickets, pieces, pillars, post, tuft, words  # noqa: F401

# The bank behind the northern pavement is held by a wall that goes down in steps: from x, to x, metres over the pavement.
RETAIN = [(-71, -57.5, 1.85), (-57.5, -50.0, 1.70), (-50.0, -43.0, 1.45), (-43.0, -36.5, 1.15), (-36.5, -30.0, 0.85), (-30.0, -24.0, 0.60), (-24.0, -18.0, 0.38), (-18.0, -12.5, 0.20)]
# Houses: row in the county's outlines (survey of 2020), where the street lies that they look at, and what one sees of them.
WHITE, CREAM, GREY, SHINGLE = (0.50, 0.49, 0.455), (0.44, 0.39, 0.31), (0.40, 0.40, 0.39), (0.11, 0.108, 0.105)
AROUND = {
    19: dict(to=(-9.5, -3.5), kind="cottage", wall=WHITE, shutters=(0.50, 0.53, 0.55), door=(0.33, 0.19, 0.08), garage=(0.66, 0.66, 0.64), garage_at=(-10.5, 3.5), roof=("shingle", (0.125, 0.125, 0.125))),
    31: dict(to=(-22, 2.5), kind="ranch", wall=WHITE, roof=("shingle", (0.11, 0.105, 0.10))),
    8: dict(to=(-36, 10), kind="ranch", wall=(0.52, 0.52, 0.50), skin="boards", garage=(0.05, 0.052, 0.055), frame=(0.03, 0.03, 0.03), garage_at=(-35.5, 20.5), roof=("shingle", (0.09, 0.09, 0.094))),
    32: dict(to=(-50, 14), kind="ranch", wall=CREAM, roof=("shingle", (0.10, 0.078, 0.062))),
    12: dict(to=(-60, 20), kind="ranch", wall=WHITE, garage_at=(-54, 37), roof=("shingle", (0.11, 0.085, 0.068))),
    16: dict(to=(-75, 45), kind="ranch", wall=CREAM),
    2: dict(to=(20, -4), kind="cottage", wall=(0.42, 0.34, 0.26), roof=("shingle", (0.155, 0.153, 0.148))),
    21: dict(to=(36, 6), kind="ranch", wall=(0.50, 0.50, 0.47), roof=("shingle", (0.13, 0.128, 0.125)), garage_at=(33, 14)),
    36: dict(to=(5, 20), kind="ranch", wall=CREAM), 27: dict(to=(48, 24), kind="bungalow", wall=WHITE), 35: dict(to=(-40, 40), kind="ranch", wall=CREAM), 17: dict(to=(-30, 55), kind="ranch", wall=GREY),
    24: dict(to=(54, 34), kind="ranch", wall=CREAM), 20: dict(to=(60, 42), kind="ranch", wall=(0.50, 0.53, 0.52)),
    30: dict(to=(34, -20), kind="cottage", wall=WHITE, shutters=(0.06, 0.07, 0.08), roof=("shingle", (0.14, 0.14, 0.138)), seen=()),
    3: dict(to=(55, -8), kind="ranch", wall=(0.50, 0.41, 0.29), garage=(0.55, 0.47, 0.35), garage_at=(57.5, -18), roof=("shingle", (0.17, 0.155, 0.135))),
    0: dict(to=(25, -50), kind="shed", wall=(0.66, 0.66, 0.63), skin="smooth"),
    37: dict(to=(57, 9), kind="modern", wall=(0.055, 0.058, 0.060), skin="boards", trim=(0.05, 0.05, 0.05), frame=(0.03, 0.03, 0.03), flat=("metal", (0.10, 0.105, 0.11)), roof=("metal", (0.10, 0.105, 0.11))),
}  # fmt: skip
TRUNKS = [(7.0, -31.0), (12.6, -34.6)]   # the two figs opposite
# Yellow dashes that carry a line through the junction, and words on the road: place, way one drives, word.
THROUGH = [[(9.6, -19.5), (15.5, -19.0), (20.0, -18.0)], [(-4.6, -14.9), (4.0, -15.8), (12.0, -15.0), (20.0, -12.2), (28.0, -7.4), (36.0, -0.8), (43.0, 5.6), (48.6, 10.6)]]
WORDS = [((28.6, -44.1), (-0.84, 0.54), "STOP"), ((57.6, -4.9), (-0.87, 0.5), "STOP")]
STOPS = [((24.3, -41.0), (28.9, -38.9)), ((51.6, -4.0), (54.2, 0.6))]


# ---------- pictures ----------



def _arrow(d, way, colour, k=1.0):
    d.line(way, fill=colour, width=round(20 * k), joint="curve")
    (x0, y0), (x1, y1) = way[-2:]
    t = np.array([x1 - x0, y1 - y0], float); t /= np.hypot(*t)
    n = np.array([-t[1], t[0]])
    tip = np.array([x1, y1]) + t * 26 * k
    d.polygon([tuple(tip), tuple(np.array([x1, y1]) - t * 8 * k + n * 27 * k), tuple(np.array([x1, y1]) - t * 8 * k - n * 27 * k)], fill=colour)


YELLOW, BLACK, PALE, BLUE, RED = (244, 176, 12), (20, 20, 20), (236, 236, 232), (22, 66, 150), (176, 24, 30)


def signs():
    """{name: (picture, width in the sheet)}: drawn here after the American manual for traffic signs, whose signs are nobody's property."""
    out = {}

    def sheet(name, w, h, back):
        i = Image.new("RGB", (w, h), back)
        out[name] = i
        return ImageDraw.Draw(i)
    d = sheet("chevron", 144, 176, YELLOW)
    d.polygon([(34, 14), (72, 14), (118, 88), (72, 162), (34, 162), (80, 88)], fill=BLACK)
    for name, draw in (("either", 0), ("bend", 1)):
        d = sheet(name, 192, 192, YELLOW)
        # Stands on its corner: what is drawn here upright is cut to a diamond by the board.
        d.line([(96, 9), (183, 96), (96, 183), (9, 96), (96, 9)], fill=BLACK, width=4)
        if draw: _arrow(d, [(74, 142), (74, 92), (116, 92)], BLACK)
        else:
            _arrow(d, [(96, 84), (62, 118)], BLACK, 0.8)
            _arrow(d, [(96, 84), (130, 118)], BLACK, 0.8)
    d = sheet("twenty", 96, 96, YELLOW)
    d.rectangle([4, 4, 91, 91], outline=BLACK, width=3)
    words(d, (10, 12, 86, 84), [("20", 3), ("MPH", 1.3)], BLACK)
    d = sheet("limit", 128, 160, PALE)
    d.rectangle([5, 5, 122, 154], outline=BLACK, width=4)
    words(d, (14, 14, 114, 148), [("SPEED", 1), ("LIMIT", 1), ("25", 2.4)], BLACK)
    d = sheet("nostop", 96, 144, PALE)
    d.rectangle([3, 3, 92, 140], outline=RED, width=3)
    d.rectangle([8, 8, 42, 52], fill=RED)
    words(d, (10, 12, 40, 48), [("NO", 1)], PALE)
    words(d, (46, 12, 88, 48), [("STOP", 1)], RED)
    words(d, (10, 58, 86, 112), [("ANY", 1), ("TIME", 1)], RED)
    _arrow(d, [(40, 124), (66, 124)], RED, 0.35), _arrow(d, [(56, 124), (30, 124)], RED, 0.35)
    for name, text in (("dewey", "Dewey St"), ("airport", "Airport Av"), ("walgrove", "Walgrove Av")):
        d = sheet("blade." + name, 224, 48, BLUE)
        words(d, (12, 6, 212, 42), [(text, 1)], PALE)
    d = sheet("board", 256, 112, (52, 92, 150))
    d.rectangle([4, 4, 251, 107], outline=PALE, width=2)
    words(d, (16, 12, 240, 100), [("Santa Monica", 1), ("Airport", 1)], PALE)
    d = sheet("keep", 96, 120, PALE)
    _arrow(d, [(30, 96), (30, 62), (44, 40)], BLACK, 0.5), _arrow(d, [(66, 24), (66, 58), (54, 78)], BLACK, 0.5)
    d = sheet("plate", 128, 64, PALE)
    words(d, (8, 8, 120, 56), [("NO TRESPASSING", 1.2), ("Private property", 0.8)], BLACK)
    d = sheet("stripes", 64, 128, YELLOW)
    for k in range(-3, 6): d.polygon([(0, k * 44), (64, k * 44 + 44), (64, k * 44 + 66), (0, k * 44 + 22)], fill=BLACK)
    return out


# ---------- along lines ----------


# ---------- things ----------


def put_signs(m, h):
    g = lambda x, z: float(h((x, z))[0])  # noqa: E731
    for x, z, to in ((24.3, -25.6, (-0.96, 0.28)), (25.2, -15.9, (-0.93, 0.37))):
        y = g(x, z)
        post(m, x, y, z, 2.75)
        board(m, "chevron", x, y + 2.25, z, to, 0.75, 0.9)
    x, z = 24.3, -25.6
    board(m, "chevron", x, g(x, z) + 2.25, z, (0.1, 1.0), 0.75, 0.9)
    board(m, "either", x, g(x, z) + 1.35, z, (0.1, 1.0), 1.0, 1.0, True)
    x, z = 21.6, -16.5
    post(m, x, g(x, z), z, 1.9)
    board(m, "keep", x, g(x, z) + 1.5, z, (-0.95, 0.3), 0.6, 0.75)
    board(m, "stripes", 20.9, g(20.9, -16.5) + 0.62, -16.45, (-0.95, 0.3), 0.3, 0.6)
    # Who comes down from the airport, and who comes out of the street opposite, has to stop.
    things.stop_sign(m, 32.3, g(32.3, -38.7), -38.7, (-0.55, 0.83), post="sign.post")
    things.stop_sign(m, 17.6, g(17.6, -38.2), -38.2, (0.84, -0.54), post="sign.post")
    things.stop_sign(m, 51.9, g(51.9, -6.9), -6.9, (0.87, -0.5), post="sign.post")
    x, z = 19.8, -43.9
    for d in (-0.9, 0.9): post(m, x + d * 0.55, g(x, z), z + d * 0.83, 3.1)
    board(m, "board", x, g(x, z) + 2.6, z, (-0.83, 0.55), 2.3, 1.0)
    # On the lamp posts.
    x, z = P.LAMPS[0]["at"]
    board(m, "limit", x + 0.1, g(x, z) + 2.75, z + 0.06, (0.95, 0.3), 0.61, 0.76)
    board(m, "nostop", x + 0.1, g(x, z) + 2.02, z + 0.06, (0.95, 0.3), 0.36, 0.54)
    x, z = P.LAMPS[1]["at"]
    for name, to in (("dewey", (0.5, 0.87)), ("walgrove", (-0.87, 0.5))):
        for s in (1, -1): board(m, "blade." + name, x + 0.5 * to[1] + 0.02 * s * to[0], g(x, z) + 3.5, z - 0.5 * to[0] + 0.02 * s * to[1], (to[0] * s, to[1] * s), 1.05, 0.23)
    for x, z in ((-33.4, -15.9), (14.6, -30.2)):
        post(m, x, g(x, z), z, 2.5)
        board(m, "nostop", x, g(x, z) + 2.15, z, (-0.3, 1.0), 0.36, 0.54)
    x, z = -21.4, 1.2
    post(m, x, g(x, z), z, 3.3)
    board(m, "bend", x, g(x, z) + 2.9, z, (-0.86, 0.5), 1.08, 1.08, True)
    board(m, "twenty", x, g(x, z) + 2.05, z, (-0.86, 0.5), 0.46, 0.46)
    for x, z in ((-51.5, 13.5), (-58.4, 14.1)):
        post(m, x, g(x, z), z, 1.9)
        board(m, "chevron", x, g(x, z) + 1.45, z, (0.55, -0.83), 0.6, 0.75)


def frame(m):
    """The roof that the round reservoir has lost: a net of steel on posts, over the drum. Heights and radii from the laser."""
    x, z = P.TANK["at"]
    y = lambda v: v - P.FLOOR  # noqa: E731
    around, turn = 24, np.linspace(0, 2 * np.pi, 25)[:-1] + 0.07
    spot = lambda r, a, v: np.array([x + r * np.cos(a), y(v), z + r * np.sin(a)])  # noqa: E731
    # The drum: dark, with a rim the colour of clay.
    m.lathe("tank.drum", x, z, [(8.0, y(30.0)), (8.0, y(35.6))], 40)
    m.lathe("tank.rim", x, z, [(8.3, y(35.6)), (8.5, y(36.1)), (8.1, y(37.0)), (4.6, y(37.3)), (0.0, y(37.35))], 40)
    bar = lambda a, b, r=0.07: m.tube("tank.steel", [a, b], r, 4)  # noqa: E731
    high = lambda r: 35.05 + 0.75 * (1 - r / 22.6) ** 0.8  # noqa: E731
    deep = 1.35
    rings = (22.6, 18.2, 13.6, 9.2)
    for i, a in enumerate(turn):
        b = turn[(i + 1) % around]
        foot = float(28.6)
        bar(spot(22.6, a, foot), spot(22.6, a, high(22.6)), 0.10)
        bar(spot(9.2, a, 31.0), spot(9.2, a, high(9.2)), 0.07) if i % 2 == 0 else None
        for r0, r1 in zip(rings, rings[1:]):
            bar(spot(r0, a, high(r0)), spot(r1, a, high(r1)), 0.08)
            bar(spot(r0, a, high(r0) - deep), spot(r1, a, high(r1) - deep), 0.055)
            bar(spot(r0, a, high(r0) - deep), spot(r1, a, high(r1)), 0.045)
        for k, r in enumerate(rings):
            bar(spot(r, a, high(r)), spot(r, b, high(r)), 0.07)
            if k in (0, 2): bar(spot(r, a, high(r) - deep), spot(r, b, high(r) - deep), 0.05)
            if k: bar(spot(r, a, high(r) - deep), spot(r, a, high(r)), 0.045)
        if i % 3 == 0:
            bar(spot(22.6, a, foot), spot(22.6, b, high(22.6) - deep), 0.05)
            bar(spot(22.6, b, foot), spot(22.6, a, high(22.6) - deep), 0.05)
        for r0, r1 in ((22.6, 18.2), (18.2, 13.6)):
            if i % 2 == 0: bar(spot(r0, a, high(r0)), spot(r1, b, high(r1)), 0.045)


def fig(m, x, y, z, size, rng):
    """The pale stems under a fig's crown: they part a good metre over the ground and reach into the leaves, which planting/ draws."""
    for k in range(7):
        a = k * 2 * math.pi / 7 + rng.normal(0, 0.2)
        d, r = np.array([math.cos(a), 0, math.sin(a)]), rng.uniform(1.6, 2.7) * size
        at = np.array([x, y, z])
        path = [at + [0, 0.75 * size, 0], at + d * 0.16 * r + [0, 1.35 * size, 0], at + d * 0.5 * r + [0, (2.1 + rng.normal(0, 0.15)) * size, 0], at + d * r + [0, rng.uniform(3.2, 4.3) * size, 0]]
        m.tube("fig.bark", path, [0.15 * size, 0.105 * size, 0.075 * size, 0.035 * size], 7)
    m.tube("fig.bark", [[x, y - 0.1, z], [x, y + 0.25, z], [x, y + 0.9 * size, z]], [0.34 * size, 0.24 * size, 0.20 * size], 9)


def letters(m, h):
    """Words on the road, strokes as the engine has them for its streets."""
    told = json.load(open("game/addons/anka_world/streets/letters.json"))
    for at, ahead, word in WORDS:
        f = unit(np.array(ahead, float))
        r = np.array([-f[1], f[0]])
        put = lambda u, v: np.array(at) + r * u + f * v  # noqa: E731, B023
        for k, one in enumerate(word):
            left = (k - len(word) / 2) * told["pitch"] + (told["pitch"] - told["wide"]) / 2
            for x0, y0, x1, y1 in told["letters"][one]:
                a, b = (np.array([left + x / 4 * told["wide"], y / 6 * told["long"]]) for x, y in ((x0, y0), (x1, y1)))
                along = abs(b[1] - a[1]) > 0.35
                n = np.array([told["thin"] / 2, 0]) if along else np.array([0, told["thick"] / 2])
                paint.shape(m, "paint.white", np.array([put(*(a - n)), put(*(b - n)), put(*(b + n)), put(*(a + n))]), h)
    for a, b in STOPS: paint.ribbon(m, "paint.white", paint.even(np.array([a, b], float), 0.5), -0.15, 0.15, h)
    for line in THROUGH: paint.dashes(m, "paint.yellow", paint.curve(line), -0.06, 0.06, h, 0.75, 2.6)


def red_kerb(m, line, h, lip, finish="kerb.red"):
    """Paint over a kerb: its face and its top."""
    y = np.array([float(v) for v in h(line)])
    inner = paint.beside(line, -0.15)
    s = np.arange(len(line)) * 0.5
    face = paint.beside(line, 0.004)
    m.grid(finish, np.stack([line3(face, y + 0.0), line3(face, y + lip + 0.004)]), np.stack([np.c_[s, 0 * s], np.c_[s, 0 * s + lip]]), line3(line - inner, 0).mean(0))
    m.grid(finish, np.stack([line3(face, y + lip + 0.004), line3(inner, y + lip + 0.006)]), np.stack([np.c_[s, 0 * s], np.c_[s, 0 * s + 0.15]]), (0, 1, 0))


def draw(m, land, lip):
    """Everything here but the houses and the plants that grow. Returns what one runs into."""
    top, level = land.of(land.feet), land.of(land.level)
    rng, solid = np.random.default_rng(11), []
    south, back = land.south, paint.curve(P.BACK_SOUTH)
    north = paint.curve(P.BACK_NORTH)
    part, off = paint.stretch, paint.beside
    frame(m), put_signs(m, top), letters(m, level)
    # North: the bank's wall, a fence of wire on it and on round behind the figs, and the white wall of the airport's yard up the hill.
    for a, b, tall in RETAIN:
        x = north[:, 0]
        piece = north[(x >= a - 0.3) & (x <= b + 0.3)]
        pave = land.of(land.pave)
        y = max(float(v) for v in pave(piece)) + tall
        n = np.array([float(v) for v in pave(piece)])
        line = off(piece, -0.10)
        t3 = np.gradient(line3(line, 0.0), axis=0)
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))] + a
        out = -0.10
        face, rear = off(line, -out), off(line, out)
        rows = np.linspace(0, 1, 4)
        m.grid("wall.block", np.stack([np.c_[face[:, 0], (n - 0.15) * (1 - r) + y * r, face[:, 1]] for r in rows]), np.stack([np.c_[s, (n - 0.15) * (1 - r) + y * r] for r in rows]), line3(face - line, 0).mean(0))
        m.grid("wall.block", np.stack([line3(face, y), line3(rear, y)]), np.stack([np.c_[s, 0 * s], np.c_[s, 0 * s + 0.2]]), (0, 1, 0))
        for e, v in ((0, -1), (-1, 1)):
            t = unit(t3[e]) * v
            q = [np.array([c[0], yy, c[1]]) for c, yy in ((face[e], n[e] - 0.15), (rear[e], n[e] - 0.15), (rear[e], y), (face[e], y))]
            m.quad("wall.block", *q, t, step=0.5)
        for c, d in pieces(line, 3.0): solid.append(barrier(c, d, float(n.min()) - 0.5, y + 1.8, 0.12))
        chain_link(m, line, lambda p, y=y: np.full(len(np.atleast_2d(p)), y - 0.02), 1.75)
    turn = np.array([(-12.6, -27.2), (-8, -28.1), (-3.2, -29.0), (-1.2, -32.0), (2.5, -36.2), (9.0, -39.6), (15.0, -43.6), (21.0, -48.6), (30.0, -53.6), (45.0, -62.6), (60.0, -71.8), (68.0, -76.5)], float)
    turn = turn[np.abs(turn).max(1) < 74]
    chain_link(m, paint.even(turn, 0.5), top, 1.75, solid)
    masonry(m, "wall.white", paint.even(np.array([(20.0, -56.5), (34.0, -64.0), (48.0, -72.6)], float), 1.0), top, 2.3, 0.2, solid, cap="trim", level=True, step=4.0, bite=2.0)
    for x, z in ((-41.0, -12.35), (-15.4, -26.4)):
        y = float(top((x, z - 0.8))[0]) + 1.5
        board(m, "plate", x, y, z, (-0.3, 1.0), 0.6, 0.3)
    # South, east of the house: dark boards behind the pavement with a low wall at their foot, and a guard rail before it all.
    boards(m, off(part(back, (7.0, -6.8), (29.4, 2.6)), -0.16), top, 1.84, "slate", 4, rng, solid)
    masonry(m, "bed.wall", off(part(back, (9.0, -6.5), (20.5, -2.9)), 0.02), top, 0.42, 0.16, step=1.5)
    guard_rail(m, off(part(south, (6.4, -9.7), (26.4, -2.3)), -0.42), top, 1, solid)
    pickets(m, off(part(back, (33.6, 5.7), (43.5, 17.4)), -0.5), top, solid)
    pickets(m, off(part(back, (49.0, 25.8), (60.0, 43.6)), -0.5), top, solid, 1.15)
    # South, to the west: white pillars and iron before the figs, rail before the junipers, a clay-coloured wall, a drive, lying boards, a hedge.
    pillars(m, off(part(back, (-14.2, -1.6), (-20.9, 2.1)), -0.22), top, solid)
    guard_rail(m, off(part(south, (-31.2, 5.1), (-14.8, -3.7)), -0.42), top, 1, solid)
    masonry(m, "wall.clay", paint.even(np.array([(-31.8, 8.0), (-28.2, 15.4)], float), 0.5), top, 0.95, 0.18, solid)
    for x, z in ((-31.8, 8.0), (-39.6, 12.1)): m.box("slate.0", (x, float(top((x, z))[0]) + 0.75, z), (0.16, 1.5, 0.16), 0.5, step=9)
    boards(m, off(part(back, (-49.6, 14.4), (-39.9, 11.9)), -0.25), top, 1.15, "plank", 3, rng, solid, pitch=0.145, post="plank.0", steps=False)
    guard_rail(m, off(part(south, (-61.6, 13.3), (-45.4, 11.3)), -0.42), top, 1, solid)
    guard_rail(m, paint.even(np.array([(23.0, -16.0), (28.6, -12.1), (33.4, -8.2), (38.2, -3.7)], float), 0.5), top, 1, solid)
    # East: the white wall of the corner house, its pillars and iron, and a red kerb.
    corner = paint.curve(P.BACK_EAST)
    masonry(m, "wall.white", part(corner, (40.0, -18.4), (31.0, -33.4)), top, 1.05, 0.18, solid, cap="trim", step=3.0)
    masonry(m, "wall.white", part(corner, (31.4, -35.2), (52.0, -49.1)), top, 1.25, 0.18, solid, cap="trim", step=3.0)
    pillars(m, part(corner, (40.2, -18.1), (46.2, -9.4)), top, solid, low=0.25, high=1.45, every=2.9, wide=0.46, top=1.35)
    red_kerb(m, part(land.east, (44.6, -7.5), (29.4, -32.0)), level, lip)
    red_kerb(m, part(land.north, (19.2, -38.8), (28.0, -46.2)), level, lip)
    red_kerb(m, part(south, (29.0, -0.6), (35.6, 4.6)), level, lip)
    # Smaller things.
    for line, spot in ((land.north, (17.2, -34.4)), (land.east, (29.6, -35.0)), (land.cross_n, (48.4, -5.0)), (land.cross_s, (54.8, 8.4))):
        k = int(np.linalg.norm(line - np.array(spot), axis=1).argmin())
        t, n = unit(line[k + 1] - line[k - 1]), -paint.left(line)[k]
        q = [line[k] + t * u + n * v for u, v in ((-0.75, 0.30), (0.75, 0.30), (0.75, 1.15), (-0.75, 1.15))]
        m.quad("tactile", *(np.array([c[0], float(top(c)[0]) + 0.014, c[1]]) for c in q), (0, 1, 0), step=0.5)
    g = lambda x, z: float(top((x, z))[0])  # noqa: E731
    things.hydrant(m, -61.9, g(-61.9, 17.4), 17.4, "hydrant", "hydrant.cap")
    flat = lambda x, z: float(level((x, z))[0]) + 0.006  # noqa: E731
    for x, z, r in ((-29.0, -4.7, 0.36), (-25.2, -3.6, 0.36), (3.6, -17.6, 0.34), (17.0, -12.0, 0.34), (-46.0, 6.0, 0.36)): things.cover(m, x, z, flat, r, "cover.iron", "cover.ring")
    for x, z, size, body in ((-27.4, 3.45, {}, "bin.brown"), (-28.5, 4.05, {}, "bin.green"), (-29.6, 4.6, {}, "bin.blue"), (60.9, -1.2, {}, "bin.blue"), (62.0, -1.8, {}, "bin.black")):
        y = float(level((x, z))[0])
        side = unit(np.array([-0.48, -0.88]) if x < 0 else np.array([0.5, -0.87]))
        yard.wheeled_bin(m, np.array([x, y, z]), math.atan2(side[0], side[1]), body, **size)
        solid.append(barrier((x - 0.3, z), (x + 0.3, z), y - 0.3, y + 1.08, 0.33))
    axis = paint.even(np.array([(21.2, -16.7), (25.0, -15.1), (29.0, -12.2), (34.0, -7.9), (39.4, -2.9)], float), 1.0)
    for k, c in enumerate(axis):
        for s in ((-0.75, 0.75) if 2 < k < len(axis) - 2 else (0.0,)):
            if rng.random() < (0.55 if s else 1.0):
                q = c + paint.left(axis)[k] * s * rng.uniform(0.7, 1.2) + rng.normal(0, 0.12, 2)
                tuft(m, q[0], g(*q), q[1], rng.uniform(0.45, 1.15) if s else rng.uniform(1.0, 1.25), rng)
    for x, z in ((21.9, -22.7), (26.2, -24.4), (23.6, -26.3)): tuft(m, x, g(x, z), z, rng.uniform(0.8, 1.15), rng)
    for x, z in ((-12.0, -30.0), (19.6, -46.4), (24.6, -50.0), (44.0, -61.0)): tuft(m, x, g(x, z), z, rng.uniform(0.9, 1.3), rng)
    row = off(part(back, (-31.0, 7.5), (-21.6, 2.4)), -0.75)
    for k in range(1, len(row), 3): agave(m, row[k][0], g(*row[k]), row[k][1], rng.uniform(0.45, 0.85), rng)
    for x, z in ((47.6, -12.4), (45.0, -15.8), (42.0, -20.2), (58.8, 7.6), (60.4, 10.0), (62.4, 13.6), (59.6, 12.8)): agave(m, x, g(x, z), z, rng.uniform(0.5, 0.95), rng)
    for (x, z), s in zip(TRUNKS, (1.06, 0.92)):
        fig(m, x, g(x, z), z, s, rng)
        solid.append(barrier((x - 0.2, z), (x + 0.2, z), g(x, z) - 0.4, g(x, z) + 2.5, 0.2))
    return solid


def rows(land, rng):
    """What grows in rows along the street, seen from it: [(kind, x, z, turn, size, height)], and the ground on which the laser's own findings are left out for it."""
    back, off, part = paint.curve(P.BACK_SOUTH), paint.beside, paint.stretch
    out, gone = [], []

    def row(kind, a, b, inward, every, size, tall, jitter=0.15):
        line = off(part(back, a, b), -inward)
        for c in paint.even(line, every):
            q = c + rng.normal(0, jitter, 2)
            s = float(rng.uniform(*size))
            out.append((kind, float(q[0]), float(q[1]), float(rng.uniform(0, 6.28)), s, tall * s))
        gone.append(LineString(line).buffer(inward + 0.9))
    row("column", (-14.4, -1.4), (-20.8, 2.0), 1.15, 1.1, (0.88, 1.05), 6.0, 0.08)
    row("juniper", (-22.0, 2.6), (-30.6, 7.3), 3.5, 1.9, (0.86, 1.12), 5.0, 0.25)
    row("garden", (-50.4, 14.5), (-58.6, 15.5), 0.9, 1.15, (0.75, 1.0), 2.2, 0.1)
    out.extend((("ficus", *TRUNKS[0], 0.6, 1.06, 7.4), ("ficus", *TRUNKS[1], 2.4, 0.92, 6.4)))
    east = [(44.6, -14.0), (42.6, -17.4), (46.9, -10.9)]
    for x, z in east: out.append(("olive", x, z, x, 0.26, 0.7))
    for x, z, s in ((34.4, -32.4, 0.9), (36.8, -31.0, 0.8), (36.4, -37.6, 0.95), (39.6, -39.4, 1.0), (43.0, -41.6, 0.9)): out.append(("garden" if s > 0.85 else "rust", x, z, x, s * 1.15, 2.3 * s))
    return out, shapely.unary_union(gone)


def kind_of(x, z, h, dry, green, rng):
    """Which plant stands for a crown that the laser saw: by where it is, how high, and what colour the photograph of 2024 has there."""
    if z < -20 and x < 14 or z < -44 and x < 60:
        if dry and h < 4: return "rust"
        if h > 3.3: return "juniper" if (z < -44 or rng.random() < 0.3) and not green else "mound"
        if h > 1.5: return "olive" if green else ("mound" if h > 2.6 else "scrub")
        return "scrub" if rng.random() < 0.8 else "olive"
    if x > 47 and -27 < z < -4 and h > 3.2: return "lime"
    if h > 3.2: return ("juniper" if not green and rng.random() < 0.25 else "gum")
    return "garden" if green or rng.random() < 0.6 else "olive"


OWN = dict(ficus=(7.0, 5.1), mound=(4.4, 3.6), olive=(2.6, 1.9), scrub=(1.5, 1.25), rust=(2.4, 1.9), juniper=(5.0, 2.3), column=(6.0, 1.05), lime=(6.4, 4.2), gum=(5.0, 3.3), garden=(2.2, 1.5))


# ---------- houses ----------

def houses(survey, ground):
    """The houses round the bend under the roofs that the laser saw (survey/roofs.json, by roofs.py). Returns what they are drawn into and what each told."""
    d, told = builder.Drawn(), []
    for h in json.load(open(survey / "roofs.json")):
        if h["id"] not in AROUND or h["true"] < 0.6: continue
        said = dict(AROUND[h["id"]])
        c, s = math.cos(h["yaw"]), math.sin(h["yaw"])
        turn = np.array([[c, -s], [s, c]])
        way = unit(np.array(said.pop("to"), float) - h["at"])
        front = int(np.argmax([turn @ np.array(builder.OUT[k])[[0, 2]] @ way for k in range(4)]))
        house = {**h, "roofs": [{"shape": Polygon(r["shape"][0], r["shape"][1:]).buffer(0), "plane": [*r["plane"][:2], r["plane"][2] - P.FLOOR]} for r in h["roofs"]], "stacks": []}
        look = dict(front=front, roof=("shingle", SHINGLE), trim=(0.70, 0.70, 0.67), flat=("gravel", (0.42, 0.41, 0.38)), overhang=0.45, seed=h["id"] * 7 + 3, room=6.0, stacks=[[*q[:4], q[4] - P.FLOOR] for q in h["stacks"]], eaves=True)
        look.update(said)
        got = builder.draw(d, house, ground, look)
        if got: told.append(got)
    return d, told


def looks():
    """Colours (linear) of what is plain here, by finish."""
    f = {
        "rail.zinc": ((0.40, 0.41, 0.41), 0.42), "rail.back": ((0.36, 0.365, 0.365), 0.5), "rail.post": ((0.33, 0.315, 0.275), 0.9), "fence.steel": ((0.36, 0.37, 0.37), 0.5),
        "slate.0": ((0.043, 0.052, 0.068), 0.62), "slate.1": ((0.050, 0.061, 0.080), 0.66), "slate.2": ((0.037, 0.045, 0.058), 0.6), "slate.3": ((0.058, 0.069, 0.088), 0.7), "slate.post": ((0.028, 0.034, 0.045), 0.7),
        "plank.0": ((0.24, 0.115, 0.050), 0.7), "plank.1": ((0.29, 0.145, 0.066), 0.7), "plank.2": ((0.20, 0.095, 0.043), 0.7), "picket": ((0.66, 0.66, 0.63), 0.6),
        "sign.back": ((0.20, 0.205, 0.21), 0.5), "sign.post": ((0.22, 0.225, 0.225), 0.5), "stop.red": ((0.43, 0.012, 0.016), 0.45), "stop.white": ((0.75, 0.75, 0.73), 0.45), "stop.back": ((0.33, 0.335, 0.34), 0.5),
        "tank.steel": ((0.035, 0.085, 0.068), 0.6), "tank.drum": ((0.050, 0.075, 0.060), 0.8), "tank.rim": ((0.40, 0.17, 0.085), 0.85),
        "fig.bark": ((0.245, 0.225, 0.185), 0.95), "kerb.red": ((0.215, 0.048, 0.042), 0.9), "tactile": ((0.36, 0.215, 0.03), 0.85), "hydrant": ((0.58, 0.36, 0.03), 0.5), "hydrant.cap": ((0.60, 0.40, 0.05), 0.5),
        "cover.iron": ((0.055, 0.053, 0.050), 0.7), "cover.ring": ((0.11, 0.105, 0.095), 0.9), "bin.brown": ((0.085, 0.052, 0.034), 0.55),
        "grass.blade.0": ((0.165, 0.145, 0.062), 0.9), "grass.blade.1": ((0.125, 0.128, 0.050), 0.9), "grass.blade.2": ((0.215, 0.175, 0.085), 0.9), "grass.ear.0": ((0.17, 0.13, 0.075), 0.9), "grass.ear.1": ((0.15, 0.12, 0.07), 0.9),
        "grass.ear.2": ((0.22, 0.17, 0.09), 0.9), "grass.plume": ((0.175, 0.132, 0.098), 0.95), "grass.agave.0": ((0.145, 0.20, 0.145), 0.6), "grass.agave.1": ((0.185, 0.24, 0.175), 0.6),
    }  # fmt: skip
    out = {k: dict(rgb=c, rough=r) for k, (c, r) in f.items()}
    out["link"] = dict(rgb=(0.37, 0.38, 0.38), rough=0.5)
    out["wall.white"] = dict(rgb=(0.52, 0.515, 0.485), rough=0.92, map="stucco", relief="stucco_n", metres=1.6)
    out["wall.clay"] = dict(rgb=(0.40, 0.235, 0.18), rough=0.92, map="stucco", relief="stucco_n", metres=1.6)
    out["wall.block"] = dict(rgb=(0.385, 0.315, 0.245), rough=0.93, map="blocks", relief="blocks_n", metres=3.2)
    return out


# ---------- the road ----------

SEAM = [(-34, 6.6), (-30, 1.6), (-22, -4.6), (-14, -9.4), (-5, -12.7), (3, -14.5), (8.5, -17.6), (12.5, -24.0), (17.0, -33.0)]      # east and south of it the road was laid anew
TRENCH = [(-76, 1.4), (-58, 2.3), (-46, 1.0), (-36, -2.9), (-27, -7.9), (-14, -14.6), (15.2, -29.6)]                                 # opened and closed again, a good lane's half in breadth


def road(gx, gz, noise, north, rng):
    """What is laid on the road: its colour (linear, n x n x 3) and how dark cracks and tar lie on it. Seen from the street and on the aerial photograph; each crack is invented."""
    import cv2
    from scipy.spatial import cKDTree
    n = gx.shape[0]
    pix = gx[0, 1] - gx[0, 0]
    at = lambda q: np.round((np.asarray(q, float) - gx[0, 0]) / pix * 16).astype("i4")  # noqa: E731

    def fill(ring):
        a = np.zeros((n, n), "u1")
        cv2.fillPoly(a, [at(ring)], 255, cv2.LINE_AA, 4)
        return a.astype("f4") / 255

    def draw(line, wide):
        a = np.zeros((n, n), "u1")
        cv2.polylines(a, [at(line)], False, 255, max(1, round(wide / pix)), cv2.LINE_AA, 4)
        return a.astype("f4") / 255
    fresh = fill([*SEAM, (17, -76), (76, -76), (76, 76), (-20, 76), (-34, 30)])
    west = 1 / (1 + np.exp(np.clip((gx + 47 + 0.3 * noise(6, 31)) * 6, -40, 40)))     # the newer surface of the corner at the west
    trench = draw(paint.curve(TRENCH), 1.75)
    lane = np.clip((6.2 - north) / 0.5, 0, 1) * (1 - fresh)
    old, new, cut = np.array([0.168, 0.166, 0.158]), np.array([0.094, 0.097, 0.099]), np.array([0.080, 0.083, 0.086])
    middle = np.array([0.128, 0.128, 0.124])
    c = np.broadcast_to(old, (n, n, 3)).astype("f4").copy()
    for mask, tone in ((lane, middle), (fresh, new), (west, new), (trench, cut)): c = c * (1 - mask[..., None]) + tone.astype("f4") * mask[..., None]
    # Squares where somebody dug.
    for x, z, a, b, t, tone in ((-31.0, -1.0, 3.6, 1.7, -0.55, 0.075), (-38.6, 4.4, 2.4, 2.0, -0.3, 0.085), (-9.0, -21.0, 4.2, 1.2, 0.28, 0.095), (33.0, -12.0, 2.6, 1.6, 0.6, 0.075), (48.0, 2.0, 3.0, 1.4, 1.0, 0.078), (30.0, -37.0, 2.2, 1.6, -0.6, 0.085), (-20.5, -14.2, 1.6, 1.3, 0.5, 0.09)):
        q = np.array([(-a / 2, -b / 2), (a / 2, -b / 2), (a / 2, b / 2), (-a / 2, b / 2)]) @ np.array([[math.cos(t), math.sin(t)], [-math.sin(t), math.cos(t)]]) + (x, z)
        k = fill(q)[..., None]
        c = c * (1 - k) + tone * k
    worn = np.clip(1 - fresh - trench - west, 0, 1)
    c *= (1 + 0.055 * noise(14, 32) + 0.045 * noise(1.1, 33) * (0.5 + 1.3 * worn) + 0.05 * noise(4, 34) * worn)[..., None]
    # Crazing: the old surface has broken into plates, here more, there less.
    seeds = rng.uniform((-48, -30), (16, 12), (3600, 2))
    near = np.nonzero((worn > 0.5) & (gx > -49) & (gx < 17) & (gz > -31) & (gz < 13))
    d, _ = cKDTree(seeds).query(np.c_[gx[near] + 0.10 * noise(2, 35)[near], gz[near] + 0.10 * noise(2, 36)[near]], 2)
    craze = np.zeros((n, n), "f4")
    much = np.clip(noise(22, 37) * 0.8 + 0.25, 0, 1)
    craze[near] = np.clip(1.25 - (d[:, 1] - d[:, 0]) / (0.55 * pix), 0, 1) * much[near]
    crack = 0.55 * craze
    for line, much in ((SEAM, 0.5), (np.array(TRENCH) + (0.0, 0.0), 0.0)):
        if much: crack = np.maximum(crack, draw(paint.curve(line), 0.07) * much)
    for s in (-0.88, 0.88): crack = np.maximum(crack, draw(paint.beside(paint.curve(TRENCH), s), 0.05) * 0.5)
    for _ in range(34):
        p, a = np.array([rng.uniform(-45, 62), rng.uniform(-34, 30)]), rng.uniform(0, 6.28)
        line = [p.copy()]
        for _ in range(int(rng.integers(8, 30))):
            a += rng.normal(0, 0.28)
            p = p + 0.4 * np.array([math.cos(a), math.sin(a)])
            line.append(p.copy())
        crack = np.maximum(crack, draw(line, 0.04) * 0.55 * (1 - 0.75 * fresh))
    # Tyres on the way round the corner.
    for k in range(16):
        q = paint.curve(np.array([(-12 + rng.uniform(-3, 3), -12.5), (4, -14.5), (16, -12.0), (28, -4.5), (38, 4.0), (46, 13.0)]) + rng.normal(0, 0.9, (1, 2)) + rng.normal(0, 0.35, (6, 2)))
        a, b = sorted(rng.uniform(0, 1, 2))
        q = q[int(a * len(q)):max(int(b * len(q)), int(a * len(q)) + 4)]
        for s in (-0.78, 0.78): crack = np.maximum(crack, nd_soft(draw(paint.beside(q, s), 0.16)) * 0.20)
    return c, crack


def nd_soft(a):
    from scipy import ndimage as nd
    return nd.gaussian_filter(a, 1.0)

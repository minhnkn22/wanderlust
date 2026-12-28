"""Things that stand beside a kerb in the cities of the American West: posts of a cycle lane, wooden poles with their wires, lamps,
hydrants, parking meters, and what lies in the road itself: iron covers, mended strips, paint on a kerb, a driveway over it."""

import numpy as np

from .mesh import unit


def flex_post(mesh, x, y, z, height=0.91, lean=(0.0, 0.0), body="post.white", band="post.band", foot="post.foot", k=8):
    """A white plastic post that gives way: 91 cm, 7 cm across, two bands that throw light back, a black foot. ``lean`` in metres at its top: most have been hit."""
    top = np.array([x + lean[0], y + height, z + lean[1]])
    low = np.array([x, y, z], float)

    def at(h):
        return low + (top - low) * h / height

    mesh.lathe(foot, x, z, [(0.105, y), (0.1, y + 0.022), (0.05, y + 0.045)], k)
    mesh.tube(body, [at(0.02), at(height * 0.5), at(height - 0.015), at(height)], [0.037, 0.036, 0.036, 0.028], k, ends=True)
    for h in (0.62, 0.76):
        mesh.tube(band, [at(h * height), at(h * height + 0.075)], 0.0385, k)


def pole(mesh, x, y, z, tall, arm=(1.0, 0.0), arms=(), wood="pole.wood", iron="pole.iron", glass="pole.glass", k=10):
    """A wooden pole with cross-arms. ``arms`` holds (height, length). Returns, for each arm, the places where its wires sit."""
    mesh.tube(wood, [[x, y - 0.1, z], [x, y + tall * 0.5, z], [x, y + tall, z]], [0.175, 0.15, 0.12], k, ends=True)
    d = np.array([arm[0], 0, arm[1]]) / np.hypot(*arm)
    across = np.array([-d[2], 0, d[0]])
    out, yaw = [], np.arctan2(-d[2], d[0])
    for high, long in arms:
        c = np.array([x, y + high, z]) + across * 0.17
        mesh.box(wood, c, (long, 0.115, 0.09), yaw, step=9)
        for e in (-1, 1):
            mesh.tube(iron, [c + d * e * long * 0.3 - across * 0.05 + [0, -0.04, 0], np.array([x, y + high - 0.62, z]) + across * 0.15], 0.012, 4)
        seats = []
        for f in np.linspace(-0.46, 0.46, 4 if long > 2 else 2):
            p = c + d * f * long
            mesh.lathe(glass, p[0], p[2], [(0.02, p[1] + 0.05), (0.045, p[1] + 0.09), (0.05, p[1] + 0.13), (0.028, p[1] + 0.17), (0, p[1] + 0.175)], 6)
            seats.append(p + [0, 0.17, 0])
        out.append(seats)
    return out


def drum(mesh, x, y, z, high, side, finish="pole.drum", k=14):
    """A transformer that hangs on a pole, ``side`` (x, z) says on which side."""
    d = np.array(side, float) / np.hypot(*side)
    cx, cz = x + d[0] * 0.46, z + d[1] * 0.46
    mesh.lathe(finish, cx, cz, [(0.0, y + high - 0.5), (0.24, y + high - 0.48), (0.25, y + high + 0.42), (0.22, y + high + 0.5), (0, y + high + 0.55)], k)


def wire(mesh, a, b, sag=0.025, r=0.011, finish="wire", n=14):
    """A wire between two points. ``sag`` is its share of the span."""
    a, b, t = np.asarray(a, float), np.asarray(b, float), np.linspace(0, 1, n)[:, None]
    p = a + (b - a) * t
    p[:, 1] -= (4 * t * (1 - t))[:, 0] * sag * np.linalg.norm(b - a)
    mesh.tube(finish, p, r, 3)


def street_lamp(mesh, x, y, z, tall, to, steel="lamp.steel", glass="lamp.glass"):
    """A steel mast with an arm and a flat lamp head over the road at ``to`` (x, z). Returns the place of its light."""
    reach = np.array([to[0] - x, 0, to[1] - z])
    way = unit(reach)
    top = np.array([x, y + tall, z])
    mesh.lathe("post.foot", x, z, [(0.2, y), (0.2, y + 0.1), (0.13, y + 0.16)], 10)
    mesh.tube(steel, [[x, y, z], [x, y + tall * 0.5, z], top], [0.1, 0.08, 0.06], 10)
    t = np.linspace(0, 1, 7)
    mesh.tube(steel, [top + reach * v + [0, -0.35 + 0.35 * np.sin(v * np.pi / 2) * 1.6, 0] for v in t], 0.03, 6)
    head = top + reach + way * 0.25 + [0, 0.18, 0]
    mesh.box(steel, head, (0.68, 0.1, 0.3), np.arctan2(-way[2], way[0]), step=9)
    mesh.box(glass, head - [0, 0.056, 0], (0.46, 0.012, 0.24), np.arctan2(-way[2], way[0]), sides="yxXzZ", step=9)
    return head - np.array([0, 0.1, 0])


def strip(mesh, finish, a, b, wide, height, lift=0.006, every=2.0, side=0.0):
    """A band of paint or mended road from a to b (x, z), ``wide`` metres across, laid on the ground that ``height(x, z)`` gives,
    ``lift`` over it. ``side`` moves it across its own line: -0.5 lays it wholly to the left of a-b on a map (x east, z south)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    long = float(np.linalg.norm(b - a))
    if long < 1e-3: return
    way = (b - a) / long
    across = np.array([-way[1], way[0]])
    n = max(1, round(long / every))
    rows = []
    for i in range(n + 1):
        c = a + way * long * i / n
        rows.append([[q[0], height(q[0], q[1]) + lift, q[1]] for q in (c + across * wide * (side - 0.5), c + across * wide * (side + 0.5))])
    p = np.array(rows)
    s = np.linspace(0, long, n + 1)
    mesh.grid(finish, p, np.stack([np.repeat(s[:, None], 2, 1), np.tile([0.0, wide], (n + 1, 1))], -1), (0, 1, 0))


def cover(mesh, x, z, height, r=0.33, iron="cover.iron", ring="cover.ring", k=20):
    """A round iron cover in a road, in its ring, flush with the ground that ``height(x, z)`` gives."""
    y = height(x, z)
    # The road slopes: the cover lies in it.
    dx, dz = (height(x + 0.3, z) - height(x - 0.3, z)) / 0.6, (height(x, z + 0.3) - height(x, z - 0.3)) / 0.6
    a = np.linspace(0, 2 * np.pi, k + 1)[:-1]
    for finish, r0, r1, up in ((ring, r * 1.14, r, 0.004), (iron, r, 0.0, 0.007)):
        outer = np.stack([x + r0 * np.cos(a), np.zeros(k), z + r0 * np.sin(a)], 1)
        inner = np.stack([x + r1 * np.cos(a), np.zeros(k), z + r1 * np.sin(a)], 1)
        for q in (outer, inner): q[:, 1] = y + (q[:, 0] - x) * dx + (q[:, 2] - z) * dz + up
        p = np.r_[outer, inner]
        i = np.arange(k)
        j = (i + 1) % k
        mesh.add(finish, p, np.tile([-dx, 1.0, -dz], (len(p), 1)), p[:, [0, 2]] - [x, z], np.r_[np.c_[i, j, j + k], np.c_[i, j + k, i + k]])


def lid(mesh, x, z, height, size=(0.6, 0.4), yaw=0.0, finish="cover.lid"):
    """A flat lid of a box in the pavement: a water meter, a pull box of the lamps."""
    c, s = np.cos(yaw), np.sin(yaw)
    q = [np.array([x + c * u - s * v, z + s * u + c * v]) for u, v in ((-size[0] / 2, -size[1] / 2), (size[0] / 2, -size[1] / 2), (size[0] / 2, size[1] / 2), (-size[0] / 2, size[1] / 2))]
    mesh.quad(finish, *[(p[0], height(p[0], p[1]) + 0.006, p[1]) for p in q], (0, 1, 0), step=9)


def apron(mesh, a, b, height, kerb=0.13, deep=0.9, wing=0.6, finish="apron"):
    """A driveway over a kerb between a and b (x, z), which lie on the kerb's line, the pavement to the left of a-b on a map (x east, z south): a ramp from the
    road's edge up to the pavement, ``deep`` metres into it, with a wing at each end that leads the kerb down."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    way = (b - a) / np.linalg.norm(b - a)
    into = np.array([way[1], -way[0]])               # from the road into the pavement

    def at(p, up): return [p[0], height(p[0], p[1]) + up, p[1]]

    low_a, low_b, top_a, top_b = at(a - into * 0.02, 0.012), at(b - into * 0.02, 0.012), at(a + into * deep, kerb + 0.008), at(b + into * deep, kerb + 0.008)
    mesh.quad(finish, low_a, low_b, top_b, top_a, (0, 1, 0), step=9)
    for end, out in ((a, -way), (b, way)):
        far = end + out * wing
        mesh.add(finish, [at(end - into * 0.02, 0.012), at(end + into * deep, kerb + 0.008), at(far + into * 0.01, kerb + 0.008)], [(0, 1, 0)] * 3, [(0, 0), (deep, 0), (0, wing)], [[0, 1, 2]])


def hydrant(mesh, x, y, z, body="hydrant.body", cap="hydrant.cap", k=10):
    """A fire hydrant of the low-pressure kind: a barrel with a domed top and a mouth on each side, 75 cm high."""
    mesh.lathe(body, x, z, [(0.16, y), (0.16, y + 0.04), (0.11, y + 0.07), (0.11, y + 0.5), (0.135, y + 0.52), (0.135, y + 0.58)], k)
    mesh.lathe(cap, x, z, [(0.135, y + 0.58), (0.12, y + 0.66), (0.07, y + 0.72), (0.03, y + 0.75), (0.03, y + 0.79), (0.0, y + 0.79)], k)
    for way in ((1, 0), (-1, 0), (0, 1)):
        d = np.array([way[0], 0, way[1]], float)
        mesh.tube(cap, [np.array([x, y + 0.42, z]) + d * 0.1, np.array([x, y + 0.42, z]) + d * 0.2], [0.055, 0.06], k=8, ends=True)


def parking_meter(mesh, x, y, z, yaw=0.0, post="meter.post", head="meter.head"):
    """A post with a meter's head, 1.3 m: one for each stall along a kerb."""
    mesh.tube(post, [[x, y, z], [x, y + 1.05, z]], 0.027, k=6)
    mesh.box(head, (x, y + 1.19, z), (0.16, 0.3, 0.1), yaw, step=9)
    mesh.box("meter.face", (x + 0.052 * np.sin(yaw), y + 1.22, z + 0.052 * np.cos(yaw)), (0.11, 0.1, 0.004), yaw, sides="Z", step=9)


def sign(mesh, x, y, z, yaw=0.0, tall=2.6, plate=(0.3, 0.45), post="meter.post", face="sign.face"):
    """A thin post with a plate that tells who may stop here. What it says is the game's to write."""
    mesh.tube(post, [[x, y, z], [x, y + tall, z]], 0.024, k=5)
    mesh.box(face, (x + 0.03 * np.sin(yaw), y + tall - plate[1] / 2 - 0.05, z + 0.03 * np.cos(yaw)), (plate[0], plate[1], 0.004), yaw, sides="zZ", step=9)


# The strokes of the letters of a road sign, on a field of 4 by 6: streets/letters.json has them for paint, these are the four of one word.
STOP = {"S": [(3.9, 5.2, 3.0, 6), (3.0, 6, 1.0, 6), (1.0, 6, 0.1, 5.1), (0.1, 5.1, 0.1, 4.0), (0.1, 4.0, 1.0, 3.2), (1.0, 3.2, 3.0, 2.8), (3.0, 2.8, 3.9, 2.0), (3.9, 2.0, 3.9, 0.9), (3.9, 0.9, 3.0, 0), (3.0, 0, 1.0, 0), (1.0, 0, 0.1, 0.8)],
        "T": [(0, 6, 4, 6), (2, 0, 2, 6)],
        "O": [(1, 0, 3, 0), (3, 0, 4, 1), (4, 1, 4, 5), (4, 5, 3, 6), (3, 6, 1, 6), (1, 6, 0, 5), (0, 5, 0, 1), (0, 1, 1, 0)],
        "P": [(0, 0, 0, 6), (0, 6, 3, 6), (3, 6, 4, 5.2), (4, 5.2, 4, 3.8), (4, 3.8, 3, 3), (3, 3, 0, 3)]}


def _facing(x, y, z, to):
    """Places on an upright board that looks towards `to` (x, z): right, up and out of it, as somebody sees it who stands before it."""
    out = unit(np.array([to[0], 0.0, to[1]], float))
    right = np.cross([0.0, 1.0, 0.0], out)
    return lambda r, u, o=0.0: np.array([x, y, z]) + right * r + np.array([0.0, u, 0.0]) + out * o, out


def _board(mesh, finish, at, out, ring, off):
    """A flat face by its ring of (right, up), counted against the clock as one sees it."""
    p = np.array([at(r, u, off) for r, u in ring])
    mesh.add(finish, p, np.tile(out, (len(p), 1)), np.asarray(ring, float), [[0, i, i + 1] for i in range(1, len(p) - 1)])


def stop_sign(mesh, x, y, z, to, across=0.762, low=2.13, post="meter.post", red="stop.red", white="stop.white", back="stop.back"):
    """The octagon of the American manual (MUTCD R1-1, 30 inches, 7 feet over the pavement) that looks towards ``to``. The same nearly everywhere."""
    middle = y + low + across / 2
    at, out = _facing(x, middle, z, to)
    mesh.tube(post, [[x, y - 0.1, z], [x, middle + across * 0.42, z]], 0.026, 5, ends=True)
    a = np.pi / 8 + np.arange(8) * np.pi / 4
    ring = np.c_[np.cos(a), np.sin(a)] / np.cos(np.pi / 8) * across / 2
    _board(mesh, white, at, out, ring, 0.034)
    _board(mesh, red, at, out, ring * (1 - 0.04 / across * 1.3), 0.037)
    _board(mesh, back, lambda r, u, o: at(-r, u, o), -out, ring, 0.031 - 0.004)
    # Letters a third as high as the sign, in strokes a sixth of that.
    high = across / 3
    wide, thin, gap = high * 0.56, high * 0.17, high * 0.17
    left = -(4 * wide + 3 * gap) / 2
    for k, name in enumerate("STOP"):
        for x0, y0, x1, y1 in STOP[name]:
            a, b = (np.array([left + k * (wide + gap) + thin / 2 + u / 4 * (wide - thin), -high / 2 + thin / 2 + v / 6 * (high - thin)]) for u, v in ((x0, y0), (x1, y1)))
            d = (b - a) / max(np.hypot(*(b - a)), 1e-9) * thin / 2
            n = np.array([-d[1], d[0]])
            _board(mesh, white, at, out, [a - d - n, b + d - n, b + d + n, a - d + n], 0.040)


def bus_stop(mesh, x, y, z, to, canopy=False, bench=False, post="bus.post", plate="bus.plate", roof="bus.roof", seat="bus.seat"):
    """A post with a plain plate where a bus stops, ``to`` the road. With ``canopy`` two round roofs on posts of their own stand behind it, and round seats below, as a city by the sea has them.
    Returns the feet of its posts as (x, z, how thick)."""
    at, out = _facing(x, y, z, to)
    side = np.cross([0.0, 1.0, 0.0], out)
    mesh.tube(post, [[x, y - 0.1, z], [x, y + 3.0, z]], 0.035, 6, ends=True)
    c = at(0.0, 2.62) + out * 0.26
    for way in (1, -1):
        turned, look = _facing(*c, (side[0] * way, side[2] * way))
        _board(mesh, plate, turned, look, [(-0.22, -0.3), (0.22, -0.3), (0.22, 0.3), (-0.22, 0.3)], 0.006)
    feet = [(x, z, 0.07)]
    if canopy:
        for along, back, r, high in ((-1.1, -1.5, 1.05, 2.75), (0.9, -1.9, 0.85, 3.05)):
            f = at(along, 0.0, back)
            mesh.tube(post, [f - [0, 0.1, 0], f + [0, high, 0]], 0.05, 8)
            mesh.lathe(roof, f[0], f[2], [(r, y + high), (r, y + high + 0.05), (0, y + high + 0.09)], 20)
            mesh.lathe(roof, f[0], f[2], [(0, y + high - 0.004), (r, y + high)], 20)
            feet.append((f[0], f[2], 0.1))
    if bench:
        for along in (-1.7, -1.1, -0.5):
            f = at(along, 0.0, -1.05)
            mesh.tube(post, [f, f + [0, 0.42, 0]], 0.04, 6)
            mesh.lathe(seat, f[0], f[2], [(0.2, y + 0.42), (0.21, y + 0.47), (0, y + 0.475)], 14)
            feet.append((f[0], f[2], 0.3))
    return feet


def bin_(mesh, x, y, z, body="bin.body", rim="bin.rim", k=14):
    """A round litter bin with a domed lid, 1.1 m."""
    mesh.lathe(body, x, z, [(0.26, y), (0.28, y + 0.03), (0.29, y + 0.82)], k)
    mesh.lathe(rim, x, z, [(0.31, y + 0.8), (0.31, y + 0.88), (0.27, y + 0.98), (0.11, y + 1.08), (0.11, y + 1.0)], k)

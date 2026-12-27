"""Things that stand beside a kerb in the cities of the American West: posts of a cycle lane, wooden poles with their wires, lamps."""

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

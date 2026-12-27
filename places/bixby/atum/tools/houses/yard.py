"""What hangs on a plain house and stands beside it, for plain.py's houses. Without these a drawn house looks like a model of one.

Every thing stands at ``at`` (x, y, z), its back to a wall and its face along the +z of a frame turned by ``yaw`` about y. Sizes are those of the
common American kinds: wheeled bins of 64 and 95 gallons, round electric meters, 2 by 3 inch downspouts.
"""

import numpy as np


class Frame:
    def __init__(self, at, yaw=0.0):
        c, s = np.cos(yaw), np.sin(yaw)
        self.turn, self.at, self.yaw = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), np.asarray(at, float), yaw

    def __call__(self, *p):
        return self.at + self.turn @ np.array(p, float)

    def box(self, m, finish, p, size, step=9):
        m.box(finish, self(*p), size, self.yaw, step=step)


def wheeled_bin(m, at, yaw=0.0, body="bin", high=1.08, wide=0.62, deep=0.70, wheel="bin.wheel"):
    """A bin on two wheels: narrower at its foot, a lid that hangs over, a bar at its back."""
    f = Frame(at, yaw)
    rim, foot = high - 0.09, 0.06

    def ring(y, share):
        x, z = wide / 2 * share, deep / 2 * share
        return [(-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)]

    low, top = ring(foot, 0.8), ring(rim, 0.97)
    for i in range(4):
        j = (i + 1) % 4
        out = np.array([(0, 0, 1), (1, 0, 0), (0, 0, -1), (-1, 0, 0)][i], float)
        m.quad(body, f(*low[i]), f(*low[j]), f(*top[j]), f(*top[i]), f.turn @ out, step=0.4)
    f.box(m, body, (0, rim - 0.03, 0), (wide * 1.02, 0.05, deep * 1.02))
    lid = [(-wide * 0.52, rim, deep * 0.53), (wide * 0.52, rim, deep * 0.53), (wide * 0.52, rim, -deep * 0.5), (-wide * 0.52, rim, -deep * 0.5)]
    up = [(x * 0.93, y + (0.045 if z > 0 else 0.095), z * 0.94) for x, y, z in lid]
    for i in range(4):
        j = (i + 1) % 4
        out = np.array([(0, 0.4, 1), (1, 0.4, 0), (0, 0.4, -1), (-1, 0.4, 0)][i], float)
        m.quad(body, f(*lid[i]), f(*lid[j]), f(*up[j]), f(*up[i]), f.turn @ out, step=9)
    m.quad(body, *(f(*p) for p in up), (0, 1, 0), step=9)
    m.tube(body, [f(-wide * 0.4, rim + 0.01, -deep * 0.58), f(wide * 0.4, rim + 0.01, -deep * 0.58)], 0.016, 6)
    for e in (-1, 1):
        x = e * wide * 0.44
        m.tube(wheel, [f(x - 0.03, 0.125, -deep * 0.42), f(x + 0.03, 0.125, -deep * 0.42)], 0.125, 14, ends=True)


def gable_vent(m, at, yaw=0.0, wide=0.5, high=0.36, trim="trim", dark="garage.gap"):
    """A louvred opening under a roof's ridge."""
    f = Frame(at, yaw)
    f.box(m, dark, (0, 0, 0.004), (wide, high, 0.008))
    for x in (-wide / 2, wide / 2):
        f.box(m, trim, (x, 0, 0.015), (0.045, high + 0.09, 0.03))
    for y in (-high / 2, high / 2):
        f.box(m, trim, (0, y, 0.015), (wide, 0.045, 0.03))
    n = max(int(high / 0.055), 3)
    for k in range(n):
        y = -high / 2 + (k + 0.5) * high / n
        a, b = (f(x, y - 0.018, 0.026) for x in (-wide / 2, wide / 2))
        c, d = (f(x, y + 0.018, 0.006) for x in (wide / 2, -wide / 2))
        m.quad(trim, a, b, c, d, f.turn @ np.array([0, 0.5, 1.0]), step=9)


def downspout(m, at, high, yaw=0.0, finish="trim", reach=0.45):
    """From the gutter under the eaves, ``reach`` metres out, back to the wall and down to a shoe over the ground."""
    f = Frame(at, yaw)
    m.tube(finish, [f(0, high, reach), f(0, high - 0.08, reach), f(0, high - 0.32, 0.05), f(0, high - 0.42, 0.045)], 0.034, 6)
    f.box(m, finish, (0, (high - 0.4 + 0.16) / 2, 0.035), (0.075, high - 0.4 - 0.16, 0.055), step=0.6)
    m.tube(finish, [f(0, 0.2, 0.04), f(0, 0.1, 0.07), f(0, 0.05, 0.24)], 0.034, 6)
    for y in (0.7, high - 0.7):
        f.box(m, finish, (0, y, 0.036), (0.12, 0.03, 0.06))


def gutter(m, a, b, high, finish="trim"):
    """A trough along eaves from a to b (x, z), its back against their board."""
    a, b = np.array([a[0], high, a[1]], float), np.array([b[0], high, b[1]], float)
    way = (b - a) / np.linalg.norm(b - a)
    m.box(finish, (a + b) / 2, (np.linalg.norm(b - a), 0.095, 0.1), np.arctan2(-way[2], way[0]), step=1.0)


def meter(m, at, yaw=0.0, box="metal.steel", glass="pane.dark", up=1.5):
    """An electric meter with its cabinet, and the pipe that brings the wires down from the roof."""
    f = Frame(at, yaw)
    f.box(m, box, (0, 0, 0.055), (0.32, 0.72, 0.11))
    f.box(m, box, (0, -0.2, 0.114), (0.27, 0.28, 0.01))
    m.tube(box, [f(0, 0.17, 0.11), f(0, 0.17, 0.145)], 0.092, 16, ends=True)
    m.tube(glass, [f(0, 0.17, 0.145), f(0, 0.17, 0.2)], [0.08, 0.07], 16, ends=True)
    m.tube(box, [f(0, 0.36, 0.05), f(0, 0.36 + up, 0.05)], 0.026, 7)


def lantern(m, at, yaw=0.0, body="lantern", glass="lantern.glass"):
    """A small wall lamp beside a door: four panes in a dark frame. Returns the place of its light."""
    f = Frame(at, yaw)
    f.box(m, body, (0, 0.02, 0.012), (0.11, 0.2, 0.024))
    m.tube(body, [f(0, 0.08, 0.02), f(0, 0.13, 0.07), f(0, 0.12, 0.11)], 0.009, 5)
    f.box(m, glass, (0, -0.02, 0.11), (0.1, 0.17, 0.1))
    f.box(m, body, (0, 0.075, 0.11), (0.14, 0.02, 0.14))
    f.box(m, body, (0, 0.098, 0.11), (0.08, 0.026, 0.08))
    f.box(m, body, (0, -0.112, 0.11), (0.12, 0.018, 0.12))
    for x in (-0.052, 0.052):
        for z in (0.058, 0.162):
            f.box(m, body, (x, -0.02, z), (0.012, 0.18, 0.012))
    return f(0, 0, 0.3)

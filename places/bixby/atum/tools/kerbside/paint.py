"""Paint on a road: lines, dashes, hatched buffers, arrows, a cyclist. All lie on ``height(points)``, a few millimetres up.

A line is an array of (x, z), z to the south on a map with x to the east. Its left is the left of whoever walks along it.
"""

import numpy as np
from scipy.interpolate import PchipInterpolator

LIFT = 0.006


def curve(points, step=0.5):
    """A smooth way through traced points, resampled evenly."""
    p = np.array(points, float)
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    fine = np.linspace(0, t[-1], max(2, int(t[-1] / 0.1)))
    q = np.stack([PchipInterpolator(t, p[:, k])(fine) for k in (0, 1)], -1)
    return even(q, step)


def even(q, step):
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    at = np.linspace(0, s[-1], max(2, int(round(s[-1] / step)) + 1))
    return np.stack([np.interp(at, s, q[:, k]) for k in (0, 1)], -1)


def left(line):
    t = np.gradient(line, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    return np.stack([t[:, 1], -t[:, 0]], -1)


def beside(line, off):
    """The line moved to its left by ``off`` metres, one number or one for each point."""
    return line + left(line) * np.broadcast_to(np.asarray(off, float), len(line))[:, None]


def stretch(line, a, b):
    """The part of a line between its points nearest to a and b."""
    i, j = (int(np.linalg.norm(line - np.array(p), axis=1).argmin()) for p in (a, b))
    return line[min(i, j) : max(i, j) + 1]


def length(line):
    return float(np.linalg.norm(np.diff(line, axis=0), axis=1).sum())


def ribbon(mesh, finish, line, a, b, height, lift=LIFT, across=1, rise=None):
    """The strip between two distances to the left of a line. ``rise``: heights to add from a to b."""
    offs = np.linspace(a, b, across + 1)
    rows = [beside(line, o) for o in offs]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    extra = np.zeros(across + 1) if rise is None else np.interp(np.linspace(0, 1, across + 1), np.linspace(0, 1, len(rise)), rise)
    p = np.stack([np.c_[r[:, 0], height(r) + lift + e, r[:, 1]] for r, e in zip(rows, extra)])
    uv = np.stack([np.stack([s, np.full(len(s), o)], 1) for o in offs])
    mesh.grid(finish, p, uv, (0, 1, 0))


def dashes(mesh, finish, line, a, b, height, dash, gap, lift=LIFT, step=0.5):
    """The same strip in pieces of ``dash`` metres with ``gap`` between."""
    whole, at = length(line), 0.0
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    while at + dash * 0.5 < whole:
        t = np.linspace(at, min(at + dash, whole), max(2, int(dash / step) + 1))
        ribbon(mesh, finish, np.stack([np.interp(t, s, line[:, k]) for k in (0, 1)], -1), a, b, height, lift)
        at += dash + gap


def buffer(mesh, finish, line, a, b, height, width=0.1, every=3.0):
    """A cycle lane's buffer: two lines and bars across it on the slant."""
    ribbon(mesh, finish, line, a, a + width, height)
    ribbon(mesh, finish, line, b - width, b, height)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    side = left(line)
    for at in np.arange(every * 0.5, s[-1] - (b - a), every):
        p = [np.array([np.interp(v, s, line[:, k] + side[:, k] * o) for k in (0, 1)]) for v, o in ((at, a), (at + width * 1.5, a), (at + (b - a) + width * 1.5, b), (at + b - a, b))]
        shape(mesh, finish, np.array(p), height)


def shape(mesh, finish, ring, height, lift=LIFT):
    mesh.area(finish, ring, lambda p: height(p) + lift)


def placed(ring, at, ahead, scale=1.0):
    """A shape drawn with +y ahead and +x to the right, laid down at a place, looking along ``ahead``."""
    f = np.asarray(ahead, float) / np.linalg.norm(ahead)
    r = np.array([-f[1], f[0]])
    ring = np.asarray(ring, float) * scale
    return np.asarray(at, float) + ring[:, :1] * r + ring[:, 1:] * f


def arrow(mesh, finish, at, ahead, height, turn=0, size=1.0):
    """A lane arrow of 2.4 m (Caltrans type I). ``turn`` -1 bends it to the left, 1 to the right."""
    if not turn:
        shape(mesh, finish, placed([(-0.075, 0), (0.075, 0), (0.075, 1.5), (0.3, 1.5), (0, 2.4), (-0.3, 1.5), (-0.075, 1.5)], at, ahead, size), height)
        return
    t = turn
    ring = [(0.08 * t * -1, 0), (0.08 * t, 0), (0.08 * t, 1.05), (0.16 * t, 1.32), (0.42 * t, 1.42), (0.42 * t, 1.08), (1.05 * t, 1.62), (0.42 * t, 2.16), (0.42 * t, 1.78), (0.08 * t, 1.66), (-0.06 * t, 1.4)]
    shape(mesh, finish, placed(ring, at, ahead, size), height)


def cyclist(mesh, finish, at, ahead, height, size=1.0):
    """The cyclist that lies in a cycle lane, 1.8 m long, with the double chevron ahead left out."""

    def bar(a, b, w=0.07):
        a, b = np.array(a, float), np.array(b, float)
        n = np.array([-(b - a)[1], (b - a)[0]]) / np.linalg.norm(b - a) * w / 2
        shape(mesh, finish, placed([a - n, b - n, b + n, a + n], at, ahead, size), height)

    t = np.linspace(0, 2 * np.pi, 21)
    for x in (-0.32, 0.32):
        o, i = (np.c_[x + r * np.cos(t), 0.45 + 1.6 * r * np.sin(t)] for r in (0.24, 0.175))
        for j in range(20):
            shape(mesh, finish, placed([o[j], o[j + 1], i[j + 1], i[j]], at, ahead, size), height)
    for a, b in (((-0.32, 0.45), (-0.1, 0.95)), ((-0.1, 0.95), (0.2, 0.95)), ((0.2, 0.95), (0.32, 0.45)), ((-0.12, 0.98), (0.0, 0.48)), ((0.0, 0.48), (0.2, 0.92)), ((-0.12, 1.0), (0.05, 1.5)), ((0.05, 1.5), (0.25, 1.12))):
        bar(a, b)
    shape(mesh, finish, placed(np.c_[0.13 + 0.085 * np.cos(t[:-1]), 1.72 + 0.13 * np.sin(t[:-1])], at, ahead, size), height)

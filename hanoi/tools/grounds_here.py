"""What Atum World lays out round the schools and temples of Ocean Park, asked before it is laid: tools/green.py, tools/furniture.py and tools/paths.py give way to it.

The same words as in tools/dress.py give the same plots, so what stands clear of them here stands clear of what is drawn.
"""
import functools
import math

import shapely
from shapely.geometry import Point, Polygon

import dress as ours
from tools.finish import dress


@functools.cache
def plots():
    pack, over, _ = ours.over()
    return dress.plots(ours.DATA / "town", pack, over)


def shut(): return [p for p in plots() if p.how["edge"] != "none"]


@functools.cache
def taken():
    """Ground where nothing of ours stands: whole plots with an edge, and the way through each gate, to six metres outside."""
    out = [p.shape.buffer(0.6) for p in shut()]
    for p in shut():
        for g in p.gates:
            (x, z), (a, b), half = g["at"], g["out"], g["wide"] / 2 + 1.0
            out.append(Polygon([(x + a * s - b * half * k, z + b * s + a * half * k) for s, k in ((-1, -1), (6, -1), (6, 1), (-1, 1))]))
    out = shapely.union_all(out)
    shapely.prepare(out)
    return out


def hard():
    """Courts, walks and drives in them: no blade grows there."""
    return [p.hard for p in plots() if p.hard is not None and not p.hard.is_empty]


def free(x, z): return not taken().covers(Point(float(x), float(z)))

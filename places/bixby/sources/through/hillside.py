"""Step surveyed footprints down a slope instead of drawing one tall box.

The map gives one flat rectangle and one height. The renderer puts the roof that
height above the highest corner and glazes each wall down to the ground, so a two
storey house on a steep lot became a slab of seven. Hillside houses step instead.
"""

import math

import numpy as np

STEEP = 3.0  # Metres of fall across a footprint before it is touched.
STEP = 3.0  # One storey between terraces.
DEEP = 4.5  # A terrace is at least one room deep.
MOST = 8
LOW = 2.8  # Clear height of the uphill wall.


def axes(turn):
    """Unit east/south directions of a lot's first and second side."""
    return (
        np.array([math.cos(turn), -math.sin(turn)]),
        np.array([math.sin(turn), math.cos(turn)]),
    )


def _readings(at, sides, turn, ground):
    a, b = axes(turn)
    u, v = np.meshgrid([-0.5, 0.0, 0.5], [-0.5, 0.0, 0.5], indexing="ij")
    points = at + np.outer(u * sides[0], a) + np.outer(v * sides[1], b)
    return ground(points).reshape(3, 3)


def terraces(x, z, first, second, turn, tall, ground):
    """Rows of x, z, first, second, tall that cover the same footprint."""
    at, sides = np.array([x, z], float), [float(first), float(second)]
    grid = _readings(at, sides, turn, ground)
    if not np.isfinite(grid).all() or np.ptp(grid) < STEEP:
        return [[x, z, first, second, tall]]
    fall = [np.abs(grid[-1] - grid[0]).mean(), np.abs(grid[:, -1] - grid[:, 0]).mean()]
    side = int(fall[1] > fall[0])
    count = min(math.ceil(fall[side] / STEP), int(sides[side] // DEEP), MOST)
    count = max(1, count)
    piece = list(sides)
    piece[side] /= count
    rows = []
    for k in range(count):
        middle = at + axes(turn)[side] * ((k + 0.5) / count - 0.5) * sides[side]
        under = _readings(middle, piece, turn, ground)
        # Survey heights are above the ground of the lot, not its top corner.
        roof = tall - (under.max() - under.mean())
        rows.append([*middle, *piece, max(min(tall, LOW), roof)])
    return rows

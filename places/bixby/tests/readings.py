"""No single reading in the statewide height grids may tower over its surroundings.

Run with the geography Python: python3 tests/readings.py
"""

from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "sources/through"))
import coast  # noqa: E402
import readings  # noqa: E402

ROUND = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]


def lone(grid):
    """Greatest height of any cell above all eight cells around it, by tile."""
    h = grid.h
    n = h.shape[1]
    near = [h[:, 1 + a : n - 1 + a, 1 + b : n - 1 + b] for a, b in ROUND]
    return float((h[:, 1:-1, 1:-1] - np.max(near, axis=0)).max())


fixed = coast.Land()
mend, readings.mend = readings.mend, lambda *_: None
raw = coast.Land()
for name, limit in (("local", 25), ("far", 30)):
    before, after = (lone(getattr(land, name)) for land in (raw, fixed))
    assert before > 100 and after < limit, (name, before, after)
    print(f"  ok   {name}: lone peak {before:.0f} m before, {after:.0f} m after")

# Real rocks are not touched.
changed = (raw.local.h != fixed.local.h).sum()
assert changed <= 50, changed
assert raw.local.h.max() == fixed.local.h.max()

# A record that no longer fits the grid must stop the build.
try:
    mend("local", fixed.local, fixed.labels)
except ValueError:
    print("  ok   a record that does not match the grid is refused")
else:
    raise AssertionError("applied the same record twice")
print("READINGS OK")

"""Offline check of the terraces. python3 tests/hillside.py"""

from pathlib import Path
import sys

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "sources/through"))
from hillside import LOW, STEEP, axes, terraces  # noqa: E402

flat = [10.0, 20.0, 12.0, 8.0, 7.0]
assert terraces(10.0, 20.0, 12.0, 8.0, 0.4, 7.0, lambda p: p[:, 0] * 0.1) == [flat]
for turn in (0.0, 0.7, 2.9, -1.2):
    for grade in (0.4, 0.9):
        a, b = axes(turn)
        assert abs(a @ b) < 1e-9
        for along in (a, b, (a + b) / 2**0.5):

            def ground(p, along=along, grade=grade):
                return (p @ along) * grade

            sides = (18.0, 30.0)
            rows = np.array(terraces(5.0, -3.0, *sides, turn, 8.0, ground))
            # The same footprint, no gaps, no overlaps, one shared side.
            assert abs((rows[:, 2] * rows[:, 3]).sum() - 540.0) < 1e-6
            assert np.allclose((rows[:, :2]).mean(0), [5.0, -3.0])
            gaps = np.linalg.norm(np.diff(rows[:, :2], axis=0), axis=1)
            side = 0 if rows[0, 2] < 17.9 else 1
            assert len(rows) > 1 and np.allclose(gaps, rows[0, 2 + side])
            # No wall shows more than the surveyed height and half its own fall.
            for x, z, p, q, tall in rows:
                u, v = np.meshgrid([-0.5, 0.5], [-0.5, 0.5])
                y = ground(np.array([x, z]) + np.outer(u * p, a) + np.outer(v * q, b))
                assert LOW <= tall <= 8.0
                assert tall == LOW or np.ptp(y) + tall <= 8.0 + np.ptp(y) / 2 + 1e-6
# A narrow house cannot step. Its roof comes down to the survey height instead.
one = terraces(0.0, 0.0, 6.0, 6.0, 0.0, 7.0, lambda p: p[:, 0] * 0.8)
assert len(one) == 1 and LOW <= one[0][4] < 7.0 and STEEP < 6.0 * 0.8
missing = terraces(0.0, 0.0, 9.0, 9.0, 0.0, 6.0, lambda p: p[:, 0] * np.nan)
assert missing == [[0.0, 0.0, 9.0, 9.0, 6.0]]
print("HILLSIDE OK")

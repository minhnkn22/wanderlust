"""Exercise report validation without requiring a GPU or player data."""
from copy import deepcopy
import json
import unittest
from dusk_pair import POSES, samples, validate


class DuskPair(unittest.TestCase):
    def setUp(self):
        self.poses = json.loads(POSES.read_text())
        base = {name: dict(hour=hour, eye=[i, 0, 0], forward=[0, 0, -1], fov=58, native=True)
                for i, (_, name, hour) in enumerate(samples(self.poses))}
        self.pair = [dict(deepcopy(base), twilight_profile=i) for i in (1, 2)]

    def test_clock(self):
        validate(self.poses, self.pair)
        for key in ("walk-dusk", "drive-dusk"):
            self.assertEqual(self.pair[0][key + "-00"]["hour"], 18.2)
            self.assertAlmostEqual(self.pair[0][key + "-180"]["hour"], 18.3)

    def test_fixed_clock(self):
        for report in self.pair:
            report["walk-dusk-00"]["hour"] = 18.3
        with self.assertRaisesRegex(ValueError, "expected hour"):
            validate(self.poses, self.pair)

    def test_mismatch(self):
        self.pair[1]["drive-dusk-90"]["forward"] = [1, 0, 0]
        with self.assertRaisesRegex(ValueError, "unmatched forward"):
            validate(self.poses, self.pair)

    def test_no_motion(self):
        for report in self.pair:
            report["drive-dusk-180"]["eye"] = report["drive-dusk-00"]["eye"]
        with self.assertRaisesRegex(ValueError, "stationary"):
            validate(self.poses, self.pair)

    def test_duplicate_profile(self):
        with self.assertRaisesRegex(ValueError, "original and experimental"):
            validate(self.poses, self.pair[:1] * 2)


if __name__ == "__main__":
    unittest.main()

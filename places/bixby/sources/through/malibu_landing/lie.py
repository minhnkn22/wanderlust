"""The road and the ground round the pier as the engine draws them, out of a section's two packets. In the section's own metres."""
import json, math
from pathlib import Path
import numpy as np

told = json.loads((Path(__file__).resolve().parents[3] / "game/data/story/malibu_landing/place.json").read_text())


class Ground:
    """A drawn surface with an index: heights as the engine's profile_surface.gd samples them."""
    def __init__(self, points, tri):
        self.p, self.t = np.asarray(points, float), np.asarray(tri)
        q = self.p[self.t][:, :, [0, 2]]; self.lo, self.hi = q.min(1), q.max(1)

    def at(self, x, z):
        k = np.flatnonzero((self.lo[:, 0] <= x) & (self.hi[:, 0] >= x) & (self.lo[:, 1] <= z) & (self.hi[:, 1] >= z))
        a, b, c = (self.p[self.t[k, i]] for i in range(3))
        det = (b[:, 0] - a[:, 0]) * (c[:, 2] - a[:, 2]) - (c[:, 0] - a[:, 0]) * (b[:, 2] - a[:, 2])
        with np.errstate(divide="ignore", invalid="ignore"):
            u = ((x - a[:, 0]) * (c[:, 2] - a[:, 2]) - (c[:, 0] - a[:, 0]) * (z - a[:, 2])) / det
            w = ((b[:, 0] - a[:, 0]) * (z - a[:, 2]) - (x - a[:, 0]) * (b[:, 2] - a[:, 2])) / det
        ok = np.flatnonzero((u >= -1e-4) & (w >= -1e-4) & (u + w <= 1.0001))
        return float(a[ok[0], 1] + u[ok[0]] * (b[ok[0], 1] - a[ok[0], 1]) + w[ok[0]] * (c[ok[0], 1] - a[ok[0], 1])) if len(ok) else math.nan


def road_of(r, land):
    s = np.asarray(r["s"]); p = np.asarray(r["points"], float); g = np.zeros_like(p)
    g[1:-1] = p[2:] - p[:-2]; g[0] = p[1] - p[0]; g[-1] = p[-1] - p[-2]
    g[:, 1] = 0; g /= np.linalg.norm(g, axis=1)[:, None]
    side = np.stack([-g[:, 2], 0 * g[:, 0], g[:, 0]], 1)
    half = np.asarray(land["widths"], float)
    keep = np.flatnonzero(np.abs(s - told["station_m"]) < 260); points, tri = [], []
    for n, i in enumerate(keep):
        points += [p[i] - side[i] * half[i], p[i], p[i] + side[i] * half[i]]
        if n: tri += [[3 * n + a, 3 * n + b, 3 * n + c] for a, b, c in ((-3, 0, 1), (-3, 1, -2), (-2, 1, 2), (-2, 2, -1))]
    return Ground(points, tri)


def ground_of(r, land):
    points, tri = np.asarray(land["points"], float), np.asarray(land["triangles"], int)
    c = points[tri].mean(1) - [told["at"][0] - r["base_x"], 0, told["at"][1] - r["base_z"]]
    return Ground(points, tri[np.hypot(c[:, 0], c[:, 2]) < 420])

"""Shadows of three hours and the open sky, baked once with rays: for places that are drawn without shadow maps, as in a browser.

    rays = light.Rays(triangles, latitude=34.0, declination=-10.0, hours=(8.1, 12.5, 16.8))      # triangles: (n, 3, 3), x east, y up, z south
    shade = rays.light(points, normals)                                                          # (n, 4): each hour's sun and the sky, 0 to 1

The game's sun goes on shining by itself: a shader multiplies it by the share of the hour, and the sky's light by the fourth number. Needs embreex.
"""

import numpy as np

from .mesh import unit


def sun(hour, latitude, declination):
    """The way to the sun at an hour of its own time: x east, y up, z south."""
    h, lat, dec = (hour - 12) * np.pi / 12, np.radians(latitude), np.radians(declination)
    return np.array([-np.cos(dec) * np.sin(h), np.sin(lat) * np.sin(dec) + np.cos(lat) * np.cos(dec) * np.cos(h), np.sin(lat) * np.cos(dec) * np.cos(h) - np.cos(lat) * np.sin(dec)])


class Rays:
    def __init__(self, triangles, latitude, declination, hours, wall=0.24, ground=0.6):
        """``wall`` and ``ground``: what sunlit walls and open ground send back, as shares of the sky's light."""
        from embreex.mesh_construction import TriangleMesh
        from embreex.rtcore_scene import EmbreeScene

        self.scene = EmbreeScene()
        self.keep = TriangleMesh(self.scene, np.ascontiguousarray(triangles, "f4"))
        self.suns, self.wall, self.ground = [sun(h, latitude, declination) for h in hours], wall, ground

    def free(self, p, d, far=1e6):
        return self.scene.run(p.astype("f4"), np.ascontiguousarray(np.broadcast_to(d, p.shape), "f4"), np.full(len(p), far, "f4"), query="OCCLUDED") < 0

    def light(self, p, n, sky=48, soft=1, seed=0, off=0.035):
        """Every hour's sun, then the sky, at points with normals. ``sky`` and ``soft`` are numbers of rays."""
        rng, start = np.random.default_rng(seed), p + n * off
        out = np.zeros((len(p), len(self.suns) + 1), "f4")
        for i, s in enumerate(self.suns):
            seen = n @ s > 0
            for _ in range(soft):
                out[seen, i] += self.free(start[seen], unit(s + rng.normal(0, 0.006, (seen.sum(), 3)))) / soft
        for _ in range(sky):
            # Cosine-weighted: points of a sphere added to the normal.
            d = unit(n + unit(rng.normal(size=p.shape)) * 0.999)
            free = self.free(start, d, 60.0)
            # What sees no sky sees something that the sun or the sky lights.
            out[:, -1] += np.where(d[:, 1] > 0.02, np.where(free, 1.0, self.wall), self.ground) / sky
        return out

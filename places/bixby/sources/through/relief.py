"""Fit a short coastal survey to an existing road without moving it in plan.

All X/Z pairs are east/south metres. Water heights are approximate local
datums. A single surface cannot resolve separate decks, roofs or overhangs.
"""

import hashlib
import json
from pathlib import Path
import zlib

import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent / "relief"


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


class Patch:
    def __init__(self, facts, axes):
        self.id = facts["id"]
        name = facts["file"]
        if not self.id.isidentifier() or name != self.id + ".bin":
            raise ValueError("Invalid survey name")
        data = (ROOT / name).read_bytes()
        if hashlib.sha256(data).hexdigest() != facts["sha256"]:
            raise ValueError(f"Wrong terrain file for {self.id}")
        self.radius = np.array(facts["radius_m"], float)
        self.centre = np.array(facts["centre"], float)
        self.scale = np.array(axes(self.centre[1])) * [1, -1]
        self.spacing = facts["spacing_m"]
        self.grid = facts["grid_m"]
        m, n = facts["shape"]
        raw = zlib.decompress(data)
        self.pivot = np.array([n - 1, m - 1]) * 0.5
        if (
            m % 4 != 1
            or n % 4 != 1
            or self.grid <= 0
            or self.spacing <= 0
            or not np.all(self.radius > 0)
            or np.any(self.radius > self.pivot * self.grid)
        ):
            raise ValueError("Invalid relief extent")
        delta = np.frombuffer(raw, dtype="<i2", count=n * m).reshape(m, n)
        self.dem = delta.cumsum(axis=1) * 0.1
        self.rgb = np.frombuffer(raw, dtype="u1", offset=2 * m * n).reshape(
            m // 2 + 1, n // 2 + 1, 3
        )

    def local(self, lon, lat):
        return (np.column_stack((lon, lat)) - self.centre) * self.scale

    def weight(self, xz):
        return smooth((1.0 - np.max(np.abs(xz / self.radius), axis=-1)) / 0.25)

    def samples(self, xz):
        xy = xz / self.grid + self.pivot
        return map_coordinates(
            self.dem, [xy[..., 1], xy[..., 0]], mode="nearest", order=1
        )

    def road(self, lon, lat, heading, deck):
        # Take the median of three points across the road. A bare-earth
        # return in a drainage channel below a crossing must not pull the
        # car down into it. Reject a tilted or unexpectedly low surface.
        centre = self.local(lon, lat)
        weight = self.weight(centre)
        use = weight > 0.0
        if not use.any():
            return
        a = np.radians(heading[use])
        right = np.column_stack((np.cos(a), np.sin(a)))
        strip = self.samples(
            centre[use, None, :]
            + right[:, None, :] * np.array([-2.0, 0.0, 2.0])[None, :, None]
        )
        measured = np.median(strip, axis=1)
        blend = weight[use] * smooth((1.45 - np.ptp(strip, axis=1)) / 0.85)
        blend[measured < 2.8] = 0
        deck[use] += (measured - deck[use]) * blend

    def ground(self, lon, lat, heading, offsets, heights, cover):
        a = np.radians(heading)
        right = np.column_stack((np.cos(a), np.sin(a)))
        points = (
            self.local(lon, lat)[:, None, :]
            + right[:, None, :] * offsets[None, :, None]
        )
        weight = self.weight(points)
        use = weight > 0.0
        if not use.any():
            return
        measured = self.samples(points[use])
        water = measured <= 0.05
        measured[water] = np.minimum(-0.7, measured[water])
        heights[use] += weight[use] * (measured - heights[use])
        height = heights[use]
        code = cover[use]
        code[height <= 0] = ord("O")
        code[(height > 0) & (code == ord("O"))] = ord("B")
        cover[use] = code

    def extra(self, rd):
        # A denser near field for relief, with one reading in four farther
        # away. Sampling moves with the site, independent of section order.
        trace = self.local(rd["lon"], rd["lat"])
        scale = self.spacing
        w, h = self.radius
        z, x = np.mgrid[-h:h:scale, -w:w:scale]
        points = np.column_stack((x.ravel(), z.ravel()))
        seed = int.from_bytes(hashlib.sha256(self.id.encode()).digest()[:4], "little")
        points += np.random.default_rng(seed).uniform(
            -0.25 * scale, 0.25 * scale, points.shape
        )
        outer = (np.indices(x.shape) % 2 == 0).all(axis=0).ravel()
        dist, idx = cKDTree(trace).query(points)
        edge = np.minimum(rd["s"][idx] - rd["s"][0], rd["s"][-1] - rd["s"][idx])
        near = (dist < 100) & (np.max(np.abs(points / self.radius), axis=1) < 0.84)
        take = (
            (self.weight(points) > 0.97)
            & (edge > 90)
            & (dist > 10.25)
            & (dist < 425)
            & (near | outer)
        )
        points, dist, idx = points[take], dist[take], idx[take]
        y = self.samples(points)
        dry = y > 0.15
        points, y, dist, idx = points[dry], y[dry], dist[dry], idx[dry]
        # Use the measured station nearest each root to rebase, retaining
        # the same local section coordinates as its road and photograph.
        xz = rd["points"][idx][:, [0, 2]] + points - trace[idx]
        across = np.radians(rd["bearing"][idx])
        offset = (
            (points - trace[idx]) * np.column_stack((np.cos(across), np.sin(across)))
        ).sum(axis=1)
        j = np.argmin(np.abs(offset[:, None] - rd["offsets"][None, :]), axis=1)
        base = rd["cover"][idx, j]
        # Local colour and slope suggest grass, low scrub, isolated trees,
        # sandy ground or exposed rock. Never turn a roof into a tree.
        uv = np.rint((points / self.grid + self.pivot) * 0.5).astype(int)
        red, green, blue = self.rgb[uv[:, 1], uv[:, 0]].astype(int).T
        tap = np.eye(2) * (scale * 0.5)
        slope = np.linalg.norm(
            (
                self.samples(points[:, None, :] + tap)
                - self.samples(points[:, None, :] - tap)
            )
            / scale,
            axis=1,
        )
        shade = red * 0.299 + green * 0.587 + blue * 0.114
        code = np.full(len(points), ord("B"))
        natural = (slope < 0.83) & (y > 3.2) & ~np.isin(base, list(b"UXSO"))
        code[natural & (red < 160) & (green > blue * 1.04)] = ord("G")
        code[natural & (green > red * 0.91) & (green > blue * 1.13) & (shade < 116)] = (
            ord("C")
        )
        code[
            natural
            & (shade < 81)
            & (green > red * 0.93)
            & (green > blue * 1.13)
            & (dist > 22)
            & (slope < 0.40)
        ] = ord("T")
        code[(y < 3.2) & (slope < 0.45)] = ord("S")
        colour = (red << 16) + (green << 8) + blue
        # Do not bake the neighbouring asphalt, its traffic and shadows
        # onto the verge. Reuse the registered survey colour near the lane.
        colour = np.where((dist < 15) | (shade < 17), rd["colors"][idx, j], colour)
        return np.column_stack((xz[:, 0], y, xz[:, 1], colour, code))


class Relief:
    def __init__(self, leg, axes):
        sheet = json.loads((ROOT / "record.json").read_text())
        if sheet["version"] != 1:
            raise ValueError("Unsupported terrain catalogue")
        self.sites = [Patch(q, axes) for q in sheet["sites"] if q["leg"] == leg]

    def deck(self, lon, lat, heading, deck):
        for site in self.sites:
            site.road(lon, lat, heading, deck)

    def ground(self, lon, lat, heading, offsets, heights, cover):
        for site in self.sites:
            if np.any(
                np.abs(site.local(lon, lat)).min(axis=0) > site.radius + np.max(offsets)
            ):
                continue
            site.ground(lon, lat, heading, offsets, heights, cover)

    def infill(self, section):
        chunks = [
            site.extra(section)
            for site in self.sites
            if site.weight(site.local(section["lon"], section["lat"])).max() > 0
        ]
        return np.vstack(chunks) if chunks else None

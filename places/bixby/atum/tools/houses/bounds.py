"""Walls and hedges along a street, out of the points of a laser survey: massing.py asks for them where its plan has `edges`.

What stands at the edge of a yard is one long thing with a few gaps, and a passer-by sees more of it than of the house. So it is followed along the street, not
collected piece by piece: a wall is thin and keeps its line, a hedge is broad and green. A wall that goes on
after a hedge has grown over it is the same wall, as high as before, and is left out where it cannot be seen.

  edges     {"within": [from, to], "high": [0.6, 7.0], "open": [[from, to], ...], "colour": "seen.png", "area": {"at": [x, z]}, "pixel": 1, "green": 0.3}
            `within` metres from the street, but none in the stretches named in `open`. `high` least and most: what is higher is a tree or a house.
            `colour`: a photograph from above that says in alpha how green a place is, as tools/landscape/growth.py takes it, with the place of its first corner and metres a pixel. Without it a hedge
            is what sends pulses back twice: that finds loose bushes and misses a clipped hedge, which is as dense as a roof. `asphalt`: 0.12, how much of all light the lanes reflect,
            for a photograph as it came, as in growth.py: hedges are twice as bright in it as they are

  edges     [{"from": [x, z], "to": [x, z], "high", "green": false, "run"}]  the walls. Pieces of one `run` touch and are one wall with steps in its top
  hedges    [{"line": [[x, z], ...], "wide": [...], "high": [...], "tone": [r, g, b]}]  every half metre along its middle. `tone`: its colour in the photograph, sRGB from 0 to 1
"""
import numpy as np
import shapely
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Polygon

from ..landscape.growth import greens

STEP, BIN = 0.5, 0.25   # metres along the street and away from it
SEEN = 0.45             # what is lower is grass, a kerb, a bag
LONG = 1.5              # metres. Nothing shorter is a wall or a hedge
THICK = 0.75            # a wall is no thicker, a hedge no thinner
WALL = 3.2              # a wall is no higher
ALIKE = 0.3             # metres that a wall may leave its line or change its height by and still be the same piece
BEHIND = 40.0           # metres of hedge that a wall may go on behind
TREE = 3.2              # what is higher and not longer than high is a tree
CLIPPED = 4.0           # and what is higher than this has to be nearly level as well,
UNEVEN = 0.45           # to so many metres


class Along:
    """Places as metres along a line and away from it, to its right hand as z runs down the map."""

    def __init__(self, line):
        self.line = LineString(line)
        self.s = np.arange(0, self.line.length, STEP)
        self.at = shapely.get_coordinates(shapely.line_interpolate_point(self.line, self.s))
        # A line of straight pieces has a wedge at each corner that nothing is in. Turned slowly it has none.
        way = ndimage.uniform_filter1d(np.gradient(self.at, axis=0), 13, axis=0, mode="nearest")
        self.way = way / np.hypot(*way.T)[:, None]
        self.tree = cKDTree(self.at)

    def of(self, p, most):
        far, k = self.tree.query(p, distance_upper_bound=most + 1)
        ok = np.isfinite(far)
        s = self.s[np.where(ok, k, 0)]
        for _ in range(6):
            at, way = self._there(s)
            d = p - at
            s = np.clip(s + np.clip((d * way).sum(1), -2, 2) * 0.8, 0, self.s[-1] + STEP)
        at, way = self._there(s)
        d = p - at
        return s + (d * way).sum(1), way[:, 0] * d[:, 1] - way[:, 1] * d[:, 0], ok

    def _there(self, s):
        way = np.c_[np.interp(s, self.s, self.way[:, 0]), np.interp(s, self.s, self.way[:, 1])]
        return np.c_[np.interp(s, self.s, self.at[:, 0]), np.interp(s, self.s, self.at[:, 1])], way / np.hypot(*way.T)[:, None]

    def place(self, s, u):
        s, u = np.atleast_1d(s).astype(float), np.atleast_1d(u).astype(float)
        at, way = self._there(s)
        return at + np.c_[-way[:, 1], way[:, 0]] * u[:, None]


def photograph(said, here):
    """What is green at places, and which colour it has there."""
    rows = np.asarray(Image.open(here / said["colour"]).convert("RGBA"))
    at, pixel = said["area"]["at"], said["pixel"]

    def seen(p):
        i, j = ((p[:, 0] - at[0]) / pixel).astype(int), ((p[:, 1] - at[1]) / pixel).astype(int)
        ok = (i >= 0) & (j >= 0) & (i < rows.shape[1]) & (j < rows.shape[0])
        out = np.zeros((len(p), 4))
        out[ok] = rows[j[ok], i[ok]] / 255
        return out

    def lit(colours, lanes):
        """Those colours as they are in even light. `lanes` are places on the road."""
        if "asphalt" not in said or not len(colours): return colours
        i, j = ((lanes[:, 0] - at[0]) / pixel).astype(int), ((lanes[:, 1] - at[1]) / pixel).astype(int)
        ok = (i >= 0) & (j >= 0) & (i < rows.shape[1]) & (j < rows.shape[0])
        road = np.zeros(rows.shape[:2], bool)
        road[j[ok], i[ok]] = True
        whole = greens(rows[..., :3] / 255, np.rint(np.array(colours) * 255) @ [65536, 256, 1], road, said["asphalt"])
        return np.stack([whole // 65536, whole // 256 % 256, whole % 256], 1) / 255
    return seen, lit


def cells(s, u, h, later, shape, first):
    """For each half metre along and quarter away, over a metre and a half along: how many echoes, the share above SEEN, how high those are, and how many came back a second time."""
    i, j = (s / STEP).astype(int), ((u - first) / BIN).astype(int)
    ok = (i >= 0) & (j >= 0) & (i < shape[0]) & (j < shape[1])
    i, j, h, later = i[ok], j[ok], h[ok], later[ok]
    i = np.concatenate([i - 1, i, i + 1])
    j, h, later = (np.tile(v, 3) for v in (j, h, later))
    ok = (i >= 0) & (i < shape[0])
    key, h, later = i[ok] * shape[1] + j[ok], h[ok], later[ok]
    size = shape[0] * shape[1]
    many, up = np.bincount(key, minlength=size), np.bincount(key[h > SEEN], minlength=size)
    twice = np.bincount(key, later, size)
    k = h > SEEN
    order = np.lexsort((h[k], key[k]))
    rows, begin = h[k][order], np.concatenate([[0], np.cumsum(up)[:-1]])
    top = np.zeros(size)
    has = up > 0
    top[has] = rows[(begin + np.minimum((up * 0.8).astype(int), np.maximum(up - 1, 0)))[has]]
    return tuple(v.reshape(shape) for v in (many, up / np.maximum(many, 1), top, twice / np.maximum(many, 1)))


def follow(value, near):
    """Runs of cells whose value stays near the middle of what went before: [[first, last], ...]. NaN ends a run."""
    out, run = [], []
    for i, v in enumerate(value):
        if run and (np.isnan(v) or abs(v - np.median(value[run[0]:run[-1] + 1][-12:])) > near):
            out.append([run[0], run[-1]])
            run = []
        if not np.isnan(v): run.append(i)
    if run: out.append([run[0], run[-1]])
    return out


def hedges(mask, top, tall, first):
    """[(rows, middle, width, height)]: the green things, each as one row of cells along the street. `tall`: cells beside something that is no hedge any more."""
    label, count = ndimage.label(mask)
    out = []
    for k, (rows, across) in enumerate(ndimage.find_objects(label), 1):
        line = []
        for i in range(rows.start, rows.stop):
            j = np.flatnonzero(label[i] == k)
            # The piece nearest to the street: what is behind it nobody sees.
            j = j[:np.argmax(np.append(np.diff(j) > 1, True)) + 1]
            line.append((i, first + (j[0] + j[-1] + 1) / 2 * BIN, len(j) * BIN, np.median(top[i, j]), tall[i, j].any()))
        a = np.array(line)
        # Where it steps up, aside or out it is another plant.
        cut = np.flatnonzero((np.abs(np.diff(a[:, 1])) > 0.9) | (np.abs(np.diff(a[:, 3])) > 0.9)) + 1
        for piece in np.split(a, cut):
            if len(piece) * STEP < LONG or np.median(piece[:, 2]) < THICK: continue
            # The low rim of a crown, or a small tree that stands alone: neither is a hedge, and whoever plants the trees has both.
            long, high = len(piece) * STEP, np.median(piece[:, 3])
            if high > TREE and (long < 1.3 * high or (long < 2.5 * high and piece[:, 4].mean() > 0.4)): continue
            # Several crowns in a row go up and down. A hedge is nearly level, clipped or not.
            if high > CLIPPED and np.std(piece[:, 3] - ndimage.uniform_filter1d(piece[:, 3], 13, mode="nearest")) > UNEVEN: continue
            soft = piece[:, :4].copy()
            if len(piece) > 4: soft[:, 1:] = ndimage.uniform_filter1d(ndimage.median_filter(piece[:, 1:4], (3, 1), mode="nearest"), 3, axis=0, mode="nearest")
            out.append(soft)
    return out


def walls(s, u, h, green, house, count, first, last):
    """[(rows, away, height)] of what is thin: in windows of three metres the line beside the street on which most echoes lie, nothing but ground before and behind it."""
    wide = int(round((last - first) / 0.1))
    ok = (h > SEEN) & (h < WALL + 0.3)
    i, j = (s[ok] / STEP).astype(int), ((u[ok] - first) / 0.1).astype(int)
    good = (i >= 0) & (i < count) & (j >= 0) & (j < wide)
    thin = np.zeros((count, wide))
    np.add.at(thin, (i[good], j[good]), 1)
    # A line may lean a little: over three metres it stays within three tenths.
    near = ndimage.uniform_filter1d(ndimage.uniform_filter1d(thin, 3, axis=1, mode="constant") * 3, 6, axis=0, mode="constant") * 6
    aside = ndimage.uniform_filter1d(thin, 5, axis=1, mode="constant") * 5
    aside = ndimage.uniform_filter1d(aside, 6, axis=0, mode="constant") * 6
    away, high = np.full(count, np.nan), np.full(count, np.nan)
    order = np.argsort(s)
    ss, uu, hh = s[order], u[order], h[order]
    for i in range(count):
        for j in range(3, wide - 4):
            # The nearest line with an echo for every half metre or more, that stands free towards the street.
            if near[i, j] < 5 or near[i, j] < near[i, j - 1:j + 2].max(): continue
            if aside[i, max(j - 5, 0)] > 0.35 * near[i, j]: continue
            a, b = np.searchsorted(ss, [(i - 1) * STEP, (i + 2) * STEP])
            here = np.abs(uu[a:b] - (first + (j + 0.5) * 0.1)) < 0.25
            up = hh[a:b][here]
            up = up[(up > SEEN) & (up < WALL + 0.3)]
            if len(up) < 3: continue
            away[i], high[i] = first + (j + 0.5) * 0.1, np.percentile(up, 85)
            # Behind a wall is a yard, behind the front of a garage its roof.
            behind = (uu[a:b] > away[i] + 0.4) & (uu[a:b] < away[i] + 1.1) & (hh[a:b] > 0.75 * high[i])
            if house[i, min(int((away[i] - first + 0.2) / BIN), house.shape[1] - 1):int((away[i] - first + 0.9) / BIN) + 1].any(): away[i] = np.nan
            elif behind.sum() > 0.5 * max(((uu[a:b] > away[i] + 0.4) & (uu[a:b] < away[i] + 1.1)).sum(), 1) and not green[i]: away[i] = np.nan
            break
    high[np.isnan(away)] = np.nan
    out = []
    for a, b in follow(away, ALIKE):
        if (b - a + 1) * STEP < 2 * LONG: continue
        u_ = ndimage.median_filter(away[a:b + 1], 9, mode="nearest")
        out.append((np.arange(a, b + 1), u_, ndimage.median_filter(high[a:b + 1], 7, mode="nearest")))
    return out


def joined(rows, green, hits):
    """Walls that go on on the same line at the same height behind what is green, beyond a hole of a metre, or where few echoes fell on them: `hits` counts those from one metre along to another."""
    # Beside a hedge the highest echoes are leaves. There a wall is as high as before and after it, and one that is seen nowhere else is no wall.
    clear = []
    for i, away, up in rows:
        free = ~green[i]
        if free.sum() * STEP >= LONG and free.mean() > 0.3: clear.append((i, away, np.where(free, up, np.interp(i, i[free], up[free]))))
    out, rows = [], clear
    for one in rows:
        if out:
            a, b = out[-1], one
            gap = (b[0][0] - a[0][-1]) * STEP
            hidden = green[a[0][-1] + 1:b[0][0]].mean() if b[0][0] > a[0][-1] + 1 else 1.0
            if abs(a[1][-1] - b[1][0]) < 2 * ALIKE and (gap <= 1.6 or (gap <= 4 and hits(a[0][-1] * STEP, b[0][0] * STEP, (a[1][-1] + b[1][0]) / 2) > 0.6 * gap) or (gap < BEHIND and hidden > 0.8 and abs(a[2][-1] - b[2][0]) < 2 * ALIKE)):
                between = np.arange(a[0][-1] + 1, b[0][0])
                t = (between - a[0][-1]) / max(b[0][0] - a[0][-1], 1)
                out[-1] = tuple(np.concatenate([a[k], (between if k == 0 else a[k][-1] + (b[k][0] - a[k][-1]) * t), b[k]]) for k in range(3))
                continue
        out.append(one)
    return out


def bounds(said, line, houses, x, z, high, later, here):
    """`edges` and `hedges` of a street. x, z, high: every echo, its height over the street; later: whether it was not the first of its pulse."""
    way, (near, far), (least, most) = Along(line), said["within"], said.get("high", [0.6, 7.0])
    p = np.c_[x, z]
    s, u, ok = way.of(p, far + 1)
    ok &= (np.abs(u) > near - 1.5) & (np.abs(u) < far + 1.5)
    s, u, h, later, p = s[ok], u[ok], high[ok], later[ok].astype(float), p[ok]
    built = shapely.union_all([Polygon(ring) for ring in houses]) if houses else Polygon()
    shapely.prepare(built)
    inside = shapely.contains_xy(built, p[:, 0], p[:, 1])
    seen, lit = photograph(said, here) if "colour" in said else (None, None)
    count, first = len(way.s), near
    across = int(round((far - near) / BIN))
    edges, green = [], []
    shut = np.zeros(count, bool)
    for a, b in said.get("open", []): shut |= (way.s >= a) & (way.s <= b)
    for side in (1, -1):
        k = (np.sign(u) == side) & ~inside
        if not k.any(): continue
        ss, uu, hh, ll = s[k], np.abs(u[k]), h[k], later[k]
        many, share, top, twice = cells(ss, uu, hh, ll, (count, across), first)
        middle = way.place(np.repeat(way.s + STEP / 2, across), side * np.tile(first + (np.arange(across) + 0.5) * BIN, count))
        photo = seen(middle).reshape(count, across, 4) if seen else None
        leaf = photo[..., 3] > said.get("green", 0.3) if seen else twice > 0.3
        house = shapely.contains_xy(built, *middle.T).reshape(count, across)
        mask = (many > 1) & (share > 0.5) & (top > least) & (top < most) & ~house & ~shut[:, None]
        mask = ndimage.binary_opening(ndimage.binary_closing(mask, np.ones((3, 3))) & ~house & ~shut[:, None], np.ones((3, 3)))
        # Whether a thing is green is asked of all of it: a photograph has the shade of a hedge on one side and the sky of a wall on the other.
        label, _ = ndimage.label(mask & (ndimage.uniform_filter(leaf.astype(float), (5, 3)) > 0.4))
        crowns = ndimage.binary_dilation((share > 0.3) & (top >= most), np.ones((3, 5)))
        rows = hedges(label > 0, top, crowns, first)
        hidden, face = np.zeros(count, bool), np.full(count, np.inf)
        for a in rows:
            i = a[:, 0].astype(int)
            hidden[i], face[i] = True, np.minimum(face[i], a[:, 1] - a[:, 2] / 2)
            green.append({"line": np.round(way.place(way.s[i] + STEP / 2, side * a[:, 1]), 2).tolist(), "wide": np.round(a[:, 2], 2).tolist(), "high": np.round(a[:, 3], 2).tolist()})
        found = walls(ss, uu, hh, hidden, house, count, first, far)
        # A bough over a wall is not its top either.
        over = ndimage.maximum_filter(np.where(share > 0.1, top, 0), (3, 5))
        # Nor are the leaves in which it stands. A wall before the hedge is seen as it is.
        leaves = hidden.copy()
        for i, away, up in found: leaves[i] = (face[i] < away + 0.15) | (over[i, np.clip(((away - first) / BIN).astype(int), 0, across - 1)] > WALL + 0.3)
        hits = lambda a, b, away: ((ss > a) & (ss < b) & (np.abs(uu - away) < 0.25) & (hh > SEEN) & (hh < WALL + 0.3)).sum()
        for run, (i, away, up) in enumerate(joined(found, leaves, hits)):
            up, keep = np.where(shut[i], np.nan, up), len(edges)
            # Where leaves stand around it nobody sees it, and two things in one place flicker.
            up = np.where(hidden[i] & (face[i] < away + 0.15), np.nan, up)
            for a, b in follow(up, ALIKE):
                if np.median(up[a:b + 1]) < least: continue
                at = way.place(way.s[i[a:b + 1]] + STEP * np.linspace(0, 1, b + 1 - a), side * away[a:b + 1])
                # Straight from corner to corner.
                if len(at) > 1: at = shapely.get_coordinates(LineString(at).simplify(0.12))
                for q, r in zip(at, at[1:]):
                    if np.hypot(*(r - q)) >= STEP: edges.append({"from": np.round(q, 2).tolist(), "to": np.round(r, 2).tolist(), "high": round(float(np.median(up[a:b + 1])), 2), "green": False, "run": f"{side} {run}"})
            if len(edges) > keep and edges[-1]["run"] == f"{side} {run}" and sum(np.hypot(*np.subtract(e["to"], e["from"])) for e in edges[keep:]) < LONG: del edges[keep:]
    if seen:
        tones = [seen(np.array(one["line"]))[:, :3].mean(0) for one in green]
        for one, tone in zip(green, lit(tones, np.concatenate([way.place(way.s, u) for u in np.arange(-5, 5.5)]))): one["tone"] = np.round(tone, 3).tolist()
    return edges, green

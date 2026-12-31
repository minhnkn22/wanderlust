"""A hung bridge from a sheet of its measures: python3 -m tools.streets.suspension SHEET.json OUT

Towers with their struts and bracing, piers, the two cables over their saddles, hangers, the stiffening truss with the deck on it, arches under the
approach, pylons, the bents of a viaduct and anchorages. A laser survey from the air and the owner's printed numbers give nearly all of it
(tools/measuring/README.md): lay the points out along the bridge, look from the side and from the front.

Lengths in metres. `s` runs along the bridge, `t` across it, heights `y` as surveyed. In the files x is t, z is -s.

  finishes  {"steel": "#a8402c", "concrete": "#b5ada0", "road": "#38383a", "walk": "#8a8884"}   one plain colour each: all solids are one surface
  deck      {"line": [[s, y], ...]   the road's surface, straight between the points
             "approach_offsets": [[s, t], ...]   optional offsets from the straight axis, sampled from end to end.
                   Keep the centre over that axis between the cable saddles. Include stations at the turns.
                   Requires scipy for this conversion only. Stations remain distances along the original axis.
             "ends": [s, s], "edge": 14.35 half its breadth, "road": 9.45 half the carriageway, "kerb": 0.25, "slab": 0.5, "rail": 1.25,
             "truss": {"half": 13.72, "deep": 7.62, "low": 6.9 the lower chord below the road, "panel": 7.62, "chord": 1.0, "web": 0.55}}
  cable     {"apart": 27.43, "radius": 0.46, "saddles": [[s, y], ...] where its middle line is held, "sags": [m, ...] one for each span between
             them, measured down from the straight line at the span's middle, "tails": [[s, y], [s, y]] where it ends in the anchorages, or none}
  hangers   {"step": 15.24, "radius": 0.048, "pair": 0.6}      from every tower outwards, two ropes so far apart along the bridge. None in a span
             whose name is in "bare": [0, 2] (the spans are counted from the first saddle)
  towers    [{"s": 0, "foot": 13, "top": 227,
              "stages": [[y, along, across], ...]   a leg's size from that height up, its middle under the cable
              "flare": [8, 16.5, 10.1]              the lowest metres widen to that at the foot. "notch": 0.7 cut out of each corner
              "struts": [[y, y], ...]               between the legs; "under": [[y, y]] below the road, "braces": [[y, y], ...] crossed panels
              "pier": {"top": 13, "foot": -8, "along": 19.7, "across": 40.7, "fender": {"along": 47, "across": 90, "top": 6, "wall": 3}}}]
             A tower with "cells": {"wide": 1.07, "high": 10.0} shows the seams of its riveted cells on the legs' faces (finish `seam`): for the one that somebody stands near
  pylons    [{"s": [s, s], "foot": y, "top": y, "half": 17.4, "gate": 10.5, "steps": [[down, in], ...]}]   solid below the road, two shafts
             beside it above, stepping in towards the top
  arches    [{"s": [s, s], "spring": y, "crown": y, "deep": [crown, spring], "panels": 12}]   two ribs under the truss, their upper side at
             `crown` in the middle
  bents     [{"s": s, "foot": y}]                    pairs of legs under the truss, braced
  anchorages [{"s": [s, s], "foot": y, "top": y, "half": 29, "steps": [[down, in], ...], "lifts": 3.0, "ribs": 6.0}]   a block; stepping in towards its top,
             banded by the days of its pouring (finish `concrete_b` beside `concrete`) and with upright strips on its long sides, if told
  lamps     {"step": 45.72, "high": 9.5, "from": s}  posts at both edges. Each lamp is a lit dot among the strands, as are the red lights for aircraft
            on the towers; where they are is also written out, for a game that wants real light there
  near      [s, s]   where somebody stands: there every bar is a box. Elsewhere a bar is a strand, two triangles that the shader turns to the eye,
            never thinner than a dot of the screen and fainter instead (addons/anka_world/streets/strand.gdshader), so that nothing flickers.
            Finishes "lamp" and "beacon" are the colours of those lights

  reach     250   how far beyond the bars of `near` their boxes are still drawn; further off the same bars are strands (`bars`, `bars_far`)

OUT gets bridge.glb.bin (nodes `near`, `far`, `bars`, `strands`, `bars_far`; named so that Godot leaves it as it is) and suspension.json with what was built, for addons/anka_world/streets/suspension.gd.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np

from ..kerbside.mesh import Mesh, plain, unit, write

MADE = "atum-world tools/streets/suspension"
FINISHES = {"steel": "#a8402c", "concrete": "#b5ada0", "concrete_b": "#a69e92", "seam": "#7a2c1e", "road": "#38383a", "walk": "#8a8884", "lamp": "#ffb45a", "beacon": "#ff2a1c"}


def at(s, t, y):
    """A place on the bridge in the file's own x, y, z."""
    s, t, y = np.broadcast_arrays(np.asarray(s, float), np.asarray(t, float), np.asarray(y, float))
    return np.stack([t, y, -s], -1)


class Approach:
    """Rail, posts, steel and pavement share the same plan outside the saddles.

    Stations are measured along the original axis, not around the bend. The
    offset is the transverse coordinate of the deck centre at that station.
    """

    def __init__(self, deck, saddles):
        from scipy.interpolate import PchipInterpolator

        rows = np.asarray(deck["approach_offsets"], float)
        if rows.ndim != 2 or rows.shape[1] != 2 or len(rows) < 2 or not np.isfinite(rows).all():
            raise ValueError("Expected finite [station, offset] pairs")
        self.s, offset = rows.T
        if (np.diff(self.s) <= 0).any() or not np.array_equal(self.s[[0, -1]], deck["ends"]):
            raise ValueError("Stations must increase from one deck end to the other")
        # Check both ends of every interval touching the suspended deck.
        inside = (self.s[1:] > saddles[0, 0]) & (self.s[:-1] < saddles[-1, 0])
        if np.any(inside & ((offset[1:] != 0) | (offset[:-1] != 0))):
            raise ValueError("Only the approaches outside the cable saddles may turn")
        self.line = PchipInterpolator(self.s, offset)

    def fit(self, p, n=None):
        """Bend positions and transform surface normals by the inverse scale and rotation."""
        t, s = p[:, 0].copy(), -p[:, 2]
        slope = self.line(s, 1)
        c = 1.0 / np.hypot(1.0, slope)
        sn = c * slope
        stretch = 1.0 / c - t * self.line(s, 2) * c**2
        if not np.isfinite(stretch).all() or np.any(stretch <= 0):
            raise ValueError("The inside of the approach would fold back on itself")
        p[:, 0] = self.line(s) + t * c
        p[:, 2] += t * sn
        if n is not None:
            across, along = n[:, 0].copy(), n[:, 2] / stretch
            n[:, 0] = across * c - along * sn
            n[:, 2] = across * sn + along * c
            n[:] = unit(n)


class Hung:
    def __init__(self, sheet):
        self.sheet = sheet
        self.deck_line = np.asarray(sheet["deck"]["line"], float)
        self.near_range = sheet.get("near") or [math.inf, -math.inf]
        self.solid = {"near": Mesh(), "far": Mesh()}
        for m in self.solid.values(): m.step = 1e9                      # whole faces: nothing here is lit by a baked map
        self.strands, self.lamps, self.beacons = [], [], []
        # The bars where somebody stands, twice: as boxes for near and as strands for when the same place is seen from far off.
        self.bars, self.bars_far = Mesh(), []
        self.bars.step = 1e9
        cable = sheet["cable"]
        self.saddles = np.asarray(cable["saddles"], float)
        self.approach = Approach(sheet["deck"], self.saddles) if "approach_offsets" in sheet["deck"] else None
        self.sags = [float(v) for v in cable["sags"]]
        if len(self.sags) != len(self.saddles) - 1: raise SystemExit("a sag for each span between two saddles")

    # ---- lines
    def road(self, s):
        return np.interp(s, self.deck_line[:, 0], self.deck_line[:, 1])

    def cable(self, s):
        """The height of the cable's middle line. Under an even load it hangs in a parabola between two saddles."""
        s = np.asarray(s, float)
        y = np.full(s.shape, np.nan)
        for (s0, y0), (s1, y1), sag in zip(self.saddles, self.saddles[1:], self.sags):
            x = (s - s0) / (s1 - s0)
            inside = (x >= 0) & (x <= 1)
            y = np.where(inside, y0 + (y1 - y0) * x - 4 * sag * x * (1 - x), y)
        return y

    def near(self, s):
        return self.near_range[0] <= s <= self.near_range[1]

    # ---- pieces
    def mesh(self, s):
        return self.solid["near" if self.near(s) else "far"]

    def strand(self, a, b, radius, finish="steel", lit=0.0):
        self.strands.append((np.asarray(a, float), np.asarray(b, float), float(radius), finish, lit))

    def light(self, p, radius, finish):
        """A lamp seen from afar: a dot that the shader keeps a dot wide and lights at night."""
        p = np.asarray(p, float)
        self.strand(p - [0, radius, 0], p + [0, radius, 0], radius, finish, lit=1.0)

    def bar(self, a, b, wide, deep=None, finish="steel", solid=None):
        """A straight member from a to b (s, t, y each): a box where somebody stands near, a strand elsewhere."""
        deep = deep or wide
        a, b = np.asarray(a, float), np.asarray(b, float)
        mid = (a + b) / 2
        if not (self.near(mid[0]) if solid is None else solid):
            return self.strand(at(*a), at(*b), max(wide, deep) / 2 * 0.9, finish)
        pa, pb = at(*a), at(*b)
        if solid is None: self.bars_far.append((pa, pb, max(wide, deep) / 2 * 0.9, finish, 0.0))
        along = unit(pb - pa)
        side = np.cross(along, [0, 1.0, 0])
        side = unit(side) if np.linalg.norm(side) > 1e-6 else np.array([1.0, 0, 0])
        up = np.cross(side, along)
        m = self.bars if solid is None else self.mesh(mid[0])
        for n, w, h in ((side, wide, deep), (-side, wide, deep), (up, deep, wide), (-up, deep, wide)):
            o = np.cross(n, along)
            c = n * w / 2
            m.quad(finish, pa + c - o * h / 2, pb + c - o * h / 2, pb + c + o * h / 2, pa + c + o * h / 2, n)

    def block(self, finish, s, t, y, where=None, sides="xXyYzZ"):
        """A box between two s, two t and two heights."""
        m = self.mesh(where if where is not None else (s[0] + s[1]) / 2)
        m.box(finish, [(t[0] + t[1]) / 2, (y[0] + y[1]) / 2, -(s[0] + s[1]) / 2], [abs(t[1] - t[0]), abs(y[1] - y[0]), abs(s[1] - s[0])], sides=sides)

    def prism(self, finish, ring, y0, y1, where, top=True, ring1=None):
        """Walls round a ring of (s, t) from y0 up to y1, where the ring may be another, and a lid."""
        m = self.mesh(where)
        ring = np.asarray(ring, float)
        upper = ring if ring1 is None else np.asarray(ring1, float)
        middle = ring.mean(0)
        for i in range(len(ring)):
            j = (i + 1) % len(ring)
            a, b, c, d = at(*ring[i], y0), at(*ring[j], y0), at(*upper[j], y1), at(*upper[i], y1)
            out = np.cross(b - a, d - a)
            if out @ (at(*(ring[i] + ring[j]) / 2, y0) - at(*middle, y0)) < 0: out = -out
            m.quad(finish, a, b, c, d, out)
        if top:
            p = np.array([at(*upper.mean(0), y1)] + [at(*q, y1) for q in upper])
            m.add(finish, p, np.tile([0, 1.0, 0], (len(p), 1)), p[:, [0, 2]], [[0, i, i % len(upper) + 1] for i in range(1, len(upper) + 1)])

    # ---- the deck and its truss
    def deck(self):
        d = self.sheet["deck"]
        s0, s1 = d["ends"]
        cuts = sorted({s0, s1, *[float(s) for s, _ in self.deck_line if s0 < s < s1], *[v for v in self.near_range if s0 < v < s1]})
        if self.approach:
            cuts = sorted(set(cuts).union(self.approach.s))
        edge, road, kerb, slab = d["edge"], d["road"], d.get("kerb", 0.2), d.get("slab", 0.5)
        for a, b in zip(cuts, cuts[1:]):
            m = self.mesh((a + b) / 2)
            ya, yb = self.road(a), self.road(b)
            def strip(finish, t0, t1, lift, out):
                m.quad(finish, at(a, t0, ya + lift), at(a, t1, ya + lift), at(b, t1, yb + lift), at(b, t0, yb + lift), out)
            strip("road", -road, road, 0, [0, 1, 0])
            for side in (-1, 1):
                strip("walk", side * road, side * edge, kerb, [0, 1, 0])
                m.quad("walk", at(a, side * road, ya), at(b, side * road, yb), at(b, side * road, yb + kerb), at(a, side * road, ya + kerb), [-side, 0, 0])
                m.quad("steel", at(a, side * edge, ya - slab), at(b, side * edge, yb - slab), at(b, side * edge, yb + kerb), at(a, side * edge, ya + kerb), [side, 0, 0])
            strip("steel", -edge, edge, -slab, [0, -1, 0])
            rail = d.get("rail", 0)
            if rail:
                for side in (-1, 1):
                    for high, r in ((rail, 0.07), (0.15 + kerb, 0.05)):
                        self.strand(at(a, side * (edge - 0.15), ya + high), at(b, side * (edge - 0.15), yb + high), r)
        tr = d.get("truss")
        if not tr: return
        n = max(1, round((s1 - s0) / tr["panel"]))
        joints = np.linspace(s0, s1, n + 1)
        low, deep, half, chord, web = tr["low"], tr["deep"], tr["half"], tr.get("chord", 1.0), tr.get("web", 0.55)
        ylow = self.road(joints) - low
        yup = ylow + deep
        for i in range(n):
            a, b = joints[i], joints[i + 1]
            for side in (-half, half):
                self.bar([a, side, ylow[i]], [b, side, ylow[i + 1]], chord)
                self.bar([a, side, yup[i]], [b, side, yup[i + 1]], chord)
                self.bar([a, side, ylow[i]], [a, side, yup[i]], web)
                # A row of Vs: the slanting bars lean one way and then the other.
                if i % 2: self.bar([a, side, ylow[i]], [b, side, yup[i + 1]], web)
                else: self.bar([a, side, yup[i]], [b, side, ylow[i + 1]], web)
            # Beams from side to side under the road, and the wind's crossed bars between the lower chords.
            self.bar([a, -half, self.road(a) - d.get("slab", 0.5) - 0.6], [a, half, self.road(a) - d.get("slab", 0.5) - 0.6], 0.5, 1.2)
            self.bar([a, -half, ylow[i]], [a, half, ylow[i]], web)
            if i % 2 == 0 and i + 2 <= n:
                c = joints[i + 2]
                self.bar([a, -half, ylow[i]], [c, half, ylow[i + 2]], web * 0.7)
                self.bar([a, half, ylow[i]], [c, -half, ylow[i + 2]], web * 0.7)
        for side in (-half, half):
            self.bar([s1, side, ylow[-1]], [s1, side, yup[-1]], web)
        self.truss_low = lambda s: self.road(s) - low

    # ---- cables and hangers
    def cables(self):
        c, h = self.sheet["cable"], self.sheet.get("hangers")
        half, r = c["apart"] / 2, c["radius"]
        spans = list(zip(self.saddles, self.saddles[1:]))
        count = 0
        for side in (-half, half):
            for k, ((s0, _), (s1, _)) in enumerate(spans):
                # Short pieces where it bends most, and none longer than a hanger's step: a strand is straight.
                n = max(8, int(math.ceil(abs(s1 - s0) / 12.0)))
                s = np.linspace(s0, s1, n + 1)
                p = at(s, side, self.cable(s))
                for a, b in zip(p, p[1:]): self.strand(a, b, r)
            for end, tail in zip((self.saddles[0], self.saddles[-1]), c.get("tails") or []):
                self.strand(at(end[0], side, end[1]), at(tail[0], side, tail[1]), r)
        if not h: return 0
        tr = self.sheet["deck"].get("truss")
        foot = (tr["deep"] - tr["low"]) if tr else 0.0
        towers = sorted(t["s"] for t in self.sheet["towers"])
        bare = set(h.get("bare", []))
        for k, ((s0, _), (s1, _)) in enumerate(spans):
            if k in bare: continue
            start = [t for t in towers if s0 - 1e-6 <= t <= s1 + 1e-6]
            # Counted from a tower: from the one at the span's start, or backwards from the one at its end.
            first = start[0] if start else s0
            way = 1 if first <= (s0 + s1) / 2 else -1
            m = int(abs((s1 if way > 0 else s0) - first) / h["step"] - 1e-6)
            for i in range(1, m + 1):
                s = first + way * i * h["step"]
                if min(abs(s - t) for t in towers) < h["step"] / 2 or not s0 < s < s1: continue
                top, low = float(self.cable(s)), float(self.road(s)) + foot
                if top - low < 0.5: continue
                for side in (-half, half):
                    for off in (-h.get("pair", 0) / 2, h.get("pair", 0) / 2) if h.get("pair") else (0.0,):
                        self.strand(at(s + off, side, top), at(s + off, side, low), h["radius"])
                count += 1
        return count

    # ---- towers
    def leg_ring(self, s, t, along, across, notch):
        a, b, n = along / 2, across / 2, min(notch, along / 4, across / 4)
        pts = [(-a + n, -b), (a - n, -b), (a - n, -b + n), (a, -b + n), (a, b - n), (a - n, b - n), (a - n, b), (-a + n, b), (-a + n, b - n), (-a, b - n), (-a, -b + n), (-a + n, -b + n)]
        return [(s + p, t + q) for p, q in pts] if n > 0 else [(s - a, t - b), (s + a, t - b), (s + a, t + b), (s - a, t + b)]

    def seams(self, s, t, along, across, y0, y1, cells):
        """The lines that a leg of riveted cells shows near the eye: upright ones `wide` apart on its four faces and level ones every `high`, as strands
        of the finish `seam` a little before the plates. From afar they fade by themselves, as every strand does."""
        wide, high, r = cells["wide"], cells.get("high", 10.0), cells.get("thick", 0.035)
        for face in (-1, 1):
            for size, other, swap in ((along, across, False), (across, along, True)):
                out = face * (other / 2 + 0.03)
                n = max(1, round(size / wide))
                place = (lambda u, y: at(s + out, t + u, y)) if swap else (lambda u, y: at(s + u, t + out, y))
                for i in range(1, n): self.strand(place(-size / 2 + i * size / n, y0), place(-size / 2 + i * size / n, y1), r, "seam")
                for y in np.arange(y0 + high, y1 - 1.0, high): self.strand(place(-size / 2 + 0.2, y), place(size / 2 - 0.2, y), r, "seam")

    def tower(self, tw):
        s, half = tw["s"], self.sheet["cable"]["apart"] / 2
        stages = sorted(tw["stages"])
        notch = tw.get("notch", 0.0)
        tops = [st[0] for st in stages[1:]] + [tw["top"]]
        flare = tw.get("flare")
        for side in (-half, half):
            for (y0, along, across), y1 in zip(stages, tops):
                if flare and y0 == stages[0][0]:
                    self.prism("steel", self.leg_ring(s, side, flare[1], flare[2], notch), y0, y0 + flare[0], s, top=False, ring1=self.leg_ring(s, side, along, across, notch))
                    y0 += flare[0]
                self.prism("steel", self.leg_ring(s, side, along, across, notch), y0, y1, s)
                if tw.get("cells"): self.seams(s, side, along, across, y0, y1, tw["cells"])
            # What the cable lies in, and a lamp for aircraft.
            along, across = stages[-1][1:]
            self.block("steel", [s - along * 0.75, s + along * 0.75], [side - across * 0.7, side + across * 0.7], [tw["top"], tw["top"] + 1.2], s)
            self.beacons.append(at(s, side, tw["top"] + 3.0).round(2).tolist())
            self.strand(at(s, side, tw["top"] + 1.2), at(s, side, tw["top"] + 3.0), 0.08)
            self.light(self.beacons[-1], 0.3, "beacon")

        def size(y):
            return [st for st in stages if st[0] <= y + 1e-6][-1][1:]

        def strut(y0, y1, ribs=True):
            along, across = size(y0)
            inner = half - across / 2
            thick = along * 0.62
            self.block("steel", [s - thick / 2, s + thick / 2], [-inner, inner], [y0, y1], s, sides="yYzZ")
            if ribs:
                # Upright ribs on both faces, and the strut deeper in two steps where it meets the legs.
                n = max(3, int(2 * inner / 2.4))
                for i in range(n):
                    t0 = -inner + (i + 0.25) * 2 * inner / n
                    for face in (-1, 1):
                        self.block("steel", sorted([s + face * thick / 2, s + face * (thick / 2 + 0.22)]), [t0, t0 + inner / n], [y0, y1], s, sides="xXyY" + ("z" if face > 0 else "Z"))
                deep = y1 - y0
                for step, (reach, drop) in enumerate(((0.28, 0.55), (0.12, 1.2))):
                    for side in (-1, 1):
                        t = sorted([side * inner, side * inner * (1 - reach)])
                        self.block("steel", [s - thick / 2 - 0.1, s + thick / 2 + 0.1], t, [y0 - deep * drop, y0], s, sides="xXyzZ")

        for y0, y1 in tw.get("struts", []): strut(y0, y1)
        for y0, y1 in tw.get("under", []): strut(y0, y1, ribs=False)
        for y0, y1 in tw.get("braces", []):
            along, across = size(y0)
            inner = half - across / 2
            for off in (-along * 0.3, along * 0.3):
                self.bar([s + off, -inner, y0], [s + off, inner, y1], 1.6, 1.2, solid=True)
                self.bar([s + off, inner, y0], [s + off, -inner, y1], 1.6, 1.2, solid=True)
            self.bar([s, -inner, y1], [s, inner, y1], along * 0.6, 1.4, solid=True)
        pier = tw.get("pier")
        if pier:
            a, b = pier["along"] / 2, pier["across"] / 2
            self.block("concrete", [s - a, s + a], [-b, b], [pier["foot"], pier["top"]], s, sides="xXYzZ")
            f = pier.get("fender")
            if f:
                # An oval wall in the water round the pier, open to the sky.
                k = 40
                ang = np.linspace(0, 2 * np.pi, k, endpoint=False)
                outer = [(s + f["along"] / 2 * math.sin(v), f["across"] / 2 * math.cos(v)) for v in ang]
                inner = [(s + (f["along"] / 2 - f["wall"]) * math.sin(v), (f["across"] / 2 - f["wall"]) * math.cos(v)) for v in ang]
                m = self.mesh(s)
                for i in range(k):
                    j = (i + 1) % k
                    o0, o1, i0, i1 = outer[i], outer[j], inner[i], inner[j]
                    n = at(*((np.array(o0) + o1) / 2), 0) - at(s, 0, 0)
                    m.quad("concrete", at(*o0, pier["foot"]), at(*o1, pier["foot"]), at(*o1, f["top"]), at(*o0, f["top"]), n)
                    m.quad("concrete", at(*i0, pier["foot"]), at(*i1, pier["foot"]), at(*i1, f["top"]), at(*i0, f["top"]), -n)
                    m.quad("concrete", at(*o0, f["top"]), at(*o1, f["top"]), at(*i1, f["top"]), at(*i0, f["top"]), [0, 1, 0])

    # ---- the ends
    def pylon(self, p):
        s0, s1 = p["s"]
        mid = (s0 + s1) / 2
        road = float(self.road(mid))
        half, gate = p["half"], p.get("gate", 0.0)
        self.block("concrete", [s0, s1], [-half, half], [p["foot"], road - 0.6], mid, sides="xXYzZ")
        # Upright grooves down its long faces, as such towers of the nineteen thirties have them.
        for face, s in ((-1, s0), (1, s1)):
            n = max(4, int(half / 1.8))
            for i in range(n):
                t0 = -half + (i + 0.3) * 2 * half / n
                self.block("concrete", sorted([s, s + face * 0.35]), [t0, t0 + half / n * 0.8], [p["foot"], road - 2.0], mid, sides="xXY" + ("z" if face > 0 else "Z"))
        steps = p.get("steps") or []
        for side in (-1, 1):
            y, inset = road - 0.6, 0.0
            levels = [(p["top"] - down, inn) for down, inn in sorted(steps, reverse=True)] + [(p["top"], None)]
            for top, inn in levels:
                t = sorted([side * (gate + inset * 0.5), side * (half - inset)])
                self.block("concrete", [s0 + inset, s1 - inset], t, [y, top], mid, sides="xXYzZ")
                y = top
                if inn is not None: inset = inn

    def anchorage(self, an):
        """The block that holds a cable's end. With `steps` it steps in towards its top on all four sides, with `lifts` it shows the days of its
        pouring as bands of two greys, and with `ribs` upright strips stand out of its long sides so many metres apart, up to its first step."""
        (s0, s1), half, y, inset = an["s"], an["half"], an["foot"], 0.0
        ribs, lifts = an.get("ribs"), an.get("lifts")
        proud = 0.4 if ribs else 0.0
        levels = [(an["top"] - down, inn) for down, inn in sorted(an.get("steps") or [], reverse=True)] + [(an["top"], None)]
        for k, (top, inn) in enumerate(levels):
            if k == 0 and ribs:
                for i in range(max(1, int((s1 - s0) // ribs))):
                    a = s0 + (i + 0.5) * (s1 - s0) / max(1, int((s1 - s0) // ribs)) - ribs * 0.2
                    for side in (-1, 1):
                        self.block("concrete", [a, a + ribs * 0.4], sorted([side * (half - proud), side * half]), [y, top - 1.0], None, sides="YzZ" + ("X" if side > 0 else "x"))
            cuts = np.arange(y, top, lifts).tolist() + [top] if lifts else [y, top]
            for j in range(len(cuts) - 1):
                if cuts[j + 1] - cuts[j] < 1e-6: continue
                self.block("concrete_b" if lifts and j % 2 else "concrete", [s0 + inset, s1 - inset], [-half + proud + inset, half - proud - inset], [cuts[j], cuts[j + 1]], None,
                           sides="xXzZ" + ("Y" if j == len(cuts) - 2 else ""))
            y = top
            if inn is not None: inset = inn

    def arch(self, a):
        s0, s1 = a["s"]
        n = a.get("panels", 12)
        tr = self.sheet["deck"]["truss"]
        half = tr["half"]
        joints = np.linspace(s0, s1, n + 1)
        x = (joints - s0) / (s1 - s0)
        top = a["spring"] + (a["crown"] - a["spring"]) * 4 * x * (1 - x)
        deep = a["deep"][1] + (a["deep"][0] - a["deep"][1]) * 4 * x * (1 - x)
        low = top - deep
        for i in range(n + 1):
            s = joints[i]
            for side in (-half, half):
                if i < n:
                    b = joints[i + 1]
                    self.bar([s, side, top[i]], [b, side, top[i + 1]], 1.1, 1.0)
                    self.bar([s, side, low[i]], [b, side, low[i + 1]], 1.1, 1.0)
                    if i % 2: self.bar([s, side, low[i]], [b, side, top[i + 1]], 0.5)
                    else: self.bar([s, side, top[i]], [b, side, low[i + 1]], 0.5)
                self.bar([s, side, low[i]], [s, side, top[i]], 0.5)
                under = float(self.truss_low(s))
                if under - top[i] > 0.8: self.bar([s, side, top[i]], [s, side, under], 0.7)
            self.bar([s, -half, top[i]], [s, half, top[i]], 0.6)
            self.bar([s, -half, low[i]], [s, half, low[i]], 0.6)
            if i < n and i % 2 == 0:
                self.bar([s, -half, low[i]], [joints[i + 1], half, low[i + 1]], 0.4)
                self.bar([s, half, low[i]], [joints[i + 1], -half, low[i + 1]], 0.4)

    def bent(self, b):
        s, half = b["s"], self.sheet["deck"]["truss"]["half"]
        top = float(self.truss_low(s))
        for side in (-half, half):
            self.bar([s, side, b["foot"]], [s, side, top], 1.3)
        n = max(1, round((top - b["foot"]) / (2 * half)))
        ys = np.linspace(b["foot"], top, n + 1)
        for y0, y1 in zip(ys, ys[1:]):
            self.bar([s, -half, y0], [s, half, y1], 0.45)
            self.bar([s, half, y0], [s, -half, y1], 0.45)
            self.bar([s, -half, y1], [s, half, y1], 0.6)
        self.block("concrete", [s - 1.5, s + 1.5], [-half - 1.5, half + 1.5], [b["foot"] - 3, b["foot"]], s, sides="xXYzZ")

    def lamp_posts(self):
        l = self.sheet.get("lamps")
        if not l: return
        d = self.sheet["deck"]
        s = l.get("from", d["ends"][0] + l["step"] / 2)
        while s < d["ends"][1]:
            y = float(self.road(s))
            for side in (-1, 1):
                t = side * (d["edge"] - 0.4)
                self.strand(at(s, t, y), at(s, t, y + l["high"]), 0.11)
                self.strand(at(s, t, y + l["high"]), at(s, t - side * 1.6, y + l["high"] + 0.35), 0.07)
                self.lamps.append(at(s, t - side * 1.6, y + l["high"] + 0.2).round(2).tolist())
                self.light(self.lamps[-1], 0.28, "lamp")
            s += l["step"]

    # ---- all of it
    def make(self):
        sh = self.sheet
        self.deck()
        hung = self.cables()
        for tw in sh["towers"]: self.tower(tw)
        for p in sh.get("pylons", []): self.pylon(p)
        for a in sh.get("arches", []): self.arch(a)
        for b in sh.get("bents", []): self.bent(b)
        for an in sh.get("anchorages", []): self.anchorage(an)
        self.lamp_posts()
        towers = sorted(sh["towers"], key=lambda t: t["s"])
        mid = (towers[0]["s"] + towers[-1]["s"]) / 2
        tr = sh["deck"].get("truss")
        self.measures = {
            "main_span": round(towers[-1]["s"] - towers[0]["s"], 3) if len(towers) > 1 else None,
            "tower_top": max(t["top"] for t in towers),
            "tower_over_road": round(towers[0]["top"] - float(self.road(towers[0]["s"])), 3),
            "cables_apart": sh["cable"]["apart"],
            "road_at_middle": round(float(self.road(mid)), 3),
            "underside_at_middle": round(float(self.road(mid)) - (tr["low"] + tr.get("chord", 1.0) / 2 if tr else sh["deck"].get("slab", 0.5)), 3),
            "cable_at_middle": round(float(self.cable(mid)), 3),
            "hangers": hung,
        }
        return self

    def strand_rows(self, colours, strands=None):
        """Two triangles a strand. A point knows which way its strand runs (its normal), which side of it it is and how thick the strand is."""
        strands = self.strands if strands is None else strands
        n = len(strands)
        p, axis, uv = np.zeros((n * 4, 3)), np.zeros((n * 4, 3)), np.zeros((n * 4, 8))
        for i, (a, b, r, finish, lit) in enumerate(strands):
            rgb = [int(colours[finish][k:k + 2], 16) / 255 for k in (1, 3, 5)]
            p[i * 4:i * 4 + 4] = [a, a, b, b]
            axis[i * 4:i * 4 + 4] = unit(b - a)
            uv[i * 4:i * 4 + 4, 0] = [-1, 1, -1, 1]
            uv[i * 4:i * 4 + 4, 1] = [0, 0, 1, 1]
            uv[i * 4:i * 4 + 4, 2] = r
            uv[i * 4:i * 4 + 4, 3] = lit
            uv[i * 4:i * 4 + 4, 4:8] = [*rgb, 1.0]
        if self.approach:
            self.approach.fit(p)
            # The billboard shader needs the chord direction, not a surface normal.
            axis[:] = np.repeat(unit(p[2::4] - p[::4]), 4, axis=0)
        base = np.arange(n)[:, None] * 4
        faces = np.concatenate([base + [0, 1, 2], base + [1, 3, 2]])
        return p, axis, uv, faces


def build(sheet, out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    colours = {**FINISHES, **sheet.get("finishes", {})}
    made = Hung(sheet).make()
    if made.approach and made.lamps:
        lamps = np.asarray(made.lamps, float)
        made.approach.fit(lamps)
        made.lamps = lamps.round(2).tolist()
    groups, total = {}, 0
    for name, mesh in (*made.solid.items(), ("bars", made.bars)):
        rows = plain(mesh.merged(), colours)
        if not rows: continue
        if made.approach:
            for p, n, _, _ in rows.values():
                made.approach.fit(p, n)
        groups[name] = [(finish, p, n, uv, f, None) for finish, (p, n, uv, f) in rows.items()]
        total += sum(len(r[4]) for r in groups[name])
    if made.strands:
        p, axis, uv, faces = made.strand_rows(colours)
        groups["strands"] = [("strand", p, axis, uv, faces, None)]
        total += len(faces)
    reach = 0.0
    if made.bars_far:
        p, axis, uv, faces = made.strand_rows(colours, made.bars_far)
        groups["bars_far"] = [("strand", p, axis, uv, faces, None)]
        # From how far the boxes give way to their strands: a bar half a metre thick is a dot of the screen at about a kilometre.
        reach = round(float(np.linalg.norm(p.max(0) - p.min(0)) / 2 + sheet.get("reach", 250.0)), 1)
    size = write(out / "bridge.glb.bin", groups)
    every = np.concatenate([r[1] for rows in groups.values() for r in rows])
    book = dict(version=1, made=MADE, file="bridge.glb.bin", nodes=list(groups), triangles=total, strands=len(made.strands), bytes=size, reach=reach,
                box=[every.min(0).round(2).tolist(), every.max(0).round(2).tolist()], measures=made.measures, lamps=made.lamps, beacons=made.beacons)
    (out / "suspension.json").write_text(json.dumps(book, separators=(",", ":")) + "\n")
    return book


if __name__ == "__main__":
    if len(sys.argv) != 3: raise SystemExit(__doc__)
    book = build(json.loads(Path(sys.argv[1]).read_text()), sys.argv[2])
    print(sys.argv[2], book["triangles"], "triangles,", book["strands"], "strands,", book["bytes"], "bytes", json.dumps(book["measures"]))

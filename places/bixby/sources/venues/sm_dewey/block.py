"""The bend of Dewey Street from plan.py, the county's outlines and a laser survey, with the sun of three hours and the sky baked in:

    block.py ATUM SURVEY OUT [draft]

SURVEY holds ground.npy, top.npy, points.npz, outlines.json and photo.webp, see README.md. OUT gets block.glb, block.json, land.jpg (colours of
the ground), kinds.png (which ground it is), shade.png (morning, noon, evening, sky) and ground.bin (heights for walkers).
Everything is drawn in the plan's metres and turned into the room's frame at the end.
"""
import json
import sys
import time
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from shapely import constrained_delaunay_triangles
from shapely.geometry import Point, Polygon

sys.path[:0] = [sys.argv[1], str(Path(__file__).resolve().parents[1])]
import bend  # noqa: E402
import plan as P  # noqa: E402
from tools.houses import homes as builder, massing, plain, yard  # noqa: E402
from tools.kerbside import light as daylight, paint, things  # noqa: E402
from tools.kerbside.mesh import Mesh, unit, write  # noqa: E402

HALF, CELL = 75.0, 0.25
LIP = 0.14
HOURS, LATITUDE, DECLINATION = (8.1, 12.5, 16.8), 34.01, 20.0
LANDPIX, SHADEPIX = 3072, 1536
MINE = 18  # my own house among the county's outlines


def raster(rings, n=600, soft=False):
    """1 inside of rings of (x, z)."""
    out = np.zeros((n, n), "u1")
    for r in rings:
        cv2.fillPoly(out, [np.round((np.array(r, float) + HALF) / (2 * HALF) * n * 16 - 8).astype("i4")], 255, cv2.LINE_AA if soft else cv2.LINE_8, 4)
    return out.astype("f4") / 255 if soft else out > 0


class Land:
    """Heights: the laser's, but level and sharp where a kerb is."""

    def __init__(self, survey):
        ground = np.load(survey / "ground.npy").astype("f8") - P.FLOOR
        c = paint.curve
        self.south, self.north, self.east = c(P.KERB_SOUTH), c(P.KERB_NORTH), c(P.KERB_EAST)
        self.cross_n, self.cross_s = c(P.KERB_CROSS_N), c(P.KERB_CROSS_S)
        far = 90.0
        self.lands = [
            np.r_[self.south, [(far, far), (-far, far), (-far, 42)]],
            np.r_[self.north, [(-far, -9), (-far, -far), (far, -far)]],
            np.r_[self.east, [(far, -74), (far, -27)], self.cross_n],
            np.r_[self.cross_s, [(far, 62), (far, -13)]],
            np.r_[np.array(P.CORNER_WEST, float), [(-far, 0), (-far, 26)]],
        ]
        self.islands = [np.array(P.ISLAND_LONG, float), np.array(P.ISLAND_CORNER, float)]
        backs = [(self.south, P.BACK_SOUTH), (self.north, P.BACK_NORTH), (self.east, P.BACK_EAST), (self.cross_n, P.BACK_CROSS_N), (self.cross_s, P.BACK_CROSS_S)]
        self.walks = [(k, self.backed(k, c(b))) for k, b in backs]
        land = raster(self.lands)
        self.road = ~land
        walk = raster([np.r_[k, b[::-1]] for k, b in self.walks]) & land
        # The road's own surface, evened out over 3 m, carried on under the pavements.
        open_ = self.road & ~nd.binary_dilation(raster(self.islands), iterations=3)
        w = nd.gaussian_filter(open_.astype("f8"), 6)
        self.level = nd.gaussian_filter(np.where(open_, ground, 0), 6) / np.maximum(w, 1e-6)
        i = nd.distance_transform_edt(w < 0.35, return_distances=False, return_indices=True)
        self.level = nd.gaussian_filter(self.level[tuple(i)], 3)
        out, near = nd.distance_transform_edt(land & ~walk, return_indices=True)
        out *= CELL
        edge = (self.level + LIP + 0.02)[tuple(near)]
        # Behind the northern pavement the bank stands on a wall (bend.RETAIN).
        n = land.shape[0]
        north = raster([self.lands[1]]) & land
        x = (near[1] + 0.5) * CELL - HALF
        for a, b, tall in bend.RETAIN: edge = np.where(north & (x >= a) & (x < b), edge + tall - 0.04, edge)
        self.yard = edge * np.exp(-out / 1.6) + ground * (1 - np.exp(-out / 1.6))
        deep = nd.distance_transform_edt(land) * CELL
        under = self.level + np.clip((deep - 1.2) / 1.0, 0, 1) * (LIP - 0.03)
        self.base = np.where(land & ~walk, self.yard, np.where(land, under, self.level))
        self.feet = np.where(walk | raster(self.islands), self.level + LIP, self.base)
        self.pave = self.level + LIP
        # The ground is drawn in squares of a metre, which would climb through the pavement before the wall: it stays low for that long, and `bank` lies over it.
        y, x = (np.mgrid[:n, :n] + 0.5) * CELL - HALF
        fine = (np.abs(x) < 13.5) & (np.abs(z := y) < 13.5)     # there it is drawn in squares of 25 cm
        self.base = np.where(land & ~walk & ~fine & (out < 1.35) & (out > 0), self.level + LIP - 0.3, self.base)
        self.land, self.walk, self.ground = land, walk, ground

    @staticmethod
    def backed(kerb, back):
        """For each point of the kerb the nearest one of the back of the pavement, kept in turn."""
        i = np.maximum.accumulate(cKDTree(back).query(kerb)[1])
        return back[i]

    def of(self, field):
        def height(p):
            p = np.asarray(p, float).reshape(-1, 2)
            return nd.map_coordinates(field, [(p[:, 1] + HALF) / CELL - 0.5, (p[:, 0] + HALF) / CELL - 0.5], order=1, mode="nearest")

        return height


def within(m, half, names):
    """Cuts these finishes at the edge of the square, on the slant too, so that the town's own kerbs go on where mine end."""
    for name in names:
        done = []
        for p, n, uv, faces in m.parts[name]:
            at = np.c_[p, n, uv]
            for axis, sign in ((0, 1), (0, -1), (2, 1), (2, -1)):
                over = at[:, axis] * sign - half
                inside = (over[faces] <= 1e-9).sum(1)
                out = [faces[inside == 3]]
                for f in faces[(inside > 0) & (inside < 3)]:
                    ring = []
                    for i, j in zip(f, np.roll(f, -1)):
                        if over[i] <= 1e-9: ring.append(at[i])
                        if (over[i] <= 1e-9) != (over[j] <= 1e-9): ring.append(at[i] + (at[j] - at[i]) * over[i] / (over[i] - over[j]))
                    out.append(np.array([[0, k, k + 1] for k in range(1, len(ring) - 1)]) + len(at))
                    at = np.r_[at, ring]
                    over = np.r_[over, np.full(len(ring), -1.0)]
                faces = np.concatenate(out).astype("i8")
            if len(faces):
                used, faces = np.unique(faces, return_inverse=True)
                at = at[used]
                done.append((at[:, :3], unit(at[:, 3:6]), at[:, 6:], faces.reshape(-1, 3)))
        m.parts[name] = done


def flatten(land):
    """Ground next to houses stays below their sills, and the forecourt is as even as concrete is."""
    n = land.base.shape[0]
    x, z = (np.arange(n) + 0.5) * CELL - HALF, (np.arange(n) + 0.5) * CELL - HALF
    gx, gz = np.meshgrid(x, z)
    r = P.to_room(np.stack([gx, gz], -1))
    court = raster([P.FORECOURT])
    even = nd.gaussian_filter(land.base, 8)
    k = nd.gaussian_filter(court.astype("f8"), 2)
    before = (np.clip(1 - np.abs(r[..., 0] - 1.6) / 4.0, 0, 1) > 0) & (r[..., 1] > -2.4) & (r[..., 1] < 0.4)
    limit = np.where(before, 0.52 + np.clip(-r[..., 1] - 0.6, 0, 2) * 0.2, 9)
    for f in (land.base, land.feet):
        f[:] = np.minimum(f * (1 - k) + even * k, limit)
        # The porch lies two centimetres under the floor: one step up from the forecourt.
        step = np.exp(-np.maximum(np.abs(r[..., 0] + 3.0) - 1.2, 0) ** 2) * np.exp(-np.maximum(np.abs(r[..., 1] - 3.4) - 1.0, 0) ** 2)
        f[:] = f * (1 - step) + np.minimum(f, -0.13) * step


def meet(land, town, at=(436.5965, 13.73, 1229.8561), wide=7.0):
    """In the outermost metres the ground becomes that of the town, whose heights lie 8 m apart: a survey of every bump and a grid like that leave gaps between them, through which one sees the sky. `at` is the plan's middle there, and the height of my floor."""
    plan = json.loads(Path(town).read_text())
    w, n = plan["slope"], land.base.shape[0]
    x = (np.arange(n) + 0.5) * CELL - HALF
    gx, gz = np.meshgrid(x, x)
    s = nd.map_coordinates(np.reshape(w["y"], (w["rows"], w["columns"])), [(gz + at[2] - w["z"]) / w["cell"], (gx + at[0] - w["x"]) / w["cell"]], order=1) - at[1]
    k = np.clip((HALF - np.maximum(np.abs(gx), np.abs(gz)) - 0.6) / wide, 0, 1)
    k = k * k * (3 - 2 * k)
    block = land.land.astype(float) * plan["kerb"]
    for f, there in ((land.level, s), (land.base, s + np.where(land.walk, 0.0, block)), (land.feet, s + block), (land.pave, s + block)): f[:] = f * k + there * (1 - k)


def bank(m, land):
    """The first metres of soil behind the pavements, as fine as they need to be there. It is the ground's own finish and lies on it."""
    feet = land.of(land.feet)
    for side, back in ((-1, P.BACK_SOUTH), (-1, P.BACK_NORTH), (-1, P.BACK_EAST), (-1, P.BACK_CROSS_N), (-1, P.BACK_CROSS_S)):
        line = paint.curve(back)
        line = line[np.abs(line).max(1) < HALF - 0.2]
        inside = np.abs(line).max(1) < 13.0
        for part in np.split(line, np.nonzero(np.diff(inside.astype(int)))[0] + 1):
            if len(part) < 3 or np.abs(part).max(1).max() < 13.0: continue
            rows = []
            for o in (-0.02, 0.12, 0.4, 0.8, 1.2, 1.7, 2.3, 2.9):
                q = paint.beside(part, side * o)
                high = feet(paint.beside(part, side * max(o, 0.30)))
                rows.append(np.c_[q[:, 0], high + (0.012 if o < 2.5 else -0.25) - (0.03 if o < 0.1 else 0), q[:, 1]])
            p = np.stack(rows)
            keep = np.abs(p[..., [0, 2]]).max((0, 2)) < HALF
            if keep.sum() > 2: m.grid("ground", p[:, keep], p[:, keep][..., [0, 2]], (0, 1, 0))


def kerbs(m, land):
    level, base = land.of(land.level), land.of(land.base)
    drops = P.DROPS_SOUTH
    for n, (kerb, back) in enumerate(land.walks):
        lip = np.full(len(kerb), LIP)
        if n == 0:
            for a, b in drops:
                i, j = sorted(int(np.linalg.norm(kerb - np.array(p), axis=1).argmin()) for p in (a, b))
                at = np.arange(len(kerb)) * 0.5
                lip = np.minimum(lip, 0.02 + (LIP - 0.02) * np.clip(np.maximum(at[i] - at, at - at[j]) / 1.2 + 0, 0, 1))
        y0 = level(kerb)
        yb = np.maximum(base(back), y0 + LIP * 0.8)
        s = np.arange(len(kerb)) * 0.5
        inner = kerb + unit(back - kerb) * 0.15

        def line(p, y):
            return np.c_[p[:, 0], y, p[:, 1]]

        m.grid("concrete.kerb", np.stack([line(kerb, y0 - 0.06), line(kerb, y0 + lip - 0.015)]), np.stack([np.c_[s, s * 0], np.c_[s, s * 0 + 0.14]]), line(kerb - inner, 0 * s).mean(0))
        m.grid("concrete.kerb", np.stack([line(kerb, y0 + lip - 0.015), line(kerb + (inner - kerb) * 0.12, y0 + lip), line(inner, y0 + lip + 0.002)]),
               np.stack([np.c_[s, s * 0 + v] for v in (0.14, 0.16, 0.3)]), (0, 1, 0))  # fmt: skip
        wide = np.linalg.norm(back - inner, axis=1)
        rows = []
        for f in np.linspace(0, 1, 5):
            rise = lip + (LIP - lip) * np.clip(f / 0.6, 0, 1)
            rows.append((line(inner + (back - inner) * f, (y0 + rise) * (1 - f) + yb * f + 0.002), np.c_[s, f * wide]))
        rows.append((line(back, yb - 0.25), np.c_[s, wide + 0.25]))
        m.grid("concrete.walk", np.stack([r[0] for r in rows[:5]]), np.stack([r[1] for r in rows[:5]]), (0, 1, 0))
        m.grid("concrete.kerb", np.stack([r[0] for r in rows[4:]]), np.stack([r[1] for r in rows[4:]]), line(back - kerb, 0 * s).mean(0))
        # The gutter, half a metre of concrete before the kerb.
        paint.ribbon(m, "concrete.gutter", kerb, 0.0, 0.42, level, 0.004)
    for ring in land.islands:
        p = np.r_[ring, ring[:1]]
        p = paint.even(p, 0.5)
        middle = ring.mean(0)
        y = level(p)
        s = np.arange(len(p)) * 0.5
        area = np.sum(p[:-1, 0] * p[1:, 1] - p[1:, 0] * p[:-1, 1])
        out = paint.left(p) * (1 if area > 0 else -1)
        out = out if ((p + out * 0.1 - middle) ** 2).sum() > ((p - middle) ** 2).sum() else -out
        tops = [p - out * d for d in (0.0, 0.02, 0.18)]
        side = np.c_[out[:, 0], 0 * s, out[:, 1]]
        g = np.stack([np.c_[p[:, 0], y - 0.05, p[:, 1]], np.c_[p[:, 0], y + LIP, p[:, 1]]])
        i = np.arange(len(p) - 1)
        w = len(p)
        m.add("concrete.kerb", g.reshape(-1, 3), np.r_[side, side], np.r_[np.c_[s, 0 * s], np.c_[s, 0 * s + 0.15]], np.r_[np.c_[i, i + 1, i + w + 1], np.c_[i, i + w + 1, i + w]])
        m.grid("concrete.kerb", np.stack([np.c_[t[:, 0], y + LIP, t[:, 1]] for t in tops]), np.stack([np.c_[s, 0 * s + v] for v in (0, 0.02, 0.18)]), (0, 1, 0))
        m.area("concrete.walk", tops[-1][:-1], lambda q: level(q) + LIP - 0.005)


def lanes(m, land):
    """Paint and posts."""
    h, rng = land.of(land.level), np.random.default_rng(4)
    west_s = paint.stretch(land.south, (-59.5, 12.9), (31, 1))
    west_n = paint.stretch(land.north, (20.5, -40), (-75, -7.8))
    for side, whole, green, dashed in ((1, west_s, P.GREEN_SOUTH, P.DASHED_SOUTH), (2, west_n, P.GREEN_NORTH, P.DASHED_NORTH)):
        kerb = whole
        busy = [paint.stretch(kerb, a, b) for a, b in green + dashed]
        if side == 1:  # where the car stands there is no cycle lane
            k, n = P.to_plan(np.array(P.BAY["kerb"])), int(P.BAY["long"])
            i = int(np.linalg.norm(kerb - k, axis=1).argmin())
            busy.append(kerb[i - n : i + n + 1])
        spans = np.zeros(len(kerb), bool)
        for b in busy:
            i = int(np.abs(kerb - b[0]).sum(1).argmin())
            spans[i : i + len(b)] = True
        for a, b in green:
            paint.ribbon(m, "paint.green", paint.stretch(kerb, a, b), 0.45, 2.05, h, 0.005, 3)
        for a, b in dashed:
            paint.dashes(m, "paint.green", paint.stretch(kerb, a, b), 0.5, 2.0, h, 0.9, 0.95, 0.005)
        label, count = nd.label(~spans)
        for k in range(1, count + 1):
            run = kerb[label == k]
            if len(run) < 8:
                continue
            paint.buffer(m, "paint.white", run, 1.35, 2.15, h, every=3.0)
            s = np.arange(3, len(run) - 2, 6)
            for p in paint.beside(run, 1.75)[s]:
                lean = rng.normal(0, 0.02, 2) + (rng.normal(0, 0.14, 2) if rng.random() < 0.12 else 0)
                things.flex_post(m, p[0], float(h(p)[0]), p[1], lean=lean)
            if len(run) > 40:
                j = len(run) // 2 if side == 1 else len(run) // 3
                way = run[j + 1] - run[j - 1]
                way = way if side == 2 else -way * -1
                paint.cyclist(m, "paint.white", paint.beside(run, 0.9)[j], way, h)
                paint.arrow(m, "paint.white", paint.beside(run, 0.9)[j] + unit(way) * 2.3, way, h, size=0.65)
    for line in P.YELLOWS:
        c = paint.curve(line)
        for a in (-0.15, 0.05):
            paint.ribbon(m, "paint.yellow", c, a, a + 0.1, h)
    for line in (P.TURN_LANE, P.TURN_WEST):
        paint.ribbon(m, "paint.white", paint.curve(line), -0.075, 0.075, h)
    paint.arrow(m, "paint.white", (-9.6, -14.2), (1.0, -0.28), h, turn=-1)
    paint.arrow(m, "paint.white", (-42.2, 1.3), (-1.0, 0.18), h, turn=-1)


def rooms():
    """What one can walk through of my own house: under it there is no ground."""
    wing, main, front = (P.HOUSE["parts"][k]["box"] for k in P.WALKED)
    return wing, [main[0], main[1] - 0.06, main[2], 9.70], [front[0], front[1], front[2] + 0.06, main[1]]


def cut(p, n, uv, faces, box):
    """The ground without what lies under a box of my house: the bed before its window is higher than its floor. What is left of a triangle stays in
    its plane, so that it still meets its neighbours."""
    x0, z0, x1, z1 = box
    hole = Polygon(P.to_plan(np.array([[x0 + 0.03, z0 + 0.03], [x1 - 0.03, z0 + 0.03], [x1 - 0.03, z1], [x0 + 0.03, z1]])))
    a, b, c, d = hole.bounds
    corners = p[faces][:, :, [0, 2]]
    near = (corners[..., 0].max(1) > a) & (corners[..., 0].min(1) < c) & (corners[..., 1].max(1) > b) & (corners[..., 1].min(1) < d)
    q = []
    high = []
    for t, corner in zip(corners[near], p[faces][near]):
        left = Polygon(t).difference(hole)
        if left.area > 1e-6:
            new = [np.array(k.exterior.coords)[:3] for k in constrained_delaunay_triangles(left).geoms]
            q += new
            flat = np.c_[corner[:, [0, 2]] - corner[0, [0, 2]], np.ones(3)]
            slope = np.linalg.solve(flat, corner[:, 1])
            high += [np.c_[k - corner[0, [0, 2]], np.ones(3)] @ slope for k in new]
    q = np.array(q).reshape(-1, 2)
    more = np.c_[q[:, 0], np.concatenate(high), q[:, 1]]
    new = np.arange(len(q)).reshape(-1, 3) + len(p)
    cross = np.cross(more[1::3] - more[::3], more[2::3] - more[::3])[:, 1]
    new[cross < 0] = new[cross < 0][:, ::-1]
    return np.r_[p, more], np.r_[n, np.tile([0, 1.0, 0], (len(q), 1))], np.r_[uv, q], np.r_[faces[~near], new]


def ground(m, land):
    # Metre by metre, and four times as fine round the room, where soil meets walls under one's eyes.
    x = np.unique(np.r_[np.arange(-HALF, HALF + 0.5), np.arange(-14, 14.1, 0.25)])
    gx, gz = np.meshgrid(x, x)
    y = land.of(land.base)(np.c_[gx.ravel(), gz.ravel()]).reshape(gx.shape)
    m.grid("ground", np.stack([gx, y, gz], -1), np.stack([gx, gz], -1), (0, 1, 0))
    for box in rooms():
        m.parts["ground"] = [cut(*m.parts["ground"][0], box)]
    # Beyond the square lies the town, which has its own ground.


def houses(m, land, survey, photo):
    """My own house as plan.py has it. Those round it are bend.houses; here only what stops feet at their walls."""
    rows = json.load(open(survey / "outlines.json"))["features"]
    d = np.load(survey / "points.npz")
    x, z = (d["lon"] - P.ORIGIN[0]) * 92260, (P.ORIGIN[1] - d["lat"]) * 110920
    good = (d["nth"] == 1) & ~np.isin(d["kind"], (7, 18)) & ~massing.leafy(x, z, d["z"], d["nth"])
    p = np.c_[x, z][good]
    high = d["z"][good] - P.FLOOR - land.of(land.ground)(p)
    tree = cKDTree(p)
    outlines, solid = [], []
    ring_of = lambda k: (np.array(rows[k]["geometry"]["coordinates"][0])[:-1] - P.ORIGIN) * (92260, -110920)  # noqa: E731
    ring = ring_of(MINE)
    c = np.median(photo[raster([np.array(Polygon(ring).buffer(-0.8).exterior.coords)], photo.shape[0])], 0)
    tone = ((c / 255) ** 2.2 * 0.5).tolist()
    look = {a: b for a, b in P.HOUSE_LOOK.items()} | dict(wall="wall.22", roof="roof.22", flat="flat.22")
    look.setdefault("step", 0.7)
    solid += [dict(ring=r.tolist(), low=round(a, 2), high=round(b, 2), mine=True) for r, a, b in plain.build(m, P.HOUSE, 0.0, look)]
    outlines.append(ring)
    for k in bend.AROUND:
        ring = ring_of(k)
        outlines.append(ring)
        base = float(np.median(land.of(land.ground)(ring)))
        solid += [dict(ring=r.tolist(), low=round(a, 2), high=round(b, 2), mine=False) for r, a, b in plain.build(Mesh(), massing.house(ring, tree, high, roofs=dict(steep=0.7, lean=0.25, eave=2.0)), base, {})]
    panels(m)
    return outlines, {"wall.22": (0.79, 0.75, 0.66), "roof.22": tone, "flat.22": tone}, solid


def panels(m):
    """Sun panels on my own roof."""
    main = P.HOUSE["parts"][1]
    slope = main["rise"] / ((main["box"][3] - main["box"][1]) / 2)
    for px, pz, wide, deep in P.PANELS:
        count = max(2, round(wide / 1.0))
        for i in range(count):
            for j in range(max(1, round(deep / 1.65))):
                cx, z0 = px - wide / 2 + (i + 0.5) * wide / count, pz - deep / 2 + j * 1.68
                ring = [(cx - 0.49, z0), (cx + 0.49, z0), (cx + 0.49, z0 + 1.6), (cx - 0.49, z0 + 1.6)]
                y = [main["eave"] + slope * (q - main["box"][1]) + 0.2 for _, q in ring]
                g = P.to_plan(np.array(ring))
                q = [np.array([a[0], v, a[1]]) for a, v in zip(g, y)]
                n = np.cross(q[1] - q[0], q[3] - q[0])
                n = n if n[1] > 0 else -n
                m.quad("panel", *q, n, step=9)
                for a, b in zip(q, q[1:] + q[:1]):
                    m.quad("metal.steel", a - [0, 0.05, 0], b - [0, 0.05, 0], b, a, np.cross(b - a, [0, 1, 0]) * np.sign(np.cross(b - a, [0, 1, 0]) @ (a - np.mean(q, 0))), step=9)


def dress(m, h):
    """What hangs on my own house and stands beside it. No survey shows such things: they are invented, of the kinds every house here has."""
    turn = P.HOUSE["yaw"]

    def at(x, z, y=None):
        q = P.to_plan(np.array([x, z], float))
        return np.array([q[0], float(h(q)[0]) if y is None else y, q[1]])

    x0, z0, x1, _ = P.HOUSE["parts"][0]["box"]
    yard.gable_vent(m, at((x0 + x1) / 2, z0, 2.80), turn + np.pi)
    west, front = P.HOUSE["parts"][4]["box"][:2]
    yard.gable_vent(m, at((west + x0) / 2, front, 2.72), turn + np.pi)
    lights = [yard.lantern(m, at(west, 4.05, 1.72), turn - np.pi / 2), yard.lantern(m, at(west, 0.10, 1.78), turn - np.pi / 2)]
    foot = at(west, 5.84)  # behind the fence: its shoe would lie across the slabs
    yard.downspout(m, foot, 2.36 - foot[1], turn - np.pi / 2, reach=0.40)
    yard.meter(m, at(west, 6.15, 1.35), turn - np.pi / 2, glass="pane.blind", up=1.0)
    solid = []
    for x, z, lean, body, size in P.BINS:
        q = at(x, z)
        yard.wheeled_bin(m, q, turn + np.pi + lean, body, **size)
        ring = [P.to_plan(np.array([x + a, z + b])).tolist() for a, b in ((-0.37, -0.33), (0.37, -0.33), (0.37, 0.33), (-0.37, 0.33))]
        solid.append(dict(ring=ring, low=round(q[1], 2), high=round(q[1] + 1.08, 2), mine=False))
    return lights, solid


def bed(m, h):
    """The low wall that holds the bed before the window."""
    wall = paint.even(np.array(P.BED_WALL, float), 0.5)
    for a, b in zip(wall, wall[1:]):
        y0, y1 = (float(max(h(q + (0.6, -0.25))[0], h(q + (0.9, -0.45))[0])) + 0.07 for q in (a, b))
        d = unit(b - a) @ np.array([[0, 1], [-1, 0]]) * 0.075
        for s in (-1, 1):
            m.quad("bed.wall", *(np.array([q[0], y, q[1]]) for q, y in ((a + d * s, -0.6), (b + d * s, -0.6), (b + d * s, y1), (a + d * s, y0))), (d[0] * s, 0, d[1] * s), step=0.5)
        m.quad("concrete.kerb", *(np.array([q[0], y, q[1]]) for q, y in ((a - d * 1.15, y0), (b - d * 1.15, y1), (b + d * 1.15, y1), (a + d * 1.15, y0))), (0, 1, 0), step=0.5)


def poles(m, land):
    h, seats, low = land.of(land.feet), [], []
    for i, p in enumerate(P.POLES):
        x, z = p["at"]
        y = float(h((x, z))[0])
        got = things.pole(m, x, y, z, p["tall"], p["arm"], p["arms"])
        d = unit(np.array(p["arm"]))
        seats.append([w for arm in got for w in (arm if len(arm) < 4 else [arm[0], arm[1], arm[3]])])
        low.append([np.array([x - d[1] * (0.2 + o), y + v, z + d[0] * (0.2 + o)]) for v, o in p["lines"]])
        if i in (1, 2):
            things.drum(m, x, y, z, 13.2, (-d[1], d[0]))
    for a, b in P.SPANS:
        for u, v in zip(seats[a], seats[b]):
            things.wire(m, u, v)
        for u, v in zip(low[a], low[b]):
            things.wire(m, u, v, 0.022, 0.024 if u[1] < 15 else 0.015)
    # To the houses: the line that feeds a roof. Inferred, every house here has one.
    for a, to in ((1, (3.2, 3.6)), (2, (21.0, 4.5)), (2, (26.0, 14.0)), (0, (-34.0, 19.6))):
        end = np.array([to[0], 3.9 + float(h(to)[0]), to[1]])
        things.wire(m, low[a][0], end, 0.03, 0.013)
    lights = [things.street_lamp(m, *l["at"][:1], float(h(l["at"])[0]), l["at"][1], l["tall"], l["to"]) for l in P.LAMPS]
    return [l.tolist() for l in lights]


def planting(land, survey, outlines):
    """Crowns and bushes where the laser saw something high that is no house, each of the kind that bend.kind_of finds for it, and the rows that one sees along the street: [(kind, x, z, turn, size, height)]."""
    top, g = np.load(survey / "top.npy").astype("f8") - P.FLOOR, land.ground
    c = np.nan_to_num(top - g)
    c = nd.median_filter(c, 5)
    taken = nd.binary_dilation(raster([np.array(Polygon(r).buffer(0.8, join_style=2).exterior.coords) for r in outlines]), iterations=2) | (land.road & ~raster([P.ISLAND_LONG]))
    n = 600
    gx, gz = np.meshgrid((np.arange(n) + 0.5) * CELL - HALF, (np.arange(n) + 0.5) * CELL - HALF)
    for p in P.POLES + P.LAMPS:
        taken |= (np.hypot(gx - p["at"][0], gz - p["at"][1]) < 1.0) & (c > 7)
    taken |= np.hypot(gx - P.TANK["at"][0], gz - P.TANK["at"][1]) < P.TANK["rim"] + 1.6
    taken |= raster(P.CONCRETE)
    rng = np.random.default_rng(9)
    out, kept = bend.rows(land, rng)
    taken |= raster([np.array(q.exterior.coords) for q in getattr(kept, "geoms", [kept])])
    taken |= (gx > -3) & (gx < 24) & (gz > -46) & (gz < -24)  # under the figs nothing grows high
    c = np.where(taken, 0, c)
    walk = land.walk
    # How green and how dry it is: the photograph of 2024, 0.3 m a point, with its infrared.
    seen = nd.gaussian_filter(np.load(survey / "looks.npz")["y2024"].astype("f4"), (2, 2, 0))
    green = (seen[..., 3] - seen[..., 0]) / np.maximum(seen[..., 3] + seen[..., 0], 1)
    red = seen[..., 0] / np.maximum(seen[..., 1], 1)
    some = cv2.resize((c > 1).astype("f4"), seen.shape[1::-1]) > 0.5
    lush, dry = np.quantile(green[some], 0.62), np.quantile(red[some], 0.90)
    # How far a place lies from the pavements and the road, and where that grows: nothing leans through the fences and walls at their backs.
    open_ = nd.distance_transform_edt(~(walk | land.road)) * CELL
    gone_z, gone_x = np.gradient(nd.gaussian_filter(open_ - nd.distance_transform_edt(walk | land.road) * CELL, 2))
    s = nd.gaussian_filter(c, 1.2)
    while True:
        i = np.unravel_index(s.argmax(), s.shape)
        h = float(s[i])
        if h < 0.6 or len(out) > 900:
            break
        h = min(h, 13.0)
        x, z = gx[i], gz[i]
        # Round the frame stands nothing higher than a man and a half: what the laser has above that there is the frame.
        if np.hypot(x - P.TANK["at"][0], z - P.TANK["at"][1]) < P.TANK["rim"] + 4: h = min(h, 2.6)
        if walk[i] and h < 2.0:
            s[i] = 0
            continue
        k = tuple(np.clip((np.array([z, x]) + HALF) / (2 * HALF) * seen.shape[0], 0, seen.shape[0] - 1).astype(int))
        kind = bend.kind_of(x, z, h, red[k] > dry, green[k] > lush, rng)
        own, reach = bend.OWN[kind]
        size = h / own * rng.uniform(0.95, 1.08)
        px, pz = float(x), float(z)
        clear = (0.9 if kind in ("gum", "lime", "ficus") else 0.92 * reach * size) + 0.25
        for _ in range(24):
            j = tuple(np.clip((np.array([pz, px]) + HALF) / CELL, 0, n - 1).astype(int))
            if open_[j] >= clear: break
            g_ = np.array([gone_x[j], gone_z[j]])
            px, pz = np.array([px, pz]) + 0.25 * g_ / max(np.hypot(*g_), 1e-6)
        out.append((kind, float(px), float(pz), float(rng.uniform(0, 6.28)), size, h))
        s[np.hypot(gx - x, gz - z) < max(0.62, 0.74 * reach * size)] = 0
    # The beds before my own windows and along its wall, and what grows there is low: the laser saw nothing. Kinds and places are invented.
    for kind, size, spots in P.BEDS:
        for x, z in spots:
            q = P.to_plan(np.array([x, z]))
            out.append((kind, float(q[0]), float(q[1]), float(rng.uniform(0, 6.28)), size * float(rng.uniform(0.85, 1.15)), 0.5))
    inner, put = Polygon(P.BED).buffer(-0.32), []
    a, b, c_, d = inner.bounds
    for q in rng.uniform((a, b), (c_, d), (900, 2)):
        if len(put) < 34 and inner.contains(Point(q)) and all(np.hypot(*(q - o)) > 0.42 for o in put):
            put.append(q)
            kind, size = ("garden", rng.uniform(0.16, 0.27)) if rng.random() < 0.55 else ("scrub", rng.uniform(0.18, 0.37))
            out.append((kind, float(q[0]), float(q[1]), float(rng.uniform(0, 6.28)), float(size), 0.5))
    # The dry slope opposite: low growth where the photograph has it between the bushes the laser saw. How many is a guess.
    for x, z in rng.uniform((-74, -60), (20, -12), (1800, 2)):
        i = int((z + HALF) / CELL), int((x + HALF) / CELL)
        if land.land[i] and not walk[i] and (not taken[i] or x > -3) and c[i] < 0.5 and rng.random() < 0.55:
            out.append(("scrub" if rng.random() < 0.93 else "rust", float(x), float(z), float(rng.uniform(0, 6.28)), float(rng.triangular(0.16, 0.24, 0.62)), 0.7))
    return out


def bare(land):
    """The ground as fine as its survey, for shadows: the drawn one is coarser and would throw teeth."""
    n = land.base.shape[0]
    v = (np.arange(n) + 0.5) * CELL - HALF
    gx, gz = np.meshgrid(v, v)
    p = np.stack([gx, land.base - 0.02, gz], -1).reshape(-1, 3)
    i = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)).ravel()
    return p[np.r_[np.c_[i, i + n, i + 1], np.c_[i + 1, i + n, i + n + 1]]]


def crowns(plants, land):
    """Leaves as loose squares, so that a baked shadow has holes as a crown has."""
    rng, out, h = np.random.default_rng(2), [], land.of(land.feet)
    for kind, x, z, _, size, high in plants:
        if high < 1.0:
            continue
        reach = bend.OWN[kind][1] * 0.95 * size
        n = int(np.clip(90 * reach**2, 60, 2600))
        d = unit(rng.normal(size=(n, 3)))
        r = rng.uniform(0.45, 1, n) ** 0.5
        low = {"ficus": 0.30, "lime": 0.40, "gum": 0.16}.get(kind, 0.03) * high
        mid = (high + low) / 2
        c = np.array([x, float(h((x, z))[0]) + mid, z]) + d * r[:, None] * [reach * 0.92, (high - low) / 2, reach * 0.92]
        a = unit(np.cross(d, rng.normal(size=(n, 3))))
        b = np.cross(d, a)
        s = np.clip(0.09 * reach, 0.09, 0.3)
        out.append(np.stack([np.stack([c - a * s - b * s, c + a * s - b * s, c + a * s + b * s], 1), np.stack([c - a * s - b * s, c + a * s + b * s, c - a * s + b * s], 1)], 1).reshape(-1, 3, 3))
    return np.concatenate(out)


def pictures(out, land, survey, photo, outlines, known, plants, rays, draft):
    """Colours, kinds and shade of the ground from above."""
    n = LANDPIX
    lin = (photo.astype("f4") / 255) ** 2.2
    size = photo.shape[0]
    at = lambda rings, soft=True, k=n: raster(rings, k, soft)  # noqa: E731
    road = 1 - at(land.lands)
    hard = np.max([at([r]) for r in P.CONCRETE], 0) * (1 - road)
    # Soil and dry grass: the photograph where nothing stands and no shadow lies, filled in elsewhere.
    c = np.nan_to_num(np.load(survey / "top.npy") - np.load(survey / "ground.npy"))
    covered = cv2.resize((nd.maximum_filter(c, 5) > 0.6).astype("f4"), (size, size)) > 0.2
    covered |= raster(outlines, size) | raster(land.lands, size) == 0
    covered |= cv2.resize(land.walk.astype("f4"), (size, size)) > 0.1
    covered |= raster(P.CONCRETE, size)
    covered |= lin.mean(-1) < 0.11
    # Pools and awnings are no soil.
    covered |= nd.binary_dilation(lin[..., 2] > lin[..., 0] * 1.04, iterations=4)
    w = nd.gaussian_filter((~covered).astype("f4"), 1.2)
    near = np.stack([nd.gaussian_filter(np.where(covered, 0, lin[..., i]), 1.2) for i in range(3)], -1) / np.maximum(w, 1e-4)[..., None]
    wide = nd.gaussian_filter((~covered).astype("f4"), 14)
    broad = np.stack([nd.gaussian_filter(np.where(covered, 0, lin[..., i]), 14) for i in range(3)], -1) / np.maximum(wide, 1e-4)[..., None]
    k = np.clip(w * 1.5, 0, 1)[..., None]
    soil = cv2.resize(near * k + broad * (1 - k), (n, n), interpolation=cv2.INTER_CUBIC) * 0.82
    rng = np.random.default_rng(1)

    def noise(sigma, seed):
        a = nd.gaussian_filter(np.random.default_rng(seed).normal(size=(n // 2, n // 2)).astype("f4"), sigma, mode="wrap")
        return cv2.resize(a / a.std(), (n, n))

    soil *= np.clip(1 + 0.13 * noise(1.0, 6) + 0.11 * noise(2.5, 1) + 0.09 * noise(12, 2), 0.3, 2)[..., None] * 0.86
    # Dry grass between the bushes: the photograph has it in patches too small for its pixels.
    grass = np.clip((noise(1.3, 21) + 0.8 * noise(5, 22) - 0.1) / 1.6, 0, 1)[..., None] * 0.6
    soil = soil * (1 - grass) + np.array([0.155, 0.132, 0.062]) * grass
    # From the street it is a brown soil under dead leaves, half as bright as the aerial photograph has it from straight above at noon.
    grey = soil.mean(-1, keepdims=True)
    soil = (0.35 * soil + 0.65 * grey * np.array([1.26, 0.95, 0.70])) * 0.50
    soil *= (1 - 0.30 * np.clip(noise(0.8, 23), 0, 2) * np.clip(noise(7, 24) + 0.6, 0, 1))[..., None]
    pix = 2 * HALF / n
    gx, gz = np.meshgrid((np.arange(n) + 0.5) * pix - HALF, (np.arange(n) + 0.5) * pix - HALF)
    # The road: bend.py says what was laid where. Stains, gutters and what the wind leaves in them are everybody's.
    edge = paint.curve(P.KERB_NORTH)
    north = cv2.resize(nd.distance_transform_edt(~raster([np.r_[edge, [(90, -90), (-90, -90)]]])).astype("f4") * CELL, (n, n))
    tar, crack = bend.road(gx, gz, noise, north, rng)
    far_s = cv2.resize(nd.distance_transform_edt(land.road).astype("f4") * CELL, (n, n))
    tracks = 0.045 * np.cos((far_s - 3.9) / 1.75 * 2 * np.pi) * np.clip((far_s - 2.4) / 0.6, 0, 1)
    dirt = np.exp(-np.maximum(far_s - 0.25, 0) / 0.35)
    tar = tar * (1 + tracks)[..., None]
    tar = tar * (1 - 0.45 * dirt[..., None]) + np.array([0.15, 0.125, 0.095]) * (0.45 * dirt * (0.7 + 0.3 * noise(1.5, 12)))[..., None]
    drip = np.zeros((n, n), "f4")
    for _ in range(420):
        i = rng.integers(0, n, 2)
        cv2.circle(drip, (int(i[0]), int(i[1])), int(rng.integers(1, 5)), float(rng.uniform(0.1, 0.4)), -1, cv2.LINE_AA)
    litter = np.zeros((n, n), "f4")
    for x, z in rng.uniform(-HALF, HALF, (60000, 2)):
        i, k = int((z + HALF) / pix), int((x + HALF) / pix)
        if rng.random() < 0.02 + 0.85 * dirt[i, k]: litter[i, k] = rng.uniform(0.3, 1)
    tar *= (1 - 0.35 * drip - 0.62 * crack)[..., None]
    tar = tar * (1 - 0.6 * litter[..., None]) + np.array([0.20, 0.145, 0.075]) * (0.6 * litter)[..., None]
    room = P.to_room(np.stack([gx, gz], -1))
    joint = np.exp(-(np.minimum(np.abs((room[..., 0] + 1.8) % 3.05 - 0), 3.05 - (room[..., 0] + 1.8) % 3.05) / 0.035) ** 2) + np.exp(-(np.minimum((room[..., 1] - 3.0) % 3.2, 3.2 - (room[..., 1] - 3.0) % 3.2) / 0.035) ** 2)
    slab = np.array([0.205, 0.194, 0.176])[None, None] * (1 + 0.07 * noise(14, 7) + 0.05 * noise(2, 8) - 0.24 * np.clip(joint, 0, 1))[..., None]
    oil = np.zeros((n, n), "f4")
    for px, pz, r in ((-6.4, 2.0, 0.34), (-6.9, 3.1, 0.2), (-6.2, 3.6, 0.13), (-4.2, 2.2, 0.24), (-4.6, 3.4, 0.16)):
        q = P.to_plan(np.array([px, pz]))
        oil = np.maximum(oil, np.exp(-((np.hypot(gx - q[0], gz - q[1]) * (1 + 0.25 * noise(2, 9)) / r) ** 2)))
    slab *= (1 - 0.45 * oil)[..., None]
    pave = at([P.PAVING_WEST])[..., None]
    slab = slab * (1 - pave) + np.array([0.30, 0.20, 0.15]) * pave * (1 + 0.1 * noise(2, 10))[..., None]
    hard = np.maximum(hard, pave[..., 0] * (1 - road))
    r, k = road[..., None], hard[..., None]
    colour = np.clip((soil * (1 - k) + slab * k) * (1 - r) + tar * r, 0, 1) ** (1 / 2.2)
    Image.fromarray((colour * 255 + 0.5).astype("u1")).save(out / "land.jpg", quality=88, subsampling=0)
    kinds = np.dstack([road, hard, np.clip(noise(5, 11) * 0.25 + 0.5, 0, 1)])
    Image.fromarray((kinds * 255 + 0.5).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(out / "kinds.png", optimize=True)
    # Shade.
    s = SHADEPIX // (4 if draft else 1)
    q = np.stack(np.meshgrid((np.arange(s) + 0.5) * 2 * HALF / s - HALF, (np.arange(s) + 0.5) * 2 * HALF / s - HALF), -1).reshape(-1, 2)
    y = land.of(land.feet)(q)
    gy, gxx = np.gradient(nd.gaussian_filter(land.feet, 2), CELL)
    n_ = unit(np.stack([-land.of(gxx)(q), np.ones(len(q)), -land.of(gy)(q)], -1))
    p = np.c_[q[:, 0], y + 0.02, q[:, 1]]
    light = np.concatenate([rays.light(p[i : i + 400000], n_[i : i + 400000], 6 if draft else 20, 2, i) for i in range(0, len(p), 400000)]).reshape(s, s, 4)
    # It is black under a house, and softened it would creep out from there: there the light of the nearest open spot goes on.
    under = raster([np.array(r)[:, [0, -1]] for k in known for r in k["outline"]], s)
    i = nd.distance_transform_edt(nd.binary_dilation(under, iterations=1), return_distances=False, return_indices=True)
    light = light[tuple(i)]
    light[..., 3] = cv2.bilateralFilter(nd.gaussian_filter(light[..., 3], 1.6).astype("f4"), 5, 0.15, 3)
    for i in range(3):
        light[..., i] = nd.gaussian_filter(light[..., i], 0.75)
    full = (np.clip(light, 0, 1) * 255 + 0.5).astype("u1") & 0xFC
    Image.fromarray(full | (full >> 6), "RGBA").save(out / "shade.png", optimize=True)
    return tar, slab


def finishes(looks, out=Path()):
    """Finish to {colour (linear), rough, map, relief, metres, glow}."""
    f = {
        "concrete.kerb": dict(rgb=(0.235, 0.228, 0.21), rough=0.9, map="concrete", metres=2.0),
        "concrete.walk": dict(rgb=(0.235, 0.229, 0.213), rough=0.9, map="walk", relief="concrete_n", metres=1.52),
        "concrete.gutter": dict(rgb=(0.205, 0.198, 0.182), rough=0.88, map="concrete", metres=2.0),
        "soil": dict(rgb=(0.23, 0.17, 0.115), rough=0.97, map="grit", metres=1.6),
        "paint.white": dict(rgb=(0.66, 0.66, 0.63), rough=0.6, worn=0.55), "paint.yellow": dict(rgb=(0.43, 0.215, 0.018), rough=0.6, worn=0.5), "paint.green": dict(rgb=(0.072, 0.172, 0.070), rough=0.85, worn=0.86),
        "post.white": dict(rgb=(0.72, 0.72, 0.69), rough=0.45), "post.band": dict(rgb=(0.86, 0.87, 0.88), rough=0.25), "post.foot": dict(rgb=(0.03, 0.03, 0.03), rough=0.7),
        "pole.wood": dict(rgb=(0.17, 0.125, 0.085), rough=0.95, map="grit", metres=0.7), "pole.iron": dict(rgb=(0.2, 0.2, 0.2), rough=0.6), "pole.glass": dict(rgb=(0.35, 0.33, 0.3), rough=0.2),
        "pole.drum": dict(rgb=(0.42, 0.43, 0.42), rough=0.5), "wire": dict(rgb=(0.02, 0.02, 0.02), rough=0.8),
        "lamp.steel": dict(rgb=(0.36, 0.37, 0.37), rough=0.5), "lamp.glass": dict(rgb=(0.8, 0.8, 0.78), rough=0.3, glow=(9.0, 6.6, 4.2)),
        "trim": dict(rgb=(0.74, 0.73, 0.69), rough=0.55), "window.frame": dict(rgb=(0.78, 0.78, 0.76), rough=0.4),
        "door": dict(rgb=(0.30, 0.12, 0.08), rough=0.45), "garage": dict(rgb=(0.68, 0.66, 0.61), rough=0.5), "garage.gap": dict(rgb=(0.12, 0.12, 0.11), rough=0.9), "wall.step": dict(rgb=(0.36, 0.34, 0.31), rough=0.9, map="concrete", metres=2.0),
        "pane.dark": dict(rgb=(0.012, 0.014, 0.016), rough=0.05, shine=0.9, glow=(1.5, 1.05, 0.6)), "pane.blind": dict(rgb=(0.36, 0.35, 0.32), rough=0.08, shine=0.9, glow=(0.0, 0.0, 0.0)),
        "bin.black": dict(rgb=(0.035, 0.036, 0.038), rough=0.55), "bin.blue": dict(rgb=(0.025, 0.07, 0.19), rough=0.55), "bin.green": dict(rgb=(0.045, 0.10, 0.05), rough=0.55),
        "bin.wheel": dict(rgb=(0.02, 0.02, 0.02), rough=0.8), "lantern": dict(rgb=(0.02, 0.019, 0.018), rough=0.5), "lantern.glass": dict(rgb=(0.55, 0.54, 0.5), rough=0.2, glow=(5.0, 3.4, 1.9)),
        "metal.steel": dict(rgb=(0.45, 0.46, 0.46), rough=0.4), "panel": dict(rgb=(0.012, 0.02, 0.055), rough=0.12, shine=0.8),
        "concrete.step": dict(rgb=(0.42, 0.405, 0.37), rough=0.9, map="concrete", metres=1.4), "cedar": dict(rgb=(0.33, 0.185, 0.105), rough=0.75, map="boards", metres=1.0),
        "pot.clay": dict(rgb=(0.42, 0.17, 0.085), rough=0.85), "pot.grey": dict(rgb=(0.30, 0.31, 0.31), rough=0.8), "iron": dict(rgb=(0.03, 0.03, 0.032), rough=0.5),
        "bed.wall": dict(rgb=(0.42, 0.39, 0.34), rough=0.92, map="stucco", relief="stucco_n", metres=1.2),
    }  # fmt: skip
    f.update(bend.looks())
    for name, rgb in looks.items():
        if name.startswith("wall"): f[name] = dict(rgb=rgb, rough=0.92, map="stucco", relief="stucco_n", metres=1.2)
        elif name.startswith("roof"): f[name] = dict(rgb=rgb, rough=0.95, map="shingle", relief="shingle_n", metres=2.0)
        else: f[name] = dict(rgb=rgb, rough=0.95, map="grit", metres=3.0)
    for v in f.values():
        for word in ("map", "relief"):
            if word in v:
                folder = "game/data/story/sm_dewey" if v[word] in ("grit", "walk", "shingle", "shingle_n", "blocks", "blocks_n") else "game/story/places/sm_dewey"
                v[word] = f"res://{folder[5:]}/{v[word]}.{'jpg' if word == 'map' else 'png'}"
        if "map" in v:
            file = Path(v["map"].replace("res://", "game/"))
            a = np.asarray(Image.open(out / file.name if (out / file.name).is_file() else file).convert("RGB"), "f4") / 255
            v["mean"] = [round(float(c), 4) for c in (a**2.2).mean((0, 1))]
    return {k: dict(rgb=[round(float(c), 4) for c in v.pop("rgb")], **v) for k, v in f.items()}


def around_(out, d):
    """The houses round the bend in the room's frame, for addons/anka_world/architecture/homes.gd."""
    palette, picture = builder.paints([d])
    groups = {}
    for name, mesh in (("bend/base", d.base), ("bend/fine", d.fine)):
        rows = []
        for finish, (p, n, uv, f) in d.surfaces(mesh, palette, picture.shape[0]).items():
            q, k = P.to_room(p[:, [0, 2]]), P.to_room(n[:, [0, 2]] + P.ZERO)
            rows.append((finish, np.c_[q[:, 0], p[:, 1], q[:, 1]], np.c_[k[:, 0], n[:, 1], k[:, 1]], uv, f, None))
        groups[name] = rows
    (out / "homes.json").write_text(json.dumps(dict(version=1, palette=picture.ravel().tolist(), walls=[]), separators=(",", ":")))
    return write(out / "homes.glb.bin", groups)


def in_court(plant):
    """Whether it would grow in the addition or in the passage, which stand where the survey has an open forecourt."""
    x, z = P.to_room(np.array(plant[1:3]))
    return -9.8 < x < -1.9 and -0.2 < z < 5.8


def main():
    clock = time.time()
    survey, out, draft = Path(sys.argv[2]), Path(sys.argv[3]), "draft" in sys.argv
    out.mkdir(parents=True, exist_ok=True)
    photo = np.asarray(Image.open(survey / "photo.webp").convert("RGB"))
    land = Land(survey)
    flatten(land)
    meet(land, "game/data/story/sm/town.json")
    m = Mesh()
    kerbs(m, land), lanes(m, land)
    within(m, HALF, list(m.parts))
    ground(m, land), bank(m, land)
    outlines, looks, solid = houses(m, land, survey, photo)
    lights = poles(m, land)
    import passage

    # Nobody is to stand on the hill's ground inside the rooms.
    v = (np.arange(land.feet.shape[0]) + 0.5) * CELL - HALF
    r = P.to_room(np.stack(np.meshgrid(v, v), -1))
    inside = (r[..., 0] > -7.7) & (r[..., 0] < 5.3) & (r[..., 1] < 9.8) & ((r[..., 1] > 4.0) | ((r[..., 0] > -7.4) & (r[..., 0] < -1.95) & (r[..., 1] > 0.3)))
    land.feet[:] = np.where(inside, np.minimum(land.feet, -0.13), land.feet)
    passage.windows(m)

    h = land.of(land.feet)
    porch, bins = dress(m, h)
    pots, more = passage.draw(m, h)
    solid += bins + more
    bed(m, h)
    solid += bend.draw(m, land, LIP)
    def soil(x, z):
        """The ground at a wall's foot: the lowest within a step of it, so that no wall ends in the air where the land falls away."""
        q = np.stack([np.asarray(x, float).ravel(), np.asarray(z, float).ravel()], -1)
        return np.min([land.of(land.feet)(q + o) for o in ((0, 0), (0.8, 0), (-0.8, 0), (0, 0.8), (0, -0.8))], 0) - 0.06

    around, known = bend.houses(survey, soil)
    plants = [q for q in planting(land, survey, outlines) if not in_court(q)] + [q[:6] for q in pots]
    stood = {(q[1], q[2]): q[6] for q in pots}  # what grows in a pot stands higher than the ground
    parts = passage.clear(m.merged())
    bend.blocks(out)
    finish = finishes(looks, out)
    parts, sheet, folded = bend.fold(parts, finish, bend.signs())
    Image.fromarray(sheet, "RGBA").save(out / "things.png", optimize=True)
    print(f"drawn {time.time() - clock:.0f} s: {m.triangles():,} triangles, {len(parts)} finishes, {len(plants)} plants")
    solid_tris = np.concatenate([p[f] for name, (p, _, _, f) in parts.items() if not name.startswith(("paint", "wire", "concrete.gutter", "ground", "link", "blades"))] + [p[f] for p, _, _, f in around.base.merged().values()] + [bare(land)])
    cars = []
    for (x, z), yaw, model, tone in P.CARS:
        c = Mesh()
        c.box("car", (x, float(h((x, z))[0]) + 0.85, z), (4.6, 1.2, 1.85), np.radians(yaw), step=9)
        p, _, _, f = c.merged()["car"]
        cars.append(p[f])
    rays = daylight.Rays(np.concatenate([solid_tris, crowns(plants, land), *cars]), LATITUDE, DECLINATION, HOURS)
    baked = {}
    for name, (p, n, uv, f) in parts.items():
        if name == "ground": light = None
        elif name == "wire": light = np.ones((len(p), 4), "f4")
        elif name == "link": light = rays.light(p, np.tile([0, 1.0, 0], (len(p), 1)), 12 if draft else 48, 1 if draft else 4)
        else: light = rays.light(p, n, 12 if draft else 64, 1 if draft else 6)
        q = P.to_room(p[:, [0, 2]])
        k = P.to_room(n[:, [0, 2]] + P.ZERO)
        baked[name] = (np.c_[q[:, 0], p[:, 1], q[:, 1]], np.c_[k[:, 0], n[:, 1], k[:, 1]], uv, f, light)
    print(f"points lit {time.time() - clock:.0f} s")
    pictures(out, land, survey, photo, outlines, known, plants, rays, draft)
    print(f"ground lit {time.time() - clock:.0f} s")
    size = write(out / "block.glb.bin", {"Block": [(name, *baked[name]) for name in sorted(baked)]})
    size += around_(out, around)
    np.round(land.feet[::2, ::2] * 1000).astype("<i2").tofile(out / "ground.bin")
    rows = {}
    for kind, x, z, turn, s, _ in plants:
        q = P.to_room(np.array([x, z]))
        rows.setdefault(kind, []).extend(round(float(v), 3) for v in (q[0], stood.get((x, z), h((x, z))[0] - 0.04), q[1], turn, s))
    room = lambda p: [round(float(v), 3) for v in P.to_room(np.array(p, float))]  # noqa: E731
    json.dump(dict(
        version=1, zero=P.ZERO.tolist(), east=P.EAST.tolist(), south=P.SOUTH.tolist(), half=HALF, hours=HOURS, finishes={k: v for k, v in finish.items() if k in parts}, plants=rows,
        porch=[[*room((x, z)), round(float(y), 2)] for x, y, z in porch], lights=[[*room((x, z)), round(y, 2)] for x, y, z in lights], solids=[dict(s, ring=[room(p) for p in s["ring"]], **({"walked": k in P.WALKED} if s["mine"] else {})) for k, s in enumerate(solid)],
        cars=[dict(at=room(at), y=round(float(h(at)[0]), 3), yaw=round(float(np.radians(yaw) + 0.55633 * -1), 4), car=model, paint=tone) for at, yaw, model, tone in P.CARS],
    ), open(out / "block.json", "w"), separators=(",", ":"))  # fmt: skip
    for path in [*out.glob("*.jpg"), *out.glob("*.png")]:
        # Shade stays plain numbers, reliefs and kinds stay whole, colours go compressed to the card.
        mode, mips = (2 if path.suffix == ".jpg" else 0), str(path.stem != "shade").lower()
        text = f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode={mode}\ncompress/high_quality=false\ncompress/normal_map=2\nmipmaps/generate={mips}\ndetect_3d/compress_to=0\n'
        if not (out / f"{path.name}.import").exists(): (out / f"{path.name}.import").write_text(text)     # the editor's own say more
    print(f"written {time.time() - clock:.0f} s, {size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()

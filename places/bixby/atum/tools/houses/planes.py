"""The true roofs of a town out of a laser survey: every slope as a plane, every ridge, hip, valley and step where it is. No map needed.

    from tools.houses import planes
    found = planes.houses(x, y, z, ground, hints)

x, y (up), z: the points in metres, all of them, trees too. ground(x, z): the height of the soil.
hints: outlines of a map [(id, ring)], which give a house their id and join what a tree has parted. They may be old, and the roof wins.

Returns [{"id", "yaw", "at", "roofs": [{"ring", "holes", "plane": [a, b, c], "area", "off"}], "outline": [...]}]: rings in the house's own frame (turn by yaw and add at), y = a x + b z + c
above the datum of the points, `off` how far the points lie from it in the middle. `massing.py` fits boxes to a house, which is right for a row and for a survey of
one or two points a square metre. This needs about eight, and keeps what boxes cannot: hips that meet at an angle, an L with a valley, a dormer.

How: heights on a grid of a quarter of a metre; each cell gets the slope that fits the metre around it; cells that hang together by height are a lump, and out of a lump the
plane that most of its cells lie on is taken, then the next; planes that stand together become a house. Then the house is cut along lines that a carpenter would know - its walls, its steps, and where two of its planes meet - and each piece takes the
plane most of its cells have. So edges are straight and planes meet without a gap.
"""

import math

import numpy as np
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import shapely
from shapely import affinity
from shapely.geometry import LineString, MultiPolygon, Polygon, box
from shapely.ops import polygonize, unary_union

CELL = 0.25
LOW, HIGH = 1.9, 30.0   # a roof begins above a fence
FLATTER = 1.6           # steepest slope of a roof, metres in a metre


def raster(x, y, z, ground):
    x0, z0 = np.floor(x.min()), np.floor(z.min())
    wide, deep = int((x.max() - x0) / CELL) + 1, int((z.max() - z0) / CELL) + 1
    i, j = ((x - x0) / CELL).astype(int), ((z - z0) / CELL).astype(int)
    key = j * wide + i
    order = np.lexsort((y, key))
    k, h = key[order], y[order]
    ends = np.r_[np.nonzero(np.diff(k))[0], len(k) - 1]          # the highest point of each cell
    top = np.full(wide * deep, np.nan)
    top[k[ends]] = h[ends]
    top = closed(top.reshape(deep, wide))
    gx, gz = x0 + (np.arange(wide) + 0.5) * CELL, z0 + (np.arange(deep) + 0.5) * CELL
    return top, gx, gz, ground(*np.meshgrid(gx, gz))


def closed(top):
    """A cell without a point between cells that have one takes the middle of them: of ten points a square metre a third of these cells get none."""
    for _ in range(2):
        rows = np.stack([np.roll(top, s, (0, 1)) for s in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1))])
        many = np.isfinite(rows).sum(0)
        k = np.isnan(top) & (many >= 3)
        top = top.copy()
        top[k] = np.nanmedian(rows[:, k], 0)
    return top


def slopes(top, reach=2):
    """The plane of each cell: slope along x and z, height there, and how far its window lies off it. Of the nine windows that hold the cell the flattest counts, so that a ridge stays sharp."""
    known = np.isfinite(top)
    size = 2 * reach + 1
    u = (np.arange(size) - reach) * CELL
    kx, kz = np.tile(u, (size, 1)), np.tile(u[:, None], (1, size))
    each = lambda a, k: ndimage.correlate(a, k, mode="constant")
    level = np.nanmedian(top)
    v, w, one = np.where(known, top - level, 0.0), known.astype(float), np.ones((size, size))
    s = [each(w, k) for k in (one, kx, kz, kx * kx, kx * kz, kz * kz)]
    r = np.stack([each(v, k) for k in (one, kx, kz)], -1)
    m = np.stack([np.stack([s[0], s[1], s[2]], -1), np.stack([s[1], s[3], s[4]], -1), np.stack([s[2], s[4], s[5]], -1)], -2) + np.eye(3) * 1e-5
    fit = np.linalg.solve(m, r[..., None])[..., 0]
    off = np.sqrt(np.maximum(each(v * v, one) - (fit * r).sum(-1), 0) / np.maximum(s[0] - 3, 1))
    off[s[0] < size * size * 0.5] = 9.0
    best, a, b, c = off + 0.004, fit[..., 1].copy(), fit[..., 2].copy(), fit[..., 0].copy()
    for dj in (-reach, 0, reach):
        for di in (-reach, 0, reach):
            if not (dj or di): continue
            f = lambda q: ndimage.shift(q, (-dj, -di), order=0, cval=9.0)          # the window whose middle lies at (dj, di) from here
            o, fa, fb, fc = f(off), f(fit[..., 1]), f(fit[..., 2]), f(fit[..., 0])
            better = o < best - 0.004
            best = np.where(better, o, best)
            a, b, c = np.where(better, fa, a), np.where(better, fb, b), np.where(better, fc - fa * di * CELL - fb * dj * CELL, c)
    return a, b, c + level, np.where(known, best, 9.0)


def joined(pairs, count):
    pairs = np.concatenate(pairs) if len(pairs) else np.zeros((0, 2), int)
    return connected_components(coo_matrix((np.ones(len(pairs)), (pairs[:, 0], pairs[:, 1])), (count, count)), directed=False)[1]


def fitted(gx, gz, h):
    """Least squares, twice more without what lies far off."""
    m = np.c_[gx, gz, np.ones(len(gx))]
    k = np.ones(len(h), bool)
    for _ in range(3):
        p = np.linalg.lstsq(m[k], h[k], rcond=None)[0]
        d = np.abs(m @ p - h)
        k = d < max(0.06, 2.5 * np.median(d))
    return p, float(np.median(d))


def segments(top, soil, gx, gz, near=0.09, slope=0.17, least=2.0, tries=160):
    """A number for each cell, 0 for none, and the plane of each number: [a, b, c, how far its cells lie off in the middle], over the metres of the place.

    Cells hang together by height into lumps, one or two houses each. From a lump the plane that most cells lie on is taken out, then the next. Joining neighbour to neighbour instead
    would creep over a ridge: every cell there differs a little from the next, and a gentle hip roof becomes one flat one."""
    a, b, c, off = slopes(top)
    over = top - soil
    roof = (off < 0.09) & (np.hypot(a, b) < FLATTER) & (over > LOW) & (over < HIGH) & (np.abs(c - top) < 0.2)
    roof = ndimage.binary_opening(roof, iterations=1)
    ids, pairs = np.arange(top.size).reshape(top.shape), []
    for dj, di in ((0, 1), (1, 0)):
        p, q = np.s_[: top.shape[0] - dj, : top.shape[1] - di], np.s_[dj:, di:]
        k = roof[p] & roof[q] & (np.abs(c[p] - c[q]) < 0.45)
        pairs.append(np.c_[ids[p][k], ids[q][k]])
    lump = joined(pairs, top.size).reshape(top.shape)
    have, back, many = np.unique(np.where(roof, lump, -1), return_inverse=True, return_counts=True)
    keep = (many * CELL**2 >= least) & (have >= 0)
    lump = np.where(keep, np.cumsum(keep), 0)[back].reshape(top.shape)
    lab, planes, rng = np.zeros(top.shape, int), [np.zeros(4)], np.random.default_rng(5)
    for i, where in enumerate(ndimage.find_objects(lump), 1):
        where = tuple(slice(max(s.start - 2, 0), s.stop + 2) for s in where)
        free = (lump[where] == i).copy()
        X, Z = np.meshgrid(gx[where[1]], gz[where[0]])
        h, sa, sb, bad, mine, own = top[where], a[where], b[where], off[where], lab[where], []
        while free.sum() * CELL**2 >= least:
            jj, ii = np.nonzero(free)
            pick = rng.choice(len(jj), min(tries, len(jj)), replace=False, p=(q := 1 / (bad[jj, ii] + 0.01) ** 2) / q.sum())
            A = np.c_[sa[jj, ii], sb[jj, ii], c[where][jj, ii]]
            # Heights of all cells over the plane of each try.
            P = A[pick]
            d = P[:, 2:3] + P[:, :1] * (X[jj, ii] - X[jj, ii][pick][:, None]) + P[:, 1:2] * (Z[jj, ii] - Z[jj, ii][pick][:, None]) - A[:, 2]
            fits = (np.abs(d) < near) & (np.hypot(P[:, :1] - A[:, 0], P[:, 1:2] - A[:, 1]) < slope)
            one = np.zeros_like(free)
            one[jj, ii] = fits[fits.sum(1).argmax()]
            for _ in range(2):
                parts, n = ndimage.label(one)
                if n == 0: break
                one = parts == np.bincount(parts.ravel())[1:].argmax() + 1
                plane, middle = fitted(X[one], Z[one], h[one])
                last = one
                one = free & (np.abs(plane[0] * X + plane[1] * Z + plane[2] - h) < near) & (np.hypot(sa - plane[0], sb - plane[1]) < slope)
            if n == 0 or last.sum() * CELL**2 < least * 0.6: break
            parts, n = ndimage.label(ndimage.binary_dilation(one) & free)
            one = one & (parts == np.bincount(parts[last], minlength=n + 1)[1:].argmax() + 1) if n else last
            if one.sum() * CELL**2 < least * 0.6: break
            planes.append(np.r_[plane, middle]), own.append(len(planes) - 1)
            mine[one] = own[-1]
            free &= ~one
        if not own: continue
        # The rest, and cells near an edge, go to whichever plane of this house beside them they lie on best.
        room = ndimage.binary_dilation(lump[where] == i, iterations=2) & np.isfinite(h) & (over[where] > LOW - 0.3)
        miss = np.stack([np.where(ndimage.binary_dilation(mine == k, iterations=4), np.abs(planes[k][0] * X + planes[k][1] * Z + planes[k][2] - np.nan_to_num(h, nan=1e6)), 9.0) for k in own])
        soft = np.stack([ndimage.uniform_filter(np.minimum(m, 0.5), 3) for m in miss])
        best = soft.argmin(0)
        near_ = np.take_along_axis(miss, best[None], 0)[0] < 0.2
        lab[where] = np.where(room & near_, np.array(own)[best], np.where(mine > 0, mine, lab[where]))
    return lab, np.array(planes)


def turned(cells):
    """The direction of most walls, 0 to 90 degrees: along it the edge of a house falls into few straight lines."""
    # A grid's own rows would win at 0 degrees: each point goes somewhere else in its cell.
    cells = cells + np.random.default_rng(3).uniform(-CELL / 2, CELL / 2, cells.shape)
    best = (-1, 0.0)
    for step, around in ((1.0, None), (0.25, 1.0)):
        for d in np.arange(0, 90, step) if around is None else np.arange(best[1] - around, best[1] + around + 0.01, step):
            r = np.radians(d)
            p = cells @ np.array([[np.cos(r), -np.sin(r)], [np.sin(r), np.cos(r)]])
            score = sum((np.bincount(((q - q.min()) / 0.2).astype(int)).astype(float) ** 2).sum() for q in p.T)
            if score > best[0]: best = (score, d)
    return np.radians(best[1])


def lines(at, long, near=0.8, least=1.6):
    """Where walls stand on one axis: the places that most metres of edge share, strongest first."""
    if len(at) == 0: return []
    bins = np.arange(at.min() - 0.5, at.max() + 0.6, 0.1)
    h = np.convolve(np.histogram(at, bins, weights=long)[0], np.ones(4), "same")
    out = []
    while h.max() > least:
        k = h.argmax()
        m = np.abs(at - (bins[k] + 0.0)) < 0.25
        v = np.average(at[m], weights=long[m]) if m.any() else bins[k]
        out.append(float(v))
        h[np.abs(bins[:-1] - v) < near] = 0
    return sorted(out)


def cut(px, pz, lab, planes, hint=None):
    """One house in its own frame: its cells and their numbers to pieces with straight edges, {number: shape}."""
    i, j = np.round(px / CELL).astype(int), np.round(pz / CELL).astype(int)
    i0, j0 = i.min() - 3, j.min() - 3
    grid = np.zeros((j.max() - j0 + 4, i.max() - i0 + 4), int)
    grid[j - j0, i - i0] = lab
    for _ in range(2):                                                          # turning a grid leaves holes
        near = np.stack([np.roll(grid, s, (0, 1)) for s in ((0, 1), (1, 0), (0, -1), (-1, 0))])
        fill = (grid == 0) & ((near > 0).sum(0) >= 3)
        grid[fill] = near.max(0)[fill]
    at = lambda c, c0: (c + c0) * CELL
    pieces, spots = [], []
    axes = []
    for axis in (1, 0):
        p, q = (np.s_[:, :-1], np.s_[:, 1:]) if axis else (np.s_[:-1], np.s_[1:])
        jj, ii = np.nonzero(grid[p] != grid[q])
        a, b = grid[p][jj, ii], grid[q][jj, ii]
        x, z = at(ii + (0.5 if axis else 0), i0), at(jj + (0 if axis else 0.5), j0)
        gap = np.where((a > 0) & (b > 0), np.abs(((planes[a] - planes[b])[:, :3] * np.c_[x, z, np.ones(len(x))]).sum(1)), 9.0)
        axes.append(lines((x if axis else z)[gap > 0.25], np.full((gap > 0.25).sum(), CELL)))
        meet = gap <= 0.45
        spots.append(np.c_[np.minimum(a, b), np.maximum(a, b), x, z][meet])
    x0, x1, z0, z1 = px.min() - 1, px.max() + 1, pz.min() - 1, pz.max() + 1
    rows = [LineString([(v, z0), (v, z1)]) for v in axes[0]] + [LineString([(x0, v), (x1, v)]) for v in axes[1]]
    spots = np.concatenate(spots)
    for a, b in np.unique(spots[:, :2].astype(int), axis=0):
        s = spots[(spots[:, 0] == a) & (spots[:, 1] == b), 2:]
        d = (planes[a] - planes[b])[:3]
        n = np.hypot(*d[:2])
        if len(s) < 4 or n < 0.08: continue
        way, foot = np.array([-d[1], d[0]]) / n, -d[2] * d[:2] / n**2          # where the two planes are equally high
        t = (s - foot) @ way
        rows.append(LineString([foot + way * (t.min() - 2.5), foot + way * (t.max() + 2.5)]))
    cells = list(polygonize(unary_union(rows))) if rows else []
    if not cells: return {}
    jj, ii = np.nonzero(grid >= 0)
    dots = shapely.points(at(ii, i0), at(jj, j0))
    where, which = shapely.STRtree(dots).query(cells, "contains")
    say = np.zeros((len(cells), len(planes)))
    np.add.at(say, (where, grid[jj, ii][which]), 1)
    says = say.argmax(1)
    # A piece too thin to hold a cell goes to whoever has the longest side with it.
    for k in np.nonzero(say.sum(1) < 2)[0]: says[k] = 0
    shapes = {n: unary_union([cells[k] for k in np.nonzero(says == n)[0]]).buffer(0) for n in np.unique(says)}
    return shapes


def houses(x, y, z, ground, hints=(), least=9.0):
    """See the head of this file."""
    top, gx, gz, soil = raster(x, y, z, ground)
    lab, planes = segments(top, soil, gx, gz)
    groups, count = ndimage.label(ndimage.binary_closing(lab > 0, iterations=2))
    X, Z = np.meshgrid(gx, gz)
    out = []
    tree = shapely.STRtree([Polygon(r).buffer(0) for _, r in hints]) if len(hints) else None
    for g, where in enumerate(ndimage.find_objects(groups), 1):
        k = (groups[where] == g) & (lab[where] > 0)
        if k.sum() * CELL**2 < least: continue
        cx, cz, n = X[where][k], Z[where][k], lab[where][k]
        edge = k & ~ndimage.binary_erosion(k)
        middle = np.array([cx.mean(), cz.mean()])
        yaw = turned(np.c_[X[where][edge], Z[where][edge]] - middle)
        turn = np.array([[np.cos(yaw), -np.sin(yaw)], [np.sin(yaw), np.cos(yaw)]])   # place = turn @ own + middle
        own = (np.c_[cx, cz] - middle) @ turn
        names, back = np.unique(n, return_inverse=True)
        p = np.zeros((len(names) + 1, 4))
        q = planes[names]
        p[1:, :2], p[1:, 2], p[1:, 3] = q[:, :2] @ turn, q[:, 2] + q[:, :2] @ middle, q[:, 3]
        shapes = cut(own[:, 0], own[:, 1], back + 1, p)
        shapes = tidy({i: s for i, s in shapes.items() if i > 0 and not s.is_empty}, p)
        roofs = [{"shape": s, "plane": p[i, :3].tolist(), "off": float(p[i, 3])} for i, s in shapes]
        if not roofs or sum(r["shape"].area for r in roofs) < least: continue
        one = {"at": middle.tolist(), "yaw": float(yaw), "roofs": roofs, "id": None}
        if tree is not None:
            whole = affinity.affine_transform(unary_union([r["shape"] for r in roofs]), [*turn.ravel(), *middle]).buffer(0)
            hit = [(tree.geometries[h].intersection(whole).area, hints[h][0]) for h in tree.query(whole)]
            if hit and max(hit)[0] > 0.3 * whole.area: one["id"] = max(hit)[1]
        # How true it is: the cells of the survey against the roofs over them.
        hits = np.zeros(len(own), bool)
        for i, s in shapes:
            m = shapely.contains_xy(s, own)
            hits |= m & (np.abs(own @ p[i, :2] + p[i, 2] - top[where][k]) < 0.15)
        one["true"] = float(hits.mean())
        one["stacks"] = chimneys(top, gx, gz, where, middle, turn, shapes, p)
        out.append(one)
    return out


def standing(shapes, least=9.0):
    """Which of a house's slopes belong to a body that stands on its own ground: one bool each. What lies apart from the rest and is smaller than `least` square metres is a bush, a bin or a gate."""
    whole = unary_union([s.buffer(0.15, join_style="mitre") for s in shapes])
    bodies = list(whole.geoms) if isinstance(whole, MultiPolygon) else [whole]
    most = max(b.area for b in bodies)
    large = unary_union([b for b in bodies if b.area >= least or b.area == most])
    return [bool(large.intersects(s)) for s in shapes]


def estates(places, tones, pitches, near=7.0, least=5, apart=(1.2, 0.16, 0.2), kin=45.0, most=130.0):
    """Which houses one builder put up at once: for each the number of its group, or -1. `places` are their shapes on the ground, `tones` the light of their pitched roofs, three numbers or None, `pitches` how steep these are.

    Small houses, `most` square metres in the middle, that stand closer than `near`, and as wide, as light and as steep as each other within `apart`, are an estate if there are `least` of them in a row of such neighbours. So is what stands among them under the same roof, two that were
    joined, and the next block of it across a side street, within `kin` metres. A roof below a tree looks darker than it is, so light tells little and width most. They had one painter, too: whoever makes up their colours does it once for all of them.
    """
    wide = np.array([min(np.hypot(*(np.diff(np.asarray(p.minimum_rotated_rectangle.exterior.coords), axis=0).T))[:2]) if p.area else 0.0 for p in places])
    light, pitches = np.array([np.mean(t) if t is not None else np.nan for t in tones]), np.asarray(pitches, float)
    alike = lambda i, j: abs(light[i] - light[j]) < apart[1] and abs(pitches[i] - pitches[j]) < apart[2]
    tree = shapely.STRtree(places)
    pairs = [(i, j) for i, j in tree.query(places, predicate="dwithin", distance=near).T if i < j and alike(i, j)]
    root = joined([np.array([p]) for p in pairs if abs(wide[p[0]] - wide[p[1]]) < apart[0]], len(places))
    size = np.bincount(root, minlength=len(places))
    out, area = np.where(size[root] >= least, root, -1), shapely.area(places)
    for g in set(out[out >= 0].tolist()):
        if np.median(area[out == g]) > most: out[out == g] = -1
    # What stands among them.
    beside = {}
    for i, j in pairs:
        for a, b in ((i, j), (j, i)):
            if out[a] < 0 <= out[b]: beside.setdefault(a, []).append(out[b])
    for a, some in beside.items():
        if len(some) > 1: out[a] = max(set(some), key=some.count)
    # And the next block, the largest group first.
    for g in sorted(set(out[out >= 0].tolist()), key=lambda g: (-(out == g).sum(), g)):
        if g not in out: continue
        usual = [np.median(v[out == g]) for v in (wide, light, pitches)]
        for _ in range(3):
            around = np.unique(tree.query([places[k] for k in np.nonzero(out == g)[0]], predicate="dwithin", distance=kin)[1])
            more = [i for i in around if out[i] != g and all(abs(v[i] - u) < a for v, u, a in zip((wide, light, pitches), usual, apart))]
            # One alone is a garage behind somebody's house.
            more = [i for i in more if sum(shapely.dwithin(places[i], places[k], near) for k in (*more, *np.nonzero(out == g)[0]) if k != i) > 1]
            if not more: break
            for other in set(out[more].tolist()) - {-1}:
                # A group of which half goes along is one with it.
                if (out[more] == other).sum() * 2 >= (out == other).sum(): out[out == other] = g
            out[more] = g
    return out


def hipped(ring, eave, pitch, floor, tone=None):
    """A house as houses() finds them, {"at", "yaw", "roofs"}, with four slopes over the rectangle round `ring`: for one of an estate that trees hid from the survey. Its fellows say how high its eaves are over the floor and how steep it is."""
    corner = np.asarray(Polygon(ring).minimum_rotated_rectangle.exterior.coords)[:4]
    at, a, b = corner.mean(0), corner[1] - corner[0], corner[2] - corner[1]
    long = a if np.hypot(*a) > np.hypot(*b) else b
    w, l = sorted((np.hypot(*a) / 2, np.hypot(*b) / 2))
    # Its own +z along the ridge: at + turn @ (u, v), turn = [[c, -s], [s, c]].
    yaw = math.atan2(-long[0], long[1])
    top = floor + eave
    shapes = [([(-w, -l), (0, w - l), (0, l - w), (-w, l)], (pitch, 0.0)), ([(w, l), (0, l - w), (0, w - l), (w, -l)], (-pitch, 0.0)), ([(w, -l), (0, w - l), (-w, -l)], (0.0, pitch)), ([(-w, l), (0, l - w), (w, l)], (0.0, -pitch))]
    return dict(at=at.tolist(), yaw=yaw, roofs=[dict(shape=Polygon(s), plane=[*slope, top + pitch * (l if slope[1] else w)], tone=tone) for s, slope in shapes])


def chimneys(top, gx, gz, where, middle, turn, shapes, planes):
    """What stands on a roof, narrow and level at its top: [x, z, wide, deep, height of its top] in the house's own frame."""
    X, Z = np.meshgrid(gx[where[1]], gz[where[0]])
    own = (np.c_[X.ravel(), Z.ravel()] - middle) @ turn
    h = top[where].ravel()
    over = np.full(len(own), np.nan)
    for i, s in shapes:
        m = shapely.contains_xy(s.buffer(0.3), own)
        over[m] = np.fmin(over[m], h[m] - own[m] @ planes[i, :2] - planes[i, 2])
    lab, n = ndimage.label(np.nan_to_num(over.reshape(X.shape)) > 0.45)
    out = []
    for g in range(1, n + 1):
        m = (lab == g).ravel()
        area = m.sum() * CELL**2
        q = own[m]
        size = np.ptp(q, axis=0) + CELL
        level = h[m] > np.percentile(h[m], 60) - 0.25
        if not 0.3 < area < 2.6 or size.max() > 2.2 or area / size.prod() < 0.55 or level.mean() < 0.6 or not 0.5 < np.median(over[m]) < 2.6: continue
        out.append([*np.round(q.mean(0), 2).tolist(), *np.round(np.clip(size, 0.45, None), 2).tolist(), round(float(np.percentile(h[m], 75)), 2)])
    return out


def tidy(shapes, planes, small=0.8):
    """Pieces as polygons without slivers, each a list entry (number, polygon). What is under `small` square metres joins the neighbour it has the longest side with."""
    rows = [[i, q] for i, s in shapes.items() for q in (s.geoms if isinstance(s, MultiPolygon) else [s]) if isinstance(q, Polygon) and q.area > 1e-3]
    while True:
        rows.sort(key=lambda r: r[1].area)
        for k, (i, q) in enumerate(rows):
            if q.area >= small and q.buffer(-0.15).area > 0.05: continue
            best = max(((q.intersection(r.buffer(0.01)).area, m) for m, (_, r) in enumerate(rows) if m != k and r.distance(q) < 0.01), default=(0, None))
            rows[k][1] = None
            if best[1] is not None: rows[best[1]][1] = unary_union([rows[best[1]][1], q.buffer(0.001, join_style="mitre")]).buffer(0)
            rows = [r for r in rows if r[1] is not None]
            rows = [[i, p] for i, s in rows for p in (s.geoms if isinstance(s, MultiPolygon) else [s])]
            break
        else: return [(i, q) for i, q in even(rows)]


def even(rows, notch=0.55, stub=0.4):
    """A rim without notches that no carpenter would build round, half filled cells at the end of a valley most of them, and without stubs. The slope beside a notch goes on over it."""
    grown = lambda s, d: s.buffer(d, join_style="mitre").buffer(-d, join_style="mitre")
    if not rows: return rows
    whole = unary_union([q.buffer(0.005, join_style="mitre") for _, q in rows])
    full = grown(whole, notch)
    left = full.difference(whole).buffer(-0.02).buffer(0.02, join_style="mitre")
    for one in left.geoms if isinstance(left, MultiPolygon) else [left]:
        if one.is_empty or one.area > 2.5: continue
        k = max(range(len(rows)), key=lambda m: rows[m][1].buffer(0.04).intersection(one).area)
        rows[k][1] = unary_union([rows[k][1].buffer(0.02, join_style="mitre"), one.buffer(0.02, join_style="mitre")]).buffer(-0.02, join_style="mitre")
    core = grown(unary_union([q.buffer(0.005, join_style="mitre") for _, q in rows]), -stub)
    out = []
    for i, q in rows:
        s = q.intersection(core).simplify(0.03)
        out += [[i, p] for p in (s.geoms if hasattr(s, "geoms") else [s]) if isinstance(p, Polygon) and p.area > 0.2]
    return out

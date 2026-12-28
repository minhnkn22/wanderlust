"""What keeps people from falling: rails and low walls along a line, and bridges that carry a path over a street. See `rails` and `footbridges` in street.py."""
import mapbox_earcut
import numpy as np

from .mesh import Mesh, unit


def even(line, step):
    """Places along a line, `step` or a little less apart, with the direction there: (n, 3) and (n, 3), y as the line has it."""
    p = np.asarray(line, float)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, [0, 2]], axis=0).T))]
    n = max(1, int(np.ceil(s[-1] / step - 1e-6)))
    at = np.linspace(0, s[-1], n + 1)
    q = np.stack([np.interp(at, s, p[:, k]) for k in range(3)], 1)
    way = np.gradient(q, axis=0)
    way[:, 1] = 0
    return q, unit(way)


def sweep(mesh, finish, path, way, section, close=True, ends=False):
    """A section [[out, up], ...] drawn along a path, each of its sides flat. `out` is to the right of the way. Clockwise as seen by whoever walks it."""
    right = np.stack([-way[:, 2], np.zeros(len(way)), way[:, 0]], 1)
    sec = np.asarray(section, float)
    pairs = list(zip(range(len(sec)), np.roll(np.arange(len(sec)), -1)))
    if not close: pairs = pairs[:-1]
    where = lambda k: path + right * sec[k, 0] + [0, 1, 0] * sec[k, 1:2]
    for a, b in pairs:
        p, q = where(a), where(b)
        d = sec[b] - sec[a]
        n = right * -d[1] + np.array([0, 1.0, 0]) * d[0]
        n = unit(np.broadcast_to(n, p.shape))
        v = np.concatenate([p, q])
        i, m = np.arange(len(p) - 1), len(p)
        f = np.r_[np.c_[i, i + 1, i + 1 + m], np.c_[i, i + 1 + m, i + m]]
        if np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]]) @ n[0] < 0: f = f[:, ::-1]
        mesh.add(finish, v, np.r_[n, n], np.zeros((len(v), 2)), f)
    if ends:
        f = mapbox_earcut.triangulate_float64(sec, np.array([len(sec)], "u4")).reshape(-1, 3)
        for e, out in ((0, -way[0]), (-1, way[-1])):
            v = np.array([path[e] + right[e] * o + [0, u, 0] for o, u in sec])
            g = f if np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]]) @ out > 0 else f[:, ::-1]
            mesh.add(finish, v, np.tile(out, (len(v), 1)), np.zeros((len(v), 2)), g)


def arches(mesh, finish, a, b, high, thick, foot=.2, cap=.16, pitch=.46, gap=.29, round_=5):
    """A panel of concrete between two posts, open in a row of narrow arches with round heads."""
    way = b - a
    long = np.hypot(way[0], way[2])
    flat = unit(np.array([way[0], 0, way[2]]))
    n = max(1, int((long - .1) / pitch))
    first, r = (long - n * pitch) / 2, gap / 2
    top = high - cap - .05 - r
    ring, holes = [[0, 0], [long, 0], [long, high - cap], [0, high - cap]], []
    for k in range(n):
        m = first + (k + .5) * pitch
        t = np.linspace(0, np.pi, round_ + 1)
        holes.append(np.r_[[[m - r, foot], [m + r, foot]], np.c_[m + r * np.cos(t), top + r * np.sin(t)]])
    p = np.concatenate([ring, *holes])
    f = mapbox_earcut.triangulate_float64(p, np.cumsum([4] + [len(h) for h in holes]).astype("u4")).reshape(-1, 3)
    out = np.array([-flat[2], 0, flat[0]])
    lift = lambda q, o: a + flat * q[:, :1] + np.array([0, 1.0, 0]) * (q[:, 1:2] + way[1] * q[:, :1] / long) + out * o
    for side in (1, -1):
        v = lift(p, side * thick / 2)
        g = f if np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]]) @ out * side > 0 else f[:, ::-1]
        mesh.add(finish, v, np.tile(out * side, (len(v), 1)), np.zeros((len(v), 2)), g)
    for h in holes:
        q = np.r_[h, h[:1]]
        front, back = lift(q, thick / 2), lift(q, -thick / 2)
        d = np.diff(q, axis=0)
        # Into the opening.
        norm = unit(flat * -d[:, 1:2] + np.array([0, 1.0, 0]) * d[:, :1])
        k = len(d)
        v = np.concatenate([front[:-1], front[1:], back[1:], back[:-1]])
        i = np.arange(k)
        g = np.r_[np.c_[i, i + k, i + 2 * k], np.c_[i, i + 2 * k, i + 3 * k]]
        if np.cross(v[g[0, 1]] - v[g[0, 0]], v[g[0, 2]] - v[g[0, 0]]) @ norm[0] < 0: g = g[:, ::-1]
        mesh.add(finish, v, np.tile(norm, (4, 1)), np.zeros((len(v), 2)), g)


def rail(put, plan, height):
    """One of `rails`. Gives back what stops whoever walks or drives."""
    finish, high, thick, style = plan.get("finish", "deck.concrete"), plan.get("high", 1.07), plan.get("thick", .3), plan.get("style", "wall")
    line = [[p[0], p[2] if len(p) > 2 else height(p[0], p[1]), p[1]] for p in plan["line"]]
    # The ground between two points of a long line is asked for as well.
    if all(len(p) < 3 for p in plan["line"]):
        q, _ = even(line, 6.0)
        line = [[p[0], height(p[0], p[2]), p[2]] for p in q]
    step = plan.get("every", 3.0)
    q, way = even(line, step)
    yaw = np.arctan2(-way[:, 2], way[:, 0])
    for k in range(len(q) - 1):
        m = Mesh()
        a, b = q[k], q[k + 1]
        pair, dirs = q[k:k + 2], np.tile(unit((b - a) * [1, 0, 1]), (2, 1))
        if style == "arches":
            m.box(finish, a + [0, high / 2 + .02, 0], (thick * 1.25, high + .14, thick * 1.35), yaw[k])
            arches(m, finish, a, b, high, thick * .62)
            sweep(m, finish, pair, dirs, [[-thick * .5, high - .16], [-thick * .5, high], [thick * .5, high], [thick * .5, high - .16]])
        elif style == "wall":
            w, t = thick / 2, plan.get("top", thick * .8) / 2
            sweep(m, finish, pair, dirs, [[-w, -.1], [-w, high * .25], [-t, high], [t, high], [w, high * .25], [w, -.1]], close=False)
        elif style == "bars":
            m.box(finish, a + [0, high / 2, 0], (.06, high, .06), yaw[k])
            for h in np.linspace(.12, high, plan.get("bars", 4)): m.tube(finish, [a + [0, h, 0], b + [0, h, 0]], .022, 5)
        else: raise SystemExit(f"no rail is called {style}")
        put((a + b) / 2, m)
    if style == "arches":
        m = Mesh()
        m.box(finish, q[-1] + [0, high / 2 + .02, 0], (thick * 1.25, high + .14, thick * 1.35), yaw[-1])
        put(q[-1], m)
    return [[*map(float, (a[0], a[2], b[0], b[2], max(a[1], b[1]) + high, min(a[1], b[1]) - .5))] for a, b in zip(q, q[1:])]


def footbridge(put, plan, height):
    """One of `footbridges` or `viaducts`: a deck of concrete along a line that has heights, with rails on both sides, on round columns. Gives back posts and walls."""
    wide, deep, high = plan.get("wide", 2.4) / 2, plan.get("deep", .55), plan.get("rail", 1.1)
    finish = plan.get("finish", "deck.concrete")
    line = np.array(plan["line"], float)[:, [0, 2, 1]]
    q, way = even(line, plan.get("every", 3.0))
    right = np.stack([-way[:, 2], np.zeros(len(way)), way[:, 0]], 1)
    solid, walls = plan.get("parapet"), []
    along = np.r_[0, np.cumsum(np.hypot(*np.diff(q[:, [0, 2]], axis=0).T))]
    for k in range(len(q) - 1):
        m = Mesh()
        # Both ends of a piece look as its neighbours do, so that a bend stays closed.
        two, dirs = q[k:k + 2], way[k:k + 2]
        middle = along[k:k + 2].mean()
        if any(a <= middle <= b for a, b in plan.get("filled", [])):
            # Earth between two walls, and no way through it.
            sweep(m, finish, two, dirs, [[-wide, 0], [wide, 0]], close=False)
            for side in (1, -1):
                top = two + right[k:k + 2] * side * wide
                low = np.array([[x, min(height(x, z) - .3, y), z] for x, y, z in top])
                n = np.tile(right[k] * side, (4, 1))
                m.add(finish, np.r_[low, top[::-1]], n, np.zeros((4, 2)), [[0, 1, 2], [0, 2, 3]] if side < 0 else [[0, 2, 1], [0, 3, 2]])
                walls.append([*map(float, (top[0, 0], top[0, 2], top[1, 0], top[1, 2], top[:, 1].max() + (solid or 0), low[:, 1].min()))])
        else:
            sweep(m, finish, two, dirs, [[-wide, -.3], [-wide, 0], [wide, 0], [wide, -.3]], close=False)
            sweep(m, plan.get("under", finish), two, dirs, [[wide, -.3], [wide * .55, -deep], [-wide * .55, -deep], [-wide, -.3]], close=False)
        for side in (1, -1):
            if solid:
                sweep(m, finish, two + right[k:k + 2] * side * (wide - .12), dirs, [[-.12, -.02], [-.12, solid], [.12, solid], [.12, -.02]], close=False)
                continue
            e = two + right[k:k + 2] * side * (wide - .08)
            sweep(m, finish, e, dirs, [[-.08, -.02], [-.08, .16], [.08, .16], [.08, -.02]], close=False)
            for h in np.linspace(.3, high, plan.get("bars", 5)): m.tube("lamp.steel", e + [0, h, 0], .02, 5)
            m.box("lamp.steel", e[0] + [0, high / 2, 0], (.06, high, .06), np.arctan2(-dirs[0, 2], dirs[0, 0]))
        put(two.mean(0), m)
    posts, thick = [], plan.get("column", .7)
    for x, z in plan.get("columns", []):
        k = np.hypot(q[:, 0] - x, q[:, 2] - z).argmin()
        foot, top = float(height(x, z)), float(q[k, 1]) - deep + .1
        if top - foot < .4: continue
        m = Mesh()
        m.tube(finish, [[x, foot - 1, z], [x, top, z]], thick / 2, 14)
        put((x, z), m)
        posts.append([float(x), float(z), thick, top, foot - 1])
    return posts, walls

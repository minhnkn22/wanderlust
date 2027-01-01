"""Fit the inner wheel housings of the measured traffic adoptions.

The opt-in stations in each recipe are in metres, measured on the Atum
derivative. All distances are from the centre plane. The outer panels, rim
and tyre keep their coordinates. The Defender also receives dark
backings under the original flares and laps around the side windows.
"""
import numpy as np

from . import wheels
from .shapes import face, fill, grid


def _ease(t):
    t = np.clip(t, 0, 1)
    return t*t*(3 - 2*t)


def _radii(v, pivot):
    return np.abs(v[:, 0]), np.linalg.norm(v[:, 1:] - pivot[1:], axis=1)


def _area(v, f):
    a, b, c = v[f].transpose(1, 0, 2)
    return np.cross(b-a, c-a)


def _normals(v, n, f, keep, old, new):
    """Rotate the original smooth normals with the local area vector."""
    def mean(faces):
        total = np.zeros_like(v, dtype=float)
        for corner in f.T:
            np.add.at(total, corner, faces)
        a = total[keep]
        return a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-15)

    a, b = mean(old), mean(new)
    axis = np.cross(a, b)
    cosine = np.sum(a*b, axis=1, keepdims=True)
    turn = np.cross(axis, n[keep])
    d = n[keep] + turn + np.cross(axis, turn) / np.maximum(1 + cosine, 1e-8)
    result = n.copy()
    result[keep] = d / np.linalg.norm(d, axis=1, keepdims=True)
    return result


def _line(q, p, indices, allowance):
    """Keep a near-collinear seam between the same ends after fitting.

    On some donated models the third vertex is less than a micron
    from the long edge. Moving it independently produces a large fin.
    Share the correction between moving corners only, weighted by the
    original requested displacements.
    """
    if np.count_nonzero(allowance[indices]) == 1:
        q[indices] = p[indices]
        return
    edge = p[np.roll(indices, -1)] - p[indices]
    a, b, c = np.roll(indices, -np.argmax(np.sum(edge*edge, axis=1)))
    d = p[b] - p[a]
    t = (p[c] - p[a]) @ d / max(d @ d, 1e-30)
    j = [a, b, c]
    bary = np.array([t-1, -t, 1.])
    h = bary @ p[j]
    # Allow half a micron for float32 rounding at metre coordinates.
    h *= max(1., 5e-7 / max(1e-15, np.linalg.norm(h)))
    weight = bary * allowance[j]
    q[j] += np.outer(weight, h - bary @ q[j]) / max(1e-20, weight @ bary)


def _move(v, n, f, offset, least):
    """Weld shared corners. Constrain each face against the original mesh.

    A long thin face can turn inside out on a curved return. Project
    the displacements along the fit towards positive signed area.
    """
    p, first, ids = np.unique(v.astype(float), axis=0, return_index=True, return_inverse=True)
    ids = ids.ravel()
    f = f[(offset != 0).any(1)[f].any(1)]
    tri = ids[f]
    old = _area(p, tri)
    area = np.linalg.norm(old, axis=1)
    length = np.linalg.norm(offset[first], axis=1)
    axis = offset[first] / np.maximum(length[:, None], 1e-15)
    lo = least[first]
    hi = length + np.minimum(.35*length, .040)
    q = p + offset[first]
    for _ in range(96):
        # Test the actual packed vertices, including roundoff on short edges.
        packed = q.astype(np.float32)
        new = _area(packed.astype(float), tri)
        large = np.linalg.norm(new, axis=1) > 8*area + 4e-7
        bad = np.flatnonzero(large | (np.sum(new*old, axis=1) < .10*area**2))
        if not len(bad):
            required = lo > 0.
            if np.any(np.sum((packed[required] - p[required])*axis[required], axis=1) < lo[required] - 1e-6):
                raise ValueError("A constrained seam prevents the requested tyre clearance")
            out = packed[ids]
            return out, _normals(v, n, f, (out != v).any(1), old, new)
        for row in bad:
            j = tri[row]
            if area[row] < 1e-7:
                _line(q, p, j, length)
                continue
            a, b, c = q[j]
            current = np.cross(b-a, c-a)
            normal = -current if large[row] else old[row]
            edges = np.array([b-c, c-a, a-b])
            gradient = np.sum(np.cross(edges, normal) * axis[j], axis=1)
            amount = np.sum((q[j] - p[j]) * axis[j], axis=1)
            gradient[(gradient < 0) & (amount <= lo[j])] = 0
            gradient[(gradient > 0) & (amount >= hi[j])] = 0
            goal = -5*area[row]*np.linalg.norm(current) if large[row] else .22*area[row]**2
            gap = goal + 2e-7*np.abs(gradient).sum() - current @ normal
            step = gap * gradient / max(1e-30, gradient @ gradient)
            q[j] = p[j] + axis[j] * np.clip(amount+step, lo[j], hi[j])[:, None]
    raise ValueError("The proposed housing would fold a triangle")


def _station(sheet, rows, end, well):
    parts = sheet["parts"]
    names = ("wheel-fl", "wheel-fr") if end == "front" else ("wheel-rl", "wheel-rr")
    lock = .60 if end == "front" else 0.
    base = parts["wheel-rl"]["pivot"][2] - parts["wheel-fl"]["pivot"][2]
    pivot = np.asarray(parts[names[1]]["pivot"])
    radius = parts[names[1]]["radius"]
    bounds = [wheels.planted_inboard(v.astype(np.float32), parts[g]["pivot"], base, lock)
              for g, m, v, *_ in rows if g in names and m == "rubber"]
    if len(bounds) != 2:
        raise ValueError("Expected one pair of tyres per axle")
    limit = min(bounds) - .006

    def gauge(data):
        # The inner wall has no return inside the central 89% of the radius.
        points = [v for g, m, v, *_ in data if g == "body" and m == well["finish"]]
        if not points:
            raise ValueError("Missing wheel housing")
        x, r = _radii(np.vstack(points), pivot)
        return x[r < .89*radius].max()

    reach = gauge(rows)
    if reach <= limit + 1e-6:
        return None  # A second fit must leave the body byte-identical.
    wall, edge = well["wall"], well["edge"]
    if not (.15 < limit < wall < edge and abs(wall - reach) < .005):
        raise ValueError("Wheel housing differs from the measured adoption")
    return limit


def _wall(v, pivot, radius, well, limit):
    x, r = _radii(v, pivot)
    # Preserve the central 300 mm and the outside of the opening.
    wall, edge = well["wall"], well["edge"]
    strength = np.clip((x-.15)/(wall-.15), 0, 1) * _ease((edge-x)/(edge-wall))
    amount = strength * _ease((1.55-r/radius)/.45) * (wall-limit)
    v[:, 0] -= np.sign(v[:, 0]) * amount
    return np.where(r < .89*radius, np.maximum(0., x-limit), 0.)


def _return(v, pivot, radius, arch):
    """Lift the return facing the tread, tapering to zero before the visible lip."""
    x, r = _radii(v, pivot)
    a, b, c, d = arch["stations"]
    if not (0 < a < b <= c < d and 0 < arch["rise"] < .2*radius):
        raise ValueError("Check the measured return under the arch")
    strength = _ease((x-a)/(b-a)) * _ease((d-x)/(d-c))
    amount = strength * _ease((r/radius-.55)/.34) * _ease((1.35-r/radius)/.35)
    if arch.get("forward"):
        amount *= _ease((pivot[2]-v[:, 2]-.13)/.14)
    v[:, 1:] += (v[:, 1:] - pivot[1:]) * (amount * arch["rise"]/np.maximum(r, .01))[:, None]


def _append(v, n, f, shade, pieces, level):
    for points, normals, faces in pieces:
        f = np.vstack((f, faces + len(v)))
        v = np.vstack((v, points))
        n = np.vstack((n, normals))
        shade = np.r_[shade, np.full(len(points), level)]
    return v, n, f, shade


def _backing(v, n, f, shade, pivot, spec):
    """Dark well behind a high opening. The underside stays open at the axle."""
    _, y, z = pivot
    if not 0 < spec["span"] < spec["radius"]:
        raise ValueError("The backing must span less than a semicircle")
    along = np.linspace(-spec["span"], spec["span"], 21)
    high = y + np.sqrt(spec["radius"]**2 - along**2)
    low = y + spec["sill"]
    station, width, lip = np.asarray(spec["lip"]).T
    inner, outer = spec["inner"], spec["outer"]
    if (not np.all(np.diff(station) > 0) or station[0] > along[0] or station[-1] < along[-1]
            or not 0 < inner < outer < width.min() or min(high.min(), lip.min()) <= low):
        raise ValueError("The ends of the housing would fold under its sill")
    # Estimate the shade from the original underbody beside that axle.
    near = (np.abs(v[:, 2]-z) < spec["span"]) & (v[:, 1] <= high.max())
    if not near.any():
        raise ValueError("Missing original underbody beside the backing")
    dark = float(np.median(shade[near]))
    pieces = []
    for side in (-1, 1):
        def line(x, height):
            return np.column_stack(np.broadcast_arrays(side*x, height, along+z))

        top, edge = line(inner, high), line(outer, high)
        mouth = line(np.interp(along, station, width), np.interp(along, station, lip))
        for a, b in ((line(inner, low), top), (top, edge), (edge, mouth)):
            pieces.append(grid(np.stack((a, b)), flip=side < 0))
        for end in (0, -1):
            upper = np.array([top[end], edge[end], mouth[end]])
            lower = upper.copy()
            lower[:, 1] = low
            pieces.append(face(grid(np.stack((lower, upper))), pivot))
    return _append(v, n, f, shade, pieces, dark)


def _windows(v, n, f, shade, finish, spec):
    """Complete each measured pane once, with no second layer of transparent glass."""
    import shapely

    patches = []
    lower, upper = spec["height"]
    for side in spec["sides"]:
        x = side["x"]
        sign = np.sign(x)
        if finish == "paint":
            # Return the header and A-pillar behind the glass.
            for a, b, c, d, e, h in side["frame"]:
                u = x - sign * spec["return"]
                patch = np.array([[[u, a, c], [u, b, e]], [[u, a, d], [u, b, h]]])
                patches.append(face(grid(patch), (sign, 1.5, .6)))
            continue
        # Subtract the existing surface, including any holes in it. Keep
        # its boundary in place and turn only the new edge 3 mm inwards.
        faces = f[(np.abs(v[f, 0]-x).max(1) < .002) & (v[f, 1].max(1) < upper)]
        if not len(faces):
            raise ValueError("Missing measured side glazing")
        panes = shapely.union_all([shapely.Polygon(t) for t in v[faces, 1:]])
        if len(shapely.get_parts(panes)) != len(side["bays"]):
            raise ValueError("Unexpected side glazing layout")
        plane = np.median(v[faces, 0])
        for bottom, top, rear in side["bays"]:
            bay = shapely.Polygon([(lower, bottom), (upper, top), (upper, rear), (lower, rear)])
            if not .8 < panes.intersection(bay).area / bay.area < 1.:
                raise ValueError("Window no longer matches its measured surround")
            for piece in shapely.get_parts(bay.difference(panes)):
                yz, tri = fill(piece)
                edge = (yz[:, 0] == lower) | (yz[:, 0] == upper)
                points = np.c_[plane - sign * .003 * edge, yz]
                normals = np.zeros_like(points)
                normals[:, 0] = sign
                patches.append((points, normals, tri if sign > 0 else tri[:, ::-1]))
    near = (v[:, 1] > lower) & (v[:, 1] < upper)
    if not near.any() or not patches:
        raise ValueError("No window material at the measured height")
    return _append(v, n, f, shade, patches, float(np.median(shade[near])))


def fit(sheet, rows, wells, windows=None):
    """Apply the measured changes once, when the original inner walls are present."""
    limits = {}
    for end, well in wells.items():
        if end not in ("front", "rear"):
            raise ValueError("Unknown axle")
        if "wall" in well:
            limits[end] = _station(sheet, rows, end, well)
    if not any(limits.values()):
        return rows
    if None in limits.values():
        raise ValueError("Partially fitted wheel housings")
    if windows and not {"tint", "paint"}.issubset(m for g, m, *_ in rows if g == "body"):
        raise ValueError("Window surrounds need both paint and glazing")

    fitted = []
    for g, m, v, n, f, shade in rows:
        if g == "body":
            target = v.astype(float)
            minimum = np.zeros(len(v))
            backs = []
            for end, well in wells.items():
                part = sheet["parts"]["wheel-fr" if end == "front" else "wheel-rr"]
                pivot = np.asarray(part["pivot"])
                if m == well.get("finish"):
                    dx = _wall(target, pivot, part["radius"], well, limits[end])
                    minimum = np.maximum(minimum, dx)
                for arch in well.get("arches", ()):
                    if m in arch["finishes"]:
                        _return(target, pivot, part["radius"], arch)
                if (backing := well.get("backing")) and m == backing["finish"]:
                    backs.append((pivot, backing))
            offset = target - v
            if offset.any():
                minimum *= np.linalg.norm(offset, axis=1) / np.maximum(abs(offset[:, 0]), 1e-15)
                v, n = _move(v, n, f, offset, minimum)
            for pivot, backing in backs:
                v, n, f, shade = _backing(v, n, f, shade, pivot, backing)
            if windows and m in ("tint", "paint"):
                v, n, f, shade = _windows(v, n, f, shade, m, windows)
        fitted.append((g, m, v, n, f, shade))
    return fitted

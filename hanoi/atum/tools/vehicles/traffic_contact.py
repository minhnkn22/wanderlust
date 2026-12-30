"""Keep each tyre on its own contact plane after reducing a traffic copy.

Both distance meshes stand as one piece in distant.gd. Use the detailed tyre
as the reference, including its position under load. The moving wheels of the
close car need round tread through a full turn instead. See wheels.py.
"""

import numpy as np


def _tread(rows, wheel):
    # Include the turned groove on two-wheelers. Ignore unreferenced points.
    for i, (part, finish, _, _, faces, *_) in enumerate(rows):
        if part == wheel and finish in ("rubber", "groove") and len(faces):
            yield i, np.unique(faces)


def tread_priority(weight, middle, kind, names, whole, sheet):
    """Spend more of a far copy's triangle allowance on the rounded tyre bottoms.

    Use each tyre's own loaded height and road plane. The downward faces
    on the underside usually cost only 0.06, so multiplying the visible
    rubber weight alone can still let the bottom disappear. Set a 0.65
    floor here, then ease back to the usual cost by 42% of the distance
    from the road to the hub. The wheel support after packing is checked
    separately by gaps().
    """
    rubber = np.flatnonzero(np.isin(names, ("rubber", "groove"))[kind])
    if not len(rubber):
        return
    centres = middle[rubber]
    blend = np.zeros(len(centres))
    for part, wheel in sheet.get("parts", {}).items():
        if wheel.get("role") != "wheel":
            continue
        close = [whole[i][2][used] for i, used in _tread(whole, part)]
        if not close:
            continue
        tyre = np.vstack(close)
        low, high = tyre.min(0), tyre.max(0)
        height = float(wheel["pivot"][1]) - low[1]
        if not height > 0:
            raise ValueError(f"Check the tyre height of {part} before pricing its tread")
        # Some centres lie just outside the high-detail sidewall after wrapping.
        near = ((centres >= low - .05 * height) & (centres <= high + .05 * height)).all(1)
        y = (centres[near, 1] - low[1]) / height
        t = np.clip((.42 - y) / .27, 0., 1.)
        blend[near] = np.maximum(blend[near], t * t * (3. - 2. * t))
    old = weight[rubber]
    weight[rubber] = old + blend * (np.maximum(5. * old, .65) - old)


def gaps(whole, rows, sheet):
    """Signed support changes in mm, positive when a traffic tyre is higher."""
    whole, rows = list(whole), list(rows)

    def lowest(mesh, wheel, stage):
        lows = [mesh[i][2][used, 1].min() for i, used in _tread(mesh, wheel)]
        if not lows or not np.isfinite(lows).all():
            raise ValueError(f"Missing or invalid tread on {wheel} in the {stage} mesh")
        return float(min(lows))

    result = {}
    for part, wheel in sheet.get("parts", {}).items():
        if wheel.get("role") == "wheel":
            reference = lowest(whole, part, "close")
            result[part] = 1000. * (lowest(rows, part, "traffic") - reference)
    if not result:
        raise ValueError("No wheels in the assembled sheet")
    return result


def _patch(points, faces, tyre, pivot, height, top):
    """Follow only the connected bottom of a tyre across material seams.

    A visible piece of sidewall may have been assigned to the liner or rim.
    Moving the rubber alone can pull a long thin triangle inside out. A box
    alone can move another object standing next to the wheel.
    """
    x, _, z = pivot
    low = ((points[:, 1] < top) & (abs(points[:, 0] - x) < height)
           & (abs(points[:, 2] - z) < 1.08 * height))
    reached = np.zeros(len(points), bool)
    reached[tyre] = points[tyre, 1] < top
    near = faces[low[faces].sum(1) >= 2]
    count = 0
    while reached.sum() != count:
        count = reached.sum()
        joined = near[reached[near].any(1)]
        reached[joined[low[joined]]] = True
    return np.flatnonzero(reached)


def _profile(reference, reduced, blend, pivot):
    """Choose how much to draw a wide, flattened patch towards the axle.

    The lowest point on a coarse tyre can be well ahead of the hub. Pulling
    that point straight down creates a bump on the outline. Compare the lower
    arc with the detailed wheel in 25 directions. Only narrow it if the mean
    error improves by 0.15 mm or more without losing the worst direction.
    """
    angle = np.radians(np.arange(-60, 61, 5))
    rays = np.array([-np.cos(angle), np.sin(angle)])
    target = ((reference[:, 1:] - pivot[1:]) @ rays).max(0)
    test = reduced[:, 1:] - pivot[1:]

    def score(amount):
        outline = test.copy()
        outline[:, 1] *= 1. - blend * amount
        error = abs((outline @ rays).max(0) - target)
        return error.mean(), error.max()

    best, limit = score(0.)
    shrink = 0.
    for amount in (.09, .18, .25):
        mean, worst = score(amount)
        if mean < best - .00015 and worst <= limit:
            best, shrink = mean, amount
    return shrink


def match(rows, whole, sheet):
    """Return pack.glb rows matching each original tyre within 1.5 mm.

    No extra triangles. Use the same motion for coincident vertices, including
    those split for different normals and finishes. Keep every upper point and
    every disconnected component in place. All dimensions are metres.
    """
    rows = list(rows)
    if not rows:
        return rows
    offset = np.r_[0, np.cumsum([len(r[2]) for r in rows])]
    points, index = np.unique(np.vstack([r[2] for r in rows]), axis=0, return_inverse=True)
    index = index.ravel()
    faces = np.vstack([index[offset[i] + row[4]] for i, row in enumerate(rows)])
    fitted = points.astype(float)
    # Derivatives of (x, y', z') with respect to (x, y, z).
    dy, dz, shear = np.ones(len(points)), np.ones(len(points)), np.zeros(len(points))
    changed = np.zeros(len(points), bool)

    for part, wheel in sheet.get("parts", {}).items():
        if wheel.get("role") != "wheel":
            continue
        close = [whole[i][2][used] for i, used in _tread(whole, part)]
        copy = [index[offset[i] + used] for i, used in _tread(rows, part)]
        if not close or not copy:
            continue
        reference = np.vstack(close)
        tyre = np.unique(np.concatenate(copy))
        target = float(reference[:, 1].min())
        low = float(points[tyre, 1].min())
        move = target - low
        if abs(move) <= .0015:
            continue
        pivot = np.asarray(wheel["pivot"], float)
        height = pivot[1] - target
        if not np.isfinite(move) or not np.isfinite(pivot).all() or abs(move) > .35 * height:
            raise ValueError(f"Check the tyre of {part} before adjusting the contact patch")

        # Ease the displacement to zero 45% of the way up to this hub.
        top = target + .45 * height
        ix = _patch(points, faces, tyre, pivot, height, top)
        if changed[ix].any():
            raise ValueError("Two wheel contact patches share vertices")
        t = np.minimum(1., (top - fitted[ix, 1]) / (top - low))
        step = t * t * (3. - 2. * t)
        slope = -6. * t * (1. - t) / (top - low)
        fitted[ix, 1] += step * move
        dy[ix] += slope * move

        blend = np.zeros(len(points))
        blend[ix] = step
        shrink = _profile(reference, fitted[tyre], blend[tyre], pivot)
        along = (pivot[2] - points[ix, 2]) * shrink
        fitted[ix, 2] += along * step
        dz[ix] -= shrink * step
        shear[ix] = along * slope
        changed[ix] = True

    for i, (part, finish, v, n, f, *data) in enumerate(rows):
        ids = index[offset[i]:offset[i + 1]]
        moved = changed[ids]
        if not moved.any():
            continue
        # Inverse transpose of the local map, including the shear.
        ix = ids[moved]
        normal = n[moved].astype(float)
        normal[:, 2] /= dz[ix]
        normal[:, 1] = (normal[:, 1] - shear[ix] * normal[:, 2]) / dy[ix]
        normals = n.copy()
        normals[moved] = normal / np.maximum(1e-12, np.linalg.norm(normal, axis=1, keepdims=True))
        rows[i] = (part, finish, fitted[ids].astype(v.dtype), normals, f, *data)
    return rows

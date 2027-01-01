"""Recover light lost from small lamps reduced to one face in the far copy.

A single face at forty metres may be visible at only a few sample positions.
Compare the projected source sizes looking straight ahead and from both
corners. Keep the light centred and the neighbouring faces connected.
For a ribbon of brake lights inside a larger running light, keep every
corner fixed and assign adjacent red faces to the missing light.
"""

import numpy as np
from scipy.spatial import cKDTree

from .visibility import depth


def aperture(rows, sheet, name, hand, sign, yaw=0.):
    """Visible area of a small lamp at 0.5 mm sampling pitch, in square metres.

    Use hand = -1 for the left lamp, +1 for the right and sign = -1 for front,
    +1 for rear. Yaw is in degrees. An empty or oversized aperture gives zero.
    """
    if hand not in (-1, 1) or sign not in (-1, 1) or not np.isfinite(yaw):
        raise ValueError("Expected a lamp side, a viewing end and a finite yaw")
    points = [v[np.unique(f)] for _, look, v, _, f, *_ in rows if look == name and len(f)]
    if not points:
        return 0.
    points = np.vstack(points)
    points = points[points[:, 0] * hand > 0]
    if not len(points) or np.ptp(points, axis=0).max() > .15:
        return 0.
    # Work out which side of the vehicle emits this light before the
    # projection can move it across the centre of the image.
    if yaw:
        c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
        view = np.array([[c, 0., -s], [0., 1., 0.], [s, 0., c]])
        points = points @ view
    low, high = points.min(0), points.max(0)
    step = .0005
    x, y = [np.arange(a - .002, b + .002, step) for a, b in zip(low[:2], high[:2])]
    light = np.full((len(y), len(x)), -np.inf)
    cover = light.copy()
    for _, look, v, _, f, *_ in rows:
        if sheet["finishes"].get(look, {}).get("kind") == "glass":
            continue
        if yaw:
            v = v @ view
        t = v[f]
        nearby = ((t[:, :, :2].max(1) >= low[:2] - .003).all(1)
                  & (t[:, :, :2].min(1) <= high[:2] + .003).all(1)
                  & ((sign * t[:, :, 2]).max(1) >= (sign * points[:, 2]).min() - .01))
        a, b, c = t[nearby].transpose(1, 0, 2)
        faces = f[nearby][np.cross(b - a, c - a)[:, 2] * sign > 0.]
        if len(faces):
            distance = depth(v, faces, x, y, axis=2, sign=sign)
            if look == name:
                light = np.maximum(light, distance)
            else:
                cover = np.maximum(cover, distance)
    return float((light > cover).sum() * step**2)


def _corrections(triangle, sign, close, copy):
    """In-plane dilation and at most 5° of yaw about the centre.

    A very small lamp can present the right area straight on yet all but
    disappear when a driver approaches from the other lane. Look at all
    three projections and keep a change only if none gets worse.
    """
    centre = triangle.mean(0)
    radius = triangle - centre
    a, b, c = triangle
    normal = np.cross(b - a, c - a) * (.5 * sign)
    views = np.radians([0., -35., 35.])

    # All three views must already see the unoccluded lens. Otherwise
    # projected facet area could be a poor guide to visibility.
    def projected(angles):
        return normal[2] * np.cos(angles) - normal[0] * np.sin(angles)

    if min(close) <= 1e-5 or min(copy) <= 1e-5 or (copy < .95 * projected(views)).any():
        return
    # Grow along the longest edge and across it separately. This lets
    # a close trim line constrain the width without freezing the height.
    edges = triangle - np.roll(triangle, 1, axis=0)
    axis = edges[np.argmax(np.sum(edges**2, axis=1))]
    along = np.outer(radius @ axis, axis) / (axis @ axis)
    across = radius - along
    scales = 1. + .02 * np.arange(23)
    grid = np.meshgrid(np.radians(np.arange(-5., 6.)), scales, scales, indexing="ij")
    yaw, length, width = (a.ravel() for a in grid)
    area = projected(yaw[:, None] + views) * (length * width)[:, None]
    diff = np.abs(area - close)
    valid = ((area <= 1.05 * close) & (diff <= abs(copy - close))).all(axis=1)
    valid &= np.maximum(length, width) <= 1.16 * np.minimum(length, width)
    # Give a glancing view extra weight without letting a sliver of light
    # dominate the fit. Reject moves larger than 5.7 mm before testing trim.
    cost = np.sum(diff**2 / np.sqrt(np.maximum(close, .2 * close.max())), axis=1)
    c, s = np.cos(yaw), np.sin(yaw)
    turns = np.repeat(np.eye(3)[None], len(yaw), axis=0)
    turns[:, 0, 0] = turns[:, 2, 2] = c
    turns[:, 0, 2], turns[:, 2, 0] = -s, s
    shape = along * length[:, None, None] + across * width[:, None, None]
    changes = shape @ turns - radius
    valid &= np.max(np.linalg.norm(changes, axis=2), axis=1) <= .0057
    trials = np.flatnonzero(valid)
    yield from changes[trials[np.argsort(cost[trials], kind="stable")]]


def _grow(rows, sheet, name, triangle, corrections):
    """Keep neighbours connected, within 80 to 125 percent of their original area."""
    shared = []

    def normal(t):
        a, b, c = t.transpose(1, 0, 2)
        return np.cross(b - a, c - a)

    for part, finish, v, _, f, *_ in rows:
        same = (v[:, None] == triangle[None]).all(2)
        touch = same.any(1)
        if touch.any():
            kind = sheet["finishes"].get(finish, {}).get("kind")
            if part != "far" or (finish != name and kind in ("glass", "inside", "lamp")):
                return
            adjacent = f[touch[f].any(1)]
            mapping = np.where(touch, same.argmax(axis=1), 3)
            q = v[adjacent]
            shared.append((v, touch, mapping[touch], q, mapping[adjacent], normal(q), finish == name))

    for change in corrections:
        delta = np.vstack([change, np.zeros(3)])
        for _, _, _, q, mapping, before, emitter in shared:
            after = normal(q + delta[mapping])
            old, new = (np.linalg.norm(a, axis=1) for a in (before, after))
            if not emitter and (new > 1.25 * old).any():
                break
            if ((new < .8 * old) | ((before * after).sum(1) < .995 * old * new)).any():
                break
        else:
            for v, touch, corners, *_ in shared:
                v[touch] += change[corners]
            return


def fit(made, whole, sheet, finishes):
    """Retain the area of isolated front or rear emitters reduced to a triangle.

    The fit leaves the facet centre, shading, count and material alone.
    Only try when a fully visible traffic facet is smaller by at least 14%.
    Skip long strips, multi-facet lamps, obstructed faces and centre lights.
    Limit the change to 5.7 mm per corner. Retain 80–125% of each
    neighbouring triangle and reject turns past about six degrees.
    """
    out = [(*row[:2], row[2].copy(), *row[3:]) for row in made]
    for name in sorted({finishes} if isinstance(finishes, str) else set(finishes)):
        if sheet["finishes"].get(name, {}).get("kind") != "lamp":
            raise ValueError(f"Unknown lamp finish {name}")
        parts = [(p, v, f) for p, m, v, _, f, *_ in made if m == name and len(f)]
        if len(parts) != 1 or parts[0][0] != "far":
            continue
        _, v, f = parts[0]
        for hand in (-1, 1):
            faces = f[(v[f][:, :, 0] * hand > .05).all(1)]
            if len(faces) != 1:
                continue
            triangle = v[faces[0]].astype(float)
            a, b, c = triangle
            sign = -1 if triangle[:, 2].mean() < 0. else 1
            area = np.cross(b - a, c - a)[2] * sign * .5
            if area < .00001:
                continue

            def samples(car):
                return np.array([aperture(car, sheet, name, hand, sign, yaw)
                                 for yaw in (0., -35., 35.)])

            target = samples(whole)
            if area < .86 * target[0]:
                corrections = _corrections(triangle, sign, target, samples(made))
                _grow(out, sheet, name, triangle, corrections)
    return out


def stop_faces(made, whole):
    """Select adjacent red facets to repair thin brake ribbons on a distant car.

    A centre stop light spans both halves. It can mask a missing outer
    light in missing_lamps(). In this arrangement, look separately at the
    two corners as seen by a following driver. If both survive, do nothing.
    """
    def area(q):
        a, b, c = q.transpose(1, 0, 2)
        return np.maximum(np.cross(b - a, c - a)[:, 2], 0.) * .5

    def rear(name):
        indices = [i for i, (p, m, *_) in enumerate(made) if p == "far" and m == name]
        if len(indices) != 1:
            raise ValueError(f"Expected one {name} finish on the distance body")
        index = indices[0]
        v, _, f = made[index][2:5]
        return index, v[f]

    lamps = [v[f] for _, m, v, _, f, *_ in whole if m == "brake"]
    if not lamps:
        raise ValueError("No brake lights on the source body")
    source = np.vstack(lamps)
    split = np.max(np.abs(source[:, :, 0])) * .5
    if not (np.abs(source[:, :, 0]).max(axis=1) < split).any():
        raise ValueError("Expected a separate central stop light")

    def side(q, hand):
        return q[:, :, 0].mean(axis=1) * hand > split

    _, copy = rear("brake")
    hands = (-1., 1.)
    kept = [area(copy[side(copy, h)]).sum() for h in hands]
    if min(kept) > 1.e-8:
        return {}

    i, donor = rear("tail")
    sizes = area(donor)
    changes = np.full(len(donor), "tail", object)
    for hand, existing in zip(hands, kept):
        corners = source[side(source, hand)]
        target = area(corners).sum()
        if target <= 1.e-8:
            raise ValueError("Expected two rear-facing outboard stop lights")
        # Take only adjacent red facets, at most a quarter of the running
        # light on this side. Keep each new face only if the area gets
        # closer to the original. Preserve the high stop, indicators,
        # normals, shading and triangle count.
        gap = cKDTree(corners.reshape(-1, 3)).query(donor.mean(axis=1))[0]
        outboard = side(donor, hand)
        candidates = outboard & (gap < .035) & (sizes > 1.e-8)
        limit = sizes[outboard].sum() * .25
        deficit = target - existing
        chosen = 0.
        for k in np.argsort(gap, kind="stable"):
            if candidates[k]:
                new = chosen + sizes[k]
                if new <= limit and abs(new - deficit) < abs(chosen - deficit):
                    chosen = new
                    changes[k] = "brake"
        if chosen + existing <= 1.e-8:
            raise ValueError("No matching running-light facet for the missing brake light")
    return {i: changes}

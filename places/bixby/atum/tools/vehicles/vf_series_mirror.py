"""Fit a convex side mirror and measure its aperture in car coordinates, in metres."""
import numpy as np
from shapely.geometry import MultiPoint

from . import shapes
from .visibility import depth


def _axis(normal):
    w = np.asarray(normal, float)
    if w.shape != (3,) or not np.isfinite(w).all() or w[2] <= 0.:
        raise ValueError("Expected the rear-facing (+Z) optical axis")
    return w / np.linalg.norm(w)


def seat(housing, lens, normal, *, clearance=.004, start=.018):
    """Roll the case into a plane behind the glass. Leave the painted nose intact.

    Pass every piece of a split housing with the same lens and axis. A point
    t metres past the start of the return travels t / (1 + t / stroke).
    This has unit derivative at the join and stays strictly increasing. Its
    derivative gives the inverse transpose for the shading normals.
    """
    if not np.isfinite([start, clearance]).all() or not start > clearance > 0.:
        raise ValueError("The return has to start behind its clearance plane")
    w = _axis(normal)
    v, n, *rest = housing
    t = np.maximum(v @ w - np.max(lens[0] @ w) + start, 0.)
    scale = 1. / (1. + t / (start - clearance))
    p = v + (t * (scale - 1.))[:, None] * w
    m = n + ((n @ w) * (scale ** -2 - 1.))[:, None] * w
    return p, shapes.nrm(m), *rest


def backing(lens, normal, *, depth=.026, width=.004):
    """A closed, tapered cup, with a dark lip just outside the optical aperture.

    Supply one unthinned, planar glass mesh. Its convex outline sets the
    width and height. The support plane sits 2.5 mm behind its front.
    """
    if not np.isfinite([depth, width]).all() or depth <= .007 or width <= 0.:
        raise ValueError("Expected a backing depth above 7 mm and positive rim width")
    w = _axis(normal)
    u = shapes.nrm(np.cross([0., 1., 0.], w))
    axes = np.stack([u, np.cross(w, u), w], axis=1)
    points = lens[0] @ axes
    plane = np.max(points[:, 2])
    curve = MultiPoint(points[:, :2]).convex_hull.simplify(.00020)
    if curve.geom_type != "Polygon" or curve.area < 1.e-6:
        raise ValueError("The mirror needs a two-dimensional aperture")
    ring = np.asarray(curve.exterior.coords)[:-1]
    if not curve.exterior.is_ccw:
        ring = ring[::-1]
    centre = (ring.min(0) + ring.max(0)) / 2.
    tangent = shapes.nrm(np.roll(ring, -1, axis=0) - ring)
    lateral = tangent[:, ::-1] * [1, -1]
    outward = shapes.nrm(lateral + np.roll(lateral, 1, axis=0))
    outward /= np.maximum(np.sum(outward * lateral, axis=1, keepdims=True), .65)
    section = [(.10, -.0025), (.20, -.0012), (.34, -.0003), (.49, .0002),
               (.72, .0002), (.92, -.0002), (1., -.0012), (1., -.0035), (.84, -.006)]
    rows = [np.c_[ring + offset * width * outward, np.full(len(ring), plane + height)]
            for offset, height in section]
    rows.append(np.c_[centre + .80 * (ring - centre), np.full(len(ring), plane - depth)])
    wall = shapes.grid(np.stack(rows) @ axes.T, closed=True)
    caps = []
    for row, sign in ((rows[0], 1), (rows[-1], -1)):
        p = np.vstack([row.mean(0), row]) @ axes.T
        n = np.tile(sign * w, (len(p), 1))
        i = np.arange(1, len(p))
        f = np.c_[np.zeros(len(i), int), i, np.roll(i, -1)]
        caps.append((p, n, f if sign == 1 else f[:, ::-1]))
    return shapes.join(wall, *caps)


def doors(meshes, normal, *, paint="paint", add_backing=False):
    """Fit the shared painted and dark shell of each front door mirror.

    Both finishes are cut from one grid. Work on that exact pair, not
    adjacent pieces of the door, then keep their cut line through thinning.
    The VF 8 already has its own moulded bezel.
    """
    covers = {}
    retained = {"black": [], paint: []}
    for part, sign in (("door-fr", 1), ("door-fl", -1)):
        glass, = meshes[part, "mirror"]
        direction = _axis(normal) * [sign, 1, 1]
        centre = np.mean(glass[0], axis=0)
        top = meshes[part, paint]
        base = meshes[part, "black"]
        pairs = [(i, j) for i, roof in enumerate(top) if np.max(abs(roof[0] - centre)) < .20
                 for j, dark in enumerate(base) if np.array_equal(roof[0], dark[0])]
        if len(pairs) != 1:
            raise ValueError(f"{part} needs one split mirror case")
        i, j = pairs[0]
        cover = top[i] = seat(top[i], glass, direction)
        edge = base[j] = seat(base[j], glass, direction)
        seam = cover[0][np.intersect1d(cover[2], edge[2])]
        retained[paint].append(seam)
        retained["black"].append(seam)
        if add_backing:
            bezel = backing(glass, direction)
            base.append(bezel)
            retained["black"].append(bezel[0])
        covers[part] = cover, edge
    return covers, {name: np.vstack(points) for name, points in retained.items()}


def glass_support(glass, opaque, *, gap=.025, pitch=.001):
    """Project one mirror and nearby opaque triangles along its optical axis.

    Arrays have shape (faces, 3, 3), in metres. Return fractions of the
    projected lens visible from the rear, backed by opaque geometry, and
    (among visible samples) backed within the requested gap. Pitch is the
    distance between sample centres on the glass, 1 mm by default.
    """
    glass = np.asarray(glass)
    opaque = np.asarray(opaque)
    if glass.shape[1:] != (3, 3) or opaque.shape[1:] != (3, 3) or not len(glass):
        raise ValueError("Supply a mirror and its nearby opaque triangles")
    if not np.isfinite(gap) or gap <= 0:
        raise ValueError("Expected a positive backing gap")
    if not np.isfinite(pitch) or pitch <= 0:
        raise ValueError("Expected a positive sample pitch")
    corners = glass.reshape(-1, 3).astype(float)
    centre = (corners.min(0) + corners.max(0)) * .5
    # An unsigned plane fit keeps the viewing side fixed even when
    # the mesh has the wrong winding.
    _, vectors = np.linalg.eigh(np.cov(corners.T))
    axis = vectors[:, 0]
    if axis[2] < 0.:
        axis *= -1.
    if axis[2] <= .87:
        raise ValueError("Side mirror does not face the rear of the car")
    across = np.cross([0., 1., 0.], axis)
    across /= np.linalg.norm(across)
    basis = np.stack([across, np.cross(axis, across), axis], axis=1)
    local = (corners - centre) @ basis
    # Sample the centres. Looking exactly down the edges of a glass
    # whose dimensions are whole millimetres can count an entire column
    # on a nearly vertical bevel. A thinner pitch resolves a narrow lip.
    x, y = [(np.arange(np.floor(q.min() / pitch), np.ceil(q.max() / pitch)) + .5) * pitch
            for q in local.T[:2]]

    def plane(tris, cull):
        q = (tris - centre) @ basis
        if cull:
            a, b, c = q.transpose(1, 0, 2)
            q = q[np.cross(b - a, c - a)[:, 2] > 0.]
        if not len(q):
            return np.full((len(y), len(x)), -np.inf)
        v = q.reshape(-1, 3)
        return depth(v, np.arange(len(v)).reshape(-1, 3), x, y, axis=2)

    target = np.isfinite(plane(glass, False))
    if not target.any():
        raise ValueError("Mirror is smaller than the sample grid")
    front = plane(glass, True)[target]
    behind = plane(opaque, True)[target]
    visible = np.isfinite(front) & (front > behind)
    return (float(np.mean(visible)), float(np.mean(np.isfinite(behind))),
            float(np.mean(front[visible] - behind[visible] < gap)) if visible.any() else 0.)


def _clip(triangles, near):
    """Clip against camera Z = -near before the perspective divide."""
    inside = triangles[:, :, 2] <= -near
    count = inside.sum(axis=1)
    pieces = [triangles[count == 3]]
    for n in (1, 2):
        selected = count == n
        if not selected.any():
            continue
        # Rotate the exceptional corner to the front, preserving winding.
        first = (inside[selected] == (n == 1)).argmax(axis=1)
        order = (first[:, None] + np.arange(3)) % 3
        q = triangles[selected][np.arange(len(first))[:, None], order]
        a, b, c = q.transpose(1, 0, 2)
        rays = q[:, 1:] - a[:, None]
        t = (-near - a[:, 2:3]) / rays[:, :, 2]
        ab, ac = (a[:, None] + t[:, :, None] * rays).transpose(1, 0, 2)
        if n == 1:
            pieces.append(np.stack([a, ab, ac], axis=1))
        else:
            pieces.append(np.stack([ab, b, c], axis=1))
            pieces.append(np.stack([ab, c, ac], axis=1))
    return np.concatenate(pieces)


def driver_view(rows, eye, side, clear, *, pitch=.001, near=.020, inner=.45):
    """Visible fraction of a side mirror and obstructions by (part, finish).

    Pass meshes at rest in car coordinates, the driver's eye, -1 for left
    or +1 for right, and the transparent finish names. The mirrors use finish
    'mirror'. Only the portion beyond 'inner' metres from the centre counts,
    excluding a central mirror. Supply already positioned cabin parts if used.
    Pitch is in metres at the lens, on a plane facing the eye. A two-sided
    outline catches backwards glass even when its whole front face is missing.
    """
    if side not in (-1, 1) or not np.isfinite([pitch, near, inner]).all() or min(pitch, near) <= 0 or inner < 0:
        raise ValueError("Expected side -1 or 1 and valid view dimensions")
    eye = np.asarray(eye, float)
    if eye.shape != (3,) or not np.isfinite(eye).all():
        raise ValueError("Expected a three-dimensional eye position")
    rows, clear = list(rows), set(clear)
    panes = [v[f[(v[f, 0] * side > inner).all(axis=1)]] for _, m, v, _, f, *_ in rows if m == "mirror"]
    if not any(len(q) for q in panes):
        raise ValueError("No glass for this side mirror")
    pane = np.concatenate(panes)
    centre = (pane.min((0, 1)) + pane.max((0, 1))) * .5
    distance = np.linalg.norm(eye - centre)
    if distance <= near:
        raise ValueError("The mirror is too close to the eye")
    axis = (eye - centre) / distance
    right = np.cross([0., 1., 0.], axis)
    if np.linalg.norm(right) < 1e-8:
        raise ValueError("Mirror is directly above or below the eye")
    right /= np.linalg.norm(right)
    frame = np.stack([right, np.cross(axis, right), axis], axis=1)

    def project(q):
        inv = -1. / q[:, :, 2]
        return np.concatenate([q[:, :, :2] * (distance * inv)[:, :, None], inv[:, :, None]], axis=2)

    glass = (pane - eye) @ frame
    if np.max(glass[:, :, 2]) > -near:
        raise ValueError("Near plane intersects the mirror")
    far = -np.min(glass[:, :, 2])
    pane = project(glass)
    x, y = [(np.arange(np.floor(q.min() / pitch), np.ceil(q.max() / pitch)) + .5) * pitch
            for q in pane.reshape(-1, 3).T[:2]]

    def image(t, cull=True):
        if cull:
            a, b, c = t.transpose(1, 0, 2)
            t = t[np.cross(b - a, c - a)[:, 2] > 0.]
        if not len(t):
            return np.full((len(y), len(x)), -np.inf)
        return depth(t.reshape(-1, 3), np.arange(3 * len(t)).reshape(-1, 3), x, y, axis=2)

    target = np.isfinite(image(pane, False))
    total = int(target.sum())
    if not total:
        raise ValueError("No sample inside the mirror")
    lens = image(pane)[target]
    closest = np.full(total, -np.inf)
    owner = np.full(total, -1, int)
    for i, (part, finish, vertices, _, faces, *_) in enumerate(rows):
        if finish == "mirror" or finish in clear:
            continue
        q = (vertices - eye) @ frame
        d = -q[:, 2]
        # Each frustum boundary is linear in camera space. A long triangle
        # may cross it with every vertex outside the final image.
        faces = faces[(d[faces] >= near).any(axis=1) & (d[faces] <= far).any(axis=1)]
        for k, line in enumerate((x, y)):
            s = q[:, k] * distance
            faces = faces[(s >= d * line[0])[faces].any(axis=1) & (s <= d * line[-1])[faces].any(axis=1)]
        if len(faces):
            z = image(project(_clip(q[faces], near)))[target]
            take = z > closest
            closest[take] = z[take]
            owner[take] = i
    visible = lens > closest
    blocked = {}
    for i, n in zip(*np.unique(owner[~visible], return_counts=True)):
        key = tuple(rows[i][:2]) if i >= 0 else ("mirror", "backface")
        blocked[key] = blocked.get(key, 0.) + int(n) / total
    return float(visible.mean()), blocked

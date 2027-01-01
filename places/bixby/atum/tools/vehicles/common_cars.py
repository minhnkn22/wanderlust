"""Fair the measured skins used by the traffic recipes.

All distances are metres. The fit and the cuts stay in the individual recipes.
Apply these operations before cutting the glass, laying down wipers or decals,
and deriving either side from the same half of the car.
"""

from math import comb

import numpy as np
from scipy import sparse
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d
from scipy.sparse.linalg import spsolve
from scipy.special import erf


def screen(pane, foot, header, pillar, *, curvature, across_first=False):
    """Fair a half windscreen on the existing, uniformly sampled Relief plane.

    The three supports constrain position, but often leave the middle of the
    glass free to bow inwards. Fit one surface with a weak transverse crown
    and a model-specific longitudinal curvature (estimated second derivative
    of the height over the pane plane, in 1/m). Ease that prior near the A
    pillar. Penalise variation in curvature including mixed derivatives so
    adjacent sections also reflect nearly the same strip of sky.
    """
    u, x = (pane.gv, pane.gu) if across_first else (pane.gu, pane.gv)
    nu, nx = len(u), len(x)
    if curvature <= 0 or not np.isclose(x[0], 0):
        raise ValueError("A positive crown and a half screen starting at the centre are required")
    raw = pane.h.reshape(pane.shape)
    heights = (raw.T if across_first else raw).ravel()

    # Project measured frame samples onto the already fitted pane, so we do
    # not pull the glass off its seat in order to follow a noisy photograph.
    samples = np.vstack([foot, header, pillar])
    p, q, _ = pane.foot(samples[samples[:, 0] > .001])
    supports = pane.spot(p, q)
    if across_first:
        supports = supports[:, np.arange(len(heights)).reshape(pane.shape).T.ravel()]
    before = pane.eval(p, q)

    def derivative(grid, order):
        delta = np.diff(grid)
        if np.any(delta <= 0) or not np.allclose(delta, delta[0]):
            raise ValueError("Fairing needs a uniform grid")
        weights = [comb(order, i) * (-1.) ** (order - i) for i in range(order + 1)]
        return sparse.diags(weights, range(order + 1), shape=(len(grid) - order, len(grid)),
                            dtype=float) / delta.mean() ** order

    def d(i, j):
        return sparse.kron(derivative(u, i), derivative(x, j), format="csr")

    # The end slope of the same not-a-knot cubic used by the cutter.
    # A first difference leaves a hard ridge on the reflected half.
    tangent = CubicSpline(x, np.eye(nx))(0., nu=1)
    tangent[abs(tangent) < 1e-5] = 0.
    centre = sparse.kron(sparse.eye(nu), sparse.csr_matrix(tangent))

    # Least squares in physical units. The residual on a support is worth
    # 1,200 ordinary height residuals. Keep a square tangent at the mirror.
    matrix = sparse.eye(len(heights)) + 1200.**2 * (supports.T @ supports)
    rhs = matrix @ heights
    weight = np.clip((.53 - x) / .18, .1, 1.)
    lengthwise = sparse.diags(np.tile(weight, nu - 2)) @ d(2, 0)
    along = sparse.diags(np.tile(weight, nu - 3)) @ d(3, 0)
    transverse = d(0, 2)
    rhs -= .75**2 * (lengthwise.T @ np.tile(weight * curvature, nu - 2))
    rhs -= .032**2 * (transverse.T @ np.full(transverse.shape[0], .30))
    for measure, scale in ((centre, 90.), (lengthwise, .75), (transverse, .032),
                           (along, .042), (d(0, 3), .009), (d(1, 2), .009), (d(2, 1), .009)):
        matrix += scale**2 * (measure.T @ measure)
    result = spsolve(matrix.tocsc(), rhs).reshape(nu, nx)
    pane.h = (result.T if across_first else result).ravel()
    # Remove the remaining slope from the weighted constraint.
    centreline(pane, across_first=across_first)
    shift = np.linalg.norm(before - pane.eval(p, q), axis=1).max()
    if not np.isfinite(shift) or shift > .001:
        raise ValueError(f"Windscreen moved {1000 * shift:.2f} mm at its frame")
    print(f"Windscreen frame movement at most {1000 * shift:.2f} mm")
    return pane


def ridge(*, line, high, wide, sharp, reach=.052):
    """Filter the path and taper along a pressed line, retaining both ends.

    The heights and traces start with different piecewise linear slopes. At a
    corner those cast triangular flashes across a door even on the unthinned
    mesh. Resample by distance and smooth in the crease's own coordinates,
    before subtracting the rise in the hull fit and again when cutting it.
    As in crease.Creased, each side width can be constant or a sample per
    station, independently of the height.
    """
    positions = np.asarray(line, float)
    if positions.ndim != 2 or positions.shape[1] != 2 or len(wide) != 2:
        raise ValueError("Expected a flat crease path with widths on both sides")
    distance = np.r_[0., np.cumsum(np.linalg.norm(np.diff(positions, axis=0), axis=1))]
    if not np.isfinite(distance[-1]) or distance[-1] <= 0. or reach <= 0.:
        raise ValueError("Crease length and smoothing distance must be positive")
    knots = np.linspace(0., distance[-1], max(8, int(distance[-1] / .004)))
    sigma = reach / knots[1]
    padding = int(np.ceil(4 * sigma))
    values = np.column_stack([positions, np.broadcast_to(high, len(positions))])
    rows = np.stack([np.interp(knots, distance, col) for col in values.T], axis=1)
    extended = np.pad(rows, ((padding, padding), (0, 0)), mode="reflect", reflect_type="odd")
    smooth = gaussian_filter1d(extended, sigma, axis=0)[padding:-padding]
    # Continue a dying crease into the quiet panel with zero tangent.
    # The path itself retains its measured end direction.
    for end in (0, -1):
        if values[end, 2] == 0:
            smooth[:, 2] *= erf(abs(knots - knots[end]) / (np.sqrt(2.) * reach))
    # Follow the original width profile on the new stations. Leaving a
    # varying width on the old stations would break the panel cutter.
    widths = tuple(np.interp(knots, distance, np.broadcast_to(w, len(distance))) if np.ndim(w) else w
                   for w in wide)
    return dict(line=smooth[:, :2], high=smooth[:, 2], wide=widths, sharp=np.hypot(sharp, .003))


def pull(skin, outline, recess, *, rise):
    """Sweep a closed pull over the traced door recess.

    Sample both edges on the flat cutter's map. Follow the measured width,
    round off the tips and bring the two feet through the cup. Between
    those feet the inside face clears the unpressed door by 4 mm.
    """
    import shapely
    from .shapes import ease, oval, tube

    u0, low, u1, high = outline.bounds
    if u1 - u0 <= .104 or rise <= .007:
        raise ValueError("Expected a horizontal car door handle")
    x = np.linspace(u0 + .0004, u1 - .0004, 81)
    rays = shapely.linestrings(np.stack([np.c_[x, x * 0 + low], np.c_[x, x * 0 + high]], axis=1))
    slices = shapely.intersection(rays, outline)
    if np.any(shapely.get_num_geometries(slices) != 1):
        raise ValueError("Door pull needs a single span at each section")
    edges = shapely.bounds(slices)[:, (1, 3)]
    if not np.isfinite(edges).all() or np.any(edges[:, 1] <= edges[:, 0]):
        raise ValueError("Cannot follow both edges of the door handle")
    edges = gaussian_filter1d(edges, .005 / (x[1] - x[0]), axis=0, mode="nearest")
    # Cluster sections near the ends to turn back into the door.
    t = np.sin(np.linspace(-np.pi / 2, np.pi / 2, 33))
    u = (u0 + u1) * .5 + ((u1 - u0) * .5 - .0002) * t
    a, b = (np.interp(u, x, column) for column in edges.T)
    path = np.c_[u, (a + b) * .5]
    end = np.minimum(u - u0, u1 - u)
    radius = np.sqrt(1. - np.maximum(1. - end / .007, 0.)**2)
    bridge = ease(np.clip((end - .016) / .036, 0., 1.))
    seat = -recess(path) - .004
    inner = seat + bridge * (.004 - seat)
    outer = .007 + (rise - .007) * ease(np.clip(end / .034, 0., 1.))
    scale = .5 * radius[:, None] * np.c_[b - a, outer - inner]
    section = scale[:, None, :] * oval(1., 1., 20, 3.0)
    section[:, :, 1] += .5 * (outer + inner)[:, None]
    return tube(skin.at(path), section, up=skin.normal(path).mean(axis=0), outward=True)


def _plate_frame(row):
    """Local X, Y and outward normal for car.gd's YXZ Euler order."""
    side = -1. if row.get("front", False) else 1.
    tilt = row.get("tilt", 0.)
    c, s = np.cos(tilt), np.sin(tilt)
    return np.array([[side, 0., 0.], [0., c, s * side], [0., -s, c * side]])


def plate_mounts(meshes, plates):
    """Fit dark backing plates between the bumper and car.gd's metal.

    The picture is replaceable. A support fits behind either the short
    330 × 165 mm format or the long 520 × 110 mm one. Size and rounding
    of the support are estimates. Fit the depth to this car's recess,
    skipping shallow seats with less than 8 mm behind most of the face.
    """
    from shapely.geometry import box
    from .shapes import plate
    from .visibility import depth

    pad = box(-.137, -.030, .137, .030).buffer(.008, quad_segs=3)
    across, up = np.linspace(-.145, .145, 59), np.linspace(-.038, .038, 17)
    for row in plates:
        centre = np.asarray(row["center"])
        frame = _plate_frame(row)
        side = frame[0, 0]
        backing = np.full((len(up), len(across)), -np.inf)
        for (part, _), pieces in meshes.items():
            if part != "body":
                continue
            for v, _, f, *_ in pieces:
                if np.max((v[:, 2] - centre[2]) * side) < -.16:
                    continue
                local = (v - centre) @ frame.T
                near = local[f, 2].max(axis=1) > -.12
                if near.any():
                    backing = np.maximum(backing, depth(local, f[near], across, up, axis=2))
        depths = -backing[np.isfinite(backing)]
        if len(depths) < .9 * backing.size:
            raise ValueError("Expected a bumper or tailgate behind the number plate")
        if np.median(depths) < .008:
            continue

        # Carry the backing through irregular relief, ignoring the deepest
        # 3% where a slit or crease can overstate the length of the return.
        reach = float(np.percentile(depths, 97)) + .004

        def place(xy, height):
            # The box is 3 mm thick. Seat the support 0.5 mm into its back.
            return centre + np.c_[xy, height - .001] @ frame

        carrier = plate(pad, place, reach, .002, 2)
        meshes.setdefault(("body", "trim"), []).append(carrier)


def _plate_edges(triangles, half):
    """Highest vertex or edge crossing within a plate rectangle."""
    # The support grid includes the four corners, but a slim grille bar
    # or its end can lie entirely between samples. A clipped triangle
    # reaches its maximum at a corner, a retained vertex, or where an
    # edge crosses a side of the rectangle. Include edge-on triangles.
    start = triangles.reshape(-1, 3)
    step = np.roll(triangles, -1, axis=1).reshape(-1, 3) - start
    inside = (np.abs(start[:, :2]) <= half).all(axis=1)
    top = start[inside, 2].max(initial=-np.inf)
    for axis in (0, 1):
        across = 1 - axis
        for edge in (-half[axis], half[axis]):
            distance = edge - start[:, axis]
            delta = step[:, axis]
            t = np.divide(distance, delta, out=np.full(len(start), -1.), where=delta != 0.)
            keep = ((t >= 0.) & (t <= 1.)
                    & (abs(start[:, across] + t * step[:, across]) <= half[across]))
            z = start[keep, 2] + t[keep] * step[keep, 2]
            top = max(top, z.max(initial=-np.inf))
    return top


def plate_fit(rows, sheet, *, replacement=(.33, .165), front=(.52, .11)):
    """Maximum face height and largest median support gap in plate-local mm.

    Inspect the packed body in its own plate frame. Car.plate places the
    picture at +2 mm, outside a 3 mm metal box. Check the declared size,
    the single-picture replacement, and where Car.takes_front uses it,
    the front of a paired set. Dimensions are (width, height) in metres.
    Pass None for an unavailable format. A missing bumper or tailgate
    gives an infinite support gap.
    """
    from .visibility import depth

    def size(dims):
        value = np.asarray(dims, float)
        if value.shape != (2,) or not np.all(np.isfinite(value) & (value > 0.)):
            raise ValueError("Expected a positive plate width and height in metres")
        return tuple(value)

    if replacement is not None:
        replacement = size(replacement)
    if front is not None:
        front = size(front)
    body = [(v, f) for part, _, v, _, f, *_ in rows if part == "body" and len(f)]
    peak, gap = [], []
    for row in sheet.get("plates", []):
        centre = np.asarray(row["center"])
        frame = _plate_frame(row)
        own = size(row["size"])
        sizes = {own}
        if replacement is not None:
            sizes.add(replacement)
        if front is not None and not row.get("short", False):
            same = all(abs(a - b) < .02 for a, b in zip(own, front))
            if row.get("front", False) or same:
                sizes.add(front)
        surfaces = []
        for v, f in body:
            local = (v - centre) @ frame.T
            face = local[f]
            lo, hi = face.min(axis=1), face.max(axis=1)
            if (hi[:, 2] > -.11).any():
                surfaces.append((local, f, lo, hi))
        for width, height in sorted(sizes):
            half = np.array([width, height]) / 2
            x = np.linspace(-half[0], half[0], 105)
            y = np.linspace(-half[1], half[1], 35)
            view = np.full((len(y), len(x)), -np.inf)
            for v, f, lo, hi in surfaces:
                near = ((hi[:, 2] > -.11) & (hi[:, :2] >= -half).all(axis=1)
                        & (lo[:, :2] <= half).all(axis=1))
                if near.any():
                    view = np.maximum(view, depth(v, f[near], x, y, axis=2))
                    peak.append(_plate_edges(v[f[near]], half))
            peak.append(view.max())
            middle = view[np.abs(y) < .03][:, np.abs(x) < .12]
            gap.append(-np.median(middle))
    if not peak:
        raise ValueError("Expected plate positions in the assembled vehicle sheet")
    return 1000. * max(peak), 1000. * max(gap)


def front_well(meshes, hubs, *, across=1., nose=1.):
    """Place the inner wall and notch the floor throughout front wheel travel.

    Use the actual tyre after turning it and before fitting the floor.
    Leave 6 mm inside the planted steering envelope. Extend the opening
    along Z by the radius of a sphere enclosing every wheel point, pivot
    movement due to pitch and a further 6 mm. The final inverse roll leaves
    Z unchanged. across and nose undo a recipe's later shell scaling.
    """
    from shapely.geometry import box
    from .wheels import planted_inboard

    front = np.asarray(hubs["f"])
    base = abs(hubs["r"][2] - front[2])
    width, radius = np.inf, 0.
    for hand, sign in (("l", -1), ("r", 1)):
        part = "wheel-f" + hand
        pivot = front * [sign, 1., 1.]
        tyre = np.vstack([m[0] for m in meshes[part, "rubber"]])
        width = min(width, planted_inboard(tyre, pivot, base, lock=.60))
        for (key, finish), pieces in meshes.items():
            if key == part:
                for vertices, *_ in pieces:
                    radius = max(radius, np.linalg.norm(vertices - pivot, axis=1).max())

    wall = np.floor((width - .006) * 1000.) * .001 / across
    rise = .0028
    pitch = .074 + .15 * rise
    y, z = front[1:]
    drift = abs(z) * (1. - np.cos(pitch)) + (y + rise) * np.sin(pitch)
    half = radius + drift + .006
    if wall <= .004 or half >= abs(z):
        raise ValueError("Front wheel opening reaches the centre of the car")
    # The inner liner is 4 mm thick. Cut the floor to its back edge.
    # The Morning scales only the part ahead of the axle by nose.
    return wall, box(wall - .004, z - half / nose, wall + 2. * radius, z + half)


def sill_return(stations, gauge=.004):
    """Closed return folded up from the right undertray edge into the rocker.

    Feed increasing (z, x_floor, y_floor, x_upper, y_upper) sections in metres.
    The outer face follows these two rails. Set the foot just inside the tray
    and tuck the upper rail behind the sill trim. The gauge extends inward.
    Mirror the finished mesh along with the rest of the right-hand bodywork.
    """
    from .shapes import grid, join
    rows = np.asarray(stations, float)
    if (rows.ndim != 2 or rows.shape[1] != 5 or len(rows) < 2
            or not np.isfinite(rows).all() or not np.isfinite(gauge) or gauge <= 0.):
        raise ValueError("Expected at least two finite sill sections and a positive gauge")
    z, x, y, u, v = rows.T
    if np.any(np.diff(z) <= 0.) or np.any(y >= v) or np.any(np.minimum(x, u) <= gauge):
        raise ValueError("The right sill must rise from the floor in increasing z order")
    bottom = np.column_stack((x, y, z))
    top = np.column_stack((u, v, z))
    inward = np.array([-gauge, 0., 0.])
    # Both long walls need the same diagonal. If the rail leans more at
    # one end, opposite diagonals can intersect even on a 4 mm wall.
    wall = np.stack([bottom, top])
    sides = [grid(wall), grid(wall + inward, flip=True),
             grid(np.stack([top, top + inward])),
             grid(np.stack([bottom + inward, bottom]))]
    ends = [grid(np.array([[bottom[i], bottom[i] + inward],
                           [top[i], top[i] + inward]]), flip=i == 0)
            for i in (0, -1)]
    return join(*sides, *ends)


def close_sills(meshes, *, edge, top):
    """Join both long, level edges of a 2 mm floor plate to the sills.

    Read the span at the supplied (x, y) from the actual tray, after the
    front wheel wells have been cut. The outer face sits 0.6 mm inside
    the plate. Sink the foot into it and terminate behind the sill trim.
    Return the corners to retain through reduction of the inner panels.
    """
    from .shapes import both
    pieces = meshes["body", "within"]
    x, y = edge
    u, v, w = np.vstack([m[0] for m in pieces]).T
    spans = []
    for side in (-x, x):
        for level in (y, y + .002):
            select = (abs(u - side) < 1e-6) & (abs(v - level) < 1e-6)
            spans.append(np.unique(w[select]))
    if (len(spans[0]) != 2 or not (spans[0][0] < 0. < spans[0][1])
            or any(not np.array_equal(s, spans[0]) for s in spans[1:])):
        raise ValueError("Expected two matching edges of the floor plate")
    outer = x - .0006
    section = [(z, outer, y + .0007, outer, top) for z in spans[0]]
    wall = both(sill_return(section))
    pieces.append(wall)
    return wall[0]


def header_liner(meshes, held, trace, *, rear=.032):
    """Back the join between the windscreen and the roof with a folded strip.

    Follow the recorded upper edge on the right half of the car, in metres.
    Keep the painted edge and the glass in place. The inner lip reaches
    24 mm forward under the dark border, dropping another 13.2 mm. The
    rear lip sits inside the leading edge of the roof. A deeper header
    can need a longer lip to block an oblique view into the shell.
    """
    from .shapes import grid, join
    points = np.asarray(trace, float)
    if (points.ndim != 2 or points.shape[1] != 3 or not np.isfinite(points).all()
            or not np.isfinite(rear) or rear <= 0.):
        raise ValueError("Expected a finite header trace and a positive rear overlap")
    right = points[points[:, 0] >= 0.]
    if len(right) < 2 or np.ptp(right[:, 0]) <= 0.:
        raise ValueError("The header needs at least two stations on the right half")
    right = right[np.argsort(right[:, 0])]
    x = np.linspace(-right[-1, 0], right[-1, 0], 33)
    y, z = [np.interp(abs(x), right[:, 0], q) for q in right.T[1:]]
    face = np.array([np.c_[x, y - .0272, z - .024],
                     np.c_[x, y - .014, z],
                     np.c_[x, y - .014, z + rear]])
    down = np.array([0., -.002, 0.])
    strip = join(grid(face), grid(face + down, flip=True),
                 grid(np.stack([face[0] + down, face[0]])),
                 grid(np.stack([face[-1], face[-1] + down])),
                 grid(np.stack([face[:, 0] + down, face[:, 0]], axis=1)),
                 grid(np.stack([face[:, -1], face[:, -1] + down], axis=1)))
    meshes["body", "within"].append(strip)
    held["within"] = np.vstack([held["within"], strip[0]]) if "within" in held else strip[0]


def liner_band(meshes, pivot, *, across, height, reach=.185, offset=0.):
    """Preserve a band of both wheel wells through reduction.

    Select points on the `within` finish by distance from the centre plane,
    height from the road and reach fore and aft of the selected station.
    A positive offset moves this station towards the rear of the vehicle.
    Use metres. A long chord can put an otherwise hidden liner inside a
    turning tyre, or through the painted sill at the foot of an arch.
    """
    panels = np.vstack([m[0] for m in meshes["body", "within"]])
    x, y, z = panels.T
    selected = ((abs(z - (pivot[2] + offset)) < reach) & (y > height[0]) & (y < height[1])
                & (abs(x) > across[0]) & (abs(x) < across[1]))
    if not np.any(selected & (x < 0.)) or not np.any(selected & (x > 0.)):
        raise ValueError("Expected liner support at both wheels of the axle")
    return panels[selected]


def tread(rubber, hub):
    """One intact ring at the rolling radius of a turned tyre.

    These recipes turn a section about the X axle. Reduction can otherwise
    discard all the tread peaks at the same angle, making a flat spot.
    Return the actual mesh vertices, leaving the section and axle unchanged.
    """
    x, y, z = rubber.T
    radius = np.hypot(y - hub[1], z - hub[2])
    at = radius.argmax()
    ring = rubber[(abs(x - x[at]) < 1e-6) & (abs(radius - radius[at]) < 1e-6)]
    angles = np.sort(np.arctan2(ring[:, 1] - hub[1], ring[:, 2] - hub[2]))
    gaps = np.diff(np.r_[angles, angles[0] + 2 * np.pi])
    if gaps.max() > 2 * np.pi / 48 + 1e-6:
        raise ValueError("Expected a complete tread ring centred on the wheel hub")
    return ring


def repeater(cover, centre, path, section, *, outermost=False):
    """Seat a thin signal lens on the curved front of a door mirror.

    Each point on the recorded path defines the height and bearing of
    one section. Cast a horizontal ray out of the housing through that
    point, and put the centre of the section on the first face it meets.
    The outer half of the lens stays visible and its foot enters the
    moulding even where the housing turns round the tip. A single centre
    works for a rounded shell. For a wide, shallow case, supply one inner
    point per station and project along each section of the housing.
    With overlapping layers, pass outermost=True to seat the lens on the
    outside of the last layer. Keep the mounting arm out of the search.
    """
    from .shapes import tube
    points = np.asarray(path, float)
    centre = np.asarray(centre, float)
    if (points.ndim != 2 or points.shape[1] != 3 or len(points) < 2
            or centre.shape not in ((3,), points.shape) or not np.isfinite(points).all()
            or not np.isfinite(centre).all()):
        raise ValueError("Expected a mirror centre and a lens path in metres")
    origin = np.broadcast_to(centre, points.shape).copy()
    origin[:, 1] = points[:, 1]
    rays = points - origin
    reach = np.linalg.norm(rays, axis=1)
    if np.any(reach < 1e-6):
        raise ValueError("A lens station needs a bearing away from the mirror centre")
    triangles = np.vstack([v[f] for v, _, f, *_ in cover]).astype(float)
    a, b, c = triangles.transpose(1, 0, 2)
    u, v = b - a, c - a
    seated = []
    for source, direction in zip(origin, rays / reach[:, None]):
        p = np.cross(direction, v)
        det = (p * u).sum(axis=1)
        live = abs(det) > 1e-12
        det[~live] = 1.
        q = source - a
        h = np.cross(q, u)
        x, y = (p * q).sum(axis=1) / det, (h @ direction) / det
        step = (v * h).sum(axis=1) / det
        hit = live & (step > 0.) & (x >= -1e-7) & (y >= -1e-7) & (x + y <= 1. + 1e-7)
        if not hit.any():
            raise ValueError("A lens station misses the mirror housing")
        distance = step[hit].max() if outermost else step[hit].min()
        seated.append(source + direction * distance)
    return tube(seated, section, outward=True)


def mirror_seams(meshes):
    """Vertices shared between sections of a door mirror housing.

    Each finish of the housing takes some faces of the same grid. Thin
    the painted and dark faces independently and the two cuts can disagree
    by a fraction of a millimetre. Retain their shared contour on both.
    """
    result = {}
    # Fixed mirrors can put the paintable cover and the lower trim on
    # different nodes. Use the glass on each side to locate its own case.
    for part in ("door-fl", "door-fr", "body"):
        members = ("body", "caps") if part == "body" else (part,)
        for glass, _, faces, *_ in meshes.get((part, "mirror"), ()):
            pane = glass[np.unique(faces)]
            centre = (pane.min(0) + pane.max(0)) * .5
            panels = [(m, v, f) for (p, m), items in meshes.items() if p in members and m != "mirror"
                      for v, _, f, *_ in items if abs(v - centre).max() < .18]
            for i, (name, v, f) in enumerate(panels):
                for other, points, faces in panels[:i]:
                    if v.shape != points.shape or not np.array_equal(v, points):
                        continue
                    shared = np.intersect1d(f, faces)
                    if len(shared):
                        for finish in sorted({name, other}):
                            result.setdefault(finish, []).append(v[shared])
    return {finish: np.vstack(places) for finish, places in result.items()}


def highlights(meshes, hubs, *, bonnet, panels, pulls, pull_finish="paint",
               paint_error=.00040, turn=.23, edge=.16, repeater_finish=None):
    """Reduction settings for the measured traffic bodies.

    bonnet is the front and rear Z of the crown. panels are Z spans and
    lower/upper Y on the broad door faces. pulls gives Z, Y and length of
    each door handle in metres. Protect *regions* on both halves.
    Retaining isolated vertices lets long triangles fan out from those points
    and break reflected lines. Use the same flags for the shaded body and
    its quick preview. A smaller body budget can relax the outer paint
    reduction while retaining the same protected samples. Set repeater_finish
    to retain that finish on both front doors when it belongs to their mirrors.
    """
    def points(part, finish):
        return np.vstack([m[0] for m in meshes[part, finish]])

    sides = np.vstack([points(part, finish) for part, finish in meshes
                       if finish == "paint" and (part == "body" or part.startswith("door-"))])
    x, y, z = sides.T
    crown = (abs(x) < .36) & (z > bonnet[0]) & (z < bonnet[1]) & (y > .65)
    flanks = np.zeros(len(sides), dtype=bool)
    for start, stop, bottom, top in panels:
        flanks |= (z > start) & (z < stop) & (y > bottom) & (y < top)

    def pockets(vertices):
        # Carry the local shade cast by a pull. Otherwise one gap can
        # throw a triangular dark streak across the whole door.
        x, y, z = vertices.T
        selected = np.zeros(len(vertices), dtype=bool)
        for station, height, length in pulls:
            beyond = np.maximum(abs(z - station) - .5 * length, 0.)
            pocket = (beyond / .065)**2 + ((y - height) / .090)**2 <= 1.
            if not np.any(pocket & (abs(x) > .60)):
                raise ValueError("Door pull outside the panel")
            selected |= pocket
        return selected & (abs(x) > .60)

    flanks |= pockets(sides)
    flanks &= abs(x) > .60
    if not crown.any() or not flanks.any():
        raise ValueError("No paint in the selected reflection regions")

    # The e34 uses the same tint for all its windows.
    glass = "windscreen" if ("body", "windscreen") in meshes else "tint"
    window = points("body", glass)
    pane = window[(abs(window[:, 0]) < .425) & (window[:, 2] < 0)]
    wheels = [tread(points(f"wheel-{end}{side}", "rubber"), hubs[end])
              for end in "fr" for side in "lr"]
    held = {"paint": sides[crown | flanks], glass: pane, "rubber": np.vstack(wheels)}
    if pull_finish != "paint":
        bars = np.vstack([points(part, finish) for part, finish in meshes
                          if finish == pull_finish and part.startswith("door-")])
        held[pull_finish] = bars[pockets(bars)]
    if repeater_finish is not None:
        # The normals bend round the lens. Treating them as a hard edge
        # introduces a sharp break in the highlight. Keep the original
        # sections on the mirrors without locking the larger body lamps.
        ends = [points(door, repeater_finish) for door in ("door-fl", "door-fr")]
        if repeater_finish in held:
            ends.append(held[repeater_finish])
        held[repeater_finish] = np.vstack(ends)
    for finish, contour in mirror_seams(meshes).items():
        held[finish] = np.vstack([held[finish], contour]) if finish in held else contour
    mirrors = {name: dict(error=.00036, turn=.21, edge=.16, keep_slivers=True)
               for name in ("roof", "rearscreen", "tint")}
    mirrors["windscreen"] = dict(error=.00011, turn=.32, keep_slivers=True)
    mirrors["paint"] = dict(error=paint_error, turn=turn, edge=edge, keep_slivers=True)
    return dict(held=held, mirrors=mirrors)


def centreline(surface, *, across_first=False, reach=.075):
    """Take out a cusp where a fitted half sheet meets its mirror.

    Correct just the transverse slope at the centre. The cubic correction
    dies out with zero slope and curvature, retaining the measured wings.
    """
    x = surface.gu if across_first else surface.gv
    rows = surface.h.reshape(surface.shape)
    across = rows.T if across_first else rows
    slope = CubicSpline(x, across, axis=1)(0., nu=1)
    basis = np.maximum(reach - x, 0.)**3
    correction = -slope[:, None] * basis / CubicSpline(x, basis)(0., nu=1)
    across += correction
    surface.grid()
    print(f"Centreline adjustment at most {abs(correction).max() * 1000:.2f} mm")
    return surface


def aperture(skin, outline, border):
    """Round the central join of the clear pane inside the ceramic border.

    A half-width trace can end at an angle to its mirror. Smooth the inboard
    opening across that mirror while leaving the seated perimeter, pillars
    and nominal border at the sides in place. Coordinates are distances
    along and across the glass on the panel cutter's flat map.
    """
    import shapely

    clear = skin.shrunk(outline, border)
    x = np.linspace(0., .45, 91)
    a, b = np.zeros_like(x), np.full_like(x, skin.size[0])
    rays = shapely.linestrings(np.stack([np.c_[a, x], np.c_[b, x]], axis=1))
    edges = shapely.bounds(shapely.intersection(rays, clear))[:, (0, 2)]
    if not np.isfinite(edges).all():
        raise ValueError("Expected the central 900 mm of a complete windscreen opening")
    smooth = gaussian_filter1d(edges, .05 / x[1], axis=0, mode="mirror")
    weight = np.clip((.30 - x) / .11, 0., 1.)
    delta = (smooth - edges) * (weight**2 * (3. - 2. * weight))[:, None]
    u, v = np.asarray(shapely.segmentize(clear, .008).exterior.coords).T
    low, high = (np.interp(v, x, col) for col in edges.T)
    start, stop = (np.interp(v, x, col) for col in delta.T)
    shift = start + (stop - start) * (u - low) / (high - low)
    fitted = shapely.Polygon(np.c_[u + shift, v])
    if not fitted.is_valid or not outline.buffer(.00001).covers(fitted):
        raise ValueError("Clear pane outside its frame or self-intersecting")
    print(f"Inner windscreen border adjustment at most {abs(shift).max() * 1000:.2f} mm")
    return fitted


def seat(surface, guide, weight, envelope, *, reach):
    """Set two independently fitted sheets onto one observed panel edge.

    Invoke on each sheet with the same guide in vehicle coordinates. Fit a
    Gaussian displacement field in its own grid, fading away from the line.
    Leave the radius and depth of the eventual shut line to the panel cutter.
    """
    from scipy.interpolate import RectBivariateSpline
    from scipy.spatial.distance import cdist

    u, v, height, miss = surface.drop(guide)
    if miss.max() > .001:
        raise ValueError("Panel guide outside the fitted sheet")
    raw = RectBivariateSpline(surface.gu, surface.gv, surface.h.reshape(surface.shape))
    wanted = weight * (height - raw.ev(u, v))
    centres = np.c_[u, v] / reach

    def kernel(points):
        return np.exp(-.5 * cdist(points, centres, metric="sqeuclidean"))

    # A small ridge penalty keeps adjacent measurements from fighting.
    coeff = np.linalg.solve(kernel(centres) + .22 * np.eye(len(centres)), wanted)
    surface.h += envelope * (kernel(np.c_[surface.U, surface.V] / reach) @ coeff)
    surface.grid()
    used = weight > .99
    errors = surface.foot(guide[used])[2]
    print(f"Panel guide miss at most {1000 * errors.max():.2f} mm")
    return surface


def wipers(heap, pane, foot, spans, *, inset=.0021, finish="trim", across_first=False):
    """Park each blade on the fitted windscreen, on cars without a rain rig.

    spans gives the X range of each parked blade in metres. Place the spindle
    over the ceramic border, below the blade and to its driver's side. The
    lower lip touches the sampled pane all along its length. The blade tapers
    towards both ends, with a taller fairing and the arm above it at midspan.
    """
    from .shapes import oval, tube

    def axes(u, v):
        return (v, u) if across_first else (u, v)

    # Uniform X across the vehicle and an oblique parameter up the glass.
    # Fair any small corners in the traced edge before following that edge.
    u, x = axes(*pane.foot(foot)[:2])
    order = np.argsort(x)
    width = np.linspace(0., x.max(), 160)
    base = gaussian_filter1d(np.interp(width, x[order], u[order]), .035 / width[1], mode="mirror")

    def on_glass(x, rise):
        x = np.atleast_1d(x)
        u = np.interp(abs(x), width, base)
        tangent = pane.frame(*axes(u, abs(x)))[int(across_first)]
        q = axes(u + rise / np.linalg.norm(tangent, axis=1), abs(x))
        direction = np.column_stack([np.where(x < 0., -1., 1.), np.ones((len(x), 2))])
        normal = pane.frame(*q)[2] * direction
        return pane.eval(*q) * direction - normal * inset, normal

    def add(points, section, up):
        heap.put("body", finish, tube(points, section, up=up, outward=True), mirror=False)

    for start, end in spans:
        if not -width[-1] < start < end < width[-1]:
            raise ValueError("Wiper outside the foot of the glass")
        t = np.linspace(0., 1., 25)
        lip, n = on_glass(start + (end - start) * t, .054 + .014 * t)
        section = np.array([[-1., 0.], [1., 0.], [2., 4.], [6., 5.],
                            [6., 7.], [2., 12.], [-4., 11.], [-6., 7.],
                            [-6., 5.], [-2., 4.]]) * .001
        taper = .65 + .35 * np.sin(np.pi * t)
        add(lip, taper[:, None, None] * section, n)

        # Spindle, spring arm and its saddle. The spindle reaches through
        # the black border. Only the rubber lip bears on the clear pane.
        root, axis = on_glass(start, .017)
        add(root + np.array([[-.012], [.023]]) * axis, oval(.014, .014, 12), (1., 0., 0.))
        mid = lip[12]
        add(lip[11:14] + .013 * n[11:14], oval(.008, .006, 8, 3.), n[11:14])
        f = np.linspace(0., 1., 11)
        a, b = root[0] + .019 * axis[0], mid + .017 * n[12]
        arm = a + (b - a) * f[:, None] + .014 * np.sin(np.pi * f[:, None]) * axis
        add(arm, (.99 - .25 * f[:, None, None]) * oval(.009, .005, 8, 3.), axis)

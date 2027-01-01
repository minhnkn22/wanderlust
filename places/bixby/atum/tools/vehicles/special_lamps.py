"""Small curved lamp covers with a common contour for the face and its return."""
import numpy as np
import shapely

from . import panels
from .shapes import both, fill, grid, join, nrm, smoothn
from .twowheel import reflector, tidy


def _sample_lamp(poly, step, symmetric):
    """Match both sides across the vertical meridian of a forward-facing cover."""
    if not symmetric:
        q, f = fill(poly, step)
        return q, f, shapely.segmentize(poly.exterior, step)
    # Cut along the centre plane. Triangulate one half against that
    # straight edge, then mirror its interior and its outside contour.
    left, bottom, end, top = poly.bounds
    if not left < 0 < end:
        raise ValueError("The lamp must straddle the centre")
    right = shapely.clip_by_rect(poly, 0., bottom-step, end+step, top+step)
    right = shapely.remove_repeated_points(right, tolerance=1e-8)
    if right.geom_type != "Polygon" or right.is_empty:
        raise ValueError("Expected one lamp on each side of the centre")
    # Bound displacement anywhere on the profile. A buffered spline
    # and its reflection can differ by a few nanometres.
    reflected = shapely.Polygon(np.asarray(poly.exterior.coords) * [-1., 1.])
    if shapely.hausdorff_distance(reflected, poly) > 1e-7:
        raise ValueError("Expected a symmetric forward-facing lamp")
    # pack.join snaps every point within .2 mm of the centre to X=0.
    # Remove intermediate knots in that strip before triangulating, so
    # the rounded edge and its face meet at the same centreline point.
    knots = np.asarray(right.exterior.coords)[:-1]
    close = (knots[:, 0] > 1e-10) & (knots[:, 0] < .0002)
    if close.any():
        clean = shapely.Polygon(knots[~close])
        if not clean.is_valid or shapely.hausdorff_distance(clean, right) > .00005:
            raise ValueError("Lamp edge too tight at the centre")
        right = clean
    q, f = fill(right, step)
    m = len(shapely.segmentize(right.exterior, step).coords)-1
    keep = q[:, 0] > 1e-10
    q[~keep, 0] = 0.
    edges = keep[:m]
    starts = np.flatnonzero(edges & ~np.roll(edges, 1))
    if len(starts) != 1 or np.count_nonzero(~edges) < 2:
        raise ValueError("The lamp must cross the centre along one straight segment")
    start = starts[0]
    length = edges.sum()
    border = np.arange(start-1, start+length+1) % m
    mirror = np.arange(len(q))
    mirror[keep] = np.arange(keep.sum())+len(q)
    rim = np.r_[border, mirror[border[-2:0:-1]]]
    q = np.vstack([q, q[keep]*[-1., 1.]])
    f = np.vstack([f, mirror[f[:, ::-1]]])
    order = np.r_[rim, np.setdiff1d(np.arange(len(q)), rim)]
    c = shapely.LinearRing(q[rim])
    return q[order], np.argsort(order)[f], c


def lens(poly, place, thick, radius, steps, step, *, symmetric=False, normal_step=None):
    """A cover with a rolled edge. 'place' maps outline coordinates and height into metres.

    'symmetric' pairs the rows of a headlamp in a front projection.
    'normal_step' measures its slope over a specified distance on each
    side of a point when the cowl fit has a coarser resolution.
    Draw the rim at every sampled boundary vertex. Connecting just the
    corners of the original polygon can cut straight through the lens on
    a curved panel. Keep one open boundary on the back, under the trim.
    """
    if not (0 < radius < thick and step > 0 and steps >= 1):
        raise ValueError("Invalid dimensions for the rolled edge")
    inner = panels.big(poly.buffer(-radius, quad_segs=6))
    if inner.is_empty or inner.interiors:
        raise ValueError("Expected a solid rolled lamp cover")
    q, f, ring = _sample_lamp(inner, step, symmetric)
    # Collinear samples on the boundary can form zero-area triangles
    # in the map. Discard them before bending it into three dimensions.
    a, b, c = q[f].transpose(1, 0, 2)
    signed = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1]) - (b[:, 1]-a[:, 1])*(c[:, 0]-a[:, 0])
    f = f[signed > 1e-12]
    p = place(q, np.zeros(len(q)))
    if symmetric:
        # Central headlamps can sample their fitted face on both sides
        # of the edge. Take its gradient across one cowl grid step.
        gauge = min(.003, step*.5) if normal_step is None else normal_step
        if not np.isfinite(gauge) or gauge <= 0.:
            raise ValueError("Expected a positive normal step")
        u, v = [place(q+d, np.zeros(len(q))) - place(q-d, np.zeros(len(q))) for d in np.eye(2)*gauge]
        n = nrm(np.cross(u, v))
    else:
        n = smoothn(p, f)
    invert = (n * (place(q, np.full(len(q), .001)) - p)).sum() < 0
    if invert:
        n, f = -n, f[:, ::-1]
    c = np.asarray(ring.coords)[:-1]
    if not np.array_equal(c, q[:len(c)]):
        raise ValueError("Lamp contour and triangulation disagree")
    # Distances are measured perpendicular to the edge. At a corner
    # march along the bisector, dividing by its normal component.
    d = nrm(np.roll(c, -1, axis=0) - c)
    outward = np.stack((-d[:, 1], d[:, 0]), axis=-1)
    if ring.is_ccw:
        outward = -outward
    mid = nrm(outward + np.roll(outward, 1, axis=0))
    offset = mid / np.maximum((mid*outward).sum(1, keepdims=True), .3)
    offset *= radius
    # At a tight concave turn limit each corner to two fifths of its
    # neighbouring edge. Even opposing mitres leave room for the bead.
    length = np.linalg.norm(np.roll(c, -1, axis=0)-c, axis=1)
    rate = d / length[:, None]
    enter = -(offset*np.roll(rate, 1, axis=0)).sum(1)
    leave = (offset*rate).sum(1)
    offset /= np.maximum(1., np.maximum(enter, leave)/.4)[:, None]
    a = np.linspace(0, np.pi/2, steps+1)
    levels = np.r_[radius*(np.cos(a)-1), -thick]
    xy = c + np.r_[np.sin(a), 1.][:, None, None]*offset
    rim = place(xy.reshape(-1, 2), np.repeat(levels, len(c))).reshape(len(levels), len(c), 3)
    rim[0] = p[:len(c)]
    v, normal, faces = grid(rim, closed=True)
    if ring.is_ccw == invert:
        normal, faces = -normal, faces[:, ::-1]
    # Both sides of the seam reflect in the same direction. At the
    # bottom of the quarter-round meet the wall's normal.
    band = normal.reshape(rim.shape)
    band[0] = n[:len(c)]
    band[-2] = band[-1]
    rim_indices = np.where(faces < len(c), faces, faces + len(p)-len(c))
    return np.vstack([p, v[len(c):]]), np.vstack([n, normal[len(c):]]), np.vstack([f, rim_indices])


def moulded(skin, poly, thick, sink, radius, step, steps, *, middle=False):
    """A lens fitted to a scooter fairing. 'middle' crosses the centre plane."""
    on = skin.spread if middle else skin.at
    return lens(tidy(poly), lambda q, z: on(q, z + thick - sink), thick, radius, steps, step)


def lamp(skin, poly, up, deep, pitch=(.012, .012), **k):
    """A clear lens over a field of reflector bowls in a fitted sheet."""
    glass = moulded(skin, poly, .0022, .0022-up, .0012, .008, 2)
    bowls = reflector(panels.big(poly.buffer(-.0012)),
                      lambda q, z: skin.at(q, z.reshape(-1, 1)+up-.0022), deep, pitch, **k)
    return glass, bowls


def wrap_lamp(skin, panel, thick, sink, radius, step):
    """A lens crossing the tail centre, with the rim on exactly the cap rows."""
    a, left, b, right = panel.bounds
    if not (0 <= radius < min(thick, (b-a)/2, right) and step > 0):
        raise ValueError("Invalid dimensions for the tail lamp")
    if panel.interiors or abs(left+right) > 1e-7 or abs(panel.area - (b-a)*(right-left)) > 1e-6:
        raise ValueError("A rectangular lamp, centred on its fitted sheet, is required")
    u = np.linspace(a+radius, b-radius, int(np.ceil((b-a)/step))+1)
    v = np.linspace(0., right-radius, int(np.ceil(right/step))+1)
    q = np.stack(np.meshgrid(u, v, indexing='ij'), axis=-1)
    high = thick-sink

    def points(z):
        flat = q.reshape(-1, 2)
        p = skin.at(flat, np.full(len(flat), z))
        p[flat[:, 1] == 0, 0] = 0
        return p.reshape(*q.shape[:-1], 3)

    top = points(high)
    out = nrm(points(high+.001) - top)
    return _rolled_tail(top, out, radius, thick)


def _rolled_tail(top, out, radius, thick):
    """Three outside returns on one half, with both corners mitred.

    A millimetre in the flat map can nearly vanish at a tail corner.
    Construct circular arcs in the plane normal to the finished edge.
    This keeps the physical radius and the same samples on both sides.
    """
    vertices, normal, faces = grid(top)
    invert = (out.reshape(-1, 3)*normal).sum() < 0
    if invert:
        faces = faces[:, ::-1]
    parts = [(vertices, out.reshape(-1, 3), faces)]
    edges = [np.s_[0, :], np.s_[:, -1], np.s_[-1, ::-1]]
    outward = [nrm(np.cross(np.gradient(top[e], axis=0), -out[e])) for e in edges]
    if invert:
        outward = [-s for s in outward]
    # Meet the other half square on the vehicle centre plane.
    outward[0][0, 0] = outward[2][-1, 0] = 0.
    outward = [nrm(s) for s in outward]
    offsets = [s.copy() for s in outward]
    for j in (0, 1):
        d, e = outward[j][-1], outward[j+1][0]
        turn = nrm(d+e)
        offsets[j][-1] = offsets[j+1][0] = turn / max(float(turn@d), .4)
    angle = np.array([0., np.pi/4, np.pi/2, np.pi/2]) if radius else np.full(2, np.pi/2)
    drop = radius*(1.-np.cos(angle))
    drop[-1] = thick
    for e, s, t in zip(edges, outward, offsets):
        base = out[e][:, None]
        wall = top[e][:, None] + t[:, None] * (radius*np.sin(angle))[None, :, None] - base*drop[None, :, None]
        n = base*np.cos(angle)[None, :, None] + s[:, None]*np.sin(angle)[None, :, None]
        v, _, f = grid(wall, flip=invert)
        parts.append((v, n.reshape(-1, 3), f))
    return both(join(*parts))


def dome(rows):
    """Front lens. Rings go from the bezel to one point on the optical axis."""
    rows = np.asarray(rows, dtype=float)
    if rows.ndim != 3 or rows.shape[2] != 3 or min(rows.shape[:2]) < 3:
        raise ValueError("Expected at least three rings of three points each")
    if np.ptp(rows[-1], axis=0).max() > 1e-10:
        raise ValueError("The last ring of a domed lamp must meet at its tip")
    # The last strip is a fan. grid drops the triangles of zero area.
    p, _, f = grid(rows, closed=True)
    along = np.gradient(rows, axis=0, edge_order=2)
    across = np.roll(rows, -1, 1) - np.roll(rows, 1, 1)
    n = nrm(np.cross(along, across)).reshape(-1, 3)
    count = rows.shape[1]
    tip = len(p) - count
    if n[:tip, 2].sum() > 0:
        n, f = -n, f[:, ::-1]
    n[tip] = [0., 0., -1.]
    return p[:tip+1], n[:tip+1], np.minimum(f, tip)


def round_lamp(centre, radius, depth, count=64):
    """A half ellipsoid from the circular rim to the crown in front of it."""
    if radius <= 0 or depth <= 0 or count < 3:
        raise ValueError("Expected a positive radius and depth for a round lamp")
    a = np.linspace(0., 2*np.pi, count, endpoint=False)
    radial = np.c_[np.sin(a), np.cos(a), np.zeros_like(a)]
    # Equal angle steps put more samples near the steep rim.
    t = np.linspace(np.pi/2, 0., 15)[:, None, None]
    return dome(centre + radius*np.sin(t)*radial - np.cos(t)*[0., 0., depth])

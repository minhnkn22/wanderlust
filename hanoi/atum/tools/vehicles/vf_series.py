"""Helpers for painted panels cut from the measured vehicle sheets."""
from dataclasses import dataclass
import json

import numpy as np
from scipy.interpolate import CubicHermiteSpline, CubicSpline, PchipInterpolator
from scipy.optimize import LinearConstraint, minimize

from .sheet import kr, rows


def review_recipe(here, work, expected):
    """Keep measured recipe sources read-only during an isolated build."""
    source = here / "recipe.json"
    existing = json.loads(source.read_text()) if source.exists() else {}
    # Dict equality alone misses paint order, which selects the first colour.
    if existing == expected and list(existing["paints"]) == list(expected["paints"]):
        return
    candidate = work / "recipe.json.new"
    candidate.write_text(json.dumps(expected, indent=1) + "\n")
    print(f"Review {candidate} before updating {source}")


def side_samples(vertices, limits, normals=None, facing=.50):
    """Samples on both sides of a body, in car metres.

    Limits are minimum distance from centre, bottom, top, front and rear.
    Supply normals to keep just the outer face. Omit them where the
    complete return, including the rim of a pane, needs to stay in place.
    """
    width, base, belt, front, back = limits
    x, y, z = vertices.T
    side = (abs(x) > width) & (y > base) & (y < belt) & (z > front) & (z < back)
    if normals is not None:
        side &= normals[:, 0] * np.sign(x) > facing
    return side


@dataclass(frozen=True)
class Highlights:
    """Paint samples to retain through both reductions, in car metres.

    Bonnet limits are half width, minimum height, front and back.
    Door limits are minimum distance from centre, bottom, top, front and
    back. For each end give the minimum distance from centre, bottom,
    top and Z where the corner begins. Use zero distance to include the
    centre seam across a bumper. Select by position so highlights
    continue across doors and their fixed neighbours. Exclude turned edges.
    """

    bonnet: tuple
    doors: tuple
    tail: tuple = ()
    nose: tuple = ()

    def select(self, v, n):
        x, y, z = v.T
        width, base, front, back = self.bonnet
        top = (abs(x) < width) & (y > base) & (z > front) & (z < back) & (n[:, 1] > .38)
        keep = top | side_samples(v, self.doors, n, .68)
        for direction, end in ((1, self.tail), (-1, self.nose)):
            if end:
                width, base, belt, start = end
                corner = ((width == 0) | (abs(x) > width)) & (y > base) & (y < belt)
                keep |= corner & (direction * (z - start) > 0) & (direction * n[:, 2] > .12)
        return keep

    def held(self, groups, *, wing=()):
        """Retain the remaining samples on the wing above the wheel.

        The initial thinning already follows the folds there. Keep their
        neighbours through the final reduction, where the bright strip
        can otherwise break up. Same limits as the door field.
        """
        places = []
        for (_, finish), pieces in groups.items():
            if finish != "paint":
                continue
            for v, n, *_ in pieces:
                keep = self.select(v, n)
                if wing:
                    keep |= side_samples(v, wing, n, .48)
                places.append(v[keep])
        return {"paint": np.vstack(places)}


def optics(finishes, gap):
    """Use the benchmark's estimated clearcoat and glass response.

    Keep the model's pigment, flake, metal and visible transmission.
    Paint shader gap is a fraction of 15 mm, taken from the door cut.
    """
    specular = {
        "windscreen": .55, "rearscreen": .43, "roof": .46, "tint": .42,
        "pane-l": .50, "pane-r": .50, "lens": .27, "smoke": .40,
    }
    for name, finish in finishes.items():
        if finish["kind"] == "paint":
            finish.update(rough=.34, coat_roughness=.17, gap=round(gap / .015, 3))
        elif finish["kind"] == "glass" and name in specular:
            finish["outside_specular"] = specular[name]
    return finishes


def pressing(line, high, wide, sharp, at=None):
    """Sample a crease with a continuous tangent and a gentle runout.

    `line` is in flat sheet metres. Height marks are either at those
    points or at fractions `at` along the line. A linear ramp makes a
    hard transverse line in a reflection wherever its slope changes.
    Keep each marked height, with no overshoot and level ends.
    """
    length = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    sample = np.linspace(0, 1, max(60, int(np.ceil(length[-1] / .004)) + 1))
    path = length / length[-1]
    if at is None:
        at = path
    slope = PchipInterpolator(at, high).derivative()(at)
    slope[0] = slope[-1] = 0
    return dict(
        line=CubicSpline(path, line)(sample),
        high=CubicHermiteSpline(at, high, slope)(sample),
        wide=wide,
        sharp=sharp,
    )


def fair_recess(points, depth, step, stiff):
    """Fair a stamped pocket sampled on a square grid, in metres.

    A depth based on distance to the nearest part of the rim can leave
    a ridge down the middle. Penalize squared curvature across the whole
    pocket. `stiff` sets the scale over which the press can turn. The rim
    stays in place, with zero depth beyond it. Keep the peak depression.
    For local recesses only. The sparse solve spans the enclosing box.
    """
    from scipy.sparse import diags, eye, kronsum
    from scipy.sparse.linalg import spsolve

    if not (0 < step < np.inf and 0 < stiff < np.inf):
        raise ValueError("Expected positive step and stiffness")
    points, depth = np.asarray(points), np.asarray(depth)
    if (points.shape != (len(depth), 2) or depth.ndim != 1 or not len(depth)
            or not np.isfinite(points).all() or not np.isfinite(depth).all()
            or depth.min() < 0 or depth.max() <= 0):
        raise ValueError("Expected grid points with inward depths")
    q = (points - points.min(0)) / step
    if np.any(np.abs(q - np.rint(q)) > 1e-5):
        raise ValueError("Recess points must fall on one grid")
    cells = np.rint(q).astype(int) + 2
    height, width = cells.max(0) + 3
    where = cells[:, 1] + cells[:, 0] * width
    if len(np.unique(where)) != len(where):
        raise ValueError("Duplicate sample in recess")

    def second(n):
        return diags([1., -2., 1.], [-1, 0, 1], shape=(n, n))

    # Keep only columns inside the outline. The surrounding rows still
    # count towards bending, clamping each edge to the unpressed panel.
    laplace = kronsum(second(width), second(height), format="csc")[:, where]
    plate = eye(len(depth), format="csc") + (stiff / step)**4 * (laplace.T @ laplace)
    out = np.maximum(0, spsolve(plate, depth))
    return out * (depth.max() / out.max())


def fair_windscreen(sheet, centre, sight, tolerance, *, controls=None, stiff=.006):
    """Remove a reverse bend from a fitted half screen, leaving its edges fixed.

    `sight` gives the half width, front and back in car metres over which
    the glass must crown. Limit the lift at every grid point to `tolerance`.
    When the roof is on this same sheet, `controls` limits the movable net
    to a maximum width and rearward position. Keep the fitted X and Z.
    """
    if centre not in ("u0", "v0"):
        raise ValueError("Expected a sheet starting on the centre plane")
    width, front, back = sight
    n = sheet.nu * sheet.nv
    net = np.arange(n).reshape(sheet.nu, sheet.nv)
    if centre == "v0":
        net = net.T
    free = net[1:-1, 1:-1].ravel()
    if controls:
        free = free[(sheet.C[free, 0] < controls[0]) & (sheet.C[free, 2] < controls[1])]
    move = np.eye(n)[:, free]
    move[net[0]] = move[net[1]]  # preserve the tangent on the centre plane

    # Sample the fit through the sight area and a margin either side.
    count = (41, (net.shape[1] - 3) * 12 + 1)
    if centre == "v0":
        count = count[::-1]
    u, v = np.meshgrid(np.linspace(*sheet.gu[[0, -1]], count[0]),
                       np.linspace(*sheet.gv[[0, -1]], count[1]))
    x, _, z = sheet.eval(u.ravel(), v.ravel()).T
    near = (x <= width + .15) & (z >= front - .16) & (z <= back + .08)
    u, v = u.ravel()[near], v.ravel()[near]

    # Express Y and each possible change of Y as functions of X and Z.
    # A straight path in the road frame need not follow the spline knots.
    coeff = np.column_stack((sheet.C, move))

    def basis(i, j):
        return kr(rows(sheet.tu, u, i), rows(sheet.tv, v, j)) @ coeff

    g, a, b = basis(0, 0), basis(1, 0), basis(0, 1)
    ax, az, bx, bz = a[:, [0]], a[:, [2]], b[:, [0]], b[:, [2]]
    det = ax * bz - az * bx
    if not len(g) or not len(free) or np.any(np.abs(det) < 1e-8):
        raise ValueError("Windscreen must be a height field over the sight area")
    ux, vx, uz, vz = bz / det, -az / det, -bx / det, ax / det
    dx, dz = a * ux + b * vx, a * uz + b * vz
    uu, uv, vv = basis(2, 0), basis(1, 1), basis(0, 2)

    def second(um, vm, un, vn):
        q = uu * um * un + uv * (um * vn + vm * un) + vv * vm * vn
        return q - dx * q[:, [0]] - dz * q[:, [2]]

    xx = second(ux, vx, ux, vx)
    xz = second(ux, vx, uz, vz)
    zz = second(uz, vz, uz, vz)

    # Smallest smooth change compatible with a slight crown. Work in
    # millimetres for the solve. An estimated 0.04 / m leaves room for
    # interpolation between the samples of this constraint.
    visible = (g[:, 0] <= width) & (g[:, 2] >= front) & (g[:, 2] <= back)
    bend = zz[visible]
    if not len(bend):
        raise ValueError("No samples inside the windscreen sight area")
    A = np.vstack([g[:, 3:], stiff * np.vstack([xx, xz, zz])[:, 3:],
                   .003 * np.eye(len(free))])
    Q = A.T @ A / len(g)
    crown = LinearConstraint(bend[:, 3:], -np.inf, (-.04 - bend[:, 1]) * 1000)
    fit = minimize(lambda d: d @ Q @ d, np.zeros(len(free)), jac=lambda d: 2 * Q @ d,
                   method="SLSQP", constraints=crown, tol=1e-6, options={"maxiter": 200})
    change = move @ fit.x * .001
    lift = np.max(np.abs(sheet.G @ change))
    if not fit.success or not lift <= tolerance:
        raise ValueError(f"Windscreen fit outside tolerance ({lift * 1000:.2f} mm, {fit.message})")
    sheet.C[:, 1] += change
    sheet.grid()
    return lift

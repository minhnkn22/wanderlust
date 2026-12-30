"""Fair side windows before packing. Keep the measured frame and rolled rim."""

import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.spatial import Delaunay, cKDTree

from .panels import inside

# Vertical and longitudinal sample spacing in metres.
PITCH = (.010, .023)


def _rim(v, n, f):
    # panels.cut starts a fresh ring at the edge of the centre patch.
    # Require one loop with the same winding and separate side walls.
    places = np.unique(v, axis=0, return_inverse=True)[1].ravel()
    repeated = np.flatnonzero(np.bincount(places)[places] > 1)
    if len(repeated) < 8 or len(repeated) % 2:
        raise ValueError("Expected one rolled window")
    first, again = np.split(repeated, 2)
    size, face = len(first), int(again[0])
    if (face <= size or not np.array_equal(first, np.arange(size))
            or not np.array_equal(again, first + face)
            or not np.array_equal(v[first], v[again])
            or not np.allclose(n[first], n[again])
            or len(v) - face not in (5 * size, 6 * size)
            or ((f < face).any(1) & (f >= face).any(1)).any()):
        raise ValueError("Window edge does not match the start of the roll")
    rim = f[(f >= face).all(1)]
    if len(rim) != 6 * size:
        raise ValueError("Expected the three rolled strips of a closed outline")
    return size, face, rim


def _tile(edge, pitch):
    """Use more samples vertically, where the glass turns in to meet the roof."""
    frame = edge / pitch
    steps = [np.arange(a + .5, b, 1.) for a, b in zip(frame.min(0), frame.max(0))]
    grid = np.stack(np.meshgrid(*steps, indexing="ij"), axis=-1).reshape(-1, 2)
    middle = .5 * (frame + np.roll(frame, -1, axis=0))
    radius = np.linalg.norm(frame - middle, axis=1)
    d, index = cKDTree(np.vstack((frame, middle))).query(grid)
    use = (d > np.maximum(.50, radius[index % len(edge)] * 1.04)) & inside(grid, frame)
    points = np.vstack((frame, grid[use]))
    tri = Delaunay(points).simplices
    tri = tri[inside(points[tri].mean(axis=1), frame)]
    # Every measured edge must still meet its own segment on the roll.
    order = np.arange(len(edge))
    wanted = np.sort(np.c_[order, np.roll(order, -1)], axis=1)
    sides = np.sort(np.vstack([tri[:, [k, k - 1]] for k in range(3)]), axis=1)
    unique, counts = np.unique(sides, axis=0, return_counts=True)
    if counts.max() != 2 or set(map(tuple, unique[counts == 1])) != set(map(tuple, wanted)):
        raise ValueError("Side window triangulation left an opening against the rim")
    return np.vstack((edge, grid[use] * pitch)), tri


def window(v, n, f, *, pitch=PITCH):
    """Fit one rolled side pane from panels.cut and return the mesh and its face.

    Coordinates are metres. The side must be a graph X(Y,Z) with one outline,
    no holes and three rolled strips. The cutter keeps the wall in another mesh.
    """
    pitch = np.asarray(pitch, float)
    if pitch.shape != (2,) or not np.isfinite(pitch).all() or (pitch <= 0).any():
        raise ValueError("Expected positive vertical and longitudinal pitches")
    size, face, rim = _rim(v, n, f)
    old = v[:face].astype(float)
    x, points = old[:, 0], old[:, 1:]
    hand = np.sign(x.mean())
    if not hand or (x * hand <= 0.).any() or (n[:face, 0] * hand <= 0.).any():
        raise ValueError("Expected outward glass on one side of the vehicle")

    # The shell also carries pressed lines. Let the pane settle into its
    # frame without following every local change in the slope of the metal.
    # A quintic radial basis with a quadratic tail preserves a simple bow.
    # Measure glazing along the frame more tightly than across the opening.
    smoothing = np.full(face, 1e-4)
    smoothing[:size] = 1e-8
    fit = RBFInterpolator(points, x, kernel="quintic", degree=2, smoothing=smoothing)
    shift = np.abs(fit(points) - x)
    if shift.max() > .0032 or shift[:size].max() > .0001:
        raise ValueError("Side glass fit too far from measured openings or panel")

    samples, tri = _tile(points[:size], pitch)
    if hand < 0:
        tri = tri[:, ::-1]
    step = .0005
    slopes = [(fit(samples - d) - fit(samples + d)) / (2. * step) for d in np.eye(2) * step]
    normals = np.c_[np.ones(len(samples)), *slopes]
    normals *= (hand / np.linalg.norm(normals, axis=1))[:, None]
    patch = np.c_[fit(samples), samples]
    patch[:size] = v[:size]
    a, b, c = patch[tri].transpose(1, 0, 2)
    cross = np.cross(b - a, c - a)
    if ((cross[:, None] * normals[tri]).sum(axis=2) < .98 * np.linalg.norm(cross, axis=1)[:, None]).any():
        raise ValueError("Glass normals diverge at a side window")
    # Share the face directions with the top ring. All the positions of
    # the rolled edge, including its contact with the seal, stay in place.
    vertices = np.vstack((patch, v[face:]))
    directions = np.vstack((normals, normals[:size], n[face + size:]))
    indices = np.vstack((tri, rim.astype(np.int64) + (len(samples) - face)))
    return (vertices, directions, indices), patch


def side_panes(meshes, held, *, finish="tint", inner=.40, pitch=PITCH):
    """Replace only outboard side glazing. Protect its sampling through reduction."""
    keep = []
    changed = []
    for (part, look), pieces in meshes.items():
        if look != finish:
            continue
        for i, (v, n, f, *more) in enumerate(pieces):
            if not (v[:, 0].min() > inner or v[:, 0].max() < -inner):
                continue
            if more:
                raise ValueError("Side glazing must not have a pattern map")
            mesh, face = window(v, n, f, pitch=pitch)
            keep.append(face)
            changed.append((pieces, i, mesh))
    if not keep:
        raise ValueError("No side panes in the selected finish")
    if finish in held:
        keep.append(held[finish])
    for pieces, i, mesh in changed:
        pieces[i] = mesh
    held[finish] = np.vstack(keep)

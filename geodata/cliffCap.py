"""Bake an indexed bluff cap clipped exactly to the coast and inland extents.

Run from geodata after cliffRoute.py. Numeric heights belong to the game.
"""

from pathlib import Path
import json
from math import ceil, dist

import numpy as np
from scipy.spatial import Delaunay, cKDTree
import shapely as sh

SOURCE = Path("../src/builder")


def stations(line, spacing):
    samples = max(2, ceil(line.length / spacing))
    s = np.linspace(0, line.length, samples + 1)
    return sh.get_coordinates(sh.line_interpolate_point(line, s))


def road_rings(line):
    """Use a five metre step across the middle and both shoulders."""
    path = stations(line, 5)
    d = np.gradient(path, axis=0)
    normal = np.column_stack([-d[:, 1], d[:, 0]]) / np.linalg.norm(d, axis=1)[:, None]
    return np.concatenate([path + normal * offset for offset in (0, -10, 10)])


def cap(shore, sides, roads, grid):
    # The limits are inland cut edges; never simplify the coast vertices.
    raw = sh.Polygon(
        shore + [[shore[-1][0], sides[0][1] - 100], [shore[0][0], sides[0][1] - 100]]
    )
    region = raw.intersection(
        sh.Polygon(
            [
                *sides,
                [sides[-1][0], max(z for _, z in shore) + 40],
                [sides[0][0], max(z for _, z in shore) + 40],
            ]
        )
    )
    assert region.is_valid and region.geom_type == "Polygon"
    sh.prepare(region)
    edge = sh.get_coordinates(region.exterior)[:-1]
    shell = []
    for a, b in zip(edge, np.roll(edge, -1, axis=0)):
        shell.extend(np.linspace(a, b, ceil(dist(a, b) / grid), endpoint=False))
    edge = np.asarray(shell)
    frame = np.concatenate([road_rings(sh.LineString(line)) for line in roads])
    frame = frame[sh.contains_xy(region, *frame.T)]
    frame = frame[cKDTree(edge).query(frame)[0] > 0.5]
    # Avoid nearly coincident points where two runs meet.
    duplicates = {max(i, j) for i, j in cKDTree(frame).query_pairs(0.8)}
    frame = np.delete(frame, sorted(duplicates), axis=0)
    a, b, c, d = region.bounds
    grid_pts = (
        np.mgrid[a + grid / 2 : c : grid, b + grid / 2 : d : grid].reshape(2, -1).T
    )
    grid_pts = grid_pts[sh.contains_xy(region, *grid_pts.T)]
    grid_pts = grid_pts[
        cKDTree(np.concatenate([edge, frame])).query(grid_pts)[0] > grid * 0.31
    ]
    pts = np.unique(np.concatenate([edge, frame, grid_pts]).round(3), axis=0)
    # Rebuild the shell at export precision before clipping triangulation.
    mask = sh.Polygon(edge.round(3))
    sh.prepare(mask)
    tri = Delaunay(pts)
    hull = sh.polygons(pts[tri.simplices])
    interior = hull[sh.covers(mask, hull)]
    # Fill narrow concavities omitted at shore bends with constrained triangles.
    remainder = mask.difference(sh.coverage_union_all(interior))
    infill = sh.get_parts(sh.constrained_delaunay_triangles(remainder))
    faces = np.concatenate([interior, infill])
    assert sh.coverage_is_valid(faces)
    assert sh.coverage_union_all(faces).symmetric_difference(mask).area < 1e-5
    coords = sh.get_coordinates(sh.orient_polygons(faces, exterior_cw=True)).reshape(
        -1, 4, 2
    )
    lookup = {tuple(p): i for i, p in enumerate(pts)}
    indices = [lookup[tuple(p)] for p in coords[:, :3].reshape(-1, 2)]
    assert len(pts) <= 20000 and set(indices) == set(range(len(pts)))
    assert all(tuple(p) in lookup for p in shore if a <= p[0] <= c)
    area = sh.area(faces)
    assert area.min() > 0
    print(
        "Cap",
        len(pts),
        "points",
        len(faces),
        "triangles",
        round(mask.area),
        "m²",
        len(infill),
        "edge triangles",
    )
    return dict(points=pts.tolist(), indices=indices)


def write():
    site = json.loads((SOURCE / "westCliff.json").read_text())
    link = json.loads((SOURCE / "cliffLink.json").read_text())
    cap_data = cap(
        site["coast"],
        [[-2500, 610], [940, 610], [940, 800], [956, 800]],
        [site["road"], link["road"]],
        20,
    )
    (SOURCE / "cliffCap.json").write_text(
        json.dumps(cap_data, separators=(",", ":")) + "\n"
    )


if __name__ == "__main__":
    write()

"""Build a land mesh closed by the inland boundary of a geographic drive."""

from pathlib import Path
import json
from math import ceil, dist

import shapely as sh
import numpy as np
from scipy.spatial import Delaunay, cKDTree
from cliffCap import road_rings

ROOT = Path(__file__).resolve().parent.parent / "src/builder"


def closed_cap(road, coast, closure, marks, grid):
    # Keep road support consistent with the Santa Cruz cap. On the opposite
    # coast use the closed survey polygon so a returning peninsula stays valid.
    ring = np.array(coast + closure)
    boundary = []
    for a, b in zip(ring, np.roll(ring, -1, axis=0)):
        step = 18 if max(a[1], b[1]) < -3050 else grid
        boundary.extend(np.linspace(a, b, ceil(dist(a, b) / step), endpoint=False))
    shell = np.asarray(boundary).round(3)
    polygon = sh.Polygon(shell)
    assert polygon.is_valid
    sh.prepare(polygon)
    frame = road_rings(sh.LineString(road))
    for x, z in marks:
        patch = np.mgrid[-40:41:5, -40:41:5].reshape(2, -1).T
        frame = np.vstack((frame, patch + [x, z]))
    frame = frame[sh.contains_xy(polygon, *frame.T)]
    frame = frame[cKDTree(shell).query(frame)[0] > 0.6]
    frame = np.delete(
        frame, sorted({j for i, j in cKDTree(frame).query_pairs(0.8)}), axis=0
    )
    a, b, c, d = polygon.bounds
    fields = np.mgrid[a + grid / 2 : c : grid, b + grid / 2 : d : grid].reshape(2, -1).T
    fields = fields[sh.contains_xy(polygon, *fields.T)]
    base = np.vstack([shell, frame])
    fields = fields[cKDTree(base).query(fields)[0] > grid * 0.24]
    pts = np.unique(np.round(np.vstack([base, fields]), 3), axis=0)
    print(
        "vertices",
        len(pts),
        "interior",
        len(fields),
        "road",
        len(frame),
        "coast",
        len(shell),
    )
    faces = sh.polygons(pts[Delaunay(pts).simplices])
    inside = faces[sh.covers(polygon, faces)]
    shore = polygon.difference(sh.coverage_union_all(inside))
    trim = sh.get_parts(sh.constrained_delaunay_triangles(shore))
    triangles = np.concatenate([inside, trim])
    assert sh.coverage_is_valid(triangles)
    assert sh.coverage_union_all(triangles).symmetric_difference(polygon).area < 1e-5
    assert sh.area(triangles).min() > 0
    lookup = {tuple(p): i for i, p in enumerate(pts)}
    coords = sh.get_coordinates(
        sh.orient_polygons(triangles, exterior_cw=True)
    ).reshape(-1, 4, 2)
    indices = [lookup[tuple(p)] for p in coords[:, :3].reshape(-1, 2)]
    assert all(tuple(p) in lookup for p in coast)
    assert len(set(indices)) == len(pts)
    assert len(pts) < 22000
    print("faces", len(triangles), "trim", len(trim), "area", polygon.area)
    return dict(points=pts.tolist(), indices=indices)


def write():
    data = json.loads((ROOT / "bayRoad.json").read_text())
    extra = [data["points"][k] for k in ["light", "aquarium", "loversPark"]]
    mesh = closed_cap(data["road"], data["coast"], data["closure"], extra, 40)
    output = json.dumps(mesh, separators=(",", ":")) + "\n"
    target = ROOT / "bayCap.json"
    if not target.exists() or target.read_text() != output:
        target.write_text(output)


def check_other_layouts():
    """Cover a different cove geometry with reversed axis orientation."""
    coast = [[275, 30], [187, 127], [149, 33], [105, 21], [70, 88]]
    closure = [[29, 158], [104, 250], [286, 303]]
    road = [[150, 180], [197, 174], [232, 120]]
    for direction in (1, -1):

        def transformed(line):
            return [[direction * x + 154, direction * z - 399] for x, z in line]

        closed_cap(
            transformed(road),
            transformed(coast),
            transformed(closure),
            transformed([[116, 130]]),
            20,
        )


if __name__ == "__main__":
    check_other_layouts()
    write()

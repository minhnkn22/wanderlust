"""Fit the wheels and housings of an Atum traffic adoption, then make its distance copies.

    python -m tools.vehicles.special_rolling assets/cars/porsche_930 --out /tmp/review/porsche_930

Each opted-in recipe gives a rolling radius measured on the adopted model.
This pass needs only the attributed Atum derivative. It runs after adopt.py.
"""

import argparse
import json
import os
from pathlib import Path
import struct
import shutil
from tempfile import TemporaryDirectory

import numpy as np
from scipy.optimize import minimize_scalar
from scipy.spatial import ConvexHull
from scipy.spatial.transform import Rotation

from . import adopt, common_cars, far, inspection, pack, rolling, special_wells

RECIPES = Path(__file__).resolve().parents[2] / "recipes/cars"


def alignment(vertices):
    """Find the neutral axle by fitting the narrowest parallel sidewalls.

    The four sidewalls need not face the same way in a parked model. A
    rigid rotation carries the whole wheel, its whitewall and its hub.
    """
    x, y, z = vertices.T
    yaw = minimize_scalar(lambda a: np.ptp(x * np.cos(a) + z * np.sin(a)),
                          bounds=(-.5, .5), method="bounded").x
    lateral = x * np.cos(yaw) + z * np.sin(yaw)
    camber = minimize_scalar(lambda a: np.ptp(lateral * np.cos(a) + y * np.sin(a)),
                             bounds=(-.1, .1), method="bounded").x
    if abs(yaw) > .45 or abs(camber) > .08:
        raise ValueError("Check wheel orientation before adopting this model")
    return Rotation.from_euler("yz", [yaw, -camber]).as_matrix()


def centre(vertices):
    """A circle through the outer tread in the wheel plane, between the sidewalls."""
    yz = vertices[:, 1:]
    p = yz[ConvexHull(yz).vertices]
    coefficients = np.linalg.lstsq(np.c_[2*p, np.ones(len(p))], np.sum(p*p, axis=1), rcond=None)[0]
    x = vertices[:, 0]
    return np.r_[(x.min() + x.max()) / 2, coefficients[:2]]


def refine(v, n, f, shade, radius):
    """Split a coarse tyre once. Follow the arc of the tread at the new
    corners. Interpolate the inner edges linearly so they still meet the rim.
    """
    edges = np.stack((f, np.roll(f, -1, axis=1)), axis=-1)
    unique, ids = np.unique(np.sort(edges.reshape(-1, 2), axis=1), axis=0, return_inverse=True)
    mid = v[unique].mean(1)
    r = np.linalg.norm(v[:, 1:], axis=1)[unique]
    tread = r.min(1) > .9 * radius
    arc = mid[tread, 1:]
    length = np.linalg.norm(arc, axis=1)
    normal = n[unique].sum(1)
    magnitude = np.linalg.norm(normal, axis=1, keepdims=True)
    if np.any(length < .5 * radius) or np.any(magnitude < 1e-6):
        raise ValueError("An edge crosses the tyre centre or joins opposite normals")
    mid[tread, 1:] = arc * (r[tread].mean(1) / length)[:, None]
    normal /= magnitude
    i, j, k = f.T
    a, b, c = ids.reshape(-1, 3).T + len(v)
    faces = np.vstack((np.c_[i, a, c], np.c_[a, j, b], np.c_[c, b, k], np.c_[a, b, c]))
    return np.vstack((v, mid)), np.vstack((n, normal)), faces, np.r_[shade, shade[unique].mean(1)]


def aligned(sheet, rows, radius):
    """Move the two wheels to their shared axle station, preserving wheelbase."""
    parts = sheet["parts"]
    by_name = {g: v for g, m, v, *_ in rows if m == "rubber" and g.startswith("wheel-")}
    poses = {}
    for end in "fr":
        names = [f"wheel-{end}{side}" for side in "lr"]
        pivots = np.array([parts[g]["pivot"] for g in names])
        half = np.abs(pivots[:, 0]).mean()
        z = pivots[:, 2].mean()
        for g, pivot, sign in zip(names, pivots, (-1, 1)):
            v = by_name[g] - pivot
            rotation = alignment(v)
            offset = centre(v @ rotation.T)
            dest = np.round([sign * half, radius, z], 4)
            if np.linalg.norm(pivot - dest) > .02 or np.linalg.norm(offset) > .01:
                raise ValueError(f"Check the axle of {g} before alignment")
            for part in (g, g.replace("wheel-", "hub-")):
                if part in parts:
                    poses[part] = (pivot, rotation, offset, dest)
                    parts[part]["pivot"] = dest.tolist()
            parts[g]["radius"] = radius

    result = []
    for g, m, v, n, f, shade in rows:
        if g in poses:
            pivot, rotation, offset, dest = poses[g]
            v = (v - pivot) @ rotation.T - offset
            n = n @ rotation.T
            if m == "rubber" and rolling.failures({g: rolling.envelope(v + dest, dest, radius)}):
                v, n, f, shade = refine(v, n, f, shade, radius)
            v = v + dest
        result.append((g, m, v, n, f, shade))
    return result


def check(sheet, rows, wheelbase, radius):
    report = inspection.axles(sheet, rows)
    if abs(report["wheelbase_m"] - wheelbase) > .0002:
        raise ValueError("Alignment would change the published wheelbase")
    if bad := rolling.failures(rolling.measure(sheet, rows)):
        raise ValueError(f"Unsteady rolling contact on {bad}")
    for g, m, v, _, f, _ in rows:
        if m != "rubber" or not g.startswith("wheel-"):
            continue
        part = sheet["parts"][g]
        if part["radius"] != radius or part["pivot"][1] != radius:
            raise ValueError(f"Unexpected rolling radius on {g}")
        p = v[np.unique(f)] - part["pivot"]
        if np.abs(alignment(p) - np.eye(3)).max() > .002:
            raise ValueError(f"Wheel is steered at rest on {g}")


def seats(sheet, recipe):
    """Apply explicit plate positions to an existing derivative, once.

    adopt.sheet_of reads the same entries for a fresh adoption. Leave
    a generated seat ("at") alone unless the recipe gives a new centre.
    """
    changed = False
    for row in recipe.get("plates", []):
        if "center" not in row:
            continue
        spots = [s for s in sheet["plates"] if s["front"] == row["front"]]
        if len(spots) != 1:
            raise ValueError("Expected one matching plate seat")
        spot = spots[0]
        if any(spot.get(k) != v for k, v in row.items()):
            spot.update(row)
            changed = True
    return changed


def lamp_covers(rows, end, expected):
    """Turn whole inside-out lamp covers, preserving their shape and highlights.

    The glazing shader uses the winding to tell the outer highlight from
    a dimmer reflection inside the cabin. Resolve the nearest face from
    the specified end of the car. A clear majority of one orientation is needed
    for each connected cover, including on already fitted derivatives.
    """
    from scipy.sparse import csr_matrix
    from scipy.sparse.csgraph import connected_components
    from .visibility import depth

    if end not in ("front", "rear"):
        raise ValueError(f"Unknown end for lamp covers: {end!r}")
    sign = -1 if end == "front" else 1
    found = [i for i, r in enumerate(rows) if r[:2] == ("body", "lens")]
    if len(found) != 1 or expected <= 0:
        raise ValueError("Expected one lens group and a positive cover count")
    index = found[0]
    g, m, v, n, f, shade = rows[index]
    # A crease may have several vertices at the same position. Connect
    # them for this test only. Preserve the separate normals in the file.
    points, group = np.unique(v, axis=0, return_inverse=True)
    welded = group.ravel()[f]
    links = welded.ravel(), np.roll(welded, 1, axis=1).ravel()
    edges = csr_matrix((np.ones(f.size), links), shape=(len(points),)*2)
    _, part = connected_components(edges, directed=False)
    pieces = part[welded[:, 0]]
    turn = np.zeros(len(f), dtype=bool)
    count = 0
    for piece in np.unique(pieces):
        use = pieces == piece
        t = f[use]
        p = v[t].astype(float)
        p[:, :, 2] *= sign
        low, high = p.min(axis=(0, 1)), p.max(axis=(0, 1))
        if high[2] <= 0.:
            continue
        if low[2] <= 0.:
            raise ValueError("A lamp cover crosses the centre of the car")
        count += 1
        front = sign * np.cross(p[:, 1]-p[:, 0], p[:, 2]-p[:, 0])[:, 2]
        x, y = [np.arange(a+.001, b, .002) for a, b in zip(low[:2], high[:2])]

        def nearest(mask):
            if not mask.any():
                return np.full((len(y), len(x)), -np.inf)
            return depth(v, t[mask], x, y, axis=2, sign=sign)

        outside, inside = nearest(front > 0.), nearest(front < 0.)
        visible = np.count_nonzero(np.isfinite(outside) | np.isfinite(inside))
        right = np.count_nonzero(outside > inside + .00002)
        wrong = np.count_nonzero(inside > outside + .00002)
        if visible < 100 or max(right, wrong) < .98 * visible:
            raise ValueError(f"Check the orientation of a {end} lamp by hand")
        if wrong > right:
            turn[use] = True
    if count != expected:
        raise ValueError(f"Expected {expected} {end} lamp covers, found {count}")
    if not turn.any():
        return rows
    normals, faces = n.copy(), f.copy()
    normals[np.unique(f[turn])] *= -1
    faces[turn] = f[turn, ::-1]
    out = list(rows)
    out[index] = (g, m, v, normals, faces, shade)
    return out


def carriers(rows, plates):
    """Back a recessed plate with the fitted trim used on generated cars.

    Do not disturb the adopted normals, original faces or their shade.
    Estimate shade on each new support from nearby dark trim.
    """
    meshes = {}
    for g, m, v, n, f, _ in rows:
        if g == "body":
            meshes.setdefault((g, m), []).append((v, n, f))
    key = ("body", "trim")
    count = len(meshes.get(key, ()))
    common_cars.plate_mounts(meshes, plates)
    additions = meshes.get(key, ())[count:]
    if not additions:
        return rows
    if count != 1:
        raise ValueError("Expected one body trim group for the plate support")
    out = list(rows)
    index = next(i for i, row in enumerate(rows) if row[:2] == key)
    data = rows[index][2:]
    v, _, _, shade = data
    for patch in additions:
        distance = np.sum((v - patch[0].mean(axis=0)) ** 2, axis=1)
        nearest = np.argsort(distance)[:32]
        level = float(np.median(shade[nearest]))
        data = special_wells._append(*data, [patch], level)
    out[index] = (*key, *data)
    return out


def _prepare(folder):
    folder = Path(folder)
    sheet = json.loads((folder / "sheet.json").read_text())
    model = sheet["id"]
    if Path(model).name != model or model in (".", ".."):
        raise ValueError("Invalid model name")
    recipe = json.loads((RECIPES / model / "recipe.json").read_text())
    settings = recipe["rolling"]
    source = recipe["source"]
    if recipe["id"] != model or source["licence"] not in adopt.FREE or sheet.get("credit") != adopt.credit(source):
        raise ValueError("Expected an attributed traffic adoption")
    body = folder / "body.glb.bin"
    rows = list(far.rows(body))
    try:
        check(sheet, rows, recipe["wheelbase"], settings["radius"])
    except ValueError:
        move = True
    else:
        move = False

    with TemporaryDirectory(dir=folder) as scratch:
        work = Path(scratch)
        original = body.read_bytes()
        header = json.loads(original[20:20 + struct.unpack_from("<I", original, 12)[0]])
        shaded = {mesh["name"] for mesh in header["meshes"] if "COLOR_0" in mesh["primitives"][0]["attributes"]}

        def write(data):
            pack.glb([(g, m, v, n, f, None, a if g+"_"+m in shaded else None, None)
                      for g, m, v, n, f, a in data], work / body.name)

        # Check that this format round-trips exactly. Otherwise far.rows
        # would silently discard an extra UV, a decal channel or metadata.
        write(rows)
        if (work / body.name).read_bytes() != original:
            raise ValueError("Unsupported attributes on the adopted model")
        candidate = aligned(sheet, rows, settings["radius"]) if move else rows
        wells, windows = settings.get("wells", {}), settings.get("side_windows")
        candidate = special_wells.fit(sheet, candidate, wells, windows)
        covers = settings.get("lamp_covers", {})
        for end, count in covers.items():
            candidate = lamp_covers(candidate, end, count)
        changed = seats(sheet, recipe)
        candidate = carriers(candidate, sheet["plates"])
        packed = rows
        if candidate is not rows:
            write(candidate)
            packed = list(far.rows(work / body.name))
            check(sheet, packed, recipe["wheelbase"], settings["radius"])
            if special_wells.fit(sheet, packed, wells, windows) is not packed:
                raise ValueError("Housing moved again after packing")
            for end, count in covers.items():
                if lamp_covers(packed, end, count) is not packed:
                    raise ValueError("Lamp cover orientation changed after packing")
        peak, gap = common_cars.plate_fit(packed, sheet)
        if not np.isfinite([peak, gap]).all() or peak >= 1.8 or gap >= 8.:
            raise ValueError(f"Check number plates before release ({peak:.2f}, {gap:.2f} mm)")
        travel = settings.get("bump_travel", sheet.get("bump_travel"))
        if move or changed or travel != sheet.get("bump_travel"):
            if travel is not None:
                sheet["bump_travel"] = travel
            (work / "sheet.json").write_text(json.dumps(sheet, indent=1) + "\n")
        else:
            shutil.copyfile(folder / "sheet.json", work / "sheet.json")
        # Alignment certifies the full body only. Derive both traffic
        # meshes again, including when their files already exist.
        options = dict(far_limit=settings.get("far_limit"), far_cell=settings.get("far_cell"), match_contact=True)
        if "rear_frames" in settings:
            from .special_signals import rectangular
            # The wrapping grid can swallow the narrow border or spread it
            # onto its neighbours. Reserve it once, on a closed case. Only
            # the temporary input to the wrap has its old light turned off.
            shell, details = rectangular(packed, **settings["rear_frames"])
            full = work / "full.glb.bin"
            (work / body.name).replace(full)
            write(shell)
            far.main(work, details=details, **options)
            full.replace(work / body.name)
        else:
            far.main(work, **options)
        for name in (body.name, "mid.glb.bin", "far.glb.bin", "sheet.json"):
            os.replace(work / name, folder / name)


def build(source, out):
    """Stage away from the source, including its documentation and attribution."""
    source, out = Path(source), Path(out)
    if out.exists() or out.is_symlink():
        raise FileExistsError(out)
    if out.resolve().is_relative_to(source.resolve()):
        raise ValueError("Use a destination outside the existing asset")
    out.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out.parent) as scratch:
        candidate = Path(scratch) / source.name
        shutil.copytree(source, candidate)
        _prepare(candidate)
        candidate.rename(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--out", required=True, type=Path, help="new asset directory")
    args = parser.parse_args()
    build(args.source, args.out)

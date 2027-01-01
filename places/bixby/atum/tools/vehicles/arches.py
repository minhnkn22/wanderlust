"""Clearance between the packed wheels and the body of a four-wheel vehicle.

    python3 -m tools.vehicles.arches assets/cars/* --report clearance.json
    python3 -m tools.vehicles.arches assets/cars/vinfast_vf7 --lock .62 --dense

Steering, pitch, roll and vertical bounce are sampled. At each pose the
test covers every triangle and a *continuous* full turn of each wheel.
Positive values are lower bounds capped at 25 mm. A negative result calls
for inspection, as the envelope fills tread grooves and rounds the shoulder.
"""
import argparse
import ctypes
import functools
from itertools import product
import json
from pathlib import Path
import subprocess
import tempfile

import numpy as np

from . import far


@functools.lru_cache(maxsize=1)
def _checker():
    with tempfile.TemporaryDirectory() as work:
        source = Path(__file__).with_suffix(".c")
        lib = Path(work) / "arches.so"
        subprocess.run(["cc", "-O3", "-shared", "-fPIC", "-o", lib, source, "-lm"], check=True)
        probe = ctypes.CDLL(str(lib)).probe
    f8 = np.ctypeslib.ndpointer(dtype=np.float64, flags="C_CONTIGUOUS")
    i4 = np.ctypeslib.ndpointer(dtype=np.int32, flags="C_CONTIGUOUS")
    n = ctypes.c_int
    probe.argtypes = [n, f8, *([ctypes.c_double] * 4), n, f8, i4, f8]
    probe.restype = None
    return probe


def profile(triangles):
    """Support planes in (axial position, radius) and a hole for the brakes."""
    tri = np.asarray(triangles, dtype=float)
    if tri.ndim != 3 or tri.shape[1:] != (3, 3) or not len(tri) or not np.isfinite(tri).all():
        raise ValueError("Expected finite tyre faces")
    x, y, z = tri.reshape(-1, 3).T
    radius = np.hypot(y, z)
    angle = np.linspace(0., np.pi, 37)
    a, b = np.cos(angle), np.sin(angle)
    planes = np.c_[a, b, [(u*x + v*radius).max() for u, v in zip(a, b)]]
    # A segment across the rim lies closer to the axis than its ends.
    # Project each face onto its own outward direction. Even the closest
    # interior point cannot go below the smallest corner projection.
    yz = tri[:, :, 1:]
    centre = yz.mean(1)
    centre /= np.maximum(np.linalg.norm(centre, axis=1)[:, None], 1e-12)
    bore = max(0., np.einsum("ijk,ik->ij", yz, centre).min())
    return planes, (x.min(), x.max(), radius.max(), bore)


def separation(planes, limits, points, faces, cap):
    """Return the lower bound, face index and a nearby point on that face."""
    # Keep lengths in range of the C counters. Check indices BEFORE narrowing to int32.
    faces = np.asarray(faces)
    planes = np.require(planes, dtype=np.float64, requirements=["C", "A"])
    points = np.require(points, dtype=np.float64, requirements=["C", "A"])
    limits = np.asarray(limits, float)
    max_count = np.iinfo(np.int32).max
    if any(rows.ndim != 2 or rows.shape[1] != 3 or len(rows) > max_count
           for rows in (planes, points, faces)):
        raise ValueError("Expected a three-column array per buffer")
    if (not len(planes) or limits.shape != (4,) or not np.isfinite(limits).all()
            or not np.isfinite(cap) or not np.isfinite(planes).all() or not np.isfinite(points).all()
            or limits[0] > limits[1] or not 0 <= limits[3] <= limits[2]):
        raise ValueError("Invalid support planes, envelope or vertices")
    if faces.dtype.kind not in "iu" or (len(faces) and (faces.min() < 0 or faces.max() >= len(points))):
        raise ValueError("Invalid body face index")
    faces = np.require(faces, dtype=np.int32, requirements=["C", "A"])
    out = np.array([cap, -1, 0, 0, 0], dtype=float)
    _checker()(len(planes), planes, *limits, len(faces), points, faces, out)
    return out


def motion(pivots, travel, poses):
    """Replicate chassis.gd over recorded or synthetic poses, in metres and radians."""
    if not 0 < travel < np.inf:
        raise ValueError("Invalid bump travel")
    _, pitch, roll, bounce = np.asarray(poses, dtype=float).T
    height = pivots[:, 1].min()
    load = np.abs(pitch)*np.max(np.abs(pivots[:, 2])) + np.abs(roll)*np.max(np.abs(pivots[:, 0]))
    room = travel * .25
    over = np.maximum(load - travel + room, 0.)
    scale = (travel - room + room*over/(room+over)) / (travel - room + over)
    p, r = pitch*scale + bounce*.15, roll*scale
    sp, cp = np.sin(p), np.cos(p)
    sr, cr = np.sin(r), np.cos(r)
    rot = np.array([[cr, -sr, np.zeros_like(cr)], [sr*cp, cr*cp, -sp],
                    [sr*sp, cr*sp, cp]]).transpose(2, 0, 1)
    shift = -rot[:, :, 1] * height
    shift[:, 1] += height + bounce
    return rot, shift


def sweep(lock=.60, dense=False):
    if not 0 <= lock < np.pi/2:
        raise ValueError("Expected steering lock in radians")
    level = [(s, 0., 0., 0.) for s in np.linspace(-lock, lock, 17)]
    pitch = [-.074, -.017, 0., .017, .074] if dense else [-.074, 0., .074]
    roll = [-.095, -.022, 0., .022, .095] if dense else [-.095, 0., .095]
    return level + list(product(np.linspace(-lock, lock, 13 if dense else 9), pitch, roll, [-.0028, .0028]))


def fixed(rows, parts):
    # Body, doors and trim remain sprung. Wheel hubs and arms are planted.
    shell, labels, tags, offset = [], [], [], 0
    for key, finish, v, _, f, _ in rows:
        part = parts.get(key, {})
        if part.get("role") in ("wheel", "hub", "arm", "steering") or part.get("planted"):
            continue
        tri = v[f]
        if not np.isfinite(tri).all():
            raise ValueError(f"Invalid body faces on {key}/{finish}")
        shell.append(tri)
        labels.append(key + "/" + finish)
        offset += len(tri)
        tags.append(offset)
    if not shell:
        raise ValueError("No body panels")
    tri = np.concatenate(shell)
    return tri, tri.min(1), tri.max(1), labels, tags


def check(rows, sheet, poses):
    """Report the least clearance for each wheel over the supplied poses."""
    wheels = {key: np.asarray(part["pivot"], float) for key, part in sheet["parts"].items()
              if part["role"] == "wheel"}
    pivots = np.array(list(wheels.values()))
    poses = np.asarray(poses, float)
    if (pivots.shape != (4, 3) or not np.isfinite(pivots).all() or pivots[:, 1].min() <= 0.
            or np.ptp(pivots[:, 2]) <= 0 or "rider" in sheet):
        raise ValueError("Expected four wheel pivots on two axles")
    if (poses.ndim != 2 or poses.shape[1] != 4 or not len(poses) or not np.isfinite(poses).all()
            or np.any(np.abs(poses[:, 0]) >= np.pi/2)):
        raise ValueError("Expected (steering input, pitch, roll, heave) per pose")
    base = np.ptp(pivots[:, 2])
    rot, shift = motion(pivots, sheet.get("bump_travel", .025), poses)
    tri, lo, hi, labels, tags = fixed(rows, sheet["parts"])
    answer = {}
    for key, pivot in wheels.items():
        rubber = [v[f] for k, finish, v, _, f, _ in rows if k == key and finish == "rubber"]
        if not rubber:
            raise ValueError(f"Missing rubber on {key}")
        tyre = np.concatenate(rubber) - pivot
        planes, limits = profile(tyre)
        here = np.einsum("ij,ijk->ik", pivot-shift, rot)
        # Reject boxes outside the swept bounding sphere at every pose.
        cap = .025
        radius = np.linalg.norm(tyre, axis=-1).max() + cap
        nearby = np.flatnonzero(np.all((lo < here.max(0)+radius) & (hi > here.min(0)-radius), axis=1))
        result = {"gap_mm": 1000*cap}
        answer[key] = result
        if not len(nearby):
            continue
        points, indices = np.unique(tri[nearby].reshape(-1, 3), axis=0, return_inverse=True)
        points = points.astype(float)
        faces = np.ascontiguousarray(indices.reshape(-1, 3), dtype=np.int32)
        for i, (steer, pitch, roll, heave) in enumerate(poses):
            t = np.tan(steer)
            yaw = np.arctan2(t, 1 + pivot[0]*t/base) if pivot[2] < 0. else 0.
            c, s = np.cos(yaw), np.sin(yaw)
            turn = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
            frame = rot[i].T @ turn
            local = np.einsum("ij,jk->ik", points, frame) - here[i] @ frame
            hit = separation(planes, limits, local, faces, cap)
            if hit[0] < cap:
                cap = hit[0]
                patch = np.searchsorted(tags, nearby[int(hit[1])], side="right")
                result.update(gap_mm=float(cap*1000), pose=i, panel=labels[patch],
                              at=np.round(here[i] + hit[2:] @ frame.T, 5).tolist())
    return answer


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", nargs="+", type=Path)
    parser.add_argument("--lock", type=float, default=.60)
    parser.add_argument("--dense", action="store_true")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    poses = sweep(args.lock, args.dense)
    report = {}
    failed = False
    for folder in args.folders:
        rows, sheet, _ = far.folder(folder)
        results = check(rows, sheet, poses)
        report[folder.name] = results
        key = min(results, key=lambda k: results[k]["gap_mm"])
        closest = results[key]
        print(folder.name, key, f"{closest['gap_mm']:.3f} mm", closest.get("panel", ""), flush=True)
        failed |= closest["gap_mm"] < 0.
    if args.report:
        args.report.write_text(json.dumps(dict(poses=poses, cars=report), indent=1) + "\n")
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())

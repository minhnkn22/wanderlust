"""Tyre clearance on a sprung scooter, including the raked steering axis.

The chassis leans as a unit. Pitch and heave move the body relative to
the wheels. The front mudguard is planted on the fork, the rear one
usually hangs from the sprung shell. See car.gd and chassis.gd.
"""
from itertools import product

import numpy as np
from scipy.spatial.transform import Rotation

from . import arches


def _about(part, angles):
    axis = np.asarray(part["axis"], float)
    if np.linalg.norm(axis) < 1e-6:
        raise ValueError("Missing pivot axis")
    p = np.asarray(part["pivot"], float)
    r = Rotation.from_rotvec(angles[:, None] * axis / np.linalg.norm(axis)).as_matrix()
    return r, p - r @ p


def _frames(sheet, group, wheel, dense=False):
    """Sample poses and take each part into the frame of the unspun tyre."""
    parts = sheet["parts"]
    fork = next(v for v in parts.values() if v["role"] == "fork")
    front = "on" in parts[wheel]
    axle = np.asarray(parts[wheel]["pivot"])
    part = parts.get(group, {})
    role = part.get("role")
    planted = part.get("planted", False) or role in ("arm", "hub")
    turns = role == "fork" or "on" in part
    lock = fork.get("lock", .70)
    # The front mudguard and wheel turn and rise together. Only parts
    # moving relative to one another need more than the rest pose.
    steer = np.linspace(-lock, lock, 25 if dense else 13) if turns != front or (front and not planted) else [0.]
    load = [(0., 0.)]
    if not planted:
        pitch = [-.074, -.017, 0., .017, .074] if dense else [-.074, 0., .074]
        bounce = [-.0028, 0., .0028] if dense else [-.0028, .0028]
        load += [pair for pair in product(pitch, bounce) if pair != (0., 0.)]
    stand = np.linspace(0., 1., 5 if dense else 3) if role == "stand" else [0.]
    poses = np.array([(s, p, h, a) for s, (p, h), a in product(steer, load, stand)])
    angle, pitch, heave, fraction = poses.T
    steering, offset = _about(fork, angle)
    hub = steering @ axle + offset if front else axle
    if turns:
        r, t = steering, offset
    elif role == "stand":
        r, t = _about(part, fraction * part["angle"])
    else:
        r = np.broadcast_to(np.eye(3), steering.shape)
        t = np.zeros_like(offset)
    if not planted:
        pivots = np.array([p["pivot"] for p in parts.values() if p["role"] == "wheel"], float)
        pivots[:, 1] = 0.  # Single-track vehicles retain the road-level pivot.
        drive = np.c_[angle, pitch, np.zeros(len(poses)), heave]
        springs, rise = arches.motion(pivots, sheet["bump_travel"], drive)
        t = np.einsum("ijk,ik->ij", springs, t) + rise
        r = springs @ r
    centre = np.einsum("ij,ijk->ik", hub - t, r)
    frame = r.transpose(0, 2, 1)
    return poses, centre, frame @ steering if front else frame


def clearance(rows, sheet, *, dense=False):
    """Nearest panel to each rolling tyre, in mm. See arches.separation.

    Wheel spin is continuous. Steering, pitch, heave and stand movement
    are sampled. Dense adds half-steps in steering and stand deployment
    plus intermediate spring poses. A result at 25 mm means at least that
    much separation at the sampled poses.
    """
    wheels = {k: v for k, v in sheet["parts"].items() if v["role"] == "wheel"}
    if len(wheels) != 2 or sum("on" in v for v in wheels.values()) != 1:
        raise ValueError("Expected a scooter with one steered front wheel")
    panels = {}
    for group, material, v, _, f, _ in rows:
        if group not in wheels:
            panels.setdefault(group, []).append((material, v[f]))
    if not panels:
        raise ValueError("Missing the scooter body")

    answer = {}
    for wheel, data in wheels.items():
        rubber = [v[f] for g, m, v, _, f, _ in rows if g == wheel and m == "rubber"]
        if not rubber:
            raise ValueError(f"Missing rubber on {wheel}")
        tyre = np.concatenate(rubber) - data["pivot"]
        planes, bounds = arches.profile(tyre)
        cap = .025
        radius = np.linalg.norm(tyre, axis=-1).max() + cap
        result = {"gap_mm": 1000*cap}
        answer[wheel] = result
        for group, meshes in panels.items():
            poses, centres, frames = _frames(sheet, group, wheel, dense)
            low, high = centres.min(0) - radius, centres.max(0) + radius
            tri = np.concatenate([q for _, q in meshes])
            if not np.isfinite(tri).all():
                raise ValueError(f"Invalid faces on {group}")
            near = np.flatnonzero(((tri.min(1) < high) & (tri.max(1) > low)).all(1))
            if not len(near):
                continue
            tags = np.cumsum([len(q) for _, q in meshes])
            points, ids = np.unique(tri[near].reshape(-1, 3), axis=0, return_inverse=True)
            faces = np.ascontiguousarray(ids.reshape(-1, 3), dtype=np.int32)
            for pose, p, frame in zip(poses, centres, frames):
                local = np.ascontiguousarray((points-p) @ frame, dtype=float)
                hit = arches.separation(planes, bounds, local, faces, cap)
                if hit[0] < cap:
                    cap = hit[0]
                    index = np.searchsorted(tags, near[int(hit[1])], side="right")
                    result.update(gap_mm=float(1000*cap), panel=group + "/" + meshes[index][0],
                                  pose=pose.tolist(), at=np.round(p + hit[2:] @ frame.T, 5).tolist())
    return answer

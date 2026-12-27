"""A two-axle proportion study from surveyed sections. X right, Y up, -Z forward."""
import json
from pathlib import Path
import time

import numpy as np
from scipy.interpolate import PchipInterpolator

from . import pack, shapes, wheels
from .datum import RunningGear
from .stages import write_json


def shell(spec, profile, gear):
    """Sections = Z station, roof or bonnet height, half-width at the top corner."""
    length, width, height = spec["size"]
    stations = np.asarray(profile["sections"], float)
    sill, belt, front = profile["sill"], profile["belt"], profile["front_overhang"]
    if (stations.ndim != 2 or stations.shape[1] != 3 or len(stations) < 3 or
            not np.isfinite(stations).all() or not np.isfinite([length, width, height, front]).all()):
        raise ValueError("Give three or more finite (z, height, half-width) sections")
    z, y, half = stations.T
    nose = -gear.wheelbase / 2 - front
    if (np.any(np.diff(z) <= 0) or abs(z[0] - nose) > .001 or
            abs(z[-1] - nose - length) > .001 or min(front, z[-1] - gear.wheelbase / 2) <= gear.arch_radius):
        raise ValueError("Check station order, length and overhangs")
    if not (0 < sill < belt <= height and y.min() > sill and y.max() <= height and
            half.min() > 0 and half.max() <= width / 2):
        raise ValueError("Sections outside the vehicle envelope")

    # Resolve the arc at the lip even on a sparse drawing. Mirror the complete
    # row before computing normals to keep the centreline continuous.
    arc = gear.arch_radius * np.sin(np.linspace(-np.pi / 2, np.pi / 2, 57))
    along = np.unique(np.round(np.r_[np.linspace(z[0], z[-1], 140), z,
                                    arc + gear.stations["f"], arc + gear.stations["r"]], 7))
    top, corner = PchipInterpolator(z, stations[:, 1:])(along).T
    distance = abs(abs(along) - gear.wheelbase / 2)
    lip = gear.axle_height + np.sqrt(np.maximum(0, gear.arch_radius**2 - distance**2))
    floor = np.where(distance <= gear.arch_radius, np.maximum(lip, sill), sill)
    if np.any(top < floor + .025):
        raise ValueError("Wheel arch breaks through the skin")
    waist = np.maximum(floor + .01, np.minimum(belt, top - .018))
    # A small return under the arches makes the opening legible from above.
    w = width / 2
    row = lambda x, h: np.column_stack([np.broadcast_to(x, top.shape), h, along])
    side = np.stack([row(w - .06, floor), row(w, floor), row(w, waist),
                     row(corner, top - .012), row(.66 * corner, top - .004), row(0, top)], axis=1)
    surface = np.concatenate((side[:, :-1], side[:, ::-1] * [-1, 1, 1]), axis=1)

    def cap(index, direction):
        # Keep normals perpendicular to the nose and tail. The first and
        # last points of the section are the inward returns at the sill.
        loop = surface[index, 1:-1]
        center = [0., waist[index], along[index]]
        vertices = np.vstack((center, loop))
        normals = np.tile([0., 0., direction], (len(vertices), 1))
        edges = np.arange(1, len(vertices))
        faces = np.column_stack((np.zeros_like(edges), edges, np.roll(edges, -1)))
        return vertices, normals, faces[:, ::-1] if direction < 0 else faces

    return shapes.join(shapes.grid(surface, flip=True), cap(0, -1), cap(-1, 1))


def blockout(spec, profile, folder):
    """A proportion study with wheel pivots in the metadata. The underside is open."""
    start = time.perf_counter()
    if not profile.get("evidence"):
        raise ValueError("Record the origin of dimensions and estimates")
    g = RunningGear(wheelbase=spec["wheelbase"], body_width=spec["size"][1], **profile["gear"])
    envelope = g.inner_wall(profile["steer"], .015)
    if envelope <= 0:
        raise ValueError("No steering clearance")
    rows = [("body", "paint", *shell(spec, profile, g), None, None, None)]
    pivots = {}
    # A section ring with a separate rim face. The ground plane clips the
    # bottom of the unloaded tyre at the published or estimated hub height.
    a, r, q = g.section / 2, g.radius, g.rim_radius
    tyre = wheels.lathe([(q, -a), (r - .022, -a), (r, -.78*a), (r, .78*a), (r - .022, a), (q, a)], 64)
    rim = wheels.lathe([(q, -g.rim_width/2), (q, g.rim_width/2), (.001, g.rim_width/2)], 64)
    for end in "fr":
        for side in "lr":
            part = "wheel-" + end + side
            pivots[part] = g.pivot(end, side)
            for material, mesh in (("rubber", tyre), ("rim", rim)):
                v, n, f = shapes.mirror(mesh) if side == "l" else mesh
                p = v + pivots[part]
                p[:, 1] = np.maximum(p[:, 1], 0)
                rows.append((part, material, p, n, f, None, None, None))
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    metrics = dict(id=spec["id"], pivots=pivots, inner_wall_m=envelope, units="metres",
                   evidence=profile["evidence"], purpose="Proportions only")
    counts = {}
    pack.glb(rows, str(folder / "layout.glb"), extras=metrics, counts=counts)
    metrics.update(triangles=sum(counts.values()), seconds=round(time.perf_counter() - start, 3))
    write_json(folder / "metrics.json", metrics)
    # Share just enough data for another proportion study. Avoid transferring
    # credits, finishes and other claims about the original to a new vehicle.
    study = {k: spec[k] for k in ("id", "wheelbase", "size")}
    study["name"] = spec.get("name", spec["id"])
    bundle = dict(recipe=study, layout=profile)
    write_json(folder / "profile.json", bundle)
    template = Path(__file__).with_name("layout.html").read_text()
    payload = json.dumps(bundle, allow_nan=False).replace("<", r"\u003c")
    (folder / "index.html").write_text(template.replace("__PROFILE__", payload))
    print(f"Layout {folder} in {metrics['seconds']} s")
    return metrics

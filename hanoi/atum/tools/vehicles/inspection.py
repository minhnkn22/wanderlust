"""Signed distance from the visible contour to surveyed tangent planes, in mm."""

import numpy as np

from . import skim


def contour(points, planes, width=.030):
    """Support in a strip centred on each sight line. Reject every empty strip."""
    p = np.asarray(points, dtype=float)
    if p.ndim != 2 or p.shape[1] != 3 or not len(p) or not np.isfinite(p).all():
        raise ValueError("Missing or invalid contour geometry")
    w = p - planes["at"]
    # Bound peak memory even for the unthinned shell.
    support, positions = [], []
    for start in range(0, len(planes["off"]), 8):
        s = slice(start, start + 8)
        offset = planes["off"][s] @ w.T
        offset[planes["ray"][s] @ w.T <= 0] = -np.inf
        offset[np.abs(planes["along"][s] @ w.T) > width] = -np.inf
        row = np.arange(len(offset))
        index = offset.argmax(1)
        support.extend(offset[row, index])
        positions.extend(p[index])
    if not support or not np.isfinite(support).all():
        raise ValueError("Missing surface along the measured contour")
    return np.array(support) * 1000, np.array(positions)


def inspect(points, cameras, outlines, plan):
    """Measure all declared views. Record exclusions and limit failures explicitly."""
    rows = {}
    n = plan["samples_per_trace"]
    if not isinstance(n, int) or n < 3:
        raise ValueError("Need at least three samples per trace")
    for view, cfg in plan["views"].items():
        for name in cfg["traces"]:
            key = f"{view}/{name}"
            if key in rows:
                raise ValueError(f"Repeated trace {key}")
            trace = outlines[name]["tr"][view]
            q = skim.planes(cameras[view], trace, cfg["inside"], n=n)
            # A tangent through the interior pixel has no defined outward
            # side. In particular, sign(0) in the plane fit can return a
            # zero vector and a perfect score on arbitrary geometry.
            sight = cameras[view].sight([cfg["inside"]])[0]
            if (not np.all(q["off"] @ sight < -1.e-9) or
                    any(not np.allclose(np.linalg.norm(q[k], axis=1), 1)
                        for k in ("ray", "off", "along"))):
                raise ValueError(f"Invalid tangent or interior pixel for {key}")
            mm, xyz = contour(points, q)
            peak = int(np.argmax(np.abs(mm)))
            row = dict(mm=mm.tolist(), peak=peak, point_m=xyz[peak].tolist())
            if key in plan.get("excluded", {}):
                row["excluded"] = plan["excluded"][key]
            rows[key] = row
    return score(rows, plan)


def score(rows, plan):
    """Recompute from the declared traces, even when checking another script's output."""
    expected = [f"{v}/{name}" for v, cfg in plan["views"].items() for name in cfg["traces"]]
    excluded = plan.get("excluded", {})
    n = plan["samples_per_trace"]
    if (not isinstance(n, int) or n < 3 or set(rows) != set(expected) or
            len(rows) != len(expected) or set(excluded).difference(rows)):
        raise ValueError("Missing, repeated or undeclared traces")
    scored = []
    for key in expected:
        row = rows[key]
        # Validate JSON types before NumPy can coerce booleans to 0 or 1.
        for field in ("mm", "point_m"):
            values = row.get(field)
            if not isinstance(values, list) or any(type(x) not in (int, float) for x in values):
                raise ValueError(f"Expected numeric {field} on {key}")
        mm, p = np.asarray(row["mm"]), np.asarray(row["point_m"])
        if (mm.shape != (n,) or p.shape != (3,) or
                any(a.dtype.kind not in "fiu" or not np.isfinite(a).all() for a in (mm, p)) or
                type(row.get("peak")) is not int or row["peak"] != np.argmax(np.abs(mm))):
            raise ValueError(f"Invalid samples or peak on {key}")
        if key in excluded:
            reason = excluded[key]
            if not isinstance(reason, str) or not reason.strip() or reason != row.get("excluded"):
                raise ValueError(f"Invalid exclusion for {key}")
        elif "excluded" in row:
            raise ValueError(f"Undeclared exclusion for {key}")
        else:
            scored.extend(abs(mm))
    if not scored:
        raise ValueError("No scored samples")
    stats = dict(median_mm=float(np.median(scored)), p90_mm=float(np.percentile(scored, 90)))
    failures = []
    for metric in stats:
        if not stats[metric] <= plan[metric] < np.inf:
            failures.append(metric)
    for key, limit in plan["max_mm"].items():
        if key not in rows or not max(map(abs, rows[key]["mm"])) <= limit < np.inf:
            failures.append(key)
    return dict(**stats, samples=len(scored), traces=rows, failed=failures)


def axles(sheet, rows, spec=None, layout=None):
    """Check the exported wheel envelopes and report each axle separately.

    Four named wheels in vehicle space, rubber finish. Allow for the flat
    contact patch of a loaded tyre and asymmetry of its outer sidewall.
    A profile, when supplied, specifies identical gear at both ends.
    """
    from .datum import RunningGear

    gear = None
    if spec is not None:
        if spec["id"] != sheet["id"] or not np.allclose(spec["size"], sheet["size"], atol=.001, rtol=0):
            raise ValueError("Profile does not match the vehicle or its nominal size")
        gear = RunningGear(wheelbase=spec["wheelbase"], body_width=spec["size"][1], **layout["gear"])
    parts = {k: v for k, v in sheet["parts"].items() if v["role"] == "wheel"}
    if set(parts) != {f"wheel-{end}{side}" for end in "fr" for side in "lr"}:
        raise ValueError("Expected two pairs of named wheels")
    rubber = {key: [] for key in parts}
    for part, material, v, _, f, _ in rows:
        if part in parts and material == "rubber":
            rubber[part].append(v[np.unique(f)])
    report = {}
    for end, label in (("f", "front"), ("r", "rear")):
        pair = []
        for side, sign in (("l", -1), ("r", 1)):
            key = f"wheel-{end}{side}"
            w = parts[key]
            x, y, z = pivot = np.array(w["pivot"], float)
            radius = w["radius"]
            if not (sign*x > 0 and 0 < y <= radius + .001 and rubber[key]):
                raise ValueError(f"Missing rubber or implausible pivot on {key}")
            points = np.vstack(rubber[key]) - pivot
            # Check both ends of the diameter. A maximum radius alone
            # cannot detect a missing contact patch or half a wheel.
            radial = np.linalg.norm(points[:, 1:], axis=1).max()
            lo, hi = points.min(axis=0), points.max(axis=0)
            lateral = (lo[0] + hi[0]) / 2
            if abs(lateral) > .006:
                raise ValueError(f"Tyre displaced along axle on {key}")
            if not (np.allclose([radial, hi[1], hi[2], -lo[2]], radius, atol=.002, rtol=0)
                    and -radius - .002 <= lo[1] <= -y + .002 and lo[0] < 0 < hi[0]):
                raise ValueError(f"Tyre misses its pivot, radius or ground on {key}")
            if gear and not (np.allclose(pivot, gear.pivot(end, side), atol=.001, rtol=0)
                             and abs(radius - gear.radius) <= .001
                             and abs((hi[0] - lo[0]) - gear.section) <= .005):
                raise ValueError(f"Wheel differs from profile on {key}")
            pair.append([x*sign, y, z, radius, hi[0]-lo[0], sign*lateral])
        if not np.allclose(*pair, atol=.001, rtol=0):
            raise ValueError(f"Mismatched wheels on {label} axle")
        half, height, station, r, width, offset = np.mean(pair, axis=0)
        report[label] = dict(track_m=2*half, axle_height_m=height, station_m=station,
                             radius_m=r, rubber_width_m=width, sidewall_offset_m=offset)
    report["wheelbase_m"] = report["rear"]["station_m"] - report["front"]["station_m"]
    if not report["wheelbase_m"] > report["front"]["radius_m"] + report["rear"]["radius_m"]:
        raise ValueError("Overlapping or reversed axles")
    return report


if __name__ == "__main__":
    import argparse
    import json
    from pathlib import Path
    from . import far

    cli = argparse.ArgumentParser(description="Check wheel geometry against the sheet and an optional layout profile.")
    cli.add_argument("asset", type=Path)
    cli.add_argument("--profile", type=Path)
    args = cli.parse_args()
    bundle = json.loads(args.profile.read_text()) if args.profile else {}
    sheet = json.loads((args.asset / "sheet.json").read_text())
    rows = far.rows(args.asset / "body.glb.bin")
    spec, layout = (bundle["recipe"], bundle["layout"]) if args.profile else (None, None)
    print(json.dumps(axles(sheet, rows, spec, layout), indent=2, allow_nan=False))

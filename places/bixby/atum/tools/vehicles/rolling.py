"""Check the full turn of every packed tyre. See PIPELINE.md, "Check the wheels first"."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull, QhullError

from . import far


def envelope(points, pivot, radius):
    """Exact support limits in the wheel's YZ plane about the axis used by Car._place."""
    v = np.asarray(points, dtype=float)
    c = np.asarray(pivot, dtype=float)
    if (v.ndim != 2 or v.shape[1] != 3 or len(v) < 3 or c.shape != (3,)
            or not np.isfinite(v).all() or not np.isfinite(c).all() or c[1] <= 0
            or type(radius) not in (float, int) or not 0 < radius < np.inf):
        raise ValueError("Invalid rolling geometry")
    yz = v[:, 1:] - c[1:]
    try:
        hull = ConvexHull(yz)
    except QhullError as exc:
        raise ValueError("Degenerate tread") from exc
    # Over a turn the road tries every supporting line. The nearest touches
    # a hull edge, the furthest a corner. No chosen frame rate can miss a flat.
    shortest = float(-hull.equations[:, -1].max())
    if shortest <= 0:
        raise ValueError("Tread does not surround its axle")
    longest = float(np.linalg.norm(yz[hull.vertices], axis=1).max())
    return dict(swing_mm=(longest - shortest) * 1000,
                radius_error_mm=max(abs(longest - radius), abs(shortest - radius)) * 1000,
                low_mm=float(c[1] - longest) * 1000, high_mm=float(c[1] - shortest) * 1000,
                preload_mm=float(radius - c[1]) * 1000)


def measure(sheet, rows):
    """Take the rubber of the assembled model, including inherited and replaced parts."""
    wheels = {k: v for k, v in sheet["parts"].items() if v["role"] == "wheel"}
    if not wheels:
        raise ValueError("No driven or free wheels")
    rubber = {k: [] for k in wheels}
    for key, finish, v, _, f, _ in rows:
        if key in rubber and finish == "rubber":
            rubber[key].append(v[np.unique(f)])
    out = {}
    for key, w in wheels.items():
        if not rubber[key]:
            raise ValueError(f"Missing tread on {key}")
        try:
            out[key] = envelope(np.vstack(rubber[key]), w["pivot"], w["radius"])
        except ValueError as exc:
            raise ValueError(f"{key}: {exc}") from exc
    return out


def failures(report, limit_mm=1.5):
    """Mesh budget. A tyre's nominal radius may exceed its loaded axle height."""
    return [key for key, row in report.items()
            if max(row["swing_mm"], row["radius_error_mm"], row["high_mm"]) > limit_mm]


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("assets", nargs="+", type=Path, help="Vehicle folders with a sheet.json")
    args = cli.parse_args()
    results = {}
    for path in args.assets:
        body, sheet, _ = far.folder(path)
        wheels = measure(sheet, body)
        results[str(path)] = dict(wheels=wheels, failed=failures(wheels))
    print(json.dumps(results, indent=2, allow_nan=False))
    return int(any(r["failed"] for r in results.values()))


if __name__ == "__main__":
    raise SystemExit(main())

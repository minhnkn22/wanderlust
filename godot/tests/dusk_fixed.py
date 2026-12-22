"""Measure one fixed house through dusk. This cannot approve motion."""
import json
import sys
from pathlib import Path

from PIL import ImageChops
from dusk_pair import POSES, read_frame, validate

KEYS = ["house-14", "sweep-07", "sweep-08", "sweep-09", "sweep-10", "sweep-11", "house-21"]


def measure(root):
    manifest = json.loads(POSES.read_text())
    poses = {p["id"]: p for p in manifest}
    folders = [root / name for name in ("baseline", "trial")]
    reports = []
    for folder in folders:
        log = folder.with_suffix(".log").read_text().lower()
        if "error:" in log or "timeout waiting for fence" in log:
            raise ValueError("Renderer error in " + folder.name)
        if json.loads((folder / "poses.json").read_text()) != manifest:
            raise ValueError("Unexpected poses")
        reports.append(json.loads((folder / "report.json").read_text()))
    validate([poses[k] for k in KEYS], reports)
    rows = []
    for key in KEYS:
        row = reports[0][key]
        if any(row[field] != reports[0]["house-14"][field] for field in ("eye", "forward", "fov")):
            raise ValueError("Camera moved at " + key)
        (a, old), (b, new) = [read_frame(d / (key + ".png")) for d in folders]
        if key.startswith("house-") and ImageChops.difference(a, b).getbbox():
            raise ValueError("Changed control " + key)
        rows.append((key, row["hour"], old, new))
    print("Fixed house only, display luma 0–255")
    print("view hour original trial")
    for key, hour, old, new in rows:
        print(key, hour, round(old, 4), round(new, 4))
    for col in (2, 3):
        falls = [a[col] - b[col] for a, b in zip(rows[1:5], rows[2:6])]
        print(("original", "trial")[col - 2], "six-minute falls", [round(f, 4) for f in falls])


if __name__ == "__main__":
    measure(Path(sys.argv[1]))

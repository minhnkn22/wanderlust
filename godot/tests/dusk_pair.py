"""Check the two architecture_views captures. Run with the parent output directory."""
import json
import math
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

POSES = Path(__file__).resolve().parents[2] / "records/runs/engines/window-light/poses.json"
MOVING = ("walk-dusk", "drive-dusk")


def samples(poses):
    for pose in poses:
        key = pose["id"]
        count = 181 if key in MOVING else pose.get("frames", 1)
        for i in range(count):
            hour = 18.2 + i / 1800 if key in MOVING else pose["hour"]
            yield key, key if count == 1 else f"{key}-{i:02}", hour


def validate(poses, reports):
    for key, name, hour in samples(poses):
        if any(name not in report for report in reports):
            raise ValueError(f"{name}: missing sample")
        a, b = (r[name] for r in reports)
        for row in (a, b):
            if not math.isclose(row["hour"], hour, abs_tol=1e-7):
                raise ValueError(f"{name}: expected hour {hour}, got {row['hour']}")
        for field in ("eye", "forward", "fov", "native"):
            if field not in a or field not in b or a[field] != b[field]:
                raise ValueError(f"{name}: unmatched {field}")
        if key in MOVING and name.endswith("-00"):
            if math.dist(a["eye"], reports[0][key + "-180"]["eye"]) < 1:
                raise ValueError(f"{key}: stationary camera")
    if [r.get("twilight_profile") for r in reports] != [1, 2]:
        raise ValueError("Expected original and experimental lighting in that order")


def read_frame(path):
    with Image.open(path) as source:
        frame = source.convert("RGB")
    gray = frame.convert("L")
    low, high = gray.getextrema()
    if frame.size != (1280, 720) or high - low < 8 or gray.histogram()[0] >= 0.99 * 1280 * 720:
        raise ValueError(f"{path}: unexpected resolution or blank frame")
    return frame, ImageStat.Stat(gray).mean[0]


def compare(root):
    poses = json.loads(POSES.read_text())
    folders = [root / name for name in ("baseline", "trial")]
    reports = []
    for folder in folders:
        log = folder.with_suffix(".log").read_text().lower()
        if "error:" in log or "timeout waiting for fence" in log:
            raise ValueError(f"{folder}: renderer error")
        if json.loads((folder / "poses.json").read_text()) != poses:
            raise ValueError(f"{folder}: unexpected camera manifest")
        reports.append(json.loads((folder / "report.json").read_text()))
    validate(poses, reports)
    levels = {}
    for key, name, hour in samples(poses):
        (a, y), (b, z) = [read_frame(d / (name + ".png")) for d in folders]
        if hour in (14, 21) and ImageChops.difference(a, b).getbbox():
            raise ValueError(f"{name}: day or night pixels changed")
        levels[name] = (y, z)
    for key in MOVING:
        for mode, column in enumerate(zip(*(levels[f"{key}-{i:02}"] for i in range(181)))):
            jump, index = max((abs(column[i] - column[i-1]), i) for i in range(1, 181))
            print(f"{key} {folders[mode].name}: peak luma change {jump:.3f} at frame {index}")
    drops = [a - b for a, b in zip(levels["sweep-08"], levels["sweep-09"])]
    print("18:12 to 18:18 luma fall, baseline and trial", *drops)
    if not 0 < drops[1] < drops[0]:
        raise ValueError("Twilight fall did not shrink while staying positive")


if __name__ == "__main__":
    compare(Path(sys.argv[1]))

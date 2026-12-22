"""Compare the same signed app with and without the beach pass."""
import json
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageStat

# The dry-sand regions from shore.gd, in its 800x450 frame. The pier
# sample ends above the flat band and excludes the moving wash.
SAND = {"pier": (42, 153, 216, 345), "carbon": (570, 200, 780, 420)}


def check(enabled, control):
    reports = [json.loads((path / "metrics.json").read_text())
               for path in (enabled, control)]
    failures = []
    for name, region in SAND.items():
        a, b = (report[name] for report in reports)
        counts = a.get("shore", {})
        if not counts.get("baked") or "shore" in b:
            raise ValueError(f"{name} missing sand bake or invalid control")
        for field in ("tread_relief_m", "ripple_relief_m", "deposit_layers",
                      "deposit_slots", "deposit_plates"):
            if not counts.get(field, 0) > 0:
                raise ValueError(f"{name} missing {field}")
        for key in ("hour", "rain"):
            if a[key] != b[key]:
                raise ValueError(f"{name} unmatched {key}")
        for key in ("eye_m", "forward", "up", "fov_degrees", "pixels"):
            if a["lab"][key] != b["lab"][key]:
                raise ValueError(f"{name} unmatched {key}")
        patches = []
        for path in (enabled, control):
            with Image.open(path / (name + ".png")) as image:
                if image.size != (1280, 720):
                    raise ValueError(f"{name} expected 1280x720")
                patches.append(image.convert("RGB").resize(
                    (800, 450), Image.Resampling.LANCZOS).crop(region))
        delta = ImageChops.difference(*patches)
        mean = sum(ImageStat.Stat(delta).mean) / 3
        changed = sum(delta.convert("L").histogram()[3:]) / (delta.width * delta.height)
        print(f"{name} sand: mean RGB change {mean:.3f}, pixels changing by >=3 codes {changed:.1%}")
        # Reject a no-op or a few flickering pixels. Neither metric judges
        # realism. Raw captures must also pass verify_views.py separately.
        if mean < 0.5 or changed < 0.02:
            failures.append(name)
    if failures:
        raise ValueError("No clear sand response in " + ", ".join(failures))


if __name__ == "__main__":
    try:
        check(*map(Path, sys.argv[1:]))
    except (ValueError, KeyError, OSError) as error:
        sys.exit(str(error))

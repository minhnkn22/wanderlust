"""Reject incomplete, flat or black standard Metal captures, even with a clean exit."""
import json
import sys
from pathlib import Path

from PIL import Image

manifest, folder = map(Path, sys.argv[1:])
expected = [v["id"] for v in json.loads(manifest.read_text())]
report = json.loads((folder / "metrics.json").read_text())
if not expected or len(set(expected)) != len(expected) or set(expected) != set(report):
    sys.exit("Capture IDs differ from the view manifest")
failed = []
for name in expected:
    lab = report[name]["lab"]
    stats = lab["display"]
    with Image.open(folder / (name + ".png")) as image:
        if list(image.size) != lab["pixels"]:
            sys.exit(f"{name} unexpected size")
        pixels = image.convert("L")
        black = pixels.histogram()[0] / (image.width * image.height)
        low, high = pixels.getextrema()
    if (black >= .99 or low == high or not stats["samples"]
            or not 0 <= stats["black_fraction"] < .99
            or not 0 < stats["mean_y"] < 255
            or not 0 <= stats["p5_y"] < stats["p95_y"] <= 255):
        failed.append(name)
        print(f"{name} black fraction {black:.5f}, mean {stats['mean_y']:.3f}")
if failed:
    sys.exit("Invalid views: " + ", ".join(failed))
print(f"{len(expected)} nonblank views, coast mean {report['coast']['lab']['display']['mean_y']:.3f}")

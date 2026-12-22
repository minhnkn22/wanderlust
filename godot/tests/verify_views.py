"""Check pixels and Atum World records for standard or fixed-tick captures."""
import argparse
import json
import math
from pathlib import Path

from PIL import Image, ImageChops


def sample_luma(image):
    # Match Frame.measure's origin, stride, RGB coefficients and rounding.
    pixels = image.load()
    total = count = 0
    for y in range(0, image.height, 4):
        for x in range(0, image.width, 4):
            r, g, b = pixels[x, y]
            total += int(0.2126*r + 0.7152*g + 0.0722*b + 0.5)
            count += 1
    return count, total / count


def verify_view(image, lab, name):
    stats = lab["display"]
    if list(image.size) != lab["pixels"]:
        raise ValueError(f"{name} unexpected size")
    pixels = image.convert("L")
    black = pixels.histogram()[0] / (image.width * image.height)
    low, high = pixels.getextrema()
    if (black >= .99 or low == high
            or not 0 <= stats["black_fraction"] < .99
            or not 0 < stats["mean_y"] < 255
            or not 0 <= stats["p5_y"] < stats["p95_y"] <= 255):
        raise ValueError(f"{name} blank or flat frame")
    count, mean = sample_luma(image)
    # Allow CPU float rounding at half-code boundaries.
    if count != stats["samples"] or not math.isclose(mean, stats["mean_y"], abs_tol=.01):
        raise ValueError(f"{name} image does not match recorded luma")


def verify(manifest, folder, tier=None, require_landscape=False, require_flora=False):
    views = json.loads(manifest.read_text())
    report = json.loads((folder / "metrics.json").read_text())
    suffixes = ("-000", "-060", "-150") if tier else ("",)
    expected = [v["id"] + suffix for v in views for suffix in suffixes]
    if not expected or len(set(expected)) != len(expected) or set(expected) != set(report):
        raise ValueError("Capture IDs differ from the view manifest")
    for view in views:
        previous = None
        for suffix in suffixes:
            name = view["id"] + suffix
            record = report[name]
            if require_landscape:
                for field in ("crowns", "materials", "registered", "captures"):
                    value = record.get("landscape", {}).get(field)
                    if type(value) is not int or value <= 0:
                        raise ValueError(f"{name} missing landscape measurement: {field}")
            if require_flora:
                for field in ("plants", "plant_cells", "plant_draws", "cover_layers",
                              "cover_slots", "mask_surfaces", "mask_captures"):
                    value = record.get("flora", {}).get(field)
                    if type(value) is not int or value <= 0:
                        raise ValueError(f"{name} missing vegetation measurement: {field}")
            if tier and (record["tier"] != tier or record["hour"] != view["hour"]
                         or record["rain"] != view.get("rain", 0)):
                raise ValueError(f"{name} unexpected tier, hour or rain")
            with Image.open(folder / (name + ".png")) as source:
                image = source.convert("RGB")
            verify_view(image, record["lab"], name)
            if previous is not None and ImageChops.difference(previous, image).getbbox() is None:
                raise ValueError(f"{name} duplicates previous frame")
            previous = image
    return len(expected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--tier", choices=["cinematic", "reference", "balanced"])
    parser.add_argument("--require-landscape", action="store_true")
    parser.add_argument("--require-flora", action="store_true")
    args = parser.parse_args()
    try:
        count = verify(args.manifest, args.folder, args.tier, args.require_landscape, args.require_flora)
    except (ValueError, OSError, KeyError) as error:
        parser.error(str(error))
    print(f"{count} nonblank views matched their recorded pixels")

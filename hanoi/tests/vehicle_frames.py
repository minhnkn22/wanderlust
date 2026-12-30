"""Check a saved traffic pass, or two matching passes. See vehicles.md."""
import argparse
from collections import defaultdict
import json
import math
from pathlib import Path

from PIL import Image


def read(path):
    entries = defaultdict(list)
    with (path / "pass.jsonl").open() as stream:
        for line in stream:
            row = json.loads(line)
            entries[row["id"]].append(row)
    if not entries:
        raise ValueError(f"Empty log in {path}")
    return entries


def check_png(path, day):
    with Image.open(path) as image:
        # A single bad sample in a reflection can blacken a whole painted surface.
        # The upright tyres of normal cars also contain black. Reject large failures
        # only in the controlled daylight pass, never use this on night pictures.
        levels = image.convert("L").histogram()
        if max(levels) == image.width * image.height:
            raise ValueError(f"Blank frame {path}")
        black = levels[0] / (image.width * image.height)
        if day and black >= .08:
            raise ValueError(f"Check paint and reflections in {path} ({black:.1%} black)")
        return image.size


def check(path, entries, movie):
    frames = 0
    size = None
    for name, run in entries.items():
        if not name or name != Path(name).name or [row["step"] for row in run] != list(range(60)):
            raise ValueError(f"Incomplete pass for {name}")
        for row in run:
            expected = movie or row["step"] in (0, 30, 59)
            if expected != row["frame"]:
                raise ValueError(f"Wrong frames for {name}. Check the --movie option")
            if not expected:
                continue
            image = path / f'{name}-{row["step"]:03d}.png'
            actual = check_png(image, 8.0 <= row["hour"] <= 16.0)
            if size and size != actual:
                raise ValueError(f"Size changed at {image}")
            size = actual
            frames += 1
    print(f"{path} has {len(entries)} vehicles and {frames} frames at {size[0]} × {size[1]}")
    return size


def compare(old, new):
    if list(old) != list(new):
        raise ValueError("Use the same ordered vehicle IDs for both passes")
    worst = 0.0
    for name in old:
        for a, b in zip(old[name], new[name], strict=True):
            for key in ("hour", "street", "paint", "fov", "quality", "rain", "grey"):
                if a[key] != b[key]:
                    raise ValueError(f"{name} changed {key} at {a['step']}")
            shift = math.dist(a["eye"], b["eye"])
            if not (shift <= .002 and math.dist(a["look"], b["look"]) <= .0003):
                raise ValueError(f"{name} camera moved {shift:.4f} m at {a['step']}")
            worst = max(worst, shift)
    print(f"Maximum camera position difference {worst * 1000:.3f} mm")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("path", type=Path)
    cli.add_argument("--against", type=Path, help="Original capture with matching size and settings")
    cli.add_argument("--movie", action="store_true", help="Expect all 60 frames per vehicle")
    args = cli.parse_args()
    current = read(args.path)
    pixel_size = check(args.path, current, args.movie)
    if args.against:
        previous = read(args.against)
        if check(args.against, previous, False) != pixel_size:
            raise ValueError("Different viewport sizes")
        compare(previous, current)

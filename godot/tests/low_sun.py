"""Check local shadow contrast in the fixed 720p Metal capture set."""
from pathlib import Path
import sys

from PIL import Image, ImageStat


def contrast(view, y, bright, dark):
    with Image.open(Path(sys.argv[1]) / (view + ".png")) as source:
        if source.size != (1280, 720):
            raise ValueError("Use the original 1280 × 720 comparison poses")
        image = source.convert("L")

    def sample(x):
        return ImageStat.Stat(image.crop((x, y, x + 40, y + 40))).mean[0]

    delta = sample(bright) - sample(dark)
    print(f"{view} local contrast {delta:.1f}")
    return delta


# The broad angular shadow trial flattened the pier rail and darkened
# the illuminated road alongside a pole shadow. Allow room for grading.
rail = contrast("bench", 280, 40, 480)
road = contrast("front", 640, 0, 160)
if rail < 45 or road < 30:
    sys.exit("Inspect the low sun shadows on the bench and forecourt")

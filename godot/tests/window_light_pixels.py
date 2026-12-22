#!/usr/bin/env python3
"""Read matched window light captures and say what changed.

  python3 godot/tests/window_light_pixels.py BEFORE AFTER OFF

Each folder holds the frames architecture_views.gd wrote from
records/runs/engines/window-light/poses.json: BEFORE on the build without
the pass, AFTER with it, OFF the new build run with --no-window-light.
Prints, and fails where a claim does not hold:

- day frames are the same picture in all three, and OFF is BEFORE at every
  hour: the switch gives back the old night;
- how much each dusk and night view changes, and which way;
- each moving pass frame to frame: the mean step and the largest, as a
  measure of popping, before and after;
- the dusk sweep: the picture's brightness from one tenth of an hour to
  the next, and whether the pass adds a step the old picture did not take.
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

before, after, off = (Path(p) for p in sys.argv[1:4])
poses = json.loads((after / "poses.json").read_text())
failed = False


def load(folder, name):
    return Image.open(folder / (name + ".png")).convert("RGB")


def delta(a, b):
    stat = ImageStat.Stat(ImageChops.difference(a, b))
    return sum(stat.mean) / 3, max(hi for _, hi in stat.extrema)


def luma(im):
    return ImageStat.Stat(im.convert("L")).mean[0]


def claim(ok, text):
    global failed
    if not ok:
        failed = True
    print(("ok    " if ok else "FAIL  ") + text)


print("# Fixed views: mean and largest difference of 255, per channel")
worst_day = worst_off = 0.0
for pose in poses:
    if pose.get("frames", 1) > 1 or pose["id"].startswith("sweep"):
        continue
    name = pose["id"]
    b, a, o = load(before, name), load(after, name), load(off, name)
    change, peak = delta(b, a)
    fallback, _ = delta(b, o)
    worst_off = max(worst_off, fallback)
    if pose["hour"] == 14:
        worst_day = max(worst_day, change)
    print("%-18s after-before mean %6.3f max %3d   luma %6.2f -> %6.2f   off-before mean %.3f" % (name, change, peak, luma(b), luma(a), fallback))
# Water, wind and sky phase are matched, so matched frames differ by noise.
claim(worst_day < 0.05, "by day the pass draws nothing: largest mean difference %.4f" % worst_day)
claim(worst_off < 0.05, "--no-window-light is the old picture: largest mean difference %.4f" % worst_off)

print("\n# Moving passes: mean absolute change between consecutive frames")
for pose in poses:
    frames = pose.get("frames", 1)
    if frames == 1:
        continue
    row = []
    for folder in (before, after):
        steps = [delta(load(folder, "%s-%02d" % (pose["id"], f)), load(folder, "%s-%02d" % (pose["id"], f + 1)))[0] for f in range(frames - 1)]
        light = [luma(load(folder, "%s-%02d" % (pose["id"], f))) for f in range(frames)]
        jumps = [abs(light[f + 1] - light[f]) for f in range(frames - 1)]
        row.append((sum(steps) / len(steps), max(steps), max(jumps)))
    (bm, bx, bj), (am, ax, aj) = row
    print("%-12s before mean %.3f max %.3f luma jump %.3f   after mean %.3f max %.3f luma jump %.3f" % (pose["id"], bm, bx, bj, am, ax, aj))
    # Light that pops in shows as a frame step far above the pass's own.
    claim(ax < bx * 1.25 + 0.3 and aj < bj + 0.6, "%s has no step the old pass did not have" % pose["id"])

print("\n# Dusk sweep: brightness of the picture every tenth of an hour")
sweep = [p for p in poses if p["id"].startswith("sweep")]
rows = [(p["hour"], luma(load(before, p["id"])), luma(load(after, p["id"]))) for p in sweep]
added = [a - b for _, b, a in rows]
for hour, b, a in rows:
    print("%5.1f  before %6.2f  after %6.2f  added %+.2f" % (hour, b, a, a - b))
# Lamps switch on one by one, as they did: a step is the pass's own only
# where it exceeds the step the old picture takes at the same moment.
own = [abs(added[i + 1] - added[i]) - abs(rows[i + 1][1] - rows[i][1]) for i in range(len(added) - 1)]
claim(max(own) < 0.5, "the pass adds no step of its own at dusk: largest %.2f of 255 beyond the old picture's" % max(own))
claim(abs(added[0]) < 0.1, "nothing is added before dusk: %.3f" % added[0])
sys.exit(1 if failed else 0)

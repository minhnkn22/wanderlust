"""Require the signed game to render the records shipped in the package."""
import json
from pathlib import Path
import sys
from PIL import Image, ImageChops, ImageStat

manifest, root = map(Path, sys.argv[1:])
data = json.loads(manifest.read_text())
expected = data["report"]
windows = "windows" in data["style"]
peak_windows = 0
on, off = root / "enabled", root / "no-architecture"
active, control = [json.loads((d / "metrics.json").read_text()) for d in (on, off)]
night = 0
for name, record in active.items():
    b = record["buildings"]
    if "buildings" in control[name] or not b["plaster"]:
        sys.exit(f"{name}: missing plaster or bad control")
    for src, dst in [("framed","panes"), ("runs","runs"), ("doors","fittings"), ("wall_vertices","wall_vertices")]:
        if b[dst] != expected[src] or b[dst] <= 0:
            sys.exit(f"{name}: incomplete {dst} {b[dst]} vs {expected[src]}")
    if 10 <= record["hour"] <= 15 and b["lit"]:
        sys.exit(f"{name}: entry lamps burning at midday")
    if windows:
        if b["window_lights"] <= 0 or b["window_glass_m2"] <= 0:
            sys.exit(f"{name}: missing window groups")
        if 10 <= record["hour"] <= 15 and b["window_lit"]:
            sys.exit(f"{name}: window lights burning at midday")
        if record["hour"] >= 20:
            peak_windows = max(peak_windows, b["window_lit"])
    if record["hour"] >= 20:
        night = max(night, b["lit"])
if windows:
    if not peak_windows:
        sys.exit("No window lights after dark")
    print("Peak active window lights in night views", peak_windows)
if not night:
    sys.exit("No entry lights after dark")
print("Peak active entry lights in night views", night)
for name in ["coast", "rain"]:
    a, b = active[name], control[name]
    for key in ["eye_m","forward","up","fov_degrees"]:
        if a["lab"][key] != b["lab"][key]:
            sys.exit("Camera mismatch: "+name)
    images=[Image.open(d/(name+".png")).convert("RGB") for d in (on, off)]
    delta=sum(ImageStat.Stat(ImageChops.difference(*images)).mean)/3
    extra=a["primitives"]-b["primitives"]
    print(name,"extra primitives",extra,"RGB change",round(delta,3))
    if extra<=0 or delta < .05:
        sys.exit("No visible architecture: "+name)

"""Our pictures beside photographs of the same places.

    python3 tools/beside.py views                      the cameras of research/beside.json as a file for --views, written to build/beside.json
    python3 tools/beside.py checkpoint                 the ten public Ocean Park review cameras, written to build/checkpoint.json
    python3 tools/beside.py photos                     which photographs are wanted, and under which names, in private/beside
    python3 tools/beside.py join OURS                  photograph left, ours right, 600 high, for each view that has both, into build/beside
    python3 tools/beside.py tone PICTURE l,t,r,b ...   the middle colour of a box in the picture's own pixels: hex, hue, saturation, light

Between `views` and `join` the game draws, which needs a graphics device and a folder that exists:

    godot --path game -- --views FULL_PATH/build/beside.json --capture OURS

Measurement photographs stay out of Git. Keep licensed local references in private/beside.
Some cameras are aligned by eye. See research/cameras.json, lagoon.json, sapphire.json,
lawn_beach.json, gardens.json and court.json for the methods and uncertainties of the others.
Omit --size for native proportions. It overrides every view. The kindergarten walk is an
inspection of the mapped site. Its precise eye height and position are estimates. Only join
a pair with the same subject. The commands join and tone need Pillow and NumPy.
"""
import colorsys
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
PHOTOS, OUT = HERE / "private/beside", HERE / "build/beside"


def photo(row): return next((p for p in sorted(PHOTOS.glob(row["id"] + ".*"))), None)


def studies():
    """Gather the registered poses from their measurement records."""
    def read(study):
        return json.loads((HERE / "research" / (study + ".json")).read_text())

    rows = read("beside")["views"]
    for study in ("lagoon", "sapphire", "court", "court_return", "lawn_beach"):
        note = read(study)
        rows.append(dict(note["camera"], photo=note["source"]["url"], size=note["size"]))
    garden = read("gardens")
    for view in garden["views"]:
        ref = garden["references"][view["file"]]
        rows.append(dict(view["camera"], photo=ref["url"], size=view["size"]))
    tower = read("technopark")["sources"]
    for view in read("measure/views"):
        if view["id"] in tower:
            ref = tower[view["id"]]
            rows.append(dict(view, photo=ref["address"], size=ref["size"]))
    rows.extend(read("school_fronts")["views"])
    if len({r["id"] for r in rows}) != len(rows):
        raise ValueError("A camera name occurs twice")
    return rows


def main(what, *rest):
    rows = studies()
    if what in ("views", "checkpoint"):
        target = HERE / ("build/checkpoint.json" if what == "checkpoint" else "build/beside.json")
        if what == "checkpoint":
            cameras = {r["id"]: r for r in rows}
            order = ("lagoon-posts", "lagoon-lawn", "school-court", "s102", "techno-street",
                     "gate-primary", "kinder-front", "sao-bien", "ngoc-trai")
            rows = [dict(cameras[key]) for key in order]
            for row in rows:
                row.setdefault("size", [960, 540])
            rows.append({"id": "visitors", "at": [864.15, 1.54, 154.19], "look": [866.52, 1.07, 150.74],
                         "fov": 36.0, "hour": 15.7, "grey": 0.21, "size": [960, 540]})
        OUT.parent.mkdir(exist_ok=True)
        keys = ("id", "at", "look", "up", "fov", "hour", "grey", "rain", "size")
        target.write_text(json.dumps([{k: r[k] for k in keys if k in r} for r in rows], indent=1))
        print(target)
    elif what == "photos":
        for r in rows:
            if r.get("photo"): print("there " if photo(r) else "WANTED", PHOTOS / (r["id"] + ".jpg"), r["photo"])
    elif what == "join":
        from PIL import Image
        OUT.mkdir(parents=True, exist_ok=True)
        for r in rows:
            ours = Path(rest[0]) / (r["id"] + ".png")
            if not photo(r) or not ours.exists(): continue
            pair = [Image.open(p).convert("RGB") for p in (photo(r), ours)]
            pair = [p.resize((round(p.width * 600 / p.height), 600), Image.LANCZOS) for p in pair]
            both = Image.new("RGB", (pair[0].width + pair[1].width + 10, 600))
            both.paste(pair[0], (0, 0))
            both.paste(pair[1], (pair[0].width + 10, 0))
            both.save(OUT / (r["id"] + ".png"))
            print(OUT / (r["id"] + ".png"))
    elif what == "tone":
        import numpy as np
        from PIL import Image
        picture = np.asarray(Image.open(rest[0]).convert("RGB")).astype(float)
        print(f"{picture.shape[1]} x {picture.shape[0]}")
        for box in rest[1:]:
            l, t, r, b = map(int, box.split(","))
            q = np.median(picture[t:b, l:r].reshape(-1, 3), axis=0)
            h, s, v = colorsys.rgb_to_hsv(*q / 255)
            print(box, "#%02x%02x%02x" % tuple(int(c) for c in q), f"hue {h * 360:.0f} saturation {s:.2f} light {v:.2f}")
    else: raise SystemExit(__doc__)


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] in ("join", "tone") and len(sys.argv) < 3: raise SystemExit(__doc__)
    main(*sys.argv[1:])

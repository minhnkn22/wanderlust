"""Carry the 2023 Malibu tree survey into profile-local metres.

The source contains measured crowns, candidate species and dimensions. The
profile sampler chooses the final root height and rejects lots and pavement.
"""

import argparse
import hashlib
import json
import math
from pathlib import Path
import shutil
import sys
import zlib

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[1]
sys.path.insert(0, str(PLACE / "atum"))
from tools.landscape import profile  # noqa: E402

SOURCE = PLACE.parents[1] / "godot/regions/malibu_trees"
OUT = PLACE / "game/assets/plants/southern_coast"
SURVEY = PLACE / "game/data/through/south"


def read(p):
    return json.loads(p.read_text())


def survey(path):
    """One tree belongs to one section even where two boxes overlap."""
    rows = read(path / "index.json")["segments"]
    frame = read(SOURCE.parent / "malibu_beach/photo.json")["frame"]
    data = read(SOURCE / "trees.json")
    roots = np.frombuffer(
        zlib.decompress((SOURCE / data["file"]).read_bytes()), "<f4"
    ).reshape(-1, 6)
    if len(roots) != data["trees"] or not np.all(np.isfinite(roots)):
        raise ValueError("bad tree register")
    lon, lat = (
        frame["at"]
        + (roots[:, :2] - frame["is"]) / (np.array(frame["metres"]) * [1, -1])
    ).T
    centres = np.column_stack((lon, lat))
    scale = np.array(profile._axes(lat.mean())) * [1, -1]
    # Work in a single local frame for the lookup, then against a nearby
    # sample of the actual lane for the conversion.
    entries, points, geo = [], [], []
    for row in rows:
        west, south, east, north = row["bounds"]
        if (
            west > lon.max() + 0.01
            or east < lon.min() - 0.01
            or south > lat.max() + 0.01
            or north < lat.min() - 0.01
        ):
            continue
        section = profile.unpack((path / row["file"]).read_bytes())
        xz = section["points"][:, [0, 2]]
        entries.extend([row["id"]] * len(xz))
        points.extend(xz)
        geo.extend(np.column_stack((section["lon"], section["lat"])))
    k = cKDTree(np.array(geo) * scale)
    dist, near = k.query(centres * scale)
    pos = np.array(points)[near] + (centres - np.array(geo)[near]) * scale
    place = read(HERE / "malibu_landing/site.json")
    dx, dz = (roots[:, :2] - frame["is"] - place["source_at"]).T
    cs, sn = math.cos(place["yaw"]), math.sin(place["yaw"])
    u, v = cs * dx - sn * dz, sn * dx + cs * dz
    keep = (dist > 10.0) & (dist < 780.0)
    for x0, z0, x1, z1 in place["bare"]:
        keep &= ~((u > x0 - 2) & (u < x1 + 2) & (v > z0 - 2) & (v < z1 + 2))
    sheet = read(SOURCE / "plants/planting.json")["plants"]
    fixed = {}
    for i in np.flatnonzero(keep):
        raw = roots[i]
        key = data["kinds"][int(raw[4])]
        model = sheet[key]["variants"][0]
        x, z = pos[i]
        height = float(raw[2])
        # Zero means keep the crown's original proportions.
        width = float(raw[3]) or (2 * model["reach"] * height / model["height"])
        angle = (
            int.from_bytes(hashlib.sha256(raw[:2].tobytes()).digest()[:2], "little")
            * math.tau
            / 65536
        )
        fixed.setdefault(entries[near[i]], []).append(
            [
                key,
                round(float(x), 2),
                round(float(z), 2),
                round(angle, 3),
                round(height, 2),
                round(width, 2),
            ]
        )
    return fixed


def build(path, out):
    recipe = read(HERE / "southern_cover.json")
    fixed = survey(path)
    recipe["fixed"] = fixed
    assets = SOURCE / "plants"
    dest = out
    dest.mkdir(parents=True, exist_ok=True)
    book = read(assets / "planting.json")
    if set(recipe["kinds"]) != set(book["plants"]):
        raise ValueError("regional species mismatch")
    # The low-cost view always asks for one variant per species. The
    # first row keeps its original index in the distant billboard atlas.
    for plant in book["plants"].values():
        plant["variants"] = plant["variants"][:1]
    used = {p["variants"][0]["mesh"] for p in book["plants"].values()}
    for item in sorted(assets.iterdir()):
        if item.name.endswith(".glb.bin") and item.name not in used:
            continue
        if item.name == "CREDITS.md" or item.suffix == ".bin":
            shutil.copyfile(item, dest / item.name)
    (dest / "planting.json").write_text(json.dumps(book, indent=1) + "\n")
    (dest / "cover.json").write_text(json.dumps(recipe, separators=(",", ":")) + "\n")
    print("Candidate laser crowns", {k: len(v) for k, v in fixed.items()})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--road", type=Path, default=SURVEY)
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args()
    build(args.road, args.out)

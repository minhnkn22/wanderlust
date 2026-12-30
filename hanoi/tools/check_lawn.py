"""Project the built palms and flower bed back into the measurement view.

    python3 tools/check_lawn.py [--game game]

Checks the built town, including collision and furniture. No photograph needed.
"""
import argparse
import json
from pathlib import Path
import sys

import numpy as np
from shapely.geometry import Point, Polygon

import beach_garden

HERE = Path(__file__).resolve().parents[1]


def read(path):
    return json.loads(path.read_text())


def planting(folder):
    table = read(folder / "plants.json")
    rows = np.fromfile(folder / "plants.bin", "<f4").reshape(-1, 5)
    return {kind: rows[i:i+n] for kind, (i, n) in table["kinds"].items()}


def trunk(path, vertices):
    """Centre of the last ring and the measured sections of the near mesh."""
    data = path.read_bytes()
    size = int.from_bytes(data[12:16], "little")
    book = json.loads(data[20:20+size])
    near = next(m for m in book["meshes"] if m["name"] == "near")
    wood = next(p for p in near["primitives"] if book["materials"][p["material"]]["name"] == "wood")
    positions = book["accessors"][wood["attributes"]["POSITION"]]
    view = book["bufferViews"][positions["bufferView"]]
    raw = np.frombuffer(data, "<f4", positions["count"] * 3, 28+size+view["byteOffset"])
    # Fourteen facets and a seam. Ignore the repeated vertex on the seam.
    return raw[:vertices*3].reshape(-1, 15, 3)[:, :-1].astype(float)


def stations(planting, rule):
    """One living plant for each site, whatever the order in the file."""
    for kind, x, z, turn, size in beach_garden.positions(rule):
        rows = planting[kind]
        found = rows[np.hypot(rows[:, 0]-x, rows[:, 2]-z) < .003]
        if len(found) != 1 or not np.isfinite(found).all():
            raise ValueError(f"Wrong {kind} at {(x, z)}")
        if turn is None:
            valid = abs(found[0, 4] / size - 1) < .0301 and 0 <= found[0, 3] <= 2*np.pi
        else:
            valid = np.max(abs(found[0, 3:] - (turn, size))) <= .0002
        if not valid:
            raise ValueError(f"Wrong {kind} at {(x, z)}")
        yield kind, found[0]


def points(green, plants, street, landmarks):
    from tools.vehicles.photos import Camera
    study = read(HERE / "research/lawn_beach.json")
    camera = Camera.from_view(study["camera"], study["size"])
    marks = study["marks"]
    rule = green["rules"]["lawn_beach"]
    window, lawn = Polygon(rule["open"]), Polygon(rule["lawn"])
    for kind, border in (("coconut", window), ("ball", lawn)):
        rows = plants[kind]
        x0, z0, x1, z1 = border.bounds
        nearby = (rows[:, 0] >= x0) & (rows[:, 0] <= x1) & (rows[:, 2] >= z0) & (rows[:, 2] <= z1)
        if any(border.covers(Point(x, z)) for x, _, z, *_ in rows[nearby]):
            raise ValueError(f"Unwanted {kind} in the lawn view")

    def see(world):
        pixel, depth = camera.project(world)
        if depth.min() <= 0: raise ValueError("A lawn landmark is behind the camera")
        return pixel

    def compare(label, projection, measured, tolerance):
        error = np.max(abs(projection - measured))
        if not np.isfinite(error) or error > tolerance:
            raise ValueError(f"{label} missed by {error:.2f} pixels")
        print(f"  {label} within {error:.2f} px")

    spire, site = marks["spire"], marks["site"]
    built = {row["id"]: row for row in landmarks["rows"]}
    pin = built["vinuni spire"]["at"]
    compare("spire", see([[pin[0], spire["world"][1], pin[1]]])[0], spire["tip"], 2)
    # Two measured walls in the town, plus the back corner of the plot.
    corners = np.array(site["corners"], float)
    for i, row in enumerate(("techno fins avenue", "techno fins lake")):
        corners[2*i:2*i+2, ::2] = [built[row]["from"], built[row]["to"]]
    x = see(corners)[:, 0]
    compare("tower edges", np.array([x.min(), x.max()]), site["x"], 10)

    records = list(stations(plants, rule))
    palms = np.array([row for k, row in records if k == "coconut_young"])
    count = len(marks["palms"])
    if len(palms) != count: raise ValueError("Missing palm in the lawn view")
    compare("palm feet", see(palms[:, :3]), [p["foot"] for p in marks["palms"]], 1)
    book = read(street / "planting.json")["plants"]
    variant, = book["coconut_young"]["variants"]
    stem = trunk(street / variant["mesh"], variant["trunk_vertices"][0])
    heads = []
    for i, (x, y, z, turn, size) in enumerate(palms):
        c, s = np.cos(turn), np.sin(turn)
        stood = (stem @ [[c, 0, -s], [0, 1, 0], [s, 0, c]]) * size + [x, y, z]
        heads.append(stood[-1].mean(0))
        if i == marks["trunk"]["which"]:
            projected = see(stood.reshape(-1, 3)).reshape(len(stem), -1, 2)
            y = projected[::-1, :, 1].mean(1)
            width = np.ptp(projected[::-1, :, 0], axis=1)
            compare("flare", np.interp(marks["trunk"]["rows"], y, width), marks["trunk"]["widths"], 4)
    compare("first fronds", see(heads), [p["head"] for p in marks["palms"]], 4)

    # The photo resolves a continuous border, not individual roots. Use
    # the near rank for the feet and the range of the whole bed for its top.
    bed = np.array([row for k, row in records if k == "canna"])
    front = see(bed[-rule["beds"][-1]["count"]:, :3])
    feet = np.array([p["foot"] for p in marks["clumps"]])
    line = np.interp(feet[:, 0], front[:, 0], front[:, 1])
    compare("flower bed", np.vstack((front[0], front[-1])), feet[[0, -1]], 6)
    compare("root line", line, feet[:, 1], 6)
    heights = [v["height"] for v in book["canna"]["variants"]]
    tops = see(bed[:, :3] + np.outer(bed[:, 4] * np.mean(heights), [0., 1., 0.]))
    order = np.argsort(tops[:, 0])
    expected = np.array([p["tip"] for p in marks["clumps"]])
    top = np.interp(expected[:, 0], *tops[order].T)
    compare("leaf tips", top, expected[:, 1], 18)
    return records


def check(game):
    sys.path.insert(0, str(game.resolve().parent / "atum"))
    ground = game / "data/ground"
    green = read(game / "data/green.json")
    records = points(green, planting(ground), game / "assets/plants/street", read(game / "data/landmarks.json"))
    rounds = np.array(read(game / "data/furniture_solids.json")["rounds"])
    for kind, (x, _, z, _, size) in records:
        sheet = green["plants"][kind]
        radius = sheet["reach"] * .8 if kind == "canna" else sheet["stem"][2][1]
        centre = np.hypot(rounds[:, 0]-x, rounds[:, 1]-z) < .008
        if centre.sum() != 1 or abs(rounds[centre, 2][0] - radius*size) > .001:
            raise ValueError(f"Missing or wrong-sized solid at {(x, z)}")
    window = Polygon(green["rules"]["lawn_beach"]["open"])
    for name, rows in read(ground / "set.json")["set"].items():
        if name.startswith(("hut", "parasol", "lounger")):
            if any(window.covers(Point(x, z)) for x, _, z, *_ in rows):
                raise ValueError(f"Unwanted {name} on the open sand")
    print(f"Lawn OK, {len(records)} rooted plants with collision")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=HERE / "game")
    check(parser.parse_args().game)

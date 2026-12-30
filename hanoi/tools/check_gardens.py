"""Check the built fences at walking height against the two residential studies.

python3 tools/check_gardens.py [--game game]
Checks the packed posts, gate leaves and kerb lights, never the reference image.
"""
import argparse
from collections import Counter
import math
from pathlib import Path

import numpy as np
from shapely import LineString, STRtree

from check_bay import HERE, read, project


def check(game):
    data = game / "data"
    study = read(HERE / "research/gardens.json")
    rules = read(data / "gardens.json")
    bounds = read(data / "finish/grounds.json")
    things = read(data / "finish/things.json")
    book = read(data / "finish/finish.json")
    lights = read(data / "ground/set.json")["set"].get("lamp_scroll", [])
    style = book["how"]["grounds"]["looks"][rules["look"]]
    rows = bounds["frontages"]
    gates = [r for r in bounds["gates"] if r.get("repeat") and r["look"] == rules["look"]]
    bays = things["edge " + rules["look"]]
    if not lights or not bays or len(rows) < 100 or style != rules["edge"]:
        raise ValueError("Missing or stale residential plan")
    if len({r["id"] for r in rows}) != len(rows):
        raise ValueError("A front appears twice")
    paths = [np.asarray(r["points"]).reshape(-1, 2) for r in read(data / "paths.json")["lines"]]
    walks = STRtree([LineString(p) for p in paths if len(p) > 1])
    grouped = Counter(g["plot"] for g in gates)
    # The book contains colliders for both school and residential walls.
    walls = {tuple(w[:4]) for w in bounds["walls"]}

    def ends(p, length):
        theta = p[3]
        axis = np.array([math.cos(theta), -math.sin(theta)])
        return np.array([p[0], p[2]]) + np.outer([-.5, .5], axis) * length

    def free(edge):
        if len(walks.query(LineString(edge), "dwithin", rules["path"])):
            raise ValueError("A residential gate or bay blocks a mapped footpath")

    for row in rows:
        if grouped[row["plot"]] != (1 if row["kind"] == "detached" else 2):
            raise ValueError("Unexpected gate count on " + row["id"])
    for g in gates:
        free(ends([*g["at"], g["turn"]], g["wide"] + 2 * g["post"]))
    bay_size = book["how"]["grounds"].get("bay", 3.)
    wall_points = np.array(list(walls))
    for p in bays:
        edge = ends(p, p[5] * bay_size)
        free(edge)
        if abs(wall_points - edge.ravel()).max(axis=1).min() > .004:
            raise ValueError("Fence does not match its wall")

    print(f"PASS {len(rows)} fronts, {len(gates)} gates, {len(bays)} bays, {len(lights)} lamp standards")
    for entry in study["views"]:
        source, = [r for r in rows if r["id"] == entry["address"]]
        pair = [r for r in gates if r["plot"] == source["plot"]]
        if len(pair) != 2:
            raise ValueError("Missing calibration gates")
        anchors = []
        for gate in pair:
            for x, z in ends([*gate["at"], gate["turn"]], gate["wide"]):
                anchors.append([x, gate["at"][1], z])
        feet = np.asarray(anchors)
        spring = feet + [0., style["gate"]["high"], 0.]
        pts = np.vstack([feet, spring])
        error = np.linalg.norm(project(entry["camera"], entry["size"], pts) - entry["marks"][:8], axis=1)
        if np.any(error > np.asarray(entry["miss"][:8]) + 1.0):
            raise ValueError(f'{entry["street"]} gate fit changed by more than one pixel: {error.round(1)}')
        print(f'PASS {entry["street"]}, eight gate landmarks, median {np.median(error):.2f} px')


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=HERE / "game")
    check(parser.parse_args().game)

"""Two views from the driver's seat on every stretch, where the data puts them and nobody by hand:

    python3 drive_views.py STRETCHES ROAD.json VIEWS.json [--at 0.3 0.7] [--way north] [--kind primary]

STRETCHES is the folder of the stretches (each with town/network.json), ROAD.json the list of them, VIEWS.json what road_look.gd reads: the views `drive_a`,
`drive_b`, ... of each stretch are written anew, others stay. The eye sits 1.15 m over a lane that runs the given way, that far along the stretch's main road
(by where its points lie along their longest axis), and looks 60 m down the lane.
"""
import json
import sys

import numpy as np

UP, AHEAD, FOV = 1.15, 60.0, 55


def views(network, shares, way, kind):
    north = np.array({"north": [0, -1], "south": [0, 1], "east": [1, 0], "west": [-1, 0]}[way], float)
    lanes = []
    for lane in network["lanes"]:
        p = np.array(lane["points"], float).reshape(-1, 3)
        if lane.get("kind") != kind or len(p) < 2: continue
        if (p[-1, [0, 2]] - p[0, [0, 2]]) @ north <= 0: continue
        lanes.append(p)
    if not lanes: return []
    flat = np.concatenate(lanes)[:, [0, 2]]
    mid = flat.mean(0)
    axis = np.linalg.svd(flat - mid, full_matrices=False)[2][0]
    if axis @ north < 0: axis = -axis
    along = (flat - mid) @ axis
    out = []
    for n, share in enumerate(shares):
        want = np.quantile(along, share)
        best = None
        for p in lanes:
            a = (p[:, [0, 2]] - mid) @ axis
            i = int(np.argmin(abs(a - want)))
            # Room to look down the lane.
            i = min(i, max(len(p) - 2, 0))
            if best is None or abs(a[i] - want) < best[0]: best = (abs(a[i] - want), p, i)
        _, p, i = best
        far = np.cumsum(np.r_[0, np.linalg.norm(np.diff(p[i:], axis=0), axis=1)])
        j = i + int(np.searchsorted(far, AHEAD))
        if j >= len(p):
            ahead = p[-1] + (p[-1] - p[-2]) / max(np.linalg.norm(p[-1] - p[-2]), 1e-6) * (AHEAD - far[-1])
        else: ahead = p[j]
        out.append({"id": "drive_" + "abcdef"[n], "eye": [round(float(p[i, 0]), 1), round(float(p[i, 1]) + UP, 1), round(float(p[i, 2]), 1)],
                    "look": [round(float(ahead[0]), 1), round(float(ahead[1]) + UP * 0.6, 1), round(float(ahead[2]), 1)], "fov": FOV})
    return out


def main(args):
    shares, way, kind = [0.3, 0.7], "north", "primary"
    if "--at" in args:
        i = args.index("--at"); k = i + 1
        while k < len(args) and not args[k].startswith("--"): k += 1
        shares = [float(v) for v in args[i + 1:k]]; del args[i:k]
    for word in ("--way", "--kind"):
        if word in args:
            i = args.index(word)
            if word == "--way": way = args[i + 1]
            else: kind = args[i + 1]
            del args[i:i + 2]
    folder, road, out = args
    book = json.load(open(out))
    for row in json.load(open(road)):
        made = views(json.load(open(f"{folder}/{row['id']}/town/network.json")), shares, way, kind)
        book[row["id"]] = [v for v in book.get(row["id"], []) if not v["id"].startswith("drive_")] + made
        print(row["id"], [v["eye"] for v in made])
    with open(out, "w") as f:
        f.write("{\n" + ",\n".join(' %s: [\n%s\n ]' % (json.dumps(k), ",\n".join("  " + json.dumps(v) for v in rows)) for k, rows in book.items()) + "\n}\n")


if __name__ == "__main__": main(sys.argv[1:])

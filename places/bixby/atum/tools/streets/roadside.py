"""What stands and lies beside a country road: python3 -m tools.streets.roadside NETWORK.json MAP OUT.json [RULES.json]

Between the asphalt and the country a road has an edge of its own: gravel thrown off the lanes, grass that nobody mows, loose rock at the foot of a bank
that was cut for it, a steel rail where the ground falls away, and posts with reflectors that show the way at night. None of it is on a map. A road's
authority builds it by rule, and those rules, with the lanes and the ground, say where it is. `streets/roadside.gd` lays what this writes.

NETWORK.json is the lanes that tools/streets/build.py wrote, MAP the folder with heights.npz and rules.json. MAP may as well be the `town`
that build.py made: its land.bin is the ground as the game has it, which is all that is left where the survey was not kept. Under "roadside"
in the map's rules, or in RULES.json, which a road of many maps has once for all of them:

  kinds    ["primary", "trunk"]: the lanes that have such an edge. Others only take room from it, as where a side road joins
  verge    {"wide": 2.2}: metres of gravel and grass beyond the asphalt. Narrower where the ground falls off or a bank begins
  rail     {"drop": 4.0, "within": 9.0}: a rail stands where the ground lies so many metres below the road so close beside it.
           "least": 40 metres, shorter ones are left out. "join": 25, shorter gaps are closed. "lead": 8, metres it begins before the drop and ends after.
           "out": 0.6 from the asphalt. "post": 1.905 between posts
  posts    {"out": 1.2, "straight": 160, "tight": [6, 27.5], "curve": 305}: delineators, so far from the asphalt, so far apart on a straight, and in a curve
           of a radius R below `curve` metres as far as 1.66 sqrt(R - 15) within the bounds of `tight`, which is the 3 sqrt(R - 50) feet of the MUTCD,
           table 3F-1. None where a rail stands
  debris   {"rise": 1.5, "within": 4.0, "each": 5.0, "size": [0.15, 0.55]}: where the ground rises so much so close beside the road, it was cut,
           and at its foot lie stones, one in so many metres, so large
  bridge   1.2: the road is on a bridge where it lies so far over the ground. Bridges have parapets of their own

Without "roadside" in the rules nothing is written but the verge. Which side lanes drive on is `side` in the network.

OUT.json, metres as in the network, y up:

  edges   [{"points": [x, y, z, w, ...]}]   the asphalt's edge at the road's height every 2 m, and how broad the verge is there. Beyond it is to the right of the way the points run
  rails   [{"points": [x, y, z, ...]}]      where the rail stands, a point for each post, at the road's height. Its face looks to the left of the way the points run
  posts   [x, y, z, turn, ...]              delineators, facing those who come
  stones  [[x, z, length, breadth, height, turn], ...]   as stones/stones.gd lays them

Rails by drop alone are a guess at what an engineer weighs with speed, traffic and what is at the bottom (in California: Traffic Manual, chapter 7).
Where a survey or a map says where rails are, take that instead. Needs numpy and scipy.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

from .build import merged, surveyed
from ..landscape.heights import unpack
from .ground import Slope

RULES = {
    "kinds": ["primary", "trunk"],
    "verge": {"wide": 2.2},
    "rail": {"drop": 4.0, "within": 9.0, "least": 40.0, "join": 25.0, "lead": 8.0, "out": 0.6, "post": 1.905},
    "posts": {"out": 1.2, "straight": 160.0, "tight": [6.0, 27.5], "curve": 305.0},
    "debris": {"rise": 1.5, "within": 4.0, "each": 5.0, "size": [0.15, 0.55]},
    "bridge": 1.2,
}
STEP = 1.0


def resampled(points, step=STEP):
    """The line with a point every `step` metres along it, and its last one."""
    points = np.asarray(points, float).reshape(-1, 3)
    far = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(points[:, [0, 2]], axis=0), axis=1))])
    keep = np.concatenate([[True], np.diff(far) > 1e-6])
    points, far = points[keep], far[keep]
    if len(points) < 2: return points
    at = np.append(np.arange(0.0, far[-1], step), far[-1]) if far[-1] > step else np.array([0.0, far[-1]])
    return np.stack([np.interp(at, far, points[:, k]) for k in range(3)], axis=1)


def ways(line):
    """Which way the line runs at each of its points, level and of length one, taken over some metres so that a kink in the map is none here."""
    reach = min(4, len(line) - 1)
    ahead = np.concatenate([line[reach:], np.repeat(line[-1:], reach, axis=0)])
    behind = np.concatenate([np.repeat(line[:1], reach, axis=0), line[:-reach]])
    way = (ahead - behind)[:, [0, 2]]
    return way / np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9)


def radius(line, over=12):
    """Metres of radius at each point: how far the line runs for how much it turns, over so many points to either side."""
    way = ways(line)
    turn = np.arctan2(way[:, 0], way[:, 1])
    n = len(line)
    i, j = np.clip(np.arange(n) - over, 0, n - 1), np.clip(np.arange(n) + over, 0, n - 1)
    swing = np.abs((turn[j] - turn[i] + np.pi) % (2 * np.pi) - np.pi)
    return (j - i) * STEP / np.maximum(swing, 1e-4)


def runs(mask):
    """[first, one past the last] of every run of true."""
    edge = np.flatnonzero(np.diff(np.concatenate([[0], mask.astype(int), [0]])))
    return edge.reshape(-1, 2)


def tidy(mask, join, least):
    """The same with gaps shorter than `join` closed and runs shorter than `least` dropped, both in points."""
    mask = mask.copy()
    for a, b in runs(~mask):
        if a > 0 and b < len(mask) and b - a < join: mask[a:b] = True
    for a, b in runs(mask):
        if b - a < least: mask[a:b] = False
    return mask


def dice(x, z, k=0):
    """Between 0 and 1, always the same for the same place."""
    v = math.sin(x * 12.9898 + z * 78.233 + k * 37.719) * 43758.5453
    return v - math.floor(v)


def beside(network, ground, rules=None):
    """The sheet for these lanes on this ground: see above. `ground` is a Slope or anything called with arrays of x and z."""
    rules = merged(RULES, rules or {})
    out = -1.0 if network.get("side", "right") == "left" else 1.0
    lanes = [dict(lane, line=resampled(lane["points"])) for lane in network["lanes"]]
    lanes = [lane for lane in lanes if len(lane["line"]) >= 2]
    # Every metre of every lane, to see what an edge runs into.
    spots = np.concatenate([lane["line"][:, [0, 2]] for lane in lanes])
    whose = np.concatenate([np.full(len(lane["line"]), k) for k, lane in enumerate(lanes)])
    half = np.array([lane["width"] / 2 for lane in lanes])
    tree = cKDTree(spots)
    sheet = {"version": 1, "edges": [], "rails": [], "posts": [], "stones": []}
    verge, rail, posts, debris = rules["verge"], rules.get("rail"), rules.get("posts"), rules.get("debris")
    for k, lane in enumerate(lanes):
        if lane["kind"] not in rules["kinds"] or lane.get("turn", "straight") != "straight": continue
        line = lane["line"]
        way = ways(line)
        # To the right of the way it runs, or to the left where they drive there.
        off = np.stack([-way[:, 1], way[:, 0]], axis=1) * out
        edge = line[:, [0, 2]] + off * lane["width"] / 2
        road = line[:, 1]
        # Asphalt beyond the edge: another lane's, such as a side road's or the next lane of a broad road.
        free = np.ones(len(line), bool)
        for i, near in enumerate(tree.query_ball_point(edge + off * 0.4, float(half.max()) + 0.4)):
            for j in near:
                if whose[j] != k and np.linalg.norm(spots[j] - edge[i] - off[i] * 0.4) < half[whose[j]] + 0.3:
                    free[i] = False
                    break
        # The ground at every half metre outwards, less the road's height.
        reach = max(verge["wide"], rail["within"] if rail else 0.0, debris["within"] if debris else 0.0)
        far = np.arange(0.5, reach + 0.25, 0.5)
        lie = np.stack([ground(edge[:, 0] + off[:, 0] * t, edge[:, 1] + off[:, 1] * t) for t in far], axis=1) - road[:, None]
        bridge = lie[:, 0] < -rules["bridge"]
        free &= ~bridge
        # The verge ends where the ground leaves the road's level faster than it runs out.
        level = np.abs(lie) <= 0.3 + far[None, :]
        wide = np.where(level.all(axis=1), far[-1], far[np.argmin(level, axis=1)] - 0.5)
        wide = np.clip(np.minimum(wide, verge["wide"]), 0.0, None) * free
        for a, b in runs(tidy(wide >= 0.4, 3, 4)):
            flat = np.column_stack([edge[a:b, 0], road[a:b], edge[a:b, 1], np.maximum(wide[a:b], 0.4)])
            # Every second metre is enough for a strip of gravel, and the last one.
            flat = np.concatenate([flat[:-1:2], flat[-1:]])
            sheet["edges"].append({"points": _round(flat if out > 0 else flat[::-1])})
        railed = np.zeros(len(line), bool)
        if rail:
            within = far <= rail["within"]
            railed = (lie[:, within].min(axis=1) <= -rail["drop"]) & free
            lead = int(rail["lead"] / STEP)
            for a, b in runs(railed): railed[max(a - lead, 0):b + lead] = True
            railed = tidy(railed & free, int(rail["join"] / STEP), int(rail["least"] / STEP)) & free
            for a, b in runs(railed):
                at = resampled(np.column_stack([edge[a:b, 0] + off[a:b, 0] * rail["out"], road[a:b], edge[a:b, 1] + off[a:b, 1] * rail["out"]]), rail["post"])
                if len(at) >= 3: sheet["rails"].append({"points": _round(at if out > 0 else at[::-1])})
        if posts:
            curve = radius(line)
            apart = np.clip(1.66 * np.sqrt(np.maximum(curve - 15.0, 0.0)), posts["tight"][0], posts["tight"][1])
            apart = np.where(curve > posts["curve"], posts["straight"], apart)
            gone = apart[0]
            for i in range(len(line)):
                gone += STEP
                if gone < apart[i] or not free[i] or railed[i]: continue
                gone = 0.0
                x, z = edge[i] + off[i] * posts["out"]
                sheet["posts"] += [round(float(x), 2), round(float(road[i]), 2), round(float(z), 2), round(math.atan2(-way[i, 0], -way[i, 1]), 3)]
        if debris:
            within = far <= debris["within"]
            cut = (lie[:, within].max(axis=1) >= debris["rise"]) & free
            small, large = debris["size"]
            for i in np.flatnonzero(cut):
                x0, z0 = edge[i]
                if dice(x0, z0) * debris["each"] > STEP: continue
                # At the bank's foot: the first half metre that is higher than a step.
                foot = far[within][np.argmax(lie[i, within] > 0.35)]
                t = max(foot - 0.3 + dice(x0, z0, 1) * 0.9, 0.5)
                size = small + (large - small) * dice(x0, z0, 2) ** 2
                sheet["stones"].append([round(float(x0 + off[i, 0] * t), 2), round(float(z0 + off[i, 1] * t), 2), round(size, 2), round(size * (0.6 + 0.3 * dice(x0, z0, 3)), 2),
                                        round(size * (0.4 + 0.3 * dice(x0, z0, 4)), 2), round(dice(x0, z0, 5) * math.tau, 2)])
    return sheet


def _round(points):
    return [round(float(v), 2) for v in np.asarray(points).reshape(-1)]


def main(network, folder, out, shared=None):
    folder = Path(folder)
    rules = json.loads((folder / "rules.json").read_text()) if (folder / "rules.json").exists() else {}
    if shared: rules = merged(rules, json.loads(Path(shared).read_text()))
    if (folder / "town.json").exists():
        head = json.loads((folder / "town.json").read_text()).get("land")
        if head is None: raise SystemExit(f"{folder} has no ground")
        heights = dict(cell=head["cell"], x=head["x"], z=head["z"], rows=head["rows"], columns=head["columns"], y=unpack(head, (folder / head["file"]).read_bytes())[0])
    else: heights = surveyed(folder)
    if heights is None: raise SystemExit(f"No heights in {folder}")
    net = json.loads(Path(network).read_text())
    sheet = beside(net, Slope(heights), rules["roadside"] if "roadside" in rules else {"rail": None, "posts": None, "debris": None})
    Path(out).write_text(json.dumps(sheet, separators=(",", ":")))
    metres = sum(len(e["points"]) // 4 for e in sheet["edges"]) * STEP * 2
    print(f"{out}: {metres:.0f} m of verge, {len(sheet['rails'])} rails with {sum(len(r['points']) // 3 for r in sheet['rails'])} posts, "
          f"{len(sheet['posts']) // 4} delineators, {len(sheet['stones'])} stones, {Path(out).stat().st_size // 1024} KB")


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5): raise SystemExit(__doc__)
    main(*sys.argv[1:])

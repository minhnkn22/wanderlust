"""Low walls and gates along house fronts when individual plot boundaries are missing.

Plan in ground metres, x, z. Only named house fronts on a matching street can
get a row. A walk, a lane or another post can veto it. Nothing is inferred
behind the house. All of this is a stand-in, never a cadastral boundary.
"""
from collections import Counter, defaultdict
import math

import numpy as np
import shapely
from shapely import LineString, Point, STRtree


def spans(wide, width, post, order, inset, bay):
    """Intervals between pier centres and clear openings, along local X.

    One gate in the middle, two near the party wall or two near the
    outside corners. A pier, never a half bay, ends a row.
    """
    outer = (wide - post) / 2
    if order not in ("one", "middle", "sides"):
        raise ValueError(f"Unknown order of gates {order}")
    count = 1 if order == "one" else 2
    widths = [width] * count if np.isscalar(width) else list(width)
    if len(widths) != count or min(post, *widths, bay) <= 0 or inset < 0:
        raise ValueError("Fronts need positive bays, gates and piers")
    if order == "one":
        gates = [0.]
    else:
        offsets = [w / 2 + post + inset for w in widths]
        if order == "sides":
            offsets = [wide / 2 - d for d in offsets]
        gates = [-offsets[0], offsets[1]]
    # Each gate owns both of its posts. Fill the rest with bay meshes.
    half = [(w + post) / 2 for w in widths]
    start = -outer
    sides, piers = [], []
    for i, end in enumerate([x - half[k] for k, x in enumerate(gates)] + [outer]):
        length = end - start
        if 0 < i < len(gates) and abs(length - post) < 1e-6:
            length = 0.  # Two adjoining posts behind a common cap.
        elif length < -1e-6 or (length < post + 0.12 and (0 < i < len(gates) or length > 1e-6)):
            return None
        if length > 1e-6:
            count = max(1, round(length / bay))
            for j in range(count):
                sides.append((start + (j + .5) / count * length, length / count))
                if j or not i:
                    piers.append(start + j / count * length)
            if i == len(gates):
                piers.append(end)
        if i < len(gates):
            start = gates[i] + half[i]
    return gates, sides, piers


def plan(houses, lanes, rules, *, walks=(), obstacles=(), clear=None):
    """Resolve the longest eligible wall against its *own* named lane.

    Obstacles are (x,z,radius). Walks are lines of (x,z) pairs. A caller
    with land cover data can veto any run by testing its sampled points.
    Returns [rows], {counts}, including each reason for omitting a row.
    """
    by_name = defaultdict(list)
    outside = []
    walk = float(rules["walk"])
    if walk < 0:
        raise ValueError("Negative clear width")
    for lane in lanes:
        coords = np.asarray(lane["points"], float).reshape(-1, 3)[:, [0, 2]]
        line = LineString(coords)
        if not line.length:
            continue
        width = lane["width"] * .5
        outside.append(line.buffer(width + walk, quad_segs=4))
        if "junction" not in lane:
            by_name[lane.get("name", "")].append((line, width))
    outside.extend(LineString(path).buffer(rules.get("path", .9), quad_segs=4)
                   for path in walks if len(path) > 1)
    if len(obstacles):
        pts = np.asarray(obstacles, float)
        outside.extend(shapely.buffer(shapely.points(pts[:, :2]), pts[:, 2], quad_segs=4))
    avoid = STRtree(outside)
    results, count = [], Counter()
    buckets, done = defaultdict(list), set()
    for h in houses:
        if not rules["height"][0] <= h["height"] <= rules["height"][1]:
            continue
        choices = [(math.dist(f[:2], f[2:4]), f, group) for f in h["fronts"] for group in rules["streets"]
                   if f[4].startswith(tuple(group["prefixes"]))]
        if not choices:
            continue
        wide, face, group = max(choices, key=lambda item: item[0])
        if h["id"] in done:
            count["blocked"] += 1
            continue
        name = face[4]
        kind = next((k for k in group["types"] if k["width"][0] <= wide < k["width"][1]), None)
        if not kind or not kind.get("order"):
            count["no fence"] += 1
            continue
        a, b = np.asarray(face[:2]), np.asarray(face[2:4])
        mid, axis = (a + b) / 2, (b - a) / wide
        centre = Point(mid)
        options = by_name[name]
        if not options:
            count["no lane"] += 1
            continue
        line, radius = min(options, key=lambda q: q[0].distance(centre) - q[1])
        target = np.asarray(line.interpolate(line.project(centre)).coords[0]) - mid
        out = np.array([-axis[1], axis[0]])
        if out @ target < 0:
            axis, out = -axis, -out
        if out @ target < .94 * np.linalg.norm(target):
            count["oblique"] += 1
            continue
        length = wide - 2 * rules["margin"]
        openings = kind.get("openings", rules["gate"])
        layout = spans(length, openings, rules["post"], kind["order"], kind.get("inset", 0.), rules["bay"])
        if layout is None:
            count["too narrow"] += 1
            continue
        available = float(out @ target) - radius
        # Keep the full width of the public pavement, including the
        # width of the posts. Never move a gate onto a public path.
        limit = min(rules["depth"][1], available - walk - rules["post"] * .5)
        minimum = rules["depth"][0]
        if limit < minimum:
            count["shallow"] += 1
            continue
        key = tuple(np.floor(mid / 24).astype(int))
        neighbours = [wall for x in range(key[0]-1, key[0]+2) for z in range(key[1]-1, key[1]+2) for wall in buckets[x, z]]
        for depth in np.linspace(limit, minimum, math.ceil((limit - minimum) / .3) + 1):
            point = mid + out * depth
            ends = point + np.outer([-length / 2, length / 2], axis)
            wall = LineString(ends)
            if len(avoid.query(wall, "dwithin", rules["post"] * .5 + .025)):
                continue
            if any(wall.distance(other) < rules["post"] + .1 for other in neighbours):
                continue
            if clear is not None and not clear(np.linspace(*ends, math.ceil(length * 3) + 1)):
                continue
            gates, sides, piers = layout
            widths = [openings] * len(gates) if np.isscalar(openings) else openings
            turn = math.atan2(out[0], out[1])
            results.append(dict(id=h["id"], street=name, kind=kind["name"], axis=axis, out=out,
                                at=point, turn=turn, depth=depth, span=length, gates=gates, widths=widths, bays=sides, piers=piers))
            count[kind["name"]] += 1
            buckets[key].append(wall)
            done.add(h["id"])
            break
        else:
            count["blocked"] += 1
    return results, dict(count)


def install(dress, rules, rows):
    """Add to the existing grounds book and the existing racks of bays and posts."""
    if not rows:
        return
    import json
    path = dress.out / "grounds.json"
    if dress.plots:
        book = json.loads(path.read_text())
    else:
        book = dict(flats=[], walls=[], gates=[], boards=[])
        path.with_suffix(".bin").write_bytes(b"")
    how = dress.how["grounds"]
    look = rules["look"]
    style = how["looks"][look]
    if abs(rules["post"] - style["pier"]) > .001 or abs(rules["post"] - style["gate"]["deep"]) > .001:
        raise ValueError("Gate and bay posts must agree with the planned width")
    info = book["frontages"] = []
    for row in rows:
        point, axis, turn = row["at"], row["axis"], row["turn"]
        num = len(dress.plots) + len(info)
        info.append({"plot": num, "id": row["id"], "street": row["street"], "kind": row["kind"],
                     "span": round(row["span"], 3), "depth": round(row["depth"], 3)})
        for delta, width in zip(row["gates"], row["widths"], strict=True):
            spot = point + axis * delta
            dress.take(*spot, width * .5 + .3)
            book["gates"].append(dict(plot=num, look=look, name="", main=True, drive=False, repeat=True,
                                      at=[round(float(t), 3) for t in (spot[0], dress.land.height(*spot), spot[1])],
                                      turn=round(turn, 5), wide=width, post=rules["post"]))
        for c in row["piers"]:
            dress.put("pier " + look, point + axis * c, turn, .38)
        for c, length in row["bays"]:
            spot = point + axis * c
            dress.put("edge " + look, spot, turn, .5)
            dress.things["edge " + look][-1] += [round(length / how.get("bay", 3.), 5), 1, 1]
            ends = spot + np.outer([-length / 2, length / 2], axis)
            y = float(dress.land.height(*spot))
            book["walls"].append([round(float(t), 3) for t in (*ends.ravel(), y + style["high"], y - .5)])
    path.write_text(json.dumps(book, ensure_ascii=False, separators=(",", ":")) + "\n")


def plant(dress, sheet, rules, rows, *, walks=()):
    """Fill missing crowns and hedges along the bays. Keep gates and footpaths usable.

    Sort by street, and keep random trunk turns local to this operation.
    No existing tree moves. Turns of a clipped hedge follow the wall.
    """
    from tools.finish.land import CODE

    crown, low = rules["tree"], rules["plants"]
    old = dress.dice
    dress.dice = np.random.default_rng(725)
    counts = Counter()
    paths = STRtree([LineString(line) for line in walks if len(line) >= 2])
    seen = STRtree([Point(x, z) for x, _, z, *_ in dress.trunks])
    grown = []
    L = dress.land

    def safe(spot, room):
        x, z = spot
        if not dress.clear(x, z, room) or len(paths.query(Point(spot), "dwithin", room)):
            return False
        return int(L.at(x, z)) in [CODE[k] for k in ("pavement", "grass", "ground")]

    try:
        for row in sorted(rows, key=lambda r: (r["street"], r["id"])):
            axis, out, at = row["axis"], row["out"], row["at"]
            for sign in ([-1, 1] if len(row["gates"]) == 2 else [1]):
                for c, length in sorted(row["bays"], key=lambda r: abs(r[0] - .25 * row["span"] * sign)):
                    if c * sign < 0 and len(row["gates"]) == 2:
                        continue
                    if length < 1.65 or any(abs(c - x) < w / 2 + .95 for x, w in zip(row["gates"], row["widths"])):
                        continue
                    spot = at + c * axis + 1.08 * out
                    if len(seen.query(Point(spot), "dwithin", crown["apart"])) or any(
                            math.dist(spot, q) < crown["apart"] for q in grown):
                        counts["existing"] += 1
                        break
                    if not safe(spot, .9) or L.off(L.off_road, *spot) < .9:
                        continue
                    dress.grown(sheet, crown["kind"], *spot, crown["size"])
                    dress.put("pit", spot, row["turn"], .68)
                    grown.append(spot)
                    counts["crowns"] += 1
                    break
            for c, length in row["bays"]:
                n = int((length - rules["post"]) / low["step"])
                for k in range(n):
                    spot = at + (c + low["step"] * (k + .5 - n / 2)) * axis + .42 * out
                    if not safe(spot, .36):
                        continue
                    dress.tree(low["kind"], *spot, low["size"])
                    dress.plants[low["kind"]][-1][3] = row["turn"]
                    counts["hedges"] += 1
    finally:
        dress.dice = old
    return dict(counts)

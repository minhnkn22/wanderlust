"""The way by car between two points of a built town: python3 -m tools.streets.ways TOWN LON,LAT LON,LAT [--out ROUTE.json]

Goes there and back over the lanes that traffic takes, by time, and says how long and along which streets. ROUTE.json has both lines as [lon, lat], for strip.py. A way that is missing is an error: better here than when somebody
stands at the end of it.
"""
import argparse
import heapq
import json
import math
from pathlib import Path


def ways(town, a, b):
    plan, net = (json.loads((Path(town) / name).read_text()) for name in ("town.json", "network.json"))
    lanes = net["lanes"]
    east, south = 111320 * math.cos(math.radians(plan["latitude"])), -110920
    points = [[(p[i], p[i + 2]) for i in range(0, len(p), 3)] for p in (lane["points"] for lane in lanes)]
    long = [sum(map(math.dist, p, p[1:])) for p in points]
    cars = [i for i, lane in enumerate(lanes) if "car" in lane["who"]]

    def close(at):
        spot = ((at[0] - plan["longitude"]) * east, (at[1] - plan["latitude"]) * south)
        found = sorted((min(math.dist(spot, p) for p in points[i]), i) for i in cars if lanes[i].get("name"))
        return [i for far, i in found[:4] if far < 60]

    def go(start, end):
        cost, back, wait = {i: 0.0 for i in start}, {}, [(0.0, i) for i in start]
        while wait:
            now, i = heapq.heappop(wait)
            if now > cost[i]: continue
            if i in end:
                way = [i]
                while way[-1] in back: way.append(back[way[-1]])
                return way[::-1]
            for j in lanes[i]["next"]:
                if "car" not in lanes[j]["who"]: continue
                # Nobody takes an alley to save a second.
                then = now + long[j] / max(lanes[j]["speed"], 3.0) * (3 if lanes[j]["kind"] == "service" else 1)
                if then < cost.get(j, math.inf):
                    cost[j], back[j] = then, i
                    heapq.heappush(wait, (then, j))
        return []

    out = []
    for start, end in ((close(a), close(b)), (close(b), close(a))):
        way = go(start, set(end))
        if not way: raise SystemExit("No way by car from one to the other")
        names = []
        for i in way:
            name = lanes[i].get("name")
            if name and long[i] > 25 and (not names or names[-1] != name): names.append(name)
        line = [[round(plan["longitude"] + x / east, 7), round(plan["latitude"] + z / south, 7)] for i in way for x, z in points[i]]
        out.append({"metres": round(sum(long[i] for i in way)), "streets": names, "line": line})
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("town"); parser.add_argument("a"); parser.add_argument("b"); parser.add_argument("--out", type=Path)
    # A longitude west of Greenwich begins with a minus, which would pass for an option.
    args = parser.parse_args([w if not w[:1] == "-" or w.startswith("--") else " " + w for w in __import__("sys").argv[1:]])
    found = ways(args.town, *([float(v) for v in w.split(",")] for w in (args.a, args.b)))
    for one in found: print(one["metres"], "m:", ", ".join(one["streets"]))
    if args.out: args.out.write_text(json.dumps([one["line"] for one in found]) + "\n")

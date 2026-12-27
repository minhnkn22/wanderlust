"""The way by car between two points of a built town: python3 -m tools.streets.ways TOWN LON,LAT LON,LAT [--out ROUTE.json]

Goes there and back over the lanes that traffic takes, by time, and says how long and along which streets. ROUTE.json has both lines as [lon, lat], for strip.py. A way that is missing is an error: better here than when somebody
stands at the end of it.
"""
import argparse
import heapq
import json
import math
from pathlib import Path

from shapely import LineString, Point
from shapely.ops import substring
from .town import Plane


def ways(town, a, b):
    plan, net = (json.loads((Path(town) / name).read_text()) for name in ("town.json", "network.json"))
    lanes = net["lanes"]
    plane = Plane(plan["latitude"], plan["longitude"])
    points = [[(p[i], p[i + 2]) for i in range(0, len(p), 3)] for p in (lane["points"] for lane in lanes)]
    long = [sum(map(math.dist, p, p[1:])) for p in points]
    cars = {i: LineString(points[i]) for i, lane in enumerate(lanes) if "car" in lane["who"] and "junction" not in lane}

    def close(at):
        spot = Point(plane.metres(*at))
        found = sorted((line.distance(spot), i) for i, line in cars.items())
        return {i: cars[i].project(spot) for far, i in found[:4] if far < 60}

    def seconds(i, length):
        # Nobody takes an alley to save a second.
        return length / max(lanes[i]["speed"], 3.0) * (3 if lanes[i]["kind"] == "service" else 1)

    def go(start, end):
        # The queue holds arrival times at lane ends. A destination partway along a lane may be reached
        # before its end, or only after coming round again if it lies behind the start.
        cost = {i: seconds(i, long[i] - at) for i, at in start.items()}
        wait, back = [(t, i) for i, t in cost.items()], {}
        heapq.heapify(wait)
        best, last, final = math.inf, None, None
        for i, at in start.items():
            if i in end and end[i] > at and seconds(i, end[i] - at) < best:
                best, final = seconds(i, end[i] - at), i
        while wait:
            now, i = heapq.heappop(wait)
            if now >= best: break
            if now > cost[i]: continue
            for j in lanes[i]["next"]:
                if "car" not in lanes[j]["who"]: continue
                if j in end and now + seconds(j, end[j]) < best:
                    best, last, final = now + seconds(j, end[j]), i, j
                then = now + seconds(j, long[j])
                if then < cost.get(j, math.inf):
                    cost[j], back[j] = then, i
                    heapq.heappush(wait, (then, j))
        if final is None: raise SystemExit("No way by car from one to the other")
        way = [final]
        while last is not None:
            way.append(last)
            last = back.get(last)
        return way[::-1]

    out = []
    first, second = close(a), close(b)
    for start, end in ((first, second), (second, first)):
        way = go(start, end)
        names, line, metres = [], [], 0.0
        for k, i in enumerate(way):
            name = lanes[i].get("name")
            if name and long[i] > 25 and (not names or names[-1] != name): names.append(name)
            lo = start[i] if k == 0 else 0.0
            hi = end[i] if k == len(way) - 1 else long[i]
            metres += hi - lo
            part = substring(cars[i], lo, hi).coords if k in (0, len(way) - 1) else points[i]
            line.extend([round(plane.lon + x / plane.east, 7), round(plane.lat - z / plane.north, 7)] for x, z in part)
        out.append({"metres": round(metres), "streets": names, "line": line})
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("town"); parser.add_argument("a"); parser.add_argument("b"); parser.add_argument("--out", type=Path)
    # A longitude west of Greenwich begins with a minus, which would pass for an option.
    args = parser.parse_args([w if not w[:1] == "-" or w.startswith("--") else " " + w for w in __import__("sys").argv[1:]])
    found = ways(args.town, *([float(v) for v in w.split(",")] for w in (args.a, args.b)))
    for one in found: print(one["metres"], "m:", ", ".join(one["streets"]))
    if args.out: args.out.write_text(json.dumps([one["line"] for one in found]) + "\n")

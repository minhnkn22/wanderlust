"""Fit the small planting study in green.json to the town's own ground.

Apply last so that a photograph of a few square metres cannot move an
avenue of trees. The only substitutions are beach palms inside the window
and ornamental balls on the photographed lawn. Dimensions and uncertainty
are recorded in research/lawn_beach.json.
"""
import math

from shapely.geometry import Point, Polygon


def positions(rule, lots=None):
    """x,z,turn,size. Omit the dice to get the design heights of the clumps."""
    yield from (("coconut_young", *spot) for spot in rule["palms"])
    for bed in rule["beds"]:
        if bed["count"] < 2:
            raise ValueError("A bed needs two end stations")
        for i in range(bed["count"]):
            t = i/(bed["count"] - 1)
            x, z = [(1-t)*a + t*b for a, b in zip(bed["start"], bed["end"])]
            a, b = bed["size"]
            turn, scale = (None, 1.) if lots is None else lots(x, z, "canna").uniform([0., .97], [2*math.pi, 1.03])
            yield "canna", x, z, turn, scale*((1-t)*a+t*b)


def place(rows, rule, lots, ground):
    """Use the same terrain sample for the visual root and its solid."""
    sand, lawn = Polygon(rule["open"]), Polygon(rule["lawn"])
    if not sand.is_valid or not lawn.is_valid:
        raise ValueError("Invalid lawn or beach footprint")
    made = {}
    for kind, x, z, turn, size in positions(rule, lots):
        finish, y = ground(x, z)
        if kind == "coconut_young" and (finish != "sand" or not sand.covers(Point(x, z))):
            raise ValueError("The shore moved under a palm")
        if kind == "canna" and finish not in ("sand", "grass", "ground"):
            raise ValueError("The lawn moved under a clump")
        made.setdefault(kind, []).append((x, y, z, turn, size))
    for kind, patch in [("coconut", sand), ("ball", lawn)]:
        if kind in rows:
            rows[kind] = [p for p in rows[kind] if not patch.covers(Point(p[0], p[2]))]
    for kind, fresh in made.items():
        stations = {(round(p[0], 3), round(p[2], 3)) for p in fresh}
        old = [p for p in rows.get(kind, []) if (round(p[0], 3), round(p[2], 3)) not in stations]
        rows[kind] = old + fresh

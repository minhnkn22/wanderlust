"""Shops, offices and halls of the town as what they are: one block on its outline of the map, with straight walls and one flat roof as high as the laser found it. massing.py cuts such a house into dozens of boxes two metres wide, and no window fits on those.

    from blocks import blocks
    houses["houses"] = blocks(houses["houses"], outlines, streets, ground)

Which: what the map calls a shop, an office, a hall or a school, and any house of more than LARGE square metres that homes.py did not draw, if most of its roof (SHARE) lies within a metre of one height. A large one of which the map tells no use, wall to wall with a shop or an office, is taken for a part of that. Everything else stays as it is.
Measured are outline, height and ground. Inferred is which walls look at a street: those with nothing between them and the middle of one within REACH. What stands along the walls is invented by rule: styles.py, "blocks".
"""
import numpy as np
import shapely
from shapely.geometry import LineString, Point
from shapely.geometry.polygon import orient

USES = ("commercial", "retail", "industrial", "office", "school", "college", "university", "warehouse", "public", "hotel", "civic")
LARGE, LEVEL, SHARE, SHARE_LARGE, REACH = 900.0, 1.0, 0.7, 0.55, 34.0
name = lambda i: i.split("/")[0] + "/" + i.split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop")


def level(one):
    """(how high most of the roof lies, which share of it lies within LEVEL of that)."""
    area = np.array([(p["box"][2] - p["box"][0]) * (p["box"][3] - p["box"][1]) for p in one["parts"]])
    high = np.array([p["eave"] + p["rise"] / 2 for p in one["parts"]])
    order = np.argsort(high)
    middle = high[order][np.searchsorted(np.cumsum(area[order]), area.sum() / 2)]
    return float(middle), float(area[abs(high - middle) < LEVEL].sum() / area.sum())


def fronts(ring, streets, others, own):
    """The walls of a ring that look at a street: [[x, z, x, z], ...]."""
    out = []
    for a, b in zip(ring, ring[1:]):
        a, b = np.array(a), np.array(b)
        long = float(np.hypot(*(b - a)))
        if long < 2: continue
        n, middle = np.array([-(b - a)[1], (b - a)[0]]) / long, (a + b) / 2
        sight = LineString([middle + n * 0.4, middle + n * REACH])
        met = [s.intersection(sight) for s in streets[0].geometries[streets[0].query(sight, "intersects")]]
        if not met: continue
        far = min(m.distance(Point(middle)) for m in met)
        sight = LineString([middle + n * 0.4, middle + n * far])
        if any(k not in own for k in others.query(sight, "intersects")): continue
        out.append([round(float(v), 2) for v in (*a, *b)])
    return out


def blocks(houses, outlines, streets, ground, least=80.0):
    """`outlines`: {"way/12": shape}, `streets`: lines, `ground(x, z)`: metres. The houses again, those that fit as blocks."""
    by = {name(i): s for i, s in outlines.items()}
    shapes = [by.get(name(h["id"])) for h in houses]
    tree, lines = shapely.STRtree([s if s is not None else Point() for s in shapes]), [shapely.STRtree(streets)]
    out, seen = [], set()
    for k, h in enumerate(houses):
        shape = shapes[k]
        if h.get("use") not in USES and (shape is None or shape.area < LARGE): out.append(h); continue
        if shape is None or shape.geom_type != "Polygon" or shape.area < least: out.append(h); continue
        high, share = level(h)
        if share < (SHARE if shape.area < LARGE else SHARE_LARGE) or high < 1.8 or name(h["id"]) in seen: out.append(h); continue
        seen.add(name(h["id"]))
        shape = orient(shape.simplify(0.15), -1.0)
        ring = [[round(float(v), 2) for v in p] for p in shape.exterior.coords]
        middles = np.array([(np.array(a) + b) / 2 for a, b in zip(ring, ring[1:])])
        steps = np.array([[(b[0] - a[0]), (b[1] - a[1])] for a, b in zip(ring, ring[1:])])
        n = np.stack([-steps[:, 1], steps[:, 0]], -1) / np.maximum(np.hypot(*steps.T), 1e-6)[:, None]
        lies = np.asarray(ground(*(middles + n * 0.6).T), float)
        # The floor lies as high as the street before it, or as most of the ground around.
        base = float(np.average(lies, weights=np.hypot(*steps.T)))
        looks = fronts(ring, lines, tree, {k})
        roof = h.get("base", base) + high
        at_street = [y for y, a, b in zip(lies, ring, ring[1:]) if [a[0], a[1], b[0], b[1]] in looks]
        if at_street: base = float(np.mean(at_street))
        use = h.get("use")
        if use in (None, "yes"): use = next((houses[k]["use"] for k in tree.query(shape, "dwithin", distance=2.0) if houses[k].get("use") in USES), use)
        out.append({**{key: h[key] for key in ("id", "home", "at", "roof", "deck") if key in h}, "use": use, "yaw": 0.0, "base": round(base, 2), "deep": round(max(0.0, base - float(lies.min())), 2), "high": round(max(roof - base, 2.6), 2),
                    "ring": ring[:-1], "holes": [[[round(float(v), 2) for v in p] for p in r.coords[:-1]] for r in shape.interiors], "soil": [round(max(0.0, float(y) - base), 2) for y in lies], "fronts": looks})
    return out

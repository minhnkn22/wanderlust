"""Map and dress Monterey frontage in the same format as West Cliff Drive.

Run after baySurvey.py. See lab/bayHouses.md for references and omissions.
"""

import json
import math
from collections import Counter

from shapely.geometry import Point, Polygon, LineString
from shapely.strtree import STRtree

from baySurvey import TILES, parts, metres, OUT
from townLots import outer_ring

# These buildings already have their own landmark models at survey coordinates.
RESERVED = [
    (965, -4872),
    (924, -4909),
    (918, -4925),
    (897, -4888),
    (956, -4830),
    (936, -4817),
    (1027, -4724),
    (1070, -4663),
    (1113, -4687),
    (1049, -4653),
    (1046, -4756),
    (1016, -4703),
    (-1904, -6577),
    (-1891, -6579),
    (-1885, -6576),
]
# Each recipe feeds the same frontage planner. Only colors, tenant hints
# and architecture that differ by district or building go into the pack.
PROFILES = {
    "ruin": dict(remnant=True, families=["court"], trade=0, upper=0),
    "motel": dict(
        alcove="court", families=["court", "board", "tile"], upper=0.51, trade=0.07
    ),
    "main": dict(
        alcove="arcade",
        families=["court", "tile", "sash"],
        upper=0.74,
        trade=0.92,
        studio=0.09,
    ),
    "works": dict(
        alcove="deck",
        families=["steel", "steel", "board", "court"],
        upper=0.8,
        trade=0.94,
        studio=0.06,
        works=True,
        paints=[
            "#993a28",
            "#754c37",
            "#758589",
            "#974c39",
            "#537c74",
            "#b1aaa2",
            "#b48252",
            "#94352b",
        ],
    ),
    "timber": dict(
        alcove="bay",
        families=["board", "board", "sash", "board", "tile"],
        upper=0.63,
        trade=0,
    ),
    "cottage": dict(
        alcove="bay", families=["board", "board", "sash"], upper=0.22, trade=0
    ),
    "restaurant": dict(
        tenant="Marina",
        pier=True,
        alcove="deck",
        families=["board"],
        upper=0,
        trade=1,
        paints=["#637767"],
    ),
    "gable": dict(
        alcove="bay",
        families=["board"],
        upper=1,
        trade=0,
        paints=["#f6da93"],
        pitch=2.53,
        ridge="#595552",
        trim="#ffffec",
    ),
    "green": dict(
        alcove="bay",
        families=["board"],
        upper=1,
        trade=0,
        paints=["#fff5e7"],
        pitch=2.33,
        ridge="#944937",
        trim="#355746",
    ),
}
HOTELS = [((266, -5149), "green"), ((-288, -5532), "gable"), ((-275, -5512), "gable")]
DINING = [(1093, -4721), (-404, -5695)]
OUTLETS = {
    "cafe",
    "restaurant",
    "shop",
    "fast_food",
    "clothing_store",
    "alcohol_shop",
    "bar",
    "bakery",
}


def collect(road):
    roofs, outlets = [], []
    for t in TILES:
        for g, p in parts(t, "poi"):
            if p.get("class") in OUTLETS:
                outlets.append(Point(metres(g.centroid.coords[0])))
        for g, p in parts(t, "building"):
            if (
                g.geom_type != "Polygon"
                or p.get("hide_3d")
                or p.get("render_min_height")
            ):
                continue
            b = Polygon(list(map(metres, g.exterior.coords)))
            if not b.is_valid or b.area < 37 or b.area > 8500:
                continue
            gap = b.distance(road)
            if gap > 115:
                continue
            c = b.centroid
            if any(math.hypot(c.x - x, c.y - z) < 3 for x, z in RESERVED):
                continue
            if math.hypot(c.x + 1904, c.y + 6577) < 25:
                continue
            d = road.project(c)
            if d < 212 or (d > 9350 and gap > 81):
                continue
            roofs.append((b, d, p.get("render_height", 5)))
    return roofs, STRtree(outlets)


def compile_lots(road):
    roofs, outlets = collect(road)
    # The two sidewalks and street stay open even in tight downtown blocks.
    sidewalk = road.buffer(9.55)
    index = STRtree([q[0] for q in roofs])
    used = set()
    lots = []
    for i in sorted(
        range(len(roofs)), key=lambda k: (-roofs[k][0].area, roofs[k][0].bounds)
    ):
        b, d, h = roofs[i]
        if any(
            j in used and b.intersection(roofs[j][0]).area > 0.05
            for j in index.query(b)
        ):
            continue
        a = b
        if b.intersects(sidewalk):
            a = b.difference(sidewalk).simplify(0.15)
            if a.geom_type != "Polygon" or a.area < max(37, b.area * 0.66):
                continue
        shape = outer_ring(a)
        if shape is None or shape.distance(road) < 9.04:
            continue
        c = b.centroid
        cls = (
            "motel"
            if d < 2430
            else (
                "main"
                if d < 4940
                else "works" if d < 6270 else "timber" if d < 8420 else "cottage"
            )
        )
        if len(outlets.query(b, predicate="intersects")) and cls in ("motel", "timber"):
            cls = "main"
        special = next((key for q, key in HOTELS if Point(*q).distance(c) < 3), None)
        if special:
            cls = special
        if any(Point(*q).distance(c) < 3 for q in DINING):
            cls = "restaurant"
        x, z = round(shape.centroid.x, 2), round(shape.centroid.y, 2)
        ring = [
            [round(u - x, 2), round(v - z, 2)]
            for u, v in list(shape.exterior.coords)[:-1]
        ]
        used.add(i)
        row = dict(
            id=f"mb-{round(100*x)}-{round(100*z)}",
            x=x,
            z=z,
            ring=ring,
            extent=math.ceil(max(math.hypot(*v) for v in ring)),
            profile=cls,
        )
        # Height 5 is OpenMapTiles' fallback when no height is recorded.
        if h != 5 and 2.9 <= h <= 50:
            row["height"] = h
        if cls in ("green", "gable"):
            row.update(height=6.76, veranda=True)
        if cls == "restaurant":
            row["height"] = max(h, 4.4)
        elif cls == "works" and h == 5 and b.area > 200:
            row["height"] = 7.93
        lots.append(row)
    # These POIs are points only. Represent the surviving foundations with
    # short fragments parallel to the works, not full-height buildings.
    for x, z, length in [
        (1189, -4371, 14),
        (1242, -4456, 19),
        (1282, -4449, 13),
        (1298, -4396, 13),
    ]:
        ang = 0.599
        ring = [
            [
                round(u * math.cos(ang) + v * math.sin(ang), 2),
                round(-u * math.sin(ang) + v * math.cos(ang), 2),
            ]
            for u, v in [
                (-0.47, -length / 2),
                (-0.47, length / 2),
                (0.47, length / 2),
                (0.47, -length / 2),
            ]
        ]
        wall = Polygon([(x + a, z + b) for a, b in ring])
        assert wall.distance(road) > 12 and not any(
            wall.intersects(Polygon([(r["x"] + a, r["z"] + b) for a, b in r["ring"]]))
            for r in lots
        )
        lots.append(
            dict(
                id=f"ruin-{x}-{z}",
                x=x,
                z=z,
                ring=ring,
                extent=math.ceil(length / 2 + 1),
                profile="ruin",
                height=2.9,
            )
        )
    assert len(lots) == len({row["id"] for row in lots})
    return sorted(lots, key=lambda r: (r["x"], r["z"]))


if __name__ == "__main__":
    road = LineString(json.loads((OUT / "bayRoad.json").read_text())["road"])
    station = json.loads((OUT / "bayStops.json").read_text())["station"]
    lots = compile_lots(road)
    print(len(lots), Counter(r["profile"] for r in lots))
    print([r["id"] for r in lots if r.get("veranda") or r["profile"] == "restaurant"])
    data = dict(
        version=1,
        id="monterey",
        s=station,
        town="monterey",
        style=PROFILES["timber"],
        profiles=PROFILES,
        yards=[[1213, -4413, 24, 38], [1167, -4403, 14, 23]],
        lots=lots,
    )
    (OUT / "bayHouses.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")

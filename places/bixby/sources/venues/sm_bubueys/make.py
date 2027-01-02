"""Bubuey's out of plan.json: python3 sources/venues/sm_bubueys/make.py [step ...], from places/bixby.

  rooms    the café's two rooms and all furniture, by Atum World's tools/interior, into game/data/story/sm_bubueys/room.* and yard.*
  scans    the six scanned surfaces, made smaller, into game/assets/story/sm_bubueys/scans
  plants   palm, small tree, bush and climber, grown from plants.json. LEAVES names the folder of scanned leaves
  grime    joints, cracks, stains and streaks of our own making, as ground.jpg and wall.jpg
  mural    the line drawings on the hall's wall, our own, into mural.png
  place    place.json for story/places/sm_bubueys.gd, and story/places/sm_bubueys.tscn with Solids and Anchors in the town's frame
  lane     what stands and grows along the lane before the café, by street.py beside this, into lane.*, link.png and lot.jpg. LEAVES as for plants
  board    the menu on the board behind the counter, menu.json alone; place does it too

Without a step it does rooms, mural and place. ATUM names a checkout of Atum World that has tools/interior/cafe.py (branch feat/court until it is
on main and pinned here): ATUM=~/Wanderlust-native/work/fable-engine. Needs numpy and Pillow.
"""
import json
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[2]
DATA = PLACE / "game/data/story/sm_bubueys"
SCENE = PLACE / "game/story/places/sm_bubueys.tscn"
plan = json.loads((HERE / "plan.json").read_text())
R, C, T, Y, S = plan["rooms"], plan["counter"], plan["tables"], plan["yard"], plan["shed"]

AX, AZ = plan["frame"]["along"]
OX, OZ = plan["frame"]["origin"]
YAW = math.atan2(-AZ, AX)          # a node turned by this has its X along the court


def town(p):
    """Court metres to the town's: x east, y up, z south."""
    x, y, z = p
    return [round(OX + x * AX - z * AZ, 3), round(y, 3), round(OZ + x * AZ + z * AX, 3)]


def court(p):
    """The town's metres (x east, z south) to the court's."""
    dx, dz = p[0] - OX, p[1] - OZ
    return [round(dx * AX + dz * AZ, 2), round(-dx * AZ + dz * AX, 2)]


# Neighbours that one sees from the court, the yard and the bay, by their ways in map/map.osm, and what each is taken for (I: a school of low
# pavilions across the street, a tall shed of sheet behind the café's. V: every window and door on them).
NEIGHBOURS = {"way/425580353": "school", "way/428783945": "school", "way/428783946": "school", "way/425580423": "shed", "way/425580453": "shed"}


def neighbours():
    """The walls of those neighbours that face the place, in court metres: [x0, z0, x1, z1], with the building's height and kind."""
    import xml.etree.ElementTree as ET
    root = ET.parse(HERE / "map/map.osm").getroot()
    nodes = {n.get("id"): (float(n.get("lon")), float(n.get("lat"))) for n in root.iter("node")}
    town_ = json.loads((PLACE / "game/data/story/sm_berkeley/town.json").read_text())
    lat0, lon0 = town_["latitude"], town_["longitude"]
    heights = {b["id"]: b["height"] for b in json.loads((PLACE / "game/data/story/sm_berkeley/buildings.json").read_text())}
    eye = (4.0, 6.0)
    out = []
    for way in root.iter("way"):
        key = "way/" + way.get("id")
        if key not in NEIGHBOURS or key not in heights: continue
        ring = [nodes[n.get("ref")] for n in way.iter("nd")]
        ring = [court(((lon - lon0) * 111320 * math.cos(math.radians(lat0)), -(lat - lat0) * 110950)) for lon, lat in ring]
        area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ring, ring[1:]))
        walls = []
        for a, b in zip(ring, ring[1:]):
            long = math.hypot(b[0] - a[0], b[1] - a[1])
            if long < 2.5: continue
            # The side that looks out, and whether the place lies on it.
            n = ((b[1] - a[1]) / long, -(b[0] - a[0]) / long)
            if area < 0: n = (-n[0], -n[1])
            if (eye[0] - (a[0] + b[0]) / 2) * n[0] + (eye[1] - (a[1] + b[1]) / 2) * n[1] > 3.0: walls.append([*a, *b])
        out.append(dict(id=key, kind=NEIGHBOURS[key], height=heights[key], walls=walls))
    return out


# ---------- rooms and furniture ----------

FINISHES = {
    "wall.paint": {"class": "emulsion", "base_rgb": [236, 233, 224]},
    "accent.floor": {"class": "emulsion", "base_rgb": [112, 110, 104]},
    "accent.void": {"class": "emulsion", "base_rgb": [255, 0, 255]},
    "joinery.white": {"class": "lacquer", "base_rgb": [238, 236, 228]},
    "timber.frame": {"class": "timber", "base_rgb": [176, 134, 92]},
    "accent.cool": {"class": "ceramic", "base_rgb": [58, 104, 112]},
    "accent.pot": {"class": "ceramic", "base_rgb": [104, 116, 86]},
    "accent.teal": {"class": "ceramic", "base_rgb": [30, 92, 104]},
    "accent.deep": {"class": "ceramic", "base_rgb": [22, 68, 84]},
    "accent.top": {"class": "timber", "base_rgb": [128, 92, 60]},
    "accent.kraft": {"class": "canvas", "base_rgb": [178, 144, 102]},
    "accent.wicker": {"class": "canvas", "base_rgb": [190, 154, 104]},
    "accent.warm": {"class": "ceramic", "base_rgb": [196, 62, 70]},
    "stone.counter": {"class": "honed_tile", "base_rgb": [78, 72, 66]},
    "textile.seat": {"class": "canvas", "base_rgb": [58, 60, 52]},
    "textile.sand": {"class": "canvas", "base_rgb": [206, 190, 160]},
}


def room():
    (sx0, sz0), (sx1, sz1) = R["shop"]
    (bx0, bz0), (bx1, bz1) = R["board"]
    front = sx0
    openings = [
        dict(id="entrance", kind="arch", wall_axis="x", wall_coord=front, center=R["door"]["z"], width=R["door"]["width"], from_room="shop",
             height=R["door"]["height"], casing=0.09),
        dict(id="arch", kind="arch", wall_axis="z", wall_coord=sz0, center=R["arch"]["x"], width=R["arch"]["width"], from_room="shop", to_room="board",
             height=R["arch"]["height"], casing=0.09),
    ]
    for i, h in enumerate(R["hatches"]):
        openings.append(dict(id=f"hatch_{i + 1}", kind="window", style="fixed", wall_axis="x", wall_coord=front, center=h["z"], width=h["width"], from_room="shop",
                             sill=h["sill"], height=h["head"], pelmet=False))
    for i, h in enumerate(R["clerestory"]):
        openings.append(dict(id=f"high_{i + 1}", kind="window", style="fixed", wall_axis="x", wall_coord=front, center=h["z"], width=h["width"],
                             from_room="board" if h["z"] < sz0 else "shop", sill=R["clerestory_sill"], height=R["clerestory_head"], pelmet=False))
    for i, h in enumerate(R["court_windows"]):
        openings.append(dict(id=f"court_{i + 1}", kind="window", style="fixed", wall_axis="z", wall_coord=bz0, center=h["x"], width=h["width"], from_room="board",
                             sill=h["sill"], height=h["head"], pelmet=False))
    cx, c0, c1 = C["x"], C["from"], C["to"]
    mid = (c0 + c1) / 2
    wall = sx1 - R["wall"] / 2
    fixtures = [
        dict(id="counter", type="service_counter", room="shop", pos=[cx, mid], yaw_deg=270,
             params=dict(width=c1 - c0, depth=C["depth"], slab=0.09, returns=C["returns"], handmade=1.0, tile=0.175, tile_height=0.175),
             finishes={"tiles": "accent.teal", "tiles_b": "accent.deep", "top": "accent.top"}),
        dict(id="menu", type="menu_board", room="shop", pos=[wall - 0.02, mid - 0.2], yaw_deg=270, params=dict(width=3.2, height=0.8, bottom=1.78)),
        dict(id="back_shelf", type="bracket_shelf", room="shop", pos=[wall - 0.01, c0 + 0.3], yaw_deg=270, params=dict(width=1.5, bottom=1.25, boards=2)),
        dict(id="back_bench", type="low_cabinet", room="shop", pos=[wall - 0.3, mid - 0.2], yaw_deg=270, params=dict(width=3.2)),
        dict(id="side_shelf", type="bracket_shelf", room="shop", pos=[3.2, sz1 - R["wall"] / 2 - 0.01], yaw_deg=180, params=dict(width=2.6, bottom=1.0, boards=3, rise=0.38)),
        dict(id="wall_shelf", type="bracket_shelf", room="shop", pos=[3.9, sz0 + R["wall"] / 2 + 0.01], yaw_deg=0, params=dict(width=1.6, bottom=1.2, boards=3, rise=0.36)),
        dict(id="goods", type="bookshelf", room="shop", pos=[5.9, sz0 + R["wall"] / 2 + 0.17], yaw_deg=0),
        dict(id="board_red", type="longboard", room="shop", pos=[sx0 + R["wall"] / 2 + 0.3, 8.3], yaw_deg=270),
        dict(id="shop_table", type="dining_table", style="four_leg", room="shop", pos=[2.3, 13.3], yaw_deg=90, params=dict(length=1.7, width=0.8, corner=0.01),
             finishes={"top": "timber.frame", "legs": "timber.frame"}),
        dict(id="lamp_table", type="basket_lamp", room="shop", pos=[2.3, 13.3], params=dict(drop=0.85, diameter=0.55, height=0.36), finishes={"weave": "accent.wicker"}),
        dict(id="lamp_door", type="basket_lamp", room="shop", pos=[1.3, 9.0], params=dict(drop=0.7, diameter=0.44, height=0.3), finishes={"weave": "accent.wicker"}),
        dict(id="fan", type="wall_fan", room="shop", pos=[1.2, sz1 - R["wall"] / 2 - 0.01], yaw_deg=180, params=dict(bottom=2.25)),
        dict(id="ceiling_fan", type="ceiling_fan", room="shop", pos=[3.3, 11.4], params=dict(diameter=1.35, drop=0.4)),
        dict(id="skylight", type="skylight", room="shop", pos=[3.4, 9.3], params=dict(length=1.4, width=0.9, power=1.8)),
        dict(id="pipe", type="pipe_run", room="shop", pos=[4.45, 11.1], yaw_deg=90, params=dict(length=8.2, drop=0.2, radius=0.045)),
        dict(id="set_1", type="dining_set", style="rect_4", room="board", pos=[2.0, 4.6], yaw_deg=90),
        dict(id="set_2", type="dining_set", style="rect_4", room="board", pos=[5.4, 4.6], yaw_deg=90),
        dict(id="art_1", type="picture", style="canvas", room="board", pos=[wall - 0.01, 4.5], yaw_deg=270, params=dict(width=1.3, height=0.95, bottom=1.15)),
        dict(id="art_2", type="picture", style="framed", room="board", pos=[0.9, bz1 - R["wall"] / 2 - 0.01], yaw_deg=180, params=dict(width=0.7, height=0.9, bottom=1.2)),
        dict(id="board_hung", type="longboard", style="hung", room="board", pos=[5.0, bz1 - R["wall"] / 2 - 0.01], yaw_deg=180, params=dict(length=2.4, bottom=1.9),
             finishes={"board": "accent.sun"}),
        dict(id="lamp_1", type="pendant", style="dome", room="board", pos=[2.0, 4.6], params=dict(drop=0.8, diameter=0.4), finishes={"shade": "textile.sand"}),
        dict(id="lamp_2", type="pendant", style="dome", room="board", pos=[5.4, 4.6], params=dict(drop=0.8, diameter=0.4), finishes={"shade": "textile.sand"}),
    ]
    for i, z in enumerate([c0 + 0.9, mid, c1 - 0.9]):
        fixtures.append(dict(id=f"lamp_counter_{i + 1}", type="pendant", style="dome", room="shop", pos=[cx - 0.25, z], params=dict(drop=0.7, diameter=0.34),
                             finishes={"shade": "textile.sand"}))
    for i, (style, x, zz, r, h, role, _) in enumerate(INDOORS):
        fixtures.append(dict(id=f"pot_in_{i + 1}", type="glazed_pot", style=style, room="board" if zz < sz0 else "shop", pos=[x, zz], params=dict(radius=r, height=h), finishes={"pot": role}))
    kraft = {"bag": "accent.kraft"}
    props = [
        dict(id="case", type="pastry_case", on="counter.top", offset=[-0.85, 0, 0.06], params=dict(width=1.4)),
        dict(id="case_small", type="pastry_case", on="counter.top", offset=[1.05, 0, 0.08], params=dict(width=0.6, depth=0.4, height=0.3, tiers=1)),
        dict(id="till", type="till", on="counter.top", offset=[0.35, 0, -0.08]),
        dict(id="machine", type="espresso_machine", on="counter.top", offset=[1.95, 0, -0.06], yaw_deg=180),
        dict(id="urn_1", type="coffee_urn", on="back_shelf.shelf_1", offset=[-0.4, 0, 0]),
        dict(id="urn_2", type="coffee_urn", on="back_shelf.shelf_1", offset=[0.0, 0, 0]),
        dict(id="urn_3", type="coffee_urn", on="back_shelf.shelf_1", offset=[0.4, 0, 0], params=dict(height=0.34, radius=0.09)),
        dict(id="goods_back", type="shelf_goods", style="cups", on="back_shelf.shelf_2", params=dict(width=1.35, seed=3)),
        dict(id="goods_bench", type="shelf_goods", style="mixed", on="back_bench.top", offset=[0.2, 0, 0], params=dict(width=2.6, seed=11), finishes=kraft),
        dict(id="cup_1", type="cup", on="counter.top", offset=[-1.9, 0, 0.05], params=dict(saucer=False)),
        dict(id="cup_2", type="cup", on="shop_table.top", offset=[0.3, 0, 0.1]),
    ]
    for shelf, wide, rows in (("side_shelf", 2.4, ("mixed", "jars", "cups")), ("wall_shelf", 1.45, ("bags", "cans", "mixed"))):
        for k, style in enumerate(rows):
            props.append(dict(id=f"{shelf}_goods_{k + 1}", type="shelf_goods", style=style, on=f"{shelf}.shelf_{k + 1}", params=dict(width=wide, seed=5 + k * 7 + len(shelf)), finishes=kraft))
    return {
        "note": "Bubuey's, the two rooms. Written by make.py from plan.json: change that.",
        "shell": {"ceiling_height": R["ceiling"], "wall_thickness": R["wall"], "baseboard": {"height": 0.09, "finish": "joinery.white"}},
        "start": [1.5, R["door"]["z"]],
        "rooms": [
            {"id": "shop", "min": [sx0, sz0], "max": [sx1, sz1], "finishes": {"floor": "accent.floor"}, "lighting": {"downlights": "none"}},
            {"id": "board", "min": [bx0, bz0], "max": [bx1, bz1], "finishes": {"floor": "accent.floor"}, "lighting": {"downlights": "none"}},
        ],
        "openings": openings, "fixtures": fixtures, "props": props,
        "finishes": dict(FINISHES, **{"accent.sun": {"class": "ceramic", "base_rgb": [226, 184, 72]}, "accent.clay": {"class": "emulsion", "base_rgb": [176, 104, 70]}}),
    }


# Who sits: made by `guests` from sources/venues/sm_bubueys/guests, the point between their eyes in court metres and the way they look
# (0 is court -z). A bench is 0.44 m high and somebody's eyes are 0.78 m over it. V, as all people here.
GUESTS = [
    dict(who="f03", at=[6.72, 1.24, 0.47], turn=0, about="at the second table of the court, her back to the shed"),
    dict(who="m06", at=[7.55, 1.33, -0.77], turn=180, about="across from her, his back to the hall"),
    dict(who="f13", at=[-4.95, 1.24, 5.32], turn=0, about="alone under the first canopy"),
]
# What is parked: a folder of game/assets/cars, the middle of the car in court metres, the way it looks (0 is court -z), its paint.
CARS = [
    dict(car="vw_t1", at=[-9.7, 3.3], turn=-90, paint="#d8cfb4"),
    dict(car="wrangler_jk", at=[-17.6, -6.9], turn=180, paint="#3c4a3e"),
    dict(car="volvo_s90", at=[-16.6, 15.5], turn=112, paint="#1f4a86"),
    dict(car="volvo_s90", at=[-3.9, -27.5], turn=0, paint="#6e1a1c", plain=True),
    dict(car="defender_110", at=[-16.3, -21.4], turn=-90, paint="#23262b", plain=True),
    dict(car="defender_110", at=[-4.3, 19.3], turn=90, paint="#1e2022"),
    dict(car="wrangler_jk", at=[-4.2, 22.3], turn=90, paint="#c9cbca"),
    # Behind the fence, on the town's pavement.
    dict(car="volvo_s90", at=[-22.3, 3.0], turn=180, paint="#b9bcbf", plain=True, y=0.14),
    dict(car="defender_110", at=[-22.3, 9.4], turn=0, paint="#5a6066", plain=True, y=0.14),
    dict(car="volvo_s90", at=[-22.3, -3.6], turn=180, paint="#2c3138", plain=True, y=0.14),
    dict(car="wrangler_jk", at=[-22.3, -26.0], turn=180, paint="#8d9296", plain=True, y=0.14),
    dict(car="volvo_s90", at=[-22.3, -32.5], turn=0, paint="#d4d4d0", plain=True, y=0.14),
]

# Who is there: which of the ten of assets/people/lookout, where in court metres, which way they look (0 is court -z, a quarter turn
# to the left each 90), and what they do. V: nobody was copied from a photograph.
PEOPLE = [
    dict(who="f08", at=[6.55, 11.2], turn=90, habits={"stand": 3, "look": 2, "talk": 2}, about="Sunny, behind the counter"),
    dict(who="m09", at=[4.55, 8.85], turn=-90, habits={"stand": 3, "look": 2}, about="waits for a coffee"),
    dict(who="m04", at=[-2.8, 11.5], turn=180, habits={"talk": 3, "listen": 3, "stand": 1}, about="two who talk under the canopy"),
    dict(who="f12", at=[-2.8, 12.55], turn=0, habits={"talk": 3, "listen": 3, "stand": 1}),
    dict(who="m16", at=[8.3, 1.2], turn=200, habits={"stand": 2, "look": 2, "picture": 1}, about="with a telephone, by the shed's wall"),
    dict(who="f17", at=[17.6, 1.5], turn=75, habits={"stand": 2, "look": 2, "picture": 2}),
]

# Pots: style, x, z, radius, height, glaze, and what grows in it with its size.
POTS = [
    ("tall", -1.5, 9.0, 0.23, 0.62, "accent.pot", ("olive", 0.75)), ("tall", -1.5, 11.0, 0.23, 0.62, "accent.pot", ("olive", 0.7)), ("tall", -1.25, 8.4, 0.19, 0.5, "accent.pot", ("yucca", 0.75)),
    ("bowl", 0.75, 1.9, 0.3, 0.52, "accent.teal", ("yucca", 0.85)), ("urn", 0.8, -0.7, 0.24, 0.5, "accent.clay", ("agave", 0.9)), ("bowl", 8.5, 1.95, 0.26, 0.45, "accent.clay", ("lavender", 1.0)),
    ("tall", 11.75, 2.0, 0.22, 0.6, "accent.concrete", ("olive", 0.8)), ("drum", 12.3, 2.05, 0.18, 0.38, "accent.concrete", ("aeonium", 0.9)), ("urn", 14.3, 2.0, 0.2, 0.42, "accent.clay", ("yucca", 0.8)),
    ("bowl", 21.6, 1.9, 0.28, 0.5, "accent.teal", ("olive", 1.0)), ("bowl", -6.3, 8.7, 0.3, 0.55, "accent.sky", ("grass", 0.8)), ("tall", -6.3, 11.35, 0.2, 0.5, "accent.concrete", ("yucca", 0.65)),
    ("drum", -1.7, 3.0, 0.3, 0.5, "accent.concrete", ("olive", 0.9)), ("urn", -1.3, 4.4, 0.22, 0.48, "accent.clay", ("agave", 0.85)), ("bowl", -1.2, 6.2, 0.25, 0.4, "accent.teal", ("aeonium", 1.1)),
]
INDOORS = [("tall", 0.55, 11.3, 0.2, 0.42, "accent.clay", ("monstera", 0.8)), ("tall", 0.5, 15.0, 0.2, 0.45, "accent.pot", ("rubber", 0.9)), ("bowl", 6.85, 3.15, 0.22, 0.4, "accent.pot", ("monstera", 0.75))]


def planted():
    """Every plant: kind, where its foot is in court metres, a quarter turn or so, its size. They stand in groups of kinds that differ."""
    rows = [["palm", [Y["palm"][0], 0.0, Y["palm"][1]], 0.4, 1.0]]
    for i, (_, x, z, r, h, _, (kind, size)) in enumerate(POTS + INDOORS):
        rows.append([kind, [x, h - 0.05, z], i * 1.9, size])
    # Round the palm's foot at the mouth: what needs no water.
    rows += [["agave", [-1.75, 0.0, 1.5], 0.7, 1.1], ["grass", [-1.2, 0.0, 0.95], 2.2, 1.0], ["agave", [-0.45, 0.0, 1.15], 4.1, 0.8], ["grass", [-1.9, 0.0, 2.3], 5.0, 0.85]]
    # The boxes: at the end of the seating, against the hall, in the yard.
    end = plan["court"]["seating"]
    box = [("grass", 1.0), ("lavender", 1.1), ("agave", 0.8), ("shrub", 1.1), ("grass", 0.85)]
    rows += [[kind, [end, 0.62, -0.5 + i * 0.6], i * 2.3, size] for i, (kind, size) in enumerate(box)] + [["olive", [end, 0.62, 0.7], 1.0, 0.9]]
    rows += [[kind, [9.35 + i * 0.55, 0.55, -0.82], i * 1.7, size] for i, (kind, size) in enumerate([("lavender", 0.9), ("aeonium", 1.0), ("grass", 0.8)])]
    rows += [["shrub", [-1.4, 0.48, 14.5], 2.9, 0.8], ["grass", [-1.4, 0.48, 15.1], 0.4, 0.8]]
    # What trails: over the hall's wall behind its box and further in, down the shed's wall beyond the café.
    wall, near = plan["hall"]["wall"], S["near"]
    rows += [["jasmine", [9.5, 0.5, wall + 0.1], 0.3, 1.1], ["jasmine", [10.4, 0.5, wall + 0.1], 2.0, 0.9], ["jasmine", [23.6, 0.0, wall + 0.15], 1.1, 1.25], ["jasmine", [24.8, 0.0, wall + 0.15], 4.0, 1.0]]
    rows += [["jasmine", [20.6, 0.0, near - 0.1], 3.3, 1.1], ["jasmine", [21.7, 0.0, near - 0.1], 5.0, 0.9]]
    # Tall fan palms beyond the hall, seen down the lane.
    rows += [["palm", [-3.2, 0.0, -51.0], 1.0, 1.75], ["palm", [-4.6, 0.0, -52.2], 2.6, 1.85], ["palm", [0.8, 0.0, -56.5], 4.0, 1.7]]
    # Nothing grows through a wall of the café: seen from the room its leaves would be black scraps.
    kinds = json.loads((HERE / "plants.json").read_text())["plants"]
    x0, x1, z0, z1 = S["front"], S["cafe"], S["near"], S["far"]
    for kind, (x, _, z), _, size in rows:
        reach = kinds[kind]["reach"] * size
        if kinds[kind]["form"] == "palm": continue          # its crown is over the roofs
        inside = x0 + 0.2 < x < x1 - 0.2 and z0 + 0.2 < z < z1 - 0.2
        if inside:
            if min(x - x0 - 0.2, x1 - 0.2 - x, z - z0 - 0.2, z1 - 0.2 - z) < reach * 0.85: raise SystemExit(f"{kind} at {x}, {z} reaches out of the room")
        elif x0 - reach * 0.85 < x < x1 + reach * 0.85 and z0 - reach * 0.85 < z < z1 + reach * 0.85:
            raise SystemExit(f"{kind} at {x}, {z} reaches into the café's wall")
    return rows


def yard():
    """Everything that stands outside, in one wide room whose walls nobody sees: the game hides `accent.void` and takes no wall of it."""
    f = []
    z = T["court_z"]
    for i, x in enumerate(T["court"]):
        f.append(dict(id=f"table_{i + 1}", type="picnic_table", room="yard", pos=[x, z]))
    for i, (x, zz) in enumerate(T["yard"]):
        f.append(dict(id=f"yard_table_{i + 1}", type="picnic_table", room="yard", pos=[x, zz]))
    chairs = [(5.4, z + 0.1, 262), (9.0, z - 0.1, 95), (14.25, z, 275), (17.85, z + 0.15, 85), (-1.45, 12.55, 20), (-1.45, 14.25, 165), (-3.1, 6.0, 250)]
    for i, (x, zz, yaw) in enumerate(chairs):
        f.append(dict(id=f"chair_{i + 1}", type="director_chair", room="yard", pos=[x, zz], yaw_deg=round(yaw / 90) % 4 * 90, finishes={"cloth": "textile.seat" if i % 3 else "textile.sand"}))
    f.append(dict(id="bistro", type="coffee_table", style="slab", room="yard", pos=[-1.45, 13.4]))
    for i, (style, x, zz, r, h, role, _) in enumerate(POTS):
        f.append(dict(id=f"pot_{i + 1}", type="glazed_pot", style=style, room="yard", pos=[x, zz], params=dict(radius=r, height=h), finishes={"pot": role}))
    f.append(dict(id="planter_end", type="planter_box", room="yard", pos=[plan["court"]["seating"], 0.65], yaw_deg=90, params=dict(width=3.0, depth=0.55, height=0.7)))
    f.append(dict(id="planter_wall", type="planter_box", room="yard", pos=[9.9, -0.82], params=dict(width=1.7, depth=0.42, height=0.62)))
    f.append(dict(id="planter_yard", type="planter_box", room="yard", pos=[-1.0, 14.9], yaw_deg=90, params=dict(width=1.3, depth=0.45, height=0.55), finishes={"boards": "joinery.white"}))
    edge = Y["edge"]
    f.append(dict(id="fence_1", type="picket_fence", room="yard", pos=[edge, 5.85], yaw_deg=270, params=dict(length=6.0)))
    f.append(dict(id="fence_2", type="picket_fence", room="yard", pos=[edge, 13.4], yaw_deg=270, params=dict(length=4.4)))
    f.append(dict(id="fence_3", type="picket_fence", room="yard", pos=[-3.75, 2.75], yaw_deg=180, params=dict(length=5.6)))
    props = [dict(id=f"cup_{i + 1}", type="cup", on=f"table_{t}.{side}", offset=[0.1, 0, 0.12], params=dict(saucer=False)) for i, (t, side) in enumerate([(1, "left"), (3, "right"), (4, "left")])]
    return {
        "note": "What stands in Bubuey's court and front yard. Written by make.py from plan.json: change that.",
        "shell": {"ceiling_height": 2.8, "wall_thickness": 0.12, "ceiling_finish": "accent.void", "baseboard": {"height": 0}},
        "start": [1.0, 0.8],
        "rooms": [{"id": "yard", "min": [-24, -9], "max": [44, 26], "indoors": False, "finishes": {"floor": "accent.void", "walls": "accent.void"}, "lighting": {"downlights": "none"}}],
        "openings": [], "fixtures": f, "props": props,
        "finishes": dict(FINISHES, **{
            "accent.clay": {"class": "emulsion", "base_rgb": [176, 104, 70]}, "accent.sky": {"class": "ceramic", "base_rgb": [62, 142, 176]},
            "accent.concrete": {"class": "emulsion", "base_rgb": [176, 172, 162]},
        }),
    }


def rooms():
    sys.path.insert(0, os.path.expanduser(os.environ.get("ATUM", str(PLACE / "atum"))))
    from tools.interior import read, save
    DATA.mkdir(parents=True, exist_ok=True)
    build = PLACE / "build/sm_bubueys"
    build.mkdir(parents=True, exist_ok=True)
    for name, made in (("room", room()), ("yard", yard())):
        (build / f"{name}.plan.json").write_text(json.dumps(made, indent=1))
        # Plain colours: 22 drawn pictures of 1024 points took 7 MB to load and 117 MB on the graphics card, and showed little.
        # The room's light is baked (LIGHT=draft is quick and coarse, web is what ships): no sun comes into it, at any hour, in either renderer.
        save(read(str(build / f"{name}.plan.json")), str(DATA), name=name, light=os.environ.get("LIGHT", "web") if name == "room" else None)
        print(name, (DATA / f"{name}.glb").stat().st_size >> 10, "KB")


# ---------- the drawings on the hall's wall ----------

def mural():
    """White line drawings of our own, as with a brush on a long handle: three palms, a long wave, somebody who swims, a sun.
    Drawn at 192 px a metre and kept at 96, 22 by 4 m."""
    import numpy as np
    from PIL import Image, ImageDraw
    k, w, h = 192, 22.0, 4.0
    img = Image.new("RGBA", (int(w * k), int(h * k)), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(43)

    def line(points, width=0.032):
        """A stroke by hand: it wanders a centimetre or two, and is drawn a second time where the brush went back."""
        pts = np.array(points, dtype=float)
        # More points, so that the wander is smooth.
        t = np.linspace(0, len(pts) - 1, max(2, int(len(pts) * 4)))
        pts = np.stack([np.interp(t, np.arange(len(pts)), pts[:, 0]), np.interp(t, np.arange(len(pts)), pts[:, 1])], 1)
        drift = np.cumsum(rng.normal(0, 0.004, pts.shape), axis=0)
        drift -= np.linspace(0, 1, len(pts))[:, None] * drift[-1]
        pts += drift
        d.line([(x * k, (h - y) * k) for x, y in pts], fill=(248, 248, 244, 240), width=max(2, int(width * k * rng.uniform(0.85, 1.15))), joint="curve")

    def palm(x, top, lean=0.0):
        line([(x - 0.07, 0.15), (x - 0.05 + lean * 0.5, top * 0.5), (x - 0.02 + lean, top)])
        line([(x + 0.07, 0.15), (x + 0.08 + lean * 0.5, top * 0.5), (x + 0.05 + lean, top)])
        for a in (-155, -118, -72, -28, 18, 62):
            r = math.radians(a)
            out = [(x + lean + 0.8 * t * math.cos(r), top + 0.8 * t * math.sin(r) * 0.35 + 0.5 * math.sin(math.pi * t) * 0.6 - 0.38 * t * t) for t in [i / 10 for i in range(11)]]
            line(out)
            for t in (0.35, 0.55, 0.75, 0.95):
                px, py = out[int(t * 10)]
                line([(px, py), (px + 0.05 * math.cos(r), py - 0.2)], 0.022)

    for x, top, lean in ((1.3, 2.3, 0.1), (2.5, 3.3, -0.05), (3.6, 2.7, 0.15)):
        palm(x, top, lean)
    line([(0.5, 0.15), (4.6, 0.15)])
    # A long swell that rises to one breaking wave.
    line([(5.2 + i * 0.05, 1.1 + 0.12 * math.sin(i * 0.19) + 0.9 * math.exp(-((5.2 + i * 0.05 - 9.4) / 1.5) ** 2)) for i in range(0, 150)])
    line([(9.4 + 0.75 * math.cos(a) * (1 - a / 8.5), 1.75 + 0.55 * math.sin(a) * (1 - a / 8.5)) for a in [i * 0.2 for i in range(2, 36)]])
    line([(10.3, 1.5), (10.8, 1.75), (11.3, 1.4), (11.9, 1.62), (12.4, 1.3)], 0.026)
    line([(5.2, 0.7), (12.6, 0.7)], 0.026)
    # Somebody who swims: a head, an arm that reaches, the back, and the water that parts.
    sx = 15.2
    line([(sx + 0.16 * math.cos(a), 1.5 + 0.16 * math.sin(a)) for a in [i * 0.35 for i in range(0, 19)]])
    line([(sx + 0.2, 1.42), (sx + 0.75, 1.72), (sx + 1.3, 1.55), (sx + 1.75, 1.2)])
    line([(sx - 0.15, 1.38), (sx - 0.9, 1.42), (sx - 1.7, 1.3), (sx - 2.3, 1.36)])
    line([(sx - 1.7, 1.3), (sx - 2.2, 1.12)], 0.026)
    for row, y in enumerate((1.08, 0.82)):
        line([(sx - 2.9 + i * 0.1 + row * 0.3, y + 0.06 * math.sin(i * 0.9 + row)) for i in range(0, 52 - row * 8)], 0.026)
    # A sun with short rays.
    cx, cy = 19.6, 2.9
    line([(cx + 0.42 * math.cos(a), cy + 0.42 * math.sin(a)) for a in [i * 0.2 for i in range(0, 33)]])
    for i in range(10):
        a = i * math.tau / 10
        line([(cx + 0.58 * math.cos(a), cy + 0.58 * math.sin(a)), (cx + 0.85 * math.cos(a), cy + 0.85 * math.sin(a))], 0.026)
    line([(17.6, 0.7), (21.4, 0.7)], 0.026)
    DATA.mkdir(parents=True, exist_ok=True)
    img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    img.save(DATA / "mural.png")
    print("mural", img.size)


# ---------- the scanned surfaces ----------

def scans():
    """Six surfaces of Poly Haven (CC0), smaller than they come: colour at 1024, relief and roughness at 512.

    The pins are in scans/polyhaven.json; the pictures come back with
    `python3 atum/tools/polyhaven.py restore sources/venues/sm_bubueys/scans` and stay out of Git there."""
    from PIL import Image, ImageOps, ImageStat
    WHITE = {"white_planks_clean": 200, "painted_plaster_wall": 205}       # their mean after it, of 255
    pins = json.loads((HERE / "scans/polyhaven.json").read_text())
    out = PLACE / "game/assets/story/sm_bubueys/scans"
    rows = {}
    for name, row in pins.items():
        (out / name).mkdir(parents=True, exist_ok=True)
        for file in row["files"]:
            small = 1024 if file.endswith("_diff.jpg") else 512
            img = Image.open(HERE / "scans" / name / file).convert("RGB").resize((small, small), Image.LANCZOS)
            if small == 1024 and name in WHITE:
                # Paint that is white: the scan's own tone is cream or pink. Keep what it shows of boards, brush and dirt, a fifth of its colour.
                grey = ImageOps.grayscale(img).convert("RGB")
                img = Image.blend(grey, img, 0.2)
                mean = sum(ImageStat.Stat(img).mean) / 3
                img = img.point(lambda v: min(255, int(v * WHITE[name] / mean)))
            img.save(out / name / file, quality=84 if small == 1024 else 80)
        rows[name] = dict(title=row["title"], by=row["by"], license=row["license"], page=row["page"], metres=row["metres"], files=sorted(row["files"]))
    (out / "polyhaven.json").write_text(json.dumps(rows, indent=1) + "\n")
    print("scans", sum(p.stat().st_size for p in out.rglob("*.jpg")) >> 10, "KB")


# ---------- what grows ----------

def plants():
    """Twelve kinds by Atum World's tools/planting, some seconds a kind. LEAVES names a folder with ambientCG's Foliage001, Foliage006,
    LeafSet003, 010, 013, 019, 022 and 024 and Poly Haven's palm_tree_bark (all CC0; plants.json says which is whose)."""
    import subprocess
    from PIL import Image
    out = PLACE / "game/assets/story/sm_bubueys/plants"
    out.mkdir(parents=True, exist_ok=True)
    atum = os.path.expanduser(os.environ.get("ATUM", str(PLACE / "atum")))
    subprocess.run([sys.executable, "-m", "tools.planting.grow", str(HERE / "plants.json"), os.path.expanduser(os.environ["LEAVES"]), str(out)], cwd=atum, check=True)
    # Nobody sees these plants from a street away: the pictures for that are kept at a quarter of their points.
    for name in ("far.bin", "far_n.bin"):
        img = Image.open(out / name)
        img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(out / name, "WEBP", quality=88, exact=True)
    # Plants no higher than a table are never a hand's width from the eye: their leaves are kept at 512 points, which is 4 MB less on the card each.
    for leaf in out.glob("*.leaf.bin"):
        if leaf.name.split(".")[0] in ("palm", "olive"): continue
        img = Image.open(leaf)
        if img.width > 512: img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(leaf, "WEBP", quality=88, exact=True)
    print("plants", sum(p.stat().st_size for p in out.iterdir()) >> 10, "KB")


# ---------- wear ----------

GROUND = [-8.0, -1.2, 48.0, 18.0]        # x, z, length and width in court metres that ground.jpg covers
WALL = [16.0, 6.6]                       # metres along and up that wall.jpg covers before it comes again


def _cloud(rng, w, h, cell, octaves=4):
    """Soft noise 0 to 1: random points `cell` pixels apart, made smooth, and finer ones on top."""
    import numpy as np
    from PIL import Image
    out = np.zeros((h, w))
    gain = 1.0
    for o in range(octaves):
        c = max(2, int(cell / 2 ** o))
        small = (rng.random((h // c + 2, w // c + 2)) * 255).astype("uint8")
        out += gain * np.asarray(Image.fromarray(small).resize((w, h), Image.BICUBIC), dtype=float) / 255
        gain *= 0.5
    out -= out.min()
    return out / out.max()


def grime():
    """Wear of our own making, two pictures that darken what they lie on: ground.jpg has the joints of poured concrete, cracks,
    patches, stains and the dirt along the walls; wall.jpg has what runs down a wall, what splashes up its foot, and mended places."""
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter
    rng = np.random.default_rng(1814)
    DATA.mkdir(parents=True, exist_ok=True)

    # The ground: 40 px a metre.
    k = 40
    w, h = int(GROUND[2] * k), int(GROUND[3] * k)
    X = lambda x: (x - GROUND[0]) * k
    Z = lambda z: (z - GROUND[1]) * k
    tone = 0.9 + 0.1 * _cloud(rng, w, h, 300)
    # Each pour has a tone of its own.
    court = [plan["hall"]["wall"], S["near"]]
    slabs = [(x, x + 3.05, court[0], court[1]) for x in np.arange(-6.9, 39.0, 3.05)]
    slabs += [(x, x + 3.15, z, z + 3.3) for x in (-6.9, -3.75) for z in np.arange(S["near"], S["far"] + 1.5, 3.3)]
    for x0, x1, z0, z1 in slabs:
        tone[int(Z(z0)):int(Z(z1)), int(X(x0)):int(X(x1))] *= 0.93 + 0.09 * rng.random()
    img = Image.fromarray((tone * 255).clip(0, 255).astype("uint8"))
    d = ImageDraw.Draw(img)
    # Mended places: squares of newer or older concrete.
    for _ in range(9):
        x, z = rng.uniform(-6, 36), rng.uniform(-0.9, 2.0)
        a, b = rng.uniform(0.5, 1.6), rng.uniform(0.4, 1.1)
        d.rectangle([X(x), Z(z), X(x + a), Z(z + b)], fill=int(rng.choice([205, 214, 246, 250])))
    for _ in range(5):
        x, z = rng.uniform(-6.5, -2.5), rng.uniform(3, 14)
        d.rectangle([X(x), Z(z), X(x + rng.uniform(0.6, 1.5)), Z(z + rng.uniform(0.5, 1.2))], fill=int(rng.choice([208, 246])))
    # Stains: where a bin stood, where something was spilt, under the tables.
    stain = Image.new("L", (w, h), 0)
    sd = ImageDraw.Draw(stain)
    for _ in range(70):
        x, z, r = rng.uniform(-7, 39), rng.uniform(-1.0, 2.3), rng.uniform(0.08, 0.5)
        sd.ellipse([X(x - r), Z(z - r * rng.uniform(0.5, 1)), X(x + r), Z(z + r)], fill=int(rng.uniform(40, 120)))
    for _ in range(50):
        x, z, r = rng.uniform(-7, -0.8), rng.uniform(-1.0, 16.5), rng.uniform(0.08, 0.45)
        sd.ellipse([X(x - r), Z(z - r), X(x + r), Z(z + r)], fill=int(rng.uniform(40, 110)))
    for x in T["court"]:
        sd.ellipse([X(x - 0.9), Z(T["court_z"] - 0.5), X(x + 0.9), Z(T["court_z"] + 0.6)], fill=45)
    stain = stain.filter(ImageFilter.GaussianBlur(7))
    stain = Image.fromarray((np.asarray(stain, dtype=float) * (0.4 + 0.6 * _cloud(rng, w, h, 30))).astype("uint8"))
    img = Image.fromarray((np.asarray(img, dtype=float) * (1 - np.asarray(stain, dtype=float) / 255 * 0.45)).astype("uint8"))
    d = ImageDraw.Draw(img)
    # Joints between the pours, and the edge where the street's asphalt meets them.
    for x0, x1, z0, z1 in slabs:
        d.rectangle([X(x0), Z(z0), X(x1), Z(z1)], outline=88, width=2)
    # Cracks: they wander, fork once, and most start at a joint or a corner.
    def crack(x, z, way, long, fork=True):
        points = [(X(x), Z(z))]
        for _ in range(int(long / 0.12)):
            way += rng.normal(0, 0.35)
            x, z = x + 0.12 * math.cos(way), z + 0.12 * math.sin(way)
            points.append((X(x), Z(z)))
            if fork and rng.random() < 0.04:
                crack(x, z, way + rng.choice([-0.9, 0.9]), long * 0.4, False)
        d.line(points, fill=70, width=1)
    for _ in range(26):
        crack(rng.uniform(-6.5, 38), rng.choice([court[0] + 0.1, court[1] - 0.1, rng.uniform(-1, 2.3)]), rng.uniform(0, 6.28), rng.uniform(0.8, 4.0))
    for _ in range(12):
        crack(rng.uniform(-6.8, -0.8), rng.uniform(2.5, 16.5), rng.uniform(0, 6.28), rng.uniform(0.8, 3.5))
    # Dirt gathers along the foot of both walls and in the corners.
    a = np.asarray(img, dtype=float)
    zz = (np.arange(h)[:, None] / k + GROUND[1])
    xx = (np.arange(w)[None, :] / k + GROUND[0])
    edge = np.minimum(np.abs(zz - court[0] - 0.12), np.abs(zz - court[1])) + 0 * xx
    in_court = (xx > S["front"]) & (zz < court[1] + 0.05)
    dirt = np.where(in_court, np.exp(-edge / 0.22), 0) + np.where((xx < S["front"]) & (zz > court[1]), np.exp(-np.abs(xx - S["front"]) / 0.25), 0)
    a *= 1 - 0.38 * dirt * (0.45 + 0.55 * _cloud(rng, w, h, 50))
    Image.fromarray(a.clip(0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.6)).convert("RGB").save(DATA / "ground.jpg", quality=86)

    # A wall: 64 px a metre, 16 m long, and the same at both ends so that it can come again.
    k = 64
    w, h = int(WALL[0] * k), int(WALL[1] * k)
    base = 0.93 + 0.07 * _cloud(rng, w, h, 200)
    # What runs down: noise drawn out to streaks, stronger below what it runs from.
    thin = (rng.random((6, w // 3)) * 255).astype("uint8")
    streak = np.asarray(Image.fromarray(thin).resize((w, h), Image.BICUBIC), dtype=float) / 255
    streak = np.clip((streak - 0.62) * 3.2, 0, 1) * (0.35 + 0.65 * _cloud(rng, w, h, 120))
    up = 1 - np.arange(h)[:, None] / h                 # 0 at the top of the picture, which is 6.6 m up
    metres = up * WALL[1]
    base *= 1 - 0.17 * streak
    # What splashes up from the ground and creeps into the foot.
    foot = np.exp(-metres / 0.28) * (0.5 + 0.5 * _cloud(rng, w, h, 40)) + 0.5 * np.exp(-metres / 0.07)
    base *= 1 - 0.42 * np.clip(foot, 0, 1)
    img = Image.fromarray((base * 255).clip(0, 255).astype("uint8"))
    d = ImageDraw.Draw(img)
    # Mended places in paint of another day, a few hairline cracks, marks of things that hung there.
    for _ in range(11):
        x, y = rng.uniform(0.6, WALL[0] - 2.2), rng.uniform(0.2, 2.3)
        a_, b_ = rng.uniform(0.3, 1.5), rng.uniform(0.25, 0.9)
        patch = Image.new("L", (w, h), 0)
        ImageDraw.Draw(patch).rounded_rectangle([x * k, h - (y + b_) * k, (x + a_) * k, h - y * k], radius=5, fill=255)
        img = Image.composite(Image.new("L", (w, h), int(rng.choice([222, 232, 252]))), img, patch.filter(ImageFilter.GaussianBlur(2)).point(lambda v: int(v * 0.55)))
    d = ImageDraw.Draw(img)
    for _ in range(5):
        x, y, way = rng.uniform(0.5, WALL[0] - 0.5), rng.uniform(0.0, 2.6), rng.uniform(1.2, 1.9)
        points = [(x * k, h - y * k)]
        for _ in range(int(rng.uniform(6, 22))):
            way += rng.normal(0, 0.16)
            x, y = x + 0.07 * math.cos(way), y + 0.07 * math.sin(way)
            points.append((x * k, h - y * k))
        d.line(points, fill=150, width=1)
    a = np.asarray(img.filter(ImageFilter.GaussianBlur(0.5)), dtype=float)
    # The same at both ends.
    ramp = np.clip(np.arange(w)[None, :] / (0.6 * k), 0, 1)
    a = a * ramp + np.roll(a, w // 2, axis=1) * (1 - ramp)
    a[:, -1] = a[:, 0]
    Image.fromarray(a.clip(0, 255).astype("uint8")).convert("RGB").save(DATA / "wall.jpg", quality=86)
    print("grime", (DATA / "ground.jpg").stat().st_size >> 10, (DATA / "wall.jpg").stat().st_size >> 10, "KB")


# ---------- what the story's code reads ----------

def board():
    """The board behind the counter: what names.json picks from the café's menu, by its own names and prices, as far as they fit on it."""
    facts = {one["id"]: one for one in json.loads((HERE.parents[1] / "words/menu-facts.json").read_text())}
    row = lambda id_: [facts[id_]["name"].replace("'", "\u2019"), "%g" % (facts[id_]["price"] / 100)]  # noqa: E731
    menu = dict(
        about="What is chalked on the board behind the counter: the caf\u00e9's own names and prices, from sources/words/menu-facts.json. Dollars.",
        board=[R["shop"][1][0] - R["wall"] / 2 - 0.075, 2.18, (C["from"] + C["to"]) / 2 - 0.2], width=2.9,
        columns=[dict(title=title, rows=[row(id_) for id_ in ids]) for title, ids in json.loads((HERE / "names.json").read_text())["board"].items()])
    (DATA / "menu.json").write_text(json.dumps(menu, indent=1, ensure_ascii=False) + "\n")


def place():
    made = {name: json.loads((DATA / f"{name}.json").read_text()) for name in ("room", "yard")}
    H = plan["hall"]
    solids, overheads = [], []

    def over(name, lo, hi):
        overheads.append((name, [(lo[i] + hi[i]) / 2 for i in range(3)], [abs(hi[i] - lo[i]) for i in range(3)], False))

    def solid(name, lo, hi, door=False):
        solids.append((name, [(lo[i] + hi[i]) / 2 for i in range(3)], [abs(hi[i] - lo[i]) for i in range(3)], door))

    for name, model in made.items():
        for key, b in model["blocks"].items():
            if name == "yard" and b.get("kind") == "wall": continue
            at, size = b["at"], b["size"]
            solids.append((f"{name}_{key}", at, size, False))
    solid("hall", (H["from"], 0, H["wall"] - H["deep"]), (H["to"], H["top"], H["wall"]))
    solid("court_end", (plan["court"]["to"], 0, H["wall"]), (plan["court"]["to"] + 0.4, 6, S["near"]))
    solid("shed_rest", (S["cafe"], 0, S["near"]), (S["to"], S["eaves"], S["far"]))
    e = plan["court"]["enclosure"]
    solid("enclosure", (e[0], 0, e[2]), (e[1], e[3], S["near"]))
    solid("palm", (Y["palm"][0] - 0.25, 0, Y["palm"][1] - 0.25), (Y["palm"][0] + 0.25, 3, Y["palm"][1] + 0.25))
    solid("fence", (Y["hedge"] - 0.2, 0, -46), (Y["hedge"] + 0.2, 1.6, 26))
    lane = json.loads((DATA / "lane.json").read_text())
    for one in lane["solids"]: solid(one["name"], one["low"], one["high"])
    for i, (x, z) in enumerate(lane["poles"]): solid(f"pole_{i}", (x - 0.16, 0, z - 0.16), (x + 0.16, 4, z + 0.16))
    # The cars of the lane. The van beside the bay has none: whoever gets out there needs the room.
    for i, one in enumerate(CARS):
        if "y" in one or one["car"] == "vw_t1": continue
        (x, z), along = one["at"], abs(math.sin(math.radians(one["turn"]))) > 0.7
        a, b = (2.2, 0.95) if along else (0.95, 2.2)
        solid(f"parked_{i}", (x - a, 0, z - b), (x + a, 1.5, z + b))

    # Whatever stops a walker in the café is two metres high. Above that the walls go on for the camera, over the door and the arch as well, and there is a ceiling.
    (x0, z0), (x1, _z) = R["board"]
    between, z1, t, top = R["shop"][0][1], R["shop"][1][1], R["wall"] / 2, R["ceiling"]
    over("front_over", (x0 - t, R["door"]["height"], z0 - t), (x0 + t, S["false_front"], z1 + t))
    over("arch_over", (x0, R["arch"]["height"], between - t), (x1, top, between + t))
    over("back_over", (x1 - t, 2.0, z0 - t), (x1 + t, top, z1 + t))
    over("court_over", (x0, 2.0, z0 - t), (x1, top, z0 + t))
    over("far_over", (x0, 2.0, z1 - t), (x1, top, z1 + t))
    over("ceiling", (x0, top, z0), (x1, top + 0.1, z1))

    anchors = dict(plan["story"])
    anchors.pop("about")
    seats = []
    for name, model in made.items():
        for one in model.get("interactions", []):
            if one["kind"] == "sit" and name == "yard": seats.append(one["at"])
            if one["kind"] == "order": anchors.setdefault("order", one["at"])
    seats.sort(key=lambda p: (p[0] < 0, abs(p[0] - 3.6) + abs(p[2] - 0.47)))
    anchors["seat"] = seats[0]
    for i, at in enumerate(seats): anchors[f"seat_{i + 1}"] = at
    for i, x in enumerate(T["court"]): anchors[f"table_{i + 1}"] = [x, 0.75, T["court_z"]]

    views = [
        dict(id="berkeley", about="From Berkeley Street, the front and the yard", at=[-17.5, 1.6, 12.5], look=[-0.6, 2.0, 9.5]),
        dict(id="bay", about="From the parking bay", at=[-9.4, 1.6, 4.4], look=[-0.6, 1.9, 9.0]),
        dict(id="mouth", about="The mouth of the court", at=[-5.2, 1.6, 0.2], look=[12.0, 1.7, 0.9]),
        dict(id="seat", about="From a seat on the court", at=[3.1, 1.14, 0.47], look=[12.0, 1.6, -0.6]),
        dict(id="counter", about="At the counter", at=[2.2, 1.6, 10.6], look=[7.4, 1.45, 11.4]),
        dict(id="ref12", about="As photograph 12 of the café's gallery: over a table to the shed's wall", at=[13.6, 1.25, -0.75], look=[9.0, 1.4, 2.4], fov=52),
        dict(id="ref43", about="As photograph 43: along the hall's wall with its drawings", at=[10.6, 1.5, 1.9], look=[4.0, 1.3, -1.1], fov=58),
        dict(id="ref22", about="As photograph 22: the front over the picket fence", at=[-11.5, 1.5, 10.0], look=[-0.6, 2.3, 9.4], fov=40),
        dict(id="ref29", about="As photograph 29: the counter square on", at=[2.4, 1.55, 11.3], look=[7.4, 1.35, 11.3], fov=62),
        dict(id="leaving", about="From the driver's seat in the bay, as somebody sees the street who leaves", at=[-9.8, 1.2, 6.0], look=[-20.0, 1.3, 4.0]),
        dict(id="shelves", about="The shop from the door: shelves, fan, pipe, skylight", at=[0.6, 1.6, 9.6], look=[5.6, 1.5, 13.2], fov=70),
    ]
    out = dict(
        about="Bubuey's for story/places/sm_bubueys.gd. Written by sources/venues/sm_bubueys/make.py from plan.json: change that.",
        yaw=YAW, origin=[OX, 0.0, OZ], plan=plan, anchors=anchors, bay_yaw=YAW + math.pi * 1.5,
        views=[dict(v, at=v["at"], look=v["look"]) for v in views], plants=planted(), people=PEOPLE, guests=GUESTS, cars=CARS, neighbours=neighbours(), wear=dict(ground=GROUND, wall=WALL),
        tiles=dict(x=C["x"] - C["depth"] / 2 - 0.004, z=[C["from"], C["to"]], y=[0.1, 0.98]),
    )
    (DATA / "place.json").write_text(json.dumps(out, indent=1))

    board()

    lines = ["[gd_scene load_steps=%d format=3]\n" % (len(solids) + len(overheads) + 3), '[ext_resource type="Script" path="res://story/places/sm_bubueys.gd" id="1"]\n']
    for i, (name, at, size, door) in enumerate(solids + overheads):
        lines.append('[sub_resource type="BoxMesh" id="b%d"]\nsize = Vector3(%.3f, %.3f, %.3f)\n' % (i, *size))
    lines.append('[node name="SmBubueys" type="Node3D"]\nscript = ExtResource("1")\n')
    # The place is level and stands turned in the town, and the story takes floors that lie square to it: one over everything.
    lines.insert(2, '[sub_resource type="BoxMesh" id="floor"]\nsize = Vector3(150, 0.2, 150)\n')
    lines.append('[node name="Floors" type="Node3D" parent="."]\nvisible = false\n')
    mid = town([12.0, 0.0, 4.0])
    lines.append('[node name="ground" type="MeshInstance3D" parent="Floors"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %.3f, -0.08, %.3f)\nmesh = SubResource("floor")\n' % (mid[0], mid[2]))
    c, s = math.cos(YAW), math.sin(YAW)
    for i, (name, at, size, door) in enumerate(solids + overheads):
        group = "Solids" if i < len(solids) else "Overheads"
        if i in (0, len(solids)): lines.append('[node name="%s" type="Node3D" parent="."]\nvisible = false\n' % group)
        p = town(at)
        lines.append('[node name="%s" type="MeshInstance3D" parent="%s"]\ntransform = Transform3D(%.6f, 0, %.6f, 0, 1, 0, %.6f, 0, %.6f, %.3f, %.3f, %.3f)\nmesh = SubResource("b%d")\n'
                     % (name, group, c, s, -s, c, *p, i))
    lines.append('[node name="Anchors" type="Node3D" parent="."]\n')
    for name, at in anchors.items():
        if not isinstance(at, list): continue
        p = town(at)
        # A car in the bay looks along -Z of its anchor: at the café's front, not along the row of parked cars.
        turn = YAW + math.pi * 1.5 if name == "bay" else YAW
        c, s = math.cos(turn), math.sin(turn)
        lines.append('[node name="%s" type="Marker3D" parent="Anchors"]\ntransform = Transform3D(%.6f, 0, %.6f, 0, 1, 0, %.6f, 0, %.6f, %.3f, %.3f, %.3f)\n' % (name, c, s, -s, c, *p))
    SCENE.parent.mkdir(parents=True, exist_ok=True)
    SCENE.write_text("\n".join(lines))
    print(len(solids), "solids,", len(anchors), "anchors")


def tiles():
    """White drawings of our own on a few of the counter's tiles, as if scratched into the glaze: a wave, a fish, a sun, a palm, a shell,
    a cup, a bird, a star. One picture over the whole front, clear where nothing is drawn."""
    import numpy as np
    from PIL import Image, ImageDraw
    k = 256
    body, y0, y1 = C["to"] - C["from"], 0.1, 0.98
    rows = 5
    high, long = (y1 - y0) / rows, 0.175
    img = Image.new("RGBA", (int(body * k), int((y1 - y0) * k)), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(29)

    def stroke(cell, points, closed=False):
        cx, cy, s = cell
        pts = [((cx + x * s) * k, (y1 - y0 - (cy + y * s)) * k) for x, y in points]
        d.line(pts + pts[:1] if closed else pts, fill=(244, 244, 238, 235), width=3, joint="curve")

    circle = lambda x, y, r, a0=0.0, a1=2 * math.pi, n=14: [(x + r * math.cos(a0 + (a1 - a0) * i / n), y + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    wave = lambda c: (stroke(c, [(-0.4 + i * 0.05, 0.1 * math.sin(i * 0.8)) for i in range(17)]), stroke(c, [(-0.4 + i * 0.05, -0.25 + 0.08 * math.sin(i * 0.8 + 1)) for i in range(17)]))
    fish = lambda c: (stroke(c, circle(-0.05, 0, 0.26, n=16)[0:17:1] and [(0.25 * math.cos(t) - 0.05, 0.14 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 17)]), stroke(c, [(0.2, 0), (0.4, 0.16), (0.4, -0.16), (0.2, 0)]), stroke(c, circle(-0.18, 0.03, 0.02, n=6)))
    sun = lambda c: (stroke(c, circle(0, 0, 0.16)), [stroke(c, [(0.22 * math.cos(a), 0.22 * math.sin(a)), (0.36 * math.cos(a), 0.36 * math.sin(a))]) for a in np.linspace(0, 2 * math.pi, 9)[:-1]])
    palm = lambda c: (stroke(c, [(0.02, -0.4), (0.0, -0.1), (-0.03, 0.15)]), [stroke(c, [(-0.03, 0.15), (-0.03 + 0.2 * math.cos(a), 0.15 + 0.2 * math.sin(a) + 0.06), (-0.03 + 0.38 * math.cos(a), 0.15 + 0.3 * math.sin(a) - 0.08)]) for a in (0.2, 1.0, 2.1, 2.9, 3.6, -0.5)])
    shell = lambda c: (stroke(c, circle(0, -0.2, 0.42, 0.5, math.pi - 0.5, 10) + [(0, -0.3)], closed=True), [stroke(c, [(0, -0.3), (0.4 * math.cos(a), -0.2 + 0.4 * math.sin(a))]) for a in (1.0, 1.35, 1.8, 2.15)])
    cup = lambda c: (stroke(c, [(-0.22, 0.08), (-0.16, -0.25), (0.16, -0.25), (0.22, 0.08), (-0.22, 0.08)]), stroke(c, circle(0.28, -0.08, 0.1, -1.4, 1.4, 8)), stroke(c, [(-0.06, 0.16), (0.0, 0.26), (-0.06, 0.36)]), stroke(c, [(0.08, 0.16), (0.14, 0.26), (0.08, 0.36)]))
    bird = lambda c: (stroke(c, circle(-0.18, -0.05, 0.2, 0.3, 2.6, 8)), stroke(c, circle(0.18, -0.05, 0.2, 0.55, 2.85, 8)))
    star = lambda c: stroke(c, [(0.36 * (1 if i % 2 == 0 else 0.42) * math.sin(i * math.pi / 5), 0.36 * (1 if i % 2 == 0 else 0.42) * math.cos(i * math.pi / 5)) for i in range(10)], closed=True)
    drawn = [wave, fish, sun, palm, shell, cup, bird, star, wave, fish, sun, palm]
    taken = set()
    for n, draw in enumerate(drawn):
        while True:
            j = int(rng.integers(1, rows))
            cells = int(body / long)
            i = int(rng.integers(1, cells - 1))
            if not any(abs(i - a) < 3 and abs(j - b) < 2 for a, b in taken): break
        taken.add((i, j))
        left = -(long / 2 if j % 2 else 0) + i * long
        draw((left + long / 2, (j + 0.5) * high, min(long, high) * 0.9))
    img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    img.save(DATA / "tiles.png", optimize=True)
    print("tiles", img.size, (DATA / "tiles.png").stat().st_size >> 10, "KB")


def lane():
    """What stands and grows along the lane, by street.py beside this."""
    atum = os.path.expanduser(os.environ.get("ATUM", str(PLACE / "atum")))
    subprocess.run([sys.executable, str(HERE / "street.py"), atum, os.path.expanduser(os.environ["LEAVES"]), str(DATA)], check=True)
    subprocess.run([sys.executable, "-m", "tools.planting.grow", str(HERE / "trees.json"), os.path.expanduser(os.environ["LEAVES"]), str(DATA / "trees")], cwd=atum, check=True)


def guests():
    """Who sits at the tables, by Atum World's tools/people/seat.py from Microsoft Rocketbox (MIT), each a still mesh whose head turns.
    SOURCES names the folder with their FBX and pictures, BLENDER the program. Six seconds each."""
    atum = os.path.expanduser(os.environ.get("ATUM", str(PLACE / "atum")))
    out = PLACE / "game/assets/story/sm_bubueys/guests"
    for recipe in sorted((HERE / "guests").glob("*.json")):
        subprocess.run([sys.executable, str(Path(atum) / "tools/people/seat.py"), str(recipe), os.path.expanduser(os.environ["SOURCES"]), str(out / recipe.stem)], check=True)
    print("guests", sum(p.stat().st_size for p in out.rglob("*") if p.is_file()) >> 10, "KB")


if __name__ == "__main__":
    for step in sys.argv[1:] or ["rooms", "mural", "place"]:
        {"rooms": rooms, "mural": mural, "scans": scans, "plants": plants, "grime": grime, "tiles": tiles, "guests": guests, "lane": lane, "place": place, "board": board}[step]()

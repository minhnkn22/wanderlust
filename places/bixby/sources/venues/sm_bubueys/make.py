"""Bubuey's out of plan.json: python3 sources/venues/sm_bubueys/make.py [step ...], from places/bixby.

  rooms    the café's two rooms and all furniture, by Atum World's tools/interior, into game/data/story/sm_bubueys/room.* and yard.*
  scans    the six scanned surfaces, made smaller, into game/assets/story/sm_bubueys/scans
  plants   palm, small tree, bush and climber, grown from plants.json. LEAVES names the folder of scanned leaves
  mural    the line drawings on the hall's wall, our own, into mural.png
  place    place.json for story/places/sm_bubueys.gd, and story/places/sm_bubueys.tscn with Solids and Anchors in the town's frame

Without a step it does rooms, mural and place. ATUM names a checkout of Atum World that has tools/interior/cafe.py (branch feat/court until it is
on main and pinned here): ATUM=~/Wanderlust-native/work/fable-engine. Needs numpy and Pillow.
"""
import json
import math
import os
import shutil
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


# ---------- rooms and furniture ----------

FINISHES = {
    "wall.paint": {"class": "emulsion", "base_rgb": [236, 233, 224]},
    "accent.floor": {"class": "emulsion", "base_rgb": [112, 110, 104]},
    "accent.void": {"class": "emulsion", "base_rgb": [255, 0, 255]},
    "joinery.white": {"class": "lacquer", "base_rgb": [238, 236, 228]},
    "timber.frame": {"class": "timber", "base_rgb": [176, 134, 92]},
    "accent.cool": {"class": "ceramic", "base_rgb": [58, 104, 112]},
    "accent.pot": {"class": "ceramic", "base_rgb": [104, 116, 86]},
    "accent.teal": {"class": "ceramic", "base_rgb": [44, 122, 132]},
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
        dict(id="counter", type="service_counter", room="shop", pos=[cx, mid], yaw_deg=270, params=dict(width=c1 - c0, depth=C["depth"]), finishes={"tiles": "accent.teal"}),
        dict(id="menu", type="menu_board", room="shop", pos=[wall - 0.02, mid + 0.3], yaw_deg=270, params=dict(width=3.2, height=0.8, bottom=1.78)),
        dict(id="back_shelf", type="bracket_shelf", room="shop", pos=[wall - 0.01, c0 + 0.9], yaw_deg=270, params=dict(width=1.5, bottom=1.25, boards=2)),
        dict(id="back_bench", type="low_cabinet", room="shop", pos=[wall - 0.3, mid + 1.0], yaw_deg=270, params=dict(width=3.6)),
        dict(id="side_shelf", type="bracket_shelf", room="shop", pos=[3.2, sz1 - R["wall"] / 2 - 0.01], yaw_deg=180, params=dict(width=2.4, bottom=1.1, boards=3)),
        dict(id="goods", type="bookshelf", room="shop", pos=[5.9, sz0 + R["wall"] / 2 + 0.17], yaw_deg=0),
        dict(id="board_red", type="longboard", room="shop", pos=[sx0 + R["wall"] / 2 + 0.3, 8.3], yaw_deg=270),
        dict(id="shop_table", type="dining_table", style="four_leg", room="shop", pos=[2.3, 13.0], yaw_deg=90, params=dict(length=1.7, width=0.8, corner=0.01),
             finishes={"top": "timber.frame", "legs": "timber.frame"}),
        dict(id="lamp_table", type="pendant", style="dome", room="shop", pos=[2.3, 13.0], params=dict(drop=0.75, diameter=0.42), finishes={"shade": "textile.sand"}),
        dict(id="fan", type="wall_fan", room="shop", pos=[1.2, sz1 - R["wall"] / 2 - 0.01], yaw_deg=180, params=dict(bottom=2.1)),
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
    props = [
        dict(id="case", type="pastry_case", on="counter.top", offset=[-0.5, 0, 0.06], params=dict(width=1.4)),
        dict(id="machine", type="espresso_machine", on="counter.top", offset=[1.75, 0, -0.06], yaw_deg=180),
        dict(id="urn_1", type="coffee_urn", on="back_shelf.shelf_1", offset=[-0.4, 0, 0]),
        dict(id="urn_2", type="coffee_urn", on="back_shelf.shelf_1", offset=[0.0, 0, 0]),
        dict(id="urn_3", type="coffee_urn", on="back_shelf.shelf_1", offset=[0.4, 0, 0], params=dict(height=0.34, radius=0.09)),
        dict(id="plant_door", type="plant_pot", style="broadleaf", room="shop", pos=[0.35, 11.2], params=dict(diameter=0.4, pot_height=0.42, plant_height=1.3, leaves=22, seed=4)),
        dict(id="plant_corner", type="plant_pot", style="bushy", room="shop", pos=[0.4, 15.0], params=dict(diameter=0.44, pot_height=0.5, plant_height=1.5, seed=9)),
        dict(id="plant_board", type="plant_pot", style="broadleaf", room="board", pos=[7.0, 2.95], params=dict(diameter=0.42, pot_height=0.45, plant_height=1.6, leaves=26, seed=2)),
        dict(id="cup_1", type="cup", on="counter.top", offset=[-2.2, 0, 0.05], params=dict(saucer=False)),
        dict(id="cup_2", type="cup", on="shop_table.top", offset=[0.3, 0, 0.1]),
    ]
    return {
        "note": "Bubuey's, the two rooms. Written by make.py from plan.json: change that.",
        "shell": {"ceiling_height": R["ceiling"], "wall_thickness": R["wall"], "baseboard": {"height": 0.09, "finish": "joinery.white"}},
        "start": [1.5, R["door"]["z"]],
        "rooms": [
            {"id": "shop", "min": [sx0, sz0], "max": [sx1, sz1], "finishes": {"floor": "accent.floor"}, "lighting": {"downlights": "none"}},
            {"id": "board", "min": [bx0, bz0], "max": [bx1, bz1], "finishes": {"floor": "accent.floor"}, "lighting": {"downlights": "none"}},
        ],
        "openings": openings, "fixtures": fixtures, "props": props,
        "finishes": dict(FINISHES, **{"accent.sun": {"class": "ceramic", "base_rgb": [226, 184, 72]}}),
    }


# Who is there: which of the ten of assets/people/lookout, where in court metres, which way they look (0 is court -z, a quarter turn
# to the left each 90), and what they do. V: nobody was copied from a photograph.
PEOPLE = [
    dict(who="f08", at=[6.55, 11.2], turn=90, habits={"stand": 3, "look": 2, "talk": 2}, about="Sunny, behind the counter"),
    dict(who="m09", at=[4.55, 8.85], turn=-90, habits={"stand": 3, "look": 2}, about="waits for a coffee"),
    dict(who="m04", at=[-3.3, 9.3], turn=180, habits={"talk": 3, "listen": 3, "stand": 1}, about="two who talk under the canopy"),
    dict(who="f12", at=[-3.3, 10.35], turn=0, habits={"talk": 3, "listen": 3, "stand": 1}),
    dict(who="m16", at=[8.3, 1.2], turn=200, habits={"stand": 2, "look": 2, "picture": 1}, about="with a telephone, by the shed's wall"),
    dict(who="f17", at=[17.6, 1.5], turn=75, habits={"stand": 2, "look": 2, "picture": 2}),
]

# Pots: style, x, z, radius, height, glaze, and what grows in it with its size.
POTS = [
    ("tall", -1.0, 9.0, 0.23, 0.62, "accent.pot", ("olive", 1.0)), ("tall", -1.0, 11.0, 0.23, 0.62, "accent.pot", ("olive", 0.85)), ("tall", -1.05, 8.45, 0.19, 0.5, "accent.pot", ("shrub", 0.8)),
    ("bowl", 0.75, 1.95, 0.3, 0.52, "accent.teal", ("olive", 0.9)), ("urn", 0.8, -0.7, 0.24, 0.5, "accent.clay", ("shrub", 1.0)), ("bowl", 8.5, 2.0, 0.26, 0.45, "accent.clay", ("shrub", 1.1)),
    ("tall", 11.75, 2.0, 0.22, 0.6, "accent.concrete", ("olive", 0.8)), ("drum", 12.3, 2.05, 0.18, 0.38, "accent.concrete", ("shrub", 0.7)), ("urn", 14.3, 2.0, 0.2, 0.42, "accent.clay", ("shrub", 0.9)),
    ("bowl", 21.6, 1.9, 0.28, 0.5, "accent.teal", ("olive", 1.0)), ("bowl", -6.3, 9.5, 0.3, 0.55, "accent.sky", ("shrub", 1.3)), ("tall", -6.3, 10.8, 0.2, 0.5, "accent.concrete", ("shrub", 0.8)),
    ("drum", -1.0, 3.0, 0.3, 0.5, "accent.concrete", ("olive", 1.1)), ("urn", -1.0, 4.4, 0.22, 0.48, "accent.clay", ("shrub", 0.9)), ("bowl", -1.05, 6.2, 0.25, 0.4, "accent.teal", ("shrub", 1.0)),
]


def planted():
    """Every plant: kind, where its foot is in court metres, a quarter turn or so, its size."""
    rows = [["palm", [Y["palm"][0], 0.0, Y["palm"][1]], 0.4, 1.0]]
    for i, (_, x, z, r, h, _, (kind, size)) in enumerate(POTS):
        rows.append([kind, [x, h - 0.05, z], i * 1.9, size])
    # The boxes: at the end of the seating, against the hall, in the yard.
    end = plan["court"]["seating"]
    rows += [["shrub", [end, 0.62, -0.45 + i * 0.75], i * 2.3, 1.2 + 0.15 * (i % 2)] for i in range(4)] + [["olive", [end, 0.62, 0.65], 1.0, 0.9]]
    rows += [["shrub", [9.35 + i * 0.55, 0.55, -0.82], i * 1.7, 1.0] for i in range(3)]
    rows += [["shrub", [-1.0, 0.48, 14.5 + i * 0.6], i * 2.9, 0.9] for i in range(2)]
    # What climbs: up the hall behind its box and further in, up the shed between the windows and at its far corner.
    wall, near = plan["hall"]["wall"], S["near"]
    rows += [["vine", [9.5, 0.5, wall + 0.1], 0.3, 1.1], ["vine", [10.4, 0.5, wall + 0.1], 2.0, 0.9], ["vine", [23.6, 0.0, wall + 0.15], 1.1, 1.25], ["vine", [24.8, 0.0, wall + 0.15], 4.0, 1.0]]
    rows += [["vine", [3.6, 0.0, near - 0.1], 0.9, 0.95], ["vine", [20.6, 0.0, near - 0.1], 3.3, 1.1], ["vine", [21.7, 0.0, near - 0.1], 5.0, 0.9]]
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
        # The room keeps its drawn pictures; outside the game lays scanned surfaces by the finish's name.
        save(read(str(build / f"{name}.plan.json")), str(DATA), name=name, maps=name == "room")
        shutil.rmtree(DATA / f"{name}_maps", ignore_errors=True)   # they are inside the GLB
        print(name, (DATA / f"{name}.glb").stat().st_size >> 10, "KB")


# ---------- the drawings on the hall's wall ----------

def mural():
    """White line drawings, our own: a row of palms, a long wave, a boat. 64 px a metre, 22 by 4 m."""
    from PIL import Image, ImageDraw
    k, w, h = 192, 22.0, 4.0          # drawn at 192 px a metre, kept at 96
    img = Image.new("RGBA", (int(w * k), int(h * k)), (255, 255, 255, 0))
    d = ImageDraw.Draw(img)

    def line(points, width=0.055):
        d.line([(x * k, (h - y) * k) for x, y in points], fill=(250, 250, 246, 245), width=max(2, int(width * k)), joint="curve")

    def palm(x, top, lean=0.0):
        line([(x - 0.09, 0.15), (x - 0.06 + lean * 0.5, top * 0.5), (x - 0.03 + lean, top)])
        line([(x + 0.09, 0.15), (x + 0.1 + lean * 0.5, top * 0.5), (x + 0.06 + lean, top)])
        for a in (-150, -115, -70, -30, 15, 60):
            r = math.radians(a)
            out = [(x + lean + 0.75 * t * math.cos(r), top + 0.75 * t * math.sin(r) * 0.35 + 0.5 * math.sin(math.pi * t) * 0.6 - 0.35 * t * t) for t in [i / 10 for i in range(11)]]
            line(out)
            for t in (0.35, 0.55, 0.75, 0.95):
                px, py = out[int(t * 10)]
                line([(px, py), (px + 0.05 * math.cos(r), py - 0.2)], 0.03)

    for x, top, lean in ((1.3, 2.3, 0.1), (2.5, 3.3, -0.05), (3.6, 2.7, 0.15)):
        palm(x, top, lean)
    line([(0.5, 0.15), (4.6, 0.15)])
    # A long swell that curls three times.
    wave = []
    for i in range(0, 601):
        x = 5.4 + i * 0.016
        t = (x - 5.4) / 9.6
        y = 1.25 + 0.28 * math.sin(t * math.pi * 6) * (0.4 + 0.6 * math.sin(t * math.pi))
        wave.append((x, y))
    line(wave)
    for cx in (7.4, 10.6, 13.6):
        curl = [(cx + 0.55 * math.cos(a) * (1 - a / 9), 1.75 + 0.5 * math.sin(a) * (1 - a / 9) + 0.25) for a in [i * 0.2 for i in range(0, 36)]]
        line(curl)
        line([(cx - 0.9, 1.2), (cx - 0.45, 1.95), (cx + 0.1, 2.5)], 0.04)
    line([(5.4, 0.75), (15.0, 0.75)], 0.035)
    # A boat with one sail.
    bx = 18.2
    line([(bx - 1.5, 1.35), (bx - 1.1, 0.85), (bx + 1.0, 0.85), (bx + 1.55, 1.4), (bx - 1.5, 1.35)])
    line([(bx - 0.1, 1.38), (bx - 0.1, 3.5)])
    line([(bx - 0.1, 3.5), (bx + 1.15, 1.6), (bx - 0.1, 1.6)])
    line([(bx - 0.1, 3.3), (bx - 0.95, 1.6), (bx - 0.1, 1.6)])
    line([(16.0, 0.6), (16.5, 0.72), (17.0, 0.6), (17.5, 0.72), (18.0, 0.6), (18.5, 0.72), (19.0, 0.6), (19.5, 0.72), (20.0, 0.6), (20.5, 0.72), (21.0, 0.6)], 0.035)
    DATA.mkdir(parents=True, exist_ok=True)
    img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    img.save(DATA / "mural.png")
    print("mural", img.size)


# ---------- the scanned surfaces ----------

def scans():
    """Six surfaces of Poly Haven (CC0), smaller than they come: colour at 1024, relief and roughness at 512.

    The pins are in scans/polyhaven.json; the pictures come back with
    `python3 atum/tools/polyhaven.py restore sources/venues/sm_bubueys/scans` and stay out of Git there."""
    from PIL import Image
    pins = json.loads((HERE / "scans/polyhaven.json").read_text())
    out = PLACE / "game/assets/story/sm_bubueys/scans"
    rows = {}
    for name, row in pins.items():
        (out / name).mkdir(parents=True, exist_ok=True)
        for file in row["files"]:
            small = 1024 if file.endswith("_diff.jpg") else 512
            Image.open(HERE / "scans" / name / file).convert("RGB").resize((small, small), Image.LANCZOS).save(out / name / file, quality=84 if small == 1024 else 80)
        rows[name] = dict(title=row["title"], by=row["by"], license=row["license"], page=row["page"], metres=row["metres"], files=sorted(row["files"]))
    (out / "polyhaven.json").write_text(json.dumps(rows, indent=1) + "\n")
    print("scans", sum(p.stat().st_size for p in out.rglob("*.jpg")) >> 10, "KB")


# ---------- what grows ----------

def plants():
    """Palm, small tree, bush and climber by Atum World's tools/planting, 20 s a kind. LEAVES names a folder with ambientCG's
    Foliage001, LeafSet013, LeafSet022 and LeafSet024 and Poly Haven's palm_tree_bark (all CC0; plants.json says which is whose)."""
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
    print("plants", sum(p.stat().st_size for p in out.iterdir()) >> 10, "KB")


# ---------- what the story's code reads ----------

def place():
    made = {name: json.loads((DATA / f"{name}.json").read_text()) for name in ("room", "yard")}
    H = plan["hall"]
    solids = []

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
    solid("hedge", (Y["hedge"] - 1.0, 0, -44), (Y["hedge"], 1.6, 24))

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
        dict(id="ref22", about="As photograph 22: the front over the picket fence", at=[-11.5, 1.5, 8.6], look=[-0.6, 2.3, 8.2], fov=40),
        dict(id="ref29", about="As photograph 29: the counter square on", at=[2.4, 1.55, 11.3], look=[7.4, 1.35, 11.3], fov=62),
    ]
    out = dict(
        about="Bubuey's for story/places/sm_bubueys.gd. Written by sources/venues/sm_bubueys/make.py from plan.json: change that.",
        yaw=YAW, origin=[OX, 0.0, OZ], plan=plan, anchors=anchors, bay_yaw=YAW + math.pi / 2,
        views=[dict(v, at=v["at"], look=v["look"]) for v in views], plants=planted(), people=PEOPLE,
    )
    (DATA / "place.json").write_text(json.dumps(out, indent=1))

    # The board behind the counter: the café's menu in the old game's regional pack, the part that fits on it.
    pack = json.loads((PLACE.parents[1] / "src/builder/regions/california.json").read_text())["menus"]["surf-breakfast"]
    def rows(section, names):
        got = {i["name"]: i for i in pack if i["section"] == section}
        return [[n, "%g" % (got[n]["price"] / 100)] for n in names]
    menu = dict(
        about="What is chalked on the board behind the counter, from menus/surf-breakfast in src/builder/regions/california.json. Dollars.",
        board=[R["shop"][1][0] - R["wall"] / 2 - 0.075, 2.18, (C["from"] + C["to"]) / 2 + 0.3], width=2.9,
        columns=[
            dict(title="BREAKFAST", rows=rows("Breakfast", ["Bubuey\u2019s Breakfast", "Breakfast Burrito", "Little Gordo Sandwich", "Fried Egg Sandwich", "Sweet Squash Pancakes", "A\u00e7a\u00ed Bowl"])),
            dict(title="COFFEE", rows=rows("Coffee", ["Drip", "Espresso", "Cortado", "Flat White", "Latte", "Cold Brew", "Chagaccino"])),
            dict(title="TEA & SMOOTHIES", rows=rows("Tea", ["Chai Tea Latte", "Matcha Latte", "Turmeric Latte"]) + rows("Smoothies", ["On the Verde", "Peanut Butter Bomb"])),
        ])
    (DATA / "menu.json").write_text(json.dumps(menu, indent=1, ensure_ascii=False) + "\n")

    lines = ["[gd_scene load_steps=%d format=3]\n" % (len(solids) + 3), '[ext_resource type="Script" path="res://story/places/sm_bubueys.gd" id="1"]\n']
    for i, (name, at, size, door) in enumerate(solids):
        lines.append('[sub_resource type="BoxMesh" id="b%d"]\nsize = Vector3(%.3f, %.3f, %.3f)\n' % (i, *size))
    lines.append('[node name="SmBubueys" type="Node3D"]\nscript = ExtResource("1")\n')
    # The place is level and stands turned in the town, and the story takes floors that lie square to it: one over everything.
    lines.insert(2, '[sub_resource type="BoxMesh" id="floor"]\nsize = Vector3(150, 0.2, 150)\n')
    lines.append('[node name="Floors" type="Node3D" parent="."]\nvisible = false\n')
    mid = town([12.0, 0.0, 4.0])
    lines.append('[node name="ground" type="MeshInstance3D" parent="Floors"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %.3f, -0.08, %.3f)\nmesh = SubResource("floor")\n' % (mid[0], mid[2]))
    lines.append('[node name="Solids" type="Node3D" parent="."]\nvisible = false\n')
    c, s = math.cos(YAW), math.sin(YAW)
    for i, (name, at, size, door) in enumerate(solids):
        p = town(at)
        lines.append('[node name="%s" type="MeshInstance3D" parent="Solids"]\ntransform = Transform3D(%.6f, 0, %.6f, 0, 1, 0, %.6f, 0, %.6f, %.3f, %.3f, %.3f)\nmesh = SubResource("b%d")\n'
                     % (name, c, s, -s, c, *p, i))
    lines.append('[node name="Anchors" type="Node3D" parent="."]\n')
    for name, at in anchors.items():
        if not isinstance(at, list): continue
        p = town(at)
        lines.append('[node name="%s" type="Marker3D" parent="Anchors"]\ntransform = Transform3D(%.6f, 0, %.6f, 0, 1, 0, %.6f, 0, %.6f, %.3f, %.3f, %.3f)\n' % (name, c, s, -s, c, *p))
    SCENE.parent.mkdir(parents=True, exist_ok=True)
    SCENE.write_text("\n".join(lines))
    print(len(solids), "solids,", len(anchors), "anchors")


if __name__ == "__main__":
    for step in sys.argv[1:] or ["rooms", "mural", "place"]:
        {"rooms": rooms, "mural": mural, "scans": scans, "plants": plants, "place": place}[step]()

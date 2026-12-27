"""The Golden Gate Hotel out of plan.json: python3 sources/venues/sf_golden_gate/make.py [step ...], from places/bixby.

  rooms   the lobby with hall and stair, and the landing with the guest room above, by Atum World's tools/interior, into
          game/data/story/sf_golden_gate/lobby.* and upper.*. LIGHT=draft bakes quickly and coarsely, LIGHT=web is what ships
  front   the house's front, sides and roof by Atum World's tools/houses/terrace.py, into front.glb.bin and front.json
  place   place.json for story/places/sf_golden_gate.gd, and story/places/sf_golden_gate.tscn with Floors, Solids and Anchors

Without a step it does all three. ATUM names a checkout of Atum World that has tools/interior/hotel.py and tools/houses/terrace.py
(branch feat/bush until it is on main and pinned here). Needs numpy.
"""
import json
import math
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[2]
DATA = PLACE / "game/data/story/sf_golden_gate"
SCENE = PLACE / "game/story/places/sf_golden_gate.tscn"
STREET = PLACE / "sources/streets/sf_bush/street.json"
plan = json.loads((HERE / "plan.json").read_text())
LOT, FRONT, G, U, STORY = plan["lot"], plan["front"], plan["ground"], plan["upper"], plan["story"]
W = LOT["width"]
sys.path.insert(0, os.path.expanduser(os.environ.get("ATUM", str(PLACE / "atum"))))

FINISHES = {
    "wall.paint": {"class": "emulsion", "base_rgb": [238, 226, 186]},
    "accent.carpet": {"class": "fabric", "base_rgb": [34, 52, 46]},
    "accent.print_a": {"class": "print", "base_rgb": [255, 255, 255]},
    "accent.print_b": {"class": "print", "base_rgb": [255, 255, 255]},
    "accent.print_c": {"class": "print", "base_rgb": [255, 255, 255]},
    "accent.gilt": {"class": "brushed_metal", "base_rgb": [196, 158, 84]},
    "textile.toile": {"class": "fabric", "base_rgb": [232, 206, 120]},
    "accent.cream": {"class": "emulsion", "base_rgb": [240, 232, 208]},
    "accent.yellow": {"class": "emulsion", "base_rgb": [238, 218, 156]},
    "accent.void": {"class": "emulsion", "base_rgb": [20, 20, 20]},
    "textile.cover": {"class": "quilt", "base_rgb": [240, 230, 196]},
    "textile.stripe": {"class": "fabric", "base_rgb": [150, 160, 176]},
    "joinery.dark": {"class": "veneer", "base_rgb": [96, 60, 40]},
    "joinery.deep": {"class": "veneer", "base_rgb": [62, 40, 28]},
}


def mount():
    """Where the house's zero lies in the town, and how it is turned: the street's own line gives both."""
    k, d = json.loads(STREET.read_text())["line"]
    length = math.hypot(k, 1)
    ax, az, nx, nz = 1 / length, k / length, -k / length, 1 / length
    a, o = plan["frame"]["street"]
    return [round(a * ax + o * nx, 3), plan["frame"]["floor"], round(d + a * az + o * nz, 3)], math.atan2(-az, ax)


def lobby():
    (lx0, lz0), (lx1, lz1) = G["lobby"]
    (hx0, hz0), (hx1, hz1) = G["hall"]
    (sx0, sz0), (sx1, sz1) = G["stair"]
    S, wall = G["stairs"], G["wall"]
    run = S["tread"] * (S["risers"] - 1)
    door, win = FRONT["door"], FRONT["window"]
    openings = [
        dict(id="entry", kind="arch", wall_axis="z", wall_coord=lz0, center=door["x"], width=door["wide"], height=door["high"], from_room="lobby", casing=0.1),
        dict(id="front_window", kind="window", style="fixed", wall_axis="z", wall_coord=lz0, center=win["x"], width=win["wide"], sill=win["sill"], height=win["head"], from_room="lobby", pelmet=False),
        dict(id="to_hall", kind="arch", wall_axis="z", wall_coord=lz1, center=G["to_hall"]["x"], width=G["to_hall"]["wide"], height=2.5, from_room="lobby", to_room="hall", casing=0.1),
        dict(id="to_stair", kind="arch", wall_axis="x", wall_coord=hx1, center=G["to_stair"]["z"], width=G["to_stair"]["wide"], height=2.5, from_room="hall", to_room="stair", casing=0.1),
    ]
    desk = G["desk"]
    fixtures = [
        dict(id="desk", type="reception_desk", room="lobby", pos=[desk["x"], desk["z"]], yaw_deg=180, params=dict(width=desk["wide"], panels=5)),
        dict(id="rack", type="key_rack", room="lobby", pos=[desk["x"], lz1 - wall / 2 - 0.046], yaw_deg=180, params=dict(width=1.5, columns=8, seed=7)),
        dict(id="fire", type="fireplace", room="lobby", pos=[lx0 + wall / 2 + 0.376, G["fire"]["z"]], yaw_deg=90),
        dict(id="lift", type="lift_cage", room="lobby", pos=[G["lift"]["x"], G["lift"]["z"]], yaw_deg=180, params=dict(width=1.3, depth=1.3, height=2.5)),
        dict(id="stair", type="stair_flight", room="stair", pos=[S["x"], S["foot"] - run / 2], yaw_deg=180,
             params=dict(rise=S["rise"], risers=S["risers"], tread=S["tread"], width=S["wide"], rail="none", runner=0.6, closed=False), finishes={"carpet": "accent.carpet"}),
        dict(id="chair_1", type="wicker_chair", room="lobby", pos=[1.25, 1.35], yaw_deg=0, finishes={"cushion": "textile.stripe"}),
        dict(id="chair_2", type="wicker_chair", room="lobby", pos=[2.75, 1.35], yaw_deg=0, finishes={"cushion": "textile.stripe"}),
        dict(id="low_table", type="coffee_table", style="nest_round", room="lobby", pos=[2.0, 2.2]),
        dict(id="chandelier", type="chandelier", room="lobby", pos=[3.5, 3.6]),
        dict(id="entry_lamp", type="pendant", style="globe", room="lobby", pos=[4.9, 1.7]),
        dict(id="desk_lamp", type="pendant", style="globe", room="lobby", pos=[1.9, 5.5]),
        dict(id="hall_lamp_1", type="pendant", style="globe", room="hall", pos=[4.4, 10.5]),
        dict(id="hall_lamp_2", type="pendant", style="globe", room="hall", pos=[4.4, 14.0]),
        dict(id="stair_lamp", type="pendant", style="globe", room="stair", pos=[6.0, 15.7]),
        # I: two paintings in gilt frames beside and over the fire. What they show is ours: art.py draws them.
        dict(id="picture_1", type="picture", style="framed", room="lobby", pos=[lx0 + wall / 2 + 0.02, 5.3], yaw_deg=90, params=dict(width=0.7, height=0.9, bottom=1.35, frame=0.05), finishes={"image": "accent.print_a", "frame": "accent.gilt"}),
        dict(id="picture_2", type="picture", style="framed", room="lobby", pos=[lx0 + wall / 2 + 0.02, G["fire"]["z"]], yaw_deg=90, params=dict(width=1.0, height=0.7, bottom=1.75, frame=0.05), finishes={"image": "accent.print_b", "frame": "accent.gilt"}),
        dict(id="picture_3", type="picture", style="framed", room="lobby", pos=[lx1 - wall / 2 - 0.02, 3.2], yaw_deg=270, params=dict(width=1.1, height=0.8, bottom=1.4, frame=0.04), finishes={"image": "accent.print_c", "frame": "joinery.dark"}),
    ]
    props = [dict(id="flowers", type="flowers", on="fire.shelf", offset=[-0.5, 0, 0]), dict(id="vase", type="vase", on="fire.shelf", offset=[0.5, 0, 0])]
    carpet = {"floor": "accent.carpet"}
    return {
        "note": "The Golden Gate Hotel, ground storey. Written by make.py from plan.json: change that.",
        "shell": {"ceiling_height": G["ceiling"], "wall_thickness": wall, "baseboard": {"height": 0.18, "finish": "joinery.white"}},
        "start": [door["x"], 1.2],
        "rooms": [
            {"id": "lobby", "min": [lx0, lz0], "max": [lx1, lz1], "finishes": carpet, "lighting": {"downlights": "none"}},
            {"id": "hall", "min": [hx0, hz0], "max": [hx1, hz1], "finishes": carpet, "lighting": {"downlights": "none"}},
            {"id": "stair", "min": [sx0, sz0], "max": [sx1, sz1], "finishes": dict(carpet, ceiling="accent.void"), "lighting": {"downlights": "none"}},
        ],
        "openings": openings, "fixtures": fixtures, "props": props, "finishes": FINISHES,
    }


def upper():
    (ax0, az0), (ax1, az1) = U["landing"]
    (gx0, gz0), (gx1, gz1) = U["guest"]
    wall = G["wall"]
    bed, bay = U["bed"], U["bay"]
    openings = [
        dict(id="stair_head", kind="arch", wall_axis="z", wall_coord=az1, center=G["stairs"]["x"], width=G["stairs"]["wide"], height=2.4, from_room="landing", to_room="well", casing=0.1),
        dict(id="room_door", kind="door", wall_axis="z", wall_coord=az0, center=U["door"]["x"], width=U["door"]["wide"], from_room="landing", to_room="guest", height=2.1),
        dict(id="bay", kind="arch", wall_axis="z", wall_coord=gz0, center=bay["x"], width=bay["wide"], height=bay["high"], from_room="guest",
             curtain={"style": "pleat_sheer", "params": {"tied": True, "drapes": False, "parted": 0.7, "beyond": 0.3, "detail": 0.4}, "finishes": {"curtain": "textile.toile"}}),
    ]
    fixtures = [
        dict(id="bed", type="bed", style="panel_box", room="guest", pos=[bed["x"], bed["z"]], yaw_deg=270, params=dict(duvet=0.3, throw=False, drawers=0),
             finishes={"throw": "textile.cover", "topper": "textile.cover", "base": "joinery.dark", "headboard": "joinery.dark"}),
        dict(id="chest", type="drawer_chest", room="guest", pos=[gx1 - wall / 2 - 0.26, 4.62], yaw_deg=270, finishes={"body": "joinery.dark"}),
        # A small chest at the bed's head, for the lamp one reads by.
        dict(id="night", type="drawer_chest", room="guest", pos=[gx1 - wall / 2 - 0.22, bed["z"] - 1.2], yaw_deg=270, params=dict(width=0.45, depth=0.4, height=0.58, drawers=2), finishes={"body": "joinery.dark"}),
        dict(id="armoire", type="wardrobe", style="hinged_pairs", room="guest", pos=[gx0 + wall / 2 + 0.31, 2.9], yaw_deg=90, params=dict(doors=2, top=2.05), finishes={"carcass": "joinery.deep", "doors": "joinery.dark"}),
        dict(id="chair_1", type="wicker_chair", room="guest", pos=[4.55, 0.85], yaw_deg=180, finishes={"cushion": "textile.stripe"}),
        dict(id="chair_2", type="wicker_chair", room="guest", pos=[6.05, 0.85], yaw_deg=180, finishes={"cushion": "textile.stripe"}),
        dict(id="bay_table", type="coffee_table", style="drum", room="guest", pos=[5.3, 1.05]),
        dict(id="room_lamp", type="pendant", style="globe", room="guest", pos=[4.4, 2.8]),
        dict(id="landing_lamp", type="pendant", style="globe", room="landing", pos=[5.0, 6.9]),
        dict(id="picture", type="picture", style="framed", room="guest", pos=[gx1 - wall / 2 - 0.02, bed["z"]], yaw_deg=270, params=dict(width=0.9, height=0.6, bottom=1.5, frame=0.05), finishes={"image": "accent.print_b", "frame": "accent.gilt"}),
        dict(id="picture_w", type="picture", style="framed", room="guest", pos=[gx0 + wall / 2 + 0.02, 0.95], yaw_deg=90, params=dict(width=0.5, height=0.65, bottom=1.4, frame=0.04), finishes={"image": "accent.print_a", "frame": "accent.gilt"}),
    ]
    props = [dict(id="lamp", type="table_lamp", style="pleated", on="chest.top"), dict(id="bed_lamp", type="table_lamp", style="pleated", on="night.top")]
    carpet = {"floor": "accent.carpet"}
    return {
        "note": "The Golden Gate Hotel, the landing and the guest room on the storey above the lobby. Written by make.py from plan.json: change that.",
        "shell": {"ceiling_height": U["ceiling"], "wall_thickness": wall, "baseboard": {"height": 0.18, "finish": "joinery.white"}},
        "start": [4.4, 7.4],
        "rooms": [
            {"id": "landing", "min": [ax0, az0], "max": [ax1, az1], "finishes": carpet, "lighting": {"downlights": "none"}},
            {"id": "guest", "min": [gx0, gz0], "max": [gx1, gz1], "finishes": dict(carpet, walls="accent.yellow"), "lighting": {"downlights": "none"}},
            # The well over the flight: walls and a ceiling, and a floor that the game leaves out. It begins where the lobby's walls end.
            {"id": "well", "min": [G["stair"][0][0], az1], "max": G["stair"][1], "floor_y": round(G["ceiling"] - U["floor"], 3), "finishes": {"floor": "accent.void"}, "lighting": {"downlights": "none"}},
        ],
        "openings": openings, "fixtures": fixtures, "props": props, "finishes": FINISHES,
    }


def rooms():
    from tools.interior import read, save
    from tools.roomlight.atlas import KNEE
    DATA.mkdir(parents=True, exist_ok=True)
    build = PLACE / "build/sf_golden_gate"
    build.mkdir(parents=True, exist_ok=True)
    light = os.environ.get("LIGHT", "web")
    # Lamps in a deep house light the walls by way of small bright pools, and 128 rays a point find those by chance: the walls
    # come out mottled, which shows after dark. RAYS=512 halves it for four times the wait.
    if os.environ.get("RAYS"):
        from tools.roomlight import bake
        bake.GATHER = bake.PROXY = int(os.environ["RAYS"])
    for name, made in (("lobby", lobby()), ("upper", upper())):
        (build / f"{name}.plan.json").write_text(json.dumps(made, indent=1))
        # The fire and the globes are a thousand times brighter than the walls they light: their glare is bent, or the walls
        # keep a dozen of the page's 255 steps and show as patches after dark.
        save(read(str(build / f"{name}.plan.json")), str(DATA), name=name, light=None if light == "none" else light, knee=KNEE)
        print(name, (DATA / f"{name}.glb").stat().st_size >> 10, "KB")


def front():
    """The street front, drawn from the east end to the west as somebody sees it who stands in Bush Street."""
    from tools.houses import terrace
    from tools.kerbside.mesh import Mesh, write
    door, win, bay = FRONT["door"], FRONT["window"], FRONT["bay"]
    u = lambda x: W - x
    spec = dict(
        width=W, depth=LOT["depth"], floors=LOT["floors"], foot=0.7, thick=0.15, seed=775,
        ground=[dict(kind="door", at=u(door["x"]), wide=door["wide"], high=door["high"], open=True, leaf=2.15),
                dict(kind="gap", at=u(win["x"]), wide=win["wide"], low=win["sill"], high=win["head"]),
                dict(kind="door", name="side_door", at=u(6.55), wide=0.75, high=2.15, leaf=2.15)],
        porch=dict(at=u(door["x"]), wide=FRONT["porch"]["wide"], deep=FRONT["porch"]["deep"], high=FRONT["porch"]["high"], foot=-0.4),
        band=dict(high=0.4, out=0.35, rail=0.85),
        bays=[dict(at=u(x), wide=bay["wide"], face=bay["face"], deep=bay["deep"], rise=bay["rise"]) for x in FRONT["bays"]],
        cornice=dict(high=0.3, out=0.22), parapet=FRONT["parapet"],
        escape=dict(at=u(FRONT["escape"]["x"]), wide=FRONT["escape"]["wide"], deep=FRONT["escape"]["deep"], floors=[1, 2, 3]),
        sides={"left": LOT["sides"]["east"], "right": LOT["sides"]["west"]},
        # V: a rain pipe at the west end, the fire brigade's inlet and a plate of bells by the door.
        fittings=[dict(kind="pipe", at=u(0.14)), dict(kind="standpipe", at=u(3.55)), dict(kind="plate", at=u(door["x"] - door["wide"] / 2 - 0.3))],
    )
    m = Mesh()
    m.step = 6.0
    marks = terrace.build(m, spec, at=(W, 0.0, 0.0), along=(-1, 0))
    DATA.mkdir(parents=True, exist_ok=True)
    # Its paint lies in the street's picture of palettes, as `hotel`: one finish for architecture/painted.gdshader.
    from tools.houses import row
    street = json.loads((HERE.parent.parent / "streets/sf_bush/style.json").read_text())
    palettes = [k for k in street["colours"] if k != "about"]
    # What is one plain colour is one surface, as in the row: each finish is a draw, and one more in every shadow map.
    from tools.kerbside.mesh import plain as fold
    flat = {k: v for k, v in street.get("plain", {}).items() if k != "about"}
    size = write(str(DATA / "front.glb.bin"), {"Front": [(name, p, n, uv, f, None) for name, (p, n, uv, f) in fold(row.painted(m, palettes.index("hotel"), len(palettes), "stucco", 0.31), flat).items()]})
    (DATA / "front.json").write_text(json.dumps(dict(about="Where things on the front came to lie, in the house's metres. Written by make.py.", **marks), indent=1))
    print("front", m.triangles(), "triangles,", size >> 10, "KB")


def place():
    from tools.interior.hotel import stair_steps
    made = {name: json.loads((DATA / f"{name}.json").read_text()) for name in ("lobby", "upper")}
    up = U["floor"]
    S = G["stairs"]
    half = 1.3            # how far above and below its own height a floor counts
    floors, solids = [], []

    def floor(name, x0, z0, x1, z1, y):
        floors.append((name, [(x0 + x1) / 2, y - 0.05, (z0 + z1) / 2], [x1 - x0, 0.1, z1 - z0], [round(y - half, 3), round(y + half, 3)]))

    wall = G["wall"] / 2
    for name, base in (("lobby", 0.0), ("upper", up)):
        for room in made[name]["floors"]:
            if name == "lobby": floor(room["id"], room["min"][0] + wall, room["min"][1] + wall, room["max"][0] - wall, room["max"][1] - wall, base)
    door = FRONT["door"]
    floor("threshold", door["x"] - door["wide"] / 2, -0.25, door["x"] + door["wide"] / 2, G["lobby"][0][1] + wall, 0.0)
    floor("to_hall", G["to_hall"]["x"] - G["to_hall"]["wide"] / 2, G["lobby"][1][1] - wall, G["to_hall"]["x"] + G["to_hall"]["wide"] / 2, G["lobby"][1][1] + wall, 0.0)
    floor("to_stair", G["hall"][1][0] - wall, G["to_stair"]["z"] - G["to_stair"]["wide"] / 2, G["hall"][1][0] + wall, G["to_stair"]["z"] + G["to_stair"]["wide"] / 2, 0.0)
    # The stair: its treads go up to the north from its foot. The floor of the stair's room ends where the first riser stands.
    floors[:] = [f for f in floors if f[0] != "stair"]
    sx0, sx1 = G["stair"][0][0] + wall, G["stair"][1][0] - wall
    floor("stair_foot", sx0, S["foot"], sx1, G["stair"][1][1] - wall, 0.0)
    last = 0.0
    for i, (far, y) in enumerate(stair_steps(S["rise"], S["risers"], S["tread"])[:-1]):
        floor(f"tread_{i + 1}", S["x"] - S["wide"] / 2, S["foot"] - far, S["x"] + S["wide"] / 2, S["foot"] - last, y)
        last = far
    head = S["foot"] - last
    (ax0, az0), (ax1, az1) = U["landing"]
    floor("stair_head", S["x"] - S["wide"] / 2, az1 - wall, S["x"] + S["wide"] / 2, head, up)
    for room in made["upper"]["floors"]:
        if room["id"] == "well": continue
        floor("upper_" + room["id"], room["min"][0] + wall, room["min"][1] + wall, room["max"][0] - wall, room["max"][1] - wall, up)
    floor("room_door", U["door"]["x"] - U["door"]["wide"] / 2, az0 - wall, U["door"]["x"] + U["door"]["wide"] / 2, az0 + wall, up)
    bay = U["bay"]
    floor("bay", bay["x"] - bay["wide"] / 2 + 0.15, -0.35, bay["x"] + bay["wide"] / 2 - 0.15, U["guest"][0][1] + wall, up)

    for name, base in (("lobby", 0.0), ("upper", up)):
        for key, b in made[name]["blocks"].items():
            if b.get("kind") == "leaf": continue           # an inner door stands open
            at, size = list(b["at"]), b["size"]
            at[1] += base
            solids.append((f"{name}_{key}", at, size, [round(base - 0.6, 3), round(base + (up - 0.6 if name == "lobby" else 2.6), 3)]))      # the lobby's walls hold whoever climbs, up to where the upper storey's begin
    # Nobody walks off the side of the stair's head, and the bay's sides are walls.
    solids.append(("bay_west", [bay["x"] - bay["wide"] / 2, up + 1.0, -0.2], [0.1, 2.0, 0.6], [up - 0.6, up + 2.6]))
    solids.append(("bay_east", [bay["x"] + bay["wide"] / 2, up + 1.0, -0.2], [0.1, 2.0, 0.6], [up - 0.6, up + 2.6]))
    solids.append(("bay_glass", [bay["x"], up + 1.0, -0.5], [bay["wide"], 2.0, 0.1], [up - 0.6, up + 2.6]))

    anchors = {k: v for k, v in STORY.items() if isinstance(v, list)}
    for one in made["lobby"].get("interactions", []):
        if one["kind"] == "order": anchors["checkin"] = [round(v, 3) for v in one["at"]]
    at, yaw = mount()
    views = [
        dict(id="street", about="From the far lane of Bush Street, the whole front", at=[3.5, 1.6, -14.6], look=[3.5, 7.2, 0.0], fov=70),
        dict(id="bay", about="From the kerb where the car stands", at=[1.2, 1.5, -5.2], look=[4.6, 3.2, 0.0], fov=70),
        dict(id="uphill", about="Coming down Bush Street from Mason Street, on the south pavement", at=[-24.0, 1.9, -1.6], look=[4.0, 5.0, -0.5], fov=60),
        dict(id="downhill", about="Looking back up Bush Street from further down, in the road", at=[42.0, -0.2, -12.0], look=[4.0, 6.0, 0.0], fov=50),
        dict(id="door", about="Before the door, under the porch", at=[4.9, 1.6, -2.6], look=[4.4, 1.6, 4.0], fov=68),
        dict(id="lobby", about="The lobby from the door: desk, keys, fire", at=[4.9, 1.6, 0.9], look=[2.2, 1.2, 6.2], fov=72),
        dict(id="desk", about="At the desk", at=[2.4, 1.6, 4.2], look=[1.8, 1.25, 7.6], fov=62),
        dict(id="fire", about="The fire and the chairs by the window", at=[4.6, 1.5, 4.6], look=[0.6, 1.0, 2.6], fov=66),
        dict(id="hall", about="Down the hall to the stair", at=[4.4, 1.6, 8.9], look=[4.6, 1.3, 16.0], fov=70),
        dict(id="stairs", about="Up the stair", at=[6.0, 1.6, 15.9], look=[6.0, 3.6, 9.0], fov=70),
        dict(id="room", about="The room from its door: bed, bay, chairs", at=[4.2, up + 1.6, 4.9], look=[5.3, up + 1.0, 1.0], fov=78),
        dict(id="bed", about="The bed from the bay", at=[3.2, up + 1.55, 1.0], look=[5.9, up + 0.8, 3.6], fov=74),
        dict(id="window", about="Out of the bay window onto Bush Street", at=[5.3, up + 1.5, 1.4], look=[5.0, up + 0.6, -12.0], fov=72),
    ]
    out = dict(
        about="The Golden Gate Hotel for story/places/sf_golden_gate.gd. Written by sources/venues/sf_golden_gate/make.py from plan.json: change that.",
        mount=dict(about="Where the scene goes in the town res://data/story/sf_bush, and how it is turned about Y.", at=at, yaw=yaw),
        bay_yaw=-math.pi / 2, town="res://data/story/sf_bush", row="res://data/story/sf_bush/row", plan=plan, anchors=anchors, views=views, upper=up,
        inside=[[0.0, 0.0, W, G["hall"][1][1]], ],
    )
    DATA.mkdir(parents=True, exist_ok=True)
    (DATA / "place.json").write_text(json.dumps(out, indent=1))

    boxes = [(n, a, s, band) for n, a, s, band in floors] + solids
    lines = ["[gd_scene load_steps=%d format=3]\n" % (len(boxes) + 2), '[ext_resource type="Script" path="res://story/places/sf_golden_gate.gd" id="1"]\n']
    for i, (name, at_, size, band) in enumerate(boxes):
        lines.append('[sub_resource type="BoxMesh" id="b%d"]\nsize = Vector3(%.3f, %.3f, %.3f)\n' % (i, *size))
    lines.append('[node name="SfGoldenGate" type="Node3D"]\nscript = ExtResource("1")\n')
    for group, rows, first in (("Floors", floors, 0), ("Solids", solids, len(floors))):
        lines.append('[node name="%s" type="Node3D" parent="."]\nvisible = false\n' % group)
        for i, (name, at_, size, band) in enumerate(rows):
            lines.append('[node name="%s" type="MeshInstance3D" parent="%s"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %.3f, %.3f, %.3f)\nmesh = SubResource("b%d")\nmetadata/storey = [%s, %s]\n'
                         % (name, group, *at_, first + i, band[0], band[1]))
    lines.append('[node name="Anchors" type="Node3D" parent="."]\n')
    for name, p in anchors.items():
        # A car in the bay looks along -Z of its anchor: down Bush Street, to the east.
        turn = -math.pi / 2 if name == "bay" else 0.0
        c, s = math.cos(turn), math.sin(turn)
        lines.append('[node name="%s" type="Marker3D" parent="Anchors"]\ntransform = Transform3D(%.6f, 0, %.6f, 0, 1, 0, %.6f, 0, %.6f, %.3f, %.3f, %.3f)\n' % (name, c, s, -s, c, *p))
    SCENE.parent.mkdir(parents=True, exist_ok=True)
    SCENE.write_text("\n".join(lines))
    print(len(floors), "floors,", len(solids), "solids,", len(anchors), "anchors; mount at", at, "yaw", round(yaw, 4))


if __name__ == "__main__":
    for step in sys.argv[1:] or ["rooms", "front", "place"]: {"rooms": rooms, "front": front, "place": place}[step]()

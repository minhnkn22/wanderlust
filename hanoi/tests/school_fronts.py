"""Check the two schools after a town and finish bake.

From hanoi, run python3 tests/school_fronts.py [game/data].
"""
from collections import Counter
import json
import math
from pathlib import Path
import struct
import sys

HERE = Path(__file__).resolve().parent.parent
SOURCE = HERE / "game/data"
MAP = HERE / "sources/ocean-park"
WINGS = ("way/1222468011", "way/1222468024")
PRIMARY = "Trường Tiểu học Vinschool"
NURSERY = "Trường Mầm non Vinschool"
STYLE = "vinschool kindergarten"


def read(file):
    return json.loads(file.read_text())


def kindergarten(data):
    source = read(SOURCE / "fronts.json")
    style = source["styles"][STYLE]
    height = style["storey"] * 3 + style["parapet"]
    buildings = {r["id"]: r for r in read(data / "town/buildings.json")}
    for file in ("counted.json", "changes.json"):
        tags = read(MAP / file)["tags"]
        for wing in WINGS:
            assert tags[wing]["building:levels"] == "3" and math.isclose(float(tags[wing]["height"]), height), (file, wing)
            assert abs(buildings[wing]["height"] - height) < .01, wing
    assert buildings["way/1222468000"]["height"] == 16.8

    kinds = source["kinds"]
    panel = {name: kinds[name]["wall"] for name in ("k blue", "k taupe", "k mint")}
    palette = source["palettes"][STYLE]
    assert [palette[s][0] for s in panel.values()] == ["#a3c6d1", "#bc9f95", "#93ccb0"]
    window, door, screen = (kinds[k] for k in ("k window", "k doors", "k screen"))
    assert palette[window["hood_slot"]][0] == "#b5aaa0" and window["hood"] > .4
    opening = style["storey"] - window["head"] - window["sill"]
    assert window["rail"] == "bars" and .30 < window["rail_high"] / opening < .37
    assert door["sill"] < .4 and 1.4 < door["hood_out"] < 1.75 and door["hood_slot"] == "steel"
    assert screen["ribs"] >= 10 and screen["pilaster_out"] > .2

    folder = data / "finish/fronts"
    index = read(folder / "index.json")
    assert index["houses"][STYLE] == 2 and index["fields"] == 20
    # The full street bake varies the measured paint. Select only the
    # palettes assigned to these wings in this build, including aged copies.
    walls = read(data / "finish/finish.json")["how"]["walls"]
    names_used = walls["styles"][STYLE]["palettes"]
    assert STYLE in names_used and all(
        name == STYLE or walls["palettes"][name].get("like") == STYLE for name in names_used
    ), names_used
    palette_ids = {index["palettes"].index(name) for name in names_used}
    names = index["kinds"]
    rows, entries, screens = {}, [], []
    layout = struct.Struct("<20f")
    with (folder / "records.bin").open("rb") as stream:
        for section in index["sections"]:
            start, count = section["strips"]
            stream.seek(start * layout.size)
            for r in layout.iter_unpack(stream.read(count * layout.size)):
                if r[13] not in palette_ids:
                    continue
                kind = names[int(r[12])]
                rows.setdefault(section["id"], Counter())[kind] += int(r[14])
                if kind in ("k doors", "k screen"):
                    # Store the centre and width of each bay. The slats must
                    # line up with the glass and run the next two floors.
                    entry = kind == "k doors"
                    assert r[14] == (1 if entry else 2) and (r[7] < 1 if entry else r[7] > 3)
                    (entries if entry else screens).append((r[3] + r[0] * r[16] / 2, r[11] + r[8] * r[16] / 2, r[16]))
    assert len(rows) == 2 and all(count["k window"] > 100 and set(panel) <= count.keys() for count in rows.values()), rows
    assert len(entries) == len(screens) == 3 and 10 < sum(e[2] for e in entries) < 12
    assert all(min(math.dist(e, s) for s in screens) < .02 for e in entries)
    centre = [sum(e[i] for e in entries) / 3 for i in (0, 1)]
    return centre, buildings[WINGS[0]]["top"], sum(r["k window"] for r in rows.values())


def grounds(data, centre, top):
    rules = read(SOURCE / "finish.json")["over"]["grounds"]
    look = rules["looks"]["vinschool"]
    assert max(look["rough"], look["cap_rough"], look["panel"]["rough"]) < .8
    assert look["panel"]["deep"] >= 2.
    # The court has a measured canopy on way/1222468000. Its plain
    # porch used to cross the lobby. Leave both other entrances alone.
    assert rules["named"][PRIMARY]["covered"] == ["way/1222468000"]
    porches = [(r[0], r[2]) for r in read(data / "finish/things.json")["porch"]]
    near = lambda point: min(math.dist(point, p) for p in porches)
    assert near((-538.50, -104.15)) > 10.
    assert max(near((-532.95, -47.10)), near((-480.63, -67.08))) < .1
    ground = read(data / "finish/grounds.json")
    roof, = [b for b in ground["boards"] if b["name"] == NURSERY]
    assert roof.get("roof") and abs(roof["at"][1] - top) < .05
    assert math.dist(roof["at"][::2], centre) < .2 and roof["own"]["lines"][0][0][0] == NURSERY.upper()

    # The name belongs to the booth next to the pedestrian gate. In a
    # picture taken outside, it must be to the right of the main drive.
    assert not any(b["name"] == PRIMARY for b in ground["boards"])
    signed, = [g for g in ground["gates"] if g["name"] == PRIMARY]
    main, = [g for g in ground["gates"] if g["plot"] == signed["plot"] and g["main"]]
    assert main["drive"] and main["wide"] >= 8 and 1.5 <= signed["wide"] < 2
    panel = signed["panel"]
    assert panel["side"] == 1 and panel["long"] >= 3
    assert [row[0][0] for row in signed["own"]["lines"]] == ["TRƯỜNG TIỂU HỌC", "VINSCHOOL"]
    dx, dz = [b - a for b, a in zip(panel["at"], main["at"][::2])]
    right = dx * math.cos(main["turn"]) - dz * math.sin(main["turn"])
    assert right - panel["long"] / 2 > main["wide"] / 2 + main["post"]
    return right


def check(data):
    centre, top, windows = kindergarten(data)
    right = grounds(data, centre, top)
    print(f"Checked two three-storey wings, {windows} windows and the entrance. The guardroom is {right:.2f} m right of the drive.")


if __name__ == "__main__":
    check(Path(sys.argv[1]) if len(sys.argv) > 1 else SOURCE)

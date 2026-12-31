"""Project landmarks, rest stops and town portals onto the built California survey."""

import json
from pathlib import Path
import sys

import numpy as np
from shapely.geometry import Polygon
from shapely.ops import unary_union

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "atum"))
from tools.landscape import profile  # noqa: E402

DRIVE = ROOT / "game/data/through"


def read(path):
    return json.loads(path.read_text())


def rounded(p):
    return [round(float(x), 3) for x in p]


def point(leg, station, side=0.0):
    """Resample in section-local metres. Positive side is right along increasing station."""
    path = DRIVE / leg
    book = read(path / "index.json")
    row = next(r for r in book["segments"] if r["from_m"] <= station <= r["to_m"])
    road = profile.unpack((path / row["file"]).read_bytes())
    k = int(np.searchsorted(road["s"], station, side="right") - 1)
    k = min(k, len(road["s"]) - 2)
    t = (station - road["s"][k]) / (road["s"][k + 1] - road["s"][k])
    a, b = road["points"][k : k + 2].astype(float)
    v = b - a
    v[1] = 0.0
    v /= np.linalg.norm(v)
    centre = a + (b - a) * t
    return dict(
        stretch=row["id"],
        at=rounded(centre + side * np.cross(v, [0.0, 1.0, 0.0])),
        station_m=round(station, 3),
        forward=rounded(v),
    )


def ends(leg, entry, exit):
    return dict(start=point(leg, entry), end=point(leg, exit))


def apron(leg, spot, charging):
    """A tapered lay-by on the right, projected onto the profile's own terrain.

    The 16 m section including 5.5 m parking stripes and the 28 m tapers
    are design choices. This same centre sets the service, paint and posts.
    """
    folder = DRIVE / leg
    book = read(folder / "index.json")
    row = next(r for r in book["segments"] if r["id"] == spot["stretch"])
    station = spot["station_m"]
    if not row["from_m"] + 32 < station < row["to_m"] - 32:
        raise ValueError("A rest area cannot straddle a packet: " + row["id"])
    road = profile.unpack((folder / row["file"]).read_bytes())
    i = int(np.searchsorted(road["s"], station))
    shoulder = road["width"][i] * 0.5 + road["shoulder"][i]
    shape = [(-30, shoulder), (-10, 19.5), (10, 19.5), (30, shoulder)]
    forward = np.array(spot["forward"])[::2]
    forward /= np.linalg.norm(forward)
    side = np.array([-forward[1], forward[0]])
    centre = np.array(spot["at"])[::2] - 12.0 * side

    def xy(at, offset):
        return rounded(centre + at * forward + offset * side)

    def corners(points):
        return [n for a, b in points for n in xy(a, b)]

    lot = {"paving": [corners(shape)], "paint": [], "posts": []}
    for a in [-6, -3, 0, 3, 6]:
        lot["paint"].append(
            corners([(a, 12.0), (a + 0.12, 12.0), (a + 0.12, 17.5), (a, 17.5)])
        )
    if charging:
        lot["posts"] = [xy(a, 18.1) for a in [-4.5, -1.5, 1.5, 4.5]]
    lot["out"] = rounded(-side)
    return lot


def make():
    source = read(HERE / "stops.json")
    result = dict(version=1, ends={}, marks={}, services=[], aprons={})
    for leg in ("south", "central", "north", "city"):
        index = read(DRIVE / leg / "index.json")
        portals = index.get("story_stations_m", {})
        # The surveys overlap the older street maps so wheels are never on the
        # first or last vertex at a change of frame.
        result["ends"][leg] = ends(
            leg,
            portals.get("sf_fort", 70.0),
            portals.get("sf_bush", index["distance_m"] - 60.0),
        )
    # End of the older 15-section install, from the mapped Plaskett lane.
    plaskett = profile.locate(DRIVE / "central", -121.4671884, 35.9124427)
    result["ends"]["central"]["plaskett"] = point("central", plaskett["distance_m"])
    for item in source["destinations"] + source["rests"]:
        s = item.get("station_m", item.get("historic_station_m"))
        leg = "south" if s < 423600 else "central" if s < 506000 else "north"
        match = profile.locate(DRIVE / leg, item["lon"], item["lat"])
        if match["separation_m"] > 80:
            raise ValueError((item, match))
        if "services" in item:
            # The marker sits beside the shoulder. Never ask the car to park on
            # a distant building centroid across a field.
            spot = point(leg, match["distance_m"], 12.0)
            result["aprons"][spot["stretch"]] = apron(
                leg, spot, "charge" in item["services"]
            )
            result["services"].append(
                dict(
                    id=item["id"],
                    name=item["name"],
                    stretch=spot["stretch"],
                    at=spot["at"][::2],
                    lat=item["lat"],
                    lon=item["lon"],
                    services=item["services"],
                    radius=23.0,
                    station_m=spot["station_m"],
                    estimated=True,
                )
            )
            if "rest_after_charge_min" in item:
                minutes = item["rest_after_charge_min"]
                if type(minutes) is not int or minutes <= 0 or "charge" not in item["services"]:
                    raise ValueError(f"Invalid charging break at {item['id']}")
                result["services"][-1]["rest_after_charge_min"] = minutes
        else:
            mark = point(leg, match["distance_m"])
            mark.update(scene=leg, name=item["stop"], caption=item["caption"])
            result["marks"][item["checkpoint_id"]] = mark
    # Keep estimated roots and grass out of the public parking area
    # before the shared planting worker sees the section.
    landing = ROOT / "game/data/story/malibu_landing"
    lot = read(landing.parent / "malibu_parking/lot.json")
    pier = read(landing / "place.json")
    if lot["stretch"] != pier["stretch"]:
        raise ValueError("parking in a different frame")
    pad = unary_union([Polygon(p).buffer(0.2) for p in lot["ground"]]).simplify(0.12)
    outlines = list(pad.geoms) if hasattr(pad, "geoms") else [pad]
    # The last few metres of paving join the gate to the road.
    row = next(
        r
        for r in read(DRIVE / "south/index.json")["segments"]
        if r["id"] == lot["stretch"]
    )
    origin = np.array(pier["at"]) - row["at"]
    c, s = np.cos(pier["yaw"]), np.sin(pier["yaw"])
    f = pier["forecourt"]
    landing = [
        [x, z]
        for x, z in ((-1, f["from"]), (1, f["from"]), (1, f["to"]), (-1, f["to"]))
    ]
    gate = np.array(landing) * [f["half"], 1] @ np.array([[c, -s], [s, c]]) + origin
    lines = [rounded(np.asarray(a.exterior.coords)[:-1].flatten()) for a in outlines]
    lines.append(rounded(gate.flatten()))
    result["aprons"][lot["stretch"]] = {"paving": lines}
    return result


if __name__ == "__main__":
    file = DRIVE / "registration.json"
    text = json.dumps(make(), ensure_ascii=False, allow_nan=False, indent=1) + "\n"
    if "--check" in sys.argv:
        if file.read_text() != text:
            raise SystemExit("Rebuild the drive registration")
    else:
        file.write_text(text)

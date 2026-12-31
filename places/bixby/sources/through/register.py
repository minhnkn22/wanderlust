"""Project landmarks, rest stops and town portals onto the built California survey."""

import json
from pathlib import Path
import sys

import numpy as np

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


def make():
    source = read(HERE / "stops.json")
    result = dict(version=1, ends={}, marks={}, services=[])
    for leg in ("south", "central", "north", "city"):
        index = read(DRIVE / leg / "index.json")
        portals = index.get("story_stations_m", {})
        # The surveys overlap the older street maps so wheels are never on the
        # first or last vertex at a change of frame.
        result["ends"][leg] = ends(
            leg, portals.get("sf_fort", 70.0), portals.get("sf_bush", index["distance_m"] - 60.0)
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
        else:
            mark = point(leg, match["distance_m"])
            mark.update(scene=leg, name=item["stop"], caption=item["caption"])
            result["marks"][item["checkpoint_id"]] = mark
    return result


if __name__ == "__main__":
    file = DRIVE / "registration.json"
    text = json.dumps(make(), ensure_ascii=False, allow_nan=False, indent=1) + "\n"
    if "--check" in sys.argv:
        if file.read_text() != text:
            raise SystemExit("Rebuild the drive registration")
    else:
        file.write_text(text)

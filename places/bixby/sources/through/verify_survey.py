"""Check the compiled insets and compare the through lanes with the retained survey."""

import json
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

import highway_lanes
from register import DRIVE, point, profile
from relief import Relief
from tools.landscape import profile_land


def check_lanes():
    facts = json.loads(highway_lanes.LANES.read_text())
    if facts != highway_lanes.assemble():
        raise ValueError("The compiled lane record differs from the retained ways")
    for tags, expected in [
        ({"lanes": "2", "oneway": "yes"}, 0),
        ({"lanes": "2", "lanes:forward": "5", "lanes:backward": "3"}, 0),
        ({"lanes": "4", "junction": "roundabout"}, 0),
        ({"lanes": "3", "lanes:forward": "1", "turn:lanes:backward": "none|right"}, 2),
        ({"lanes": "4"}, 4),
    ]:
        if highway_lanes.through(tags) != expected:
            raise ValueError(("Bad passing lane inference", tags))
    # A missing observation leaves the old cross section in force.
    moved = [{"leg": "test", "lanes": 2, "ways": [1], "from_m": 28, "to_m": 73}]
    if highway_lanes.apply(
        "test", np.array([5, 31, 79]), np.array([4, 4, 4]), moved
    ).tolist() != [4, 2, 4]:
        raise ValueError("Observation escaped the supplied interval")
    return facts


def verify():
    lanes = check_lanes()
    covered = set()
    total = 0
    observed = 0
    bridges = 0
    for leg in ("south", "north"):
        base = DRIVE / leg
        surveys = Relief(leg, profile._axes)
        rows = json.loads((base / "index.json").read_text())["segments"]
        road = []
        for row in rows:
            rd = profile.unpack((base / row["file"]).read_bytes())
            road.append(rd)
            if not np.array_equal(
                rd["lanes"],
                highway_lanes.apply(leg, rd["s"], rd["lanes"], lanes["spans"]),
            ):
                raise ValueError(("Lane count changed in conversion", rd["id"]))
            patches = [(p, p.local(rd["lon"], rd["lat"])) for p in surveys.sites]
            patches = [(p, xz) for p, xz in patches if p.weight(xz).max() > 0]
            if not patches:
                continue
            land = profile_land.unpack((base / row["land"]).read_bytes())
            tree = cKDTree(land["points"][:, [0, 2]])
            centre = cKDTree(rd["points"][:, [0, 2]])
            for patch, xy in patches:
                sites = patch.extra(rd)
                # The feather can reach the preceding section without a
                # single interior reading. Every patch must still be covered.
                if not len(sites):
                    continue
                # The compiler intentionally tapers the bank close to pavement.
                # Check the other observations against the 1/32 m packed mesh.
                far = centre.query(sites[:, [0, 2]])[0] > 24
                dist, idx = tree.query(sites[far][:, [0, 2]])
                error = abs(land["points"][idx, 1] - sites[far, 1])
                if not len(dist) or np.max(dist) > 0.03 or np.max(error) > 0.05:
                    raise ValueError(("Survey not present on the terrain", patch.id))
                total += len(sites)
                observed += len(idx)
                covered.add(patch.id)
                if patch.id == "mugu":
                    # Keep the detached seaward rock and the level road between
                    # the two faces. The former broad survey lost the summit.
                    at = np.linalg.norm(xy, axis=1).argmin()
                    crown = (land["points"][:, 2] > rd["points"][at, 2] + 18) & (
                        np.linalg.norm(
                            land["points"][:, [0, 2]] - rd["points"][at, [0, 2]], axis=1
                        )
                        < 105
                    )
                    high = land["points"][crown, 1].max()
                    if (
                        not 64 < high < 67
                        or not 16 < rd["points"][at, 1] < 18
                        or rd["lanes"][at] != 2
                    ):
                        raise ValueError(
                            "Point Mugu cut does not match the measured section"
                        )
                    print(
                        "Point Mugu summit",
                        round(float(high), 2),
                        "m, deck",
                        round(float(rd["points"][at, 1]), 2),
                        "m",
                    )
        station = np.concatenate([r["s"][:-1] for r in road] + [road[-1]["s"][-1:]])
        deck = np.concatenate([r["points"][:-1, 1] for r in road])
        bed = np.concatenate([r["heights"][:-1, len(r["offsets"]) // 2] for r in road])
        flags = np.concatenate([r["flags"][:-1] for r in road])
        for a, b in highway_lanes.crossings(leg, station):
            if not np.all(flags[a:b] & 1) or np.max(deck[a:b] - bed[a:b]) < 3.0:
                raise ValueError(
                    ("Missing bridge or road follows the channel", leg, station[a])
                )
            bridges += 1
    record = json.loads((Path(__file__).parent / "relief/record.json").read_text())
    if len(covered) != len(record["sites"]) or bridges != len(lanes["bridges"]):
        raise ValueError("An observation was lost")
    start = json.loads((DRIVE.parent / "journey.json").read_text())["drives"]["mugu"]
    p = point(start["scene"], 54312)
    if start["stretch"] != p["stretch"] or not np.allclose(
        start["at"], p["at"], atol=0.01
    ):
        raise ValueError("The Mugu start moved off the road")
    print(
        len(covered),
        "insets,",
        total,
        "additional readings,",
        observed,
        "checked outside the shoulder",
    )
    print(len(lanes["spans"]), "lane spans,", bridges, "dry bridge decks")
    print("COAST SURVEY OK")


if __name__ == "__main__":
    verify()

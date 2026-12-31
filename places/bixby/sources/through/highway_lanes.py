"""Confirm long runs of two-way through lanes against the OSM centreline.

The game models an equal number each way. Do not infer a cross section from
one carriageway of a divided highway, a turn pocket or a short merge lane.
"""

import argparse
import hashlib
import json
from pathlib import Path
import zlib

import numpy as np
from scipy.ndimage import uniform_filter1d
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
LANES = HERE / "lane_counts.json"
WAYS = HERE / "lane_ways.bin"


def through(tags):
    if tags.get("oneway", "no") != "no" or tags.get("highway") == "motorway":
        return 0
    if tags.get("junction") in ("roundabout", "circular"):
        return 0
    count = tags.get("lanes", "")
    if not count.isdigit():
        return 0

    def direction(side):
        turns = tags.get("turn:lanes:" + side, "")
        if turns:
            return sum(x in ("", "none") or "through" in x for x in turns.split("|"))
        n = tags.get("lanes:" + side, "")
        return int(n) if n.isdigit() else 0

    n = int(count)
    a, b = direction("forward"), direction("backward")
    if a + b > n:
        return 0
    if a and b:
        return 2 * min(2, a) if a == b else 0
    if a or b or "turn:lanes" in tags or "lanes:both_ways" in tags:
        return 0
    return n if n in (2, 4) else 0


def sections(ways, scale):
    # Look for the nearest road first, including those of unknown width.
    # Otherwise an access road can inherit the count across a junction.
    rows = []
    for key in sorted(ways):
        item = ways[key]
        xy = np.array([[p["lon"], p["lat"]] for p in item["geometry"]]) * scale
        a, b = xy[:-1], xy[1:]
        lengths = np.linalg.norm(b - a, axis=1)
        good = lengths > 0.001
        if not good.any():
            continue
        a, b, lengths = a[good], b[good], lengths[good]
        count = np.ceil(lengths / 6).astype(int)
        pos = np.repeat(np.arange(len(count)), count)
        t = (
            np.arange(len(pos)) - np.repeat(np.cumsum(count) - count, count) + 0.5
        ) / count[pos]
        points = a[pos] + (b - a)[pos] * t[:, None]
        rows.append(
            np.column_stack(
                [
                    points,
                    (b - a)[pos] / lengths[pos, None],
                    np.full(len(pos), key),
                    np.full(len(pos), through(item["tags"])),
                ]
            )
        )
    return np.vstack(rows)


def observations(leg, ways):
    from register import DRIVE, profile

    root = DRIVE / leg
    index = json.loads((root / "index.json").read_text())
    road = [
        profile.unpack((root / row["file"]).read_bytes()) for row in index["segments"]
    ]

    def column(key):
        return np.concatenate([r[key][:-1] for r in road[:-1]] + [road[-1][key]])

    station, lon, lat, bearing = (column(k) for k in ["s", "lon", "lat", "bearing"])
    scale = np.array(profile._axes(lat.mean()))
    ref = sections(ways, scale)
    distance, near = cKDTree(ref[:, :2]).query(np.column_stack((lon, lat)) * scale)
    vec = np.column_stack([np.sin(np.radians(bearing)), np.cos(np.radians(bearing))])
    dot = np.abs((ref[near, 2:4] * vec).sum(axis=1))
    lanes = ref[near, 5].astype(int)
    lanes[(distance > 12) | (dot < 0.925)] = 0
    # A 205 m moving window on evenly spaced 5 m stations. Allow up to
    # 300 m of missing observations between agreements on the same width.
    s = np.arange(0, station[-1], 5)
    at = np.minimum(np.searchsorted(station, s), len(station) - 1)
    spans = []
    for n in (2, 4):
        yes = lanes[at] == n
        no = lanes[at] == 6 - n
        fit = (uniform_filter1d(yes.astype(float), 41) >= 0.68) & (
            uniform_filter1d(no.astype(float), 41) < 0.03
        )
        ends = np.flatnonzero(np.diff(np.r_[False, fit, False])).reshape(-1, 2)
        runs = []
        for lo, hi in ends:
            if runs and lo - runs[-1][1] <= 60 and not no[runs[-1][1] : lo].any():
                runs[-1][1] = hi
            else:
                runs.append([lo, hi])
        for lo, hi in runs:
            # Keep the default for short junctions and conditional stretches.
            if (hi - lo) * 5 < 2000 or yes[lo:hi].mean() < 0.76:
                continue
            inside = (station >= s[lo]) & (station <= s[hi - 1]) & (lanes == n)
            ids = np.unique(ref[near[inside], 4].astype(int))
            spans.append(
                dict(
                    leg=leg,
                    from_m=int(s[lo]),
                    to_m=int(s[hi - 1]),
                    lanes=n,
                    coverage=round(float(yes[lo:hi].mean()), 3),
                    ways=list(map(int, ids)),
                )
            )
    return sorted(spans, key=lambda r: r["from_m"])


def apply(leg, station, estimate, spans=None):
    lanes = estimate.copy()
    end = -1
    if spans is None:
        spans = json.loads(LANES.read_text())["spans"]
    for row in spans:
        if row["leg"] != leg:
            continue
        start, stop = row["from_m"], row["to_m"]
        if not end < start < stop or row["lanes"] not in (2, 4) or not row["ways"]:
            raise ValueError(("Bad lane span", row))
        lanes[(station >= start) & (station <= stop)] = row["lanes"]
        end = stop
    return lanes


def crossings(leg, station):
    """The flag describes the segment leaving a ruling, up to the far abutment."""
    for row in json.loads(LANES.read_text())["bridges"]:
        if row["leg"] != leg or row["to_m"] > station[-1]:
            continue
        a, b = (np.argmin(abs(station - row[item])) for item in ("from_m", "to_m"))
        if a >= b or row["from_m"] < 0:
            raise ValueError(("Unresolved bridge", row))
        yield a, b


def crossings_in_survey(ways):
    from register import DRIVE, profile

    sites = json.loads((HERE / "relief/record.json").read_text())["sites"]
    for site in sites:
        if "bridge_way" not in site:
            continue
        way = ways[site["bridge_way"]]
        leg = site["leg"]
        if way["tags"].get("bridge") != "yes":
            raise ValueError(("Recheck the crossing", way["id"]))
        ends = [
            profile.locate(DRIVE / leg, p["lon"], p["lat"])
            for p in (way["geometry"][0], way["geometry"][-1])
        ]
        if any(p["separation_m"] > 5 for p in ends):
            raise ValueError(("Crossing moved off the road", way["id"]))
        start, end = sorted(round(p["distance_m"], 3) for p in ends)
        yield dict(leg=leg, way=way["id"], from_m=start, to_m=end)


def reduce_survey(folder):
    """Retain only the way geometry and tags used by this offline fit."""
    records = []
    ways = {}
    for name in ("coast", "middle", "north"):
        record = json.loads((folder / (name + "-ways-query.json")).read_text())
        data = (folder / (name + "-ways.json")).read_bytes()
        if hashlib.sha256(data).hexdigest() != record["sha256"]:
            raise ValueError("Unexpected Overpass result for " + name)
        sheet = json.loads(data)
        records.append(dict(record, as_of=sheet["osm3s"]["timestamp_osm_base"]))
        for row in sheet["elements"]:
            tags = {
                k: v
                for k, v in row["tags"].items()
                if k in ("highway", "junction", "bridge", "oneway")
                or k.startswith(("lanes", "turn:lanes"))
            }
            ways[row["id"]] = dict(geometry=row["geometry"], tags=tags)
    packet = dict(sources=records, ways=ways)
    WAYS.write_bytes(
        zlib.compress(
            json.dumps(packet, sort_keys=True, separators=(",", ":")).encode(), 9
        )
    )


def assemble():
    raw = WAYS.read_bytes()
    packet = json.loads(zlib.decompress(raw))
    ways = {int(k): dict(v, id=int(k)) for k, v in packet["ways"].items()}
    spans = observations("south", ways) + observations("north", ways)
    return dict(
        version=1,
        credit="© OpenStreetMap contributors",
        license="ODbL 1.0",
        terms="https://www.openstreetmap.org/copyright",
        sources=packet["sources"],
        input_sha256=hashlib.sha256(raw).hexdigest(),
        spans=spans,
        bridges=list(crossings_in_survey(ways)),
    )


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    mode = cli.add_mutually_exclusive_group()
    mode.add_argument("--from-responses", type=Path)
    mode.add_argument("--check", action="store_true")
    args = cli.parse_args()
    if args.from_responses:
        reduce_survey(args.from_responses)
    output = assemble()
    if args.check:
        if json.loads(LANES.read_text()) != output:
            raise SystemExit("Rebuild the lane observations")
    else:
        LANES.write_text(json.dumps(output, indent=1, ensure_ascii=False) + "\n")
    print(
        len(output["spans"]),
        "confirmed lane spans and",
        len(output["bridges"]),
        "bridge crossings",
    )

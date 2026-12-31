"""Read the actual packed game data. Check its geometry, terminal matches and source reproducibility."""

import argparse
import hashlib
import tempfile
from pathlib import Path

import numpy as np
import shapely as geom
from tools.landscape import profile, profile_land, profile_links

from build import OUT, PLACE, FORT, HOTEL, SECTIONS, generate, load


def check(folder):
    book = load(folder / "index.json")
    entries = book["segments"]
    assert book["side"] == "right" and [e["id"] for e in entries] == SECTIONS
    assert entries[0]["from_m"] == 0 and entries[-1]["to_m"] == book["distance_m"]
    assert 7350 < book["distance_m"] < 7352
    links = (folder / book["links"]).read_bytes()
    assert hashlib.sha256(links).hexdigest() == book["links_sha256"]
    overlaps = profile_links.unpack(links)
    previous = None
    points = []
    bearings = []
    stations = []
    packets = []
    buildings = []
    colors = set()
    for i, row in enumerate(entries):
        packet = (folder / row["file"]).read_bytes()
        land = (folder / row["land"]).read_bytes()
        assert hashlib.sha256(packet).hexdigest() == row["sha256"] and len(packet) == row["bytes"]
        assert hashlib.sha256(land).hexdigest() == row["land_sha256"] and len(land) == row["land_bytes"]
        p = profile.unpack(packet)
        packets.append(p)
        ground = profile_land.unpack(land)
        assert ground["digest"] == packet[4:36] and ground["widths"].min() >= 3.25
        assert set(np.unique(p["cover"])) <= set(b"OGWSUBTC")
        assert len(np.unique(p["colors"])) > 500
        colors.update(np.unique(p["cover"]))
        assert p["id"] == row["id"] and len(p["buildings"]) == row["buildings"]
        assert (p["lanes"] == 2).all() and (p["width"] >= 6.0).all()
        for key, expected in [("before", i > 0), ("after", i < len(entries) - 1)]:
            k, n = row[key]
            assert (n > 0) == expected
            if expected:
                run = overlaps[k : k + n, -1]
                assert np.all(np.diff(run) > 0) and 290 < abs(run).max() <= 300.01
        xy = p["points"].astype(float) + [row["base_x"], 0, row["base_z"]]
        if previous is not None:
            assert np.array_equal(previous, xy[0]) and stations[-1][-1] == p["s"][0]
        previous = xy[-1]
        points.append(xy[int(i > 0) :])
        bearings.append(p["bearing"][int(i > 0) :])
        stations.append(p["s"][int(i > 0) :])
        for x, z, length, width, angle, _ in p["buildings"].astype(float):
            az = np.radians(angle)
            long = np.array([np.sin(az), -np.cos(az)]) * length / 2
            side = np.array([np.cos(az), np.sin(az)]) * width / 2
            centre = np.array([x, z]) + row["at"]
            buildings.append(
                geom.Polygon([centre + u * long + v * side for u, v in [(-1, 1), (1, 1), (1, -1), (-1, -1)]])
            )
        for layer in book["aprons"][row["id"]].values():
            for coords in layer:
                shape = geom.Polygon(np.reshape(coords, (-1, 2)))
                assert shape.is_valid and shape.distance(geom.LineString(p["points"][:, [0, 2]])) > 3.2
    assert set(b"GWUT") <= colors
    xyz = np.vstack(points)
    s = np.concatenate(stations)
    angle = np.unwrap(np.radians(np.concatenate(bearings).astype(float)))
    line = geom.LineString(xyz[:, [0, 2]])
    assert line.is_simple and np.all(np.diff(s) > 0)
    clearance = geom.distance(line, buildings).min()
    assert clearance > 7 and len(buildings) > 2300
    grade = np.diff(xyz[:, 1]) / np.diff(s)
    radius = 1 / np.max(abs(np.diff(angle) / np.diff(s)))
    assert radius > 11 and abs(grade).max() < 0.12 and abs(np.diff(grade)).max() < 0.025
    assert 98 < xyz[:, 1].max() < 101 and 11 < xyz[:, 1].min() < 14
    print(
        "Buildings, minimum clearance, minimum radius, grade limits",
        len(buildings),
        clearance,
        radius,
        grade.min(),
        grade.max(),
    )

    def terminal(name, path, frame, part, target, lane):
        station = book["story_stations_m"][name]

        def at(values):
            return np.interp(station, part["s"], values)

        x, z = frame.metres(at(part["lon"]), at(part["lat"]))
        bearing = at(part["bearing"])
        side = np.array([np.cos(np.radians(bearing)), 0.0, np.sin(np.radians(bearing))])
        pose = np.array([x, at(part["points"][:, 1]), z]) + side * at(part["width"]) / 4
        assert np.linalg.norm(pose - target) < 0.65 and abs(pose[1] - target[1]) < 0.01
        lanes = load(PLACE / "game/data/story" / path / "network.json")["lanes"]
        street = next(item for item in lanes if item["id"] == lane)
        run = np.reshape(street["points"], (-1, 3))
        gap = geom.Point(pose[[0, 2]]).distance(geom.LineString(run[:, [0, 2]]))
        assert gap < 1.9 and street["name"] in ("Long Avenue", "Bush Street")
        print(name, "station", station, "story XYZ", pose, "bearing", bearing, "lane distance", gap)

    terminal("sf_fort", "sf_fort/fort_point/town", FORT, packets[0], [410.5, 26.8, 398.0], 6)
    terminal("sf_bush", "sf_bush", HOTEL, packets[-1], [-88.0, 51.9, 37.8], 43)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument(
        "--rebuild", type=Path, help="Also compare a fresh offline build in this scratch folder"
    )
    args = parser.parse_args()
    check(args.out)
    if args.rebuild:
        with tempfile.TemporaryDirectory(dir=args.rebuild) as tmp:
            folder = Path(tmp) / "out"
            generate(Path(tmp), folder)
            assert sorted(p.name for p in folder.iterdir()) == sorted(p.name for p in args.out.iterdir())
            for file in folder.iterdir():
                assert file.read_bytes() == (args.out / file.name).read_bytes(), file.name
            print("All packets and catalogue reproduced byte for byte")

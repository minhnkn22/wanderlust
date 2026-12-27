"""Build the reproducible Slice 1 model street fixture using Atum World's tools/streets.

Run with:
    PYTHONPATH=~/anka-world ~/Wanderlust-native/tools/py/bin/python3 places/bixby/sources/story/build_fixtures.py
"""
import json
import math
import os
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
BIXBY = HERE.parents[1]
OUT = BIXBY / "game/data/story"
ENGINE = Path(os.environ.get("ATUM", Path.home() / "anka-world")).expanduser().resolve()
sys.path.insert(0, str(ENGINE))

from tools.streets import build as build_street


# Invented local street coordinate frame (metres -> degrees).
LAT0 = 34.0100
LON0 = -118.4565
M_NORTH = 110922.0
M_EAST = 111320.0 * math.cos(math.radians(LAT0))


def to_ll(x: float, z: float) -> tuple[float, float]:
    """Local metres (x east, z south) to (lon, lat)."""
    lat = LAT0 - z / M_NORTH
    lon = LON0 + x / M_EAST
    return lon, lat


def write_model_osm(map_dir: Path) -> None:
    """Create a 220 m model street with cross streets and plain block buildings.

    Open lots on the east side (x >= +10.0):
      - z in [+54, +76]: Guest room shell (Santa Monica end)
      - z in [-72, -44]: Cafe shell (Santa Monica end)
      - z in [+26, +52]: Hotel shell (San Francisco end)
    """
    map_dir.mkdir(parents=True, exist_ok=True)
    nodes = []
    ways = []
    nid = 1
    wid = 1

    def add_node(x: float, z: float) -> int:
        nonlocal nid
        i = nid
        nid += 1
        lon, lat = to_ll(x, z)
        nodes.append(f'<node id="{i}" lat="{lat:.10f}" lon="{lon:.10f}"/>')
        return i

    def add_way(pts: list[int], tags: dict[str, str]) -> None:
        nonlocal wid
        i = wid
        wid += 1
        nds = "".join(f'<nd ref="{p}"/>' for p in pts)
        tgs = "".join(f'<tag k="{k}" v="{v}"/>' for k, v in tags.items())
        ways.append(f'<way id="{i}">{nds}{tgs}</way>')

    main_zs = [-112, -96, -72, -48, -24, 0, 24, 48, 72, 96, 112]
    main_ids = {z: add_node(0.0, float(z)) for z in main_zs}
    add_way(
        [main_ids[z] for z in main_zs],
        {"highway": "residential", "name": "Model Street", "lanes": "2", "width": "9.0"},
    )

    for cz, name in [(96, "South Cross (Model)"), (-96, "North Cross (Model)")]:
        xs = [-48, -24, 0, 24, 48]
        pts = [main_ids[cz] if x == 0 else add_node(float(x), float(cz)) for x in xs]
        add_way(pts, {"highway": "residential", "name": name, "lanes": "2", "width": "8.0"})

    west_houses = [
        (-78, -64, 2),
        (-56, -42, 2),
        (-34, -20, 1),
        (-12, 2, 2),
        (10, 24, 2),
        (32, 46, 1),
        (54, 68, 2),
        (74, 86, 2),
    ]
    for z0, z1, levels in west_houses:
        c = [add_node(-21.0, z0), add_node(-10.5, z0), add_node(-10.5, z1), add_node(-21.0, z1)]
        add_way(c + [c[0]], {"building": "yes", "building:levels": str(levels)})

    east_houses = [
        (-86, -74, 2),
        (-40, -26, 2),
        (-20, -6, 1),
        (2, 18, 2),
        (78, 88, 2),
    ]
    for z0, z1, levels in east_houses:
        c = [add_node(10.5, z0), add_node(21.0, z0), add_node(21.0, z1), add_node(10.5, z1)]
        add_way(c + [c[0]], {"building": "yes", "building:levels": str(levels)})

    w, s = to_ll(-56.0, 120.0)
    e, n = to_ll(56.0, -120.0)
    (map_dir / "map.osm").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n<osm version="0.6">\n'
        + "\n".join(nodes + ways)
        + "\n</osm>\n"
    )
    (map_dir / "map.json").write_text(
        json.dumps(
            {
                "box": [s, w, n, e],
                "credit": "Model street (not the real place) · Atum World",
            },
            indent=2,
        )
    )
    (map_dir / "changes.json").write_text("{}\n")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    town_out = OUT / "town"
    with tempfile.TemporaryDirectory(prefix="story_street_") as tmp:
        map_dir = Path(tmp) / "map"
        write_model_osm(map_dir)
        report = build_street.build(
            map_dir,
            town_out,
            {"country": False, "side": "right"},
            {},
        )
        print("Street build report:", json.dumps({k: v for k, v in report.items() if k != "other_levels"}))
        if report.get("broken"):
            raise SystemExit(f"Street build has broken items: {report['broken']}")

    total = sum(p.stat().st_size for p in OUT.rglob("*") if p.is_file())
    print(f"Story street fixture written to {OUT} ({total // 1024} KB total)")


if __name__ == "__main__":
    main()

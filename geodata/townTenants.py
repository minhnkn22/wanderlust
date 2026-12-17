"""Join existing OpenFreeMap POI categories to nearby roof polygons offline."""

from collections import Counter, defaultdict
import json, math, subprocess
import numpy as np
from shapely import Point, Polygon, STRtree
from townLots import ROOT, ROUTE, Window
from get import get

# Only types supported by the roadside sign atlas. Do not transfer names.
TYPES = {
    t: t
    for t in "cafe music bakery florist optician restaurant books clothes gift architect studio photo".split()
}
TYPES.update(
    {
        "fast_food": "restaurant",
        "supermarket": "produce",
        "greengrocer": "produce",
        "convenience": "produce",
        "second_hand": "clothes",
        "musical_instrument": "music",
        "copyshop": "print",
        "photographer": "photo",
        "juice_bar": "juice",
        "surf": "surf",
    }
)


def tile(lon, lat):
    return int((lon + 180) / 360 * 16384), int(
        (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * 16384
    )


def coord(i, j, u, v, extent):
    return (i + u / extent) * 360 / 16384 - 180, math.degrees(
        math.atan(math.sinh(math.pi * (1 - 2 * (j + v / extent) / 16384)))
    )


def hints(w, rows):
    # Query in geographic space before mapping back through the matched lot.
    shapes = []
    offsets = []
    tiles = set()
    for row in rows:
        x, z, s, lat, lon = [
            np.interp(row["s"], w.rows[:, 2], w.rows[:, n]) for n in range(5)
        ]
        dx, dz = w.xy(lon, lat)
        ox, oz = dx - x, dz - z
        offsets.append((ox, oz))
        roof = Polygon([(ox + row["x"] + a, oz + row["z"] + b) for a, b in row["ring"]])
        shapes.append(roof)
        for a, b in roof.buffer(3).envelope.exterior.coords:
            tiles.add(tile(w.lon + a / w.scale, w.lat - b / 110980))
    index = STRtree(shapes)
    found = defaultdict(list)
    seen = set()
    for i, j in sorted(tiles):
        layer = get(i, j).get("poi", {})
        for f in layer.get("features", []):
            if f["geometry"]["type"] != "Point":
                continue
            category = TYPES.get(f["properties"].get("subclass"))
            if not category:
                continue
            u, v = f["geometry"]["coordinates"]
            extent = layer["extent"]
            if not (0 <= u < extent and 0 <= v < extent):
                continue
            x, z = w.xy(*coord(i, j, u, v, extent))
            p = Point(x, z)
            match = index.query(p.buffer(3))
            if not len(match):
                continue
            gap, lot, k = min((p.distance(shapes[k]), rows[k]["id"], k) for k in match)
            if gap > 3:
                continue
            ox, oz = offsets[k]
            key = (lot, category, round(x - ox, 2), round(z - oz, 2))
            if key in seen:
                continue
            seen.add(key)
            found[lot].append(dict(type=category, x=key[2], z=key[3]))
    return found


def compile_hints(pack, manifest, route):
    found = {}
    for region in manifest["regions"]:
        w = Window(region, route, manifest["halfLength"], manifest["radius"])
        rows = [r for r in pack["lots"] if r["town"] == w.id]
        found.update(hints(w, rows))
    return dict(
        version=1,
        byId={
            k: sorted(v, key=lambda t: (t["x"], t["z"], t["type"]))
            for k, v in sorted(found.items())
        },
    )


if __name__ == "__main__":
    manifest = json.loads((ROOT / "geodata/townLots.json").read_text())
    data = ROOT / "src/data"
    pack = json.loads((data / "townLots.json").read_text())
    route = np.asarray(
        json.loads(
            subprocess.check_output(
                ["node", "--input-type=module", "-e", ROUTE], cwd=ROOT
            )
        )
    )
    out = compile_hints(pack, manifest, route)
    print(
        len(out["byId"]),
        Counter(r["type"] for rows in out["byId"].values() for r in rows),
    )
    (data / "townTenants.json").write_text(
        json.dumps(out, separators=(",", ":")) + "\n"
    )

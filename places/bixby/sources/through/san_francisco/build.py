"""Fort Point to Bush Street. See README.md for sources, regeneration and checks."""

import argparse
import json
import tempfile
from pathlib import Path

import numpy as np
import shapely as geom
from PIL import Image
from scipy.ndimage import gaussian_filter1d, map_coordinates
from scipy.spatial import cKDTree
from shapely.ops import substring
from tools.landscape import profile, profile_land, profile_links
from tools.streets.town import Plane, polygons

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[2]
ROOT = PLACE.parents[1]
GEO = ROOT / "geodata"
BUSH = PLACE / "sources/streets/sf_bush"
OUT = PLACE / "game/data/through/city"
FORT = Plane(37.8095, -122.4747)
HOTEL = Plane(37.79025, -122.4098)
ORIGIN = np.array([FORT.lon, FORT.lat])
SCALE = np.array([FORT.east, -FORT.north])
END = np.array(FORT.metres(HOTEL.lon - 88 / HOTEL.east, HOTEL.lat - 37.8 / HOTEL.north))
OFFSETS = np.array([0, 5.8, 8, 10, 13, 18, 26, 38, 55, 80, 115, 165, 245, 350, 465])
OFFSETS = np.r_[-OFFSETS[:0:-1], OFFSETS]
SECTIONS = ["city_lincoln", "city_presidio", "city_bush", "city_nob_hill"]


def load(path):
    return json.loads(path.read_text())


def write(path, obj):
    path.write_text(json.dumps(obj, separators=(",", ":"), allow_nan=False, ensure_ascii=False) + "\n")


# Inverse of geodata/extract.py. District X is almost south, Z almost west.
spec = load(ROOT / "src/builder/districts/sf.json")["geo"]
tile = np.array(spec["tile"]) + np.array(spec["origin"]) / 4096
unit = 40075016.69 / 16384 / np.cosh(np.pi * (1 - tile[1] / 8192))
a = np.radians(spec["rotation"])
inverse = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]) / unit


def district(coords):
    u, v = (np.reshape(coords, (-1, 2)) @ inverse + tile).T
    lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - v / 8192))))
    return (np.column_stack((u * 360 / 16384 - 180, lat)) - ORIGIN) * SCALE


def chain(points):
    return np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]


def route(sf):
    # Match by street and a tie near each end, independent of feature order.
    names = ("Long Avenue", "Lincoln Boulevard", "Presidio Boulevard", "Presidio Avenue", "Bush Street")
    lines = [(name, geom.LineString(district(b))) for name, b in sf["labels"] if name in names]
    ties = [
        [414.8, 394.2],
        [405, 403],
        [423, 450],
        [1170, 921],
        [1497, 837],
        [1774, 958],
        [1809, 977],
        [1830, 989],
        [1857, 1002],
        [1872, 1006],
        [1945, 1141],
        [2052, 1294],
        [2377, 1975],
        [2442, 2377],
        [2488, 2678],
        [3792, 2468],
        [4357, 2377],
        END,
    ]
    pieces = []
    streets = [name for name, count in zip(names, [1, 9, 2, 2, 3]) for _ in range(count)]
    for name, start, end in zip(streets, ties[:-1], ties[1:], strict=True):
        p, q = geom.Point(start), geom.Point(end)
        line = min((way for n, way in lines if n == name), key=lambda way: way.distance(p) + way.distance(q))
        # The map's roundabout has a short unlabelled arc between its two exits.
        assert line.distance(p) < 12 and line.distance(q) < 4, (name, start, end)
        part = substring(line, line.project(p), line.project(q))
        pieces.extend(part.coords)
    # Tie the last few metres to the eastbound centre lane of the story survey.
    axis = np.array([1.0, load(BUSH / "street.json")["line"][0]])
    axis /= np.linalg.norm(axis)
    last = END + 5 * axis - 1.68 * np.array([-axis[1], axis[0]])
    pieces[-1:] = [last - 90 * axis, last]
    raw = geom.LineString(pieces).simplify(0.35)
    # Smooth sparse vertices at 1 m spacing, retaining a tangent at both ends.
    p = np.array(raw.coords)
    lead = 8 * (p[0] - p[1])
    extended = geom.LineString([p[0] + lead, *p, last + 50 * axis])
    samples = np.arange(-40, raw.length + 42)
    values = geom.get_coordinates(geom.line_interpolate_point(extended, samples + np.linalg.norm(lead)))
    smooth = gaussian_filter1d(values, 9.0, axis=0)
    at_bush = raw.project(geom.Point(ties[14]))
    corner = np.abs(samples - at_bush) < 65
    smooth[corner] = gaussian_filter1d(values, 14.0, axis=0)[corner]
    path = geom.LineString(np.vstack([smooth[(samples >= 0) & (samples < raw.length - 1)], last]))
    # Denser stations on the turns. Keep gentle grades through street intersections.
    d = np.arange(0.0, path.length, 2.0)
    pos = geom.get_coordinates(geom.line_interpolate_point(path, d))
    curvature = np.linalg.norm(np.gradient(np.gradient(pos, axis=0), axis=0), axis=1) / 4
    take = ((d % 6 == 0) | (curvature > 0.006)) & (d < path.length - 1.8)
    pos = np.vstack([pos[take], last])
    s = chain(pos)
    tangent = np.gradient(pos, s, axis=0, edge_order=2)
    heading = np.arctan2(tangent[:, 0], -tangent[:, 1])
    cross = np.column_stack((np.cos(heading), np.sin(heading)))
    turn = s[np.argmin(np.linalg.norm(pos - ties[14], axis=1))]
    return pos, s, cross, np.degrees(heading) % 360, turn, raw


def raster(points, zoom):
    lon, lat = (ORIGIN + points / SCALE).reshape(-1, 2).T
    u = (lon + 180) / 360 * 2**zoom
    v = (1 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) * 2 ** (zoom - 1)
    # Sample through tile edges. The source pixels record their centres.
    x, z = u * 256 - 0.5, v * 256 - 0.5
    out = np.zeros((len(x), 3))
    tiles = {}
    for dx in (0, 1):
        for dz in (0, 1):
            i, j = np.floor(x).astype(int) + dx, np.floor(z).astype(int) + dz
            weight = abs(1 - dx - x % 1) * abs(1 - dz - z % 1)
            for col, row in np.unique(np.column_stack((i // 256, j // 256)), axis=0):
                pick = (i // 256 == col) & (j // 256 == row)
                name = f"14-{col}-{row}.png" if zoom == 14 else f"air-13-{col}-{row}.jpg"
                path = HERE / name if (HERE / name).is_file() else GEO / name
                if path not in tiles:
                    tiles[path] = np.asarray(Image.open(path).convert("RGB"))
                img = tiles[path]
                out[pick] += img[j[pick] % 256, i[pick] % 256] * weight[pick, None]
    out = out.reshape((*points.shape[:-1], 3))
    print("Source tiles", sorted(path.name for path in tiles))
    return out @ [256.0, 1.0, 1 / 256] - 32768 if zoom == 14 else out


def elevation(s, grid):
    ground = raster(grid, 14)
    for folder, frame in [(PLACE / "sources/stretches/sf_gate/map", FORT), (BUSH, HOTEL)]:
        src = np.load(folder / "heights.npz")
        xy = (ORIGIN + grid / SCALE - [frame.lon, frame.lat]) * [frame.east, -frame.north]
        ij = ((xy - src["at"]) / src["step"])[..., ::-1]
        y = map_coordinates(src["height"], np.moveaxis(ij, -1, 0), order=1, mode="nearest")
        weight = np.clip(
            np.minimum(ij, np.array(src["height"].shape) - 1 - ij).min(-1) * src["step"] / 24.0, 0, 1
        )
        ground += (y - ground) * weight
    # Terrarium is bare ground, not a road profile. Average across the carriageway
    # and filter in metres, then ease to the built street levels at both ends.
    centre = np.argmin(abs(OFFSETS))
    measured = np.median(ground[:, centre - 1 : centre + 2], axis=1)
    metre = np.arange(np.ceil(s[-1]) + 1)
    smooth = gaussian_filter1d(np.interp(metre, s, measured), 15, mode="nearest")
    y = np.interp(s, metre, smooth)
    for at, level in [(5.5, 26.8), (s[-1] - 5, 51.9)]:
        y += (level - np.interp(at, s, y)) * np.exp(-(((s - at) / 60) ** 2))
    return ground, y, measured


def landscape(sf, grid, ground):
    rgb = raster(grid, 13)
    r, g, b = rgb.transpose(2, 0, 1)
    green = (g > r + 2) & (g > b + 26)
    cover = np.where(green, np.where(g < 95, "T", "C"), "U")
    tree = cKDTree((load(HERE / "trees.json") - ORIGIN) * SCALE)
    cover[tree.query(grid)[0] < 3.8] = "T"
    x, z = grid.transpose(2, 0, 1)
    for key, code in [("grass", "G"), ("wood", "W"), ("rock", "B"), ("sand", "S"), ("sea", "O")]:
        mask = geom.union_all([geom.Polygon(district(p)).buffer(0) for p in sf[key]])
        geom.prepare(mask)
        cover[geom.contains_xy(mask, x, z)] = code
    # Broad Presidio grass polygons include dark, green canopy in the aerial.
    cover[(cover == "G") & (g < 108) & (g > b + 22) & (g >= r)] = "T"
    # This is land cover, not bathymetry. Hold mapped water below the tide.
    wet = cover == "O"
    ground[wet] = np.minimum(ground[wet], -0.5)
    return rgb.round().astype(int) @ [65536, 256, 1], cover


def buildings(sf, line, ends):
    # Replace the district's outlines around the hotel with the local 3D survey.
    surveyed = load(BUSH / "buildings.json")["buildings"]
    known = [(geom.Polygon((item["rings"][0] - ORIGIN) * SCALE), item["height"]) for item in surveyed]
    patch = geom.union_all([p.buffer(0.1) for p, _ in known])
    geom.prepare(patch)
    corridor = line.buffer(205)
    geom.prepare(corridor)
    lots = []
    for height, ring in sf["blocks"]:
        shape = geom.Polygon(district(ring))
        if shape.area > 15 and geom.intersects(corridor, shape) and not geom.intersects(patch, shape):
            lots.append((shape, height))
    lots.extend(known)
    parts = [[] for _ in ends]
    for shape, height in lots:
        box = shape.convex_hull.minimum_rotated_rectangle
        if box.geom_type != "Polygon" or height < 2.5:
            continue
        # Pull a rectangle inside ragged roof lines, keeping gaps between houses.
        inset = min(0.966, np.sqrt(shape.area / box.area))
        p, q, r = np.asarray(box.exterior.coords)[:3]
        length, width = np.linalg.norm([q - p, r - q], axis=1) * inset
        center = (p + r) * 0.5
        point = geom.Point(center)
        if min(length, width) < 3 or max(length, width) > 145 or line.distance(point) > 205:
            continue
        if box.distance(line) < 7.65:
            continue
        direction = np.degrees(np.arctan2(q[0] - p[0], p[1] - q[1])) % 180
        station = line.project(point)
        if station <= 0 or station >= line.length:
            continue  # beyond the end of the measured ground
        part = np.searchsorted(ends, station)
        parts[part].append(
            [
                *(ORIGIN + center / SCALE),
                round(length, 2),
                round(width, 2),
                round(direction, 2),
                round(height, 2),
            ]
        )
    return [sorted(batch) for batch in parts]


def fronts():
    region = load(BUSH / "style.json")
    styles = []
    for colour, pattern in zip(
        region["palettes"], ["home", "home", "office", "flats", "home", "flats", "shop", "shop", "home"]
    ):
        wall, trim, frame, roof = region["colours"][colour][:4]
        style = dict(pattern=pattern, wall=wall, trim=trim, frame=frame, roof=roof, sash=True, bay=2.9)
        if pattern == "home":
            style.update(skin="boards", rise=0.85)
        if pattern == "shop":
            style.update(canopy=0.68)
        if pattern == "flats":
            style.update(balcony=0.55)
        styles.append(style)
    return dict(
        styles=styles,
        detail=64,
        rules=[
            dict(height=13, area=375, pick=[0, 1, 3, 4, 5, 8]),
            dict(height=20, pick=[3, 5, 6, 7]),
            dict(pick=[2, 3, 5, 6]),
        ],
    )


def side_streets(sf, axis):
    # Only keep mapped public roads meeting the drive at grade. A separate
    # crossing is an apron on the same land, never a second navigation graph.
    nearby = axis.buffer(5)
    parallel = axis.buffer(14)
    shared = axis.buffer(3.2)
    geom.prepare(parallel)
    geom.prepare(nearby)
    roads = []
    for width, coords, _, layer, kind in sf["roads"]:
        if layer or kind not in ("minor", "tertiary", "secondary", "primary"):
            continue
        road = geom.LineString(district(coords))
        if geom.intersects(nearby, road) and not geom.contains(parallel, road):
            # A tile can merge the through road and a turning branch.
            road = road.difference(shared)
            roads.append(road.buffer(min(6, width * 0.45), cap_style="flat", quad_segs=2))
    return geom.union_all(roads).intersection(axis.buffer(78))


def aprons(sf, s, pos, entries, output):
    side = side_streets(sf, geom.LineString(pos))
    result = {}
    for entry in entries:
        part = profile.unpack((output / entry["file"]).read_bytes())
        i, j = np.searchsorted(s, [entry["from_m"], entry["to_m"]])
        centre = part["points"][:, [0, 2]].astype(float)
        path = geom.LineString(centre)
        # Project the edge of every cross street with the same local shift
        # as the nearest station. Widths follow Atum's tapered, packed deck.
        shift = centre - pos[i : j + 1]
        tree = cKDTree(pos[i : j + 1])
        nearby = side.intersection(geom.LineString(pos[i : j + 1]).buffer(75, cap_style="flat"))
        streets = geom.transform(nearby, lambda xy: xy + shift[tree.query(xy)[1]]).buffer(0)
        terrain = profile_land.unpack((output / entry["land"]).read_bytes())
        angles = np.radians(part["bearing"].astype(float))
        right = np.column_stack((np.cos(angles), np.sin(angles))) * terrain["widths"][:, None]
        road = geom.Polygon(np.vstack([centre + right, (centre - right)[::-1]])).buffer(0.08)
        crossings = streets.simplify(0.35).difference(road)
        # Pavements follow the city grid from Presidio Avenue onward.
        walk = geom.Polygon()
        if entry["to_m"] > 3500:
            street = substring(path, max(0, 3500 - entry["from_m"]), path.length)
            walk = street.buffer(7.65, cap_style="flat").difference(road.union(crossings))

        def rings(shape):
            flat = []
            for poly in polygons(geom.set_precision(shape.simplify(0.06), 0.01)):
                if poly.area < 6:
                    continue
                if poly.interiors:
                    for tri in polygons(geom.constrained_delaunay_triangles(poly)):
                        flat.append(np.array(tri.exterior.coords)[:-1].round(2).flatten().tolist())
                    continue
                flat.append(np.array(poly.exterior.coords)[:-1].round(2).flatten().tolist())
            return flat

        result[entry["id"]] = dict(paving=rings(crossings), walks=rings(walk))
    return result


def generate(source, output):
    sf = load(ROOT / "src/data/sf.json")
    pos, s, cross, bearing, turn, raw = route(sf)
    grid = pos[:, None] + cross[:, None] * OFFSETS[None, :, None]
    ground, y, measured = elevation(s, grid)
    colors, cover = landscape(sf, grid, ground)
    alignment = geom.LineString(pos)
    split = [0, *np.searchsorted(s, [1920, turn + 300, 5890]), len(s) - 1]
    lots = buildings(sf, alignment, s[split[1:]])
    base = dict(version=1, offsets_m=OFFSETS.tolist())
    index = dict(
        base,
        distance_m=s[-1],
        side="right",
        segments=[],
        fronts=fronts(),
        story_stations_m=dict(sf_fort=5.5, sf_bush=s[-1] - 5),
        credit="© OpenStreetMap contributors (ODbL 1.0), OpenFreeMap / OpenMapTiles. USGS, Mapzen, DataSF.",
        license="https://opendatacommons.org/licenses/odbl/1-0/",
        datum="Approximate NAVD88 metres, tied to USGS 3DEP at both story streets",
    )
    # Both through lanes are available for a return trip. Keep the wider
    # Bush carriageway with kerbside space instead of three eastbound lanes.
    rows = []
    for k, distance in enumerate(s):
        width = np.interp(distance, [0, 50, turn - 30, turn + 30], [6.1, 6.6, 6.6, 6.72])
        shoulder = np.interp(distance, [0, 50, turn - 30, turn + 30], [0.25, 0.5, 0.5, 1.68])
        rows.append(
            [
                distance,
                *(ORIGIN + pos[k] / SCALE),
                round(y[k], 3),
                round(bearing[k], 5),
                0,
                ground[k].round(2).tolist(),
                colors[k].tolist(),
                "".join(cover[k]),
                2,
                round(width, 3),
                round(shoulder, 3),
                None,
            ]
        )
    for name, a, b, batch in zip(SECTIONS, split, split[1:], lots):
        write(source / (name + ".json"), dict(base, id=name, rows=rows[a : b + 1], buildings=batch))
        index["segments"].append(dict(id=name, file=name + ".json"))
    write(source / "index.json", index)
    profile.pack(source, output)
    packed = profile_land.prepare(output, sea_level=0.97, ocean="O")
    packed["aprons"] = aprons(sf, s, pos, packed["segments"], output)
    write(output / "index.json", packed)
    final = profile_links.prepare(output, reach=300)
    print(
        "Station, Bush turn, peak alignment error (m)",
        s[-1],
        turn,
        geom.distance(geom.points(pos), raw).max(),
    )
    print(
        "Elevation range, RMS and maximum residual (m)",
        y.min(),
        y.max(),
        np.sqrt(np.mean((y - measured) ** 2)),
        abs(y - measured).max(),
    )
    print("Grade range", np.min(np.diff(y) / np.diff(s)), np.max(np.diff(y) / np.diff(s)))
    for item in final["segments"]:
        print(
            item["id"],
            item["from_m"],
            item["to_m"],
            item["rows"],
            item["buildings"],
            item["bytes"],
            item["land_bytes"],
        )
    return final


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True)
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args()
    args.work.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=args.work) as tmp:
        generate(Path(tmp), args.out)

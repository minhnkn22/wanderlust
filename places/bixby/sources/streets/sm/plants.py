"""Street trees, hedges, garden walls and shrubs beside the way from Dewey Street to Berkeley Street.

    python3 plants.py ATUM WORK city       # the city's list of its trees: kind, height, place. trees_known.json
    python3 plants.py ATUM WORK high       # how high plants stand, out of the laser's points: high.npz, and seen.png in WORK
    python3 plants.py ATUM WORK hedges     # hedges and garden walls: edges.json
    python3 plants.py ATUM WORK grow       # trees and shrubs where they stand: WORK/trees.*, WORK/low.*
    python3 plants.py ATUM WORK lanes      # where the drawn town has asphalt: WORK/lanes.npz, after each build of the town and before street.py. `grow` does it too
    python3 plants.py ATUM WORK place      # those of all stretches, without the square round the guest room, which has plants of its own: the game's sm_plants

A fourth word names a stretch with a folder of its own, olympic or shore; without it the steps are those of the first, from Dewey Street to Berkeley Street. `place` always takes all.

ATUM is a checkout of the engine. WORK has laser/I_J.npz, the survey's points by squares of 128 m (x, z, y, kind, nth: see laser.py), and photo/I_J.webp, NAIP 2022 by squares of 64 m.
Only `city` asks anybody anything, and only for the box of the streets and three facts of each tree.
"""
import collections
import glob
import json
import os
import subprocess
import sys
import urllib.parse
import urllib.request
import zlib
from pathlib import Path

import numpy as np
import shapely
from PIL import Image, ImageDraw
from scipy import ndimage
from shapely.geometry import LineString, Polygon, box
from shapely.ops import substring

HERE = Path(__file__).resolve().parent
GAME = Path(os.environ.get("GAME", HERE.parents[2] / "game/data/story"))
ATUM, WORK, STEP = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3]
# A stretch of the way has a folder of its own beside this file, with leg.json. Without one it is the first, whose files lie here.
OWN = HERE / sys.argv[4] if len(sys.argv) > 4 else HERE
LEG = json.loads((OWN / "leg.json").read_text()) if OWN != HERE else {}
sys.path.insert(0, str(ATUM))
from kerb import Beside, aside, edges, outlines, survey
from solid import thick
from tools.houses import bounds
from tools.measuring import canopy
from tools.streets import coloured
from tools.streets.town import Plane

town = json.loads((GAME / "sm/town.json").read_text())
plane = Plane(town["latitude"], town["longitude"])
ROUTES = [LineString([plane.metres(*p) for p in r]) for r in json.loads((HERE / "map.json").read_text())["strip"]["route"]]
WAYS = [substring(ROUTES[2], *LEG["way"])] if LEG else ROUTES[:2]
WAY = shapely.union_all(WAYS)
# North-west corner, and metres to the east and to the south.
CORNER, WIDE, DEEP, REACH = (*LEG["area"], 60) if LEG else ((-660, -1424), 1330, 2850, 60)
LEGS = ["olympic", "shore"]
SQUARE, HALF = (436.6, 1229.86), 75.0

# What of the engine's kinds stands for which of the city's. The shape is right, the leaf only near.
KINDS = {"crape": "Lagerstroemia", "pepper": "Schinus Geijera Arbutus Leptospermum", "box": "Lophostemon Stenocarpus Pittosporum Brachychiton Cinnamomum Tristaniopsis Magnolia Metrosideros Eugenia Eriobotrya", "fig": "Ficus Cupaniopsis Quercus Ceratonia Rhus",
         "rain": "Koelreuteria Bauhinia Parkinsonia Cercidium Albizia Ailanthus Fraxinus Ulmus Robinia Ginkgo Prunus Pyrus Cercis Cassia Erythrina", "yew": "Afrocarpus Podocarpus Dracaena", "jacaranda": "Jacaranda", "plane": "Platanus", "sweetgum": "Liquidambar",
         "pine": "Casuarina Pinus Cupressus Hesperocyparis Agathis Juniperus", "gum": "Eucalyptus Corymbia Acacia", "fan_palm": "Washingtonia Brahea Trachycarpus Chamaerops", "date_palm": "Phoenix Syagrus Roystonea Wodyetia Archontophoenix Howea"}
# How broad the head of a palm is, in metres, whatever its height: from, to, and where the laser saw none.
HEADS = {"fan_palm": (3.2, 5.2, 4.2), "date_palm": (5.5, 9.0, 7.5)}


def write(name, said): (OWN / name).write_text(json.dumps(said, separators=(",", ":")) + "\n")


def city():
    genus = {g: k for k, row in KINDS.items() for g in row.split()}
    west, north, east, south = WAY.buffer(70).bounds
    degrees = lambda x, z: (town["longitude"] + x / plane.east, town["latitude"] - z / plane.north)
    (lo0, la1), (lo1, la0) = degrees(west, north), degrees(east, south)
    rows = []
    while len(rows) % 5000 == 0:
        ask = (f'SELECT "name_botanical","height_min","height_max","latitude","longitude" FROM "54d5b905-d4b5-4b5d-8e68-823df6c04b2f" WHERE "latitude" BETWEEN {la0:.6f} AND {la1:.6f} AND "longitude" BETWEEN {lo0:.6f} AND {lo1:.6f} '
               f'ORDER BY "latitude","longitude" LIMIT 5000 OFFSET {len(rows)}')
        url = "https://data.santamonica.gov/api/3/action/datastore_search_sql?" + urllib.parse.urlencode({"sql": ask})
        got = json.load(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "generic-client/1.0"}), timeout=60))["result"]["records"]
        rows += got
        if not got: break
    out, no = [], collections.Counter()
    for r in rows:
        name = r["name_botanical"].strip()
        x, z = plane.metres(float(r["longitude"]), float(r["latitude"]))
        if WAY.distance(shapely.Point(x, z)) >= REACH: continue
        kind = genus.get(name.split(" ")[0])
        # Bottlebrushes are round, paperbarks are not.
        if name.startswith("Melaleuca"): kind = "pepper" if "citrina" in name or "viminalis" in name else "paper"
        if not kind: no[name] += 1
        else: out.append([kind, round(x, 2), round(z, 2), round(max(float(r["height_min"] or 0), 8) * 0.3048, 1), round(max(float(r["height_max"] or 0), 12) * 0.3048, 1)])
    write("trees_known.json", {"credit": "City of Santa Monica, Trees Inventory, ODC-BY 1.0", "trees": out})
    print(len(out), collections.Counter(o[0] for o in out), "left out", dict(no))


def squares(near):
    for file in sorted((WORK / "laser").glob("*.npz")):
        a, b = map(int, file.stem.split("_"))
        if box(a * 128, b * 128, a * 128 + 128, b * 128 + 128).distance(near) < 22: yield a, b, file


def high():
    step, pad = 0.5, 30
    shape = (int(DEEP / step), int(WIDE / step))
    tall, twice, every = np.zeros(shape, "f4"), np.zeros(shape, "f4"), np.zeros(shape, "f4")
    for file in sorted((WORK / "laser").glob("*.npz")):
        a, b = map(int, file.stem.split("_"))
        x0, z0, got = a * 128, b * 128, []
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                near = WORK / f"laser/{a + i}_{b + j}.npz"
                if not near.exists(): continue
                d = survey(near)
                k = (d["x"] > x0 - pad) & (d["x"] < x0 + 128 + pad) & (d["z"] > z0 - pad) & (d["z"] < z0 + 128 + pad)
                got.append([d[q][k] for q in ("x", "z", "y", "kind", "nth")])
        x, z, y, kind, nth = (np.concatenate(v) for v in zip(*got))
        i0, j0 = round((x0 - CORNER[0]) / step), round((z0 - CORNER[1]) / step)
        if i0 < 0 or j0 < 0 or j0 + 256 > shape[0] or i0 + 256 > shape[1]: continue
        h, _, _ = canopy.above(x.astype("f8"), z.astype("f8"), y.astype("f8"), kind, CORNER, step, (376, 376), (i0 - 60, j0 - 60))
        here = np.s_[j0:j0 + 256, i0:i0 + 256]
        tall[here] = h[60:-60, 60:-60]
        i, j = canopy.cell((x - CORNER[0]) / step) - i0, canopy.cell((z - CORNER[1]) / step) - j0
        k = ~np.isin(kind, (2, 7, 18)) & (i >= 0) & (j >= 0) & (i < 256) & (j < 256)
        for into, which in ((twice, k & (nth > 1)), (every, k)): into[here] = np.histogram2d(j[which], i[which], 256, [[0, 256]] * 2)[0]
    # Wires and poles are thinner than any crown.
    tall = np.where(tall > 2.2, ndimage.grey_opening(tall, footprint=np.ones((3, 3))), tall)
    metre = lambda a, how: getattr(a.reshape(DEEP, 2, WIDE, 2), how)((1, 3))
    h, leafy = metre(tall, "max"), metre(ndimage.uniform_filter(twice, 7) / np.maximum(ndimage.uniform_filter(every, 7), 1e-3), "mean")
    # Only what stands well over a measured roof is a tree there, and what is left beside a wall is a metre wide.
    roof = Image.new("F", (WIDE, DEEP), 0)
    pen = ImageDraw.Draw(roof)
    for one in sorted(json.loads((OWN / "houses_measured.json").read_text())["houses"], key=lambda o: max(p["eave"] + p["rise"] for p in o["parts"])):
        for p, ring in outlines(one, 0.75): pen.polygon([(x - CORNER[0], z - CORNER[1]) for x, z in ring], fill=float(p["eave"] + p["rise"]))
    roof = np.asarray(roof)
    h = ndimage.grey_opening(np.where((roof > 0) & (h < roof + 2), 0, h), size=(2, 2))
    gx, gz = np.meshgrid(CORNER[0] + 0.25 + np.arange(WIDE), CORNER[1] + 0.25 + np.arange(DEEP))
    h = np.where(shapely.contains_xy(shapely.buffer(WAY, REACH), gx.ravel(), gz.ravel()).reshape(h.shape), h, 0)
    photo = np.zeros((DEEP, WIDE, 3), "f4")
    for file in (WORK / "photo").glob("*.webp"):
        i, j = map(int, file.stem.split("_"))
        x, z = i * 64 - CORNER[0], j * 64 - CORNER[1]
        if x >= 0 and z >= 0 and x + 64 <= WIDE and z + 64 <= DEEP: photo[z:z + 64, x:x + 64] = np.asarray(Image.open(file).convert("RGB").resize((64, 64), Image.BOX), "f4")
    # What is green in the photograph, or sends a pulse back more than once, which leaves do and walls do not.
    r, g, b = np.moveaxis(photo, -1, 0)
    green = np.maximum(((2 * g - r - b) / np.maximum(r + g + b, 1) - 0.02) / 0.16, ((leafy - 0.12) / 0.2) * (h > 1.2)).clip(0, 1)
    np.savez_compressed(OWN / "high.npz", height=np.rint(h * 50).astype("u2"), at=np.array(CORNER) + 0.25, step=1.0, unit=0.02)
    Image.fromarray(np.dstack([photo, green * 255]).clip(0, 255).astype("u1")).save(name("seen.png"))
    print(f"{(h > 3).sum()} square metres are higher than 3 m")


def hedges():
    houses = [ring for one in json.loads((OWN / "houses_measured.json").read_text())["houses"] for _, ring in outlines(one)]
    tree = shapely.STRtree([Polygon(h) for h in houses])
    said = {"within": [7.0, 20.0], "high": [0.6, 5.0], "colour": name("seen.png").name, "area": {"at": list(CORNER)}, "pixel": 1, "green": 0.3, "asphalt": 0.12}
    # The way back, where it is not the way there.
    back = LineString() if LEG else WAYS[1].difference(WAYS[0].buffer(22))
    edges, found = [], []
    for line in [WAYS[0]] + [g for g in getattr(back, "geoms", [back]) if g.length > 40]:
        got = []
        for a, b, file in squares(line):
            d = survey(file)
            x, z, y, kind, nth = (d[k] for k in ("x", "z", "y", "kind", "nth"))
            at, bare = (a * 128 - 4, b * 128 - 4), kind == 2
            ground = canopy.surface(*(v[bare].astype("f8") for v in (x, z, y)), at, 1.0, (137, 137))
            i, j = ((v - o).round().astype(int).clip(0, 136) for v, o in ((x, at[0]), (z, at[1])))
            k = ~np.isin(kind, (7, 18))
            got.append((x[k], z[k], (y - ground[j, i])[k], nth[k] > 1))
        x, z, h, later = (np.concatenate(v) for v in zip(*got))
        e, g = bounds.bounds(said, list(line.coords), [houses[i] for i in tree.query(line.buffer(25))], x.astype("f8"), z.astype("f8"), h.astype("f8"), later, WORK)
        edges += e
        found += g
    write("edges.json", {"edges": edges, "hedges": found})
    print(len(edges), "pieces of wall,", len(found), "of hedge")


def long(one): return float(np.hypot(*np.diff(np.array(one["line"]), axis=0).T).sum())


# What is not two and a half times as long as it is broad is no hedge, but one shrub or a small tree.
def single(one): return long(one) < 2.5 * np.median(one["wide"])


def name(what): return WORK / (f"{OWN.name}_{what}" if LEG else what)


def lanes():
    """Where the town that is drawn has asphalt, a metre a cell: a tree may stand in the island between two lanes."""
    names = town["sheet"]
    asphalt = {i for i, n in enumerate(names) if n in ("road", "concrete_road", "zebra", "zebra_yellow", "bike_green") or n.startswith("line_")}
    sheet = Image.new("1", (WIDE, DEEP))
    pen = ImageDraw.Draw(sheet)
    for file in (GAME / "sm").glob("s_*.glb.bin"):
        for ring, what in zip(*coloured.sheet(file)):
            if int(what) in asphalt: pen.polygon([(x - CORNER[0] - 0.5, z - CORNER[1] - 0.5) for x, z in ring], fill=1)
    np.savez_compressed(name("lanes.npz"), road=np.asarray(sheet), at=np.array(CORNER) + 0.5, step=1.0)


def grow():
    lanes()
    d = np.load(OWN / "high.npz")
    h = d["height"] * float(d["unit"])
    np.savez_compressed(name("high.npz"), height=h.astype("f4"), at=d["at"], step=1.0)
    plan = json.loads((HERE / "trees.json").read_text())
    plan.update(area={"at": list(CORNER)}, high=name("high.npz").name, colour=name("seen.png").name, map=str(HERE), known=str(OWN / "trees_known.json"), lanes=str(name("lanes.npz")))
    name("sm_trees.json").write_text(json.dumps(plan))
    # Two metres a cell: what stands knee to head high, is green and is no hedge.
    green = np.asarray(Image.open(name("seen.png")))[..., 3] / 255
    hedge = shapely.union_all([LineString(g["line"]).buffer(np.mean(g["wide"]) / 2 + 0.5) for g in json.loads((OWN / "edges.json").read_text())["hedges"]])
    gx, gz = np.meshgrid(CORNER[0] + np.arange(WIDE), CORNER[1] + np.arange(DEEP))
    ok = (h > 0.45) & (h < 2.6) & (green > 0.28)
    for shape in (hedge, WAY.buffer(42)): shapely.prepare(shape)
    ok &= shapely.contains_xy(WAY.buffer(42), gx.ravel(), gz.ravel()).reshape(h.shape)
    # On the bluff all that the laser saw standing is scrub, dry and grey more often than green. No higher than what growth.py takes for a crown.
    # So it is on slopes where nobody gardens.
    for file, least in (("bluff.json", 0.4), ("slopes.json", 0.3)):
        for ring in json.loads((HERE / file).read_text())["outline"]: ok |= shapely.contains_xy(shapely.Polygon(ring), gx, gz) & (h > least) & (h < (99 if file == "bluff.json" else 3.4))
    h = np.minimum(h, 2.5)
    ok &= ~shapely.contains_xy(hedge, gx.ravel(), gz.ravel()).reshape(h.shape)
    cells = lambda a: a.reshape(DEEP // 2, 2, WIDE // 2, 2).sum((1, 3))
    n = cells(ok)
    np.savez_compressed(name("low.npz"), height=np.where(n >= 2, cells(h * ok) / np.maximum(n, 1), 0).astype("f4"), at=np.array(CORNER) + 0.5, step=2.0)
    for word in ("known", "asphalt", "lanes", "shared"): plan.pop(word, None)
    plan.update(high=name("low.npz").name, trees=[], scrub=[{"kind": "garden"}], free={**plan["free"], "residential": 5.5, "secondary": 8, "primary": 8})
    name("sm_low.json").write_text(json.dumps(plan))
    both = [subprocess.Popen([sys.executable, "-m", "tools.landscape.growth", str(name(f"sm_{n}.json")), str(name(n))], cwd=ATUM) for n in ("trees", "low")]
    if any(p.wait() for p in both): raise SystemExit(1)


def beside_homes(hedge, homes, room=.5, least=.6):
    """What is left of a hedge beside houses: narrower where one is near, parted where one stands on it."""
    near, far = homes.query_nearest(shapely.points(hedge["line"]), return_distance=True, all_matches=False)
    if (far - room >= np.array(hedge["wide"])[near[0]] / 2).all(): return [hedge]
    wide = np.minimum(hedge["wide"], (2 * (far - room)).round(1))
    stay = np.flatnonzero(wide >= least)
    runs = [r for r in np.split(stay, np.flatnonzero(np.diff(stay) > 1) + 1) if len(r) > 1]
    return [{**hedge, "line": [hedge["line"][i] for i in r], "wide": [float(wide[i]) for i in r], "high": [hedge["high"][i] for i in r]} for r in runs]


def place():
    """All the stretches in one: they share their models and pictures, and the game grows them tile by tile. What lies in two of them belongs to the first."""
    out = GAME / "sm_plants"
    parts = [(HERE, "", shapely.union_all(ROUTES[:2]), 60)] + [(HERE / n, n + "_", substring(ROUTES[2], *json.loads((HERE / n / "leg.json").read_text())["way"]), 62) for n in LEGS]
    room = shapely.box(*(SQUARE[0] - HALF, SQUARE[1] - HALF, SQUARE[0] + HALF, SQUARE[1] + HALF))
    beside = Beside()
    before, books, lows, every, hedges_, singles, kinds = room, [], [], [], [], 0, None
    for own, word, way, wide in parts:
        shapely.prepare(before)
        free = lambda x, z: ~shapely.contains_xy(before, np.asarray(x, float).ravel(), np.asarray(z, float).ravel()).reshape(np.shape(x))
        book = json.loads((WORK / (word + "trees.json")).read_text())
        trees = np.frombuffer(zlib.decompress((WORK / (word + "trees.bin")).read_bytes()), "f4").reshape(-1, 6).copy()
        if kinds is None: kinds, first = [*book["kinds"], "garden"], book
        trees[:, 4] = np.array([kinds.index(k) for k in book["kinds"]])[trees[:, 4].astype(int)]
        for kind, (least, most, usual) in HEADS.items():
            its = trees[:, 4] == kinds.index(kind)
            trees[its, 3] = np.where(trees[its, 3] > 0, trees[its, 3].clip(least, most), usual)
            # A young one that hardly stands over the ground has a smaller head.
            trees[its, 3] = np.minimum(trees[its, 3], trees[its, 2] * (1.35 if kind == "fan_palm" else 1.6))
        found = [g for g in json.loads((own / "edges.json").read_text())["hedges"] if free(*np.mean(g["line"], 0))]
        alone = []
        for g in filter(single, found):
            x, z = np.mean(g["line"], 0)
            tall, tone = float(np.median(g["high"])), np.rint(np.clip(g["tone"], 0, 1) * np.array(255)).astype(int)
            kind = "garden" if tall < 2.5 else ("pepper", "box", "yew")[int(abs(x * 7 + z * 3)) % 3]
            alone.append([x, z, tall * 1.05, max(np.sqrt((long(g) + 0.6) * np.median(g["wide"])), 0.55 * tall), kinds.index(kind), tone @ [65536, 256, 1]])
        trees = np.concatenate([trees[free(trees[:, 0], trees[:, 1])], np.array(alone, "f4").reshape(-1, 6)])
        # A trunk that the drawn asphalt runs over stands beside it.
        edge = edges(WORK / (word + "lanes.npz"))
        inside = np.flatnonzero(edge(trees[:, :2]) > -.25)
        for i in inside: trees[i, :2] = aside(trees[i, :2], edge, most=6.0)
        # Where no kerb is near, the crown was that of something else, or an island is not drawn: no tree in the lanes.
        gone = inside[edge(trees[inside, :2]) > .2]
        trees = np.delete(trees, gone, 0)
        # And where a car cuts a corner, or a street was moved, out of its way. A tree that finds no place there is none.
        stems, none = thick(trees)[:, 2], []
        for i in np.flatnonzero(beside.way.far(trees[:, :2]) < .975 + stems / 2 + .1):
            to = beside(trees[i, :2], stems[i])
            if to is None: none.append(i)
            else: trees[i, :2] = to
        trees = np.delete(trees, none, 0)
        print(own.name, beside.told())
        print(own.name, len(trees), "trees;", len(inside), "trunks stood on drawn asphalt and stepped back,", len(gone), "of them left out")
        every.append(trees)
        singles += len(alone)

        book = json.loads((WORK / (word + "low.json")).read_text())
        raw = zlib.decompress((WORK / (word + "low.bin")).read_bytes())
        c, r = book["columns"], book["rows"]
        h = np.frombuffer(raw, "u1", c * r).reshape(r, c).copy()
        gx, gz = np.meshgrid(book["at"][0] + np.arange(c) * book["step"], book["at"][1] + np.arange(r) * book["step"])
        h[~free(gx, gz) | ~free(gx + 1, gz + 1) | ~free(gx - 1, gz - 1)] = 0
        lows.append((book, h, np.frombuffer(raw, "u1", (r // 2) * (c // 2) * 4, c * r).reshape(r // 2, c // 2, 4)))
        for g in found:
            if single(g): continue
            # A point every metre is enough.
            k = sorted(set(range(0, len(g["line"]), 2)) | {len(g["line"]) - 1})
            hedges_.append({"line": [[round(v, 1) for v in g["line"][i]] for i in k], "wide": [round(g["wide"][i], 1) for i in k], "high": [round(g["high"][i], 1) for i in k], "tone": [round(v, 2) for v in g["tone"]]})
        before = before.union(way.buffer(wide))
    trees = np.concatenate(every).astype("f4")
    first.update(trees=len(trees), kinds=kinds, bytes=trees.nbytes)
    (out / "trees.json").write_text(json.dumps(first))
    (out / "trees.bin").write_bytes(zlib.compress(trees.tobytes(), 9))
    # The bushes of all stretches in one raster; its cells are pairs of pairs, so that the tones, one for four cells, fall on each other.
    step = lows[0][0]["step"]
    x0, z0 = (min(b["at"][k] for b, _, _ in lows) for k in (0, 1))
    c, r = (int(max((b["at"][k] - o) / step + b[n] for b, _, _ in lows)) // 2 * 2 for k, o, n in ((0, x0, "columns"), (1, z0, "rows")))
    high_, tone_ = np.zeros((r, c), "u1"), np.zeros((r // 2, c // 2, 4), "u1")
    for b, h, tone in lows:
        i, j = round((b["at"][0] - x0) / step), round((b["at"][1] - z0) / step)
        if i % 2 or j % 2: raise SystemExit("the rasters of two stretches lie half a cell apart")
        h = h[:min(len(h), r - j) // 2 * 2, :min(h.shape[1], c - i) // 2 * 2]
        n, m = h.shape
        here = h.reshape(n // 2, 2, m // 2, 2).max((1, 3)) > 0
        np.maximum(high_[j:j + n, i:i + m], h, out=high_[j:j + n, i:i + m])
        into = tone_[j // 2:(j + n) // 2, i // 2:(i + m) // 2]
        into[here] = tone[:n // 2, :m // 2][here]
    raw = high_.tobytes() + tone_.tobytes()
    (out / "low.json").write_text(json.dumps({**lows[0][0], "at": [x0, z0], "columns": c, "rows": r, "bytes": len(raw)}))
    (out / "low.bin").write_bytes(zlib.compress(raw, 9))
    # Where a hedge grows against a house, the laser took some of the house for leaves: it ends half a metre from the wall, or a roof sticks out of it.
    known = [shapely.Polygon([plane.metres(*q) for q in r]) for h in json.loads((HERE / "homes/drawn.json").read_text())["houses"] for r in h["rings"]]
    homes, before = shapely.STRtree(known), sum(float(np.sum(g["wide"])) for g in hedges_)
    hedges_ = [part for g in hedges_ for part in beside_homes(g, homes)]
    print(f"{before - sum(float(np.sum(g['wide'])) for g in hedges_):.0f} square metres of hedge cut away from houses")
    (out / "hedges.json").write_text(json.dumps(hedges_, separators=(",", ":")))
    print(len(trees), "trees,", singles, "of them shrubs that stand alone,", int((high_ > 0).sum()), "bushes,", len(hedges_), "hedges")


{"city": city, "high": high, "hedges": hedges, "grow": grow, "lanes": lanes, "place": place}[STEP]()

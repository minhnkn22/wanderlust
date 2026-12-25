"""Ocean Park over the finish pack of a tropical city: python3 tools/dress.py, from hanoi/, after tools/green.py, furniture.py and with tools/fronts.py

Atum World's tools/finish ages the ground, lays litter, sets scooters, works out how much sky each spot sees and bakes the fronts. What was measured or
chosen for this place lies over its pack: ground from surfaces.json, houses from fronts.json as tools/fronts.py deals them out, the rest from
finish.json, each with its `from` there. The place keeps its own map of plain ground, its trees and its furniture, which the pack knows nothing of.
Writes game/data/finish.
"""
import json
import math
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np
from shapely.geometry import LineString, Point, Polygon

HERE = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(HERE / "atum"), str(HERE / "tools")]
import fronts
from tools.finish import dress, land

# The white line along the edges, which the finish does not know yet.
land.SAME.setdefault("line_edge", "road")

DATA = HERE / "game/data"
read = lambda name: json.loads((DATA / name).read_text())
# The pack's words for our rows of ground. Its scans, for ours are the same pictures under other names.
NAMES = {"lawn": "grass", "wood": "leaves"}
SCANS = {"grass_rough": "lawn", "grass_lawn": "lawn", "sand": "soil"}


def picture(name): return cv2.cvtColor(cv2.imdecode(np.fromfile(DATA / name, np.uint8), cv2.IMREAD_COLOR), cv2.COLOR_BGR2RGB)


def over():
    surfaces, look, mine = read("surfaces.json"), read("fronts.json"), read("finish.json")
    said = mine["over"]
    rows = {NAMES.get(k, k): {**row, "scan": SCANS.get(row["scan"], row["scan"])} for k, row in surfaces["rows"].items()}
    # The leaf litter of the pack is a better floor for a wood than bare soil.
    rows["leaves"].update(scan="leaves", metres=2.3)
    ground = {"rows": rows, "paint": {k: {x: v[x] for x in ("tone", "left", "from") if x in v} for k, v in surfaces["paint"].items() if k != "mended"}}
    chosen, count = fronts.choose()
    skins = json.loads((dress.packs() / "base.json").read_text())["walls"]["skins"]
    walls = {"skins": {k: skins.get(k, row) for k, row in look["skins"].items()}, **{k: look[k] for k in ("palettes", "kinds", "styles", "usual")}, "named": chosen, "true_colour": True}
    return mine["pack"], dress.laid({"ground": ground, "walls": walls, "things": {k: None for k in ("lamp", "pole", "bin", "bollard", "drain", "manhole")}}, said), count


class Ocean(dress.Dress):
    def ground(self):
        super().ground()
        # Which plain ground is lawn, yard, soil or field is known here, spot by spot: tools/green.py. Only the numbers of the rows change.
        table = np.arange(256, dtype=np.uint8)
        for k, name in enumerate(read("surfaces.json")["rows"]): table[k] = self.rows.index(NAMES.get(name, name))
        plan = picture("ground/land.bin")
        self.save("land.bin", table[plan[..., 0]], plan[..., 1], plan[..., 2])
        self.save("near.bin", *np.moveaxis(picture("ground/near.bin"), -1, 0))
        book = read("ground/plants.json")["town"]
        self.maps.update(town=book["land"], town_near=book["near"])
        self.lawns = False
        self.chosen = self.how["walls"]["named"]

    def furniture(self):
        """Nothing is set: this only says where things and trees of our own stand."""
        for rows in read("ground/set.json")["set"].values():
            for r in rows: self.take(r[0], r[2], 0.7)
        self.rows_ = {k: np.fromfile(DATA / "ground/plants.bin", "<f4").reshape(-1, 5)[a:a + n] for k, (a, n) in read("ground/plants.json")["kinds"].items()}
        for rows in self.rows_.values():
            for x, _, z, _, _ in rows: self.take(float(x), float(z), 0.6)

    def green(self, sheet):
        """Trees, palms, hedges and beds as tools/green.py has set them, for the finish to look after and for the shade under them."""
        for kind, rows in self.rows_.items():
            self.plants[kind] = rows.tolist()
            high, reach = max(v["height"] for v in sheet[kind]["variants"]), max(v["reach"] for v in sheet[kind]["variants"])
            if high > 3: self.trunks += [[float(x), 0, float(z), float(y + high * size), float(reach * size)] for x, y, z, _, size in rows]

    def only(self, styles, what):
        """Runs a step of the pack for the houses of these styles alone."""
        whole, style = self.land.houses, lambda h: (lambda c: c if isinstance(c, str) else c["style"])(self.chosen.get(h["id"], ""))
        self.land.houses = [h for h in whole if style(h).startswith(styles)]
        try: return what()
        finally: self.land.houses = whole

    # A planned estate: who sells and sits outdoors does so before shophouses and in the old villages. Pipes, meters and yard gates of the pack belong to the villages.
    # The pack asks each house front once. A row of shophouses is one house on our map, a hundred metres long, so here each shop is asked by itself.
    def company(self):
        whole = self.land.houses
        self.land.houses = [{**h, "fronts": [one for f in h["fronts"] for one in self.shops(np.array(f[:2]), np.array(f[2:4])) or [f]]} for h in whole]
        kinds = self.how["things"]["company"]["kinds"]
        try:
            old = self.only(("tube",), super().company)
            people, groups = self.guests, self.groups
            # Nobody sells vegetables on the pavement of the estate as they do in the villages: a choice.
            crates, kinds["greengrocer"] = kinds["greengrocer"], {**kinds["greengrocer"], "share": 0}
            new = self.only(("shophouse",), super().company)
            kinds["greengrocer"] = crates
        finally: self.land.houses = whole
        self.guests, self.groups = people + self.guests, groups + self.groups
        return {k: old.get(k, 0) + new.get(k, 0) for k in sorted({*old, *new})}

    def shops(self, a, b):
        """The shops in the wall from a to b, each as a front of its own."""
        long = np.hypot(*(b - a))
        if long < 8: return []
        way = (b - a) / long
        near = sorted({k for s in np.arange(0, long + 4, 4) for i in (-1, 0, 1) for j in (-1, 0, 1) for k in self.near_cells.get(tuple(np.floor((a + way * s + [i * 8, j * 8]) / 8).astype(int)), [])})
        on = [(p, q) for p, q, _, _, _, trade in (self.cells[k] for k in near) if trade is not None and all(abs((x - a) @ [-way[1], way[0]]) < 0.5 and -0.4 < (x - a) @ way < long + 0.4 for x in (p, q))]
        return [[*(p if (q - p) @ way > 0 else q), *(q if (q - p) @ way > 0 else p)] for p, q in on]

    def cars(self): return self.only(("shophouse",), super().cars)
    def trim(self): return self.only(("tube",), super().trim)
    def gates(self): return self.only(("tube",), super().gates)


def points():
    """Which points of light on a front belong to a star or a band of data/landmarks.json: x, y, z, turn. They lie where the shader of the fronts has its own (anka_led):
    counted from the middle of the map along each wall, every second row half a step aside."""
    index = json.loads((DATA / "finish/fronts/index.json").read_text())
    r = np.fromfile(DATA / "finish/fronts/records.bin", "<f4").reshape(-1, index["fields"])
    r = np.concatenate([r[s["strips"][0]:sum(s["strips"])] for s in index["sections"]])
    r = r[np.isin(r[:, 12].astype(int), [i for i, k in enumerate(index["kinds"]) if k in ("techno glass", "techno office")])]
    out = {}
    for row in read("landmarks.json")["rows"]:
        if row["make"] != "points": continue
        line, made = LineString(row["walls"]), {}
        middle = line.project(Point(row["star"]["at"])) if "star" in row else 0.0
        tips = [(math.sin(math.tau * i / 10) * (0.42 if i % 2 else 1), math.cos(math.tau * i / 10) * (0.42 if i % 2 else 1)) for i in range(10)]
        star = Polygon(tips)
        for one in r:
            along, a, wide = np.array([one[0], one[8]], float), np.array([one[3], one[11]], float), float(one[16])
            along /= np.hypot(*along)
            if max(line.distance(Point(a)), line.distance(Point(a + along * wide))) > 2.0: continue
            begin = float(a @ along)
            for j in range(math.ceil(row["low"] / row["grid"][1] * 2), math.floor(row["high"] / row["grid"][1] * 2) + 1):
                half = 0.5 * (j % 2)
                for i in range(math.ceil(begin / row["grid"][0] - half), math.floor((begin + wide) / row["grid"][0] - half) + 1):
                    p, y = a + along * ((i + half) * row["grid"][0] - begin), j * 0.5 * row["grid"][1]
                    if "star" in row:
                        s = line.project(Point(p)) - middle
                        if not star.contains(Point(s / row["star"]["reach"][0 if s < 0 else 1], (y - row["star"]["middle"]) / row["star"]["high"])): continue
                    p = p + np.array([-along[1], along[0]]) * row["out"]
                    made[round(p[0], 1), round(y, 1), round(p[1], 1)] = [round(float(p[0]), 2), round(y, 2), round(float(p[1]), 2), round(math.atan2(-along[1], along[0]), 4)]
        out[row["id"]] = list(made.values())
    (DATA / "finish/points.json").write_text(json.dumps(out))
    return {k: len(v) for k, v in out.items()}


def fewer(report):
    """Names every kind of thing of which there is 3 percent less than in the last commit. What was counted then stands in data/ground/dressed.json, since the finish itself is not in git."""
    path = DATA / "ground/dressed.json"
    now = {f"{k} {i}".strip(): n for k, v in report.items() for i, n in (v.items() if isinstance(v, dict) else [("", v)]) if isinstance(n, int)}
    # All of one sort as well: which stall stands where goes by lot, how many there are does not.
    for k, v in report.items():
        if isinstance(v, dict) and v and all(isinstance(n, int) for n in v.values()): now[k + " in all"] = sum(v.values())
    said = subprocess.run(["git", "-C", str(HERE), "show", "HEAD:./game/data/ground/dressed.json"], capture_output=True)
    for k, n in (json.loads(said.stdout)["counts"] if said.returncode == 0 else {}).items():
        if now.get(k, 0) < n * 0.97: print(f"FEWER: {k}, {now.get(k, 0)} where the last commit has {n}")
    path.write_text(json.dumps({"about": "Written by tools/dress.py: how many of everything the last dressing has set, for its own warning of what has become fewer.", "counts": now}, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    dress.Dress = Ocean
    pack, laid, count = over()
    report, _ = dress.dress(DATA / "town", DATA / "finish", pack, laid)
    report["points"] = points()
    # The place walks on lines of its own and mows its own lawns.
    for name in ("paths.json", "lawn.bin"): (DATA / "finish" / name).unlink()
    fewer({k: v for k, v in report.items() if k != "houses"})
    print(json.dumps({**{k: v for k, v in report.items() if k != "houses"}, "strips": report["houses"]["strips"], "houses": dict(count)}, ensure_ascii=False))

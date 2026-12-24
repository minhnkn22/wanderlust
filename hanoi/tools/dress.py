"""Ocean Park over the finish pack of a tropical city: python3 tools/dress.py, from hanoi/, after tools/green.py, furniture.py and with tools/fronts.py

Atum World's tools/finish ages the ground, lays litter, sets scooters, works out how much sky each spot sees and bakes the fronts. What was measured or
chosen for this place lies over its pack: ground from surfaces.json, houses from fronts.json as tools/fronts.py deals them out, the rest from
finish.json, each with its `from` there. The place keeps its own map of plain ground, its trees and its furniture, which the pack knows nothing of.
Writes game/data/finish.
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np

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
    def company(self): return self.only(("shophouse", "tube"), super().company)
    def cars(self): return self.only(("shophouse",), super().cars)
    def trim(self): return self.only(("tube",), super().trim)
    def gates(self): return self.only(("tube",), super().gates)


if __name__ == "__main__":
    dress.Dress = Ocean
    pack, laid, count = over()
    report, _ = dress.dress(DATA / "town", DATA / "finish", pack, laid)
    # The place walks on lines of its own and mows its own lawns.
    for name in ("paths.json", "lawn.bin"): (DATA / "finish" / name).unlink()
    print(json.dumps({**{k: v for k, v in report.items() if k != "houses"}, "strips": report["houses"]["strips"], "houses": dict(count)}, ensure_ascii=False))

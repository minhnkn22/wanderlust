"""The town as this place's planting and furniture see it: its map by name, and a picture of what lies where.

Used by green.py and furniture.py. x is east, z is south, metres from the middle of the map.
"""
import json
import math
import struct
import sys
import zlib
from pathlib import Path

import cv2
import numpy as np
import shapely
from shapely.geometry import Point, Polygon

HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(HERE / "atum"))
from tools.streets.town import Map, polygons  # noqa: E402

TOWN = HERE / "game/data/town"
SOURCES = HERE / "sources/ocean-park"
FINISH = ["", "road", "pavement", "path", "kerb", "ground", "grass", "wood", "sand", "water", "house"]
CODE = {name: i for i, name in enumerate(FINISH)}
SAME = {"line_centre": "road", "line_edge": "road", "line_lane": "road", "line_stop": "road", "zebra": "road", "roof": "house"}


def section(path):
    """{finish: [(corners, triangles)]} of one section of the town."""
    data = path.read_bytes()
    # Packed by newer engines.
    if data[:4] != b"glTF": data = zlib.decompress(data)
    size = struct.unpack("<I", data[12:16])[0]
    head, body = json.loads(data[20:20 + size]), data[28 + size:]
    kinds = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}

    def read(i):
        a = head["accessors"][i]
        v = head["bufferViews"][a["bufferView"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        return np.frombuffer(body, kinds[a["componentType"]], a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)

    out = {}
    for mesh in head["meshes"]:
        for p in mesh["primitives"]:
            out.setdefault(head["materials"][p["material"]]["name"], []).append((read(p["attributes"]["POSITION"]), read(p["indices"]).reshape(-1, 3)))
    return out


class Land:
    """What lies in every square of `cell` metres: a number out of FINISH. And the lakes as the town has cut them out."""

    def __init__(self, cell=0.5):
        self.plan = json.loads((TOWN / "town.json").read_text())
        self.box, self.cell = self.plan["box"], cell
        x0, z0, x1, z1 = self.box
        self.wide, self.deep = math.ceil((x1 - x0) / cell), math.ceil((z1 - z0) / cell)
        self.what = np.zeros((self.deep, self.wide), np.uint8)
        self.raised = np.zeros_like(self.what)
        water = []
        for row in self.plan["sections"]:
            for finish, parts in section(TOWN / (row["id"] + ".glb.bin")).items():
                name = SAME.get(finish, finish)
                if name not in CODE: continue
                for at, corners in parts:
                    flat = at[corners]
                    if name in ("water",): water += [Polygon(t[:, [0, 2]]) for t in flat]
                    level = np.ptp(flat[:, :, 1], axis=1) < 0.01
                    spots = np.round((flat[level][:, :, [0, 2]] - (x0, z0)) / cell * 256 - 128).astype(np.int32)
                    for t, y in zip(spots, flat[level][:, 0, 1]):
                        cv2.fillConvexPoly(self.what, t, CODE[name], shift=8)
                        cv2.fillConvexPoly(self.raised, t, int(0.05 < y < 0.2), shift=8)
        self.water = [p for p in polygons(shapely.union_all(water, grid_size=1e-3).buffer(0.02).buffer(-0.02)) if p.area > 4]

    def index(self, x, z):
        i = np.floor((np.asarray(x) - self.box[0]) / self.cell).astype(int)
        j = np.floor((np.asarray(z) - self.box[1]) / self.cell).astype(int)
        inside = (i >= 0) & (j >= 0) & (i < self.wide) & (j < self.deep)
        return np.clip(i, 0, self.wide - 1), np.clip(j, 0, self.deep - 1), inside

    def at(self, x, z):
        i, j, inside = self.index(x, z)
        return np.where(inside, self.what[j, i], 0)

    def free(self, *names, clear):
        """Where a thing may stand that keeps `clear` metres from everything that is not one of `names`."""
        good = np.isin(self.what, [CODE[n] for n in names]).astype(np.uint8)
        return cv2.distanceTransform(good, cv2.DIST_L2, 5) * self.cell >= clear

    def paint(self, shape, value, onto):
        for p in polygons(shape):
            rings = [np.round((np.array(r.coords) - self.box[:2]) / self.cell * 256 - 128).astype(np.int32) for r in (p.exterior, *p.interiors)]
            cv2.fillPoly(onto, rings, value, shift=8)


def load(cell=0.5):
    land = Land(cell)
    world = Map(SOURCES / "map.osm", json.loads((SOURCES / "changes.json").read_text()))
    world.place(json.loads((SOURCES / "map.json").read_text())["box"])
    land.map = world
    land.network = json.loads((TOWN / "network.json").read_text())
    return land


def spot(world, name): return Point(world.at[name[5:]])

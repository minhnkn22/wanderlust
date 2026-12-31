"""Set the native 86-stall survey beside the through road in the pier's section.

The original survey is relative to its 2023 road surface. Restore the absolute
height of the new road, preserving the lot's surveyed crossfall and kerbs.
"""

import json
from pathlib import Path
import sys
import numpy as np
from scipy.spatial import cKDTree

SITE = Path(__file__).resolve().parent
BASE = SITE.parents[2]
SOURCE = BASE.parents[1] / "godot/regions/malibu_lot"
TARGET = BASE / "game/data/story/malibu_parking"
sys.path.insert(0, str(BASE / "atum"))
from tools.landscape import profile  # noqa: E402


def read(path):
    return json.loads(path.read_text())


class Projection:
    def __init__(self, row, survey):
        frame = read(SOURCE / "plan.json")["frame"]
        self.zero = np.array(frame["is"])
        lon_lat = np.column_stack((survey["lon"], survey["lat"]))
        scale = np.array(profile._axes(lon_lat[:, 1].mean())) * [1, -1]
        self.factor = scale / (np.array(frame["metres"]) * [1, -1])
        self.centre = survey["points"].astype(float)
        self.datum = (self.centre[:, [0, 2]] - (lon_lat - frame["at"]) * scale).mean(0)
        self.tree = cKDTree(self.centre[:, [0, 2]])
        self.id = row["id"]

    def flat(self, p):
        return (np.asarray(p) - self.zero) * self.factor + self.datum

    def heights(self, xz):
        # Project onto the two neighbouring chords. A nearest vertex alone
        # steps down every eight metres and makes the white stripes float.
        i = np.clip(self.tree.query(xz)[1], 1, len(self.centre) - 2)

        def segment(index):
            a, b = self.centre[index], self.centre[index + 1]
            v = b - a
            u = xz - a[:, [0, 2]]
            d = v[:, [0, 2]]
            t = np.clip((u * d).sum(1) / (d * d).sum(1), 0.0, 1.0)
            return np.linalg.norm(u - t[:, None] * d, axis=1), a[:, 1] + v[:, 1] * t

        left = segment(i - 1)
        right = segment(i)
        return np.where(left[0] < right[0], left[1], right[1])

    def place(self, xyz):
        pts = np.array(xyz, float)
        xz = self.flat(pts[:, [0, 2]])
        pts[:, [0, 2]] = xz
        pts[:, 1] += self.heights(xz)
        return np.round(pts, 4).tolist()


def build(folder):
    site = read(SITE / "site.json")
    row = next(
        r for r in read(folder / "index.json")["segments"] if r["id"] == site["stretch"]
    )
    fit = Projection(row, profile.unpack((folder / row["file"]).read_bytes()))
    lot = read(SOURCE / "lot.json")
    for mesh in lot["meshes"]:
        mesh["at"] = fit.place(mesh["at"])
    for label in ("walk", "drive", "ground"):
        lot[label] = [fit.flat(p).round(4).tolist() for p in lot[label]]
    for obj in lot["stalls"] + lot["things"]:
        for key in ("at", "end"):
            if key in obj:
                obj[key] = fit.place([obj[key]])[0]
    # The original survey stops at the old outside lane. Fill the narrow
    # gap to the streamed shoulder. The height and paint follow the new deck.
    line = fit.flat(read(SOURCE / "line.json"))[9:169]
    delta = np.gradient(line, axis=0)
    out = delta[:, [1, 0]] * [1, -1]
    out /= np.linalg.norm(out, axis=1)[:, None]
    at = (
        line[:, None, :] + out[:, None, :] * np.array([8.35, 12.72])[None, :, None]
    ).reshape(-1, 2)
    y = fit.heights(at) - 0.012
    vertices = np.column_stack((at[:, 0], y, at[:, 1])).round(4)
    tri = []
    for i in range(0, len(vertices) - 2, 2):
        tri.extend([i, i + 2, i + 1, i + 2, i + 3, i + 1])
    lot["meshes"].append(
        dict(
            kind="ground",
            finish="road",
            at=vertices.tolist(),
            index=tri,
            normal=[[0, 1, 0]] * len(at),
            tone=[1.0] * len(at),
            lay=at.round(4).tolist(),
        )
    )
    lot["ground"].append(np.concatenate((at[::2], at[::-2])).round(4).tolist())
    if len(lot["stalls"]) != 86 or not 150 < len(line) < 180:
        raise ValueError("wrong parking survey")
    # Entry and exit centres come from plan.json's dropped kerbs.
    lanes = read(SOURCE / "plan.json")["sheets"]["walk"]["meets"]
    entry = []
    for key in lanes[:2]:
        i = int(np.mean(key["along"])) - 9
        entry.append(
            [list(np.round(line[i] + d * out[i], 3)) for d in (7.0, 18.0, 24.0)]
        )
    lot["access"] = entry
    lot["stretch"] = site["stretch"]
    TARGET.mkdir(exist_ok=True, parents=True)
    (TARGET / "lot.json").write_text(json.dumps(lot, separators=(",", ":")) + "\n")
    print(len(lot["stalls"]), "parking spaces", len(lot["things"]), "items", entry)


if __name__ == "__main__":
    build(BASE / "game/data/through/south")

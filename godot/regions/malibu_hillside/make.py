"""The houses on the hill side of Pacific Coast Highway, from the surveys to the records in this folder:

    PATH=venv/bin:$PATH python3 make.py WORK ATUM_WORLD PROJECT/data [outlines]

ATUM_WORLD is a checkout of the engine with its #77 or later, whose tools are newer than the ones the game is pinned to: what they write is read by the pinned addon as it is. WORK keeps what was downloaded: 80 MB of laser points and the aerial photograph.
PROJECT/data is that of a native build, whose hills these houses stand on. From 40 m beside the road on they are the real ones, half of them within 0.2 m. Before that they are graded down to the game's level road.
Needs numpy, scipy, shapely, mapbox_earcut, Pillow, rasterio and laspy. docs/godot-hillside.md says what is measured and what is not.
"""
import json
import subprocess
import sys
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np
import shapely
from scipy import ndimage
from shapely.geometry import LineString, Polygon
from shapely.ops import split

HERE = Path(__file__).resolve().parent
REGIONS = HERE.parent
sys.path.insert(0, str(REGIONS / "malibu_fronts"))
from make import LASER, OUTLINES  # noqa: E402

LINE = LineString(json.loads((REGIONS / "malibu_highway/plan.json").read_text())["line"])
FRAME = json.loads((REGIONS / "malibu_beach/photo.json").read_text())["frame"]
AREA = {"at": [-1960, -680], "size": [3680, 980]}
NAIP = "https://naipeuwest.blob.core.windows.net/naip/v002/ca/2022/ca_060cm_2022/34118/m_3411859_{}_11_060_20220512.tif"


def outlines(reach):
    """The county's rings on the hill side. The layer holds addresses and tax data as well: it is asked for the ring and the row number, and for nothing else."""
    lon, lat = (lambda x: FRAME["at"][0] + (x - FRAME["is"][0]) / FRAME["metres"][0]), (lambda z: FRAME["at"][1] - (z - FRAME["is"][1]) / FRAME["metres"][1])
    x0, z0, x1, z1 = LINE.buffer(reach).bounds
    rows, more = [], True
    while more:
        ask = dict(where="CODE='Building'", geometry=f"{lon(x0)},{lat(z1)},{lon(x1)},{lat(z0)}", geometryType="esriGeometryEnvelope", inSR=4326, outSR=4326, spatialRel="esriSpatialRelIntersects",
                   outFields="OBJECTID", returnGeometry="true", f="json", resultOffset=len(rows), resultRecordCount=2000, geometryPrecision=7)
        with urllib.request.urlopen(urllib.request.Request(OUTLINES + "/query?" + urllib.parse.urlencode(ask), headers={"User-Agent": "Atum World map tool"}), timeout=60) as said: got = json.load(said)
        rows += got["features"]
        more = got.get("exceededTransferLimit", False)
    out, left, right = [], LINE.parallel_offset(30, "left"), LINE.parallel_offset(30, "right")
    for row in rows:
        ring = [[round(FRAME["is"][0] + (a - FRAME["at"][0]) * FRAME["metres"][0], 2), round(FRAME["is"][1] - (b - FRAME["at"][1]) * FRAME["metres"][1], 2)] for a, b in row["geometry"]["rings"][0]]
        shape = Polygon(ring).buffer(0)
        if shape.is_empty or shape.distance(LINE) > reach or left.distance(shape.centroid) > right.distance(shape.centroid) or not 0 < LINE.project(shape.centroid) < LINE.length: continue
        out.append({"id": row["attributes"]["OBJECTID"], "ring": ring})
    return sorted(out, key=lambda one: one["id"])


def ground(data, step=2.0):
    """The baked hills of the game on a grid."""
    specs, out = json.loads((data / "world.json").read_text())["specs"], []
    for file in sorted(data.glob("*_*.glb.bin")):
        raw = file.read_bytes()
        size = int.from_bytes(raw[12:16], "little")
        model, blob = json.loads(raw[20:20 + size]), raw[28 + size:]
        def read(k):
            a = model["accessors"][k]
            view, kind = model["bufferViews"][a["bufferView"]], {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
            wide, first = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]], view.get("byteOffset", 0) + a.get("byteOffset", 0)
            size = np.dtype(kind).itemsize
            return np.ndarray((a["count"], wide), kind, blob, first, (view.get("byteStride", size * wide), size))
        for mesh in model["meshes"]:
            for one in mesh["primitives"]:
                if specs[model["materials"][one["material"]]["name"]]["kind"] != "terrain": continue
                at = read(one["attributes"]["POSITION"])
                out.append((at[read(one["indices"])[:, 0]] if "indices" in one else at).reshape(-1, 3, 3).astype(float))
    t = np.concatenate(out)
    (x0, z0), (wide, deep) = AREA["at"], AREA["size"]
    nx, nz = int(wide / step) + 1, int(deep / step) + 1
    high = np.full((nz, nx), np.nan)
    a, b, c = t[:, 0], t[:, 1], t[:, 2]
    i0, j0 = (np.ceil((t[:, :, k].min(1) - o) / step - 1e-6).astype(int) for k, o in ((0, x0), (2, z0)))
    i1, j1 = (np.floor((t[:, :, k].max(1) - o) / step + 1e-6).astype(int) for k, o in ((0, x0), (2, z0)))
    d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2])
    d = np.where(np.abs(d) < 1e-9, np.inf, d)
    for m in range((i1 - i0).max() + 1):
        for n in range((j1 - j0).max() + 1):
            i, j = i0 + m, j0 + n
            k = np.flatnonzero((i <= i1) & (j <= j1) & (i >= 0) & (j >= 0) & (i < nx) & (j < nz))
            x, z = x0 + step * i[k] - c[k, 0], z0 + step * j[k] - c[k, 2]
            u, v = ((b[k, 2] - c[k, 2]) * x + (c[k, 0] - b[k, 0]) * z) / d[k], ((c[k, 2] - a[k, 2]) * x + (a[k, 0] - c[k, 0]) * z) / d[k]
            on = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
            k, u, v = k[on], u[on], v[on]
            np.fmax.at(high, (j[k], i[k]), u * a[k, 1] + v * b[k, 1] + (1 - u - v) * c[k, 1])
    # Below the road and the open sea there is none.
    near = ndimage.distance_transform_edt(np.isnan(high), return_distances=False, return_indices=True)
    return dict(height=high[tuple(near)].astype("f4"), at=np.array([x0, z0], float), step=np.float64(step))


def rows(plan, high):
    """What stands there, each with what it is for: beside the road or up the hill."""
    out = []
    for one in json.loads((HERE / "outlines.json").read_text()):
        name, shape = str(one["id"]), Polygon(one["ring"])
        if not shape.is_valid: raise SystemExit(f"The outline of {name} is no simple ring: {shapely.is_valid_reason(shape)}")
        s = LINE.project(shape.centroid)
        if name in plan["gone"] or any(a < s < b for a, b in plan["open"]) and shape.distance(LINE) < 60: continue
        z, x = (shape.centroid.y - high["at"][1]) / high["step"], (shape.centroid.x - high["at"][0]) / high["step"]
        use = "road" if shape.distance(LINE) < 75 and high["height"][int(z), int(x)] < plan["level"] else "hill"
        cut = plan["split"].get(name)
        pieces = list(split(shape, LineString(cut)).geoms) if cut else [shape]
        for k, p in enumerate(sorted((p for p in pieces if p.area > 4), key=lambda p: -p.area)):
            out.append({"id": name + (f"-{k}" if k else ""), "ring": np.round(p.exterior.coords[:-1], 2).tolist(), "use": use})
    return out


def style():
    """Those of the beach, and what this side has more. Its own rules say which goes where."""
    base, own = json.loads((REGIONS / "malibu_fronts/style.json").read_text()), json.loads((HERE / "style.json").read_text())
    return {**base, **{k: {**base[k], **own[k]} for k in ("palettes", "kinds", "styles")}, "about": own["about"], "choose": own["choose"], "fewer": own["fewer"], "yard": None,
            # No name twice in sight of itself, and one sees far along this road.
            "signs": json.loads((REGIONS / "malibu_shops/signs.json").read_text())["signs"], "signs_sight": 150}


def main(work, engine, data, what=""):
    plan = json.loads((HERE / "survey.json").read_text())
    if what == "outlines": (HERE / "outlines.json").write_text(json.dumps(outlines(plan["reach"]), separators=(",", ":")) + "\n")
    work, engine = Path(work).resolve(), Path(engine).resolve()
    work.mkdir(parents=True, exist_ok=True)
    high = ground(Path(data).resolve())
    np.savez_compressed(work / "ground.npz", **high)
    if not (work / "aerial_fine.png").exists():
        (work / "aerial_fine.json").write_text(json.dumps({"photo": [NAIP.format(k) for k in ("se", "sw")], "sign": "https://planetarycomputer.microsoft.com/api/sas/v1/token/naip", "frame": FRAME, "area": AREA, "step": 0.4, "bands": [1, 2, 3]}))
        subprocess.run([sys.executable, str(engine / "tools/measuring/aerial.py"), "aerial_fine.json", "aerial_fine.png"], cwd=work, check=True)
    (work / "style.json").write_text(json.dumps({k: v for k, v in style().items() if v is not None}))
    (work / "plan.json").write_text(json.dumps({"outlines": rows(plan, high), "ground": "ground.npz", "frame": FRAME, "streets": [list(map(list, LINE.coords))], "surveys": [LASER], "points": "points.npz",
                                                "most": plan["most"], "roofs": plan["roofs"], "wings": True, "style": "style.json", "photo": {"file": "aerial_fine.png", "area": AREA, "step": 0.4, "lift": 0.04, "gain": 0.7}}))
    subprocess.run([sys.executable, "-m", "tools.houses.scattered", work / "plan.json", HERE], cwd=engine, check=True)


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5): raise SystemExit(__doc__)
    main(*sys.argv[1:])

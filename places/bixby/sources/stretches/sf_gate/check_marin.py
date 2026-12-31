"""Verify the north approach from retained inputs and the installed bridge."""

import argparse
import hashlib
import json
from pathlib import Path
import struct

import numpy as np

from marin import FORT, HERE, highway, terrain_fit


def positions(path):
    """Read the non-interleaved positions emitted by the suspension tool."""
    raw = path.read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + n])
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            view = doc["bufferViews"][acc["bufferView"]]
            assert acc["componentType"] == 5126 and acc["type"] == "VEC3" and "byteStride" not in view
            offset = 28 + n + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
            yield np.frombuffer(raw, "<f4", acc["count"] * 3, offset).reshape(-1, 3)


def verify(folder):
    data = json.loads((HERE / "bridge.json").read_text())
    book = json.loads((folder / "suspension.json").read_text())
    blob = folder / book["file"]
    assert blob.stat().st_size == book["bytes"]
    p = np.concatenate(list(positions(blob)))
    assert np.allclose([p.min(0), p.max(0)], book["box"], atol=.006)
    start, axis = highway()
    end, west = axis[-1]
    assert 2045 < end < 2050 and -68 < west < -64 and 1726 < start < 1731
    assert p[:, 2].min() < -end, "Deck ends in the air short of the Marin landing"
    actual = data["deck"]
    assert np.array_equal(actual["approach_offsets"][1:], axis)
    measured = json.loads((HERE / "measured.json").read_text())
    assert np.array_equal(actual["line"][1:-1], measured["deck"])
    assert book["measures"]["main_span"] == measured["frame"]["main_span"]
    # Both outside edges of the actual road must straddle the surveyed end.
    level = actual["line"][-1][1]
    for height, half in [(level, actual["road"]), (level + actual["kerb"], actual["edge"])]:
        delta = p[np.isclose(p[:, 1], height)][:, [0, 2]] - [west, -end]
        edges = delta[np.isclose(np.linalg.norm(delta, axis=1), half, atol=.001)]
        assert len(edges) >= 2 and np.linalg.norm(edges + edges[0], axis=1).min() < .002
    assert any(x < -45 and z < -2020 for x, _, z in book["lamps"])
    assert len(book["beacons"]) == 4
    ground = terrain_fit(data)
    frames = [b for b in data["bents"] if b["s"] > start]
    assert len(frames) == 4
    foundations = [(b["s"] - 1.5, b["s"] + 1.5, actual["truss"]["half"] + 1.5, b["foot"]) for b in frames]
    for row in data["anchorages"] + data["pylons"]:
        if row["s"][0] > 0:
            foundations.append((*row["s"], row["half"], row["foot"]))
    assert len(foundations) == 9
    for lo, hi, half, bottom in foundations:
        assert np.min(ground(lo, hi, half)) >= bottom, (lo, hi, "floating foundation")
    print(f"Marin landing at {end:.3f} m, {abs(west):.3f} m west, {level:.1f} m up")
    print(f"{len(frames)} steel supports, {len(foundations)} grounded structures, {book['triangles']} triangles")


def verify_raster(src):
    import rasterio
    from scipy.ndimage import map_coordinates

    record = json.loads((HERE / "marin_elevation.json").read_text())
    assert hashlib.sha256(src.read_bytes()).hexdigest() == record["sha256"]
    lon, lat, measured = np.array(record["samples"]).T
    with rasterio.open(src) as dem:
        u, v = ~dem.transform * (lon, lat)
        current = map_coordinates(dem.read(1), [v - .5, u - .5], order=1)
    assert np.allclose(current, measured, atol=.002)
    print("Landing heights match the original elevation grid")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bridge", type=Path, default=FORT / "bridge")
    parser.add_argument("--raster", type=Path)
    args = parser.parse_args()
    verify(args.bridge)
    if args.raster:
        verify_raster(args.raster)

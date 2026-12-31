"""Independently loadable road cross sections, built from a survey in station order.

    python3 -m tools.landscape.profile pack SURVEY FOLDER
    python3 -m tools.landscape.profile locate FOLDER LONGITUDE LATITUDE

See README.md for the source contract and addons/anka_world/landscape/profile.gd for the reader.
Station, geographic coordinates and the position of each local origin stay in double precision.
"""
import argparse
import hashlib
import json
import math
import re
import struct
import zlib
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np

from tools.streets.town import Plane

MAGIC = b"AWP1"
HEADER = struct.Struct("<IHHIdd")  # rows, offsets, id length, buildings, base east, base south
MAX_BYTES = 8 << 20
GRID = 192  # same metres as onward, so vegetation and surfaces keep their phase
NAME = re.compile(r"[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}")


def _check(ok, message):
    if not ok: raise ValueError(message)


def _wrap(lon):
    return (lon + 180.0) % 360.0 - 180.0


def _valid_position(lon, lat):
    return np.all((np.abs(lon) <= 180) & (np.abs(lat) < 90))


def _axes(lat):
    plane = Plane(lat, 0)
    return plane.east, plane.north


def _trace(lon, lat, start):
    # Integrate each move in its own tangent frame. One projection about the first point drifts over long roads.
    scale = np.array([_axes(y) for y in (lat[1:] + lat[:-1]) * .5])
    moves = np.column_stack((_wrap(np.diff(lon)), -np.diff(lat))) * scale
    length = np.hypot(*moves.T)
    _check(np.all(length > .001), "coincident stations")
    return np.vstack((start, start + np.cumsum(moves, axis=0))), length


def _closest(lon, lat, east, north, query_lon, query_lat):
    """Closest point on a span, including its interior. X east, Z south, positive across to the right."""
    dx, dz = _wrap(np.diff(lon)) * east, -np.diff(lat) * north
    x, z = _wrap(query_lon - lon[:-1]) * east, (lat[:-1] - query_lat) * north
    length = dx * dx + dz * dz
    t = np.clip((dx * x + dz * z) / length, 0, 1)
    x, z = x - t * dx, z - t * dz
    square = x * x + z * z
    i = int(np.argmin(square))
    side = (z[i] * dx[i] - x[i] * dz[i]) / math.sqrt(length[i])
    return i, float(t[i]), float(x[i]), float(z[i]), float(side), math.sqrt(square[i])


def _buildings(lots, lon, lat, local):
    coords = np.asarray(lots, dtype="f8").reshape(-1, 6)
    _check(len(coords) == len(lots) and np.isfinite(coords).all(), "invalid building")
    _check(_valid_position(*coords[:, :2].T) and np.all(coords[:, [2, 3, 5]] > 0), "building position or size")
    _check(np.all((coords[:, 4] >= 0) & (coords[:, 4] <= 360)), "building bearing")
    packed = coords.copy()
    for k, (x, y) in enumerate(coords[:, :2]):
        i, t, east, south, _, _ = _closest(lon, lat, *_axes(y), x, y)
        packed[k, :2] = (1 - t) * local[i] + t * local[i + 1] + [east, south]
    _check(np.all(np.abs(packed) < 16384), "building outside local frame")
    return packed, coords[:, :2]


def _numbers(values, low, high, label, integer=False):
    a = np.asarray(values, dtype="f8")
    _check(np.all((a >= low) & (a <= high)) and (not integer or np.all(a == np.floor(a))), label)
    return a


def _length(n, m, name, b):
    # Per row: three doubles, three coordinates, four floats, two bytes. Per sample: float, colour, code.
    return HEADER.size + name + 4 * m + n * (54 + 9 * m) + b * 40


def _encode(name, rows, offsets, lots, start):
    n, m = len(rows), len(offsets)
    _check(NAME.fullmatch(name) and n >= 2 and m <= 65535, "invalid id or profile dimensions")
    size = _length(n, m, len(name), len(lots))
    _check(size <= MAX_BYTES, "section too large, split the survey")
    _check(all(len(row) == 13 for row in rows), "expected 13 fields per station")
    columns = list(zip(*rows))
    _check(all(len(a) == m for k in (6, 7, 8) for a in columns[k]), "wrong sample count")
    s, lon, lat, y, bearing = np.asarray(columns[:5], dtype="f8")
    _check(np.isfinite(s).all() and np.all(np.diff(s) > 0), "station order")
    _check(_valid_position(lon, lat), "invalid longitude or latitude")
    _check(np.all((bearing >= 0) & (bearing < 360)), "bearing outside [0,360)")
    _check(np.all(np.abs(y) <= 20000), "invalid deck elevation")
    xy, lengths = _trace(lon, lat, start)
    _check(np.all(abs(np.diff(s) - lengths) <= .05 + .001 * lengths), "station length disagrees with map")
    base = np.rint((xy.max(0) + xy.min(0)) / (2 * GRID)) * GRID
    local = xy - base
    _check(np.all(np.abs(local) < 16384), "section spans too far for millimetre precision")
    # The same boundary value stays exact as float32 on both sides of a whole-metre origin shift.
    local = np.rint(local * 1024) / 1024
    points = np.column_stack((local[:, 0], y, local[:, 1]))
    flags = _numbers(columns[5], 0, 255, "flags", True)
    terrain = _numbers(columns[6], -20000, 20000, "height")
    colors = _numbers(columns[7], 0, 0xffffff, "RGB", True)
    cover = "".join(columns[8]).encode("ascii")
    lanes = _numbers(columns[9], 1, 255, "lane count", True)
    width = _numbers(columns[10], .01, 2000, "width")
    shoulder = _numbers(columns[11], 0, 2000, "shoulder")
    _check(all(v is None or offsets[0] <= v <= offsets[-1] for v in columns[12]), "shore outside section")
    shore = np.asarray(columns[12], dtype="f8")  # None -> NaN
    buildings, geo = _buildings(lots, lon, lat, local)
    raw = bytearray(HEADER.pack(n, m, len(name), len(lots), *base))
    raw.extend(name.encode("ascii"))
    for column, kind in [(offsets, "f4"), (s, "f8"), (lon, "f8"), (lat, "f8"), (points, "f4"),
                         (bearing, "f4"), (width, "f4"), (shoulder, "f4"), (shore, "f4"),
                         (terrain, "f4"), (colors, "i4"), (buildings, "f4"), (geo, "f8"),
                         (flags, "u1"), (lanes, "u1")]:
        raw.extend(np.asarray(column, dtype="<" + kind).tobytes())
    raw.extend(cover)
    _check(len(raw) == size, "record length")
    payload = struct.pack("<I", size) + zlib.compress(raw, 6)
    packet = MAGIC + hashlib.sha256(payload).digest() + payload
    west, east = (min(lon), max(lon)) if np.ptp(lon) <= 180 else (-180., 180.)
    entry = {"id": name, "from_m": s[0], "to_m": s[-1], "rows": n, "buildings": len(lots),
             "base_x": base[0], "base_z": base[1], "bounds": [west, min(lat), east, max(lat)],
             "bytes": len(packet), "sha256": hashlib.sha256(packet).hexdigest()}
    return packet, entry, xy[-1]


def unpack(data):
    """Decode a section without its neighbours. Numeric array views remain valid while returned."""
    _check(40 < len(data) <= MAX_BYTES + 65536 and data[:4] == MAGIC, "invalid profile header")
    _check(hashlib.sha256(data[36:]).digest() == data[4:36], "profile digest")
    size, = struct.unpack_from("<I", data, 36)
    _check(HEADER.size <= size <= MAX_BYTES, "invalid profile size")
    stream = zlib.decompressobj()
    try: raw = stream.decompress(data[40:], size + 1)
    except zlib.error as e: raise ValueError("cannot inflate profile") from e
    _check(stream.eof and not stream.unused_data and len(raw) == size, "truncated profile")
    n, m, ident, b, x, z = HEADER.unpack_from(raw)
    _check(n >= 2 and m and _length(n, m, ident, b) == size, "invalid profile dimensions")
    at = HEADER.size + ident
    name = raw[HEADER.size:at].decode("ascii")
    _check(NAME.fullmatch(name), "invalid id")

    def take(kind, *shape):
        nonlocal at
        values = np.frombuffer(raw, "<" + kind, math.prod(shape), at).reshape(shape)
        at += values.nbytes
        return values

    return dict(id=name, base_x=x, base_z=z, offsets=take("f4", m), s=take("f8", n),
                lon=take("f8", n), lat=take("f8", n), points=take("f4", n, 3), bearing=take("f4", n),
                width=take("f4", n), shoulder=take("f4", n), shore=take("f4", n),
                heights=take("f4", n, m), colors=take("i4", n, m),
                buildings=take("f4", b, 6), building_lonlat=take("f8", b, 2),
                flags=take("u1", n), lanes=take("u1", n), cover=take("u1", n, m))


def _file(folder, name):
    _check(isinstance(name, str) and Path(name).name == name and name not in ("", ".", ".."), "invalid file name")
    return folder / name


def _index(folder):
    index = json.loads((folder / "index.json").read_text())
    _check(index.get("format") == MAGIC.decode(), "not a packed road profile")
    return index


def pack(source, target):
    """Write checksummed, content-addressed sections. Publish the index only after every seam passed."""
    source, target = Path(source), Path(target)
    spec = json.loads((source / "index.json").read_text())
    _check(spec["version"] == 1 and spec["segments"], "expected a version 1 survey")
    offsets = _numbers(spec["offsets_m"], -100000, 100000, "invalid offsets")
    _check(offsets.ndim == 1 and 0 in offsets and np.all(np.diff(offsets) > 0), "offsets must increase through zero")
    _check(np.all(np.diff(offsets.astype("f4")) > 0), "offsets coincide at packed precision")
    target.mkdir(exist_ok=True, parents=True)
    if (target / "index.json").exists(): _index(target)
    index = dict(spec, format=MAGIC.decode(), segments=[])
    start, seam, ids = np.zeros(2), None, set()
    with TemporaryDirectory(dir=target) as staging:
        for entry in spec["segments"]:
            name, data = entry["id"], _file(source, entry["file"]).read_bytes()
            _check(name not in ids, "duplicate section id")
            ids.add(name)
            if "sha256" in entry: _check(hashlib.sha256(data).hexdigest() == entry["sha256"], "stale survey: " + name)
            part = json.loads(data)
            _check(part["version"] == 1 and part["id"] == name and part["offsets_m"] == spec["offsets_m"], "section mismatch")
            rows = part["rows"]
            _check(rows and (seam is None or seam == rows[0]), "missing or inconsistent shared station: " + name)
            seam = rows[-1]
            binary, result, start = _encode(name, rows, offsets, part.get("buildings", []), start)
            for key in ("from_m", "to_m", "rows", "buildings"):
                _check(entry.get(key, result[key]) == result[key], "stale " + key + ": " + name)
            result["file"] = name + "-" + result["sha256"][:16] + ".bin"
            file = target / result["file"]
            if file.exists(): _check(file.read_bytes() == binary, "refusing to overwrite a different file")
            else: (Path(staging) / result["file"]).write_bytes(binary)
            index["segments"].append(result)
        _check(spec["distance_m"] == seam[0], "distance disagrees with final station")
        fresh = Path(staging) / "index.json"
        fresh.write_text(json.dumps(index, ensure_ascii=False, allow_nan=False, separators=(",", ":")) + "\n")
        for f in Path(staging).glob("*.bin"): f.replace(target / f.name)
        fresh.replace(target / "index.json")
    return index


def locate(folder, lon, lat):
    """Closest projected station on the continuous surveyed line. Ties use the earliest station."""
    _check(_valid_position(lon, lat), "invalid query coordinate")
    folder = Path(folder)
    east, north = _axes(lat)

    def bound(entry):
        west, south, right, top = entry["bounds"]
        dx = 0 if west <= lon <= right else min(abs(_wrap(lon - west)), abs(_wrap(lon - right)))
        return math.hypot(dx * east, max(0, south - lat, lat - top) * north)

    best, found = math.inf, None
    for entry in sorted(_index(folder)["segments"], key=bound):
        if bound(entry) > best + 1e-6: break
        data = _file(folder, entry["file"]).read_bytes()
        _check(hashlib.sha256(data).hexdigest() == entry["sha256"], "section does not match the index")
        section = unpack(data)
        i, t, dx, dz, off, distance = _closest(section["lon"], section["lat"], east, north, lon, lat)
        t = 0.0 if t < 1e-10 else 1.0 if t > 1 - 1e-10 else t
        s = section["s"]
        along = float((1 - t) * s[i] + t * s[i + 1])
        if found and ((distance > best + 1e-6) or (abs(distance - best) <= 1e-6 and along >= found["distance_m"])): continue
        a, b = section["points"][i:i + 2].astype(float)
        x, y, z = (1 - t) * a + t * b
        best = distance
        found = dict(id=section["id"], row=i, t=t, distance_m=along, offset_m=off, separation_m=distance,
                     road_x=x, road_y=y, road_z=z, x=x + dx, z=z + dz,
                     global_x=x + dx + section["base_x"], global_z=z + dz + section["base_z"])
    _check(found is not None, "empty index")
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="step", required=True)
    write = commands.add_parser("pack")
    write.add_argument("source", type=Path)
    write.add_argument("folder", type=Path)
    find = commands.add_parser("locate")
    find.add_argument("folder", type=Path)
    find.add_argument("lon", type=float)
    find.add_argument("lat", type=float)
    args = parser.parse_args()
    if args.step == "locate": print(json.dumps(locate(args.folder, args.lon, args.lat)))
    else:
        index = pack(args.source, args.folder)
        print(len(index["segments"]), "sections,", sum(s["bytes"] for s in index["segments"]), "bytes")


if __name__ == "__main__":
    main()

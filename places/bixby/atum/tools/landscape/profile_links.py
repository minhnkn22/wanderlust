"""Make an always-local copy of the driving lanes just beyond each end of a section."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import zlib

import numpy as np

from . import profile, profile_land
from .profile import _check, _index, _file

MAGIC = b"AWJ1"
MAX_LINKS = 8 << 20
STRIDE = 7


def _packet(points):
    raw = np.asarray(points, dtype="<f4").tobytes()
    _check(len(raw) <= MAX_LINKS, "too many links, reduce reach")
    payload = struct.pack("<I", len(raw)) + zlib.compress(raw, 6)
    return MAGIC + hashlib.sha256(payload).digest() + payload


def unpack(data):
    _check(40 < len(data) <= MAX_LINKS + 65536 and data[:4] == MAGIC, "invalid links header")
    _check(hashlib.sha256(data[36:]).digest() == data[4:36], "links digest")
    size, = struct.unpack_from("<I", data, 36)
    _check(size <= MAX_LINKS and size % (4 * STRIDE) == 0, "invalid links size")
    stream = zlib.decompressobj()
    try: raw = stream.decompress(data[40:], size + 1)
    except zlib.error as e: raise ValueError("cannot inflate links") from e
    _check(stream.eof and not stream.unused_data and len(raw) == size, "truncated links")
    return np.frombuffer(raw, dtype="<f4").reshape(-1, STRIDE)


def _rows(folder, row):
    data = _file(folder, row["file"]).read_bytes()
    land = _file(folder, row["land"]).read_bytes()
    _check(hashlib.sha256(data).hexdigest() == row["sha256"], "changed profile")
    _check(hashlib.sha256(land).hexdigest() == row["land_sha256"], "changed terrain")
    part = profile.unpack(data)
    ground = profile_land.unpack(land)
    _check(ground["digest"] == data[4:36], "terrain from another survey")
    half = ground["widths"] * part["width"] / (part["width"] + 2.0 * part["shoulder"])
    return np.column_stack((part["points"], part["bearing"], half, part["lanes"], part["s"]))


def _text(data):
    return json.dumps(data, sort_keys=True, allow_nan=False, ensure_ascii=False, separators=(",",":"))


def _rails(entries, rails):
    """Split measured guardrails at ownership boundaries. Keep both ends of each part."""
    for row in entries: row.pop("rails", None)
    for item in rails:
        line = np.asarray(item["line"], dtype=float)
        _check(line.ndim == 2 and line.shape[1] == 2 and len(line) >= 2, "invalid guardrail")
        stations, offsets = line.T
        _check(np.isfinite(line).all() and np.all(np.diff(stations)>0), "guardrail order")
        _check(np.all(offsets > 0) or np.all(offsets < 0), "guardrail crosses centre")
        for row in entries:
            lo = max(row["from_m"], stations[0])
            hi = min(row["to_m"], stations[-1])
            if hi <= lo: continue
            part = np.r_[lo,stations[(stations>lo)&(stations<hi)],hi]
            measured = np.column_stack((part,np.interp(part, stations, offsets))).tolist()
            piece = dict(id=str(item.get("id","")),line=measured)
            if stations[0] < lo: piece["continues_before"] = True
            if stations[-1] > hi: piece["continues_after"] = True
            row.setdefault("rails",[]).append(piece)


def prepare(folder, reach=300.0, rails=None):
    """Make the short overlaps needed for driving. End samples already belong to both roads."""
    _check(math.isfinite(reach) and 0 < reach <= 2000, "expected a positive reach of up to 2 km")
    folder = Path(folder)
    index = _index(folder)
    entries = index["segments"]
    points = []
    previous = entries[0]
    for row in entries:
        row["at"] = [row["base_x"], row["base_z"]]
        row["shift"] = [a-b for a,b in zip(previous["at"], row["at"])]
        row["before"] = row["after"] = [0,0]
        previous = row

    for i, row in enumerate(entries):
        rows = _rows(folder, row)
        for step, key in ((-1,"after"), (1,"before")):
            if not 0 <= i+step < len(entries): continue
            neighbour = entries[i+step]
            seam = rows[0 if step<0 else -1, 6]
            _check(seam == neighbour["to_m" if step<0 else "from_m"], "inconsistent seam")
            pick = rows[(rows[:, 6] != seam) & (abs(rows[:, 6] - seam) <= reach)]
            # A sparse survey still needs at least one point beyond this seam.
            if not len(pick): pick = rows[[1 if step<0 else -2]]
            pick[:,6] -= seam
            pick[:,0] += row["base_x"] - neighbour["base_x"]
            pick[:,2] += row["base_z"] - neighbour["base_z"]
            neighbour[key] = [len(points), len(pick)]
            points.extend(pick)
    if rails is not None: _rails(entries,rails)
    data = _packet(points)
    digest = hashlib.sha256(data).hexdigest()
    filename = "ends-" + digest[:16] + ".bin"
    index.update(links=filename, links_bytes=len(data), links_sha256=digest)
    index.pop("stamp", None)
    index["stamp"] = hashlib.sha256(_text(index).encode()).hexdigest()
    with TemporaryDirectory(dir=folder) as staging:
        fresh = Path(staging)
        (fresh / filename).write_bytes(data)
        (fresh / "index.json").write_text(_text(index) + "\n")
        (fresh / filename).replace(folder / filename)
        (fresh / "index.json").replace(folder / "index.json")
    return index


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--reach", type=float, default=300.0)
    parser.add_argument("--rails",type=Path, help="surveyed guardrails as [station, right offset] pairs")
    args = parser.parse_args()
    index = prepare(args.folder, args.reach, json.loads(args.rails.read_text()) if args.rails else None)
    print(len(index["segments"]), "sections", index["links"], index["links_bytes"], "bytes")


if __name__ == "__main__": main()

"""Sections that travel later take their pictures along: python3 -m tools.streets.carry TOWN FOLDER [GARDENS]

A page brings the sections near its beginning with the first download and fetches the others on the way. Their colours (coloured.py) and gardens (gardens.py) lie in one file each for the whole town, and whoever starts would wait for all of them.
This puts the pictures of every section whose file lies in FOLDER into that file, and leaves those of the others in TOWN/colours.bin and GARDENS/yards.bin. streets/town.gd and streets/sheet.gd take them from either place. Do it to the copy that is
published, after the files of the sections were moved and before anything packs them.

A section stays a glTF of one block: the pictures follow as blocks of their own, COLR and YARD, which every reader of the format has to skip.
"""
import json
import struct
import sys
import zlib
from pathlib import Path


def with_blocks(raw, blocks, packed=True):
    """The section `raw` with more blocks {name of four letters: bytes} at its end."""
    glb = zlib.decompress(raw) if packed else raw
    if glb[:4] != b"glTF": raise ValueError("no section of a town")
    for name, data in blocks.items(): glb += struct.pack("<I4s", len(data) + -len(data) % 4, name.encode()) + data + b"\0" * (-len(data) % 4)
    glb = glb[:8] + struct.pack("<I", len(glb)) + glb[12:]
    return zlib.compress(glb, 9) if packed else glb


def blocks(raw, packed=True):
    """{name: bytes} of the blocks of a section, the rests of up to three zeros included."""
    glb, at, out = zlib.decompress(raw) if packed else raw, 12, {}
    while at + 8 <= len(glb):
        long, name = struct.unpack_from("<I4s", glb, at)
        out[name.rstrip(b"\0 ").decode()] = glb[at + 8:at + 8 + long]
        at += 8 + long
    return out


def carry(town, folder, gardens=None):
    """{"COLR": bytes that left the common file, "YARD": ...}"""
    town, folder = Path(town), Path(folder)
    packed = bool(json.loads((town / "town.json").read_text()).get("packed", False))
    going = {f.name.removesuffix(".glb.bin"): f for f in folder.glob("s_*.glb.bin")}
    took, more = {}, {}
    for name, files in (("COLR", town / "colours"), ("YARD", Path(gardens) / "yards" if gardens else None)):
        if files is None or not files.with_suffix(".json").is_file(): continue
        said, pixels, left = json.loads(files.with_suffix(".json").read_text()), files.with_suffix(".bin").read_bytes(), b""
        for id_, row in said["sections"].items():
            data = pixels[row[0]:row[0] + row[1]]
            if id_ in going and data:
                more.setdefault(id_, {})[name] = data
                row[:2] = [0, 0]
            elif data:
                row[0] = len(left)
                left += data
        took[name] = len(pixels) - len(left)
        files.with_suffix(".bin").write_bytes(left)
        files.with_suffix(".json").write_text(json.dumps(said, separators=(",", ":")) + "\n")
    for id_, some in more.items(): going[id_].write_bytes(with_blocks(going[id_].read_bytes(), some, packed))
    return took


if __name__ == "__main__": print(json.dumps(carry(*sys.argv[1:4])))

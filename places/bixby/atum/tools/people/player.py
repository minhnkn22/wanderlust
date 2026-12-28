"""Cut a runtime player out of a Rocketbox GLB bake. See players/CREDITS.md."""
import hashlib
import json
import struct
import sys
from pathlib import Path
from io import BytesIO

from PIL import Image


def cut(source):
    """Keep the skin and whole tracks (including resets), without props or their clips."""
    size = struct.unpack_from("<I", source, 12)[0]
    g = json.loads(source[20:20 + size])
    blob = source[28 + size:]
    cutoff = next(i for i, n in enumerate(g["nodes"]) if n.get("name") == "Coffee")
    assert g["nodes"][0]["children"][-1] == cutoff
    g["nodes"][0]["children"].pop()
    g["nodes"] = g["nodes"][:cutoff]
    assert [n["mesh"] for n in g["nodes"] if "mesh" in n] == [0, 1, 2]
    g["meshes"], g["materials"] = g["meshes"][:3], g["materials"][:3]
    accessors, views, index, data = [], [], {}, bytearray()

    def keep(i):
        if i in index:
            return index[i]
        a = g["accessors"][i].copy()
        v = g["bufferViews"][a["bufferView"]].copy()
        start = v.get("byteOffset", 0)
        v["byteOffset"] = len(data)
        data.extend(blob[start:start + v["byteLength"]])
        data.extend(bytes(-len(data) % 4))
        a["bufferView"] = len(views)
        views.append(v)
        index[i] = len(accessors)
        accessors.append(a)
        return index[i]

    for mesh in g["meshes"]:
        p, = mesh["primitives"]
        p["attributes"].pop("TEXCOORD_1", None)
        p["attributes"] = {k: keep(v) for k, v in p["attributes"].items()}
        p["indices"] = keep(p["indices"])
    for skin in g["skins"]:
        skin["inverseBindMatrices"] = keep(skin["inverseBindMatrices"])
    wanted = {"Idle", "Walk", "Run", "Sit", "Drive", "BoardIn", "BoardOut"}
    g["animations"] = [a for a in g["animations"] if a["name"] in wanted]
    assert {a["name"] for a in g["animations"]} == wanted
    for clip in g["animations"]:
        samplers = []
        clip["channels"] = [c for c in clip["channels"] if c["target"]["node"] < cutoff]
        for channel in clip["channels"]:
            s = clip["samplers"][channel["sampler"]]
            channel["sampler"] = len(samplers)
            samplers.append(dict(s, input=keep(s["input"]), output=keep(s["output"])))
        clip["samplers"] = samplers
    g.update(accessors=accessors, bufferViews=views, buffers=[{"byteLength": len(data)}])
    meta = json.dumps(g, separators=(",", ":")).encode()
    meta += b" " * (-len(meta) % 4)
    return (struct.pack("<4sIII4s", b"glTF", 2, 28 + len(meta) + len(data), len(meta), b"JSON")
            + meta + struct.pack("<I4s", len(data), b"BIN") + data)


def make(folder, out, who):
    out.mkdir(parents=True, exist_ok=True)
    hashes = {}

    def read(name):
        data = (folder / ("people-" + name)).read_bytes()
        hashes[name] = hashlib.sha256(data).hexdigest()
        return data

    actor = json.loads(read("cast.json"))["actors"][who]
    (out / "rig.glb.bin").write_bytes(cut(read(who + ".bin")))
    for part, maps in actor["materials"].items():
        for role, filename in maps.items():
            dst = out / (part + "_" + role + ".webp.bin")
            if part == "opacity":
                filename = actor["maps"][part]["albedo"]  # colour extended under transparent edges
            data = read(filename)
            if part == "opacity" or (part == "head" and role == "map"):
                image = Image.open(BytesIO(data))
                image.thumbnail((768, 768), Image.Resampling.LANCZOS)
                image.save(dst, format="WEBP", quality=92, method=6)
            else:
                dst.write_bytes(data)
    # Synchronize left shoe contact across the recordings. Measured on
    # Toe0 in the uncorrected bake, in fractions of one two-step cycle.
    phase = {"pf": {"Walk": 0, "Run": 0}, "pm": {"Walk": 0.5, "Run": 0.56}}
    route = json.loads(read("boarding.json"))
    boarding = {key: route[key]["frames"] for key in ("enter", "exit")}
    # Normalized time, recorded time. Give the sill and the moving handle
    # more of the available time (peaks in tests/anka_player.gd).
    clock = dict(enter=[[0, 0], [.29, .35], [.55, .50], [.79, .75], [1, 1]],
                 exit=[[0, 0], [.14, .19], [.39, .37], [.62, .57], [.75, .69], [1, 1]])
    sheet = dict(version=1, clock=clock, boarding=boarding,
                 scale=actor["scale"], stride=actor["stride"], phase=phase[who],
                 seat=0.43, sources=hashes)
    (out / "player.json").write_text(json.dumps(sheet, separators=(",", ":")) + "\n")
    size = sum(p.stat().st_size for p in out.iterdir() if p.is_file())
    print(who, size, "bytes")
    assert size <= 3_500_000


if __name__ == "__main__":
    for key in sys.argv[3:]:
        make(Path(sys.argv[1]), Path(sys.argv[2]) / key, key)

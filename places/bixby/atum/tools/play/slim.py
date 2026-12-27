"""A binary glTF that says the same in fewer bytes, for a download.

    python3 slim.py FILE... [--grain 2048]      writes over the files and tells what was saved

Directions get two bytes a number and colours up to 1 get one, which is what Godot keeps of them anyway. Places are rounded to one part in 2048 of a metre, half a millimetre, and places in a
picture to one in 16384: that alone saves nothing, but the rounded numbers pack far better on their way. Everything keeps its name, its order and its number of corners.
Moving meshes (targets, skins) keep their numbers whole.
"""
import argparse
import json
import struct
from pathlib import Path

import numpy as np

try:
    from join import KINDS, read, numbers
except ImportError:
    from .join import KINDS, read, numbers


def slim(raw, grain=2048.0):
    scene, blob = read(raw)
    use, leave = {}, set()
    for mesh in scene.get("meshes", []):
        for p in mesh["primitives"]:
            for k, a in p["attributes"].items():
                use.setdefault(a, set()).add(k)
            for t in p.get("targets", []):
                leave.update(t.values())
                leave.add(p["attributes"].get("NORMAL"))
    out, views = bytearray(), []

    def lay(data, extra=None):
        while len(out) % 4:
            out.append(0)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": len(data)} | (extra or {}))
        out.extend(data)
        return len(views) - 1

    for i, a in enumerate(scene.get("accessors", [])):
        if "sparse" in a or "bufferView" not in a:
            return raw
        v, kinds = numbers(scene, blob, i), use.get(i, set())
        extra = {}
        if a["componentType"] == 5126 and i not in leave and len(kinds) == 1:
            kind = next(iter(kinds))
            if kind == "NORMAL":
                v = np.concatenate([np.round(np.clip(v, -1, 1) * 32767).astype(np.int16), np.zeros((len(v), 1), np.int16)], 1)
                a |= {"componentType": 5122, "normalized": True}
                extra = {"byteStride": 8}
                a.pop("min", None), a.pop("max", None)
            elif kind.startswith("COLOR") and len(v) and v.min() >= 0 and v.max() <= 1:
                wide = v if v.shape[1] == 4 else np.concatenate([v, np.ones((len(v), 1), np.float32)], 1)
                v = np.round(wide * 255).astype(np.uint8)
                a |= {"componentType": 5121, "normalized": True, "type": "VEC4"}
                a.pop("min", None), a.pop("max", None)
            elif kind == "POSITION" and len(v):
                v = (np.round(v.astype(float) * grain) / grain).astype(np.float32)
                a |= {"min": v.min(0).tolist(), "max": v.max(0).tolist()}
            elif kind.startswith("TEXCOORD"):
                v = (np.round(v.astype(float) * 16384) / 16384).astype(np.float32)
        if a["componentType"] == 5125 and len(v) and v.max() < 65535 and not kinds:
            v = v.astype(np.uint16)
            a["componentType"] = 5123
        assert np.dtype(KINDS[a["componentType"]]) == v.dtype
        a["bufferView"] = lay(np.ascontiguousarray(v).tobytes(), extra)
        a.pop("byteOffset", None)
    for picture in scene.get("images", []):
        if "bufferView" in picture:
            v = scene["bufferViews"][picture["bufferView"]]
            start = v.get("byteOffset", 0)
            picture["bufferView"] = lay(blob[start:start + v["byteLength"]])
    if any("byteStride" in v for v in views):
        scene["extensionsUsed"] = sorted({*scene.get("extensionsUsed", []), "KHR_mesh_quantization"})
    out.extend(b"\0" * (-len(out) % 4))
    scene |= {"bufferViews": views, "buffers": [{"byteLength": len(out)}]}
    head = json.dumps(scene, separators=(",", ":"), ensure_ascii=False).encode()
    head += b" " * (-len(head) % 4)
    return struct.pack("<4sIII4s", b"glTF", 2, 28 + len(head) + len(out), len(head), b"JSON") + head + struct.pack("<I4s", len(out), b"BIN\0") + bytes(out)


if __name__ == "__main__":
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("files", nargs="+", type=Path)
    ask.add_argument("--grain", type=float, default=2048.0)
    a = ask.parse_args()
    before = after = 0
    for f in a.files:
        raw = f.read_bytes()
        new = slim(raw, a.grain) if raw[:4] == b"glTF" else raw
        if len(new) < len(raw):
            f.write_bytes(new)
        before, after = before + len(raw), after + min(len(new), len(raw))
    print(f"{len(a.files)} files, {before / 1e6:.1f} to {after / 1e6:.1f} MB")

"""Fewer, larger pieces: what looks alike and stands still in a glTF is drawn together.

    python3 join.py IN.glb OUT.glb [--only NAME...] [--except NAME...] [--cell METRES]

A place that was baked piece by piece can hold a thousand chairs, posts and labels with one material between them. Each costs a draw call, once more for every part of the sun's
shadow, and a browser or a phone has few to spare. This puts pieces with the same material and the same kinds of data into one, and corners that are the same in everything into one corner.
Nothing moves and no picture changes.

Joined are nodes without children, animation or a skin whose name fits one of --only (default: every name) and none of --except, such as "door*" or wheel_1. Except what a game looks
for by name, such as doors and wheels, and what it counts the corners of. --cell keeps pieces apart whose centres lie in different squares of that size, so that what is behind the viewer can still be left out: use it where one
file covers more than a few hundred metres. Everything else comes through as it was, with its name and its place in the tree.
"""
import argparse
import fnmatch
import json
import struct
from collections import defaultdict
from pathlib import Path

import numpy as np

KINDS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}


def read(raw):
    """The description and the numbers of a binary glTF."""
    if raw[:4] != b"glTF":
        raise ValueError("not a binary glTF")
    size = struct.unpack_from("<I", raw, 12)[0]
    scene = json.loads(raw[20:20 + size])
    at = 20 + size
    return scene, raw[at + 8:at + 8 + struct.unpack_from("<I", raw, at)[0]] if at < len(raw) else b""


def numbers(scene, blob, index):
    """One accessor as an array of rows."""
    a = scene["accessors"][index]
    if "sparse" in a or "bufferView" not in a:
        raise ValueError("sparse numbers are not read")
    view = scene["bufferViews"][a["bufferView"]]
    kind, wide = np.dtype(KINDS[a["componentType"]]), WIDE[a["type"]]
    start, step = view.get("byteOffset", 0) + a.get("byteOffset", 0), view.get("byteStride", 0) or kind.itemsize * wide
    if step == kind.itemsize * wide:
        return np.frombuffer(blob, kind, a["count"] * wide, start).reshape(-1, wide)
    rows = np.lib.stride_tricks.as_strided(np.frombuffer(blob, np.uint8, step * (a["count"] - 1) + kind.itemsize * wide, start), (a["count"], kind.itemsize * wide), (step, 1))
    return np.frombuffer(rows.tobytes(), kind).reshape(-1, wide)


def matrix(node):
    if "matrix" in node:
        return np.array(node["matrix"], float).reshape(4, 4).T
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    turn = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4)
    m[:3, :3] = turn * np.array(node.get("scale", (1, 1, 1)))
    m[:3, 3] = node.get("translation", (0, 0, 0))
    return m


def weld(parts, faces):
    """Corners that are the same in everything become one."""
    names = sorted(parts)
    rows = np.concatenate([np.ascontiguousarray(parts[n]).view(np.uint8).reshape(len(parts[n]), -1) for n in names], 1)
    rows = np.ascontiguousarray(rows)
    _, first, where = np.unique(rows.view(np.dtype((np.void, rows.shape[1]))).ravel(), return_index=True, return_inverse=True)
    order = np.argsort(first, kind="stable")  # in the order they came
    new = np.empty(len(order), np.int64)
    new[order] = np.arange(len(order))
    return {n: parts[n][first[order]] for n in names}, new[where.ravel()][faces]


def join(raw, only=("*",), leave=(), cell=0.0):
    """The bytes of a binary glTF with like pieces joined, and how many pieces there were and are."""
    scene, blob = read(raw)
    nodes, meshes = scene.get("nodes", []), scene.get("meshes", [])
    moved = {c["target"].get("node") for a in scene.get("animations", []) for c in a["channels"]}
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    groups = defaultdict(list)
    for i, node in enumerate(nodes):
        name = node.get("name", "")
        if "mesh" not in node or node.get("children") or "skin" in node or i in moved or node.get("extensions") or node.get("extras"):
            continue
        if not any(fnmatch.fnmatchcase(name, p) for p in only) or any(fnmatch.fnmatchcase(name, p) for p in leave):
            continue
        prims = meshes[node["mesh"]]["primitives"]
        if len(prims) != 1 or prims[0].get("mode", 4) != 4 or "targets" in prims[0] or prims[0].get("extensions"):
            continue
        p = prims[0]
        kinds = tuple((k, scene["accessors"][a]["componentType"], scene["accessors"][a]["type"], scene["accessors"][a].get("normalized", False)) for k, a in sorted(p["attributes"].items()))
        # Corners and directions of whole numbers would have to be scaled again.
        if any(k in ("POSITION", "NORMAL", "TANGENT") and c != 5126 for k, c, _, _ in kinds):
            continue
        square = ()
        if cell:
            box = scene["accessors"][p["attributes"]["POSITION"]]
            m = matrix(node)
            middle = m[:3, :3] @ ((np.array(box["min"]) + box["max"]) / 2) + m[:3, 3]
            square = (int(middle[0] // cell), int(middle[2] // cell))
        groups[parent.get(i), p.get("material"), kinds, square].append(i)

    views, accessors, out = [], [], bytearray()

    def put(array, kind, normal=False, target=None, edges=False):
        while len(out) % 4:
            out.append(0)
        array = np.ascontiguousarray(array)
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": array.nbytes} | ({"target": target} if target else {}))
        out.extend(array.tobytes())
        code = next(c for c, t in KINDS.items() if array.dtype == t)
        row = {"bufferView": len(views) - 1, "componentType": code, "count": len(array), "type": kind} | ({"normalized": True} if normal else {})
        if edges:
            row |= {"min": array.min(0).tolist(), "max": array.max(0).tolist()}
        accessors.append(row)
        return len(accessors) - 1

    gone, made = set(), {}
    for (_, material, kinds, _), members in groups.items():
        parts, faces, count = defaultdict(list), [], 0
        for i in members:
            p, m = meshes[nodes[i]["mesh"]]["primitives"][0], matrix(nodes[i])
            plain = np.array_equal(m, np.eye(4))
            for k, _, _, _ in kinds:
                v = numbers(scene, blob, p["attributes"][k])
                if not plain and k == "POSITION":
                    v = (v @ m[:3, :3].T + m[:3, 3]).astype(np.float32)
                elif not plain and k in ("NORMAL", "TANGENT"):
                    n = v[:, :3] @ (np.linalg.inv(m[:3, :3]) if k == "NORMAL" else m[:3, :3].T)
                    v = np.concatenate([n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12), v[:, 3:]], 1).astype(np.float32)
                parts[k].append(v)
            size = len(parts["POSITION"][-1])
            f = numbers(scene, blob, p["indices"]).ravel().astype(np.int64) if "indices" in p else np.arange(size)
            if np.linalg.det(m[:3, :3]) < 0:
                f = f.reshape(-1, 3)[:, ::-1].ravel()
            faces.append(f + count)
            count += size
        whole, faces = weld({k: np.concatenate(v) for k, v in parts.items()}, np.concatenate(faces))
        faces = faces.astype(np.uint16 if len(whole["POSITION"]) < 65535 else np.uint32)
        mesh = {"primitives": [{"attributes": {k: put(whole[k], t, n, 34962, k == "POSITION") for k, _, t, n in kinds}, "indices": put(faces[:, None], "SCALAR", target=34963), "mode": 4}
                               | ({} if material is None else {"material": material})]}
        made[members[0]] = mesh
        gone.update(members[1:])

    # Everything else is copied with its numbers as they are.
    copied = {}

    def copy(index):
        if index not in copied:
            a = scene["accessors"][index]
            new = put(numbers(scene, blob, index), a["type"], a.get("normalized", False))
            accessors[new] |= {k: a[k] for k in ("min", "max", "name") if k in a}
            copied[index] = new
        return copied[index]

    fresh, kept, used = [], {}, {}
    for i, node in enumerate(nodes):
        if i in gone:
            continue
        node = dict(node)
        if i in made:
            node = {k: v for k, v in node.items() if k not in ("matrix", "translation", "rotation", "scale")} | {"mesh": len(fresh)}
            fresh.append(made[i])
        elif "mesh" in node:
            if node["mesh"] not in used:
                mesh = json.loads(json.dumps(meshes[node["mesh"]]))
                for p in mesh["primitives"]:
                    p["attributes"] = {k: copy(a) for k, a in p["attributes"].items()}
                    if "indices" in p:
                        p["indices"] = copy(p["indices"])
                    for t in p.get("targets", []):
                        t.update({k: copy(a) for k, a in t.items()})
                used[node["mesh"]] = len(fresh)
                fresh.append(mesh)
            node["mesh"] = used[node["mesh"]]
        kept[i] = len(kept)
        node["was"] = i
        nodes[i] = node
    scene["nodes"] = [{k: v for k, v in n.items() if k != "was"} for n in nodes if "was" in n]
    for n in scene["nodes"] + scene.get("scenes", []):
        key = "children" if "children" in n else "nodes"
        if key in n:
            n[key] = [kept[c] for c in n[key] if c in kept]
            if not n[key]:
                del n[key]
    for s in scene.get("skins", []):
        s["joints"] = [kept[j] for j in s["joints"]]
        if "skeleton" in s:
            s["skeleton"] = kept[s["skeleton"]]
        if "inverseBindMatrices" in s:
            s["inverseBindMatrices"] = copy(s["inverseBindMatrices"])
    for a in scene.get("animations", []):
        for c in a["channels"]:
            if "node" in c["target"]:
                c["target"]["node"] = kept[c["target"]["node"]]
        for s in a["samplers"]:
            s["input"], s["output"] = copy(s["input"]), copy(s["output"])
    for picture in scene.get("images", []):
        if "bufferView" in picture:
            v = scene["bufferViews"][picture["bufferView"]]
            start = v.get("byteOffset", 0)
            while len(out) % 4:
                out.append(0)
            views.append({"buffer": 0, "byteOffset": len(out), "byteLength": v["byteLength"]})
            out.extend(blob[start:start + v["byteLength"]])
            picture["bufferView"] = len(views) - 1
    before = sum("mesh" in n for n in read(raw)[0].get("nodes", []))
    scene |= {"meshes": fresh, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(out)}]}
    head = json.dumps(scene, separators=(",", ":"), ensure_ascii=False).encode()
    head += b" " * (-len(head) % 4)
    out.extend(b"\0" * (-len(out) % 4))
    size = 12 + 8 + len(head) + 8 + len(out)
    return struct.pack("<4sIII4s", b"glTF", 2, size, len(head), b"JSON") + head + struct.pack("<I4s", len(out), b"BIN\0") + bytes(out), before, sum("mesh" in n for n in scene["nodes"])


if __name__ == "__main__":
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("source", type=Path)
    ask.add_argument("result", type=Path)
    ask.add_argument("--only", nargs="+", default=["*"])
    ask.add_argument("--except", nargs="+", default=[], dest="leave")
    ask.add_argument("--cell", type=float, default=0.0)
    a = ask.parse_args()
    raw = a.source.read_bytes()
    new, before, after = join(raw, a.only, a.leave, a.cell)
    a.result.write_bytes(new)
    print(f"{a.source.name}: {before} pieces to {after}, {len(raw) / 1e6:.1f} to {len(new) / 1e6:.1f} MB")

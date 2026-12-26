"""Plain shapes for vehicles that nobody has built yet: python3 tools/stand_ins.py, from hanoi/ (needs numpy, trimesh, meshoptimizer, scipy)

A bus and a scooter as folders like those of tools/vehicles, with far.glb.bin and sheet.json only. Sizes are published ones where
the row in game/data/life.json says so. The shapes are invented and are to go as soon as the measured ones are here.
"""
import json
import os
import sys
from pathlib import Path

import numpy as np
import trimesh

HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, os.environ.get("ATUM", str(HERE / "atum")))       # ATUM: a newer engine than the pinned one
from tools.vehicles.pack import glb

FINISHES = {
    "paint": {"kind": "paint", "pigment": "#dfe1e2", "metal": 0.05, "flake": 0.3, "rough": 0.42}, "tint": {"kind": "glass", "passes": 0.2},
    "black": {"kind": "trim", "pigment": "#141416", "rough": 0.5}, "seat": {"kind": "trim", "pigment": "#1b1817", "rough": 0.7}, "rubber": {"kind": "trim", "pigment": "#232221", "rough": 0.86},
    "metal": {"kind": "trim", "pigment": "#8d8f92", "rough": 0.35, "metal": 0.9}, "beam": {"kind": "lamp", "pigment": "#b9bcbf", "glow": "#f4f8ff"},
    "tail": {"kind": "lamp", "pigment": "#4a0504", "glow": "#ff1c10"}, "turn-l": {"kind": "lamp", "pigment": "#8a4a08"}, "turn-r": {"kind": "lamp", "pigment": "#8a4a08"}}


def box(at, size, round_=0.05, lean=0.0):
    """A box with round edges, leant backwards by some degrees."""
    size = np.array(size, float)
    r = min(round_, size.min() * 0.45)
    ball = trimesh.creation.icosphere(1, r)
    points = np.vstack([ball.vertices + np.array([x, y, z]) * (size / 2 - r) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])
    m = trimesh.convex.convex_hull(points)
    m.apply_transform(trimesh.transformations.rotation_matrix(np.radians(lean), [1, 0, 0]))
    m.apply_translation(at)
    return m


def wheel(x, y, z, r, wide):
    tyre = trimesh.creation.torus(r - wide * 0.45, wide * 0.5, 20, 8)
    disc = trimesh.creation.cylinder(r - wide * 0.8, wide * 0.6, 20)
    out = []
    for m in (tyre, disc):
        m.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2, [0, 1, 0]))
        m.apply_translation([x, y, z])
        out.append(m)
    return out


def rod(a, b, r): return trimesh.creation.cylinder(r, segment=[a, b], sections=8)


def save(folder, parts, sheet):
    folder = HERE / "game/assets" / folder
    folder.mkdir(parents=True, exist_ok=True)
    rows = []
    for (part, finish), pieces in parts.items():
        m = trimesh.util.concatenate(pieces)
        m.unmerge_vertices()
        # Edges past 40 degrees are edges, the rest is round.
        m = trimesh.graph.smooth_shade(trimesh.Trimesh(m.vertices, m.faces, process=True), angle=np.radians(40))
        rows.append((part, finish, np.asarray(m.vertices), np.asarray(m.vertex_normals), np.asarray(m.faces), None, np.full(len(m.vertices), 0.9, np.float32), None))
    size = glb(rows, str(folder / "far.glb.bin"))
    (folder / "sheet.json").write_text(json.dumps({"version": 1, "id": folder.name, "about": "A stand-in with an invented shape, from hanoi/tools/stand_ins.py", "finishes": FINISHES, **sheet}, indent=1) + "\n")
    print(folder.name, sum(len(r[4]) for r in rows), "triangles", size // 1024, "KB")


def bus(L=10.47, W=2.5, H=3.16, axles=5.556):
    h = L / 2
    zf, zr = -axles / 2 - 0.1, axles / 2 - 0.1
    parts = {("body", "paint"): [box([0, 0.72, 0], [W, 0.82, L], 0.12), box([0, 2.93, 0], [W, 0.5, L], 0.2), box([0, 3.12, 0.3], [W * 0.8, 0.22, L * 0.7], 0.1)],
             ("body", "tint"): [box([0, 1.98, 0], [W - 0.05, 1.7, L - 0.08], 0.12)],
             ("body", "black"): [box([0, 0.32, 0], [W - 0.1, 0.3, L - 0.3], 0.05), box([W / 2 + 0.17, 2.2, -h + 0.05], [0.18, 0.42, 0.12]), box([-W / 2 - 0.17, 2.2, -h + 0.05], [0.18, 0.42, 0.12]),
                                 box([0, 2.88, -h + 0.03], [1.7, 0.26, 0.1], 0.03)],
             ("body", "beam"): [box([s * 0.92, 0.72, -h + 0.02], [0.36, 0.14, 0.08], 0.03) for s in (-1, 1)], ("body", "tail"): [box([s * 1.05, 1.0, h - 0.02], [0.16, 0.42, 0.08], 0.03) for s in (-1, 1)],
             ("body", "turn-l"): [box([-1.05, 1.32, h - 0.02], [0.16, 0.14, 0.08], 0.02), box([-1.13, 0.72, -h + 0.06], [0.1, 0.12, 0.1], 0.02)],
             ("body", "turn-r"): [box([1.05, 1.32, h - 0.02], [0.16, 0.14, 0.08], 0.02), box([1.13, 0.72, -h + 0.06], [0.1, 0.12, 0.1], 0.02)], ("body", "rubber"): [], ("body", "metal"): []}
    for z in (zf, zr):
        for s in (-1, 1):
            tyre, disc = wheel(s * (W / 2 - 0.14), 0.46, z, 0.46, 0.25)
            parts["body", "rubber"].append(tyre)
            parts["body", "metal"].append(disc)
    save("cars/stand_bus", parts, {"size": [L, W, H], "plates": [{"center": [0, 0.62, h + 0.012], "size": [0.33, 0.165]}, {"center": [0, 0.5, -h - 0.012], "size": [0.52, 0.11], "front": True}]})


def scooter(L=1.86, axles=1.31):
    r = 0.24
    zf, zr = -axles / 2, axles / 2
    parts = {("body", "paint"): [box([0, 0.72, -0.46], [0.36, 0.52, 0.09], 0.04, -14), box([0, 1.0, -0.42], [0.3, 0.17, 0.16], 0.06, -20), box([0, 0.61, 0.52], [0.3, 0.26, 0.62], 0.1, 8), box([0, 0.36, 0.05], [0.3, 0.13, 0.62], 0.04),
                                 box([0, 0.5, zf - 0.01], [0.13, 0.1, 0.4], 0.04, -12)],
             ("body", "seat"): [box([0, 0.775, 0.36], [0.27, 0.1, 0.7], 0.045, -3)], ("body", "black"): [box([0, 0.435, -0.05], [0.28, 0.03, 0.38], 0.01), rod([-0.33, 1.02, -0.36], [0.33, 1.02, -0.36], 0.016), rod([0, 0.24, zf], [0, 1.0, -0.42], 0.028),
                                 box([0, 0.33, zr - 0.22], [0.16, 0.12, 0.42], 0.04), box([0, 0.55, zr + 0.2], [0.13, 0.2, 0.04], 0.015, -20)],
             ("body", "beam"): [box([0, 0.98, -0.51], [0.17, 0.09, 0.04], 0.02, -20)], ("body", "tail"): [box([0, 0.71, 0.83], [0.2, 0.06, 0.05], 0.02)],
             ("body", "turn-l"): [box([-0.14, 0.7, 0.8], [0.06, 0.05, 0.05], 0.015), box([-0.15, 0.94, -0.46], [0.06, 0.05, 0.05], 0.015)], ("body", "turn-r"): [box([0.14, 0.7, 0.8], [0.06, 0.05, 0.05], 0.015), box([0.15, 0.94, -0.46], [0.06, 0.05, 0.05], 0.015)],
             ("body", "metal"): [rod([-0.22, 1.02, -0.38], [-0.3, 1.24, -0.42], 0.006), rod([0.22, 1.02, -0.38], [0.3, 1.24, -0.42], 0.006), box([-0.31, 1.27, -0.42], [0.11, 0.07, 0.02], 0.01), box([0.31, 1.27, -0.42], [0.11, 0.07, 0.02], 0.01)],
             ("body", "rubber"): []}
    for z in (zf, zr):
        tyre, disc = wheel(0, r, z, r, 0.1)
        parts["body", "rubber"].append(tyre)
        parts["body", "metal"].append(disc)
    save("bikes/stand_scooter", parts, {"size": [L, 0.72, 1.3], "rider": {"hip": [0, 0.90, 0.17]}, "plates": [{"center": [0, 0.56, zr + 0.235], "size": [0.19, 0.14], "tilt": -0.35}]})


bus()
scooter()

"""Trace the same ambient occlusion plan as occlude.py with the VF 6 CPU sampler.

    python occlude_cpu.py meshes.npz plan.json out.npz

Build one triangle tree for the shell and one per isolated moving part.
Restart the deterministic direction sequence for each finish, as on the
original VF 6. This samples visibility, not the daylight through windows.
Requires a C compiler with -shared and -fPIC.
"""

import ctypes
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import numpy as np


def sampler(directory):
    binary = Path(directory) / "shade.so"
    subprocess.run(["cc", "-O3", "-ffast-math", "-shared", "-fPIC", "-o", binary,
                    Path(__file__).with_suffix(".c"), "-lm"], check=True)
    lib = ctypes.CDLL(str(binary))
    vector = np.ctypeslib.ndpointer(dtype=np.float32, flags="C_CONTIGUOUS")
    lib.begin_scene.argtypes = [vector, ctypes.c_int]
    lib.begin_scene.restype = ctypes.c_int
    lib.shade.argtypes = [vector, vector, ctypes.c_int, ctypes.c_int, ctypes.c_float, vector]
    lib.shade.restype = None
    lib.end_scene.argtypes = []
    lib.end_scene.restype = None
    return lib


def trace(data, plan, lib):
    clear = plan.get("clear", ())
    alone = plan.get("alone", ())
    rays = int(plan.get("samples", 192))
    reach = float(plan.get("reach", .7))
    if rays <= 0 or not 0 < reach < np.inf:
        raise ValueError("Expected positive samples and a finite positive reach")
    parts = {k[:-2]: k[:-2].split(".")[1] for k in data.files
             if k.endswith("_v") and k.split(".")[0] not in clear}
    wanted = set(plan.get("targets", parts))
    if not wanted.issubset(parts):
        raise ValueError("Unknown or clear ambient occlusion target")
    out = {}

    def bake(targets, seen, ground=None):
        targets = [n for n in targets if n in wanted]
        if not targets:
            return
        triangles = [data[key + "_v"][data[key + "_f"].astype(int)].reshape(-1, 9)
                     for key in seen]
        if ground:
            x0, z0, x1, z1 = ground
            triangles.append(np.array([[x0, 0, z0, x1, 0, z1, x1, 0, z0],
                                       [x0, 0, z0, x0, 0, z1, x1, 0, z1]]))
        tri = np.ascontiguousarray(np.concatenate(triangles), np.float32)
        if len(tri) and not lib.begin_scene(tri, len(tri)):
            raise MemoryError("Could not allocate the ambient occlusion tree")
        try:
            for name in targets:
                v, n = (np.ascontiguousarray(data[name + suffix], np.float32)
                        for suffix in ("_v", "_n"))
                if v.shape != n.shape or v.ndim != 2 or v.shape[1] != 3:
                    raise ValueError(f"Expected matching 3D positions and normals for {name}")
                out[name] = np.ones(len(v), np.float32)
                if len(tri):
                    lib.shade(v, n, len(v), rays, reach, out[name])
        finally:
            if len(tri):
                lib.end_scene()

    bake([n for n, part in parts.items() if part not in alone], parts, plan.get("ground"))
    for part in alone:
        own = [n for n, p in parts.items() if p == part]
        bake(own, own)
    return out


def main(source, plan, target):
    with tempfile.TemporaryDirectory() as folder, np.load(source) as data:
        out = trace(data, json.loads(Path(plan).read_text()), sampler(folder))
    np.savez(target, **out)
    print("CPU occlusion", {key: round(float(a.mean()), 2) for key, a in out.items() if len(a)})


if __name__ == "__main__":
    main(*sys.argv[1:])

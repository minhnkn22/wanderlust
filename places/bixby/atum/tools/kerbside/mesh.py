"""Triangles by finish, in metres, y up: what the other files here draw into, and what a game's own light is baked into.

``Mesh`` keeps, for each finish, points, normals, map coordinates in metres and faces. ``write`` makes one glTF file with a
surface for each finish. ``light`` (one row of four numbers a point, 0 to 1) becomes the colours of its points.

A point may carry more than its two map coordinates, for a shader that wants to know more of it: columns 2 and 3 of ``uv`` become
the second layout (TEXCOORD_1), columns 4 to 7 the point's colour (0 to 1) where no ``light`` is given. ``quad(..., extra=)``
takes them for its four corners, and ``merged`` fills up with zeros what some pieces of a finish did not say.
"""

import json
import struct
from pathlib import Path

import mapbox_earcut
import numpy as np


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Mesh:
    def __init__(self):
        self.parts, self.step = {}, 1.0

    def add(self, finish, p, n, uv, faces):
        """Points with normals. Faces are turned to look where their normals do."""
        p, n, uv, faces = (np.asarray(a, t) for a, t in ((p, "f8"), (n, "f8"), (uv, "f8"), (faces, "i8")))
        a, b, c = (p[faces[:, i]] for i in range(3))
        cross = np.cross(b - a, c - a)
        keep = np.linalg.norm(cross, axis=1) > 1e-10
        back = (cross * n[faces].sum(1)).sum(1) < 0
        faces[back] = faces[back][:, ::-1]
        self.parts.setdefault(finish, []).append((p, unit(n), uv, faces[keep]))

    def grid(self, finish, p, uv, up=None):
        """A sheet of points ``p[row, column]``. ``up`` is roughly where it looks."""
        h, w = p.shape[:2]
        dv, du = np.gradient(p, axis=(0, 1))
        n = unit(np.cross(du, dv))
        if up is not None and (n * np.asarray(up)).sum() < 0:
            n = -n
        i = (np.arange(h - 1)[:, None] * w + np.arange(w - 1)).ravel()
        k = np.shape(uv)[-1]
        self.add(finish, p.reshape(-1, 3), n.reshape(-1, 3), np.broadcast_to(uv, (h, w, k)).reshape(-1, k), np.r_[np.c_[i, i + 1, i + w + 1], np.c_[i, i + w + 1, i + w]])

    def quad(self, finish, a, b, c, d, out, at=(0, 0), step=None, extra=None):
        """A flat face a-b-c-d that looks towards ``out``, cut every ``step`` metres so that shadows can fall on it. u runs along a-b.
        ``extra``: more numbers for each of the four corners, [[...], [...], [...], [...]], or one row for all of them."""
        a, b, c, d = (np.asarray(v, float) for v in (a, b, c, d))
        step = step or self.step
        wide, tall = max(np.linalg.norm(b - a), np.linalg.norm(c - d)), max(np.linalg.norm(d - a), np.linalg.norm(c - b))
        if min(wide, tall) < 1e-4:
            return
        u, v = np.meshgrid(np.linspace(0, 1, max(1, round(wide / step)) + 1), np.linspace(0, 1, max(1, round(tall / step)) + 1))
        p = (1 - v)[..., None] * ((1 - u)[..., None] * a + u[..., None] * b) + v[..., None] * ((1 - u)[..., None] * d + u[..., None] * c)
        uv = np.stack([u * wide + at[0], v * tall + at[1]], -1)
        if extra is not None:
            ea, eb, ec, ed = np.broadcast_to(np.asarray(extra, float), (4, np.shape(extra)[-1]))
            more = (1 - v)[..., None] * ((1 - u)[..., None] * ea + u[..., None] * eb) + v[..., None] * ((1 - u)[..., None] * ed + u[..., None] * ec)
            uv = np.concatenate([uv, more], -1)
        self.grid(finish, p, uv, out)

    def box(self, finish, centre, size, yaw=0.0, sides="xXyYzZ", step=None):
        """A box turned about y. ``sides`` names the faces that are drawn: small letters are the low ends."""
        x, y, z = np.asarray(size, float) / 2
        c, s = np.cos(yaw), np.sin(yaw)
        turn, at = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), np.asarray(centre, float)
        for name, k in (("x", (-1, 0, 0)), ("X", (1, 0, 0)), ("y", (0, -1, 0)), ("Y", (0, 1, 0)), ("z", (0, 0, -1)), ("Z", (0, 0, 1))):
            if name not in sides:
                continue
            k = np.array(k, float)
            up = np.array([0, 1.0, 0]) if k[1] == 0 else np.array([0, 0, 1.0])
            side = np.cross(up, k)
            r = np.array([x, y, z])
            q = [turn @ ((k + i * side + j * up) * r) + at for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            self.quad(finish, *q, turn @ k, step=step)

    def tube(self, finish, path, r, k=8, ends=False):
        """A round bar along points. ``r`` is one radius or one for each point."""
        p = np.asarray(path, float)
        r = np.broadcast_to(np.asarray(r, float), len(p))
        t = unit(np.gradient(p, axis=0))
        side = unit(np.cross(t, [0.0, 1, 0.02]) + 1e-9)
        up = np.cross(side, t)
        a = np.linspace(0, 2 * np.pi, k + 1)
        n = side[:, None] * np.cos(a)[None, :, None] + up[:, None] * np.sin(a)[None, :, None]
        q = p[:, None] + n * r[:, None, None]
        s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
        uv = np.stack(np.meshgrid(a / (2 * np.pi) * 2 * np.pi * r.max(), s), -1)
        h, w = q.shape[:2]
        i = (np.arange(h - 1)[:, None] * w + np.arange(w - 1)).ravel()
        self.add(finish, q.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2), np.r_[np.c_[i, i + 1, i + w + 1], np.c_[i, i + w + 1, i + w]])
        if ends:
            for e, way in ((0, -t[0]), (-1, t[-1])):
                m = np.r_[p[e][None], q[e]]
                self.add(finish, m, np.tile(way, (len(m), 1)), np.zeros((len(m), 2)), [[0, j, j + 1] for j in range(1, k + 1)])

    def lathe(self, finish, x, z, profile, k=48, smooth=False):
        """A round thing: ``profile`` is a list of (radius, height)."""
        a = np.linspace(0, 2 * np.pi, k + 1)
        for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
            p = np.stack([np.stack([x + r * np.cos(a), np.full(k + 1, y), z + r * np.sin(a)], 1) for r, y in ((r0, y0), (r1, y1))])
            slope = np.hypot(r1 - r0, y1 - y0)
            n = np.stack([np.cos(a) * (y1 - y0), np.full(k + 1, r0 - r1), np.sin(a) * (y1 - y0)], 1) / max(slope, 1e-9)
            if n[0] @ [1, 0.9, 0] < 0:
                n = -n
            i = np.arange(k)
            uv = np.stack([np.tile(a * max(r0, r1), (2, 1)), np.array([[0.0], [slope]]) + np.zeros(k + 1)], -1)
            self.add(finish, p.reshape(-1, 3), np.r_[n, n], uv.reshape(-1, 2), np.r_[np.c_[i, i + 1, i + k + 2], np.c_[i, i + k + 2, i + k + 1]])

    def area(self, finish, ring, height, up=1.0):
        """A flat or gently sloping surface inside of a ring of (x, z). ``height(points)`` gives y."""
        ring = np.asarray(ring, float)
        f = mapbox_earcut.triangulate_float64(ring, np.array([len(ring)], "u4")).reshape(-1, 3)
        self.add(finish, np.c_[ring[:, 0], height(ring), ring[:, 1]], np.tile([0, up, 0], (len(ring), 1)), ring, f)

    def merged(self):
        """{finish: (points, normals, uv, faces)}"""
        out = {}
        for finish, rows in self.parts.items():
            base = np.cumsum([0] + [len(r[0]) for r in rows])
            cols = max(r[2].shape[1] for r in rows)
            uv = np.concatenate([np.pad(r[2], ((0, 0), (0, cols - r[2].shape[1]))) for r in rows])
            out[finish] = (*(np.concatenate([r[i] for r in rows]) for i in range(2)), uv, np.concatenate([r[3] + b for r, b in zip(rows, base)]))
        return out

    def triangles(self):
        return sum(len(r[3]) for rows in self.parts.values() for r in rows)


def plain(merged, colours, name="plain"):
    """Finishes that are one plain colour each, folded into one surface whose points carry it: `merged` as `Mesh.merged()` gives it,
    `colours` {finish: "#rrggbb"}. Twenty finishes are twenty draws, and as many again in every shadow map; this is one. The
    game's material takes the points' colour for its own. Other finishes pass as they are."""
    out, rows = {}, []
    for finish, (p, n, uv, f) in merged.items():
        if finish not in colours:
            out[finish] = (p, n, uv, f)
            continue
        rgb = [int(colours[finish][i:i + 2], 16) / 255 for i in (1, 3, 5)]
        rows.append((p, n, np.c_[uv[:, :2], np.zeros((len(p), 2)), np.tile([*rgb, 1.0], (len(p), 1))], f))
    if rows:
        base = np.cumsum([0] + [len(r[0]) for r in rows])
        out[name] = (*(np.concatenate([r[i] for r in rows]) for i in range(3)), np.concatenate([r[3] + b for r, b in zip(rows, base)]))
    return out


def write(path, groups):
    """``groups``: {node: [(finish, points, normals, uv or None, faces, light or None)]}. Returns bytes written."""
    blob, views, access, nodes, meshes, names = bytearray(), [], [], [], [], []

    def put(a, kind, target, **more):
        while len(blob) % 4:
            blob.append(0)
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=target))
        blob.extend(a.tobytes())
        access.append(dict(bufferView=len(views) - 1, componentType={"f4": 5126, "u4": 5125, "u1": 5121}[a.dtype.str[1:]], count=len(a), type=kind, **more))
        return len(access) - 1

    for node, rows in groups.items():
        made = []
        for finish, p, n, uv, f, light in rows:
            p = p.astype("f4")
            at = dict(POSITION=put(p, "VEC3", 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), NORMAL=put(n.astype("f4"), "VEC3", 34962))
            # What is painted in plain colours needs no layout: a third less to load.
            uv = np.zeros((len(p), 0)) if uv is None else uv
            if uv.shape[1] >= 2:
                at["TEXCOORD_0"] = put(np.ascontiguousarray(uv[:, :2]).astype("f4"), "VEC2", 34962)
            if uv.shape[1] >= 4:
                at["TEXCOORD_1"] = put(np.ascontiguousarray(uv[:, 2:4]).astype("f4"), "VEC2", 34962)
            if uv.shape[1] >= 8 and light is None:
                light = uv[:, 4:8]
            if light is not None:
                at["COLOR_0"] = put((np.clip(light, 0, 1) * 255 + 0.5).astype("u1"), "VEC4", 34962, normalized=True)
            if finish not in names:
                names.append(finish)
            made.append(dict(attributes=at, indices=put(f.astype("u4").ravel(), "SCALAR", 34963), material=names.index(finish)))
        meshes.append(dict(name=node, primitives=made))
        nodes.append(dict(name=node, mesh=len(meshes) - 1))
    while len(blob) % 4:
        blob.append(0)
    doc = dict(asset=dict(version="2.0", generator="Atum World tools/kerbside"), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes,
               materials=[dict(name=n) for n in names], accessors=access, bufferViews=views, buffers=[dict(byteLength=len(blob))])  # fmt: skip
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    data = struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob
    Path(path).write_bytes(data)
    return len(data)

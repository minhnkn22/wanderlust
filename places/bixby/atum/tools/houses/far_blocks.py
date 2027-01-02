#!/usr/bin/env python3
"""Offline builder for far city blocks of authored kit houses.

Turns each authored building (its detailed near mesh + solid hull, a .glb file,
or a declarative house recipe) into a compact exterior shell (~50–250 triangles)
carrying outlines, roofs, facade colour, baked sky shade, and cut-in window
openings with zero coplanar overlap.

    python3 -m tools.houses.far_blocks IN_DIR OUT_DIR
    # writes OUT_DIR/plain.bin (gzip float32, 14 floats/vertex) and OUT_DIR/plain.json

At run time, ``addons/anka_world/architecture/blocks.gd`` merges all houses of
each block cell into a single ArrayMesh (one draw call per block or fewer) and
wires each near building's ``visibility_parent`` for a pop-free transition.

Uses ``embreex`` when installed and falls back automatically to vectorized
NumPy raycasting so only ``numpy`` is required.
"""

from __future__ import annotations

import gzip
import json
import math
import struct
import sys
import zlib
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Sequence

import numpy as np

try:
    from embreex import rtcore_scene as _embree_scene
    from embreex.mesh_construction import TriangleMesh as _embree_mesh
except Exception:
    _embree_scene = None
    _embree_mesh = None

FLOATS = 14
DEFAULT_MIN_AREA = 0.30          # square metres under which a solid face is dropped
DEFAULT_MIN_SOLID_DIM = 0.50     # metres: middle bbox axis below this drops thin posts/rails
DEFAULT_PROBE_OUT = 1.0          # metres outside solid face to start inward probe ray
DEFAULT_PROBE_DEPTH = 2.2        # metres maximum inward ray reach
DEFAULT_RAYS = 40                # upper-hemisphere visibility + sky-share rays
DEFAULT_WINDOW_GAP = 0.14        # metres: adjacent window panes closer than this merge into one opening
WINDOW_MATERIALS = ("window", "glass", "paper", "pane", "glazing")


@dataclass
class RealMesh:
    """Detailed near mesh of an authored building in its own local metres (Y up)."""

    points: np.ndarray           # (V, 3) float32
    triangles: np.ndarray        # (T, 3) int32
    colors: np.ndarray           # (V, 3) float32 linear RGB in [0, 1]
    slices: np.ndarray | None = None        # (V,) float32 surface slice index; <0 marks windows if window_mask is None
    finishes: np.ndarray | None = None      # (V,) float32 finish gloss (-1..1)
    window_mask: np.ndarray | None = None   # (T,) bool True for window/glass/paper triangles

    def normalized(self) -> "RealMesh":
        p = np.asarray(self.points, np.float32).reshape(-1, 3)
        t = np.asarray(self.triangles, np.int32).reshape(-1, 3)
        c = np.asarray(self.colors, np.float32).reshape(-1, 3)
        if len(c) == 1 and len(p) > 1:
            c = np.broadcast_to(c, p.shape).copy()
        s = np.zeros(len(p), np.float32) if self.slices is None else np.asarray(self.slices, np.float32).reshape(-1)
        f = np.zeros(len(p), np.float32) if self.finishes is None else np.asarray(self.finishes, np.float32).reshape(-1)
        if self.window_mask is None:
            w = (s[t[:, 0]] < 0.0) if len(t) else np.zeros(0, bool)
        else:
            w = np.asarray(self.window_mask, bool).reshape(-1)
        return RealMesh(p, t, np.clip(c, 0.0, 1.0), s, f, w)


class _NumpyRayScene:
    """Vectorized Moller-Trumbore raycaster with triangle AABB prefiltering."""

    def __init__(self, points: np.ndarray, triangles: np.ndarray):
        self.p = np.asarray(points, np.float32).reshape(-1, 3)
        self.t = np.asarray(triangles, np.int32).reshape(-1, 3)
        if len(self.t):
            v = self.p[self.t]
            self.v0 = v[:, 0]
            self.e1 = v[:, 1] - self.v0
            self.e2 = v[:, 2] - self.v0
            self.tmin = v.min(axis=1)
            self.tmax = v.max(axis=1)
            self.bmin = self.tmin.min(axis=0)
            self.bmax = self.tmax.max(axis=0)
        else:
            self.v0 = np.zeros((0, 3), np.float32)
            self.e1 = np.zeros((0, 3), np.float32)
            self.e2 = np.zeros((0, 3), np.float32)
            self.tmin = np.zeros((0, 3), np.float32)
            self.tmax = np.zeros((0, 3), np.float32)
            self.bmin = np.zeros(3, np.float32)
            self.bmax = np.zeros(3, np.float32)

    def intersect(self, origins: np.ndarray, dirs: np.ndarray, max_dist: float = 1e9) -> tuple[np.ndarray, np.ndarray]:
        """Returns (prim_id int32 (-1 if miss), tfar float32)."""
        o = np.asarray(origins, np.float32).reshape(-1, 3)
        d = np.asarray(dirs, np.float32).reshape(-1, 3)
        n_rays = len(o)
        prim = np.full(n_rays, -1, np.int32)
        tfar = np.full(n_rays, np.float32(max_dist), np.float32)
        if not n_rays or not len(self.t):
            return prim, tfar
        # Process in ray chunks to bound peak memory even on large meshes.
        chunk = max(1, min(n_rays, 200000 // max(len(self.t), 1)))
        eps = np.float32(1e-7)
        for i0 in range(0, n_rays, chunk):
            i1 = min(n_rays, i0 + chunk)
            oc = o[i0:i1]                     # (R, 3)
            dc = d[i0:i1]                     # (R, 3)
            # (R, T, 3)
            h = np.cross(dc[:, None, :], self.e2[None, :, :])
            a = np.einsum("ijk,jk->ij", h, self.e1)
            ok = np.abs(a) > eps
            inv_a = np.where(ok, 1.0 / np.where(ok, a, 1.0), 0.0)
            s = oc[:, None, :] - self.v0[None, :, :]
            u = inv_a * np.einsum("ijk,ijk->ij", s, h)
            ok &= (u >= -1e-6) & (u <= 1.0 + 1e-6)
            q = np.cross(s, self.e1[None, :, :])
            v = inv_a * np.einsum("ik,ijk->ij", dc, q)
            ok &= (v >= -1e-6) & (u + v <= 1.0 + 1e-6)
            dist = inv_a * np.einsum("jk,ijk->ij", self.e2, q)
            ok &= (dist > 1e-5) & (dist < max_dist)
            dist = np.where(ok, dist, np.float32(np.inf))
            best_idx = np.argmin(dist, axis=1)
            best_d = dist[np.arange(i1 - i0), best_idx]
            hit = np.isfinite(best_d)
            prim[i0:i1] = np.where(hit, best_idx, -1).astype(np.int32)
            tfar[i0:i1] = np.where(hit, best_d, max_dist).astype(np.float32)
        return prim, tfar


class _EmbreeRayScene:
    def __init__(self, points: np.ndarray, triangles: np.ndarray):
        self.scene = _embree_scene.EmbreeScene()
        self._keep = _embree_mesh(self.scene, np.asarray(points, np.float32), np.asarray(triangles, np.int32))
        self._empty = len(triangles) == 0

    def intersect(self, origins: np.ndarray, dirs: np.ndarray, max_dist: float = 1e9) -> tuple[np.ndarray, np.ndarray]:
        o = np.ascontiguousarray(origins, np.float32).reshape(-1, 3)
        d = np.ascontiguousarray(dirs, np.float32).reshape(-1, 3)
        if not len(o) or self._empty:
            return np.full(len(o), -1, np.int32), np.full(len(o), np.float32(max_dist), np.float32)
        r = self.scene.run(o, d, dists=np.full(len(o), max_dist, np.float32), output=1)
        hit = (r["geomID"] >= 0) & (r["tfar"] < max_dist)
        prim = np.where(hit, r["primID"], -1).astype(np.int32)
        tfar = np.where(hit, r["tfar"], max_dist).astype(np.float32)
        return prim, tfar


def _make_scene(points: np.ndarray, triangles: np.ndarray, backend: str = "auto"):
    if backend == "auto":
        backend = "embreex" if _embree_scene is not None else "numpy"
    if backend == "embreex":
        if _embree_scene is None:
            raise RuntimeError("embreex requested but not installed")
        return _EmbreeRayScene(points, triangles)
    if backend == "numpy":
        return _NumpyRayScene(points, triangles)
    raise ValueError(f"Unknown ray backend: {backend}")


def _fibonacci_hemisphere(n: int) -> np.ndarray:
    """Deterministic unit vectors distributed evenly over the upper hemisphere (y >= 0.05)."""
    k = np.arange(n, dtype=np.float64) + 0.5
    y = 0.05 + 0.95 * (k / n)
    r = np.sqrt(np.maximum(0.0, 1.0 - y * y))
    phi = math.pi * (1.0 + math.sqrt(5.0)) * k
    return np.stack([r * np.cos(phi), y, r * np.sin(phi)], axis=1).astype(np.float32)


def _tangent_basis(normal: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Orthonormal (a, b) basis on a plane with unit normal so cross(a, b) == normal."""
    n = np.asarray(normal, np.float64)
    if abs(n[1]) < 0.95:
        a = np.array([-n[2], 0.0, n[0]], np.float64)
    else:
        a = np.array([1.0, 0.0, 0.0], np.float64)
    a /= max(float(np.linalg.norm(a)), 1e-12)
    b = np.cross(n, a)
    b /= max(float(np.linalg.norm(b)), 1e-12)
    return a, b


def _clip_convex_axis(poly: np.ndarray, axis: int, val: float, keep_le: bool) -> np.ndarray:
    """Sutherland-Hodgman clip of a 2D convex polygon against p[axis] <= val (or >= val)."""
    if len(poly) < 3:
        return np.zeros((0, 2), np.float64)
    out = []
    n = len(poly)
    for i in range(n):
        a = poly[i]
        b = poly[(i + 1) % n]
        da = (val - a[axis]) if keep_le else (a[axis] - val)
        db = (val - b[axis]) if keep_le else (b[axis] - val)
        in_a = da >= -1e-9
        in_b = db >= -1e-9
        if in_a and in_b:
            out.append(b)
        elif in_a and not in_b:
            denom = da - db
            t = float(np.clip(da / denom, 0.0, 1.0)) if abs(denom) > 1e-12 else 0.0
            out.append(a + t * (b - a))
        elif (not in_a) and in_b:
            denom = da - db
            t = float(np.clip(da / denom, 0.0, 1.0)) if abs(denom) > 1e-12 else 0.0
            out.append(a + t * (b - a))
            out.append(b)
    if len(out) < 3:
        return np.zeros((0, 2), np.float64)
    arr = np.asarray(out, np.float64)
    # Remove consecutive duplicate vertices.
    diff = np.linalg.norm(arr - np.roll(arr, 1, axis=0), axis=1)
    arr = arr[diff > 1e-7]
    return arr if len(arr) >= 3 else np.zeros((0, 2), np.float64)


def _poly_area_2d(poly: np.ndarray) -> float:
    if len(poly) < 3:
        return 0.0
    x, y = poly[:, 0], poly[:, 1]
    return 0.5 * abs(float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y)))


def _cut_windows(poly: np.ndarray, rects: Sequence[tuple[float, float, float, float, np.ndarray, float]]) -> tuple[list[np.ndarray], list[tuple[np.ndarray, np.ndarray, float]]]:
    """Cuts 2D axis-aligned window rectangles out of a convex 2D polygon.

    Returns ``(wall_polys, [(win_poly, color, seed), ...])`` with strictly
    disjoint pieces (zero coplanar overlap).
    """
    walls = [poly]
    wins: list[tuple[np.ndarray, np.ndarray, float]] = []
    for u0, u1, v0, v1, color, seed in rects:
        next_walls = []
        for piece in walls:
            pmin = piece.min(axis=0)
            pmax = piece.max(axis=0)
            if pmax[0] <= u0 + 1e-5 or pmin[0] >= u1 - 1e-5 or pmax[1] <= v0 + 1e-5 or pmin[1] >= v1 - 1e-5:
                next_walls.append(piece)
                continue
            left = _clip_convex_axis(piece, 0, u0, True)
            rem = _clip_convex_axis(piece, 0, u0, False)
            right = _clip_convex_axis(rem, 0, u1, False)
            mid = _clip_convex_axis(rem, 0, u1, True)
            bot = _clip_convex_axis(mid, 1, v0, True)
            mid2 = _clip_convex_axis(mid, 1, v0, False)
            top = _clip_convex_axis(mid2, 1, v1, False)
            inside = _clip_convex_axis(mid2, 1, v1, True)
            for sub in (left, right, bot, top):
                if _poly_area_2d(sub) > 1e-4:
                    next_walls.append(sub)
            if _poly_area_2d(inside) > 1e-4:
                wins.append((inside, color, seed))
        walls = next_walls
    return walls, wins


def _cluster_window_boxes(boxes: list[tuple[float, float, float, float, np.ndarray, float]], gap: float) -> list[tuple[float, float, float, float, np.ndarray, float]]:
    """Merges overlapping or near-touching window rects (e.g. divided panes of one window)."""
    if not boxes:
        return []
    # Each cluster: [u0, u1, v0, v1, weighted_color_sum, weight_sum]
    clusters = [[u0, u1, v0, v1, c * w, w] for u0, u1, v0, v1, c, w in boxes]
    merged = True
    while merged:
        merged = False
        out = []
        used = [False] * len(clusters)
        for i in range(len(clusters)):
            if used[i]:
                continue
            cur = list(clusters[i])
            used[i] = True
            changed = True
            while changed:
                changed = False
                for j in range(i + 1, len(clusters)):
                    if used[j]:
                        continue
                    o = clusters[j]
                    if cur[0] - gap <= o[1] and cur[1] + gap >= o[0] and cur[2] - gap <= o[3] and cur[3] + gap >= o[2]:
                        cur[0] = min(cur[0], o[0])
                        cur[1] = max(cur[1], o[1])
                        cur[2] = min(cur[2], o[2])
                        cur[3] = max(cur[3], o[3])
                        cur[4] = cur[4] + o[4]
                        cur[5] = cur[5] + o[5]
                        used[j] = True
                        changed = True
                        merged = True
            out.append(cur)
        clusters = out
    result = []
    for u0, u1, v0, v1, csum, wsum in clusters:
        if (u1 - u0) < 0.15 or (v1 - v0) < 0.15:
            continue
        col = csum / max(wsum, 1e-6)
        # Stable deterministic seed per window from its quantised centre.
        key = f"{round((u0 + u1) * 5.0)}:{round((v0 + v1) * 5.0)}".encode()
        seed = (zlib.crc32(key) % 997) / 997.0
        result.append((u0, u1, v0, v1, col, seed))
    return result


def _emit_convex_3d(
    poly2d: np.ndarray,
    a: np.ndarray,
    b: np.ndarray,
    plane_d: float,
    normal: np.ndarray,
    sl: float,
    fin: float,
    col: np.ndarray,
    sky: float,
    out: list[np.ndarray],
) -> int:
    """Triangulates a 2D convex polygon into 3D Godot-clockwise vertices (14 floats each)."""
    if len(poly2d) < 3:
        return 0
    # Ensure CCW in (a, b) plane where cross(a, b) == normal.
    x, y = poly2d[:, 0], poly2d[:, 1]
    signed = 0.5 * float(np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y))
    if signed < 0.0:
        poly2d = poly2d[::-1]
    pts3 = poly2d[:, 0:1] * a + poly2d[:, 1:2] * b + plane_d * normal
    n3 = normal.astype(np.float32)
    c3 = np.clip(col, 0.0, 1.0).astype(np.float32)
    tris = 0
    for i in range(1, len(pts3) - 1):
        # Convert CCW math order (0, i, i+1) to Godot clockwise front-face order (0, i+1, i).
        for idx in (0, i + 1, i):
            q = pts3[idx]
            uv0 = float(poly2d[idx, 0])
            uv1 = float(poly2d[idx, 1])
            out.append(
                np.array(
                    [q[0], q[1], q[2], n3[0], n3[1], n3[2], uv0, uv1, sl, fin, c3[0], c3[1], c3[2], sky],
                    dtype=np.float32,
                )
            )
        tris += 1
    return tris


def bake_form(
    name: str,
    real: RealMesh,
    solids: Sequence[tuple[np.ndarray, np.ndarray]],
    *,
    min_area: float = DEFAULT_MIN_AREA,
    min_solid_dim: float = DEFAULT_MIN_SOLID_DIM,
    ground_y: float | None = None,
    probe_out: float = DEFAULT_PROBE_OUT,
    probe_depth: float = DEFAULT_PROBE_DEPTH,
    rays: int = DEFAULT_RAYS,
    window_mode: str = "cut",
    window_slice: float = -1.0,
    window_gap: float = DEFAULT_WINDOW_GAP,
    backend: str = "auto",
) -> tuple[np.ndarray, dict]:
    """Bakes one authored kit building into a compact 14-float-per-vertex far form.

    Parameters
    ----------
    name : str
        Building type name (used only for metadata/diagnostics).
    real : RealMesh
        Detailed near mesh of the building.
    solids : sequence of (points, triangles)
        Solid hull meshes from the same building definition.
    ground_y : float or None
        If given, drops non-upward solid faces lying below ``ground_y - 0.1``.
        ``None`` (default) avoids assuming ``y = 0`` so hillside/elevated forms keep all walls.
    window_mode : "cut" | "none"
        "cut" extracts window openings from ``real.window_mask`` and cuts disjoint window
        quads into exterior faces (zero z-fighting); "none" keeps pure solid faces.
    window_slice : float
        Value written to ``UV2.x`` for window triangles (default ``-1.0`` for ``blocks.gdshader``).
    backend : "auto" | "embreex" | "numpy"
        Raycasting backend.
    """
    real = real.normalized()
    P_list, T_list, base = [], [], 0
    for pts, tris in solids:
        a = np.asarray(pts, np.float32).reshape(-1, 3)
        t = np.asarray(tris, np.int32).reshape(-1, 3)
        if not len(a) or not len(t):
            continue
        size = np.ptp(a, axis=0)
        if np.sort(size)[1] < min_solid_dim:
            continue
        P_list.append(a)
        T_list.append(t + base)
        base += len(a)
    if not P_list:
        empty = np.zeros((0, FLOATS), np.float32)
        return empty, {"name": name, "triangles": 0, "window_triangles": 0, "min": [0.0, 0.0, 0.0], "max": [0.0, 0.0, 0.0]}

    P = np.concatenate(P_list, axis=0)
    T = np.concatenate(T_list, axis=0)
    form_scene = _make_scene(P, T, backend=backend)

    # Ensure solid triangles face outward (matching their own geometric normal).
    v = P[T].astype(np.float64)
    cross = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    area = 0.5 * np.linalg.norm(cross, axis=1)
    ok = area > min_area
    v = v[ok]
    N = cross[ok] / (2.0 * area[ok, None])
    if not len(v):
        empty = np.zeros((0, FLOATS), np.float32)
        return empty, {"name": name, "triangles": 0, "window_triangles": 0, "min": [0.0, 0.0, 0.0], "max": [0.0, 0.0, 0.0]}

    # 4 barycentric visibility points on each solid triangle.
    w4 = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]], np.float64) / 6.0
    at4 = np.einsum("sk,tkd->tsd", w4, v)  # (F, 4, 3)

    hemi = _fibonacci_hemisphere(max(8, int(rays)))
    seen = np.zeros(len(v), bool)
    sky_num = np.zeros(len(v), np.float64)
    sky_den = np.zeros(len(v), np.float64)
    for d in hemi:
        nd = N @ d
        front = nd > 0.03
        if not front.any():
            continue
        idx = np.nonzero(front)[0]
        o = (at4[idx] + N[idx, None, :] * 0.03).reshape(-1, 3).astype(np.float32)
        dirs = np.broadcast_to(d, o.shape).copy()
        prim, _ = form_scene.intersect(o, dirs, max_dist=1e6)
        clear = (prim < 0).reshape(len(idx), 4)
        seen[idx] |= clear.any(axis=1)
        w = nd[idx]
        sky_num[idx] += w * clear.mean(axis=1)
        sky_den[idx] += w

    bottom = N[:, 1] < -0.7
    if ground_y is not None:
        bottom |= (at4[..., 1].max(axis=1) < (ground_y - 0.1)) & (N[:, 1] < 0.5)
    keep = seen & ~bottom
    v = v[keep]
    N = N[keep]
    sky_share = np.where(sky_den[keep] > 1e-6, sky_num[keep] / np.maximum(sky_den[keep], 1e-6), 0.62)
    sky_share = np.clip(0.25 + 0.73 * sky_share, 0.25, 0.98)

    if not len(v):
        empty = np.zeros((0, FLOATS), np.float32)
        return empty, {"name": name, "triangles": 0, "window_triangles": 0, "min": [0.0, 0.0, 0.0], "max": [0.0, 0.0, 0.0]}

    # Build ray scene for non-window real faces so facade/roof probes pick wall/roof paint, not glass.
    non_win = ~real.window_mask
    solid_real_tri = real.triangles[non_win] if non_win.any() else real.triangles
    real_scene = _make_scene(real.points, solid_real_tri, backend=backend)

    # 9 barycentric samples per solid triangle for robust surface colour/slice sampling.
    w9 = np.array(
        [
            [1, 1, 1],
            [5, 1, 1],
            [1, 5, 1],
            [1, 1, 5],
            [3, 3, 1],
            [3, 1, 3],
            [1, 3, 3],
            [4, 2, 1],
            [1, 2, 4],
        ],
        np.float64,
    )
    w9 /= w9.sum(axis=1, keepdims=True)
    at9 = np.einsum("sk,tkd->tsd", w9, v)
    probe_o = (at9 + N[:, None, :] * probe_out).reshape(-1, 3).astype(np.float32)
    probe_d = np.repeat(-N.astype(np.float32), 9, axis=0)
    prim, tfar = real_scene.intersect(probe_o, probe_d, max_dist=float(probe_out + probe_depth))
    hit = prim >= 0

    # Average colour/slice/finish across all 3 vertices of each hit triangle (not vertex 0 alone).
    tri_safe = solid_real_tri[np.where(hit, prim, 0)]
    hit_sl = np.where(hit, real.slices[tri_safe[:, 0]], -99.0).reshape(len(v), 9)
    hit_col = real.colors[tri_safe].mean(axis=1).reshape(len(v), 9, 3)
    hit_fin = real.finishes[tri_safe].mean(axis=1).reshape(len(v), 9)

    # Precompute window triangles from real mesh for window_mode == "cut".
    win_pts = np.zeros((0, 3, 3), np.float64)
    win_nrm = np.zeros((0, 3), np.float64)
    win_col = np.zeros((0, 3), np.float64)
    win_area = np.zeros(0, np.float64)
    if window_mode == "cut" and real.window_mask.any():
        wt = real.triangles[real.window_mask]
        wp = real.points[wt].astype(np.float64)
        wc = np.cross(wp[:, 1] - wp[:, 0], wp[:, 2] - wp[:, 0])
        wa = 0.5 * np.linalg.norm(wc, axis=1)
        valid_w = wa > 1e-4
        win_pts = wp[valid_w]
        win_nrm = wc[valid_w] / (2.0 * wa[valid_w, None])
        win_col = real.colors[wt[valid_w]].mean(axis=1).astype(np.float64)
        win_area = wa[valid_w]

    out: list[np.ndarray] = []
    win_tris_total = 0
    for t_idx in range(len(v)):
        good = hit_sl[t_idx] > -0.5
        if good.any():
            sl_vals = np.round(hit_sl[t_idx][good]).astype(int)
            sl = int(np.bincount(np.maximum(sl_vals, 0)).argmax())
            m = good & (np.round(hit_sl[t_idx]).astype(int) == sl)
            col = hit_col[t_idx][m].mean(axis=0)
            fin = float(hit_fin[t_idx][m].mean())
        else:
            sl, col, fin = 0, np.array([0.5, 0.5, 0.5], np.float64), 0.0

        nt = N[t_idx]
        a, b = _tangent_basis(nt)
        plane_d = float(np.dot(v[t_idx, 0], nt))
        poly2d = np.stack([v[t_idx] @ a, v[t_idx] @ b], axis=1)
        sky = float(sky_share[t_idx])

        # Find window openings belonging to this face (vertical/near-vertical walls or skylights).
        face_wins = []
        if len(win_pts):
            align = (win_nrm @ nt) > 0.5
            if align.any():
                wc_pts = win_pts[align]
                wc_mid = wc_pts.mean(axis=1)
                dist_plane = (wc_mid @ nt) - plane_d
                near_plane = (dist_plane > -probe_depth) & (dist_plane < probe_out)
                if near_plane.any():
                    cand_pts = wc_pts[near_plane]
                    cand_col = win_col[align][near_plane]
                    cand_area = win_area[align][near_plane]
                    pmin = poly2d.min(axis=0)
                    pmax = poly2d.max(axis=0)
                    raw_boxes = []
                    for k in range(len(cand_pts)):
                        u = cand_pts[k] @ a
                        vv = cand_pts[k] @ b
                        u0, u1 = float(u.min()), float(u.max())
                        v0, v1 = float(vv.min()), float(vv.max())
                        if u1 <= pmin[0] + 0.02 or u0 >= pmax[0] - 0.02 or v1 <= pmin[1] + 0.02 or v0 >= pmax[1] - 0.02:
                            continue
                        raw_boxes.append((u0, u1, v0, v1, cand_col[k], float(cand_area[k])))
                    face_wins = _cluster_window_boxes(raw_boxes, gap=window_gap)

        if face_wins:
            wall_polys, win_polys = _cut_windows(poly2d, face_wins)
            for wp in wall_polys:
                _emit_convex_3d(wp, a, b, plane_d, nt, float(sl), fin, col, sky, out)
            for wp, wcol, wseed in win_polys:
                win_tris_total += _emit_convex_3d(wp, a, b, plane_d, nt, float(window_slice), wseed, wcol, sky, out)
        else:
            _emit_convex_3d(poly2d, a, b, plane_d, nt, float(sl), fin, col, sky, out)

    arr = np.asarray(out, np.float32).reshape(-1, FLOATS)
    if len(arr):
        lo = [round(float(x), 4) for x in arr[:, :3].min(axis=0)]
        hi = [round(float(x), 4) for x in arr[:, :3].max(axis=0)]
    else:
        lo, hi = [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]
    meta = {
        "name": name,
        "triangles": len(arr) // 3,
        "window_triangles": win_tris_total,
        "min": lo,
        "max": hi,
    }
    return arr, meta


# ----------------------------------------------------------------- pack I/O

def write_pack(bin_path: str | Path, json_path: str | Path, forms: dict[str, tuple[np.ndarray, dict] | np.ndarray]) -> dict:
    """Writes gzip ``plain.bin`` and metadata ``plain.json`` (14 float32 per vertex)."""
    bin_path, json_path = Path(bin_path), Path(json_path)
    bin_path.parent.mkdir(parents=True, exist_ok=True)
    json_path.parent.mkdir(parents=True, exist_ok=True)
    chunks, rows, bounds = [], {}, {}
    at = 0
    win_tris = 0
    for name in sorted(forms):
        item = forms[name]
        if isinstance(item, tuple):
            arr, info = item
        else:
            arr = np.asarray(item, np.float32).reshape(-1, FLOATS)
            info = {}
        arr = np.asarray(arr, np.float32).reshape(-1, FLOATS)
        rows[name] = [at, len(arr)]
        if len(arr):
            bounds[name] = {
                "min": info.get("min", [round(float(x), 4) for x in arr[:, :3].min(axis=0)]),
                "max": info.get("max", [round(float(x), 4) for x in arr[:, :3].max(axis=0)]),
            }
        else:
            bounds[name] = {"min": [0.0, 0.0, 0.0], "max": [0.0, 0.0, 0.0]}
        win_tris += int(info.get("window_triangles", 0))
        at += len(arr)
        chunks.append(arr)
    raw = np.concatenate(chunks, axis=0).astype("<f4").tobytes() if chunks else b""
    bin_path.write_bytes(gzip.compress(raw, compresslevel=9, mtime=0))
    doc = {
        "version": 1,
        "floats": FLOATS,
        "count": at,
        "rows": rows,
        "bounds": bounds,
        "stats": {"forms": len(rows), "triangles": at // 3, "window_triangles": win_tris},
    }
    json_path.write_text(json.dumps(doc, separators=(",", ":")) + "\n")
    return doc


def read_pack(bin_path: str | Path, json_path: str | Path) -> tuple[dict, dict[str, np.ndarray]]:
    """Reads a pack written by ``write_pack`` back into ``(meta, {name: (V, 14) float32})``."""
    meta = json.loads(Path(json_path).read_text())
    raw = gzip.decompress(Path(bin_path).read_bytes())
    arr = np.frombuffer(raw, dtype="<f4").reshape(int(meta["count"]), int(meta["floats"]))
    forms = {name: arr[start : start + count].copy() for name, (start, count) in meta["rows"].items()}
    return meta, forms


# ------------------------------------------------------- pure-Python GLB reader

_GLTF_TYPES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
_GLTF_DTYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}


def _gltf_accessor(doc: dict, blob: bytes, idx: int) -> np.ndarray:
    acc = doc["accessors"][idx]
    view = doc["bufferViews"][acc["bufferView"]]
    dtype = np.dtype(_GLTF_DTYPES[acc["componentType"]]).newbyteorder("<")
    comps = _GLTF_TYPES[acc["type"]]
    count = int(acc["count"])
    offset = int(view.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    stride = int(view.get("byteStride", 0))
    elem_bytes = dtype.itemsize * comps
    if stride and stride != elem_bytes:
        out = np.empty((count, comps), dtype=dtype)
        for i in range(count):
            pos = offset + i * stride
            out[i] = np.frombuffer(blob, dtype=dtype, count=comps, offset=pos)
    else:
        out = np.frombuffer(blob, dtype=dtype, count=count * comps, offset=offset).reshape(count, comps).copy()
    if acc.get("normalized"):
        if dtype == np.uint8:
            out = out.astype(np.float32) / 255.0
        elif dtype == np.int8:
            out = np.maximum(out.astype(np.float32) / 127.0, -1.0)
        elif dtype == np.uint16:
            out = out.astype(np.float32) / 65535.0
        elif dtype == np.int16:
            out = np.maximum(out.astype(np.float32) / 32767.0, -1.0)
    return out.reshape(-1) if comps == 1 else out


def _node_matrix(node: dict) -> np.ndarray:
    if "matrix" in node:
        return np.asarray(node["matrix"], np.float64).reshape(4, 4).T
    t = np.asarray(node.get("translation", [0.0, 0.0, 0.0]), np.float64)
    s = np.asarray(node.get("scale", [1.0, 1.0, 1.0]), np.float64)
    q = np.asarray(node.get("rotation", [0.0, 0.0, 0.0, 1.0]), np.float64)
    x, y, z, w = q
    rot = np.array(
        [
            [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
            [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
            [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
        ],
        np.float64,
    )
    m = np.eye(4, dtype=np.float64)
    m[:3, :3] = rot * s[None, :]
    m[:3, 3] = t
    return m


def read_glb(path: str | Path, solid_node: str = "solid", window_materials: Iterable[str] = WINDOW_MATERIALS) -> tuple[RealMesh, list[tuple[np.ndarray, np.ndarray]]]:
    """Reads an authored kit .glb with a detailed mesh node and optional ``solid`` node."""
    data = Path(path).read_bytes()
    magic, version, _ = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67 or version != 2:
        raise ValueError(f"Not a glTF 2.0 binary file: {path}")
    pos = 12
    doc, blob = {}, b""
    while pos + 8 <= len(data):
        length, kind = struct.unpack_from("<II", data, pos)
        chunk = data[pos + 8 : pos + 8 + length]
        if kind == 0x4E4F534A:
            doc = json.loads(chunk.decode("utf-8"))
        elif kind == 0x004E4942:
            blob = chunk
        pos += 8 + length

    materials = doc.get("materials", [])
    win_words = tuple(w.lower() for w in window_materials)
    nodes = doc.get("nodes", [])
    parents = {}
    for i, node in enumerate(nodes):
        for ch in node.get("children", []):
            parents[ch] = i

    def world_m(i: int) -> np.ndarray:
        m = _node_matrix(nodes[i])
        while i in parents:
            i = parents[i]
            m = _node_matrix(nodes[i]) @ m
        return m

    real_p, real_t, real_c, real_s, real_f, real_w = [], [], [], [], [], []
    base = 0
    solids: list[tuple[np.ndarray, np.ndarray]] = []
    for i, node in enumerate(nodes):
        if "mesh" not in node:
            continue
        m = world_m(i)
        name = str(node.get("name", ""))
        mesh = doc["meshes"][node["mesh"]]
        for prim in mesh.get("primitives", []):
            attrs = prim["attributes"]
            pts = _gltf_accessor(doc, blob, attrs["POSITION"]).astype(np.float64)
            pts = (pts @ m[:3, :3].T + m[:3, 3]).astype(np.float32)
            if "indices" in prim:
                tris = _gltf_accessor(doc, blob, prim["indices"]).astype(np.int32).reshape(-1, 3)
            else:
                tris = np.arange(len(pts), dtype=np.int32).reshape(-1, 3)
            if np.linalg.det(m[:3, :3]) < 0.0:
                tris = tris[:, ::-1]
            if name == solid_node:
                solids.append((pts, tris))
                continue
            mat_idx = prim.get("material", -1)
            mat = materials[mat_idx] if 0 <= mat_idx < len(materials) else {}
            mat_name = str(mat.get("name", "")).lower()
            is_win = any(w in mat_name for w in win_words)
            if "COLOR_0" in attrs:
                col_raw = _gltf_accessor(doc, blob, attrs["COLOR_0"]).astype(np.float32)
                col = col_raw[:, :3]
            else:
                factor = mat.get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.6, 0.6, 0.6, 1.0])
                col = np.broadcast_to(np.asarray(factor[:3], np.float32), (len(pts), 3)).copy()
            if "TEXCOORD_1" in attrs:
                uv2 = _gltf_accessor(doc, blob, attrs["TEXCOORD_1"]).astype(np.float32)
                sl = uv2[:, 0]
                fin = uv2[:, 1]
            else:
                sl = np.full(len(pts), -1.0 if is_win else 0.0, np.float32)
                fin = np.zeros(len(pts), np.float32)
            real_p.append(pts)
            real_t.append(tris + base)
            real_c.append(col)
            real_s.append(sl)
            real_f.append(fin)
            real_w.append(np.full(len(tris), is_win, bool))
            base += len(pts)

    if not real_p:
        raise ValueError(f"No drawable mesh primitives in {path}")
    real = RealMesh(
        points=np.concatenate(real_p, axis=0),
        triangles=np.concatenate(real_t, axis=0),
        colors=np.concatenate(real_c, axis=0),
        slices=np.concatenate(real_s, axis=0),
        finishes=np.concatenate(real_f, axis=0),
        window_mask=np.concatenate(real_w, axis=0),
    )
    return real, solids


# -------------------------------------------- declarative authored house kit

def _quad_ccw(p0, p1, p2, p3, color, sl, fin, is_win, lists):
    """Appends one CCW quad (normal = cross(p1-p0, p2-p0)) to builder lists."""
    pts, tris, cols, slices, fins, wins = lists
    base = len(pts)
    pts.extend([p0, p1, p2, p3])
    cols.extend([color, color, color, color])
    slices.extend([sl, sl, sl, sl])
    fins.extend([fin, fin, fin, fin])
    tris.extend([[base, base + 1, base + 2], [base, base + 2, base + 3]])
    wins.extend([is_win, is_win])


def _tri_ccw(p0, p1, p2, color, sl, fin, is_win, lists):
    pts, tris, cols, slices, fins, wins = lists
    base = len(pts)
    pts.extend([p0, p1, p2])
    cols.extend([color, color, color])
    slices.extend([sl, sl, sl])
    fins.extend([fin, fin, fin])
    tris.append([base, base + 1, base + 2])
    wins.append(is_win)


def _box_hull(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> tuple[np.ndarray, np.ndarray]:
    """Closed CCW box solid."""
    pts = np.array(
        [
            [x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1],
            [x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1],
        ],
        dtype=np.float32,
    )
    tris = np.array(
        [
            [3, 2, 6], [3, 6, 7],  # +Z
            [1, 0, 4], [1, 4, 5],  # -Z
            [2, 1, 5], [2, 5, 6],  # +X
            [0, 3, 7], [0, 7, 4],  # -X
            [7, 6, 5], [7, 5, 4],  # +Y
            [0, 1, 2], [0, 2, 3],  # -Y
        ],
        dtype=np.int32,
    )
    return pts, tris


def _gable_roof_hull(x0: float, x1: float, y0: float, rise: float, z0: float, z1: float, axis: int = 0) -> tuple[np.ndarray, np.ndarray]:
    """Closed CCW triangular prism roof sitting at y0 with ridge y0 + rise."""
    y1 = y0 + rise
    if axis == 0:  # ridge along X
        zc = 0.5 * (z0 + z1)
        pts = np.array(
            [
                [x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1],
                [x0, y1, zc], [x1, y1, zc],
            ],
            dtype=np.float32,
        )
        tris = np.array(
            [
                [3, 2, 5], [3, 5, 4],  # +Z slope
                [1, 0, 4], [1, 4, 5],  # -Z slope
                [2, 1, 5],             # +X gable
                [0, 3, 4],             # -X gable
                [0, 1, 2], [0, 2, 3],  # bottom
            ],
            dtype=np.int32,
        )
    else:  # ridge along Z
        xc = 0.5 * (x0 + x1)
        pts = np.array(
            [
                [x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1],
                [xc, y1, z0], [xc, y1, z1],
            ],
            dtype=np.float32,
        )
        tris = np.array(
            [
                [2, 1, 4], [2, 4, 5],  # +X slope
                [0, 3, 5], [0, 5, 4],  # -X slope
                [3, 2, 5],             # +Z gable
                [1, 0, 4],             # -Z gable
                [0, 1, 2], [0, 2, 3],  # bottom
            ],
            dtype=np.int32,
        )
    return pts, tris


def _hip_roof_hull(x0: float, x1: float, y0: float, rise: float, z0: float, z1: float) -> tuple[np.ndarray, np.ndarray]:
    """Closed CCW hipped roof sitting at y0 with ridge y0 + rise."""
    y1 = y0 + rise
    w, d = x1 - x0, z1 - z0
    if w >= d:
        inset = 0.48 * d
        zc = 0.5 * (z0 + z1)
        pts = np.array(
            [
                [x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1],
                [x0 + inset, y1, zc], [x1 - inset, y1, zc],
            ],
            dtype=np.float32,
        )
        tris = np.array(
            [
                [3, 2, 5], [3, 5, 4],  # +Z
                [1, 0, 4], [1, 4, 5],  # -Z
                [2, 1, 5],             # +X hip
                [0, 3, 4],             # -X hip
                [0, 1, 2], [0, 2, 3],  # bottom
            ],
            dtype=np.int32,
        )
    else:
        inset = 0.48 * w
        xc = 0.5 * (x0 + x1)
        pts = np.array(
            [
                [x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1],
                [xc, y1, z0 + inset], [xc, y1, z1 - inset],
            ],
            dtype=np.float32,
        )
        tris = np.array(
            [
                [2, 1, 4], [2, 4, 5],  # +X
                [0, 3, 5], [0, 5, 4],  # -X
                [3, 2, 5],             # +Z hip
                [1, 0, 4],             # -Z hip
                [0, 1, 2], [0, 2, 3],  # bottom
            ],
            dtype=np.int32,
        )
    return pts, tris


def build_kit_house(spec: dict) -> tuple[RealMesh, list[tuple[np.ndarray, np.ndarray]]]:
    """Builds BOTH the detailed near mesh and matching solid hulls from one house spec.

    Keys in ``spec`` (all metres, linear RGB colours):
      width, depth, wall_height, base_y (default 0.0)
      roof: {"kind": "gable"|"hip"|"flat", "rise": float, "overhang": float, "axis": 0|1}
      wall_color, roof_color, trim_color, window_color
      wall_slice (0), roof_slice (1), trim_slice (2)
      windows: list of {"side": 0..3 (+Z, +X, -Z, -X), "u": [u0, u1], "v": [v0, v1]}
               or "window_grid": {"cols": int, "rows": int, "w": float, "h": float, "sill": float, "sides": [0, 2]}
    """
    w = float(spec["width"])
    d = float(spec["depth"])
    h = float(spec["wall_height"])
    y0 = float(spec.get("base_y", 0.0))
    x0, x1 = -0.5 * w, 0.5 * w
    z0, z1 = -0.5 * d, 0.5 * d

    wall_col = np.asarray(spec.get("wall_color", [0.62, 0.58, 0.50]), np.float32)
    roof_col = np.asarray(spec.get("roof_color", [0.24, 0.14, 0.11]), np.float32)
    trim_col = np.asarray(spec.get("trim_color", [0.76, 0.74, 0.70]), np.float32)
    win_col = np.asarray(spec.get("window_color", [0.07, 0.10, 0.14]), np.float32)
    wall_sl = float(spec.get("wall_slice", 0.0))
    roof_sl = float(spec.get("roof_slice", 1.0))
    trim_sl = float(spec.get("trim_slice", 2.0))

    roof_cfg = spec.get("roof", {"kind": "flat", "rise": 0.0, "overhang": 0.25})
    rkind = str(roof_cfg.get("kind", "flat"))
    rise = float(roof_cfg.get("rise", 0.0))
    overhang = float(roof_cfg.get("overhang", 0.25))
    axis = int(roof_cfg.get("axis", 0))

    lists = ([], [], [], [], [], [])

    # Collect windows per side (0: +Z, 1: +X, 2: -Z, 3: -X), local u in [-span/2, span/2], v in [0, h].
    wins_by_side: dict[int, list[tuple[float, float, float, float]]] = {0: [], 1: [], 2: [], 3: []}
    if "windows" in spec:
        for win in spec["windows"]:
            wins_by_side[int(win["side"])].append((float(win["u"][0]), float(win["u"][1]), float(win["v"][0]), float(win["v"][1])))
    elif "window_grid" in spec:
        g = spec["window_grid"]
        cols = max(1, int(g.get("cols", 2)))
        rows = max(1, int(g.get("rows", 1)))
        ww = float(g.get("w", 1.2))
        wh = float(g.get("h", 1.4))
        sill = float(g.get("sill", 0.9))
        storey = float(g.get("storey", h / rows))
        for side in g.get("sides", [0, 2]):
            span = w if side in (0, 2) else d
            step = span / cols
            for r in range(rows):
                v0 = r * storey + sill
                v1 = min(v0 + wh, h - 0.25)
                if v1 - v0 < 0.3:
                    continue
                for c in range(cols):
                    uc = -0.5 * span + (c + 0.5) * step
                    u0, u1 = max(uc - 0.5 * ww, -0.5 * span + 0.2), min(uc + 0.5 * ww, 0.5 * span - 0.2)
                    if u1 - u0 >= 0.3:
                        wins_by_side[int(side)].append((u0, u1, v0, v1))

    # Build detailed walls with recessed windows, sills and frames.
    # Side definitions: (origin_at_u0_v0, u_axis, outward_normal, span)
    sides = [
        (np.array([0.0, y0, z1]), np.array([1.0, 0.0, 0.0]), np.array([0.0, 0.0, 1.0]), w),
        (np.array([x1, y0, 0.0]), np.array([0.0, 0.0, -1.0]), np.array([1.0, 0.0, 0.0]), d),
        (np.array([0.0, y0, z0]), np.array([-1.0, 0.0, 0.0]), np.array([0.0, 0.0, -1.0]), w),
        (np.array([x0, y0, 0.0]), np.array([0.0, 0.0, 1.0]), np.array([-1.0, 0.0, 0.0]), d),
    ]
    up = np.array([0.0, 1.0, 0.0])
    recess = 0.08
    frame_w = 0.07
    for s_idx, (orig, u_ax, n_ax, span) in enumerate(sides):
        w_rects = [(u0, u1, v0, v1, win_col, 0.0) for (u0, u1, v0, v1) in wins_by_side[s_idx]]
        face_poly = np.array([[-0.5 * span, 0.0], [0.5 * span, 0.0], [0.5 * span, h], [-0.5 * span, h]], np.float64)
        wall_polys, _ = _cut_windows(face_poly, w_rects)
        for wp in wall_polys:
            for i in range(1, len(wp) - 1):
                p0 = orig + wp[0, 0] * u_ax + wp[0, 1] * up
                p1 = orig + wp[i, 0] * u_ax + wp[i, 1] * up
                p2 = orig + wp[i + 1, 0] * u_ax + wp[i + 1, 1] * up
                _tri_ccw(p0, p1, p2, wall_col, wall_sl, 0.0, False, lists)
        for u0, u1, v0, v1 in wins_by_side[s_idx]:
            # Recessed glass pane.
            p0 = orig + u0 * u_ax + v0 * up - recess * n_ax
            p1 = orig + u1 * u_ax + v0 * up - recess * n_ax
            p2 = orig + u1 * u_ax + v1 * up - recess * n_ax
            p3 = orig + u0 * u_ax + v1 * up - recess * n_ax
            _quad_ccw(p0, p1, p2, p3, win_col, -1.0, 0.0, True, lists)
            # Reveals + sill trim.
            q0 = orig + u0 * u_ax + v0 * up
            q1 = orig + u1 * u_ax + v0 * up
            q2 = orig + u1 * u_ax + v1 * up
            q3 = orig + u0 * u_ax + v1 * up
            _quad_ccw(q0, q1, p1, p0, trim_col, trim_sl, 0.0, False, lists)  # sill
            _quad_ccw(q2, q3, p3, p2, trim_col, trim_sl, 0.0, False, lists)  # head
            _quad_ccw(q3, q0, p0, p3, trim_col, trim_sl, 0.0, False, lists)  # left jamb
            _quad_ccw(q1, q2, p2, p1, trim_col, trim_sl, 0.0, False, lists)  # right jamb
            # Protruding sill lip (detailed near-only geometry).
            s_out = 0.05
            _quad_ccw(
                orig + (u0 - frame_w) * u_ax + (v0 - 0.06) * up + s_out * n_ax,
                orig + (u1 + frame_w) * u_ax + (v0 - 0.06) * up + s_out * n_ax,
                orig + (u1 + frame_w) * u_ax + v0 * up + s_out * n_ax,
                orig + (u0 - frame_w) * u_ax + v0 * up + s_out * n_ax,
                trim_col,
                trim_sl,
                0.0,
                False,
                lists,
            )

    # Roof geometry + solids.
    solids: list[tuple[np.ndarray, np.ndarray]] = [_box_hull(x0, x1, y0, y0 + h, z0, z1)]
    yh = y0 + h
    ox0, ox1, oz0, oz1 = x0 - overhang, x1 + overhang, z0 - overhang, z1 + overhang
    if rkind == "flat" or rise <= 0.01:
        parapet = float(roof_cfg.get("parapet", 0.35))
        _quad_ccw([x0, yh, z1], [x1, yh, z1], [x1, yh, z0], [x0, yh, z0], roof_col, roof_sl, 0.0, False, lists)
        if parapet > 0.05:
            # Parapet coping cap & walls
            pt = 0.25
            for px0, px1, pz0, pz1 in (
                (x0, x1, z1 - pt, z1),
                (x0, x1, z0, z0 + pt),
                (x0, x0 + pt, z0 + pt, z1 - pt),
                (x1 - pt, x1, z0 + pt, z1 - pt),
            ):
                bp, bt = _box_hull(px0, px1, yh, yh + parapet, pz0, pz1)
                for f in bt:
                    _tri_ccw(bp[f[0]], bp[f[1]], bp[f[2]], trim_col, trim_sl, 0.0, False, lists)
            solids[0] = _box_hull(x0, x1, y0, yh + parapet, z0, z1)
    elif rkind == "gable":
        rp, rt = _gable_roof_hull(ox0, ox1, yh, rise, oz0, oz1, axis=axis)
        for idx, f in enumerate(rt):
            is_gable_end = (idx in (4, 5))
            c = wall_col if is_gable_end else roof_col
            sl = wall_sl if is_gable_end else roof_sl
            _tri_ccw(rp[f[0]], rp[f[1]], rp[f[2]], c, sl, 0.0, False, lists)
        solids.append(_gable_roof_hull(ox0, ox1, yh, rise, oz0, oz1, axis=axis))
    elif rkind == "hip":
        rp, rt = _hip_roof_hull(ox0, ox1, yh, rise, oz0, oz1)
        for f in rt:
            _tri_ccw(rp[f[0]], rp[f[1]], rp[f[2]], roof_col, roof_sl, 0.0, False, lists)
        solids.append(_hip_roof_hull(ox0, ox1, yh, rise, oz0, oz1))
    else:
        raise ValueError(f"Unsupported roof kind: {rkind}")

    pts, tris, cols, slices, fins, wins = lists
    real = RealMesh(
        points=np.asarray(pts, np.float32),
        triangles=np.asarray(tris, np.int32),
        colors=np.asarray(cols, np.float32),
        slices=np.asarray(slices, np.float32),
        finishes=np.asarray(fins, np.float32),
        window_mask=np.asarray(wins, bool),
    )
    return real, solids


def main(argv: Sequence[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    if len(args) < 2:
        print("Usage: python3 -m tools.houses.far_blocks IN_DIR OUT_DIR [--no-windows] [--ground Y]")
        return 2
    in_dir, out_dir = Path(args[0]), Path(args[1])
    window_mode = "none" if "--no-windows" in args else "cut"
    ground_y = float(args[args.index("--ground") + 1]) if "--ground" in args else None
    glbs = sorted(in_dir.glob("*.glb"))
    if not glbs:
        sys.exit(f"No .glb files found in {in_dir}")
    forms = {}
    for path in glbs:
        real, solids = read_glb(path)
        forms[path.stem] = bake_form(path.stem, real, solids, ground_y=ground_y, window_mode=window_mode)
    doc = write_pack(out_dir / "plain.bin", out_dir / "plain.json", forms)
    print(f"Baked {doc['stats']['forms']} forms, {doc['stats']['triangles']} triangles ({doc['stats']['window_triangles']} window), {(out_dir / 'plain.bin').stat().st_size // 1024} kB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

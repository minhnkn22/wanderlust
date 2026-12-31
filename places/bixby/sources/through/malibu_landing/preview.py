"""A plain picture of the baked pier without an engine: one sun, one sky, hard edges. For looking at shapes and signs, not at light.
    python3 preview.py PICTURE.png  ex ey ez  tx ty tz  [fov]  [far]      eye and target in the pier's metres (x across, y over the planks, z to sea)"""
import json, struct, sys, zlib
from pathlib import Path
import numpy as np
from PIL import Image

DATA = Path(__file__).resolve().parents[3] / "game/data/story/malibu_landing"


def read(path):
    raw = Path(path).read_bytes()
    n = struct.unpack_from("<I", raw, 4)[0]
    head = json.loads(raw[8:8 + n])
    assert raw[:4] == b"MLP1" and len(raw) == 8 + n + head["bytes"]
    out = {}
    for row in head["meshes"]:
        v, i, at = row["vertices"], row["indices"], 0
        body = zlib.decompress(raw[8 + n + row["at"]:8 + n + row["at"] + row["packed"]])
        assert len(body) == row["bytes"]
        parts = []
        for kind, wide, many in (("<f4", 3, v), ("i1", 4, v), ("u1", 4, v), ("<f4", 2, v), ("<i4", 3, i // 3)):
            a = np.frombuffer(body, kind, many * wide, at).reshape(many, wide); at += a.nbytes; parts.append(a)
        out[row["name"]] = parts
    return head, out


def picture(meshes, eye, target, fov=60, size=(960, 540), up=1.5, ground=True):
    W, H = int(size[0] * up), int(size[1] * up)
    eye, target = np.array(eye, float), np.array(target, float)
    f = target - eye; f /= np.linalg.norm(f); r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f)
    k = H / 2 / np.tan(np.radians(fov) / 2)
    sun = np.array([-.55, .62, .35]); sun /= np.linalg.norm(sun)
    signs = np.asarray(Image.open(DATA / "signs.bin").convert("RGB"), float) / 255; planks = np.asarray(Image.open(DATA / "planks.bin").convert("RGB"), float) / 255
    y, x = np.mgrid[0:H, 0:W]
    ray = (f + ((x + .5 - W / 2) / k)[..., None] * r + ((H / 2 - y - .5) / k)[..., None] * u)
    t = np.clip(ray[..., 1] / np.linalg.norm(ray, axis=2), 0, 1)[..., None]
    page = np.array([.74, .83, .9]) * (1 - t) + np.array([.3, .5, .78]) * t
    depth = np.full((H, W), 1e9)
    if ground:
        s = np.where(ray[..., 1] < 0, (-6.55 - eye[1]) / np.minimum(ray[..., 1], -1e-6), 1e9); page[ray[..., 1] < 0] = [.12, .3, .38]; depth = np.where(ray[..., 1] < 0, s, depth)
    for p, n, c, uv, tri in meshes:
        q = p - eye; cam = np.stack([q @ r, q @ u, q @ f], 1)
        for a in tri:
            v = cam[a]
            if v[:, 2].max() < .15: continue
            w = n[a].mean(0)[:3] / 127.
            poly = [np.concatenate([v[i], [i == 0, i == 1, i == 2]]) for i in range(3)]
            cut = []
            for i in range(3):
                A, B = poly[i], poly[(i + 1) % 3]
                if A[2] >= .15: cut.append(A)
                if (A[2] < .15) != (B[2] < .15): cut.append(A + (B - A) * (.15 - A[2]) / (B[2] - A[2]))
            for i in range(1, len(cut) - 1):
                T = np.array([cut[0], cut[i], cut[i + 1]])
                sx, sy, iz = W / 2 + k * T[:, 0] / T[:, 2], H / 2 - k * T[:, 1] / T[:, 2], 1 / T[:, 2]
                x0, x1, y0, y1 = max(0, int(sx.min())), min(W, int(sx.max()) + 2), max(0, int(sy.min())), min(H, int(sy.max()) + 2)
                if x0 >= x1 or y0 >= y1: continue
                area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
                if abs(area) < 1e-9: continue
                gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
                b1 = ((gx - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (gy - sy[0])) / area
                b2 = ((sx[1] - sx[0]) * (gy - sy[0]) - (gx - sx[0]) * (sy[1] - sy[0])) / area
                b0 = 1 - b1 - b2
                z = 1 / np.maximum(1e-9, b0 * iz[0] + b1 * iz[1] + b2 * iz[2])
                ok = (b0 >= 0) & (b1 >= 0) & (b2 >= 0) & (z < depth[y0:y1, x0:x1])
                if not ok.any(): continue
                kind = int(c[a[0]][3]) // 32
                w3 = np.stack([b0[ok] * iz[0], b1[ok] * iz[1], b2[ok] * iz[2]], 1) * z[ok][:, None]
                bary = w3 @ T[:, 3:]
                albedo = bary @ (c[a][:, :3] / 255.) ** 2
                st = bary @ uv[a]
                if kind in (4, 5): albedo = signs[np.clip((st[:, 1] * 1024).astype(int), 0, 1023), np.clip((st[:, 0] * 1024).astype(int), 0, 1023)] ** 2.2
                if kind == 1 and len(planks) and p.shape[0] > 5000: albedo = albedo * planks[(st[:, 1] * 512).astype(int) % 512, (st[:, 0] * 512).astype(int) % 512] ** 2.2 * 3
                if kind == 1 and p.shape[0] > 5000 and st[0, 0] < 0: albedo = np.tile([.2, .12, .08], (len(st), 1))
                if kind == 2: albedo = np.tile([.06, .1, .13], (len(st), 1))
                side = -w if w @ (p[a[0]] - eye) > 0 else w
                light = 1.5 * max(0, side @ sun) + .38 + .2 * side[1]
                page[y0:y1, x0:x1][ok] = np.clip(albedo * light, 0, 1) ** (1 / 2.2) if kind != 3 else [1, .85, .6]
                depth[y0:y1, x0:x1][ok] = z[ok]
    im = Image.fromarray((np.clip(page, 0, 1) * 255).astype("u1")).resize(size, Image.BOX)
    return im, depth


if __name__ == "__main__":
    a = sys.argv[2:]
    far = "far" in a; a = [float(v) for v in a if v != "far"]
    _, m = read(DATA / "pier.bin")
    pick = [m[n + "_far"] if far or (n != "landing" and a[2] < 60) else m[n] for n in ("landing", "span", "head")]
    if "mixed" in sys.argv: pick = list(m.values())
    picture(pick, a[:3], a[3:6], *(a[6:7] or [60]))[0].save(sys.argv[1])

"""The host at his standing desk: host.py GAME

Takes one of the people of Microsoft Rocketbox that the game already has (assets/people/lookout/m06, MIT, its notice in the CREDITS.md beside it), keeps
body and breath of his recorded `stand`, and puts his hands on a keyboard: shoulders, elbows and wrists reach given points with the arms' own lengths, and
the fingers tap. His clothes get other colours and his hair some grey, so that he is nobody whom one meets again at the café. Writes
data/story/sm_dewey/host/standing.*, as addons/anka_world/people/standing.gd reads them. He looks straight ahead in all frames: sm_dewey/host.gdshader
turns neck and head, live. Nothing of him stands for a real person who lives in that house: nobody asked who does.
"""
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

GAME = Path(sys.argv[1])
FROM, OUT = GAME / "assets/people/lookout/m06", GAME / "data/story/sm_dewey/host"
FRAMES, RATE = 96, 12.0
# Wrists over the keyboard, metres from the point between his feet, -z ahead: half apart, height, ahead.
WRIST = (0.105, 1.155, -0.335)


def matrices(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float), -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1), np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)


def turns(m):
    """Unit quaternions x, y, z, w of (n, 3, 3)."""
    from scipy.spatial.transform import Rotation

    return Rotation.from_matrix(m).as_quat()


def unit(v):
    return v / np.linalg.norm(v)


def joint(R, W, a, b):
    """The point that two bones share in every frame, where the mesh was bound, and the axis of a hinge, along which it is not known."""
    A, y = (R[:, a] - R[:, b]).reshape(-1, 3), (W[:, b] - W[:, a]).reshape(-1)
    _, s, V = np.linalg.svd(A, full_matrices=False)
    return np.linalg.lstsq(A, y, rcond=1e-2)[0], V[2]


def frame(a, b):
    """Axes from a direction and a second one that is nearly square to it."""
    a = unit(a)
    b = unit(b - a * (a @ b))
    return np.stack([a, b, np.cross(a, b)], 1)


def about(axis, angle):
    from scipy.spatial.transform import Rotation

    return Rotation.from_rotvec(unit(axis) * angle).as_matrix()


def pose():
    sheet = json.loads((FROM / "standing.json").read_text())
    names = sheet["bones"]
    at = {n: i for i, n in enumerate(names)}
    data = np.frombuffer((FROM / "standing.motion.bin").read_bytes(), "<f2").reshape(-1, len(names) * 2, 4).astype(float)
    R, W = matrices(data[:, 0::2]), data[:, 1::2, :3].copy()
    stand = sheet["motions"]["stand"]
    # There and back, so that the loop closes: he only breathes and sways.
    i = stand["first"] + 20 + np.round(24 * (1 - np.cos(np.arange(FRAMES) / FRAMES * 2 * np.pi))).astype(int)
    r, w = R[i].copy(), W[i].copy()
    smooth = lambda a: nd.gaussian_filter1d(a, 2.0, axis=0, mode="wrap")  # noqa: E731
    w = smooth(w)
    u, _, v = np.linalg.svd(smooth(r))
    r = u @ v
    rng = np.random.default_rng(8)
    for side, e in (("L", -1), ("R", 1)):
        upper, fore, hand = (at[f"{side} {n}"] for n in ("UpperArm", "Forearm", "Hand"))
        shoulder, _ = joint(R, W, at[f"{side} Clavicle"], upper)
        bend, hinge = joint(R, W, upper, fore)
        wrist, _ = joint(R, W, fore, hand)
        knuckle, _ = joint(R, W, hand, at[f"{side} Finger2"])
        # Of the hinge's axis the point that lies between shoulder and wrist is the elbow.
        elbow = bend + hinge * (((shoulder + wrist) / 2 - bend) @ hinge)
        long, short = np.linalg.norm(elbow - shoulder), np.linalg.norm(wrist - elbow)
        fingers = [at[f"{side} Finger{n}"] for n in ("0", "01", "02", "1", "11", "12", "2", "21", "22", "3", "31", "32", "4", "41", "42")]
        kept = r[:, hand].copy(), w[:, hand].copy()
        # Taps: each finger comes down by itself, in bursts, with a pause to read.
        busy = nd.gaussian_filter1d((np.sin(np.arange(FRAMES) / FRAMES * 2 * np.pi * 2 + 0.7) > -0.45).astype(float), 1.5, mode="wrap")
        tap = {k: nd.gaussian_filter1d((rng.random(FRAMES) < 0.22).astype(float), 0.7, mode="wrap") * busy * 1.6 for k in range(1, 5)}
        drift = nd.gaussian_filter1d(rng.normal(0, 1, (FRAMES, 3)), 5, axis=0, mode="wrap") * [0.022, 0.006, 0.012]
        for f in range(FRAMES):
            s = r[f, at[f"{side} Clavicle"]] @ shoulder + w[f, at[f"{side} Clavicle"]]
            goal = np.array([e * WRIST[0], WRIST[1], WRIST[2]]) + drift[f] * busy[f]
            way = goal - s
            far = min(np.linalg.norm(way), (long + short) * 0.995)
            goal = s + unit(way) * far
            along = (long**2 - short**2 + far**2) / (2 * far)
            # The elbow hangs down, a little out and back.
            out = np.array([e * 0.45, -1.0, 0.25])
            out = unit(out - unit(way) * (out @ unit(way)))
            mid = s + unit(way) * along + out * np.sqrt(max(long**2 - along**2, 0))
            axis = np.cross(mid - s, goal - mid)
            rest = np.cross(elbow - shoulder, wrist - elbow)
            turn = frame(mid - s, axis) @ frame(elbow - shoulder, rest).T
            r[f, upper], w[f, upper] = turn, s - turn @ shoulder
            # Fingers ahead and a little in, palms down.
            dip = 0.10 + 0.02 * np.sin(f / FRAMES * 2 * np.pi)
            palm = frame(np.array([-e * 0.22, -dip, -1.0]), np.array([0.0, -1.0, 0.10])) @ frame(knuckle - wrist, np.array([-e * 1.0, 0, 0.12])).T
            # The forearm turns half the way with the hand, as the two bones in it do.
            plain = frame(goal - mid, axis) @ frame(wrist - elbow, rest).T
            twist = plain.T @ palm
            line = unit(wrist - elbow)
            side_ = unit(np.cross(line, [0, 0, 1.0]))
            seen = twist @ side_
            seen = seen - line * (seen @ line)
            angle = np.arctan2(np.cross(side_, seen) @ line, side_ @ seen)
            lower = plain @ about(line, angle * 0.5)
            r[f, fore], w[f, fore] = lower, mid - lower @ elbow
            r[f, hand], w[f, hand] = palm, goal - palm @ wrist
            change = palm @ kept[0][f].T
            for k in fingers:
                old = r[f, k].copy()
                r[f, k] = change @ old
                w[f, k] = change @ (w[f, k] - kept[1][f]) + w[f, hand]
            cross_ = np.cross(unit(palm @ (knuckle - wrist)), [0, 1.0, 0])
            for n in range(1, 5):
                base = at[f"{side} Finger{n}"]
                root, _ = joint(R, W, hand, base)
                p = r[f, hand] @ root + w[f, hand]
                down = about(cross_, -(0.20 * tap[n][f]) + 0.10)
                for k in (base, at[f"{side} Finger{n}1"], at[f"{side} Finger{n}2"]):
                    r[f, k], w[f, k] = down @ r[f, k], down @ (w[f, k] - p) + p
    neck, _ = joint(R, W, at["Spine2"], at["Neck"])
    head, _ = joint(R, W, at["Neck"], at["Head"])
    bones = r.shape[1]
    moved = np.zeros((FRAMES + 1, bones * 2, 4))
    moved[:-1, 0::2], moved[:-1, 1::2, :3] = turns(r.reshape(-1, 3, 3)).reshape(FRAMES, bones, 4), w
    moved[-1] = moved[0]
    told = dict(id="host", tall=sheet["tall"], room=[[-0.6, -0.1, -0.75], [0.6, 2.0, 0.5]], bones=names, motions=dict(type=dict(first=0, frames=FRAMES + 1, rate=RATE)), hair=sheet.get("hair", 2.0),
                neck=(r[0, at["Spine2"]] @ neck + w[0, at["Spine2"]]).round(4).tolist(), head=(r[0, at["Neck"]] @ head + w[0, at["Neck"]]).round(4).tolist(),
                turned=[at["Neck"], at["Head"], at["RUpperlip"], at["LUpperlip"]])  # fmt: skip
    return told, moved


def clothes():
    """A washed olive jacket instead of a red one, jeans a little paler, and the first grey in his brown hair."""
    a = np.asarray(Image.open(FROM / "standing.webp.bin").convert("RGBA"), "f4") / 255
    n = a.shape[1] // 3
    rgb = a[..., :3]
    light = rgb @ [0.3, 0.59, 0.11]
    y, x = np.mgrid[0 : a.shape[0], 0 : a.shape[1]] / np.array([a.shape[0], n]).reshape(2, 1, 1)
    body = x < 1
    # His skin is never as red as that cloth: there red is less than twice the green.
    red = body & (rgb[..., 0] > 1.9 * rgb[..., 1]) & (rgb[..., 0] > 0.12)
    red = (nd.binary_closing(red, iterations=2) | (nd.binary_dilation(red, iterations=2) & (rgb[..., 0] > 1.5 * rgb[..., 1]) & (light < 0.40))) & body
    k = nd.gaussian_filter(red.astype("f4"), 0.8)[..., None]
    fold = np.clip(light / np.median(light[red]), 0.25, 1.9)[..., None]
    rgb = rgb * (1 - k) + np.array([0.335, 0.350, 0.290]) * fold**0.9 * k
    legs = body & (y < 0.47) & ~red & (rgb[..., 2] > rgb[..., 0])
    k = nd.gaussian_filter(legs.astype("f4"), 0.8)[..., None]
    rgb = rgb * (1 - k) + np.clip(rgb * 1.35 + 0.03, 0, 1) * k
    # Grey: in strands, most of it at the temples. Skin is lighter than that hair, or redder.
    rng = np.random.default_rng(3)
    strand = nd.gaussian_filter(rng.normal(size=light.shape), (4, 0.7))
    strand = np.clip(strand / strand.std() * 0.5 + 0.40, 0, 1)
    u = x - 1
    temple = np.clip((np.abs(u - 0.5) - 0.13) / 0.10, 0, 1) * (u < 1)
    hair = (u > 0) & (light < 0.36) & np.where(u < 1, (y < 0.44) & (y < 0.20 + 0.9 * np.abs(u - 0.5)), True)
    much = np.where(hair, strand * np.clip(0.10 + 0.42 * temple + 0.14 * (u >= 1), 0, 0.7), 0)
    much = nd.gaussian_filter(much, 0.6)[..., None]
    rgb = rgb * (1 - much) + np.array([0.52, 0.49, 0.46]) * np.clip(light / 0.20, 0.5, 1.5)[..., None] * much
    # Two days without a razor, on chin, cheeks and upper lip, not on the lips.
    v = y - 0.405
    chin = np.exp(-(((u - 0.5) / 0.17) ** 4)) * np.clip((v + 0.035) / 0.03, 0, 1) * np.clip((0.095 - v) / 0.04, 0, 1)
    mouth = np.exp(-(((u - 0.5) / 0.055) ** 4) - ((v / 0.020) ** 4))
    grain = nd.gaussian_filter(rng.normal(size=light.shape), 0.6)
    beard = chin * (1 - mouth) * np.clip(0.30 + 0.16 * grain / grain.std(), 0, 0.6)
    rgb = rgb * (1 - beard[..., None]) + np.array([0.34, 0.29, 0.26]) * beard[..., None]
    a[..., :3] = np.clip(rgb, 0, 1)
    return Image.fromarray((a * 255 + 0.5).astype("u1"))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    told, moved = pose()
    (OUT / "standing.json").write_text(json.dumps(told, separators=(",", ":")) + "\n")
    (OUT / "standing.motion.bin").write_bytes(moved.astype("<f2").tobytes())
    shutil.copy2(FROM / "standing.glb.bin", OUT / "standing.glb.bin")
    clothes().save(OUT / "standing.webp.bin", "WEBP", quality=90, method=6)
    (OUT / "CREDITS.md").write_text((GAME / "assets/people/lookout/CREDITS.md").read_text())
    print({p.name: p.stat().st_size for p in OUT.iterdir()}, told["neck"], told["head"])

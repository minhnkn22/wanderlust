"""The views of views.json with the drawn road, ground and remaining houses round the pier, without an engine: python3 views.py OUT [SOUTH] [NAME ...]"""
import json, math, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[2]
sys.path[:0] = [str(HERE), str(PLACE / "atum")]
sys.dont_write_bytecode = True
from lie import told, ground_of, road_of
from preview import picture, read, DATA
from tools.landscape import profile, profile_land

out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
south = Path(sys.argv[2]) if len(sys.argv) > 2 else PLACE / "game/data/through/south"
row = next(r for r in json.loads((south / "index.json").read_text())["segments"] if r["id"] == told["stretch"])
r = profile.unpack((south / row["file"]).read_bytes()); land = profile_land.unpack((south / row["land"]).read_bytes())
o = np.array([told["at"][0] - row["base_x"], told["deck"], told["at"][1] - row["base_z"]])
cs, sn = math.cos(told["yaw"]), math.sin(told["yaw"])


def inward(p):
    d = np.asarray(p, float) - o
    return np.stack([d[..., 0] * cs - d[..., 2] * sn, d[..., 1], d[..., 0] * sn + d[..., 2] * cs], -1)


def plain(points, tri, colour, kind=7):
    p = inward(points); tri = np.asarray(tri)
    corner = p[tri].reshape(-1, 3)
    n = np.cross(p[tri[:, 2]] - p[tri[:, 0]], p[tri[:, 1]] - p[tri[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    c = np.concatenate([np.sqrt(np.broadcast_to(colour, (len(corner), 3))) * 255, np.full((len(corner), 1), kind * 32 + 16)], 1)
    return corner, np.repeat(n * 127, 3, 0), c, np.zeros((len(corner), 2)), np.arange(len(corner)).reshape(-1, 3)


road, ground = road_of(r, land), ground_of(r, land)
raw = np.asarray(land["colors"], float); raw = raw / max(1, raw.max())
_, pier = read(DATA / "pier.bin"); _, palms = read(DATA / "palms.bin")
low = ground.p[ground.t].mean(1)[:, 1]
scene = [plain(road.p, road.t, [.07, .07, .072]), plain(ground.p, ground.t[low > 0], np.repeat(raw[ground.t[low > 0]].mean(1) ** 2.2 * .8, 3, 0))]
lots = np.asarray(r["buildings"]).reshape(-1, 6)
for x, z, deep, wide, turn, high in lots:
    q = inward([x, 0, z])
    if abs(q[0]) > 260 or abs(q[2]) > 260 or any(a[0] < q[0] < a[2] and a[1] < q[2] < a[3] for a in told["clear"]): continue
    t = -math.radians(turn); X = np.array([math.cos(t), 0, -math.sin(t)]) * wide / 2; Z = np.array([math.sin(t), 0, math.cos(t)]) * deep / 2
    ring = [np.array([x, 0, z]) + a * X + b * Z for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    ys = [y for y in (ground.at(p[0], p[2]) for p in ring) if math.isfinite(y)]
    if not ys: continue
    box = np.array([p + [0, min(ys) - .3, 0] for p in ring] + [p + [0, max(ys) + high, 0] for p in ring])
    scene.append(plain(box, [[0, 1, 5], [0, 5, 4], [1, 2, 6], [1, 6, 5], [2, 3, 7], [2, 7, 6], [3, 0, 4], [3, 4, 7], [4, 5, 6], [4, 6, 7]], [.5, .47, .41]))
f = told["forecourt"]; strip = []
for u in np.arange(-f["half"], f["half"] + .1, f["step"]):
    v = f["from"]; at = lambda v: road.at(o[0] + u * cs + v * sn, o[2] - u * sn + v * cs)
    while v < f["to"] and math.isfinite(at(v + .05)): v += .05
    strip.append([[u, at(v) - told["deck"], v], [u, 0, f["to"]]])
strip = np.array(strip).reshape(-1, 3)
n = len(strip) // 2; tri = [t for i in range(n - 1) for t in ([2 * i, 2 * i + 2, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 1])]
court = plain(strip, tri, f["colour"]); scene.append((strip[np.array(tri)].reshape(-1, 3),) + court[1:])
for kind, u, v, h in told["palms"]:
    y = ground.at(o[0] + u * cs + v * sn, o[2] - u * sn + v * cs) - told["deck"]
    p, *rest = palms[kind]; wide = h * (1.3 if kind == "date" else 1)
    scene.append((p * [wide, h, wide] + [u, y, v], *rest))
only = sys.argv[3:]
for name, view in json.loads((HERE / "views.json").read_text())["views"].items():
    if only and name not in only: continue
    eye, to = inward(view["eye"]), inward(view["to"])
    use = [pier[k if math.dist(eye, [(a + b) / 2 for a, b in zip(lo, hi)]) < told["near"][k] else k + "_far"] for k, lo, hi in (("landing", (-16, -11, -7), (16, 9, 22)), ("span", (-16, -11, 22), (16, 2, 180)), ("head", (-17, -11, 180), (17, 11, 222)))]
    picture(use + scene, eye, to, view["fov"])[0].save(out / (name + ".png"))
    print(name, view["eye"], view["to"])

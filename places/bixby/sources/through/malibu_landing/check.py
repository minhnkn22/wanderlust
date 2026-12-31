"""Malibu Pier against the road it stands on, without an engine: python3 check.py [SOUTH ...]     SOUTH: folders with index.json and the packets of the southern road
Says what was asked and stops at 1 where something is wrong. The contact here is a second telling of game/story/places/malibu_landing.gd's rules, in Python: tests/malibu_landing.gd asks the engine."""
import json, math, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[2]
sys.path[:0] = [str(HERE), str(PLACE / "atum")]
sys.dont_write_bytecode = True
from lie import Ground, ground_of, road_of
from preview import read
from tools.landscape import profile, profile_land

DATA = PLACE / "game/data/story/malibu_landing"
told = json.loads((DATA / "place.json").read_text())
STEP, RADIUS, HEAD = 0.2, 0.184, 2.0
bad = []


def ask(ok, what):
    print(("  ok   " if ok else "  BAD  ") + what)
    if not ok: bad.append(what)


# The pier itself
sizes = {f.name: f.stat().st_size for f in DATA.iterdir() if f.is_file() and f.suffix in (".bin", ".json")}
park = DATA.parent / "malibu_parking/lot.json"
if park.is_file():
    layout = json.loads(park.read_text())
    ask(layout["stretch"] == told["stretch"] and len(layout["stalls"]) == 86, "86 parking places in the pier frame")
    ask(park.stat().st_size < 1000000, f"{park.stat().st_size} parking bytes in their own parcel")
ask(sum(sizes.values()) < 1_300_000, f"{sum(sizes.values())} bytes to load")
site = json.loads((HERE / "site.json").read_text())
ask(all(told[k] == v for k, v in site.items()), "place.json carries site.json as it is")
_, pier = read(DATA / "pier.bin"); _, palms = read(DATA / "palms.bin")
for name, (p, n, c, _, tri) in {**pier, **palms}.items():
    a, b, d = p[tri[:, 0]].astype(float), p[tri[:, 1]].astype(float), p[tri[:, 2]].astype(float)
    face = np.cross(d - a, b - a); size = np.linalg.norm(face, axis=1)
    kind = c[tri[:, 0], 3] // 32
    turned = np.einsum("ij,ij->i", face, n[tri[:, 0], :3] / 127.0) / np.maximum(size, 1e-12)
    solid = (size > 1e-7) & (kind != 5)
    ask(tri.max() < len(p) and np.isfinite(p).all() and (turned[solid] > 0).mean() > 0.999, f"{name}: {len(tri)} triangles, clockwise by their normals ({(turned[solid] <= 0).sum()} not)")
    ask((c[tri, 3] // 32 == kind[:, None]).all(), f"{name}: one kind of surface to a triangle")
near = sum(len(pier[k][4]) for k in ("landing", "span")) + len(pier["head_far"][4])
ask(near < 45_000, f"{near} triangles in three draws from the wheel abreast of the gate; {sum(len(pier[k][4]) for k in pier if k.endswith('_far'))} from afar")
for d in told["decks"]:
    planks = np.concatenate([pier[k][0][pier[k][2][:, 3] // 32 == 1] for k in ("landing", "span", "head")])
    row = planks[(planks[:, 2] > d[1] + 0.3) & (planks[:, 2] < d[3] - 0.3)]
    ask(np.allclose(row[:, 1], 0, atol=1e-3) and abs(row[:, 0].max() - d[2]) < 0.01 and abs(row[:, 0].min() - d[0]) < 0.01, f"planks from {d[1]} to {d[3]} are as wide as the floor under foot")

cs, sn = math.cos(told["yaw"]), math.sin(told["yaw"])


def stand(south):
    print(south)
    index = json.loads((south / "index.json").read_text())
    home = [r for r in index["segments"] if r["from_m"] <= told["station_m"] < r["to_m"]]
    ask(len(home) == 1 and home[0]["id"] == told["stretch"], f"{told['stretch']} alone has kilometre {told['station_m'] / 1000:.2f}")
    row = home[0]
    ask(min(told["station_m"] - row["from_m"], row["to_m"] - told["station_m"]) > 700, f"no join within {min(told['station_m'] - row['from_m'], row['to_m'] - told['station_m']):.0f} m")
    r = profile.unpack((south / row["file"]).read_bytes()); land = profile_land.unpack((south / row["land"]).read_bytes())
    o = np.array([told["at"][0] - row["base_x"], told["at"][1] - row["base_z"]]); deck = told["deck"]
    out = lambda u, v: (o[0] + u * cs + v * sn, o[1] - u * sn + v * cs)
    road, ground = road_of(r, land), ground_of(r, land)
    # The gate faces the highway.
    ask(math.isfinite(road.at(*out(*told["road"]))), "the pavement is abreast of the gate")
    ask(not any(math.isfinite(road.at(*out(u, v))) for u in np.arange(-17, 17.1, 1) for v in np.arange(-7, 222, 1.5) if abs(u) < 17), "no plank lies over the highway")
    f = told["forecourt"]; edge = {}
    for u in np.arange(-f["half"], f["half"] + 0.01, f["step"]):
        v = f["from"]
        while v < f["to"] and math.isfinite(road.at(*out(u, v + 0.05))): v += 0.05
        edge[round(float(u), 2)] = (v, road.at(*out(u, v)))
    vs = [e[0] for e in edge.values()]; ys = [e[1] - deck for e in edge.values()]
    slopes = [abs(y) / (f["to"] - v) for v, y in zip(vs, ys)]
    ask(max(vs) < f["to"] - 0.3, f"forecourt {f['to'] - max(vs):.1f} to {f['to'] - min(vs):.1f} m deep, highway {min(ys):+.2f} to {max(ys):+.2f} m from the planks, at most {max(slopes) * 100:.0f} %")
    # Ground under the planks: never above them, and every pile reaches it.
    under = [(u, v, ground.at(*out(u, v))) for d in told["decks"] for u in np.linspace(d[0], d[2], 7) for v in np.arange(d[1], d[3] + 0.1, 3)]
    ys = [y for _, _, y in under if math.isfinite(y)]
    ask(len(ys) == len(under) and max(ys) < deck - 0.35, f"ground {min(ys):.1f} to {max(ys):.1f} m under planks at {deck}")
    ask(min(ys) > deck - 11.5, "every pile ends in the ground")
    lots = np.asarray(r["buildings"]).reshape(-1, 6)
    d = lots[:, :2] - o; u, v = d[:, 0] * cs - d[:, 1] * sn, d[:, 0] * sn + d[:, 1] * cs
    inside = [i for i in range(len(lots)) if any(a[0] < u[i] < a[2] and a[1] < v[i] < a[3] for a in told["clear"])]
    print("       surveyed envelopes that give way:", ", ".join(f"{row['id']}_{i} at {u[i]:.0f},{v[i]:.0f}" for i in inside) or "none, the packets come without them")
    # A lot that stays may not stand in the pier.
    clash = []
    for i in range(len(lots)):
        if i in inside or np.hypot(d[i, 0], d[i, 1]) > 300: continue
        t = -math.radians(lots[i, 4]); hx, hz = lots[i, 3] / 2, lots[i, 2] / 2
        for a, b in [(a, b) for a in np.linspace(-1, 1, 9) for b in np.linspace(-1, 1, 9)]:
            x, z = d[i, 0] + a * hx * math.cos(t) + b * hz * math.sin(t), d[i, 1] - a * hx * math.sin(t) + b * hz * math.cos(t)
            p, q = x * cs - z * sn, x * sn + z * cs
            if any(k[0] < p < k[2] and k[1] < q < k[3] for k in told["decks"]): clash.append(i); break
    ask(not clash, f"no other house reaches over the planks {clash}")
    walls = []
    c = told["contact"]
    for x, z, w, l, h in c["boxes"]:
        ring = np.array([[x - w / 2, z - l / 2], [x + w / 2, z - l / 2], [x + w / 2, z + l / 2], [x - w / 2, z + l / 2]])
        walls += [(ring[i], ring[(i + 1) % 4]) for i in range(4)]
    walls += [(np.array(q[:2]), np.array(q[2:4])) for q in c["rails"]]
    for x, z, w, h in c["posts"]: walls += [(np.array([x - w / 2, z]), np.array([x + w / 2, z])), (np.array([x, z - w / 2]), np.array([x, z + w / 2]))]

    def floor(u, v):
        for k in told["decks"]:
            if k[0] <= u <= k[2] and k[1] <= v <= k[3]: return deck
        y = road.at(*out(u, v))
        if math.isfinite(y): return y
        if abs(u) > f["half"] or v > f["to"]: return math.nan
        k = max(-f["half"], min(f["half"] - f["step"], math.floor(u / f["step"]) * f["step"])); t = (u - k) / f["step"]
        (v0, y0), (v1, y1) = edge[round(k, 2)], edge[round(k + f["step"], 2)]
        ve, ye = v0 + (v1 - v0) * t, y0 + (y1 - y0) * t; s = np.clip((v - ve) / (f["to"] - ve), 0, 1)
        half = deck + (ye - deck) * 0.38
        return ye + (half - ye) * s / 0.6 if s < 0.6 else half + (deck - half) * (s - 0.6) / 0.4

    A, B = np.array([a for a, _ in walls]), np.array([b - a for a, b in walls]); long = np.maximum((B ** 2).sum(1), 1e-12)

    def free(u, v):
        p = np.array([u, v]) - A; t = np.clip((p * B).sum(1) / long, 0, 1)
        return ((p - t[:, None] * B) ** 2).sum(1).min() >= RADIUS ** 2

    # On foot from the shoulder to the end of the pier: every 0.25 m that somebody can reach.
    seen = {(0, -48)}; todo = [(0, -48)]; steep = 0.0
    while todo:
        i, j = todo.pop(); y = floor(i / 4, j / 4)
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            k = (i + di, j + dj)
            if k in seen or not -52 <= k[1] <= 900 or abs(k[0]) > 80: continue
            h = floor(k[0] / 4, k[1] / 4)
            if not math.isfinite(h) or abs(h - y) > STEP or not free(k[0] / 4, k[1] / 4): continue
            steep = max(steep, abs(h - y)); seen.add(k); todo.append(k)
    reach = max(j for _, j in seen) / 4
    ask(reach > 220 and any(k[0] < -50 and k[1] > 800 for k in seen) and any(k[0] > 50 and k[1] > 800 for k in seen), f"on foot from the shoulder to {reach} m, both corners of the end, highest step {steep:.3f} m")
    past = [(i / 4, j / 4) for i, j in seen if j / 4 > f["to"] and not any(k[0] < i / 4 < k[2] and k[1] <= j / 4 <= k[3] for k in told["decks"])]
    over = [(u, v) for u, v in past + [(i / 4, j / 4) for i, j in seen] if (v > 22.3 and v < 179.7 and abs(u) > 5.5) or (-7 < v < 22.3 and abs(u) > 15.9) or abs(u) > 16.9 and v > 0 or v > 221.9]
    ask(not past and not over, f"nobody gets past a rail {(past + over)[:6]}")
    ask(all(free(0, v) for v in np.arange(-11, 181, 0.5)), "the middle of the walk is clear")
    gaps = np.diff(sorted(p[0] for p in c["posts"] if abs(p[1] - told["bollards"]["z"]) < 0.01))
    ask(gaps.max() - told["bollards"]["thick"] < 1.7 and gaps.min() - told["bollards"]["thick"] > 2 * RADIUS + 0.5, f"{gaps.max() - told['bollards']['thick']:.2f} m between posts: feet pass, cars do not")
    placed = []
    for kind, a, b, h in told["palms"]:
        x, z = out(a, b); y = ground.at(x, z)
        placed.append(math.isfinite(y) and y > 0.4 and not math.isfinite(road.at(x, z)))
    ask(sum(placed) >= 10, f"{sum(placed)} of {len(placed)} palms have ground beside the highway")


folders = [Path(a) for a in sys.argv[1:]] or [PLACE / "game/data/through/south"]
for south in folders: stand(south)
print("MALIBU LANDING", "FAILED: " + "; ".join(bad) if bad else "OK")
sys.exit(bool(bad))

"""The fort under the bridge's arch, from outside: PYTHONPATH=ENGINE python3 fort.py map OUT [SHELL.tscn]

Its outline and its yard are the map's (OpenStreetMap relation 5504536 "Fort Point", read from map/map.osm), which lie
on the laser's walls within a metre. Heights are the laser's: the ground round it at 4.9 m, the roof at 19.0 m and the
parapet at 19.6 m NAVD88 (grid.py; the survey shows 19 to 20 m all round, 22 m on the earth of the barbette).
Counted and estimated in the two free photographs of views/photos, not measured: three rows of windows on the long
face towards the land, 2.2 m apart, 0.7 by 1.3 m; gun ports on the faces towards the water, three rows 4.9 m apart;
the gate in the middle of the land face; the pale band of granite under the parapet and at the foot; the colour of the
brick. The yard's walls show their three tiers of casemates as dark openings; the light on the roof is an iron tower of 27 ft (I).

Writes OUT/fort.glb.bin (surfaces `brick`, with map coordinates in metres, and `plain`, whose points carry their
colour), OUT/brick.jpg.bin, a picture of 2.1 by 2.1 m of wall made here from nothing but numbers, and OUT/fort.json with
the outline for whoever must not walk through it. All in the town's frame: metres east, up and south of the map's middle.

With SHELL.tscn it also writes the scene that the story mounts (game/story/shells/sf_fort_point.tscn): the place's script on
its root, the fort's outer walls as boxes that nobody sees and nobody walks through, and where a visitor stands to look
(`viewpoint`, at the sea wall east of the fort) and leaves the car (`bay`, where the road turns round before it).
"""
import json, math, sys
import xml.etree.ElementTree as ET
from pathlib import Path

import mapbox_earcut
import numpy as np
from PIL import Image, ImageFilter

from tools.kerbside.mesh import Mesh, plain, write
from tools.streets.town import Plane

MAP, OUT = Path(sys.argv[1]), Path(sys.argv[2])
GROUND, ROOF, TOP = 4.6, 19.0, 19.6
BAND, FOOT, DEEP = 0.8, 0.9, 0.45
COLOURS = {"stone": "#9c958a", "dark": "#15171a", "port": "#0c0c0d", "roof": "#6f6a60", "white": "#d9d6cc", "iron": "#2a2c2e", "door": "#3a2a20", "tile": "#8c4534"}

box = json.loads((MAP / "map.json").read_text())["box"]
plane = Plane((box[0] + box[2]) / 2, (box[1] + box[3]) / 2)
root = ET.parse(MAP / "map.osm").getroot()
node = {n.get("id"): plane.metres(float(n.get("lon")), float(n.get("lat"))) for n in root.iter("node")}
way = {w.get("id"): [node[d.get("ref")] for d in w.findall("nd")] for w in root.iter("way")}


def ring(*ids):
    """The ways joined end to end into one ring, without points that lie on a straight wall, the wall on its left going round."""
    pts = list(way[ids[0]])
    for other in ids[1:]:
        more = way[other]
        if math.dist(pts[-1], more[0]) > math.dist(pts[-1], more[-1]): more = more[::-1]
        pts += more[1:]
    if math.dist(pts[0], pts[-1]) < 0.01: pts = pts[:-1]
    p = np.array(pts)
    keep = []
    for i in range(len(p)):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        turn = abs((b - a)[0] * (c - b)[1] - (b - a)[1] * (c - b)[0]) / max(np.linalg.norm(b - a) * np.linalg.norm(c - b), 1e-9)
        if turn > 0.08: keep.append(i)
    p = p[keep]
    area = 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
    return p if area > 0 else p[::-1]


outer, yard = ring("25319217", "1566841331"), ring("370509217")
mesh = Mesh()
mesh.step = 6.0


def wall(a, b, low, high, out, holes=(), finish="brick", back="dark"):
    """A wall from a to b (x, z) between two heights, with holes (from, to along it, from, to above `low`) that go DEEP into it."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    along = (b - a) / np.linalg.norm(b - a)
    at = lambda u, v, d=0.0: np.array([a[0] + along[0] * u - out[0] * d, low + v, a[1] + along[1] * u - out[1] * d])
    n3 = np.array([out[0], 0.0, out[1]])
    long, tall = float(np.linalg.norm(b - a)), high - low
    columns = {}
    for u0, u1, v0, v1 in holes: columns.setdefault((round(u0, 3), round(u1, 3)), []).append((v0, v1))
    u = 0.0
    for (u0, u1), rows in sorted(columns.items()):
        if u0 > u + 1e-6: mesh.quad(finish, at(u, 0), at(u0, 0), at(u0, tall), at(u, tall), n3, at=(u, low))
        v = 0.0
        for v0, v1 in sorted(rows):
            if v0 > v + 1e-6: mesh.quad(finish, at(u0, v), at(u1, v), at(u1, v0), at(u0, v0), n3, at=(u0, low + v))
            # The hole: its four cheeks and what is seen behind it.
            mesh.quad(finish, at(u0, v0), at(u0, v0, DEEP), at(u0, v1, DEEP), at(u0, v1), np.array([along[0], 0, along[1]]), at=(0, low + v0))
            mesh.quad(finish, at(u1, v0, DEEP), at(u1, v0), at(u1, v1), at(u1, v1, DEEP), -np.array([along[0], 0, along[1]]), at=(0, low + v0))
            mesh.quad("stone", at(u0, v0), at(u1, v0), at(u1, v0, DEEP), at(u0, v0, DEEP), (0, 1, 0))
            mesh.quad(finish, at(u0, v1, DEEP), at(u1, v1, DEEP), at(u1, v1), at(u0, v1), (0, -1, 0), at=(u0, 0))
            mesh.quad(back, at(u0, v0, DEEP), at(u1, v0, DEEP), at(u1, v1, DEEP), at(u0, v1, DEEP), n3)
            v = v1
        if tall > v + 1e-6: mesh.quad(finish, at(u0, v), at(u1, v), at(u1, tall), at(u0, tall), n3, at=(u0, low + v))
        u = u1
    if long > u + 1e-6: mesh.quad(finish, at(u, 0), at(long, 0), at(long, tall), at(u, tall), n3, at=(u, low))


def rows_of(long, apart, wide, tall, sills, margin):
    """Holes in rows, evenly along a wall and as far from its ends as `margin`."""
    count = int((long - 2 * margin) // apart)
    if count < 1: return []
    first = (long - (count - 1) * apart) / 2
    return [(first + i * apart - wide / 2, first + i * apart + wide / 2, s, s + tall) for i in range(count) for s in sills]


# The long face towards the land is the longest wall; the faces towards the water are all the others.
sides = [(outer[i], outer[(i + 1) % len(outer)]) for i in range(len(outer))]
longest = max(range(len(sides)), key=lambda i: np.linalg.norm(sides[i][1] - sides[i][0]))
report = {"walls": [], "windows": 0, "ports": 0}
brick_low, brick_high = GROUND + FOOT, TOP - BAND
for i, (a, b) in enumerate(sides):
    d = (b - a) / np.linalg.norm(b - a)
    out = np.array([d[1], -d[0]])          # the ring runs with the wall on its left, seen from above with z to the south
    long = float(np.linalg.norm(b - a))
    holes, back = [], "port"
    if i == longest:
        back = "dark"
        holes = rows_of(long, 2.2, 0.7, 1.3, (1.3, 5.6, 9.9), 2.5)
        # The gate in its middle takes the place of the windows beside and above it in the lowest row.
        gate = (long / 2 - 1.6, long / 2 + 1.6, -FOOT + 0.3, 3.3)
        holes = [h for h in holes if not (h[2] < 4.0 and h[1] > gate[0] - 0.6 and h[0] < gate[1] + 0.6)]
        report["windows"] = len(holes)
        wall(a + d * gate[0], a + d * gate[1], brick_low + gate[2], brick_low + gate[3], out, [], "door")       # its leaves, set back
        holes.append((gate[0], gate[1], 0.0, gate[3]))
    elif long > 7.0:
        holes = rows_of(long, 4.9, 1.1, 0.8, (1.2, 5.5, 9.8), 2.2)
        report["ports"] += len(holes)
    wall(a, b, brick_low, brick_high, out, holes, back=back)
    wall(a, b, GROUND, brick_low, out, [h for h in holes if h[2] == 0.0 and i == longest and h[1] - h[0] > 3], "stone", "door")
    wall(a, b, brick_high, TOP, out, [], "stone")
    # The parapet's back and top.
    wall(b - out * 0.9, a - out * 0.9, ROOF, TOP, -out, [], "stone")
    mesh.quad("stone", [a[0], TOP, a[1]], [b[0], TOP, b[1]], [b[0] - out[0] * 0.9, TOP, b[1] - out[1] * 0.9], [a[0] - out[0] * 0.9, TOP, a[1] - out[1] * 0.9], (0, 1, 0))
    report["walls"].append(round(long, 1))
for i in range(len(yard)):
    a, b = yard[(i + 1) % len(yard)], yard[i]                     # the other way round: these walls look into the yard
    d = (b - a) / np.linalg.norm(b - a)
    # Three tiers of casemates open into the yard, an arch to each: here as tall dark openings 4.9 m apart (I, from the HAER photographs
    # that were looked at; none is measured).
    long = float(np.linalg.norm(b - a))
    wall(a, b, GROUND, ROOF, np.array([d[1], -d[0]]), rows_of(long, 4.9, 3.2, 3.4, (0.3, 4.9, 9.5), 1.2) if long > 7.0 else [])
# The roof between the two rings.
both = np.vstack([outer, yard])
faces = mapbox_earcut.triangulate_float64(both, np.array([len(outer), len(both)], "u4")).reshape(-1, 3)
mesh.add("roof", np.c_[both[:, 0], np.full(len(both), ROOF), both[:, 1]], np.tile([0.0, 1.0, 0.0], (len(both), 1)), both, faces)
# The light on the roof, over the round stair at the yard's north side: a white iron tower of 1864 (its place is the bump in the yard's ring).
bump = yard[np.argmax([np.linalg.norm(p - yard.mean(0)) * 0 - p[1] for p in yard])]
lx, lz = bump[0] + 1.5, bump[1] - 2.0
# 27 ft to its top (I: the height that lists of lighthouses give for Fort Point Light, recalled and not read again): four iron legs that lean in round a stair's tube, a gallery, a
# watch room of eight sides, the lantern's glass and a dark roof. Shapes I, from the two photographs, where it is a few dots high.
foot = np.array([lx, ROOF, lz])
up = lambda h: foot + [0, h, 0]
mesh.tube("white", [up(0.0), up(5.2)], 0.42, k=8)
for k in range(4):
    c, sn = math.cos(math.pi / 4 + k * math.pi / 2), math.sin(math.pi / 4 + k * math.pi / 2)
    mesh.tube("white", [up(0.0) + [c * 1.9, 0, sn * 1.9], up(5.1) + [c * 1.05, 0, sn * 1.05]], 0.08, k=5)
    for h, r in ((1.8, 1.6), (3.6, 1.3)):
        c2, s2 = math.cos(math.pi / 4 + (k + 1) * math.pi / 2), math.sin(math.pi / 4 + (k + 1) * math.pi / 2)
        mesh.tube("white", [up(h) + [c * r, 0, sn * r], up(h) + [c2 * r, 0, s2 * r]], 0.04, k=4)
mesh.tube("white", [up(5.1), up(5.25)], 1.5, k=8, ends=True)                 # the gallery
ring_ = [up(6.15) + [math.cos(t) * 1.45, 0, math.sin(t) * 1.45] for t in np.linspace(0, math.tau, 9)]
mesh.tube("iron", ring_, 0.03, k=4)                                          # its rail
mesh.tube("white", [up(5.25), up(6.1)], 0.95, k=8, ends=True)                # the watch room
mesh.tube("dark", [up(6.1), up(7.3)], 0.8, k=8)                              # the lantern's glass
mesh.tube("iron", [up(7.3), up(7.45), up(8.05)], [0.98, 0.95, 0.12], k=8, ends=True)
mesh.tube("iron", [up(8.05), up(8.23)], 0.12, k=6, ends=True)

# The small house by the cypresses, left of the fort in both photographs: in the laser 5 by 9 m, its eaves 3 m and its ridge 4.6 m over
# ground of 6.5 m, 20 degrees off north (M, grid.py's highest returns). White walls and a red roof (I, from the photographs).
hx, hz, hy, turn = -153.5, -31.0, 6.5, math.atan2(4.0, 11.0)
along_, across_ = np.array([math.sin(turn), 0.0, math.cos(turn)]), np.array([math.cos(turn), 0.0, -math.sin(turn)])
corner = lambda u, v, y: np.array([hx, hy + y, hz]) + along_ * u * 4.5 + across_ * v * 2.5
for (u0, v0), (u1, v1), out in (((-1, -1), (1, -1), -across_), ((1, 1), (-1, 1), across_), ((1, -1), (1, 1), along_), ((-1, 1), (-1, -1), -along_)):
    mesh.quad("white", corner(u0, v0, -0.4), corner(u1, v1, -0.4), corner(u1, v1, 3.0), corner(u0, v0, 3.0), out)
for side in (-1, 1):
    eave = lambda u: corner(u * 1.06, side * 1.12, 2.9)
    slope = across_ * side * 1.6 + np.array([0.0, 2.5, 0.0])
    mesh.quad("tile", eave(-1), eave(1), corner(1.06, 0, 4.6), corner(-1.06, 0, 4.6), slope / np.linalg.norm(slope))
    mesh.quad("white", corner(side, -1, 3.0), corner(side, 1, 3.0), corner(side, 0, 4.6), corner(side, 0, 4.6), along_ * side)      # the gable

OUT.mkdir(parents=True, exist_ok=True)
merged = plain(mesh.merged(), COLOURS)
size = write(OUT / "fort.glb.bin", {"fort": [(finish, p, n, uv, f, None) for finish, (p, n, uv, f) in merged.items()]})

# Bricks 200 by 65 mm with 10 mm of mortar, ten to the picture's width and twenty-eight courses, each a little off the others' colour.
rng = np.random.default_rng(1861)
W = 512
picture = np.zeros((W, W, 3), float)
mortar, base = np.array([150, 138, 124]) / 255, np.array([126, 78, 60]) / 255
course, brick = W / 28, W / 10
yy, xx = np.mgrid[0:W, 0:W]
row = (yy // course).astype(int)
col = ((xx + (row % 2) * brick / 2) // brick).astype(int) % 10
tone = rng.normal(1.0, 0.11, (28, 10))[row, col][..., None] * (1 + rng.normal(0, 0.035, (W, W, 1)))
warm = rng.normal(0.0, 0.03, (28, 10))[row, col]
picture[:] = base * tone
picture[..., 0] += warm
picture[..., 2] -= warm * 0.6
joint = ((yy % course) < course * 0.14) | (((xx + (row % 2) * brick / 2) % brick) < brick * 0.05)
picture[joint] = mortar * (1 + rng.normal(0, 0.05, (int(joint.sum()), 1)))
Image.fromarray((np.clip(picture, 0, 1) * 255).astype("u1")).filter(ImageFilter.GaussianBlur(0.6)).save(OUT / "brick.jpg.bin", format="JPEG", quality=88)

(OUT / "fort.json").write_text(json.dumps({
    "about": "The fort at Fort Point from outside: sources/stretches/sf_gate/fort.py. Metres east and south of the map's middle, heights NAVD88",
    "file": "fort.glb.bin", "brick": {"picture": "brick.jpg.bin", "metres": 2.1},
    "outline": np.round(outer, 2).tolist(), "yard": np.round(yard, 2).tolist(), "ground": GROUND, "roof": ROOF, "top": TOP,
    "triangles": mesh.triangles(), "bytes": size, **report}, indent=1) + "\n")
print(mesh.triangles(), "triangles,", size, "bytes;", report)

if len(sys.argv) > 3:
    # Metres east and north of the fort's middle, as grid.py has them, and the ground's height there.
    ox, oz = json.loads((MAP / "frame.json").read_text())["place_in_town"]
    spots = {"viewpoint": (45.0, 28.0, 3.6), "bay": (50.0, -22.0, 5.2)}
    subs, nodes = [], []
    for i, (a, b) in enumerate(sides):
        d = (b - a) / np.linalg.norm(b - a)
        mid = (a + b) / 2 + np.array([d[1], -d[0]]) * -0.5
        subs.append(f'[sub_resource type="BoxMesh" id="w{i}"]\nsize = Vector3({np.linalg.norm(b - a):.2f}, {TOP - GROUND:.2f}, 1.0)\n')
        nodes.append(f'[node name="Wall{i}" type="MeshInstance3D" parent="Solids"]\ntransform = Transform3D({d[0]:.5f}, 0, {-d[1]:.5f}, 0, 1, 0, {d[1]:.5f}, 0, {d[0]:.5f}, {mid[0]:.2f}, {(TOP + GROUND) / 2:.2f}, {mid[1]:.2f})\n'
                     f'visible = false\nmesh = SubResource("w{i}")\n')
    marks = [f'[node name="{name}" type="Marker3D" parent="Anchors"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + ox:.2f}, {y:.2f}, {oz - n:.2f})\n' for name, (x, n, y) in spots.items()]
    Path(sys.argv[3]).write_text("\n".join([f'[gd_scene load_steps={len(subs) + 2} format=3]\n', '[ext_resource type="Script" path="res://story/places/sf_fort_point.gd" id="1"]\n', *subs,
                                            '[node name="SfFortPointShell" type="Node3D"]\nscript = ExtResource("1")\n', '[node name="Solids" type="Node3D" parent="."]\n', *nodes,
                                            '[node name="Anchors" type="Node3D" parent="."]\n', *marks]))
    print(sys.argv[3], len(nodes), "walls")

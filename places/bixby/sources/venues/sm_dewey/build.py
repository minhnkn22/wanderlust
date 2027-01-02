"""Bake the light of a drawn room and write what the game reads: room.glb, room.json, light and tint pages, and
the small panoramas that shiny surfaces reflect. ``Seen`` looks at the baked room without any renderer."""
import json
import shutil
import time
from pathlib import Path

import numpy as np
from PIL import Image

ROOMS = {  # box that a reflection is measured against, and where its panorama is taken
    "bedroom": dict(low=(0, 0, 0), high=(3.52, 2.5, 3.23), eye=(1.55, 1.25, 1.3)),
    "bath": dict(low=(-1.6, 0, 0), high=(-0.12, 2.4, 2.75), eye=(-0.62, 1.45, 1.15)),
}
LAMPS = {"lampglass": 5.0, "bathglass": 5.0}


def sky(d):
    """Clear morning, sun low behind the house: blue sky to the north, the sunlit slope across the street, grey road."""
    up, out = d[:, 1:2], -d[:, 2:3]
    high = np.array([0.62, 0.86, 1.30]) * 0.95
    haze = np.array([0.98, 1.10, 1.22]) * 1.15
    t = np.clip(up, 0, 1) ** 0.45
    c = haze * (1 - t) + high * t
    slope = np.array([1.02, 0.92, 0.66]) * 0.82
    c = np.where((up < 0.36) & (out > 0), slope, c)
    ground = np.array([0.62, 0.58, 0.52]) * 0.62
    return np.where(up < 0.0, ground, c).astype("f4")


class Seen:
    """Rays into a drawn scene and its baked pages."""

    def __init__(self, s, made, finishes, maps, tier, sky=sky, sun=(0, 0, 0)):
        from embreex.mesh_construction import TriangleMesh
        from embreex.rtcore_scene import EmbreeScene

        self.F, self.names, self.maps = finishes, list(finishes), {}
        V, N, U, L, T, K, P = [], [], [], [], [], [], []
        o = 0
        for g, m, p, _ in s.walk():
            f = np.asarray(p[3]).reshape(-1, 3)
            baked = s.shaded(m)
            V.append(p[0]), N.append(p[1]), U.append(p[2])
            L.append(made.uv(tier, p) if baked else np.zeros((len(p[0]), 2), "f4"))
            T.append(f + o), K.append(np.full(len(f), self.names.index(m)))
            P.append(np.full(len(f), made.page[g] if baked and g in made.page else -1))
            o += len(p[0])
        self.V, self.N, self.U, self.L = (np.concatenate(a).astype("f4") for a in (V, N, U, L))
        self.T, self.K, self.P = np.concatenate(T).astype("i4"), np.concatenate(K), np.concatenate(P)
        self.scene, self.made, self.tier, self.sky = EmbreeScene(), made, tier, sky
        self.sun = np.array(sun, "f4")
        TriangleMesh(self.scene, self.V, self.T)
        for name, f in finishes.items():
            tint = np.array(s.materials[name][0])
            pic = None
            if f.get("map"):
                pic = np.asarray(Image.open(maps / (f["map"] + ".jpg")).convert("RGB"), "f4") / 255
                pic = np.where(pic > 0.04045, ((pic + 0.055) / 1.055) ** 2.4, pic / 12.92)
            self.maps[name] = (tint, pic, f.get("scale", 1.0))

    def look(self, eye, d, screen=(0.012, 0.022, 0.028)):
        """Linear light of the sky and of the lamps that comes back along unit directions ``d``: two (n, 3) arrays."""
        d = d.astype("f4")
        a, b = np.zeros((len(d), 3), "f4"), np.zeros((len(d), 3), "f4")
        at, through, todo = np.tile(np.asarray(eye, "f4"), (len(d), 1)), np.ones((len(d), 1), "f4"), np.arange(len(d))
        for _ in range(9):
            q = self.scene.run(at[todo], d[todo], output=1)
            miss = q["primID"] < 0
            a[todo[miss]] = self.sky(d[todo[miss]]) * through[todo[miss]]
            tri, u, v, i = q["primID"][~miss], q["u"][~miss][:, None], q["v"][~miss][:, None], todo[~miss]
            far = q["tfar"][~miss][:, None]
            again = []
            for k in np.unique(self.K[tri]):
                on = self.K[tri] == k
                name, f = self.names[k], self.F[self.names[k]]
                j, t = i[on], self.T[tri[on]]
                mix = lambda A: A[t[:, 0]] * (1 - u[on] - v[on]) + A[t[:, 1]] * u[on] + A[t[:, 2]] * v[on]  # noqa: B023
                if f.get("opacity", 1) < 1:
                    at[j] = at[j] + d[j] * (far[on] + 0.0015)
                    through[j] *= 0.97
                    again.append(j)
                    continue
                if f.get("metal", 0) and f["rough"] < 0.05:
                    n = mix(self.N)
                    n /= np.linalg.norm(n, axis=1, keepdims=True)
                    at[j] = at[j] + d[j] * far[on]
                    d[j] = d[j] - 2 * (d[j] * n).sum(1, keepdims=True) * n
                    at[j] += d[j] * 0.002
                    through[j] *= 0.9
                    again.append(j)
                    continue
                tint, pic, scale = self.maps[name]
                if f.get("glow"):
                    b[j] = tint * LAMPS.get(name, 0.0) * through[j]
                    if name == "screen":
                        a[j] = np.array(screen) * through[j]
                    continue
                c = np.tile(tint, (len(j), 1))
                if pic is not None:
                    uv = mix(self.U) / scale
                    h, w = pic.shape[:2]
                    c = c * pic[(uv[:, 1] % 1 * h).astype(int) % h, (uv[:, 0] % 1 * w).astype(int) % w]
                page = self.P[tri[on]][0]
                if page < 0:
                    continue
                r = self.made.read(page, mix(self.L), self.tier)
                a[j] = c * (r[:, :3] * r[:, 3:4] + r[:, 5:6] * self.sun) * through[j]
                b[j] = c * (r[:, :3] * r[:, 4:5]) * through[j]
            todo = np.concatenate(again) if again else np.array([], int)
            if not len(todo):
                break
        return a, b

    def picture(self, eye, f, r, u, fov, size, sky_light, lamp_light):
        w, h = size
        t = np.tan(np.radians(fov) / 2)
        x, y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, 1 - (np.arange(h) + 0.5) / h * 2)
        d = f + r * (x[..., None] * t * w / h) + u * (y[..., None] * t)
        d = (d / np.linalg.norm(d, axis=-1, keepdims=True)).reshape(-1, 3)
        a, b = self.look(eye, d)
        return (a * sky_light + b * lamp_light).reshape(h, w, 3)


def panorama(seen, eye, w=512):
    """Two pictures of all directions, the light of the sky and of the lamps, as roots over ``REACH``."""
    many = 3
    h = w // 2
    out = []
    lon = ((np.arange(w * many) + 0.5) / (w * many) * 2 - 1) * np.pi
    lat = (0.5 - (np.arange(h * many) + 0.5) / (h * many)) * np.pi
    a, b = np.meshgrid(lon, lat)
    d = np.stack([np.sin(a) * np.cos(b), np.sin(b), -np.cos(a) * np.cos(b)], -1).reshape(-1, 3)
    for part in seen.look(eye, d):
        part = part.reshape(h, many, w, many, 3).mean((1, 3))
        out.append((np.sqrt(np.clip(part / REACH, 0, 1)) * 255 + 0.5).astype("u1"))
    return out


REACH = 4.0


def finish(s, finishes, maps, out, draft=False, rooms=ROOMS, sky=sky, own=None, sun=(0, 0, 0), whole=False):
    """``rooms`` are the boxes for reflections, ``own`` names the pictures to copy to ``out`` if it does not get all of them, ``sun`` is
    what the channel of the pools shows for each unit of the sky's light. ``whole`` measures every texel of the page itself
    instead of a finer grid first, which lets a room with many things keep one page."""
    from tools.roomlight import atlas, bake, lightmap

    if not draft:
        bake.GATHER = 384  # large plain walls in soft light show the grain of the usual 128 rays

    clock = time.time()
    out.mkdir(parents=True, exist_ok=True)
    patches, lit, structure = s.patches()
    strips = [dict(item, hue=item["color"]) if "color" in item else item for item in s.spec.get("strips", [])]
    spots = s.spec["spots"]
    # One set of pages is wanted. The baker measures at its finest tier, so both names get the same size.
    more = {} if draft else dict(tiers={"web": atlas.TIERS["web"], "native": atlas.TIERS["web"]})
    if whole and not draft:
        bake.SKETCH, plan = 512, atlas.arrange
        atlas.arrange = lambda charts, tiers, *_: plan(charts, tiers, atlas.AIM, atlas.FLOOR, False)
        draft, more = True, dict(tiers={"web": atlas.TIERS["web"]})
    made, _ = lightmap(patches, lit, structure, s.tones(maps), spots, strips, draft, sky=sky, knee=atlas.KNEE, **more)
    made.save(out, "web")
    s.parts.pop(getattr(s, "BACK", None), None)
    s.write(out / "room.glb", made, "web")
    seen = Seen(s, made, finishes, maps, "web", sky, sun)
    for name, room in rooms.items():
        for kind, picture in zip(("sky", "lamp"), panorama(seen, room["eye"])):
            Image.fromarray(picture).save(out / f"{name}_{kind}.png")
    told = made.public()
    used = {m for _, m, _, _ in s.walk()}
    looks = {}
    for m in sorted(used):
        f = finishes[m]
        looks[m] = {k: v for k, v in dict(
            tint=s.materials[m][0], rough=f["rough"], metal=f.get("metal", 0), map=f.get("map", ""), relief=relief(f, maps),
            scale=f.get("scale", 1.0), relief_scale=f.get("relief_scale", f.get("scale", 1.0)), opacity=f.get("opacity", 1), glow=f.get("glow", 0), baked=bool(s.shaded(m))).items()}  # fmt: skip
        for kind in (looks[m]["map"] and looks[m]["map"] + ".jpg", looks[m]["relief"] and looks[m]["relief"] + "_n.png"):
            if kind and (own is None or kind.split(".")[0] in own):
                shutil.copy2(maps / kind, out / kind)
    data = dict(schema="wanderlust.room/1", hinge=s.spec["hinge"], slats=s.spec["slats"], pages=told["pages"], scales=told["tiers"]["web"]["scales"], finishes=looks, reach=REACH,
                rooms={k: dict(low=v["low"], high=v["high"], eye=v["eye"]) for k, v in rooms.items()})  # fmt: skip
    (out / "room.json").write_text(json.dumps(data, indent=1) + "\n")
    import_settings(out)
    if "shell" in s.spec:
        shell_scene(s.spec["shell"], out.parent / f"{out.name}.tscn")
    print("finished", round(time.time() - clock, 1), "s", {k: v for k, v in told["tiers"]["web"].items()})
    return made, seen


def shell_scene(plan, path):
    """The scene that story/shell.gd mounts: boxes to stand on and to run into, the door, and named places."""
    subs, nodes = [], []
    for group in ("Floors", "Solids", "Overheads"):
        nodes.append(f'[node name="{group}" type="Node3D" parent="."]\n')
        for name, (x0, x1, y0, y1, z0, z1) in plan[group].items():
            size = ", ".join(f"{v:.4g}" for v in (x1 - x0, y1 - y0, z1 - z0))
            at = ", ".join(f"{v:.4g}" for v in ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
            subs.append(f'[sub_resource type="BoxMesh" id="{name}"]\nsize = Vector3({size})\n')
            door = {"Door": "metadata/door = true\n", "FrontDoor": "metadata/door = true\nmetadata/anchor = \"front_door\"\n"}.get(name, "")
            nodes.append(f'[node name="{name}" type="MeshInstance3D" parent="{group}"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {at})\nlayers = 0\nmesh = SubResource("{name}")\n{door}')
    nodes.append('[node name="Anchors" type="Node3D" parent="."]\n')
    for name, at in plan["Anchors"].items():
        c, s = (np.cos(at[3]), np.sin(at[3])) if len(at) > 3 else (1, 0)  # the fourth is a turn about y
        turn = ", ".join(f"{v:.6g}" for v in (c, 0, s, 0, 1, 0, -s, 0, c))
        nodes.append(f'[node name="{name}" type="Marker3D" parent="Anchors"]\ntransform = Transform3D({turn}, {", ".join(f"{v:.4g}" for v in at[:3])})\n')
    head = '[gd_scene format=3]\n\n[ext_resource type="Script" path="res://story/places/sm_dewey.gd" id="script"]\n'
    root = '[node name="SmDewey" type="Node3D"]\nscript = ExtResource("script")\n'
    path.write_text("\n".join([head, *subs, root, *nodes]))


def relief(f, maps):
    name = f.get("relief") or f.get("map", "")
    return name if name and (Path(maps) / f"{name}_n.png").exists() else ""


def import_settings(out):
    """Godot's import files: light pages stay plain numbers, reliefs stay whole, wood and stone go compressed to the card."""
    plain = dict(mode=0, mips="false")
    for path in sorted(out.glob("*.*g")):
        name = path.name
        if name == "room.glb":  # glTF, no materials of its own
            text = '[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\nnodes/root_type=""\nmeshes/ensure_tangents=false\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\nmeshes/light_baking=0\nanimation/import=false\n'
        else:
            how = plain if name.startswith(("light", "tint")) and name.endswith(".png") else dict(mode=0, mips="true")
            if name.endswith(".jpg") and name not in ("screen.jpg", "elephant.jpg", "sprig.jpg"):
                how = dict(mode=2, mips="true")
            text = f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode={how["mode"]}\ncompress/high_quality=false\ncompress/normal_map=2\nmipmaps/generate={how["mips"]}\ndetect_3d/compress_to=0\n'
        (out / f"{name}.import").write_text(text)

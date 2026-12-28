"""Exercise the story staging code on miniature car folders without an import or export."""
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import story_web as web

with TemporaryDirectory() as work:
    src, dst, parts = [Path(work) / name for name in ("src", "game", "parts")]
    (src / "assets/sounds/everyday").mkdir(parents=True)
    (src / "assets/people/players").mkdir(parents=True)
    (src / "project.godot").touch()
    (src / "data").mkdir()
    parked = sorted(web.PARKED)[0]
    cars = [f"assets/cars/{name}" for name in (parked, "other")]
    files = {"body.glb.bin", "far.glb.bin", "plain.glb.bin", "sheet.json"}
    for folder in cars:
        (src / folder).mkdir(parents=True)
        for name in files:
            (src / folder / name).touch()
    (src / "data/journey.json").write_text(json.dumps({"scenes": {"next": {"parcels": ["res://" + c for c in cars]}}}))

    def parcel(*args):
        if any("pictures_pack.gd" in str(a) for a in args):
            return "PACK OK"
        stage, folder, _ = args[-3:]
        initial = {p.name for p in (dst / folder.removeprefix("res://")).glob("*")}
        later = {p.name for p in stage.iterdir()}
        assert initial | later == files and "body.glb.bin" in later
        assert not initial & later, (folder, initial & later)
        return "CAR PARCEL OK " + folder

    with patch.object(web, "run", parcel), patch.dict(web.os.environ, GODOT="unused"), patch.dict(sys.modules, slim=SimpleNamespace(slim=bytes)):
        web.stage_game(src, dst, parts, False)

    # Verify _compress_imports keeps baked lightmaps RAW and compresses other >=1 MB mode=0 textures to BC7.
    import struct
    def _png(w: int, h: int) -> bytes:
        return b"\x89PNG\r\n\x1a\n" + struct.pack(">I4sII", 13, b"IHDR", w, h) + b"\x00" * 16
    dewey = dst / "story/places/sm_dewey"
    dewey.mkdir(parents=True, exist_ok=True)
    dewey_data = dst / "data/story/sm_dewey"
    dewey_data.mkdir(parents=True, exist_ok=True)
    lm1, lm2, lm3 = dewey / "light0.png", dewey / "tint0.png", dewey_data / "shade.png"
    photo, small = dewey / "floor.png", dewey / "tiny.png"
    for p in (lm1, lm2, lm3, photo):
        p.write_bytes(_png(1024, 1024))
    small.write_bytes(_png(128, 128))
    imp_body = "[params]\ncompress/mode=0\ncompress/high_quality=false\ncompress/normal_map=0\ndetect_3d/compress_to=1\n"
    for p in (lm1, lm2, lm3, photo, small):
        p.with_name(p.name + ".import").write_text(imp_body)
    web._compress_imports(dst, "raw")
    assert "compress/mode=0" in photo.with_name(photo.name + ".import").read_text()
    web._compress_imports(dst, "s3tc")
    assert "compress/mode=0" in photo.with_name(photo.name + ".import").read_text(), "No S3TC on story textures"
    web._compress_imports(dst, "bptc")
    photo_imp = photo.with_name(photo.name + ".import").read_text()
    assert "compress/mode=2" in photo_imp and "compress/high_quality=true" in photo_imp and "compress/normal_map=2" in photo_imp
    assert "compress/mode=0" in small.with_name(small.name + ".import").read_text()
    for lm in (lm1, lm2, lm3):
        assert "compress/mode=0" in lm.with_name(lm.name + ".import").read_text(), f"Baked lightmap must stay RAW: {lm.name}"

# Verify Step A staging: everyday clips split, unchosen player pm parcelled, sm_bubueys fully parcelled,
# sm_plants parcelled, sm_houses & sm_street split at DEWEY_MID, non-Dewey parked cars parcelled, sm_homes untouched.
with TemporaryDirectory() as work2:
    import struct
    src2, dst2, parts2 = [Path(work2) / n for n in ("src", "game", "parts")]
    src2.mkdir(parents=True)
    (src2 / "project.godot").touch()
    (src2 / "data/story/sm_streets").mkdir(parents=True)
    (src2 / "data/story/sm_streets/ways.json").write_text(json.dumps({
        "": [[438.0, 1225.0], [438.0, 1180.0], [100.0, 800.0], [0.0, 500.0]],
        "_olympic": [[-2000.0, 0.0]],
    }))
    # Everyday sound bank with 2 clips
    snd = src2 / "assets/sounds/everyday"
    snd.mkdir(parents=True)
    (snd / "sounds.bin").write_bytes(b"AAAABBBBBB")
    (snd / "sounds.json").write_text(json.dumps({
        "name": "everyday", "credits": {},
        "clips": {
            "wind": [{"at": 0, "bytes": 4, "rate": 24000, "stereo": False, "loop": True, "frames": 10, "peak": 0.1}],
            "step_wood": [{"at": 4, "bytes": 6, "rate": 24000, "stereo": False, "loop": False, "frames": 12, "peak": 0.1}],
        },
    }))
    # Players pf & pm
    for who in ("pf", "pm"):
        pdir = src2 / "assets/people/players" / who
        pdir.mkdir(parents=True)
        (pdir / "player.json").write_text('{"version":1}')
        (pdir / "rig.glb.bin").write_bytes(b"RIG" + who.encode())
    # Bubuey's room_light + leftover ground/mural/wall/tiles/place.json
    bdir = src2 / "data/story/sm_bubueys"
    (bdir / "room_light").mkdir(parents=True)
    (bdir / "room_light/light0.png").write_bytes(b"LM")
    (bdir / "room_light/tint0.png").write_bytes(b"TM")
    (bdir / "room.glb").write_bytes(b"RGLB")
    (bdir / "yard.glb").write_bytes(b"YGLB")
    for fn in ("ground.jpg", "mural.png", "wall.jpg", "tiles.png", "place.json", "room.json", "yard.json", "menu.json"):
        (bdir / fn).write_bytes(b"DATA_" + fn.encode())
        if fn.endswith((".jpg", ".png")):
            (bdir / (fn + ".import")).write_text("[params]\ncompress/mode=0\n")
    # sm_plants
    pldir = src2 / "data/story/sm_plants"
    pldir.mkdir(parents=True)
    (pldir / "planting.json").write_text('{"version":1}')
    (pldir / "trees.bin").write_bytes(b"TREES")
    # sm_homes (MUST remain untouched in dst2)
    hmdir = src2 / "data/story/sm_homes"
    hmdir.mkdir(parents=True)
    (hmdir / "homes.json").write_text('{"version":1}')
    (hmdir / "homes.glb.bin").write_bytes(b"HOMES_UNTOUCHED")
    # sm_houses: 1 near section (<200m) and 1 far section (>=200m)
    hsdir = src2 / "data/story/sm_houses"
    hsdir.mkdir(parents=True)
    (hsdir / "styles.json").write_text('{"kinds":{"wall":{}},"palettes":{"p":{}}}')
    (hsdir / "index.json").write_text(json.dumps({
        "version": 1, "fields": 20, "kinds": ["wall"], "palettes": ["p"], "boxes": 2, "houses": {},
        "sections": [
            {"id": "h_near", "strips": [0, 1], "blocks": [1, 0], "flats": [0, 1], "low": [430.0, 0.0, 1220.0], "high": [450.0, 5.0, 1230.0]},
            {"id": "h_far",  "strips": [1, 2], "blocks": [3, 0], "flats": [1, 2], "low": [0.0, 0.0, 0.0], "high": [20.0, 5.0, 20.0]},
        ],
    }))
    (hsdir / "records.bin").write_bytes(struct.pack("<60f", *[float(i) for i in range(60)]))
    (hsdir / "roofs.bin").write_bytes(struct.pack("<12f", *[float(i) for i in range(12)]))
    (hsdir / "boxes.bin").write_bytes(struct.pack("<12f", 435.0, 1220.0, 440.0, 1225.0, 5.0, 0.0, 10.0, 10.0, 20.0, 20.0, 5.0, 0.0))
    # sm_street: 1 near mesh + 1 far mesh GLB, plus street.json and block.json
    stdir = src2 / "data/story/sm_street"
    stdir.mkdir(parents=True)
    # Build minimal valid plain GLB with 2 meshes (1 near Dewey, 1 far)
    blob = bytearray()
    def _add_bv(data: bytes):
        off = len(blob)
        blob.extend(data)
        while len(blob) % 4: blob.append(0)
        return {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
    bvs, accs, meshes, nodes = [], [], [], []
    for idx_m, (nm, x0, z0) in enumerate([("t_near", 440.0, 1220.0), ("t_far", 10.0, 10.0)]):
        pos = struct.pack("<9f", x0, 0.0, z0, x0 + 1.0, 0.0, z0, x0, 1.0, z0)
        ind = struct.pack("<3I", 0, 1, 2)
        bv_p = len(bvs); bvs.append(_add_bv(pos))
        bv_i = len(bvs); bvs.append(_add_bv(ind))
        ac_p = len(accs); accs.append({"bufferView": bv_p, "componentType": 5126, "count": 3, "type": "VEC3", "min": [x0, 0.0, z0], "max": [x0 + 1.0, 1.0, z0]})
        ac_i = len(accs); accs.append({"bufferView": bv_i, "componentType": 5125, "count": 3, "type": "SCALAR"})
        meshes.append({"name": nm, "primitives": [{"attributes": {"POSITION": ac_p}, "indices": ac_i, "material": 0, "mode": 4}]})
        nodes.append({"name": nm, "mesh": idx_m})
    gltf = {"asset": {"version": "2.0"}, "scenes": [{"nodes": [0, 1]}], "nodes": nodes, "meshes": meshes, "materials": [{"name": "paint"}], "accessors": accs, "bufferViews": bvs, "buffers": [{"byteLength": len(blob)}]}
    jbytes = json.dumps(gltf, separators=(",", ":")).encode()
    jbytes += b" " * (-len(jbytes) % 4)
    (stdir / "street.glb.bin").write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(jbytes) + len(blob), len(jbytes), b"JSON") + jbytes + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
    (stdir / "street.json").write_text(json.dumps({
        "version": 1, "tile": 64,
        "posts": [[440.0, 1220.0, 0.3], [10.0, 10.0, 0.3]],
        "walls": [[440.0, 1220.0, 442.0, 1220.0, 2.0, 0.0], [10.0, 10.0, 12.0, 10.0, 2.0, 0.0]],
        "lamps": [[440.0, 5.0, 1220.0], [10.0, 5.0, 10.0]],
        "boxes": [], "triangles": 2,
    }))
    (stdir / "block.json").write_text(json.dumps({
        "cars": [{"at": [10.0, 10.0], "yaw": 0.0, "car": "vw_t1", "paint": "#fff"}],
        "signals": [{"id": "s1", "at": [10.0, 10.0], "to": [1.0, 0.0], "arm": 4.0, "lamp": 3.0, "group": 1}],
        "walls": [[440.0, 1220.0, 442.0, 1220.0, 1.0], [10.0, 10.0, 12.0, 10.0, 1.0]],
    }))
    # Dewey block parked cars (volvo_s90) vs far-only parked cars (vw_t1, defender_110)
    (src2 / "data/story/sm_dewey").mkdir(parents=True)
    (src2 / "data/story/sm_dewey/block.json").write_text(json.dumps({"cars": [{"car": "volvo_s90"}]}))
    for cname in ("volvo_s90", "vw_t1", "defender_110"):
        cdir = src2 / "assets/cars" / cname
        cdir.mkdir(parents=True)
        for fn in ("far.glb.bin", "plain.glb.bin", "sheet.json"):
            (cdir / fn).write_bytes(b"CAR_" + cname.encode())
    (src2 / "data/journey.json").write_text(json.dumps({"scenes": {}}))

    packed_parcels = {}
    def fake_run(*args, **kw):
        if any("parcel.gd" in str(a) for a in args):
            stage, mount, out_pck = Path(args[-3]), str(args[-2]), Path(args[-1])
            packed_parcels[out_pck.resolve().relative_to(parts2.resolve()).as_posix()] = (mount, sorted(p.relative_to(stage).as_posix() for p in stage.rglob("*") if p.is_file()))
            out_pck.parent.mkdir(parents=True, exist_ok=True)
            out_pck.write_bytes(b"PCK")
        return "OK"

    with patch.object(web, "run", fake_run), patch.dict(web.os.environ, GODOT="unused"), patch.dict(sys.modules, slim=SimpleNamespace(slim=bytes)):
        web.stage_game(src2, dst2, parts2, False, texture_format="raw")

    # 1. Everyday sounds split into per-clip parts
    assert not (dst2 / "assets/sounds/everyday/sounds.bin").exists(), "sounds.bin must leave index.pck"
    assert (dst2 / "assets/sounds/everyday/sounds.json").is_file(), "sounds.json stays in index.pck"
    assert (parts2 / "assets/sounds/everyday/clips/wind_0.bin").read_bytes() == b"AAAA"
    assert (parts2 / "assets/sounds/everyday/clips/step_wood_0.bin").read_bytes() == b"BBBBBB"

    # 2. Unchosen traveller pm deferred; pf stays
    assert (dst2 / "assets/people/players/pf/player.json").is_file()
    assert not (dst2 / "assets/people/players/pm").exists(), "unchosen traveller pm must leave index.pck"
    assert "assets/people/players/pm.pck" in packed_parcels
    assert packed_parcels["assets/people/players/pm.pck"][0] == "res://assets/people/players/pm"

    # 3. Bubuey's completely removed from index.pck and packed into room_light.pck
    assert not (dst2 / "data/story/sm_bubueys").exists(), "all sm_bubueys data must leave index.pck"
    assert "data/story/sm_bubueys/room_light.pck" in packed_parcels
    bub_files = packed_parcels["data/story/sm_bubueys/room_light.pck"][1]
    for expect in ("ground.jpg", "mural.png", "wall.jpg", "tiles.png", "place.json", "room_light/light0.png"):
        assert expect in bub_files, f"missing {expect} in bubueys parcel: {bub_files}"

    # 4. sm_plants deferred
    assert not (dst2 / "data/story/sm_plants").exists(), "sm_plants must leave index.pck"
    assert "data/story/sm_plants.pck" in packed_parcels

    # 5. sm_homes untouched
    assert (dst2 / "data/story/sm_homes/homes.glb.bin").read_bytes() == b"HOMES_UNTOUCHED"

    # 6. sm_houses & sm_street split at DEWEY_MID, _mid added to ways.json
    near_hidx = json.loads((dst2 / "data/story/sm_houses/index.json").read_text())
    assert [s["id"] for s in near_hidx["sections"]] == ["h_near"], near_hidx["sections"]
    assert near_hidx["boxes"] == 1
    assert "data/story/sm_houses_mid.pck" in packed_parcels
    near_st = json.loads((dst2 / "data/story/sm_street/street.json").read_text())
    assert len(near_st["posts"]) == 1 and len(near_st["walls"]) == 1 and len(near_st["lamps"]) == 1
    near_blk = json.loads((dst2 / "data/story/sm_street/block.json").read_text())
    assert len(near_blk["cars"]) == 0 and len(near_blk["signals"]) == 0 and len(near_blk["walls"]) == 1
    assert "data/story/sm_street_mid.pck" in packed_parcels
    ways_out = json.loads((dst2 / "data/story/sm_streets/ways.json").read_text())
    assert "" in ways_out and "_mid" in ways_out and len(ways_out[""]) == 4 and len(ways_out["_mid"]) == 2

    # 7. Far-only parked cars moved to parts/assets/cars/sm_parked.pck at their OWN disjoint path (no overlap with defender_110.pck)
    assert (dst2 / "assets/cars/volvo_s90/far.glb.bin").is_file()
    assert not (dst2 / "assets/cars/vw_t1").exists(), "far parked car vw_t1 must leave index.pck"
    assert "assets/cars/sm_parked.pck" in packed_parcels
    sm_mount, sm_files = packed_parcels["assets/cars/sm_parked.pck"]
    assert sm_mount == "res://assets/cars/sm_parked", f"P1 b: sm_parked must mount at disjoint res://assets/cars/sm_parked (got {sm_mount})"
    assert "ready" in sm_files and "vw_t1/far.glb.bin" in sm_files and "defender_110/sheet.json" in sm_files, sm_files
    sm_full_paths = {f"{sm_mount}/{f}" for f in sm_files}
    def_full_paths = {f"res://assets/cars/defender_110/{f}" for f in ("body.glb.bin", "far.glb.bin", "plain.glb.bin", "sheet.json")}
    assert not (sm_full_paths & def_full_paths), f"P1 b: overlapping pack paths: {sm_full_paths & def_full_paths}"

    print("STORY PARCELS OK")

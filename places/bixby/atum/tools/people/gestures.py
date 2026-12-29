"""Cuts the arms out of recorded or fitted clips, for addons/anka_world/gestures/limbs.gd: what an arm does over whatever the rest of the body does.

    python3 tools/people/gestures.py CLIPS assets/people/players pf pm

CLIPS holds NAME.json by the bake: {"waves", "turns", "clips": [{"name", "duration", "tracks": [{"name": "BONE.quaternion", "times", "values"}]}]}.
Out comes players/NAME/gestures.bin: the length of a JSON head in four bytes, the head, and turns as four signed 16-bit numbers each, row by row,
column by column, bone by bone. A row is a height of the wind or the only one, a column is a place of the wheel or a moment."""
import json
import math
import struct
import sys
from pathlib import Path

LEFT, RIGHT = "L", "R"
# Name here, name in the bake, whose arm, how many columns, and whether its rows are the heights of the wind.
WANTED = [("lift", "DriveRaise", LEFT, 13, False), ("sill", "DriveSill", LEFT, 13, False), ("wind", "DriveOut", LEFT, 0, True),
          ("sip", "TakeCup", RIGHT, 2, False), ("eat", "TakeMeal", RIGHT, 2, False),
          ("sip_scaled", "TakeCupScaled", RIGHT, 2, False), ("eat_scaled", "TakeMealScaled", RIGHT, 2, False)]


def arm(names, side):
    """The upper arm and all that hangs on it."""
    parts = ["UpperArm", "Forearm", "Hand"] + ["Finger" + str(f) + n for f in range(5) for n in ("", "1", "2")]
    out = ["Bip01_%s_%s" % (side, p) for p in parts]
    assert all(n in names for n in out), sorted(set(out) - set(names))
    return out


def at(track, t):
    times, values = track["times"], track["values"]
    i = 0
    while i + 2 < len(times) and times[i + 1] <= t:
        i += 1
    if len(times) == 1:
        return values[:4]
    f = min(1.0, max(0.0, (t - times[i]) / (times[i + 1] - times[i])))
    a, b = values[i * 4:i * 4 + 4], values[i * 4 + 4:i * 4 + 8]
    if sum(x * y for x, y in zip(a, b)) < 0:
        b = [-x for x in b]
    q = [x + (y - x) * f for x, y in zip(a, b)]
    long = math.sqrt(sum(x * x for x in q))
    return [x / long for x in q]


def cut(source):
    clips = {c["name"]: c for c in source["clips"]}
    bones, rows, data = [], {}, bytearray()
    for name, of, side, columns, wind in WANTED:
        if of not in clips:
            continue
        clip = clips[of]
        tracks = {t["name"].rsplit(".", 1)[0]: t for t in clip["tracks"] if t["name"].endswith(".quaternion")}
        own = arm(tracks, side)
        for bone in own:
            if bone not in bones:
                bones.append(bone)
        high = source["waves"] if wind else 1
        wide = source["turns"] if wind else columns
        rows[name] = {"bones": [bones.index(b) for b in own], "rows": high, "columns": wide, "at": len(data)}
        if side == RIGHT:
            # Prop centre and rotation relative to the palm, metres then xyzw.
            grip = clip["grip"]
            assert len(grip) == 7 and all(math.isfinite(x) for x in grip)
            assert abs(sum(x*x for x in grip[3:]) - 1) < 1e-4
            rows[name]["grip"] = [round(x, 7) for x in grip]
        for i in range(high * wide):
            t = clip["duration"] * i / (high * wide - 1)
            for bone in own:
                data += struct.pack("<4h", *(round(x * 32767) for x in at(tracks[bone], t)))
    head = json.dumps({"version": 1, "bones": bones, "clips": rows}, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    return struct.pack("<I", len(head)) + head + bytes(data)


if __name__ == "__main__":
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    for who in sys.argv[3:]:
        made = cut(json.loads((folder / (who + ".json")).read_text()))
        (out / who / "gestures.bin").write_bytes(made)
        print(who, len(made), "bytes")

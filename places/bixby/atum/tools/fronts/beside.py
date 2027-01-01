"""What stands out beside and over each strip of a town's fronts, so that a wall far off can be given the shadow of its neighbour.

    python3 -m tools.fronts.beside STYLES.json FOLDER OUT [OVER.json]

A cell of a front knows what stands out of itself and nothing of the cell next door. Past `shade` metres cells throw no shadow of their own either, so the piers of a school lay on its
bays like paint. This reads the records that bake.py wrote (FOLDER with index.json and records.bin) and the kinds they were made with (STYLES, a dictionary with `kinds`, or any file that
has one under `how.walls`), and says for each strip how far its neighbours to the left, to the right and over it stand out before it. OVER lays more `kinds` on top of those, under
`over.walls`. Nothing but the standard library is needed.

OUT: b"ATBS", then as little endian numbers the count of all records and that of the strips named here, then the index of each (uint32) and its word (uint16).
A word holds left and right in steps of STEP, and the one over it as a place in OVER_IT. fronts.gd `beside` takes the file."""
import array, collections, json, math, struct, sys
from pathlib import Path

FIELDS, STEP, OVER_IT = 20, 0.06, (0.0, 0.08, 0.15, 0.25, 0.4, 0.6, 0.8, 1.1)


def word(left, right, over):
    side = lambda v: min(max(round(v / STEP), 0), 15)
    return side(left) | side(right) << 4 | min(range(8), key=lambda i: abs(OVER_IT[i] - over)) << 8


def words(records, sections, kinds):
    """{number of a strip: word} for all that have something beside or over them. `kinds`: a list of dictionaries in the order of the records."""
    planes, out = collections.defaultdict(list), {}
    for row in sections:
        for i in range(int(row["strips"][0]), int(row["strips"][0] + row["strips"][1])):
            r = records[i * FIELDS:(i + 1) * FIELDS]
            kind = kinds[int(r[12])]
            turn, off = math.atan2(r[10], r[2]), r[3] * r[2] + r[11] * r[10]
            u = r[3] * r[0] + r[11] * r[8]
            planes[round(turn / 0.02) % 314, round(off / 0.4)].append((i, u, u + r[16], r[7], r[7] + r[14] * r[17], kind))
    for (turn, off), rows in planes.items():
        # Somebody in the next slice of the same wall counts as well.
        near = rows + planes.get((turn, off + 1), []) + planes.get((turn, off - 1), [])
        ends, starts, feet = collections.defaultdict(list), collections.defaultdict(list), collections.defaultdict(list)
        for one in near:
            ends[round(one[2] / 0.5)].append(one)
            starts[round(one[1] / 0.5)].append(one)
            feet[round(one[3] / 0.5)].append(one)
        about = lambda book, at: (one for k in (-1, 0, 1) for one in book.get(round(at / 0.5) + k, ()))
        for i, a, b, low, high, kind in rows:
            own = kind.get("proud", 0.0)
            tall = lambda one: min(one[4], high) - max(one[3], low) > 0.5 * (high - low)
            left = max((one[5].get("proud", 0.0) for one in about(ends, a) if abs(one[2] - a) < 0.3 and tall(one)), default=0.0) - own
            right = max((one[5].get("proud", 0.0) for one in about(starts, b) if abs(one[1] - b) < 0.3 and tall(one)), default=0.0) - own
            over = 0.0
            for one in about(feet, high):
                if abs(one[3] - high) > 0.3 or min(one[2], b) - max(one[1], a) < 0.5 * (b - a): continue
                k, short = one[5], one[4] - one[3] < 1.2
                over = max(over, k.get("proud", 0.0), k.get("out", 0.0), k.get("band_out", 0.03) if k.get("band", 0.0) else 0.0,
                    k.get("cornice_out", 0.45) * 0.75 if short and k.get("cornice", 0.0) else 0.0, k.get("cope_out", 0.12) if short and k.get("cope", 0.0) else 0.0)
            said = word(left, right, over - own)
            if said: out[i] = said
    return out


def write(path, count, said):
    rows = sorted(said)
    Path(path).write_bytes(b"ATBS" + struct.pack("<II", count, len(rows)) + struct.pack(f"<{len(rows)}I", *rows) + struct.pack(f"<{len(rows)}H", *(said[i] for i in rows)))


def main(styles, folder, out, over=None):
    book, folder = json.loads(Path(styles).read_text()), Path(folder)
    book = book.get("how", {}).get("walls", book)
    index, records = json.loads((folder / "index.json").read_text()), array.array("f", (folder / "records.bin").read_bytes())
    kinds = {k: dict(v) for k, v in book["kinds"].items()}
    for k, v in (json.loads(Path(over).read_text())["over"]["walls"].get("kinds", {}) if over else {}).items(): kinds[k].update(v)
    said = words(records, index["sections"], [kinds[k] for k in index["kinds"]])
    write(out, len(records) // FIELDS, said)
    print(f"{len(said)} of {len(records) // FIELDS} strips have something beside or over them")
    return said, index


if __name__ == "__main__": main(*sys.argv[1:])

"""Bake mapped at-grade town side streets in the registered highway frame.
Run from geodata with Node and the dependencies listed in requirements.txt."""

from pathlib import Path
from collections import Counter
import math, subprocess, json, bisect, argparse
import numpy as np
import shapely as sh
from shapely.geometry import Point, LineString
from get import get

data = Path("../src/data")


def read(p):
    return json.loads(p.read_text())


spans = read(data / "roadbook.json")["spans"]
names = {
    n
    for v in read(Path("../src/builder/roadFronts.json"))["streets"].values()
    for n in v
}
# Include all slope changes in registration and only then remove the offset
# for the in-game vertex. Distances in a save remain in the raw route frame.
code = """
import {registeredRoute} from '../lab/registeredRoute.mjs'
import {registrationAt} from '../src/routePosition.js'
import meta from '../src/data/registration.json' with {type:'json'}
console.log(JSON.stringify(registeredRoute().map(([x,z,s,lat,lon])=>{
 const [dx,dz]=registrationAt(meta.offsets,s)
 return [s,x-dx,z-dz,lat,lon]
})))
"""
route = np.array(
    json.loads(subprocess.check_output(["node", "--input-type=module", "-e", code]))
)
station = route[:, 0]
r = 2**26
mx = (route[:, 4] + 180) * r / 360
mz = (1 - np.arcsinh(np.tan(np.deg2rad(route[:, 3]))) / np.pi) * r / 2
coord = np.stack([mx, mz], axis=-1)


def point(s, coords=coord):
    return np.array([np.interp(s, station, c) for c in coords.T])


def world(s):
    return point(s, route[:, 1:3])


def unit(a):
    return a / max(1.0e-10, np.linalg.norm(a))


def at(s):
    return spans[bisect.bisect_right(spans, [s + 1.0e-4]) - 1]


def merc_scale(z):
    return 40075017 / math.cosh(math.pi * (1 - 2 * z / r)) / r


def selection():
    cells = set()
    for row, b in zip(spans, spans[1:]):
        if row[1] == "motorway" or row[3] not in names:
            continue
        for s in range(row[0], b[0] + 40, 40):
            u, v = point(s)
            for i in (-110, 110):
                for j in (-110, 110):
                    cells.add((int((u + i) // 4096), int((v + j) // 4096)))
    return sorted(cells)


def lines(layer, i, j):
    for f in layer.get("features", []):
        attrs = f["properties"]
        if attrs.get("class") not in widths:
            continue
        for g in sh.get_parts(sh.geometry.shape(f["geometry"])):
            if g.geom_type == "LineString" and g.length:
                yield LineString(np.array(g.coords) + [i * 4096, j * 4096]), attrs


widths = {
    "minor": 8.4,
    "tertiary": 10.4,
    "secondary": 12.6,
    "primary": 14.4,
    "trunk": 15.2,
}


def parse(i, j):
    source = get(i, j)
    labels = []
    metadata = []
    for line, attr in lines(source.get("transportation_name", {}), i, j):
        name = attr.get("name_en") or attr.get("name")
        if name:
            labels.append(line)
            metadata.append(name)
    labels_index = sh.STRtree(labels)
    net = []
    for g, attrs in lines(source.get("transportation", {}), i, j):
        if (
            attrs.get("brunnel")
            or attrs.get("ramp")
            or attrs.get("layer", 0)
            or attrs.get("access") in ("no", "private")
        ):
            continue
        mid = g.interpolate(0.5, normalized=True)
        label = labels_index.nearest(mid)
        if label is None or labels[label].distance(mid) > 4:
            continue
        net.append((g, metadata[label], attrs["class"], attrs.get("oneway", 0)))
    return net, labels, metadata


def bake_net(tiles):
    records = []
    labels = []
    tags = []
    for i, j in tiles:
        roads, ls, ts = parse(i, j)
        records.extend(roads)
        labels.extend(ls)
        tags.extend(ts)
    return records, sh.STRtree(labels), tags


def extract(net, labels, metadata):
    roads = sh.STRtree([g[0] for g in net])
    guide = sh.STRtree([LineString(x) for x in zip(coord, coord[1:])])
    # A named junction must touch the corresponding mapped main road.
    # Reject most flyovers using layer, bridge, tunnel and ramp attributes.
    candidates = []
    for main, street, _, _ in net:
        if street not in names:
            continue
        for k in roads.query(main, predicate="dwithin", distance=1.5):
            side, name, kind, divided = net[k]
            if name == street:
                continue
            contact = main.intersection(side)
            if contact.is_empty:
                q = sh.shortest_line(side, main).coords[0]
                contact = Point(q)
            for pt in sh.get_parts(contact):
                if pt.geom_type != "Point":
                    continue
                d = side.project(pt)
                # Many same-grade streets are dissolved into straight lines
                # through a junction. Requiring an endpoint here loses real
                # crossings e.g. Chestnut at North H in downtown Lompoc.
                idx = guide.nearest(pt)
                edge = guide.geometries[idx]
                scale = merc_scale(pt.y)
                if edge.distance(pt) * scale > 24:
                    continue
                t = edge.project(pt, normalized=True)
                s = station[idx] * (1 - t) + station[idx + 1] * t
                if at(s)[1] == "motorway" or at(s)[3] not in names:
                    continue
                if street not in [at(s + u)[3] for u in (-40, 0, 40)]:
                    continue
                for end in [0, side.length]:
                    run = (end - d) * scale
                    if abs(run) < 22:
                        continue
                    hit = side.interpolate(
                        d + math.copysign(min(abs(run), 22) / scale, run)
                    )
                    ray = unit(np.array(hit.coords[0]) - pt.coords[0])
                    # Label geometries merge and simplify separately from ordinary roads.
                    # Sample beyond a typical lane split and compare two positions.
                    along = side.interpolate(
                        d + math.copysign(min(abs(run), 39) / scale, run)
                    )
                    names_here = sorted(
                        (
                            labels.geometries[j].distance(hit)
                            + labels.geometries[j].distance(along),
                            metadata[j],
                        )
                        for j in labels.query(hit, predicate="dwithin", distance=5)
                    )
                    if not names_here or names_here[0][0] > 10:
                        continue
                    local_name = names_here[0][1]
                    candidates.append(
                        (
                            float(s),
                            local_name,
                            street,
                            ray,
                            abs(run),
                            kind,
                            divided,
                            np.array(pt.coords[0]),
                        )
                    )
    return candidates


def collect(cluster):
    # Snap a right-angle turn to the actual route vertex, regardless of
    # which of the split carriageway centre lines was tagged by the router.
    positions = [c[0] for c in cluster]
    s = float((min(positions) + max(positions)) / 2)
    for k in station[(station > s - 18) & (station < s + 18)]:
        center = point(k)
        if np.dot(unit(point(k - 24) - center), unit(point(k + 24) - center)) > -0.47:
            s = float(k)
            break
    if at(s)[1] == "motorway" or at(s)[3] not in names:
        return
    center = point(s)
    inout = [unit(point(s + u) - center) for u in (-28, 28)]
    branches = []
    for entry in cluster:
        ray = entry[3]
        if max(np.dot(ray, axis) for axis in inout) > 0.69:
            continue
        for b in branches:
            if np.dot(ray, b[0][3]) > 0.85:
                b.append(entry)
                break
        else:
            branches.append([entry])
    arms = []
    if len(branches) > 2:
        return
    for b in branches:

        def vote(k):
            return min(Counter(x[k] for x in b).items(), key=lambda e: (-e[1], e[0]))[0]

        name = vote(1)
        if name == at(s)[3]:
            continue
        good = [x for x in b if x[1] == name]
        heading = unit(np.mean([x[3] for x in good], axis=0))
        t = float(math.atan2(-heading[0], -heading[1]))
        width = widths[vote(5)]
        # Infer a central reservation only from two parallel one-way
        # carriageways separated by at least 6m on the same side.
        offsets = [
            np.dot(x[7] - center, [-heading[1], heading[0]]) * merc_scale(center[1])
            for x in good
            if x[6]
        ]
        split = bool(offsets and max(offsets) - min(offsets) > 6)
        length = round(min(max(x[4] for x in good), 80), 1)
        arm = dict(
            angle=round(t, 5),
            width=max(width, 12.6) if split else width,
            length=length,
            name=name,
        )
        if split:
            arm["median"] = True
        arms.append(arm)
    if not arms:
        return
    arms.sort(key=lambda a: a["angle"])
    if len(arms) == 2 and math.cos(arms[0]["angle"] - arms[1]["angle"]) > 0.36:
        return
    x, z = world(s)
    return dict(
        id=f"cross-{round(s)}",
        s=round(s, 2),
        x=round(x, 2),
        z=round(z, 2),
        street=at(s)[3],
        cross=arms[0]["name"],
        arms=arms,
    )


def collapse(candidates):
    groups = []
    for item in sorted(
        candidates, key=lambda x: (x[0], x[1], x[2], x[3][0], x[3][1], *x[4:7])
    ):
        if not groups or item[0] - groups[-1][0][0] > 31:
            groups.append([])
        groups[-1].append(item)
    out = []
    for group in groups:
        event = collect(group)
        if not event:
            continue
        if out and event["s"] - out[-1]["s"] < 39:
            if len(event["arms"]) <= len(out[-1]["arms"]):
                continue
            out.pop()
        out.append(event)
    return out


def fixtures():
    """Relocate a synthetic level crossing to straight sections of two streets."""
    for s in [220469, 714989]:
        center = point(s)
        scale = merc_scale(center[1])
        forward = unit(point(s + 14) - point(s - 14))
        right = np.array([-forward[1], forward[0]])
        street = at(s)[3]
        main = LineString([center + forward * t / scale for t in [-32, 32]])
        side = LineString([center + right * t / scale for t in [-70, 70]])
        net = [(main, street, "primary", 0), (side, "Museum Walk", "minor", 0)]
        labels = sh.STRtree([main, side])
        result = collapse(extract(net, labels, [street, "Museum Walk"]))
        assert len(result) == 1 and len(result[0]["arms"]) == 2
        assert abs(result[0]["s"] - s) < 0.01
        assert result == collapse(extract(net[::-1], labels, [street, "Museum Walk"]))
        assert not collapse(extract(net[:1], labels, [street, "Museum Walk"]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check", action="store_true", help="Validate the bake without changing data"
    )
    opts = parser.parse_args()
    tiles = selection()
    candidates = extract(*bake_net(tiles))
    out = collapse(candidates)
    print(
        "tiles",
        len(tiles),
        "candidates",
        len(candidates),
        "junctions",
        len(out),
        "arms",
        sum(len(c["arms"]) for c in out),
    )
    path = data / "townStreets.json"
    pack = dict(version=1, crossings=out)
    if opts.check:
        fixtures()
        assert out == collapse(candidates[::-1])
        assert read(path) == pack, "Stale street bake"
        print("Synthetic fixtures and checked-in pack passed")
    else:
        path.write_text(
            json.dumps(pack, separators=(",", ":"), ensure_ascii=False) + "\n"
        )

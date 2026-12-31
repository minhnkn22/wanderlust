"""Surveyed public spaces. Bake a foreground around a map, on the same ground as the hands, feet and wheels.

python -m tools.shore.venue SURVEY.json STYLE.json OUTPUT
"""
import hashlib
import json
import math
import tempfile
import zlib
from itertools import pairwise
from pathlib import Path

import numpy as np
import shapely as sh
from scipy.ndimage import binary_propagation, distance_transform_edt, gaussian_filter

from ..kerbside.mesh import Mesh, plain, unit, write
from ..landscape import heights
from ..streets.ground import Mesh as GroundMesh, Slope


def xyz(p, y):
    return [float(p[0]), float(y), float(p[-1])]


def rounded(p):
    return [round(float(a), 4) for a in p]


def right(t):
    """The right hand of somebody facing t, in an east and south plane."""
    return np.asarray([-t[1], t[0]])


def faces(t):
    """The angle that turns local +Z toward t."""
    return math.atan2(t[0], t[1])


def solids(g):
    if g.is_empty: return
    if g.geom_type == "Polygon" and g.area > 0.001:
        yield g
    elif hasattr(g, "geoms"):
        for part in g.geoms: yield from solids(part)


def clean(ring):
    shape = sh.Polygon(ring)
    return shape if shape.is_valid else shape.buffer(0)


def edge(a, b, length):
    return sh.LineString([a, b]).buffer(length, cap_style="flat")


def colour(spec):
    return [int(spec[k:k + 2], 16) for k in (1, 3, 5)]


class Ground:
    """The grid is in metres. The optional sea stills over an inferred bed where the map measured a flat water surface."""

    def __init__(self, data, style):
        grid = data["terrain"]
        self.water = data.get("water_m")
        self.cell = float(grid["step"])
        self.x, self.z = grid["at"]
        if not np.isfinite([self.cell, self.x, self.z]).all() or grid["cols"] * grid["rows"] > 4194304:
            raise ValueError("Venue grids need finite coordinates and at most 4194304 samples")
        h = np.asarray(grid["cm"], float).reshape(grid["rows"], grid["cols"]) * .01
        if min(h.shape) < 2 or self.cell <= 0 or not np.isfinite(h).all():
            raise ValueError("A venue needs finite elevational samples on a grid of at least 2 by 2")
        u, v = np.meshgrid(self.x + self.cell * np.arange(grid["cols"]), self.z + self.cell * np.arange(grid["rows"]))
        areas = style.get("level_areas", [])
        reserved = np.zeros(h.shape, bool) if areas else None
        self.deck = data.get("pier")
        self.ramp = style.get("ramp")
        self.platform = clean(self.deck["ring"]) if self.deck else sh.Polygon()
        if self.deck:
            self._approach(u, v, h, style.get("pier", {}), reserved)
        if data.get("steps"):
            self._landings(u, v, h, data["steps"], reserved)
        if self.water is not None:
            wet = h < self.water
            # Elevation grids sometimes fill the sea with the surveyed surface,
            # even above the tide used by the scene. Keep inland flats intact.
            if "flat_water_m" in style:
                same = np.isclose(h, float(style["flat_water_m"]), rtol=0., atol=.005)
                edge = np.zeros_like(same)
                edge[[0, -1], :] = True
                edge[:, [0, -1]] = True
                wet |= binary_propagation(same & edge, mask=wet | same)
            distance = distance_transform_edt(wet) * self.cell
            bed = self.water - np.minimum(style.get("depth", 9.0), distance * style.get("fall", 0.18))
            h[wet] = np.minimum(h[wet], bed[wet])
        if areas:
            # Do not undo an approach, a stair landing or a water-filled survey.
            if self.water is not None:
                reserved |= wet | (h <= self.water)
            graded = self._level(u[0], v[:, 0], h, areas, reserved)
        self.words = dict(x=self.x, z=self.z, cell=self.cell, rows=h.shape[0], columns=h.shape[1])
        self.packed, how = heights.pack(h, np.zeros((h.shape[0] - 1, h.shape[1] - 1), "u1"))
        self.words.update(how)
        true, _ = heights.unpack(self.words, self.packed)
        if areas and self.water is not None and np.any(true[graded] <= self.water):
            raise ValueError("The packed height of a level area reaches the water")
        self.slope = Slope(dict(self.words, y=true))
        # A colour field from the map and the chosen reflectances of the ground covers. No photographs here.
        colours = style.get("ground_colours", {})
        tone = np.broadcast_to(colour(colours.get("soil", "#88775b")), (*h.shape, 3)).copy()
        for cover in data["features"].get("ground", []):
            kind = cover["kind"]
            if kind not in colours: continue
            shape = clean(cover["ring"])
            lo, top, hi, bottom = shape.bounds
            mask = (u >= lo) & (u <= hi) & (v >= top) & (v <= bottom)
            at = np.nonzero(mask)
            inside = sh.contains_xy(shape, u[at], v[at])
            tone[at[0][inside], at[1][inside]] = colour(colours[kind])
        if self.water is not None:
            tone[h < self.water] = colour(colours.get("water", "#657774"))
        self.tone = gaussian_filter(tone.astype("f4"), (.65, .65, 0)).astype("u1").tobytes()
        self.clip = sh.box(*data["extent"])

    @staticmethod
    def _supports(x, z, outline):
        # A narrow pad can miss all grid nodes. Keep every vertex of
        # every triangle touching it at the same height, including edges.
        from ..streets.grade import touching
        cells = touching(x, z, outline)
        nodes = np.zeros((len(z), len(x)), bool)
        for dz, dx in ((0, 0), (0, 1), (1, 0), (1, 1)):
            nodes[dz:dz+len(z)-1, dx:dx+len(x)-1] |= cells
        return nodes

    def _level(self, x, z, h, areas, reserved):
        """Bring a footprint to a known height, including its interpolation nodes."""
        graded = np.zeros(h.shape, bool)
        frame = sh.box(x[0], z[0], x[-1], z[-1])
        for area in areas:
            target, blend, limit = (float(area[k]) for k in ("height", "blend", "limit"))
            if not np.isfinite([target, blend, limit]).all() or blend <= 0. or limit <= 0.:
                raise ValueError("A level area needs a height, positive blend and positive correction limit")
            ring = np.asarray(area["ring"], float)
            if ring.ndim != 2 or ring.shape[1] != 2 or len(ring) < 3 or not np.isfinite(ring).all():
                raise ValueError("A level area needs a ring of finite XZ points")
            outline = sh.Polygon(ring)
            if not outline.is_valid or outline.area <= 0. or not frame.covers(outline):
                raise ValueError("A level area must be a simple polygon on the survey")
            # Only allocate distance fields in the immediate vicinity.
            left, north, right_, south = outline.bounds
            margin = blend + 2. * self.cell
            cols = slice(x.searchsorted(left-margin), x.searchsorted(right_+margin, "right"))
            rows = slice(z.searchsorted(north-margin), z.searchsorted(south+margin, "right"))
            nodes = self._supports(x[cols], z[rows], outline)
            distance = distance_transform_edt(~nodes) * self.cell
            inside = distance < blend
            ground = h[rows, cols]
            used = graded[rows, cols]
            if np.any(inside & (used | reserved[rows, cols])):
                raise ValueError("A level area or blend overlaps another feature")
            t = 1. - distance[inside] / blend
            change = (target - ground[inside]) * (t*t*(3. - 2.*t))
            peak = float(np.max(np.abs(change)))
            if peak > limit and not math.isclose(peak, limit, rel_tol=1.e-12, abs_tol=1.e-12):
                raise ValueError(f"Level area would change the survey by {peak:.3f} m (limit {limit} m)")
            ground[inside] += change
            used[inside] = True
        return graded

    def _approach(self, u, v, h, pier, reserved=None):
        """Feather an approach only over named access edges, never along a seaward railing."""
        if reserved is not None:
            reserved |= self._supports(u[0], v[:, 0], self.platform)
        ring = np.asarray(self.deck["ring"])
        for i in pier.get("landings", []):
            a, b = ring[i], ring[(i + 1) % len(ring)]
            t = b - a
            s = np.clip(((u - a[0])*t[0] + (v - a[1])*t[1])/np.dot(t, t), 0., 1.)
            distance = np.hypot(u-a[0]-s*t[0], v-a[1]-s*t[1])
            mix = np.clip((3.*self.cell - distance)/(1.6*self.cell), 0., 1.)
            y = self.deck_height(a)*(1.-s) + self.deck_height(b)*s
            if reserved is not None: reserved |= mix > 0.
            h += (y-h)*mix
        # Tops of laser returns can otherwise poke through a level deck.
        on = sh.contains_xy(self.platform, u, v)
        top = self.deck["y"]
        if self.ramp:
            a, b = np.asarray(self.ramp["from"]), np.asarray(self.ramp["to"])
            t = b - a
            fraction = np.clip(((u[on]-a[0])*t[0]+(v[on]-a[1])*t[1])/np.dot(t,t),0.,1.)
            top = self.ramp["y"] + fraction*(top-self.ramp["y"])
        h[on] = np.minimum(h[on], top-.045)

    def _landings(self, u, v, h, steps, reserved=None):
        a, b = np.array(steps["top"]), np.array(steps["bottom"])
        line = (b-a)[::2]
        length = np.linalg.norm(line)
        if length < .50 or a[1] < b[1]: raise ValueError("Invalid stair endpoints")
        t = line / length
        along = (u-a[0])*t[0] + (v-a[2])*t[1]
        away = np.abs((u-a[0])*t[1]-(v-a[2])*t[0])
        end = np.maximum(-along, along-length)
        distance = np.maximum(end, away - steps["width_m"]*.5)
        mix = np.clip((3.*self.cell - distance)/(1.8*self.cell),0.,1.)
        y = a[1] + np.clip(along/length,0.,1.)*(b[1]-a[1])
        # Keep the surveyed stair endpoints. Cut the ground under the treads.
        y -= np.clip(np.minimum(along, length-along)/self.cell,0.,1.)*.18
        if reserved is not None: reserved |= mix > 0.
        h += (y-h)*mix

    def deck_height(self, point):
        if not self.ramp: return float(self.deck["y"])
        a, b = np.asarray(self.ramp["from"], float), np.asarray(self.ramp["to"], float)
        t = b - a
        fraction = np.clip(np.dot(np.asarray(point) - a, t) / np.dot(t, t), 0., 1.)
        return float(self.ramp["y"] + fraction * (self.deck["y"] - self.ramp["y"]))

    def level(self, p):
        if self.deck and self.platform.covers(sh.Point(p)): return self.deck_height(p)
        return float(self.slope(*p))

    def band(self, mesh, finish, shape, lift):
        """Cut against the actual planes used by land.gd. Local tiles bound intersection work for thin diagonal strips."""
        for polygon in solids(shape.intersection(self.clip)):
            low, top, high, bottom = polygon.bounds
            tiles = [polygon]
            if (high - low) * (bottom - top) > 18000:
                tiles = [piece for x in range(math.floor(low / 96), math.ceil(high / 96))
                         for z in range(math.floor(top / 96), math.ceil(bottom / 96))
                         for piece in solids(polygon.intersection(sh.box(96*x, 96*z, 96*(x+1), 96*(z+1))))]
            for tile in tiles:
                patch = GroundMesh()
                patch.level(tile, self.slope, lift)
                if patch.count: mesh.add(*patch.piece(finish))


class Site:
    """Build one stop. All options and records belong to the calling place."""

    def __init__(self, survey, style):
        self.data, self.style = survey, style
        self.ground = Ground(survey, style)
        self.features = survey["features"]
        self.mesh = Mesh()
        self.mesh.step = 1.e6
        self.walls, self.posts = [], []
        self.plan = dict(version=1, id=survey.get("id", ""), land=self.ground.words, water=self.ground.water, walls=self.walls,
                         posts=self.posts, seats={}, buildings=0)
        self.colours = {"edge": "#efe8ce", "stripe": "#e1ab44", "trim": "#e3d9be", "glass": "#354851", "frame": "#3a3734",
                        "beam": "#67523e", "pile": "#453a32", "metal": "#414447", "tile": "#935b42", "linen": "#f4eee1",
                        "lath": "#bc9366", "safety": "#eb4a22", "case": "#314b55", "rubber": "#282624", **style.get("colours", {})}

    def wall(self, a, b, top, foot=None):
        if math.dist(a, b) < .02: return
        self.walls.append(rounded([*a, *b, top] + ([] if foot is None else [foot])))

    def block(self, p, t, width, depth, top, foot):
        x = right(t) * (width / 2)
        z = t * (depth / 2)
        ring = [p-x-z, p+x-z, p+x+z, p-x+z]
        for a, b in pairwise(ring + ring[:1]): self.wall(a, b, top, foot)

    def bar(self, finish, a, b, y, height, width):
        """A level beam along a line."""
        a, b = np.array(a), np.array(b)
        if math.dist(a, b) < .015: return
        self.mesh.box(finish, xyz((a+b)*.5, y), [width, height, math.dist(a, b)], yaw=faces(b-a))

    def paving(self):
        roads, earth, walks, stripe, centre = [], [], [], [], []
        for row in self.features.get("roads", []):
            if row.get("surface") == "wood" or row.get("man_made") == "pier": continue
            if row.get("tunnel") in ("yes", "building_passage"): continue
            shape = sh.LineString(row["points"])
            wide = float(row["width_m"])
            kinds = earth if row.get("surface") in ("gravel", "unpaved", "dirt", "ground") else roads
            kinds.append(shape.buffer(wide * .5, join_style="mitre", quad_segs=3))
            if row.get("lanes", 1) < 2 or row["kind"] in ("service", "living_street", "residential"): continue
            for sign in (-1., 1.):
                q = shape.offset_curve(sign*(wide*.5-.24))
                if not q.is_empty: stripe.append(q.buffer(.052, cap_style="flat"))
            if not row.get("flow"):
                for sign in (-1., 1.):
                    q = shape.offset_curve(sign*.105)
                    if not q.is_empty: centre.append(q.buffer(.05, cap_style="flat"))
        for row in self.features.get("lots", []):
            if row.get("surface") == "wood": continue
            g = clean(row["ring"])
            if row["kind"] == "parking_space":
                stripe.append(g.exterior.buffer(.045))
            elif row.get("surface") in ("gravel", "unpaved", "ground"): earth.append(g)
            else: roads.append(g)
        for row in self.features.get("trails", []):
            if row.get("surface") == "wood" or row["kind"] == "steps": continue
            g = sh.LineString(row["points"]).buffer(row.get("width_m", 1.8)*.5, quad_segs=2)
            if row["kind"] == "path" or row.get("surface") in ("gravel", "dirt", "ground", "unpaved", "sand"): earth.append(g)
            else: walks.append(g)
        for row in self.features.get("ground", []):
            if row["kind"] == "plaza": walks.append(clean(row["ring"]))
        # Use the same surface across a crossing and the aisle of a car park.
        occupied = self.ground.platform
        for finish, shapes, lift in (("road", roads, .016), ("dirt", earth, .014), ("pavement", walks, .022)):
            if not shapes: continue
            group = sh.union_all(shapes, grid_size=.015).difference(occupied)
            self.ground.band(self.mesh, finish, group, lift)
            occupied = occupied.union(group)
        for finish, shapes in (("stripe", centre), ("edge", stripe)):
            if shapes:
                group = sh.union_all(shapes, grid_size=.005).difference(self.ground.platform)
                self.ground.band(self.mesh, finish, group, .036)

    def steps(self):
        if "steps" not in self.data: return
        data = self.data["steps"]
        a, b = np.array(data["top"], float), np.array(data["bottom"], float)
        t = unit(b[::2] - a[::2])
        u = right(t)
        length = np.linalg.norm(b[::2] - a[::2])
        count, width = data["count"], data["width_m"]
        if count < 1 or length < .5 or width <= .45: raise ValueError("Invalid stair run")
        self.plan["steps"] = data
        for k in range(count):
            p = a + (b-a) * ((k+.5) / count)
            self.mesh.box("lath", p-[0, .095, 0], [width, .21, length/count+.006], yaw=faces(t))
        for sign in (-1, 1):
            pair = [p + [sign*u[0]*width*.5, 0, sign*u[1]*width*.5] for p in (a,b)]
            for f in (0., .5, 1.):
                p = pair[0]*(1-f)+pair[1]*f
                self.mesh.box("frame", p + [0,.37,0], [.085,1.3,.085], yaw=faces(t))
            self.mesh.tube("trim", np.array(pair)+[0,1.,0], .044, 7)
            self.wall(pair[0][::2], pair[1][::2], max(a[1],b[1])+1)

    def seats(self):
        for key, row in self.style.get("seats", {}).items():
            p = np.array(row["at"], float)
            d = unit(np.array(row["face"], float))
            if len(p) != 2 or np.linalg.norm(d) < .99: raise ValueError("A seat needs x, z and a facing direction")
            u = right(d)
            h = self.ground.level(p)
            style = row.get("style", {})
            seat_height = style.get("seat_height", .45) - .14*math.tan(math.radians(style.get("seat_fall", 2.5)))
            slats = style.get("seat_slats", {"at": [.31,.165,.02], "width": .13})
            point = p - d*(slats["at"][1] - .5*slats["width"])
            approach = np.array(row.get("approach", p - 1.35*u))
            seat = dict(at=rounded(xyz(p,h)), face=rounded(d), approach=rounded(xyz(approach,self.ground.level(approach))),
                        table=bool(row.get("table")), style=row.get("style", {}))
            self.plan["seats"][key] = seat
            width = seat["style"].get("bays",1)*seat["style"].get("bay",1.2) + seat["style"].get("end_width",.09)
            self.block(point,d,width,.57,h+.90,h-.05)
            if not seat["table"]: continue
            length = row.get("length", 1.18)
            depth = row.get("depth", .64)
            centre = p + d * float(row.get("reach", .59))
            y = h + seat_height + float(row.get("rise", .31))
            self.mesh.box("lath", xyz(centre,y-.032), [length,.064,depth], yaw=faces(d))
            for side in (-1,1):
                foot = centre + u*side*(length*.5-.15)
                self.mesh.box("metal", xyz(foot,(h+y)*.5-.045), [.065,y-h-.03,.09], yaw=faces(d))
                self.mesh.box("metal", xyz(foot,h+.03), [.085,.06,depth-.09], yaw=faces(d))
            self.block(centre,d,length,depth,y,h-.025)
            for name in ("food", "cup"):
                dx, forward, up = row[name]
                if abs(dx) > length*.5-.07 or abs(forward - np.dot(centre-p,d)) > depth*.5-.07 or up<=0:
                    raise ValueError("The object needs room on the tabletop")
                seat[name] = rounded(xyz(p + u*dx + d*forward,y))
                seat[name + "_height"] = up
            seat["top"] = rounded(xyz(centre,y))

    def build(self):
        from .structures import beacon, buildings, pier
        from .furniture import fit
        self.paving()
        pier(self)
        self.steps()
        buildings(self)
        beacon(self)
        self.seats()
        fit(self)
        return self

    def write(self, folder):
        folder = Path(folder)
        folder.mkdir(parents=True, exist_ok=True)
        payload = bytearray()
        def put(data):
            at = len(payload)
            payload.extend(data)
            return [at, len(data)]
        self.plan["land"]["range"] = put(self.ground.packed)
        self.plan["tone"] = put(zlib.compress(self.ground.tone, 6))
        merged = plain(self.mesh.merged(), self.colours)
        self.plan["triangles"] = self.mesh.triangles()
        self.plan["surfaces"] = len(merged)
        if not merged: raise ValueError("A venue needs at least one visible feature")
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary)/"foreground.glb"
            rows = []
            for name, (p, n, uv, f) in merged.items():
                if not np.isfinite(p).all() or not np.isfinite(n).all(): raise ValueError("Non-finite mesh")
                rows.append((name,p,n,uv[:,:2],f,uv[:,4:8] if uv.shape[1]>=8 else None))
            write(path, {"Foreground":rows})
            self.plan["model"] = put(zlib.compress(path.read_bytes(), 6))
        self.plan["bytes"] = len(payload)
        self.plan["sha256"] = hashlib.sha256(payload).hexdigest()
        (folder/"venue.bin").write_bytes(payload)
        (folder/"venue.json").write_text(json.dumps(self.plan,separators=(",",":"),allow_nan=False)+"\n")
        return self.plan


def bake(survey, style, folder):
    return Site(survey, style).build().write(folder)


if __name__ == "__main__":
    import argparse
    args = argparse.ArgumentParser(description=__doc__)
    for key in ("survey", "style", "folder"): args.add_argument(key, type=Path)
    a = args.parse_args()
    made = bake(json.loads(a.survey.read_text()), json.loads(a.style.read_text()), a.folder)
    print(made["triangles"], "triangles,", made["surfaces"], "surfaces,", made["bytes"], "bytes")

"""Sets street furniture and road signs from map data and a country's published standards:

    python3 -m tools.streets.furniture MAP_FOLDER TOWN_FOLDER COUNTRY OUT_FOLDER [OVERRIDES.json]

MAP_FOLDER holds map.osm and map.json (as written by tools/streets/fetch.py or tools/streets/overture.py).
TOWN_FOLDER holds the built town from tools/streets/build.py (town.json, network.json, levels.bin, walls.bin).
COUNTRY is a standard code ('vn', 'us', 'gb') or a path to a country standards JSON file.
OUT_FOLDER receives furniture.json and signs.bin for addons/anka_world/streets/furniture.gd.

Every placed item records whether it came from the map ('map') or was derived from street geometry and
country rules ('derived', with 'why'). Nothing is placed on a vehicle lane, a crossing, a wheelchair ramp,
a driveway, a building door, or inside another solid or tree; everything dropped is counted and named.
Needs numpy, shapely and Pillow only.
"""
import json
import math
import re
import sys
import zlib
from collections import Counter
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.strtree import STRtree

from . import envelope, signs as sign_draw
from .build import merged
from .ground import FLUSH, HOUSE, NOTHING, RAISED, Slope, WET
from .town import Map

VERSION = 1
MADE = "atum-world tools/streets/furniture"
KMH_TO_MPH = 0.621371192


def facing(way):
    """Y-rotation in radians so local +Z points along XZ vector `way`."""
    return math.atan2(float(way[0]), float(way[1]))


def _unit(v):
    n = math.hypot(float(v[0]), float(v[1]))
    return (float(v[0]) / n, float(v[1]) / n) if n > 1e-9 else None


def _parse_speed(raw, unit="km/h"):
    """Parse an OSM maxspeed tag into an integer in the country's unit, or None."""
    if not raw:
        return None
    text = str(raw).strip().lower()
    m = re.match(r"^(\d+(?:\.\d+)?)\s*(mph|mi/h|km/h|kph)?$", text)
    if not m:
        return None
    val = float(m.group(1))
    src_unit = m.group(2) or "km/h"
    if src_unit in ("mph", "mi/h") and unit == "km/h":
        val = val / KMH_TO_MPH
    elif src_unit in ("km/h", "kph") and unit == "mph":
        val = val * KMH_TO_MPH
    # Round to nearest 5 (standard speed sign step)
    step = 5
    return max(step, int(round(val / step) * step))


class _Levels:
    """Fast decimetre ground-surface reader over town/levels.bin without cv2."""

    def __init__(self, town_dir, plan):
        self.folder = Path(town_dir)
        self.size = float(plan["section"])
        self.cell = float(plan["cell"])
        self.n = round(self.size / self.cell)
        self.kerb = float(plan["kerb"])
        self.parts = {(round(r["at"][0] / self.size), round(r["at"][1] / self.size)): tuple(r["levels"]) for r in plan["sections"]}
        self._cache = {}
        self._raw = (self.folder / "levels.bin").read_bytes()

    def kind(self, x, z):
        key = (math.floor(x / self.size), math.floor(z / self.size))
        if key not in self.parts:
            return NOTHING
        arr = self._cache.get(key)
        if arr is None:
            at, length = self.parts[key]
            arr = np.frombuffer(zlib.decompress(self._raw[at:at + length]), np.uint8).reshape(self.n, self.n)
            self._cache[key] = arr
        ix = min(max(int((x - key[0] * self.size) / self.cell), 0), self.n - 1)
        iz = min(max(int((z - key[1] * self.size) / self.cell), 0), self.n - 1)
        return int(arr[iz, ix])


class _Slope:
    """Evaluates town ground elevation y(x, z) including flat towns and height grids."""

    def __init__(self, plan, town_dir):
        slope = plan.get("slope")
        if not slope:
            self._slope = Slope()
        elif "y" in slope and len(slope["y"]) == slope["rows"] * slope["columns"]:
            self._slope = Slope(dict(slope, y=np.asarray(slope["y"], float).reshape(slope["rows"], slope["columns"])))
        else:
            from .bridge import grids
            self._slope = grids(Path(town_dir))[0]

    def __call__(self, x, z):
        return float(self._slope(x, z))


class Planner:
    """Places mapped and derived street furniture on a built town under one country's standard."""

    def __init__(self, map_dir, town_dir, standard, overrides=None):
        self.map_dir = Path(map_dir)
        self.town_dir = Path(town_dir)
        self.std = merged(standard, overrides or {})
        self.plan = json.loads((self.town_dir / "town.json").read_text())
        self.network = json.loads((self.town_dir / "network.json").read_text())
        self.buildings = json.loads((self.town_dir / "buildings.json").read_text())
        self.levels = _Levels(self.town_dir, self.plan)
        self.slope = _Slope(self.plan, self.town_dir)
        self.box = tuple(self.plan["box"])
        self.kerb_h = float(self.plan["kerb"])

        # Driving side: country standard wins if network matches; warn/honor network side if mismatched.
        self.side = self.network.get("side") or self.std.get("side", "right")
        # Outer kerb normal multiplier: +1 means driver's RIGHT (-wz, wx); -1 means driver's LEFT (wz, -wx).
        self.out_sign = -1.0 if self.side == "left" else 1.0

        # Load map.osm with the same corrections that built the town.
        source = json.loads((self.map_dir / "map.json").read_text())
        self.osm = Map(self.map_dir / "map.osm", self.plan.get("changes") or {})
        self.osm.place(source["box"], source.get("strip"))

        # Lanes & junctions.
        self.all_lanes = self.network["lanes"]
        self.lanes = []
        self.turns = []
        for lane in self.all_lanes:
            pts = np.asarray(lane["points"], float).reshape(-1, 3)
            if len(pts) < 2:
                continue
            ls = LineString(pts[:, [0, 2]])
            if ls.length < 0.2:
                continue
            entry = (lane, ls, pts)
            if "junction" in lane:
                self.turns.append(entry)
            else:
                self.lanes.append(entry)

        self.lane_lines = [ls for _, ls, _ in self.lanes]
        self.lane_tree = STRtree(self.lane_lines) if self.lane_lines else None
        self.way_envelope = envelope.Way(self.all_lanes) if self.all_lanes else None

        # Exact carriageway polygons (all lanes + turns) so upright furniture never stands on asphalt lanes.
        lane_polys = [ls.buffer(float(lane["width"]) * 0.5, cap_style="flat") for lane, ls, _ in self.lanes + self.turns]
        self.lane_poly_tree = STRtree(lane_polys) if lane_polys else None
        self.lane_polys = lane_polys

        # Building walls from walls.bin for exact wall clearance and driver sightline occlusion checks.
        walls_arr = np.fromfile(self.town_dir / "walls.bin", "<f4").reshape(-1, 5) if (self.town_dir / "walls.bin").stat().st_size else np.zeros((0, 5), np.float32)
        self.wall_lines = [LineString([(float(w[0]), float(w[1])), (float(w[2]), float(w[3]))]) for w in walls_arr if math.hypot(w[2] - w[0], w[3] - w[1]) > 1e-4]
        self.wall_tree = STRtree(self.wall_lines) if self.wall_lines else None

        # Exclusion zones: crossings/wheelchair ramps, driveways, doors, mapped trees.
        self.crossings_pts = []
        self.crossing_zones = []
        self.driveway_zones = []
        self.door_zones = []
        self.trees = [tuple(p) for p in self.plan.get("trees", [])]
        self._build_exclusions()

        # Way tag lookups by street name and OSM way segments (for maxspeed, lit=no, etc.).
        self.way_tags = self._index_ways()

        # Outputs.
        self.sheet = sign_draw.Sheet(self.std)
        self.items = {}      # kind -> list of item dicts (also packed into compact rows on save)
        self.signs = []      # list of sign plate dicts
        self.mapped_signs = []    # (kind, x, z, way of the drivers it is for) of signs that the map itself has
        self.cables = []     # list of [x0, z0, x1, z1] spans
        self.placed_solids = []   # list of (kind, shape_polygon, x, z)
        self._solid_grid = {}     # (gx, gz) -> list of indices into placed_solids
        self.dropped = []
        self.dropped_counts = Counter()

        # Seed existing mapped trees into solid spatial grid so nothing spawns inside a tree trunk.
        for tx, tz in self.trees:
            self._register_solid("tree", Point(tx, tz).buffer(0.28), tx, tz)

    def _index_ways(self):
        """Index OSM highway way geometries + tags for maxspeed/lit lookup."""
        out = []
        for name, tags in self.osm.tags.items():
            if not name.startswith("way/") or "highway" not in tags:
                continue
            pts = self.osm.line(name)
            if len(pts) >= 2:
                out.append((LineString(pts), tags))
        return out

    def _way_tags_for(self, lane, ls):
        """Find OSM highway tags matching a lane (preferring closest overlapping way)."""
        mid = ls.interpolate(0.5, normalized=True)
        best, best_d = {}, 9.0
        for wline, tags in self.way_tags:
            d = wline.distance(mid)
            if d < best_d:
                if lane.get("name") and tags.get("name") and tags["name"] != lane["name"]:
                    d += 3.0
                if d < best_d:
                    best, best_d = tags, d
        return best

    def _build_exclusions(self):
        clr = self.std["clearances"]
        cross_r = float(clr["crossing_clear_m"])
        drive_r = float(clr["driveway_clear_m"])
        door_r = float(clr["door_clear_m"])

        # Nodes: crossings, lowered/flush kerbs, tactile paving, entrances/doors.
        for name, tags in self.osm.tags.items():
            if not name.startswith("node/"):
                continue
            nid = name[5:]
            if nid not in self.osm.at:
                continue
            x, z = self.osm.at[nid]
            p = Point(x, z)
            if tags.get("highway") == "crossing" or tags.get("footway") == "crossing":
                self.crossings_pts.append((name, tags, x, z))
                self.crossing_zones.append(p.buffer(cross_r))
                # Also exclude kerb ramps on both sides of the road at this crossing.
                near = self._nearest_lane(x, z, 9.0)
                if near:
                    lane, ls, s, way = near
                    side_v = np.array([-way[1], way[0]])
                    half = float(lane["width"]) * 0.5 + 2.2
                    bar = LineString([(x - side_v[0] * half, z - side_v[1] * half), (x + side_v[0] * half, z + side_v[1] * half)])
                    self.crossing_zones.append(bar.buffer(cross_r * 0.85))
            if tags.get("kerb") in ("lowered", "flush") or tags.get("tactile_paving") == "yes" or tags.get("ramp:wheelchair") == "yes":
                self.crossing_zones.append(p.buffer(cross_r * 0.75))
            if "entrance" in tags or tags.get("door") not in (None, "no"):
                self.door_zones.append(p.buffer(door_r))

        # Ways: footway=crossing and driveways (highway=service / service=driveway).
        for name, tags in self.osm.tags.items():
            if not name.startswith("way/"):
                continue
            pts = self.osm.line(name)
            if len(pts) < 2:
                continue
            ls = LineString(pts)
            if tags.get("footway") == "crossing" or tags.get("highway") == "crossing":
                self.crossing_zones.append(ls.buffer(cross_r * 0.8))
            if tags.get("highway") == "service" or tags.get("service") in ("driveway", "parking_aisle", "alley"):
                # Keep the entire driveway apron where it crosses a pavement clear of furniture.
                self.driveway_zones.append(ls.buffer(drive_r))

        # Optional extra doors/ramps/driveways passed via overrides.
        for x, z in self.std.get("doors", []):
            self.door_zones.append(Point(x, z).buffer(door_r))
        for x, z in self.std.get("ramps", []):
            self.crossing_zones.append(Point(x, z).buffer(cross_r * 0.75))

        self.crossing_tree = STRtree(self.crossing_zones) if self.crossing_zones else None
        self.driveway_tree = STRtree(self.driveway_zones) if self.driveway_zones else None
        self.door_tree = STRtree(self.door_zones) if self.door_zones else None

    def _in_box(self, x, z, margin=0.5):
        return (self.box[0] + margin <= x <= self.box[2] - margin) and (self.box[1] + margin <= z <= self.box[3] - margin)

    def _ground_y(self, x, z, flush=False):
        k = self.levels.kind(x, z)
        lift = 0.0 if flush or k != RAISED else self.kerb_h
        return round(self.slope(x, z) + lift, 3)

    def _nearest_lane(self, x, z, max_dist=25.0):
        if not self.lane_tree:
            return None
        idx = self.lane_tree.query_nearest(Point(x, z), max_distance=max_dist)
        if not len(idx):
            return None
        lane, ls, _ = self.lanes[int(idx[0])]
        s = ls.project(Point(x, z))
        a = ls.interpolate(max(s - 0.5, 0.0))
        b = ls.interpolate(min(s + 0.5, ls.length))
        way = _unit((b.x - a.x, b.y - a.y))
        return (lane, ls, s, way) if way else None

    def _lane_way_at(self, ls, s):
        a = ls.interpolate(max(s - 0.5, 0.0))
        b = ls.interpolate(min(s + 0.5, ls.length))
        return _unit((b.x - a.x, b.y - a.y))

    def _outer_kerb(self, lane, ls, s, offset=None, flip=False):
        """Find a point `offset` metres beyond the outer kerb of `lane` at station `s`.

        Returns (x, z, way, outer_vec, kerb_x, kerb_z) or None if no raised kerb/verge exists there.
        """
        way = self._lane_way_at(ls, s)
        if way is None:
            return None
        sign = -self.out_sign if flip else self.out_sign
        outer = (-way[1] * sign, way[0] * sign)
        p = ls.interpolate(s)
        off = float(self.std["clearances"]["kerb_offset_m"] if offset is None else offset)
        start = float(lane["width"]) * 0.5 - 0.3
        # Step outward from the lane edge until we leave the road surface (FLUSH inside carriageway) onto RAISED pavement or verge.
        kerb_d = None
        for d in np.arange(start, start + 4.0, 0.15):
            qx, qz = p.x + outer[0] * d, p.y + outer[1] * d
            k = self.levels.kind(qx, qz)
            if k == RAISED:
                kerb_d = d
                break
            if k in (HOUSE, WET, NOTHING):
                return None
        if kerb_d is None:
            return None
        kx, kz = p.x + outer[0] * kerb_d, p.y + outer[1] * kerb_d
        fx, fz = kx + outer[0] * off, kz + outer[1] * off
        return fx, fz, way, outer, kx, kz

    def _footprint(self, kind, x, z, turn):
        """Return (polygon, radius) for the solid footprint of `kind` at (x, z, turn)."""
        style = self.std["styles"].get(kind, {})
        if "box" in style:
            hx, hz = float(style["box"][0]), float(style["box"][1])
            c, s = math.cos(turn), math.sin(turn)
            # Local X = (c, -s), local Z = (s, c) in XZ for Godot Basis(UP, turn).
            corners = [
                (x + a * hx * c + b * hz * s, z - a * hx * s + b * hz * c)
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))
            ]
            return Polygon(corners), math.hypot(hx, hz)
        r = float(style.get("radius", 0.08))
        return Point(x, z).buffer(r, quad_segs=6), r

    def _register_solid(self, kind, poly, x, z):
        idx = len(self.placed_solids)
        self.placed_solids.append((kind, poly, x, z))
        gx, gz = math.floor(x / 6.0), math.floor(z / 6.0)
        self._solid_grid.setdefault((gx, gz), []).append(idx)

    def _overlaps(self, poly, x, z, extra_gap=0.0):
        """Return conflicting kind name if `poly` buffered by `extra_gap` overlaps any placed solid, else None."""
        test = poly.buffer(extra_gap) if extra_gap > 1e-4 else poly
        gx, gz = math.floor(x / 6.0), math.floor(z / 6.0)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for idx in self._solid_grid.get((gx + dx, gz + dz), ()):
                    other_kind, other_poly, _, _ = self.placed_solids[idx]
                    if test.intersects(other_poly):
                        return other_kind
        return None

    def _drop(self, kind, source, why, reason, x, z, name="", detail=""):
        self.dropped_counts[reason] += 1
        rec = {"kind": kind, "source": source, "why": why, "reason": reason, "at": [round(float(x), 2), round(float(z), 2)]}
        if name:
            rec["name"] = name
        if detail:
            rec["detail"] = detail
        self.dropped.append(rec)

    def _validate(self, kind, x, z, turn, allow_flush=False, gap_override=None, check_walk_corridor=True):
        """Validate placement against all clearance rules. Returns None if valid, else (reason, detail)."""
        x, z = round(float(x), 2), round(float(z), 2)
        if not self._in_box(x, z):
            return "out_of_bounds", ""

        cell_kind = self.levels.kind(x, z)
        if cell_kind in (NOTHING, HOUSE, WET):
            return ("in_house" if cell_kind == HOUSE else "in_water" if cell_kind == WET else "off_ground"), ""

        style = self.std["styles"].get(kind, {})
        is_flat = bool(style.get("flat", False))
        poly, rad = self._footprint(kind, x, z, turn)

        if is_flat or allow_flush:
            # Flush carriageway items (manholes/drains) must lie on FLUSH road and not in water/house.
            if cell_kind != FLUSH:
                return "not_on_road", ""
            return None

        if cell_kind == FLUSH:
            return "on_lane", "flush_carriageway"

        clr = self.std["clearances"]
        # 1. Must not touch any vehicle lane or swept car body envelope.
        if self.lane_poly_tree is not None:
            hits = self.lane_poly_tree.query(poly.buffer(0.15), predicate="intersects")
            if len(hits):
                return "on_lane", "lane_polygon"
        if self.way_envelope is not None:
            far = float(self.way_envelope.far([x, z])[0])
            if far < envelope.HALF + rad + 0.08:
                return "on_lane", f"swept_envelope({far:.2f}m)"

        # 2. Must not block a crossing or wheelchair kerb ramp.
        if self.crossing_tree is not None and len(self.crossing_tree.query(poly, predicate="intersects")):
            return "crossing_or_ramp", ""

        # 3. Must not block a driveway throat.
        if self.driveway_tree is not None and len(self.driveway_tree.query(poly, predicate="intersects")):
            return "driveway", ""

        # 4. Must not block a building door/entrance.
        if self.door_tree is not None and len(self.door_tree.query(poly, predicate="intersects")):
            return "door", ""

        # 5. Must stay clear of building walls and preserve minimum clear pedestrian corridor.
        wall_clear = float(clr["wall_clear_m"])
        min_walk = float(clr["min_walk_width_m"])
        if self.wall_tree is not None:
            nearest_wall = self.wall_tree.nearest(poly)
            if nearest_wall is not None:
                wall_d = float(poly.distance(self.wall_lines[int(nearest_wall)]))
                if wall_d < wall_clear:
                    return "wall", f"{wall_d:.2f}m"
                if check_walk_corridor and wall_d < min_walk:
                    # Check if there is at least min_walk room on the OTHER side (between item and kerb/lane).
                    lane_d = float(self.lane_polys[int(self.lane_poly_tree.nearest(poly))].distance(poly)) if self.lane_poly_tree is not None else 9.0
                    if max(wall_d, lane_d) < min_walk:
                        return "narrow_pavement", f"wall={wall_d:.2f}m,kerb={lane_d:.2f}m"

        # 6. Must not overlap any other placed solid or tree trunk.
        gap = float(clr["min_gap_m"] if gap_override is None else gap_override)
        conflict = self._overlaps(poly, x, z, gap)
        if conflict is not None:
            return "overlap", conflict

        return None

    def _sight_ok(self, x, z, sign_turn, lane, ls, s):
        """Verify an approaching driver in `lane` can see the sign face unobstructed by walls."""
        way = self._lane_way_at(ls, s)
        if way is None:
            return False
        sn = (math.sin(sign_turn), math.cos(sign_turn))
        # Sign face normal must look back at oncoming traffic (-way).
        if sn[0] * (-way[0]) + sn[1] * (-way[1]) < 0.7:
            return False
        sight_m = float(self.std["clearances"]["sign_sight_m"])
        eye_s = max(0.0, s - min(sight_m, max(4.0, ls.length * 0.6)))
        if s - eye_s < 1.5:
            return True
        eye = ls.interpolate(eye_s)
        ray = LineString([(eye.x, eye.y), (x, z)])
        if self.wall_tree is not None and len(self.wall_tree.query(ray, predicate="intersects")):
            return False
        return True

    def place(self, kind, x, z, turn, source, why, name="", gap=None, allow_flush=False, check_walk_corridor=True, record_drop=True):
        """Validate and place one furniture item. Returns item index in self.items[kind], or None if dropped."""
        err = self._validate(kind, x, z, turn, allow_flush=allow_flush, gap_override=gap, check_walk_corridor=check_walk_corridor)
        if err is not None:
            if record_drop:
                self._drop(kind, source, why, err[0], x, z, name=name, detail=err[1])
            return None
        rx, rz = round(float(x), 2), round(float(z), 2)
        rt = round(float(turn), 3)
        style = self.std["styles"].get(kind, {})
        is_flat = bool(style.get("flat", False))
        ry = self._ground_y(rx, rz, flush=is_flat or allow_flush)
        if not is_flat:
            poly, _ = self._footprint(kind, rx, rz, rt)
            self._register_solid(kind, poly, rx, rz)
        row = {"at": [rx, ry, rz], "turn": rt, "source": source, "why": why}
        if name:
            row["name"] = name
        bucket = self.items.setdefault(kind, [])
        idx = len(bucket)
        bucket.append(row)
        return idx

    def _place_sign_post(self, sign_specs, x, z, turn, source, why, lane=None, ls=None, s=None, name="", double_sided=False, gap=0.45):
        """Place a post with one or more sign plates stacked vertically from the country's mounting heights."""
        if lane is not None and ls is not None and s is not None:
            if not self._sight_ok(x, z, turn, lane, ls, s):
                self._drop("post", source, why, "occluded", x, z, name=name)
                return False
        post_idx = self.place("post", x, z, turn, source, why, name=name, gap=gap)
        if post_idx is None:
            return False
        post_row = self.items["post"][post_idx]
        px, py, pz = post_row["at"]
        post_r = float(self.std["post"]["radius_m"])
        offset = post_r + 0.014

        sides = (0.0, math.pi) if double_sided else (0.0,)
        # Stack plates top-down or by each sign's published mount_height_m (bottom edge).
        prev_bottom = None
        for sign_key, val, custom_cell in sign_specs:
            spec = self.std["signs"][sign_key]
            cell = custom_cell if custom_cell else sign_draw.draw_sign(self.sheet, sign_key, val)
            wm, hm = float(spec["width_m"]), float(spec["height_m"])
            bottom = float(spec["mount_height_m"])
            if prev_bottom is not None and bottom + hm > prev_bottom - 0.04:
                bottom = max(1.2, prev_bottom - hm - 0.05)
            center_y = py + bottom + hm * 0.5
            prev_bottom = bottom
            for delta in sides:
                t = turn + delta
                sx = px + math.sin(t) * offset
                sz = pz + math.cos(t) * offset
                self.signs.append({
                    "cell": cell,
                    "kind": sign_key,
                    "at": [round(sx, 3), round(center_y, 3), round(sz, 3)],
                    "turn": round(t, 3),
                    "size": [round(wm, 3), round(hm, 3)],
                    "post": post_idx,
                    "source": source,
                    "why": why,
                })
        return True

    def _try_along_lane(self, lane, ls, s0, shifts, off=None):
        """Try kerb spots at s0 + shift along `ls`, yielding (s, x, z, way, outer)."""
        for shift in shifts:
            s = min(max(s0 + shift, 0.8), max(ls.length - 0.8, 0.8))
            got = self._outer_kerb(lane, ls, s, off)
            if got is not None:
                yield s, got[0], got[1], got[2], got[3]

    # --- 1. Mapped furniture from OSM / Overture tags ---

    def place_mapped(self):
        """Place furniture explicitly tagged on nodes in map.osm (source='map'), plus derived bus-stop poles."""
        osm_signs = self.std.get("osm_signs", {})
        speed_unit = self.std.get("speed_unit", "km/h")
        placed_bus_stops = []

        for name, tags in sorted(self.osm.tags.items()):
            if not name.startswith("node/"):
                continue
            nid = name[5:]
            if nid not in self.osm.at:
                continue
            x, z = self.osm.at[nid]
            if not self._in_box(x, z):
                continue

            label = tags.get("name", "")
            near = self._nearest_lane(x, z, 28.0)

            # Bus stops: mapped stop + derived bus stop pole (if rule demands it).
            is_bus = (
                tags.get("highway") == "bus_stop"
                or (tags.get("public_transport") in ("platform", "stop_position") and tags.get("bus") == "yes")
            )
            if is_bus:
                self._place_bus_stop(x, z, tags, label, name)
                placed_bus_stops.append((x, z))
                continue

            # Explicit traffic signals on map.
            if tags.get("highway") == "traffic_signals" or tags.get("crossing") == "traffic_signals":
                self._place_mapped_signals(x, z, name)
                continue

            # Explicit STOP or GIVE WAY nodes.
            if tags.get("highway") in ("stop", "give_way"):
                sk = tags["highway"]
                self._place_mapped_sign(sk, None, x, z, near, name)
                continue

            # Explicit traffic_sign=* nodes.
            if "traffic_sign" in tags:
                raw_ts = tags["traffic_sign"].split(";")[0].strip()
                sk = osm_signs.get(raw_ts)
                val = None
                if sk is None and raw_ts.startswith("maxspeed"):
                    sk = "speed_limit"
                    val = _parse_speed(tags.get("maxspeed", ""), speed_unit)
                elif sk == "speed_limit":
                    val = _parse_speed(tags.get("maxspeed", ""), speed_unit)
                if sk and sk in self.std["signs"]:
                    self._place_mapped_sign(sk, val, x, z, near, name)
                continue

            # Mapped street lamps.
            if tags.get("highway") == "street_lamp":
                turn = self._face_street_turn(x, z, near)
                self._place_mapped_point("lamp", x, z, turn, name, near)
                continue

            # Mapped fire hydrants.
            if tags.get("emergency") == "fire_hydrant":
                turn = self._face_street_turn(x, z, near)
                self._place_mapped_point("hydrant", x, z, turn, name, near, gap=0.35)
                continue

            # Mapped benches.
            if tags.get("amenity") == "bench":
                turn = self._face_street_turn(x, z, near)
                self._place_mapped_point("bench", x, z, turn, name, near, gap=0.45)
                continue

            # Mapped waste baskets.
            if tags.get("amenity") == "waste_basket":
                turn = self._face_street_turn(x, z, near)
                self._place_mapped_point("bin", x, z, turn, name, near, gap=0.35)
                continue

            # Mapped bollards.
            if tags.get("barrier") == "bollard":
                self._place_mapped_point("bollard", x, z, 0.0, name, near, gap=0.20, check_walk_corridor=False)
                continue

            # Mapped utility / power poles.
            if tags.get("power") == "pole" or tags.get("man_made") == "utility_pole":
                turn = facing(near[3]) if near else 0.0
                self._place_mapped_point("cable_pole", x, z, turn, name, near, gap=0.45)
                continue

        # Connect nearby utility poles with overhead spans.
        poles = [row["at"] for row in self.items.get("cable_pole", [])]
        if len(poles) >= 2:
            pairs = sorted(
                (math.hypot(a[0] - b[0], a[2] - b[2]), i, j)
                for i, a in enumerate(poles)
                for j, b in enumerate(poles)
                if i < j and math.hypot(a[0] - b[0], a[2] - b[2]) < 55.0
            )
            used = Counter()
            for _, i, j in pairs:
                if used[i] < 2 and used[j] < 2:
                    used[i] += 1
                    used[j] += 1
                    self.cables.append([round(poles[i][0], 2), round(poles[i][2], 2), round(poles[j][0], 2), round(poles[j][2], 2)])

    def _face_street_turn(self, x, z, near):
        if not near:
            return 0.0
        _, ls, s, _ = near
        p = ls.interpolate(s)
        d = _unit((p.x - x, p.y - z))
        return facing(d) if d else 0.0

    def _place_mapped_point(self, kind, x, z, turn, osm_id, near, gap=None, check_walk_corridor=True):
        """Place a mapped point; only if the raw OSM coordinate lies on a lane, snap it onto the nearest kerb side."""
        err = self._validate(kind, x, z, turn, gap_override=gap, check_walk_corridor=check_walk_corridor)
        if err is None:
            return self.place(kind, x, z, turn, "map", "osm_node", name=osm_id, gap=gap, check_walk_corridor=check_walk_corridor) is not None
        # Only snap when the raw OSM node was mis-geocoded onto the carriageway.
        if err[0] == "on_lane" and near is not None:
            lane, ls, s, _ = near
            got = self._outer_kerb(lane, ls, s)
            if got is not None and math.hypot(got[0] - x, got[1] - z) <= 2.5:
                sturn = facing((-got[3][0], -got[3][1])) if kind in ("lamp", "bench", "bin", "hydrant") else turn
                idx = self.place(kind, got[0], got[1], sturn, "map", "osm_node_snapped", name=osm_id, gap=gap, check_walk_corridor=check_walk_corridor, record_drop=False)
                if idx is not None:
                    return True
        self._drop(kind, "map", "osm_node", err[0], x, z, name=osm_id, detail=err[1])
        return False

    def _lane_for_sign(self, sign_key, x, z, tags, osm_id, near):
        """The lane whose drivers a mapped sign is for.

        Beside the road that is the nearest lane. On the line of the road, where maps put most of them, every
        direction is as near as the other: `direction` decides, and without it STOP and GIVE WAY are for those
        who have the nearest end of a lane before them.
        """
        nid = osm_id[5:]
        on = [k for k, nodes in self.osm.ways.items() if nid in nodes and "highway" in self.osm.tags.get(k, {})]
        if near is None or not on:
            return near
        said = tags.get("direction") or tags.get("traffic_sign:direction") or ""
        ahead = None
        if said in ("forward", "backward"):
            nodes = [n for n in self.osm.ways[on[0]] if n in self.osm.at]
            k = nodes.index(nid) if nid in nodes else 0
            a, b = self.osm.at[nodes[max(k - 1, 0)]], self.osm.at[nodes[min(k + 1, len(nodes) - 1)]]
            ahead = _unit((b[0] - a[0], b[1] - a[1]))
            if ahead and said == "backward":
                ahead = (-ahead[0], -ahead[1])
        here, best = Point(x, z), None
        reach = near[1].distance(here) + 6.0
        for i in self.lane_tree.query(here.buffer(reach)):
            lane, ls, _ = self.lanes[int(i)]
            if ls.distance(here) > reach:
                continue
            s = ls.project(here)
            way = self._lane_way_at(ls, s)
            if way is None or (ahead and way[0] * ahead[0] + way[1] * ahead[1] < 0.7):
                continue
            left = ls.length - s if not ahead and sign_key in ("stop", "give_way") else 0.0
            rank = (round(left, 2), round(ls.distance(here), 2), str(lane["id"]))
            if best is None or rank < best[0]:
                best = (rank, (lane, ls, s, way))
        return best[1] if best else near

    def _signed(self, kinds, x, z, way, within):
        """True if the map already has one of these signs here for drivers going this way."""
        return any(k in kinds and math.hypot(x - mx, z - mz) < within and way[0] * mw[0] + way[1] * mw[1] > 0.7 for k, mx, mz, mw in self.mapped_signs)

    def _forget_tries(self, mark, placed):
        """Several spots are tried for one thing: once it stands nothing was dropped, else it was dropped once."""
        for rec in self.dropped[mark if placed else mark + 1:]:
            self.dropped_counts[rec["reason"]] -= 1
        del self.dropped[mark if placed else mark + 1:]
        self.dropped_counts = +self.dropped_counts

    def _place_mapped_sign(self, sign_key, val, x, z, near, osm_id):
        near = self._lane_for_sign(sign_key, x, z, self.osm.tags.get(osm_id, {}), osm_id, near)
        if near is None:
            self._drop("post", "map", f"osm_sign:{sign_key}", "no_lane", x, z, name=osm_id)
            return
        lane, ls, s, way = near
        got = self._outer_kerb(lane, ls, s)
        if got is not None:
            fx, fz, way, _, _, _ = got
            if self._place_sign_post([(sign_key, val, None)], fx, fz, facing((-way[0], -way[1])), "map", f"osm_sign:{sign_key}", lane=lane, ls=ls, s=s, name=osm_id):
                self.mapped_signs.append((sign_key, fx, fz, way))
        else:
            self._drop("post", "map", f"osm_sign:{sign_key}", "no_kerb", x, z, name=osm_id)

    def _place_mapped_signals(self, x, z, osm_id):
        """Place traffic signal posts on approaching outer kerbs for a mapped signalised intersection."""
        if not self.lane_tree:
            return
        seen = []
        for k in self.lane_tree.query(Point(x, z).buffer(14.0)):
            lane, ls, _ = self.lanes[int(k)]
            if ls.distance(Point(x, z)) > 12.0 or ls.length < 5.0:
                continue
            s = ls.project(Point(x, z))
            got = self._outer_kerb(lane, ls, max(s - 2.5, 0.8))
            if got is None:
                continue
            fx, fz, way, _, _, _ = got
            if any(way[0] * w[0] + way[1] * w[1] > 0.7 and math.hypot(fx - ox, fz - oz) < 7.0 for ox, oz, w in seen):
                continue
            seen.append((fx, fz, way))
            self.place("signal", fx, fz, facing((-way[0], -way[1])), "map", "traffic_signals", name=osm_id, gap=1.5)

    def _place_bus_stop(self, x, z, tags, label, osm_id):
        """Place a mapped bus stop (shelter/bench/bin if tagged) and derive its stop pole + sign plate."""
        if not self.lane_tree:
            self._drop("bus_stop", "map", "osm_bus_stop", "no_lane", x, z, name=label or osm_id)
            return
        # Find the lane whose kerb side is closest to the bus stop node.
        best = None
        for k in self.lane_tree.query(Point(x, z).buffer(18.0)):
            lane, ls, _ = self.lanes[int(k)]
            if ls.length < 4.0:
                continue
            s = min(max(ls.project(Point(x, z)), 1.0), ls.length - 1.0)
            got = self._outer_kerb(lane, ls, s, float(self.std["clearances"]["kerb_offset_m"]))
            if got is None:
                continue
            d = math.hypot(got[0] - x, got[1] - z)
            if best is None or d < best[0]:
                best = (d, lane, ls, s, got)
        if best is None:
            self._drop("bus_stop", "map", "osm_bus_stop", "no_kerb", x, z, name=label or osm_id)
            return

        _, lane, ls, s, (kx_off, kz_off, way, outer, kx, kz) = best
        face_road = facing((-outer[0], -outer[1]))
        rules = self.std["rules"]

        # Optional shelter behind the kerb (needs deep pavement so walkway stays clear).
        sheltered = False
        if tags.get("shelter") == "yes":
            shelter_off = 1.65
            sx, sz = kx + outer[0] * shelter_off, kz + outer[1] * shelter_off
            if self.place("shelter", sx, sz, face_road, "map", "bus_shelter", name=label or osm_id, gap=0.45) is not None:
                sheltered = True

        # Derived bus stop pole + sign plate + route plaque.
        if rules.get("bus_stop_derive_pole", True):
            stop_label = label or self.std.get("language", {}).get("default_stop_name", "BUS STOP")
            routes = tags.get("route_ref", self.std.get("language", {}).get("default_routes", ""))
            bus_cell = sign_draw.draw_sign(self.sheet, "bus_stop")
            plate_cell = sign_draw.draw_bus_plate(self.sheet, stop_label, routes)
            pole_placed, mark = False, len(self.dropped)
            for shift in (2.4, -2.4, 0.0, 3.8, -3.8):
                ps = min(max(s + shift, 0.8), max(ls.length - 0.8, 0.8))
                pgot = self._outer_kerb(lane, ls, ps)
                if pgot is None:
                    continue
                if self._place_sign_post(
                    [("bus_stop", None, bus_cell), ("bus_plate", None, plate_cell)],
                    pgot[0], pgot[1], facing((-pgot[2][0], -pgot[2][1])),
                    "derived", "bus_stop_pole", lane=lane, ls=ls, s=ps, name=stop_label, double_sided=True, gap=0.35,
                ):
                    pole_placed = True
                    break
            self._forget_tries(mark, pole_placed)
            if not pole_placed and len(self.dropped) == mark:
                self._drop("post", "derived", "bus_stop_pole", "no_space", kx_off, kz_off, name=stop_label)

        # Optional bench & bin at the bus stop.
        if tags.get("bench") == "yes" and not sheltered:
            bx, bz = kx + outer[0] * 1.15 - way[0] * 1.5, kz + outer[1] * 1.15 - way[1] * 1.5
            self.place("bench", bx, bz, face_road, "map", "bus_stop_bench", name=label or osm_id, gap=0.35)
        if tags.get("bin") == "yes" or (rules.get("bus_stop_derive_bin", False) and sheltered):
            src = "map" if tags.get("bin") == "yes" else "derived"
            for shift in (-2.5, 3.2, -3.6):
                bs = min(max(s + shift, 0.8), max(ls.length - 0.8, 0.8))
                bgot = self._outer_kerb(lane, ls, bs)
                if bgot is not None and self.place("bin", bgot[0], bgot[1], face_road, src, "bus_stop_bin", name=label or osm_id, gap=0.35, record_drop=False) is not None:
                    break

    # --- 2. Derived furniture from street network & country rules ---

    def derive_junction_signs(self):
        """Derive give-way/stop signs at unsignalled minor-to-major junctions, and no-entry at one-way exits."""
        rules = self.std["rules"]
        minor_sign = rules.get("minor_junction_sign", "give_way")
        before_m = float(rules.get("minor_junction_before_m", 2.2))

        by_id = {r["id"]: r for r in self.all_lanes}
        lane_lookup = {lane["id"]: (lane, ls) for lane, ls, _ in self.lanes}

        # Group turns by junction.
        junctions = {}
        for turn, _, _ in self.turns:
            junctions.setdefault(turn["junction"], []).append(turn)

        for jid, jturns in sorted(junctions.items()):
            # Skip signalised junctions.
            if any(t.get("phase", -1) >= 0 for t in jturns):
                continue
            incoming_ids = sorted({t["from"] for t in jturns if t["from"] in lane_lookup})
            if len(incoming_ids) < 2:
                continue
            incoming = [lane_lookup[lid] for lid in incoming_ids]
            max_rank = max(l["rank"] for l, _ in incoming)

            # Minor roads (strictly lower rank than major road at this junction) get give-way / stop.
            seen_roads = set()
            for lane, ls in incoming:
                if lane["rank"] >= max_rank or lane["road"] in seen_roads or ls.length < 3.0:
                    continue
                seen_roads.add(lane["road"])
                end, heading = ls.interpolate(ls.length), self._lane_way_at(ls, ls.length)
                if heading and self._signed(("stop", "give_way"), end.x, end.y, heading, 35.0):
                    continue
                # Place on outer kerb just before the stop line, facing oncoming drivers on this minor road.
                placed, mark = False, len(self.dropped)
                for s, fx, fz, way, _ in self._try_along_lane(lane, ls, max(ls.length - before_m, 0.8), (0.0, -1.5, -3.0)):
                    if self._place_sign_post(
                        [(minor_sign, None, None)], fx, fz, facing((-way[0], -way[1])),
                        "derived", "minor_junction", lane=lane, ls=ls, s=s, name=lane.get("name", ""),
                    ):
                        placed = True
                        break
                self._forget_tries(mark, placed)
                if not placed and len(self.dropped) == mark:
                    end = ls.interpolate(max(ls.length - before_m, 0.5))
                    self._drop("post", "derived", "minor_junction", "no_kerb_or_blocked", end.x, end.y, name=lane.get("name", ""))

            # One-way exits: a road with incoming lanes into the junction and NO outgoing lanes from the junction.
            if rules.get("oneway_no_entry", True):
                out_roads = {by_id[t["next"][0]]["road"] for t in jturns if t.get("next") and t["next"][0] in by_id}
                for lane, ls in incoming:
                    if lane["road"] in out_roads or ls.length < 4.0:
                        continue
                    # Only derive once per one-way exit road at this junction.
                    key = ("oneway", jid, lane["road"])
                    if key in seen_roads:
                        continue
                    seen_roads.add(key)
                    # A driver trying to enter this one-way street the wrong way travels along `-way`,
                    # so their outer kerb is on the opposite side (`flip=True`) and the no-entry sign faces `+way`.
                    s_end = max(ls.length - 1.5, 0.8)
                    got = self._outer_kerb(lane, ls, s_end, flip=True) or self._outer_kerb(lane, ls, s_end, flip=False)
                    if got is not None:
                        fx, fz, way, _, _, _ = got
                        self._place_sign_post(
                            [("no_entry", None, None)], fx, fz, facing(way),
                            "derived", "oneway_exit", name=lane.get("name", ""),
                        )

    def derive_speed_signs(self):
        """Derive speed limit signs after junctions on major/speed-tagged streets."""
        rules = self.std["rules"]
        speed_classes = set(rules.get("speed_classes", []))
        after_m = float(rules.get("speed_after_junction_m", 10.0))
        repeat_m = float(rules.get("speed_repeat_m", 160.0))
        unit = self.std.get("speed_unit", "km/h")

        placed_at = [(x, z, way) for kind, x, z, way in self.mapped_signs if kind == "speed_limit"]
        for lane, ls, _ in self.lanes:
            if ls.length < after_m + 4.0:
                continue
            wtags = self._way_tags_for(lane, ls)
            explicit_speed = _parse_speed(wtags.get("maxspeed", ""), unit)
            if explicit_speed is None and lane["kind"] not in speed_classes:
                continue
            # Lane speed in network.json is in m/s; convert to country's unit.
            speed_val = explicit_speed if explicit_speed is not None else _parse_speed(f"{lane['speed'] * 3.6:.1f} km/h", unit)
            if not speed_val:
                continue

            # Deduplicate near already-placed speed signs facing the same direction.
            p0 = ls.interpolate(after_m)
            way0 = self._lane_way_at(ls, after_m)
            if way0 is None:
                continue
            if any(
                math.hypot(p0.x - ax, p0.y - az) < repeat_m and (way0[0] * aw[0] + way0[1] * aw[1]) > 0.7
                for ax, az, aw in placed_at
            ):
                continue

            mark, before = len(self.dropped), len(placed_at)
            for s, fx, fz, way, _ in self._try_along_lane(lane, ls, after_m, (0.0, 2.5, -2.5, 5.0)):
                if self._place_sign_post(
                    [("speed_limit", speed_val, None)], fx, fz, facing((-way[0], -way[1])),
                    "derived", "speed_after_junction", lane=lane, ls=ls, s=s, name=lane.get("name", ""),
                ):
                    placed_at.append((fx, fz, way))
                    break
            self._forget_tries(mark, len(placed_at) > before)

    def derive_crossing_signs(self):
        """Derive pedestrian crossing signs ahead of marked crossings on qualifying streets."""
        rules = self.std["rules"]
        classes = set(rules.get("crossing_classes", []))
        before_m = float(rules.get("crossing_sign_before_m", 2.0))
        if not self.lane_tree:
            return

        for osm_id, tags, x, z in self.crossings_pts:
            if tags.get("crossing") in ("unmarked", "traffic_signals") or tags.get("crossing:markings") == "no":
                continue
            seen = []
            for k in self.lane_tree.query(Point(x, z).buffer(9.0)):
                lane, ls, _ = self.lanes[int(k)]
                if lane["kind"] not in classes or ls.distance(Point(x, z)) > 7.5 or ls.length < 6.0:
                    continue
                s0 = ls.project(Point(x, z))
                # Place outside the crossing exclusion zone, upstream of the crosswalk!
                clear_s = s0 - max(before_m, float(self.std["clearances"]["crossing_clear_m"]) + 0.5)
                if clear_s < 0.8:
                    continue
                if self._signed(("crossing",), x, z, self._lane_way_at(ls, s0) or (0.0, 0.0), 30.0):
                    continue
                mark, before = len(self.dropped), len(seen)
                for s, fx, fz, way, _ in self._try_along_lane(lane, ls, clear_s, (0.0, -1.5, -3.0)):
                    if any(way[0] * w[0] + way[1] * w[1] > 0.7 and math.hypot(fx - ox, fz - oz) < 7.0 for ox, oz, w in seen):
                        break
                    if self._place_sign_post(
                        [("crossing", None, None)], fx, fz, facing((-way[0], -way[1])),
                        "derived", "crossing_sign", lane=lane, ls=ls, s=s, name=osm_id,
                    ):
                        seen.append((fx, fz, way))
                        break
                self._forget_tries(mark, len(seen) > before)

    def derive_street_names(self):
        """Derive street nameplates at junctions of named streets."""
        rules = self.std["rules"]
        if not rules.get("street_names_at_junctions", True):
            return
        repeat_m = float(rules.get("street_name_repeat_m", 90.0))
        by_name = {}
        for lane, ls, _ in self.lanes:
            if lane.get("name") and ls.length >= 12.0:
                by_name.setdefault(lane["name"], []).append((lane, ls))

        for sname, group in sorted(by_name.items()):
            cell = sign_draw.draw_street_name(self.sheet, sname)
            spots = []
            for lane, ls in group:
                for s0 in (3.5, ls.length - 3.5):
                    p = ls.interpolate(s0)
                    if any(math.hypot(p.x - ox, p.y - oz) < repeat_m for ox, oz in spots):
                        continue
                    mark, before = len(self.dropped), len(spots)
                    for s, fx, fz, way, outer in self._try_along_lane(lane, ls, s0, (0.0, 2.0, -2.0)):
                        if self._place_sign_post(
                            [("street_name", None, cell)], fx, fz, facing((-outer[0], -outer[1])),
                            "derived", "street_name", name=sname, double_sided=True, gap=0.4,
                        ):
                            spots.append((fx, fz))
                            break
                    self._forget_tries(mark, len(spots) > before)

    def derive_lamps(self):
        """Derive street lamps along lit streets by road class, skipping where mapped lamps already exist."""
        lamp_rules = self.std["rules"].get("lamps", {})
        existing = [row["at"] for k in ("lamp", "lamp_low") for row in self.items.get(k, [])]
        for lane, ls, _ in self.lanes:
            rule = lamp_rules.get(lane["kind"])
            if not rule or ls.length < 12.0:
                continue
            wtags = self._way_tags_for(lane, ls)
            if wtags.get("lit") == "no":
                continue
            first, last = np.asarray(ls.coords[0]), np.asarray(ls.coords[-1])
            if int(rule.get("sides", 2)) == 1 and float((last - first) @ np.array([0.7, -0.71])) < 0:
                continue
            every = float(rule["every"])
            off = float(rule.get("off", self.std["clearances"]["kerb_offset_m"]))
            kind = rule["kind"]
            for s0 in np.arange(every * 0.35, ls.length - 3.5, every):
                placed = False
                first_fail = None
                for s, fx, fz, way, outer in self._try_along_lane(lane, ls, s0, (0.0, 2.2, -2.2, 4.0), off=off):
                    if any(math.hypot(fx - ex, fz - ez) < every * 0.55 for ex, _, ez in existing):
                        placed = True
                        break
                    turn = facing((-outer[0], -outer[1]))
                    if self.place(kind, fx, fz, turn, "derived", "street_lighting", name=lane.get("name", ""), gap=1.2, record_drop=False) is not None:
                        existing.append([fx, 0.0, fz])
                        placed = True
                        break
                    if first_fail is None:
                        err = self._validate(kind, fx, fz, turn, gap_override=1.2)
                        if err:
                            first_fail = (err[0], err[1], fx, fz)
                if not placed and first_fail is not None:
                    self._drop(kind, "derived", "street_lighting", first_fail[0], first_fail[2], first_fail[3], name=lane.get("name", ""), detail=first_fail[1])

    def derive_hydrants(self):
        """Derive urban fire hydrants along qualifying streets where none is mapped nearby."""
        rule = self.std["rules"].get("hydrants")
        if not rule:
            return
        every = float(rule["every"])
        classes = set(rule.get("classes", []))
        off = float(rule.get("off", self.std["clearances"]["kerb_offset_m"]))
        existing = [row["at"] for row in self.items.get("hydrant", [])]

        for lane, ls, _ in self.lanes:
            if lane["kind"] not in classes or ls.length < 20.0:
                continue
            for s0 in np.arange(every * 0.4, ls.length - 5.0, every):
                placed = False
                first_fail = None
                for s, fx, fz, way, outer in self._try_along_lane(lane, ls, s0, (0.0, 2.5, -2.5), off=off):
                    if any(math.hypot(fx - ex, fz - ez) < every * 0.65 for ex, _, ez in existing):
                        placed = True
                        break
                    turn = facing((-outer[0], -outer[1]))
                    if self.place("hydrant", fx, fz, turn, "derived", "hydrant_spacing", name=lane.get("name", ""), gap=0.6, record_drop=False) is not None:
                        existing.append([fx, 0.0, fz])
                        placed = True
                        break
                    if first_fail is None:
                        err = self._validate("hydrant", fx, fz, turn, gap_override=0.6)
                        if err:
                            first_fail = (err[0], err[1], fx, fz)
                if not placed and first_fail is not None:
                    self._drop("hydrant", "derived", "hydrant_spacing", first_fail[0], first_fail[2], first_fail[3], name=lane.get("name", ""), detail=first_fail[1])

    def derive_benches_and_bins(self):
        """Derive benches and litter bins on wide pavements where clear walking width remains ample."""
        bench_rule = self.std["rules"].get("benches")
        bin_rule = self.std["rules"].get("bins")
        existing_benches = [row["at"] for row in self.items.get("bench", [])]
        existing_bins = [row["at"] for row in self.items.get("bin", [])]

        for lane, ls, _ in self.lanes:
            if lane["kind"] not in ("primary", "secondary", "tertiary", "residential") or ls.length < 25.0:
                continue
            if bench_rule:
                every = float(bench_rule["every"])
                off = float(bench_rule.get("off", 1.1))
                for s0 in np.arange(every * 0.5, ls.length - 6.0, every):
                    placed = False
                    first_fail = None
                    for s, fx, fz, way, outer in self._try_along_lane(lane, ls, s0, (0.0, 2.5, -2.5), off=off):
                        if any(math.hypot(fx - ex, fz - ez) < every * 0.6 for ex, _, ez in existing_benches):
                            placed = True
                            break
                        turn = facing((-outer[0], -outer[1]))
                        if self.place("bench", fx, fz, turn, "derived", "wide_pavement_seating", name=lane.get("name", ""), gap=0.8, record_drop=False) is not None:
                            existing_benches.append([fx, 0.0, fz])
                            placed = True
                            break
                        if first_fail is None:
                            err = self._validate("bench", fx, fz, turn, gap_override=0.8)
                            if err:
                                first_fail = (err[0], err[1], fx, fz)
                    if not placed and first_fail is not None:
                        self._drop("bench", "derived", "wide_pavement_seating", first_fail[0], first_fail[2], first_fail[3], name=lane.get("name", ""), detail=first_fail[1])
            if bin_rule:
                every = float(bin_rule["every"])
                off = float(bin_rule.get("off", 0.6))
                for s0 in np.arange(every * 0.3, ls.length - 5.0, every):
                    placed = False
                    first_fail = None
                    for s, fx, fz, way, outer in self._try_along_lane(lane, ls, s0, (0.0, 2.0, -2.0), off=off):
                        if any(math.hypot(fx - ex, fz - ez) < every * 0.6 for ex, _, ez in existing_bins):
                            placed = True
                            break
                        turn = facing((-outer[0], -outer[1]))
                        if self.place("bin", fx, fz, turn, "derived", "kerb_bin", name=lane.get("name", ""), gap=0.6, record_drop=False) is not None:
                            existing_bins.append([fx, 0.0, fz])
                            placed = True
                            break
                        if first_fail is None:
                            err = self._validate("bin", fx, fz, turn, gap_override=0.6)
                            if err:
                                first_fail = (err[0], err[1], fx, fz)
                    if not placed and first_fail is not None:
                        self._drop("bin", "derived", "kerb_bin", first_fail[0], first_fail[2], first_fail[3], name=lane.get("name", ""), detail=first_fail[1])

    def derive_drainage(self):
        """Derive flush carriageway manholes and kerb drains (non-blocking)."""
        mh_rule = self.std["rules"].get("manholes")
        dr_rule = self.std["rules"].get("drains")
        for lane, ls, _ in self.lanes:
            if ls.length < 18.0:
                continue
            if mh_rule:
                every = float(mh_rule["every"])
                for s in np.arange(every * 0.3, ls.length - 4.0, every):
                    p = ls.interpolate(s)
                    self.place("manhole", p.x, p.y, 0.0, "derived", "drainage_cover", allow_flush=True, record_drop=False)
            if dr_rule:
                every = float(dr_rule["every"])
                for s in np.arange(every * 0.4, ls.length - 4.0, every):
                    way = self._lane_way_at(ls, s)
                    if way is None:
                        continue
                    outer = (-way[1] * self.out_sign, way[0] * self.out_sign)
                    p = ls.interpolate(s)
                    d = float(lane["width"]) * 0.5 - 0.25
                    self.place("drain", p.x + outer[0] * d, p.y + outer[1] * d, facing((-outer[0], -outer[1])), "derived", "kerb_drain", allow_flush=True, record_drop=False)

    def solids(self):
        """Export solid collision footprints matching drawn upright items: boxes and rounds for footing.furnish()."""
        boxes, rounds = [], []
        for kind, rows in sorted(self.items.items()):
            style = self.std["styles"].get(kind, {})
            if style.get("flat", False):
                continue
            tall = float(style.get("height", style.get("high", 2.4)))
            if "box" in style:
                hx, hz = float(style["box"][0]), float(style["box"][1])
                for r in rows:
                    boxes.append([r["at"][0], r["at"][2], round(hx, 3), round(hz, 3), r["turn"], round(tall, 2)])
            else:
                rad = float(style.get("radius", 0.08))
                for r in rows:
                    rounds.append([r["at"][0], r["at"][2], round(rad, 3), round(tall, 2)])
        return {"boxes": boxes, "rounds": rounds}

    def run(self, out_dir):
        out_dir = Path(out_dir)
        out_dir.mkdir(parents=True, exist_ok=True)
        self.place_mapped()
        self.derive_junction_signs()
        self.derive_speed_signs()
        self.derive_crossing_signs()
        self.derive_street_names()
        self.derive_lamps()
        self.derive_hydrants()
        self.derive_benches_and_bins()
        self.derive_drainage()

        atlas_size, cells = self.sheet.save_webp(out_dir / "signs.bin")
        names = list(cells.keys())
        cell_idx = {n: i for i, n in enumerate(names)}

        packed_signs = [
            {**s, "cell_id": cell_idx[s["cell"]]}
            for s in self.signs
        ]
        solids = self.solids()

        # Summary counts split by source ('map' vs 'derived').
        by_source = Counter()
        for rows in self.items.values():
            for r in rows:
                by_source[r["source"]] += 1

        report = {
            "country": self.std["country"],
            "side": self.side,
            "counts": {k: len(v) for k, v in sorted(self.items.items())},
            "signs": len(packed_signs),
            "cables": len(self.cables),
            "solids": [len(solids["boxes"]), len(solids["rounds"])],
            "by_source": dict(by_source),
            "dropped_total": len(self.dropped),
            "dropped_counts": dict(sorted(self.dropped_counts.items())),
            "atlas_px": list(atlas_size),
        }

        payload = {
            "version": VERSION,
            "made": MADE,
            "country": self.std["country"],
            "name": self.std.get("name", self.std["country"]),
            "side": self.side,
            "styles": self.std["styles"],
            "seen": self.std["seen"],
            "night": self.std.get("night", {}),
            "set": self.items,
            "names": names,
            "cells": [[round(v, 6) for v in cells[n]] for n in names],
            "signs": packed_signs,
            "cables": self.cables,
            "solids": solids,
            "dropped": self.dropped,
            "dropped_counts": dict(sorted(self.dropped_counts.items())),
            "report": report,
        }
        (out_dir / "furniture.json").write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n")
        return report


def build(map_dir, town_dir, country, out_dir, overrides=None):
    std = sign_draw.load_standard(country)
    more = json.loads(Path(overrides).read_text()) if isinstance(overrides, (str, Path)) else overrides
    return Planner(map_dir, town_dir, std, more).run(out_dir)


def main():
    if len(sys.argv) not in (5, 6):
        raise SystemExit(__doc__)
    report = build(*sys.argv[1:])
    print(json.dumps(report, ensure_ascii=False))


if __name__ == "__main__":
    main()

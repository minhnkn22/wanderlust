extends RefCounted
## Builds a skinned driving harness for horses/ponies/mules (driving pad/saddle with
## mounted brass terrets, felt lining, bellyband/girth, shaft tugs, breast collar with
## wither strap, breeching with hip strap and crupper/backstrap, keeping the bridle and
## hiding the riding saddle and stirrups) and mounts guide rings (terrets) directly on
## an ox's wooden yoke.
##
## Uses the animal's own hide mesh, skeleton, Skin and tack.gdshader material (COLOR.a:
## 0.0 leather, 0.33 cloth, 0.66 wood, 1.0 metal) — one definition for drawn pad/yoke
## surfaces and live `terret(side)`, `terret_foot(side)`, `tug(side)` and `trace_anchor(side)`.
##
## Proportions (reference only, nothing copied):
## - Single-horse driving harness: https://en.wikipedia.org/wiki/Horse_harness,
##   https://www.ivccarriage.com/, https://www.harnessstuff.co.uk/
##   - Driving saddle/pad width: 0.105 * withers (~13–15 cm; published 7.5–15 cm / 3–6 in) [measured range]
##   - Terret ring inner diameter: 0.044 * withers (~55–66 mm; published 38–64 mm / 1.5–2.5 in) [measured range]
##   - Shaft tug inner diameter: 0.082 m (~3.2 in; published 51–102 mm / 2–4 in) [measured range]
##   - Breast collar width 0.062 * withers, girth 0.042 * withers, breeching 0.046 * withers [estimated]
## - Ox yoke and guide rings: https://www.tillersinternational.org/, https://www.oxhilldevons.com/
##   - Guide ring inner diameter 0.052 m mounted on top of the drawn yoke beam at x = +-0.145 m [estimated]

const LEATHER := 0.0
const CLOTH := 0.33
const WOOD := 0.66
const METAL := 1.0

const COL_LEATHER := Color(0.095, 0.052, 0.028)
const COL_PAD := Color(0.14, 0.075, 0.038)
const COL_CLOTH := Color(0.32, 0.27, 0.21)
const COL_METAL := Color(0.52, 0.40, 0.18)


class Builder:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var cols := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var per := 4

	func _init(weights_per_vert: int) -> void:
		per = weights_per_vert

	func add_vertex(p: Vector3, n: Vector3, c: Color, what: float, bw: Array) -> int:
		var idx := verts.size()
		verts.append(p)
		norms.append(n.normalized() if n.length_squared() > 1e-8 else Vector3.UP)
		uvs.append(Vector2.ZERO)
		uv2s.append(Vector2.ZERO)
		cols.append(Color(c.r, c.g, c.b, what))
		var total := 0.0
		for k in mini(per, bw.size()):
			total += float(bw[k][1])
		var inv := 1.0 / total if total > 1e-6 else 1.0
		for k in per:
			if k < bw.size():
				bones.append(int(bw[k][0]))
				weights.append(float(bw[k][1]) * inv)
			else:
				bones.append(0)
				weights.append(0.0)
		return idx

	func add_grid(rows: Array, row_bw: Array, col: Color, what: float) -> void:
		var nr := rows.size()
		if nr < 2: return
		var nc: int = (rows[0] as Array).size()
		if nc < 2: return
		var base := verts.size()
		for r in nr:
			var row: Array = rows[r]
			var bw: Array = row_bw[r]
			for c in nc:
				var p: Vector3 = row[c]
				var dr: Vector3 = (rows[mini(r + 1, nr - 1)][c] as Vector3) - (rows[maxi(r - 1, 0)][c] as Vector3)
				var dc: Vector3 = (row[mini(c + 1, nc - 1)] as Vector3) - (row[maxi(c - 1, 0)] as Vector3)
				var n := dr.cross(dc)
				add_vertex(p, n, col, what, bw)
		for r in nr - 1:
			for c in nc - 1:
				var i0 := base + r * nc + c
				var i1 := i0 + 1
				var i2 := i0 + nc
				var i3 := i2 + 1
				indices.append_array([i0, i2, i1, i1, i2, i3])

	## Flat strap lying on surface points `pts` with outward normals `ns`.
	func add_strap(pts: Array, ns: Array, bws: Array, width: float, thick: float, col: Color, what: float, shut := false, bed := 0.002) -> void:
		var n := pts.size()
		if n < 2: return
		var rows := []
		var row_bw := []
		var half := width * 0.5
		for i in n:
			var p: Vector3 = (pts[i] as Vector3) - (ns[i] as Vector3) * bed
			var nm: Vector3 = ns[i]
			var t: Vector3
			if shut:
				t = (pts[(i + 1) % n] as Vector3) - (pts[(i - 1 + n) % n] as Vector3)
			else:
				t = (pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)
			var side := t.cross(nm)
			if side.length_squared() < 1e-8: side = Vector3.RIGHT
			side = side.normalized()
			var th := thick + bed
			rows.append([
				p - side * half,
				p - side * (half * 0.86) + nm * th,
				p + nm * th,
				p + side * (half * 0.86) + nm * th,
				p + side * half,
			])
			row_bw.append(bws[i])
		if shut:
			rows.append(rows[0])
			row_bw.append(row_bw[0])
		add_grid(rows, row_bw, col, what)

	## Cylindrical tube / ring along points `pts`.
	func add_tube(pts: Array, radius: float, bws: Array, col: Color, what: float, sides := 8, shut := false) -> void:
		var n := pts.size()
		if n < 2: return
		var rows := []
		var row_bw := []
		for i in n:
			var p: Vector3 = pts[i]
			var t: Vector3
			if shut:
				t = (pts[(i + 1) % n] as Vector3) - (pts[(i - 1 + n) % n] as Vector3)
			else:
				t = (pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)
			t = t.normalized()
			var ref := Vector3.RIGHT if absf(t.dot(Vector3.BACK)) > 0.9 else Vector3.BACK
			var a := t.cross(ref).normalized()
			var b := t.cross(a).normalized()
			var ring := []
			for s in sides + 1:
				var ang := TAU * float(s) / float(sides)
				ring.append(p + (a * cos(ang) + b * sin(ang)) * radius)
			rows.append(ring)
			row_bw.append(bws[i])
		if shut:
			rows.append(rows[0])
			row_bw.append(row_bw[0])
		add_grid(rows, row_bw, col, what)

	## Copies only vertices referenced by `src`'s kept triangles into this builder.
	func copy_mesh(src: Mesh) -> void:
		if src == null or src.get_surface_count() == 0: return
		var arr := src.surface_get_arrays(0)
		var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var su: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var su2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var sc: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var sb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var sw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var si: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var s_per := sb.size() / maxi(1, sv.size())
		var remap := {}
		for t in si:
			if not remap.has(t):
				var new_i := verts.size()
				remap[t] = new_i
				verts.append(sv[t])
				norms.append(sn[t] if t < sn.size() else Vector3.UP)
				uvs.append(su[t] if t < su.size() else Vector2.ZERO)
				uv2s.append(su2[t] if t < su2.size() else Vector2.ZERO)
				cols.append(sc[t] if t < sc.size() else Color(0.1, 0.06, 0.03, 0.0))
				for k in per:
					if k < s_per:
						bones.append(sb[t * s_per + k])
						weights.append(sw[t * s_per + k])
					else:
						bones.append(0)
						weights.append(0.0)
			indices.append(int(remap[t]))

	func finish(format_flags: int) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format_flags & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		return out


class HideQuery:
	var tri_mesh := TriangleMesh.new()
	var verts: PackedVector3Array
	var tri_idx: PackedInt32Array
	var bones: PackedInt32Array
	var weights: PackedFloat32Array
	var per := 4
	var bind_map := {} # hide bind -> tack bind

	func _init(hide_mesh: Mesh, hide_skin: Skin, tack_skin: Skin, rig: Skeleton3D) -> void:
		var arr := hide_mesh.surface_get_arrays(0)
		verts = arr[Mesh.ARRAY_VERTEX]
		tri_idx = arr[Mesh.ARRAY_INDEX]
		bones = arr[Mesh.ARRAY_BONES]
		weights = arr[Mesh.ARRAY_WEIGHTS]
		per = bones.size() / maxi(1, verts.size())
		var faces := PackedVector3Array()
		faces.resize(tri_idx.size())
		for i in tri_idx.size():
			faces[i] = verts[tri_idx[i]]
		tri_mesh.create_from_faces(faces)
		var bone_to_tack := {}
		for bi in tack_skin.get_bind_count():
			var b := tack_skin.get_bind_bone(bi)
			if b < 0: b = rig.find_bone(tack_skin.get_bind_name(bi))
			if b >= 0: bone_to_tack[b] = bi
		for bi in hide_skin.get_bind_count():
			var b := hide_skin.get_bind_bone(bi)
			if b < 0: b = rig.find_bone(hide_skin.get_bind_name(bi))
			bind_map[bi] = int(bone_to_tack.get(b, 0))

	func weights_at_face(face_idx: int, p: Vector3) -> Array:
		var i0 := tri_idx[face_idx * 3]
		var i1 := tri_idx[face_idx * 3 + 1]
		var i2 := tri_idx[face_idx * 3 + 2]
		var v0 := verts[i0]
		var v1 := verts[i1]
		var v2 := verts[i2]
		# Nearest of the 3 face corners (clean and always well-conditioned on thin triangles).
		var best := i0
		var d0 := v0.distance_squared_to(p)
		var d1 := v1.distance_squared_to(p)
		var d2 := v2.distance_squared_to(p)
		if d1 < d0 and d1 <= d2: best = i1
		elif d2 < d0: best = i2
		var out := []
		for k in per:
			var w := weights[best * per + k]
			if w > 0.001:
				var tb := int(bind_map.get(bones[best * per + k], 0))
				out.append([tb, w])
		return out if not out.is_empty() else [[0, 1.0]]

	## Casts inward from `center + dir * far` toward `center` so we always hit the OUTERMOST hide surface.
	func outer_hit(center: Vector3, dir: Vector3, far: float) -> Dictionary:
		var d := dir.normalized()
		var hit := tri_mesh.intersect_segment(center + d * far, center)
		if hit.is_empty(): return {}
		var pos: Vector3 = hit.position
		var n: Vector3 = hit.normal
		if n.dot(d) < 0.0: n = -n
		return {"pos": pos, "normal": n.normalized(), "dist": (pos - center).dot(d), "bw": weights_at_face(int(hit.face_index), pos)}

	## Top-down hit onto dorsal hide at (x, z).
	func top_hit(x: float, z: float, y_top := 3.0, y_bot := 0.2) -> Dictionary:
		var hit := tri_mesh.intersect_segment(Vector3(x, y_top, z), Vector3(x, y_bot, z))
		if hit.is_empty(): return {}
		var pos: Vector3 = hit.position
		var n: Vector3 = hit.normal
		if n.y < 0.0: n = -n
		return {"pos": pos, "normal": n.normalized(), "bw": weights_at_face(int(hit.face_index), pos)}

	## Samples a cross-sectional ring around `center` in plane perpendicular to `plane_n`,
	## spanning angles [a0_deg..a1_deg] from `ref_dir`, spanning hollows cleanly like tack.py `round()`.
	func ring(center: Vector3, plane_n: Vector3, ref_dir: Vector3, a0_deg: float, a1_deg: float, count: int, off: float, far: float, fallback_bw: Array) -> Dictionary:
		var pn := plane_n.normalized()
		var u := (ref_dir - pn * ref_dir.dot(pn)).normalized()
		var v := pn.cross(u).normalized()
		var ways: Array[Vector3] = []
		var dists := PackedFloat32Array()
		var norms: Array[Vector3] = []
		var bws := []
		dists.resize(count)
		for i in count:
			var ang := deg_to_rad(lerpf(a0_deg, a1_deg, float(i) / float(maxi(1, count - 1))))
			var w := (u * cos(ang) + v * sin(ang)).normalized()
			ways.append(w)
			var h := outer_hit(center, w, far)
			if h.is_empty():
				dists[i] = NAN
				norms.append(w)
				bws.append(fallback_bw)
			else:
				dists[i] = float(h.dist)
				norms.append(((w * 0.55) + (h.normal as Vector3) * 0.45).normalized())
				bws.append(h.bw)
		# Fill any missed angles by nearest neighbour.
		for i in count:
			if is_nan(dists[i]):
				var fill := 0.16
				for step in range(1, count):
					if i - step >= 0 and not is_nan(dists[i - step]):
						fill = dists[i - step]
						break
					if i + step < count and not is_nan(dists[i + step]):
						fill = dists[i + step]
						break
				dists[i] = fill
		# Taut strap bridges local hollows (moving-average max, matching tack.py).
		var pts := []
		for i in count:
			var avg := 0.0
			for d in range(-2, 3):
				avg += dists[clampi(i + d, 0, count - 1)]
			var r := maxf(dists[i], avg / 5.0) + off
			pts.append(center + ways[i] * r)
		return {"pts": pts, "norms": norms, "bws": bws}


static func _blend_bw(a: Array, wa: float, b: Array, wb: float) -> Array:
	var acc := {}
	for row in a:
		var id := int(row[0])
		acc[id] = float(acc.get(id, 0.0)) + float(row[1]) * wa
	for row in b:
		var id := int(row[0])
		acc[id] = float(acc.get(id, 0.0)) + float(row[1]) * wb
	var pairs := []
	for id in acc:
		if float(acc[id]) > 0.001:
			pairs.append([id, float(acc[id])])
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	if pairs.size() > 4: pairs.resize(4)
	var sum := 0.0
	for row in pairs: sum += float(row[1])
	if sum > 1e-6:
		for row in pairs: row[1] = float(row[1]) / sum
	return pairs if not pairs.is_empty() else [[0, 1.0]]


static func _bind_of(skin: Skin, rig: Skeleton3D, bone_name: String) -> int:
	var bid := rig.find_bone(bone_name)
	for bi in skin.get_bind_count():
		if skin.get_bind_bone(bi) == bid or skin.get_bind_name(bi) == bone_name:
			return bi
	return 0


## Splits connected components of `tack_mesh` to extract:
## - `bridle`: Head-only components for horses/ponies/mules (strips saddle, blanket, stirrups, riding straps, reins).
## - `ox_yoke`: Wooden yoke + under-throat bow/strap for ox (strips dangling rear trace stubs behind the yoke).
static func extract_driving_base(kind: String, tack_mesh: Mesh, skin: Skin, rig: Skeleton3D) -> Mesh:
	var out := ArrayMesh.new()
	var head_bind := _bind_of(skin, rig, "Head")
	for s in tack_mesh.get_surface_count():
		var rows := tack_mesh.surface_get_arrays(s)
		var at: PackedVector3Array = rows[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = rows[Mesh.ARRAY_COLOR]
		var sb: PackedInt32Array = rows[Mesh.ARRAY_BONES]
		var sw: PackedFloat32Array = rows[Mesh.ARRAY_WEIGHTS]
		var tri: PackedInt32Array = rows[Mesh.ARRAY_INDEX]
		var per := sb.size() / maxi(1, at.size())
		var up := PackedInt32Array(range(at.size()))
		var find := func(i: int) -> int:
			while up[i] != i:
				up[i] = up[up[i]]
				i = up[i]
			return i
		for t in range(0, tri.size(), 3):
			for k in [1, 2]:
				var a: int = find.call(tri[t])
				var b: int = find.call(tri[t + k])
				if a != b: up[b] = a
		var comps := {}
		for i in at.size():
			var r: int = find.call(i)
			if not comps.has(r): comps[r] = []
			comps[r].append(i)
		var keep := {}
		if kind == "ox":
			# Keep wooden yoke and throat strap; strip only the dangling rear stub ropes (extend past z > -0.10).
			var wood_max_z := -INF
			for i in at.size():
				if absf(cols[i].a - WOOD) < 0.12:
					wood_max_z = maxf(wood_max_z, at[i].z)
			for r: int in comps:
				var max_z := -INF
				var has_wood := false
				for i: int in comps[r]:
					max_z = maxf(max_z, at[i].z)
					if absf(cols[i].a - WOOD) < 0.12: has_wood = true
				if has_wood or max_z < wood_max_z + 0.16:
					keep[r] = true
		else:
			# Keep bridle/bit components (every vertex weighted >= 90% to Head; excludes reins and saddle/straps).
			for r: int in comps:
				var head_count := 0
				var total: int = (comps[r] as Array).size()
				for i: int in comps[r]:
					var hw := 0.0
					for k in per:
						if sb[i * per + k] == head_bind: hw += sw[i * per + k]
					if hw > 0.9: head_count += 1
				if head_count == total and total > 0:
					keep[r] = true
		var kept_tri := PackedInt32Array()
		for t in range(0, tri.size(), 3):
			if keep.has(find.call(tri[t])):
				kept_tri.append_array([tri[t], tri[t + 1], tri[t + 2]])
		rows[Mesh.ARRAY_INDEX] = kept_tri
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rows, [], {}, tack_mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return out


## Adds a metal terret pedestal + upright loop seated directly on `foot` along outward normal `up_dir`.
## Returns the ring center point (where the driving rein threads through).
static func _add_terret(b: Builder, foot: Vector3, up_dir: Vector3, ring_r: float, wire_r: float, bw: Array) -> Vector3:
	var n := up_dir.normalized()
	# Pedestal post embedded 3 mm into pad/yoke surface so it sits flush with zero gap.
	var post_h := maxf(0.010, wire_r * 2.0)
	var base := foot - n * 0.003
	var neck := foot + n * post_h
	b.add_tube([base, foot + n * (post_h * 0.5), neck], wire_r * 1.45, [bw, bw, bw], COL_METAL, METAL, 8, false)
	# Small flange washer sitting directly on the pad/yoke top surface.
	var ref := Vector3.BACK if absf(n.dot(Vector3.BACK)) < 0.9 else Vector3.RIGHT
	var ax := n.cross(ref).normalized()
	var az := ax.cross(n).normalized()
	var flange_pts := []
	var flange_bw := []
	for i in 10:
		var ang := TAU * float(i) / 10.0
		flange_pts.append(foot + n * 0.002 + (ax * cos(ang) + az * sin(ang)) * (wire_r * 1.85))
		flange_bw.append(bw)
	b.add_tube(flange_pts, wire_r * 0.65, flange_bw, COL_METAL, METAL, 5, true)
	# Upright terret ring in XY plane (oriented transversely so rein runs straight through along Z).
	var center := neck + n * ring_r
	var r_side := n.cross(Vector3.BACK)
	if r_side.length_squared() < 1e-6: r_side = Vector3.RIGHT
	r_side = r_side.normalized()
	var ring_pts := []
	var ring_bw := []
	const RING_SEGS := 16
	for i in RING_SEGS:
		var ang := TAU * float(i) / float(RING_SEGS)
		ring_pts.append(center + (r_side * cos(ang) + n * sin(ang)) * ring_r)
		ring_bw.append(bw)
	b.add_tube(ring_pts, wire_r, ring_bw, COL_METAL, METAL, 6, true)
	return center


## Precomputes fast skinning entries [[bone_idx: int, bind_pose * pt: Vector3, weight: float], ...]
## so runtime queries (terret, tug, trace, spine_profile) avoid bind-table lookups every frame.
static func _bake_skin(pt: Vector3, bw: Array, skin: Skin, rig: Skeleton3D) -> Array:
	var out := []
	for row in bw:
		var bind := int(row[0])
		var bone := skin.get_bind_bone(bind)
		if bone < 0: bone = rig.find_bone(skin.get_bind_name(bind))
		if bone < 0: continue
		out.append([bone, skin.get_bind_pose(bind) * pt, float(row[1])])
	return out


## Builds and returns the cached driving harness mesh and exact rest-space anchor points.
## Set `pair = true` for a team of two abreast on a central pole (omits single-horse shaft tugs).
static func build(kind: String, hide_mesh: Mesh, hide_skin: Skin, tack_mesh: Mesh, tack_skin: Skin, rig: Skeleton3D, me: Dictionary, pair := false) -> Dictionary:
	var s := float(me.withers)
	var fmt: int = tack_mesh.surface_get_format(0)
	var per := 8 if (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0 else 4
	var b := Builder.new(per)
	var base_mesh := extract_driving_base(kind, tack_mesh, tack_skin, rig)
	b.copy_mesh(base_mesh)

	var hq := HideQuery.new(hide_mesh, hide_skin, tack_skin, rig)
	var body_bind := _bind_of(tack_skin, rig, "Body")
	var chest_bind := _bind_of(tack_skin, rig, "Chest")
	var pelvis_bind := _bind_of(tack_skin, rig, "Pelvis")
	var neck1_bind := _bind_of(tack_skin, rig, "Neck1")
	var body_bw := [[body_bind, 1.0]]
	var chest_bw := [[chest_bind, 1.0]]
	var pad_bw := [[body_bind, 0.55], [chest_bind, 0.45]]
	var rest := func(bn: String) -> Vector3: return rig.get_bone_global_rest(rig.find_bone(bn)).origin

	# Sample true dorsal hide profile along midline (used by reins.gd for smooth local clearance).
	var chest_rest: Vector3 = rest.call("Chest")
	var body_rest: Vector3 = rest.call("Body")
	var neck1_rest: Vector3 = rest.call("Neck1")
	var spine_z_from := chest_rest.z - 0.24 * s
	var spine_z_to := float(me.rump) - 0.02 * s
	var spine_samples := []
	const SPINE_N := 6
	for i in SPINE_N:
		var z := lerpf(spine_z_from, spine_z_to, float(i) / float(SPINE_N - 1))
		var th := hq.top_hit(0.0, z, s * 2.2, s * 0.4)
		var pt := Vector3(0.0, float(me.back), z)
		var bw := body_bw
		if not th.is_empty():
			pt = th.pos
			bw = th.bw
		# Also measure barrel half-width near the upper back at this Z.
		var side_h := hq.outer_hit(Vector3(0.0, pt.y - 0.12 * s, z), Vector3.RIGHT, 0.55 * s)
		var hw := absf((side_h.pos as Vector3).x) if not side_h.is_empty() else float(me.width) * 0.45
		spine_samples.append({"pt": pt, "bw": bw, "fast": _bake_skin(pt, bw, tack_skin, rig), "hw": hw})

	var terret_foot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var terret_center: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var terret_bw: Array = [pad_bw, pad_bw]
	var tug_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var tug_bw: Array = [body_bw, body_bw]
	var trace_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var trace_bw: Array = [chest_bw, chest_bw]
	var pad_surface_pts := []

	if kind == "ox":
		# Sample the actual drawn wooden yoke surface (COLOR.a ~ WOOD) at x = +-0.145 m.
		var arr := base_mesh.surface_get_arrays(0)
		var tv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var tc: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var tb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var tw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var t_per := tb.size() / maxi(1, tv.size())
		var yoke_bw := [[neck1_bind, 0.5], [chest_bind, 0.5]]
		var tx := 0.145 * (s / 1.28)
		var ring_r := 0.026
		var wire_r := 0.0052
		for idx in 2:
			var sd := -1.0 if idx == 0 else 1.0
			var best_y := -INF
			var best_v := Vector3(sd * tx, s, neck1_rest.z)
			var best_i := -1
			var end_x := 0.0
			var end_v := Vector3(sd * 0.28 * s, s * 0.82, neck1_rest.z)
			for i in tv.size():
				if absf(tc[i].a - WOOD) >= 0.12: continue
				if absf(tv[i].x - sd * tx) < 0.026 and tv[i].y > best_y:
					best_y = tv[i].y
					best_v = tv[i]
					best_i = i
				if tv[i].x * sd > end_x:
					end_x = tv[i].x * sd
					end_v = tv[i]
			var bw := yoke_bw
			if best_i >= 0:
				var read_bw := []
				for k in t_per:
					if tw[best_i * t_per + k] > 0.001:
						read_bw.append([tb[best_i * t_per + k], tw[best_i * t_per + k]])
				if not read_bw.is_empty(): bw = read_bw
			var up_n := Vector3(sd * 0.22, 0.975, 0.0).normalized()
			terret_foot[idx] = best_v
			terret_bw[idx] = bw
			terret_center[idx] = _add_terret(b, best_v, up_n, ring_r, wire_r, bw)
			pad_surface_pts.append({"pt": best_v, "bw": bw})
			# Trace and shaft-tug anchors at the outer ends of the wooden yoke.
			trace_at[idx] = end_v + Vector3(0.0, 0.015, 0.02)
			trace_bw[idx] = bw
			tug_at[idx] = Vector3(sd * (float(me.width) * 0.5 + 0.07), body_rest.y - 0.06 * s, chest_rest.z)
			tug_bw[idx] = body_bw
	else:
		# Single-horse / pair driving harness: pad, felt lining, terrets, girth, shaft tugs,
		# breast collar, wither strap, breeching, hip strap and backstrap/crupper.
		var chest_p: Vector3 = rest.call("Chest")
		var body_p: Vector3 = rest.call("Body")
		var pelvis_p: Vector3 = rest.call("Pelvis")
		var flhum_p: Vector3 = rest.call("FLHum")
		var hlthigh_p: Vector3 = rest.call("HLThigh")
		var tail_p: Vector3 = rest.call("Tail1")
		var z_pad := lerpf(chest_p.z, body_p.z, 0.12)
		var pad_center := Vector3(0.0, body_p.y - 0.02 * s, z_pad)
		var pad_thick := 0.022 * s
		var felt_thick := 0.008 * s
		var pad_w := 0.105 * s
		var felt_w := 0.155 * s

		# 1) Driving saddle felt lining + contoured leather driving pad over the back (-105..+105 deg).
		var pad_ring := hq.ring(pad_center, Vector3.BACK, Vector3.UP, -102.0, 102.0, 29, 0.005, 0.55 * s, pad_bw)
		var pad_bws := []
		for i in (pad_ring.pts as Array).size():
			pad_bws.append(_blend_bw(pad_ring.bws[i], 0.40, pad_bw, 0.60))
		b.add_strap(pad_ring.pts, pad_ring.norms, pad_bws, felt_w, felt_thick, COL_CLOTH, CLOTH, false, 0.001)
		var leather_pts := []
		var leather_norms := []
		var leather_bws := []
		for i in range(2, (pad_ring.pts as Array).size() - 2):
			var p: Vector3 = (pad_ring.pts[i] as Vector3) + (pad_ring.norms[i] as Vector3) * felt_thick
			leather_pts.append(p)
			leather_norms.append(pad_ring.norms[i])
			leather_bws.append(pad_bws[i])
		b.add_strap(leather_pts, leather_norms, leather_bws, pad_w, pad_thick, COL_PAD, LEATHER, false, 0.001)

		# 2) Brass terret rings seated directly on the drawn top surface of the driving pad.
		var tx := 0.088 * s
		var ring_r := clampf(0.022 * s, 0.024, 0.031)
		var wire_r := clampf(0.0044 * s, 0.0048, 0.0062)
		for idx in 2:
			var sd := -1.0 if idx == 0 else 1.0
			var best_i := 0
			var best_dx := INF
			for i in leather_pts.size():
				var dx := absf((leather_pts[i] as Vector3).x - sd * tx)
				if dx < best_dx:
					best_dx = dx
					best_i = i
			var n_pad: Vector3 = leather_norms[best_i]
			var foot: Vector3 = (leather_pts[best_i] as Vector3) + n_pad * pad_thick
			var bw: Array = leather_bws[best_i]
			terret_foot[idx] = foot
			terret_bw[idx] = bw
			terret_center[idx] = _add_terret(b, foot, n_pad, ring_r, wire_r, bw)
			pad_surface_pts.append({"pt": foot, "bw": bw})

		# 3) Bellyband / girth wrapping under the barrel from the driving pad ends.
		var girth_ring := hq.ring(Vector3(0.0, body_p.y - 0.04 * s, z_pad), Vector3.BACK, Vector3.DOWN, -112.0, 112.0, 31, 0.005, 0.58 * s, pad_bw)
		var girth_bws := []
		for i in (girth_ring.pts as Array).size():
			girth_bws.append(_blend_bw(girth_ring.bws[i], 0.50, pad_bw, 0.50))
		b.add_strap(girth_ring.pts, girth_ring.norms, girth_bws, 0.042 * s, 0.006, COL_LEATHER, LEATHER, false, 0.001)

		# 4) Shaft tugs (leather loops on left & right flanks of the driving pad for single-horse cart shafts).
		var tug_r := 0.041 # inner diameter ~82 mm (3.2 in)
		var tug_y := body_p.y - 0.06 * s
		for idx in 2:
			var sd := -1.0 if idx == 0 else 1.0
			var side_h := hq.outer_hit(Vector3(0.0, tug_y, z_pad), Vector3(sd, 0.0, 0.0), 0.55 * s)
			var flank_x := absf((side_h.pos as Vector3).x) if not side_h.is_empty() else float(me.width) * 0.48
			var loop_c := Vector3(sd * (flank_x + tug_r + 0.016), tug_y, z_pad)
			var tbw := _blend_bw(side_h.bw if not side_h.is_empty() else pad_bw, 0.40, pad_bw, 0.60)
			tug_at[idx] = loop_c
			tug_bw[idx] = tbw
			if not pair:
				# Ring loop in XY plane (shaft passes through along Z).
				var loop_pts := []
				var loop_ns := []
				var loop_bws := []
				const TUG_N := 14
				for k in TUG_N:
					var ang := TAU * float(k) / float(TUG_N)
					var radial := Vector3(cos(ang), sin(ang), 0.0)
					loop_pts.append(loop_c + radial * tug_r)
					loop_ns.append(radial)
					loop_bws.append(tbw)
				b.add_strap(loop_pts, loop_ns, loop_bws, 0.038 * s, 0.007, COL_LEATHER, LEATHER, true, 0.0)
				# Brass tug buckle at top of shaft tug.
				var top_tug := loop_c + Vector3(0.0, tug_r + 0.012, 0.0)
				b.add_tube([top_tug + Vector3(0, 0, -0.02), top_tug + Vector3(0, 0, 0.02)], 0.006, [tbw, tbw], COL_METAL, METAL, 6, false)

		# 5) Breast collar across the chest + wither/neck support strap + trace anchor buckles.
		var breast_y := flhum_p.y + 0.06 * s
		var breast_center := Vector3(0.0, breast_y, lerpf(flhum_p.z, z_pad, 0.55))
		var breast_ring := hq.ring(breast_center, Vector3.UP, Vector3.FORWARD, -124.0, 124.0, 35, 0.008, 0.62 * s, chest_bw)
		var breast_bws := []
		for i in (breast_ring.pts as Array).size():
			breast_bws.append(_blend_bw(breast_ring.bws[i], 0.55, chest_bw, 0.45))
		b.add_strap(breast_ring.pts, breast_ring.norms, breast_bws, 0.062 * s, 0.008, COL_LEATHER, LEATHER, false, 0.001)
		# Trace buckle anchors at the rear ends of the breast collar on both flanks.
		var br_pts: Array = breast_ring.pts
		var br_n := br_pts.size()
		for idx in 2:
			var sd := -1.0 if idx == 0 else 1.0
			var end_i := 0 if (br_pts[0] as Vector3).x * sd > (br_pts[br_n - 1] as Vector3).x * sd else br_n - 1
			trace_at[idx] = (br_pts[end_i] as Vector3) + (breast_ring.norms[end_i] as Vector3) * 0.010
			trace_bw[idx] = breast_bws[end_i]
			# Brass trace buckle ring.
			b.add_tube([trace_at[idx] + Vector3(0, -0.022, 0), trace_at[idx] + Vector3(0, 0.022, 0)], 0.006, [trace_bw[idx], trace_bw[idx]], COL_METAL, METAL, 6, false)
		# Wither / neck support strap arching over the base of the neck ahead of the withers down to the breast collar.
		var wither_z := lerpf(neck1_rest.z, chest_p.z, 0.35)
		var wither_ring := hq.ring(Vector3(0.0, breast_y + 0.04 * s, wither_z), Vector3(0.0, -0.35, 0.94).normalized(), Vector3.UP, -82.0, 82.0, 21, 0.007, 0.58 * s, chest_bw)
		b.add_strap(wither_ring.pts, wither_ring.norms, wither_ring.bws, 0.024 * s, 0.006, COL_LEATHER, LEATHER, false, 0.001)

		# 6) Breeching round the hindquarters + hip/loin strap + backstrap/crupper from pad to tail dock.
		var breech_y := hlthigh_p.y - 0.07 * s
		var breech_center := Vector3(0.0, breech_y, lerpf(pelvis_p.z, tail_p.z, 0.35))
		var breech_ring := hq.ring(breech_center, Vector3.UP, Vector3.BACK, -118.0, 118.0, 35, 0.008, 0.62 * s, [[pelvis_bind, 1.0]])
		var breech_bws := []
		for i in (breech_ring.pts as Array).size():
			breech_bws.append(_blend_bw(breech_ring.bws[i], 0.55, [[pelvis_bind, 1.0]], 0.45))
		b.add_strap(breech_ring.pts, breech_ring.norms, breech_bws, 0.046 * s, 0.007, COL_LEATHER, LEATHER, false, 0.001)
		# Hip / loin strap over the croup connecting backstrap to both sides of the breeching.
		var hip_z := lerpf(pelvis_p.z, tail_p.z, 0.42)
		var hip_ring := hq.ring(Vector3(0.0, breech_y + 0.06 * s, hip_z), Vector3.BACK, Vector3.UP, -92.0, 92.0, 25, 0.007, 0.58 * s, [[pelvis_bind, 1.0]])
		b.add_strap(hip_ring.pts, hip_ring.norms, hip_ring.bws, 0.024 * s, 0.006, COL_LEATHER, LEATHER, false, 0.001)
		# Backstrap / crupper along the dorsal spine from the driving pad to the tail dock.
		var back_pts := []
		var back_ns := []
		var back_bws := []
		const BACK_N := 14
		for i in BACK_N:
			var z := lerpf(z_pad + 0.04 * s, tail_p.z - 0.02 * s, float(i) / float(BACK_N - 1))
			var th := hq.top_hit(0.0, z, s * 2.2, s * 0.4)
			if th.is_empty(): continue
			back_pts.append((th.pos as Vector3) + (th.normal as Vector3) * 0.006)
			back_ns.append(th.normal)
			back_bws.append(th.bw)
		b.add_strap(back_pts, back_ns, back_bws, 0.024 * s, 0.006, COL_LEATHER, LEATHER, false, 0.001)

	var terret_foot_fast := [
		_bake_skin(terret_foot[0], terret_bw[0], tack_skin, rig),
		_bake_skin(terret_foot[1], terret_bw[1], tack_skin, rig),
	]
	var terret_center_fast := [
		_bake_skin(terret_center[0], terret_bw[0], tack_skin, rig),
		_bake_skin(terret_center[1], terret_bw[1], tack_skin, rig),
	]
	var tug_fast := [
		_bake_skin(tug_at[0], tug_bw[0], tack_skin, rig),
		_bake_skin(tug_at[1], tug_bw[1], tack_skin, rig),
	]
	var trace_fast := [
		_bake_skin(trace_at[0], trace_bw[0], tack_skin, rig),
		_bake_skin(trace_at[1], trace_bw[1], tack_skin, rig),
	]
	return {
		"mesh": b.finish(fmt),
		"terret_foot": terret_foot,
		"terret_center": terret_center,
		"terret_bw": terret_bw,
		"terret_foot_fast": terret_foot_fast,
		"terret_center_fast": terret_center_fast,
		"tug": tug_at,
		"tug_bw": tug_bw,
		"tug_fast": tug_fast,
		"trace": trace_at,
		"trace_bw": trace_bw,
		"trace_fast": trace_fast,
		"spine": spine_samples,
		"pad_surface": pad_surface_pts,
	}

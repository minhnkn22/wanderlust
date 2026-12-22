extends RefCounted
# Batch emits a continuous run of front panes or six faces per glazed box.
# Work in metres before importer quantization. Never connect around corners.
static func layout(points: PackedVector3Array, colors: PackedColorArray) -> PackedVector2Array:
	var uv := PackedVector2Array()
	assert(points.size()%6 == 0)
	uv.resize(points.size())
	colors.resize(points.size())
	var visited := PackedByteArray()
	visited.resize(points.size()/6)
	for i in range(0,points.size(),6):
		if visited[i/6]: continue
		var a := points[i]
		var b := points[i+1] if absf(points[i+1].y-a.y)<.01 else points[i+5]
		var top := maxf(points[i+2].y,a.y)
		var bottom := minf(points[i+2].y,a.y)
		if b.distance_to(a)<.32 or top-bottom<.38: continue
		var axis := (b-a).normalized()
		var left := 0.
		var right := b.distance_to(a)
		var members := [i]
		var last := i
		while members.size()<4:
			var found := false
			for step in [6,36]:
				var j: int = last+step
				if j>=points.size() or visited[j/6]: continue
				var c := points[j]
				var d := points[j+1] if absf(points[j+1].y-c.y)<.01 else points[j+5]
				if absf(c.y-a.y)>.015 or absf(points[j+2].y-points[i+2].y)>.015: continue
				if d.distance_to(c)<.32 or axis.dot((d-c).normalized())<.99999: continue
				var lo := (c-a).dot(axis)
				var hi := (d-a).dot(axis)
				if (c-a-axis*lo).length()>.012: continue
				if absf(lo-right)>.29 and absf(hi-left)>.29: continue
				if maxf(hi,right)-minf(lo,left)>7.8: continue
				left=minf(left,lo)
				right=maxf(right,hi)
				members.append(j)
				visited[j/6]=1
				last=j
				found=true
				break
			if not found: break
		# Positive width signals a room. All six vertices share the same width.
		var center := a+axis*(left+right)*.5
		center.y=(bottom+top)*.5
		# Bake one value per room. A GPU hash of interpolated positions
		# can cross a rounding boundary as the viewer turns.
		var seed := fposmod(center.snapped(Vector3.ONE*.5).dot(Vector3(.346,.694,.454))+.19,1.)
		for j in members:
			for k in range(j,j+6):
				colors[k]=Color(seed,0,0,1)
				uv[k]=Vector2((points[k]-a).dot(axis)-(left+right)*.5,right-left)
	return uv

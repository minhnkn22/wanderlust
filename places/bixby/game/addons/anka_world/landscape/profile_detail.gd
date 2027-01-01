extends RefCounted
## A finish for a measured envelope. The survey supplies the box and ridge height.
## Windows, eaves, bays and any projection belong to the caller's regional recipes.
const Survey := preload("profile.gd")
const Surface := preload("profile_surface.gd")
const PATTERNS := ["home", "flats", "shop", "office", "hall"]
const LIMIT := 250
const EDGE := .16
const PASS := 2.2
# Metres of a shop's board above its window.
const BOARD := Vector2(2.98,3.5)
const HOP := 16

var _source: Survey
var _field: Surface
var _walls: Surface
var _roofs: Surface
var _plan: Dictionary
var _styles: Array
var _tones: Array[Color] = []
var _axis := PackedVector2Array()
var _detail_m := 0.
var _rules: Array = []


func _init(source: Survey, field: Surface, wall: Surface, roof: Surface, plan: Dictionary) -> void:
	_source = source
	_field = field
	_walls = wall
	_roofs = roof
	_plan = plan
	_styles = plan.styles.slice(0,LIMIT)
	# A town has its own manner of building: `sections` names a set of `sets` for it. Elsewhere `rules` holds.
	_rules = plan.get("sets",{}).get(plan.get("sections",{}).get(source.id,""),plan.get("rules",[]))
	for row: Dictionary in _styles:
		_tones.append(_colour(row,"wall","c9c3b8"))
	for p: Vector3 in source.points: _axis.append(Vector2(p.x,p.z))
	_detail_m = maxf(0.,float(plan.get("detail",90.)))


static func _colour(style: Dictionary, key: String, fallback: String) -> Color:
	var value: String = style.get(key,fallback)
	return Color.from_string(value, Color(fallback)).srgb_to_linear()


# Look up a known frontage first. Otherwise choose a regional type compatible
# with the measured footprint. Keep its paint fixed if lots are reordered.
func _choose(name: String, i: int) -> int:
	var key := int(_plan.get("known",{}).get(name,-1))
	if key >= 0 and key < _styles.size(): return key
	var lots := _source.buildings
	for rule: Dictionary in _rules:
		if lots[i+5] > rule.get("height",INF) or lots[i+3] > rule.get("width",INF): continue
		if lots[i+2] * lots[i+3] > rule.get("area",INF): continue
		var picks: Array = rule.get("pick",[])
		if picks.is_empty(): continue
		var pos := Vector2i(roundi(lots[i]*10),roundi(lots[i+1]*10))
		key = int(picks[posmod(hash(pos),picks.size())])
		if key >= 0 and key < _styles.size(): return key
	return 0


# Only used for visual detail. Refine around the nearest coarse sample rather
# than scanning every station for every door in a dense town.
func _towards(centre: Vector3) -> Vector3:
	var p := Vector2(centre.x,centre.z)
	var near := INF
	var found := 0
	for i in range(0,_axis.size(),HOP):
		var d := _axis[i].distance_squared_to(p)
		if d < near:
			near = d
			found = i
	for i in range(maxi(0,found-HOP),mini(_axis.size(),found+HOP+1)):
		var d := _axis[i].distance_squared_to(p)
		if d < near:
			near = d
			found = i
	var at := _axis[found] - p
	for i in range(maxi(0,found-1),mini(_axis.size()-1,found+1)):
		var toward := Geometry2D.get_closest_point_to_segment(p,_axis[i],_axis[i+1]) - p
		if toward.length_squared() < at.length_squared(): at = toward
	return Vector3(at.x,0.,at.y)


## A surveyed ridge in the same datum as the ground can improve a box
## placed on a steep bank. Keep its lower eave above all four corners.
func ridge(name: String, i: int, ground_high: float) -> float:
	var value = _plan.get("tops",{}).get(name)
	var height := tall(name,i)
	if (value is int or value is float) and is_finite(value):
		var recipe: Dictionary = _styles[_choose(name,i)]
		return maxf(ground_high + _rise(recipe,i,height) + EDGE + .10,value)
	return ground_high + height


## Height of a building. Where the survey has only its stand-in, `unknown` metres for all, the style says how low and how high such a building is: `tall`.
func tall(name: String, i: int) -> float:
	var height := _source.buildings[i+5]
	if absf(height-float(_plan.get("unknown",-1.))) > .01: return height
	var range_: Array = _styles[_choose(name,i)].get("tall",[])
	return lerpf(range_[0],range_[1],_roll(i,500)) if range_.size() == 2 else height


func _rise(recipe: Dictionary, i: int, height: float) -> float:
	return clampf(recipe.get("rise",0.),0.,minf((.34 if recipe.has("form") else .28)*height,.38*_source.buildings[i+3]))


# A number of its own from 0 to 1 for each building and question. It goes by the place, so a lot that moves in the list keeps its look.
func _roll(i: int, what: int) -> float:
	var lots := _source.buildings
	return float(hash(Vector3i(roundi(lots[i]*10),roundi(lots[i+1]*10),what)) & 65535)/65536.


# One of the tones that a style names for its walls or roofs, a little lighter or darker by its `spread`.
func _tone(recipe: Dictionary, many: String, one: Color, i: int, what: int) -> Color:
	var tones: Array = recipe.get(many,[])
	var tone := one
	if not tones.is_empty(): tone = Color.from_string(tones[int(_roll(i,what)*tones.size())],Color.GRAY).srgb_to_linear()
	var by := 1. + clampf(recipe.get("spread",0.),0.,.5)*(_roll(i,what+50)*2.-1.)
	return Color(minf(tone.r*by,1.),minf(tone.g*by,1.),minf(tone.b*by,1.))


func house(name: String, i: int, foot: Array, grades: PackedFloat32Array,
		centre: Vector3, low: float, high: float) -> void:
	var key := _choose(name,i)
	var recipe: Dictionary = _styles[key]
	var direction := _towards(centre)
	var across: Vector3 = (foot[1]-foot[0]).normalized()
	var along: Vector3 = (foot[2]-foot[1]).normalized()
	var normals := [-along,across,along,-across]
	var front := 0
	for j in range(1,4):
		if direction.dot(normals[j]) > direction.dot(normals[front]): front = j
	var near := direction.length() < _detail_m
	var height := tall(name,i)
	var rise := _rise(recipe,i,height)
	var top := high - rise
	var trim := _colour(recipe,"trim","e8e4da")
	var eave := clampf(recipe.get("eave",.24),.04,.48) if near else 0.
	for grade in grades:
		if is_finite(grade) and top - grade < EDGE + PASS: eave = 0.
	var outline := []
	for j in 4:
		var a: Vector3 = foot[j]
		var b: Vector3 = foot[(j+1)%4]
		var normal: Vector3 = normals[j]
		var mid := (a+b)*.5
		var grade := _field.sample(mid.x,mid.z).x if j == front else (grades[j]+grades[(j+1)%4])*.5
		if not is_finite(grade): grade = high-height
		# Use the ground under the doorway. A steep parcel can have an
		# additional exposed floor below the ones visible on the uphill wall.
		var occupied := maxf(1.,top-grade+.025)
		var width := a.distance_to(b)
		var desired := maxf(1.6,float(recipe.get("bay",3.2)))
		var count := maxi(1,roundi((width/desired-1.)*.5)*2+1)
		outline.append(a+Vector3.UP*top+(normal+normals[(j+3)%4])*eave)
		# A long block is let to several: each has its own paint, its own door in the middle and its own awning.
		var unit := float(recipe.get("unit",0.))
		var units := clampi(roundi(width/unit),1,12) if unit >= 4. and (j-front)%2 == 0 else 1
		if units > 1:
			width /= units
			count = maxi(1,roundi((width/desired-1.)*.5)*2+1)
		var bay := width/count
		var layout := Vector2(bay if j==front else -bay,occupied)
		for part in units:
			var from := a.lerp(b,float(part)/units)
			var to := a.lerp(b,(part+1.)/units)
			var paint := _tone(recipe,"walls",_tones[key],i,part*7 if units > 1 else 0)
			paint.a = key/255.
			var first := _walls.points.size()
			_walls.panel(from+Vector3.UP*low,to+Vector3.UP*low,to+Vector3.UP*top,from+Vector3.UP*top,normal)
			if _walls.points.size() == first: continue
			for k in 4:
				_walls.uv[-4+k] -= Vector2(width*.5,0.)
				_walls.colors.append(paint)
				_walls.uv2.append(layout)
			if j == front and near and occupied > PASS + .6:
				var accent := _tone(recipe,"accents",_colour(recipe,"accent","566f70"),i,200+part*7)
				_shelter((from+to)*.5,normal,(b-a).normalized(),width,top,occupied,recipe,trim,accent)
				if recipe.get("board",false): _board((from+to)*.5,normal,(b-a).normalized(),width,top,occupied,accent,_roll(i,300+part))
	_cap(foot,outline,centre,top,rise,eave,trim,_tone(recipe,"roofs",_colour(recipe,"roof","928a7f"),i,400),recipe.get("form","") == "hip",-2. if recipe.get("tiles",false) else -1.)


# A painted board over a shop window, flat on the wall. It carries no name: nobody has said what is sold there.
func _board(mid: Vector3, face: Vector3, side: Vector3, width: float, top: float, occupied: float, tone: Color, dice: float) -> void:
	if width < 4. or occupied < BOARD.y+.25: return
	var half := minf(width*lerpf(.24,.40,dice),4.2)
	var out := mid + face*.05 + Vector3.UP*(top-occupied)
	var a := out - side*half
	var b := out + side*half
	_quad(a+Vector3.UP*BOARD.x,b+Vector3.UP*BOARD.x,b+Vector3.UP*BOARD.y,a+Vector3.UP*BOARD.y,face,tone)
	# A line of another tone on it, as lettering reads from a passing car.
	var ink := Color(.78,.76,.70) if tone.get_luminance() < .3 else Color(.06,.07,.08)
	var inner := half*lerpf(.45,.78,fposmod(dice*5.,1.))
	a = out + face*.012 - side*inner
	b = out + face*.012 + side*inner
	_quad(a+Vector3.UP*(BOARD.x+.17),b+Vector3.UP*(BOARD.x+.17),b+Vector3.UP*(BOARD.y-.17),a+Vector3.UP*(BOARD.y-.17),face,tone.lerp(ink,.62))


# Projecting pieces stay above walking height even at the uphill end.
func _shelter(mid: Vector3, face: Vector3, side: Vector3, width: float, top: float,
		occupied: float, recipe: Dictionary, trim: Color, accent: Color) -> void:
	var pattern: String = recipe.get("pattern","home")
	var floors := maxf(1.,floorf(occupied/3.15+.35))
	var balcony := pattern == "flats" and floors >= 2.
	var size := clampf(recipe.get("balcony" if balcony else "canopy",0.),0.,.95)
	if size < .08 or width < 3.: return
	var h := occupied/floors
	var above := h if balcony else minf(.83*h,3.24)
	var half := minf(width*.41,7.0 if balcony or pattern=="shop" else 1.32)
	var out := face*size
	var at := mid + Vector3.UP*(top-occupied+above)
	var a := at-side*half
	var b := at+side*half
	var depth := Vector3.DOWN*.14
	# There is no new contact box. Suppress a shelf if the clearance
	# cannot be confirmed against this part's terrain.
	for p: Vector3 in [a,b,a+out,b+out,at+out]:
		var grade := _field.sample(p.x,p.z).x
		if not is_finite(grade) or p.y-.14 < grade+PASS: return
	var border := trim if balcony else accent
	if not balcony:
		border = border.lerp(_colour(recipe,"door","6b4a35"),.52)
	_quad(a,b,b+out,a+out,Vector3.UP,trim if balcony or not recipe.has("accents") else accent)
	_quad(a+depth,b+depth,b+out+depth,a+out+depth,Vector3.DOWN,border)
	_quad(a+out,b+out,b+out+depth,a+out+depth,face,border)
	_quad(a,a+out,a+out+depth,a+depth,-side,border)
	_quad(b,b+out,b+out+depth,b+depth,side,border)
	if not balcony: return
	var rail := _colour(recipe,"rail","454749")
	var up := Vector3.UP*1.04
	var left := a+out
	var right := b+out
	for start: Vector3 in [left+up,left+up*.36]:
		var end := start + side*(2.*half)
		_quad(start,end,end+Vector3.UP*.055,start+Vector3.UP*.055,face,rail)
	var posts := clampi(ceili(2.*half/1.6),2,9)
	for i in range(posts+1):
		var p := left.lerp(right,float(i)/posts)
		_quad(p,p+side*.05,p+side*.05+up,p+up,face,rail)
	for p: Vector3 in [a,b]:
		var along := p+up
		_quad(along,along+out,along+out+Vector3.UP*.055,along+Vector3.UP*.055,
				side if p==b else -side,rail)


func _cap(foot: Array, rim: Array, centre: Vector3, top: float, rise: float,
		eave: float, trim: Color, roof: Color, hip := false, kind := -1.) -> void:
	if rise < .01:
		_quad(rim[0],rim[1],rim[2],rim[3],Vector3.UP,roof,-1.)
	else:
		var end: Vector3 = (rim[0]+rim[1])*.5+Vector3.UP*rise
		var back: Vector3 = (rim[2]+rim[3])*.5+Vector3.UP*rise
		# Hipped, all four sides fall to the eave, and the ridge ends where they meet.
		if hip:
			var inset := minf(rim[0].distance_to(rim[1])*.5,end.distance_to(back)*.5-.05)
			var along: Vector3 = (back-end).normalized()
			end += along*inset
			back -= along*inset
		_quad(rim[1],rim[2],back,end,Vector3.UP,roof,kind)
		_quad(rim[3],rim[0],end,back,Vector3.UP,roof,kind)
		_gable(rim[0],rim[1],end,roof if hip else trim,kind if hip else 0.)
		_gable(rim[2],rim[3],back,roof if hip else trim,kind if hip else 0.)
	if eave <= 0.: return
	var down := Vector3.DOWN*EDGE
	for j in 4:
		var k := (j+1)%4
		var a: Vector3 = rim[j]
		var b: Vector3 = rim[k]
		var face: Vector3 = foot[j]+foot[k]-2.*centre
		_quad(a,b,b+down,a+down,face,trim)
		_quad(a+down,b+down,foot[k]+Vector3.UP*(top-EDGE),foot[j]+Vector3.UP*(top-EDGE),Vector3.DOWN,trim)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, face: Vector3, colour: Color, roof := 0.) -> void:
	var start := _roofs.points.size()
	_roofs.panel(a,b,c,d,face)
	for k in _roofs.points.size()-start:
		_roofs.colors.append(colour)
		_roofs.uv2.append(Vector2(0.,roof))


func _gable(a: Vector3, b: Vector3, top: Vector3, tint: Color, roof := 0.) -> void:
	var normal := (top-a).cross(b-a).normalized()
	for p: Vector3 in [a,b,top]:
		_roofs.points.append(p)
		_roofs.normals.append(normal)
		_roofs.uv.append(Vector2(p.distance_to(a) if p!=top else a.distance_to(b)*.5,top.y-p.y))
		_roofs.uv2.append(Vector2(0.,roof))
		_roofs.colors.append(tint)
		_roofs.triangles.append(_roofs.points.size()-1)


# A few bytes per regional recipe, indexed by the same key as the wall.
# These are linear values, so ambient and direct light use one colour space.
func finish(mat: ShaderMaterial, plaster: Material) -> void:
	var image := Image.create(5,_styles.size(),false,Image.FORMAT_RGBA8)
	for k in _styles.size():
		var style: Dictionary = _styles[k]
		var trim := _colour(style,"trim","e8e4da")
		trim.a = 1. if style.get("skin","")=="boards" else 0.
		var frame := _colour(style,"frame","e4e2dc")
		frame.a = maxf(0.,PATTERNS.find(style.get("pattern","home")))/255.
		var door := _colour(style,"door","6b4a35")
		var window: Array = style.get("window",[1.6,1.42])
		var opening := Color(clampf(window[0]/5.,.05,1.),clampf(window[1]/4.,.05,1.),
				clampf(style.get("sill",.88)/2.,0.,1.0),1. if style.get("sash",false) else 0.)
		image.set_pixel(0,k,trim)
		image.set_pixel(1,k,frame)
		image.set_pixel(2,k,door)
		image.set_pixel(3,k,opening)
		# Whether its windows end in an arch.
		image.set_pixel(4,k,Color(0.,0.,0.,1. if style.get("arch",false) else 0.))
	mat.set_shader_parameter("recipes",ImageTexture.create_from_image(image))
	if plaster is ShaderMaterial:
		mat.set_shader_parameter("plaster",plaster.get_shader_parameter("texture_albedo"))
		var scale = plaster.get_shader_parameter("repeats")
		if scale is Vector3: mat.set_shader_parameter("plaster_scale",Vector2(scale.x,scale.y))
	elif plaster is StandardMaterial3D:
		mat.set_shader_parameter("plaster",plaster.albedo_texture)
		mat.set_shader_parameter("plaster_scale",Vector2(plaster.uv1_scale.x,plaster.uv1_scale.y))
	for key in ["wood_mean","plaster_mean"]:
		var mean: Array = _plan.get(key,[1.,1.,1.])
		mat.set_shader_parameter(key,Vector3(mean[0],mean[1],mean[2]))

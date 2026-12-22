extends RefCounted
# Small single-level studio. Store collision and interaction in room metres.
# Local -Z faces the view. The approach and terrace share the centre aisle.
var frame: Transform3D
var site: Dictionary
const ROOF := Vector3(10.8,.27,9.48)
const ROOF_Y := 3.18
var lit := false
var shades := false
var blocks := {}
var actions := {}
var angle: float

func _init(road, spec: Dictionary):
	site = spec
	frame = road.pose(site.s,site.offset)
	frame.basis *= Basis(Vector3.UP,site.angle)
	frame.origin.y = site.floor
	angle = frame.basis.get_euler().y
	for side in [-1,1]:
		block("side"+str(side),side*5,0,.16,8.16,3.12,"plaster")
		block("entry"+str(side),side*2.96,4,4.09,.16,3.12,"plaster")
		block("window"+str(side),side*3.12,-4,3.76,.045,2.94,"glass")
		block("rail"+str(side),side*4.97,-5.1,.08,2.2,1.04,"glass")
	block("rail",0.,-6.22,10,.08,1.04,"glass")
	block("kitchen",-2.98,3.54,3.71,.74,.89,"wood")
	block("sofa",-2.76,-.28,2.85,.98,.35,"linen")
	block("table",-2.77,-1.85,1.45,.73,.41,"oak")
	block("screen",.99,-.66,.12,3.3,2.92,"wood")
	block("partition",3.02,1.06,3.96,.14,3.1,"plaster")
	block("bath",1.1,1.68,.14,1.22,3.1,"plaster")
	block("bed",3.06,-.21,1.96,2.22,.33,"oak")
	block("vanity",2.62,3.56,1.42,.73,.88,"wood")
	block("wc",4.47,1.84,.68,.52,.42,"ivory")
	block("shower",4.22,3.19,1.3,1.41,.075,"stone")
	block("chair",-3.52,-5.12,.94,.86,.34,"linen")
	# Locations within reach of the corresponding fixtures, in the same frame.
	anchor("lamp",-1.17,3.42,.75,"Switch lights")
	anchor("brew",-2.38,2.75,.84,"Make coffee")
	anchor("meal",-4.05,2.72,.8,"Make toast")
	anchor("water_home",2.3,2.73,.72,"Drink water")
	anchor("wash",3.35,3.13,.66,"Take a shower")
	anchor("wc_home",3.7,1.89,.58,"Use restroom")
	anchor("sleep",1.64,-.25,.69,"Sleep 8 hours")
	anchor("curtain",1.65,-3.49,.7,"Adjust curtains")
	anchor("sofa",-2.77,-1.04,.73,"Sit on sofa")
	anchor("chair",-2.77,-5.12,.65,"Sit facing the Pacific")

func block(id,x,z,w,d,h,finish):
	blocks[id]={"at":Vector3(x,h*.5,z),"size":Vector3(w,h,d),"finish":finish}

func anchor(id,x,z,r,label):
	actions[id]={"point":Vector2(x,z),"radius":r,"label":label}

func floor_at(p: Vector3) -> bool:
	var q:=p*frame
	return absf(q.x)<5.06 and q.z>=-6.25 and q.z<=4.1

func indoors(p: Vector3) -> bool:
	var q:=p*frame
	return absf(q.x)<5. and absf(q.z)<4.

func close_camera(p: Vector3) -> bool:
	var q:=p*frame
	return absf(q.x)<5.55 and q.z > -6.55 and q.z < 5.3

func blocked(p: Vector3, radius: float) -> bool:
	var q:=p*frame
	if absf(q.x)>6 or absf(q.z)>7: return false
	for center in [Vector2(1.68,.46),Vector2(4.47,.46)]:
		if center.distance_to(Vector2(q.x,q.z))<.26+radius: return true
	for b in blocks.values():
		if absf(q.x-b.at.x)<b.size.x*.5+radius and absf(q.z-b.at.z)<b.size.z*.5+radius:
			return true
	return false

func action(p: Vector3) -> String:
	if not floor_at(p): return ""
	var q:=p*frame
	var best:=INF
	var selected:=""
	for key in actions:
		var item=actions[key]
		var dist:=Vector2(q.x,q.z).distance_to(item.point)
		if dist<item.radius and dist<best:
			best=dist
			selected=key
	return selected

func use(g,key: String):
	match key:
		"lamp":
			lit=not lit
		"curtain":
			shades=not shades
		"brew":
			if g.sips or g.order=="paid" or g.sip_time>0:
				g.notify("Finish your coffee first")
				return
			g.sips=3
			g.notify("Fresh coffee · 4 to sip")
		"water_home":
			g.water=100
			g.notify("Water refilled")
		"meal":
			g.food=100
			g.notify("Breakfast · sourdough toast")
			g.hour=fposmod(g.hour+.12,24.)
		"wash","wc_home":
			g.comfort=100
			g.hour=fposmod(g.hour+(.25 if key=="wash" else .08),24.)
			g.notify("Refreshed")
		"sleep":
			g.hour=fposmod(g.hour+8.,24.)
			g.energy=100
			g.caffeine=0
			g.water=maxf(0,g.water-20)
			g.food=maxf(0,g.food-12)
			g.notify("Slept eight hours")
		"sofa","chair":
			var seat: Vector3=blocks[key].at
			seat.y=.025
			seat.z-=.14
			g.sit({"at":frame*seat,"facing":angle,"cam":angle})

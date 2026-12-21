extends RefCounted
# Assisted movement between two verified supports. Ground jumps stay in Stride.
var roof := false
var active := false
var to_roof := false
var start := Vector3.ZERO
var end := Vector3.ZERO
var duration := 0.
var time := 0.
var crest := 0.

func reset():
	roof=false
	active=false

func plan(g, direction: Vector3, running: bool) -> bool:
	var road=g.road
	var car: Transform3D=g.car.transform
	var at: Vector3=g.feet
	var axis:=direction.normalized()
	var reach:=2.9 if running else 1.45
	var height: float=g.route.vehicle.roof
	to_roof=false
	if roof:
		# A jump off goes to a clear landing on the chosen side.
		if axis.is_zero_approx(): axis=-car.basis.x
		if not landing(g,at,axis,3.9): return false
		crest=at.y+.36
	elif not axis.is_zero_approx():
		var local:=at*car
		var travel:=car.basis.inverse()*axis
		# Roof contact is confined to the flat central part of the parked car.
		var hit:=false
		if local.length()<5.:
			for i in range(1,ceili((reach+1.)/.08)):
				var q:=local+travel*i*.08
				if absf(q.x)<.47 and q.z>-.39 and q.z<.78:
					end=car*Vector3(q.x,height,q.z)
					hit=true
					break
		if hit:
			if end.y<=at.y or end.y-at.y>2.22: return false
			if not clear_span(g,at,end,false): return false
			crest=end.y+.34
			to_roof=true
		else:
			var s: float=road.project(at,g.foot_s)
			var across:=axis.dot(road.frame(s).basis.x)
			if absf(across)<.55: return false
			var dist: float=(-road.RAIL_OFFSET-(at*road.frame(s)).x)/across
			if dist<=0. or dist>reach: return false
			var rail:=at+axis*dist
			if not road.rail_at(rail,s): return false
			end=rail+axis*(.92/absf(across))
			if not g.clear_foot(end) or not clear_span(g,at,end,true): return false
			end.y=road.floor_y(end,s)
			crest=maxf(at.y,end.y)+1.23
	else: return false
	start=at
	time=0.
	duration=sqrt(2.*(crest-at.y)/9.81)+sqrt(2.*(crest-end.y)/9.81)
	active=true
	return true

func clear_span(g,a: Vector3,b: Vector3,rail: bool) -> bool:
	for i in range(1,13):
		var p:=a.lerp(b,i/12.)
		if g.road.blocked(p,.245,g.foot_s,rail) or not g.clear_people(p): return false
		if rail and g.Flow.contains(g.car.transform,p): return false
		for other in g.traffic:
			if other.visible and g.Flow.contains(other.transform,p): return false
	return true

func landing(g,at: Vector3,axis: Vector3,reach: float) -> bool:
	for i in range(1,ceili(reach/.1)):
		var point:=at+axis*i*.1
		if g.Flow.contains(g.car.transform,point+axis*-.16): continue
		if not g.clear_foot(point) or not clear_span(g,at,point,false): return false
		point.y=g.road.floor_y(point,g.foot_s)
		if point.y>at.y: return false
		end=point
		return true
	return false

func advance(g,dt: float):
	time=minf(duration,time+dt)
	var u:=time/duration
	var v:=sqrt(2.*9.81*(crest-start.y))
	# Cross the lip at the high part of the arc. Delay translation going
	# up, and leave the roof early on the way down.
	var lead:=.26 if to_roof else 0.
	var finish:=.70 if roof else 1.
	g.feet=start.lerp(end,smoothstep(lead,finish,u))
	g.facing=g.foot.turn(g.facing,end-start,dt)
	g.feet.y=start.y+time*(v-4.905*time)
	g.vertical=v-9.81*time
	g.foot_s=g.road.project(g.feet,g.foot_s)
	g.lift=maxf(.001,g.feet.y-g.road.floor_y(g.feet,g.foot_s))
	g.foot.tuck=.98*sin(PI*u)
	g.walking=false
	g.running=false
	if time>=duration:
		g.feet=end
		g.lift=0.
		g.vertical=0.
		g.foot.reset()
		g.foot.state=g.Stride.SETTLE
		g.foot.impact=.86
		roof=to_roof
		active=false

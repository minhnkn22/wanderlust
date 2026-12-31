extends "res://addons/anka_world/breaking/breakable.gd"
## Every vehicle probes the facade several times. Feed each approach into
## pier fatigue once. Keep the rigid support until the course gives way.
var bearing_hit:Callable
var bearing_x:=2.55
var bearing_half:=.19
var _next:=[0,0]

func struck(blow:Dictionary) -> Dictionary:
	if blow.kind!="car" or not blow.on or not blow.on.held: return super.struck(blow)
	var p:=to_local(blow.at)
	if absf(absf(p.x)-bearing_x)>bearing_half or p.y>3. or p.y<0.: return super.struck(blow)
	var index:=int(p.x>0.)
	var frame:=Engine.get_physics_frames()
	if frame<_next[index]: return {}
	_next[index]=frame+ceili(.23*Engine.physics_ticks_per_second)
	if bearing_hit.call(index,blow.at,blow.energy): return super.struck(blow)
	return {}

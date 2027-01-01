extends RefCounted
## One estimated thermal mass per car. Units are L, kW, kJ, seconds and °C.
## Damage comes from local compression at the exchanger and behind the bumper.
## No impact energy is added to the driveline as heat.
const Wreck:=preload("wreck.gd")
var electric:bool
var capacity:float
var normal:float
var coolant:float
var oil:float
var temperature:float
var puncture:=0.
var sump:=0.
var dry:=0.
var failed:=""
var source:=Vector3.ZERO
var _front:float
var _wreck:Wreck

var flow:float:
	get: return (puncture*1.76 if coolant>0. else 0.)+(sump*1.32 if oil>0. else 0.)
var factor:float:
	get:
		if failed: return 0.
		var thermal:=smoothstep(normal+13.,normal+42.,temperature)
		return (1.-.88*thermal)*(1.-.74*smoothstep(.05,2.4,dry))

func _init(wreck:Wreck,front:float,ev:bool)->void:
	_front=front
	electric=ev
	capacity=11. if ev else 9.
	normal=45. if ev else 91.
	_wreck=wreck
	_wreck.changed.connect(_damage)
	reset()
	_damage()

func reset()->void:
	coolant=capacity
	oil=0. if electric else 6.
	temperature=normal
	failed=""
	dry=0.
	puncture=0.
	sump=0.
	source=Vector3(0.,.64,-_front+.12)

func _damage()->void:
	if _wreck.whole():
		reset()
		return
	if _wreck.stalled: failed="blunt"
	if _wreck.depth[0]<=0.: return
	var deepest:=0.
	for x in [-.48,-.24,0.,.24,.48]:
		var probe:=Vector3(x,.64,-_front+.12)
		var motion:=_wreck.at(probe)
		if motion.z>deepest:
			deepest=motion.z
			source=probe+motion
		if not electric and absf(x)<.3:
			var pan:=_wreck.at(Vector3(x,.32,-_front+.55))
			sump=maxf(sump,smoothstep(.24,.43,pan.z))
	puncture=maxf(puncture,smoothstep(.125,.53,deepest))

func step(dt:float,speed:float,load:float)->void:
	coolant=maxf(0.,coolant-dt*puncture*1.76)
	oil=maxf(0.,oil-dt*sump*1.32)
	var demand:=clampf(absf(load),0.,1.)
	if not failed and not electric and oil<1.55:
		dry+=dt*(1.+demand)
		if dry>=2.4: failed="oil pressure"
	var heat:=0. if failed else (1.2+23.*demand if electric else 8.+91.*demand)
	var fan:=clampf(1.+.029*speed,1.,2.15)
	var valve:=smoothstep(normal-4.,normal+4.,temperature)
	var transfer:=(.91 if electric else 1.48)*valve*fan*sqrt(coolant/capacity)*(1.-puncture)
	temperature+=(heat-(temperature-23.)*(transfer+.041))/(38.+coolant*3.7)*dt
	if not failed and temperature>=normal+42.: failed="overheat"

func state()->Dictionary:
	return {"coolant":coolant,"oil":oil,"temperature":temperature,"dry":dry,"failed":failed,
		"puncture":puncture,"sump":sump,"source":source}

func restore(data:Dictionary)->void:
	_damage()
	if data.is_empty(): return
	coolant=data.coolant
	oil=data.oil
	temperature=data.temperature
	dry=data.dry
	failed=data.failed
	puncture=data.puncture
	sump=data.sump
	source=data.source

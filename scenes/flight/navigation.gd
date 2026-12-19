extends RefCounted
## Sector units are 100 km. The delivery lane has its own metre-scale frame;
## its progress, rock ephemerides and damage are parked during a survey.
const NAMES:=["Звезда Астер","Гигант Орис","Туманность Вуаль","Туманность Горн","Туманность Эхо","Пульсар Маяк"]
const CENTERS:=[Vector3(-1130,350,-2070),Vector3(1520,135,-2460),Vector3(-2550,-510,-540),Vector3(2720,960,560),Vector3(-410,520,3250),Vector3(1330,3130,-820)]
const RADII:=[92.,129.,945.,1060.,1320.,196.]
const ARRIVE:=[3.87,5.1,1.27,1.28,1.35,3.8]
const INNER:=[1.36,2.38,.14,.12,.1,1.25]
const OUTER:=[13.,12.,2.25,2.23,2.12,8.]
const MENU:=-2
const RETURN:=-1
var state:={"menu":false,"focus":-1,"pos":Vector3.ZERO,"att":Quaternion.IDENTITY,"u":1.,"angles":Vector2.ZERO,"range":0.,"stopped":false}

func away()->bool:
	return state.focus>=0 or state.u<1.

func active()->bool:
	return state.menu or away()

func select(index:int):
	if index==MENU:
		state.menu=not state.menu
		return
	if index<RETURN or index>=NAMES.size() or (index>=0 and not state.menu): return
	state.menu=false
	if index==state.focus: return
	if state.u<.26 and state.old>=0:
		# An abort during orbital realignment must finish that arc first.
		state.focus=index
		return
	# Depart from the near side of the previous orbit. This keeps transfer
	# chords out of the photosphere and the ice rings even after a full turn.
	state.old=state.focus if state.u>=1. else -1
	state.start=state.pos
	state.first=state.att
	state.focus=index
	state.u=0.
	state.stopped=false

func _frame(index:int,angles:Vector2)->Basis:
	return Basis.looking_at(CENTERS[index].normalized())*Basis(Vector3.UP,angles.x)*Basis(Vector3.RIGHT,angles.y)

func _orbit(index:int,angles:Vector2,radius:float):
	var frame:=_frame(index,angles)
	state.att=frame.get_rotation_quaternion()
	state.pos=CENTERS[index]+frame.z*radius

func advance(dt:float,axis:Vector2,brake:bool,throttle:float,limited:bool):
	if state.menu: return
	state.stopped=brake
	if brake: return
	var i:int=state.focus
	if state.u<1.:
		var duration:=7. if i<0 else 13.
		state.u=minf(1.,state.u+dt*(.55 if limited else (3. if throttle>.5 else 1.))/duration)
		var t:float=state.u
		var start:Vector3=state.start
		var first:Quaternion=state.first
		var old:int=state.old
		if old>=0:
			var turn:=smoothstep(0.,.26,t)
			_orbit(old,state.angles*(1.-turn),lerpf(state.range,ARRIVE[old]*RADII[old],turn))
			if t<.26: return
			start=state.pos
			first=state.att
			t=(t-.26)/.74
		var dest:=Vector3.ZERO
		var end_att:=Quaternion.IDENTITY
		if i>=0:
			var frame:=_frame(i,Vector2.ZERO)
			end_att=frame.get_rotation_quaternion()
			dest=CENTERS[i]+frame.z*(RADII[i]*ARRIVE[i])
		state.pos=start.lerp(dest,smoothstep(.04,1.,t))
		state.att=first.slerp(end_att,smoothstep(0.,.26,t))
		if state.u>=1.:
			state.angles=Vector2.ZERO
			state.range=RADII[i]*ARRIVE[i] if i>=0 else 0.
		return
	if i<0: return
	var a:Vector2=state.angles+axis*dt*.54
	state.angles=Vector2(wrapf(a.x,-PI,PI),clampf(a.y,-1.47,1.47))
	state.range=clampf(state.range*exp(-throttle*dt*.44),RADII[i]*INNER[i],RADII[i]*OUTER[i])
	_orbit(i,state.angles,state.range)

extends "res://scenes/flight/fixtures.gd"
## Same aft pressure door, load deck and folding ramp on the ground and in orbit.
const GATE:=8.53
const FRONT:=GATE-.54
const SILL:=15.65
const HEIGHT:=.04
const SFX:=preload("res://scripts/sfx.gd")
const Fixtures:=preload("res://scenes/flight/fixtures.gd")
var door:=false
var travel:=0.
var hatch:=0.
var dump:=false
var ground:=false
var ramp:=Node3D.new()
var panels:=[]
var leaves:=[]
var lamps:=[]
var blocker:StaticBody3D
var bridge:StaticBody3D
var last_hatch:=-1.
var venting:=false
var slope:=.46
var length:=10.25
var status:Label3D
var dump_light:MeshInstance3D

func _steel(f:Node3D):
	for pair in [[INK,"101723"],[HULL,"27303d"],[PLATE,"555e6d"],[IVORY,"a9b0b6"],[STRIPE,"e76c19"]]:
		var mat:StandardMaterial3D=f.mats[pair[0]]
		mat.albedo_color=Color(pair[1])
		mat.metallic=.59
		mat.roughness=.69
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.roughness_texture=preload("res://assets/expedition/alloy.png")
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3.ONE*.46
	f.mats[ICE].albedo_color=Color("e1f3ff")
	f.mats[ICE].emission=Color("d4eaff")
	f.mats[ICE].emission_energy_multiplier=3.4

func _module(at:Vector3,parent:Node3D=self):
	var f=Fixtures.new()
	parent.add_child(f)
	f.position=at
	_steel(f)
	return f

func _caption(parent:Node3D,at:Vector3,txt:String,px:float,flip:=false)->Label3D:
	var l:=Label3D.new()
	parent.add_child(l)
	l.position=at
	l.text=txt
	l.pixel_size=px
	l.font_size=42
	l.outline_size=4
	if flip: l.rotation.y=PI
	return l

func build(planet:bool):
	ground=planet
	_steel(self)
	# Recessed entry and two pocket doors, clear of the stairway.
	for s in [-1,1]:
		_box(s*2.99,1.98,8.88,3.54,4.,.78,HULL)
		for y in [1.01,2.77]:
			_box(s*2.51,y,8.455,2.12,1.67,.11,INK)
			_box(s*2.51,y,8.391,2.,1.52,.11,IVORY)
			_box(s*2.51,y,8.328,1.78,1.33,.03,PLATE)
			_box(s*2.51,y,8.299,1.71,1.27,.04,IVORY)
			_box(s*1.73,y,8.26,.068,.59,.056,STRIPE)
			_box(s*2.51,y+.68,8.278,.4,.042,.034,ICE)
		_box(s*1.317,1.58,GATE,.21,3.16,.63,INK)
		_box(s*1.317,1.71,8.198,.056,2.38,.043,GOLD)
		var door_half=_module(Vector3(s*.61,0,GATE))
		leaves.append(door_half)
		door_half._box(0,1.54,0,1.22,3.04,.18,INK)
		for face in [-1,1]:
			for y in [.79,2.25]:
				door_half._box(0,y,face*.107,1.108,1.392,.057,PLATE)
				door_half._box(0,y,face*.141,1.018,1.301,.043,IVORY)
			door_half._box(-s*.48,1.54,.18*face,.068,2.75,.048,STRIPE)
			door_half._box(-s*.31,1.55,.18*face,.19,.73,.078,INK)
			door_half._box(-s*.31,1.55,.225*face,.045,.36,.027,ICE)
		door_half._batch()
		_box(s*1.48,1.64,9.57,.32,3.4,1.86,PLATE)
		_box(s*1.29,1.59,9.54,.047,.063,1.86,GOLD)
		_box(s*1.29,2.87,9.54,.047,.051,1.86,ICE)
		_box(s*2.28,1.91,10.56,1.82,3.97,.25,HULL)
		_box(s*2.18,1.85,10.71,1.36,3.17,.085,PLATE)
		_box(s*1.59,1.89,10.78,.058,2.62,.051,GOLD)
		_box(s*3.23,2.19,7.77,.31,4.44,1.41,HULL)
		_box(s*3.064,2.31,7.58,.075,2.57,.065,ICE)
		_box(s*2.52,4.14,8.67,2.39,.86,.61,PLATE)
		_box(s*1.45,.013,7.95,2.89,.051,1.11,PLATE)
		for j in 8: _box(s*1.73,.042,7.58+j*.079,.44,.009,.041,INK)
	_box(0,4.31,7.94,6.51,.24,1.15,HULL)
	_box(0,4.17,8.04,2.38,.043,.115,ICE)
	_box(0,3.95,8.76,2.74,1.86,.87,INK)
	_box(0,3.24,9.58,2.88,.27,1.91,HULL)
	_box(0,3.078,9.61,.29,.033,1.59,ICE)
	_box(0,-.099,8.83,3.12,.277,3.59,HULL)
	_caption(self,Vector3(0,3.39,8.302),"05    /    КОРМА",.0049,true)
	# Three ribbed hull sections. Local +Z points through the ramp.
	_box(0,3.92,13.07,6.65,.39,5.57,HULL)
	for i in 3:
		var z:=11.48+i*1.65
		_box(0,3.67,z,5.78,.14,1.55,PLATE)
		_box(0,3.57,z,2.74,.13,.43,INK)
		_box(0,3.479,z,2.38,.048,.22,ICE if i!=1 else GOLD)
		for s in [-1,1]:
			_box(s*3.22,1.89,z,.41,3.89,1.71,HULL)
			_box(s*2.99,1.94,z,.092,2.94,1.54,INK)
			_box(s*2.933,1.94,z,.093,2.8,1.434,IVORY)
			_box(s*2.87,1.85,z,.06,2.15,1.23,PLATE)
			_box(s*2.828,1.16,z,.032,.13,1.22,STRIPE)
			_box(s*2.806,1.85,z+.446,.047,.37,.075,INK)
			for j in 10: _box(s*2.816,2.61,z-.46+j*.102,.032,.31,.053,INK)
			for y in [.39,3.36]:
				_part(Vector3(s*2.776,y,z),Vector3(.32,.68,1.65),HULL,false,Vector3(0,0,s*(.785 if y<1. else -.785)))
				_box(s*2.53,y,z,.082,.071,1.21,ICE)
			for x in [1.36,1.68,1.9]:
				_part(Vector3(x*s,3.57,z),Vector3(.105,1.68,.105),INK,true,Vector3(PI*.5,0,0))
			_box(s*2.15,3.538,z,.054,.041,1.61,GOLD)
			_box(s*3.44,2.27,z,.116,2.65,1.48,IVORY)
			_box(s*3.51,1.36,z,.072,.28,1.47,STRIPE)
	for i in 4:
		var z:=10.65+i*1.65
		_box(0,3.493,z,5.695,.262,.186,INK)
		_box(0,3.348,z,1.24,.043,.104,GOLD)
		for s in [-1,1]:
			_box(s*2.761,1.87,z,.39,3.46,.21,INK)
			_box(s*2.57,1.87,z,.081,2.78,.23,PLATE)
			_box(s*2.52,1.93,z,.036,1.86,.091,ICE if i in [0,3] else GOLD)
			for y in [.353,3.283]:
				_part(Vector3(s*2.463,y,z),Vector3(.196,.976,.25),PLATE,false,Vector3(0,0,s*(.785 if y<1. else -.785)))
	# Cover the hinge channels without bridging the moving leaves.
	for s in [-1,1]:
		_box(s*2.965,-.073,13.07,.59,.22,5.63,HULL)
		_box(s*2.477,.051,13.07,.079,.031,5.17,STRIPE)
		_box(s*1.259,1.58,10.48,.084,3.11,.36,INK)
		for j in 2:
			var z:=9.06+j*.92
			_box(s*1.282,1.72,z,.075,2.77,.079,HULL)
			_box(s*1.265,.24,z,.061,.043,.76,ICE)
			_box(s*1.206,.047,z,.067,.012,.91,STRIPE)
		_box(s*2.948,1.77,15.92,.76,3.35,.105,PLATE)
		_box(s*2.67,1.77,15.98,.058,2.58,.04,ICE)
		_box(s*3.012,2.25,15.98,.372,1.48,.045,HULL)
		for j in 8: _box(s*3.012,2.03+.086*j,16.016,.303,.039,.037,INK)
		for y in [.38,3.21]:
			_part(Vector3(s*2.27,y,15.39),Vector3(.34,1.14,.33),HULL,false,Vector3(0,0,s*(.785 if y<1. else -.785)))
			_part(Vector3(s*2.196,y,15.211),Vector3(.055,.92,.032),ICE,false,Vector3(0,0,s*(.785 if y<1. else -.785)))
	_box(0,3.78,SILL,6.59,.66,.42,HULL)
	for s in [-1,1]:
		_box(s*2.92,1.85,SILL,.95,3.74,.47,HULL)
		_box(s*2.43,1.8,SILL,.052,2.59,.24,GOLD)
		lamps.append(_part(Vector3(s*1.45,3.32,15.433),Vector3(.84,.079,.081),MINT,false,Vector3.ZERO,self))
		var leaf=_module(Vector3(s*2.705,HEIGHT,13.095))
		panels.append(leaf)
		leaf._box(-s*1.35,-.18,0,2.7,.32,5.13,INK)
		for j in 5:
			var z:=j*1.01-2.02
			leaf._box(-s*1.34,-.03,z,2.63,.06,.978,PLATE)
			leaf._box(-s*.602,.003,z,.061,.012,.98,STRIPE)
			leaf._box(-s*.292,.004,z,.055,.014,.818,ICE)
			for k in 9: leaf._box(-s*2.22,.004,z-.377+k*.094,.546,.014,.039,INK)
			for k in [-1,1]: leaf._box(-s*.959,.007,z+k*.353,.052,.022,.052,INK)
		leaf._batch()
	add_child(ramp)
	ramp.position=Vector3(0,HEIGHT,SILL)
	# Three overlapping sections retract to the height of the pressure seal.
	for i in 3:
		var section=_module(Vector3.ZERO,ramp)
		section._box(0,-.119,1.728,4.86,.226,3.48,INK)
		for j in 12:
			section._box(0,-.014,j*.287+.145,4.64,.033,.255,PLATE)
			section._box(0,.01,j*.287+.145,3.82,.018,.052,HULL)
		for s in [-1,1]:
			section._box(s*2.21,.02,1.72,.24,.055,3.4,STRIPE)
			for j in 6: section._box(s*2.21,.057,j*.55+.33,.185,.021,.12,ICE)
		section._batch()
	_lamp(Vector3(0,3.,12.),ICE,5.).light_energy=1.27
	_lamp(Vector3(0,2.8,15.),GOLD,4.7).light_energy=1.1
	_lamp(Vector3(0,2.65,7.9),ICE,3.6).light_energy=.94
	var switch:=Node3D.new()
	add_child(switch)
	switch.position=Vector3(-.785,1.015,-3.84)
	switch.rotation.x=-.58
	_part(Vector3.ZERO,Vector3(.28,.183,.095),INK,false,Vector3.ZERO,switch)
	dump_light=_part(Vector3(-.065,0,.066),Vector3(.108,.113,.039),GOLD,false,Vector3.ZERO,switch)
	_caption(switch,Vector3(-.065,0,.091),"R" if ground else "J",.00149).modulate=Color.BLACK
	status=_caption(switch,Vector3(.061,0,.055),"СТАРТ" if ground else "СБРОС",.00066)
	_batch()
	if ground: _collision()
	pose()

func pose():
	if not ground and venting!=(hatch>.32):
		venting=hatch>.32
		SFX.play(self,to_global(Vector3(0,1.3,12.)), "puff" if venting else "clank",2.,.63)
	var k:=smoothstep(0.,1.,travel)
	for i in 2:
		var s:=i*2-1
		leaves[i].position.x=s*(.61+1.23*k)
		panels[i].rotation.z=s*1.51*smoothstep(.22,.91,hatch) if not ground else 0.
		lamps[i].material_override=mats[RED if dump else MINT]
	ramp.rotation.x=lerpf(-PI*.5,slope if ground else 1.65,smoothstep(0.,.85,hatch))
	for i in 3:
		ramp.get_child(i).position=Vector3(0,-i*.013,i*(length-3.46)*.5*smoothstep(.32,1.,hatch) if ground else 0.)
	if blocker and blocker.get_child(0).disabled!=(travel>.93): blocker.get_child(0).set_deferred("disabled",travel>.93)
	if bridge and not is_equal_approx(last_hatch,hatch):
		last_hatch=hatch
		bridge.rotation.x=ramp.rotation.x
		var span:=3.46+(length-3.46)*smoothstep(.32,1.,hatch)
		bridge.get_child(0).shape.size.z=span
		bridge.get_child(0).position.z=span*.5
	if not ground: dump_light.material_override=mats[RED if dump else GOLD]

func _solid(at:Vector3,d:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.add_to_group("safe_ground")
	var col:=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=d
	body.add_child(col)
	body.position=at
	add_child(body)
	return body

func _collision():
	_solid(Vector3(0,-.105,1.94),Vector3(8.7,.29,17.42))
	_solid(Vector3(0,-.105,12.875),Vector3(5.78,.29,4.71))
	_solid(Vector3(0,4.78,1.05),Vector3(9.7,.22,14.95))
	_solid(Vector3(0,1.99,-4.24),Vector3(9.5,4.,.63))
	_solid(Vector3(0,1.14,3.92),Vector3(2.46,2.3,3.64))
	for s in [-1,1]:
		_solid(Vector3(s*3.75,2.26,2.43),Vector3(1.38,4.65,12.02))
		_solid(Vector3(s*2.14,1.22,8.12),Vector3(1.84,2.5,.63))
		_solid(Vector3(s*2.86,2.28,9.38),Vector3(3.2,4.65,2.72))
		_solid(Vector3(s*2.87,1.75,13.18),Vector3(.82,3.52,5.23))
	_solid(Vector3(0,3.69,13.17),Vector3(6.6,.47,5.54))
	_solid(Vector3(0,3.34,9.48),Vector3(3.,.56,2.42))
	# A single convex crest keeps the capsule clear of the vertical edge
	# of the deck while walking up the ramp.
	var crest:=_solid(ramp.position,Vector3.ONE)
	var lip:=ConvexPolygonShape3D.new()
	var pts:=PackedVector3Array()
	for x in [-2.42,2.42]:
		for yz in [Vector2(0,-.58),Vector2(.001,0),Vector2(-tan(slope)*.63,.63),Vector2(-.61,.63),Vector2(-.61,-.58)]:
			pts.append(Vector3(x,yz.x,yz.y))
	lip.points=pts
	crest.get_child(0).shape=lip
	blocker=_solid(Vector3(0,1.52,GATE),Vector3(2.46,3.1,.22))
	bridge=_solid(ramp.position,Vector3(4.84,.22,length))
	bridge.get_child(0).position=Vector3(0,-.11,length*.5)

func at_door(p:Vector3)->bool:
	return absf(p.x)<1.82 and absf(p.z-GATE)<2.13 and absf(p.y)<.8

func walk(p:Vector3,q:Vector3)->Vector3:
	var half_width:=.89 if minf(p.z,q.z)<11.08 else 2.16
	q.x=clampf(q.x,-half_width,half_width)
	q.y=HEIGHT
	q.z=clampf(q.z,FRONT-.32,SILL-.41)
	if travel<.96: q.z=maxf(q.z,GATE+.54)
	return q

func tick(dt:float,stowing:=false):
	travel=move_toward(travel,float(door),dt*1.72)
	var deploy:=not stowing if ground else (dump and travel<=0.)
	hatch=move_toward(hatch,float(deploy),dt*.64)

func hint(p:Vector3)->String:
	if not at_door(p): return ""
	if not ground and (dump or hatch>0.): return "Сброс   /   Шлюз заблокирован"
	return "E   Закрыть дверь" if door else "E   Открыть корму"
